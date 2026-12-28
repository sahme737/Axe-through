--!nocheck
-- docs/FIGHT.md on the real server with a real clock and 70 ms each way: ten hits, missiles that hit, the roll that must be timed,
-- walls that break a lock, corks that leave fighters alone, robots that go easy on beginners, and shots that never fail in silence.
local Game = require("./lib/game")
local g = Game.new({ seed = 5 })
local h, ctx = g.h, g.ctx
local V, CF, V2 = h.env.Vector3, h.env.CFrame, h.env.Vector2
local Flight, Collide = h.require("Shared/Flight"), h.require("Shared/Collide")
local Combat, FlightConfig = h.require("Shared/Config/Combat"), h.require("Shared/Config/Flight")
local Missions, Layout = h.require("Shared/Config/Missions"), h.require("Shared/Layout")
local Planes, Slots, Weapons, Match = ctx.Planes, ctx.Slots, ctx.Weapons, ctx.Match
assert(h.epoch > 1.7e9, "the clock is a real one: 0 or a small number hid a gun that never fired")

local events, ann = {}, nil
local function run(seconds, each)
	for _ = 1, math.ceil(seconds * 60) do
		h.step(1 / 60)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data })
			end
			ann.hear(kind, data, m)
		end)
		ann.step(1 / 60)
		if each and each() then
			return
		end
	end
end
local function count(kind, test)
	local n = 0
	for _, e in events do
		n += if e.kind == kind and (not test or test(e.data)) then 1 else 0
	end
	return n
end

local thinking, corks = ctx.Bots.input, ctx.Toys.step
ctx.Toys.step = function() end
ctx.Jobs.step = function() end
local drive, idle = nil, { steer = V2.zero, boost = false, roll = 0, brake = false }
local foe
ctx.Bots.input = function(n)
	return if n == foe and drive then drive(Planes.list[n]) else idle
end

ann = Game.pilot(g, "Ann", 101, 0.07)
run(0.2)
ann.send("Play")
run(0.5)
local me = ann.slot()
while Match.phase ~= "Playing" do
	run(0.5)
end
foe = if me % 2 == 1 then 2 else 1
for _, p in Planes.list do
	if p.n ~= me then
		p.alive, p.respawnAt = false, math.huge
	end
end

local lane = 0
local function put(n, position, toward)
	local p = Planes.list[n]
	p.state = Flight.new(CF.lookAt(position, toward), p.stats.speed)
	p.prev = position
	p.base, p.baseAt, p.heard, p.heardAt = position, h.epoch + h.now, false, h.epoch + h.now
	p.protectedUntil, p.count = 0, 0
	p.health = p.stats.health
end
local function duel(gap) -- Ann behind a Sprout with full health, both level, in the living room
	Weapons.clear()
	run(0.3)
	events = {}
	ann.steer = function()
		return idle
	end
	lane = (lane + 1) % 5
	local at = V.new(110, 84, 20 + lane * 6)
	Planes.list[me].stats = FlightConfig.Planes.sprout
	ann.state = Flight.new(CF.lookAt(at, at + V.xAxis), 34)
	put(me, at, at + V.xAxis)
	local q = Planes.list[foe]
	q.stats, q.alive, q.respawnAt = FlightConfig.Planes.sprout, true, nil
	q.life += 1
	put(foe, at + V.xAxis * gap, at + V.xAxis * 500)
end
local function harmed(weapon)
	return count("Hit", function(d)
		return d.weapon == weapon and d.slot == foe and d.by == me
	end)
end
local function missile()
	local s = ann.state
	ann.send("Special", s.position + Flight.look(s) * Combat.MuzzleGap, Flight.look(s), ann.renderTime(), foe)
end
local function near() -- studs from the plane to the missile after it
	for _, shot in Weapons.live do
		if shot.target == foe then
			return (shot.position - Planes.list[foe].state.position).Magnitude
		end
	end
	return nil
end

-- ten hits ------------------------------------------------------------------------------------------------------------------
duel(45)
local nextShot, began = 0, h.now
run(6, function()
	if h.now >= nextShot then
		nextShot = h.now + 1 / Combat.Weapons.pellet.rate
		local s = ann.state
		local muzzle = s.position + Flight.look(s) * Combat.MuzzleGap
		local way = (Planes.list[foe].state.position - muzzle).Unit
		ann.send("Fire", muzzle, way, ann.renderTime())
	end
	return not Planes.list[foe].alive
end)
local took = h.now - began
run(0.05)
local hits = harmed("pellet")
print(`a Sprout is down after {hits} hits, {math.round(took * 10) / 10} s`)
assert(hits == 10 and not Planes.list[foe].alive and took < 3, "ten pellets down a Sprout")
assert(Weapons.warned == 0, "an honest trigger warns nobody")

-- missiles ------------------------------------------------------------------------------------------------------------------
local rolled
-- one missile at a plane that weaves gently; `roll` = studs at which it starts a roll
local function try(gap, roll)
	duel(gap)
	local phase, side = h.env.Random.new(lane * 7 + math.floor(h.now)):NextNumber(0, 6), if lane % 2 == 0 then 1 else -1
	rolled = nil
	drive = function()
		local d = near()
		local go = roll and not rolled and d and d <= roll
		rolled = rolled or (go and d or nil)
		return { steer = V2.new(0.45 * math.sin(h.now * 3 + phase), 0), boost = false, roll = if go then side else 0, brake = false }
	end
	Weapons.give(me, "rocket")
	run(0.75) -- hold the lock
	assert(Weapons.locked(me) == foe, "locked")
	missile()
	run(3.6, function()
		return harmed("rocket") > 0 or Slots.list[me].attrs.SpecialAmmo < 2 and near() == nil and #Weapons.live == 0
	end)
	drive = nil
	return harmed("rocket") > 0
end
local N = 20
local function rate(gap, roll)
	local hit = 0
	for _ = 1, N do
		hit += if try(gap, roll) then 1 else 0
		assert(not roll or rolled, "it did roll")
	end
	return hit
end
local dodges = 0
local goals = ctx.Goals.count
ctx.Goals.count = function(n, event, amount)
	dodges += if event == "dodge" then 1 else 0
	return goals(n, event, amount)
end
local weaving = rate(70)
assert(dodges == 0)
local early = rate(105, 100)
assert(dodges == 0, "a roll begun too early shakes nothing")
local late = rate(80, 45)
print(`missiles that hit, of {N}: weaving gently {weaving}, roll begun at 100 studs {early}, at 45 studs {late}`)
assert(weaving >= N * 0.8, "a locked missile hits somebody who only weaves")
assert(early >= N * 0.8, "rolling early does not help")
assert(late <= N / 2 and dodges == N, "a roll at the right moment does")
ctx.Goals.count = goals

-- a wall in between
local blocked = Collide.blocked
local function hidden(seconds)
	duel(90)
	Weapons.give(me, "rocket")
	run(0.75)
	missile()
	run(0.3)
	assert(near(), "on its way")
	local untilTime = h.now + seconds
	Collide.blocked = function(a, b)
		return h.now < untilTime or blocked(a, b)
	end
	run(seconds + 0.05)
	Collide.blocked = blocked
	return near() ~= nil
end
assert(hidden(0.25), "a chair leg does not save you")
assert(not hidden(0.8), "a corner does")

-- two of them
duel(60)
Weapons.give(me, "rocket")
run(0.75)
missile()
run(1.4)
assert(harmed("rocket") == 1 and Planes.list[foe].alive and math.abs(Planes.list[foe].health - 30) < 1, "the first takes 70")
missile()
run(3, function()
	return not Planes.list[foe].alive
end)
assert(harmed("rocket") == 2 and not Planes.list[foe].alive, "the second takes it down")

-- corks leave fighters alone ----------------------------------------------------------------------------------------------------
do
	local guard
	for _, one in ctx.Toys.guards do
		if ctx.Targets.up(one.target.n) and ctx.Targets.team(one.target.n) == Planes.list[foe].team and (not guard or one.rule.range > guard.rule.range) then
			guard = one
		end
	end
	local top = h.require("Shared/TargetRules").at(guard.target, h.epoch + h.now) + V.new(0, 2, 0)
	local spot
	for a = 0, 330, 30 do
		local p = top + V.new(math.cos(math.rad(a)) * 30, 14, math.sin(math.rad(a)) * 30)
		spot = spot or (not blocked(top, p) and p or nil)
	end
	local fired = 0
	Weapons.cork = function()
		fired += 1
	end
	for _, one in ctx.Toys.guards do
		one.shootAt = 0
	end
	local clock = Match.clock
	Match.clock = function()
		return 100
	end
	ann.silent = true
	local function wait(seconds)
		fired = 0
		for i = 1, seconds * 60 do
			put(me, spot, spot + V.xAxis)
			corks(1 / 60, h.epoch + h.now)
			h.now += 1 / 60 -- nothing else moves
			if fired > 0 then
				return i / 60
			end
		end
		return nil
	end
	Planes.list[me].foughtAt = 0 -- the duel is over
	assert(wait(4), "a guard shoots at somebody who flies by")
	put(me, spot, spot + V.xAxis)
	h.step(1 / 60)
	Planes.hurt(me, foe, 1, "pellet", spot)
	local quiet = wait(8)
	assert(quiet and quiet >= Missions.Guards.fighting - 0.3, "not at somebody who was just hit: " .. tostring(quiet))
	put(foe, V.new(0, 60, 0), V.new(0, 60, 50))
	Planes.list[foe].alive = true
	put(me, spot, spot + V.xAxis)
	h.step(1 / 60)
	Planes.hurt(foe, me, 1, "pellet", spot)
	quiet = wait(8)
	assert(quiet and quiet >= Missions.Guards.fighting - 0.3, "nor at somebody who just hit: " .. tostring(quiet))
	Planes.hurt(me, 0, 1, "cork", spot)
	assert(wait(4), "a cork is no plane")
	Match.clock = clock
	ann.silent = false
end

-- the boost after an escape: the allowance opens for an enemy that flew past, and not for nothing ------------------------------------
do
	duel(60)
	local p = Planes.list[me]
	local at = p.state.position
	ann.steer = function()
		return idle
	end
	p.reserve = 100
	run(0.3)
	assert(p.reserve < 160, "nobody passed")
	put(foe, at - V.xAxis * 6, at + V.xAxis * 200)
	drive = function(q)
		q.state.speed = 70
		return idle
	end
	p.reserve = 0
	run(1.5, function()
		return p.reserve > 150
	end)
	assert(p.reserve > 150, "it overshot: a full tank may be flown")
	drive = nil
end

-- robots and beginners ----------------------------------------------------------------------------------------------------------------
do
	local brain = ctx.Bots.brains[foe]
	local tier = table.clone(Slots.list[foe].tier)
	tier.rollChance = 1
	Slots.list[foe].tier = tier
	local learning = Slots.list[me].learning
	Slots.list[me].learning = true
	ctx.Bots.threat(foe, { target = foe, age = 0, position = V.zero })
	assert(brain.rollAt == 0, "no rolling away from beginners")
	Slots.list[me].learning = false
	ctx.Bots.threat(foe, { target = foe, age = 0, position = V.zero })
	assert(brain.rollAt > 0, "but from pilots")
	-- the air brake: hit from behind
	local function brakes()
		duel(-30)
		local pressed = false
		brain.brakeAt, brain.brakeEnd = 0, 0
		ctx.Bots.hurt(foe, me)
		put(foe, V.new(200, 84, 20), V.new(400, 84, 20))
		put(me, V.new(170, 84, 20), V.new(400, 84, 20))
		drive = function()
			local input = thinking(foe, 1 / 60)
			pressed = pressed or input.brake
			return input
		end
		h.step(1 / 60)
		drive = nil
		return pressed
	end
	assert(brakes(), "a robot throws out the brakes")
	Slots.list[me].learning = true
	assert(not brakes(), "but not on a beginner")
	Slots.list[me].learning = learning
end

-- something to chase ------------------------------------------------------------------------------------------------------------------------
do
	local far = {}
	for _, p in Planes.list do -- two enemies at the other end of the house, the rest out of the way
		if p.team == Planes.list[foe].team then
			table.insert(far, p.n)
			p.alive = #far <= 2
		end
	end
	local function away()
		for i = 1, 2 do
			put(far[i], V.new(-150 - i * 30, 60, 0), V.new(0, 60, 0))
			ctx.Bots.brains[far[i]].bait, ctx.Bots.brains[far[i]].target = 0, 0
		end
		put(me, V.new(150, 84, 20), V.new(400, 84, 20))
	end
	local function sent()
		away()
		for i = 1, 70 do
			h.now += 1 / 60
			ctx.Bots.step(1 / 60, h.epoch + h.now)
		end
		local n = 0
		for _, b in ctx.Bots.brains do
			n += if b.bait == me then 1 else 0
		end
		return n
	end
	local p = Planes.list[me]
	p.tookOff = 1
	p.gotAt = h.epoch + h.now
	assert(sent() == 0, "a fresh shoot-down: nobody is sent")
	p.gotAt = h.epoch + h.now - Missions.Bots.bait.after - 1
	assert(sent() == 1, "one robot, and only one")
	local brain = ctx.Bots.brains[foe]
	for _, b in ctx.Bots.brains do
		brain = if b.bait == me then b else brain
	end
	brain.thing, brain.lined = 101, true -- it was on an attack run
	thinking(brain.n, 1 / 60)
	assert(brain.job == "bait" and brain.target == 0 and not brain.lined, "it comes to be chased")
	p.gotAt = h.epoch + h.now
	ctx.Bots.step(1, h.epoch + h.now + 1)
	assert(brain.bait == 0, "over once they got somebody")
	away()
	p.gotAt = 0
	brain.target, brain.job = me, "fight"
	ctx.Bots.step(1, h.epoch + h.now + 3)
	assert(brain.bait == 0, "never on top of a chaser")
	brain.target, brain.job = 0, "roam"
	-- shot below 40% by a person: no healing any more, until it goes down
	local q = Planes.list[foe]
	q.alive, q.health, q.protectedUntil, q.marked = true, 50, 0, false
	assert(Planes.heal(foe, 5), "still above")
	Planes.hurt(foe, me, 20, "pellet", V.zero)
	assert(q.marked and not Planes.heal(foe, 50) and q.health == 35, "it does not get away")
	Planes.spawn(foe)
	assert(not q.marked)
end

-- pickups and jobs ----------------------------------------------------------------------------------------------------------------------
do
	local left = {}
	for _, spot in ctx.Pickups.list do
		for _, kind in spot.kinds do
			assert(kind == "rocket" or kind == "glue", spot.info.id .. " " .. kind)
		end
		assert(#spot.kinds > 0 and spot.folder.Parent)
		left[spot.info.id] = true
	end
	for _, info in Layout.Pickups do
		assert(not info.bonus or left[info.id], "a shortcut always pays: " .. info.id)
	end
	assert(#ctx.Pickups.list >= 10 and #ctx.Pickups.list < #Layout.Pickups)
	assert(#Missions.JobRules.at == 2 and Missions.JobRules.at[1] == 80 and Missions.JobRules.at[2] == 170)
end

-- refused shots are heard about, once -----------------------------------------------------------------------------------------------------
do
	duel(60)
	h.warnings = {}
	local function bad(time)
		local s = Planes.list[me].state
		h.fire(ann.player, "Fire", s.position, Flight.look(s), time)
		run(0.15)
	end
	local good = h.epoch
	bad(0 / 0)
	bad(0 / 0)
	bad(good + h.now)
	bad(0 / 0)
	bad(0 / 0)
	assert(Weapons.warned == 0 and #h.warnings == 0, "two in a row is a bad line")
	for _ = 1, 6 do
		bad(0 / 0)
	end
	assert(Weapons.warned == 1 and #h.warnings == 1 and string.find(h.warnings[1], "refused"), "three in a row is a fault, told once")
end

g.healthy()
print("fight rules ok")
