--!nocheck
-- lune run tools/harness/dump_cast.luau <out folder> <Map> ...
-- What tools/blender/furniture/cast.py bakes: the parts of every entry of Config/Casts, as the builders draw them, and the big things
-- round about that hide or shade them. One file for each set: { piece = { parts, ghosts } }.
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local out = process.args[1]
fs.writeDir(out)
local function round(n, k)
	return math.floor(n * k + 0.5) / k
end
local function shape(d)
	local mesh = d:FindFirstChildWhichIsA("SpecialMesh")
	if mesh and mesh.MeshType.Name == "Sphere" then
		return "Egg"
	end
	return if d.ClassName == "Part"
		then d.Shape.Name
		elseif d.ClassName == "WedgePart" then "Wedge"
		elseif d.ClassName == "CornerWedgePart" then "CornerWedge"
		else d:GetAttribute("Key") or "Mesh"
end
local function write(d)
	local cf = { d.CFrame:GetComponents() }
	for i = 1, 12 do
		cf[i] = round(cf[i], 1e5)
	end
	return {
		s = shape(d),
		z = { round(d.Size.X, 1000), round(d.Size.Y, 1000), round(d.Size.Z, 1000) },
		c = cf,
		k = { round(d.Color.R * 255, 1), round(d.Color.G * 255, 1), round(d.Color.B * 255, 1) },
		m = d.Material.Name,
		r = round(d.Reflectance, 100),
		g = d.Parent:GetFullName(),
	}
end
for m = 2, #process.args do
	local map = process.args[m]
	local h = require("../harness").new({ side = "server", quiet = true })
	h.require("Server/House/Garden").pretend = true
	local Sculpt, Round = h.require("Shared/Sculpt"), h.require("Shared/Round")
	local V = h.env.Vector3.new
	require("../harness/soft")(h, function()
		return false
	end, Sculpt.Sets)
	h.require("Shared/Layout").use(map)
	local sets = {}
	Sculpt.trace = function(entry, parts)
		if #parts == 0 then
			return
		end
		local root = parts[1]
		while root.Parent do
			root = root.Parent
		end
		local lo, hi = nil, nil
		local key = `{entry.set}/{entry.piece}`
		for _, p in parts do
			p:SetAttribute("Cast", key) -- nobody else takes it now
			local at, half = p.CFrame.Position, p.Size / 2
			lo, hi = if lo then lo:Min(at - half) else at - half, if hi then hi:Max(at + half) else at + half
		end
		local ghosts = {}
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Cast") ~= key and d.Transparency < 0.02 and d.Name ~= "Solid" then
				local at, half = d.CFrame.Position, d.Size.Magnitude / 2
				if
					d.Size.Magnitude > 5
					and at.X + half > lo.X - 6
					and at.Y + half > lo.Y - 6
					and at.Z + half > lo.Z - 6
					and at.X - half < hi.X + 6
					and at.Y - half < hi.Y + 6
					and at.Z - half < hi.Z + 6
				then
					table.insert(ghosts, write(d))
				end
			end
		end
		-- rings, hoses, shades, rims (Shared/Round): written as what they are meant to be, not as their pieces
		local list, items, curves, gone = {}, {}, {}, {}
		for i, p in parts do
			local s = shape(p)
			items[i] = { cf = p.CFrame, size = p.Size, color = p.Color, material = p.Material, ball = s == "Ball", box = s ~= "Ball" and s ~= "Cylinder" }
			if s ~= "Ball" and s ~= "Cylinder" and s ~= "Block" then
				items[i].cf, items[i].size = p.CFrame + V(0, 1e5 + i * 50, 0), V(1, 1, 1) -- eggs and wedges never join
			end
		end
		for i, p in parts do -- the cloud belts of a planet: slices of its ball (zones() in cast.py), no cones
			for _, b in if items[i].box or items[i].ball then {} else parts do
				if shape(b) == "Ball" and b.Size.X > 5 and b.Parent == p.Parent then
					local d, axis = p.CFrame.Position - b.CFrame.Position, p.CFrame.XVector
					local y = d:Dot(axis)
					if (d - axis * y).Magnitude < 0.05 and math.abs(y) < b.Size.X / 2 then
						items[i].cf, items[i].size = p.CFrame + V(0, 1e5 + i * 50, 0), V(1, 1, 1)
					end
				end
			end
		end
		for _, g in Round.find(items) do
			local one = write(parts[g.parts[1]])
			local path = {}
			for _, q in g.path do
				table.insert(path, { round(q.X, 1000), round(q.Y, 1000), round(q.Z, 1000) })
			end
			one.s, one.path, one.loop, one.rad, one.shape = g.kind, path, g.loop, round(g.radius, 1000), g.shape
			one.up = if g.up then { g.up.X, g.up.Y, g.up.Z } else nil
			table.insert(curves, one)
			for _, i in g.parts do
				gone[i] = true
			end
		end
		for i, p in parts do
			if not gone[i] then
				table.insert(list, write(p))
			end
		end
		sets[entry.set] = sets[entry.set] or {}
		sets[entry.set][entry.piece] = { parts = list, ghosts = ghosts, curves = curves }
		print(entry.set, entry.piece, #list, "curves", #curves, "ghosts", #ghosts)
	end
	h.require("Server/Services/HouseBuilder").build()
	for set, pieces in sets do
		fs.writeFile(`{out}/{set}.json`, serde.encode("json", pieces))
	end
end
