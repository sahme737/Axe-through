--!strict
-- The six stunt lines (Layout.Secrets): something nice to find inside each, and a small sign outside that a
-- curious pilot will notice. Everything is thin or out of the way: nothing here can be hit.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local L = Kit.L
local M = Enum.Material

local chalk: Look = { c = rgb(244, 242, 232), m = M.SmoothPlastic }
local glow: Look = { c = rgb(190, 255, 170), m = M.Neon }
local crayonRed: Look = { c = rgb(222, 62, 54), m = M.SmoothPlastic }
local crayonBlue: Look = { c = rgb(58, 112, 206), m = M.SmoothPlastic }
local crayonSun: Look = { c = rgb(248, 182, 44), m = M.SmoothPlastic }
local FLAT: Kit.Opts = { shadow = false }

-- Drawings lie in the frame's XY plane, facing +z.
local function stroke(k: Kit, x0: number, y0: number, x1: number, y1: number, look: Look, w: number?)
	k:bar(v3(x0, y0, 0), v3(x1, y1, 0), 0.12, w or 0.6, look, FLAT)
end
local function star(k: Kit, x: number, y: number, r: number, look: Look)
	local opts: Kit.Opts = if look == glow then { shadow = false, name = "GlowStar" } else FLAT
	for i = 0, 4 do
		local a, b = math.rad(90 + i * 144), math.rad(234 + i * 144)
		k:bar(v3(x + math.cos(a) * r, y + math.sin(a) * r, 0), v3(x + math.cos(b) * r, y + math.sin(b) * r, 0), 0.12, r * 0.13, look, opts)
	end
end
local function plane(k: Kit, x: number, y: number, s: number, body: Look, wing: Look)
	stroke(k, x - 5 * s, y, x + 5 * s, y + 1.6 * s, body, 1.3 * s) -- body
	stroke(k, x - 5 * s, y, x - 6.4 * s, y + 3 * s, wing, 0.8 * s) -- tail
	stroke(k, x + 0.6 * s, y + 0.4 * s, x - 2.4 * s, y - 4 * s, wing, s) -- near wing
	stroke(k, x + 1.2 * s, y + 1.4 * s, x - 0.4 * s, y + 4.4 * s, wing, 0.8 * s) -- far wing
	stroke(k, x + 5.8 * s, y - 1 * s, x + 5.2 * s, y + 4.2 * s, body, 0.4 * s) -- propeller
end
local function arrow(k: Kit, x0: number, y0: number, x1: number, y1: number, look: Look)
	stroke(k, x0, y0, x1, y1, look)
	local d = v3(x1 - x0, y1 - y0, 0).Unit
	for _, s in { -1, 1 } do
		stroke(k, x1 - d.X * 2.6 - s * d.Y * 2, y1 - d.Y * 2.6 + s * d.X * 2, x1, y1, look)
	end
end

local function cupboard(root: Kit)
	local k = root:group("CupboardRun")
	local back = k:at(CFrame.new(-169, 22, -99.3))
	plane(back, 0, 0, 1.2, chalk, chalk)
	star(back, -11, 4, 1.8, chalk)
	star(back, 11, 5, 1.4, chalk)
	-- the lost robot waits in the dead end, waving
	local r = k:group("LostRobot", CFrame.new(-294, 5.2, -82) * CFrame.Angles(0, math.rad(65), 0))
	for _, x in { -1.6, 1.6 } do
		r:span(x - 1, 0, -1.4, x + 1, 3.6, 1.6, L.steel)
	end
	r:span(-3.4, 3.6, -2, 3.4, 9.6, 2, L.blue)
	r:span(-1.8, 5.4, 2, 1.8, 8, 2.2, L.cream)
	r:span(-2.6, 10, -1.8, 2.6, 14, 1.8, L.red)
	for _, x in { -1.2, 1.2 } do
		r:ball(v3(x, 12.2, 1.7), 0.7, L.warm)
	end
	r:rod(v3(-3.8, 9, 0), v3(-4.6, 4.4, 0.6), 0.8, L.steel)
	r:rod(v3(3.8, 9, 0), v3(6.4, 13.4, 0.6), 0.8, L.steel)
	r:rod(v3(0, 14, 0), v3(0, 16.2, 0), 0.25, L.brass)
	r:ball(v3(0, 16.6, 0), 0.7, L.yellow)
	-- outside: a trail of biscuit crumbs leads in
	local crumb: Look = { c = rgb(222, 166, 92), m = M.Sand }
	for i, p in { { -84, -46, 1.5 }, { -92, -54, 1.2 }, { -97, -62, 1.5 }, { -105, -68, 1.1 }, { -109, -73, 1.4 } } do
		k:box(v3(p[3] * 1.5, p[3], p[3] * 1.2), CFrame.new(p[1], p[3] / 2, p[2]) * CFrame.Angles(0, i * 0.9, 0), crumb)
	end
	k:cyl(v3(-116, 5.2, -80), 2.8, 1, crumb)
end

local function duct(root: Kit)
	local k = root:group("DuctDash")
	-- a balloon that got away
	local b = k:group("LostBalloon", v3(19, 113.6, -56))
	b:egg(v3(5, 6, 5), Vector3.zero, L.red)
	b:ball(v3(0, -3.1, 0), 0.5, L.red)
	b:rod(v3(0, -3.4, 0), v3(1.4, -13, 0.8), 0.14, L.cream)
	local wall = k:at(CFrame.new(0, 106, -59.3))
	for i, p in { { -42, 3, 2 }, { -27, -4, 1.5 }, { -20, 4, 1.8 }, { 28, -3, 1.6 }, { 41, 3, 2 } } do
		star(wall, p[1], p[2], p[3], if i % 2 == 0 then crayonSun else glow)
	end
	-- outside: a red ribbon flutters from the grille at both ends
	for _, s in { -1, 1 } do
		local o = k:at(CFrame.new(s * 65.4, 94, -41))
		o:bar(v3(0, 0, 0), v3(s * 1.2, -5, 0.6), 1.5, 0.2, L.red)
		o:bar(v3(s * 1.2, -5, 0.6), v3(s * 0.4, -10, 1.4), 1.5, 0.2, L.red)
		o:ball(v3(0, 0, 0), 0.9, L.red)
	end
end

local function chimney(root: Kit)
	local k = root:group("UpTheChimney")
	local back = k:at(Kit.wallFrame(v3(383, 0, 0), -Vector3.xAxis)) -- local x = z
	plane(back, -4, 58, 1.3, chalk, chalk)
	star(back, -22, 52, 2, chalk)
	star(back, 14, 68, 2.4, chalk)
	star(back, 26, 84, 1.8, chalk)
	-- a letter that never went up
	back:box(v3(6, 4.2, 0.3), CFrame.new(20, 48, 1) * CFrame.Angles(0, 0, 0.2), L.cream)
	back:cyl(v3(20, 47.6, 1.2), 0.7, 0.5, L.red)
	-- fairy lights under the cap, one end hanging out over the shelf
	local pts = {
		v3(381, 111, -30),
		v3(381, 108, -10),
		v3(381, 111, 8),
		v3(379, 109, 28),
		v3(372, 105, 39),
		v3(366, 98, 42.4),
		v3(365, 86, 42.6),
		v3(366, 74, 42.4),
		v3(365, 64, 42.6),
	}
	local colors = { rgb(255, 214, 120), rgb(255, 128, 110), rgb(140, 214, 255), rgb(170, 255, 150) }
	for i, p in pts do
		if i > 1 then
			k:rod(pts[i - 1], p, 0.16, L.leafDark, FLAT)
		end
		k:ball(p - v3(0, 0.8, 0), 0.9, { c = colors[i % 4 + 1], m = M.Neon })
	end
	-- outside: a chalk arrow over the log store
	arrow(k:at(CFrame.new(362, 0, -40.2) * CFrame.Angles(0, math.pi, 0)), 0, 56, 0, 68, chalk)
end

local function sofa(root: Kit)
	local k = root:group("UnderTheSofa")
	-- glow stars stuck to the underside
	local up = k:at(CFrame.new(224, 18.1, 32) * CFrame.Angles(math.rad(90), 0, 0))
	for i, p in { { -34, -6, 2.4 }, { -14, 7, 1.8 }, { 5, -5, 2.6 }, { 21, 6, 1.8 }, { 37, -4, 2.2 } } do
		star(up, p[1], p[2], p[3], if i == 3 then L.warm else glow)
	end
	-- lost things: racing car, a sock, a button
	local c = k:group("LostCar", CFrame.new(214, 0, 44) * CFrame.Angles(0, math.rad(20), 0))
	c:span(-5, 1, -2, 5, 2.8, 2, L.red)
	c:egg(v3(4.6, 3.4, 3), v3(-0.6, 3, 0), L.cream)
	for _, x in { -3.2, 3.2 } do
		c:rod(v3(x, 1.2, -2.6), v3(x, 1.2, 2.6), 1.2, L.black)
	end
	k:span(236, 0.1, 18, 241, 1.5, 21, L.mustard)
	k:span(239, 0.1, 21, 242, 1.4, 25, Kit.shade(L.mustard, 0.85))
	k:cyl(v3(196, 0.1, 20), 1.8, 0.5, L.blue)
	local bulb = k:ball(v3(224, 17.6, 45), 0.7, L.warm)
	k:lamp(bulb, 34, 0.7)
	-- outside: marbles have rolled out at both ends
	for _, m in
		{
			{ 170, 40, 1.3, L.blue },
			{ 161, 30, 1.5, L.green },
			{ 151, 36, 1.2, L.yellow },
			{ 283, 24, 1.4, L.red },
			{ 293, 34, 1.2, L.blue },
		} :: { { any } }
	do
		k:ball(v3(m[1], m[3] + 0.8, m[2]), m[3], m[4])
	end
end

local function television(root: Kit)
	local k = root:group("BehindTheTV")
	local w = k:at(CFrame.new(224, 0, -119.8))
	-- somebody's best work: a plane, a house, the sun
	plane(w, 4, 46, 1.9, crayonRed, crayonBlue)
	star(w, -13, 54, 2.2, crayonSun)
	for i = 0, 7 do
		local a = i * math.pi / 4
		stroke(w, 27 + math.cos(a) * 1.4, 53 + math.sin(a) * 1.4, 27 + math.cos(a) * 5, 53 + math.sin(a) * 5, crayonSun, 1)
	end
	for _, s in
		{
			{ -30, 28, -30, 37 },
			{ -18, 28, -18, 37 },
			{ -30, 28, -18, 28 },
			{ -30, 37, -18, 37 },
			{ -31, 37, -24, 44 },
			{ -24, 44, -17, 37 },
		}
	do
		stroke(w, s[1], s[2], s[3], s[4], crayonBlue)
	end
	stroke(w, -34, 27, 34, 27, Kit.paint(crayonBlue, rgb(74, 160, 74)), 1)
	-- outside: a crayon line wanders along the wall and in behind
	for _, line in { { -64, 38, -58, 42, -51, 37, -45, 42, -38, 38 }, { 65, 40, 58, 43, 50, 38, 42, 42 } } do
		for i = 1, #line - 3, 2 do
			stroke(w, line[i], line[i + 1], line[i + 2], line[i + 3], crayonRed, 0.8)
		end
	end
end

return {
	build = function(root: Kit)
		cupboard(root)
		duct(root)
		chimney(root)
		sofa(root)
		television(root)
	end,
}
