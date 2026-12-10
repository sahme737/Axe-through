--!strict
-- Match flow: teams and bot fill, kickoff countdown, clock, goals, the scorer's celebration cutscene,
-- goal replay (both skippable by a majority vote), golden-goal overtime, results.
-- State is published as attributes on ReplicatedStorage.Match for the HUD.
-- Players get a duck only through Match.join (Session calls it when they press Play, or when they
-- arrive in a bot game). The server's mode (Match.configure) decides teams and bot skill:
--   Online   real people balanced over both teams, bots (Session.OnlineDifficulty) fill the rest
--   Bots     every person on Blue, Red bots at the picked difficulty (co-op is the same with a squad)
--   Tutorial no loop and no bots; Tutorial.luau drives the lesson and reuses Match.scoreGoal
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Ball = require(script.Parent:WaitForChild("Ball"))
local Shop = require(script.Parent:WaitForChild("Shop"))
local CutsceneTime = require(Shared:WaitForChild("CutsceneTime"))

local M = Config.Match
local P = Config.Points
local TEAMS = { "Blue", "Red" }

local Match = {}

export type Touch = { Duck: Ducks.Duck, Team: string, Name: string, Time: number }
-- set by Feel (tricks and badges): kind is "save", "shot" or "touch"
Match.OnTouched = nil :: ((duck: Ducks.Duck, before: Vector3, after: Vector3, kind: string) -> ())?
-- scorer/assist are nil for an own goal / no assist; touches is the recent touch history (oldest first)
Match.OnGoalScored = nil :: ((scoringTeam: string, scorer: Ducks.Duck?, assist: Ducks.Duck?, speed: number, touches: { Touch }) -> ())?

local state: Configuration
local goalRemote: RemoteEvent
local feedRemote: RemoteEvent
local endRemote: RemoteEvent
local cutsceneRemote: RemoteEvent
local jumbotron: TextLabel?

local touches: { Touch } = {}
local lastShot: { [Ducks.Duck]: number } = {}
local pendingGoal: number? = nil -- goal sign scored into, set by the ball
local score: { [string]: number } = { Blue = 0, Red = 0 }
-- goal replay: players who are done with it (skipped or watched it to the end)
local replayOpen = false
local replayDone: { [Player]: boolean } = {}
local replayWatchers: { [Player]: boolean } = {} -- players who had a duck when the goal went in
local lastSkip: { [Player]: number } = {}
-- celebration cutscene (between the goal banner and the replay): its own skip votes
local cutOpen = false
local cutDone: { [Player]: boolean } = {}
local rng = Random.new()
local mode = { Kind = "Online", Difficulty = Config.Session.OnlineDifficulty }
local loopThread: thread? = nil
local running = false
-- the first person joined a match that had been running without people: start the round again
local freshRound = false

-- Tutorial.luau sets this; in Tutorial mode a goal calls it instead of ending a loop round
Match.OnTutorialGoal = nil :: ((sign: number) -> ())?
Match.OnTutorialTouch = nil :: ((duck: Ducks.Duck) -> ())?

local function setState(name: string)
	state:SetAttribute("State", name)
end

local function updateJumbotron()
	local label = jumbotron
	if not label then
		return
	end
	local clock = state:GetAttribute("Clock")
	local secs = if type(clock) == "number" then clock else 0
	local ot = state:GetAttribute("Overtime") == true
	local timeText = string.format("%s%d:%02d", if ot then "+" else "", secs // 60, secs % 60)
	label.Text = string.format(
		'<font color="#5aa0ff">BLUE %d</font>   %s   <font color="#ff6464">%d RED</font>',
		score.Blue,
		timeText,
		score.Red
	)
end

local function publishScore()
	state:SetAttribute("ScoreBlue", score.Blue)
	state:SetAttribute("ScoreRed", score.Red)
	updateJumbotron()
end

local function addStat(duck: Ducks.Duck, stat: string, amount: number)
	local v = duck.Model:GetAttribute(stat)
	duck.Model:SetAttribute(stat, (if type(v) == "number" then v else 0) + amount)
end

local function feed(duck: Ducks.Duck, kind: string, detail: string, points: number)
	feedRemote:FireAllClients(duck.Name, duck.Team, kind, detail, points)
end

----------------------------------------------------------------------------------------------------
-- Teams and bots
----------------------------------------------------------------------------------------------------

local function usedNames(): { [string]: boolean }
	local used = {}
	for _, d in Ducks.List do
		used[d.Name] = true
	end
	return used
end

local function spawnBot(team: string, slot: number): Ducks.Duck
	local used = usedNames()
	local name = "Duck"
	local pool = table.clone(Config.Bots.Names)
	while #pool > 0 do
		local pick = table.remove(pool, rng:NextInteger(1, #pool)) :: string
		if not used[pick] then
			name = pick
			break
		end
	end
	local duck = Ducks.spawn(team, name, slot, nil, Shop.botLook())
	-- skill preset for Bots.luau
	local skill = Config.Session.OnlineDifficulty
	if mode.Kind == "Bots" then
		skill = if team == "Red" then mode.Difficulty else Config.Session.TeammateDifficulty
	end
	duck.Model:SetAttribute("Skill", skill)
	return duck
end

local function slotOwner(team: string, slot: number): Ducks.Duck?
	for _, d in Ducks.List do
		if d.Team == team and d.Slot == slot then
			return d
		end
	end
	return nil
end

local function fillBots()
	for _, team in TEAMS do
		for slot = 1, M.TeamSize do
			if not slotOwner(team, slot) then
				local bot = spawnBot(team, slot)
				local current = state:GetAttribute("State")
				if current == "Playing" or current == "Goal" then
					Ducks.unfreeze(bot)
				end
			end
		end
	end
end

local function humans(team: string): number
	local n = 0
	for _, d in Ducks.List do
		if d.Team == team and d.Player then
			n += 1
		end
	end
	return n
end

local function liveState(): boolean
	local current = state:GetAttribute("State")
	return current == "Playing" or current == "Goal"
end

-- A duck took another's place (a person replacing a bot, or a bot replacing someone who left):
-- its recent ball touches carry over, so goal and assist credit survive the swap.
local function handOver(old: Ducks.Duck, new: Ducks.Duck)
	for _, t in touches do
		if t.Duck == old then
			t.Duck = new
			t.Name = new.Name
		end
	end
	lastShot[new] = lastShot[old]
	lastShot[old] = nil
end

-- Takes a bot's place on `team`. Returns the slot (and the bot it removed), or nil when the team
-- is all people.
local function takeBotSlot(team: string): (number?, Ducks.Duck?)
	for s = 1, M.TeamSize do
		local d = slotOwner(team, s)
		if d and d.IsBot then
			Ducks.remove(d)
			return s, d
		elseif not d then
			return s, nil
		end
	end
	return nil, nil
end

local function anyHuman(): boolean
	for _, d in Ducks.List do
		if d.Player then
			return true
		end
	end
	return false
end

-- Has this round's clock started (or the round otherwise moved on from a clean kickoff)?
local function roundStarted(): boolean
	local current = state:GetAttribute("State")
	return current == "Playing"
		or current == "Goal"
		or current == "Replay"
		or current == "Results"
		or score.Blue + score.Red > 0
		or state:GetAttribute("Clock") ~= M.Length
		or state:GetAttribute("Overtime") == true
end

-- Gives a player a duck on `team` and `slot` (the slot must be free). Used by join and the tutorial.
function Match.spawnPlayerDuck(player: Player, team: string, slot: number): Ducks.Duck
	player:SetAttribute("Team", team)
	local duck = Ducks.spawn(team, player.DisplayName, slot, player, Shop.lookFor(player))
	Shop.onDuckSpawned(duck)
	player:SetAttribute("InMatch", true)
	player:SetAttribute("MatchJoinedAt", os.time()) -- for rewards: time actually in the match
	return duck
end

-- Puts a player into this server's match. Returns false (and a reason) when there's no room.
function Match.join(player: Player): (boolean, string?)
	if Ducks.forPlayer(player) then
		return true, nil
	end
	if mode.Kind == "Tutorial" then
		return false, "tutorial"
	end
	local first = if mode.Kind == "Bots"
		then "Blue"
		elseif humans("Blue") <= humans("Red") then "Blue"
		else "Red"
	local team = first
	local wasEmpty = not anyHuman()
	local slot, replaced = takeBotSlot(team)
	if not slot then
		-- team full of people: try the other team
		team = if first == "Blue" then "Red" else "Blue"
		slot, replaced = takeBotSlot(team)
	end
	if not slot then
		return false, "full"
	end
	local duck = Match.spawnPlayerDuck(player, team, slot)
	if replaced then
		handOver(replaced, duck)
	end
	if running and wasEmpty and roundStarted() then
		-- bots had the pool to themselves: the first person gets a fresh round (the loop restarts it)
		freshRound = true
	end
	if running and liveState() then
		Ducks.unfreeze(duck)
	end
	return true, nil
end

-- Takes a player's duck out (back to the home screen, or they left). A bot takes the spot while a
-- match is running.
function Match.leave(player: Player)
	replayDone[player] = nil
	replayWatchers[player] = nil
	cutDone[player] = nil
	for _, d in table.clone(Ducks.List) do
		if d.Player == player or (d.Player == nil and not d.IsBot) then
			local team, slot = d.Team, d.Slot
			Ducks.remove(d)
			if running and not slotOwner(team, slot) then
				local bot = spawnBot(team, slot)
				handOver(d, bot)
				if liveState() then
					Ducks.unfreeze(bot)
				end
			end
		end
	end
	if player.Parent then
		player:SetAttribute("InMatch", false)
	end
end

local function onPlayerRemoving(player: Player)
	Match.leave(player)
	lastSkip[player] = nil
end

----------------------------------------------------------------------------------------------------
-- Touches, shots, saves, goals
----------------------------------------------------------------------------------------------------

local function onTouch(duck: Ducks.Duck, before: Vector3, after: Vector3)
	local tutorialTouch = Match.OnTutorialTouch
	if mode.Kind == "Tutorial" and tutorialTouch then
		tutorialTouch(duck)
	end
	local now = os.clock()
	table.insert(touches, { Duck = duck, Team = duck.Team, Name = duck.Name, Time = now })
	if #touches > 12 then
		table.remove(touches, 1)
	end
	addStat(duck, "Points", P.Touch)
	local team = Config.Teams[duck.Team]
	local root = Ball.Root
	if not root then
		return
	end
	local pos = root.Position
	-- save: the ball was going into our goal and now isn't
	if Ball.headingInto(team.Sign, pos, before, P.ShotLookahead) and not Ball.headingInto(team.Sign, pos, after, P.ShotLookahead) then
		addStat(duck, "Saves", 1)
		addStat(duck, "Points", P.Save)
		feed(duck, "SAVE", "", P.Save)
		local cb = Match.OnTouched
		if cb then
			cb(duck, before, after, "save")
		end
		return
	end
	-- shot: now heading into their goal, and it wasn't before
	local attackSign = -team.Sign
	if
		now - (lastShot[duck] or 0) > 1
		and Ball.headingInto(attackSign, pos, after, P.ShotLookahead)
		and not Ball.headingInto(attackSign, pos, before, P.ShotLookahead)
	then
		lastShot[duck] = now
		addStat(duck, "Shots", 1)
		addStat(duck, "Points", P.Shot)
		feed(duck, "SHOT", string.format("%d km/h [predicted]", math.floor(after.Magnitude + 0.5)), P.Shot)
		local cb = Match.OnTouched
		if cb then
			cb(duck, before, after, "shot")
		end
		return
	end
	local cb = Match.OnTouched
	if cb then
		cb(duck, before, after, "touch")
	end
end

local function awardGoal(goalSign: number): (string?, Model?)
	local root = Ball.Root
	local speed = if root then root.AssemblyLinearVelocity.Magnitude else 0
	local pos = if root then root.Position else Vector3.zero
	-- the goal at sign -1 is Blue's, so a ball in it scores for Red
	local scoring = if goalSign < 0 then "Red" else "Blue"
	score[scoring] += 1
	publishScore()

	local scorer: Touch? = nil
	local assist: Touch? = nil
	for i = #touches, 1, -1 do
		local t = touches[i]
		-- (a duck that left with no replacement is skipped: credit walks back to a live toucher)
		if t.Team == scoring and t.Duck.Model.Parent then
			if not scorer then
				scorer = t
			elseif t.Duck ~= scorer.Duck and scorer.Time - t.Time <= P.AssistWindow then
				assist = t
				break
			end
		end
	end
	local scorerName = "Own goal"
	local assistName = ""
	if scorer and scorer.Duck.Model.Parent then
		scorerName = scorer.Name
		addStat(scorer.Duck, "Goals", 1)
		addStat(scorer.Duck, "Points", P.Goal)
		feed(scorer.Duck, "GOAL", string.format("%d km/h", math.floor(speed + 0.5)), P.Goal)
	end
	if assist and assist.Duck.Model.Parent then
		assistName = assist.Name
		addStat(assist.Duck, "Assists", 1)
		addStat(assist.Duck, "Points", P.Assist)
		feed(assist.Duck, "ASSIST", "", P.Assist)
	end
	-- the scorer's celebration cutscene (Config.Cutscene), announced just before the goal so every
	-- client knows the banner is short and what to stage
	local celebration: string? = nil
	local scorerDuck = if scorer and scorer.Duck.Model.Parent then scorer.Duck else nil
	if scorerDuck and Config.Cutscene.Enabled then
		local id = scorerDuck.Model:GetAttribute("Celebration")
		if type(id) == "string" and Config.Cutscene.Moves[id] ~= nil then
			celebration = id
			local mates: { Model } = {}
			local foes: { Model } = {}
			for _, d in Ducks.List do
				if d ~= scorerDuck and d.Model.Parent then
					table.insert(if d.Team == scoring then mates else foes, d.Model)
				end
			end
			cutsceneRemote:FireAllClients(id, scorerDuck.Model, mates, foes, goalSign, scoring, M.GoalBanner)
		end
	end
	goalRemote:FireAllClients(scoring, scorerName, assistName, math.floor(speed + 0.5), pos)
	-- the scorer's dunk explosion (shop cosmetic), drawn by every client during the celebration
	Shop.celebrate(if scorer and scorer.Duck.Model.Parent then scorer.Duck else nil, goalSign, scoring)
	local cb = Match.OnGoalScored
	if cb then
		cb(
			scoring,
			if scorer and scorer.Duck.Model.Parent then scorer.Duck else nil,
			if assist and assist.Duck.Model.Parent then assist.Duck else nil,
			speed,
			touches
		)
	end
	return celebration, if scorerDuck then scorerDuck.Model else nil
end

----------------------------------------------------------------------------------------------------
-- Flow
----------------------------------------------------------------------------------------------------

local function kickoff()
	table.clear(touches)
	pendingGoal = nil
	Ball.reset(rng:NextInteger(1, #Config.Colors.BallPanels))
	Ducks.placeAll()
	setState("Countdown")
	for n = M.CountdownTime, 1, -1 do
		state:SetAttribute("Countdown", n)
		task.wait(1)
	end
	state:SetAttribute("Countdown", 0)
	Ducks.unfreezeAll()
	Ball.release()
	setState("Playing")
end

-- Runs the clock until a goal or time-up. Returns "goal" or "time".
local function play(): string
	local overtime = state:GetAttribute("Overtime") == true
	local last = os.clock()
	local acc = 0
	while true do
		task.wait(0.05)
		if pendingGoal then
			return "goal"
		end
		if freshRound then
			return "restart"
		end
		local now = os.clock()
		acc += now - last
		last = now
		while acc >= 1 do
			acc -= 1
			local clock = state:GetAttribute("Clock")
			local c = if type(clock) == "number" then clock else 0
			if overtime then
				state:SetAttribute("Clock", c + 1)
			else
				c = math.max(0, c - 1)
				state:SetAttribute("Clock", c)
				if c <= 0 then
					updateJumbotron()
					return "time"
				end
			end
			updateJumbotron()
		end
	end
end

-- Skip votes. Only the people who had a duck when the goal went in vote (bots don't; anyone who
-- joined after has nothing to watch). A phase ends once MORE than SkipShare of them are done:
-- skipped, watched the replay to the end, or set to skip automatically (AutoSkipReplay).
local function voteCount(done: { [Player]: boolean }): (number, number)
	local n, yes = 0, 0
	for p in replayWatchers do
		if p.Parent then
			n += 1
			if done[p] or p:GetAttribute("AutoSkipReplay") == true then
				yes += 1
			end
		end
	end
	local need = math.min(n, math.floor(n * M.SkipShare) + 1)
	return yes, need
end

-- publishes the open phase's count for the HUD's skip pill; true when the majority is reached
local function majority(done: { [Player]: boolean }): boolean
	local yes, need = voteCount(done)
	state:SetAttribute("SkipVotes", yes)
	state:SetAttribute("SkipNeeded", need)
	return yes >= need
end

-- A skip vote (or "done with the replay"). `phase` is "Celebrate" or "Replay" (anything else counts
-- as "Replay"); a vote only counts for the phase that is open, once per player per phase, and
-- requests faster than SkipCooldown are dropped.
local function onSkipReplay(player: Player, phase: unknown)
	local now = os.clock()
	if now - (lastSkip[player] or -math.huge) < Config.Replay.SkipCooldown then
		return
	end
	lastSkip[player] = now
	if not replayWatchers[player] then
		return
	end
	if phase == "Celebrate" then
		if cutOpen and not cutDone[player] then
			cutDone[player] = true
			majority(cutDone)
		end
	elseif replayOpen and not replayDone[player] then
		replayDone[player] = true
		if state:GetAttribute("State") == "Replay" then
			majority(replayDone)
		end
	end
end

-- After the goal banner: every client plays the scorer's celebration (local clones, GoalCutscene).
-- The match stays in State "Goal" with the Match attribute Cutscene set to the celebration's id; the
-- phase ends after the move's Length or as soon as a majority skips.
local function celebrate(id: string)
	local move = Config.Cutscene.Moves[id]
	if not move then
		return
	end
	table.clear(cutDone)
	cutOpen = true
	state:SetAttribute("Cutscene", id)
	majority(cutDone)
	local length = CutsceneTime.realLength(move) + Config.Cutscene.EndSlack -- slow motion included
	local start = os.clock()
	while os.clock() - start < length do
		task.wait(0.1)
		if majority(cutDone) then
			break
		end
	end
	cutOpen = false
	table.clear(cutDone)
	state:SetAttribute("Cutscene", "")
end

-- After the DUNCK banner and the white flash: clients play the goal replay. The ducks wait on their
-- kickoff spots (the ball stays in the funnel) and the clock is stopped; the phase ends after
-- ReplayTime or as soon as a majority of the players is done with it.
local function replay()
	if Config.Replay.Enabled and M.ReplayTime > 0 then
		majority(replayDone)
		setState("Replay")
		Ducks.placeAll()
		local start = os.clock()
		while os.clock() - start < M.ReplayTime do
			task.wait(0.1)
			if majority(replayDone) then
				break
			end
		end
	end
	replayOpen = false
	table.clear(replayDone)
	table.clear(replayWatchers)
end

local function resetStats()
	for _, d in Ducks.List do
		for _, stat in { "Points", "Goals", "Assists", "Saves", "Shots" } do
			d.Model:SetAttribute(stat, 0)
		end
		Ducks.resetActivity(d)
	end
	table.clear(lastShot)
	score.Blue, score.Red = 0, 0
	state:SetAttribute("Overtime", false)
	state:SetAttribute("Clock", M.Length)
	state:SetAttribute("Winner", "")
	publishScore()
end

local function results()
	Ducks.freezeAll()
	Ball.hold()
	setState("Results")
	local winner = if score.Blue > score.Red then "Blue" elseif score.Red > score.Blue then "Red" else "Draw"
	state:SetAttribute("Winner", winner)
	local mvp: Ducks.Duck? = nil
	local best = -1
	for _, d in Ducks.List do
		local pts = d.Model:GetAttribute("Points")
		local v = if type(pts) == "number" then pts else 0
		-- MVP comes from the winning team when there is one
		if (winner == "Draw" or d.Team == winner) and v > best then
			best = v
			mvp = d
		end
	end
	endRemote:FireAllClients(winner, if mvp then mvp.Name else "")
	-- bot games pay less Bread on easier levels (the chest is the same)
	local scale = if mode.Kind == "Bots" then Config.Shop.Rewards.BotDifficultyScale[mode.Difficulty] or 1 else 1
	Shop.rewardMatch(winner, mvp, scale)
end

-- The whole goal sequence: hold the ball, DUNCK banner, the scorer's celebration cutscene (when
-- there is a scorer), then the goal replay (the Replay phase); both have skip votes. Yields until
-- it's over. The tutorial calls it too.
function Match.scoreGoal(sign: number)
	-- (the ball is already being swallowed: Ball.OnGoal started it)
	-- votes are open from the goal: a client may finish its replay just as the server's
	-- Replay phase starts
	table.clear(replayDone)
	table.clear(replayWatchers)
	for _, d in Ducks.List do
		local p = d.Player
		if p then
			replayWatchers[p] = true
		end
	end
	replayOpen = true
	setState("Goal")
	local celebration, scorerModel = awardGoal(sign)
	if celebration then
		task.wait(M.GoalBanner)
		-- (a scorer who left during the banner has nothing to stage: straight to the replay)
		if scorerModel and scorerModel.Parent then
			celebrate(celebration)
		end
	else
		task.wait(M.GoalCelebration)
	end
	replay()
end

-- A fresh round was asked for (Match.join): clear the flag and reset the score and clock.
local function takeFresh(): boolean
	if not freshRound then
		return false
	end
	freshRound = false
	resetStats()
	return true
end

local function loop()
	while true do
		if mode.Kind == "Bots" and not anyHuman() then
			-- a bot game waits for its first person's duck (their profile may still be loading):
			-- the clock doesn't run for an empty pool. Squad mates arriving later just join in.
			setState("Waiting")
			while not anyHuman() do
				task.wait(0.25)
			end
		end
		freshRound = false
		resetStats()
		local over = false
		while not over do
			kickoff()
			takeFresh() -- joined during the countdown: the clock starts full
			local result = play()
			if result == "restart" then
				takeFresh() -- back to a fresh kickoff with a clean score and clock
			elseif result == "goal" then
				local sign = pendingGoal
				if sign then
					Match.scoreGoal(sign)
				end
				local mercy = M.MercyGoals > 0 and math.abs(score.Blue - score.Red) >= M.MercyGoals
				-- someone arrived during the goal: takeFresh resets, and the next kickoff starts a new round
				if not takeFresh() and (state:GetAttribute("Overtime") == true or mercy) then
					over = true
				end
			else
				if score.Blue == score.Red then
					state:SetAttribute("Overtime", true)
					state:SetAttribute("Clock", 0)
				else
					over = true
				end
			end
		end
		results()
		local shown = os.clock()
		while os.clock() - shown < M.ResultsTime and not freshRound do
			task.wait(0.1)
		end
	end
end

function Match.kind(): string
	return mode.Kind
end

function Match.difficulty(): string
	return mode.Difficulty
end

function Match.setState(name: string)
	setState(name)
end

function Match.resetScore()
	resetStats()
end

-- Sets the mode for the next Match.begin. Unknown difficulties fall back to the default.
function Match.configure(kind: string, difficulty: string?)
	mode.Kind = kind
	local d = difficulty or Config.Session.DefaultDifficulty
	if not table.find(Config.Difficulty.Order, d) then
		d = Config.Session.DefaultDifficulty
	end
	mode.Difficulty = if kind == "Online" then Config.Session.OnlineDifficulty else d
	state:SetAttribute("Kind", kind)
	state:SetAttribute("Difficulty", mode.Difficulty)
end

-- Stops the match loop and clears every duck (people go back to having none). Used when the server
-- switches mode in place (Studio, or a failed teleport with one person on the server).
function Match.stop()
	local t = loopThread
	loopThread = nil
	running = false
	if t and coroutine.status(t) ~= "dead" and t ~= coroutine.running() then
		task.cancel(t)
	end
	pendingGoal = nil
	replayOpen = false
	table.clear(replayDone)
	table.clear(replayWatchers)
	cutOpen = false
	table.clear(cutDone)
	state:SetAttribute("Cutscene", "")
	table.clear(touches)
	for _, d in table.clone(Ducks.List) do
		local p = d.Player
		Ducks.remove(d)
		if p and p.Parent then
			p:SetAttribute("InMatch", false)
		end
	end
	Ball.reset()
	setState("Waiting")
end

-- Fills empty spots with bots and starts the loop (not in Tutorial mode).
function Match.begin()
	if running or mode.Kind == "Tutorial" then
		return
	end
	running = true
	freshRound = false
	fillBots()
	loopThread = task.spawn(loop)
end

function Match.start(arena: Folder)
	Players.CharacterAutoLoads = false
	state = Instance.new("Configuration")
	state.Name = "Match"
	state:SetAttribute("State", "Waiting")
	state:SetAttribute("Clock", M.Length)
	state:SetAttribute("Countdown", 0)
	state:SetAttribute("Overtime", false)
	state:SetAttribute("ScoreBlue", 0)
	state:SetAttribute("ScoreRed", 0)
	state:SetAttribute("Winner", "")
	state:SetAttribute("TeamSize", M.TeamSize)
	state:SetAttribute("Kind", mode.Kind)
	state:SetAttribute("Difficulty", mode.Difficulty)
	state:SetAttribute("Cutscene", "") -- the celebration cutscene playing (Config.Cutscene.Moves id)
	state:SetAttribute("SkipVotes", 0) -- skip votes in the open celebration/replay phase...
	state:SetAttribute("SkipNeeded", 0) -- ...and how many it takes (a majority)
	state.Parent = ReplicatedStorage

	goalRemote = Net.get(Net.ToClient.Goal)
	feedRemote = Net.get(Net.ToClient.Feed)
	endRemote = Net.get(Net.ToClient.MatchEnd)
	cutsceneRemote = Net.get(Net.ToClient.Cutscene)
	Net.get(Net.ToServer.SkipReplay).OnServerEvent:Connect(onSkipReplay)
	local screen = arena:FindFirstChild("Jumbotron", true)
	if screen then
		local label = screen:FindFirstChild("Score", true)
		if label and label:IsA("TextLabel") then
			jumbotron = label
		end
	end

	Ball.OnTouch = onTouch
	Ball.OnCarry = function(duck: Ducks.Duck)
		-- dribbling: the carrier becomes the last toucher again (goal and assist credit, no points)
		-- if someone else brushed the ball meanwhile; already last, nothing changes
		local last = touches[#touches]
		if last and last.Duck == duck then
			return
		end
		table.insert(touches, { Duck = duck, Team = duck.Team, Name = duck.Name, Time = os.clock() })
		if #touches > 12 then
			table.remove(touches, 1)
		end
	end
	Ball.OnGoal = function(sign: number)
		if state:GetAttribute("State") ~= "Playing" or pendingGoal then
			return
		end
		Ball.swallow(sign) -- drawn smoothly down the funnel (a later reset or moveTo ends it)
		if mode.Kind == "Tutorial" then
			local cb = Match.OnTutorialGoal
			if cb then
				cb(sign)
			end
			return
		end
		pendingGoal = sign
	end

	table.insert(Ducks.OnRemoved, function(duck: Ducks.Duck)
		lastShot[duck] = nil
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Session.start picks the mode and calls Match.begin
end

return Match
