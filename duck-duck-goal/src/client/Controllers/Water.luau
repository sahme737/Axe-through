--!strict
-- The water's look, all local: an animated wave surface (a grid of glassy tiles that rise, fall and
-- tilt), plus every water effect on ducks and the ball: crown splashes, droplets, ripple rings,
-- wakes, bow spray, boost rooster tails and bubbles under water.
-- Physics still uses the flat surface at Geo.WaterY; the waves are visual and small.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))

local W = Config.Water
local A = Config.Arena

local Water = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local fx: Folder
local tiles: { BasePart } = {}
local tileHome: { Vector3 } = {}
local tileFrames: { CFrame } = {}
-- fewer particles on tablets and phones
local PS = if UserInputService.TouchEnabled then W.ParticleScaleTouch else 1

local function n(count: number): number
	return math.max(1, math.floor(count * PS))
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

type Kit = {
	Holder: Part,
	Crown: ParticleEmitter, -- tall white sheet of spray
	Drops: ParticleEmitter, -- flying droplets
	Mist: ParticleEmitter, -- soft mist that hangs
	Ripple: ParticleEmitter, -- flat ring on the surface
	Foam: ParticleEmitter, -- flat foam patch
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

	local crown = Instance.new("ParticleEmitter")
	crown.Texture = SMOKE
	crown.Color = ColorSequence.new(Color3.fromRGB(240, 255, 255), Color3.fromRGB(190, 240, 245))
	crown.LightEmission = 0.25
	crown.LightInfluence = 0.6
	crown.Size = seq(1.4, 4.5)
	crown.Transparency = fade(0.05)
	crown.Lifetime = NumberRange.new(0.55, 0.95)
	crown.Speed = NumberRange.new(20, 42)
	crown.SpreadAngle = Vector2.new(24, 24)
	crown.Acceleration = Vector3.new(0, -90, 0)
	crown.Drag = 1.5
	crown.RotSpeed = NumberRange.new(-120, 120)
	crown.Rotation = NumberRange.new(0, 360)
	crown.EmissionDirection = Enum.NormalId.Top
	crown.Rate = 0
	crown.Parent = att

	local drops = Instance.new("ParticleEmitter")
	drops.Texture = SPARK
	drops.Color = ColorSequence.new(Color3.fromRGB(215, 250, 255))
	drops.LightEmission = 0.5
	drops.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.2) })
	drops.Transparency = fade(0)
	drops.Lifetime = NumberRange.new(0.7, 1.3)
	drops.Speed = NumberRange.new(22, 50)
	drops.SpreadAngle = Vector2.new(65, 65)
	drops.Acceleration = Vector3.new(0, -110, 0)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 0
	drops.Parent = att

	local mist = Instance.new("ParticleEmitter")
	mist.Texture = SMOKE
	mist.Color = ColorSequence.new(Color3.new(1, 1, 1))
	mist.LightInfluence = 0.8
	mist.Size = seq(3, 9)
	mist.Transparency = fade(0.45)
	mist.Lifetime = NumberRange.new(1, 1.8)
	mist.Speed = NumberRange.new(3, 9)
	mist.SpreadAngle = Vector2.new(80, 80)
	mist.Drag = 2
	mist.EmissionDirection = Enum.NormalId.Top
	mist.Rate = 0
	mist.Parent = att

	local ripple = Instance.new("ParticleEmitter")
	ripple.Texture = RING
	ripple.Color = ColorSequence.new(Color3.fromRGB(235, 255, 255))
	ripple.LightEmission = 0.3
	ripple.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ripple.Size = seq(1, 9)
	ripple.Transparency = fade(0.2)
	ripple.Lifetime = NumberRange.new(0.9, 1.3)
	ripple.Speed = NumberRange.new(0.01, 0.02)
	ripple.SpreadAngle = Vector2.zero
	ripple.EmissionDirection = Enum.NormalId.Top
	ripple.Rate = 0
	ripple.Parent = att

	local foam = Instance.new("ParticleEmitter")
	foam.Texture = SMOKE
	foam.Color = ColorSequence.new(Color3.new(1, 1, 1))
	foam.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	foam.Size = seq(2.5, 7)
	foam.Transparency = fade(0.25)
	foam.Lifetime = NumberRange.new(1.2, 2)
	foam.Speed = NumberRange.new(0.01, 0.02)
	foam.Rotation = NumberRange.new(0, 360)
	foam.RotSpeed = NumberRange.new(-20, 20)
	foam.EmissionDirection = Enum.NormalId.Top
	foam.Rate = 0
	foam.Parent = att

	return { Holder = holder, Crown = crown, Drops = drops, Mist = mist, Ripple = ripple, Foam = foam }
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

-- Big splash where something hits the water. power ~ 0.3 (plop) .. 3 (cannonball)
function Water.splash(pos: Vector3, power: number)
	local k = kit()
	local p = math.clamp(power, 0.2, 3.5)
	k.Holder.CFrame = CFrame.new(surfaceAt(pos))
	k.Crown:Emit(n(8 + 14 * p))
	k.Drops:Emit(n(10 + 24 * p))
	k.Mist:Emit(n(2 + 4 * p))
	k.Ripple:Emit(math.clamp(math.floor(1 + p), 1, 3))
	k.Foam:Emit(n(2 + 3 * p))
end

-- A ring on the surface (bobbing, small touches).
function Water.ripple(pos: Vector3)
	local k = kit()
	k.Holder.CFrame = CFrame.new(surfaceAt(pos))
	k.Ripple:Emit(1)
end

-- Droplets in the air (ball hits).
function Water.spray(pos: Vector3, amount: number)
	local k = kit()
	k.Holder.CFrame = CFrame.new(pos)
	k.Drops:Emit(n(amount))
	k.Mist:Emit(n(amount / 8))
end

----------------------------------------------------------------------------------------------------
-- wave surface
----------------------------------------------------------------------------------------------------

local function buildSurface()
	local size = if UserInputService.TouchEnabled then W.TileSizeTouch else W.TileSize
	local o = A.Origin
	local hx, hz = A.HalfLength, A.HalfWidth
	local nx, nz = math.ceil(hx * 2 / size), math.ceil(hz * 2 / size)
	-- the water meets the quarter pipe this far inside the outline
	local q = A.RampRadius
	local inset = q * (1 - math.sin(math.acos(1 - A.FloorDepth / q)))
	local surface = Instance.new("Folder")
	surface.Name = "WaveSurface"
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local x = -hx + (ix + 0.5) * size
			local z = -hz + (iz + 0.5) * size
			local centre = o + Vector3.new(x, 0, z)
			-- keep tiles that touch the pool (the walls hide the edges)
			if Geo.signedDistance(centre) < -inset + size * 0.71 then
				local t = Instance.new("Part")
				t.Name = "Wave"
				t.Anchored = true
				t.CanCollide = false
				t.CanQuery = false
				t.CanTouch = false
				t.CastShadow = false
				t.Material = Enum.Material.SmoothPlastic
				t.Color = Config.Colors.Water
				t.Transparency = W.Transparency
				t.Reflectance = W.Reflectance
				t.Size = Vector3.new(size * 1.02, 0.5, size * 1.02)
				local home = Vector3.new(centre.X, Geo.WaterY - 0.25, centre.Z)
				t.CFrame = CFrame.new(home)
				t.Parent = surface
				table.insert(tiles, t)
				table.insert(tileHome, home)
				table.insert(tileFrames, t.CFrame)
			end
		end
	end
	surface.Parent = fx
	-- hide the flat slab the server built (local change only)
	local arena = Workspace:WaitForChild("Arena")
	local slab = arena:FindFirstChild("Water", true)
	if slab and slab:IsA("BasePart") then
		slab.Transparency = 1
	end
end

local function waveHeight(x: number, z: number, t: number): number
	return W.Amplitude * math.sin(x * W.Frequency + t * W.Speed)
		+ W.Amplitude * 0.7 * math.sin(z * W.Frequency * 1.3 - t * W.Speed * 0.8)
		+ W.Amplitude * 0.35 * math.sin((x + z) * W.Frequency * 2.1 + t * W.Speed * 1.7)
end

local frameSkip = 0
local function animateSurface()
	frameSkip += 1
	if UserInputService.TouchEnabled and frameSkip % 2 == 1 then
		return
	end
	local t = os.clock()
	local e = 2
	for i, home in tileHome do
		local h = waveHeight(home.X, home.Z, t)
		local dx = (waveHeight(home.X + e, home.Z, t) - h) / e
		local dz = (waveHeight(home.X, home.Z + e, t) - h) / e
		tileFrames[i] = CFrame.new(home.X, home.Y + h, home.Z) * CFrame.Angles(-dz * W.Tilt, 0, dx * W.Tilt)
	end
	Workspace:BulkMoveTo(tiles, tileFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

----------------------------------------------------------------------------------------------------
-- bodies: ducks and the ball
----------------------------------------------------------------------------------------------------

type Body = {
	Root: BasePart,
	Model: Model,
	IsBall: boolean,
	LastY: number,
	NextRipple: number,
	Holder: Part, -- unrotated, follows the body on the surface (the ball spins)
	BubbleAtt: Attachment,
	Wake: ParticleEmitter,
	Bow: ParticleEmitter,
	Tail: ParticleEmitter?,
	TailDrops: ParticleEmitter?,
	Bubbles: ParticleEmitter,
	On: { [ParticleEmitter]: number }, -- last Rate written
}
local bodies: { [BasePart]: Body } = {}

local function bodyEmitters(
	root: BasePart,
	isBall: boolean
): (Part, Attachment, ParticleEmitter, ParticleEmitter, ParticleEmitter?, ParticleEmitter?, ParticleEmitter)
	local r = if isBall then Config.Ball.Radius else Config.Duck.Radius
	-- wake: flat foam left behind on the surface, from a holder that never rotates
	local holder = Instance.new("Part")
	holder.Name = "BodyWater"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(surfaceAt(root.Position))
	holder.Parent = fx
	local wakeAtt = Instance.new("Attachment")
	wakeAtt.Name = "WaterWake"
	wakeAtt.Parent = holder
	local bubbleAtt = Instance.new("Attachment")
	bubbleAtt.Name = "Bubbles"
	bubbleAtt.Parent = holder
	local wake = Instance.new("ParticleEmitter")
	wake.Texture = SMOKE
	wake.Color = ColorSequence.new(Color3.new(1, 1, 1))
	wake.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wake.Size = seq(r * 0.9, r * 2.6)
	wake.Transparency = fade(0.3)
	wake.Lifetime = NumberRange.new(1.2, 2)
	wake.Speed = NumberRange.new(0.01, 0.02)
	wake.Rotation = NumberRange.new(0, 360)
	wake.EmissionDirection = Enum.NormalId.Top
	wake.LockedToPart = false
	wake.Rate = 0
	wake.Parent = wakeAtt

	-- bow spray thrown up and sideways when moving fast
	local bow = Instance.new("ParticleEmitter")
	bow.Texture = SMOKE
	bow.Color = ColorSequence.new(Color3.fromRGB(235, 255, 255))
	bow.LightInfluence = 0.7
	bow.Size = seq(r * 0.4, r * 1.3)
	bow.Transparency = fade(0.2)
	bow.Lifetime = NumberRange.new(0.35, 0.6)
	bow.Speed = NumberRange.new(10, 18)
	bow.SpreadAngle = Vector2.new(70, 25)
	bow.Acceleration = Vector3.new(0, -70, 0)
	bow.EmissionDirection = Enum.NormalId.Top
	bow.Rate = 0
	bow.Parent = wakeAtt

	-- boost rooster tail (ducks only), behind and up
	local tail: ParticleEmitter? = nil
	local tailDrops: ParticleEmitter? = nil
	if not isBall then
		local tailAtt = Instance.new("Attachment")
		tailAtt.Name = "WaterTail"
		tailAtt.Position = Vector3.new(0, -0.6, 1.9)
		tailAtt.Orientation = Vector3.new(-35, 0, 0) -- tilt the Back direction upward
		tailAtt.Parent = root
		local t = Instance.new("ParticleEmitter")
		t.Texture = SMOKE
		t.Color = ColorSequence.new(Color3.fromRGB(240, 255, 255))
		t.LightEmission = 0.2
		t.LightInfluence = 0.7
		t.Size = seq(0.9, 3.6)
		t.Transparency = fade(0.1)
		t.Lifetime = NumberRange.new(0.45, 0.75)
		t.Speed = NumberRange.new(16, 28)
		t.SpreadAngle = Vector2.new(14, 14)
		t.Acceleration = Vector3.new(0, -80, 0)
		t.Drag = 1
		t.EmissionDirection = Enum.NormalId.Back
		t.Rate = 0
		t.Parent = tailAtt
		local d = Instance.new("ParticleEmitter")
		d.Name = "TailDrops"
		d.Texture = SPARK
		d.Color = ColorSequence.new(Color3.fromRGB(215, 250, 255))
		d.LightEmission = 0.5
		d.Size = NumberSequence.new(0.4)
		d.Lifetime = NumberRange.new(0.5, 0.9)
		d.Speed = NumberRange.new(18, 32)
		d.SpreadAngle = Vector2.new(25, 25)
		d.Acceleration = Vector3.new(0, -100, 0)
		d.EmissionDirection = Enum.NormalId.Back
		d.Rate = 0
		d.Parent = tailAtt
		tail = t
		tailDrops = d
	end

	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = SPARK
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 250, 255))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.5) })
	bubbles.Transparency = fade(0.1)
	bubbles.Lifetime = NumberRange.new(0.8, 1.4)
	bubbles.Speed = NumberRange.new(4, 8)
	bubbles.SpreadAngle = Vector2.new(30, 30)
	bubbles.Acceleration = Vector3.new(0, 12, 0)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Rate = 0
	bubbles.Parent = bubbleAtt
	return holder, bubbleAtt, wake, bow, tail, tailDrops, bubbles
end

local function addBody(model: Model, isBall: boolean)
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or bodies[root] then
		return
	end
	local holder, bubbleAtt, wake, bow, tail, tailDrops, bubbles = bodyEmitters(root, isBall)
	bodies[root] = {
		Root = root,
		Model = model,
		IsBall = isBall,
		LastY = root.Position.Y,
		NextRipple = 0,
		Holder = holder,
		BubbleAtt = bubbleAtt,
		Wake = wake,
		Bow = bow,
		Tail = tail,
		TailDrops = tailDrops,
		Bubbles = bubbles,
		On = {},
	}
	model.Destroying:Connect(function()
		bodies[root] = nil
		holder:Destroy()
	end)
end

local function setRate(b: Body, e: ParticleEmitter, rate: number)
	rate = if rate > 0 then math.max(1, rate * PS) else 0
	if b.On[e] ~= rate then
		b.On[e] = rate
		e.Rate = rate
	end
end

local holderParts: { BasePart } = {}
local holderFrames: { CFrame } = {}

local function updateBodies()
	local now = os.clock()
	table.clear(holderParts)
	table.clear(holderFrames)
	for root, b in bodies do
		if not root:IsDescendantOf(Workspace) then
			bodies[root] = nil
			b.Holder:Destroy()
			continue
		end
		local pos = root.Position
		local vel = root.AssemblyLinearVelocity
		local r = if b.IsBall then Config.Ball.Radius else Config.Duck.Radius
		local inPool = Geo.signedDistance(pos) < 0
		local bottom = pos.Y - r
		local depth = Geo.WaterY - pos.Y
		local touching = inPool and bottom < Geo.WaterY + 0.3 and pos.Y > Geo.WaterY - r * 1.2
		local hSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude

		-- crossing the surface fast: splash (entering) or a smaller one (leaving)
		local refY = Geo.WaterY + (if b.IsBall then r * 0.45 else r * 0.2)
		if inPool and (b.LastY - refY) * (pos.Y - refY) < 0 then
			local vy = math.abs(vel.Y)
			if vy > W.SplashSpeed then
				local mass = if b.IsBall then 1.6 else 1
				local entering = pos.Y < b.LastY
				Water.splash(pos, (vy / 35) * mass * (if entering then 1 else 0.6))
			end
		end
		b.LastY = pos.Y

		-- surface wake, bow spray and idle ripples
		local surf = surfaceAt(pos)
		table.insert(holderParts, b.Holder)
		table.insert(holderFrames, CFrame.new(surf))
		b.BubbleAtt.Position = Vector3.new(0, pos.Y - surf.Y, 0)
		setRate(b, b.Wake, if touching and hSpeed > 6 then math.min(28, hSpeed * 0.45) else 0)
		setRate(b, b.Bow, if touching and hSpeed > 28 then math.min(60, (hSpeed - 28) * 2) else 0)
		if touching and now >= b.NextRipple then
			b.NextRipple = now + (if hSpeed > 10 then 0.25 else 1.1)
			Water.ripple(pos)
		end

		-- boost rooster tail on the surface
		local tail = b.Tail
		if tail then
			local boosting = b.Model:GetAttribute("Boosting") == true
			local on = boosting and touching
			setRate(b, tail, if on then 90 else 0)
			local drops = b.TailDrops
			if drops then
				setRate(b, drops, if on then 60 else 0)
			end
		end

		-- bubbles while under water
		setRate(b, b.Bubbles, if inPool and depth > r * 0.8 then (if hSpeed > 10 then 30 else 8) else 0)
	end
	if #holderParts > 0 then
		Workspace:BulkMoveTo(holderParts, holderFrames, Enum.BulkMoveMode.FireCFrameChanged)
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
		buildSurface()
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

	Net.get(Net.ToClient.BallHit).OnClientEvent:Connect(function(pos: Vector3, speed: number)
		if speed > 35 then
			Water.spray(pos, math.clamp(speed / 4, 8, 45))
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(_team: string, _scorer: string, _assist: string, _speed: number, pos: Vector3)
		Water.spray(pos, 120)
		if not UserInputService.TouchEnabled then
			Water.spray(pos, 120)
		end
	end)

	RunService.Heartbeat:Connect(function()
		animateSurface()
		updateBodies()
	end)
end

return Water
