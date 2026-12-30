--!nocheck
-- The forts of the teams with their finished meshes (tools/blender/furniture/fort.py, MeshKit.SETS): one for every piece, in the place of
-- its parts and leaning and falling like them; badges and damage stay parts; with one mesh missing everything stays parts.
local H = require("../tools/harness")
local kit = require("../tools/harness/soft")
local function world(sets)
	local h = H.new({ side = "client", quiet = true })
	kit(h, function()
		return false
	end, sets)
	return h, h.require("Shared/ToyModel"), h.require("Shared/Config/Models")
end
local function by(model)
	local meshes, parts, stages = {}, 0, 0
	for _, d in model:GetChildren() do
		if d.ClassName == "MeshPart" then
			meshes[d:GetAttribute("Piece")] = d
		elseif d:IsA("BasePart") and d ~= model.PrimaryPart then
			parts += 1
			stages += if d:GetAttribute("From") or d:GetAttribute("To") then 1 else 0
		end
	end
	return meshes, parts, stages
end

local _, Plain = world(nil)
local h, Toy, Data = world({ "fort" })
local want = 0
for _, info in Data.Meshes do
	want += if info.set == "fort" then 1 else 0
end
assert(want == 19, want .. " pieces")
for team = 1, 2 do
	local model, old = Toy.build("base", { team = team, scale = 0.65 }), Plain.build("base", { team = team, scale = 0.65 })
	local meshes, parts, stages = by(model)
	local none, _, before = by(old)
	assert(next(none) == nil and stages == before, "the damage")
	assert(parts > stages + 8 and parts < 60, parts .. " parts left")
	-- where each mesh is, its parts were
	local lo, hi = {}, {}
	for _, p in old:GetChildren() do
		local piece = p:IsA("BasePart") and p:GetAttribute("Piece")
		if piece and not p:GetAttribute("From") and p:GetAttribute("Slot") ~= "Badge" then
			local half = h.env.Vector3.one * p.Size.Magnitude / 2
			local at = p.CFrame.Position
			lo[piece] = if lo[piece] then lo[piece]:Min(at - half) else at - half
			hi[piece] = if hi[piece] then hi[piece]:Max(at + half) else at + half
		end
	end
	local n = 0
	for piece, mesh in meshes do
		n += 1
		local a, b = mesh.CFrame.Position - mesh.Size / 2, mesh.CFrame.Position + mesh.Size / 2
		assert(lo[piece] and a.X > lo[piece].X - 0.6 and a.Y > lo[piece].Y - 0.6 and a.Z > lo[piece].Z - 0.6, piece .. " sticks out")
		assert(b.X < hi[piece].X + 0.6 and b.Y < hi[piece].Y + 0.6 and b.Z < hi[piece].Z + 0.6, piece .. " sticks out")
		assert(not mesh.CanQuery and not mesh.CanCollide)
	end
	assert(n == want, n .. " meshes")
	-- the lid comes off with the last quarter, and back on
	local joint
	for _, j in model.PrimaryPart:GetChildren() do
		joint = if j:IsA("Weld") and j.Part1 == meshes.lid then j else joint
	end
	local home = joint.C0
	Toy.stage(model, 3)
	assert((joint.C0.Position - home.Position).Magnitude > 5, "the lid stays on")
	Toy.stage(model, 0)
	assert((joint.C0.Position - home.Position).Magnitude < 1e-3)
	-- in pieces: the same meshes where they stood
	local seen = 0
	for _, piece in Toy.split("base", { team = team, scale = 0.65 }) do
		local mine = by(piece)
		for name, mesh in mine do
			assert(name == piece:GetAttribute("Piece"), "a piece with another one in it")
			assert((mesh.CFrame.Position - meshes[name].CFrame.Position).Magnitude < 0.01, name .. " moved")
			seen += 1
		end
	end
	assert(seen == want, seen .. " in pieces")
end
-- other toys have nothing to do with it
assert(next((by(Toy.build("popcorn", {})))) == nil)
-- one did not arrive
local h2 = H.new({ side = "client", quiet = true })
kit(h2, function()
	return false
end, { "fort" })
h2.game:GetService("ReplicatedStorage").ToyMeshes.fort_lid_Team:Destroy()
assert(next((by(h2.require("Shared/ToyModel").build("base", { team = 1 })))) == nil, "half and half")
print("forts ok: " .. want .. " meshes for each")
