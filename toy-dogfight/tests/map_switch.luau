--!nocheck
-- One server, another map (docs/OPS.md 7): house -> a small dummy map -> house, server and client. Everybody who works something out
-- from Layout follows, the client waits for the last part, and nothing of the old map stays behind.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementMethod("Model", "GetPivot", function(self)
	local ok, at = pcall(function()
		return self.WorldPivot
	end)
	local part = self:FindFirstChildWhichIsA("BasePart", true)
	return if ok then at elseif part then part.CFrame else roblox.CFrame.new()
end)
roblox.implementMethod("Model", "PivotTo", function(self, to)
	self.WorldPivot = to
end)

local h = H.new({ side = "server", quiet = true })
local V, CF, I = h.env.Vector3, h.env.CFrame, h.env.Instance
h.require("Shared/Net")
local Layout, Tools = h.require("Shared/Layout"), h.require("Shared/Maps/Tools")
local Rules, RoomRules, Train, Collide = h.require("Shared/TargetRules"), h.require("Shared/RoomRules"), h.require("Shared/TrainPath"), h.require("Shared/Collide")

-- The dummy: two rooms in a row along Z, a wall with a hole between them -----------------------------------------------------------
local nav, ids = Tools.nav({ { "a", 0, 40, -100, "DummyA" }, { "door", 0, 40, 0, "DummyA" }, { "b", 0, 40, 100, "DummyB" } }, { { "a", "door", "b" } })
local shelves = {}
for i = 1, 6 do
	shelves[i] = { room = "DummyA", cf = Tools.face(V.new(i * 20 - 70, 40, -140), V.zAxis) }
end
h.stubModule("Shared/Maps/Dummy", {
	Bounds = { min = V.new(-100, 0, -160), max = V.new(100, 100, 160) },
	Rooms = {
		{ id = "DummyA", name = "A", min = V.new(-100, 0, -160), max = V.new(100, 100, -2), home = 0 },
		{ id = "DummyB", name = "B", min = V.new(-100, 0, 2), max = V.new(100, 100, 160), home = 0 },
	},
	Openings = { { id = "Hole", rooms = { "DummyA", "DummyB" }, position = V.new(0, 40, 0), size = V.new(60, 60, 4) } },
	Shelves = shelves,
	Bases = {},
	Toys = { Tools.toy("DummyB", "gun1", "gun", 6, V.new(40, 8, 100)), Tools.toy("DummyB", "tank1", "tank", 7, V.new(-60, 8, 60), V.new(-60, 8, 140)) },
	Smash = { Tools.smash("DummyA", "vase", V.new(-50, 6, -60)), Tools.smash("DummyB", "globe", V.new(50, 6, 60)) },
	Secrets = {},
	Pickups = { { id = "D1", room = "DummyA", position = V.new(0, 40, -60), kinds = { "glue" } }, { id = "D2", room = "DummyB", position = V.new(0, 40, 60), kinds = { "rocket" } } },
	Nav = nav,
	NavIds = ids,
	Events = {},
	Spectate = { Tools.view("DummyA", V.new(0, 50, -150), V.new(0, 40, 0), 60) },
	Mood = {
		clock = 0, latitude = 10, ambient = h.env.Color3.new(0.4, 0.42, 0.6), outdoor = h.env.Color3.new(0.2, 0.2, 0.4), brightness = 2, exposure = 0.3,
		sky = 0.25, fog = 0.4, bloom = 0.6, tint = h.env.Color3.new(0.9, 0.95, 1),
	},
})
local function block(parent, size, at)
	local p = I.new("Part")
	p.Size, p.CFrame, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = size, CF.new(at), true, false, false, true
	p.Parent = parent
	return p
end
h.stubModule("Server/Maps/Dummy", {
	build = function()
		local f = I.new("Folder")
		block(f, V.new(200, 2, 320), V.new(0, -1, 0))
		block(f, V.new(70, 100, 4), V.new(-65, 50, 0))
		block(f, V.new(70, 100, 4), V.new(65, 50, 0)).Name = "Last"
		local lamp = block(f, V.new(4, 4, 4), V.new(0, 80, 120))
		lamp.Material = h.env.Enum.Material.Neon
		I.new("PointLight").Parent = lamp
		return f
	end,
})

-- Server ------------------------------------------------------------------------------------------------------------------------------
local lighting = h.game:GetService("Lighting")
for class, name in { Atmosphere = "Atmosphere", ColorCorrectionEffect = "HouseGrade", BloomEffect = "HouseBloom" } do
	local thing = I.new(class)
	thing.Name = name
	thing.Parent = lighting
end
local state = I.new("Folder")
state.Name = "MatchState"
state.Parent = h.game:GetService("ReplicatedStorage")
state:SetAttribute("Phase", "Playing")
state:SetAttribute("RedHome", "Kitchen")
state:SetAttribute("BlueHome", "Living")
h.track(state)
local builder = h.require("Server/Services/HouseBuilder")
local SERVICES = { "Rooms", "Pickups", "Targets", "Toys", "Secrets", "Bots" }
local ctx = { HouseBuilder = builder, Match = { home = function(team)
	return state:GetAttribute(if team == 1 then "RedHome" else "BlueHome")
end }, Planes = { list = {} }, Slots = { list = {} } }
for n = 1, 12 do
	ctx.Slots.list[n] = { n = n, tier = { turn = 0.7 } }
end
for _, name in SERVICES do
	ctx[name] = h.require("Server/Services/" .. name)
end
builder.init(ctx)
for _, name in SERVICES do
	ctx[name].init(ctx)
end
assert(state:GetAttribute("Map") == "House" and state:GetAttribute("MapReady") == true and state:GetAttribute("MapParts") > 8000)

local function use(id)
	builder.use(id)
end

local function onServer(id)
	local house = h.workspace:FindFirstChild("House")
	local parts = 0
	for _, d in house:GetDescendants() do
		parts += if d:IsA("BasePart") then 1 else 0
	end
	local n = 0
	for _, c in h.workspace:GetChildren() do
		n += if c.Name == "House" then 1 else 0
	end
	assert(n == 1 and house:GetAttribute("Map") == id and state:GetAttribute("Map") == id and state:GetAttribute("MapParts") == parts, "one map, and what is told about it is true")
	assert(Layout.map == id and #state.Rooms:GetChildren() == #Layout.Rooms and #ctx.Pickups.list == #state.Pickups:GetChildren())
	local things = 0
	for _, t in Rules.list do
		things += if t.group ~= "job" then 1 else 0
		assert(Rules.byNumber[t.n] == t)
	end
	local told = 0
	for name in state.Targets:GetAttributes() do
		told += if name == "__hid" then 0 else 1
	end
	assert(#ctx.Targets.list == things and told == things, "one attribute per thing")
	return parts
end
onServer("House")
assert(#Rules.list == 2 + #Layout.Toys + #Layout.Smash + 3 + 7 and Train.length > 1000 and RoomRules.EventPlace.steam)

local far = V.new(0, 40, 50)
assert(Collide.cast(V.new(0, 40, -40), V.new(0, 0, 80), 0) == nil and Collide.cast(V.new(-65, 40, -20), V.new(0, 0, 40), 0) == nil)
use("Dummy")
onServer("Dummy")
assert(#Rules.list == 4 and Rules.byNumber[111].kind == "gun" and Rules.byNumber[142].kind == "globe" and Rules.byNumber[203] == nil)
assert(Rules.spot(1).room == "Kitchen" and Rules.byNumber[101], "an old message about a base trips nobody")
assert(Train.length == 0 and Train.duration == 0 and next(RoomRules.EventPlace) == nil and #ctx.Toys.guards == 2 and #ctx.Secrets.lines == 0)
assert(RoomRules.roomAt(far) == "DummyB" and Collide.cast(V.new(-65, 40, -20), V.new(0, 0, 40), 0), "the new walls are solid")
assert(lighting.Brightness == 2 and lighting.Atmosphere.Density - 0.4 < 1e-3 and lighting.HouseGrade.TintColor.R < 0.95)
local lamp = nil
for _, d in h.workspace.House:GetDescendants() do
	lamp = if d:IsA("PointLight") then d else lamp
end
assert(lamp:HasTag("HouseLight") and lamp:GetAttribute("Room") == "DummyB")
use("House")
onServer("House")
assert(math.abs(lighting.Brightness - 8) < 1e-3 and #ctx.Toys.guards > 4 and #ctx.Secrets.lines > 0 and Train.length > 1000)

-- Client: the real controllers that draw a map ------------------------------------------------------------------------------------------
h.side = "client"
h.localPlayer = h.addPlayer("Ann", 101)
local function folder(name, parent, attrs)
	local f = I.new("Folder")
	f.Name = name
	for k, v in attrs or {} do
		f:SetAttribute(k, v)
	end
	f.Parent = parent
	return f
end
local slots = folder("Slots", state)
for i = 1, 12 do
	folder(tostring(i), slots, { UserId = if i == 1 then 101 else 0, Team = 2 - i % 2, PlaneId = "sprout", Alive = false, Special = "", SpecialAmmo = 0, Protected = false, Power = 1, Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard" })
end
folder("Train", state, { Active = false, StartedAt = 0, HasPrize = false })
folder("Job", state, { Kind = "", State = "" })
state:SetAttribute("RedBase", 1)
state:SetAttribute("BlueBase", 1)
h.track(state)
local uis = h.services.UserInputService
uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
h.camera.ViewportSize = h.env.Vector2.new(1280, 720)
h.camera.CFrame = CF.new(0, 45, -120)
h.services.GuiService.SelectedObject = false
h.services.GuiService.IsTenFootInterface = function()
	return false
end
local function stub(over)
	return setmetatable(over, { __index = function()
		return function() end
	end })
end
local ORDER = { "Quality", "Haptics", "Input", "CameraRig", "Lock", "Pilot", "RemotePlanes", "Things", "Shots", "Effects", "Ambience", "Moments" }
local c = { Settings = stub({ get = function(key)
	return if key == "Quality" then "High" else false
end }), Audio = stub({}), Hud = stub({}), Threat = stub({}) }
local Stage = h.require("Client/Stage")
Stage.begin()
for _, name in ORDER do
	c[name] = h.require("Client/Controllers/" .. name)
end
for _, name in ORDER do
	c[name].init(c)
end
for _, name in ORDER do
	c[name].start(c)
end
local function fine()
	assert(#h.errors == 0, h.errors[1])
end
h.step(1 / 60, 240)
fine()
assert(Stage.house() == h.workspace.House and c.Moments.stats().cat and c.Moments.stats().cloths > 0)

local function world() -- everything on the client that is not the map
	local n, by = 0, {}
	for _, child in h.workspace:GetChildren() do
		if child.Name ~= "House" and child.Name ~= "Things" then
			by[child.Name] = #child:GetDescendants()
			n += by[child.Name]
		end
	end
	return n, by
end

local marks = {}
for round = 1, 3 do
	use("Dummy")
	h.step(1 / 60, 2)
	fine()
	-- the last part is still on its way: nobody touches the map before it is whole
	if round == 2 then
		use("House")
		h.step(1 / 60, 30)
		builder.use("Dummy")
		local last = h.workspace.House:FindFirstChild("Last")
		last.Parent = nil
		h.step(1 / 60, 60)
		assert(Stage.house() == nil and Layout.map == "Dummy", "waits for the last part")
		last.Parent = h.workspace.House
		h.step(1 / 60, 20)
	end
	assert(Stage.house() == h.workspace.House, "and goes on with it")
	h.step(1 / 60, 240)
	fine()
	local s = c.Things.stats()
	assert(s.things == 4 and s.shown > 0, "the dummy's toys are drawn, and only they")
	assert(#h.workspace.Things:GetChildren() <= 4)
	assert(h.workspace.Moments:FindFirstChild("Cat") == nil and not (c.Moments.stats().tv or c.Moments.stats().cloths > 0) and c.Moments.stats().sun == 0)
	assert(math.abs(lighting.Brightness - 2) < 1e-3 and math.abs(lighting.Ambient.B - 0.6) < 0.02 and math.abs(lighting.OutdoorAmbient.B - 0.4) < 0.02, "its own light")
	-- the way to the globe leads through the hole, seen from behind the wall
	c.Pilot.state = { position = V.new(80, 90, -60), yaw = 0, pitch = 0, speed = 40 }
	local way = c.Things.way(142)
	assert(way and math.abs(way.X) <= 30 and way.Z > -1 and way.Z <= 31, "through the hole in Z: " .. tostring(way))
	c.Pilot.state = nil
	use("House")
	h.step(1 / 60, 400)
	fine()
	assert(Stage.house() and c.Things.stats().things == #Rules.list and c.Moments.stats().cat and c.Moments.stats().cloths > 0 and c.Moments.stats().tv)
	assert(math.abs(lighting.Ambient.R - 0.82) < 0.02 and math.abs(lighting.Brightness - 8) < 1e-3)
	marks[round] = { world() }
end
for name, n in marks[3][2] do
	assert(n <= marks[2][2][name] + 2, name .. " grows with every change: " .. marks[2][2][name] .. " -> " .. n)
end
assert(#h.sent < 50)
print(string.format("map switch ok: %d instances of the client's own after two rounds, %d after three", marks[2][1], marks[3][1]))
