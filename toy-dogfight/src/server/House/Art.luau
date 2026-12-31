--!strict
-- The family's pictures. Every design is used once: Art.<name>(pen, x, y, degrees crooked). The pen's XY plane is the
-- wall, z comes out of it. Paint is laid in thin steps so nothing flickers.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local L = Kit.L
local M = Enum.Material
local FLAT: Kit.Opts = { shadow = false }

local function ink(r: number, g: number, b: number): Look
	return { c = rgb(r, g, b), m = M.SmoothPlastic }
end
local function rect(g: Kit, x0: number, y0: number, x1: number, y1: number, z: number, look: Look)
	g:span(x0, y0, z - 0.2, x1, y1, z, look, FLAT)
end
local function disc(g: Kit, x: number, y: number, r: number, z: number, look: Look)
	g:rod(v3(x, y, z - 0.2), v3(x, y, z), r, look, FLAT)
end
local function oval(g: Kit, x: number, y: number, w: number, h: number, z: number, look: Look, turn: number?)
	g:egg(v3(w, h, 0.5), CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(turn or 0)), look, FLAT)
end
local function line(g: Kit, x0: number, y0: number, x1: number, y1: number, w: number, z: number, look: Look)
	local a, b = v3(x0, y0, z), v3(x1, y1, z)
	g:box(v3((b - a).Magnitude, w, 0.2), CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(y1 - y0, x1 - x0)), look, FLAT)
end

-- Canvas and moulding. `thick` is the moulding's width.
local function framed(
	k: Kit,
	name: string,
	x: number,
	y: number,
	turn: number,
	w: number,
	h: number,
	thick: number,
	frame: Look,
	back: Look
): Kit
	local g = k:group(name, CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.rad(turn)))
	g:span(-w / 2, -h / 2, 0, w / 2, h / 2, 0.5, back, FLAT)
	for _, s in { -1, 1 } do
		g:span(-w / 2 - thick, s * h / 2, 0, w / 2 + thick, s * (h / 2 + thick), 1.5, frame)
		g:span(s * w / 2, -h / 2, 0, s * (w / 2 + thick), h / 2, 1.4, frame)
	end
	return g
end
local function roundFrame(k: Kit, name: string, x: number, y: number, w: number, h: number, frame: Look, back: Look): Kit
	local g = k:group(name, v3(x, y, 0))
	g:egg(v3(w + 2.4, h + 2.4, 1.6), v3(0, 0, 0.4), frame, FLAT)
	g:egg(v3(w, h, 1), v3(0, 0, 0.9), back, FLAT)
	return g
end
local function eyes(g: Kit, x: number, y: number, gap: number, r: number, z: number)
	for _, s in { -1, 1 } do
		disc(g, x + s * gap, y, r, z, ink(226, 222, 210))
		disc(g, x + s * gap + r * 0.25 * s, y - r * 0.3, r * 0.5, z + 0.1, L.black)
	end
end

local Art = {}

-- The cat, as an admiral. Pride of the hall.
function Art.admiral(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "AdmiralCat", x, y, turn, 19, 25, 2.2, L.brass, ink(74, 62, 58))
	oval(g, 0, 0, 17, 22, 0.5, ink(112, 86, 66))
	oval(g, 0, -9, 17, 11, 0.8, ink(40, 54, 92)) -- coat
	rect(g, -1.4, -12.4, 1.4, -5, 1.15, L.cream)
	for _, s in { -1, 1 } do
		oval(g, s * 6.4, -6.2, 4.6, 1.9, 1.2, L.brass, s * -14) -- epaulettes
		g:wedge(v3(0.4, 3.4, 2.2), CFrame.new(s * 4, 6.7, 0.9) * CFrame.Angles(0, s * math.pi / 2, 0), ink(150, 96, 52), FLAT)
		for i = 0, 1 do
			line(g, s * 2.2, -0.6 - i * 0.9, s * 7.4, 0.2 - i * 1.7, 0.18, 1.7, L.cream)
		end
	end
	oval(g, 0, 1.4, 11.6, 10.6, 1, ink(176, 116, 62)) -- a very round face
	oval(g, 0, -1.2, 5.4, 4, 1.4, L.cream)
	oval(g, 0, 0.3, 1.5, 1, 1.75, ink(196, 104, 104))
	eyes(g, 0, 3, 2.7, 1.3, 1.5)
	oval(g, 0, 8.2, 13.6, 4.2, 1.5, ink(30, 40, 70), 3) -- the hat, worn sideways
	oval(g, 1, 7.4, 2.2, 2.2, 1.8, L.brass)
	disc(g, -4.4, -9, 1.1, 1.35, L.brass)
	disc(g, -4.4, -11.4, 0.8, 1.35, L.red)
	rect(g, -4.4, -14.6, 4.4, -13, 1.7, L.brass)
end

-- Everybody smiled except the potato, who has googly eyes.
function Art.family(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "FamilyPortrait", x, y, turn, 25, 18, 1.5, L.walnut, ink(168, 152, 122))
	rect(g, -12.5, -9, 12.5, -3.4, 0.62, ink(104, 88, 74))
	local folk = {
		{ -8.4, 2.4, 5.2, ink(196, 146, 112), ink(98, 58, 40), ink(74, 96, 88) },
		{ -2.6, 3.4, 5, ink(166, 112, 78), ink(40, 32, 34), ink(142, 72, 58) },
		{ 9, -1.2, 4, ink(206, 160, 126), ink(176, 120, 58), ink(196, 158, 84) },
	}
	for _, f in folk do
		local s = f[3] :: number
		local fx, fy = f[1] :: number, f[2] :: number
		oval(g, fx, fy - s * 1.35, s * 1.5, s * 2, 0.75, f[6] :: Look)
		oval(g, fx, fy + s * 0.2, s * 1.14, s * 1.06, 0.8, f[5] :: Look)
		oval(g, fx, fy, s * 0.94, s, 1, f[4] :: Look)
		line(g, fx - s * 0.18, fy - s * 0.2, fx + s * 0.18, fy - s * 0.2, 0.3, 1.32, ink(90, 40, 40))
	end
	oval(g, 3.5, -2.4, 5.6, 6.6, 1, ink(172, 134, 84), 12)
	oval(g, 2.4, -4.4, 1, 0.8, 1.3, ink(130, 96, 58))
	eyes(g, 3.5, -1.2, 1.35, 1.25, 1.5)
end

-- Plan of the red fort. Somebody has been busy.
function Art.blueprint(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "Blueprint", x, y, turn, 22, 17, 0.7, L.black, ink(40, 72, 118))
	local w = ink(196, 214, 224)
	for i = -2, 2 do
		line(g, i * 4.2, -8.2, i * 4.2, 8.2, 0.08, 0.6, ink(74, 108, 152))
	end
	for _, s in
		{
			{ -6, -5, -6, 1 },
			{ 6, -5, 6, 1 },
			{ -7, -5, 7, -5 },
			{ -6, 1, 6, 1 },
			{ -3, 1, -3, 5 },
			{ 3, 1, 3, 5 },
			{ -3.8, 5, 3.8, 5 },
			{ 0, 5, 0, 7.4 },
		}
	do
		line(g, s[1], s[2], s[3], s[4], 0.32, 0.7, w)
	end
	rect(g, 0, 6.2, 2.6, 7.5, 0.75, ink(190, 66, 58))
	disc(g, 0, 3, 1, 0.75, w)
	disc(g, 0, 3, 0.72, 0.85, ink(40, 72, 118))
	line(g, -7, -6.6, 7, -6.6, 0.16, 0.7, w) -- how wide
	oval(g, 8, 4, 4.4, 1.4, 0.7, ink(110, 74, 48)) -- jam or tea?
	g:box(v3(3, 1.1, 0.1), CFrame.new(-10.4, 8, 1.6) * CFrame.Angles(0, 0, 0.7), L.linen, FLAT)
end

-- Two thousand pieces and one of them is gone (it is on the games table).
Art.jigsawSky = ink(150, 176, 178)
function Art.jigsaw(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "Jigsaw", x, y, turn, 32, 24, 1.2, L.oakLight, ink(140, 112, 80))
	local sky, sea, sand = Art.jigsawSky, ink(70, 118, 130), ink(196, 170, 116)
	-- the hole: column 5 of 6, row 3 of 4
	for i = 0, 5 do
		for j = 0, 3 do
			if not (i == 4 and j == 2) then
				local base = if j >= 2 then sky elseif j == 1 then sea else sand
				local x0, y0 = -16 + i * 5.33, -12 + j * 6
				rect(g, x0 + 0.05, y0 + 0.05, x0 + 5.26, y0 + 5.94, 0.85, Kit.shade(base, 0.95 + ((i * 3 + j * 5) % 4) * 0.03))
			end
		end
	end
	for i = 0, 4 do -- the knobs of the pieces
		disc(
			g,
			-10.67 + i * 5.33,
			-9 + (i * 7 % 4) * 6,
			0.9,
			0.92,
			Kit.shade(if (i * 7 % 4) >= 2 then sky elseif i * 7 % 4 == 1 then sea else sand, 0.93)
		)
	end
	-- lighthouse and a boat with a cow in it
	g:span(-10.4, -5, 0.8, -6.8, 6, 1.1, ink(222, 214, 198), FLAT)
	rect(g, -10.5, -2.4, -6.7, 0, 1.2, ink(178, 70, 58))
	rect(g, -10.5, 2.6, -6.7, 4.8, 1.2, ink(178, 70, 58))
	rect(g, -10, 6, -7.2, 8, 1.15, ink(240, 206, 110))
	oval(g, -8.6, 8.4, 4, 1.8, 1.2, ink(70, 60, 58))
	oval(g, 4, -5.4, 11, 3.4, 1, ink(122, 72, 50))
	oval(g, 3.4, -2.4, 6, 3.6, 1.05, ink(226, 220, 208))
	oval(g, 2.4, -2, 2, 1.6, 1.4, L.black)
	oval(g, 7, -0.6, 2.6, 2.2, 1.2, ink(226, 220, 208))
	oval(g, 8, -1, 1.4, 1.1, 1.5, ink(206, 146, 140))
end

-- Box-lid art for a plane kit: sunburst, diving plane, slanted banner.
function Art.poster(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "KitPoster", x, y, turn, 40, 25, 0.9, L.enamel, ink(214, 150, 74))
	for i = 0, 6 do
		local a = math.rad(8 + i * 26)
		local dx, dy = math.cos(a), math.sin(a)
		-- as far as the frame, no further
		local reach = math.min((if dx > 0 then 26 else 10.4) / math.max(0.05, math.abs(dx)), 21 / math.max(0.05, dy))
		line(g, -8 + dx * 4, -10 + dy * 4, -8 + dx * reach, -10 + dy * reach, 2.4, 0.6, ink(230, 188, 106))
	end
	oval(g, -8, -11, 15, 8, 0.75, ink(238, 214, 146))
	oval(g, 9, -9.4, 22, 5.4, 0.9, ink(206, 190, 164))
	oval(g, -15, 5.4, 9, 3.4, 0.9, ink(226, 212, 186))
	-- the plane, nose down to the left
	local p = g:at(CFrame.new(3.4, 1.4, 1) * CFrame.Angles(0, 0, math.rad(20)))
	local red, deep = ink(176, 48, 44), ink(128, 34, 38)
	oval(p, 0, 0, 20, 5.6, 0.2, red)
	line(p, 7.6, 0.4, 10.4, 5.2, 2.6, 0.2, deep)
	line(p, -1.4, -0.6, 4.6, -7.6, 4, 0.55, red)
	line(p, 0.2, 2, 4.6, 6.2, 2.8, 0.1, deep)
	oval(p, 0, 2.2, 4.4, 2.8, 0.4, ink(120, 170, 182))
	disc(p, -9.4, 0, 1.5, 0.6, L.brass)
	oval(p, -10.6, 0, 0.7, 9.4, 0.7, ink(226, 214, 190), 14)
	line(p, 0.9, -3.4, 3, -5.8, 1.1, 0.7, ink(226, 214, 190))
	-- banner across the corner
	line(g, -19, 7.6, -7, 12, 4.4, 1.35, ink(42, 70, 78))
	line(g, -17, 8.5, -9.4, 11.3, 1, 1.5, L.cream)
	rect(g, 9, -11.6, 18.6, -8.4, 1.4, ink(42, 70, 78))
	rect(g, 10.4, -10.6, 17.2, -9.6, 1.5, L.cream)
end

function Art.moon(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "MoonMap", x, y, turn, 24, 26, 1, L.mahogany, ink(32, 40, 58))
	disc(g, 0, 1.6, 9.8, 0.7, ink(190, 184, 166))
	for i, c in { { -3, 5, 3 }, { 4, 6.4, 1.6 }, { 3.4, -1.4, 3.6 }, { -5, -1.8, 1.8 }, { -1, -5, 1.4 }, { 6.8, 2.6, 1 } } do
		disc(g, c[1], c[2], c[3], 0.78, ink(160, 154, 140))
		disc(g, c[1] + c[3] * 0.14, c[2] - c[3] * 0.14, c[3] * 0.82, 0.86 + i * 0.001, ink(176, 170, 154))
	end
	-- "we were here": flag and footprints on a crater
	line(g, 3.4, -1, 3.4, 3, 0.22, 1, L.black)
	rect(g, 3.4, 1.6, 5.8, 3, 1, L.red)
	line(g, -9.5, -10.6, 9.5, -10.6, 0.8, 0.7, ink(196, 188, 164))
	for i = 0, 3 do
		disc(g, -10 + i * 6.6, 11 - (i % 2) * 1.4, 0.3, 0.7, ink(224, 216, 180))
	end
end

function Art.leaf(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "PressedLeaf", x, y, turn, 9.6, 14, 0.8, L.oak, ink(214, 204, 178))
	line(g, -0.8, -5.8, 0.5, 5, 0.3, 0.95, ink(110, 70, 40))
	for i = 0, 2 do
		for _, s in { -1, 1 } do
			oval(g, s * (2 - i * 0.35), -2 + i * 2.7, 4.2 - i * 0.7, 1.9, 0.75, ink(170 - i * 12, 92 + i * 6, 46), s * 34)
		end
	end
	oval(g, 0.6, 5, 1.9, 3.6, 0.8, ink(180, 104, 48), -6)
end

-- It says "bird" underneath.
function Art.fish(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "FishCalledBird", x, y, turn, 32, 10.4, 1.4, L.brass, ink(188, 192, 172))
	oval(g, -1, 0.8, 18, 6, 0.8, ink(76, 112, 122))
	oval(g, -1, -0.6, 15, 3, 1, ink(180, 176, 152))
	oval(g, 10, 2.6, 5.4, 2, 0.8, ink(60, 92, 104), 38)
	oval(g, 10, -0.8, 5.4, 2, 0.8, ink(60, 92, 104), -38)
	disc(g, -7.2, 1.4, 1, 1.15, L.cream)
	disc(g, -7.4, 1.4, 0.5, 1.25, L.black)
	rect(g, -3.8, -4.9, 3.8, -3.1, 0.95, L.brass)
	-- b i r d
	for i, s in { { -2.6, 1.1 }, { -1, 0.8 }, { 0.4, 0.8 }, { 2.4, 1.1 } } do
		line(g, s[1], -4.5, s[1], -4.5 + s[2], 0.18, 1.05, L.black)
		if i ~= 2 then
			disc(g, s[1] + (if i == 4 then -0.35 else 0.35), -4.2, 0.32, 1.04, L.black)
		end
	end
end

-- Wax crayon, four years old: three wheels, one wing, a smile.
function Art.crayon(k: Kit, x: number, y: number, turn: number)
	local g = k:group("CrayonPlane", CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.rad(turn)))
	g:span(-8, -6, 0, 8, 6, 0.2, L.cream, FLAT)
	local blue, red, green = ink(58, 96, 172), ink(190, 58, 50), ink(74, 138, 72)
	for _, s in
		{ { -5, 0, 4, 1.4 }, { 4, 1.4, 5, -1 }, { 5, -1, -4.4, -2 }, { -4.4, -2, -5, 0 }, { -5, 0, -6.4, 2.8 }, { -6.4, 2.8, -4, 0.4 } }
	do
		line(g, s[1], s[2], s[3], s[4], 0.4, 0.32, blue)
	end
	line(g, -1.4, -0.4, 1.6, -4.2, 0.5, 0.36, red)
	line(g, 1.6, -4.2, 2.4, -0.4, 0.5, 0.36, red)
	disc(g, 3.4, 0.3, 0.35, 0.38, blue)
	line(g, 2.8, -0.8, 4.2, -0.5, 0.3, 0.38, red)
	line(g, -7.4, -5.2, 7.6, -5, 0.7, 0.32, green)
	disc(g, 6, 4.2, 1.1, 0.32, ink(236, 182, 60))
	for _, c in { { -7.4, 5.4, 0.8 }, { 7.4, 5.4, -0.7 } } do
		g:box(v3(3, 1.2, 0.1), CFrame.new(c[1], c[2], 0.3) * CFrame.Angles(0, 0, c[3]), ink(196, 188, 160), FLAT)
	end
end

-- Small drawings by the household's four best pilots, each under its magnet.
function Art.doodle(k: Kit, x: number, y: number, turn: number, kind: string)
	local g = k:group("Doodle", CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.rad(turn)))
	local blue, red, green, sun = ink(58, 96, 172), ink(190, 58, 50), ink(74, 138, 72), ink(232, 178, 62)
	local w, h = if kind == "above" then 9 else 12, if kind == "above" then 12 else 9
	g:span(-w / 2, -h / 2, 0, w / 2, h / 2, 0.12, if kind == "cat" then ink(206, 214, 206) else L.cream, FLAT)
	if kind == "fast" then -- so fast it has three stripes of wind
		line(g, -2.6, -0.6, 4.2, 1.4, 1.5, 0.24, red)
		line(g, 0.4, 0, -1, -3, 1.1, 0.3, blue)
		line(g, -2.6, -0.6, -3.6, 1.6, 0.8, 0.3, blue)
		for i = 0, 2 do
			line(g, -5.4, -2.6 + i * 1.5, -3.9, -2.2 + i * 1.5, 0.3, 0.24, green)
		end
	elseif kind == "above" then
		line(g, 0, -4, 0, 3.6, 1.4, 0.24, green)
		line(g, -3.8, 0.4, 3.8, 1, 1.5, 0.3, sun)
		line(g, -1.6, -3.4, 1.6, -3.4, 0.9, 0.3, sun)
		line(g, -1.8, 4, 1.8, 3.8, 0.4, 0.3, red)
		disc(g, 0, 1.6, 0.6, 0.42, blue)
	elseif kind == "cat" then -- the pilot is a cat, or the cat is a plane
		oval(g, -0.4, -0.6, 7, 3.4, 0.2, ink(204, 128, 62))
		disc(g, 2.8, 0.6, 1.7, 0.34, ink(204, 128, 62))
		line(g, 1.7, 1.4, 1.5, 3, 0.8, 0.34, ink(204, 128, 62))
		line(g, 3.7, 1.4, 4, 3, 0.8, 0.34, ink(204, 128, 62))
		line(g, -1, -0.6, -2.6, -3.4, 1.2, 0.5, blue)
		disc(g, 2.3, 0.9, 0.25, 0.44, L.black)
		disc(g, 3.4, 0.9, 0.25, 0.44, L.black)
	else -- somebody is being chased by a sock
		line(g, 0.4, 1.6, 4.4, 2.8, 1.2, 0.24, blue)
		line(g, 2.2, 2, 1.4, 0, 0.9, 0.3, blue)
		line(g, -4.4, 1.4, -4.4, -1.8, 1.7, 0.24, red)
		line(g, -4.6, -2, -1.6, -2.6, 1.7, 0.26, red)
		line(g, -5.2, 0.9, -3.6, 0.9, 0.5, 0.36, sun)
		disc(g, -2, -2.3, 0.3, 0.42, L.black)
	end
	g:rod(
		v3(0.4, h / 2 - 0.9, 0.1),
		v3(0.4, h / 2 - 0.9, 0.7),
		0.75,
		({ fast = L.blue, above = L.red, cat = L.yellow, sock = L.green } :: { [string]: Look })[kind],
		FLAT
	)
end

function Art.carrot(k: Kit, x: number, y: number, turn: number)
	local g = framed(k, "BestInShow", x, y, turn, 12, 17, 1.8, L.oakDark, ink(94, 108, 92))
	oval(g, 0, -1.4, 4.4, 5, 0.8, ink(204, 112, 46))
	oval(g, 0.2, -4, 3, 6, 0.85, ink(204, 112, 46), 6)
	oval(g, 1.8, -5.4, 1.6, 5, 0.8, ink(196, 104, 44), 24) -- it has two legs
	for i = -1, 1 do
		oval(g, i * 1.2, 3.6, 1.2, 5, 0.75, ink(80, 128, 66), -i * 22)
	end
	disc(g, 3.8, 3, 1.9, 1.1, ink(178, 48, 46))
	disc(g, 3.8, 3, 1.1, 1.2, L.brass)
	line(g, 3.2, 1.4, 2.6, -1, 0.9, 1.05, ink(178, 48, 46))
	line(g, 4.4, 1.4, 5, -1, 0.9, 1.04, ink(178, 48, 46))
end

-- Only a nail and a clean patch: the picture itself leans on the floor below, face to the wall.
function Art.missing(k: Kit, x: number, y: number, floorX: number)
	local g = k:group("MissingPicture", v3(x, y, 0))
	g:span(-8, -10, 0, 8, 10, 0.06, Kit.shade(L.forest, 1.16), FLAT)
	g:rod(v3(0, 9, 0), v3(0.3, 9.4, 1.6), 0.25, L.iron)
	local f = k:group("LeaningPicture", CFrame.new(floorX, 10, 5.6) * CFrame.Angles(math.rad(-16), 0, 0.03))
	f:span(-8.6, -10.4, 0, 8.6, 10.4, 0.8, L.oakDark)
	f:span(-7, -8.8, 0.8, 7, 8.8, 1, ink(178, 152, 112), FLAT)
	f:rod(v3(-6.6, 4, 1.1), v3(6.6, 5, 1.1), 0.12, L.iron, FLAT)
end

-- Three small ovals, hung in a hurry: great-aunt Sock, the good teapot, a button nobody would throw away.
function Art.sock(k: Kit, x: number, y: number)
	local g = roundFrame(k, "AuntSock", x, y, 8.4, 11, L.brass, ink(92, 78, 86))
	oval(g, 0, 0.4, 3.6, 6.4, 1.4, ink(196, 178, 150))
	oval(g, 1.2, -2.6, 5, 3, 1.45, ink(196, 178, 150), -10)
	line(g, -1.7, 2.6, 1.7, 2.6, 0.8, 1.75, ink(158, 62, 58))
	eyes(g, 0.1, 0.8, 0.8, 0.6, 1.85)
end
function Art.teapot(k: Kit, x: number, y: number)
	local g = roundFrame(k, "GoodTeapot", x, y, 9.4, 7.6, L.walnut, ink(176, 158, 122))
	oval(g, 0, -0.4, 4.8, 3.6, 1.4, ink(84, 116, 128))
	line(g, 2, -0.6, 3.8, 1, 0.7, 1.4, ink(84, 116, 128))
	oval(g, 0, 1.5, 2.4, 0.9, 1.45, ink(66, 94, 106))
	disc(g, -2.9, -0.2, 0.9, 1.35, ink(66, 94, 106))
end
function Art.button(k: Kit, x: number, y: number)
	local g = roundFrame(k, "TheButton", x, y, 7, 7, L.black, ink(214, 200, 168))
	disc(g, 0, 0, 2, 1.55, ink(156, 84, 62))
	for _, p in { { -0.5, 0.5 }, { 0.5, -0.5 } } do
		disc(g, p[1], p[2], 0.3, 1.65, L.black)
	end
end

return Art
