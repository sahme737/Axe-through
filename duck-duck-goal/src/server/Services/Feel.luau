--!strict
-- Game feel on the server: trick bonuses (aerial, dive shot, long shot, screamer, teamwork, super
-- save) with a light combo multiplier, near-miss detection at the goal mouths, and the badge
-- triggers that come from play. Clients only show what this decides (Controllers/Juice.luau).
-- Numbers live in Config.Juice; badges in Config.Badges (Services/Badges.luau awards them).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Ball = require(script.Parent:WaitForChild("Ball"))
local Match = require(script.Parent:WaitForChild("Match"))
local Badges = require(script.Parent:WaitForChild("Badges"))
local Bonk = require(script.Parent:WaitForChild("Bonk"))

local J = Config.Juice
local TR = J.Tricks

local Feel = {}

-- wave 2: quests and progression can listen for credited tricks (keys are Config.Juice.Tricks ids,
-- e.g. "HeadDribble", "BuzzerBeater")
Feel.OnTrick = nil :: ((duck: Ducks.Duck, keys: { string }, points: number) -> ())?

local HD = J.HeadDribble
-- head dribble runs: carry touches or the ball resting on the head, same duck, small gaps
type Dribble = { Start: number, Last: number, Credited: boolean }
local dribble: { [Ducks.Duck]: Dribble } = {}
-- kid add: goals conceded in a row per team (Config.Replay.AutoSkip.ConcededInARow)
local concededRow: { [string]: number } = {}
local autoSkipRound = "" -- Match.matchId() the conceded counts belong to
-- burst and strip-ride counting for Match stats (server view of the duck)
local BURST = J.BurstStat
local burstReady: { [Ducks.Duck]: boolean } = {}
local onStrip: { [Ducks.Duck]: boolean } = {}

-- what we knew about a duck's last real touch, for crediting tricks if it goes in
type TouchInfo = { Time: number, Tricks: { string }, Credited: boolean, Speed: number }

local lastTouch: { [Ducks.Duck]: TouchInfo } = {}
local lastDeep: { [Ducks.Duck]: number } = {} -- last time the duck was deep under water
local combo: { [Ducks.Duck]: { Count: number, Last: number } } = {}
local winStreak: { [Player]: number } = {}

-- near miss tracking per goal sign
type Near = { Inside: boolean, Fast: boolean, Last: number }
local near: { [number]: Near } = { [-1] = { Inside = false, Fast = false, Last = 0 }, [1] = { Inside = false, Fast = false, Last = 0 } }

local trickRemote: RemoteEvent
local nearRemote: RemoteEvent
local feedRemote: RemoteEvent
local matchState: Configuration

local function stateName(): string
	local s = matchState:GetAttribute("State")
	return if type(s) == "string" then s else ""
end

-- the tutorial (if the menu thread's Session object says so) earns no badges
local function badgesAllowed(): boolean
	local session = ReplicatedStorage:FindFirstChild("Session")
	return not (session and session:GetAttribute("Kind") == "Tutorial")
end

local function award(duck: Ducks.Duck?, key: string)
	if duck and duck.Player and badgesAllowed() then
		Badges.award(duck.Player, key)
	end
end

local function addPoints(duck: Ducks.Duck, amount: number)
	local v = duck.Model:GetAttribute("Points")
	duck.Model:SetAttribute("Points", (if type(v) == "number" then v else 0) + amount)
end

-- flying: the duck's height is reported by its owner's client, so a duck with recent speed strikes
-- (Ducks' sanity check) gets no aerial credit
local function airborne(duck: Ducks.Duck): boolean
	if duck.Player and duck.SpeedStrikes > 0 then
		return false
	end
	local pos = duck.Root.Position
	local floor = math.max(Geo.WaterY, Geo.groundY(pos))
	return pos.Y - Config.Duck.Radius - floor >= J.AirHeight
end

-- Credit a set of tricks to a duck: bonus points (combo-multiplied), one feed row, a callout.
local function credit(duck: Ducks.Duck, tricks: { string })
	if #tricks == 0 or not duck.Model.Parent then
		return
	end
	local now = os.clock()
	local c = combo[duck]
	if c and now - c.Last <= J.Combo.Window then
		c.Count += 1
		c.Last = now
	else
		c = { Count = 1, Last = now }
		combo[duck] = c
	end
	local mult = math.min(1 + J.Combo.Step * (c.Count - 1), J.Combo.Max)
	local base = 0
	local names = {}
	for _, key in tricks do
		local t = (TR :: any)[key]
		if t then
			base += t.Points
			table.insert(names, t.Text)
		end
	end
	local points = math.floor(base * mult + 0.5)
	addPoints(duck, points)
	local tp = duck.Model:GetAttribute("TrickPts")
	duck.Model:SetAttribute("TrickPts", (if type(tp) == "number" then tp else 0) + points)
	feedRemote:FireAllClients(
		Ducks.label(duck),
		duck.Team,
		table.concat(names, " + "),
		if c.Count > 1 then string.format("x%d combo", c.Count) else "",
		points
	)
	trickRemote:FireAllClients(duck.Model, names, points, c.Count)
	local hook = Feel.OnTrick
	if hook then
		local ok, err = pcall(hook, duck, tricks, points)
		if not ok then
			warn("[Feel] OnTrick hook failed:", err)
		end
	end
end

-- Head dribble: one more qualifying moment (a carry touch, or the ball resting on the head)
local function dribbleTick(duck: Ducks.Duck, now: number)
	if stateName() ~= "Playing" then
		return
	end
	local d = dribble[duck]
	if not d or now - d.Last > HD.Gap then
		d = { Start = now, Last = now, Credited = false }
		dribble[duck] = d
		-- the ball can't be on two heads: a new run ends everyone else's
		for other in dribble do
			if other ~= duck then
				dribble[other] = nil
			end
		end
	end
	d.Last = now
	local length = now - d.Start
	local best = duck.Model:GetAttribute("DribbleBest")
	local rounded = math.floor(length * 10) / 10
	if type(best) ~= "number" or rounded > best then
		duck.Model:SetAttribute("DribbleBest", rounded)
	end
	if not d.Credited and length >= HD.Time then
		d.Credited = true
		credit(duck, { "HeadDribble" })
	end
end

local function onCarry(duck: Ducks.Duck)
	dribbleTick(duck, os.clock())
end

-- the ball sitting on a duck's head counts as dribbling it
local function watchHeads(now: number)
	local root = Ball.Root
	if not root or not Ball.Live then
		return
	end
	local bpos = root.Position
	local bottom = bpos.Y - Config.Ball.Radius
	for _, duck in Ducks.List do
		if not duck.Frozen then
			local dpos = duck.Root.Position
			local top = dpos.Y + Config.Duck.Radius
			local above = bottom - top
			if above >= -HD.RestHeight and above <= HD.RestHeight then
				local flatOff = Vector3.new(bpos.X - dpos.X, 0, bpos.Z - dpos.Z).Magnitude
				if flatOff <= HD.RestFlat then
					dribbleTick(duck, now)
				end
			end
		end
	end
end

-- Kid add: a team that concedes ConcededInARow goals in a row has its humans skip replays
-- automatically (Player attribute AutoSkipReplay; Match counts it as their skip vote) until it scores
local function autoSkipLimit(): number
	local r = (Config :: any).Replay
	local a = r and r.AutoSkip
	local n = a and a.ConcededInARow
	return if type(n) == "number" then n else 2
end

local function setAutoSkip(team: string, on: boolean)
	for _, d in Ducks.List do
		local p = d.Player
		if p and d.Team == team and p:GetAttribute("AutoSkipReplay") ~= on then
			p:SetAttribute("AutoSkipReplay", on)
		end
	end
end

local function clearAutoSkip()
	table.clear(concededRow)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("AutoSkipReplay") ~= nil then
			p:SetAttribute("AutoSkipReplay", nil)
		end
	end
end

local function trackConceded(scoringTeam: string)
	if not badgesAllowed() then
		return -- not in the tutorial
	end
	concededRow[scoringTeam] = 0
	setAutoSkip(scoringTeam, false)
	for name in Config.Teams do
		if name ~= scoringTeam then
			concededRow[name] = (concededRow[name] or 0) + 1
			if concededRow[name] >= autoSkipLimit() then
				setAutoSkip(name, true)
			end
		end
	end
end

local function onTouched(duck: Ducks.Duck, _before: Vector3, after: Vector3, kind: string)
	local now = os.clock()
	local pos = duck.Root.Position
	local tricks: { string } = {}
	local speed = after.Magnitude
	local inAir = airborne(duck)
	if kind == "save" then
		if inAir then
			table.insert(tricks, "SuperSave")
		end
		credit(duck, tricks)
		lastTouch[duck] = nil
		return
	end
	if inAir then
		table.insert(tricks, "Aerial")
	end
	if now - (lastDeep[duck] or -math.huge) <= J.DiveWindow then
		table.insert(tricks, "Dive")
	end
	local attackSign = -Config.Teams[duck.Team].Sign
	if (pos - Geo.goalTarget(attackSign)).Magnitude >= J.LongDistance then
		table.insert(tricks, "Long")
	end
	if speed >= J.ScreamerSpeed then
		table.insert(tricks, "Screamer")
	end
	if kind == "shot" then
		-- an on-target shot: credit now (a long shot or screamer only counts when it's on target)
		credit(duck, tricks)
		if speed >= J.ScreamerSpeed then
			award(duck, "Screamer")
		end
		lastTouch[duck] = { Time = now, Tricks = tricks, Credited = true, Speed = speed }
	else
		-- a plain touch: remember it; tricks are credited only if it goes in (or a later detection)
		lastTouch[duck] = { Time = now, Tricks = tricks, Credited = false, Speed = speed }
	end
end

local function onGoal(scoringTeam: string, scorer: Ducks.Duck?, _assist: Ducks.Duck?, _speed: number, touches: { Match.Touch })
	trackConceded(scoringTeam)
	table.clear(dribble)
	if not scorer then
		return
	end
	local now = os.clock()
	local info = lastTouch[scorer]
	local tricks: { string } = {}
	local aerial = false
	if info and now - info.Time <= J.GoalCreditWindow then
		aerial = table.find(info.Tricks, "Aerial") ~= nil
		if not info.Credited then
			for _, t in info.Tricks do
				table.insert(tricks, t)
			end
			info.Credited = true
			if info.Speed >= J.ScreamerSpeed then
				award(scorer, "Screamer")
			end
		end
	end
	-- teamwork: enough different teammates touched it in the run-up
	local seen: { [Ducks.Duck]: boolean } = {}
	local count = 0
	for i = #touches, 1, -1 do
		local t = touches[i]
		if now - t.Time > J.TeamworkWindow then
			break
		end
		if t.Team == scoringTeam and not seen[t.Duck] then
			seen[t.Duck] = true
			count += 1
		end
	end
	if count >= J.TeamworkDucks then
		table.insert(tricks, "Teamwork")
	end
	-- scored while play ran on past 0:00 (Match.Buzzer)
	if matchState:GetAttribute("Buzzer") == true then
		table.insert(tricks, "BuzzerBeater")
	end
	credit(scorer, tricks)

	award(scorer, "FirstDunk")
	if aerial then
		award(scorer, "AerialDunk")
	end
	local goals = scorer.Model:GetAttribute("Goals")
	if type(goals) == "number" and goals >= 3 then
		award(scorer, "HatTrick")
	end
	-- the near-miss watcher must not call this one a miss
	for _, n in near do
		n.Inside = false
	end
end

-- Near misses: the ball comes close to a goal mouth fast and leaves without going in.
local function watchNearMiss()
	local root = Ball.Root
	if not root or not Ball.Live or stateName() ~= "Playing" then
		for _, n in near do
			n.Inside = false
		end
		return
	end
	local pos = root.Position
	local speed = root.AssemblyLinearVelocity.Magnitude
	local now = os.clock()
	-- follows the goal size (Config.Goal is still being tuned)
	local radius = Config.Goal.MouthRadius + J.NearMiss.Extra
	for sign, n in near do
		local d = (pos - Geo.goalTarget(sign)).Magnitude
		if d <= radius then
			if not n.Inside then
				n.Inside = true
				n.Fast = false
			end
			-- only a ball heading at the mouth counts (not a clearance out of the goal area)
			if speed >= J.NearMiss.MinSpeed and root.AssemblyLinearVelocity:Dot(Geo.goalTarget(sign) - pos) > 0 then
				n.Fast = true
			end
		elseif n.Inside and d >= radius + J.NearMiss.Leave then
			n.Inside = false
			if n.Fast and now - n.Last >= J.NearMiss.Cooldown then
				n.Last = now
				nearRemote:FireAllClients(sign, pos)
			end
		end
	end
end

-- match stats Match keeps (Bursts: Splash Star award and quest; Strips: quest), guarded
local function matchStat(duck: Ducks.Duck, stat: string)
	local fn = (Match :: any).addDuckStat
	if fn and stateName() == "Playing" then
		pcall(fn, duck, stat, 1)
	end
end

local function onHeartbeat()
	local now = os.clock()
	for _, duck in Ducks.List do
		local pos = duck.Root.Position
		if pos.Y < Geo.WaterY - J.DiveDepth and Geo.signedDistance(pos) < 0 then
			lastDeep[duck] = now
			burstReady[duck] = true
		elseif
			burstReady[duck]
			and pos.Y - Config.Duck.Radius > Geo.WaterY + BURST.Height
			and duck.Root.AssemblyLinearVelocity.Y > BURST.MinRise
		then
			-- out of a deep dive and flying up: a burst
			burstReady[duck] = nil
			if now - (lastDeep[duck] or -math.huge) <= BURST.Window then
				matchStat(duck, "Bursts")
			end
		end
		-- a new boost strip ride
		local strip = not duck.Frozen and Geo.boostStripAt(pos, Config.Duck.Radius) ~= nil
		if strip and not onStrip[duck] then
			matchStat(duck, "Strips")
		end
		onStrip[duck] = strip or nil
	end
	watchNearMiss()
	watchHeads(now)
end

-- Results: win badges and streaks (streaks count within this server visit only)
local function onResults()
	if not badgesAllowed() then
		return
	end
	local winner = matchState:GetAttribute("Winner")
	for _, duck in Ducks.List do
		local p = duck.Player
		if p then
			if duck.Team == winner then
				winStreak[p] = (winStreak[p] or 0) + 1
				Badges.award(p, "FirstWin")
				if winStreak[p] >= Config.Badges.HotStreakWins then
					Badges.award(p, "HotStreak")
				end
			else
				winStreak[p] = 0
			end
		end
	end
end

-- forget ducks that left (their tables are keyed by the duck)
local function prune()
	local alive: { [Ducks.Duck]: boolean } = {}
	for _, d in Ducks.List do
		alive[d] = true
	end
	for d in lastTouch do
		if not alive[d] then
			lastTouch[d] = nil
		end
	end
	for d in lastDeep do
		if not alive[d] then
			lastDeep[d] = nil
		end
	end
	for d in combo do
		if not alive[d] then
			combo[d] = nil
		end
	end
	for d in dribble do
		if not alive[d] then
			dribble[d] = nil
		end
	end
	for d in burstReady do
		if not alive[d] then
			burstReady[d] = nil
		end
	end
	for d in onStrip do
		if not alive[d] then
			onStrip[d] = nil
		end
	end
end

function Feel.start()
	matchState = ReplicatedStorage:WaitForChild("Match") :: Configuration
	trickRemote = Net.get(Net.Feel.Trick)
	nearRemote = Net.get(Net.Feel.NearMiss)
	feedRemote = Net.get(Net.ToClient.Feed)
	Match.OnTouched = onTouched
	Match.OnGoalScored = onGoal
	Ball.OnDribble = onCarry
	Bonk.start()
	RunService.Heartbeat:Connect(onHeartbeat)
	matchState:GetAttributeChangedSignal("State"):Connect(function()
		local s = stateName()
		if s == "Results" then
			-- Match sets Winner right after the state: read it once that has happened
			task.defer(onResults)
			clearAutoSkip()
		elseif s == "Countdown" or s == "Playing" then
			-- a new round (fresh round for a newcomer, or a restart) starts with no auto-skip
			local id = Match.matchId()
			if id ~= autoSkipRound then
				autoSkipRound = id
				clearAutoSkip()
			end
		end
		if s == "Countdown" then
			-- a fresh kickoff breaks every combo
			table.clear(combo)
			table.clear(lastTouch)
			table.clear(dribble)
			prune()
		end
	end)
	-- First Splash: a player's first match (their duck appears)
	local function badgeNewDucks()
		if not badgesAllowed() then
			return
		end
		for _, duck in Ducks.List do
			if duck.Player then
				Badges.award(duck.Player, "FirstSplash")
			end
		end
	end
	matchState:GetAttributeChangedSignal("State"):Connect(function()
		if stateName() == "Playing" then
			badgeNewDucks()
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		winStreak[p] = nil
	end)
end

return Feel
