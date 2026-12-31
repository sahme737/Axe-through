--!strict
-- A missile showing off in the workshop: big on the stand, turning in the light; then it lights up, sweeps past your eyes, hits a
-- practice plane its own way (flash, sparks, smoke) and a new one comes down onto the stand.
-- What each one does here is what it does in the air (Config.Combat): slow, five at once, ice, two bounces, very big.
--   Demo.model(id): Model              the missile as a toy, nose -Z, about 4 studs long (Shared/MissileModel)
--   Demo.show(id?, parent, at)         `at`: the middle of the missile on its stand, X right, Z to you. nil: away with it
--   Demo.step(dt)                      every frame while the hangar is open
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MeshKit = require(Shared.MeshKit)
local Fx = require(Shared.Config.Effects)
local MissileModel = require(Shared.MissileModel)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)

local V3, rgb = Vector3.new, Color3.fromRGB
local X = Vector3.xAxis
local NEON = Enum.Material.Neon

local Demo = {}

Demo.model = MissileModel.build

-- The show ----------------------------------------------------------------------------------------------------------

type Shot = { model: Model, bow: Vector3, wait: number, last: Vector3 }
type Bit = { part: BasePart, at: Vector3, dir: Vector3, born: number, life: number, size: Vector3 }

-- All seen from the stand
local TARGET = V3(9.6, 3.7, -9)
local PAST = V3(8, 2.6, 21) -- it is drawn towards here on its way: near your eyes
local GROUND = -5.24
local BIG: { [string]: number } = { rocket = 2.3, duck = 2, swarm = 1.8, lolly = 2.2, party = 1.9, pickle = 1.75 } -- it is still the biggest
local SHOW = 2.8 -- seconds on the stand
local LIGHT = 0.45 -- before that: the engine catches
local FLIGHT: { [string]: number } = { rocket = 1.3, duck = 2.5, swarm = 1.5, lolly = 1.3, party = 1.7, pickle = 2.8 }
local REST = 1.9 -- seconds after the hit
local SPARKS: { [string]: { Color3 } } = {
	rocket = { rgb(255, 214, 110), rgb(255, 140, 50), rgb(255, 244, 220) },
	duck = { rgb(255, 214, 80), rgb(255, 244, 220) },
	swarm = { rgb(255, 206, 60), rgb(255, 150, 50) },
	lolly = { rgb(150, 226, 255), rgb(236, 250, 255) },
	party = { rgb(255, 100, 150), rgb(60, 210, 200), rgb(255, 214, 80), rgb(170, 120, 240) },
	pickle = { rgb(170, 230, 90), rgb(255, 206, 80), rgb(255, 244, 220) },
}
local COLD = rgb(190, 232, 255)

local folder: Instance? = nil
local at = CFrame.identity
local id: string? = nil
local clock = 0
local gone, hit = false, false
local target: Model? = nil
local shown: Model? = nil -- the one on the stand
local shots: { Shot } = {}
local bits: { Bit } = {}
local sitter: Model? = nil
local colors: { [BasePart]: Color3 } = {}
local puffAt = 0
type Gun = { part: BasePart, smoke: any, fire: any, spark: any, flash: any }
local gun: Gun? = nil

-- One place that smoke, fire and glitter come out of; it goes where they are needed
local function emitter(parent: Instance, props: { [string]: any }): any
	local e: any = Instance.new("ParticleEmitter")
	e.Enabled = false
	for key, value in props do
		e[key] = value
	end
	e.Parent = parent
	return e
end

local function points(list: { { number } }): NumberSequence
	local out = {}
	for _, p in list do
		table.insert(out, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(out)
end

local function nozzle(): Gun
	local have = gun
	if have then
		have.part.Parent = folder
		return have
	end
	local part = Instance.new("Part")
	part.Name = "Smoke"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Size, part.Transparency = V3(0.4, 0.4, 0.4), 1
	part.Parent = folder
	local round = Vector2.new(180, 180)
	local made: Gun = {
		part = part,
		smoke = emitter(part, {
			Name = "Smoke", Texture = Fx.Textures.puff, SpreadAngle = round, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
			Color = ColorSequence.new(rgb(206, 200, 194), rgb(120, 122, 130)), LightInfluence = 0.6, Drag = 4, Acceleration = V3(0, 1.6, 0),
			Lifetime = NumberRange.new(0.8, 1.7), Speed = NumberRange.new(2, 13), Size = points({ { 0, 0.8 }, { 0.3, 2.6 }, { 1, 4.2 } }), Transparency = points({ { 0, 0.35 }, { 0.4, 0.6 }, { 1, 1 } }),
		}),
		fire = emitter(part, {
			Name = "Fire", Texture = Fx.Textures.puff, SpreadAngle = round, Rotation = NumberRange.new(0, 360), LightEmission = 0.9, LightInfluence = 0, Drag = 6,
			Color = ColorSequence.new(rgb(255, 226, 150), rgb(240, 90, 30)), Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(4, 16),
			Size = points({ { 0, 1.2 }, { 0.4, 2.8 }, { 1, 0.6 } }), Transparency = points({ { 0, 0.1 }, { 1, 1 } }),
		}),
		flash = emitter(part, {
			Name = "Flash", Texture = Fx.Textures.puff, Rotation = NumberRange.new(0, 360), LightEmission = 1, LightInfluence = 0,
			Color = ColorSequence.new(rgb(255, 246, 224), rgb(255, 190, 110)), Lifetime = NumberRange.new(0.18, 0.24), Speed = NumberRange.new(0, 0),
			Size = points({ { 0, 4 }, { 0.4, 11 }, { 1, 7 } }), Transparency = points({ { 0, 0 }, { 0.5, 0.35 }, { 1, 1 } }),
		}),
		spark = emitter(part, {
			Name = "Spark", Texture = Fx.Textures.spark, SpreadAngle = round, LightEmission = 1, LightInfluence = 0, Drag = 2, Acceleration = V3(0, -14, 0),
			Lifetime = NumberRange.new(0.4, 1.1), Speed = NumberRange.new(8, 24), Size = points({ { 0, 0.5 }, { 1, 0 } }), Transparency = points({ { 0, 0 }, { 1, 0.4 } }),
		}),
	}
	gun = made
	return made
end

local function puff(where: Vector3, smoke: number, fire: number, spark: number)
	local g = nozzle()
	local list = SPARKS[id or "rocket"]
	local ice = id == "lolly"
	g.part.CFrame = at * CFrame.new(where)
	g.spark.Color = ColorSequence.new(list[1], list[2])
	g.fire.Color = if ice then ColorSequence.new(COLD, rgb(90, 160, 230)) else ColorSequence.new(rgb(255, 226, 150), rgb(240, 90, 30))
	g.smoke.Color = if ice then ColorSequence.new(rgb(226, 242, 250), COLD) else ColorSequence.new(rgb(206, 200, 194), rgb(120, 122, 130))
	for e, n in { [g.smoke] = smoke, [g.fire] = fire, [g.spark] = spark } :: { [any]: number } do
		if n > 0 then
			e:Emit(n)
		end
	end
end

local function streak(where: Vector3, dir: Vector3, life: number, size: Vector3, color: Color3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material, part.Color, part.Size = NEON, color, size
	part.CFrame = at * CFrame.new(where)
	part.Parent = folder
	table.insert(bits, { part = part, at = where, dir = dir, born = clock, life = life, size = size })
end

-- A flash, streaks of light flying out, smoke that stays a moment
local function burst(where: Vector3, count: number, power: number)
	local list = SPARKS[id or "rocket"]
	for i = 1, count do
		local y = 1 - 2 * (i - 0.5) / count
		local r, a = math.sqrt(1 - y * y), i * 2.4 + clock
		local speed = power * (0.7 + (i * 7 % 5) * 0.16)
		streak(where, V3(math.cos(a) * r, y, math.sin(a) * r) * speed * 2, 0.45 + (i % 5) * 0.11, V3(0.07, 0.07, 1.1 + (i % 3) * 0.5), list[i % #list + 1])
	end
	puff(where, math.ceil(count * 0.7), math.ceil(count * 0.5), count)
	if count > 10 then
		nozzle().flash:Emit(3)
	end
end

local function clear()
	for _, shot in shots do
		shot.model:Destroy()
	end
	for _, b in bits do
		b.part:Destroy()
	end
	table.clear(shots)
	table.clear(bits)
	if sitter then
		sitter:Destroy()
		sitter = nil
	end
	if shown then
		shown:Destroy()
		shown = nil
	end
	for part, color in colors do
		part.Color = color
	end
	table.clear(colors)
end

local function begin()
	clear()
	clock, gone, hit = 0, false, false
	local model = Demo.model(id :: string, BIG[id :: string] or 2)
	model.Parent = folder
	shown = model
end

local function launch()
	gone = true
	local kind = id :: string
	if kind == "swarm" then -- the box stays, the bees fly
		for i = 1, 5 do
			local model = Demo.model("bee", 1.7)
			local a = i / 5 * math.pi * 2
			model.Parent = folder
			table.insert(shots, { model = model, bow = V3(0, math.cos(a), math.sin(a)) * 4, wait = (i - 1) * 0.08, last = -X })
		end
	elseif shown then
		table.insert(shots, { model = shown, bow = if kind == "duck" then V3(0, 2, 0) else Vector3.zero, wait = 0, last = -X })
		shown = nil
	end
	puff(V3(-3, 0, -1), 14, 6, 10)
end

local function path(shot: Shot, t: number): Vector3
	local p = PAST * (2 * t * (1 - t)) + TARGET * (t * t) + shot.bow * math.sin(t * math.pi)
	if id == "party" then -- two bounces on the bench
		local ground, hop = GROUND + 1.7, math.abs(math.cos(t * math.pi * 2.5)) * (1 - t * 0.2) * 5
		return V3(p.X, if t < 0.8 then ground + hop else (ground + hop) * (1 - (t - 0.8) * 5) + TARGET.Y * (t - 0.8) * 5, p.Z)
	elseif id == "duck" then
		p += V3(0, math.sin(t * 19) * 0.7 * (1 - t), 0)
	elseif id == "pickle" then
		p += V3(0, math.sin(t * 9) * 0.35, 0)
	end
	return p
end

function Demo.show(next: string?, parent: Instance, where: CFrame)
	if next == id and (next == nil or folder == parent) then
		return
	end
	clear()
	id, folder, at = next, parent, where
	if not next then
		if target then
			target:Destroy()
			target = nil
		end
		if gun then
			gun.part.Parent = nil
		end
		return
	end
	if not target then
		local made = PlaneModel.build("sprout", { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = Paints.Crumbs } :: any, { scale = 0.8 })
		made.Parent = parent
		target = made
	end
	begin()
end

function Demo.step(dt: number)
	local kind, toy = id, target
	if not kind or not toy then
		return
	end
	clock += dt
	local time = FLIGHT[kind] or 1.3
	local since = clock - SHOW - time
	if not gone and clock >= SHOW then
		launch()
	end
	local stands = shown
	if stands then
		-- comes down onto the stand, turns a little so that the lamp runs along it, shakes when the engine catches
		local down = (1 - math.clamp(clock / 0.5, 0, 1)) ^ 3
		local hot = if gone then 0 else math.clamp((clock - SHOW + LIGHT) / LIGHT, 0, 1)
		local shake = math.sin(clock * 90) * 0.05 * hot
		MeshKit.place(stands, at * CFrame.new(shake, down * 5 + hot * 0.4, 0) * CFrame.Angles(0, math.rad(-114) + math.sin(clock * 0.9) * 0.26, 0) * CFrame.Angles(math.rad(11), 0, 0))
	end
	-- the practice plane: hovers in the back, jumps when hit, comes back
	local knock = if hit and kind ~= "lolly" then math.exp(-since * 2.4) else 0
	local cold = hit and kind == "lolly"
	local back = math.clamp((since - 1) / 0.7, 0, 1)
	local p = TARGET + V3(knock * 3.2 * math.min(since * 6, 1), math.sin(clock * 2) * 0.3 * (if cold then 0 else 1) - (if hit and kind ~= "lolly" then math.sin(math.clamp(since, 0, 1.1) / 1.1 * math.pi) * 1.4 else 0), 0)
	local shake = if cold then math.sin(clock * 60) * 0.05 * math.clamp(1.6 - since, 0, 1) else 0
	local spin = if hit and kind ~= "lolly" then (1 - back) * since * (if kind == "pickle" then 14 else 8) else 0
	MeshKit.place(toy, at * CFrame.new(p) * CFrame.Angles(0, math.rad(118), 0) * CFrame.Angles(0, shake, spin))
	PlaneModel.spin(toy, clock * (if cold then 2 else 20), not cold)
	local smoke = clock - puffAt > 0.03 or clock < puffAt
	if smoke then
		puffAt = clock
	end
	for i, shot in shots do
		local t = (clock - SHOW - shot.wait) / time
		if t >= 1 then
			shot.model:Destroy()
			table.remove(shots, i)
			if not hit then
				hit = true
				burst(TARGET, if kind == "pickle" then 54 elseif kind == "swarm" then 18 else 32, if kind == "pickle" then 24 elseif kind == "lolly" then 11 else 16)
				if kind == "party" then -- six pops all round
					for n = 0, 5 do
						local a = n / 6 * math.pi * 2
						burst(TARGET + V3(math.cos(a) * 4, math.sin(a) * 3, 0), 8, 9)
					end
				elseif kind == "duck" then
					local small = Demo.model("duck", 0.8)
					small.Parent = folder
					sitter = small
				elseif kind == "lolly" then
					for _, part in toy:GetDescendants() do
						if part:IsA("BasePart") and part.Transparency < 0.9 then
							colors[part] = part.Color
							part.Color = part.Color:Lerp(rgb(150, 228, 255), 0.75)
						end
					end
				end
			elseif kind == "swarm" then
				burst(TARGET, 8, 10)
			end
			break
		elseif t > 0 then
			local now = path(shot, t)
			local dir = now - shot.last
			if dir.Magnitude > 0.001 then
				local roll = if kind == "party" then CFrame.Angles(clock * 9, 0, 0) elseif kind == "rocket" then CFrame.Angles(0, 0, clock * 9) else CFrame.identity
				MeshKit.place(shot.model, at * CFrame.lookAt(now, now + dir) * roll)
				if smoke then
					puff(now - dir.Unit * 3, 1, if kind == "duck" then 0 else 1, 1)
				end
			end
			shot.last = now
		else
			MeshKit.place(shot.model, at)
		end
	end
	if sitter then -- the duck stays on top of what it hit
		MeshKit.place(sitter, at * CFrame.new(p + V3(0, 2.2, 0)) * CFrame.Angles(0, math.rad(20), math.sin(clock * 8) * 0.1))
	end
	for i = #bits, 1, -1 do
		local b = bits[i]
		local age = clock - b.born
		if age > b.life then
			b.part:Destroy()
			table.remove(bits, i)
		else
			local k = age / b.life
			-- slows down, falls, burns out; always points where it flies
			local now = b.at + b.dir * (1 - (1 - k) ^ 2) * 0.5 * b.life - V3(0, 5 * age * age, 0)
			local dir = b.dir * (1 - k) - V3(0, 10 * age, 0)
			b.part.CFrame = at * CFrame.lookAt(now, now + dir)
			b.part.Size = V3(b.size.X, b.size.Y, math.max(b.size.Z * (1 - k), 0.05))
		end
	end
	if since > REST then
		begin()
	end
end

return Demo
