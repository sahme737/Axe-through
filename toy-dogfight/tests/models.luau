--!nocheck
-- Every plane with every look, the kit frame, the train and the pickups: complete, in budget, properly joined.
local H = require("../tools/harness")
local h = H.new({ side = "client" })
local PlaneModel = h.require("Shared/PlaneModel")
local Kits = h.require("Shared/Config/Kits")

local function parts(model)
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function near(a, b)
	return (a - b).Magnitude < 1e-3
end

-- one anchored root, everything else welded to it at the place it was built
local function checkJoined(model, what)
	local root = model.PrimaryPart
	assert(root and root.Anchored, what .. ": no anchored PrimaryPart")
	local joined = {}
	for _, j in model:GetDescendants() do
		if j:IsA("JointInstance") then
			local want = j.Part0.CFrame * j.C0 * j.C1:Inverse()
			local got = j.Part1.CFrame
			assert(
				near(want.Position, got.Position) and near(want.XVector, got.XVector) and near(want.YVector, got.YVector),
				what .. ": " .. j.Name .. " would jump when moved"
			)
			joined[j.Part1:GetDebugId()] = true
		end
	end
	for _, p in parts(model) do
		assert(not p.CanCollide and not p.CanQuery and not p.CanTouch, what .. ": collides")
		if p ~= root then
			assert(not p.Anchored and joined[p:GetDebugId()], what .. ": loose part " .. p.Name)
		end
	end
end

local bySlot = { Paint = {}, Decal = {}, Propeller = {} }
for _, item in Kits.Cosmetics do
	if bySlot[item.slot] then
		table.insert(bySlot[item.slot], item.id)
	end
end

local most, built = 0, 0
for id in Kits.Planes do
	assert(table.find(PlaneModel.Ids, id), "no model for " .. id)
	local function check(paint, decal, propeller, team)
		local what = `{id}/{paint}/{decal}/{propeller}/{team}`
		local m = PlaneModel.build(id, { paint = paint, decal = decal, propeller = propeller, trail = "", burst = "", team = team })
		local body = m.PrimaryPart
		assert(body.Name == "Body" and m:FindFirstChild("Propeller"), what .. ": Body or Propeller missing")
		for _, name in { "MuzzleL", "MuzzleR", "Tail", "WingL", "WingR", "Special" } do
			assert(body:FindFirstChild(name), what .. ": no attachment " .. name)
		end
		local list = parts(m)
		most = math.max(most, #list)
		assert(#list <= 70, what .. ": " .. #list .. " parts")
		local seen, teamParts = {}, 0
		for _, p in list do
			if p ~= body then
				seen[assert(p:GetAttribute("Piece"), what .. ": part without Piece")] = true
				teamParts += if p:GetAttribute("Slot") == "Team" then 1 else 0
			end
		end
		for _, piece in Kits.PieceOrder do
			assert(seen[piece], what .. ": no " .. piece)
		end
		assert(teamParts >= 8, what .. ": team colour too small")
		built += 1
		return m
	end
	for _, paint in bySlot.Paint do
		for _, decal in bySlot.Decal do
			check(paint, decal, "r_petal", 2)
		end
	end
	for _, propeller in bySlot.Propeller do
		check("p_mint", "d_crown", propeller, 1)
	end
	checkJoined(check("no such paint", "nor decal", "nor propeller", 1), id)
	local m = PlaneModel.build(id, nil)
	local muzzle = m.PrimaryPart.MuzzleL
	assert(muzzle.CFrame.Position.X < 0 and muzzle.CFrame.Position.Z < 0, id .. ": left muzzle not front left")
	assert(m.PrimaryPart.Tail.CFrame.Position.Z > 3, id .. ": tail not behind")
	PlaneModel.spin(m, 1.3, true)
	PlaneModel.place(m, h.env.CFrame.new(5, 6, 7))
	assert(m.PrimaryPart.CFrame.Position.X == 5, "place")
	assert(#parts(PlaneModel.build(id, nil, { detail = false })) < #parts(m), id .. ": low detail is not lighter")

	local infos = PlaneModel.pieces(id)
	assert(#infos == 8, "eight pieces")
	for i, info in infos do
		assert(info.name == Kits.PieceOrder[i] and #info.parts > 0 and info.label ~= "", "piece info")
	end
	local split = PlaneModel.split(id, nil)
	for _, piece in Kits.PieceOrder do
		assert(#parts(split[piece]) > 1, id .. ": split " .. piece)
	end
	for n = 0, 8 do
		local kit = PlaneModel.sprue(id, n)
		local left = 0
		for _, c in kit:GetChildren() do
			left += if c:IsA("Model") then 1 else 0
		end
		assert(left == 8 - n, id .. ": sprue shows " .. left .. " pieces after " .. n)
		checkJoined(kit, id .. " sprue")
	end
	assert(PlaneModel.sprue(id, { tail = true }):FindFirstChild("tail") == nil, "sprue by name")
end
assert(PlaneModel.build("no such plane", nil).PrimaryPart, "unknown plane falls back")
print(`planes ok: {built} looks, at most {most} parts`)

local TrainModel = h.require("Shared/TrainModel")
local train = TrainModel.build()
local total = 0
for _, name in TrainModel.Order do
	checkJoined(train[name], name)
	total += #parts(train[name])
	assert(TrainModel.Offsets[name], name)
end
assert(total <= 250, "train: " .. total .. " parts")
assert(train.engine.PrimaryPart.Smoke and train.prize.PrimaryPart.Prize, "train attachments")
TrainModel.roll(train, 3)
TrainModel.setPrize(train, false)
for _, p in parts(train.prize.Firework) do
	assert(p.Transparency == 1, "firework hidden")
end
TrainModel.setPrize(train, true)
local seenAgain = 0
for _, p in parts(train.prize.Firework) do
	seenAgain += if p.Transparency < 1 then 1 else 0
end
assert(seenAgain > 8, "firework back")
print(`train ok: {total} parts`)

local PickupModel = h.require("Shared/PickupModel")
local Layout = h.require("Shared/Layout")
local kinds = { parts = true, firework = true }
for _, spot in Layout.Pickups do
	for _, kind in spot.kinds do
		kinds[kind] = true
	end
end
local biggest = 0
for kind in kinds do
	local m = PickupModel.build(kind)
	assert(kind == "parts" or m:GetAttribute("Kind") ~= "parts", "no pickup model for " .. kind)
	checkJoined(m, kind)
	biggest = math.max(biggest, #parts(m))
end
assert(biggest <= 15, "pickup: " .. biggest .. " parts")
assert(#h.errors == 0, h.errors[1])
print(`pickups ok: at most {biggest} parts`)

-- once meshes are uploaded: whole pieces switch over, glass, decals and propellers stay
local Data = h.require("Shared/Config/Models")
local home = h.env.Instance.new("Folder")
home.Name = "ToyMeshes"
for key, info in Data.Meshes do
	assert(Data.Ids[key] ~= nil, "no id slot for " .. key)
	if key ~= "sprout_tail_Team" then -- one missing: that piece must stay parts
		local t = h.env.Instance.new("MeshPart")
		t.Name = key
		t.Parent = home
	end
end
home.Parent = h.game:GetService("ReplicatedStorage")
for _, id in PlaneModel.Ids do
	local m = PlaneModel.build(id, { paint = "p_sky", decal = "d_star", propeller = "", trail = "", burst = "", team = 1 })
	checkJoined(m, id .. " meshes")
	local seen, meshes, decals = {}, 0, 0
	for _, p in parts(m) do
		seen[p:GetAttribute("Piece") or ""] = true
		meshes += if p.ClassName == "MeshPart" then 1 else 0
		decals += if p:GetAttribute("Slot") == "DecalA" then 1 else 0
	end
	for _, piece in Kits.PieceOrder do
		assert(seen[piece], id .. ": mesh version lost " .. piece)
	end
	assert(meshes > 20 and decals >= 8 and m:FindFirstChild("Propeller"), id .. ": mesh version incomplete")
	assert(m:FindFirstChild("tail_Team") == nil or id ~= "sprout", "half a piece")
end
checkJoined(TrainModel.build().engine, "engine meshes")
print("mesh swap ok")
