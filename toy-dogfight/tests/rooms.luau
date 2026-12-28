--!nocheck
-- Match clock, homes, shows of the house, launch shelves and team splitting.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V = h.env.Vector3
local R = h.require("Shared/RoomRules")
local Layout = h.require("Shared/Layout")
local C = h.require("Shared/Config/Match")

do -- clock and homes
	assert(R.clock("Warmup", 10, 5) == -1 and R.clock("Results", 10, 5) == -1)
	local P = C.Phases
	assert(P.playing == 210 and P.finale == 60)
	assert(R.clock("Playing", 1000 + P.playing, 1000) == 0 and R.clock("Playing", 1000 + P.playing, 1100) == 100)
	assert(R.clock("Finale", 1300, 1240) == 210 and R.clock("Finale", 1300, 1300) == 270)
	for id = 1, 6 do
		local r, b = R.homes(id)
		assert(r == (if id % 2 == 1 then "Kitchen" else "Living") and b == (if id % 2 == 1 then "Living" else "Kitchen"), "sides swap every match")
	end
	assert(R.side("Kitchen") == -1 and R.side("Living") == 1 and R.side("Hallway") == 0)
end
do -- the kettle, the fan and the front door still do their show, and push nobody
	assert(#C.RoomEvents == 3)
	for n = 1, 3 do
		local seen = 0
		for kind, e in R.events(n) do
			seen += 1
			local on, power = R.event(kind, e.first + e.length / 2, n)
			assert(on and power == 1, kind)
			assert(not R.event(kind, e.first - 0.1, n) and not R.event(kind, e.first + e.length + 0.1, n) and not R.event(kind, -1, n), kind .. " off")
			local _, _, warn = R.event(kind, e.first - 1, n)
			assert(warn, kind .. " warns")
			assert(R.event(kind, e.first + e.every + 1, n), kind .. " returns")
			assert(e.warning < e.first and e.length + e.warning < e.every, kind .. " has room for its warning")
		end
		assert(seen == 3)
	end
	assert(R.events() == C.RoomEvents[1] and R.events(99) == C.RoomEvents[1], "the first without a match")
	local mark = h.env.Instance.new("Folder")
	mark.Name = "MatchState"
	mark:SetAttribute("Timetable", 3)
	mark.Parent = h.game:GetService("ReplicatedStorage")
	assert(R.events() == C.RoomEvents[3], "else this match's")
	mark:SetAttribute("Timetable", 1)
	for _, at in R.EventPlace do
		for t = 0, 270, 5 do
			assert(R.wind(at + V.new(0, 5, 0), t).Magnitude == 0, "no push")
		end
	end
end
do -- side by side
	for i, s in Layout.Shelves do
		local pick = R.shelf(s.room, {}, 0.5, { [i] = 1 }, s.cf.Position)
		assert(pick ~= i)
		local near = (Layout.Shelves[pick].cf.Position - s.cf.Position).Magnitude
		for k, other in Layout.Shelves do
			assert(k == i or other.room ~= s.room or (other.cf.Position - s.cf.Position).Magnitude >= near, "the nearest free shelf")
		end
	end
end
do -- launching
	for _, side in { -1, 1 } do
		for roll = 0, 1, 0.1 do
			local at = Layout.Shelves[R.shelf("Hallway", {}, roll, nil, nil, side)]
			assert(at.room == "Hallway" and at.cf.Position.X * side >= 0, "our own half")
		end
	end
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
