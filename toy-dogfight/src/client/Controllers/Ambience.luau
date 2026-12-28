--!strict
-- The house breathing: kettle steam, ceiling fan, front door, rain on the glass, dust in the sun, tea steam, train smoke, clock.
-- Room events follow the match clock alone (RoomRules.events, by MatchState.Timetable), so every player sees the same thing, late joiners too.
--
--   Ambience.event(kind): (string, number)    "off" | "cue" | "on" and 0..1 strength, for "steam" | "fan" | "door"
--   Ambience.train(engine: Model?)            whoever draws the train hands over the engine (attachment "Smoke"); nil when it leaves
-- House names used: FanBlades, FrontDoor, KettleSpout, KettleLid, RainOutside, and Pendulum / CupSteam if the builder has them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Fx = require(Shared.Config.Effects)
local Layout = require(Shared.Layout)
local Match = require(Shared.Config.Match)
local RoomRules = require(Shared.RoomRules)

local A = Fx.Ambience
local v3 = Vector3.new
local TAU = math.pi * 2
local BULK = Enum.BulkMoveMode.FireCFrameChanged

-- Turns every part of a model about its pivot point, in world axes (the pivot part itself may lie on its side).
type Mover = { parts: { BasePart }, offsets: { CFrame }, targets: { CFrame }, pivot: Vector3, centre: Vector3 }
type Source = { emitter: ParticleEmitter, rate: number, at: Vector3, quiet: boolean, sun: boolean }
type Event = { kind: string, room: string, at: Vector3, state: string, power: number }

local Ambience = {}

local ctx: any = nil
local state: Instance? = nil
local eye = Vector3.zero
local clock = 0
local timetable: number? = nil -- which of the three this match uses
local rng = Random.new()
local folder: Folder? = nil

local events: { [string]: Event } = {}
for _, e in Layout.Events do
	events[e.kind] = { kind = e.kind, room = e.room, at = e.position, state = "off", power = 0 }
end

local sources: { Source } = {} -- always on while you are near
local driven: { [string]: { Source } } = {} -- switched by an event: "steam", "fan", "door"
local wisp: Source? = nil
local rainOutside: ParticleEmitter? = nil

local fan: Mover? = nil
local door: Mover? = nil
local lid: any = nil -- Mover?
local pendulum: Mover? = nil
local fanAngle, fanSpeed = 0, 0
local doorAngle, doorSide, doorShown = 0, 1, 0
local lidUp = false
local leafOwed = 0
local smoke: Source? = nil

local function pick(tier: any): any
	return tier[if ctx and ctx.Quality then ctx.Quality.level() else "Medium"]
end

-- Clock --------------------------------------------------------------------------------------------------------

local function playTime(): number
	local phase, ends = nil :: any, nil :: any
	if state then
		phase, ends = state:GetAttribute("Phase"), state:GetAttribute("EndsAt")
	end
	if type(phase) ~= "string" or type(ends) ~= "number" then
		return -1
	end
	return RoomRules.clock(phase, ends, workspace:GetServerTimeNow())
end

function Ambience.event(kind: string): (string, number)
	local e = events[kind]
	if e then
		return e.state, e.power
	end
	return "off", 0
end

-- Making things ---------------------------------------------------------------------------------------------------

local function box(name: string, center: Vector3, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(center)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = folder
	return p
end

type Look = {
	texture: string,
	color: Color3,
	size: { number },
	clear: number, -- at its most visible
	life: { number },
	speed: { number },
	spread: number,
	accel: Vector3?,
	glow: number?,
	squash: number?,
	streak: boolean?, -- stretched along its flight
	face: Enum.NormalId?,
}

local function emitter(parent: Instance, look: Look): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Air"
	e.Enabled = false
	e.Texture = Fx.Textures[look.texture]
	e.Color = ColorSequence.new(look.color)
	e.Size = NumberSequence.new(look.size[1], look.size[2])
	-- fades in and out: nothing pops into being
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, look.clear),
		NumberSequenceKeypoint.new(0.6, look.clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(look.life[1], look.life[2])
	e.Speed = NumberRange.new(look.speed[1], look.speed[2])
	e.SpreadAngle = Vector2.new(look.spread, look.spread)
	e.Acceleration = look.accel or Vector3.zero
	e.LightEmission = look.glow or 0
	e.LightInfluence = 1 - (look.glow or 0)
	e.EmissionDirection = look.face or Enum.NormalId.Top
	if look.streak then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
	else
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-25, 25)
	end
	if look.squash then
		e.Squash = NumberSequence.new(look.squash)
	end
	e.Parent = parent
	return e
end

local function source(parent: Instance, at: Vector3, rate: number, look: Look): Source
	return { emitter = emitter(parent, look), rate = rate, at = at, quiet = true, sun = false }
end

-- A source is on when it should be and somebody is near enough to see it.
local function run(s: Source, on: boolean, strength: number)
	local show = on and strength > 0.02 and (s.at - eye).Magnitude < pick(A.range)
	if show then
		s.emitter.Rate = s.rate * strength * pick(A.scale)
	end
	if s.quiet == show then
		s.quiet = not show
		s.emitter.Enabled = show
	end
end

local function mover(d: Instance): Mover?
	local parts: { BasePart } = {}
	local pivot: Vector3
	if d:IsA("Model") then
		pivot = d:GetPivot().Position
	elseif d:IsA("BasePart") then
		pivot = d.CFrame.Position
		table.insert(parts, d)
	else
		return nil
	end
	for _, p in d:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
		end
	end
	if #parts == 0 then
		return nil
	end
	local offsets: { CFrame }, targets: { CFrame } = {}, {}
	local sum = Vector3.zero
	for _, p in parts do
		table.insert(offsets, p.CFrame - pivot)
		table.insert(targets, p.CFrame)
		sum += p.CFrame.Position
	end
	return { parts = parts, offsets = offsets, targets = targets, pivot = pivot, centre = sum / #parts }
end

local function turn(m: Mover, by: CFrame)
	local base = CFrame.new(m.pivot) * by
	for i, offset in m.offsets do
		m.targets[i] = base * offset
	end
	workspace:BulkMoveTo(m.parts, m.targets, BULK)
end

local function seen(m: Mover): boolean
	return (m.centre - eye).Magnitude < pick(A.range)
end

-- Events ---------------------------------------------------------------------------------------------------------------

local WHITE = Fx.Colors.white
local AIR = Fx.Colors.air

local function buildSteam()
	local e = events.steam
	if not e then
		return
	end
	local rule = RoomRules.events(timetable).steam
	local rise = rule.height - 52
	local at = v3(e.at.X, 54, e.at.Z)
	local mouth = box("SteamColumn", at, v3(rule.radius, 1, rule.radius))
	local life = rise / rule.lift
	driven.steam = {
		source(mouth, at, A.steam.on, {
			texture = "puff",
			color = WHITE,
			size = { 6, 15 },
			clear = A.steam.clear,
			life = { life * 0.8, life * 1.1 },
			speed = { rule.lift * 0.85, rule.lift * 1.05 },
			spread = 7,
		}),
		-- thin rising lines read as "this lifts you"
		source(mouth, at, A.steam.streaks, {
			texture = "spark",
			color = AIR,
			size = { 1, 0.4 },
			clear = 0.35,
			life = { life * 0.7, life },
			speed = { rule.lift * 1.2, rule.lift * 1.5 },
			spread = 1,
			glow = 0.5,
			squash = 3,
			streak = true,
		}),
	}
end

local function buildFan()
	local e = events.fan
	if not e then
		return
	end
	local rule = RoomRules.events(timetable).fan
	local at = v3(e.at.X, 94, e.at.Z)
	local ring = box("FanAir", at, v3(rule.radius * 1.3, 1, rule.radius * 1.3))
	driven.fan = {
		source(ring, at, A.fan.dust, {
			texture = "spark",
			color = AIR,
			size = { 0.9, 0.3 },
			clear = 0.4,
			life = { 1.6, 2.6 },
			speed = { 16, 26 },
			spread = 14,
			glow = 0.4,
			squash = 3,
			streak = true,
			face = Enum.NormalId.Bottom,
		}),
	}
end

local function buildDoor()
	local where: Vector3? = nil
	for _, e in Layout.Events do
		if e.kind == "door" then
			where = e.position
		end
	end
	if not where then
		return
	end
	local rule = RoomRules.events(timetable).door
	local at = where + v3(0, 0, 4)
	local mouth = box("DoorDraft", at, v3(60, 60, 1))
	driven.door = {
		source(mouth, at, A.door.streaks, {
			texture = "spark",
			color = AIR,
			size = { 1.2, 0.4 },
			clear = 0.4,
			life = { 2, 3 },
			speed = { rule.gust * 1.6, rule.gust * 2.4 },
			spread = 4,
			glow = 0.4,
			squash = 4,
			streak = true,
			face = Enum.NormalId.Back,
		}), -- Back is +Z: down the hall
	}
end

local function buildCalm()
	for _, pane in A.panes do
		local p = box("RainPane", pane.center, pane.size)
		table.insert(
			sources,
			source(p, pane.center, A.paneRate * pane.size.X * pane.size.Y, {
				texture = "puff",
				color = Color3.fromRGB(226, 238, 248),
				size = { 0.7, 0.4 },
				clear = 0.35,
				life = { 1.4, 2.6 },
				speed = { 1, 5 },
				spread = 2,
				accel = v3(0, -9, 0),
				squash = 1.5,
				streak = true,
				face = Enum.NormalId.Bottom,
			})
		)
	end
	for _, zone in A.dust do
		local p = box("SunDust", zone.center, zone.size)
		local dust = source(p, zone.center, A.dustRate, {
			texture = "spark",
			color = Fx.Colors.cream,
			size = { 0.35, 0.3 },
			clear = 0.45,
			life = { 5, 8 },
			speed = { 0.3, 1.2 },
			spread = 180,
			glow = 0.7,
		})
		dust.sun = true -- gone in a blackout
		table.insert(sources, dust)
	end
end

local TEA: Look = {
	texture = "puff",
	color = WHITE,
	size = { 0.6, 2.2 },
	clear = 0.75,
	life = { 1.4, 2.4 },
	speed = { 2, 4 },
	spread = 12,
	accel = v3(0.4, 0.6, 0),
}
local cupsNamed = false

local function addHouse(d: Instance)
	local name = d.Name
	if name == "KettleSpout" and d:IsA("BasePart") then
		wisp = source(d, d.CFrame.Position, 1, {
			texture = "puff",
			color = WHITE,
			size = { 0.7, 3 },
			clear = 0.7,
			life = { 0.7, 1.4 },
			speed = { 5, 10 },
			spread = 10,
			accel = v3(0, 6, 0),
		})
	elseif name == "RainOutside" then
		rainOutside = d:FindFirstChildWhichIsA("ParticleEmitter")
	elseif name == "CupSteam" and d:IsA("BasePart") then
		cupsNamed = true
		table.insert(sources, source(d, d.CFrame.Position, A.cupRate, TEA))
	elseif name == "FanBlades" and d:IsA("Model") then
		fan = mover(d) or fan
	elseif name == "KettleLid" then
		lid = mover(d) or lid
	elseif name == "Pendulum" then
		pendulum = mover(d) or pendulum
	elseif name == "FrontDoor" then
		door = mover(d) or door
		if door then
			-- opens into the hall (+Z), whichever side the hinge is on
			local arm = door.centre - door.pivot
			local swung = CFrame.Angles(0, 0.5, 0):VectorToWorldSpace(arm)
			doorSide = if swung.Z > arm.Z then 1 else -1
			-- The server keeps its door shut, so ours must block exactly there too: a ghost stays in the doorway
			-- and the swinging door touches nothing.
			for _, p in door.parts do
				if p.CanQuery then
					local ghost = Instance.new("Part")
					ghost.Name = "DoorGhost"
					ghost.Size = p.Size
					ghost.CFrame = p.CFrame
					ghost.Transparency = 1
					ghost.Anchored = true
					ghost.CanCollide = false
					ghost.CanTouch = false
					ghost.CastShadow = false
					ghost.Parent = d.Parent
					p.CanQuery = false
				end
			end
		end
	end
end

function Ambience.train(engine: Model?)
	if smoke then
		smoke.emitter:Destroy()
		smoke = nil
	end
	local top = engine and engine:FindFirstChild("Smoke", true)
	if top then
		smoke = source(top, eye, A.trainRate, {
			texture = "puff",
			color = WHITE,
			size = { 1, 4 },
			clear = 0.5,
			life = { 0.8, 1.6 },
			speed = { 6, 10 },
			spread = 12,
			accel = v3(0, 3, 0),
		})
	end
end

-- Every frame --------------------------------------------------------------------------------------------------------------

local function stepSteam(dt: number)
	local e = events.steam
	if not e then
		return
	end
	if wisp then
		-- a thread of steam all day; it thickens and the lid dances before the kettle blows
		wisp.rate = if e.state == "on" then A.steam.on * 0.6 elseif e.state == "cue" then A.steam.cue else A.steam.idle
		run(wisp, true, 1)
	end
	local top = lid :: Mover?
	if not top then
		return
	end
	if e.state ~= "off" and seen(top) then
		local k = if e.state == "on" then 0.5 else 1
		local lift = math.abs(math.sin(clock * A.steam.lid)) * 0.8 * k
		turn(top, CFrame.new(0, lift, 0) * CFrame.Angles(math.sin(clock * 23) * 0.09 * k, 0, math.cos(clock * 19) * 0.09 * k))
		lidUp = true
	elseif lidUp then
		lidUp = false
		turn(top, CFrame.identity)
	end
end

local function stepFan(dt: number)
	local e = events.fan
	local blades = fan :: Mover?
	if not e or not blades then
		return
	end
	local want = if e.state == "on" then A.fan.speed elseif e.state == "cue" then A.fan.cueSpeed else 0
	fanSpeed += (want - fanSpeed) * math.min(1, dt * A.fan.slow)
	if want == 0 and fanSpeed < 0.05 then
		fanSpeed = 0
		return
	end
	fanAngle = (fanAngle + fanSpeed * dt) % TAU
	if seen(blades) then
		turn(blades, CFrame.Angles(0, fanAngle, 0))
	end
end

local function stepDoor(dt: number)
	local e = events.door
	if not e then
		return
	end
	if door then
		local want = 0
		if e.state == "on" then
			want = A.door.open + math.sin(clock * 5) * 3 -- held open by the wind
		elseif e.state == "cue" then
			want = math.abs(math.sin(clock * 17)) * A.door.rattle * 2
		end
		local speed = if e.state == "cue" then 30 else A.door.response
		doorAngle += (want - doorAngle) * math.min(1, dt * speed)
		if want == 0 and doorAngle < 0.05 then
			doorAngle = 0
		end
		if math.abs(doorAngle - doorShown) > 0.02 or (doorAngle == 0 and doorShown ~= 0) then
			doorShown = doorAngle
			turn(door, CFrame.Angles(0, math.rad(doorAngle) * doorSide, 0))
		end
	end
	-- a few leaves slip in under the door as a warning, then the wind brings the rest
	local effects = ctx and ctx.Effects
	if effects and e.state ~= "off" and (v3(0, 40, -100) - eye).Magnitude < pick(A.range) then
		leafOwed += dt * A.door.leaves * pick(A.scale) * (if e.state == "on" then 1 else 0.3)
		while leafOwed >= 1 do
			leafOwed -= 1
			local gust = RoomRules.events(timetable).door.gust
			local on = e.state == "on"
			effects.chips("leaves", v3(0, if on then 34 else 3, -144), { A.leafColors[rng:NextInteger(1, #A.leafColors)] }, 1, {
				area = if on then v3(56, 56, 2) else v3(36, 2, 2),
				velocity = v3(0, if on then 6 else 2, gust * (if on then 3.2 else 1)),
				speed = 0.4,
				life = if on then 3.4 else 1.6,
			})
		end
	end
end

local shownRain = -1

local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	local t = playTime()
	local table_ = state and state:GetAttribute("Timetable")
	timetable = if type(table_) == "number" then table_ else nil
	for kind, e in events do
		local on, power, warning, left = RoomRules.event(kind, t, timetable)
		-- no false alarm for something that would start after the match
		warning = warning and t + left < Match.Phases.playing + Match.Phases.finale
		e.state = if on then "on" elseif warning then "cue" else "off"
		e.power = power
		local list = driven[kind]
		if list then
			for _, s in list do
				run(s, on, power)
			end
		end
	end
	stepSteam(dt)
	stepFan(dt)
	stepDoor(dt)
	local effects = ctx and ctx.Effects
	local sunlight = 1 - (if effects and effects.dark then effects.dark() else 0)
	for _, s in sources do
		run(s, true, if s.sun then sunlight else 1)
	end
	if smoke then
		local mount = smoke.emitter.Parent
		if mount and mount:IsA("Attachment") then
			smoke.at = mount.WorldPosition
			run(smoke, true, 1)
		end
	end
	if pendulum and seen(pendulum) then
		turn(pendulum, CFrame.Angles(math.rad(A.pendulum.degrees) * math.sin(clock * TAU / A.pendulum.seconds), 0, 0))
	end
	if rainOutside then
		local rate = pick(A.rainOutside)
		if rate ~= shownRain then
			shownRain = rate
			rainOutside.Rate = rate
		end
	end
end

function Ambience.init(c: any)
	ctx = c
end

function Ambience.start(c: any)
	ctx = c
	state = ReplicatedStorage:WaitForChild("MatchState")
	local f = Instance.new("Folder")
	f.Name = "Ambience"
	f.Parent = workspace
	folder = f
	buildSteam()
	buildFan()
	buildDoor()
	buildCalm()
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait() -- models must arrive whole
		end
		local house = workspace:WaitForChild("House")
		house.DescendantAdded:Connect(function(d)
			task.defer(addHouse, d)
		end)
		for _, d in house:GetDescendants() do
			addHouse(d)
		end
		if not cupsNamed then
			for _, at in A.cups do
				table.insert(sources, source(box("CupSteam", at, v3(1.6, 0.2, 1.6)), at, A.cupRate, TEA))
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return Ambience
