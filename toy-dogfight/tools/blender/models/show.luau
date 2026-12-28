--!nocheck
-- lune run tools/blender/models/show.luau <out.json> <kind|ko:1|ko:2|job:bomber:1> <t,t,t...> [level]
-- job:<kind>:<winner> plays the end of a team job; slice:<owner> a slice of toast.
-- Plays a joke from client/Reactions in the real house, headless, and writes the parts at those moments for render.py.
-- Only what is near the thing is written. Prints the camera for render.py --cam.
local H = require("../../harness")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local out, what, times, level = process.args[1], process.args[2], string.split(process.args[3], ","), process.args[4] or "High"

local roblox = require("@lune/roblox")
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementMethod("Trail", "Clear", function() end)
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)

local h = H.new({ side = "server", quiet = true })
h.require("Shared/Net")
h.side = "client"
h.localPlayer = h.addPlayer("Ann", 101)
local I, V, CF = h.env.Instance, h.env.Vector3, h.env.CFrame
local Lighting = h.game:GetService("Lighting")
Lighting.Ambient, Lighting.Brightness = h.env.Color3.new(0.4, 0.4, 0.4), 2
h.require("Server/Services/HouseBuilder").build().Parent = h.workspace
local state = I.new("Folder")
state.Name = "MatchState"
state:SetAttribute("Phase", "Playing")
state:SetAttribute("RedHome", "Kitchen")
state.Parent = h.game:GetService("ReplicatedStorage")
h.track(state)
local pose = nil
local forts = {}
local ctx = {
	Things = { model = function(n) return forts[n] end },
	Settings = { get = function(k) return if k == "Quality" then level else nil end },
	Pilot = { slot = 1 },
	CameraRig = {},
	RemotePlanes = {
		pose = function() return pose, 60 end,
		model = function() return nil end,
		boosting = function() return false end,
	},
}
for _, name in { "Quality", "Effects" } do
	ctx[name] = h.require("Client/Controllers/" .. name)
	ctx[name].init(ctx)
end
for _, name in { "Quality", "Effects" } do
	ctx[name].start(ctx)
end
local Rules = h.require("Shared/TargetRules")
local target, eye, focus
local ko = string.match(what, "^ko:(%d)")
local job, winner = string.match(what, "^job:(%a+):(%d)")
local toast = string.match(what, "^slice:(%d)")
if job or toast then
	-- the fort it happens to is Things' own model, so one has to stand there
	local side = if toast then 3 - tonumber(toast) elseif job == "jar" then tonumber(winner) else 3 - tonumber(winner)
	ko = tostring(side)
	local ToyModel = h.require("Shared/ToyModel")
	local spot = Rules.spot(side)
	local fort = ToyModel.build("base", { team = side, scale = h.require("Shared/Config/Missions").Base.scale })
	ToyModel.stage(fort, 1)
	fort.Parent = h.workspace:FindFirstChild("Effects")
	ToyModel.place(fort, spot.cf * CF.new(0, -spot.half.Y, 0))
	forts[100 + side] = fort
end
if ko then
	target = Rules.byNumber[100 + tonumber(ko)]
	local spot = Rules.spot(tonumber(ko))
	focus = target.position
	eye = focus + spot.cf.LookVector * 76 + V.new(30, 26, 0)
else
	for _, t in Rules.list do
		if t.kind == what then
			target = t
			break
		end
	end
	if not target then -- a job's thing: not on the map, so put one there
		local Layout = h.require("Shared/Layout")
		local at = if what == "toaster" then Layout.Bases[1].toaster elseif what == "boat" then Layout.Jobs.pool + V.new(0, 5, 14) else Layout.Jobs.hook
		target = { n = 201, id = what, group = "job", kind = what, room = "Hallway", position = at, radius = 8 }
		local ToyModel = h.require("Shared/ToyModel")
		forts[201] = ToyModel.build(what, { team = 1 })
		ToyModel.place(forts[201], CF.new(at) * CF.Angles(0, if what == "bomber" then 1.2 else math.pi, 0))
		forts[201].Parent = h.workspace
	end
	focus = Rules.at(target, h.workspace:GetServerTimeNow()) -- toys drive about
	eye = focus + V.new(if target.room == "Kitchen" then 14 else -14, 14, if target.position.Z > 20 then -52 else 52)
end
h.camera.CFrame = CF.new(eye, focus)
pose = h.camera.CFrame
h.step(1 / 30, 60)
if toast then
	local j = I.new("Folder")
	j.Name = "Job"
	for k, v in { Kind = "toaster", State = "on", Owner = tonumber(toast), StartsAt = h.workspace:GetServerTimeNow() - 7, EndsAt = h.workspace:GetServerTimeNow() + 35 } do
		j:SetAttribute(k, v)
	end
	j.Parent = state
elseif job then
	h.receive("Game", "Job", { kind = job, state = "end", winner = tonumber(winner), owner = tonumber(winner), pos = if job == "bomber" then focus + V.new(0, 48, 0) else nil })
elseif ko then
	h.receive("Game", "BaseDown", { team = tonumber(ko), by = 1, how = "shot" })
	h.receive("Game", "Results", { winner = 3 - tonumber(ko), ko = true })
else
	ctx.Effects.thingDown(target.n, target, CF.new(focus) * CF.Angles(0, if target.position.Z > 20 then 0 else math.pi, 0), 1, "shot")
end

local function dump(root, near)
	local parts = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.97 and (d.CFrame.Position - focus).Magnitude - (if near then d.Size.Magnitude / 2 else 0) < (if near then 70 else 130) then
			local shape = "Block"
			local mesh = d:FindFirstChildOfClass("SpecialMesh")
			if d.ClassName == "WedgePart" then
				shape = "Wedge"
			elseif mesh then
				shape = mesh.MeshType.Name == "Sphere" and "Ball" or mesh.MeshType.Name
			elseif d.ClassName == "Part" and d.Shape.Name == "Cylinder" then
				shape = "Cyl"
			elseif d.ClassName == "Part" and d.Shape.Name == "Ball" then
				shape = "Ball"
			end
			table.insert(parts, {
				name = d.Name, shape = shape, size = { d.Size.X, d.Size.Y, d.Size.Z }, cf = { d.CFrame:GetComponents() },
				color = { d.Color.R, d.Color.G, d.Color.B }, material = d.Material.Name, reflect = d.Reflectance, clear = d.Transparency,
			})
		end
	end
	return parts
end
if not ko then -- furniture goes as Things hides it
	for _, d in h.workspace:FindFirstChild("House"):GetDescendants() do
		if d:GetAttribute("Smash") == target.id then
			for _, p in d:GetDescendants() do
				if p:IsA("BasePart") then
					p.Transparency = 1
				end
			end
		end
	end
end
local room = dump(h.workspace:FindFirstChild("House"), true)
local jobs, now = {}, 0
for _, at in times do
	while now < tonumber(at) - 1e-3 do
		h.step(1 / 60)
		now += 1 / 60
		if toast and now >= 3 and now < 3 + 1 / 60 then
			h.receive("Game", "Job", { kind = "toaster", state = "slice", owner = tonumber(toast) })
		end
	end
	-- the harness does not move welded parts by itself
	for _, m in h.workspace:FindFirstChild("Effects"):GetChildren() do
		if m.ClassName == "Model" then
			local seen = {}
			local function follow(from)
				for _, j in from:GetChildren() do
					if j:IsA("JointInstance") and not seen[j.Part1:GetDebugId()] then
						seen[j.Part1:GetDebugId()] = true
						j.Part1.CFrame = from.CFrame * j.C0 * j.C1:Inverse()
						follow(j.Part1)
					end
				end
			end
			follow(m.PrimaryPart)
		end
	end
	local parts = dump(h.workspace:FindFirstChild("Effects"), false)
	print(at, #parts)
	for _, p in room do
		table.insert(parts, p)
	end
	table.insert(jobs, { job = `{what}:{at}`, parts = parts })
end
assert(#h.errors == 0, h.errors[1])
fs.writeFile(out, serde.encode("json", jobs))
local c = focus + V.new(0, if ko then 6 else 8, 0)
print(`--cam {eye.X},{eye.Y},{eye.Z},{c.X},{c.Y},{c.Z}`)
