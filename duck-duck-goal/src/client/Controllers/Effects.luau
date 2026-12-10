--!strict
-- Visual effects, all local: team rings under ducks, name tags, the ball's landing marker,
-- splashes, boost spray, the underwater look and the goal burst.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))

local player = Players.LocalPlayer
local E = Config.Effects

local Effects = {}

local fxFolder: Folder
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

----------------------------------------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------------------------------------

local function anchorPart(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.Parent = fxFolder
	return p
end

-- A flat part with a ring drawn on its top face.
local function ringPart(color: Color3, size: number, dashed: boolean): Part
	local p = anchorPart("Ring", Vector3.new(size, 0.1, size))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.AlwaysOnTop = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	if dashed then
		local count = 14
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			local dash = Instance.new("Frame")
			dash.AnchorPoint = Vector2.new(0.5, 0.5)
			dash.Size = UDim2.fromScale(0.16, 0.035)
			dash.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.46, 0.5 + math.sin(a) * 0.46)
			dash.Rotation = math.deg(a) + 90
			dash.BackgroundColor3 = color
			dash.BorderSizePixel = 0
			dash.Parent = gui
		end
	else
		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromScale(0.9, 0.9)
		circle.BackgroundTransparency = 1
		circle.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = circle
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = 10
		s.Parent = circle
		local glow = Instance.new("Frame")
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.fromScale(0.9, 0.9)
		glow.BackgroundColor3 = color
		glow.BackgroundTransparency = 0.85
		glow.Parent = gui
		local gc = Instance.new("UICorner")
		gc.CornerRadius = UDim.new(1, 0)
		gc.Parent = glow
	end
	return p
end

local splashPart: Part
local spray: ParticleEmitter
local drops: ParticleEmitter
local foam: ParticleEmitter

local function buildSplash()
	splashPart = anchorPart("Splash", Vector3.one)
	local att = Instance.new("Attachment")
	att.Parent = splashPart
	spray = Instance.new("ParticleEmitter")
	spray.Texture = SMOKE
	spray.Color = ColorSequence.new(Color3.fromRGB(235, 255, 255))
	spray.LightEmission = 0.3
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.5) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(0.5, 0.9)
	spray.Speed = NumberRange.new(14, 30)
	spray.SpreadAngle = Vector2.new(38, 38)
	spray.Acceleration = Vector3.new(0, -60, 0)
	spray.EmissionDirection = Enum.NormalId.Top
	spray.Rate = 0
	spray.Parent = att
	drops = Instance.new("ParticleEmitter")
	drops.Texture = SPARK
	drops.Color = ColorSequence.new(Color3.fromRGB(200, 250, 255))
	drops.LightEmission = 0.6
	drops.Size = NumberSequence.new(0.35)
	drops.Lifetime = NumberRange.new(0.6, 1.1)
	drops.Speed = NumberRange.new(18, 40)
	drops.SpreadAngle = Vector2.new(55, 55)
	drops.Acceleration = Vector3.new(0, -90, 0)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 0
	drops.Parent = att
	foam = Instance.new("ParticleEmitter")
	foam.Texture = SMOKE
	foam.Color = ColorSequence.new(Color3.new(1, 1, 1))
	foam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
	foam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	foam.Lifetime = NumberRange.new(0.8, 1.4)
	foam.Speed = NumberRange.new(2, 6)
	foam.SpreadAngle = Vector2.new(90, 5)
	foam.EmissionDirection = Enum.NormalId.Top
	foam.Rate = 0
	foam.Parent = att
end

local function splash(pos: Vector3, power: number)
	splashPart.CFrame = CFrame.new(pos.X, Geo.WaterY + 0.3, pos.Z)
	local k = math.clamp(power, 0.3, 3)
	spray:Emit(math.floor(10 * k))
	drops:Emit(math.floor(16 * k))
	foam:Emit(math.floor(6 * k))
end

----------------------------------------------------------------------------------------------------
-- per-duck visuals
----------------------------------------------------------------------------------------------------

type Tracked = {
	Model: Model,
	Root: BasePart,
	Ring: Part,
	RingGui: SurfaceGui?,
	Tag: BillboardGui?,
	Spray: ParticleEmitter,
	Wake: ParticleEmitter,
	LastY: number,
}
local tracked: { [Model]: Tracked } = {}

local function makeTag(model: Model, root: BasePart): BillboardGui
	local team = model:GetAttribute("Team")
	local info = if type(team) == "string" then Config.Teams[team] else nil
	local bb = Instance.new("BillboardGui")
	bb.Name = "Tag"
	bb.Adornee = root
	bb.Size = UDim2.fromOffset(200, 30)
	bb.StudsOffset = Vector3.new(0, 5.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = E.TagMaxDistance
	bb.LightInfluence = 0
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromOffset(0, 24)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Color3.fromRGB(22, 28, 52)
	pill.BackgroundTransparency = 0.2
	pill.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = pill
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(10, 10)
	dot.BackgroundColor3 = if info then info.Color else Color3.new(1, 1, 1)
	dot.Parent = pill
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = dot
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.AutomaticSize = Enum.AutomaticSize.X
	name.Size = UDim2.fromOffset(0, 24)
	local dn = model:GetAttribute("DisplayName")
	name.Text = if type(dn) == "string" then dn else model.Name
	name.Font = Enum.Font.GothamBold
	name.TextSize = 14
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Parent = pill
	bb.Parent = player:WaitForChild("PlayerGui")
	return bb
end

local function track(model: Model)
	if tracked[model] then
		return
	end
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or not model.Parent then
		return
	end
	local team = model:GetAttribute("Team")
	local info = if type(team) == "string" then Config.Teams[team] else nil
	local ring = ringPart(if info then info.Color else Color3.new(1, 1, 1), E.RingSize, false)
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	local tag = if mine then nil else makeTag(model, root)

	local att = Instance.new("Attachment")
	att.Name = "FxBack"
	att.Position = Vector3.new(0, -0.4, 1.8)
	att.Parent = root
	local boostSpray = Instance.new("ParticleEmitter")
	boostSpray.Texture = SMOKE
	boostSpray.Color = ColorSequence.new(Color3.fromRGB(230, 255, 255))
	boostSpray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.6) })
	boostSpray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	boostSpray.Lifetime = NumberRange.new(0.4, 0.7)
	boostSpray.Speed = NumberRange.new(8, 16)
	boostSpray.SpreadAngle = Vector2.new(25, 25)
	boostSpray.Acceleration = Vector3.new(0, -40, 0)
	boostSpray.EmissionDirection = Enum.NormalId.Back
	boostSpray.Rate = 0
	boostSpray.Parent = att
	local wake = Instance.new("ParticleEmitter")
	wake.Texture = SMOKE
	wake.Color = ColorSequence.new(Color3.new(1, 1, 1))
	wake.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) })
	wake.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	wake.Lifetime = NumberRange.new(0.6, 1)
	wake.Speed = NumberRange.new(1, 3)
	wake.SpreadAngle = Vector2.new(60, 5)
	wake.EmissionDirection = Enum.NormalId.Top
	wake.Rate = 0
	wake.Parent = att

	tracked[model] = { Model = model, Root = root, Ring = ring, RingGui = ring:FindFirstChildOfClass("SurfaceGui"), Tag = tag, Spray = boostSpray, Wake = wake, LastY = root.Position.Y }
	model.Destroying:Connect(function()
		local t = tracked[model]
		if t then
			t.Ring:Destroy()
			if t.Tag then
				t.Tag:Destroy()
			end
			tracked[model] = nil
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- underwater look
----------------------------------------------------------------------------------------------------

local underwaterCC: ColorCorrectionEffect
local underwaterBlur: BlurEffect

local function buildUnderwater()
	underwaterCC = Instance.new("ColorCorrectionEffect")
	underwaterCC.Name = "Underwater"
	underwaterCC.TintColor = Color3.fromRGB(140, 230, 240)
	underwaterCC.Saturation = 0.15
	underwaterCC.Contrast = -0.05
	underwaterCC.Brightness = -0.04
	underwaterCC.Enabled = false
	underwaterCC.Parent = Lighting
	underwaterBlur = Instance.new("BlurEffect")
	underwaterBlur.Name = "UnderwaterBlur"
	underwaterBlur.Size = 5
	underwaterBlur.Enabled = false
	underwaterBlur.Parent = Lighting
end

----------------------------------------------------------------------------------------------------

function Effects.start()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "LocalFx"
	fxFolder.Parent = Workspace
	buildSplash()
	buildUnderwater()
	local landing = ringPart(Color3.new(1, 1, 1), 12, true)
	local landingGui = landing:FindFirstChildOfClass("SurfaceGui")
	local ballLastY = 0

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

	Net.get(Net.ToClient.BallHit).OnClientEvent:Connect(function(pos: Vector3, speed: number)
		if speed > 40 then
			splashPart.CFrame = CFrame.new(pos)
			drops:Emit(math.floor(math.clamp(speed / 6, 6, 30)))
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(_team: string, _scorer: string, _assist: string, _speed: number, pos: Vector3)
		splashPart.CFrame = CFrame.new(pos)
		drops:Emit(80)
		spray:Emit(40)
	end)

	RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		-- underwater
		local camPos = cam.CFrame.Position
		local under = camPos.Y < Geo.WaterY - 0.2 and Geo.signedDistance(camPos) < 0
		underwaterCC.Enabled = under
		underwaterBlur.Enabled = under

		-- ducks
		for _, t in tracked do
			local pos = t.Root.Position
			local vel = t.Root.AssemblyLinearVelocity
			local inPool = Geo.signedDistance(pos) < 0
			local surfaceY = if inPool then math.max(Geo.WaterY, Geo.groundY(pos)) else Geo.groundY(pos)
			local height = pos.Y - surfaceY
			t.Ring.Transparency = 1
			t.Ring.CFrame = CFrame.new(pos.X, surfaceY + 0.12, pos.Z)
			local ringGui = t.RingGui
			if ringGui then
				ringGui.Enabled = height < 40
			end
			-- splash on entering/leaving the water fast
			if inPool and (t.LastY - Geo.WaterY) * (pos.Y - Geo.WaterY) < 0 and math.abs(vel.Y) > E.SplashSpeed then
				splash(pos, math.abs(vel.Y) / 40)
			end
			t.LastY = pos.Y
			local onSurface = inPool and math.abs(pos.Y - Geo.WaterY) < 2.2
			local boosting = t.Model:GetAttribute("Boosting") == true
			t.Spray.Rate = if boosting then 70 else 0
			local hSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
			t.Wake.Rate = if onSurface and hSpeed > 10 then math.min(40, hSpeed * 0.6) else 0
		end

		-- ball landing marker and splashes
		local arena = Workspace:FindFirstChild("Arena")
		local ball = arena and arena:FindFirstChild("Ball")
		local root = ball and ball:FindFirstChild("Root")
		if root and root:IsA("BasePart") then
			local pos = root.Position
			local vel = root.AssemblyLinearVelocity
			local r = Config.Ball.Radius
			-- where will it come down? solve for reaching the water (or ground) height
			local g = Workspace.Gravity
			local surface = math.max(Geo.WaterY, Geo.groundY(pos))
			local h = pos.Y - r - surface
			local landPos = Vector3.new(pos.X, surface, pos.Z)
			if h > 3 then
				local t = (vel.Y + math.sqrt(math.max(0, vel.Y * vel.Y + 2 * g * h))) / g
				local p = pos + Vector3.new(vel.X, 0, vel.Z) * t
				landPos = Vector3.new(p.X, math.max(Geo.WaterY, Geo.groundY(p)), p.Z)
				landing.CFrame = CFrame.new(landPos + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, os.clock() * 0.8, 0)
				if landingGui then
					landingGui.Enabled = true
				end
			else
				if landingGui then
					landingGui.Enabled = false
				end
			end
			if (ballLastY - Geo.WaterY - r * 0.5) * (pos.Y - Geo.WaterY - r * 0.5) < 0 and math.abs(vel.Y) > E.SplashSpeed and Geo.signedDistance(pos) < 0 then
				splash(pos, math.abs(vel.Y) / 25)
			end
			ballLastY = pos.Y
		end
	end)
end

return Effects
