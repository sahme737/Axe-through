--!nocheck
-- lune run tools/harness/dump_boss.luau out.json <gate|core|mast|hull|collar|duck> <shut|open> [all]   or   tail <warn|blow>
-- A boss in its real map with its armour shut or open, or Rexy's tail, as client/OpProps draws it. out.json.view.json is the camera. Then:
-- python3 tools/blender/render_dump.py out.json previews/ops --views out.json.view.json
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local out, id, at = process.args[1], process.args[2], process.args[3]
local dump = require("./dump")
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, part in parts do
		part.CFrame = cfs[i]
	end
end)
local V = roblox.Vector3.new
local WHAT = {
	gate = { op = "toystorm", map = "ToyStore", step = 3, live = "gate", eye = V(78, 40, -176), look = V(46, 24, -235) },
	core = { op = "toystorm", map = "ToyStore", step = 3, live = "core", gone = { "gate" }, eye = V(56, 40, -240), look = V(46, 28, -276) },
	mast = { op = "rubberduck", map = "Bathroom", step = 3, live = "mast" },
	hull = { op = "rubberduck", map = "Bathroom", step = 3, live = "hull", gone = { "mast" } },
	collar = { op = "bigbones", map = "Museum", step = 3, live = "collar1" },
	tail = { op = "bigbones", map = "Museum", step = 3, live = "collar2" },
	asleep = { op = "bigbones", map = "Museum", step = 1, eye = V(62, 44, 74), look = V(0, 26, 20) }, -- beside the egg
	duck = { op = "rubberduck", map = "Bathroom", step = 1 },
}
local what = WHAT[id]
local h = require("../harness").new({ side = "server", quiet = true })
h.require("Shared/Net")
if process.args[4] == "all" then
	require("./soft")(h, nil, "all") -- everything as if it were uploaded
end
local I = h.env.Instance
local state = I.new("Folder")
state.Name = "MatchState"
state.Parent = h.game:GetService("ReplicatedStorage")
state:SetAttribute("Mode", "Op")
state:SetAttribute("MatchId", "a")
local builder = h.require("Server/Services/HouseBuilder")
builder.init({})
builder.use(what.map)
h.side = "client"
h.localPlayer = h.addPlayer("Ann", 101)
h.camera.CFrame = h.env.CFrame.lookAt(what.eye or V(0, 60, 60), what.look or V(0, 30, 0))
h.camera.ViewportSize = h.env.Vector2.new(1280, 720)
local op = I.new("Folder")
op.Name = "Op"
for k, v in { Id = what.op, Step = what.step, Steps = 3, Phase = 3, Move = `0 8 {h.epoch + h.now} 0` } do
	op:SetAttribute(k, v)
end
op.Parent = state
local health = I.new("Folder")
health.Name = "Targets"
health.Parent = state
local function stub(over)
	return setmetatable(over or {}, {
		__index = function()
			return function() end
		end,
	})
end
local OpProps = h.require("Client/OpProps")
local home = I.new("Folder")
home.Name = "Things"
home.Parent = h.workspace
h.require("Shared/TargetRules").follow(state)
OpProps.init({
	Effects = stub(),
	Audio = stub(),
	Haptics = stub(),
	CameraRig = stub(),
	RemotePlanes = stub(),
	Pilot = stub({ slot = 1 }),
	Hud = stub(),
}, state, home)
OpProps.house(h.workspace.House)
OpProps.quality(true)
local function settle(from, moved)
	for _, j in from:GetChildren() do
		if j:IsA("JointInstance") and j.Part1 and not moved[j.Part1] then
			moved[j.Part1] = true
			j.Part1.CFrame = from.CFrame * j.C0 * j.C1:Inverse()
			settle(j.Part1, moved)
		end
	end
end
local function step(seconds)
	for _ = 1, math.round(seconds * 30) do
		h.now += 1 / 30
		OpProps.step(1 / 30)
	end
end
local L = h.require("Shared/Layout")
local rules = h.require("Shared/OpRules")
local function off(name)
	health:SetAttribute(name, 0)
	for _, t in rules.targets() do
		if t.id == name then
			OpProps.gone(t.n)
		end
	end
end
if id == "duck" then
	op:SetAttribute("ShareKind", "hold")
	op:SetAttribute("Share", 0.5)
	local d = L.Op.duckSeat[1]
	what.eye, what.look = d + V(70, 70, 110), d + V(0, 40, 0)
end
step(2)
if what.live then
	health:SetAttribute(what.live, 200)
end
for _, name in what.gone or {} do
	off(name)
end
op:SetAttribute("Open", string.find(at, "open") ~= nil)
step(6)
if not what.eye then
	local boss = rules.boss(h.epoch + h.now)
	local views = { mast = { V(-26, 46, -26), V(0, 34, 2) }, hull = { V(34, 22, -20), V(0, 10, 2) }, collar = { V(-26, 48, -54), V(0, 39, -18) }, tail = { V(70, 92, -84), V(0, 30, 16) } }
	what.eye, what.look = boss * views[id][1], boss * views[id][2]
end
if id == "tail" then
	local now = h.epoch + h.now
	OpProps.news({ state = "attack", id = "tail", kind = "sweep", n = 0, start = now, at = now + 1.4, slot = 1, pos = rules.boss(now).Position, radius = 8, range = 66, count = 1, speed = 0, low = 14, high = 62 })
	step(string.find(at, "blow") and 1.6 or 0.9)
end
h.camera.CFrame = h.env.CFrame.lookAt(what.eye or V(0, 60, 60), what.look or V(0, 30, 0))
step(1 / 30)
for _, m in h.workspace:FindFirstChild("OpModels"):GetChildren() do -- welds do not hold here
	if m.PrimaryPart then
		settle(m.PrimaryPart, {})
	end
end
dump(h.workspace, out)
local function vec(v)
	return { v.X, v.Y, v.Z }
end
fs.writeFile(out .. ".view.json", serde.encode("json", { { name = `{id}_{at}`, from = vec(what.eye), at = vec(what.look), fov = 50 } }))
print(id, at, OpProps.stats().rings)
