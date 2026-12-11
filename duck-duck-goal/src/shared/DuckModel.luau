--!strict
-- Builds a rubber duck out of smooth ellipsoids (SpecialMesh spheres), so it looks right with no
-- uploaded meshes. The duck faces -Z (Roblox forward). Visual parts are massless and welded to the
-- collision sphere ("Root").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))

local DuckModel = {}

local function darker(c: Color3, f: number): Color3
	return Color3.new(c.R * f, c.G * f, c.B * f)
end

local function blob(
	model: Model,
	root: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Reflectance = 0.04
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.CFrame = root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

local function block(
	model: Model,
	root: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

local function hat(model: Model, root: BasePart, kind: string)
	local head = CFrame.new(0, 1.55, -0.9)
	if kind == "Mohawk" then
		local pink = Color3.fromRGB(255, 92, 170)
		for i = 0, 3 do
			local z = -0.55 + i * 0.4
			blob(
				model,
				root,
				"Mohawk",
				Vector3.new(0.32, 1.0 - math.abs(i - 1.5) * 0.15, 0.55),
				head * CFrame.new(0, 0.95, z) * CFrame.Angles(math.rad(-15 + i * 10), 0, 0),
				pink
			)
		end
	elseif kind == "Goggles" then
		local strap = Color3.fromRGB(40, 50, 70)
		block(
			model,
			root,
			"GoggleStrap",
			Vector3.new(0.35, 2.02, 2.02),
			head * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
			strap,
			Enum.PartType.Cylinder
		)
		for _, x in { -0.45, 0.45 } do
			local lens = blob(
				model,
				root,
				"GoggleLens",
				Vector3.new(0.75, 0.6, 0.35),
				head * CFrame.new(x, 0.32, -0.88),
				Color3.fromRGB(110, 230, 255),
				Enum.Material.Glass
			)
			lens.Transparency = 0.15
			lens.Reflectance = 0.3
		end
	elseif kind == "PirateHat" then
		local black = Color3.fromRGB(30, 30, 36)
		blob(model, root, "HatBrim", Vector3.new(2.6, 0.35, 1.7), head * CFrame.new(0, 0.85, 0.05), black)
		blob(model, root, "HatTop", Vector3.new(2.0, 1.0, 1.25), head * CFrame.new(0, 1.15, 0.05), black)
		blob(model, root, "HatSkull", Vector3.new(0.4, 0.4, 0.1), head * CFrame.new(0, 1.2, -0.62), Color3.new(1, 1, 1))
	elseif kind == "Crown" then
		local gold = Color3.fromRGB(255, 200, 40)
		local band = block(
			model,
			root,
			"CrownBand",
			Vector3.new(0.55, 1.35, 1.35),
			head * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)),
			gold,
			Enum.PartType.Cylinder
		)
		band.Material = Enum.Material.Metal
		band.Reflectance = 0.3
		for i = 0, 4 do
			local a = math.rad(i * 72)
			local point = blob(
				model,
				root,
				"CrownPoint",
				Vector3.new(0.32, 0.6, 0.32),
				head * CFrame.new(math.sin(a) * 0.58, 1.42, -math.cos(a) * 0.58),
				gold,
				Enum.Material.Metal
			)
			point.Reflectance = 0.3
			blob(
				model,
				root,
				"CrownTip",
				Vector3.new(0.18, 0.18, 0.18),
				head * CFrame.new(math.sin(a) * 0.58, 1.75, -math.cos(a) * 0.58),
				gold,
				Enum.Material.Metal
			)
		end
		local gems = { Color3.fromRGB(255, 50, 80), Color3.fromRGB(60, 140, 255), Color3.fromRGB(60, 220, 120) }
		for i, x in { -0.4, 0, 0.4 } do
			blob(
				model,
				root,
				"CrownGem",
				Vector3.new(0.22, 0.26, 0.12),
				head * CFrame.new(x, 1.0, -0.66 + math.abs(x) * 0.18),
				gems[i],
				Enum.Material.Neon
			)
		end
	elseif kind == "CowboyHat" then
		local brown = Color3.fromRGB(160, 100, 50)
		blob(model, root, "HatBrim", Vector3.new(2.9, 0.22, 2.5), head * CFrame.new(0, 0.82, 0.05), brown)
		blob(model, root, "HatTop", Vector3.new(1.45, 1.05, 1.55), head * CFrame.new(0, 1.22, 0.05), brown)
		blob(model, root, "HatBand", Vector3.new(1.5, 0.28, 1.6), head * CFrame.new(0, 0.98, 0.05), Color3.fromRGB(70, 40, 25))
		blob(model, root, "HatDent", Vector3.new(0.5, 0.3, 1.1), head * CFrame.new(0, 1.72, 0.05), darker(brown, 0.85))
	elseif kind == "PropellerCap" then
		local red = Color3.fromRGB(240, 60, 60)
		local blue = Color3.fromRGB(50, 110, 240)
		blob(model, root, "CapDome", Vector3.new(1.95, 1.1, 1.95), head * CFrame.new(0, 0.72, 0.05), red)
		blob(model, root, "CapPanel", Vector3.new(0.7, 1.12, 1.97), head * CFrame.new(0, 0.73, 0.05), blue)
		blob(model, root, "CapVisor", Vector3.new(1.3, 0.16, 0.9), head * CFrame.new(0, 0.62, -0.95), blue)
		block(
			model,
			root,
			"CapStem",
			Vector3.new(0.4, 0.14, 0.14),
			head * CFrame.new(0, 1.42, 0.05) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(255, 210, 40),
			Enum.PartType.Cylinder
		)
		-- the propeller is held by a Weld (not a WeldConstraint) so clients can spin it (Celebrations)
		local yellow = Color3.fromRGB(255, 210, 40)
		local hub = Instance.new("Part")
		hub.Name = "PropellerHub"
		hub.Size = Vector3.new(1.9, 0.08, 0.34)
		hub.Color = yellow
		hub.Material = Enum.Material.SmoothPlastic
		hub.CanCollide = false
		hub.CanQuery = false
		hub.CanTouch = false
		hub.Massless = true
		local offset = head * CFrame.new(0, 1.62, 0.05)
		hub.CFrame = root.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Name = "Spin"
		weld.Part0 = root
		weld.Part1 = hub
		weld.C0 = offset
		weld.Parent = hub
		hub.Parent = model
		local blade2 = block(model, root, "PropellerBlade", Vector3.new(0.34, 0.08, 1.9), offset, Color3.fromRGB(240, 60, 60))
		local wc = blade2:FindFirstChildOfClass("WeldConstraint")
		if wc then
			wc.Part0 = hub -- rides on the spinning hub
		end
	elseif kind == "VikingHelmet" then
		local steel = Color3.fromRGB(170, 178, 190)
		local dome = blob(model, root, "HelmDome", Vector3.new(2.1, 1.3, 2.1), head * CFrame.new(0, 0.7, 0.05), steel, Enum.Material.Metal)
		dome.Reflectance = 0.2
		block(
			model,
			root,
			"HelmBand",
			Vector3.new(0.32, 2.12, 2.12),
			head * CFrame.new(0, 0.4, 0.05) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(150, 95, 45),
			Enum.PartType.Cylinder
		)
		blob(model, root, "HelmRidge", Vector3.new(0.3, 0.35, 2.0), head * CFrame.new(0, 1.3, 0.05), Color3.fromRGB(150, 95, 45))
		local horn = Color3.fromRGB(245, 235, 210)
		for _, side in { -1, 1 } do
			blob(
				model,
				root,
				"HelmHorn",
				Vector3.new(0.5, 1.1, 0.5),
				head * CFrame.new(side * 1.12, 1.05, 0.05) * CFrame.Angles(0, 0, math.rad(-side * 40)),
				horn
			)
			blob(
				model,
				root,
				"HelmHornTip",
				Vector3.new(0.3, 0.7, 0.3),
				head * CFrame.new(side * 1.5, 1.65, 0.05) * CFrame.Angles(0, 0, math.rad(-side * 15)),
				horn
			)
		end
	end
end


-- Expression parts (Controllers/Expressions animates them on live ducks, locally): angry brows,
-- a glyph panel in front of each eye (spiral "@" when bonked, happy "^"), and an O mouth. All are
-- flagged Face; hidden ones also FaceHidden, so DuckModel.neutralFace can reset a replay clone.
local function hidden(p: Part)
	p:SetAttribute("Face", true)
	p:SetAttribute("FaceHidden", true)
	p.Transparency = 1
	p.CastShadow = false
end

-- browZ: the brows' Z; mouth: where the surprised "O" blob sits (nil = none: Expressions copes, and
-- the v3 duck's open bill already reads surprised)
local function addFace(model: Model, root: BasePart, eyeX: number, eyeY: number, frontZ: number, browZ: number, mouth: Vector3?)
	local dark = Color3.fromRGB(28, 24, 30)
	for _, side in { -1, 1 } do
		local brow = blob(
			model,
			root,
			if side < 0 then "BrowL" else "BrowR",
			Vector3.new(math.min(0.58, eyeX * 1.5), 0.14, 0.26),
			CFrame.new(side * eyeX, eyeY + 0.4, browZ) * CFrame.Angles(0, 0, math.rad(side * 20)),
			dark
		)
		hidden(brow)
		local panel = block(model, root, if side < 0 then "GlyphL" else "GlyphR", Vector3.new(math.min(0.62, eyeX * 1.6), 0.62, 0.05), CFrame.new(side * eyeX, eyeY, frontZ - 0.04), dark)
		hidden(panel)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Glyph"
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(100, 100)
		gui.LightInfluence = 0.4
		gui.MaxDistance = Config.Expressions.MaxDistance
		gui.Enabled = false
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		label.TextScaled = true
		label.TextColor3 = Config.Expressions.GlyphColor
		label.Text = ""
		label.Parent = gui
		gui.Parent = panel
	end
	if mouth then
		hidden(blob(model, root, "Mouth", Vector3.new(0.42, 0.4, 0.22), CFrame.new(mouth), dark))
	end
end

local DUCK_MESHES = { "DuckBody", "DuckWings", "DuckBeak", "DuckEyeWhites", "DuckPupils", "DuckEyeShine" }
local HAT_MESHES: { [string]: { string } } = {
	Mohawk = { "HatMohawk" },
	Goggles = { "HatGogglesStrap", "HatGogglesLenses" },
	PirateHat = { "HatPirate", "HatPirateSkull" },
}

-- The smooth mesh duck (used once its meshes are imported).
local function meshDuck(model: Model, root: BasePart, bodyColor: Color3, hatKind: string): BasePart
	local body = MeshKit.welded(model, root, "DuckBody", bodyColor)
	MeshKit.welded(model, root, "DuckWings", darker(bodyColor, 0.88))
	MeshKit.welded(model, root, "DuckBeak", Config.Colors.Beak)
	MeshKit.welded(model, root, "DuckEyeWhites", Color3.new(1, 1, 1)):SetAttribute("Eye", true)
	local pupils = MeshKit.welded(model, root, "DuckPupils", Color3.fromRGB(20, 20, 26))
	pupils:SetAttribute("Eye", true)
	pupils:SetAttribute("Pupil", true)
	local shine = MeshKit.welded(model, root, "DuckEyeShine", Color3.new(1, 1, 1), Enum.Material.Neon)
	shine:SetAttribute("Eye", true)
	shine:SetAttribute("Pupil", true)
	addFace(model, root, 0.32, 1.92, -1.98, -1.98 + 0.16, Vector3.new(0, 1.2, -2.42)) -- matches tools/meshgen EYE (option B, closer + bigger)
	local hatPieces = HAT_MESHES[hatKind]
	if hatPieces and MeshKit.has(table.unpack(hatPieces)) then
		if hatKind == "Mohawk" then
			MeshKit.welded(model, root, "HatMohawk", Color3.fromRGB(255, 92, 170))
		elseif hatKind == "Goggles" then
			MeshKit.welded(model, root, "HatGogglesStrap", Color3.fromRGB(40, 50, 70))
			local lens = MeshKit.welded(model, root, "HatGogglesLenses", Color3.fromRGB(110, 230, 255), Enum.Material.Glass)
			lens.Transparency = 0.15
			lens.Reflectance = 0.3
		elseif hatKind == "PirateHat" then
			MeshKit.welded(model, root, "HatPirate", Color3.fromRGB(30, 30, 36))
			MeshKit.welded(model, root, "HatPirateSkull", Color3.new(1, 1, 1))
		end
	else
		hat(model, root, hatKind)
	end
	return body
end

-- v3: the glossy molded rubber duck (UV-mapped meshes wearing PBR maps, see Config.Meshes.Pbr),
-- with an open beak and set-in eyes. Used once MeshKit.preload has made the body MeshPart and
-- every Duck3 id is filled. Duck A (tools/blender/duck/export_game.py): Duck3Body carries the whole
-- moulded wing relief, the eyelids and the paint; Duck3Wings is only the two free wing tips (plain
-- body colour), which is what the cutscene flaps; Duck3Mouth is the dark lining of both bill halves.
local DUCK3_MESHES = {
	"Duck3Body",
	"Duck3Wings",
	"Duck3BeakUpper",
	"Duck3BeakLower",
	"Duck3Mouth",
	"Duck3EyeWhites",
	"Duck3Iris",
	"Duck3Pupils",
	"Duck3EyeShine",
}
local HAT3_MESHES: { [string]: { string } } = {
	Mohawk = { "Hat3Mohawk" },
	Goggles = { "Hat3GogglesStrap", "Hat3GogglesLenses" },
}
-- Only the body becomes a real MeshPart wearing the PBR maps (MeshKit.preload). The face, beak,
-- wings and hats stay SpecialMesh pieces, because Expressions and GoalCutscene blink, look, squash
-- and flap through SpecialMesh.Scale/Offset.
DuckModel.Meshes = { "Duck3Body" }
local function duck3Ready(): boolean
	return Config.Duck3.LookUploaded and MeshKit.ready("Duck3Body") and MeshKit.has(table.unpack(DUCK3_MESHES))
end

local function meshDuck3(model: Model, root: BasePart, bodyColor: Color3, hatKind: string): BasePart
	local D = Config.Duck3
	local body = MeshKit.welded(model, root, "Duck3Body", bodyColor)
	MeshKit.welded(model, root, "Duck3Wings", bodyColor).Name = "DuckWings" -- the cutscene flaps "DuckWings"
	body.Name = "DuckBody"
	-- rest size and offset, so Expressions and neutralFace can undo a squash on the MeshPart body
	body:SetAttribute("RestSize", body.Size)
	body:SetAttribute("RestRel", root.CFrame:ToObjectSpace(body.CFrame))
	MeshKit.welded(model, root, "Duck3BeakUpper", Config.Colors.Beak)
	MeshKit.welded(model, root, "Duck3BeakLower", darker(Config.Colors.Beak, 0.92))
	MeshKit.welded(model, root, "Duck3Mouth", D.Mouth)
	local whites = MeshKit.welded(model, root, "Duck3EyeWhites", D.Sclera)
	whites:SetAttribute("Eye", true)
	local iris = MeshKit.welded(model, root, "Duck3Iris", D.Iris)
	iris:SetAttribute("Eye", true)
	iris:SetAttribute("Pupil", true)
	local pupils = MeshKit.welded(model, root, "Duck3Pupils", Color3.fromRGB(12, 12, 16))
	pupils:SetAttribute("Eye", true)
	pupils:SetAttribute("Pupil", true)
	local shine = MeshKit.welded(model, root, "Duck3EyeShine", Color3.new(1, 1, 1), Enum.Material.Neon)
	shine:SetAttribute("Eye", true)
	shine:SetAttribute("Pupil", true)
	-- a blink closes every eye piece onto the eyeballs' line, so the iris, pupil and shine (whose own
	-- centres sit higher) do not float above the slit: EyeLine = how far that line is from the piece
	local lineY = root.CFrame:PointToObjectSpace(whites.Position).Y
	for _, piece in { iris, pupils, shine } do
		piece:SetAttribute("EyeLine", lineY - root.CFrame:PointToObjectSpace(piece.Position).Y)
		piece:SetAttribute("LookScale", D.LookScale)
	end
	addFace(model, root, D.Face.EyeX, D.Face.EyeY, D.Face.FrontZ, D.Face.BrowZ, nil)
	local hat3 = HAT3_MESHES[hatKind]
	if hat3 and MeshKit.has(table.unpack(hat3)) then
		if hatKind == "Mohawk" then
			MeshKit.welded(model, root, "Hat3Mohawk", D.Mohawk)
		else
			MeshKit.welded(model, root, "Hat3GogglesStrap", D.GogglesRim)
			local lens = MeshKit.welded(model, root, "Hat3GogglesLenses", D.GogglesLens, Enum.Material.Glass)
			lens.Transparency = 0.55
			lens.Reflectance = 0.25
		end
	elseif hatKind == "PirateHat" and MeshKit.has("HatPirate", "HatPirateSkull") then
		MeshKit.welded(model, root, "HatPirate", Color3.fromRGB(30, 30, 36))
		MeshKit.welded(model, root, "HatPirateSkull", Color3.new(1, 1, 1))
	else
		hat(model, root, hatKind)
	end
	return body
end

-- A body finish from the shop (Chrome, Lava Glow, Galaxy, VIP Gold). Looks only.
export type Finish = { Material: Enum.Material?, Reflectance: number?, Sparkle: boolean? }

local BODY_PARTS = { DuckBody = true, DuckWings = true, Body = true, Chest = true, Tail = true, Head = true, WingL = true, WingR = true }

local function applyFinish(model: Model, finish: Finish?)
	if not finish then
		return
	end
	local first: BasePart? = nil
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and BODY_PARTS[p.Name] then
			if finish.Material then
				p.Material = finish.Material
				-- a PBR SurfaceAppearance would hide the finish's material (Chrome, Lava Glow)
				local look = p:FindFirstChildOfClass("SurfaceAppearance")
				if look then
					look:Destroy()
				end
			end
			if finish.Reflectance then
				p.Reflectance = finish.Reflectance
			end
			if not first and (p.Name == "DuckBody" or p.Name == "Body") then
				first = p
			end
		end
	end
	local body = first
	if finish.Sparkle and body then
		-- twinkling stars across the body (Galaxy)
		local stars = Instance.new("ParticleEmitter")
		stars.Name = "GalaxyStars"
		stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		stars.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 140, 255))
		stars.LightEmission = 1
		stars.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		stars.Lifetime = NumberRange.new(0.6, 1.1)
		stars.Rate = 14
		stars.Speed = NumberRange.new(0)
		stars.LockedToPart = true
		stars.Shape = Enum.ParticleEmitterShape.Box
		stars.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		stars.Parent = body
	end
end

-- Puts a copy's face back to neutral (a replay clone of a live duck mid-blink or mid-squash):
-- every mesh at its built scale and offset, Face parts at their built visibility.
function DuckModel.neutralFace(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("SpecialMesh") then
			d.Offset = Vector3.zero
			d.Scale = if d.MeshType == Enum.MeshType.FileMesh then Vector3.one * Config.Meshes.Scale else Vector3.one
		elseif d:IsA("BasePart") and typeof(d:GetAttribute("RestSize")) == "Vector3" then
			-- v3 MeshPart body caught mid-squash
			d.Size = d:GetAttribute("RestSize") :: Vector3
			local rel = d:GetAttribute("RestRel")
			local root = model:FindFirstChild("Root")
			if typeof(rel) == "CFrame" and root and root:IsA("BasePart") then
				-- Position (not CFrame) moves only this part on a WeldConstraint
				d.Position = root.CFrame:PointToWorldSpace(rel.Position)
			end
		elseif d:IsA("BasePart") and d:GetAttribute("Face") == true then
			d.Transparency = if d:GetAttribute("FaceHidden") == true then 1 else 0
		elseif d:IsA("BasePart") and d:GetAttribute("Eye") == true then
			d.Transparency = 0
		end
	end
end

-- Removes every visual piece (everything but the collision sphere and its physics), so a duck can
-- be rebuilt with new cosmetics mid-match without touching its physics.
function DuckModel.clear(model: Model, root: BasePart)
	for _, child in model:GetChildren() do
		if child ~= root and child:IsA("BasePart") then
			child:Destroy()
		end
	end
end

-- Adds the visual duck to `model`, welded to `root`. Returns the body part (for colour changes).
function DuckModel.build(model: Model, root: BasePart, bodyColor: Color3, hatKind: string, finish: Finish?): BasePart
	local body = DuckModel.buildPlain(model, root, bodyColor, hatKind)
	applyFinish(model, finish)
	return body
end

function DuckModel.buildPlain(model: Model, root: BasePart, bodyColor: Color3, hatKind: string): BasePart
	if duck3Ready() then
		return meshDuck3(model, root, bodyColor, hatKind)
	end
	if MeshKit.has(table.unpack(DUCK_MESHES)) then
		return meshDuck(model, root, bodyColor, hatKind)
	end
	local wing = darker(bodyColor, 0.88)
	local body = blob(model, root, "Body", Vector3.new(2.9, 2.0, 3.6), CFrame.new(0, -0.05, 0.15), bodyColor)
	blob(model, root, "Chest", Vector3.new(2.3, 1.9, 1.8), CFrame.new(0, 0.15, -0.95), bodyColor)
	blob(
		model,
		root,
		"Tail",
		Vector3.new(1.5, 1.1, 1.5),
		CFrame.new(0, 0.55, 1.65) * CFrame.Angles(math.rad(35), 0, 0),
		bodyColor
	)
	blob(model, root, "Head", Vector3.new(2.0, 2.0, 2.0), CFrame.new(0, 1.55, -0.9), bodyColor)
	blob(
		model,
		root,
		"WingL",
		Vector3.new(0.55, 1.1, 2.0),
		CFrame.new(-1.32, 0.25, 0.3) * CFrame.Angles(math.rad(-12), 0, math.rad(-8)),
		wing
	)
	blob(
		model,
		root,
		"WingR",
		Vector3.new(0.55, 1.1, 2.0),
		CFrame.new(1.32, 0.25, 0.3) * CFrame.Angles(math.rad(-12), 0, math.rad(8)),
		wing
	)
	blob(model, root, "Beak", Vector3.new(1.15, 0.42, 1.1), CFrame.new(0, 1.3, -1.95), Config.Colors.Beak)
	blob(model, root, "BeakLow", Vector3.new(0.95, 0.3, 0.85), CFrame.new(0, 1.1, -1.85), darker(Config.Colors.Beak, 0.85))
	for _, x in { -0.52, 0.52 } do
		blob(model, root, "Eye", Vector3.new(0.5, 0.58, 0.32), CFrame.new(x, 1.85, -1.72), Color3.new(1, 1, 1)):SetAttribute("Eye", true)
		local pupil = blob(model, root, "Pupil", Vector3.new(0.28, 0.34, 0.18), CFrame.new(x * 1.05, 1.87, -1.86), Color3.fromRGB(20, 20, 26))
		pupil:SetAttribute("Eye", true)
		pupil:SetAttribute("Pupil", true)
	end
	addFace(model, root, 0.52, 1.85, -1.88, -1.88 + 0.16, Vector3.new(0, 1.2, -2.45))
	hat(model, root, hatKind)
	return body
end

return DuckModel
