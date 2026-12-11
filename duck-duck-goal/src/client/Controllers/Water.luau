--!strict
-- Water effects, all local (the surface itself is terrain water, filled by ArenaBuilder): every
-- water effect on ducks and the ball (graphics spec 2): crown splashes made of flipbook water
-- sheets, droplet streaks and a little mist, foam rings, wakes, bow spray, boost rooster tails,
-- the ball's speed trail and bubbles under water, plus a dive entry splash and a white burst
-- column when a duck shoots out of a deep dive.
-- Water particles are lit by the sun (LightInfluence 1) and never glow (LightEmission 0).
-- Physics still uses the flat surface at Geo.WaterY; the waves are visual and small.
-- Counts, rates and the duck effects' lifetimes follow the graphics tier (Quality: Low runs about
-- a third of the particles, no boost foam trail or tail mist, half lifetimes). Nothing runs while
-- the home menu is up.
-- Ball heat comet (Config.BallHeat): while the server's ball attribute Heat (0..1, set after a
-- screamer) is up, a wide flame-orange-to-pink trail, embers and a rim glow tinted by the last
-- toucher's team follow the ball (Low: the trail only). SPLOOSH! words (ComicWords) on a dive
-- burst and a hard ball landing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local BallFx = require(script.Parent:WaitForChild("BallFx"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local ComicWords = require(script.Parent:WaitForChild("ComicWords"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local W = Config.Water
local S = W.Splash
local SPLASH_SOUND_GAP = S.SoundGap
local BIG_SPLASH_POWER = S.BigSoundPower
local lastSplashSound = 0

local Water = {}

-- built-in fallbacks until the generated textures are uploaded (Config.Textures)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function hasTexture(name: string): boolean
	local id = Config.Textures[name]
	return id ~= nil and string.match(id, "%d+") ~= nil
end

local HAS_SHEET = hasTexture("SplashSheet4x4")
-- without the flipbook sheet, the fallback is one soft puff (a 4x4 grid of smoke would look broken)
local SHEET = Config.texture("SplashSheet4x4", SMOKE)
local STREAK = Config.texture("DropletStreak", SPARK)
local MIST = Config.texture("SprayMist", SMOKE)
local FOAM_RING = Config.texture("FoamRing", SMOKE)
local FOAM_CHUNK = Config.texture("FoamChunk", SMOKE)
local BUBBLE = Config.texture("Bubble", SPARK)

local SPRAY_COLOR = ColorSequence.new(W.SprayColorA, W.SprayColorB)
local FOAM_COLOR = ColorSequence.new(W.FoamColor)
local SQUASH = NumberSequence.new(W.StreakSquash)

local fx: Folder

-- particle count for the current graphics tier
local function n(count: number): number
	return math.max(1, math.floor(count * Quality.scale()))
end

-- body emitters' full lifetimes, scaled by the tier's Lifetime (applyLifetimes)
local baseLife: { [ParticleEmitter]: NumberRange } = setmetatable({}, { __mode = "k" }) :: any
local function life(e: ParticleEmitter, range: NumberRange)
	baseLife[e] = range
	local k = Quality.get().Lifetime
	e.Lifetime = NumberRange.new(range.Min * k, range.Max * k)
end

----------------------------------------------------------------------------------------------------
-- emitters
----------------------------------------------------------------------------------------------------

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function fade(start: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, start),
		NumberSequenceKeypoint.new(0.6, math.min(1, start + 0.3)),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Size sequences scaled by splash power, cached per step so splashes don't build new ones.
local sizeCache: { [string]: NumberSequence } = {}
local function scaledSize(pair: { number }, p: number, key: string): NumberSequence
	local step = math.clamp(math.floor(math.sqrt(p) * 8 + 0.5), 1, 24) -- 1/8 steps of p^0.5
	local k = key .. step
	local s = sizeCache[k]
	if not s then
		local f = step / 8
		s = seq(pair[1] * f, pair[2] * f)
		sizeCache[k] = s
	end
	return s
end

-- Common setup for every water particle: sun-lit, no glow.
local function emitter(parent: Instance, texture: string, color: ColorSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = color
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
	return e
end

-- Long droplet streaks that point along their flight.
local function streaks(parent: Instance): ParticleEmitter
	local e = emitter(parent, STREAK, SPRAY_COLOR)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Squash = SQUASH
	return e
end

-- Flat ring of foam lying on the surface.
local function foamRing(parent: Instance): ParticleEmitter
	local e = emitter(parent, FOAM_RING, FOAM_COLOR)
	e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	e.Speed = NumberRange.new(0.01, 0.02)
	e.SpreadAngle = Vector2.zero
	e.Rotation = NumberRange.new(0, 360)
	return e
end

type Kit = {
	Holder: Part,
	SheetAtt: Attachment,
	Sheet: ParticleEmitter, -- clear fan-shaped water sheet (flipbook)
	Drops: ParticleEmitter, -- droplet streaks flying up and out
	Column: ParticleEmitter, -- tall narrow streaks (ball dropping in)
	Spray: ParticleEmitter, -- streaks in every direction (hits in the air)
	Mist: ParticleEmitter, -- a little light mist
	BubbleAtt: Attachment,
	BubbleBurst: ParticleEmitter, -- a puff of bubbles under the surface (dive entry)
	Ring: ParticleEmitter, -- foam ring left on the surface
	Ripple: ParticleEmitter, -- small foam ring (touches, bobbing)
	Foam: ParticleEmitter, -- churned foam patch
}

local function holderPart(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Parent = fx
	return p
end

local function makeKit(): Kit
	local holder = holderPart("SplashKit")
	local att = Instance.new("Attachment")
	att.Parent = holder
	local sheetAtt = Instance.new("Attachment")
	sheetAtt.Name = "Sheet"
	sheetAtt.Parent = holder

	local sheet = emitter(sheetAtt, SHEET, SPRAY_COLOR)
	sheet.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	sheet.Size = seq(S.SheetSize[1], S.SheetSize[2])
	sheet.Lifetime = S.SheetLifetime
	sheet.Speed = NumberRange.new(0.5)
	sheet.SpreadAngle = Vector2.zero
	sheet.Rotation = NumberRange.new(-10, 10)
	if HAS_SHEET then
		sheet.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		sheet.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		sheet.FlipbookFramerate = NumberRange.new(16 / S.SheetLifetime.Max, 16 / S.SheetLifetime.Min)
		sheet.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.8, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
	else
		sheet.Transparency = fade(0.45)
	end

	local drops = streaks(att)
	drops.Size = seq(S.DropSize[1], S.DropSize[2])
	drops.Transparency = fade(0.2)
	drops.Lifetime = NumberRange.new(0.6, 1.1)
	drops.Speed = S.DropSpeed
	drops.SpreadAngle = Vector2.new(S.DropSpread, S.DropSpread)
	drops.Acceleration = Vector3.new(0, -100, 0)
	drops.Drag = 0.5

	local column = streaks(att)
	column.Name = "Column"
	column.Size = seq(S.DropSize[1] * 1.6, S.DropSize[2] * 1.6)
	column.Transparency = fade(0.15)
	column.Lifetime = NumberRange.new(0.9, 1.4)
	column.Speed = S.ColumnSpeed
	column.SpreadAngle = Vector2.new(10, 10)
	column.Acceleration = Vector3.new(0, -100, 0)
	column.Drag = 0.5

	local spray = streaks(att)
	spray.Name = "Spray"
	spray.Size = seq(S.DropSize[1], S.DropSize[2])
	spray.Transparency = fade(0.2)
	spray.Lifetime = NumberRange.new(0.4, 0.8)
	spray.Speed = NumberRange.new(20, 55)
	spray.SpreadAngle = Vector2.new(180, 180)
	spray.Acceleration = Vector3.new(0, -90, 0)
	spray.Drag = 1

	local mist = emitter(att, MIST, SPRAY_COLOR)
	mist.Size = seq(S.MistSize[1], S.MistSize[2])
	mist.Transparency = seq(0.55, 1)
	mist.Lifetime = NumberRange.new(0.8, 1.2)
	mist.Speed = NumberRange.new(3, 8)
	mist.SpreadAngle = Vector2.new(70, 70)
	mist.Drag = 2
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-30, 30)

	-- bubbles puffed out under the surface when a duck dives in
	local bubbleAtt = Instance.new("Attachment")
	bubbleAtt.Name = "Bubbles"
	bubbleAtt.Position = Vector3.new(0, -2.5, 0)
	bubbleAtt.Parent = holder
	local bubbleBurst = emitter(bubbleAtt, BUBBLE, ColorSequence.new(Color3.new(1, 1, 1)))
	bubbleBurst.Name = "BubbleBurst"
	bubbleBurst.LightInfluence = 0.6
	bubbleBurst.Size = seq(0.35, 0.7)
	bubbleBurst.Transparency = seq(0.1, 0.6)
	bubbleBurst.Lifetime = NumberRange.new(0.8, 1.6)
	bubbleBurst.Speed = NumberRange.new(4, 12)
	bubbleBurst.SpreadAngle = Vector2.new(180, 180)
	bubbleBurst.Acceleration = Vector3.new(0, 14, 0)
	bubbleBurst.Drag = 2

	local ring = foamRing(att)
	ring.Size = seq(S.RingSize[1], S.RingSize[2])
	ring.Transparency = seq(0.2, 1)
	ring.Lifetime = NumberRange.new(1.8, 2.4)

	local ripple = foamRing(att)
	ripple.Name = "Ripple"
	ripple.Size = seq(1, 6)
	ripple.Transparency = seq(0.5, 1)
	ripple.Lifetime = NumberRange.new(1, 1.4)

	local foam = emitter(att, FOAM_CHUNK, FOAM_COLOR)
	foam.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	foam.Size = seq(2.5, 7)
	foam.Transparency = fade(0.25)
	foam.Lifetime = NumberRange.new(1.4, 2.2)
	foam.Speed = NumberRange.new(0.01, 0.02)
	foam.SpreadAngle = Vector2.zero
	foam.Rotation = NumberRange.new(0, 360)
	foam.RotSpeed = NumberRange.new(-20, 20)

	return {
		Holder = holder,
		SheetAtt = sheetAtt,
		Sheet = sheet,
		Drops = drops,
		Column = column,
		Spray = spray,
		Mist = mist,
		BubbleAtt = bubbleAtt,
		BubbleBurst = bubbleBurst,
		Ring = ring,
		Ripple = ripple,
		Foam = foam,
	}
end

-- a small pool of kits, so overlapping splashes don't move each other's emitters
local kits: { Kit } = {}
local nextKit = 1

local function kit(): Kit
	local k = kits[nextKit]
	nextKit = nextKit % #kits + 1
	return k
end

local function surfaceAt(pos: Vector3): Vector3
	return Vector3.new(pos.X, Geo.WaterY + 0.25, pos.Z)
end

-- Big splash where something hits the water. power ~ 0.3 (plop) .. 3 (cannonball).
-- big = the ball: a wider sheet, a tall column of streaks and a bigger foam ring.
function Water.splash(pos: Vector3, power: number, big: boolean?)
	local k = kit()
	local p = math.clamp(power, 0.2, 3.5)
	k.Holder.CFrame = CFrame.new(surfaceAt(pos))
	local sheetPair = if big then S.BallSheetSize else S.SheetSize
	local sheetSize = scaledSize(sheetPair, p, if big then "bs" else "s")
	k.Sheet.Size = sheetSize
	-- the fan's foot sits low in each sheet frame: lift the particle so the foot is at the surface
	k.SheetAtt.Position = Vector3.new(0, sheetSize.Keypoints[1].Value * 0.3, 0)
	k.Sheet:Emit(2)
	k.Drops:Emit(n(S.Drops + S.DropsPerPower * p))
	k.Mist:Emit(n(S.Mist + S.MistPerPower * p))
	k.Ring.Size = scaledSize(if big then S.BallRingSize else S.RingSize, p, if big then "br" else "r")
	k.Ring:Emit(1)
	k.Foam:Emit(n(1 + 2 * p))
	if big then
		k.Column.Speed = S.ColumnSpeed
		k.Column:Emit(n(S.BallColumn))
	end
end

-- A duck plunging in from the surface: a narrower sheet, a ring, a few drops and a puff of bubbles
-- under the water. power ~ 0.4 .. 2.
function Water.diveSplash(pos: Vector3, power: number)
	local k = kit()
	local p = math.clamp(power, 0.3, 2)
	k.Holder.CFrame = CFrame.new(surfaceAt(pos))
	local sheetSize = scaledSize(S.SheetSize, p * S.DiveSheetScale * S.DiveSheetScale, "d")
	k.Sheet.Size = sheetSize
	k.SheetAtt.Position = Vector3.new(0, sheetSize.Keypoints[1].Value * 0.3, 0)
	k.Sheet:Emit(1)
	k.Drops:Emit(n(S.DiveDrops * p))
	k.Ring.Size = scaledSize(S.RingSize, p, "r")
	k.Ring:Emit(1)
	k.Foam:Emit(n(1 + p))
	k.BubbleBurst:Emit(n(S.DiveBubbles * p))
end

-- A duck shooting out of a deep dive: a tall white column round it on top of a big crown splash.
-- power ~ 0.6 (shallow) .. 1 (from the floor).
function Water.burst(pos: Vector3, power: number)
	local p = math.clamp(power, 0.3, 1.2)
	Water.splash(pos, S.BurstPower * p)
	local k = kit()
	k.Holder.CFrame = CFrame.new(surfaceAt(pos))
	k.Column.Speed = S.BurstColumnSpeed
	k.Column:Emit(n(S.BurstColumn * p))
	k.Mist:Emit(n(3 * p))
end

-- A small foam ring on the surface (bobbing, small touches).
function Water.ripple(pos: Vector3)
	local k = kit()
	k.Holder.CFrame = CFrame.new(surfaceAt(pos))
	k.Ripple:Emit(1)
end

-- Droplet streaks in the air (ball hits, goal).
function Water.spray(pos: Vector3, amount: number)
	local k = kit()
	k.Holder.CFrame = CFrame.new(pos)
	k.Spray:Emit(n(amount))
	k.Mist:Emit(math.min(4, n(amount / 20)))
end

----------------------------------------------------------------------------------------------------
-- bodies: ducks and the ball
----------------------------------------------------------------------------------------------------

type Body = {
	Root: BasePart,
	Model: Model,
	IsBall: boolean,
	Radius: number,
	LastY: number,
	NextRipple: number,
	MaxDepth: number, -- deepest point since the body last broke the surface (burst-out splash)
	LastSplash: number, -- os.clock() of the last surface splash (no double splash on a dive)
	Holder: Part, -- unrotated, follows the body on the surface (the ball spins)
	BubbleAtt: Attachment,
	Wake: ParticleEmitter,
	BoostFoam: ParticleEmitter?, -- ducks only: long white foam trail while boosting
	Ring: ParticleEmitter,
	Bow: ParticleEmitter,
	Tail: ParticleEmitter?,
	TailMist: ParticleEmitter?,
	Bubbles: ParticleEmitter,
	TrailHolder: Part?, -- ball only: unrotated, follows the ball's centre
	Trail: Trail?,
	TrailOn: boolean,
	HeatTrail: Trail?, -- ball only: the comet after a screamer
	Embers: ParticleEmitter?,
	Glow: PointLight?,
	HeatStep: number, -- heat bucket last written (-1 = off)
	On: { [ParticleEmitter]: number }, -- last Rate written
}
local bodies: { [BasePart]: Body } = {}

local function newBody(root: BasePart, model: Model, isBall: boolean): Body
	local r = if isBall then Config.Ball.Radius else Config.Duck.Radius
	-- holder that never rotates, kept on the surface under the body
	local holder = holderPart("BodyWater")
	holder.CFrame = CFrame.new(surfaceAt(root.Position))
	local wakeAtt = Instance.new("Attachment")
	wakeAtt.Name = "WaterWake"
	wakeAtt.Parent = holder
	local bubbleAtt = Instance.new("Attachment")
	bubbleAtt.Name = "Bubbles"
	bubbleAtt.Parent = holder

	-- wake: churned foam left behind on the surface (2.3)
	local wake = emitter(wakeAtt, FOAM_CHUNK, FOAM_COLOR)
	wake.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wake.Size = seq(r * 0.8, r * 2.2)
	wake.Transparency = seq(0.25, 1)
	life(wake, NumberRange.new(1.6, 2.4))
	wake.Speed = NumberRange.new(0.01, 0.02)
	wake.SpreadAngle = Vector2.zero
	wake.Rotation = NumberRange.new(0, 360)
	wake.LockedToPart = false

	-- boost foam trail (ducks only): a long, dense white streak of churned foam (clip3)
	local boostFoam: ParticleEmitter? = nil
	if not isBall then
		local bf = emitter(wakeAtt, FOAM_CHUNK, FOAM_COLOR)
		bf.Name = "BoostFoam"
		bf.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		bf.Size = seq(r * 1.1, r * 2.8)
		bf.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		life(bf, W.Wake.BoostLifetime)
		bf.Speed = NumberRange.new(0.01, 0.02)
		bf.SpreadAngle = Vector2.zero
		bf.Rotation = NumberRange.new(0, 360)
		boostFoam = bf
	end

	-- thin spreading rings either side of the wake (and while bobbing)
	local ring = foamRing(wakeAtt)
	ring.Size = seq(r, r * 4)
	ring.Transparency = seq(0.45, 1)
	life(ring, NumberRange.new(1.2, 1.6))

	-- bow spray: a low curtain of droplets thrown sideways when fast (2.5)
	local bow = streaks(wakeAtt)
	bow.Size = seq(0.45, 0.2)
	bow.Transparency = fade(0.2)
	life(bow, NumberRange.new(0.35, 0.6))
	bow.Speed = NumberRange.new(10, 18)
	bow.SpreadAngle = Vector2.new(70, 25)
	bow.Acceleration = Vector3.new(0, -70, 0)

	-- boost rooster tail (ducks only): streaks plus a little mist, back and up (2.4)
	local tail: ParticleEmitter? = nil
	local tailMist: ParticleEmitter? = nil
	if not isBall then
		local tailAtt = Instance.new("Attachment")
		tailAtt.Name = "WaterTail"
		tailAtt.Position = Vector3.new(0, -0.6, 1.9)
		tailAtt.Orientation = Vector3.new(-30, 0, 0) -- tilt the Back direction upward
		tailAtt.Parent = root
		local t = streaks(tailAtt)
		t.Size = seq(0.6, 0.25)
		t.Transparency = fade(0.2)
		life(t, NumberRange.new(0.5, 0.8))
		t.Speed = NumberRange.new(22, 34)
		t.SpreadAngle = Vector2.new(10, 22)
		t.Acceleration = Vector3.new(0, -90, 0)
		t.EmissionDirection = Enum.NormalId.Back
		local m = emitter(tailAtt, MIST, SPRAY_COLOR)
		m.Name = "TailMist"
		m.Size = seq(1.5, 5)
		m.Transparency = seq(0.35, 1)
		life(m, NumberRange.new(0.4, 0.6))
		m.Speed = NumberRange.new(14, 22)
		m.SpreadAngle = Vector2.new(12, 18)
		m.Acceleration = Vector3.new(0, -40, 0)
		m.Drag = 2
		m.Rotation = NumberRange.new(0, 360)
		m.EmissionDirection = Enum.NormalId.Back
		tail = t
		tailMist = m
	end

	-- bubbles while under water (2.9)
	local bubbles = emitter(bubbleAtt, BUBBLE, ColorSequence.new(Color3.new(1, 1, 1)))
	bubbles.LightInfluence = 0.6
	bubbles.Size = seq(0.3, 0.55)
	bubbles.Transparency = seq(0.1, 0.6)
	life(bubbles, NumberRange.new(0.8, 1.4))
	bubbles.Speed = NumberRange.new(3, 6)
	bubbles.SpreadAngle = Vector2.new(30, 30)
	bubbles.Acceleration = Vector3.new(0, 10, 0)

	-- ball speed blur: a faint white trail when it's flying fast (2.7)
	local trailHolder: Part? = nil
	local trail: Trail? = nil
	local heatTrail: Trail? = nil
	local embers: ParticleEmitter? = nil
	local glow: PointLight? = nil
	if isBall then
		local th = holderPart("BallTrail")
		th.CFrame = CFrame.new(root.Position)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, r * 0.75, 0)
		a0.Parent = th
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -r * 0.75, 0)
		a1.Parent = th
		local bt = W.BallTrail
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.FaceCamera = true
		tr.Lifetime = bt.Lifetime
		tr.WidthScale = seq(1, 0)
		tr.Transparency = seq(bt.Transparency, 1)
		tr.Color = ColorSequence.new(Color3.new(1, 1, 1))
		tr.LightEmission = bt.LightEmission
		tr.LightInfluence = 0.5
		tr.Enabled = false
		tr.Parent = th
		trailHolder = th
		trail = tr
		-- heat comet: a wide trail, embers and a glow, all off until Heat is up
		local H = Config.BallHeat
		local h0 = Instance.new("Attachment")
		h0.Position = Vector3.new(0, H.Width / 2, 0)
		h0.Parent = th
		local h1 = Instance.new("Attachment")
		h1.Position = Vector3.new(0, -H.Width / 2, 0)
		h1.Parent = th
		local ht = Instance.new("Trail")
		ht.Name = "HeatTrail"
		ht.Attachment0 = h0
		ht.Attachment1 = h1
		ht.FaceCamera = true
		ht.Lifetime = H.Lifetime
		ht.WidthScale = seq(1, 0.2)
		ht.Color = ColorSequence.new(H.Top, H.Bottom)
		ht.LightEmission = 0.6
		ht.LightInfluence = 0
		ht.Enabled = false
		ht.Parent = th
		heatTrail = ht
		local em = emitter(th, SPARK, ColorSequence.new(H.Top, H.Bottom))
		em.Name = "Embers"
		em.LightEmission = 1
		em.LightInfluence = 0
		em.Size = seq(0.6, 0)
		em.Transparency = seq(0, 1)
		em.Lifetime = NumberRange.new(0.4, 0.7)
		em.Speed = NumberRange.new(8, 14) -- out past the ball's skin
		em.SpreadAngle = Vector2.new(180, 180)
		em.Acceleration = Vector3.new(0, 8, 0)
		embers = em
		local gl = Instance.new("PointLight")
		gl.Name = "HeatGlow"
		gl.Range = H.GlowRange
		gl.Brightness = 0
		gl.Shadows = false
		gl.Enabled = false
		gl.Parent = th
		glow = gl
	end

	return {
		Root = root,
		Model = model,
		IsBall = isBall,
		Radius = r,
		LastY = root.Position.Y,
		NextRipple = 0,
		MaxDepth = 0,
		LastSplash = 0,
		Holder = holder,
		BubbleAtt = bubbleAtt,
		Wake = wake,
		BoostFoam = boostFoam,
		Ring = ring,
		Bow = bow,
		Tail = tail,
		TailMist = tailMist,
		Bubbles = bubbles,
		TrailHolder = trailHolder,
		Trail = trail,
		TrailOn = false,
		HeatTrail = heatTrail,
		Embers = embers,
		Glow = glow,
		HeatStep = -1,
		On = {},
	}
end

local function dropBody(root: BasePart)
	local b = bodies[root]
	if not b then
		return
	end
	bodies[root] = nil
	b.Holder:Destroy()
	local th = b.TrailHolder
	if th then
		th:Destroy()
	end
end

local function addBody(model: Model, isBall: boolean)
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or bodies[root] or not model.Parent then
		return
	end
	bodies[root] = newBody(root, model, isBall)
	model.Destroying:Connect(function()
		dropBody(root)
	end)
end

local function setRate(b: Body, e: ParticleEmitter, rate: number)
	rate = if rate > 0 then math.max(1, rate * Quality.scale()) else 0
	if b.On[e] ~= rate then
		b.On[e] = rate
		e.Rate = rate
	end
end

-- ball trail colour tier by speed (Config.Juice.TrailColors, fastest first)
local trailTiers: { [Trail]: number } = setmetatable({}, { __mode = "k" }) :: any
local function trailTier(speed: number): number
	local list = Config.Juice.TrailColors
	for i, entry in list do
		if speed >= entry.Speed then
			return i
		end
	end
	return #list
end

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

-- the last ball toucher's team (BallHit names the duck): tints the heat glow
local lastTouchTeam = ""

local function heatOf(b: Body): number
	local v = b.Model:GetAttribute("Heat")
	if type(v) ~= "number" then
		v = b.Root:GetAttribute("Heat")
	end
	return if type(v) == "number" then math.clamp(v, 0, 1) else 0
end

local function updateHeat(b: Body, heatTrail: Trail, tier: Config.QualityTier)
	local H = Config.BallHeat
	local heat = heatOf(b)
	-- quantised so the trail's sequences are only rebuilt a few times per screamer
	local step = if heat >= H.MinHeat then math.ceil(heat * 5) else -1
	if step == b.HeatStep then
		return
	end
	b.HeatStep = step
	local on = step > 0
	heatTrail.Enabled = on
	if on then
		local fade = 1 - step / 5
		heatTrail.Transparency = seq(0.1 + fade * 0.6, 1)
	end
	local full = tier.Name ~= "Low"
	local em = b.Embers
	if em then
		setRate(b, em, if on and full then H.Embers * step / 5 else 0)
	end
	local gl = b.Glow
	if gl then
		gl.Enabled = on and full
		if on and full then
			local team = Config.Teams[lastTouchTeam]
			gl.Color = if team then team.Color:Lerp(H.Top, 0.35) else H.Top
			gl.Brightness = H.GlowBrightness * step / 5
		end
	end
end

-- Home menu: every body effect off (once), nothing updated.
local idle = false
local function goIdle()
	for _, b in bodies do
		for e in b.On do
			setRate(b, e, 0)
		end
		local trail = b.Trail
		if trail then
			trail.Enabled = false
			b.TrailOn = false
		end
		local ht = b.HeatTrail
		if ht then
			ht.Enabled = false
			b.HeatStep = -1
		end
		local gl = b.Glow
		if gl then
			gl.Enabled = false
		end
	end
end

local function updateBodies()
	if Quality.inMenu() then
		if not idle then
			idle = true
			goIdle()
		end
		return
	end
	idle = false
	local tier = Quality.get()
	local now = os.clock()
	table.clear(moveParts)
	table.clear(moveFrames)
	local wk, bw = W.Wake, W.Bow
	for root, b in bodies do
		if not root:IsDescendantOf(Workspace) then
			dropBody(root)
			continue
		end
		local pos = root.Position
		local vel = root.AssemblyLinearVelocity
		local r = b.Radius
		local inPool = Geo.signedDistance(pos) < 0
		local bottom = pos.Y - r
		local depth = Geo.WaterY - pos.Y
		local touching = inPool and bottom < Geo.WaterY + 0.3 and pos.Y > Geo.WaterY - r * 1.2
		local hSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude

		-- crossing the surface fast: splash (entering) or a smaller one (leaving)
		local refY = Geo.WaterY + (if b.IsBall then r * 0.45 else r * 0.2)
		if inPool and (b.LastY - refY) * (pos.Y - refY) < 0 then
			local vy = math.abs(vel.Y)
			local entering = pos.Y < b.LastY
			if not b.IsBall and not entering and b.MaxDepth >= S.BurstMinDepth and vy > W.SplashSpeed then
				-- shooting out of a deep dive: white column (trailer 2.8 s)
				Water.burst(pos, math.clamp(b.MaxDepth / math.max(1, Geo.WaterY - Geo.FloorY), 0.5, 1))
				ComicWords.pop("Sploosh", pos + Vector3.new(0, 5, 0))
				b.LastSplash = now
			else
				-- the ball slamming in at a slant (near the wall) throws a big fan too (clip3)
				local hit = if b.IsBall and entering then vy + hSpeed * S.BallSlant else vy
				if hit > W.SplashSpeed then
					local mass = if b.IsBall then 1.6 else 1
					local power = (hit / 35) * mass * (if entering then 1 else 0.6)
					Water.splash(pos, power, b.IsBall and entering)
					if now - lastSplashSound > SPLASH_SOUND_GAP then
						lastSplashSound = now
						local big = (b.IsBall and entering) or power >= BIG_SPLASH_POWER
						Audio.playAt(if big then "BigSplash" else "Splash", pos)
					end
					if b.IsBall and entering and hit >= Config.ComicWords.BallSploosh and now - b.LastSplash > 0.8 then
						ComicWords.pop("Sploosh", pos + Vector3.new(0, r + 4, 0))
					end
					b.LastSplash = now
				end
			end
		end
		-- a duck plunging under from the surface (a dive, not a fall from the air: that splashed above)
		local diveY = Geo.WaterY - S.DiveDepth
		if
			inPool
			and not b.IsBall
			and b.LastY > diveY
			and pos.Y <= diveY
			and vel.Y < -S.DiveSpeed
			and now - b.LastSplash > 0.4
		then
			Water.diveSplash(pos, -vel.Y / 40)
			b.LastSplash = now
		end
		if inPool and depth > 0 then
			b.MaxDepth = math.max(b.MaxDepth, depth)
		elseif not inPool or pos.Y > refY + 0.5 or math.abs(vel.Y) < 8 then
			-- out of the water, or bobbing calmly at the surface: the dive is over
			b.MaxDepth = 0
		end
		b.LastY = pos.Y

		-- surface wake, bow spray and spreading rings
		local surf = surfaceAt(pos)
		table.insert(moveParts, b.Holder)
		table.insert(moveFrames, CFrame.new(surf))
		b.BubbleAtt.Position = Vector3.new(0, pos.Y - surf.Y, 0)
		local moving = touching and hSpeed > wk.MinSpeed
		setRate(b, b.Wake, if moving then math.min(wk.MaxRate, hSpeed * wk.RatePerSpeed) else 0)
		local boostFoam = b.BoostFoam
		if boostFoam then
			local on = moving and tier.BoostFoam and b.Model:GetAttribute("Boosting") == true
			setRate(b, boostFoam, if on then wk.BoostRate else 0)
		end
		setRate(b, b.Bow, if touching and hSpeed > bw.MinSpeed then math.min(bw.MaxRate, (hSpeed - bw.MinSpeed) * bw.RatePerSpeed) else 0)
		if touching and now >= b.NextRipple then
			b.NextRipple = now + (if moving then wk.RippleEvery else wk.IdleRippleEvery)
			b.Ring:Emit(1)
		end

		-- boost rooster tail on the surface (none in the air)
		local tail = b.Tail
		if tail then
			local on = touching and b.Model:GetAttribute("Boosting") == true
			setRate(b, tail, if on then W.Tail.StreakRate else 0)
			local mist = b.TailMist
			if mist then
				setRate(b, mist, if on and tier.TailMist then W.Tail.MistRate else 0)
			end
		end

		-- ball speed trail
		local th, trail = b.TrailHolder, b.Trail
		if th and trail then
			table.insert(moveParts, th)
			table.insert(moveFrames, CFrame.new(pos))
			local on = vel.Magnitude > W.BallTrail.MinSpeed
			if on ~= b.TrailOn then
				b.TrailOn = on
				trail.Enabled = on
			end
			-- shot juice: the trail warms up from white to yellow, orange and screamer pink with speed
			if on then
				local tier = trailTier(vel.Magnitude)
				if trailTiers[trail] ~= tier then
					trailTiers[trail] = tier
					trail.Color = ColorSequence.new(Config.Juice.TrailColors[tier].Color)
				end
			end
		end

		-- heat comet after a screamer
		local heatTrail = b.HeatTrail
		if heatTrail then
			updateHeat(b, heatTrail, tier)
		end

		-- bubbles while under water: a trail behind a diving or swimming duck (clip3), a few at rest
		local fast = hSpeed > 10 or math.abs(vel.Y) > 10
		setRate(b, b.Bubbles, if inPool and depth > r * 0.8 then (if fast then W.BubbleRate else W.BubbleIdleRate) else 0)
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

----------------------------------------------------------------------------------------------------

function Water.start()
	fx = Instance.new("Folder")
	fx.Name = "WaterFx"
	fx.Parent = Workspace
	for _ = 1, 8 do
		table.insert(kits, makeKit())
	end
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local ducks = arena:WaitForChild("Ducks")
		for _, m in ducks:GetChildren() do
			if m:IsA("Model") then
				task.spawn(addBody, m, false)
			end
		end
		ducks.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				task.spawn(addBody, m, false)
			end
		end)
		local ball = arena:FindFirstChild("Ball")
		if ball and ball:IsA("Model") then
			task.spawn(addBody, ball, true)
		end
		arena.ChildAdded:Connect(function(m)
			if m.Name == "Ball" and m:IsA("Model") then
				task.spawn(addBody, m, true)
			end
		end)
	end)

	BallFx.connect(function(pos: Vector3, speed: number, _power: unknown, who: unknown)
		if typeof(who) == "Instance" then
			local team = who:GetAttribute("Team")
			if type(team) == "string" then
				lastTouchTeam = team
			end
		end
		if speed > 35 then
			Water.spray(pos, math.clamp(speed / 4, 8, 45))
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(_team: string, _scorer: string, _assist: string, _speed: number, pos: Vector3)
		for _ = 1, Quality.get().SprayRepeats do
			Water.spray(pos, 120)
		end
	end)

	-- a new tier rescales the lifetimes of every duck's water effects (rates follow by themselves)
	Quality.changed(function(tier)
		for e, range in baseLife do
			e.Lifetime = NumberRange.new(range.Min * tier.Lifetime, range.Max * tier.Lifetime)
		end
		for _, b in bodies do
			table.clear(b.On) -- rewrite every rate at the new scale
		end
	end)

	RunService.Heartbeat:Connect(function()
		updateBodies()
	end)
end

return Water
