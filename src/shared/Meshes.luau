--!strict
-- Loads the milestone 3 mesh set and hands out coloured MeshPart pieces.
--
-- The server turns each Config.Meshes id into a template MeshPart with
-- AssetService:CreateMeshPartAsync and parks it in ReplicatedStorage.MeshTemplates;
-- clients clone from there. Any piece without an id (or that fails to load)
-- returns nil, and Models falls back to the old part-built look.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)
local MeshData = require(script.Parent.MeshData)
local MonsterMeshData = require(script.Parent.MonsterMeshData)

-- plant monster pieces live in their own generated table and id block (gen_monsters.py)
local function dataFor(name: string): MeshData.Piece?
	return MeshData[name] or MonsterMeshData[name]
end

local Meshes = {}

local FOLDER = "MeshTemplates"
local templates: { [string]: MeshPart } = {}
local ready = false

local function adopt(folder: Instance)
	for _, child in folder:GetChildren() do
		if child:IsA("MeshPart") then
			templates[child.Name] = child
		end
	end
end

-- Server: create every template (in parallel), then mark the folder ready.
function Meshes.loadServer()
	local AssetService = game:GetService("AssetService")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	local pending = 0
	local ids: { [string]: string } = {}
	for name, id in Config.Meshes do
		ids[name] = id
	end
	for name, id in Config.MonsterMeshes do
		ids[name] = id
	end
	for name, id in ids do
		if id ~= "" and dataFor(name) then
			pending += 1
			task.spawn(function()
				local ok, result = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(id), {
						CollisionFidelity = Enum.CollisionFidelity.Box,
						RenderFidelity = Enum.RenderFidelity.Automatic,
					})
				end)
				if ok and result then
					local part = result :: MeshPart
					part.Name = name
					part.Anchored = true
					part.CanCollide = false
					part.CanTouch = false
					part.CanQuery = false
					part.Material = Enum.Material.SmoothPlastic
					part.Parent = folder
					templates[name] = part
				else
					warn(string.format("[Meshes] %s failed to load (%s); using the part fallback", name, tostring(result)))
				end
				pending -= 1
			end)
		end
	end
	local started = os.clock()
	while pending > 0 and os.clock() - started < 8 do -- players wait for the map meanwhile
		task.wait(0.1)
	end
	folder:SetAttribute("Ready", true)
	folder.Parent = ReplicatedStorage
	ready = true
end

-- Client: wait (bounded) for the server's templates.
function Meshes.waitClient(timeout: number)
	local folder = ReplicatedStorage:WaitForChild(FOLDER, timeout)
	if folder then
		local started = os.clock()
		while folder:GetAttribute("Ready") ~= true and os.clock() - started < timeout do
			task.wait(0.1)
		end
		adopt(folder)
	end
	ready = true
end

local function ensure()
	if ready then
		return
	end
	-- a caller that runs before load/wait (e.g. in a test) just gets fallbacks
	local folder = ReplicatedStorage:FindFirstChild(FOLDER)
	if folder and folder:GetAttribute("Ready") == true then
		adopt(folder)
		ready = true
	end
end

function Meshes.has(names: { string }): boolean
	ensure()
	for _, name in names do
		if templates[name] == nil then
			return false
		end
	end
	return true
end

-- Places piece `name` so the model origin (ground centre) sits at `origin`.
function Meshes.piece(name: string, origin: CFrame, scale: number, color: Color3, parent: Instance, material: Enum.Material?): MeshPart?
	ensure()
	local template = templates[name]
	local data = dataFor(name)
	if not template or not data then
		return nil
	end
	local part = template:Clone()
	part.Size = data.Size * scale
	part.CFrame = origin * CFrame.new(data.Center * scale)
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

return Meshes
