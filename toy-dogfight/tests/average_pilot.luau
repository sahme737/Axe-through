--!nocheck
-- Can an ordinary player line things up? A clumsy pilot (sees 0.3 s late, moves the thumb 6 times a second, oversteers,
-- shakes) flies at rings and chases a wandering plane in open air, with the real flight code, guns and help.
-- It checks proportions between settings; it is no proof that the game feels right.
local h = require("../tools/harness").new({ side = "server" })
local V2, V3, CF = h.env.Vector2.new, h.env.Vector3.new, h.env.CFrame
local Flight, Ballistics = h.require("Shared/Flight"), h.require("Shared/Ballistics")
local F, C, M = h.require("Shared/Config/Flight"), h.require("Shared/Config/Combat"), h.require("Shared/Config/Match")
local DT = 1 / 60
local gun = C.Weapons.pellet

local function pilot(rng) -- where to look -> what the thumb does
	local seen, stick, nextMove = {}, V2(0, 0), 0
	return function(t, s, goal, help)
		local yaw, pitch = Flight.angles(goal - s.position)
		local x = (s.yaw - yaw + math.pi) % (2 * math.pi) - math.pi
		table.insert(seen, V2(math.deg(x), math.deg(pitch - s.pitch)))
		local late = #seen - 18
		if t >= nextMove and late > 0 then
			nextMove = t + 1 / 6
			local e = seen[late]
			local function thumb(v)
				local out = math.clamp(v / 22 * 1.3 + rng:NextNumber(-0.18, 0.18), -1, 1)
				return if math.abs(out) < 0.12 then 0 else out
			end
			stick = V2(thumb(e.X), thumb(e.Y))
		end
		local input = { steer = stick, boost = false, roll = 0, brake = false }
		local off = math.deg(math.acos(math.clamp(Flight.look(s):Dot((goal - s.position).Unit), -1, 1)))
		return if help and F.LineUp and off < F.LineUp.cone then Flight.guide(s, input, F.Planes.sprout, goal) else input
	end
end

local function rings(help, tries)
	local stats, through, total = F.Planes.sprout, 0, 0
	for i = 1, tries do
		local rng = h.env.Random.new(i)
		local s = Flight.new(CF.new(rng:NextNumber(-60, 60), rng:NextNumber(-25, 25), 130) * CF.Angles(0, rng:NextNumber(-0.7, 0.7), 0), stats.speed)
		local fly, r = pilot(rng), h.require("Shared/Layout").Switches[1].radius + M.Capture.ringForgive
		for k = 1, 60 * 8 do
			local z = s.position.Z
			Flight.step(s, fly(k * DT, s, V3(0, 0, if z > 12 then 0 else -40), help and z > 0), stats, DT)
			if z > 0 and s.position.Z <= 0 then
				through += if V2(s.position.X, s.position.Y).Magnitude <= r then 1 else 0
				break
			end
		end
	end
	return through / tries
end

local function chase(help, tries, device)
	local stats = F.Planes.sprout
	local hits, shots, downs, times = 0, 0, 0, 0
	for i = 1, tries do
		local rng = h.env.Random.new(i)
		local me = Flight.new(CF.new(0, 0, 0) * CF.Angles(0, rng:NextNumber(-0.8, 0.8), 0), stats.speed)
		local foe = Flight.new(CF.new(rng:NextNumber(-30, 30), rng:NextNumber(-15, 15), -90) * CF.Angles(0, rng:NextNumber(-2, 2), 0), stats.speed)
		local fly, want, turnAt, fireAt, health, live = pilot(rng), V2(0, 0), 0, 0, stats.health, {}
		for k = 1, 60 * 25 do
			local t = k * DT
			if t > turnAt then
				turnAt = t + rng:NextNumber(0.8, 2)
				want = V2(rng:NextNumber(-0.7, 0.7), math.clamp(-foe.position.Y / 60, -0.5, 0.5))
			end
			Flight.step(foe, { steer = want, boost = false, roll = 0, brake = false }, stats, DT)
			local lead = Ballistics.lead(me.position, foe.position, Flight.velocity(foe), gun.speed)
			local far = (foe.position - me.position).Magnitude
			Flight.step(me, fly(t, me, lead, help and far < 150), stats, DT)
			local look = Flight.look(me)
			if t >= fireAt and far < 150 and math.deg(math.acos(math.clamp(look:Dot((lead - me.position).Unit), -1, 1))) < 14 then
				fireAt = t + 1 / gun.rate
				shots += 1
				local dir = Ballistics.aim(me.position, look, { { slot = 2, position = foe.position, velocity = Flight.velocity(foe) } }, gun, { degrees = C.AimHelp.degrees[device], strength = C.AimHelp.strength[device] })
				table.insert(live, { p = me.position + dir * C.MuzzleGap, v = dir * gun.speed, die = t + gun.life })
			end
			for j = #live, 1, -1 do
				local b = live[j]
				local to = b.p + b.v * DT
				if Ballistics.sweep(b.p, to, foe.position, foe.position, gun.radius + stats.radius) then
					hits += 1
					health -= gun.damage
					table.remove(live, j)
				elseif t > b.die then
					table.remove(live, j)
				else
					b.p = to
				end
			end
			if health <= 0 then
				downs += 1
				times += t
				break
			end
		end
	end
	return downs / tries, hits / math.max(shots, 1), times / math.max(downs, 1)
end

for _, help in { false, true } do
	local got = rings(help, 120)
	print(`{if help then "with" else "no"} help: ring first try {math.round(got * 100)}%`)
	assert(got > (if help then 0.9 else 0.8), "an ordinary player misses the ring")
	for _, device in { "touch", "mouse" } do
		local d, hit, t = chase(help, 40, device)
		print(`  {device}: downs in 25 s {math.round(d * 100)}%, pellets that hit {math.round(hit * 100)}%, {math.round(t * 10) / 10} s`)
		assert(not help or d > 0.8, "an ordinary player can not shoot anyone down")
	end
end
print("average pilot ok")
