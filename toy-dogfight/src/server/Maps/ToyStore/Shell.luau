--!strict
-- Walls, floors, ceilings, the front window with the neon sign, the shop door, and the back wall with everything on it:
-- counter arch, skylight, roller shutter (rises inside the hollow wall), its padlock, the big television, the General's ledge.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Props = require(script.Parent.Parent.Parent.House.Props)
local Goods = require(script.Parent.Goods)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L = Kit.L
local P = Goods.P
local sign = Goods.sign
local FINE: Kit.Opts = { shadow = false }
local SOLID: Kit.Opts = { q = true }
local FLATSOLID: Kit.Opts = { q = true, shadow = false }

local function matte(r: number, g: number, b: number, m: Enum.Material?): Look
	return { c = rgb(r, g, b), m = m or M.SmoothPlastic }
end
local PAPER = matte(54, 70, 80, M.Plaster) -- wallpaper
local STRIPE = matte(63, 80, 89, M.Plaster)
local DADO = matte(92, 66, 46, M.Wood)
local CEILING = matte(38, 45, 62, M.Plaster)
local FRAME: Look = { c = rgb(40, 42, 48), m = M.SmoothPlastic, r = 0.08 }
local CONCRETE = matte(68, 72, 82, M.Concrete)
local WARD = matte(82, 100, 98, M.Plaster)

local BOARDS: Look = { c = rgb(92, 66, 50), m = M.Wood, r = 0.1 } -- varnished once a year, walked on every day

local Shell = {}

local function floors(root: Kit)
	local k = root:group("Floor")
	k:span(-246, -4, -148, 246, -0.4, 166, L.oakDark, SOLID)
	-- boards, laid by three generations
	local rng = k.rng
	for i = 0, 29 do
		local z = -148 + i * 10.4
		local x = -240 + rng:NextInteger(0, 5) * 24
		local tone = { 0.98, 1.05, 0.93, 1.02 }
		k:span(-240, -0.4, z, x, 0, z + 10.2, Kit.shade(BOARDS, tone[i % 4 + 1]), FINE)
		k:span(x + 0.2, -0.4, z, 240, 0, z + 10.2, Kit.shade(BOARDS, tone[(i + 2) % 4 + 1]), FINE)
	end
	-- a painted compass round the helter-skelter: eight points, worn where people queue
	local c = root:group("Compass", v3(-10, 0, 0))
	c:cyl(Vector3.zero, 45, 0.1, matte(146, 128, 98), FINE)
	c:cyl(Vector3.zero, 42.5, 0.16, matte(50, 62, 74), FINE)
	for i = 0, 7 do
		local cf = CFrame.Angles(0, i * math.pi / 4, 0)
		c:box(
			v3(9, 0.2, 9),
			cf * CFrame.new(0, 0.1, 31) * CFrame.Angles(0, math.pi / 4, 0),
			if i % 2 == 0 then matte(150, 118, 62) else matte(134, 118, 92),
			FINE
		)
	end
	-- where a hundred years of shoes went: single boards gone pale, others black with polish
	for i, q in
		{
			{ 40, 13 },
			{ 62, 14 },
			{ 48, 17 },
			{ 30, 19 },
			{ 56, 9 },
			{ 40, 6 },
			{ 66, 5 },
			{ -200, 14 },
			{ -186, 9 },
			{ -196, 5 },
			{ -132, 13 },
			{ -118, 17 },
			{ -128, 8 },
			{ -120, 4 },
			{ 126, 15 },
			{ 138, 11 },
			{ 128, 6 },
			{ 150, 24 },
			{ 20, 23 },
			{ -60, 25 },
			{ -10, 2 },
			{ 70, 2 },
			{ -90, 2 },
			{ 100, 26 },
			{ -150, 26 },
			{ 50, 21 },
		}
	do
		local z, half = -148 + q[2] * 10.4, 11 + i * 7 % 13
		k:span(q[1] - half, 0, z + 0.2, q[1] + half, 0.05, z + 10, Kit.shade(BOARDS, if i % 3 == 0 then 0.8 else 1.14 + i % 4 * 0.03), FINE)
	end
	for i = 0, 17 do
		k:box(
			v3(0.3, 0.06, 3 + i % 4 * 2),
			CFrame.new(-200 + i * 89 % 420, 0.1, -128 + i * 53 % 270) * CFrame.Angles(0, i * 1.9, 0),
			if i % 3 == 0 then matte(166, 128, 92) else matte(66, 46, 34),
			FINE
		)
	end
	-- muddy tracks: something with four wheels drove in from the rain
	for _, x in { 0, 6.4 } do
		k:box(v3(1.8, 0.1, 74), CFrame.new(112 + x, 0.06, 118) * CFrame.Angles(0, rad(56), 0), matte(122, 92, 66), FINE)
	end
	-- back rooms
	k:span(-246, -4, -306, -60, 0, -148, CONCRETE, SOLID)
	k:span(-60, -4, -346, 246, 0, -148, CONCRETE, SOLID)
	for ix = 0, 7 do -- lino in the hospital, chequered, one tile replaced by a jigsaw
		for iz = 0, 6 do
			if (ix + iz) % 2 == 0 then
				k:span(
					-240 + ix * 22,
					0,
					-300 + iz * 21.7,
					-218 + ix * 22,
					0.12,
					-278.3 + iz * 21.7,
					if ix == 4 and iz == 2 then P.mustard else matte(74, 100, 98),
					FINE
				)
			end
		end
	end
end

local function walls(root: Kit)
	local k = root:group("Walls")
	-- shop sides
	k:span(-246, 0, -148, -240, 156, 166, PAPER, SOLID)
	k:span(240, 0, -148, 246, 156, 166, PAPER, SOLID)
	for i = 0, 6 do
		k:span(240, 22, 58 + i * 15, 239.6, 150, 66 + i * 15, STRIPE, FINE)
		k:span(-240, 22, 56 + i * 15, -239.6, 150, 64 + i * 15, STRIPE, FINE)
	end
	for i = 0, 8 do
		k:span(240, 100, -92 + i * 16, 239.6, 150, -84 + i * 16, STRIPE, FINE)
	end
	for _, s in { -1, 1 } do
		k:span(s * 240, 0, -140, s * 239, 22, 160, DADO, FINE)
		k:span(s * 240, 22, -140, s * 238, 24, 160, L.oak, FINE)
		k:span(s * 240, 0, -140, s * 238.4, 4, 160, L.oakDark, FINE)
		k:span(s * 240, 142, -140, s * 236, 150, 160, L.oak, FINE)
	end
	-- the back wall is hollow: two skins, so the shutter can go up between them
	local holes = { { -210, 0, -140, 66 }, { -116, 82, -76, 114 }, { 8, 0, 84, 70 } }
	k:wall(-240, 240, 0, 150, -142, -140, holes, PAPER, SOLID)
	k:wall(-240, 240, 0, 150, -148, -146, holes, CONCRETE, SOLID)
	for i = 0, 29 do -- stripes, round the holes
		local x = -236 + i * 16
		local low = 24
		for _, h in holes do
			if x + 8 > h[1] - 6 and x < h[3] + 6 then
				low = math.max(low, h[4] + 6)
			end
		end
		if not (x > -124 and x < -70) then
			k:span(x, low, -140, x + 8, 142, -139.6, STRIPE, FINE)
		end
	end
	for _, r in { { -240, -214 }, { -136, 2 }, { 90, 240 } } do
		k:span(r[1], 0, -140, r[2], 22, -139, DADO, FINE)
		k:span(r[1], 22, -140, r[2], 24, -138, L.oak, FINE)
		k:span(r[1], 0, -140, r[2], 4, -138.4, L.oakDark, FINE)
	end
	k:span(-240, 142, -140, 240, 150, -136, L.oak, FINE)
	-- counter arch: oak posts, an awning, a bell for nurses
	local a = root:group("CounterArch", v3(-175, 0, -144))
	for _, s in { -1, 1 } do
		a:span(s * 35, 0, -5, s * 39, 70, 5, L.oak, SOLID)
		a:span(s * 34, 0, 4, s * 40, 6, 6.4, L.oakDark, FINE)
	end
	a:span(-39, 66, -5, 39, 72, 5, L.oak, SOLID)
	for i = 0, 9 do
		a:wedge(
			v3(7.9, 7, 11),
			CFrame.new(-35.5 + i * 7.9, 76, 9.6) * CFrame.Angles(0, math.pi, 0),
			if i % 2 == 0 then P.mint else P.cream,
			FINE
		)
		a:cyl(v3(-35.5 + i * 7.9, 70.6, 14.8), 3.9, 2, if i % 2 == 0 then P.mint else P.cream, FINE)
	end
	sign(a, v3(0, 90, 4.8), 44, 8, "DOLL HOSPITAL", P.cream, rgb(52, 110, 108), { thick = 1.4, light = 0.7 })
	sign(a, v3(0, 81.4, 4.6), 32, 3.2, "All stuffing replaced while you weep", P.teal, P.paper.c, { thick = 0.6 })
	Goods.heart(a, CFrame.new(-29, 90, 5), 9, P.coral)
	-- skylight: a round-cornered hatch where the ward steam goes out
	local w = root:group("Skylight", v3(-96, 98, -144))
	for _, s in { -1, 1 } do
		w:span(s * 20, -16, -5, s * 23, 16, 5, P.cream, SOLID)
		w:span(-23, s * 16, -5, 23, s * 19, 5, P.cream, SOLID)
	end
	w:box(
		v3(40, 1, 22),
		CFrame.new(0, 21.6, 13) * CFrame.Angles(rad(-34), 0, 0),
		{ c = rgb(190, 220, 214), m = M.SmoothPlastic, t = 0.5 },
		FINE
	)
	for _, s in { -1, 0, 1 } do
		w:rod(v3(s * 19, 17, 4), v3(s * 19, 27, 22), 0.6, P.cream, FINE)
	end
	-- between hospital and stock room: hollow too, for the parcel hatch
	local side = k:at(Kit.wallFrame(v3(-64, 0, -148), v3(1, 0, 0)))
	local hatch = { { 8, 34, 52, 74 } }
	side:wall(0, 198, 0, 150, 0, 2, hatch, WARD, SOLID)
	side:wall(0, 198, 0, 150, 6, 8, hatch, CONCRETE, SOLID)
	for _, z in { -1, 6.6 } do
		side:span(4, 30, z, 56, 34, z + 2.4, L.steel, FINE)
		side:span(4, 74, z, 56, 78, z + 2.4, L.steel, FINE)
		side:span(4, 34, z, 8, 74, z + 2.4, L.steel, FINE)
		side:span(52, 34, z, 56, 74, z + 2.4, L.steel, FINE)
	end
	side:span(8, 33, 0, 52, 34, 8, L.steel, FLATSOLID)
	-- hospital and stock room outsides
	k:span(-246, 0, -306, -240, 122, -148, WARD, SOLID)
	k:span(-246, 0, -306, -62, 122, -300, WARD, SOLID)
	k:span(240, 0, -346, 246, 134, -148, CONCRETE, SOLID)
	k:span(-58, 0, -346, 246, 134, -340, CONCRETE, SOLID)
	k:span(-240, 0, -300, -64, 40, -299, matte(46, 66, 68, M.Plaster), FINE)
	k:span(-240, 0, -300, -239, 40, -148, matte(46, 66, 68, M.Plaster), FINE)
	k:span(-240, 40, -299.6, -64, 42, -298, P.cream, FINE)
	k:span(-240, 40, -300, -238, 42, -148, P.cream, FINE)
	-- block courses and a tide mark in the stock room
	for i = 1, 6 do
		k:span(-56, i * 19, -340, 240, i * 19 + 0.5, -339.7, Kit.shade(CONCRETE, 0.82), FINE)
		k:span(240, i * 19, -340, 239.7, i * 19 + 0.5, -148, Kit.shade(CONCRETE, 0.82), FINE)
	end
	k:span(-56, 0, -340, 240, 11, -339.6, matte(96, 104, 92, M.Concrete), FINE)
	-- ceilings
	k:span(-246, 150, -148, 246, 156, 166, CEILING, SOLID)
	k:span(-246, 118, -306, -62, 122, -146, matte(78, 88, 90, M.Plaster), SOLID)
	k:span(-58, 130, -346, 246, 134, -146, matte(54, 57, 66, M.Concrete), SOLID)
	for i, z in { -98, -46, 6, 58, 110 } do
		k:span(-240, 144, z - 3, 240, 150, z + 3, Kit.shade(L.oakDark, 0.62 + i % 2 * 0.05), FINE)
	end
	k:span(-64, 150, -346, -56, 152, -146, CONCRETE, SOLID) -- lid on the hollow side wall
	-- stick-on stars: somebody made a constellation of a sock
	local rng = k.rng
	for i = 1, 12 do
		local x, z = rng:NextNumber(-225, 225), rng:NextNumber(-130, 150)
		k:box(
			v3(3.2, 0.3, 3.2) * rng:NextNumber(0.6, 1.3),
			CFrame.new(x, 149.8, z) * CFrame.Angles(0, i, 0),
			{ c = rgb(236, 226, 156), m = M.Neon },
			{ shadow = false, name = "GlowStar" }
		)
	end
	for i, q in { { 0, 0 }, { 0, 14 }, { 0, 28 }, { 8, 36 }, { 22, 38 }, { 24, 28 }, { 12, 24 }, { 12, 0 } } do
		k:box(
			v3(4.4, 0.3, 4.4),
			CFrame.new(84 + q[1], 149.8, 70 + q[2]) * CFrame.Angles(0, i, 0),
			{ c = rgb(255, 214, 140), m = M.Neon },
			{ shadow = false, name = "GlowStar" }
		)
	end
end

-- Neon letters on a 4 x 6 grid: strokes as x0, y0, x1, y1
local GLYPHS: { [string]: { { number } } } = {
	P = { { 0, 0, 0, 6 }, { 0, 6, 3, 6 }, { 3, 6, 4, 4.6 }, { 4, 4.6, 3, 3 }, { 3, 3, 0, 3 } },
	U = { { 0, 6, 0, 1.4 }, { 0, 1.4, 1.2, 0 }, { 1.2, 0, 2.8, 0 }, { 2.8, 0, 4, 1.4 }, { 4, 1.4, 4, 6 } },
	D = { { 0, 0, 0, 6 }, { 0, 6, 2.6, 6 }, { 2.6, 6, 4, 4.2 }, { 4, 4.2, 4, 1.8 }, { 4, 1.8, 2.6, 0 }, { 2.6, 0, 0, 0 } },
	L = { { 0, 6, 0, 0 }, { 0, 0, 3.6, 0 } },
	E = { { 3.6, 6, 0, 6 }, { 0, 6, 0, 0 }, { 0, 0, 3.6, 0 }, { 0, 3, 2.8, 3 } },
	W = { { -0.3, 6, 0.9, 0 }, { 0.9, 0, 2, 4 }, { 2, 4, 3.1, 0 }, { 3.1, 0, 4.3, 6 } },
	I = { { 2, 0, 2, 6 } },
	C = {
		{ 4, 5, 2.8, 6 },
		{ 2.8, 6, 1.2, 6 },
		{ 1.2, 6, 0, 4.4 },
		{ 0, 4.4, 0, 1.6 },
		{ 0, 1.6, 1.2, 0 },
		{ 1.2, 0, 2.8, 0 },
		{ 2.8, 0, 4, 1 },
	},
	K = { { 0, 0, 0, 6 }, { 3.8, 6, 0, 2.6 }, { 1.2, 3.7, 4, 0 } },
	T = { { 0, 6, 4, 6 }, { 2, 6, 2, 0 } },
	O = {
		{ 1.2, 0, 2.8, 0 },
		{ 2.8, 0, 4, 1.8 },
		{ 4, 1.8, 4, 4.2 },
		{ 4, 4.2, 2.8, 6 },
		{ 2.8, 6, 1.2, 6 },
		{ 1.2, 6, 0, 4.2 },
		{ 0, 4.2, 0, 1.8 },
		{ 0, 1.8, 1.2, 0 },
	},
	Y = { { 0, 6, 2, 3 }, { 4, 6, 2, 3 }, { 2, 3, 2, 0 } },
	S = {
		{ 3.8, 5.2, 2.8, 6 },
		{ 2.8, 6, 1, 6 },
		{ 1, 6, 0, 4.8 },
		{ 0, 4.8, 1, 3.2 },
		{ 1, 3.2, 3, 2.8 },
		{ 3, 2.8, 4, 1.4 },
		{ 4, 1.4, 3, 0 },
		{ 3, 0, 0.8, 0 },
		{ 0.8, 0, 0, 0.9 },
	},
}

local BAYS = { { -214, -46 }, { -34, 104 } }
local function frontWall(root: Kit)
	local k = root:group("FrontWall")
	local holes = { { BAYS[1][1], 28, BAYS[1][2], 130 }, { BAYS[2][1], 28, BAYS[2][2], 130 }, { 122, 0, 178, 104 }, { 190, 34, 228, 104 } }
	k:wall(-240, 240, 0, 150, 160, 166, holes, PAPER, SOLID)
	k:wall(-246, 246, -10, 170, 166, 168, holes, matte(58, 84, 80), FINE) -- painted shopfront, seen past the frames
	for _, h in holes do
		if h[2] > 0 then
			k:span(h[1] - 2.4, h[2] - 2.6, 156, h[3] + 2.4, h[2], 160.4, L.oak, FINE)
		end
	end
	local panes = root:group("Panes")
	local rng = k.rng
	for i, h in { holes[1], holes[2], holes[4] } do
		local x0, y0, x1, y1 = h[1], h[2], h[3], h[4]
		panes:span(x0, y0, 162.6, x1, y1, 163.2, Kit.paint(L.glass, rgb(176, 200, 226)), { q = true, shadow = false, name = "Glass" })
		local cols = math.max(1, math.round((x1 - x0) / 34))
		for c = 0, cols do
			local x = x0 + (x1 - x0) * c / cols
			local w = if c == 0 or c == cols then 2.6 else 1.6
			panes:span(
				math.clamp(x - w / 2, x0, x1 - w),
				y0,
				161,
				math.clamp(x - w / 2, x0, x1 - w) + w,
				y1,
				165,
				FRAME,
				{ shadow = i < 3 }
			)
		end
		for _, y in { y0, y0 + (y1 - y0) * 0.68, y1 - 2.4 } do
			panes:span(x0, y, 161, x1, y + 2.2, 165, FRAME, { shadow = i < 3 })
		end
		-- rain that has stopped to look in
		for _ = 1, cols * 4 do
			local x, y = rng:NextNumber(x0 + 4, x1 - 4), rng:NextNumber(y0 + 6, y1 - 6)
			panes:egg(v3(0.9, rng:NextNumber(1.2, 5), 0.5), v3(x, y, 163.5), { c = rgb(206, 226, 246), m = M.SmoothPlastic, r = 0.2 }, FINE)
		end
	end
	-- the sign: reads to the street, so everybody in here lives behind it. It is dark until step 1 is done: then every "Tube" of a
	-- letter with the attribute Lit becomes Neon in that colour, and the three PointLights called "SignLight" go on
	local s = root:group("ShopSign", v3(0, 0, 157.4))
	local index = 0
	local function word(text: string, x: number, y: number, step: number, size: number, look: Look)
		for i = 1, #text do
			index += 1
			local ch = string.sub(text, i, i)
			local g = s:group(ch, v3(x + (i - 1) * step, y, 0))
			g.parent:SetAttribute("Letter", index)
			g.parent:SetAttribute("Lit", if ch == "W" then nil else look.c) -- the W never works
			local off = matte(150, 136, 140)
			for _, q in GLYPHS[ch] do
				g:rod(v3(q[1] * size, q[2] * size, 0), v3(q[3] * size, q[4] * size, 0), 0.85, off, { shadow = false, name = "Tube" })
			end
			g:box(v3(1, 1, 3), v3(2 * size, 6 * size, 1.4), FRAME, FINE)
		end
		for _, dy in { 0.6, 5.4 } do
			local bar =
				s:rod(v3(x - 3, y + dy * size, 2.4), v3(x + (#text - 1) * step + 4 * size + 3, y + dy * size, 2.4), 0.45, FRAME, FINE);
			(s.parent :: Model).PrimaryPart = bar
		end
	end
	word("PUDDLEWICK", -207, 99, 16, 3, { c = rgb(255, 128, 116), m = M.Neon })
	word("TOYS", -18, 97, 29, 4.1, { c = rgb(255, 206, 96), m = M.Neon })
	local clear: Look = { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }
	local function signLight(at: Vector3, range: number, bright: number, c: Color3)
		local bulb = s:box(Vector3.one, at, clear, FINE)
		s:lamp(bulb, range, bright, c)
		local light = bulb:FindFirstChildWhichIsA("PointLight")
		if light then
			light.Name, light.Enabled = "SignLight", false
		end
	end
	signLight(v3(-168, 104, -12), 56, 1.7, rgb(255, 120, 120))
	signLight(v3(-92, 104, -12), 56, 1.7, rgb(255, 120, 120))
	signLight(v3(36, 106, -12), 58, 1.8, rgb(255, 196, 100))
	-- the wires: one goes to a plug that is in the wrong hole
	s:rod(v3(-110, 98, 1), v3(-104, 40, 1), 0.3, FRAME, FINE)
	-- door
	local d = root:group("ShopDoor", v3(150, 0, 162))
	d:span(-28, 0, 0, 28, 104, 1.6, { c = rgb(176, 200, 222), m = M.SmoothPlastic, t = 0.84 }, { q = true, shadow = false, name = "Glass" })
	local paint = Kit.shade(P.teal, 0.86)
	d:span(-28, 0, -1.6, 28, 26, 2.4, paint, SOLID)
	d:span(-28, 84, -1.6, 28, 90, 2.4, paint, SOLID)
	for _, x in { -28, -3, 23 } do
		d:span(x, 26, -1.6, x + 5, 104, 2.4, paint, SOLID)
	end
	Props.panel(d:at(CFrame.new(0, 0, -1.4) * CFrame.Angles(0, math.pi, 0)), 3, 25, 5, 22, 0, paint)
	Props.panel(d:at(CFrame.new(0, 0, -1.4) * CFrame.Angles(0, math.pi, 0)), -25, -3, 5, 22, 0, paint)
	d:rod(v3(-1, 40, -4), v3(-1, 60, -4), 0.9, L.brass)
	d:span(8, 29, -2.4, 20, 34, -1.4, L.brass, FINE) -- letter box, a paw-shaped smudge
	sign(
		d,
		CFrame.new(12, 62, -1.8) * CFrame.Angles(0, math.pi, 0),
		17,
		8,
		"OPEN\n(from out there)",
		P.paper,
		rgb(150, 44, 40),
		{ turn = 5 }
	)
	d:rod(v3(24, 96, -2), v3(24, 98, -9), 0.4, L.brass, FINE)
	d:cyl(v3(24, 92, -9), 2.6, 4, L.brass, FINE)
	d:ball(v3(24, 91.4, -9), 1, L.brass, FINE)
	-- mat, wellington boots, a puddle with a duck on it
	local m = root:group("DoorMat", v3(150, 0, 146))
	m:box(v3(46, 0.8, 22), v3(0, 0.4, 0), matte(128, 98, 66, M.Carpet))
	sign(
		m,
		CFrame.new(0, 0.7, 0) * CFrame.Angles(rad(-90), 0, 0) * CFrame.Angles(0, 0, math.pi),
		38,
		12,
		"WIPE YOUR WHEELS",
		matte(128, 98, 66),
		rgb(66, 48, 40),
		{ thick = 0.3 }
	)
	m:egg(v3(26, 0.4, 16), v3(38, 0.1, -8), { c = rgb(110, 140, 170), m = M.SmoothPlastic, r = 0.3 }, FINE)
	Goods.duck(m, CFrame.new(40, 0.2, -8) * CFrame.Angles(0, 2.2, 0), 0.6)
	for _, x in { -40, -34 } do
		m:cyl(v3(x, 0, 4), 2.6, 11, P.mustard)
		m:egg(v3(5, 4, 9), v3(x, 2, 0.6), P.mustard, FINE)
	end
end

-- The squad's airfield: a cardboard runway in the window, forty studs up, with a tower of blocks
local function airfield(root: Kit)
	local k = root:group("WindowAirfield", v3(35, 0, 150))
	k:span(-69, 0, -10, 69, 40, 10, Kit.shade(P.night, 1.15), SOLID)
	k:span(-70, 38.4, -11.4, 70, 40.2, 10, P.moss)
	sign(
		k,
		CFrame.new(0, 18, -10.3) * CFrame.Angles(0, math.pi, 0),
		62,
		7.4,
		"TINY AIRPORT. NO LIQUIDS.",
		P.night,
		rgb(255, 222, 150),
		{ thick = 0.6 }
	)
	for _, x in { -30, 0, 30 } do
		k:box(v3(15, 0.4, 19), v3(x, 40.3, -1), matte(86, 86, 94), FINE)
		for i = 0, 2 do
			k:box(v3(1.4, 0.2, 3.6), v3(x, 40.6, -7 + i * 6), P.cream, FINE)
		end
		for _, s in { -1, 1 } do
			for i = 0, 2 do
				k:ball(v3(x + s * 7, 40.8, -8 + i * 7), 0.6, P.glow, FINE)
			end
		end
	end
	-- control tower at the end, a very serious mouse in charge
	k:box(v3(9, 9, 9), v3(-58, 44.6, 2), P.coral)
	k:box(v3(8, 8, 8), CFrame.new(-58, 53, 2) * CFrame.Angles(0, 0.3, 0), P.mustard)
	k:box(v3(12, 6, 12), v3(-58, 60, 2), P.glass, FINE)
	k:box(v3(13, 1.4, 13), v3(-58, 64, 2), P.teal, FINE)
	Goods.mouse(k, CFrame.new(-58, 57, 2) * CFrame.Angles(0, math.pi, 0), 1, P.grey)
	k:rod(v3(60, 40, 4), v3(60, 58, 4), 0.4, P.cream, FINE)
	for i = 0, 3 do -- windsock (an actual sock)
		k:rod(
			v3(60 - i * 3, 57 - i * 0.6, 4),
			v3(57 - i * 3, 56.4 - i * 0.6, 4),
			1.9 - i * 0.3,
			if i % 2 == 0 then P.coral else P.cream,
			FINE
		)
	end
	-- the other window: a paper sea, three boats in a race nobody finishes
	local s = root:group("WindowSea", v3(-130, 0, 150))
	s:span(-85, 0, -10, 85, 28, 10, Kit.shade(P.night, 1.15), SOLID)
	s:span(-86, 26.4, -11.4, 86, 28.2, 10, L.oak)
	for row = 0, 2 do
		local look = ({ P.teal, P.sky, Kit.shade(P.teal, 0.8) })[row + 1]
		for i = 0, 8 do
			s:rod(
				v3(-78 + i * 19 + row * 6, 27 + row * 0.8, -8 + row * 6),
				v3(-78 + i * 19 + row * 6, 27 + row * 0.8, -7 + row * 6),
				7.4,
				look,
				FINE
			)
		end
	end
	Goods.boat(s, CFrame.new(-50, 33, -4) * CFrame.Angles(0, 0, 0.12), 1.7, P.coral, P.cream)
	Goods.boat(s, CFrame.new(-4, 32, 0) * CFrame.Angles(0, 0.1, -0.1), 1.9, P.plum, P.mustard)
	Goods.boat(s, CFrame.new(46, 28, -2) * CFrame.Angles(0, 0, -0.7), 1.5, P.mint, P.cream)
	Goods.duck(s, CFrame.new(22, 33, -6) * CFrame.Angles(0, -1.4, 0), 1.3)
	sign(s, CFrame.new(20, 14, -10.4) * CFrame.Angles(0, math.pi, 0), 40, 6, "BOATS: FLOAT TESTED (2 OF 3)", P.paper, P.ink.c, { turn = 1 })
end

-- Shutter and parcel hatch: one model, goes up 74 inside the walls
local function shutter(root: Kit)
	local k = root:group("Shutter", v3(46, 0, -144))
	local slat, rib = { c = rgb(118, 126, 132), m = M.Metal, r = 0.1 } :: Look, { c = rgb(88, 94, 100), m = M.Metal, r = 0.12 } :: Look
	local first: BasePart? = nil
	for i = 0, 9 do
		local bent = i == 3 or i == 4
		local p = k:box(v3(78, 6.6, 1.6), CFrame.new(0, i * 7 + 3.5, if bent then -0.4 else 0), slat, SOLID)
		first = first or p
		k:box(v3(78, 0.8, 2.6), v3(0, i * 7 + 6.8, 0), rib, FINE)
		if bent then
			k:egg(v3(22, 8, 1.6), v3(16, i * 7 + 3.5, 0.7), rib, FINE)
		end
	end
	(k.parent :: Model).PrimaryPart = first
	k:box(v3(78, 2.4, 3.4), v3(0, 1.2, 0), P.ink, FINE)
	sign(
		k,
		v3(-6, 38, 1.3),
		40,
		11,
		"NO FUN BEYOND THIS POINT",
		slat,
		rgb(30, 24, 22),
		{ thick = 0.2, font = Enum.Font.SpecialElite, turn = -1.5 }
	)
	-- the General's notice: brown card, his biscuit, a request
	local g = k:group("Poster", CFrame.new(25, 23, 1.5) * CFrame.Angles(0, 0, rad(3)))
	g:box(v3(24, 17, 0.3), Vector3.zero, { c = rgb(58, 40, 30), m = M.SmoothPlastic }, FINE)
	Goods.biscuit(g, CFrame.new(0, 2.4, 0.4), 9)
	sign(g, v3(0, -5.6, 0.3), 20, 4, "EVERY CRUMB COUNTS", P.card, Goods.BROWN, { thick = 0.1, font = Enum.Font.SpecialElite })
	-- the hatch's flap, between the skins of the side wall
	local side = k:at(CFrame.new(-46, 0, 144) * CFrame.new(-60, 0, -178) * CFrame.Angles(0, rad(90), 0))
	for i = 0, 4 do
		side:box(v3(46, 7.8, 1.6), v3(0, 38 + i * 8, 0), slat, SOLID)
		side:box(v3(46, 0.8, 2.6), v3(0, 41.8 + i * 8, 0), rib, FINE)
	end
	-- its house: frame, hazard board, a light over it
	local f = root:group("ShutterFrame", v3(46, 0, -144))
	for _, s in { -1, 1 } do
		f:span(s * 38, 0, 2, s * 43, 82, 6.4, L.iron, SOLID)
		f:span(s * 38, 0, -6.4, s * 43, 74, -2, L.iron, FINE)
	end
	f:span(-43, 70, 4, 43, 82, 7, P.night, FLATSOLID)
	f:span(-43, 70, -7, 43, 76, -4, L.iron, FINE)
	for i = 0, 10 do
		f:box(v3(3.4, 6, 0.4), CFrame.new(-40 + i * 8, 72.6, 7.1) * CFrame.Angles(0, 0, rad(-34)), P.mustard, FINE)
	end
	sign(f, v3(0, 78.6, 7.2), 44, 3.8, "STOCK ROOM: STAFF AND MICE ONLY", P.night, rgb(255, 222, 150), { thick = 0.4, light = 0.4 })
	-- padlock on the wall beside it, as big as a wardrobe
	local l = root:group("ShutterLock", v3(-10, 42, -132))
	local body = l:box(v3(20, 18, 8), v3(0, -3, -1), L.brass, SOLID);
	(l.parent :: Model).PrimaryPart = body
	l:box(v3(21, 2, 8.6), v3(0, 5, -1), L.copperDark, FINE)
	l:box(v3(21, 2, 8.6), v3(0, -11, -1), L.copperDark, FINE)
	l:hoop(CFrame.new(0, 6, -1), 7, 2.6, 9, L.steel, nil, -90, 90)
	l:rod(v3(0, -1.6, 3), v3(0, -1.6, 3.6), 3, P.ink, { shadow = false, name = "Keyhole" })
	l:box(v3(2.4, 6, 0.6), v3(0, -5, 3.3), P.ink, FINE)
	l:hoop(CFrame.new(0, -2.6, 3.2), 6.4, 0.8, 12, P.glow, { shadow = false, light = true })
	for _, x in { -8.6, 8.6 } do
		for _, y in { 3, -9 } do
			l:ball(v3(x, y, 3), 0.8, L.copperDark, FINE)
		end
	end
	sign(l, CFrame.new(1, -17.6, -4), 20, 6, "KEY? WHAT KEY?", P.paper, P.ink.c, { turn = 4, font = Enum.Font.PermanentMarker })
	local spot = l:box(Vector3.one, v3(0, 14, 14), { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }, FINE)
	l:lamp(spot, 44, 2.2, rgb(255, 184, 104))
end

local function television(root: Kit)
	local k = root:group("ShopTv", v3(46, 105, -133))
	local case = k:box(v3(66, 44, 7), v3(0, 0, -3.6), L.walnut, SOLID)
	for _, s in { -1, 1 } do
		k:rod(v3(s * 33, -22, -3.6), v3(s * 33, 22, -3.6), 3.5, L.walnut, FINE)
		k:rod(v3(s * 24, 22, -3), v3(s * 30, 38, -1), 0.6, P.tin, FINE)
	end
	k:box(v3(56, 38, 1), v3(-3.4, 0, 0), P.ink, FINE)
	local screen = k:box(
		v3(51, 33, 0.8),
		v3(-3.4, 0, 0.4),
		{ c = rgb(66, 92, 108), m = M.SmoothPlastic, r = 0.1 },
		{ shadow = false, name = "Screen" }
	)
	local gui = Instance.new("SurfaceGui") -- the client draws the General in here; it faces the launch line
	gui.Name = "CrumbsShow"
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(816, 528)
	gui.Parent = screen;
	(k.parent :: Model).PrimaryPart = case
	for i = 0, 1 do
		k:rod(v3(29, 12 - i * 9, -0.4), v3(29, 12 - i * 9, 1.2), 2.8, L.brass, FINE)
	end
	for i = 0, 4 do
		k:box(v3(6, 0.8, 0.6), v3(29, -7 - i * 2.4, 0.2), P.ink, FINE)
	end
	sign(k, CFrame.new(-18, 25.6, 0), 17, 3.4, "SHOP TV. DO NOT FEED.", P.mustard, P.ink.c, { turn = -2 })
	k:lamp(k:box(Vector3.one, v3(0, -2, 16), { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }, FINE), 54, 2.2, rgb(130, 180, 230))
	-- the General's ledge
	local g = root:group("CommandPost", v3(108, 94, -128))
	g:box(v3(26, 3, 24), v3(0, -1.5, 0), L.oakDark, SOLID)
	for _, s in { -1, 1 } do
		g:bar(v3(s * 10, -3, 8), v3(s * 10, -20, -11), 2, 2, L.oakDark, FINE)
		g:rod(v3(s * 12, 0, 11), v3(s * 12, 7, 11), 0.7, L.brass, FINE)
	end
	g:rod(v3(-12, 7, 11), v3(12, 7, 11), 0.8, L.brass, FINE)
	Props.drape(g, -12, 12, -5, 0, 12, Kit.shade(P.moss, 0.8), 8)
	sign(g, v3(0, -7.4, 13), 22, 5, "COMMAND POST", P.paper, Goods.BROWN, { font = Enum.Font.SpecialElite, turn = 1 })
	g:rod(v3(-8, 5, 7), v3(-8, 8, 13), 1, P.tin, FINE) -- megaphone
	g:rod(v3(-8, 7.4, 12), v3(-8, 9.4, 16), 2.4, P.tin, FINE)
end

-- Beside the door: pigeonholes with what customers left behind
local function lostProperty(root: Kit)
	local k = root:group("LostProperty", CFrame.new(239, 0, 88) * CFrame.Angles(0, rad(-90), 0))
	k:span(-30, 24, 0, 30, 96, 1, L.oakDark)
	k:span(-30, 24, 0, 30, 96, 13, { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }, { q = true, shadow = false, name = "Solid" })
	for i = 0, 3 do
		k:span(-31 + i * 20, 24, 0, -29.4 + i * 20, 97, 13, L.oak)
	end
	for i = 0, 3 do
		k:span(-31, 24 + i * 24, 0, 30.6, 25.6 + i * 24, 13.4, L.oak)
	end
	sign(k, v3(0, 104, 6), 34, 6, "LOST PROPERTY", P.cream, rgb(120, 70, 60), { thick = 1.2 })
	local function at(c: number, r: number): Vector3
		return v3(-19.6 + c * 20, 25.6 + r * 24, 7)
	end
	Goods.plush(k, at(0, 2), 0.96, P.sky, { ears = "flop", scarf = P.coral })
	k:rod(at(1, 2) + v3(-4, 3, 0), at(1, 2) + v3(4, 3, 0), 3, P.paper, FINE) -- teeth in a glass
	k:box(v3(11, 2.4, 5), at(1, 2) + v3(0, 1.4, 1), P.pink, FINE)
	k:cyl(at(2, 2), 5, 5, P.ink, FINE)
	k:cyl(at(2, 2), 8, 0.8, P.ink, FINE)
	Goods.boat(k, at(0, 1), 0.86, P.mint, P.coral)
	for i = 0, 5 do -- single gloves and socks
		k:egg(
			v3(3, 7, 2),
			CFrame.new(at(1, 1) + v3(-6 + i * 2.4, 3.4, i % 2 * 2)) * CFrame.Angles(0, 0, i - 2),
			P[Goods.RINGS[i % 6 + 1]],
			FINE
		)
	end
	Goods.giraffe(k, CFrame.new(at(2, 1)) * CFrame.Angles(0, 0.5, 0), 0.8)
	sign(k, at(0, 0) + v3(0, 9, 4), 13, 7, "ONE SHADOW, SMALL", P.paper, P.ink.c, { turn = -3 })
	k:egg(v3(9, 4, 5), at(1, 0) + v3(0, 2, 0), P.choc, FINE) -- grandad's slipper, grandad's other slipper
	k:egg(v3(9, 4, 5), at(1, 0) + v3(2, 5, 1), P.choc, FINE)
	Goods.robot(k, CFrame.new(at(2, 0)) * CFrame.Angles(0, -0.4, 0), 0.94, P.mustard, P.teal, 2)
end

function Shell.build(root: Kit)
	floors(root)
	walls(root)
	frontWall(root)
	airfield(root)
	shutter(root)
	television(root)
	lostProperty(root)
end

return Shell
