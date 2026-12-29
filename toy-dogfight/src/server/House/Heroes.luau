--!strict
-- Three large, finely made things that stand close to the flying lines (docs/LOOK.md 15). Decoration, only the big box lid is solid
-- unless `q` is passed. All stand on y = 0 of `at` (Vector3 or CFrame) in the given pen; their front is +Z.
--
--   Heroes.kettle(k, at, s?, q?): (Kit, tip)   takes the place of Props.kettle for the big one: same size, same spout tip
--                                              (towards +X), same "KettleLid" model, so steam and lid dance keep working.
--   Heroes.planeKit(k, at, s?): Kit            a plane kit half built. Needs 46 x 30, 25 high.
--   Heroes.paintJar(k, at, s?): Kit            jam jar of paint brushes, with a bather. Needs 22 x 16, 27 high.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local M = Enum.Material
local SP = M.SmoothPlastic
local FINE: Kit.Opts = { shadow = false }

local Heroes = {}

local function paint(r: number, g: number, b: number, shine: number?): Look
	return { c = rgb(r, g, b), m = SP, r = shine or 0.04 }
end

local function place(k: Kit, name: string, at: CFrame | Vector3): Kit
	return k:group(name, at)
end

-- Grandmother's kettle: soot below, a dent, a sticking plaster, a rope grip worn thin
function Heroes.kettle(k: Kit, at: CFrame | Vector3, size: number?, q: boolean?): (Kit, Vector3)
	local s = size or 1
	local g = place(k, "Kettle", at)
	local copper = paint(196, 106, 68, 0.17)
	local deep = paint(150, 74, 46, 0.12)
	local soot = paint(62, 48, 44, 0)
	g:cyl(Vector3.zero, 6.6 * s, 0.7 * s, soot)
	g:cyl(v3(0, 0.7 * s, 0), 7.2 * s, 0.9 * s, soot)
	g:cyl(v3(0, 3 * s, 0), 7.3 * s, 5.4 * s, copper, { q = q })
	g:egg(v3(17.6, 14.6, 17.6) * s, v3(0, 6.2 * s, 0), copper)
	g:egg(v3(17, 7, 17) * s, v3(0, 3.7 * s, 0), Kit.paint(deep, rgb(112, 62, 44))) -- where the flames have licked it
	g:cyl(v3(0, 6.2 * s, 0), 8.92 * s, 0.55 * s, deep) -- seam, with rivets
	for i = 0, 7 do
		local a = i * math.pi / 4 + 0.3
		g:ball(v3(math.cos(a) * 8.9, 6.5, math.sin(a) * 8.9) * s, 0.34 * s, L.brass, FINE)
	end
	-- shoulder and neck
	g:cyl(v3(0, 11.9 * s, 0), 4.8 * s, 0.8 * s, deep)
	g:cyl(v3(0, 12.7 * s, 0), 4.2 * s, 0.6 * s, copper)
	-- an old repair: a brass patch, and a sticking plaster where that did not help
	local patch = g:at(CFrame.new(v3(-4.55, 7.6, 7.05) * s) * CFrame.Angles(0, rad(-33), 0) * CFrame.Angles(rad(-10), 0, rad(9)))
	patch:box(v3(4, 3.2, 0.9) * s, Vector3.zero, Kit.paint(L.brass, rgb(206, 158, 84)))
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			patch:ball(v3(x * 1.5, y * 1.1, 0.45) * s, 0.26 * s, deep, FINE)
		end
	end
	for _, turn in { 38, -48 } do
		g:box(
			v3(6, 1.7, 0.5) * s,
			CFrame.new(v3(3.4, 3.4, 8.2) * s) * CFrame.Angles(rad(12), rad(22), rad(turn)),
			paint(236, 196, 158, 0),
			FINE
		)
	end
	-- lid
	local lid = g:group(if q then "KettleLid" else "Lid")
	lid:cyl(v3(0, 13.3 * s, 0), 3.7 * s, 0.6 * s, copper)
	lid:egg(v3(6.6, 2.6, 6.6) * s, v3(0, 13.9 * s, 0), copper)
	lid:cyl(v3(0, 14.8 * s, 0), 0.6 * s, 1 * s, L.brass)
	lid:ball(v3(0, 16.6 * s, 0), 1.3 * s, L.oakDark)
	-- a swan-neck spout, thick at the root
	local elbow, mouth = v3(10.2, 6.2, 0) * s, v3(12.6, 12.2, 0) * s
	g:egg(v3(6, 5.6, 5.2) * s, v3(7, 4.4, 0) * s, copper)
	g:rod(v3(7, 4.4, 0) * s, elbow, 1.9 * s, copper)
	g:ball(elbow, 1.9 * s, copper)
	g:rod(elbow, mouth, 1.55 * s, copper)
	local tip = mouth + v3(0.7, 1.2, 0) * s
	g:rod(mouth, tip, 1.8 * s, deep)
	g:egg(v3(0.7, 1.7, 0.7) * s, tip + v3(0.9, -2.2, 0) * s, paint(206, 226, 232, 0.2), FINE) -- one drop, forever about to fall
	-- arched handle: brass, bound with rope on top
	local arc = {
		v3(-5.4, 9.8, 0),
		v3(-6.6, 14, 0),
		v3(-5.8, 18, 0),
		v3(-3, 20.6, 0),
		v3(3, 20.6, 0),
		v3(5.8, 18, 0),
		v3(6.6, 14, 0),
		v3(5.4, 9.8, 0),
	}
	for i = 1, #arc - 1 do
		if i ~= 4 then
			g:rod(arc[i] * s, arc[i + 1] * s, 0.55 * s, L.brass)
			g:ball(arc[if i > 4 then i else i + 1] * s, 0.56 * s, L.brass)
		end
	end
	g:rod(arc[4] * s, arc[5] * s, 0.75 * s, L.oakDark)
	for i = 0, 6 do
		local x = -2.7 + i * 0.9
		g:rod(
			v3(x - 0.36, 20.6 + math.abs(i - 3) % 2 * 0.06, 0) * s,
			v3(x + 0.36, 20.6, 0) * s,
			(1.12 - i % 3 * 0.07) * s,
			{ c = rgb(206, 182, 138), m = M.SmoothPlastic },
			FINE
		)
	end
	g:rod(v3(2.8, 20.2, 0.8) * s, v3(3.5, 17, 1.4) * s, 0.24 * s, { c = rgb(206, 182, 138), m = M.SmoothPlastic }, FINE) -- loose end
	for _, x in { -1, 1 } do
		g:rod(v3(x * 5.4, 9.8, -1.2) * s, v3(x * 5.4, 9.8, 1.2) * s, 1 * s, L.brass)
	end
	return g, tip
end

-- A little flat plane, nose to the right, drawn from a few shapes on a card. x, y is its middle.
local function drawing(k: Kit, x: number, y: number, z: number, s: number, tilt: number, body: Look, wing: Look, ink: Look)
	local p = k:at(CFrame.new(x, y, z) * CFrame.Angles(0, 0, tilt))
	p:egg(v3(3, 9.6, 0.5) * s, CFrame.new(v3(2.4, 3.6, -0.2) * s) * CFrame.Angles(0, 0, -0.42), Kit.shade(wing, 0.72), FINE) -- far wing
	p:egg(v3(3, 5.6, 0.6) * s, CFrame.new(v3(-6.6, 2.2, -0.1) * s) * CFrame.Angles(0, 0, 0.45), wing, FINE) -- fin
	p:egg(v3(16, 3.8, 0.8) * s, v3(-0.4, 0, 0) * s, body, FINE)
	p:egg(v3(4.4, 4, 1) * s, v3(5, 0, 0) * s, wing, FINE) -- cowling
	p:egg(v3(0.9, 8.6, 0.4) * s, v3(7.3, 0, 0.2) * s, ink, FINE)
	p:egg(v3(1.7, 1.5, 0.6) * s, v3(7.4, 0, 0.3) * s, L.cream, FINE)
	p:egg(v3(3.6, 2.6, 0.6) * s, v3(0.8, 1.7, -0.05) * s, paint(196, 226, 232), FINE)
	p:egg(v3(3.8, 11.4, 0.6) * s, CFrame.new(v3(-1.2, -4.4, 0.5) * s) * CFrame.Angles(0, 0, -0.42), wing, FINE) -- near wing
	p:egg(v3(2.4, 2.4, 0.4) * s, v3(-2, -6.2, 0.75) * s, L.cream, FINE)
end

function Heroes.planeKit(k: Kit, at: CFrame | Vector3, size: number?): Kit
	local s = size or 1
	local base = place(k, "PlaneKit", at)
	local g = base
	local function p(x: number, y: number, z: number): Vector3
		return v3(x, y, z) * s
	end
	local ink = paint(52, 54, 66)
	local card = paint(226, 208, 176, 0)
	local teal, orange, plum = paint(58, 132, 136), paint(232, 130, 58), paint(112, 72, 104)
	-- the lid stands at the back, a little crooked: this is the picture everybody remembers
	local lid = g:at(CFrame.new(p(-4, 11.8, -10)) * CFrame.Angles(rad(-11), rad(6), rad(-1.5)))
	lid:box(p(34, 23, 2.4), Vector3.zero, plum, { q = true }) -- it looks solid, so it is
	lid:box(p(32.4, 21.4, 0.4), p(0, 0, 1.2), paint(246, 206, 120), FINE)
	for i = 0, 4 do -- sun rays, fanning out of the corner
		local a = rad(10 + i * 18)
		local long = math.min(31 / math.max(math.cos(a), 0.05), 20.4 / math.max(math.sin(a), 0.05), 34)
		lid:box(
			p(long, 2.2, 0.3),
			CFrame.new(p(-16, -10.2, 1.4)) * CFrame.Angles(0, 0, a) * CFrame.new(p(long / 2, 0, 0)),
			paint(250, 226, 156),
			FINE
		)
	end
	lid:egg(p(15, 5, 0.6), p(-9, 7, 1.5), paint(252, 244, 226), FINE)
	lid:egg(p(9, 5, 0.6), p(-5, 8.2, 1.4), paint(252, 244, 226), FINE)
	lid:egg(p(12, 3.8, 0.6), p(11.6, -1.4, 1.5), paint(252, 244, 226), FINE)
	drawing(lid, 1.4 * s, 3.4 * s, 2 * s, 1.12 * s, 0.3, orange, teal, ink)
	lid:box(p(32.4, 4.6, 0.6), p(0, -8.4, 1.6), plum, FINE)
	for i, w in { 5.4, 3.2, 6.4, 4.6 } do -- a title nobody can quite read, bright and chunky
		lid:box(
			p(w, 2.2, 0.4),
			CFrame.new(p(-15 + i * 6 - (if i % 2 == 0 then 0.6 else 0), -8.4, 2)),
			if i == 3 then orange else L.cream,
			FINE
		)
	end
	-- the tray, with what is left on its frame
	local tray = g:at(CFrame.new(p(10, 0, 3)) * CFrame.Angles(0, rad(-14), 0))
	tray:box(p(20, 0.8, 14), p(0, 0.4, 0), card)
	for _, z in { -1, 1 } do
		tray:box(p(20, 3.6, 0.6), p(0, 1.8, z * 7), plum, FINE)
	end
	for _, x in { -1, 1 } do
		tray:box(p(0.6, 3.6, 14.4), p(x * 10, 1.8, 0), plum, FINE)
	end
	for _, z in { -4.6, 0.4, 5 } do
		tray:rod(p(-8.6, 2.4, z), p(8.6, 2.4, z), 0.3 * s, teal, FINE)
	end
	for _, x in { -8.6, -1, 8.6 } do
		tray:rod(p(x, 2.4, -4.6), p(x, 2.4, 5), 0.3 * s, teal, FINE)
	end
	tray:rod(p(3.6, 2.5, -2), p(4.4, 2.5, -2), 1.7 * s, teal, FINE) -- wheels and a tailplane still hanging there
	tray:box(p(6, 0.5, 2), CFrame.new(p(3.4, 2.7, 2.7)) * CFrame.Angles(0, 0.05, 0), teal, FINE)
	tray:egg(p(1.6, 0.6, 5), p(-5, 2.6, -2), teal, FINE)
	-- the model so far: one wing on, the other lying beside it
	local m = g:at(CFrame.new(p(-9, 2.6, 5)) * CFrame.Angles(0, rad(28), rad(-7)))
	m:egg(p(15, 3.8, 3.8), Vector3.zero, orange)
	m:rod(p(3.6, 0, 0), p(6.6, 0, 0), 2.05 * s, teal)
	m:egg(p(2.4, 3.8, 3.8), p(6.6, 0, 0), teal, FINE)
	m:box(p(3.6, 0.6, 10), CFrame.new(p(1.4, -0.4, 5.6)) * CFrame.Angles(rad(-6), 0, 0), teal)
	m:box(p(1, 0.66, 10), CFrame.new(p(1.4, -0.4, 5.62)) * CFrame.Angles(rad(-6), 0, 0), L.cream, FINE)
	m:box(p(2.4, 0.4, 6), p(-6, 0.5, 0), teal, FINE)
	m:wedge(p(0.5, 3.6, 3), CFrame.new(p(-6, 2, 0)) * CFrame.Angles(0, math.pi / 2, 0), teal, FINE)
	m:egg(p(3.4, 2.4, 2.4), p(0.6, 1.8, 0), paint(168, 206, 216, 0.2), FINE)
	g:box(p(3.6, 0.6, 10), CFrame.new(p(-19, 0.4, 6)) * CFrame.Angles(0, rad(64), 0), teal)
	-- glue: squeezed flat, and it got out
	local tube = g:at(CFrame.new(p(2, 0.9, 13)) * CFrame.Angles(0, rad(-24), 0))
	tube:box(p(7, 1.4, 2.8), Vector3.zero, paint(240, 200, 84))
	tube:box(p(2.2, 1.5, 2.9), p(0.4, 0, 0), paint(206, 84, 70), FINE)
	tube:rod(p(3.5, 0, 0), p(5, 0, 0), 0.6 * s, ink, FINE)
	tube:egg(p(5, 0.8, 3.4), p(6.8, -0.7, 0.3), paint(244, 242, 226, 0.2), FINE)
	-- instructions, step four of ninety
	local page = g:at(CFrame.new(p(-13, 0.12, 13)) * CFrame.Angles(0, rad(12), 0))
	page:box(p(13, 0.16, 8), Vector3.zero, paint(248, 244, 232, 0), FINE)
	for i = 0, 2 do
		page:box(p(3.2, 0.1, 5.2), p(-4 + i * 4, 0.1, 0), paint(204, 216, 214, 0), FINE)
		page:box(p(2.2, 0.1, 0.5), CFrame.new(p(-4 + i * 4, 0.18, -0.4)) * CFrame.Angles(0, i * 0.8, 0), ink, FINE)
	end
	-- a paint pot with its lid off
	g:cyl(p(20, 0, 13), 2.1 * s, 2.6 * s, L.steel)
	g:cyl(p(20, 2.5, 13), 1.8 * s, 0.2 * s, orange, FINE)
	return base
end

function Heroes.paintJar(k: Kit, at: CFrame | Vector3, size: number?): Kit
	local s = size or 1
	local g = place(k, "PaintJar", at)
	local function p(x: number, y: number, z: number): Vector3
		return v3(x, y, z) * s
	end
	local water: Look = { c = rgb(122, 126, 158), m = M.Glass, t = 0.2, r = 0.04 }
	g:cyl(p(0, 0, 0), 5.4 * s, 0.6 * s, L.glassJar)
	g:cyl(p(0, 0.6, 0), 5.1 * s, 7 * s, water)
	g:cyl(p(0, 7.6, 0), 5 * s, 0.16 * s, paint(150, 146, 176, 0.16), FINE)
	g:cyl(p(0, 0.4, 0), 5.7 * s, 11 * s, { c = rgb(214, 232, 234), m = M.Glass, t = 0.72, r = 0.1 }, FINE)
	for i = 0, 2 do -- screw thread
		g:cyl(p(0, 11.4 + i * 0.7, 0), (5.2 - i % 2 * 0.25) * s, 0.5 * s, { c = rgb(206, 224, 226), m = M.Glass, t = 0.45, r = 0.1 }, FINE)
	end
	-- the label somebody painted over
	g:box(p(6, 5, 0.4), CFrame.new(p(0, 5, 5.5)) * CFrame.Angles(0, 0, 0.06), paint(244, 232, 204, 0))
	g:egg(p(3.4, 3, 0.5), p(-0.4, 5, 5.7), paint(198, 66, 74), FINE) -- a strawberry
	g:box(p(1.8, 0.7, 0.6), CFrame.new(p(-0.2, 6.6, 5.7)) * CFrame.Angles(0, 0, 0.2), paint(96, 142, 80), FINE)
	g:egg(p(4.4, 2, 0.4), CFrame.new(p(1.4, 3.6, 5.76)) * CFrame.Angles(0, 0, 0.5), paint(86, 156, 160), FINE)
	-- brushes, no two alike, leaning out all ways
	local function brush(foot: Vector3, tip: Vector3, wide: number, wood: Look, hair: Look, flat: boolean?)
		local d = tip - foot
		local function on(t: number): Vector3
			return foot + d * t
		end
		g:rod(on(0), on(0.68), wide * 0.5 * s, wood)
		g:rod(on(0.68), on(0.8), wide * 0.62 * s, L.steel, FINE)
		local cf = Kit.along(on(0.79), on(1)) * CFrame.Angles(rad(90), 0, 0)
		if flat then
			g:box(v3(wide * 2.4 * s, (d * 0.21).Magnitude, wide * 0.8 * s), cf, hair, FINE)
			g:box(
				v3(wide * 2.45 * s, (d * 0.07).Magnitude, wide * 0.86 * s),
				Kit.along(on(0.93), on(1)) * CFrame.Angles(rad(90), 0, 0),
				paint(86, 156, 160),
				FINE
			)
		else
			g:egg(v3(wide * 1.5 * s, (d * 0.3).Magnitude, wide * 1.5 * s), cf, hair, FINE)
		end
	end
	brush(p(1.6, 1, -2), p(-6.6, 25, -2.4), 1.5, paint(178, 72, 62), paint(230, 162, 62))
	brush(p(-2.4, 1, 0), p(6.8, 23, -3.4), 1.1, paint(232, 190, 96), paint(96, 74, 118))
	brush(p(-1, 1, -3), p(1.4, 27, -5), 1.7, paint(96, 128, 112), L.linen, true)
	brush(p(3, 1, 1), p(-2, 20, 2.4), 0.8, paint(66, 74, 104), paint(206, 92, 90))
	-- a toy pilot has mistaken it for a bath
	local skin = paint(236, 184, 146)
	g:ball(p(2.6, 13, 3.4), 2.1 * s, skin)
	g:egg(p(4.5, 2.9, 4.5), p(2.6, 14.2, 3.2), L.leather, FINE)
	for _, x in { -1, 1 } do
		g:rod(p(2.6 + x * 0.9, 13.5, 5), p(2.6 + x * 0.9, 13.5, 5.5), 0.72 * s, L.brass, FINE)
		g:rod(p(2.6 + x * 0.9, 13.5, 5.3), p(2.6 + x * 0.9, 13.5, 5.6), 0.5 * s, paint(150, 214, 226, 0.2), FINE)
		g:rod(p(2.6 + x * 1.8, 11.4, 3.8), p(2.6 + x * 3, 12.8, 5.4), 0.62 * s, skin, FINE)
	end
	-- lid as a palette, a ring where the jar stood before
	g:cyl(p(9, 0, 5), 4.2 * s, 0.9 * s, paint(186, 64, 62))
	for i, c in { { 232, 170, 66 }, { 86, 156, 160 }, { 214, 96, 88 } } do
		local a = i * 2.1
		g:egg(p(2.8, 1, 2.4), p(9 + math.cos(a) * 1.9, 1, 5 + math.sin(a) * 1.9), paint(c[1], c[2], c[3], 0.12), FINE)
	end
	g:hoop(CFrame.new(p(-6.4, 0.06, 4)) * CFrame.Angles(rad(90), 0, 0), 4.6 * s, 0.14, 12, paint(150, 132, 164), FINE, 20, 290)
	return g
end

return Heroes
