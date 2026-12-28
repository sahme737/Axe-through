--!strict
-- The endless match: Warmup, Playing, Finale, Results, again. Owns the one server loop, who won and every reward's reason.
--   A warmup hit hurts but counts for nothing; during Results nobody can be hurt.
--   Match.phase, Match.clock() (seconds of play, -1 = not playing), Match.live() (counts now), Match.home(team)
--   Match.finish(winner, by, how): a base has fallen; Results come at the end of this step. Match.celebrating(team): it may still shoot
--   Match.award(n, reason, parts, xp, score): player score for anyone, parts and XP for people
--   `ctx.<Service>.step(dt, now)` of the services in STEPS run in that order, each guarded, so one fault never stops the match.
-- MatchState attributes: AgainCount and AgainNeed (FLY AGAIN, during Results).
-- `BaseDown` {team, by, how} the moment a base falls: `how` is a weapon, "down" (a plane of theirs), "toy" or a job.
-- `Results` {winner, ko, red, blue, rows, ...} comes at once; its first seconds are the winner's, before any card: Phases.endBeat, or
--   Missions.Match.koBeat after a knock-out. red, blue = percent of the base left. rows, best first:
--   {slot, name, userId, bot, team, plane, kills, deaths, assists, toys, smashed, base, power, jobs, score, parts, damage, streak}.
--   `base` = percent of theirs, one decimal. `parts` = made in flight, before the finish rewards. titles[slot] = text for all twelve; moment = Moments.best.
-- Also loads the services the bootstrap does not name: EXTRA.
-- Calls out: Profile.reward(player, reason, parts, xp), Profile.finishMatch(player, {eligible, won, mvp, score, planeId}) -> `Results`.rewards,
--   Profile.records(player, stats),
--   Goals.count(n, "down"|"assist"|"guardDown"|"streak3"|"ko"), Analytics.matchEnd(ko, seconds, gap)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Config = require(Shared.Config.Match)
local Economy = require(Shared.Economy)
local Goals = require(Shared.Config.Goals)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)

local STEPS = { "Bots", "Planes", "Targets", "Toys", "Jobs", "Train", "Pickups", "Batteries", "Weapons", "Bases", "Secrets" }
local EXTRA = { "Targets", "Bases", "Toys", "Batteries", "Jobs", "Moments", "Secrets" }

local Match = {}
Match.phase = "Warmup"
Match.endsAt = 0
Match.id = 0
Match.faults = 0

local ctx: { [string]: any } = {}
local state: Instance
local homes = { "", "" }
local fallen: { winner: number, by: number, how: string }? = nil -- this match's knock-out
local partying = 0 -- the team that may still shoot during Results
local joined: { [number]: number } = {} -- slot -> play second its pilot joined
local known: { [number]: boolean } = {} -- UserIds that have flown in this match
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

function Match.home(team: number): string
	return homes[team]
end

function Match.finish(winner: number, by: number, how: string)
	if scoring() and not fallen then
		fallen = { winner = winner, by = by, how = how }
	end
end

function Match.celebrating(team: number): boolean
	return Match.phase == "Results" and partying == team and now() < beatEnds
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
	ctx.Bases.plane(victim.team, by)
	ctx.Jobs.down(n, by, pos)
	if by ~= 0 then
		local killer = ctx.Slots.list[by]
		killer.losses = 0
		ctx.Slots.add(killer, "Kills", 1)
		earn(by, "down", Missions.Score.down)
		ctx.Goals.count(by, "down")
		if ctx.Bases.guarded(killer.team, pos) then
			Match.award(by, "guardDown", 0, 0, Missions.Score.guardDown)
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
		earn(who, "assist", Missions.Score.assist)
		ctx.Goals.count(who, "assist")
	end
end

-- People coming and going -----------------------------------------------------------------------------------------------------

local warmup: (boolean?) -> ()

local function crew(): { string } -- who sits where, for the strength of the bases
	local seats: { string } = {}
	for n, slot in ctx.Slots.list do
		seats[n] = if slot.player then "person" else slot.tier.id
	end
	return seats
end

function Match.seated(n: number)
	local player = ctx.Slots.player(n) :: Player
	local back = known[player.UserId] ~= nil -- lost the seat for a moment: on with it
	known[player.UserId] = true
	if Match.phase ~= "Warmup" and ctx.Slots.humans() == 1 and not back then -- the robots were playing among themselves: a new match, for them
		warmup(true)
		return
	end
	ctx.Bases.grow(crew())
	joined[n] = math.max(0, Match.clock())
	ctx.Weapons.lost(n)
	ctx.Batteries.seated(n)
	ctx.Planes.spawn(n)
	if Match.phase == "Warmup" and ctx.Slots.first() then -- their first flight: get on with it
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
	fallen, partying = nil, 0
	ctx.Jobs.reset()
	ctx.Moments.reset()
	ctx.Weapons.clear()
	ctx.Train.reset()
	ctx.Pickups.reset()
	ctx.Rooms.reset(homes[1], homes[2])
	for _, slot in ctx.Slots.list do
		ctx.Slots.clearStats(slot)
	end
	ctx.Targets.reset()
	ctx.Bases.reset()
	ctx.Toys.reset()
	ctx.Batteries.reset()
end

warmup = function(short: boolean?)
	Match.id += 1
	homes[1], homes[2] = RoomRules.homes(Match.id)
	state:SetAttribute("MatchId", Match.id)
	state:SetAttribute("RedHome", homes[1])
	state:SetAttribute("BlueHome", homes[2])
	ctx.Slots.rebalance()
	clearField()
	local P = Config.Phases
	local length = if short or ctx.Slots.first() then P.firstMatchWarmup else P.warmup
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
	table.clear(known)
	for n, slot in ctx.Slots.list do
		joined[n] = 0
		if slot.player then
			known[slot.player.UserId] = true
		end
	end
	setPhase("Playing", Config.Phases.playing)
	ctx.Bases.start(crew())
	ctx.Planes.reset()
end

local function totals(team: number): { [string]: number }
	local downs, toys = 0, 0
	for _, s in ctx.Slots.list do
		if s.team == team then
			downs += s.attrs.Kills
			toys += s.attrs.Toys
		end
	end
	return { downs = downs, toys = toys }
end

-- Time is up: the healthier base, to a tenth of a percent
local function winner(): number
	local red, blue = math.round(ctx.Bases.share(1) * 1000), math.round(ctx.Bases.share(2) * 1000)
	if red ~= blue then
		return if red > blue then 1 else 2
	end
	local mine, theirs = totals(1), totals(2)
	for _, key in Missions.TieBreak do
		if mine[key] ~= theirs[key] then
			return if mine[key] > theirs[key] then 1 else 2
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
			elseif a.BaseDamage ~= b.BaseDamage then
				return a.BaseDamage > b.BaseDamage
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
			base = a.BaseDamage,
			assists = a.Assists,
			guards = t.guards,
			dodges = t.dodges,
			smashed = a.Smashed,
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
	local ko, seconds = fallen, Match.clock()
	if ko then
		Broadcast.all("BaseDown", { team = 3 - ko.winner, by = ko.by, how = ko.how })
		if ko.by ~= 0 then
			earn(ko.by, "ko", Missions.Score.ko)
			ctx.Goals.count(ko.by, "ko")
			ctx.Moments.ko(ko.by)
		end
	end
	local won, star = if ko then ko.winner else winner(), Match.star()
	local red, blue = ctx.Bases.share(1), ctx.Bases.share(2)
	ctx.Bases.tune(ko ~= nil, seconds)
	ctx.Analytics.matchEnd(ko ~= nil, seconds, math.abs(red - blue))
	local beat = if ko then Missions.Match.koBeat else Config.Phases.endBeat
	beatEnds = now() + beat
	partying = if ko then won else 0
	table.clear(again)
	setPhase("Results", Config.Phases.results + beat - Config.Phases.endBeat)
	Match.recount()
	ctx.Jobs.reset()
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
			toys = a.Toys,
			smashed = a.Smashed,
			base = a.BaseDamage,
			power = a.Power,
			jobs = a.Jobs,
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
	local named, moment = titles(), ctx.Moments.best
	for _, player in Players:GetPlayers() do
		local n = ctx.Slots.of(player)
		local rewards = nil
		if n then
			local s = ctx.Slots.list[n]
			local good, err = pcall(function()
				ctx.Profile.records(player, { -- tells them itself
					downs = s.attrs.Kills,
					base = s.attrs.BaseDamage,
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
				eligible = seconds - (joined[n] or seconds) >= Config.Seating.lateJoinShare,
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
		Broadcast.to(player, "Results", { winner = won, ko = ko ~= nil, red = math.ceil(red * 100 - 1e-6), blue = math.ceil(blue * 100 - 1e-6), rows = rows, rewards = rewards, mvp = star, titles = named, moment = moment })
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

local function step(dt: number)
	local time = now()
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
	if fallen and scoring() then
		results()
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
	-- hooked up here, before any other service: clients clear the field on `Phase`, so it must come first
	Broadcast.onReady(function(player: Player)
		Broadcast.to(player, "Phase", { phase = Match.phase, endsAt = Match.endsAt, late = true })
	end)
end

function Match.start(_: any)
	ctx.Moments.start(ctx)
	ctx.Batteries.start(ctx)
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
