--!strict
-- How it feels: hits, bursts, trails, captures. Numbers and colours: Shared/Config/Effects.
--
-- SHOTS CALLS (everything else runs by itself from `Game` events, slot attributes and RemotePlanes.model/pose):
--   Effects.muzzle(slot, weapon, origin?, dir?)               the moment a shot is drawn; for your own, on the trigger pull
--   Effects.impact(weapon, position, normal?, team, hit?)     when a projectile ends. normal = it touched the house: leaves a
--                                                             splat. hit = truthy when it ended on a plane (no splat; `Hit` does the rest).
--                                                             Rockets, marbles and fireworks blast from here too: do not also call blast
--   Effects.dress(part, weapon, team, on)                     sparks, smoke or streak on a flying projectile; call with on = false when it ends
-- ANYONE MAY CALL (all are pooled and capped; none errors when full, it just does less):
--   Effects.emit(kind, position, dir?, color, count, important?)          kind: "spray" | "spark" | "puff" | "glitter"
--   Effects.chips(style, position, colors, count, options?)               style: a key of Config.Effects.Chips
--   Effects.splat(position, normal, color, size?)
--   Effects.pop(position, radius, color, seconds, important?)             a soft ball that swells and fades
--   Effects.blast(weapon, position, team)
--   Effects.burst(slot, position, velocity, by?)                          plane falls into its kit pieces; hide the real model first
--   Effects.kick(amount)                                                  0..1 camera kick with reduced shake already applied: calls CameraRig.kick
-- NOT HERE: drawing planes, projectiles, pickups and the train. Hiding a plane on `Down` is RemotePlanes' job.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Flight = require(Shared.Config.Flight)
local Fx = require(Shared.Config.Effects)
local Kits = require(Shared.Config.Kits)
local Layout = require(Shared.Layout)
local MeshKit = require(Shared.MeshKit)
local Net = require(Shared.Net)
local Paints = require(Shared.Paints)
local PickupModel = require(Shared.PickupModel)
local PlaneModel = require(Shared.PlaneModel)
local Types = require(Shared.Types)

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
}
type Rig = { mount: Attachment, emitter: ParticleEmitter, free: number }
type Pop = { part: Part, age: number, life: number, radius: number, clear: number }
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
}
type RoomItem = { inst: any, light: boolean, color: Color3, brightness: number, delay: number, from: Color3, fromPower: number }
type HoopItem = { part: BasePart, share: number }
type RoomState = {
	folder: Instance?,
	id: string,
	min: Vector3,
	max: Vector3,
	switch: Vector3,
	facing: CFrame,
	items: { RoomItem },
	hoop: { HoopItem },
	levers: { { part: BasePart, middle: CFrame } },
	owner: number,
	progress: number,
	contested: boolean,
	hoopKey: string,
	sweep: number, -- seconds since the colour set off; negative = done
	longest: number,
	lever: number,
}
type Drop = { model: Model, position: Vector3, floor: number, age: number, glint: number }

local Effects = {}

local ctx: any = nil
local rng = Random.new()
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
local chips: { ChipState } = {}
local chipCap = 0
local movingParts: { BasePart } = {}
local movingTo: { CFrame } = {}

local function sizeChips()
	chipCap = pick(Fx.Caps.chips)
	while #idleChips + #chips < chipCap do
		table.insert(idleChips, newPart("Chip"))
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
		part.Shape = if def.shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
		part.Size = def.size * k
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
		if chip.pos.Y < 0.2 then
			chip.pos = v3(chip.pos.X, 0.2, chip.pos.Z)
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

function Effects.emit(kind: string, position: Vector3, dir: Vector3?, color: Color3, count: number, important: boolean?)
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

function Effects.pop(position: Vector3, radius: number, color: Color3, seconds: number, important: boolean?)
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
	table.insert(pops, { part = part, age = 0, life = seconds, radius = radius, clear = clear })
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
			p.part.Transparency = p.clear + (1 - p.clear) * k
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
		p.Reflectance = 0.1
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
		disc(position + away, n, color, main * rng:NextNumber(0.18, 0.4))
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
	info.key = `{info.planeId}|{look.paint}|{look.decal}|{look.propeller}|{info.team}|{level() ~= "Low"}`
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

local function buildRig(slot: number, model: Model): PlaneRig?
	local body = model.PrimaryPart
	if not body then
		return nil
	end
	local info = slots[slot]
	local rig: PlaneRig = {
		model = model,
		key = info.key .. info.look.trail,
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

local function stepPlane(slot: number, dt: number)
	local info = slots[slot]
	local model = planeModel(slot)
	local rig = planeRigs[slot]
	if rig and (rig.model ~= model or rig.key ~= info.key .. info.look.trail) then
		dropRig(slot)
		rig = nil :: any
	end
	local cf, speed = poseSpeed(slot)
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
		boosting = speed > Flight.Planes[info.planeId].speed * Fx.Boost.slack
	end
	if boosting and not rig.boosting and seen then
		Effects.emit("puff", cf.Position - cf.LookVector * 5, -cf.LookVector, Fx.Colors.air, Fx.Boost.startPuff)
	end
	rig.boosting = boosting

	turnOn(rig, "trail", seen)
	if rig.style == "dash" then
		local beat = math.floor(clock / 0.07) % 4
		turnOn(rig, "dashA", seen and beat == 0)
		turnOn(rig, "dashB", seen and beat == 2)
	end
	turnOn(rig, "streak", seen and (boosting or rolling))
	turnOn(rig, "jet", seen and boosting)
	local hurt = info.health > 0 and info.health < Combat.HitFeedback.lowHealth
	turnOn(rig, "sputter", seen and hurt)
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

local function dropSet(slot: number)
	local set = sets[slot]
	if set then
		sets[slot] = nil
		for _, p in set.pieces do
			p.model:Destroy()
		end
	end
end

local function buildSet(slot: number): PieceSet
	dropSet(slot)
	local info = slots[slot]
	local pieces: { Piece } = {}
	for _, model in PlaneModel.split(info.planeId, info.look, { detail = level() ~= "Low" }) do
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
		})
	end
	local set: PieceSet = { key = info.key, pieces = pieces, live = false, age = 0, color = teamColor(info.team) }
	sets[slot] = set
	return set
end

local function endPiece(p: Piece)
	p.live = false
	p.model.Parent = nil
end

function Effects.burst(slot: number, position: Vector3, velocity: Vector3, by: number?)
	if not isSlot(slot) or not isVector(position) then
		return
	end
	local vel = if isVector(velocity) then velocity else Vector3.zero
	local B = Fx.Burst
	local color = teamColor(slots[slot].team)
	local mineToSee = slot == me() or by == me()
	Effects.pop(position, 6, WHITE, 0.14, true)
	Effects.emit("puff", position, nil, Fx.Colors.cream, 9, true)
	Effects.emit("spark", position, nil, color:Lerp(WHITE, 0.3), 14, true)

	-- the owner's look, and the shooter's flourish on top
	local style, colors = burstLook(slot)
	local options: ChipOptions = { velocity = vel * 0.4, important = mineToSee }
	Effects.chips(style, position, colors, B.chips, options)
	if by and by ~= slot and isSlot(by) then
		local theirs, theirColors = burstLook(by)
		Effects.chips(theirs, position, theirColors, B.chips, options)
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
			if p.rest then
				continue
			end
			p.vel -= UP * B.gravity * dt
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
				p.spin *= 0.7
				p.axis = randomUnit()
				if normal.Y > 0.6 and p.vel.Magnitude < 7 then
					p.rest = true
				end
			end
			p.turn = CFrame.fromAxisAngle(p.axis, p.spin * dt) * p.turn
			p.root.CFrame = p.turn + p.pos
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
	if distance < Fx.Kick.blastRange and weapon ~= "rocket" then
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
	if Fx.Blast[weapon] then
		if normal and not hit then
			Effects.splat(position, normal, color, 5)
		end
		Effects.blast(weapon, position, team)
	elseif hit then
		Effects.emit("spray", position, normal, color, 4) -- small until the server's `Hit` confirms it
	elseif normal then
		Effects.splat(position, normal, color)
		Effects.emit("spray", position, normal, color, Fx.Impact.spray)
	end
end

-- Each projectile part gets its dressing once; Shots pools the parts.
local DRESS: { [string]: { emitter: string, rate: number, color: Color3?, trail: number } } = {
	pellet = { emitter = "", rate = 0, trail = 0.5 },
	band = { emitter = "", rate = 0, trail = 0.35 },
	rocket = { emitter = "puff", rate = 26, color = Fx.Colors.cream, trail = 0.8 },
	marble = { emitter = "spark", rate = 8, trail = 0.6 },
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

-- Rooms: lamps, hoops and levers show who holds them ----------------------------------------------------------------------------------

local rooms: { [string]: RoomState } = {}
for _, room in Layout.Rooms do
	rooms[room.id] = {
		folder = nil,
		id = room.id,
		min = room.min,
		max = room.max,
		switch = (room.min + room.max) / 2,
		facing = CFrame.identity,
		items = {},
		hoop = {},
		levers = {},
		owner = -1,
		progress = 0,
		contested = false,
		hoopKey = "",
		sweep = -1,
		longest = 0,
		lever = 0,
	}
end
for _, s in Layout.Switches do
	rooms[s.room].switch = s.cf.Position
	rooms[s.room].facing = s.cf
end

local function goalOf(room: RoomState, item: RoomItem): (Color3, number)
	local lit = Fx.Colors.lit[room.owner]
	if item.light then
		if lit then
			return lit:Lerp(WHITE, 0.25), item.brightness * Fx.Capture.litBrightness
		end
		return item.color, item.brightness * Fx.Capture.unlitBrightness
	end
	return lit or Fx.Colors.unlit, 0
end

local function show(item: RoomItem, color: Color3, power: number)
	item.inst.Color = color
	if item.light then
		item.inst.Brightness = power
	end
end

local function startSweep(room: RoomState)
	room.sweep = 0
	room.longest = 0
	for _, item in room.items do
		item.from = item.inst.Color
		item.fromPower = if item.light then item.inst.Brightness else 0
		room.longest = math.max(room.longest, item.delay)
	end
end

local function stepRooms(dt: number)
	local C = Fx.Capture
	for _, room in rooms do
		if room.sweep >= 0 then
			local before = room.sweep
			room.sweep += dt
			for _, item in room.items do
				local k = (room.sweep - item.delay) / C.fade
				if k > 0 and (before - item.delay) / C.fade < 1 then
					local color, power = goalOf(room, item)
					local e = math.min(k, 1)
					show(item, item.from:Lerp(color, e), item.fromPower + (power - item.fromPower) * e)
				end
			end
			if room.sweep > room.longest + C.fade then
				room.sweep = -1
			end
		end
		-- lever: one way red, the other blue, level for nobody
		local want = if room.owner == 1 then -C.leverAngle elseif room.owner == 2 then C.leverAngle else 0
		if math.abs(room.lever - want) > 0.05 then
			room.lever += (want - room.lever) * math.min(1, C.leverSpeed * dt)
			if math.abs(room.lever - want) <= 0.05 then
				room.lever = want
			end
			for _, lever in room.levers do
				lever.part.CFrame = lever.middle * CFrame.Angles(math.rad(room.lever), 0, 0)
			end
		end
	end
end

-- The hoop fills with the colour of the team that is winning it: half full means one more pass.
local function showHoop(room: RoomState)
	local side = if room.progress < 0 then 1 else 2
	local lit = Fx.Colors.lit[side]
	local share = math.abs(room.progress)
	local pulse = 0
	if room.contested then
		pulse = 0.5 - 0.5 * math.cos(clock * TAU * Fx.Capture.pulse)
	end
	local key = `{side}|{math.floor(share * 24 + 0.5)}|{math.floor(pulse * 6 + 0.5)}`
	if key == room.hoopKey then
		return
	end
	room.hoopKey = key
	for _, h in room.hoop do
		local color = if h.share <= share + 0.01 and share > 0.02 then lit else Fx.Colors.unlit:Lerp(WHITE, 0.35)
		h.part.Color = color:Lerp(WHITE, pulse * 0.75)
	end
end

local function readRooms()
	local all = state and state:FindFirstChild("Rooms")
	for id, room in rooms do
		if not room.folder then
			room.folder = all and all:FindFirstChild(id)
		end
		local f = room.folder
		if f then
			local owner, progress = f:GetAttribute("Owner"), f:GetAttribute("Progress")
			local held = if type(owner) == "number" then owner else 0
			room.progress = if type(progress) == "number" and progress == progress then math.clamp(progress, -1, 1) else 0
			room.contested = f:GetAttribute("Contested") == true
			if held ~= room.owner then
				local first = room.owner == -1
				room.owner = held
				startSweep(room)
				if not first and held == 0 then
					Effects.emit("puff", room.switch, nil, Fx.Colors.cream, 8, true) -- the light goes out with a clunk
				end
			end
			showHoop(room)
		end
	end
end

local function addHouse(d: Instance)
	if d.Name == "SwitchLever" and d:IsA("BasePart") then
		local best: RoomState? = nil
		for _, room in rooms do
			if not best or (room.switch - d.CFrame.Position).Magnitude < (best.switch - d.CFrame.Position).Magnitude then
				best = room
			end
		end
		if best then
			-- built tilted one way: level is that much back
			table.insert(best.levers, { part = d, middle = d.CFrame * CFrame.Angles(math.rad(Fx.Capture.leverAngle), 0, 0) })
			d.CFrame = best.levers[#best.levers].middle * CFrame.Angles(math.rad(best.lever), 0, 0)
		end
		return
	end
	local id = d:GetAttribute("RoomLight")
	local room = if type(id) == "string" then rooms[id] else nil
	if not room then
		return
	end
	if d.Name == "HoopGlow" and d:IsA("BasePart") then
		-- 0 at the top, 1 at the bottom: the fill runs down both sides
		local p = room.facing:PointToObjectSpace(d.CFrame.Position)
		table.insert(room.hoop, { part = d, share = math.abs(math.atan2(p.X, p.Y)) / math.pi })
		room.hoopKey = ""
		return
	end
	local isLight = d:IsA("Light")
	if not isLight and not d:IsA("BasePart") then
		return
	end
	local inst = d :: any
	local home: Instance? = if isLight then d.Parent else d
	local where: Vector3 = room.switch
	if home and home:IsA("BasePart") then
		where = home.CFrame.Position
	elseif home and home:IsA("Attachment") then
		where = home.WorldPosition
	end
	local item: RoomItem = {
		inst = inst,
		light = isLight,
		color = inst.Color,
		brightness = if isLight then inst.Brightness else 0,
		delay = (where - room.switch).Magnitude / Fx.Capture.sweep,
		from = inst.Color,
		fromPower = 0,
	}
	table.insert(room.items, item)
	if room.owner >= 0 then
		show(item, goalOf(room, item))
	end
end

-- The mood of the room you are in, and of the finale ---------------------------------------------------------------------------------------

local baseAmbient = Color3.new(0.42, 0.43, 0.47)
local ambient = baseAmbient
local shownAmbient = baseAmbient
local here: RoomState? = nil
local grade: ColorCorrectionEffect? = nil
local gradeNow = 0
local phase = ""

local function apart(a: Color3, b: Color3): number
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
end

local function stepMood(dt: number)
	for _, room in rooms do
		if eye.X >= room.min.X and eye.X <= room.max.X and eye.Z >= room.min.Z and eye.Z <= room.max.Z then
			here = room
			break
		end
	end
	local want = baseAmbient
	if here and here.owner >= 0 then
		local tint = Fx.Colors.ambient[here.owner]
		local u = Fx.Capture.unlitAmbient
		want = if tint
			then baseAmbient:Lerp(tint, Fx.Capture.ambientMix)
			else Color3.new(baseAmbient.R * u, baseAmbient.G * u, baseAmbient.B * u)
	end
	ambient = ambient:Lerp(want, math.min(1, dt * Fx.Capture.ambientSpeed))
	if apart(ambient, shownAmbient) > 0.008 then
		shownAmbient = ambient
		Lighting.Ambient = ambient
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

-- Parts left by a shot-down plane ---------------------------------------------------------------------------------------------------------------

local drops: { [string]: Drop } = {}
local idleDrops: { Model } = {}
local dropModels = 0

local function endDrop(id: string)
	local drop = drops[id]
	if drop then
		drops[id] = nil
		drop.model.Parent = nil
		table.insert(idleDrops, drop.model)
	end
end

local function startDrop(id: string, position: Vector3, floor: number)
	endDrop(id)
	local model = table.remove(idleDrops)
	if not model then
		if dropModels >= Combat.Drop.maxInWorld then
			-- full: the oldest makes room
			local oldest: string? = nil
			for key, drop in drops do
				if not oldest or drop.age > drops[oldest].age then
					oldest = key
				end
			end
			if oldest then
				endDrop(oldest)
			end
			model = table.remove(idleDrops)
		else
			dropModels += 1
			model = PickupModel.build("parts")
		end
	end
	if model then
		drops[id] = { model = model, position = position, floor = floor, age = 0, glint = 0 }
		PickupModel.place(model, CFrame.new(position))
		model.Parent = folder
	end
end

local function stepDrops(dt: number)
	local D = Combat.Drop
	local slot = me()
	local mine = if slot and slots[slot] and slots[slot].alive then pose(slot) else nil
	for id, drop in drops do
		drop.age += dt
		if drop.age > D.life then
			Effects.emit("puff", drop.position, nil, Fx.Colors.cream, 4)
			endDrop(id)
			continue
		end
		if drop.position.Y > drop.floor then
			drop.position -= UP * math.min(D.sink * dt, drop.position.Y - drop.floor)
		end
		local at = drop.position + UP * math.sin(drop.age * 3) * 0.5
		if mine then
			-- leans towards you: come and get it
			local to = mine.Position - at
			if to.Magnitude < Fx.Drop.reach then
				at += to * Fx.Drop.lean * (1 - to.Magnitude / Fx.Drop.reach)
			end
		end
		-- blinks for the last moments
		local shown = drop.age < D.life - 2.5 or math.floor(drop.age * 5) % 2 == 0
		PickupModel.place(drop.model, if shown then CFrame.new(at) * CFrame.Angles(0, drop.age * 2, 0) else PARK)
		drop.glint -= dt
		if drop.glint <= 0 then
			drop.glint = Fx.Drop.glint
			Effects.emit("spark", at, nil, Fx.Colors.gold, 4)
		end
	end
end

-- Events ------------------------------------------------------------------------------------------------------------------------------------------

local ON: { [string]: (any) -> () } = {}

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
	local mine = isSlot(by) and by == me()
	local color = teamColor(if isSlot(by) then slots[by].team else 0)
	local H = Fx.Hit
	if mine then
		local back = eye - at
		back = if back.Magnitude > 1 then back.Unit else UP
		Effects.pop(at, H.flash, WHITE, H.flashTime, true)
		Effects.emit("spray", at, back, color, H.spray, true)
		Effects.emit("spark", at, back, WHITE, H.sparks, true)
		Effects.chips("paint", at, { color }, H.chips, { velocity = if cf then cf.LookVector * 30 else nil, speed = 0.7, important = true })
	else
		Effects.emit("spray", at, nil, color, Fx.Impact.spray)
	end
	if slot == me() then
		Effects.kick(if (tonumber(data.damage) or 0) >= 20 then Fx.Kick.bigHitTaken else Fx.Kick.hitTaken)
	end
end

function ON.Down(data)
	if not isSlot(data.slot) then
		return
	end
	readSlot(data.slot)
	slots[data.slot].alive = false
	local cf = pose(data.slot)
	local at = if isVector(data.pos) then data.pos elseif cf then cf.Position else nil
	if at then
		Effects.burst(data.slot, at, if isVector(data.vel) then data.vel else Vector3.zero, if isSlot(data.by) then data.by else nil)
	end
	if data.slot == me() then
		Effects.kick(Fx.Kick.down)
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

function ON.Capture(data)
	local room = if type(data.room) == "string" then rooms[data.room] else nil
	if not room or (data.team ~= 1 and data.team ~= 2) then
		return
	end
	readRooms()
	local C = Fx.Capture
	local color = teamColor(data.team)
	local lit = Fx.Colors.lit[data.team]
	Effects.pop(room.switch, 15, lit, 0.4, true)
	Effects.chips("confetti", room.switch, { color, lit, WHITE, color }, C.chips, { important = true })
	Effects.emit("glitter", room.switch, nil, lit:Lerp(WHITE, 0.4), C.glitter, true)
	glow(room.switch, 60, lit)
end

function ON.Pickup(data)
	if not isSlot(data.slot) then
		return
	end
	local at: Vector3? = nil
	for _, spot in Layout.Pickups do
		if spot.id == data.id then
			at = spot.position
		end
	end
	local cf = pose(data.slot)
	local from = at or (cf and cf.Position)
	if from then
		local color = Fx.Colors.pickup[data.kind] or Fx.Colors.gold
		local mine = data.slot == me()
		Effects.chips("gears", from, { color, WHITE }, Fx.Collect.chips, { home = data.slot, important = mine })
		Effects.emit("spark", from, nil, color, Fx.Collect.sparks, mine)
		Effects.pop(from, 4, color, 0.18, mine)
	end
end

function ON.Drop(data)
	if data.id ~= nil and isVector(data.pos) then
		startDrop(tostring(data.id), data.pos, tonumber(data.floor) or Combat.Drop.floor)
	end
end

function ON.DropTaken(data)
	local id = tostring(data.id)
	local drop = drops[id]
	if drop then
		if isSlot(data.slot) then
			Effects.chips(
				"gears",
				drop.position,
				{ Fx.Colors.brass, Fx.Colors.gold },
				Fx.Collect.chips,
				{ home = data.slot, important = data.slot == me() }
			)
		end
		Effects.emit("spark", drop.position, nil, Fx.Colors.gold, Fx.Collect.sparks)
		endDrop(id)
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
	startConfetti(data.winner)
end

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
		for _, room in rooms do
			Effects.emit("glitter", room.switch, UP, Fx.Colors.gold, 20, true)
			Effects.chips("stars", room.switch, { Fx.Colors.gold }, 10)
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
		readRooms()
		tickSplats()
		local now = state and state:GetAttribute("Phase")
		if type(now) == "string" then
			setPhase(now)
		end
	end
	for i in slots do
		stepPlane(i, dt)
	end
	stepBursts(dt)
	prebuild(dt)
	stepDrops(dt)
	stepConfetti(dt)
	stepChips(dt)
	stepPops(dt)
	stepRooms(dt)
	stepMood(dt)
end

-- For tests: what is in use right now.
function Effects.stats(): { [string]: number }
	local drop, live, splat = 0, 0, 0
	for _ in drops do
		drop += 1
	end
	for _, set in sets do
		live += if set.live then 1 else 0
	end
	for _, s in splats do
		splat += if s.faded then 0 else 1
	end
	return {
		chips = #chips,
		chipParts = #chips + #idleChips,
		pops = #pops,
		splats = splat,
		bursts = live,
		drops = drop,
		dropModels = dropModels,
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
	baseAmbient = Lighting.Ambient
	ambient, shownAmbient = baseAmbient, baseAmbient
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "FinaleGrade"
	g.Enabled = false
	g.Parent = Lighting
	grade = g

	resize()
	local quality: any = c.Quality
	if quality then
		quality.onChange(resize)
	end
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait() -- models must arrive whole
		end
		local found = workspace:WaitForChild("House")
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { found }
		house = found
		found.DescendantAdded:Connect(function(d)
			task.defer(addHouse, d)
		end)
		for _, d in found:GetDescendants() do
			addHouse(d)
		end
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
