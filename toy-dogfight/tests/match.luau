--!nocheck
-- Whole matches in virtual time on the real server: twelve bots, then with people coming and going.
local Game = require("./lib/game")
local MATCHES = 4
local g = Game.new({ seed = 2 })
local h, ctx = g.h, g.ctx
local V2 = h.env.Vector2
local Layout = h.require("Shared/Layout")
local C = h.require("Shared/Config/Match")
local Flight = h.require("Shared/Flight")
local Collide = h.require("Shared/Collide")
local Planes, Slots, Match = ctx.Planes, ctx.Slots, ctx.Match
local box = Layout.Bounds

local people, tally, results = {}, {}, {}
local function bump(key)
	tally[key] = (tally[key] or 0) + 1
end
local trail, worstStuck, longest = {}, 0, 0
local pillows = 0
local ends = {}

local function instances()
	return #h.game:GetService("ReplicatedStorage").MatchState:GetDescendants() + #h.workspace:GetDescendants()
end
local function held() -- everything that could pile up
	return #ctx.Weapons.live + #ctx.Weapons.mines + #ctx.Batteries.drops
end

local tick = 0
local lastJob, won = { kind = "" }, 0
local function run(seconds, dt)
	for _ = 1, math.ceil(seconds / dt) do
		h.step(dt)
		g.drain(function(kind, data, m)
			bump(kind)
			if kind == "Results" then
				table.insert(results, { data = data, to = m.to })
			elseif kind == "BaseDown" then
				ends.team = data.team
			elseif kind == "Job" and data.state == "end" then
				lastJob = data
				won += if data.winner ~= 0 then 1 else 0
			elseif kind == "Down" then
				bump("down by " .. data.weapon)
			elseif kind == "Shot" then
				bump("shot " .. data.weapon)
			end
			for _, me in people do
				me.hear(kind, data, m)
			end
		end)
		for _, me in people do
			me.step(dt)
		end
		tick += 1
		if tick % 15 == 0 then
			for _, p in Planes.list do
				local at = p.state.position
				if p.alive then
					assert(at.X > box.min.X and at.X < box.max.X and at.Y > 0 and at.Y < box.max.Y and at.Z > box.min.Z and at.Z < box.max.Z, `{p.n} left the house: {at}`)
				end
				-- stuck = a whole 7 seconds inside a 28-stud box
				local t = trail[p.n]
				if not p.alive or not t or t.life ~= p.life then
					trail[p.n] = { life = p.life, lo = at, hi = at, since = h.now }
				else
					local lo, hi = t.lo:Min(at), t.hi:Max(at)
					if (hi - lo).Magnitude > 28 then
						t.lo, t.hi, t.since = at, at, h.now
					else
						t.lo, t.hi = lo, hi
						longest = math.max(longest, h.now - t.since)
						assert(h.now - t.since < 7, `{p.n} is stuck at {at}, job {ctx.Bots.brains[p.n].job}`)
					end
				end
			end
		end
		if ctx.Bases.pillows ~= 0 then
			pillows += dt
		end
	end
end

-- bots only -------------------------------------------------------------------------------------------------------------------
run(C.Phases.warmup + 0.1, 1 / 30)
local baseInstances
local homes = {}
local function oneMatch(dt)
	assert(Match.phase == "Playing", "playing, not " .. Match.phase)
	homes[Match.id % 2] = g.state:GetAttribute("RedHome")
	tally = {}
	ends = {}
	local id, clock = Match.id, 0
	local shared = { 1, 1 }
	won = 0
	while Match.phase ~= "Results" do
		clock = Match.clock()
		run(dt, dt)
		for team = 1, 2 do
			local now = ctx.Bases.share(team)
			assert(now <= shared[team] or (now <= shared[team] + 0.08 + 1e-6 and lastJob.kind == "jar" and lastJob.winner == team), "only the pilot from the jar mends a base")
			shared[team] = now
		end
	end
	assert(Match.id == id and clock >= 180, `over after {clock} s`)
	local red, blue = ctx.Bases.share(1), ctx.Bases.share(2)
	local ko = math.min(red, blue) <= 0
	assert(ko == (ends.team ~= nil) and (not ko or ctx.Bases.share(ends.team) == 0), "BaseDown when a base falls, and only then")
	assert(ko or clock > 269.8, "else the clock decides")
	local kills, deaths, toys, smashed, base = 0, 0, 0, 0, 0
	for _, s in Slots.list do
		kills += s.attrs.Kills
		deaths += s.attrs.Deaths
		toys += s.attrs.Toys
		smashed += s.attrs.Smashed
		base += s.attrs.BaseDamage
	end
	assert(red < 0.95 and blue < 0.95 and base > 20, `both bases are fought over {red}:{blue}`)
	assert(toys >= 2 and smashed >= 10, `{toys} toys, {smashed} smashed`)
	assert(kills >= 25 and deaths >= kills, `{kills} downs, {deaths} deaths`)
	assert((tally.Pickup or 0) > 20 and (tally.DropTaken or 0) > 30 , "pickups and batteries are used")
	assert((tally.Job or 0) >= 6 and won >= 1, `jobs: {tally.Job} messages, {won} won`)
	assert(held() < 25, "field cleared")
	print(`  match {id}: {math.round(red * 100)}:{math.round(blue * 100)} after {math.round(clock)} s, {toys} toys, {smashed} smashed, {kills} shot down of {deaths}, {tally.Shot} shots, {tally.Pickup} pickups, {tally.Bounce or 0} bumps`)
	local waited = 0
	while Match.phase ~= "Playing" do
		run(dt, dt)
		waited += dt
		assert(waited < C.Phases.results + C.Phases.warmup + 4, "stuck in " .. Match.phase)
	end
	assert(Match.id == id + 1, "the next match starts by itself")
	g.healthy()
	return red, blue
end
local redWins = 0
for i = 1, MATCHES do
	local a, b = oneMatch(1 / 30)
	redWins += if a > b then 1 else 0
	if i == 1 then
		baseInstances = instances()
	end
end
assert(homes[0] ~= homes[1], "homes change")
local kinds = { {}, {} }
for _, s in Slots.list do
	kinds[s.team][s.attrs.PlaneId] = true
end
for id in kinds[1] do
	assert(kinds[2][id], "both sides fly the same kinds of plane")
end
assert(instances() == baseInstances, `instances grew from {baseInstances} to {instances()}`)
assert(Planes.escaped == 0, "nobody left the house")
print(`{MATCHES} bot matches, Red won {redWins}: longest anyone hung around one spot {math.round(longest * 10) / 10} s, {ctx.Bots.freed} freed, pillows {math.round(pillows)} s`)

-- what a step costs, at 60 a second, in a full fight ------------------------------------------------------------------------------
local spent, worst, steps = 0, 0, 0
run(30, 1 / 60)
for _ = 1, 40 do
	local t = os.clock()
	h.step(1 / 60, 15)
	local cost = (os.clock() - t) / 15
	spent += cost
	worst = math.max(worst, cost)
	steps += 1
	g.drain()
end
print(`server step in the harness: {math.round(spent / steps * 1e5) / 100} ms average, {math.round(worst * 1e5) / 100} ms worst quarter second`)
assert(spent / steps < 0.004, "over 4 ms a step")
trail = {} -- nobody watched the clock run above

-- people: join late, leave at every bad moment, play to the end -------------------------------------------------------------------
local function fly(me)
	local want, at = nil, 0
	me.steer = function(s)
		if h.now > at then
			at = h.now + 0.8
			want = V2.new(me.random:NextNumber(-1, 1), me.random:NextNumber(-0.6, 0.6))
			if me.random:NextNumber() < 0.6 then
				me.send("Fire", s.position, Flight.look(s), me.renderTime())
			end
		end
		return Flight.assist(s, { steer = want, boost = false, roll = 0, brake = false }, Planes.list[me.slot() or 1].stats, Collide.cast)
	end
	return me
end
for i = 1, 5 do
	people[i] = fly(Game.pilot(g, "P" .. i, 200 + i, 0.03 * i))
	people[i].send("Play")
end
run(1, 1 / 30)
local function sides()
	local red, blue = 0, 0
	for _, s in Slots.list do
		if s.player then
			if s.team == 1 then
				red += 1
			else
				blue += 1
			end
		end
	end
	return red, blue
end
local red, blue = sides()
assert(red + blue == 5 and math.abs(red - blue) == 1, `late joiners are spread: {red} v {blue}`)
for _, me in people do
	assert(me.state and Planes.list[me.slot()].alive, "in the air straight away")
end
-- mid-respawn, then mid-results
Planes.unprotect(people[5].slot())
Planes.hurt(people[5].slot(), 0, 1e6, "crash", h.env.Vector3.zero)
local seat = people[5].slot()
assert(not Planes.list[seat].alive)
h.removePlayer(people[5].player)
people[5] = nil
run(4, 1 / 30)
assert(Planes.list[seat].alive and Slots.isBot(seat), "the seat flies on")
while Match.phase ~= "Results" do
	run(1, 1 / 30)
end
local mine = 0
for _, r in results do
	if r.to ~= "all" and r.data.rewards then
		mine += 1
		assert(#r.data.rows == 12 and r.data.mvp > 0 and #r.data.rewards.rows >= 1, "a full results page")
	end
end
assert(mine == 4, "one results page each: " .. mine)
-- a person comes before any bot, once they have earned it
assert(#people == 4, "four left")
for _, one in Slots.list do
	Slots.add(one, "Score", (if one.player then 0 else 2000) - one.attrs.Score)
end
local ace = Slots.list[people[1].slot()]
Slots.add(ace, "Score", C.MvpLeast - 1)
assert(Slots.isBot(Match.star()), "best pilot for next to nothing")
Slots.add(ace, "Score", 1)
assert(Match.star() == ace.n, "a person comes before any bot")
h.removePlayer(people[4].player)
people[4] = nil
do -- somebody arrives while the results are up
	local late = fly(Game.pilot(g, "Late", 300, 0.05))
	table.insert(people, late)
	late.send("Play")
	run(10, 1 / 30)
	assert(late.slot() and late.state, "flies during results, and is not dropped")
	h.removePlayer(late.player)
	people[4] = nil
end
-- a squad stays together
local reply = h.invoke(people[1].player, "Action", "SquadCreate")
assert(reply and reply.ok, "squad made: " .. tostring(reply and reply.error))
for i = 2, 3 do
	run(1, 1 / 30)
	local joined = h.invoke(people[i].player, "Action", "SquadJoin", { code = reply.code })
	assert(joined and joined.ok, "squad joined: " .. tostring(joined and joined.error))
end
local id = Match.id
while Match.id == id do
	run(1, 1 / 30)
end
run(1, 1 / 30)
local team = Slots.list[people[1].slot()].team
for _, me in people do
	assert(Slots.list[me.slot()].team == team and Slots.list[me.slot()].attrs.Squad ~= 0, "the squad flies together")
end
-- everybody goes home, and it still runs
people[2].send("Leave")
run(1, 1 / 30)
assert(not people[2].slot(), "back to the menu")
for _, me in people do
	h.removePlayer(me.player)
end
people = {}
while Match.phase ~= "Playing" do
	run(1, 1 / 30)
end
run(5, 1 / 30)
assert(Slots.humans() == 0, "only bots left")
assert(instances() == baseInstances, "nothing left behind")
g.healthy()
print("match ok")
