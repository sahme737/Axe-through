--!nocheck
-- One person with real lag on the real server: fair hits, every special, cheats, rubbish, leaving at bad moments.
local Game = require("./lib/game")
local g = Game.new()
local h, ctx = g.h, g.ctx
local env = h.env
local V, CF, V2 = env.Vector3, env.CFrame, env.Vector2
local Flight = h.require("Shared/Flight")
local Ballistics = h.require("Shared/Ballistics")
local Snapshot = h.require("Shared/Snapshot")
local Combat = h.require("Shared/Config/Combat")
local MatchConfig = h.require("Shared/Config/Match")
local FlightConfig = h.require("Shared/Config/Flight")
local Planes, Slots, Weapons, Match = ctx.Planes, ctx.Slots, ctx.Weapons, ctx.Match

local events = {}
local people = {}
local function run(seconds, each)
	for _ = 1, math.ceil(seconds * 60) do
		h.step(1 / 60)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data, to = m.to })
			end
			for _, me in people do
				me.hear(kind, data, m)
			end
		end)
		for _, me in people do
			me.step(1 / 60)
		end
		if each then
			each()
		end
	end
end
local function count(kind, test)
	local n = 0
	for _, e in events do
		if e.kind == kind and (not test or test(e.data)) then
			n += 1
		end
	end
	return n
end

-- the bots hold still in their thinking: this test flies them, and the toys keep their corks (tests/targets has those)
ctx.Toys.step = function() end
local drive = {}
local idle = { steer = V2.zero, boost = false, roll = 0, brake = false }
ctx.Bots.input = function(n)
	return drive[n] and drive[n](Planes.list[n]) or idle
end
local function put(n, position, toward, speed) -- places a bot, or a person through Correct
	local p = Planes.list[n]
	p.state = Flight.new(CF.lookAt(position, toward), speed or 64)
	p.prev = position
	p.base, p.baseAt, p.heard, p.heardAt = position, h.epoch + h.now, false, h.epoch + h.now
	p.protectedUntil = 0
	p.count = 0
	p.health = p.stats.health
end
local function away() -- everybody else out of the way
	for _, p in Planes.list do
		if not Slots.player(p.n) then
			p.alive = false
			p.respawnAt = math.huge
		end
	end
end

-- joining ---------------------------------------------------------------------------------------------------------------
local ann = Game.pilot(g, "Ann", 101, 0.075) -- 150 ms round trip
table.insert(people, ann)
run(0.2)
local pressed = h.now
ann.send("Play")
run(0.5)
local me = ann.slot()
assert(me and ann.state and Slots.list[me].attrs.UserId == 101 and Slots.list[me].attrs.Alive, "seated and flying")
assert(count("Correct") >= 1 and h.now - pressed < 1, "in the air at once")
while Match.phase ~= "Playing" do
	run(0.5)
end
run(0.3)
away()

-- fair hits: Ann circles after a bot that circles, shooting at what SHE sees 0.27 s late -----------------------------------------
local foe = if me % 2 == 1 then 2 else 1
local rebirth = function(n, position, toward, speed)
	Planes.list[n].alive = true
	Planes.list[n].life += 1
	Planes.list[n].respawnAt = nil
	put(n, position, toward, speed)
end
rebirth(foe, V.new(200, 80, 60), V.new(300, 80, 60))
Planes.list[foe].stats = table.clone(Planes.list[foe].stats)
Planes.list[foe].stats.health, Planes.list[foe].health = 1e6, 1e6
drive[foe] = function()
	return { steer = V2.new(0.42, 0), boost = false, roll = 0, brake = false }
end
local w = Combat.Weapons.pellet
local expected, fired, shootAt = 0, 0, 0
local pellets = {}
ann.state = Flight.new(CF.lookAt(V.new(150, 80, 60), V.new(300, 80, 60)), 64)
put(me, ann.state.position, V.new(300, 80, 60))
ann.steer = function(s)
	local at, vel = ann.see(foe)
	if not at then
		return idle
	end
	local lead = Ballistics.lead(s.position, at, vel, w.speed)
	local yaw, pitch = Flight.angles(lead - s.position)
	local turn = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi
	local dir = (lead - s.position).Unit
	if h.now >= shootAt and Ballistics.angle(Flight.look(s), dir) < 10 and (at - s.position).Magnitude < 150 then
		shootAt = h.now + 1 / w.rate
		fired += 1
		local muzzle = s.position + Flight.look(s) * Combat.MuzzleGap
		table.insert(pellets, { position = muzzle, velocity = dir * w.speed, age = 0 })
		ann.send("Fire", muzzle, dir, ann.renderTime())
	end
	return { steer = V2.new(math.clamp(-turn * 5, -1, 1), math.clamp((pitch - s.pitch) * 5, -1, 1)), boost = false, roll = 0, brake = (at - s.position).Magnitude < 40 }
end
events = {}
run(20, function() -- what her own screen says she hit
	local at = ann.see(foe)
	for i = #pellets, 1, -1 do
		local p = pellets[i]
		local to = p.position + p.velocity / 60
		p.age += 1 / 60
		if at and Ballistics.sweep(p.position, to, at, at, w.radius + Planes.list[foe].stats.radius) then
			expected += 1
			table.remove(pellets, i)
		elseif p.age > w.life then
			table.remove(pellets, i)
		else
			p.position = to
		end
	end
end)
local landed = count("Hit", function(d)
	return d.slot == foe and d.by == me and d.weapon == "pellet"
end)
print(`150 ms lag: {fired} shots, {expected} hits on her screen, {landed} on the server; {Planes.rejected} updates refused, {ann.corrections} corrections`)
assert(expected > 25, "she had something to shoot at")
assert(landed >= expected * 0.9 and landed <= expected * 1.1 + 2, "what she sees is what she hits")

-- a lossy phone line is not a cheat -----------------------------------------------------------------------------------------------
Planes.rejected = 0
local corrections = ann.corrections
ann.loss = 0.15
local turnAt, sx, sy = 0, 0, 0
ann.steer = function(s)
	if h.now > turnAt then
		turnAt = h.now + 0.6
		sx, sy = ann.random:NextNumber(-1, 1), ann.random:NextNumber(-0.7, 0.7)
	end
	return Flight.assist(s, { steer = V2.new(sx, sy), boost = ann.random:NextNumber() < 0.7, roll = if ann.random:NextNumber() < 0.01 then 1 else 0, brake = false }, FlightConfig.Planes.sprout, h.require("Shared/Collide").cast)
end
Planes.list[foe].alive, Planes.list[foe].respawnAt = false, math.huge
Planes.list[me].stats = table.clone(FlightConfig.Planes.sprout)
Planes.list[me].stats.health, Planes.list[me].health = 1e6, 1e6
run(60)
local gap = (Planes.list[me].state.position - ann.state.position).Magnitude
print(`60 s of wild flying with 15% loss: {Planes.rejected} refused, {ann.corrections - corrections} corrections, server is {math.round(gap)} studs behind`)
assert(ann.corrections - corrections <= 1 and gap < 30, "honest flying is accepted")
ann.loss = nil
assert(Slots.of(ann.player) == me, "still hers")

-- cheats ---------------------------------------------------------------------------------------------------------------------------
local function server()
	return Planes.list[me].state.position
end
local function lie(edit) -- one false update
	local s = Flight.new(CF.new(ann.state.position), 64)
	s.yaw, s.pitch = ann.state.yaw, ann.state.pitch
	edit(s)
	h.fire(ann.player, "State", Snapshot.packOwn(s, h.epoch + h.now, nil))
end
ann.steer = function()
	return { steer = V2.new(1, 0), boost = false, roll = 0, brake = true }
end
ann.state = Flight.new(CF.lookAt(V.new(200, 80, 0), V.new(300, 80, 0)), 64)
put(me, ann.state.position, V.new(300, 80, 0))
run(1)
ann.silent = true
local before = server()
lie(function(s)
	s.position = V.new(-200, 80, 0) -- across the house
end)
assert((server() - before).Magnitude < 1, "teleport refused")
lie(function(s)
	s.position = V.new(-1e6, 1e9, 0 / 0)
end)
assert((server() - before).Magnitude < 1, "nonsense refused")
for _ = 1, 8 do -- creeping out through the back wall
	run(0.1)
	lie(function(s)
		s.position = V.new(before.X, 80, -160)
	end)
end
assert(server().Z > -121, "no flying through walls")
-- too fast for too long
ann.silent = false
put(me, V.new(100, 80, -40), V.new(300, 80, -40))
ann.state = Flight.new(CF.lookAt(V.new(100, 80, -40), V.new(300, 80, -40)), 64)
run(0.3)
ann.silent = true
local x = 110
local refusedBefore = Planes.rejected
for i = 1, 20 do
	run(0.05)
	x += 15 -- 300 studs a second
	if x < 330 then
		lie(function(s)
			s.position = V.new(x, 80, -40)
		end)
	end
end
assert(Planes.rejected > refusedBefore + 5 and server().X < 330, "speeding refused")
ann.silent = false
events = {}
ann.state = Flight.new(CF.lookAt(V.new(200, 80, 0), V.new(300, 80, 0)), 64)
put(me, ann.state.position, V.new(300, 80, 0))
Weapons.clear()
run(0.5)
do -- machine gun
	for _ = 1, 100 do
		h.fire(ann.player, "Fire", server(), Flight.look(Planes.list[me].state), h.epoch + h.now)
	end
	run(1 / 60)
	assert(count("Shot") <= Combat.Rewind.rateBurst + 1, "fire rate: " .. count("Shot"))
	run(1)
	events = {}
	h.fire(ann.player, "Fire", server() + V.new(0, 30, 0), Flight.look(Planes.list[me].state), h.epoch + h.now)
	h.fire(ann.player, "Fire", server(), -Flight.look(Planes.list[me].state), h.epoch + h.now)
	run(0.1)
	assert(count("Shot") == 0, "shots from elsewhere or backwards refused")
	h.fire(ann.player, "Special", server(), Flight.look(Planes.list[me].state), h.epoch + h.now)
	run(0.1)
	assert(count("Shot") == 0, "no special without ammo")
end
-- rubbish to every remote
local junk = { 0 / 0, math.huge, -1, "x", string.rep("a", 1e4), {}, { { {} } }, true, V.new(0 / 0, 0, 0), V.new(math.huge, 0, 0), V.zero, CF.new(), buffer.create(3), buffer.create(5000), buffer.create(24) }
for _, name in { "State", "Fire", "Special", "Play", "Leave" } do
	if name ~= "Leave" then
		h.fire(ann.player, name)
		for _, a in junk do
			h.fire(ann.player, name, a)
			h.fire(ann.player, name, a, a, a, a)
			h.fire(ann.player, name, V.new(0, 0, 0), a, 1, a)
			run(1 / 60)
		end
	end
end
g.healthy()
local at = server()
assert(at.X == at.X and at.Magnitude < 600, "still in the house")

-- specials ----------------------------------------------------------------------------------------------------------------------------
drive = {}
local function duel(gap, aside)
	Weapons.clear()
	run(0.8)
	events = {}
	ann.steer = function()
		return idle
	end
	ann.state = Flight.new(CF.lookAt(V.new(110, 84, 40), V.new(300, 84, 40)), 64)
	put(me, ann.state.position, V.new(300, 84, 40))
	rebirth(foe, V.new(110 + gap, 84, 40 + (aside or 0)), V.new(400, 84, 40 + (aside or 0)))
	Planes.list[foe].stats = FlightConfig.Planes.sprout
	Planes.list[foe].health = 100
	run(0.15)
end
local function use(id, target)
	ctx.Weapons.give(me, id)
	local s = ann.state
	ann.send("Special", s.position + Flight.look(s) * 5, Flight.look(s), ann.renderTime(), target)
end
local function harmed(weapon)
	return count("Hit", function(d)
		return d.weapon == weapon and d.slot == foe and d.by == me
	end)
end
duel(60)
use("band")
run(0.5)
assert(count("Shot") == 1 and harmed("band") >= 3, "bands: " .. harmed("band"))
assert(Slots.list[me].attrs.SpecialAmmo == 3 and Slots.list[me].attrs.Special == "band", "ammo")

duel(60)
drive[foe] = nil
ctx.Weapons.give(me, "rocket")
run(0.7) -- hold the lock
use("rocket", foe)
run(1.5)
assert(count("Shot", function(d)
	return d.target == foe
end) == 1 and harmed("rocket") == 1, "rocket")

local dodged = 0
local countGoal = ctx.Goals.count
ctx.Goals.count = function(n, event, amount)
	dodged += if event == "dodge" and n == foe then 1 else 0
	return countGoal(n, event, amount)
end
duel(70)
ctx.Weapons.give(me, "rocket")
run(0.7)
local rolled = false
drive[foe] = function(p)
	local roll = 0
	for _, shot in Weapons.live do
		if shot.target == foe and (shot.position - p.state.position).Magnitude < 40 and not rolled then
			rolled, roll = true, 1
		end
	end
	return { steer = V2.zero, boost = false, roll = roll, brake = false }
end
use("rocket", foe)
run(2.5)
assert(rolled and dodged == 1 and harmed("rocket") == 0, `a roll shakes a rocket: rolled {rolled}, dodges {dodged}, hits {harmed("rocket")}`)
ctx.Goals.count = countGoal
drive[foe] = nil

duel(48)
put(foe, server() + V.new(44, -15, 0), server() + V.new(300, -15, 0)) -- marbles fall: aim over the target
use("marble")
run(2.6)
assert(harmed("marble") == 1 and count("ShotEnd") == 1, "marble")

duel(100)
run(0.8)
put(foe, server() - V.new(76, 0, 0), server()) -- on her tail
use("tack")
run(2)
assert(harmed("tack") == 1 and #Weapons.mines == 0, "tack")

duel(80)
use("firework")
run(0.45)
local s = ann.state
ann.send("Special", s.position, Flight.look(s), ann.renderTime()) -- the second press
run(0.3)
assert(count("ShotEnd") == 1 and harmed("firework") == 1, "firework")
assert(Slots.list[me].attrs.Special == "", "spent")

-- walls protect -----------------------------------------------------------------------------------------------------------------------------
duel(60)
put(foe, V.new(-120, 66, 60), V.new(-120, 66, 0)) -- another room
events = {}
use("band")
run(0.5)
assert(harmed("band") == 0, "not through walls")

-- going down, credit, coming back ---------------------------------------------------------------------------------------------------------------
duel(60)
local kills, theirs = Slots.list[me].attrs.Kills, ctx.Bases.share(Planes.list[foe].team)
Planes.list[foe].respawnAt = nil
Planes.hurt(foe, me, 30, "pellet", server())
Planes.hurt(foe, 0, 1000, "crash", server()) -- hits a wall right after
assert(not Planes.list[foe].alive and Slots.list[me].attrs.Kills == kills + 1, "the last attacker gets the crash")
assert(ctx.Bases.share(Planes.list[foe].team) < theirs and #ctx.Batteries.drops >= 1, "their base pays for it, and it left a wreck")
run(MatchConfig.Respawn.time + 0.1)
assert(Planes.list[foe].alive and Slots.list[foe].attrs.Protected and not Planes.hurt(foe, me, 50, "pellet", server()), "back, and protected")

-- friends of the same side never hurt each other
local mate = if me <= 2 then me + 2 else me - 2
rebirth(mate, ann.state.position + V.new(40, 0, 0), ann.state.position + V.new(200, 0, 0))
events = {}
use("band")
run(0.4)
assert(count("Shot") == 1 and count("Hit", function(d)
	return d.slot == mate and d.weapon == "band"
end) == 0, "no friendly fire")

-- leaving with a shot in the air, then a bot in the seat -----------------------------------------------------------------------------------------------
ann.send("Fire", ann.state.position + Flight.look(ann.state) * 5, Flight.look(ann.state), ann.renderTime())
run(0.12)
h.removePlayer(ann.player)
run(1)
assert(Slots.isBot(me) and Slots.list[me].attrs.UserId == 0 and Planes.list[me].alive, "a bot flies on")
-- and one who just goes silent
local bob = Game.pilot(g, "Bob", 102, 0.05)
people = { bob }
bob.send("Play")
run(1)
local his = bob.slot()
assert(his and Match.phase == "Warmup", "Bob sits, and as he is the only person a new match begins")
run(MatchConfig.Phases.firstMatchWarmup)
assert(Match.phase == "Playing" and bob.slot() == his)
bob.silent = true
run(FlightConfig.Net.staleBot + 1)
assert(not bob.slot() and Slots.isBot(his), "a lost connection hands the plane to a bot")
bob.silent = false
bob.state = nil
bob.send("Play")
run(1)
assert(bob.slot() and bob.state, "and he can come back")
-- somebody still loading gets nothing; the moment they are ready, everything that already lies about -------------------------------
people = { bob }
do
	local target = Planes.list[bob.slot()]
	ctx.Weapons.give(target.n, "tack")
	ctx.Weapons.special(target.n, target.state.position, Flight.look(target.state))
	ctx.Batteries.drop(3, target.state.position)
	assert(#Weapons.mines >= 1 and #ctx.Batteries.drops >= 1, "something lies about")
	g.drain()
	local cat = h.addPlayer("Cat", 103)
	local got = {}
	local function listen(seconds)
		for _ = 1, seconds * 30 do
			h.step(1 / 30)
			g.drain(function(kind, data, m)
				if m.to == cat then
					table.insert(got, { kind = kind, data = data })
				end
				assert(m.to ~= "all" or kind == "Profile", kind .. " was sent to a client that is loading")
			end)
		end
	end
	listen(2)
	for _, e in got do
		assert(e.kind == "Profile", e.kind .. " while loading")
	end
	h.fire(cat, "Ready", "junk", {})
	local mines, drops = #Weapons.mines, #ctx.Batteries.drops
	got = {}
	g.drain(function(kind, data, m)
		if m.to == cat then
			table.insert(got, { kind = kind, data = data })
		end
	end)
	local tally = {}
	for _, e in got do
		assert(e.data.late, e.kind .. " says it is old news")
		tally[e.kind] = (tally[e.kind] or 0) + 1
	end
	assert(got[1].kind == "Phase" and (tally.Shot or 0) == mines and (tally.Drop or 0) == drops, "the world so far, the phase first")
	h.fire(cat, "Ready")
	local again = 0
	g.drain(function(_, _, m)
		again += if m.to == cat then 1 else 0
	end)
	assert(again == 0, "only once")
	h.step(0.1, 3)
	local snaps = 0
	g.drain(function(kind)
		snaps += if kind == "Snapshot" then 1 else 0
	end)
	assert(snaps > 0, "and the planes from now on")
	h.removePlayer(cat)
end
-- walls: somebody still learning only bounces, later they hurt
do
	local me = bob.slot()
	local level = ctx.Profile.level
	local function ram(lv)
		ctx.Profile.level = function()
			return lv
		end
		away()
		Planes.list[me].respawnAt = 0
		run(0.5)
		assert(Planes.list[me].alive, "Bob flies")
		bob.steer = function()
			return { steer = V2.zero, boost = true, roll = 0, brake = false }
		end
		bob.state = Flight.new(CF.lookAt(V.new(150, 80, 60), V.new(150, 80, 1000)), 58)
		put(me, bob.state.position, V.new(150, 80, 1000))
		events = {}
		run(4)
		return count("Bounce", function(d)
			return d.slot == me
		end), count("Hit", function(d)
			return d.weapon == "crash" and (d.slot == me or d.target == me)
		end)
	end
	local bounced, hurt = ram(1)
	assert(bounced > 0 and hurt == 0, "a new pilot only bounces off walls")
	bounced, hurt = ram(Combat.Crash.freeLevel)
	assert(bounced > 0 and hurt > 0, "walls hurt from level " .. Combat.Crash.freeLevel)
	ctx.Profile.level = level
end
g.healthy()
print("combat ok")
