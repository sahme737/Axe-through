--!nocheck
-- What can be shot and is not a plane, on the client: drawn in the real house from MatchState, shot at, locked, lined up with.
-- And: whoever only holds FIRE flies into nothing. The server here is a fake; tests/lock and tests/client_flight use the real one.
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
h.require("Server/Services/HouseBuilder").init({})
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
local T, P, S, Lock, In = ctx.Things, ctx.Pilot, ctx.Shots, ctx.Lock, ctx.Input
local function game(...)
	h.receive("Game", ...)
end
local function id(name)
	for _, t in Rules.list do
		if t.id == name then
			return t.n, t
		end
	end
	error("no target " .. name)
end
local function fly(from, at)
	slots:FindFirstChild("1"):SetAttribute("Alive", true)
	local cf = CF.lookAt(from, at)
	h.receive("Correct", cf, 40)
	game("Spawn", { slot = 1, cf = cf })
end
local function ok()
	assert(#h.errors == 0, h.errors[1])
end
local function hold(fire)
	In.setTouch(V2.zero, fire, false, false, 0)
end
local function put(n, position, yaw)
	h.receive("Snapshot", h.require("Shared/Snapshot").packAll(h.epoch + h.now, { { slot = n, position = position, yaw = yaw or 0, pitch = 0, lean = 0, speed = 40, boosting = false, rolling = false, firing = false } }))
end

local Collide = h.require("Shared/Collide")
local function clearSpot(target, far) -- open air with a free line to it
	for tilt = 0.45, 0.9, 0.15 do
		for k = 0, 11 do
			local way = V.new(math.cos(k * math.pi / 6) * math.cos(tilt), math.sin(tilt), math.sin(k * math.pi / 6) * math.cos(tilt))
			if not Collide.cast(target.position + way * far, -way * (far - 14), 5) then
				return target.position + way * far
			end
		end
	end
	error("no clear line to " .. target.id)
end

-- 1. Everything is there, on its feet, once
fly(V.new(-100, 80, 0), V.new(-300, 80, 0))
h.step(1 / 60, 90)
ok()
local props = 0
for _, target in Rules.list do
	if target.group == "job" then
		assert(not T.up(target.n) and not T.model(target.n), "no job yet")
		continue
	end
	local model = T.model(target.n)
	if not model then
		props += 1
		assert(target.group == "smash", target.id .. " is not drawn")
	elseif model.Parent and target.group ~= "base" and target.kind ~= "blimp" then
		local info = ToyModel.Kinds[target.kind]
		local scale = if Missions.Toys[target.kind] then Missions.Toys[target.kind].scale else 1
		local at = model.PrimaryPart.CFrame.Position
		local feet, middle = at.Y - (info.size.Y / 2 - info.center.Y) * scale, at.Y + info.center.Y * scale
		assert(math.abs(middle - target.position.Y) < 6, `{target.id}: drawn round {middle}, hit round {target.position.Y}`)
		local below = h.require("Shared/Collide").cast(V.new(target.position.X, feet + 3, target.position.Z), V.new(0, -4, 0), 0)
		assert(below, target.id .. " stands on nothing")
	end
	assert(T.up(target.n) and T.pose(target.n), target.id)
end
assert(props == 9, `{props} things are furniture`)
assert(T.team(101) == 1 and T.team(102) == 2 and T.team(id("Kitchen_gun1")) == 1 and T.team(id("Living_tank1")) == 2 and T.team(id("Hallway_blimp")) == 0, "sides")
for _, a in T.targets() do
	assert(a.slot ~= 101 and T.team(a.slot) ~= 1, "aims at its own side")
end
assert(T.stats().shown > 10 and T.stats().built == T.stats().things - props - 10, "built once each")

-- 2. Lanes run by the server's clock; guns turn to who they shoot at
local n = id("Kitchen_tank1")
local a = T.pose(n).Position
h.step(1 / 60, 60)
local moved = (T.pose(n).Position - a).Magnitude
assert(moved > 5 and moved <= 8.1, `the tank drove {moved}`)
assert((T.model(n).PrimaryPart.CFrame.Position - T.pose(n).Position).Magnitude < 9, "the model goes with it")
do
	local gun, target = id("Kitchen_gun1")
	local model = T.model(gun)
	local function looks()
		local barrel = model:FindFirstChild("Turret"):FindFirstChildWhichIsA("Motor6D") or model.PrimaryPart:FindFirstChild("Turret")
		return barrel and model.PrimaryPart:FindFirstChild("Turret").C0
	end
	slots:FindFirstChild("2"):SetAttribute("Alive", true)
	local foe = target.position + V.new(0, 20, 60)
	game("Spawn", { slot = 2, cf = CF.new(foe) })
	for _ = 1, 40 do
		put(2, foe)
		h.step(1 / 60, 3)
	end
	local one = looks()
	foe = target.position + V.new(60, 20, 0)
	for _ = 1, 60 do
		put(2, foe)
		h.step(1 / 60, 3)
	end
	local two = looks()
	local _, turned = (one:Inverse() * two):ToAxisAngle()
	assert(math.abs(turned) > 1.2, `the gun turned {turned}`)
	-- its cork flies, team colours apart, and ends without a word when the match does
	game("Shot", { slot = 0, weapon = "cork", from = gun, origin = target.position + V.new(6, 2, 0), dir = V.xAxis, id = 900 })
	h.step(1 / 60, 3)
	assert(S.stats().live == 1, "a cork")
	h.step(1 / 60, 120)
	assert(S.stats().live == 0, "is spent")
	slots:FindFirstChild("2"):SetAttribute("Alive", false)
	game("Down", { slot = 2, by = 0, weapon = "cork", pos = foe, vel = V.zero })
	h.step(1 / 60, 5)
	ok()
end

-- 3. Breaking and coming back, for toys and for furniture
do
	local toy = id("Kitchen_cereal")
	health:SetAttribute("Kitchen_cereal", 0)
	game("TargetDown", { n = toy, by = 1, how = "shot", pos = V.zero })
	h.step(1 / 60)
	local times, last = count("thingDown")
	assert(times == 1 and last[1] == toy and last[2].id == "Kitchen_cereal" and typeof(last[3]) == "CFrame" and last[4] == 1 and last[5] == "shot", "Effects is told once")
	assert(not T.up(toy) and T.model(toy).Parent == nil and T.pose(toy) == nil and T.aim(toy) == nil, "gone")
	h.step(1 / 60, 120)
	assert(not T.up(toy) and count("thingDown") == 1)
	health:SetAttribute("Kitchen_cereal", 4)
	h.step(1 / 60, 60)
	assert(T.up(toy) and T.model(toy).Parent, "back")
	-- the news first, the attribute late: it does not flicker
	game("TargetDown", { n = toy, by = 1, how = "ram", pos = V.zero })
	h.step(1 / 60, 20)
	assert(not T.up(toy), "flickers")
	health:SetAttribute("Kitchen_cereal", 0)
	h.step(1 / 60, 30)
	health:SetAttribute("Kitchen_cereal", 4)

	local lamp = id("Living_lamp")
	local model
	for _, d in h.workspace.House:GetDescendants() do
		if d:GetAttribute("Smash") == "Living_lamp" then
			model = d
		end
	end
	local function shown()
		local parts, lights = 0, 0
		for _, d in model:GetDescendants() do
			parts += if d:IsA("BasePart") and d.Transparency < 1 then 1 else 0
			lights += if d:IsA("Light") and d.Enabled then 1 else 0
		end
		return parts, lights
	end
	local parts, lights = shown()
	assert(parts > 3 and lights >= 1, "a lamp that shines")
	health:SetAttribute("Living_lamp", 0)
	h.step(1 / 60, 90) -- only the attribute: the message was lost
	assert(shown() == 0 and select(2, shown()) == 0 and not T.up(lamp), "broken lamps are dark")
	health:SetAttribute("Living_lamp", 4)
	h.step(1 / 60, 90)
	local p2, l2 = shown()
	assert(p2 == parts and l2 == lights, "and whole again")
	ok()
end

-- 4. The base falls apart in steps; sides swap
do
	local before = count("baseStage")
	for i, share in { 0.9, 0.74, 0.49, 0.2 } do
		state:SetAttribute("BlueBase", share)
		h.step(1 / 60, 15)
		assert(T.model(102):GetAttribute("Stage") == i - 1, `stage {T.model(102):GetAttribute("Stage")} at {share}`)
	end
	assert(count("baseStage") == before + 3, "one call per step")
	game("PowerUp", { slot = 1, power = 5 })
	assert(count("powerUp") == 1)
	local a0 = T.pose(102).Position
	state:SetAttribute("BlueBase", 1)
	state:SetAttribute("RedHome", "Living")
	state:SetAttribute("BlueHome", "Kitchen")
	h.step(1 / 60, 90)
	assert(T.pose(102).Position.X < 0 and a0.X > 0 and T.team(id("Kitchen_gun1")) == 2, "homes swap")
	assert(T.model(102):GetAttribute("Stage") == 0, "whole again")
	assert(count("baseStage") == before + 3, "being mended is no news")
	state:SetAttribute("RedHome", "Kitchen")
	state:SetAttribute("BlueHome", "Living")
	h.step(1 / 60, 90)
	ok()
end

-- 5. Batteries: pooled, taken, gone
do
	for round = 1, 6 do
		for i = 1, 8 do
			game("Drop", { id = round * 10 + i, pos = V.new(-100 - i, 80, 0), batteries = 3, floor = 80, team = 0 })
		end
		h.step(1 / 60, 30)
		assert(T.stats().bundles == 8)
		for i = 1, 8 do
			game("DropTaken", { id = round * 10 + i, slot = if i % 2 == 0 then 1 else 0 })
		end
		h.step(1 / 60, 30)
		assert(T.stats().bundles == 0 and T.stats().idle == T.stats().units, "given back")
	end
	assert(T.stats().units <= 24, "the pool grows")
	game("Drop", { id = 1, pos = V.new(0, 60, 0), parts = 5 }) -- not ours
	game("Drop", { id = 2, pos = "x", batteries = 2 })
	game("Drop", { batteries = 2 })
	h.step(1 / 60, 2)
	assert(T.stats().bundles == 0)
	ok()
end

-- 6. Far things are not drawn; Low draws fewer
do
	fly(V.new(-250, 90, 0), V.new(-330, 90, 0))
	h.step(1 / 60, 40)
	local high = T.stats().shown
	quality = "Low"
	for _, fn in changed do
		fn("Low")
	end
	fly(V.new(-250, 90, 0), V.new(-330, 90, 0))
	h.step(1 / 60, 90)
	assert(T.stats().shown < high, `{T.stats().shown} of {high} on Low`)
	quality = "Medium"
	for _, fn in changed do
		fn("Medium")
	end
	ok()
end

-- 7. Tracers end on things, hits come with them, own things let them through
local answered = #h.sent
local serial = 1000
h.onStep = function() -- the fake server names every shot 80 ms later
	for i = answered + 1, #h.sent do
		local m = h.sent[i]
		if m.name == "Fire" then
			serial += 1
			local mine = serial
			h.env.task.delay(0.08, function()
				game("Shot", { slot = 1, weapon = "pellet", origin = m.args[1], dir = m.args[2], id = mine })
			end)
		end
	end
	answered = #h.sent
end
do
	settings.LineUp = false
	local gun, target = id("Living_gun1")
	fly(clearSpot(target, 80), target.position)
	h.step(1 / 60, 2)
	table.clear(calls)
	hold(true)
	h.step(1 / 60, 30)
	hold(false)
	h.step(1 / 60, 60)
	local hits, near = 0, 0
	for _, c in calls do
		if c.name == "impact" then
			hits += 1
			near += if (c[2] - target.position).Magnitude < target.radius + 3 and c[5] then 1 else 0
		end
	end
	assert(near >= 2, `{near} of {hits} pellets end on the toy`)
	game("TargetHit", { n = gun, damage = 14, pos = target.position, shot = 1 })
	local _, last = count("hud")
	assert(last and last[1] == gun and last[2] == 14 and last[3] == 14 and count("thingHit") == 1, "the hit is shown")
	-- held back while its tracer flies
	fly(clearSpot(target, 80), target.position)
	h.step(1 / 60, 30)
	hold(true)
	h.step(1 / 60)
	hold(false)
	h.step(1 / 60, 7)
	local had = count("hud")
	game("TargetHit", { n = gun, damage = 7, pos = target.position, shot = serial })
	assert(count("hud") == had, "waits for the tracer")
	h.step(1 / 60, 30)
	assert(count("hud") == had + 1, "and comes with it")
	settings.LineUp = nil
	ok()
end

-- 8. LOCK: a plane that fights you beats a toy, a toy beats the base, smashables never; close by it lets go
local function lockAll()
	local seen = {}
	Lock.release()
	for _ = 1, 8 do
		h.step(1 / 60, 8)
		In.lock()
		h.step(1 / 60, 2)
		if Lock.slot == 0 or table.find(seen, Lock.slot) then
			break
		end
		table.insert(seen, Lock.slot)
	end
	Lock.release()
	return seen
end
do
	local base = Rules.byNumber[102].position
	local from = base + V.new(0, 28, -100)
	fly(from, base)
	slots:FindFirstChild("2"):SetAttribute("Alive", true)
	game("Spawn", { slot = 2, cf = CF.new(from + V.new(24, 0, 80)) })
	for _ = 1, 6 do
		put(2, from + V.new(24, 0, 80))
		h.step(1 / 60, 2)
	end
	fly(from, base)
	h.step(1 / 60, 8)
	assert(Lock.ready() == 2, `LOCK offers {Lock.ready()} with a plane in front`)
	slots:FindFirstChild("2"):SetAttribute("Alive", false)
	game("Down", { slot = 2, by = 1, weapon = "pellet", pos = from, vel = V.zero })
	fly(from, base)
	h.step(1 / 60, 8)
	local seen = lockAll()
	assert(#seen >= 1 and table.find(seen, 102), "the base can be locked")
	for _, k in seen do
		assert(k == 102 or Rules.byNumber[k].group == "toy", "locks furniture")
	end
	-- hold on to it and fly at it: lets go in time
	fly(from, base)
	h.step(1 / 60, 8)
	for _ = 1, 4 do
		if Lock.slot ~= 102 then
			In.lock()
			h.step(1 / 60, 2)
		end
	end
	assert(Lock.slot == 102)
	local closest = math.huge
	for _ = 1, 240 do
		h.step(1 / 60)
		if Lock.slot == 102 then
			closest = math.min(closest, (T.aim(102).position - P.state.position).Magnitude)
		end
	end
	assert(Lock.slot ~= 102 and closest >= Missions.Controls.lockLetGo.base - 1.5, `held on down to {closest}`)
	ok()
end

-- 9. AutoFire: only when locked and near; never the missile; your own switch wins
do
	local gun, target = id("Living_gun1")
	local from = clearSpot(target, 100)
	local function run(on)
		settings.AutoFire = on
		Lock.release()
		slots:FindFirstChild("1"):SetAttribute("Special", "rocket")
		slots:FindFirstChild("1"):SetAttribute("SpecialAmmo", 1)
		fly(from, target.position)
		hold(false)
		h.step(1 / 60, 8)
		local before = #h.sent
		local shots = 0
		h.step(1 / 60, 15)
		for i = before + 1, #h.sent do
			assert(h.sent[i].name ~= "Fire", "fires without a lock")
		end
		In.lock()
		h.step(1 / 60, 30)
		assert(Lock.slot > 100, "locked")
		for i = before + 1, #h.sent do
			shots += if h.sent[i].name == "Fire" then 1 else 0
			assert(h.sent[i].name ~= "Special", "never missiles")
		end
		return shots
	end
	assert(run(nil) >= 2, "on by itself on a phone")
	assert(run(false) == 0, "off is off")
	local kind = In.kind
	uis.InputBegan:Fire({ KeyCode = Enum.KeyCode.W, UserInputType = Enum.UserInputType.Keyboard }, false)
	uis.InputEnded:Fire({ KeyCode = Enum.KeyCode.W, UserInputType = Enum.UserInputType.Keyboard }, false)
	assert(In.kind() ~= "touch")
	assert(not In.auto(), "a mouse pulls its own trigger")
	uis.InputBegan:Fire({ UserInputType = Enum.UserInputType.Touch, KeyCode = Enum.KeyCode.Unknown }, false)
	assert(kind() == "touch")
	settings.AutoFire = nil
	slots:FindFirstChild("1"):SetAttribute("Special", "")
	Lock.release()
	ok()
end

-- 10. Only FIRE, hands off the stick: it leans to toys and the base, hits them, and never flies into anything
local Flight = h.require("Shared/Flight")
do
	-- 12 degrees beside the only toy there is
	local gun, target = id("Living_gun1")
	for _, t in Rules.list do
		health:SetAttribute(t.id, if t.group == "job" then nil elseif t == target then 4 else 0)
	end
	h.step(1 / 60, 90)
	local from = clearSpot(target, 100)
	local side = (target.position - from):Cross(V.yAxis).Unit
	fly(from, target.position + side * 23)
	table.clear(calls)
	local best = 180
	hold(true)
	for _ = 1, 110 do
		h.step(1 / 60)
		local s = P.state
		best = math.min(best, Ballistics.angle(Flight.look(s), target.position - s.position))
	end
	assert(best < 6, `came to {best} degrees of the toy`)
	local on = 0
	for _, c in calls do
		on += if c.name == "impact" and (c[2] - target.position).Magnitude < target.radius + 3 then 1 else 0
	end
	assert(on >= 3, `only {on} pellets on the toy`)

	for _, t in Rules.list do
		health:SetAttribute(t.id, if t.group == "job" then nil else 4)
	end
	h.step(1 / 60, 90)

	-- from everywhere, one life of 12 s each; a bump is a contact the server would count
	local rng = h.env.Random.new(4)
	local runs, hard, soft, seconds, baseHits, worst = 0, 0, 0, 0, 0, 0
	local passes, landed = 0, 0
	local old = Flight.step
	Flight.step = function(...)
		local contact = old(...)
		if contact then
			soft += 1
			hard += if contact.hard then 1 else 0
			worst = math.max(worst, contact.speed)
		end
		return contact
	end
	-- straight at their base from eight sides: it is hit, and never touched
	for k = 0, 7 do
		local base = Rules.byNumber[102].position
		local from = base + V.new(math.cos(k * math.pi / 4) * 110, 30, math.sin(k * math.pi / 4) * 110)
		if not Collide.cast(from, V.new(0, -8, 0), 6) and not Collide.cast(from, (base - from) * 0.75, 4) then
			fly(from, base)
			table.clear(calls)
			hold(true)
			local before = hard
			h.step(1 / 60, 240)
			local on = 0
			for _, c in calls do
				on += if c.name == "impact" and Rules.distance(Rules.byNumber[102], c[2], 0) < 3 then 1 else 0
			end
			passes += 1
			landed += on
			assert(hard == before, `flew into the base from side {k}`)
		end
	end
	print(`{passes} passes at the base, {landed / passes // 1} pellets each`)
	assert(passes >= 2 and landed / passes >= 5, "hardly hits the base")
	soft = 0
	table.clear(calls)
	while runs < 30 do
		local room = Layout.Rooms[rng:NextInteger(1, #Layout.Rooms)]
		local at = V.new(rng:NextNumber(room.min.X + 25, room.max.X - 25), rng:NextNumber(45, 100), rng:NextNumber(room.min.Z + 25, room.max.Z - 25))
		do
			local clear = true
			for _, way in { V.xAxis, -V.xAxis, V.yAxis, -V.yAxis, V.zAxis, -V.zAxis } do
				clear = clear and not Collide.cast(at, way * 14, 3)
			end
			if clear then
				local yaw = rng:NextNumber(0, 6.28)
				local dir = V.new(math.sin(yaw), 0, math.cos(yaw))
				if Collide.cast(at, dir * 40, 3) == nil then
					runs += 1
					fly(at, at + dir)
					hold(true)
					h.step(1 / 60, 720)
					seconds += 12
				end
			end
		end
	end
	Flight.step = old
	for _, c in calls do
		baseHits += if c.name == "impact" and Rules.distance(Rules.byNumber[102], c[2], 0) < 3 then 1 else 0
	end
	print(`only FIRE: {runs} flights, {seconds} s: {soft} touches, {hard} hard, worst {worst // 1} studs/s; {baseHits} pellets on the base`)
	assert(hard <= 6, "flies into things while only firing")
	ok()

	-- your own stick wins: you may crash if you want to
	fly(V.new(200, 60, -40), V.new(200, 60, 100))
	In.setTouch(V2.new(0, -1), false, false, false, 0)
	h.step(1 / 60, 60)
	assert(P.state.pitch < -0.4, "a player who dives, dives")
	hold(false)
end

-- 11. The way to their base: doorway, doorway, base; one at a time, never back and forth
do
	local names, last = {}, nil
	fly(V.new(-250, 75, -20), V.new(-100, 75, -20))
	h.step(1 / 60, 30)
	local flips = 0
	for x = -250, 110, 2 do -- a wobbling line through the door and the arch
		local z = if x < -62 then 34 * math.clamp((x + 250) / 150, 0, 1) + 3 * math.sin(x) else math.max(0, 34 - (x + 62) * 0.4)
		h.receive("Correct", CF.lookAt(V.new(x, 66, z), V.new(x + 10, 66, z)), 40)
		h.step(1 / 60, 4)
		local to = T.way(102)
		assert(to and to.X >= P.state.position.X - 8, "points back")
		local name = if to.X < 0 then "door" elseif to.X < 150 then "arch" else "base"
		if name ~= last then
			table.insert(names, name)
			last = name
		end
	end
	assert(names[1] == "door" and names[#names] == "base" and #names <= 3, table.concat(names, " "))
	assert(T.way(999) == nil)
	local gun, target = id("Kitchen_gun1")
	fly(V.new(-250, 90, 40), V.new(-100, 90, 40))
	h.step(1 / 60, 20)
	assert(T.way(gun) and (T.way(gun) - target.position).Magnitude < 1, "in the same room: the thing itself")
	ok()
end

-- 11. Team jobs, one after the other, from MatchState.Job alone
do
	for _, t in Rules.list do -- nothing else about
		health:SetAttribute(t.id, if t.group == "job" then nil else 0)
	end
	h.step(1 / 60, 90)
	local job = state.Job
	local ends = {}
	ctx.Effects.jobEnd = function(...)
		table.insert(ends, { ... })
	end
	local function start(kind, owner, after)
		for name in job:GetAttributes() do
			job:SetAttribute(name, nil)
		end
		for name, v in { Kind = kind, State = "on", Owner = owner, StartsAt = h.epoch + h.now - (after or 0), EndsAt = h.epoch + h.now + 40, Share = 1, Carrier1 = 0, Carrier2 = 0, Red = 0, Blue = 0 } do
			job:SetAttribute(name, v)
		end
		game("Job", { kind = kind, state = "start", owner = owner })
	end
	local function finish(winner, owner)
		local kind = job:GetAttribute("Kind")
		job:SetAttribute("Kind", "")
		job:SetAttribute("State", "")
		game("Job", { kind = kind, state = "end", winner = winner, owner = owner })
		h.step(1 / 60, 20)
		return ends[#ends]
	end
	local function find(name)
		return h.workspace.Things:FindFirstChild("Job_" .. name)
	end
	local function at(name)
		return find(name).PrimaryPart.CFrame.Position
	end
	local function aims(k)
		for _, t in T.targets() do
			if t.slot == k then
				return t
			end
		end
		return nil
	end
	fly(V.new(-100, 80, 40), V.new(100, 80, 40))

	-- bomber: theirs is a target and moves, ours is not
	start("bomber", 2, 5)
	h.step(1 / 60, 40)
	local one, aim = at("bomber"), aims(201)
	assert(aim and aim.group == "job" and aim.velocity.Magnitude > 3, "their bomber is a moving target")
	h.step(1 / 60, 30)
	assert((at("bomber") - one).Magnitude > 2, "it flies")
	assert((T.pose(201).Position - at("bomber")).Magnitude < 4)
	table.clear(calls)
	game("TargetDown", { n = 201, by = 1, how = "shot", pos = V.zero })
	h.step(1 / 60, 90)
	assert(count("thingDown") == 1 and not find("bomber") and not T.up(201), "popped, and stays so before the attributes say it")
	local e = finish(1, 2)
	assert(e[1] == "bomber" and e[2] == 1 and typeof(e[3]) == "Vector3" and e[4] == nil, "a stopped attack touches no base")
	start("bomber", 1, 5)
	h.step(1 / 60, 40)
	assert(find("bomber") and T.up(201) and not aims(201), "never your own")
	e = finish(1, 1)
	assert(e[4] == Rules.byNumber[102].position, "it hits their base")
	assert(ctx.Things.stats().jobs == 0, "all cleared away")

	-- plan: one over each base, carried under the plane, dropped, brought home
	start("plan", 0)
	h.step(1 / 60, 40)
	assert((at("plan1") - Rules.spot(2).plan).Magnitude < 3 and (at("plan2") - Rules.spot(1).plan).Magnitude < 3, "one over each")
	assert((T.goals()[1] - Rules.spot(2).plan).Magnitude < 1, "fetch theirs")
	job:SetAttribute("Carrier1", 1)
	In.setTouch(V2.zero, false, true, false, 0)
	h.step(1 / 60, 30)
	local under = P.cframe().Position - at("plan1")
	assert(under.Y > 3 and under.Magnitude < 14, `hangs {under} under the plane`)
	assert(T.carrying(1) and not P.state.boosting, "no boost with your hands full")
	local home = Rules.byNumber[101].position
	assert(#T.goals() == 1 and (T.goals()[1] - home).Magnitude < 40, "home with it")
	fly(home + V.new(100, 45, 25), home + V.new(0, 30, -8)) -- a little off: it leans home by itself
	hold(false)
	local near = math.huge
	for _ = 1, 200 do
		h.step(1 / 60)
		near = math.min(near, (P.state.position - home).Magnitude)
	end
	assert(near < 13 + Missions.JobRules.homeRange, `came within {near} of home`)
	job:SetAttribute("Carrier1", 0)
	job:SetAttribute("At1", V.new(-20, 70, 0))
	h.step(1 / 60, 10)
	assert((at("plan1") - V.new(-20, 70, 0)).Magnitude < 3, "hangs where it fell")
	-- an enemy with ours is what LOCK wants most
	fly(V.new(-270, 90, 10), V.new(-100, 90, 10))
	for n, z in { [2] = 14, [4] = 2 } do
		slots:FindFirstChild(tostring(n)):SetAttribute("Alive", true)
		game("Spawn", { slot = n, cf = CF.new(-200, 90, z) })
	end
	job:SetAttribute("Carrier2", 4)
	for _ = 1, 8 do
		h.receive("Snapshot", h.require("Shared/Snapshot").packAll(h.epoch + h.now, {
			{ slot = 2, position = V.new(-215, 90, 14), yaw = 0, pitch = 0, lean = 0, speed = 40, boosting = false, rolling = false, firing = false },
			{ slot = 4, position = V.new(-195, 90, 2), yaw = 0, pitch = 0, lean = 0, speed = 40, boosting = false, rolling = false, firing = false },
		}))
		h.step(1 / 60, 2)
	end
	assert(Lock.ready() == 4, `LOCK offers {Lock.ready()}, not the thief`)
	job:SetAttribute("Carrier2", 0)
	for _, n in { 2, 4 } do
		slots:FindFirstChild(tostring(n)):SetAttribute("Alive", false)
		game("Down", { slot = n, by = 1, weapon = "pellet", pos = V.zero, vel = V.zero })
	end
	e = finish(1, 0)
	assert(e[1] == "plan" and e[4] == Rules.byNumber[102].position)

	-- jar, then the pilot: he mends the winner's base
	fly(V.new(-100, 80, 40), V.new(100, 80, 40))
	start("jar", 0)
	h.step(1 / 60, 40)
	assert(find("jar") and T.aim(203) and not find("pilot") and #T.goals() == 0)
	job:SetAttribute("Share", 0)
	h.step(1 / 60, 10)
	assert(not find("jar") and find("pilot") and not T.up(203) and #T.goals() == 1, "out he comes")
	job:SetAttribute("Carrier1", 1)
	h.step(1 / 60, 10)
	assert((at("pilot") - P.cframe().Position).Magnitude < 16)
	e = finish(1, 0)
	assert(e[4] == Rules.byNumber[101].position, "mends")

	-- boats
	start("boats", 0, 3)
	h.step(1 / 60, 40)
	local swims = 0
	for i = 1, 7 do
		swims += if find("boat" .. i) and T.up(210 + i) then 1 else 0
	end
	assert(find("pool") and swims == 7, `{swims} boats`)
	game("TargetDown", { n = 213, by = 1, how = "shot", pos = V.zero })
	h.step(1 / 60, 120)
	assert(not find("boat3") and not T.up(213) and find("boat4"), "one is popped")
	finish(0, 0)
	start("boats", 0, 3)
	h.step(1 / 60, 40)
	assert(find("boat3"), "a new job has all of them")
	e = finish(0, 0)
	assert(e[2] == 0 and e[4] == nil)

	-- toaster: on its feet, slices in the air also after it stopped
	start("toaster", 2, 5)
	h.step(1 / 60, 30)
	local toaster = at("toaster")
	assert((toaster - Rules.spot(2).toaster).Magnitude < 14 and aims(202), "at its owner's")
	assert(Collide.cast(toaster + V.new(0, 3, 0), V.new(0, -8, 0), 0), "stands on something")
	h.step(1 / 60, 150) -- the first is on its way
	assert(not find("slice1"), "the flying toast is drawn by Effects")
	job:SetAttribute("Share", 0)
	job:SetAttribute("EndsAt", job:GetAttribute("StartsAt") + 10)
	h.step(1 / 60, 5)
	assert(not find("toaster"))
	finish(1, 2)

	-- train: whoever has the firework
	start("train", 0)
	for name, v in { Active = true, HasPrize = true, StartedAt = h.epoch + h.now - 3 } do
		state.Train:SetAttribute(name, v)
	end
	h.step(1 / 60, 10)
	local ride = h.require("Shared/TrainPath").prize(h.epoch + h.now - state.Train:GetAttribute("StartedAt"))
	assert(#T.goals() == 1 and (T.goals()[1] - ride).Magnitude < 25 and not find("firework1"), "it rides on the train")
	state.Train:SetAttribute("HasPrize", false)
	assert(#T.goals() == 0, "the prize is gone")
	job:SetAttribute("Carrier1", 1)
	h.step(1 / 60, 10)
	assert(find("firework1") and (T.goals()[1] - Rules.byNumber[102].position).Magnitude < 40, "to their base with it")
	e = finish(1, 0)
	assert(e[1] == "train" and e[4] == Rules.byNumber[102].position)
	for _, junk in { {}, { state = "end" }, { state = "end", kind = "x" }, { state = "taken", slot = "a" } } do
		game("Job", junk)
	end
	-- Effects moves the forts for a moment: no new stage until it is done
	h.step(1 / 60, 180)
	finish(1, 0)
	state:SetAttribute("BlueBase", 0.7)
	h.step(1 / 60, 60)
	assert(T.model(102):GetAttribute("Stage") == 0, "waits")
	h.step(1 / 60, 150)
	assert(T.model(102):GetAttribute("Stage") == 1, "then falls")
	state:SetAttribute("BlueBase", 1)
	start("bomber", 0) -- nonsense from nowhere
	h.step(1 / 60, 5)
	start("nothing", 1)
	h.step(1 / 60, 5)
	finish(0, 0)
	assert(ctx.Things.stats().jobs == 0)
	for _, t in Rules.list do
		health:SetAttribute(t.id, if t.group == "job" then nil else 4)
	end
	h.step(1 / 60, 90)
	ok()
end

-- 12. A knock-out: the losers watch their base go, the winners fly on; next match all is as before
do
	fly(V.new(-100, 80, 0), V.new(100, 80, 0))
	h.step(1 / 60, 10)
	game("BaseDown", { team = 2, by = 1, how = "shot" })
	state:SetAttribute("BlueBase", 0)
	state:SetAttribute("Phase", "Results")
	game("Phase", { phase = "Results" })
	game("Results", { winner = 1, mvp = 1, ko = true })
	h.step(1 / 60, 10)
	assert(not P.over() and ctx.CameraRig.mode() == "fly" and not T.up(102), "winners fly on")
	state:SetAttribute("Phase", "Warmup")
	state:SetAttribute("BlueBase", 1)
	game("Phase", { phase = "Warmup" })
	h.step(1 / 60, 90)
	assert(T.up(102), "the fort is back")
	game("BaseDown", { team = 1, by = 2, how = "shot" })
	state:SetAttribute("Phase", "Results")
	game("Results", { winner = 2, mvp = 2, ko = true })
	h.step(1 / 60, 90)
	assert(P.over() and ctx.CameraRig.mode() == "watch", "losers watch")
	local d = (Rules.byNumber[101].position - h.camera.CFrame.Position).Unit
	assert(h.camera.CFrame.LookVector:Dot(d) > 0.9, "their base")
	ok()
end

-- 13. The real server's jobs, 70 ms away: what it says exists is what is drawn, and nothing stays behind
do
	local h = H.new({ side = "server", quiet = true })
	h.bootServer()
	h.side = "client"
	local me = h.addPlayer("Ann", 101)
	h.localPlayer = me
	local uis = h.services.UserInputService
	uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
	h.services.GuiService.SelectedObject = false
	h.camera.ViewportSize = h.env.Vector2.new(1280, 720)
	local told = {}
	local ctx = {
		Quality = stub({ level = function()
			return "Medium"
		end, shake = function()
			return 1
		end }),
		Settings = stub({ get = function()
			return nil
		end }),
		Audio = stub(),
		Ambience = stub(),
		Hud = stub(),
		Effects = stub({ jobEnd = function(kind, winner, from, to)
			table.insert(told, { kind = kind, winner = winner, from = from, to = to })
		end }),
	}
	for _, name in ORDER do
		ctx[name] = h.require("Client/Controllers/" .. name)
	end
	for _, step in { "init", "start" } do
		for _, name in ORDER do
			ctx[name][step](ctx)
		end
	end
	local done = #h.sent
	h.onStep = function()
		for i = done + 1, #h.sent do
			local m = h.sent[i]
			h.env.task.delay(0.07, function()
				if m.to == "server" then
					h.fire(me, m.name, table.unpack(m.args, 1, m.args.n))
				elseif m.to == "all" or m.to == me then
					h.receive(m.name, table.unpack(m.args, 1, m.args.n))
				end
			end)
		end
		done = #h.sent
	end
	h.require("Shared/Net").event("Ready"):FireServer()
	h.step(1 / 60, 60)
	h.require("Shared/Net").event("Play"):FireServer()
	local Jobs, Match, Targets = h.require("Server/Services/Jobs"), h.require("Server/Services/Match"), h.require("Server/Services/Targets")
	for _ = 1, 60 do
		if Match.live() then
			break
		end
		h.step(1 / 30, 30)
	end
	assert(Match.live(), "no match")
	local EXPECT = { bomber = "Job_bomber", plan = "Job_plan1", jar = "Job_jar", boats = "Job_boat1", toaster = "Job_toaster", train = false }
	for _, kind in { "bomber", "plan", "jar", "boats", "toaster", "train" } do
		Jobs.reset()
		h.step(1 / 60, 20)
		assert(ctx.Things.stats().jobs == 0, "left behind before " .. kind)
		Jobs.call(kind, 1)
		h.step(1 / 60, 30)
		local drawn = h.workspace.Things
		assert(not EXPECT[kind] or drawn:FindFirstChild(EXPECT[kind]), kind .. " is not there when it is called")
		for _ = 1, 10 do
			h.step(1 / 60, 25)
			for _, t in h.require("Shared/TargetRules").list do
				if t.group == "job" and Jobs.kind == kind then
					local up = ctx.Things.up(t.n)
					local late = up ~= Targets.up(t.n)
					if late then -- a quarter of a second to agree
						h.step(1 / 60, 20)
						late = ctx.Things.up(t.n) ~= Targets.up(t.n) and Jobs.kind == kind
					end
					assert(not late, `{kind}: {t.id} is {up} here`)
				end
			end
		end
		if Jobs.kind == kind then
			local before = #told
			Jobs.endsAt = 0 -- time is up
			h.step(1 / 60, 30)
			assert(#told == before + 1 and told[#told].kind == kind, kind .. ": the end is told once")
		end
	end
	Jobs.reset()
	h.step(1 / 60, 20)
	assert(ctx.Things.stats().jobs == 0, "left behind")
	assert(#h.errors == 0, h.errors[1])
end
-- Batteries never fill the view
do
	state:SetAttribute("Phase", "Playing")
	-- as you fly past one it fades by its distance from the lens, and is not drawn in front of it
	hold(false)
	fly(V.new(-250, 60, 0), V.new(0, 60, 0))
	h.step(1 / 60, 60)
	local ahead = P.cframe()
	local there = ahead.Position + ahead.LookVector * 50
	game("Drop", { id = 900, pos = there, batteries = 1, floor = there.Y, team = 0 })
	local whole, faint = 0, 0
	for _ = 1, 110 do
		h.step(1 / 60, 1)
		for _, m in h.game:GetService("Workspace").Things:GetChildren() do
			local body = m.Name == "Battery" and m:FindFirstChild("Body")
			if body and (body.CFrame.Position - there).Magnitude < 25 then
				local faded = body.LocalTransparencyModifier
				local far = (body.CFrame.Position - h.camera.CFrame.Position).Magnitude
				assert(far > 18 and (far > 34 or faded > 0.03), `{far} studs from the lens and {faded} faded`)
				whole += if faded == 0 then 1 else 0
				faint += if faded > 0 then 1 else 0
			end
		end
	end
	game("DropTaken", { id = 900, slot = 0 })
	h.step(1 / 60, 30)
	assert(whole > 5 and faint > 0, `a battery you fly past: {whole} frames whole, {faint} faded`)
	ok()
end
print("things ok")
