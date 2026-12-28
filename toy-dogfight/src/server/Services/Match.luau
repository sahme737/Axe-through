--!strict
-- The endless match: Warmup, Playing, Finale, Results, again. Owns the one server loop, both scores and every reward's reason.
--   A warmup hit hurts but counts for nothing; during Results nobody can be hurt.
--   Match.phase, Match.clock() (seconds of play, -1 = not playing), Match.live() (counts now), Match.score(team), Match.underdog
--   Match.award(n, reason, parts, xp, score): player score for anyone, parts and XP for people. Match.teamScore(team, points)
--   `ctx.<Service>.step(dt, now)` of the services in STEPS run in that order, each guarded, so one fault never stops the match.
-- MatchState attributes: Underdog (0, 1 or 2: the team being helped), AgainCount and AgainNeed (FLY AGAIN, during Results).
-- `Results` comes at once; its first Config.Match.Phases.endBeat seconds are the winner's, before any card. rows, best first:
--   {slot, name, userId, bot, team, plane, kills, deaths, assists, captures, score, parts, damage, streak}. `parts` = made in flight, before
--   the finish rewards. titles[slot] = text for all twelve; moment = Moments.best.
-- Also loads the services the bootstrap does not name: Moments, Surprises, Secrets.
-- Calls out: Profile.reward(player, reason, parts, xp), Profile.finishMatch(player, {eligible, won, mvp, score, planeId}) -> `Results`.rewards,
--   Profile.records(player, stats),
--   Goals.count(n, "down"|"assist"|"guardDown"|"streak3")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Config = require(Shared.Config.Match)
local Economy = require(Shared.Economy)
local Goals = require(Shared.Config.Goals)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)

local STEPS = { "Bots", "Planes", "Rooms", "Train", "Pickups", "Weapons", "Surprises", "Secrets" }
local EXTRA = { "Moments", "Surprises", "Secrets" }

local Match = {}
Match.phase = "Warmup"
Match.endsAt = 0
Match.id = 0
Match.underdog = 0
Match.faults = 0

local ctx: { [string]: any } = {}
local state: Instance
local score = { 0, 0 }
local homes = { "", "" }
local fraction = { 0, 0 }
local secondAt = 0
local joined: { [number]: number } = {} -- slot -> play second its pilot joined
local faultAt: { [string]: number } = {}
local again: { [Player]: boolean } = {} -- pressed FLY AGAIN
local beatEnds = 0
local warmupAt, warmupEnds = 0, 0 -- its start, and its end if nobody is at the workbench

local function now(): number
	return workspace:GetServerTimeNow()
end

local function scoring(): boolean
	return Match.phase == "Playing" or Match.phase == "Finale"
end
Match.live = scoring

function Match.clock(): number
	return RoomRules.clock(Match.phase, Match.endsAt, now())
end

function Match.score(team: number): number
	return score[team]
end

function Match.home(team: number): string
	return homes[team]
end

function Match.respawnTime(team: number): number
	if Match.underdog == team then
		return Config.Comeback.respawn
	end
	return if Match.phase == "Finale" then Config.Respawn.finaleTime else Config.Respawn.time
end

function Match.teamScore(team: number, points: number)
	if not scoring() then
		return
	end
	fraction[team] += points
	local whole = math.floor(fraction[team] + 1e-6)
	if whole > 0 then
		fraction[team] -= whole
		score[team] += whole
		state:SetAttribute(if team == 1 then "RedScore" else "BlueScore", score[team])
	end
end

function Match.award(n: number, reason: string, parts: number, xp: number, points: number)
	if not scoring() then
		return
	end
	local slot = ctx.Slots.list[n]
	ctx.Slots.add(slot, "Score", points)
	if slot.player then
		if parts > 0 or xp > 0 then
			slot.tally.parts += ctx.Profile.reward(slot.player, reason, parts, xp) or 0
		end
	else
		slot.tally.parts = math.min(slot.tally.parts + parts, Goals.Parts.actionCap)
	end
end

local function earn(n: number, reason: string, points: number)
	local parts, xp = Economy.action(reason)
	Match.award(n, reason, parts, xp, points)
end

-- by 0 = nobody gets it
function Match.downed(n: number, by: number, assists: { number }, pos: Vector3)
	if not scoring() then
		return
	end
	local victim = ctx.Slots.list[n]
	ctx.Slots.add(victim, "Deaths", 1)
	local ended = victim.streak
	victim.streak = 0
	victim.losses += 1
	if by ~= 0 then
		local killer = ctx.Slots.list[by]
		killer.losses = 0
		ctx.Slots.add(killer, "Kills", 1)
		Match.teamScore(killer.team, Config.Score.down)
		earn(by, "down", Config.PlayerScore.down)
		ctx.Goals.count(by, "down")
		if ctx.Rooms.near(pos, Config.Capture.guardRange) then
			Match.award(by, "guardDown", 0, 0, Config.PlayerScore.guardDown)
			ctx.Goals.count(by, "guardDown")
			killer.tally.guards += 1
		end
		if ctx.Planes.list[by].alive then
			killer.streak += 1
			killer.tally.streak = math.max(killer.tally.streak, killer.streak)
			for _, s in Config.Streaks do
				if killer.streak == s.count then
					Broadcast.all("Streak", { slot = by, count = s.count })
					Match.award(by, "streak", s.parts, 0, 0)
				end
			end
			if killer.streak == Config.Streaks[1].count then
				ctx.Goals.count(by, "streak3")
			end
		end
		if ended >= Config.StreakEnder.from then
			Match.award(by, "streakEnd", Config.StreakEnder.parts, 0, Config.StreakEnder.score)
		end
		ctx.Moments.down(by, n, ended)
	end
	for _, who in assists do
		ctx.Slots.add(ctx.Slots.list[who], "Assists", 1)
		earn(who, "assist", Config.PlayerScore.assist)
		ctx.Goals.count(who, "assist")
	end
end

-- People coming and going -----------------------------------------------------------------------------------------------------

function Match.seated(n: number)
	joined[n] = math.max(0, Match.clock())
	ctx.Weapons.lost(n)
	ctx.Planes.spawn(n)
	if Match.phase == "Warmup" and ctx.Slots.newcomer() then -- their first flight: get on with it
		warmupEnds = math.min(warmupEnds, now() + Config.Phases.firstMatchWarmup)
		Match.benches()
	end
end

-- Phases ------------------------------------------------------------------------------------------------------------------------

local function setPhase(phase: string, length: number)
	Match.phase = phase
	Match.endsAt = now() + length
	state:SetAttribute("EndsAt", Match.endsAt)
	state:SetAttribute("Phase", phase)
	Broadcast.all("Phase", { phase = phase, endsAt = Match.endsAt })
end

local function setUnderdog(team: number)
	if Match.underdog ~= team then
		Match.underdog = team
		state:SetAttribute("Underdog", team)
	end
end

local function setEnd(at: number)
	if Match.endsAt ~= at then
		Match.endsAt = at
		state:SetAttribute("EndsAt", at)
	end
end

-- FLY AGAIN: once every seated person has pressed it, the next match comes in a moment. Called again when somebody sits or leaves.
function Match.recount()
	local need, count = 0, 0
	if Match.phase == "Results" then
		for _, s in ctx.Slots.list do
			if s.player then
				need += 1
				count += if again[s.player] then 1 else 0
			end
		end
	end
	state:SetAttribute("AgainNeed", need)
	state:SetAttribute("AgainCount", count)
	if need > 0 and count == need then
		local soon = math.max(now(), beatEnds) + Config.Phases.again
		if soon < Match.endsAt then
			setEnd(soon)
		end
	end
end

-- Warmup waits a while for people at the workbench. Called when one opens or closes it, or leaves.
function Match.benches()
	if Match.phase ~= "Warmup" then
		return
	end
	local P = Config.Phases
	local most = warmupAt + P.benchWarmup
	for _, s in ctx.Slots.list do
		if s.player and s.busy then
			setEnd(math.max(warmupEnds, most))
			return
		end
	end
	setEnd(if Match.endsAt > warmupEnds then math.min(Match.endsAt, math.max(warmupEnds, now() + P.benchClosed)) else warmupEnds)
end

local function clearField()
	score = { 0, 0 }
	fraction = { 0, 0 }
	state:SetAttribute("RedScore", 0)
	state:SetAttribute("BlueScore", 0)
	setUnderdog(0)
	ctx.Moments.reset()
	ctx.Surprises.reset()
	ctx.Weapons.clear()
	ctx.Train.reset()
	ctx.Pickups.reset()
	ctx.Rooms.reset(homes[1], homes[2])
	for _, slot in ctx.Slots.list do
		ctx.Slots.clearStats(slot)
	end
end

local function warmup()
	Match.id += 1
	homes[1], homes[2] = RoomRules.homes(Match.id)
	state:SetAttribute("MatchId", Match.id)
	state:SetAttribute("RedHome", homes[1])
	state:SetAttribute("BlueHome", homes[2])
	ctx.Slots.rebalance()
	clearField()
	local P = Config.Phases
	local length = if ctx.Slots.newcomer() then P.firstMatchWarmup else P.warmup
	warmupAt = now()
	warmupEnds = warmupAt + length
	setPhase("Warmup", length)
	Match.benches()
	table.clear(again)
	Match.recount()
	ctx.Planes.reset()
end

local function play()
	clearField()
	ctx.Surprises.play(now())
	secondAt = now() + 1
	for n = 1, Config.Seats do
		joined[n] = 0
	end
	setPhase("Playing", Config.Phases.playing)
	ctx.Planes.reset()
end

local function totals(team: number): { [string]: number }
	local rooms, captures, downs = 0, 0, 0
	for _, owner in ctx.Rooms.owners do
		rooms += if owner == team then 1 else 0
	end
	for _, s in ctx.Slots.list do
		if s.team == team then
			captures += s.attrs.Captures
			downs += s.attrs.Kills
		end
	end
	return { rooms = rooms, captures = captures, downs = downs }
end

local function winner(): number
	if score[1] ~= score[2] then
		return if score[1] > score[2] then 1 else 2
	end
	local red, blue = totals(1), totals(2)
	for _, key in Config.Score.tieBreak do
		if red[key] ~= blue[key] then
			return if red[key] > blue[key] then 1 else 2
		end
	end
	return 0
end

-- The slot of the best pilot so far, 0 while nobody has scored
function Match.star(): number
	local function best(people: boolean): number
		local list: { any } = {}
		for _, s in ctx.Slots.list do
			if s.attrs.Score > 0 and (not people or (s.player and s.attrs.Score >= Config.MvpLeast)) then
				table.insert(list, s)
			end
		end
		table.sort(list, function(x: any, y: any)
			local a, b = x.attrs, y.attrs
			if a.Score ~= b.Score then
				return a.Score > b.Score
			elseif a.Captures ~= b.Captures then
				return a.Captures > b.Captures
			elseif a.Kills ~= b.Kills then
				return a.Kills > b.Kills
			elseif a.Deaths ~= b.Deaths then
				return a.Deaths < b.Deaths
			end
			return x.n < y.n
		end)
		return if list[1] then list[1].n else 0
	end
	local star = if Config.MvpBotsAllowed then 0 else best(true)
	return if star ~= 0 then star else best(false)
end

-- True or not given: the best of their own team, or tied for it
local function titles(): { string }
	local full = Config.Phases.playing / 2
	local value: { { [string]: number } } = {}
	for n, s in ctx.Slots.list do
		local a, t = s.attrs, s.tally
		value[n] = {
			kills = a.Kills,
			captures = a.Captures,
			assists = a.Assists,
			guards = t.guards,
			dodges = t.dodges,
			drops = t.drops,
			safe = if (joined[n] or 0) <= full then -a.Deaths else -math.huge,
		}
	end
	local out: { string } = {}
	for n, s in ctx.Slots.list do
		out[n] = Config.TitleFallback
		for _, title in Config.Titles do
			local mine, best = value[n][title.stat], -math.huge
			for m, other in ctx.Slots.list do
				best = if other.team == s.team then math.max(best, value[m][title.stat]) else best
			end
			if mine >= title.least and mine == best then
				out[n] = title.text
				break
			end
		end
	end
	return out
end

local function results()
	local won, star = winner(), Match.star()
	beatEnds = now() + Config.Phases.endBeat
	table.clear(again)
	setPhase("Results", Config.Phases.results)
	Match.recount()
	setUnderdog(0)
	ctx.Weapons.clear()
	ctx.Train.reset()
	local rows: { any } = {}
	for _, s in ctx.Slots.list do
		local a = s.attrs
		table.insert(rows, {
			slot = s.n,
			name = a.Name,
			userId = a.UserId,
			bot = s.player == nil,
			team = s.team,
			plane = a.PlaneId,
			kills = a.Kills,
			deaths = a.Deaths,
			assists = a.Assists,
			captures = a.Captures,
			score = a.Score,
			parts = s.tally.parts,
			damage = math.round(s.tally.damage),
			streak = s.tally.streak, -- best of this match
		})
	end
	table.sort(rows, function(x: any, y: any)
		if x.score ~= y.score then
			return x.score > y.score
		end
		return x.slot < y.slot
	end)
	local length = Config.Phases.playing + Config.Phases.finale
	local named, moment = titles(), ctx.Moments.best
	for _, player in Players:GetPlayers() do
		local n = ctx.Slots.of(player)
		local rewards = nil
		if n then
			local s = ctx.Slots.list[n]
			local good, err = pcall(function()
				ctx.Profile.records(player, { -- tells them itself
					downs = s.attrs.Kills,
					captures = s.attrs.Captures,
					score = s.attrs.Score,
					streak = s.tally.streak,
					damage = math.round(s.tally.damage),
				})
			end)
			if not good then
				Match.faults += 1
				warn("records: " .. tostring(err))
			end
			local ok, summary = pcall(ctx.Profile.finishMatch, player, {
				eligible = length - (joined[n] or length) >= Config.Seating.lateJoinShare,
				won = won == s.team or won == 0,
				mvp = star == n,
				score = s.attrs.Score,
				planeId = s.attrs.PlaneId,
			})
			if ok then
				rewards = summary
			else
				Match.faults += 1
				warn("finishMatch: " .. tostring(summary))
			end
		end
		Broadcast.to(player, "Results", { winner = won, red = score[1], blue = score[2], rows = rows, rewards = rewards, mvp = star, titles = named, moment = moment })
	end
end

local function advance()
	if Match.phase == "Warmup" then
		play()
	elseif Match.phase == "Playing" then
		setPhase("Finale", Config.Phases.finale)
	elseif Match.phase == "Finale" then
		results()
	else
		warmup()
	end
end

local function everySecond()
	local scale = if Match.phase == "Finale" then Config.Score.finaleScale else 1
	for id, owner in ctx.Rooms.owners do
		if owner ~= 0 then
			local help = if Match.underdog == owner then Config.Comeback.roomScale else 1
			Match.teamScore(owner, Config.Score.perRoomSecond * scale * help * ctx.Surprises.scale(id))
		end
	end
	local gap = score[1] - score[2]
	if RoomRules.underdog(gap, Match.underdog == 2) then
		setUnderdog(2)
	elseif RoomRules.underdog(-gap, Match.underdog == 1) then
		setUnderdog(1)
	else
		setUnderdog(0)
	end
end

local function step(dt: number)
	local time = now()
	while scoring() and secondAt <= math.min(time, Match.endsAt + 0.01) do -- the last second of a phase still counts
		secondAt += 1
		everySecond()
	end
	if time >= Match.endsAt then
		advance()
	end
	for _, name in STEPS do
		local ok, err = pcall(ctx[name].step, dt, time)
		if not ok then
			Match.faults += 1
			if time - (faultAt[name] or -60) >= 30 then
				faultAt[name] = time
				warn(`{name}.step: {err}`)
			end
		end
	end
end

function Match.init(context: { [string]: any })
	ctx = context
	for _, name in EXTRA do
		if not ctx[name] then
			ctx[name] = (require :: any)(script.Parent:FindFirstChild(name))
			ctx[name].init(ctx)
		end
	end
	state = ReplicatedStorage:WaitForChild("MatchState")
	state:SetAttribute("Underdog", 0)
	-- hooked up here, before any other service: clients clear the field on `Phase`, so it must come first
	Broadcast.onReady(function(player: Player)
		Broadcast.to(player, "Phase", { phase = Match.phase, endsAt = Match.endsAt, late = true })
	end)
end

function Match.start(_: any)
	ctx.Moments.start(ctx)
	local allowed = ctx.Slots.limiter(1, 3)
	Net.event("Again").OnServerEvent:Connect(function(player: Player)
		if Match.phase == "Results" and not again[player] and allowed(player) and ctx.Slots.of(player) then
			again[player] = true
			Match.recount()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		again[player] = nil
	end)
	warmup()
	RunService.Heartbeat:Connect(step)
end

return Match
