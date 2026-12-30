--!strict
-- Behind the shop: the Doll Hospital (warm, kind, a little odd) and the stock room with The Keep (cold, stacked, armed).
local Kit = require(script.Parent.Parent.Parent.House.Kit)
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
local HIDDEN: Kit.Opts = { q = true, shadow = false, name = "Solid" }
local CLEAR: Look = { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }
local STAMP = Enum.Font.SpecialElite

local Back = {}

local function cot(k: Kit, x: number, z: number, blanket: Look): Kit
	local g = k:group("Cot", CFrame.new(x, 0, z))
	g:span(-12, 14, -19, 12, 17, 19, P.cream, SOLID)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			g:cyl(v3(sx * 11, 0, sz * 18), 0.9, if sz == -1 then 32 else 24, P.tin, FINE)
		end
	end
	for _, q in { { -18, 30 }, { 18, 22 } } do
		g:rod(v3(-11, q[2], q[1]), v3(11, q[2], q[1]), 0.8, P.tin, FINE)
		for i = -1, 1 do
			g:rod(v3(i * 5.4, 16, q[1]), v3(i * 5.4, q[2], q[1]), 0.5, P.tin, FINE)
		end
	end
	g:egg(v3(18, 6, 9), v3(0, 19, -13), P.paper, FINE)
	g:box(v3(24.6, 4.6, 24), v3(0, 18.4, 6.6), blanket)
	g:box(v3(24.8, 4.8, 3), v3(0, 18.5, -5), P.paper, FINE)
	return g
end

local function hospital(root: Kit)
	local k = root:group("Ward", v3(0, 0, 0))
	-- two beds along the west wall; the third patient has discharged himself
	local a = cot(k, -224, -168, P.coral)
	Goods.plush(a, CFrame.new(0, 17, -9) * CFrame.Angles(rad(-28), 0, 0), 1.3, P.honey, { patch = P.paper })
	a:rod(v3(4, 21, 14), v3(4, 34, 24), 2.6, P.paper) -- leg in plaster, hung from the ceiling by a yo-yo
	a:rod(v3(4, 34, 24), v3(4, 118, 24), 0.2, P.ink, FINE)
	a:rod(v3(3, 60, 24), v3(5, 60, 24), 3, P.mustard, FINE)
	-- workbench along the west wall
	k:span(-240, 36, -276, -212, 39, -192, L.oakLight, SOLID)
	k:span(-238, 0, -274, -216, 36, -194, Kit.shade(L.sageDark, 0.6), SOLID)
	for i = 0, 5 do
		k:span(
			-215.6,
			6 + i % 2 * 14,
			-272 + math.floor(i / 2) * 26,
			-214.6,
			18 + i % 2 * 14,
			-248 + math.floor(i / 2) * 26,
			Kit.shade(L.sageDark, 0.72 + i % 3 * 0.05),
			FINE
		)
		k:ball(v3(-214, 12 + i % 2 * 14, -260 + math.floor(i / 2) * 26), 0.9, L.brass, FINE)
	end
	local labels = { "LEFT ARMS", "MORE LEFT ARMS", "SQUEAKS", "GROWLS", "BUTTONS", "HOPE" }
	for i, words in labels do
		sign(
			k,
			CFrame.new(-214.4, 9 + (i - 1) % 2 * 14, -260 + math.floor((i - 1) / 2) * 26) * CFrame.Angles(0, rad(90), 0),
			12,
			3,
			words,
			P.paper,
			P.ink.c,
			{ thick = 0.3 }
		)
	end
	-- jars of glass eyes, looking the other way
	for i, z in { -200, -218 } do
		k:cyl(v3(-232, 39, z), 4, 9, P.glass)
		for j = 0, 5 do
			local b = v3(-232 + math.cos(j * 2.4) * 2.2, 41 + j * 1.1, z + math.sin(j * 2.4) * 2.2)
			k:ball(b, 1.3, P.paper, FINE)
			k:ball(b + v3(0.8, 0, if i == 1 then 0.7 else -0.7), 0.7, if j % 2 == 0 then P.choc else P.teal, FINE)
		end
		k:cyl(v3(-232, 48, z), 4.2, 1, L.brass, FINE)
	end
	-- sewing machine, thread running off the bench
	local m = k:group("SewingMachine", CFrame.new(-228, 39, -238) * CFrame.Angles(0, rad(90), 0))
	m:box(v3(20, 1.6, 9), v3(0, 0.8, 0), L.walnut)
	m:box(v3(4, 11, 5), v3(7, 7, 0), P.ink)
	m:box(v3(17, 4, 4.4), v3(0, 12.6, 0), P.ink)
	m:box(v3(3, 6, 4), v3(-7, 9, 0), P.ink, FINE)
	m:rod(v3(-7, 6, 0), v3(-7, 2, 0), 0.3, P.tin, FINE)
	m:rod(v3(9.4, 11, 0), v3(10.4, 11, 0), 3.4, L.brass, FINE)
	m:cyl(v3(1, 14.6, 0), 1, 3, P.coral, FINE)
	m:box(v3(12, 0.4, 14), CFrame.new(-7, 1.9, 4), P.mint, FINE)
	-- operating table in the middle: a rocking horse, a robot surgeon, a lamp like a flower
	local t = k:group("OperatingTable", v3(-132, 0, -240))
	t:span(-26, 36, -13, 26, 39, 13, P.cream, SOLID)
	t:cyl(v3(0, 0, 0), 6, 36, P.tin, SOLID)
	t:cyl(v3(0, 0, 0), 13, 3, P.tin, SOLID)
	t:box(v3(48, 0.8, 24), v3(0, 39.2, 0), P.mint, FINE)
	Goods.horse(t, CFrame.new(-10, 46, -2) * CFrame.Angles(0, 0, rad(90)) * CFrame.Angles(0, rad(90), 0), 0.9, P.paper)
	for i, q in { { -20, 8 }, { -12, 9.4 }, { 21, -6 } } do -- spoon, fork, jam: instruments
		t:rod(v3(q[1], 40, q[2]), v3(q[1] + 6, 40, q[2] + 1), 0.4, P.tin, FINE)
		t:egg(v3(2.6, 0.8, 2), v3(q[1] + 6.6, 40, q[2] + 1.1), if i == 3 then P.coral else P.tin, FINE)
	end
	Goods.robot(k, CFrame.new(-106, 0, -262) * CFrame.Angles(0, rad(-34), 0), 2.9, P.cream, P.mint, 1)
	k:box(v3(22, 48, 14), v3(-106, 24, -262), CLEAR, HIDDEN)
	Goods.heart(k, CFrame.new(-110.4, 23, -255.6) * CFrame.Angles(0, rad(-34), 0), 11, P.coral)
	local o = k:group("OperatingLamp", v3(-132, 96, -244))
	o:rod(v3(0, 22, 0), v3(0, 3, 0), 0.8, P.tin, FINE)
	o:cyl(v3(0, 0, 0), 5, 3, P.tin)
	for i = 0, 5 do
		local t0 = i * math.pi / 3
		o:cyl(v3(math.cos(t0) * 9, -1, math.sin(t0) * 9), 4.4, 3, P.cream, FINE)
		o:cyl(v3(math.cos(t0) * 9, -1.6, math.sin(t0) * 9), 3.4, 0.8, P.glow, { shadow = false, light = true })
	end
	o:lamp(o:ball(v3(0, -2, 0), 2.4, P.glow, { shadow = false, light = true }), 60, 3, rgb(255, 206, 150))
	-- shelves on the back wall: waiting room, sorted by complaint
	for _, y in { 46, 72 } do
		k:span(-236, y - 2, -300, -104, y, -286, L.oak, SOLID)
		for j = 0, 3 do
			k:bar(v3(-230 + j * 40, y - 2, -288), v3(-230 + j * 40, y - 10, -299), 1.4, 1.4, L.oakDark, FINE)
		end
		k:box(v3(120, 0.5, 1), v3(-170, y - 2.4, -288), L.oakDark, FINE)
	end
	Goods.plush(k, v3(-224, 46, -293), 1.2, P.lilac, { ears = "long", scarf = P.paper })
	Goods.dino(k, CFrame.new(-199, 46, -293) * CFrame.Angles(0, 0.2, 0), 0.9, P.teal)
	Goods.duck(k, CFrame.new(-178, 46, -293) * CFrame.Angles(0, 0.5, 0), 1)
	k:box(v3(3, 1.6, 3), v3(-176.6, 54, -290), P.paper, FINE)
	Goods.penguin(k, v3(-116, 46, -293), 1.2, P.night, P.coral)
	Goods.nesting(k, v3(-132, 46, -293), 1.1, P.plum)
	Goods.snail(k, CFrame.new(-218, 72, -293), 1, P.mint, P.coral)
	Goods.rings(k, v3(-196, 72, -293), 0.9, true)
	Goods.elephant(k, CFrame.new(-172, 72, -294) * CFrame.Angles(0, 0.3, 0), 0.94, P.grey)
	Goods.jack(k, v3(-146, 72, -293), 1, P.coral, 5)
	Goods.soldier(k, v3(-120, 72, -293), 1.3, P.coral)
	for i, q in
		{
			{ -224, 41.4, "SAD" },
			{ -190, 41.6, "LEAKING" },
			{ -124, 41, "JUST VISITING" },
			{ -212, 67.6, "DIZZY" },
			{ -150, 67.4, "OVER-EXCITED" },
		} :: { { any } }
	do
		sign(k, v3(q[1], q[2], -285.6), 7 + #q[3], 3.6, q[3], P.paper, P.ink.c, { turn = i * 3 % 5 - 2 })
	end
	-- X-ray wall by the hatch: a bear, what it swallowed
	local x = k:group("XRay", CFrame.new(-64.6, 58, -236) * CFrame.Angles(0, rad(-90), 0))
	x:box(v3(30, 38, 1.6), v3(0, 0, 0), P.tin)
	x:box(v3(27, 35, 0.6), v3(0, 0, 0.9), { c = rgb(96, 170, 186), m = M.Neon }, { shadow = false, light = true })
	local shade = Kit.paint(P.night, rgb(40, 74, 96))
	x:egg(v3(16, 17, 0.6), v3(0, -6, 1.3), shade, FINE)
	x:egg(v3(14, 12, 0.6), v3(0, 8, 1.3), shade, FINE)
	for _, s in { -1, 1 } do
		x:egg(v3(5, 5, 0.6), v3(s * 5.6, 14, 1.3), shade, FINE)
	end
	x:box(v3(6, 2.6, 0.4), v3(0, -6, 1.7), P.paper, FINE) -- a toy car
	x:ball(v3(-2, -7.6, 1.6), 0.9, P.paper, FINE)
	x:ball(v3(2, -7.6, 1.6), 0.9, P.paper, FINE)
	sign(x, v3(0, 22.6, 0.4), 18, 3.6, "FOUND THE CAR", P.paper, P.ink.c, { turn = 2 })
	-- cabinet of spare heads under it, and the conveyor to the stock room
	k:span(-80, 0, -290, -64, 42, -208, Kit.shade(P.cream, 0.6), SOLID)
	for i = 0, 3 do
		k:span(-81, 4, -288 + i * 20.4, -80, 39, -269.6 + i * 20.4, Kit.shade(P.cream, 0.68), FINE)
		k:box(v3(1, 3, 1), v3(-81.4, 22, -271 + i * 20.4), L.brass, FINE)
	end
	sign(k, CFrame.new(-81.4, 30, -258) * CFrame.Angles(0, rad(-90), 0), 15, 6, "SPARE GRINS", P.paper, P.ink.c, { turn = 2 })
	k:span(-108, 28, -192, -64, 32, -164, P.ink, SOLID)
	k:span(-108, 26, -193.6, -64, 34, -192, P.tin, FINE)
	k:span(-108, 26, -164, -64, 34, -162.4, P.tin, FINE)
	for i = 0, 5 do
		k:rod(v3(-105 + i * 8, 32, -191.6), v3(-105 + i * 8, 32, -164.4), 1, P.tin, FINE)
	end
	for _, px in { -104, -70 } do
		k:span(px - 1.4, 0, -190, px + 1.4, 28, -166, P.tin, FINE)
	end
	-- eye test for bears, by the counter
	sign(
		k,
		CFrame.new(-239, 78, -190) * CFrame.Angles(0, rad(90), 0),
		22,
		30,
		"B\nE A R\nB E A R\nNOT BEAR",
		P.paper,
		P.ink.c,
		{ turn = -2 }
	)
	k:lamp(k:box(Vector3.one, v3(-200, 66, -218), CLEAR, FINE), 60, 1.8, rgb(150, 200, 220))
end

-- Steel rack against a wall. Pen: x along it, z = 0 the wall, +Z the room.
local function rack(root: Kit, at: CFrame, w: number, tops: { number })
	local k = root:group("Rack", at)
	k:span(-w / 2, 0, 0, w / 2, tops[#tops], 25, CLEAR, HIDDEN)
	for _, x in { -w / 2, 0, w / 2 } do
		for _, z in { 1, 25 } do
			k:span(x - 1, 0, z - 1, x + 1, tops[#tops] + 5, z + 1, Kit.shade(P.mustard, 0.8), FINE)
		end
	end
	for _, y in tops do
		k:span(-w / 2, y - 1.6, 0, w / 2, y, 26, L.steel, { shadow = y == tops[1] })
		k:span(-w / 2, y - 3, 25.6, w / 2, y - 0.4, 26.4, Kit.shade(P.mustard, 0.8), FINE)
	end
	return k
end

local function stock(root: Kit)
	-- conveyor out of the hatch, along the wall, stopped by a scarf
	local c = root:group("Conveyor", v3(-56, 0, -178))
	c:span(0, 30, -14, 62, 34, 14, P.ink, SOLID)
	for _, z in { -15.4, 14 } do
		c:span(0, 28, z, 62, 36, z + 1.4, Kit.shade(P.mustard, 0.8), FINE)
	end
	for i = 0, 7 do
		c:rod(v3(4 + i * 7.8, 34, -13.6), v3(4 + i * 7.8, 34, 13.6), 1, P.tin, FINE)
	end
	for _, x in { 8, 56 } do
		c:span(x - 1.6, 0, -13, x + 1.6, 30, 13, L.steel, FINE)
	end
	for i = 0, 3 do
		c:rod(v3(46 + i * 1.8, 35.6, -12 + i * 8), v3(48 + i * 1.6, 35.6, -4 + i * 8), 1.4, if i % 2 == 0 then P.coral else P.cream, FINE)
	end
	-- racks with the boxes nobody opened
	local e = rack(root, CFrame.new(240, 0, -240) * CFrame.Angles(0, rad(-90), 0), 128, { 5, 37, 70 })
	local stamps = {
		"DUCKS",
		"NOT DUCKS",
		"FRAGILE-ISH",
		"SAND (1)",
		"ECHOES",
		"LEFT SHOES",
		"THIS WAY UP",
		"WHICH WAY UP?",
		"MONDAYS",
		"GLITTER. NO.",
		"HATS, SMALL",
		"KITTENS (TOY)",
	}
	local n = 0
	for level, y in { 5, 37 } do
		local x = -58
		for i = 0, 5 do
			n += 1
			local w, h = 15 + (i * 7 + level * 5) % 9, 16 + (i * 11 + level * 3) % 11
			if not (i == 2 and level == 1) then
				Goods.carton(
					e,
					CFrame.new(x + w / 2, y, 13) * CFrame.Angles(0, rad((i * 13) % 11 - 5), 0),
					v3(w, h, 19),
					stamps[n],
					false,
					0.9 + i % 3 * 0.08
				)
			else -- somebody lives in this one
				e:box(v3(w, 1, 19), v3(x + w / 2, y + h, 13), P.card)
				e:box(v3(w, h, 1), v3(x + w / 2, y + h / 2, 4), P.choc, FINE)
				for _, s in { -1, 1 } do
					e:box(v3(1, h, 19), v3(x + w / 2 + s * w / 2, y + h / 2, 13), P.card, FINE)
				end
				Goods.mouse(e, v3(x + w / 2 - 3, y, 16), 1.5, P.grey)
				e:box(v3(8, 3, 6), v3(x + w / 2 + 3, y + 1.6, 9), P.coral, FINE)
				e:ball(v3(x + w / 2, y + h - 3, 12), 0.9, P.glow, FINE)
			end
			x += w + 1.5 + (i * 5 % 4)
		end
	end
	for i, q in { { -44, 20 }, { -18, 14 }, { 4, 22 }, { 40, 17 } } do
		Goods.carton(
			e,
			CFrame.new(q[1], 70, 13) * CFrame.Angles(0, rad(i * 8 - 18), 0),
			v3(q[2], 14 + i * 2, 18),
			({ "SPARE SKY", "DO NOT SHAKE", "SHAKE", "ALL THE WARRANTIES" })[i],
			false,
			1.04
		)
	end
	-- low bench by the back wall with a gun nest place, and tall stacks either side of the fort: cover to dive behind
	local b = root:group("PackingBench", v3(192, 0, -326))
	b:span(-22, 0, -12, 22, 34, 12, Kit.shade(L.oak, 0.9), SOLID)
	b:span(-23, 34, -13, 23, 36, 13, L.oakLight, SOLID)
	sign(b, v3(0, 20, 12.3), 22, 5, "PACK. SIGH. REPEAT.", P.paper, P.ink.c, { font = STAMP, turn = 1 })
	local w = root:group("BoxStacks")
	Goods.carton(w, CFrame.new(-42, 0, -298) * CFrame.Angles(0, 0.06, 0), v3(26, 30, 30), "GRAVITY, 40 KG", true, 0.92)
	Goods.carton(w, CFrame.new(-42, 30, -298) * CFrame.Angles(0, -0.1, 0), v3(24, 24, 26), "FEATHERS, ALSO 40 KG", true, 1)
	Goods.carton(w, CFrame.new(-44, 0, -240) * CFrame.Angles(0, -0.05, 0), v3(20, 22, 24), "BUBBLES (FLAT)", true, 1.05)
	Goods.carton(w, CFrame.new(-45, 22, -241) * CFrame.Angles(0, 0.16, 0), v3(16, 15, 18), "OPEN ME", true, 0.96)
	Goods.carton(w, CFrame.new(150, 0, -168) * CFrame.Angles(0, 0.2, 0), v3(1, 1, 1), nil, false)
	-- a fork-lift for dolls, keys left in
	local f = root:group("ForkLift", CFrame.new(208, 0, -166) * CFrame.Angles(0, rad(-20), 0))
	Goods.car(f, v3(0, 0, 0), 2.6, P.mustard, "racer")
	for _, s in { -1, 1 } do
		f:box(v3(1.6, 40, 2), v3(s * 4.6, 20, 15), P.ink)
		f:box(v3(1.6, 1, 13), v3(s * 4, 12, 22), P.tin, FINE)
	end
	f:box(v3(13, 9, 10), v3(0, 17, 22), Kit.shade(P.card, 0.95))
	f:box(v3(14, 24, 26), v3(0, 12, 0), CLEAR, HIDDEN)
	-- hanging tube lights, one of them tired; red lamps where the General gives orders
	for i, q in { { -10, -196 }, { 100, -190 }, { 184, -250 }, { -20, -306 }, { 110, -318 } } do
		local g = root:group("TubeLight", v3(q[1], 116, q[2]))
		g:box(v3(44, 2, 7), v3(0, 1.6, 0), P.tin, FINE)
		local tube = g:rod(
			v3(-20, 0, 0),
			v3(20, 0, 0),
			1.1,
			if i == 3 then { c = rgb(150, 190, 220), m = M.Neon } else P.grey,
			{ shadow = false, light = i == 3 }
		)
		for _, s in { -1, 1 } do
			g:rod(v3(s * 18, 2, 0), v3(s * 18, 14, 0), 0.2, P.ink, FINE)
		end
		if i == 3 then -- the others are off: he likes it that way
			g:lamp(tube, 60, 2.4, rgb(130, 170, 220))
		end
	end
	for i, q in { { 0, 100, -339 }, { 92, 100, -339 } } do
		root:cyl(v3(q[1], q[2], q[3] + 3), 2.4, 5, { c = rgb(255, 96, 72), m = M.Neon }, { shadow = false, light = true })
		if i == 1 then
			root:lamp(root:box(Vector3.one, v3(46, 92, -324), CLEAR, FINE), 60, 2.2, rgb(255, 96, 70)).Name = "Alarm1"
		end
	end
	-- the timetable of fun
	sign(
		root,
		CFrame.new(-55.4, 92, -250) * CFrame.Angles(0, rad(90), 0),
		36,
		20,
		"TODAY\n9:00 NO\n12:00 STILL NO\n15:00 INSPECTION OF NO",
		P.night,
		P.cream.c,
		{ font = STAMP, thick = 1.2 }
	)
end

-- The Keep, 150 wide: a real little fortress, made of what a toy shop has. Front z = -238.
-- Read from the door: runway lamps lead to the gate, the wall lies across, the command post stands over its middle; the left
-- bastion is low and broad, the right one a tall tower with the banner. Floodlights from the floor do the rest.
local FORT = v3(46, 0, -240)
local GUN: Look = { c = rgb(74, 78, 84), m = M.Metal, r = 0.14 }
local PLATE: Look = { c = rgb(92, 97, 102), m = M.DiamondPlate, r = 0.06 }
local RUST: Look = { c = rgb(94, 64, 48), m = M.CorrodedMetal }
local PLANK: Look = { c = rgb(100, 76, 56), m = M.WoodPlanks }
local SACK: Look = { c = rgb(106, 92, 68), m = M.SmoothPlastic }
local CLOTH: Look = Goods.BANNER
local SLIT: Look = { c = rgb(255, 168, 72), m = M.Neon }

-- wooden shipping crate standing on y = 0 of `at`
local function crate(k: Kit, at: CFrame, w: number, h: number, d: number, tone: number, words: string?)
	local g = k:at(at)
	local from = g:mark()
	local dark = Kit.shade(L.oakDark, tone * 0.8)
	g:box(v3(w, h, d), v3(0, h / 2, 0), Kit.shade(PLANK, tone), SOLID)
	for _, y in { 1.2, h - 1.2 } do
		g:box(v3(w + 1, 2.4, d + 1), v3(0, y, 0), dark, FINE)
	end
	for _, s in { -1, 1 } do
		g:box(v3(2.4, h, 1), v3(s * (w / 2 - 1.2), h / 2, d / 2 + 0.3), dark, FINE)
	end
	g:sculpt("store", "crate", nil, { from = from, size = v3(w / 30, h / 24, d / 28) })
	if words then
		sign(
			g,
			v3(0, h * 0.5, d / 2 + 0.1),
			w * 0.66,
			h * 0.26,
			words,
			Kit.shade(PLANK, tone),
			rgb(40, 32, 28),
			{ font = STAMP, thick = 0.2, turn = w % 3 - 1 }
		)
	else
		local a = math.atan2(h - 5, w - 5)
		g:box(v3(math.sqrt((w - 5) ^ 2 + (h - 5) ^ 2), 1.8, 0.8), CFrame.new(0, h / 2, d / 2 + 0.2) * CFrame.Angles(0, 0, a), dark, FINE)
	end
end

-- a row of bean bags from a to b, two high
local function sacks(k: Kit, a: Vector3, b: Vector3, rows: number)
	local n = math.max(1, math.floor((b - a).Magnitude / 5.6))
	for row = 0, rows - 1 do
		for i = 0, n - 1 - row % 2 do
			local at = a:Lerp(b, (i + 0.5 + row % 2 * 0.5) / n) + v3(0, 1.6 + row * 3.1, 0)
			k:egg(
				v3(7, 3.9, 5),
				Kit.along(at, at + (b - a)) * CFrame.Angles(0, rad(90 + (i * 7 + row * 5) % 9 - 4), rad((i * 5 + row) % 7 - 3)),
				Kit.shade(SACK, 0.84 + (i * 3 + row * 2) % 5 * 0.07),
				{ shadow = row == 0 }
			)
		end
	end
end

-- barbed wire: paper clips, pulled open and wound up
local function wire(k: Kit, a: Vector3, b: Vector3, r: number)
	local n = math.max(2, math.floor((b - a).Magnitude / (r * 1.15)))
	for i = 0, n do
		local at = a:Lerp(b, i / n)
		local c, d = at + v3(0, r * 0.9, 0), (b - a).Unit
		k:hoop(Kit.along(c - d, c + d) * CFrame.Angles(0, rad(i % 2 * 24 - 12), 0), r, 0.5, 6, P.tin, FINE)
	end
	k:rod(a + v3(0, r * 1.9, 0), b + v3(0, r * 1.9, 0), 0.16, P.tin, FINE)
end

local function flood(k: Kit, at: Vector3, to: Vector3, c: Color3, bright: number, angle: number)
	local g = k:at(Kit.along(at - (to - at), to)) -- midway is `at`
	local body = g:box(v3(6, 6, 4), Vector3.zero, GUN)
	g:rod(v3(0, 0, -1.8), v3(0, 0, -3), 3.6, GUN, FINE)
	g:rod(v3(0, 0, -2.9), v3(0, 0, -3.2), 3, { c = c, m = M.Neon }, FINE)
	local spot = Instance.new("SpotLight")
	spot.Name = "Flood"
	spot.Face = Enum.NormalId.Front
	spot.Angle, spot.Range, spot.Brightness, spot.Color, spot.Shadows = angle, 60, bright, c, false
	spot.Parent = body
end

local function slit(k: Kit, at: CFrame, w: number)
	k:box(v3(w + 2.4, 4.6, 1), at, GUN, FINE)
	k:box(v3(w, 1.7, 0.6), at * CFrame.new(0, -0.2, 0.4), SLIT, FINE)
	k:box(v3(w + 3, 1, 2.6), at * CFrame.new(0, 2.6, 1), GUN, FINE)
end

local function fort(root: Kit)
	local shell = root:group("FortShell", FORT)
	local model = shell.parent :: Model

	-- left bastion: crates, armour leaning on them, bean bags round the machine gun
	crate(shell, CFrame.new(-62, 0, 0) * CFrame.Angles(0, rad(3), 0), 32, 26, 30, 0.86, "ENGINES")
	crate(shell, CFrame.new(-60, 26, -1) * CFrame.Angles(0, rad(-5), 0), 27, 22, 26, 0.72)
	shell:box(v3(30, 2, 28), v3(-60, 49, -1), PLATE, SOLID)
	shell:box(v3(15, 21, 1), CFrame.new(-52, 11, 17) * CFrame.Angles(rad(-14), 0, rad(3)), RUST)
	sacks(shell, v3(-73, 50, 10), v3(-47, 50, 10), 2)
	sacks(shell, v3(-72, 50, -13), v3(-72, 50, 7), 2)
	slit(shell, CFrame.new(-61, 38, 12.4) * CFrame.Angles(0, rad(-5), 0), 13)
	crate(shell, CFrame.new(-84, 0, -16) * CFrame.Angles(0, rad(-12), 0), 15, 17, 18, 0.95)

	-- right tower: twice as tall, steel cladding over crates, the banner down its front
	crate(shell, CFrame.new(60, 0, -3) * CFrame.Angles(0, rad(-3), 0), 34, 27, 32, 0.8, "AMMUNITION")
	local tower = shell:mark()
	shell:box(v3(29, 26, 27), v3(60, 40, -4), Kit.shade(PLATE, 0.86), SOLID)
	shell:box(v3(26, 27, 24), v3(60, 66, -4), Kit.shade(GUN, 0.92), SOLID)
	for _, s in { -1, 1 } do -- corner irons, riveted
		shell:bar(v3(60 + s * 14.6, 27, 10), v3(60 + s * 12.6, 80, 8.4), 2.6, 2.6, GUN, FINE)
		for i = 0, 5 do
			shell:ball(v3(60 + s * (14.4 - i * 0.36), 31 + i * 9, 11.3 - i * 0.3), 0.7, P.tin, FINE)
		end
	end
	for _, y in { 53, 79.6 } do
		shell:box(v3(33, 2.2, 30), v3(60, y, -4), GUN, { q = true })
	end
	shell:box(v3(12, 15, 0.8), CFrame.new(70, 38, 10.2) * CFrame.Angles(0, 0, rad(-4)), RUST, FINE)
	shell:sculpt("store", "keep", v3(60, 0, -4), { from = tower })
	slit(shell, CFrame.new(66.5, 76, 8.6), 9)
	slit(shell, CFrame.new(45.4, 64, -4) * CFrame.Angles(0, rad(-90), 0), 11)
	slit(shell, CFrame.new(45, 42, -4) * CFrame.Angles(0, rad(-90), 0), 13)
	sacks(shell, v3(46, 80.7, 8), v3(74, 80.7, 8), 1)
	-- his colours: graphite cloth, torn along the foot, with the tower off his cap. Nothing else on it
	local flag = shell:at(CFrame.new(60, 65.5, 10) * CFrame.Angles(rad(-2), 0, rad(-1.2)))
	flag:rod(v3(-12.4, 6.9, 0), v3(12.4, 6.9, 0), 0.5, L.brass, FINE)
	for i, drop in { 11.4, 13.4, 12.2, 13.8, 11.8, 13, 10.6 } do
		local x, fold = (i - 4) * 3.1, i % 2
		flag:box(
			v3(3.4, drop, 0.5),
			CFrame.new(x, 6.6 - drop / 2, fold * 0.3) * CFrame.Angles(0, rad(fold * 12 - 6), 0),
			Kit.shade(CLOTH, 0.88 + fold * 0.2),
			FINE
		)
		flag:box(
			v3(2.2, 2.2, 0.4),
			CFrame.new(x + fold * 0.8 - 0.4, 6.7 - drop, fold * 0.3) * CFrame.Angles(0, 0, rad(45 + i * 5)),
			Kit.shade(CLOTH, 0.84 + fold * 0.18),
			FINE
		)
	end
	Goods.rook(flag, CFrame.new(0, 0.7, 0.6), 7)

	-- the wall: crates behind, plates in front, wire on top; not one bay like the next
	crate(shell, CFrame.new(-38, 0, -1) * CFrame.Angles(0, rad(2), 0), 18, 30, 13, 0.78)
	crate(shell, CFrame.new(36, 0, -1) * CFrame.Angles(0, rad(-3), 0), 16, 24, 13, 0.92, "FUEL")
	shell:box(v3(17, 11, 12), v3(35.6, 29.4, -1), Kit.shade(GUN, 1.05), SOLID)
	shell:box(v3(13, 20, 0.9), CFrame.new(-35, 10, 8.4) * CFrame.Angles(rad(-12), 0, rad(-5)), PLATE)
	shell:box(v3(11, 15, 0.9), CFrame.new(31, 8, 8.6) * CFrame.Angles(rad(-16), 0, rad(6)), RUST)
	slit(shell, CFrame.new(-38, 24, 6.4), 10)
	slit(shell, CFrame.new(35.6, 30, 5.4), 9)
	sacks(shell, v3(-48, 30, 2), v3(-26, 30, 2), 2)
	wire(shell, v3(-46, 36.6, 0), v3(-26, 36.6, 0), 2.8)
	wire(shell, v3(28, 35, 1), v3(45, 35, 1), 2.8)

	-- gatehouse: two steel piers and a lintel cut from a tin
	local gatehouse = shell:mark()
	for _, s in { -1, 1 } do
		shell:box(v3(9, 52, 17), v3(s * 19, 26, 0), Kit.shade(GUN, 0.9 + s * 0.06), SOLID)
		shell:box(v3(10, 3, 18), v3(s * 19, 1.5, 0), RUST, FINE)
		shell:bar(v3(s * 15.4, 3, 9), v3(s * 15.4, 50, 9), 1.6, 1, P.tin, FINE)
		for i = 0, 3 do
			shell:ball(v3(s * 21.4, 8 + i * 12, 8.8), 0.8, P.tin, FINE)
		end
		shell:cyl(v3(s * 19, 46, 10), 1.9, 3, { c = rgb(255, 96, 64), m = M.Neon }, FINE)
	end
	shell:box(v3(49, 14, 19), v3(0, 59, 0), Kit.shade(GUN, 0.84), SOLID)
	shell:box(v3(51, 2, 21), v3(0, 66, 0), PLATE, FINE)
	shell:sculpt("store", "gatehouse", nil, { from = gatehouse })
	sign(shell, v3(0, 59, 9.6), 36, 8, "THE KEEP", Kit.shade(GUN, 0.84), rgb(214, 200, 168), { font = STAMP, thick = 0.3 })

	-- command post over the gun: steel cabin, one long lit window, aerials
	local post = shell:mark()
	shell:box(v3(30, 27, 13), v3(0, 79, -17), Kit.shade(GUN, 0.8), SOLID)
	shell:box(v3(26, 14, 1), v3(0, 73, -10.4), RUST, FINE)
	for _, s in { -1, 1 } do
		shell:box(v3(2.4, 66, 2.4), v3(s * 13, 33, -20), GUN, FINE)
		slit(shell, CFrame.new(s * 15.4, 84, -17) * CFrame.Angles(0, rad(s * 90), 0), 7)
		shell:rod(v3(s * 15, 94, -10), v3(s * 15, 100, -10), 0.5, P.tin, FINE)
	end
	slit(shell, CFrame.new(0, 88, -10.2), 23)
	shell:box(v3(33, 2, 17), v3(0, 93, -16.5), PLATE, SOLID)
	shell:rod(v3(-15, 100, -10), v3(15, 100, -10), 0.5, P.tin, FINE)
	shell:rod(v3(13, 94, -23), v3(13, 124, -23), 0.5, P.tin, FINE)
	for i = 0, 2 do
		shell:rod(v3(9 + i, 106 + i * 6, -23), v3(17 - i, 106 + i * 6, -23), 0.25, P.tin, FINE)
	end
	shell:ball(v3(13, 124.6, -23), 1.1, { c = rgb(255, 80, 56), m = M.Neon }, FINE)
	shell:lathe(v3(-12, 94, -21), { { 0.9, 5 } }, P.tin, FINE) -- a sieve listens to the shop
	shell:rod(v3(-12, 101, -20), v3(-13.4, 102.4, -16.6), 5, P.tin, FINE)
	shell:rod(v3(-13, 102, -17.6), v3(-14.6, 104, -13), 0.4, GUN, FINE)

	shell:sculpt("store", "post", nil, { from = post })

	-- side walls run back
	crate(shell, CFrame.new(-61, 0, -27) * CFrame.Angles(0, rad(4), 0), 19, 25, 18, 0.9)
	crate(shell, CFrame.new(-59, 0, -47) * CFrame.Angles(0, rad(-6), 0), 21, 20, 17, 0.76, "ROTORS")
	crate(shell, CFrame.new(61, 0, -30) * CFrame.Angles(0, rad(-3), 0), 21, 30, 19, 0.84)
	crate(shell, CFrame.new(59, 0, -50) * CFrame.Angles(0, rad(7), 0), 19, 19, 17, 0.98)

	-- before the wall: wire, tank traps from rulers, runway lamps that lead in, two oil drums
	wire(shell, v3(-54, 0, 27), v3(-22, 0, 23), 3.4)
	wire(shell, v3(22, 0, 23), v3(48, 0, 26), 3.4)
	for i, q in { { -40, 35 }, { -20, 33 }, { 25, 34 }, { 46, 37 } } do
		local g = shell:at(CFrame.new(q[1], 4.4, q[2]) * CFrame.Angles(0, i * 1.3, 0))
		for _, d in { v3(1, 1, 0.5), v3(-1, 1, 0.5), v3(0, 0.75, -1.2) } do
			g:bar(d * -5.4, d * 5.4, 1.8, 1, if i % 2 == 0 then RUST else GUN, FINE)
		end
	end
	for i = 0, 3 do
		for _, s in { -1, 1 } do
			shell:cyl(v3(s * 13, 0, 20 + i * 13), 1.3, 0.8, GUN, FINE)
			shell:cyl(v3(s * 13, 0.8, 20 + i * 13), 0.8, 0.5, SLIT, FINE)
		end
	end
	for i, q in { { -26, 12 }, { -22.6, 16.4 } } do
		shell:cyl(v3(q[1], 0, q[2]), 2.9, 8, if i == 1 then RUST else Kit.shade(P.moss, 0.9))
		shell:cyl(v3(q[1], 3.7, q[2]), 3.1, 0.6, GUN, FINE)
	end
	sacks(shell, v3(20, 0, 14), v3(28, 0, 17), 3)
	model.PrimaryPart = shell:box(v3(2, 2, 2), v3(0, 1, -36), CLEAR, FINE)

	-- light: warm from the floor, one cold lamp behind, so the outline stands out
	flood(shell, v3(-33, 3, 33), v3(-58, 52, 4), rgb(255, 176, 96), 11, 80)
	flood(shell, v3(33, 3, 35), v3(58, 72, 4), rgb(255, 176, 96), 13, 74)
	flood(shell, v3(17, 3, 40), v3(-3, 74, 2), rgb(255, 196, 128), 10, 66)
	flood(shell, v3(8, 3, -66), v3(4, 96, -26), rgb(120, 160, 255), 5, 90)

	-- three guns. The red lens is what to aim at
	local function gun(i: number, at: Vector3, floor: number): Kit
		local t = root:group("FortTurret" .. i, at)
		local body = t:cyl(v3(0, -5, 0), 7.6, 8, Kit.shade(P.moss, 0.95), SOLID);
		(t.parent :: Model).PrimaryPart = body
		t:cyl(v3(0, -floor, 0), 8.8, floor - 5, GUN, SOLID)
		t:cyl(v3(0, -5.6, 0), 9.4, 1.2, P.tin, FINE)
		for j = 0, 5 do
			local a = j * math.pi / 3 + 0.5
			t:ball(v3(math.cos(a) * 8.6, -4.2, math.sin(a) * 8.6), 0.6, P.tin, FINE)
		end
		return t
	end
	local function barrel(t: Kit, x: number, y: number, r: number, len: number)
		t:rod(v3(x, y, 4), v3(x, y + 0.6, 4 + len * 0.45), r * 1.5, GUN, FINE)
		t:rod(v3(x, y + 0.6, 4 + len * 0.4), v3(x, y + 1.4, 4 + len), r, P.tin)
		t:rod(v3(x, y + 1.3, 3 + len), v3(x, y + 1.5, 6 + len), r * 1.45, GUN, FINE)
		t:rod(v3(x, y + 1.5, 5.8 + len), v3(x, y + 1.5, 6.3 + len), r * 0.9, L.oakLight, FINE) -- the cork
	end
	local function lens(t: Kit, at: Vector3)
		t:rod(at, at + v3(0, 0, 1), 1.9, GUN, FINE)
		t:rod(at + v3(0, 0, 0.8), at + v3(0, 0, 1.4), 1.4, { c = rgb(255, 84, 52), m = M.Neon }, FINE)
	end
	local olive = { c = rgb(98, 104, 74), m = M.Metal, r = 0.08 } :: Look
	-- 1: four barrels behind a shield
	local quad = gun(1, v3(-14, 62, -240), 12)
	for _, s in { -1, 1 } do
		quad:box(v3(8.6, 12, 1), CFrame.new(s * 5.4, 3.6, 5) * CFrame.Angles(rad(-10), rad(s * 14), 0), olive)
		quad:rod(v3(s * 6.4, 0.6, -5), v3(s * 6.4, 0.6, 1), 3, GUN, FINE)
		barrel(quad, s * 2, 1.6, 0.7, 13)
		barrel(quad, s * 2, 5, 0.7, 13)
	end
	lens(quad, v3(0, 9.4, 3.4))
	quad:box(v3(5, 3, 4), v3(0, 9.2, 1.6), olive, FINE)
	-- 2: one long gun, high on the tower
	local b = gun(2, v3(106, 91, -244), 10.6)
	b:box(v3(13, 8, 12), v3(0, 3.6, -1.6), olive)
	b:wedge(v3(13, 8, 6), CFrame.new(0, 3.6, 7) * CFrame.Angles(0, math.pi, 0), olive, FINE)
	b:box(v3(14, 1, 13), v3(0, 8, -1.6), GUN, FINE)
	barrel(b, 0, 3.4, 1.7, 22)
	lens(b, v3(-4.6, 5.8, 5))
	b:cyl(v3(3.4, 8.4, -3), 2.6, 1.2, olive, FINE)
	-- 3: twin guns in a round turret over the gate
	local c3 = gun(3, v3(46, 80, -240), 13)
	c3:egg(v3(16, 11, 16), v3(0, 3.6, 0), olive)
	c3:cyl(v3(0, 8, -1.6), 2.8, 1.4, GUN, FINE)
	for _, s in { -1, 1 } do
		barrel(c3, s * 3.2, 3, 1.15, 16)
	end
	lens(c3, v3(0, 6, 6.6))

	-- gate: two steel leaves on an oak door, a furnace glow behind bars where it is weak
	local g = root:group("FortGate", v3(46, 22, -235))
	local door = g:box(v3(28, 44, 3), Vector3.zero, Kit.shade(L.oakDark, 0.9), SOLID);
	(g.parent :: Model).PrimaryPart = door
	for _, s in { -1, 1 } do
		g:box(v3(13, 42, 1), v3(s * 7, 0, 1.9), Kit.shade(PLATE, 0.92 + s * 0.05), FINE)
		for _, y in { -17, -6, 17 } do
			g:box(v3(13.4, 2.4, 0.8), v3(s * 7, y, 2.8), GUN, FINE)
			for j = 0, 2 do
				g:ball(v3(s * (3 + j * 4.4), y, 3.3), 0.6, P.tin, FINE)
			end
		end
	end
	g:bar(v3(-13, -15, 3), v3(-1, 14, 3), 2, 0.8, GUN, FINE)
	g:bar(v3(13, -15, 3), v3(1, 14, 3), 2, 0.8, GUN, FINE)
	g:rod(v3(0, 4, 2), v3(0, 4, 4.4), 8, GUN)
	g:rod(v3(0, 4, 4.2), v3(0, 4, 5), 6, { c = rgb(255, 150, 60), m = M.Neon }, { shadow = false, light = true })
	for i = -1, 1 do
		g:rod(v3(i * 3.4, -2.4, 5.6), v3(i * 3.4, 10.4, 5.6), 0.6, GUN, FINE)
	end
	for i = 0, 7 do
		local t0 = i * math.pi / 4
		g:ball(v3(math.cos(t0) * 7.1, 4 + math.sin(t0) * 7.1, 4.4), 0.8, L.brass, FINE)
	end
	sign(g, v3(0, 16.6, 3.8), 15, 3.4, "NO ONE LEAVES.", P.paper, P.ink.c, { font = STAMP, turn = -3 })

	-- core: the machine that builds his squadrons
	local c = root:group("FortCore", v3(46, 28, -276))
	local heart = c:ball(v3(0, 0, 0), 10, { c = rgb(255, 150, 72), m = M.Neon }, { q = true, shadow = false, light = true, name = "Heart" });
	(c.parent :: Model).PrimaryPart = heart
	c:lamp(heart, 60, 3.4, rgb(255, 146, 64))
	c:cyl(v3(0, -28, 0), 13, 6, GUN, SOLID)
	c:cyl(v3(0, -22, 0), 9, 11, PLATE, SOLID)
	c:cyl(v3(0, 9.4, 0), 7, 5, GUN, SOLID)
	c:hoop(CFrame.Angles(rad(90), 0, 0), 11.4, 1.6, 14, L.brass, FINE)
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		c:bar(v3(math.cos(a) * 9, -12, math.sin(a) * 9), v3(math.cos(a) * 11, 1, math.sin(a) * 11), 1.8, 1.8, P.tin, FINE)
		c:bar(v3(math.cos(a) * 11, 0, math.sin(a) * 11), v3(math.cos(a) * 6, 11, math.sin(a) * 6), 1.8, 1.8, P.tin, FINE)
	end
	for _, s in { -1, 1 } do -- gears that turn nothing, funnels that ate a teddy
		for i = 0, 5 do
			c:box(
				v3(2.2, 13, 2),
				CFrame.new(s * 15, -14, 2) * CFrame.Angles(0, 0, rad(i * 30)),
				if s == 1 then P.mustard else P.coral,
				FINE
			)
		end
		c:rod(v3(s * 15, -14, 0.6), v3(s * 15, -14, 3.6), 5, if s == 1 then P.mustard else P.coral, FINE)
		c:rod(v3(s * 5, 13, 0), v3(s * 12, 20, 0), 1.6, L.copper, FINE)
		c:lathe(v3(s * 12, 18, 0), { { 2.4, 1.4 }, { 3.4, 1.4 }, { 4.6, 1.4 } }, L.copper, FINE)
	end
	for _, s in { -1, 1 } do
		c:egg(v3(2.8, 6, 2.8), CFrame.new(12 + s * 1.6, 23.6, 0) * CFrame.Angles(0, 0, rad(s * -14)), P.honey, FINE)
	end
	sign(c, v3(0, -18, 9.6), 15, 6, "WAR MACHINE", P.paper, Goods.BROWN, { font = STAMP, turn = 2 })
end

function Back.build(ward: Kit, store: Kit)
	hospital(ward)
	stock(store)
	fort(store)
end

return Back
