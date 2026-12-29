--!strict
-- The great hall: grand stair, balcony, south gallery, armillary sphere, mammoth, ammonite, dodo, show cases, lamps.
local Layout = require(game:GetService("ReplicatedStorage").Shared.Maps.Museum)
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
local CARPET: Look = { c = rgb(44, 78, 66), m = Enum.Material.Carpet }

local CLOTH = flat(58, 40, 30)

local Hall = {}

local function stairs(root: Kit)
	local k = root:group("GrandStair")
	for i = 1, 16 do
		local z = -46 - (i - 1) * 2.5
		k:span(-28, (i - 1) * 2, -87, 28, i * 2, z, if i % 2 == 0 then P.stoneLight else P.stone, SOLID)
		k:span(-17, i * 2, z - 2.5, 17, i * 2 + 0.16, z + 0.15, CARPET, FLAT)
		k:span(-17, i * 2 - 2, z, 17, i * 2 + 0.16, z + 0.18, Kit.shade(CARPET, 0.88), FLAT)
		k:rod(v3(-18, i * 2 - 1.7, z + 0.3), v3(18, i * 2 - 1.7, z + 0.3), 0.2, P.brass, FLAT)
	end
	k:span(-40, 0, -125, 40, 32, -86, P.stone, SOLID)
	k:span(-41, 30, -126, 41, 32.3, -85.6, P.stoneLight, FLAT)
	k:span(-17, 32.3, -125, 17, 32.5, -85.6, CARPET, FLAT)
	-- a very small door in the side, for very small staff
	local face = k:at(CFrame.new(34, 0, -86))
	face:span(-2.4, 0, 0, 2.4, 7, 0.5, L.oakDark, FLAT)
	face:span(-3, 7, 0, 3, 7.8, 0.8, P.stoneLight, FLAT)
	face:ball(v3(1.5, 3.4, 0.7), 0.35, P.brass)
	Bits.board(face, v3(0, 9.6, 0.5), 5, 1.3, "MICE ONLY")
	for _, s in { -1, 1 } do
		-- cheeks with a slope of stone and a newel lamp
		k:bar(v3(s * 30.5, 1.6, -44), v3(s * 30.5, 35, -87), 5, 6, P.stoneLight, SOLID)
		k:span(s * 28, 0, -87, s * 33, 16, -66, P.stone, SOLID)
		k:span(s * 28, 0, -66, s * 33, 7, -52, P.stone, QUIET)
		k:box(v3(7, 15, 7), v3(s * 33, 7.5, -42), P.stoneLight, SOLID)
		k:box(v3(8.4, 1.6, 8.4), v3(s * 33, 15.6, -42), P.stoneDark, FLAT)
		-- side flights, up to the balcony
		for i = 1, 14 do
			local x = 40 + (i - 1) * 2
			k:span(s * x, 32 + (i - 1) * 2 - 7, -125, s * (x + 2.05), 32 + i * 2, -97, if i % 2 == 0 then P.stoneLight else P.stone, QUIET)
			k:span(s * x, 32 + i * 2, -121, s * (x + 2.05), 32.16 + i * 2, -101, CARPET, FLAT)
		end
		local a, b = v3(s * 40, 42, -96.4), v3(s * 68, 70, -96.4)
		k:bar(a, b, 2.4, 1.2, L.mahogany, FLAT)
		for i = 0, 6 do
			local p = a:Lerp(b, i / 6)
			k:cyl(p - v3(0, 9.6, 0), if i % 6 == 0 then 1.4 else 0.6, 9.6, P.stoneLight, FLAT)
		end
		k:bar(a - v3(0, 14, 0), b - v3(0, 14, 0), 1.6, 5, P.stoneLight, FLAT)
	end
end

local function balcony(root: Kit)
	local k = root:group("Balcony")
	for _, s in { -1, 1 } do
		k:span(s * 66, 55, -125, s * 160, 60, -87, P.stone, SOLID)
		k:span(s * 128, 55, -87, s * 160, 60, -46, P.stone, SOLID)
		k:span(s * 66, 53.6, -88.4, s * 127, 55.6, -86.6, P.bronze, FLAT)
		k:span(s * 126.6, 53.6, -88.4, s * 128.4, 55.6, -45.6, P.bronze, FLAT)
		k:span(s * 66, 60, -122, s * 158, 60.16, -91, L.oakDark, FLAT)
		k:span(s * 131, 60, -91, s * 158, 60.16, -49, L.oakDark, FLAT)
		-- boards seen from below
		for i = 0, 4 do
			k:span(s * (74 + i * 18), 54, -124, s * (76 + i * 18), 55, -88, P.stoneDark, FLAT)
		end
		Bits.balustrade(k, v3(s * 69, 60, -88.4), v3(s * 128, 60, -88.4), 4.9)
		Bits.balustrade(k, v3(s * 129.4, 60, -84), v3(s * 129.4, 60, -47.4), 4.9)
		k:span(s * 129, 60, -48.6, s * 160, 70, -46.4, P.stoneLight, QUIET)
		for i, p in { v3(72, 0, -90), v3(104, 0, -90), v3(131, 0, -90) } do
			Bits.column(k, v3(p.X * s, 0, p.Z), 3.6, 55, 3 + i % 2)
		end
		Bits.column(k, v3(s * 130, 0, -49), 3.4, 55, 4)
	end
	-- south gallery: planes start here
	local g = root:group("SouthGallery")
	g:span(-58, 45, 105, 58, 50, 125, P.stone, SOLID)
	g:span(-58, 43.6, 103.8, 58, 45.6, 105.4, P.bronze, FLAT)
	g:span(-56, 50, 107, 56, 50.16, 123, CARPET, FLAT)
	Bits.balustrade(g, v3(-57, 50, 106.4), v3(57, 50, 106.4), 5.2)
	for _, x in { -52, -20, 20, 52 } do
		Bits.column(g, v3(x, 0, 109), 2.7, 45, 3)
	end
	for i = -3, 3 do -- brass lines in the boards: from here one can start
		g:box(v3(0.8, 0.1, 9), v3(i * 14, 50.2, 114), P.brass, FLAT)
	end
	Bits.board(g, CFrame.new(0, 39.4, 104.8) * CFrame.Angles(0, math.pi, 0), 34, 3, "PLEASE DO NOT FEED THE DINOSAUR")
end

-- Front doors, shut for the night; the guard has left his things.
local function frontDoor(root: Kit)
	local k = Bits.facing(root:group("FrontDoors"), v3(0, 0, 125), -Vector3.zAxis)
	for _, s in { -1, 1 } do
		k:span(s * 0.3, 0, 0, s * 17, 40, 1.6, L.mahogany, FLAT)
		for _, y in { 3, 21 } do
			k:span(s * 3, y, 1.6, s * 14.4, y + 15, 2.2, Kit.shade(L.mahogany, 1.16), FLAT)
			k:span(s * 5, y + 2, 2.2, s * 12.4, y + 13, 2.7, if y == 21 then P.velvet else Kit.shade(L.mahogany, 0.92), FLAT)
		end
		k:rod(v3(s * 2, 14, 3.4), v3(s * 2, 25, 3.4), 0.6, P.brass, FLAT)
		k:span(s * 17, 0, 0, s * 22, 44, 3, P.stoneLight, FLAT)
	end
	k:span(-22, 40, 0, 22, 44, 3.4, P.stoneLight, FLAT)
	local tag = k:at(CFrame.new(1, 30, 3.4) * CFrame.Angles(0, 0, rad(-7)))
	tag:rod(v3(-5, 2, 0), v3(0, 7, 0), 0.15, L.cream, FLAT)
	tag:rod(v3(5, 2, 0), v3(0, 7, 0), 0.15, L.cream, FLAT)
	Bits.sign(tag, v3(0, 0, 0), 12, 5, "CLOSED", P.card, P.ink.c)
	-- chair, cap, torch
	local g = root:group("NightGuard", CFrame.new(33, 0, 120.5) * CFrame.Angles(0, rad(200), 0))
	for _, x in { -3, 3 } do
		for _, z in { -2.6, 2.6 } do
			g:rod(v3(x, 0, z), v3(x * 0.9, 8, z * 0.9), 0.5, L.oakDark)
		end
		g:rod(v3(x * 0.9, 8, -2.4), v3(x * 0.9, 18, -3.4), 0.5, L.oakDark)
	end
	g:span(-4, 8, -3.2, 4, 9, 3.2, L.leather)
	g:box(v3(7, 5, 0.8), CFrame.new(0, 15.4, -3.2) * CFrame.Angles(-0.1, 0, 0), L.oakDark)
	g:cyl(v3(0.6, 9, 0.4), 2.6, 1.6, L.navy)
	g:cyl(v3(0.6, 10.6, 0.2), 3, 0.9, L.navy)
	g:box(v3(4, 0.4, 2), v3(0.6, 9.2, 3), L.enamel)
	g:rod(v3(7, 0.9, -1), v3(10, 0.9, 3), 0.9, L.enamel)
end

-- The heavens as the old masters drew them: a bronze armillary sphere on a marble drum, in front of the great window.
local function sphere(root: Kit)
	local k = root:group("ArmillarySphere", v3(0, 32.4, -108))
	k:cyl(v3(0, 0, 0), 11, 2, P.stoneDark, SOLID)
	k:cyl(v3(0, 2, 0), 9, 7, P.marbleGreen, SOLID)
	k:cyl(v3(0, 9, 0), 10, 1, P.brass, FLAT)
	Bits.board(k, v3(0, 5.6, 9.3), 8, 2.2, "THE HEAVENS, 1794")
	k:lathe(v3(0, 10, 0), { { 4, 1 }, { 2.4, 1 }, { 1.4, 2 }, { 2, 0.6 } }, P.bronze, FLAT)
	local g = k:at(CFrame.new(0, 26, 0) * CFrame.Angles(0, 0.5, 0) * CFrame.Angles(0, 0, 0.41))
	for i = 0, 3 do -- four arms carry the outer ring
		local a = i * math.pi / 2
		k:rod(v3(0, 13.4, 0), v3(math.sin(a) * 9, 17, math.cos(a) * 9), 0.7, P.bronze, FLAT)
	end
	g:hoop(CFrame.identity, 12.6, 1.1, 20, P.bronze, FLAT)
	g:hoop(CFrame.Angles(0, math.pi / 2, 0), 11.8, 0.8, 20, P.brass, FLAT)
	g:hoop(CFrame.Angles(math.pi / 2, 0, 0), 12.2, 1.4, 20, P.brass, FLAT)
	g:hoop(CFrame.Angles(math.pi / 2 - 0.41, 0, 0), 10.8, 1.2, 18, P.bronze, FLAT)
	for _, y in { -7.4, 7.4 } do
		g:hoop(CFrame.new(0, y, 0) * CFrame.Angles(math.pi / 2, 0, 0), 9.2, 0.6, 14, P.brass, FLAT)
	end
	g:rod(v3(0, -14, 0), v3(0, 14, 0), 0.45, P.brass, FLAT)
	g:ball(v3(0, 0, 0), 4, { c = rgb(74, 96, 112), m = Enum.Material.Marble, r = 0.1 }, QUIET)
	for _, y in { -14, 14 } do
		g:ball(v3(0, y, 0), 0.9, P.brass, FLAT)
	end
	Bits.spot(root, v3(20, 88, -92), v3(0, 56, -108), 3, 62)
end

-- Where General Crumbs makes his speeches: a stone pulpit in front of the great window.
local function pulpit(root: Kit)
	local k = root:group("Pulpit", v3(0, 0, -109))
	k:lathe(v3(0, 70, 0), { { 2, 2 }, { 4, 2 }, { 6.6, 2 }, { 9, 2.4 } }, P.stone, FLAT)
	k:cyl(v3(0, 78.4, 0), 10, 5, P.marbleGreen, SOLID)
	k:cyl(v3(0, 83, 0), 10.8, 1.2, P.bronze, FLAT)
	k:span(-5, 70, -16, 5, 78, 0, P.stone, FLAT)
	for i = 2, 7 do -- none behind the flag
		local a = rad(i * 40)
		k:egg(v3(2, 3.4, 1), CFrame.new(math.sin(a) * 10, 80.8, math.cos(a) * 10) * CFrame.Angles(0, a, 0), P.band, FLAT)
	end
	-- his colours: a brown blanket, wider than tall, torn along the foot, with the biscuit off his hat. Same as on Fort Crumbs
	local f = k:at(v3(0, 74.4, 11.2))
	f:rod(v3(-10.4, 5.6, 0), v3(10.4, 5.6, 0), 0.45, P.brass, FLAT)
	for i, drop in { 9.6, 11.4, 10.2, 11.8, 10 } do
		local fold = i % 2
		local cloth = Kit.shade(CLOTH, 0.94 + fold * 0.1)
		f:box(
			v3(4.1, drop, 0.4),
			CFrame.new((i - 3) * 3.8, 5.4 - drop / 2, fold * 0.25) * CFrame.Angles(0, rad(fold * 6 - 3), 0),
			cloth,
			FLAT
		)
		if fold == 0 then
			f:box(v3(2.4, 2.4, 0.3), CFrame.new((i - 3) * 3.8 + 0.5, 5.4 - drop, 0) * CFrame.Angles(0, 0, rad(40 + i * 5)), cloth, FLAT)
		end
	end
	local dough = flat(196, 122, 52)
	f:rod(v3(-0.1, 0, 0.4), v3(-0.1, 0, 0.9), 3.1, dough, FLAT)
	for q = 1, 5 do -- a wavy edge, open top right: the bite
		local a = rad(42 + q * 54)
		f:rod(v3(math.cos(a) * 3, math.sin(a) * 3, 0.4), v3(math.cos(a) * 3, math.sin(a) * 3, 0.84), 1.5, dough, FLAT)
	end
	for _, e in { -1, 1 } do
		f:box(v3(1.3, 1.7, 0.4), CFrame.new(e * 1.2 - 0.3, 0.7, 0.9) * CFrame.Angles(0, 0, rad(e * 16)), flat(104, 60, 30), FLAT)
	end
	f:box(v3(2.4, 0.5, 0.4), v3(-0.3, -1.5, 0.9), flat(104, 60, 30), FLAT)
end

local function lamps(root: Kit)
	for i, at in Layout.Op.lamps do
		local s = if i >= 11 then 1.3 elseif i <= 2 then 1 else 1.1
		local g = Bits.lantern(root, "HallLamp" .. i, at, s, if i >= 11 then 1.1 else 0.8)
		g.parent:SetAttribute("Dark", i)
		if i <= 2 then
			g:rod(v3(0, 4, 0), v3(0, 4, 4), 0.5, P.brass)
		elseif i <= 6 then
			local w = if at.X < 0 then -1 else 1
			g:rod(v3(0, -4.4, 0), v3(w * 5, -8, 0), 0.6, P.brass)
			g:rod(v3(0, -4.4, 0), v3(w * 5, -3, 0), 0.5, P.brass)
			g:box(v3(1, 9, 4), v3(w * 4.8, -5, 0), P.stoneDark)
		elseif i <= 8 then
			g:rod(v3(0, -4.4, 0), v3(0, -6, -5), 0.6, P.brass)
		elseif i <= 10 then
			g:cyl(v3(0, -16, 0), 1.4, 11.6, P.brass)
		else
			g:cyl(v3(0, -6, 0), 1.6, 1.4, P.brass)
		end
	end
end

-- Woolly mammoth, full mount: hump, sloping back, three layers of coat, tusks that nearly meet. The alarm box hangs over his
-- shoulder on an iron arm (Operation).
local function mammoth(root: Kit)
	local k = root:group("Mammoth", v3(-143, 0, -14))
	local furs = { flat(88, 62, 46), flat(78, 54, 42), flat(98, 70, 52), flat(82, 58, 44) }
	k:box(v3(30, 1.6, 56), v3(0, 0.8, 4), P.marbleGreen, QUIET)
	k:box(v3(28, 0.4, 54), v3(0, 1.7, 4), { c = rgb(124, 116, 100), m = Enum.Material.Ground }, FLAT)
	k:box(v3(30.6, 0.5, 56.6), v3(0, 1.3, 4), P.brass, FLAT)
	local mid, half = v3(0, 27, -3), v3(10, 11.4, 18)
	k:egg(half * 2, CFrame.new(mid) * CFrame.Angles(-0.12, 0, 0), furs[2])
	k:egg(v3(17, 18, 18), v3(0, 33, 7), furs[2]) -- the hump
	k:egg(v3(17, 19, 15), v3(0, 25, -13), furs[2])
	k:box(v3(15, 18, 30), v3(0, 27, -3), Bits.CLEAR, QUIET)
	-- the coat: locks lie like tiles, the lowest hang free
	local rng = k.rng
	local function lock(p: Vector3, d: Vector3, len: number, wide: number)
		k:egg(v3(wide, wide * 0.3, len), Kit.along(p, p + d.Unit * len), furs[rng:NextInteger(1, 4)], FLAT)
	end
	for _, s in { -1, 1 } do
		for row, deg in { 28, 58, 88, 116 } do
			for i = 0, 9 do
				local z = -15 + i * 3.4 + row % 2 * 1.7
				local w = math.sqrt(math.max(0.1, 1 - (z / 20) ^ 2))
				local lift = if z > 2 then 4 else 0
				local a = rad(deg)
				local p = v3(
					s * (half.X + 0.3) * math.sin(a) * w,
					mid.Y + lift * math.cos(a / 2) + z * 0.1 + (half.Y + 0.3) * math.cos(a) * w,
					mid.Z + z
				)
				local d = if row >= 3 then v3(s * 0.04, -1, -0.1) else v3(s * math.cos(a) * 1.02, -math.sin(a), -0.1)
				lock(p, d, ({ 9, 11, 13, 14 })[row] + rng:NextNumber(-1.4, 1.4), 3.5)
			end
		end
		for _, z in { -13, 9 } do
			k:cyl(v3(s * 6.4, 1.6, z), 3.1, 16, furs[2], SOLID)
			k:cyl(v3(s * 6.4, 1.6, z), 3.7, 2, furs[2], FLAT)
			for t = 0, 4 do
				local a = t * math.pi * 2 / 5
				lock(v3(s * 6.4 + math.cos(a) * 3, 13, z + math.sin(a) * 3), v3(0, -1, 0), 9, 3.8)
			end
			for t = -1, 1 do
				k:egg(v3(1.5, 1.4, 0.8), v3(s * 6.4 + t * 1.8, 2.5, z + 3.5), flat(116, 104, 88), FLAT)
			end
		end
	end
	k:rod(v3(0, 29, -20), v3(0, 19, -22.6), 0.7, furs[2], FLAT)
	lock(v3(0, 20, -22.4), v3(0, -1, -0.1), 7, 2.6)
	local h = k:at(CFrame.new(0, 36, 20) * CFrame.Angles(0.1, 0, 0))
	h:egg(v3(13.4, 18, 14), v3(0, 0, 0), furs[2])
	h:egg(v3(10, 9, 9), v3(0, 7, -1), furs[2]) -- high crown
	h:egg(v3(8.4, 12, 7), v3(0, -4, 5), furs[1], FLAT)
	h:box(v3(11, 14, 11), v3(0, 0, 0), Bits.CLEAR, QUIET)
	for _, s in { -1, 1 } do
		h:egg(v3(1.6, 7, 6), CFrame.new(s * 7, 0.6, -2.6) * CFrame.Angles(0, s * 0.5, s * 0.2), furs[1], FLAT)
		h:ball(v3(s * 5.4, 0.6, 4.6), 0.62, flat(26, 20, 18, 0.24), FLAT) -- glass, small and dark
		h:egg(v3(2.6, 1, 2.6), CFrame.new(s * 5.2, 1.9, 4.6) * CFrame.Angles(0, 0, s * -0.3), furs[1], FLAT)
		local last = v3(s * 3.4, -8, 6.4)
		for i = 1, 11 do -- tusks: out, down, and round until they nearly cross
			local t = i / 11
			local p = v3(
				s * (3.4 + 7.2 * math.sin(math.pi * t * 0.94) - 2 * t ^ 3),
				-8 - 10 * math.sin(math.pi * t * 0.8) + 9 * t ^ 2.4,
				6.4 + 24 * math.sin(math.pi * 0.56 * t)
			)
			local r = 1.5 * (1 - t * 0.66)
			h:rod(last, p, r, flat(196, 178, 142, 0.05), if i < 8 then nil else FLAT)
			h:ball(p, r * 0.99, flat(190, 170, 132, 0.05), FLAT)
			last = p
		end
	end
	for i = 0, 6 do -- the mop on his brow
		h:egg(
			v3(2.6, 1.3, 8),
			CFrame.new(-4.2 + i * 1.4, 7 - math.abs(i - 3) * 0.7, 5.4) * CFrame.Angles(-1.05, (i - 3) * 0.14, 0),
			furs[i % 4 + 1],
			FLAT
		)
	end
	for _, s in { -1, 1 } do -- long hair over cheek and jaw
		for i = 0, 7 do
			local up, z = 7 - (i % 4) * 3.6, (if i < 4 then -3.4 else 1.6) + (i % 2) * 0.8
			h:egg(
				v3(1.1, 7.2, 3.6),
				CFrame.new(s * (6.5 - math.abs(up) * 0.1), up - 2, z) * CFrame.Angles(-0.12, s * 0.2, s * 0.09),
				furs[(i + 1) % 4 + 1],
				FLAT
			)
		end
	end
	for i = 0, 5 do -- and over the crown, combed back
		local x = -3.5 + (i % 3) * 3.5
		local back = if i < 3 then 0 else -4
		h:egg(
			v3(4, 1.4, 8),
			CFrame.new(x, 11.4 - math.abs(x) * 0.32 + back * 0.35, back) * CFrame.Angles(if i < 3 then -0.15 else 0.6, 0, -x * 0.13),
			furs[(i * 3) % 4 + 1],
			FLAT
		)
	end
	local trunk = v3(0, -7, 8)
	for i = 1, 9 do
		local t = i / 9
		local p = v3(0.8 * math.sin(t * 4), -7 - 21 * t, 8 + 3.6 * math.sin(t * 3) + 5 * t ^ 5)
		local r = 2.7 - t * 1.5
		h:rod(trunk, p, r, furs[if i % 2 == 0 then 1 else 2], FLAT)
		h:ball(p, r, furs[1], FLAT)
		trunk = p
	end
	Bits.plaque(k, CFrame.new(18, 0, 33) * CFrame.Angles(0, 0.7, 0), 11, "WOOLLY MAMMOTH\nSIBERIA, 21,000 YEARS")
	Bits.spot(root, v3(-118, 74, 22), v3(-143, 32, -6), 3.4, 58)
end

-- The ring of a giant ammonite: only the outer whorl was found. Ribbed stone, and mother-of-pearl where the shell has kept.
local function ammonite(root: Kit)
	local k = root:group("Ammonite", v3(-74, 86, 60)) -- local z looks at the south gallery
	local rib: Look, valley: Look =
		{ c = rgb(134, 122, 104), m = Enum.Material.Limestone }, { c = rgb(112, 101, 86), m = Enum.Material.Limestone }
	local pearl = { flat(150, 170, 162, 0.2), flat(172, 152, 156, 0.2), flat(142, 158, 174, 0.2), flat(178, 170, 148, 0.2) }
	local n = 76
	local function at(t: number): (Vector3, number)
		local r = 2.4 + 5.2 * t ^ 1.3
		local a = rad(-62 - t * 330)
		return v3(math.cos(a) * (13 + r), math.sin(a) * (13 + r), 0), r
	end
	for i = 0, n - 1 do
		local t = i / n
		local a, r = at(t)
		local b = at((i + 1) / n)
		local d = (b - a).Unit
		local kept = (t > 0.3 and t < 0.44) or (t > 0.66 and t < 0.78)
		local up = i % 2 == 0
		local look = if kept then pearl[i // 3 % 4 + 1] elseif up then Kit.shade(rib, 0.92 + i * 7 % 5 * 0.04) else valley
		k:rod(a - d * 0.35, b + d * 0.35, r * (if up then 1 else 0.945), look, if i % 6 == 0 then nil else FLAT)
		if i % 4 == 0 then
			k:ball(a * (1 + r * 0.98 / a.Magnitude), 0.35 + r * 0.07, rib, FLAT) -- knots along the keel
		end
		if i % 5 == 0 then
			k:ball(a, r * 0.86, Bits.CLEAR, QUIET)
		end
	end
	-- the whorl before it, thin as an arm, still sits in the groove; the heart of the shell is gone
	local last = v3(math.cos(rad(-62)) * 12, math.sin(rad(-62)) * 12, 0)
	for i = 1, 17 do
		local t = i / 17
		local a = rad(-62 + t * 290)
		local r = 1.75 - t * 0.9
		local p = v3(math.cos(a), math.sin(a), 0) * (13.4 - r - t * 0.6)
		k:rod(last, p, r, if i % 2 == 0 then rib else valley, FLAT)
		last = p
	end
	-- the mouth: a flared lip, pearl inside, dark beyond
	local e, r = at(1)
	local d = (e - at(0.98)).Unit
	k:rod(e - d * 0.6, e + d * 1.4, r * 1.05, rib, FLAT)
	k:rod(e + d * 1.4, e + d * 1.6, r * 0.94, pearl[1], FLAT)
	k:rod(e + d * 1.6, e + d * 1.75, r * 0.76, pearl[3], FLAT)
	k:rod(e + d * 1.75, e + d * 1.85, r * 0.6, P.ink, FLAT)
	-- iron cradle and cables
	for _, x in { -12, 12 } do
		k:hoop(
			CFrame.new(x * 1.32, 14, 0) * CFrame.Angles(0, 0, math.atan2(14, x * 1.32)) * CFrame.Angles(math.pi / 2, 0, 0),
			7.4,
			0.5,
			12,
			P.iron,
			FLAT
		)
		k:rod(v3(x * 1.32, 21, 0), v3(x * 1.32, 40, 0), 0.25, L.steel, FLAT)
	end
	Bits.board(k, v3(0, -29.4, 0.4), 22, 2.6, "AMMONITE   400 MILLION YEARS")
	for _, x in { -10, 10 } do
		k:rod(v3(x, -28, 0), v3(x * 0.9, -20, 0), 0.14, L.steel, FLAT)
	end
	Bits.spot(root, v3(-50, 122, 96), v3(-76, 84, 60), 3.4, 60)
end

-- The dodo, stuffed with great care in 1851. Somebody let him sit down.
local function dodo(root: Kit)
	local k = root:group("Dodo", CFrame.new(126, 0, 98) * CFrame.Angles(0, rad(-120), 0))
	k:cyl(v3(0, 0, 0), 15, 1.6, P.marbleGreen, QUIET)
	k:cyl(v3(0, 1.1, 0), 15.2, 0.4, P.brass, FLAT)
	k:cyl(v3(0, 1.6, 0), 14, 0.2, P.sand, FLAT)
	for _, x in { -5, 5 } do
		k:rod(v3(x, 2, -8), v3(x, 14, 5), 0.42, L.oakDark, FLAT)
		k:rod(v3(x, 2, 6), v3(x, 17, -8), 0.42, L.oakDark, FLAT)
	end
	k:rod(v3(-5, 16.6, -7.8), v3(5, 16.6, -7.8), 0.42, L.oakDark, FLAT)
	for i = 0, 6 do -- green and cream canvas, sagging
		local x = -4.2 + i * 1.4
		local look = if i % 2 == 0 then P.hanging else flat(186, 178, 156)
		k:bar(v3(x, 16.4, -7.6), v3(x, 7.4, -3), 1.42, 0.25, look, FLAT)
		k:bar(v3(x, 7.4, -3), v3(x, 7, 1), 1.42, 0.25, look, FLAT)
		k:bar(v3(x, 7, 1), v3(x, 12.4, 4), 1.42, 0.25, look, FLAT)
	end
	local greys = { flat(96, 98, 104), flat(112, 112, 116), flat(82, 84, 92) }
	local horn, horn2, skin = flat(138, 124, 92, 0.05), flat(70, 58, 48, 0.08), flat(152, 140, 124)
	k:box(v3(9, 12, 9), v3(0, 13, 0), Bits.CLEAR, QUIET)
	k:egg(v3(11, 12, 13), CFrame.new(0, 12.6, -0.6) * CFrame.Angles(-0.5, 0, 0), greys[1])
	for row = 0, 4 do -- feathers, tile over tile
		for i = -2, 2 do
			local a = i * 0.52
			local y = 17 - row * 2.1
			local r = 5.3 + math.sin((row + 1) * 0.6) * 0.7
			k:egg(
				v3(2.9, 3.8, 0.9),
				CFrame.new(math.sin(a) * r, y - 0.6, -0.2 + math.cos(a) * r + row * 0.2)
					* CFrame.Angles(0, a, 0)
					* CFrame.Angles(0.25, 0, 0),
				greys[(row + i + 4) % 3 + 1],
				FLAT
			)
		end
	end
	k:rod(v3(0, 16, 1), v3(0, 21, 2.4), 2.3, greys[1], FLAT)
	k:rod(v3(0, 20, 2), v3(0, 23.6, 3), 1.9, greys[2], FLAT)
	k:egg(v3(5.4, 5.6, 6.4), v3(0, 25, 3.6), greys[2])
	k:egg(v3(4.6, 4.4, 5), v3(0, 24.6, 5.4), skin, FLAT) -- bare face
	k:egg(v3(2.5, 2.7, 7), CFrame.new(0, 23.9, 9.6) * CFrame.Angles(0.1, 0, 0), horn, FLAT)
	k:egg(v3(2.1, 1.3, 6), v3(0, 22.6, 8.8), horn2, FLAT)
	k:egg(v3(2.3, 4.2, 2.4), CFrame.new(0, 22.4, 12.4) * CFrame.Angles(0.35, 0, 0), horn2, FLAT)
	for _, s in { -1, 1 } do
		k:ball(v3(s * 2.1, 25.4, 5.8), 0.42, flat(24, 18, 16, 0.24), FLAT)
		k:rod(v3(s * 1.1, 24.4, 10.6), v3(s * 1.24, 24.4, 11), 0.2, P.ink, FLAT)
		for i = 0, 3 do
			k:egg(
				v3(0.9, 5.6 - i * 0.6, 2),
				CFrame.new(s * (5.7 + i * 0.1), 12.6 - i * 0.8, -0.8 - i * 1.1) * CFrame.Angles(-0.6, 0, s * 0.2),
				greys[i % 3 + 1],
				FLAT
			)
		end
		k:rod(v3(s * 2.8, 8, 3.4), v3(s * 3, 9.4, 8), 1, horn, FLAT)
		k:rod(v3(s * 3, 9.4, 8), v3(s * 3.1, 4.6, 10), 0.8, horn, FLAT)
		for t = -1, 1 do
			k:rod(v3(s * 3.1, 4.6, 10), v3(s * 3.1 + t * 1.3, 4, 12.8), 0.45, horn, FLAT)
			k:rod(v3(s * 3.1 + t * 1.3, 4, 12.8), v3(s * 3.1 + t * 1.4, 3.3, 13.6), 0.3, horn2, FLAT)
		end
	end
	for i = -2, 2 do -- the curled plume
		k:egg(v3(1.2, 4.4, 1.4), CFrame.new(i * 0.9, 17.4, -7.4) * CFrame.Angles(-0.6, 0, i * -0.35), flat(176, 172, 162), FLAT)
	end
	Bits.plaque(k, CFrame.new(9, 0, 15) * CFrame.Angles(0, 0.3, 0), 11, "DODO\nRESTING SINCE 1662")
	Bits.spot(root, v3(100, 56, 84), v3(126, 16, 98), 2.4, 56)
end

-- Show cases, each with one honest mistake ------------------------------------------------------------------------
local function pins(k: Kit, x: number, y: number, z: number, wing: Look)
	for _, s in { -1, 1 } do
		k:egg(v3(3.6, 3, 0.4), CFrame.new(x + s * 1.9, y + 0.9, z) * CFrame.Angles(0, s * 0.4, s * 0.5), wing, FLAT)
		k:egg(v3(2.6, 2.2, 0.4), CFrame.new(x + s * 1.5, y - 1.2, z) * CFrame.Angles(0, s * 0.4, s * -0.4), Kit.shade(wing, 0.82), FLAT)
	end
	k:egg(v3(0.7, 3.6, 0.7), v3(x, y, z + 0.3), P.ink, FLAT)
end
local function cases(root: Kit)
	Bits.case(root, "FlyingCase", CFrame.new(-140, 0, 108) * CFrame.Angles(0, rad(125), 0), 26, 20, 12, 12, "LEPIDOPTERA", function(k)
		k:span(-12, 0, -4.6, 12, 19, -4.2, flat(52, 64, 62), FLAT)
		local wings =
			{ flat(168, 104, 52), flat(66, 104, 128), flat(150, 138, 108), flat(128, 62, 52), flat(92, 118, 88), flat(176, 146, 78) }
		for row = 0, 1 do
			for i = 0, 3 do
				pins(k, -8.4 + i * 5.6, 13.8 - row * 7.6, -3.6, wings[(row * 2 + i) % 6 + 1])
			end
		end
	end)
	Bits.case(root, "EggCase", CFrame.new(150, 0, -2) * CFrame.Angles(0, rad(-90), 0), 26, 15, 12, 10, "NEST, LATE CRETACEOUS", function(k)
		k:egg(v3(24, 2.6, 10), v3(0, 0.4, 0), flat(112, 90, 66))
		for i = 0, 6 do
			local a = i * 0.9
			k:egg(
				v3(3.4, 5.4, 3.4),
				CFrame.new(math.cos(a) * 6, 2.4, math.sin(a) * 2.4) * CFrame.Angles(1.1, a, 0.3),
				flat(150 + i % 3 * 10, 138 + i % 3 * 8, 116),
				FLAT
			)
		end
		k:egg(v3(5, 4, 2), v3(-8.4, 10, -4), P.card, FLAT)
	end)
	Bits.case(root, "CrystalCase", CFrame.new(88, 0, -119), 24, 13, 9, 9, "AMETHYST", function(k)
		k:egg(v3(17, 7, 7.4), v3(0, 1, 0), flat(84, 78, 80))
		local rng = k.rng
		for i = 1, 22 do
			local a, x = i * 2.4, rng:NextNumber(-6.6, 6.6)
			local p = v3(x, 2.6, math.sin(a) * 2)
			local tip = p + v3(x * 0.12 + math.cos(a), rng:NextNumber(2.6, 5.4), math.sin(a) * 1.4)
			k:bar(p, tip, 1.3, 1.3, flat(104 + i % 4 * 14, 72 + i % 4 * 12, 146 + i % 3 * 14, 0.2), FLAT)
		end
	end)
	Bits.case(root, "FootCase", CFrame.new(-88, 0, -119), 24, 13, 9, 9, "FOOT OF A COLOSSUS", function(k)
		k:box(v3(12, 1, 7), v3(0, 0.5, 0), P.marble, FLAT)
		k:egg(v3(9, 4.4, 5), v3(-0.6, 2.4, 0), flat(184, 182, 176, 0.06))
		k:cyl(v3(-3.2, 2.6, 0), 2.1, 6.4, P.marble)
		for i = 0, 4 do
			k:egg(v3(3.4 - i * 0.4, 2 - i * 0.2, 1.3), v3(3.6 - i * 0.5, 1.7, -1.9 + i * 1), flat(184, 182, 176, 0.06), FLAT)
		end
		for i = 0, 0 do -- sandal strap
			k:hoop(CFrame.new(-2.4 + i * 2.2, 2.2, 0) * CFrame.Angles(0, math.pi / 2, 0), 2.6 - i * 0.2, 0.5, 8, P.stoneDark, FLAT, -90, 90)
		end
	end)
	Bits.case(root, "CrumbCase", CFrame.new(98, 0, 119) * CFrame.Angles(0, math.pi, 0), 18, 14, 9, 12, "A CRUMB, C. 1702", function(k)
		k:lathe(v3(0, 0, 0), { { 4, 0.8 }, { 3.2, 0.8 }, { 1.4, 2.6 }, { 2.6, 0.6 } }, P.bronze)
		k:egg(v3(5, 2, 4.4), v3(0, 5.2, 0), P.rope)
		k:box(v3(1.4, 1, 1.2), CFrame.new(0, 6.5, 0) * CFrame.Angles(0.3, 0.5, 0.2), flat(178, 128, 72))
		k:hoop(CFrame.new(0.4, 8, 3), 2.6, 0.5, 14, P.brass, FLAT)
		k:rod(v3(2.2, 6.2, 3), v3(5.4, 1, 3), 0.35, P.bronze)
	end)
	Bits.case(root, "TrilobiteCase", CFrame.new(-98, 0, 119) * CFrame.Angles(0, math.pi, 0), 18, 12, 9, 10, "TRILOBITES", function(k)
		k:box(v3(16, 9, 1.6), CFrame.new(0, 4.8, -1.6) * CFrame.Angles(-0.2, 0, 0), { c = rgb(96, 94, 94), m = Enum.Material.Slate })
		for _, q in { { -4.4, 0.4, 1, 0.3 }, { 2.6, 1.2, 0.8, -0.5 }, { 5.4, -2.2, 0.55, 0.9 } } do
			local f = k:at(CFrame.new(0, 4.8, -0.7) * CFrame.Angles(-0.2, 0, 0) * CFrame.new(q[1], q[2], 0) * CFrame.Angles(0, 0, q[4]))
			local c = q[3]
			f:egg(v3(4.6, 2.6, 1) * c, v3(0, 2.4, 0) * c, flat(58, 52, 50, 0.08), FLAT)
			for i = 0, 6 do
				f:egg(v3(4.4 - i * 0.44, 0.9, 0.9) * c, v3(0, 1.2 - i * 0.72, 0) * c, flat(66 + i % 2 * 10, 60 + i % 2 * 8, 56, 0.08), FLAT)
			end
			f:egg(v3(1, 5.6, 1.2) * c, v3(0, -0.6, 0) * c, flat(76, 68, 62, 0.08), FLAT)
		end
	end)
	-- round information desk
	local k = root:group("InfoDesk", v3(-104, 0, 104))
	k:cyl(v3(0, 0, 0), 9, 9, P.case, SOLID)
	for i = 0, 11 do
		local a = i * math.pi / 6
		k:box(v3(3.2, 6, 0.4), CFrame.Angles(0, a, 0) * CFrame.new(0, 5, 8.9), Kit.shade(P.case, 1.2), FLAT)
	end
	k:cyl(v3(0, 9, 0), 10, 0.8, P.marbleGreen, FLAT)
	k:cyl(v3(0, 0, 0), 9.4, 1.4, P.brass, FLAT)
	k:cyl(v3(3, 9.8, 3), 1.1, 0.4, P.brass)
	k:egg(v3(1.8, 1.6, 1.8), v3(3, 10.5, 3), P.brass)
	for i = 0, 2 do
		k:box(v3(3, 0.3, 4), CFrame.new(-4, 10 + i * 0.3, -3) * CFrame.Angles(0, i * 0.3, 0), P.card, FLAT)
	end
	k:cyl(v3(0, 9.8, 0), 0.5, 15.4, P.bronze)
	k:ball(v3(0, 25.6, 0), 0.9, P.brass)
	for i, t in { "WHALE", "PLANETS", "EGYPT", "TEA" } do
		local a = rad(({ -150, 100, -100, 30 })[i])
		local arm = k:at(CFrame.new(0, 23.6 - i * 2.6, 0) * CFrame.Angles(0, a, 0))
		Bits.board(arm, v3(5, 0, 0.3), 8, 1.6, t)
		Bits.board(arm, CFrame.new(5, 0, -0.3) * CFrame.Angles(0, math.pi, 0), 8, 1.6, t)
	end
	Bits.sign(k, CFrame.new(5.4, 11.2, 5.4) * CFrame.Angles(0, rad(45), 0) * CFrame.Angles(-0.2, 0, 0), 7, 2.6, "BACK IN 5\nMILLION YEARS")
end

-- On the balcony wall: old oils in heavy gold frames, and three slabs of slate with what the sea left in them.
local function pictures(root: Kit)
	local n = Bits.facing(root:group("Pictures"), v3(0, 0, -125), Vector3.zAxis)
	local function gilt(x: number, y: number, w: number, h: number): Kit
		local f = n:at(v3(x, y, 0))
		f:span(-w - 2.4, -h - 2.4, 0, w + 2.4, h + 2.4, 0.8, P.bronze, FLAT)
		f:span(-w - 1.5, -h - 1.5, 0.8, w + 1.5, h + 1.5, 1.3, P.gold, FLAT)
		f:span(-w, -h, 1.3, w, h, 1.4, flat(34, 44, 56), FLAT)
		return f
	end
	-- moonrise over a bay
	local a = gilt(-112, 84, 17, 10.4)
	for i, c in { { 44, 60, 76 }, { 58, 78, 94 }, { 80, 98, 108 }, { 112, 122, 120 } } do
		a:span(-17, 10.4 - i * 3, 1.4, 17, 13.4 - i * 3, 1.45, flat(c[1], c[2], c[3]), FLAT)
	end
	a:rod(v3(5, 4.4, 1.45), v3(5, 4.4, 1.5), 2, flat(206, 202, 176), FLAT)
	a:span(-17, -10.4, 1.45, 17, -1.6, 1.5, flat(38, 54, 66), FLAT)
	for i = 0, 5 do
		a:span(5 - 2.4 + i % 2, -3 - i * 1.2, 1.5, 7 - i % 3 * 0.6, -2.5 - i * 1.2, 1.55, flat(168, 166, 146), FLAT)
	end
	for i, h in { 5, 8, 6.4, 3.6 } do
		a:wedge(
			v3(0.2, h, 9),
			CFrame.new(-14 + i * 4.4, -1.6 + h / 2, 1.5) * CFrame.Angles(0, if i > 2 then -math.pi / 2 else math.pi / 2, 0),
			flat(30, 38 + i * 3, 44 + i * 3),
			FLAT
		)
	end
	a:wedge(v3(0.2, 4.4, 2), CFrame.new(9, -1.4, 1.55) * CFrame.Angles(0, math.pi / 2, 0), flat(150, 124, 92), FLAT)
	a:span(6.6, -4.2, 1.5, 11, -3.5, 1.6, flat(58, 42, 34), FLAT)
	-- and a valley with long necks drinking
	local b = gilt(-79, 83, 7.4, 9)
	b:span(-7.4, 0, 1.4, 7.4, 9, 1.45, flat(146, 120, 82), FLAT)
	b:span(-7.4, 4.4, 1.4, 7.4, 9, 1.48, flat(104, 98, 88), FLAT)
	b:span(-7.4, -9, 1.4, 7.4, 0, 1.45, flat(62, 70, 52), FLAT)
	for i, q in { { -3, -1, 1 }, { 3.4, -2.6, 0.7 } } do
		local dark = flat(50 + i * 8, 48 + i * 6, 42)
		b:egg(v3(5.4, 3, 0.3) * q[3], v3(q[1], q[2], 1.5), dark, FLAT)
		b:rod(v3(q[1] + 2 * q[3], q[2] + 0.4, 1.5), v3(q[1] + 4 * q[3], q[2] + 5 * q[3], 1.5), 0.4 * q[3], dark, FLAT)
		b:egg(v3(1.4, 0.7, 0.3) * q[3], v3(q[1] + 4.4 * q[3], q[2] + 5 * q[3], 1.5), dark, FLAT)
		b:rod(v3(q[1] - 2 * q[3], q[2], 1.5), v3(q[1] - 5 * q[3], q[2] - 1, 1.5), 0.3 * q[3], dark, FLAT)
		for _, x in { -1.4, 1.4 } do
			b:span(q[1] + x * q[3] - 0.3, q[2] - 3 * q[3], 1.45, q[1] + x * q[3] + 0.3, q[2], 1.55, dark, FLAT)
		end
	end
	local e = n:at(v3(108, 84, 0))
	local slate: Look = { c = rgb(92, 96, 98), m = Enum.Material.Slate }
	for _, x in { -26, 0, 26 } do
		e:span(x - 10, -11, 0, x + 10, 11, 0.8, P.bronze, FLAT)
		e:span(x - 9, -10, 0.8, x + 9, 10, 1.2, slate, FLAT)
	end
	e:rod(v3(-26, -8, 1.2), v3(-25, 8, 1.2), 0.3, P.boneDark, FLAT)
	for i = 0, 8 do
		for _, s in { -1, 1 } do
			e:egg(
				v3(6.6 - i * 0.6, 1, 0.5),
				CFrame.new(-25.8 + i * 0.1 + s * (3 - i * 0.27), -6 + i * 1.6, 1.3) * CFrame.Angles(0, 0, s * 0.5),
				P.boneDark,
				FLAT
			)
		end
	end
	e:rod(v3(-6.4, 0, 1.3), v3(5, 0, 1.3), 0.3, P.boneSmooth, FLAT)
	for i = 0, 9 do
		e:box(v3(0.28, 6.6 - math.abs(i - 6) * 0.8, 0.3), CFrame.new(-5 + i, 0, 1.3) * CFrame.Angles(0, 0, 0.35), P.boneSmooth, FLAT)
	end
	e:egg(v3(4.4, 3.4, 0.6), v3(6, 0, 1.3), P.boneSmooth, FLAT)
	e:wedge(v3(0.3, 4, 3), CFrame.new(-7.2, 0, 1.3) * CFrame.Angles(0, math.pi / 2, 0), P.boneSmooth, FLAT)
	for i = 0, 19 do -- a sea snail, coiled in stone
		local t = i * 0.6
		local r = 6.8 * math.exp(-0.13 * t)
		e:egg(
			v3(2.7, 2.7, 1.2) * (r / 6.8 + 0.1),
			v3(26 + math.cos(t) * r, math.sin(t) * r, 1.4),
			if i % 2 == 0 then P.boneDark else P.boneSmooth,
			FLAT
		)
	end
end

function Hall.build(k: Kit)
	stairs(k)
	balcony(k)
	frontDoor(k)
	sphere(k)
	pulpit(k)
	lamps(k)
	mammoth(k)
	ammonite(k)
	dodo(k)
	cases(k)
	pictures(k)
	-- warm pools under the balcony and by the front doors, cool stone between them
	for _, x in { -1, 1 } do
		k:poolLamp(v3(x * 112, 34, -100), 58, 2.6, rgb(255, 176, 98))
		k:poolLamp(v3(x * 132, 40, 92), 58, 2.4, rgb(255, 184, 108))
	end
	k:poolLamp(v3(0, 34, 110), 54, 2, rgb(255, 176, 98))
	Props.plant(k, v3(-147, 0, 88), 1.3, "palm")
end

return Hall
