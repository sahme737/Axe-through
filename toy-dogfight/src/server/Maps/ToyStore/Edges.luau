--!strict
-- The two long side walls: the wall of giant teddies (west) and the model railway with its mountain tunnel (east). And the three
-- toy searchlights on the shelf tops.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Goods = require(script.Parent.Goods)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L = Kit.L
local P = Goods.P
local sign = Goods.sign
local FINE: Kit.Opts = { shadow = false }
local SOLID: Kit.Opts = { q = true }
local HIDDEN: Kit.Opts = { q = true, shadow = false, name = "Solid" }
local CLEAR: Look = { c = Color3.new(1, 1, 1), m = M.SmoothPlastic, t = 1 }
local function matte(r: number, g: number, b: number, m: Enum.Material?): Look
	return { c = rgb(r, g, b), m = m or M.SmoothPlastic }
end

local Edges = {}

-- Local pen: x runs along the wall towards the back, z = 0 is the wall, +Z the canyon. 144 long.
local function teddies(root: Kit)
	local k = root:group("TeddyWall", CFrame.new(-240, 0, -26) * CFrame.Angles(0, rad(90), 0))
	k:span(-72, 0, 0, 72, 8, 23, L.oakDark, SOLID)
	k:span(-72, 8, 0, 72, 128, 22, CLEAR, HIDDEN)
	k:span(-72, 8, 0, 72, 134, 1, Kit.shade(P.plum, 0.72), FINE)
	for i = 0, 11 do -- quilted back wall
		k:span(-72 + i * 12.4, 8, 1, -71.4 + i * 12.4, 134, 1.4, Kit.shade(P.plum, 0.9), FINE)
	end
	for _, y in { 8, 62, 99 } do
		k:span(-73, y - 2, 0, 73, y, 24, L.oak, { shadow = y == 62 })
		k:span(-73, y - 3.4, 23.4, 73, y - 0.2, 24.4, P.cream, FINE)
		if y > 8 then
			for i = 0, 3 do
				k:box(v3(32, 0.6, 1), v3(-54 + i * 36, y - 3, 21), P.glow, { shadow = false, light = true })
			end
		end
	end
	for _, x in { -73, 73 } do
		k:span(x - 1.4, 0, 0, x + 1.4, 136, 24.6, L.oak, { shadow = true })
	end
	k:span(-75, 134, 0, 75, 138, 26, L.oak, FINE)
	-- bottom row: three giants, one of them has been reading
	Goods.plush(k, CFrame.new(-46, 8, 10) * CFrame.Angles(0, rad(12), 0), 3.4, P.honey, { patch = P.coral, scarf = P.teal })
	Goods.plush(k, CFrame.new(0, 8, 9) * CFrame.Angles(0, rad(-4), 0), 3.05, P.choc, { belly = P.peach })
	Goods.plush(k, CFrame.new(45, 8, 10) * CFrame.Angles(0, rad(-14), 0), 3.4, P.cream, { patch = P.lilac, wave = true })
	k:box(v3(10, 13, 0.8), CFrame.new(-3.4, 23, 24) * CFrame.Angles(rad(-24), rad(16), 0), P.teal, FINE)
	k:box(v3(10, 13, 0.8), CFrame.new(5.4, 23, 24) * CFrame.Angles(rad(-24), rad(-16), 0), P.teal, FINE)
	for _, s in { -1, 1 } do -- its reading glasses
		k:hoop(CFrame.new(s * 4.6, 41, 20.4), 3.2, 0.7, 10, L.brass, FINE)
	end
	k:rod(v3(-1.4, 41.6, 20.6), v3(1.4, 41.6, 20.6), 0.4, L.brass, FINE)
	-- middle row: one fell asleep on its neighbour, one slot is empty
	Goods.plush(k, CFrame.new(-54, 62, 9) * CFrame.Angles(0, rad(10), 0), 2.2, P.lilac, { ears = "long" })
	Goods.plush(k, CFrame.new(-28, 62.4, 9) * CFrame.Angles(0, 0, rad(13)), 2.1, P.fur, { ears = "round", belly = P.cream })
	Goods.plush(k, CFrame.new(23, 62, 9) * CFrame.Angles(0, rad(-6), 0), 2.25, P.sky, { ears = "flop", scarf = P.mustard })
	Goods.plush(k, CFrame.new(54, 62, 9) * CFrame.Angles(0, rad(-16), 0), 2, P.pink, { ears = "point" })
	sign(k, v3(-3, 78, 1.8), 14, 9, "GONE TO LUNCH.\nBarnaby", P.paper, P.ink.c, { turn = -4, font = Enum.Font.PermanentMarker })
	k:ball(v3(-5, 64, 12), 2, P.honey, FINE) -- half a bun
	-- top row: the small ones, who see everything
	for i, q in
		{
			{ -60, 1.5, P.mint },
			{ -40, 1.4, P.honey },
			{ -21, 1.55, P.ink },
			{ 6, 1.3, P.cream },
			{ 26, 1.5, P.coral },
			{ 58, 1.5, P.moss },
		}
	do
		Goods.plush(k, CFrame.new(q[1] :: number, 99, 10) * CFrame.Angles(0, rad(i * 9 - 30), 0), q[2] :: number, q[3] :: any, {
			ears = ({ "round", "round", "point", "long", "round", "flop" })[i],
			wave = i == 5,
			belly = if i == 3 then P.grey else nil,
		})
	end
	sign(k, v3(0, 120, 24.8), 52, 5, "GIANTS. FREE TO A GOOD HOME (3 HOMES EACH)", P.cream, rgb(122, 76, 96), { thick = 1.2, light = 0.8 })
	-- the lunch-goer: under the board, one foot sticks out
	k:egg(v3(5, 5, 9), v3(64, 3, 27), P.fur, FINE)
	k:egg(v3(3.4, 3.4, 1), v3(64, 3, 31.4), P.peach, FINE)
end

-- A house on the railway table, roof in two wedges
local function cottage(k: Kit, x: number, z: number, w: number, h: number, yaw: number, wall: Look, roof: Look)
	local g = k:group("Cottage", CFrame.new(x, 36.4, z) * CFrame.Angles(0, rad(yaw), 0))
	g:box(v3(w, h, w * 0.8), v3(0, h / 2, 0), wall)
	for _, s in { 0, 180 } do
		local cf = CFrame.Angles(0, rad(s), 0)
		g:wedge(v3(w + 1.4, w * 0.4, w * 0.5), cf * CFrame.new(0, h + w * 0.2, -w * 0.24), roof, FINE)
	end
	for _, s in { -1, 1 } do
		g:box(v3(w * 0.2, h * 0.3, w * 0.82), v3(s * w * 0.25, h * 0.6, 0), P.glow, FINE)
	end
	g:box(v3(w * 0.2, h * 0.5, w * 0.84), v3(0, h * 0.25, 0), P.choc, FINE)
	g:box(v3(1.2, 4, 1.2), v3(w * 0.3, h + w * 0.34, 0), P.choc, FINE)
end

-- Table 156..240, z -98..46, top 36. The mountain fills its back half; the tunnel runs along x = 196.
local function railway(root: Kit)
	local k = root:group("ModelRailway")
	local grass, rock, rock2, snow = matte(84, 100, 66), matte(110, 102, 100), matte(92, 88, 90), matte(196, 208, 226)
	k:span(156, 0, -98, 240, 33, 46, Kit.shade(L.sageDark, 0.56), SOLID)
	k:span(154.6, 33, -99.4, 240, 36, 47.4, L.oak, SOLID)
	k:span(157, 36, -97, 239, 36.4, 45, grass, FINE)
	for i = 0, 4 do -- drawers down the side, one stuck open with track in it
		local z = -94 + i * 28
		local out = if i == 3 then 5 else 0
		k:span(155 - out, 8, z, 156, 29, z + 25, Kit.shade(L.sageDark, 0.66 + i % 2 * 0.05), FINE)
		k:rod(v3(154.4 - out, 19, z + 9), v3(154.4 - out, 19, z + 16), 0.7, L.brass, FINE)
	end
	sign(k, CFrame.new(154.4, 24, 32) * CFrame.Angles(0, rad(-90), 0), 17, 4, "THE 10:15 IS SORRY", P.cream, P.ink.c, { turn = 1 })
	-- mountain: solid blocks round the hole, papier-mâché over them
	local foot = k:mark()
	local z0, z1 = -84, -20
	k:span(164, 36, z0, 179, 74, z1, rock2, SOLID)
	k:span(214, 36, z0, 240, 78, z1, rock2, SOLID)
	k:span(168, 68, z0 + 3, 238, 84, z1 - 4, rock, SOLID)
	k:span(182, 84, z0 + 6, 230, 97, z1 - 16, rock, SOLID)
	local rng = k.rng
	-- slopes of papier-mâché: green at the foot, rock above, snow on top. A wedge climbs towards +Z of its own frame
	local function slope(x: number, y: number, z: number, w: number, h: number, d: number, yaw: number, look: Look)
		k:wedge(
			v3(w, h, d),
			CFrame.new(x, y + h / 2, z) * CFrame.Angles(0, rad(yaw + rng:NextNumber(-7, 7)), 0),
			Kit.shade(look, rng:NextNumber(0.92, 1.1)),
			{ shadow = h > 24 }
		)
	end
	local meadow, heath = matte(78, 96, 60), matte(102, 98, 70)
	for i, q in { { -30, 30, 30 }, { -54, 40, 28 }, { -72, 34, 22 } } do -- towards the canyon
		slope(164, 34, q[1], q[3], q[2], 18, 90, if i == 2 then heath else rock)
		slope(160, 34, q[1] + 9, 22, 15 + i * 3, 10, 90, meadow)
		slope(172, 62, q[1] - 6, 30, 26 + i * 2, 22, 90, if i == 2 then rock else rock2)
	end
	slope(171, 34, -13, 26, 40, 24, 180, heath) -- towards the town, either side of the tunnel
	slope(170, 34, -6, 18, 17, 16, 180, meadow)
	slope(227, 34, -14, 30, 46, 26, 180, rock)
	slope(224, 34, -8, 22, 18, 16, 180, meadow)
	slope(235, 34, -9, 12, 27, 20, 180, heath)
	slope(196, 72, -20, 44, 22, 18, 180, rock2)
	slope(180, 78, -28, 28, 22, 22, 180, rock)
	slope(218, 80, -26, 36, 24, 22, 180, rock)
	slope(204, 90, -38, 40, 18, 22, 180, rock2)
	slope(200, 72, -83, 70, 28, 12, 0, rock)
	for _, q in
		{
			{ 192, 88, -58, 40, 24, 46, 6 },
			{ 216, 88, -62, 30, 26, 44, -9 },
			{ 178, 74, -60, 20, 26, 54, 5 },
			{ 230, 78, -56, 20, 30, 60, -4 },
		}
	do
		k:box(
			v3(q[4], q[5], q[6]),
			CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(rad(q[7] / 2), rad(q[7] * 3), rad(q[7])),
			Kit.shade(rock, rng:NextNumber(0.95, 1.08)),
			FINE
		)
	end
	-- three peaks, snow sliding down their sunny side
	for i, q in { { 198, 98, -58, 30, 22 }, { 220, 98, -68, 24, 17 }, { 178, 86, -72, 20, 15 } } do
		for s = 0, 3 do
			k:wedge(
				v3(q[4], q[5], q[4] / 2),
				CFrame.new(q[1], q[2] + q[5] / 2 - 2, q[3]) * CFrame.Angles(0, rad(s * 90 + i * 17), 0) * CFrame.new(0, 0, -q[4] / 4),
				if s % 2 == 0 then snow else Kit.shade(snow, 0.93),
				FINE
			)
		end
	end
	for i, q in { { 170, 84, -34, 16 }, { 232, 95, -34, 18 }, { 206, 97, -36, 20 }, { 186, 100, -40, 13 } } do
		k:box(v3(q[4], 3.4, 9), CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(rad(32), rad(i * 9 - 20), rad(i * 5 - 12)), snow, FINE)
	end
	-- a wood on the slopes
	for i, q in
		{
			{ 160, 44, -18 },
			{ 161, 48, -40 },
			{ 159, 45, -46 },
			{ 161, 47, -66 },
			{ 160, 50, -74 },
			{ 172, 45, -10 },
			{ 178, 41, -8 },
			{ 219, 44, -8 },
			{ 228, 46, -9 },
			{ 233, 52, -12 },
			{ 167, 70, -48 },
			{ 168, 68, -70 },
		}
	do
		k:cyl(v3(q[1], q[2] - 3, q[3]), 0.7, 4, L.oakDark, FINE)
		k:lathe(v3(q[1], q[2], q[3]), { { 3.4, 2.6 }, { 2.4, 2.6 }, { 1.2, 2.8 } }, Kit.shade(P.moss, 0.6 + i % 4 * 0.09), FINE)
	end
	k:sculpt("store", "mountain", nil, { from = foot })
	-- cable car: summit to church, one cabin, one nervous passenger
	local up, down = v3(188, 108, -44), v3(168, 48, 28)
	k:rod(up, down, 0.22, P.ink, FINE)
	k:rod(v3(188, 94, -44), v3(188, 109, -44), 0.7, L.oakDark, FINE)
	local cab = up:Lerp(down, 0.3)
	k:rod(cab, cab - v3(0, 5, 0), 0.3, P.tin, FINE)
	k:box(v3(7, 6, 5), cab - v3(0, 8, 0), P.coral)
	k:box(v3(7.2, 2.6, 5.2), cab - v3(0, 7, 0), P.glow, FINE)
	k:box(v3(7.6, 0.8, 5.6), cab - v3(0, 4.8, 0), P.cream, FINE)
	-- a hermit lives half way up; his light is on
	k:box(v3(1, 6, 5), CFrame.new(163.4, 60, -53) * CFrame.Angles(0, rad(4), 0), P.glow, { shadow = false, light = true })
	k:box(v3(4, 1, 8), v3(162, 56.4, -53), L.oakDark, FINE)
	-- a mouse on the summit, with a flag and no way down
	Goods.mouse(k, v3(198, 117, -58), 1.2, P.honey)
	k:rod(v3(194, 114, -58), v3(194, 128, -58), 0.4, L.oak, FINE)
	k:box(v3(6, 4, 0.3), v3(191, 126, -58), P.coral, FINE)
	-- tunnel mouths: brick arches both ends, lamps inside, sleepers all the way
	for i, z in { z1 + 0.6, z0 - 0.4 } do
		for j = 0, 8 do
			local a = rad(j * 22.5)
			k:box(
				v3(4.4, 5.6, 3),
				CFrame.new(196.5 + math.cos(a) * 16, 54 + math.sin(a) * 16, z) * CFrame.Angles(0, 0, a + math.pi / 2),
				Kit.shade(L.brick, 0.95 + j % 2 * 0.16),
				FINE
			)
		end
		for _, x in { 180.5, 212.5 } do
			k:box(v3(4.4, 17, 3), v3(x, 45, z), L.brick, FINE)
		end
		if i == 1 then
			sign(k, v3(196.5, 77, z + 2), 18, 3.2, "MIND YOUR HEADS (BOTH)", P.cream, P.ink.c, { turn = 1 })
		end
	end
	for i, z in { -36, -56, -76 } do
		local b = k:ball(v3(211.6, 64, z), 1, P.glow, { shadow = false, light = true })
		if i % 2 == 0 then
			k:lamp(b, 42, 2.2, rgb(255, 176, 96))
		end
		k:box(v3(1, 26, 2), v3(179.6, 51, z), L.oakDark, FINE)
		k:box(v3(1, 26, 2), v3(213.4, 51, z), L.oakDark, FINE)
		k:box(v3(34, 1.6, 2), v3(196.5, 67.2, z), L.oakDark, FINE)
	end
	-- track: out of the tunnel, a long loop round the town
	local pts: { Vector3 } = { v3(196, 36.4, -98), v3(196, 36.4, -4) }
	for i = 0, 8 do
		local a = rad(180 - i * 22.5)
		table.insert(pts, v3(214 + math.cos(a) * 18, 36.4, 18 + math.sin(a) * 20))
	end
	table.insert(pts, v3(232, 36.4, 2))
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local d = (b - a).Unit
		local side = v3(-d.Z, 0, d.X)
		for _, s in { -1, 1 } do
			k:bar(a + side * s * 2.2 + v3(0, 1, 0), b + side * s * 2.2 + v3(0, 1, 0), 0.5, 0.6, P.tin, FINE)
		end
		local n = math.max(1, math.floor((b - a).Magnitude / 5))
		for j = 0, n - 1 do
			k:box(v3(8, 0.6, 1.8), Kit.along(a, b) * CFrame.new(0, 0.4, (j + 0.5 - n / 2) * 5), L.oakDark, FINE)
		end
	end
	-- the 10:15, waiting for a sheep
	Goods.wagon(k, v3(196, 37, -9), 0.9, P.teal, "engine")
	Goods.wagon(k, v3(196, 37, -18), 0.86, P.coral, "logs")
	Goods.sheep(k, CFrame.new(195.6, 36.8, 2), 0.44, P.cream)
	-- Lower Puddle: church, cottages, pond, a football match with too many goalkeepers
	cottage(k, 168, 8, 11, 8, 12, P.peach, P.coral)
	cottage(k, 166, 28, 9, 7, -20, P.cream, P.teal)
	cottage(k, 180, 32, 10, 8, 80, P.mint, P.choc)
	cottage(k, 170, -10, 8, 6, 100, P.cream, P.plum)
	cottage(k, 212, 14, 9, 7, 30, P.pink, P.teal)
	cottage(k, 220, 28, 8, 6, 190, P.cream, P.coral)
	k:box(v3(6, 9, 6), v3(182, 41, 14), P.cream) -- church; the clock says lunchtime
	for i = 0, 2 do
		k:cyl(v3(182, 45.4 + i * 2, 14), 3 - i * 0.9, 2.1, P.night, FINE)
	end
	k:rod(v3(182, 43, 17), v3(182, 43, 17.3), 1.6, P.paper, FINE)
	k:cyl(v3(214, 36.4, -4), 8, 0.2, { c = rgb(96, 140, 164), m = M.SmoothPlastic, r = 0.25 }, FINE)
	Goods.duck(k, v3(213, 36.4, -4), 0.36)
	Goods.boat(k, CFrame.new(218, 36.4, -6) * CFrame.Angles(0, 0.6, 0), 0.3, P.coral, P.cream)
	for i = 0, 10 do
		local x, z = 160 + (i * 37) % 76, -14 + (i * 23) % 56
		k:cyl(v3(x, 36.4, z), 0.4, 2, L.oakDark, FINE)
		k:lathe(v3(x, 38, z), { { 2.4, 1.8 }, { 1.8, 1.8 }, { 1, 1.8 } }, Kit.shade(P.moss, 0.7 + i % 3 * 0.12), FINE)
	end
	for i = 0, 5 do
		k:cyl(v3(186 + i % 3 * 2.4, 36.4, 38 + i * 1.3 % 4), 0.5, 1.6, if i % 2 == 0 then P.coral else P.teal, FINE)
	end
	-- a giant's coffee mug stands in the fields. Nobody in Lower Puddle talks about it
	k:cyl(v3(228, 36.4, 38), 5, 11, P.mustard)
	k:hoop(CFrame.new(222, 42, 38), 3, 1.1, 7, P.mustard, FINE, 0, 180)
	k:cyl(v3(228, 47, 38), 4.3, 0.4, P.choc, FINE)
	-- clouds on strings over the table, one with rain
	for i, q in { { 172, 78, 14 }, { 222, 84, 4 }, { 206, 88, 36 } } do
		for j = -1, 1 do
			k:egg(v3(10, 6, 7), v3(q[1] + j * 5, q[2] + (1 - math.abs(j)) * 2, q[3]), P.paper, FINE)
		end
		k:rod(v3(q[1], q[2], q[3]), v3(q[1], 150, q[3]), 0.12, P.cream, FINE)
		if i == 2 then
			for j = -2, 2 do
				k:rod(v3(q[1] + j * 2.4, q[2] - 3, q[3]), v3(q[1] + j * 2.4 - 1, q[2] - 14 - j % 2 * 3, q[3]), 0.14, P.sky, FINE)
			end
		end
	end
	-- wall over the hills: station clock, stopped
	local w = k:at(CFrame.new(240, 118, -4) * CFrame.Angles(0, rad(-90), 0))
	w:rod(v3(0, 0, 0), v3(0, 0, 3), 15, L.oakDark)
	w:rod(v3(0, 0, 3), v3(0, 0, 3.6), 13, P.paper, FINE)
	for i = 0, 11 do
		w:box(
			v3(1, if i % 3 == 0 then 3.4 else 1.8, 0.3),
			CFrame.new(0, 0, 3.7) * CFrame.Angles(0, 0, rad(i * 30)) * CFrame.new(0, 10.4, 0),
			P.ink,
			FINE
		)
	end
	w:box(v3(1.3, 7, 0.4), CFrame.new(0, 0, 4) * CFrame.Angles(0, 0, rad(-308)) * CFrame.new(0, 3, 0), P.ink, FINE)
	w:box(v3(1, 10, 0.4), CFrame.new(0, 0, 4.3) * CFrame.Angles(0, 0, rad(-90)) * CFrame.new(0, 4.4, 0), P.ink, FINE)
	sign(w, v3(0, -19.6, 1.4), 24, 4, "PUDDLEWICK TIME (ROUGHLY)", P.night, rgb(255, 222, 150), { thick = 1 })
end

-- Toy searchlight: a tower of building bricks on a shelf top (y 72). The part Head carries lens and rim as its children,
-- its LookVector points along the beam. The model's pivot is at the foot, so it falls like a tree.
local function searchlight(root: Kit, index: number, head: Vector3, aim: number)
	local at = v3(head.X, 72, head.Z)
	local k = root:group("Searchlight" .. index, at)
	local model = k.parent :: Model
	k:box(v3(13, 2.4, 13), v3(0, 1.2, 0), P.grey, SOLID)
	for ix = -1, 1 do
		for iz = -1, 1 do
			k:cyl(v3(ix * 4, 2.4, iz * 4), 1.1, 0.8, P.grey, FINE)
		end
	end
	k:box(v3(9, 14, 9), v3(0, 9.4, 0), CLEAR, HIDDEN)
	for s = 0, 3 do
		local cf = CFrame.Angles(0, s * math.pi / 2, 0)
		k:bar((cf * CFrame.new(4.4, 2.4, 4.4)).Position, (cf * CFrame.new(3, 17, 3)).Position, 1.5, 1.5, P.tin)
		k:bar((cf * CFrame.new(-4.2, 3, 4.3)).Position, (cf * CFrame.new(3.6, 10, 3.7)).Position, 0.8, 0.8, P.tin, FINE)
		k:bar((cf * CFrame.new(-3.6, 10, 3.7)).Position, (cf * CFrame.new(3, 16, 3)).Position, 0.8, 0.8, P.tin, FINE)
		for i = 0, 1 do
			k:box(v3(10 - i * 2, 1.2, 1.2), cf * CFrame.new(0, 10 + i * 6.6, 3.8 - i * 0.7), Kit.shade(P.moss, 0.8), FINE)
		end
	end
	k:cyl(v3(0, 17, 0), 6, 1.6, Kit.shade(P.moss, 0.8), SOLID)
	for _, s in { -1, 1 } do
		k:box(v3(1.4, 9, 3), CFrame.Angles(0, rad(aim), 0) * CFrame.new(s * 6.6, 23, 0), P.tin, FINE)
	end
	local headCF = CFrame.new(0, head.Y - 72, 0) * CFrame.Angles(0, rad(aim), 0) * CFrame.Angles(rad(-14), 0, 0)
	local part = k:box(v3(11, 11, 9), headCF, Kit.shade(P.moss, 0.86), { q = true, name = "Head" })
	local h = Kit.new(part, k.room):at(k.cf * headCF)
	h:rod(v3(0, 0, -4), v3(0, 0, -6.6), 6.4, P.tin, FINE)
	h:rod(v3(0, 0, -6.4), v3(0, 0, -7), 5.4, { c = rgb(255, 244, 190), m = M.Neon }, { shadow = false, name = "Lens", light = true })
	h:rod(v3(0, 0, 4), v3(0, 0, 6), 4, P.tin, FINE)
	for i = -1, 1 do
		h:box(v3(11.4, 0.8, 1), v3(0, 5.8, i * 2.6), P.ink, FINE)
	end
	Goods.key(h, CFrame.new(5.4, 0, 1), 1.3)
	if h:sculpt("mission", "lighthead") then
		part.Transparency, part.Reflectance = 1, 0 -- still carries the light and takes the hits
	end
	local spot = Instance.new("SpotLight")
	spot.Name = "Beam"
	spot.Face = Enum.NormalId.Front
	spot.Angle = 40
	spot.Range = 60
	spot.Brightness = 9
	spot.Color = rgb(255, 240, 200)
	spot.Shadows = false
	spot.Parent = part
	-- the shaft of light in the dust: it turns with the head
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a0.CFrame, a0.Parent = "ShaftFrom", CFrame.new(0, 0, -7), part
	a1.Name, a1.CFrame, a1.Parent = "ShaftTo", CFrame.new(0, 0, -92), part
	local shaft = Instance.new("Beam")
	shaft.Name = "Shaft"
	shaft.Attachment0, shaft.Attachment1 = a0, a1
	shaft.Width0, shaft.Width1 = 10, 50
	shaft.FaceCamera = true
	shaft.LightEmission, shaft.LightInfluence = 0.8, 0
	shaft.Color = ColorSequence.new(rgb(255, 236, 190))
	shaft.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.78), NumberSequenceKeypoint.new(1, 1) })
	shaft.Segments = 1
	shaft.Parent = part
	k:sculpt("mission", "lighttower", nil, { keep = { "Head" } })
	model.PrimaryPart = part
	model.WorldPivot = k.cf
	sign(k, CFrame.new(0, 6, 7) * CFrame.Angles(0, 0, 0), 9, 4, "No. " .. index, P.mustard, P.ink.c, { turn = index * 4 - 8 })
end

function Edges.build(root: Kit)
	teddies(root)
	railway(root)
	searchlight(root, 1, v3(90, 98, -14), 128)
	searchlight(root, 2, v3(-84, 98, 34), -112)
	searchlight(root, 3, v3(-160, 98, -86), -130)
end

return Edges
