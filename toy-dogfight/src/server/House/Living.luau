--!strict
-- Living room: x 64..384, z -120..120. Fireplace and flue on the east wall, television and books to the north,
-- sofa in the middle, piano and gramophone by the hall, window ledge with the railway to the south.
local Art = require(script.Parent.Art)
local Heroes = require(script.Parent.Heroes)
local Kit = require(script.Parent.Kit)
local Mess = require(script.Parent.Mess)
local Props = require(script.Parent.Props)
local Railway = require(script.Parent.Railway)
local Sculpt = require(game:GetService("ReplicatedStorage").Shared.Sculpt)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local M = Enum.Material
local Living = {}

-- The road-map carpet every child had. The runway points at the sofa. Local z- is the television side.
local function town(r: number, g: number, b: number): Look
	return { c = rgb(r, g, b), m = M.Carpet }
end
local function rug(root: Kit)
	local k = root:group("Rug", v3(224, 0.1, 0))
	local FLAT: Kit.Opts = { shadow = false }
	local grass, road, dash = town(112, 124, 98), town(150, 143, 134), town(214, 202, 174)
	local function flat(x0: number, z0: number, x1: number, z1: number, y: number, look: Look)
		k:span(x0, 0, z0, x1, y, z1, look, FLAT)
	end
	local function round(x: number, z: number, radius: number, y: number, look: Look)
		k:cyl(v3(x, 0, z), radius, y, look, FLAT)
	end
	-- grass with a bound edge; the corner by the bookcase lost its fight with a foot and lies folded
	flat(-68, -62, 88, 62, 0.3, grass)
	flat(-88, -42, -68, 62, 0.3, grass)
	local edge = town(70, 48, 56)
	flat(-88, 60.4, 88, 62.6, 0.36, edge)
	flat(-68, -62.6, 88, -60.4, 0.36, edge)
	flat(86.4, -62, 88.6, 62, 0.36, edge)
	flat(-88.6, -42, -86.4, 62, 0.36, edge)
	k:wedge(v3(0.3, 20, 20), CFrame.new(-78, 0.15, -52) * CFrame.Angles(0, 0, math.pi / 2), grass, FLAT)
	k:wedge(
		v3(0.5, 19.4, 19.4),
		CFrame.new(-77.6, 1.1, -51.6) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0.05, 0, 0),
		town(150, 136, 110),
		FLAT
	)
	-- darker field, pond with an island, a beach
	k:cyl(v3(-24, 0, 44), 13, 0.34, town(98, 112, 84), FLAT)
	k:cyl(v3(-10, 0, 50), 9, 0.335, town(98, 112, 84), FLAT)
	for i, p in { { -74, 38, 9 }, { -64, 40, 11 }, { -56, 36, 7.4 } } do
		round(p[1], p[2], p[3] + 1.6, 0.34 + i * 0.01, town(186, 162, 116))
	end
	for i, p in { { -74, 38, 9 }, { -64, 40, 11 }, { -56, 36, 7.4 } } do
		round(p[1], p[2], p[3], 0.42 + i * 0.01, town(88, 118, 126))
	end
	round(-66, 41, 3, 0.5, grass)
	-- roads
	flat(-68, -48, 86.4, -40, 0.42, road)
	flat(56, -40, 64, 60.4, 0.41, road)
	flat(-24, -2, 56, 6, 0.4, road)
	flat(-28, -2, -20, 60.4, 0.41, road)
	flat(-20, 28, 56, 35, 0.4, road)
	round(60, -44, 14, 0.44, road) -- the roundabout
	round(60, -44, 6.4, 0.52, town(98, 112, 84))
	for i = 0, 11 do
		local x = -64 + i * 10.4
		if x < 44 then
			flat(x, -44.4, x + 5, -43.6, 0.5, dash)
		end
	end
	for i = 0, 8 do
		flat(59.6, -26 + i * 9.6, 60.4, -21 + i * 9.6, 0.5, dash)
	end
	for i = 0, 5 do
		flat(-14 + i * 11.4, 31.1, -9 + i * 11.4, 31.9, 0.5, dash)
	end
	for i = 0, 3 do -- zebra crossing; a biscuit is crossing
		flat(42 + i * 2.6, -48, 43.4 + i * 2.6, -40, 0.5, dash)
	end
	-- car park, one car left over by the shop
	flat(68, -22, 84, 8, 0.42, Kit.shade(road, 0.86))
	flat(64, -9, 68, -4, 0.41, road)
	for i = 0, 4 do
		flat(74, -21 + i * 6.8, 84, -20.5 + i * 6.8, 0.5, dash)
	end
	-- six houses seen from above, roofs in two halves
	for _, h in
		{
			{ -56, -55, 13, 8, 150, 82, 66 },
			{ -38, -54.6, 9, 9, 178, 142, 84 },
			{ -6, -55, 16, 7.6, 122, 78, 70 },
			{ 26, -54.6, 10, 9, 168, 120, 78 },
			{ 76, 22, 12, 14, 150, 82, 66 },
			{ 6, 16, 14, 10, 178, 142, 84 },
		}
	do
		local x, z, w, d = h[1], h[2], h[3], h[4]
		local roof = town(h[5], h[6], h[7])
		flat(x - w / 2, z - d / 2, x + w / 2, z, 0.46, roof)
		flat(x - w / 2, z, x + w / 2, z + d / 2, 0.46, Kit.shade(roof, 0.82))
		flat(x + w * 0.2, z - d * 0.3, x + w * 0.2 + 1.6, z - d * 0.3 + 1.6, 0.54, town(74, 58, 56))
	end
	for i, p in { { -48, -34 }, { 34, -35 }, { 48, 16 }, { 76, 44 }, { 40, 50 }, { -40, 54 }, { 70, 54 } } do -- trees
		round(p[1], p[2], 2.6 + i % 3 * 0.8, 0.44, town(74 + i % 2 * 14, 98 + i % 2 * 10, 62))
	end
	-- the runway, aimed at the sofa
	local way = k:at(CFrame.new(-50, 0, -8) * CFrame.Angles(0, rad(-17), 0))
	local tar = town(92, 90, 90)
	way:span(-27, 0, -8, 27, 0.48, 8, tar, FLAT)
	for _, s in { -1, 1 } do
		way:span(-26, 0, s * 7.2, 26, 0.54, s * 6.7, dash, FLAT)
		for i = 0, 2 do
			way:span(-25, 0, s * (1 + i * 1.9), -19, 0.55, s * (2 + i * 1.9), dash, FLAT)
		end
	end
	for i = 0, 3 do
		way:span(-3 + i * 7.6, 0, -0.5, 1.6 + i * 7.6, 0.55, 0.5, dash, FLAT)
	end
	-- "12", read by whoever lands
	way:span(-15.6, 0, -4, -8.6, 0.56, -2.8, dash, FLAT)
	for _, x in { -15.6, -12.7, -9.8 } do
		way:span(x, 0, 0, x + 1.2, 0.56, 4, dash, FLAT)
	end
	way:span(-14.4, 0, 0, -12.7, 0.56, 1.2, dash, FLAT)
	way:span(-11.5, 0, 2.8, -9.8, 0.56, 4, dash, FLAT)
	-- one biscuit on the roundabout, bitten
	k:cyl(v3(60.6, 0.5, -43.6), 4.4, 1.1, { c = rgb(196, 140, 78), m = M.Sand })
	k:cyl(v3(60.6, 1.6, -43.6), 3.6, 0.12, { c = rgb(172, 116, 60), m = M.Sand }, FLAT)
	k:box(v3(1.6, 0.8, 1.2), CFrame.new(52, 0.9, -46) * CFrame.Angles(0, 0.6, 0), { c = rgb(196, 140, 78), m = M.Sand })
end

-- Chesterfield. Local: centre on the floor, faces -z, `w` wide. `lift` is the clearance under it.
local function sofa(root: Kit, at: CFrame, w: number, lift: number, look: Look, name: string, seats: number): Kit
	local k = root:group(name, at)
	local d = 36
	local h = w / 2
	local dark = Kit.shade(look, 0.84)
	for _, x in { -h + 5, h - 5 } do
		for _, z in { -d / 2 + 4, d / 2 - 4 } do
			k:lathe(
				v3(x, 0, z),
				{ { 1.4, 1.2 }, { 1.1, lift * 0.3 }, { 2.1, lift * 0.3 }, { 1.7, lift * 0.4 - 1.2 } },
				L.walnut,
				{ q = true }
			)
		end
	end
	local y = lift
	k:span(-h + 1, y, -d / 2 + 1, h - 1, y + 7, d / 2 - 1, look, { q = true })
	k:span(-h + 0.6, y - 0.4, -d / 2 + 0.6, h - 0.6, y + 1, d / 2 - 0.6, L.walnut)
	-- seat cushions with rolled fronts
	local arm = 9
	local sw = (w - arm * 2) / seats
	for i = 0, seats - 1 do
		local x0 = -h + arm + i * sw + 0.3
		local x1 = x0 + sw - 0.6
		k:span(x0, y + 7, -d / 2 + 2.4, x1, y + 12.6, d / 2 - 9, look, { q = true })
		k:rod(v3(x0, y + 9.8, -d / 2 + 2.6), v3(x1, y + 9.8, -d / 2 + 2.6), 2.8, look)
		k:egg(v3(x1 - x0, 3, d - 14), v3((x0 + x1) / 2, y + 12.6, -4), look)
	end
	-- back and arms: box with a fat roll on top
	k:span(-h + 2, y + 6, d / 2 - 10, h - 2, y + 26, d / 2 - 1.4, look, { q = true })
	k:rod(v3(-h + 1.4, y + 26.4, d / 2 - 5), v3(h - 1.4, y + 26.4, d / 2 - 5), 5, look, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * (h - 0.7), y + 4, -d / 2 + 1.7, s * (h - 8), y + 20, d / 2 - 2, look, { q = true })
		k:rod(v3(s * (h - 4), y + 20, -d / 2 + 1), v3(s * (h - 4), y + 20, d / 2 - 2), 4.6, look, { q = true })
		k:rod(v3(s * (h - 4), y + 20, -d / 2 + 0.6), v3(s * (h - 4), y + 20, -d / 2 + 1.1), 3.4, dark)
		k:ball(v3(s * (h - 4), y + 20, -d / 2 + 0.6), 0.7, L.brass)
		for i = 0, 4 do
			k:ball(v3(s * (h - 4), y + 14 - i * 2.4, -d / 2 + 1.3), 0.4, L.brass)
		end
	end
	-- seams: piping round the fronts of the arms, along the back roll and under the cushions, and tacks along the frame
	local seam = Kit.shade(look, 0.62)
	for _, s in { -1, 1 } do
		k:hoop(CFrame.new(s * (h - 4), y + 20, -d / 2 + 0.7), 4.4, 0.5, 10, seam, { shadow = false })
		k:rod(v3(s * (h - 0.6), y + 16, -d / 2 + 1.5), v3(s * (h - 0.6), y + 2, -d / 2 + 1.5), 0.25, seam, { shadow = false })
		k:rod(v3(s * (h - 8), y + 16, -d / 2 + 1.5), v3(s * (h - 8), y + 2, -d / 2 + 1.5), 0.25, seam, { shadow = false })
	end
	k:rod(v3(-h + 9, y + 21.8, d / 2 - 9.4), v3(h - 9, y + 21.8, d / 2 - 9.4), 0.3, seam, { shadow = false })
	k:rod(v3(-h + 9, y + 7, -d / 2 + 0.7), v3(h - 9, y + 7, -d / 2 + 0.7), 0.35, seam, { shadow = false })
	-- deep buttons
	local cols = math.floor((w - arm * 2) / 8)
	for r = 0, 1 do
		for c = 0, cols - 1 - r do
			local x = (c - (cols - 1 - r) / 2) * 8
			k:ball(v3(x, y + 16 + r * 5.4, d / 2 - 10.3), 0.8, seam)
			for _, s in if r == 0 then { -1, 1 } else {} do
				k:box(
					v3(0.25, 7.2, 0.3),
					CFrame.new(x + s * 2, y + 18.7 + r * 0.4, d / 2 - 10.05) * CFrame.Angles(0, 0, rad(-s * 36)),
					seam,
					{ shadow = false }
				)
			end
		end
	end
	return k
end

local function pillow(k: Kit, at: CFrame, s: number, look: Look)
	-- plump middle, thin square edge with piped corners
	k:egg(v3(s * 1.04, s * 1.04, s * 0.46), at, look)
	k:box(v3(s * 0.84, s * 0.84, s * 0.16), at, Kit.shade(look, 0.9))
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			k:ball((at * CFrame.new(x * s * 0.42, y * s * 0.42, 0)).Position, s * 0.07, Kit.shade(look, 0.8))
		end
	end
end

local SOFA_LIFT = 18.8 -- room to fly underneath: Layout.Secrets
local function seating(root: Kit)
	local k = sofa(root, CFrame.new(224, 0, 32), 112, SOFA_LIFT, L.leather, "Sofa", 3)
	local s = k:at(v3(0, SOFA_LIFT - 14.6, 0)) -- things lying on it were placed for a lower sofa
	-- knitted throw over one arm
	for i = 0, 6 do
		local look = if i % 2 == 0 then L.linen else Kit.paint(L.linen, rgb(150, 176, 164))
		s:rod(v3(-52, 34.8, -14 + i * 3), v3(-52, 34.8, -11 + i * 3), 5, look)
		s:span(-57.2, 17, -14 + i * 3, -56.2, 34.8, -11 + i * 3, look)
	end
	k:sculpt("seats", "sofa")
	-- reading chair by the books
	local chair =
		sofa(root, CFrame.new(302, 0, -62) * CFrame.Angles(0, rad(140), 0), 46, 7, Kit.paint(L.velvet, rgb(150, 108, 66)), "Armchair", 1)
	pillow(chair, CFrame.new(0, 26, 3) * CFrame.Angles(rad(-18), 0, 0.1), 13, L.linen)
	chair:sculpt("seats", "armchair")
	-- coffee table
	local c = root:group("CoffeeTable", v3(224, 0, -22))
	c:span(-31, 14.6, -12, 31, 17, 12, L.oak, { q = true })
	c:span(-30, 12.4, -11, 30, 14.6, 11, Kit.shade(L.oak, 0.82))
	for _, x in { -27, 27 } do
		for _, z in { -8.6, 8.6 } do
			c:lathe(v3(x, 0, z), { { 1.2, 2 }, { 1.8, 4 }, { 1.4, 6.6 } }, L.oak, { q = true })
		end
	end
	c:span(-28, 3.4, -9.4, 28, 4.6, 9.4, Kit.shade(L.oak, 0.9))
	local made = c:sculpt("living", "coffee")
	Props.bookStack(c, v3(-12, 4.6, 0), 3, 14, 10)
	local pile = c:group("Books"):smash("Living_books")
	local h = Props.bookStack(pile, v3(-17, 17, -2), 3, 15, 11, true)
	Props.teacup(pile, v3(-17, 17 + h, -2), 0.6)
	for i = 0, if made then -1 else 3 do -- biscuits: the mesh has its own
		c:cyl(v3(-4 + (i % 2) * 4.6, 17 + math.floor(i / 3), -7 - (i % 3) * 1.4), 2, 0.8, { c = rgb(212, 156, 88), m = M.Sand })
	end
	Heroes.paintJar(c, CFrame.new(1.4, 17, 3) * CFrame.Angles(0, 0.2, 0), 0.62)

	-- the console behind the sofa carries the railway
	local n = root:group("Console")
	n:span(148, 28, 52, 292, 30, 66, L.walnut, { q = true })
	n:span(150, 25, 53, 290, 28, 65, L.walnut, { q = true })
	for i = 0, 5 do
		Props.panel(n:at(CFrame.new(0, 0, 65)), 151 + i * 23.2, 172.6 + i * 23.2, 25.2, 27.8, 0, L.walnut, 0.7)
		n:ball(v3(161.8 + i * 23.2, 26.5, 66.6), 0.6, L.brass)
	end
	for _, x in { 152, 288 } do
		for _, z in { 54.4, 63.6 } do
			n:lathe(v3(x, 0, z), { { 1, 5 }, { 1.4, 1 }, { 1.1, 12 }, { 1.6, 1.4 }, { 1.3, 5.6 } }, L.walnut, { q = true })
		end
	end
	n:sculpt("living", "console")
	-- drum table inside the railway curve
	local g = Railway.GamesTable
	local r = root:group("GamesTable", v3(g.x, 0, g.z))
	r:cyl(v3(0, 28.4, 0), g.r, 1.6, L.mahogany, { q = true })
	r:cyl(v3(0, 24.6, 0), g.r - 1.4, 3.8, Kit.shade(L.mahogany, 0.85), { q = true })
	r:cyl(v3(0, 29.96, 0), g.r - 2.4, 0.08, Kit.paint(L.velvet, rgb(84, 128, 100)))
	r:lathe(Vector3.zero, { { 5, 3 }, { 3, 5 }, { 4.4, 6 }, { 3.2, 8 }, { 6, 2.6 } }, L.mahogany, { q = true })
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.6
		local dir = v3(math.cos(a), 0, math.sin(a))
		r:bar(dir * 3 + v3(0, 6, 0), dir * 17 + v3(0, 1.4, 0), 3, 2.6, L.mahogany)
		r:ball(dir * 17 + v3(0, 1.4, 0), 1.8, L.brass)
		r:rod(dir * (g.r - 1.6) + v3(0, 26.4, 0), dir * (g.r - 0.9) + v3(0, 26.4, 0), 0.9, L.brass)
	end
end

local function fireplace(root: Kit)
	local k = root:group("Fireplace", Kit.wallFrame(v3(384, 0, 0), -Vector3.xAxis)) -- local x = z, z = distance from the wall
	local out = L.forest
	local face, inner = 46, 41 -- breast front, inside of its front wall
	-- chimney breast: front with the hearth and the upper niche, sides with the log store and upper niches
	k:wall(-40, 40, 0, 120, inner, face, { { -24, 0, 24, 40 }, { -18, 76, 18, 108 } }, out)
	for _, s in { -1, 1 } do
		local side = k:at(CFrame.new(s * 40, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0)) -- local x = distance from the wall
		local z0, z1 = if s < 0 then -4 else 0, if s < 0 then 0 else 4
		local holes = { { 4, 76, 38, 108 } }
		if s < 0 then
			table.insert(holes, { 4, 2, 38, 50 })
		end
		side:wall(0, inner, 0, 120, z0, z1, holes, out)
		for _, h in holes do -- a painted edge round the holes, all but flush: nothing to catch the light from the front
			k:span(s * 40, h[2] - 1.6, h[1] - 1.6, s * 40.12, h[2], h[3] + 1.6, L.forestTrim, { shadow = false })
			k:span(s * 40, h[4], h[1] - 1.6, s * 40.12, h[4] + 1.6, h[3] + 1.6, L.forestTrim, { shadow = false })
			k:span(s * 40, h[2], h[1] - 1.6, s * 40.12, h[4], h[1], L.forestTrim, { shadow = false })
			k:span(s * 40, h[2], h[3], s * 40.12, h[4], h[3] + 1.6, L.forestTrim, { shadow = false })
		end
	end
	-- sooty brick inside
	k:span(-36, 0, 0, 36, 118, 0.8, L.soot, { q = true })
	k:span(-36, 0, 0, 36, 1.4, face, L.slate, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * 36, 40, 1, s * 35.4, 74, inner, L.soot)
		k:span(s * 36, 108, 1, s * 35.4, 118, inner, L.soot)
	end
	k:span(36, 0, 1, 35.4, 40, inner, L.soot)
	k:span(-36, 40, inner, 36, 74, inner - 0.6, L.soot)
	for i = 0, 8 do -- iron rungs for the sweep, up the back
		k:rod(v3(-4, 24 + i * 9, 2.2), v3(4, 24 + i * 9, 2.2), 0.5, L.iron)
	end
	-- fire basket, logs and embers, low at the back
	local f = k:group("Fire", v3(0, 1.4, 9))
	for _, x in { -13, 13 } do
		f:rod(v3(x, 0, 5), v3(x, 9, 5), 0.8, L.iron)
		f:ball(v3(x, 10, 5), 1.5, L.brass)
		f:rod(v3(x, 2, 5), v3(x, 2, -6), 0.7, L.iron)
	end
	for i = 0, 4 do
		f:rod(v3(-13, 2 + i * 1.3, 5), v3(13, 2 + i * 1.3, 5), 0.35, L.iron)
	end
	f:egg(v3(24, 4, 9), v3(0, 3, 0), L.ember, { name = "FireEmbers" })
	local bark: Look = { c = rgb(104, 74, 54), m = M.Wood }
	f:rod(v3(-11, 5, -2), v3(10, 5.4, 1), 2.1, bark)
	f:rod(v3(-9, 5, 2.6), v3(11, 6, -2), 1.9, bark)
	f:rod(v3(-6, 8.2, -1), v3(8, 8, 2), 1.7, bark)
	for i = 0, 6 do
		f:egg(
			v3(2.4, 4.4 + (i % 3) * 1.6, 1.6),
			v3(-9 + i * 3, 8.6 + (i % 2), 0.6 - (i % 3)),
			if i % 2 == 0 then L.ember else Kit.paint(L.ember, rgb(255, 186, 74)),
			{ name = "Flame" }
		)
	end
	f:sculpt("living", "grate", nil, { keep = { "FireEmbers", "Flame" } })
	local glow = f:ball(v3(0, 9, 4), 0.5, L.ember, { name = "FireLight" })
	local light = f:lamp(glow, 60, 2.2, rgb(255, 140, 62), true)
	light:SetAttribute("RoomLight", nil) -- the fire stays fire-coloured
	light.Name = "FireLight"

	-- marble surround, mantel and hearth
	local m = L.marble
	local from = k:mark()
	for _, s in { -1, 1 } do
		k:span(s * 24, 1.4, face, s * 33, 40, face + 3, m, { q = true })
		k:span(s * 25.6, 6, face + 3, s * 31.4, 36, face + 3.8, m)
		k:span(s * 23, 0, face, s * 34, 5, face + 4.4, m)
		k:span(s * 24.6, 36, face, s * 32.4, 44, face + 6, m)
		k:rod(v3(s * 28.5, 41, face + 6), v3(s * 28.5, 41, face + 6.6), 2.4, m)
	end
	k:span(-33, 40, face, 33, 44, face + 3.6, m, { q = true })
	k:span(-9, 40.4, face + 3.6, 9, 43.6, face + 4.6, m)
	k:span(-37, 44, 38, 37, 45.4, face + 8, m, { q = true })
	k:span(-38.6, 45.4, 40, 38.6, 47, face + 9.6, m, { q = true })
	k:span(-33.8, 0, face, 33.8, 2, face + 20, L.slate, { q = true })
	k:span(-35, 0, face, 35, 1, face + 21, m)
	-- fender rail and tools
	k:rod(v3(-30, 5, face + 19), v3(30, 5, face + 19), 0.6, L.brass)
	for _, x in { -30, -10, 10, 30 } do
		k:rod(v3(x, 2, face + 19), v3(x, 5, face + 19), 0.45, L.brass)
	end
	k:sculpt("living", "hearth", nil, { from = from })
	local tools = k:group("FireTools", v3(39, 0, face + 7))
	tools:lathe(Vector3.zero, { { 3.6, 1 }, { 0.6, 25 } }, L.brass)
	tools:ball(v3(0, 27, 0), 1.3, L.brass)
	for _, s in { -1, 1 } do
		tools:rod(v3(s * 2.4, 5, 0), v3(s * 2, 23, 0), 0.4, L.iron)
		tools:box(v3(3, 4, 0.7), v3(s * 2.4, 5, 0), L.iron)
	end
	-- on the mantel: clock in the middle and candles
	local top = k:group("Mantel", v3(0, 47, face + 4))
	Props.candle(top, v3(-11, 0, 0), 0.9)
	Props.candle(top, v3(11, 0, 0), 0.9)
	Art.fish(k:at(CFrame.new(0, 0, face)), 0, 66, 0)
	-- frame round the front niche
	for _, s in { -1, 1 } do
		k:span(s * 18, 74.4, face, s * 19.8, 109.6, face + 1.4, L.white)
	end
	k:span(-19.8, 108, face, 19.8, 109.8, face + 1.4, L.white)
	k:span(-21, 74, face, 21, 76, face + 3, L.white)
	k:span(-41, 115, inner - 0.4, 41, 120, face + 3, L.white)
	-- log basket by the hearth
	local basket = k:group("Logs", v3(56, 0, 26))
	basket:lathe(Vector3.zero, { { 9, 2 }, { 10, 8 }, { 10.6, 1.6 } }, { c = rgb(164, 118, 70), m = M.WoodPlanks }, { q = true })
	for i = 0, 5 do
		local x, y = -8 + (i % 3) * 5, 12 + math.floor(i / 3) * 3.4
		basket:rod(v3(x, y, -7), v3(x + 2, y + 1, 8), 2, if i % 2 == 0 then bark else L.oakDark)
	end
end

-- What stands on one shelf, a .. e wide, 11 high. Books fill two thirds of the case; the rest is what the family put down.
local SETS = { v = rgb(150, 70, 62), w = rgb(82, 116, 104), x = rgb(82, 98, 138), y = rgb(178, 136, 82) }
local function shelf(k: Kit, a: number, e: number, y: number, what: string)
	local mid = (a + e) / 2
	if SETS[what] then
		Props.volumes(k, a, e - k.rng:NextNumber(0, 3), y, 2, 8.6, 10, SETS[what])
	elseif what == "books" then
		Props.books(k, a, e - k.rng:NextNumber(1, 6), y, 2, 9.4, 10.6)
	elseif what == "half" then
		Props.books(k, a, mid + 1, y, 2, 9.4, 10.4)
		Props.bookStack(k, v3(mid + 8, y, 7.4), 2, 10, 8)
	elseif what == "ship" then
		local g = k:group("ShipInBottle", v3(mid, y, 7.6))
		for _, x in { -6, 5 } do
			g:span(x, 0, -2.6, x + 1.6, 1.4, 2.6, L.oak)
		end
		g:rod(v3(-9, 4.8, 0), v3(6.6, 4.8, 0), 4, L.glassJar)
		g:rod(v3(6.6, 4.8, 0), v3(10.6, 4.8, 0), 1.5, L.glassJar)
		g:rod(v3(10, 4.8, 0), v3(12, 4.8, 0), 1.3, L.oakLight)
		g:egg(v3(14, 1.6, 6), v3(-1.4, 2, 0), town(62, 104, 120))
		g:egg(v3(8, 2.4, 2.2), v3(-1.4, 3.2, 0), L.oakDark)
		for i, x in { -3.4, 0.6 } do
			g:rod(v3(x, 3.4, 0), v3(x, 8, 0), 0.16, L.oakDark)
			g:box(v3(0.2, 3 - i * 0.4, 2.6), v3(x + 0.4, 6, 0), L.cream)
		end
	elseif what == "foot" then -- a plaster foot, from the family skier. It has been signed.
		local plaster = Kit.paint(L.china, rgb(214, 208, 194))
		k:cyl(v3(mid - 3, y, 6.4), 2.9, 10, plaster)
		k:egg(v3(12.6, 5, 6), v3(mid + 1, y + 2.5, 6.6), plaster)
		for i = 0, 3 do
			k:ball(v3(mid + 7.2, y + 1.6, 4.6 + i * 1.3), 0.8 - i * 0.06, { c = rgb(206, 160, 130), m = M.SmoothPlastic })
		end
		k:box(v3(3.4, 0.4, 0.2), CFrame.new(mid - 3, y + 7, 9.3) * CFrame.Angles(0, 0, 0.3), L.blue)
		k:box(v3(2, 0.4, 0.2), CFrame.new(mid - 2.6, y + 5.4, 9.3) * CFrame.Angles(0, 0, -0.2), L.red)
		Props.books(k, a, mid - 8, y, 2, 9.4, 10)
	elseif what == "boot" then -- where a mouse would live
		local hide = Kit.paint(L.leather, rgb(112, 74, 46))
		k:cyl(v3(mid - 2, y + 0.8, 7), 3, 8.6, hide)
		k:egg(v3(12, 5.4, 6), v3(mid + 2.4, y + 2.9, 7), hide)
		k:span(mid - 5, y, 4.2, mid + 8, y + 0.9, 9.8, L.black)
		k:cyl(v3(mid - 2, y + 9, 7), 3.3, 0.9, L.linen)
		k:egg(v3(2.6, 3.2, 0.3), v3(mid + 3, y + 2.6, 9.95), L.black) -- the front door
		for i = 0, 2 do
			k:bar(v3(mid - 0.6, y + 5 + i * 1.3, 10), v3(mid + 1.2, y + 5.6 + i * 1.3, 9.4), 0.3, 0.3, L.cream)
		end
		Props.canister(k, v3(e - 5, y, 7), 2.6, 6.6, "blue")
	elseif what == "games" then
		local h = 0
		for i, c in { rgb(74, 98, 112), rgb(170, 82, 62), rgb(196, 154, 82), rgb(88, 116, 92) } do
			local hh = 1.5 + i % 2 * 0.5
			local box: Look = { c = c, m = M.SmoothPlastic }
			local at = CFrame.new(mid + 2 + math.sin(i * 2) * 1.1, y + h + hh / 2, 7.4) * CFrame.Angles(0, math.sin(i * 3) * 0.1, 0)
			k:box(v3(17 - i, hh, 11), at, box)
			k:box(v3(9, 0.7, 0.1), at * CFrame.new(-1, 0, 5.52), L.cream, { shadow = false })
			h += hh
		end
		k:box(Vector3.one * 1.7, CFrame.new(mid + 1, y + h + 0.85, 8) * CFrame.Angles(0, 0.5, 0), L.china)
		k:lathe(v3(mid + 5, y + h, 7), { { 0.9, 0.6 }, { 0.5, 1.2 } }, L.red)
	elseif what == "pilot" then -- off duty
		local g = k:group("SleepingPilot", v3(mid + 1, y, 7.6))
		g:box(v3(17, 1, 8), v3(0, 0.5, 0), Kit.paint(L.linen, rgb(120, 134, 142)))
		g:egg(v3(5, 2.4, 6), v3(-6.6, 2, 0), L.cream)
		g:ball(v3(-5.4, 3.6, 0.4), 2.1, { c = rgb(214, 170, 136), m = M.SmoothPlastic })
		g:egg(v3(3.6, 4.4, 4.6), v3(-6.2, 3.9, 0.3), L.leatherDark)
		for _, z in { -0.4, 1.1 } do
			g:rod(v3(-3.9, 4.8, z), v3(-4.2, 5.3, z), 0.8, L.brass)
		end
		g:egg(v3(12, 4, 6.6), v3(2.4, 2.4, 0), Kit.paint(L.linen, rgb(172, 86, 66)))
		for _, z in { -1.3, 1.4 } do
			g:egg(v3(1.8, 3, 1.8), v3(8.6, 2.6, z), L.black)
		end
	else -- "gap": two books and a lot of dust
		Props.books(k, a + 1, a + 9, y, 2, 9.4, 9)
		k:box(v3(1.6, 8.4, 7), CFrame.new(a + 11.6, y + 4.1, 6.4) * CFrame.Angles(0, 0, rad(20)), Kit.paint(L.leather, rgb(74, 88, 80)))
		k:ball(v3(e - 6, y + 2, 7.4), 2, L.brass)
	end
end

local function bookcase(root: Kit, x0: number, x1: number, bays: number, whats: { string })
	local k = root:group("Bookcase", v3(0, 0, -120))
	local look = L.walnut
	local d, top = 15, 102
	local made = Sculpt.has("library", "bay")
	local from = k:mark()
	local function case() -- what was just drawn is in the mesh
		if made then
			k:strip(from)
		end
	end
	k:span(x0 + 0.1, 0.1, 0, x1 - 0.1, top, 1, Kit.shade(look, 0.7), { q = true })
	k:span(x0, 0, 0, x1, 24, d + 2, look, { q = true })
	k:span(x0 - 0.6, 24, 0, x1 + 0.6, 25.4, d + 3, look)
	k:span(x0 - 0.6, 0, 0, x1 + 0.6, 4, d + 2.8, look)
	local w = (x1 - x0) / bays
	for b = 0, bays do
		local x = math.clamp(x0 + b * w, x0 + 0.8, x1 - 0.8)
		k:span(x - 0.8, 25.4, 0, x + 0.8, top, d, look, { q = true })
		k:span(x - 1.2, 25.4, d, x + 1.2, top, d + 0.7, look)
	end
	case()
	for b = 0, bays - 1 do
		local a, e = x0 + b * w + 0.8, x0 + (b + 1) * w - 0.8
		local mid = (a + e) / 2
		from = k:mark()
		Props.panel(k, a + 0.6, mid - 0.2, 5, 23.4, d + 2, look, 2.2)
		Props.panel(k, mid + 0.2, e - 0.6, 5, 23.4, d + 2, look, 2.2)
		Props.knob(k, mid - 1.6, 15, d + 3.2)
		Props.knob(k, mid + 1.6, 15, d + 3.2)
		case()
		for s = 0, 5 do
			local y = 25.4 + s * 12.7
			from = k:mark()
			if s > 0 then
				k:span(a, y - 1, 1, e, y, d - 0.4, look, { q = true })
				case()
			end
			shelf(k, a, e, y, whats[b * 6 + s + 1])
		end
	end
	from = k:mark()
	k:span(x0 - 1, top, 0, x1 + 1, top + 1.6, d + 1.6, look, { q = true })
	k:span(x0 - 2, top + 1.6, 0, x1 + 2, top + 2.8, d + 2.8, look)
	case()
	for b = 0, bays - 1 do
		from = k:mark()
		k:sculpt("library", "bay", v3(x0 + b * w, 0, 0), { from = from, size = v3(w / 30, 1, 1) })
	end
end

local function television(root: Kit)
	local k = root:group("Television", v3(224, 0, 0))
	local toys = { L.red, L.blue, L.yellow, L.green }
	-- long low cabinet, standing out from the wall
	k:span(-46, 4, -100, 46, 18.6, -78, L.walnut, { q = true })
	k:span(-47, 18.6, -101, 47, 20, -77, L.walnut, { q = true })
	for _, x in { -42, 42 } do
		for _, z in { -97, -81 } do
			k:lathe(v3(x, 0, z), { { 1, 2 }, { 1.4, 2 } }, L.brass)
		end
	end
	for i = 0, 3 do
		local a = -45 + i * 22.6
		if i == 1 or i == 2 then
			k:span(a, 5.4, -78.4, a + 22, 17.6, -77.8, L.black, { shadow = false })
			k:span(a, 11.2, -84, a + 22, 12, -77.4, L.walnut, { shadow = false })
			k:box(v3(15, 3, 8), v3(a + 11, 13.6, -80), L.enamel)
			k:box(v3(1, 0.5, 0.2), v3(a + 6, 13.6, -75.9), L.ember)
			for j = 0, 5 do
				k:span(a + 2 + j * 3, 5.6, -80, a + 4.6 + j * 3, 10.8, -77.2, toys[(i + j) % 4 + 1], { shadow = false })
			end
		else
			for j = 0, 9 do
				k:span(a + 0.6 + j * 2.1, 5.4, -78, a + 2 + j * 2.1, 17.6, -77.2, L.walnut, { shadow = false })
			end
		end
	end
	k:sculpt("living", "tvstand")
	local from = k:mark()
	-- the set: a walnut box from 1974 with round corners. Solid: the two crossed slabs and the works behind them.
	k:span(-42, 29, -93.4, 42, 65, -90.6, L.walnut, { q = true })
	k:span(-36, 23, -93.4, 36, 71, -90.6, L.walnut, { q = true })
	k:span(-30, 30, -96, 30, 60, -93.4, L.black, { q = true })
	local case: Look = { c = rgb(112, 70, 42), m = M.Wood, r = 0.08 }
	k:span(-42.15, 29, -95.4, 42.15, 65, -88.7, case)
	k:span(-36, 22.85, -95.4, 36, 71.15, -88.65, case)
	for _, x in { -36, 36 } do
		for _, y in { 29, 65 } do
			k:rod(v3(x, y, -95.5), v3(x, y, -88.55), 6.15, case)
		end
		k:rod(v3(x * 0.8, 20, -92), v3(x * 0.78, 23.4, -92), 1.4, L.brass)
	end
	-- screen, 4:3, in a dark surround. client/Cartoon fills the SurfaceGui
	k:span(-38.4, 28.6, -88.7, 19.4, 68.2, -88.3, L.black, { shadow = false })
	k:span(-37.4, 27.6, -88.7, 18.4, 69.2, -88.35, L.black, { shadow = false })
	local screen = k:span(
		-35.5,
		29.4,
		-88.3,
		16.5,
		68.4 - 0.6,
		-88.1,
		{ c = rgb(34, 44, 50), m = M.SmoothPlastic, r = 0.1 },
		{ name = "Screen", shadow = false }
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Picture"
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(640, 480)
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.MaxDistance = 320
	gui.Parent = screen
	-- two knobs, a speaker behind slats, and the maker's badge upside down
	k:span(21.6, 27, -88.7, 39.4, 67, -88.3, Kit.shade(case, 0.7), { shadow = false })
	for i, c in { { 60, 4.2 }, { 50.4, 3.2 } } do
		k:rod(v3(30.5, c[1], -88.3), v3(30.5, c[1], -87.9), c[2] + 0.7, L.brass, { shadow = false })
		k:rod(v3(30.5, c[1], -87.9), v3(30.5, c[1], -86.7), c[2], L.black)
		k:box(v3(0.7, c[2] * 1.7, 1), CFrame.new(30.5, c[1], -86.4) * CFrame.Angles(0, 0, if i == 1 then 0.7 else -0.4), L.cream)
	end
	for i = 0, 6 do
		k:span(23.6, 29.4 + i * 2, -88.3, 37.4, 30.4 + i * 2, -87.8, case, { shadow = false })
	end
	k:box(v3(6, 0.9, 0.3), CFrame.new(30.5, 44.6, -88.1) * CFrame.Angles(0, 0, 0.09), L.brass, { shadow = false })
	-- the aerial works if it leans, and if it wears foil
	k:lathe(v3(29, 71, -92), { { 3, 0.8 }, { 1.6, 0.9 } }, L.black)
	local foil: Look = { c = rgb(188, 192, 194), m = M.Foil, r = 0.2 }
	for _, a in { { 33, 79, 40, 84 }, { 30.4, 80, 33, 91 } } do
		k:rod(v3(29, 72.4, -92), v3(a[1], a[2], -92.4), 0.3, L.steel)
		k:rod(v3(a[1], a[2], -92.4), v3(a[3], a[4], -91.6), 0.26, L.steel)
		k:box(v3(2.6, 3.4, 1.4), CFrame.new(a[3], a[4], -91.6) * CFrame.Angles(0.3, 0.6, 0.5), foil)
	end
	-- taped to the side, by a fan
	local side = k:at(CFrame.new(-42.2, 48, -92) * CFrame.Angles(0, -math.pi / 2, 0.05))
	side:span(-3, -4.6, 0, 3, 4, 0.1, L.cream, { shadow = false })
	side:span(-2, -3, 0.1, 1.4, -0.4, 0.2, L.red, { shadow = false })
	side:wedge(v3(0.1, 2, 2.2), CFrame.new(-1.2, 0.6, 0.15) * CFrame.Angles(0, math.pi / 2, 0), L.blue, { shadow = false })
	side:rod(v3(1.8, 2.4, 0), v3(1.8, 2.4, 0.2), 0.8, L.yellow, { shadow = false })
	side:box(v3(2.4, 0.9, 0.1), CFrame.new(0, 4, 0.15) * CFrame.Angles(0, 0, 0.1), L.linen, { shadow = false })
	-- behind: valves, and cables, tidy enough
	for i, look in { L.ember, L.warm, Kit.paint(L.warm, rgb(120, 230, 150)) } do
		k:rod(v3(-30 + i * 4, 52, -96), v3(-30 + i * 4, 52, -96.6), 0.8, look)
	end
	for i = 0, 3 do
		k:rod(v3(-12 + i * 5, 34, -96.4), v3(-16 + i * 9, 3, -118), 0.4, ({ L.black, L.red, L.black, L.blue })[i + 1])
	end
	k:span(-20, 1, -119.6, 16, 4, -117, L.cream)
	k:sculpt("living", "tv", nil, { from = from })
	local w = root:group("PicturesNorth", Kit.wallFrame(v3(0, 0, -120), Vector3.zAxis))
	Art.poster(w, 224, 95, 0)
	Art.missing(w, 278, 78, 282)
end

local function piano(root: Kit)
	local k = root:group("Piano", Kit.wallFrame(v3(64, 0, -85), Vector3.xAxis)) -- local x = -z
	local w: Look = { c = rgb(124, 70, 46), m = M.Wood, r = 0.12 }
	k:span(-29, 3, 1, 29, 48, 14, w, { q = true })
	k:span(-30, 48, 0.6, 30, 50, 16, w, { q = true })
	k:span(-29, 0, 2, 29, 3, 15, w)
	k:span(-28, 23, 14, 28, 26, 25, w, { q = true })
	for _, s in { -1, 1 } do
		k:span(s * 29, 0, 1, s * 27, 30, 26, w, { q = true })
		k:lathe(v3(s * 26.6, 0, 23.4), { { 1.4, 2 }, { 1.1, 9 }, { 1.7, 2 }, { 1.4, 10 } }, w, { q = true })
	end
	k:span(-27, 26, 14, 27, 30.4, 15.6, w)
	for i = 0, 34 do
		k:span(-26.6 + i * 1.52, 26, 15.4, -25.16 + i * 1.52, 27, 24.2, L.china, { shadow = false })
		local o = i % 7
		if o ~= 2 and o ~= 6 and i < 34 then
			k:span(-25.6 + i * 1.52, 27, 15.4, -24.7 + i * 1.52, 27.7, 20.6, L.enamel, { shadow = false })
		end
	end
	Props.panel(k, -26, -9, 31, 46, 14, w, 1.6)
	Props.panel(k, 9, 26, 31, 46, 14, w, 1.6)
	Props.panel(k, -26, 26, 5, 21, 14, w, 2)
	-- music
	k:bar(v3(-8, 33, 15.4), v3(8, 33, 15.4), 1.4, 0.6, w)
	for _, s in { -1, 1 } do
		k:box(v3(7.6, 10.4, 0.2), CFrame.new(s * 3.9, 38.4, 15.4) * CFrame.Angles(rad(-10), rad(s * -4), 0), L.cream)
		for i = 0, 4 do
			k:box(
				v3(6, 0.24, 0.1),
				CFrame.new(s * 3.9, 42 - i * 1.8, 14.9 + i * 0.32) * CFrame.Angles(rad(-10), 0, 0),
				L.black,
				{ shadow = false }
			)
		end
		k:span(s * 3.4, 1, 14, s * 1.6, 1.8, 18, L.brass)
	end
	k:sculpt("living", "piano")
	Props.candle(k, v3(22, 50, 8), 0.8)
	-- stool
	local s = k:group("Stool", v3(0, 0, 38))
	s:cyl(v3(0, 17, 0), 8, 2, w, { q = true })
	s:egg(v3(15, 4, 15), v3(0, 19.4, 0), { c = rgb(142, 48, 46), m = M.SmoothPlastic })
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		s:rod(v3(math.cos(a) * 7.4, 0, math.sin(a) * 7.4), v3(math.cos(a) * 5, 17, math.sin(a) * 5), 0.9, w)
	end
end

local function gramophone(root: Kit)
	local k = root:group("Sideboard", Kit.wallFrame(v3(64, 0, 80), Vector3.xAxis)) -- local x = 80 - z
	local w = L.mahogany
	k:span(-31, 4, 0.6, 31, 28, 19, w, { q = true })
	k:span(-32, 28, 0, 32, 30, 20.4, w, { q = true })
	for _, x in { -28, 28 } do
		k:lathe(v3(x, 0, 16), { { 1.2, 2 }, { 1.8, 2 } }, w)
		k:lathe(v3(x, 0, 4), { { 1.2, 2 }, { 1.8, 2 } }, w)
	end
	for i = 0, 3 do
		local a = -30.4 + i * 15.3
		Props.panel(k, a, a + 14.7, 5, 20, 19, w, 2)
		Props.panel(k, a, a + 14.7, 21, 27.4, 19, w, 1.2)
		Props.knob(k, a + 7.3, 24.2, 20)
		Props.knob(k, if i % 2 == 0 then a + 13.4 else a + 1.3, 13, 20.2)
	end
	-- records and a lamp
	local sleeves = { L.red, L.cream, L.velvet, L.mustard, L.navy }
	for i = 0, 7 do
		k:box(v3(1.1, 12, 12), CFrame.new(-6 + i * 1.3, 36, 9) * CFrame.Angles(0, 0, rad(-4)), sleeves[i % 5 + 1])
	end
	Props.tableLamp(k, v3(-23, 30, 9), 0.95, Kit.paint(L.china, rgb(196, 98, 66)), 0.8)
end

local function windows(root: Kit)
	-- window ledge that carries the railway. Local x = -x.
	local k = root:group("WindowLedge", Kit.wallFrame(v3(0, 0, 120), -Vector3.zAxis))
	k:span(-350, 0, 0, -118, 28.4, 16.6, L.forestTrim, { q = true })
	k:span(-351, 28.4, 0, -117, 30, 18, L.oak, { q = true })
	k:span(-350.6, 0, 0, -117.4, 4, 17.6, L.forestTrim)
	for i = 0, 9 do
		local a = -349 + i * 23.1
		Props.panel(k, a, a + 22, 5, 27.6, 16.6, L.forestTrim, 3)
		if i % 2 == 0 then
			Props.knob(k, a + 11, 25.8, 17.4)
		end
	end
	if Sculpt.has("library", "ledge") then
		k:strip(0)
		for i = 0, 9 do
			local from = k:mark()
			k:sculpt("library", "ledge", v3(-350 + i * 23.2, 0, 0), { from = from })
		end
	end
	-- curtains on brass poles
	for _, w in { { -212, -104 }, { -344, -236 } } do
		k:rod(v3(w[1] - 12, 114, 4.4), v3(w[2] + 12, 114, 4.4), 1, L.brass)
		for _, x in { w[1] - 12.6, w[2] + 12.6 } do
			k:ball(v3(x, 114, 4.4), 2, L.brass)
		end
		Props.drape(k, w[1] - 11, w[1] + 5, 30, 113, 2.6, L.curtain, 5)
		Props.drape(k, w[2] - 5, w[2] + 11, if w[2] == -104 then 1 else 30, 113, 2.6, L.curtain, 5)
		for _, x in { w[1] - 3, w[2] + 3 } do
			k:rod(v3(x - 7.4, 54, 4.6), v3(x + 7.4, 54, 4.6), 1.5, L.mustard)
		end
		for i = 0, 11 do
			local x = if i < 6 then w[1] - 10 + i * 2.8 else w[2] - 4 + (i - 6) * 2.8
			k:rod(v3(x - 0.25, 114, 4.4), v3(x + 0.25, 114, 4.4), 1.7, L.brass)
		end
	end
	-- small things right against the glass, clear of the trains
	local pots = { L.chinaBlue, L.terracotta, L.brass }
	for i, x in { 140, 152, 196, 262, 330 } do
		k:lathe(v3(-x, 30, 2), { { 1.1, 0.6 }, { 1.5, 2 }, { 1, 1 } }, pots[i % 3 + 1])
	end
end

local function fan(root: Kit)
	-- everything that turns is in FanBlades, pivot on the axle; tip radius 32 (Config.Match.RoomEvents.fan)
	local still = root:group("Fan", v3(224, 0, 0))
	still:lathe(v3(0, 116, 0), { { 3, 1.4 }, { 5, 1.4 }, { 6.4, 1.2 } }, L.brass)
	still:cyl(v3(0, 106, 0), 0.9, 11, L.brass)
	still:lathe(v3(0, 103.4, 0), { { 5, 1.2 }, { 4, 2 }, { 2, 1.4 } }, L.brass)
	local f = root:group("FanBlades", v3(224, 101, 0))
	local hub = f:cyl(v3(0, -1.4, 0), 5.4, 3.4, L.brass, { name = "Hub" })
	for i = 0, 4 do
		local spin = CFrame.Angles(0, i * math.pi * 2 / 5, 0)
		f:box(v3(1.8, 0.7, 7), spin * CFrame.new(0, 0, 7.4), L.brass)
		f:box(v3(8.8, 0.8, 18), spin * CFrame.new(0, 0, 18.6) * CFrame.Angles(0, 0, rad(10)), L.oakDark, { name = "Blade" })
		f:cyl((spin * CFrame.new(0, -0.3, 27.6)).Position, 4.4, 0.7, L.oakDark)
	end
	Mess.sock(f, CFrame.new(0, -0.6, 25) * CFrame.Angles(0, 0, 0.1), 0.8, L.mustard, L.blue) -- it goes round with the blades
	local blades = f.parent :: Model
	blades.PrimaryPart = hub
	still:cyl(v3(0, 98.4, 0), 6.4, 1.2, L.brass)
	for i = 0, 2 do
		still:cyl(v3(0, 97.4 - i * 1.2, 0), 6 - i * 1.3, 1.25, L.shade, { light = true })
	end
	still:ball(v3(0, 93.6, 0), 1, L.bulb, { light = true })
	still:poolLamp(v3(0, 68, 0), 50, 1, rgb(255, 206, 146))
end

local function sconce(p: Kit, x: number, y: number, bright: number)
	p:rod(v3(x, y, 0), v3(x, y, 0.9), 2.6, L.brass)
	p:rod(v3(x, y, 0.9), v3(x, y + 1.4, 5), 0.5, L.brass)
	p:cyl(v3(x, y + 1.4, 5), 1.7, 0.6, L.brass)
	p:egg(v3(6, 6.6, 6), v3(x, y + 4.7, 5), L.shade, { light = true }) -- a glass globe
	local bulb = p:ball(v3(x, y + 5, 5), 0.7, L.bulb, { light = true })
	p:lamp(bulb, 46, bright, rgb(255, 206, 146))
end

local function corners(root: Kit)
	-- floor lamp behind the reading chair
	local k = root:group("FloorLamp", v3(334, 0, -90)):smash("Living_lamp")
	k:lathe(Vector3.zero, { { 7, 1.4 }, { 5, 1 }, { 0.8, 56 } }, L.brass, { q = true })
	for i = 0, 5 do
		k:cyl(v3(0, 56 + i * 2.2, 0), 11 - i * 0.9, 2.24, Kit.shade(L.shade, 0.94), { light = true, q = i == 2 })
	end
	k:cyl(v3(0, 55.6, 0), 11.2, 0.6, L.mustard)
	local b = k:ball(v3(0, 60, 0), 1.2, L.bulb, { light = true })
	k:lamp(b, 60, 1.2)
	-- globe in the south-east corner
	local g = root:group("Globe", v3(364, 0, 98)):smash("Living_globe")
	g:lathe(Vector3.zero, { { 8, 1.4 }, { 1.8, 10 }, { 3, 2 }, { 1.4, 12 } }, L.walnut, { q = true })
	g:ball(v3(0, 37, 0), 11, { c = rgb(96, 148, 168), m = M.SmoothPlastic, r = 0.08 }, { q = true })
	local land: Look = { c = rgb(196, 170, 104), m = M.SmoothPlastic }
	for i = 0, 11 do
		local a, u = i * 2.4, 0.86 - i * 0.155
		local ring = math.sqrt(1 - u * u)
		local dir = v3(math.cos(a) * ring, u, math.sin(a) * ring)
		g:egg(
			v3(7 + i % 4, 6 + i % 3, 1.6),
			Kit.along(v3(0, 37, 0) + dir * 10, v3(0, 37, 0) + dir * 11),
			if i % 3 == 0 then L.green else land
		)
	end
	g:hoop(CFrame.new(0, 37, 0) * CFrame.Angles(0, 0.8, rad(23)), 12.6, 1, 22, L.brass)
	-- somebody is building number seven, on the floor between the piano and the television
	Heroes.planeKit(root, CFrame.new(146, 0.1, -81) * CFrame.Angles(0, -0.2, 0), 0.9)
	-- the piece that is missing from the jigsaw (Art.jigsaw) has been on the games table since Christmas
	local g2 = Railway.GamesTable
	local piece = root:at(CFrame.new(g2.x - 13, 30.2, g2.z - 11) * CFrame.Angles(0, 0.7, 0))
	piece:span(-2.6, 0, -3, 2.6, 0.4, 3, Art.jigsawSky, { shadow = false })
	piece:cyl(v3(3.2, 0, 0.4), 1, 0.4, Art.jigsawSky, { shadow = false })
	-- tall plant by the arch
	Props.plant(root, v3(76, 0, 42), 1.15, "palm", Kit.paint(L.china, rgb(70, 104, 96)))
	-- toys on the floor
	local toys = root:group("Toys", v3(258, 0.7, -66))
	toys:ball(v3(-22, 5, 4), 5, L.yellow)
	toys:hoop(CFrame.new(-22, 5, 4) * CFrame.Angles(0.4, 0.3, 0), 4.7, 0.9, 16, L.red)
	-- the popcorn got this far and no further. client/Moments lets six hop out when a fort is hit
	local bowl = root:group("PopcornBowl", v3(247, 0.4, -45))
	local enamel = Kit.paint(L.china, rgb(78, 104, 124))
	bowl:lathe(Vector3.zero, { { 2.8, 0.7 }, { 4, 1.4 }, { 5, 1.4 }, { 5.7, 1.3 } }, enamel)
	bowl:cyl(v3(0, 4.8, 0), 6, 0.5, L.cream, { name = "Rim" })
	for i = 0, 9 do
		local a, far = i * 2.4, 1.2 + i * 0.36
		bowl:ball(
			v3(math.cos(a) * far, 5.4 + (i % 3) * 0.4 - far * 0.1, math.sin(a) * far),
			1 + i % 3 * 0.15,
			Kit.paint(L.cream, if i % 4 == 0 then rgb(222, 176, 88) else rgb(226, 214, 184))
		)
	end
	local east = root:group("SconceEast", Kit.wallFrame(v3(384, 0, 0), -Vector3.xAxis))
	sconce(east, 52, 66, 0.9)
	Art.jigsaw(east, 82, 74, 0)
	Art.moon(east, -74, 70, 0)
	sconce(east, 111, 66, 0.7)
	local west = root:group("SconceWest", Kit.wallFrame(v3(64, 0, 0), Vector3.xAxis))
	sconce(west, -50, 62, 0.8)
	Art.leaf(west, -76, 78, -2)
end

function Living.build(root: Kit)
	rug(root)
	seating(root)
	fireplace(root)
	-- shelf by shelf from the bottom, bay by bay
	bookcase(root, 96, 154, 2, { "games", "books", "foot", "half", "v", "w", "books", "half", "books", "ship", "x", "gap" })
	bookcase(root, 294, 384, 3, {
		"books",
		"half",
		"boot",
		"books",
		"y",
		"v",
		"gap",
		"books",
		"books",
		"pilot",
		"w",
		"y",
		"half",
		"books",
		"gap",
		"books",
		"v",
		"x",
	})
	television(root)
	piano(root)
	gramophone(root)
	windows(root)
	fan(root)
	corners(root)
end

return Living
