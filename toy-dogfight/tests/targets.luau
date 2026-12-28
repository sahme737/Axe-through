--!nocheck
-- Things that can be hit: where they are, what hits them, breaking and coming back, corks, gold pickups, what goes over the wire.
local Game = require("./lib/game")
local g = Game.new({ seed = 3 })
local h, ctx = g.h, g.ctx
local V, CF = h.env.Vector3, h.env.CFrame
local M = h.require("Shared/Config/Missions")
local C = h.require("Shared/Config/Match")
local Combat = h.require("Shared/Config/Combat")
local Flight = h.require("Shared/Flight")
local Layout = h.require("Shared/Layout")
local Rules = h.require("Shared/TargetRules")
local Planes, Slots, Match, Targets, Bases, Weapons = ctx.Planes, ctx.Slots, ctx.Match, ctx.Targets, ctx.Bases, ctx.Weapons
local folder = g.state.Targets

local events = {}
local function hear(kind, data, m)
	if kind ~= "Snapshot" then
		table.insert(events, { kind = kind, data = data, to = m.to })
	end
end
local function run(seconds, dt)
	dt = dt or 1 / 60
	for _ = 1, math.ceil(seconds / dt - 1e-6) do
		h.step(dt)
		g.drain(hear)
	end
end
local function of(kind, test)
	local list = {}
	for _, e in events do
		if e.kind == kind and (not test or test(e.data)) then
			table.insert(list, e)
		end
	end
	return list
end
local function now()
	return h.epoch + h.now
end

-- the rules alone -----------------------------------------------------------------------------------------------------------
do
	assert(Rules.byNumber[101].id == "RedBase" and Rules.byNumber[102].id == "BlueBase")
	for i, t in Layout.Toys do
		assert(Rules.byNumber[110 + i] == t and t.n == 110 + i)
	end
	for i, t in Layout.Smash do
		assert(Rules.byNumber[140 + i] == t and t.n == 140 + i)
	end
	local ids = {}
	for _, t in Rules.list do
		assert(not ids[t.id] and folder:GetAttribute(t.id) == (if t.group == "job" then nil else 4), t.id .. " is whole and unique")
		ids[t.id] = true
	end
	for _, home in { "Living", "Kitchen" } do
		Rules.homes(home)
		assert(Rules.byNumber[101].room == home and Rules.spot(1).room == home and Rules.spot(2).room ~= home, "bases move house")
		for _, t in Rules.list do
			if t.group == "job" then
				continue -- tests/jobs
			end
			local team = Rules.team(t, home)
			local want = if t.group == "smash" or t.kind == "blimp" then 0 elseif t.room == home then 1 else 2
			assert(team == want, t.id)
		end
	end
	local tank = Rules.byNumber[113]
	assert(tank.kind == "tank" and (Rules.at(tank, 0) - tank.position).Magnitude < 1e-6)
	local length = (tank.to - tank.position).Magnitude
	assert((Rules.at(tank, length / 8) - tank.to).Magnitude < 1e-3 and (Rules.at(tank, length / 4) - tank.position).Magnitude < 1e-3, "there and back at 8 studs a second")
	assert(Rules.heading(tank, 1):Dot(tank.to - tank.position) > 0 and Rules.heading(tank, length / 8 + 1):Dot(tank.to - tank.position) < 0)
	local base = Rules.byNumber[101]
	local at, half = base.position, base.half
	assert(Rules.sweep(base, at + V.new(100, 0, 0), at + V.new(-100, 0, 0), 2, 0) and not Rules.sweep(base, at + V.new(100, half.Y + 3, 0), at + V.new(-100, half.Y + 3, 0), 2, 0), "a box")
	assert(math.abs(Rules.sweep(base, at + V.new(half.X + 12, 0, 0), at + V.new(half.X - 8, 0, 0), 2, 0) - 0.5) < 1e-6, "where it meets the side")
	assert(Rules.distance(base, at, 0) == 0 and math.abs(Rules.distance(base, at + V.new(0, half.Y + 5, 0), 0) - 5) < 1e-6)
	for count, want in { [0] = { 1, 0 }, [9] = { 1, 9 }, [10] = { 2, 0 }, [39] = { 4, 9 }, [40] = { 5, 10 } } do
		local level, into = Rules.power(count)
		assert(level == want[1] and into == want[2], `{count} batteries: {level}, {into}`)
	end
	assert(Rules.baseHealth({ "person", "rookie" }) == M.Base.seat.person + M.Base.seat.rookie)
end

-- a quiet house with one shooter --------------------------------------------------------------------------------------------------
local ann = h.addPlayer("Ann", 701)
h.fire(ann, "Play")
run(0.5)
Match.endsAt = 0
run(0.2)
assert(Match.phase == "Playing")
Match.endsAt = now() + 200
ctx.Bots.input = function()
	return { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = false }
end
local toys = ctx.Toys.step
ctx.Toys.step, ctx.Pickups.step, ctx.Batteries.step = function() end, function() end, function() end
ctx.Jobs.step = function() end -- tests/jobs
local me = Slots.of(ann)
local foeBase, myBase = 103 - Slots.list[me].team, 100 + Slots.list[me].team
local function away()
	for _, p in Planes.list do
		p.alive, p.respawnAt = false, math.huge
	end
end
-- the plane stands still here, so a shot goes exactly where it points
local function stand(n, at, look)
	local p = Planes.list[n]
	p.alive, p.health, p.protectedUntil, p.parked, p.heard = true, p.stats.health, 0, false, true
	p.state = Flight.new(CF.lookAt(at, look), 0)
	p.prev, p.base, p.baseAt = at, at, now()
	p.heardAt, p.activeAt, p.stamp, p.lag = now(), now(), now(), 0
	Slots.set(Slots.list[n], "Alive", true)
	return p
end
local function shootAt(n, at, look)
	local p = stand(n, at, look)
	Weapons.fire(n, p.state.position, Flight.look(p.state), nil)
end
local function open(at, reach, thing) -- a free line of sight to a point, with nothing else in the way
	for i = 0, 40 do
		local dir = Flight.direction(i * 0.7, -0.15 - (i % 4) * 0.12)
		local from = at - dir * reach
		local met = Targets.first(nil, from, at - dir * 2, 4, 0, now())
		if not h.require("Shared/Collide").blocked(from, at) and (not met or met == thing) then
			return from
		end
	end
	error("no way to see it")
end
Slots.set(Slots.list[me], "PlaneId", "sprout")
Planes.list[me].stats = h.require("Shared/Config/Flight").Planes.sprout

do -- three pellets, one word to the shooter, no ShotEnd, back later
	away()
	local t = Rules.byNumber[141]
	local from = open(t.position, 50, t.n)
	events = {}
	for i = 1, 3 do
		assert(Targets.up(t.n), "still whole after " .. i - 1)
		shootAt(me, from, t.position)
		run(0.3)
	end
	assert(not Targets.up(t.n) and folder:GetAttribute(t.id) == 0, "broken")
	assert(#of("ShotEnd") == 0, "clients find the end themselves")
	local hits, down = of("TargetHit"), of("TargetDown")
	assert(#hits == 3 and hits[1].to == ann and hits[1].data.n == t.n and hits[1].data.damage == 10 and hits[1].data.shot, "only the shooter is told")
	assert(#down == 1 and down[1].to == "all" and down[1].data.by == me and down[1].data.how == "shot")
	assert(Slots.list[me].attrs.Smashed == 1 and Slots.list[me].attrs.Score == M.Score.smash)
	assert(#of("Drop") == 1 and of("Drop")[1].data.batteries == M.Smash.batteries)
	h.now += M.Smash.back - 1
	run(0.1)
	assert(not Targets.up(t.n))
	stand(me, t.position + V.new(0, 25, 0), t.position + V.new(0, 25, 50))
	h.now += 1
	run(0.1)
	assert(not Targets.up(t.n), "not in somebody's face")
	away()
	run(0.1)
	assert(Targets.up(t.n) and folder:GetAttribute(t.id) == 4, "back")
end
do -- flying through one is free, except when just launched; into a toy hurts the toy
	local t = Rules.byNumber[141]
	local p = stand(me, t.position, t.position + V.new(0, 0, 50))
	p.protectedUntil = now() + 5
	Targets.step(0, now())
	assert(Targets.up(t.n), "protected: straight through")
	p.protectedUntil = 0
	events = {}
	Targets.step(0, now())
	g.drain(hear)
	assert(not Targets.up(t.n) and of("TargetDown")[1].data.how == "ram" and p.health == p.stats.health, "smashed for nothing")
	local toy
	for i, x in Layout.Toys do
		if x.kind == "gun" and Targets.team(110 + i) ~= Slots.list[me].team then
			toy = x
		end
	end
	stand(me, toy.position, toy.position + V.new(0, 0, 50))
	Targets.step(0, now())
	Targets.step(0, now() + 0.5)
	assert(math.abs(Targets.health(toy.n) - (112 - 40) / 112) < 1e-6 and p.health == p.stats.health, "once a second")
	Targets.step(0, now() + 1.1)
	Targets.step(0, now() + 2.2)
	assert(not Targets.up(toy.n))
	away()
	Targets.reset()
end
do -- our own things let our shots through; both teams may pop the blimp
	local own, blimp
	for i, x in Layout.Toys do
		if x.kind == "gun" and Targets.team(110 + i) == Slots.list[me].team then
			own = x
		elseif x.kind == "blimp" then
			blimp = x
		end
	end
	assert(not Targets.hurt(own.n, me, 50, "pellet", own.position) and Targets.health(own.n) == 1)
	local at = Rules.at(blimp, now())
	shootAt(me, at + V.new(0, 0, 60), at)
	run(0.3)
	assert(Targets.health(blimp.n) < 1, "hers")
	local foe = if me % 2 == 1 then 2 else 1
	assert(Targets.hurt(blimp.n, foe, 7, "pellet", at), "and theirs")
	assert(Targets.hurt(own.n, foe, 7, "pellet", own.position), "our gun is their target")
	Targets.reset()
end
do -- a base: pellets once, a rocket twice, a shot into its wall counts, a missile homes on it
	away()
	local base = Rules.byNumber[foeBase]
	local before = Bases.share(103 - foeBase == 1 and 2 or 1)
	local team = foeBase - 100
	local from = open(base.position + V.new(0, base.half.Y + 1.8, 0), 70, foeBase)
	before = Bases.share(team)
	shootAt(me, from, base.position + V.new(0, base.half.Y, 0))
	run(0.4)
	assert(math.abs((before - Bases.share(team)) * Bases.full - 10) < 1e-6, "one pellet")
	assert(Slots.list[me].attrs.BaseDamage >= 0 and Bases.underFire(team))
	before = Bases.share(team)
	Slots.set(Slots.list[me], "Special", "rocket")
	Slots.set(Slots.list[me], "SpecialAmmo", 1)
	local p = stand(me, from, base.position + V.new(12, base.half.Y + 8, 0))
	events = {}
	assert(Weapons.special(me, from, Flight.look(p.state), nil, foeBase))
	g.drain(hear)
	assert(of("Shot")[1].data.target == foeBase, "locked on a thing without waiting")
	run(1.5)
	assert(math.abs((before - Bases.share(team)) * Bases.full - 70 * M.Base.special) < 1e-6, "a missile feels like the big one: " .. (before - Bases.share(team)) * Bases.full)
	before = Bases.share(3 - team)
	assert(not Targets.hurt(myBase, me, 100, "rocket", V.zero) and Bases.share(3 - team) == before, "never our own")
	assert(Targets.behind({ foeBase }, base.position + V.new(0, base.half.Y + 1.5, 0), 3 - team, now()) == foeBase and not Targets.behind({ foeBase }, base.position + V.new(0, base.half.Y + 3, 0), 3 - team, now()))
end
do -- splash by distance to the surface
	away()
	local t = Rules.byNumber[142]
	local all = {}
	local real = Targets.hurt
	Targets.hurt = function(n, by, amount, ...)
		all[n] = amount
		return real(n, by, amount, ...)
	end
	local from = open(t.position, 45, t.n)
	Slots.set(Slots.list[me], "Special", "marble")
	Slots.set(Slots.list[me], "SpecialAmmo", 3)
	local p = stand(me, from, t.position + V.new(0, 12, 0))
	Weapons.special(me, from, Flight.look(p.state), nil, nil)
	run(2.4)
	assert(all[t.n] and all[t.n] > 0 and all[t.n] <= 50 and not Targets.up(t.n), "a marble near it is enough")
	Targets.hurt = real
	Targets.reset()
end
do -- corks: turning beats them, they never finish anybody, half for beginners, quiet at first
	Weapons.clear()
	away()
	local foe = if me % 2 == 1 then 2 else 1 -- robots take corks too
	local gun
	for i, x in Layout.Toys do
		if x.kind == "gun" and Targets.team(110 + i) ~= Slots.list[foe].team and x.room == "Kitchen" or (x.kind == "gun" and Targets.team(110 + i) ~= Slots.list[foe].team and not gun) then
			gun = x
		end
	end
	Planes.list[foe].stats = h.require("Shared/Config/Flight").Planes.sprout
	local input = { steer = h.env.Vector2.new(0.75, 0), boost = false, roll = 0, brake = false }
	ctx.Bots.input = function()
		return input
	end
	Match.endsAt = now() + C.Phases.playing - 3
	ctx.Toys.step = toys
	events = {}
	local above = gun.position + V.new(0, 28, 0)
	local side = V.new(0, 0, if gun.position.Z > 0 then -1 else 1)
	stand(foe, above + side * 50, above + side * 50 + V.new(50, 0, 0))
	run(5, 1 / 30)
	assert(#of("Shot", function(d)
		return d.weapon == "cork"
	end) == 0, "quiet at first")
	h.now += 8
	Match.endsAt = now() + 150
	local shots, hits = 0, 0
	for _ = 1, 12 do
		stand(foe, above + side * 55, above + side * 55 + V.new(50, 0, 0)).state.speed = 40
		events = {}
		run(5, 1 / 30)
		shots += #of("Shot", function(d)
			return d.weapon == "cork" and d.slot == 0 and d.from
		end)
		hits += #of("Hit", function(d)
			return d.weapon == "cork"
		end)
	end
	assert(shots >= 15, "the guns do shoot: " .. shots)
	assert(hits / shots < 0.2, `a circling Sprout is hit by {hits} of {shots}`)
	print(`corks at a circling Sprout: {hits} of {shots}`)
	-- standing still is another matter
	local p
	for _ = 1, 40 do
		local health = if p then p.health else nil
		p = stand(foe, gun.position + V.new(0, 20, 0) + side * 30, gun.position)
		p.health = health or p.health
		Weapons.cork(gun.n, p.state.position - V.new(0, 0, 8), V.new(0, 0, 1))
		run(0.1, 1 / 30)
	end
	assert(p.alive and math.abs(p.health - p.stats.health * M.Guards.least) < 5.01 and p.health >= p.stats.health * M.Guards.least - 1e-6, "never the last one: " .. p.health)
	ctx.Toys.step = function() end
	Weapons.clear()
	if not Slots.of(ann) then -- all this jumping about in time: she counted as gone
		h.fire(ann, "Play")
		run(0.1)
		me = Slots.of(ann)
		foeBase = 103 - Slots.list[me].team
	end
	Planes.list[me].stats = h.require("Shared/Config/Flight").Planes.sprout
	local q = stand(me, V.new(-200, 80, 0), V.new(-200, 80, 50))
	assert(Slots.newcomer(me))
	local theirs
	for i in Layout.Toys do
		theirs = if Targets.team(110 + i) == 3 - Slots.list[me].team then 110 + i else theirs
	end
	Weapons.cork(theirs, q.state.position - V.new(0, 0, 8), V.new(0, 0, 1))
	for i = 1, 6 do
		Weapons.step(1 / 60, now() + i / 60)
	end
	assert(math.abs(q.stats.health - q.health - M.Cork.damage * M.Guards.newcomer) < 1e-6, "half for beginners")
	away()
end
do -- gold pickups, and no tacks
	local gold = 0
	for _, spot in ctx.Pickups.list do
		gold += if spot.info.bonus then 1 else 0
		assert(not table.find(spot.kinds, "tack") and #spot.kinds > 0, spot.info.id)
	end
	assert(gold == 5, "five shortcuts")
end
do -- the wire: a dozen planes at the same thing send no more than a hit message each per shot
	away()
	local writes = 0
	local base = Rules.byNumber[foeBase]
	folder.AttributeChanged:Connect(function()
		writes += 1
	end)
	local from = open(base.position + V.new(0, base.half.Y + 1.8, 0), 70, foeBase)
	events = {}
	for _ = 1, 40 do
		stand(me, from, base.position)
		for _ = 1, 3 do -- three at once
			Targets.hurt(foeBase, me, 2, "pellet", base.position)
		end
		run(1 / 20, 1 / 60)
	end
	local told = #of("TargetHit")
	assert(told >= 15 and told <= 22, "at most ten a second: " .. told)
	local sum = 0
	for _, e in of("TargetHit") do
		sum += e.data.damage
	end
	assert(math.abs(sum - 240) <= 6, "and nothing is lost: " .. sum)
	assert(writes <= 1, "attributes only when a quarter goes: " .. writes)
end
do -- and twelve planes shooting at things are no more to send than the same twelve shooting at planes
	ctx.Toys.step, ctx.Batteries.step = function() end, function() end
	local home = { Rules.byNumber[101], Rules.byNumber[102] }
	local function volley(things)
		local at = {}
		for n = 1, 12 do -- each beside the fort it shoots at, or face to face with number n + 1
			local fort = home[3 - Planes.list[n].team]
			local from = open(fort.position + V.new(0, fort.half.Y + 1.8, 0), 70, fort.n)
			at[n] = { from, if things then fort.position else from + V.new(0, 0, 0) }
		end
		if not things then
			for n = 1, 11, 2 do
				at[n + 1][1] = at[n][1]:Lerp(home[3 - Planes.list[n].team].position, 0.4)
				at[n][2], at[n + 1][2] = at[n + 1][1], at[n][1]
			end
		end
		events = {}
		for _ = 1, 20 do
			for n = 1, 12 do
				Planes.list[n].alive = true
				stand(n, at[n][1], at[n][2])
				Planes.list[n].health = 1e6
			end
			for n = 1, 12 do
				local from = Planes.list[n].state.position
				Weapons.fire(n, from + Flight.look(Planes.list[n].state) * Combat.MuzzleGap, Flight.look(Planes.list[n].state), now())
			end
			run(0.15)
		end
		run(1)
		return #events, #of("Shot"), #of("Hit") + #of("TargetHit")
	end
	local toThings, shots, hitThings = volley(true)
	local toPlanes, shots2, hitPlanes = volley(false)
	print(string.format("  12 planes firing: at bases %d messages, %d shots, %d hits; at planes %d, %d, %d", toThings, shots, hitThings, toPlanes, shots2, hitPlanes))
	assert(shots > 150 and shots2 > 150 and hitPlanes > shots2 / 2, "everybody shot")
	-- robots are not told what they hit: count it as if all twelve were people
	assert((toThings - hitThings + shots) / shots <= toPlanes / shots2, "things cost more than planes")
	assert(hitThings >= 18, "her shots at the base land")
end
do -- furniture of the house is not in the way while it is in pieces
	h.dirtyWorld()
	local Collide = h.require("Shared/Collide")
	local count = 0
	away()
	for _, model in h.workspace.House:GetDescendants() do
		local id = model:GetAttribute("Smash")
		if id then
			local n = 0
			for _, t in Rules.list do
				n = if t.id == id then t.n else n
			end
			local solid = {}
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.CanQuery then
					table.insert(solid, part)
				end
			end
			assert(n > 0, id)
			if not Targets.up(n) or #solid == 0 then
				continue
			end
			count += 1
			local part = solid[1]
			local at = part.CFrame.Position
			Targets.hurt(n, me, 1e4, "pellet", at)
			for _, p in solid do
				assert(not p.CanQuery, id .. " is out of the way")
			end
			run(1)
			for _, p in Planes.list do
				p.alive, p.respawnAt = false, math.huge
			end
			Targets.byNumber[n].backAt = 0
			stand(me, at + V.new(0, 5, 0), at + V.new(0, 5, 50))
			Targets.step(0, now())
			assert(not Targets.up(n) and not part.CanQuery, "not with a plane in it")
			away()
			Targets.step(0, now())
			assert(Targets.up(n) and part.CanQuery, id .. " stands there again")
		end
	end
	h.dirtyWorld()
	print("  " .. count .. " pieces of furniture step aside")
	assert(count >= 6)
	Targets.hurt(Rules.byNumber[141].n, me, 1e4, "pellet", V.zero)
	Targets.reset()
	assert(Targets.up(141))
end
g.healthy()
print("targets ok")
