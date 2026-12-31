--!nocheck
-- lune run tools/harness/dump_house.luau build/house.json [toys|-] [partsgarden|-] [Map] [soft|full|all]
--   Map: House when left out, or ToyStore, Bathroom, Museum
-- toys: also what clients draw in it: the forts, the guards, the blimp and the household things.
local process = require("@lune/process")
local h = require("../harness").new({ side = "server" })
h.require("Server/House/Garden").pretend = process.args[3] ~= "partsgarden"
local MAP = process.args[4] or "House"
if process.args[5] == "soft" or process.args[5] == "full" or process.args[5] == "all" then
	require("../harness/soft")(h, nil, ({ full = "furniture", all = "all" })[process.args[5]]) -- with the rounded meshes of Shared/Soft; full: the furniture too; all: the rest as well
end
h.require("Shared/Layout").use(MAP)
local house = h.require("Server/Services/HouseBuilder").build()
for _, room in house:GetChildren() do
	local n = 0
	for _, d in room:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	print(room.Name, n)
end
if process.args[2] == "toys" then
	local ToyModel, Layout = h.require("Shared/ToyModel"), h.require("Shared/Layout")
	local CF, V = h.env.CFrame, h.env.Vector3
	local folder = h.env.Instance.new("Folder")
	local function settle(from, moved)
		for _, j in from:GetChildren() do
			if j:IsA("JointInstance") and not moved[j.Part1] then
				moved[j.Part1] = true
				j.Part1.CFrame = from.CFrame * j.C0 * j.C1:Inverse()
				settle(j.Part1, moved)
			end
		end
	end
	local function put(kind, look, cf)
		if not ToyModel.Kinds[kind] then
			print("no ToyModel yet:", kind)
			return
		end
		local m = ToyModel.build(kind, look)
		ToyModel.place(m, cf)
		settle(m.PrimaryPart, {})
		m.Parent = folder
	end
	for i, b in Layout.Bases do
		put("base", { team = i, scale = 0.65 }, b.cf * CF.new(0, -b.half.Y, 0))
	end
	local owned = {}
	for _, d in house:GetDescendants() do
		if d:GetAttribute("Smash") then
			owned[d:GetAttribute("Smash")] = true
		end
	end
	house.Parent = h.workspace
	local function ground(p)
		local hit = h.workspace:Raycast(p, V.new(0, -16, 0))
		return hit and hit.Position or p
	end
	for _, t in Layout.Toys do
		local team = t.room == "Kitchen" and 1 or t.room == "Living" and 2 or 0
		local at = t.to and t.position:Lerp(t.to, 0.6) or t.position
		if t.kind == "blimp" then
			put("blimp", {}, CF.new(at))
		else
			put(t.kind, { team = team, scale = 1.3 }, CF.new(ground(at)) * CF.Angles(0, t.room == "Living" and math.pi / 2 or -math.pi / 2, 0))
		end
	end
	for _, t in Layout.Smash do
		if not owned[t.id] then
			put(t.kind, {}, CF.new(ground(t.position)) * CF.Angles(0, (t.room == "Living" and t.position.Z < 50 and t.position.Z > 0 or t.position.Z > 50) and 0 or math.pi, 0))
		end
	end
	-- the chase views of house_views.json: a red plane 24 studs ahead of the camera, a blue one beyond it
	local PlaneModel = h.require("Shared/PlaneModel")
	for _, v in if MAP ~= "House" then {} else require("@lune/serde").decode("json", require("@lune/fs").readFile("tools/blender/house_views.json")) do
		if string.sub(v.name, 1, 6) == "chase_" then
			local from, to = V.new(table.unpack(v.from)), V.new(table.unpack(v.at))
			local dir = (to - from).Unit
			local flat = V.new(dir.X, 0, dir.Z).Unit
			local right = V.new(-flat.Z, 0, flat.X)
			for team, spot in { from + dir * 24 - V.new(0, 1.5, 0), from + dir * 62 + right * 9 + V.new(0, 3, 0) } do
				local m = PlaneModel.build("sprout", { paint = "", decal = "", trail = "", burst = "", propeller = "", team = team })
				local look = if team == 1 then flat else (flat + right * 0.7).Unit
				ToyModel.place(m, CF.fromMatrix(spot, look:Cross(V.yAxis).Unit, V.yAxis, -look) * CF.Angles(0, 0, if team == 1 then -0.25 else 0.4))
				settle(m.PrimaryPart, {})
				m.Parent = folder
			end
		end
	end
	folder.Name = "Toys"
	folder.Parent = house
end
-- There is no Terrain here: the garden's lumps go to <out>.terrain.json, and render_dump.py models them. "partsgarden" keeps
-- the version made of parts instead.
if process.args[3] ~= "partsgarden" and MAP == "House" then
	local lumps = {}
	for _, l in h.require("Server/House/Garden").earth() do
		table.insert(lumps, { m = l.m.Name, at = { l.at.X, l.at.Y, l.at.Z }, r = l.r, size = l.size and { l.size.X, l.size.Y, l.size.Z } })
	end
	require("@lune/fs").writeFile((process.args[1] or "build/house.json") .. ".terrain.json", require("@lune/serde").encode("json", lumps))
end
print("parts, lights:", require("./dump")(house, process.args[1] or "build/house.json"))
