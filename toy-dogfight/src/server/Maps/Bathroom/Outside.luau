--!strict
-- What the windows look out on: a little seaside town in the morning. No plane ever gets here; nothing casts a shadow,
-- because the low sun comes in from +Z. Big things stay below the line of the sun (y < 40 + (z - 165) * 0.6).
local Server = script.Parent.Parent.Parent
local Kit = require(Server.House.Kit)
local P = require(script.Parent.Pieces)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material
local L, C = P.L, P.C
local OFF = P.FINE

local Outside = {}

local slate: Look = { c = rgb(62, 70, 80), m = M.Slate }
local clay: Look = { c = rgb(112, 66, 52), m = M.Slate }

local function house(k: Kit, at: Vector3, turn: number, w: number, h: number, d: number, wall: Look, roof: Look, lit: boolean?)
	local g = k:at(CFrame.new(at) * CFrame.Angles(0, turn, 0))
	g:span(-w / 2, -40, -d / 2, w / 2, h, d / 2, wall, OFF)
	local rise = d * 0.42
	for _, s in { -1, 1 } do -- two slopes with an overhang, and a gable
		g:wedge(v3(w + 6, rise, d / 2 + 4), CFrame.new(0, h + rise / 2, s * (d / 4 + 2)) * CFrame.Angles(0, if s < 0 then 0 else math.pi, 0), roof, OFF)
	end
	g:span(-w / 2 - 3, h + rise - 1, -1.4, w / 2 + 3, h + rise + 1.4, 1.4, Kit.shade(roof, 0.7), OFF)
	local n = math.max(2, math.floor(w / 24))
	for i = 0, n - 1 do
		local x = (i - (n - 1) / 2) * w / n
		g:span(x - 5, h - 26, -d / 2 - 1.2, x + 5, h - 9, -d / 2, C.trim, OFF)
		g:span(x - 3.8, h - 24.8, -d / 2 - 1.6, x + 3.8, h - 10.2, -d / 2 - 1, if lit and i == 1 then L.shade else Kit.shade(slate, 0.7), OFF)
	end
	-- chimney with two pots, one crooked
	g:span(w * 0.24, h, -3, w * 0.24 + 11, h + rise + 13, 5, L.brick, OFF)
	g:cyl(v3(w * 0.24 + 3, h + rise + 13, 1), 2, 7, L.terracotta, OFF)
	g:rod(v3(w * 0.24 + 8, h + rise + 13, 1), v3(w * 0.24 + 9.4, h + rise + 19, 1), 1.8, L.terracotta, OFF)
end

local function sail(k: Kit, at: Vector3, s: number, look: Look)
	local g = k:at(CFrame.new(at) * CFrame.Angles(0, k.rng:NextNumber(-0.4, 0.4), 0))
	g:egg(v3(30, 9, 10) * s, v3(0, 1, 0), C.white, OFF)
	g:rod(v3(0, 0, 0), v3(0, 44, 0) * s, 0.8 * s, C.pineDark, OFF)
	g:wedge(v3(0.6, 38, 18) * s, CFrame.new(v3(-10, 24, 0) * s) * CFrame.Angles(0, math.pi / 2, 0), look, OFF)
	g:wedge(v3(0.6, 28, 11) * s, CFrame.new(v3(7.4, 20, 0) * s) * CFrame.Angles(0, -math.pi / 2, 0), C.white, OFF)
end

function Outside.build(root: Kit)
	local k = root:group("Seaside")
	-- the sea in three blues, pale at the horizon
	k:span(-1000, -64, 480, 1000, -60, 760, P.paint(58, 92, 104, 0.1), OFF)
	k:span(-1020, -65, 740, 1020, -60.4, 1240, P.paint(94, 116, 118, 0.1), OFF)
	k:span(-1020, -66, 1220, 1020, -60.8, 2040, P.paint(206, 162, 116, 0.05), OFF)
	for i = 1, 14 do -- white horses
		k:egg(v3(26 + i * 7 % 30, 0.8, 3), v3((i * 271 % 1100) - 520, -59.6, 520 + i * 41), C.foam, OFF)
	end
	-- the beach and its huts
	k:span(-1000, -66, 400, 1000, -57, 496, { c = rgb(150, 128, 96), m = M.Sand }, OFF)
	for i, c in { C.coral, C.towelBlue, C.sand, C.towelMint, C.towelRose, C.towelBlue } do
		local g = k:at(CFrame.new(-150 + i * 37 + i % 3 * 7, -57, 452) * CFrame.Angles(0, i % 2 * 0.1, 0))
		g:span(-11, 0, -10, 11, 24, 10, c, OFF)
		for j = 0, 2 do
			g:span(-8 + j * 7, 1, -10.4, -5 + j * 7, 24, -10, C.white, OFF)
		end
		for _, s in { -1, 1 } do
			g:wedge(v3(24, 9, 13), CFrame.new(s * 6.4, 28.4, 0) * CFrame.Angles(0, -s * math.pi / 2, 0), Kit.shade(c, 0.8), OFF)
		end
	end
	-- lighthouse on its rock
	local rock: Look = { c = rgb(118, 122, 120), m = M.Slate }
	for i, r in { { 0, 90, 44, 70 }, { 40, 60, 30, 50 }, { -44, 66, 26, 48 } } do
		k:box(v3(r[2], r[3], r[4]), CFrame.new(190 + r[1], -48, 860) * CFrame.Angles(0.08 * i, i * 0.8, 0.1), rock, OFF)
	end
	for i = 0, 5 do
		k:cyl(v3(190, -28 + i * 24, 860), 17 - i * 1.4, 24.1, if i % 2 == 0 then C.white else L.red, OFF)
	end
	k:cyl(v3(190, 116, 860), 12.6, 2.4, C.ink, OFF)
	k:cyl(v3(190, 118, 860), 7, 12, L.shade, OFF)
	k:cyl(v3(190, 130, 860), 8.6, 3, L.red, OFF)
	k:cyl(v3(190, 133, 860), 5, 4, L.red, OFF)
	-- headlands
	for _, h in { { -620, 940, 420, 150, 200 }, { -330, 1040, 340, 96, 180 }, { 640, 1000, 460, 130, 220 }, { 950, 900, 340, 190, 260 } } do
		k:egg(v3(h[3], h[4], h[5]), v3(h[1], -56, h[2]), P.paint(80, 88, 82, 0), OFF)
	end
	sail(k, v3(-60, -58, 700), 1.1, C.coral)
	sail(k, v3(60, -58, 980), 1, C.white)
	sail(k, v3(-240, -58, 860), 1.3, C.towelSun)
	sail(k, v3(380, -58, 760), 1.2, C.towelBlue)
	-- roofs below the window, stepping down to the beach
	local walls = { P.paint(150, 136, 116, 0), P.paint(126, 92, 78, 0), P.paint(112, 122, 120, 0), P.paint(158, 146, 124, 0) }
	house(k, v3(-330, 6, 300), 0.12, 96, 14, 70, walls[1], clay)
	house(k, v3(-212, -18, 336), -0.08, 78, 10, 64, walls[3], slate, true)
	house(k, v3(-88, -34, 372), 0.05, 70, 8, 52, walls[2], clay)
	house(k, v3(74, -30, 356), -0.14, 84, 6, 60, walls[4], slate)
	house(k, v3(196, -12, 318), 0.1, 88, 12, 66, walls[2], clay, true)
	house(k, v3(322, 4, 330), -0.1, 92, 16, 70, walls[1], slate)
	-- a washing line between two chimneys: this town had a wet night too
	k:rod(v3(-64, 6, 366), v3(92, 14, 350), 0.4, C.white, OFF)
	for i, c in { C.towelRose, C.white, C.towelBlue, C.sand, C.towelMint } do
		local t = 0.1 + i * 0.15 + i % 2 * 0.03
		k:box(v3(11, 15 - i % 3 * 3, 0.5), CFrame.new(v3(-64, 6, 366):Lerp(v3(92, 14, 350), t) - v3(0, 9 - i % 3, 0)) * CFrame.Angles(0.12, 0.1, 0), c, OFF)
	end
	-- the ledge outside, and the gull who wants the biscuits
	k:span(-200, 33, 169, 210, 38, 180, C.trim, OFF)
	local gull = k:group("Gull", CFrame.new(58, 38, 176) * CFrame.Angles(0, 0.5, 0))
	gull:egg(v3(9, 9, 17), CFrame.new(0, 9, 1) * CFrame.Angles(0.25, 0, 0), C.white, OFF)
	for _, x in { -1, 1 } do
		gull:egg(v3(2.4, 6.4, 16), CFrame.new(x * 4, 10, 3) * CFrame.Angles(0.2, x * 0.1, 0), P.paint(150, 162, 172), OFF)
		gull:rod(v3(x * 1.8, 0, 0), v3(x * 1.8, 5, 0), 0.5, C.beak, OFF)
		gull:ball(v3(x * 2.2, 18.4, -5.6), 0.7, C.ink, OFF)
	end
	gull:ball(v3(0, 17.4, -4), 3.6, C.white, OFF)
	gull:egg(v3(2, 1.8, 6), v3(0, 16.8, -8.6), C.beak, OFF)
	-- window box
	k:span(-146, 38, 171, -66, 46, 179, L.terracotta, OFF)
	for i = 0, 8 do
		local x = -141 + i * 8.8 + i % 3
		k:egg(v3(9, 6, 7), v3(x, 48 + i % 2 * 2, 175), if i % 2 == 0 then L.leaf else L.leafDark, OFF)
		k:ball(v3(x + 2, 53 + i * 5 % 4, 174), 2.6, if i % 3 == 0 then C.white else L.red, OFF)
	end
	-- gulls in the sky
	for _, b in { { -130, 150, 520 }, { -100, 164, 560 }, { 96, 140, 600 }, { 260, 172, 640 } } do
		for _, s in { -1, 1 } do
			k:box(v3(13, 0.8, 3), CFrame.new(b[1] + s * 5.6, b[2], b[3]) * CFrame.Angles(0, 0, s * 0.36), C.white, OFF)
		end
	end
	-- bars of cloud with the sun coming up behind them
	for _, c in { { -420, 190, 1900, 1 }, { 160, 250, 1960, 1.4 }, { 640, 170, 1900, 1.1 }, { -80, 130, 1940, 1.2 } } do
		for i = 0, 2 do
			k:egg(v3(420 - i * 90, 16 + i % 2 * 8, 40) * c[4], v3(c[1] + (i - 1) * 150 * c[4], c[2] + i * 13, c[3]), if i == 1 then P.paint(214, 150, 104, 0) else P.paint(122, 112, 118, 0), OFF)
		end
	end
end

return Outside
