--!strict
-- Hallway: x -60..60, z -150..150. Front door north, staircase and landing south, runner down the middle.
local Art = require(script.Parent.Art)
local Kit = require(script.Parent.Kit)
local Mess = require(script.Parent.Mess)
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
	-- nothing leaves the house, even while the door swings open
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
	local green: Look = { c = rgb(62, 108, 92), m = M.Wood, r = 0.06 } -- a red one swallowed the red planes
	d:span(0, 0.8, -1.4, 43.2, 88, 1.4, Kit.shade(green, 0.86), { q = true, name = "Slab" })
	local function panel(x0: number, x1: number, y0: number, y1: number)
		for _, z in { 1.4, -1.4 } do
			local s = math.sign(z)
			d:span(x0, y0, z, x1, y0 + 1.2, z + s * 0.8, green, { shadow = false })
			d:span(x0, y1 - 1.2, z, x1, y1, z + s * 0.8, green, { shadow = false })
			d:span(x0, y0, z, x0 + 1.2, y1, z + s * 0.8, green, { shadow = false })
			d:span(x1 - 1.2, y0, z, x1, y1, z + s * 0.8, green, { shadow = false })
			d:span(x0 + 2.6, y0 + 2.6, z, x1 - 2.6, y1 - 2.6, z + s * 0.6, green, { shadow = false })
		end
	end
	for _, x in { { 4, 20 }, { 23.2, 39.2 } } do
		panel(x[1], x[2], 6, 28)
		panel(x[1], x[2], 38, 64)
		panel(x[1], x[2], 69, 84)
	end
	d:span(13, 31.6, 1.4, 30, 35, 2, L.brass)
	d:span(14.4, 32.6, 2, 28.6, 34, 2.2, Kit.shade(L.brass, 0.6), { shadow = false })
	Mess.toast(d, CFrame.new(21.5, 33.6, 3) * CFrame.Angles(math.rad(-80), 0, 0), 0.8) -- somebody posted it
	d:ball(v3(39.6, 44, 3.4), 1.7, L.brass)
	d:cyl(v3(39.6, 40, 1.5), 0.7, 1.4, L.brass)
	d:hoop(v3(21.6, 58, 2.4), 2.6, 0.8, 10, L.brass)
	d:ball(v3(21.6, 60.8, 2.2), 1.3, L.brass)
	for _, y in { 12, 44, 76 } do
		d:cyl(v3(0.2, y, 1.6), 0.7, 5, L.brass)
	end
	local model = d.parent :: Model
	model.PrimaryPart = d:box(v3(0.4, 0.4, 0.4), v3(0, 44, 0), { c = green.c, m = green.m, t = 1 }, { name = "Hinge", shadow = false })

	local mat = root:group("Doormat")
	mat:span(-20, 0.1, -146, 20, 1, -126, { c = rgb(150, 112, 66), m = M.Carpet })
	mat:span(-17.6, 1, -143.6, 17.6, 1.1, -128.4, { c = rgb(118, 84, 48), m = M.Carpet }, { shadow = false })
end

local function runner(root: Kit)
	local k = root:group("Runner")
	local z0, z1 = -120, 58
	k:span(-19, 0.1, z0, 19, 0.7, z1, L.plum, { shadow = false })
	for _, s in { -1, 1 } do
		k:span(s * 16.8, 0.7, z0 + 2, s * 15.4, 0.8, z1 - 2, L.wool, { shadow = false })
		k:span(s * 14.6, 0.7, z0 + 4, s * 12.6, 0.8, z1 - 4, L.ochreWool, { shadow = false })
		k:span(s * 11.8, 0.7, z0 + 5, s * 11.2, 0.8, z1 - 5, L.wool, { shadow = false })
		k:span(-19, 0.1, if s < 0 then z0 - 1.6 else z1, 19, 0.4, if s < 0 then z0 else z1 + 1.6, L.wool, { shadow = false })
	end
	for i = 0, 10 do
		local z = z0 + 13 + i * 15.2
		for j, d in { 9, 6.2, 3.2 } do
			k:box(
				v3(d, 0.1, d),
				CFrame.new(0, 0.68 + j * 0.1, z) * CFrame.Angles(0, math.pi / 4, 0),
				if j == 1 then L.ochreWool elseif j == 2 then L.wool else L.plum,
				{ shadow = false }
			)
		end
		if i < 10 then
			for _, s in { -1, 1 } do
				k:box(v3(3, 0.1, 3), CFrame.new(s * 7, 0.72, z + 7.6) * CFrame.Angles(0, math.pi / 4, 0), L.ochreWool, { shadow = false })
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
		k:span(-54.6, y, z - 0.9, -35.4, y + 0.3, z + run, L.plum, { shadow = false })
		k:span(-54.6, y - rise, z - 0.3, -35.4, y, z - 0.05, L.plum, { shadow = false })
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
	k:span(-22, 54, 126, 22, 54.3, 146, L.plum, { shadow = false })
	k:span(-20, 54.3, 128, 20, 54.4, 144, L.wool, { shadow = false })
	k:span(-18, 54.4, 130, 18, 54.5, 142, L.plum, { shadow = false })
	-- second flight, back along the east wall and up through the ceiling
	for i = 0, 10 do
		local z = 122 - (i + 1) * 5.8
		local y = 54 + (i + 1) * 6
		if y < 119 then
			k:span(30, y - 8.6, z, 60, y - 0.9, z + 5.8, white, { q = true })
			k:span(29, y - 0.9, z, 60, y, z + 6.6, oak, { shadow = false })
			k:span(35.4, y, z, 54.6, y + 0.3, z + 6.7, L.plum, { shadow = false })
			k:span(35.4, y - 6, z + 6, 54.6, y, z + 6.2, L.plum, { shadow = false })
			if y + 16 < 119 then
				for b = 0, 1 do
					k:lathe(v3(30.6, y, z + 1.5 + b * 2.9), { { 0.7, 2 }, { 0.42, 11.6 - b * 2.8 }, { 0.7, 2 } }, white, { shadow = false })
				end
			end
		end
	end
	-- underneath: one sloping plaster board between two stringers, tight against the steps
	local low, high = v3(45, 48.4, 119.1), v3(45, 105.4, 64)
	local dir = (high - low).Unit
	local under = v3(0, -dir.Z, dir.Y) * -1 -- out of the board, down and away from the steps
	k:bar(low + under * 0.35, high + under * 0.35, 30, 0.7, L.putty)
	for _, s in { { 30.2, 7.6, 2.6 }, { 59.4, 2.4, -0.6 } } do
		local off = v3(s[1] - 45, 0, 0) - under * s[3]
		k:bar(low + off, high + off, 1.2, s[2], white)
	end
	k:rod(low + v3(-14.4, 0, 0) + under * 0.9, high + v3(-14.4, 0, 0) + under * 0.9, 0.5, white)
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
	local ball = nook:group("Ball"):smash("Hallway_ball")
	ball:ball(v3(50, 6, 142), 6, L.red, { q = true })
	ball:hoop(CFrame.new(50, 6, 142) * CFrame.Angles(0, 0.5, 0.4), 5.8, 1, 18, L.white)
end

-- The den under the landing. Two chairs, one blanket, no socks. Everybody is out, except for one pair of boots.
local function den(root: Kit)
	local k = root:group("Den", v3(27, 0, 144)):fine()
	local wood = Kit.paint(L.oak, rgb(176, 92, 66))
	for _, s in { -1, 1 } do
		local c = k:at(CFrame.new(s * 11.6, 0, 0.6) * CFrame.Angles(0, s * 0.12, 0))
		local paint = if s < 0 then wood else Kit.paint(L.oak, rgb(96, 120, 116))
		c:span(-3.8, 8.4, -4, 3.8, 9.4, 4, paint)
		for _, x in { -3, 3 } do
			c:rod(v3(x, 0, -3.4), v3(x, 8.6, -3.2), 0.6, paint)
			c:rod(v3(x, 0, 3.4), v3(x, 18, 4.2), 0.6, paint)
		end
		c:span(-3.6, 14.4, 3.7, 3.6, 17.4, 4.4, paint)
	end
	-- the blanket hangs in a sad curve between them
	local cloth = k:group("Blanket")
	local plaid = { Kit.paint(L.linen, rgb(96, 112, 132)), Kit.paint(L.linen, rgb(186, 150, 88)) }
	local line = {
		v3(-17, 5, 0),
		v3(-15.8, 13, 0),
		v3(-13.4, 18.4, 0),
		v3(-8, 16.8, 0),
		v3(-2.6, 15.4, 0),
		v3(3, 15.2, 0),
		v3(8.6, 16.8, 0),
		v3(13.6, 18.6, 0),
		v3(16, 12, 0),
		v3(16.6, 4, 0),
	}
	for i = 1, #line - 1 do
		local p, q = line[i], line[i + 1]
		cloth:box(
			v3((q - p).Magnitude + 0.3, 0.5, 11 - i % 3 * 0.5),
			CFrame.new((p + q) / 2 + v3(0, 0, -0.6 + i % 2 * 0.4)) * CFrame.Angles(0, 0, math.atan2(q.Y - p.Y, q.X - p.X)),
			plaid[i % 2 + 1]
		)
	end
	-- one half of the door is down, with the torch behind it
	cloth:box(v3(9, 13.4, 0.4), CFrame.new(-9.4, 9.8, -5.4) * CFrame.Angles(rad(7), 0, 0.06), plaid[1])
	cloth:box(v3(4, 12.6, 0.4), CFrame.new(-4, 9.4, -5.5) * CFrame.Angles(rad(9), rad(-16), 0.1), plaid[2])
	for i, g in { { 7.4, 6.4, 0.72 }, { 4.4, 3.8, 0.55 } } do -- the light, soft at its edge
		k:egg(
			v3(g[1], g[2], 0.2 + i * 0.1),
			CFrame.new(-8.6, 7, -5.95) * CFrame.Angles(rad(7), 0, 0.3),
			{ c = rgb(255, 202, 120), m = M.Neon, t = g[3] },
			{ shadow = false }
		)
	end
	-- flags for the opening ceremony, and a flag that is a sock's better half
	local pins = { v3(-24, 32, 5.2), v3(-12, 27.6, 5.2), v3(1, 26, 5.2), v3(14, 27, 5.2), v3(26, 31, 5.2) }
	local cloths = { rgb(176, 68, 56), rgb(204, 162, 82), rgb(78, 108, 128), rgb(96, 124, 88) }
	for i = 1, 4 do
		local p, q = pins[i], pins[i + 1]
		k:rod(p, q, 0.14, L.linen, { shadow = false })
		for j = 0, 1 do
			local at = p:Lerp(q, 0.28 + j * 0.46)
			local tilt = CFrame.new(at - v3(0, 2, 0)) * CFrame.Angles(0, 0, (j - 0.5) * 0.24)
			for _, s in { -1, 1 } do
				k:wedge(
					v3(0.2, 4, 1.7),
					tilt * CFrame.new(s * 0.85, 0, 0) * CFrame.Angles(math.pi, s * math.pi / 2, 0),
					{ c = cloths[(i + j) % 4 + 1], m = M.SmoothPlastic },
					{ shadow = false }
				)
			end
		end
	end
	k:span(-13, 0.1, 4.6, 14, 16, 5, { c = rgb(44, 38, 42), m = M.SmoothPlastic }, { shadow = false })
	k:egg(v3(9, 7, 0.3), v3(5.6, 5, 4.5), { c = rgb(255, 196, 116), m = M.Neon, t = 0.35 }, { shadow = false })
	k:egg(v3(12, 3, 7), v3(4.6, 1.5, 1), L.linen)
	-- fairy lights over the door: one is dead
	local colors = { rgb(255, 206, 112), rgb(255, 132, 108), rgb(150, 206, 240), rgb(178, 236, 150) }
	for i = 0, 5 do
		local x = -12.4 + i * 5
		local y = 17 - (1 - ((i - 2.5) / 2.5) ^ 2) * 2.6
		if i < 5 then
			local y2 = 17 - (1 - ((i - 1.5) / 2.5) ^ 2) * 2.6
			k:rod(v3(x, y, -6.2), v3(x + 5, y2, -6.2), 0.12, L.leafDark, { shadow = false })
		end
		k:ball(v3(x, y - 0.8, -6.2), 0.75, if i == 3 then Kit.paint(L.black, rgb(74, 70, 72)) else { c = colors[i % 4 + 1], m = M.Neon })
	end
	-- the law: no socks
	local card = k:at(CFrame.new(3.4, 4.6, -8.4) * CFrame.Angles(rad(-12), math.pi - 0.16, 0.05))
	card:span(-5, -4.6, 0, 5, 4.6, 0.4, { c = rgb(178, 138, 92), m = M.SmoothPlastic })
	card:rod(v3(0, 0, 0.3), v3(0, 0, 0.5), 3.9, L.red, { shadow = false })
	card:rod(v3(0, 0, 0.5), v3(0, 0, 0.6), 3.1, L.cream, { shadow = false })
	local knit = Kit.paint(L.china, rgb(70, 92, 124))
	card:span(-1.1, -0.6, 0.6, 0.5, 2, 0.7, knit, { shadow = false })
	card:egg(v3(3.2, 1.6, 0.3), v3(0.4, -1.1, 0.65), knit, { shadow = false })
	card:span(-1.2, 1.5, 0.7, 0.6, 2.1, 0.75, L.mustard, { shadow = false })
	card:box(v3(6.6, 0.8, 0.12), CFrame.new(0, 0, 0.8) * CFrame.Angles(0, 0, rad(-45)), L.red, { shadow = false })
	-- comics, and a guard who fell asleep
	for i, c in { rgb(186, 70, 58), rgb(74, 116, 150), rgb(214, 176, 88) } do
		k:box(
			v3(4.6, 0.3, 6.2),
			CFrame.new(10.4 + i * 0.7, 0.05 + i * 0.3, -6 - i * 0.5) * CFrame.Angles(0, i * 0.8, 0),
			{ c = c, m = M.SmoothPlastic },
			{ shadow = false }
		)
	end
	for _, s in { -1, 1 } do
		k:rod(v3(9.8 + s * 1.4, 1.5, 1), v3(9.8 + s * 1.6, 1.4, -4.4), 0.95, Kit.paint(L.linen, rgb(104, 82, 60)))
		k:egg(v3(2, 3.4, 2.4), CFrame.new(9.8 + s * 1.8, 1.8, -5) * CFrame.Angles(0, 0, -s * 0.3), L.black)
	end
end

-- Next to the den: the control tower of the airfield, two parcels high, and what the staff drew on the clean white wall.
local function tower(root: Kit)
	local k = root:group("ControlTower", CFrame.new(-10, 0, 143) * CFrame.Angles(0, 0.16, 0)):fine()
	local card: Look = { c = rgb(190, 148, 98), m = M.SmoothPlastic }
	local cut: Look = { c = rgb(84, 62, 48), m = M.SmoothPlastic }
	local tape: Look = { c = rgb(222, 200, 152), m = M.SmoothPlastic }
	k:span(-8, 0, -5, 8, 14, 5, card)
	k:span(-1.2, 0, -5.12, 1.2, 14, -5, tape, { shadow = false })
	k:span(3, 0, -5.2, 6.6, 7.4, -5, cut, { shadow = false }) -- the door, cut with the bread knife
	local top = k:at(CFrame.new(0.6, 14, 0) * CFrame.Angles(0, -0.14, 0))
	top:span(-5.6, 0, -4, 5.6, 11, 4, Kit.shade(card, 0.93))
	for i = -1, 1 do
		top:span(i * 3.4 - 1.3, 4.6, -4.2, i * 3.4 + 1.3, 8.6, -4, cut, { shadow = false })
	end
	for _, x in { -0.9, 0.9 } do -- somebody is on duty
		top:ball(v3(x - 3.4, 6.4, -4.2), 0.55, L.china)
		top:ball(v3(x - 3.4, 6.3, -4.7), 0.25, L.black)
	end
	for _, s in { -1, 1 } do
		top:box(v3(0.4, 4.6, 7.4), CFrame.new(s * 6.8, 12.4, 0) * CFrame.Angles(0, 0, -s * 0.9), card)
	end
	-- radar: a pie dish on a wooden spoon
	top:rod(v3(0, 11, 0), v3(0.5, 17, 0), 0.4, L.oakLight)
	top:rod(v3(0.4, 17, 0.2), v3(-0.4, 17.6, -1.2), 3, L.steel)
	top:ball(v3(-0.6, 17.8, -1.9), 0.6, L.red)

	-- crayon, on the panels behind it all. In wall space: x runs from the suitcases to the ball, y up
	local w = root:group("WallCrayon", CFrame.new(0, 0, 149.05) * CFrame.Angles(0, math.pi, 0)):fine()
	local red: Look = { c = rgb(196, 70, 58), m = M.SmoothPlastic }
	local blue: Look = { c = rgb(80, 120, 176), m = M.SmoothPlastic }
	local green: Look = { c = rgb(98, 148, 84), m = M.SmoothPlastic }
	local sun: Look = { c = rgb(228, 176, 62), m = M.SmoothPlastic }
	local function stroke(x0: number, y0: number, x1: number, y1: number, look: Look, wide: number?)
		w:bar(v3(-x0, y0, 0), v3(-x1, y1, 0), 0.12, wide or 0.55, look, { shadow = false })
	end
	-- grass, a house with smoke, a sun with a face
	for i = 0, 5 do
		stroke(-54 + i * 7, 25 + i % 2 * 0.5, -47.4 + i * 7, 25.4 - i % 2 * 0.4, green, 0.8)
	end
	stroke(-50, 25.6, -50, 30, blue)
	stroke(-42, 25.6, -42, 30, blue)
	stroke(-50.6, 30, -46, 32.4, red, 0.8)
	stroke(-46, 32.4, -41.4, 30, red, 0.8)
	stroke(-47, 25.6, -47, 28.4, blue)
	stroke(-47, 28.4, -45, 28.4, blue)
	stroke(-45, 28.4, -45, 25.6, blue)
	w:rod(v3(28, 30, -0.02), v3(28, 30, 0.08), 1.7, sun, { shadow = false })
	for i = 0, 6 do
		local a = i * math.pi * 2 / 7 + 0.2
		stroke(-28 + math.cos(a) * 2.3, 30 + math.sin(a) * 2, -28 + math.cos(a) * 3.8, 30 + math.sin(a) * 2.9, sun)
	end
	-- the flight plan: a loop, three hops, and down the hole in the blanket
	local plan = {
		{ -22, 27 },
		{ -18, 30.6 },
		{ -13.4, 31.6 },
		{ -10, 29.6 },
		{ -11.6, 27.2 },
		{ -14, 28.6 },
		{ -11, 31.8 },
		{ -5, 31 },
		{ 0, 28.6 },
	}
	for i = 1, #plan - 1 do
		local p, q = plan[i], plan[i + 1]
		stroke(p[1], p[2], p[1] + (q[1] - p[1]) * 0.62, p[2] + (q[2] - p[2]) * 0.62, red, 0.5)
	end
	stroke(-26, 25.4, -21.6, 27.4, blue, 1.2)
	stroke(-24, 26.4, -25, 29, red, 0.8)
	stroke(-26, 25.4, -27.4, 27, red, 0.7)
end

-- Four coats, four people. Flat-sided parts carry cloth; anything round is smooth.
type Garment = { look: Look, long: number, half: number, flare: number, depth: number }
local function garment(k: Kit, x: number, name: string, w: Garment, solid: number): Kit
	local c = k:group(name, v3(x, 0, 6))
	local d, bottom = w.depth, 62 - w.long
	c:box(v3(11, solid - 6, 5), v3(0, 58 - solid / 2, 0), w.look, { q = true })
	c:span(-w.half, 54, -d / 2 - 0.1, w.half, 59, d / 2 + 0.1, w.look)
	for _, s in { -1, 1 } do
		local turn = CFrame.Angles(0, -s * math.pi / 2, 0)
		c:wedge(v3(d, 3.2, w.half - 1.6), CFrame.new(s * (w.half / 2 + 0.8), 60.6, 0) * turn, w.look) -- shoulder
		c:wedge(
			v3(d - 0.4, 54 - bottom, w.flare),
			CFrame.new(s * (5.4 + w.flare / 2), (54 + bottom) / 2, 0) * turn,
			Kit.shade(w.look, 0.93)
		)
	end
	return c
end
local function sleeves(c: Kit, look: Look, half: number, drop: number, r: number, cuff: Look)
	for _, s in { -1, 1 } do
		local top, bottom = v3(s * half, 59.4, 0), v3(s * (half + 2.2), 59.4 - drop, 1)
		c:rod(top, bottom, r, look)
		c:ball(top, r * 0.98, Kit.paint(L.cream, look.c))
		c:rod(bottom:Lerp(top, 0.03), bottom + (bottom - top).Unit * 1.4, r * 1.12, cuff)
	end
end
-- cloth falls in creases, never evenly
local function folds(c: Kit, look: Look, z: number, y0: number, y1: number, at: { { number } })
	for i, f in at do
		c:box(
			v3(f[2], y1 - y0 - i * 1.7, 0.6),
			CFrame.new(f[1], (y0 + y1 - i * 1.7) / 2, z) * CFrame.Angles(0, rad(f[3]), rad(f[4])),
			Kit.shade(look, 0.86 + i * 0.06),
			{ shadow = false }
		)
	end
end

local function pivot(k: Kit, hinge: CFrame)
	-- the hinge: -Z faces out of the wall
	(k.parent :: any).WorldPivot = k.cf * hinge * CFrame.Angles(0, math.pi, 0)
end

local function raincoat(k: Kit, x: number)
	local yellow: Look = { c = rgb(222, 172, 48), m = M.SmoothPlastic, r = 0.12 }
	local dark = Kit.shade(yellow, 0.8)
	local c = garment(k, x, "Raincoat", { look = yellow, long = 34, half = 5.2, flare = 2.4, depth = 5 }, 33)
	sleeves(c, yellow, 5.6, 19, 2, dark)
	c:egg(v3(9, 7, 5.4), v3(0, 61.4, 0.6), dark) -- the hood, inside out
	c:egg(v3(6.6, 4.4, 3), v3(0, 61.8, 2.6), Kit.shade(yellow, 0.55))
	c:span(-0.9, 29, 2.5, 0.9, 58, 3, dark, { shadow = false })
	for i = 0, 3 do
		c:rod(v3(0, 54 - i * 6.4, 3), v3(0, 54 - i * 6.4, 3.3), 0.6, L.steel)
	end
	for _, s in { -1, 1 } do
		c:box(v3(4, 1.6, 0.6), CFrame.new(s * 4, 40, 2.8) * CFrame.Angles(0, 0, s * 0.14), dark)
	end
	c:egg(v3(8, 0.24, 5), v3(1, 0.24, 9), { c = rgb(170, 186, 190), m = M.Glass, t = 0.4, r = 0.3 }, { shadow = false }) -- still dripping
	c:egg(v3(3, 0.22, 2), v3(6.4, 0.22, 11), { c = rgb(170, 186, 190), m = M.Glass, t = 0.4, r = 0.3 }, { shadow = false })
end

local function duffel(k: Kit, x: number)
	local cloth: Look = { c = rgb(176, 130, 84), m = M.SmoothPlastic }
	local c = garment(k, x, "Duffel", { look = cloth, long = 40, half = 5.6, flare = 1.6, depth = 5.6 }, 40)
	sleeves(c, cloth, 6, 23, 2.3, Kit.shade(cloth, 0.8))
	c:wedge(v3(8.6, 6, 4), CFrame.new(0, 60.4, 1.6) * CFrame.Angles(0, math.pi, 0), Kit.shade(cloth, 0.88))
	folds(c, cloth, 2.9, 24, 44, { { -3.6, 2.2, 14, 1.5 }, { 1.6, 2.8, -12, -1 }, { 4.6, 1.8, 10, 2 } })
	for i = 0, 2 do -- toggles; the last one is a dice
		local y = 53 - i * 5
		c:bar(v3(-2.6, y, 3.2), v3(2.6, y - 0.4, 3.2), 0.3, 0.35, L.cream, { shadow = false })
		if i == 2 then
			c:box(Vector3.one * 1.5, CFrame.new(0.4, y - 0.2, 3.8) * CFrame.Angles(0.3, 0.4, 0.2), L.china)
		else
			c:rod(v3(0.4, y - 1.5, 3.6), v3(0.8, y + 1.1, 3.6), 0.5, L.oakLight)
		end
	end
	for _, s in { -1, 1 } do
		c:span(s * 1.6, 34.6, 2.8, s * 5.6, 39.6, 3.4, Kit.shade(cloth, 0.9))
	end
end

local function childCoat(k: Kit, x: number)
	local quilt = { { c = rgb(150, 74, 62), m = M.SmoothPlastic }, { c = rgb(134, 64, 56), m = M.SmoothPlastic } } :: { Look }
	local c = k:group("ChildCoat", v3(x, 0, 6))
	c:box(v3(11, 27, 5), v3(0, 41.5, 0), quilt[2], { q = true })
	for i = 0, 5 do -- puffs, fatter at the bottom because of the snack in the pocket
		local r = 3.1 - i * 0.1
		c:egg(
			v3(15.4 - i * 0.5, r * 2.3, r * 2.3),
			CFrame.new(0, 30.6 + i * 5, 0) * CFrame.Angles(0, 0, math.sin(i * 2) * 0.05),
			Kit.shade(quilt[1], 1 - i % 2 * 0.06)
		)
	end
	c:cyl(v3(0, 58, 0), 2.8, 2.6, { c = rgb(196, 160, 96), m = M.SmoothPlastic })
	c:span(-0.4, 28, 2.9, 0.4, 58, 3.3, L.steel, { shadow = false })
	c:box(v3(1, 2, 0.3), CFrame.new(0.3, 52.6, 3.5) * CFrame.Angles(0, 0, 0.3), L.steel)
	local mitten: Look = { c = rgb(66, 104, 108), m = M.SmoothPlastic }
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			c:egg(
				v3(4.8 - i * 0.2, 6.2, 4.6),
				CFrame.new(s * (6.8 + i * 0.7), 55 - i * 5, 0.6) * CFrame.Angles(0, 0, s * 0.14),
				Kit.shade(quilt[1], 1.05 - i * 0.05)
			)
		end
		local drop = if s < 0 then 9 else 5 -- one mitten hangs lower
		c:rod(v3(s * 8.6, 42, 0.8), v3(s * 8.8, 42 - drop, 1), 0.14, L.mustard, { shadow = false })
		c:egg(v3(3, 4.2, 1.6), v3(s * 8.8, 40.4 - drop, 1), mitten)
		c:egg(v3(1.2, 2.2, 1.2), CFrame.new(s * 7.4, 41 - drop, 1) * CFrame.Angles(0, 0, s * 0.6), mitten)
		c:cyl(v3(s * 8.8, 41.8 - drop, 1), 1.1, 0.9, L.mustard)
	end
end

-- The long tweed coat. Nobody has asked why it wears boots. client/Moments moves Boot, Hat, Eyes and the two flaps.
local function coatBear(k: Kit, x: number)
	local tweed: Look = { c = rgb(146, 138, 112), m = M.SmoothPlastic }
	local line = Kit.paint(tweed, rgb(176, 150, 104))
	local c = garment(k, x, "CoatBear", { look = Kit.shade(tweed, 0.6), long = 40, half = 5.8, flare = 1.8, depth = 5 }, 40)
	pivot(c, CFrame.new(0, 40, 0))
	sleeves(c, tweed, 6.2, 25, 2.3, Kit.shade(tweed, 0.75))
	for _, s in { -1, 1 } do
		-- a front that opens on its outer edge
		local hinge = CFrame.new(s * 6.4, 22, 2.7)
		local f = c:group(if s > 0 then "FlapL" else "FlapR", hinge)
		pivot(f, CFrame.identity)
		local wide = if s > 0 then 7 else 6.2
		f:span(0, 0, 0, -s * wide, 31, 0.8, tweed, { shadow = false })
		f:span(-s * (wide - 1.2), 0.2, 0.8, -s * (wide - 0.8), 31, 0.9, line, { shadow = false })
		f:span(-s * 2.2, 0.2, 0.8, -s * 2.5, 31, 0.9, line, { shadow = false })
		for _, y in { 7, 17, 26 } do
			f:span(-s * 0.2, y, 0.8, -s * wide, y + 0.3, 0.92, line, { shadow = false })
		end
		f:wedge(
			v3(0.8, 8, 3.4),
			CFrame.new(-s * (wide - 2.2), 27.6, 1.2) * CFrame.Angles(0, s * math.pi / 2, 0),
			Kit.shade(tweed, 0.8),
			{ shadow = false }
		)
		if s > 0 then
			for i = 0, 2 do
				f:rod(v3(-s * (wide - 0.6), 21 - i * 6, 0.8), v3(-s * (wide - 0.6), 21 - i * 6, 1.3), 0.6, L.leatherDark)
			end
			-- yesterday's paper
			f:box(v3(3.4, 7, 1), CFrame.new(-s * 2.8, 13.6, 1.3) * CFrame.Angles(0, 0, 0.16), L.cream, { shadow = false })
			for i = 0, 1 do
				f:box(
					v3(2.6, 0.4, 0.1),
					CFrame.new(-s * 2.8, 15.4 - i * 1.1, 1.85) * CFrame.Angles(0, 0, 0.16),
					L.black,
					{ shadow = false }
				)
			end
		end
		f:span(-s * 0.6, 8, 0.8, -s * 5, 11.6, 1.9, Kit.shade(tweed, 0.86), { shadow = false })
	end
	-- somebody looks out between collar and hat
	local e = c:group("Eyes", v3(0, 56.4, 3))
	pivot(e, CFrame.identity)
	e:egg(v3(6.4, 4.4, 1.6), Vector3.zero, { c = rgb(44, 32, 28), m = M.SmoothPlastic }, { shadow = false })
	for _, s in { -1, 1 } do
		e:ball(v3(s * 1.5, 0.3, 0.7), 0.95, L.china, { shadow = false })
		e:ball(v3(s * 1.4, 0.2, 1.4), 0.45, L.black, { shadow = false })
	end
	local felt: Look = { c = rgb(108, 94, 84), m = M.SmoothPlastic }
	local h = c:group("Hat", v3(0, 60, 1))
	pivot(h, CFrame.new(0, 0, -5))
	h:egg(v3(14, 1.4, 11.6), CFrame.Angles(0.1, 0, 0.05), felt)
	h:cyl(v3(0, 0.4, 0), 4, 1.4, Kit.paint(felt, rgb(148, 66, 54)))
	h:cyl(v3(0, 1.6, 0), 3.9, 2, felt)
	h:egg(v3(7.8, 3.4, 7.8), v3(0, 3.6, 0), felt)
	h:box(v3(0.5, 4, 1.2), CFrame.new(3.8, 3, 0.8) * CFrame.Angles(0, 0, -0.3), L.mustard) -- a feather, or a crisp
	-- boots, on the bench
	local rubber: Look = { c = rgb(122, 82, 56), m = M.SmoothPlastic, r = 0.08 }
	for _, s in { -1, 1 } do
		local at = v3(s * 2.9, 17, 1.6)
		local b = if s < 0 then c:group("Boot", at) else c:at(at)
		if s < 0 then
			pivot(b, CFrame.identity)
		end
		b:cyl(v3(0, 0.5, 0.4), 1.7, 6, rubber)
		b:egg(v3(3.6, 3, 5.8), v3(0, 1.6, 2), rubber)
		b:span(-1.7, 0, -1.2, 1.7, 0.6, 4.6, L.black, { shadow = false })
	end
end

local function coats(root: Kit)
	local k = root:group("CoatRack", Kit.wallFrame(v3(-60, 0, 0), Vector3.xAxis)) -- local x = -z
	k:span(86, 74, 0, 144, 76, 14, L.oak, { q = true })
	k:span(85, 76, 0, 145, 77, 0.8, L.oak)
	for _, x in { 90, 115, 140 } do
		k:bar(v3(x, 74, 11), v3(x, 66, 1.4), 1.4, 1.4, L.oakDark)
	end
	k:span(86, 62, 0, 144, 67, 1.4, L.oak)
	for _, x in { 93, 107, 123, 137 } do
		k:rod(v3(x, 64.4, 1.4), v3(x, 65.4, 6), 0.6, L.brass)
		k:ball(v3(x, 65.6, 6.2), 1, L.brass)
	end
	raincoat(k, 93)
	duffel(k, 107)
	childCoat(k, 123)
	coatBear(k, 137)
	-- a scarf that is still growing
	local scarf = k:group("Scarf")
	for i = 0, 5 do
		scarf:box(
			v3(3.2, 5.2, 1),
			CFrame.new(115 + math.sin(i * 1.3) * 0.5, 60 - i * 5, 5 + (i % 2) * 0.1) * CFrame.Angles(0, 0, math.cos(i * 1.3) * 0.1),
			if i % 2 == 0 then L.mustard else L.linen
		)
	end
	-- boot bench
	k:span(88, 15, 1, 142, 17, 14, L.oak, { q = true })
	for _, x in { 89, 115, 139 } do
		k:span(x, 0, 2, x + 2, 15, 13, L.oak, { q = true })
	end
	for i, x in { 95, 100.6, 108.6, 121, 129.4 } do
		local boot = if i <= 2 then L.green elseif i == 3 then L.yellow else L.red
		local g = k:group("Boot", CFrame.new(x, 0.2, 6) * CFrame.Angles(0, rad(i * 5 - 14), 0))
		g:cyl(v3(0, 1, -1.4), 2.1, 9, boot)
		g:egg(v3(4, 3.8, 8.4), v3(0, 1.9, 1.4), boot)
		g:cyl(v3(0, 9.6, -1.4), 2.3, 0.9, Kit.shade(boot, 0.7))
		g:span(-2, 0, -3.6, 2, 0.6, 5, Kit.shade(boot, 0.5))
	end
	-- umbrella stand by the door
	local u = root:group("Umbrellas", v3(-49, 0, -142)):smash("Hallway_umbrella")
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
	local head = k:group("ClockHead"):smash("Hallway_clock")
	head:span(c - 11, 56, 0, c + 11, 57.6, 17, w)
	head:span(c - 9.6, 57.6, 0, c + 9.6, 75, 15.6, w, { q = true })
	for _, s in { -1, 1 } do
		head:lathe(v3(c + s * 9.2, 57.6, 16), { { 1, 1.4 }, { 0.7, 14 }, { 1, 1.6 } }, L.brass)
	end
	head:rod(v3(c, 66.6, 15.6), v3(c, 66.6, 16.2), 8, L.brass)
	Props.clock(head:at(CFrame.new(0, 0, 15.6)), c, 66.6, 7.6, L.brass)
	head:span(c - 11.4, 75, 0, c + 11.4, 76.6, 18, w, { q = true })
	head:span(c - 10, 76.6, 0, c + 10, 78, 16, w, { q = true })
	for _, s in { -1, 0, 1 } do
		head:ball(v3(c + s * 9, if s == 0 then 79.4 else 79, 13), if s == 0 then 1.4 else 1.2, L.brass)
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
	Props.tableLamp(t:group("HallLamp"):smash("Hallway_lamp"), v3(-106.5, 32.6, 8), 0.78, L.china, 0.7)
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
	Props.plant(r, v3(40, 31.6, 4.6), 0.55, "tulips")

	-- pictures up the stairs and along the walls
	local west = root:group("PicturesWest", Kit.wallFrame(v3(-60, 0, 0), Vector3.xAxis))
	Art.admiral(west, 11.6, 67, 0)
	Art.carrot(west, -73, 51, 0)
	Art.family(west, -95, 70, -4)
	Art.crayon(west, -119, 87, 3)
	Art.sock(west, -132.6, 93)
	Art.teapot(west, -143, 86)
	Art.button(west, -141.6, 97.6)
	local east = root:group("PicturesEast", Kit.wallFrame(v3(60, 0, 0), -Vector3.xAxis))
	Art.blueprint(east, 54, 57, 2.4)
	east:rod(v3(-55, 48, 0), v3(-55, 48, 1.4), 7, L.brass)
	east:rod(v3(-55, 48, 1.4), v3(-55, 48, 1.6), 6, { c = rgb(196, 208, 212), m = M.Glass, r = 0.55 })
	sconce(west, -5.4, 56)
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
	Props.plant(root:group("LandingPlant"):smash("Hallway_plant"), v3(-48, 54, 142), 1.05, "bush", Kit.paint(L.china, rgb(78, 112, 150)))
end

function Hall.build(root: Kit)
	frontDoor(root)
	runner(root)
	stairs(root)
	den(root)
	tower(root)
	coats(root)
	grandfatherClock(root)
	furniture(root)
end

return Hall
