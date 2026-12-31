--!nocheck
-- Stunt lines: every plane flies every line, both ways round, with the real flight code in the real house.
-- The pilot is a thumb, not a robot: it reacts 0.1 s late, never pushes past 90% and starts a little off the line.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V, V2 = h.env.Vector3, h.env.Vector2
local Layout = h.require("Shared/Layout")
local Flight = h.require("Shared/Flight")
local Collide = h.require("Shared/Collide")
local Config = h.require("Shared/Config/Flight")
h.require("Server/Services/HouseBuilder").init({})

local WIDEST = 0
for _, p in Config.Planes do
	WIDEST = math.max(WIDEST, p.radius)
end
local problems = {}
local function bad(...)
	table.insert(problems, string.format(...))
end

-- How a player comes in and leaves: points before the first gate and after the last one.
local WAYS = {
	cupboard = {
		{ V.new(-84, 26, -36), V.new(-96, 21, -66), V.new(-116, 19.4, -82) },
		{ V.new(-236, 19.4, -87) }, -- between the second and third gate
		{ V.new(-291, 24, -46), V.new(-290, 40, -14) },
	},
	duct = { { V.new(-130, 100, -40), V.new(-90, 105, -49) }, {}, { V.new(90, 105, -49), V.new(130, 100, -40) } },
	chimney = { { V.new(340, 17, -96), V.new(359, 18, -62) }, { V.new(362, 76, 24) }, { V.new(358, 104, 62), V.new(330, 104, 86) } },
	sofa = { { V.new(112, 16, 32), V.new(146, 10, 32) }, {}, { V.new(300, 10, 30), V.new(326, 16, 14) } },
	tv = { { V.new(132, 50, -66), V.new(160, 46, -96) }, {}, { V.new(286, 46, -96), V.new(312, 50, -66) } },
	chair = { { V.new(-210, 44, 75), V.new(-162, 36, 76) }, {}, { V.new(-34, 62, 26), V.new(0, 62, 16) } },
}

local function route(line)
	local way, list = WAYS[line.id], {}
	for _, p in way[1] do
		table.insert(list, p)
	end
	for i, g in line.gates do
		table.insert(list, g.cf.Position)
		if i == #line.gates - 1 then
			for _, p in way[2] do
				table.insert(list, p)
			end
		end
	end
	for _, p in way[3] do
		table.insert(list, p)
	end
	return list
end
local function reversed(list)
	local out = {}
	for i = #list, 1, -1 do
		table.insert(out, list[i])
	end
	return out
end

local function fly(line, points, gates, id, offset)
	local stats = Config.Planes[id]
	local start = points[1] + offset
	local s = Flight.new(h.env.CFrame.new(start), stats.speed)
	s.yaw, s.pitch = Flight.angles(points[2] - start)
	local ahead = stats.speed * 0.42
	local leg, along = 1, 0
	local nextGate, touches, lag = 1, 0, {}
	local dt = 1 / 60
	local closest = {}
	for _ = 1, 60 * 12 do
		-- walk a rabbit along the polyline, always `ahead` studs in front
		while leg < #points do
			local a, b = points[leg], points[leg + 1]
			local d = b - a
			along = math.clamp((s.position - a):Dot(d.Unit), 0, d.Magnitude)
			if along >= d.Magnitude - 0.01 or (s.position - b).Magnitude < 6 then
				leg += 1
			else
				break
			end
		end
		if leg >= #points then
			break
		end
		local left, at, i = ahead, points[leg] + (points[leg + 1] - points[leg]).Unit * along, leg
		while i < #points do
			local d = points[i + 1] - at
			if d.Magnitude >= left then
				at += d.Unit * left
				break
			end
			left -= d.Magnitude
			at = points[i + 1]
			i += 1
		end
		local yaw, pitch = Flight.angles(at - s.position)
		local dy = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi
		table.insert(lag, V2.new(math.clamp(-dy * 3.2, -0.9, 0.9), math.clamp((pitch - s.pitch) * 3.2, -0.9, 0.9)))
		local steer = if #lag > 6 then table.remove(lag, 1) else V2.zero
		local before = s.position
		if Flight.step(s, { steer = steer, boost = false, roll = 0, brake = false }, stats, dt, Collide.cast) then
			touches += 1
			if touches == 1 then
				closest.hit = s.position
			end
		end
		local gate = gates[nextGate]
		if gate then
			local n = gate.cf.LookVector
			local a, b = (before - gate.cf.Position):Dot(n), (s.position - gate.cf.Position):Dot(n)
			if a * b <= 0 and a ~= b then
				local cross = before:Lerp(s.position, a / (a - b))
				closest[nextGate] = (cross - gate.cf.Position).Magnitude
				if closest[nextGate] <= gate.radius then
					nextGate += 1
				end
			end
		end
	end
	return nextGate > #gates, touches, closest
end

assert(#Layout.Secrets == 6, "six stunt lines")
local seen = {}
for _, line in Layout.Secrets do
	assert(not seen[line.id] and #line.name > 0 and #line.hint > 0, line.id)
	seen[line.id] = true
	assert(#line.gates >= 2 and #line.gates <= 3, line.id .. " gates")
	for i, g in line.gates do
		if g.radius < WIDEST * 1.8 then
			bad("%s gate %d is narrower than 1.8 planes", line.id, i)
		end
		-- the disc is clear: a small ball crosses it at the centre and near the rim, whichever way
		for a = 0, 7 do
			local spoke = (g.cf * h.env.CFrame.Angles(0, 0, a * math.pi / 4)).UpVector
			local hit = h.workspace:Raycast(g.cf.Position, spoke * g.radius)
			if hit then
				bad("%s gate %d touches %s after %.1f studs", line.id, i, hit.Instance:GetFullName(), hit.Distance)
			end
		end
	end
	local way = route(line)
	for _, dir in { "there", "back" } do
		local points = if dir == "there" then way else reversed(way)
		local gates = if dir == "there" then line.gates else reversed(line.gates)
		local clean, runs, worst = 0, 0, 0
		for id in Config.Planes do
			for _, off in { V.zero, V.new(2.5, 1.5, -2.5), V.new(-2.5, -1, 2.5) } do
				runs += 1
				local done, touches, closest = fly(line, points, gates, id, off)
				for i, c in closest do
					if i ~= "hit" then
						worst = math.max(worst, c)
					end
				end
				if done and touches == 0 then
					clean += 1
				else
					bad(
						"%s %s: %s %s, %d touches%s",
						line.name,
						dir,
						id,
						if done then "got through" else "missed a gate",
						touches,
						if closest.hit
							then string.format(" first at (%.0f, %.0f, %.0f)", closest.hit.X, closest.hit.Y, closest.hit.Z)
							else ""
					)
				end
			end
		end
		print(string.format("%s, %s: %d of %d clean, widest gate miss %.1f", line.name, dir, clean, runs, worst))
	end
end

for _, p in problems do
	print("  " .. p)
end
assert(#problems == 0, #problems .. " problems with the stunt lines")
print("secrets ok")
