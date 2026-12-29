--!strict
-- How a plane moves. Pure: no instances, the same result on client (own plane) and server (bots, coasting).
--   local s = Flight.new(cf, speed)
--   local contact = Flight.step(s, input, stats, dt, Collide.cast, wind)   wind: RoomRules.wind(position, clock)
--   Flight.assist(s, input, stats, cast) -> input with wall help mixed in (touch and gamepad)
--   Flight.cframe(s) -> how to draw it (lean and barrel roll included); Flight.look(s) -> where it flies and shoots
--   Flight.push(s, velocity) -> thrown by a ram, a fan blade, ...
local Collide = require(script.Parent.Collide)
local Config = require(script.Parent.Config.Flight)
local Types = require(script.Parent.Types)

-- The contract state plus what the smoothing needs. Any code that only reads FlightState can take it.
export type State = Types.FlightState & {
	steerX: number, -- eased stick
	steerY: number,
	idle: number, -- seconds with no pitch input
	rest: number, -- seconds since the boost was let go
	touch: number, -- until the next counted contact
	swing: number, -- seconds left of turning the nose along a wall
	wall: Vector3, -- that wall's normal
	side: number, -- chosen way round
	brushed: number, -- seconds since it last touched anything
}

local H, R, B = Config.Handling, Config.Roll, Config.Bounce
local rad, sin, cos, exp, abs, min, max = math.rad, math.sin, math.cos, math.exp, math.abs, math.min, math.max
local clamp = math.clamp
local ZERO = Vector3.zero

local MAX_STEP = 1 / 30
local SKIN = 0.08 -- studs kept between a plane and what it touched
local SURGE = Config.Boost.surge
local SLOW = require(script.Parent.Config.Combat).Slow
local SWING_TIME = 0.5
local MAX_PITCH = rad(H.maxPitch)

local Flight = {}

local function lookOf(yaw: number, pitch: number): Vector3
	local c = cos(pitch)
	return Vector3.new(-sin(yaw) * c, sin(pitch), -cos(yaw) * c)
end
Flight.direction = lookOf

function Flight.angles(dir: Vector3): (number, number) -- yaw, pitch of a direction
	local flat = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
	local yaw = if flat < 1e-6 then 0 else math.atan2(-dir.X, -dir.Z)
	return yaw, math.atan2(dir.Y, flat)
end

function Flight.new(cf: CFrame, speed: number): State
	local yaw, pitch = Flight.angles(cf.LookVector)
	return {
		position = cf.Position,
		yaw = yaw,
		pitch = clamp(pitch, -MAX_PITCH, MAX_PITCH),
		bank = 0,
		speed = speed,
		boost = 1,
		boosting = false,
		rollTime = 0,
		rollDir = 0,
		rollCooldown = 0,
		knock = ZERO,
		stun = 0,
		steerX = 0,
		steerY = 0,
		idle = 1,
		rest = 10,
		touch = 0,
		swing = 0,
		wall = ZERO,
		side = 1,
		brushed = 10,
	}
end

function Flight.look(s: Types.FlightState): Vector3
	return lookOf(s.yaw, s.pitch)
end

function Flight.velocity(s: Types.FlightState): Vector3
	return lookOf(s.yaw, s.pitch) * s.speed + s.knock
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

-- Total lean to draw, barrel roll included. Right wing down is positive.
function Flight.lean(s: Types.FlightState): number
	if s.rollTime > 0 then
		return s.bank + s.rollDir * 2 * math.pi * smooth(1 - s.rollTime / R.time)
	end
	return s.bank
end

function Flight.cframe(s: Types.FlightState): CFrame
	return CFrame.new(s.position) * CFrame.fromEulerAnglesYXZ(s.pitch, s.yaw, -Flight.lean(s))
end

-- Ice lolly: `share` of its speed is gone for Slow.time, turning stays. A roll that starts shakes it off. False: it does not take,
-- the last one melted a moment ago. Hit again while frozen starts the time again and never adds up.
function Flight.freeze(s: Types.FlightState, share: number): boolean
	local ice, rest = s.ice or 0, s.iceRest or 0
	if ice <= 0 and rest > 0 or s.rollTime > 0 then
		return false
	end
	s.ice, s.iceShare, s.iceRest = SLOW.time, share, SLOW.time + SLOW.rest
	return true
end

function Flight.push(s: Types.FlightState, velocity: Vector3)
	s.knock += velocity
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function clean(n: number): number
	return if n == n then clamp(n, -1, 1) else 0
end

local function eased(now: number, want: number, dt: number): number
	local release = abs(want) < abs(now) or want * now < 0
	return now + (want - now) * (1 - exp(-(if release then H.steerRelease else H.steerResponse) * dt))
end

local function touched(s: State, normal: Vector3, into: number, _: Types.PlaneStats): boolean -- true: counts as a hit
	-- push clear, always
	local away = s.knock:Dot(normal)
	local knock = max(B.minKnock, into * B.keep)
	if away < knock then
		s.knock += normal * (knock - away)
	end
	local look = lookOf(s.yaw, s.pitch)
	if look:Dot(normal) < 0.05 then
		if s.brushed > 0.8 then -- else keep turning the same way: that is what gets a plane out of a corner
			-- which way round: where the nose already points, else where the pilot steers
			local right = Vector3.new(cos(s.yaw), 0, -sin(s.yaw))
			local slide = normal:Dot(right) -- wall normal pointing right means turning right leaves it
			s.side = if abs(s.steerX) > 0.5 and abs(slide) < 0.6
				then math.sign(s.steerX)
				elseif abs(slide) > 0.12 then math.sign(slide)
				elseif abs(s.steerX) > 0.1 then math.sign(s.steerX)
				else s.side
		end
		s.swing = SWING_TIME
		s.wall = normal
	end
	s.brushed = 0
	if s.touch > 0 then
		return false
	end
	s.touch = B.cooldown
	if into >= B.hardSpeed then
		s.stun = B.hardStun
		s.speed = max(min(s.speed, H.bounceSpeed), s.speed * 0.6)
		s.boosting = false
	else
		s.speed = max(min(s.speed, H.bounceSpeed), s.speed - into * 0.25)
	end
	return true
end

local function move(s: State, delta: Vector3, velocity: Vector3, stats: Types.PlaneStats, cast: Collide.Cast): Types.Contact?
	local contact: Types.Contact? = nil
	for _ = 1, 4 do
		local at, normal = cast(s.position, delta, stats.radius)
		if not at or not normal then
			s.position += delta
			return contact
		end
		local length = delta.Magnitude
		if delta:Dot(normal) >= 0 then
			normal = -delta / length
		end
		local gone = (at - s.position).Magnitude
		-- stop just short, measured along the path, so the next cast starts clear of the surface
		local back = min(gone, SKIN / max(0.05, -(delta:Dot(normal)) / length))
		s.position += delta * ((gone - back) / length)
		local into = max(0, -velocity:Dot(normal))
		if touched(s, normal, into, stats) then
			contact = { position = at - normal * stats.radius, normal = normal, speed = into, hard = into >= B.hardSpeed }
		end
		delta *= 1 - clamp(gone / length, 0, 1)
		delta -= normal * delta:Dot(normal)
		velocity -= normal * velocity:Dot(normal)
		if delta.Magnitude < 1e-4 then
			return contact
		end
	end
	return contact
end

local function substep(s: State, input: Types.FlightInput, roll: number, stats: Types.PlaneStats, dt: number, cast: Collide.Cast?, wind: Vector3): Types.Contact?
	s.stun = max(0, s.stun - dt)
	s.touch = max(0, s.touch - dt)
	s.brushed += dt
	s.rollCooldown = max(0, s.rollCooldown - dt)
	local ice = s.ice or 0
	if ice > 0 or (s.iceRest or 0) > 0 then
		s.ice, s.iceRest = max(0, ice - dt), max(0, (s.iceRest or 0) - dt)
	end

	if roll ~= 0 and s.rollTime <= 0 and s.rollCooldown <= 0 and s.stun <= 0 then
		s.rollTime = R.time
		s.ice = 0
		s.rollDir = if roll > 0 then 1 else -1
		s.rollCooldown = R.cooldown
	end

	-- stick, eased
	local wantX, wantY = clean(input.steer.X), clean(input.steer.Y)
	s.steerX = eased(s.steerX, wantX, dt)
	s.steerY = eased(s.steerY, wantY, dt)

	-- boost
	local canBoost = if s.boosting then s.boost > 0 else s.boost >= H.boostMinStart
	local boosting = input.boost and canBoost and s.stun <= 0
	if boosting then
		if not s.boosting then
			s.speed += max(0, stats.boostSpeed - s.speed) * SURGE
		end
		s.boost = max(0, s.boost - dt / stats.boostTime)
		s.rest = 0
	else
		s.rest += dt
		if s.rest > H.boostRefillDelay then
			s.boost = min(1, s.boost + dt / stats.boostRefill)
		end
	end
	s.boosting = boosting

	-- turning
	local lever = clean(input.throttle or 0)
	local scale = if boosting then H.boostTurn elseif input.brake then (stats.brakeTurn or H.brakeTurn) elseif lever < 0 then 1 - lever * (H.slowTurn - 1) else 1 + lever * (H.fastTurn - 1)
	if s.rollTime > 0 then
		scale *= R.turnScale
	end
	if s.stun > 0 then
		scale *= B.stunSteer
	end
	local steer = s.steerX
	if s.swing > 0 and steer * s.side < 0 then
		steer *= 0.2 -- a stick held into the wall must not pin the plane there
	end
	s.yaw = wrap(s.yaw - steer * rad(stats.turn) * scale * dt)

	local climb = s.steerY * rad(stats.pitch) * scale * dt
	if climb * s.pitch > 0 then -- soft stop at the pitch limit
		climb *= clamp((MAX_PITCH - abs(s.pitch)) / rad(14), 0, 1)
	end
	s.pitch = clamp(s.pitch + climb, -MAX_PITCH, MAX_PITCH)
	if abs(wantY) < 0.05 then
		s.idle += dt
	else
		s.idle = 0
	end
	if s.idle > H.levelDelay and s.pitch ~= 0 then
		local rate = rad(H.levelRate) * clamp((s.idle - H.levelDelay) / 0.25, 0, 1)
		local back = min(rate, abs(s.pitch) * 4) * dt -- fades out near level, no snap
		s.pitch -= math.sign(s.pitch) * min(back, abs(s.pitch))
	end
	s.bank += (s.steerX * rad(H.maxBank) - s.bank) * (1 - exp(-H.bankResponse * dt))

	-- nose swings along a wall it touched
	if s.swing > 0 then
		s.swing -= dt
		local n = s.wall
		local look = lookOf(s.yaw, s.pitch)
		if look:Dot(n) > 0.2 then
			s.swing = 0
		else
			local turn = rad(B.turnAway) * dt
			local flat = Vector3.new(n.X, 0, n.Z)
			if flat.Magnitude > 0.4 then
				s.yaw = wrap(s.yaw - s.side * turn)
			end
			if abs(n.Y) > 0.4 then
				s.pitch = clamp(s.pitch + math.sign(n.Y) * turn * 0.7, -MAX_PITCH, MAX_PITCH)
			end
		end
	end

	-- speed
	local target = if boosting then stats.boostSpeed elseif input.brake then stats.speed * H.brakeSpeed elseif lever < 0 then stats.speed * (1 + lever * (1 - H.slow)) else stats.speed * (1 + lever * (H.fast - 1))
	local slope = sin(s.pitch)
	target *= if slope < 0 then 1 - slope * H.diveSpeed else 1 - slope * H.climbSpeed
	if ice > 0 then
		target *= 1 - (s.iceShare or 0)
	end
	target = max(target, H.minSpeed)
	s.speed += (target - s.speed) * (1 - exp(-(if input.brake and not boosting then H.brakeResponse else H.speedResponse) * dt))

	-- motion
	local velocity = lookOf(s.yaw, s.pitch) * s.speed + s.knock + wind
	local delta = velocity * dt
	if s.rollTime > 0 then
		local before = smooth(1 - s.rollTime / R.time)
		s.rollTime = max(0, s.rollTime - dt)
		local after = smooth(1 - s.rollTime / R.time)
		delta += Vector3.new(cos(s.yaw), 0, -sin(s.yaw)) * (s.rollDir * R.sidestep * (after - before))
	end
	s.knock *= exp(-B.knockFade * dt)
	if s.knock.Magnitude < 0.2 then
		s.knock = ZERO
	end
	if cast then
		return move(s, delta, velocity, stats, cast)
	end
	s.position += delta
	return nil
end

function Flight.step(state: State, input: Types.FlightInput, stats: Types.PlaneStats, dt: number, cast: Collide.Cast?, wind: Vector3?): Types.Contact?
	dt = clamp(dt, 0, 0.25)
	local n = max(1, math.ceil(dt / MAX_STEP - 0.01))
	local worst: Types.Contact? = nil
	for i = 1, n do
		local contact = substep(state, input, if i == 1 then input.roll else 0, stats, dt / n, cast, wind or ZERO) -- the press counts once
		if contact and (not worst or contact.speed > worst.speed) then
			worst = contact
		end
	end
	return worst
end

-- Gentle steering away from a wall ahead. Returns a new input; the pilot's own stick always wins.
function Flight.assist(s: State, input: Types.FlightInput, stats: Types.PlaneStats, cast: Collide.Cast): Types.FlightInput
	local look = lookOf(s.yaw, s.pitch)
	local reach = s.speed * Config.WallHelp.lookAhead
	local at, normal = cast(s.position, look * reach, stats.radius)
	if not at or not normal then
		return input
	end
	local near = 1 - (at - s.position).Magnitude / reach
	local amount = Config.WallHelp.steer * clamp(0.35 + near, 0, 1)
	local right = Vector3.new(cos(s.yaw), 0, -sin(s.yaw))
	local x, y = input.steer.X, input.steer.Y
	local out = normal:Dot(right)
	if abs(normal.Y) > 0.6 then
		y += math.sign(normal.Y) * amount
	elseif abs(x) > 0.2 then
		x += math.sign(x) * amount -- help the turn they have started
	elseif abs(out) > 0.1 then
		x += math.sign(out) * amount
	else -- head on: the side with more room
		local l, r = cast(s.position, (look - right).Unit * reach, stats.radius), cast(s.position, (look + right).Unit * reach, stats.radius)
		local dl = if l then (l - s.position).Magnitude else reach
		local dr = if r then (r - s.position).Magnitude else reach
		x += if dl > dr then -amount else amount
	end
	return { steer = Vector2.new(clamp(x, -1, 1), clamp(y, -1, 1)), boost = input.boost, roll = input.roll, brake = input.brake, throttle = input.throttle }
end

-- A light hand on the stick towards `goal`: an enemy's lead point or the middle of a ring. It also calms the stick close to
-- the goal, where people swing past it. Steering clearly the other way switches it off at once. Returns a new input.
function Flight.guide(s: State, input: Types.FlightInput, stats: Types.PlaneStats, goal: Vector3, strength: number?): Types.FlightInput
	local G = Config.LineUp
	local most = strength or G.steer
	local yaw, pitch = Flight.angles(goal - s.position)
	local offX, offY = wrap(s.yaw - yaw), pitch - s.pitch -- + is right, + is up: the way the stick points
	local close = 1 - clamp(math.sqrt(offX * offX + offY * offY) / rad(G.calmAngle), 0, 1)
	local function one(stick: number, off: number, rate: number): number
		if stick * off < 0 and abs(stick) > G.letGo then
			return stick
		end
		local pull = clamp(off / rad(rate) / G.settle, -most, most)
		return clamp(stick * (1 - G.calm * close) + pull * (1 - 0.5 * abs(stick)), -1, 1)
	end
	return {
		steer = Vector2.new(one(input.steer.X, offX, stats.turn), one(input.steer.Y, offY, stats.pitch)),
		boost = input.boost,
		roll = input.roll,
		brake = input.brake,
		throttle = input.throttle,
	}
end

return Flight
