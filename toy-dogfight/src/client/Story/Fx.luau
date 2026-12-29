--!strict
-- What makes the films an action film: fire, tracers, sparks, broken glass, smoke behind a plane, rain, searchlights. Fire, smoke and spray are
-- particles; the rest are plain parts worked out from the clock, without shadows. Weak devices get fewer of both (Fx.share).
--   Fx.fire(parent, seed) -> (at, clock, size)                       size 0: out
--   Fx.tracers(parent, count, color) -> (from, to, clock, on)        lines of light on their way
--   Fx.sparks(parent, count, seed) -> (at, seconds, away, speed)     away: which way they fly
--   Fx.shards(parent, count, seed, spot) -> (origin, seconds)        spot(rng) -> where a pane was, how fast, in the set
--   Fx.blast(parent, seed) -> (at, seconds, size)                    an explosion
--   Fx.spray(parent, color) -> (at, on, size)                        water torn up behind a plane
--   Fx.fall(parent, count, seed, snow, color) -> (middle, clock, how much)    rain, or driven snow
--   Fx.trail(parent, burning) -> (path, clock, since, till, wide)    path(t) = where the plane was
--   Fx.air(parent, count, seed, hot) -> (middle, clock, how much)    ash, or dust in the light
--   Fx.search(parent, wide, grow, color) -> (from, to, bright)       a searchlight
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Effects = require(ReplicatedStorage.Shared.Config.Effects)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)

local v3, cfn, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local Y, ONE = Vector3.yAxis, Vector3.one
local M = Enum.Material
local AWAY = v3(0, -900, 0)

local Fx = {}
Fx.share = 1 -- of the small things: fewer on weak devices. Films.build sets it
Fx.calm = false -- "reduced flashes" or "reduced shake": steady lamps, dim blasts, nothing white. Films.build sets it

-- Eyes first: no lamp of a film goes up and down more than twice a second (tests/story.luau counts). This is how a flame flickers:
-- slowly and a little, about 1; it stands still for those who asked for calm
function Fx.flicker(t: number, seed: number): number
	return if Fx.calm then 1 else 1 + math.sin(t * 3.1 + seed * 1.7) * 0.05 + math.sin(t * 4.7 + seed * 2.9) * 0.03
end
-- The light of a blast: up in a moment, gone in 0.7 seconds
function Fx.pulse(s: number, bright: number): number
	if s <= 0 or s >= 0.7 then
		return 0
	end
	return bright * (if Fx.calm then 0.3 * math.min(s / 0.15, 1) else math.min(s / 0.04, 1)) * (1 - s / 0.7) ^ 2
end

local function bits(parent: Instance, name: string, count: number, draw: (Pen.Pen, number) -> BasePart): { BasePart }
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local p = Pen.new(model, CFrame.identity)
	local list = {}
	for i = 1, math.max(2, math.ceil(count * Fx.share)) do
		local part = draw(p, i)
		part.CastShadow = false
		list[i] = part
	end
	return list
end

-- Fire and smoke are the engine's own particles: soft, and flame adds its light to what is behind it. Emitters are only switched on and off and moved
-- by the scene's clock; what is in the air goes on by itself, and goes with the set.
local PUFF, SPARK = Effects.Textures.puff, Effects.Textures.spark
type Mist = {
	texture: string,
	colors: { Color3 },
	size: { number }, -- in steps over its life
	clear: { number }, -- the same
	life: { number },
	speed: { number },
	rate: number,
	spread: number,
	rise: number?,
	drag: number?,
	glow: number?, -- 1: light, 0: matter
	tall: number?,
	stays: boolean?, -- in the air where it was made; else it moves with the fire
}
local function steps(list: { number }, times: number): NumberSequence
	local keys = {}
	for i, value in list do
		keys[i] = NumberSequenceKeypoint.new((i - 1) / (#list - 1), value * times)
	end
	return NumberSequence.new(keys)
end
local function mount(parent: Instance, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size, part.CFrame = 1, ONE, cfn(AWAY)
	part.Parent = parent
	return part
end
local function emitter(on: Part, m: Mist): (boolean, number) -> () -- (burning, how big)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = m.texture
	local colors = {}
	for i, c in m.colors do
		colors[i] = ColorSequenceKeypoint.new((i - 1) / (#m.colors - 1), c)
	end
	e.Color = ColorSequence.new(colors)
	e.Transparency = steps(m.clear, 1)
	e.Lifetime = NumberRange.new(m.life[1], m.life[2])
	e.Rate = m.rate * Fx.share
	e.SpreadAngle = Vector2.new(m.spread, m.spread)
	e.Drag = m.drag or 0
	e.LightEmission = m.glow or 0
	e.LightInfluence = 1 - (m.glow or 0)
	e.LockedToPart = not m.stays
	if m.tall then
		e.Squash = NumberSequence.new(m.tall)
		e.Rotation = NumberRange.new(-14, 14)
		e.RotSpeed = NumberRange.new(-30, 30)
	else
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-24, 24)
	end
	e.Parent = on
	local was = 0
	return function(burning: boolean, size: number)
		e.Enabled = burning
		if burning and math.abs(size - was) > was * 0.06 then
			was = size
			e.Size = steps(m.size, size)
			e.Speed = NumberRange.new(m.speed[1] * size, m.speed[2] * size)
			e.Acceleration = v3(0, (m.rise or 0) * size, 0)
		end
	end
end

local FLAME = { rgb(255, 92, 22), rgb(255, 128, 30), rgb(255, 178, 66) }
local SOOT = { rgb(62, 50, 46), rgb(44, 41, 44), rgb(56, 54, 60) }
-- A fire: a few charred pieces with coals between them, two layers of flame, sparks, and its smoke
function Fx.fire(parent: Instance, seed: number): (Vector3, number, number) -> ()
	local rng = Random.new(seed)
	local char, coals = 4, 3
	local own = {}
	for i = 1, char + coals do
		own[i] = {
			at = v3(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0.02, 0.12), rng:NextNumber(-0.36, 0.36)),
			turn = CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.2), rng:NextNumber(-0.5, 0.5)),
			size = if i <= char
				then v3(rng:NextNumber(0.4, 0.7), rng:NextNumber(0.1, 0.18), rng:NextNumber(0.12, 0.24))
				else v3(rng:NextNumber(0.1, 0.2), 0.05, rng:NextNumber(0.05, 0.1)),
			f = rng:NextNumber(2, 5),
		}
	end
	local parts = bits(parent, "Charred", char + coals, function(p, i)
		return p.block(
			if i <= char then { c = rgb(24, 20, 20), m = M.Slate, t = 1 } else { c = FLAME[1], m = M.Neon, t = 1 },
			v3(1, 1, 1),
			AWAY
		)
	end)
	local on = mount(parent, "Flames")
	local outer = emitter(on, {
		texture = PUFF,
		colors = { rgb(255, 150, 48), rgb(255, 96, 24), rgb(190, 40, 12), rgb(60, 14, 8) },
		size = { 0.55, 1.05, 0.66, 0.12 },
		clear = { 0.7, 0.2, 0.45, 1 },
		life = { 0.45, 0.95 },
		speed = { 1.5, 2.9 },
		rate = 24,
		spread = 9,
		rise = 0.8,
		glow = 1,
		tall = 0.5,
	})
	local inner = emitter(on, {
		texture = PUFF,
		colors = { rgb(255, 232, 160), rgb(255, 186, 78), rgb(255, 110, 28) },
		size = { 0.4, 0.58, 0.1 },
		clear = { 0.4, 0.05, 1 },
		life = { 0.25, 0.55 },
		speed = { 1.2, 2.4 },
		rate = 17,
		spread = 5,
		glow = 1,
		tall = 0.7,
	})
	local embers = emitter(on, {
		texture = SPARK,
		colors = { rgb(255, 210, 120), rgb(255, 110, 30) },
		size = { 0.07, 0.05, 0 },
		clear = { 0, 0, 0.6 },
		life = { 0.8, 1.7 },
		speed = { 1.4, 3.4 },
		rate = 6,
		spread = 26,
		rise = 0.5,
		glow = 1,
	})
	local smoke = emitter(on, {
		texture = PUFF,
		colors = SOOT,
		size = { 0.5, 1.2, 2 },
		clear = { 1, 0.62, 0.8, 1 },
		life = { 1.4, 2.4 },
		speed = { 1.9, 2.7 },
		rate = 5,
		spread = 7,
		rise = 0.2,
	})
	return function(at: Vector3, t: number, size: number)
		local burning = size > 0
		if burning then
			on.Size = v3(size * 0.8, size * 0.2, size * 0.5)
			on.CFrame = cfn(at + v3(0, size * 0.16, 0))
		end
		outer(burning, size)
		inner(burning, size)
		embers(burning, size)
		smoke(burning, size)
		for i, part in parts do
			local o = own[i]
			part.Transparency = if burning then 0 else 1
			if burning then
				part.Size = o.size * size
				part.CFrame = cfn(at + o.at * size) * o.turn
				if part.Material == M.Neon then
					part.Color = rgb(150, 34, 10):Lerp(rgb(255, 128, 40), 0.5 + 0.5 * math.sin(t * o.f + i))
				end
			end
		end
	end
end

-- An explosion: a white-hot heart that shoots out and is gone, then rough smoke that hangs. Fx.blast(parent, seed) -> (at, seconds, size)
function Fx.blast(parent: Instance, seed: number): (Vector3, number, number) -> ()
	local rng = Random.new(seed)
	local on = mount(parent, "Blast")
	local heart = emitter(on, {
		texture = PUFF,
		colors = if Fx.calm
			then { rgb(226, 112, 40), rgb(214, 88, 26), rgb(170, 52, 16), rgb(96, 24, 10) }
			else { rgb(255, 240, 196), rgb(255, 176, 74), rgb(255, 92, 22), rgb(120, 26, 10) },
		size = { 0.34, 0.85, 0.9, 0.44 },
		clear = { 0.35, 0.4, 0.65, 1 },
		life = { 0.28, 0.6 },
		speed = { 0.6, 4.2 },
		rate = 190,
		spread = 180,
		drag = 4,
		glow = if Fx.calm then 0.4 else 1,
		stays = true,
	})
	local cloud = emitter(on, {
		texture = PUFF,
		colors = { rgb(104, 58, 34), rgb(46, 42, 44), rgb(58, 56, 62) },
		size = { 0.46, 1.1, 1.6 },
		clear = { 0.75, 0.22, 0.48, 1 },
		life = { 0.9, 1.9 },
		speed = { 0.4, 3 },
		rate = 95,
		spread = 180,
		drag = 4,
		rise = 0.35,
		stays = true,
	})
	-- bits of what it was
	local own = {}
	for i = 1, 9 do
		own[i] =
			{ dir = rng:NextUnitVector(), fast = rng:NextNumber(1.6, 3.4), size = rng:NextNumber(0.04, 0.09), turn = rng:NextNumber(4, 14) }
	end
	local parts = bits(parent, "Debris", 9, function(p)
		return p.block({ c = rgb(26, 22, 22), m = M.Slate, t = 1 }, ONE, AWAY)
	end)
	return function(at: Vector3, s: number, size: number)
		local first = s > 0 and s < 0.15
		if first then
			on.Size, on.CFrame = ONE * size * 0.22, cfn(at)
		end
		heart(first, size)
		cloud(s > 0.03 and s < 0.24, size)
		for i, part in parts do
			local o = own[i]
			if s <= 0 or s > 0.9 then
				part.Transparency = 1
				continue
			end
			part.Transparency = 0
			part.Size = v3(1, 0.5, 2.2) * o.size * size
			part.CFrame = cfn(at + v3(o.dir.X, math.abs(o.dir.Y) * 1.2, o.dir.Z) * o.fast * size * s * (1 - s * 0.4) - v3(0, 24 * s * s, 0))
				* CFrame.Angles(s * o.turn, s * o.turn * 0.7, i)
		end
	end
end

function Fx.tracers(parent: Instance, count: number, color: Color3): (Vector3, Vector3, number, boolean) -> ()
	local parts = bits(parent, "Tracers", count, function(p)
		return p.block({ c = color, m = M.Neon, t = 1 }, v3(0.13, 0.13, 5), AWAY)
	end)
	return function(a: Vector3, b: Vector3, t: number, on: boolean)
		local way = b - a
		local dir = way.Unit
		local side = dir:Cross(Y).Unit
		for i, part in parts do
			local k = t * 260 / way.Magnitude + (i - 1) / count
			local n = math.floor(k)
			k -= n
			part.Transparency = if on then 0 else 1
			if on then -- two guns, and no two alike
				local spread = side * ((i % 2 * 2 - 1) * 0.9 + math.sin(n * 12.9 + i * 78.2) * 1.3 * k)
					+ Y * math.sin(n * 7.7 + i * 3.1) * 0.9 * k
				local at = a:Lerp(b, k) + spread
				part.CFrame = CFrame.lookAt(at, at + dir)
			end
		end
	end
end

function Fx.sparks(parent: Instance, count: number, seed: number, color: Color3?): (Vector3, number, Vector3, number) -> ()
	local rng = Random.new(seed)
	local parts = bits(parent, "Sparks", count, function(p, i)
		return p.block({ c = color or FLAME[i % 3 + 1], m = if color then M.Wood else M.Neon, t = 1 }, ONE, AWAY)
	end)
	local own = {}
	for i = 1, count do
		own[i] = {
			dir = rng:NextUnitVector(),
			fast = rng:NextNumber(0.35, 1.1),
			life = rng:NextNumber(0.45, 1.1),
			wide = rng:NextNumber(0.06, 0.13),
		}
	end
	return function(at: Vector3, s: number, away: Vector3, speed: number)
		for i, part in parts do
			local o = own[i]
			if s <= 0 or s >= o.life then
				part.Transparency = 1
				continue
			end
			local vel = (away + o.dir * 0.75) * speed * o.fast
			local slow = 1 - s * 0.35
			local spot = at + vel * s * slow - v3(0, 22 * s * s, 0)
			local go = vel * (1 - s * 0.7) - v3(0, 44 * s, 0)
			local k = 1 - s / o.life
			part.Transparency = 0
			part.Size = if color
				then v3(o.wide * 1.6, o.wide, o.wide * 9)
				else v3(o.wide, o.wide, math.clamp(go.Magnitude * 0.04, 0.3, 1.5)) * (0.35 + 0.65 * k)
			part.CFrame = CFrame.lookAt(spot, spot + go) * (if color then CFrame.Angles(s * 9 * o.fast, s * 13, 0) else CFrame.identity)
		end
	end
end

function Fx.shards(parent: Instance, count: number, seed: number, spot: (Random) -> (Vector3, Vector3)): (CFrame, number) -> ()
	local rng = Random.new(seed)
	local own = {}
	for i = 1, count do
		local at, vel = spot(rng)
		own[i] = {
			at = at,
			vel = vel,
			turn = v3(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6)),
			size = rng:NextNumber(0.7, 1.7),
		}
	end
	local parts = bits(parent, "Glass", count, function(p, i)
		local o = own[i]
		-- no Glass material: it hides what is see-through behind it. Every fourth catches the light
		local look: Pen.Look = if i % 4 == 0
			then { c = rgb(255, 214, 170), m = M.Neon, t = 1 }
			else { c = rgb(186, 214, 222), r = 0.4, t = 1 }
		if i % 2 == 0 then
			return p.wedge(look, v3(0.12, 2.6 * o.size, 1.5 * o.size), AWAY)
		end
		return p.block(look, v3(1.4 * o.size, 2 * o.size, 0.12), AWAY)
	end)
	return function(origin: CFrame, s: number)
		for i, part in parts do
			local o = own[i]
			if s <= 0 or s > 1.7 then
				part.Transparency = 1
				continue
			end
			part.Transparency = if i % 4 == 0 then 0.25 else 0.35
			part.CFrame = origin
				* cfn(o.at + o.vel * s - v3(0, 26 * s * s, 0))
				* CFrame.Angles(o.turn.X * s + i, o.turn.Y * s, o.turn.Z * s)
		end
	end
end

function Fx.trail(parent: Instance, burning: boolean): ((number) -> Vector3, number, number, number, number) -> ()
	local on = mount(parent, "Trail")
	local smoke = emitter(on, {
		texture = PUFF,
		colors = SOOT,
		size = { 0.6, 1.5, 2.4 },
		clear = { 0.7, 0.2, 0.45, 1 },
		life = { 1, 1.7 },
		speed = { 0.2, 0.7 },
		rate = 34,
		spread = 180,
		rise = 0.7,
		stays = true,
	})
	local flame = emitter(on, {
		texture = PUFF,
		colors = { rgb(255, 214, 130), rgb(255, 120, 34), rgb(130, 28, 10) },
		size = { 0.7, 0.9, 0.3 },
		clear = { 0.3, 0.3, 1 },
		life = { 0.18, 0.4 },
		speed = { 0.2, 1 },
		rate = 34,
		spread = 180,
		glow = 1,
		stays = true,
	})
	return function(path: (number) -> Vector3, t: number, since: number, till: number, wide: number)
		local flying = t >= since and t <= till
		if flying then
			on.Size, on.CFrame = ONE * wide * 0.4, cfn(path(t))
		end
		smoke(flying, wide)
		flame(flying and burning, wide)
	end
end

-- Spray torn off the water behind a plane. Fx.spray(parent, color) -> (at, on, size)
function Fx.spray(parent: Instance, color: Color3): (Vector3, boolean, number) -> ()
	local on = mount(parent, "Spray")
	local mist = emitter(on, {
		texture = PUFF,
		colors = { color, color },
		size = { 0.5, 1.4, 2 },
		clear = { 0.75, 0.6, 1 },
		life = { 0.4, 0.9 },
		speed = { 0.8, 2.4 },
		rate = 34,
		spread = 40,
		drag = 2,
		stays = true,
	})
	return function(at: Vector3, flying: boolean, size: number)
		if flying then
			on.Size, on.CFrame = v3(1.6, 0.2, 1) * size, cfn(at)
		end
		mist(flying, size)
	end
end

-- Rain, or driven snow: streaks that are there at once, whenever the shot begins. Fx.fall(parent, count, seed, snow) -> (middle, clock, how much)
function Fx.fall(parent: Instance, count: number, seed: number, snow: boolean, color: Color3): (Vector3, number, number) -> ()
	local rng = Random.new(seed)
	local BOX = if snow then v3(22, 12, 20) else v3(44, 30, 34)
	local vel = if snow then v3(13, -5, -2) else v3(-7, -58, 0)
	local parts = bits(parent, "Fall", count, function(p)
		return p.block({ c = color, m = M.Neon, t = 1 }, if snow then v3(0.045, 0.045, 0.16) else v3(0.045, 0.045, 1.7), AWAY)
	end)
	local own = {}
	for i = 1, count do
		own[i] = { v3(rng:NextNumber(), rng:NextNumber(), rng:NextNumber()), rng:NextNumber(0.75, 1.2) }
	end
	return function(middle: Vector3, t: number, much: number)
		for i, part in parts do
			if much <= 0 then
				part.Transparency = 1
				continue
			end
			local at: Vector3, fast: number = own[i][1] :: any, own[i][2] :: any
			local x, y, z =
				(at.X + t * vel.X * fast / BOX.X) % 1, (at.Y + t * vel.Y * fast / BOX.Y) % 1, (at.Z + t * vel.Z * fast / BOX.Z) % 1
			local spot = middle
				+ (v3(x, y, z) - v3(0.5, 0.5, 0.5)) * BOX
				+ (if snow then v3(0, math.sin(t * 3 * fast + i) * 0.5, math.cos(t * 2.3 + i) * 0.5) else Vector3.zero)
			part.Transparency = 1 - much * (if i % 3 == 0 then 1 else 0.6)
			part.CFrame = CFrame.lookAt(spot, spot + vel)
		end
	end
end

function Fx.search(parent: Instance, wide: number, grow: number, color: Color3): (Vector3, Vector3, number) -> ()
	local beam = Props.beam(parent, color, wide, grow, 0.72)
	local core = Props.beam(parent, color, wide * 0.6, grow * 0.35, 0.74)
	return function(a: Vector3, b: Vector3, bright: number)
		beam(a, b, bright)
		core(a, b, bright)
	end
end

-- What hangs in the air: glowing ash, or dust in the light. Fx.air(parent, count, seed, hot) -> (middle, clock, how much)
function Fx.air(parent: Instance, count: number, seed: number, hot: boolean): (Vector3, number, number) -> ()
	local rng = Random.new(seed)
	local parts = bits(parent, "Air", count, function(p, i)
		local c = if not hot then rgb(196, 214, 226) elseif i % 3 == 0 then rgb(255, 150, 60) else rgb(96, 90, 92)
		local size = rng:NextNumber(0.025, 0.06)
		return p.block({ c = c, m = if not hot or i % 3 == 0 then M.Neon else M.Slate, t = 1 }, v3(size, size * 0.5, size * 1.5), AWAY)
	end)
	local own = {}
	for i = 1, count do
		own[i] = { v3(rng:NextNumber(), rng:NextNumber(), rng:NextNumber()), rng:NextNumber(0.5, 1.4), rng:NextNumber(0, 6) }
	end
	local BOX = v3(17, 9, 17)
	return function(middle: Vector3, t: number, much: number)
		for i, part in parts do
			local o = own[i]
			if much <= 0 then
				part.Transparency = 1
				continue
			end
			local at: Vector3, fast: number, turn: number = o[1] :: any, o[2] :: any, o[3] :: any
			local x, y, z =
				(at.X + t * 0.05 * fast) % 1, (at.Y + t * (if hot then 0.06 else -0.025) * fast) % 1, (at.Z + t * 0.03 * fast) % 1
			local edge = math.min(x, y, z, 1 - x, 1 - y, 1 - z) -- it comes and goes softly
			part.Transparency = 1 - math.min(edge * 7, 1) * much * (if hot then 0.9 else 0.5)
			part.CFrame = cfn(
				middle
					+ (v3(x, y, z) - v3(0.5, 0.5, 0.5)) * BOX
					+ v3(math.sin(t * fast + turn) * 0.4, 0, math.cos(t * fast * 0.8 + turn) * 0.4)
			) * CFrame.Angles(t * fast * 1.3 + turn, t * fast, turn)
		end
	end
end

return Fx
