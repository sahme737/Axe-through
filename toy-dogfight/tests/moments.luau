--!nocheck
-- The polish rules on the real server: moments, mercy, dealt, surprises, titles, FLY AGAIN, seats at the workbench, friends, secrets.
local Game = require("./lib/game")
local g = Game.new({ seed = 5 })
local h, ctx = g.h, g.ctx
local V, CF, V2 = h.env.Vector3, h.env.CFrame, h.env.Vector2
local Config = h.require("Shared/Config/Match")
local Combat = h.require("Shared/Config/Combat")
local Flight = h.require("Shared/Flight")
local Layout = h.require("Shared/Layout")
local RoomRules = h.require("Shared/RoomRules")
local Planes, Slots, Match, Moments, Surprises, Weapons = ctx.Planes, ctx.Slots, ctx.Match, ctx.Moments, ctx.Surprises, ctx.Weapons
local none = { steer = V2.zero, boost = false, roll = 0, brake = false }

local people, events = {}, {}
local function run(seconds)
	for _ = 1, math.ceil(seconds * 30 - 1e-6) do
		h.step(1 / 30)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data, to = m.to })
			end
			for _, me in people do
				me.hear(kind, data, m)
			end
		end)
		for _, me in people do
			me.step(1 / 30)
		end
	end
end
local function of(kind, test)
	local list = {}
	for _, e in events do
		if e.kind == kind and (not test or test(e.data)) then
			table.insert(list, e.data)
		end
	end
	return list
end
local function moment(kind)
	run(1 / 30)
	return of("Moment", function(d)
		return d.kind == kind
	end)
end
local function join(name, id)
	local me = Game.pilot(g, name, id, 0.02)
	table.insert(people, me)
	me.send("Play")
	return me
end

local ann, bob = join("Ann", 501), join("Bob", 502)
run(1)
local code = h.invoke(ann.player, "Action", "SquadCreate").code
run(1)
assert(h.invoke(bob.player, "Action", "SquadJoin", { code = code }).ok, "a squad")

do -- `Busy`: she stands on a shelf, and warmup waits for her, but not for ever
	local warmupEnd = Match.endsAt
	local seat = Planes.list[ann.slot()]
	h.fire(ann.player, "Busy", "yes")
	run(0.1)
	assert(not seat.parked, "rubbish is ignored")
	h.fire(ann.player, "Busy", true)
	run(0.5)
	local at = seat.state.position
	assert(seat.parked and seat.alive and at == seat.shelf and Slots.list[ann.slot()].attrs.Parked and Match.endsAt >= warmupEnd, "on the shelf")
	run(2)
	assert(seat.state.position == at and not Planes.hurt(seat.n, 0, 50, "pellet", at) and not Weapons.fire(seat.n, at, Flight.look(seat.state), nil), "safe, and harmless")
	h.fire(ann.player, "Busy", false)
	run(1)
	assert(not seat.parked and (seat.state.position - at).Magnitude > 20 and not Slots.list[ann.slot()].attrs.Parked, "off she goes")
end
-- the workbench: no input and not a word through a whole warmup, and the seat is still theirs ------------------------------------
Match.endsAt += 60
bob.silent = true
run(55)
assert(Match.phase == "Warmup" and bob.slot() and ann.slot(), "both keep their seats in warmup")
bob.silent = false
while Match.phase ~= "Playing" do
	run(0.5)
end
assert(g.state:GetAttribute("AgainNeed") == 0, "nobody is asked in flight")

-- what the match brings -----------------------------------------------------------------------------------------------------------------
local start = Match.endsAt - Config.Phases.playing
assert(table.find(Config.Surprises.order, g.state:GetAttribute("Surprise")), "a surprise is chosen")
assert(math.abs(g.state:GetAttribute("SurpriseAt") - start - Config.Surprises.at) < 0.01, "at 2:00")
assert(g.state:GetAttribute("SurpriseEnds") > g.state:GetAttribute("SurpriseAt") and g.state:GetAttribute("GoldenRoom") == "")
local timetable = g.state:GetAttribute("Timetable")
assert(timetable >= 1 and timetable <= 3 and RoomRules.events() == Config.RoomEvents[timetable], "everyone reads the same timetable")

-- hold the match still and fly by hand ------------------------------------------------------------------------------------------------------
Match.endsAt = h.epoch + h.now + 230
ctx.Bots.input = function()
	return none
end
local realPickups = ctx.Pickups.step
ctx.Pickups.step = function() end
for n = 1, 12 do
	Planes.unprotect(n)
end
local a, b = ann.slot(), bob.slot()
local foes, mates = {}, {}
for n = 1, 12 do
	if Slots.isBot(n) then
		table.insert(if Slots.list[n].team == Slots.list[a].team then mates else foes, n)
	end
end
assert(Slots.list[a].team ~= Slots.list[b].team or Slots.mates(a, b))
local function revive(n)
	local p = Planes.list[n]
	if not p.alive then
		Planes.spawn(n)
	end
	Planes.unprotect(n)
	p.health = p.stats.health
	p.damage = {}
end
local function kill(by, n)
	revive(n)
	Planes.hurt(n, by, 1e4, "pellet", V.zero)
end
local function calm() -- old chains and grudges run out
	Moments.reset()
	events = {}
end

calm()
kill(a, foes[1])
assert(#moment("double") == 0)
local parts = Slots.list[a].tally.parts
kill(a, foes[2])
local d = moment("double")
assert(#d == 1 and d[1].slot == a and d[1].count == 2 and d[1].parts == 2, "double")
assert(Slots.list[a].tally.parts >= parts + 2, "and it is paid")
kill(a, foes[3])
assert(#moment("triple") == 1, "triple")
kill(a, foes[1])
kill(a, foes[2])
local storm = moment("storm")
assert(#storm == 2 and storm[2].count == 5 and Moments.best.kind == "storm" and Moments.best.slot == a, "storm, the moment of the match")
run(Config.MomentRules.chain + 0.5)
events = {}
kill(a, foes[1])
assert(#moment("double") == 0, "too late for the chain")

calm()
Slots.list[a].streak = 4
revive(a)
kill(foes[1], a)
assert(moment("ender")[1].count == 4 and moment("ender")[1].parts == Config.StreakEnder.parts, "streak ended")
revive(a)
kill(a, foes[2])
assert(#moment("payback") == 0, "the wrong one")
local score = Slots.list[a].attrs.Score
kill(a, foes[1])
assert(moment("payback")[1].other == foes[1], "payback")
assert(Slots.list[a].attrs.Score >= score + Config.PlayerScore.down + 50)
events = {}
kill(a, foes[1])
assert(#moment("payback") == 0, "once")

calm()
Planes.list[a].health = Planes.list[a].stats.health * 0.15
kill(a, foes[1])
assert(#moment("thread") == 1, "by a thread")
revive(a)
events = {}
kill(a, foes[2])
assert(#moment("thread") == 0, "not when healthy")

calm()
do
	local prey = foes[3]
	revive(prey)
	Planes.hurt(prey, b, 10, "pellet", V.zero)
	Planes.hurt(prey, a, 1e4, "pellet", V.zero)
	local w = moment("wingmates")
	assert(#w == 1 and w[1].slot == a and w[1].other == b and w[1].parts == 2, "wingmates")
	events = {}
	revive(prey)
	Planes.hurt(prey, mates[1], 10, "pellet", V.zero)
	Planes.hurt(prey, a, 1e4, "pellet", V.zero)
	assert(#moment("wingmates") == 0, "robots are nobody's friend")
end

calm()
Moments.capture(a, "Hallway")
assert(#moment("last") == 0, "not at half time")
local phase, ends = Match.phase, Match.endsAt
Match.phase, Match.endsAt = "Finale", h.epoch + h.now + 8
Moments.capture(a, "Hallway")
assert(moment("last")[1].room == "Hallway", "last second")
Match.phase, Match.endsAt = phase, ends

-- `Hit`.id is the id of the `Shot`; `Down`.dealt ------------------------------------------------------------------------------------------------
calm()
do
	local f = foes[1]
	revive(f)
	Slots.set(Slots.list[f], "Special", "")
	local p = Planes.list[f]
	p.state = Flight.new(CF.lookAt(V.new(200, 80, 20), V.new(300, 80, 20)), 60)
	p.prev = p.state.position
	local m = Planes.list[mates[1]]
	revive(m.n)
	m.state = Flight.new(CF.lookAt(V.new(170, 80, 20), V.new(300, 80, 20)), 60)
	m.prev = m.state.position
	run(1 / 30)
	assert(Weapons.fire(m.n, m.state.position + V.new(5, 0, 0), V.new(1, 0, 0), nil))
	run(0.3)
	local shot, hit = of("Shot", function(e)
		return e.slot == m.n
	end)[1], of("Hit", function(e)
		return e.slot == f
	end)[1]
	assert(shot and hit and hit.id == shot.id, "the hit names its shot")
	revive(f)
	revive(a)
	p.health, Planes.list[a].health = 1e5, 1e5 -- walls do not matter here
	events = {}
	Planes.hurt(f, a, 30, "pellet", V.zero)
	run(12)
	Planes.hurt(f, a, 25, "pellet", V.zero)
	assert(Planes.list[f].alive)
	run(9)
	Planes.unprotect(a)
	Planes.hurt(a, f, 1e6, "pellet", V.zero)
	run(1 / 30)
	local down = of("Down", function(e)
		return e.slot == a and e.by == f
	end)[1]
	assert(down and down.dealt == 25, "only the last 20 s: " .. tostring(down and down.dealt))
	events = {}
	revive(a)
	Planes.hurt(a, 0, 1e4, "crash", V.zero)
	run(1 / 30)
	assert(of("Down")[1].dealt == nil, "a wall has taken nothing")
end

-- mercy -----------------------------------------------------------------------------------------------------------------------------------------------
do
	Slots.list[a].losses = 0
	for i = 1, 3 do
		assert(not Slots.mercy(a), "not yet " .. i)
		kill(foes[1], a)
	end
	assert(Slots.mercy(a), "three down in a row")
	Planes.spawn(a)
	assert(Slots.list[a].attrs.Special == "rocket", "a rocket waits")
	local function bite(victim)
		Planes.unprotect(victim)
		Planes.list[victim].health = Planes.list[victim].stats.health
		local from = if Slots.list[victim].team == Slots.list[foes[1]].team then mates[1] else foes[1]
		local shooter, prey = Planes.list[from], Planes.list[victim]
		revive(from)
		events = {}
		prey.state.position = V.new(200, 80, 20)
		shooter.state = Flight.new(CF.lookAt(V.new(180, 80, 20), V.new(300, 80, 20)), 0)
		shooter.prev, prey.prev = shooter.state.position, prey.state.position
		ctx.Planes.list[victim].base = prey.state.position
		Weapons.fire(from, shooter.state.position + V.new(5, 0, 0), V.new(1, 0, 0), nil)
		for i = 1, 8 do
			prey.state.position = V.new(200, 80, 20)
			prey.prev = prey.state.position
			Weapons.step(1 / 60, h.epoch + h.now + i / 60)
		end
		g.drain(function(kind, data)
			if kind == "Hit" and data.slot == victim then
				table.insert(events, { kind = kind, data = data })
			end
		end)
		local hit = of("Hit")[1]
		assert(hit, "it hit")
		return hit.damage / (Slots.list[from].tier.damageToPlayers * shooter.stats.damage)
	end
	run(1 / 30)
	local soft = bite(a)
	run(1)
	Planes.list[a].alive = true
	Slots.list[a].losses = 0
	local full = bite(a)
	assert(math.abs(soft / full - Config.Mercy.damage) < 1e-6 and math.abs(full - Combat.Weapons.pellet.damage) < 1e-6, `robots hit softer: {soft} against {full}`)
	Slots.list[a].losses = 5
	revive(a)
	kill(a, foes[1])
	assert(not Slots.mercy(a), "a shoot-down ends it")
	Slots.list[a].losses = 5
	assert(Slots.mercy(a))
	for n = 1, 12 do
		if Slots.isBot(n) then
			Slots.list[n].losses = 9
			assert(not Slots.mercy(n), "never for robots")
			Slots.list[n].losses = 0
		end
	end
	Slots.list[a].losses = 0
end

-- surprises --------------------------------------------------------------------------------------------------------------------------------------------------
local variety = RoomRules.variety
local function surprise(kind)
	RoomRules.variety = function()
		return kind, 2
	end
	Surprises.reset()
	Surprises.play(h.epoch + h.now - Config.Surprises.at + 1)
	RoomRules.variety = variety
	assert(Surprises.active() == "" and g.state:GetAttribute("Surprise") == kind, "announced first")
	run(1.1)
	assert(Surprises.active() == kind, kind .. " is on")
end
do
	ctx.Rooms.reset("Kitchen", "Living")
	surprise("golden")
	local room = g.state:GetAttribute("GoldenRoom")
	assert(ctx.Rooms.state[room] and Surprises.scale(room) == 3 and Surprises.scale("nowhere") == 1, "one golden room")
	for id in ctx.Rooms.owners do
		ctx.Rooms.state[id] = RoomRules.new(if id == room then 1 else 0)
	end
	run(1 / 30)
	local rooms = ctx.Rooms.step
	ctx.Rooms.step = function() end -- nobody drifts through a ring now
	local before = Match.score(1)
	run(4)
	ctx.Rooms.step = rooms
	assert(math.abs(Match.score(1) - before - 12) <= 3, "three points a second: " .. Match.score(1) - before)
	run(26.5)
	assert(Surprises.active() == "" and g.state:GetAttribute("GoldenRoom") == "", "over")
	assert(g.state:GetAttribute("Surprise") == "golden" and g.state:GetAttribute("SurpriseEnds") > 0, "but still told, for the closing cue")

	Match.endsAt = h.epoch + h.now + 200
	ctx.Pickups.step = realPickups
	for _, p in Planes.list do -- nobody eats them
		if Slots.isBot(p.n) then
			p.alive, p.respawnAt = false, math.huge
		end
	end
	surprise("rockets")
	for _, spot in ctx.Pickups.list do
		assert(spot.ready and spot.kind == "rocket" and spot.folder:GetAttribute("Kind") == "rocket", "rockets everywhere")
	end
	Planes.spawn(foes[1])
	assert(Slots.list[foes[1]].attrs.Special == "rocket", "and at launch")
	run(20.5)
	local other = 0
	for _, spot in ctx.Pickups.list do
		assert(spot.kind ~= "rocket" or not spot.ready or table.find(spot.info.kinds, "rocket"), "back to what the spot gives")
		other += if spot.kind ~= "rocket" then 1 else 0
	end
	assert(other > 8)
	Planes.spawn(foes[1])
	assert(Slots.list[foes[1]].attrs.Special == "", "over")
end

-- friends take off side by side -------------------------------------------------------------------------------------------------------------------------------------
do
	local x, y = Slots.list[a], Slots.list[b]
	assert(Slots.mates(a, b) and not Slots.mates(a, foes[1]) and not Slots.mates(a, a), "mates")
	if x.team == y.team then
		run(2)
		Planes.spawn(a)
		Planes.spawn(b)
		local p, q = Planes.list[a].shelf, Planes.list[b].shelf
		local room = RoomRules.roomAt(p)
		for _, s in Layout.Shelves do
			local at = s.cf.Position
			local busy = at == p or at == q
			assert(busy or s.room ~= room or (at - p).Magnitude >= (q - p).Magnitude, "the next shelf")
		end
	end
end

-- a stunt line, flown by a person -----------------------------------------------------------------------------------------------------------------------------------------
do
	local found = {}
	local real = ctx.Profile.foundSecret
	ctx.Profile.foundSecret = function(player, id)
		table.insert(found, player.Name .. id)
		return real(player, id)
	end
	local p = Planes.list[a]
	local time = h.epoch + h.now
	local function cross(gate, back, wait)
		local axis = gate.cf.LookVector * (if back then -4 else 4)
		p.prev, p.state.position = gate.cf.Position - axis, gate.cf.Position + axis
		time += wait or 1
		ctx.Secrets.step(1 / 30, time)
		p.prev = p.state.position
	end
	local function relaunch()
		p.life += 1
		p.alive = true
		p.prev = p.state.position
		ctx.Secrets.step(1 / 30, time)
	end
	for _, line in Layout.Secrets do
		relaunch()
		found = {}
		for _, gate in line.gates do
			assert(#found == 0, "not before the last gate")
			cross(gate)
		end
		assert(#found == 1 and found[1] == "Ann" .. line.id, line.id)
		for i = #line.gates, 1, -1 do
			cross(line.gates[i], true)
		end
		assert(#found == 2, line.id .. " the other way round")
	end
	local line = Layout.Secrets[1]
	relaunch()
	found = {}
	cross(line.gates[1])
	cross(line.gates[2])
	cross(line.gates[3], false, Config.Secrets.gateTime + 1)
	assert(#found == 0, "too slow")
	relaunch()
	cross(line.gates[1])
	cross(line.gates[3])
	assert(#found == 0, "no skipping")
	relaunch()
	cross(line.gates[1])
	cross(line.gates[2])
	relaunch()
	cross(line.gates[3])
	assert(#found == 0, "one launch")
	ctx.Profile.foundSecret = real
end

-- the end: titles, moment, rows, FLY AGAIN -------------------------------------------------------------------------------------------------------------------------------------
Planes.spawn(a)
Planes.spawn(b)
for _, s in Slots.list do
	for _, key in { "Kills", "Captures", "Assists", "Deaths" } do
		Slots.set(s, key, if key == "Deaths" then 9 else 0)
	end
	s.tally.guards, s.tally.dodges, s.tally.drops = 0, 0, 0
end
Slots.set(Slots.list[a], "Kills", 7)
Slots.set(Slots.list[mates[1]], "Kills", 6)
Slots.list[mates[1]].tally.drops = 5
Slots.set(Slots.list[foes[1]], "Captures", 3)
h.fire(ann.player, "Again")
run(0.1)
assert(g.state:GetAttribute("AgainCount") == 0, "not during the match")
Match.phase = "Finale"
Match.endsAt = h.epoch + h.now + 0.05
events = {}
run(0.2)
assert(Match.phase == "Results")
local r = of("Results")[1]
assert(#r.titles == 12 and r.titles[a] == "Ace" and r.titles[mates[1]] == "Parts collector" and r.titles[foes[1]] == "Switch master", "titles are true")
assert(r.titles[foes[2]] == Config.TitleFallback and r.moment and r.moment.kind, "and everyone has one")
for _, row in r.rows do
	assert(type(row.parts) == "number" and type(row.damage) == "number" and type(row.streak) == "number", "parts, damage and streak in the rows")
end
local records = of("Record")
assert(#records >= 1, "a first match is full of records")
assert(g.state:GetAttribute("AgainNeed") == 2 and g.state:GetAttribute("AgainCount") == 0)
run(Config.Phases.endBeat + 1)
local full = Match.endsAt
for _ = 1, 5 do
	h.fire(ann.player, "Again", "junk")
end
run(0.1)
assert(g.state:GetAttribute("AgainCount") == 1 and Match.endsAt == full, "one of two")
local cat = h.addPlayer("Cat", 503) -- watching from the menu: nobody waits for her
h.fire(cat, "Ready")
h.fire(cat, "Again")
run(0.1)
assert(g.state:GetAttribute("AgainCount") == 1 and g.state:GetAttribute("AgainNeed") == 2)
h.removePlayer(bob.player) -- the last one not ready goes home
table.remove(people, table.find(people, bob))
run(0.1)
assert(g.state:GetAttribute("AgainNeed") == 1 and math.abs(Match.endsAt - (h.epoch + h.now) - Config.Phases.again) < 0.3, "off we go")
assert(g.state:GetAttribute("EndsAt") == Match.endsAt)
local id = Match.id
h.fire(ann.player, "Busy", true)
run(Config.Phases.again + 0.2)
assert(Match.phase == "Warmup" and Match.id == id + 1 and g.state:GetAttribute("AgainNeed") == 0 and g.state:GetAttribute("Surprise") == "", "the next match")
local P = Config.Phases
local function left()
	return Match.endsAt - (h.epoch + h.now)
end
assert(Planes.list[ann.slot()].parked and math.abs(left() - P.benchWarmup) < 0.5, "she is still building: " .. left())
run(4)
h.fire(ann.player, "Busy", false)
run(0.1)
assert(math.abs(left() - (P.warmup - 4.3)) < 0.4, "done early: the normal warmup " .. left())
h.fire(ann.player, "Busy", true)
run(15)
assert(Match.phase == "Warmup")
h.fire(ann.player, "Busy", false)
run(0.1)
assert(math.abs(left() - P.benchClosed) < 0.3, "a moment to get going")
h.fire(ann.player, "Busy", true)
run(25)
assert(Match.phase == "Playing" and not Planes.list[ann.slot()].parked, "play starts with everybody in the air")
h.removePlayer(ann.player)
people = {}
Match.endsAt = 0
Match.phase = "Results"
run(0.2)
assert(Match.phase == "Warmup" and left() > P.warmup - 1, "nobody here")
local dan = join("Dan", 504)
run(0.3)
assert(dan.slot() and left() < P.firstMatchWarmup, "a first flight, alone: a short warmup")
g.healthy()
print("moments ok")
