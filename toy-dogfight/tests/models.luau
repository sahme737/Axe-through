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

local most, built, ranked = 0, 0, 0
local decals = table.clone(bySlot.Decal)
if not table.find(decals, "d_explorer") then
	table.insert(decals, "d_explorer")
end
for id in Kits.Planes do
	assert(table.find(PlaneModel.Ids, id), "no model for " .. id)
end
for _, id in PlaneModel.Ids do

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
		assert(#list <= PlaneModel.MostParts, what .. ": " .. #list .. " parts")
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

	-- every mastery rank under every decal, propeller, team and quality: in budget, and each rank adds its own mark
	for rank = 0, 5 do
		for _, detail in { true, false } do
			for team = 1, 2 do
				for i, decal in decals do
					local propeller = bySlot.Propeller[(i + rank) % #bySlot.Propeller + 1]
					for _, prop in { propeller, "r_petal", "r_ruler" } do
						local what = `{id} rank {rank} {decal} {prop} team {team}`
						local r = PlaneModel.build(id, { paint = bySlot.Paint[(i + rank) % #bySlot.Paint + 1], decal = decal, propeller = prop, trail = "", burst = "", team = team, mastery = rank }, { detail = detail })
						most = math.max(most, #parts(r))
						assert(#parts(r) <= PlaneModel.MostParts, what .. ": " .. #parts(r) .. " parts")
						assert((r:FindFirstChild("MasteryStripe") ~= nil) == (rank >= 1), what .. ": stripe")
						local plate = r:FindFirstChild("MasteryPlate")
						assert((plate ~= nil) == (rank >= 2), what .. ": plate")
						assert((r:GetAttribute("TrailTint") ~= nil) == (rank >= 3) and r:GetAttribute("Mastery") == rank, what .. ": tint")
						if plate then
							assert((plate.Color.G > 0.6) == (rank >= 4), what .. ": plate colour")
						end
						assert((r:FindFirstChild("MasteryTipL") ~= nil and r:FindFirstChild("MasteryTipR") ~= nil) == (rank >= 5), what .. ": tips")
						assert((r:FindFirstChild("ExplorerDial") ~= nil) == (decal == "d_explorer"), what .. ": compass")
						local team8 = 0
						for _, part in parts(r) do
							team8 += if part:GetAttribute("Slot") == "Team" then 1 else 0
						end
						assert(team8 >= 8, what .. ": team colour too small")
						ranked += 1
					end
				end
			end
		end
	end
	checkJoined(PlaneModel.build(id, { decal = "explorer", team = 1, mastery = 5 }), id .. " mastery")
	assert(PlaneModel.build(id, { mastery = 99 }):GetAttribute("Mastery") == 5 and PlaneModel.build(id, { mastery = 0 / 0 }):GetAttribute("Mastery") == 0, "odd ranks")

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
print(`planes ok: {built} looks and {ranked} with mastery, at most {most} parts`)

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
local dome = { "Dome", "DomeNeck", "DomeKnob" }
for _, shown in { true, false, true } do
	TrainModel.setDome(train, shown)
	for _, name in dome do
		assert((train.prize[name].Transparency < 1) == shown, name .. " does not follow setDome")
	end
	assert(train.prize.DomeBase.Transparency == 0, "the dish stays")
end
assert(math.abs(train.prize.Dome.Transparency - 0.7) < 1e-6, "dome comes back as glass")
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
	assert(m:GetAttribute("Bonus") == false and not m:FindFirstChild("Stand"), kind .. ": plain one is gold")
	for _, detail in { true, false } do
		local g = PickupModel.build(kind, { bonus = true, detail = detail })
		checkJoined(g, kind .. " gold")
		local gold = 0
		for _, p in parts(g) do
			gold += if p:GetAttribute("Slot") == "Gold" then 1 else 0
		end
		assert(g:GetAttribute("Bonus") == true and g:FindFirstChild("Stand") and gold >= 3, kind .. ": not gold")
		biggest = math.max(biggest, #parts(g))
	end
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
	if key ~= "sprout_tail_Team" then -- one missing: that plane must stay parts
		local t = h.env.Instance.new("MeshPart")
		t.Name = key
		if info.skin then
			h.env.Instance.new("SurfaceAppearance").Parent = t
		end
		t.Parent = home
	end
end
home.Parent = h.game:GetService("ReplicatedStorage")
for _, id in PlaneModel.Ids do
	local m = PlaneModel.build(id, { paint = "p_sky", decal = "d_star", propeller = "", trail = "", burst = "", team = 1, mastery = 5 })
	checkJoined(m, id .. " meshes")
	assert(m:FindFirstChild("MasteryPlate") and m:FindFirstChild("MasteryTipL"), id .. ": mastery lost with meshes")
	local seen, meshes, decals = {}, 0, 0
	for _, p in parts(m) do
		seen[p:GetAttribute("Piece") or ""] = true
		meshes += if p.ClassName == "MeshPart" and not p:GetAttribute("Soft") then 1 else 0
		decals += if p:GetAttribute("Slot") == "DecalA" then 1 else 0
	end
	for _, piece in Kits.PieceOrder do
		-- the baked Manta is one hull: tail, panes and fans are in it
		assert(seen[piece] or id == "manta", id .. ": mesh version lost " .. piece)
	end
	local toy = Data.Ids[id .. "_wingL_StripeMid"] ~= nil
	assert(if id == "sprout" then meshes == 0 elseif toy then meshes >= 12 else meshes >= 5, id .. ": " .. meshes .. " meshes")
	assert(decals >= 8 and (m:FindFirstChild("Propeller") or id == "manta"), id .. ": mesh version incomplete")
	assert(m:FindFirstChild("fuselage_Team") == nil or id ~= "sprout", "half a plane")
end
checkJoined(TrainModel.build().engine, "engine meshes")
print("mesh swap ok")

-- What a player bought is on the plane, whatever else it wears, on every quality, for bots and riders: the limit on parts may
-- only cost it its own trim. Each thing is counted as worn alone on a bare plane, and there it must show at all.
do
	table.insert(bySlot.Decal, "d_explorer")
	local hats, patterned = {}, { stripes = true, checks = true, dots = true, splash = true, panels = true }
	local design = {}
	for _, item in Kits.Cosmetics do
		if item.slot == "Hat" then
			table.insert(hats, item.id)
		end
		design[item.id] = item.pattern
	end
	local function wear(id, look, detail)
		local m = PlaneModel.build(id, { paint = look.paint or "", decal = look.decal or "", propeller = look.propeller or "", hat = look.hat, team = look.team or 1, mastery = look.mastery, toys = look.toys, rider = look.rider }, { detail = detail })
		local n = { hat = 0, decal = 0, pattern = 0, prop = 0, all = 0 }
		for _, p in parts(m) do
			local slot = p:GetAttribute("Slot")
			n.all += 1
			n.hat += if p.Name == "Hat" then 1 else 0
			n.decal += if (slot == "DecalA" or slot == "DecalB") and p.Name ~= "Hat" then 1 else 0
			n.pattern += if slot == "Trim" then 1 else 0
			n.prop += if slot == "PropA" or slot == "PropB" then 1 else 0
		end
		return n
	end
	local looks, heaviest = 0, 0
	for _, id in PlaneModel.Ids do
		local alone = {}
		local bare = {}
		for _, team in { 1, 0 } do
			bare[team] = wear(id, { team = team })
			for _, kind in { "Paint", "Decal", "Propeller" } do
				for _, item in bySlot[kind] do
					alone[item .. team] = wear(id, { [string.lower(kind)] = item, team = team })
				end
			end
			for _, hat in hats do
				alone[hat .. team] = wear(id, { hat = hat, team = team })
				assert(hat == "h_none" or alone[hat .. team].hat > 0, `{id}: {hat} does not show`)
			end
			for _, decal in bySlot.Decal do
				assert(decal == "d_none" or alone[decal .. team].decal > 0, `{id}: {decal} does not show`)
			end
			for _, paint in bySlot.Paint do
				assert(not patterned[design[paint]] or alone[paint .. team].pattern > bare[team].pattern, `{id}: {paint} shows no pattern`)
			end
		end
		local function check(paint, decal, hat, propeller, k)
			local team, detail, rider = k % 2, k % 3 ~= 0, k % 4 < 2
			local got = wear(id, { paint = paint, decal = decal, hat = hat, propeller = propeller, team = team, rider = rider, mastery = 5, toys = 5 }, detail)
			local what = `{id} {paint} {decal} {hat} {propeller} team {team} detail {detail} rider {rider}`
			assert(got.hat == alone[hat .. team].hat, what .. ": hat")
			assert(got.decal >= alone[decal .. team].decal, what .. `: sticker {got.decal} of {alone[decal .. team].decal}`)
			assert(got.prop >= alone[propeller .. team].prop, what .. ": propeller")
			if patterned[design[paint]] and not (decal == "d_explorer" and design[paint] == "panels") then
				-- the map of the explorer covers the wings and wing stickers their tops: the rest of the pattern stays (the sprout has no
				-- meshes here, and a little trim of its own in the same colour); panel lines are only on wings
				assert(if decal == "d_none" and id ~= "sprout" then got.pattern >= alone[paint .. team].pattern else got.pattern > bare[team].pattern, what .. ": pattern")
			end
			assert(got.all <= PlaneModel.MostParts, what .. `: {got.all} parts`)
			heaviest = math.max(heaviest, got.all)
			looks += 1
		end
		local k = 0
		for i, decal in bySlot.Decal do
			for _, list in { bySlot.Paint, hats } do
				for j, item in list do
					k += 1
					local paint = if list == hats then bySlot.Paint[(i * 5 + j) % #bySlot.Paint + 1] else item
					local hat = if list == hats then item else hats[(i + j * 3) % #hats + 1]
					check(paint, decal, hat, bySlot.Propeller[(i + j) % #bySlot.Propeller + 1], k)
				end
			end
		end
	end
	print(`bought looks ok: {looks} busy planes, at most {heaviest} parts`)
end
