--!nocheck
-- Any room can be a team's home: six planes launch from it at once, hands off, in the worst wind, and all fly clear.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V, V2 = h.env.Vector3, h.env.Vector2
local Layout = h.require("Shared/Layout")
local Flight = h.require("Shared/Flight")
local Collide = h.require("Shared/Collide")
local RoomRules = h.require("Shared/RoomRules")
local Planes = h.require("Shared/Config/Flight").Planes
local Match = h.require("Shared/Config/Match")
h.require("Server/Services/HouseBuilder").init({})

local HANDS_OFF = 1.2 -- seconds before a new pilot has to do anything
local problems = {}
local function bad(...)
	table.insert(problems, string.format(...))
end
local KIND = { Kitchen = "steam", Hallway = "door", Living = "fan" }
-- calm, and the middle of a blow in every timetable
local function winds(room)
	local list = { { t = -1, table = 1 } }
	for i, e in Match.RoomEvents do
		local k = e[KIND[room]]
		table.insert(list, { t = k.first + math.min(2, k.length / 2), table = i })
	end
	return list
end
local function hands(shelf, stats, wind)
	local s, path = Flight.new(shelf.cf, stats.speed * Match.Respawn.launchSpeed), {}
	local hit = nil
	for i = 1, math.floor(HANDS_OFF * 60) do
		local air = RoomRules.wind(s.position, if wind.t < 0 then -1 else wind.t + i / 60, wind.table)
		if Flight.step(s, { steer = V2.zero, boost = false, roll = 0, brake = false }, stats, 1 / 60, Collide.cast, air) then
			hit = hit or s.position
		end
		table.insert(path, s.position)
	end
	return path, hit
end
local function doorway(p) -- studs to the nearest opening's hole
	local best, id = math.huge, nil
	for _, o in Layout.Openings do
		local d = p - o.position
		local half = o.size / 2
		local out =
			V.new(math.max(0, math.abs(d.X) - half.X), math.max(0, math.abs(d.Y) - half.Y), math.max(0, math.abs(d.Z) - half.Z)).Magnitude
		if out < best then
			best, id = out, o.id
		end
	end
	return best, id
end

for _, room in Layout.Rooms do
	local good = {}
	for i, shelf in Layout.Shelves do
		if shelf.room == room.id then
			local ok = true
			for id, stats in Planes do
				for _, w in winds(room.id) do
					local _, hit = hands(shelf, stats, w)
					if hit then
						ok = false
						bad(
							"%s shelf %d: %s hits something at (%.0f, %.0f, %.0f) in %s",
							room.id,
							i,
							id,
							hit.X,
							hit.Y,
							hit.Z,
							if w.t < 0 then "calm air" else "the wind"
						)
					end
				end
			end
			local d, id = doorway(shelf.cf.Position)
			if d < 16 then
				ok = false
				bad("%s shelf %d is %.0f studs from the way through %s", room.id, i, d, id)
			end
			if ok then
				table.insert(good, i)
			end
		end
	end
	-- all of them at once: slowest and fastest side by side
	local closest = math.huge
	for x, a in good do
		for y, b in good do
			if x ~= y then
				for _, w in winds(room.id) do
					local p, q = hands(Layout.Shelves[a], Planes.bumble, w), hands(Layout.Shelves[b], Planes.dart, w)
					for k = 1, #p do
						local d = (p[k] - q[k]).Magnitude
						closest = math.min(closest, d)
						if d < Planes.bumble.radius + Planes.dart.radius + 3 then
							bad("%s shelves %d and %d fly into each other", room.id, a, b)
							break
						end
					end
				end
			end
		end
	end
	print(string.format("%s: %d safe launch shelves, never closer than %.0f studs", room.id, #good, closest))
	if #good < 7 then
		bad("%s needs 7 safe shelves: six planes and one to spare", room.id)
	end
end
for _, p in problems do
	print("  " .. p)
end
assert(#problems == 0, #problems .. " problems with the launch shelves")
print("launch ok")
