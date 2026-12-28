--!strict
-- Living room: x 64..384, z -120..120. Fireplace and flue on the east wall, television and books to the north,
-- sofa in the middle, piano and gramophone by the hall, window ledge with the railway to the south.
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
local Railway = require(script.Parent.Railway)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local M = Enum.Material
local Living = {}

local function diamond(k: Kit, x: number, y: number, z: number, size: number, look: Look)
	k:box(v3(size, 0.1, size), CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 4, 0), look, { shadow = false })
end

local function rug(root: Kit)
	local k = root:group("Rug", v3(224, 0.1, 0))
	local function layer(w: number, d: number, y: number, look: Look)
		k:span(-w / 2, 0, -d / 2, w / 2, y, d / 2, look, { shadow = false })
	end
	layer(176, 124, 0.3, L.burgundy)
	layer(168, 116, 0.42, L.navy)
	layer(150, 98, 0.54, L.wool)
	layer(146, 94, 0.66, L.burgundy)
	for _, s in { -1, 1 } do
		for i = 0, 21 do
			k:span(s * 88, 0, -60 + i * 5.6, s * 91, 0.25, -57.4 + i * 5.6, L.wool, { shadow = false })
		end
		for i = 0, 12 do
			diamond(k, -78 + i * 13, 0.5, s * 53.6, 4.4, if i % 2 == 0 then L.mustard else L.wool)
		end
		for i = 0, 7 do
			diamond(k, s * 79.6, 0.5, -45.5 + i * 13, 4.4, if i % 2 == 0 then L.wool else L.mustard)
		end
		for _, z in { -32, 32 } do
			diamond(k, s * 57, 0.72, z, 17, L.navy)
			diamond(k, s * 57, 0.82, z, 11, L.wool)
			diamond(k, s * 57, 0.92, z, 5, L.burgundy)
		end
	end
	local rings = { L.navy, L.mustard, L.navy, L.wool, L.burgundy }
	for i, size in { 56, 48, 45, 28, 18 } do
		diamond(k, 0, 0.64 + i * 0.09, 0, size, rings[i])
	end
end

-- Chesterfield. Local: centre on the floor, faces -z, `w` wide. `lift` is the clearance under it.
local function sofa(root: Kit, at: CFrame, w: number, lift: number, look: Look, name: string, seats: number): Kit
	local k = root:group(name, at)
	local d = 36
	local h = w / 2
	local dark = Kit.shade(look, 0.84)
	for _, x in { -h + 5, h - 5 } do
		for _, z in { -d / 2 + 4, d / 2 - 4 } do
			k:lathe(
				v3(x, 0, z),
				{ { 1.4, 1.2 }, { 1.1, lift * 0.3 }, { 2.1, lift * 0.3 }, { 1.7, lift * 0.4 - 1.2 } },
				L.walnut,
				{ q = true }
			)
		end
	end
	local y = lift
	k:span(-h + 1, y, -d / 2 + 1, h - 1, y + 7, d / 2 - 1, look, { q = true })
	k:span(-h + 0.6, y - 0.4, -d / 2 + 0.6, h - 0.6, y + 1, d / 2 - 0.6, L.walnut)
	-- seat cushions with rolled fronts
	local arm = 9
	local sw = (w - arm * 2) / seats
	for i = 0, seats - 1 do
		local x0 = -h + arm + i * sw + 0.3
		local x1 = x0 + sw - 0.6
		k:span(x0, y + 7, -d / 2 + 2.4, x1, y + 12.6, d / 2 - 9, look, { q = true })
		k:rod(v3(x0, y + 9.8, -d / 2 + 2.6), v3(x1, y + 9.8, -d / 2 + 2.6), 2.8, look)
		k:egg(v3(x1 - x0, 3, d - 14), v3((x0 + x1) / 2, y + 12.6, -4), look)
	end
	-- back and arms: box with a fat roll on top
	k:span(-h + 2, y + 6, d / 2 - 10, h - 2, y + 26, d / 2 - 1.4, look, { q = true })
	k:rod(v3(-h + 1.4, y + 26.4, d / 2 - 5), v3(h - 1.4, y + 26.4, d / 2 - 5), 5, look, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * (h - 0.7), y + 4, -d / 2 + 1.7, s * (h - 8), y + 20, d / 2 - 2, look, { q = true })
		k:rod(v3(s * (h - 4), y + 20, -d / 2 + 1), v3(s * (h - 4), y + 20, d / 2 - 2), 4.6, look, { q = true })
		k:rod(v3(s * (h - 4), y + 20, -d / 2 + 0.6), v3(s * (h - 4), y + 20, -d / 2 + 1.1), 3.4, dark)
		k:ball(v3(s * (h - 4), y + 20, -d / 2 + 0.6), 0.7, L.brass)
		for i = 0, 4 do
			k:ball(v3(s * (h - 4), y + 14 - i * 2.4, -d / 2 + 1.3), 0.4, L.brass)
		end
	end
	-- deep buttons
	local cols = math.floor((w - arm * 2) / 8)
	for r = 0, 1 do
		for c = 0, cols - 1 - r do
			local x = (c - (cols - 1 - r) / 2) * 8
			k:ball(v3(x, y + 16 + r * 5.4, d / 2 - 10.1), 0.7, dark)
			for _, s in { -1, 1 } do
				k:box(
					v3(0.25, 7.2, 0.3),
					CFrame.new(x + s * 2, y + 18.7 + r * 0.4, d / 2 - 10.05) * CFrame.Angles(0, 0, rad(-s * 36)),
					dark,
					{ shadow = false }
				)
			end
		end
	end
	return k
end

local function pillow(k: Kit, at: CFrame, s: number, look: Look)
	-- plump middle, thin square edge with piped corners
	k:egg(v3(s * 1.04, s * 1.04, s * 0.46), at, look)
	k:box(v3(s * 0.84, s * 0.84, s * 0.16), at, Kit.shade(look, 0.9))
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			k:ball((at * CFrame.new(x * s * 0.42, y * s * 0.42, 0)).Position, s * 0.07, Kit.shade(look, 0.8))
		end
	end
end

local SOFA_LIFT = 18.8 -- room to fly underneath: Layout.Secrets
local function seating(root: Kit)
	local s = sofa(root, CFrame.new(224, 0, 32), 112, SOFA_LIFT, L.leather, "Sofa", 3)
	s = s:at(v3(0, SOFA_LIFT - 14.6, 0)) -- things lying on it were placed for a lower sofa
	pillow(s, CFrame.new(-38, 33, 3) * CFrame.Angles(rad(-18), 0, rad(12)), 14, L.velvet)
	pillow(s, CFrame.new(36, 33, 3) * CFrame.Angles(rad(-18), 0, rad(-10)), 14, L.mustard)
	pillow(s, CFrame.new(25, 32, 1) * CFrame.Angles(rad(-24), rad(8), rad(7)), 11, { c = rgb(196, 92, 72), m = M.Fabric })
	-- knitted throw over one arm
	for i = 0, 6 do
		local look = if i % 2 == 0 then L.linen else Kit.paint(L.linen, rgb(150, 176, 164))
		s:rod(v3(-52, 34.8, -14 + i * 3), v3(-52, 34.8, -11 + i * 3), 5, look)
		s:span(-57.2, 17, -14 + i * 3, -56.2, 34.8, -11 + i * 3, look)
	end
	-- reading chair by the books
	local chair = sofa(root, CFrame.new(302, 0, -62) * CFrame.Angles(0, rad(140), 0), 46, 7, L.velvet, "Armchair", 1)
	pillow(chair, CFrame.new(0, 26, 3) * CFrame.Angles(rad(-18), 0, 0.1), 13, L.linen)
	-- teddy on the sofa
	local t = s:group("Teddy", CFrame.new(-18, 27.6, -1) * CFrame.Angles(0, math.pi, 0))
	local fur: Look = { c = rgb(188, 134, 80), m = M.Fabric }
	local pale: Look = { c = rgb(230, 194, 142), m = M.Fabric }
	t:egg(v3(8, 9, 7), v3(0, 4.4, 0), fur)
	t:egg(v3(5, 6, 2), v3(0, 4.2, 2.9), pale)
	t:ball(v3(0, 10.8, 0), 3.7, fur)
	t:egg(v3(3.6, 2.8, 2.4), v3(0, 10, 3.1), pale)
	t:ball(v3(0, 10.6, 4.3), 0.6, L.black)
	for _, x in { -1, 1 } do
		t:ball(v3(x * 2.9, 13.8, 0), 1.5, fur)
		t:ball(v3(x * 2.9, 13.8, 0.9), 0.9, pale)
		t:ball(v3(x * 1.4, 11.7, 3.3), 0.45, L.black)
		t:egg(v3(3, 6.4, 3), CFrame.new(x * 4.6, 5.6, 1) * CFrame.Angles(0.5, 0, x * 0.7), fur)
		t:egg(v3(3.6, 3.6, 7.4), CFrame.new(x * 3, 1.4, 4) * CFrame.Angles(0, x * 0.3, 0), fur)
		t:rod(v3(x * 3.7, 1.5, 7.3), v3(x * 3.8, 1.5, 7.8), 1.3, pale)
	end
	t:box(v3(4.4, 1.6, 0.7), v3(0, 7.8, 3), L.red)

	-- coffee table
	local c = root:group("CoffeeTable", v3(224, 0, -22))
	c:span(-31, 14.6, -12, 31, 17, 12, L.oak, { q = true })
	c:span(-30, 12.4, -11, 30, 14.6, 11, Kit.shade(L.oak, 0.82))
	for _, x in { -27, 27 } do
		for _, z in { -8.6, 8.6 } do
			c:lathe(v3(x, 0, z), { { 1.2, 2 }, { 1.8, 4 }, { 1.4, 6.6 } }, L.oak, { q = true })
		end
	end
	c:span(-28, 3.4, -9.4, 28, 4.6, 9.4, Kit.shade(L.oak, 0.9))
	Props.bookStack(c, v3(-12, 4.6, 0), 3, 14, 10)
	local h = Props.bookStack(c, v3(-17, 17, -2), 3, 15, 11, true)
	Props.teacup(c, v3(-17, 17 + h, -2), 0.6)
	c:span(6, 17, -7, 24, 17.7, 7, L.brass)
	c:span(7, 17.7, -6, 23, 17.9, 6, L.walnut)
	Props.candle(c, v3(11, 17.9, 0), 0.9)
	Props.candle(c, v3(18, 17.9, 2), 0.66)
	for i = 0, 3 do
		c:cyl(v3(1 + (i % 2) * 4.6, 17 + math.floor(i / 3), 5 - (i % 3) * 1.6), 2, 0.8, { c = rgb(212, 156, 88), m = M.Sand })
	end
	c:box(v3(2.6, 0.9, 9), CFrame.new(-2, 17.4, -6) * CFrame.Angles(0, 0.5, 0), L.black)

	-- the console behind the sofa carries the railway
	local n = root:group("Console")
	n:span(148, 28, 52, 292, 30, 66, L.walnut, { q = true })
	n:span(150, 25, 53, 290, 28, 65, L.walnut, { q = true })
	for i = 0, 5 do
		Props.panel(n:at(CFrame.new(0, 0, 65)), 151 + i * 23.2, 172.6 + i * 23.2, 25.2, 27.8, 0, L.walnut, 0.7)
		n:ball(v3(161.8 + i * 23.2, 26.5, 66.6), 0.6, L.brass)
	end
	for _, x in { 152, 288 } do
		for _, z in { 54.4, 63.6 } do
			n:lathe(v3(x, 0, z), { { 1, 5 }, { 1.4, 1 }, { 1.1, 12 }, { 1.6, 1.4 }, { 1.3, 5.6 } }, L.walnut, { q = true })
		end
	end
	-- drum table with a game of chess inside the railway curve
	local g = Railway.GamesTable
	local r = root:group("GamesTable", v3(g.x, 0, g.z))
	r:cyl(v3(0, 28.4, 0), g.r, 1.6, L.mahogany, { q = true })
	r:cyl(v3(0, 24.6, 0), g.r - 1.4, 3.8, Kit.shade(L.mahogany, 0.85), { q = true })
	r:cyl(v3(0, 29.96, 0), g.r - 2.4, 0.08, Kit.paint(L.velvet, rgb(52, 92, 70)))
	r:lathe(Vector3.zero, { { 5, 3 }, { 3, 5 }, { 4.4, 6 }, { 3.2, 8 }, { 6, 2.6 } }, L.mahogany, { q = true })
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.6
		local dir = v3(math.cos(a), 0, math.sin(a))
		r:bar(dir * 3 + v3(0, 6, 0), dir * 17 + v3(0, 1.4, 0), 3, 2.6, L.mahogany)
		r:ball(dir * 17 + v3(0, 1.4, 0), 1.8, L.brass)
		r:rod(dir * (g.r - 1.6) + v3(0, 26.4, 0), dir * (g.r - 0.9) + v3(0, 26.4, 0), 0.9, L.brass)
	end
	local b = r:group("Chess", CFrame.new(0, 30.05, 0) * CFrame.Angles(0, 0.4, 0))
	b:span(-12.6, 0, -12.6, 12.6, 1, 12.6, L.walnut)
	b:span(-11.2, 1, -11.2, 11.2, 1.1, 11.2, L.oakLight, { shadow = false })
	for i = 0, 7 do
		for j = 0, 7 do
			if (i + j) % 2 == 0 then
				b:span(-11.2 + i * 2.8, 1.1, -11.2 + j * 2.8, -8.4 + i * 2.8, 1.16, -8.4 + j * 2.8, L.walnut, { shadow = false })
			end
		end
	end
	for i, p in
		{
			{ 0, 0 },
			{ 2, 0 },
			{ 3, 0 },
			{ 4, 1 },
			{ 6, 0 },
			{ 1, 2 },
			{ 5, 2 },
			{ 3, 3 },
			{ 4, 4 },
			{ 2, 5 },
			{ 5, 5 },
			{ 0, 6 },
			{ 6, 6 },
			{ 3, 7 },
			{ 4, 7 },
			{ 7, 7 },
		}
	do
		local look = if p[2] < 4 then L.cream else L.enamel
		local at = v3(-9.8 + p[1] * 2.8, 1.16, -9.8 + p[2] * 2.8)
		local tall = 2 + (i * 3 % 4) * 0.7
		b:lathe(at, { { 1, 0.5 }, { 0.5, tall }, { 0.8, 0.3 } }, look)
		b:ball(at + v3(0, tall + 1.3, 0), 0.65, look)
	end
end

local function fireplace(root: Kit)
	local k = root:group("Fireplace", Kit.wallFrame(v3(384, 0, 0), -Vector3.xAxis)) -- local x = z, z = distance from the wall
	local out = L.forest
	local face, inner = 46, 41 -- breast front, inside of its front wall
	-- chimney breast: front with the hearth and the upper niche, sides with the log store and upper niches
	k:wall(-40, 40, 0, 120, inner, face, { { -24, 0, 24, 40 }, { -18, 76, 18, 108 } }, out)
	for _, s in { -1, 1 } do
		local side = k:at(CFrame.new(s * 40, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)) -- local x = distance from the wall
		local z0, z1 = if s < 0 then -4 else 0, if s < 0 then 0 else 4
		local holes = { { 4, 76, 38, 108 } }
		if s < 0 then
			table.insert(holes, { 4, 2, 38, 50 })
		end
		side:wall(0, inner, 0, 120, z0, z1, holes, out)
		for _, h in holes do -- white frames round the holes
			k:span(s * 40, h[2] - 1.6, h[1] - 1.6, s * 41.4, h[2], h[3] + 1.6, L.white)
			k:span(s * 40, h[4], h[1] - 1.6, s * 41.4, h[4] + 1.6, h[3] + 1.6, L.white)
			k:span(s * 40, h[2], h[1] - 1.6, s * 41.4, h[4], h[1], L.white)
			k:span(s * 40, h[2], h[3], s * 41.4, h[4], h[3] + 1.6, L.white)
		end
	end
	-- sooty brick inside
	k:span(-36, 0, 0, 36, 118, 0.8, L.soot, { q = true })
	k:span(-36, 0, 0, 36, 1.4, face, L.slate, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * 36, 40, 1, s * 35.4, 74, inner, L.soot)
		k:span(s * 36, 108, 1, s * 35.4, 118, inner, L.soot)
	end
	k:span(36, 0, 1, 35.4, 40, inner, L.soot)
	k:span(-36, 40, inner, 36, 74, inner - 0.6, L.soot)
	for i = 0, 8 do -- iron rungs for the sweep, up the back
		k:rod(v3(-4, 24 + i * 9, 2.2), v3(4, 24 + i * 9, 2.2), 0.5, L.iron)
	end
	-- fire basket, logs and embers, low at the back
	local f = k:group("Fire", v3(0, 1.4, 9))
	for _, x in { -13, 13 } do
		f:rod(v3(x, 0, 5), v3(x, 9, 5), 0.8, L.iron)
		f:ball(v3(x, 10, 5), 1.5, L.brass)
		f:rod(v3(x, 2, 5), v3(x, 2, -6), 0.7, L.iron)
	end
	for i = 0, 4 do
		f:rod(v3(-13, 2 + i * 1.3, 5), v3(13, 2 + i * 1.3, 5), 0.35, L.iron)
	end
	f:egg(v3(24, 4, 9), v3(0, 3, 0), L.ember, { name = "FireEmbers" })
	local bark: Look = { c = rgb(74, 52, 40), m = M.Wood }
	f:rod(v3(-11, 5, -2), v3(10, 5.4, 1), 2.1, bark)
	f:rod(v3(-9, 5, 2.6), v3(11, 6, -2), 1.9, bark)
	f:rod(v3(-6, 8.2, -1), v3(8, 8, 2), 1.7, bark)
	for i = 0, 6 do
		f:egg(
			v3(2.4, 4.4 + (i % 3) * 1.6, 1.6),
			v3(-9 + i * 3, 8.6 + (i % 2), 0.6 - (i % 3)),
			if i % 2 == 0 then L.ember else Kit.paint(L.ember, rgb(255, 186, 74)),
			{ name = "Flame" }
		)
	end
	local glow = f:ball(v3(0, 9, 4), 0.5, L.ember, { name = "FireLight" })
	local light = f:lamp(glow, 60, 2.2, rgb(255, 140, 62), true)
	light:SetAttribute("RoomLight", nil) -- the fire stays fire-coloured
	light.Name = "FireLight"

	-- marble surround, mantel and hearth
	local m = L.marble
	for _, s in { -1, 1 } do
		k:span(s * 24, 1.4, face, s * 33, 40, face + 3, m, { q = true })
		k:span(s * 25.6, 6, face + 3, s * 31.4, 36, face + 3.8, m)
		k:span(s * 23, 0, face, s * 34, 5, face + 4.4, m)
		k:span(s * 24.6, 36, face, s * 32.4, 44, face + 6, m)
		k:rod(v3(s * 28.5, 41, face + 6), v3(s * 28.5, 41, face + 6.6), 2.4, m)
	end
	k:span(-33, 40, face, 33, 44, face + 3.6, m, { q = true })
	k:span(-9, 40.4, face + 3.6, 9, 43.6, face + 4.6, m)
	k:span(-37, 44, 38, 37, 45.4, face + 8, m, { q = true })
	k:span(-38.6, 45.4, 40, 38.6, 47, face + 9.6, m, { q = true })
	k:span(-33.8, 0, face, 33.8, 2, face + 20, L.slate, { q = true })
	k:span(-35, 0, face, 35, 1, face + 21, m)
	-- fender rail and tools
	k:rod(v3(-30, 5, face + 19), v3(30, 5, face + 19), 0.6, L.brass)
	for _, x in { -30, -10, 10, 30 } do
		k:rod(v3(x, 2, face + 19), v3(x, 5, face + 19), 0.45, L.brass)
	end
	local tools = k:group("FireTools", v3(39, 0, face + 7))
	tools:lathe(Vector3.zero, { { 3.6, 1 }, { 0.6, 25 } }, L.brass)
	tools:ball(v3(0, 27, 0), 1.3, L.brass)
	for _, s in { -1, 1 } do
		tools:rod(v3(s * 2.4, 5, 0), v3(s * 2, 23, 0), 0.4, L.iron)
		tools:box(v3(3, 4, 0.7), v3(s * 2.4, 5, 0), L.iron)
	end
	-- on the mantel: clock in the middle and candles
	local top = k:group("Mantel", v3(0, 47, face + 4))
	top:span(-6, 0, -3, 6, 2, 3, L.walnut)
	top:span(-5, 2, -2.6, 5, 11, 2.6, L.walnut)
	top:egg(v3(10, 6, 5.2), v3(0, 11, 0), L.walnut)
	Props.clock(top:at(v3(0, 0, 2.6)), 0, 7.4, 3.9, L.brass)
	Props.candle(top, v3(-11, 0, 0), 0.9)
	Props.candle(top, v3(11, 0, 0), 0.9)
	Props.picture(k:at(CFrame.new(0, 0, face)), 0, 66, 34, 11, "sea")
	-- frame round the front niche
	for _, s in { -1, 1 } do
		k:span(s * 18, 74.4, face, s * 19.8, 109.6, face + 1.4, L.white)
	end
	k:span(-19.8, 108, face, 19.8, 109.8, face + 1.4, L.white)
	k:span(-21, 74, face, 21, 76, face + 3, L.white)
	k:span(-41, 115, inner - 0.4, 41, 120, face + 3, L.white)
	-- log basket by the hearth
	local basket = k:group("Logs", v3(56, 0, 26))
	basket:lathe(Vector3.zero, { { 9, 2 }, { 10, 8 }, { 10.6, 1.6 } }, { c = rgb(164, 118, 70), m = M.WoodPlanks }, { q = true })
	for i = 0, 5 do
		local x, y = -8 + (i % 3) * 5, 12 + math.floor(i / 3) * 3.4
		basket:rod(v3(x, y, -7), v3(x + 2, y + 1, 8), 2, if i % 2 == 0 then bark else L.oakDark)
	end
end

local function bookcase(root: Kit, x0: number, x1: number, bays: number)
	local k = root:group("Bookcase", v3(0, 0, -120))
	local look = L.walnut
	local d, top = 15, 102
	k:span(x0 + 0.1, 0.1, 0, x1 - 0.1, top, 1, Kit.shade(look, 0.7), { q = true })
	k:span(x0, 0, 0, x1, 24, d + 2, look, { q = true })
	k:span(x0 - 0.6, 24, 0, x1 + 0.6, 25.4, d + 3, look)
	k:span(x0 - 0.6, 0, 0, x1 + 0.6, 4, d + 2.8, look)
	local w = (x1 - x0) / bays
	for b = 0, bays do
		local x = math.clamp(x0 + b * w, x0 + 0.8, x1 - 0.8)
		k:span(x - 0.8, 25.4, 0, x + 0.8, top, d, look, { q = true })
		k:span(x - 1.2, 25.4, d, x + 1.2, top, d + 0.7, look)
	end
	for b = 0, bays - 1 do
		local a, e = x0 + b * w + 0.8, x0 + (b + 1) * w - 0.8
		local mid = (a + e) / 2
		Props.panel(k, a + 0.6, mid - 0.2, 5, 23.4, d + 2, look, 2.2)
		Props.panel(k, mid + 0.2, e - 0.6, 5, 23.4, d + 2, look, 2.2)
		Props.knob(k, mid - 1.6, 15, d + 3.2)
		Props.knob(k, mid + 1.6, 15, d + 3.2)
		for s = 0, 5 do
			local y = 25.4 + s * 12.7
			if s > 0 then
				k:span(a, y - 1, 1, e, y, d - 0.4, look, { q = true })
			end
			local style = (b * 5 + s * 3) % 7
			if style == 2 then
				Props.books(k, a, a + (e - a) * 0.5, y, 2, 9.4, 10.6)
				Props.canister(k, v3(e - 6, y, 8), 3, 7, if s % 2 == 0 then "blue" else "copper")
			elseif style == 5 then
				Props.books(k, mid, e, y, 2, 9.4, 10.6)
				local h = Props.bookStack(k, v3(a + 7, y, 7.4), 2, 10, 8)
				k:ball(v3(a + 7, y + h + 2, 7.4), 2, L.brass)
			else
				Props.books(k, a, e, y, 2, 9.4, 10.6)
			end
		end
	end
	k:span(x0 - 1, top, 0, x1 + 1, top + 1.6, d + 1.6, look, { q = true })
	k:span(x0 - 2, top + 1.6, 0, x1 + 2, top + 2.8, d + 2.8, look)
end

local function television(root: Kit)
	local k = root:group("Television", v3(224, 0, 0))
	local toys = { L.red, L.blue, L.yellow, L.green }
	-- long low cabinet, standing out from the wall
	k:span(-46, 4, -100, 46, 18.6, -78, L.walnut, { q = true })
	k:span(-47, 18.6, -101, 47, 20, -77, L.walnut, { q = true })
	for _, x in { -42, 42 } do
		for _, z in { -97, -81 } do
			k:lathe(v3(x, 0, z), { { 1, 2 }, { 1.4, 2 } }, L.brass)
		end
	end
	for i = 0, 3 do
		local a = -45 + i * 22.6
		if i == 1 or i == 2 then
			k:span(a, 5.4, -78.4, a + 22, 17.6, -77.8, L.black, { shadow = false })
			k:span(a, 11.2, -84, a + 22, 12, -77.4, L.walnut, { shadow = false })
			k:box(v3(15, 3, 8), v3(a + 11, 13.6, -80), L.enamel)
			k:box(v3(1, 0.5, 0.2), v3(a + 6, 13.6, -75.9), L.ember)
			for j = 0, 5 do
				k:span(a + 2 + j * 3, 5.6, -80, a + 4.6 + j * 3, 10.8, -77.2, toys[(i + j) % 4 + 1], { shadow = false })
			end
		else
			for j = 0, 9 do
				k:span(a + 0.6 + j * 2.1, 5.4, -78, a + 2 + j * 2.1, 17.6, -77.2, L.walnut, { shadow = false })
			end
		end
	end
	-- the set
	k:span(-42, 23, -93.4, 42, 71, -90.6, L.black, { q = true })
	k:span(-40.6, 24.6, -90.6, 40.6, 69.6, -90.3, { c = rgb(22, 30, 42), m = M.Glass, r = 0.18 }, { name = "Screen" })
	k:span(-30, 30, -96, 30, 60, -93.4, L.black, { q = true })
	for i = 0, 8 do
		k:span(-26 + i * 6, 34, -96.2, -23 + i * 6, 35.4, -96, Kit.shade(L.steel, 0.5), { shadow = false })
	end
	for _, s in { -1, 1 } do
		k:bar(v3(s * 24, 20, -86), v3(s * 24, 23.6, -92), 2, 1, L.steel)
		k:bar(v3(s * 24, 20, -98), v3(s * 24, 23.6, -92), 2, 1, L.steel)
	end
	k:span(-22, 20, -83, 22, 22.6, -79.6, L.black)
	k:span(8, 46, -96.5, 26, 56, -96, L.steel, { shadow = false })
	k:span(9, 47, -96.6, 25, 51, -96.5, L.cream, { shadow = false })
	for i, look in { L.ember, L.warm, Kit.paint(L.warm, rgb(120, 230, 150)) } do
		k:rod(v3(-30 + i * 4, 52, -96), v3(-30 + i * 4, 52, -96.6), 0.8, look)
	end
	for i = 0, 3 do -- cables behind, tidy enough
		k:rod(v3(-12 + i * 5, 34, -96.4), v3(-16 + i * 9, 3, -118), 0.4, ({ L.black, L.red, L.black, L.blue })[i + 1])
	end
	k:span(-20, 1, -119.6, 16, 4, -117, L.cream)
	local w = root:group("PicturesNorth", Kit.wallFrame(v3(0, 0, -120), Vector3.zAxis))
	Props.picture(w, 224, 95, 42, 22, "hills")
	Props.picture(w, 180, 92, 16, 20, "flower", L.oakDark)
	Props.picture(w, 268, 92, 16, 20, "flower", L.oakDark)
	Props.picture(w, 180, 60, 18, 14, "sea")
	Props.picture(w, 268, 60, 18, 14, "hills")
end

local function piano(root: Kit)
	local k = root:group("Piano", Kit.wallFrame(v3(64, 0, -85), Vector3.xAxis)) -- local x = -z
	local w: Look = { c = rgb(74, 40, 26), m = M.Wood, r = 0.16 }
	k:span(-29, 3, 1, 29, 48, 14, w, { q = true })
	k:span(-30, 48, 0.6, 30, 50, 16, w, { q = true })
	k:span(-29, 0, 2, 29, 3, 15, w)
	k:span(-28, 23, 14, 28, 26, 25, w, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * 29, 0, 1, s * 27, 30, 26, w, { q = true })
		k:lathe(v3(s * 26.6, 0, 23.4), { { 1.4, 2 }, { 1.1, 9 }, { 1.7, 2 }, { 1.4, 10 } }, w, { q = true })
	end
	k:span(-27, 26, 14, 27, 30.4, 15.6, w)
	for i = 0, 34 do
		k:span(-26.6 + i * 1.52, 26, 15.4, -25.16 + i * 1.52, 27, 24.2, L.china, { shadow = false })
		local o = i % 7
		if o ~= 2 and o ~= 6 and i < 34 then
			k:span(-25.6 + i * 1.52, 27, 15.4, -24.7 + i * 1.52, 27.7, 20.6, L.enamel, { shadow = false })
		end
	end
	Props.panel(k, -26, -9, 31, 46, 14, w, 1.6)
	Props.panel(k, 9, 26, 31, 46, 14, w, 1.6)
	Props.panel(k, -26, 26, 5, 21, 14, w, 2)
	-- music
	k:bar(v3(-8, 33, 15.4), v3(8, 33, 15.4), 1.4, 0.6, w)
	for _, s in { -1, 1 } do
		k:box(v3(7.6, 10.4, 0.2), CFrame.new(s * 3.9, 38.4, 15.4) * CFrame.Angles(rad(-10), rad(s * -4), 0), L.cream)
		for i = 0, 4 do
			k:box(
				v3(6, 0.24, 0.1),
				CFrame.new(s * 3.9, 42 - i * 1.8, 14.9 + i * 0.32) * CFrame.Angles(rad(-10), 0, 0),
				L.black,
				{ shadow = false }
			)
		end
		Props.candle(k, v3(s * 22, 50, 8), 0.8)
		k:span(s * 3.4, 1, 14, s * 1.6, 1.8, 18, L.brass)
	end
	-- stool
	local s = k:group("Stool", v3(0, 0, 38))
	s:cyl(v3(0, 17, 0), 8, 2, w, { q = true })
	s:egg(v3(15, 4, 15), v3(0, 19.4, 0), { c = rgb(142, 48, 46), m = M.Fabric })
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		s:rod(v3(math.cos(a) * 7.4, 0, math.sin(a) * 7.4), v3(math.cos(a) * 5, 17, math.sin(a) * 5), 0.9, w)
	end
end

local function gramophone(root: Kit)
	local k = root:group("Sideboard", Kit.wallFrame(v3(64, 0, 80), Vector3.xAxis)) -- local x = 80 - z
	local w = L.mahogany
	k:span(-31, 4, 0.6, 31, 28, 19, w, { q = true })
	k:span(-32, 28, 0, 32, 30, 20.4, w, { q = true })
	for _, x in { -28, 28 } do
		k:lathe(v3(x, 0, 16), { { 1.2, 2 }, { 1.8, 2 } }, w)
		k:lathe(v3(x, 0, 4), { { 1.2, 2 }, { 1.8, 2 } }, w)
	end
	for i = 0, 3 do
		local a = -30.4 + i * 15.3
		Props.panel(k, a, a + 14.7, 5, 20, 19, w, 2)
		Props.panel(k, a, a + 14.7, 21, 27.4, 19, w, 1.2)
		Props.knob(k, a + 7.3, 24.2, 20)
		Props.knob(k, if i % 2 == 0 then a + 13.4 else a + 1.3, 13, 20.2)
	end
	local g = k:group("Gramophone", CFrame.new(15, 30, 10) * CFrame.Angles(0, rad(-28), 0))
	g:span(-7.4, 0, -7.4, 7.4, 1, 7.4, L.oakDark)
	g:span(-6.8, 1, -6.8, 6.8, 6.6, 6.8, L.oak, { q = true })
	g:span(-7.4, 6.6, -7.4, 7.4, 7.4, 7.4, L.oakDark)
	g:cyl(v3(0, 7.4, 0.4), 6, 0.6, L.black)
	g:cyl(v3(0, 8, 0.4), 1.9, 0.08, L.red)
	g:cyl(v3(0, 8, 0.4), 0.3, 0.7, L.brass)
	g:rod(v3(7, 4, 0), v3(10, 4, 0), 0.4, L.brass)
	g:rod(v3(10, 4, 0), v3(10, 6.4, 0), 0.4, L.brass)
	-- horn: rings that swell out of the back towards the room
	local path = {
		v3(0, 9, -7),
		v3(0, 13, -8),
		v3(0, 16.6, -6.6),
		v3(0, 19, -3.6),
		v3(0, 21, 0),
		v3(0, 22.8, 3.6),
		v3(0, 24.2, 6.6),
		v3(0, 25.2, 8.8),
	}
	local radii = { 0.9, 1.2, 1.7, 2.4, 3.5, 5.1, 7.4 }
	for i = 1, #path - 1 do
		local dir = (path[i + 1] - path[i]).Unit
		g:rod(path[i] - dir * 0.3, path[i + 1] + dir * 0.3, radii[i], L.brass)
	end
	local mouth = path[8]
	local into = (path[7] - mouth).Unit
	g:hoop(Kit.along(mouth + into * 0.01, mouth - into * 0.01), 8.6, 1.6, 18, L.brass)
	for i, r in { 7.2, 4.4, 2 } do
		g:rod(mouth - into * (0.3 + i * 0.12), mouth + into * 0.2, r, Kit.shade(L.brass, 0.9 - i * 0.22))
	end
	-- records and a lamp
	local sleeves = { L.red, L.cream, L.velvet, L.mustard, L.navy }
	for i = 0, 7 do
		k:box(v3(1.1, 12, 12), CFrame.new(-6 + i * 1.3, 36, 9) * CFrame.Angles(0, 0, rad(-4)), sleeves[i % 5 + 1])
	end
	Props.tableLamp(k, v3(-23, 30, 9), 0.95, Kit.paint(L.china, rgb(196, 98, 66)), 0.8)
end

local function windows(root: Kit)
	-- window ledge that carries the railway. Local x = -x.
	local k = root:group("WindowLedge", Kit.wallFrame(v3(0, 0, 120), -Vector3.zAxis))
	k:span(-350, 0, 0, -118, 28.4, 16.6, L.forestTrim, { q = true })
	k:span(-351, 28.4, 0, -117, 30, 18, L.oak, { q = true })
	k:span(-350.6, 0, 0, -117.4, 4, 17.6, L.forestTrim)
	for i = 0, 9 do
		local a = -349 + i * 23.1
		Props.panel(k, a, a + 22, 5, 27.6, 16.6, L.forestTrim, 3)
		if i % 2 == 0 then
			Props.knob(k, a + 11, 25.8, 17.4)
		end
	end
	-- curtains on brass poles
	for _, w in { { -212, -104 }, { -344, -236 } } do
		k:rod(v3(w[1] - 12, 114, 4.4), v3(w[2] + 12, 114, 4.4), 1, L.brass)
		for _, x in { w[1] - 12.6, w[2] + 12.6 } do
			k:ball(v3(x, 114, 4.4), 2, L.brass)
		end
		Props.drape(k, w[1] - 11, w[1] + 5, 30, 113, 2.6, L.curtain, 5)
		Props.drape(k, w[2] - 5, w[2] + 11, if w[2] == -104 then 1 else 30, 113, 2.6, L.curtain, 5)
		for _, x in { w[1] - 3, w[2] + 3 } do
			k:rod(v3(x - 7.4, 54, 4.6), v3(x + 7.4, 54, 4.6), 1.5, L.mustard)
		end
		for i = 0, 11 do
			local x = if i < 6 then w[1] - 10 + i * 2.8 else w[2] - 4 + (i - 6) * 2.8
			k:rod(v3(x - 0.25, 114, 4.4), v3(x + 0.25, 114, 4.4), 1.7, L.brass)
		end
	end
	Props.picture(k, -224, 70, 12, 26, "flower")
	-- small things right against the glass, clear of the trains
	local pots = { L.chinaBlue, L.terracotta, L.brass }
	for i, x in { 140, 152, 196, 262, 330 } do
		k:lathe(v3(-x, 30, 2), { { 1.1, 0.6 }, { 1.5, 2 }, { 1, 1 } }, pots[i % 3 + 1])
	end
end

local function fan(root: Kit)
	-- everything that turns is in FanBlades, pivot on the axle; tip radius 32 (Config.Match.RoomEvents.fan)
	local still = root:group("Fan", v3(224, 0, 0))
	still:lathe(v3(0, 116, 0), { { 3, 1.4 }, { 5, 1.4 }, { 6.4, 1.2 } }, L.brass)
	still:cyl(v3(0, 106, 0), 0.9, 11, L.brass)
	still:lathe(v3(0, 103.4, 0), { { 5, 1.2 }, { 4, 2 }, { 2, 1.4 } }, L.brass)
	local f = root:group("FanBlades", v3(224, 101, 0))
	local hub = f:cyl(v3(0, -1.4, 0), 5.4, 3.4, L.brass, { name = "Hub" })
	for i = 0, 4 do
		local spin = CFrame.Angles(0, i * math.pi * 2 / 5, 0)
		f:box(v3(1.8, 0.7, 7), spin * CFrame.new(0, 0, 7.4), L.brass)
		f:box(v3(8.8, 0.8, 18), spin * CFrame.new(0, 0, 18.6) * CFrame.Angles(0, 0, rad(10)), L.oakDark, { name = "Blade" })
		f:cyl((spin * CFrame.new(0, -0.3, 27.6)).Position, 4.4, 0.7, L.oakDark)
	end
	(f.parent :: Model).PrimaryPart = hub
	still:cyl(v3(0, 98.4, 0), 6.4, 1.2, L.brass)
	for i = 0, 2 do
		still:cyl(v3(0, 97.4 - i * 1.2, 0), 6 - i * 1.3, 1.25, L.shade, { light = true })
	end
	local bulb = still:ball(v3(0, 93.6, 0), 1, L.bulb, { light = true })
	still:lamp(bulb, 60, 1.2)
end

local function sconce(p: Kit, x: number, y: number, bright: number)
	p:rod(v3(x, y, 0), v3(x, y, 0.9), 2.6, L.brass)
	p:rod(v3(x, y, 0.9), v3(x, y + 1.4, 5), 0.5, L.brass)
	p:cyl(v3(x, y + 1.4, 5), 1.7, 0.6, L.brass)
	for i = 0, 2 do
		p:cyl(v3(x, y + 2 + i * 1.8, 5), 2.2 + i * 0.6, 1.82, L.shade, { light = true })
	end
	local bulb = p:ball(v3(x, y + 5, 5), 0.7, L.bulb, { light = true })
	p:lamp(bulb, 54, bright)
end

local function corners(root: Kit)
	-- floor lamp behind the reading chair
	local k = root:group("FloorLamp", v3(334, 0, -90))
	k:lathe(Vector3.zero, { { 7, 1.4 }, { 5, 1 }, { 0.8, 56 } }, L.brass, { q = true })
	for i = 0, 5 do
		k:cyl(v3(0, 56 + i * 2.2, 0), 11 - i * 0.9, 2.24, Kit.shade(L.shade, 0.94), { light = true, q = i == 2 })
	end
	k:cyl(v3(0, 55.6, 0), 11.2, 0.6, L.mustard)
	local b = k:ball(v3(0, 60, 0), 1.2, L.bulb, { light = true })
	k:lamp(b, 60, 1.2)
	-- globe in the south-east corner
	local g = root:group("Globe", v3(364, 0, 98))
	g:lathe(Vector3.zero, { { 8, 1.4 }, { 1.8, 10 }, { 3, 2 }, { 1.4, 12 } }, L.walnut, { q = true })
	g:ball(v3(0, 37, 0), 11, { c = rgb(96, 148, 168), m = M.SmoothPlastic, r = 0.08 }, { q = true })
	local land: Look = { c = rgb(196, 170, 104), m = M.SmoothPlastic }
	for i = 0, 11 do
		local a, u = i * 2.4, 0.86 - i * 0.155
		local ring = math.sqrt(1 - u * u)
		local dir = v3(math.cos(a) * ring, u, math.sin(a) * ring)
		g:egg(
			v3(7 + i % 4, 6 + i % 3, 1.6),
			Kit.along(v3(0, 37, 0) + dir * 10, v3(0, 37, 0) + dir * 11),
			if i % 3 == 0 then L.green else land
		)
	end
	g:hoop(CFrame.new(0, 37, 0) * CFrame.Angles(0, 0.8, rad(23)), 12.6, 1, 22, L.brass)
	-- tall plant by the arch
	Props.plant(root, v3(76, 0, 41), 1.0, "bush", Kit.paint(L.china, rgb(70, 104, 96)))
	-- toys on the floor
	local toys = root:group("Toys", v3(258, 0.7, -66))
	for i, p in { { 0, 0, 0 }, { 7, 0, 2 }, { 3, 6, 1 }, { -8, 0, 6 }, { 14, 0, -4 } } do
		Props.toyBlock(toys, CFrame.new(p[1], 3 + p[2], p[3]) * CFrame.Angles(0, i * 0.7, 0), 6, i)
	end
	toys:ball(v3(-22, 5, 4), 5, L.yellow)
	toys:hoop(CFrame.new(-22, 5, 4) * CFrame.Angles(0.4, 0.3, 0), 4.7, 0.9, 16, L.red)
	local east = root:group("SconceEast", Kit.wallFrame(v3(384, 0, 0), -Vector3.xAxis))
	sconce(east, 52, 66, 0.9)
	Props.picture(east, 82, 74, 34, 26, "hills")
	Props.picture(east, -72, 58, 24, 30, "flower")
	Props.picture(east, -72, 94, 24, 14, "sea", L.oakDark)
	sconce(east, 111, 66, 0.7)
	local west = root:group("SconceWest", Kit.wallFrame(v3(64, 0, 0), Vector3.xAxis))
	sconce(west, -50, 62, 0.8)
	Props.picture(west, -82, 82, 26, 32, "flower")
	Props.picture(west, 50, 66, 10, 14, "sea", L.oakDark)
end

function Living.build(root: Kit)
	rug(root)
	seating(root)
	fireplace(root)
	bookcase(root, 96, 154, 2)
	bookcase(root, 294, 384, 3)
	television(root)
	piano(root)
	gramophone(root)
	windows(root)
	fan(root)
	corners(root)
end

return Living
