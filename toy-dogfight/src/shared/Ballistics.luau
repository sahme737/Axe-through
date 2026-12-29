--!strict
-- How shots fly. Pure maths shared by the client (drawing, aim help) and the server (the only one that decides).
--   Client drawing a `Shot` event: s = Ballistics.new(weapon, origin, dir, planeVelocity), then each frame
--     Ballistics.move(s, dt, Collide.cast, targetPosition?) -> "wall" | "end" | nil. Remove it then, or on `ShotEnd`.
--   A band shot is one event but `count` pellets: Ballistics.fan(weapon, dir) gives the directions, ids run id, id + 1, ...
local Collide = require(script.Parent.Collide)
local Config = require(script.Parent.Config.Combat)
local Types = require(script.Parent.Types)

export type Target = { position: Vector3, velocity: Vector3, radius: number?, slot: number?, grow: number? }
export type Help = { degrees: number, strength: number }
export type Shot = {
	weapon: Types.WeaponDef,
	position: Vector3,
	velocity: Vector3,
	age: number,
	bounces: number, -- left
}

local Ballistics = {}

function Ballistics.angle(a: Vector3, b: Vector3): number -- degrees
	local d = a.Magnitude * b.Magnitude
	if d < 1e-9 then
		return 0
	end
	return math.deg(math.acos(math.clamp(a:Dot(b) / d, -1, 1)))
end

-- Turns `from` towards `to` by at most `degrees`. Both unit length.
function Ballistics.turn(from: Vector3, to: Vector3, degrees: number): Vector3
	local angle = Ballistics.angle(from, to)
	if angle <= degrees or angle < 1e-3 then
		return to
	end
	local side = to - from * from:Dot(to)
	if side.Magnitude < 1e-5 then -- straight behind: any way round
		side = from:Cross(Vector3.yAxis)
		if side.Magnitude < 1e-3 then
			side = Vector3.xAxis
		end
	end
	local a = math.rad(degrees)
	return from * math.cos(a) + side.Unit * math.sin(a)
end

-- Where to aim so a shot of this speed meets the target.
function Ballistics.lead(origin: Vector3, position: Vector3, velocity: Vector3, speed: number): Vector3
	local d = position - origin
	local a = velocity:Dot(velocity) - speed * speed
	local b = 2 * d:Dot(velocity)
	local c = d:Dot(d)
	local t = math.sqrt(c) / math.max(speed, 1)
	if a < -1e-6 then
		t = (-b - math.sqrt(math.max(0, b * b - 4 * a * c))) / (2 * a)
	end
	return position + velocity * math.clamp(t, 0, 2)
end

-- The slight aim help: closes part of the gap to the lead point of the best target inside the cone. Never curves later.
-- help: Config.Combat.AimHelp degrees/strength for this input kind; nil = mouse. A target with `grow` has more of both (mercy in missions).
function Ballistics.aim(origin: Vector3, dir: Vector3, targets: { Target }, weapon: Types.WeaponDef, help: Help?): (Vector3, Target?)
	local A = Config.AimHelp
	local cone = if help then help.degrees else A.degrees.mouse
	local strength = if help then help.strength else A.strength.mouse
	local best, bestAngle, bestDir = nil :: Target?, math.huge, dir
	for _, target in targets do
		if (target.position - origin).Magnitude <= A.range then
			local to = Ballistics.lead(origin, target.position, target.velocity, weapon.speed) - origin
			if to.Magnitude > 1 then
				local angle = Ballistics.angle(dir, to)
				if angle < math.min(bestAngle, cone * (target.grow or 1)) and not (A.needsSight and Collide.blocked(origin, target.position)) then
					best, bestAngle, bestDir = target, angle, to.Unit
				end
			end
		end
	end
	if not best then
		return dir, nil
	end
	return Ballistics.turn(dir, bestDir, bestAngle * math.min(1, strength * (best.grow or 1))), best
end

-- Where the poppers of a party bomb end when nothing is in their way: flat, the first towards +X, evenly round. Server and clients agree.
function Ballistics.poppers(weapon: Types.WeaponDef, position: Vector3): { Vector3 }
	local list: { Vector3 } = {}
	local count, reach = weapon.split or 0, Config.Split.speed * Config.Split.time
	for i = 1, count do
		local a = (i - 1) / count * 2 * math.pi
		list[i] = position + Vector3.new(math.cos(a), 0, math.sin(a)) * reach
	end
	return list
end

-- Can a rocket see this target? Hold it for Config.Combat.Lock.time. slack: degrees and share of range the server forgives.
function Ballistics.lockable(position: Vector3, look: Vector3, target: Vector3, slack: number?): boolean
	local L = Config.Lock
	local d = target - position
	local range = d.Magnitude
	local s = slack or 0
	return range >= L.minRange - s and range <= L.range + s * 2 and Ballistics.angle(look, d) <= L.cone + s and not Collide.blocked(position, target)
end

-- Directions of every pellet of one press. spread = half angle of a flat fan, or of a random cone for a single pellet.
function Ballistics.fan(weapon: Types.WeaponDef, dir: Vector3): { Vector3 }
	if weapon.count <= 1 then
		return { dir }
	end
	local right = dir:Cross(Vector3.yAxis)
	right = if right.Magnitude < 1e-3 then Vector3.xAxis else right.Unit
	local list: { Vector3 } = table.create(weapon.count) :: any
	for i = 1, weapon.count do
		local a = math.rad(weapon.spread) * ((i - 1) / (weapon.count - 1) * 2 - 1)
		list[i] = dir * math.cos(a) + right * math.sin(a)
	end
	return list
end

function Ballistics.new(weapon: Types.WeaponDef, origin: Vector3, dir: Vector3, planeVelocity: Vector3?): Shot
	local inherit = Config.Inherit[weapon.id] or 0
	return {
		weapon = weapon,
		position = origin,
		velocity = dir * weapon.speed + (planeVelocity or Vector3.zero) * inherit,
		age = 0,
		bounces = if weapon.kind == "bomb" and weapon.id ~= Config.BombBay.weapon then Config.MarbleBounces else 0,
	}
end

-- One step of flight. "wall": it ends here, at s.position (just off the surface, second result is the normal). "end": out of time.
function Ballistics.move(s: Shot, dt: number, cast: Collide.Cast, target: Vector3?): (string?, Vector3?)
	local w = s.weapon
	s.age += dt
	if w.kind ~= "mine" then
		if w.homing > 0 and target then
			local speed = s.velocity.Magnitude
			local to = target - s.position
			if to.Magnitude > 0.5 then
				s.velocity = Ballistics.turn(s.velocity / speed, to.Unit, w.homing * dt) * speed
			end
		end
		if w.gravity > 0 then
			s.velocity -= Vector3.new(0, w.gravity * dt, 0)
		end
		local left = dt
		for _ = 1, 3 do
			local delta = s.velocity * left
			local size = if w.kind == "bomb" then 1.5 else 0
			local at, normal = cast(s.position, delta, size)
			if not at or not normal then
				s.position += delta
				break
			end
			local length = delta.Magnitude
			local gone = (at - s.position).Magnitude
			s.position = at + normal * 0.1
			if s.bounces <= 0 then
				return "wall", normal
			end
			s.bounces -= 1
			s.velocity = (s.velocity - normal * (2 * s.velocity:Dot(normal))) * Config.MarbleBounceKeep
			left *= 1 - math.clamp(gone / math.max(length, 1e-6), 0, 1)
		end
	end
	if s.age >= w.life then
		return "end", nil
	end
	return nil, nil
end

-- Two things moving in straight lines over the same time: when (0..1) do they first come within r? nil = never.
function Ballistics.sweep(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3, r: number): number?
	local d = p0 - q0
	local v = (p1 - p0) - (q1 - q0)
	local c = d:Dot(d) - r * r
	if c <= 0 then
		return 0
	end
	local a = v:Dot(v)
	local b = d:Dot(v)
	if a < 1e-9 or b >= 0 then
		return nil
	end
	local disc = b * b - a * c
	if disc < 0 then
		return nil
	end
	local t = (-b - math.sqrt(disc)) / a
	return if t <= 1 then t else nil
end

-- Damage at this distance from a burst. Full in the middle (whole core for the firework), falls to the rim, 0 outside.
function Ballistics.splash(weapon: Types.WeaponDef, distance: number): number
	local rim = weapon.splash
	if rim <= 0 or distance > rim then
		return 0
	end
	local core = if weapon.kind == "blast" then Config.BlastCore else 0
	local edge = if weapon.kind == "blast" then Config.BlastEdge else Config.Splash.edge
	local share = math.clamp((distance - core) / (rim - core), 0, 1)
	return weapon.damage * (1 - (1 - edge) * share)
end

return Ballistics
