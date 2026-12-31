--!nocheck
-- Shots, aim help, splash, and the train's path.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V, CF = h.env.Vector3, h.env.CFrame
local B = h.require("Shared/Ballistics")
local Combat = h.require("Shared/Config/Combat")
local Flight = h.require("Shared/Flight")
local FlightConfig = h.require("Shared/Config/Flight")
local TrainPath = h.require("Shared/TrainPath")
local MatchConfig = h.require("Shared/Config/Match")
local W = Combat.Weapons
local z = V.zero

-- leading: a shot at the lead point meets the plane
for _, vel in { V.new(64, 0, 0), V.new(0, 30, 40), V.new(-60, 0, 90), z } do
	local from, at = V.new(0, 50, 0), V.new(20, 60, -110)
	local lead = B.lead(from, at, vel, 320)
	local t = (lead - from).Magnitude / 320
	assert((at + vel * t - lead).Magnitude < 0.05, "lead")
end

-- aim help closes part of the gap, only inside the cone, never more than it says
local nose = V.new(0, 0, -1)
local function target(deg, dist)
	local a = math.rad(deg)
	return { position = V.new(math.sin(a), 0, -math.cos(a)) * dist, velocity = z }
end
for kind, cone in Combat.AimHelp.degrees do
	local help = { degrees = cone, strength = Combat.AimHelp.strength[kind] }
	local dir, who = B.aim(z, nose, { target(cone - 0.5, 100) }, W.pellet, help)
	assert(who and math.abs(B.angle(nose, dir) - (cone - 0.5) * help.strength) < 0.05, kind .. " help")
	assert(B.aim(z, nose, { target(cone + 0.5, 100) }, W.pellet, help) == nose, kind .. " outside the cone")
	assert(B.aim(z, nose, { target(1, Combat.AimHelp.range + 5) }, W.pellet, help) == nose, kind .. " too far")
	assert(B.angle(nose, dir) < Combat.AimHelp.serverMax, "server would accept it")
end
do -- turning is exact, also from straight behind
	assert(math.abs(B.angle(B.turn(nose, V.new(1, 0, 0), 30), nose) - 30) < 0.01, "turn")
	assert(math.abs(B.angle(B.turn(nose, -nose, 30), nose) - 30) < 0.01, "turn round")
end
-- moving targets inside one step
assert(B.sweep(z, V.new(0, 0, -100), V.new(-50, 0, -50), V.new(50, 0, -50), 4), "crossing")
assert(not B.sweep(z, V.new(0, 0, -100), V.new(-50, 0, -50), V.new(-30, 0, -50), 4), "miss")
assert(B.sweep(z, z, V.new(1, 0, 0), V.new(1, 0, 0), 4) == 0, "inside")
-- splash
assert(B.splash(W.marble, 0) == 50 and math.abs(B.splash(W.marble, W.marble.splash) - 15) < 0.01 and B.splash(W.marble, W.marble.splash + 0.1) == 0, "marble")
assert(B.splash(W.firework, 16) == 85 and math.abs(B.splash(W.firework, 48) - 85 * 0.35) < 0.01, "firework")
-- the band fan
local fan = B.fan(W.band, nose)
assert(#fan == 6 and math.abs(B.angle(fan[1], fan[6]) - 14) < 0.01, "fan")

-- a rocket catches a plane that flies straight on, and loses to a hard turn at the right moment (closest approach > hit range)
local function chase(turnAt)
	local stats = FlightConfig.Planes.sprout
	local plane = Flight.new(CF.new(0, 60, -90), 64)
	local rocket = B.new(W.rocket, z + V.new(0, 60, 0), nose, z)
	local best = math.huge
	for _ = 1, 180 do
		local gap = (plane.position - rocket.position).Magnitude
		local turning = gap < turnAt
		Flight.step(plane, { steer = h.env.Vector2.new(turning and 1 or 0, 0), boost = false, roll = 0, brake = turning }, stats, 1 / 60)
		if B.move(rocket, 1 / 60, function() end, plane.position) then
			break
		end
		best = math.min(best, (plane.position - rocket.position).Magnitude)
	end
	return best
end
assert(chase(0) < 6, "rocket hits a sleeper")
local escape = 0
for gap = 10, 60, 5 do
	escape = math.max(escape, chase(gap))
end
print(`rocket against a turn alone: closest {math.round(escape * 10) / 10} studs`)

-- marble: falls, bounces twice, then ends on the third touch
do
	local m = B.new(W.marble, V.new(0, 30, 0), nose, nose * 64)
	assert(math.abs(m.velocity.Magnitude - 119) < 0.01, "adds the plane's speed")
	local function floor(from, delta, r)
		if delta.Y < 0 and from.Y + delta.Y < r then
			local t = math.max(0, (from.Y - r) / -delta.Y)
			return from + delta * t, V.yAxis
		end
		return nil
	end
	local ended
	for _ = 1, 400 do
		ended = B.move(m, 1 / 60, floor)
		assert(m.position.Y > 1, "never under the floor")
		if ended then
			break
		end
	end
	assert(ended and m.bounces < 2, "bounced")
end

-- the train stays on its rails, closes its loop, and carries its cars at their distances
local last = TrainPath.at(0)
for d = 1, TrainPath.length + 2 do
	local at = TrainPath.at(d)
	assert((at.Position - last.Position).Magnitude < 1.02, "jump at " .. d)
	assert(at.LookVector:Dot(last.LookVector) > 0.95, "kink at " .. d)
	assert(d < 2 or (at.Position - last.Position).Unit:Dot(at.LookVector) > 0.97, "drives forwards at " .. d)
	last = at
end
local s = TrainPath.sample(3)
local Offsets = h.require("Shared/TrainModel").Offsets
for name, back in TrainPath.Offsets do
	assert(back == Offsets[name], "TrainModel and TrainPath agree on " .. name)
	assert(math.abs((s[name].Position - s.engine.Position).Magnitude - back) < back * 0.15, name)
end
assert(math.abs((TrainPath.prize(3) - s.prize.Position).Y - MatchConfig.Train.prizeHeight) < 0.01, "prize floats over its wagon")
assert(TrainPath.duration > 15 and TrainPath.duration < 60, "a run takes " .. TrainPath.duration)
print(`ballistics ok; track {math.round(TrainPath.length)} studs, a run {math.round(TrainPath.duration)} s`)
