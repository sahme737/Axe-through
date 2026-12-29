--!strict
-- The bath: a copper tub as big as a harbour, with its plug, the ring on the chain, the curtain rail and a tap nobody turned off.
local Server = script.Parent.Parent.Parent
local Map = require(game:GetService("ReplicatedStorage").Shared.Maps.Bathroom)
local Kit = require(Server.House.Kit)
local P = require(script.Parent.Pieces)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rad = math.rad
local L, C = P.L, P.C
local FINE, HULL = P.FINE, P.HULL
local T = Map.Tub

local Tub = {}

-- Point on the oval at `r` from its spine; `a` in degrees, 0 = east end, 90 = towards the windows.
local function onOval(a: number, r: number, y: number): Vector3
	local c, s = math.cos(rad(a)), math.sin(rad(a))
	local x = if c > 0 then T.straight else -T.straight
	return v3(x + c * r, y, s * r)
end

local function paw(k: Kit, x: number, side: number)
	local g = k:group("LionFoot", CFrame.new(x, 0, side * 50) * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0))
	g:cyl(v3(0, 0, 3), 5, 41, C.clear, { q = true, shadow = false })
	local gold = C.brass
	g:egg(v3(14, 8, 15), v3(0, 3.6, 6), gold)
	for i = -1, 1 do
		g:egg(v3(4.6, 5.4, 7), v3(i * 4.4, 3, 12.6 - math.abs(i) * 1.4), gold)
		g:egg(v3(1.6, 1.8, 3), v3(i * 4.6, 2, 16 - math.abs(i) * 1.4), C.porcelain, FINE)
	end
	g:rod(v3(0, 5, 5), v3(0, 18, 1), 4.2, gold)
	g:rod(v3(0, 18, 1), v3(0, 32, 5), 4.8, gold)
	g:ball(v3(0, 18, 1), 4.7, gold)
	g:egg(v3(17, 14, 9), v3(0, 37, 7.6), gold)
	for i = -1, 1 do -- a shell on its shoulder
		g:egg(v3(3.4, 11, 2), CFrame.new(0, 33, 11.6) * CFrame.Angles(0, 0, -i * 0.5) * CFrame.new(0, 4, 0), C.brassDark, FINE)
	end
end

local function hull(k: Kit)
	local copper, dark = C.beaten, C.beatenDark
	local solid: Kit.Opts = { q = true }
	-- the belly: bands of beaten copper, each a little wider than the one below
	local rng = k.rng
	for i, b in { { 41, 47, 56, 5 }, { 47, 53, 59, 5 }, { 53, 60, 60.5, 5 }, { 60, 67, 61, 5.4 }, { 67, 73, 61, 6 } } do
		P.stadium(k, T.straight, b[3], b[4], b[1], b[2], Kit.shade(copper, ({ 0.84, 0.95, 1.02, 1.02, 1.05 })[i]), 11, solid)
	end
	for _, s in { { 53, 65.7 }, { 67, 67.1 } } do
		P.stadium(k, T.straight, s[2] - 0.6, 0.8, s[1] - 0.5, s[1] + 0.5, dark, 11, FINE)
	end
	-- rolled edges, so the belly reads as beaten round and not as stairs
	for i, s in { { 47, 61.4, 1.7 }, { 53, 63.7, 1.5 }, { 41.6, 60, 1.6 } } do
		P.ovalBar(k, s[1], T.straight, s[2], s[3], Kit.shade(copper, 0.86 + i * 0.03), 11, FINE)
	end
	for i = 0, 43 do
		local a = i * 360 / 44 + 3
		local p = onOval(a, 66.7, 63.4)
		k:ball(p, 0.75, C.brass, FINE)
	end
	for x = -40, 40, 10 do
		for _, s in { -1, 1 } do
			k:ball(v3(x + 3, 63.4, s * 66.7), 0.75, C.brass, FINE)
		end
	end
	-- green tears of old copper under the seams
	for _ = 1, 26 do
		local a, h = rng:NextNumber(0, 360), rng:NextNumber(3, 9)
		local p = onOval(a, 66.3, 67 - h / 2)
		k:box(v3(1, h, rng:NextNumber(0.8, 2.2)), CFrame.new(p) * CFrame.Angles(0, -rad(a), 0), C.patina, FINE)
	end
	-- enamel inside, rolled rim, floor
	P.stadium(k, T.straight, T.radius - 0.4, 1, T.floor + 7, 73, C.porcelain, 14, FINE)
	P.ovalBar(k, 74, T.straight, 64, 2.9, C.porcelain, 14, FINE)
	P.sheet(k, T.straight, 56.5, T.floor - 2, T.floor, C.porcelain, 6, FINE)
	P.ovalBar(k, 47, T.straight, 58, 1.8, C.porcelain, 11, FINE) -- the round corner between floor and side
	P.sheet(k, T.straight, 55, 40.8, 43, dark, 6, HULL)
	for _, x in { -46, 0, 46 } do
		paw(k, x, 1)
		paw(k, x, -1)
	end
	-- a hundred years of knocks: the enamel has chipped along the rim
	for _, c in { { 12, 7 }, { 38, 4 }, { 96, 5 }, { 141, 6 }, { 186, 8 }, { 204, 3 }, { 247, 6 }, { 292, 5 }, { 330, 7 } } do
		local a = c[1]
		local out = v3(math.cos(rad(a)), 0, math.sin(rad(a)))
		P.chips(k, onOval(a, 66.6, 74.6), out, 3.4, c[2])
		P.chips(k, onOval(a + 5, 64, 76.8), v3(0, 1, 0) + out * 0.1, 2.4, 3)
	end
	-- a tide line of old suds
	P.stadium(k, T.straight, T.radius - 0.7, 0.4, 64, 64.7, C.porcelainShade, 14, FINE)
end

local function plug(root: Kit, k: Kit)
	k:cyl(v3(0, T.floor, 0), 11, 0.3, C.brass, FINE)
	k:cyl(v3(0, T.floor + 0.1, 0), 8.6, 0.3, C.ink, FINE)
	for i = 0, 7 do -- the bottom slopes to the drain
		local a = i * math.pi / 4
		k:box(v3(9, 0.2, 0.6), CFrame.new(math.cos(a) * 17, T.floor + 0.05, math.sin(a) * 17) * CFrame.Angles(0, -a, 0), C.porcelainShade, FINE)
	end
	local g = root:group("BathPlug", k.cf)
	local body = g:cyl(v3(0, T.floor + 0.4, 0), 9.4, 2.2, L.red, FINE)
	g:cyl(v3(0, T.floor + 2.6, 0), 8, 1.4, Kit.shade(L.red, 0.85), FINE)
	g:cyl(v3(0, T.floor + 4, 0), 2.6, 0.6, C.brass, FINE)
	g:hoop(CFrame.new(0, T.floor + 6.4, 0), 2, 0.8, 8, C.brass, FINE)
	local y = T.floor + 8.8
	while y < 76.6 do
		g:ball(v3(math.sin(y * 0.16) * 0.5, y, 0), 0.95, C.brass, FINE)
		y += 2.1
	end
	g:rod(v3(0, T.floor + 8, 0), v3(0, 77.6, 0), 0.3, C.brassDark, FINE);
	(g.parent :: Model).PrimaryPart = body

	-- the ring: somebody tied a lifebelt into the chain
	local r = root:group("PlugChain", k.cf)
	local first: BasePart? = nil
	for i = 0, 15 do
		local a = i * math.pi / 8
		local belt = if i % 4 < 2 then C.porcelain else L.red
		local part = r:box(
			v3(4, 4.4, 7.2),
			CFrame.new(0, 97, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, 17.4, 0),
			belt,
			FINE
		)
		r:box(v3(5.2, 3.2, 7), CFrame.new(0, 97, 0) * CFrame.Angles(a, 0, 0) * CFrame.new(0, 17.4, 0), Kit.shade(belt, 0.92), FINE)
		first = first or part
	end
	for i = 0, 3 do -- rope round it
		local a = i * math.pi / 2 + math.pi / 4
		local c = CFrame.new(0, 97, 0) * CFrame.Angles(a, 0, 0)
		r:rod((c * CFrame.new(0, 19.8, 0)).Position, (c * CFrame.new(0, 15, 0)).Position, 3, L.wool, FINE)
	end
	r:hoop(CFrame.new(0, 119, 0), 2, 0.8, 8, C.brass, FINE)
	y = 121.6
	while y < 136 do
		r:ball(v3(math.sin(y * 0.2) * 0.4, y, 0), 0.95, C.brass, FINE)
		y += 2.1
	end
	-- a luggage label, for people who read
	local tag = r:at(CFrame.new(3.2, 126, 0) * CFrame.Angles(0, math.pi / 2, 0.18))
	P.sign(tag, CFrame.new(0, 0, 0), 11, 5.6, L.wool, "DO NOT PULL", Color3.fromRGB(176, 48, 40));
	(r.parent :: Model).PrimaryPart = first
end

local function rail(k: Kit)
	local g = k:group("CurtainRail")
	P.ovalBar(g, 138, T.straight, 55, 1.1, C.brass, 12, FINE)
	g:rod(v3(0, 138, -55), v3(0, 138, 55), 1.1, C.brass)
	for _, x in { -44, 44 } do
		for _, z in { -55, 55 } do
			g:rod(v3(x, 138, z), v3(x, 160, z), 0.7, C.brass, FINE)
			g:cyl(v3(x, 158.6, z), 3.4, 1.4, C.brass, FINE)
			g:ball(v3(x, 138, z), 1.9, C.brass, FINE)
		end
	end
	-- the curtain, pushed together by the windows: heavy canvas with a wet hem, one ring has come off
	local n = 11
	for i = 0, n do
		local drop = if i == 7 then 131 else 135
		local p = v3(-44 + i * 3.7, 0, 55.6 + (if i % 2 == 0 then 1.7 else -1.7))
		local look = C.white
		g:cyl(v3(p.X, 84 + math.sin(i * 1.7) * 1.4, p.Z), 3.3, drop - 84, Kit.shade(look, 0.94 + i % 3 * 0.04), { shadow = false, name = "Drape" })
		g:cyl(v3(p.X, 83.4, p.Z), 3.4, 9, Kit.shade(C.towelMint, 0.7), FINE)
		if i % 2 == 0 then
			g:hoop(CFrame.new(p.X, 137, 55) * CFrame.Angles(0, math.pi / 2, 0), 2, 0.5, 6, C.brass, FINE)
		end
	end
end

local function tap(k: Kit)
	local g = k:group("BathTap", v3(4, 0, 0))
	local brass, dark = C.brass, C.brassDark
	for _, x in { -9, 9 } do
		g:cyl(v3(x, 0, 76), 2.6, 86, C.copper)
		g:cyl(v3(x, 0, 76), 4.4, 2, brass, FINE)
		for _, y in { 22, 52, 84 } do
			g:cyl(v3(x, y, 76), 3.6, 2.4, brass, FINE)
		end
		g:cyl(v3(x, 86, 76), 4, 5, brass)
		-- cross handle with a porcelain button: hot is a sun, cold is a snowflake
		g:cyl(v3(x, 91, 76), 1.4, 5, brass, FINE)
		for i = 0, 1 do
			local a = i * math.pi / 2 + (if x > 0 then 0.5 else 0)
			local d = v3(math.cos(a), 0, math.sin(a)) * 6
			g:rod(v3(x, 97, 76) - d, v3(x, 97, 76) + d, 1.1, brass)
			g:ball(v3(x, 97, 76) - d, 1.9, C.porcelain, FINE)
			g:ball(v3(x, 97, 76) + d, 1.9, C.porcelain, FINE)
		end
		g:cyl(v3(x, 97.4, 76), 2.6, 1.4, C.porcelain, FINE)
		g:cyl(v3(x, 98.8, 76), 1.4, 0.3, if x < 0 then L.red else L.blue, FINE)
	end
	g:rod(v3(-9, 86, 76), v3(9, 86, 76), 3.2, brass)
	g:ball(v3(0, 86, 76), 5, brass)
	-- spout, and the water that started it all
	g:rod(v3(0, 86, 76), v3(0, 90, 64), 2.8, brass)
	g:ball(v3(0, 90, 64), 2.9, brass, FINE)
	g:rod(v3(0, 90, 64), v3(0, 85, 58.5), 2.9, brass)
	g:rod(v3(0, 85.4, 58.8), v3(0, 84.4, 57.8), 3.4, dark, FINE)
	g:cyl(v3(0, T.water, 57.6), 2, 22.4, C.fall, FINE)
	g:cyl(v3(0.3, T.water, 57.3), 1, 22, C.foam, FINE)
	P.suds(g, v3(0, T.water, 56), 13, 3, 9)
	g:box(Vector3.one * 0.4, v3(0, T.water + 1, 57), C.clear, { shadow = false, name = "SplashSpot" })
	-- the telephone shower on its cradle, off the hook of course
	g:rod(v3(0, 86, 78), v3(0, 104, 79), 1, brass, FINE)
	for _, x in { -4.4, 4.4 } do
		g:rod(v3(0, 104, 79), v3(x, 107.6, 79), 0.8, brass, FINE)
	end
	g:rod(v3(-9, 108.6, 79), v3(7, 109.4, 79), 1.3, C.porcelain, FINE)
	g:rod(v3(7, 109.4, 79), v3(11.6, 107, 77), 1.5, brass, FINE)
	g:rod(v3(11.2, 107.6, 77.4), v3(13, 104.6, 75.6), 4, brass, FINE)
	local hose = { v3(-9, 108.6, 79), v3(-15, 100, 81), v3(-17, 84, 82), v3(-13, 72, 81), v3(-6, 74, 80), v3(-2, 84, 78) }
	P.pipe(g, hose, 0.75, Kit.paint(C.brass, Color3.fromRGB(206, 190, 150)), nil, FINE)
end

local function overflow(k: Kit)
	-- the bath runs over: water down the copper
	local rng = k.rng
	for _, o in { { 172, 3, 9 }, { 214, 2, 7 }, { -62, 3, 6.4 }, { 26, 2, 8 }, { 118, 1, 10 } } do
		-- many thin runs of different widths, never one flat pane
		local n = o[2] * 3
		for i = 1, n do
			local a = o[1] + (i - (n + 1) / 2) * o[3] * 0.34 + rng:NextNumber(-0.5, 0.5)
			local w = o[3] * rng:NextNumber(0.2, 0.36)
			local out = 68.4 + i % 3 * 0.55
			local p, turn = onOval(a, out, 0), CFrame.Angles(0, -rad(a), 0)
			local top = 74.4 - (if i % 4 == 3 then 3 else 0)
			k:box(v3(0.6, top - Map.Water, w), CFrame.new(p.X, (top + Map.Water) / 2, p.Z) * turn, C.fall, FINE)
			if i % 2 == 1 then -- white water where it breaks over the rim
				local h = rng:NextNumber(9, 24)
				k:box(v3(0.4, h, w * 0.4), CFrame.new(p.X, top - h / 2, p.Z) * turn * CFrame.new(0.5, 0, 0), C.foam, FINE)
			end
			k:box(v3(7.4, 0.7, w), CFrame.new(onOval(a, 64.8, 76.9)) * turn, C.fall, FINE)
		end
		local base = onOval(o[1], 72, Map.Water)
		P.suds(k, base, 15, 2.6, 9)
		P.ripple(k, base, 11, 2)
		k:box(Vector3.one * 0.4, base + v3(0, 1, 0), C.clear, { shadow = false, name = "SplashSpot" })
	end
end

local function rimThings(k: Kit)
	-- soap mountains climbing over the ends
	P.suds(k, onOval(150, 63, 74), 34, 10, 26)
	P.suds(k, onOval(158, 74, 60), 16, 7, 9)
	P.suds(k, onOval(-28, 63, 74), 28, 8, 20)
	P.suds(k, onOval(-150, 64, 75), 15, 4, 9)
	-- two of the bath ducks
	P.duckling(k, CFrame.new(-34, 76.4, -64) * CFrame.Angles(0, -0.4, 0), 1.25)
	P.duckling(k, CFrame.new(-23, 76.4, -64) * CFrame.Angles(0, 0.2, 0), 1.05)
	-- a sponge, a long brush leaning in, a thermometer that says "nice"
	P.sponge(k, CFrame.new(onOval(48, 64, 79)) * CFrame.Angles(0.05, 0.6, 0), v3(15, 6, 10), C.sand)
	local foot, head = v3(28, 77, 66), v3(64, 86, 70)
	k:rod(foot, head, 1.1, C.pine, FINE)
	k:egg(v3(6, 3, 12), Kit.along(head, head + (head - foot).Unit * 9) * CFrame.new(0, 0, 0), C.pine, FINE)
	for i = 0, 3 do
		k:egg(v3(5, 4, 2.6), CFrame.new(head + (head - foot).Unit * (1 + i * 2.4) - v3(0, 2, 0)), L.wool, FINE)
	end
	local th = k:at(CFrame.new(76, T.water, -44) * CFrame.Angles(0.2, 0.7, 0.16))
	th:box(v3(4.4, 11, 2.4), v3(0, 3.6, 0), C.pine, FINE)
	th:rod(v3(0, -1, 1.4), v3(0, 7.6, 1.4), 0.6, C.porcelain, FINE)
	th:rod(v3(0, -1, 1.5), v3(0, 3.8, 1.5), 0.5, L.red, FINE)
	-- froth along the enamel
	local line: { Vector3 } = {}
	for i = 0, 24 do
		table.insert(line, onOval(90 + i * 7.5, T.radius - 1.4, T.water))
	end
	P.froth(k, line, 2.6, 6)
	line = {}
	for i = 0, 10 do
		table.insert(line, onOval(-84 + i * 10, T.radius - 1.4, T.water))
	end
	P.froth(k, line, 2.2, 8)
	-- old wake rings where the galleon has just been
	for i, p in { v3(-60, 0, 32), v3(-20, 0, -40), v3(70, 0, 24) } do
		P.ripple(k, p + v3(0, T.water, 0), 6 + i * 1.5, 2)
	end
end

function Tub.build(root: Kit)
	local k = root:group("Tub", v3(T.x, 0, T.z))
	hull(k)
	plug(root, k)
	local water = root:group("BathWater", v3(T.x, 0, T.z))
	local first = P.sheet(water, T.straight, T.radius, T.water - 0.4, T.water, C.bath, 9, { shadow = false, name = "Water" })
	P.sheet(water, T.straight, T.radius, T.water - 8, T.water - 0.2, C.clear, 6, { q = true, shadow = false, name = "WaterSolid" });
	(water.parent :: Model).PrimaryPart = first
	rail(k)
	tap(k)
	overflow(k)
	rimThings(k)
end

return Tub
