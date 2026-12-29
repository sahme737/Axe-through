--!strict
-- The airing cupboard: warm, honey coloured, smelling of clean sheets. Linen to the ceiling, a copper boiler in a red jacket,
-- long johns on the pulley, and a cat that has not noticed the flood.
local Server = script.Parent.Parent.Parent
local Map = require(game:GetService("ReplicatedStorage").Shared.Maps.Bathroom)
local Kit = require(Server.House.Kit)
local P = require(script.Parent.Pieces)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local L, C = P.L, P.C
local FINE, SOLID, HULL = P.FINE, P.SOLID, P.HULL
local WATER = Map.Water

local Airing = {}

local function shelves(k: Kit)
	-- slatted shelves along the east wall. Pen: local x = z, +z out of the wall
	local g = k:group("LinenShelves", CFrame.new(350, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	local a, b = -112, 56
	for _, y in { 46, 76, 106 } do
		for i = 0, 4 do
			g:span(a, y, 1.6 + i * 5.2, b, y + 1.6, 5.6 + i * 5.2, Kit.shade(C.pine, 0.95 + i % 2 * 0.07), FINE)
		end
		g:span(a, y, 0, b, y + 1.6, 27, C.clear, HULL)
		g:span(a, y - 2.6, 25, b, y, 27, C.pineDark, FINE)
	end
	for _, x in { a, -58, -2, b - 3 } do
		g:span(x, 0, 23.6, x + 3, 121, 27, C.pineDark, SOLID)
		for _, y in { 46, 76, 106 } do
			g:span(x, y - 3, 0, x + 3, y, 24, C.pineDark, FINE)
		end
	end
	local function pile(x: number, y: number, w: number, looks: { Look }, thick: number, lean: number)
		P.towels(g, v3(x, y + 1.6, 13), w, 20, looks, thick, lean)
	end
	-- bottom: heavy things, half of them about to swim
	pile(-95, 46, 27, { C.white, C.towelBlue, C.white }, 5.4, 1)
	pile(-34, 46, 25, { C.towelMint, C.white, C.towelMint, C.sand }, 4.6, 1.6)
	pile(40, 46, 26, { C.coral, C.white }, 6, 1)
	-- middle: one tower leans on the next; two pilots play cards in the gap
	pile(-86, 76, 25, { C.towelRose, C.white, C.towelRose, C.towelSun, C.white }, 4, 2.4)
	pile(-44, 76, 22, { C.towelSun, C.towelBlue, C.white }, 5, 1)
	pile(12, 76, 24, { C.white, C.white, C.towelMint, C.white }, 4.2, 1.8)
	P.pilot(g, CFrame.new(-24, 77.6, 15) * CFrame.Angles(0, -1.2, 0), 0.95, 0.6)
	for i = 0, 3 do
		g:box(v3(1.8, 0.1, 2.6), CFrame.new(-28 + i % 2 * 2, 77.8 + i * 0.05, 17 + i * 0.7) * CFrame.Angles(0, i * 0.9, 0), if i == 1 then L.red else C.white, FINE)
	end
	-- top: the good sheets nobody may use, tied with ribbon, and a hot water bottle
	pile(-98, 106, 22, { C.white, C.white, C.white }, 5, 0.4)
	g:span(-99.4, 107.6, 2.6, -96.6, 123, 24, C.coral, FINE)
	pile(-18, 106, 25, { C.towelBlue, C.sand }, 5, 1.4)
	pile(34, 106, 24, { C.sand, C.towelRose, C.white }, 5, 1)
	local hw = g:at(CFrame.new(8, 107.6, 16) * CFrame.Angles(-0.2, 0.3, 0))
	hw:egg(v3(11, 16, 4.4), v3(0, 8, 0), L.red, FINE)
	hw:cyl(v3(0, 15, 0), 1.6, 3.4, L.red, FINE)
	hw:cyl(v3(0, 18, 0), 2.2, 1.4, C.ink, FINE)
	-- a sheet has slipped and hangs down two floors
	for i = 0, 3 do
		g:box(v3(6.4, 44 - i * 5, 1), CFrame.new(60 - 9 + i * -6.2, 86 + i * 2.5, 28 + i % 2 * 0.8) * CFrame.Angles(0, i % 2 * 0.3 - 0.15, 0), Kit.shade(C.white, 1 - i % 2 * 0.06), { shadow = false, name = "Drape" })
	end
end

local function boiler(k: Kit)
	local g = k:group("Boiler", v3(282, 0, 88))
	local wood = C.pineDark
	g:cyl(v3(0, 0, 0), 20, 14, L.brick, SOLID)
	g:cyl(v3(0, 14, 0), 25, 3, C.copperDark)
	g:cyl(v3(0, 17, 0), 24, 82, C.copper, SOLID)
	g:cyl(v3(0, 99, 0), 24.8, 2, C.brass, FINE)
	g:egg(v3(48, 22, 48), v3(0, 100, 0), C.copper)
	g:cyl(v3(0, 100, 0), 13, 11, C.clear, HULL)
	-- lagged with wooden staves under brass bands, one stave gone behind the firebox
	for i = 0, 13 do
		if i ~= 10 then
			local a = i * math.pi / 7
			g:box(v3(10.6, 58, 1.8), CFrame.new(math.cos(a) * 24.4, 58, math.sin(a) * 24.4) * CFrame.Angles(0, -a + math.pi / 2, 0), Kit.shade(wood, 0.9 + i * 5 % 7 * 0.04), FINE)
		end
	end
	for _, y in { 34, 58, 82 } do
		g:hoop(CFrame.new(0, y, 0) * CFrame.Angles(math.pi / 2, 0, 0), 25.8, 1.8, 16, C.brass, FINE)
	end
	local a = 10 * math.pi / 7
	-- firebox glow above the flood, gauge, pipes up through the ceiling and along the wall
	g:box(v3(15, 10, 2), CFrame.new(math.cos(a) * 25, 28, math.sin(a) * 25) * CFrame.Angles(0, -a - math.pi / 2, 0) , C.ink, FINE)
	for i = -1, 1 do
		g:box(v3(3, 6, 1), CFrame.new(math.cos(a) * 25, 28, math.sin(a) * 25) * CFrame.Angles(0, -a - math.pi / 2, 0) * CFrame.new(i * 4.2, 0, -1), L.ember, { shadow = false, light = true })
		g:box(v3(3, 6, 1), CFrame.new(math.cos(a) * 25, 28, math.sin(a) * 25) * CFrame.Angles(0, -a - math.pi / 2, 0) * CFrame.new(i * 4.2, 0, 1), L.ember, { shadow = false, light = true })
	end
	g:lamp(g:box(Vector3.one * 0.4, v3(math.cos(a) * 32, 34, math.sin(a) * 32), C.clear, { shadow = false, name = "LampPool" }), 40, 1.1, rgb(255, 150, 80))
	P.gauge(g, CFrame.new(math.cos(a) * 27, 92, math.sin(a) * 27) * CFrame.Angles(0, -a + math.pi / 2 + math.pi, 0) * CFrame.Angles(0, math.pi, 0), 5.4, 76)
	P.pipe(g, { v3(12, 106, 14), v3(12, 122, 14), v3(12, 122, 44), v3(12, 145, 44) }, 2.2, C.copper, C.brass, FINE)
	P.pipe(g, { v3(-24, 24, 14), v3(-46, 24, 40), v3(-46, 145, 40) }, 1.8, C.copper, C.brass, FINE)
	P.pipe(g, { v3(-10, 14, 24), v3(-10, 10, 50), v3(56, 10, 50), v3(56, 145, 50) }, 1.8, C.copper, C.brass, FINE)
	-- the cat: a loaf with a striped tail, on the warmest spot in the house
	local cat = g:at(CFrame.new(-2, 110, -2) * CFrame.Angles(0, 0.5, 0))
	local fur, dark = P.paint(70, 66, 62, 0), P.paint(52, 49, 47, 0)
	cat:egg(v3(17, 10, 25), v3(0, 3.6, 0), fur, FINE)
	for i = -1, 1 do
		cat:egg(v3(16, 8.6, 2.6), v3(0, 5, i * 5 + 3), dark, FINE)
	end
	cat:ball(v3(0, 6, -12), 5.6, fur, FINE)
	for _, x in { -1, 1 } do
		cat:wedge(v3(3, 4, 2), CFrame.new(x * 3.4, 11.6, -12) * CFrame.Angles(0, 0, -x * 0.2), dark, FINE)
		cat:egg(v3(5, 3, 7), v3(x * 4, 0.4, -12), fur, FINE)
	end
	local tail = { v3(4, 2, 12), v3(11, 1.6, 9), v3(12.6, 1.4, 1), v3(10, 1.4, -7) }
	for i = 2, #tail do
		cat:rod(tail[i - 1], tail[i], 1.7, if i % 2 == 0 then fur else dark, FINE)
		cat:ball(tail[i], 1.7, dark, FINE)
	end
end

local function ironing(k: Kit)
	-- the ironing board is a bridge; the iron is its ferry, out of steam
	local g = k:group("IroningBoard", CFrame.new(252, 0, -92) * CFrame.Angles(0, 0.12, 0))
	g:span(-10, 50, -34, 10, 52, 26, C.pine, HULL)
	g:cyl(v3(0, 50, -34), 10, 2, C.pine, HULL)
	g:span(-10.4, 52, -34, 10.4, 53.4, 26, C.towelBlue, HULL)
	g:cyl(v3(0, 52, -34), 10.4, 1.4, C.towelBlue, HULL)
	for i = 0, 5 do
		g:span(-10.5, 52.4, -32 + i * 10, 10.5, 53.5, -29 + i * 10, C.white, FINE)
	end
	for _, s in { -1, 1 } do
		g:bar(v3(s * 5, 0, 20), v3(s * 5, 50, -24), 2, 2, C.pineDark, FINE)
		g:bar(v3(s * 7, 0, -28), v3(s * 7, 50, 18), 2, 2, C.pineDark, FINE)
	end
	local i = g:at(CFrame.new(-1, 53.5, 14) * CFrame.Angles(0, 0.5, 0))
	i:span(-4.4, 0, -4, 4.4, 1.4, 8, L.steel, FINE)
	i:box(v3(6.2, 1.4, 6.2), CFrame.new(0, 0.7, -4) * CFrame.Angles(0, math.pi / 4, 0), L.steel, FINE)
	i:span(-3.8, 1.4, -4, 3.8, 5, 7.4, C.coral, FINE)
	i:rod(v3(0, 5, -3), v3(0, 9.4, -2), 0.8, C.ink, FINE)
	i:rod(v3(0, 9.4, -3), v3(0, 9.4, 7), 1.2, C.ink, FINE)
	i:rod(v3(0, 9.4, 6), v3(0, 5, 7), 0.8, C.ink, FINE)
	local flex = { v3(0, 9, 7), v3(5, 6, 12), v3(11, -8, 14), v3(12, -30, 16) }
	P.pipe(g:at(v3(-1, 53.5, 14)), flex, 0.4, C.ink, nil, FINE)
	k:box(Vector3.one * 0.4, v3(252, 62, -78), C.clear, { shadow = false, name = "SteamSpot" })
end

local function pulley(k: Kit)
	-- the clothes airer under the ceiling: long johns, a bathing suit and General Crumbs's sash
	local g = k:group("Pulley", v3(276, 0, -14))
	for _, x in { -14, 0, 14 } do
		g:rod(v3(x, 126, -46), v3(x, 126, 44), 0.9, C.pine, FINE)
	end
	for _, z in { -44, 42 } do
		g:bar(v3(-17, 126, z), v3(17, 126, z), 1.4, 3, L.iron, FINE)
		g:rod(v3(0, 127, z), v3(0, 145, z), 0.35, L.wool, FINE)
	end
	local function peg(x: number, z: number)
		g:box(v3(0.9, 3, 1.2), v3(x, 126, z), C.pineDark, FINE)
	end
	local red = P.paint(126, 52, 44, 0)
	-- long johns
	g:box(v3(2, 13, 15), v3(-14, 118.6, -28), red, { shadow = false, name = "Drape" })
	g:box(v3(2, 20, 6), CFrame.new(-14, 103, -32.4) * CFrame.Angles(0.06, 0, 0), red, { shadow = false, name = "Drape" })
	g:box(v3(2, 20, 6), CFrame.new(-14, 103, -23.6) * CFrame.Angles(-0.08, 0, 0), red, { shadow = false, name = "Drape" })
	g:box(v3(2.3, 5.4, 5), v3(-14, 117, -28), C.white, FINE)
	for i = 0, 1 do
		g:ball(v3(-15.2, 119 - i * 4, -30), 0.6, C.porcelain, FINE)
	end
	-- striped bathing suit
	for i = 0, 4 do
		g:box(v3(1.8, 4.1, 13 - i % 2), v3(0, 123 - i * 4, 14), if i % 2 == 0 then C.navy else C.white, { shadow = false, name = "Drape" })
	end
	-- odd socks, a tea towel, a very small jumper
	for i, c in { C.towelSun, C.towelMint, C.coral } do
		local z = -4 + i * 5.4 + i % 2
		g:box(v3(1.8, 9 + i, 3.8), v3(14, 120.6 - i / 2, z), c, { shadow = false, name = "Drape" })
		g:egg(v3(2.4, 3.8, 7), v3(14, 115.6 - i, z - 1.6), c, FINE)
		peg(14, z)
	end
	g:box(v3(1, 17, 15), CFrame.new(14, 117, 30) * CFrame.Angles(0, 0, 0.05), C.white, { shadow = false, name = "Drape" })
	g:box(v3(1.2, 2, 15.1), CFrame.new(14, 111.6, 30), C.towelBlue, FINE)
	for _, p in { { -14, -33 }, { -14, -23 }, { 0, 9 }, { 0, 19 }, { 14, 24 }, { 14, 36 } } do
		peg(p[1], p[2])
	end
end

local function rest(k: Kit)
	-- a hamper on the landing step: something to stand crates on
	k:span(218, 0, 108, 246, 27, 138, C.wicker, SOLID)
	for i = 0, 3 do
		k:span(217.6, 5 + i * 6, 107.6, 246.4, 7.4 + i * 6, 138, C.wickerDark, FINE)
	end
	k:span(217, 27, 107, 247, 28.6, 138, C.wickerDark, HULL)
	-- the bathroom door came off in the flood and is a pontoon now
	local d = k:group("DoorRaft", CFrame.new(286, WATER + 0.4, 6) * CFrame.Angles(0, 0.34, 0.01))
	d:box(v3(36, 2.6, 62), Vector3.zero, C.trim, FINE)
	for _, z in { -17, 14 } do
		for _, x in { -8.6, 8.6 } do
			d:box(v3(13, 2.9, 25), v3(x, 0, z), Kit.shade(C.trim, 0.9), FINE)
			d:box(v3(10, 3.1, 21), v3(x, 0, z), C.trim, FINE)
		end
	end
	d:ball(v3(14.6, 2.6, -1), 1.6, C.brass, FINE)
	-- a camp on it: tent of a face cloth, a tea light for a fire
	for _, s in { -1, 1 } do
		d:box(v3(14, 0.6, 18), CFrame.new(-5 + s * 4.7, 6.4, 16) * CFrame.Angles(0, 0, s * -0.95), Kit.shade(C.towelSun, 0.96 + s * 0.05), FINE)
	end
	d:cyl(v3(6, 1.4, -4), 2.2, 1.6, L.steel, FINE)
	d:egg(v3(1.4, 2.8, 1.4), v3(6, 4, -4), L.warm, { shadow = false, light = true })
	P.pilot(d, CFrame.new(11, 1.4, -6) * CFrame.Angles(0, 1.4, 0), 1, 0.6)
	P.froth(k, { v3(264, WATER, -22), v3(300, WATER, -30), v3(312, WATER, 32), v3(276, WATER, 40), v3(264, WATER, -22) }, 2.6, 6)
	P.suds(k, v3(222, WATER, -146), 32, 10, 20)
	P.suds(k, v3(340, WATER, 128), 26, 6, 14)
	P.ripple(k, v3(238, WATER, -132), 14, 2)
	P.froth(k, { v3(215, WATER, 0), v3(215, WATER, 104) }, 3, 8)
	P.duckling(k, CFrame.new(238, WATER - 0.4, -70) * CFrame.Angles(0, 1.8, 0), 1.3)
	-- a broom, a carpet beater and a bucket on the north wall
	k:rod(v3(322, 6, -160), v3(328, 92, -164), 1.1, C.pine, FINE)
	k:box(v3(16, 9, 5), CFrame.new(328.4, 96, -162) * CFrame.Angles(0, 0, -0.07), L.oakLight, FINE)
	local cb = k:at(CFrame.new(282, 104, -164))
	cb:rod(v3(0, 0, 1), v3(0, -30, 1), 0.9, C.wickerDark, FINE)
	for _, x in { -4.4, 4.4 } do
		cb:hoop(CFrame.new(x, 6, 1), 5, 1, 9, C.wicker, FINE)
	end
	cb:hoop(CFrame.new(0, 13, 1), 5, 1, 9, C.wicker, FINE)
	-- fuse box with a child's warning, meter reading "warm"
	P.sign(k, CFrame.new(300, 100, -164.4), 18, 11, C.sand, "KEEP DRY", rgb(150, 60, 46))
	-- lights: a bare bulb with a tin shade, and glow from the shelves
	local b = k:group("TinLamp", v3(262, 0, 34))
	b:rod(v3(0, 145, 0), v3(0, 137, 0), 0.4, C.ink, FINE)
	for i = 0, 3 do
		b:cyl(v3(0, 137 - i * 1.6, 0), 2.6 + i * 2.6, 1.64, C.seaDeep, FINE)
	end
	b:lamp(b:ball(v3(0, 130.6, 0), 3, L.bulb, { shadow = false, light = true }), 60, 1.3, rgb(255, 214, 150))
	k:poolLamp(v3(276, 108, -96), 60, 1.1, rgb(255, 210, 150))
	k:poolLamp(v3(306, 60, -30), 52, 0.8, rgb(255, 214, 160))
	k:poolLamp(v3(240, 32, -40), 44, 0.6, rgb(150, 236, 232))
	k:box(Vector3.one * 0.4, v3(282, 104, 60), C.clear, { shadow = false, name = "SteamSpot" })
end

-- the long wall to the bathroom: grandmother's quilt on a pole, a broom off duty, the peg bag
local function quilt(k: Kit)
	local g = k:group("Quilt", CFrame.new(214, 0, 34) * CFrame.Angles(0, math.pi / 2, 0)) -- +z into the room
	local looks = { C.towelRose, C.sand, C.towelBlue, C.porcelain, C.towelMint, C.coral, C.towelSun }
	g:rod(v3(-33, 107, 3), v3(33, 107, 3), 1, C.pine, FINE)
	for _, x in { -31, 31 } do
		g:ball(v3(x * 1.08, 107, 3), 1.9, C.brass, FINE)
		g:bar(v3(x, 104, 0.4), v3(x, 107, 3), 1.6, 1.6, C.pineDark, FINE)
	end
	g:span(-28.4, 57, 1, 28.4, 107.6, 1.8, C.navy, FINE)
	for i = 0, 6 do
		for j = 0, 5 do
			local x, y = -24 + i * 8, 62 + j * 8
			local look = Kit.shade(looks[(i * 3 + j * 2) % 7 + 1], 0.94 + (i + j) % 3 * 0.05)
			g:box(v3(7.4, 7.4, 1), v3(x, y, 2 + math.sin(i * 1.3) * 0.25), look, FINE)
			if (i + j) % 2 == 0 then -- a second, smaller patch set on its corner
				g:box(v3(4, 4, 0.6), CFrame.new(x, y, 2.7) * CFrame.Angles(0, 0, math.pi / 4), looks[(i + j * 3 + 2) % 7 + 1], FINE)
			end
		end
	end
	-- the last patch is new, and somebody small chose the picture
	local p = g:at(CFrame.new(16, 78, 3.1) * CFrame.Angles(0, 0, 0.2))
	p:span(-7, -7, -0.6, 7, 7, 0, C.porcelain, FINE)
	p:egg(v3(10, 1.8, 0.8), v3(0, 0, 0.2), C.navy, FINE)
	for _, s in { -1, 1 } do -- swept wings: it must not read as a cross
		p:box(v3(2, 5.6, 0.6), CFrame.new(-0.6, s * 2.6, 0.3) * CFrame.Angles(0, 0, s * 0.7), C.navy, FINE)
		p:box(v3(1.1, 2.4, 0.6), CFrame.new(-4.4, s * 1.1, 0.3) * CFrame.Angles(0, 0, s * 0.7), C.navy, FINE)
	end
	-- broom and dustpan
	g:rod(v3(43, 24, 5), v3(45, 88, 1.6), 0.8, C.pine, FINE)
	g:box(v3(13, 3, 3.4), CFrame.new(42.8, 23, 5) * CFrame.Angles(0, 0, -0.03), L.red, FINE)
	for i = 0, 4 do
		g:box(v3(2.3, 5, 2.8), CFrame.new(37.8 + i * 2.5, 19.6, 5) * CFrame.Angles(0, 0, (i - 2) * 0.07), C.sand, FINE)
	end
	-- peg bag, too full
	local b = g:at(v3(-41, 78, 2.6))
	b:hoop(CFrame.new(0, 14, 0), 4, 0.7, 7, C.brass, FINE)
	b:egg(v3(12, 15, 6), v3(0, 3, 0), C.towelMint, FINE)
	b:egg(v3(9, 3, 4), v3(0, 9, 1.6), C.ink, FINE)
	for i, a in { -0.5, -0.1, 0.3, 0.7 } do
		b:box(v3(0.9, 5, 0.9), CFrame.new(-3 + i * 1.5, 11, 2) * CFrame.Angles(0.2, 0, -a), if i == 3 then L.red else C.pine, FINE)
	end
end

function Airing.build(root: Kit)
	quilt(root)
	shelves(root)
	boiler(root)
	ironing(root)
	pulley(root)
	rest(root)
end

return Airing
