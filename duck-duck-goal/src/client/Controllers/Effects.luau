--!strict
-- Visual effects, all local: team rings under ducks, name tags, the ball's landing marker,
-- the underwater look (water splashes live in Water.luau).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))

local player = Players.LocalPlayer
local E = Config.Effects

local Effects = {}

local fxFolder: Folder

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

----------------------------------------------------------------------------------------------------
-- per-duck visuals
----------------------------------------------------------------------------------------------------

type Tracked = {
	Model: Model,
	Root: BasePart,
	Ring: Part,
	RingGui: SurfaceGui?,
	Tag: BillboardGui?,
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

	tracked[model] = { Model = model, Root = root, Ring = ring, RingGui = ring:FindFirstChildOfClass("SurfaceGui"), Tag = tag }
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
	buildUnderwater()
	local landing = ringPart(Color3.new(1, 1, 1), 12, true)
	local landingGui = landing:FindFirstChildOfClass("SurfaceGui")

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
			local inPool = Geo.signedDistance(pos) < 0
			local surfaceY = if inPool then math.max(Geo.WaterY, Geo.groundY(pos)) else Geo.groundY(pos)
			local height = pos.Y - surfaceY
			t.Ring.Transparency = 1
			t.Ring.CFrame = CFrame.new(pos.X, surfaceY + 0.12, pos.Z)
			local ringGui = t.RingGui
			if ringGui then
				ringGui.Enabled = height < 40
			end
		end

		-- ball landing marker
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
		end
	end)
end

return Effects
