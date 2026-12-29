--!strict
-- The gift shop: dark green cabinets, brass and lamplight; soft dinosaurs, snow globes, a gumball machine and an old till.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Props = require(script.Parent.Parent.Parent.House.Props)
local Bits = require(script.Parent.Bits)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L, P = Kit.L, Bits.P
local FLAT, SOLID, QUIET = Bits.FLAT, Bits.SOLID, Bits.QUIET
local flat = Bits.flat
local TEAL: Look = { c = rgb(52, 80, 70), m = Enum.Material.Wood, r = 0.05 }
local CORAL: Look = { c = rgb(104, 68, 48), m = Enum.Material.Wood, r = 0.05 }
local CREAM, SUN = flat(196, 186, 162), flat(172, 126, 58)
local MINT, LILAC, RUST = flat(92, 112, 78), flat(82, 92, 116), flat(134, 76, 52)

-- Small dark beads, sewn on.
local function eyes(k: Kit, at: CFrame, gap: number, r: number)
	for _, s in { -1, 1 } do
		k:ball((at * CFrame.new(s * gap, 0, 0.1)).Position, r * 0.62, flat(26, 22, 22, 0.2), Bits.FLAT)
	end
end

local Shop = {}

-- Soft toys, facing +z. kind: "rex", "long", "trike", "stego"
local function plush(k: Kit, at: CFrame, s: number, kind: string, c: Look)
	local g = k:group("Plush", at)
	local dark, tum = Kit.shade(c, 0.78), Kit.shade(c, 1.25)
	if kind == "rex" then
		g:egg(v3(7, 8, 6.4) * s, v3(0, 5, 0) * s, c)
		g:egg(v3(5, 6, 2) * s, v3(0, 4.6, 2.6) * s, tum, FLAT)
		g:egg(v3(6.4, 5.4, 7) * s, v3(0, 10.8, 1.6) * s, c)
		eyes(g, CFrame.new(v3(0, 12, 4) * s), 1.7 * s, 0.75 * s)
		g:rod(v3(0, 3, -2) * s, v3(1, 1.4, -8) * s, 1.4 * s, c, FLAT)
		for _, d in { -1, 1 } do
			g:egg(v3(2.8, 3, 5) * s, v3(d * 2.8, 1.5, 1.6) * s, dark)
			g:egg(v3(1.2, 1.2, 2.4) * s, v3(d * 2.8, 6.6, 3.2) * s, dark, FLAT)
		end
		for i = 0, 2 do
			g:wedge(v3(0.6, 1.6, 1.6) * s, CFrame.new(v3(0, 13 - i * 2.8, -1.6 - i * 0.9) * s), SUN, FLAT)
		end
	elseif kind == "long" then
		g:egg(v3(7, 6, 10) * s, v3(0, 4.6, -1) * s, c)
		g:rod(v3(0, 6, 3) * s, v3(0, 13, 5) * s, 1.3 * s, c, FLAT)
		g:egg(v3(3.4, 3, 4.6) * s, v3(0, 14, 5.8) * s, c)
		eyes(g, CFrame.new(v3(0, 14.8, 7.4) * s), 1 * s, 0.6 * s)
		for _, d in { -1, 1 } do
			for _, z in { -3.4, 2 } do
				g:cyl(v3(d * 2.2, 0, z) * s, 1.3 * s, 3 * s, dark, FLAT)
			end
		end
		g:hoop(CFrame.new(v3(0, 9, 3.9) * s) * CFrame.Angles(1.3, 0, 0), 1.6 * s, 0.8 * s, 7, CORAL, FLAT)
	elseif kind == "trike" then
		g:egg(v3(8, 6.4, 9) * s, v3(0, 4.4, -1.4) * s, c)
		g:egg(v3(9, 8, 1.8) * s, CFrame.new(v3(0, 7, 2.4) * s) * CFrame.Angles(-0.3, 0, 0), dark)
		g:egg(v3(5.6, 5, 5.4) * s, v3(0, 5.6, 4.4) * s, c)
		eyes(g, CFrame.new(v3(0, 6.8, 6.4) * s), 1.6 * s, 0.7 * s)
		for _, x in { -1.8, 0, 1.8 } do
			local y = if x == 0 then 5.6 else 8
			g:rod(v3(x, y, 6.4) * s, v3(x * 1.3, y + 1.6, 9.2) * s, 0.5 * s, CREAM, FLAT)
		end
	else
		g:egg(v3(6.4, 7, 11) * s, v3(0, 4.8, 0) * s, c)
		g:egg(v3(3.4, 3, 4) * s, v3(0, 4, 6.4) * s, c)
		eyes(g, CFrame.new(v3(0, 4.8, 7.8) * s), 1 * s, 0.6 * s)
		for i = -2, 2 do
			g:box(v3(0.8, 3.4, 3.4) * s, CFrame.new(v3(0, 8.4 - math.abs(i) * 0.9, i * 2.4) * s) * CFrame.Angles(0.78, 0, 0), SUN, FLAT)
		end
	end
	g:box(v3(1.6, 1, 0.2) * s, CFrame.new(v3(3.2, 3, 3.6) * s) * CFrame.Angles(0, 0.4, 0.3), CREAM, FLAT) -- price
end

local function globe(k: Kit, at: Vector3, s: number, what: number)
	k:lathe(at, { { 3 * s, 1 * s }, { 2.4 * s, 1 * s } }, if what % 2 == 0 then CORAL else TEAL, FLAT)
	k:ball(at + v3(0, 4.2 * s, 0), 2.9 * s, L.glassJar, FLAT)
	k:egg(v3(4, 1.2, 4) * s, at + v3(0, 2.4 * s, 0), L.white, FLAT)
	if what == 1 then
		k:wedge(v3(2.6, 2.4, 1.4) * s, CFrame.new(at + v3(0, 3.8 * s, 0)), P.sandstone, FLAT)
	elseif what == 2 then
		k:egg(v3(1.4, 2.4, 1.4) * s, at + v3(0, 3.8 * s, 0), MINT, FLAT)
	else
		k:rod(at + v3(0, 2.8, 0) * s, at + v3(0, 5.6, 0) * s, 0.5 * s, CREAM, FLAT)
	end
end

local function northShelves(root: Kit)
	local k = root:group("ToyShelves", v3(402, 0, -80))
	k:span(-38, 0, 0, 38, 4, 14, TEAL, SOLID)
	for _, x in { -38, -12.6, 12.6, 38 } do
		k:span(x - 1, 4, 0, x + 1, 60, 13, TEAL, QUIET)
	end
	for _, y in { 22, 41, 59 } do
		k:span(-39, y, 0, 39, y + 1.4, 14, L.oak, SOLID)
		k:span(-39, y - 0.8, 13.4, 39, y + 1.8, 14.2, CORAL, FLAT)
	end
	k:span(-38, 4, 0, 38, 59, 0.6, flat(66, 88, 80), FLAT)
	local row = {
		{ -31, 4, "rex", MINT, 1 },
		{ -4, 4, "long", RUST, 1 },
		{ 21, 4, "trike", LILAC, 1.05 },
		{ -30, 23.4, "trike", SUN, 0.95 },
		{ 20, 23.4, "rex", RUST, 1 },
		{ -2, 60.4, "long", MINT, 1.2 },
	}
	for i, p in row do
		plush(
			k,
			CFrame.new(p[1] :: number, p[2] :: number, 6.4) * CFrame.Angles(0, (i * 37 % 7 - 3) * 0.13, 0),
			p[5] :: number,
			p[3] :: string,
			p[4] :: any
		)
	end
	-- somebody real sits between them
	plush(k, CFrame.new(-26, 60.4, 6) * CFrame.Angles(0, 0.3, 0), 0.7, "rex", flat(176, 164, 138))
	for i = 0, 3 do
		globe(k, v3(-8 + i * 5.6, 23.4, 7 + i % 2), if i == 2 then 1.15 else 0.85, i % 3 + 1)
	end
	Props.books(k, -36, -16, 42.4, 1, 9, 12)
	for i = 0, 3 do
		Props.mug(k, v3(-6 + i * 5.4, 42.4, 6 + (i * 5 % 3)), 1.1, ({ CORAL, SUN, TEAL, CREAM })[i + 1])
	end
	for i = 0, 4 do -- meteorites, 3 for 2
		k:egg(
			v3(4, 3.4, 4),
			CFrame.new(17 + i * 4.4, 44, 6 + i % 2 * 2) * CFrame.Angles(i, i * 2, 0),
			Kit.shade(flat(120, 110, 112), 0.85 + i * 0.07),
			FLAT
		)
	end
	Bits.board(k, v3(0, 70, 1), 40, 5, "SOFT DINOSAURS. NO BITING")
	-- low shelf in the corner, for tins
	local c = root:group("Corner", v3(351, 0, -72))
	c:span(-9, 0, -8, 9, 18, 8, CORAL, SOLID)
	c:span(-10, 18, -8, 10, 19.4, 9, L.oak, SOLID)
	for i = 0, 2 do
		c:span(-7, 2 + i * 5.4, 8, 7, 6.4 + i * 5.4, 8.4, Kit.shade(CORAL, 0.86), FLAT)
	end
end

local function counter(root: Kit)
	local k = root:group("Counter", v3(392, 0, 6))
	k:span(-28, 0, -6, 28, 21, 6, TEAL, SOLID)
	k:span(-30, 21, -8, 30, 23, 8, L.oak, SOLID)
	for i = 0, 10 do
		k:span(-27.3 + i * 5, 3, 6, -23.4 + i * 5, 19, 6.4, Kit.shade(TEAL, 1.2), FLAT)
		k:span(-27.3 + i * 5, 3, -6.4, -23.4 + i * 5, 19, -6, Kit.shade(TEAL, 1.2), FLAT)
	end
	-- the till: brass, buttons, a drawer that is always open
	local t = k:group("Till", CFrame.new(-7.6, 23, -1) * CFrame.Angles(0, math.pi, 0))
	t:box(v3(8, 4, 8), v3(0, 2, 0), L.mahogany)
	t:wedge(v3(8, 6, 6), CFrame.new(0, 7, -1) * CFrame.Angles(0, math.pi, 0), P.brass)
	t:box(v3(8, 6, 2), v3(0, 7, -5), P.brass)
	t:box(v3(7, 3, 1), v3(0, 11.4, -4.6), CREAM)
	Bits.sign(t, v3(0, 11.4, -4), 6, 2.4, "0.02")
	t:box(v3(7, 1.6, 4), v3(0, 2, 5.6), L.oak, FLAT)
	for i = 0, 7 do
		t:cyl(
			v3(-2.7 + i % 4 * 1.8, 7.4 - math.floor(i / 4) * 1.6, 0.6 + math.floor(i / 4) * 1.7),
			0.5,
			0.7,
			if i % 3 == 0 then CORAL else CREAM,
			FLAT
		)
	end
	for i = 0, 5 do
		t:cyl(v3(-2.4 + i, 2.8, 5 + i % 2 * 1.6), 0.6, 0.3, P.brass, FLAT)
	end
	-- jar of "teeth" and a paper bag
	k:cyl(v3(23.6, 23, 2), 2.4, 5, L.glassJar)
	for i = 0, 5 do
		k:ball(v3(22.6 + i % 3, 24 + i * 0.6, 1.4 + i % 2 * 1.4), 0.8, CREAM, FLAT)
	end
	-- striped roof over it, on four poles
	for _, x in { -28, 28 } do
		for _, z in { -7, 7 } do
			k:rod(v3(x, 23, z), v3(x, 44, z), 0.6, P.brass, FLAT)
		end
	end
	for i = 0, 9 do
		local x = -27 + i * 6
		for _, d in { -1, 1 } do
			k:box(
				v3(6.02, 0.8, 10.6),
				CFrame.new(x, 46.4, d * 4.7) * CFrame.Angles(d * 0.42, 0, 0),
				if i % 2 == 0 then P.hanging else CREAM,
				QUIET
			)
			k:egg(v3(5.8, 4.4, 0.7), v3(x, 43.6, d * 9.6), if i % 2 == 0 then P.hanging else CREAM, FLAT)
		end
	end
	Bits.board(k, CFrame.new(0, 39, 7.4), 22, 3, "PAY HERE")
	Bits.board(k, CFrame.new(0, 39, -7.4) * CFrame.Angles(0, math.pi, 0), 22, 3, "PAY HERE")
	local glow = k:ball(v3(0, 41.6, 0), 1, P.lampGlow, FLAT)
	k:lamp(glow, 40, 2, rgb(255, 200, 130))
end

local function windowSide(root: Kit)
	local k = root:group("WindowShelf", v3(446, 0, 0))
	k:span(-14, 0, -58, 0, 22, 51, TEAL, SOLID)
	k:span(-15, 22, -59, 0, 24, 52, L.oak, SOLID)
	for i = 0, 7 do
		k:span(-14.4, 2, -56 + i * 13.4, -14, 20, -44.6 + i * 13.4, Kit.shade(TEAL, if i % 2 == 0 then 1.1 else 0.9), FLAT)
		k:ball(v3(-14.8, 12, -46.6 + i * 13.4), 0.5, P.brass)
	end
	-- a paper dinosaur chain, and a skeleton kit half finished
	plush(k, CFrame.new(-7, 24, -44) * CFrame.Angles(0, -1.4, 0), 1.2, "trike", LILAC)
	plush(k, CFrame.new(-7, 24, 42) * CFrame.Angles(0, -1.8, 0), 1.1, "stego", MINT)
	local kit = k:group("BoneKit", v3(-8, 24, 0))
	kit:box(v3(8, 1.4, 12), v3(0, 0.7, 0), CREAM)
	kit:box(v3(8.2, 1, 12.2), CFrame.new(-1, 0.6, 13) * CFrame.Angles(0, 0.2, 0), CORAL)
	for i = 0, 4 do
		kit:rod(v3(-2.6, 1.8, -4 + i * 2), v3(2.6, 1.8, -3.4 + i * 2), 0.4, P.bone, FLAT)
	end
	kit:rod(v3(0, 1.8, -5), v3(0, 7, -5), 0.5, P.bone, FLAT)
	kit:egg(v3(2.6, 2.4, 3.6), v3(0, 8, -4.4), P.bone, FLAT)
	-- letters on the glass, back to front from in here
	for _, z in { -31, 31 } do
		k:span(-2, 82, z - 29, 0, 88, z + 29, CORAL, FLAT)
	end
end

local function luckyDip(root: Kit)
	local k = root:group("LuckyDip", v3(414, 0, 54))
	k:cyl(v3(0, 0, 0), 9, 4, P.iron, SOLID)
	k:cyl(v3(0, 4, 0), 7.6, 12, P.marbleGreen, SOLID)
	k:cyl(v3(0, 16, 0), 9, 2, P.brass, FLAT)
	k:ball(v3(0, 27, 0), 11, { c = L.glassJar.c, m = Enum.Material.SmoothPlastic, t = 0.75 }, QUIET)
	local paints = { RUST, SUN, MINT, LILAC, CREAM }
	local rng = k.rng
	for i = 1, 20 do
		local a, r, y = i * 2.4, math.sqrt(rng:NextNumber()) * 7.6, rng:NextNumber(-7, 1)
		r = math.min(r, math.sqrt(math.max(0, 9 ^ 2 - y * y)))
		k:ball(v3(math.cos(a) * r, 27 + y, math.sin(a) * r), 2, paints[i % 5 + 1], FLAT)
	end
	k:cyl(v3(0, 37, 0), 4, 2, P.brass, FLAT)
	k:ball(v3(0, 40, 0), 1.3, P.brass)
	local f = k:at(CFrame.Angles(0, rad(225), 0))
	f:rod(v3(0, 11, 7), v3(0, 11, 8.6), 2.6, P.brass, FLAT)
	f:box(v3(5, 1, 1), CFrame.new(0, 11, 9) * CFrame.Angles(0, 0, 0.5), P.brass, FLAT)
	f:box(v3(5, 3.6, 1.6), v3(0, 5.8, 7.6), P.ink, FLAT)
	Bits.sign(f, v3(0, 21.6, 9), 9, 2.4, "LUCKY DIP", P.board, rgb(232, 200, 128))
end

local function southWall(root: Kit)
	local k = Bits.facing(root:group("Shirts"), v3(391, 0, 80), -Vector3.zAxis)
	-- a rail of shirts for all shapes
	k:rod(v3(-24, 52, 4), v3(24, 52, 4), 0.6, P.brass, FLAT)
	for _, x in { -23, 23 } do
		k:rod(v3(x, 52, 0), v3(x, 52, 4), 0.6, P.brass, FLAT)
	end
	for i, c in { SUN, MINT, RUST, LILAC } do
		local g = k:at(CFrame.new(-17 + (i - 1) * 11.4, 0, 4) * CFrame.Angles(0, 0, i % 2 * 0.06 - 0.03))
		local w = if i == 3 then 4.6 else 3.4
		g:hoop(CFrame.new(0, 51, 0), 0.9, 0.24, 6, L.steel, FLAT)
		g:box(v3(w * 2, 12, 1.2), v3(0, 42.6, 0), c, FLAT)
		for _, d in { -1, 1 } do
			g:box(v3(4.6, 3.4, 1.1), CFrame.new(d * (w + 1.4), 46.6, 0) * CFrame.Angles(0, 0, d * -0.6), c, FLAT)
		end
		if i == 1 then
			Bits.sign(g, v3(0, 43, 0.8), 6, 4, "I SAW\nBONES", c)
		elseif i == 2 then
			Bits.bone(g, v3(-2, 41.6, 0.8), v3(2, 44, 0.8), 0.5, CREAM, FLAT)
		elseif i == 3 then
			g:egg(v3(5, 6, 0.6), v3(0, 43, 0.7), SUN, FLAT)
		else
			Bits.star(g, CFrame.new(0, 43, 0.8), 2, SUN)
		end
	end
	-- cupboard below with rolled posters in bins
	k:span(-28, 0, 0, 24, 20, 10, CORAL, SOLID)
	k:span(-29, 20, 0, 25, 21.4, 11, L.oak, SOLID)
	for i = 0, 4 do
		k:span(-27 + i * 10.4, 2, 10, -18.6 + i * 10.4, 18, 10.4, Kit.shade(CORAL, if i % 2 == 0 then 1.1 else 0.88), FLAT)
	end
	plush(k, CFrame.new(-20, 21.4, 5) * CFrame.Angles(0, 0.3, 0), 1.1, "rex", SUN)
	for i = 0, 5 do
		k:rod(
			v3(-6 + i * 2.2, 21.4, 4 + i % 2 * 2),
			v3(-6.6 + i * 2.6, 33 + i * 3 % 5, 3.4 + i % 2 * 2),
			0.9,
			if i % 2 == 0 then CREAM else MINT,
			FLAT
		)
	end
	globe(k, v3(16, 21.4, 5), 1.4, 1)
	Bits.board(k, v3(0, 62, 1), 32, 4.4, "YOU WERE HERE. PROVE IT")
	-- poster
	local e = Bits.facing(root, v3(337, 0, 70), Vector3.xAxis)
	Bits.sign(e, v3(0, 44, 0.4), 13, 18, "ADOPT\nA\nWHALE", P.space, rgb(214, 206, 186))
	-- postcards that turn
	local s = root:group("Postcards", v3(352, 0, 62))
	s:cyl(v3(0, 0, 0), 4, 1, L.iron)
	s:rod(v3(0, 1, 0), v3(0, 34, 0), 0.5, L.steel, FLAT)
	for r = 0, 3 do
		for i = 0, 4 do
			s:box(
				v3(5, 5.6, 0.3),
				CFrame.Angles(0, i * 1.257 + r * 0.2, 0) * CFrame.new(0, 11 + r * 6.8, 4),
				({ SUN, flat(74, 98, 120), RUST, MINT, CREAM, LILAC })[(r * 3 + i) % 6 + 1],
				FLAT
			)
		end
	end
	s:ball(v3(0, 35, 0), 1, CORAL)
end

local function above(root: Kit)
	local k = root:group("ShopExtras")
	-- a model of the big one hangs over the till, a third of the size
	local w = k:at(CFrame.new(391, 84, -18) * CFrame.Angles(0, 0.5, 0))
	local bone, dim = P.boneSmooth, P.boneDark
	local last = v3(0, 0, 20)
	for i = 1, 16 do
		local t = i / 16
		local p = v3(0, 2 * math.sin(t * 3.4), 20 - t * 44)
		w:rod(last, p, 1 - t * 0.6, if i % 2 == 0 then bone else dim, FLAT)
		w:box(v3(0.4, 2.4 * (1 - t * 0.7), 1.1), (last + p) / 2 + v3(0, 1.4, 0), bone, FLAT)
		last = p
	end
	for i = 0, 6 do
		w:hoop(CFrame.new(0, -3 + 1 * math.sin(i * 0.4), 11 - i * 2.4), 4 - math.abs(i - 2.4) * 0.4, 0.5, 8, bone, FLAT, 25, 335)
	end
	w:egg(v3(5, 3.4, 8), v3(0, 0.6, 24), bone, FLAT)
	w:egg(v3(2.4, 1.6, 9), v3(0, 0, 30), bone, FLAT)
	for _, d in { -1, 1 } do
		w:rod(v3(d * 2, -2, 21), v3(d * 0.6, -2.4, 34), 0.5, bone, FLAT)
		w:rod(v3(d * 3, -2, 13), v3(d * 9, -6, 8), 0.7, bone, FLAT)
		w:rod(v3(d * 9, -6, 8), v3(d * 13, -8, 2), 0.5, dim, FLAT)
		w:rod(v3(0, 1, d * 11), v3(0, 14, d * 11), 0.12, L.steel, FLAT)
	end
	for i = 0, 4 do
		k:span(341 + i * 24, 96, -80, 344 + i * 24, 100, 80, L.oakDark, FLAT)
	end
	-- a worn runner from the door to the till
	k:span(340, 0, 30, 440, 0.16, 48, { c = rgb(48, 74, 66), m = Enum.Material.Carpet }, FLAT)
	for _, z in { 31, 46.4 } do
		k:span(340, 0.1, z, 440, 0.2, z + 0.6, SUN, FLAT)
	end
	for i = 0, 8 do
		k:span(336 + i * 13, 0, -80, 336.3 + i * 13, 0.08, 80, L.oak, FLAT)
	end
	Bits.board(k, CFrame.new(337.6, 78, 40) * CFrame.Angles(0, math.pi / 2, 0), 26, 4, "ANCIENT EGYPT")
	-- a sign over the coffin's back door
	Bits.board(k, CFrame.new(337.6, 56, -6) * CFrame.Angles(0, math.pi / 2, 0), 18, 2.4, "MUMMIES 10% OFF")
end

function Shop.build(k: Kit)
	northShelves(k)
	counter(k)
	windowSide(k)
	luckyDip(k)
	southWall(k)
	above(k)
	for _, p in { v3(362, 74, -44), v3(418, 74, -44), v3(362, 74, 48), v3(410, 74, 40) } do
		local g = k:group("ShopLamp", p)
		g:rod(v3(0, 4, 0), v3(0, 24, 0), 0.3, P.brass, FLAT)
		g:lathe(v3(0, 0, 0), { { 5.4, 1 }, { 4.6, 1.2 }, { 3.2, 1.2 }, { 1.4, 1.2 } }, P.marbleGreen, FLAT)
		local glow = g:ball(v3(0, -0.2, 0), 1.7, P.lampGlow, FLAT)
		g:lamp(glow, 58, 2.6, rgb(255, 196, 126))
	end
end

return Shop
