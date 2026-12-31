--!nocheck
-- lune run tools/harness/dump_places.luau out.json : where stickers and patterns lie on each plane, for tools/blender/smooth/surface.py
local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local h = require("../harness").new({ side = "server", quiet = true })
local Plane = h.require("Shared/PlaneModel")
local function plain(x)
	local kind = typeof(x)
	if kind == "CFrame" or (type(x) == "table" and x.GetComponents) then
		return { x:GetComponents() }
	elseif type(x) == "userdata" or kind == "Vector3" or (type(x) == "vector") then
		return { x.X, x.Y, x.Z }
	elseif type(x) == "table" then
		if x.X and x.Y and x.Z then
			return { x.X, x.Y, x.Z }
		end
		local out = {}
		for k, v in x do
			out[k] = plain(v)
		end
		return out
	end
	return x
end
local out = {}
for _, id in Plane.Ids do
	out[id] = plain(Plane.places(id))
end
fs.writeFile(process.args[1], serde.encode("json", out))
