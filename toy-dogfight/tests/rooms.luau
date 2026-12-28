--!nocheck
-- Capture rules, match clock, room events, launch rooms and team splitting.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V = h.env.Vector3
local R = h.require("Shared/RoomRules")
local Layout = h.require("Shared/Layout")
local C = h.require("Shared/Config/Match")

local function same(r, progress, owner, what)
	assert(math.abs(r.progress - progress) < 1e-6 and r.owner == owner, `{what}: {r.progress} owner {r.owner}, wanted {progress} owner {owner}`)
end
do -- one pass off, one pass on; both ways
	for team = 1, 2 do
		local sign = if team == 1 then -1 else 1
		local r = R.new(3 - team)
		same(r, -sign, 3 - team, "start")
		local p = R.pass(r, team, false, false)
		same(r, 0, 0, "first pass")
		assert(p.moved and p.darkened and not p.captured)
		p = R.pass(r, team, false, false)
		same(r, sign, team, "second pass")
		assert(p.captured and not R.pass(r, team, false, false).moved, "a full room ignores its own team")
	end
	local dark = R.new(0)
	assert(R.pass(dark, 1, false, false).captured, "a dark room needs one")
end
do -- contested: four passes; the owner keeps scoring until 0
	local r = R.new(2)
	R.pass(r, 1, true, false)
	same(r, 0.5, 2, "contested 1")
	assert(R.pass(r, 1, true, false).darkened)
	same(r, 0, 0, "contested 2")
	R.pass(r, 1, true, false)
	same(r, -0.5, 0, "contested 3")
	assert(R.pass(r, 1, true, false).captured)
	-- a defender's pass undoes one
	R.pass(r, 2, true, false)
	assert(R.pass(r, 1, true, false).moved)
	same(r, -1, 1, "defended")
end
do -- the underdog flips a room in one clean pass, two contested
	local r = R.new(1)
	assert(R.pass(r, 2, false, true).captured)
	same(r, 1, 2, "underdog")
	r = R.new(1)
	R.pass(r, 2, true, true)
	same(r, 0, 0, "underdog contested")
	assert(R.pass(r, 2, true, true).captured)
	assert(R.underdog(120, false) and not R.underdog(119, false) and R.underdog(80, true) and not R.underdog(75, true), "underdog gap")
end
do -- drift
	local r = R.new(2)
	R.pass(r, 1, true, false)
	R.drift(r, 9.9)
	same(r, 0.5, 2, "waits")
	for _ = 1, 60 do
		R.drift(r, 0.1)
	end
	same(r, 1, 2, "back to its owner")
	r = R.new(0)
	R.pass(r, 1, true, false)
	for _ = 1, 200 do
		R.drift(r, 0.1)
	end
	same(r, 0, 0, "a dark room goes back to dark")
end
do -- through the ring, not round it
	for _, s in Layout.Switches do
		local c, a = s.cf.Position, s.cf.LookVector
		local edge = s.cf.RightVector * (s.radius + C.Capture.ringForgive - 0.1)
		assert(R.crossed(c - a * 3, c + a * 3, s) and R.crossed(c + a * 3, c - a * 3, s), "either side")
		assert(R.crossed(c - a + edge, c + a + edge, s), "wingtip")
		assert(not R.crossed(c - a + edge * 1.05, c + a + edge * 1.05, s), "outside")
		assert(not R.crossed(c - a * 5, c - a, s) and not R.crossed(c + a, c + a, s), "not through")
	end
end
do -- clock and homes
	assert(R.clock("Warmup", 10, 5) == -1 and R.clock("Results", 10, 5) == -1)
	assert(R.clock("Playing", 1240, 1000) == 0 and R.clock("Playing", 1240, 1100) == 100)
	assert(R.clock("Finale", 1300, 1240) == 240 and R.clock("Finale", 1300, 1300) == 300)
	local r1, b1 = R.homes(1)
	local r2, b2 = R.homes(2)
	assert(r1 == "Kitchen" and b1 == "Living" and r2 == b1 and b2 == r1, "homes swap")
end
do -- room events: signalled, on time, over again, and quiet outside a match
	for kind, e in C.RoomEvents do
		local on, power = R.event(kind, e.first + e.length / 2)
		assert(on and power == 1, kind)
		assert(not R.event(kind, e.first - 0.1) and not R.event(kind, e.first + e.length + 0.1) and not R.event(kind, -1), kind .. " off")
		local _, _, warn = R.event(kind, e.first - 1)
		assert(warn, kind .. " warns")
		assert(R.event(kind, e.first + e.every + 1), kind .. " returns")
	end
	local steam, fan = R.EventPlace.steam, R.EventPlace.fan
	assert(R.wind(steam + V.new(0, 12, 0), 30).Y > 35, "steam lifts")
	assert(R.wind(steam + V.new(0, 12, 0), 38).Magnitude == 0 and R.wind(steam + V.new(40, 12, 0), 30).Magnitude == 0, "only there and then")
	local w = R.wind(fan + V.new(30, -20, 0), 48)
	assert(math.abs(w.Z) > 20 and w.Y < -5, "fan swirls and pushes down")
	assert(math.abs(R.wind(V.new(0, 40, -60), 60).Z) > 30, "the front door blows")
	assert(R.blades(fan, 48, 4) and not R.blades(fan, 10, 4) and not R.blades(fan - V.new(0, 20, 0), 48, 4), "blades")
end
do -- launching
	local owners = { Kitchen = 1, Hallway = 0, Living = 2 }
	assert(R.launchRoom(1, V.new(200, 50, 0), owners, "Kitchen") == "Kitchen")
	owners.Hallway = 1
	assert(R.launchRoom(1, V.new(200, 50, 0), owners, "Kitchen") == "Hallway", "nearest lit room")
	assert(R.launchRoom(2, V.new(0, 50, 0), { Kitchen = 1, Hallway = 1, Living = 1 }, "Living") == "Living", "home when nothing is lit")
	for _, room in Layout.Rooms do
		local at = Layout.Shelves[R.shelf(room.id, {}, 0.5)]
		assert(at.room == room.id and R.roomAt(at.cf.Position) == room.id)
		local all = {}
		for _, s in Layout.Shelves do
			if s.room == room.id and s ~= at then
				table.insert(all, s.cf.Position)
			end
		end
		local pick = R.shelf(room.id, all, 0.9)
		assert(Layout.Shelves[pick].room == room.id, "always a shelf, however crowded")
	end
end
do -- teams: squads whole, people even
	h.stubModule("Server/Services/none", {})
	local Slots = h.require("Server/Services/Slots")
	local random = h.env.Random.new(3)
	for _ = 1, 300 do
		local groups, people = {}, 0
		while people < random:NextInteger(1, 12) do
			local size = math.min(random:NextInteger(1, 3), 12 - people)
			table.insert(groups, { size = size, level = random:NextInteger(1, 40) * size, red = random:NextInteger(0, size), members = {} })
			people += size
		end
		local count = { 0, 0 }
		local singles = true
		for i, team in Slots.split(groups, 6) do
			count[team] += groups[i].size
			singles = singles and groups[i].size == 1
		end
		assert(count[1] + count[2] == people and count[1] <= 6 and count[2] <= 6, "everyone seated")
		assert(math.abs(count[1] - count[2]) <= (if singles then 1 else 3), "even")
	end
end
print("rooms ok")
