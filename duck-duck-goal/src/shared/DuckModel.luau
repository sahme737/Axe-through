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
	end
end

local DUCK_MESHES = { "DuckBody", "DuckWings", "DuckBeak", "DuckEyeWhites", "DuckPupils", "DuckEyeShine" }
local HAT_MESHES: { [string]: { string } } = {
	Mohawk = { "HatMohawk" },
	Goggles = { "HatGogglesStrap", "HatGogglesLenses" },
	PirateHat = { "HatPirate", "HatPirateSkull" },
}

-- The smooth mesh duck (used once its meshes are imported).
local function meshDuck(model: Model, root: BasePart, bodyColor: Color3, hatKind: string): Part
	local body = MeshKit.welded(model, root, "DuckBody", bodyColor)
	MeshKit.welded(model, root, "DuckWings", darker(bodyColor, 0.88))
	MeshKit.welded(model, root, "DuckBeak", Config.Colors.Beak)
	MeshKit.welded(model, root, "DuckEyeWhites", Color3.new(1, 1, 1))
	MeshKit.welded(model, root, "DuckPupils", Color3.fromRGB(20, 20, 26))
	MeshKit.welded(model, root, "DuckEyeShine", Color3.new(1, 1, 1), Enum.Material.Neon)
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

-- Adds the visual duck to `model`, welded to `root`. Returns the body part (for colour changes).
function DuckModel.build(model: Model, root: BasePart, bodyColor: Color3, hatKind: string): Part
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
		blob(model, root, "Eye", Vector3.new(0.5, 0.58, 0.32), CFrame.new(x, 1.85, -1.72), Color3.new(1, 1, 1))
		blob(model, root, "Pupil", Vector3.new(0.28, 0.34, 0.18), CFrame.new(x * 1.05, 1.87, -1.86), Color3.fromRGB(20, 20, 26))
	end
	hat(model, root, hatKind)
	return body
end

return DuckModel
