--!strict
-- Everything that can be hit and is not a plane: health, breaking, coming back, flying into it. Where things are: Shared/TargetRules.
--   Targets.near(from, dir, length, team) -> numbers worth checking for a straight shot, nil = none     Targets.first(...) which one it meets
--   Targets.hurt(n, by, amount, weapon, pos, shot?, how?) -> boolean      Targets.heal(n, amount)      Targets.up(n)      Targets.health(n) 0..1
--   Targets.spawn(target, health, team, onDown?), Targets.remove(n): job things       Targets.reset()
--   Targets.soft(pos): beside a smashable or toy, where bumping costs nothing
-- MatchState.Targets: one attribute per target id: 0 broken, 1 to 4 quarters of health left.
-- `TargetHit` {n, damage, pos, shot?} only to the shooter, gathered. `TargetDown` {n, by, how = "shot"|"splash"|"ram", pos} to all.
-- Calls out: Bases.hit/chip, Batteries.power/drop, Match.award/live/home/phase, Goals.count, Moments.wrecker, Analytics.step
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Economy = require(Shared.Economy)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

export type Entry = {
	target: Types.Target,
	health: number,
	full: number,
	alive: boolean,
	backAt: number,
	team: number,
	reach: number, -- of a ball round all of it
	quarter: number,
	onDown: ((number) -> ())?,
}
type Told = { damage: number, pos: Vector3, shot: number?, at: number, due: boolean }

local TELL = 0.1 -- seconds between `TargetHit`s about one thing to one shooter
local RAM_TOY = 40 -- flying into a toy does this much to it
local RAM_EVERY = 1

local Targets = {}
Targets.list = {} :: { Entry }
Targets.byNumber = {} :: { [number]: Entry }

local ctx: { [string]: any } = {}
local folder: Folder
local now = 0
local told: { [number]: Told } = {} -- shooter * 1000 + target
local rammed: { [number]: number } = {}

local function publish(e: Entry)
	local quarter = if e.alive then math.clamp(math.ceil(e.health / e.full * 4 - 1e-6), 1, 4) else 0
	if quarter ~= e.quarter then
		e.quarter = quarter
		folder:SetAttribute(e.target.id, quarter)
	end
end

local function add(target: Types.Target, health: number, team: number, onDown: ((number) -> ())?)
	local half = target.half
	local e: Entry = {
		target = target,
		health = health,
		full = health,
		alive = true,
		backAt = 0,
		team = team,
		reach = if half then half.Magnitude else target.radius,
		quarter = -1,
		onDown = onDown,
	}
	table.insert(Targets.list, e)
	Targets.byNumber[target.n] = e
	publish(e)
end

function Targets.up(n: number): boolean
	local e = Targets.byNumber[n]
	return e ~= nil and e.alive
end

function Targets.health(n: number): number
	local e = Targets.byNumber[n]
	return if e and e.alive then e.health / e.full else 0
end

function Targets.team(n: number): number
	local e = Targets.byNumber[n]
	return if e then e.team else 0
end

-- Bases keep their own health; this is only what everybody sees of it
function Targets.show(n: number, share: number)
	local e = Targets.byNumber[n]
	e.health = share * e.full
	e.alive = share > 0
	publish(e)
end

function Targets.near(from: Vector3, dir: Vector3, length: number, team: number): { number }?
	local out: { number }? = nil
	for _, e in Targets.list do
		if e.alive and e.team ~= team then
			local d = TargetRules.at(e.target, now) - from
			local off = d - dir * math.clamp(d:Dot(dir), 0, length)
			local reach = e.reach + 15
			if off:Dot(off) <= reach * reach then
				if out then
					table.insert(out, e.target.n)
				else
					out = { e.target.n }
				end
			end
		end
	end
	return out
end

-- The first thing between two points: number and share of the way. `among` = nil: everything
function Targets.first(among: { number }?, from: Vector3, to: Vector3, radius: number, team: number, time: number): (number?, number)
	local best, bestT = nil :: number?, 2
	local function try(e: Entry)
		if e.alive and e.team ~= team then
			local t = TargetRules.sweep(e.target, from, to, radius, time)
			if t and t < bestT then
				best, bestT = e.target.n, t
			end
		end
	end
	if among then
		for _, n in among do
			local e = Targets.byNumber[n]
			if e then
				try(e)
			end
		end
	else
		for _, e in Targets.list do
			try(e)
		end
	end
	return best, bestT
end

-- A shot ended on this wall: does the wall belong to a thing?
function Targets.behind(among: { number }?, pos: Vector3, team: number, time: number): number?
	if among then
		for _, n in among do
			local e = Targets.byNumber[n]
			if e and e.alive and e.team ~= team and TargetRules.distance(e.target, pos, time) <= TargetRules.SKIN then
				return n
			end
		end
	end
	return nil
end

function Targets.soft(pos: Vector3): boolean
	for _, e in Targets.list do
		local target = e.target
		if (target.group == "smash" or target.group == "toy") and TargetRules.distance(target, pos, now) <= TargetRules.SKIN * 2 then
			return true
		end
	end
	return false
end

-- Telling the shooter ----------------------------------------------------------------------------------------------------

local function tell(by: number, n: number, t: Told)
	t.at, t.due = now, false
	local player = ctx.Slots.player(by)
	if player then
		Broadcast.to(player, "TargetHit", { n = n, damage = math.round(t.damage * 10) / 10, pos = t.pos, shot = t.shot })
	end
	t.damage = 0
end

local function feel(by: number, n: number, amount: number, pos: Vector3, shot: number?)
	if by == 0 or ctx.Slots.isBot(by) then
		return
	end
	local key = by * 1000 + n
	local t = told[key]
	if not t then
		t = { damage = 0, pos = pos, shot = shot, at = -1, due = false }
		told[key] = t
	end
	t.damage += amount
	t.pos, t.shot, t.due = pos, shot, true
	if now - t.at >= TELL then
		tell(by, n, t)
	end
end

-- Breaking ------------------------------------------------------------------------------------------------------------------

local function broken(e: Entry, by: number, how: string, pos: Vector3)
	local target = e.target
	e.alive, e.health = false, 0
	publish(e)
	Broadcast.all("TargetDown", { n = target.n, by = by, how = how, pos = pos })
	if e.onDown then
		e.onDown(by)
		return
	end
	local at = TargetRules.at(target, now)
	local toy = target.group == "toy"
	local rule = if toy then Missions.Toys[target.kind] else nil
	e.backAt = now + (if rule then rule.back else Missions.Smash.back)
	if not ctx.Match.live() then
		return
	end
	ctx.Batteries.drop(if rule then rule.batteries else Missions.Smash.batteries, at)
	if by ~= 0 then
		local kind, slot = if toy then "toy" else "smash", ctx.Slots.list[by]
		local parts, xp = Economy.action(kind)
		ctx.Match.award(by, kind, parts, xp, if toy then Missions.Score.toy else Missions.Score.smash)
		ctx.Goals.count(by, kind)
		ctx.Slots.add(slot, if toy then "Toys" else "Smashed", 1)
		if toy then
			slot.losses = 0
		else
			ctx.Moments.wrecker(by)
			if slot.player then
				ctx.Analytics.step(slot.player, "smash")
			end
		end
	end
	if rule and rule.guard then
		ctx.Bases.chip(e.team, Missions.Base.toyShare, by, "toy")
	end
end

-- `amount` as the weapon says; POWER is added here
function Targets.hurt(n: number, by: number, amount: number, weapon: string, pos: Vector3, shot: number?, how: string?): boolean
	local e = Targets.byNumber[n]
	if not e or not e.alive or amount <= 0 then
		return false
	end
	if by ~= 0 then
		if ctx.Slots.list[by].team == e.team then
			return false
		end
		amount *= Missions.Power.things[ctx.Batteries.power(by)]
	end
	if e.target.group == "base" then
		local took = ctx.Bases.hit(e.team, by, amount, weapon)
		if took <= 0 then
			return false
		end
		feel(by, n, took, pos, shot)
		return true
	end
	amount = math.min(amount, e.health)
	e.health -= amount
	feel(by, n, amount, pos, shot)
	if e.health <= 0.01 then
		broken(e, by, how or "shot", pos)
	else
		publish(e)
	end
	return true
end

function Targets.heal(n: number, amount: number)
	local e = Targets.byNumber[n]
	if e and e.alive then
		e.health = math.min(e.full, e.health + amount)
		publish(e)
	end
end

-- Job things -------------------------------------------------------------------------------------------------------------------

function Targets.spawn(target: Types.Target, health: number, team: number, onDown: ((number) -> ())?)
	Targets.remove(target.n)
	add(target, health, team, onDown)
end

function Targets.remove(n: number)
	local e = Targets.byNumber[n]
	if e then
		Targets.byNumber[n] = nil
		table.remove(Targets.list, table.find(Targets.list, e) :: number)
		folder:SetAttribute(e.target.id, nil)
	end
end

-- Every step ---------------------------------------------------------------------------------------------------------------------

local function clearOfPlanes(at: Vector3): boolean
	for _, p in ctx.Planes.list do
		if p.alive and (p.state.position - at).Magnitude < Missions.Smash.clear then
			return false
		end
	end
	return true
end

local function returns(e: Entry)
	if e.target.group == "smash" and not clearOfPlanes(e.target.position) then
		return
	end
	e.alive, e.health = true, e.full
	publish(e)
end

local function ram(p: any)
	local from: Vector3, to: Vector3, radius: number = p.prev, p.state.position, p.stats.radius
	for _, e in Targets.list do
		local target = e.target
		if not e.alive or e.team == p.team or target.group == "base" or target.group == "job" then
			continue
		end
		local at = TargetRules.at(target, now)
		local near = radius + target.radius + 6
		if math.abs(at.X - to.X) > near or math.abs(at.Z - to.Z) > near or not Ballistics.sweep(from, to, at, at, radius + target.radius) then
			continue
		end
		if target.group == "smash" then
			Targets.hurt(target.n, p.n, e.health, "ram", to, nil, "ram")
		else
			local key = p.n * 1000 + target.n
			if now - (rammed[key] or -10) >= RAM_EVERY then
				rammed[key] = now
				Targets.hurt(target.n, p.n, RAM_TOY, "ram", to, nil, "ram")
			end
		end
	end
end

function Targets.step(_dt: number, time: number)
	now = time
	for _, e in Targets.list do
		if not e.alive and now >= e.backAt and e.target.group ~= "base" and not e.onDown then
			returns(e)
		end
	end
	if ctx.Match.phase ~= "Results" then
		for _, p in ctx.Planes.list do
			if p.alive and not p.parked and p.protectedUntil <= now then
				ram(p)
			end
		end
	end
	for key, t in told do
		if t.due and now - t.at >= TELL then
			tell(key // 1000, key % 1000, t)
		elseif now - t.at > 5 then
			told[key] = nil
		end
	end
end

-- Whole again, and in the right hands: homes swap every match
function Targets.reset()
	now = workspace:GetServerTimeNow()
	table.clear(told)
	table.clear(rammed)
	local home = ctx.Match.home(1)
	TargetRules.homes(home) -- now, not whenever the attribute's signal comes round
	for i = #Targets.list, 1, -1 do
		local e = Targets.list[i]
		if e.target.group == "job" then
			Targets.remove(e.target.n)
		else
			e.alive, e.health, e.backAt = true, e.full, 0
			e.team = TargetRules.team(e.target, home)
			publish(e)
		end
	end
end

function Targets.init(context: { [string]: any })
	ctx = context
	local state = ReplicatedStorage:WaitForChild("MatchState")
	TargetRules.follow(state)
	folder = Instance.new("Folder")
	folder.Name = "Targets"
	for _, target in TargetRules.list do
		local health = if target.group == "base" then 1 elseif target.group == "toy" then Missions.Toys[target.kind].health else Missions.Smash.health
		add(target, health, 0)
	end
	folder.Parent = state
end

return Targets
