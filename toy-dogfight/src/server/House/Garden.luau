--!strict
-- What the windows look out on: the garden behind the house, late on a sunny afternoon, just after rain. No plane ever
-- gets here. Everything is at the size it would really have next to a house whose doors are 88 studs high (about
-- 44 studs to the metre), so the planes feel tiny: trees are huge, socks are as big as a plane.
--
-- Leaves, lawn and hills are Roblox Terrain (no instances). Config/Models.Garden.terrain = false, or a place without
-- Terrain (the headless tests), builds them from parts instead.
-- The low sun comes in from +Z. Anything big and leafy stays under Garden.ceiling(z), or it would put the room in the
-- shade; parts out here cast no shadow at all.
-- Names others use: "RainOutside" (vfx may switch the rain on), "WashingLine" with one model "Cloth" per garment
-- (pivot at the peg), "CatLedge" (where Shared/CatModel sits).
local Models = require(game:GetService("ReplicatedStorage").Shared.Config.Models)
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local SP = M.SmoothPlastic
local OFF: Kit.Opts = { shadow = false }

local Garden = {}

-- Earth ---------------------------------------------------------------------------------------------
-- One lump of terrain: a ball, or a block when `size` is given.
export type Lump = { m: Enum.Material, at: Vector3, r: number, size: Vector3?, turn: number? }

-- Highest a leafy thing may reach at z without shading the windows.
function Garden.ceiling(z: number): number
	return 36 + math.max(z - 102, 0) * 0.6
end

local LAWN = -6
local GROUND, MUD, LEAF, MOSS = M.Grass, M.Mud, M.LeafyGrass, M.Grass

-- The crowns: middle, how wide. Hand placed, with gaps for the sky.
local CROWNS: { { number } } = {
	-- the old apple tree behind the kitchen (trunk at x -290, z 300)
	{ -338, 112, 306, 26 },
	{ -306, 124, 300, 28 },
	{ -270, 118, 308, 24 },
	{ -246, 98, 298, 17 },
	{ -360, 92, 296, 17 },
	-- the tree house tree (trunk at x -112, z 318)
	{ -146, 128, 330, 24 },
	{ -112, 138, 326, 25 },
	{ -78, 124, 332, 24 },
	{ -56, 104, 322, 16 },
	-- the lime tree behind the living room (trunk at x 172, z 326)
	{ 132, 118, 330, 25 },
	{ 166, 138, 334, 28 },
	{ 206, 122, 328, 26 },
	{ 230, 100, 322, 16 },
	{ 110, 94, 322, 14 },
	-- a round one, far right
	{ 388, 104, 340, 34 },
	{ 424, 88, 334, 26 },
}

function Garden.earth(): { Lump }
	local list: { Lump } = {}
	local rng = Random.new(41)
	local function put(m: Enum.Material, x: number, y: number, z: number, r: number)
		table.insert(list, { m = m, at = v3(x, y, z), r = r })
	end
	local function slab(m: Enum.Material, x: number, y: number, z: number, size: Vector3)
		table.insert(list, { m = m, at = v3(x, y, z), r = 0, size = size })
	end
	-- lawn with soft swells and a trodden path to the shed
	slab(GROUND, 20, LAWN - 8, 290, v3(1300, 16, 320))
	for _, s in { { -420, 250, 60 }, { -30, 236, 70 }, { 300, 262, 80 }, { 120, 214, 44 }, { -230, 236, 46 } } do
		put(GROUND, s[1], LAWN - s[3] + 4, s[2], s[3])
	end
	for i = 0, 8 do
		put(MUD, -160 + i * 11 + math.sin(i) * 5, LAWN - 6.4, 142 + i * 15, 9)
	end
	-- beds along the garden wall, heaped unevenly
	local x = -520
	while x < 560 do
		local r = rng:NextNumber(9, 19)
		put(LEAF, x, LAWN + r * 0.35, 352 - r * 0.7, r)
		x += r * rng:NextNumber(1.1, 2.6)
	end
	-- ivy climbing over the wall in three places
	for _, i in
		{
			{ -430, 40, 15 },
			{ -412, 62, 17 },
			{ -390, 78, 12 },
			{ 24, 60, 13 },
			{ 40, 76, 15 },
			{ 62, 72, 10 },
			{ 300, 66, 14 },
			{ 320, 80, 11 },
		}
	do
		put(LEAF, i[1], i[2], 362, i[3])
	end
	-- crowns: big lumps, smaller ones on their rims, a few lighter ones where the light catches them
	for _, c in CROWNS do
		put(LEAF, c[1], c[2], c[3], c[4])
		for k = 1, 5 do
			local a = k * 1.257 + c[1]
			local r = c[4] * rng:NextNumber(0.34, 0.5)
			local d = c[4] * rng:NextNumber(0.78, 0.95)
			local y = math.min(c[2] + math.sin(a) * d * 0.8, Garden.ceiling(c[3]) - r)
			put(if k == 1 then MOSS else LEAF, c[1] + math.cos(a) * d, y, c[3] - rng:NextNumber(0, 0.4) * c[4], r)
		end
	end
	-- shrubs by the terrace, below the sills. The hall reaches out to z 154: between x -64 and 64 keep r + 6 clear of it
	for _, s in
		{ { -352, 146, 17 }, { -334, 154, 13 }, { -36, 180, 15 }, { -14, 186, 20 }, { 12, 178, 14 }, { 368, 150, 19 }, { 392, 158, 15 } }
	do
		put(LEAF, s[1], LAWN + s[3] * 0.4, s[2], s[3])
	end
	-- hills beyond the roofs
	for _, h in { { -600, 650, 210, 128 }, { -250, 720, 240, 150 }, { 120, 740, 250, 136 }, { 450, 690, 230, 158 }, { 760, 660, 200, 120 } } do
		put(GROUND, h[1], h[4] - h[3], h[2], h[3])
	end
	-- the front garden, seen only through the fanlight
	slab(GROUND, 0, LAWN - 4, -300, v3(700, 8, 280))
	for _, s in { { -70, 34, -262, 40 }, { 76, 40, -270, 46 }, { -44, 4, -186, 16 }, { 46, 5, -190, 17 } } do
		put(LEAF, s[1], s[2], s[3], s[4])
	end
	return list
end

local TERRAIN = {
	[GROUND] = rgb(112, 134, 66),
	[LEAF] = rgb(74, 98, 52),
	[MUD] = rgb(128, 104, 78),
}

local function fillTerrain(): boolean
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain or not Models.Garden.terrain then
		return false
	end
	return (
		pcall(function()
			for material, color in TERRAIN do
				terrain:SetMaterialColor(material, color)
			end
			for _, l in Garden.earth() do
				if l.size then
					terrain:FillBlock(CFrame.new(l.at), l.size, l.m)
				else
					terrain:FillBall(l.at, l.r, l.m)
				end
			end
			local sky = Instance.new("Clouds")
			sky.Cover, sky.Density = 0.52, 0.55
			sky.Color = rgb(255, 244, 230)
			sky.Parent = terrain
		end)
	)
end

-- The same lumps from parts: crossed blocks, so an edge is ragged like leaves and never a ball.
local function fillParts(k: Kit)
	local rng = Random.new(7)
	for _, l in Garden.earth() do
		local look: Look = { c = TERRAIN[l.m] or TERRAIN[LEAF], m = l.m }
		if l.size then
			k:box(l.size, l.at, look, OFF)
		elseif l.m == GROUND and l.r > 40 then
			k:egg(v3(2, 2, 1.2) * l.r, l.at, { c = look.c, m = SP }, OFF)
		elseif l.m == MUD then
			k:cyl(l.at + v3(0, 6, 0), l.r * 0.8, 0.6, look, OFF)
		else
			for i = 1, if l.r > 13 then 3 else 1 do
				k:box(
					v3(1.25, 1.05, 1.15) * l.r * rng:NextNumber(0.9, 1.08),
					CFrame.new(l.at) * CFrame.Angles(i * 1.1 + l.r, i * 0.9, i * 0.7 + l.r),
					Kit.shade(look, rng:NextNumber(0.82, 1.18)),
					OFF
				)
			end
		end
	end
end

-- Made things ---------------------------------------------------------------------------------------

local bark: Look = { c = rgb(96, 78, 62), m = M.Wood }
local plank: Look = { c = rgb(156, 118, 82), m = M.WoodPlanks }
local stone: Look = { c = rgb(186, 176, 158), m = M.Limestone }
local rope: Look = { c = rgb(214, 196, 158), m = M.Fabric }
local LEAVES = { rgb(96, 142, 62), rgb(74, 122, 58), rgb(128, 160, 72), rgb(86, 132, 52) }

local function limb(k: Kit, points: { Vector3 }, r0: number, r1: number)
	for i = 1, #points - 1 do
		local r = r0 + (r1 - r0) * (i - 1) / math.max(#points - 2, 1)
		k:rod(points[i], points[i + 1], r, bark, OFF)
		if i > 1 then
			k:ball(points[i], r * 1.02, bark, OFF)
		end
	end
end

local function trunks(k: Kit)
	-- the apple tree: leaning, forked, propped up with a crutch
	limb(k, { v3(-300, -8, 296), v3(-292, 34, 300), v3(-300, 66, 302), v3(-322, 104, 304) }, 10, 6)
	limb(k, { v3(-296, 58, 301), v3(-274, 84, 302), v3(-262, 112, 306) }, 6, 5)
	k:bar(v3(-262, -6, 290), v3(-276, 78, 300), 3, 3, plank, OFF)
	-- the tree house tree
	limb(k, { v3(-108, -8, 322), v3(-112, 50, 322), v3(-110, 124, 326) }, 12, 8)
	limb(k, { v3(-111, 60, 322), v3(-140, 96, 328), v3(-150, 124, 330) }, 6, 5)
	-- the lime tree with the tyre swing
	limb(k, { v3(176, -8, 330), v3(170, 56, 328), v3(168, 120, 332) }, 11, 7)
	limb(k, { v3(170, 74, 327), v3(204, 90, 322), v3(238, 92, 318) }, 5, 3.6)
	limb(k, { v3(400, -8, 340), v3(398, 90, 340) }, 9, 8)
	for _, r in { { -300, 296, -24, 6 }, { -108, 322, 20, -14 }, { 176, 330, -18, -14 } } do -- a root breaking the lawn
		k:rod(v3(r[1], 4, r[2]), v3(r[1] + r[3], -7, r[2] + r[4]), 4.6, bark, OFF)
	end
	k:rod(v3(226, 92, 318), v3(224, 32, 316), 0.7, rope, OFF)
	k:hoop(CFrame.new(224, 21, 316) * CFrame.Angles(0, 0.5, 0), 10, 6, 10, { c = rgb(52, 52, 56), m = SP }, OFF)
end

local function treeHouse(k: Kit)
	local h = k:group("TreeHouse", CFrame.new(-116, 62, 300) * CFrame.Angles(0, rad(12), rad(-2)))
	local old = Kit.shade(plank, 0.82)
	h:box(v3(58, 3, 40), v3(0, 0, 0), old, OFF)
	local walls = Kit.paint(plank, rgb(166, 192, 196)) -- pale old paint: keeps it apart from the cat in front
	h:span(-22, 1.5, -12, 22, 33, 16, walls, OFF)
	for i, x in { -17, -6, 9, 18 } do -- boards that never matched
		h:box(
			v3(8, 32 + i % 3 * 2, 1),
			CFrame.new(x, 17, -12.6) * CFrame.Angles(0, 0, rad(i % 2 * 3 - 1.5)),
			Kit.shade(walls, 0.86 + i % 3 * 0.12),
			OFF
		)
	end
	h:box(v3(13, 12, 1.4), CFrame.new(3, 20, -13) * CFrame.Angles(0, 0, 0.05), { c = rgb(255, 206, 122), m = M.Neon }, OFF)
	h:box(v3(1, 13, 1.8), CFrame.new(3, 20, -13.2) * CFrame.Angles(0, 0, 0.05), old, OFF)
	h:box(v3(14, 1, 1.8), CFrame.new(3, 20, -13.2) * CFrame.Angles(0, 0, 0.05), old, OFF)
	for _, s in { -1, 1 } do
		h:box(
			v3(31, 2, 38),
			CFrame.new(s * 12.4, 39, 0) * CFrame.Angles(0, 0, rad(-s * 27)),
			{ c = rgb(108, 92, 92), m = M.WoodPlanks },
			OFF
		)
	end
	h:box(v3(10, 11, 2.3), CFrame.new(14, 38.6, -10) * CFrame.Angles(0, 0, rad(-27)), { c = rgb(96, 132, 138), m = M.Metal }, OFF) -- the patch
	-- a flag of our own: a pair of pants
	h:rod(v3(-24, 30, -10), v3(-27, 66, -10), 0.8, plank, OFF)
	h:box(v3(15, 9, 0.6), CFrame.new(-19, 60, -10) * CFrame.Angles(0, 0.2, 0.08), { c = rgb(238, 226, 204), m = M.Fabric }, OFF)
	h:box(v3(15, 2, 0.8), CFrame.new(-19, 63.4, -10) * CFrame.Angles(0, 0.2, 0.08), { c = rgb(196, 92, 76), m = M.Fabric }, OFF)
	-- rope ladder
	for _, x in { -29, -23 } do
		h:rod(v3(x, 1, -19), v3(x + 1, -66, -21), 0.5, rope, OFF)
	end
	for i = 1, 6 do
		h:rod(v3(-30, -i * 9.6, -19.6), v3(-21, -i * 9.6 + i % 2, -19.6), 0.8, old, OFF)
	end
end

local function wall(k: Kit)
	local brick: Look = { c = rgb(214, 190, 164), m = M.Brick }
	for i, s in { { -640, -300, 74 }, { -300, 60, 78 }, { 60, 330, 74 }, { 330, 700, 80 } } do
		k:span(s[1], LAWN - 4, 364, s[2], s[3], 374, Kit.shade(brick, 0.92 + i % 3 * 0.07), OFF)
		k:span(s[1] - 1, s[3], 362, s[2] + 1, s[3] + 3, 376, stone, OFF)
		k:span(s[2] - 6, LAWN, 360, s[2] + 6, 86, 378, Kit.shade(brick, 0.86), OFF)
		k:span(s[2] - 8, 86, 358, s[2] + 8, 89, 380, stone, OFF)
	end
	-- the neighbours: roofs, a lit attic window, chimneys that lean a little
	for i, n in { { -400, 178, 84, 1 }, { -20, 190, 96, 0 }, { 300, 172, 78, 1 } } do
		local x, top, half = n[1], n[2], n[3]
		local h = k:group("Neighbour", v3(x, 0, 470 + i * 8))
		h:span(
			-half,
			-10,
			-40,
			half,
			top * 0.56,
			40,
			Kit.paint(stone, ({ rgb(206, 186, 160), rgb(188, 178, 166), rgb(212, 180, 158) })[i]),
			OFF
		)
		local tiles: Look = { c = ({ rgb(150, 92, 74), rgb(110, 104, 108), rgb(138, 88, 80) })[i], m = M.RoofShingles }
		local rise = top * 0.44
		h:wedge(v3(half * 2 + 12, rise, 52), CFrame.new(0, top * 0.56 + rise / 2, -26), tiles, OFF)
		h:box(v3(16, 40, 14), CFrame.new(half * 0.6, top + 6, 4) * CFrame.Angles(0, 0, 0.03), { c = rgb(150, 98, 80), m = M.Brick }, OFF)
		for _, p in { -4, 4 } do
			h:cyl(v3(half * 0.6 + p, top + 25, 4), 2.6, 9, { c = rgb(184, 108, 78), m = SP }, OFF)
		end
		h:span(
			-half * 0.4 - 9,
			top * 0.3,
			-41,
			-half * 0.4 + 9,
			top * 0.46,
			-40,
			{ c = if n[4] == 1 then rgb(255, 214, 140) else rgb(92, 108, 120), m = SP },
			OFF
		)
	end
	-- a church far away
	local far: Look = { c = rgb(176, 176, 172), m = SP }
	k:span(-228, 0, 560, -202, 160, 586, far, OFF)
	k:lathe(v3(-215, 160, 573), { { 13, 8 }, { 10, 14 }, { 7, 16 }, { 4, 16 }, { 1.6, 16 } }, Kit.shade(far, 0.86), OFF)
end

-- One garment: its own model, hinged at the peg, hanging down -y.
local function cloth(line: Kit, at: Vector3, yaw: number, draw: (Kit) -> ())
	local g = line:group("Cloth", CFrame.new(at) * CFrame.Angles(0, yaw, 0))
	draw(g)
	g:box(v3(1, 3.4, 1.6), v3(0, 0.4, 0), { c = rgb(222, 178, 112), m = M.Wood }, OFF);
	(g.parent :: any).WorldPivot = g.cf
end

local function washing(k: Kit)
	local w = k:group("WashingLine")
	local a, b = v3(-318, 104, 214), v3(-96, 100, 206)
	for _, p in { a, b } do
		w:rod(v3(p.X, -8, p.Z), p + v3(0, 3, 0), 2, Kit.paint(bark, rgb(120, 104, 90)), OFF)
		w:bar(p - v3(0, 0, 9), p + v3(0, 0, 9), 2, 2, bark, OFF)
	end
	local function on(t: number): Vector3
		return a:Lerp(b, t) - v3(0, 14 * 4 * t * (1 - t), 0)
	end
	for i = 0, 7 do
		w:rod(on(i / 8), on((i + 1) / 8), 0.35, rope, OFF)
	end
	local function sock(c: Color3, trim: Color3, s: number): (Kit) -> ()
		return function(g)
			g:cyl(v3(0, -13 * s, 0), 2.9 * s, 12 * s, { c = c, m = M.Fabric }, OFF)
			g:cyl(v3(0, -3.4 * s, 0), 3.2 * s, 2.6 * s, { c = trim, m = M.Fabric }, OFF)
			g:egg(v3(12, 5.8, 5.8) * s, CFrame.new(3.4 * s, -14 * s, 0) * CFrame.Angles(0, 0, -0.2), { c = c, m = SP }, OFF)
			g:egg(v3(4.4, 5.4, 5.4) * s, v3(7.6, -14.8, 0) * s, { c = trim, m = SP }, OFF)
		end
	end
	local mustard, teal, plum, cream = rgb(222, 168, 66), rgb(82, 142, 138), rgb(134, 84, 116), rgb(240, 230, 210)
	cloth(w, on(0.1), 0.2, sock(teal, cream, 1))
	cloth(w, on(0.17), -0.3, sock(mustard, plum, 1.15))
	-- dungarees, still full of somebody
	cloth(w, on(0.33), 0.12, function(g)
		local denim: Look = { c = rgb(92, 122, 158), m = M.Fabric }
		for _, s in { -1, 1 } do
			g:box(v3(2.4, 13, 1), CFrame.new(s * 4.6, -6, 0) * CFrame.Angles(0, 0, s * 0.12), Kit.shade(denim, 0.82), OFF)
			g:box(
				v3(9, 25, 4.6),
				CFrame.new(s * 5.4, -41, 0) * CFrame.Angles(0, 0, s * 0.09),
				Kit.shade(denim, if s < 0 then 0.94 else 1),
				OFF
			)
			g:box(v3(9.6, 3, 5.2), CFrame.new(s * 6.6, -53, 0) * CFrame.Angles(0, 0, s * 0.09), Kit.shade(denim, 1.3), OFF)
			g:ball(v3(s * 4, -13.4, -2), 0.9, { c = rgb(226, 186, 96), m = SP }, OFF)
		end
		g:box(v3(13, 13, 3), v3(0, -18, 0), denim, OFF)
		g:box(v3(19, 8, 5), v3(0, -27, 0), denim, OFF)
		g:box(v3(8, 6, 1), CFrame.new(0, -18, -2) * CFrame.Angles(0, 0, 0.05), Kit.shade(denim, 0.84), OFF)
		g:box(v3(5, 6, 1), CFrame.new(5.6, -40, -2.4) * CFrame.Angles(0, 0, 0.3), { c = rgb(214, 118, 84), m = M.Fabric }, OFF) -- knee patch
	end)
	-- a tea towel with a bite out of it
	cloth(w, on(0.52), -0.1, function(g)
		g:box(v3(20, 27, 0.8), v3(0, -14, 0), { c = cream, m = M.Fabric }, OFF)
		for i = 0, 2 do
			g:box(v3(20.1, 1.6, 1), v3(0, -20 - i * 2.8, 0), { c = teal, m = M.Fabric }, OFF)
		end
	end)
	cloth(w, on(0.68), 0.25, sock(plum, mustard, 0.8))
	-- one lonely enormous jumper with one sleeve waving
	cloth(w, on(0.84), 0.05, function(g)
		local wool: Look = { c = rgb(112, 168, 160), m = M.Fabric }
		g:box(v3(22, 25, 5), v3(0, -14, 0), wool, OFF)
		g:box(v3(22.6, 3, 5.6), v3(0, -26, 0), Kit.shade(wool, 0.8), OFF)
		g:box(v3(22.2, 3, 5.2), v3(0, -12, 0), { c = cream, m = M.Fabric }, OFF)
		g:rod(v3(-10, -4, 0), v3(-19, -24, 0), 3.4, wool, OFF)
		g:rod(v3(10, -4, 0), v3(27, 2, 0), 3.4, wool, OFF)
		g:rod(v3(27, 2, 0), v3(29, 11, -1), 3.2, wool, OFF)
	end)
end

local function sunflower(k: Kit, x: number, z: number, h: number, lean: number, droop: number)
	local g = k:group("Sunflower", v3(x, LAWN, z))
	local green: Look = { c = rgb(92, 128, 62), m = SP }
	local neck = v3(lean, h, -2)
	g:rod(Vector3.zero, v3(lean * 0.3, h * 0.55, 0), 1.3, green, OFF)
	g:rod(v3(lean * 0.3, h * 0.55, 0), neck, 1.1, green, OFF)
	for i = 0, 2 do
		local s = if i % 2 == 0 then 1 else -1
		g:egg(v3(13, 1.2, 8), CFrame.new(s * 6 + lean * 0.2, h * (0.25 + i * 0.2), -1) * CFrame.Angles(0, i, -s * 0.5), green, OFF)
	end
	local face = g:at(CFrame.new(neck) * CFrame.Angles(droop, lean * 0.03, 0))
	for i = 0, 6 do
		face:box(
			v3(19.5, 4.6, 0.7),
			CFrame.Angles(0, 0, i * math.pi / 7) * CFrame.new(0, 0, -1.4 - i % 2 * 0.3),
			{ c = if i % 2 == 0 then rgb(246, 190, 62) else rgb(232, 164, 48), m = SP },
			OFF
		)
	end
	face:rod(v3(0, 0, 0), v3(0, 0, -2.8), 5.2, { c = rgb(92, 60, 40), m = M.Fabric }, OFF)
end

local function gnome(k: Kit)
	-- he has been fishing in the same puddle since 1974
	local g = k:group("Gnome", CFrame.new(262, LAWN + 2, 166) * CFrame.Angles(0, rad(-22), 0))
	local coat: Look = { c = rgb(78, 122, 132), m = SP, r = 0.04 }
	local hat: Look = { c = rgb(188, 88, 70), m = SP, r = 0.04 }
	local beard: Look = { c = rgb(238, 234, 224), m = SP }
	local skin: Look = { c = rgb(236, 184, 146), m = SP }
	for _, s in { -1, 1 } do
		g:egg(v3(9, 7, 13), v3(s * 5, 3.4, -2.6), { c = rgb(92, 66, 48), m = SP }, OFF)
	end
	g:egg(v3(24, 27, 21), v3(0, 16, 0), coat, OFF)
	g:cyl(v3(0, 13, 0), 11.7, 2.8, { c = rgb(70, 50, 40), m = SP }, OFF)
	g:box(v3(4.6, 3.8, 1), v3(0, 14.4, -11.8), Kit.L.brass, OFF)
	g:egg(v3(15, 14, 14), v3(0, 32, 0), skin, OFF)
	g:egg(v3(14, 21, 9), v3(0, 23.6, -5), beard, OFF)
	g:egg(v3(9, 4, 4), CFrame.new(-3.4, 29.4, -7.6) * CFrame.Angles(0, 0, 0.3), beard, OFF)
	g:egg(v3(9, 4, 4), CFrame.new(3.4, 29.4, -7.6) * CFrame.Angles(0, 0, -0.3), beard, OFF)
	g:egg(v3(4.6, 4.2, 4.4), v3(0, 32, -8), Kit.shade(skin, 0.92), OFF)
	for _, s in { -1, 1 } do
		g:ball(v3(s * 3.1, 34.8, -6.3), 1.1, { c = rgb(44, 42, 46), m = SP }, OFF)
	end
	g:egg(v3(20.5, 7, 20), v3(0, 37.6, 0.4), Kit.shade(hat, 0.86), OFF) -- rolled brim
	for i, p in { { 17.4, 20, 41 }, { 13.4, 21, 47.5 }, { 9.4, 19, 54.5 } } do -- a soft felt hat, flopping over
		g:egg(v3(p[1], p[2], p[1]), CFrame.new(i * i * 0.5, p[3], i * 0.5) * CFrame.Angles(0, 0, -0.1 * i), hat, OFF)
	end
	g:egg(v3(6, 13, 6), CFrame.new(8.6, 60.6, 2) * CFrame.Angles(0, 0, -1.1), hat, OFF)
	g:ball(v3(14.4, 60.6, 2), 3, beard, OFF)
	g:rod(v3(-11, 22, -4), v3(-13, 14, -12), 3.4, coat, OFF)
	g:ball(v3(-13, 13.6, -13), 3, skin, OFF)
	g:rod(v3(-13, 12, -11), v3(-24, 40, -40), 0.7, plank, OFF)
	g:rod(v3(-24, 40, -40), v3(-24, -2, -42), 0.2, rope, OFF)
	-- his puddle, and what he caught
	k:cyl(v3(238, LAWN + 4.2, 128), 15, 0.3, { c = rgb(150, 172, 186), m = M.Glass, r = 0.35 }, OFF)
	g:egg(v3(8, 3.6, 9), v3(16, 1.6, -9), { c = rgb(120, 82, 56), m = SP }, OFF) -- an old shoe
	g:cyl(v3(16, 2, -6), 2.8, 5, { c = rgb(120, 82, 56), m = SP }, OFF)
end

local function yard(k: Kit)
	-- shed, door ajar, a kite stuck on its roof
	local s = k:group("Shed", CFrame.new(-18, LAWN, 286) * CFrame.Angles(0, rad(16), 0))
	local paint: Look = { c = rgb(118, 142, 136), m = M.WoodPlanks }
	s:span(-32, 0, -22, 32, 70, 22, paint, OFF)
	s:box(v3(76, 3, 34), CFrame.new(0, 77, -14) * CFrame.Angles(rad(-32), 0, 0), { c = rgb(112, 84, 74), m = M.RoofShingles }, OFF)
	s:box(v3(76, 3, 34), CFrame.new(0, 77, 14) * CFrame.Angles(rad(32), 0, 0), { c = rgb(112, 84, 74), m = M.RoofShingles }, OFF)
	s:span(-24, 0, -22.4, 2, 60, -22, { c = rgb(40, 38, 40), m = SP }, OFF)
	s:box(v3(27, 60, 1.6), CFrame.new(-24, 30, -22) * CFrame.Angles(0, rad(70), 0) * CFrame.new(13.5, 0, 0), Kit.shade(paint, 0.8), OFF)
	s:span(10, 34, -23, 26, 50, -22, { c = rgb(196, 208, 204), m = M.Glass, r = 0.2 }, OFF)
	s:box(v3(19, 19, 0.6), CFrame.new(20, 92, -14) * CFrame.Angles(rad(-32), 0.3, rad(50)), { c = rgb(238, 176, 74), m = M.Fabric }, OFF)
	s:box(v3(0.8, 26, 1.2), CFrame.new(20, 92, -14) * CFrame.Angles(rad(-32), 0.3, rad(5)), plank, OFF)
	for i = 0, 3 do
		s:box(
			v3(5, 2.4, 0.6),
			CFrame.new(8 - i * 6, 84 - i * 5, -20 - i * 2) * CFrame.Angles(0, 0, i * 0.7),
			{ c = if i % 2 == 0 then rgb(214, 112, 92) else rgb(110, 154, 160), m = M.Fabric },
			OFF
		)
	end
	-- greenhouse, warm inside
	local g = k:group("Greenhouse", CFrame.new(330, LAWN, 278) * CFrame.Angles(0, rad(-14), 0))
	local white: Look = { c = rgb(214, 214, 204), m = SP }
	local pane: Look = { c = rgb(196, 220, 214), m = M.Glass, t = 0.62, r = 0.12 }
	g:span(-38, 0, -24, 38, 14, 24, { c = rgb(150, 104, 84), m = M.Brick }, OFF)
	g:span(-37, 14, -23.4, 37, 62, -23, pane, OFF)
	for _, z in { -1, 1 } do
		g:box(v3(76, 0.5, 32), CFrame.new(0, 71.4, z * 12.6) * CFrame.Angles(rad(z * 37), 0, 0), pane, OFF)
	end
	for i = 0, 5 do
		local x = -37.5 + i * 15
		g:span(x - 0.8, 14, -24, x + 0.8, 62, -22.6, white, OFF)
		g:bar(v3(x, 62, -24.4), v3(x, 81, 0), 1.6, 1.4, white, OFF)
	end
	for _, x in { -37.6, 37.6 } do
		g:span(x - 0.3, 14, -23, x + 0.3, 62, 23, pane, OFF)
	end
	g:span(-39, 61, -25, 39, 63, -22, white, OFF)
	g:span(-39, 80, -1.2, 39, 82.6, 1.2, white, OFF)
	for i = 0, 3 do -- tomatoes on their canes, bushier low down
		local x, tall = -27 + i * 18, 30 + i % 3 * 8
		local leaf: Look = { c = LEAVES[i + 1], m = SP }
		g:rod(v3(x, 14, 2), v3(x + 1, 24 + tall, 2), 0.5, plank, OFF)
		g:egg(v3(17, 13, 15), v3(x - 1, 20, 1), Kit.shade(leaf, 0.85), OFF)
		g:egg(v3(12, 13, 12), v3(x + 3, 20 + tall * 0.3, 0), leaf, OFF)
		g:egg(v3(9, 11, 9), v3(x - 2, 20 + tall * 0.55, 2), Kit.shade(leaf, 1.15), OFF)
		g:ball(v3(x + 4, 19 + i % 2 * 5, -7), 2.6, { c = rgb(218, 92, 62), m = SP }, OFF)
		g:ball(v3(x - 4, 25 + i % 2 * 4, -6), 2, { c = rgb(232, 142, 64), m = SP }, OFF)
	end
	-- a wheelbarrow with a forgotten plane-sized trowel, on the lawn below the kitchen
	local b = k:group("Wheelbarrow", CFrame.new(-226, LAWN + 3, 236) * CFrame.Angles(0, rad(130), 0))
	local green: Look = { c = rgb(96, 136, 104), m = SP, r = 0.04 }
	b:box(v3(30, 2, 26), CFrame.new(0, 14, 0), green, OFF)
	for _, z in { -1, 1 } do
		b:box(v3(34, 14, 1.6), CFrame.new(0, 20, z * 14) * CFrame.Angles(rad(z * 16), 0, 0), green, OFF)
		b:bar(v3(-24, 9, z * 7), v3(34, 20, z * 13), 2, 2, plank, OFF)
	end
	b:box(v3(1.6, 14, 28), CFrame.new(-17, 20, 0) * CFrame.Angles(0, 0, 0.3), green, OFF)
	b:rod(v3(-25, 7, -2), v3(-25, 7, 2), 8, { c = rgb(52, 52, 56), m = SP }, OFF)
	local clay: Look = { c = rgb(196, 118, 84), m = SP }
	for i, e in { { -8, -6, 5.4, 12 }, { -7, 6, 4.6, 9 }, { 4, 0, 5.8, 10 }, { 13, -5, 4, 8 } } do -- pots, waiting to be planted out
		local x, z, r, tall = e[1], e[2], e[3], e[4]
		b:cyl(v3(x, 15, z), r * 0.82, tall, clay, OFF)
		b:cyl(v3(x, 15 + tall, z), r, 2.6, Kit.shade(clay, 1.08), OFF)
		if i < 4 then -- the last one is empty
			b:egg(v3(r * 2.6, r * 1.7, r * 2.4), v3(x, 19 + tall, z), { c = LEAVES[i], m = SP }, OFF)
			for n = 0, 4 do
				local a = n * 2.5 + i
				b:ball(
					v3(x + math.cos(a) * r * 0.8, 21 + tall + n % 2, z + math.sin(a) * r * 0.8),
					1.5,
					{ c = if i == 2 then rgb(250, 238, 214) else rgb(236, 120, 104), m = SP },
					OFF
				)
			end
		end
	end
	for i, f in { { -52, 338, 96, 5, 0.3 }, { -34, 334, 78, -4, 0.75 }, { 52, 340, 104, 4, 0.2 }, { 74, 336, 84, 9, 0.55 } } do
		sunflower(k, f[1], f[2], f[3], f[4], f[5] + i * 0.02)
	end
	-- a snail on its way over the terrace
	local n = k:group("Snail", CFrame.new(300, -4, 124) * CFrame.Angles(0, rad(70), 0))
	local skin: Look = { c = rgb(206, 180, 138), m = SP }
	local shell: Look = { c = rgb(182, 112, 72), m = SP, r = 0.05 }
	n:egg(v3(3.6, 1.7, 11), v3(0, 0.8, 0), skin, OFF)
	n:egg(v3(2.7, 4, 2.8), CFrame.new(0, 2.2, -4.4) * CFrame.Angles(0.5, 0, 0), skin, OFF) -- neck and head
	n:egg(v3(4.2, 7.4, 7.6), v3(0, 4.7, 1.4), shell, OFF)
	n:egg(v3(5, 5.2, 5.2), v3(0, 4.8, 1.1), Kit.paint(shell, rgb(226, 178, 118)), OFF) -- each whorl stands out from the last
	n:egg(v3(5.7, 3.5, 3.5), v3(0, 4.9, 1.4), shell, OFF)
	n:egg(v3(6.1, 1.6, 1.6), v3(0, 4.9, 1.2), Kit.paint(shell, rgb(226, 178, 118)), OFF)
	for _, x in { -1, 1 } do
		n:rod(v3(x * 0.6, 3, -4.9), v3(x * 1.3, 5.6, -6), 0.26, skin, OFF)
		n:ball(v3(x * 1.3, 5.9, -6.1), 0.62, { c = rgb(250, 246, 236), m = SP }, OFF)
		n:ball(v3(x * 1.3, 5.95, -6.45), 0.36, { c = rgb(52, 48, 48), m = SP }, OFF)
	end
	(n.parent :: any).WorldPivot = n.cf
end

-- A leaf cluster: leaves point every way, some turn their pale side
local function leaves(k: Kit, at: Vector3, count: number, spread: number, rng: Random)
	for i = 1, count do
		local a = i * 2.4 + at.X
		local p = at + v3(math.cos(a) * spread * rng:NextNumber(0.3, 1), rng:NextNumber(-0.6, 0.4) * spread, math.sin(a) * spread * 0.6)
		k:egg(
			v3(rng:NextNumber(2.6, 3.6), 0.4, rng:NextNumber(4.4, 6)),
			CFrame.new(p) * CFrame.Angles(rng:NextNumber(0.1, 1.1), a, rng:NextNumber(-0.6, 0.6)),
			Kit.shade({ c = LEAVES[i % 4 + 1], m = SP }, rng:NextNumber(0.85, 1.25)),
			OFF
		)
	end
end

-- Right behind the glass
local function near(k: Kit)
	local rng = Random.new(5)
	k:span(-326, 30, 104, -94, 35, 134, stone, { shadow = false, name = "CatLedge" })
	k:span(-328, 26, 104, -92, 30, 128, Kit.shade(stone, 0.84), OFF)
	-- window box at one end: geraniums, one of them eaten by the cat
	local w = k:group("WindowBox", v3(-296, 35, 118))
	w:span(-25, 0, -7, 25, 11, 7, { c = rgb(112, 132, 116), m = M.WoodPlanks }, OFF)
	w:span(-24, 10, -6, 24, 11.4, 6, { c = rgb(72, 54, 42), m = SP }, OFF)
	for i, f in { { -19, 7, 0 }, { -12, 11, 1 }, { -4, 8, 0 }, { 5, 12, 1 }, { 13, 7, 0 }, { 20, 5, 2 } } do
		local top = v3(f[1] + rng:NextNumber(-2, 2), 12 + f[2], rng:NextNumber(-3, 1))
		w:rod(v3(f[1], 11, 0), top, 0.5, { c = LEAVES[2], m = SP }, OFF)
		for j = 0, 3 do -- round, wavy leaves, lying like plates
			local a = j * 1.7 + i
			w:cyl(
				v3(f[1] + math.cos(a) * 3.4, 12 + j * 1.3, math.sin(a) * 3.4 - 1),
				2.6 - j * 0.3,
				0.4,
				Kit.shade({ c = LEAVES[1 + (i + j) % 4], m = SP }, 0.9 + j * 0.08),
				OFF
			)
		end
		if f[3] < 2 then
			local c = if f[3] == 0 then rgb(214, 88, 84) else rgb(238, 146, 140)
			for j = 0, 8 do -- a loose head of small florets, never a ball
				local a, q = j * 2.4, math.sqrt(j / 8)
				w:egg(
					v3(2.2, 1.5, 2.2),
					CFrame.new(top + v3(math.cos(a) * 2.9 * q, 1.5 - q * 1.9 + j % 2 * 0.4, math.sin(a) * 2.6 * q)) * CFrame.Angles(a, 0, a),
					Kit.shade({ c = c, m = SP }, 0.86 + (i + j) % 4 * 0.1),
					OFF
				)
			end
		end
	end
	-- an apple branch leaning in over the other end
	limb(k, { v3(-78, 118, 150), v3(-104, 104, 134), v3(-128, 100, 126), v3(-146, 91, 122) }, 2.6, 1.3)
	limb(k, { v3(-112, 102, 131), v3(-122, 88, 122), v3(-126, 78, 120) }, 1.2, 0.8)
	for _, p in { v3(-108, 100, 128), v3(-124, 97, 122), v3(-146, 89, 120), v3(-126, 78, 118) } do
		leaves(k, p, 6, 8, rng)
	end
	for _, p in { v3(-118, 84, 118), v3(-138, 84, 118), v3(-131, 70, 117) } do
		k:egg(v3(8.4, 7.8, 8.4), p, { c = rgb(206, 92, 66), m = SP, r = 0.05 }, OFF)
		k:rod(p + v3(0, 3, 0), p + v3(0.8, 7, 0), 0.35, bark, OFF)
	end
end

-- Six thin arcs over the hills: the rain has only just stopped
local function rainbow(k: Kit)
	local colors = { rgb(255, 120, 110), rgb(255, 176, 96), rgb(255, 232, 130), rgb(150, 224, 140), rgb(120, 184, 255), rgb(178, 140, 240) }
	local clear: Look = { c = Color3.new(1, 1, 1), m = SP, t = 1 }
	local arc = k:group("Rainbow")
	for i, c in colors do
		local r = 330 - i * 8
		local ends: { Attachment } = {}
		for _, s in { -1, 1 } do
			local a = Instance.new("Attachment")
			-- a beam leaves along its attachment's X axis: turned to point straight up
			a.CFrame = CFrame.Angles(0, 0, if s < 0 then math.pi / 2 else -math.pi / 2)
			a.Parent = arc:box(Vector3.one, v3(-60 + s * r, -40, 600), clear, OFF)
			table.insert(ends, a)
		end
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = ends[1], ends[2]
		b.CurveSize0, b.CurveSize1 = r * 1.33, r * 1.33
		b.Width0, b.Width1 = 9, 9
		b.Segments = 24
		b.FaceCamera = true
		b.Color = ColorSequence.new(c)
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.74),
			NumberSequenceKeypoint.new(0.7, 0.8),
			NumberSequenceKeypoint.new(1, 1),
		})
		b.LightEmission, b.LightInfluence = 0.5, 0
		b.Parent = ends[1].Parent
	end
end

function Garden.build(root: Kit)
	local k = root:group("Garden")
	if not fillTerrain() then
		fillParts(k:group("Earth"))
	end
	k:span(-360, LAWN - 1, 104, 400, -4, 132, { c = rgb(178, 168, 150), m = M.Pavement }, OFF)
	trunks(k)
	treeHouse(k)
	wall(k)
	washing(k)
	gnome(k)
	yard(k)
	near(k)
	rainbow(k)
	k:cyl(v3(-150, LAWN + 0.2, 172), 17, 0.3, { c = rgb(150, 172, 186), m = M.Glass, r = 0.35 }, OFF)
	-- front path behind the front door
	k:span(-26, LAWN, -230, 26, -5, -154, { c = rgb(186, 172, 146), m = M.Pebble }, OFF)
	-- the rain has stopped; vfx may switch it on by this name
	local above = k:span(-360, 150, 128, 400, 152, 190, { c = rgb(255, 255, 255), m = SP, t = 1 }, { shadow = false, name = "RainOutside" })
	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.Enabled = false
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Speed = NumberRange.new(150, 180)
	rain.Lifetime = NumberRange.new(1, 1.1)
	rain.Rate = 220
	rain.Size = NumberSequence.new(0.5)
	rain.Squash = NumberSequence.new(3)
	rain.Transparency = NumberSequence.new(0.55)
	rain.Color = ColorSequence.new(rgb(220, 232, 240))
	rain.LightInfluence = 1
	rain.SpreadAngle = Vector2.new(2, 2)
	rain.Parent = above
end

return Garden
