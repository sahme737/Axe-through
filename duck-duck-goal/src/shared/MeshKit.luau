--!strict
-- Smooth meshes made by tools/meshgen (sizes and centres in MeshData). Each piece shows only once
-- its asset id is filled in Config.Meshes, after the one-time Studio import; until then the
-- callers keep their part-built fallback. Pieces are drawn with a FileMesh SpecialMesh, which can be
-- set from a script at runtime (MeshPart.MeshId can't).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MeshData = require(Shared:WaitForChild("MeshData"))

local MeshKit = {}

local function id(name: string): string
	-- accept "123", "rbxassetid://123" or a full URL; keep only the number
	local v = Config.Meshes.Ids[name]
	return if v then (string.match(v, "%d+") or "") else ""
end

-- True when every named piece has an asset id.
function MeshKit.has(...: string): boolean
	for _, name in { ... } do
		if id(name) == "" or not MeshData[name] then
			return false
		end
	end
	return true
end

-- A visual-only part showing mesh `name`, placed at origin * Center (the mesh's bounds centre).
function MeshKit.piece(name: string, origin: CFrame, color: Color3, material: Enum.Material?): Part
	local data = MeshData[name]
	assert(data, "MeshKit: no MeshData for " .. name)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = data.Size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Reflectance = Config.Meshes.Reflectance
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://" .. id(name)
	mesh.Scale = Vector3.one * Config.Meshes.Scale
	mesh.Parent = p
	-- the Studio importer turned the mesh data 180 degrees about Y (forward = Front); undo that here
	p.CFrame = origin * CFrame.new(data.Center) * CFrame.Angles(0, math.rad(Config.Meshes.Yaw), 0)
	return p
end

-- Same, welded to `root` and parented to `model`.
function MeshKit.welded(model: Model, root: BasePart, name: string, color: Color3, material: Enum.Material?): Part
	local p = MeshKit.piece(name, root.CFrame, color, material)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end

return MeshKit
