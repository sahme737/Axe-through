--!nocheck
-- Batteries and POWER: bundles, giving, losing, robots, first matches, and what each POWER does to a gun.
local Game = require("./lib/game")
local g = Game.new({ seed = 4 })
local h, ctx = g.h, g.ctx
local V = h.env.Vector3
local M = h.require("Shared/Config/Missions")
local Combat = h.require("Shared/Config/Combat")
local Planes, Slots, Match, Batteries = ctx.Planes, ctx.Slots, ctx.Match, ctx.Batteries
local B = M.Batteries

local events = {}
local function run(seconds)
	for _ = 1, math.ceil(seconds * 30 - 1e-6) do
		h.step(1 / 30)
		g.drain(function(kind, data)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data })
			end
		end)
	end
end
local function of(kind)
	local list = {}
	for _, e in events do
		if e.kind == kind then
			table.insert(list, e.data)
		end
	end
	return list
end

local ann = h.addPlayer("Ann", 801)
h.fire(ann, "Play")
run(0.5)
local me = Slots.of(ann)
local bot = if me % 2 == 1 then 2 else 1
Batteries.drop(3, V.new(0, 60, 0))
assert(#Batteries.drops == 0, "nothing to collect in warmup")
Match.endsAt = 0
run(0.1)
local a, r = Slots.list[me].attrs, Slots.list[bot].attrs
assert(Match.phase == "Playing" and a.Batteries == B.firstMatch and a.Power == 1 and r.Batteries == 0, "a first match starts half full")

local function kill(n, by)
	local p = Planes.list[n]
	if not p.alive then
		Planes.spawn(n)
	end
	Planes.unprotect(n)
	p.state.position = V.new(0, 70, 0)
	Planes.hurt(n, by, 1e4, "pellet", V.zero)
end
-- giving
events = {}
Batteries.give(me, 5)
run(0.05)
assert(a.Batteries == 10 and a.Power == 2 and of("PowerUp")[1].slot == me and of("PowerUp")[1].power == 2, "POWER UP")
Batteries.give(me, 7)
assert(a.Batteries == 17 and a.Power == 2)
-- losing: at most five, only from the bar being filled
kill(me, bot)
assert(a.Batteries == 12 and a.Power == 2, "five")
kill(me, bot)
assert(a.Batteries == 10 and a.Power == 2, "down to the step")
Batteries.drops = {}
events = {}
kill(me, bot)
g.drain(function(kind, data)
	table.insert(events, { kind = kind, data = data })
end)
assert(a.Batteries == 10 and a.Power == 2, "never the step")
assert(of("Drop")[1].batteries == B.wreck + 2 and of("Drop")[1].team == Slots.list[me].team, "a wreck is worth its POWER")
Batteries.give(me, 100)
assert(a.Batteries == 40 and a.Power == 5)
kill(me, bot)
assert(a.Batteries == 40 and a.Power == 5, "a full pilot stays full")
-- robots: their share, with the rounding owed to them, and never past 3
B.botShare = 0.5
for _ = 1, 4 do
	Batteries.give(bot, 1)
end
assert(r.Batteries == 2, "half, rounded by turns")
Batteries.give(bot, 200)
assert(r.Power == B.botMax and r.Batteries == (B.botMax - 1) * B.perPower)
-- bundles: jump up, stay under the roof, the first to come takes it, they fade
do
	for _, p in Planes.list do
		p.alive, p.respawnAt = false, math.huge
	end
	Batteries.reset()
	Batteries.drop(3, V.new(0, 8, 0))
	assert(Batteries.drops[1].pos.Y == 22, "14 up")
	Batteries.drop(1, V.new(0, 1, 0))
	assert(Batteries.drops[2].pos.Y == B.floor, "never on the floor")
	Batteries.drop(1, V.new(0, 118, 0))
	assert(Batteries.drops[3].pos.Y <= 120)
	Batteries.drops = {}
	Batteries.drop(3, V.new(0, 60, 0))
	local p = Planes.list[me]
	p.alive, p.life = true, p.life + 1
	p.state.position = Batteries.drops[1].pos + V.new(B.radius + p.stats.radius - 0.5, 0, 0)
	local before = a.Batteries
	for _ = 1, 3 do
		Batteries.step(1 / 60, h.epoch + h.now)
	end
	assert(#Batteries.drops == 0 and a.Batteries == before + 3, "wingtips will do")
	-- your own wreck waits a second for the other side
	Batteries.drop(3, p.state.position, Slots.list[me].team)
	for _ = 1, 3 do
		Batteries.step(1 / 60, h.epoch + h.now)
	end
	assert(#Batteries.drops == 1)
	for _ = 1, 3 do
		Batteries.step(1 / 60, h.epoch + h.now + B.ownerDelay)
	end
	assert(#Batteries.drops == 0)
	p.alive = false
	for i = 1, B.maxInWorld + 5 do
		Batteries.drop(1, V.new(i, 60, 0))
	end
	assert(#Batteries.drops == B.maxInWorld, "the oldest goes")
	Batteries.step(1 / 60, h.epoch + h.now + B.life + 0.1)
	assert(#Batteries.drops == 0, "faded")
end
-- what POWER does
do
	Batteries.reset()
	local Rules = h.require("Shared/TargetRules")
	local thing = Rules.byNumber[141]
	local sprout = h.require("Shared/Config/Flight").Planes.sprout
	local hits = { 10, 10, 10, 9, 9 }
	for power = 1, 5 do
		Slots.set(Slots.list[me], "Power", power)
		assert(math.ceil(sprout.health / (Combat.Weapons.pellet.damage * M.Power.plane[power]) - 1e-9) == hits[power], "hits for a Sprout at " .. power)
		ctx.Targets.reset()
		ctx.Targets.hurt(thing.n, me, 10, "pellet", V.zero)
		assert(math.abs(ctx.Targets.health(thing.n) - (1 - math.min(1, 10 * M.Power.things[power] / M.Smash.health))) < 1e-6, "things at " .. power)
		-- a real pellet at a real plane
		local p, q = Planes.list[me], Planes.list[bot]
		for n, x in { [p] = V.new(180, 80, 20), [q] = V.new(200, 80, 20) } do
			n.alive, n.health, n.protectedUntil, n.stats = true, sprout.health, 0, sprout
			n.state.position, n.prev, n.base = x, x, x
			n.state.yaw, n.state.pitch, n.state.speed = -math.pi / 2, 0, 0
		end
		assert(ctx.Weapons.fire(me, V.new(185, 80, 20), V.new(1, 0, 0), nil), "fired")
		for i = 1, 6 do
			ctx.Weapons.step(1 / 60, h.epoch + h.now + i / 60)
		end
		assert(math.abs(sprout.health - q.health - 10 * M.Power.plane[power]) < 1e-6, `POWER {power}: {sprout.health - q.health}`)
		ctx.Weapons.clear()
		h.now += 0.5
		-- missiles come back in numbers
		Slots.set(Slots.list[me], "PlaneId", "sprout")
		Slots.set(Slots.list[me], "Special", "")
		p.spawnedAt = 0
		for _ = 1, 3 do
			ctx.Weapons.step(0.1, h.epoch + h.now)
			h.now += Combat.Missiles.refill
		end
		assert(Slots.list[me].attrs.SpecialAmmo == M.Power.missiles[power], `missiles at {power}`)
	end
end
-- a robot that takes over keeps them, and so does the next pilot
Slots.set(Slots.list[me], "Batteries", 25)
Slots.set(Slots.list[me], "Power", 3)
h.removePlayer(ann)
assert(Slots.isBot(me) and a.Batteries == 25)
g.healthy()
print("batteries ok")
