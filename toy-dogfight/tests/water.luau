--!nocheck
-- The air of the flooded bathroom (controller Ambience): every mark has its source, spray only behind planes low over water, less on weak phones,
-- and nothing of it is left on the next map.      lune run tests/water.luau
local H = require("../tools/harness")
local roblox = require("@lune/roblox")
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)
roblox.implementMethod("Model", "GetPivot", function(self)
	local part = self:FindFirstChildWhichIsA("BasePart", true)
	return if part then part.CFrame else roblox.CFrame.new()
end)
local h = H.new({ side = "server", quiet = true })
h.require("Shared/Net")
local I, V, CF = h.env.Instance, h.env.Vector3.new, h.env.CFrame.new
local state = I.new("Folder")
state.Name = "MatchState"
state.Parent = h.game:GetService("ReplicatedStorage")
h.track(state)
local builder = h.require("Server/Services/HouseBuilder")
builder.init({})
builder.use("Bathroom")
state:SetAttribute("Map", "Bathroom")
state:SetAttribute("MapReady", true)
h.side = "client"
h.localPlayer = h.addPlayer("Ann", 101)
local level, poses = "High", {}
local ctx = {
	Quality = {
		level = function()
			return level
		end,
	},
	Pilot = { slot = 1 },
	RemotePlanes = {
		pose = function(i)
			return poses[i], if poses[i] then 40 else 0
		end,
	},
}
h.require("Client/Stage").begin()
local Ambience = h.require("Client/Controllers/Ambience")
Ambience.init(ctx)
Ambience.start(ctx)
local folder = h.workspace.Ambience
local function run(seconds)
	h.step(1 / 30, math.ceil(seconds * 30))
	assert(#h.errors == 0, h.errors[1])
end
local function count(name, on)
	local n = 0
	for _, p in folder:GetChildren() do
		if p.Name == name and (not on or p.Air.Enabled) then
			n += 1
		end
	end
	return n
end
h.camera.CFrame = CF(40, 70, 0)
run(1.5)
for name, most in { SplashSpot = 7, FallSpot = 1, BubbleSpot = 3, SunSpot = 4, Whirl = 1 } do
	assert(count(name) == most, `{name}: {count(name)}`)
end
local whirl = folder.Whirl.CFrame.Position
run(0.5)
assert((folder.Whirl.CFrame.Position - whirl).Magnitude > 2, "round it goes")
-- the foam of the whirl goes round in a circle, a ring on the water widens and fades; on a weak phone both lie still
local spot, foam
for _, d in h.workspace:GetDescendants() do
	if d.Name == "WhirlSpot" then
		spot = d
	elseif d.Name == "Swirl" and d:IsA("BasePart") then
		foam = foam or d
	end
end
local ring = I.new("Part")
ring.Name, ring.Size, ring.CFrame, ring.Transparency, ring.Anchored = "Ripple", V(20, 0.8, 20), spot.CFrame, 0.6, true
ring.Parent = spot.Parent
local house = spot
while house.Parent ~= h.workspace do
	house = house.Parent
end
H.sigFor(house, "DescendantAdded"):Fire(ring) -- the harness does not
h.camera.CFrame = spot.CFrame * CF(0, 20, 20)
run(1)
local before, reach = foam.CFrame.Position, (foam.CFrame.Position - spot.CFrame.Position).Magnitude
local narrow, wide, clear = 99, 0, 0
for _ = 1, 60 do
	run(0.1)
	narrow, wide, clear = math.min(narrow, ring.Size.X), math.max(wide, ring.Size.X), math.max(clear, ring.Transparency)
	assert(ring.Size.X == ring.Size.Z and math.abs(ring.Size.Y - 0.8) < 0.001 and ring.Transparency >= 0.599, "still a ring")
end
assert(narrow < 15 and wide > 19 and wide <= 20.001 and clear > 0.95, `the ring: {narrow} to {wide}, {clear}`)
assert((foam.CFrame.Position - before).Magnitude > 1, "the foam turns")
assert(math.abs((foam.CFrame.Position - spot.CFrame.Position).Magnitude - reach) < 0.01, "round the middle")
level = "Low"
run(0.7)
before = foam.CFrame.Position
run(0.4)
assert(foam.CFrame.Position == before and ring.Size.X == 20 and math.abs(ring.Transparency - 0.6) < 0.001, "still on Low")
level = "High"
-- 1 low over the flood, 2 high, 3 over the bath, 4 in the tunnel under the bath, 5 over the dry floor of the dressing room
poses = { CF(-100, 26, -60), CF(-60, 50, -100), CF(60, 68, 38), CF(52, 27, 38), CF(-280, 25, 0) }
run(0.4)
assert(count("Wake", true) == 3, "three of the five raise spray: " .. count("Wake", true))
local heights = {}
for _, p in folder:GetChildren() do
	if p.Name == "Wake" and p.Air.Enabled then
		heights[math.floor(p.CFrame.Position.Y)] = true
	end
end
assert(heights[20] and heights[62], "on the flood and on the bath")
level = "Low"
run(0.4)
assert(count("Wake", true) == 1, "one on a weak phone")
poses = {}
run(0.4)
assert(count("Wake", true) == 0, "nobody flies, nothing splashes")
h.side = "server"
state:SetAttribute("MapReady", false)
builder.use("House")
state:SetAttribute("Map", "House")
state:SetAttribute("MapReady", true)
h.side = "client"
run(3)
poses = { CF(0, 24, 0) }
run(0.4)
assert(count("SplashSpot") + count("Whirl") + count("Wake") == 0, "no water in the house")
print("water ok")
