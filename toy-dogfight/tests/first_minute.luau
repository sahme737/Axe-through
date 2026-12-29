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

-- and on the screen: the buttons come one by one, each with its words; whoever has played before has them all
local Env = require("../tools/ui/env")
local function client(touch, change)
	local h = Env.new({ touch = touch, size = if touch then { 844, 390 } else { 1280, 720 }, profile = Env.profile(change) })
	h.bootClient()
	h.track(h.state)
	h.C = function(name)
		return h.require("Client/Controllers/" .. name)
	end
	local op = { Id = "toystorm", Level = 1, Step = 1, Steps = 3, State = "fly", Text = "Break the lights!", Have = 0, Need = 3, EndsAt = h.epoch + 300, ShareKind = "" }
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("Phase", "Playing")
	h.workspace.House:SetAttribute("Map", h.require("Shared/Config/Ops").Operations.toystorm.map)
	h.state:SetAttribute("Map", h.require("Shared/Config/Ops").Operations.toystorm.map)
	for key, value in op do
		h.state.Op:SetAttribute(key, value)
	end
	h.state.Op:SetAttribute("First", next(change.stats) == nil and not change.friends)
	h.push()
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.receive("Game", "Arrived", { mode = "Battle" }) -- in the air, without the films
	h.step(1 / 60, 30)
	for _ = 1, 2000 do
		if h.C("Hud").isVisible() and not h.C("Briefing").busy() then
			break
		end
		h.step(1 / 60)
	end
	h.step(1 / 60, 30)
	function h.seen(screen, name)
		local at = h.find(screen, name)
		while at and at ~= h.gui do
			if (at:IsA("GuiObject") and not at.Visible) or (at.ClassName == "ScreenGui" and not at.Enabled) then
				return false
			end
			at = at.Parent
		end
		return at ~= nil
	end
	function h.says(text)
		for _, d in h.find("Tutorial", "Card"):GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text == text then
				return h.find("Tutorial", "Card").Visible
			end
		end
		return false
	end
	function h.have(list, where)
		for name, screen in if touch then { fire = "Touch", special = "Touch", boost = "Touch", lock = "Touch", Lever = "Touch" } else { Special = "Hud", Speed = "Hud", Boost = "Hud" } do
			assert(h.seen(screen, name) == (table.find(list, name) ~= nil), `{where}: {name}`)
		end
		assert(#h.errors == 0, h.errors[1])
	end
	return h
end
local NEW = { tutorialDone = false, stats = {}, ops = {}, settings = {}, level = 1, seen = { opening = true, trail = true, toystorm = true, epilogue = true } }
for _, touch in { true, false } do
	local names = if touch then { "fire", "boost", "special", "lock", "Lever" } else { "", "Boost", "Special", "Speed" }
	local h = client(touch, table.clone(NEW))
	h.have({ names[1] }, "only stick and FIRE")
	if touch then -- a thumb where a button will be presses nothing yet
		h.measure()
		local spec, scale = h.require("Shared/Config/Ui").TouchButtons.lock, 390 / 520
		local last
		local real = h.C("Input").lock
		h.C("Input").lock = function()
			last = true
		end
		h.touch(1, "Begin", 844 - spec.x * scale, 390 - spec.y * scale)
		h.step(1 / 60, 20)
		h.touch(1, "End", 844 - spec.x * scale, 390 - spec.y * scale)
		assert(not last, "LOCK is not there")
		h.C("Input").lock = real
	end
	h.receive("Game", "Op", { state = "beat", id = "steer", text = "Drag to steer" })
	h.step(1 / 60, 400)
	h.state.Op:SetAttribute("Step", 2)
	h.step(1 / 60, 60)
	h.have({ names[1] }, "the new sentence first")
	h.step(1 / 60, 70)
	h.have({ names[1], names[2] }, "BOOST with step 2")
	assert(h.says(if touch then "Hold BOOST!" else "Hold SHIFT to boost!"))
	h.receive("Game", "Op", { state = "beat", id = "missile", text = "Tap MISSILE!" })
	h.step(1 / 60, 30)
	h.have({ names[1], names[2] }, "one lesson at a time")
	h.step(1 / 60, 260)
	h.have({ names[1], names[2], names[3] }, "MISSILE at its beat")
	assert(h.says(if touch then "Tap MISSILE!" else "Press F: missile!"))
	h.step(1 / 60, 300)
	assert(not h.find("Tutorial", "Card").Visible)
	h.push({ tutorialDone = true })
	h.step(1 / 60, 5)
	h.have({ names[1], names[2], names[3] }, "LOCK and speed only with the second mission")
	h.push({ stats = { op = 1 } })
	h.step(1 / 60, 5)
	h.have(names, "the second mission")
	-- played before the buttons came one by one; or no save today
	for _, change in { { stats = { match = 3 } }, { tutorialDone = true }, { status = "temporary" } } do
		local view = table.clone(NEW)
		for key, value in change do
			view[key] = value
		end
		h = client(touch, view)
		h.have(names, "whoever has played before")
	end
end
print("first minute ok")
