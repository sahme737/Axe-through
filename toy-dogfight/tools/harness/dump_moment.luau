--!nocheck
-- lune run tools/harness/dump_moment.luau out.json <ballpit|drain|wake|gooddog> seconds,seconds...
-- The end of a mission step in its real map, for tools/story/shots.mjs: what client/OpProps and client/BigMoments draw after `stepDone`.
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
	ballpit = { op = "toystorm", map = "ToyStore", step = 3, time = 7, eye = V(66, 62, 118), look = V(24, 22, -90), move = nil },
	drain = { op = "rubberduck", map = "Bathroom", step = 3, time = 8, eye = V(112, 118, 40), look = V(52, 62, 38) },
	wake = { op = "bigbones", map = "Museum", step = 2, time = 6, eye = V(46, 34, -70), look = V(4, 42, 8) },
	gooddog = { op = "bigbones", map = "Museum", step = 3, time = 7, eye = V(-52, 24, 44), look = V(0, 20, 60) },
}
local what = WHAT[id]
local h = require("../harness").new({ side = "server", quiet = true })
require("./soft")(h, nil, "all") -- everything as if it were uploaded
h.require("Shared/Net")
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
h.camera.CFrame = h.env.CFrame.lookAt(what.eye, what.look)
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
if id == "drain" then -- the ship is afloat first
	OpProps.news({ state = "stepDone", step = 2, payoff = "galleon", time = 4 })
end
step(5)
if id == "gooddog" then -- the last collar breaks
	local R = h.require("Shared/OpRules")
	for _, t in R.targets() do
		if t.kind == "collar3" then
			OpProps.gone(t.n)
		end
	end
end
local Layout = h.require("Shared/Layout")
local mood = Layout.Mood
local function vec(v)
	return { v.X, v.Y, v.Z }
end
local function rgb(c)
	return { c.R, c.G, c.B }
end
OpProps.news({ state = "stepDone", step = what.step, payoff = id, time = what.time })
local frames, T = {}, 0
for t in string.gmatch(at, "[^,]+") do
	step(tonumber(t) - T)
	T = tonumber(t)
	local file = `{out}.{#frames + 1}.json`
	local stars = h.workspace:FindFirstChild("OpModels")
	for _, m in stars and stars:GetChildren() or {} do -- welds do not hold here
		if m.PrimaryPart then
			settle(m.PrimaryPart, {})
		end
	end
	local n = dump(h.workspace, file)
	local night = h.game:GetService("Lighting"):FindFirstChild("WakeNight")
	local tint = night and night.TintColor or h.env.Color3.new(1, 1, 1)
	table.insert(frames, {
		name = string.format("%s_%05.2f", id, T),
		file = file,
		eye = vec(what.eye),
		at = vec(what.look),
		fov = 62,
		roll = 0,
		sun = { 0.35, 0.8, 0.45 },
		bright = mood and mood.brightness or 3,
		ambient = rgb(mood.ambient),
		outdoor = rgb(mood.outdoor),
		exposure = mood.exposure,
		tint = { mood.tint.R * tint.R, mood.tint.G * tint.G, mood.tint.B * tint.B },
		contrast = 0.12,
		saturation = 0.05,
		bloom = mood.bloom,
		beams = {},
		skies = {},
	})
	print(T, n)
end
fs.writeFile(out, serde.encode("json", frames))
