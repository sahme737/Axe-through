--!nocheck
-- How many sheets of light lie over each other: every one is a big see-through layer that a weak graphics chip fills again and again.
--   lune run tools/harness/weigh.luau layers [map ...]      at each level: the most sheets on one line of sight, from every nav point (all round) and in the views of Map.Spectate
-- A line ends at the wall of a room, unless it goes through an opening; furniture hides nothing here, so the real number is never higher. The aim is 8 at most (docs/TECH.md); tests/lighten.luau asks for it.
local PI = math.pi
local Layers = {}

function Layers.beams(root) -- { a, b, half widths, share } as plain numbers
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Beam") and d.Attachment0 and d.Attachment1 then
			local ok, on = pcall(function()
				return d.Enabled
			end)
			local a = (d.Attachment0.Parent.CFrame * d.Attachment0.CFrame).Position
			local b = (d.Attachment1.Parent.CFrame * d.Attachment1.CFrame).Position
			table.insert(out, { beam = d, on = not ok or on ~= false, a = a, b = b, w0 = d.Width0 / 2, w1 = d.Width1 / 2 })
		end
	end
	return out
end

-- The most sheets on one line from `eye`: `step` degrees between two lines, all round
function Layers.most(beams, eye, step, reach)
	local quads = {}
	for _, s in beams do
		if s.on then
			local along = s.b - s.a
			local long = along.Magnitude
			local u = along / long
			local side = u:Cross(eye - (s.a + s.b) / 2)
			if side.Magnitude > 0.01 then -- a sheet turns to the lens
				side = side.Unit
				local n = side:Cross(u)
				local from = s.a - eye
				table.insert(quads, { n.X, n.Y, n.Z, from:Dot(n), u.X, u.Y, u.Z, from:Dot(u), side.X, side.Y, side.Z, from:Dot(side), long, s.w0, s.w1 })
			end
		end
	end
	local most, where = 0, nil
	for pitch = -88, 88, step do
		local y, flat = math.sin(pitch * PI / 180), math.cos(pitch * PI / 180)
		for yaw = 0, 359, step / math.max(flat, 0.1) do
			local x, z = math.sin(yaw * PI / 180) * flat, math.cos(yaw * PI / 180) * flat
			local n, stop = 0, if reach then reach(eye, x, y, z) else 2000
			for _, q in quads do
				local down = x * q[1] + y * q[2] + z * q[3]
				local t = q[4] / down
				if t > 0.3 and t < stop then
					local k = (t * (x * q[5] + y * q[6] + z * q[7]) - q[8]) / q[13]
					if k > 0 and k < 0.98 and math.abs(t * (x * q[9] + y * q[10] + z * q[11]) - q[12]) < q[14] + (q[15] - q[14]) * k then
						n += 1
					end
				end
			end
			if n > most then
				most, where = n, { yaw, pitch }
			end
		end
	end
	return most, where
end

-- Where a shaft goes through water, a pane or a floor: Roblox draws one see-through thing before the other, and nothing of a beam behind the material Glass,
-- so what the eye can see of it stops there in a hard line. -> the worst such step in brightness (1/256 is one step of a screen) and where
function Layers.cuts(root, seen) -- seen(beam): is it one of ours
	local panes = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency > 0 and d.Transparency < 1 then
			local z = { d.Size.X, d.Size.Y, d.Size.Z }
			table.sort(z)
			if z[2] >= 6 or d.Name == "Water" then -- cups and drops hide a beam only where they are
				local cf = d.CFrame
				table.insert(panes, {
					name = d.Parent.Name .. "/" .. d.Name, p = cf.Position, x = cf.XVector, y = cf.YVector, z = cf.ZVector, half = d.Size / 2,
					much = if d.Material.Name == "Glass" then 1 else 1 - d.Transparency,
				})
			end
		end
	end
	local worst, where = 0, "nothing"
	local function through(a, b, light, beam) -- does the line a-b go into or out of a pane
		for _, q in panes do
			if light * q.much > worst then
				local u, v = a - q.p, b - q.p
				local lo, hi = 0, 1
				for _, axis in { { q.x, q.half.X }, { q.y, q.half.Y }, { q.z, q.half.Z } } do
					local s, e = u:Dot(axis[1]), v:Dot(axis[1])
					if math.abs(e - s) < 1e-6 then
						if math.abs(s) > axis[2] then
							hi = -1
						end
					else
						local m, n = (-axis[2] - s) / (e - s), (axis[2] - s) / (e - s)
						lo, hi = math.max(lo, math.min(m, n)), math.min(hi, math.max(m, n))
					end
				end
				if lo <= hi then
					worst, where = light * q.much, `{beam.Name} and {q.name} at {a:Lerp(b, lo)}`
				end
			end
		end
	end
	for _, s in Layers.beams(root) do
		if seen(s.beam) then
			local keys, line = s.beam.Transparency.Keypoints, s.b - s.a
			local one = line:Cross(if math.abs(line.Unit.Y) < 0.9 then Layers.up else Layers.right).Unit
			local two = line.Unit:Cross(one)
			local function light(k, side)
				local much = 0
				for i = 2, #keys do
					if k >= keys[i - 1].Time and k <= keys[i].Time then
						much = 1 - (keys[i - 1].Value + (keys[i].Value - keys[i - 1].Value) * (k - keys[i - 1].Time) / (keys[i].Time - keys[i - 1].Time))
					end
				end
				return much * math.max(1 - (k * 2 - 1) ^ 2, 0) ^ 2 * math.max(1 - side * side, 0) ^ 2 -- the picture: tools/blender/shaft.py
			end
			for turn = 0, 330, 30 do -- it turns to the lens: any way round is possible
				local out = one * math.cos(math.rad(turn)) + two * math.sin(math.rad(turn))
				for side = 0, 0.9, 0.15 do
					local was
					for i = 0, 24 do
						local k = i / 24
						local at = s.a + line * k + out * (side * (s.w0 + (s.w1 - s.w0) * k))
						if was then
							through(was, at, light(k - 0.5 / 24, side), s.beam)
						end
						was = at
					end
				end
			end
		end
	end
	return worst, where
end

-- Ran by itself, and by tests/lighten.luau
function Layers.map(H, map, step)
	local h = H.new({ side = "server", quiet = true })
	local Layout = h.require("Shared/Layout")
	Layout.use(map)
	local root = h.require("Server/Services/HouseBuilder").build()
	h.side = "client"
	if map == "House" then -- its sunbeams are the client's own
		h.require("Client/SunBeams").start(root, h.require("Shared/Config/Effects").Textures)
	end
	Layers.up, Layers.right = h.env.Vector3.new(0, 1, 0), h.env.Vector3.new(1, 0, 0)
	local cut, at = Layers.cuts(root, function(beam)
		return beam.Name == "Halo" or beam.Name:find("Shaft") ~= nil
	end)
	local beams = Layers.beams(root)
	local rooms, holes = {}, {}
	for _, r in Layout.Rooms do
		table.insert(rooms, { r.min.X, r.min.Y, r.min.Z, r.max.X, r.max.Y, r.max.Z })
	end
	for _, o in Layout.Openings do
		local lo, hi = o.position - o.size / 2, o.position + o.size / 2
		table.insert(holes, { lo.X, lo.Y, lo.Z, hi.X, hi.Y, hi.Z })
	end
	local function within(boxes, x, y, z, more)
		for _, b in boxes do
			if x > b[1] - more and y > b[2] - more and z > b[3] - more and x < b[4] + more and y < b[5] + more and z < b[6] + more then
				return b
			end
		end
		return nil
	end
	local function reach(eye, x, y, z) -- how far a line goes before a wall
		local far = 0
		for _ = 1, 4 do
			local room = within(rooms, eye.X + x * far, eye.Y + y * far, eye.Z + z * far, 0.5)
			if not room then
				return if far == 0 then 2000 else far
			end
			local out = math.min(
				if x > 0 then (room[4] - eye.X) / x elseif x < 0 then (room[1] - eye.X) / x else 2000,
				if y > 0 then (room[5] - eye.Y) / y elseif y < 0 then (room[2] - eye.Y) / y else 2000,
				if z > 0 then (room[6] - eye.Z) / z elseif z < 0 then (room[3] - eye.Z) / z else 2000
			)
			if not within(holes, eye.X + x * out, eye.Y + y * out, eye.Z + z * out, 1) then
				return out
			end
			far = out + 9 / math.max(math.abs(x), math.abs(z), 0.2) -- behind the wall
		end
		return far
	end
	local sun = h.require("Shared/Config/Moments").Sun.far
	local SoftLight = h.require("Shared/SoftLight")
	local out = {}
	for level, lit in h.require("Shared/Config/Effects").Quality.lighten.shafts do
		for _, s in beams do
			s.on = lit
		end
		local worst, from, way = -1, nil, nil
		local eyes = {}
		for _, v in Layout.Spectate do
			table.insert(eyes, v.cf.Position)
		end
		for _, p in Layout.Nav do
			table.insert(eyes, p.position)
		end
		for _, eye in eyes do
			for _, s in if map == "House" then beams else {} do
				s.on = lit and SoftLight.fade(s.beam, eye, sun) > 0.01
			end
			local n, where = Layers.most(beams, eye, step, reach)
			if n > worst then
				worst, from, way = n, eye, where
			end
		end
		out[level] = { most = worst, from = from, way = way, beams = #beams }
	end
	return out, cut, at
end

return Layers
