--!strict
-- Everything else in the bathroom: the squad's towel rack, the toothbrush lighthouse, Mount Towel, the window sills,
-- what hangs on the walls and what floats on the flood.
local Server = script.Parent.Parent.Parent
local Map = require(game:GetService("ReplicatedStorage").Shared.Maps.Bathroom)
local Kit = require(Server.House.Kit)
local Props = require(Server.House.Props)
local P = require(script.Parent.Pieces)
local SoftLight = require(game:GetService("ReplicatedStorage").Shared.SoftLight)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material
local L, C = P.L, P.C
local FINE, SOLID, HULL = P.FINE, P.SOLID, P.HULL
local WATER = Map.Water

local Harbour = {}

-- The launch deck: a brass luggage rack over the main door, laid with towels like a runway
local function rack(k: Kit)
	local g = k:group("LaunchRack", CFrame.new(210, 123, 38) * CFrame.Angles(0, -math.pi / 2, 0)) -- +z into the room, x = world z
	for _, x in { -40, -18, 17, 43 } do
		g:bar(v3(x, -12, 1), v3(x, -1, 24), 1.8, 1.8, C.brass, FINE)
		g:bar(v3(x, -1, 0), v3(x, -1, 27), 1.8, 2, C.brass, FINE)
		g:ball(v3(x, -1, 27.4), 1.6, C.brass, FINE)
	end
	for i = 0, 5 do
		g:rod(v3(-46, 0, 2 + i * 5), v3(47, 0, 2 + i * 5), 0.8, C.brass, FINE)
	end
	g:span(-46, -0.6, 0, 47, 0.6, 28, C.clear, HULL)
	-- the runway: a striped towel, "2" in the weave
	g:span(-16, 0.7, 0, 16, 1.4, 28.6, C.towelBlue, FINE)
	g:span(-16, -8, 27.6, 16, 1.4, 28.8, C.towelBlue, FINE)
	for i = 0, 3 do
		g:span(-0.8, 1.4, 2 + i * 7, 0.8, 1.5, 6 + i * 7, C.white, FINE)
	end
	for _, x in { -14, -12, 12, 14 } do
		g:span(x - 0.6, 1.4, 0, x + 0.6, 1.5, 28.6, C.white, FINE)
	end
	for i = -2, 2 do
		if i ~= 0 then
			g:span(i * 3.4 - 1, -5, 28.7, i * 3.4 + 1, 0, 29, C.white, FINE)
		end
	end
	-- the rest of the rack is still a towel rack
	P.towels(g, v3(-36, 0.6, 12), 17, 17, { C.towelRose, C.white }, 3, 1)
	P.towels(g, v3(36, 0.6, 12), 18, 18, { C.towelSun, C.towelMint }, 3.2, 1)
	P.hangTowel(g, 24, 36, 0.4, 27, 17, 10, C.towelRose, C.white)
	-- ground crew: one waving, one asleep, a windsock from a baby's sock
	P.pilot(g, CFrame.new(-27, 0.6, 25) * CFrame.Angles(0, math.pi, 0), 0.8, 3)
	g:rod(v3(46, 0, 25), v3(46, 15, 25), 0.4, C.pine, FINE)
	for i = 0, 3 do
		g:rod(v3(45.6 - i * 2.7, 14.4 - i * 0.7, 25 + i), v3(42.9 - i * 2.7, 13.7 - i * 0.7, 26 + i), 1.9 - i * 0.32, if i % 2 == 0 then L.red else C.white, FINE)
	end
end

local function lighthouse(k: Kit)
	-- an old milking stool stands in the flood
	local g = k:group("ToothbrushLighthouse", CFrame.new(-134, 0, 108) * CFrame.Angles(0, 0.3, 0))
	g:cyl(v3(0, 38, 0), 21, 4.4, C.pine, SOLID)
	g:cyl(v3(0, 42.4, 0), 20.4, 0.4, Kit.shade(C.pine, 1.1), FINE)
	g:cyl(v3(0, 36.6, 0), 18, 1.6, C.pineDark, FINE)
	for i = 0, 2 do
		local a = i * 2.094 + 0.5
		g:rod(v3(math.cos(a) * 21, 0, math.sin(a) * 21), v3(math.cos(a) * 12, 37, math.sin(a) * 12), 2.3, C.pineDark, HULL)
	end
	local m = g:at(v3(-4, 42.6, 3))
	-- the cup: a white enamel mug, blue at the rim, knocked about
	for i = 0, 4 do
		local a = i * 1.7 + 0.4
		P.chips(m, v3(math.cos(a), 0, math.sin(a)) * (9.5 - i * 0.3) + v3(0, 4 + i * 5.6, 0), v3(math.cos(a), 0, math.sin(a)), 1.6, 3)
	end
	for i = 0, 4 do
		m:cyl(v3(0, i * 6, 0), 9.6 - i * 0.3, 6.04, C.porcelain, if i == 0 then SOLID else { q = true })
	end
	m:hoop(CFrame.new(-10, 15, 0) * CFrame.Angles(0, 0, 0), 6.4, 2.4, 10, C.porcelain, FINE, 10, 170)
	m:cyl(v3(0, 29.6, 0), 8.9, 1.2, C.navy, FINE)
	m:cyl(v3(0, 30.7, 0), 7.8, 0.2, C.seaDeep, FINE)
	m:span(-2.6, 0.2, 9, 2.6, 7, 10, C.navy, FINE) -- a door
	m:ball(v3(1.4, 3.4, 10.1), 0.45, C.brass, FINE)
	for i, y in { 13, 20 } do
		m:rod(v3((i * 2 - 3) * 2, y, 8.4), v3((i * 2 - 3) * 2, y, 9.6), 1.6, C.navy, FINE)
	end
	-- a torch does the light; three brushes hold it up
	m:rod(v3(0, 24, 0), v3(0, 46, 0), 3.6, C.navy)
	m:cyl(v3(0, 46, 0), 5.2, 3, C.brass, FINE)
	m:lamp(m:cyl(v3(0, 49, 0), 4.6, 5, L.warm, { shadow = false, light = true, name = "Lantern" }), 54, 1.3, rgb(255, 226, 160))
	m:cyl(v3(0, 54, 0), 5.6, 1, C.brass, FINE)
	for i = 0, 3 do
		m:cyl(v3(0, 55 + i * 1.2, 0), 5 - i * 1.3, 1.24, C.brassDark, FINE)
	end
	m:ball(v3(0, 60.4, 0), 0.9, C.brass, FINE)
	P.toothbrush(m, v3(4, 27, 3), v3(17, 58, 9), 1.5, C.towelMint, v3(1, 0.2, 0.4))
	P.toothbrush(m, v3(-4, 27, 3), v3(-15, 53, 11), 1.3, C.coral, v3(-1, 0.2, 0.5))
	P.toothbrush(m, v3(0, 27, -5), v3(4, 55, -16), 1.4, C.towelBlue, v3(0, 0.2, -1))
	-- the keeper
	P.pilot(m, CFrame.new(13, 0, 7) * CFrame.Angles(0, 2.4, 0), 0.95, 3)
	P.froth(k, { v3(-156, WATER, 106), v3(-134, WATER, 128), v3(-112, WATER, 106), v3(-134, WATER, 86), v3(-156, WATER, 106) }, 3, 5)
end

local function mountTowel(k: Kit)
	local g = k:group("MountTowel", v3(-172, 0, -134))
	-- the foot of the mountain: big bath sheets, each heavier than the last person who folded them
	local looks = { C.white, C.towelBlue, C.towelMint, C.white, C.towelRose, C.towelSun, C.white }
	local y, w, d = 8, 52, 46
	for i, look in looks do
		local h = ({ 11, 9.6, 9, 8.4, 8, 7.4, 7 })[i]
		P.towel(
			g,
			CFrame.new((i * 5 % 4) - 1.6, y, (i * 3 % 5) - 2) * CFrame.Angles(0, ({ 0.04, -0.1, 0.12, -0.04, 0.2, -0.16, 0.1 })[i], 0),
			w,
			h,
			d,
			look,
			if i % 3 == 2 then C.white elseif i == 4 then C.coral else nil,
			true
		)
		y += h
		w -= 4.2
		d -= 3.6
	end
	-- climbers on a dental floss rope
	local rope = { v3(10, 69, 18), v3(20, 58, 21), v3(24, 46, 24), v3(27, 33, 26), v3(30, 21, 29) }
	for i = 2, #rope do
		g:rod(rope[i - 1], rope[i], 0.3, L.red, FINE)
	end
	P.pilot(g, CFrame.new(21.6, 53, 23) * CFrame.Angles(0.5, 0.2, 0), 0.9, 3.4)
	P.pilot(g, CFrame.new(26.4, 38, 26) * CFrame.Angles(0.5, 0.4, 0), 0.9, 3.4)
	g:rod(v3(-9, 68, -6), v3(-8, 84, -6), 0.4, C.pine, FINE)
	g:box(v3(9, 6, 0.3), CFrame.new(-3.4, 80, -6) * CFrame.Angles(0, 0.2, 0.06), C.white, FINE)
	P.froth(k, { v3(-198, WATER, -108), v3(-146, WATER, -108), v3(-144, WATER, -160) }, 3.4, 5)
end

local function radiator(k: Kit, x: number, n: number)
	local g = k:group("Radiator", v3(x, 0, 158))
	local iron: Look = { c = rgb(212, 204, 184), m = M.Metal, r = 0.05 }
	for i = 0, n - 1 do
		local u = (i - (n - 1) / 2) * 5
		g:cyl(v3(u, 5, -1.4), 1.9, 25, iron, FINE)
		g:cyl(v3(u, 5, 2.2), 1.9, 25, Kit.shade(iron, 0.85), FINE)
		g:egg(v3(4.4, 5, 8), v3(u, 30.4, 0.4), iron, FINE)
	end
	g:rod(v3(-n * 2.5, 8, 0), v3(n * 2.5 + 5, 8, 0), 1.2, C.copper, FINE)
	g:cyl(v3(n * 2.5 + 4, 8, 0), 1.2, 20, C.copper, FINE)
	g:ball(v3(n * 2.5 + 4, 29, 0), 2.2, C.porcelain, FINE)
	g:span(-n * 2.5, 4, -5, n * 2.5, 32, 6, C.clear, HULL)
end

local function windows(k: Kit)
	radiator(k, -98, 12)
	radiator(k, 122, 13)
	local y = 40
	local function at(x: number, z: number): Vector3
		return v3(x, y, z)
	end
	-- first window: holidays
	Props.plant(k, at(-140, 157), 1.35, "fern", C.towelBlue)
	local boat = k:group("ShipInBottle", at(-86, 157))
	boat:rod(v3(-9, 5, 0), v3(8, 5, 0), 4.6, { c = rgb(196, 226, 220), m = M.Glass, t = 0.62, r = 0.1 }, FINE)
	boat:rod(v3(8, 5, 0), v3(13, 5, 0), 2, { c = rgb(196, 226, 220), m = M.Glass, t = 0.62, r = 0.1 }, FINE)
	boat:rod(v3(12.6, 5, 0), v3(15, 5, 0), 1.6, C.pine, FINE)
	boat:egg(v3(10, 2.4, 3), v3(-1, 3.4, 0), C.walnut, FINE)
	boat:box(v3(0.4, 5, 3.4), v3(-2, 6, 0), C.white, FINE)
	boat:box(v3(0.4, 4, 3), v3(1.6, 5.6, 0), C.white, FINE)
	for _, x in { -6, 5 } do
		boat:box(v3(2, 2, 8), v3(x, 0.8, 0), C.walnutDark, FINE)
	end
	for i, s in { { -112, 155, 3.4 }, { -105, 158, 2.4 }, { -101, 154.6, 1.8 } } do -- shells
		local g = k:at(CFrame.new(s[1], y + 0.4, s[2]) * CFrame.Angles(-0.3, i * 0.7, 0))
		for j = -2, 2 do
			g:egg(v3(s[3] * 0.7, s[3] * 0.6, s[3] * 2.2), CFrame.Angles(0, j * 0.36, 0) * CFrame.new(0, s[3] * 0.2, -s[3]), Kit.shade(if i == 2 then C.towelRose else C.sand, 1 - (j % 2) * 0.08), FINE)
		end
	end
	-- second window: the squad's radio watch
	local r = k:group("Radio", CFrame.new(-14, y, 158) * CFrame.Angles(0, math.pi + 0.15, 0))
	r:span(-9, 0, -4, 9, 12, 4, C.coral, FINE)
	r:span(-7.6, 1.4, -4.4, 1, 10.6, -4, L.cream, FINE)
	for i = 0, 5 do
		r:span(-7, 2.4 + i * 1.4, -4.6, 0.4, 3 + i * 1.4, -4.3, C.brassDark, FINE)
	end
	r:rod(v3(5, 7.6, -5), v3(5, 7.6, -4), 2.4, C.brass, FINE)
	r:rod(v3(5, 2.8, -5), v3(5, 2.8, -4), 1.2, L.cream, FINE)
	r:rod(v3(7, 12, 2), v3(16, 30, 3), 0.3, L.steel, FINE)
	Props.plant(k, at(39, 158), 1.2, "snake", C.porcelain)
	-- third window: a wash bag and a jug; somebody was drying a stamp collection
	Props.flowers(k, at(116, 157.6), 1.05, rgb(150, 74, 64), rgb(206, 184, 150))
	for i = 0, 3 do
		k:box(v3(4, 0.2, 3.2), CFrame.new(72 + i * 4.7, y + 0.2, 155 + i % 2 * 2) * CFrame.Angles(0, i * 0.3, 0), if i % 2 == 0 then C.sand else C.white, FINE)
	end
	-- net curtains tied back, one blown loose
	for i, w in { { -105 - 46, 0 }, { 5 + 46, 1 }, { 115 + 46, 0 } } do
		local x = w[1]
		local g = k:group("Curtain", v3(x, 0, 160))
		for j = 0, 3 do
			g:cyl(v3((j - 1.5) * 3, 54 + i * 2, j % 2), 2.1, 86 - i * 2, Kit.shade(C.towelMint, 0.86 + j % 2 * 0.1), { shadow = false, name = "Drape" })
		end
		g:box(v3(14, 3, 6), v3(0, 76, 0), C.brass, FINE)
	end
	for _, w in { -105, 5, 115 } do
		k:rod(v3(w - 54, 141, 160), v3(w + 54, 141, 160), 1, C.brass, FINE)
		for _, s in { -54, 54 } do
			k:ball(v3(w + s, 141, 160), 2.2, C.brass, FINE)
		end
	end
end

local function walls(k: Kit)
	-- west wall, seen on the way home: robes on hooks beside the door
	local w = k:at(CFrame.new(-200, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)) -- local x = -z
	w:span(18, 103, 0, 58, 106, 1.6, C.trim, FINE)
	for i = 0, 4 do
		w:rod(v3(22 + i * 8, 104.4, 1), v3(22 + i * 8, 105.6, 5), 0.8, C.brass, FINE)
		w:ball(v3(22 + i * 8, 105.8, 5), 1.1, C.porcelain, FINE)
	end
	local function robe(x: number, top: number, long: number, look: Look, trim: Look)
		local g = w:at(v3(x, top, 3.4))
		for i = -1, 1 do
			g:box(v3(5.2, long, 3.4), CFrame.new(i * 4.4, -long / 2, math.abs(i) * -0.7) * CFrame.Angles(0, i * 0.3, i * 0.05), Kit.shade(look, 1 - math.abs(i) * 0.06), { shadow = false, name = "Drape" })
		end
		g:box(v3(1.6, long * 0.9, 1), CFrame.new(-1.4, -long * 0.46, 2) * CFrame.Angles(0, 0, 0.06), trim, FINE)
		g:box(v3(14, 1.8, 4.6), v3(0, -long * 0.46, 0.1), trim, FINE)
		g:egg(v3(11, 6, 5), v3(0, -1.6, 0), look, FINE)
		for _, s in { -1, 1 } do
			g:rod(v3(s * 5, -3, 0), v3(s * 8.4, -long * 0.42, 1), 2.4, look, FINE)
			g:rod(v3(s * 8.3, -long * 0.4, 1), v3(s * 8.6, -long * 0.46, 1.1), 2.7, trim, FINE)
		end
	end
	robe(28, 104, 50, C.towelRose, C.white)
	robe(50, 104, 36, C.towelSun, C.towelBlue)
	-- pictures up on the plaster: lines of a ship on faded blueprint paper
	P.picture(w, 92, 124, 30, 20, C.brass, P.paint(58, 78, 92, 0), -2, function(p)
		local ink = P.paint(176, 186, 180, 0)
		p:box(v3(24, 0.3, 0.2), v3(0, -2, 0), ink, FINE)
		for i = 0, 6 do
			p:box(v3(0.2, 6 - math.abs(i - 3) * 0.7, 0.2), v3(-9 + i * 3, -4 + math.abs(i - 3) * 0.3, 0), ink, FINE)
		end
		p:box(v3(19, 0.3, 0.2), v3(0, -7, 0), ink, FINE)
		p:rod(v3(-9.5, -7, 0), v3(-12, -2, 0), 0.15, ink, FINE)
		p:rod(v3(9.5, -7, 0), v3(12, -2, 0), 0.15, ink, FINE)
		for _, x in { -6, 1, 7 } do
			p:box(v3(0.3, 10, 0.2), v3(x, 3, 0), ink, FINE)
			p:box(v3(5, 0.2, 0.2), v3(x, 5, 0), ink, FINE)
			p:box(v3(6, 0.2, 0.2), v3(x, 1.4, 0), ink, FINE)
		end
	end)
	local e = k:at(CFrame.new(210, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)) -- local x = z
	P.picture(w, 4, 128, 34, 18, C.walnut, P.paint(120, 170, 196), 2, function(p) -- "Storm in a bathtub", oil
		for i = 0, 3 do
			p:egg(v3(13, 5, 0.5), CFrame.new(-13 + i * 8.4, -7 + i % 2 * 2, 0) * CFrame.Angles(0, 0, 0.2 - i % 2 * 0.4), Kit.shade(C.navy, 1 + i * 0.12), FINE)
		end
		p:box(v3(12, 3.6, 0.7), CFrame.new(1, -2.4, 0.2) * CFrame.Angles(0, 0, 0.2), C.walnutDark, FINE)
		p:box(v3(7, 9, 0.5), CFrame.new(0.4, 4.2, 0.2) * CFrame.Angles(0, 0, 0.2), C.white, FINE)
		p:cyl(v3(11, 5.4, 0), 2.6, 0.5, C.sand, FINE)
	end)
	Props.clock(w, -46, 134, 9, C.brass)
	-- towel ring rail by the bath, a towel, and a boiler gauge with opinions
	e:rod(v3(16, 78, 6), v3(56, 78, 6), 1, C.brass, FINE)
	for _, x in { 17, 55 } do
		e:rod(v3(x, 78, 0), v3(x, 78, 6), 1, C.brass, FINE)
	end
	P.hangTowel(e, 22, 44, 78, 6, 36, 28, C.towelBlue, C.sand)
	P.pipe(e, { v3(134, 0, 3), v3(134, 74, 3), v3(152, 86, 3), v3(152, 141, 3) }, 2, C.copper, C.brass, FINE)
	P.pipe(e, { v3(141, 0, 3), v3(141, 66, 3), v3(159, 78, 3), v3(159, 141, 3) }, 1.5, C.copper, C.brass, FINE)
	P.gauge(e, CFrame.new(134, 58, 6), 5, -60)
	-- rules of the house, amended
	local n = k:at(CFrame.new(-146, 122, -165))
	n:box(v3(30, 20, 1.2), v3(0, 0, 0.6), C.porcelain, FINE)
	P.sign(n, CFrame.new(0, 0, 1.5), 27, 17, C.porcelain, "NO SPLASHING", rgb(38, 62, 92))
end

local function floating(k: Kit)
	local y = WATER
	local rng = k.rng
	-- a raft of lolly sticks; its crew has a fishing rod and no luck
	local raft = k:group("LollyRaft", CFrame.new(-150, y, 30) * CFrame.Angles(0, 0.5, 0.02))
	for i = 0, 5 do
		raft:box(v3(26 - i % 2 * 2, 1.2, 3.4), v3(i % 2, 0.5, -9 + i * 3.6), Kit.shade(C.pine, 0.94 + i % 3 * 0.05), FINE)
	end
	raft:box(v3(3, 1, 22), v3(-8, 1.5, 0), C.pine, FINE)
	raft:box(v3(3, 1, 22), v3(8, 1.5, 0), C.pine, FINE)
	raft:rod(v3(0, 1, 0), v3(0, 24, 0), 0.7, C.pine, FINE)
	raft:box(v3(12, 13, 0.3), CFrame.new(0.4, 15, 0.8) * CFrame.Angles(0.12, 0, 0), C.white, FINE)
	raft:box(v3(12.1, 3, 0.4), CFrame.new(0.4, 15, 0.8) * CFrame.Angles(0.12, 0, 0), C.navy, FINE)
	P.pilot(raft, CFrame.new(9, 1.6, 6) * CFrame.Angles(0, -2, 0), 1, 1)
	raft:rod(v3(11, 5, 8), v3(20, 13, 15), 0.25, C.pine, FINE)
	raft:rod(v3(20, 13, 15), v3(20.6, 0, 15.6), 0.08, C.porcelain, FINE)
	P.ripple(k, v3(-150, y, 30), 16, 2)
	-- one of the bath ducks has drifted off
	P.duckling(k, CFrame.new(-70, y - 0.4, -119) * CFrame.Angles(0, 1.2, 0), 1.2)
	-- soap, a drowned riding boot, a bottle with a message
	P.soap(k, CFrame.new(-112, y - 1.4, 60) * CFrame.Angles(0, 0.8, 0.06), 1.2, C.towelMint)
	local boot = k:group("Boot", CFrame.new(-20, y - 3, -118) * CFrame.Angles(0.5, 2, 0.24))
	boot:cyl(v3(0, 2, 0), 5, 15, L.leatherDark, FINE)
	boot:cyl(v3(0, 16, 0), 5.5, 2, L.leather, FINE)
	boot:cyl(v3(0, 17.8, 0), 4.6, 0.4, C.ink, FINE)
	boot:egg(v3(10, 8, 17), v3(0, 3, -4), C.walnutDark, FINE)
	-- loofah and nail brush, gone to sea
	k:rod(v3(92, y + 0.6, 146), v3(108, y + 0.4, 152), 3, C.sand, FINE)
	k:box(v3(17, 3, 6), CFrame.new(-32, y + 0.8, 150) * CFrame.Angles(0, 0.7, 0.04), C.walnut, FINE)
	k:box(v3(15, 2.4, 5), CFrame.new(-32, y - 1.4, 150) * CFrame.Angles(0, 0.7, 0.04), C.white, FINE)
	local post = k:group("BottlePost", CFrame.new(-176, y, 88) * CFrame.Angles(0, 0.7, 0.16))
	post:rod(v3(-7, 0.4, 0), v3(5, 0.4, 0), 3.4, { c = rgb(150, 210, 180), m = M.Glass, t = 0.5, r = 0.1 }, FINE)
	post:rod(v3(5, 0.4, 0), v3(9.6, 0.4, 0), 1.5, { c = rgb(150, 210, 180), m = M.Glass, t = 0.5, r = 0.1 }, FINE)
	post:rod(v3(9.4, 0.4, 0), v3(11.6, 0.4, 0), 1.3, C.pine, FINE)
	post:rod(v3(-5, 0.2, 0), v3(3, 0.6, 0), 1.7, C.sand, FINE)
	-- suds in the corners, froth along the walls
	P.suds(k, v3(-190, y, -20), 24, 7, 16)
	P.suds(k, v3(200, y, 152), 34, 11, 24)
	P.suds(k, v3(148, y, -152), 20, 6, 13)
	P.suds(k, v3(20, y, -30), 18, 4, 10)
	P.froth(k, { v3(-199, y, 0), v3(-199, y, 165), v3(210, y, 164) }, 3, 9)
	P.froth(k, { v3(-140, y, -164), v3(100, y, -164) }, 3, 9)
	P.froth(k, { v3(209, y, -10), v3(209, y, 160) }, 3, 9)
	for _, x in { 6, 52, 98 } do
		for _, z in { -14, 90 } do
			P.froth(k, { v3(x - 8, y, z - 6), v3(x + 8, y, z - 6), v3(x + 8, y, z + 8), v3(x - 8, y, z + 8) }, 2.4, 4)
		end
	end
	for _ = 1, 26 do -- crumbs of foam drifting about
		local p = v3(rng:NextNumber(-185, 200), y, rng:NextNumber(-110, 150))
		if not (p.X > -66 and p.X < 170 and p.Z > -30 and p.Z < 106) then
			k:egg(v3(rng:NextNumber(2, 6), 0.6, rng:NextNumber(1.6, 3.6)), CFrame.new(p + v3(0, 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), C.foam, FINE)
		end
	end
	-- soap bubbles in the air, never in a row
	local air = k:group("Bubbles"):fine()
	for _, b in
		{
			{ -96, 74, 96, 5 },
			{ -104, 92, 104, 3 },
		}
	do
		P.bubble(air, v3(b[1], b[2], b[3]), b[4])
	end
end

local function motherDuck(root: Kit)
	-- Graphics draws her; this is what planes bump into
	local seat = Map.Op.duckSeat[1]
	local g = root:group("MotherDuckSolid", seat)
	local body = g:ball(v3(0, 18, 0), 27, C.clear, { q = true, shadow = false })
	g:ball(v3(4, 56, 12), 16, C.clear, { q = true, shadow = false });
	(g.parent :: Model).PrimaryPart = body
	P.ripple(root, seat, 36, 2)
	P.froth(root, { seat + v3(-33, 0, 0), seat + v3(-22, 0, 26), seat + v3(4, 0, 34), seat + v3(28, 0, 20), seat + v3(33, 0, -6), seat + v3(18, 0, -30), seat + v3(-14, 0, -32), seat + v3(-33, 0, 0) }, 3.4, 5)
end

local function lights(k: Kit)
	-- chandelier for a bathroom: a brass anchor ring with five globes
	local g = k:group("Chandelier", v3(62, 0, -70))
	g:rod(v3(0, 156, 0), v3(0, 143, 0), 0.8, C.brass, FINE)
	g:ball(v3(0, 141, 0), 3.6, C.brass, FINE)
	g:hoop(CFrame.new(0, 140, 0) * CFrame.Angles(math.pi / 2, 0, 0), 15, 1.6, 14, C.brass, FINE)
	for i = 0, 4 do
		local a = i * 1.2566
		local p = v3(math.cos(a) * 15, 140, math.sin(a) * 15)
		g:rod(v3(0, 141, 0), p, 0.7, C.brass, FINE)
		g:cyl(p, 2, 2, C.brass, FINE)
		g:ball(p + v3(0, 5, 0), 3.6, L.shade, { shadow = false, light = true })
	end
	g:poolLamp(v3(0, 132, 0), 60, 0.9, rgb(255, 226, 184))
	-- soft fill: warm by the door, cool light thrown up by the water
	k:poolLamp(v3(-150, 104, 20), 60, 0.7, rgb(255, 226, 184))
	k:poolLamp(v3(150, 40, -70), 52, 0.7, rgb(96, 196, 196))
	k:poolLamp(v3(-126, 36, -20), 54, 0.7, rgb(96, 196, 196))
	k:poolLamp(v3(40, 34, 128), 50, 0.6, rgb(96, 196, 196))
	k:poolLamp(v3(52, 30.5, 38), 44, 0.9, rgb(80, 190, 190)) -- the tunnel under the bath glows
	-- the dawn that comes through the frosted panes
	for _, x in { -105, 5, 115 } do
		k:poolLamp(v3(x, 92, 134), 60, 1.2, rgb(255, 176, 98))
	end
	for i, p in { v3(-105, 90, 150), v3(5, 90, 150), v3(115, 90, 150), v3(-75, 160, 60) } do -- where sunbeams start
		k:box(Vector3.one * 0.4, p, C.clear, { shadow = false, name = "SunSpot" }):SetAttribute("Wide", if i == 4 then 80 else 78)
	end
	-- shafts of low sun in the steam, from the panes down along the sun's own direction. They end above the water (the last number: its height) and before the north wall: seen
	-- through the lens a beam in the water stops in a hard line. The two over the bath begin higher up, or they would be short
	local from = k:box(Vector3.one * 0.4, v3(0, 0, 0), C.clear, { shadow = false, name = "SunShafts" })
	local sun = v3(-0.42, -0.26, -0.87)
	for i, s in { { -106, 104, 150, 20, WATER }, { 6, 122, 150, 15, Map.Tub.water }, { 114, 118, 150, 17, Map.Tub.water }, { -68, 158, 60, 30, WATER } } do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		local top = v3(s[1], s[2], s[3])
		local shaft: SoftLight.Shaft = { name = "SunShaft", color = rgb(255, 196, 124), near = s[4], far = s[4] * 1.7, most = 0.3 - i % 3 * 0.04 }
		local foot, wide = SoftLight.land(top, top + sun * math.min((s[2] - s[5]) / 0.26, (s[3] + 150) / 0.87), shaft, s[5] + 1)
		shaft.far = wide
		a0.CFrame, a1.CFrame = CFrame.new(top), CFrame.new(foot)
		a0.Parent, a1.Parent = from, from
		SoftLight.beam(from, a0, a1, shaft)
	end
	for _, p in { v3(-20, 64, 38), v3(110, 64, 20) } do
		k:box(Vector3.one * 0.4, p, C.clear, { shadow = false, name = "SteamSpot" })
	end
	for _, p in { v3(-96, 24, 100), v3(170, 24, -90), v3(-40, 72, 60) } do
		k:box(Vector3.one * 0.4, p, C.clear, { shadow = false, name = "BubbleSpot" })
	end
end

function Harbour.build(root: Kit)
	rack(root)
	lighthouse(root)
	mountTowel(root)
	windows(root)
	walls(root)
	floating(root)
	motherDuck(root)
	lights(root)
end

return Harbour
