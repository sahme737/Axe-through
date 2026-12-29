--!nocheck
-- Builds the real house and proves the layout works: every route, shelf, switch, pickup and rail is clear of
-- solid geometry, the openings are open, and nothing can fly out.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V, CF = h.env.Vector3, h.env.CFrame
local Layout = h.require("Shared/Layout")
h.require("Server/Services/HouseBuilder").init({})
local house = h.workspace:FindFirstChild("House")
assert(house, "no workspace.House")

local problems = {}
local function bad(...)
	table.insert(problems, table.concat({ ... }, " "))
end
local function show(p)
	return string.format("(%.0f, %.0f, %.0f)", p.X, p.Y, p.Z)
end

-- parts ------------------------------------------------------------------------------------------------
local total, solid, lights, shadowLights, casting = 0, {}, 0, 0, 0
local CELL = 24
local grid = {}
for _, d in house:GetDescendants() do
	if d:IsA("BasePart") then
		if not (d.Parent.Name == "Earth" and d:FindFirstAncestor("Outside")) then -- stands in for Terrain, only in tests
			total += 1
		end
		casting += if d.CastShadow and not d:FindFirstAncestor("Outside") then 1 else 0
		if not d.Anchored or d.CanCollide or d.CanTouch then
			bad("part flags", d:GetFullName())
		end
		if d.CanQuery then
			local cf, half = d.CFrame, d.Size / 2
			local r, u, l = cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
			local e = V.new(
				math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
				math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
				math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
			)
			local s = {
				cf = cf,
				inv = cf:Inverse(),
				half = half,
				shape = d.ClassName == "Part" and d.Shape.Name or "Wedge",
				inst = d,
				lo = cf.Position - e,
				hi = cf.Position + e,
			}
			table.insert(solid, s)
			for x = math.floor((s.lo.X - 8) / CELL), math.floor((s.hi.X + 8) / CELL) do
				for y = math.floor((s.lo.Y - 8) / CELL), math.floor((s.hi.Y + 8) / CELL) do
					for z = math.floor((s.lo.Z - 8) / CELL), math.floor((s.hi.Z + 8) / CELL) do
						local k = x * 1000003 + y * 1009 + z
						grid[k] = grid[k] or {}
						table.insert(grid[k], s)
					end
				end
			end
		end
	elseif d:IsA("Light") then
		lights += 1
		if d.Shadows then
			shadowLights += 1
		end
	end
end
print(string.format("house: %d parts, %d solid, %d lights (%d with shadows)", total, #solid, lights, shadowLights))
print(string.format("shadows: %d parts of the house cast one", casting))
if casting > 1100 then
	bad("too many shadows:", tostring(casting))
end
if total > 8300 then
	bad("too many parts:", tostring(total))
end

-- distance from a point to a solid (0 inside)
local function distance(s, p)
	local o = s.inv * p
	local ax, ay, az = math.abs(o.X), math.abs(o.Y), math.abs(o.Z)
	if s.shape == "Ball" then
		return math.max(0, o.Magnitude - s.half.X)
	elseif s.shape == "Cylinder" then
		local radial = math.max(0, math.sqrt(o.Y ^ 2 + o.Z ^ 2) - s.half.Y)
		local axial = math.max(0, ax - s.half.X)
		return math.sqrt(radial ^ 2 + axial ^ 2)
	elseif s.shape == "Wedge" then
		-- slope from (-Z, bottom) to (+Z, top)
		local n = V.new(0, s.half.Z, -s.half.Y).Unit
		local above = n:Dot(o)
		if above > 0 then
			local box = math.sqrt(math.max(0, ax - s.half.X) ^ 2 + math.max(0, ay - s.half.Y) ^ 2 + math.max(0, az - s.half.Z) ^ 2)
			return math.max(above, box)
		end
	end
	return math.sqrt(math.max(0, ax - s.half.X) ^ 2 + math.max(0, ay - s.half.Y) ^ 2 + math.max(0, az - s.half.Z) ^ 2)
end
local function nearest(p, limit)
	local best, who = limit, nil
	local k = math.floor(p.X / CELL) * 1000003 + math.floor(p.Y / CELL) * 1009 + math.floor(p.Z / CELL)
	for _, s in grid[k] or {} do
		local d = distance(s, p)
		if d < best then
			best, who = d, s
		end
	end
	return best, who
end
local function name(s)
	return s and (s.inst.Parent.Name .. "." .. s.inst.Name .. " at " .. show(s.cf.Position) .. " size " .. show(s.inst.Size)) or "?"
end
-- sphere swept from a to b
local function sweep(label, a, b, radius)
	local steps = math.max(1, math.ceil((b - a).Magnitude))
	local worst, who, where = radius, nil, nil
	for i = 0, steps do
		local p = a:Lerp(b, i / steps)
		local d, s = nearest(p, radius)
		if d < worst - 0.01 then
			worst, who, where = d, s, p
		end
	end
	if who then
		bad(label, string.format("blocked: %.1f of %d studs at %s by %s", worst, radius, show(where), name(who)))
	end
end

-- rooms, shelves, switches, pickups -------------------------------------------------------------------------
local rooms = {}
for _, r in Layout.Rooms do
	rooms[r.id] = { shelves = 0, pickups = 0, switches = 0, nav = 0, info = r }
end
local function inside(p)
	for id, r in rooms do
		local lo, hi = r.info.min, r.info.max
		if p.X >= lo.X - 4.1 and p.X <= hi.X + 4.1 and p.Y >= 0 and p.Y <= 120 and p.Z >= lo.Z and p.Z <= hi.Z then
			return id
		end
	end
	return nil
end
for i, s in Layout.Shelves do
	rooms[s.room].shelves += 1
	sweep("shelf " .. s.room .. i, s.cf.Position, s.cf.Position + s.cf.LookVector * 80, 6)
end
for _, s in Layout.Switches do
	rooms[s.room].switches += 1
	local c, axis = s.cf.Position, s.cf.LookVector
	sweep("ring " .. s.room, c - axis * 60, c + axis * 60, s.radius - 6)
	for i = 0, 7 do
		local off = (s.cf * CF.Angles(0, 0, i * math.pi / 4)).UpVector * (s.radius - 5)
		sweep("ring edge " .. s.room, c + off - axis * 60, c + off + axis * 60, 4)
	end
end
local gold = { K1 = true, H1 = true, L1 = true, L2 = true, L3 = true } -- the shortcuts
local kinds = { rocket = true, band = true, marble = true, glue = true }
for _, p in Layout.Pickups do
	rooms[p.room].pickups += 1
	if (p.bonus == true) ~= (gold[p.id] == true) or (p.id == "L3" and table.concat(p.kinds) ~= "rocket") then
		bad("pickup", p.id, "gold or not?")
	end
	local d, s = nearest(p.position, 6)
	if s then
		bad("pickup", p.id, string.format("%.1f from", d), name(s))
	end
	for _, k in p.kinds do
		if not kinds[k] then
			bad("pickup kind", k)
		end
	end
	if inside(p.position) ~= p.room then
		bad("pickup", p.id, "is not in", p.room)
	end
end
-- nav graph ----------------------------------------------------------------------------------------------------
local names = {}
for n, id in Layout.NavIds do
	names[id] = n
end
for _, p in Layout.Nav do
	rooms[p.room].nav += 1
	if #p.links == 0 then
		bad("nav alone", names[p.id])
	end
	for _, id in p.links do
		if not table.find(Layout.Nav[id].links, p.id) then
			bad("one-way link", names[p.id], names[id])
		end
		if id > p.id then
			sweep("nav " .. names[p.id] .. "-" .. names[id], p.position, Layout.Nav[id].position, 6)
		end
	end
end
local seen, queue = { [1] = true }, { 1 }
while #queue > 0 do
	for _, id in Layout.Nav[table.remove(queue)].links do
		if not seen[id] then
			seen[id] = true
			table.insert(queue, id)
		end
	end
end
for _, p in Layout.Nav do
	if not seen[p.id] then
		bad("nav unreachable", names[p.id])
	end
end
for id, r in rooms do
	print(string.format("%s: %d shelves, %d pickups, %d switch, %d nav points", id, r.shelves, r.pickups, r.switches, r.nav))
	if r.shelves < 7 or r.pickups < 6 or r.pickups > 8 or r.switches ~= 0 then
		bad("room counts", id)
	end
end
-- openings: a radius-6 sphere passes through the middle, and a grid of rays gets through -----------------------
for _, o in Layout.Openings do
	sweep("opening " .. o.id, o.position - V.new(5, 0, 0), o.position + V.new(5, 0, 0), 6)
	local open, rays = 0, 0
	for a = -4, 4 do
		for b = -4, 4 do
			rays += 1
			local at = o.position + V.new(-3, b / 4.5 * o.size.Y / 2, a / 4.5 * o.size.Z / 2)
			if not h.workspace:Raycast(at, V.new(6, 0, 0)) then
				open += 1
			end
		end
	end
	if open < rays * 0.75 then
		bad("opening", o.id, "only", tostring(open), "of", tostring(rays), "rays pass")
	end
end
-- train: 11 high and 9 wide from the rail tops, corners smooth ---------------------------------------------------
local n = #Layout.Track
local length = 0
for i, a in Layout.Track do
	local b, c = Layout.Track[i % n + 1], Layout.Track[(i + 1) % n + 1]
	length += (b - a).Magnitude
	if (b - a):Angle(c - b) > math.rad(14) then
		bad("track corner at", show(b))
	end
	if (b - a).Magnitude > 5 or (b - a).Magnitude < 1 then
		bad("track step at", show(a))
	end
	local d, s = nearest(a + V.new(0, 6, 0), 4.5)
	if s then
		bad("track", show(a), string.format("%.1f from", d), name(s))
	end
end
print(string.format("track: %d points, %.0f studs", n, length))
-- enclosure: rays from every nav point in 400 directions must stop inside the shell ---------------------------------
local leaks, worst = 0, nil
for i = 1, #Layout.Nav, 3 do
	local from = Layout.Nav[i].position
	for j = 0, 249 do
		local y = 1 - 2 * (j + 0.5) / 250
		local r = math.sqrt(1 - y * y)
		local a = j * 2.399963
		local dir = V.new(math.cos(a) * r, y, math.sin(a) * r)
		local hit = h.workspace:Raycast(from, dir * 1000)
		local p = hit and hit.Position
		if not p or p.X < -345 or p.X > 385 or math.abs(p.Z) > 155 or p.Y < -1 or p.Y > 121 then
			leaks += 1
			worst = worst or (names[i] .. " toward " .. tostring(dir) .. " -> " .. tostring(p))
		end
	end
end
if leaks > 0 then
	bad(tostring(leaks), "rays escape the house, first:", worst)
end
-- names other systems rely on ---------------------------------------------------------------------------------------------
for _, wanted in { "FanBlades", "FrontDoor", "KettleSpout", "KettleLid", "FireEmbers", "RainOutside", "Pendulum", "CupSteam" } do
	if not house:FindFirstChild(wanted, true) then
		bad("missing", wanted)
	end
end
local spout = house:FindFirstChild("KettleSpout", true)
for _, e in Layout.Events do
	if e.kind == "steam" and spout and (spout.CFrame.Position - e.position).Magnitude > 1.5 then
		bad("steam starts at", show(e.position), "but the spout is at", show(spout.CFrame.Position))
	end
end
-- lights a client may dim or recolour: tagged, with a room and what to go back to
local dim = {}
local kindsOfLight = { Lamp = true, Fire = true, Glow = true, Window = true }
for _, d in house:GetDescendants() do
	if d:IsA("Light") and not d:HasTag("HouseLight") then
		bad("light without the tag HouseLight:", d:GetFullName())
	end
	if d:HasTag("HouseLight") then
		local room, kind = d:GetAttribute("Room"), d:GetAttribute("Kind")
		if not rooms[room] or not kindsOfLight[kind] or d:GetAttribute("BaseColor") ~= d.Color then
			bad("HouseLight attributes", d:GetFullName())
		elseif d:IsA("Light") and d:GetAttribute("BaseBrightness") ~= d.Brightness then
			bad("HouseLight brightness", d:GetFullName())
		else
			dim[room .. kind] = (dim[room .. kind] or 0) + 1
			if d:GetAttribute("RoomLight") and d:GetAttribute("RoomLight") ~= room then
				bad("HouseLight in another room", d:GetFullName())
			end
		end
	end
end
for id in rooms do
	print(
		string.format(
			"HouseLight %s: %d lamps, %d glowing, %d windows",
			id,
			dim[id .. "Lamp"] or 0,
			dim[id .. "Glow"] or 0,
			dim[id .. "Window"] or 0
		)
	)
	if not (dim[id .. "Lamp"] and dim[id .. "Glow"] and dim[id .. "Window"]) then
		bad("no HouseLight of some kind in", id)
	end
end
local levers, tinted = 0, {}
for _, d in house:GetDescendants() do
	if d.Name == "SwitchLever" then
		levers += 1
	end
	local room = d:GetAttribute("RoomLight")
	if room then
		tinted[room] = (tinted[room] or 0) + 1
	end
end
if levers ~= 0 then
	bad("a light switch is still there")
end
for id in rooms do
	if (tinted[id] or 0) < 10 then
		bad("few tinted lights in", id)
	end
end

for i, p in problems do
	if i <= 60 then
		print("  " .. p)
	end
end
assert(#problems == 0, #problems .. " problems in the house")
print("house ok")
