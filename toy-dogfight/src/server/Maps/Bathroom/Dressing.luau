--!strict
-- The dressing room: still dry, thanks to the towel dam. Somebody was getting ready for a very grand party.
local Server = script.Parent.Parent.Parent
local Kit = require(Server.House.Kit)
local Props = require(Server.House.Props)
local P = require(script.Parent.Pieces)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L, C = P.L, P.C
local FINE, SOLID, HULL = P.FINE, P.SOLID, P.HULL
local FLOOR = 20

local Dressing = {}

local rose: Look = { c = rgb(112, 52, 48), m = M.Leather, r = 0.05 }
local wool: Look = { c = rgb(108, 48, 44), m = M.Carpet }

-- Basket on its side, open at both ends: a wicker cave with fairy lights
local function basket(k: Kit)
	local g = k:group("LaundryBasket", v3(-268, 50, -60))
	local r = 28
	for i = 0, 11 do
		local a = i * math.pi / 6 + math.pi / 12
		g:box(
			v3(2 * (r + 2) * math.tan(math.pi / 12) + 0.2, 1.4, 62),
			CFrame.Angles(0, 0, a) * CFrame.new(0, r + 1, 0),
			Kit.shade(C.wickerDark, 0.86),
			SOLID
		)
		for j = 0, 8 do -- the weave: over, under, over
			local over = (i + j) % 2 == 0
			g:box(
				v3(8.4, if over then 3.6 else 2.4, 5.9),
				CFrame.Angles(0, 0, a + (if over then 0 else 0.03)) * CFrame.new((j % 2 - 0.5) * 5.6, r + 1, -26.6 + j * 6.65),
				Kit.shade(C.wicker, (if over then 1.04 else 0.88) + i % 3 * 0.03),
				FINE
			)
			g:box(
				v3(6, if over then 2.4 else 3.6, 5.9),
				CFrame.Angles(0, 0, a) * CFrame.new((0.5 - j % 2) * 9, r + 1, -26.6 + j * 6.65),
				Kit.shade(C.wicker, (if over then 0.88 else 1.04) + i % 2 * 0.03),
				FINE
			)
		end
		-- the uprights, over and under the weave
		g:box(v3(2, 1.3, 64), CFrame.Angles(0, 0, a + math.pi / 12) * CFrame.new(0, r + 2.4, 0), C.wickerDark, FINE)
	end
	for _, z in { -31.6, 31.6 } do
		g:hoop(CFrame.new(0, 0, z), r + 1, 5, 16, C.wickerDark, FINE)
	end
	-- the lid has rolled against the wall
	local lid = k:group("BasketLid", CFrame.new(-342, 47, 2) * CFrame.Angles(0, math.pi / 2 - 0.1, 0) * CFrame.Angles(-0.2, 0, 0))
	lid:rod(v3(0, 0, -1), v3(0, 0, 1.4), 27, C.wicker, FINE)
	for i = 1, 4 do
		lid:hoop(CFrame.new(0, 0, 1.6), i * 6.4, 1.6, 14, if i % 2 == 0 then C.wickerDark else C.wicker, FINE)
	end
	lid:hoop(CFrame.new(0, 0, 2.4) * CFrame.Angles(0.4, 0, 0), 5, 1.4, 8, C.wickerDark, FINE, -90, 90)
	-- inside: socks nobody could find a partner for, and lights along the top
	local colors = { rgb(255, 206, 128), rgb(255, 196, 112), rgb(255, 214, 150), rgb(255, 200, 120) }
	for i = 0, 8 do
		local z = -28 + i * 7
		local sag = 23.6 + math.abs(i % 2 - 0.5) * 2.4
		g:ball(v3(-6 + i % 3 * 5, sag, z), 0.9, { c = colors[i % 4 + 1], m = M.Neon }, { shadow = false, light = true })
		if i > 0 then
			g:rod(v3(-6 + (i - 1) % 3 * 5, 23.6 + math.abs((i - 1) % 2 - 0.5) * 2.4 + 0.8, z - 7), v3(-6 + i % 3 * 5, sag + 0.8, z), 0.2, C.ink, FINE)
		end
	end
	g:lamp(g:box(Vector3.one * 0.4, v3(0, 14, 0), C.clear, { shadow = false, name = "LampPool" }), 46, 1.1, rgb(255, 206, 140))
	local function sock(x: number, z: number, turn: number, look: Look, band: Look)
		local s = g:at(CFrame.new(x, -25.8 + math.abs(x) * 0.16, z) * CFrame.Angles(0, turn, 0))
		s:egg(v3(5.4, 3, 13), v3(0, 1, 0), look, FINE)
		s:egg(v3(5, 3, 8), CFrame.new(2.4, 1, -7) * CFrame.Angles(0, -0.9, 0), look, FINE)
		s:rod(v3(0, 1, 3), v3(0, 1, 5), 2.2, band, FINE)
	end
	sock(-9, 16, 0.4, L.red, C.white)
	sock(8, 2, 2, C.towelBlue, C.sand)
	sock(-5, -18, -0.6, C.towelMint, C.coral)
	sock(6, 24, 1.1, C.sand, C.navy)
	-- spilled out in front
	P.towel(k, CFrame.new(-250, FLOOR, -14) * CFrame.Angles(0, 0.5, 0), 20, 5, 16, C.towelRose, C.white)
	k:egg(v3(20, 6, 14), CFrame.new(-288, FLOOR + 1, -16) * CFrame.Angles(0, 0.4, 0), C.white, FINE)
	k:egg(v3(13, 5, 17), CFrame.new(-279, FLOOR + 1.6, -13) * CFrame.Angles(0, -0.3, 0.1), C.towelBlue, FINE)
end

local function vanity(k: Kit)
	-- against the west wall, looking at the door
	local g = k:group("DressingTable", CFrame.new(-352, FLOOR, 42) * CFrame.Angles(0, math.pi / 2, 0)) -- local x = -z, +z into the room
	local wood, dark = C.walnut, C.walnutDark
	for _, s in { -1, 1 } do
		g:span(s * 18, 5, 2, s * 42, 36, 26, wood, SOLID)
		for _, x in { 20.5, 39.5 } do
			for _, z in { 5, 23 } do
				g:lathe(v3(s * x, 0, z), { { 1.6, 1.4 }, { 2.4, 2 }, { 1.8, 1.8 } }, dark, FINE)
			end
		end
		for i = 0, 2 do
			Props.panel(g, s * 30 - 11, s * 30 + 11, 6 + i * 10, 15.4 + i * 10, 26, wood, 1.7)
			Props.knob(g, s * 30, 10.7 + i * 10, 27)
		end
	end
	g:span(-18, 28, 2, 18, 36, 24, wood, HULL)
	Props.panel(g, -17, 17, 28.6, 35.4, 24, wood, 1.5)
	g:span(-44, 36, 0, 44, 38.4, 28, wood, SOLID)
	g:span(-45, 37, 0, 45, 38, 29, dark, FINE)
	-- three mirrors with bulbs, the way film stars have them
	for i, m in { { -31, 17, 0.42, 48 }, { 0, 34, 0, 60 }, { 31, 17, -0.42, 48 } } do
		local w, h = m[2], m[4]
		local f = g:at(CFrame.new(m[1], 38.4, if i == 2 then 3.4 else 6.6) * CFrame.Angles(0, m[3], 0))
		f:span(-w / 2 - 2, 0, -1.4, w / 2 + 2, h, 0.6, dark, HULL)
		f:span(-w / 2, 2.4, 0.4, w / 2, h - 2, 1, C.mirror, FINE)
		f:box(v3(2.6, h * 0.8, 0.14), CFrame.new(-w * 0.16, h * 0.5, 1.04) * CFrame.Angles(0, 0, -0.28), C.mirrorShine, FINE)
		if i == 2 then
			for j = 0, 6 do -- one bulb has gone
				local a = rad(j * 30)
				local p = v3(math.cos(a) * 18.4, h - 10 + math.sin(a) * 13, 1.6)
				f:ball(p, 1.7, if j == 2 then C.porcelainShade else L.bulb, { shadow = false, light = j ~= 2 })
				f:rod(p - v3(0, 0, 2), p - v3(0, 0, 0.8), 1.3, C.brass, FINE)
			end
			for _, s in { -1, 1 } do
				for j = 0, 2 do
					f:ball(v3(s * 18.4, 14 + j * 14, 1.6), 1.7, L.bulb, { shadow = false, light = true })
				end
			end
			f:egg(v3(20, 7, 2), v3(0, h, 0), C.brass, FINE)
		end
	end
	g:lamp(g:box(Vector3.one * 0.4, v3(0, 78, 34), C.clear, { shadow = false, name = "LampPool" }), 56, 1, rgb(255, 222, 170))
	-- on the table: scent, a powder puff that went off, pearls climbing out of their box
	local t = g:at(v3(0, 38.4, 0))
	P.bottle(t, v3(-16, 0, 15), 1.2, "flask", { c = rgb(128, 74, 78), m = M.SmoothPlastic, r = 0.14 }, C.brass, 0.2)
	P.bottle(t, v3(-8.4, 0, 18), 0.85, "square", { c = rgb(66, 104, 100), m = M.SmoothPlastic, r = 0.14 }, C.brass, -0.3)
	P.bottle(t, v3(15, 0, 14), 1, "flask", C.sand, C.porcelain, -0.5)
	t:cyl(v3(4, 0, 19), 5, 3.4, C.towelRose, FINE)
	t:ball(v3(4, 5, 19), 4, C.foamPink, FINE)
	P.suds(t, v3(4, 0.3, 23), 11, 0.6, 7)
	t:span(24, 0, 12, 36, 5, 21, dark, FINE)
	t:box(v3(12, 1, 9), CFrame.new(30, 8.4, 10) * CFrame.Angles(-1.1, 0, 0), dark, FINE)
	for i = 0, 13 do
		t:ball(v3(28 - i * 0.7, 5.4 - math.max(0, i - 4) * 0.62 + (if i < 4 then i * 0.3 else 0), 20 + i * 0.56), 0.85, C.porcelain, FINE)
	end
	t:cyl(v3(-34, 0, 14), 5.4, 0.8, C.brass, FINE)
	-- stool
	local s = k:group("Stool", CFrame.new(-300, FLOOR, 46) * CFrame.Angles(0, 0.4, 0))
	s:cyl(v3(0, 13, 0), 10.4, 4, rose, SOLID)
	s:egg(v3(20, 5, 20), v3(0, 17, 0), rose, FINE)
	s:cyl(v3(0, 11.6, 0), 9.6, 1.6, C.brass, FINE)
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.6
		s:rod(v3(math.cos(a) * 10, 0, math.sin(a) * 10), v3(math.cos(a) * 7.4, 12, math.sin(a) * 7.4), 1.2, dark, FINE)
	end
end

local function wardrobe(k: Kit)
	-- its back is the wall, and the wall has a hole. Open front towards -x
	local g = k:group("Wardrobe")
	local wood, dark = C.walnut, C.walnutDark
	local x0, x1, z0, z1, top = -240, -204, 90, 150, 110
	g:span(x0, 20, z0, x1, 32, z1, wood, SOLID)
	g:span(x0, 32, z0, x1, top, z0 + 5, wood, SOLID)
	g:span(x0, 32, z1 - 5, x1, top, z1, wood, HULL)
	g:span(x0, 94, z0, x1, top, z1, wood, SOLID)
	g:span(x0 - 2, top, z0 - 2, x1, top + 3, z1, dark, SOLID)
	g:span(x0 - 4, top + 3, z0 - 4, x1, top + 5, z1, wood, HULL)
	g:span(x0 - 1.6, 20, z0 - 1.6, x1, 25, z1, dark, FINE)
	-- cornice shell and drawer in the plinth
	for i = -2, 2 do
		g:egg(v3(1.8, 10 - math.abs(i) * 1.6, 3.6), CFrame.new(x0 - 1, 100, 120) * CFrame.Angles(i * 0.42, 0, 0) * CFrame.new(0, 4, 0), C.brass, FINE)
	end
	-- doors flung wide
	for _, s in { -1, 1 } do
		local d = g:at(CFrame.new(x0, 0, if s < 0 then z0 + 1 else z1 - 1) * CFrame.Angles(0, s * -0.42 + math.pi, 0) * CFrame.Angles(0, 0, 0))
		d:span(0, 32, -1, 27, 94, 1, wood, FINE)
		d:span(3, 36, -1.4, 24, 90, 1.4, Kit.shade(wood, 1.14), FINE)
		d:span(6, 40, -1.7, 21, 86, 1.7, wood, FINE)
		d:ball(v3(24.6, 62, 2), 1, C.brass, FINE)
		d:ball(v3(24.6, 62, -2), 1, C.brass, FINE)
	end
	-- rail; clothes pushed to both sides, and soap light from the bathroom in the middle
	g:rod(v3(-220, 90, z0 + 5), v3(-220, 90, z1 - 5), 1, C.brass, FINE)
	local coats = {
		{ 97, 44, C.navy, C.brass },
		{ 101.6, 38, C.coral, C.white },
		{ 141, 46, C.towelMint, C.brass },
		{ 144.4, 40, P.paint(74, 56, 72, 0), C.sand },
	}
	for _, c in coats do
		local z, long = c[1] :: number, c[2] :: number
		local look, trim = c[3] :: any, c[4] :: any
		g:hoop(CFrame.new(-220, 91.4, z), 1.5, 0.4, 6, L.steel, FINE, -20, 200)
		g:egg(v3(26, 5, 4), v3(-220, 88, z), look, FINE)
		for i = -1, 1 do
			g:box(v3(8.4, long, 2.8), CFrame.new(-220 + i * 7.6, 87 - long / 2, z + math.abs(i) * 0.5) * CFrame.Angles(0, i * 0.2, i * 0.04), Kit.shade(look, 1 - math.abs(i) * 0.07), { shadow = false, name = "Drape" })
		end
		g:box(v3(1.2, long * 0.9, 3.2), v3(-220.6, 86 - long / 2, z), trim, FINE)
	end
	-- moths' favourite scarf drags out onto the floor
	g:box(v3(24, 0.6, 5), CFrame.new(-250, 20.4, 104) * CFrame.Angles(0, 0.5, 0), L.red, FINE)
	for i = 0, 2 do
		g:box(v3(2.4, 0.7, 5.1), CFrame.new(-250, 20.42, 104) * CFrame.Angles(0, 0.5, 0) * CFrame.new(-7 + i * 7, 0, 0), C.white, FINE)
	end
	-- on top: two suitcases with labels from everywhere
	g:span(-236, top + 5, 96, -210, top + 13, 112, L.leather, FINE)
	g:span(-235, top + 7.6, 95.6, -211, top + 8.4, 112.4, L.leatherDark, FINE)
	g:box(v3(5, 4, 0.3), CFrame.new(-228, top + 9.6, 95.7) * CFrame.Angles(0, 0, 0.2), C.sand, FINE)
	g:rod(v3(-219, top + 10, 95.7), v3(-219, top + 10, 95.3), 2, C.towelBlue, FINE)
end

local function chair(k: Kit)
	-- a rose velvet tub chair by the window
	local g = k:group("TubChair", CFrame.new(-286, FLOOR, 122) * CFrame.Angles(0, math.pi - 0.5, 0))
	g:cyl(v3(0, 6, 0), 17, 11, rose, SOLID)
	g:egg(v3(30, 8, 28), v3(0, 17, -2), Kit.shade(rose, 1.08), FINE)
	for i = -5, 5 do -- fluted back
		local a = rad(90 + i * 17)
		local h = 25 - math.abs(i) * 2
		g:cyl(v3(math.cos(a) * 16.6, 7, math.sin(a) * 16.6), 4.4, h, Kit.shade(rose, 0.95 + i % 2 * 0.06), if i % 2 == 0 then HULL else FINE)
		g:ball(v3(math.cos(a) * 16.6, 7 + h, math.sin(a) * 16.6), 4.4, Kit.shade(rose, 0.95 + i % 2 * 0.06), FINE)
	end
	for _, x in { -10, 10 } do
		for _, z in { -10, 10 } do
			g:lathe(v3(x, 0, z), { { 1.4, 2 }, { 2, 4 } }, C.brass, FINE)
		end
	end
end

local function dam(k: Kit)
	-- the towel dam at the main door. It held. Mostly
	local g = k:group("TowelDam", v3(-208, FLOOR + 0.6, 42))
	local looks = { C.towelBlue, C.white, C.towelRose, C.towelSun, C.towelMint, C.white }
	for i = 1, 6 do
		local z = -29 + (i - 1) * 11.4
		local r = 2.9 + i % 3 * 0.4
		g:rod(v3(i % 2, r, z - 7), v3(-i % 3, r, z + 7), r, looks[i], FINE)
		g:rod(v3(i % 2, r, z - 3), v3(i % 2 - 0.2, r, z - 1.6), r + 0.12, looks[i % 6 + 1], FINE)
	end
	for i = 1, 3 do
		g:rod(v3(0, 7.4, -22 + i * 11), v3(0.6, 7.2, -12 + i * 11), 2.5, looks[7 - i], FINE)
	end
	P.pilot(g, CFrame.new(-1, 9.4, 6) * CFrame.Angles(0, 1.2, 0), 1, 3.4)
	-- a puddle that got through, a mop, a bucket on a mission
	g:egg(v3(34, 0.4, 20), v3(-24, -0.4, 16), { c = rgb(96, 122, 118), m = M.SmoothPlastic, r = 0.24 }, FINE)
	g:egg(v3(16, 0.4, 12), v3(-40, -0.4, 26), { c = rgb(96, 122, 118), m = M.SmoothPlastic, r = 0.24 }, FINE)
	g:cyl(v3(-20, 0, -26), 6, 9, C.brass, FINE)
	g:cyl(v3(-20, 9, -26), 6.6, 1, C.brassDark, FINE)
	g:cyl(v3(-20, 8.4, -26), 5.6, 0.8, C.mirror, FINE)
	g:hoop(CFrame.new(-20, 9.6, -26) * CFrame.Angles(0.7, 0, 0), 6.4, 0.7, 10, L.steel, FINE, -90, 90)
end

local function rest(k: Kit)
	-- rug: a round-cornered runway for tanks
	local rug = k:group("Rug", v3(-284, FLOOR, 34)):fine()
	rug:span(-36, 0, -46, 36, 0.5, 46, wool, FINE)
	rug:span(-32, 0, -42, 32, 0.6, 42, { c = rgb(168, 144, 106), m = M.Carpet }, FINE)
	rug:span(-29, 0, -39, 29, 0.7, 39, wool, FINE)
	for i = 0, 2 do
		for j = 0, 3 do
			rug:box(v3(11 - i % 2 * 2, 0.1, 11 - i % 2 * 2), CFrame.new(-18 + i * 18, 0.75, -28 + j * 19) * CFrame.Angles(0, math.pi / 4, 0), if (i + j) % 2 == 0 then { c = rgb(48, 58, 70), m = M.Carpet } else { c = rgb(160, 118, 66), m = M.Carpet }, FINE)
		end
	end
	for i = 0, 17 do
		for _, s in { -1, 1 } do
			rug:box(v3(0.7, 0.3, 4), CFrame.new(-34 + i * 4, 0.1, s * 47.6) * CFrame.Angles(0, i * 0.7 % 0.5 - 0.25, 0), C.sand, FINE)
		end
	end
	-- sideboard for the gramophone, north-west
	local g = k:group("Sideboard", CFrame.new(-352, FLOOR, -76) * CFrame.Angles(0, math.pi / 2, 0))
	g:span(-24, 4, 1, 24, 30, 21, C.walnut, SOLID)
	g:span(-26, 30, 0, 26, 32, 23, C.walnutDark, HULL)
	for i = 0, 2 do
		Props.panel(g, -23 + i * 15.4, -8 + i * 15.4, 6, 28, 21, C.walnut, 2)
		Props.knob(g, -10 + i * 15.4, 17, 22)
	end
	for _, x in { -21, 21 } do
		g:cyl(v3(x, 0, 18), 1.8, 4, C.walnutDark, FINE)
	end
	-- records: one is being used as a plate
	g:rod(v3(17, 32.2, 12), v3(17, 32.5, 12), 0.1, C.ink, FINE)
	g:cyl(v3(16, 32, 11), 6, 0.4, C.ink, FINE)
	g:cyl(v3(16, 32.4, 11), 2, 0.1, C.coral, FINE)
	g:egg(v3(5, 2.4, 3.4), v3(17, 33.4, 12), L.oakLight, FINE)
	-- cheval glass turned to the wall? no: a folding screen, three painted leaves of the sea
	local scr = k:group("Screen", CFrame.new(-318, FLOOR, -142) * CFrame.Angles(0, 0.2, 0))
	for i = 0, 2 do
		local f = scr:at(CFrame.new(i * 21 - 21, 0, i % 2 * 6) * CFrame.Angles(0, (i % 2 - 0.5) * 0.6, 0))
		f:span(-10.6, 2, -0.8, 10.6, 62, 0.8, C.walnutDark, HULL)
		f:span(-9, 4, 0.7, 9, 60, 1.1, P.paint(172, 162, 134, 0), FINE)
		f:egg(v3(17, 14, 0.8), v3(0, 9, 1), C.sea, FINE)
		f:egg(v3(12, 9, 0.8), v3(4, 14, 0.9), C.seaDark, FINE)
		if i == 1 then
			f:cyl(v3(0, 40, 1), 5, 0.6, C.coral, FINE)
			f:rod(v3(0, 42, 0.9), v3(0, 42, 1.4), 6, C.coral, FINE)
		else
			P.fish(f, i - 1, 30 + i * 6, 1.4, 1.5, C.towelBlue, C.navy, i == 2)
			P.fish(f, 2 - i, 46 - i * 5, 1.4, 1.1, C.coral, C.sand)
		end
	end
	scr:box(v3(18, 14, 3.4), CFrame.new(-20, 58, 0) * CFrame.Angles(0, -0.3, 0), rose, { shadow = false, name = "Drape" }) -- a dress thrown over it
	-- hat boxes and a dress form in the best outfit of the house
	local form = k:group("DressForm", CFrame.new(-222, FLOOR, -60) * CFrame.Angles(0, -math.pi / 2, 0))
	form:cyl(v3(0, 0, 0), 7, 1.6, C.walnutDark, FINE)
	form:cyl(v3(0, 1.6, 0), 1, 30, C.brass, FINE)
	form:egg(v3(18, 22, 13), v3(0, 46, 0), C.navy)
	form:egg(v3(15, 14, 11.6), v3(0, 34, 0), C.navy, FINE)
	form:cyl(v3(0, 56, 0), 3, 4, C.sand, FINE)
	form:ball(v3(0, 61, 0), 2, C.brass, FINE)
	form:box(v3(6, 15, 1), CFrame.new(0, 46, 6) * CFrame.Angles(0.06, 0, 0), C.white, FINE)
	for _, s in { -1, 1 } do
		form:box(v3(6.4, 4, 2), CFrame.new(s * 3.6, 54, 6.4) * CFrame.Angles(0, 0, s * 0.2), L.red, FINE)
		form:rod(v3(s * 8.4, 52, 0), v3(s * 11, 38, 2), 2.7, C.navy, FINE)
	end
	form:ball(v3(0, 54, 7), 1.6, L.red, FINE)
	for i = 0, 2 do
		form:ball(v3(5, 49 - i * 2.6, 5.6), 1, if i == 1 then L.red else C.brass, FINE) -- medals
	end
	for i, b in { { -340, 134, 10.6, 9, C.towelRose }, { -318, 142, 7, 8, C.sand } } do
		local x, z, r, h = b[1] :: number, b[2] :: number, b[3] :: number, b[4] :: number
		k:cyl(v3(x, FLOOR, z), r, h, b[5] :: any, if i == 1 then HULL else FINE)
		k:cyl(v3(x, FLOOR + h, z), r + 0.6, 2, C.white, FINE)
		k:cyl(v3(x, FLOOR + h * 0.5, z), r + 0.1, 1.4, C.coral, FINE)
	end
	-- shoes under the window: seven, because one is a boat now
	for i = 0, 6 do
		local s = k:at(CFrame.new(-262 + math.floor(i / 2) * 11 - i % 2 * 4.6 - 24, FLOOR, 142 - i % 3) * CFrame.Angles(0, math.pi + (i * 0.37 % 0.4) - 0.2, 0))
		local look = ({ C.ink, C.ink, L.leather, L.leather, L.red, L.red, C.towelMint })[i + 1]
		s:egg(v3(4, 3.4, 10), v3(0, 1.6, 0), look, FINE)
		s:cyl(v3(0, 1.4, 2.6), 1.9, 3.4, look, FINE)
	end
	-- pictures: a family of umbrellas; a map of the bath
	local e = k:at(CFrame.new(-204, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)) -- local x = z
	P.picture(e, -28, 92, 26, 30, C.brass, P.paint(186, 170, 138), 3, function(p)
		for i, c in { L.red, C.navy, C.towelSun } do
			local u = p:at(CFrame.new(-7 + i * 3.6 - 0.4, 4 - i * 4.6, i * 0.1) * CFrame.Angles(0, 0, 0.1))
			u:egg(v3(12 - i * 2, 8 - i, 0.5), v3(0, 2, 0), c, FINE)
			u:rod(v3(0, 2, 0.3), v3(0, -7 + i, 0.3), 0.4, C.walnutDark, FINE)
		end
	end)
	local w = k:at(CFrame.new(-352, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)) -- local x = -z
	P.picture(w, -104, 92, 40, 28, C.walnutDark, P.paint(188, 168, 128), -2, function(p) -- treasure map of the bathroom
		p:box(v3(24, 9, 0.3), v3(3, -2, 0), C.towelBlue, FINE)
		p:cyl(v3(-9, -2, -0.1), 4.5, 0.1, C.towelBlue, FINE)
		for i = 0, 5 do
			p:box(v3(2.4, 0.6, 0.3), CFrame.new(-15 + i * 4.6, 8 - i % 2, 0.1) * CFrame.Angles(0, 0, i % 2 * 0.5 - 0.2), L.red, FINE)
		end
		for _, s in { -1, 1 } do
			p:box(v3(5, 1, 0.4), CFrame.new(14, 7, 0.1) * CFrame.Angles(0, 0, s * 0.785), L.red, FINE)
		end
		p:ball(v3(-14, -8, -0.8), 1.6, L.red, FINE)
	end)
	-- window: curtains, seat cushion of sun
	local s = k:at(CFrame.new(-281, 0, 150) * CFrame.Angles(0, math.pi, 0))
	s:rod(v3(-44, 126, 5), v3(44, 126, 5), 1.2, C.brass, FINE)
	Props.drape(s, -43, -28, 40, 125, 4, rose, 4)
	Props.drape(s, 28, 43, 40, 125, 4, rose, 4)
	Props.plant(s, v3(17, 66, 3.4), 0.8, "lone", C.coral)
	-- ceiling lamp: a big paper moon
	local m = k:group("PaperMoon", v3(-284, 0, 30))
	m:rod(v3(0, 135, 0), v3(0, 126, 0), 0.4, C.brass, FINE)
	m:lamp(m:ball(v3(0, 117, 0), 9.6, L.shade, { shadow = false, light = true }), 60, 1, rgb(255, 224, 180))
	for i = -1, 1 do
		m:hoop(CFrame.new(0, 117 + i * 4.6, 0) * CFrame.Angles(math.pi / 2, 0, 0), if i == 0 then 9.7 else 8.6, 0.3, 14, C.sand, FINE)
	end
	k:poolLamp(v3(-300, 96, -100), 58, 0.8, rgb(255, 216, 170))
	-- wall lamps by the porthole
	for _, z in { -98, 96 } do
		local l = e:at(v3(z - 4, 104, 0))
		l:rod(v3(0, 0, 0), v3(0, 0, 4), 1.2, C.brass, FINE)
		l:cyl(v3(0, 1, 5), 3.4, 6, L.shade, { shadow = false, light = true })
	end
end

function Dressing.build(root: Kit)
	basket(root)
	vanity(root)
	wardrobe(root)
	chair(root)
	dam(root)
	rest(root)
end

return Dressing
