--!strict
-- Floors, walls, ceilings, windows and the dome of the museum, and the night outside.
local Layout = require(game:GetService("ReplicatedStorage").Shared.Maps.Museum)
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Bits = require(script.Parent.Bits)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local L, P = Kit.L, Bits.P
local FLAT, SOLID, QUIET = Bits.FLAT, Bits.SOLID, Bits.QUIET
local flat = Bits.flat

local CEILING = flat(112, 112, 110)

local Frame = {}

local function holesAt(x: number): { { number } }
	local list = {}
	for _, o in Layout.Openings do
		if o.position.X == x then
			local p, s = o.position, o.size
			table.insert(list, { p.Z - s.Z / 2, math.max(0, p.Y - s.Y / 2), p.Z + s.Z / 2, p.Y + s.Y / 2 })
		end
	end
	return list
end

-- the hall --------------------------------------------------------------------------------------------------------
local function hallFloor(k: Kit)
	k:span(-168, -6, -133, 168, 0, 133, P.floorDark, QUIET)
	-- chequered field, every stone a little different, with a green border and brass lines
	local rng = k.rng
	for i = -6, 5 do
		for j = -4, 4 do
			local x, z = i * 25 + 12.5, j * 25
			if (i + j) % 2 == 0 and v3(x, 0, z):Dot(v3(x, 0, z)) > 58 * 58 then
				k:box(v3(24.6, 0.1, 24.6), v3(x, 0.05, z), Kit.shade(P.floor, rng:NextNumber(0.94, 1.06)), FLAT)
			end
		end
	end
	for _, s in { -1, 1 } do
		k:span(-160, 0, s * 114, 160, 0.14, s * 119, P.floorGreen, FLAT)
		k:span(s * 151, 0, -114, s * 156, 0.14, 114, P.floorGreen, FLAT)
		k:span(-150, 0, s * 113, 150, 0.16, s * 113.5, P.brass, FLAT)
		k:span(s * 150, 0, -113, s * 150.5, 0.16, 113, P.brass, FLAT)
	end
	-- the great compass under the dome; Rexy sleeps in its middle
	for i, r in { { 64, P.floorGreen }, { 60, P.floor }, { 48, P.brass }, { 47, P.floorDark }, { 31, P.brass }, { 30, P.floor } } do
		k:cyl(v3(0, 0.02 * i, 0), r[1] :: number, 0.12, r[2] :: Look, FLAT)
	end
	for i = 0, 7 do
		local long = i % 2 == 0
		local a = i * math.pi / 4
		local at = CFrame.new(0, 0.3 + (if long then 0.04 else 0), 0) * CFrame.Angles(0, a, 0)
		for _, s in { -1, 1 } do -- each point has a light and a dark half
			k:wedge(
				v3(0.1, if long then 11 else 8, if long then 42 else 32),
				at * CFrame.new(s * (if long then 5.5 else 4), 0, if long then 22 else 17) * CFrame.Angles(0, math.pi, s * math.pi / 2),
				if s == 1 then P.bronze else P.floorGreen,
				FLAT
			)
		end
	end
end

-- The moon comes in through the dome: long shafts in the dust and the dome's own bars drawn on the marble. Lights reach
-- only 60 studs, so the pool has its own lamps low in the air; the pattern on the floor shows it on every phone.
local BLUE = rgb(158, 190, 255)
local function moonlight(k: Kit)
	local g = k:group("Moonlight")
	local mid = v3(0, 0, 32)
	local pane: Look = { c = rgb(150, 184, 255), m = Enum.Material.Neon, t = 0.9 }
	local N = 16
	for ring, r in { { 9, 24 }, { 26, 43 }, { 45, 58 } } do
		for i = 0, N - 1 do
			local a = (i + 0.5) * 2 * math.pi / N
			local m = (r[1] + r[2]) / 2
			g:box(
				v3(2 * m * math.tan(math.pi / N) * 0.86, 0.1, r[2] - r[1]),
				CFrame.new(mid + v3(0, 0.44, 0)) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, m),
				{ c = pane.c, m = pane.m, t = 0.88 + ring * 0.02 },
				FLAT
			)
		end
	end
	for _, p in { v3(-34, 58, 14), v3(34, 58, 14), v3(0, 124, 0) } do
		local eye = g:box(v3(1, 1, 1), p, Bits.CLEAR, { shadow = false, name = "MoonLamp" })
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 104
		light.Range = 60
		light.Brightness = if p.Y < 100 then 4 else 3
		light.Color = BLUE
		light.Shadows = p.X < 0
		light.Parent = eye
	end
	-- shafts of light in the dust
	local from = g:box(v3(1, 1, 1), v3(0, 150, -34), Bits.CLEAR, { shadow = false, name = "ShaftTop" })
	local to = g:box(v3(1, 1, 1), v3(0, 0.6, 32), Bits.CLEAR, { shadow = false, name = "ShaftFoot" })
	for i, x in { -30, -9, 12, 33 } do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.CFrame, a1.CFrame = CFrame.new(x, 0, (i % 2) * 12), CFrame.new(x * 1.1, 0, (i % 2) * 14 - 6)
		a0.Parent, a1.Parent = from, to
		local b = Instance.new("Beam")
		b.Name = "MoonShaft"
		b.Attachment0, b.Attachment1 = a0, a1
		b.Width0, b.Width1 = 11 + i % 3 * 3, 17 + i % 3 * 4
		b.FaceCamera = true
		b.Segments = 1
		b.LightEmission, b.LightInfluence = 1, 0
		b.Color = ColorSequence.new(BLUE)
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(1, 0.96) })
		b.Parent = from
	end
end

local function dome(k: Kit)
	local g = k:group("Dome")
	-- the square hole's corners, then the drum
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		g:box(v3(66, 6, 34), CFrame.new(math.sin(a) * 86, 131.1, math.cos(a) * 86) * CFrame.Angles(0, a, 0), CEILING, QUIET)
	end
	local N = 16
	for i = 0, N - 1 do
		local a = (i + 0.5) * 2 * math.pi / N
		local face = CFrame.Angles(0, a, 0)
		g:box(v3(30, 7, 9), face * CFrame.new(0, 130, 73.4), P.stoneLight, QUIET)
		g:box(v3(28, 1.4, 11), face * CFrame.new(0, 126.8, 73), P.bronze, FLAT)
		g:box(v3(3, 5, 1), face * CFrame.new(0, 130.4, 68.6), P.stoneDark, FLAT) -- plain corbels
	end
	local rings = { { 70, 131 }, { 61, 143 }, { 42, 153 }, { 13, 159 } }
	local function at(ring: { number }, i: number): Vector3
		local a = i * 2 * math.pi / N
		return v3(math.sin(a) * ring[1], ring[2], math.cos(a) * ring[1])
	end
	local iron = P.iron
	for r = 1, 3 do
		local lo, hi = rings[r], rings[r + 1]
		for i = 0, N - 1 do
			g:rod(at(lo, i), at(hi, i), if i % 4 == 0 then 1 else 0.6, iron, FLAT)
			local a, b = (at(lo, i) + at(lo, i + 1)) / 2, (at(hi, i) + at(hi, i + 1)) / 2
			g:bar(a, b, (at(lo, i) - at(lo, i + 1)).Magnitude + 1, 0.4, P.glass, { q = true, shadow = false, name = "DomeGlass" })
			if r > 1 then
				g:rod(at(lo, i), at(lo, i + 1), 0.7, iron, FLAT)
			end
		end
	end
	g:cyl(v3(0, 158.4, 0), 13.4, 1.6, P.iron, QUIET)
	g:cyl(v3(0, 157.6, 0), 6, 1, P.bronze, FLAT)
	moonlight(k)
end

-- Stone ribs with sunk coffers between them.
local function hallCeiling(k: Kit)
	k:span(-168, 128, -133, 168, 134, -70, CEILING, SOLID)
	k:span(-168, 128, 70, 168, 134, 133, CEILING, SOLID)
	for _, s in { -1, 1 } do
		k:span(s * 70, 128, -70, s * 168, 134, 70, CEILING, SOLID)
	end
	local g = k:group("Boards")
	for i = -4, 4 do
		local x = i * 36
		for _, s in { -1, 1 } do
			local inner = if math.abs(x) < 70 then 80 else 0
			if inner > 0 or s == 1 then
				g:span(x - 1.6, 124.6, if inner > 0 then s * inner else -125, x + 1.6, 128, s * 125, P.stoneDark, FLAT)
			end
		end
	end
	for _, z in { -112, -78, -38, 0, 38, 78, 112 } do
		if math.abs(z) > 79 then
			g:span(-160, 125.4, z - 1.2, 160, 128, z + 1.2, P.stoneDark, FLAT)
		else
			for _, s in { -1, 1 } do
				g:span(s * 80, 125.4, z - 1.2, s * 160, 128, z + 1.2, P.stoneDark, FLAT)
			end
		end
	end
	-- coffers: three quiet steps and one brass rose
	local deep, step = flat(52, 72, 74), flat(74, 92, 90)
	for i = -4, 3 do
		for _, z in { -118, -95, -58, -19, 19, 58, 95, 118 } do
			local x = i * 36 + 18
			if math.abs(z) < 90 and math.abs(x) < 82 then
				continue
			end
			local d = if math.abs(z) > 110 then 9 elseif math.abs(z) > 90 then 28 else 32
			g:box(v3(31, 0.3, d + 1.6), v3(x, 127.8, z), step, FLAT)
			g:box(v3(25, 0.3, d - 4), v3(x, 127.6, z), deep, FLAT)
			if d > 10 then
				g:cyl(v3(x, 126.9, z), 2.6, 0.6, P.bronze, FLAT)
			end
		end
	end
end

-- A tall round-headed window in the pen's wall plane: posts, bars, solid pane.
local function window(k: Kit, x: number, y0: number, w: number, h: number)
	local iron = P.iron
	k:span(x - w / 2, y0, -4.6, x + w / 2, y0 + h, -4, P.glass, { q = true, shadow = false, name = "Glass" })
	for i = 1, 3 do
		k:span(x - w / 2 + w * i / 4 - 0.6, y0, -4.4, x - w / 2 + w * i / 4 + 0.6, y0 + h, -3.2, iron, FLAT)
	end
	for i = 1, 3 do
		k:span(x - w / 2, y0 + h * i / 4 - 0.4, -5.7, x + w / 2, y0 + h * i / 4 + 0.4, -3.4, iron, FLAT)
	end
	k:span(x - w / 2 - 3, y0 - 2.4, -5, x + w / 2 + 3, y0 + 0.1, 3, P.stoneLight, FLAT)
	for _, s in { -1, 1 } do
		k:span(x + s * (w / 2 - 0.1), y0, -5, x + s * (w / 2 + 3.4), y0 + h * 0.72, 1.4, P.stoneLight, FLAT)
	end
	Bits.arch(k, x, w, y0 + h, -5, 0, P.stone, P.stoneLight, w * 0.4)
end

-- Blue-grey courses, string mouldings, dark skirting and shallow pilasters along the pen's wall from x0 to x1.
local function courses(k: Kit, x0: number, x1: number, gaps: { { number } })
	-- gaps: { x0, y0, x1, y1 } that must stay free
	local function strip(y: number, h: number, out: number, look: Look)
		local cuts: { { number } } = {}
		for _, g in gaps do
			if g[2] < y + h and g[4] > y then
				table.insert(cuts, g)
			end
		end
		table.sort(cuts, function(a: { number }, b: { number })
			return a[1] < b[1]
		end)
		local x = x0
		for _, g in cuts do
			if g[1] - x > 1 then
				k:span(x, y, 0, g[1], y + h, out, look, FLAT)
			end
			x = math.max(x, g[3])
		end
		if x1 - x > 1 then
			k:span(x, y, 0, x1, y + h, out, look, FLAT)
		end
	end
	strip(0, 11, 0.8, P.marbleGreen)
	strip(11, 1.6, 1.6, P.stoneLight)
	strip(12.6, 0.8, 1.2, P.brass)
	strip(56, 2.6, 1.8, P.stoneLight)
	strip(105, 2, 1.6, P.stoneLight)
	strip(107, 12, 0.6, P.stoneDark)
	strip(119, 6, 1.6, P.stoneLight)
	-- frieze: carved shields and roses, the stone's own colour
	local n = math.floor((x1 - x0) / 13)
	for i = 0, n - 1 do
		local x = x0 + (x1 - x0) * (i + 0.5) / n
		local free = true
		for _, g in gaps do
			free = free and not (g[1] < x + 6 and g[3] > x - 6 and g[4] > 107)
		end
		if free then
			if i % 2 == 0 then
				k:rod(v3(x, 113, 0.6), v3(x, 113, 1.1), 3.8, P.stone, FLAT)
				k:rod(v3(x, 113, 1.1), v3(x, 113, 1.5), 1.6, P.stoneLight, FLAT)
			else
				for j = -1, 1 do
					k:span(x + j * 2.6 - 0.8, 108.4, 0.6, x + j * 2.6 + 0.8, 117.6, 1.2, P.stone, FLAT)
				end
			end
		end
	end
end

-- Flat column on the wall from y0 to y1.
local function pilaster(k: Kit, x: number, y0: number, y1: number)
	k:span(x - 4, y0, 0, x + 4, y0 + 6, 2.4, P.stoneDark, FLAT)
	k:span(x - 3, y0 + 6, 0, x + 3, y1 - 5, 1.7, P.stoneLight, FLAT)
	k:span(x - 1.6, y0 + 9, 1.7, x + 1.6, y1 - 8, 1.95, P.stone, FLAT)
	k:span(x - 4, y1 - 5, 0, x + 4, y1, 2.8, P.stoneLight, FLAT)
	k:rod(v3(x - 4, y1 - 3, 2.6), v3(x - 4, y1 - 3, 3.4), 1.5, P.gold, FLAT)
	k:rod(v3(x + 4, y1 - 3, 2.6), v3(x + 4, y1 - 3, 3.4), 1.5, P.gold, FLAT)
end

-- Exhibition banner: heavy dark cloth in soft folds on a bronze pole, gold letters.
local function banner(k: Kit, x: number, top: number, look: Look, title: string, small: string)
	local g = k:group("Banner", v3(x, top, 2.6))
	g:rod(v3(-12, 0, 0), v3(12, 0, 0), 0.5, P.bronze, FLAT)
	for _, s in { -1, 1 } do
		g:ball(v3(s * 12.4, 0, 0), 0.9, P.bronze, FLAT)
	end
	for i = 0, 6 do -- the folds
		g:span(-10.5 + i * 3, -52, -0.9 + i % 2 * 0.5, -7.4 + i * 3, -0.4, 0.1 + i % 2 * 0.5, Kit.shade(look, 0.9 + i % 2 * 0.16), FLAT)
	end
	g:span(-10.6, -54, -1, 10.6, -51.6, 0.8, P.bronze, FLAT)
	Bits.sign(g, v3(0, -17, 0.8), 18, 9, title, look, rgb(236, 206, 138), Enum.Font.Bodoni)
	g:span(-6, -24, 0.7, 6, -23.6, 1, P.brass, FLAT)
	Bits.sign(g, v3(0, -28.4, 0.8), 18, 5, small, look, rgb(214, 206, 188), Enum.Font.Garamond)
end

local function hallWalls(k: Kit)
	-- ends
	k:wall(-168, 168, 0, 128, -133, -125, { { -27, 74, 27, 122 } }, P.stone, SOLID)
	k:wall(-168, 168, 0, 128, 125, 133, { { -82, 68, -46, 116 }, { -20, 64, 20, 120 }, { 46, 68, 82, 116 } }, P.stone, SOLID)
	local n = Bits.facing(k, v3(0, 0, -125), Vector3.zAxis)
	window(n, 0, 74, 54, 48)
	courses(n, -160, 160, { { -32, 70, 32, 126 }, { -20, 0, 20, 34 } })
	for _, x in { -138, -72, -42, 42, 72, 138 } do
		pilaster(n, x, 60.2, 119)
	end
	local s = Bits.facing(k, v3(0, 0, 125), -Vector3.zAxis)
	window(s, -64, 68, 36, 48)
	window(s, 0, 64, 40, 56)
	window(s, 64, 68, 36, 48)
	courses(s, -160, 160, { { -86, 64, -42, 122 }, { -24, 0, 24, 124 }, { 42, 64, 86, 122 }, { -48, 52, 48, 62 } })
	for _, x in { -148, -104, -33, 33, 104, 148 } do
		pilaster(s, x, if math.abs(x) < 40 then 50.2 else 0, 119)
	end
	banner(s, -126, 100, P.hanging, "OCEANS", "GIANTS OF THE DEEP")
	banner(s, 126, 100, P.spaceDark, "BEYOND", "THE PLANETS ROOM")
	-- sides, shared with the rooms next door
	for _, side in { -1, 1 } do
		local holes = holesAt(side * 164)
		Bits.wallX(k, side * 164 - 4, side * 164 + 4, -125, 125, 0, 128, holes, P.stone, SOLID)
		local w = Bits.facing(k, v3(side * 160, 0, 0), v3(-side, 0, 0))
		-- the pen's x runs along z, towards -side
		local gaps = {}
		for _, h in holes do
			local a, b = h[1] * side, h[3] * side
			table.insert(gaps, { math.min(a, b) - 4, h[2], math.max(a, b) + 4, h[4] + 5 })
		end
		if side == 1 then
			table.insert(gaps, { 18, 0, 84, 104 }) -- the temple front
		end
		courses(w, -125, 125, gaps)
		pilaster(w, if side == 1 then 14 else -14, 0, 119)
		if side == -1 then
			pilaster(w, 34, 60.2, 119)
		end
		if side == 1 then
			banner(w, -10, 104, P.hanging, "THE EGG", "ONE NIGHT ONLY")
		else
			banner(w, 10, 104, P.hanging, "ICE AGE", "THE LAST GIANTS")
		end
	end
end

local function hallArches(k: Kit)
	local w = Bits.facing(k, v3(-160, 0, 0), Vector3.xAxis) -- x = -z
	Bits.arch(w, -50, 56, 84, -8, 0, P.stone, P.band, 20)
	for _, s in { -1, 1 } do
		w:span(-50 + s * 28, 0, 0, -50 + s * 33, 64, 2.4, P.stoneLight, FLAT)
		w:cyl(v3(-50 + s * 30.5, 4, 2), 2, 56, P.band, FLAT)
		w:cyl(v3(-50 + s * 30.5, 60, 2), 3, 4, P.gold, FLAT)
	end
	Bits.arch(w, 70, 44, 106, -8, 0, P.stone, P.stoneLight, 12)
	local e = Bits.facing(k, v3(160, 0, 0), -Vector3.xAxis) -- x = z
	Bits.arch(e, -70, 44, 106, -8, 0, P.stone, P.stoneLight, 12)
	-- signs over the upper doors, readable at speed
	Bits.board(w, v3(70, 111, 2), 30, 5, "PLANETS")
	Bits.board(w, v3(-50, 91.4, 2.6), 36, 6, "PLANETS")
	Bits.board(e, v3(-70, 111, 2), 30, 5, "EGYPT")
	-- somebody broke through the wall under the balcony; the sand gives it away
	for i, b in
		{ { -13.6, 7, 5 }, { -14, 21, 6 }, { -11, 28.6, 6 }, { -2, 30, 7 }, { 7, 29.4, 5 }, { 13.6, 25, 6 }, { 14, 12, 6 }, { 13.4, 2, 5 } }
	do
		e:box(
			v3(b[3], 4, 2.4),
			CFrame.new(-40 + b[1], b[2], 0.4) * CFrame.Angles(0, 0, i * 1.7),
			Kit.shade(P.stoneDark, 0.9 + i % 3 * 0.1),
			FLAT
		)
	end
	for i, d in { { 0, 9, 26 }, { 6, 15, 16 }, { -8, 13, 12 } } do
		k:cyl(v3(160 - d[2] * 0.7, 0, -40 + d[1]), d[3] / 2, 0.5 + i * 0.12, P.sand, FLAT)
	end
end

-- Planets, mummies, shop: boxes with their own walls --------------------------------------------------------------
local function planetsShell(k: Kit)
	k:span(-346, -6, -108, -168, 0, 108, P.spaceDark, QUIET)
	k:span(-346, 120, -108, -164, 126, 108, P.spaceDark, SOLID)
	k:span(-346, 0, -108, -338, 120, 108, P.space, SOLID)
	for _, s in { -1, 1 } do
		k:span(-346, 0, s * 100, -168, 120, s * 108, P.space, SOLID)
	end
	Bits.wallX(k, -169, -168, -100, 100, 0, 120, holesAt(-164), P.space, FLAT)
end
local function egyptShell(k: Kit)
	k:span(168, -6, -108, 336, 0, 108, P.sandstoneDark, QUIET)
	k:span(164, 112, -108, 332, 118, 108, P.sandstoneDark, SOLID)
	for _, s in { -1, 1 } do
		k:span(168, 0, s * 100, 336, 112, s * 108, P.tomb, SOLID)
	end
	Bits.wallX(k, 168, 169, -100, 100, 0, 112, holesAt(164), P.tomb, FLAT)
	Bits.wallX(k, 328, 336, -108, 108, 0, 118, holesAt(332), P.tomb, SOLID)
end
local function shopShell(k: Kit)
	local wall: Look = { c = rgb(104, 124, 112), m = Enum.Material.Plaster }
	k:span(336, -6, -88, 454, 0, 88, L.oakDark, QUIET)
	k:span(332, 100, -88, 454, 106, 88, CEILING, SOLID)
	for _, s in { -1, 1 } do
		k:span(336, 0, s * 80, 454, 100, s * 88, wall, SOLID)
	end
	Bits.wallX(k, 336, 337, -80, 80, 0, 100, holesAt(332), wall, FLAT)
	-- the shop window, rain on the street behind it
	Bits.wallX(k, 446, 454, -80, 80, 0, 100, { { -58, 26, -4, 82 }, { 4, 26, 58, 82 } }, wall, SOLID)
	for _, z in { -31, 31 } do
		k:span(449, 26, z - 27, 449.6, 82, z + 27, P.glass, { q = true, shadow = false, name = "Glass" })
		k:span(448, 26, z - 0.7, 450, 82, z + 0.7, P.bronze, FLAT)
		k:span(448, 62, z - 27, 450, 63.4, z + 27, P.bronze, FLAT)
		k:span(441, 24.4, z - 29, 447, 26, z + 29, P.bronze, FLAT)
	end
end

-- The night: a very big moon over the dome, roofs with a few lit windows, a street lamp.
local function outside(k: Kit)
	local g = k:group("Moon", CFrame.new(-8, 222, -190) * CFrame.Angles(0.7, 0.2, 0))
	g:ball(v3(0, 0, 0), 38, { c = rgb(206, 216, 232), m = Enum.Material.Neon }, FLAT)
	-- the grey seas, in soft overlapping patches
	for i, c in
		{
			{ -13, 13, 11 },
			{ -4, 18, 8 },
			{ -20, 3, 8 },
			{ -12, -2, 9 },
			{ 8, 14, 8 },
			{ 14, 6, 7 },
			{ 19, 13, 4 },
			{ 4, 3, 5 },
			{ -9, -13, 6 },
			{ -17, -9, 5 },
			{ 11, -20, 2 },
			{ 22, -6, 3 },
		}
	do
		local d = v3(c[1], c[2], math.sqrt(38 ^ 2 - c[1] ^ 2 - c[2] ^ 2)).Unit
		g:rod(d * (37.9 - c[3] ^ 2 / 76), d * (38.02 + i * 0.015), c[3], { c = rgb(166, 178, 200), m = Enum.Material.Neon }, FLAT)
	end
	g:ball(v3(0, 0, -2), 44, { c = rgb(150, 180, 240), m = Enum.Material.Neon, t = 0.93 }, FLAT)
	local rng = k.rng
	local wallLook, roof = flat(44, 52, 78), flat(34, 40, 62)
	local glow: Look = { c = rgb(255, 206, 120), m = Enum.Material.Neon }
	local function row(cf: CFrame, count: number, step: number)
		local pen = k:at(cf)
		for i = 1, count do
			local x, h = (i - (count + 1) / 2) * step + rng:NextNumber(-4, 4), rng:NextNumber(40, 92)
			local w = step * rng:NextNumber(0.72, 0.98)
			pen:span(x - w / 2, -20, -24, x + w / 2, h, 0, Kit.shade(wallLook, rng:NextNumber(0.9, 1.15)), FLAT)
			pen:wedge(v3(24, w * 0.5, w / 2), CFrame.new(x - w / 4, h + w * 0.25, -12) * CFrame.Angles(0, math.pi / 2, 0), roof, FLAT)
			pen:wedge(v3(24, w * 0.5, w / 2), CFrame.new(x + w / 4, h + w * 0.25, -12) * CFrame.Angles(0, -math.pi / 2, 0), roof, FLAT)
			for _ = 1, 2 do
				local wx, wy = x + rng:NextNumber(-w * 0.35, w * 0.35), rng:NextNumber(h * 0.35, h * 0.9)
				pen:box(v3(4, 6, 0.4), v3(wx, wy, 0.2), glow, FLAT)
			end
		end
	end
	row(CFrame.new(0, 40, -250), 6, 44)
	row(CFrame.new(0, 28, 250) * CFrame.Angles(0, math.pi, 0), 7, 46)
	row(CFrame.new(560, -8, 0) * CFrame.Angles(0, -math.pi / 2, 0), 5, 44)
end

function Frame.build(shell: Kit, out: Kit)
	hallFloor(shell)
	hallWalls(shell)
	hallArches(shell)
	hallCeiling(shell)
	dome(shell)
	planetsShell(shell)
	egyptShell(shell)
	shopShell(shell)
	outside(out)
end

return Frame
