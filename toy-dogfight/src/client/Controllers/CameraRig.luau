--!strict
-- The camera. Flying: behind the plane, turned the way it is going, close to walls without popping. Down: round whoever
-- got you. Menu: slow drifts through Layout.Spectate.
--   CameraRig.mode("fly" | "menu" | "watch", slot?, position?)   watch: circle that slot, or the position, or what is in view
--   CameraRig.mode(): string       what it is doing now
--   CameraRig.kick(amount)         0..1, the biggest one counts; does nothing with "Less camera shake"
--   CameraRig.punch(degrees, seconds)   the view tightens and springs back; nothing with "Less camera shake" either
--   CameraRig.sway(degrees)        the picture leans by so much while this is called every frame; not with "Less camera shake"
--   CameraRig.target(): number?    the enemy you are chasing: nearest to your nose, in sight and in range
--   CameraRig.targetDistance()     studs, 30 to 120: how far ahead the aim circle sits
--   CameraRig.clear(position): number   0..1, how much of a floating thing there may show: nothing right in front of the lens or
--                                  between it and your own plane, nor something close cut off by the edge of the screen
--   CameraRig.snap()               forget the past: the plane has just appeared somewhere else
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Flying = require(Shared.Config.Flight)
local Flight = require(Shared.Flight)
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local Ui = require(Shared.Config.Ui)

local Aim, Config = Flying.Aim, Flying.Camera

local rad, sin, cos, exp = math.rad, math.sin, math.cos, math.exp

local SOFT = 2.6 -- radius of the first, early feeler; below every plane's own radius
local SQUEEZE, RELEASE = 14, 2.2 -- 1/s: coming in when something is near, and drifting back out
local LAUNCH = 11 -- studs behind the plane as it leaves the shelf
local KICK_ANGLE, KICK_FADE = 2.4, 2.6 -- degrees at full kick, 1/s
local WRECK = 0.9 -- seconds on your own falling pieces before turning to the one who did it
local ORBIT = 14 -- degrees/s
local VIEW = 13 -- seconds per menu view
local PELLET = Combat.Weapons[Combat.Primary].speed
local PUSH = 16 -- studs a menu view creeps forward

local CameraRig = {}

local ctx: { [string]: any } = {}
local current = "menu"
local clock = 0
local eye = CFrame.identity
local fov: number = Config.fov
local yaw, pitch = 0, 0
local bank = 0
local sway, swayGoal = 0, 0
local distance: number = Config.distance
local kick = 0
-- Boost and air brake: distance and view follow the same curve, eased at both ends, so that neither runs ahead of the other
local pull, pullGoal = 0, 0 -- studs further back (boost) or nearer (air brake)
local braced, bracedGoal = 0, 0 -- 0..1: how far the view has tightened for the brake
local punch = { degrees = 0, seconds = 0.25, age = math.huge }
local chased: number? = nil
local aimDistance: number = Aim.far

local function ease(rate: number, dt: number): number
	return 1 - exp(-rate * dt)
end

local function turn(from: number, to: number, k: number): number
	return from + ((to - from + math.pi) % (2 * math.pi) - math.pi) * k
end

function CameraRig.kick(amount: number)
	local scale: number = ctx.Quality.shake()
	if amount == amount then
		kick = math.clamp(math.max(kick, amount * scale), 0, 1)
	end
end

function CameraRig.punch(degrees: number, seconds: number)
	punch.degrees, punch.seconds, punch.age = degrees * (ctx.Quality.shake() :: number), math.max(seconds, 0.01), 0
end

function CameraRig.sway(degrees: number)
	swayGoal = rad(degrees) * (ctx.Quality.shake() :: number)
end

function CameraRig.target(): number?
	return chased
end

function CameraRig.targetDistance(): number
	return aimDistance
end

-- The same choice as the lead marker on screen: the plane whose lead point is nearest to the nose
local function chase(dt: number)
	local slot: number?, cf: CFrame? = ctx.Pilot.slot, ctx.Pilot.cframe()
	chased = nil
	local want: number = Aim.far
	if slot and cf then
		local match = ReplicatedStorage:FindFirstChild("MatchState")
		local slots = match and match:FindFirstChild("Slots")
		local best = math.cos(rad(Ui.Hud.leadCone))
		for n = slot % 2 + 1, MatchConfig.Seats, 2 do -- every other seat is an enemy
			local other: CFrame? = ctx.RemotePlanes.pose(n)
			local f = slots and slots:FindFirstChild(tostring(n))
			if other and ctx.RemotePlanes.sees(n) and not (f and f:GetAttribute("Protected") == true) then
				local d: number = (other.Position - cf.Position).Magnitude
				local ahead = other.Position + ctx.RemotePlanes.velocity(n) * (d / PELLET) - cf.Position
				if d > 1 and d < Ui.Hud.leadRange and ahead.Magnitude > 1 then
					local dot = cf.LookVector:Dot(ahead.Unit)
					if dot > best then
						best = dot
						chased = n
						want = math.clamp(d, Aim.near, Aim.far)
					end
				end
			end
		end
		if not chased then -- no plane to shoot at: the aim circle sits on the toy, fort or snack ahead
			for _, t in ctx.Things.targets() do
				local to = t.position - cf.Position
				if to.Magnitude > 1 and to.Magnitude < Ui.Hud.leadRange and cf.LookVector:Dot(to.Unit) > best then
					best = cf.LookVector:Dot(to.Unit)
					want = math.clamp(to.Magnitude, Aim.near, Aim.far)
				end
			end
		end
	end
	aimDistance += (want - aimDistance) * ease(Aim.response, dt)
end

function CameraRig.clear(position: Vector3): number
	local far = (position - eye.Position).Magnitude
	local share = math.clamp((far - Config.lens[1]) / (Config.lens[2] - Config.lens[1]), 0, 1)
	local close = math.clamp(2 - far / Config.lens[2], 0, 1)
	local camera = workspace.CurrentCamera
	if share > 0 and close > 0 and camera then
		local p = eye:PointToObjectSpace(position)
		local tall = math.max(-p.Z, 0.1) * math.tan(math.rad(camera.FieldOfView) / 2)
		local view = camera.ViewportSize
		local out = math.max(math.abs(p.Y) / tall, math.abs(p.X) / (tall * view.X / math.max(view.Y, 1))) -- 1 is the edge
		out += Config.lane / tall / 2 -- its own size
		share *= 1 - close * (1 - math.clamp((1 - out) / Config.rim, 0, 1))
	end
	local cf: CFrame? = if share > 0 then ctx.Pilot.cframe() else nil
	if cf then
		local line = cf.Position - eye.Position
		local long = line.Magnitude
		if long > 1 then
			local along = (position - eye.Position):Dot(line.Unit)
			if along > 0 and along < long - 3 then
				local side = (position - eye.Position - line.Unit * along).Magnitude
				share *= math.clamp((side - Config.lane) / Config.lane, 0, 1)
			end
		end
	end
	return share
end

function CameraRig.snap()
	local cf: CFrame? = ctx.Pilot and ctx.Pilot.cframe()
	if cf then
		yaw, pitch = Flight.angles(cf.LookVector)
		bank, sway, pull, pullGoal, braced, bracedGoal = 0, 0, 0, 0, 0, 0
		distance = LAUNCH
	end
end

-- How far the camera may stand from `from` along `offset`: the wide feeler eases it in early, the thin one is final.
-- `extra` of it is already eased by whoever asks.
local function reach(from: Vector3, offset: Vector3, dt: number, extra: number): number
	local full = offset.Magnitude
	local soft, near = full, full
	local a = Collide.cast(from, offset, SOFT)
	if a then
		soft = (a - from).Magnitude
		local b = Collide.cast(from, offset, Config.radius * 0.6)
		near = if b then (b - from).Magnitude else full
	end
	soft = math.max(soft, math.min(near, Config.minDistance))
	soft -= extra
	distance += (soft - distance) * ease(if soft < distance then SQUEEZE else RELEASE, dt)
	distance = math.clamp(distance, 0.5 - extra, math.max(near, 0.5) - extra)
	return distance + extra
end

local function standard(): number
	local device: (() -> string)? = ctx.Quality.device
	return if device and device() == "phone" then Config.phone else Config.distance
end

local function fly(dt: number, cf: CFrame, state: Flight.State)
	local lively: number = ctx.Quality.shake()
	local slot: number? = ctx.Pilot.slot
	local braking = slot ~= nil and ctx.RemotePlanes.braking(slot)
	local want = if state.boosting then Config.boostBack elseif braking then -Config.brakeIn else 0
	local p = ease(Config.pull, dt)
	pullGoal += (want * lively - pullGoal) * p
	pull += (pullGoal - pull) * p
	bracedGoal += ((if braking then lively else 0) - bracedGoal) * p
	braced += (bracedGoal - braced) * p
	local look = cf.LookVector
	local wantYaw, wantPitch = Flight.angles(look)
	local k = ease(Config.follow, dt)
	yaw, pitch = turn(yaw, wantYaw, k), pitch + (wantPitch - pitch) * k
	bank += (state.bank * Config.roll - bank) * k
	sway, swayGoal = sway + (swayGoal - sway) * ease(3, dt), 0
	local at = cf.Position
	local offset = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0):VectorToWorldSpace(Vector3.new(0, Config.height, standard()))
	local spot = at + offset.Unit * reach(at, offset + offset.Unit * pull, dt, pull)
	-- looks at a point ahead of the nose, so a turn opens the view into the turn
	eye = CFrame.lookAt(spot, at + look * Config.lookAhead + Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, sway - bank)
	local stats = ctx.Pilot.stats()
	local rush = math.clamp((state.speed - stats.speed) / math.max(1, stats.boostSpeed - stats.speed), 0, 1)
	local wide = Config.fov + (Config.boostFov - Config.fov) * (if state.boosting then math.max(rush, 0.5) else rush * 0.6)
	wide += Config.diveFov * math.clamp(-look.Y / 0.8, 0, 1) * lively
	fov += (wide - fov) * ease(Config.fovResponse, dt)
end

-- Down: your pieces first, then the one who got you ------------------------------------------------------------

local watch = { slot = nil :: number?, spot = Vector3.zero, since = 0, angle = 0, focus = Vector3.zero, turned = false }

-- Squeezed against a wall you would only see a wing: stand where there is most room instead
local sinceMove = 0
local function roomier(out: number)
	local best, bestRoom = watch.angle, 0
	for i = 0, 11 do
		local angle = watch.angle + i * math.pi / 6
		local offset = Vector3.new(sin(angle) * out, out * 0.35, cos(angle) * out)
		local hit = Collide.cast(watch.focus, offset, SOFT)
		local room = if hit then (hit - watch.focus).Magnitude else offset.Magnitude
		if room > bestRoom + 4 then
			best, bestRoom = angle, room
		end
	end
	if best ~= watch.angle then
		watch.angle = best
		distance = math.max(bestRoom * 0.9, Config.minDistance)
	end
end

local function circle(dt: number)
	watch.since += dt
	local slot = watch.slot
	if slot and watch.since > WRECK then
		local cf = ctx.RemotePlanes.pose(slot)
		if cf then
			watch.spot = cf.Position
			if not watch.turned then
				watch.turned = true
				local away = eye.Position - watch.spot
				if away.Magnitude > 160 or Collide.blocked(eye.Position, watch.spot) then
					watch.focus = watch.spot -- in another room: a clean cut, not a dive through the wall
					watch.angle = math.atan2(away.X, away.Z)
					distance = Config.minDistance * 2
				end
			end
		else
			watch.slot = nil -- gone too: stay where it was
		end
	end
	watch.focus += (watch.spot - watch.focus) * ease(4, dt)
	watch.angle += rad(ORBIT) * dt
	local out = if watch.since > WRECK then Config.spectate else Config.distance
	local offset = Vector3.new(sin(watch.angle) * out, out * 0.35, cos(watch.angle) * out)
	sinceMove += dt
	if watch.since > WRECK and sinceMove > 1.2 then
		local wall = Collide.cast(watch.focus, offset, SOFT)
		if wall and (wall - watch.focus).Magnitude < out * 0.5 then
			sinceMove = 0
			roomier(out)
			offset = Vector3.new(sin(watch.angle) * out, out * 0.35, cos(watch.angle) * out)
		end
	end
	local spot = watch.focus + offset.Unit * reach(watch.focus, offset, dt, 0)
	local goal = CFrame.lookAt(spot, watch.focus)
	-- glide when it is a short way, so the first moment does not jerk
	eye = if (spot - eye.Position).Magnitude < 60 then eye:Lerp(goal, ease(7, dt)) else goal
	fov += (Config.fov - 6 - fov) * ease(2, dt)
end

-- Menu ------------------------------------------------------------------------------------------------------------

local view, viewFor, creep = 0, math.huge, 0

local function drift(dt: number)
	viewFor += dt
	if viewFor > VIEW or not Layout.Spectate[view] then
		viewFor = 0
		view = view % #Layout.Spectate + 1
		local v = Layout.Spectate[view].cf
		local hit = Collide.cast(v.Position, v.LookVector * (PUSH + 6), 3)
		creep = if hit then math.max(0, (hit - v.Position).Magnitude - 6) else PUSH
	end
	local v = Layout.Spectate[view]
	local t = viewFor / VIEW
	eye = v.cf * CFrame.new(0, 0, -creep * t) * CFrame.Angles(rad(1.2) * sin(t * 3), rad(7) * (t - 0.5), 0)
	fov = v.fov - 3 * t
end

function CameraRig.mode(wanted: string?, slot: number?, position: Vector3?): string
	if not wanted then
		return current
	end
	if wanted == "watch" then
		if not slot and not position and current == "watch" and watch.slot then
			return current -- already looking at someone: the best pilot, after a match
		end
		if not position and not (slot and ctx.RemotePlanes.pose(slot)) then
			slot = ctx.Pilot.slot -- nobody given, or nothing to see there: your own plane
		end
		local at = position
		if not at then
			local cf = if slot then ctx.RemotePlanes.pose(slot) else nil
			at = if cf then cf.Position else eye.Position + eye.LookVector * 24
		end
		local spot = at :: Vector3
		watch.slot, watch.spot, watch.focus = slot, spot, spot
		watch.since, watch.turned = if position then 0 else WRECK, false
		local away = eye.Position - spot
		watch.angle = math.atan2(away.X, away.Z)
		distance = math.clamp(away.Magnitude, 4, Config.spectate)
	elseif wanted == "menu" and current ~= "menu" then
		viewFor = math.huge
	end
	current = wanted
	return current
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	dt = math.min(dt, 0.1)
	clock += dt
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local pilot = ctx.Pilot
	local cf, state = pilot.cframe(), pilot.state
	if current == "fly" and cf and state then
		fly(dt, cf, state)
	elseif current == "watch" then
		circle(dt)
	elseif current == "menu" then
		drift(dt)
	end -- "fly" with no plane yet: hold still, it launches in a moment
	kick = math.max(0, kick - KICK_FADE * dt * math.max(0.25, kick))
	local shown = eye
	if kick > 0.002 then
		local a = rad(KICK_ANGLE) * kick * kick
		local n = clock * 17
		shown = eye * CFrame.Angles(a * math.noise(n, 1.5), a * math.noise(n, 7.5), a * 1.5 * math.noise(n, 13.5))
	end
	camera.CFrame = shown
	punch.age += dt
	local t = math.min(punch.age / punch.seconds, 1)
	local tight = if t < 0.2 then t / 0.2 else ((1 - t) / 0.8) ^ 2 -- in over three frames, then out
	camera.FieldOfView = fov - punch.degrees * tight - (if current == "fly" then (Config.fov - Config.brakeFov) * braced else 0)
	chase(dt)
end

function CameraRig.init(context: { [string]: any })
	ctx = context
end

function CameraRig.start(_: any)
	RunService:BindToRenderStep("CameraRig", Enum.RenderPriority.Camera.Value, step)
end

return CameraRig
