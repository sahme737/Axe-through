--!nocheck
-- lune run tools/blender/models/dump.luau <out.json> <job> [<job> ...]
-- Builds the real models headlessly and writes their parts for render.py. Jobs:
--   plane:<id>:<team>:<paint>:<decal>:<propeller>:<mastery>:<toys>   sprue:<id>:<built>:<team>   split:<id>:<team>
--   toy:<kind>:<team>:<stage>[:low]   burst:<kind>:<team>:<spread>   scene:toys (scene.luau)
--   hero:<name in House/Heroes>   hero:garden:<group>   cat:<head yaw>:<paw degrees>   wagon:[open]  train                                             pickup:<kind>[:bonus]
local H = require("../../harness")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local h = H.new({ side = "client" })
local CFrame = h.env.CFrame

-- Roblox moves a part when its joint changes; the harness does not, so follow the joints here
local function settle(model)
	local moved = {}
	local function follow(from)
		for _, j in from:GetChildren() do
			if j:IsA("JointInstance") and not moved[j.Part1:GetDebugId()] then
				moved[j.Part1:GetDebugId()] = true
				j.Part1.CFrame = from.CFrame * j.C0 * j.C1:Inverse()
				follow(j.Part1)
			end
		end
	end
	follow(model.PrimaryPart)
end

local function dump(model)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.99 then
			local shape = "Block"
			local mesh = d:FindFirstChildOfClass("SpecialMesh")
			if d.ClassName == "WedgePart" then
				shape = "Wedge"
			elseif mesh then
				shape = mesh.MeshType.Name == "Sphere" and "Ball" or mesh.MeshType.Name
			elseif d.Shape.Name == "Cylinder" then
				shape = "Cyl"
			elseif d.Shape.Name == "Ball" then
				shape = "Ball"
			end
			table.insert(parts, {
				name = d.Name, shape = shape, size = { d.Size.X, d.Size.Y, d.Size.Z }, cf = { d.CFrame:GetComponents() },
				color = { d.Color.R, d.Color.G, d.Color.B }, material = d.Material.Name, reflect = d.Reflectance, clear = d.Transparency,
				piece = d:GetAttribute("Piece"), slot = d:GetAttribute("Slot"),
			})
		end
	end
	return parts
end

local function look(team, paint, decal, propeller, mastery, toys)
	return { team = tonumber(team) or 0, paint = paint or "", decal = decal or "", propeller = propeller or "", trail = "", burst = "", mastery = tonumber(mastery), toys = tonumber(toys) }
end

local out = {}
for i = 2, #process.args do
	local job = process.args[i]
	local a = string.split(job, ":")
	local parts = {}
	if a[1] == "plane" then
		parts = dump(h.require("Shared/PlaneModel").build(a[2], look(a[3], a[4], a[5], a[6], a[7], a[8])))
	elseif a[1] == "sprue" then
		parts = dump(h.require("Shared/PlaneModel").sprue(a[2], tonumber(a[3]) or 0, look(a[4])))
	elseif a[1] == "split" then
		for _, m in h.require("Shared/PlaneModel").split(a[2], look(a[3])) do
			for _, p in dump(m) do
				table.insert(parts, p)
			end
		end
	elseif a[1] == "wagon" then
		local M = h.require("Shared/TrainModel")
		local train = M.build()
		M.setDome(train, a[2] ~= "open")
		parts = dump(train.prize)
	elseif a[1] == "train" then
		for _, car in h.require("Shared/TrainModel").show() do
			for _, p in dump(car) do
				p.cf[3] += car:GetAttribute("ShowZ")
				table.insert(parts, p)
			end
		end
	elseif a[1] == "toy" then
		local T = h.require("Shared/ToyModel")
		local m = T.build(a[2], { team = tonumber(a[3]), detail = a[5] ~= "low" })
		T.stage(m, tonumber(a[4]) or 0)
		settle(m)
		parts = dump(m)
	elseif a[1] == "burst" then
		local T = h.require("Shared/ToyModel")
		local info = T.Kinds[a[2]]
		for _, m in T.split(a[2], { team = tonumber(a[3]) }) do
			local c = m.PrimaryPart.CFrame
			local out = (c.Position - info.center) * (tonumber(a[4]) or 0.7)
			local spin = out.Magnitude / info.radius
			m.PrimaryPart.CFrame = CFrame.new(c.Position + out) * CFrame.Angles(spin * 0.5, spin * 0.8, spin * 0.4)
			settle(m)
			for _, p in dump(m) do
				table.insert(parts, p)
			end
		end
	elseif a[1] == "cat" then -- cat:<head yaw>:<paw degrees>
		local m = h.require("Shared/CatModel").build()
		local function turn(name, r)
			local g = m:FindFirstChild(name)
			local p = g.WorldPivot
			for _, d in g:GetDescendants() do
				if d:IsA("BasePart") then
					d.CFrame = p * r * p:Inverse() * d.CFrame
				end
			end
		end
		turn("Head", CFrame.Angles(0, math.rad(tonumber(a[2]) or 0), 0))
		turn("Paw", CFrame.Angles(math.rad(tonumber(a[3]) or 0), 0, 0))
		parts = dump(m)
	elseif a[1] == "hero" then -- hero:kettle | planeKit | paintJar | garden:<group name>
		local f = h.env.Instance.new("Folder")
		local k = h.require("Server/House/Kit").new(f, "None")
		if a[2] == "garden" then
			h.require("Server/House/Garden").build(k)
			f = f.Garden:FindFirstChild(a[3])
		else
			h.require("Server/House/Heroes")[a[2]](k, CFrame.identity, 1)
		end
		parts = dump(f)
	elseif a[1] == "scene" then
		parts = require("./scene")(h, settle, dump, a[2])
	elseif a[1] == "pickup" then
		parts = dump(h.require("Shared/PickupModel").build(a[2], { bonus = a[3] == "bonus" }))
	end
	table.insert(out, { job = job, parts = parts })
	print(job, #parts)
end
fs.writeFile(process.args[1], serde.encode("json", out))
