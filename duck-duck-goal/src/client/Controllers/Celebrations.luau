--!strict
-- Shop cosmetics that every player sees, drawn on each client:
--  * dunk explosions: the server sends the scorer's explosion with the goal mouth (Celebrate);
--    Confetti Cannon, Bubble Burst and Fireworks, plus a pill naming the scorer and the explosion
--  * boost trails: Rainbow, Bubbles and Fire behind any duck whose Trail attribute is set, while
--    it boosts
--  * spinning propeller caps
-- Replay can call Celebrations.replayLast() as the replayed ball drops in.
-- Counts follow the graphics tier (Quality: Low fires 3 rockets, no light flashes, no tumbling
-- flakes). Nothing plays and the pill stays hidden while the home menu is up (InMatch false).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local Net = require(Shared:WaitForChild("Net"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Input = require(script.Parent:WaitForChild("Input"))

local C = Config.Celebrations
local UP = Vector3.yAxis
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local BUBBLE = Config.texture("Bubble", SPARK)
local GLOW = Config.texture("RingGlow", SPARK)

local Celebrations = {}

local rng = Random.new()
local fx: Folder
local touch = Input.Touch -- pill size only

local function count(n: number): number
	return math.max(1, math.floor(n * Quality.get().Celebration + 0.5))
end

-- tumbling parts (confetti flakes, mini ducks) cost more than particles: 0 on Low
local function flakes(n: number): number
	return math.floor(n * Quality.get().Flakes + 0.5)
end

local function seq(...: number): NumberSequence
	local values = { ... }
	local points = {}
	for i, v in values do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / math.max(1, #values - 1), v))
	end
	return NumberSequence.new(points)
end

local function colorsSeq(list: { Color3 }): ColorSequence
	local points = {}
	for i, c in list do
		table.insert(points, ColorSequenceKeypoint.new((i - 1) / math.max(1, #list - 1), c))
	end
	return ColorSequence.new(points)
end

-- invisible anchored holder part, cleaned up after `life` seconds
local function holder(cf: CFrame, life: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = cf
	p.Parent = fx
	task.delay(life, function()
		p:Destroy()
	end)
	return p
end

local function emitter(parent: Instance, texture: string, color: ColorSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = color
	e.Enabled = false
	e.LightEmission = 0.6
	e.Rate = 0
	e.Parent = parent
	return e
end

-- a part's up vector pointing along `dir` (ParticleEmitter shoots out of the Top face)
local function aimUp(pos: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(pos, pos + dir.Unit) * CFrame.Angles(-math.pi / 2, 0, 0)
end

local function flash(pos: Vector3, color: Color3, brightness: number, range: number, time: number)
	if not Quality.get().FlashLights then
		return
	end
	local h = holder(CFrame.new(pos), time + 0.1)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = math.min(range, 60) -- Roblox caps PointLight range at 60
	light.Shadows = false
	light.Parent = h
	TweenService:Create(light, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end

-- expanding glowing ring (shockwave) lying across `normal`
local function shockwave(pos: Vector3, normal: Vector3, color: Color3, size: number, time: number)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Transparency = 1
	ring.Size = Vector3.new(1, 0.1, 1)
	ring.CFrame = aimUp(pos, normal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = 3
	gui.CanvasSize = Vector2.new(256, 256)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = GLOW
	img.ImageColor3 = color
	img.Parent = gui
	gui.Parent = ring
	ring.Parent = fx
	local info = TweenInfo.new(time, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(size, 0.1, size) }):Play()
	TweenService:Create(img, info, { ImageTransparency = 1 }):Play()
	task.delay(time + 0.1, function()
		ring:Destroy()
	end)
end

-- small real parts that tumble through the air (confetti flakes, mini ducks)
local function flake(pos: Vector3, vel: Vector3, size: Vector3, color: Color3, shape: Enum.PartType?, life: number)
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber() * 6.28, rng:NextNumber() * 6.28, 0)
	p.AssemblyLinearVelocity = vel
	p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
	p.Parent = fx
	task.delay(life, function()
		p:Destroy()
	end)
end

local function spreadDir(dir: Vector3, degrees: number): Vector3
	local cf = CFrame.lookAt(Vector3.zero, dir)
	local a = math.rad(rng:NextNumber(0, degrees))
	local spin = rng:NextNumber(0, math.pi * 2)
	return (cf * CFrame.Angles(0, 0, spin) * CFrame.Angles(a, 0, 0)).LookVector
end

----------------------------------------------------------------------------------------------------
-- Dunk explosions
----------------------------------------------------------------------------------------------------

local function confetti(mouth: Vector3, outward: Vector3)
	local K = C.Confetti
	local side = outward:Cross(UP)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local dir = (outward + UP * 1.1).Unit
	Audio.playAt("DunkConfetti", mouth)
	flash(mouth + outward * 6, Color3.fromRGB(255, 240, 200), 8, 60, 1.2)
	for _, s in { -1, 1 } do
		local base = mouth + side * s * 12 + outward * 4
		-- aim each cannon a little inward so the streams cross over the pool
		local aim = (dir - side * s * 0.25).Unit
		local h = holder(aimUp(base, aim), 5)
		local sparks = emitter(h, SPARK, colorsSeq(K.Colors))
		sparks.Size = seq(1.4, 0.8, 0)
		sparks.Lifetime = NumberRange.new(1, 1.8)
		sparks.Speed = NumberRange.new(K.Speed[1] * 0.6, K.Speed[2] * 0.8)
		sparks.SpreadAngle = Vector2.new(K.Spread, K.Spread)
		sparks.Acceleration = Vector3.new(0, -40, 0)
		sparks.Drag = 1.5
		sparks.LightEmission = 1
		local smoke = emitter(h, "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(Color3.new(1, 1, 1)))
		smoke.Size = seq(3, 9)
		smoke.Transparency = seq(0.3, 1)
		smoke.Lifetime = NumberRange.new(0.8, 1.2)
		smoke.Speed = NumberRange.new(15, 25)
		smoke.SpreadAngle = Vector2.new(15, 15)
		smoke.Drag = 3
		smoke.LightEmission = 0
		task.spawn(function()
			for _ = 1, K.Blasts do
				shockwave(base, aim, Color3.fromRGB(255, 230, 120), 18, 0.5)
				sparks:Emit(count(K.PerBlast))
				smoke:Emit(count(8))
				for _ = 1, flakes(K.PerBlast * 0.4) do
					local v = spreadDir(aim, K.Spread) * rng:NextNumber(K.Speed[1], K.Speed[2])
					local c = K.Colors[rng:NextInteger(1, #K.Colors)]
					flake(base, v, Vector3.new(0.7, 0.06, 0.4), c, nil, 3.5)
				end
				task.wait(0.35)
			end
		end)
	end
end

local function bubbleBurst(mouth: Vector3, outward: Vector3)
	local K = C.Bubbles
	local centre = mouth + outward * 14 + UP * 4
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Glass
	ball.Color = Color3.fromRGB(170, 230, 255)
	ball.Transparency = 0.55
	ball.Reflectance = 0.45
	ball.Size = Vector3.one * 2
	ball.CFrame = CFrame.new(centre)
	ball.Parent = fx
	local shine = Instance.new("Highlight")
	shine.FillTransparency = 1
	shine.OutlineColor = Color3.fromRGB(255, 180, 255)
	shine.OutlineTransparency = 0.2
	shine.DepthMode = Enum.HighlightDepthMode.Occluded
	shine.Parent = ball
	-- swell with a wobble, then pop
	TweenService:Create(ball, TweenInfo.new(K.GrowTime, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {
		Size = Vector3.one * K.Size,
	}):Play()
	task.delay(K.GrowTime + 0.15, function()
		ball:Destroy()
		Audio.playAt("DunkBubbles", centre)
		flash(centre, Color3.fromRGB(190, 240, 255), 9, 70, 1)
		shockwave(centre, UP, Color3.fromRGB(150, 230, 255), K.Size * 2.6, 0.7)
		shockwave(centre, outward, Color3.fromRGB(255, 170, 240), K.Size * 2, 0.6)
		local h = holder(CFrame.new(centre), 6)
		local bubbles = emitter(h, BUBBLE, ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 170, 255)))
		bubbles.Shape = Enum.ParticleEmitterShape.Sphere
		bubbles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		bubbles.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		h.Size = Vector3.one * (K.Size * 0.8)
		bubbles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6, 0.4),
			NumberSequenceKeypoint.new(0.8, 1.6, 0.6),
			NumberSequenceKeypoint.new(1, 0),
		})
		bubbles.Lifetime = NumberRange.new(1.6, 3)
		bubbles.Speed = NumberRange.new(K.Speed[1], K.Speed[2])
		bubbles.Drag = 2
		bubbles.Acceleration = Vector3.new(0, 6, 0) -- bubbles drift up
		bubbles.LightEmission = 0.3
		bubbles:Emit(count(K.PopCount))
		local glints = emitter(h, SPARK, ColorSequence.new(Color3.fromRGB(255, 255, 255)))
		glints.Shape = Enum.ParticleEmitterShape.Sphere
		glints.Size = seq(1.2, 0)
		glints.Lifetime = NumberRange.new(0.5, 1)
		glints.Speed = NumberRange.new(30, 60)
		glints.Drag = 3
		glints.LightEmission = 1
		glints:Emit(count(60))
		-- a spray of little rubber ducks
		for _ = 1, flakes(14) do
			local v = spreadDir((outward + UP).Unit, 70) * rng:NextNumber(40, 70)
			flake(centre, v, Vector3.one * 1.1, Color3.fromRGB(255, 214, 40), Enum.PartType.Ball, 3)
		end
	end)
end

-- one firework shell bursting at `pos`: a shell of bright streaks that slow and fall, a glittering
-- willow tail behind them, then a crackle of twinkles across the burst
local function shell(pos: Vector3, color: Color3)
	local K = C.Fireworks
	flash(pos, color, 8, 60, 0.9)
	local h = holder(CFrame.new(pos), 4)
	local white = Color3.new(1, 1, 1)
	local main = emitter(h, SPARK, ColorSequence.new({
		ColorSequenceKeypoint.new(0, white),
		ColorSequenceKeypoint.new(0.15, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(0, 0, 0), 0.35)),
	}))
	main.Shape = Enum.ParticleEmitterShape.Sphere
	main.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	main.Size = seq(0.9, 0.7, 0.45, 0)
	main.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	main.Lifetime = NumberRange.new(K.Life[1], K.Life[2])
	-- a narrow speed range keeps the shell round (a sphere of streaks, not a fuzzy puff)
	main.Speed = NumberRange.new(K.BurstSpeed[1], K.BurstSpeed[2])
	main.Drag = K.Drag
	main.Acceleration = Vector3.new(0, -K.Gravity, 0)
	main.LightEmission = 1
	main.Rotation = NumberRange.new(0, 360)
	main:Emit(count(K.BurstCount))
	-- the willow: dimmer, slower glitter that hangs and drifts down after the streaks
	local tail = emitter(h, SPARK, ColorSequence.new(color:Lerp(white, 0.45), color))
	tail.Shape = Enum.ParticleEmitterShape.Sphere
	tail.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	tail.Size = seq(0.45, 0.35, 0)
	tail.Transparency = seq(0.2, 0.35, 1)
	tail.Lifetime = NumberRange.new(K.Life[2], K.Life[2] + 0.8)
	tail.Speed = NumberRange.new(K.BurstSpeed[1] * 0.55, K.BurstSpeed[2] * 0.7)
	tail.Drag = K.Drag * 1.6
	tail.Acceleration = Vector3.new(0, -K.Gravity * 0.6, 0)
	tail.LightEmission = 1
	tail:Emit(count(math.floor(K.BurstCount * 0.6)))
	-- crackle: quick twinkles scattered over the burst once it has spread
	local radius = K.BurstSpeed[2] * 0.55
	local ch = holder(CFrame.new(pos - Vector3.new(0, 4, 0)), 4)
	ch.Size = Vector3.one * radius * 2
	local crackle = emitter(ch, SPARK, ColorSequence.new(Color3.fromRGB(255, 244, 200)))
	crackle.Shape = Enum.ParticleEmitterShape.Sphere
	crackle.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	crackle.Size = seq(0.8, 0)
	crackle.Lifetime = NumberRange.new(0.12, 0.3)
	crackle.Speed = NumberRange.new(0, 2)
	crackle.LightEmission = 1
	task.delay(K.CrackleAt, function()
		if crackle.Parent then
			crackle:Emit(count(K.CrackleCount))
		end
	end)
end

local function fireworks(mouth: Vector3, outward: Vector3)
	local K = C.Fireworks
	Audio.playAt("DunkFireworks", mouth)
	local side = outward:Cross(UP)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	task.spawn(function()
		local n = math.min(K.Rockets, Quality.get().Rockets)
		for i = 1, n do
			local color = K.Colors[(i - 1) % #K.Colors + 1]
			-- launched from a line either side of the goal, fanning a little outwards, mostly up
			local across = ((i - 1) / math.max(1, n - 1) - 0.5) * 2 -- -1 .. 1
			local from = mouth + outward * rng:NextNumber(3, 7) + side * (across * K.Spread + rng:NextNumber(-3, 3))
			local to = from
				+ UP * rng:NextNumber(K.Rise[1], K.Rise[2])
				+ outward * rng:NextNumber(4, 14)
				+ side * (across * K.Spread * 0.6 + rng:NextNumber(-4, 4))
			local rocket = Instance.new("Part")
			rocket.Shape = Enum.PartType.Ball
			rocket.Anchored = true
			rocket.CanCollide = false
			rocket.CanQuery = false
			rocket.CanTouch = false
			rocket.CastShadow = false
			rocket.Material = Enum.Material.Neon
			rocket.Color = color:Lerp(Color3.new(1, 1, 1), 0.6)
			rocket.Size = Vector3.one * 0.45
			rocket.CFrame = CFrame.lookAt(from, to)
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0.18, 0, 0)
			a0.Parent = rocket
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(-0.18, 0, 0)
			a1.Parent = rocket
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Color = ColorSequence.new(Color3.fromRGB(255, 236, 190), color)
			trail.LightEmission = 1
			trail.Lifetime = 0.55
			trail.WidthScale = seq(1, 0.3, 0)
			trail.Transparency = seq(0, 0.5, 1)
			trail.FaceCamera = true
			trail.Parent = rocket
			-- sputtering sparks falling off the rocket on the way up
			local sputter = emitter(rocket, SPARK, ColorSequence.new(Color3.fromRGB(255, 220, 150)))
			sputter.Size = seq(0.35, 0)
			sputter.Lifetime = NumberRange.new(0.3, 0.6)
			sputter.Speed = NumberRange.new(1, 4)
			sputter.SpreadAngle = Vector2.new(180, 180)
			sputter.Acceleration = Vector3.new(0, -30, 0)
			sputter.LightEmission = 1
			sputter.Rate = 40
			sputter.Enabled = true
			rocket.Parent = fx
			local rise = K.RiseTime * rng:NextNumber(0.85, 1.15)
			-- a slight wobble on the way up reads as a real rocket, not a sliding block
			local wobble = side * rng:NextNumber(-1.5, 1.5)
			local mid = from:Lerp(to, 0.5) + wobble
			local started = os.clock()
			local conn: RBXScriptConnection? = nil
			conn = RunService.Heartbeat:Connect(function()
				local u = math.clamp((os.clock() - started) / rise, 0, 1)
				local e = 1 - (1 - u) * (1 - u) -- slowing as it climbs
				local p = from:Lerp(mid, e):Lerp(mid:Lerp(to, e), e)
				if rocket.Parent then
					rocket.CFrame = CFrame.new(p)
				end
				if u >= 1 then
					local c = conn
					if c then
						c:Disconnect()
					end
					rocket:Destroy()
					shell(to, color)
				end
			end)
			task.wait(K.Interval * rng:NextNumber(0.7, 1.3))
		end
	end)
end

local PLAYERS: { [string]: (Vector3, Vector3) -> () } = {
	Confetti = confetti,
	BubbleBurst = bubbleBurst,
	Fireworks = fireworks,
}

-- Draw a dunk explosion at a goal mouth. `outward` points from the goal into the arena.
function Celebrations.play(id: string, mouth: Vector3, outward: Vector3)
	if Quality.inMenu() then
		return -- the home menu owns the screen
	end
	local fn = PLAYERS[id]
	if fn and outward.Magnitude > 0.01 then
		fn(mouth, outward.Unit)
	end
end

type Last = { Id: string, Mouth: Vector3, Outward: Vector3 }
local last: Last? = nil

-- Replays the most recent goal's explosion (for the goal replay).
function Celebrations.replayLast()
	local l = last
	if l then
		Celebrations.play(l.Id, l.Mouth, l.Outward)
	end
end

----------------------------------------------------------------------------------------------------
-- "NAME · FIREWORKS DUNK" pill
----------------------------------------------------------------------------------------------------

local pillGui: ScreenGui
local pill: Frame
local pillText: TextLabel
local pillScale: UIScale
local pillToken = 0

local function buildPill()
	pillGui = Instance.new("ScreenGui")
	pillGui.Name = "DunkPill"
	pillGui.ResetOnSpawn = false
	pillGui.DisplayOrder = 6
	pillGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.74)
	pill.Size = UDim2.fromOffset(460, 54)
	pill.BackgroundColor3 = Config.Hud.Navy
	pill.BackgroundTransparency = 0.1
	pill.Visible = false
	pill.Parent = pillGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.Hud.Dunck
	stroke.Thickness = 3
	stroke.Parent = pill
	pillText = Instance.new("TextLabel")
	pillText.BackgroundTransparency = 1
	pillText.Size = UDim2.fromScale(1, 1)
	pillText.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
	pillText.TextColor3 = Color3.new(1, 1, 1)
	pillText.TextScaled = true
	pillText.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 20)
	pad.PaddingRight = UDim.new(0, 20)
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = pillText
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 30
	limit.MinTextSize = 16
	limit.Parent = pillText
	pillScale = Instance.new("UIScale")
	pillScale.Parent = pill
	pillGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function showPill(text: string, color: Color3)
	pillToken += 1
	local token = pillToken
	pillText.Text = text
	pill.BackgroundColor3 = color
	pill.Visible = true
	local cam = Workspace.CurrentCamera
	local floor = if touch then math.max(Config.Hud.ScaleMin, Config.Shop.UiScaleMinTouch) else Config.Hud.ScaleMin
	local base = math.clamp(math.min(cam.ViewportSize.X / 1280, cam.ViewportSize.Y / 720), floor, Config.Hud.ScaleMax)
	pillScale.Scale = base * 0.3
	TweenService:Create(pillScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = base }):Play()
	task.delay(C.PillSeconds, function()
		if token == pillToken then
			pill.Visible = false
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Boost trails and propellers on every duck
----------------------------------------------------------------------------------------------------

type TrailKit = { Trail: Trail, Emitters: { ParticleEmitter } }
type Tracked = {
	Model: Model,
	Root: BasePart,
	Kit: TrailKit?,
	KitId: string,
	On: boolean,
	Hub: Part?,
	Spin: Weld?,
	SpinBase: CFrame, -- the server's C0
	Angle: number,
}

local tracked: { [Model]: Tracked } = {}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 160, 40)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 240, 60)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(70, 220, 100)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(70, 150, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 90, 255)),
})

local function makeKit(root: BasePart, id: string): TrailKit?
	local folder = Instance.new("Folder")
	folder.Name = "BoostTrail"
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailTop"
	a0.Position = Vector3.new(0, 1.1, 1.7)
	local a1 = Instance.new("Attachment")
	a1.Name = "TrailBottom"
	a1.Position = Vector3.new(0, -0.3, 1.7)
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Lifetime = 0.7
	trail.MinLength = 0.2
	local emitters: { ParticleEmitter } = {}
	if id == "Rainbow" then
		trail.Color = RAINBOW
		trail.LightEmission = 0.7
		trail.Transparency = seq(0.05, 1)
		trail.WidthScale = seq(1.3, 0.4)
		local stars = emitter(a0, SPARK, RAINBOW)
		stars.Rate = 30
		stars.Size = seq(0.8, 0)
		stars.Lifetime = NumberRange.new(0.4, 0.8)
		stars.Speed = NumberRange.new(2, 5)
		stars.SpreadAngle = Vector2.new(60, 60)
		stars.LightEmission = 1
		table.insert(emitters, stars)
	elseif id == "Bubbles" then
		trail.Color = ColorSequence.new(Color3.fromRGB(180, 240, 255))
		trail.LightEmission = 0.4
		trail.Transparency = seq(0.5, 1)
		trail.WidthScale = seq(0.8, 0.2)
		local bubbles = emitter(a1, BUBBLE, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 170, 255)))
		bubbles.Rate = 45
		bubbles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3, 0.2),
			NumberSequenceKeypoint.new(0.7, 0.9, 0.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		bubbles.Lifetime = NumberRange.new(0.8, 1.4)
		bubbles.Speed = NumberRange.new(2, 6)
		bubbles.SpreadAngle = Vector2.new(40, 40)
		bubbles.Acceleration = Vector3.new(0, 5, 0)
		bubbles.LightEmission = 0.3
		table.insert(emitters, bubbles)
	elseif id == "Fire" then
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 70, 20))
		trail.LightEmission = 1
		trail.Transparency = seq(0, 1)
		trail.WidthScale = seq(1, 0.2)
		local flames = emitter(a1, FIRE, ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20)))
		flames.Rate = 50
		flames.Size = seq(1.6, 0.4)
		flames.Transparency = seq(0.2, 1)
		flames.Lifetime = NumberRange.new(0.3, 0.6)
		flames.Speed = NumberRange.new(3, 7)
		flames.SpreadAngle = Vector2.new(20, 20)
		flames.Acceleration = Vector3.new(0, 10, 0)
		flames.LightEmission = 1
		table.insert(emitters, flames)
		local sparks = emitter(a1, SPARK, ColorSequence.new(Color3.fromRGB(255, 220, 120)))
		sparks.Rate = 25
		sparks.Size = seq(0.5, 0)
		sparks.Lifetime = NumberRange.new(0.3, 0.7)
		sparks.Speed = NumberRange.new(6, 14)
		sparks.SpreadAngle = Vector2.new(50, 50)
		sparks.LightEmission = 1
		table.insert(emitters, sparks)
	else
		return nil
	end
	for _, e in emitters do
		e.Rate = e.Rate * Quality.get().Celebration
	end
	a0.Parent = root
	a1.Parent = root
	trail.Parent = folder
	folder.Parent = root
	-- the attachments go with the folder
	folder.Destroying:Connect(function()
		a0:Destroy()
		a1:Destroy()
	end)
	return { Trail = trail, Emitters = emitters }
end

local function dropKit(t: Tracked)
	local kit = t.Kit
	if kit then
		local folder = kit.Trail.Parent
		if folder then
			folder:Destroy()
		end
	end
	t.Kit = nil
	t.KitId = ""
	t.On = false
end

local function findHub(t: Tracked)
	local hub = t.Model:FindFirstChild("PropellerHub")
	if hub and hub:IsA("Part") then
		local spin = hub:FindFirstChild("Spin")
		if spin and spin:IsA("Weld") then
			t.Hub = hub
			t.Spin = spin
			t.SpinBase = spin.C0
			return
		end
	end
	t.Hub = nil
	t.Spin = nil
end

local function track(model: Model)
	if tracked[model] then
		return
	end
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or not model.Parent then
		return
	end
	local t: Tracked = {
		Model = model,
		Root = root,
		Kit = nil,
		KitId = "",
		On = false,
		Hub = nil,
		Spin = nil,
		SpinBase = CFrame.identity,
		Angle = 0,
	}
	tracked[model] = t
	findHub(t)
	model.ChildAdded:Connect(function(child)
		if child.Name == "PropellerHub" then
			-- its Weld arrives with it, but give replication a moment
			task.defer(findHub, t)
		end
	end)
	model.ChildRemoved:Connect(function(child)
		if child == t.Hub then
			findHub(t)
		end
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			dropKit(t)
			tracked[model] = nil
		end
	end)
end

local function updateTrails(dt: number)
	local spin = math.rad(C.PropellerSpin) * dt
	for model, t in tracked do
		local want = model:GetAttribute("Trail")
		local id = if type(want) == "string" then want else ""
		if id ~= t.KitId then
			dropKit(t)
			local item = Catalog.get(id)
			if item and item.Kind == "Trail" then
				t.Kit = makeKit(t.Root, id)
			end
			t.KitId = id
		end
		local kit = t.Kit
		if kit then
			local on = model:GetAttribute("Boosting") == true
			if on ~= t.On then
				t.On = on
				kit.Trail.Enabled = on
				for _, e in kit.Emitters do
					e.Enabled = on
				end
			end
		end
		local weld = t.Spin
		if weld and weld.Parent then
			t.Angle = (t.Angle + spin) % (math.pi * 2)
			weld.C0 = t.SpinBase * CFrame.Angles(0, t.Angle, 0)
		end
	end
end

----------------------------------------------------------------------------------------------------

function Celebrations.start()
	fx = Instance.new("Folder")
	fx.Name = "Celebrations"
	fx.Parent = Workspace
	buildPill()

	Net.get(Net.ToClient.Celebrate).OnClientEvent:Connect(function(id: unknown, mouth: unknown, outward: unknown, team: unknown, scorer: unknown)
		if type(id) ~= "string" or typeof(mouth) ~= "Vector3" or typeof(outward) ~= "Vector3" then
			return
		end
		last = { Id = id, Mouth = mouth, Outward = outward }
		if Quality.inMenu() then
			return -- home screen: no explosion, no pill
		end
		Celebrations.play(id, mouth, outward)
		local item = Catalog.get(id)
		if item then
			local who = if type(scorer) == "string" and scorer ~= "" then scorer .. "  ·  " else ""
			local teamInfo = if type(team) == "string" then Config.Teams[team] else nil
			local color = if teamInfo then teamInfo.Dark else Config.Hud.Navy
			showPill(string.format("%s%s %s DUNK", who, item.Icon, string.upper(item.Name)), color)
		end
	end)

	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local ducks = arena:WaitForChild("Ducks")
		for _, m in ducks:GetChildren() do
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end
		ducks.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end)
	end)
	-- a new quality tier: rebuild every trail kit next frame at the new emitter rates
	Quality.changed(function()
		for _, t in tracked do
			dropKit(t)
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		if Quality.inMenu() then
			return -- trails and propellers wait while the home menu is up
		end
		updateTrails(dt)
	end)
	-- leaving for the home screen hides the pill at once
	Players.LocalPlayer:GetAttributeChangedSignal("InMatch"):Connect(function()
		if Players.LocalPlayer:GetAttribute("InMatch") == false then
			pillToken += 1
			pill.Visible = false
		end
	end)
end

return Celebrations
