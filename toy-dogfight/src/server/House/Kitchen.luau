--!strict
-- Kitchen: x -344..-64, z -100..100. Range on the west wall, cabinet tunnel along the north wall,
-- long table in the middle, windows to the south, door and hatch to the hall on the east.
local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)
local Art = require(script.Parent.Art)
local Heroes = require(script.Parent.Heroes)
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local M = Enum.Material
local Kitchen = {}

local COUNTER = 38
local DEPTH = 28

-- Where hands go, the paint is thin: a paler, uneven patch under the pulls.
local worn: Look = { c = rgb(76, 90, 76), m = M.Wood }
local function rubbed(k: Kit, x: number, y: number, z: number, w: number)
	k:span(x - w * 0.46, y - 1.1, z, x + w * 0.38, y - 0.4, z + 0.07, worn, { shadow = false })
	k:span(x - w * 0.2, y - 1.6, z, x + w * 0.26, y - 1.1, z + 0.05, Kit.shade(worn, 0.86), { shadow = false })
end

-- One base unit's front in wall space: drawer on top, doors or drawers below.
local function front(k: Kit, x0: number, x1: number, style: string, used: boolean?)
	local z = DEPTH - 1.2
	local g = 0.4
	local from = k:mark()
	if style == "drawers" then
		for i, d in { { 5.6, 14.6 }, { 15.2, 24.8 }, { 25.4, 34.4 } } do
			local x, y, w = (x0 + x1) / 2, (d[1] + d[2]) / 2 + 1, math.min(9, (x1 - x0) * 0.4)
			Props.panel(k, x0 + g, x1 - g, d[1], d[2], z, L.base, 1.8)
			Props.pull(k, x, y, z + 0.7, w)
			if used and i > 1 then
				rubbed(k, x, y, z + 0.5, w)
			end
		end
	elseif style == "doors" then
		local mid = (x0 + x1) / 2
		Props.panel(k, x0 + g, x1 - g, 27, 34.4, z, L.base, 1.8)
		Props.pull(k, mid, 30.8, z + 0.7, 8)
		Props.panel(k, x0 + g, mid - 0.2, 5.6, 26.4, z, L.base, 2.6)
		Props.panel(k, mid + 0.2, x1 - g, 5.6, 26.4, z, L.base, 2.6)
		Props.knob(k, mid - 1.7, 22, z + 1.2)
		Props.knob(k, mid + 1.7, 22, z + 1.2)
		if used then
			rubbed(k, mid, 30.8, z + 0.5, 8)
			k:span(mid - 2.7, 17.6, z + 1.2, mid - 0.8, 21, z + 1.26, worn, { shadow = false })
		end
	end
	k:sculpt("kitchen", style, v3(x0, 0, 0), { from = from, size = v3((x1 - x0) / (if style == "doors" then 30 else 24), 1, 1) })
end

-- One mesh again and again along the wall, each about `own` wide
local function along(k: Kit, piece: string, x0: number, x1: number, own: number, from: number)
	local n = math.max(1, math.round((x1 - x0) / own))
	local w = (x1 - x0) / n
	for i = 0, n - 1 do
		k:sculpt("kitchen", piece, v3(x0 + i * w, 0, 0), { from = if i == 0 then from else k:mark(), size = v3(w / own, 1, 1) })
	end
end

local function carcass(k: Kit, x0: number, x1: number)
	k:span(x0, 0, 0, x1, 4.6, DEPTH - 4, L.bottle)
	k:span(x0, 4.6, 0, x1, 35.4, DEPTH - 1.2, Kit.shade(L.base, 0.75), { q = true })
end

local function counter(k: Kit, x0: number, x1: number, z0: number?)
	local from = k:mark()
	k:span(x0, 35.4, z0 or 0, x1, 36.2, DEPTH - 0.6, Kit.shade(L.base, 0.75), { shadow = false })
	k:span(x0, 36.2, z0 or 0, x1, COUNTER, DEPTH + 1.4, L.marble, { q = true })
	along(k, "top", x0, x1, 48, from)
end

-- White tiles in running bond over grey grout. One in eight came from another batch; one is cracked, one has a hen on it.
local ODD = { rgb(204, 206, 196), rgb(222, 208, 184), rgb(200, 210, 208) }
local function tiles(k: Kit, x0: number, x1: number, y0: number, y1: number, cracked: { number }?, hen: { number }?)
	local from = k:mark()
	k:span(x0, y0, 0, x1, y1, 0.3, L.grout, { shadow = false })
	local h, w = 5.4, 13
	local rows = math.floor((y1 - y0) / h + 0.5)
	local rh = (y1 - y0) / rows
	local rng = k.rng
	for r = 0, rows - 1 do
		local x = x0 - (r % 2) * w / 2
		while x < x1 do
			local a, b = math.max(x, x0) + 0.14, math.min(x + w, x1) - 0.14
			if b - a > 0.5 then
				local look = if rng:NextNumber() < 0.125
					then Kit.paint(L.tile, ODD[rng:NextInteger(1, 3)])
					else Kit.shade(L.tile, rng:NextNumber(0.94, 1))
				k:span(a, y0 + r * rh + 0.14, 0.3, b, y0 + (r + 1) * rh - 0.14, 0.62, look, { shadow = false })
			end
			x += w
		end
	end
	along(k, "tiles", x0, x1, 52, from)
	-- {row, column}: the middle of that tile
	local function tile(at: { number }): Kit
		return k:at(v3(x0 - (at[1] % 2) * w / 2 + (at[2] + 0.5) * w, y0 + (at[1] + 0.5) * rh, 0.62))
	end
	if cracked then
		local t = tile(cracked)
		local pts = { v3(-6, 1.6, 0), v3(-2.4, 0.4, 0), v3(0.2, 1, 0), v3(2.6, -2.5, 0) }
		for i = 1, 3 do
			t:bar(pts[i], pts[i + 1], 0.12, 0.2, Kit.shade(L.grout, 0.5), { shadow = false })
		end
		t:bar(pts[3], v3(1.4, 2.5, 0), 0.12, 0.16, Kit.shade(L.grout, 0.5), { shadow = false })
	end
	if hen then
		local t = tile(hen)
		local blue = Kit.paint(L.chinaBlue, rgb(64, 88, 140))
		t:egg(v3(5, 3, 0.4), v3(0, -0.4, 0), blue, { shadow = false })
		t:egg(v3(2, 3, 0.4), CFrame.new(-2.4, 0.9, 0) * CFrame.Angles(0, 0, 0.5), blue, { shadow = false })
		t:egg(v3(1.7, 1.6, 0.4), v3(2.2, 1.2, 0), blue, { shadow = false })
		t:egg(v3(1, 0.7, 0.5), v3(2.2, 2, 0), L.red, { shadow = false })
		for _, x in { -0.5, 0.7 } do
			t:bar(v3(x, -1.6, 0.1), v3(x + 0.3, -2.5, 0.1), 0.1, 0.2, L.mustard, { shadow = false })
		end
	end
end

-- Wall cabinet with glass or solid doors, contents behind the glass
local function wallCabinet(k: Kit, x0: number, x1: number, style: string)
	local y0, y1, d = 62, 98, 15
	local from = k:mark()
	if style == "glass" then
		k:span(x0 + 0.1, y0, 0, x1 - 0.1, y1, 1, L.sageIn, { q = true })
		k:span(x0, y0, 0, x0 + 1, y1, d - 1.2, L.sage, { q = true })
		k:span(x1 - 1, y0, 0, x1, y1, d - 1.2, L.sage, { q = true })
		for i = 0, 3 do
			k:span(x0, y0 + i * 11.7, 0, x1, y0 + i * 11.7 + 0.9, d - 1.4, L.sage, { q = i == 0 or i == 3, shadow = false })
		end
		for shelf = 0, 2 do
			local y = y0 + shelf * 11.7 + 0.9
			local x = x0 + 4
			while x < x1 - 3 do
				local kind = (math.floor(x) + shelf) % 3
				if kind == 0 then
					Props.plates(k, v3(x + 1, y, 7), 3.6, 4)
					x += 8.6
				elseif kind == 1 then
					Props.mug(k, v3(x, y, 8), 1.05, if shelf == 1 then L.china else Kit.paint(L.china, rgb(120, 156, 168)))
					x += 6.4
				else
					Props.canister(k, v3(x, y, 7), 2.5, 7, if shelf == 0 then "copper" else "blue")
					x += 6.4
				end
			end
		end
		k:span(x0 + 1, y0 + 1, d - 1, x1 - 1, y1 - 1, d - 0.8, L.glass, { q = true, name = "Glass" })
	else
		k:span(x0, y0, 0, x1, y1, d - 1.2, L.sageDark, { q = true })
	end
	local n = math.max(1, math.round((x1 - x0) / 17))
	local w = (x1 - x0) / n
	for i = 0, n - 1 do
		local a, b = x0 + i * w + 0.25, x0 + (i + 1) * w - 0.25
		if style == "glass" then
			local r, z = 2.2, d - 1.2
			k:span(a, y0, z, a + r, y1, d, L.sage, { shadow = false })
			k:span(b - r, y0, z, b, y1, d, L.sage, { shadow = false })
			k:span(a, y0, z, b, y0 + r, d, L.sage, { shadow = false })
			k:span(a, y1 - r, z, b, y1, d, L.sage, { shadow = false })
			k:span((a + b) / 2 - 0.4, y0, z, (a + b) / 2 + 0.4, y1, d, L.sage, { shadow = false })
			for _, y in { y0 + 12, y0 + 24 } do
				k:span(a, y - 0.4, z, b, y + 0.4, d, L.sage, { shadow = false })
			end
		else
			Props.panel(k, a, b, y0 + 0.4, y1 - 0.4, d - 1.2, L.sage, 2.8)
		end
		local hx = if i % 2 == 0 then b - 1.5 else a + 1.5
		Props.knob(k, hx, y0 + 5, d)
		-- brass hinges on the other side
		local ox = if i % 2 == 0 then a else b
		for _, y in { y0 + 6, y1 - 6 } do
			k:rod(v3(ox, y - 1.2, d), v3(ox, y + 1.2, d), 0.42, L.brass)
		end
	end
	-- light rail and crown
	k:span(x0 - 0.4, y0 - 1.6, 0, x1 + 0.4, y0, d - 0.6, L.sage, { q = true })
	k:span(x0 - 0.8, y1, 0, x1 + 0.8, y1 + 1.4, d + 0.8, L.sage, { q = true })
	k:span(x0 - 1.8, y1 + 1.4, 0, x1 + 1.8, y1 + 2.6, d + 2, L.sage)
	if style == "glass" then
		k:sculpt("kitchen", "wallglass", v3(x0, 0, 0), { from = from, whole = true, keep = { "Glass" }, size = v3((x1 - x0) / 52, 1, 1) })
	else
		along(k, "wallsolid", x0, x1, 17, from)
	end
	-- under-cabinet glow
	local strip = k:span(x0 + 3, y0 - 2, 5, x1 - 3, y0 - 1.6, 6.4, L.warm, { light = true, name = "UnderLight" })
	return strip
end

-- `wide` > 1: the big carver chair
local function chair(k: Kit, at: CFrame, look: Look, wide: number?): Kit
	local w = wide or 1
	local g = k:group("Chair", at)
	-- faces +z; open hoop back at z = -10
	local seat = 20
	for _, s in { -1, 1 } do
		g:rod(v3(s * w * 10.5, 0, 9.5), v3(s * w * 9, seat, 8), 1.1, look, { q = true })
		g:rod(v3(s * w * 10.5, 0, -10.5), v3(s * w * 9, seat, -8.5), 1.1, look, { q = true })
		g:rod(v3(s * w * 10, 8, -9.4), v3(s * w * 10, 8, 8.8), 0.6, look)
		g:rod(v3(s * w * 11, seat, -9.6), v3(s * w * 11.4, 46, -12), 1.2, look, { q = true })
		g:ball(v3(s * w * 11.4, 46, -12), 1.35, look)
	end
	g:rod(v3(-10 * w, 8, 0), v3(10 * w, 8, 0), 0.6, look)
	g:span(-12 * w, seat, -11, 12 * w, seat + 2, 11, look, { q = true })
	g:egg(v3(22 * w, 3.4, 20), v3(0, seat + 2.4, 0), Kit.paint(L.linen, rgb(206, 196, 168)))
	-- bowed top rail
	local pts = { v3(-11.4 * w, 46, -12), v3(-7 * w, 48.4, -12.6), v3(0, 49.4, -12.9), v3(7 * w, 48.4, -12.6), v3(11.4 * w, 46, -12) }
	for i = 1, 4 do
		g:rod(pts[i], pts[i + 1], 1.4, look, { q = true })
		g:ball(pts[i + 1], 1.38, look)
	end
	g:rod(v3(-11 * w, 25.4, -10.2), v3(11 * w, 25.4, -10.2), 0.7, look)
	g:sculpt("kitchen", "chair", nil, { size = v3(w, 1, 1) })
	return g
end

local function ladle(k: Kit, hook: Vector3, long: number)
	k:rod(hook, hook - v3(0, long, 0), 0.35, L.steel)
	k:egg(v3(4.4, 3.6, 3.4), hook + v3(0, -long - 1, 0.6), L.steel)
end

-- What stands on the three open shelves (tops at 63.4, 76.4, 89.4; 12 deep). Three groups each, with air between them.
local function shelfLife(n: Kit)
	local k = n:group("ShelfLife"):fine()
	local enamel = Kit.paint(L.cream, rgb(216, 200, 164))
	local green = Kit.paint(L.china, rgb(96, 122, 104))
	-- 1: bread bin that will not shut, three jars that never matched, and a jar of beans that fell over
	k:span(-217, 63.4, 2, -201, 69, 11, enamel)
	k:rod(v3(-217, 69, 6.4), v3(-201, 69, 6.4), 4.4, enamel)
	k:span(-216, 65, 11, -202, 65.6, 11.2, green, { shadow = false })
	local crust: Look = { c = rgb(190, 122, 60), m = M.SmoothPlastic }
	k:egg(v3(11, 3.8, 4), CFrame.new(-199, 69.4, 8.6) * CFrame.Angles(0, -0.5, 0.16), crust)
	for i = 0, 2 do
		k:box(v3(0.4, 0.5, 2.4), CFrame.new(-198.6 + i * 1.7, 71 + i * 0.1, 8.8 + i) * CFrame.Angles(0.2, 0.1, 0.16), Kit.shade(crust, 1.3))
	end
	Props.canister(k, v3(-186.4, 63.4, 6), 3.4, 8, "blue")
	Props.canister(k, v3(-179.4, 63.4, 7), 2.6, 5.4, "copper")
	k:cyl(v3(-174, 63.4, 5), 1.9, 7, L.glassJar)
	k:cyl(v3(-174, 63.5, 5), 1.6, 3, { c = rgb(186, 64, 44), m = M.SmoothPlastic })
	k:cyl(v3(-174, 70.4, 5), 2, 0.8, L.oakLight)
	k:rod(v3(-168.4, 66, 5), v3(-160.6, 66, 6.2), 2.6, L.glassJar)
	local bean: Look = { c = rgb(150, 74, 44), m = M.SmoothPlastic, r = 0.08 }
	k:egg(v3(6, 2.4, 3.4), v3(-164, 64.8, 5.6), bean)
	for i, b in { { -159.4, 6 }, { -157.8, 7.6 }, { -157, 4.8 }, { -154.8, 7 }, { -152.8, 9.4 }, { -151, 11 } } do
		k:egg(v3(1.5, 0.9, 0.9), CFrame.new(b[1], 63.9, b[2]) * CFrame.Angles(0, i * 1.1, 0), bean)
	end
	k:rod(v3(-158, 65.4, 2.2), v3(-157.4, 65.4, 1.6), 2.1, L.brass)

	-- 2: the scales say one grape is heavier than one soldier
	k:span(-215, 76.4, 3, -201, 78, 9, L.oakDark)
	k:cyl(v3(-208, 78, 6), 0.7, 5, L.brass)
	k:rod(v3(-214, 84.2, 6), v3(-202, 81.8, 6), 0.4, L.brass)
	k:ball(v3(-208, 83.4, 6), 1, L.brass)
	for _, p in { { -213.6, 81.4, 84 }, { -202.4, 79.2, 81.8 } } do
		k:cyl(v3(p[1], p[2], 6), 3.2, 0.5, L.brass)
		k:cyl(v3(p[1], p[2], 6), 0.2, p[3] - p[2], L.brass)
	end
	k:cyl(v3(-214.4, 81.9, 7), 0.8, 2.4, L.red)
	k:ball(v3(-214.4, 84.7, 7), 0.65, enamel)
	k:cyl(v3(-214.4, 85, 7), 0.7, 1.3, L.black)
	k:ball(v3(-201.6, 80.9, 7), 1.2, { c = rgb(108, 62, 118), m = M.SmoothPlastic, r = 0.1 })
	-- cookbooks, one fallen against the rest
	Props.books(k, -193, -184, 76.4, 2, 8.4, 9.4)
	k:box(v3(2.2, 9, 7.4), CFrame.new(-181.6, 80.6, 6) * CFrame.Angles(0, 0, rad(18)), Kit.paint(L.leather, rgb(172, 76, 52)))
	-- the radio
	k:span(-173, 76.4, 2.6, -158, 84, 9.4, L.walnut)
	k:rod(v3(-171.6, 84, 6), v3(-159.4, 84, 6), 1.4, L.walnut)
	k:span(-172, 77.6, 9.4, -164.4, 83, 9.6, Kit.paint(L.linen, rgb(176, 148, 96)), { shadow = false })
	for i = 0, 2 do
		k:span(-171.6, 78.6 + i * 1.5, 9.6, -164.8, 79 + i * 1.5, 9.75, L.walnut, { shadow = false })
	end
	k:rod(v3(-161, 81.2, 9.4), v3(-161, 81.2, 9.7), 1.7, L.shade)
	k:bar(v3(-161, 81.2, 9.8), v3(-160, 82.4, 9.8), 0.1, 0.2, L.red, { shadow = false })
	for _, x in { -162.6, -159.6 } do
		k:rod(v3(x, 78.2, 9.4), v3(x, 78.2, 10.4), 0.6, L.brass)
	end
	k:rod(v3(-159, 84.6, 4), v3(-154, 87.8, 3), 0.14, L.steel)

	-- 3: egg basket, a teapot dressed for winter, the cat jar, one bottle that is too tall
	k:lathe(v3(-210, 89.4, 6), { { 3.6, 1 }, { 4.4, 1.4 }, { 5, 1.2 } }, Kit.paint(L.oakLight, rgb(176, 132, 78)))
	k:hoop(CFrame.new(-210, 93, 6), 4.8, 0.5, 7, L.oakDark, nil, -90, 90)
	for i, c in { rgb(214, 180, 140), rgb(226, 214, 194), rgb(196, 152, 112), rgb(226, 214, 194) } do
		k:egg(v3(2.6, 3.2, 2.6), v3(-212.6 + i * 1.4, 93.2, 4.4 + (i % 2) * 3), { c = c, m = M.SmoothPlastic })
	end
	local wool = { Kit.paint(L.china, rgb(172, 84, 62)), Kit.paint(L.china, rgb(204, 170, 104)), Kit.paint(L.china, rgb(84, 104, 116)) }
	for i, p in { { 4.3, 1.8 }, { 4.7, 1.7 }, { 4.4, 1.7 }, { 3.6, 1.4 }, { 2.4, 1 } } do
		k:cyl(v3(-191, 89.4 + ({ 0, 1.8, 3.5, 5.2, 6.6 })[i], 6), p[1], p[2], wool[i % 3 + 1])
	end
	k:ball(v3(-191, 97.8, 6), 1.3, wool[1])
	k:rod(v3(-187, 91.4, 6.4), v3(-184, 94.4, 7), 0.8, L.china)
	k:hoop(CFrame.new(-195.6, 92.6, 6), 1.9, 0.6, 5, L.china, nil, 0, 180)
	local fur = Kit.paint(L.china, rgb(86, 82, 84))
	k:lathe(v3(-172, 89.4, 6), { { 3, 1.4 }, { 3.5, 3 }, { 2.9, 1.4 } }, fur)
	k:ball(v3(-172, 97, 6.2), 2.7, fur)
	for _, s in { -1, 1 } do
		k:wedge(v3(0.8, 2, 1.7), CFrame.new(-172 + s * 1.7, 99.7, 6) * CFrame.Angles(0, s * math.pi / 2, 0), fur)
		k:ball(v3(-172 + s * 1, 97.4, 8.5), 0.5, L.yellow)
	end
	k:egg(v3(1.6, 1.2, 0.8), v3(-172, 96.2, 8.6), L.cream)
	k:lathe(v3(-157, 89.4, 5), { { 2, 6 }, { 1.4, 1 }, { 0.8, 3.4 } }, { c = rgb(60, 96, 72), m = M.Glass, t = 0.25, r = 0.1 })
	k:cyl(v3(-157, 99.6, 5), 0.7, 0.9, L.oakLight)
end

-- The plain cupboard doors belong to the pilots: drawings under magnets, the score, and a note from Mum.
local function pilotsWall(n: Kit)
	local k = n:group("PilotsWall", v3(0, 0, 15.05)):fine()
	Art.doodle(k, -331.6, 86, -5, "fast")
	Art.doodle(k, -315, 80, 3, "above")
	Art.doodle(k, -300, 88, 6, "cat")
	Art.doodle(k, -283, 81, -3, "sock")
	-- wins, in crayon
	local red: Look = { c = rgb(176, 52, 46), m = M.SmoothPlastic }
	local blue: Look = { c = rgb(140, 172, 210), m = M.SmoothPlastic }
	for i = 0, 3 do
		k:bar(v3(-337 + i * 1.5, 69 + (i % 2) * 0.4, 0.1), v3(-336.8 + i * 1.5, 74, 0.1), 0.16, 0.45, red, { shadow = false })
	end
	k:bar(v3(-338.4, 70.2, 0.24), v3(-330.8, 73, 0.24), 0.12, 0.45, red, { shadow = false })
	for i = 0, 2 do
		k:bar(v3(-326.4 + i * 1.6, 69.4, 0.1), v3(-326.2 + i * 1.6, 73.8 - i * 0.5, 0.1), 0.16, 0.45, blue, { shadow = false })
	end
	k:box(
		v3(4.6, 4.4, 0.12),
		CFrame.new(-307, 71, 0.2) * CFrame.Angles(rad(6), 0, 0.08),
		Kit.paint(L.yellow, rgb(226, 194, 92)),
		{ shadow = false }
	)
	for i = 0, 2 do
		k:span(-308.6, 71.8 - i * 1.2, 0.3, -305.6 - i * 0.7, 72 - i * 1.2, 0.42, L.black, { shadow = false })
	end
end

local function cabinets(root: Kit)
	local n = root:group("NorthCabinets", Kit.wallFrame(v3(0, 0, -100), Vector3.zAxis))
	-- solid part in the corner
	carcass(n, -344, -300)
	front(n, -316, -300, "drawers", true)
	-- hollow run: a flyable tunnel from x -300 to -100
	local inside = Kit.paint(L.oakDark, rgb(128, 92, 62))
	n:span(-300, 0, 2, -100, 4.4, DEPTH - 3, L.bottle, { q = true })
	n:span(-300, 4.4, 0, -100, 5.2, DEPTH - 1.2, inside, { q = true })
	n:span(-300, 5.2, 0, -100, 34.4, 0.6, inside, { q = true })
	n:span(-300, 34.4, 0, -100, 35.4, DEPTH - 1.2, inside, { q = true })
	n:span(-300.6, 5.2, 0, -300, 34.4, DEPTH - 1.2, inside)
	-- frames you fly through, like ribs
	for _, x in { -244, -222, -186, -152, -126 } do
		n:span(x - 0.7, 5.2, DEPTH - 3.4, x + 0.7, 34.4, DEPTH - 1, L.base, { q = true })
		n:span(x - 0.7, 5.2, 0.6, x + 0.7, 34.4, 2.4, inside, { shadow = false })
		n:span(x - 0.7, 32.6, 0.6, x + 0.7, 34.4, DEPTH - 1.2, inside, { shadow = false })
	end
	local function closed(x0: number, x1: number, style: string)
		n:span(x0, 5.2, DEPTH - 2, x1, 34.4, DEPTH - 1.2, Kit.shade(L.base, 0.75), { q = true })
		front(n, x0, x1, style, x0 ~= -186)
		-- the inside of the fronts, as seen from the tunnel
		local back = n:at(CFrame.new(0, 0, DEPTH - 2) * CFrame.Angles(0, math.pi, 0))
		local mid = (x0 + x1) / 2
		for _, d in { { x0 + 1, mid - 0.4 }, { mid + 0.4, x1 - 1 } } do
			back:span(-d[1], 9, 0, -d[2], 12, 0.9, inside, { shadow = false })
			back:span(-d[1], 27, 0, -d[2], 30, 0.9, inside, { shadow = false })
			back:bar(v3(-d[1] - 1.5, 12, 0.4), v3(-d[2] + 1.5, 27, 0.4), 2.6, 0.8, inside, { shadow = false })
			local hook = -(d[1] + d[2]) / 2
			back:cyl(v3(hook, 24, 1), 0.4, 5, L.brass)
			back:egg(v3(3.4, 4.4, 1.2), v3(hook, 22.6, 1.2), L.copper)
		end
	end
	closed(-244, -222, "drawers")
	closed(-186, -152, "doors")
	closed(-152, -126, "drawers")
	-- the end by the hall is left open, so a plane can swing in; two brackets carry the worktop
	n:span(-126, 33, DEPTH - 3.4, -100.4, 34.4, DEPTH - 1, L.base, { q = true })
	for _, z in { 1.6, DEPTH - 2.2 } do
		n:bar(v3(-125, 24, z), v3(-115, 33.4, z), 1.4, 1.4, L.base)
	end
	-- open doorways into the tunnel, doors swung wide
	for _, o in { { -300, -244 }, { -222, -186 } } do
		n:span(o[1], 33.6, DEPTH - 1.6, o[2], 35.4, DEPTH - 0.4, L.base)
		local w = (o[2] - o[1]) / 2
		for s = -1, if o[1] == -300 then -1 else 1, 2 do -- one door is long gone: more room to swing out
			local hinge = if s < 0 then o[1] else o[2]
			local d = n:group("OpenDoor", CFrame.new(hinge, 0, DEPTH - 0.6) * CFrame.Angles(0, rad(-s * -112), 0))
			local a, b = if s < 0 then 0 else -w, if s < 0 then w else 0
			Props.panel(d, a, b, 5.6, 33, 0, L.base, 2.8)
			d:span(a, 5.6, -0.2, b, 33, 0.1, Kit.shade(L.base, 0.75), { q = true })
			Props.knob(d, if s < 0 then b - 1.6 else a + 1.6, 22, 1.2)
			-- hung on the other side: the same door upside down
			local turned = if s < 0 then CFrame.identity else CFrame.new(0, 38.6, 0) * CFrame.Angles(0, 0, math.pi)
			d:sculpt("kitchen", "opendoor", turned, { size = v3(w / 28, 1, 1) })
			-- its inside: the same green paint, two ledges, a hook with a cloth (black in the mesh, which would take these parts away in its own group)
			local e = n:group("DoorInside", CFrame.new(hinge, 0, DEPTH - 0.6) * CFrame.Angles(0, rad(-s * -112), 0))
			e:span(a + 0.3, 5.9, -0.6, b - 0.3, 32.7, -0.22, Kit.shade(L.base, 1.25), { shadow = false })
			for _, y in { 10, 26 } do
				e:span(a + 1.6, y, -1.3, b - 1.6, y + 2.6, -0.5, Kit.shade(L.base, 1.1), { shadow = false })
			end
			local mid = (a + b) / 2
			e:rod(v3(mid - 4, 23, -1.4), v3(mid + 4, 23, -1.4), 0.3, L.brass)
			e:span(mid - 3, 13.6, -1.8, mid + 3, 23.2, -1.05, L.linen, { shadow = false })
			e:span(mid - 3.05, 15, -1.86, mid + 3.05, 16.2, -1, L.check, { shadow = false })
		end
	end
	-- tins and jars along the back of the tunnel
	local rng = n.rng
	for i = 0, 26 do
		local x = -296 + i * 7.2
		if x < -106 then
			local kind = i % 5
			if kind == 0 then
				Props.canister(n, v3(x, 5.2, 4), 2.2, 8, "copper")
			elseif kind == 1 then
				n:cyl(v3(x, 5.2, 4), 2.1, 6.4, L.red)
				n:cyl(v3(x, 6.6, 4), 2.14, 3.4, L.cream)
			elseif kind == 2 then
				n:cyl(v3(x, 5.2, 3.6), 1.9, 7, L.glassJar)
				n:cyl(v3(x, 5.3, 3.6), 1.6, 5, Kit.paint(L.yellow, rgb(206, 132, 44)))
				n:cyl(v3(x, 12.2, 3.6), 2, 0.9, L.brass)
			elseif kind == 3 then
				Props.plates(n, v3(x, 5.2, 4.4), 3.2, 6)
			else
				n:box(v3(4, rng:NextNumber(8, 12), 3.4), v3(x, 10, 3.6), if i % 2 == 0 then L.yellow else L.blue)
			end
		end
	end
	for _, x in { -280, -205, -140 } do
		local bulb = n:ball(v3(x, 32.4, 6), 1, L.bulb, { light = true })
		n:lamp(bulb, 34, 0.7)
	end
	counter(n, -344, -98)
	n:span(-101, 35.4, 0, -98, 36.2, DEPTH, L.base)
	tiles(n, -344, -100, COUNTER, 60.4, { 1, 12 }, { 2, 8 })

	-- wall cabinets and open shelves
	wallCabinet(n, -342, -274, "solid")
	wallCabinet(n, -274, -222, "glass")
	wallCabinet(n, -148, -102, "glass")
	for _, y in { 62, 75, 88 } do
		n:span(-220, y, 0, -150, y + 1.4, 12, L.oak, { q = true })
		for _, x in { -212, -185, -158 } do
			n:bar(v3(x, y, 10), v3(x, y - 6, 0.6), 1, 1, L.iron)
			n:span(x - 0.5, y - 7, 0, x + 0.5, y, 1, L.iron, { shadow = false })
		end
	end
	shelfLife(n)
	pilotsWall(n)

	-- WEST WALL --------------------------------------------------------------------------------
	local w = root:group("WestCabinets", Kit.wallFrame(v3(-344, 0, 0), Vector3.xAxis)) -- local x = -z
	carcass(w, 22.5, 72)
	front(w, 22.5, 46, "drawers")
	front(w, 46, 71, "doors", true)
	counter(w, 22.5, 70.6)
	carcass(w, -92, -22.5)
	front(w, -46, -22.5, "drawers", true)
	front(w, -92, -70, "doors")
	-- belfast sink between them
	counter(w, -46, -22.5)
	counter(w, -92, -70)
	local basin = w:mark()
	w:span(-70, 36.2, 0, -46, COUNTER, 5, L.marble, { q = true })
	w:span(-69.4, 24, 5, -46.6, 38.4, 29.6, L.china, { q = true })
	w:span(-67, 37.4, 7.4, -49, 38.5, 27.4, Kit.shade(L.china, 0.72), { shadow = false })
	w:cyl(v3(-58, 38.45, 17), 1.6, 0.14, L.steel)
	Props.panel(w, -69.4, -58.2, 5.6, 23.4, DEPTH - 1.2, L.base, 2.4)
	Props.panel(w, -57.8, -46.6, 5.6, 23.4, DEPTH - 1.2, L.base, 2.4)
	Props.knob(w, -59.8, 20, DEPTH)
	Props.knob(w, -56.2, 20, DEPTH)
	local tap = w:group("Tap", v3(-58, COUNTER, 3))
	tap:lathe(Vector3.zero, { { 1.4, 1 }, { 0.8, 10 } }, L.brass)
	local arc = { v3(0, 11, 0), v3(0, 14.4, 1.6), v3(0, 15.4, 4.6), v3(0, 14, 7.6), v3(0, 11, 8.6) }
	for i = 1, 4 do
		tap:rod(arc[i], arc[i + 1], 0.75, L.brass)
		tap:ball(arc[i + 1], 0.75, L.brass)
	end
	for _, s in { -1, 1 } do
		tap:lathe(v3(s * 4.6, 0, 0), { { 1.1, 0.6 }, { 0.6, 2.4 } }, L.brass)
		tap:rod(v3(s * 4.6 - 1.8, 3.2, 0), v3(s * 4.6 + 1.8, 3.2, 0), 0.4, L.brass)
		tap:rod(v3(s * 4.6, 3.2, -1.8), v3(s * 4.6, 3.2, 1.8), 0.4, L.brass)
	end
	if w:sculpt("kitchen", "sink", v3(-58, 0, 0), { from = basin }) then
		tap:strip(0)
	end
	tiles(w, -92, 86, COUNTER, 60.4)
	wallCabinet(w, 30, 84, "solid")
	wallCabinet(w, -90, -30, "solid")
	-- pans on a rail across the cabinet doors
	for _, s in { -1, 1 } do
		w:rod(v3(s * 60 - 22, 90, 17.4), v3(s * 60 + 22, 90, 17.4), 0.55, L.iron)
		for _, e in { -20, 20 } do
			w:rod(v3(s * 60 + e, 90, 14.6), v3(s * 60 + e, 90, 17.4), 0.4, L.iron)
		end
	end
	Props.hangingPan(w, v3(47, 89, 17.2), 5.2, 7, 2)
	Props.hangingPan(w, v3(64, 89, 17.2), 7.4, 9, -2)
	ladle(w, v3(77, 89, 17.4), 14)
	ladle(w, v3(-46, 89, 17.4), 11)
	Props.hangingPan(w, v3(-57, 89, 17.2), 4, 6, 3)
	Props.hangingPan(w, v3(-72, 89, 17.2), 6.2, 8, -1)
end

local function range(root: Kit)
	local k = root:group("Range", Kit.wallFrame(v3(-344, 0, 0), Vector3.xAxis))
	local e = L.enamel
	k:span(-22, 3, 0, 22, 37, 29, e, { q = true })
	k:span(-21, 0, 2, 21, 3, 26, L.black)
	k:span(-22.4, 37, 0, 22.4, 38.4, 30, L.steel, { q = true })
	-- oven doors
	for _, d in { { -21, -0.6, 5, 25 }, { 0.6, 21, 5, 25 } } do
		k:span(d[1], d[3], 29, d[2], d[4], 30, Kit.shade(e, 1.35))
		k:span(d[1] + 2.6, d[3] + 5, 30, d[2] - 2.6, d[4] - 4.4, 30.3, { c = rgb(74, 48, 30), m = M.Glass, r = 0.25 }, { shadow = false })
		k:span(d[1] + 2.6, d[3] + 4.4, 30, d[2] - 2.6, d[3] + 5, 30.5, L.brass, { shadow = false })
		k:span(d[1] + 2.6, d[4] - 4.4, 30, d[2] - 2.6, d[4] - 3.8, 30.5, L.brass, { shadow = false })
		k:rod(v3(d[1] + 1.6, d[4] - 1.8, 32), v3(d[2] - 1.6, d[4] - 1.8, 32), 0.6, L.brass)
		for _, x in { d[1] + 2.4, d[2] - 2.4 } do
			k:rod(v3(x, d[4] - 1.8, 30), v3(x, d[4] - 1.8, 32), 0.45, L.brass)
		end
	end
	-- control panel
	k:span(-22, 26.6, 29, 22, 35.6, 30.4, Kit.shade(e, 1.2))
	for i = 0, 6 do
		local x = -17.4 + i * 5.8
		k:rod(v3(x, 31, 30.4), v3(x, 31, 31), 1.9, L.brass)
		k:rod(v3(x, 31, 31), v3(x, 31, 33), 1.4, L.black)
		k:rod(v3(x, 31, 33), v3(x, 31, 33.2), 1, L.brass)
	end
	k:rod(v3(-21, 36.6, 32.4), v3(21, 36.6, 32.4), 0.7, L.brass)
	-- burners
	for _, x in { -14, 0, 14 } do
		for _, z in { 9, 21 } do
			k:cyl(v3(x, 38.4, z), 3, 0.6, L.black)
			k:cyl(v3(x, 39, z), 1.8, 0.5, L.brass)
			for a = 0, 1 do
				k:box(v3(11, 0.7, 0.8), CFrame.new(x, 40, z) * CFrame.Angles(0, a * math.pi / 2, 0), L.iron, { shadow = false })
			end
		end
	end
	Props.pot(k, v3(-14, 40.4, 9), 6, 8, true)
	Props.pot(k, v3(1, 40.4, 10), 5, 6)
	Props.pot(k, v3(14, 40.4, 20), 5.4, 7, true)
	-- backsplash: diamond of tiles inside a brass frame
	k:span(-22, COUNTER, 0, 22, 72, 0.4, L.grout)
	for r = 0, 5 do
		for c = 0, 7 do
			k:span(
				-22 + c * 5.5 + 0.12,
				39 + r * 5.5 + 0.12,
				0.4,
				-22 + (c + 1) * 5.5 - 0.12,
				39 + (r + 1) * 5.5 - 0.12,
				0.8,
				if (r + c) % 2 == 0 then L.tile else Kit.paint(L.tile, rgb(196, 214, 206)),
				{ shadow = false }
			)
		end
	end
	k:rod(v3(-19, 64, 2.6), v3(19, 64, 2.6), 0.5, L.brass)
	for i = 0, 5 do
		local x = -15 + i * 6
		k:rod(v3(x, 63.6, 2.6), v3(x, 52, 2.4), 0.35, if i % 2 == 0 then L.brass else L.steel)
		if i % 3 == 0 then
			k:egg(v3(3.6, 4.6, 1.6), v3(x, 50.4, 2.6), L.copper)
		elseif i % 3 == 1 then
			k:box(v3(3.4, 5.6, 0.5), v3(x, 50, 2.6), L.steel)
		else
			k:rod(v3(x, 51, 2.6), v3(x, 51, 3.6), 2.6, L.copper)
		end
	end
	k:sculpt("kitchen", "range")
	-- mantel hood
	local from = k:mark()
	local hood = Kit.shade(L.sage, 0.82)
	k:span(-26, 72, 0, 26, 79, 33, hood, { q = true })
	Props.panel(k, -25, 25, 72.6, 78.4, 33, hood, 1.4)
	k:span(-27, 79, 0, 27, 80.6, 35, L.copper)
	k:span(-27.6, 80.6, 0, 27.6, 81.6, 36, hood)
	k:wedge(v3(46, 24, 12), CFrame.new(0, 93.6, 24) * CFrame.Angles(0, math.pi, 0), hood, { q = true })
	k:span(-23, 81.6, 0, 23, 105.6, 18, hood, { q = true })
	k:span(-24, 105.6, 0, 24, 107, 19.4, hood)
	k:span(-20, 107, 0, 20, 120, 16, hood, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * 26, 62, 0, s * 23, 72, 8, hood)
		k:wedge(v3(3, 8, 16), CFrame.new(s * 24.5, 68, 16) * CFrame.Angles(0, math.pi, math.pi), hood)
	end
	-- years of fried onions
	local smoke: Look = { c = rgb(34, 34, 32), m = M.SmoothPlastic, t = 0.75 }
	for _, s in { { -15, 72.8, 9, 3 }, { -12, 73.4, 5, 5 }, { -9, 72.6, 6, 2.4 }, { 14, 72.8, 8, 2.8 }, { 16.4, 73.6, 4, 4.4 } } do
		k:egg(v3(s[3], s[4], 0.3), v3(s[1], s[2], 34.2), smoke, { shadow = false })
	end
	for i, x in { -21, -7, 7, 21 } do
		k:rod(v3(x, 79.8, 35), v3(x, 79.8, 35.3), 0.5, if i == 3 then L.iron else L.brass) -- one stud was lost
	end
	k:sculpt("kitchen", "hood", nil, { from = from, whole = true })
	-- on the hood shelf: spices nobody sorts
	for _, j in
		{
			{ -20, 1.8, 5, "blue" },
			{ -15.4, 1.4, 3.8, "copper" },
			{ -9, 2, 4.2, "blue" },
			{ 9, 1.5, 5.4, "copper" },
			{ 13.6, 1.5, 3.4, "china" },
			{ 20.4, 1.9, 4.4, "blue" },
		} :: { { any } }
	do
		Props.canister(k, v3(j[1], 81.6, 32.4), j[2], j[3], j[4])
	end
	-- the hood glow
	k:span(-23, 71.2, 3, 23, 72, 30, Kit.shade(L.steel, 0.8))
	for _, x in { -12, 12 } do
		local lamp = k:cyl(v3(x, 70.7, 17), 3, 0.5, L.bulb, { light = true, name = "HoodLight" })
		k:lamp(lamp, 46, 1, rgb(255, 200, 120), x > 0)
	end
end

local function dining(root: Kit)
	local k = root:group("Table")
	local top = L.oak
	-- plank top with bevelled edge
	for i = 0, 5 do
		k:span(-269, 28.4, -10 + i * 8, -141, 30, -10 + (i + 1) * 8 - 0.12, Kit.shade(top, 0.92 + (i * 5 % 4) * 0.05), { q = true })
	end
	k:span(-270, 28, -11, -140, 29.4, 39, Kit.shade(top, 0.8), { q = true })
	k:span(-262, 23.4, -5, -148, 28, 33, Kit.shade(top, 0.75), { q = true })
	for _, x in { -262, -148 } do
		for _, z in { -5, 33 } do
			k:span(x - 2.6, 20.4, z - 2.6, x + 2.6, 28, z + 2.6, top, { q = true })
			k:ball(v3(x, 18.6, z), 2.6, top, { q = true })
			k:lathe(v3(x, 4, z), { { 1.7, 4.4 }, { 1.92, 5 }, { 2.1, 4.4 } }, top, { q = true })
			k:cyl(v3(x, 15.4, z), 2.3, 0.7, Kit.shade(top, 0.8))
			k:ball(v3(x, 2.5, z), 2.5, Kit.shade(top, 0.9), { q = true })
		end
	end
	-- checked runner, inside the railway loop
	local cloth = L.linen
	k:span(-254, 30, 3, -152, 30.16, 25, cloth, { shadow = false })
	-- gingham: pale bands both ways, deep squares where they cross
	local pale = Kit.paint(L.check, rgb(158, 180, 210))
	for i = 0, 12 do
		k:span(-252 + i * 7.7, 30.16, 3, -248.4 + i * 7.7, 30.24, 25, pale, { shadow = false })
	end
	for j = 0, 2 do
		local z = 4.6 + j * 7.4
		k:span(-254, 30.16, z, -152, 30.3, z + 3.6, pale, { shadow = false })
		for i = 0, 12 do
			k:span(-252 + i * 7.7, 30.2, z, -248.4 + i * 7.7, 30.38, z + 3.6, L.check, { shadow = false })
		end
	end
	k:span(-254.4, 30, 2.2, -151.6, 30.18, 3, L.check, { shadow = false })
	k:span(-254.4, 30, 25, -151.6, 30.18, 25.8, L.check, { shadow = false })
	k:sculpt("kitchen", "table", v3(-205, 0, 14))
	-- trivet and the big kettle that steams
	k:cyl(v3(-241, 30.36, 14), 9, 0.9, L.oakDark)
	local kettle, tip = Heroes.kettle(k, v3(-241, 31.2, 14), 1, true)
	kettle:span(
		tip.X - 0.4,
		tip.Y - 0.4,
		tip.Z - 0.4,
		tip.X + 0.4,
		tip.Y + 0.4,
		tip.Z + 0.4,
		{ c = L.copper.c, m = M.SmoothPlastic, t = 1 },
		{ name = "KettleSpout", shadow = false }
	)
	-- breakfast
	-- loaf on a board, on the window sill
	local bread = root:group("Bread", CFrame.new(-234, 36, 94) * CFrame.Angles(0, rad(4), 0))
	bread:span(-9, 0, -5, 9, 1, 5, L.oakLight, { q = true })
	bread:span(9, 0, -1.4, 13, 1, 1.4, L.oakLight)
	local crust: Look = { c = rgb(196, 128, 62), m = M.Sand }
	bread:egg(v3(13, 7, 7.4), v3(-1, 4.2, 0), crust)
	for i = 0, 3 do
		bread:box(
			v3(0.6, 0.6, 5),
			CFrame.new(-5 + i * 2.6, 7.3, 0) * CFrame.Angles(0, 0.4, 0),
			Kit.paint(crust, rgb(236, 196, 130)),
			{ shadow = false }
		)
	end
	bread:box(v3(1, 5, 6), CFrame.new(6.4, 3.4, 0) * CFrame.Angles(0, 0, -0.25), Kit.paint(crust, rgb(244, 224, 176)))
	-- jam, butter, eggs
	k:cyl(v3(-163, 30.36, 6), 2.3, 5, L.glassJar)
	k:cyl(v3(-163, 30.4, 6), 2, 3.9, { c = rgb(162, 28, 42), m = M.SmoothPlastic, r = 0.1 })
	k:cyl(v3(-163, 35.24, 6), 2.4, 1, Kit.paint(L.check, rgb(196, 62, 62)))
	k:box(v3(9, 0.5, 6), v3(-163, 30.5, 22), L.china)
	k:box(v3(6, 2, 3), v3(-163, 31.6, 22), { c = rgb(250, 222, 122), m = M.SmoothPlastic, r = 0.05 })
	-- chairs: two tucked on the north side, one on the south, one pulled out to fly through
	chair(root, CFrame.new(-232, 0, -21), L.oakDark)
	chair(root, CFrame.new(-172, 0, -21) * CFrame.Angles(0, rad(-6), 0), L.oakDark)
	chair(root, CFrame.new(-236, 0, 49) * CFrame.Angles(0, math.pi, 0), L.oakDark)
	-- the Chair Threader: pushed back askew, its open back in line with the hall door
	local spot = CFrame.identity
	for _, line in Layout.Secrets do
		if line.id == "chair" then
			spot = line.gates[1].cf
		end
	end
	local carver = chair(
		root,
		CFrame.new(spot.X, 0, spot.Z) * (spot.Rotation * CFrame.new(0, 0, -11.2)) * CFrame.Angles(0, math.pi, 0),
		L.oakDark,
		1.2
	)
	for _, r in { { 46, 36, 1 }, { 45, 33, -1 } } do -- a red ribbon on the post, a bell under the rail
		carver:bar(v3(13.6, 45.6, -13), v3(13.6 + r[3] * 1.6, r[2], -14.6), 1.4, 0.2, L.red)
	end
	carver:ball(v3(13.6, 45.6, -13.2), 1.1, L.red)
	carver:ball(v3(0, 46.4, -12.9), 1.3, L.brass)

	-- two pendant lamps
	for _, x in { -264, -144 } do
		local g = root:group("Pendant", v3(x, 88, 14))
		g:rod(v3(0, 11, 0), v3(0, 32, 0), 0.4, L.brass)
		g:cyl(v3(0, 25.4, 0), 2.6, 1.2, L.brass)
		g:cyl(v3(0, 9, 0), 2, 2.4, L.brass)
		for i = 0, 5 do
			g:cyl(v3(0, 1 + i * 1.4, 0), 9.6 - i * i * 0.27, 1.42, L.copper, { q = i == 1 })
		end
		g:cyl(v3(0, 0.6, 0), 9.8, 0.6, L.brass)
		g:sculpt("kitchen", "pendant")
		g:ball(v3(0, 1, 0), 2.4, L.bulb, { light = true })
		g:poolLamp(v3(0, -16, 0), 46, 0.9, rgb(255, 206, 146))
	end
end

local function counterThings(root: Kit)
	local n = root:group("CounterThings", v3(0, COUNTER, -100))
	-- north counter, back to the tiles
	local function boards(k: Kit, x: number)
		for i, b in { { 7, 15 }, { 6, 12 }, { 5, 9 } } do
			k:box(
				v3(b[1], b[2], 0.9),
				CFrame.new(x + i * 4, b[2] / 2, 3 + i * 1.3) * CFrame.Angles(rad(-9), 0, 0),
				if i == 2 then L.oak else L.oakDark
			)
			k:box(
				v3(1.8, 3, 0.9),
				CFrame.new(x + i * 4, b[2] + 1, 1.9 + i * 1.3 - b[2] * 0.02) * CFrame.Angles(rad(-9), 0, 0),
				if i == 2 then L.oak else L.oakDark
			)
		end
	end
	boards(n, -270)
	Props.pot(n, v3(-242, 0, 11), 5, 6)
	Props.kettle(n, v3(-318, 0, 13), 0.72)
	for i = 0, 3 do
		Props.mug(n, v3(-206 + i * 6.4, 0, 9 + (i % 2) * 2), 1, if i % 2 == 0 then L.china else Kit.paint(L.china, rgb(104, 142, 134)))
	end
	Props.canister(n, v3(-152, 0, 8), 3.6, 9, "blue")
	Props.canister(n, v3(-144, 0, 8), 3, 7.4, "blue")
	Props.canister(n, v3(-137.4, 0, 8), 2.5, 6, "blue")
	-- top of the wall cabinets: ferns and copper
	local t = root:group("CabinetTops", v3(0, 100.6, -100))
	Props.plant(t, v3(-334, 0, 8), 0.75, "fern")
	Props.plant(t, v3(-252, 0, 8), 0.72, "snake", L.china)
	Props.trail(root, v3(-104, 99, -82), 34, 36)
	-- rail of copper on the wall over the open shelves
	local wall = root:group("CopperRail", Kit.wallFrame(v3(0, 0, -100), Vector3.zAxis))
	wall:rod(v3(-219, 113, 3), v3(-151, 113, 3), 0.6, L.iron)
	-- a sieve, a jelly mould, the big pan, a small one, and a hook that has lost its pan
	wall:bar(v3(-213, 112.4, 2.6), v3(-213, 107, 2.6), 0.8, 0.4, L.steel)
	wall:hoop(v3(-213, 103, 2.4), 3.9, 0.8, 12, L.steel)
	wall:rod(v3(-213, 103, 1), v3(-213, 103, 1.6), 3.6, { c = rgb(150, 156, 158), m = M.DiamondPlate, t = 0.35 })
	for i, r in { 4.6, 3.8, 2.6, 1.2 } do
		wall:rod(v3(-201, 106.4, 0.4 + i), v3(-201, 106.4, 1.4 + i), r, if i % 2 == 0 then L.copperDark else L.copper)
	end
	wall:rod(v3(-201, 112.6, 2.6), v3(-201, 110.6, 1.6), 0.25, L.iron)
	Props.hangingPan(wall, v3(-186, 112.6, 2.4), 7.2, 5.6, -2)
	Props.hangingPan(wall, v3(-169, 112.6, 2.4), 3.8, 4.6, 4)
	wall:hoop(v3(-156, 111.6, 3), 0.9, 0.3, 6, L.iron, nil, 90, 330)
	-- west counter
	local w = root:group("WestThings", Kit.wallFrame(v3(-344, 0, 0), Vector3.xAxis) * CFrame.new(0, COUNTER, 0))
	w:lathe(v3(30, 0, 9), { { 3, 0.6 }, { 3.4, 7 }, { 3.6, 0.8 } }, L.terracotta)
	for i = 0, 6 do
		local a = i * 0.9
		local tip = v3(30 + math.cos(a) * 3.4, 15 + (i % 3) * 1.6, 9 + math.sin(a) * 3)
		w:rod(v3(30, 5, 9), tip, 0.36, if i % 2 == 0 then L.oakLight else L.steel)
		w:egg(v3(2, 3, 0.9), tip, if i % 2 == 0 then L.oakLight else L.steel)
	end
	Props.pot(w, v3(48, 0, 13), 6.2, 7)
	Props.canister(w, v3(79, 0, 7), 3, 8, "copper")
	Props.plates(w, v3(-32, 0, 13), 5, 5)
	Props.plant(w, v3(-80, 0, 11), 0.8, "herb")
	-- soap, brush and tea towel by the sink
	w:lathe(v3(-72, 0, 7), { { 1.4, 3.6 }, { 0.5, 1.6 } }, { c = rgb(132, 172, 122), m = M.Glass, t = 0.3 })
	Props.pull(w, -34, -6, 28.6, 14)
	for i = 0, 2 do
		w:span(
			-39 + i * 3.4,
			-19,
			30.2,
			-35.7 + i * 3.4,
			-5.6,
			30.7 + (i % 2) * 0.3,
			if i % 2 == 0 then L.linen else L.check,
			{ shadow = false }
		)
	end
end

local function windowSill(root: Kit)
	local k = root:group("Sill", v3(0, 36, 100))
	Props.plant(k, v3(-307, 0, -6), 0.95, "pencil")
	Props.plant(k, v3(-254, 0, -5), 0.8, "cactus", L.china)
	Props.plant(k, v3(-283, 0, -6), 1.15, "droop", Kit.paint(L.china, rgb(92, 116, 128)))
end

local function eastWall(root: Kit)
	local e = root:group("Dresser", Kit.wallFrame(v3(-64, 0, 0), -Vector3.xAxis)) -- local x = z
	-- Welsh dresser full of plates
	local x0, x1 = 62, 97
	e:span(x0, 0, 0, x1, 34, 20, L.sage, { q = true })
	e:span(x0 - 1, 34, 0, x1 + 1, 35.6, 21.4, L.oak, { q = true })
	e:span(x0 - 0.4, 0, 0, x1 + 0.4, 3.4, 20.8, L.sageDark)
	for i = 0, 1 do
		local a = x0 + 0.6 + i * 17.2
		Props.panel(e, a, a + 16.8, 4, 23, 20, L.sage, 2.4)
		Props.panel(e, a, a + 16.8, 24, 33, 20, L.sage, 1.6)
		Props.knob(e, a + 8.4, 28.6, 21)
		Props.knob(e, if i == 0 then a + 15.4 else a + 1.4, 16, 21.2)
	end
	e:span(x0 + 0.1, 35.6, 0, x1 - 0.1, 88, 0.8, L.sageDark, { q = true })
	for _, x in { x0, x1 - 1.2 } do
		e:span(x, 35.6, 0, x + 1.2, 88, 10, L.sage, { q = true })
	end
	for i, y in { 49, 62, 75 } do
		e:span(x0, y, 0, x1, y + 1, 10, L.sage, { q = true })
		for j = 0, 3 do
			local x = x0 + 5.4 + j * 8.1
			local plate = CFrame.new(x, y + 4.6, 2.2) * CFrame.Angles(rad(-12), 0, 0)
			local p = e:rod((plate * CFrame.new(0, 0, -0.1)).Position, (plate * CFrame.new(0, 0, 0.5)).Position, 3.9, L.china)
			p.Name = "Plate"
			e:rod(
				(plate * CFrame.new(0, 0, 0.5)).Position,
				(plate * CFrame.new(0, 0, 0.6)).Position,
				3.3,
				if (i + j) % 2 == 0 then L.chinaBlue else Kit.paint(L.chinaBlue, rgb(108, 148, 130))
			)
			e:rod((plate * CFrame.new(0, 0, 0.6)).Position, (plate * CFrame.new(0, 0, 0.7)).Position, 2.2, L.china)
			if i < 3 then
				e:rod(v3(x + 3, y - 0.2, 8), v3(x + 3, y - 1.6, 8), 0.24, L.brass)
				Props.mug(e, v3(x + 3, y - 5.4, 8), 0.8, if j % 2 == 0 then L.china else Kit.paint(L.china, rgb(222, 178, 90)))
			end
		end
	end
	e:span(x0 - 1, 88, 0, x1 + 1, 90, 12, L.sage, { q = true })
	e:span(x0 - 2, 90, 0, x1 + 2, 91.4, 13.4, L.sage)
	e:sculpt("kitchen", "dresser", v3(x0, 0, 0), { whole = true })
	Props.plant(e, v3(67, 91.4, 6), 0.7, "lone", L.china)
	Props.canister(e, v3(92, 91.4, 6), 2.6, 6, "copper")
	Props.canister(e, v3(88, 35.6, 14), 2.8, 7, "blue")
	-- clock over the door
	Props.clock(e, 34, 104, 9, L.oakDark)
	-- peg rail with tea towels and an apron under the hatch
	e:span(-74, 38, 0, -26, 40.6, 1.2, L.oakDark)
	for i, x in { -68, -58, -44, -32 } do
		e:rod(v3(x, 39.4, 1.2), v3(x, 39.8, 3.4), 0.5, L.brass)
		e:ball(v3(x, 40, 3.6), 0.8, L.brass)
		if i ~= 3 then
			for f = 0, 2 do
				e:box(v3(2.6, 16 - f % 2, 0.7), v3(x - 2.4 + f * 2.4, 30.6, 2.2 + (f % 2) * 0.6), if f % 2 == 0 then L.check else L.linen)
			end
		else
			e:box(v3(10, 15, 0.7), v3(x, 24, 2.2), L.mustard)
			e:box(v3(6, 7, 0.7), v3(x, 34.6, 2.2), L.mustard)
			e:box(v3(6, 5, 0.6), v3(x, 23, 2.7), Kit.shade(L.mustard, 0.85))
		end
	end
	-- vegetable crate and dog bowl
	local crate = root:group("Crate", v3(-74, 0, -14)):smash("Kitchen_crate")
	for i = 0, 2 do
		for _, s in { -1, 1 } do
			crate:span(s * 8, 1 + i * 4, -10, s * 8.8, 4 + i * 4, 10, L.oakLight, { q = true })
			crate:span(-8, 1 + i * 4, s * 9.4, 8, 4 + i * 4, s * 10.2, L.oakLight)
		end
	end
	crate:span(-8, 0, -9.4, 8, 1, 9.4, L.oakLight)
	for i = 0, 11 do
		local x, z = -5 + (i % 3) * 5, -7.4 + math.floor(i / 3) * 5
		if i % 4 == 3 then
			crate:egg(v3(6, 6, 6), v3(x, 11.6, z), Kit.shade(L.leaf, 1.15))
		else
			crate:egg(
				v3(5, 4, 4),
				CFrame.new(x, 11, z) * CFrame.Angles(0, i, 0.3),
				{ c = ({ rgb(196, 152, 98), rgb(214, 78, 52), rgb(232, 136, 52) })[i % 4 + 1], m = M.SmoothPlastic }
			)
		end
	end
	root:lathe(v3(-82, 0, 88), { { 5, 1 }, { 4.6, 1.6 }, { 5.2, 0.6 } }, L.red)
	root:cyl(v3(-82, 3, 88), 4.2, 0.3, { c = rgb(112, 72, 46), m = M.Pebble })
end

function Kitchen.build(root: Kit)
	cabinets(root)
	range(root)
	dining(root)
	counterThings(root)
	windowSill(root)
	eastWall(root)
end

return Kitchen
