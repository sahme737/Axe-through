-- Every toy: builds in both team colours and on phones, has the size it says, comes apart, breaks, and turns.
local H = require("../tools/harness")
local h = H.new({ side = "client" })
local ToyModel = h.require("Shared/ToyModel")
local Data = h.require("Shared/Config/Models")
local PlaneModel = h.require("Shared/PlaneModel")

local Missions = h.require("Shared/Config/Missions")

local BUDGET = { base = 210, tank = 70, boat = 60, bomber = 80, pillows = 60, blocks = 55, pool = 50, clock = 60 } -- the rest: 50
local PHONE = { base = 150, tank = 45, boat = 45, bomber = 65 } -- the rest: 50
local MOVING = {
	tank = { "Key", "Turret", "Barrel" },
	gun = { "Turret", "Barrel" },
	boat = { "Key" },
	bomber = { "Key", "Propeller" },
	alarm = { "Key" },
	blimp = { "Propeller" },
}

local function parts(model)
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function near(a, b, by)
	return (a - b).Magnitude < (by or 1e-3)
end

local function known(p, what)
	local slot = p:GetAttribute("Slot")
	if slot then
		assert(Data.Toys[slot] or slot == "Team" or slot == "TeamDark" or slot == "TeamCloth", what .. ": no colour called " .. slot)
	end
end

-- everything hangs on one anchored root, where it was built
local function checkJoined(model, what)
	local root = assert(model.PrimaryPart, what .. ": no PrimaryPart")
	assert(root.Anchored, what .. ": root not anchored")
	local joined, count = {}, 0
	for _, j in model:GetDescendants() do
		if j:IsA("JointInstance") then
			local want = j.Part0.CFrame * j.C0 * j.C1:Inverse()
			assert(
				near(want.Position, j.Part1.CFrame.Position) and near(want.XVector, j.Part1.CFrame.XVector),
				what .. ": " .. j.Name .. " would jump"
			)
			joined[j.Part1:GetDebugId()] = true
		end
	end
	for _, p in parts(model) do
		assert(not p.CanCollide and not p.CanQuery and not p.CanTouch, what .. ": collides")
		assert(p == root or (joined[p:GetDebugId()] and not p.Anchored), what .. ": loose part " .. p.Name)
		known(p, what)
		count += 1
	end
	return count
end

for id in Missions.Toys do
	assert(ToyModel.Kinds[id], "no model for the toy " .. id)
end
for id in Missions.Jobs do
	assert(id == "train" or ToyModel.Kinds[id], "no model for the job " .. id)
end
for _, kind in -- docs/MISSIONS.md, section 8
	string.split(
		"cereal plates teapot duck popcorn fruitbowl cookies can vase crate hats lamp umbrella parcels clock ball plant cushion books globe blocks teddy gramophone candles chess",
		" "
	)
do
	assert(table.find(ToyModel.Smashables, kind), "no smashable " .. kind)
end
for _, target in h.require("Shared/Layout").Smash or {} do
	assert(ToyModel.Kinds[target.kind], "Layout.Smash has a kind without a model: " .. tostring(target.kind))
end
local total = 0
for _, kind in ToyModel.Order do
	local info = assert(ToyModel.Kinds[kind], "no size for " .. kind)
	local size, center = ToyModel.measure(kind)
	assert(near(size, info.size, 0.15) and near(center, info.center, 0.15), `{kind}: really {size} round {center}`)
	assert(info.radius > 0 and info.radius * 2 <= math.max(size.X, size.Y, size.Z) + 0.1, kind .. ": hit ball bigger than the toy")
	for team = 0, 2 do
		local m = ToyModel.build(kind, { team = team })
		local n = checkJoined(m, `{kind} {team}`)
		assert(n <= (BUDGET[kind] or 50), `{kind}: {n} parts`)
		assert(n >= 5 and m:GetAttribute("Kind") == kind and m:GetAttribute("Team") == team, kind)
		total += if team == 1 then n else 0
	end
	local low = checkJoined(ToyModel.build(kind, { team = 1, detail = false }), kind .. " phone")
	assert(low <= (PHONE[kind] or BUDGET[kind] or 50), `{kind}: {low} parts on phones`)
	local half = ToyModel.build(kind, { team = 1, scale = 0.5 })
	checkJoined(half, kind .. " half size")
	local pieces = ToyModel.split(kind, { team = 1 })
	assert(#pieces == info.pieces, `{kind}: {#pieces} pieces`)
	if table.find(ToyModel.Smashables, kind) then
		assert(#pieces >= 4 and #pieces <= 8, `{kind}: {#pieces} pieces`)
	end
	local named = {}
	for _, piece in pieces do
		checkJoined(piece, `{kind} piece {piece.Name}`)
		assert(not named[piece.Name] and #parts(piece) >= 2, `{kind}: empty or double piece {piece.Name}`)
		named[piece.Name] = true
		assert(
			near(piece.PrimaryPart.CFrame.Position, info.center, math.max(size.X, size.Y, size.Z)),
			`{kind}: piece {piece.Name} is far away`
		)
	end
	-- the parts that move
	local toy = ToyModel.build(kind, { team = 2 })
	for _, name in MOVING[kind] or {} do
		assert(toy:FindFirstChild(name), `{kind}: no {name}`)
		local joint
		for _, d in toy:GetDescendants() do
			joint = if d:IsA("Motor6D") and d.Name == name then d else joint
		end
		local before, pin = joint.C0, (joint.C0 * joint.C1:Inverse()).Position
		ToyModel.turn(toy, name, 1)
		assert(not near(before.XVector, joint.C0.XVector) or not near(before.YVector, joint.C0.YVector), `{kind}: {name} does not turn`)
		assert(near(pin, (joint.C0 * joint.C1:Inverse()).Position), `{kind}: {name} does not turn about its own middle`)
		ToyModel.turn(toy, name, 0)
		assert(near(before.XVector, joint.C0.XVector), `{kind}: {name} does not come back`)
	end
	assert(ToyModel.turn(toy, "Nothing", 1) == nil)
end

-- up is up: the gun lifts, and both guns fire forwards
for _, kind in { "tank", "gun" } do
	local m = ToyModel.build(kind, { team = 1 })
	local barrel, joint = m:FindFirstChild("Barrel"), m:FindFirstChild("Turret"):FindFirstChild("Barrel")
	local muzzle = assert(barrel:FindFirstChild("Muzzle"), kind .. ": no Muzzle")
	local function tip()
		return (m:FindFirstChild("Turret").CFrame * joint.C0 * joint.C1:Inverse() * muzzle.CFrame).Position
	end
	local flat = tip()
	assert(flat.Z < -3, kind .. ": muzzle is not in front")
	ToyModel.turn(m, "Barrel", 0.5)
	assert(tip().Y > flat.Y + 0.5, kind .. ": the barrel lifts the wrong way")
end

-- team faces stay white (docs: a yellow round smiley is a trademark)
local white = Data.Toys.Badge.color
assert(white.R > 0.98 and white.G > 0.98 and white.B > 0.98, "team marks must be white")

-- a base gets worse every stage, and can be mended
local base = ToyModel.build("base", { team = 1 })
local home = {}
for _, j in base.PrimaryPart:GetChildren() do
	if j:IsA("Weld") then
		table.insert(home, { joint = j, was = j.C0 })
	end
end
local lastMoved, lastSeen = -1, nil
for stage = 0, ToyModel.Stages do
	ToyModel.stage(base, stage)
	local moved, marks, lowest = 0, 0, math.huge
	for _, entry in home do
		local j, was = entry.joint, entry.was
		local p = j.Part1
		moved += if near(was.Position, j.C0.Position) and near(was.XVector, j.C0.XVector) then 0 else 1
		marks += if p:GetAttribute("From") and p.Transparency < 1 then 1 else 0
		if p.Transparency < 1 then
			lowest = math.min(lowest, (j.C0 * j.C1:Inverse()).Position.Y)
		end
	end
	assert(moved > lastMoved and (lastSeen == nil or marks > lastSeen), "stage " .. stage .. " looks no worse")
	assert(lowest > 0, "stage " .. stage .. ": something sank through the shelf")
	lastMoved, lastSeen = moved, marks
end
ToyModel.stage(base, 0)
for _, entry in home do
	local j, was = entry.joint, entry.was
	assert(near(was.Position, j.C0.Position) and near(was.XVector, j.C0.XVector), "a mended base is not straight")
end
ToyModel.stage(base, 0 / 0)
ToyModel.stage(base, 99)
assert(base:GetAttribute("Stage") == 3, "stage is clamped")
assert(ToyModel.build("no such toy", nil).PrimaryPart, "unknown kind falls back")

-- the plane's toy levels: always in budget, always there, and they do not move guns or change the marks
local worst = 0
for _, id in PlaneModel.Ids do
	local plain = PlaneModel.build(id, { team = 1 })
	for _, propeller in { "r_petal", "r_scythe", "" } do
		for _, decal in { "", "d_star", "d_smile", "d_explorer" } do
			for level = 0, 5 do
				local m = PlaneModel.build(id, { team = 2, mastery = 5, toys = level, decal = decal, propeller = propeller })
				local n, have = #parts(m), {}
				worst = math.max(worst, n)
				assert(n <= PlaneModel.MostParts, `{id} toys {level} {decal} {propeller}: {n} parts`)
				for _, p in parts(m) do
					have[p.Name] = true
				end
				for name, from in { ToyGun = 2, ToyPod = 2, ToyRing = 3, ToyKazoo = 4, ToyKey = 5 } do
					assert((have[name] == true) == (level >= from), `{id} toys {level}: {name}`)
				end
				if level == 5 then
					local key = m.PrimaryPart.ToyKey
					local was = key.C0
					PlaneModel.wind(m, 1)
					assert(key:GetAttribute("Spin") == nil and not near(was.XVector, key.C0.XVector), id .. ": the key does not turn")
				end
				for _, mark in { "MuzzleL", "MuzzleR", "Tail", "WingL", "WingR", "Special" } do
					assert(
						near(plain.PrimaryPart[mark].CFrame.Position, m.PrimaryPart[mark].CFrame.Position),
						id .. ": " .. mark .. " moved"
					)
				end
			end
		end
	end
end
assert(#h.errors == 0, h.errors[1])
print(`toys ok: {#ToyModel.Order} kinds, {total} parts for one of each; planes with toys at most {worst} parts`)
