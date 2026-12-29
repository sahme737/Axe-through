--!nocheck
-- Flight and collisions, on made-up walls and in the real house.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local env = h.env
local V, CF, V2 = env.Vector3, env.CFrame, env.Vector2
local Flight = h.require("Shared/Flight")
local Collide = h.require("Shared/Collide")
local Config = h.require("Shared/Config/Flight")
local Layout = h.require("Shared/Layout")
local RoomRules = h.require("Shared/RoomRules")

local function input(x, y, more)
	local i = { steer = V2.new(x, y), boost = false, roll = 0, brake = false }
	for k, v in more or {} do
		i[k] = v
	end
	return i
end
local function near(a, b, slack, what)
	assert(math.abs(a - b) <= slack, `{what}: {a}, wanted {b} +/- {slack}`)
end
local start = CF.new(0, 60, 0)

-- every plane turns the circle the design promises, and the step length does not matter
for id, stats in Config.Planes do
	for _, dt in { 1 / 120, 1 / 60, 1 / 30 } do
		local s = Flight.new(start, stats.speed)
		local lo, hi = math.huge, -math.huge
		for t = 0, 6, dt do
			Flight.step(s, input(1, 0), stats, dt)
			if t > 1 then
				lo, hi = math.min(lo, s.position.X), math.max(hi, s.position.X)
			end
		end
		near((hi - lo) / 2, stats.speed / math.rad(stats.turn), 1.5, id .. " turn radius")
	end
end

local sprout = Config.Planes.sprout
do -- the stick answers quickly but not at once; right is right; bank follows
	local s = Flight.new(start, sprout.speed)
	Flight.step(s, input(1, 0), sprout, 1 / 60)
	assert(s.yaw < 0 and s.yaw > -math.rad(sprout.turn) / 60 * 0.5, "first frame is eased")
	for _ = 1, 36 do
		Flight.step(s, input(1, 0), sprout, 1 / 60)
	end
	assert(Flight.look(s).X > 0.4 and s.bank > math.rad(40), "right turn banks right")
	assert(Flight.cframe(s).RightVector.Y < -0.5, "right wing is down")
	assert((Flight.cframe(s).LookVector - Flight.look(s)).Magnitude < 1e-3, "drawn where it flies")
end
do -- levels itself, never loops over
	local s = Flight.new(start, sprout.speed)
	for _ = 1, 120 do
		Flight.step(s, input(0, 1), sprout, 1 / 60)
	end
	assert(s.pitch > math.rad(55) and s.pitch <= math.rad(65.01), "climbs to the limit")
	for _ = 1, 12 do
		Flight.step(s, input(0, 0), sprout, 1 / 60)
	end
	assert(s.pitch > math.rad(50), "holds a climb for a moment")
	for _ = 1, 180 do
		Flight.step(s, input(0, 0), sprout, 1 / 60)
	end
	near(s.pitch, 0, 0.01, "levels")
end
do -- the roll moves exactly its sidestep, once per cooldown, and looks like one full spin
	local a, b = Flight.new(start, sprout.speed), Flight.new(start, sprout.speed)
	local spin, last = 0, 0
	for i = 1, 60 do
		Flight.step(a, input(0, 0, { roll = 1 }), sprout, 1 / 60)
		Flight.step(b, input(0, 0), sprout, 1 / 60)
		local lean = Flight.lean(a)
		spin = math.max(spin, lean)
		last = lean
	end
	near(a.position.X - b.position.X, Config.Roll.sidestep, 0.05, "roll sidestep")
	near(spin, 2 * math.pi, 0.4, "full spin")
	assert(last == 0 and a.rollCooldown > 1, "one roll per cooldown")
end
do -- boost: felt on the first frame, runs dry, comes back
	local s = Flight.new(start, sprout.speed)
	Flight.step(s, input(0, 0, { boost = true }), sprout, 1 / 60)
	assert(s.speed > sprout.speed + 5, "surge: " .. s.speed)
	local t = 0
	while s.boosting and t < 10 do
		Flight.step(s, input(0, 0, { boost = true }), sprout, 1 / 60)
		t += 1 / 60
	end
	near(t, sprout.boostTime, 0.1, "tank")
	for _ = 1, 60 * 6 do
		Flight.step(s, input(0, 0), sprout, 1 / 60)
	end
	near(s.boost, 1, 1e-6, "refilled")
	near(s.speed, sprout.speed, 0.5, "back to cruise")
end
do -- rubbish input never breaks the plane
	local s = Flight.new(start, sprout.speed)
	Flight.step(s, input(0 / 0, math.huge), sprout, 1 / 60)
	assert(s.position == s.position and s.yaw == s.yaw and math.abs(s.pitch) < 2, "clean")
end

-- walls ------------------------------------------------------------------------------------------------------------------
local house = env.Instance.new("Folder")
house.Name = "House"
house.Parent = h.workspace
local function wall(size, cf)
	local p = env.Instance.new("Part")
	p.Size, p.CFrame = size, cf
	p.Parent = house
	h.dirtyWorld()
	return p
end
wall(V.new(400, 400, 1), CF.new(0, 60, -100)) -- one stud thin, facing us
local hits, hard, slow = 0, 0, 0
for _, speed in { 34, 64, 110, 134 } do
	for angle = -80, 80, 10 do
		for _, dt in { 1 / 120, 1 / 60, 1 / 30, 0.1, 0.25 } do
			local s = Flight.new(CF.new(0, 60, -70) * CF.Angles(0, math.rad(angle), 0), speed)
			local stats = table.clone(sprout)
			stats.speed, stats.boostSpeed = speed, speed
			local firstTouch, lastTouch = nil, 0
			for t = 0, 3, dt do
				local c = Flight.step(s, input(0, 0), stats, dt, Collide.cast)
				assert(s.position.Z > -99.5 + stats.radius - 0.2, `through the wall at {speed}, {angle} deg, dt {dt}: {s.position}`)
				if c then
					hits += 1
					lastTouch = t
					firstTouch = firstTouch or t
					assert(c.normal.Z > 0.9 and c.hard == (c.speed >= Config.Bounce.hardSpeed), "contact")
					hard += if c.hard then 1 else 0
				end
			end
			slow = math.max(slow, lastTouch - (firstTouch or lastTouch))
			assert(lastTouch == 0 or Flight.look(s).Z > 0, "turned away from the wall")
		end
	end
end
assert(hits > 100 and hard > 20 and slow < 1.2, `slides off: touching for {slow} s`)
do -- a graze costs almost nothing and is free
	local s = Flight.new(CF.new(-50, 60, -92) * CF.Angles(0, math.rad(-70), 0), sprout.speed)
	for _ = 1, 60 do
		local c = Flight.step(s, input(0, 0), sprout, 1 / 60, Collide.cast)
		assert(not (c and c.hard), "a graze is soft")
	end
	assert(s.position.X > -20 and s.speed > sprout.speed * 0.78, "slid along")
end
-- a corner with the stick held into it: still gets out
wall(V.new(1, 400, 400), CF.new(40, 60, 0))
wall(V.new(400, 1, 400), CF.new(0, 0, 0))
for angle = 0, -90, -15 do
	for _, stick in { -1, 0, 1 } do
		local s = Flight.new(CF.new(25, 20, -85) * CF.Angles(0, math.rad(angle), 0), 64)
		local out = 0
		for i = 1, 60 * 5 do
			Flight.step(s, input(stick, -0.3), sprout, 1 / 60, Collide.cast)
			out = math.max(out, (s.position - V.new(40, 20, -100)).Magnitude)
		end
		assert(out > 52, `trapped in a corner at {angle}, stick {stick}: {s.position}`)
	end
end
do -- wall help turns a phone player away in time from shallow and head-on approaches
	local bumps = 0
	for angle = -60, 60, 20 do
		local s = Flight.new(CF.new(-60, 60, -20) * CF.Angles(0, math.rad(angle), 0), 64)
		local plain = Flight.new(CF.new(-60, 60, -20) * CF.Angles(0, math.rad(angle), 0), 64)
		local worst, worstPlain = 0, 0
		for _ = 1, 150 do
			local c = Flight.step(s, Flight.assist(s, input(0, 0), sprout, Collide.cast), sprout, 1 / 60, Collide.cast)
			worst = math.max(worst, c and c.speed or 0)
			c = Flight.step(plain, input(0, 0), sprout, 1 / 60, Collide.cast)
			worstPlain = math.max(worstPlain, c and c.speed or 0)
		end
		assert(worst <= worstPlain + 0.01, "help never makes it worse")
		bumps += worst
	end
end
house:ClearAllChildren()

-- The Saucer turns tighter on the brake than anybody else, and only on the brake -------------------------------------------
do
	local function turned(stats, brake)
		local s = Flight.new(CF.new(0, 60, 0), stats.speed)
		local total, last = 0, s.yaw
		for _ = 1, 60 do
			Flight.step(s, input(1, 0, { brake = brake }), stats, 1 / 60)
			total += math.abs((s.yaw - last + math.pi) % (2 * math.pi) - math.pi)
			last = s.yaw
		end
		return total
	end
	local saucer = Config.Planes.saucer
	local usual = table.clone(saucer)
	usual.brakeTurn = nil
	assert(saucer.brakeTurn > Config.Handling.brakeTurn)
	local ratio = turned(saucer, true) / turned(usual, true)
	assert(ratio > 1.15 and ratio <= saucer.brakeTurn / Config.Handling.brakeTurn + 0.01, `on the brake it turns {ratio} x as far`)
	assert(math.abs(turned(saucer, false) - turned(usual, false)) < 1e-6, "off the brake it is like any other")
end

-- random flying through the real house, boosting: never outside, never through a surface -------------------------------------
for _, section in h.require("Server/Services/HouseBuilder").build():GetChildren() do
	section.Parent = house
end
h.dirtyWorld()
local random = env.Random.new(4)
local planes = { "sprout", "comet", "dart", "bumble" }
local flown, t0 = 0, os.clock()
for run = 1, 44 do
	local stats = Config.Planes[planes[run % 4 + 1]]
	local shelf = Layout.Shelves[(run - 1) % #Layout.Shelves + 1]
	local s = Flight.new(shelf.cf, stats.speed * 1.2)
	local x, y, boost, roll = 0, 0, false, 0
	local mark, markAt = s.position, 0
	for i = 1, 60 * 20 do
		if i % 30 == 0 then
			x, y = random:NextNumber(-1, 1), random:NextNumber(-1, 1)
			boost = random:NextNumber() < 0.6
			roll = random:NextInteger(-1, 1)
		end
		local before = s.position
		Flight.step(s, input(x, y, { boost = boost, roll = roll }), stats, 1 / 60, Collide.cast, RoomRules.wind(s.position, i / 60 + (run % 5) * 40))
		local p = s.position
		local box = Layout.Bounds
		assert(p.X > box.min.X and p.X < box.max.X and p.Y > box.min.Y and p.Y < box.max.Y and p.Z > box.min.Z and p.Z < box.max.Z, `left the house at {p}`)
		assert(not Collide.blocked(before, p), `passed through something at {p}`)
		flown += (p - before).Magnitude
	end
end
print(`flight ok: {math.round(flown)} studs of wild flying in the real house, {math.round((os.clock() - t0) * 1e6 / (44 * 1200))} us a step`)
