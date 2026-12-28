--!strict
-- Team jobs: guard the bomber, steal the plan, save the pilot, pop the boats, stop the toaster, catch the train. Rules: docs/MISSIONS.md 6.
--   Jobs.kind ("" = none), Jobs.on (past "coming"), Jobs.owner, Jobs.endsAt, Jobs.grabs: what robots look at
--   Jobs.help(n): did something for it      Jobs.down(n, by, pos): went down      Jobs.forget(n): somebody else sits there now
--   Jobs.carries(n)      Jobs.boostAllowed(n, grace?)      Jobs.took(n): has the train's firework      Jobs.burst(pos, by, team) -> it won the train job
--   Jobs.reset()      Jobs.call(kind?, owner?): start one now (tests)
-- MatchState.Job: Kind, State ("" | "coming" | "on"), Owner (0 = both teams want the same), StartsAt, EndsAt, Share (health left of bomber, toaster, jar),
--   Carrier1/2, At1/2, Red, Blue. `plan`: 1 = Red's grab (it is Blue's plan), 2 = Blue's. `jar` and `train`: only 1, whichever team has it.
--   At is nil while somebody carries it, while the jar is whole and while the firework rides on the train.
--   A stopped toaster moves EndsAt to the landing of the last slice that had jumped out.
-- `Job` {kind, state, owner, slot?, pos?, winner?, helpers?}: "slice" is said when one LANDS (pos = their base). An end by knock-out or a new match
--   says nothing: Kind just turns "". Health of the things: MatchState.Targets.
-- Calls out: Targets.spawn/remove/health, Bases.share/chip/mend, Match.live/clock/award, Batteries.give, Goals.count(n, "jobWin"), Analytics.job,
--   Moments.saved/finisher, Train.begin/reset, Weapons.give/lost, Slots.first, Bots.jobChanged
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Config = require(Shared.Config.Match)
local Economy = require(Shared.Economy)
local Layout = require(Shared.Layout)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)

local R, HELP = Missions.JobRules, Missions.JobHelp
local EVERY = 0.25 -- seconds between writes of Share, and looks at who is near
local LOWEST = 12 -- studs: nothing hangs in the carpet

export type Grab = {
	team: number, -- who may take it; 0 = both
	carrier: number, -- slot, 0 = nobody
	life: number,
	since: number,
	at: Vector3?, -- where it hangs
	home: Vector3?, -- where it goes back to
	droppedAt: number?, -- nil = it hangs at home
	last: Vector3, -- where it was seen last
}
type Def = Missions.JobDef

local Jobs = {}
Jobs.kind = ""
Jobs.on = false
Jobs.owner = 0
Jobs.endsAt = math.huge
Jobs.grabs = {} :: { Grab }

local ctx: { [string]: any } = {}
local folder: Folder
local random = Random.new()
local shown: { [string]: any } = {}
local bag: { string } = {}
local nextCall = 1
local lastKind = ""
local startsAt = 0
local things: { number } = {} -- target numbers of this job
local verdict: { winner: number, by: number }? = nil -- settled at the next step
local helpers: { [number]: boolean } = {}
local near: { [number]: number } = {} -- slot -> seconds close to it
local lookAt = 0
local score = { 0, 0 } -- boats popped, slices landed
local popped = 0 -- slices that will land
local stopped = false
local flying = false -- the firework is in the air

local function set(key: string, value: any)
	if shown[key] ~= value then
		shown[key] = value
		folder:SetAttribute(key, value)
	end
end

local function publish()
	for i = 1, 2 do
		local g = Jobs.grabs[i]
		set("Carrier" .. i, if g then g.carrier else 0)
		set("At" .. i, if g then g.at else nil)
	end
	set("Red", score[1])
	set("Blue", score[2])
	set("EndsAt", if Jobs.kind ~= "" then Jobs.endsAt else 0)
end

local function say(state: string, extra: { [string]: any }?)
	local data: { [string]: any } = extra or {}
	data.kind, data.state, data.owner = Jobs.kind, state, Jobs.owner
	Broadcast.all("Job", data)
end

local function clear()
	local was = Jobs.kind ~= ""
	set("Kind", "") -- first: nobody draws its things any more
	for _, n in things do
		ctx.Targets.remove(n)
	end
	table.clear(things)
	table.clear(Jobs.grabs)
	table.clear(helpers)
	table.clear(near)
	Jobs.kind, Jobs.on, Jobs.owner, Jobs.endsAt = "", false, 0, math.huge
	verdict, popped, stopped, flying = nil, 0, false, false
	score[1], score[2] = 0, 0
	set("State", "")
	set("Owner", 0)
	set("StartsAt", 0)
	set("Share", 1)
	publish()
	if was then
		ctx.Bots.jobChanged()
	end
end

function Jobs.help(n: number)
	helpers[n] = true
end

local function decide(winner: number, by: number)
	if not verdict then
		verdict = { winner = winner, by = by }
	end
end

-- Which one, and whose ------------------------------------------------------------------------------------------------------

local function draw(): string
	if #bag == 0 then
		bag = table.clone(R.order)
		for i = #bag, 2, -1 do
			local j = random:NextInteger(1, i)
			bag[i], bag[j] = bag[j], bag[i]
		end
		if bag[1] == lastKind then
			table.insert(bag, table.remove(bag, 1) :: string)
		end
	end
	local pick = 1
	if bag[1] == "jar" and #bag > 1 and (ctx.Bases.share(1) >= R.repairBelow or ctx.Bases.share(2) >= R.repairBelow) then
		pick = 2 -- nothing to mend yet
	end
	return table.remove(bag, pick) :: string
end

local function weaker(): number
	local red, blue = ctx.Bases.share(1), ctx.Bases.share(2)
	return if red < blue then 1 elseif blue < red then 2 else random:NextInteger(1, 2)
end

function Jobs.call(kind: string?, owner: number?)
	local now = workspace:GetServerTimeNow()
	local team = owner
	if not kind then
		if ctx.Slots.first() then
			kind = R.newcomer.kind
			local at = table.find(bag, R.newcomer.kind)
			if at then
				table.remove(bag, at)
			end
		else
			kind = draw()
		end
	end
	nextCall += 1
	local id = kind :: string
	local def: Def = Missions.Jobs[id]
	lastKind = id
	Jobs.kind = id
	Jobs.owner = if def.shape == "attack" then team or weaker() else 0
	startsAt = now + R.warning
	-- a toaster's last slice is still in the air when it runs down
	Jobs.endsAt = startsAt + def.length + (if id == "toaster" then R.toastFlight else 0)
	TargetRules.job(Jobs.owner, startsAt)
	set("Owner", Jobs.owner)
	set("StartsAt", startsAt)
	set("Share", 1)
	publish()
	set("State", "coming")
	set("Kind", id)
	say("coming")
end

local function thing(n: number, health: number, team: number, onDown: (number) -> ())
	table.insert(things, n)
	ctx.Targets.spawn(TargetRules.byNumber[n], health, team, onDown)
end

local function hang(team: number, at: Vector3?)
	table.insert(Jobs.grabs, {
		team = team,
		carrier = 0,
		life = 0,
		since = 0,
		at = at,
		home = at,
		droppedAt = nil,
		last = at or Vector3.zero,
	})
end

local START: { [string]: (Def) -> () } = {
	bomber = function(def)
		thing(TargetRules.BOMBER, ctx.Bases.full * (def.health :: number), Jobs.owner, function(by)
			decide(3 - Jobs.owner, by)
		end)
	end,
	toaster = function(def)
		popped = R.slices
		thing(TargetRules.TOASTER, ctx.Bases.full * (def.health :: number), Jobs.owner, function()
			local elapsed = workspace:GetServerTimeNow() - startsAt
			stopped, popped = true, 0
			for k = 1, R.slices do
				popped += if TargetRules.toast(k) <= elapsed then 1 else 0
			end
			local landed = score[Jobs.owner]
			Jobs.endsAt = if popped > landed then startsAt + TargetRules.toast(popped) + R.toastFlight else workspace:GetServerTimeNow()
			set("EndsAt", Jobs.endsAt)
		end)
	end,
	plan = function()
		hang(1, TargetRules.spot(2).plan)
		hang(2, TargetRules.spot(1).plan)
	end,
	jar = function(def)
		hang(0, nil)
		thing(TargetRules.JAR, ctx.Bases.full * (def.health :: number), 0, function()
			local g = Jobs.grabs[1]
			g.at, g.home = Layout.Jobs.hook, Layout.Jobs.hook
			publish()
		end)
	end,
	boats = function()
		local health = math.max(R.boatLeast, ctx.Bases.full * R.boatHealth)
		for i = 1, R.boats do
			thing(TargetRules.BOAT + i, health, 0, function(by)
				local slot = ctx.Slots.list[by]
				if slot then
					score[slot.team] += 1
					publish()
					if score[slot.team] >= R.boatsToWin then
						decide(slot.team, by)
					end
				end
			end)
		end
	end,
	train = function()
		hang(0, nil)
		ctx.Train.begin()
	end,
}

local function start()
	Jobs.on = true
	START[Jobs.kind](Missions.Jobs[Jobs.kind])
	publish()
	set("State", "on")
	say("start")
	ctx.Bots.jobChanged()
end

-- Carrying ---------------------------------------------------------------------------------------------------------------------

function Jobs.carries(n: number): boolean
	for _, g in Jobs.grabs do
		if g.carrier == n then
			return true
		end
	end
	return false
end

function Jobs.boostAllowed(n: number, grace: number?): boolean
	for _, g in Jobs.grabs do
		if g.carrier == n and workspace:GetServerTimeNow() - g.since >= (grace or 0) then
			return R.carrierBoost
		end
	end
	return true
end

local function take(g: Grab, n: number, pos: Vector3)
	g.carrier, g.life, g.since = n, ctx.Planes.list[n].life, workspace:GetServerTimeNow()
	g.at, g.droppedAt, g.last = nil, nil, pos
	ctx.Planes.unprotect(n)
	Jobs.help(n)
	publish()
	say("taken", { slot = n, pos = pos })
end

function Jobs.took(n: number)
	local g = Jobs.grabs[1]
	if Jobs.kind == "train" and Jobs.on and g then
		take(g, n, ctx.Planes.list[n].state.position)
	end
end

local function drop(g: Grab)
	local n = g.carrier
	g.carrier = 0
	g.at = Vector3.new(g.last.X, math.max(g.last.Y, LOWEST), g.last.Z)
	g.droppedAt = workspace:GetServerTimeNow()
	publish()
	say("dropped", { slot = n, pos = g.at })
end

local function back(g: Grab, slot: number?)
	if Jobs.kind == "train" then
		g.at = nil
		decide(0, 0) -- it fizzled out
	else
		g.at, g.droppedAt = g.home, nil
	end
	publish()
	say("back", { slot = slot, pos = g.at })
end

local function goal(team: number): number -- the team at whose base a carrier wants to be
	return if Jobs.kind == "train" then 3 - team else team
end

local function toBase(team: number, pos: Vector3): number
	return TargetRules.distance(TargetRules.byNumber[TargetRules.BASE + team], pos, 0)
end

function Jobs.down(n: number, by: number, pos: Vector3)
	for _, g in Jobs.grabs do
		if g.carrier == n and not verdict then
			g.last = pos
			drop(g)
			if by ~= 0 then
				Jobs.help(by)
				if toBase(goal(ctx.Slots.list[n].team), pos) <= Config.MomentRules.saved then
					ctx.Moments.saved(by, n)
				end
			end
		end
	end
end

function Jobs.forget(n: number)
	helpers[n], near[n] = nil, nil
	for _, g in Jobs.grabs do
		if g.carrier == n and not verdict then
			drop(g)
		end
	end
end

local function carry(g: Grab, now: number)
	if g.carrier ~= 0 then
		local p = ctx.Planes.list[g.carrier]
		if not p.alive or p.parked or p.life ~= g.life then
			drop(g)
			return
		end
		g.last = p.state.position
		if Jobs.kind == "train" then
			if ctx.Slots.list[p.n].attrs.Special ~= "firework" then -- off it goes
				g.carrier, flying = 0, true
				publish()
			end
		elseif toBase(p.team, g.last) <= R.homeRange then
			decide(p.team, p.n)
		end
		return
	end
	local at = g.at
	if not at then
		return
	end
	if g.droppedAt and now - g.droppedAt >= R.dropTime then
		back(g)
		return
	end
	local best, bestD = nil :: any, math.huge
	for _, p in ctx.Planes.list do
		if p.alive and not p.parked and (g.team == 0 or p.team == g.team or g.droppedAt) and Ballistics.sweep(at, at, p.prev, p.state.position, R.carryRadius + p.stats.radius) then
			local d = (p.state.position - at).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	if not best then
		return
	elseif g.team ~= 0 and best.team ~= g.team then
		Jobs.help(best.n)
		back(g, best.n)
	elseif Jobs.kind ~= "train" or ctx.Weapons.give(best.n, "firework") then
		take(g, best.n, at)
	end
end

function Jobs.burst(pos: Vector3, by: number, team: number): boolean
	if Jobs.kind ~= "train" or not Jobs.on or verdict then
		return false
	end
	local g = Jobs.grabs[1]
	g.carrier, g.at = 0, nil
	flying = false
	local hit = toBase(3 - team, pos) <= R.fireworkRange
	decide(if hit then team else 0, by)
	return hit
end

-- The end ------------------------------------------------------------------------------------------------------------------------

local function finish(winner: number, by: number)
	local kind, owner = Jobs.kind, Jobs.owner
	local def: Def = Missions.Jobs[kind]
	local helped: { number } = {}
	for _, slot in ctx.Slots.list do
		if slot.team == winner and helpers[slot.n] then
			table.insert(helped, slot.n)
		end
	end
	if kind == "train" then
		for _, slot in ctx.Slots.list do
			if slot.attrs.Special == "firework" then
				ctx.Weapons.lost(slot.n)
			end
		end
		ctx.Train.reset()
	end
	say("end", { winner = winner, helpers = helped })
	clear()
	ctx.Analytics.job(kind, winner, owner)
	if winner == 0 then
		return
	end
	local parts, xp = Economy.action("jobWin")
	for _, slot in ctx.Slots.list do
		if slot.team == winner then
			local n = slot.n
			ctx.Match.award(n, "jobWin", parts, xp, Missions.Score.jobWin + (if table.find(helped, n) then Missions.Score.jobHelp else 0))
			ctx.Goals.count(n, "jobWin")
			ctx.Batteries.give(n, R.batteries)
		end
	end
	for _, n in helped do
		ctx.Slots.add(ctx.Slots.list[n], "Jobs", 1)
	end
	if by ~= 0 and table.find(helped, by) then
		ctx.Moments.finisher(by)
	end
	if def.repairs then
		ctx.Bases.mend(winner, def.share)
	elseif def.shape ~= "attack" or (kind == "bomber" and winner == owner) then -- toast has done its harm slice by slice
		ctx.Bases.chip(3 - winner, def.share, by, kind)
	end
end

-- Every step ----------------------------------------------------------------------------------------------------------------------

-- Who flies along with it: near any of the places that matter
local function escorts(now: number)
	local places: { Vector3 } = {}
	for _, n in things do
		if ctx.Targets.up(n) then
			table.insert(places, TargetRules.at(TargetRules.byNumber[n], now))
		end
	end
	for _, g in Jobs.grabs do
		-- a plan at home hangs over the base, where everybody is anyway
		local at = if g.carrier ~= 0 then g.last elseif Jobs.kind == "plan" and not g.droppedAt then nil else g.at
		if at then
			table.insert(places, at)
		end
	end
	local prize = if Jobs.kind == "train" then ctx.Train.prize() else nil
	if prize then
		table.insert(places, prize)
	end
	for _, p in ctx.Planes.list do
		if p.alive and not helpers[p.n] then
			for _, at in places do
				if (p.state.position - at).Magnitude <= HELP.range then
					near[p.n] = (near[p.n] or 0) + EVERY
					if near[p.n] >= HELP.time then
						Jobs.help(p.n)
					end
					break
				end
			end
		end
	end
end

local function toastLands(elapsed: number)
	local owner = Jobs.owner
	while score[owner] < popped and elapsed >= TargetRules.toast(score[owner] + 1) + R.toastFlight do
		score[owner] += 1
		publish()
		say("slice", { pos = TargetRules.spot(3 - owner).cf.Position })
		ctx.Bases.chip(3 - owner, Missions.Jobs.toaster.share / R.slices, 0, "toaster")
	end
	if score[owner] >= popped and (stopped or popped == R.slices) then
		decide(if popped >= 5 then owner else 3 - owner, 0)
	end
end

function Jobs.step(_dt: number, now: number)
	if not ctx.Match.live() then
		return
	end
	if Jobs.kind == "" then
		local at = R.at[nextCall]
		if at and at ~= R.newcomer.at and ctx.Match.clock() >= at and ctx.Slots.first() then
			nextCall += 1
		elseif at and ctx.Match.clock() >= at then
			Jobs.call()
		end
		return
	end
	if not Jobs.on then
		if now >= startsAt then
			start()
		end
		return
	end
	if not verdict then
		for _, g in Jobs.grabs do
			carry(g, now)
		end
	end
	if Jobs.kind == "toaster" then
		toastLands(now - startsAt)
	end
	if now >= lookAt then
		lookAt = now + EVERY
		escorts(now)
		if things[1] and (Missions.Jobs[Jobs.kind] :: Def).health then
			set("Share", math.ceil(ctx.Targets.health(things[1]) * 100) / 100)
		end
	end
	if not verdict then
		if Jobs.kind == "train" and not flying and Jobs.grabs[1].carrier == 0 and not Jobs.grabs[1].at and not ctx.Train.hasPrize then
			decide(0, 0) -- it left with the prize, or that is gone
		elseif Jobs.kind == "bomber" and now >= startsAt + R.wind + R.bomberTime then
			decide(Jobs.owner, 0)
		elseif now >= Jobs.endsAt then
			decide(if Jobs.kind == "boats" and score[1] ~= score[2] then (if score[1] > score[2] then 1 else 2) else 0, 0)
		end
	end
	local v = verdict
	if v then
		finish(v.winner, v.by)
	end
end

function Jobs.reset()
	nextCall = 1
	clear()
end

function Jobs.init(context: { [string]: any })
	ctx = context
	folder = Instance.new("Folder")
	folder.Name = "Job"
	clear()
	folder.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

return Jobs
