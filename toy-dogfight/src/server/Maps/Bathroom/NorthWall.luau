--!strict
-- The long wall opposite the windows: the vanity with the sink lake, the mirror cabinet you can fly through, and the throne.
local Server = script.Parent.Parent.Parent
local Map = require(game:GetService("ReplicatedStorage").Shared.Maps.Bathroom)
local Kit = require(Server.House.Kit)
local Props = require(Server.House.Props)
local P = require(script.Parent.Pieces)
local Goods = require(script.Parent.Parent.ToyStore.Goods)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L, C = P.L, P.C
local FINE, SOLID, HULL = P.FINE, P.SOLID, P.HULL
local WATER = Map.Water

local North = {}

local blue: Look = { c = rgb(48, 66, 66), m = M.Wood, r = 0.06 }

local function vanity(k: Kit)
	local g = k:group("Vanity")
	local x0, x1 = -72, 84
	g:span(x0, 9, 1, x1, 53, 38, Kit.shade(blue, 0.8), SOLID)
	for _, x in { x0 + 4, -18, 30, x1 - 4 } do
		g:cyl(v3(x, 0, 34), 2.6, 9, Kit.shade(blue, 0.9), FINE)
	end
	g:span(x0 - 1, 9, 1, x1 + 1, 13, 39.6, blue, FINE)
	g:span(x0 - 1, 50, 1, x1 + 1, 53, 39.6, blue, FINE)
	-- drawers, doors, drawers; the third drawer sticks
	for i, y in { 14, 25.6, 38 } do
		local h = if i == 3 then 11.4 else 10.8
		Props.panel(g, x0 + 2, -32, y, y + h, 38, blue, 2.2)
		Props.pull(g, -51, y + h / 2, 39, 9)
		if i ~= 3 then
			Props.panel(g, 44, x1 - 2, y, y + h, 38, blue, 2.2)
			Props.pull(g, 63, y + h / 2, 39, 9)
		end
	end
	for _, d in { { -30, -11.6 }, { -10.4, 5.4 }, { 6.6, 22.4 }, { 23.6, 42 } } do
		Props.panel(g, d[1], d[2], 14, 49, 38, blue, 2.6)
	end
	for _, x in { -13.4, -8.4, 20.6, 25.4 } do
		Props.knob(g, x, 33, 39)
	end
	-- marble top with a splash back
	g:span(x0 - 3, 53, 0, x1 + 3, 55.2, 43, L.marble, SOLID)
	g:span(x0 - 2, 55.2, 0, x1 + 2, 56.4, 42, L.marble, HULL)
	g:span(x0 - 2, 56.4, 0.4, x1 + 2, 66, 2, L.marble, FINE)
	-- the open drawer is a sun deck
	local dr = g:group("OpenDrawer", v3(63, 38, 38))
	dr:span(-18, 0, 0, 18, 1.2, 17, C.pine, HULL)
	dr:span(-19, 0, 17, 19, 10.6, 18.4, blue, HULL)
	dr:span(-18, 0, 0, -17, 8, 17, C.pine, FINE)
	dr:span(17, 0, 0, 18, 8, 17, C.pine, FINE)
	Props.pull(dr, 0, 6, 18.4, 9)
	if g:sculpt("halls", "vanity") then
		dr:strip(0)
	end
	P.towel(dr, CFrame.new(-8, 1.2, 9) * CFrame.Angles(0, 0.08, 0), 15, 5, 13, C.towelSun, C.porcelain)
	P.bottle(dr, v3(8, 1.2, 9), 1.1, "tube", C.towelMint, C.porcelain, 0.3)
end

local function sink(k: Kit)
	local g = k:group("SinkLake", v3(4, 56.4, 21))
	P.stadium(g, 16, 12, 2, 0, 4, C.porcelain, 7, HULL)
	P.stadium(g, 16, 13.4, 2.2, 3.6, 8.2, C.porcelain, 7, HULL)
	P.ovalBar(g, 8.6, 16, 15.4, 1.3, C.porcelain, 8, FINE)
	P.stadium(g, 16, 15.55, 0.4, 5.2, 6.6, C.navy, 7, FINE)
	P.sheet(g, 16, 13.6, 0.4, 1, C.porcelainShade, 4, FINE)
	P.sheet(g, 16, 13.8, 6.8, 7.2, C.bath, 9, { q = true, shadow = false, name = "Water" })
	-- it runs over in front: down the marble, down the doors, into the flood
	for i, w in { 7, 4, 5 } do
		local x = -9 + i * 6.4
		g:box(v3(w, 0.5, 4.6), v3(x, 9.8, 16.4), C.fall, FINE)
		g:box(v3(w, 9.8, 0.5), v3(x, 4.9, 18.7), C.fall, FINE)
		g:box(v3(w, 0.4, 4.4), v3(x, 0.3, 21), C.fall, FINE)
		g:box(v3(w * 0.8, 56.4 - WATER, 0.6), v3(x, (WATER - 56.4) / 2, 23.2), C.fall, FINE)
		g:box(v3(0.8, 26 - i * 4, 0.3), v3(x + 1, -16 + i * 3, 23.8), C.foam, FINE)
	end
	P.suds(g, v3(4, WATER - 56.4, 26), 22, 3, 12)
	P.ripple(g, v3(4, WATER - 56.4, 28), 13, 2)
	g:box(Vector3.one * 0.4, v3(4, WATER - 55, 26), C.clear, { shadow = false, name = "SplashSpot" })
	-- a swan for a tap
	local s = g:at(v3(0, 0, -17))
	s:cyl(v3(0, 0, 0), 3.4, 2, C.brass, FINE)
	local neck = { v3(0, 2, 0), v3(0, 9, -1.4), v3(0, 15, 0.6), v3(0, 18.4, 4.4), v3(0, 17.6, 8.4), v3(0, 14.4, 10.4) }
	for i = 2, #neck do
		s:rod(neck[i - 1], neck[i], 1.7 - i * 0.08, C.brass, FINE)
		s:ball(neck[i], 1.7 - i * 0.08, C.brass, FINE)
	end
	s:egg(v3(3.2, 3.4, 5), CFrame.new(0, 14.6, 10.8) * CFrame.Angles(0.7, 0, 0), C.brass, FINE)
	s:rod(v3(0, 13.6, 12.2), v3(0, 11.6, 14), 0.9, C.brassDark, FINE)
	for _, x in { -1, 1 } do
		s:egg(v3(2, 8, 5), CFrame.new(x * 4.2, 4.6, 0) * CFrame.Angles(0.3, 0, -x * 0.6), C.brass, FINE) -- wings: hot and cold
		s:ball(v3(x * 6.8, 9.2, 0.6), 1.2, C.porcelain, FINE)
	end
	s:rod(v3(0, 11.6, 14), v3(0, 7, 14.2), 0.6, C.fall, FINE)
	-- a castaway on a cake of soap, with a cocktail stick for a mast
	P.soap(g, CFrame.new(-14, 5.6, 1) * CFrame.Angles(0, 0.4, 0.05), 0.95, C.towelRose)
	P.pilot(g, CFrame.new(-16, 10, 1) * CFrame.Angles(0, 2.6, 0), 0.8, 2.4)
	g:rod(v3(-10.6, 9, 1.6), v3(-10.2, 21, 1.4), 0.24, C.pine, FINE)
	g:box(v3(5.4, 4, 0.2), CFrame.new(-7.4, 18.4, 1.4) * CFrame.Angles(0, 0.2, 0.06), L.yellow, FINE)
end

local function counterThings(k: Kit)
	local g = k:group("CounterThings", v3(0, 56.4, 0))
	-- west: getting ready for a party
	P.bottle(g, v3(-66, 0, 8), 1.2, "pump", C.coral, C.brass, 0.3)
	P.bottle(g, v3(-56, 0, 6), 1, "flask", { c = rgb(96, 70, 92), m = M.SmoothPlastic, r = 0.14 }, C.brass, -0.3)
	P.bottle(g, v3(-49.6, 0, 9), 0.8, "flask", C.sand, C.porcelain, 0.5)
	-- shaving mirror: whoever shaved here has gone
	local sm = g:at(CFrame.new(-37, 0, 9) * CFrame.Angles(0, 0.3, 0))
	sm:cyl(Vector3.zero, 3.6, 1, C.brass, FINE)
	sm:cyl(v3(0, 1, 0), 0.7, 9, C.brass, FINE)
	sm:rod(v3(0, 14.6, -0.6), v3(0, 14.8, 0.6), 5.6, C.brass, FINE)
	sm:rod(v3(0, 14.7, 0.5), v3(0, 14.8, 0.9), 4.9, C.mirror, FINE)
	-- the tube somebody jumped on: toothpaste all the way to the arrow on the wall
	local tube = g:at(CFrame.new(-57, 1.6, 31) * CFrame.Angles(0, 0.5, 0))
	tube:box(v3(13, 2.6, 6), Vector3.zero, C.porcelain, FINE)
	tube:box(v3(5, 2.7, 6.1), v3(1, 0, 0), L.red, FINE)
	tube:box(v3(1.6, 1, 6.4), v3(-7, -0.6, 0), C.porcelain, FINE)
	tube:rod(v3(6.5, 0, 0), v3(9, 0, 0), 1.6, L.red, FINE)
	local paste = { v3(-48, 0.8, 26), v3(-44, 0.8, 24), v3(-42.6, 0.8, 27.4), v3(-45, 0.8, 30) }
	for i = 2, #paste do
		g:rod(paste[i - 1], paste[i], 1, C.foam, FINE)
		g:ball(paste[i], 1, C.foam, FINE)
	end
	local a = k:at(v3(-90, 78, 1))
	for _, s in { { -6, -4, 6, 5 }, { 6, 5, 0.6, 5.6 }, { 6, 5, 4.6, -0.6 } } do
		a:rod(v3(s[1], s[2], 0), v3(s[3], s[4], 0), 1.1, C.foam, FINE)
	end
	a:ball(v3(6, 5, 0), 1.3, C.foam, FINE)
	-- east: the soap has made a break for it
	g:lathe(v3(36, 0, 12), { { 3, 0.8 }, { 5.4, 0.7 }, { 6.2, 0.8 } }, C.porcelain, FINE)
	for i = 1, 5 do
		g:egg(v3(4 - i * 0.4, 0.4, 3), v3(38 + i * 4.4, 0.1, 13 + i * 2.6), C.foam, FINE)
	end
	P.soap(g, CFrame.new(63, 0, 28) * CFrame.Angles(0, -0.5, 0), 0.7, C.towelMint)
	P.bottle(g, v3(80, 0, 9), 1.25, "shampoo", C.towelBlue, C.sand, -0.2)
	P.bottle(g, v3(71, 0, 7), 1, "square", { c = rgb(150, 100, 48), m = M.SmoothPlastic, r = 0.14 }, C.ink, 0.15)
	-- cotton wool, escaping
	g:cyl(v3(56, 0, 9), 4.6, 9, L.glassJar, FINE)
	g:cyl(v3(56, 0.3, 9), 4.1, 5.6, C.foam, FINE)
	for i, p in { v3(55, 6.6, 9), v3(57.8, 7, 8), v3(56, 9.6, 10), v3(61, 1.4, 14), v3(50, 1.4, 15) } do
		g:ball(p, 1.5 + i % 2 * 0.3, C.foam, FINE)
	end
end

local GLASS: Kit.Opts = { shadow = false, name = "Mirror" }
local function mirror(k: Kit, x0: number, x1: number, y0: number, y1: number, z: number, frame: Look)
	k:span(x0, y0, z, x1, y1, z + 1.4, frame, HULL)
	k:span(x0 + 2.4, y0 + 2.4, z + 1.2, x1 - 2.4, y1 - 2.4, z + 1.7, C.mirror, GLASS)
	local w, h = x1 - x0, y1 - y0
	for _, s in { { 0.3, 3.4 }, { 0.42, 1.2 } } do -- the light slants across it
		k:box(v3(s[2], h * 0.86, 0.16), CFrame.new(x0 + w * s[1], (y0 + y1) / 2, z + 1.72) * CFrame.Angles(0, 0, -0.32), C.mirrorShine, GLASS)
	end
	for _, y in { y0 + 1.2, y1 - 1.2 } do
		k:ball(v3(x0 + 1.2, y, z + 1.6), 0.6, C.brass, FINE)
		k:ball(v3(x1 - 1.2, y, z + 1.6), 0.6, C.brass, FINE)
	end
end

local function cabinet(k: Kit)
	local g = k:group("MirrorCabinet")
	local x0, x1, y0, y1 = -66, 74, 82, 132
	local white = Kit.paint(blue, rgb(196, 188, 168))
	local inside: Look = { c = rgb(98, 116, 110), m = M.Wood }
	g:span(x0, y0 - 1, 0, x1, y0 + 2.6, 35, white, SOLID)
	g:span(x0, y1 - 3, 0, x1, y1, 35, white, SOLID)
	g:span(x0, y0, 0, x1, y1, 1, inside, FINE)
	g:span(x0 + 1, 109.4, 1, x1 - 1, 110.8, 32, L.glassJar, { q = true, shadow = false, name = "Shelf" })
	g:span(x0 + 1, 109.3, 31.6, x1 - 1, 110.9, 32.4, C.brass, FINE)
	-- cornice, with a brass gallery to stop things falling off
	g:span(x0 - 2, y1, 0, x1 + 2, y1 + 1.6, 37, white, HULL)
	g:span(x0 - 3.4, y1 + 1.6, 0, x1 + 3.4, y1 + 3, 38.4, white, HULL)
	for _, x in { -64, -44, -6, 14, 34, 54, 72 } do
		g:cyl(v3(x, y1 + 3, 36), 0.5, 3, C.brass, FINE)
	end
	g:rod(v3(x0, y1 + 6, 36), v3(-38, y1 + 6, 36), 0.5, C.brass, FINE)
	g:rod(v3(-10, y1 + 6, 36), v3(x1, y1 + 6, 36), 0.5, C.brass, FINE)
	-- sliding mirrors: the middle one stands behind the right one, so the middle is open. Posts at the open ends
	mirror(g, x0, -19, y0 + 2.6, y1 - 3, 33.4, white)
	mirror(g, 27, x1, y0 + 2.6, y1 - 3, 33.4, white)
	for _, x in { x0, x1 - 2 } do
		g:span(x, y0, 32, x + 2, y1, 35, white, FINE)
		g:span(x, y0, 0, x + 2, y1, 2.6, white, FINE)
	end
	for _, y in { y0 + 2.8, y1 - 4.2 } do
		g:span(x0, y, 31.4, x1, y + 0.8, 33, C.brass, FINE)
	end
	-- the end doors stand open against the wall
	for _, s in { -1, 1 } do
		local at = if s < 0 then x0 - 33 else x1
		g:span(at, y0 + 2, 0.6, at + 33, y1 - 3, 2, white, FINE)
		g:span(at + 3, y0 + 5, 1.8, at + 30, y1 - 6, 2.4, Kit.shade(inside, 0.95), FINE)
		for _, y in { y0 + 9, y1 - 10 } do
			g:cyl(v3(if s < 0 then x0 - 0.4 else x1 + 0.4, y, 2.6), 0.9, 4, C.brass, FINE)
		end
	end
	g:sculpt("halls", "mirrorcab", nil, { keep = { "Mirror" } })
	-- steam at the foot of the glass, and what a finger drew in it: a plane chasing a ring
	local steam: Look = { c = rgb(214, 230, 232), m = M.SmoothPlastic, r = 0.05 }
	for i = 0, 4 do
		g:egg(v3(13 + i % 2 * 4, 7 + i % 3 * 3, 0.5), v3(-57 + i * 8, y0 + 8, 35), steam, FINE)
	end
	local d = g:at(CFrame.new(-44, 101, 35.3) * CFrame.Angles(0, 0, 0.2))
	for _, s in { { -9, 0, 5, 0 }, { -1, 0, -5, 7 }, { -5, 7, -7, 7 }, { -7, 7, -5, 0 }, { -1, 0, -5, -6 }, { -9, 0, -11, 4 }, { 6, -3, 6, 3 } } do
		d:rod(v3(s[1], s[2], 0), v3(s[3], s[4], 0), 0.5, steam, FINE)
	end
	d:hoop(CFrame.new(16, 1, 0), 3.4, 0.9, 9, steam, FINE)
	for i = 0, 2 do
		d:ball(v3(15 + i, i % 2, 0), 0.5, steam, FINE)
	end
	-- upper shelf, seen through the middle: three groups and a gap
	local u = g:at(v3(0, 110.8, 0))
	P.bottle(u, v3(-55, 0, 12), 1.35, "shampoo", C.towelSun, C.coral, 0.2)
	P.bottle(u, v3(-46, 0, 8), 1.1, "jar", C.towelMint, C.porcelain)
	P.bottle(u, v3(-13, 0, 20), 1.35, "square", { c = rgb(58, 92, 78), m = M.SmoothPlastic, r = 0.12 }, C.brass, 0.1)
	P.bottle(u, v3(-3.6, 0, 16), 1.2, "jar", C.coral, C.porcelain, -0.2)
	P.bottle(u, v3(3.4, 0, 22), 0.9, "tube", C.porcelain, L.blue, 0.4)
	-- the tin of plasters, a plaster on its lid
	u:span(10, 0, 10, 24, 9, 20, L.red, FINE)
	u:span(9.6, 6.6, 9.6, 24.4, 7.4, 20.4, C.porcelain, FINE)
	local strip = u:at(CFrame.new(17, 3.5, 20) * CFrame.Angles(0, 0, 0.3))
	strip:box(v3(6.6, 2.4, 0.5), Vector3.zero, C.sand, FINE)
	for _, x in { -3.3, 3.3 } do
		strip:rod(v3(x, 0, -0.25), v3(x, 0, 0.25), 1.2, C.sand, FINE)
	end
	strip:box(v3(2.5, 2.2, 0.3), v3(0, 0, 0.3), Kit.shade(C.sand, 0.82), FINE)
	P.bottle(u, v3(40, 0, 12), 1.2, "pump", C.towelBlue, C.ink)
	P.towel(u, CFrame.new(58, 0, 14) * CFrame.Angles(0, -0.1, 0), 18, 6, 14, C.white, C.towelBlue)
	P.towel(u, CFrame.new(57, 6, 14) * CFrame.Angles(0, 0.12, 0), 16, 6, 13, C.towelRose)
	-- along the back of the tunnel, out of the way: cotton buds as a picket fence, night lights to follow
	local low = g:at(v3(0, y0 + 2.6, 0))
	for i = 0, 8 do
		local x = -16 + i * 4.6 + (if i % 3 == 0 then 0.8 else 0)
		low:rod(v3(x, 0, 3), v3(x + 0.6, 8.6 - i % 2, 2.4), 0.36, C.porcelain, FINE)
		low:egg(v3(1.5, 2.6, 1.5), v3(x + 0.6, 9 - i % 2, 2.4), if i == 5 then C.towelRose else C.foam, FINE)
	end
	for _, x in { -52, -34, 34, 62 } do
		low:cyl(v3(x, 0, 4), 2, 1.8, C.porcelain, FINE)
		low:egg(v3(1.3, 2.4, 1.3), v3(x, 2.8, 4), L.warm, FINE)
	end
	low:lamp(low:box(Vector3.one * 0.4, v3(4, 10, 10), C.clear, { shadow = false, name = "LampPool" }), 44, 1, rgb(255, 214, 160))
	-- globe lamps either side
	for _, x in { -112, 100 } do
		local s = k:group("GlobeLamp", v3(x, 108, 0))
		s:rod(v3(0, 0, 0), v3(0, 0, 1.4), 3.6, C.brass, FINE)
		s:rod(v3(0, 0, 1.4), v3(0, 1, 7), 1, C.brass, FINE)
		s:cyl(v3(0, 1, 7), 2.4, 2, C.brass, FINE)
		s:lamp(s:ball(v3(0, 7.4, 7), 5, L.shade, { shadow = false, light = true }), 48, 1.1, rgb(255, 222, 176))
	end
end

local function throne(k: Kit)
	local g = k:group("Throne", v3(126, 0, 0))
	local white, wood = C.porcelain, C.walnut
	g:cyl(v3(0, 0, 32), 12, 3, white, FINE)
	g:lathe(v3(0, 3, 32), { { 10, 3 }, { 8.4, 16 }, { 9.6, 4 }, { 12, 4 }, { 14.6, 4 } }, white)
	for i, p in { { 44, 19 }, { 49, 19.4 } } do
		g:hoop(CFrame.new(0, p[1] + 2.5, 32) * CFrame.Angles(math.pi / 2, 0, i * 0.1), p[2] - 2, 5.4, 16, Kit.shade(white, 0.95 + i * 0.015), FINE)
	end
	g:egg(v3(41, 33, 41), v3(0, 32, 32), white, FINE)
	g:cyl(v3(0, 20, 32), 18.6, 32.6, C.clear, { q = true, shadow = false })
	g:span(-7, 20, 0, 7, 40, 20, white, SOLID)
	-- a worn gilt line round the bowl, and a few knocks
	g:hoop(CFrame.new(0, 45.6, 32) * CFrame.Angles(math.pi / 2, 0, 0), 19.7, 0.7, 20, C.brass, FINE, 0, 318)
	P.chips(g, v3(13.6, 49, 46), v3(1, 0, 1), 3, 5)
	P.chips(g, v3(-14, 37, 45), v3(-1, 0, 1), 2, 3)
	-- seat, lid up
	g:hoop(CFrame.new(0, 53.4, 32) * CFrame.Angles(math.pi / 2, 0, 0), 16.4, 3.8, 18, wood, FINE)
	local lid = g:at(CFrame.new(0, 54, 13) * CFrame.Angles(rad(-9), 0, 0))
	lid:rod(v3(0, 18, -0.9), v3(0, 18, 0.9), 18.6, wood, P.SOLID)
	lid:rod(v3(0, 18, 0.8), v3(0, 18, 1.4), 15, Kit.shade(wood, 1.12), FINE)
	for _, x in { -7, 7 } do
		g:rod(v3(x - 2, 54, 13.4), v3(x + 2, 54, 13.4), 1.3, C.brass, FINE)
	end
	-- the famous whirlpool: clean, round and round
	g:cyl(v3(0, 48.6, 32), 14.4, 0.4, C.bath, { shadow = false, name = "WhirlWater" })
	g:cyl(v3(0, 48.7, 32), 2.4, 0.4, { c = rgb(10, 48, 58), m = M.SmoothPlastic, r = 0.2, t = 0.1 }, { shadow = false, name = "WhirlEye" })
	local last: Vector3? = nil
	for i = 0, 34 do -- one long curl of foam, round and in
		local a, r = i * 0.42, 13.2 - i * 0.32
		local p = v3(math.cos(a) * r, 49.05, 32 + math.sin(a) * r)
		if last then
			g:rod(last, p, 0.42, { c = C.foam.c, m = M.SmoothPlastic, t = 0.3 }, { shadow = false, name = "Swirl" })
		end
		last = p
	end
	g:box(Vector3.one * 0.4, v3(0, 50, 32), C.clear, { shadow = false, name = "WhirlSpot" })
	-- cistern on brackets, high up; its chain ends in a porcelain pear
	g:cyl(v3(0, 54, 5), 1.7, 53, C.brass, FINE)
	for _, y in { 60, 92 } do
		g:cyl(v3(0, y, 5), 2.6, 2, C.brassDark, FINE)
	end
	local c = g:at(v3(0, 7, 0)) -- high enough that a plane out of the mirror cabinet passes below it
	c:span(-17, 99, 1, 17, 117, 18, wood, SOLID)
	c:span(-18, 117, 0, 18, 119, 19.4, C.walnutDark, HULL)
	c:span(-18, 98, 0.4, 18, 100, 19, C.walnutDark, FINE)
	c:span(-13, 102.6, 17.8, 13, 114, 18.6, Kit.shade(wood, 1.14), FINE)
	P.sign(c, CFrame.new(0, 108.4, 18.8), 19, 6, C.brass, "THE THUNDERER", rgb(84, 52, 28))
	for _, x in { -13, 13 } do
		c:bar(v3(x, 98, 2), v3(x, 98, 16), 1.8, 1.6, C.brass, FINE)
		c:bar(v3(x, 86, 1.4), v3(x, 98, 14), 1.4, 1.4, C.brass, FINE)
	end
	c:rod(v3(14, 115, 9), v3(23, 116.4, 9), 0.7, C.brass, FINE)
	for i = 0, 11 do
		c:ball(v3(23, 115 - i * 3, 9), 0.6, C.brass, FINE)
	end
	c:egg(v3(4, 7.4, 4), v3(23, 78, 9), C.porcelain, FINE)
	-- General Rook has a post up there: a flag, a box
	P.sponge(c, CFrame.new(-1, 120, 11), v3(13, 2, 10), L.oakDark)
	c:rod(v3(-15, 119, 6), v3(-15.6, 137, 6), 0.4, C.brass, FINE)
	-- his colours: graphite cloth, wider than tall, and the tower off his cap (the same everywhere)
	local flag = c:at(CFrame.new(-9.2, 132.6, 6) * CFrame.Angles(0, 0.15, 0.04))
	flag:box(v3(12, 7, 0.3), Vector3.zero, Goods.BANNER, FINE)
	Goods.rook(flag, CFrame.new(0, 0.1, 0.15), 3.8)
	c:cyl(v3(13, 119, 7), 3.6, 5, C.towelBlue, FINE)
	c:cyl(v3(13, 124, 7), 3.9, 1, C.brass, FINE)
	-- the paper roll has gone boating
	local r = g:at(v3(-27, 58, 0))
	r:rod(v3(-5.4, 0, 5.4), v3(5.4, 0, 5.4), 4, C.white, FINE)
	r:rod(v3(-6.6, 0, 5.4), v3(6.6, 0, 5.4), 1, C.brass, FINE)
	r:bar(v3(-6.4, 0, 0.6), v3(-6.4, 0, 5.4), 1, 1, C.brass, FINE)
	r:bar(v3(6.4, 0, 0.6), v3(6.4, 0, 5.4), 1, 1, C.brass, FINE)
	local way = { v3(0, 0, 9.3), v3(0, -24, 9.9), v3(0.6, -37.2, 12), v3(2, -37.5, 24), v3(6, -37.4, 38), v3(4, -37.5, 52), v3(-4, -37.4, 64) }
	for i = 2, #way do
		r:box(v3(10.2, 0.24, (way[i] - way[i - 1]).Magnitude + 0.8), Kit.along(way[i - 1], way[i]), Kit.shade(C.white, 1 - i % 2 * 0.04), FINE)
	end
end

function North.build(root: Kit)
	local k = root:group("NorthWall", v3(0, 0, -165))
	vanity(k)
	sink(k)
	counterThings(k)
	cabinet(k)
	throne(k)
end

return North
