--!nocheck
-- The six team jobs on the real server: each won by either side, run out of time, carriers shot down and leaving, a base falling
-- meanwhile, late joiners, who gets which, what they pay.
local Game = require("./lib/game")
local g = Game.new({ seed = 8 })
local h, ctx = g.h, g.ctx
local V, CF = h.env.Vector3, h.env.CFrame
local M = h.require("Shared/Config/Missions")
local R = M.JobRules
local Rules, Layout, Flight, Collide = h.require("Shared/TargetRules"), h.require("Shared/Layout"), h.require("Shared/Flight"), h.require("Shared/Collide")
local TrainPath = h.require("Shared/TrainPath")
local Planes, Slots, Match, Targets, Bases, Jobs, Weapons = ctx.Planes, ctx.Slots, ctx.Match, ctx.Targets, ctx.Bases, ctx.Jobs, ctx.Weapons
local folder = g.state.Job

local events = {}
local function run(seconds, each)
	for _ = 1, math.ceil(seconds * 30 - 1e-6) do
		if each then
			each()
		end
		h.step(1 / 30)
		g.drain(function(kind, data, m)
			if kind ~= "Snapshot" then
				table.insert(events, { kind = kind, data = data, to = m.to })
			end
		end)
	end
end
local function said(state)
	local list = {}
	for _, e in events do
		if e.kind == "Job" and e.data.state == state then
			table.insert(list, e.data)
		end
	end
	return list
end
local function now()
	return h.epoch + h.now
end
local function near(a, b, what)
	assert(math.abs(a - b) < 1e-6, `{what}: {a}, wanted {b}`)
end

-- where things are, on both sides alike ---------------------------------------------------------------------------------------
for _, home in { "Kitchen", "Living" } do
	local other = if home == "Kitchen" then "Living" else "Kitchen"
	local start, stop = Rules.bomber(home, 0).Position, Rules.bomber(home, R.wind + R.bomberTime)
	assert((Rules.bomber(home, R.wind).Position - start).Magnitude < 1e-3, "it winds up first")
	local base = if Layout.Bases[1].room == other then Layout.Bases[1] else Layout.Bases[2]
	assert((stop.Position - base.cf.Position).Magnitude < 75, "and arrives at the other base")
	local before = start
	for t = R.wind, R.wind + R.bomberTime, 0.1 do
		local cf = Rules.bomber(home, t)
		assert((cf.Position - before).Magnitude < 1.2, "no jumps")
		before = cf.Position
	end
	assert(Rules.slice(home, 1, 6.9) == nil and Rules.slice(home, 1, 10.1) == nil and Rules.slice(home, 9, 48) == nil)
	for k = 1, R.slices do
		local last = Rules.slice(home, k, Rules.toast(k))
		for t = 0.05, R.toastFlight, 0.05 do
			local at = Rules.slice(home, k, Rules.toast(k) + t)
			assert(not Collide.cast(last, at - last, 1.5) or t > R.toastFlight - 0.15 or t < 0.2, `slice through a wall near {at}`)
			last = at
		end
		assert((last - base.cf.Position).Magnitude < 25, "lands on the base")
	end
end
assert(Rules.boat(7, 5) == Layout.Jobs.pool + V.new(0, 6, 0) and math.abs((Rules.boat(1, 5) - Rules.boat(1, 6)).Magnitude - R.boatSpeed) < 0.2)

-- the stage: a person each side, everybody else parked out of the way ---------------------------------------------------------
local none = { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = false }
local realInput = ctx.Bots.input
ctx.Bots.input = function()
	return none
end
ctx.Toys.step = function() end
Bases.plane = function() end -- planes that go down are in tests/bases
ctx.Pickups.step = function() end
ctx.Batteries.step = function() end
local ann = h.addPlayer("Ann", 901)
h.fire(ann, "Play")
run(0.5)
local me = Slots.of(ann)
local mine = Slots.list[me].team
local mate, foe = if me <= 2 then me + 2 else me - 2, if mine == 1 then 2 else 1
local theirs = 3 - mine
local realStep = Planes.step
local function away()
	for _, p in Planes.list do
		p.alive, p.respawnAt = false, math.huge
	end
end
Planes.step = function(dt, t) -- hearing nothing from a test's people must not cost them their seat
	for _, p in Planes.list do
		p.heardAt, p.activeAt = t, t
		p.prev = p.state.position
	end
end
local function put(n, at, look)
	local p = Planes.list[n]
	if not p.alive then
		p.life += 1
	end
	p.alive, p.health, p.protectedUntil, p.parked, p.respawnAt = true, p.stats.health, 0, false, nil
	p.state = Flight.new(CF.lookAt(at, look or at + V.new(0, 0, 1)), 0)
	p.prev = at
	Slots.set(Slots.list[n], "Alive", true)
end
local function fell(n, by)
	realStep(0, now()) -- so Planes knows the time
	away()
	put(n, Planes.list[n].state.position)
	assert(Planes.hurt(n, by, 1e6, "pellet", V.zero), "shot down")
	Planes.list[n].respawnAt = math.huge
	run(1 / 30)
end
local function break_(n, by)
	assert(Targets.hurt(n, by, 1e6, "pellet", Rules.at(Rules.byNumber[n], now())), "broken")
end
Match.endsAt = 0
run(1 / 30)
assert(Match.phase == "Playing")
local called = Jobs.step
local auto = false
Jobs.step = function(dt, t) -- no calls of its own while we look at one job
	if auto or Jobs.kind ~= "" then
		called(dt, t)
	end
end
Match.clock = function()
	return 100
end
Match.endsAt = math.huge
local function fresh(kind, owner)
	Jobs.reset()
	Bases.start({ "person", "person", "regular", "regular", "regular", "regular", "regular", "regular", "regular", "regular", "regular", "regular" })
	Bases.chip(1, 0.2, 0, "test")
	Bases.chip(2, 0.2, 0, "test")
	away()
	events = {}
	for n = 1, 12 do
		Slots.set(Slots.list[n], "Batteries", 0)
		Slots.set(Slots.list[n], "Power", 1)
		Slots.set(Slots.list[n], "Jobs", 0)
		Slots.set(Slots.list[n], "Score", 0)
		Slots.set(Slots.list[n], "Kills", 0)
	end
	Jobs.call(kind, owner)
	assert(folder:GetAttribute("Kind") == kind and folder:GetAttribute("State") == "coming", kind .. " is called")
	run(R.warning - 0.1)
	assert(#said("coming") == 1 and folder:GetAttribute("State") == "coming" and #Jobs.grabs == 0, "three seconds ahead")
	run(0.2)
	assert(folder:GetAttribute("State") == "on" and #said("start") == 1, kind .. " starts")
end
local function over(winner, what, redLoss, blueLoss)
	run(0.2)
	local e = said("end")
	assert(#e == 1 and e[1].winner == winner, `{what}: {e[1] and e[1].winner}, wanted {winner}`)
	assert(folder:GetAttribute("Kind") == "" and folder:GetAttribute("State") == "" and folder:GetAttribute("Carrier1") == 0 and folder:GetAttribute("At1") == nil, "cleared")
	for n = 200, 220 do
		assert(not Targets.byNumber[n], "its things are gone")
	end
	near(Bases.share(1), 0.8 - redLoss, what .. ", red base")
	near(Bases.share(2), 0.8 - blueLoss, what .. ", blue base")
	for n, s in Slots.list do
		assert((s.attrs.Batteries > 0) == (s.team == winner), what .. ": batteries for the winners " .. n)
		assert(s.attrs.Kills > 0 or (s.attrs.Score >= M.Score.jobWin) == (s.team == winner), what .. ": and score")
		if s.player and s.team == winner then
			assert(s.attrs.Batteries == R.batteries)
		end
	end
	return e[1]
end
local function loss(team, amount) -- team loses this
	return if team == 1 then amount else 0, if team == 2 then amount else 0
end

-- bomber -------------------------------------------------------------------------------------------------------------------------
for owner = 1, 2 do
	fresh("bomber", owner)
	assert(Targets.team(201) == owner and Rules.team(Rules.byNumber[201], Match.home(1)) == owner, "everybody knows whose")
	assert(not Targets.hurt(201, if owner == mine then me else foe, 50, "pellet", V.zero), "not your own")
	near(Targets.byNumber[201].full, Bases.full * M.Jobs.bomber.health, "health")
	run(R.wind + R.bomberTime - 0.5)
	assert(folder:GetAttribute("Kind") == "bomber")
	run(0.6)
	local a, b = loss(3 - owner, 0.08)
	over(owner, "bomber got through", a, b)

	fresh("bomber", owner)
	run(5)
	local by = if owner == mine then foe else me
	Targets.hurt(201, by, Bases.full * M.Jobs.bomber.health / 2, "pellet", V.zero)
	run(0.5)
	near(folder:GetAttribute("Share"), 0.5, "its health on the marker")
	break_(201, by)
	local e = over(3 - owner, "bomber popped", 0, 0)
	assert(#e.helpers == 1 and e.helpers[1] == by and Slots.list[by].attrs.Jobs == 1 and Slots.list[by].attrs.Score >= 150, "who did it")
end

-- plan ---------------------------------------------------------------------------------------------------------------------------
local function spot(team)
	return Rules.spot(team)
end
for team = 1, 2 do
	local n, other = if team == mine then me else foe, if team == mine then foe else me
	fresh("plan")
	assert(folder:GetAttribute("At1") == spot(2).plan and folder:GetAttribute("At2") == spot(1).plan, "one over each base")
	put(n, spot(team).plan) -- their own: nothing
	run(0.2)
	assert(#said("taken") == 0, "your own plan stays where it is")
	put(n, spot(3 - team).plan)
	run(0.1)
	assert(#said("taken") == 1 and folder:GetAttribute("Carrier" .. team) == n and folder:GetAttribute("At" .. team) == nil, "taken")
	assert(not Jobs.boostAllowed(n) and Jobs.boostAllowed(other), "arms full")
	-- shot down in the hall
	local hall = V.new(0, 60, 20)
	put(n, hall)
	run(0.1)
	fell(n, other)
	assert(#said("dropped") == 1 and folder:GetAttribute("At" .. team) == hall and folder:GetAttribute("Carrier" .. team) == 0, "it hangs there")
	run(R.dropTime - 0.5)
	assert(#said("back") == 0)
	run(0.6)
	assert(#said("back") == 1 and folder:GetAttribute("At" .. team) == spot(3 - team).plan, "then it goes back")
	-- again; now a friend takes over
	put(n, spot(3 - team).plan)
	run(0.1)
	put(n, hall)
	run(0.1)
	fell(n, 0)
	local friend = if n <= 2 then n + 2 else n - 2
	put(friend, hall)
	run(0.1)
	assert(folder:GetAttribute("Carrier" .. team) == friend, "a friend goes on with it")
	fell(friend, 0)
	put(other, hall)
	run(0.1)
	assert(#said("back") == 2 and folder:GetAttribute("At" .. team) == spot(3 - team).plan, "an enemy's touch sends it back")
	away()
	put(n, spot(3 - team).plan)
	run(0.1)
	put(n, spot(team).cf.Position + V.new(0, 13 + R.homeRange - 1, 0))
	run(0.1)
	local a, b = loss(3 - team, 0.08)
	over(team, "plan home", a, b)
end
fresh("plan")
run(M.Jobs.plan.length + 0.1)
over(0, "nobody fetched it", 0, 0)
do -- just in time
	fresh("plan")
	put(foe, spot(mine).plan)
	run(0.1)
	put(foe, spot(theirs).cf.Position + V.new(0, 13 + 45, 0))
	run(0.1)
	fell(foe, me)
	local ok = false
	for _, e in events do
		ok = ok or (e.kind == "Moment" and e.data.kind == "saved" and e.data.slot == me and e.data.other == foe)
	end
	assert(ok, "JUST IN TIME")
end

-- jar ----------------------------------------------------------------------------------------------------------------------------
for team = 1, 2 do
	local n, other = if team == mine then me else foe, if team == mine then foe else me
	fresh("jar")
	put(n, Layout.Jobs.hook)
	run(0.2)
	assert(#said("taken") == 0 and folder:GetAttribute("At1") == nil, "the pilot is still in the jar")
	away()
	near(Targets.byNumber[203].full, Bases.full * 0.03, "health")
	break_(203, other)
	run(0.1)
	assert(folder:GetAttribute("At1") == Layout.Jobs.hook, "he floats")
	put(other, Layout.Jobs.hook)
	run(0.1)
	assert(folder:GetAttribute("Carrier1") == other)
	local far = V.new(-100, 60, 40)
	put(other, far)
	run(0.1)
	fell(other, n)
	put(n, far) -- either side may have him
	run(0.1)
	assert(folder:GetAttribute("Carrier1") == n, "saved from them")
	fell(n, 0)
	run(R.dropTime + 0.1)
	assert(folder:GetAttribute("At1") == Layout.Jobs.hook, "back in the middle")
	put(n, Layout.Jobs.hook)
	run(0.1)
	put(n, spot(team).plan)
	run(0.1)
	local a, b = loss(team, -0.08)
	over(team, "pilot home", a, b)
end
fresh("jar")
run(M.Jobs.jar.length + 0.1)
over(0, "still in the jar", 0, 0)

-- boats ----------------------------------------------------------------------------------------------------------------------------
for team = 1, 2 do
	local n, other = if team == mine then me else foe, if team == mine then foe else me
	local a, b = loss(3 - team, 0.08)
	fresh("boats")
	for i = 1, 3 do
		break_(210 + i, n)
		break_(213 + i, other)
	end
	run(0.1)
	assert(folder:GetAttribute("Red") == 3 and folder:GetAttribute("Blue") == 3 and g.state.Targets:GetAttribute("Boat1") == 0)
	break_(217, n)
	over(team, "four boats", a, b)
	fresh("boats")
	break_(211, n)
	run(M.Jobs.boats.length + 0.1)
	over(team, "most boats", a, b)
end
fresh("boats")
run(M.Jobs.boats.length + 0.1)
over(0, "no boats", 0, 0)
fresh("boats") -- one bang that ends it, in the middle of going through the list
for i = 1, 3 do
	break_(210 + i, me)
end
Weapons.clear()
for i = 4, 7 do
	break_(210 + i, me)
end
over(mine, "all at once", loss(theirs, 0.08))

-- toaster --------------------------------------------------------------------------------------------------------------------------
for owner = 1, 2 do
	local by = if owner == mine then foe else me
	local key = if owner == 1 then "Red" else "Blue"
	fresh("toaster", owner)
	assert(Rules.at(Rules.byNumber[202], now()) == spot(owner).toaster)
	run(R.firstToast + R.toastFlight)
	assert(folder:GetAttribute(key) == 1 and #said("slice") == 1, "one slice")
	near(Bases.share(3 - owner), 0.79, "a hundredth each")
	run(35.2)
	local a, b = loss(3 - owner, 0.08)
	over(owner, "toast attack", a, b)

	fresh("toaster", owner)
	run(R.firstToast + 3 * R.toastEvery + 1) -- the fourth is in the air
	break_(202, by)
	run(1)
	assert(folder:GetAttribute("Kind") == "toaster" and folder:GetAttribute("EndsAt") < now() + 1.5, "wait for it")
	run(1.2)
	a, b = loss(3 - owner, 0.04)
	over(3 - owner, "toaster stopped", a, b)

	fresh("toaster", owner)
	run(R.firstToast + 4 * R.toastEvery + 1)
	break_(202, by)
	run(2.2)
	a, b = loss(3 - owner, 0.05)
	over(owner, "too late", a, b)
end

-- train ----------------------------------------------------------------------------------------------------------------------------
local open = h.require("Shared/Config/Match").Train.openAfter
local function board(n)
	run(open + 0.5)
	put(n, ctx.Train.prize())
	run(0.1)
	assert(folder:GetAttribute("Carrier1") == n and Slots.list[n].attrs.Special == "firework" and #said("taken") == 1, "all aboard")
end
for team = 1, 2 do
	local n, other = if team == mine then me else foe, if team == mine then foe else me
	fresh("train")
	board(n)
	local fort = spot(3 - team).cf.Position
	put(n, fort + V.new(0, 60, 0), fort)
	run(0.1)
	assert(Weapons.special(n, Planes.list[n].state.position, V.new(0, -1, 0), nil, nil) or true)
	run(1.5)
	local a, b = loss(3 - team, 0.08)
	over(team, "kaboom", a, b)
	-- shot down with it, the others take it
	fresh("train")
	board(n)
	local hall = V.new(0, 60, 20)
	put(n, hall)
	run(0.1)
	fell(n, other)
	assert(folder:GetAttribute("At1") == hall and Slots.list[n].attrs.Special ~= "firework")
	put(other, hall)
	run(0.1)
	assert(folder:GetAttribute("Carrier1") == other and Slots.list[other].attrs.Special == "firework", "either side may")
	put(other, V.new(0, 60, 60), V.new(0, 60, -100)) -- wasted in the hall
	run(0.1)
	Weapons.special(other, Planes.list[other].state.position, V.new(0, 0, -1), nil, nil)
	run(2)
	over(0, "wasted", 0, 0)
end
fresh("train")
board(me)
put(me, V.new(0, 60, 60), V.new(0, 60, -100))
fell(me, 0)
run(R.dropTime + 0.1)
over(0, "fizzled out", 0, 0)
fresh("train")
board(me)
put(me, V.new(0, 60, 60), V.new(0, 60, -100))
run(M.Jobs.train.length - open - 0.5)
over(0, "goes off by itself", 0, 0)
assert(Slots.list[me].attrs.Special ~= "firework" and not ctx.Train.startedAt, "nothing left over")
fresh("train")
run(TrainPath.duration + 0.2)
over(0, "nobody caught it", 0, 0)

-- a base falls meanwhile ---------------------------------------------------------------------------------------------------------------
fresh("plan")
put(me, spot(theirs).plan)
run(0.1)
events = {}
Bases.chip(theirs, 1, me, "test")
run(0.1)
assert(Match.phase == "Results" and folder:GetAttribute("Kind") == "" and folder:GetAttribute("Carrier1") == 0 and #said("end") == 0, "the knock-out ends the job without a word")
run(5)
assert(Match.phase == "Results" and Jobs.kind == "")
Match.endsAt = 0
run(0.1)
Match.endsAt = 0
run(0.1)
assert(Match.phase == "Playing")
Match.endsAt = math.huge

-- somebody leaves with it; somebody joins and reads it all from the attributes -------------------------------------------------------------
fresh("plan")
me = Slots.of(ann)
mine = Slots.list[me].team
theirs = 3 - mine
put(me, spot(theirs).plan)
run(0.1)
put(me, V.new(0, 60, 20))
run(0.1)
assert(folder:GetAttribute("Carrier" .. mine) == me)
events = {}
h.removePlayer(ann)
assert(folder:GetAttribute("Carrier" .. mine) == 0 and folder:GetAttribute("At" .. mine) == V.new(0, 60, 20), "left it hanging")
run(0.1)
assert(#said("dropped") == 1 and folder:GetAttribute("Carrier" .. mine) == me and Slots.isBot(me), "and the robot that flies on takes it along")
Rules.job(0, 0)
Rules.follow(g.state)
fresh("bomber", 2)
local at = Rules.at(Rules.byNumber[201], now())
Rules.job(0, 0)
Rules.follow(g.state)
assert((Rules.at(Rules.byNumber[201], now()) - at).Magnitude < 1e-3 and Rules.team(Rules.byNumber[201], Match.home(1)) == 2, "a late joiner sees the same bomber")

-- which one, when, and whose ----------------------------------------------------------------------------------------------------------------
Jobs.reset()
local order = {}
local clock = 0
Match.clock = function()
	return clock
end
auto = true
Bases.start(table.create(12, "regular"))
Bases.chip(1, 0.2, 0, "test")
Bases.chip(2, 0.1, 0, "test")
Bases.mend(2, 0.02)
for match = 1, 9 do
	Jobs.reset()
	for _, t in R.at do
		clock = t - 0.1
		run(0.1)
		assert(Jobs.kind == "", "not before " .. t)
		clock = t + 0.01
		run(0.1)
		assert(Jobs.kind ~= "", "at " .. t)
		if M.Jobs[Jobs.kind].shape == "attack" then
			assert(Jobs.owner == 1, "attacks belong to the lower base")
		else
			assert(Jobs.owner == 0)
		end
		table.insert(order, Jobs.kind)
		run(R.warning + 0.1)
		Jobs.endsAt = 0
		run(0.1)
	end
end
for first = 1, #order - 5, 6 do
	local got = {}
	for i = first, first + 5 do
		assert(not got[order[i]], "twice before all have been: " .. table.concat(order, " "))
		got[order[i]] = true
	end
end
for i = 2, #order do
	assert(order[i] ~= order[i - 1], "the same twice running")
end
do -- whole bases: no pilot to mend them
	Bases.start(table.create(12, "regular"))
	local jars = 0
	for match = 1, 5 do
		Jobs.reset()
		for i, t in { 40 } do
			clock = t + 0.01
			run(0.1)
			jars += if Jobs.kind == "jar" then 1 else 0
		end
	end
	assert(jars == 0, "the jar waits")
end
do -- a newcomer's first match: one job, late, and an easy one
	local real = Slots.first
	Slots.first = function()
		return true
	end
	Jobs.reset()
	for _, t in { R.at[1], R.newcomer.at, R.at[2] } do
		clock = t + 0.01
		run(0.1)
		assert(Jobs.kind == (if t == R.newcomer.at then R.newcomer.kind else ""), "newcomer at " .. t)
		run(R.warning + 0.1)
		Jobs.endsAt = 0
		run(0.1)
	end
	Slots.first = real
end
ctx.Bots.input = realInput
g.healthy()
print("jobs ok")
