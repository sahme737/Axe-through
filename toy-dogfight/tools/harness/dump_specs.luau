--!nocheck
-- lune run tools/harness/dump_specs.luau out.json
-- Everything that has a sculpted mesh made from its parts (MeshKit options.sculpt), as lists of parts for tools/blender/smooth/auto.py:
-- { set: { piece: { hub: [x, y, z] | nil, tint: slot | nil, specs: [...] } } }. Glass, light and what comes and goes is left out.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local h = require("../harness").new({ side = "server", quiet = true })
h.require("Shared/Net")
h.side = "client"
h.addPlayer("P1", 101)
local MeshKit = h.require("Shared/MeshKit")
local out = {}
local function rgb(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local real = MeshKit.build
MeshKit.build = function(name, specs, finishes, options)
	local sculpt = options and options.sculpt
	if sculpt then
		local set = out[sculpt.set] or {}
		out[sculpt.set] = set
		for _, spec in specs do
			local slot = (options.recolor or {})[spec.piece .. "." .. spec.slot] or spec.slot
			local f = finishes[slot] or MeshKit.Finishes[slot] or { color = h.env.Color3.fromRGB(200, 200, 200) }
			local cluster = MeshKit.cluster(spec, f)
			if cluster then
				local id = sculpt.piece .. (if cluster == "body" then "" else cluster)
				local one = set[id]
				if not one or one.of ~= specs then
					one = { of = specs, tint = sculpt.tint, specs = {} }
					set[id] = one
				end
				table.insert(one.specs, {
					s = spec.shape,
					z = { spec.size.X, spec.size.Y, spec.size.Z },
					c = { spec.cf:GetComponents() },
					slot = slot,
					k = rgb(f.color),
					m = if f.material then f.material.Name else "SmoothPlastic",
					r = f.reflect or 0,
					fine = spec.detail == true or nil,
				})
			end
		end
	end
	return real(name, specs, finishes, options)
end
local Missile, Pickup, Toy, Op =
	h.require("Shared/MissileModel"), h.require("Shared/PickupModel"), h.require("Shared/ToyModel"), h.require("Client/OpModels")
for _, id in { "rocket", "duck", "swarm", "bee", "lolly", "party", "pickle" } do
	Missile.build(id)
end
for _, kind in Pickup.Kinds do
	Pickup.build(kind)
end
for _, kind in { "tank", "gun", "boat", "bomber", "alarm", "pilot", "blimp" } do
	Toy.build(kind, { team = 1 })
end
for _, kind in { "galleon", "rexy", "motherduck", "gateArmour", "coreArmour", "key", "egg", "chute" } do
	Op.build(kind, true)
end
h.require("Shared/TrainModel").build()
-- The set "mission": things of the maps, as their builders draw them (Kit.sculpt)
do
	local Sculpt = h.require("Shared/Sculpt")
	local shapes = { Cylinder = "Cyl", Block = "Block", Ball = "Ball" }
	Sculpt.over = function(parent, set, piece, cf, opts)
		local o = opts or {}
		if set ~= "mission" or (out.mission and out.mission[piece]) then
			return nil
		end
		out.mission = out.mission or {}
		local specs = {}
		local function take(d)
			local k = d.Color
			local mesh = d:FindFirstChildWhichIsA("SpecialMesh")
			table.insert(specs, {
				s = if mesh then "Ball" elseif d.ClassName == "WedgePart" then "Wedge" else shapes[d.Shape.Name],
				z = { d.Size.X, d.Size.Y, d.Size.Z },
				c = { cf:ToObjectSpace(d.CFrame):GetComponents() },
				slot = `{d.Material.Name}{math.round(k.R * 255)}x{math.round(k.G * 255)}x{math.round(k.B * 255)}`,
				k = rgb(k),
				m = d.Material.Name,
				r = d.Reflectance,
			})
		end
		for i, d in parent:GetChildren() do
			local other = false
			for _, c in d:GetChildren() do
				other = other or not c:IsA("DataModelMesh")
			end
			if
				d:IsA("BasePart")
				and not other
				and d.Transparency < 0.02
				and d.Material.Name ~= "Neon"
				and not (o.keep and table.find(o.keep, d.Name))
			then
				take(d)
			end
		end
		if parent:IsA("BasePart") then
			take(parent)
		end
		out.mission[piece] = { specs = specs }
		return nil
	end
	h.side = "server"
	for _, map in { "ToyStore", "Museum" } do
		h.require("Shared/Layout").use(map)
		h.require("Server/Services/HouseBuilder").build()
	end
end
for _, set in out do
	for _, one in set do
		one.of = nil
	end
end
fs.writeFile(process.args[1], serde.encode("json", out))
for set, pieces in out do
	for id, one in pieces do
		print(set, id, #one.specs)
	end
end
