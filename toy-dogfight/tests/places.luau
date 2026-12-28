--!nocheck
-- Bases, toys, household things and job places (docs/MISSIONS.md 8) against the real solids: clear for their size,
-- standing on something, in plain sight, and never where a plane launches.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V = h.env.Vector3
local Layout = h.require("Shared/Layout")
h.require("Server/Services/HouseBuilder").init({})
local house = h.workspace.House

local problems = {}
local function bad(...)
	table.insert(problems, string.format(...))
end
local function show(p)
	return string.format("(%.0f, %.0f, %.0f)", p.X, p.Y, p.Z)
end
local solids = {}
for _, d in house:GetDescendants() do
	if d:IsA("BasePart") and d.CanQuery then
		local owner, up = nil, d
		while up and up ~= house and not owner do
			owner = up:GetAttribute("Smash")
			up = up.Parent
		end
		table.insert(
			solids,
			{ inv = d.CFrame:Inverse(), half = d.Size / 2, inst = d, owner = owner, round = d:IsA("Part") and d.Shape.Name or "Block" }
		)
	end
end
-- nearest solid to a point, leaving out a thing's own walls
local function nearest(p, own)
	local best, who = math.huge, nil
	for _, s in solids do
		if s.owner ~= own or not own then
			local o = s.inv * p
			local d
			if s.round == "Ball" then
				d = math.max(0, o.Magnitude - s.half.X)
			elseif s.round == "Cylinder" then
				d = math.sqrt(math.max(0, math.sqrt(o.Y ^ 2 + o.Z ^ 2) - s.half.Y) ^ 2 + math.max(0, math.abs(o.X) - s.half.X) ^ 2)
			else
				d = V.new(
					math.max(0, math.abs(o.X) - s.half.X),
					math.max(0, math.abs(o.Y) - s.half.Y),
					math.max(0, math.abs(o.Z) - s.half.Z)
				).Magnitude
			end
			if d < best then
				best, who = d, s.inst
			end
		end
	end
	return best, who
end
local function clear(label, p, radius, own)
	local d, who = nearest(p, own)
	if d < radius - 0.05 then
		bad("%s at %s has %.1f of %.0f studs, %s.%s", label, show(p), d, radius, who.Parent.Name, who.Name)
	end
end
local function lane(label, a, b, radius)
	local n = math.max(1, math.ceil((b - a).Magnitude / 3))
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		local d, who = nearest(p)
		if d < radius - 0.05 then
			bad("%s at %s has %.1f of %.0f studs, %s.%s", label, show(p), d, radius, who.Parent.Name, who.Name)
			return
		end
	end
end
local function floorUnder(label, p, most)
	local hit = h.workspace:Raycast(p, V.new(0, -most, 0))
	if not hit then
		bad("%s at %s stands on nothing", label, show(p))
	end
	return hit and p.Y - hit.Position.Y
end
-- how many flying places within reach see it
local function seen(label, p, own)
	local n = 0
	for _, nav in Layout.Nav do
		local d = nav.position - p
		if d.Magnitude < 130 then
			local hit = h.workspace:Raycast(nav.position, p - nav.position)
			local close = hit and (hit.Position - p).Magnitude < 14
			if not hit or close then
				n += 1
			end
		end
	end
	if n < 3 then
		bad("%s at %s is seen from only %d places", label, show(p), n)
	end
	return n
end

-- targets ----------------------------------------------------------------------------------------------------
local ids, marked = {}, {}
for _, d in house:GetDescendants() do
	local id = d:GetAttribute("Smash")
	if id then
		assert(not marked[id], "two house models are " .. id)
		marked[id] = d
	end
end
for _, t in Layout.Toys do
	assert(not ids[t.id], t.id)
	ids[t.id] = true
	if t.kind == "blimp" then
		lane(t.id, t.position, t.to, t.radius)
	else
		lane(t.id, t.position, t.to or t.position, 6)
		floorUnder(t.id, t.position, 12)
	end
	seen(t.id, t.position)
end
local per = {}
for _, t in Layout.Smash do
	assert(not ids[t.id] and string.match(t.id, "^%w+_%w+$"), t.id)
	ids[t.id] = true
	per[t.room] = (per[t.room] or 0) + 1
	if marked[t.id] then
		local near = math.huge
		for _, d in marked[t.id]:GetDescendants() do
			if d:IsA("BasePart") then
				near = math.min(near, (d.CFrame.Position - t.position).Magnitude)
			end
		end
		if near > t.radius then
			bad("%s: the house model is %.0f studs away", t.id, near)
		end
	else
		clear(t.id, t.position, 3.9)
		local up = floorUnder(t.id, t.position, 13)
		print(string.format("%-20s drawn by clients, %.1f above its surface", t.id, up or -1))
	end
	seen(t.id, t.position)
end
for id in marked do
	assert(ids[id], id .. " is marked but not in Layout.Smash")
end
assert(#Layout.Toys == 9 and #Layout.Smash == 28 and per.Kitchen == 10 and per.Hallway == 8 and per.Living == 10, "how many")

-- bases ---------------------------------------------------------------------------------------------------------
local ways = { Kitchen = { "KitchenDoor", "Hatch", "DuctKitchen" }, Living = { "Arch", "Gallery", "DuctLiving" } }
assert(#Layout.Bases == 2, "two bases")
for _, b in Layout.Bases do
	local part = house:FindFirstChild("Fort_" .. b.room, true)
	assert(
		part
			and part.CanQuery
			and part.Transparency == 1
			and (part.Size - b.half * 2).Magnitude < 0.01
			and (part.CFrame.Position - b.cf.Position).Magnitude < 0.01,
		"fort wall " .. b.room
	)
	-- the stage is empty: nothing at all inside the box, seen or not
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") and d ~= part and d.Transparency < 1 then
			local o = b.cf:PointToObjectSpace(d.CFrame.Position)
			if math.abs(o.X) < b.half.X - 1 and math.abs(o.Y) < b.half.Y - 0.6 and math.abs(o.Z) < b.half.Z - 1 then
				bad("%s.%s stands inside the fort %s", d.Parent.Name, d.Name, b.room)
			end
		end
	end
	for _, o in Layout.Openings do
		if table.find(ways[b.room], o.id) then
			local n = 0
			for x = -1, 1 do
				for y = -1, 1 do
					local to = b.cf * V.new(x * b.half.X * 0.8, y * b.half.Y * 0.8, 0)
					local hit = h.workspace:Raycast(o.position, (to - o.position) * 1.1)
					if hit and hit.Instance == part then
						n += 1
					end
				end
			end
			print(string.format("fort %s from %s: %d of 9", b.room, o.id, n))
			if n < 5 then
				bad("fort %s is hidden from %s", b.room, o.id)
			end
		end
	end
	clear("plan " .. b.room, b.plan, 8)
	clear("toaster " .. b.room, b.toaster, 7)
	seen("toaster " .. b.room, b.toaster)
end

-- jobs -------------------------------------------------------------------------------------------------------------
clear("jar", Layout.Jobs.hook, 14)
for i = 0, 15 do
	local a = i * math.pi / 8
	clear("boat", Layout.Jobs.pool + V.new(math.cos(a) * 17, 6, math.sin(a) * 17), 5)
	local rim = Layout.Jobs.pool + V.new(math.cos(a) * 26, 3, math.sin(a) * 26)
	clear("pool", rim, 1)
end
local route = Layout.Jobs.route
for i = 1, #route - 1 do
	lane("route " .. i, route[i], route[i + 1], 10)
end
for _, way in { { 2, #route, 1 }, { #route - 1, 1, -1 } } do
	local length = 0
	for i = way[1], way[2] - way[3], way[3] do
		length += (route[i + way[3]] - route[i]).Magnitude
	end
	print(string.format("bomber: %.0f studs", length))
	assert(length > 270 and length < 320, "about 10 studs a second")
end

-- launches ------------------------------------------------------------------------------------------------------------
local west, east = 0, 0
for i, s in Layout.Shelves do
	local at = s.cf.Position
	if s.room == "Hallway" then
		west += if at.X <= 0 then 1 else 0
		east += if at.X >= 0 then 1 else 0
	end
	for _, list in { Layout.Toys, Layout.Smash } do
		for _, t in list do
			if (t.position - at).Magnitude < t.radius + 5 or (t.to and (t.to - at).Magnitude < t.radius + 5) then
				bad("shelf %d starts inside %s", i, t.id)
			end
		end
	end
end
print(string.format("hallway launch shelves: %d on the kitchen half, %d on the living room half", west, east))
if west < 5 or east < 5 then
	bad("each half of the hallway needs 5 shelves")
end

for _, p in problems do
	print("  " .. p)
end
assert(#problems == 0, #problems .. " problems with the places")
print("places ok")
