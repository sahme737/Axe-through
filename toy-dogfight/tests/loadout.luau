--!nocheck
-- The missile slot and what single planes do: each missile fired by a person through the remote, Grizzly's slow gun, Night Manta's bombs, ice.
local Game = require("./lib/game")
local g = Game.new({ seed = 2 })
local h, ctx = g.h, g.ctx
local env = h.env
local V, CF, V2 = env.Vector3, env.CFrame, env.Vector2
local Flight, Snapshot = h.require("Shared/Flight"), h.require("Shared/Snapshot")
local Combat, FlightConfig = h.require("Shared/Config/Combat"), h.require("Shared/Config/Flight")
local TargetRules = h.require("Shared/TargetRules")
local Planes, Slots, Weapons, Targets, Match = ctx.Planes, ctx.Slots, ctx.Weapons, ctx.Targets, ctx.Match
local M = Combat.Missiles

local events = {}
local ann
local function run(seconds, each)
	for _ = 1, math.ceil(seconds * 60) do
		h.step(1 / 60)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data })
			end
			if ann then
				ann.hear(kind, data, m)
			end
		end)
		if ann then
			ann.step(1 / 60)
		end
		if each then
			each()
		end
	end
end
local function list(kind, test)
	local out = {}
	for _, e in events do
		if e.kind == kind and (not test or test(e.data)) then
			table.insert(out, e.data)
		end
	end
	return out
end
local idle = { steer = V2.zero, boost = false, roll = 0, brake = false }
local drive = {}
ctx.Toys.step = function() end
ctx.Bots.input = function(n)
	return drive[n] and drive[n](Planes.list[n]) or idle
end
ann = Game.pilot(g, "Ann", 101, 0.06)
run(0.2)
ann.send("Play")
run(0.5)
local me = ann.slot()
while Match.phase ~= "Playing" do
	run(0.5)
end
local foe = if me % 2 == 1 then 2 else 1
for _, p in Planes.list do
	if p.n ~= me then
		p.alive, p.respawnAt = false, math.huge
	end
end
local slot = Slots.list[me]
local function place(position, toward, plane)
	ann.state = Flight.new(CF.lookAt(position, toward), FlightConfig.Planes[plane or "sprout"].speed)
	local p = Planes.list[me]
	p.stats = FlightConfig.Planes[plane or "sprout"]
	p.state = Flight.new(CF.lookAt(position, toward), p.stats.speed)
	p.prev, p.base, p.baseAt, p.heard, p.heardAt, p.protectedUntil, p.count, p.health = position, position, h.epoch + h.now, false, h.epoch + h.now, 0, 0, p.stats.health
	p.alive = true
end
local function put(n, position, toward)
	local p = Planes.list[n]
	p.alive, p.life, p.respawnAt = true, p.life + 1, nil
	p.stats = FlightConfig.Planes.sprout
	p.state = Flight.new(CF.lookAt(position, toward), p.stats.speed)
	p.prev, p.protectedUntil, p.health, p.rolledAt, p.icedAt = position, 0, p.stats.health, -100, -100
end
local function duel(gap, aside)
	Weapons.clear()
	run(0.8)
	place(V.new(110, 84, 40), V.new(300, 84, 40))
	put(foe, V.new(110 + gap, 84, 40 + (aside or 0)), V.new(400, 84, 40 + (aside or 0)))
	run(0.15)
	events = {}
end
local function press(target)
	local s = ann.state
	ann.send("Special", s.position + Flight.look(s) * 5, Flight.look(s), ann.serverTime(), target)
end
local function hits(weapon, n)
	return list("Hit", function(d)
		return d.weapon == weapon and d.slot == (n or foe) and d.by == me
	end)
end

-- what is in the slot is what a pickup and the refill give; the wait is its own ------------------------------------------------------------
for id, wait in M.loadout do
	Slots.set(slot, "Missile", id)
	Weapons.lost(me)
	place(V.new(110, 84, 40), V.new(300, 84, 40))
	assert(Weapons.give(me, "rocket") and slot.attrs.Special == id and slot.attrs.SpecialAmmo == Combat.Weapons[id].ammo, "pickup gives " .. id)
	assert(Weapons.give(me, "marble") and slot.attrs.Special == "marble", "other pickups stay what they are")
	Weapons.lost(me)
	Planes.list[me].spawnedAt = h.epoch + h.now - 100
	local from = h.now
	run(wait + 1, function()
		place(V.new(110, 84, 40), V.new(300, 84, 40))
		from = if slot.attrs.Special == "" then h.now else from
	end)
	assert(slot.attrs.Special == id and slot.attrs.SpecialAmmo >= 1, "refill gives " .. id)
end
for _, bad in { "nonsense", "firework", "pudding", 5 } do -- never anything that is not a missile
	slot.attrs.Missile = bad
	Weapons.lost(me)
	Weapons.give(me, "rocket")
	assert(slot.attrs.Special == "rocket", "slot with " .. tostring(bad) .. " gave " .. slot.attrs.Special)
end

-- every missile that homes locks and hits; what each one does -------------------------------------------------------------------------------------
local report = {}
for _, id in { "rocket", "duck", "swarm", "lolly", "pickle" } do
	local w = Combat.Weapons[id]
	duel(50)
	Slots.set(slot, "Missile", id)
	Weapons.give(me, "rocket")
	run(0.75)
	events = {}
	press(foe)
	run(if id == "pickle" then 5 else 3)
	local shots = list("Shot")
	assert(#shots == 1 and shots[1].weapon == id and shots[1].target == foe and shots[1].slot == me and shots[1].vel, id .. ": one event with its target")
	assert(#list("ShotEnd") == w.count, `{id}: {#list("ShotEnd")} ends for {w.count}`)
	local n, sum = #hits(id), 0
	for _, d in hits(id) do
		sum += d.damage
	end
	table.insert(report, `{id} {n} x {if n > 0 then math.floor(sum / n) else 0}`)
	if id ~= "pickle" then
		assert(n >= 1, id .. " never hit someone flying straight")
	end
	assert(id ~= "swarm" or n >= 3, "swarm " .. n)
end
print("  on somebody flying straight on: " .. table.concat(report, ", "))
duel(75) -- the pickle: only who does not look. He stands
drive[foe] = function()
	return { steer = V2.zero, boost = false, roll = 0, brake = true }
end
Slots.set(slot, "Missile", "pickle")
Weapons.give(me, "rocket")
run(0.65)
press(foe)
run(1.5)
assert(#hits("pickle") == 1 and Planes.list[foe].alive and Planes.list[foe].health < 10, `pickle: {#hits("pickle")} hits, {Planes.list[foe].health} left`)
drive[foe] = nil

-- ice ------------------------------------------------------------------------------------------------------------------------------------------------------------
duel(50)
local p = Planes.list[foe]
local cruise = p.state.speed
assert(Planes.hurt(foe, me, 5, "lolly", p.state.position, 1, 0.4))
run(1)
assert(list("Hit")[1].slow == 0.4 and p.state.speed < cruise * 0.75, `frozen: {p.state.speed} of {cruise}`)
run(Combat.Slow.time)
events = {}
Planes.hurt(foe, me, 5, "lolly", p.state.position, 1, 0.4)
run(0.2)
assert(#list("Hit") == 1 and list("Hit")[1].slow == nil, "no new ice so soon")
events = {}
Planes.hurt(me, foe, 5, "lolly", V.zero, 1, 0.4) -- a person: told once, then rests, and a roll shakes it off
run(0.1)
assert(list("Hit")[1].slow == 0.4)
Planes.list[me].rolledAt = h.epoch + h.now
run(1)
events = {}
Planes.hurt(me, foe, 5, "lolly", V.zero, 1, 0.4)
run(0.1)
assert(list("Hit")[1].slow == nil, "ice right after a roll")

-- party bomb: the burst and at most two poppers on one thing --------------------------------------------------------------------------------------------------------
duel(60)
Weapons.lost(me)
Slots.set(slot, "Missile", "party")
Weapons.give(me, "rocket")
put(foe, V.new(154, 69, 40), V.new(400, 69, 40))
local many = 0
press(nil)
run(3)
local party = hits("party")
assert(#list("Shot") == 1 and #list("ShotEnd") == 1 and #party <= 1 + Combat.Split.most, #party .. " party hits")
for _ = 1, 12 do -- wherever it bursts beside somebody
	duel(200)
	put(foe, V.new(110, 84, -20), V.new(110, 84, 400))
	drive[foe] = function(q)
		q.state.position = V.new(110, 84, -20)
		return idle
	end
	Weapons.lost(me)
	Weapons.give(me, "rocket")
	press(nil)
	run(2.6, function()
		for _, shot in Weapons.live do
			if shot.weapon.id == "party" then
				shot.position = V.new(110 + 20, 84, -20 + many * 2 - 10) -- (moved there by the test)
				shot.age = 5
			end
		end
	end)
	many += 1
	local sum = 0
	for _, d in hits("party") do
		sum += d.damage
	end
	assert(#hits("party") <= 1 + Combat.Split.most, #hits("party") .. " hits from one bomb")
	assert(sum <= 45 + 2 * 45 * 0.3 + 0.1, "party did " .. sum)
end
drive[foe] = nil

-- Grizzly: half the shots however fast they come in. Sprout: all ----------------------------------------------------------------------------------------------------------
local function hammer(plane)
	duel(150)
	place(V.new(-60, 90, 40), V.new(300, 90, 40), plane)
	run(0.3)
	events = {}
	run(4, function()
		if math.abs(ann.state.position.X) > 100 then
			place(V.new(-60, 90, 40), V.new(300, 90, 40), plane)
		end
		h.fire(ann.player, "Fire", Planes.list[me].state.position, Flight.look(Planes.list[me].state), h.epoch + h.now)
	end)
	return #list("Shot")
end
local sprout, grizzly = hammer("sprout"), hammer("grizzly")
local rate = Combat.Weapons.pellet.rate * Combat.Rewind.rateSlack * 4
assert(sprout <= rate + Combat.Rewind.rateBurst + 1 and sprout > rate * 0.8, "sprout " .. sprout)
assert(grizzly <= rate / 2 + Combat.Rewind.rateBurst + 1 and grizzly > rate * 0.4, "grizzly " .. grizzly)
print(`  60 Fire a second for 4 s: sprout {sprout} shots, grizzly {grizzly}`)

-- Night Manta: over their toy bombs fall by themselves, never on planes, never over your own -----------------------------------------------------------------------------------
local toy, own
for _, e in Targets.list do
	if e.alive and e.target.group ~= "base" then
		toy = if e.team == 3 - Slots.list[me].team then e else toy
		own = if e.team == Slots.list[me].team then e else own
	end
end
assert(toy and own)
local function over(e, plane)
	duel(200)
	Planes.list[foe].alive = false
	local at = TargetRules.at(e.target, h.epoch + h.now)
	local start = at + V.new(-60, 45, 0)
	if h.require("Shared/Collide").blocked(start, at + V.new(0, 45, 0)) then
		start = at + V.new(60, 45, 0)
	end
	place(start, V.new(at.X, start.Y, at.Z), plane)
	events = {}
	local health = e.health
	if plane == "manta" then
		put(foe, start + (at - start) * 0.5 + V.new(0, -20, 0), start) -- somebody below: not what it is for
		Planes.list[foe].alive = false
	end
	run(4)
	return #list("Shot", function(d)
		return d.weapon == "pudding"
	end), health - e.health
end
local bombs, took = over(toy, "manta")
assert(bombs >= 1 and bombs <= 4 and took > 0, `manta: {bombs} bombs, {took} damage`)
assert(over(toy, "sprout") == 0, "a sprout bombs")
assert((over(own, "manta")) == 0, "bombs over your own")
assert(#list("Hit") == 0)
print(`  Night Manta over a toy: {bombs} bombs, {math.floor(took)} damage`)
g.healthy()
print("loadout: ok")
