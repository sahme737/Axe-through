--!strict
-- The house breathing: the kettle on the boil now and then, the ceiling fan, rain on the glass, tea steam,
-- train smoke, the clock. All of it is decoration: nothing here pushes, hurts or warns.
--
-- In the bathroom also: mist where water falls, bubbles, the whirl, rings that widen on the water, dust in the sun, and spray behind planes that fly low over the water.
--
--   Ambience.train(engine: Model?)            whoever draws the train hands over the engine (attachment "Smoke"); nil when it leaves
-- Names used in the bathroom: SplashSpot, WhirlSpot, FallSpot, BubbleSpot, SunSpot (attribute Wide), and Water and Tub of its Layout.
-- House names used: FanBlades, KettleSpout, KettleLid, RainOutside, and Pendulum / CupSteam if the builder has them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Fx = require(Shared.Config.Effects)

local Layout = require(Shared.Layout)
local Shiver = require(script.Parent.Parent.Shiver)
local Stage = require(script.Parent.Parent.Stage)

local A = Fx.Ambience
local v3 = Vector3.new
local TAU = math.pi * 2
local BULK = Enum.BulkMoveMode.FireCFrameChanged

-- Turns every part of a model about its pivot point, in world axes (the pivot part itself may lie on its side).
type Mover = { parts: { BasePart }, offsets: { CFrame }, targets: { CFrame }, pivot: Vector3, centre: Vector3 }
type Source = { emitter: ParticleEmitter, rate: number, at: Vector3, quiet: boolean }

local Ambience = {}

local ctx: any = nil
local eye = Vector3.zero
local clock = 0
local folder: Folder? = nil

local sources: { Source } = {} -- always on while you are near
local wisp: Source? = nil
local rainOutside: ParticleEmitter? = nil

local fan: Mover? = nil
local lid: any = nil -- Mover?
local pendulum: Mover? = nil
local fanAngle = 0
local lidUp = false
local smoke: Source? = nil

local function pick(tier: any): any
	return tier[if ctx and ctx.Quality then ctx.Quality.level() else "Medium"]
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
	return { emitter = emitter(parent, look), rate = rate, at = at, quiet = true }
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

local WHITE = Fx.Colors.white

local function buildCalm() -- the house's window panes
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

local function hue(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
-- What each mark of the flooded bathroom does: the size of the patch it comes from, and how it looks
local MARKS: { [string]: { rate: number, size: Vector3, at: Vector3, look: Look } } = {
	SplashSpot = {
		rate = A.water.mist,
		size = v3(11, 0.4, 7),
		at = Vector3.zero,
		look = {
			texture = "puff",
			color = hue(232, 246, 246),
			size = { 2.4, 7 },
			clear = 0.78,
			life = { 1.1, 2.2 },
			speed = { 3, 7 },
			spread = 32,
			accel = v3(0, -1.5, 0),
		},
	},
	FallSpot = { -- drops under the shower's rose
		rate = A.water.fall,
		size = v3(34, 0.4, 34),
		at = Vector3.zero,
		look = {
			texture = "puff",
			color = hue(226, 246, 248),
			size = { 0.8, 0.5 },
			clear = 0.45,
			life = { 1.3, 1.6 },
			speed = { 30, 38 },
			spread = 2,
			accel = v3(0, -40, 0),
			squash = 2,
			streak = true,
			face = Enum.NormalId.Bottom,
		},
	},
	BubbleSpot = {
		rate = A.water.bubbles,
		size = v3(16, 0.4, 16),
		at = Vector3.zero,
		look = {
			texture = "puff",
			color = hue(214, 244, 250),
			size = { 0.7, 1.5 },
			clear = 0.4,
			life = { 4, 7 },
			speed = { 3, 5 },
			spread = 14,
			accel = v3(0.4, 0.3, 0),
			glow = 0.3,
		},
	},
	SunSpot = {
		rate = A.water.dust,
		size = v3(1, 40, 44), -- as wide as the mark says
		at = v3(0, -22, -28),
		look = {
			texture = "spark",
			color = hue(255, 222, 164),
			size = { 0.28, 0.2 },
			clear = 0.35,
			life = { 6, 11 },
			speed = { 0.4, 1.4 },
			spread = 180,
			accel = v3(-0.1, -0.12, 0),
			glow = 0.7,
		},
	},
}
local whirls: { { mount: Part, at: Vector3 } } = {}

-- The foam of the whirl turns, rings on the water widen and fade. Never on Low: there they lie still, as they were built
type Ring = { part: BasePart, size: Vector3, grows: Vector3, clear: number, at: number, moving: boolean }
local rings: { Ring } = {}
local foam: { [BasePart]: CFrame } = {}
local foamAt = 0
local ringWait = 0

local function rest(ring: Ring)
	ring.moving = false
	ring.part.Size, ring.part.Transparency = ring.size, ring.clear
end

local function addRing(part: BasePart)
	local s, p = part.Size, part.CFrame.Position
	local thin = math.min(s.X, s.Y, s.Z)
	local grows = v3(if s.X > thin then 1 else 0, if s.Y > thin then 1 else 0, if s.Z > thin then 1 else 0) -- all but its thickness
	if thin * 3 > s.X + s.Y + s.Z - thin - math.max(s.X, s.Y, s.Z) then
		return -- a piece of a ring that is still made of pieces
	end
	table.insert(rings, { part = part, size = s, grows = grows, clear = part.Transparency, at = (p.X * 0.37 + p.Z * 0.23 + s.X * 0.05) % 1, moving = false })
end

local function stepRings(dt: number)
	local R = A.rings
	local most: number = pick(R.most)
	ringWait -= dt
	if ringWait <= 0 then
		ringWait = R.look
		for i = #rings, 1, -1 do
			if not rings[i].part:IsDescendantOf(workspace) then
				table.remove(rings, i)
			end
		end
		table.sort(rings, function(a: Ring, b: Ring): boolean
			return (a.part.CFrame.Position - eye).Magnitude < (b.part.CFrame.Position - eye).Magnitude
		end)
		for i, ring in rings do
			local on = i <= most and (ring.part.CFrame.Position - eye).Magnitude < pick(A.range)
			if ring.moving and not on then
				rest(ring)
			end
			ring.moving = on
		end
	end
	for _, ring in rings do
		if ring.moving then
			local k = (ring.at + clock / R.seconds) % 1
			ring.part.Size = ring.size * (Vector3.one - ring.grows * (R.grow * (1 - k)))
			ring.part.Transparency = 1 - (1 - ring.clear) * math.min(k / 0.2, 1) * math.min((1 - k) / 0.5, 1)
		end
	end
	local w = whirls[1]
	if w and most > 0 and next(foam) and (w.at - eye).Magnitude < pick(A.range) then
		foamAt = (foamAt + dt * R.spin * TAU) % TAU
		local parts: { BasePart }, to: { CFrame } = {}, {}
		local round = CFrame.new(w.at) * CFrame.Angles(0, -foamAt, 0) * CFrame.new(-w.at)
		for part, cf in foam do
			if part.Parent then
				table.insert(parts, part)
				table.insert(to, round * cf)
			else
				foam[part] = nil
			end
		end
		workspace:BulkMoveTo(parts, to, BULK)
	end
end

local function addMark(d: BasePart)
	local at = d.CFrame.Position
	if d.Name == "WhirlSpot" then -- one flake of foam after another, dragged round by a small moving part
		local mount = box("Whirl", at, v3(0.6, 0.2, 0.6))
		table.insert(whirls, { mount = mount, at = at })
		table.insert(
			sources,
			source(mount, at, A.water.whirl, {
				texture = "puff",
				color = WHITE,
				size = { 1.3, 0.4 },
				clear = 0.5,
				life = { 1, 1.6 },
				speed = { 0, 0.3 },
				spread = 20,
			})
		)
		return
	end
	local mark = MARKS[d.Name]
	local wide = d:GetAttribute("Wide")
	local size = if type(wide) == "number" then v3(wide, mark.size.Y, mark.size.Z) else mark.size
	table.insert(sources, source(box(d.Name, at + mark.at, size), at + mark.at, mark.rate, mark.look))
end

-- Spray behind low planes: as many emitters as planes may have one, moved to whoever is nearest to you
local wakes: { { mount: Part, emitter: ParticleEmitter, slot: number } } = {}
local choice = 0

local function surface(p: Vector3): number? -- how high the water stands here
	local flood: number?, tub: any = (Layout :: any).Water, (Layout :: any).Tub
	if not flood then
		return nil
	end
	if tub then
		local along = math.max(math.abs(p.X - tub.x) - tub.straight, 0)
		if along * along + (p.Z - tub.z) ^ 2 < tub.radius ^ 2 and p.Y > tub.water then
			return tub.water
		elseif along * along + (p.Z - tub.z) ^ 2 < (tub.radius + tub.wall + 2) ^ 2 then
			return if p.Y < tub.under then flood else nil -- the wall of the bath, or the tunnel beneath
		end
	end
	for _, room in Layout.Rooms do
		if p.X > room.min.X and p.X < room.max.X and p.Z > room.min.Z and p.Z < room.max.Z then
			return if room.min.Y < flood then flood else nil -- the dressing room is dry
		end
	end
	return nil
end

local function stepWakes(dt: number)
	local W = A.wake
	local planes = ctx.RemotePlanes
	local most = if planes and (Layout :: any).Water then pick(W.most) else 0
	choice -= dt
	if choice <= 0 then
		choice = W.look
		local low: { { slot: number, far: number } } = {}
		for slot = 1, if most > 0 then 12 else 0 do
			local cf, speed = planes.pose(slot)
			if cf and speed > W.slow then
				local water = surface(cf.Position)
				local far = (cf.Position - eye).Magnitude
				if water and cf.Position.Y - water < W.high and cf.Position.Y > water and far < pick(A.range) then
					table.insert(low, { slot = slot, far = far })
				end
			end
		end
		table.sort(low, function(a: { slot: number, far: number }, b: { slot: number, far: number })
			return a.far < b.far
		end)
		for i = 1, math.max(#wakes, math.min(#low, most)) do
			local w = wakes[i]
			if not w then
				local mount = box("Wake", Vector3.zero, v3(5, 0.2, 2))
				w = {
					mount = mount,
					slot = 0,
					emitter = emitter(mount, {
						texture = "puff",
						color = hue(236, 250, 250),
						size = { 0.9, 3.4 },
						clear = 0.5,
						life = { 0.45, 0.9 },
						speed = { 7, 15 },
						spread = 24,
						accel = v3(0, -20, 0),
					}),
				}
				wakes[i] = w
			end
			w.slot = if i <= most and low[i] then low[i].slot else 0
		end
	end
	for _, w in wakes do
		local on = false
		if w.slot > 0 then
			local cf, speed = planes.pose(w.slot)
			local water = if cf then surface(cf.Position) else nil
			if cf and water and cf.Position.Y - water < W.high then
				on = true
				local flat = v3(cf.LookVector.X, 0, cf.LookVector.Z)
				local at = v3(cf.Position.X, water + 0.3, cf.Position.Z) - flat * 3
				w.mount.CFrame = CFrame.lookAt(at, at + (if flat.Magnitude > 0.05 then flat else Vector3.zAxis))
				local close = 1 - math.clamp((cf.Position.Y - water) / W.high, 0, 1)
				w.emitter.Rate = W.rate * (0.25 + 0.75 * close) * math.min(speed / 40, 1.5) * pick(A.scale)
			end
		end
		if w.emitter.Enabled ~= on then
			w.emitter.Enabled = on
		end
	end
end

local function addHouse(d: Instance)
	Shiver.add(d)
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
	elseif (MARKS[name] or name == "WhirlSpot") and d:IsA("BasePart") then
		addMark(d)
	elseif name == "Swirl" and d:IsA("BasePart") then
		foam[d] = d.CFrame
	elseif name == "Ripple" and d:IsA("BasePart") then
		addRing(d)
	elseif name == "FanBlades" and d:IsA("Model") then
		fan = mover(d) or fan
	elseif name == "KettleLid" then
		lid = mover(d) or lid
	elseif name == "Pendulum" then
		pendulum = mover(d) or pendulum
	end
end

local shownRain = -1

local function forget() -- another map: nothing of this one is left
	for _, s in sources do
		s.emitter:Destroy()
	end
	table.clear(sources)
	table.clear(whirls)
	table.clear(rings)
	table.clear(foam)
	table.clear(wakes)
	wisp, rainOutside, fan, lid, pendulum = nil, nil, nil, nil, nil
	cupsNamed, lidUp, shownRain = false, false, -1
	if folder then
		folder:ClearAllChildren()
	end
	Shiver.clear()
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

-- A thread of steam all day; every so often it comes to the boil and the lid dances
local function stepSteam()
	local boiling = clock % A.steam.every > A.steam.every - A.steam.lasts
	if wisp then
		wisp.rate = if boiling then A.steam.boil else A.steam.idle
		run(wisp, true, 1)
	end
	local top = lid :: Mover?
	if not top then
		return
	end
	if boiling and seen(top) then
		local lift = math.abs(math.sin(clock * A.steam.lid)) * 0.8
		turn(top, CFrame.new(0, lift, 0) * CFrame.Angles(math.sin(clock * 23) * 0.09, 0, math.cos(clock * 19) * 0.09))
		lidUp = true
	elseif lidUp then
		lidUp = false
		turn(top, CFrame.identity)
	end
end

local function stepFan(dt: number)
	local blades = fan :: Mover?
	if blades then
		fanAngle = (fanAngle + A.fan.speed * dt) % TAU
		if seen(blades) then
			turn(blades, CFrame.Angles(0, fanAngle, 0))
		end
	end
end

local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	stepSteam()
	stepFan(dt)
	local planes = ctx.RemotePlanes
	local slot = ctx.Pilot and ctx.Pilot.slot
	local mine: CFrame?, speed = nil :: CFrame?, 0
	if planes and slot and pick(A.shiver) then
		mine, speed = planes.pose(slot)
	end
	Shiver.step(dt, if mine then mine.Position else nil, speed)
	for _, w in whirls do
		local a = clock * 2.6
		local out = 7.5 + 3.5 * math.sin(clock * 0.7)
		w.mount.CFrame = CFrame.new(w.at + v3(math.cos(a) * out, 0, math.sin(a) * out))
	end
	stepRings(dt)
	stepWakes(dt)
	for _, s in sources do
		run(s, true, 1)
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
	local f = Instance.new("Folder")
	f.Name = "Ambience"
	f.Parent = workspace
	folder = f
	Stage.follow(addHouse, forget)
	Stage.onHouse(function()
		if Layout.map ~= "House" then
			return
		end
		buildCalm()
		if not cupsNamed then
			for _, at in A.cups do
				table.insert(sources, source(box("CupSteam", at, v3(1.6, 0.2, 1.6)), at, A.cupRate, TEA))
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return Ambience
