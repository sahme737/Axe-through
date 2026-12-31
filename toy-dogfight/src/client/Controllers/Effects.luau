--!strict
-- How it feels: hits, bursts, trails, captures. Numbers and colours: Shared/Config/Effects.
--
-- SHOTS CALLS (everything else runs by itself from `Game` events, slot attributes and RemotePlanes.model/pose):
--   Effects.muzzle(slot, weapon, origin?, dir?)               the moment a shot is drawn; for your own, on the trigger pull
--   Effects.impact(weapon, position, normal?, team, hit?)     when a projectile ends. normal = it touched the house: leaves a
--                                                             splat. hit = truthy when it ended on a plane (no splat; `Hit` does the rest).
--                                                             Rockets, marbles and fireworks blast from here too: do not also call blast
--   Effects.dress(part, weapon, team, on)                     sparks, smoke or streak on a flying projectile; call with on = false when it ends
--   Effects.hit(slot, position?, weapon?)                     your own confirmed hit, when the tracer lands: white pop, paint, the plane
--                                                             flashes. Also takes the `Hit` event's table. The event itself draws only other
--                                                             people's hits, so without this call your hits show nothing
-- ANYONE MAY CALL (all are pooled and capped; none errors when full, it just does less):
--   Effects.emit(kind, position, dir?, color, count, important?)          kind: "spray" | "spark" | "puff" | "glitter"
--   Effects.chips(style, position, colors, count, options?)               style: a key of Config.Effects.Chips
--   Effects.splat(position, normal, color, size?)
--   Effects.pop(position, radius, color, seconds, important?)             a soft ball that swells and fades
--   Effects.blast(weapon, position, team)
--   Effects.burst(slot, position, velocity, by?)                          plane falls into its kit pieces; hide the real model first
--   Effects.kick(amount)                                                  0..1 camera kick with reduced shake already applied: calls CameraRig.kick
-- THINGS CALLS (docs/MISSIONS.md 4). `n` and `target` as in TargetRules. `cf` = its middle, turned as it stood (Things.pose).
--   Effects.thingDown(n, target, cf, by?, how?)           hide the model in the same frame: its pieces play the joke from here on
--   Effects.thingHit(n, position, damage, own?)               any hit on a thing; missiles too. own = yours, counted by the server: it flashes
--   Effects.baseStage(team, stage)                       1, 2, 3: call it as ToyModel.stage changes. The model stays yours
-- BY THEMSELVES, from events and MatchState: the glow round battery bundles and their bits (Things draws the batteries), POWER UP, pillows
-- puffing up, and the knock-out on `BaseDown` (five seconds, from the fort's own pieces).
--   Effects.powerUp(slot, power) may be called too; the event and the call count once.
-- TEAM JOBS, also by themselves from `Job` events and MatchState.Job: the glow round a carrier and round what hangs in the air, every state,
-- toast in flight and landing and how each job ends (client/Payoffs).
--   Effects.jobEnd(kind, winner, from?, to?) may be called too, in the frame of the event: it then knows the places best. Counted once.
-- A fort that takes a blow is Things' own model: its welds move for up to two seconds and are put back. Do not `place` it meanwhile.
-- Camera kicks for being hit, your own shoot-down, a boost start, bumps and blasts are all sent from here: do not kick again.
-- Every hit of yours that the server counts gives one white flash and one plastic chip (Effects.hit, or thingHit with own): nothing else does.
-- The air brake (RemotePlanes.braking), a shaken missile and "overshot" (Threat) are drawn from here by themselves.
-- Events that carry `late = true` (told to someone who has just joined) leave no burst.
-- NOT HERE: drawing planes, projectiles, pickups and the train. Hiding a plane on `Down` is RemotePlanes' job.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Batteries = require(Shared.Config.Missions).Batteries
local Fx = require(Shared.Config.Effects)
local Flying = require(Shared.Config.Flight)
local Kits = require(Shared.Config.Kits)
local Layout = require(Shared.Layout)
local MeshKit = require(Shared.MeshKit)
local Net = require(Shared.Net)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local TrainModel = require(Shared.TrainModel)
local TrainPath = require(Shared.TrainPath)
local OpRules = require(Shared.OpRules)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

local Payoffs = require(script.Parent.Parent.Payoffs)
local Reactions = require(script.Parent.Parent.Reactions)
local Stage = require(script.Parent.Parent.Stage)

type Colors = { Color3 }
type ChipState = {
	part: Part,
	def: Fx.Chip,
	pos: Vector3,
	vel: Vector3,
	turn: CFrame,
	axis: Vector3,
	phase: number,
	age: number,
	life: number,
	home: number?, -- slot it flies to
	floor: { y: number, x: number, z: number, reach: number }?,
	faded: number,
}
export type ChipOptions = {
	velocity: Vector3?, -- added to every chip
	dir: Vector3?, -- main direction; nil = all round
	spread: number?, -- 0 straight .. 1 half a ball around dir
	speed: number?, -- multiplier
	area: Vector3?, -- start anywhere in this box
	home: number?,
	life: number?,
	important: boolean?,
	floor: { y: number, x: number, z: number, reach: number }?, -- a table top: lands there inside `reach`, else on the ground
}
type Rig = { mount: Attachment, emitter: ParticleEmitter, free: number }
type Pop = { part: Part, age: number, life: number, radius: number, clear: number, hold: number }
type Splat = { part: Part, dies: number, faded: boolean }
type Glow = { mount: Attachment, light: PointLight, age: number, life: number, power: number }
type Piece = {
	model: Model,
	root: BasePart,
	offset: CFrame,
	pos: Vector3,
	vel: Vector3,
	turn: CFrame,
	axis: Vector3,
	spin: number,
	rest: boolean,
	ends: number,
	live: boolean,
	wing: boolean, -- the one that twirls down
	seed: boolean, -- and is still doing it
	wake: Rig?, -- rides along for the first moment
}
type PieceSet = { key: string, pieces: { Piece }, live: boolean, age: number, color: Color3 }
type SlotInfo = {
	folder: Instance?,
	team: number,
	planeId: string,
	alive: boolean,
	look: Types.Look,
	key: string, -- look as text
	health: number, -- 0..1
	protected: boolean,
	prize: boolean,
}
type PlaneRig = {
	model: Model,
	key: string,
	made: { Instance },
	switch: { [string]: { on: boolean, items: { any } } },
	muzzles: { ParticleEmitter },
	side: number,
	style: string,
	bubbles: Colors?,
	bubbleTimer: number,
	boltTimer: number,
	lean: number?,
	rollUntil: number,
	boosting: boolean,
	bad: boolean, -- thick grey smoke
	braking: boolean,
}
type RoomItem = { inst: any, light: boolean, color: Color3 }
type RoomState = { id: string, min: Vector3, max: Vector3, team: number, items: { RoomItem } }
type Ribbon = { a: number, b: number, left: number, beam: Beam, from: Attachment, to: Attachment }
type Drop = { halo: Part, position: Vector3, rises: number, age: number, glint: number }

local Effects = {}

local ctx: any = nil
local rng = Random.new()
local bent = Random.new() -- only for the shapes of torn bits
local v3, WHITE = Vector3.new, Fx.Colors.white
local UP = Vector3.yAxis
local PARK = CFrame.new(0, 3000, 0) -- where idle parts wait
local TAU = math.pi * 2
local BULK = Enum.BulkMoveMode.FireCFrameChanged

local folder: Folder? = nil
local holder: Part? = nil -- carries the pooled attachments
local house: Instance? = nil
local state: Instance? = nil
local clock = 0
local eye = Vector3.zero
local params = RaycastParams.new()
local later: { { at: number, run: () -> () } } = {} -- the rest of a flourish

local function after(seconds: number, run: () -> ())
	if #later < 40 then
		table.insert(later, { at = clock + seconds, run = run })
	end
end
local function stepLater()
	for i = #later, 1, -1 do
		if later[i].at <= clock then
			local run = later[i].run
			table.remove(later, i)
			run()
		end
	end
end

local cosmetics: { [string]: Kits.Cosmetic } = {}
for _, item in Kits.Cosmetics do
	cosmetics[item.id] = item
end

local function level(): Fx.Level
	return if ctx and ctx.Quality then ctx.Quality.level() else "Medium"
end
local function pick(tier: any): any
	return tier[level()]
end
local function isVector(v: any): boolean
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e5
end
local function near(position: Vector3, important: boolean?): boolean
	return (position - eye).Magnitude < pick(Fx.Caps.range) * (if important then 1.7 else 1)
end
local function scaled(count: number): number
	return math.max(1, math.round(count * pick(Fx.Caps.amount)))
end
local function teamColor(team: number?): Color3
	return Paints.Team[team or 0] or Fx.Colors.nobody
end
local function me(): number?
	return ctx and ctx.Pilot and ctx.Pilot.slot
end
local function mayFlash(): boolean
	local quality: any = ctx and ctx.Quality
	return if quality then quality.flash() else true
end
local function planeModel(slot: number): Model?
	local planes = ctx and ctx.RemotePlanes
	return planes and planes.model and planes.model(slot)
end
local function poseSpeed(slot: number): (CFrame?, number)
	local planes = ctx and ctx.RemotePlanes
	if planes and planes.pose then
		local cf, speed = planes.pose(slot)
		if typeof(cf) == "CFrame" then
			return cf :: CFrame, (tonumber(speed) or 0)
		end
	end
	return nil, 0
end
local function pose(slot: number): CFrame?
	local cf = poseSpeed(slot)
	return cf
end
local function randomUnit(): Vector3
	return rng:NextUnitVector()
end

local function newPart(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = PARK
	p.Parent = folder
	return p
end

-- Chips --------------------------------------------------------------------------------------------------------

local idleChips: { Part } = {}
-- every chip is a box with this in it: so a round one may be flat, and a change of shape needs no other part
local FORMS: { [string]: Enum.MeshType } =
	{ Block = Enum.MeshType.Brick, Ball = Enum.MeshType.Sphere, Flake = Enum.MeshType.Sphere, Disc = Enum.MeshType.Cylinder }
local forms: { [Part]: SpecialMesh } = setmetatable({}, { __mode = "k" }) :: any
local function newChip(): Part
	local part = newPart("Chip")
	local form = Instance.new("SpecialMesh")
	form.MeshType = Enum.MeshType.Brick
	form.Parent = part
	forms[part] = form
	return part
end
local chips: { ChipState } = {}
local chipCap = 0
local movingParts: { BasePart } = {}
local movingTo: { CFrame } = {}

local function sizeChips()
	chipCap = pick(Fx.Caps.chips)
	while #idleChips + #chips < chipCap do
		table.insert(idleChips, newChip())
	end
	while #idleChips > 0 and #idleChips + #chips > chipCap do
		(table.remove(idleChips) :: Part):Destroy()
	end
end

local function endChip(i: number)
	local chip = chips[i]
	chips[i] = chips[#chips]
	chips[#chips] = nil
	if #idleChips + #chips >= chipCap then
		chip.part:Destroy()
	else
		chip.part.CFrame = PARK
		table.insert(idleChips, chip.part)
	end
end

function Effects.chips(style: string, position: Vector3, colors: Colors, count: number, options: ChipOptions?)
	local def = Fx.Chips[style]
	local o: ChipOptions = options or {}
	if not def or #colors == 0 or not isVector(position) or not near(position, o.important) then
		return
	end
	local room = (if o.important then chipCap else math.floor(chipCap * (1 - Fx.Caps.reserve))) - #chips
	local push = o.velocity or Vector3.zero
	local spread = o.spread or 0.5
	for i = 1, math.min(scaled(count), room) do
		local part = table.remove(idleChips)
		if not part then
			return
		end
		local dir = randomUnit()
		if o.dir then
			dir = o.dir:Lerp(dir, spread)
			dir = if dir.Magnitude > 0.01 then dir.Unit else UP
		end
		local k = 1 + (rng:NextNumber() * 2 - 1) * def.vary
		local start = position
		if o.area then
			start += o.area * v3(rng:NextNumber() - 0.5, rng:NextNumber() - 0.5, rng:NextNumber() - 0.5)
		end
		local form = FORMS[def.shape]
		if forms[part].MeshType ~= form then
			forms[part].MeshType = form
		end
		part.Size = def.size
			* k
			* (
				if def.shape == "Flake"
					then v3(bent:NextNumber(0.6, 1.2), bent:NextNumber(0.7, 1.5), bent:NextNumber(0.6, 1.2))
					else Vector3.one
			)
		part.Material = def.material
		part.Color = colors[(i - 1) % #colors + 1]
		part.Transparency = def.clear
		table.insert(chips, {
			part = part,
			def = def,
			pos = start,
			vel = push + dir * def.speed * (o.speed or 1) * rng:NextNumber(0.55, 1.15),
			turn = CFrame.Angles(rng:NextNumber() * TAU, rng:NextNumber() * TAU, 0),
			axis = randomUnit(),
			phase = rng:NextNumber() * TAU,
			age = 0,
			life = (o.life or def.life) * rng:NextNumber(0.75, 1.15),
			home = o.home,
			floor = o.floor,
			faded = 0,
		})
	end
end

local function stepChips(dt: number)
	table.clear(movingParts)
	table.clear(movingTo)
	for i = #chips, 1, -1 do
		local chip = chips[i]
		local def = chip.def
		chip.age += dt
		local home = if chip.home then pose(chip.home) else nil
		if home then
			-- scatters first, then chases the plane harder and harder
			local to = home.Position - chip.pos
			if to.Magnitude < 4 or chip.age > chip.life + 1 then
				endChip(i)
				continue
			end
			local pull = math.clamp((chip.age - 0.12) / 0.5, 0, 1)
			chip.vel = chip.vel:Lerp(to.Unit * Fx.Collect.pull, math.min(1, pull * dt * 14))
		elseif chip.age >= chip.life then
			endChip(i)
			continue
		end
		chip.vel = chip.vel * math.max(0, 1 - def.drag * dt) - UP * def.gravity * dt
		local moved = chip.vel
		if def.flutter > 0 then
			local a = chip.phase + chip.age * 5
			moved += v3(math.cos(a), 0, math.sin(a * 0.8)) * def.flutter
		end
		chip.pos += moved * dt
		local ground = 0.2
		local top = chip.floor
		if top and chip.pos.Y > top.y - 2 and (chip.pos.X - top.x) ^ 2 + (chip.pos.Z - top.z) ^ 2 < top.reach ^ 2 then
			ground = top.y + 0.2
		end
		if chip.pos.Y < ground and chip.vel.Y < 0 then
			chip.pos = v3(chip.pos.X, ground, chip.pos.Z)
			chip.vel = v3(chip.vel.X * 0.5, math.abs(chip.vel.Y) * 0.35, chip.vel.Z * 0.5)
		end
		if def.along then
			if chip.vel.Magnitude > 0.5 then
				chip.turn = CFrame.lookAt(Vector3.zero, chip.vel, if math.abs(chip.vel.Unit.Y) > 0.98 then Vector3.xAxis else UP)
			end
		elseif def.spin > 0 then
			chip.turn = CFrame.fromAxisAngle(chip.axis, def.spin * dt) * chip.turn
		end
		-- fades in four steps, so few property writes
		local left = if chip.home then 1 else (chip.life - chip.age) / (chip.life * 0.3)
		local faded = if left >= 1 then 0 else math.floor((1 - math.max(left, 0)) * 4)
		if faded ~= chip.faded then
			chip.faded = faded
			chip.part.Transparency = def.clear + (1 - def.clear) * faded / 4
		end
		table.insert(movingParts, chip.part)
		table.insert(movingTo, chip.turn + chip.pos)
	end
	if #movingParts > 0 then
		workspace:BulkMoveTo(movingParts, movingTo, BULK)
	end
end

-- Particle bursts ------------------------------------------------------------------------------------------------

local function makeEmitter(def: Fx.Emitter, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fx"
	e.Enabled = false
	e.Texture = Fx.Textures[def.texture]
	e.Size = NumberSequence.new(def.size[1], def.size[2])
	e.Transparency = NumberSequence.new(def.clear[1], def.clear[2])
	e.Lifetime = NumberRange.new(def.life[1], def.life[2])
	e.Speed = NumberRange.new(def.speed[1], def.speed[2])
	e.SpreadAngle = Vector2.new(def.spread, def.spread)
	e.Drag = def.drag
	e.Acceleration = v3(0, -def.gravity, 0)
	e.LightEmission = def.glow
	e.LightInfluence = 1 - def.glow
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
	return e
end

local rigs: { [string]: { list: { Rig }, turn: number } } = {}

local function sizeRigs()
	for kind, def in Fx.Emitters do
		local pool = rigs[kind] or { list = {}, turn = 0 }
		rigs[kind] = pool
		local cap = pick(def.pool)
		while #pool.list < cap do
			local mount = Instance.new("Attachment")
			mount.Name = kind
			mount.Parent = holder
			table.insert(pool.list, { mount = mount, emitter = makeEmitter(def, mount), free = 0 })
		end
		while #pool.list > cap do
			(table.remove(pool.list) :: Rig).mount:Destroy()
		end
	end
end

local function aimUp(position: Vector3, dir: Vector3?): CFrame
	if not dir or dir.Magnitude < 0.01 then
		return CFrame.new(position)
	end
	-- Y along dir
	return MeshKit.frame(position, dir) * CFrame.Angles(0, 0, -math.pi / 2)
end

function Effects.emit(kind: string, position: Vector3, dir: Vector3?, color: Color3, count: number, important: boolean?, scale: number?)
	local pool = rigs[kind]
	if not pool or not isVector(position) or not near(position, important) then
		return
	end
	local n = #pool.list
	local chosen: Rig? = nil
	for i = 1, n do
		local rig = pool.list[(pool.turn + i - 1) % n + 1]
		if rig.free <= clock then
			chosen = rig
			pool.turn = (pool.turn + i) % n
			break
		end
	end
	if not chosen and important and n > 0 then
		pool.turn = pool.turn % n + 1
		chosen = pool.list[pool.turn]
	end
	if chosen then
		chosen.mount.CFrame = aimUp(position, dir)
		chosen.emitter.Color = ColorSequence.new(color)
		if scale then
			local def = Fx.Emitters[kind]
			chosen.emitter.Size = NumberSequence.new(def.size[1] * scale, def.size[2] * scale)
			chosen.emitter.Speed = NumberRange.new(def.speed[1] * scale, def.speed[2] * scale)
		end
		chosen.emitter:Emit(scaled(count))
		chosen.free = clock + Fx.Emitters[kind].life[2]
	end
end

-- Swelling balls and light flashes -----------------------------------------------------------------------------------

local pops: { Pop } = {}
local idlePops: { Part } = {}
local glows: { Glow } = {}

local function sizePops()
	local cap = pick(Fx.Caps.pops)
	while #idlePops + #pops < cap do
		local p = newPart("Pop")
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		table.insert(idlePops, p)
	end
	while #idlePops > 0 and #idlePops + #pops > cap do
		(table.remove(idlePops) :: Part):Destroy()
	end
	local lights = pick(Fx.Caps.lights)
	while #glows < lights do
		local mount = Instance.new("Attachment")
		mount.Name = "Glow"
		mount.Parent = holder
		local light = Instance.new("PointLight")
		light.Enabled = false
		light.Shadows = false
		light.Parent = mount
		table.insert(glows, { mount = mount, light = light, age = 1, life = 1, power = 0 })
	end
	while #glows > lights do
		(table.remove(glows) :: Glow).mount:Destroy()
	end
end

-- How many studs across something must be there to cover this share of the screen's width
local function across(position: Vector3, share: number): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	local view = camera.ViewportSize
	local tall = 2 * (position - eye).Magnitude * math.tan(math.rad(camera.FieldOfView) / 2)
	return tall * view.X / math.max(view.Y, 1) * share
end

-- hold: share of its time before it starts to fade
function Effects.pop(position: Vector3, radius: number, color: Color3, seconds: number, important: boolean?, hold: number?)
	if not isVector(position) or not near(position, important) then
		return
	end
	local part = table.remove(idlePops)
	if not part then
		return
	end
	part.Color = color
	part.Size = Vector3.one * math.max(0.4, radius * 0.5)
	part.CFrame = CFrame.new(position)
	-- big ones are see-through from the start, so they never hide a plane
	local clear = math.clamp(0.25 + radius / 60, 0.25, 0.86)
	part.Transparency = clear
	table.insert(pops, { part = part, age = 0, life = seconds, radius = radius, clear = clear, hold = hold or 0 })
end

local function glow(position: Vector3, range: number, color: Color3)
	for _, g in glows do
		if g.age >= g.life then
			g.age, g.life, g.power = 0, 0.45, 3
			g.mount.CFrame = CFrame.new(position)
			g.light.Color = color
			g.light.Range = math.min(range, 60)
			g.light.Brightness = g.power
			g.light.Enabled = true
			return
		end
	end
end

local function stepPops(dt: number)
	for i = #pops, 1, -1 do
		local p = pops[i]
		p.age += dt
		local k = p.age / p.life
		if k >= 1 then
			p.part.CFrame = PARK
			table.insert(idlePops, p.part)
			pops[i] = pops[#pops]
			pops[#pops] = nil
		else
			local swell = 1 - (1 - k) * (1 - k)
			p.part.Size = Vector3.one * math.max(0.4, p.radius * (0.5 + 1.5 * swell))
			p.part.Transparency = p.clear + (1 - p.clear) * math.max(0, (k - p.hold) / (1 - p.hold))
		end
	end
	for _, g in glows do
		if g.age < g.life then
			g.age += dt
			g.light.Brightness = g.power * math.max(0, 1 - g.age / g.life)
			if g.age >= g.life then
				g.light.Enabled = false
			end
		end
	end
end

-- Paint splats ----------------------------------------------------------------------------------------------------------

local splats: { Splat } = {}
local splatTurn = 0

local function sizeSplats()
	local cap = pick(Fx.Caps.splats)
	while #splats < cap do
		local p = newPart("Splat")
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.SmoothPlastic
		table.insert(splats, { part = p, dies = 0, faded = true })
	end
	while #splats > cap do
		(table.remove(splats) :: Splat).part:Destroy()
	end
end

local function disc(position: Vector3, normal: Vector3, color: Color3, size: number)
	splatTurn = splatTurn % #splats + 1
	local s = splats[splatTurn]
	-- each a hair higher than the last, so overlapping splats do not flicker
	s.part.Size = v3(Fx.Splat.thick, size, size)
	s.part.CFrame = MeshKit.frame(position + normal * (splatTurn % 9) * 0.008, normal)
	s.part.Color = color
	s.part.Transparency = 0
	s.dies = clock + Fx.Splat.life
	s.faded = false
end

function Effects.splat(position: Vector3, normal: Vector3, color: Color3, size: number?)
	if #splats == 0 or not isVector(position) or not isVector(normal) or normal.Magnitude < 0.01 or not near(position) then
		return
	end
	local n = normal.Unit
	local main = size or rng:NextNumber(Fx.Splat.size[1], Fx.Splat.size[2])
	disc(position, n, color, main)
	local side = MeshKit.frame(Vector3.zero, n)
	for _ = 1, pick(Fx.Splat.drops) do
		local a = rng:NextNumber() * TAU
		local away = (side.YVector * math.cos(a) + side.ZVector * math.sin(a)) * main * rng:NextNumber(0.55, 0.85)
		disc(position + away, n, Fx.Splat.drop, main * rng:NextNumber(0.18, 0.4))
	end
end

local function tickSplats()
	for _, s in splats do
		if not s.faded then
			local left = s.dies - clock
			if left <= 0 then
				s.faded = true
				s.part.CFrame = PARK
			elseif left < Fx.Splat.fade then
				s.part.Transparency = 1 - left / Fx.Splat.fade
			end
		end
	end
end

-- Slots ---------------------------------------------------------------------------------------------------------------------

local slots: { SlotInfo } = {}
for i = 1, 12 do
	slots[i] = {
		folder = nil,
		team = 2 - i % 2,
		planeId = "sprout",
		alive = false,
		look = { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 2 - i % 2 },
		key = "",
		health = 1,
		protected = false,
		prize = false,
	}
end

local function readSlot(i: number)
	local info = slots[i]
	if not info.folder then
		local all = state and state:FindFirstChild("Slots")
		info.folder = all and all:FindFirstChild(tostring(i))
	end
	local f = info.folder
	if not f then
		return
	end
	local function text(name: string): string
		local v = f:GetAttribute(name)
		return if type(v) == "string" then v else ""
	end
	local function number(name: string, other: number): number
		local v = f:GetAttribute(name)
		return if type(v) == "number" then v else other
	end
	info.team = number("Team", 2 - i % 2)
	local id = text("PlaneId")
	info.planeId = if Kits.Planes[id] then id else "sprout"
	info.alive = f:GetAttribute("Alive") == true
	info.health = number("Health", 1) / math.max(1, number("MaxHealth", 1))
	info.protected = f:GetAttribute("Protected") == true
	info.prize = text("Special") == "firework"
	local look = info.look
	look.paint, look.decal, look.trail = text("Paint"), text("Decal"), text("Trail")
	look.burst, look.propeller, look.team = text("Burst"), text("Propeller"), info.team
	if state and state:GetAttribute("Mode") == "Op" then -- its pieces look like the plane that broke (RemotePlanes)
		look.team = if info.team == 1 then Paints.Squad else Paints.Crumbs
	end
	look.mastery = math.clamp(number("Mastery", 0), 0, 5)
	if f:GetAttribute("Explorer") == true then
		look.decal = "explorer"
	end
	local remote: any = ctx.RemotePlanes
	local riderOf: ((number) -> number?)? = if remote then remote.rider else nil
	look.rider = if riderOf then riderOf(i) ~= nil else false -- their avatar takes the parachute
	info.key = `{info.planeId}|{look.paint}|{look.decal}|{look.propeller}|{look.mastery}|{look.team}|{level() ~= "Low"}|{look.rider}`
end

local function isSlot(n: any): boolean
	return type(n) == "number" and slots[n] ~= nil
end

local function burstLook(slot: number): (string, Colors)
	local item = cosmetics[slots[slot].look.burst] or cosmetics[Kits.Defaults.Burst]
	local colors = table.clone(item.colors or { WHITE })
	if item.style == "bricks" then
		-- plain kit pieces: in the colours of the plane itself
		local paint = cosmetics[slots[slot].look.paint] or cosmetics[Kits.Defaults.Paint]
		colors = { paint.main or WHITE, teamColor(slots[slot].team), paint.accent or WHITE }
	end
	return item.style or "bricks", colors
end

-- What hangs on a plane: trail cosmetic, boost streaks, sputter, glow, muzzles --------------------------------------------

local planeRigs: { [number]: PlaneRig } = {}
local shells: { [number]: Part } = {}

local function dropRig(slot: number)
	local rig = planeRigs[slot]
	if rig then
		planeRigs[slot] = nil
		for _, d in rig.made do
			d:Destroy()
		end
	end
end

local function sequence(colors: Colors): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(keys)
end

local function rigKey(slot: number): string
	return slots[slot].key .. slots[slot].look.trail .. (if slot == me() then "*" else "")
end

local function buildRig(slot: number, model: Model): PlaneRig?
	local body = model.PrimaryPart
	if not body then
		return nil
	end
	local info = slots[slot]
	local rig: PlaneRig = {
		model = model,
		key = rigKey(slot),
		made = {},
		switch = {},
		muzzles = {},
		side = 0,
		style = "",
		bubbles = nil,
		bubbleTimer = 0,
		boltTimer = 0,
		lean = nil,
		rollUntil = 0,
		boosting = false,
		bad = false,
		braking = false,
	}
	local function at(name: string, offset: Vector3?): Attachment
		local mark = body:FindFirstChild(name)
		local a = Instance.new("Attachment")
		a.Name = "Fx" .. name
		a.CFrame = (if mark and mark:IsA("Attachment") then mark.CFrame else CFrame.new()) + (offset or Vector3.zero)
		a.Parent = body
		table.insert(rig.made, a)
		return a
	end
	local function group(name: string, item: any)
		rig.switch[name] = rig.switch[name] or { on = false, items = {} }
		item.Enabled = false
		table.insert(rig.switch[name].items, item)
	end
	local function ribbon(name: string, mark: string, colors: Colors, width: number, life: number, light: number, clear: number)
		local t = Instance.new("Trail")
		t.Name = "Fx" .. name
		t.Attachment0 = at(mark, v3(0, width / 2, 0))
		t.Attachment1 = at(mark, v3(0, -width / 2, 0))
		t.Color = sequence(colors)
		t.Lifetime = life
		t.MinLength = 0.4
		t.FaceCamera = true
		t.LightEmission = light
		t.LightInfluence = 1 - light
		t.Transparency = NumberSequence.new(clear, 1)
		t.WidthScale = NumberSequence.new(1, 0.2)
		t.Parent = body
		table.insert(rig.made, t)
		group(name, t)
	end
	local function stream(name: string, mark: string, def: Fx.Emitter, color: ColorSequence, rate: number): ParticleEmitter
		local e = makeEmitter(def, at(mark))
		e.Color = color
		e.Rate = rate * pick(Fx.Caps.amount)
		group(name, e)
		return e
	end

	local item = cosmetics[info.look.trail] or cosmetics[Kits.Defaults.Trail]
	local colors = item.colors or { WHITE }
	local tint = model:GetAttribute("TrailTint") -- mastery rank 3 and up
	if typeof(tint) == "Color3" then
		colors = table.clone(colors)
		for i, c in colors do
			colors[i] = c:Lerp(tint, Fx.TrailTint)
		end
	end
	local width, life, light = item.width or 0.5, math.min(item.life or 0.5, 0.9), item.glow or 0
	rig.style = item.style or "twin"
	if rig.style == "ribbon" then
		ribbon("trail", "Tail", colors, width, life, light, 0.25)
	elseif rig.style == "dash" then
		ribbon("dashA", "Tail", { colors[1] }, width, life, light, 0.15)
		ribbon("dashB", "Tail", { colors[2] or colors[1] }, width, life, light, 0.15)
	elseif rig.style == "dots" then
		if light < 0.5 then
			rig.bubbles = colors
		end
		local dots = stream("trail", "Tail", Fx.Emitters.glitter, sequence(colors), if light < 0.5 then 5 else 26)
		dots.Size = NumberSequence.new(width * 0.6, 0)
		dots.Lifetime = NumberRange.new(life * 0.6, life)
		dots.Speed = NumberRange.new(0, 3)
		dots.Acceleration = Vector3.zero
	else
		ribbon("trail", "WingL", colors, width, life, light, 0.35)
		ribbon("trail", "WingR", colors, width, life, light, 0.35)
	end

	-- wing-tip streaks for boost and barrel rolls: in a roll they draw the corkscrew
	local streak = teamColor(info.team):Lerp(WHITE, 0.55)
	ribbon("streak", "WingL", { WHITE, streak }, Fx.Boost.streakWidth, Fx.Boost.streakLife, 0.5, 0.2)
	ribbon("streak", "WingR", { WHITE, streak }, Fx.Boost.streakWidth, Fx.Boost.streakLife, 0.5, 0.2)
	if slot == me() then
		for _, tip in { "WingL", "WingR" } do
			ribbon("tips", tip, { WHITE }, Fx.Tips.width, Fx.Tips.life, 0.4, Fx.Tips.clear)
		end
	end
	local jet = stream("jet", "Tail", Fx.Emitters.spray, ColorSequence.new(Fx.Colors.air, streak), Fx.Boost.jet)
	jet.Size = NumberSequence.new(0.9, 0)
	jet.Speed = NumberRange.new(1, 5)
	jet.Acceleration = Vector3.zero
	-- cream puffs: a toy motor coughing, not a fire
	local cough = stream("sputter", "Tail", Fx.Emitters.puff, ColorSequence.new(Fx.Colors.cream), Fx.Sputter.rate)
	cough.Size = NumberSequence.new(0.7, 2.2)
	stream("prize", "Special", Fx.Emitters.glitter, ColorSequence.new(Fx.Colors.gold), Fx.Prize.rate)

	for _, name in { "MuzzleL", "MuzzleR" } do
		local mount = at(name)
		mount.CFrame = CFrame.new(mount.CFrame.Position) * CFrame.Angles(-math.pi / 2, 0, 0) -- top faces forward
		local e = makeEmitter(Fx.Emitters.spark, mount)
		e.Color = ColorSequence.new(Fx.Colors.cream, teamColor(info.team))
		e.Size = NumberSequence.new(1.1, 0)
		e.Lifetime = NumberRange.new(0.05, 0.12)
		e.Speed = NumberRange.new(6, 18)
		e.SpreadAngle = Vector2.new(24, 24)
		e.Acceleration = Vector3.zero
		e.LockedToPart = true -- keeps up with a fast plane
		table.insert(rig.muzzles, e)
	end
	return rig
end

local function turnOn(rig: PlaneRig, name: string, on: boolean)
	local s = rig.switch[name]
	if s and s.on ~= on then
		s.on = on
		for _, item in s.items do
			item.Enabled = on
		end
	end
end

local function clearTrails(slot: number)
	local rig = planeRigs[slot]
	if rig then
		for _, d in rig.made do
			if d:IsA("Trail") then
				d:Clear()
			end
		end
		rig.lean = nil
		rig.rollUntil = 0
	end
end

local highlights: { Highlight } = {} -- one per seat: the white flash
local whiteUntil: { number } = {}
local whiteAgain: { number } = {}

local function makeMarks()
	for i = 1, 12 do
		local h = Instance.new("Highlight")
		h.Name = "Mark"
		h.Enabled = false
		h.DepthMode = Enum.HighlightDepthMode.Occluded -- never through walls
		h.FillColor = WHITE
		h.Parent = folder
		highlights[i] = h
		whiteUntil[i], whiteAgain[i] = 0, 0
	end
end

local flashes = 0 -- of your own hits, for tests
local function flashWhite(slot: number, mine: boolean?)
	if not mayFlash() then
		return
	end
	if clock < whiteAgain[slot] then
		local cf = if mine then pose(slot) else nil
		if not cf or (cf.Position - eye).Magnitude < Fx.White.near then
			return
		end
	end
	flashes += if mine then 1 else 0
	whiteUntil[slot] = clock + Fx.White.time
	whiteAgain[slot] = clock + Fx.White.gap
end

-- The same for toys, forts and what a job brings: two highlights are enough for one pair of guns
type ThingMark = { mark: Highlight, n: number, till: number }
local thingMarks: { ThingMark } = {}
local thingAgain: { [number]: number } = {}
local function makeThingMarks()
	for _ = 1, 2 do
		local h = Instance.new("Highlight")
		h.Name = "Mark"
		h.Enabled = false
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillColor = WHITE
		h.FillTransparency = Fx.White.clear
		h.OutlineTransparency = 1
		h.Parent = folder
		table.insert(thingMarks, { mark = h, n = 0, till = 0 })
	end
end
local function flashThing(n: number, position: Vector3)
	local things = ctx and ctx.Things
	local model: Model? = things and things.model and things.model(n)
	if not model or not mayFlash() then
		return
	end
	local target = TargetRules.byNumber[n]
	local large = (target and target.group == "base") or (position - eye).Magnitude < Fx.White.near
	if large and clock < (thingAgain[n] or 0) then
		return
	end
	thingAgain[n] = clock + Fx.White.gap
	local use = thingMarks[1]
	for _, m in thingMarks do
		if m.n == n then
			use = m
			break
		elseif m.till < use.till then
			use = m
		end
	end
	flashes += 1
	use.n, use.till = n, clock + Fx.White.time
	use.mark.Adornee = model
	use.mark.Enabled = true
end
local function stepThingMarks()
	for _, m in thingMarks do
		if m.n ~= 0 and clock >= m.till then
			m.n = 0
			m.mark.Enabled = false
		end
	end
end

-- The air brake ------------------------------------------------------------------------------------------------------------------

type Flaps = { left: Part, right: Part, slot: number, open: number, puff: number }
local flaps: { Flaps } = {}
local proudUntil: { [number]: number } = {} -- air streaks after a trick that worked

local function makeFlaps()
	for i = 1, Fx.Brake.pairs do
		flaps[i] = { left = newPart("Flap"), right = newPart("Flap"), slot = 0, open = 0, puff = 0 }
	end
end

local function putAway(f: Flaps)
	f.slot, f.open = 0, 0
	f.left.CFrame, f.right.CFrame = PARK, PARK
end

local function stepFlaps(dt: number)
	local B = Fx.Brake
	local asks: ((number) -> boolean)? = ctx.RemotePlanes.braking
	if not asks then
		return
	end
	for slot, info in slots do
		if info.alive and asks(slot) then
			local free: Flaps?, has = nil, false
			for _, f in flaps do
				has = has or f.slot == slot
				free = free or (if f.slot == 0 then f else nil)
			end
			local cf = pose(slot)
			if not has and free and cf and (slot == me() or (cf.Position - eye).Magnitude < pick(Fx.Caps.slotRange)) then
				free.slot, free.open, free.puff = slot, 0, B.gap
				local color = teamColor(info.team)
				free.left.Color, free.right.Color = color, color
				Effects.emit("puff", cf.Position, cf.LookVector, Fx.Colors.air, B.start, slot == me())
			end
		end
	end
	for _, f in flaps do
		if f.slot ~= 0 then
			local model = planeModel(f.slot)
			local body = model and model.PrimaryPart
			local on = asks(f.slot)
			f.open += ((if on then 1 else 0) - f.open) * (1 - math.exp(-B.snap * dt))
			if not body or not slots[f.slot].alive or (not on and f.open < 0.05) then
				putAway(f)
				continue
			end
			f.puff -= dt
			local puff = on and f.puff <= 0
			if puff then
				f.puff = B.gap / pick(Fx.Caps.amount)
			end
			for _, name in { "WingL", "WingR" } do
				local mark = body:FindFirstChild(name)
				if mark and mark:IsA("Attachment") then
					local tip = mark.CFrame.Position
					local part = if name == "WingL" then f.left else f.right
					part.Size = v3(math.abs(tip.X) * B.size.X, B.size.Y, B.size.Z)
					local hinge = body.CFrame * CFrame.new(tip.X * B.out, tip.Y + B.size.Y, tip.Z)
					part.CFrame = hinge * CFrame.Angles(-math.rad(B.open) * f.open, 0, 0) * CFrame.new(0, 0, B.size.Z / 2)
					if puff then
						Effects.emit("puff", part.CFrame.Position, UP, WHITE, 1, f.slot == me())
					end
				end
			end
		end
	end
end

-- The nearest enemies in sight wear a line in their colour; the same Highlight turns white when they are hit
local outlined: { [number]: number } = {} -- how strong, 0..1
local function readOutlines()
	local O = Fx.Outline
	local own = me()
	local cf = own and pose(own)
	local sees: ((number) -> boolean)? = ctx.RemotePlanes.sees
	type Found = { slot: number, far: number }
	local found: { Found } = {}
	if own and slots[own] and slots[own].alive and cf and sees and level() ~= "Low" then
		for slot, info in slots do
			local at = if info.alive and info.team ~= slots[own].team then pose(slot) else nil
			if at and sees(slot) then
				local far = (at.Position - cf.Position).Magnitude
				if far < O.range * 1.2 then
					table.insert(found, { slot = slot, far = if outlined[slot] then far * O.keep else far })
				end
			end
		end
		table.sort(found, function(a: Found, b: Found): boolean
			return a.far < b.far
		end)
	end
	table.clear(outlined)
	for i = 1, math.min(O.count, #found) do
		local at = pose(found[i].slot)
		local d = if at then (at.Position - eye).Magnitude else 0
		local strong = math.min((d - O.near) / (O.full - O.near), (O.range - d) / (O.range - O.fade), 1)
		if strong > 0.04 then
			outlined[found[i].slot] = strong
		end
	end
end

local markOn: { [number]: Model? } = {}
local markLook: { [number]: number } = {} -- 0 nothing, 1 the line, 2 white, 3 both
local function stepMark(slot: number, model: Model?)
	local up = model ~= nil and slots[slot].alive
	local white = up and clock < whiteUntil[slot]
	local h = highlights[slot]
	local want = (if white then 2 else 0) + (if up and outlined[slot] then 1 else 0)
	if up and outlined[slot] then
		h.OutlineTransparency = 1 - (1 - Fx.Outline.clear) * outlined[slot]
	end
	if markLook[slot] ~= want then
		markLook[slot] = want
		h.FillTransparency = if white then Fx.White.clear else 1
		if want % 2 == 0 then
			h.OutlineTransparency = 1
		end
		h.OutlineColor = teamColor(slots[slot].team):Lerp(WHITE, Fx.Outline.pale)
		h.Enabled = want > 0
	end
	if want > 0 and markOn[slot] ~= model then
		markOn[slot] = model
		h.Adornee = model
	end
end

local function speedLines(cf: CFrame)
	local camera = workspace.CurrentCamera
	if not camera or not mayFlash() then
		return -- the same people who switch off shaking do not want the world rushing at them
	end
	local L = Fx.SpeedLines
	local waves = 5
	for wave = 0, waves - 1 do
		after(L.seconds * wave / waves, function()
			local view = camera.CFrame
			for _ = 1, math.ceil(scaled(L.count) / waves) do
				local a, r = rng:NextNumber() * TAU, rng:NextNumber(L.near, L.far)
				local at = view * CFrame.new(math.cos(a) * r, math.sin(a) * r, -L.ahead * rng:NextNumber(0.6, 1))
				Effects.chips("lines", at.Position, { WHITE, Fx.Colors.air }, 1, { velocity = -cf.LookVector * L.speed, important = true })
			end
		end)
	end
end

local skidTimer = 0
local function stepPlane(slot: number, dt: number)
	local info = slots[slot]
	local model = planeModel(slot)
	local rig = planeRigs[slot]
	if rig and (rig.model ~= model or rig.key ~= rigKey(slot)) then
		dropRig(slot)
		rig = nil :: any
	end
	local cf = poseSpeed(slot)
	stepMark(slot, model)
	local shell = shells[slot]
	if not model or not cf or not info.alive then
		if rig then
			for name in rig.switch do
				turnOn(rig, name, false)
			end
		end
		if shell then
			shells[slot] = nil
			shell:Destroy()
		end
		return
	end
	if not rig then
		local made = buildRig(slot, model)
		if not made then
			return
		end
		planeRigs[slot] = made
		rig = made
	end
	local mine = slot == me()
	local seen = mine or (cf.Position - eye).Magnitude < pick(Fx.Caps.slotRange)

	-- a barrel roll is a lean that turns far faster than steering can
	local lean = math.atan2(cf.RightVector.Y, cf.UpVector.Y)
	if rig.lean and dt > 0 then
		local change = (lean - rig.lean + math.pi) % TAU - math.pi
		if math.abs(change) / dt > Fx.Roll.rate and math.abs(change) < 2.5 then
			if clock > rig.rollUntil and seen then
				Effects.emit("spark", cf.Position, nil, Fx.Colors.air, Fx.Roll.sparks)
			end
			rig.rollUntil = clock + Fx.Roll.hold
		end
	end
	rig.lean = lean
	local rolling = clock < rig.rollUntil

	local boosting: boolean
	local pilot = ctx.Pilot
	if mine and pilot.state then
		boosting = pilot.state.boosting == true
	else
		boosting = ctx.RemotePlanes.boosting(slot)
	end
	if boosting and not rig.boosting and seen then
		Effects.emit("puff", cf.Position - cf.LookVector * 5, -cf.LookVector, Fx.Colors.air, Fx.Boost.startPuff)
		if mine then
			Effects.kick(Fx.Kick.boost)
			speedLines(cf)
		end
	end
	rig.boosting = boosting

	turnOn(rig, "trail", seen)
	if rig.style == "dash" then
		local beat = math.floor(clock / 0.07) % 4
		turnOn(rig, "dashA", seen and beat == 0)
		turnOn(rig, "dashB", seen and beat == 2)
	end
	turnOn(rig, "streak", seen and (boosting or rolling or clock < (proudUntil[slot] or 0)))
	turnOn(rig, "jet", seen and boosting)
	if mine then
		local _, speed = poseSpeed(slot)
		local stats = Flying.Planes[info.planeId]
		turnOn(rig, "tips", stats ~= nil and not boosting and speed > stats.boostSpeed * Fx.Tips.from)
		local asks: ((number) -> boolean)? = ctx.RemotePlanes.braking
		local braking = if asks then asks(slot) else false
		if braking and not rig.braking then
			Effects.kick(Fx.Kick.brake)
		end
		rig.braking = braking
		-- close over a table: the air you push down blows the dust up
		skidTimer -= dt
		if skidTimer <= 0 and house and speed > Fx.Skid.speed and math.abs(cf.LookVector.Y) < Fx.Skid.level then
			skidTimer = Fx.Skid.gap
			local hit = workspace:Raycast(cf.Position, UP * -Fx.Skid.height, params)
			if hit and hit.Normal.Y > 0.8 then
				Effects.emit("puff", hit.Position - cf.LookVector * 3, UP, Fx.Colors.cream, Fx.Skid.count)
			end
		end
	end
	local hurt = info.health > 0 and info.health < Combat.HitFeedback.lowHealth
	turnOn(rig, "sputter", seen and hurt)
	local bad = hurt and info.health < Fx.Sputter.bad
	if rig.bad ~= bad then
		rig.bad = bad
		for _, cough in rig.switch.sputter.items do
			cough.Rate = (if bad then Fx.Sputter.worst else Fx.Sputter.rate) * pick(Fx.Caps.amount)
			cough.Color = ColorSequence.new(if bad then Fx.Sputter.dark else Fx.Colors.cream)
		end
	end
	turnOn(rig, "prize", info.prize)
	if seen and hurt then
		rig.boltTimer -= dt
		if rig.boltTimer <= 0 then
			rig.boltTimer = Fx.Sputter.boltGap * rng:NextNumber(0.7, 1.4)
			Effects.chips("gears", cf.Position, { Fx.Colors.brass }, 1, { velocity = -cf.LookVector * 8 + UP * 12, life = 0.8 })
		end
	end
	if seen and rig.bubbles then
		rig.bubbleTimer -= dt
		if rig.bubbleTimer <= 0 then
			rig.bubbleTimer = 0.13 / pick(Fx.Caps.amount)
			Effects.chips(
				"bubbles",
				cf.Position - cf.LookVector * 5,
				{ rig.bubbles[rng:NextInteger(1, #rig.bubbles)] },
				1,
				{ speed = 0.15, life = 0.85 }
			)
		end
	end

	-- the shimmer that says "you cannot hurt this one yet"
	if info.protected and seen then
		if not shell then
			shell = newPart("Shell")
			shell.Shape = Enum.PartType.Ball
			shell.Material = Enum.Material.ForceField
			shell.Size = Vector3.one * Fx.Protect.size
			shell.Color = teamColor(info.team):Lerp(WHITE, 0.45)
			shell.Transparency = Fx.Protect.clear
			shells[slot] = shell
		end
		shell.CFrame = cf
	elseif shell then
		shells[slot] = nil
		shell:Destroy()
		if seen then
			Effects.emit("spark", cf.Position, nil, teamColor(info.team):Lerp(WHITE, 0.4), 6)
		end
	end
end

-- The plane falling into its kit pieces ------------------------------------------------------------------------------------------

local sets: { [number]: PieceSet } = {}
local prebuildTimer = 0

local function dropWake(p: Piece)
	local w = p.wake
	if w then
		p.wake = nil
		w.emitter.Enabled = false
		w.free = clock + Fx.Emitters.wake.life[2]
	end
end

local function dropSet(slot: number)
	local set = sets[slot]
	if set then
		sets[slot] = nil
		for _, p in set.pieces do
			dropWake(p)
			p.model:Destroy()
		end
	end
end

local function buildSet(slot: number): PieceSet
	dropSet(slot)
	local info = slots[slot]
	local pieces: { Piece } = {}
	for name, model in PlaneModel.split(info.planeId, info.look, { detail = level() ~= "Low" }) do
		local root = model.PrimaryPart :: BasePart
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
		table.insert(pieces, {
			model = model,
			root = root,
			offset = root.CFrame,
			pos = Vector3.zero,
			vel = Vector3.zero,
			turn = CFrame.identity,
			axis = UP,
			spin = 0,
			rest = false,
			ends = 0,
			live = false,
			seed = false,
			wing = name == (if slot % 2 == 0 then "wingL" else "wingR"),
			wake = nil,
		})
	end
	local set: PieceSet = { key = info.key, pieces = pieces, live = false, age = 0, color = teamColor(info.team) }
	sets[slot] = set
	return set
end

local function endPiece(p: Piece)
	dropWake(p)
	p.live = false
	p.model.Parent = nil
end

-- Rings: two curved beams make a circle that opens towards the camera
type Ring = { a: Attachment, b: Attachment, beams: { Beam }, at: Vector3, wait: number, age: number, size: number }
local rings: { Ring } = {}

local function makeRings()
	for i = 1, Fx.Burst.ring.pool do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "RingA", "RingB"
		a.Parent, b.Parent = holder, holder
		local ring: Ring = { a = a, b = b, beams = {}, at = Vector3.zero, wait = 0, age = math.huge, size = 1 }
		for k = 1, 2 do
			local beam = Instance.new("Beam")
			beam.Name = "Ring"
			beam.Enabled = false
			beam.Attachment0, beam.Attachment1 = a, b
			beam.FaceCamera = true
			beam.Segments = 20
			beam.LightEmission = 0.35
			beam.LightInfluence = 0
			beam.Parent = holder
			ring.beams[k] = beam
		end
		rings[i] = ring
	end
end

local function openRing(at: Vector3, color: Color3, wait: number, size: number)
	local use = rings[1]
	for _, r in rings do
		if r.age > use.age then
			use = r
		end
	end
	use.at, use.wait, use.age, use.size = at, wait, 0, size
	for _, beam in use.beams do
		beam.Color = ColorSequence.new(color)
		beam.Enabled = false
	end
end

local function stepRings(dt: number)
	local R = Fx.Burst.ring
	for _, r in rings do
		if r.age == math.huge then
			continue
		end
		if r.wait > 0 then
			r.wait -= dt
			continue
		end
		local k = r.age / R.time
		r.age += dt
		if k >= 1 then
			r.age = math.huge
			for _, beam in r.beams do
				beam.Enabled = false
			end
			continue
		end
		local half = (R.from + (R.to - R.from) * (1 - (1 - k) ^ 4)) / 2 * r.size -- most of it in the first fifth of a second
		local back = eye - r.at
		-- X of the attachments is how a beam leaves them: straight up the screen, so that each beam is half a circle
		local face = if back.Magnitude > 1 and math.abs(back.Unit.Y) < 0.98 then CFrame.lookAt(r.at, eye) else CFrame.new(r.at)
		local stand = CFrame.Angles(0, 0, math.pi / 2)
		r.a.CFrame = face * CFrame.new(-half, 0, 0) * stand
		r.b.CFrame = face * CFrame.new(half, 0, 0) * stand
		for i, beam in r.beams do
			local bend = half * 4 / 3 * (if i == 1 then 1 else -1)
			beam.CurveSize0, beam.CurveSize1 = bend, -bend
			beam.Width0, beam.Width1 = R.thick * r.size, R.thick * r.size
			beam.Transparency = NumberSequence.new(R.clear + (1 - R.clear) * k * k)
			beam.Enabled = true
		end
	end
end

local function cotton(at: Vector3, color: Color3, size: number)
	local P = Fx.Burst.puffs
	local n = if level() == "Low" then P.low else P
	local whole = pick(Fx.Caps.amount) -- emit scales; these numbers are already per level
	Effects.emit("cotton", at, nil, Fx.Colors.cream, n.cotton / whole, true, size)
	Effects.emit("core", at, nil, color, n.core / whole, true, size)
end

function Effects.burst(slot: number, position: Vector3, velocity: Vector3, by: number?)
	if not isSlot(slot) or not isVector(position) then
		return
	end
	local vel = if isVector(velocity) then velocity else Vector3.zero
	local B = Fx.Burst
	local color = teamColor(slots[slot].team)
	local myKill = by ~= nil and by == me() and by ~= slot
	local mineToSee = slot == me() or myKill
	if ctx.Parachutes then
		ctx.Parachutes.drop(slot, position, vel)
	end
	if near(position, true) then
		-- as large on the screen from across the room as from close by
		local wide = math.min(across(position, B.least), B.farthest)
		local size = math.max(1, wide * B.ring.wider / B.ring.to)
		if mayFlash() then
			Effects.pop(position, math.max(B.flash.radius, wide / 2), WHITE, B.flash.time, true, B.flash.hold)
			glow(position, B.flash.light, B.flash.color)
		end
		openRing(position, if myKill then Fx.Colors.gold else Fx.Colors.cream, 0, size)
		if myKill then
			openRing(position, Fx.Colors.gold, B.ring.second, size)
		end
		after(B.puffs.after, function()
			cotton(position + vel * B.puffs.after * 0.5, color, size)
		end)
	end
	if myKill then
		-- your own: golden, and it keeps falling for a moment
		Effects.emit("spark", position, nil, Fx.Colors.gold, B.own.sparks, true)
		Effects.emit("glitter", position, nil, Fx.Colors.gold, B.own.glitter, true)
	end
	local many = B.chips * (if myKill then B.own.chips else 1)
	Effects.emit("spark", position, nil, color:Lerp(WHITE, 0.3), 14, true)

	-- the owner's look, and the shooter's flourish on top
	local style, colors = burstLook(slot)
	local options: ChipOptions = { velocity = vel * 0.4, important = mineToSee }
	Effects.chips(style, position, colors, many, options)
	if by and by ~= slot and isSlot(by) then
		local theirs, theirColors = burstLook(by)
		Effects.chips(theirs, position, theirColors, many, options)
		if theirs == "stars" or theirs == "sparks" then
			Effects.emit("glitter", position, nil, theirColors[1], 12, mineToSee)
		end
	end

	local running = 0
	for _, set in sets do
		if set.live then
			running += 1
		end
	end
	if not near(position, true) or (running >= pick(Fx.Caps.bursts) and not mineToSee) then
		return
	end
	local set = sets[slot]
	if not set or set.key ~= slots[slot].key then
		set = buildSet(slot)
	end
	local from = pose(slot)
	local turn = if from
		then from.Rotation
		elseif vel.Magnitude > 1 and math.abs(vel.Unit.Y) < 0.98 then CFrame.lookAt(Vector3.zero, vel)
		else CFrame.identity
	local plane = turn + position
	set.live, set.age = true, 0
	for i, p in set.pieces do
		local at = plane * p.offset
		local out = at.Position - position
		out = if out.Magnitude > 0.1 then out.Unit else randomUnit()
		p.pos = at.Position
		p.turn = at.Rotation
		p.vel = vel * B.keep + (out + randomUnit() * 0.5) * B.out + UP * B.up * rng:NextNumber(0.5, 1.2)
		p.axis = randomUnit()
		p.spin = B.spin * rng:NextNumber(0.5, 1.3)
		p.rest = false
		p.ends = B.life - B.poofGap * (#set.pieces - i)
		p.live = true
		p.seed = p.wing
		if p.seed then
			p.axis, p.spin = UP, B.seed.spin
			p.turn = CFrame.Angles(0, 0, B.seed.lean)
		end
		dropWake(p)
		for _, w in rigs.wake.list do
			if w.free <= clock and near(position) then
				w.free = math.huge
				w.mount.CFrame = CFrame.new(p.pos)
				w.emitter.Rate = B.wake.rate * pick(Fx.Caps.amount)
				w.emitter.Color = ColorSequence.new(Fx.Colors.cream)
				w.emitter.Enabled = true
				p.wake = w
				break
			end
		end
		p.root.CFrame = at
		p.model.Parent = folder
	end
end

local function stepBursts(dt: number)
	local B = Fx.Burst
	local walls = level() ~= "Low" and house ~= nil
	for _, set in sets do
		if not set.live then
			continue
		end
		set.age += dt
		local any = false
		for _, p in set.pieces do
			if not p.live then
				continue
			end
			if set.age >= p.ends then
				Effects.emit("puff", p.pos, nil, Fx.Colors.cream, 2)
				endPiece(p)
				continue
			end
			any = true
			if p.wake and (p.rest or set.age >= B.wake.time) then
				dropWake(p)
			end
			if p.rest then
				continue
			end
			if p.seed then
				p.vel = p.vel * math.exp(-B.seed.drag * dt) - UP * B.seed.gravity * dt
			else
				p.vel -= UP * B.gravity * dt
			end
			local step = p.vel * dt
			local normal: Vector3? = nil
			if walls and step.Magnitude > 0.001 then
				local hit = workspace:Raycast(p.pos, step + step.Unit * B.radius, params)
				if hit then
					normal = hit.Normal
					p.pos = hit.Position + hit.Normal * B.radius
				end
			end
			if not normal then
				p.pos += step
				if p.pos.Y < B.radius then
					normal = UP
					p.pos = v3(p.pos.X, B.radius, p.pos.Z)
				end
			end
			if normal then
				local into = p.vel:Dot(normal)
				if into < 0 then
					p.vel = (p.vel - normal * into) * B.slide - normal * into * B.bounce
				end
				p.seed = p.seed and normal.Y < 0.6
				p.spin *= 0.7
				p.axis = if p.seed then UP else randomUnit()
				if normal.Y > 0.6 and p.vel.Magnitude < 7 then
					p.rest = true
				end
			end
			p.turn = CFrame.fromAxisAngle(p.axis, p.spin * dt) * p.turn
			p.root.CFrame = p.turn + p.pos
			if p.wake then
				p.wake.mount.CFrame = CFrame.new(p.pos)
			end
		end
		set.live = any
	end
end

local function stopBurst(slot: number)
	local set = sets[slot]
	if set and set.live then
		for _, p in set.pieces do
			if p.live then
				endPiece(p)
			end
		end
		set.live = false
	end
end

-- Builds the next plane's pieces while nothing is happening, so a shoot-down never stutters.
local function prebuild(dt: number)
	prebuildTimer -= dt
	if prebuildTimer > 0 then
		return
	end
	prebuildTimer = Fx.Burst.prebuild
	for slot, info in slots do
		local set = sets[slot]
		if info.folder and info.alive and (not set or (set.key ~= info.key and not set.live)) then
			buildSet(slot)
			return
		end
	end
end

-- Shots ------------------------------------------------------------------------------------------------------------------------------

function Effects.kick(amount: number)
	local shake = if ctx and ctx.Quality then ctx.Quality.shake() else 1
	local camera = ctx and ctx.CameraRig
	if shake > 0 and camera and camera.kick then
		camera.kick(amount * shake)
	end
end

function Effects.muzzle(slot: number, weapon: string, origin: Vector3?, dir: Vector3?)
	if weapon == "cork" or OpRules.weapon(weapon) then
		-- from a toy, not a plane: a fat ring of smoke you can see coming
		if isVector(origin) then
			local at = origin :: Vector3
			Effects.pop(at, 2.6, Fx.Colors.cream, 0.14)
			Effects.emit("puff", at, dir, Fx.Colors.cream, 5)
		end
		return
	end
	if not isSlot(slot) then
		return
	end
	local rig = planeRigs[slot]
	local mine = slot == me()
	local at = origin
	if rig and #rig.muzzles > 0 then
		rig.side = rig.side % #rig.muzzles + 1
		rig.muzzles[rig.side]:Emit(if mine then Fx.Muzzle.sparks + 1 else Fx.Muzzle.sparks)
	elseif origin then
		Effects.emit("spark", origin, dir, Fx.Colors.cream, Fx.Muzzle.sparks)
	end
	if weapon ~= "pellet" and at then
		-- specials leave with a cork-pop
		Effects.emit("puff", at, dir, Fx.Colors.cream, 5, mine)
		Effects.pop(at, 1.6, Fx.Colors.pickup[weapon] or Fx.Colors.cream, 0.12, mine)
	end
end

function Effects.blast(weapon: string, position: Vector3, team: number?)
	local def = Fx.Blast[weapon]
	if not def or not isVector(position) then
		return
	end
	local color = teamColor(team)
	local colors = { color, Fx.BlastColors[1], color:Lerp(WHITE, 0.5) }
	if weapon == "firework" then
		colors = table.clone(Fx.BlastColors)
		table.insert(colors, color)
		Effects.pop(position, 8, WHITE, 0.2, true)
	end
	Effects.pop(position, def.radius, color:Lerp(WHITE, 0.35), 0.18 + def.radius / 130, true)
	Effects.chips(def.style, position, colors, def.chips, { speed = math.max(1, def.radius / 24), important = weapon == "firework" })
	Effects.emit("spark", position, nil, Fx.BlastColors[1], def.sparks, true)
	Effects.emit("puff", position, nil, Fx.Colors.cream, 8)
	if def.glitter > 0 then
		Effects.emit("glitter", position, nil, colors[2], def.glitter, true)
	end
	if def.light > 0 then
		glow(position, def.light, colors[1])
	end
	local distance = (position - eye).Magnitude
	if distance < Fx.Kick.blastRange and Fx.Blast[weapon].light > 0 then
		Effects.kick(Fx.Kick.blast * (1 - distance / Fx.Kick.blastRange))
	end
end

function Effects.impact(weapon: string, position: Vector3, normal: Vector3?, team: number?, hit: any)
	if not isVector(position) then
		return
	end
	local color = teamColor(team)
	if normal and not isVector(normal) then
		normal = nil
	end
	if weapon == "cork" or OpRules.weapon(weapon) then
		-- bonk: stars round your head when it lands on a plane, a hop of dust when it does not
		if hit then
			Effects.chips("stars", position, { Fx.Colors.gold, WHITE }, 4, { speed = 0.45, life = 0.7, important = hit == me() })
			Effects.pop(position, 2.6, Fx.Colors.cream, 0.12, hit == me())
		else
			Effects.emit("puff", position, normal, Fx.Colors.cream, 3)
		end
	elseif Fx.Blast[weapon] then
		if normal and not hit then
			Effects.splat(position, normal, Fx.Splat.paint[team or 0] or color, 5)
		end
		Effects.blast(weapon, position, team)
	elseif hit then
		Effects.emit("spray", position, normal, color, 4) -- small until the server's `Hit` confirms it
	elseif normal then
		Effects.splat(position, normal, Fx.Splat.paint[team or 0] or color)
		Effects.emit("spray", position, normal, color, Fx.Impact.spray)
	end
end

-- Each projectile part gets its dressing once; Shots pools the parts.
local DRESS: { [string]: { emitter: string, rate: number, color: Color3?, trail: number } } = {
	pellet = { emitter = "", rate = 0, trail = 0.5 },
	band = { emitter = "", rate = 0, trail = 0.35 },
	rocket = { emitter = "puff", rate = 26, color = Fx.Colors.cream, trail = 0.8 },
	marble = { emitter = "spark", rate = 8, trail = 0.6 },
	duck = { emitter = "puff", rate = 14, color = Color3.fromRGB(190, 236, 255), trail = 0.9 },
	swarm = { emitter = "", rate = 0, trail = 0.45 },
	lolly = { emitter = "glitter", rate = 18, color = Color3.fromRGB(190, 240, 255), trail = 0.9 },
	party = { emitter = "glitter", rate = 20, color = Color3.fromRGB(255, 110, 170), trail = 0.9 },
	popper = { emitter = "", rate = 0, trail = 0.6 },
	pickle = { emitter = "puff", rate = 22, color = Color3.fromRGB(150, 210, 92), trail = 1.8 },
	cork = { emitter = "", rate = 0, trail = 0.9 },
	soap = { emitter = "", rate = 0, trail = 1.4 },
	sponge = { emitter = "", rate = 0, trail = 1.8 },
	bubbles = { emitter = "glitter", rate = 8, color = Color3.fromRGB(206, 240, 255), trail = 1 },
	bones = { emitter = "", rate = 0, trail = 1.6 },
	springs = { emitter = "spark", rate = 6, trail = 1 },
	firework = { emitter = "glitter", rate = 34, color = Fx.Colors.gold, trail = 1.2 },
}
function Effects.dress(part: BasePart, weapon: string, team: number?, on: boolean)
	local def = DRESS[weapon]
	if not def then
		return
	end
	local a = part:FindFirstChild("FxA")
	if not a then
		if not on then
			return
		end
		local top = Instance.new("Attachment")
		top.Name = "FxA"
		top.Position = v3(0, def.trail / 2, 0)
		top.Parent = part
		local bottom = Instance.new("Attachment")
		bottom.Name = "FxB"
		bottom.Position = v3(0, -def.trail / 2, 0)
		bottom.Parent = part
		local t = Instance.new("Trail")
		t.Name = "FxTrail"
		t.Attachment0, t.Attachment1 = top, bottom
		t.Lifetime = if weapon == "pellet" then 0.06 else 0.2
		t.FaceCamera = true
		t.LightEmission = 0.4
		t.Transparency = NumberSequence.new(0.2, 1)
		t.WidthScale = NumberSequence.new(1, 0)
		t.Parent = part
		if def.emitter ~= "" then
			local e = makeEmitter(Fx.Emitters[def.emitter], top)
			e.Speed = NumberRange.new(0, 4)
		end
		a = top
	end
	local color = teamColor(team)
	local t = part:FindFirstChild("FxTrail")
	if t and t:IsA("Trail") then
		if on then
			t:Clear()
			t.Color = ColorSequence.new(color:Lerp(WHITE, 0.4), color)
		end
		t.Enabled = on
	end
	local e = (a :: Instance):FindFirstChild("Fx")
	if e and e:IsA("ParticleEmitter") then
		if on then
			e.Color = ColorSequence.new(def.color or color)
			e.Rate = def.rate * pick(Fx.Caps.amount)
		end
		e.Enabled = on
	end
end

-- Rooms: each home's lamps burn in its team's colour, the Hallway's in their own ------------------------------------------------------

local phase = ""
local homeRooms: { [string]: RoomState } = {}
Layout.onChange(function()
	table.clear(homeRooms)
	for _, room in Layout.Rooms do
		homeRooms[room.id] = { id = room.id, min = room.min, max = room.max, team = 0, items = {} }
	end
end)

local function lampOf(room: RoomState, item: RoomItem)
	local lit = Fx.Colors.lit[room.team]
	if lit then
		item.inst.Color = if item.light then lit:Lerp(WHITE, Fx.Home.pale) else item.color:Lerp(lit, Fx.Home.glass)
	else
		item.inst.Color = item.color
	end
end

local function readHomes()
	local red = state and state:GetAttribute("RedHome")
	if type(red) ~= "string" or not homeRooms[red] then
		return
	end
	for id, room in homeRooms do
		local team = if id == red then 1 elseif TargetRules.spot(2).room == id then 2 else 0
		if team ~= room.team then
			room.team = team
			for _, item in room.items do
				lampOf(room, item)
			end
		end
	end
end

local function addHouse(d: Instance)
	local id = d:GetAttribute("RoomLight")
	local room = if type(id) == "string" then homeRooms[id] else nil
	if not room or not (d:IsA("Light") or d:IsA("BasePart")) then
		return
	end
	local inst = d :: any
	local item: RoomItem = { inst = inst, light = d:IsA("Light"), color = inst.Color }
	table.insert(room.items, item)
	if room.team ~= 0 then
		lampOf(room, item)
	end
end

-- The mood of the room you are in, and of the finale ---------------------------------------------------------------------------------------

local ambient = Fx.Quality.ambient.Medium
local function light(c: Color3): number
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end
local grade: ColorCorrectionEffect? = nil
local gradeNow = 0

local function apart(a: Color3, b: Color3): number
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
end

local function stepMood(dt: number)
	local base = Stage.tone(Fx.Quality.ambient, level(), Stage.dim(level()).ambient)
	local want = base
	for _, room in homeRooms do
		if eye.X >= room.min.X and eye.X <= room.max.X and eye.Z >= room.min.Z and eye.Z <= room.max.Z then
			local tint = Fx.Colors.ambient[room.team]
			if tint then
				local k = math.min(1, light(base) / math.max(light(tint), 0.01)) -- never brighter than the room
				local even = Color3.new(tint.R * k, tint.G * k, tint.B * k)
				want = base:Lerp(even, Fx.Home.ambientMix)
			end
			break
		end
	end
	if ambient ~= want then
		ambient = ambient:Lerp(want, math.min(1, dt * Fx.Home.ambientSpeed))
		if apart(ambient, want) < 0.004 then
			ambient = want
		end
		if apart(ambient, Lighting.Ambient) > 0.008 or ambient == want then
			Lighting.Ambient = ambient
		end
	end
	local goal = if phase == "Finale" then 1 else 0
	if grade and gradeNow ~= goal then
		local move = dt / Fx.Finale.seconds
		gradeNow = if goal > gradeNow then math.min(goal, gradeNow + move) else math.max(goal, gradeNow - move)
		grade.TintColor = WHITE:Lerp(Fx.Finale.tint, gradeNow)
		grade.Saturation = Fx.Finale.saturation * gradeNow
		grade.Contrast = Fx.Finale.contrast * gradeNow
		grade.Enabled = gradeNow > 0
	end
end

-- Winning ------------------------------------------------------------------------------------------------------------------------------------

local confettiLeft, confettiOwed = 0, 0
local confettiColors: Colors = {}

local function startConfetti(winner: any)
	confettiColors = { Fx.Colors.gold, WHITE }
	if winner == 1 or winner == 2 then
		-- mostly the winner's colour
		local c = teamColor(winner)
		confettiColors = { c, c, Fx.Colors.gold, c:Lerp(WHITE, 0.45), WHITE }
	else
		table.insert(confettiColors, teamColor(1))
		table.insert(confettiColors, teamColor(2))
	end
	confettiLeft, confettiOwed = Fx.Confetti.seconds, 0
end

local function stepConfetti(dt: number)
	if confettiLeft <= 0 then
		return
	end
	confettiLeft -= dt
	confettiOwed += dt * Fx.Confetti.rate * pick(Fx.Caps.amount)
	local camera = workspace.CurrentCamera
	while confettiOwed >= 1 and camera do
		confettiOwed -= 1
		local C = Fx.Confetti
		local at = camera.CFrame * CFrame.new((rng:NextNumber() - 0.5) * C.width, C.above, -C.ahead * rng:NextNumber(0.6, 1.4))
		Effects.chips(
			"confetti",
			at.Position,
			{ confettiColors[rng:NextInteger(1, #confettiColors)] },
			1,
			{ dir = -UP, spread = 0.4, speed = 0.3, life = 3.2, important = true }
		)
	end
end

-- Batteries: Things draws them; the glow round a bundle, its glints and the bits that fly to whoever takes it are here ---------------------------

local drops: { [string]: Drop } = {}
local halos: { Part } = {} -- made when needed, kept
local idleHalos: { Part } = {}

local function endDrop(id: string)
	local drop = drops[id]
	if drop then
		drops[id] = nil
		drop.halo.CFrame = PARK
		table.insert(idleHalos, drop.halo)
	end
end

local function startDrop(id: string, position: Vector3, rises: number, age: number)
	endDrop(id)
	if age >= Batteries.life then
		return
	end
	local halo = table.remove(idleHalos)
	if not halo then
		if #halos >= Batteries.maxInWorld then
			return
		end
		halo = newPart("Halo")
		halo.Shape = Enum.PartType.Ball
		halo.Material = Enum.Material.Neon
		halo.Color = Fx.Battery.color
		halo.Transparency = Fx.Battery.clear
		table.insert(halos, halo)
	end
	drops[id] = { halo = halo :: Part, position = position, rises = rises, age = age, glint = 0 }
end

local function stepDrops(dt: number)
	local B = Fx.Battery
	local slot = me()
	local mine = if slot and slots[slot] and slots[slot].alive then pose(slot) else nil
	local lean = Batteries.radius + 14
	for id, drop in drops do
		drop.age += dt
		if drop.age > Batteries.life then
			Effects.emit("puff", drop.position, nil, Fx.Colors.cream, 4)
			endDrop(id)
			continue
		end
		-- the same way up, bob and lean as the batteries inside it (Things.drawBundles)
		local rise = math.min(drop.age / 0.35, 1)
		local at = drop.position + UP * (math.sin(drop.age * 3) * 0.6 - drop.rises * (1 - rise) ^ 2)
		if mine then
			local to = mine.Position - at
			if to.Magnitude < lean then
				at += to * 0.4 * (1 - to.Magnitude / lean)
			end
		end
		local shown = drop.age < Batteries.life - 2.5 and near(at)
		local clear: ((Vector3) -> number)? = ctx.CameraRig and ctx.CameraRig.clear
		local share = if clear then clear(at) else 1
		shown = shown and share > 0.02
		drop.halo.Transparency = 1 - (1 - B.clear) * share
		drop.halo.CFrame = if shown then CFrame.new(at) else PARK
		drop.halo.Size = Vector3.one * B.halo * (1 + 0.14 * math.sin(drop.age * B.pulse))
		drop.glint -= dt
		if drop.glint <= 0 then
			drop.glint = B.glint
			if share > 0.5 then
				Effects.emit("spark", at, nil, Fx.Colors.gold, 4)
			end
		end
	end
end

-- POWER UP: a swirl of batteries dives into the plane, a held breath, and it goes POP -----------------------------------------------------

local powered: { [number]: { power: number, at: number } } = {}

function Effects.powerUp(slot: number, power: number)
	if not isSlot(slot) or type(power) ~= "number" or power ~= power or power < 2 then
		return
	end
	local last = powered[slot]
	if last and last.power == power and clock - last.at < 2 then
		return -- the event and the caller both said so
	end
	powered[slot] = { power = power, at = clock }
	local cf = pose(slot)
	if not cf then
		return
	end
	local P = Fx.PowerUp
	local step = math.clamp(math.floor(power) - 1, 1, #P.stars)
	local mine = slot == me()
	for i = 1, 3 do
		local a = i / 3 * TAU
		local from = cf.Position + (cf.RightVector * math.cos(a) + cf.UpVector * math.sin(a)) * 13 + cf.LookVector * 22
		Effects.chips("gears", from, Fx.Battery.colors, P.batteries / 3, { home = slot, important = mine, speed = 0.5 })
	end
	after(P.after, function()
		local now = pose(slot)
		if not now or not slots[slot].alive then
			return
		end
		Effects.pop(now.Position, P.pop[step], P.color, 0.24, mine)
		Effects.pop(now.Position, P.pop[step] * 0.5, WHITE, 0.14, mine)
		local along = now.LookVector * 48
		-- a wheel of stars that flies on with you
		local n = math.max(3, scaled(P.stars[step]))
		for k = 1, n do
			local a = k / n * TAU
			local dir = now.RightVector * math.cos(a) + now.UpVector * math.sin(a)
			Effects.chips("stars", now.Position + dir * 3, { if k % 2 == 0 then P.color else P.spark }, 1, {
				dir = dir,
				spread = 0,
				velocity = along,
				speed = 0.8,
				important = mine,
			})
		end
		Effects.emit("glitter", now.Position, nil, P.color, P.glitter[step], mine)
		if mine then
			Effects.kick(P.kick)
		end
	end)
	if power >= 5 then
		-- the key goes on: two extra clicks
		for i = 1, 2 do
			after(P.after + i * 0.22, function()
				local now = pose(slot)
				if now then
					Effects.pop(now.Position + now.UpVector * 4, 4 + i * 2, Fx.Colors.gold, 0.2, mine)
					Effects.chips(
						"sparks",
						now.Position + now.UpVector * 4,
						{ Fx.Colors.gold },
						8,
						{ velocity = now.LookVector * 48, important = mine }
					)
				end
			end)
		end
	end
end

-- The ribbon between two wingmates -----------------------------------------------------------------------------------------------------------

local ribbons: { Ribbon } = {}

local function makeRibbons()
	for _ = 1, Fx.Wingmates.pairs do
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Name, to.Name = "RibbonA", "RibbonB"
		from.Parent, to.Parent = holder, holder
		local beam = Instance.new("Beam")
		beam.Name = "Wingmates"
		beam.Enabled = false
		beam.Attachment0, beam.Attachment1 = from, to
		beam.FaceCamera = true
		beam.Segments = 16
		beam.LightEmission = 0.7
		beam.LightInfluence = 0
		beam.Parent = holder
		table.insert(ribbons, { a = 0, b = 0, left = 0, beam = beam, from = from, to = to })
	end
end

function Effects.ribbon(a: number, b: number)
	if not isSlot(a) or not isSlot(b) or a == b then
		return
	end
	local use: Ribbon? = nil
	for _, r in ribbons do
		if r.left > 0 and ((r.a == a and r.b == b) or (r.a == b and r.b == a)) then
			use = r -- both of them get the news: one ribbon
			break
		elseif not use or r.left < use.left then
			use = r
		end
	end
	if use then
		use.a, use.b, use.left = a, b, Fx.Wingmates.seconds
		use.beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, teamColor(slots[a].team):Lerp(WHITE, 0.35)),
			ColorSequenceKeypoint.new(0.5, Fx.Colors.gold),
			ColorSequenceKeypoint.new(1, teamColor(slots[b].team):Lerp(WHITE, 0.35)),
		})
	end
end

local function stepRibbons(dt: number)
	local W = Fx.Wingmates
	for _, r in ribbons do
		if r.left <= 0 then
			continue
		end
		r.left -= dt
		local a, b = pose(r.a), pose(r.b)
		if
			r.left <= 0
			or not a
			or not b
			or not slots[r.a].alive
			or not slots[r.b].alive
			or (a.Position - b.Position).Magnitude > W.reach
		then
			r.left = 0
			r.beam.Enabled = false
			continue
		end
		r.from.CFrame, r.to.CFrame = CFrame.new(a.Position), CFrame.new(b.Position)
		local k = math.min(1, r.left / 0.5, (W.seconds - r.left) / 0.2 + 0.05)
		local wave = math.sin(clock * 5) * W.sag
		-- its ends pull along X; a gentle wave through the middle
		r.from.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		r.to.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		r.beam.CurveSize0, r.beam.CurveSize1 = wave, wave
		r.beam.Width0, r.beam.Width1 = W.width * k, W.width * k
		r.beam.Transparency = NumberSequence.new(1 - 0.8 * k)
		r.beam.Enabled = true
	end
end

-- Events ------------------------------------------------------------------------------------------------------------------------------------------

local ON: { [string]: (any) -> () } = {}

local function paintOf(slot: number): Color3
	local paint = cosmetics[slots[slot].look.paint] or cosmetics[Kits.Defaults.Paint]
	return paint.main or teamColor(slots[slot].team)
end

-- The pop and the one plastic chip of a hit that counted
local function struck(at: Vector3, tint: Color3, chip: Color3, push: Vector3?)
	local H = Fx.Hit
	local back = eye - at
	back = if back.Magnitude > 1 then back.Unit else UP
	Effects.pop(at, math.max(H.flash, across(at, H.least) / 2), if mayFlash() then WHITE else tint:Lerp(WHITE, 0.3), H.pop, true, 0.4)
	Effects.emit("spray", at, back, tint, H.spray, true)
	Effects.emit("spark", at, back, WHITE, H.sparks, true)
	Effects.chips("bricks", at, { chip }, 1, { dir = (back + UP).Unit, spread = 0.4, velocity = push, important = true })
end

-- Your own hit, landing
function Effects.hit(what: any, position: Vector3?)
	local slot = what
	if type(what) == "table" then
		slot, position = what.slot, what.pos
	end
	if not isSlot(slot) then
		return
	end
	local cf = pose(slot)
	local at: Vector3? = if isVector(position) then position elseif cf then cf.Position else nil
	if not at then
		return
	end
	local own = me()
	local color = teamColor(if own and slots[own] then slots[own].team else 3 - slots[slot].team)
	flashWhite(slot, true)
	struck(at, color, paintOf(slot), if cf then cf.LookVector * 30 else nil)
end

function ON.Hit(data)
	local by, slot = data.by, data.slot
	if not isSlot(slot) then
		return
	end
	local cf = pose(slot)
	local at: Vector3? = if isVector(data.pos) then data.pos elseif cf then cf.Position else nil
	if not at then
		return
	end
	local own = me()
	local mine = isSlot(by) and by == own and by ~= slot
	if not mine then -- yours wait for the tracer: Shots calls Effects.hit
		Effects.emit("spray", at, nil, teamColor(if isSlot(by) then slots[by].team else 0), Fx.Impact.spray)
	end
	if slot == own then
		flashWhite(slot)
		-- bits of your own plane fly off, and a puff in the colour of who did it
		local tint = if isSlot(by) and by ~= slot then teamColor(slots[by].team) else Fx.Colors.cream
		Effects.pop(at, Fx.Hit.flash * 0.7, tint, 0.14, true)
		Effects.emit("puff", at, UP, tint:Lerp(WHITE, 0.5), Fx.Hurt.puffs, true)
		Effects.chips("bricks", at, { paintOf(slot), WHITE }, Fx.Hurt.chips, {
			dir = UP,
			spread = 0.6,
			velocity = if cf then cf.LookVector * 30 else nil,
			important = true,
		})
		Effects.kick(if (tonumber(data.damage) or 0) >= Fx.Kick.bigHit then Fx.Kick.bigHitTaken else Fx.Kick.hitTaken)
	end
end

local lastDown: { [number]: Vector3 } = {}

function ON.Down(data)
	if not isSlot(data.slot) then
		return
	end
	readSlot(data.slot)
	slots[data.slot].alive = false
	local cf = pose(data.slot)
	local at = if isVector(data.pos) then data.pos elseif cf then cf.Position else nil
	if at and not data.late then
		lastDown[data.slot] = at
		Effects.burst(data.slot, at, if isVector(data.vel) then data.vel else Vector3.zero, if isSlot(data.by) then data.by else nil)
	end
	if data.late then
		return
	elseif data.slot == me() then
		Effects.kick(Fx.Kick.down)
	elseif isSlot(data.by) and data.by == me() then
		Effects.kick(Fx.Kick.ownDown)
	end
end

function ON.Spawn(data)
	if not isSlot(data.slot) then
		return
	end
	readSlot(data.slot)
	clearTrails(data.slot)
	stopBurst(data.slot)
	if typeof(data.cf) == "CFrame" and isVector(data.cf.Position) then
		local color = teamColor(slots[data.slot].team):Lerp(WHITE, 0.4)
		local mine = data.slot == me()
		Effects.emit("glitter", data.cf.Position, data.cf.LookVector, color, Fx.Spawn.glitter, mine)
		Effects.emit("puff", data.cf.Position - data.cf.LookVector * 4, -data.cf.LookVector, Fx.Colors.cream, Fx.Spawn.puffs, mine)
	end
end

function ON.Pickup(data)
	if not isSlot(data.slot) then
		return
	end
	local at: Vector3? = nil
	local bonus = false
	for _, spot in Layout.Pickups do
		if spot.id == data.id then
			at = spot.position
			bonus = (spot :: any).bonus == true
		end
	end
	local cf = pose(data.slot)
	local from = at or (cf and cf.Position)
	if from then
		local color = Fx.Colors.pickup[data.kind] or Fx.Colors.gold
		local mine = data.slot == me()
		Effects.chips("gears", from, { color, WHITE }, Fx.Collect.chips, { home = data.slot, important = mine })
		Effects.emit("spark", from, nil, color, Fx.Collect.sparks, mine)
		Effects.pop(from, 4, if bonus then Fx.Colors.gold else color, 0.18, mine)
		if bonus then
			Effects.emit("glitter", from, nil, Fx.Colors.gold, Fx.Bonus.taken, mine)
		end
	end
end

function ON.Drop(data)
	if data.id ~= nil and isVector(data.pos) and type(data.batteries) == "number" then
		local rises = if type(data.team) == "number" and data.team ~= 0 then 0 else Batteries.pop
		startDrop(tostring(data.id), data.pos, rises, math.max(0, tonumber(data.age) or 0))
	end
end

function ON.DropTaken(data)
	local id = tostring(data.id)
	local drop = drops[id]
	if drop then
		if isSlot(data.slot) then
			local B = Fx.Battery
			local count = math.clamp((tonumber(data.batteries) or 1) * B.perBattery, 4, B.most)
			local mine = data.slot == me()
			Effects.chips("gears", drop.position, B.colors, count, { home = data.slot, important = mine })
			Effects.pop(drop.position, 4.5, B.color, 0.18, mine)
		end
		Effects.emit("spark", drop.position, nil, Fx.Colors.gold, Fx.Collect.sparks)
		endDrop(id)
	end
end

function ON.PowerUp(data)
	if isSlot(data.slot) and not data.late then
		Effects.powerUp(data.slot, tonumber(data.power) or 0)
	end
end

function ON.BaseDown(data)
	if not data.late and (data.team == 1 or data.team == 2) then
		Reactions.knockOut(data.team)
	end
end

function ON.Train(data)
	local cf = if data.state == "taken" and isSlot(data.slot) then pose(data.slot) else nil
	if cf then
		Effects.emit("glitter", cf.Position, nil, Fx.Colors.gold, 24, true)
		Effects.chips("stars", cf.Position, { Fx.Colors.gold, WHITE }, 14, { velocity = cf.LookVector * 40, important = true })
	end
end

function ON.Bounce(data)
	if not isVector(data.pos) then
		return
	end
	local mine = isSlot(data.slot) and data.slot == me()
	Effects.emit("spark", data.pos, nil, Fx.Colors.gold, 8, mine)
	Effects.emit("puff", data.pos, nil, Fx.Colors.cream, 3)
	if mine then
		Effects.kick(Fx.Kick.bounce)
	end
end

function ON.Streak(data)
	local count = tonumber(data.count) or 0
	local stars = Fx.Streak[count]
	local cf = if isSlot(data.slot) then pose(data.slot) else nil
	if stars and cf then
		local mine = data.slot == me()
		-- a crown of stars opening around the plane
		Effects.chips(
			"stars",
			cf.Position,
			{ Fx.Colors.gold, WHITE, teamColor(slots[data.slot].team) },
			stars,
			{ velocity = cf.LookVector * 55, important = mine }
		)
		Effects.emit("glitter", cf.Position, nil, Fx.Colors.gold, stars, mine)
	end
end

function ON.Results(data)
	if data.late then
		return
	end
	-- after a knock-out the breakfast comes first, then the paper
	after(if data.ko == true then Fx.Ko.confettiAfter else 0, function()
		startConfetti(data.winner)
	end)
end

-- Moments: small, and no two alike
local MOMENT: { [string]: (slot: number, cf: CFrame, other: number?) -> () } = {}

function MOMENT.triple(slot, cf)
	-- three fans of stars, one after the other
	local M = Fx.Moment.triple
	for i = 0, M.fans - 1 do
		after(i * M.gap, function()
			local now = pose(slot) or cf
			local side = now.RightVector * (i - 1) + now.UpVector * 0.8
			Effects.chips("stars", now.Position, { Fx.Colors.gold, WHITE }, M.stars, {
				dir = side.Unit,
				spread = 0.28,
				velocity = now.LookVector * 50,
				important = slot == me(),
			})
		end)
	end
end

function MOMENT.storm(slot, cf)
	-- the toy box turns over: rings of bricks, marbles and stars around the plane
	local M = Fx.Moment.storm
	local styles = { "bricks", "marbles", "stars", "confetti", "marbles" }
	local mine = slot == me()
	for i = 0, M.rings - 1 do
		after(i * M.gap, function()
			local now = pose(slot) or cf
			for k = 1, scaled(M.toys) do
				local a = k / scaled(M.toys) * TAU + i
				local out = now.RightVector * math.cos(a) + now.UpVector * math.sin(a)
				Effects.chips(styles[i % #styles + 1], now.Position + out * 4, { Fx.BlastColors[(k + i) % #Fx.BlastColors + 1] }, 1, {
					dir = out,
					spread = 0.05,
					velocity = now.LookVector * 48,
					life = 1,
					important = mine,
				})
			end
		end)
	end
	Effects.emit("glitter", cf.Position, nil, Fx.Colors.gold, M.glitter, mine)
end

function MOMENT.payback(slot, cf, other)
	-- what they took flies back to you
	local M = Fx.Moment.payback
	local from = other and lastDown[other] or cf.Position + cf.LookVector * 60
	local color = teamColor(if other then slots[other].team else 3 - slots[slot].team)
	Effects.chips("stars", from, { color, Fx.Colors.gold }, M.chips, { home = slot, important = slot == me() })
	Effects.emit("spark", cf.Position, nil, color:Lerp(WHITE, 0.3), M.sparks, slot == me())
end

function MOMENT.slipped(slot, cf)
	-- the air you saved goes into the tank: rings of stars run into the tail, and the wings draw streaks
	local R = Fx.Reward
	local mine = slot == me()
	proudUntil[slot] = clock + R.streaks
	Effects.emit("glitter", cf.Position - cf.LookVector * 4, -cf.LookVector, Fx.Colors.gold, R.sparks, mine)
	for i = 0, R.rings - 1 do
		after(i * R.gap, function()
			local now = pose(slot) or cf
			for k = 1, scaled(R.stars) do
				local a = k / scaled(R.stars) * TAU + i
				local out = now.RightVector * math.cos(a) + now.UpVector * math.sin(a)
				Effects.chips("stars", now.Position - now.LookVector * 5 + out * R.out, { Fx.Colors.gold, Fx.Colors.air }, 1, {
					home = slot,
					velocity = now.LookVector * 40,
					important = mine,
				})
			end
		end)
	end
end

function ON.Moment(data)
	if not isSlot(data.slot) or data.late then
		return
	end
	local other = if isSlot(data.other) and data.other ~= data.slot then data.other else nil
	if data.kind == "wingmates" then
		if other then
			Effects.ribbon(data.slot, other)
		end
		return
	end
	local fn = if type(data.kind) == "string" then MOMENT[data.kind] else nil
	local cf = pose(data.slot)
	if fn and cf then
		fn(data.slot, cf, other)
	end
end

function ON.Secret(data)
	local slot = if isSlot(data.slot) then data.slot else me()
	local cf = if slot then pose(slot) else nil
	if not cf then
		return
	end
	local S = Fx.Secret
	local count, total = tonumber(data.count) or 0, tonumber(data.total) or 0
	local much = if total > 0 and count >= total then S.all else 1
	Effects.pop(cf.Position, S.pop, Fx.Colors.gold, 0.35, true)
	Effects.chips(
		"stars",
		cf.Position,
		{ Fx.Colors.gold, WHITE, Fx.Colors.gold },
		S.chips * much,
		{ velocity = cf.LookVector * 45, important = true }
	)
	Effects.emit("glitter", cf.Position, nil, Fx.Colors.gold, S.glitter * much, true)
end

-- Gold pickups glint in turn while they are there
local bonusSpots: { { id: string, at: Vector3 } } = {}
local bonusTimer, bonusTurn = 0, 0
Layout.onChange(function()
	table.clear(bonusSpots)
	bonusTurn = 0
	for _, spot in Layout.Pickups do
		if (spot :: any).bonus then
			table.insert(bonusSpots, { id = spot.id, at = spot.position })
		end
	end
end)
local function stepBonus(dt: number)
	bonusTimer -= dt
	if bonusTimer > 0 or #bonusSpots == 0 then
		return
	end
	bonusTimer = Fx.Bonus.gap
	local all = state and state:FindFirstChild("Pickups")
	for _ = 1, #bonusSpots do
		bonusTurn = bonusTurn % #bonusSpots + 1
		local spot = bonusSpots[bonusTurn]
		local seat = all and all:FindFirstChild(spot.id)
		if seat and seat:GetAttribute("Available") == true and (spot.at - eye).Magnitude < Fx.Bonus.reach then
			Effects.emit("glitter", spot.at, nil, Fx.Colors.gold, Fx.Bonus.glitter)
			return
		end
	end
end

-- The glass dome over the train's prize. RemotePlanes draws the wagon; here the dome is shown until
-- Train.OpensAt and then pop. Someone who joins later just finds it gone.
local prizeCar: Instance? = nil
local domePart: BasePart? = nil
local domeSeen: boolean? = nil -- what the model shows now; nil = not told yet
local domeShut = false
local domeLook = 0
local function findDome()
	local planes = workspace:FindFirstChild("Planes")
	local prize = planes and planes:FindFirstChild("prize")
	local dome = prize and prize:FindFirstChild("Dome")
	prizeCar, domeSeen = prize, nil
	domePart = if dome and dome:IsA("BasePart") then dome else nil
end

local function readDome()
	local train = state and state:FindFirstChild("Train")
	local active = train ~= nil and train:GetAttribute("Active") == true
	local opens = if train and active then train:GetAttribute("OpensAt") else nil
	local now = workspace:GetServerTimeNow()
	local shut = type(opens) == "number" and opens > 0 and now < opens
	if active and (not domePart or not domePart:IsDescendantOf(workspace)) and clock >= domeLook then
		domeLook = clock + 1
		findDome()
	end
	if prizeCar and domePart and domeSeen ~= shut then
		domeSeen = shut
		TrainModel.setDome({ prize = prizeCar } :: any, shut)
	end
	if domeShut and not shut and active then
		local at: Vector3? = if domePart then domePart.CFrame.Position else nil
		local started = train and train:GetAttribute("StartedAt")
		if not at and type(started) == "number" then
			at = TrainPath.prize(now - started)
		end
		if at then
			local D = Fx.Dome
			Effects.pop(at, D.pop, D.color, 0.2, true)
			Effects.chips("glass", at, { D.color, WHITE }, D.chips, { important = true })
			Effects.emit("glitter", at, nil, D.color, D.glitter, true)
		end
	end
	domeShut = shut
end

-- Things ------------------------------------------------------------------------------------------------------------------------------------------

function Effects.thingDown(n: number, target: Types.Target?, cf: CFrame, by: number?, how: string?)
	if type(n) == "number" and typeof(cf) == "CFrame" and isVector(cf.Position) then
		Reactions.down(n, target, cf, if isSlot(by) then by else nil, how)
	end
end

function Effects.thingHit(n: number, position: Vector3, damage: number, own: boolean?)
	if isVector(position) then
		local target = TargetRules.byNumber[n]
		if own and target then
			local slot = me()
			flashThing(n, position)
			local home = state and state:GetAttribute("RedHome")
			local theirs = teamColor(TargetRules.team(target, if type(home) == "string" then home else ""))
			struck(position, teamColor(if slot and slots[slot] then slots[slot].team else 0), theirs, nil)
		end
		Reactions.hit(n, position, tonumber(damage) or 0, own)
	end
end

function Effects.baseStage(team: number, stage: number)
	Reactions.stage(team, stage)
end

-- Team jobs (docs/MISSIONS.md 6) ----------------------------------------------------------------------------------------------------------------
-- State comes from MatchState.Job, so late joiners see who glows; the event only adds the moment. Payoffs has the endings.

local JOB = TargetRules.JOB -- 201 bomber, 202 toaster, 203 jar
type JobGlow = { part: Part, slot: number, at: Vector3?, gap: number }
local jobGlows: { JobGlow } = {} -- 1, 2: who carries Red's and Blue's grab; 3, 4: what hangs in the air for them
local glowing = 0
local jobOwner = 0
local jobKind: any = nil
local jobAt: Vector3? = nil -- where the job's thing was last seen
local jobEnded = { kind = "", at = -100 }
local ending: { kind: string, winner: number, from: Vector3? }? = nil

local function jobFolder(): Instance?
	return state and state:FindFirstChild("Job")
end

local function spotOf(kind: any): Vector3? -- where a job's thing is now
	local home = if jobOwner == 1 or jobOwner == 2 then TargetRules.spot(jobOwner) else nil
	local n = if kind == "bomber" then JOB + 1 elseif kind == "toaster" then JOB + 2 elseif kind == "jar" then JOB + 3 else 0
	local find: ((number) -> Model?)? = ctx.Things and ctx.Things.model
	local model = if n > 0 and find then find(n) else nil
	if model and model.Parent and model.PrimaryPart then
		return model.PrimaryPart.CFrame.Position
	end
	if kind == "bomber" and home then
		local job = jobFolder()
		local began = job and job:GetAttribute("StartsAt")
		local cf = if type(began) == "number" then TargetRules.bomber(home.room, workspace:GetServerTimeNow() - began) else nil
		return if cf then cf.Position else nil
	elseif kind == "toaster" and home then
		return home.toaster
	elseif kind == "jar" then
		return Layout.Jobs.hook
	elseif kind == "boats" then
		return Layout.Jobs.pool
	end
	return nil
end

local function readJob()
	local job = jobFolder()
	local kind = job and job:GetAttribute("Kind")
	local on = job ~= nil and job:GetAttribute("State") == "on" and kind ~= ""
	if kind ~= jobKind then
		-- also when a knock-out ends a job without a word
		jobKind = kind
		Payoffs.clear()
	end
	if job and on then
		local owner = job:GetAttribute("Owner")
		jobOwner = if type(owner) == "number" then owner else 0
		jobAt = spotOf(kind) or jobAt -- remembered for the end, when it is already gone
		local began, ends = job:GetAttribute("StartsAt"), job:GetAttribute("EndsAt")
		if kind == "toaster" and type(began) == "number" and type(ends) == "number" then
			Payoffs.toast(jobOwner, workspace:GetServerTimeNow() - began, ends - began)
		end
	end
	for i, g in jobGlows do
		local side = (i - 1) % 2 + 1
		g.slot, g.at = 0, nil
		if job and on then
			if i <= 2 then
				local by = job:GetAttribute("Carrier" .. side)
				g.slot = if type(by) == "number" and isSlot(by) and slots[by].alive then by else 0
			else
				local at = job:GetAttribute("At" .. side)
				g.at = if typeof(at) == "Vector3" and isVector(at) then at else nil
			end
		end
	end
end

local function stepJob(dt: number)
	local C = Fx.Carrier
	glowing = 0
	for _, g in jobGlows do
		local cf = if g.slot > 0 then pose(g.slot) else nil
		local at = if cf then cf.Position else g.at
		if not at or not near(at, true) then
			g.part.CFrame = PARK
			continue
		end
		glowing += 1
		jobAt = at
		local mine = g.slot > 0 and g.slot == me()
		local beat = 1 + 0.12 * math.sin(clock * C.pulse)
		g.part.CFrame = CFrame.new(at)
		g.part.Size = Vector3.one * (if cf then C.size else C.hang) * beat
		g.part.Color = if cf then teamColor(slots[g.slot].team):Lerp(Fx.Colors.gold, 0.45) else Fx.Colors.gold
		g.part.Transparency = if not cf then C.hangClear elseif mine then C.clear.own else C.clear.others
		g.gap -= dt
		if g.gap <= 0 then
			g.gap = (if cf then C.gap else C.gap * 4) / pick(Fx.Caps.amount)
			if cf then
				-- a trail of stars: the way to find a carrier is to follow it
				Effects.chips(
					"stars",
					at - cf.LookVector * 6,
					{ Fx.Colors.gold, g.part.Color },
					1,
					{ speed = 0.12, life = 1.1, important = true }
				)
			else
				Effects.emit("spark", at, nil, Fx.Colors.gold, 3)
			end
		end
	end
	local e = ending
	if e then
		ending = nil
		Effects.jobEnd(e.kind, e.winner, e.from, nil)
	end
end

-- `from`: where the job's thing was; `to`: the fort it happens to. Both can be left out. Told twice, shown once
function Effects.jobEnd(kind: string, winner: number, from: Vector3?, to: Vector3?)
	if type(kind) ~= "string" or (jobEnded.kind == kind and clock - jobEnded.at < Fx.Jobs.again) then
		return
	end
	jobEnded = { kind = kind, at = clock }
	ending = nil
	local start = if isVector(from) then from else spotOf(kind) or jobAt
	Payoffs.finish(kind, tonumber(winner) or 0, jobOwner, start, if isVector(to) then to else nil)
	jobAt = nil
end

local JOBS: { [string]: (data: any, kind: string, at: Vector3?) -> () } = {}

function JOBS.coming(_, _, at)
	jobAt = nil
	if at then
		Effects.emit("glitter", at, UP, Fx.Colors.gold, 20, true)
	end
end

function JOBS.start(_, _, at)
	if at then
		Effects.pop(at, 9, Fx.Colors.cream, 0.2, true)
		Effects.emit("puff", at, nil, Fx.Colors.cream, 12, true)
		Effects.chips("confetti", at, Fx.BlastColors, 16, { dir = UP, spread = 0.6, important = true })
	end
end

function JOBS.taken(data, _, at)
	local cf = if isSlot(data.slot) then pose(data.slot) else nil
	local where = if cf then cf.Position else at
	if where then
		local mine = data.slot == me()
		Effects.pop(where, Fx.Carrier.size / 2, Fx.Colors.gold, 0.2, true)
		Effects.chips(
			"stars",
			where,
			{ Fx.Colors.gold, WHITE },
			Fx.Carrier.stars,
			{ velocity = if cf then cf.LookVector * 40 else nil, important = true }
		)
		if mine then
			Effects.kick(Fx.PowerUp.kick)
		end
	end
end

function JOBS.dropped(_, _, at)
	if at then
		Effects.emit("puff", at, nil, Fx.Colors.cream, 10, true)
		Effects.chips("stars", at, { Fx.Colors.gold }, 6, { dir = UP, spread = 0.4, important = true })
	end
end

function JOBS.back(_, _, at) -- gone from where it hung; At1 and At2 already say where it is now
	local was = jobAt
	if was then
		Effects.pop(was, 5, WHITE, 0.16, true)
		Effects.emit("puff", was, UP, Fx.Colors.cream, 10, true)
	end
	if at then
		Effects.emit("glitter", at, nil, Fx.Colors.gold, 16, true)
	end
end

function JOBS.slice(data) -- one has landed
	Payoffs.splat(if data.owner == 1 or data.owner == 2 then 3 - data.owner else 3 - jobOwner)
end

JOBS["end"] = function(data, kind, at)
	-- one frame later: whoever calls jobEnd now, with better places, comes first
	ending = { kind = kind, winner = tonumber(data.winner) or 0, from = at }
end

function ON.Job(data)
	local run = JOBS[data.state]
	if not run or type(data.kind) ~= "string" or data.late then
		return
	end
	if data.owner == 1 or data.owner == 2 or data.owner == 0 then
		jobOwner = data.owner
	end
	run(
		data,
		data.kind,
		if isVector(data.pos) then data.pos else if data.state == "start" or data.state == "coming" then spotOf(data.kind) else nil
	)
end

local reach: Reactions.Reach = {
	chips = Effects.chips,
	emit = function(kind: string, position: Vector3, dir: Vector3?, color: Color3, count: number, important: boolean?)
		Effects.emit(kind, position, dir, color, count, important)
	end,
	pop = function(position: Vector3, radius: number, color: Color3, seconds: number, important: boolean?)
		Effects.pop(position, radius, color, seconds, important)
	end,
	splat = Effects.splat,
	kick = Effects.kick,
	punch = function(degrees: number, seconds: number)
		local punch: ((number, number) -> ())? = ctx.CameraRig and ctx.CameraRig.punch
		if punch then
			punch(degrees, seconds)
		end
	end,
	pick = pick,
	level = level,
	eye = function()
		return eye
	end,
	view = function()
		local camera = workspace.CurrentCamera
		return if camera then camera.CFrame else CFrame.new(eye)
	end,
	me = me,
	plane = poseSpeed,
	model = function(n: number): Model?
		local find: ((number) -> Model?)? = ctx.Things and ctx.Things.model
		return if find then find(n) else nil
	end,
	wall = function(from, move)
		if level() == "Low" or not house or move.Magnitude < 1e-3 then
			return nil, nil
		end
		local hit = workspace:Raycast(from, move, params)
		if hit then
			return hit.Position, hit.Normal
		end
		return nil, nil
	end,
	teamColor = teamColor,
	folder = function()
		return folder :: Folder
	end,
	house = function()
		return house
	end,
}

local function setPhase(now: string)
	if now == phase then
		return
	end
	local before = phase
	phase = now
	if now ~= "Results" then
		confettiLeft = 0
	end
	if now == "Finale" and before ~= "" then
		for _, room in homeRooms do
			local middle = (room.min + room.max) / 2
			Effects.emit("glitter", middle, UP, Fx.Colors.gold, 20, true)
			Effects.chips("stars", middle, { Fx.Colors.gold }, 10)
		end
	elseif now == "Warmup" then
		for id in drops do
			endDrop(id)
		end
	end
end

function ON.Phase(data)
	if type(data.phase) == "string" then
		setPhase(data.phase)
	end
end

-- Running ------------------------------------------------------------------------------------------------------------------------------------------

local tick = 0

local function resize()
	for _, set in sets do
		for _, p in set.pieces do
			dropWake(p) -- its emitter may be about to go
		end
	end
	sizeChips()
	sizeRigs()
	sizePops()
	sizeSplats()
	-- rates on planes change with the level
	for slot in slots do
		dropRig(slot)
	end
end

local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	tick -= dt
	if tick <= 0 then
		tick = 0.1
		for i in slots do
			readSlot(i)
		end
		local now = state and state:GetAttribute("Phase")
		if type(now) == "string" then
			setPhase(now)
		end
		readOutlines()
		readHomes()
		Reactions.read(state)
		readJob()
		readDome()
		tickSplats()
	end
	stepLater()
	for i in slots do
		stepPlane(i, dt)
	end
	stepThingMarks()
	stepFlaps(dt)
	stepBursts(dt)
	stepRings(dt)
	stepRibbons(dt)
	prebuild(dt)
	stepDrops(dt)
	stepConfetti(dt)
	stepChips(dt)
	stepPops(dt)
	stepJob(dt)
	Payoffs.step(dt)
	Reactions.step(dt)
	stepBonus(dt)
	stepMood(dt)
end

-- For tests: what is in use right now.
function Effects.stats(): { [string]: number }
	local drop, live, splat, tied = 0, 0, 0, 0
	for _, r in ribbons do
		tied += if r.left > 0 then 1 else 0
	end
	for _ in drops do
		drop += 1
	end
	for _, set in sets do
		live += if set.live then 1 else 0
	end
	for _, s in splats do
		splat += if s.faded then 0 else 1
	end
	local open, wakes, lit = 0, 0, 0
	for _, r in rings do
		open += if r.age < math.huge then 1 else 0
	end
	for _, w in rigs.wake.list do
		wakes += if w.emitter.Enabled then 1 else 0
	end
	for _, g in glows do
		lit += if g.age < g.life then 1 else 0
	end
	return {
		flashes = flashes,
		chips = #chips,
		chipParts = #chips + #idleChips,
		pops = #pops,
		rings = open,
		wakes = wakes,
		lights = lit,
		splats = splat,
		bursts = live,
		drops = drop,
		halos = #halos,
		ribbons = tied,
		later = #later + Payoffs.stats().later,
		shows = Reactions.count(),
		glows = glowing,
		gives = Payoffs.stats().gives,
	}
end

function Effects.init(c: any)
	ctx = c
end

function Effects.start(c: any)
	ctx = c
	state = ReplicatedStorage:WaitForChild("MatchState")
	local f = Instance.new("Folder")
	f.Name = "Effects"
	f.Parent = workspace
	folder = f
	local h = newPart("Holder")
	h.Size = Vector3.one * 0.2
	h.Transparency = 1
	h.CFrame = CFrame.identity
	holder = h
	ambient = Lighting.Ambient -- from the place file; stepMood takes it to this level's
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "FinaleGrade"
	g.Enabled = false
	g.Parent = Lighting
	grade = g

	makeMarks()
	makeThingMarks()
	makeFlaps()
	makeRings()
	makeRibbons()
	if c.Threat then
		c.Threat.on("overshot", function()
			local slot = me()
			local cf = slot and pose(slot)
			if slot and cf then
				MOMENT.slipped(slot, cf)
			end
		end)
	end
	for i = 1, 4 do
		local p = newPart("JobGlow")
		p.Shape = Enum.PartType.Ball
		p.Material = Enum.Material.Neon
		p.CFrame = PARK
		jobGlows[i] = { part = p, slot = 0, at = nil, gap = 0 }
	end
	TargetRules.follow(state :: Instance)
	Reactions.start(reach)
	Payoffs.start(reach)
	resize()
	local quality: any = c.Quality
	if quality then
		quality.onChange(resize)
	end
	params.FilterType = Enum.RaycastFilterType.Include
	Stage.follow(addHouse, function()
		house = nil
		table.clear(later)
		Payoffs.clear()
		for _, room in homeRooms do -- the same map built again: its old lamps go with it
			table.clear(room.items)
		end
	end)
	Stage.onHouse(function(found)
		params.FilterDescendantsInstances = { found }
		house = found
		ambient = Lighting.Ambient -- of this map, from the server
	end)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local fn = ON[kind]
		if fn and type(data) == "table" then
			fn(data)
		end
	end)
	-- after the camera and the planes have moved
	RunService:BindToRenderStep("Effects", Enum.RenderPriority.Last.Value, step)
end

return Effects
