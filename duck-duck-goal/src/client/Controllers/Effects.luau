--!strict
-- Visual effects, all local: team rings under ducks, name tags, the ball's landing circle,
-- the underwater look and the goal flash on the chevron banners (graphics spec 3, 5.3, 11).
-- Water splashes live in Water.luau; foam and blob shadows in WaterSurface.luau.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))

local player = Players.LocalPlayer
local E = Config.Effects

local Effects = {}

local fxFolder: Folder

local function hasTexture(name: string): boolean
	local id = Config.Textures[name]
	return id ~= nil and string.match(id, "%d+") ~= nil
end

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

local function surfaceGui(part: Part, brightness: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.AlwaysOnTop = false -- splashes cover it
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.Parent = part
	return gui
end

local function round(gui: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = gui
end

local function circleFrame(parent: Instance, scale: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(scale, scale)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	round(f)
	return f
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.Parent = parent
end

-- Team ring (11.1): a thin glowing ring with a white-hot core and a faint fill.
local function teamRing(color: Color3): Part
	local p = anchorPart("TeamRing", Vector3.new(E.RingSize, 0.1, E.RingSize))
	local gui = surfaceGui(p, E.RingBrightness)
	if hasTexture("RingGlow") then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = Config.texture("RingGlow", "")
		img.ImageColor3 = color
		img.Parent = gui
	else
		-- fallback: soft halo, coloured ring, pale core, faint fill
		local halo = circleFrame(gui, 0.86)
		stroke(halo, color, 26, 0.8)
		local ring = circleFrame(gui, 0.86)
		stroke(ring, color, 9, 0.1)
		local core = circleFrame(gui, 0.86)
		stroke(core, color:Lerp(Color3.new(1, 1, 1), 0.7), 3, 0)
		local fill = circleFrame(gui, 0.86)
		fill.BackgroundColor3 = color
		fill.BackgroundTransparency = 0.88
	end
	return p
end

-- Ball landing circle (11.2): about 12 thick rounded white dashes, turning slowly.
local function landingCircle(): Part
	local p = anchorPart("LandingCircle", Vector3.new(E.LandingSize, 0.1, E.LandingSize))
	local gui = surfaceGui(p, 1.5)
	if hasTexture("LandingDashes") then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = Config.texture("LandingDashes", "")
		img.ImageTransparency = E.LandingTransparency
		img.Parent = gui
	else
		local count = 12
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			local dash = Instance.new("Frame")
			dash.AnchorPoint = Vector2.new(0.5, 0.5)
			dash.Size = UDim2.fromScale(0.15, 0.045)
			dash.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.44, 0.5 + math.sin(a) * 0.44)
			dash.Rotation = math.deg(a) + 90
			dash.BackgroundColor3 = Color3.new(1, 1, 1)
			dash.BackgroundTransparency = E.LandingTransparency
			dash.BorderSizePixel = 0
			dash.Parent = gui
			round(dash)
		end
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
	RingOn: boolean,
	Tag: BillboardGui?,
}
local tracked: { [Model]: Tracked } = {}

local function teamOf(model: Model): string?
	local team = model:GetAttribute("Team")
	return if type(team) == "string" then team else nil
end

-- Name tag (11.3): navy pill, team outline and dot, pointer underneath; scales with distance.
local function makeTag(model: Model, root: BasePart): BillboardGui
	local T = E.Tag
	local team = teamOf(model)
	local dots = T.DotColors :: { [string]: Color3 }
	local dotColor = if team and dots[team] then dots[team] else Color3.new(1, 1, 1)
	local dn = model:GetAttribute("DisplayName")
	local text = if type(dn) == "string" then dn else model.Name
	local width = math.clamp(#text * T.StudsPerChar + 1.6, T.MinStuds, T.MaxStuds)

	local bb = Instance.new("BillboardGui")
	bb.Name = "Tag"
	bb.Adornee = root
	bb.Size = UDim2.new(width, 40, T.HeightStuds * 1.3, 13) -- the pointer takes the bottom part
	bb.StudsOffset = Vector3.new(0, T.Offset, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = E.TagMaxDistance
	bb.LightInfluence = 0

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.fromScale(1, 0.77)
	pill.BackgroundColor3 = T.Background
	pill.BackgroundTransparency = T.BackgroundTransparency
	pill.BorderSizePixel = 0
	pill.ZIndex = 2
	pill.Parent = bb
	round(pill)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = dotColor
	s.Thickness = T.StrokeThickness
	s.Transparency = T.StrokeTransparency
	s.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0) -- fractions of the pill's width
	pad.PaddingRight = UDim.new(0.07, 0)
	pad.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.025, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = pill

	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.LayoutOrder = 1
	dot.Size = UDim2.fromScale(0.55, 0.55)
	dot.SizeConstraint = Enum.SizeConstraint.RelativeYY
	dot.BackgroundColor3 = dotColor
	dot.BorderSizePixel = 0
	dot.ZIndex = 3
	dot.Parent = pill
	round(dot)

	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.LayoutOrder = 2
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(0, 0.72)
	name.Text = text
	name.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
	name.TextScaled = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.new(1, 1, 1)
	name.ZIndex = 3
	name.Parent = pill
	local flex = Instance.new("UIFlexItem")
	flex.FlexMode = Enum.UIFlexMode.Fill
	flex.Parent = name
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = T.TextMin
	limit.MaxTextSize = T.TextMax
	limit.Parent = name

	-- pointer: a team-coloured square turned 45 degrees, its top half hidden behind the pill
	local pointer = Instance.new("Frame")
	pointer.Name = "Pointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromScale(0.5, 0.77)
	pointer.Size = UDim2.fromScale(0.3, 0.3)
	pointer.SizeConstraint = Enum.SizeConstraint.RelativeYY
	pointer.Rotation = 45
	pointer.BackgroundColor3 = dotColor
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 1
	pointer.Parent = bb

	bb.Parent = player:WaitForChild("PlayerGui")
	return bb
end

local function track(model: Model)
	if tracked[model] then
		return
	end
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or not model.Parent or tracked[model] then
		return
	end
	local team = teamOf(model)
	local rings = E.RingColors :: { [string]: Color3 }
	local color = if team and rings[team] then rings[team] else Color3.new(1, 1, 1)
	local ring = teamRing(color)
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	local tag = if mine then nil else makeTag(model, root)

	tracked[model] = {
		Model = model,
		Root = root,
		Ring = ring,
		RingGui = ring:FindFirstChildOfClass("SurfaceGui"),
		RingOn = true,
		Tag = tag,
	}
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
-- underwater look: terrain water already draws teal fog, so only a light tint and a touch of blur
----------------------------------------------------------------------------------------------------

local underwaterCC: ColorCorrectionEffect
local underwaterBlur: BlurEffect?
local wasUnder = false

local function buildUnderwater()
	local U = E.Underwater
	underwaterCC = Instance.new("ColorCorrectionEffect")
	underwaterCC.Name = "Underwater"
	underwaterCC.TintColor = U.Tint
	underwaterCC.Saturation = U.Saturation
	underwaterCC.Contrast = U.Contrast
	underwaterCC.Brightness = U.Brightness
	underwaterCC.Enabled = false
	underwaterCC.Parent = Lighting
	if U.Blur > 0 then
		local blur = Instance.new("BlurEffect")
		blur.Name = "UnderwaterBlur"
		blur.Size = U.Blur
		blur.Enabled = false
		blur.Parent = Lighting
		underwaterBlur = blur
	end
end

----------------------------------------------------------------------------------------------------
-- goal: chevron banner panels flash white (5.3)
----------------------------------------------------------------------------------------------------

type PanelBase = { Color: Color3, Tex: Decal?, TexTransparency: number }
local panelBase: { [BasePart]: PanelBase } = {}
local flashGen = 0

local function baseOf(part: BasePart): PanelBase
	local b = panelBase[part]
	if not b then
		local tex = part:FindFirstChild(E.ChevronFlash.TextureName)
		local decal = if tex and tex:IsA("Decal") then tex else nil -- Texture is a Decal too
		b = { Color = part.Color, Tex = decal, TexTransparency = if decal then decal.Transparency else 0 }
		panelBase[part] = b
	end
	return b
end

local function flashChevrons()
	local C = E.ChevronFlash
	local parts = CollectionService:GetTagged(C.Tag)
	if #parts == 0 then
		return
	end
	flashGen += 1
	local gen = flashGen
	local white = Color3.new(1, 1, 1)
	local inInfo = TweenInfo.new(C.In, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, inst in parts do
		if inst:IsA("BasePart") then
			local b = baseOf(inst)
			TweenService:Create(inst, inInfo, { Color = b.Color:Lerp(white, C.Whiten) }):Play()
			local tex = b.Tex
			if tex then
				TweenService:Create(tex, inInfo, { Transparency = 0 }):Play()
			end
		end
	end
	task.delay(C.In + C.Hold, function()
		if gen ~= flashGen then
			return -- a newer goal restarted the flash
		end
		local outInfo = TweenInfo.new(C.Out, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		for part, b in panelBase do
			if part.Parent then
				TweenService:Create(part, outInfo, { Color = b.Color }):Play()
				local tex = b.Tex
				if tex and tex.Parent then
					TweenService:Create(tex, outInfo, { Transparency = b.TexTransparency }):Play()
				end
			end
		end
	end)
end

----------------------------------------------------------------------------------------------------

function Effects.start()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "LocalFx"
	fxFolder.Parent = Workspace
	buildUnderwater()
	local landing = landingCircle()
	local landingGui = landing:FindFirstChildOfClass("SurfaceGui")
	local landingOn = true

	CollectionService:GetInstanceRemovedSignal(E.ChevronFlash.Tag):Connect(function(inst)
		if inst:IsA("BasePart") then
			panelBase[inst] = nil
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		flashChevrons()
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

	RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		-- underwater
		local camPos = cam.CFrame.Position
		local under = camPos.Y < Geo.WaterY - 0.2 and Geo.signedDistance(camPos) < 0
		if under ~= wasUnder then
			wasUnder = under
			underwaterCC.Enabled = under
			local blur = underwaterBlur
			if blur then
				blur.Enabled = under
			end
		end

		-- ducks
		for _, t in tracked do
			local pos = t.Root.Position
			local inPool = Geo.signedDistance(pos) < 0
			local surfaceY = if inPool then math.max(Geo.WaterY, Geo.groundY(pos)) else Geo.groundY(pos)
			t.Ring.CFrame = CFrame.new(pos.X, surfaceY + 0.16, pos.Z)
			local on = pos.Y - surfaceY < 40
			local ringGui = t.RingGui
			if ringGui and on ~= t.RingOn then
				t.RingOn = on
				ringGui.Enabled = on
			end
		end

		-- ball landing circle
		local show = false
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
			if h > 3 then
				local t = (vel.Y + math.sqrt(math.max(0, vel.Y * vel.Y + 2 * g * h))) / g
				local p = pos + Vector3.new(vel.X, 0, vel.Z) * t
				p = Geo.clampInside(p, 0) -- past the glass groundY is the ceiling; keep the circle on the play area
				local landPos = Vector3.new(p.X, math.max(Geo.WaterY, Geo.groundY(p)), p.Z)
				landing.CFrame = CFrame.new(landPos + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, os.clock() * E.LandingSpin, 0)
				show = true
			end
		end
		if landingGui and show ~= landingOn then
			landingOn = show
			landingGui.Enabled = show
		end
	end)
end

return Effects
