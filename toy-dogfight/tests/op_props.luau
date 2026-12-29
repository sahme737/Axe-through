--!nocheck
-- What a mission looks like on the client (client/OpProps, OpModels, Shots) in the three real maps, from a fake server that keeps to the header of
-- server/Services/Ops: targets break and come back, things hang on strings, the bosses go where OpRules says, every attack is seen before it lands.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)

local ORDER = { "Haptics", "Input", "CameraRig", "Lock", "Pilot", "RemotePlanes", "Things", "Shots" }
local h = H.new({ side = "server", quiet = true })
h.require("Shared/Net")
local builder = h.require("Server/Services/HouseBuilder")
h.side = "client"
h.localPlayer = h.addPlayer("Ann", 101)
local I, V, CF, V2, Enum = h.env.Instance, h.env.Vector3, h.env.CFrame, h.env.Vector2, h.env.Enum
local uis = h.services.UserInputService
uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
h.camera.ViewportSize = V2.new(1280, 720)
h.services.GuiService.SelectedObject = false
local Layout, Rules, Missions = h.require("Shared/Layout"), h.require("Shared/TargetRules"), h.require("Shared/Config/Missions")
local ToyModel = h.require("Shared/ToyModel")
local Combat, Ballistics = h.require("Shared/Config/Combat"), h.require("Shared/Ballistics")

local function folder(name, parent, attrs)
	local f = I.new("Folder")
	f.Name = name
	for k, v in attrs or {} do
		f:SetAttribute(k, v)
	end
	f.Parent = parent
	return f
end
local state = folder("MatchState", nil, { Phase = "Playing", EndsAt = h.epoch + 239, RedBase = 1, BlueBase = 1, RedHome = "Kitchen", BlueHome = "Living" })
builder.init({})
local slots, pickups = folder("Slots", state), folder("Pickups", state)
for i = 1, 12 do
	folder(tostring(i), slots, { UserId = if i == 1 then 101 else 0, Team = 2 - i % 2, PlaneId = "sprout", Alive = false, Special = "", SpecialAmmo = 0, Protected = false, Power = 1, Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard" })
end
for _, spot in Layout.Pickups do
	folder(spot.id, pickups, { Kind = spot.kinds[1], Available = true })
end
folder("Train", state, { Active = false, StartedAt = 0, HasPrize = false })
local health = folder("Targets", state)
for _, target in Rules.list do
	health:SetAttribute(target.id, if target.group ~= "job" then 4 else nil)
end
folder("Job", state, { Kind = "", State = "" })
state.Parent = h.game:GetService("ReplicatedStorage")
h.track(state)

local quality, settings, calls = "High", { WallHelp = true, InvertY = false, Sensitivity = 0.5 }, {}
local changed = {}
local function note(name)
	return function(...)
		table.insert(calls, { name = name, ... })
	end
end
local function count(name)
	local n, last = 0, nil
	for _, c in calls do
		if c.name == name then
			n, last = n + 1, c
		end
	end
	return n, last
end
local function stub(over)
	return setmetatable(over or {}, { __index = function()
		return function() end
	end })
end
local ctx = {
	Quality = stub({ level = function()
		return quality
	end, shake = function()
		return 1
	end, onChange = function(fn)
		table.insert(changed, fn)
	end }),
	Settings = stub({ get = function(k)
		return settings[k]
	end }),
	Audio = stub(),
	Ambience = stub(),
	Hud = stub({ hit = note("hud") }),
	Effects = stub({ thingDown = note("thingDown"), thingHit = note("thingHit"), baseStage = note("baseStage"), powerUp = note("powerUp"), impact = note("impact") }),
}
for _, name in ORDER do
	ctx[name] = h.require("Client/Controllers/" .. name)
end
for _, step in { "init", "start" } do
	for _, name in ORDER do
		ctx[name][step](ctx)
	end
end
uis.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown }, false)
local T = ctx.Things
local OpRules, OpProps = h.require("Shared/OpRules"), h.require("Client/OpProps")
local function game(data)
	h.receive("Game", "Op", data)
end
local function ok()
	assert(#h.errors == 0, h.errors[1])
end
local function time()
	return h.epoch + h.now
end
local function put(poses)
	local list = {}
	for n, at in poses do
		table.insert(list, { slot = n, position = at, yaw = 0, pitch = 0, lean = 0, speed = 40, boosting = false, rolling = false, firing = false })
	end
	h.receive("Snapshot", h.require("Shared/Snapshot").packAll(time(), list))
end
local op = folder("Op", state, {})
local function general()
	local all = h.workspace:FindFirstChild("OpModels")
	return all and all:FindFirstChild("GeneralCrumbs")
end
local function joint(name) -- how far it is turned, degrees
	for _, d in general():GetDescendants() do
		if d.ClassName == "Motor6D" and d.Name == name then
			local _, a = d.C0:ToAxisAngle()
			return math.deg(a)
		end
	end
	error(name)
end
local function neck()
	return general().PrimaryPart.CFrame
end
local function stands(place, what) -- on something, his chest where the server says, looking at the nearest person
	op:SetAttribute("Crumbs", place)
	h.camera.CFrame = CF.lookAt(place + V.new(0, 10, 90), place)
	if ctx.Pilot.state then -- our own plane has flown on through all of this: bring it here
		ctx.Pilot.state.position = place + V.new(0, 10, 90)
	end
	h.step(1 / 60, 120)
	local feet = neck().Position.Y - 3.3 * 2.6
	assert(feet < place.Y - 3 and feet > place.Y - 14, what .. " stands")
	local hit = h.workspace:Raycast(V.new(place.X, feet + 1, place.Z), V.new(0, -2, 0))
	assert(hit, what .. ": there is a floor under him")
end
local mission = 0
local function begin(id, map)
	builder.use(map)
	mission += 1
	for name in health:GetAttributes() do
		if name ~= "__hid" then
			health:SetAttribute(name, nil)
		end
	end
	for name, value in { Id = id, Level = 1, Step = 1, Steps = 3, State = "fly", Phase = 0, Item = "", Items = 0, Move = "0 0 0 0" } do
		op:SetAttribute(name, value)
	end
	for i = 1, 3 do
		op:SetAttribute("Carrier" .. i, nil)
		op:SetAttribute("Place" .. i, nil)
	end
	state:SetAttribute("Mode", "Op")
	state:SetAttribute("MatchId", "m" .. mission)
	h.step(1 / 60, 20)
	assert(OpProps.on(), "the mission is on")
	ok()
end
local function up(...)
	for _, name in { ... } do
		health:SetAttribute(name, 4)
	end
	h.step(1 / 60, 15)
end
local function numberOf(name)
	for _, t in Rules.list do
		if t.id == name then
			return t.n, t
		end
	end
	error("no target " .. name)
end
local function breaks(name)
	local n = numberOf(name)
	health:SetAttribute(name, 0)
	h.receive("Game", "TargetDown", { n = n, by = 1, how = "shot" })
	h.step(1 / 60)
	return n
end
local function find(name)
	return h.workspace:FindFirstChild(name, true)
end
local function rootOf(name)
	local model = find(name)
	return model and model.PrimaryPart.CFrame
end
local function near(a, b, far, words)
	assert((a - b).Magnitude <= far, `{words}: {a} is not {b}`)
end
local worst = 0
local function attack(data)
	data.state, data.start, data.at = "attack", time(), time() + 1
	for key, value in { radius = 4, range = 60, count = 1, speed = 45, n = 0, slot = 1 } do
		if data[key] == nil then
			data[key] = value
		end
	end
	game(data)
	h.step(1 / 60, 30)
	local s = OpProps.stats()
	assert(s.attacks >= 1 and s.rings > 0, data.kind .. " is announced")
	worst = math.max(worst, s.rings)
	ok()
end

-- a boss that opens and shuts: what it looks like, what a hit does, whom LOCK takes
local function neons(name)
	local n = 0
	for _, m in find("OpModels"):GetChildren() do
		if m.Name == name then
			for _, d in m:GetDescendants() do
				n += if d:IsA("BasePart") and d:GetAttribute("Slot") == "Weak" and d.Material == Enum.Material.Neon then 1 else 0
			end
		end
	end
	return n
end
local function apart(name) -- how far its two halves are from each other
	local at = {}
	for _, m in find("OpModels"):GetChildren() do
		if m.Name == name then
			table.insert(at, m.PrimaryPart.CFrame)
		end
	end
	assert(#at == 2, name)
	local _, turn = at[1]:ToObjectSpace(at[2]):ToAxisAngle()
	return (at[1].Position - at[2].Position).Magnitude + math.abs(turn) * 10
end
local function armour(target, halves, glow)
	local n = numberOf(target)
	op:SetAttribute("Open", false)
	h.step(1 / 60, 420) -- it does not say it all the time
	local shut = apart(halves)
	assert(T.shut(n) and (glow == nil or neons(glow) == 0), target .. " is shut and cold")
	local hud, hits = count("hud"), count("thingHit")
	for i = 1, 4 do
		h.receive("Game", "TargetHit", { n = n, damage = 0.6, shut = true, pos = T.pose(n).Position, shot = 9000 + i })
	end
	h.step(1 / 60, 5)
	assert(count("hud") == hud and count("thingHit") == hits, "no praise for a hit on armour")
	assert(find("ShutSign").Words.Enabled and find("ShutSign").Words:FindFirstChildWhichIsA("TextLabel", true).Text == "CRACK IT!")
	h.step(1 / 60, 120)
	assert(not find("ShutSign").Words.Enabled)
	op:SetAttribute("Open", true)
	h.step(1 / 60, 30)
	assert(not T.shut(n) and apart(halves) > shut + 3 and (glow == nil or neons(glow) > 0), target .. " is open and hot")
	h.receive("Game", "TargetHit", { n = n, damage = 6, pos = T.pose(n).Position, shot = 9009 })
	h.step(1 / 60, 5)
	assert(count("hud") == hud + 1 and count("thingHit") == hits + 1, "now it counts")
	op:SetAttribute("Open", nil)
	ok()
end

-- 1. Toy Storm ---------------------------------------------------------------------------------------------------------------------
begin("toystorm", "ToyStore")
h.camera.CFrame = CF.lookAt(Layout.Op.start[1], Layout.Op.lights[1])
up("light1", "light2", "light3")
for i = 1, 3 do
	local n, target = numberOf("light" .. i)
	assert(T.up(n) and T.team(n) == 2)
	near(T.pose(n).Position, Layout.Op.lights[i], 0.01, "a light is where the rules have it")
	assert(h.workspace.House:FindFirstChild("Searchlight" .. i, true), "the map has it")
end
assert(not T.up(numberOf("gate")) and T.pose(numberOf("gate")) == nil, "not open yet")
local head = h.workspace.House:FindFirstChild("Searchlight1", true):FindFirstChild("Head", true)
local lens = head:FindFirstChild("Lens", true)
local look, off = head.CFrame.LookVector, head.CFrame:PointToObjectSpace(lens.CFrame.Position)
h.step(1 / 60, 40)
assert((head.CFrame.LookVector - look).Magnitude > 0.05, "it looks for you")
near(head.CFrame:PointToObjectSpace(lens.CFrame.Position), off, 0.01, "its lens goes with it")
local seen = false
for _, a in T.targets() do
	seen = seen or a.slot == numberOf("light1")
end
assert(seen == (#T.targets() > 0), "you can aim at it")

local stood = head.CFrame.Position
breaks("light1")
local _, last = count("thingDown")
assert(last and last[1] == numberOf("light1"), "Effects hears of it")
assert(not T.up(numberOf("light1")))
h.step(1 / 60, 25)
assert(head.CFrame.Position.Y < stood.Y and head.CFrame.Position.Y > stood.Y - 20, "it is falling")
h.step(1 / 60, 160)
assert(head.CFrame.Position.Y < stood.Y - 12, "it lies there")
local lies = head.CFrame.Position
h.step(1 / 60, 60)
near(head.CFrame.Position, lies, 0.001, "and stays")

-- the block tower: it bursts once, the blocks end on the floor, then they are gone
local tower = h.workspace.House:FindFirstChild("BlockTower", true)
local function spread()
	local far, low, most = 0, 1e9, -1e9
	for _, b in tower:GetChildren() do
		local p = b.PrimaryPart.CFrame.Position
		far = math.max(far, math.abs(p.X - 46))
		low, most = math.min(low, p.Y), math.max(most, p.Y)
	end
	return far, low, most
end
local wide, _, tall = spread()
assert(#tower:GetChildren() > 15 and tall > 60)
game({ state = "beat", id = "tower", text = "", pos = Layout.Op.tower[1] })
h.step(1 / 60, 40)
assert(spread() > wide + 8, "blocks everywhere")
h.step(1 / 60, 130)
local _, low, most = spread()
assert(low > 4 and most < 24 and tower:GetChildren()[1].PrimaryPart.Transparency < 1)
h.step(1 / 60, 60)
assert(tower:GetChildren()[1].PrimaryPart.Transparency == 1, "gone")

-- the General on the shop television
local tv = h.workspace.House:FindFirstChild("ShopTv", true):FindFirstChild("CrumbsShow", true)
assert(tv.Bars.Visible and not tv.General.Visible)
game({ state = "line", text = "Who is flying in MY shop?", mood = "cross" })
h.step(1 / 60, 10)
assert(tv.General.Visible and tv.General.Face:FindFirstChildWhichIsA("Model", true), "his face")
h.step(1 / 60, 400)
assert(tv.Bars.Visible and not tv.General.Visible, "back to the bars")
ok()

-- the key: out, taken, dropped, brought
breaks("light2")
breaks("light3")
local tubes = {}
for _, d in h.workspace.House:FindFirstChild("ShopSign", true):GetDescendants() do
	if d.Name == "Tube" and d.Parent:GetAttribute("Lit") then
		table.insert(tubes, d)
	end
end
assert(#tubes > 10 and tubes[1].Material ~= Enum.Material.Neon, "the sign is dark")
local signLights, hatch = {}, h.workspace.House:FindFirstChild("ClawRoof", true)
for _, d in h.workspace.House:FindFirstChild("ShopSign", true):GetDescendants() do
	if d.Name == "SignLight" then
		table.insert(signLights, d)
	end
end
assert(#signLights == 3 and not signLights[1].Enabled, "three lights wait")
game({ state = "stepDone", step = 1, id = "lights", payoff = "sign", time = 3 })
h.step(1 / 60, 200)
for _, d in signLights do
	assert(d.Enabled, "and go on with the sign")
end
for _, letter in h.workspace.House:FindFirstChild("ShopSign", true):GetChildren() do
	if letter:GetAttribute("Letter") and not letter:GetAttribute("Lit") then
		assert(letter:FindFirstChild("Tube").Material ~= Enum.Material.Neon, "the W stays dead")
	end
end
-- light 2 lies in the claw machine, under the open hatch
local lens = h.workspace.House:FindFirstChild("Searchlight2", true):FindFirstChild("Head", true).CFrame.Position
local lid = hatch.PrimaryPart
assert(math.abs(lens.X + 80) < 8 and lens.Y > 24 and lens.Y < 50 and lens.Z > 57 and lens.Z < 93, `it stands on its head in there: {lens}`)
assert(math.abs(lid.CFrame.UpVector.Y) < 0.3, "the hatch hangs open")
assert(lid.CFrame.Position.Y < 70, "inwards")
for _, tube in tubes do
	assert(tube.Material == Enum.Material.Neon, "PUDDLE ICK TOYS")
end
-- General Rook in person
stands(Layout.Op.crumbs[1], "command post")
local calm = joint("armL")
game({ state = "line", text = "WHO is making that MESS?", mood = "cross" })
h.step(1 / 60, 40)
assert(joint("armL") < 80 and calm > 100, "a fist in front of him")
h.step(1 / 60, 400)
assert(joint("armL") > 100, "his hands behind his back again")
OpProps.gone(numberOf("turret1"))
h.step(1 / 60, 15)
local a1 = neck().Position
h.step(1 / 60, 2)
assert(neck().Position ~= a1, "he shakes")
h.step(1 / 60, 120)
op:SetAttribute("Step", 2)
op:SetAttribute("Item", "key")
op:SetAttribute("Items", 1)
op:SetAttribute("Carrier1", 0)
op:SetAttribute("Place1", Layout.Op.key[1])
op:SetAttribute("At", Layout.Op.key[1])
game({ state = "item", what = "out", i = 1, pos = Layout.Op.key[1] })
h.step(1 / 60, 10)
assert(rootOf("ShopKey").Position.Y > Layout.Op.key[1].Y + 25 and find("Parachute"), "it comes down on a parachute")
h.step(1 / 60, 200)
near(rootOf("ShopKey").Position, Layout.Op.key[1], 2, "it hangs where the server says")
assert(not find("Parachute"))
near(T.goals()[1], Layout.Op.key[1], 0.01, "a hand on the stick leans to it")
slots["1"]:SetAttribute("Alive", true)
slots["3"]:SetAttribute("Alive", true)
local at = V.new(0, 70, 60)
h.receive("Correct", CF.lookAt(at, at + V.zAxis), 40)
h.receive("Game", "Spawn", { slot = 1, cf = CF.lookAt(at, at + V.zAxis) })
h.receive("Game", "Spawn", { slot = 3, cf = CF.new(20, 60, 40) })
op:SetAttribute("Place1", nil)
op:SetAttribute("Carrier1", 3)
for i = 1, 90 do
	if i % 3 == 0 then
		put({ [3] = V.new(20, 60, 40 - i * 0.6) })
	end
	h.step(1 / 60)
	if i > 5 then
		local d = (rootOf("ShopKey").Position - ctx.RemotePlanes.pose(3).Position).Magnitude
		assert(d > 3 and d < 14, `on its string, {d} studs away`)
	end
end
assert(T.carrying(3) and not T.carrying(1) and OpProps.stats().strings == 1)
op:SetAttribute("Carrier1", 1)
h.step(1 / 60, 5)
assert(T.carrying(1))
near(T.goals()[1], Layout.Op.lock[1], 0.01, "home with it")
h.step(1 / 60, 60)
local to = (ctx.Pilot.cframe().Position - neck().Position) * V.new(1, 0, 1)
assert(neck().LookVector:Dot(to.Unit) > 0.95, "the General watches you")
local way = T.way(T.GOAL)
assert(typeof(way) == "Vector3", "the arrow finds a way")
op:SetAttribute("Carrier1", nil)
game({ state = "item", what = "brought", i = 1, slot = 1, pos = Layout.Op.lock[1] })
h.step(1 / 60, 5)
assert(not find("ShopKey") and OpProps.stats().strings == 0 and not T.carrying(1), "brought")
ok()

-- the fort: turrets warn and shoot, a broken one does not
local shutter = h.workspace.House:FindFirstChild("Shutter", true).PrimaryPart or h.workspace.House:FindFirstChild("Shutter", true):FindFirstChildWhichIsA("BasePart", true)
local before = shutter.CFrame.Position
op:SetAttribute("ShareKind", "hold")
op:SetAttribute("Share", 0.6)
h.step(1 / 60, 120)
local creeps = shutter.CFrame.Position.Y - before.Y
assert(creeps > 5 and creeps < 14, `it creeps up while it is guarded: {creeps}`)
assert(find("Sealed") and find("Sealed").Transparency == 1, "but nobody gets through yet")
game({ state = "stepDone", step = 2, id = "key", payoff = "shutter", time = 4 })
h.step(1 / 60)
assert(not find("Sealed"), "the way is free")
h.step(1 / 60, 120)
assert(shutter.CFrame.Position.Y > before.Y + 10 and shutter.CFrame.Position.Y < before.Y + 70, "the shutter rattles up")
h.step(1 / 60, 150)
near(shutter.CFrame.Position, before + Layout.Op.rise[1], 0.1, "all the way")
op:SetAttribute("Step", 3)
op:SetAttribute("ShareKind", "boss")
op:SetAttribute("Item", "")
up("turret1", "turret2", "turret3")
local turret = numberOf("turret2")
attack({ id = "cork", kind = "aimed", n = turret, pos = V.new(0, 70, 0), radius = 3, speed = 70 })
local live = ctx.Shots.stats().live
h.receive("Game", "Shot", { slot = 0, weapon = "cork", from = turret, origin = Layout.Op.turrets[2], dir = (V.new(46, 60, -100) - Layout.Op.turrets[2]).Unit, id = 501 })
h.step(1 / 60, 5)
assert(ctx.Shots.stats().live == live + 1, "its cork is drawn")
h.step(1 / 60, 200)
assert(OpProps.stats().attacks == 0 and OpProps.stats().rings == 0, "the mark is gone")
attack({ id = "cork", kind = "aimed", n = turret, pos = V.new(0, 70, 0) })
breaks("turret2")
h.step(1 / 60)
assert(OpProps.stats().attacks == 0, "called off with it")
local gone = h.workspace.House:FindFirstChild("FortTurret2", true).PrimaryPart
assert(gone.Transparency == 1)
breaks("turret1")
breaks("turret3")
up("gate")
armour("gate", "GateLeaf", "GateFurnace")
breaks("gate")
up("core")
armour("core", "CoreShell")
op:SetAttribute("Open", false)
h.step(1 / 60, 30)
assert(h.workspace.House:FindFirstChild("Heart", true).Material ~= Enum.Material.Neon, "its heart is dark behind the doors")
op:SetAttribute("Open", nil)
-- a chunk flies off, is gone again, and the next one uses the same parts
do
	local n = numberOf("core")
	local at = T.pose(n).Position
	local function flying()
		local list = {}
		for _, part in h.workspace:GetDescendants() do
			if part.Name == "Chunk" and part.ClassName == "Part" and part.CFrame.Position.Y < 4000 then
				table.insert(list, part)
			end
		end
		return list
	end
	local function all()
		local many = 0
		for _, part in h.workspace:GetDescendants() do
			many += if part.Name == "Chunk" and part.ClassName == "Part" then 1 else 0
		end
		return many
	end
	for _ = 1, 3 do
		game({ state = "chunk", n = n, pos = at, left = 0.5 })
		h.step(1 / 60, 20)
		local now = flying()
		assert(#now == 3 and (now[1].CFrame.Position - at).Magnitude > 5, "nothing flew off")
		h.step(1 / 60, 90)
		assert(#flying() == 0 and all() == 3, "chunks lie about")
	end
	game({ state = "chunk", n = n, pos = at, small = true })
	h.step(1 / 60, 10)
	assert(#flying() == 1 and flying()[1].Size.Magnitude < 5, "half its health: one small piece")
	h.step(1 / 60, 100)
	assert(#flying() == 0 and all() == 3)
	game({ state = "chunk", n = 9999, pos = at })
	game({ state = "chunk", n = n, pos = "there" })
	h.step(1 / 60)
	assert(#flying() == 0)
	ok()
end

-- Golden toys: seen where the server hid them, near you, until they are found
do
	local function seen()
		local n = 0
		for _, part in h.workspace:GetDescendants() do
			n += if part.Name == "GoldenToy" and part.CFrame.Position.Y < 4000 then 1 else 0
		end
		return n
	end
	local place = Layout.Op.golden[1]
	local function stand(away) -- the camera follows our plane, if we fly
		local to = place + V.new(0, 5, away)
		h.camera.CFrame = CF.lookAt(to, place)
		if ctx.Pilot.state then
			ctx.Pilot.state.position = to
		end
		h.step(1 / 60, 90)
		if ctx.Pilot.state then
			ctx.Pilot.state.position = to
		end
	end
	stand(60)
	op:SetAttribute("Golden", place)
	h.step(1 / 60, 5)
	assert(seen() == 5, "the golden toy is not to be seen")
	op:SetAttribute("Golden3", place + V.new(10, 0, 0))
	h.step(1 / 60, 5)
	assert(seen() == 10, "Gold Rush hides more")
	stand(900)
	h.step(1 / 60, 5)
	assert(seen() == 0, "too far")
	stand(60)
	op:SetAttribute("Golden", nil)
	op:SetAttribute("Golden3", nil)
	h.step(1 / 60, 5)
	assert(seen() == 0, "found, and still there")
	ok()
end

-- Tiny Planes: theirs are drawn half as big, propeller and all, and whole again without the twist. Turbo: your tank stays full
do
	local seat = slots:FindFirstChild("2")
	local at = h.camera.CFrame.Position + V.new(0, 0, -20)
	seat:SetAttribute("Alive", true)
	h.receive("Game", "Spawn", { slot = 2 })
	local function fly(steps)
		for _ = 1, steps do
			put({ [2] = at })
			h.step(1 / 60, 4)
		end
	end
	fly(20)
	local model = ctx.RemotePlanes.model(2)
	assert(model and ctx.RemotePlanes.pose(2), "no plane in slot 2")
	local function measure() -- how big it is, and how far its propeller sits from its middle
		local m = ctx.RemotePlanes.model(2)
		local hub = 0
		for _, d in m.PrimaryPart:GetChildren() do
			if d.ClassName == "Motor6D" and d:GetAttribute("Spin") and d.Name ~= "ToyKey" then
				hub = math.max(hub, d.C0.Position.Magnitude)
			end
		end
		return m.PrimaryPart.Size.Magnitude, hub
	end
	local big, hub = measure()
	assert(hub > 0)
	op:SetAttribute("Twist", "tiny")
	fly(10)
	local small, near = measure()
	assert(math.abs(small / big - 0.5) < 0.01, "not half: " .. small / big)
	assert(math.abs(near / hub - 0.5) < 0.01, "its propeller stayed behind: " .. near / hub)
	op:SetAttribute("Twist", "turbo")
	fly(10)
	local again, back = measure()
	assert(math.abs(again / big - 1) < 0.01 and math.abs(back / hub - 1) < 0.01, "still small")
	if ctx.Pilot.state then
		ctx.Pilot.state.boost = 0.2
		h.step(1 / 60, 2)
		assert(ctx.Pilot.state.boost > 0.95, "Turbo ran out")
	end
	op:SetAttribute("Twist", nil)
	seat:SetAttribute("Alive", false)
	h.receive("Game", "Down", { slot = 2 })
	h.step(1 / 60, 10)
	ok()
end
-- Mercy: wider to hit and more aim help here too, and gone with the next hit
do
	local n, target = numberOf("core")
	local B = h.require("Shared/Ballistics")
	op:SetAttribute("Mercy", 1.4)
	h.step(1 / 60, 3)
	assert(math.abs(target.grow - 1.4 * 16 / 14) < 1e-3, "the server hits it wider")
	local aim = T.aim(n)
	assert(aim == nil or aim.grow == 1.4)
	op:SetAttribute("Mercy", nil)
	h.step(1 / 60, 3)
	assert(math.abs(target.grow - 16 / 14) < 1e-3 and (aim == nil or aim.grow == nil), "it stays")
	local weapon = Combat.Weapons[Combat.Primary]
	local at = { position = V.new(0, 5000, -80), velocity = V.zero, radius = 8 }
	local nose = CF.Angles(0, math.rad(14), 0).LookVector
	local _, got = B.aim(V.new(0, 5000, 0), nose, { at }, weapon, { degrees = 12, strength = 0.92 })
	assert(got == nil, "14 degrees off is outside")
	at.grow = 1.4
	_, got = B.aim(V.new(0, 5000, 0), nose, { at }, weapon, { degrees = 12, strength = 0.92 })
	assert(got == at, "mercy reaches 16.8")
	ok()
end
attack({ id = "springs", kind = "ring", n = numberOf("core"), range = 90 })
for i = 1, 10 do
	h.receive("Game", "Shot", { slot = 0, weapon = "springs", from = numberOf("core"), origin = Layout.Op.core[1], dir = V.new(math.cos(i), 0, math.sin(i)), id = 510 + i })
end
h.step(1 / 60, 10)
ok()

stands(Layout.Op.crumbsFort[1], "balcony")
local balcony = neck().Position
breaks("core")
game({ state = "stepDone", step = 3, id = "fort", payoff = "ballpit", time = 7 })
h.step(1 / 60, 85)
local went = ((neck().Position - balcony) * V.new(1, 0, 1)).Magnitude
assert(went > 2 and went < 6, "he walks away, no faster than that")
assert(joint("armL") > 100 and joint("armR") > 100, "his hands behind his back")
assert(joint("head") > 40, "one look over his shoulder: it was his fort")
h.step(1 / 60, 86)
assert(not general(), "and is gone")
h.step(1 / 60, 59)
local post = Layout.Op.crumbs[1]
assert(((neck().Position - post) * V.new(1, 0, 1)).Magnitude < 1, "he watches the balls from his post")
assert(joint("legL") < 3 and joint("armL") > 100, "and does not move")
h.step(1 / 60, 220)
assert(not general(), "then the smoke has him")
local wall = h.workspace.House:FindFirstChild("FortShell", true):FindFirstChildWhichIsA("BasePart", true)
local shell, tallest = h.workspace.House:FindFirstChild("FortShell", true), 0
for _, d in shell:GetDescendants() do
	tallest = if d:IsA("BasePart") then math.max(tallest, d.CFrame.Position.Y) else tallest
end
local balls = 0
for _, d in h.workspace:GetDescendants() do
	if d:IsA("Part") and d.Shape.Name == "Ball" and d.Parent.Name ~= "PitNet" and d.Size.X > 5 and d.CFrame.Position.Y < 14 and d.CFrame.Position.Z > -60 then
		balls += 1
	end
end
assert(tallest < 30 and balls > 60, "its boxes lie about, the balls lie in the aisle")
assert(h.workspace.House:FindFirstChild("PitNet", true):FindFirstChildWhichIsA("BasePart", true).Transparency == 1, "the fort is down, the net has burst")
ok()

-- once more: everything stands again
state:SetAttribute("MatchId", "again")
op:SetAttribute("Step", 1)
for _, name in { "turret1", "turret2", "turret3", "gate", "core" } do
	health:SetAttribute(name, nil)
end
up("light1", "light2", "light3")
h.step(1 / 60, 5)
near(V.new(0, head.CFrame.Position.Y, 0), V.new(0, stood.Y, 0), 0.5, "stands")
near(shutter.CFrame.Position, before, 0.01, "shut again")
assert(lid.CFrame.UpVector.Y > 0.99 and tubes[1].Material ~= Enum.Material.Neon and not signLights[1].Enabled)
local w, _, t2 = spread()
assert(w == wide and t2 == tall and tower:GetChildren()[1].PrimaryPart.Transparency < 1, "the tower too")
-- and whoever flies into it bursts it
h.receive("Game", "Spawn", { slot = 3, cf = CF.new(46, 44, 70) })
for i = 1, 90 do
	if i % 3 == 0 then
		put({ [3] = V.new(46, 44, 70 - i) })
	end
	h.step(1 / 60)
end
assert(spread() > wide + 5, "flown through")
assert(gone.Transparency < 1 and T.up(numberOf("light1")))

-- 2. Rubber Duck -------------------------------------------------------------------------------------------------------------------
begin("rubberduck", "Bathroom")
h.camera.CFrame = CF.lookAt(Layout.Op.start[1], Layout.Op.duck[1])
up("bubble1", "bubble2", "bubble3", "boat1", "boat2", "boat3", "boat4")
assert(find("MotherDuck") and find("SoapBubble") and not find("Galleon"))
stands(Layout.Op.crumbs[1], "cistern")
-- her hat is where they are brought
near(rootOf("MotherDuckHat").Position, Layout.Op.duck[1], 26, "Mother Duck's hat")
local boat = numberOf("boat1")
local a = T.pose(boat).Position
h.step(1 / 60, 60)
assert((T.pose(boat).Position - a).Magnitude > 5 and T.aim(boat).velocity.Magnitude > 5, "boats sail")
near(T.model(boat).PrimaryPart.CFrame.Position, OpRules.at(Rules.byNumber[boat], time()), 1, "the boat you see is the boat you hit")
-- three pilots on one string
op:SetAttribute("Item", "pilot")
op:SetAttribute("Items", 3)
for i = 1, 3 do
	breaks("bubble" .. i)
	op:SetAttribute("Carrier" .. i, 3)
end
for i = 1, 60 do
	put({ [3] = V.new(20, 110, 40 - i * 0.6) })
	h.step(1 / 60)
end
assert(OpProps.stats().strings == 3, "all three hang behind him")
op:SetAttribute("Carrier2", 0)
op:SetAttribute("Place2", V.new(0, 90, 0))
h.step(1 / 60, 40)
assert(OpProps.stats().strings == 2, "one fell off")
for i = 1, 3 do
	op:SetAttribute("Carrier" .. i, nil)
	op:SetAttribute("Place" .. i, nil)
end
game({ state = "item", what = "brought", i = 1, slot = 3, pos = Layout.Op.duck[1] })
op:SetAttribute("Item", "")
op:SetAttribute("Step", 2)
h.step(1 / 60, 5)
for i = 1, 4 do
	breaks("boat" .. i)
end
assert(not find("boat"), "all popped")
-- the Soggy Biscuit
op:SetAttribute("Move", `0 8 {time()} 0`)
game({ state = "stepDone", step = 2, id = "boats", payoff = "galleon", time = 4 })
h.step(1 / 60, 10)
assert(rootOf("Galleon").Position.Y < Layout.Boss.path[1].Y - 20, "it comes up")
op:SetAttribute("Step", 3)
op:SetAttribute("Phase", 1)
h.step(1 / 60, 240)
up("cannon1", "cannon2", "cannon3")
local function onBoss(name, part, far)
	near(rootOf(name).Position, OpRules.boss(time()) * OpRules.Parts[part], far, name)
end
onBoss("Galleon", "Hull", 11)
near(T.pose(numberOf("cannon1")).Position, OpRules.boss(time()) * OpRules.Parts.Cannon1, 1, "the cannon")
attack({ id = "sponge", kind = "aimed", pos = V.new(50, 100, 0) })
h.receive("Game", "Shot", { slot = 0, weapon = "sponge", from = 0, origin = V.new(50, 100, 60), dir = V.new(0, 0, -1), id = 601 })
h.step(1 / 60, 10)
for i = 1, 3 do
	breaks("cannon" .. i)
end
up("mast")
armour("mast", "GalleonBoiler", "GalleonCoil")
local pole = rootOf("GalleonMast").UpVector
breaks("mast")
h.step(1 / 60, 120)
assert(rootOf("GalleonMast").UpVector:Dot(pole) < 0.2, "timber")
up("hull")
armour("hull", "GalleonLids", "GalleonEmbers")
breaks("hull")
game({ state = "finisher", payoff = "drain", at = (Layout.Op.ring or Layout.Op.chain)[1], seconds = 6 })
h.step(1 / 60, 60)
assert(find("Galleon"), "waits for the plug")
game({ state = "stepDone", step = 3, id = "galleon", payoff = "drain", time = 8 })
h.step(1 / 60, 240)
near(rootOf("Galleon").Position * V.new(1, 0, 1), Layout.Op.plug[1] * V.new(1, 0, 1), 34, "round the plug")
h.step(1 / 60, 180)
assert(not find("Galleon"), "glug")
ok()

-- 3. Big Bones ---------------------------------------------------------------------------------------------------------------------
begin("bigbones", "Museum")
h.camera.CFrame = CF.lookAt(Layout.Op.start[1], Layout.Op.egg[1])
up("glass")
near(rootOf("Rexy").Position, Layout.Op.sleep[1], 12, "Rexy sleeps")
near(rootOf("GoldenEgg").Position, Layout.Op.egg[1], 1, "the egg")
breaks("glass")
op:SetAttribute("Item", "egg")
op:SetAttribute("Items", 1)
op:SetAttribute("Carrier1", 0)
op:SetAttribute("Place1", Layout.Op.egg[1])
h.step(1 / 60, 5)
near(rootOf("GoldenEgg").Position, Layout.Op.egg[1], 3, "free")
op:SetAttribute("Place1", nil)
op:SetAttribute("Carrier1", nil)
op:SetAttribute("Item", "")
op:SetAttribute("ShareKind", "hold")
op:SetAttribute("Share", 0.1)
h.step(1 / 60, 60)
near(rootOf("GoldenEgg").Position, Layout.Op.crane[1], 2, "the egg waits in the basket")
op:SetAttribute("ShareKind", "")
op:SetAttribute("Step", 2)
up("alarm1", "alarm2", "alarm3", "alarm4")
for i = 1, 4 do
	breaks("alarm" .. i)
end
op:SetAttribute("Move", `0 11 {time()} 0`)
game({ state = "stepDone", step = 2, id = "alarms", payoff = "wake", time = 6 })
h.step(1 / 60, 200)
op:SetAttribute("Step", 3)
op:SetAttribute("Phase", 1)
up("collar1")
stands(Layout.Op.crumbs[1], "pulpit")
op:SetAttribute("State", "over") -- we lost: he turns round and goes, and has no reason to look back
h.step(1 / 60, 82)
assert(joint("armL") > 100 and joint("head") < 15 and (joint("legL") > 2 or joint("legR") > 2), "a slow walk")
h.step(1 / 60, 100)
assert(not general(), "gone")
op:SetAttribute("State", "fly")
local worstCollar = 0
for _ = 1, 40 do
	h.step(1 / 60, 7)
	local n = numberOf("collar1")
	worstCollar = math.max(worstCollar, (rootOf("RexyCollar").Position - T.pose(n).Position).Magnitude)
end
assert(worstCollar < 2.5, `the collar glows {worstCollar} studs from where it is hit`)
attack({ id = "stomp", kind = "stomp", pos = OpRules.boss(time()).Position, radius = 55, range = 55, high = 18 })
h.step(1 / 60, 60)
worst = math.max(worst, OpProps.stats().rings)
assert(OpProps.stats().rings > 0, "the wave runs out")
h.step(1 / 60, 200)
armour("collar1", "RexyPlates", "RexyCollarHot")
-- the tail: a fence round where it will be, and the last bones go far to the side
local function tip()
	local far = 0
	for _, m in find("OpModels"):GetChildren() do
		if m.Name == "RexyTail" then
			local x = rootOf("Rexy"):PointToObjectSpace(m.PrimaryPart.CFrame.Position).X
			far = if math.abs(x) > math.abs(far) then x else far
		end
	end
	return far
end
-- he sways as he goes, and that adds to the blow: always begin in the same moment of it (coming back through the middle)
local before, turns = tip(), 0
repeat
	local was = before
	h.step(1 / 60)
	before, turns = tip(), turns + 1
until (was > 0 and before <= 0) or turns > 1200
assert(turns <= 1200, "his tail hangs still")
attack({ id = "tail", kind = "sweep", pos = OpRules.boss(time()).Position, radius = 8, range = 66, low = 14, high = 62 })
worst = math.max(worst, OpProps.stats().rings)
h.step(1 / 60, 20)
local wound = tip()
assert(math.abs(wound) > 12, `he winds up: {wound}`)
h.step(1 / 60, 30)
assert(tip() * wound < 0 and math.abs(tip()) > 8, `and round it comes: {tip()}`)
h.step(1 / 60, 150)
assert(OpProps.stats().rings == 0)
breaks("collar1")
up("collar2")
op:SetAttribute("Phase", 2)
attack({ id = "bones", kind = "aimed", pos = V.new(0, 60, 60), count = 3 })
breaks("collar2")
up("collar3")
op:SetAttribute("Phase", 3)
h.step(1 / 60, 200)
local shut = rootOf("RexyJaw"):ToObjectSpace(rootOf("RexyHead")).LookVector.Y
attack({ id = "bite", kind = "bite", pos = V.new(0, 50, 60), radius = 14, range = 45 })
assert(math.abs(rootOf("RexyJaw"):ToObjectSpace(rootOf("RexyHead")).LookVector.Y - shut) > 0.2, "he opens wide")
-- a turn on the spot
op:SetAttribute("Move", `40 -14 {time()} 1`)
h.step(1 / 60, 40)
local pillar = 0
for _, d in h.workspace.House:FindFirstChild("TailPillar", true):GetDescendants() do
	pillar = if d:IsA("BasePart") then math.max(pillar, d.CFrame.Position.Y) else pillar
end
breaks("collar3")
game({ state = "stepDone", step = 3, id = "rexy", payoff = "gooddog", time = 7 })
h.step(1 / 60, 420)
assert(find("Rexy"), "sits")
local highest = 0
for _, d in h.workspace.House:FindFirstChild("TailPillar", true):GetDescendants() do
	highest = if d:IsA("BasePart") then math.max(highest, d.CFrame.Position.Y) else highest
end
assert(highest < pillar - 10, `the pillar lies: {highest} of {pillar}`)
ok()

-- he who comes late sees it as it is; nonsense does nothing; nothing stays behind
for _, junk in { {}, { state = 3 }, { state = "attack" }, { state = "attack", kind = "aimed", at = "x" }, { state = "item", what = "out", i = 9 }, { state = "attack", kind = "odd", at = time() + 1 } } do
	game(junk)
end
h.step(1 / 60, 200)
state:SetAttribute("MatchId", "late")
health:SetAttribute("collar1", 0)
health:SetAttribute("collar2", nil)
health:SetAttribute("collar3", nil)
up("collar2")
near(rootOf("RexyCollar").Position, T.pose(numberOf("collar2")).Position, 2.5, "awake at once")
assert(not T.up(numberOf("alarm1")) and h.workspace.House:FindFirstChild("Alarm1", true).PrimaryPart.Transparency == 1)
state:SetAttribute("Mode", "Battle")
builder.use("House")
h.step(1 / 60, 20)
local s = OpProps.stats()
assert(s.props == 0 and s.strings == 0 and s.attacks == 0 and not OpProps.on() and #find("OpModels"):GetChildren() == 0, "all put away")
ok()

-- LOCK: a shut boss dead ahead waits behind a plane further away; open, it is first again
do
	local Lock = h.require("Client/Controllers/Lock")
	local shut = true
	local boss, plane = { slot = 330, group = "op", position = V.new(0, 5000, -70), velocity = V.zero, radius = 12 }, { slot = 4, position = V.new(20, 5000, -110), velocity = V.zero, radius = 3 }
	Lock.init({
		Shots = stub({ targets = function()
			return { plane }
		end }),
		Things = stub({ targets = function()
			return { boss }
		end, shut = function()
			return shut
		end }),
		RemotePlanes = stub(),
		Input = stub(),
	})
	local s = { position = V.new(0, 5000, 0), yaw = 0, pitch = 0, speed = 40 }
	Lock.release()
	Lock.step(s, 1)
	assert(Lock.ready() == 4, "the plane first")
	shut = false
	Lock.step(s, 1)
	assert(Lock.ready() == 330, "now the boss")
end
print(`op props ok: at most {worst} ring parts at once, collar within {string.format("%.1f", worstCollar)} studs`)
