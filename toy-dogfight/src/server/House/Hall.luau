--!strict
-- Hallway: x -60..60, z -150..150. Front door north, staircase and landing south, runner down the middle.
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local M = Enum.Material
local Hall = {}

local function frontDoor(root: Kit)
	local k = root:group("DoorFrame")
	-- casing and fanlight
	for _, s in { -1, 1 } do
		k:span(s * 23, 0, -154, s * 28, 108, -148.4, L.white)
		k:span(s * 21.6, 0, -153, s * 23, 88, -149.6, L.white)
	end
	k:span(-28, 108, -154, 28, 113, -148.2, L.white)
	k:span(-29.4, 113, -154, 29.4, 114.4, -147, L.white)
	k:span(-23, 88, -154, 23, 91, -148.8, L.white, { q = true })
	k:span(-23, 91, -152.4, 23, 108, -152, L.glass, { q = true, name = "Glass" })
	for i = 1, 5 do
		local a = rad(i * 30)
		local dir = v3(math.cos(a) * 1.35, math.sin(a), 0)
		k:bar(v3(0, 91, -151.8), v3(0, 91, -151.8) + dir * 16.6, 0.8, 0.7, L.black, { shadow = false })
	end
	k:hoop(v3(0, 91, -151.8), 7, 0.8, 10, L.black, { shadow = false }, -90, 90)
	-- solid stop just behind the door, open or shut; the door itself never blocks, so animating it changes nothing
	k:span(
		-23,
		0,
		-154,
		23,
		88,
		-153,
		{ c = rgb(255, 255, 255), m = M.SmoothPlastic, t = 1 },
		{ q = true, shadow = false, name = "PorchStop" }
	)
	k:span(-23, 0, -154, 23, 0.8, -148.6, L.slate)

	-- the door itself: a model with its pivot on the hinge
	local d = root:group("FrontDoor", v3(-21.6, 0, -150))
	local red: Look = { c = rgb(158, 44, 40), m = M.Wood, r = 0.06 }
	d:span(0, 0.8, -1.4, 43.2, 88, 1.4, Kit.shade(red, 0.86), { name = "Slab" })
	local function panel(x0: number, x1: number, y0: number, y1: number)
		for _, z in { 1.4, -1.4 } do
			local s = math.sign(z)
			d:span(x0, y0, z, x1, y0 + 1.2, z + s * 0.8, red, { shadow = false })
			d:span(x0, y1 - 1.2, z, x1, y1, z + s * 0.8, red, { shadow = false })
			d:span(x0, y0, z, x0 + 1.2, y1, z + s * 0.8, red, { shadow = false })
			d:span(x1 - 1.2, y0, z, x1, y1, z + s * 0.8, red, { shadow = false })
			d:span(x0 + 2.6, y0 + 2.6, z, x1 - 2.6, y1 - 2.6, z + s * 0.6, red, { shadow = false })
		end
	end
	for _, x in { { 4, 20 }, { 23.2, 39.2 } } do
		panel(x[1], x[2], 6, 28)
		panel(x[1], x[2], 38, 64)
		panel(x[1], x[2], 69, 84)
	end
	d:span(13, 31.6, 1.4, 30, 35, 2, L.brass)
	d:span(14.4, 32.6, 2, 28.6, 34, 2.2, Kit.shade(L.brass, 0.6), { shadow = false })
	d:ball(v3(39.6, 44, 3.4), 1.7, L.brass)
	d:cyl(v3(39.6, 40, 1.5), 0.7, 1.4, L.brass)
	d:hoop(v3(21.6, 58, 2.4), 2.6, 0.8, 10, L.brass)
	d:ball(v3(21.6, 60.8, 2.2), 1.3, L.brass)
	for _, y in { 12, 44, 76 } do
		d:cyl(v3(0.2, y, 1.6), 0.7, 5, L.brass)
	end
	local model = d.parent :: Model
	model.PrimaryPart = d:box(v3(0.4, 0.4, 0.4), v3(0, 44, 0), { c = red.c, m = red.m, t = 1 }, { name = "Hinge", shadow = false })

	local mat = root:group("Doormat")
	mat:span(-20, 0.1, -146, 20, 1, -126, { c = rgb(150, 112, 66), m = M.Carpet })
	mat:span(-17.6, 1, -143.6, 17.6, 1.1, -128.4, { c = rgb(118, 84, 48), m = M.Carpet }, { shadow = false })
end

local function runner(root: Kit)
	local k = root:group("Runner")
	local z0, z1 = -120, 58
	k:span(-19, 0.1, z0, 19, 0.7, z1, L.burgundy, { shadow = false })
	for _, s in { -1, 1 } do
		k:span(s * 16.8, 0.7, z0 + 2, s * 15.4, 0.8, z1 - 2, L.wool, { shadow = false })
		k:span(s * 14.6, 0.7, z0 + 4, s * 12.6, 0.8, z1 - 4, L.navy, { shadow = false })
		k:span(s * 11.8, 0.7, z0 + 5, s * 11.2, 0.8, z1 - 5, L.mustard, { shadow = false })
		k:span(-19, 0.1, if s < 0 then z0 - 1.6 else z1, 19, 0.4, if s < 0 then z0 else z1 + 1.6, L.wool, { shadow = false })
	end
	for i = 0, 10 do
		local z = z0 + 13 + i * 15.2
		for j, d in { 9, 6.2, 3.2 } do
			k:box(
				v3(d, 0.1, d),
				CFrame.new(0, 0.68 + j * 0.1, z) * CFrame.Angles(0, math.pi / 4, 0),
				if j == 1 then L.navy elseif j == 2 then L.wool else L.burgundy,
				{ shadow = false }
			)
		end
		if i < 10 then
			for _, s in { -1, 1 } do
				k:box(v3(3, 0.1, 3), CFrame.new(s * 7, 0.72, z + 7.6) * CFrame.Angles(0, math.pi / 4, 0), L.mustard, { shadow = false })
			end
		end
	end
end

local function stairs(root: Kit)
	local k = root:group("Stairs")
	local oak = L.oakDark
	local white = L.white
	-- first flight, along the west wall: ten steps up to the landing
	local n, rise, run = 10, 5.4, 6
	for i = 0, n - 1 do
		local z = 62 + i * run
		local y = (i + 1) * rise
		k:span(-60, 0, z, -30, y - 0.9, z + run, white, { q = true })
		k:span(-60, y - 0.9, z - 0.8, -29, y, z + run, oak, { shadow = false })
		k:span(-54.6, y, z - 0.9, -35.4, y + 0.3, z + run, L.burgundy, { shadow = false })
		k:span(-54.6, y - rise, z - 0.3, -35.4, y, z - 0.05, L.burgundy, { shadow = false })
		k:rod(v3(-55.4, y - rise + 0.6, z - 0.7), v3(-34.6, y - rise + 0.6, z - 0.7), 0.3, L.brass)
		for b = 0, 1 do
			k:lathe(v3(-30.6, y, z + 1.5 + b * 3), { { 0.7, 2 }, { 0.42, 9 + b * 2.7 }, { 0.7, 2 } }, white, { shadow = false })
		end
	end
	-- landing
	k:span(-60, 50, 122, 60, 53, 150, white, { q = true })
	k:span(-60, 53, 121, 60, 54, 150, oak, { q = true })
	k:span(-30, 46.6, 121.4, 30, 53, 122.4, white)
	k:span(-30, 46, 121, 30, 46.8, 122.8, white, { shadow = false })
	k:span(-22, 54, 126, 22, 54.3, 146, L.burgundy, { shadow = false })
	k:span(-20, 54.3, 128, 20, 54.4, 144, L.wool, { shadow = false })
	k:span(-18, 54.4, 130, 18, 54.5, 142, L.burgundy, { shadow = false })
	-- second flight, back along the east wall and up through the ceiling
	for i = 0, 10 do
		local z = 122 - (i + 1) * 5.8
		local y = 54 + (i + 1) * 6
		if y < 119 then
			k:span(30, y - 8.6, z, 60, y - 0.9, z + 5.8, white, { q = true })
			k:span(29, y - 0.9, z, 60, y, z + 6.6, oak, { shadow = false })
			k:span(35.4, y, z, 54.6, y + 0.3, z + 6.7, L.burgundy, { shadow = false })
			k:span(35.4, y - 6, z + 6, 54.6, y, z + 6.2, L.burgundy, { shadow = false })
			if y + 16 < 119 then
				for b = 0, 1 do
					k:lathe(v3(30.6, y, z + 1.5 + b * 2.9), { { 0.7, 2 }, { 0.42, 11.6 - b * 2.8 }, { 0.7, 2 } }, white, { shadow = false })
				end
			end
		end
	end
	-- handrails and newel posts
	local function rail(a: Vector3, b: Vector3)
		k:bar(a, b, 2.4, 1.6, L.mahogany, { q = true })
		k:bar(a + v3(0, 0.9, 0), b + v3(0, 0.9, 0), 1.5, 0.5, L.mahogany)
	end
	rail(v3(-30.6, 18, 60), v3(-30.6, 72, 121))
	rail(v3(30.6, 72, 121), v3(30.6, 118, 76))
	rail(v3(-30, 71, 122.6), v3(30, 71, 122.6))
	for i = 0, 17 do
		k:lathe(v3(-28.4 + i * 3.34, 54, 122.6), { { 0.7, 2.4 }, { 0.42, 11.6 }, { 0.7, 2.4 } }, white, { q = i % 3 == 0, shadow = false })
	end
	for _, p in { v3(-30.6, 0, 58.6), v3(-30.6, 46, 122.4), v3(30.6, 46, 122.4) } do
		local h = if p.Y == 0 then 23 else 30
		k:span(p.X - 1.9, p.Y, p.Z - 1.9, p.X + 1.9, p.Y + h, p.Z + 1.9, L.mahogany, { q = true })
		k:span(p.X - 2.4, p.Y + h, p.Z - 2.4, p.X + 2.4, p.Y + h + 1, p.Z + 2.4, L.mahogany)
		k:ball(v3(p.X, p.Y + h + 3, p.Z), 2.3, L.mahogany)
	end
	-- cupboard under the stairs: panelled side with a little door. Local x runs back down the flight.
	local side = k:at(CFrame.fromMatrix(v3(-30, 0, 122), -Vector3.zAxis, Vector3.yAxis, Vector3.xAxis))
	for i = 0, 2 do
		local x0 = 3 + i * 14
		Props.panel(side, x0, x0 + 12.4, 6, 36 - i * 12.6, 0, white, 2)
	end
	Props.knob(side, 13.6, 20, 1.2)
	side:span(0, 0, 0, 60, 5, 0.8, white, { shadow = false })
	-- under the landing: suitcases and a ball
	local nook = root:group("UnderStairs")
	nook:box(v3(26, 15, 9), v3(-44, 7.5, 143), L.leather, { q = true })
	nook:box(v3(26.4, 1, 9.4), v3(-44, 12, 143), L.leatherDark)
	nook:box(v3(19, 10, 8), CFrame.new(-45, 20, 143) * CFrame.Angles(0, 0.08, 0), Kit.paint(L.leather, rgb(74, 98, 92)), { q = true })
	for _, x in { -52, -37 } do
		nook:box(v3(1.6, 15.2, 9.5), v3(x, 7.5, 143), L.oakDark)
		nook:box(v3(2.2, 1.4, 1), v3(x, 12, 138.2), L.brass)
	end
	nook:rod(v3(-47, 26.4, 143), v3(-42, 26.4, 143), 0.6, L.leatherDark)
	nook:ball(v3(50, 6, 142), 6, L.red, { q = true })
	nook:hoop(CFrame.new(50, 6, 142) * CFrame.Angles(0, 0.5, 0.4), 5.8, 1, 18, L.white)
end

local function coats(root: Kit)
	local k = root:group("CoatRack", Kit.wallFrame(v3(-60, 0, 0), Vector3.xAxis)) -- local x = -z
	k:span(86, 74, 0, 144, 76, 14, L.oak, { q = true })
	k:span(85, 76, 0, 145, 77, 0.8, L.oak)
	for _, x in { 90, 115, 140 } do
		k:bar(v3(x, 74, 11), v3(x, 66, 1.4), 1.4, 1.4, L.oakDark)
	end
	k:span(86, 62, 0, 144, 67, 1.4, L.oak)
	local looks: { Look } = {
		{ c = rgb(188, 58, 46), m = M.Fabric },
		{ c = rgb(58, 84, 72), m = M.Fabric },
		{ c = rgb(212, 168, 78), m = M.Fabric },
		{ c = rgb(70, 78, 104), m = M.Fabric },
	}
	for i, x in { 93, 107, 123, 137 } do
		k:rod(v3(x, 64.4, 1.4), v3(x, 65.4, 6), 0.6, L.brass)
		k:ball(v3(x, 65.6, 6.2), 1, L.brass)
		local c = k:group("Coat", v3(x, 0, 6))
		local look = looks[i]
		local len = if i % 2 == 0 then 40 else 33
		local bottom = 62 - len
		c:egg(v3(13, 9, 7.4), v3(0, 58.6, 0), look)
		c:box(v3(11, len - 6, 5), v3(0, 58 - len / 2, 0), look, { q = true })
		c:egg(v3(13.6, len * 0.86, 7.4), v3(0, bottom + len * 0.43, 0), look)
		c:rod(v3(0, bottom + 1, 3.4), v3(0, 58, 3.2), 0.4, Kit.shade(look, 0.7))
		for _, s in { -1, 1 } do
			c:rod(v3(s * 5.6, 58, 0), v3(s * 7.4, 58 - len * 0.62, 1.2), 2.2, look)
			c:ball(v3(s * 5.6, 58, 0), 2.3, look)
			c:cyl(v3(s * 7.4, 57 - len * 0.62, 1.2), 2.4, 2.2, Kit.shade(look, 0.75))
			c:box(v3(4, 4.6, 0.6), CFrame.new(s * 3.4, bottom + len * 0.36, 3.7) * CFrame.Angles(0, 0, -s * 0.12), Kit.shade(look, 0.82))
			c:box(v3(2.6, 7.4, 0.8), CFrame.new(s * 2.2, 58, 3.4) * CFrame.Angles(0.1, 0, s * 0.45), Kit.shade(look, 0.86))
		end
		for b = 0, 3 do
			c:ball(v3(1.4, 53 - b * len * 0.17, 3.7), 0.6, if i % 2 == 0 then L.brass else L.oakDark)
		end
	end
	for i = 0, 5 do -- scarf
		k:box(v3(3.4, 5.2, 1), v3(115, 60 - i * 5, 5 + (i % 2) * 0.1), if i % 2 == 0 then L.mustard else L.linen)
	end
	local straw: Look = { c = rgb(220, 188, 126), m = M.Fabric }
	k:cyl(v3(97, 76, 7), 6.4, 0.7, straw)
	k:egg(v3(8, 8, 8), v3(97, 77.6, 7), straw)
	k:cyl(v3(97, 77, 7), 4.1, 1.3, L.red)
	k:cyl(v3(110, 76, 7), 4.4, 0.6, L.black)
	k:cyl(v3(110, 76.6, 7), 2.9, 4.4, L.black)
	-- boot bench
	k:span(88, 15, 1, 142, 17, 14, L.oak, { q = true })
	for _, x in { 89, 115, 139 } do
		k:span(x, 0, 2, x + 2, 15, 13, L.oak, { q = true })
	end
	for i, x in { 95, 101, 107.6, 122, 128 } do
		local boot = if i <= 2 then L.green elseif i == 3 then L.yellow else L.red
		local g = k:group("Boot", CFrame.new(x, 0.2, 6) * CFrame.Angles(0, rad(i * 5 - 14), 0))
		g:cyl(v3(0, 1, -1.4), 2.1, 9, boot)
		g:egg(v3(4, 3.8, 8.4), v3(0, 1.9, 1.4), boot)
		g:cyl(v3(0, 9.6, -1.4), 2.3, 0.9, Kit.shade(boot, 0.7))
		g:span(-2, 0, -3.6, 2, 0.6, 5, Kit.shade(boot, 0.5))
	end
	-- umbrella stand by the door
	local u = root:group("Umbrellas", v3(-49, 0, -142))
	u:lathe(Vector3.zero, { { 4.6, 1 }, { 5, 14 }, { 5.6, 1.4 } }, Kit.paint(L.china, rgb(78, 112, 150)), { q = true })
	for i, c in { L.red, L.navy, L.mustard } do
		local a = i * 2.1
		local foot, tip = v3(math.cos(a) * 1.4, 2, math.sin(a) * 1.4), v3(math.cos(a) * 4.4, 33, math.sin(a) * 4.4)
		u:rod(foot, tip, 0.5, L.oakDark)
		u:rod(foot:Lerp(tip, 0.1), foot:Lerp(tip, 0.72), 1.7, c)
		u:hoop(CFrame.new(tip + v3(1.8, 0, 0)), 1.8, 0.9, 6, L.oak, nil, -90, 90)
	end
end

local function grandfatherClock(root: Kit)
	local k = root:group("GrandfatherClock", Kit.wallFrame(v3(60, 0, 0), -Vector3.xAxis)) -- local x = z
	local w = L.mahogany
	local c = -133
	k:span(c - 11, 0, 0, c + 11, 4, 17, w, { q = true })
	k:span(c - 10, 4, 0, c + 10, 21, 16, w, { q = true })
	Props.panel(k, c - 8.6, c + 8.6, 5.4, 19.6, 16, w, 2)
	k:span(c - 11, 21, 0, c + 11, 22.6, 17, w)
	k:span(c - 7.2, 22.6, 0, c + 7.2, 56, 4, L.walnut, { q = true })
	for _, s in { -1, 1 } do
		k:span(c + s * 7.4, 22.6, 0, c + s * 5.2, 56, 13, w, { q = true })
	end
	k:span(c - 5.2, 22.6, 12, c + 5.2, 25, 13, w)
	k:span(c - 5.2, 53, 12, c + 5.2, 56, 13, w)
	k:span(c - 5.2, 25, 12.3, c + 5.2, 53, 12.6, L.glass, { q = true, name = "Glass" })
	local p = k:group("Pendulum", v3(c, 54, 8)) -- pivot at the top of the rod; swings in its own XY plane
	p:rod(Vector3.zero, v3(0, -21, 0), 0.3, L.brass)
	p:rod(v3(0, -22.6, -0.6), v3(0, -22.6, 0.6), 2.9, L.brass);
	(p.parent :: Model).PrimaryPart = p:box(
		v3(0.3, 0.3, 0.3),
		Vector3.zero,
		{ c = L.brass.c, m = M.SmoothPlastic, t = 1 },
		{ name = "Pivot", shadow = false }
	)
	for _, s in { -1, 1 } do
		k:cyl(v3(c + s * 3, 40 + s * 4, 5.4), 0.95, 7, L.brass)
		k:rod(v3(c + s * 3, 47 + s * 4, 5.4), v3(c + s * 3, 56, 5.4), 0.14, L.brass)
	end
	k:span(c - 11, 56, 0, c + 11, 57.6, 17, w)
	k:span(c - 9.6, 57.6, 0, c + 9.6, 75, 15.6, w, { q = true })
	for _, s in { -1, 1 } do
		k:lathe(v3(c + s * 9.2, 57.6, 16), { { 1, 1.4 }, { 0.7, 14 }, { 1, 1.6 } }, L.brass)
	end
	k:rod(v3(c, 66.6, 15.6), v3(c, 66.6, 16.2), 8, L.brass)
	Props.clock(k:at(CFrame.new(0, 0, 15.6)), c, 66.6, 7.6, L.brass)
	k:span(c - 11.4, 75, 0, c + 11.4, 76.6, 18, w, { q = true })
	k:span(c - 10, 76.6, 0, c + 10, 78, 16, w, { q = true })
	for _, s in { -1, 0, 1 } do
		k:ball(v3(c + s * 9, if s == 0 then 79.4 else 79, 13), if s == 0 then 1.4 else 1.2, L.brass)
	end
end

local function sconce(k: Kit, x: number, y: number)
	k:rod(v3(x, y, 0), v3(x, y, 0.9), 2.4, L.brass)
	k:rod(v3(x, y, 0.9), v3(x, y + 1, 5), 0.5, L.brass)
	k:cyl(v3(x, y + 1, 5), 1.6, 0.6, L.brass)
	for i = 0, 2 do
		k:cyl(v3(x, y + 1.6 + i * 1.7, 5), 2 + i * 0.6, 1.72, L.shade, { light = true })
	end
	local b = k:ball(v3(x, y + 4.4, 5), 0.7, L.bulb, { light = true })
	k:lamp(b, 52, 0.85)
end

local function furniture(root: Kit)
	-- telephone table under the gallery opening
	local t = root:group("TelephoneTable", Kit.wallFrame(v3(60, 0, 0), -Vector3.xAxis))
	t:span(-112, 30.6, 1, -76, 32.6, 17, L.mahogany, { q = true })
	t:span(-110, 25, 2, -78, 30.6, 15.6, L.mahogany, { q = true })
	Props.panel(t, -109, -94.4, 25.6, 30.2, 15.6, L.mahogany, 1)
	Props.panel(t, -93.6, -79, 25.6, 30.2, 15.6, L.mahogany, 1)
	Props.knob(t, -101.7, 27.9, 16.4)
	Props.knob(t, -86.3, 27.9, 16.4)
	for _, x in { -109, -79 } do
		for _, z in { 3, 14.6 } do
			t:lathe(v3(x, 0, z), { { 0.9, 6 }, { 1.2, 1 }, { 1, 11 }, { 1.5, 1.4 }, { 1.3, 5.6 } }, L.mahogany, { q = true })
		end
	end
	t:span(-110, 6, 2, -78, 7.2, 15.4, L.mahogany)
	Props.bookStack(t, v3(-102, 7.2, 9), 4, 13, 9)
	Props.tableLamp(t, v3(-106.5, 32.6, 8), 0.78, L.china, 0.7)
	local p = t:group("Telephone", v3(-89, 32.6, 9))
	local black = Kit.paint(L.enamel, rgb(34, 60, 54))
	p:span(-4.6, 0, -3.6, 4.6, 1.4, 4, black)
	p:wedge(v3(8.6, 4, 7), CFrame.new(0, 3.4, 0.2) * CFrame.Angles(0, math.pi, 0), black)
	p:rod(v3(0, 3.4, 0.8), v3(0, 4.6, 2.4), 2.6, L.brass)
	p:rod(v3(0, 3.7, 1.2), v3(0, 5, 2.9), 1.3, black)
	p:rod(v3(-4.4, 7.4, -2), v3(4.4, 7.4, -2), 0.8, black)
	for _, s in { -1, 1 } do
		p:cyl(v3(s * 4.8, 5.2, -2), 1.5, 2.2, black)
		p:span(s * 2.2 - 0.4, 5, -2.6, s * 2.2 + 0.4, 7, -1.4, L.brass)
	end
	t:lathe(v3(-80.4, 32.6, 9), { { 1.6, 0.5 }, { 2.8, 1 }, { 3.2, 0.8 } }, L.brass)

	-- radiator under the hatch
	local r = root:group("Radiator", Kit.wallFrame(v3(-60, 0, 0), Vector3.xAxis))
	for i = 0, 9 do
		local x = 35 + i * 3.4
		r:span(x - 1.3, 6, 2.4, x + 1.3, 27, 6.4, L.cream, { q = i % 3 == 0 })
		r:rod(v3(x, 6.2, 2.4), v3(x, 6.2, 6.4), 1.3, L.cream)
		r:rod(v3(x, 27, 2.4), v3(x, 27, 6.4), 1.3, L.cream)
	end
	r:rod(v3(33, 8, 4.4), v3(68, 8, 4.4), 0.8, L.brass)
	r:rod(v3(68, 0, 4.4), v3(68, 8, 4.4), 0.7, L.brass)
	r:span(32, 30, 0, 68.6, 31.6, 9, L.white, { q = true })
	Props.plant(r, v3(40, 31.6, 4.6), 0.55, "herb")
	r:lathe(v3(60, 31.6, 4.6), { { 1.4, 0.6 }, { 2.4, 2.4 }, { 1, 2 }, { 1.5, 0.5 } }, L.chinaBlue)

	-- pictures up the stairs and along the walls
	local west = root:group("PicturesWest", Kit.wallFrame(v3(-60, 0, 0), Vector3.xAxis))
	Props.picture(west, -72, 46, 14, 18, "flower")
	Props.picture(west, -92, 64, 18, 14, "hills")
	Props.picture(west, -114, 84, 14, 18, "flower", L.oakDark)
	Props.picture(west, -72, 74, 12, 12, "sea", L.oakDark)
	Props.picture(west, -93, 90, 13, 13, "hills", L.oakDark)
	Props.picture(west, -136, 88, 20, 16, "sea")
	Props.picture(west, -4, 66, 16, 22, "sea")
	Props.picture(west, 2, 98, 28, 16, "hills")
	local east = root:group("PicturesEast", Kit.wallFrame(v3(60, 0, 0), -Vector3.xAxis))
	Props.picture(east, 54, 54, 18, 22, "hills")
	Props.picture(east, 54, 82, 18, 14, "flower", L.oakDark)
	Props.picture(east, 82, 46, 22, 14, "sea")
	Props.picture(east, -55, 70, 14, 18, "flower")
	east:rod(v3(-55, 48, 0), v3(-55, 48, 1.4), 7, L.brass)
	east:rod(v3(-55, 48, 1.4), v3(-55, 48, 1.6), 6, { c = rgb(196, 208, 212), m = M.Glass, r = 0.55 })
	sconce(west, 14, 58)
	sconce(west, 78, 84)
	sconce(east, 48, 100)
	sconce(east, -122, 88)
	-- lantern in front of the door
	local g = root:group("Lantern", v3(0, 92, -106))
	g:rod(v3(0, 18, 0), v3(0, 28, 0), 0.45, L.brass)
	g:cyl(v3(0, 26.6, 0), 3, 1.4, L.brass)
	g:lathe(v3(0, 13.4, 0), { { 7, 1 }, { 5, 1.6 }, { 2.4, 2 } }, L.brass)
	g:cyl(Vector3.zero, 6.4, 1, L.brass)
	for i = 0, 5 do
		local a = i * math.pi / 3
		g:rod(v3(math.cos(a) * 6, 0.6, math.sin(a) * 6), v3(math.cos(a) * 6.6, 13.6, math.sin(a) * 6.6), 0.45, L.brass)
	end
	g:cyl(v3(0, 1, 0), 5.8, 12.4, { c = rgb(255, 240, 210), m = M.Glass, t = 0.72 }, { q = true, shadow = false })
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		g:cyl(v3(math.cos(a) * 2, 1, math.sin(a) * 2), 0.7, 5, L.cream)
		g:egg(v3(1.2, 2.8, 1.2), v3(math.cos(a) * 2, 7.4, math.sin(a) * 2), L.bulb, { light = true })
	end
	local glow = g:ball(v3(0, 5, 0), 0.4, L.bulb, { light = true })
	g:lamp(glow, 60, 1.3, rgb(255, 216, 156), true)
	Props.plant(root, v3(-48, 54, 142), 1.05, "bush", Kit.paint(L.china, rgb(78, 112, 150)))
end

function Hall.build(root: Kit)
	frontDoor(root)
	runner(root)
	stairs(root)
	coats(root)
	grandfatherClock(root)
	furniture(root)
end

return Hall
