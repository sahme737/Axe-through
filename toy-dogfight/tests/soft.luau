--!nocheck
-- The soft kit (Shared/Soft): the right class for every size, nothing lost in the swap, sharp where it has to be, plain without the
-- meshes; and the four maps with it: the same parts, the same solid boxes, how many triangles.
local H = require("../tools/harness")
local kit = require("../tools/harness/soft")
local serde = require("@lune/serde")
local fs = require("@lune/fs")

local json = serde.decode("json", fs.readFile("tools/blender/soft/soft.json"))
local tris = {}
for key, shape in json do
	tris[key] = #shape.i / 3
end

-- 1. Classes: every size gets corners that look round and even ------------------------------------------------------------
do
	local h = H.new({ side = "client" })
	local V = h.env.Vector3.new
	local Soft, Data = h.require("Shared/Soft"), h.require("Shared/Config/Models")
	local n = 0
	for key, info in Data.Meshes do
		if info.set == "soft" or info.set == "rounds" then
			n += 1
			assert(tris[key] and tris[key] > 0, "no shape in soft.json: " .. key)
			assert(info.piece == "drum" or info.piece == "ball" or tris[key] <= (if info.slot == "whirl" then 2400 elseif info.piece == "round" then 1800 else 200), `{key}: {tris[key]} triangles`)
			n -= if info.piece == "round" then 1 else 0
		end
	end
	assert(n >= 30 and n <= 40, "kit of " .. n)
	local SHARE = { S = 0.012, M = 0.045 }
	local rng, worst = h.env.Random.new(5), 0
	for _ = 1, 4000 do
		local s = V(1.2 * 50 ^ rng:NextNumber(), 1.2 * 20 ^ rng:NextNumber(), 1.2 * 20 ^ rng:NextNumber())
		local key = Soft.class("Block", s, Soft.Room)
		if key then
			local slot = Data.Meshes[key].slot
			local _, l = string.gsub(slot, "L", "")
			local thin = math.min(s.X, s.Y, s.Z)
			for i, side in { s.X, s.Y, s.Z } do
				local letter = string.sub(slot, i, i)
				local r = (SHARE[letter] or (if l == 1 then 0.4 elseif l == 2 then 0.28 else 0.2)) * side
				assert(r <= side / 2 and r < 8, `{key} on {s}: a corner of {r} studs`)
				if side == thin then
					worst = math.max(worst, r / thin)
					assert(r / thin > 0.008, `{key} on {s}: sharp`)
				end
			end
		end
	end
	assert(string.find(Soft.class("Block", V(4, 4, 4), Soft.Room), "LLL"), "a cube")
	assert(Soft.class("Block", V(80, 40, 2), Soft.Room) == nil, "a wall stays")
	assert(Soft.class("Block", V(0.3, 0.3, 0.3), Soft.Room) == nil, "a crumb stays")
	assert(Soft.class("Cyl", V(20, 1, 1), Soft.Room) == nil, "a long rod stays")
	assert(Soft.class("Cyl", V(2, 4, 4), Soft.Room) and Soft.class("Wedge", V(4, 4, 4), Soft.Room))

	-- 2. Without ids, or with one mesh missing: the plain part
	local Instance = h.env.Instance
	assert(Soft.make("Block", V(4, 4, 4)) == nil)
	local box = Instance.new("Part")
	box.Size = V(4, 4, 4)
	assert(Soft.swap(box) == box and Soft.folder(box) == 0)
	kit(h, function(key)
		return key ~= "soft_box_LLL"
	end)
	assert(Soft.make("Block", V(4, 4, 4)) == nil, "the missing one")
	assert(Soft.make("Block", V(20, 4, 4)), "the others work")

	-- 3. The swap keeps everything
	local h2 = H.new({ side = "client" })
	kit(h2)
	Soft, Instance, V = h2.require("Shared/Soft"), h2.env.Instance, h2.env.Vector3.new
	local M, C3, CF = h2.env.Enum.Material, h2.env.Color3, h2.env.CFrame
	local model = Instance.new("Model")
	local function part(size, at)
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Anchored, p.CanQuery = size, CF.new(at), true, false
		p.Parent = model
		return p
	end
	local a = part(V(4, 3, 5), V(1, 2, 3))
	a.Name, a.Color, a.Material, a.Transparency, a.Reflectance, a.CastShadow = "Crate", C3.new(1, 0, 0), M.Wood, 0.2, 0.1, false
	a:SetAttribute("Smash", 7)
	a:AddTag("Thing")
	Instance.new("PointLight").Parent = a
	model.PrimaryPart = a
	local b = Soft.swap(a, Soft.Room)
	assert(b ~= a and b:IsA("MeshPart") and b.Parent == model and a.Parent == nil and #model:GetChildren() == 1, "swapped, not doubled")
	assert(b.Name == "Crate" and b.Size == V(4, 3, 5) and b.CFrame.Position == V(1, 2, 3) and b.Anchored and not b.CanQuery and not b.CastShadow)
	assert(b.Material == M.Wood and b.Color == C3.new(1, 0, 0) and math.abs(b.Transparency - 0.2) < 1e-6 and math.abs(b.Reflectance - 0.1) < 1e-6)
	assert(b:GetAttribute("Smash") == 7 and b:HasTag("Thing") and b:FindFirstChildOfClass("PointLight") and model.PrimaryPart == b)

	-- 4. Sharp where it has to be
	local egg = part(V(4, 3, 5), V(100, 0, 0))
	Instance.new("SpecialMesh").Parent = egg
	assert(Soft.swap(egg) == egg, "an egg is no box")
	local post = part(V(2, 4, 4), V(120, 0, 0))
	post.Shape, post.CanQuery = h2.env.Enum.PartType.Cylinder, true
	assert(Soft.swap(post) == post, "a solid drum keeps its real shape")
	local sign = part(V(4, 4, 4), V(140, 0, 0))
	Instance.new("Decal").Parent = sign
	assert(Soft.swap(sign) == sign, "a picture")
	local own = part(V(4, 4, 4), V(160, 0, 0))
	own:SetAttribute("Sharp", true)
	assert(Soft.swap(own) == own, "opt out")
	local function box1(size, cf, c)
		return { cf = cf, size = size, color = c or C3.new(1, 1, 1), material = M.Wood }
	end
	local stay = Soft.joints({
		box1(V(10, 1, 4), CF.new(0, 0, 0)), -- two floor boards end to end
		box1(V(10, 1, 4), CF.new(10, 0, 0)),
		box1(V(3, 3, 3), CF.new(0, 2, 0)), -- a crate on them
		box1(V(3, 3, 3), CF.new(60, 0, 0)), -- toy bricks of two colours
		box1(V(3, 3, 3), CF.new(63, 0, 0), C3.new(1, 0, 0)),
	})
	assert(stay[1] and stay[2] and not stay[3] and not stay[4] and not stay[5], "joints")
	local ring = {}
	for i = 0, 19 do
		table.insert(ring, box1(V(3.2, 6, 0.6), CF.Angles(0, i * math.pi / 10, 0) * CF.new(0, 0, 10)))
	end
	stay = Soft.joints(ring)
	for i = 1, 20 do
		assert(stay[i], "a stave of a ring")
	end
	print(`the kit: {n} meshes; classes, swap, joints, opt-outs, fallback`)
end

-- 5. Whole maps: nothing doubled, nothing lost, planes hit the same boxes ----------------------------------------------------
local function build(map, soft)
	local h = H.new({ side = "server" })
	if soft then
		kit(h)
	end
	h.require("Shared/Layout").use(map)
	local out = { parts = 0, soft = 0, tris = 0, solid = {} }
	local t = os.clock()
	local root = h.require("Server/Services/HouseBuilder").build()
	out.time = os.clock() - t
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			out.parts += 1
			local key = d:GetAttribute("Key")
			if key and tris[key] then
				out.soft += 1
				out.tris += tris[key]
			end
			if d.CanQuery then
				local shape = if d:IsA("Part") then d.Shape.Name elseif d:IsA("MeshPart") then "Block" else d.ClassName
				local p, s = d.CFrame, d.Size
				table.insert(out.solid, (string.gsub(string.format("%s %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f", shape, p.X, p.Y, p.Z, s.X, s.Y, s.Z, p.XVector.X, p.YVector.Y), "%-0%.00", "0.00")))
			end
		end
	end
	table.sort(out.solid)
	return out
end
for _, map in { "House", "ToyStore", "Bathroom", "Museum" } do
	local plain, soft = build(map, false), build(map, true)
	assert(soft.parts < plain.parts and soft.parts > plain.parts * 0.75, `{map}: {plain.parts} parts became {soft.parts}`) -- a ring of 20 is one
	assert(plain.soft == 0 and soft.soft > 1000, `{map}: {soft.soft} soft`)
	assert(#plain.solid == #soft.solid)
	for i, s in plain.solid do
		assert(s == soft.solid[i], `{map}: planes hit something else: {s} / {soft.solid[i]}`)
	end
	assert(soft.tris < 900000, `{map}: {soft.tris} triangles`)
	print(string.format("%s: %d parts, %d soft with %dk triangles, built in %.1f s (%.1f s without)", map, soft.parts, soft.soft, soft.tris // 1000, soft.time, plain.time))
end
print("soft kit OK")
