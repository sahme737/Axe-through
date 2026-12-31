--!nocheck
-- The films as a film editor would look at them: every shot of every film, ten times a second, on a phone with a notch, a tablet and a computer, with
-- small, tall and big-hatted avatars. Is the person it is about in the picture, big enough, from the front, with nothing before him, and no words on
-- his face? Does the camera stay out of walls and move like one on rails? tests/cutscene.luau has the rest (skip, light given back, once only).
--   lune run tests/story.luau [film] [say]        say: also what is only nearly right
local H = require("../tools/harness")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, part in parts do
		part.CFrame = cfs[i]
	end
end)
local ONLY = process.args[1]
local rad, deg = math.rad, math.deg

-- safe = the share of the glass a notch takes at each side
local SCREENS = {
	{ name = "phone", w = 2340, h = 1080, safe = 0.055 },
	{ name = "tablet", w = 2048, h = 1536, safe = 0 },
	{ name = "computer", w = 1920, h = 1080, safe = 0 },
}
local PEOPLE = {
	{ name = "usual", head = 1.2 },
	{ name = "small", head = 0.9, hat = 0.6 },
	{ name = "tall", head = 1.5, hat = 1.2 },
	{ name = "big hat", head = 1.2, hat = 3 },
}
local FACE, THING, WIDE = 0.085, 0.05, 0.022 -- of the picture's height, at least
local FRONT = 78 -- degrees away from the camera, at most
local SPEED, TURN = 13, 24 -- studs and degrees a second

local NEAR = 1.2 -- studs in front of the lens: in Studio even this much fills a corner
local SOME = 0.12 -- of a shot: that long it may be wrong, somebody passes by

local wrong: { [string]: number } = {}
local order = {}
local function bad(film, shot, what)
	local key = film .. " / " .. shot .. ": " .. what
	if not wrong[key] then
		table.insert(order, key)
	end
	wrong[key] = (wrong[key] or 0) + 1
end

local function settle(from, moved)
	for _, j in from:GetChildren() do
		if j:IsA("JointInstance") and j.Part1 and not moved[j.Part1] then
			moved[j.Part1] = true
			j.Part1.CFrame = from.CFrame * j.C0 * j.C1:Inverse()
			settle(j.Part1, moved)
		end
	end
end

-- Everything solid, as boxes
local function solids(root, out, sky)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.45 and (sky or d.Name ~= "Sky") then
			local round = (d.ClassName == "Part" and d.Shape.Name == "Ball") or d:FindFirstChildWhichIsA("SpecialMesh") ~= nil
			local z = { d.Size.X, d.Size.Y, d.Size.Z }
			table.sort(z)
			table.insert(out, { thin = z[2], part = d, half = d.Size / 2, reach = d.Size.Magnitude / 2, round = round })
		end
	end
	return out
end

-- How far along the ray a to b the solid begins, nil = not in the way
local function cut(s, a, b)
	local cf = s.cf
	local o, e = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = e - o
	if s.round then
		local h = s.half
		o, d = roblox.Vector3.new(o.X / h.X, o.Y / h.Y, o.Z / h.Z), roblox.Vector3.new(d.X / h.X, d.Y / h.Y, d.Z / h.Z)
		local A, B, C = d:Dot(d), o:Dot(d), o:Dot(o) - 1
		local q = B * B - A * C
		if q <= 0 then
			return nil
		end
		local k = (-B - math.sqrt(q)) / A
		return if k > 0 and k < 1 then k elseif C < 0 then 0 else nil
	end
	local near, far = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local p, v, h = o[axis], d[axis], s.half[axis]
		if math.abs(v) < 1e-6 then
			if math.abs(p) > h then
				return nil
			end
		else
			local t1, t2 = (-h - p) / v, (h - p) / v
			near, far = math.max(near, math.min(t1, t2)), math.min(far, math.max(t1, t2))
			if near > far then
				return nil
			end
		end
	end
	return near
end

-- Something of ours at the end of every line of sight: outside our sets it is broad daylight. The rim of the picture and a few lines through it
local function leaks(lens, cam, fov, solid)
	local from = cam.Position
	for _, screen in SCREENS do
		local tan, aspect = math.tan(rad(lens(fov, screen.w / screen.h) / 2)), screen.w / screen.h
		for i = 0, 12 do
			for k = 0, 6 do
				if i % 12 ~= 0 and k % 6 ~= 0 and (i % 4 ~= 0 or k % 2 ~= 0) then
					continue
				end
				local x, y = (i / 6 - 1) * 0.995, (k / 3 - 1) * 0.995
				local d = (cam.LookVector + cam.RightVector * (x * tan * aspect) + cam.UpVector * (y * tan)).Unit
				local fx, fy, fz, dx, dy, dz = from.X, from.Y, from.Z, d.X, d.Y, d.Z
				local far, hit = from + d * 4000, false
				for _, s in solid do
					local ox, oy, oz = s.x - fx, s.y - fy, s.z - fz
					local along = ox * dx + oy * dy + oz * dz
					if along > -s.reach and ox * ox + oy * oy + oz * oz - along * along < s.reach * s.reach and cut(s, from, far) then
						hit = true
						break
					end
				end
				if not hit then
					return string.format("%s at %d%%, %d%%", screen.name, (x + 1) * 50, (1 - y) * 50)
				end
			end
		end
	end
	return nil
end

local function look(id, who, real)
	local h = H.new({ side = "server", quiet = true })
	h.require("Shared/Net")
	if real then
		h.require("Server/House/Garden").pretend = false
		h.require("Shared/Layout").use("House")
		h.require("Server/Services/HouseBuilder").build().Parent = h.workspace
	end
	h.side, h.avatars, h.headSize = "client", true, who.head
	if who.hat then
		h.worn = { { AccessoryType = { Name = "Hair" }, size = roblox.Vector3.new(1.4, 0.8, 1.4) * (who.hat or 1) } }
	end
	local crew = {}
	for i = 1, 3 do
		local p = h.addPlayer("P" .. i, 100 + i)
		h.localPlayer = h.localPlayer or p
		crew[i] = 100 + i
	end
	local Avatars = h.require("Client/Avatars")
	for _, one in crew do
		Avatars.ready(one)
	end
	local heads = {} -- yours, wherever they sit
	for _, fn in { "figure", "seat" } do
		local make = Avatars[fn]
		Avatars[fn] = function(a, b)
			local model = make(a, b)
			if (if fn == "figure" then a else b) == crew[1] and model then
				for _, d in (if fn == "figure" then model else a):GetDescendants() do
					if d.Name == "Head" and d.Parent.Name == "Rider" then
						table.insert(heads, d)
					end
				end
			end
			return model
		end
	end
	h.step(1 / 30, 8)
	local Films, Story = h.require("Client/Story/Films"), h.require("Shared/Config/Story")
	local film = Story.Films[id]
	local folder = h.env.Instance.new("Folder")
	folder.Parent = h.workspace
	local origin = Films.origin(id, real)
	local scene = Films.build(id, folder, origin, real, crew)
	local list = solids(folder, {})
	if real then
		for _, d in h.workspace.House:GetDescendants() do
			if d.Name == "Drape" then
				d.Parent = nil
			end
		end
		for _, s in solids(h.workspace.House, {}) do
			if (origin:PointToObjectSpace(s.part.CFrame.Position)).Magnitude < 100 + s.reach and s.reach > 0.7 then
				table.insert(list, s)
			end
		end
	end
	local solid = {} -- with the sky
	if who.name == "usual" then
		for _, root in { folder, real and h.workspace.House } do
			for _, s in root and solids(root, {}, true) or {} do
				table.insert(solid, s)
			end
		end
		table.sort(solid, function(a, b)
			return a.reach > b.reach
		end)
	end
	local rigs, seats = {}, {}
	for _, w in folder:GetDescendants() do -- pilots: their welds hang on themselves (Avatars)
		if w:IsA("Weld") and w.Name == "Seat" and w.Part0 and w.Part1 then
			table.insert(seats, w)
		end
	end
	for _, m in folder:GetDescendants() do
		if m:IsA("Model") and m.PrimaryPart then
			table.insert(rigs, m.PrimaryPart)
		end
	end

	local shot, lastEye, lastWay, checked
	local sky = -1
	local count, inside = 0, {}
	local faults, worst = {}, {}
	-- something that may be wrong for a moment, but not for long
	local function fault(what, how)
		faults[what] = (faults[what] or 0) + 1
		worst[what] = math.min(worst[what] or math.huge, how or math.huge)
	end
	local EVERY = if real or who.name ~= "usual" then 3 else 1 -- tenths of a second
	local before, sides
	local function close()
		if shot then
			for name, n in inside do
				if n / math.max(count, 1) < (shot.least or 0.8) then
					bad(id, shot.name, string.format("%s is in the picture only %d%% of the time", name, n / count * 100))
				end
			end
			for what, n in faults do
				if n / math.max(count, 1) > SOME then
					bad(
						id,
						shot.name,
						string.format(
							"%s%s, %d%% of the time",
							what,
							if worst[what] < math.huge then string.format(" (%.3f)", worst[what]) else "",
							n / count * 100
						)
					)
				end
			end
		end
		count, inside, faults, worst = 0, {}, {}, {}
	end
	local start = 0
	for step = 0, math.floor((film.title or film.black or film.time) * 10) - 1, EVERY do -- after that it is black, with words on it
		local T = step / 10 + 0.05
		local now, eye, at, fov, roll = Films.camera(film, T, true) -- as it is with "less shake": the hand is added to this
		if who.name ~= "usual" and not table.find(now.who, "you") then
			continue
		end
		if now ~= shot then
			close()
			before = shot
			shot, lastEye, start = now, nil, T
			for _, name in now.who do
				inside[name] = 0
				assert(scene.who[name], id .. " / " .. now.name .. ": nobody called " .. name)
			end
		end
		local judged = T - start >= (shot.since or 0) - 1e-6
		count += if judged then 1 else 0
		scene.draw(Films.clock(film, T))
		for _, root in rigs do
			settle(root, {})
		end
		for _, w in seats do
			w.Part1.CFrame = w.Part0.CFrame * w.C0
		end
		local cam = origin * h.env.CFrame.lookAt(eye, at) * roblox.CFrame.Angles(0, 0, rad(roll))
		local from = cam.Position
		if lastEye then
			if (eye - lastEye).Magnitude * 10 / EVERY > SPEED + (shot.shake or 0) * 90 then
				bad(id, shot.name, string.format("camera races, %d studs/s", (eye - lastEye).Magnitude * 10 / EVERY))
			end
			local turn = deg(math.acos(math.clamp((at - eye).Unit:Dot(lastWay), -1, 1))) * 10 / EVERY
			if turn > TURN + (shot.shake or 0) * 40 + (shot.hand or 0) * 15 then -- somebody runs with it
				bad(id, shot.name, string.format("camera whips round, %d degrees/s", turn))
			end
		end
		lastEye, lastWay = eye, (at - eye).Unit
		-- out of things, and nothing pressed against the glass
		local close2 = {}
		for _, s in list do
			s.cf = s.part.CFrame
			local d = (s.cf.Position - from).Magnitude
			if d < s.reach + NEAR + 0.1 then
				local p = s.cf:PointToObjectSpace(from)
				local gap = roblox.Vector3.new(
					math.max(math.abs(p.X) - s.half.X, 0),
					math.max(math.abs(p.Y) - s.half.Y, 0),
					math.max(math.abs(p.Z) - s.half.Z, 0)
				).Magnitude
				if s.round then
					gap = (roblox.Vector3.new(p.X / s.half.X, p.Y / s.half.Y, p.Z / s.half.Z).Magnitude - 1)
						* math.min(s.half.X, s.half.Y, s.half.Z)
				end
				if gap < (if shot.name == "go" or shot.name == "dive" then 0.5 else NEAR) then -- there a plane flies right at you
					bad(
						id,
						shot.name,
						"camera in "
							.. s.part.Name
							.. " of "
							.. s.part.Parent.Name
							.. (
								if process.args[2] == "say"
									then " " .. tostring(origin:PointToObjectSpace(s.cf.Position)) .. " size " .. tostring(s.part.Size)
									else ""
							)
					)
				end
			end
		end
		if #solid > 0 and (now ~= checked or T > sky + 0.7) then
			checked, sky = now, T
			for _, s in solid do
				local cf = s.part.CFrame
				s.cf, s.x, s.y, s.z = cf, cf.X, cf.Y, cf.Z
			end
			local where = leaks(Films.lens, cam, fov, solid)
			if where then
				bad(id, shot.name, "the day outside shows: " .. where)
			end
		end
		-- you, once
		local faces = 0
		for _, head in heads do
			local p = cam:PointToObjectSpace(head.CFrame.Position)
			local wide = math.tan(rad(fov / 2))
			if p.Z < -0.5 and math.abs(p.Y / p.Z) < wide and math.abs(p.X / p.Z) < wide * 2.2 then
				faces += 1
			end
		end
		if faces > 1 then
			bad(id, shot.name, "you are in the picture " .. faces .. " times")
		end
		local line
		for _, one in film.lines do
			if T >= one.at and T < one.to then
				line = one
			end
		end
		for _, name in if judged then shot.who else {} do
			local cf, size = scene.who[name]()
			local isFace = shot.face and cf ~= nil and name ~= "egg"
			local p = cam:PointToObjectSpace(cf.Position)
			local all = true
			for _, screen in SCREENS do
				local aspect = screen.w / screen.h
				local tan = math.tan(rad(Films.lens(fov, aspect) / 2))
				local x, y = p.X / -p.Z / tan / aspect, p.Y / -p.Z / tan -- -1..1
				local tall = size / -p.Z / tan / 2 -- share of the height
				local wide = tall / aspect
				local margin = if isFace then 0.35 else 0.1 -- this much of it at least
				local ok = p.Z < -0.5 and math.abs(x) + wide * margin < 1 - screen.safe and math.abs(y) + tall * margin < 1
				if not ok then
					all = false
					if process.args[2] == "say" then
						bad(id, shot.name, string.format("%s off the %s", name, screen.name))
					end
				else
					if tall < (if shot.wide then WIDE elseif isFace then FACE else THING) then
						fault(name .. " is small on the " .. screen.name, tall)
					end
					-- words on their plate: 128 of 720 high from the bottom of the glass, about half their height a letter wide; SKIP in the corner
					if line and isFace then
						local half = #line.text * 0.034 / aspect
						local top = -1 + 2 * 0.178
						if y - tall * 0.8 < top and math.abs(x) - wide * 0.8 < half * 2 then
							fault("words on the face of " .. name .. ", " .. screen.name)
						end
					end
					if isFace and x > 0.62 and y > 0.62 then
						bad(id, shot.name, string.format("SKIP on the face of %s, %s", name, screen.name))
					end
				end
			end
			if all then
				inside[name] += 1
				if isFace then
					local away = deg(math.acos(math.clamp(cf.LookVector:Dot((from - cf.Position).Unit), -1, 1)))
					if away > FRONT then
						fault(name .. " looks away")
					end
				end
				-- nothing before it
				local seen, spots = 0, 0
				for _, o in { { 0, 0 }, { 0.3, 0.2 }, { -0.3, 0.2 }, { 0, -0.3 }, { 0, 0.35 } } do
					local goal = cf.Position + cam.RightVector * o[1] * size + cam.UpVector * o[2] * size
					local far = (goal - from).Magnitude
					spots += 1
					local free = true
					for _, s in list do
						local d = goal - from
						local along = (s.cf.Position - from):Dot(d.Unit)
						if along > -s.reach and along < far + s.reach and (from + d.Unit * along - s.cf.Position).Magnitude < s.reach then
							local k = cut(s, from, goal)
							if k and k * far < far - size * 1.2 and not (s.thin and s.thin < size * 0.2) then
								free = false
								if process.args[2] == "say" then
									bad(id, shot.name, "in front of " .. name .. ": " .. s.part.Parent.Name .. " " .. s.part.Name)
								end
								break
							end
						end
					end
					seen += if free then 1 else 0
				end
				if seen / spots < 0.5 then
					fault(name .. " is hidden")
				end
			end
		end
		-- two people keep their sides from one shot to the next
		if
			#shot.who >= 2
			and shot.face
			and T - start < 0.05 + EVERY / 10
			and before
			and before.face
			and before.who[1] == shot.who[1]
			and before.who[2] == shot.who[2]
		then
			local a, b = scene.who[shot.who[1]](), scene.who[shot.who[2]]()
			local side = cam:PointToObjectSpace(a.Position).X < cam:PointToObjectSpace(b.Position).X
			if sides ~= nil and sides ~= side then
				bad(id, shot.name, "the line is crossed")
			end
		end
		if #shot.who >= 2 then
			sides = cam:PointToObjectSpace(scene.who[shot.who[1]]().Position).X
				< cam:PointToObjectSpace(scene.who[shot.who[2]]().Position).X
		end
	end
	close()
end

-- What it costs, and what it does to eyes. A pulse: a lamp gets brighter by more than a fifth and within a second darker again by as much.
-- Lamps that do so in the same tenth of a second are one pulse. More than two in any second are too many, for anyone
local PULSES, SWING = 2, 0.2
local LAMPS = { opening = 10 } -- lit at the same time; other films 8
local PARTS, MIST = { High = 1900, Low = 1800 }, { High = 450, Low = 200 }
local function weigh(id, level, calm)
	local h = H.new({ side = "server", quiet = true })
	h.require("Shared/Net")
	h.side = "client"
	h.avatars = true
	h.localPlayer = h.addPlayer("P1", 101)
	h.require("Client/Avatars").ready(101)
	h.step(1 / 30, 8)
	local Films, Story = h.require("Client/Story/Films"), h.require("Shared/Config/Story")
	local film = Story.Films[id]
	local folder = h.env.Instance.new("Folder")
	folder.Parent = h.workspace
	local scene = Films.build(id, folder, Films.origin(id, false), false, { 101 }, { level = level, calm = calm })
	local parts, lamps, mists = 0, {}, {}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			table.insert(lamps, { light = d, low = 0, high = 0, up = false })
		elseif d:IsA("ParticleEmitter") then
			table.insert(mists, d)
		end
	end
	local most, pulses, peak = 0, {}, 0
	for step = 1, math.floor((film.title or film.black or film.time) * 30) - 1 do
		local T = step / 30
		scene.draw(Films.clock(film, T))
		Films.light(scene, Films.look(film, T))
		local on, shadows, air, name = 0, 0, 0, film.shots[1].name
		for i, shot in film.shots do
			if i > 1 and T >= film.shots[i - 1].to then
				name = shot.name
			end
		end
		for _, one in lamps do
			local b = if one.light.Enabled then one.light.Brightness else 0
			on += if b > 0.001 then 1 else 0
			shadows += if b > 0.001 and one.light.Shadows then 1 else 0
			peak = math.max(peak, b)
			local step2 = math.max(0.15, SWING * math.max(one.high, b))
			if one.up then
				one.high = math.max(one.high, b)
				if b < one.high - step2 then
					one.up, one.low = false, b
					if T - one.since < 1 and (#pulses == 0 or T - pulses[#pulses] > 0.1) then
						table.insert(pulses, T)
						if #pulses > PULSES and T - pulses[#pulses - PULSES] < 1 then
							bad(
								id,
								name,
								string.format("%d pulses of light in a second at %.1f%s", PULSES + 1, T, if calm then ", calm" else "")
							)
						end
					end
				end
			else
				one.low = math.min(one.low, b)
				if b > one.low + step2 then
					one.up, one.high, one.since = true, b, T
				end
			end
		end
		for _, m in mists do
			air += if m.Enabled then m.Rate * (m.Lifetime.Min + m.Lifetime.Max) / 2 else 0
		end
		if on > (LAMPS[id] or 8) or shadows > 1 then
			bad(id, name, string.format("%d lamps, %d with shadows", on, shadows))
		end
		if air > MIST[level] then
			bad(id, name, string.format("%d particles on %s", air, level))
		end
		most = math.max(most, on)
	end
	if parts > PARTS[level] then
		bad(id, level, parts .. " parts")
	end
	return parts, most, #pulses, peak
end

local Story = H.new({ side = "server", quiet = true }).require("Shared/Config/Story")
for id, film in Story.Films do
	if ONLY and ONLY ~= "all" and ONLY ~= id then
		continue
	end
	local last = 0
	for _, shot in film.shots do
		assert(shot.to > last and Story.Looks[shot.look], id .. " " .. shot.name)
		if math.min(shot.to, film.title or math.huge) - last > 4.2 then
			bad(id, shot.name, "too long")
		end
		last = shot.to
	end
	assert(math.abs(last - film.time) < 1e-6 and film.short + Story.Short <= film.time + 0.3, id .. ": times")
	assert(#film.lines <= (if id == "opening" then 9 else 7), id .. ": too many lines")
	local quiet = 0
	for _, line in film.lines do
		local n = select(2, string.gsub(line.text, "%S+", ""))
		if n > 8 or line.to - line.at < math.max(1.4, n * 0.23) - 1e-6 then
			bad(id, line.text, "words or time")
		end
		if line.at < quiet or line.to > (film.title or film.time) then
			bad(id, line.text, "two at once, or over the title")
		end
		quiet = line.to
	end
	assert(not film.title or film.time - film.title >= 1.1, id .. ": time for the title")
	for i, track in film.tracks or {} do -- one score at a time: the drone is gone before the attack
		local before = (film.tracks :: any)[i - 1]
		assert(not before or track.at > before.at, id .. ": tracks in order")
		assert(track.name ~= "FilmDrone" or not before or before.name == "Silence", id .. ": the drone comes out of silence")
		assert(not before or before.name ~= "FilmDrone" or track.name == "Silence", id .. ": the drone goes into silence")
		if before and before.name == "Silence" and i > 2 and track.name ~= "Silence" then
			assert(track.at - before.at >= 1.2 - 1e-6, id .. ": time to fade before " .. track.name)
		end
	end
	for i, sound in film.sounds do
		assert(i == 1 or sound.at >= film.sounds[i - 1].at, id .. ": sounds in order")
	end
	local parts, most, pulses, peak = weigh(id, "High", false)
	local _, _, soft, dim = weigh(id, "Low", true)
	print(string.format("  %s: %d parts, %d lamps at once, %d pulses of light, %d with reduced flashes", id, parts, most, pulses, soft))
	assert(dim <= peak and soft <= pulses, id .. ": calmer with reduced flashes")
	for _, who in PEOPLE do
		look(id, who, false)
	end
	if film.real then
		look(id, PEOPLE[1], true)
	end
end
table.sort(order)
for _, key in order do
	print(string.format("  %s (%d)", key, wrong[key]))
end
assert(#order == 0, #order .. " things a film editor would send back")
print("story: every shot on phone, tablet and computer")
