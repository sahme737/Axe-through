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
-- MODES (docs/OPS.md 2). MatchState.Mode: "Hangar" (nobody flies, whoever picks first decides), "Op" (services/Ops runs it), "Battle" (all of the above).
--   Actions: StartOp {id, level} (during the results of one: "I want to go on"), JoinMode {}, StartBattle {}. All seat the player; Play after them is
--   harmless, and alone it means "the next mission" in the Hangar and "let me in" elsewhere. Answers {mode}; what cannot be done says why.
--   StartOp, StartBattle may answer away = true: another server of ours is being asked. `Travel` {away, text}: away = true, it failed and is tried once
--   more; away = false, they stay here (or arrived and their wish cannot be granted): show `text`, back to the menu. `Arrived` {mode}: came from
--   another server and is in. Nobody is asked what they have won before their save has arrived.
--   Match.mode, Match.startOp(id, level, by, squad), Match.startBattle(by?), Match.hangar(), Match.calm(): nobody can be hurt now
--   When the last person has left, the server goes back to the Hangar; a Battle server (Config.Places, StartMode) plays on.
-- Also loads the services the bootstrap does not name: EXTRA.
-- Calls out: Profile.reward(player, reason, parts, xp), Profile.finishMatch(player, {eligible, won, mvp, score, planeId}) -> `Results`.rewards,
--   Profile.records(player, stats),
--   Goals.count(n, "down"|"assist"|"guardDown"|"streak3"|"ko"), Analytics.matchEnd(ko, seconds, gap)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Config = require(Shared.Config.Match)
local Economy = require(Shared.Economy)
local Goals = require(Shared.Config.Goals)
local HouseBuilder = require(script.Parent.HouseBuilder)
local Layout = require(Shared.Layout)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local OpsConfig = require(Shared.Config.Ops)
local Places = require(Shared.Config.Places)
local RoomRules = require(Shared.RoomRules)

local STEPS = { "Bots", "Planes", "Targets", "Toys", "Jobs", "Train", "Pickups", "Batteries", "Weapons", "Bases", "Secrets" }
local OP_STEPS = { "Ops", "Bots", "Planes", "Targets", "Toys", "Pickups", "Batteries", "Weapons", "Secrets" }
local EXTRA = { "Targets", "Bases", "Toys", "Batteries", "Jobs", "Moments", "Secrets", "Ops" }

local TWICE = 3 -- seconds in which the same wish is the same press: a first flight takes off in less than one
local RETRY = 2 -- seconds before a journey that failed is tried once more
local GIVE_UP = 40 -- and after this long without a word it is over

type Trip = { place: number, wish: { [string]: any }, own: boolean, at: number, failed: boolean }

local Match = {}
Match.mode = "Hangar"
Match.phase = "Hangar"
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
local RENEW = { covered = 5, left = 3, look = 0.5 } -- seconds: the results hide the house after so long (Ui.Ending.beats: best), clients need so long for a new one
local renewAt, renewFrom, renewBy = 0, 0, 0 -- the next look; not before; FLY AGAIN not before
local battleOnly = false -- a server for Battle: never goes to the Hangar
local refused: { [Player]: number } = {} -- their last wish could not be granted: Play alone must not send them somewhere else
local trips: { [Player]: Trip } = {} -- on the way to another server
local opAt = 0 -- when this mission was started
local warmupAt, warmupEnds = 0, 0 -- its start, and its end if nobody is in the hangar

local function now(): number
	return workspace:GetServerTimeNow()
end

local function scoring(): boolean
	return Match.phase == "Playing" or Match.phase == "Finale"
end
Match.live = scoring

function Match.clock(): number
	if Match.mode == "Op" then
		local m = ctx.Ops.active
		return if m and Match.phase == "Playing" then m.seconds else -1
	end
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

function Match.calm(): boolean
	return Match.phase == "Results" or Match.phase == "Hangar" or Match.phase == "Briefing" or (Match.mode == "Op" and ctx.Ops.calm())
end

function Match.fault(text: string)
	Match.faults += 1
	warn(text)
end

function Match.celebrating(team: number): boolean
	return Match.phase == "Results" and partying == team and now() < beatEnds
end

function Match.award(n: number, reason: string, parts: number, xp: number, points: number)
	if not scoring() or Match.mode == "Op" then -- a mission counts and pays in its own way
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
	elseif Match.mode == "Op" then
		ctx.Ops.down(n, by, assists, pos)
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
	if Match.mode ~= "Battle" then
		ctx.Ops.seated(n)
		return
	end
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
		Match.hangarWait()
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

function Match.setEnd(at: number)
	if Match.endsAt ~= at then
		Match.endsAt = at
		state:SetAttribute("EndsAt", at)
	end
end

-- FLY AGAIN: once every seated person has pressed it, the next match comes in a moment. Called again when somebody sits or leaves.
function Match.recount()
	local need, count = 0, 0
	if Match.mode == "Op" then
		if Match.phase == "Results" then
			need, count = ctx.Ops.recount()
		end
	elseif Match.phase == "Results" then
		for _, s in ctx.Slots.list do
			if s.player then
				need += 1
				count += if again[s.player] then 1 else 0
			end
		end
	end
	state:SetAttribute("AgainNeed", need)
	state:SetAttribute("AgainCount", count)
	if Match.mode == "Battle" and need > 0 and count == need then
		local soon = math.max(now(), beatEnds, renewBy) + Config.Phases.again
		if soon < Match.endsAt then
			Match.setEnd(soon)
		end
	end
end

-- Warmup waits a while for people in the hangar. Called when one opens or closes it, or leaves.
function Match.hangarWait()
	if Match.phase ~= "Warmup" then
		return
	end
	local P = Config.Phases
	local most = warmupAt + P.hangarWarmup
	for _, s in ctx.Slots.list do
		if s.player and s.busy then
			Match.setEnd(math.max(warmupEnds, most))
			return
		end
	end
	Match.setEnd(if Match.endsAt > warmupEnds then math.min(Match.endsAt, math.max(warmupEnds, now() + P.hangarClosed)) else warmupEnds)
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
	Match.hangarWait()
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
	renewFrom = now() + RENEW.covered
	renewBy = if HouseBuilder.stale() then renewFrom + 1 else 0 -- FLY AGAIN waits for the new house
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

-- Modes --------------------------------------------------------------------------------------------------------------------------

local function setMode(mode: string)
	Match.mode = mode
	state:SetAttribute("Mode", mode)
end

local function grounded() -- nobody flies, nothing is in the air
	for _, slot in ctx.Slots.list do
		ctx.Planes.away(slot.n)
	end
	homes[1], homes[2] = "", ""
	state:SetAttribute("RedHome", "")
	state:SetAttribute("BlueHome", "")
	clearField()
	table.clear(again)
	table.clear(known)
end

local function newMatch()
	Match.id += 1
	state:SetAttribute("MatchId", Match.id)
end

function Match.hangar()
	ctx.Ops.quit()
	grounded()
	setMode("Hangar")
	setPhase("Hangar", 0)
end

function Match.startBattle(by: Player?)
	ctx.Ops.quit()
	grounded()
	setMode("Battle")
	HouseBuilder.use("House")
	if by then
		ctx.Slots.squad({})
		warmup() -- the field first: joining looks at the bases
		ctx.Slots.join(by)
	else
		warmup()
	end
	ctx.Slots.admit()
end

function Match.startOp(id: string, level: number, by: Player?, squad: { Player })
	grounded()
	setMode("Op")
	newMatch()
	opAt = now()
	setPhase("Briefing", 0)
	ctx.Ops.start(id, level, by, squad)
	ctx.Slots.admit()
	Match.recount()
end

function Match.fly() -- Ops: the map stands and everybody is here
	clearField()
	setPhase("Playing", 0)
end

function Match.over() -- Ops: won or lost. Nothing starts by itself after this
	setPhase("Results", 0)
	Match.recount()
end

local function teleport(player: Player, trip: Trip): boolean
	trip.at = now()
	local ok, err = pcall(function()
		local options: any = Instance.new("TeleportOptions")
		options:SetTeleportData(trip.wish)
		options.ShouldReserveServer = trip.own
		TeleportService:TeleportAsync(trip.place, { player }, options)
	end)
	if not ok then
		warn("teleport: " .. tostring(err))
	end
	return ok
end

-- To another server of ours; only with the place ids set up
local function send(player: Player, place: number, wish: { [string]: any }, own: boolean): boolean
	if place == 0 or RunService:IsStudio() then
		return false
	end
	local old = trips[player]
	if old and now() - old.at < GIVE_UP then
		return true -- on the way already
	end
	local trip: Trip = { place = place, wish = wish, own = own, at = 0, failed = false }
	trips[player] = trip
	local ok = teleport(player, trip)
	if not ok and trips[player] == trip then
		trips[player] = nil
	end
	return ok
end

-- Roblox says later that a journey did not begin: once more, then say so
local function stranded(player: Player, result: any, message: any)
	local trip = trips[player]
	if not trip or result == Enum.TeleportResult.IsTeleporting then
		return
	end
	warn(`teleport: {result} {message}`)
	if not trip.failed then
		trip.failed = true
		Broadcast.to(player, "Travel", { away = true, text = "That didn't work. Trying again!" })
		task.wait(RETRY)
		if trips[player] ~= trip or player.Parent == nil or teleport(player, trip) then
			return
		end
	end
	trips[player] = nil
	Broadcast.to(player, "Travel", { away = false, text = "You can't get there right now. Try again in a moment!" })
end

-- Until it is known what they have won: a save that is still on its way knows nothing. False: they have left
local function settled(player: Player): boolean
	while ctx.Profile.status(player) == "loading" do
		task.wait(0.1)
	end
	return player.Parent ~= nil
end

local function others(player: Player): string? -- somebody else who flies here
	for _, slot in ctx.Slots.list do
		if slot.player and slot.player ~= player then
			return slot.attrs.Name
		end
	end
	return nil
end

local function busy(who: string): string
	local m = ctx.Ops.active
	return `{who} is flying {if Match.mode == "Op" and m then m.def.name else "Battle"}. Press JOIN!`
end

local function sit(player: Player): (any, string?)
	Broadcast.ready(player)
	ctx.Slots.join(player)
	if not ctx.Slots.of(player) then
		return nil, "All seats are taken. You are next!"
	end
	return { mode = Match.mode }
end

local function wantOp(player: Player, _data: any, args: { [string]: any }): (any, string?)
	local id, level = args.id, args.level
	local def = if type(id) == "string" then OpsConfig.Operations[id] else nil
	if not def or type(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > #OpsConfig.Levels then
		return nil, "Unknown mission"
	end
	if not settled(player) then
		return nil, "Not in the game"
	end
	local mayStart, why = ctx.Profile.opOpen(player, id, level)
	local who = others(player)
	local m = ctx.Ops.active
	local coming = Match.phase == "Briefing" or (Match.phase == "Playing" and now() - opAt < TWICE)
	if Match.mode == "Op" and coming and m and m.id == id and m.level == level and ctx.Slots.of(player) then
		return { mode = "Op" } -- pressed twice: it is coming
	end
	if Match.mode == "Op" and m and who then
		if Match.phase == "Results" then
			if not mayStart then
				return nil, why
			end
			Broadcast.ready(player)
			ctx.Slots.join(player) -- somebody new sits down first, or waits for a seat
			ctx.Ops.press(player, id, level)
			Match.recount()
			return { mode = "Op", waiting = true }
		elseif m.id == id and m.level == level then
			return sit(player)
		end
	end
	if not mayStart then
		return nil, why
	elseif who then
		if send(player, Places.Ops, { what = "StartOp", id = id, level = level }, true) then
			return { mode = "Op", away = true }
		end
		return nil, busy(who)
	elseif battleOnly then
		if send(player, Places.Ops, { what = "StartOp", id = id, level = level }, false) then
			return { mode = "Op", away = true }
		end
		who = others(player) -- somebody may have sat down meanwhile
		if who then
			return nil, busy(who)
		end
	end
	Broadcast.ready(player)
	Match.startOp(id, level, player, { player })
	return { mode = "Op" }
end

local function wantBattle(player: Player): (any, string?)
	if Match.mode == "Battle" then
		return sit(player)
	elseif not battleOnly and send(player, Places.Battle, { what = "StartBattle" }, false) then
		return { mode = "Battle", away = true }
	end
	local who = others(player)
	if who then
		return nil, busy(who)
	end
	Broadcast.ready(player)
	Match.startBattle(player)
	return { mode = "Battle" }
end

local function wantIn(player: Player): (any, string?)
	if Match.mode == "Hangar" then
		return nil, "Nobody is flying yet. Pick a mission!"
	end
	return sit(player)
end

-- `Play` without a wish: the next mission from the Hangar, else in with the others
function Match.play(player: Player)
	if Match.mode == "Hangar" and not settled(player) then
		return
	end
	if ctx.Slots.of(player) or now() - (refused[player] or 0) < 3 then
		return
	elseif Match.mode == "Hangar" then
		local id, level = OpsConfig.FirstFlight.op, OpsConfig.FirstFlight.level
		local data = ctx.Profile.get(player)
		if data then
			id, level = Economy.nextOp(data.ops)
		end
		wantOp(player, data, { id = id, level = level })
	else
		sit(player)
	end
end

local function listen()
	local wishes: { [string]: (Player, any, { [string]: any }) -> (any, string?) } = {
		StartOp = wantOp,
		StartBattle = function(player)
			return wantBattle(player)
		end,
		JoinMode = function(player)
			return wantIn(player)
		end,
	}
	for name, fn in wishes do
		ctx.Profile.action(name, function(player: Player, data: any, args: { [string]: any })
			local answer: any, why: string? = fn(player, data, args)
			refused[player] = if answer then nil else now()
			return answer, why
		end, { rate = 1, burst = 4, any = true })
	end
	-- sent here by another server of ours, with a wish. A client could have made it up: it goes through the same checks
	Broadcast.onReady(function(player: Player)
		local ok, join = pcall(function(): any
			return player:GetJoinData()
		end)
		local wish: any = if ok and type(join) == "table" then join.TeleportData else nil
		if type(wish) ~= "table" or (wish.what ~= "StartOp" and wish.what ~= "StartBattle") then
			return
		end
		task.spawn(function()
			if not settled(player) or ctx.Slots.of(player) then
				return
			end
			local answer: any, why: string?
			if wish.what == "StartOp" then
				answer, why = wantOp(player, nil, wish)
			else
				answer, why = wantBattle(player)
			end
			if answer then
				Broadcast.to(player, "Arrived", { mode = Match.mode })
			else
				Broadcast.to(player, "Travel", { away = false, text = why or "Pick a mission!" })
			end
		end)
	end)
	TeleportService.TeleportInitFailed:Connect(stranded)
	Players.PlayerRemoving:Connect(function(player: Player)
		refused[player] = nil
		trips[player] = nil
	end)
end

-- The house was built before its meshes came: once more, while nobody flies in it and nobody watches a film in it. In a battle behind
-- the results, when every screen shows the hangar and the next match leaves the clients time to take it in.
local function renew(time: number)
	if time < renewAt or Match.mode == "Op" then
		return
	end
	renewAt = time + RENEW.look
	if not HouseBuilder.stale() then
		return
	end
	for _, player in Players:GetPlayers() do
		if ctx.Ops.at(player) ~= Layout.map then -- a film, or still loading: one may be about to begin
			return
		end
	end
	if Match.mode == "Hangar" then
		HouseBuilder.again()
	elseif ctx.Slots.humans() == 0 then -- robots among themselves: from the start
		grounded()
		HouseBuilder.again()
		warmup()
	elseif Match.phase == "Results" and time >= math.max(beatEnds, renewFrom) and Match.endsAt - time >= RENEW.left then
		for _, slot in ctx.Slots.list do
			ctx.Planes.away(slot.n) -- the next match puts them on their shelves
		end
		HouseBuilder.again()
	end
end

local function step(dt: number)
	local time = now()
	renew(time)
	if Match.mode ~= "Battle" or not battleOnly then
		if Match.mode ~= "Hangar" and ctx.Slots.humans() == 0 then
			if battleOnly then
				Match.startBattle() -- a mission flown here because the journey failed: back to what this server is for
			else
				Match.hangar()
			end
		end
		if Match.mode == "Hangar" then
			return
		end
	end
	if Match.mode == "Battle" and time >= Match.endsAt then
		advance()
	end
	for _, name in if Match.mode == "Op" then OP_STEPS else STEPS do
		local ok, err = pcall(ctx[name].step, dt, time)
		if not ok then
			Match.faults += 1
			if time - (faultAt[name] or -60) >= 30 then
				faultAt[name] = time
				warn(`{name}.step: {err}`)
			end
		end
	end
	if fallen and scoring() and Match.mode == "Battle" then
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
	listen()
	ctx.Ops.listen()
	Players.PlayerRemoving:Connect(function(player: Player)
		again[player] = nil
	end)
	battleOnly = HouseBuilder.battle()
	if battleOnly then
		Match.startBattle()
	else
		Match.hangar()
	end
	RunService.Heartbeat:Connect(step)
end

return Match
