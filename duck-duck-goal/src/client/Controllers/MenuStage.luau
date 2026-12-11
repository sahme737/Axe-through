--!strict
-- The home screen's 3D scene: a glossy showroom stage (local parts, far from the arena) with your
-- own duck on a turning podium in a little pool, wearing what you've equipped, two side podiums
-- that rise for the rival bots or your co-op squad, a tiered duck crowd, floating beach balls,
-- spotlights, sparkles and rising bubbles, four mode signs that rise out of the water with a 3D
-- prop popping out of each card, and a camera that glides between shots for each menu screen and
-- leans with the mouse. Tap your duck and it spins and hops. Home drives it.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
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
	Ripple: Part,
	RippleDecal: Decal,
	Diameter: number,
	Hop: number, -- poke: height of the hop
	HopV: number,
	Spin: number, -- poke: 0..1 through a full turn (1 = at rest)
}

type Sign = {
	Key: string,
	Model: Model,
	Back: Part,
	BackColor: Color3,
	Glow: PointLight,
	GlowSet: number, -- the brightness last written (a float property never reads back exactly)
	Prop: Model?,
	PropKind: string,
	Home: CFrame, -- the board's centre when up
	Rise: number,
	RiseV: number,
	UpAt: number, -- when this sign starts to rise (they come up one after another)
	Hover: boolean,
	HoverT: number,
	Press: boolean,
	PressT: number,
	Nudge: number, -- os.clock() of the last "locked" wiggle
	Parked: boolean, -- moved far under the water while down
	Phase: number,
}

local signs: { Sign } = {}
local signFolder: Folder? = nil
local topInset = 0 -- share of the screen's height taken by the title at the top (Modes)
local insetLeft, insetRight = 0, 1 -- that panel's left and right edges, as shares of the screen's width
local signsUp = false
local afterRender: (() -> ())? = nil
local pointer = Vector2.zero -- smoothed mouse position, -1..1 from the screen's centre
local waterTex: Texture? = nil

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
	glow.Brightness = MS.PodiumGlow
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
	-- a foam ring spreading on the water round the podium (separate: it stays flat, it doesn't turn)
	local ripple = part(parent, Vector3.new(d + 2, 0.05, d + 2), CFrame.new(O + Vector3.new(x, MS.Water.Y + 0.04, 0)), WHITE)
	ripple.Transparency = 1
	local rd = Instance.new("Decal")
	rd.Face = Enum.NormalId.Top
	rd.Texture = Config.texture("FoamRing", "")
	rd.Transparency = 1
	rd.Parent = ripple
	-- name plate over the duck
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(if main then MS.TagSize.X else math.min(MS.TagSize.X, MS.SideSpacing - MS.SideTagGap), MS.TagSize.Y) -- in studs, so it scales with the scene (side plates narrower, so neighbours never touch)
	-- (adorned to the top disc. StudsOffsetWorldSpace is in the adornee's own axes, and the disc is
	-- rolled 90 degrees, so its +X points up. An offset along Y pointed sideways and swung round as the
	-- podium turned: the plates slid across the screen and into each other)
	tag.StudsOffsetWorldSpace = Vector3.new(MS.DuckScale * MS.TagHeight, 0, 0)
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
		Ripple = ripple,
		RippleDecal = rd,
		Diameter = d,
		Hop = 0,
		HopV = 0,
		Spin = 1,
	}
	return pod
end

-- A ring of boxes (a curved rail or rim) round the stage, from angle a0 to a1 in degrees.
local function arcRing(parent: Instance, radius: number, a0: number, a1: number, size: Vector2, y: number, color: Color3, material: Enum.Material?): { Part }
	local out = {}
	local span = math.rad(a1 - a0)
	local n = math.max(1, math.ceil(math.abs(span) * radius / 6))
	local step = span / n
	local width = 2 * radius * math.sin(math.abs(step) / 2) + 0.2
	for i = 0, n - 1 do
		local a = math.rad(a0) + step * (i + 0.5)
		local pos = O + Vector3.new(math.cos(a) * radius, y, math.sin(a) * radius)
		local p = part(parent, Vector3.new(width, size.Y, size.X), CFrame.lookAt(pos, Vector3.new(O.X, pos.Y, O.Z)), color, material)
		table.insert(out, p)
	end
	return out
end

-- The water: tiles on the floor, a see-through surface with drifting foam, a white rim round it.
local function buildPool(parent: Instance)
	local W = MS.Water
	local tileId = Config.texture("PoolTile", "")
	if tileId ~= "" then
		-- (a texture shows on a fully transparent part: the tiles lie over the floor colour and lane lines)
		local holder = part(parent, Vector3.new(W.Diameter, 0.1, W.Diameter), CFrame.new(O + Vector3.new(0, 0.06, 0)), WHITE)
		holder.Transparency = 1
		local t = Instance.new("Texture")
		t.Face = Enum.NormalId.Top
		t.Texture = tileId
		t.StudsPerTileU = 8
		t.StudsPerTileV = 8
		t.Transparency = 0.55
		t.Parent = holder
	end
	local water = disc(parent, W.Diameter, 0.2, O + Vector3.new(0, W.Y - 0.1, 0), W.Color)
	water.Name = "Water"
	water.Transparency = W.Transparency
	water.Reflectance = 0.25
	local foamId = Config.texture("FoamPatches", "")
	if foamId ~= "" then
		local t = Instance.new("Texture")
		t.Face = Enum.NormalId.Right -- (the disc is rolled 90 degrees: its +X face is the top)
		t.Texture = foamId
		t.StudsPerTileU = 40
		t.StudsPerTileV = 40
		t.Transparency = 0.82
		t.Parent = water
		waterTex = t
	end
	arcRing(parent, W.Diameter / 2 + 0.7, 0, 360, Vector2.new(1.4, 1.3), 0.65, W.Edge)
end

-- Tiered stands of cheering ducks on the back arc (the arena's crowd textures).
local function buildStands(parent: Instance)
	local S = MS.Stands
	local near: { string } = {}
	for _, key in { "CrowdRowA", "CrowdRowB" } do
		local id = Config.texture(key, "")
		if id ~= "" then
			table.insert(near, id)
		end
	end
	local farId = Config.texture("CrowdFar", "")
	local far = if farId ~= "" then { farId } else near
	if #near == 0 then
		near = far
	end
	local rows = if Quality.level() < 2 then math.ceil(S.Rows / 2) else S.Rows
	local rng = Random.new(11)
	local span = math.rad(S.ArcTo - S.ArcFrom)
	for row = 0, rows - 1 do
		local r = S.Radius + row * S.RowDepth + S.RowDepth / 2
		local top = (row + 1) * S.RowRise
		local n = math.max(1, math.ceil(span * r / S.Segment))
		local step = span / n
		local width = 2 * r * math.sin(step / 2) + 0.15
		local skins = if row >= rows - 2 then far else near
		for i = 0, n - 1 do
			local a = math.rad(S.ArcFrom) + step * (i + 0.5)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local pos = O + dir * r + Vector3.new(0, top / 2, 0)
			local face = CFrame.lookAt(pos, Vector3.new(O.X, pos.Y, O.Z))
			part(parent, Vector3.new(width, top, S.RowDepth), face, S.Riser)
			if #skins > 0 then
				-- the fans: a strip just in front of the row's upper face
				local strip = part(parent, Vector3.new(width, S.RowRise, 0.1), face * CFrame.new(0, top / 2 - S.RowRise / 2, -S.RowDepth / 2 - 0.06), WHITE)
				strip.Transparency = 1
				local t = Instance.new("Texture")
				t.Face = Enum.NormalId.Front
				t.Texture = skins[rng:NextInteger(1, #skins)]
				t.StudsPerTileU = S.StudsPerTileU
				t.StudsPerTileV = S.RowRise
				t.OffsetStudsU = rng:NextNumber(0, S.StudsPerTileU)
				t.Parent = strip
			end
		end
	end
	-- a glowing rail along the front of the stands
	arcRing(parent, S.Radius - 0.3, S.ArcFrom, S.ArcTo, Vector2.new(0.3, 0.3), S.RowRise * 0.45, S.Rail, Enum.Material.Neon)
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
		spot.Brightness = MS.KeyLight
		spot.Color = Color3.fromRGB(255, 244, 220)
		spot.Face = Enum.NormalId.Front
		spot.Parent = face
		-- a soft visible beam, stopping well above the duck: a full-length glowing beam passed in front
		-- of it and, under bloom, washed it out to a pale pastel
		local stop = at:Lerp(O + Vector3.new(0, 1, 0), 0.45)
		local len = (at - stop).Magnitude
		local beam = part(parent, Vector3.new(len, 5, 5), CFrame.lookAt((at + stop) / 2, at) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 250, 230), Enum.Material.Neon)
		beam.Shape = Enum.PartType.Cylinder
		beam.Transparency = 0.93
	end
	buildPool(parent)
	buildStands(parent)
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
	folder = f -- (show() puts it in the Workspace)
end

----------------------------------------------------------------------------------------------------
-- Mode signs (the Modes screen): boards standing in the water with the card drawn on the front
-- and a 3D prop popping out of the card's picture. Home lays its card out on the canvas and puts
-- an invisible button over each sign (signRect), so mouse, touch and gamepad all work the same.
----------------------------------------------------------------------------------------------------

local SG = MS.Signs

local function anchorAll(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

-- A gold cup on a stand, out of parts (RANKED).
local function buildTrophy(): Model
	local m = Instance.new("Model")
	m.Name = "Trophy"
	local gold = Color3.fromRGB(255, 196, 40)
	local c = CFrame.new()
	local function gp(size: Vector3, cf: CFrame, shape: Enum.PartType?, color: Color3?): Part
		local p = part(m, size, cf, color or gold, Enum.Material.Metal)
		p.Reflectance = 0.35
		if shape then
			p.Shape = shape
		end
		return p
	end
	local up = CFrame.Angles(0, 0, math.rad(90)) -- (cylinders run along X: stand them up)
	gp(Vector3.new(2.2, 0.7, 2.2), c * CFrame.new(0, -2.3, 0), nil, Color3.fromRGB(40, 50, 90)) -- plinth
	gp(Vector3.new(0.5, 1.8, 1.8), c * CFrame.new(0, -1.75, 0) * up, Enum.PartType.Cylinder) -- foot
	gp(Vector3.new(1.4, 0.5, 0.5), c * CFrame.new(0, -0.95, 0) * up, Enum.PartType.Cylinder) -- stem
	gp(Vector3.new(2.6, 2.6, 2.6), c * CFrame.new(0, 0.4, 0), Enum.PartType.Ball) -- bowl
	gp(Vector3.new(0.3, 2.9, 2.9), c * CFrame.new(0, 1.55, 0) * up, Enum.PartType.Cylinder) -- lip
	for _, sx in { -1, 1 } do
		gp(Vector3.new(0.35, 1.4, 0.35), c * CFrame.new(sx * 1.55, 0.6, 0) * CFrame.Angles(0, 0, sx * math.rad(-20)))
	end
	local star = gp(Vector3.new(0.9, 0.9, 0.2), c * CFrame.new(0, 0.5, -1.3) * CFrame.Angles(0, 0, math.rad(45)), nil, WHITE)
	star.Material = Enum.Material.Neon
	m.WorldPivot = CFrame.new()
	return m
end

local function buildProp(kind: string): Model?
	if kind == "Bots" then
		local m = buildDuck(MenuStage.look("Tangerine", "Goggles", ""), 1.25)
		return m
	elseif kind == "Coop" then
		local m = Instance.new("Model")
		m.Name = "Squad"
		local squad = {
			{ Color = "Lime", Hat = "Mohawk", X = -1.2, Y = 0 },
			{ Color = "Sky", Hat = "PropellerCap", X = 1.2, Y = 0.25 },
		}
		for _, spec in squad do
			local d = buildDuck(MenuStage.look(spec.Color, spec.Hat, ""), 0.95)
			d:PivotTo(CFrame.new(spec.X, spec.Y, 0) * CFrame.Angles(0, spec.X * 0.25, 0))
			d.Parent = m
		end
		m.WorldPivot = CFrame.new()
		return m
	elseif kind == "Online" then
		local m = BallModel.build(1)
		anchorAll(m)
		m:ScaleTo(0.36)
		return m
	elseif kind == "Ranked" then
		local m = buildTrophy()
		m:ScaleTo(0.85)
		return m
	end
	return nil
end

local function signHome(index: number, count: number): CFrame
	local x = (index - (count + 1) / 2) * SG.Spacing
	local pos = O + Vector3.new(x, SG.Bottom + SG.Size.Y / 2, SG.Z - math.abs(x) * SG.ArcBack)
	local eye = O + (MS.Shots.Modes or MS.Shots.Main).Eye
	return CFrame.lookAt(pos, Vector3.new(eye.X, pos.Y, eye.Z)) -- (front, -Z, faces the camera; stays upright)
end

-- Make one sign; returns the canvas to lay the card out on.
function MenuStage.addSign(key: string, index: number, count: number, colors: { Color3 }, propKind: string): Frame
	-- (their own folder, so Home can make them at start without building the whole stage yet)
	local parent = signFolder
	if not parent then
		local f = Instance.new("Folder")
		f.Name = "MenuSigns"
		signFolder = f
		parent = f
	end
	local m = Instance.new("Model")
	m.Name = "Sign_" .. key
	local size = SG.Size
	local board = part(m, size, CFrame.new(), WHITE)
	board.Name = "Board"
	local backColor = UiKit.darken(colors[2], 0.15)
	local back = part(m, size + Vector3.new(0.7, 0.7, -0.1), CFrame.new(0, 0, 0.3), backColor)
	back.Name = "Back"
	local glow = Instance.new("PointLight")
	glow.Color = colors[1]
	glow.Range = 12
	glow.Brightness = 0
	glow.Parent = board
	-- a post down into the water and a float ring where it meets the surface
	local postLen = SG.Bottom + 6
	local post = part(m, Vector3.new(postLen, 0.9, 0.9), CFrame.new(0, -size.Y / 2 - postLen / 2 + 0.3, 0.3) * CFrame.Angles(0, 0, math.rad(90)), WHITE)
	post.Shape = Enum.PartType.Cylinder
	local float = part(m, Vector3.new(0.9, 3.4, 3.4), CFrame.new(0, -size.Y / 2 - SG.Bottom + MS.Water.Y, 0.3) * CFrame.Angles(0, 0, math.rad(90)), colors[1])
	float.Shape = Enum.PartType.Cylinder
	m.WorldPivot = CFrame.new()
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Card"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = SG.Canvas
	sg.LightInfluence = 0.15
	sg.ClipsDescendants = true
	sg.Adornee = board
	sg.Parent = board
	local canvas = UiKit.frame(sg, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, 1)
	canvas.Name = "Canvas"
	local home = signHome(index, count)
	m:PivotTo(home * CFrame.new(0, -60, 0)) -- (parked out of sight until it rises)
	m.Parent = parent
	local prop = buildProp(propKind)
	if prop then
		prop:PivotTo(home * CFrame.new(0, -60, 0)) -- (parked with its sign)
		prop.Parent = parent
	end
	table.insert(signs, {
		Key = key,
		Model = m,
		Back = back,
		BackColor = backColor,
		Glow = glow,
		GlowSet = 0,
		Prop = prop,
		PropKind = propKind,
		Home = home,
		Rise = 0,
		RiseV = 0,
		UpAt = 0,
		Hover = false,
		HoverT = 0,
		Press = false,
		PressT = 0,
		Nudge = -10,
		Parked = true,
		Phase = index * 1.7,
	})
	return canvas
end

local function signOf(key: string): Sign?
	for _, sg in signs do
		if sg.Key == key then
			return sg
		end
	end
	return nil
end

-- Raise the signs (one after another) or sink them back into the water.
function MenuStage.setSignsUp(on: boolean)
	if on == signsUp then
		return
	end
	signsUp = on
	local now = os.clock()
	for i, sg in signs do
		sg.UpAt = now + 0.25 + (i - 1) * 0.08 -- (after the podium duck has started to sink)
		if not on then
			sg.Hover = false
			sg.Press = false
		end
	end
end

function MenuStage.hoverSign(key: string, on: boolean)
	local sg = signOf(key)
	if sg then
		sg.Hover = on
		if not on then
			sg.Press = false
		end
	end
end

function MenuStage.pressSign(key: string, on: boolean)
	local sg = signOf(key)
	if sg then
		sg.Press = on
	end
end

-- a little "no" wiggle (a locked mode); on touch it also drops the hover the tap left behind
function MenuStage.nudgeSign(key: string)
	local sg = signOf(key)
	if sg then
		sg.Nudge = os.clock()
		sg.Press = false
		if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
			sg.Hover = false
		end
	end
end

-- a finger lifted anywhere: no sign stays pushed in (touch doesn't always send the button's up)
function MenuStage.releaseSigns()
	for _, sg in signs do
		sg.Press = false
	end
end

local SIGN_CORNERS = {
	Vector3.new(-SG.Size.X / 2, -SG.Size.Y / 2, -SG.Size.Z / 2),
	Vector3.new(SG.Size.X / 2, -SG.Size.Y / 2, -SG.Size.Z / 2),
	Vector3.new(-SG.Size.X / 2, SG.Size.Y / 2, -SG.Size.Z / 2),
	Vector3.new(SG.Size.X / 2, SG.Size.Y / 2, -SG.Size.Z / 2),
}

local function signLift(sg: Sign): number
	return -(SG.Size.Y + SG.Bottom + 3) * (1 - sg.Rise)
end

-- The sign's resting card area on screen (top-left and size, in the same space as AbsolutePosition),
-- or nil while the signs are down or off screen. Uses the standing pose, so rising, hover and bob
-- don't move the hit box.
function MenuStage.signRect(key: string): (Vector2?, Vector2?)
	local sg = signOf(key)
	if not sg or not shown or not signsUp then
		return nil, nil
	end
	local cam = Workspace.CurrentCamera
	local cf = sg.Home -- (where it will stand, so the button is there from the start)
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, c in SIGN_CORNERS do
		local p = cam:WorldToScreenPoint(cf:PointToWorldSpace(c))
		if p.Z <= 0 then
			return nil, nil
		end
		minX = math.min(minX, p.X)
		minY = math.min(minY, p.Y)
		maxX = math.max(maxX, p.X)
		maxY = math.max(maxY, p.Y)
	end
	return Vector2.new(minX, minY), Vector2.new(maxX - minX, maxY - minY)
end

-- How much of the screen's height (0..1) the screen title covers at the top, and (optional) the
-- left and right edges of that panel as shares of the screen's width (default: full width).
function MenuStage.setTopInset(share: number, left: number?, right: number?)
	topInset = math.clamp(share, 0, 0.45)
	insetLeft = left or 0
	insetRight = right or 1
end

-- Called at the end of every stage frame, after the camera moved (Home places the sign buttons).
function MenuStage.onAfterRender(fn: () -> ())
	afterRender = fn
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
	podiums[1].Tag.Size = UDim2.fromScale(MS.TagSize.X, MS.TagSize.Y)
	podiums[1].WantRise = 1
	podiums[2].WantRise = 0
	podiums[3].WantRise = 0
end

-- Ducks on the podiums (rival bots, or a co-op squad). nil = an empty podium with a label.
-- `count` (1-3, default 3) podiums rise: 1 = the centre one, 2 = the two side ones (the match size).
function MenuStage.setLineup(looks: { Look? }, emptyLabel: string, count: number?)
	if not folder then
		return
	end
	local n = math.clamp(count or 3, 1, 3)
	local order = if n == 1 then { 1 } elseif n == 2 then { 2, 3 } else { 1, 2, 3 }
	for i = 1, 3 do
		podiums[i].WantRise = 0
	end
	for k, i in order do
		local look = looks[k]
		setPodium(podiums[i], look, if look then look.Name else emptyLabel)
		podiums[i].Tag.Size = UDim2.fromScale(math.min(MS.LineupTagWidth, MS.TagSize.X), MS.TagSize.Y)
		podiums[i].WantRise = 1
	end
end

-- Sink every podium (the Modes screen: the signs take the stage). The ducks stay for the way back.
function MenuStage.clearPodiums()
	for _, pod in podiums do
		pod.WantRise = 0
	end
end

function MenuStage.setShot(name: string)
	shot = name
end

----------------------------------------------------------------------------------------------------
-- Animation and camera
----------------------------------------------------------------------------------------------------

local function shotOf(): { Eye: Vector3, Look: Vector3, FitWidth: number?, FitTop: Vector3?, FitHalfWidth: number?, MaxTilt: number?, MaxPan: number?, MaxBack: number? }
	return MS.Shots[shot] or MS.Shots.Main
end

local function shotFrame(now: number): CFrame
	local s = shotOf()
	local sway = Vector3.new(math.sin(now * 0.35) * 0.6, math.sin(now * 0.5) * 0.25, 0)
	local look = O + s.Look
	local eye = O + s.Eye
	local fit = s.FitWidth
	if fit then
		-- back off along the view line until FitWidth studs either side of Look fit the screen
		local view = Workspace.CurrentCamera.ViewportSize
		local aspect = if view.Y > 0 then view.X / view.Y else 16 / 9
		local need = fit / (math.tan(math.rad(MS.FieldOfView / 2)) * aspect)
		local off = eye - look
		if off.Magnitude < need then
			eye = look + off.Unit * need
		end
	end
	-- what must stay below the screen's top panel: the signs' tops (Modes) or the duck's head (Main)
	local topPt: Vector3? = if s.FitTop then O + s.FitTop elseif s.FitWidth then O + Vector3.new(0, SG.Bottom + SG.Size.Y + SG.TopRoom, SG.Z) else nil
	if topPt and topInset > 0 then
		-- keep the top of the signs below the screen's title: first tilt the view up a little (the
		-- signs slide down the screen, same size), and only back off if the bottom would leave it
		local top = topPt
		local bottom = Vector3.new(top.X, O.Y + MS.Water.Y, top.Z)
		local tanHalf = math.tan(math.rad(MS.FieldOfView / 2))
		local allowed = math.max(0.1, 1 - 2 * topInset) * tanHalf -- (tan of the highest angle above centre)
		local view = Workspace.CurrentCamera.ViewportSize
		local tanSide = tanHalf * (if view.Y > 0 then view.X / view.Y else 16 / 9)
		local maxTilt = s.MaxTilt or MS.MaxTilt
		local maxPan = s.MaxPan or 0
		local half = s.FitHalfWidth or 3
		local maxBack = s.MaxBack or math.huge
		local backed = 0
		local panned = 0
		local function fits(): (boolean, boolean, number)
			local fwd = (look - eye).Unit
			local right = fwd:Cross(Vector3.yAxis).Unit
			local up = right:Cross(fwd)
			local rt, rb = top - eye, bottom - eye
			local at, ab = rt:Dot(fwd), rb:Dot(fwd)
			local topOk = at <= 0 or rt:Dot(up) / at <= allowed
			local x1 = 1
			if not topOk then
				-- only a panel actually above the point counts (Main's level panel only reaches over
				-- the duck on some screens): FitHalfWidth studs either side of it, as shares of the screen's width
				local x0 = 0.5 + 0.5 * (rt:Dot(right) - half) / at / tanSide
				x1 = 0.5 + 0.5 * (rt:Dot(right) + half) / at / tanSide
				topOk = x1 < insetLeft or x0 > insetRight
			end
			local bottomOk = ab > 0 and rb:Dot(up) / ab >= -0.92 * tanHalf
			return topOk, bottomOk, x1
		end
		for _ = 1, 60 do
			local topOk, bottomOk, x1 = fits()
			if topOk then
				break
			end
			if panned < maxPan and x1 < 0.95 then
				-- first slide the camera sideways, so the point moves right, out from under the panel
				-- (same size, same height)
				local side = (look - eye):Cross(Vector3.yAxis).Unit * 0.25
				eye -= side
				look -= side
				panned += 0.25
			elseif bottomOk and look.Y - (O.Y + s.Look.Y) < maxTilt then
				look += Vector3.new(0, 0.25, 0)
			elseif backed < maxBack then
				eye += (eye - look).Unit * 1
				backed += 1
			else
				break -- (as good as it gets: a slight overlap beats a tiny duck)
			end
		end
	end
	eye += sway
	local base = CFrame.lookAt(eye, look)
	-- lean with the mouse, so the scene moves in layers like a real space
	local lean = base.RightVector * (pointer.X * MS.Parallax.X) - base.UpVector * (pointer.Y * MS.Parallax.Y)
	return CFrame.lookAt(eye + lean, look)
end

local function updatePointer(dt: number)
	local want = Vector2.zero
	local kind = UserInputService:GetLastInputType()
	if kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseWheel then
		local view = Workspace.CurrentCamera.ViewportSize
		if view.X > 0 and view.Y > 0 then
			local m = UserInputService:GetMouseLocation()
			want = Vector2.new(math.clamp(m.X / view.X * 2 - 1, -1, 1), math.clamp(m.Y / view.Y * 2 - 1, -1, 1))
		end
	end
	pointer = pointer:Lerp(want, 1 - math.exp(-3 * dt))
end

local function renderSigns(now: number, frameDt: number)
	local dt = math.min(frameDt, 1 / 30) -- (the springs stay stable through a hitch)
	for _, sg in signs do
		local want = if signsUp and now >= sg.UpAt then 1 else 0
		-- a springy rise (a small overshoot) and a quicker sink
		local k = if want > 0 then 150 else 260
		sg.RiseV = math.clamp(sg.RiseV + ((want - sg.Rise) * k - sg.RiseV * 16) * dt, -20, 20)
		sg.Rise = math.clamp(sg.Rise + sg.RiseV * dt, -0.05, 1.08)
		local hoverGoal = if sg.Hover then 1 else 0
		sg.HoverT += (hoverGoal - sg.HoverT) * math.min(1, dt * 12)
		local pressGoal = if sg.Press then 1 else 0
		sg.PressT += (pressGoal - sg.PressT) * math.min(1, dt * 20)
		if sg.Rise < 0.01 and want == 0 then
			-- under the water: park it well out of sight (the water is see-through), once
			if not sg.Parked then
				sg.Parked = true
				sg.Model:PivotTo(sg.Home * CFrame.new(0, -60, 0))
				if sg.Prop then
					sg.Prop:PivotTo(sg.Home * CFrame.new(0, -60, 0))
				end
			end
			continue
		end
		sg.Parked = false
		local bob = math.sin(now * 1.3 + sg.Phase) * 0.12 * sg.Rise
		local wiggle = 0
		local since = now - sg.Nudge
		if since < 0.45 then
			wiggle = math.sin(since * 40) * math.rad(5) * (1 - since / 0.45)
		end
		local h = sg.HoverT
		local cf = sg.Home
			* CFrame.new(0, signLift(sg) + bob + h * SG.HoverLift - sg.PressT * 0.3, -h * SG.HoverForward + sg.PressT * 0.5)
			* CFrame.Angles(math.rad(-4 * h), math.sin(now * 0.45 + sg.Phase) * math.rad(2.5) + wiggle, math.sin(now * 0.7 + sg.Phase) * math.rad(0.8))
		sg.Model:PivotTo(cf)
		local bright = math.floor(10 * MS.SignGlow * h + 0.5) / 10
		if sg.GlowSet ~= bright then
			sg.GlowSet = bright
			sg.Glow.Brightness = bright
		end
		local lit = sg.HoverT > 0.5
		local mat = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if sg.Back.Material ~= mat then
			sg.Back.Material = mat
			sg.Back.Color = sg.BackColor
		end
		local prop = sg.Prop
		if prop then
			local spin = if sg.PropKind == "Online" then now * 0.9 else math.sin(now * 0.8 + sg.Phase) * math.rad(25) + h * math.sin(now * 6) * math.rad(10)
			local pbob = math.sin(now * 2 + sg.Phase) * 0.18 + h * 0.5
			local tilt = if sg.PropKind == "Online" then CFrame.Angles(0.3, spin, 0.2) else CFrame.Angles(0, spin, 0)
			prop:PivotTo(cf * CFrame.new(0, SG.PropUp + pbob, -SG.PropForward - h * 0.4) * tilt)
		end
	end
end

local function onRender(dt: number)
	local now = os.clock()
	updatePointer(dt)
	for _, pod in podiums do
		pod.Rise += (pod.WantRise - pod.Rise) * math.min(1, dt * 6)
		local y = -(pod.Height + 2) * (1 - pod.Rise) - 0.1
		local base = O + Vector3.new(pod.X, y, 0)
		pod.Base:PivotTo(CFrame.new(base) * CFrame.Angles(0, now * 0.25 + pod.Phase, 0))
		local duck = pod.Duck
		if duck then
			-- idle: a gentle bob and a slow look round, facing the camera on average
			-- poked: a hop and a full spin
			if pod.HopV ~= 0 or pod.Hop > 0 then
				pod.HopV -= 70 * dt
				pod.Hop += pod.HopV * dt
				if pod.Hop <= 0 then
					pod.Hop = 0
					pod.HopV = 0
				end
			end
			pod.Spin = math.min(1, pod.Spin + dt / 0.9)
			local spinYaw = math.pi * 2 * (1 - (1 - pod.Spin) ^ 3)
			local bob = math.sin(now * 2.2 + pod.Phase) * 0.18 + pod.Hop
			local yaw = math.rad(180 + MS.DuckTurn) + math.sin(now * 0.6 + pod.Phase) * math.rad(18) + spinYaw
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
		-- a foam ring spreading out from a standing podium
		local wet = math.clamp((pod.Rise - 0.8) / 0.2, 0, 1)
		if wet > 0 then
			local t = (now * 0.45 + pod.Phase) % 1
			local d = pod.Diameter + 1 + t * 6
			pod.Ripple.Size = Vector3.new(d, 0.05, d)
			pod.RippleDecal.Transparency = 1 - wet * (1 - t) * 0.7
		elseif pod.RippleDecal.Transparency < 1 then
			pod.RippleDecal.Transparency = 1
		end
	end
	renderSigns(now, dt)
	local wt = waterTex
	if wt then
		wt.OffsetStudsU = (now * 1.2) % 40
		wt.OffsetStudsV = (now * 0.7) % 40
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
	local fn = afterRender
	if fn then
		fn()
	end
end

-- A tap or click at a screen point (InputObject.Position): if it lands on the hero duck, it hops
-- and spins with a puff of sparkles. Returns whether it did.
function MenuStage.poke(at: Vector2): boolean
	local pod = podiums[1]
	local duck = if pod then pod.Duck else nil
	if not shown or not duck or pod.Rise < 0.9 or pod.Hop > 0.5 then
		return false
	end
	local ray = Workspace.CurrentCamera:ScreenPointToRay(at.X, at.Y)
	local center = duck:GetPivot().Position
	local radius = Config.Duck.Radius * duck:GetScale() * 1.25
	local toC = center - ray.Origin
	local along = toC:Dot(ray.Direction)
	if along < 0 or (toC - ray.Direction * along).Magnitude > radius then
		return false
	end
	pod.HopV = 16
	pod.Hop = 0.01
	pod.Spin = 0
	pod.Burst:Emit(18)
	return true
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
	local sf = signFolder
	if sf then
		sf.Parent = Workspace
	end
	pointer = Vector2.zero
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
	local sf = signFolder
	if sf then
		sf.Parent = nil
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
