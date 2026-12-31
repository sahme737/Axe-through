--!strict
-- Who is after you, and are you getting away? Worked out here from what is drawn on this screen; Hud, Effects and Audio only read it.
--   Threat.behind: number?      slot of an enemy that has sat behind you, nose on you, for Threat.time
--   Threat.missile: number?     studs to the nearest enemy missile homing on you, else nil
--   Threat.rollNow: boolean     that missile is near enough for a roll to shake it
--   Threat.brakeNow: boolean    the one behind is near enough to be overshot by an air brake, and it is ready
--   Threat.fighting: boolean    locked, locked on to, or hit or hitting within Threat.quiet seconds
--   Threat.losing: number       0 to 1, how close the enemy LOCK on you is to letting go (0 when unknown)
--   Threat.slowDown: boolean    the one you hold is too near ahead of you, or far off your nose: "SLOW DOWN!"
--   Threat.on(kind, fn)         "overshot": they flew past you, fn(slot). "lost": their LOCK let go of you, fn(slot)
-- "slipped" (you shook a missile) comes from the server, as the `Moment`. Both getaways fill the boost tank.
-- Nobody is told about an enemy's LOCK, so `losing` treats whoever was `behind` as holding one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Flight)
local Flight = require(Shared.Flight)
local MatchConfig = require(Shared.Config.Match)
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local T = Combat.Threat
local LOOK = 0.1 -- seconds between looks at the other planes

local Threat = {}
Threat.behind = nil :: number?
Threat.missile = nil :: number?
Threat.rollNow = false
Threat.brakeNow = false
Threat.fighting = false
Threat.losing = 0
Threat.slowDown = false

local ctx: { [string]: any } = {}
local listeners: { [string]: { (slot: number?) -> () } } = { overshot = {}, lost = {} }
local clock, sinceLook = 0, 0
local hitAt = -math.huge -- the last hit between you and another plane, either way
local sat: { [number]: number } = {} -- seconds each enemy has sat behind you
local hunter, huntedAt = 0, 0 -- the last one who did, until they lose you; when
local wasBraking = false
local brakeAt = -math.huge
local PAST = 75 -- degrees off its nose where you are once it has flown past
local chasers: { [number]: string } = {} -- who was "behind" you when the air brake went out, and has been "ahead" since

function Threat.on(kind: string, fn: (slot: number?) -> ())
	local list = listeners[kind]
	assert(list, "Threat.on: " .. kind)
	table.insert(list, fn)
end

local function tell(kind: string, slot: number)
	for _, fn in listeners[kind] do
		task.spawn(fn, slot)
	end
end

local function refill()
	local s: Flight.State? = ctx.Pilot.state
	if s then
		s.boost = 1
	end
end

local function clear()
	Threat.behind, Threat.missile = nil, nil
	Threat.rollNow, Threat.brakeNow = false, false
	Threat.fighting, Threat.slowDown = false, false
	Threat.losing, hunter = 0, 0
	hitAt, brakeAt = -math.huge, -math.huge
	table.clear(sat)
	table.clear(chasers)
	wasBraking = false
end

local function overshoots(s: Types.FlightState, look: Vector3)
	if clock - brakeAt > Config.AirBrake.overshoot then
		table.clear(chasers)
		return
	end
	for n, was in chasers do
		local cf: CFrame? = ctx.RemotePlanes.pose(n)
		if not cf then
			chasers[n] = nil
			continue
		end
		local d = cf.Position - s.position
		if was == "behind" and Ballistics.angle(look, d) < 90 then
			was, chasers[n] = "ahead", "ahead"
		end
		if was == "ahead" and Ballistics.angle(cf.LookVector, -d) > PAST then -- you may have turned on since
			table.clear(chasers) -- once per air brake
			if hunter == n then
				hunter = 0
			end
			sat[n] = nil
			refill()
			tell("overshot", n)
			return
		end
	end
end

local function chased(s: Types.FlightState, look: Vector3, dt: number)
	local near = math.huge
	Threat.behind = nil
	for n = if ctx.Pilot.team() == 1 then 2 else 1, MatchConfig.Seats, 2 do
		local cf: CFrame? = ctx.RemotePlanes.pose(n)
		local on = false
		if cf then
			local d = s.position - cf.Position
			on = d.Magnitude <= T.range and Ballistics.angle(cf.LookVector, d) <= T.cone and Ballistics.angle(look, d) < 90 and not Collide.blocked(cf.Position, s.position)
			sat[n] = if on then (sat[n] or 0) + dt else nil
			if on and sat[n] >= T.time and d.Magnitude < near then
				near, Threat.behind = d.Magnitude, n
			end
		else
			sat[n] = nil
		end
	end
	Threat.brakeNow = near <= Config.AirBrake.near and ctx.Input.brakeCooldown() <= 0
	if Threat.behind and Threat.behind ~= hunter then
		hunter, Threat.losing = Threat.behind :: number, 0
	end
	if Threat.behind then
		huntedAt = clock
	elseif Threat.losing == 0 and clock - huntedAt > T.quiet then
		hunter = 0 -- busy with something else
	end
	if hunter == 0 then
		Threat.losing = 0
		return
	end
	local cf: CFrame? = ctx.RemotePlanes.pose(hunter)
	if not cf then -- down
		hunter, Threat.losing = 0, 0
		return
	end
	Threat.losing = ctx.Lock.slip(Threat.losing, dt, cf.Position, cf.LookVector, s.position)
	if Threat.losing >= 1 then
		local n = hunter
		hunter, Threat.losing = 0, 0
		tell("lost", n)
	end
end

-- The plane you hold: about to fly past it, or already swung wide. Quiet once you are slow
local function tooFast(s: Types.FlightState, look: Vector3): boolean
	local n = ctx.Lock.slot
	local cf: CFrame? = if n ~= 0 and n <= MatchConfig.Seats then ctx.RemotePlanes.pose(n) else nil
	if not cf or ctx.Input.braking() or ctx.Input.throttle() < -0.5 then
		return false
	end
	local d = cf.Position - s.position
	local angle = Ballistics.angle(look, d)
	if angle > T.wideAngle then
		return true
	end
	return d.Magnitude < T.closeRange and (look * s.speed - ctx.RemotePlanes.velocity(n)):Dot(d) > 0
end

local closing = 0 -- studs a second the missile gains on you

local function step(dt: number)
	clock += dt
	local s: Flight.State? = ctx.Pilot.state
	if not s or ctx.Pilot.over() then
		clear()
		return
	end
	local was = Threat.missile
	Threat.missile = ctx.Shots.homing(ctx.Pilot.slot)
	if Threat.missile and was and dt > 0 then
		closing += (math.clamp((was - Threat.missile) / dt, 0, 160) - closing) * math.min(1, dt * 8)
	else
		closing = 0
	end
	-- the server's missile is nearer than the one on screen, the more so on a slow connection: say ROLL! in time
	Threat.rollNow = Threat.missile ~= nil and Threat.missile - math.min(closing * ctx.RemotePlanes.delay(), 70) <= Config.Roll.shake * 0.92
	local look = Flight.look(s)
	local braking = ctx.Input.braking()
	if braking and not wasBraking then
		brakeAt = clock
		table.clear(chasers)
		for n, seconds in sat do
			if seconds >= T.time then
				chasers[n] = "behind"
			end
		end
	end
	wasBraking = braking
	if next(chasers) ~= nil then
		overshoots(s, look)
	end
	sinceLook += dt
	if sinceLook >= LOOK then
		chased(s, look, sinceLook)
		Threat.slowDown = tooFast(s, look)
		sinceLook = 0
	end
	local held = ctx.Lock.slot
	Threat.fighting = held ~= 0 and held <= MatchConfig.Seats or Threat.behind ~= nil or Threat.missile ~= nil or clock - hitAt <= T.quiet
end

local function plane(n: any): boolean
	return type(n) == "number" and n >= 1 and n <= MatchConfig.Seats
end

local ON: { [string]: (any, number) -> () } = {}

function ON.Hit(data, me)
	if plane(data.by) and plane(data.slot) and data.by ~= data.slot and (data.by == me or data.slot == me) then
		hitAt = clock
	end
end

function ON.Moment(data, me)
	if data.kind == "slipped" and data.slot == me then
		refill()
	end
end

function Threat.init(context: { [string]: any })
	ctx = context
end

function Threat.start(_: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local fn, me = ON[kind], ctx.Pilot.slot
		if fn and me and type(data) == "table" then
			fn(data, me)
		end
	end)
	-- after the planes, before the camera and the screen
	RunService:BindToRenderStep("Threat", Enum.RenderPriority.Camera.Value - 1, step)
end

return Threat
