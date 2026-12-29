--!strict
-- What the night shift left lying about: small scenes on the floor of every aisle, all lower than the flight lines, none solid.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Goods = require(script.Parent.Goods)
type Kit = Kit.Kit

local v3 = Vector3.new
local rad = math.rad
local L = Kit.L
local P = Goods.P
local sign = Goods.sign
local FINE: Kit.Opts = { shadow = false }

local Floor = {}

local function chalk(k: Kit, x0: number, z0: number, x1: number, z1: number)
	k:bar(v3(x0, 0.08, z0), v3(x1, 0.08, z1), 0.7, 0.12, P.paper, FINE)
end

function Floor.build(root: Kit)
	-- canyon 1: five mice and one very large carrot
	local a = root:group("CarrotHeist", CFrame.new(-198, 0, -8) * CFrame.Angles(0, rad(8), 0))
	a:rod(v3(0, 5.4, -9), v3(0, 5.4, 4), 2.6, P.mustard)
	a:rod(v3(0, 5.4, 4), v3(0, 5.2, 11), 1.7, P.mustard, FINE)
	a:rod(v3(0, 5.2, 11), v3(0, 5, 15), 0.8, P.mustard, FINE)
	for i = -1, 1 do
		a:egg(v3(1.6, 1.6, 8), CFrame.new(i * 1.4, 6, -12.6) * CFrame.Angles(0, rad(i * 16), 0), P.moss, FINE)
	end
	for i, z in { -8, -3, 2, 8 } do
		Goods.mouse(a, CFrame.new(if i % 2 == 0 then 1.2 else -1.2, 0, z), 0.62, if i == 3 then P.cream else P.grey)
	end
	Goods.mouse(a, CFrame.new(5, 0, 18) * CFrame.Angles(0, rad(150), 0), 0.8, P.choc) -- in charge, carries nothing
	-- a ladder on wheels, last used by somebody with short arms
	local l = root:group("Ladder", v3(-177, 0, -34))
	for _, z in { -5, 5 } do
		l:bar(v3(-6, 0, z), v3(3, 68, z * 0.8), 1.4, 1.4, L.oak)
		l:rod(v3(-6.4, 1.4, z - 0.6), v3(-6.4, 1.4, z + 0.6), 1.5, P.ink, FINE)
	end
	for i = 1, 8 do
		local t = i / 9
		l:rod(v3(-6 + 9 * t, 68 * t, -5 + t), v3(-6 + 9 * t, 68 * t, 5 - t), 0.6, L.oakLight, FINE)
	end
	Goods.duck(l, CFrame.new(0.6, 45.6, 0) * CFrame.Angles(0, rad(-60), 0), 0.5)

	-- canyon 2: noughts against a hoover, which also wanted to be noughts
	local b = root:group("ChalkGame", v3(-127, 0, 6))
	for _, s in { -1, 1 } do
		chalk(b, s * 4, -12, s * 4, 12)
		chalk(b, -12, s * 4, 12, s * 4)
	end
	for i, q in { { -8, -8 }, { 0, 0 }, { 8, 8 }, { 8, -8 }, { -8, 0 } } do
		b:hoop(CFrame.new(q[1], 0.1, q[2]) * CFrame.Angles(rad(90), 0, 0), 2.4, 0.5, 8, if i < 4 then P.mustard else P.mint, FINE)
	end
	b:cyl(v3(4, 0.6, 22), 7, 4, P.teal)
	b:cyl(v3(4, 4.6, 22), 5, 0.8, P.cream, FINE)
	b:rod(v3(4, 3, 28.6), v3(4, 3, 29.4), 1.4, P.glow, FINE)
	b:rod(v3(8.4, 2, 27), v3(9.8, 0.6, 30), 0.4, P.paper, FINE) -- holds its own chalk
	-- marbles on the run
	local m = root:group("Marbles", v3(-126, 0, -44)):fine()
	for i = 0, 11 do
		m:ball(v3(math.sin(i * 1.9) * 13, 1.3, i * 5 - 26), 1.3 + i % 3 * 0.3, P[Goods.RINGS[i % 6 + 1]], FINE)
	end

	-- canyon 3: a ball of wool, a knitted road, the needles still in it
	local w = root:group("WoolRoad", v3(132, 0, -20))
	w:ball(v3(6, 6, 38), 6, P.coral)
	for i = 0, 2 do
		w:hoop(CFrame.new(6, 6, 38) * CFrame.Angles(i * 1.1, i * 0.8, 0), 5.7, 0.7, 12, Kit.shade(P.coral, 0.85), FINE)
	end
	for i = 0, 9 do
		w:box(
			v3(11, 0.3, 5.8),
			CFrame.new(math.sin(i * 0.5) * 4, 0.16, 26 - i * 6) * CFrame.Angles(0, math.cos(i * 0.5) * 0.3, 0),
			if i % 2 == 0 then P.coral else P.cream,
			FINE
		)
	end
	w:rod(v3(-7, 1, -32), v3(9, 2.4, -36), 0.5, P.tin, FINE)
	w:rod(v3(-6, 2.4, -36), v3(9, 1, -30), 0.5, P.tin, FINE)
	Goods.car(w, CFrame.new(1, 0.4, -6) * CFrame.Angles(0, rad(170), 0), 0.62, P.lilac, "car")
	Goods.car(w, CFrame.new(3, 0.4, 14) * CFrame.Angles(0, rad(-12), 0), 0.62, P.mint, "truck")

	-- the wide lane: a car park for a shop that sells cars
	local c = root:group("ChalkCarPark", v3(66, 0, -84))
	for i = 0, 4 do
		chalk(c, -10 + i * 7, -8, -10 + i * 7, 8)
	end
	Goods.car(c, CFrame.new(-6.4, 0, 0), 0.76, P.mustard, "car")
	Goods.car(c, CFrame.new(7.6, 0, 1) * CFrame.Angles(0, 0.5, 0), 0.76, P.teal, "racer") -- over the line
	Goods.snail(c, CFrame.new(14, 0, 0) * CFrame.Angles(0, rad(90), 0), 0.5, P.peach, P.lilac)
	sign(c, CFrame.new(-14, 5, 6) * CFrame.Angles(0, 0.3, 0), 8, 5, "PAY AND DISPLAY YOUR TOES", P.paper, P.ink.c, { turn = 3 })
	c:rod(v3(-14, 0, 5.8), v3(-14, 3, 5.8), 0.3, L.oak, FINE)
	-- picnic at the foot of the robot
	local p = root:group("Picnic", CFrame.new(64, 0, 78) * CFrame.Angles(0, 0.4, 0))
	for x = 0, 3 do
		for z = 0, 2 do
			p:box(v3(5, 0.2, 5), v3(x * 5 - 7.5, 0.1, z * 5 - 5), if (x + z) % 2 == 0 then P.paper else P.mint, FINE)
		end
	end
	Goods.plush(p, CFrame.new(-7, 0.2, -4) * CFrame.Angles(0, 0.6, 0), 0.7, P.fur, { scarf = P.mustard })
	Goods.penguin(p, CFrame.new(7, 0.2, -3) * CFrame.Angles(0, -0.7, 0), 0.8, P.night, P.coral)
	p:cyl(v3(0, 0.2, 1), 3, 0.5, P.paper, FINE)
	p:cyl(v3(0, 0.7, 1), 2.4, 1.8, P.pink, FINE)
	p:ball(v3(0, 3, 1), 0.7, P.coral, FINE)

	-- the back lane: somebody was going to mop
	local o = root:group("MopBucket", v3(88, 0, -118))
	o:lathe(Vector3.zero, { { 4.4, 3 }, { 5, 3 }, { 5.6, 2.4 } }, P.tin)
	o:cyl(v3(0, 7.6, 0), 5, 0.4, P.sky, FINE)
	o:rod(v3(2, 6, 0), v3(-7, 32, -5), 0.7, L.oakLight, FINE)
	o:box(v3(8, 11, 0.8), CFrame.new(12, 5.4, 5) * CFrame.Angles(rad(-14), 0.4, 0), P.mustard)
	sign(o, CFrame.new(12, 6, 5.6) * CFrame.Angles(rad(-14), 0.4, 0), 7, 7, "WET? MAYBE.", P.mustard, P.ink.c, { turn = 2 })
	-- a trolley of returns, nobody's favourites
	local t = root:group("ReturnsTrolley", CFrame.new(-222, 0, 62) * CFrame.Angles(0, rad(70), 0))
	t:span(-14, 5, -8, 14, 7, 8, P.tin)
	for _, x in { -12, 12 } do
		for _, z in { -6, 6 } do
			t:ball(v3(x, 2.4, z), 2.4, P.ink, FINE)
		end
	end
	for _, z in { -8, 8 } do
		t:rod(v3(-14, 6, z), v3(-17, 28, z), 0.7, P.tin, FINE)
	end
	t:rod(v3(-17, 28, -8), v3(-17, 28, 8), 1, P.coral, FINE)
	Goods.pack(t, v3(-5, 7, 0), 13, 15, 9, P.lilac, P.paper, "ANT FARM (EMPTY)", 2)
	Goods.pack(t, v3(7.4, 7, 1), 9, 10, 8, P.moss, P.paper, "LOUD EGG", -4)
	Goods.jack(t, CFrame.new(7, 17, 1), 0.6, P.plum, 5)
	-- paper planes that did not make it
	for i, q in { { 26, 104 }, { -90, 132 }, { 118, 82 }, { -40, 60 }, { 30, -40 }, { 200, 70 } } do
		local g = root:at(CFrame.new(q[1], 1.2, q[2]) * CFrame.Angles(0, i * 1.7, rad(i * 14 - 40)))
		for _, s in { -1, 1 } do
			g:wedge(
				v3(0.2, 3.4, 9),
				CFrame.new(s * 1.7, 0, 0) * CFrame.Angles(0, math.pi, rad(s * 84)),
				if i % 3 == 0 then P.mustard else P.paper,
				FINE
			)
		end
	end
end

-- Bare wall is a missed joke
function Floor.walls(root: Kit)
	local w = root:at(CFrame.new(-239.6, 0, 104) * CFrame.Angles(0, rad(90), 0)) -- west wall by the till; +X runs to the back
	local g = w:group("ShopRules", CFrame.new(-6, 78, 0) * CFrame.Angles(0, 0, rad(-1.5)))
	g:box(v3(46, 50, 1.4), Vector3.zero, L.oak)
	sign(
		g,
		v3(0, 0, 0.6),
		36,
		36,
		"SHOP RULES\n1 PRESS IT\n2 SHAKE IT\n3 WIND IT UP\n4 PUT IT BACK\nSOMEWHERE ELSE",
		P.night,
		P.cream.c,
		{ thick = 0.8 }
	)
	local month = w:group("StaffOfTheMonth", v3(34, 74, 0))
	sign(month, v3(0, 25, 0.6), 24, 4, "STAFF OF THE MONTH", P.mustard, P.ink.c, { thick = 0.8 })
	for i = 0, 3 do -- the duck again; except in March, when nobody was good
		local f = month:at(CFrame.new((i % 2 - 0.5) * 17, 11 - math.floor(i / 2) * 18, 0) * CFrame.Angles(0, 0, rad(i * 5 - 7)))
		f:box(v3(14, 15, 1), v3(0, 0, 0.5), if i % 3 == 0 then L.brass else L.oakDark)
		f:box(v3(11.6, 12.6, 0.4), v3(0, 0, 1), if i == 2 then P.grey else P.sky, FINE)
		if i ~= 2 then
			f:egg(v3(8, 5.4, 0.6), v3(0, -3, 1.4), P.mustard, FINE)
			f:ball(v3(0.6, 1.6, 0.4), 2.7, P.mustard, FINE)
			f:egg(v3(3.4, 1.2, 0.8), v3(3.2, 1.2, 2.4), P.coral, FINE)
		else
			sign(f, v3(0, 0, 1.4), 10, 4, "NOBODY", P.grey, P.ink.c, { thick = 0.2 })
		end
	end
	-- a shelf of soap-bubble bottles; one of them is at work
	local b = w:group("BubbleShelf", v3(-6, 112, 0))
	b:box(v3(52, 1.4, 9), v3(0, 0, 4.5), L.oak)
	for i, look in { P.pink, P.mint, P.lilac, P.sky, P.peach } do
		local x = -24 + i * 8 + i * i % 3
		b:cyl(v3(x, 0.7, 4.6), 2.4, 7, look, FINE)
		b:cyl(v3(x, 7.7, 4.6), 1.5, 2.4, if i == 3 then L.brass else P.ink, FINE)
	end
	for i = 0, 5 do
		b:ball(
			v3(4 + i * 4.6, 12 + math.sin(i * 1.7) * 4, 9 + i * 2),
			1 + i % 3 * 0.7,
			{ c = P.sky.c, m = Enum.Material.SmoothPlastic, t = 0.6, r = 0.3 },
			FINE
		)
	end

	-- back wall: posters between hospital and shutter, fire buckets to the right of it
	local n = root:at(v3(-52, 0, -139.6))
	local dragon = n:group("Missing", CFrame.new(-4, 58, 0) * CFrame.Angles(0, 0, rad(2)))
	dragon:box(v3(30, 38, 0.4), Vector3.zero, P.paper, FINE)
	sign(dragon, v3(0, 14, 0.4), 26, 7, "MISSING", P.paper, Color3.fromRGB(150, 44, 40), { thick = 0.3 })
	sign(dragon, v3(0, -13, 0.4), 27, 9, "ONE PAPER DRAGON. LAST SEEN: UP.", P.paper, P.ink.c, { thick = 0.3 })
	for i = 0, 5 do
		dragon:box(
			v3(5.4, 4 - i * 0.4, 0.5),
			CFrame.new(-9 + i * 3.8, 1 + math.sin(i * 1.3) * 3, 0.5) * CFrame.Angles(0, 0, math.cos(i * 1.3) * 0.6),
			if i % 2 == 0 then P.mint else P.mustard,
			FINE
		)
	end
	sign(n, CFrame.new(26, 84, 0.4) * CFrame.Angles(0, 0, rad(-4)), 15, 9, "HAVE YOU TRIED A YO-YO?", P.lilac, P.ink.c, { thick = 0.4 })
	local f = root:group("FireBuckets", v3(170, 0, -139))
	sign(
		f,
		v3(0, 62, 0.4),
		36,
		5.4,
		"IN CASE OF FUN, POUR HERE",
		P.cream,
		Color3.fromRGB(150, 44, 40),
		{ thick = 0.6, turn = 1, font = Enum.Font.SpecialElite }
	)
	for i, look in { P.coral, P.coral, P.mint } do
		local x = -40 + i * 18
		f:rod(v3(x, 54, 0), v3(x, 52, 3), 0.5, L.brass, FINE)
		f:lathe(v3(x, 36, 5), { { 3.6, 4 }, { 4.4, 4 }, { 5, 3 } }, look, FINE)
		f:hoop(CFrame.new(x, 46, 5), 5, 0.4, 8, P.tin, FINE, -90, 90)
		if i == 3 then
			Goods.duck(f, CFrame.new(x, 46, 5) * CFrame.Angles(0, 0.6, 0), 0.6)
		end
	end
	sign(f, CFrame.new(26, 98, 0.4) * CFrame.Angles(0, 0, rad(3)), 19, 12, "QUIET HOUR\n3:00 TO 3:01", P.teal, P.paper.c, { thick = 0.5 })
end

-- The hospital is a working ward: things to dry, things to pass the time
function Floor.ward(root: Kit)
	local k = root:group("WashingLine")
	local a, z = v3(-238, 104, -226), v3(-66, 104, -206)
	local last = a
	for i = 1, 6 do
		local t = i / 6
		local p = a:Lerp(z, t) - v3(0, math.sin(t * math.pi) * 8, 0)
		k:rod(last, p, 0.25, P.cream, FINE)
		if i < 6 then -- washed, pegged by the ears
			local look = ({ P.honey, P.pink, P.mint, P.lilac, P.fur })[i]
			local g = k:at(CFrame.new(p) * CFrame.Angles(0, rad(20 + i * 9), 0))
			if i == 3 then
				g:box(v3(16, 13, 0.5), v3(0, -7, 0), P.mint, FINE) -- a striped blanket, patched
				for j = 0, 3 do
					g:box(v3(1.4, 13.1, 0.6), v3(-6 + j * 4, -7, 0), P.cream, FINE)
				end
				g:box(v3(4, 3.4, 0.8), CFrame.new(3, -9, 0) * CFrame.Angles(0, 0, 0.2), P.lilac, FINE)
			else
				Goods.plush(g, v3(0, -14.4, 0), 1.02, look, { ears = "long" })
			end
			for _, s in { -1, 1 } do
				g:box(v3(0.8, 2.4, 0.8), v3(s * 2.2, 0, 0), L.oakLight, FINE)
			end
		end
		last = p
	end
	-- the queue number
	sign(
		root,
		CFrame.new(-239.4, 66, -232) * CFrame.Angles(0, rad(90), 0),
		20,
		10,
		"NOW SERVING\nNUMBER 4,012",
		P.ink,
		Color3.fromRGB(255, 180, 90),
		{ light = 0.2, thick = 0.8 }
	)
	-- anatomy of a bear
	local b = root:group("BearChart", v3(-122, 0, -299.4))
	b:box(v3(30, 34, 0.5), v3(0, 96, 0), P.paper, FINE)
	b:egg(v3(14, 13, 0.6), v3(0, 88, 0.4), P.honey, FINE)
	b:egg(v3(12, 10, 0.6), v3(0, 99, 0.5), P.honey, FINE)
	for _, s in { -1, 1 } do
		b:egg(v3(4, 4, 0.6), v3(s * 4.6, 104, 0.4), P.honey, FINE)
		b:ball(v3(s * 2, 100, 0.6), 0.6, P.ink, FINE)
	end
	b:egg(v3(5, 5, 0.6), v3(0, 88, 0.8), P.coral, FINE)
	for i, q in { { "FLUFF", 82 }, { "MORE FLUFF", 91 }, { "THOUGHTS", 100 } } :: { { any } } do
		sign(b, v3(if i == 2 then -9.6 else 9.6, q[2], 1), 9, 2.8, q[1], P.mint, P.ink.c, { thick = 0.2 })
	end
	sign(b, v3(0, 110, 0.6), 27, 4, "INSIDE A BEAR", P.paper, P.ink.c, { thick = 0.2 })
	-- crutches, a wheel, a queue of three on the floor
	local q = root:group("Queue", v3(-196, 0, -170))
	Goods.robot(q, CFrame.new(0, 0, -34) * CFrame.Angles(0, rad(-30), 0), 1, P.teal, P.coral, 2)
	Goods.duck(q, CFrame.new(-2, 0, -48) * CFrame.Angles(0, rad(10), 0), 1.1)
	Goods.rings(q, CFrame.new(-1, 0, -60), 0.8, true)
	Goods.wagon(q, CFrame.new(46, 0, -28) * CFrame.Angles(0, rad(70), 0), 1.5, P.coral, "engine") -- wheels off
	q:rod(v3(36, 1.2, -20), v3(36, 1.2, -18.6), 2, L.brass, FINE)
	q:rod(v3(40, 0.2, -14), v3(40, 1.4, -14), 2, L.brass, FINE)
end

return Floor
