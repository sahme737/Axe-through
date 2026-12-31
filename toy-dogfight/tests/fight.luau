--!nocheck
-- lune run tests/fight.luau [part]: getting away and hanging on, one person's real client against the real server and house, 70 ms
-- each way, real clock. The person is the chaser in the duels, the hunted one in "threat". Parts: duel, bullets, lock, missile, threat
local process = require("@lune/process")
local H = require("../tools/harness")
local roblox = require("@lune/roblox")

roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)

local GAP = 60 -- studs between them when a duel begins
local REACT = 0.4 -- seconds on the tail until the hunted one answers
local ORDER = { "Haptics", "Input", "CameraRig", "Lock", "Pilot", "RemotePlanes", "Things", "Shots", "Threat" }

local function boot(seed)
	local h = H.new({ side = "server", quiet = true, seed = seed })
	h.bootServer()
	h.side = "client"
	local g = { h = h, deaf = false, corrects = 0, log = {} }
	local me = h.addPlayer("Ann", 101)
	h.localPlayer = me
	local uis, V2 = h.services.UserInputService, h.env.Vector2
	uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
	h.services.GuiService.SelectedObject = false
	h.camera.ViewportSize = V2.new(1280, 720)
	local function stub(over)
		return setmetatable(over or {}, { __index = function()
			return function() end
		end })
	end
	local ctx = {
		Quality = stub({ level = function()
			return "Medium"
		end, shake = function()
			return 1
		end }),
		Settings = stub({ get = function(k)
			return ({ WallHelp = true, InvertY = false, Sensitivity = 0.5, AutoFire = false })[k]
		end }),
		Audio = stub(),
		Ambience = stub(),
		Hud = stub(),
		Effects = stub(),
	}
	g.ctx = ctx
	for _, name in ORDER do
		ctx[name] = h.require("Client/Controllers/" .. name)
	end
	for _, step in { "init", "start" } do
		for _, name in ORDER do
			ctx[name][step](ctx)
		end
	end
	ctx.Things.targets = function() -- planes only
		return {}
	end
	local done = #h.sent
	h.onStep = function()
		for i = done + 1, #h.sent do
			local m = h.sent[i]
			if m.to == "server" then
				if not (g.deaf and m.name == "State") then
					h.env.task.delay(0.07, function()
						h.fire(me, m.name, table.unpack(m.args, 1, m.args.n))
					end)
				end
			elseif m.to == "all" or m.to == me then
				if m.name == "Game" then
					table.insert(g.log, { m.args[1], m.args[2] })
				elseif m.name == "Correct" and not g.deaf then
					g.corrects += 1
				end
				h.env.task.delay(0.07, function()
					h.receive(m.name, table.unpack(m.args, 1, m.args.n))
				end)
			end
		end
		done = #h.sent
	end
	h.require("Shared/Net").event("Ready"):FireServer()
	h.require("Client/UiKit").start(ctx)
	h.step(1 / 60, 60)
	h.require("Shared/Net").event("Play"):FireServer()
	uis.InputBegan:Fire({ UserInputType = h.env.Enum.UserInputType.Touch, KeyCode = h.env.Enum.KeyCode.Unknown }, false)
	local function server(name)
		return h.require("Server/Services/" .. name)
	end
	g.Planes, g.Slots, g.Weapons, g.Bots = server("Planes"), server("Slots"), server("Weapons"), server("Bots")
	g.Collide, g.Flight, g.Ballistics, g.Layout = h.require("Shared/Collide"), h.require("Shared/Flight"), h.require("Shared/Ballistics"), h.require("Shared/Layout")
	g.F, g.C = h.require("Shared/Config/Flight"), h.require("Shared/Config/Combat")
	local Match = server("Match")
	while Match.phase ~= "Playing" do
		h.step(1 / 60, 10)
	end
	Match.endsAt = h.epoch + h.now + 1e5
	h.step(1 / 60, 30)
	g.corrects = 0
	g.me = ctx.Pilot.slot
	g.foe = if g.me % 2 == 1 then 2 else 1
	g.none = { steer = V2.zero, boost = false, roll = 0, brake = false, throttle = 0 }
	g.input = g.none
	g.Bots.input = function(n)
		return if n == g.foe then g.input else g.none
	end
	for _, n in { "Pickups", "Toys", "Batteries", "Jobs", "Bots" } do
		local m = server(n)
		if m.step then
			m.step = function() end
		end
	end
	g.Slots.set(g.Slots.list[g.foe], "PlaneId", "sprout")

	-- Both planes flying level at 40, nose to tail or however `from` and `to` say, everybody else in the box
	function g.place(mine, mineYaw, theirs, theirYaw)
		g.deaf = true
		g.Weapons.clear()
		for _, p in g.Planes.list do
			if p.n ~= g.me then
				p.alive, p.respawnAt = false, math.huge
			end
		end
		g.input = g.none
		ctx.Input.setTouch(V2.zero, false, false, false, 0)
		ctx.Input.setThrottle(0)
		g.Planes.spawn(g.me)
		g.Planes.spawn(g.foe)
		h.step(1 / 60, 12)
		for n, at in { [g.me] = { mine, mineYaw }, [g.foe] = { theirs, theirYaw } } do
			local p = g.Planes.list[n]
			local s = p.state
			s.position, s.yaw, s.pitch, s.speed, s.boost = at[1], at[2], 0, 40, 1
			p.prev, p.base, p.heard = s.position, s.position, false
			g.Planes.unprotect(n)
		end
		h.receive("Correct", h.env.CFrame.new(mine) * h.env.CFrame.fromEulerAnglesYXZ(0, mineYaw, 0), 40)
		g.deaf = false
		ctx.Lock.release()
		h.step(1 / 60, 18) -- until the screen shows it
		table.clear(g.log)
	end
	-- A spot with this much air ahead
	local rng = h.env.Random.new(seed * 31)
	g.rng = rng
	function g.spot(room)
		local V = h.env.Vector3.new
		while true do
			local home = g.Layout.Rooms[if rng:NextNumber() < 0.5 then 1 else 3]
			local at = V(rng:NextNumber(home.min.X + 25, home.max.X - 25), rng:NextNumber(40, 80), rng:NextNumber(home.min.Z + 25, home.max.Z - 25))
			local yaw = rng:NextNumber(-math.pi, math.pi)
			local look = g.Flight.direction(yaw, 0)
			if not g.Collide.cast(at - look * 5, look * room, 12) and not g.Collide.cast(at + look * 60, look:Cross(V(0, 60, 0)), 6) and not g.Collide.cast(at + look * 60, look:Cross(V(0, -60, 0)), 6) then
				return at, yaw, look
			end
		end
	end
	return g
end

local function r(x)
	return if x then math.floor(x * 10 + 0.5) / 10 else "-"
end

-- The chaser holds LOCK, fires and sends missiles, and steers like a slow thumb. style.brake: the hunted one answers with the
-- air brake and a hard turn; style.match: the chaser pulls the lever back when told SLOW DOWN
local function duel(g, tries, seconds, style)
	local h, ctx = g.h, g.ctx
	local V2, Input, Lock, P = h.env.Vector2, ctx.Input, ctx.Lock, ctx.Pilot
	local won, time, brakes, pellets, before, took, dist = 0, 0, 0, 0, g.corrects, {}, 0
	for try = 1, tries do
		local at, yaw, look = g.spot(170)
		g.place(at, yaw, at + look * (style.gap or GAP), yaw + g.rng:NextNumber(-0.25, 0.25))
		local foe = g.Planes.list[g.foe]
		local seen, thumb, nextMove = {}, V2.zero, 0
		local turnAt, want, air, sat, side = 0, 0, -9, 0, 1
		local fell, first = nil, nil
		for f = 1, seconds * 60 do
			local t = f / 60
			local s = P.state
			local cf = ctx.RemotePlanes.pose(g.foe)
			if not s or not cf then
				break
			end
			-- the hunted one
			local d = foe.state.position - s.position
			local tail = g.Ballistics.angle(g.Flight.look(s), d) < 25 and g.Ballistics.angle(g.Flight.look(foe.state), d) < 90 and d.Magnitude < 110
			sat = if tail then sat + 1 / 60 else 0
			if t > turnAt then
				turnAt, want = t + g.rng:NextNumber(0.8, 2), g.rng:NextNumber(-0.7, 0.7)
			end
			local up = math.clamp((62 - foe.state.position.Y) / 40, -0.5, 0.5)
			local i = { steer = V2.new(want, up), boost = false, roll = 0, brake = false, throttle = 0 }
			if style.brake then
				if sat > REACT and d.Magnitude < style.brake and t - air > g.F.AirBrake.cooldown then
					air, side = t, if g.rng:NextNumber() < 0.5 then -1 else 1
					brakes += 1
				end
				if t - air < g.F.AirBrake.time then
					i.brake, i.steer = true, V2.new(side, up)
				elseif t - air < 2.4 then
					i.boost, i.steer = true, V2.new(0, up)
				end
			end
			g.input = g.Flight.assist(foe.state, i, foe.stats, g.Collide.cast)
			-- the chaser: sees 0.3 s late, moves the thumb six times a second
			local y, p = g.Flight.angles(cf.Position - s.position)
			table.insert(seen, V2.new(math.deg((s.yaw - y + math.pi) % (2 * math.pi) - math.pi), math.deg(p - s.pitch)))
			local e = seen[#seen - 18]
			if e and t >= nextMove then
				nextMove = t + 1 / 6
				local function axis(v)
					local o = math.clamp(v / 22 * 1.3 + g.rng:NextNumber(-0.18, 0.18), -1, 1)
					return if math.abs(o) < 0.12 then 0 else o
				end
				thumb = V2.new(axis(e.X), axis(e.Y))
			end
			local held = Lock.slot == g.foe
			if style.nolock then
				Lock.release()
				held = false
			elseif not held and f % 30 == 0 and Lock.ready() ~= 0 then
				Input.lock()
			end
			Input.setThrottle(if style.match and (ctx.Threat.slowDown or Input.throttle() < 0 and d.Magnitude < 45) then -1 else 0)
			local fire = t > (style.wait or 0) and (held or style.nolock and g.Ballistics.angle(g.Flight.look(s), cf.Position - s.position) < 14)
			first = first or fire and t
			Input.setTouch(thumb * (if held then 0.4 else 1), fire, false, not style.gun and fire and held and f % 20 == 0, 0)
			h.step(1 / 60)
			if t < (style.wait or 0) then
				foe.health = 100
			end
			if first and t - first < 0.01 then
				dist += d.Magnitude / tries
			end
			if not foe.alive then
				fell = t
				break
			end
		end
		won += if fell then 1 else 0
		table.insert(took, (fell or 99) - (first or 0))
		time += fell or seconds
		for _, l in g.log do
			pellets += if l[1] == "Shot" and l[2].slot == g.me then 1 else 0
		end
	end
	local rate = won / time * 60
	table.sort(took)
	local middle = took[#took // 2 + 1]
	print(`{style.name}: {r(middle)} s from the first shot at {r(dist)} studs, {won} of {tries} down in {seconds} s, {r(rate)} a minute | brakes {brakes}, shots {pellets}, corrections {g.corrects - before}`)
	return middle, rate, g.corrects - before
end

local part = process.args[1]
local seed = tonumber(process.args[2] or "3")

if not part or part == "duel" then
	local g = boot(seed)
	local n, sec, gap = 14, 10, tonumber(process.args[3] or "60")
	local _, plain = duel(g, n, sec, { name = "constant speed, no answer", gap = gap, gun = true })
	local _, braked = duel(g, n, sec, { name = "constant speed, air brake", brake = gap + 5, gap = gap, gun = true })
	local _, matched = duel(g, n, sec, { name = "slowing chaser, air brake", brake = gap + 5, match = true, gap = gap, gun = true })
	assert(braked <= plain / 2, "the air brake halves it")
	assert(matched >= plain * 0.45 and matched > braked * 1.3, "slowing down with them gets it back")
	assert(g.corrects == 0 and #g.h.errors == 0, `{g.corrects} {g.h.errors[1]}`)
end

if not part or part == "bullets" then
	-- LOCK and bullets only, after 1.8 s of chasing: far off there is time to answer
	local g = boot(seed)
	local times = {}
	for _, gap in { 35, 60, 80 } do
		times[gap] = duel(g, 14, 10, { name = `bullets from {gap}`, gap = gap, gun = true, wait = 1.8 })
	end
	assert(times[60] >= 1.7 and times[60] <= 3.4 and times[80] >= 1.7 and times[80] <= 3.6, "about 2.2 to 3 s")
	assert(times[35] < times[60], "quicker close in")
end

if not part or part == "lock" then
	local g = boot(seed)
	local h, Lock = g.h, g.ctx.Lock
	local real, step, hidden = g.Collide.blocked, Lock.step, false
	Lock.step = function(...) -- a wall only the lock sees
		g.Collide.blocked = if hidden then function()
			return true
		end else real
		step(...)
		g.Collide.blocked = real
	end
	for _, case in { { 0.4, true }, { 0.8, false } } do
		local at, yaw, look = g.spot(170)
		g.place(at, yaw, at + look * 60, yaw)
		g.ctx.Input.lock()
		h.step(1 / 60, 6)
		assert(Lock.slot == g.foe, "locked")
		hidden = true
		h.step(1 / 60, math.floor(case[1] * 60))
		hidden = false
		h.step(1 / 60, 12)
		assert((Lock.slot == g.foe) == case[2], `{case[1]} s behind a wall: {Lock.slot}`)
	end
	-- turned right round: the longer time
	local at, yaw, look = g.spot(170)
	g.place(at, yaw, at + look * 60, yaw)
	g.ctx.Input.lock()
	h.step(1 / 60, 6)
	local slip = Lock.slip
	Lock.slip = function(from, dt, pos, nose, target)
		return slip(from, dt, pos, -nose, target)
	end
	h.step(1 / 60, 60)
	assert(Lock.slot == g.foe, "1 s looking away keeps it")
	h.step(1 / 60, 45)
	assert(Lock.slot == 0, "1.75 s does not")
	Lock.slip = slip
	assert(#h.errors == 0, h.errors[1])
	print("lock ok")
end

if not part or part == "missile" then
	local g = boot(seed)
	local h, hits, homed, tries = g.h, 0, 0, 10
	for i = 1, tries do
		local at, yaw, look = g.spot(170)
		local side = look:Cross(h.env.Vector3.new(0, 1, 0)) * (if i % 2 == 0 then 1 else -1)
		local a = math.rad(40)
		local there = at + (look * math.cos(a) + side * math.sin(a)) * 70
		if g.Collide.blocked(at, there) or g.Collide.cast(there, look * 90, 6) then
			tries -= 1
			continue
		end
		g.place(at, yaw, there, yaw)
		g.Planes.list[g.foe].health = 100
		g.Weapons.give(g.me, "rocket")
		h.step(1 / 60, 12)
		if g.ctx.Lock.ready() ~= g.foe then -- something came between
			tries -= 1
			continue
		end
		g.ctx.Input.setTouch(h.env.Vector2.zero, false, false, true, 0) -- one tap, hands off
		h.step(1 / 60, 2)
		g.ctx.Input.setTouch(h.env.Vector2.zero, false, false, false, 0)
		assert(g.ctx.Lock.slot == g.foe, `locked: {g.ctx.Lock.slot}`)
		h.step(1 / 60, 300)
		for _, l in g.log do
			if l[1] == "Shot" and l[2].weapon == "rocket" and l[2].target == g.foe then
				homed += 1
			elseif l[1] == "Hit" and l[2].slot == g.foe and l[2].weapon == "rocket" then
				hits += 1
			end
		end
	end
	print(`MISSILE tapped 40 degrees off: {tries} tries, {homed} homing, {hits} hits`)
	assert(tries >= 4 and homed >= tries * 0.9 and hits >= tries * 0.75 and #h.errors == 0, h.errors[1])
end

if not part or part == "threat" then
	local g = boot(seed)
	local h, Threat, Input, P = g.h, g.ctx.Threat, g.ctx.Input, g.ctx.Pilot
	local V2 = h.env.Vector2
	local over, lost = 0, 0
	Threat.on("overshot", function(n)
		assert(n == g.foe)
		over += 1
	end)
	Threat.on("lost", function()
		lost += 1
	end)
	local function chase(turn) -- one frame: a robot on your tail that never slows down
		local s = P.state
		local foe = g.Planes.list[g.foe]
		g.input = g.Flight.guide(foe.state, g.none, foe.stats, s.position, 1)
		Input.setTouch(turn or V2.zero, false, false, false, 0)
		h.step(1 / 60)
	end
	local gone = 0
	for i = 1, 8 do
		local at, yaw, look = g.spot(170)
		g.place(at + look * 45, yaw, at, yaw)
		assert(not Threat.behind, "not at once")
		for _ = 1, 45 do
			chase()
		end
		assert(Threat.behind == g.foe and Threat.fighting and Threat.brakeNow, `behind: {Threat.behind}`)
		P.state.boost = 0.2
		local before, slowest = over, 99
		assert(Input.airBrake() and not Input.airBrake(), "once")
		h.step(1 / 60)
		assert(Input.read().brake and Input.braking(), "brakes out")
		for f = 1, 150 do
			chase(if f < 80 then V2.new(1, 0) else nil)
			slowest = math.min(slowest, P.state.speed)
			if over > before and gone < over then
				gone = over
				assert(P.state.boost > 0.95, "the tank is full")
			end
		end
		assert(over - before <= 1, "told once")
		assert(slowest >= g.F.Handling.minSpeed and slowest < 18, `slowest {slowest}`)
		assert(not Input.read().brake, "in again")
		h.step(1 / 60, 60)
	end
	print(`overshot {over} of 8, corrections {g.corrects}`)
	assert(over >= 7, "they fly past")
	assert(g.corrects == 0, "the server believes the brake")

	-- they lose you: turned away, and only then
	local at, yaw, look = g.spot(170)
	g.place(at + look * 45, yaw, at, yaw)
	for _ = 1, 45 do
		chase()
	end
	assert(Threat.behind == g.foe and Threat.losing == 0)
	lost = 0
	local slip = g.ctx.Lock.slip
	g.ctx.Lock.slip = function(from, dt)
		return math.min(1, from + dt / g.C.LockOn.wallTime)
	end
	for _ = 1, 24 do
		chase()
	end
	assert(Threat.losing > 0.3 and Threat.losing < 0.9 and lost == 0, `losing {Threat.losing}`)
	for _ = 1, 30 do
		chase()
	end
	assert(lost >= 1, "lost")
	g.ctx.Lock.slip = slip

	-- a missile on your tail
	at, yaw, look = g.spot(170)
	g.place(at + look * 100, yaw, at, yaw)
	h.side = "server"
	g.Weapons.give(g.foe, "rocket")
	for _ = 1, 60 do
		h.step(1 / 60)
	end
	local s = g.Planes.list[g.foe].state
	g.Weapons.special(g.foe, s.position + g.Flight.look(s) * g.C.MuzzleGap, g.Flight.look(s), nil, g.me)
	h.side = "client"
	local seen, near = false, false
	for _ = 1, 150 do
		h.step(1 / 60)
		if Threat.missile then
			seen = true
			-- early enough for the trip to the server, but not so early that a quick thumb wastes it
			assert(Threat.rollNow or Threat.missile > g.F.Roll.shake * 0.92)
			assert(not Threat.rollNow or Threat.missile <= g.F.Roll.shake + 40, `ROLL! at {Threat.missile}`)
			if Threat.rollNow and not near then
				near = true
				P.state.boost = 0.1
				Input.roll(1)
			end
		end
	end
	assert(seen and near, "missile seen coming")
	assert(P.state and P.state.boost > 0.5, "slipped: the tank is full")
	assert(not Threat.missile and not Threat.rollNow, "gone")
	assert(#h.errors == 0, h.errors[1])
	print("threat ok")
end

if not part or part == "keys" then
	local g = boot(seed)
	local h, Input = g.h, g.ctx.Input
	local E, uis = h.env.Enum, h.services.UserInputService
	local function tap(key, kind, frames)
		local input = { UserInputType = E.UserInputType[kind or "Keyboard"], KeyCode = E.KeyCode[key], Position = h.env.Vector3.zero }
		uis.InputBegan:Fire(input, false)
		h.step(1 / 60, frames or 4)
		uis.InputEnded:Fire(input, false)
		h.step(1 / 60, 3)
	end
	local at, yaw, look = g.spot(170)
	g.place(at, yaw, at + look * 60, yaw)
	tap("S")
	local low = Input.throttle()
	assert(low < 0 and not Input.braking(), "one tap is the lever")
	h.step(1 / 60, 30)
	tap("S")
	assert(Input.throttle() < low and not Input.braking(), "two slow taps are two taps")
	low = Input.throttle()
	h.step(1 / 60, 30)
	tap("S")
	tap("S")
	assert(Input.braking() and Input.read().brake and math.abs(Input.throttle() - low) < 1e-6, "twice is the brake, the lever is where it was")
	tap("LeftShift", nil, 2)
	h.step(1 / 60, 80)
	assert(not Input.braking() and Input.brakeCooldown() > 0 and not Input.airBrake(), "cooling down")
	h.step(1 / 60, 110)
	tap("ButtonB", "Gamepad1")
	assert(Input.braking(), "B")
	assert(#h.errors == 0, h.errors[1])
	print("keys ok")
end
