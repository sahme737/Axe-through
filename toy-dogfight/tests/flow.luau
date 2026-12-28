--!nocheck
-- What a match turns on, on the real server: locked rooms, the firework, the train's glass dome, gold pickups.
local Game = require("./lib/game")
local g = Game.new({ seed = 3 })
local h, ctx = g.h, g.ctx
local V, V2 = h.env.Vector3, h.env.Vector2
local C = h.require("Shared/Config/Match")
local Combat = h.require("Shared/Config/Combat")
local RoomRules = h.require("Shared/RoomRules")
local TrainPath = h.require("Shared/TrainPath")
local Planes, Slots, Match, Rooms, Train = ctx.Planes, ctx.Slots, ctx.Match, ctx.Rooms, ctx.Train

local events = {}
local ann = Game.pilot(g, "Ann", 601, 0.01)
local function run(seconds)
	for _ = 1, math.ceil(seconds * 30 - 1e-6) do
		h.step(1 / 30)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data, to = m.to })
			end
			ann.hear(kind, data, m)
		end)
		ann.step(1 / 30)
	end
end
local function of(kind)
	local list = {}
	for _, e in events do
		if e.kind == kind then
			table.insert(list, e)
		end
	end
	return list
end
ann.send("Play")
while Match.phase ~= "Playing" do
	run(0.5)
end
local none = { steer = V2.zero, boost = false, roll = 0, brake = false }
ctx.Bots.input = function()
	return none
end
for _, p in Planes.list do
	p.alive, p.respawnAt = false, math.huge
end
local me = ann.slot()
local mine = Planes.list[me].team
local other = 3 - mine
local foe = if mine == 1 then 2 else 1
local attrs = h.game:GetService("ReplicatedStorage").MatchState.Rooms
local function now()
	return h.epoch + h.now
end
-- through a ring, by hand
local function pass(n, id)
	local p = Planes.list[n]
	local switch = Rooms.switch[id]
	p.alive, p.protectedUntil = true, 0
	p.prev = switch.cf.Position - switch.cf.LookVector * 3
	p.state.position = switch.cf.Position + switch.cf.LookVector * 3
	Rooms.step(1 / 60, now())
	p.alive = false
	p.prev = p.state.position
	h.now += 2 -- past the pass cooldown
	g.drain(function(kind, data, m)
		table.insert(events, { kind = kind, data = data, to = m.to })
	end)
end

-- one off, one on, then shut for a while ------------------------------------------------------------------------------
do
	Rooms.reset("Kitchen", "Living")
	local id = if mine == 1 then "Living" else "Kitchen"
	assert(attrs[id]:GetAttribute("LockedUntil") == 0, "homes start open")
	pass(me, id)
	assert(Rooms.owners[id] == 0, "off")
	pass(me, id)
	assert(Rooms.owners[id] == mine, "on")
	local shut = attrs[id]:GetAttribute("LockedUntil") - (now() - 2)
	assert(math.abs(shut - C.Capture.lock) < 0.1, "locked for " .. shut)
	events = {}
	pass(foe, id)
	assert(Rooms.owners[id] == mine and Rooms.state[id].progress == RoomRules.sign(mine) and #of("Blocked") == 0, "nothing happens, and a robot needs no buzz")
	Rooms.state[id] = RoomRules.new(other)
	Rooms.state[id].lock = 5
	pass(me, id)
	assert(#of("Blocked") == 1 and of("Blocked")[1].to == ann.player and of("Blocked")[1].data.room == id, "she is told")
	run(5.1)
	assert(attrs[id]:GetAttribute("LockedUntil") == 0, "open: 0")
	pass(me, id)
	assert(Rooms.owners[id] == 0, "and can be passed")
	Rooms.state[id].lock = 5
	Rooms.reset("Kitchen", "Living")
	assert(attrs[id]:GetAttribute("LockedUntil") == 0, "a new match opens everything")
end

-- a locked golden room still scores three -----------------------------------------------------------------------------------------
do
	local id = "Hallway"
	Rooms.reset("Kitchen", "Living")
	Rooms.state[id] = RoomRules.new(mine)
	Rooms.state[id].lock = 20
	ctx.Surprises.room = id
	local active, scale = ctx.Surprises.active, ctx.Surprises.scale
	ctx.Surprises.scale = function(room)
		return if room == id then C.Surprises.golden.scale else 1
	end
	run(1 / 30)
	local before = Match.score(mine)
	run(4)
	local gain = Match.score(mine) - before
	assert(gain >= 12 and gain <= 20, "locked and golden: " .. gain)
	ctx.Surprises.scale, ctx.Surprises.room = scale, ""
	assert(ctx.Surprises.active == active)
end

-- facing the Hallway: the third room starts lit for you ----------------------------------------------------------------------------
do
	Rooms.reset("Kitchen", "Hallway")
	assert(Rooms.owners.Living == 1 and Rooms.owners.Kitchen == 1 and Rooms.owners.Hallway == 2, "Red has both ends")
	Rooms.reset("Hallway", "Living")
	assert(Rooms.owners.Kitchen == 2 and Rooms.owners.Hallway == 1, "Blue has both ends")
	Rooms.reset("Kitchen", "Living")
	assert(Rooms.owners.Hallway == 0, "nobody lives in the Hallway: dark")
end

-- behind: rooms and captures pay double, passes move no faster ----------------------------------------------------------------------
do
	local gap = Match.score(mine) - Match.score(other)
	Match.teamScore(other, math.max(gap, 0) + C.Comeback.gap * 2)
	run(1.1)
	assert(Match.underdog == mine, "underdog")
	Rooms.reset("Kitchen", "Living")
	for id in Rooms.state do
		Rooms.state[id] = RoomRules.new(if id == "Hallway" then mine else 0)
	end
	run(1 / 30)
	local before = Match.score(mine)
	run(4)
	local gain = Match.score(mine) - before
	local each = C.Score.perRoomSecond * C.Comeback.roomScale
	assert(gain >= each * 3 and gain <= each * 5, "rooms pay double: " .. gain)
	Rooms.state.Kitchen = RoomRules.new(other)
	pass(me, "Kitchen")
	assert(Rooms.owners.Kitchen == 0, "still one pass off")
	before = Match.score(mine)
	pass(me, "Kitchen")
	assert(Rooms.owners.Kitchen == mine and Match.score(mine) == before + C.Score.capture * C.Comeback.captureScale, "and one on, for double")
	before = Match.score(mine)
	Match.teamScore(mine, Match.score(other) - before)
	run(1.1)
	assert(Match.underdog == 0, "level again")
	Rooms.reset("Kitchen", "Living")
end

-- the big firework takes the room, lock or no lock -----------------------------------------------------------------------------------
do
	local id = "Living"
	Rooms.state[id] = RoomRules.new(other)
	Rooms.state[id].lock = 8
	local captures, score = Slots.list[me].attrs.Captures, Match.score(mine)
	events = {}
	Rooms.take(id, me, mine)
	assert(Rooms.owners[id] == mine and Slots.list[me].attrs.Captures == captures + 1 and Match.score(mine) == score + C.Score.capture, "taken and paid")
	assert(math.abs(attrs[id]:GetAttribute("LockedUntil") - now() - C.Capture.fireworkLock) < 0.1, "locked longer")
	Rooms.take(id, me, mine)
	assert(Slots.list[me].attrs.Captures == captures + 1, "your own room pays nothing")
	Rooms.take(id, 0, other)
	assert(Rooms.owners[id] == other, "its pilot has left: the team still gets it")
end

-- the train: a race to the moment the dome pops --------------------------------------------------------------------------------------------
do
	local train = h.game:GetService("ReplicatedStorage").MatchState.Train
	assert(train:GetAttribute("OpensAt") == 0)
	Match.endsAt = now() + C.Phases.playing - C.Train.runs[1] - 0.01
	run(0.1)
	assert(train:GetAttribute("Active"), "it is here")
	local started, opens = train:GetAttribute("StartedAt"), train:GetAttribute("OpensAt")
	assert(math.abs(opens - started - C.Train.openAfter) < 1e-3, "and says when it opens")
	local p = Planes.list[me]
	local function ride(seconds)
		local till = now() + seconds
		while now() < till do
			p.alive, p.protectedUntil, p.health = true, 0, 100
			p.state.position = TrainPath.prize(now() - started)
			p.prev = p.state.position
			Train.step(1 / 30, now())
			h.now += 1 / 30
		end
	end
	Slots.set(Slots.list[me], "Special", "")
	ride(C.Train.openAfter - 0.3)
	assert(train:GetAttribute("HasPrize") and Slots.list[me].attrs.Special == "", "under glass")
	ride(0.6)
	assert(not train:GetAttribute("HasPrize") and Slots.list[me].attrs.Special == "firework", "and then it is hers")
	assert(train:GetAttribute("OpensAt") == opens, "kept until the train leaves")
	h.now += TrainPath.duration
	Train.step(1 / 30, now())
	assert(train:GetAttribute("OpensAt") == 0 and not train:GetAttribute("Active"), "gone")
	assert(C.Train.runs[2] + C.Train.openAfter >= C.Phases.playing, "the second opens in the last minute")
	assert(C.Train.runs[2] + TrainPath.duration < C.Phases.playing + C.Phases.finale, "and ends in time")
end

-- gold pickups ---------------------------------------------------------------------------------------------------------------------------------------
do
	local gold = 0
	ctx.Weapons.clear()
	for _, spot in ctx.Pickups.list do
		gold += if spot.info.bonus then 1 else 0
	end
	assert(gold == 5, "five shortcuts")
	Match.endsAt = now() + 200
	for _, bonus in { true, false } do
		local spot
		for _, s in ctx.Pickups.list do
			if (s.info.bonus == true) == bonus and s.kind ~= "glue" then
				spot = s
				break
			end
		end
		local p = Planes.list[me]
		p.alive, p.protectedUntil, p.health = true, 0, 100
		Slots.set(Slots.list[me], "Special", "")
		Slots.set(Slots.list[me], "SpecialAmmo", 0)
		Slots.set(Slots.list[me], "PlaneId", "sprout")
		p.life += 1
		p.state.position = spot.info.position + V.new(0, 1, 0)
		spot.ready = true
		for _ = 1, 3 do
			ctx.Pickups.step(1 / 30, now())
		end
		local slot = Slots.list[me].attrs
		assert(slot.Special == spot.kind and slot.SpecialAmmo == Combat.Weapons[spot.kind].ammo * (if bonus then Combat.BonusAmmo else 1), `ammo {slot.SpecialAmmo} of {spot.kind}, gold {bonus}`)
	end
end
g.healthy()
print("flow ok")
