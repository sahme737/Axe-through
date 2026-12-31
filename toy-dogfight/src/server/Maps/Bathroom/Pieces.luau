--!strict
-- What this map is made of: its colours and the small things that turn up in more than one room.
-- Same rules as the house: textured materials only on boxes, cylinders and wedges; cloth is SmoothPlastic, never Fabric.
local Server = script.Parent.Parent.Parent
local Kit = require(Server.House.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local SP = M.SmoothPlastic
-- The house's looks, with its bright paints aged for this room.
local L = table.clone(Kit.L) :: typeof(Kit.L)
L.red = { c = rgb(134, 44, 36), m = M.SmoothPlastic, r = 0.05 }
L.blue = { c = rgb(46, 66, 100), m = M.SmoothPlastic, r = 0.05 }
L.yellow = { c = rgb(182, 138, 56), m = M.SmoothPlastic, r = 0.04 }
L.green = { c = rgb(66, 84, 60), m = M.SmoothPlastic, r = 0.04 }
L.cream = { c = rgb(208, 196, 168), m = M.SmoothPlastic }
L.wool = { c = rgb(188, 172, 138), m = M.Carpet }
L.leaf = { c = rgb(64, 98, 56), m = M.SmoothPlastic }
L.leafDark = { c = rgb(42, 72, 46), m = M.SmoothPlastic }

local P = { L = L }
local FINE: Kit.Opts = { shadow = false }
P.FINE = FINE
P.SOLID = { q = true } :: Kit.Opts
P.HULL = { q = true, shadow = false } :: Kit.Opts

local function paint(r: number, g: number, b: number, shine: number?): Look
	return { c = rgb(r, g, b), m = SP, r = shine or 0.03 }
end
P.paint = paint

local PALETTE: { [string]: Look } = {
	-- walls and floor: bottle green glaze, old plaster, worn marble
	sea = paint(84, 118, 106, 0.16), -- the hand-made wall tiles
	seaDark = paint(56, 86, 80, 0.16),
	seaDeep = paint(36, 60, 60, 0.12), -- below the waterline
	navy = paint(34, 44, 58, 0.12),
	grout = { c = rgb(150, 148, 134), m = M.Concrete },
	apricot = { c = rgb(166, 154, 132), m = M.Plaster }, -- wall above the tiles
	trim = { c = rgb(204, 194, 172), m = M.Wood },
	ceiling = { c = rgb(188, 180, 162), m = M.Plaster },
	floor = { c = rgb(196, 188, 170), m = M.Marble, r = 0.08 },
	floorLine = paint(96, 92, 84),
	coral = paint(128, 58, 46, 0.05),
	coralDark = paint(92, 42, 36, 0.05),
	sand = paint(196, 172, 130, 0.03),
	-- metal and porcelain
	copper = { c = rgb(172, 98, 64), m = M.Metal, r = 0.24 },
	beaten = { c = rgb(186, 108, 72), m = M.Metal, r = 0.22 }, -- the tub
	beatenDark = { c = rgb(134, 78, 54), m = M.Metal, r = 0.12 },
	copperDark = { c = rgb(112, 64, 46), m = M.Metal, r = 0.12 },
	patina = paint(84, 124, 110, 0.02),
	brass = { c = rgb(190, 146, 74), m = M.Metal, r = 0.28 },
	brassDark = { c = rgb(122, 90, 46), m = M.Metal, r = 0.12 },
	porcelain = paint(222, 216, 202, 0.18),
	porcelainShade = paint(180, 176, 164, 0.12),
	chip = { c = rgb(74, 62, 54), m = M.Slate }, -- iron under knocked-off enamel
	mirror = { c = rgb(132, 150, 152), m = SP, r = 0.5 },
	mirrorShine = { c = rgb(172, 184, 182), m = SP, r = 0.4 },
	-- water
	flood = { c = rgb(18, 112, 116), m = M.Glass, t = 0.3, r = 0.16 },
	bath = { c = rgb(20, 118, 126), m = M.Glass, t = 0.24, r = 0.18 },
	fall = { c = rgb(186, 214, 214), m = SP, t = 0.55, r = 0.1 }, -- not Glass: that would hide the water behind it
	foam = paint(226, 226, 216, 0),
	foamPink = paint(212, 210, 200, 0),
	foamBlue = paint(198, 210, 210, 0),
	film = { c = rgb(214, 230, 232), m = SP, t = 0.82, r = 0.3 }, -- a soap bubble
	clear = { c = Color3.new(1, 1, 1), m = SP, t = 1 },
	-- cloth, wood, odds and ends
	white = paint(214, 206, 188, 0),
	towelBlue = paint(58, 78, 98, 0),
	towelMint = paint(116, 128, 108, 0),
	towelRose = paint(124, 66, 58, 0),
	towelSun = paint(174, 136, 78, 0),
	wicker = { c = rgb(160, 118, 72), m = M.Wood },
	wickerDark = { c = rgb(112, 78, 46), m = M.Wood },
	pine = { c = rgb(146, 104, 66), m = M.Wood, r = 0.06 }, -- all of it is damp
	pineDark = { c = rgb(100, 68, 44), m = M.Wood, r = 0.06 },
	walnut = { c = rgb(98, 62, 42), m = M.Wood, r = 0.1 },
	walnutDark = { c = rgb(66, 42, 32), m = M.Wood, r = 0.08 },
	duck = paint(232, 178, 38, 0.16),
	beak = paint(196, 92, 34, 0.12),
	ink = paint(34, 34, 40, 0.06),
	lead = { c = rgb(92, 96, 84), m = M.Metal, r = 0.1 }, -- toy soldiers
}
P.C = PALETTE
local C = PALETTE

P.SOAPS = { C.towelRose, C.towelMint, C.sand, C.towelBlue }

-- Oval rings -------------------------------------------------------------------------------------------
-- A wall on a long oval round the pen's origin (long side along x): `straight` = half its straight part, `radius` =
-- inside radius of its round ends, `seg` pieces per end.
function P.stadium(
	k: Kit,
	straight: number,
	radius: number,
	thick: number,
	y0: number,
	y1: number,
	look: Look,
	seg: number,
	opts: Kit.Opts?
)
	local mid = radius + thick / 2
	local step = math.pi / seg
	local long = 2 * (radius + thick) * math.tan(step / 2) + 0.05
	for _, s in { -1, 1 } do
		if straight > 0 then
			k:box(v3(straight * 2, y1 - y0, thick), v3(0, (y0 + y1) / 2, s * mid), look, opts)
		end
		for i = 1, seg do
			local a = -math.pi / 2 + (i - 0.5) * step
			k:box(
				v3(thick, y1 - y0, long),
				CFrame.new(s * (straight + math.cos(a) * mid), (y0 + y1) / 2, math.sin(a) * mid) * CFrame.Angles(0, -s * a, 0),
				look,
				opts
			)
		end
	end
end
-- The same line as a round bar (a rolled rim, a rail).
function P.ovalBar(k: Kit, y: number, straight: number, radius: number, thick: number, look: Look, seg: number, opts: Kit.Opts?)
	for _, s in { -1, 1 } do
		k:rod(v3(-straight, y, s * radius), v3(straight, y, s * radius), thick, look, opts)
		local last: Vector3? = nil
		for i = 0, seg do
			local a = -math.pi / 2 + i * math.pi / seg
			local p = v3(s * (straight + math.cos(a) * radius), y, math.sin(a) * radius)
			if last then
				local d = (p - last).Unit * thick * 0.25
				k:rod(last - d, p + d, thick, look, opts)
			end
			last = p
		end
	end
end
-- A flat oval sheet without overlaps, so see-through water has no darker patches.
function P.sheet(k: Kit, straight: number, radius: number, y0: number, y1: number, look: Look, strips: number, opts: Kit.Opts?): BasePart
	local first = k:span(-straight, y0, -radius, straight, y1, radius, look, opts)
	for _, s in { -1, 1 } do
		for i = 1, strips do
			-- even angles, so the steps stay small where the oval turns
			local a, b = (i - 1) / strips * math.pi / 2, i / strips * math.pi / 2
			local x0, x1 = math.sin(a) * radius, math.sin(b) * radius
			local half = math.cos((a + b) / 2) * radius
			k:span(s * (straight + x0), y0, -half, s * (straight + x1), y1, half, look, opts)
		end
	end
	return first
end

-- Pipes: bent, not mitred, and collars where they meet the wall. The pieces of a bend become one smooth tube (Shared/Round).
local BEND = 5
function P.pipe(k: Kit, points: { Vector3 }, r: number, look: Look, collar: Look?, opts: Kit.Opts?)
	local line = { points[1] }
	for i = 2, #points - 1 do
		local a, b, c = points[i - 1], points[i], points[i + 1]
		local cut = math.min((a - b).Magnitude * 0.45, (c - b).Magnitude * 0.45, r * 4)
		local p, q = b + (a - b).Unit * cut, b + (c - b).Unit * cut
		for n = 0, BEND do
			local t = n / BEND
			table.insert(line, p:Lerp(b, t):Lerp(b:Lerp(q, t), t))
		end
	end
	table.insert(line, points[#points])
	for i = 2, #line do
		k:rod(line[i - 1], line[i], r, look, opts)
	end
	if collar then
		for _, e in { { points[1], points[2] }, { points[#points], points[#points - 1] } } do
			local d = (e[2] - e[1]).Unit
			k:rod(e[1], e[1] + d * r * 1.1, r * 1.8, collar, FINE)
		end
	end
end
function P.gauge(k: Kit, cf: CFrame, r: number, needle: number)
	local g = k:at(cf)
	g:rod(v3(0, 0, -1), v3(0, 0, 0.6), r, C.brass)
	g:rod(v3(0, 0, 0.6), v3(0, 0, 0.8), r * 0.84, C.porcelain, FINE)
	for i = 0, 4 do
		g:box(v3(0.3, r * 0.22, 0.12), CFrame.Angles(0, 0, rad(-100 + i * 50)) * CFrame.new(0, r * 0.64, 0.86), if i == 4 then L.red else C.ink, FINE)
	end
	g:box(v3(r * 0.1, r * 0.7, 0.14), CFrame.Angles(0, 0, rad(needle)) * CFrame.new(0, r * 0.28, 0.98), L.red, FINE)
end

-- Tiles -----------------------------------------------------------------------------------------------
-- A tiled strip of wall in the XY plane, 0.5 proud. `gaps` = { x0, x1 } where a door or window cuts through it.
-- Big hand-made tiles: one body, sunken joints, and here and there a tile of another shade.
function P.tiles(k: Kit, x0: number, x1: number, y0: number, y1: number, w: number, h: number, look: Look, joint: Look, odd: number)
	k:span(x0, y0, 0, x1, y1, 0.5, look, FINE)
	local nx, ny = math.max(1, math.round((x1 - x0) / w)), math.max(1, math.round((y1 - y0) / h))
	local tw, th = (x1 - x0) / nx, (y1 - y0) / ny
	for i = 1, nx - 1 do
		k:span(x0 + i * tw - 0.18, y0, 0.45, x0 + i * tw + 0.18, y1, 0.56, joint, FINE)
	end
	for j = 1, ny - 1 do
		k:span(x0, y0 + j * th - 0.18, 0.45, x1, y0 + j * th + 0.18, 0.56, joint, FINE)
	end
	for _ = 1, math.floor(nx * ny * odd) do
		local i, j = k.rng:NextInteger(0, nx - 1), k.rng:NextInteger(0, ny - 1)
		local shade = ({ 0.84, 0.9, 1.08, 1.13 })[k.rng:NextInteger(1, 4)]
		k:span(
			x0 + i * tw + 0.4,
			y0 + j * th + 0.4,
			0.4,
			x0 + (i + 1) * tw - 0.4,
			y0 + (j + 1) * th - 0.4,
			0.75,
			Kit.shade(look, shade),
			FINE
		)
	end
end
-- A painted fish on its tile, swimming to the right.
function P.fish(k: Kit, x: number, y: number, z: number, s: number, body: Look, fin: Look, flip: boolean?)
	local g = k:at(CFrame.new(x, y, z) * CFrame.Angles(0, 0, rad(k.rng:NextNumber(-9, 9))))
	local d = if flip then -1 else 1
	g:egg(v3(6.4, 3.4, 0.6) * s, v3(0.4 * d, 0, 0) * s, body, FINE)
	for _, t in { -1, 1 } do
		g:box(v3(2.6, 1.2, 0.3) * s, CFrame.new(v3(-3.5 * d, t * 0.8, 0) * s) * CFrame.Angles(0, 0, -t * d * 0.7), fin, FINE)
	end
	g:box(v3(1.6, 0.5, 0.36) * s, CFrame.new(v3(-0.4 * d, 0.1, 0.2) * s) * CFrame.Angles(0, 0, 0.4 * d), fin, FINE)
end

-- Water, foam and bubbles ----------------------------------------------------------------------------------
-- A thin broken line of froth where water meets something. `line` = points on the surface.
function P.froth(k: Kit, line: { Vector3 }, size: number, gap: number)
	local rng = k.rng
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		local n = math.max(1, math.floor((b - a).Magnitude / gap))
		for j = 1, n do
			if rng:NextNumber() < 0.78 then
				local p = a:Lerp(b, (j - rng:NextNumber(0.1, 0.9)) / n)
				local w = size * rng:NextNumber(0.5, 1.3)
				k:egg(
					v3(w * rng:NextNumber(1.2, 2.4), 0.7, w),
					CFrame.new(p + v3(0, 0.12, 0)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
					C.foam,
					FINE
				)
			end
		end
	end
end
-- A heap of suds, `n` balls: big ones low in the middle, small ones round the edge.
function P.suds(k: Kit, at: Vector3, wide: number, high: number, n: number)
	local rng = k.rng
	local tints = { C.foam, C.foam, C.foam, C.foamBlue, C.foamPink }
	for i = 1, n do
		local a, t = i * 2.4, i / n
		local r = wide * 0.5 * math.sqrt(t)
		local up = high * (1 - t) ^ 1.3 * rng:NextNumber(0.7, 1)
		local size = math.max(wide, high) * rng:NextNumber(0.12, 0.2) * (1.25 - t * 0.55)
		k:ball(at + v3(math.cos(a) * r, up, math.sin(a) * r * 0.8), size, tints[rng:NextInteger(1, #tints)], FINE)
	end
end
-- Rings running out over still water.
function P.ripple(k: Kit, at: Vector3, r: number, rings: number)
	-- whole rings, soft and see-through: the water swells, nobody has drawn a line on it. Half of each lies under the surface
	local opts: Kit.Opts = { shadow = false, name = "Ripple" }
	for i = 1, rings do
		local rr = r * (0.55 + i * 0.45)
		local look: Look = { c = rgb(172, 214, 210), m = SP, t = 0.5 + i * 0.12, r = 0.12 }
		k:hoop(CFrame.new(at) * CFrame.Angles(math.pi / 2, 0, i), rr, (0.5 + r * 0.03) * (1.15 - i * 0.15), 24, look, opts)
	end
end
function P.bubble(k: Kit, at: Vector3, r: number)
	local g = k:group("SoapBubble", at)
	g:ball(Vector3.zero, r, C.film, FINE)
	g:egg(v3(0.5, 0.24, 0.2) * r, CFrame.new(v3(-0.4, 0.62, 0.62) * r) * CFrame.Angles(0.5, -0.5, 0.5), C.foam, FINE)
	g:ball(v3(0.5, -0.5, 0.64) * r, r * 0.07, C.foamPink, FINE)
end

-- Bathroom things ---------------------------------------------------------------------------------------
function P.duckling(k: Kit, at: CFrame, s: number)
	local g = k:group("Duckling", at)
	g:egg(v3(5.4, 4.2, 7) * s, v3(0, 1.3, 0) * s, C.duck, FINE)
	g:wedge(v3(2.4, 1.6, 2) * s, v3(0, 2.6, 3) * s, C.duck, FINE)
	g:ball(v3(0, 4.7, -1.9) * s, 1.9 * s, C.duck, FINE)
	g:egg(v3(1.9, 0.8, 1.7) * s, v3(0, 4.4, -3.8) * s, C.beak, FINE)
	for _, x in { -1, 1 } do
		g:egg(v3(1, 2, 3.8) * s, v3(x * 2.6, 1.8, 0.4) * s, Kit.shade(C.duck, 0.93), FINE)
	end
end
-- Bottles, standing on `at`. Every kind is another character.
function P.bottle(k: Kit, at: Vector3, s: number, kind: string, body: Look, cap: Look, turn: number?)
	local g = k:group("Bottle", CFrame.new(at) * CFrame.Angles(0, turn or 0, 0))
	if kind == "pump" then
		g:cyl(Vector3.zero, 3 * s, 8.4 * s, body)
		g:cyl(v3(0, 8.4 * s, 0), 2.2 * s, 0.9 * s, Kit.shade(body, 0.86), FINE)
		g:cyl(v3(0, 9.3 * s, 0), 0.8 * s, 2.2 * s, cap, FINE)
		g:box(v3(4.4, 0.9, 1.6) * s, v3(1.3, 11.8, 0) * s, cap, FINE)
		g:box(v3(3.8, 4.2, 0.3) * s, v3(0, 4.2, 3) * s, L.cream, FINE)
		g:egg(v3(2.2, 1.6, 0.4) * s, v3(0, 4.6, 3.2) * s, cap, FINE)
	elseif kind == "flask" then -- perfume: a fat drop with a stopper
		g:egg(v3(7.4, 7.4, 4.6) * s, v3(0, 3.6, 0) * s, body, FINE)
		g:cyl(v3(0, 6.8, 0) * s, 1 * s, 1.6 * s, C.brass, FINE)
		g:ball(v3(0, 9.2, 0) * s, 1.4 * s, cap, FINE)
	elseif kind == "jar" then
		g:cyl(Vector3.zero, 3.6 * s, 4.6 * s, body)
		g:cyl(v3(0, 4.6 * s, 0), 3.9 * s, 1.5 * s, cap, FINE)
		g:box(v3(4, 2, 0.3) * s, v3(0, 2.2, 3.5) * s, L.cream, FINE)
	elseif kind == "square" then -- cologne
		g:box(v3(6, 7, 4) * s, v3(0, 3.5, 0) * s, body)
		g:box(v3(4.4, 3.6, 0.2) * s, v3(0, 3.4, 2.1) * s, L.cream, FINE)
		g:box(v3(2.4, 0.5, 0.2) * s, v3(0, 3.8, 2.25) * s, cap, FINE)
		g:cyl(v3(0, 7, 0) * s, 1.3 * s, 2 * s, cap, FINE)
	elseif kind == "tube" then -- standing on its cap
		g:cyl(Vector3.zero, 1.8 * s, 1.6 * s, cap, FINE)
		for i = 0, 3 do
			g:box(v3(4 + i * 0.5, 2.1, 3 - i * 0.8) * s, v3(0, 2.6 + i * 2, 0) * s, body, FINE)
		end
		g:box(v3(3.6, 1.2, 3.1) * s, v3(0, 4.2, 0) * s, cap, FINE)
	else -- shampoo, waisted
		g:lathe(Vector3.zero, { { 2.9 * s, 2.6 * s }, { 2.5 * s, 1.8 * s }, { 2.8 * s, 2.4 * s }, { 1.9 * s, 1 * s } }, body)
		g:cyl(v3(0, 7.8, 0) * s, 1.4 * s, 1.7 * s, cap, FINE)
		g:box(v3(3.4, 2.4, 0.4) * s, v3(0, 1.8, 2.8) * s, L.cream, FINE)
	end
end
-- A toothbrush from its foot to its head; the bristles look towards `out`.
function P.toothbrush(k: Kit, foot: Vector3, head: Vector3, s: number, handle: Look, out: Vector3)
	local d = (head - foot).Unit
	local neck = foot + (head - foot) * 0.72
	k:bar(foot, neck, 1.7 * s, 1.2 * s, handle)
	k:bar(neck, head, 1.1 * s, 0.9 * s, handle, FINE)
	k:bar(foot + d * 2 * s, foot + d * 6 * s, 1.8 * s, 1.35 * s, L.cream, FINE)
	local side = (out - d * out:Dot(d)).Unit
	for i = 0, 2 do
		local a = head - d * (0.4 + i * 1.9) * s
		k:bar(a + side * 1.3 * s, a - d * 1.7 * s + side * 1.3 * s, 1.5 * s, 2 * s, if i == 1 then handle else C.porcelain, FINE)
	end
end
-- One folded towel; the round fold looks to +z.
function P.towel(k: Kit, cf: CFrame, w: number, h: number, d: number, look: Look, band: Look?, q: boolean?)
	local g = k:at(cf)
	local soft = Kit.shade(look, 0.9)
	g:box(v3(w, h * 0.46, d), v3(0, h * 0.24, 0), look, { q = q })
	g:box(v3(w * 0.985, h * 0.46, d * 0.98), v3(0, h * 0.74, -d * 0.01), look, { shadow = false })
	g:rod(v3(-w / 2 + 0.05, h * 0.5, d / 2), v3(w / 2 - 0.05, h * 0.5, d / 2), h * 0.48, look, FINE)
	g:box(v3(w * 0.96, h * 0.08, d * 0.96), v3(0, h * 0.5, -0.3), soft, FINE)
	if band then
		for _, x in { -0.34, 0.34 } do
			g:box(v3(w * 0.07, h * 1.0, d), v3(w * x, h * 0.5, 0.06), band, FINE)
			g:rod(v3(w * (x - 0.034), h * 0.5, d / 2), v3(w * (x + 0.034), h * 0.5, d / 2), h * 0.5, band, FINE)
		end
	end
end
-- A leaning pile of them. Returns its height.
function P.towels(k: Kit, at: Vector3, w: number, d: number, looks: { Look }, thick: number, lean: number, q: boolean?): number
	local y = 0
	local rng = k.rng
	for i, look in looks do
		local h = thick * rng:NextNumber(0.75, 1.2)
		local cf = CFrame.new(at + v3(rng:NextNumber(-1, 1) * lean, y, rng:NextNumber(-0.6, 0.6) * lean)) * CFrame.Angles(0, rng:NextNumber(-0.1, 0.1) * lean, 0)
		P.towel(k, cf, w * rng:NextNumber(0.88, 1), h, d * rng:NextNumber(0.88, 1), look, if i % 3 == 2 then looks[i % #looks + 1] else nil, q)
		y += h
	end
	return y
end
-- A towel over a bar at y: front and back sheets with soft folds. x0..x1 on the bar, hanging `front` and `back` long.
function P.hangTowel(k: Kit, x0: number, x1: number, y: number, z: number, front: number, back: number, look: Look, band: Look?)
	local w = x1 - x0
	local n = math.max(3, math.round(w / 5))
	for i = 1, n do
		local x = x0 + (i - 0.5) * w / n
		local out = (i % 2) * 0.7
		k:box(v3(w / n + 0.3, front, 1.1), CFrame.new(x, y - front / 2, z + 1.5 + out) * CFrame.Angles(0, (i % 2 - 0.5) * 0.25, 0), Kit.shade(look, 1 - (i % 2) * 0.07), { shadow = false, name = "Drape" })
	end
	k:span(x0, y - back, z - 2, x1, y, z - 1.2, Kit.shade(look, 0.86), FINE)
	k:rod(v3(x0, y, z), v3(x1, y, z), 1.9, look, FINE)
	if band then
		k:span(x0 - 0.1, y - front + 3, z + 0.7, x1 + 0.1, y - front + 5, z + 3, band, FINE)
		k:span(x0 - 0.1, y - front + 6, z + 0.7, x1 + 0.1, y - front + 6.8, z + 3, band, FINE)
	end
end
-- A bar of soap with its name pressed in.
function P.soap(k: Kit, cf: CFrame, s: number, look: Look)
	local g = k:at(cf)
	g:egg(v3(13, 5.4, 9) * s, v3(0, 2, 0) * s, look)
	g:box(v3(8.6, 3.6, 5.6) * s, v3(0, 2.1, 0) * s, look, FINE)
	g:egg(v3(6.4, 1, 3.4) * s, v3(0, 4.4, 0) * s, Kit.shade(look, 0.88), FINE)
end
function P.sponge(k: Kit, cf: CFrame, size: Vector3, look: Look, q: boolean?)
	local g = k:at(cf)
	g:box(size, Vector3.zero, look, { q = q })
	g:box(v3(size.X * 1.01, size.Y * 0.3, size.Z * 1.01), v3(0, -size.Y * 0.35, 0), Kit.shade(look, 0.82), FINE)
	for i = 1, 9 do
		local x, z = (i * 0.37 % 0.8 - 0.4) * size.X, (i * 0.61 % 0.8 - 0.4) * size.Z
		g:cyl(v3(x, size.Y / 2 - 0.1, z), 0.05 * size.X * (0.6 + i % 3 * 0.4), 0.2, Kit.shade(look, 0.7), FINE)
	end
end

-- A cast lead airman on his stand, the paint long gone. `arms`: how far up he holds them.
function P.pilot(k: Kit, cf: CFrame, s: number, arms: number)
	local g = k:group("LeadAirman", cf)
	local lead, dark = C.lead, Kit.shade(C.lead, 0.8)
	g:cyl(Vector3.zero, 2.4 * s, 0.4 * s, dark, FINE)
	for _, x in { -1, 1 } do
		g:rod(v3(x * 0.8, 0.4, 0) * s, v3(x * 0.6, 3, 0) * s, 0.62 * s, dark, FINE)
		g:rod(v3(x * 1.2, 5.2, 0) * s, v3(x * 2.4, 5.2 + arms, -0.6) * s, 0.45 * s, lead, FINE)
	end
	g:box(v3(2.7, 2.9, 1.7) * s, v3(0, 4.3, 0) * s, lead, FINE)
	g:box(v3(2.8, 0.5, 1.8) * s, v3(0, 3.2, 0) * s, dark, FINE)
	g:ball(v3(0, 6.8, 0) * s, 1.05 * s, lead, FINE)
	g:egg(v3(2.3, 1.5, 2.4) * s, v3(0, 7.3, 0.1) * s, dark, FINE)
end

-- Knocked-off enamel: `n` dark chips round `at`, flat on the face that looks to `out`.
function P.chips(k: Kit, at: Vector3, out: Vector3, wide: number, n: number)
	local rng = k.rng
	for _ = 1, n do
		local w = rng:NextNumber(0.25, 0.85)
		local cf = Kit.along(at, at + out) * CFrame.new(rng:NextNumber(-wide, wide), rng:NextNumber(-1, 1) * wide * 0.3, 0)
		k:egg(v3(w * 1.6, w, 0.22), cf * CFrame.Angles(0, 0, rng:NextNumber(0, 3)), C.chip, FINE)
	end
end

-- Words on a flat sign, facing +z of cf. (Text does not show in our renders.)
function P.sign(k: Kit, cf: CFrame, w: number, h: number, board: Look, text: string, ink: Color3): BasePart
	local part = k:box(v3(w, h, 0.6), cf * CFrame.Angles(0, math.pi, 0), board, { shadow = false, name = "Sign" })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Words"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.MaxDistance = 260
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.86)
	label.Position = UDim2.fromScale(0.05, 0.07)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Antique
	label.TextScaled = true
	label.TextColor3 = ink
	label.Text = text
	label.Parent = gui
	return part
end

-- A picture in a frame on the wall plane z = 0; `draw` gets a pen in the middle of the canvas.
function P.picture(k: Kit, x: number, y: number, w: number, h: number, frame: Look, canvas: Look, tilt: number, draw: (Kit) -> ())
	local g = k:group("Picture", CFrame.new(x, y, 0) * CFrame.Angles(0, 0, rad(tilt)))
	for _, s in { -1, 1 } do
		g:box(v3(w + 4, 2, 1.8), v3(0, s * (h / 2 + 1), 0.9), frame, FINE)
		g:box(v3(2, h, 1.8), v3(s * (w / 2 + 1), 0, 0.9), frame, FINE)
	end
	g:box(v3(w, h, 0.6), v3(0, 0, 0.4), canvas, FINE)
	draw(g:at(v3(0, 0, 0.8)))
end

return P
