--!nocheck
-- lune run tools/harness/dump_rounds.luau [out.json] [Map ...]
-- The rings, hoses, shades and vases that Shared/Round finds in the maps: which are baked in casts, and which stay parts in the game and
-- want a mesh of their own (tools/blender/soft/round.py makes them from out.json).
local process, fs, serde = require("@lune/process"), require("@lune/fs"), require("@lune/serde")
local maps = { table.unpack(process.args, 2) }
if #maps == 0 then
	maps = { "House", "ToyStore", "Bathroom", "Museum" }
end
local list = {}
for _, map in maps do
	local h = require("../harness").new({ side = "server", quiet = true })
	h.require("Server/House/Garden").pretend = true
	local Soft, Sculpt, Round = h.require("Shared/Soft"), h.require("Shared/Sculpt"), h.require("Shared/Round")
	require("../harness/soft")(h, nil, "furniture")
	h.require("Shared/Layout").use(map)
	local cast, n = {}, 0
	local function note(part, group, set)
		local at = part.CFrame.Position
		local path = {}
		for _, p in group.path do
			table.insert(path, { p.X, p.Y, p.Z })
		end
		local wish = Round.describe(group)
		if wish then
			for i, v in wish.sig do
				wish.sig[i] = math.floor(v * 1e4 + 0.5) / 1e4
			end
		end
		table.insert(list, {
			map = map,
			wish = if wish then { kind = wish.kind, sig = wish.sig } else nil,
			set = set,
			where = part:GetFullName(),
			at = { at.X, at.Y, at.Z },
			q = part.CanQuery,
			m = part.Material.Name,
			group = { kind = group.kind, n = #group.parts, loop = group.loop, radius = group.radius, shape = group.shape, path = path },
		})
	end
	Sculpt.trace = function(entry, parts)
		local items, from = {}, {}
		for _, p in parts do
			local shape = Soft.shapeOf(p)
			if shape == "Cyl" or shape == "Ball" then
				table.insert(items, { cf = p.CFrame, size = p.Size, color = p.Color, material = p.Material, ball = shape == "Ball" })
				table.insert(from, p)
			end
		end
		for _, g in Round.find(items) do
			cast[`{entry.set}/{entry.piece}`] = (cast[`{entry.set}/{entry.piece}`] or 0) + 1
			note(from[g.parts[1]], g, `{entry.set}/{entry.piece}`)
		end
	end
	Soft.trace = function(part, group)
		n += 1
		note(part, group)
	end
	h.require("Server/Services/HouseBuilder").build()
	Sculpt.trace, Soft.trace = nil, nil
	local names = {}
	for name, count in cast do
		table.insert(names, `{name}:{count}`)
	end
	table.sort(names)
	print(map, "parts:", n, "casts:", table.concat(names, " "))
end
if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", list))
end
