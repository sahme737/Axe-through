--!nocheck
-- lune run tools/harness/dump_smooth.luau out.json <row> [parts]
-- A row of models as the game builds them, with the sculpted meshes of tools/blender/smooth as if they were uploaded ("parts": without),
-- for tools/blender/smooth/scene.py. "wear:sprout/p_sky/d_smile/h_duck/-2/show,...": any planes, what they wear, team, "show", "rider" (an empty seat) or "avatar". Rows: planes, rook, looks, missiles, pickups, guards, train, or kinds of OpModels: rexy, egg+key
local process = require("@lune/process")
local dump = require("./dump")
local h = require("../harness").new({ side = "server", quiet = true })
h.require("Shared/Net")
local out, row, parts = process.args[1], process.args[2], process.args[3] == "parts"
if not parts then
	require("./soft")(h, nil, "smooth")
	local jets = {} -- as jets.py lays them down
	for _, id in { "talon", "manta", "grizzly", "arrow" } do
		table.insert(jets, id)
		table.insert(jets, id .. "Menu")
	end
	require("./soft")(h, nil, jets)
end
h.side = "client"
h.addPlayer("P1", 101)
local C, V = h.env.CFrame, h.env.Vector3
local Plane, Paints = h.require("Shared/PlaneModel"), h.require("Shared/Paints")
local folder = h.env.Instance.new("Folder")
folder.Parent = h.workspace
local PLANES = { "sprout", "dart", "bumble", "loop", "comet", "mallard" }
local x = 0
-- what physics would do: every part goes where its joint holds it
local function settle(root)
	local joints = {}
	for _, d in root:GetDescendants() do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			table.insert(joints, d)
		end
	end
	for _ = 1, 6 do -- a chain of joints is at most this long
		for _, j in joints do
			if not j.Part1.Anchored then
				j.Part1.CFrame = j.Part0.CFrame * j.C0 * j.C1:Inverse()
			end
		end
	end
end
local function put(model, gap, turn, y)
	h.require("Shared/MeshKit").place(model, C.new(x + gap / 2, y or 0, 0) * C.Angles(0, math.rad(turn or 34), 0))
	x += gap
	model.Parent = folder
end
local function look(over)
	local l = { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 1 }
	for k, v in over or {} do
		l[k] = v
	end
	return l
end
if string.sub(row, 1, 5) == "wear:" then
	for _, one in string.split(string.sub(row, 6), ",") do
		local w = string.split(one, "/")
		local how = w[6] or ""
		if how == "avatar" then -- the harness's blocky player, really seated
			h.avatars, h.skin = true, h.env.Color3.fromRGB(214, 160, 120)
			h.worn = { { AccessoryType = { Name = "Hair" }, size = V.new(1.5, 1.2, 1.55), own = C.new(0, 0.3, -0.12) } } -- a full head of hair
			local Avatars = h.require("Client/Avatars")
			Avatars.ready(101)
			h.step(1 / 30, 5)
			local plane = Avatars.build(w[1], look({ paint = w[2], decal = w[3], hat = w[4], team = tonumber(w[5]) or Paints.Squad }), 101)
			for _, d in plane:FindFirstChild("Rider"):GetDescendants() do
				if d:IsA("BasePart") then -- shapes scene.py knows
					d:SetAttribute("Key", if d.Name == "Head" or d.Name == "Handle" then "Egg" else "Block")
					d.Color = if d.Name == "Handle" then h.env.Color3.fromRGB(92, 58, 38) elseif d.Name == "UpperTorso" then h.env.Color3.fromRGB(60, 110, 190) else h.skin
				end
			end
			put(plane, 9.8)
			continue
		end
		put(
			Plane.build(w[1], look({ paint = w[2], decal = w[3], hat = w[4], team = tonumber(w[5]) or Paints.Squad, rider = how == "rider" }), {
				show = how == "show",
				fine = how == "show",
				front = if how == "front" then true else nil,
				detail = how ~= "low",
			}),
			if w[1] == "manta" or w[1] == "saucer" then 12 else 9.8
		)
	end
elseif row == "planes" then
	for i, id in PLANES do
		put(Plane.build(id, look({ team = i % 2 + 1 })), 9.6)
	end
elseif row == "rook" then
	for _, id in PLANES do
		put(Plane.build(id, look({ team = Paints.Crumbs })), 9.6)
	end
elseif row == "looks" then
	put(Plane.build("sprout", look({ paint = "p_sky", decal = "d_star", mastery = 5, team = 2 })), 9.6)
	put(Plane.build("bumble", look({ paint = "p_sky", decal = "d_explorer", team = 1 })), 9.6)
	put(Plane.build("comet", look({ paint = "p_sky", hat = "h_duck", toys = 5, team = 1 })), 9.6)
	put(Plane.build("loop", look({ rider = true, team = 2 })), 9.6)
	put(Plane.build("mallard", look({ team = Paints.Shop })), 9.6)
elseif row == "missiles" then
	for _, id in { "rocket", "duck", "swarm", "bee", "lolly", "party", "pickle" } do
		put(h.require("Shared/MissileModel").build(id), if id == "pickle" then 6 else 4.4)
	end
elseif row == "pickups" then
	for i, kind in h.require("Shared/PickupModel").Kinds do
		put(h.require("Shared/PickupModel").build(kind, { bonus = i % 3 == 0 }), 4.4)
	end
elseif row == "guards" then
	for _, kind in { "tank", "gun", "boat", "alarm" } do
		put(h.require("Shared/ToyModel").build(kind, { team = 2 }), 13)
	end
	put(h.require("Shared/ToyModel").build("bomber", { team = 2 }), 14, 0, 9)
	put(h.require("Shared/ToyModel").build("pilot", { team = 2 }), 10, 0, 7)
elseif row == "mission" then
	h.side = "server"
	for map, names in { ToyStore = { "Searchlight1" }, Museum = { "Alarm2", "Crane" } } do
		h.require("Shared/Layout").use(map)
		local house = h.require("Server/Services/HouseBuilder").build()
		for i, name in names do
			local model = house:FindFirstChild(name, true)
			model.Parent = folder
			local to = ({ Searchlight1 = C.new(40, 0, 0), Alarm2 = C.new(64, 10, 0), Crane = C.new() })[name]
			local low, mid = math.huge, V.zero
			local parts = {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, d)
					low = math.min(low, d.CFrame.Position.Y - d.Size.Y / 2)
					mid += d.CFrame.Position
				end
			end
			mid /= #parts
			for _, d in parts do
				d.CFrame = to * C.new(-mid.X, -low, -mid.Z) * d.CFrame
			end
		end
	end
elseif row == "saucer" then
	put(Plane.build("saucer", look({ team = 1 })), 12)
	put(Plane.build("saucer", look({ team = 2, paint = "p_sky", decal = "d_star" }), { gear = true }), 12)
	put(Plane.build("saucer", look({ team = Paints.Crumbs })), 12)
elseif row == "train" then
	x = 0
	for _, car in h.require("Shared/TrainModel").show() do
		car.PrimaryPart.CFrame = C.new(0, 0, car:GetAttribute("ShowZ"))
		car.Parent = folder
	end
else
	local Op = h.require("Client/OpModels") -- any other row is a list of its kinds: rexy, egg+key
	for i, kind in string.split(row, "+") do
		local w = string.split(kind, ":") -- rexy:asleep:1, motherduck:open:1
		local how = { clock = 0, bite = 0.3 }
		if w[2] then
			how[w[2]] = tonumber(w[3])
		end
		local rig = Op.build(w[1], true)
		rig.pose(C.new((i - 1) * 11, 0, 0), how)
	end
	h.workspace:FindFirstChild("OpModels").Parent = folder
end
settle(folder)
print(dump(folder, out))
