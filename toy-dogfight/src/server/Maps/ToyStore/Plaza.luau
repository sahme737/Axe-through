--!strict
-- The middle and the front of the shop: helter-skelter (the landmark), ball pit and its net, claw machine, till and wrapping
-- table, the block tower on the launch line, and what hangs from the ceiling.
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
local CLEAR: Look = { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }
local HIDDEN: Kit.Opts = { q = true, shadow = false, name = "Solid" }
local BALLS: { Look } = {} -- old rubber: deeper than the shop's paint
for i, look in { P.coral, P.mustard, P.mint, P.sky, P.lilac, P.cream, P.peach, P.teal } do
	BALLS[i] = Kit.shade(look, if i == 6 or i == 7 then 0.66 else 0.8)
end

local Plaza = {}

-- Helter-skelter: eight sides, 150 high with its hat. A tunnel runs through its foot from +Z to -Z, and the gallery on top is
-- open on all sides.
local TOWER = v3(-10, 0, 0)
local function helter(root: Kit)
	local k = root:group("HelterSkelter", TOWER)
	local apothem, wide = 24, 19.9
	local function board(look: Look): Look -- painted planks, sixty summers old
		return { c = look.c, m = M.WoodPlanks }
	end
	local stripes = { board(P.coral), board(Kit.shade(P.cream, 0.72)), board(P.teal), board(Kit.shade(P.cream, 0.8)) }
	local bands, high = 10, 10.4
	for side = 0, 7 do
		local cf = CFrame.Angles(0, side * math.pi / 4, 0)
		for b = 0, bands - 1 do
			if side % 4 == 0 and b < 3 then
				continue -- the way in, and out over the balls
			end
			k:box(
				v3(wide, high, 2.4),
				cf * CFrame.new(0, b * high + high / 2, apothem),
				stripes[(side + b) % 4 + 1],
				{ q = true, shadow = b % 3 == 0 }
			)
		end
		-- corner posts carry the hat
		local foot = if side % 4 == 0 or side % 4 == 3 then 31.2 else 0 -- not beside a doorway
		k:box(
			v3(2.2, 131 - foot, 2.2),
			CFrame.Angles(0, (side + 0.5) * math.pi / 4, 0) * CFrame.new(0, (131 + foot) / 2, apothem / math.cos(math.pi / 8)),
			P.cream
		)
		-- railing round the top, and bulbs that never all work
		k:box(v3(wide, 1.2, 1.2), cf * CFrame.new(0, 109, apothem + 0.6), L.brass, FINE)
		for i = -1, 1 do
			k:ball((cf * CFrame.new(i * 6.4, 130.4, apothem + 1.8)).Position, 1.1, if (side * 3 + i) % 3 ~= 0 then P.grey else P.glow, FINE)
		end
	end
	-- way in: an arch with bulbs, a height chart for toys
	for _, s in { -1, 1 } do
		k:box(v3(1.2, 31, 3.4), v3(s * 10.4, 15.6, apothem), L.brass, FINE)
		k:box(v3(1.2, 31, 3.4), v3(s * 10.4, 15.6, -apothem), L.brass, FINE)
		for i = 0, 5 do
			k:ball(v3(s * 10.4, 3 + i * 5, apothem + 2), 0.9, if (i + s) % 3 == 0 then P.grey else P.glow, FINE)
		end
		for i = 0, 3 do -- lamps along the tunnel, and pictures of people being sick
			k:ball(v3(s * 20, 26, -13 + i * 9), 0.9, P.glow, { shadow = false, light = true })
		end
	end
	sign(k, v3(0, 58, apothem + 2.2), 19, 5, "THE HELTER-SKELTER", P.night, rgb(255, 222, 150), { thick = 1.4, light = 0.5 })
	sign(
		k,
		CFrame.new(18.6, 13, 18.6) * CFrame.Angles(0, rad(45), 0),
		9,
		7,
		"MIND THE GAP. THERE IS NO GAP.",
		P.paper,
		P.ink.c,
		{ turn = -5, font = Enum.Font.PermanentMarker }
	)
	-- slide: down round the outside, the last bend shoots into the ball pit, past the doorway
	local steps, turns, top, bottom = 26, 2, 103, 15
	local function on(i: number, r: number): Vector3
		local a = rad(225) + (1 - i / steps) * turns * math.pi * 2 -- 0: +Z, 180: -Z
		return v3(math.sin(a) * r, top + (bottom - top) * i / steps, math.cos(a) * r)
	end
	for i = 0, steps - 1 do
		local a, b = on(i, 28.4), on(i + 1, 28.4)
		k:bar(a, b, 6, 0.8, if i % 2 == 0 then P.mustard else Kit.shade(P.mustard, 0.92), { q = true, shadow = false })
		k:bar(on(i, 31.4) + v3(0, 1.4, 0), on(i + 1, 31.4) + v3(0, 1.4, 0), 0.8, 3, P.coral, FINE)
	end
	k:bar(v3(-20.1, 15, -20.1), v3(-21, 12.6, -37), 6.4, 0.8, P.mustard, FINE)
	-- the hat: glowing gallery ceiling and a striped cone, a flag that points at the shutter
	k:cyl(v3(0, 130.6, 0), 26.4, 1.6, P.night, SOLID)
	k:cyl(v3(0, 34, 0), 23.6, 1.4, P.night, SOLID) -- ceiling of the tunnel
	k:cyl(v3(0, 103, 0), 23.6, 1.4, L.oak, SOLID) -- floor of the gallery
	for i = 0, 5 do
		k:cyl(v3(0, 132.2 + i * 2.7, 0), 28 - i * 4.6, 2.8, if i % 2 == 0 then P.coral else P.cream, { q = i == 0, shadow = false })
	end
	k:ball(v3(0, 148.4, 0), 2.6, L.brass, FINE)
	local lampAt = k:ball(v3(0, 128.4, 0), 2.2, P.glow, { shadow = false, light = true })
	k:lamp(lampAt, 60, 1.8, rgb(255, 186, 104))
	local inside = k:ball(v3(0, 32.6, 0), 1.6, P.glow, { shadow = false, light = true })
	k:lamp(inside, 44, 1.6, rgb(255, 176, 96))
	k:sculpt("store", "tower")
	-- socks lost on the way down, stuck to the inside
	for i, q in { { 21, 14, 5 }, { -21, 20, -4 }, { 20.6, 9, -7 } } do
		k:egg(v3(2.6, 5.4, 2.6), v3(q[1], q[2], q[3]), BALLS[i + 1], FINE)
		k:egg(v3(2.6, 2.4, 4.4), v3(q[1] * 0.96, q[2] - 2.4, q[3] * 0.96 + 1), BALLS[i + 1], FINE)
	end
	-- a mouse who has been in the queue since Tuesday
	Goods.mouse(k, v3(22, 0, 28), 1.4, P.grey)
	k:rod(v3(17, 0, 32), v3(17, 9, 32), 0.5, L.brass, FINE)
	k:rod(v3(27, 0, 32), v3(27, 9, 32), 0.5, L.brass, FINE)
	k:rod(v3(17, 8, 32), v3(27, 7.4, 32), 0.6, P.plum, FINE)
end

-- Ball pit: a padded ring, a sea of balls. x -70..6, z -108..-34
local PIT = { x0 = -70, x1 = 6, z0 = -106, z1 = -34 }
local function pit(root: Kit)
	local k = root:group("BallPit")
	local rng = k.rng
	local function pad(x0: number, z0: number, x1: number, z1: number, count: number)
		local a, b = v3(x0, 0, z0), v3(x1, 0, z1)
		for i = 1, count do
			local p, q = a:Lerp(b, (i - 1) / count), a:Lerp(b, i / count)
			local mid, d = (p + q) / 2, (q - p)
			k:box(
				v3(4.4, 11, d.Magnitude - 0.4),
				Kit.along(p, q) * CFrame.new(0, 5.5, 0),
				({ P.teal, P.mustard, P.coral })[(i + count) % 3 + 1],
				SOLID
			)
			k:rod(
				mid - d * 0.48 + v3(0, 11, 0),
				mid + d * 0.48 + v3(0, 11, 0),
				2.5,
				({ P.teal, P.mustard, P.coral })[(i + count) % 3 + 1],
				FINE
			)
		end
	end
	local x0, x1, z0, z1, cut = PIT.x0, PIT.x1, PIT.z0, PIT.z1, 14
	pad(x0 + cut, z0, x1 - cut, z0, 3)
	pad(x1 - cut, z0, x1, z0 + cut, 1)
	pad(x1, z0 + cut, x1, z1 - cut, 3)
	pad(x1, z1 - cut, x1 - cut, z1, 1)
	pad(x1 - cut, z1, x0 + cut, z1, 3)
	pad(x0 + cut, z1, x0, z1 - cut, 1)
	pad(x0, z1 - cut, x0, z0 + cut, 3)
	pad(x0, z0 + cut, x0 + cut, z0, 1)
	k:span(x0 + 2, 0, z0 + 2, x1 - 2, 6, z1 - 2, P.night, { q = true, shadow = false })
	local n = 0
	for ix = 0, 11 do
		for iz = 0, 11 do
			local x, z = x0 + 6 + ix * 5.9 + iz % 2 * 2.6, z0 + 6 + iz * 5.5
			local corner = math.min(x - x0, x1 - x) + math.min(z - z0, z1 - z)
			if corner > cut + 3 and x < x1 - 3 then
				n += 1
				k:ball(
					v3(x + rng:NextNumber(-0.8, 0.8), rng:NextNumber(6, 8.4), z + rng:NextNumber(-0.8, 0.8)),
					3.3,
					BALLS[rng:NextInteger(1, #BALLS)],
					FINE
				)
			end
		end
	end
	-- somebody is still in there: two feet, a snorkel, a periscope
	for _, s in { -1, 1 } do
		k:rod(v3(-20 + s * 2, 8, -58), v3(-20 + s * 2.6, 17, -57), 1.5, P.honey, FINE)
		k:egg(v3(3.6, 3, 6.4), CFrame.new(-20 + s * 2.6, 18, -56) * CFrame.Angles(rad(-20), rad(s * 10), 0), P.honey, FINE)
	end
	k:rod(v3(-52, 8, -84), v3(-52, 16, -84), 0.9, P.ink, FINE)
	k:rod(v3(-52, 16, -84), v3(-52, 16, -80.6), 1.1, P.ink, FINE)
	for i, q in { { 14, -30 }, { 20, -66 }, { 12, -96 }, { -76, -28 }, { 34, -52 } } do -- the ones that got away
		k:ball(v3(q[1], 3.3, q[2]), 3.3, BALLS[i], FINE)
	end
	sign(
		k,
		CFrame.new(x1 + 3.2, 6.4, -70) * CFrame.Angles(0, rad(90), 0),
		20,
		5.4,
		"LOST: ONE TEDDY, SIX SOCKS, GRANDAD",
		P.paper,
		P.ink.c,
		{
			font = Enum.Font.PermanentMarker,
			turn = 1.5,
		}
	)
	return n
end

-- The net over the pit: a sagging bag with the spare balls. One model: the operation bursts it.
local function net(root: Kit)
	local at = v3(-34, 98, -72)
	local k = root:group("PitNet", at)
	local rng = k.rng
	local solid = k:box(v3(52, 18, 46), v3(0, 0, 0), CLEAR, HIDDEN);
	(k.parent :: Model).PrimaryPart = solid
	local rope: Look = { c = rgb(214, 196, 158), m = M.SmoothPlastic }
	local function sag(x: number, z: number): number
		local r = math.min(1, math.sqrt((x / 33) ^ 2 + (z / 30) ^ 2))
		return -11 + 23 * r ^ 3
	end
	local nx, nz = 7, 6
	local function node(i: number, j: number): Vector3
		local x, z = -33 + i * 66 / nx, -30 + j * 60 / nz
		return v3(x, sag(x, z), z)
	end
	for i = 0, nx do
		for j = 0, nz do
			if j < nz then
				k:rod(node(i, j), node(i, j + 1), 0.42, rope, FINE)
			end
			if i < nx then
				k:rod(node(i, j), node(i + 1, j), 0.42, rope, FINE)
			end
		end
	end
	for _, x in { -33, 33 } do
		for _, z in { -30, 30 } do
			k:rod(v3(x, sag(x, z), z), v3(x * 1.06, 52, z * 1.06), 0.7, rope, FINE)
		end
	end
	for layer = 0, 2 do
		local reach = ({ 17, 24, 20 })[layer + 1]
		local count = ({ 16, 34, 26 })[layer + 1]
		for i = 1, count do
			local a, r = i * 2.39996, reach * math.sqrt(i / count)
			local x, z = math.cos(a) * r * 1.1, math.sin(a) * r
			k:ball(v3(x, sag(x, z) + 4.4 + layer * 5.6 + rng:NextNumber(-0.6, 0.6), z), 3.6, BALLS[rng:NextInteger(1, #BALLS)], FINE)
		end
	end
	sign(k, CFrame.new(20, -4, 30.4) * CFrame.Angles(rad(8), 0, 0), 15, 6, "SPARE BALLS\nDO NOT PULL", P.paper, P.ink.c, { turn = -6 })
end

-- Claw machine at the end of shelf B. Two panes are gone, so is the middle of its roof.
local CLAW = v3(-80, 0, 75)
local function claw(root: Kit)
	local k = root:group("ClawMachine", CLAW)
	local body, trim = Goods.tinned(Kit.shade(P.plum, 1.15)), L.brass
	local h, y0, y1 = 27, 22, 72
	local base = k:span(-h, 0, -h, h, y0, h, body, SOLID);
	(k.parent :: Model).PrimaryPart = base
	k:span(-h - 0.8, 0, -h - 0.8, h + 0.8, 3, h + 0.8, P.ink)
	k:span(-h - 0.8, y0 - 1.6, -h - 0.8, h + 0.8, y0, h + 0.8, trim, FINE)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:span(x * h, y0, z * h, x * (h - 3), y1, z * (h - 3), trim, SOLID)
		end
		-- panes only towards the window and the shelf
		k:span(
			-h + 3,
			y0,
			x * h,
			h - 3,
			y1,
			x * (h - 1),
			{ c = rgb(206, 226, 232), m = M.SmoothPlastic, t = 0.86 },
			{ q = true, shadow = false, name = "Pane" }
		)
		-- crown
		k:span(x * h, y1, -h, x * (h - 9), y1 + 9, h, body, SOLID)
		k:span(-h + 9, y1, x * h, h - 9, y1 + 9, x * (h - 9), body, SOLID)
	end
	-- broken corners left in the frames
	for _, q in { { -26, 25, 20, 0 }, { -26, 69, -20, 180 }, { 26, 69, 19, 180 }, { 26, 25, -19, 0 } } do
		k:wedge(
			v3(0.4, 6, 8),
			CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(rad(q[4]), if q[3] > 0 then 0 else math.pi, 0),
			{ c = rgb(206, 226, 232), m = M.SmoothPlastic, t = 0.6 },
			FINE
		)
	end
	-- marquee all round, bulbs, one side per joke
	for i, words in { "LUCKY DIP", "ALMOST!", "LUCKY DIP", "SO CLOSE" } do
		local cf = CFrame.Angles(0, (i - 1) * math.pi / 2, 0)
		sign(k, cf * CFrame.new(0, 76.8, h + 0.6), 30, 5, words, P.night, rgb(232, 178, 96), { thick = 1, light = 0.5 })
		for j = 0, 7 do
			k:ball(
				(cf * CFrame.new(-24.5 + j * 7, if j % 7 == 0 then 76 else 72.4, h + 1)).Position,
				0.9,
				if (i + j) % 3 == 0 then P.grey else P.glow,
				FINE
			)
		end
	end
	-- the roof hatch hangs from one hinge: searchlight 2 comes through here
	local roof = k:group("ClawRoof", v3(0, y1 + 8.4, 0))
	local lid = roof:box(v3(35, 1, 35), CFrame.new(0, 0.6, 0) * CFrame.Angles(0, rad(3), 0), P.ink, { shadow = false, q = true });
	(roof.parent :: Model).PrimaryPart = lid
	roof:box(v3(33, 0.4, 5), CFrame.new(0, 1.2, 4) * CFrame.Angles(0, rad(3), 0), P.mustard, FINE)
	sign(roof, CFrame.new(0, 1.5, -6) * CFrame.Angles(rad(-90), 0, 0), 16, 5, "DO NOT STAND", P.mustard, P.ink.c, { thick = 0.3 })
	-- the claw itself, holding on to its only prize
	k:bar(v3(-24, 70, -9), v3(24, 70, -9), 2, 1.4, P.tin, FINE)
	k:rod(v3(12, 70, -9), v3(12, 61, -9), 0.5, P.tin, FINE)
	k:cyl(v3(12, 58, -9), 3.4, 3, L.brass)
	for i = 0, 2 do
		local a = i * 2.094
		local d = v3(math.cos(a), 0, math.sin(a))
		k:rod(v3(12, 58.4, -9) + d * 2.4, v3(12, 54, -9) + d * 6, 0.7, P.tin, FINE)
		k:rod(v3(12, 54, -9) + d * 6, v3(12, 49.6, -9) + d * 3, 0.6, P.tin, FINE)
	end
	local meshed = k:sculpt("store", "claw")
	k:egg(v3(3, 6, 3), v3(12, 48.4, -9), P.coral, FINE) -- a sock
	k:egg(v3(3, 2.6, 5), v3(12, 46, -8), P.coral, FINE)
	-- prizes heaped at the bottom, all watching the claw
	Goods.plush(k, CFrame.new(-16, y0, -14) * CFrame.Angles(0, 0.5, 0), 1.1, P.honey, { patch = P.coral })
	Goods.plush(k, CFrame.new(-3, y0, -17) * CFrame.Angles(0, 0.1, 0), 0.9, P.lilac, { ears = "long" })
	Goods.plush(k, CFrame.new(17, y0, -17) * CFrame.Angles(0, -0.6, 0), 0.76, P.mint, { ears = "point", wave = true })
	Goods.duck(k, CFrame.new(-18, y0, 6) * CFrame.Angles(0, 1.4, 0), 0.9)
	Goods.car(k, CFrame.new(16, y0, 14) * CFrame.Angles(0, 0.8, 0.1), 0.8, P.moss, "racer")
	Goods.robot(k, CFrame.new(3, y0 + 2, 18) * CFrame.Angles(rad(-80), 0.6, 0), 0.6, P.teal, P.mustard, 2)
	for i = 0, 13 do
		local a, r = i * 2.4, 5 + i * 1.3
		k:ball(v3(math.cos(a) * r, y0 + 2, math.sin(a) * r), 2.4, BALLS[i % 8 + 1], FINE)
	end
	-- controls, on the side of the boulevard
	local controls = k:mark()
	local desk = k:at(CFrame.new(h, 18, 8) * CFrame.Angles(0, rad(90), 0))
	desk:box(v3(26, 5, 7), CFrame.new(0, -1, 3) * CFrame.Angles(rad(12), 0, 0), P.ink)
	desk:rod(v3(-6, 1, 4), v3(-7, 7, 4.6), 0.6, P.tin, FINE)
	desk:ball(v3(-7, 8, 4.7), 1.7, P.coral, FINE)
	desk:cyl(v3(4, 1, 4), 2, 1, P.mustard, FINE)
	desk:cyl(v3(9, 1.2, 4), 1.2, 0.8, P.mint, FINE)
	if meshed then
		k:strip(controls)
	end
	sign(desk, v3(1, -10.4, 1), 20, 6, "OUT OF ORDER", P.paper, rgb(150, 44, 40), { turn = -4, font = Enum.Font.PermanentMarker })
	local glow = k:box(v3(1, 1, 1), v3(-6, y1 - 6, 6), CLEAR, FINE)
	k:lamp(glow, 48, 2.4, rgb(255, 178, 110))
end

-- Till and wrapping table, one long island in the front corner
local function till(root: Kit)
	local k = root:group("Till", v3(-164, 0, 107))
	k:span(-36, 0, -11, 36, 38, 11, Kit.shade(P.teal, 0.82), SOLID)
	k:span(-37.4, 38, -12.4, 37.4, 40.4, 12.4, L.walnut, SOLID)
	k:span(-37, 0, -11.8, 37, 4, 11.8, L.oakDark)
	for _, z in { -1, 1 } do
		for i = 0, 5 do
			k:span(-34 + i * 11.6, 7, z * 11, -24.6 + i * 11.6, 34, z * 11.7, if i % 2 == 0 then L.oak else L.oakDark, FINE)
		end
	end
	-- the register: brass, big, and it thinks everything costs 3.99
	local r = k:group("Register", CFrame.new(-4, 40.4, 0) * CFrame.Angles(0, rad(-20), 0))
	r:box(v3(17, 7, 14), v3(0, 3.5, 0), L.mahogany, SOLID)
	r:box(v3(15, 8, 8), v3(0, 10, -2), L.brass, SOLID)
	r:wedge(v3(15, 6, 6), v3(0, 10, 5) - v3(0, 0, 0), L.brass)
	for i = 0, 11 do
		r:cyl(
			v3(-5 + i % 4 * 3.3, 10.2 + math.floor(i / 4) * 0.4, 6.4 - math.floor(i / 4) * 1.8),
			1,
			0.8,
			if i == 7 then P.coral else P.paper,
			FINE
		)
	end
	r:box(v3(12, 5, 2), v3(0, 16.4, -3), L.brass, FINE)
	sign(r, v3(0, 16.4, -1.9), 10, 3.6, "3.99", P.ink, rgb(255, 214, 130), { light = 0.3 })
	r:rod(v3(8.5, 6, 0), v3(11, 6, 0), 0.6, L.brass, FINE)
	r:rod(v3(11, 6, 0), v3(11, 11, 0), 0.6, L.brass, FINE)
	r:ball(v3(11, 11.6, 0), 1.4, L.oakDark, FINE)
	r:box(v3(14, 2, 6), v3(0, 2, 8.6), L.mahogany, FINE) -- drawer open: buttons, a biscuit, an IOU
	r:cyl(v3(-3, 3, 9), 1.8, 0.5, P.honey, FINE)
	-- rolls of paper on a rail, one of them running away
	for i, look in { P.coral, P.mint, P.lilac, P.mustard } do
		k:rod(v3(8, 45 + i * 5.4, -7), v3(33, 45 + i * 5.4, -7), 2.2, look)
		k:rod(v3(7, 45 + i * 5.4, -7), v3(34, 45 + i * 5.4, -7), 0.7, P.card, FINE)
	end
	for _, x in { 6.6, 34.4 } do
		k:box(v3(1.2, 30, 3), v3(x, 55, -7), L.oakDark)
	end
	k:box(v3(9, 0.2, 10), v3(30, 40.6, 4), P.coral, FINE)
	k:box(v3(9, 28, 0.2), CFrame.new(30, 27, 12.8) * CFrame.Angles(rad(-3), 0, 0), P.coral, FINE)
	k:box(v3(9, 0.2, 26), CFrame.new(31, 0.4, 25) * CFrame.Angles(0, 0.12, 0), P.coral, FINE)
	k:rod(v3(28.6, 2.2, 39), v3(38, 2.2, 37.6), 2.2, P.coral, FINE)
	-- wrapped by somebody new: a very obvious bicycle bell, giraffe and star
	k:box(v3(9, 9, 9), CFrame.new(-28, 45, 3) * CFrame.Angles(0, 0.4, 0), P.lilac)
	k:box(v3(9.2, 9.2, 1.6), CFrame.new(-28, 45, 3) * CFrame.Angles(0, 0.4, 0), P.mustard, FINE)
	k:egg(v3(5, 2, 2.4), v3(-29.6, 50.4, 3), P.mustard, FINE)
	k:egg(v3(5, 2, 2.4), v3(-26, 50.4, 3), P.mustard, FINE)
	sign(k, CFrame.new(-18, 12, 12.4), 22, 8, "PAY HERE. OR WAVE.", P.paper, P.ink.c, { turn = 2 })
	-- lamp
	k:rod(v3(-20, 40, -8), v3(-20, 60, -8), 0.6, L.brass, FINE)
	k:rod(v3(-20, 60, -8), v3(-13, 65, -4), 0.6, L.brass, FINE)
	k:lathe(v3(-13, 60, -4), { { 5.6, 1.6 }, { 4.4, 1.6 }, { 2.8, 1.6 } }, P.moss, FINE)
	local bulb = k:ball(v3(-13, 60, -4), 1.8, P.glow, { shadow = false, light = true })
	k:lamp(bulb, 50, 1.7)
	-- cardboard Mr Puddlewick greets nobody
	local m = root:group("MrPuddlewick", CFrame.new(-218, 0, 128) * CFrame.Angles(0, rad(35), 0))
	m:box(v3(13, 30, 0.8), v3(0, 15, 0), P.night)
	m:box(v3(3, 22, 0.4), v3(0, 16, 0.6), P.cream, FINE)
	m:rod(v3(0, 36, -0.4), v3(0, 36, 0.4), 7, P.peach)
	m:egg(v3(2.4, 2.8, 1), v3(0, 35.4, 0.7), P.coral, FINE)
	m:egg(v3(5, 1, 0.6), v3(0, 32.6, 0.5), P.choc, FINE)
	m:box(v3(15, 1.6, 0.8), v3(0, 41.6, 0), P.moss, FINE)
	m:box(v3(9, 7, 0.8), v3(0, 45, 0), P.moss, FINE)
	m:hoop(CFrame.new(2.6, 37, 0.7), 1.8, 0.5, 8, L.brass, FINE) -- monocle
	sign(m, v3(0, 11, 0.8), 10, 5, "PLEASE TOUCH EVERYTHING", P.mustard, P.ink.c, { turn = 3 })
end

-- Three seconds after the start: straight through the middle. Not solid, every block its own model.
local function blockTower(root: Kit)
	local k = root:group("BlockTower", v3(46, 0, 30))
	local rng = k.rng
	local rows = { "BAM", "TOY", "WEE", "POP", "HEY", "OOH", "UP", "HI" } -- from the floor up
	local first: BasePart? = nil
	local size = 9.6
	for row = 0, 7 do
		for col = 0, 2 do
			if (row == 7 and col == 0) or (row == 6 and col == 2) then
				continue
			end
			local b = k:group(
				"Block",
				CFrame.new((col - 1) * 10.2 + math.sin(row * 1.7) * 2.2, row * 9.7 + size / 2, rng:NextNumber(-1.4, 1.4))
					* CFrame.Angles(0, rad(rng:NextNumber(-13, 13)), 0)
			)
			local wood = Kit.shade({ c = rgb(176, 136, 92), m = M.Wood }, 0.82 + (row * 3 + col * 5) % 7 * 0.05)
			local core = b:box(Vector3.one * size, Vector3.zero, wood)
			local look = Kit.shade(wood, 0.74)
			local ink = ({ P.coral, P.night, P.teal, P.choc })[(row * 3 + col * 2) % 4 + 1].c
			b:box(v3(size * 0.82, size * 0.82, size * 1.03), Vector3.zero, look, FINE)
			b:box(v3(size * 1.03, size * 0.78, size * 0.78), Vector3.zero, look, FINE)
			sign(
				b,
				v3(0, 0, size * 0.52),
				size * 0.7,
				size * 0.7,
				string.sub(rows[row + 1], if row == 7 then col else col + 1, if row == 7 then col else col + 1),
				Kit.shade(wood, 1.12),
				ink,
				{ thick = 0.1 }
			);
			(b.parent :: Model).PrimaryPart = core
			first = first or core
		end
	end
	(k.parent :: Model).PrimaryPart = first
end

-- What hangs from the ceiling: a paper dragon, kites, aisle boards, lanterns over the wide lane
local function overhead(root: Kit)
	local k = root:group("PaperDragon")
	local last: Vector3? = nil
	for i = 0, 17 do
		local t = i / 17
		local at = v3(-196 + t * 178, 133 + math.sin(i * 0.9) * 4.4, 40 - t * 140 + math.sin(i * 0.62) * 20)
		if last then
			local d = at - last
			k:box(
				v3(9 - t * 4.6, 8 - t * 4, d.Magnitude + 1),
				Kit.along(last, at),
				if i % 3 == 0 then P.mustard else Kit.shade(P.mint, 0.86 + i % 2 * 0.12),
				FINE
			)
			k:wedge(v3(0.6, 4, 5), Kit.along(last, at) * CFrame.new(0, 5.6 - t * 2, 0), P.coral, FINE)
			if i % 4 == 1 then
				k:rod(at, v3(at.X, 150, at.Z), 0.15, P.cream, FINE)
			end
		else
			local head = k:at(CFrame.new(at) * CFrame.Angles(0, rad(150), 0))
			head:box(v3(12, 9, 13), v3(0, 1, 0), P.mint, FINE)
			head:box(v3(9, 4, 8), v3(0, -1, -9), P.mint, FINE)
			head:box(v3(8, 1.6, 7), CFrame.new(0, -4.6, -7) * CFrame.Angles(rad(16), 0, 0), P.coral, FINE)
			for _, s in { -1, 1 } do
				head:ball(v3(s * 4.6, 4.6, -5), 1, L.brass, FINE)
				head:rod(v3(s * 3, 5, 2), v3(s * 7, 10, 7), 0.8, P.mustard, FINE)
				head:rod(v3(s * 3, -1, -12), v3(s * 11, 3, -15), 0.3, P.coral, FINE)
			end
		end
		last = at
	end
	-- three finished models on strings, bare wood and tissue; the fourth string is empty
	for i, q in { { 158, 130, 66, 0.4 }, { 186, 124, -74, -0.7 }, { 66, 134, -96, 1.2 }, { -44, 130, 74, 0 } } do
		if i < 4 then
			Goods.glider(root, CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, q[4], rad(i * 7 - 12)), 1.9, L.oak, Kit.shade(P.cream, 0.72))
		end
		root:rod(v3(q[1], q[2] + 3, q[3]), v3(q[1], 150, q[3]), 0.14, P.ink, FINE)
	end
	-- aisle boards on ropes, none quite level
	for i, q in
		{
			{ -194, 40, "1  CUDDLES", P.pink, 2 },
			{ -126, 44, "2  GRUDGES & ROBOTS", P.mustard, -1.4 },
			{ 132, 38, "3  OLD FRIENDS", P.mint, 1 },
		} :: { { any } }
	do
		local g = root:group("AisleBoard", v3(q[1], 125, q[2]))
		sign(g, v3(0, 0, 0.8), 30, 6, q[3], L.oakDark, rgb(214, 172, 98), { thick = 0.8, turn = q[5], light = 0.7 })
		sign(
			g,
			CFrame.new(0, 0, -0.8) * CFrame.Angles(0, math.pi, 0),
			30,
			6,
			({ "GOODBYE, CUDDLES", "GONE TO LUNCH", "SEE YOU, OLD FRIEND" })[i],
			L.oakDark,
			rgb(214, 172, 98),
			{
				thick = 0.8,
				turn = -q[5],
				light = 0.7,
			}
		)
		g:box(v3(32, 8, 1), CFrame.Angles(0, 0, rad(q[5])), L.brass, FINE)
		for _, s in { -1, 1 } do
			g:rod(v3(s * 13, 4, 0), v3(s * 13, 25, 0), 0.3, L.brass, FINE)
		end
		if i == 1 then
			Goods.mouse(g, v3(-9, 3.8, 0), 1, P.cream)
		end
	end
	-- enamel shop lamps. Closed: two were left on
	for i, q in
		{ { 46, 122, 96 }, { 58, 128, 10 }, { 46, 122, -78 }, { -50, 126, 104 }, { 132, 124, 96 }, { -126, 124, -70 }, { 132, 122, -70 } }
	do
		local g = root:group("ShopLamp", v3(q[1], q[2], q[3]))
		local on = i == 1 or i == 3
		local shade: Look = { c = rgb(52, 74, 66), m = M.Metal, r = 0.1 }
		g:rod(v3(0, 5, 0), v3(0, 150 - q[2], 0), 0.35, P.ink, FINE)
		g:lathe(v3(0, -2, 0), { { 9, 1.6 }, { 7.6, 1.6 }, { 5.4, 1.6 }, { 2.8, 2.4 } }, shade, FINE)
		g:cyl(v3(0, -2.4, 0), 9.4, 0.7, L.brass, FINE)
		local bulb = g:egg(v3(5, 5.6, 5), v3(0, -2.6, 0), if on then P.glow else P.grey, { shadow = false, light = on })
		if on then
			g:lamp(bulb, 60, 2.8, rgb(255, 188, 108))
		end
	end
end

-- Front end of shelf C: this week's wonder, thirty studs of tin
local function endCap(root: Kit)
	local k = root:group("ToyOfTheWeek", v3(96, 0, 58))
	k:cyl(v3(0, 0, 0), 14, 7, Kit.shade(P.plum, 0.9), SOLID)
	k:cyl(v3(0, 7, 0), 13, 1, L.brass, SOLID)
	for i = 0, 9 do
		local a = i * math.pi / 5
		k:ball(v3(math.cos(a) * 14, 5, math.sin(a) * 14), 0.9, P.glow, FINE)
	end
	k:box(v3(16, 36, 12), v3(0, 26, 0), CLEAR, HIDDEN)
	Goods.robot(k, CFrame.new(0, 8, 0) * CFrame.Angles(0, rad(-28), 0), 2.05, P.teal, P.coral, 1)
	Goods.key(k, CFrame.new(-6, 24, -4) * CFrame.Angles(0, rad(150), 0), 2.6)
	sign(k, CFrame.new(-9.4, 4, 10.6) * CFrame.Angles(0, rad(-28), 0), 13, 4.4, "BOLT, 7¾. LIKES TOAST.", P.paper, P.ink.c, { turn = 2 })
	-- shelf A's front end: umbrellas nobody bought because it never rains in here
	local u = root:group("Umbrellas", v3(-160, 0, 53))
	u:cyl(v3(0, 0, 0), 6, 14, P.tin, SOLID)
	for i, look in { P.mustard, P.coral, P.teal, P.lilac } do
		local a = i * 1.6
		u:rod(v3(math.cos(a) * 2, 2, math.sin(a) * 2), v3(math.cos(a) * 5, 26 + i, math.sin(a) * 4), 1.4, look, FINE)
		u:ball(v3(math.cos(a) * 5, 27 + i, math.sin(a) * 4), 1.7, L.oak, FINE)
	end
	sign(u, v3(0, 8, 6), 10, 5, "SAVING THESE FOR A DRY DAY", P.paper, P.ink.c, { turn = -3 })
end

function Plaza.build(root: Kit)
	helter(root)
	pit(root)
	net(root)
	claw(root)
	till(root)
	blockTower(root)
	overhead(root)
	endCap(root)
end

return Plaza
