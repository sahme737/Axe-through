--!strict
-- Every shot. The server flies them all and is the only one that decides what they hit.
--   A shot starts at the moment the shooter SAW (at most Rewind.max ago) and is caught up to now against where planes really were,
--   then flies on live. So what is on target on the shooter's screen hits, with lag, and nobody can claim a hit.
--   Weapons.fire(n, origin, dir, time?) -> boolean, Weapons.special(n, origin, dir, time?, target?) -> boolean   (bots call the same)
--   Weapons.give(n, id, double?) -> boolean: false = already full. Weapons.locked(n) -> slot a rocket could lock now
-- Events: `Shot` for every trigger pull. `ShotEnd` {id, pos, normal?, hit = slot or false} for everything that hits a plane, and for
--   rockets, marbles, tacks and fireworks however they end. Pellets and bands that hit walls or run out send nothing: clients see the same wall.
-- `Shot` {slot, weapon, origin, dir, id, target?, vel?}: vel = the plane's speed (marbles add dir * vel). `Hit` may also say "crash", "ram".
-- Things (Targets, numbers above 100) are hit here too: a straight shot asks once which are near its line, the others look every step.
--   A pellet that ends on a thing sends no `ShotEnd`: every client finds the same end with TargetRules.sweep. `target` and `hit` may be things.
--   Weapons.cork(n, origin, dir): toy n shoots. `Shot` {slot = 0, weapon = "cork", from = n}
-- The missile slot: a person's `Missile` (Kits) is what refill() and rocket pickups give. Special then holds its id ("duck", "swarm"...).
--   party: `ShotEnd` of the bomb, then Split poppers fly out (Ballistics.poppers) and hit Split.time later, as weapon "party", without messages of their own
--   lolly: `Hit`.slow = the ice took (Planes). Night Manta: `Shot` {weapon = "pudding"} for every bomb that falls by itself, always a `ShotEnd`
--   Weapons.throw(def, from, origin, dir, damage, least): what a thing of a mission throws. Weapons.hush(): everything in the air is gone
--   Weapons.load(n): their missile now, without waiting
-- `Hit`.id = the id of the shot; bands and pellets of one press have their own each.
-- Calls out: Slots.mercy(n), Moments.slipped(n, by), Match.phase, Match.live(), Match.celebrating(team), Targets.near/first/behind/hurt, Batteries.power(n), Jobs.burst(pos, by, team), Jobs.endsAt, Bots.threat(n, position, id), Goals.count(n, "special"|"dodge")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Config = require(Shared.Config.Combat)
local Flying = require(Shared.Config.Flight)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local OpsConfig = require(Shared.Config.Ops)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

type Press = { counted: boolean }
type Live = Ballistics.Shot & {
	id: number,
	by: number, -- slot, 0 once its pilot has left
	team: number,
	time: number, -- server time it has been flown to
	scale: number, -- damage multiplier of the plane that fired
	power: number, -- and of its POWER, against planes
	things: { number }?, -- straight shots: targets near the line
	wallAt: number, -- straight shots: age at which the wall is reached
	wall: Vector3?,
	wallNormal: Vector3?,
	target: number?,
	targetLife: number,
	rollSeen: number, -- its target's last roll that has been dealt with
	shook: number, -- the plane that rolled it off: this shot cannot touch it any more
	blind: number, -- seconds without sight of its target
	press: Press,
	least: number?, -- never takes a plane below this share of its health (things of a mission)
	harm: number?, -- damage instead of the weapon's
}
type Popper = { shot: Live, at: number, from: Vector3, to: { Vector3 } }
type Gun = { tokens: number, at: number, specialAt: number, holdUntil: number?, emptyAt: number?, bombAt: number, cone: { number }, coneSeen: { number }, coneLife: { number } }

local Weapons = {}
Weapons.live = {} :: { Live } -- pellets, bands, rockets, marbles, fireworks
Weapons.mines = {} :: { Live }
Weapons.poppers = {} :: { Popper }
Weapons.refused = 0
Weapons.warned = 0 -- people whose shots were refused again and again: one line each in the server log

local MAX_LIVE = 220
local CATCH_UP = 1 / 30

local ctx: { [string]: any } = {}
local guns: { Gun } = {}
local nextId = 0
local now = 0
local lockAt = 0
local random = Random.new()

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < 1e12 -- clock times are about 1.8e9
end

local function finiteVector(v: any): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
end

local function takeId(count: number): number
	local id = nextId + 1
	nextId = (nextId + count) % 1000000
	return id
end

-- Endings --------------------------------------------------------------------------------------------------------------

local function finish(shot: Live, pos: Vector3, normal: Vector3?, hit: number?)
	shot.age = math.huge -- swept up at the end of the step
	Broadcast.all("ShotEnd", { id = shot.id, pos = pos, normal = normal, hit = hit or false })
end

local function damage(shot: Live, n: number, amount: number, pos: Vector3)
	local scale = shot.scale * shot.power
	if shot.least then
		local p = ctx.Planes.list[n]
		amount = math.min(shot.harm or amount, p.health - p.stats.health * shot.least)
	elseif shot.weapon.id == Missions.Cork.id then
		local p = ctx.Planes.list[n]
		amount = math.min(amount * (if ctx.Slots.newcomer(n) then Missions.Guards.newcomer else 1), p.health - p.stats.health * Missions.Guards.least)
	end
	if shot.by ~= 0 and ctx.Slots.isBot(shot.by) and not ctx.Slots.isBot(n) then
		if ctx.Slots.newcomer(n) then
			scale = shot.scale -- a robot's POWER is not for beginners
		end
		scale *= ctx.Slots.list[shot.by].tier.damageToPlayers * (if ctx.Slots.mercy(n) then MatchConfig.Mercy.damage else 1)
	end
	if ctx.Planes.hurt(n, shot.by, amount * scale, shot.weapon.id, pos, shot.id, shot.weapon.slow) and shot.by ~= 0 and shot.weapon.id ~= Config.Primary and not shot.press.counted then
		shot.press.counted = true
		if ctx.Match.live() then
			ctx.Goals.count(shot.by, "special")
		end
	end
end

local function burst(shot: Live, pos: Vector3, normal: Vector3?, direct: number?)
	finish(shot, pos, normal, direct)
	local w = shot.weapon
	local eye = if normal then pos + normal * 0.5 else pos
	for _, p in ctx.Planes.list do
		if p.alive and p.team ~= shot.team and p.n ~= direct and p.n ~= shot.shook and w.id ~= Config.BombBay.weapon then
			local gap = math.max(0, (p.state.position - pos).Magnitude - p.stats.radius)
			local amount = Ballistics.splash(w, gap)
			if amount > 0 and not (Config.Splash.needsSight and Collide.blocked(eye, p.state.position)) then
				damage(shot, p.n, amount, pos)
			end
		end
	end
	if w.split then
		table.insert(Weapons.poppers, { shot = shot, at = now + Config.Split.time, from = eye, to = Ballistics.poppers(w, eye) })
	end
	local job = w.kind == "blast" and ctx.Jobs.burst(pos, shot.by, shot.team) -- the job moves the base, not the bang
	for _, e in ctx.Targets.list do
		if e.alive and e.team ~= shot.team and e.target.n ~= direct and not (job and e.target.group == "base") then
			local amount = Ballistics.splash(w, TargetRules.distance(e.target, pos, now))
			if amount > 0 and not (Config.Splash.needsSight and not TargetRules.sees(e.target, eye, now)) then
				ctx.Targets.hurt(e.target.n, shot.by, amount * shot.scale, w.id, pos, shot.id, "splash")
			end
		end
	end
end

-- Each popper stops at the first thing in its way; one target takes at most Split.most of them
local function pop(b: Popper)
	local S, w, shot = Config.Split, b.shot.weapon, b.shot
	local small: Types.WeaponDef = table.clone(w)
	small.damage, small.splash = w.damage * S.damage, S.splash
	local took: { [number]: number } = {}
	local function hit(n: number): boolean
		took[n] = (took[n] or 0) + 1
		return took[n] <= S.most
	end
	for _, to in b.to do
		local wall = Collide.cast(b.from, to - b.from, 0)
		local at, best = wall or to, 2
		local stop = at
		for _, p in ctx.Planes.list do
			if p.alive and p.team ~= shot.team then
				local t = Ballistics.sweep(b.from, stop, p.state.position, p.state.position, w.radius + p.stats.radius)
				if t and t < best then
					best, at = t, b.from + (stop - b.from) * t
				end
			end
		end
		local _, t = ctx.Targets.first(nil, b.from, stop, w.radius, shot.team, now)
		if t < best then
			at = b.from + (stop - b.from) * t
		end
		at += if at ~= b.from then (b.from - at).Unit * 0.5 else Vector3.zero
		for _, p in ctx.Planes.list do
			if p.alive and p.team ~= shot.team then
				local amount = Ballistics.splash(small, math.max(0, (p.state.position - at).Magnitude - p.stats.radius))
				if amount > 0 and not Collide.blocked(at, p.state.position) and hit(p.n) then
					damage(shot, p.n, amount, at)
				end
			end
		end
		for _, e in ctx.Targets.list do
			if e.alive and e.team ~= shot.team then
				local amount = Ballistics.splash(small, TargetRules.distance(e.target, at, now))
				if amount > 0 and TargetRules.sees(e.target, at, now) and hit(e.target.n) then
					ctx.Targets.hurt(e.target.n, shot.by, amount * shot.scale, w.id, at, shot.id, "splash")
				end
			end
		end
	end
end

-- Flying a shot from its time to `to` ------------------------------------------------------------------------------------------

local function targetPosition(shot: Live, time: number, dt: number): Vector3?
	local n = shot.target
	if not n then
		return nil
	end
	if n > MatchConfig.Seats then
		if not ctx.Targets.up(n) then
			shot.target = nil
			return nil
		end
		local target = ctx.Targets.byNumber[n].target
		shot.blind = if TargetRules.sees(target, shot.position, time) then 0 else shot.blind + dt
		if shot.blind > Config.Lock.blind then
			shot.target = nil
			return nil
		end
		return TargetRules.aim(target, time)
	end
	local p = ctx.Planes.list[n]
	if not p.alive or p.life ~= shot.targetLife then
		shot.target = nil
		return nil
	end
	local at = ctx.Planes.at(n, time)
	if p.rolledAt ~= shot.rollSeen then -- a roll that starts with the missile close shakes it off for good; an earlier one does nothing
		shot.rollSeen = p.rolledAt
		if at and (at - shot.position).Magnitude <= Flying.Roll.shake then
			shot.target = nil
			shot.shook = n -- told "SLIPPED IT!", so it must be true
			if ctx.Match.live() then
				ctx.Goals.count(n, "dodge")
				ctx.Slots.list[n].tally.dodges += 1
				ctx.Moments.slipped(n, shot.by)
			end
			ctx.Planes.refuel(n)
			return nil
		end
	end
	if at then
		shot.blind = if Collide.blocked(shot.position, at) then shot.blind + dt else 0
		if shot.blind > Config.Lock.blind then -- round a corner: it has lost you
			shot.target = nil
			return nil
		end
	end
	return at
end

local function advance(shot: Live, to: number)
	local w = shot.weapon
	local from = shot.time
	local dt = to - from
	if dt <= 0 then
		return
	end
	shot.time = to
	local p0 = shot.position
	local ended: string?, normal: Vector3? = nil, nil
	local reach = 1 -- share of this step before it ends
	if w.kind == "gun" or w.kind == "spread" then
		local age = shot.age + dt
		local stop = math.min(shot.wallAt, w.life)
		if age >= stop then
			reach = math.clamp((stop - shot.age) / dt, 0, 1)
			ended = if shot.wallAt < w.life then "wall" else "end"
		end
		shot.age = age
		shot.position = p0 + shot.velocity * (dt * reach)
	else
		ended, normal = Ballistics.move(shot, dt, Collide.cast, targetPosition(shot, to, dt))
	end
	local p1 = shot.position
	local armed = shot.age >= w.arm

	-- the first plane it touches on the way
	local best, bestT, bestP = nil :: number?, 2, p1
	local live = to >= now - 1e-6 and dt <= CATCH_UP * 1.5
	if armed and w.id ~= Config.BombBay.weapon then
		for _, p in ctx.Planes.list do
			if p.alive and p.team ~= shot.team and p.n ~= shot.shook and p.protectedUntil <= now then
				local q0: Vector3?, q1: Vector3? = p.prev, p.state.position
				if not live then
					q0, q1 = ctx.Planes.at(p.n, from), ctx.Planes.at(p.n, to)
				end
				if q0 and q1 then
					local r = if w.kind == "bomb" then Config.MarbleFuse else w.radius + p.stats.radius
					if reach < 1 then
						q1 = q0 + (q1 - q0) * reach
					end
					local t = Ballistics.sweep(p0, p1, q0, q1 :: Vector3, r)
					if t and t < bestT then
						best, bestT, bestP = p.n, t, p0 + (p1 - p0) * t
					end
				end
			end
		end
	end
	-- or the first thing, whichever comes sooner
	local straight = w.kind == "gun" or w.kind == "spread"
	if armed and w.id ~= Missions.Cork.id and not shot.least and (not straight or shot.things) then
		local thing, t = ctx.Targets.first(shot.things, p0, p1, w.radius, shot.team, to)
		if not thing and straight and ended == "wall" then
			thing, t = ctx.Targets.behind(shot.things, p1, shot.team, to), 1
		end
		if thing and t < bestT then
			bestP = p0 + (p1 - p0) * t
			if straight then
				shot.age = math.huge
				ctx.Targets.hurt(thing, shot.by, w.damage * shot.scale, w.id, bestP, shot.id)
			elseif w.kind == "rocket" then
				ctx.Targets.hurt(thing, shot.by, w.damage * shot.scale, w.id, bestP, shot.id)
				burst(shot, bestP, nil, thing)
			else
				burst(shot, bestP, nil, nil)
			end
			return
		end
	end
	if best then
		if w.kind == "bomb" or w.kind == "blast" then
			burst(shot, bestP, nil, nil)
		else
			damage(shot, best, w.damage, bestP)
			if w.splash > 0 then
				burst(shot, bestP, nil, best)
			else
				finish(shot, bestP, nil, best)
			end
		end
	elseif ended then
		if w.kind == "gun" or w.kind == "spread" then
			shot.age = math.huge -- quietly
		elseif w.splash > 0 and (ended == "wall" or w.kind ~= "rocket") then
			burst(shot, p1, normal, nil)
		else
			finish(shot, p1, normal, nil)
		end
	end
end

local function launch(shot: Live)
	table.insert(Weapons.live, shot)
	if #Weapons.live > MAX_LIVE then
		table.remove(Weapons.live, 1)
	end
	while shot.time < now - 1e-6 and shot.age < math.huge do
		advance(shot, math.min(now, shot.time + CATCH_UP))
	end
end

-- n 0: a toy of `team`
local function make(n: number, w: Types.WeaponDef, origin: Vector3, dir: Vector3, time: number, id: number, press: Press, team: number?): Live
	local shot = Ballistics.new(w, origin, dir, if n > 0 then ctx.Planes.velocity(n) else nil) :: any
	shot.id = id
	shot.by = n
	shot.team = team or ctx.Planes.list[n].team
	shot.time = time
	shot.scale, shot.power = 1, 1
	if n > 0 and w.id == Config.Primary then
		shot.scale = ctx.Planes.list[n].stats.damage
		shot.power = Missions.Power.plane[ctx.Batteries.power(n)]
	end
	shot.targetLife = 0
	shot.rollSeen = 0
	shot.shook = 0
	shot.blind = 0
	shot.press = press
	shot.wallAt = math.huge
	if w.kind == "gun" or w.kind == "spread" then -- the house never moves: one ray settles where it stops
		local hit, normal = Collide.cast(origin, dir * (w.speed * w.life), 0)
		if hit then
			shot.wallAt = (hit - origin).Magnitude / w.speed
			shot.wall, shot.wallNormal = hit, normal
		end
		if n > 0 then
			shot.things = ctx.Targets.near(origin, dir, w.speed * math.min(w.life, shot.wallAt), shot.team)
		end
	end
	return shot
end

-- The trigger ------------------------------------------------------------------------------------------------------------------

-- Is this a shot the plane could really have fired? Bends the direction back to what aim help and lag explain.
local function check(n: number, origin: Vector3, dir: Vector3, time: number?): (Vector3?, Vector3, number)
	local p = ctx.Planes.list[n]
	local R = Config.Rewind
	local s = p.state
	if (origin - s.position).Magnitude > R.originSlack or dir.Magnitude < 0.5 then
		return nil, dir, now
	end
	dir = dir.Unit
	local nose = ctx.Planes.look(n)
	local angle = Ballistics.angle(nose, dir)
	if angle > R.directionSlack then
		return nil, dir, now
	end
	local allowed = Config.AimHelp.serverMax + p.stats.turn * 0.17 * (if s.speed < p.stats.speed * 0.7 then (p.stats.brakeTurn or Flying.Handling.brakeTurn) else 1) -- help, plus one lost update of turning
	if angle > allowed then
		dir = Ballistics.turn(nose, dir, allowed)
	end
	if Collide.blocked(s.position, origin) then
		origin = s.position -- the muzzle is poking through a wall: shoot from inside
	end
	return origin, dir, math.clamp(time or now, now - R.max, now)
end

local function canShoot(n: number): boolean
	local p = ctx.Planes.list[n]
	return p.alive == true and not p.parked and (not ctx.Match.calm() or ctx.Match.celebrating(p.team))
end

local function spend(gun: Gun, rate: number): boolean
	local R = Config.Rewind
	gun.tokens = math.min(R.rateBurst, gun.tokens + (now - gun.at) * rate * R.rateSlack)
	gun.at = now
	if gun.tokens < 1 then
		return false
	end
	gun.tokens -= 1
	return true
end

-- A person's trigger must never go dead in silence again (it did, for a day: the clock was "not a finite number")
local rows: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- refused in a row; huge = already warned
local function judged(player: Player, n: number, ok: boolean, why: string)
	local row = rows[player] or 0
	if row == math.huge then
		return
	end
	row = if ok then 0 else row + 1
	if row >= Config.Rewind.refusedInRow then
		row = math.huge
		Weapons.warned += 1
		warn(`Weapons: {Config.Rewind.refusedInRow} shots in a row refused for slot {n} ({why})`)
	end
	rows[player] = row
end

function Weapons.fire(n: number, origin: Vector3, dir: Vector3, time: number?): boolean
	now = workspace:GetServerTimeNow()
	local w = Config.Weapons[Config.Primary]
	if not canShoot(n) or not spend(guns[n], w.rate * (ctx.Planes.list[n].stats.gunRate or 1)) then
		Weapons.refused += 1
		return false
	end
	local from, way, at = check(n, origin, dir, time)
	if not from then
		Weapons.refused += 1
		return false
	end
	local a, b = random:NextNumber() * 2 * math.pi, math.sqrt(random:NextNumber()) * math.rad(w.spread)
	way = (way + (CFrame.lookAt(Vector3.zero, way) * Vector3.new(math.cos(a) * b, math.sin(a) * b, 0))).Unit
	ctx.Planes.unprotect(n)
	ctx.Planes.list[n].firedAt = now
	ctx.Planes.list[n].activeAt = now
	ctx.Ops.shot(n)
	local id = takeId(1)
	Broadcast.all("Shot", { slot = n, weapon = w.id, origin = from, dir = way, id = id })
	launch(make(n, w, from, way, at, id, { counted = false }))
	return true
end

local function lockOf(n: number, wanted: any): number?
	if type(wanted) ~= "number" or wanted % 1 ~= 0 or wanted < 1 then
		return nil
	end
	if wanted > MatchConfig.Seats then -- a thing: no time needed, it is not going anywhere
		local e = ctx.Targets.byNumber[wanted]
		local p = ctx.Planes.list[n]
		if not e or not e.alive or e.team == p.team then
			return nil
		end
		local at, slack = p.state.position, Config.LockOn.serverSlack
		local d = TargetRules.aim(e.target, now) - at
		local good = d.Magnitude <= Config.Lock.range + slack * 2 and Ballistics.angle(ctx.Planes.look(n), d) <= Config.Lock.cone + slack
		return if good and TargetRules.sees(e.target, at, now) then wanted else nil
	end
	local me, it = ctx.Planes.list[n], ctx.Planes.list[wanted]
	if it.team == me.team or not it.alive or it.protectedUntil > now or guns[n].coneLife[wanted] ~= it.life then
		return nil
	end
	if guns[n].cone[wanted] < Config.Lock.time * 0.6 then -- the player watched the lock fill; we saw it a little later
		return nil
	end
	return if Ballistics.lockable(me.state.position, ctx.Planes.look(n), it.state.position, if ctx.Slots.isBot(n) then 10 else Config.LockOn.serverSlack) then wanted else nil
end

function Weapons.locked(n: number): number?
	local best, time = nil :: number?, Config.Lock.time
	for i, t in guns[n].cone do
		if t >= time then
			best, time = i, t
		end
	end
	return best
end

local function ownFirework(n: number): Live?
	for _, shot in Weapons.live do
		if shot.by == n and shot.weapon.kind == "blast" and shot.age < math.huge then
			return shot
		end
	end
	return nil
end

function Weapons.special(n: number, origin: Vector3, dir: Vector3, time: number?, target: any): boolean
	now = workspace:GetServerTimeNow()
	local flying = ownFirework(n)
	if flying then
		if flying.age >= flying.weapon.arm then
			burst(flying, flying.position, nil, nil)
			return true
		end
		return false
	end
	local slot, gun = ctx.Slots.list[n], guns[n]
	local w = Config.Weapons[slot.attrs.Special]
	if not w or slot.attrs.SpecialAmmo <= 0 or not canShoot(n) or now - gun.specialAt < 1 / w.rate / Config.Rewind.rateSlack then
		return false
	end
	local from, way, at = check(n, origin, dir, time)
	if not from then
		Weapons.refused += 1
		return false
	end
	gun.specialAt = now
	local p = ctx.Planes.list[n]
	ctx.Planes.unprotect(n)
	p.firedAt = now
	p.activeAt = now
	local ammo = slot.attrs.SpecialAmmo - 1
	ctx.Slots.set(slot, "SpecialAmmo", ammo)
	if ammo <= 0 then
		ctx.Slots.set(slot, "Special", "")
		gun.holdUntil = nil
	end
	local ways = Ballistics.fan(w, way)
	local id = takeId(#ways)
	local press = { counted = false }
	if w.kind == "mine" then
		local back = p.state.position - ctx.Planes.look(n) * (p.stats.radius + w.radius * 0.5)
		if Collide.blocked(p.state.position, back) then
			back = p.state.position
		end
		local mine = make(n, w, back, way, now, id, press)
		mine.velocity = Vector3.zero
		local own, oldest = 0, nil :: Live?
		for _, m in Weapons.mines do
			if m.by == n and m.age < math.huge then
				own += 1
				oldest = oldest or m
			end
		end
		if oldest and own >= Config.MinesPerPlane then
			finish(oldest, oldest.position, nil, nil)
		end
		table.insert(Weapons.mines, mine)
		Broadcast.all("Shot", { slot = n, weapon = w.id, origin = back, dir = way, id = id })
		return true
	end
	local lock = if w.kind == "rocket" then lockOf(n, target) else nil
	Broadcast.all("Shot", { slot = n, weapon = w.id, origin = from, dir = way, id = id, target = lock, vel = p.state.speed })
	for i, pellet in ways do
		local shot = make(n, w, from, pellet, at, id + i - 1, press)
		if lock then
			shot.target = lock
			if lock <= MatchConfig.Seats then
				shot.targetLife = ctx.Planes.list[lock].life
				shot.rollSeen = ctx.Planes.list[lock].rolledAt
				if i == 1 and ctx.Slots.isBot(lock) then
					ctx.Bots.threat(lock, shot)
				end
			end
		end
		launch(shot)
	end
	return true
end

function Weapons.cork(from: number, origin: Vector3, dir: Vector3)
	now = workspace:GetServerTimeNow()
	local w = Missions.Cork
	local a, b = random:NextNumber() * 2 * math.pi, math.sqrt(random:NextNumber()) * math.rad(w.spread)
	dir = (dir + (CFrame.lookAt(Vector3.zero, dir) * Vector3.new(math.cos(a) * b, math.sin(a) * b, 0))).Unit
	local id = takeId(1)
	Broadcast.all("Shot", { slot = 0, weapon = w.id, from = from, origin = origin, dir = dir, id = id })
	launch(make(0, w, origin, dir, now, id, { counted = true }, ctx.Targets.team(from)))
end

function Weapons.throw(w: Types.WeaponDef, from: number, origin: Vector3, dir: Vector3, harm: number, least: number)
	now = workspace:GetServerTimeNow()
	local id = takeId(1)
	Broadcast.all("Shot", { slot = 0, weapon = w.id, from = from, origin = origin, dir = dir, id = id })
	local shot = make(0, w, origin, dir, now, id, { counted = true }, 2)
	shot.harm, shot.least = harm, least
	launch(shot)
end

-- Night Manta: a bomb falls when something of theirs that is not a plane lies in the box below
local function bombs()
	local B = Config.BombBay
	for _, p in ctx.Planes.list do
		local every, gun = p.stats.bombBay, guns[p.n]
		if not every or not p.alive or p.protectedUntil > now or now - gun.bombAt < every or not canShoot(p.n) then
			continue
		end
		local look = ctx.Planes.look(p.n)
		local ahead = Vector3.new(look.X, 0, look.Z)
		if ahead.Magnitude < 0.05 then
			continue
		end
		ahead = ahead.Unit
		local right = Vector3.new(-ahead.Z, 0, ahead.X)
		for _, e in ctx.Targets.list do
			if e.alive and e.team == 3 - p.team then
				local d = TargetRules.at(e.target, now) - p.state.position
				local radius = e.target.radius
				local forward = d:Dot(ahead)
				if -d.Y >= B.down[1] and -d.Y <= B.down[2] and forward >= 0 and forward <= B.ahead + radius and math.abs(d:Dot(right)) <= B.side + radius and TargetRules.sees(e.target, p.state.position, now) then
					local own = 0
					for _, shot in Weapons.live do
						own += if shot.by == p.n and shot.weapon.id == B.weapon and shot.age < math.huge then 1 else 0
					end
					if own < B.mostAlive then
						gun.bombAt = now
						local w, id = Config.Weapons[B.weapon], takeId(1)
						local from = p.state.position - Vector3.new(0, p.stats.radius * 0.5, 0)
						Broadcast.all("Shot", { slot = p.n, weapon = w.id, origin = from, dir = look, id = id, vel = p.state.speed })
						launch(make(p.n, w, from, look, now, id, { counted = true }))
					end
					break
				end
			end
		end
	end
end

-- Carrying -----------------------------------------------------------------------------------------------------------------------

local function missileOf(slot: any): string -- what is in the slot
	local id = slot.attrs.Missile
	if ctx.Ops.twist() == "ducks" then
		return "duck"
	end
	return if type(id) == "string" and Config.Missiles.loadout[id] then id else Config.Missiles.id
end

function Weapons.give(n: number, id: string, double: boolean?): boolean
	local slot = ctx.Slots.list[n]
	if (id == Config.Missiles.id and Config.Missiles.pickupIsYours) or (ctx.Ops.twist() == "ducks" and id ~= "firework") then
		id = missileOf(slot)
	end
	local w = Config.Weapons[id]
	local has = slot.attrs.Special
	if not w or not ctx.Planes.list[n].alive then
		return false
	end
	if has == "firework" and id ~= "firework" and Config.Pickups.fireworkBlocksPickups then
		return false
	end
	local ammo = w.ammo
	if id ~= "firework" then
		ammo = math.ceil(ammo * (Config.AmmoScale[slot.attrs.PlaneId] or 1))
	end
	if double then
		ammo *= Config.BonusAmmo
	end
	if has == id and slot.attrs.SpecialAmmo >= ammo then
		return false
	end
	ctx.Slots.set(slot, "Special", id)
	ctx.Slots.set(slot, "SpecialAmmo", ammo)
	-- goes off by itself in time to count
	guns[n].holdUntil = if id == "firework" then math.min(workspace:GetServerTimeNow() + MatchConfig.Train.fireworkHold, ctx.Jobs.endsAt - w.life - 0.3) else nil
	return true
end

function Weapons.lost(n: number) -- went down: nothing carried survives
	local slot = ctx.Slots.list[n]
	ctx.Slots.set(slot, "Special", "")
	ctx.Slots.set(slot, "SpecialAmmo", 0)
	guns[n].holdUntil = nil
end

function Weapons.forget(n: number) -- somebody else sits here now: old shots score for nobody
	for _, list in { Weapons.live, Weapons.mines } do
		for _, shot in list do
			if shot.by == n then
				shot.by = 0
			end
		end
	end
end

function Weapons.clear()
	for _, m in Weapons.mines do
		if m.age < math.huge then
			finish(m, m.position, nil, nil)
		end
	end
	table.clear(Weapons.live)
	table.clear(Weapons.mines)
	table.clear(Weapons.poppers)
	for n, gun in guns do
		gun.holdUntil = nil
		for i in gun.cone do
			gun.cone[i] = 0
		end
		Weapons.lost(n)
	end
end

function Weapons.hush()
	for _, list in { Weapons.live, Weapons.mines } do
		for _, shot in list do
			if shot.age < math.huge then
				finish(shot, shot.position, nil, nil)
			end
		end
		table.clear(list)
	end
	table.clear(Weapons.poppers)
end

local function sweepUp(list: { Live })
	for i = #list, 1, -1 do
		if list[i].age == math.huge then
			list[i] = list[#list]
			list[#list] = nil
		end
	end
end

local function homes(id: string): boolean
	local w = Config.Weapons[id]
	return w ~= nil and w.kind == "rocket"
end

-- Who has whom in front of a rocket, ten times a second
local function locks(dt: number)
	local L = Config.Lock
	for _, me in ctx.Planes.list do
		local gun = guns[me.n]
		-- people may lock before they carry a missile, and with the nose further off: LOCK holds on while they turn
		local bot = ctx.Slots.isBot(me.n)
		local armed = me.alive and (not bot or homes(ctx.Slots.list[me.n].attrs.Special))
		local slack = if bot then 2 else Config.LockOn.serverWatch
		for _, it in ctx.Planes.list do
			if it.team ~= me.team then
				local i = it.n
				if armed and it.alive and gun.coneLife[i] == it.life and Ballistics.lockable(me.state.position, ctx.Planes.look(me.n), it.state.position, slack) then
					gun.cone[i] = math.min(gun.cone[i] + dt, 5)
					gun.coneSeen[i] = now
				elseif gun.cone[i] > 0 and (not armed or not it.alive or now - gun.coneSeen[i] > L.keep) then
					gun.cone[i] = 0
				end
				gun.coneLife[i] = it.life
			end
		end
	end
end

-- A person with nothing to fire gets missiles back after a while: more with POWER
function Weapons.load(n: number)
	local slot = ctx.Slots.list[n]
	guns[n].emptyAt = nil
	ctx.Slots.set(slot, "Special", missileOf(slot))
	local scale = Missions.Power.missiles[ctx.Batteries.power(n)] * (Config.AmmoScale[slot.attrs.PlaneId] or 1)
	ctx.Slots.set(slot, "SpecialAmmo", math.ceil(Config.Missiles.ammo * scale))
end

local function refill()
	local M = Config.Missiles
	if not ctx.Ops.missiles() then
		return
	end
	local twist = ctx.Ops.twist()
	for _, p in ctx.Planes.list do
		local gun, slot = guns[p.n], ctx.Slots.list[p.n]
		if not p.alive or p.parked or slot.attrs.Special ~= "" or ctx.Slots.isBot(p.n) then
			gun.emptyAt = nil
		elseif not gun.emptyAt then
			gun.emptyAt = now
		elseif now - gun.emptyAt >= (if gun.emptyAt - p.spawnedAt < 1 then M.first elseif twist == "rockets" then OpsConfig.TwistRules.rockets else M.loadout[missileOf(slot)] or M.refill) then
			Weapons.load(p.n)
		end
	end
end

function Weapons.step(dt: number, time: number)
	now = time
	if now >= lockAt then
		lockAt = now + 0.1
		locks(math.max(0.1, dt))
		refill()
		bombs()
	end
	for i = #Weapons.poppers, 1, -1 do
		if now >= Weapons.poppers[i].at then
			pop(table.remove(Weapons.poppers, i) :: Popper)
		end
	end
	for i = 1, #Weapons.live do
		local shot = Weapons.live[i]
		if shot.age < math.huge then
			advance(shot, now)
		end
	end
	sweepUp(Weapons.live)
	for _, m in Weapons.mines do
		m.age += dt
		m.time = now
		if m.age >= m.weapon.life then
			if m.age < math.huge then
				finish(m, m.position, nil, nil)
			end
		elseif m.age >= m.weapon.arm then
			for _, p in ctx.Planes.list do
				if p.alive and p.team ~= m.team and p.protectedUntil <= now and Ballistics.sweep(m.position, m.position, p.prev, p.state.position, m.weapon.radius + p.stats.radius) then
					damage(m, p.n, m.weapon.damage, m.position)
					finish(m, m.position, nil, p.n)
					break
				end
			end
		end
	end
	sweepUp(Weapons.mines)
	for n, gun in guns do
		if gun.holdUntil and now >= gun.holdUntil then
			gun.holdUntil = nil
			local p = ctx.Planes.list[n]
			local look = ctx.Planes.look(n)
			if p.alive then
				Weapons.special(n, p.state.position + look * Config.MuzzleGap, look, nil, nil)
			end
		end
	end
end

function Weapons.init(context: { [string]: any })
	ctx = context
	for n = 1, MatchConfig.Seats do
		guns[n] = {
			tokens = 0,
			at = 0,
			specialAt = -10,
			bombAt = -10,
			holdUntil = nil,
			cone = table.create(MatchConfig.Seats, 0),
			coneSeen = table.create(MatchConfig.Seats, 0),
			coneLife = table.create(MatchConfig.Seats, 0),
		}
	end
end

function Weapons.start(_: any)
	Broadcast.onReady(function(player: Player)
		for _, m in Weapons.mines do
			if m.age < math.huge then
				Broadcast.to(player, "Shot", {
					slot = m.by,
					team = m.team,
					weapon = m.weapon.id,
					origin = m.position,
					dir = Vector3.zAxis,
					id = m.id,
					age = m.age,
					late = true,
				})
			end
		end
	end)
	local allowed = ctx.Slots.limiter(Config.Weapons[Config.Primary].rate * 2, 12)
	local allowedSpecial = ctx.Slots.limiter(6, 6)
	Net.event("Fire").OnServerEvent:Connect(function(player: Player, origin: any, dir: any, time: any)
		local n = ctx.Slots.of(player)
		if not n or not allowed(player) then
			return
		end
		if not finiteVector(origin) or not finiteVector(dir) or not finite(time) then
			Weapons.refused += 1
			judged(player, n, false, "bad numbers")
		elseif canShoot(n) then -- a trigger held while going down is nothing to report
			judged(player, n, Weapons.fire(n, origin, dir, time), "too fast, or not from its own nose")
		end
	end)
	Net.event("Special").OnServerEvent:Connect(function(player: Player, origin: any, dir: any, time: any, target: any)
		local n = ctx.Slots.of(player)
		if not n or not allowedSpecial(player) then
			return
		end
		if finiteVector(origin) and finiteVector(dir) and finite(time) then
			Weapons.special(n, origin, dir, time, if finite(target) then target else nil)
		else
			Weapons.refused += 1
			judged(player, n, false, "bad numbers")
		end
	end)
end

return Weapons
