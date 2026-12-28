--!nocheck
-- lune run tools/blender/models/dump.luau <out.json> <job> [<job> ...]
-- Builds the real models headlessly and writes their parts for render.py. Jobs:
--   plane:<id>:<team>:<paint>:<decal>:<propeller>:<mastery>   sprue:<id>:<built>:<team>   split:<id>:<team>
--   wagon:[open]  train                                             pickup:<kind>[:bonus]
local H = require("../../harness")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local h = H.new({ side = "client" })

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

local function look(team, paint, decal, propeller, mastery)
	return { team = tonumber(team) or 0, paint = paint or "", decal = decal or "", propeller = propeller or "", trail = "", burst = "", mastery = tonumber(mastery) }
end

local out = {}
for i = 2, #process.args do
	local job = process.args[i]
	local a = string.split(job, ":")
	local parts = {}
	if a[1] == "plane" then
		parts = dump(h.require("Shared/PlaneModel").build(a[2], look(a[3], a[4], a[5], a[6], a[7])))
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
	elseif a[1] == "pickup" then
		parts = dump(h.require("Shared/PickupModel").build(a[2], { bonus = a[3] == "bonus" }))
	end
	table.insert(out, { job = job, parts = parts })
	print(job, #parts)
end
fs.writeFile(process.args[1], serde.encode("json", out))
