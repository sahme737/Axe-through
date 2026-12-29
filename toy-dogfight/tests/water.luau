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
