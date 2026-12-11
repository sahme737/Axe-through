--!strict
-- Smooth meshes made by tools/meshgen (sizes and centres in MeshData). Each piece shows only once
-- its asset id is filled in Config.Meshes, after the one-time Studio import; until then the
-- callers keep their part-built fallback. Pieces are drawn with a FileMesh SpecialMesh, which can be
-- set from a script at runtime (MeshPart.MeshId can't). Pieces that MeshKit.preload has made into
-- real MeshParts (AssetService:CreateMeshPartAsync) are cloned instead, so they can wear PBR maps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MeshData = require(Shared:WaitForChild("MeshData"))

local AssetService = game:GetService("AssetService")

local MeshKit = {}

-- Real MeshParts (made at runtime with AssetService:CreateMeshPartAsync, which can also carry a
-- PBR SurfaceAppearance from Shared.Looks, named by Config.Meshes.Pbr) are cached here once MeshKit.preload has made them;
-- piece() clones a template without yielding, else falls back to the SpecialMesh part.
local templates: { [string]: MeshPart } = {}
local looks: { [string]: SurfaceAppearance } = {}
local tried: { [string]: boolean } = {}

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

-- Makes the MeshPart template for each named piece that has an id (it wears the SurfaceAppearance
-- from Shared.Looks that Config.Meshes.Pbr names, if any). Yields; pieces load in parallel. Safe to
-- call more than once.
function MeshKit.preload(names: { string }, timeout: number?)
	local pending = 0
	for _, name in names do
		if tried[name] or id(name) == "" or not MeshData[name] then
			continue
		end
		tried[name] = true
		pending += 1
		task.spawn(function()
			-- everything in one pcall so `pending` always drops, even if a step throws
			local ok, err = pcall(function()
				local okMesh, mp = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id(name)), {
						CollisionFidelity = Enum.CollisionFidelity.Box,
						RenderFidelity = Enum.RenderFidelity.Automatic,
					})
				end)
				if not okMesh or not mp then
					warn("MeshKit: CreateMeshPartAsync failed for " .. name .. ": " .. tostring(mp))
					return
				end
				local lookName = Config.Meshes.Pbr[name]
				local folder = Shared:FindFirstChild("Looks")
				local look = if lookName and folder then folder:FindFirstChild(lookName) else nil
				if look and look:IsA("SurfaceAppearance") then
					looks[name] = look
				elseif lookName then
					warn("MeshKit: no look " .. lookName .. " in Shared.Looks for " .. name)
				end
				templates[name] = mp
			end)
			if not ok then
				warn("MeshKit: preload failed for " .. name .. ": " .. tostring(err))
			end
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < (timeout or 10) do
		task.wait()
	end
end

-- True when every named piece has a ready MeshPart template (MeshKit.preload finished it).
function MeshKit.ready(...: string): boolean
	for _, name in { ... } do
		if not templates[name] then
			return false
		end
	end
	return true
end

-- True when every named look exists in Shared.Looks with its colour map id filled in (the ids are
-- pasted into src/shared/Looks/*.model.json after the upload; an empty one means "not uploaded yet").
function MeshKit.hasLooks(...: string): boolean
	local folder = Shared:FindFirstChild("Looks")
	if not folder then
		return false
	end
	for _, name in { ... } do
		local look = folder:FindFirstChild(name)
		if not look or not look:IsA("SurfaceAppearance") then
			return false
		end
		local ok, map = pcall(function(): string
			return look.ColorMap
		end)
		if ok and map == "" then
			return false
		end
	end
	return true
end

-- Puts the named look from Shared.Looks on a MeshPart in place of the one it wears. False (and the
-- part keeps what it had) when there is no such look.
function MeshKit.wear(part: BasePart, lookName: string): boolean
	local folder = Shared:FindFirstChild("Looks")
	local look = if folder then folder:FindFirstChild(lookName) else nil
	if not look or not look:IsA("SurfaceAppearance") then
		return false
	end
	local old = part:FindFirstChildOfClass("SurfaceAppearance")
	if old then
		old:Destroy()
	end
	look:Clone().Parent = part
	return true
end

-- True when the goal whirlpool (Config.Goal.Whirlpool) is switched on and all of its assets are
-- uploaded: its four meshes, its looks, and the funnel meshes it lines. The server (ArenaBuilder)
-- and the client (GoalWater) both decide by this, so they agree on which goal FX get built.
function MeshKit.whirlpool(): boolean
	local W = Config.Goal.Whirlpool
	return W.Enabled
		and MeshKit.has("GoalShell", "GoalRim", "GoalInner", "GoalBack")
		and MeshKit.has(table.unpack(W.Meshes))
		and MeshKit.hasLooks(table.unpack(W.Looks))
end

-- A visual-only part showing mesh `name`, placed at origin * Center (the mesh's bounds centre).
function MeshKit.piece(name: string, origin: CFrame, color: Color3, material: Enum.Material?): BasePart
	local data = MeshData[name]
	assert(data, "MeshKit: no MeshData for " .. name)
	local template = templates[name]
	if template then
		local mp = template:Clone()
		mp.Name = name
		mp.Size = mp.MeshSize * Config.Meshes.Scale -- same size the SpecialMesh path draws
		mp.Color = color
		mp.Material = material or Enum.Material.SmoothPlastic
		mp.Reflectance = Config.Meshes.Reflectance
		mp.Anchored = false
		mp.CanCollide = false
		mp.CanQuery = false
		mp.CanTouch = false
		mp.Massless = true
		mp.CastShadow = true
		local look = looks[name]
		if look and not material then
			look:Clone().Parent = mp
		end
		mp.CFrame = origin * CFrame.new(data.Center) * CFrame.Angles(0, math.rad(Config.Meshes.Yaw), 0)
		return mp
	end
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
function MeshKit.welded(model: Model, root: BasePart, name: string, color: Color3, material: Enum.Material?): BasePart
	local p = MeshKit.piece(name, root.CFrame, color, material)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end

return MeshKit
