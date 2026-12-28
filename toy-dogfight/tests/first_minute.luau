--!nocheck
-- A clumsy first pilot on the real server: how soon does something break, does the base get hit, does POWER come?
-- Sees 0.3 s late, moves the thumb 6 times a second, shakes. Knows the way (nav points), which a person has to find: proportions, not proof.
local Game = require("./lib/game")
local names = { "Ann", "Bob", "Cat" }
local firsts, bases, powers = {}, {}, {}
for seed, name in names do
	local g = Game.new({ seed = seed })
	local h, ctx = g.h, g.ctx
	local V2, V3 = h.env.Vector2.new, h.env.Vector3.new
	local Flight, Ballistics, Collide = h.require("Shared/Flight"), h.require("Shared/Ballistics"), h.require("Shared/Collide")
	local Rules, Layout = h.require("Shared/TargetRules"), h.require("Shared/Layout")
	local F, C = h.require("Shared/Config/Flight"), h.require("Shared/Config/Combat")
	local help = { degrees = C.AimHelp.degrees.touch, strength = C.AimHelp.strength.touch }
	local NAV = Layout.Nav
	local function route(from, to) -- first nav point on the way to the one nearest `to`
		local function nearest(p)
			local best, bestD = 1, math.huge
			for i, node in NAV do
				local d = (node.position - p).Magnitude
				if d < bestD and not Collide.blocked(p, node.position) then
					best, bestD = i, d
				end
			end
			return best
		end
		local goal, start = nearest(to), nearest(from)
		local cost, done, first = { [goal] = 0 }, {}, { [goal] = goal }
		while true do
			local at, low = nil, math.huge
			for i, c in cost do
				if not done[i] and c < low then
					at, low = i, c
				end
			end
			if not at then
				return nil
			end
			done[at] = true
			if at == start then
				return first[at]
			end
			for _, link in NAV[at].links do
				local c = low + (NAV[link].position - NAV[at].position).Magnitude * (if NAV[link].tight then 3 else 1)
				if c < (cost[link] or math.huge) then
					cost[link], first[link] = c, at
				end
			end
		end
	end

	local me = Game.pilot(g, name, 1000 + seed, 0.05)
	me.send("Play")
	local rng = me.random
	local seen, stick, nextMove, fireAt, outUntil, way, wayAt = {}, V2(0, 0), 0, 0, 0, nil, 0
	local started, first, base, power = nil, nil, nil, nil
	local want = nil
	local function choose(s, team)
		if want and ctx.Targets.up(want) and h.now < wayAt + 12 then
			return
		end
		wayAt = h.now
		local best, bestD = nil, math.huge
		for _, e in ctx.Targets.list do
			if e.alive and e.team ~= team and e.target.group ~= "base" then
				local d = e.target.position - s.position
				local score = d.Magnitude + 2.5 * Ballistics.angle(Flight.look(s), d) + (if Rules.sees(e.target, s.position, me.serverTime()) then 0 else 150)
				if score < bestD then
					best, bestD = e.target.n, score
				end
			end
		end
		want = if first and not base then 103 - team elseif first and rng:NextNumber() < 0.4 then 103 - team else best
	end
	me.steer = function(s)
		local stats = F.Planes.sprout
		local team = ctx.Slots.list[me.slot()].team
		choose(s, team)
		local target = Rules.byNumber[want]
		local time = me.serverTime()
		local at = Rules.aim(target, time)
		local goal, open = at, Rules.sees(target, s.position, time)
		local far = (at - s.position).Magnitude
		if far < target.radius + 26 then
			outUntil = h.now + 3.5 -- past it, and far enough away to line up again
		elseif far > 120 then
			outUntil = 0
		end
		if h.now < outUntil then
			goal = s.position + Flight.direction(s.yaw + 0.2, 0.15) * 60
		elseif not open or far > 190 then
			local node = route(s.position, at)
			goal = if node then NAV[node].position else at
		end
		for _, d in ctx.Batteries.drops do -- "Grab batteries!"
			if (d.pos - s.position).Magnitude < 90 and Ballistics.angle(Flight.look(s), d.pos - s.position) < 60 and not Collide.blocked(s.position, d.pos) then
				goal, open = d.pos, false
				break
			end
		end
		local yaw, pitch = Flight.angles(goal - s.position)
		table.insert(seen, V2(math.deg((s.yaw - yaw + math.pi) % (2 * math.pi) - math.pi), math.deg(pitch - s.pitch)))
		local late = #seen - 9
		if h.now >= nextMove and late > 0 then
			nextMove = h.now + 1 / 6
			local e = seen[late]
			local function thumb(v)
				local out = math.clamp(v / 22 * 1.3 + rng:NextNumber(-0.18, 0.18), -1, 1)
				return if math.abs(out) < 0.12 then 0 else out
			end
			stick = V2(thumb(e.X), thumb(e.Y))
		end
		local input = { steer = stick, boost = false, roll = 0, brake = false }
		local off = Ballistics.angle(Flight.look(s), at - s.position)
		if open and h.now >= outUntil and off < F.LineUp.cone and far < 150 then
			input = Flight.guide(s, input, stats, at)
		end
		if open and off < 14 and far < 170 and h.now >= fireAt then
			fireAt = h.now + 1 / C.Weapons.pellet.rate
			local look = Flight.look(s)
			local dir = Ballistics.aim(s.position, look, { { slot = want, position = at, velocity = V3(0, 0, 0) } }, C.Weapons.pellet, help)
			me.send("Fire", s.position + dir * C.MuzzleGap, dir, me.renderTime())
		end
		return Flight.assist(s, input, stats, Collide.cast)
	end
	while not started or (h.now - started < 90 and not (first and base and power)) do
		h.step(1 / 30)
		g.drain(function(kind, data, m)
			me.hear(kind, data, m)
			if kind == "TargetDown" and data.by == me.slot() and started then
				first = first or h.now - started
			elseif kind == "TargetHit" and data.n < 110 then
				base = base or h.now - started
			elseif kind == "PowerUp" and data.slot == me.slot() then
				power = power or h.now - started
			end
		end)
		me.step(1 / 30)
		if ctx.Match.phase == "Playing" and not started then
			started, want = h.now, nil
		end
	end
	g.healthy()
	firsts[seed], bases[seed], powers[seed] = first or 999, base or 999, power or 999
	print(string.format("  %s: first smash %.0f s, base hit %.0f s, POWER 2 %.0f s", name, firsts[seed], bases[seed], powers[seed]))
end
table.sort(firsts)
table.sort(bases)
table.sort(powers)
assert(firsts[2] <= 10, "the first thing breaks within ten seconds")
assert(bases[2] <= 60, "and the base is hit within a minute")
assert(powers[2] <= 90, "and POWER 2 within a minute and a half")
print("first minute ok")
