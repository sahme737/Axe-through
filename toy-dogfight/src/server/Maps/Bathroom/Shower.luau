--!strict
-- The shower corner: a brass rain rose as wide as a dinner table, and a waterfall with a secret behind it.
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
local WATER = Map.Water

local Shower = {}

function Shower.build(root: Kit)
	local k = root:group("ShowerCorner")
	-- half wall towards the throne, tiled, with a glass block window and a niche
	local x0, x1, z0, z1 = 154, 160, -165, -120 -- short: planes come round its end on the way to the hole
	k:span(x0, 0, z0, x1, 96, z1, C.seaDark, P.SOLID)
	k:span(x0 - 1, 96, z0, x1 + 1, 98.4, z1 + 1, L.marble, HULL)
	k:cyl(v3((x0 + x1) / 2, 0, z1), 4.4, 99, C.trim)
	k:ball(v3((x0 + x1) / 2, 102, z1), 5, C.brass)
	for _, s in { { CFrame.new(x0, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), -1 }, { CFrame.new(x1, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 1 } } do
		local w = k:at(s[1] :: CFrame)
		local a, b = z0, z1
		if s[2] == 1 then
			a, b = -z1, -z0
		end
		P.tiles(w, a, b, WATER, 95, 13.4, 10.7, C.seaDark, Kit.shade(C.seaDark, 0.7), 0.2)
	end
	-- glass blocks, morning light behind them
	for i = 0, 2 do
		for j = 0, 1 do
			local z, y = -154 + i * 12.4, 60 + j * 13
			k:box(v3(7.6, 11.6, 11.6), v3(157, y, z), { c = Color3.fromRGB(178, 226, 226), m = Enum.Material.SmoothPlastic, r = 0.2 }, FINE)
			k:box(v3(8, 7.6, 7.6), v3(157, y, z), C.mirrorShine, FINE)
		end
	end
	-- pipework: thermostat, riser, a long arm to the rose
	P.pipe(k, { v3(172, 40, -163), v3(172, 122, -163), v3(172, 140, -156), v3(184, 143, -132) }, 1.8, C.brass, C.brassDark, FINE)
	P.pipe(k, { v3(172, 52, -163), v3(194, 52, -163), v3(194, 30, -163), v3(194, 22, -163) }, 1.4, C.copper, C.brass, FINE)
	k:rod(v3(172, 52, -164), v3(172, 52, -158), 6, C.brass, FINE)
	k:rod(v3(172, 52, -158), v3(172, 52, -157), 4.8, C.porcelain, FINE)
	k:bar(v3(172, 52, -156.6), v3(176, 58, -156.6), 1.6, 1, C.brassDark, FINE)
	P.gauge(k, CFrame.new(194, 66, -163.4), 5, 70)
	P.bottle(k, v3(157, 98.4, -157), 1.3, "shampoo", C.towelRose, C.sand, 1.4)
	P.bottle(k, v3(157, 98.4, -147), 1.1, "pump", C.towelMint, C.porcelain, 1.7)
	P.sponge(k, CFrame.new(157, 101, -134) * CFrame.Angles(0, 0.3, 0), v3(8, 5, 11), C.towelSun)

	local g = root:group("Shower", v3(185, 0, -131))
	local rose = g:cyl(v3(0, 134, 0), 22, 2.4, C.brass, { q = true, shadow = false })
	g:cyl(v3(0, 136.4, 0), 17, 2, C.brass, FINE)
	g:cyl(v3(0, 138.4, 0), 6, 3, C.brassDark, FINE)
	g:ball(v3(0, 142.6, 0), 3.4, C.brass, FINE)
	g:cyl(v3(0, 133.6, 0), 20.6, 0.5, C.brassDark, FINE)
	for r, n in { [6] = 5, [12] = 9, [18] = 14 } do
		for i = 1, n do
			local a = i / n * math.pi * 2 + r
			g:cyl(v3(math.cos(a) * r, 133.2, math.sin(a) * r), 0.7, 0.5, C.porcelain, FINE)
		end
	end
	-- the water: a loose curtain of ribbons, open on the side of the hole
	for i = 0, 10 do
		local a = rad(18 + i * 29.5)
		local w = ({ 7, 4, 8.6, 5, 6.4 })[i % 5 + 1]
		local r = 18.6 + i % 3
		g:box(v3(0.7, 133 - WATER, w), CFrame.new(math.cos(a) * r, (133 + WATER) / 2, math.sin(a) * r) * CFrame.Angles(0, -a, 0), C.fall, { shadow = false, name = "FallSheet" })
		if i % 2 == 0 then
			g:box(
				v3(0.4, 60 + i % 4 * 12, 0.9),
				CFrame.new(math.cos(a) * (r + 0.6), 60 + i % 3 * 16, math.sin(a) * (r + 0.6)) * CFrame.Angles(0, -a, 0),
				C.foam,
				FINE
			)
		end
	end
	P.suds(g, v3(0, WATER, 0), 52, 8, 34)
	P.suds(g, v3(-10, WATER, 26), 24, 4, 11)
	P.ripple(g, v3(-4, WATER, 4), 22, 2)
	g:box(Vector3.one * 0.4, v3(0, 128, 0), C.clear, { shadow = false, name = "FallSpot" })
	g:box(Vector3.one * 0.4, v3(0, WATER + 3, 0), C.clear, { shadow = false, name = "SteamSpot" });
	(g.parent :: Model).PrimaryPart = rose
	-- the squad's sign beside the hole: paint on a broken tile
	local s = k:at(CFrame.new(209.2, 96, -132) * CFrame.Angles(0, -math.pi / 2, 0))
	s:box(v3(15, 10, 1), CFrame.Angles(0, 0, 0.08), C.porcelain, FINE)
	for _, l in { { -5, 0, 4.6, 0 }, { 4.6, 0, 1.6, 2.8 }, { 4.6, 0, 1.6, -2.8 } } do
		s:bar(v3(l[1], l[2], 0.7), v3(l[3], l[4], 0.7), 0.3, 1.2, L.red, FINE)
	end
end

return Shower
