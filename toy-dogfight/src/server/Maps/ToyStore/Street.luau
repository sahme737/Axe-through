--!strict
-- What the front window shows: a wet street at night, shops across the road that are open for nobody. Everything is far, big and
-- dark, so the lit windows, the lamps and their reflections do the work. Nothing here is solid. Parent folder must be "Outside".
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Goods = require(script.Parent.Goods)
local SoftLight = require(game:GetService("ReplicatedStorage").Shared.SoftLight)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local P = Goods.P
local sign = Goods.sign
local FINE: Kit.Opts = { shadow = false }

local function glow(r: number, g: number, b: number): Look
	return { c = rgb(r, g, b), m = M.Neon }
end
local wet: Look = { c = rgb(44, 52, 74), m = M.SmoothPlastic, r = 0.22 }
local WARM, COOL = glow(236, 176, 96), glow(120, 148, 176)

local Street = {}

local function house(root: Kit, x0: number, x1: number, high: number, wall: Look, shop: string, front: Look, ink: Color3, lit: string)
	local k = root:group("Terrace", v3(0, 0, 452))
	local w = x1 - x0
	k:span(x0, 0, 0, x1, high, 30, wall, FINE)
	k:span(x0 - 1, high - 6, -5, x1 + 1, high, 0, Kit.shade(wall, 1.3), FINE)
	k:span(x0 + w * 0.2, high, 4, x0 + w * 0.2 + 18, high + 26, 16, Kit.shade(wall, 0.8), FINE) -- chimney
	-- shop below: glowing window, awning, name
	k:span(x0 + 6, 10, -1, x1 - 30, 60, 0, front, FINE)
	k:span(x1 - 24, 4, -1, x1 - 6, 62, 0, Kit.shade(wall, 0.6), FINE)
	k:wedge(v3(w - 8, 12, 24), CFrame.new((x0 + x1) / 2, 72, -12), Kit.shade(P.coral, if #shop % 2 == 0 then 0.5 else 0.36), FINE)
	sign(k, CFrame.new((x0 + x1) / 2, 88, -1.4) * CFrame.Angles(0, math.pi, 0), w * 0.8, 15, shop, P.night, ink, { thick = 1, light = 0 })
	-- windows: 1 lit, 2 blue (somebody's television), 0 dark
	local cols = math.max(2, math.floor(w / 44))
	local i = 0
	for row = 0, math.floor((high - 124) / 54) do
		for c = 0, cols - 1 do
			i += 1
			local kind = string.sub(lit, i, i)
			local x = x0 + (c + 0.5) * w / cols
			local y = 112 + row * 54
			local look = if kind == "1" then WARM elseif kind == "2" then COOL else wet
			k:span(x - 10, y, -1, x + 10, y + 32, 0, look, FINE)
			k:span(x - 12, y - 3, -4, x + 12, y, 0, Kit.shade(wall, 1.35), FINE)
			k:span(x - 0.8, y, -1.6, x + 0.8, y + 32, -0.9, wall, FINE)
			k:span(x - 10, y + 15, -1.6, x + 10, y + 16.6, -0.9, wall, FINE)
			if kind == "1" and i % 3 == 0 then -- a neighbour who cannot sleep
				k:egg(v3(11, 16, 1), v3(x + 3, y + 6, -1.2), Kit.shade(wall, 0.5), FINE)
				k:ball(v3(x + 3, y + 17, -1.2), 4, Kit.shade(wall, 0.5), FINE)
			end
		end
	end
	-- light on the wet road
	k:span(x0 + 14, -7.9, -170, x1 - 40, -7.8, -40, { c = Kit.shade(front, 0.62).c, m = M.Neon, t = 0.72 }, FINE)
end

local function lampPost(root: Kit, x: number, z: number, lean: number)
	local k = root:group("StreetLamp", CFrame.new(x, -8, z) * CFrame.Angles(0, 0, rad(lean)))
	k:cyl(Vector3.zero, 5, 8, P.ink, FINE)
	k:cyl(v3(0, 8, 0), 2, 118, P.ink, FINE)
	k:bar(v3(-12, 118, 0), v3(12, 118, 0), 1.6, 1.6, P.ink, FINE)
	k:cyl(v3(0, 126, 0), 8, 2, P.ink, FINE)
	k:lathe(v3(0, 128, 0), { { 6, 6 }, { 7, 6 }, { 6, 5 } }, glow(255, 196, 110), FINE)
	k:cyl(v3(0, 145, 0), 8.4, 3, P.ink, FINE)
	-- halo in the rain
	SoftLight.halo(k:box(Vector3.one, v3(0, 136, -8), { c = P.ink.c, m = M.SmoothPlastic, t = 1 }, { shadow = false, name = "Halo" }), rgb(255, 184, 96), 80, 0.3)
	k:span(-9, 0.2, -90, 9, 0.3, -6, { c = rgb(255, 176, 90), m = M.Neon, t = 0.66 }, FINE)
end

function Street.build(root: Kit)
	local k = root:group("Road")
	k:span(-620, -10, 164, 620, -8, 452, wet, FINE)
	k:span(-620, -8, 164, 620, 0, 214, { c = rgb(70, 76, 96), m = M.SmoothPlastic, r = 0.14 }, FINE)
	k:span(-620, -8, 414, 620, -1, 452, { c = rgb(58, 64, 84), m = M.SmoothPlastic, r = 0.14 }, FINE)
	for i = 0, 9 do
		k:span(-450 + i * 100, -7.9, 306, -402 + i * 100, -7.7, 312, { c = rgb(150, 156, 168), m = M.SmoothPlastic }, FINE)
	end
	for i = 0, 11 do -- paving joints
		k:span(-260 + i * 46, 0, 164, -259 + i * 46, 0.1, 214, P.night, FINE)
	end
	house(
		root,
		-470,
		-300,
		300,
		{ c = rgb(74, 62, 78), m = M.SmoothPlastic },
		"MIDNIGHT PIES",
		glow(240, 170, 90),
		rgb(255, 190, 120),
		"100100201"
	)
	house(root, -300, -176, 250, { c = rgb(58, 70, 92), m = M.SmoothPlastic }, "ONE SOCK", glow(150, 200, 190), rgb(150, 236, 214), "0110")
	house(
		root,
		-176,
		0,
		330,
		{ c = rgb(82, 66, 72), m = M.SmoothPlastic },
		"UMBRELLAS & REGRETS",
		glow(232, 150, 110),
		rgb(255, 160, 150),
		"0201010010001"
	)
	house(root, 0, 120, 270, { c = rgb(62, 66, 88), m = M.SmoothPlastic }, "HOT NOODLE", glow(244, 196, 100), rgb(255, 214, 110), "1012")
	house(
		root,
		120,
		290,
		312,
		{ c = rgb(76, 72, 90), m = M.SmoothPlastic },
		"SLOW CLOCKS",
		glow(170, 160, 210),
		rgb(206, 190, 255),
		"010012100"
	)
	house(
		root,
		290,
		470,
		260,
		{ c = rgb(66, 58, 74), m = M.SmoothPlastic },
		"THE LAST BAKERY",
		glow(240, 180, 110),
		rgb(255, 204, 140),
		"1001001"
	)
	for i, h in { 380, 460, 400, 520, 430, 480 } do -- towers behind, half asleep
		local x = -420 + i * 128
		root:span(x, 0, 640, x + 84, h, 660, { c = rgb(44, 54, 88), m = M.SmoothPlastic }, FINE)
		for j = 0, 6 do
			root:span(
				x + 10 + j * 31 % 60,
				h - 40 - j * 23,
				638,
				x + 18 + j * 31 % 60,
				h - 30 - j * 23,
				640,
				if j % 3 == 0 then COOL else WARM,
				FINE
			)
		end
	end
	lampPost(root, -196, 206, 0)
	lampPost(root, 72, 206, 1.4)
	lampPost(root, -60, 424, 0)
	lampPost(root, 236, 424, -1)
	-- a night bus, empty but for one hat
	local bus = root:group("NightBus", CFrame.new(-120, -8, 350))
	bus:span(-78, 8, -20, 78, 74, 20, { c = rgb(62, 104, 92), m = M.SmoothPlastic, r = 0.12 }, FINE)
	bus:span(-79, 38, -21, 79, 42, 21, P.cream, FINE)
	for i = 0, 5 do
		bus:span(-72 + i * 25, 46, -20.6, -52 + i * 25, 66, -20, if i == 4 then COOL else WARM, FINE)
		bus:span(-72 + i * 25, 18, -20.6, -52 + i * 25, 34, -20, WARM, FINE)
	end
	bus:egg(v3(9, 10, 1), v3(-10, 50, -20.8), P.ink, FINE)
	bus:box(v3(13, 1.4, 1), v3(-10, 56, -20.8), P.ink, FINE)
	bus:box(v3(8, 6, 1), v3(-10, 59, -20.8), P.ink, FINE)
	for _, x in { -52, 50 } do
		bus:rod(v3(x, 9, -21), v3(x, 9, 21), 9, P.ink, FINE)
	end
	sign(
		bus,
		CFrame.new(44, 70, -20.8) * CFrame.Angles(0, math.pi, 0),
		50,
		7,
		"13  NOWHERE, VIA HOME",
		P.ink,
		rgb(255, 196, 90),
		{ light = 0 }
	)
	bus:span(-70, 0.2, -110, 70, 0.3, -24, { c = rgb(236, 176, 96), m = M.Neon, t = 0.8 }, FINE)
	-- somebody's lost balloon, caught on the lamp
	root:egg(v3(12, 15, 12), v3(82, 112, 204), P.coral, FINE)
	root:rod(v3(82, 104, 204), v3(74, 96, 206), 0.3, P.cream, FINE)
	-- the client switches real rain on here; the look of standing rain is painted on the panes by Shell
	root:span(
		-260,
		170,
		172,
		260,
		172,
		216,
		{ c = rgb(255, 255, 255), m = M.SmoothPlastic, t = 1 },
		{ shadow = false, name = "RainOutside" }
	)
	-- cold light on the pavement, so the window side is blue
	local moon: Look = { c = rgb(255, 255, 255), m = M.SmoothPlastic, t = 1 }
	for i, x in { -110, 60 } do
		root:lamp(root:box(Vector3.one, v3(x, 84, 178), moon, FINE), 60, if i == 2 then 2.6 else 3, rgb(110, 150, 255))
	end
end

return Street
