--!strict
-- The home screen's 3D scene: a glossy showroom stage (local parts, far from the arena) with your
-- own duck on a turning podium, wearing what you've equipped, two side podiums that rise for the
-- rival bots or your co-op squad, floating beach balls, spotlights, sparkles and rising bubbles,
-- and a camera that glides between shots for each menu screen. Home drives it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local BallModel = require(Shared:WaitForChild("BallModel"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local MS = Config.Home.Stage
local O = MS.Origin
local WHITE = Color3.new(1, 1, 1)
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local player = Players.LocalPlayer

local MenuStage = {}

export type Look = { Color: Color3, Hat: string, Finish: DuckModel.Finish?, Name: string }

type Podium = {
	Base: Model,
	Duck: Model?,
	DuckParts: { BasePart },
	Faded: number, -- the transparency last written to the duck's parts
	Key: string,
	Height: number, -- top surface above the floor
	Rise: number, -- 0 = sunk into the floor, 1 = up
	WantRise: number,
	X: number,
	Tag: BillboardGui,
	TagText: TextLabel,
	TagOn: boolean,
	Burst: ParticleEmitter,
	Phase: number,
}

local folder: Folder? = nil
local podiums: { Podium } = {}
local balls: { { Model: Model, Base: CFrame, Phase: number } } = {}
local dof: DepthOfFieldEffect? = nil
local shown = false
local shot = "Main"
local camCF: CFrame? = nil
local RENDER_NAME = "MenuStageCamera"

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- an upright disc (Roblox cylinders run along X, so turn them up)
local function disc(parent: Instance, diameter: number, height: number, center: Vector3, color: Color3, material: Enum.Material?): Part
	local p = part(parent, Vector3.new(height, diameter, diameter), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

----------------------------------------------------------------------------------------------------
-- Looks
----------------------------------------------------------------------------------------------------

-- A look from a shop colour id and a hat id (the rival bots, or a player's equipped items).
function MenuStage.look(colorId: unknown, hat: unknown, name: string): Look
	local item = Catalog.get(colorId) or Catalog.get(Config.Shop.Defaults.Color)
	local finish: DuckModel.Finish? = nil
	if item and (item.Material or item.Reflectance) then
		finish = { Material = item.Material, Reflectance = item.Reflectance }
	end
	return {
		Color = if item and item.Color then item.Color else Color3.fromRGB(214, 236, 60),
		Hat = if type(hat) == "string" then hat else Config.Shop.Defaults.Hat,
		Finish = finish,
		Name = name,
	}
end

function MenuStage.lookFor(p: Player): Look
	return MenuStage.look(p:GetAttribute("EquipColor"), p:GetAttribute("EquipHat"), p.DisplayName)
end

local function lookKey(look: Look?): string
	if not look then
		return ""
	end
	return string.format("%s|%s|%s", look.Name, look.Hat, look.Color:ToHex())
end

local function buildDuck(look: Look, scale: number): Model
	local model = Instance.new("Model")
	model.Name = "StageDuck"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Size = Vector3.one * (Config.Duck.Radius * 2)
	root.Parent = model
	model.PrimaryPart = root
	DuckModel.build(model, root, look.Color, look.Hat, look.Finish)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	model:ScaleTo(scale)
	return model
end

----------------------------------------------------------------------------------------------------
-- Building the stage
----------------------------------------------------------------------------------------------------

local function buildPodium(parent: Instance, x: number, main: boolean, rim: Color3): Podium
	local model = Instance.new("Model")
	model.Name = "Podium"
	local h = if main then MS.MainHeight else MS.SideHeight
	local d = if main then MS.MainDiameter else MS.SideDiameter
	local base = disc(model, d, h - 0.5, Vector3.new(0, (h - 0.5) / 2, 0), WHITE)
	base.Name = "Base"
	base.Reflectance = 0.1
	-- (no PrimaryPart: its own 90 degree turn would become the pivot and lay the podium on its side)
	disc(model, d + 0.5, 0.35, Vector3.new(0, h * 0.35, 0), rim, Enum.Material.Neon)
	disc(model, d + 0.25, 0.25, Vector3.new(0, h - 0.62, 0), rim, Enum.Material.Neon)
	local top = disc(model, d - 0.3, 0.5, Vector3.new(0, h - 0.25, 0), MS.PodiumTop)
	top.Reflectance = 0.2
	local glow = Instance.new("PointLight")
	glow.Color = rim
	glow.Range = d * 1.6
	glow.Brightness = 1.2
	glow.Parent = top
	-- a puff of sparkles when a new duck lands on this podium
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = SPARKLES
	burst.Color = ColorSequence.new(rim:Lerp(WHITE, 0.4), WHITE)
	burst.LightEmission = 1
	burst.Rate = 0
	burst.Lifetime = NumberRange.new(0.5, 1)
	burst.Speed = NumberRange.new(8, 16)
	burst.SpreadAngle = Vector2.new(70, 70)
	burst.EmissionDirection = Enum.NormalId.Right -- (the disc is rolled 90 degrees: its +X points up)
	burst.Drag = 4
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	burst.Parent = top
	-- pivot upright at the bottom of the base
	model.WorldPivot = CFrame.new()
	model.Parent = parent
	-- name plate over the duck
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(MS.TagSize.X, MS.TagSize.Y) -- in studs, so it scales with the scene
	tag.StudsOffsetWorldSpace = Vector3.new(0, MS.DuckScale * MS.TagHeight, 0) -- (adorned to the top disc)
	tag.LightInfluence = 0
	tag.AlwaysOnTop = true
	tag.MaxDistance = 400
	tag.Adornee = top
	tag.Parent = model
	local pill = UiKit.frame(tag, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Config.Home.Navy, 0.2)
	UiKit.corner(pill, UDim.new(0.5, 0))
	UiKit.borderStroke(pill, rim, 3)
	local text = UiKit.label(pill, "", UiKit.LOGO, 40, WHITE)
	text.TextWrapped = false
	text.Size = UDim2.fromScale(0.9, 0.8)
	text.Position = UDim2.fromScale(0.05, 0.1)
	text.TextScaled = true
	UiKit.fx(text, "Title", { thickness = 2, shadowOffset = Vector2.new(0, 2) })
	local pod: Podium = {
		Base = model,
		Duck = nil,
		DuckParts = {},
		Faded = -1,
		Key = "",
		Height = h,
		Rise = if main then 1 else 0,
		WantRise = if main then 1 else 0,
		X = x,
		Tag = tag,
		TagText = text,
		TagOn = false,
		Burst = burst,
		Phase = x * 0.37,
	}
	return pod
end

local function buildBackdrop(parent: Instance)
	-- glossy pool floor with a lighter ring of "shallows" round the stage
	local floor = disc(parent, MS.FloorDiameter, 1, O - Vector3.new(0, 0.5, 0), MS.Floor)
	floor.Reflectance = 0.25
	local shallow = disc(parent, 34, 1.02, O - Vector3.new(0, 0.49, 0), MS.Shallow)
	shallow.Reflectance = 0.3
	-- glowing lane lines radiating from the stage, like the pool floor stripes
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local len = MS.FloorDiameter * 0.42
		local mid = O + dir * (20 + len / 2) + Vector3.new(0, 0.03, 0)
		part(parent, Vector3.new(len, 0.05, 0.5), CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0), MS.Lane, Enum.Material.Neon).Transparency = 0.45
	end
	-- concentric glow rings
	for i, r in { 17, 26 } do
		local ring = disc(parent, r * 2, 1.04, O - Vector3.new(0, 0.48 - i * 0.01, 0), MS.Lane, Enum.Material.Neon)
		ring.Transparency = 0.82
	end
	-- a curved wall of sky behind the stage, fading from deep blue to bright cyan
	local segs = 28
	local radius = MS.WallRadius
	for i = 0, segs - 1 do
		local a0 = (i / segs) * math.pi * 2
		local width = 2 * math.pi * radius / segs + 0.4
		local pos = O + Vector3.new(math.cos(a0) * radius, MS.WallHeight / 2 - 6, math.sin(a0) * radius)
		local wall = part(parent, Vector3.new(width, MS.WallHeight, 1), CFrame.lookAt(pos, Vector3.new(O.X, pos.Y, O.Z)), WHITE)
		wall.Material = Enum.Material.SmoothPlastic
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.LightInfluence = 0
		sg.PixelsPerStud = 4
		sg.Parent = wall
		local f = UiKit.frame(sg, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, MS.SkyTop),
			ColorSequenceKeypoint.new(0.6, MS.SkyMid),
			ColorSequenceKeypoint.new(1, MS.SkyBottom),
		})
		g.Rotation = 90
		g.Parent = f
	end
	-- floating beach balls bobbing behind and around the stage
	for i, spot in MS.Balls do
		local model = BallModel.build(((i - 1) % #Config.Colors.BallPanels) + 1)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		model:ScaleTo(spot.W)
		local base = CFrame.new(O + Vector3.new(spot.X, spot.Y, spot.Z))
		model:PivotTo(base)
		model.Parent = parent
		table.insert(balls, { Model = model, Base = base, Phase = i * 1.3 })
	end
	-- key lights in front of the podium (above the camera's view), so the duck's front is lit
	for _, sx in { -1, 1 } do
		local at = O + Vector3.new(sx * 16, 34, 14)
		local lamp = part(parent, Vector3.new(2, 2, 3), CFrame.lookAt(at, O + Vector3.new(0, 3, 0)), Color3.fromRGB(40, 44, 60), Enum.Material.Metal)
		local face = part(parent, Vector3.new(1.6, 1.6, 0.2), lamp.CFrame * CFrame.new(0, 0, -1.55), Color3.fromRGB(255, 248, 220), Enum.Material.Neon)
		local spot = Instance.new("SpotLight")
		spot.Angle = 35
		spot.Range = 40
		spot.Brightness = 3
		spot.Color = Color3.fromRGB(255, 244, 220)
		spot.Face = Enum.NormalId.Front
		spot.Parent = face
		-- a soft visible beam
		local len = (at - (O + Vector3.new(0, 1, 0))).Magnitude
		local beam = part(parent, Vector3.new(len, 7, 7), CFrame.lookAt((at + O) / 2, at) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 250, 230), Enum.Material.Neon)
		beam.Shape = Enum.PartType.Cylinder
		beam.Transparency = 0.93
	end
	-- sparkles drifting round the main podium, bubbles rising off the floor
	local anchor = part(parent, Vector3.new(16, 1, 16), CFrame.new(O + Vector3.new(0, 4, 0)), WHITE)
	anchor.Transparency = 1
	local ps = Quality.scale() -- graphics tier
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = SPARKLES
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), WHITE)
	sparkle.LightEmission = 1
	sparkle.Rate = math.max(2, 18 * ps)
	sparkle.Lifetime = NumberRange.new(1.5, 3)
	sparkle.Speed = NumberRange.new(0.5, 2)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Parent = anchor
	local floorAnchor = part(parent, Vector3.new(80, 0.2, 50), CFrame.new(O + Vector3.new(0, 0.2, 18)), WHITE)
	floorAnchor.Transparency = 1
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = Config.texture("Bubble", "rbxasset://textures/particles/sparkles_main.dds")
	bubbles.Color = ColorSequence.new(Color3.fromRGB(200, 245, 255))
	bubbles.LightEmission = 0.4
	bubbles.Transparency = NumberSequence.new(0.3, 1)
	bubbles.Rate = math.max(1, 10 * ps)
	bubbles.Lifetime = NumberRange.new(4, 7)
	bubbles.Speed = NumberRange.new(3, 6)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.SpreadAngle = Vector2.new(10, 10)
	bubbles.Size = NumberSequence.new(0.6, 1.4)
	bubbles.Parent = floorAnchor
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "MenuStage"
	buildBackdrop(f)
	table.insert(podiums, buildPodium(f, 0, true, MS.RimMain))
	table.insert(podiums, buildPodium(f, -MS.SideSpacing, false, MS.RimSide))
	table.insert(podiums, buildPodium(f, MS.SideSpacing, false, MS.RimSide))
	f.Parent = Workspace
	folder = f
end

----------------------------------------------------------------------------------------------------
-- Ducks on podiums
----------------------------------------------------------------------------------------------------

local function setPodium(pod: Podium, look: Look?, label: string?)
	local key = lookKey(look)
	pod.TagText.Text = label or (if look then look.Name else "")
	pod.TagOn = (label or (look and look.Name) or "") ~= ""
	if key == pod.Key then
		return
	end
	pod.Key = key
	local old = pod.Duck
	pod.Duck = nil
	if old then
		old:Destroy()
	end
	if look and folder then
		local duck = buildDuck(look, if pod.X == 0 then MS.DuckScale else MS.DuckScale * 0.9)
		duck.Parent = folder
		pod.Duck = duck
		pod.DuckParts = {}
		for _, d in duck:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(pod.DuckParts, d)
			end
		end
		pod.Faded = -1
		if old and shown then
			-- swapping ducks: sink and rise again with a puff of sparkles
			pod.Rise = math.min(pod.Rise, 0.2)
			pod.Burst:Emit(24)
		end
	end
end

-- Main shot: your duck alone on the centre podium.
function MenuStage.setHero(look: Look)
	if not folder then
		return
	end
	setPodium(podiums[1], look, look.Name)
	podiums[1].WantRise = 1
	podiums[2].WantRise = 0
	podiums[3].WantRise = 0
end

-- Three ducks on the three podiums (rival bots, or a co-op squad). nil = an empty podium with a label.
function MenuStage.setLineup(looks: { Look? }, emptyLabel: string)
	if not folder then
		return
	end
	for i = 1, 3 do
		local look = looks[i]
		setPodium(podiums[i], look, if look then look.Name else emptyLabel)
		podiums[i].WantRise = 1
	end
end

function MenuStage.setShot(name: string)
	shot = name
end

----------------------------------------------------------------------------------------------------
-- Animation and camera
----------------------------------------------------------------------------------------------------

local function shotOf(): { Eye: Vector3, Look: Vector3 }
	return MS.Shots[shot] or MS.Shots.Main
end

local function shotFrame(now: number): CFrame
	local s = shotOf()
	local sway = Vector3.new(math.sin(now * 0.35) * 0.6, math.sin(now * 0.5) * 0.25, 0)
	local eye = O + s.Eye + sway
	return CFrame.lookAt(eye, O + s.Look)
end

local function onRender(dt: number)
	local now = os.clock()
	for _, pod in podiums do
		pod.Rise += (pod.WantRise - pod.Rise) * math.min(1, dt * 6)
		local y = -(pod.Height + 2) * (1 - pod.Rise) - 0.1
		local base = O + Vector3.new(pod.X, y, 0)
		pod.Base:PivotTo(CFrame.new(base) * CFrame.Angles(0, now * 0.25 + pod.Phase, 0))
		local duck = pod.Duck
		if duck then
			-- idle: a gentle bob and a slow look round, facing the camera on average
			local bob = math.sin(now * 2.2 + pod.Phase) * 0.18
			local yaw = math.rad(180 + MS.DuckTurn) + math.sin(now * 0.6 + pod.Phase) * math.rad(18)
			local scale = duck:GetScale()
			local lift = Config.Duck.Radius * scale * 0.82
			duck:PivotTo(CFrame.new(base + Vector3.new(0, pod.Height + lift + bob, 0)) * CFrame.Angles(0, yaw, 0))
			-- fade in as it rises (only written while it changes)
			local fade = 1 - pod.Rise ^ 3
			if fade < 0.002 then
				fade = 0
			end
			if math.abs(fade - pod.Faded) > 0.001 then
				pod.Faded = fade
				for _, d in pod.DuckParts do
					d.LocalTransparencyModifier = fade
				end
			end
		end
		pod.Tag.Enabled = pod.TagOn and pod.Rise > 0.6
	end
	for _, b in balls do
		local t = now + b.Phase
		b.Model:PivotTo(b.Base * CFrame.new(0, math.sin(t * 0.8) * 1.2, 0) * CFrame.Angles(t * 0.15, t * 0.22, 0))
	end
	-- (a replay ending while we're on screen would hand the camera back to the rig: take it again)
	if not CameraRig.isSuspended() then
		CameraRig.suspend()
	end
	local cam = Workspace.CurrentCamera
	local want = shotFrame(now)
	local cf = camCF or want
	cf = cf:Lerp(want, 1 - math.exp(-MS.CameraSmooth * dt))
	camCF = cf
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = cf
	cam.FieldOfView = MS.FieldOfView
	local effect = dof
	if effect then
		effect.FocusDistance = (cf.Position - (O + shotOf().Look)).Magnitude
	end
end

function MenuStage.show()
	if shown then
		return
	end
	shown = true
	if not folder then
		build()
	end
	local f = folder
	if f then
		f.Parent = Workspace
	end
	Quality.setMenuShown(true)
	CameraRig.suspend()
	camCF = nil
	-- soft depth of field behind the podiums (a full-screen pass: not on Low)
	if Quality.get().MenuDof then
		local effect = Instance.new("DepthOfFieldEffect")
		effect.Name = "MenuDepthOfField"
		effect.FarIntensity = 0.45
		effect.NearIntensity = 0
		effect.InFocusRadius = MS.FocusRadius
		effect.Parent = Lighting
		dof = effect
	end
	-- after the duck camera's own step, so the menu shot always wins
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 10, onRender)
end

function MenuStage.hide()
	if not shown then
		return
	end
	shown = false
	Quality.setMenuShown(false)
	RunService:UnbindFromRenderStep(RENDER_NAME)
	local effect = dof
	dof = nil
	if effect then
		effect:Destroy()
	end
	local f = folder
	if f then
		f.Parent = nil -- kept for next time
	end
	Workspace.CurrentCamera.FieldOfView = Config.Camera.FieldOfView
	CameraRig.resume()
end

function MenuStage.isShown(): boolean
	return shown
end

-- keep the hero in step with the shop (equipping a hat shows on the podium right away)
function MenuStage.watchEquips(onChange: () -> ())
	for _, name in { "EquipHat", "EquipColor" } do
		player:GetAttributeChangedSignal(name):Connect(onChange)
	end
end

return MenuStage
