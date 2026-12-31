--!strict
-- The planets room: a great brass orrery, a moon landing, a rocket, a coin funnel, and the telescope that goes through the wall.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Bits = require(script.Parent.Bits)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L, P = Kit.L, Bits.P
local FLAT, SOLID, QUIET = Bits.FLAT, Bits.SOLID, Bits.QUIET
local flat = Bits.flat
local star: Look = { c = rgb(222, 230, 255), m = M.Neon }
local CHALK = flat(140, 150, 180)

local Planets = {}

local SUN = v3(-253, 68, 0)

-- Patches on a globe: seas, dust, cloud. Flat eggs that hug the ball; `lat` keeps them between two latitudes.
local function skin(g: Kit, r: number, count: number, size: number, looks: { Look }, lat0: number, lat1: number, stretch: number?)
	local rng = g.rng
	for i = 1, count do
		local lat, lon = rad(rng:NextNumber(lat0, lat1)), rng:NextNumber(0, math.pi * 2)
		local w = size * rng:NextNumber(0.6, 1.3)
		local wide = w * (stretch or rng:NextNumber(0.8, 1.6))
		local sink = math.min((wide / 2) ^ 2 / (2 * r), r * 0.3)
		g:egg(
			v3(wide, w, math.max(0.5, sink * 2.2 + 0.24)),
			CFrame.Angles(0, lon, 0)
				* CFrame.Angles(-lat, 0, 0)
				* CFrame.new(0, 0, r - sink)
				* CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)),
			looks[i % #looks + 1],
			FLAT
		)
	end
end

-- Cloud belts: thin discs that stand a hair out of the ball. belts = { { from, to, r, g, b }, ... } in parts of the radius
local function belts(g: Kit, r: number, list: { { number } })
	for _, b in list do
		local mid = (b[1] + b[2]) / 2
		local steps = math.max(1, math.round((b[2] - b[1]) / 0.09))
		for i = 0, steps - 1 do
			local y0 = b[1] + (b[2] - b[1]) * i / steps
			local y1 = b[1] + (b[2] - b[1]) * (i + 1) / steps
			local widest = if mid > 0 then y0 else y1
			g:cyl(
				v3(0, y0 * r, 0),
				r * math.sqrt(math.max(0, 1 - widest * widest)) + 0.05,
				(y1 - y0) * r,
				flat(b[3], b[4], b[5], 0.03),
				FLAT
			)
		end
	end
end

local function gear(k: Kit, at: Vector3, r: number, thick: number, look: Look)
	k:cyl(at, r, thick, look, FLAT)
	k:cyl(at - v3(0, 0.3, 0), r * 0.4, thick + 0.6, P.bronze, FLAT)
	local n = math.round(r * 1.8)
	for i = 0, n - 1 do
		k:box(
			v3(1, thick, 1.2),
			CFrame.new(at + v3(0, thick / 2, 0)) * CFrame.Angles(0, i * 2 * math.pi / n, 0) * CFrame.new(0, 0, r + 0.4),
			look,
			FLAT
		)
	end
end

local function orrery(root: Kit)
	local k = root:group("Orrery")
	-- the works: a bronze column, gears, and one arm for every planet
	k:rod(SUN, v3(SUN.X, 120, SUN.Z), 1.4, P.bronze, FLAT)
	k:lathe(v3(SUN.X, 112, SUN.Z), { { 3, 2 }, { 5, 2 }, { 8, 2 }, { 11, 2 } }, P.bronze, FLAT)
	gear(k, v3(SUN.X, 107, SUN.Z), 9, 1.2, P.brass)
	gear(k, v3(SUN.X + 13.6, 107, SUN.Z), 4, 1.2, P.bronze)
	gear(k, v3(SUN.X, 101, SUN.Z), 6.4, 1.2, P.bronze)
	gear(k, v3(SUN.X - 6, 101, SUN.Z + 9), 4, 1.2, P.brass)
	k:rod(v3(SUN.X + 13.6, 101, SUN.Z), v3(SUN.X + 13.6, 116, SUN.Z), 0.5, P.brass, FLAT)
	k:rod(v3(SUN.X - 6, 99, SUN.Z + 9), v3(SUN.X - 6, 116, SUN.Z + 9), 0.5, P.brass, FLAT)
	local arms = 0
	local function hang(at: Vector3, r: number, name: string): Kit
		arms += 1
		local high = 99 - arms * 1.5
		local out = v3(at.X, high, at.Z)
		local hub = v3(SUN.X, high, SUN.Z)
		k:cyl(hub - v3(0, 0.6, 0), 2.6 - arms * 0.08, 1.2, P.brass, FLAT)
		k:rod(hub - (out - hub).Unit * 7, out, 0.5, P.brass, FLAT)
		k:egg(v3(3, 3, 3), hub - (out - hub).Unit * 7, P.bronze, FLAT) -- counterweight
		k:ball(out, 0.9, P.bronze, FLAT)
		k:rod(out, at + v3(0, r - 0.3, 0), 0.32, P.brass, FLAT)
		k:cyl(at + v3(0, r - 0.4, 0), 1, 1, P.brass, FLAT)
		return k:group(name, CFrame.new(at) * CFrame.Angles(0.12 * (arms % 3), arms, 0))
	end
	-- the sun: a lamp in a brass cage
	local s = k:group("Sun", CFrame.new(SUN))
	s:ball(v3(0, 0, 0), 9.6, { c = rgb(255, 178, 88), m = M.Neon }, { q = true, shadow = false })
	s:ball(v3(0, 0, 0), 11.6, { c = rgb(255, 190, 110), m = M.Neon, t = 0.86 }, FLAT)
	for i = 0, 3 do
		s:hoop(CFrame.Angles(0, i * math.pi / 4, 0), 12.6, 0.7, 18, P.brass, FLAT)
	end
	s:hoop(CFrame.Angles(math.pi / 2, 0, 0), 12.9, 1.5, 18, P.brass, FLAT)
	for _, y in { -7, 7 } do
		s:hoop(CFrame.new(0, y, 0) * CFrame.Angles(math.pi / 2, 0, 0), 10.6, 0.6, 14, P.brass, FLAT)
	end
	s:lathe(v3(0, -16, 0), { { 0.8, 1.4 }, { 1.8, 1 }, { 3, 1.4 } }, P.bronze, FLAT)
	local glow = s:box(v3(1, 1, 1), v3(0, 0, 0), Bits.CLEAR, FLAT)
	s:lamp(glow, 60, 2.4, rgb(255, 196, 120))
	for i, r in { 25, 43, 56, 72 } do
		k:hoop(CFrame.new(SUN) * CFrame.Angles(math.pi / 2, 0, 0), r, 0.42, 20 + i * 3, P.brass, FLAT)
	end

	local mercury = hang(v3(-240, 66, 21), 3.6, "Mercury")
	mercury:ball(v3(0, 0, 0), 3.6, { c = rgb(142, 130, 120), m = M.Slate }, QUIET)
	skin(mercury, 3.6, 9, 1.4, { flat(112, 102, 94), flat(160, 148, 136) }, -70, 70, 1)

	local venus = hang(v3(-272, 62, -38), 6.8, "Venus")
	venus:ball(v3(0, 0, 0), 6.8, flat(196, 158, 104, 0.04), QUIET)
	skin(venus, 6.8, 10, 1.9, { flat(214, 184, 134), flat(176, 134, 84), flat(204, 170, 118) }, -65, 65, 3.4)

	local earth = hang(v3(-289, 68, 40), 9.4, "Earth")
	earth:ball(v3(0, 0, 0), 9.4, flat(30, 66, 112, 0.14), QUIET)
	local land = { flat(74, 98, 58), flat(98, 108, 66), flat(140, 122, 82), flat(60, 86, 54) }
	for _, c in
		{ { 10, 38, 6 }, { 62, 8, 6 }, { 74, -22, 4 }, { 150, 44, 8 }, { 176, 24, 5 }, { 226, -24, 4 }, { 280, 36, 5 }, { 306, -14, 5 } }
	do
		local plate = earth:at(CFrame.Angles(0, rad(c[1]), 0) * CFrame.Angles(rad(-c[2]), 0, 0))
		local rng = earth.rng
		for i = 1, c[3] do -- a continent is many small lands
			local w = rng:NextNumber(2.6, 5)
			plate:egg(
				v3(w * 1.3, w, 0.8 + w * w / 40),
				CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.32, 0.32), 0)
					* CFrame.new(0, 0, 9.36 - w * w / 80)
					* CFrame.Angles(0, 0, i),
				land[i % 4 + 1],
				FLAT
			)
		end
	end
	skin(earth, 9.5, 13, 1.5, { { c = rgb(224, 230, 236), m = M.SmoothPlastic, t = 0.25 } :: Look }, -60, 60, 3.6)
	earth:egg(v3(10, 2.2, 10), v3(0, 8.4, 0), flat(214, 222, 228), FLAT)
	earth:egg(v3(8.6, 2, 8.6), v3(0, -8.6, 0), flat(214, 222, 228), FLAT)
	earth:rod(v3(0, 0, 0), v3(14, 3, -4), 0.28, P.brass, FLAT)
	earth:ball(v3(14, 3, -4), 2.5, { c = rgb(158, 158, 160), m = M.Slate }, FLAT)

	local mars = hang(v3(-228, 70, -48), 7.4, "Mars")
	mars:ball(v3(0, 0, 0), 7.4, { c = rgb(158, 84, 54), m = M.Sandstone }, QUIET)
	skin(mars, 7.4, 10, 3, { flat(122, 62, 44), flat(104, 58, 46), flat(178, 106, 70) }, -50, 45)
	mars:egg(v3(5.6, 1.3, 5.6), v3(0, 6.9, 0), flat(218, 210, 202), FLAT)

	local jupiter = hang(v3(-206, 62, 6), 11.6, "Jupiter")
	jupiter:ball(v3(0, 0, 0), 11.6, flat(170, 144, 116), QUIET)
	belts(jupiter, 11.6, {
		{ -0.92, -0.7, 128, 112, 98 },
		{ -0.7, -0.56, 176, 154, 126 },
		{ -0.56, -0.44, 140, 102, 78 },
		{ -0.44, -0.3, 200, 180, 150 },
		{ -0.3, -0.12, 148, 92, 64 },
		{ -0.12, 0.1, 212, 196, 168 },
		{ 0.1, 0.17, 176, 134, 98 },
		{ 0.17, 0.33, 140, 84, 60 },
		{ 0.33, 0.47, 198, 176, 144 },
		{ 0.47, 0.6, 156, 122, 96 },
		{ 0.6, 0.76, 180, 160, 134 },
		{ 0.76, 0.93, 126, 112, 100 },
	})
	for i = 0, 13 do -- festoons that break the belts' edges
		local a = i * 0.45 * 2
		local y = ({ -0.3, 0.1, 0.33, -0.12, -0.44 })[i % 5 + 1] * 11.6
		jupiter:egg(
			v3(4.4, 1, 0.7),
			CFrame.Angles(0, a, 0) * CFrame.new(0, y, math.sqrt(11.7 ^ 2 - y * y) - 0.14),
			flat(190 - i % 3 * 22, 160 - i % 3 * 26, 128 - i % 3 * 24),
			FLAT
		)
	end
	for i, q in { { 6.4, 3.8, 196, 152, 116 }, { 5, 2.9, 172, 82, 54 }, { 3.2, 1.7, 190, 102, 70 } } do
		jupiter:egg(
			v3(q[1], q[2], 0.9 + i * 0.1),
			CFrame.Angles(0, 1.1, 0) * CFrame.Angles(0.34, 0, 0) * CFrame.new(0, 0, 11.36),
			flat(q[3], q[4], q[5]),
			FLAT
		)
	end

	local saturn = hang(v3(-312, 74, -22), 9.2, "Saturn")
	saturn:ball(v3(0, 0, 0), 9.2, flat(184, 160, 112, 0.04), QUIET)
	belts(saturn, 9.2, {
		{ -0.8, -0.5, 150, 130, 94 },
		{ -0.5, -0.24, 176, 152, 108 },
		{ -0.24, 0.12, 206, 186, 140 },
		{ 0.12, 0.36, 180, 154, 106 },
		{ 0.36, 0.6, 160, 138, 98 },
		{ 0.6, 0.86, 134, 120, 96 },
	})
	local tilt = CFrame.Angles(0.42, 0, 0.3) * CFrame.Angles(math.pi / 2, 0, 0)
	for i, q in { { 12.8, 118 }, { 14.6, 176 }, { 16.2, 192 }, { 18.6, 148 } } do
		-- flat bands, not wires: every ring is a hoop of thin plates
		for j = 0, 21 do
			saturn:box(
				v3(2 * q[1] * math.tan(math.pi / 22) + 0.1, 1.6, 0.16),
				tilt * CFrame.Angles(0, 0, j * math.pi / 11) * CFrame.new(0, q[1], 0),
				flat(q[2], q[2] * 0.88, q[2] * 0.7, 0.04),
				if i == 1 then { shadow = false } else FLAT
			)
		end
	end

	local neptune = hang(v3(-256, 62, 66), 7, "Neptune")
	neptune:ball(v3(0, 0, 0), 7, flat(54, 78, 124, 0.06), QUIET)
	belts(neptune, 7, { { -0.5, -0.32, 46, 66, 108 }, { 0.2, 0.42, 66, 92, 138 }, { 0.62, 0.8, 48, 68, 110 } })
	skin(neptune, 7.05, 7, 0.7, { flat(176, 196, 222) }, -30, 40, 5)

	local uranus = hang(v3(-194, 74, -34), 6, "Uranus")
	uranus:ball(v3(0, 0, 0), 6, flat(132, 178, 184, 0.08), QUIET)
	belts(uranus, 6, { { -0.3, 0, 122, 168, 176 }, { 0.5, 0.8, 148, 190, 194 } })
	uranus:hoop(CFrame.Angles(0, 1.1, 0.2), 9.2, 0.22, 28, flat(170, 182, 188), FLAT)

	-- Pluto did not get an arm. He waits on a stool.
	local p = root:group("Pluto", CFrame.new(-182, 0, 92) * CFrame.Angles(0, rad(200), 0))
	for i = 0, 2 do
		local a = i * 2.1
		p:rod(v3(math.cos(a) * 3.4, 0, math.sin(a) * 3.4), v3(math.cos(a) * 1.8, 8, math.sin(a) * 1.8), 0.4, L.oakDark)
	end
	p:cyl(v3(0, 8, 0), 3, 0.9, L.oakDark)
	p:ball(v3(0, 11.4, 0), 2.6, { c = rgb(150, 136, 122), m = M.Slate })
	p:egg(v3(2.4, 2, 0.8), v3(0.4, 11.6, 2.3), flat(192, 178, 160), FLAT)
	Bits.plaque(p, CFrame.new(-7, 0, 2), 9, "PLUTO\nSTILL WAITING")
end

local function moon(root: Kit)
	local k = root:group("MoonLanding", v3(-290, 0, 24))
	local dust, dark = flat(150, 150, 154), flat(108, 108, 114)
	for i, b in { { 0, 0, 34 }, { -14, 20, 30 }, { 14, 16, 28 }, { -10, -14, 28 } } do
		k:cyl(v3(b[1], 0, b[2]), b[3], 0.7 + i * 0.03, P.moonrock, FLAT)
	end
	local rng = k.rng
	for _, c in
		{ { -22, 26, 8 }, { 18, 28, 6 }, { 24, 4, 5 }, { -24, -10, 6 }, { 0, 38, 5 }, { 28, 18, 3 }, { -30, 10, 3 }, { 10, 20, 2.4 } }
	do
		k:cyl(v3(c[1], 0.8, c[2]), c[3], 0.1, dark, FLAT)
		k:hoop(CFrame.new(c[1], 0.5, c[2]) * CFrame.Angles(math.pi / 2, 0, 0), c[3], 1.8, 14, { c = rgb(142, 142, 146), m = M.Slate }, FLAT)
	end
	for _ = 1, 16 do -- stones
		local a, r = rng:NextNumber(0, 6.3), rng:NextNumber(12, 33)
		local w = rng:NextNumber(0.6, 2.4)
		k:egg(
			v3(w * 1.3, w, w),
			CFrame.new(math.cos(a) * r, 0.9, math.sin(a) * r) * CFrame.Angles(a, r, 0),
			if w > 1.4 then dark else dust,
			FLAT
		)
	end
	-- the lander: eight sides of creased foil, the grey cabin above, four sprung legs
	local g = k:group("Lander", v3(-4, 0.8, -4))
	local foil: Look = { c = rgb(186, 136, 62), m = M.Foil, r = 0.14 }
	local black = flat(44, 44, 50, 0.04)
	g:cyl(v3(0, 8, 0), 11, 7, P.bronze, SOLID)
	for i = 0, 7 do
		local a = i * math.pi / 4
		local side = g:at(CFrame.Angles(0, a, 0))
		for row = 0, 2 do
			for c = -1, 1 do
				side:box(
					v3(3, 2.5, 0.5),
					CFrame.new(c * 2.9, 9.3 + row * 2.2, 10.5) * CFrame.Angles(rng:NextNumber(-0.16, 0.16), rng:NextNumber(-0.16, 0.16), 0),
					if i % 2 == 1 and row == 1 then black else Kit.shade(foil, rng:NextNumber(0.72, 1.2)),
					FLAT
				)
			end
		end
	end
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.78
		local e = v3(math.cos(a), 0, math.sin(a))
		local side = v3(-e.Z, 0, e.X)
		g:rod(e * 10 + v3(0, 13, 0), e * 17 + v3(0, 1, 0), 0.6, foil, FLAT)
		for _, q in { -1, 1 } do
			g:rod(e * 9.6 + side * q * 3.4 + v3(0, 9, 0), e * 15 + v3(0, 4.4, 0), 0.3, L.steel, FLAT)
		end
		g:cyl(e * 17, 3, 0.7, foil, FLAT)
	end
	g:lathe(v3(0, 3, 0), { { 4, 1.6 }, { 3.2, 1.6 }, { 2.2, 1.8 } }, P.iron, FLAT)
	local cabin = flat(150, 152, 156, 0.05)
	g:box(v3(13, 11, 11), v3(0, 20.6, -0.6), cabin, SOLID)
	for _, q in { -1, 1 } do
		g:box(v3(5, 9, 10), CFrame.new(q * 6.4, 20, 1) * CFrame.Angles(0, q * 0.7, 0), Kit.shade(cabin, 0.86), FLAT)
		g:box(v3(4.4, 7, 9), CFrame.new(q * 8, 20.4, -4.4) * CFrame.Angles(0, q * -0.5, 0), if q == 1 then black else foil, FLAT)
		g:wedge(v3(0.5, 3.4, 3.4), CFrame.new(q * 3.6, 23.6, 7) * CFrame.Angles(0, q * math.pi / 2, 0), black, FLAT)
		for _, w in { -1, 1 } do -- thrusters
			g:rod(v3(q * 9.6, 23, w * 5), v3(q * 11.4, 23, w * 5), 0.5, L.steel, FLAT)
			g:cyl(v3(q * 11.4, 23.4, w * 5), 0.7, 1.2, P.iron, FLAT)
			g:cyl(v3(q * 11.4, 21.4, w * 5), 0.7, 1.2, P.iron, FLAT)
		end
	end
	g:box(v3(5, 5.4, 3), v3(0, 18, 6), cabin, FLAT)
	g:box(v3(3.8, 4.2, 0.4), v3(0, 17.8, 7.6), black, FLAT)
	g:cyl(v3(0, 26, -1), 4, 2, Kit.shade(cabin, 0.8), FLAT)
	g:cyl(v3(0, 28, -1), 2.6, 0.8, black, FLAT)
	g:rod(v3(-4.4, 26, -3), v3(-5.4, 32, -3), 0.22, L.steel, FLAT)
	g:lathe(v3(-5.4, 32, -3), { { 0.8, 0.4 }, { 2, 0.4 }, { 3, 0.4 } }, cabin, FLAT)
	for i = 0, 6 do
		g:rod(v3(-1.8, 1.4 + i * 1.9, 12.6 - i * 0.5), v3(1.8, 1.4 + i * 1.9, 12.6 - i * 0.5), 0.2, L.steel, FLAT)
	end
	for _, x in { -1.8, 1.8 } do
		g:rod(v3(x, 0.6, 12.8), v3(x, 14, 9.4), 0.24, L.steel, FLAT)
	end
	-- the first one down: white suit, gold visor, the lander in it
	local m = k:group("Astronaut", CFrame.new(11, 0.8, 10) * CFrame.Angles(0, 0.7, 0))
	local suit, grey = flat(188, 190, 194), flat(128, 132, 138)
	for _, q in { -1, 1 } do
		m:rod(v3(q * 1.3, 0.8, 0), v3(q * 1.2, 5, 0), 1, suit, FLAT)
		m:box(v3(1.7, 1.1, 2.8), v3(q * 1.3, 0.5, 0.4), grey, FLAT)
		m:hoop(CFrame.new(q * 1.25, 3, 0) * CFrame.Angles(math.pi / 2, 0, 0), 0.98, 0.3, 8, grey, FLAT)
		m:rod(v3(q * 2.2, 8.8, 0), v3(q * 3, 6.4, 0.8), 0.8, suit, FLAT)
		m:ball(v3(q * 3, 6.4, 0.8), 0.82, suit, FLAT)
		m:rod(v3(q * 3, 6.4, 0.8), v3(q * 2.6, 5, 2.6), 0.7, suit, FLAT)
		m:ball(v3(q * 2.5, 4.8, 3), 0.7, grey, FLAT)
	end
	m:egg(v3(5, 6, 3.6), v3(0, 7, 0), suit)
	m:box(v3(2.2, 1.4, 0.8), v3(0, 7, 1.8), grey, FLAT)
	m:box(v3(4, 5.4, 1.9), v3(0, 8, -2.3), suit)
	m:ball(v3(0, 11.2, 0), 1.9, suit)
	m:egg(v3(3, 2.6, 2), v3(0, 11.3, 1.1), { c = rgb(196, 146, 62), m = M.Metal, r = 0.4 }, FLAT)
	-- a plain pennant on a wire
	k:rod(v3(20, 0.7, 0), v3(20, 17, 0), 0.22, L.steel, FLAT)
	k:rod(v3(20, 16.8, 0), v3(28, 16.8, 0), 0.16, L.steel, FLAT)
	for i = 0, 4 do
		k:box(
			v3(1.7, 5, 0.16),
			CFrame.new(20.9 + i * 1.6, 14.2, 0) * CFrame.Angles(0, (i % 2 - 0.5) * 0.5, 0),
			if i % 2 == 0 then flat(168, 172, 180) else flat(148, 152, 162),
			FLAT
		)
	end
	for i = 0, 9 do -- his tracks
		k:box(v3(1.1, 0.06, 2), CFrame.new(-1 + i * 1.4 + i % 2, 0.84, 10 - i % 2 * 1.8) * CFrame.Angles(0, 1.4, 0), dark, FLAT)
	end
	Bits.plaque(k, CFrame.new(38, 0, 8) * CFrame.Angles(0, rad(100), 0), 11, "THE MOON\nTWO PEOPLE, 21 HOURS")
	Bits.spot(root, v3(-262, 58, 66), v3(-290, 14, 24), 3, 60, rgb(214, 226, 255))
end

local function rocket(root: Kit)
	local k = root:group("Rocket", v3(-318, 0, -72))
	local white, black, red = flat(176, 176, 174, 0.06), flat(46, 48, 54, 0.08), flat(140, 52, 40, 0.06)
	k:cyl(v3(0, 0, 0), 16, 3, P.marbleGreen, QUIET)
	k:cyl(v3(0, 2.4, 0), 16.2, 0.4, P.brass, FLAT)
	for i = 0, 3 do -- engine bells
		local a = i * math.pi / 2 + 0.6
		k:lathe(v3(math.cos(a) * 5, 3, math.sin(a) * 5), { { 2.8, 1.4 }, { 2.3, 1.6 }, { 1.6, 1.6 }, { 1, 1.6 } }, P.iron, FLAT)
	end
	k:cyl(v3(0, 9, 0), 10.2, 10, white, SOLID)
	k:cyl(v3(0, 19, 0), 10.2, 34, white, SOLID)
	k:cyl(v3(0, 53, 0), 10.2, 12, white, SOLID)
	k:lathe(v3(0, 65, 0), { { 9.6, 2 }, { 8.6, 3 }, { 7.6, 1.6 } }, black, FLAT)
	k:cyl(v3(0, 65, 0), 6.6, 13, white, SOLID)
	for i = 0, 7 do
		k:cyl(
			v3(0, 78 + i * 1.5, 0),
			6.6 * math.sqrt(1 - (i / 8.4) ^ 1.6),
			1.55,
			if i > 5 then P.bronze else white,
			if i < 3 then QUIET else FLAT
		)
	end
	k:rod(v3(0, 89, 0), v3(0, 95, 0), 0.24, L.steel, FLAT)
	for _, y in { 10, 18.4, 36, 52.6, 64 } do
		k:cyl(v3(0, y, 0), 10.34, 0.7, P.iron, FLAT)
	end
	for i = 0, 15 do -- black and white quarters, so that its turning can be seen from the ground
		if i % 4 < 2 then
			k:box(v3(4.1, 16.8, 0.4), CFrame.Angles(0, i * math.pi / 8, 0) * CFrame.new(0, 27.6, 10.06), black, FLAT)
		else
			k:box(v3(4.1, 10, 0.4), CFrame.Angles(0, i * math.pi / 8, 0) * CFrame.new(0, 58, 10.06), black, FLAT)
		end
		k:rod(
			CFrame.Angles(0, i * math.pi / 8 + 0.2, 0) * v3(0, 37, 10.2),
			CFrame.Angles(0, i * math.pi / 8 + 0.2, 0) * v3(0, 52, 10.2),
			0.14,
			P.iron,
			FLAT
		)
	end
	for i = 0, 3 do
		local f = k:at(CFrame.Angles(0, i * math.pi / 2 + 0.6, 0))
		f:wedge(v3(1, 20, 7), CFrame.new(0, 16, 13.4) * CFrame.Angles(0, math.pi, 0), if i % 2 == 0 then white else red, FLAT)
		f:box(v3(1, 3, 7), v3(0, 4.6, 13.4), black, FLAT)
	end
	local w = k:at(CFrame.Angles(0, rad(52), 0) * CFrame.new(0, 71, 6.5))
	w:hoop(CFrame.identity, 1.6, 0.5, 12, P.iron, FLAT)
	w:rod(v3(0, 0, -0.4), v3(0, 0, 0.2), 1.5, P.lampGlow, FLAT)
	-- the gantry: steel lattice, decks and an arm to the hatch
	for _, x in { 13.4, 20 } do
		for _, z in { -5, 5 } do
			k:rod(v3(x, 3, z), v3(x, 76, z), 0.4, P.iron, FLAT)
		end
	end
	for i = 0, 5 do
		local y = 14 + i * 12
		k:box(v3(8, 0.5, 11), v3(16.7, y, 0), { c = rgb(96, 98, 104), m = M.DiamondPlate }, FLAT)
		for _, z in { -5, 5 } do
			k:rod(v3(13.4, y, z), v3(20, y - 11.4, z), 0.22, P.iron, FLAT)
			k:rod(v3(20, y, z), v3(13.4, y - 11.4, z), 0.22, P.iron, FLAT)
		end
	end
	k:box(v3(9, 0.5, 4), v3(10.4, 68, 0), { c = rgb(96, 98, 104), m = M.DiamondPlate }, FLAT)
	Bits.plaque(k, CFrame.new(14, 0, 18) * CFrame.Angles(0, 0.7, 0), 12, "MOON ROCKET\nMODEL, ONE TO TWENTY")
	Bits.spot(root, v3(-286, 70, -40), v3(-318, 46, -72), 3, 70, rgb(255, 226, 190))
end

-- Roll a coin in: it circles for a minute and is never seen again.
local function blackHole(root: Kit)
	local k = root:group("BlackHole", v3(-214, 0, -14))
	k:cyl(v3(0, 0, 0), 9, 3, P.marbleGreen, QUIET)
	k:cyl(v3(0, 3, 0), 2.4, 5, P.bronze, QUIET)
	local rings = { { 3.4, 7.8 }, { 5, 9.4 }, { 7, 10.9 }, { 9.2, 12 }, { 11.6, 12.8 }, { 14, 13.3 } }
	for i, r in rings do
		k:hoop(
			CFrame.new(0, r[2], 0) * CFrame.Angles(math.pi / 2, 0, 0),
			r[1],
			2.3,
			10 + i * 2,
			flat(34 + i * 7, 38 + i * 8, 52 + i * 10, 0.22),
			FLAT
		)
	end
	k:hoop(CFrame.new(0, 14.2, 0) * CFrame.Angles(math.pi / 2, 0, 0), 15.4, 0.9, 22, P.brass, FLAT)
	k:cyl(v3(0, 7, 0), 2.8, 0.6, P.ink, FLAT)
	for i = 0, 4 do
		local a, r = i * 1.1, 5 + i * 2
		k:rod(
			v3(math.cos(a) * r, 11 + i * 0.7, math.sin(a) * r),
			v3(math.cos(a + 0.03) * r, 11 + i * 0.7, math.sin(a + 0.03) * r + 0.2),
			1,
			P.brass,
			FLAT
		)
	end
	Bits.plaque(k, CFrame.new(11, 0, 13) * CFrame.Angles(0, 0.6, 0), 10, "BLACK HOLE\nCOINS ONLY")
end

-- Pictures in stars on the dark walls and stars all over the ceiling.
local function sky(root: Kit)
	local k = root:group("Stars")
	local rng = k.rng
	for i = 1, 24 do
		local big = i % 9 == 0
		k:box(
			v3(1, 0.3, 1) * (if big then 1.5 else rng:NextNumber(0.6, 1)),
			CFrame.new(rng:NextNumber(-334, -172), 119.8, rng:NextNumber(-96, 96)) * CFrame.Angles(0, i, 0),
			star,
			{ shadow = false, name = "GlowStar" }
		)
	end
	local function draw(w: Kit, pts: { { number } }, lines: { { number } })
		for _, p in pts do
			w:box(v3(1.9, 1.9, 0.4), CFrame.new(p[1], p[2], 0.4) * CFrame.Angles(0, 0, 0.78), star, { shadow = false, name = "GlowStar" })
		end
		for _, l in lines do
			local a, b = pts[l[1]], pts[l[2]]
			w:rod(v3(a[1], a[2], 0.3), v3(b[1], b[2], 0.3), 0.24, CHALK, FLAT)
		end
	end
	local n = Bits.facing(k, v3(-253, 60, -100), Vector3.zAxis)
	draw(
		n,
		{ { -30, 20 }, { -18, 24 }, { -8, 20 }, { 2, 14 }, { 6, 0 }, { 24, -2 }, { 28, 14 } },
		{ { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 4 } }
	)
	Bits.sign(n, v3(0, -14, 0.3), 24, 3.6, "URSA MAJOR", P.space, rgb(170, 178, 206))
	local s = Bits.facing(k, v3(-253, 46, 100), -Vector3.zAxis)
	draw(
		s,
		{ { -12, 30 }, { 12, 28 }, { -5, 13 }, { 0, 14.4 }, { 5, 16 }, { -9, -4 }, { 14, -2 }, { 0, 38 }, { -26, 38 }, { 28, 40 } },
		{ { 1, 3 }, { 2, 5 }, { 3, 4 }, { 4, 5 }, { 3, 6 }, { 5, 7 }, { 1, 8 }, { 2, 8 }, { 1, 9 }, { 2, 10 }, { 6, 7 } }
	)
	Bits.sign(s, v3(0, -12, 0.3), 20, 3.6, "ORION", P.space, rgb(170, 178, 206))
	-- west wall: a dark world with the sun just behind its edge
	local w = Bits.facing(k, v3(-338, 0, 0), Vector3.xAxis)
	local discs = {
		{ 0, 0, 50, 52, 64, 106 },
		{ 0, 0, 46, 76, 96, 146 },
		{ 1, 0.6, 44.6, 156, 180, 214 },
		{ 2.6, 1.6, 43.4, 84, 112, 156 },
		{ 4.6, 3, 41.4, 42, 56, 88 },
		{ 6.4, 4.4, 39, 30, 38, 62 },
	}
	for i, q in discs do
		w:rod(v3(-20 - q[1], 58 - q[2], 0.1 * i), v3(-20 - q[1], 58 - q[2], 0.1 * i + 0.2), q[3], flat(q[4], q[5], q[6]), FLAT)
	end
	-- the milky way, fine as dust, right round the room
	local rng2 = k.rng
	for f, wall in { n, s } do
		local base = if f == 1 then 40 else 54
		for i = 0, 34 do
			local x = -80 + i * 4.65
			local size = if i % 9 == 0 then 1 else rng2:NextNumber(0.3, 0.62)
			wall:box(
				v3(size, size, 0.2),
				CFrame.new(x, base + math.sin(i * 0.09 + f) * 11 + rng2:NextNumber(-7, 7), 0.4) * CFrame.Angles(0, 0, i),
				star,
				{ shadow = false, name = "GlowStar" }
			)
		end
	end
	-- a piece of iron from the sky that everybody may touch
	local u = root:group("Meteorite", v3(-326, 0, 84))
	u:cyl(v3(0, 0, 0), 8, 9, P.marbleGreen, SOLID)
	u:cyl(v3(0, 9, 0), 8.6, 0.9, P.brass, FLAT)
	for i, q in { { 0, 3, 0, 9 }, { 2.4, 4.4, 1, 6 }, { -2.8, 3.4, -1, 6 }, { 0.6, 5.6, -1.6, 5 }, { -1, 2.6, 2.6, 6 } } do
		u:egg(
			v3(q[4], q[4] * 0.8, q[4] * 0.9),
			CFrame.new(q[1], 9.9 + q[2] * 0.8, q[3]) * CFrame.Angles(i, i * 2, 0),
			flat(62 + i * 6, 54 + i * 5, 50 + i * 4, 0.12),
			FLAT
		)
	end
	Bits.board(u, CFrame.Angles(0, rad(125), 0) * CFrame.new(0, 5.4, 8.2), 8, 2.4, "FROM SPACE\nPLEASE TOUCH")
	-- skirting
	for side = 0, 1 do
		local f = if side == 0 then n else s
		local base = if side == 0 then -60 else -46
		f:span(-85, base + 8.6, 0, 85, base + 10, 1.4, P.brass, FLAT)
		f:span(-85, base, 0, 85, base + 8.6, 0.8, P.spaceDark, FLAT)
	end
	-- floor: orbits in brass
	for _, r in { 30, 52, 74 } do
		k:hoop(CFrame.new(-253, -0.1, 0) * CFrame.Angles(math.pi / 2, 0, 0), r, 0.7, 24, P.brass, FLAT)
	end
end

-- A telescope as long as a bus, straight through the wall. Fly in at the small end, out of the lens.
local function telescope(root: Kit)
	local k = root:group("Telescope", CFrame.new(-163, 102, 80) * CFrame.Angles(0, math.pi / 2, 0)) -- local z runs towards the hall
	local sections = { { -46, -16, 13.4, P.brass }, { -17, 14, 14.4, flat(52, 82, 72, 0.06) }, { 13, 44, 15.4, P.brass } }
	local N = 12
	for _, s in sections do
		local a, b, r, look = s[1] :: number, s[2] :: number, s[3] :: number, s[4] :: Look
		for i = 0, N - 1 do
			k:box(
				v3(2 * r * math.tan(math.pi / N) + 0.3, 1.2, b - a),
				CFrame.Angles(0, 0, i * 2 * math.pi / N) * CFrame.new(0, r, (a + b) / 2),
				if i % 2 == 0 then look else Kit.shade(look, 0.92),
				QUIET
			)
		end
	end
	for _, h in { { -46, 14, 2.6 }, { -16.5, 14.8, 2 }, { 13.6, 15.8, 2 }, { 44, 16.4, 3 }, { -5.6, 16.4, 3 }, { 5, 16.6, 3 } } do
		k:hoop(CFrame.new(0, 0, h[1]), h[2], h[3], 16, Kit.shade(P.brass, 0.86), FLAT)
	end
	for _, z in { -36, 34 } do
		for _, x in { -13, 13 } do
			k:rod(v3(x, 6, z), v3(x * 0.8, if z < 0 then 18 else 25, z), 0.5, P.brass, FLAT)
		end
	end
	k:cyl(v3(17, -2, -26), 3, 3, P.brass, FLAT) -- focus wheel
end

function Planets.build(k: Kit)
	orrery(k)
	moon(k)
	rocket(k)
	blackHole(k)
	sky(k)
	telescope(k)
	Bits.case(k, "MoonRockCase", CFrame.new(-252, 0, -93), 22, 12, 11, 9, "MOON ROCK, 3.9 KG", function(c)
		c:lathe(v3(0, 0, 0), { { 5, 0.6 }, { 3.4, 0.6 }, { 1, 2 } }, P.bronze, FLAT)
		for i, q in { { 0, 6, 0, 6 }, { 1.8, 6.8, 0.6, 4 }, { -2, 5.6, -0.4, 4 }, { 0.4, 7.6, -0.8, 3.6 } } do
			c:egg(
				v3(q[4], q[4] * 0.8, q[4] * 0.8),
				CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(i, i * 1.7, 0),
				flat(124 + i * 7, 122 + i * 7, 120 + i * 7),
				FLAT
			)
		end
	end)
	-- lamps: blue washes low on the walls, warm ones by the doors
	for _, p in { v3(-306, 44, 66), v3(-250, 24, -78), v3(-196, 26, 70), v3(-290, 34, -52) } do
		k:poolLamp(p, 56, 2.2, rgb(150, 176, 255))
	end
	Bits.lantern(k, "PlanetsLamp1", v3(-174, 62, 14), 1, 1)
	Bits.lantern(k, "PlanetsLamp2", v3(-174, 62, 86), 1, 1)
end

return Planets
