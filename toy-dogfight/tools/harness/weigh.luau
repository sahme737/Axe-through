--!nocheck
-- What a device has to draw in the views of a map (Map.Spectate), all of it and with client/Lighten at each level: parts, triangles, lights and kinds of thing.
--   lune run tools/harness/weigh.luau layers [map ...]      only the sheets of light that lie over each other
--   lune run tools/harness/weigh.luau [map ...]      needs build/furniture (tools/blender/furniture); not a test
-- Kinds stand for draw calls: Roblox draws the same mesh with the same material and picture in one go. Planes, people and the screen come on top, and nothing here knows what hides behind a wall:
-- compare the levels with each other, not with Studio's numbers.
local H = require("../harness")
local kit = require("./soft")
local serde = require("@lune/serde")
local fs = require("@lune/fs")
local process = require("@lune/process")

local tris = { Block = 12, Wedge = 8, CornerWedge = 6, Cylinder = 96, Ball = 480 }
for key, shape in serde.decode("json", fs.readFile("tools/blender/soft/soft.json")) do
	tris[key] = #shape.i / 3
end
for _, file in fs.readDir("build/furniture") do
	if string.find(file, "%.json$") then
		for key, shape in serde.decode("json", fs.readFile("build/furniture/" .. file)) do
			if type(shape) == "table" and shape.p then
				tris[key] = #shape.p / 9
			end
		end
	end
end

local function hidden(part)
	local ok, much = pcall(function()
		return part.LocalTransparencyModifier
	end)
	return if ok then much else 0
end
local function off(light)
	local ok, on = pcall(function()
		return light.Enabled
	end)
	return ok and on == false
end
local extra -- the workspace
local function weigh(root, view, level)
	local eye = view.cf
	local tan = math.tan(math.rad(view.fov / 2))
	local out = {
		parts = 0,
		tris = 0,
		shadowTris = 0,
		calls = 0,
		shadowCalls = 0,
		casters = 0,
		clear = 0,
		kinds = {},
		shadowKinds = {},
		by = {},
		lamps = 0,
		shadowLamps = 0,
	}
	local all = root:GetDescendants()
	local simple = extra:FindFirstChild("StandIns")
	for _, d in simple and simple:GetDescendants() or {} do
		table.insert(all, d)
	end
	for _, d in all do
		if d:IsA("Light") then
			if off(d) then
				continue
			end
			local at = eye:PointToObjectSpace(d.Parent.CFrame.Position)
			if at.Z < d.Range then
				out.lamps += 1
				out.shadowLamps += if d.Shadows then 1 else 0
			end
		elseif d:IsA("BasePart") and d.Transparency < 1 and hidden(d) < 1 then
			local at, r = eye:PointToObjectSpace(d.CFrame.Position), d.Size.Magnitude / 2
			local key = d:GetAttribute("Key")
				or (
					if d:IsA("Part")
						then d.Shape.Name
						elseif d:IsA("WedgePart") then "Wedge"
						elseif d:IsA("CornerWedgePart") then "CornerWedge"
						else "Block"
				)
			local n = tris[key] or 0
			local skin = d:FindFirstChildOfClass("SurfaceAppearance") ~= nil
			local kind = `{key}|{d.Material.Name}|{skin}|{d.Transparency > 0.02}`
			local depth = -at.Z
			if d.CastShadow and level ~= "Low" then
				out.casters += 1
				out.shadowTris += n
				out.shadowKinds[kind] = true
			end
			if
				depth > -r
				and math.abs(at.X) < math.max(depth, 0) * tan * 16 / 9 * 1 + r * 1.3
				and math.abs(at.Y) < math.max(depth, 0) * tan + r * 1.2
			then
				out.parts += 1
				out.tris += n
				out.kinds[kind] = true
				out.clear += if d.Transparency > 0.02 then 1 else 0
				local set = string.match(key, "^(%a+%d*_%a*)") or key
				out.by[set] = (out.by[set] or 0) + n
			end
		end
	end
	for _ in out.kinds do
		out.calls += 1
	end
	for _ in out.shadowKinds do
		out.shadowCalls += 1
	end
	return out
end

local ALL = { "House", "ToyStore", "Bathroom", "Museum" }
if process.args[1] == "layers" then -- sheets of light over each other: tools/harness/layers.luau
	for _, map in if #process.args > 1 then { select(2, table.unpack(process.args)) } else ALL do
		for level, w in require("./layers").map(H, map, 3) do
			print(string.format("%-9s %-6s %2d sheets over each other at most, from %s towards %s", map, level, w.most, tostring(w.from), if w.way then `{math.round(w.way[1])}, {w.way[2]}` else "-"))
		end
	end
	process.exit(0)
end
local maps = if #process.args > 0 then process.args else ALL
for _, map in maps do
	local h = H.new({ side = "server", quiet = true })
	kit(h, nil, "furniture")
	local Layout = h.require("Shared/Layout")
	Layout.use(map)
	local root = h.require("Server/Services/HouseBuilder").build()
	h.require("Shared/Net") -- the server makes the remotes
	h.side = "client"
	extra = h.workspace
	local Lighten = h.require("Client/Lighten")
	Lighten.leave(h.require("Client/OpProps").names())
	Lighten.set(root)
	local all = {}
	for _, level in { "all", "High", "Medium", "Low" } do
		for i, v in Layout.Spectate do
			if level ~= "all" then
				Lighten.look(v.cf.Position, level, true)
			end
			local w = weigh(root, v, level)
			all[i] = all[i] or w
			local top = {}
			for set, n in w.by do
				table.insert(top, { set, n })
			end
			table.sort(top, function(a, b)
				return a[2] > b[2]
			end)
			local words = {}
			for j = 1, math.min(if level == "all" or level == "Low" then 6 else 0, #top) do
				table.insert(words, `{top[j][1]} {top[j][2] // 1000}k`)
			end
			local a = all[i]
			print(
				string.format(
					"%-9s%d %-6s %4d parts %3dk tris %3d kinds%s | shadows %3dk %3d | %3d clear %2d lamps  %s",
					map,
					i,
					level,
					w.parts,
					w.tris // 1000,
					w.calls,
					if level == "all"
						then "           "
						else string.format(" (-%2d%% -%2d%%)", 100 - 100 * w.tris / a.tris, 100 - 100 * w.calls / a.calls),
					w.shadowTris // 1000,
					w.shadowCalls,
					w.clear,
					w.lamps,
					table.concat(words, ", ")
				)
			)
		end
	end
end
