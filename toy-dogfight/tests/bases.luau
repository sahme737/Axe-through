--!nocheck
-- The two bars: how strong, everything that moves them, pillows, tuning, knock-out, time up, launches, robots' manners.
local Game = require("./lib/game")
local g = Game.new({ seed = 6 })
local h, ctx = g.h, g.ctx
local V = h.env.Vector3
local M = h.require("Shared/Config/Missions")
local C = h.require("Shared/Config/Match")
local Rules = h.require("Shared/TargetRules")
local RoomRules = h.require("Shared/RoomRules")
local Planes, Slots, Match, Targets, Bases, Bots = ctx.Planes, ctx.Slots, ctx.Match, ctx.Targets, ctx.Bases, ctx.Bots

local events = {}
local function run(seconds)
	for _ = 1, math.ceil(seconds * 30 - 1e-6) do
		h.step(1 / 30)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data, to = m.to })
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
local function near(a, b, what)
	assert(math.abs(a - b) < 1e-6, `{what}: {a}, wanted {b}`)
end
local function now()
	return h.epoch + h.now
end
local none = { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = false }
local fly = Bots.input
local still = false
Bots.input = function(...)
	return if still then none else fly(...)
end
local steps = {}
local function freeze(on)
	still = on
	for _, name in { "Planes", "Toys", "Batteries", "Pickups" } do
		steps[name] = steps[name] or ctx[name].step
		ctx[name].step = if on then function() end else steps[name]
	end
end

local ann = h.addPlayer("Ann", 901)
h.fire(ann, "Play")
run(0.5)
local me = Slots.of(ann)
local mine, theirs = Slots.list[me].team, 3 - Slots.list[me].team
local target = 100 + theirs

-- warmup: nothing counts
assert(not Targets.hurt(target, me, 500, "pellet", V.zero) and Bases.share(theirs) == 1, "not in warmup")
freeze(true)
Match.endsAt = 0
run(1 / 30)
assert(Match.phase == "Playing")
do -- as strong as the people in it
	local seats = 0
	for _, s in Slots.list do
		seats += M.Base.seat[if s.player then "person" else s.tier.id]
	end
	near(Bases.full, seats, "health of the seats")
	assert(g.state:GetAttribute("RedBase") == 1 and g.state:GetAttribute("BlueBase") == 1 and g.state:GetAttribute("RedScore") == 100, "both whole")
end
local function cost(fn)
	local before = Bases.share(theirs)
	fn()
	return before - Bases.share(theirs)
end
near(cost(function()
	Targets.hurt(target, me, 7, "pellet", V.zero)
end) * Bases.full, 7, "a pellet")
near(cost(function()
	Targets.hurt(target, me, 45, "rocket", V.zero)
end) * Bases.full, 45 * M.Base.special, "a missile")
Slots.set(Slots.list[me], "Power", 5)
near(cost(function()
	Targets.hurt(target, me, 7, "pellet", V.zero)
end) * Bases.full, 7 * M.Power.things[5], "POWER 5")
Slots.set(Slots.list[me], "Power", 1)
near(cost(function()
	local foe = if me % 2 == 1 then 2 else 1
	Planes.unprotect(foe)
	Planes.hurt(foe, me, 1e4, "pellet", V.zero)
end), M.Base.downShare - M.Base.downPerPerson, "a plane")
near(cost(function()
	for i in Rules.list do
		local t = Rules.list[i]
		if t.kind == "gun" and Targets.team(t.n) == theirs then
			Targets.hurt(t.n, me, 1e4, "pellet", t.position)
			break
		end
	end
end), M.Base.toyShare, "a guard toy")
near(cost(function()
	Targets.hurt(target, if me % 2 == 1 then 2 else 1, 100, "pellet", V.zero)
	Targets.hurt(100 + mine, me, 100, "pellet", V.zero)
end), 0, "nobody hurts their own")
near(Bases.share(mine), 1, "ours is untouched")
do -- pillows
	Bases.chip(theirs, Bases.share(theirs) - 0.79, 0, "test")
	run(0.1)
	assert(Bases.pillows == theirs, "a fifth behind")
	run(0.3)
	assert(g.state:GetAttribute("Pillows") == theirs)
	near(cost(function()
		Targets.hurt(target, me, 10, "pellet", V.zero)
	end) * Bases.full, 5, "soft")
	near(cost(function()
		Bases.chip(theirs, 0.01, me, "toy")
	end), 0.01, "everything else counts in full")
	Bases.chip(mine, 0.08, 0, "test")
	run(0.1)
	assert(Bases.pillows == theirs, "still 14 behind")
	Bases.chip(mine, 0.06, 0, "test")
	run(0.1)
	assert(Bases.pillows == 0, "close enough")
	Bases.mend(mine, 0.05)
	near(Bases.share(mine), 0.91, "mended")
end
do -- the last minute
	Match.endsAt = 0
	run(1 / 30)
	assert(Match.phase == "Finale")
	near(cost(function()
		Targets.hurt(target, me, 10, "pellet", V.zero)
	end) * Bases.full, 10 * M.Base.finaleScale, "double")
	near(cost(function()
		Bases.chip(theirs, 0.01, me, "toy")
	end), 0.01, "toys stay as they are")
end
do -- never more than four writes a second, a thousandth at a time
	local writes = 0
	local bar = if theirs == 1 then "RedBase" else "BlueBase"
	local link = g.state:GetAttributeChangedSignal(bar):Connect(function()
		writes += 1
	end)
	for _ = 1, 60 do
		Targets.hurt(target, me, 3, "pellet", V.zero)
		run(1 / 30)
	end
	link:Disconnect()
	assert(writes <= 9, "writes in two seconds: " .. writes)
	local shown = g.state:GetAttribute(bar)
	near(shown * 1000, math.round(shown * 1000), "steps")
end
do -- knock-out
	events = {}
	local before = Slots.list[me].attrs.Score
	Bases.chip(theirs, Bases.share(theirs) - 0.0005, 0, "test")
	Targets.hurt(target, me, 7, "pellet", V.zero)
	assert(Match.phase == "Finale", "the step is finished first")
	run(1 / 30)
	assert(Match.phase == "Results" and Bases.share(theirs) == 0 and g.state:GetAttribute(if theirs == 1 then "RedBase" else "BlueBase") == 0)
	local down, r = of("BaseDown"), of("Results")[1]
	assert(#down == 1 and down[1].team == theirs and down[1].by == me and down[1].how == "pellet")
	assert(r.ko and r.winner == mine and (if theirs == 1 then r.red else r.blue) == 0 and (if theirs == 1 then r.blue else r.red) == 91)
	assert(Slots.list[me].attrs.Score >= before + M.Score.ko)
	for _, row in r.rows do
		assert(row.toys and row.smashed and row.base and row.power and row.jobs and not row.captures, "the rows say it")
	end
	near(Match.endsAt - now(), C.Phases.results + M.Match.koBeat - C.Phases.endBeat, "time for the joke")
	assert(Match.celebrating(mine) and not Match.celebrating(theirs))
	assert(not Targets.hurt(target, me, 7, "pellet", V.zero) and not Targets.hurt(100 + mine, if me % 2 == 1 then 2 else 1, 7, "pellet", V.zero), "nothing counts any more")
	assert(not Planes.hurt(me, 0, 50, "crash", V.zero), "nobody is hurt")
end
do -- the next match, sides swapped, and time running out
	local home = Match.home(mine)
	Match.endsAt = 0
	run(1 / 30)
	assert(Match.phase == "Warmup" and Bases.share(1) == 1 and Bases.share(2) == 1 and Match.home(mine) ~= home)
	assert(Rules.byNumber[100 + mine].room == Match.home(mine) and Rules.byNumber[target].room == home, "the forts swapped too")
	for _, e in Targets.list do
		assert(e.alive and e.team == Rules.team(e.target, Match.home(1)), e.target.id)
	end
	Match.endsAt = 0
	run(1 / 30)
	local function finish()
		Match.phase = "Finale"
		Match.endsAt = 0
		events = {}
		run(1 / 30)
		local r = of("Results")[1]
		Match.endsAt = 0
		run(1 / 30)
		Match.endsAt = 0
		run(1 / 30)
		return r
	end
	Bases.chip(1, 0.2, 0, "test")
	Bases.chip(2, 0.1, 0, "test")
	local r = finish()
	assert(not r.ko and r.winner == 2 and r.red == 80 and r.blue == 90, "the healthier one")
	Bases.chip(1, 0.2004, 0, "test")
	Bases.chip(2, 0.2, 0, "test")
	Slots.set(Slots.list[1], "Kills", 1)
	assert(finish().winner == 1, "equal to a tenth of a percent: shoot-downs")
	Slots.set(Slots.list[2], "Toys", 1)
	assert(finish().winner == 2, "then toys")
	assert(finish().winner == 0, "then a draw")
end
do -- the server tunes itself
	local was = Bases.scale
	Bases.scale = 1
	Bases.reset()
	Bases.tune(true, 180)
	near(Bases.scale, 1.2, "too soon")
	Bases.tune(true, 200)
	near(Bases.scale, 1.2, "just right")
	Bases.tune(false, 270)
	near(Bases.scale, 1.02, "too strong")
	for _ = 1, 20 do
		Bases.tune(false, 270)
	end
	near(Bases.scale, 0.5, "floor")
	Bases.scale = was
end
do -- where planes launch
	Match.endsAt = 0
	Match.phase = "Results"
	run(1 / 30)
	while Match.phase ~= "Playing" do
		Match.endsAt = 0
		run(1 / 30)
	end
	local side = RoomRules.side(Match.home(mine))
	for _ = 1, 20 do
		local p = Planes.list[me]
		p.alive, p.fell = false, V.zero
		Planes.spawn(me)
		assert(RoomRules.roomAt(p.shelf) == "Hallway" and p.shelf.X * side >= 0, "our half of the Hallway")
	end
	Targets.hurt(100 + mine, if me % 2 == 1 then 2 else 1, 5, "pellet", V.zero)
	Planes.list[me].fell = V.zero
	Planes.spawn(me)
	assert(RoomRules.roomAt(Planes.list[me].shelf) == Match.home(mine), "home while it is shot at")
	h.now += M.Base.underFire
	Planes.list[me].fell = V.zero
	Planes.spawn(me)
	assert(RoomRules.roomAt(Planes.list[me].shelf) == "Hallway")
	Planes.reset()
	for _, p in Planes.list do
		assert(RoomRules.roomAt(p.shelf) == Match.home(p.team), "everybody starts at home")
	end
end
do -- robots: toys and bases first; a newcomer is left alone for 45 s, then has one after them
	while Match.phase ~= "Warmup" do
		Match.endsAt = 0
		run(1 / 30)
	end
	freeze(false)
	Match.endsAt = 0
	h.removePlayer(ann)
	local bea = Game.pilot(g, "Bea", 902, 0.02)
	bea.send("Play")
	bea.steer = function(s)
		return { steer = h.env.Vector2.new(0.5, math.clamp((70 - s.position.Y) / 30, -0.5, 0.5)), boost = false, roll = 0, brake = false }
	end
	local shots, aimed, hurt, most, clock = 0, 0, 0, 0, 0
	while clock < 100 do
		h.step(1 / 30)
		g.drain(function(kind, data, m)
			bea.hear(kind, data, m)
			if kind == "Hit" and data.slot == bea.slot() and data.by ~= 0 and clock > 0 and clock < 45 and data.weapon ~= "ram" then
				hurt += 1
			elseif kind == "Hit" and data.by ~= 0 and clock > 1 and clock < M.Bots.peace and data.weapon == "pellet" then
				shots += 1
				aimed += if Bots.brains[data.by].target == data.slot then 1 else 0
			elseif kind == "Shot" and data.target == bea.slot() then
				error("a missile after a newcomer")
			end
		end)
		bea.step(1 / 30)
		clock = Match.clock()
		if bea.slot() then
			local after = 0
			for _, b in Bots.brains do
				after += if b.target == bea.slot() and b.job == "fight" and Planes.list[b.n].alive then 1 else 0
			end
			most = math.max(most, after)
			assert(clock < 1 or clock >= 45 or after == 0, "left alone")
		end
	end
	assert(hurt <= 3, "stray shots at most: " .. hurt)
	assert(aimed == 0 and shots <= 8, `the first twenty seconds are for toys: {aimed} aimed, {shots} flew into a shot at something else`)
	assert(most <= M.Newcomer.chasers, "one at a time: " .. most)
end
-- joining in the middle ----------------------------------------------------------------------------------------------------------
for i, late in { 20, 60 } do -- into a match only robots are in: a new one, for them; the next ones only make the bases stronger
	local g2 = Game.new({ seed = 40 + i })
	local h2, x = g2.h, g2.ctx
	local function on(seconds)
		for _ = 1, math.ceil(seconds * 30 - 1e-6) do
			h2.step(1 / 30)
			g2.drain()
		end
	end
	local function fly(k)
		local p = h2.addPlayer("P" .. k, 950 + k)
		h2.fire(p, "Play")
		on(0.2)
		return x.Slots.of(p), p
	end
	local step = x.Planes.step
	x.Planes.step = function(dt, t) -- they say nothing here, and keep their seats all the same
		for _, p in x.Planes.list do
			p.heardAt, p.activeAt = t, t
		end
		step(dt, t)
	end
	while x.Match.phase ~= "Playing" do
		on(1 / 30)
	end
	on(late)
	x.Bases.chip(1, 0.3, 0, "test")
	local id, robots = x.Match.id, x.Bases.full
	local n, first = fly(1)
	assert(n and x.Match.phase == "Warmup" and x.Match.id == id + 1 and x.Bases.share(1) == 1, "a fresh match")
	assert(x.Match.endsAt - h2.epoch - h2.now <= C.Phases.firstMatchWarmup, "soon")
	on(C.Phases.firstMatchWarmup + 0.1)
	assert(x.Match.phase == "Playing" and x.Match.clock() < 1)
	local alone = x.Bases.full
	assert(alone > robots, "as strong as the crew")
	on(late)
	x.Bases.chip(2, 0.25, 0, "test")
	local shares, clock = { x.Bases.share(1), x.Bases.share(2) }, x.Match.clock()
	local _, second = fly(2)
	assert(x.Match.phase == "Playing" and x.Match.clock() > clock, "nobody else starts it again")
	assert(x.Bases.full > alone and math.abs(x.Bases.share(1) - shares[1]) < 0.03 and math.abs(x.Bases.share(2) - shares[2]) < 0.03, "stronger, the bars stay")
	local two = x.Bases.full
	local late2 = x.Planes.list[x.Slots.of(second)]
	assert(math.abs(late2.tookOff - h2.epoch - h2.now) < 0.4, "their quiet time begins with their own first flight")
	for _ = 1, 20 do -- so nobody aims at them for a while, however late it is
		on(1)
		local seat = x.Slots.of(second)
		if seat then
			for _, b in x.Bots.brains do
				assert(not (b.target == seat and b.job == "fight" and x.Slots.isBot(b.n) and x.Planes.list[b.n].alive), "left alone")
			end
		end
	end
	h2.removePlayer(second)
	on(0.2)
	assert(x.Bases.full == two, "never weaker")
	h2.removePlayer(first)
	on(0.2)
	assert(x.Match.phase == "Playing", "the robots play on")
	first.Parent = h2.game:GetService("Players")
	h2.fire(first, "Play")
	on(0.2)
	assert(x.Slots.of(first) and x.Match.phase == "Playing", "back after losing the line: their match goes on")
	g2.healthy()
end
do -- in numbers: more people, less each
	local before = math.huge
	for people = 1, 12 do
		local seats = table.create(12, "rookie")
		for i = 1, people do
			seats[i] = "person"
		end
		local each = (Rules.baseHealth(seats) - (12 - people) * M.Base.seat.rookie) / people
		assert(each < before, "each person counts a little less")
		before = each
	end
end
g.healthy()
print("bases ok")
