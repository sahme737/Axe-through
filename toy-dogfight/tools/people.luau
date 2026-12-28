--!nocheck
-- Whole matches with clumsy people in them, to see how long a base lasts with 1, 4, 8 or 12. Slow, so not part of check.sh.
--   lune run tools/people.luau <people> [seed] [late joiners] [seconds x 30 they see behind] [person=2400] [crowd=0.8]
local process = require("@lune/process")
local Game = require("../tests/lib/game")
local N, seed, late, skill = tonumber(process.args[1]), tonumber(process.args[2]), tonumber(process.args[3]) or 0, tonumber(process.args[4]) or 6
local g = Game.new({ seed = seed, quiet = true })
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


for i = 5, #process.args do
	local key, value = process.args[i]:match("^(%w+)=([%d%.]+)$")
	local base = h.require("Shared/Config/Missions").Base
	if key == "crowd" then
		base.crowd = tonumber(value)
	else
		base.seat[key] = tonumber(value)
	end
end
local people = {}
local function join(k)
	local me = Game.pilot(g, "P" .. k, 1000 + seed * 20 + k, 0.05)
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
				local score = d.Magnitude + 2.5 * Ballistics.angle(Flight.look(s), d) + (if d.Magnitude < 130 and Rules.sees(e.target, s.position, me.serverTime()) then 0 else 150)
				if score < bestD then
					best, bestD = e.target.n, score
				end
			end
		end
		first = true
		want = if rng:NextNumber() < 0.5 then 103 - team else best
		if ctx.Jobs.on and rng:NextNumber() < 0.6 then -- does the job: shoot at the nearest of its things
			for _, e in ctx.Targets.list do
				if e.alive and e.team ~= team and e.target.group == "job" and (e.target.n + me.slot()) % 3 < 2 then
					want = e.target.n
				end
			end
		end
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
		local foe, fd = nil, 110
		for _, q in ctx.Planes.list do
			if q.alive and q.team ~= team and q.protectedUntil <= 0 then local dd = (q.state.position - s.position).Magnitude; if dd < fd and Ballistics.angle(Flight.look(s), q.state.position - s.position) < 50 and not Collide.blocked(s.position, q.state.position) then foe, fd = q, dd end end
		end
		if foe and h.now % 10 < 5 then at = Ballistics.lead(s.position, foe.state.position, Flight.velocity(foe.state), 320); goal, open, far = at, true, fd else foe = nil end
		for _, d in ctx.Batteries.drops do -- "Grab batteries!"
			if (d.pos - s.position).Magnitude < 90 and Ballistics.angle(Flight.look(s), d.pos - s.position) < 60 and not Collide.blocked(s.position, d.pos) then
				goal, open = d.pos, false
				break
			end
		end
		local g = ctx.Jobs.grabs[if ctx.Jobs.kind == "plan" then team else 1]
		if g and ctx.Jobs.kind ~= "train" and (g.carrier == me.slot() or (g.carrier == 0 and g.at and me.slot() % 3 == 0)) then
			local to = if g.carrier == 0 then g.at else Rules.spot(team).plan
			goal, open = to, false
			if (to - s.position).Magnitude > 150 or Collide.blocked(s.position, to) then
				local node = route(s.position, to)
				goal = if node then NAV[node].position else to
			end
		end
		local yaw, pitch = Flight.angles(goal - s.position)
		table.insert(seen, V2(math.deg((s.yaw - yaw + math.pi) % (2 * math.pi) - math.pi), math.deg(pitch - s.pitch)))
		local late = #seen - skill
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

	me.team = function() return ctx.Slots.list[me.slot()].team end
	table.insert(people, me)
end
for k = 1, N do join(k) h.step(1/30) end
while ctx.Match.phase ~= "Playing" do h.step(1/30); g.drain(function(a,b,c) for _, p in people do p.hear(a,b,c) end end); for _, p in people do p.step(1/30) end end
local t0, full0 = h.now, ctx.Bases.full
local toMiss = 0
local shot = {}
local half
while ctx.Match.live() do
	if late > 0 and #people < N + late and h.now - t0 > 20 + (#people - N) * 5 then join(#people + 1) end
	h.step(1/30)
	g.drain(function(a,b,c) for _, p in people do p.hear(a,b,c) end end)
	for _, p in people do p.step(1/30) if p.slot() and ctx.Slots.list[p.slot()].attrs.SpecialAmmo > 0 and p.state and h.now % 2 < 0.03 then
		local s = p.state; local team = p.team(); local b = Rules.byNumber[103 - team]
		if (b.position - s.position).Magnitude < 170 and Ballistics.angle(Flight.look(s), b.position - s.position) < 40 then p.send("Special", s.position, Flight.look(s), p.renderTime(), 103 - team) end
	end end
	if not half and h.now - t0 > 135 then half = { ctx.Bases.share(1), ctx.Bases.share(2) } end
end
local dmg, pw, kd = {}, {}, {}
for _, p in people do if p.slot() then local a = ctx.Slots.list[p.slot()].attrs; table.insert(dmg, a.BaseDamage); table.insert(pw, a.Power); table.insert(kd, a.Kills .. "/" .. a.Deaths) end end
print(`people {N}+{late} late, delay {skill}, seed {seed}: {math.round(h.now - t0)} s, bases {math.round(ctx.Bases.share(1)*100)} / {math.round(ctx.Bases.share(2)*100)}, at half {half and math.round(half[1]*100) or "-"} / {half and math.round(half[2]*100) or "-"}, full {math.round(full0)}, base damage % {table.concat(dmg, " ")}, power {table.concat(pw, "")}, kills/deaths {table.concat(kd, " ")}, faults {ctx.Match.faults} errors {#h.errors} {h.errors[1] or ""} {(h.warnings or {})[1] or ""}`)
