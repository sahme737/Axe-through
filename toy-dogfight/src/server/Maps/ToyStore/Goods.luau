--!strict
-- Everything Puddlewick Toys sells. Every design is invented and stands on y = 0 of `at`, front towards +Z.
-- All of it is decoration; whoever places it draws the solid shape. `s` is a scale, 1 = a hand-sized toy, 8 to 14 studs.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
type Kit = Kit.Kit
type Look = Kit.Look
type At = CFrame | Vector3

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L = Kit.L
local FINE: Kit.Opts = { shadow = false }

local Goods = {}

local function p(r: number, g: number, b: number, shine: number?): Look
	return { c = rgb(r, g, b), m = M.SmoothPlastic, r = shine or 0.05 }
end
-- The shop's own colours: old tin, brass, felt and brown paper. No strong red or blue: those belong to the planes.
local P = {
	coral = p(142, 72, 54),
	mint = p(106, 136, 118),
	mustard = p(178, 132, 60),
	plum = p(84, 54, 66),
	teal = p(40, 84, 86),
	peach = p(192, 148, 114),
	sky = p(98, 124, 138),
	lilac = p(108, 98, 116),
	moss = p(92, 100, 62),
	choc = p(84, 60, 46),
	pink = p(154, 106, 102),
	night = p(34, 39, 56),
	cream = p(202, 188, 156),
	paper = p(212, 200, 170, 0),
	ink = p(38, 35, 40),
	grey = p(118, 120, 122, 0),
	fur = p(136, 96, 64, 0),
	honey = p(166, 120, 70, 0),
	tin = { c = rgb(162, 166, 168), m = M.Metal, r = 0.16 },
	card = { c = rgb(158, 122, 84), m = M.SmoothPlastic, r = 0 },
	glow = { c = rgb(255, 190, 108), m = M.Neon },
	glass = { c = rgb(206, 226, 230), m = M.Glass, t = 0.6, r = 0.1 },
} :: { [string]: Look }
Goods.P = P
-- Painted tin: the same colour on metal
local function tinned(look: Look): Look
	return { c = look.c, m = M.Metal, r = 0.1 }
end
Goods.tinned = tinned
Goods.look = p

-- General Crumbs prints in brown: never red on white
Goods.BROWN = rgb(70, 42, 26)

local SIDES = { -1, 1 }

export type SignOpts = { thick: number?, font: Enum.Font?, turn: number?, light: number? }

-- A plate with printed words, reading towards +Z.
function Goods.sign(k: Kit, at: At, w: number, h: number, text: string, back: Look, ink: Color3, opts: SignOpts?): BasePart
	local o: SignOpts = opts or {}
	local cf = if typeof(at) == "Vector3" then CFrame.new(at) else at :: CFrame
	if back == P.paper and w < 30 then -- notes are finds, not wallpaper
		w, h = w * 0.76, h * 0.76
	end
	local plate = k:box(v3(w, h, o.thick or 0.5), cf * CFrame.Angles(0, 0, rad(o.turn or 0)), back, { shadow = false, name = "Sign" })
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Words"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = if w > 30 then 12 else 22
	gui.LightInfluence = o.light or 1
	gui.MaxDistance = 320
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.86)
	label.Position = UDim2.fromScale(0.04, 0.07)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = ink
	label.Font = o.font or Enum.Font.Bodoni
	label.Parent = gui
	gui.Parent = plate
	return plate
end
local sign = Goods.sign

-- Two eyes on a face that looks along +Z
local function eyes(k: Kit, x: number, y: number, z: number, gap: number, r: number)
	for _, s in SIDES do
		k:ball(v3(x + s * gap, y, z), r * 0.8, P.ink, FINE) -- boot buttons
	end
end

-- Soft toys --------------------------------------------------------------------------------------------------
export type Pose = { patch: Look?, scarf: Look?, wave: boolean?, ears: string?, belly: Look? }
-- Sitting animal. ears: "round" (bear), "long" (rabbit), "point" (cat), "flop" (dog)
function Goods.plush(k: Kit, at: At, s: number, fur: Look, pose: Pose?): Kit
	local g = k:group("Plush", at)
	local o: Pose = pose or {}
	local belly = o.belly or Kit.shade(fur, 1.25)
	g:egg(v3(7.6, 8, 6.6) * s, v3(0, 3.9, 0) * s, fur)
	g:egg(v3(5, 5.4, 2) * s, v3(0, 3.7, 2.6) * s, belly, FINE)
	g:egg(v3(7, 6.2, 6) * s, v3(0, 10, 0.4) * s, fur)
	g:egg(v3(3.6, 2.7, 2.8) * s, v3(0, 9, 3) * s, belly, FINE)
	g:egg(v3(1.2, 0.8, 0.8) * s, v3(0, 9.8, 4.3) * s, P.ink, FINE)
	eyes(g, 0, 10.8 * s, 3 * s, 1.5 * s, 0.5 * s)
	for _, e in SIDES do
		g:egg(v3(2.9, 2.9, 5.4) * s, CFrame.new(v3(e * 2.8, 1.5, 3.6) * s) * CFrame.Angles(0, rad(e * 14), 0), fur, FINE) -- leg
		g:egg(v3(2, 2, 0.6) * s, CFrame.new(v3(e * 3.5, 1.6, 6.1) * s) * CFrame.Angles(0, rad(e * 14), 0), belly, FINE) -- sole
		local up = o.wave and e == 1
		g:egg(
			v3(2.4, 5.6, 2.4) * s,
			if up
				then CFrame.new(v3(4.6, 8.2, 0.6) * s) * CFrame.Angles(0, 0, rad(-34))
				else CFrame.new(v3(e * 4, 4.6, 1.2) * s) * CFrame.Angles(rad(-20), 0, rad(e * 24)),
			fur,
			FINE
		)
		local ear = o.ears or "round"
		if ear == "long" then
			g:egg(
				v3(1.7, 6.6, 1.1) * s,
				CFrame.new(v3(e * 1.7, 15, 0) * s) * CFrame.Angles(rad(-8), 0, rad(e * (if e == 1 then -34 else -6))),
				fur,
				FINE
			)
		elseif ear == "point" then
			g:wedge(v3(0.9, 2.6, 2.2) * s, CFrame.new(v3(e * 2.3, 13.2, 0) * s) * CFrame.Angles(0, rad(e * 90), 0), fur, FINE)
		elseif ear == "flop" then
			g:egg(
				v3(1.4, 4.8, 2.6) * s,
				CFrame.new(v3(e * 3.7, 9.8, 0.3) * s) * CFrame.Angles(0, 0, rad(e * 12)),
				Kit.shade(fur, 0.7),
				FINE
			)
		else
			g:ball(v3(e * 2.7, 12.7, 0) * s, 1.4 * s, fur, FINE)
			g:ball(v3(e * 2.7, 12.6, 0.7) * s, 0.9 * s, belly, FINE)
		end
	end
	if o.patch then
		g:box(v3(2.4, 2, 0.3) * s, CFrame.new(v3(-2, 5.2, 3.15) * s) * CFrame.Angles(rad(-18), rad(-20), rad(12)), o.patch :: Look, FINE)
	end
	if o.scarf then
		g:cyl(v3(0, 6.7, 0.2) * s, 3.1 * s, 1.1 * s, o.scarf :: Look)
		g:box(v3(1.5, 4.4, 0.5) * s, CFrame.new(v3(1.6, 5, 3.4) * s) * CFrame.Angles(rad(-6), 0, rad(-9)), o.scarf :: Look, FINE)
	end
	return g
end

function Goods.elephant(k: Kit, at: At, s: number, hide: Look)
	local g = k:group("Elephant", at)
	g:egg(v3(9, 9, 12) * s, v3(0, 7.4, -2) * s, hide)
	for _, x in SIDES do
		for _, z in { -5.4, 1.4 } do
			g:cyl(v3(x * 2.7, 0, z) * s, 1.5 * s, 4.6 * s, hide)
		end
		g:egg(v3(1, 6.6, 5) * s, CFrame.new(v3(x * 4.7, 10.6, 3) * s) * CFrame.Angles(0, rad(x * 26), 0), Kit.shade(hide, 0.86), FINE)
		g:egg(v3(0.6, 0.6, 2.2) * s, v3(x * 1.5, 8, 7.8) * s, P.cream, FINE)
	end
	g:egg(v3(7, 7.4, 6.4) * s, v3(0, 10.6, 4.8) * s, hide)
	local bend = { v3(0, 9.6, 7.4), v3(0, 6.4, 9.2), v3(0, 5.4, 11.4), v3(0, 7.4, 12.8) }
	for i = 1, 3 do
		g:rod(bend[i] * s, bend[i + 1] * s, (1.35 - i * 0.2) * s, hide, FINE)
		g:ball(bend[i + 1] * s, (1.35 - i * 0.2) * s, hide, FINE)
	end
	eyes(g, 0, 11.6 * s, 7.4 * s, 1.9 * s, 0.45 * s)
end

function Goods.penguin(k: Kit, at: At, s: number, back: Look, hat: Look?)
	local g = k:group("Penguin", at)
	g:egg(v3(6, 9, 5.4) * s, v3(0, 5, 0) * s, back)
	g:egg(v3(4.4, 6.8, 2) * s, v3(0, 4.7, 2) * s, P.cream, FINE)
	g:wedge(v3(1.6, 1, 1.9) * s, CFrame.new(v3(0, 7.2, 3.2) * s) * CFrame.Angles(0, math.pi, 0), P.mustard, FINE)
	eyes(g, 0, 8 * s, 2.2 * s, 1.1 * s, 0.38 * s)
	for _, x in SIDES do
		g:egg(v3(1.2, 5, 2.4) * s, CFrame.new(v3(x * 3.2, 5, 0) * s) * CFrame.Angles(0, 0, rad(x * 18)), back, FINE)
		g:egg(v3(2.2, 0.8, 3) * s, v3(x * 1.4, 0.4, 1.4) * s, P.mustard, FINE)
	end
	if hat then
		g:cyl(v3(0, 9, 0) * s, 2 * s, 1.5 * s, hat, FINE)
		g:ball(v3(0, 11, 0) * s, 0.9 * s, P.cream, FINE)
	end
end

function Goods.octopus(k: Kit, at: At, s: number, skin: Look, reach: number?)
	local g = k:group("Octopus", at)
	g:egg(v3(9, 9.4, 8.4) * s, v3(0, 7, 0) * s, skin)
	for _, x in SIDES do
		g:ball(v3(x * 1.8, 7.4, 3.9) * s, 0.45 * s, P.ink, FINE)
	end
	for i = 0, 6 do
		local a = rad(i * 51.4 + 12)
		local d = v3(math.cos(a), 0, math.sin(a))
		g:rod((d * 2.6 + v3(0, 3.4, 0)) * s, (d * 6.4 + v3(0, 0.8, 0)) * s, 1 * s, skin, FINE)
		g:ball((d * 6.8 + v3(0, 0.9 + i % 2 * 0.5, 0)) * s, 1.1 * s, Kit.shade(skin, 1.15), FINE)
	end
	if reach then -- one arm has found the edge
		g:rod(v3(2, 1.4, 4) * s, v3(3, 0.6, reach), 1 * s, skin, FINE)
		g:rod(v3(3, 0.6, reach), v3(3.6, -7, reach + 0.5), 0.9 * s, skin, FINE)
		g:ball(v3(3.6, -7.4, reach + 0.5), 1.2 * s, Kit.shade(skin, 1.15), FINE)
	end
end

function Goods.sheep(k: Kit, at: At, s: number, wool: Look)
	local g = k:group("Sheep", at)
	g:egg(v3(9, 6.4, 5.6) * s, v3(0, 5.4, 0) * s, wool)
	for i = 0, 4 do
		g:ball(v3(-3 + i * 1.6, 7.4 + i % 2 * 0.5, (i % 2 - 0.5) * 2) * s, 1.5 * s, wool, FINE)
	end
	g:egg(v3(3.6, 3.4, 3) * s, v3(5, 6.6, 1) * s, P.ink, FINE)
	for _, z in SIDES do
		g:ball(v3(5.6, 7.2, 1 + z * 1.4) * s, 0.3 * s, L.brass, FINE)
		for _, x in SIDES do
			g:cyl(v3(x * 2.6, 0, z * 1.4) * s, 0.55 * s, 3.4 * s, P.ink, FINE)
		end
	end
end

function Goods.snail(k: Kit, at: At, s: number, body: Look, shell: Look)
	local g = k:group("Snail", at)
	g:egg(v3(15, 2.8, 4) * s, v3(0, 1.4, 0) * s, body)
	g:rod(v3(5.8, 1.6, 0) * s, v3(7.4, 6, 0) * s, 1.3 * s, body)
	g:ball(v3(7.5, 6.4, 0) * s, 1.8 * s, body)
	for _, z in SIDES do
		g:rod(v3(7.6, 7.4, z * 0.7) * s, v3(8.4, 10, z * 1.6) * s, 0.25 * s, body, FINE)
		g:ball(v3(8.4, 10.2, z * 1.6) * s, 0.7 * s, P.ink, FINE)
	end
	for i, r in { 5.4, 4, 2.5, 1.1 } do
		g:rod(v3(-1.4, 6, -1.9 - i * 0.25) * s, v3(-1.4, 6, 1.9 + i * 0.25) * s, r * s, if i % 2 == 1 then shell else P.cream)
	end
end

function Goods.giraffe(k: Kit, at: At, s: number)
	local g = k:group("Giraffe", at)
	g:egg(v3(7.6, 5, 4) * s, v3(0, 9, 0) * s, P.mustard)
	for _, x in SIDES do
		for _, z in SIDES do
			g:rod(v3(x * 2.4, 8, z) * s, v3(x * 2.9, 0, z * 1.3) * s, 0.6 * s, P.mustard, FINE)
		end
	end
	g:rod(v3(2.6, 10, 0) * s, v3(5.6, 20, 0) * s, 1.1 * s, P.mustard)
	g:egg(v3(4.8, 2.6, 2.4) * s, v3(6.9, 20.6, 0) * s, P.mustard)
	for i = 0, 6 do
		g:ball(v3(-2.4 + i * 1.1, 9.6 + math.max(0, i - 3) * 2.6, 0.9 + (if i < 4 then 0.8 else 0)) * s, 0.8 * s, P.choc, FINE)
	end
	for _, z in SIDES do
		g:rod(v3(5.8, 21.6, z * 0.5) * s, v3(5.6, 23.2, z * 0.6) * s, 0.2 * s, P.choc, FINE)
		g:ball(v3(6.8, 21.2, z * 1.1) * s, 0.35 * s, P.ink, FINE)
	end
end

function Goods.dino(k: Kit, at: At, s: number, skin: Look, hat: boolean?)
	local g = k:group("Dinosaur", at)
	local dark = Kit.shade(skin, 0.75)
	g:egg(v3(12, 8, 7) * s, v3(0, 6.6, 0) * s, skin)
	for _, x in { -3, 3 } do
		for _, z in SIDES do
			g:cyl(v3(x, 0, z * 2) * s, 1.3 * s, 4.4 * s, skin, FINE)
		end
	end
	g:rod(v3(4.6, 8, 0) * s, v3(7.6, 14, 0) * s, 1.5 * s, skin)
	g:egg(v3(6, 3.6, 3.6) * s, v3(8.8, 15, 0) * s, skin)
	for _, z in SIDES do
		g:ball(v3(8.8, 16, z * 1.5) * s, 0.6 * s, P.ink, FINE)
	end
	g:rod(v3(-4.6, 6.6, 0) * s, v3(-9, 4.4, 0) * s, 1.6 * s, skin, FINE)
	g:rod(v3(-9, 4.4, 0) * s, v3(-13, 5.4, 0) * s, 0.9 * s, skin, FINE)
	for i = 0, 4 do
		g:wedge(
			v3(0.6, 2.4, 2) * s,
			CFrame.new(v3(-4.4 + i * 2.1, 11 - math.abs(i - 2) * 0.5, 0) * s) * CFrame.Angles(0, rad(90), 0),
			dark,
			FINE
		)
	end
	if hat then
		for i = 0, 3 do
			g:cyl(v3(8.4, 16.6 + i * 1.1, 0) * s, (1.7 - i * 0.42) * s, 1.12 * s, if i % 2 == 0 then P.coral else P.mustard, FINE)
		end
	end
end

function Goods.duck(k: Kit, at: At, s: number, look: Look?)
	local g = k:group("Duck", at)
	local c = look or P.mustard
	g:egg(v3(7, 5.4, 9.4) * s, v3(0, 2.9, 0) * s, c)
	g:egg(v3(3, 2, 3) * s, CFrame.new(v3(0, 4.4, -4.4) * s) * CFrame.Angles(rad(40), 0, 0), c, FINE)
	g:ball(v3(0, 7.2, 2.4) * s, 2.7 * s, c)
	g:egg(v3(2.8, 0.9, 2.6) * s, v3(0, 6.8, 5.2) * s, P.coral, FINE)
	eyes(g, 0, 8 * s, 4.4 * s, 1.1 * s, 0.4 * s)
end

-- Tin and wind-up ------------------------------------------------------------------------------------------------
function Goods.robot(k: Kit, at: At, s: number, body: Look, trim: Look, mood: number?): Kit
	local g = k:group("Robot", at)
	body = tinned(body)
	trim = tinned(trim)
	local m = mood or 0
	for _, x in SIDES do
		g:box(v3(2.6, 1.4, 4) * s, v3(x * 1.9, 0.7, 0.5) * s, trim)
		g:cyl(v3(x * 1.9, 1.4, 0) * s, 0.8 * s, 2 * s, P.tin, FINE)
		g:ball(v3(x * 4.4, 8.6, 0) * s, 1.1 * s, trim, FINE)
		local hand = if m == 1 and x == 1 then v3(5.8, 13, 1) else v3(x * 5.2, 4.8, 1.6)
		g:rod(v3(x * 4.4, 8.6, 0) * s, hand * s, 0.55 * s, P.tin, FINE)
		g:box(v3(1.4, 1.4, 1.4) * s, hand * s, trim, FINE)
	end
	g:box(v3(7.4, 6.4, 5) * s, v3(0, 6.6, 0) * s, body)
	g:box(v3(5, 3.4, 0.4) * s, v3(0, 7, 2.6) * s, Kit.shade(body, 0.7), FINE)
	for i = 0, 2 do
		g:ball(v3(-1.5 + i * 1.5, 7.6, 2.8) * s, 0.45 * s, if i == 1 then P.glow else trim, FINE)
	end
	g:box(v3(3.6, 0.5, 0.3) * s, v3(0, 6.1, 2.8) * s, P.tin, FINE)
	g:cyl(v3(0, 9.8, 0) * s, 1 * s, 0.8 * s, P.tin, FINE)
	g:box(v3(5.4, 4, 4.2) * s, CFrame.new(v3(0, 12.6, 0) * s) * CFrame.Angles(0, 0, rad(m * 7)), body)
	for _, x in SIDES do
		g:rod(
			v3(x * 1.3, 13 + x * m * 0.15, 2) * s,
			v3(x * 1.3, 13 + x * m * 0.15, 2.5) * s,
			(if m == 2 and x == 1 then 0.5 else 0.85) * s,
			P.glow,
			FINE
		)
	end
	g:box(v3(2.6, 0.3, 0.3) * s, v3(0, 11.2, 2.2) * s, P.ink, FINE)
	g:box(v3(0.5, 3.4, 0.5) * s, v3(3.6, 6, 2.4) * s, P.tin, FINE) -- paint rubbed off the edges
	g:box(v3(2.2, 0.4, 0.5) * s, CFrame.new(v3(-1.6, 14.5, 2) * s) * CFrame.Angles(0, 0, rad(m * 7)), P.tin, FINE)
	g:rod(v3(0, 14.6, 0) * s, v3(m * 0.4, 16.8, 0) * s, 0.2 * s, P.tin, FINE)
	g:ball(v3(m * 0.4, 17, 0) * s, 0.6 * s, trim, FINE)
	return g
end

-- Wind-up key, its shaft along +X from `at`
function Goods.key(k: Kit, at: At, s: number)
	local g = k:group("Key", at)
	g:rod(v3(0, 0, 0), v3(2.4, 0, 0) * s, 0.4 * s, L.brass, FINE)
	for _, y in SIDES do
		g:hoop(CFrame.new(v3(3.4, y * 1.1, 0) * s), 0.9 * s, 0.45 * s, 6, L.brass, FINE)
	end
end

function Goods.ufo(k: Kit, at: At, s: number, look: Look)
	local g = k:group("Ufo", at)
	look = tinned(look)
	g:egg(v3(15, 3.4, 15) * s, Vector3.zero, look)
	g:cyl(v3(0, -0.4, 0) * s, 7.8 * s, 0.6 * s, P.tin)
	g:ball(v3(0, 1.2, 0) * s, 3.2 * s, { c = rgb(176, 222, 206), m = M.Glass, t = 0.35, r = 0.15 }, FINE)
	g:egg(v3(2.2, 3, 2) * s, v3(0, 2.2, 0) * s, P.moss, FINE)
	for i = 0, 7 do
		local a = i * math.pi / 4
		g:ball(v3(math.cos(a) * 6.6, -0.9, math.sin(a) * 6.6) * s, 0.55 * s, P.glow, FINE)
	end
end

function Goods.rocket(k: Kit, at: At, s: number, body: Look, trim: Look)
	local g = k:group("Rocket", at)
	body = tinned(body)
	trim = tinned(trim)
	g:lathe(v3(0, 2.6, 0) * s, { { 1.9 * s, 1.4 * s }, { 2.6 * s, 3 * s }, { 2.8 * s, 3 * s } }, body)
	g:cyl(v3(0, 6.4, 0) * s, 2.9 * s, 0.7 * s, trim, FINE)
	g:egg(v3(5.6, 11, 5.6) * s, v3(0, 10, 0) * s, body)
	g:egg(v3(3.2, 5, 3.2) * s, v3(0, 13.4, 0) * s, trim, FINE)
	g:rod(v3(0, 9, 2) * s, v3(0, 9, 3) * s, 1.3 * s, L.brass, FINE)
	g:rod(v3(0, 9, 2.2) * s, v3(0, 9, 3.1) * s, 0.95 * s, P.glow, FINE)
	for i = 0, 2 do
		local a = rad(90 + i * 120)
		g:box(v3(0.6, 5, 3.4) * s, CFrame.Angles(0, a, 0) * CFrame.new(v3(0, 2.6, 3) * s) * CFrame.Angles(rad(-16), 0, 0), trim, FINE)
	end
end

function Goods.car(k: Kit, at: At, s: number, body: Look, kind: string?): Kit
	local g = k:group("Car", at)
	body = tinned(body)
	local t = kind or "car"
	g:box(v3(5, 2.2, 10) * s, v3(0, 2.2, 0) * s, body)
	for _, x in SIDES do
		for _, z in { -3, 3 } do
			g:rod(v3(x * 1.9, 1.4, z) * s, v3(x * 2.9, 1.4, z) * s, 1.4 * s, P.ink, FINE)
			g:rod(v3(x * 2.7, 1.4, z) * s, v3(x * 3, 1.4, z) * s, 0.7 * s, P.cream, FINE)
		end
		g:ball(v3(x * 1.6, 2.5, 5) * s, 0.55 * s, P.paper, FINE)
	end
	g:box(v3(5.1, 0.5, 0.4) * s, v3(0, 1.6, 5) * s, P.tin, FINE) -- bumper, and a chip in the paint
	g:box(v3(0.3, 0.7, 2.2) * s, v3(2.42, 2.7, 1.4) * s, P.tin, FINE)
	if t == "truck" then
		g:box(v3(5, 4, 3.4) * s, v3(0, 4.8, 3) * s, body)
		g:box(v3(4.2, 1.8, 0.3) * s, v3(0, 5.4, 4.8) * s, P.sky, FINE)
		g:box(v3(5.8, 0.6, 6.4) * s, v3(0, 3.8, -2) * s, P.mustard)
		for _, x in SIDES do
			g:box(v3(0.6, 3, 6.4) * s, v3(x * 2.9, 5, -2) * s, P.mustard, FINE)
		end
		g:box(v3(5.8, 3, 0.6) * s, v3(0, 5, -5.2) * s, P.mustard, FINE)
	elseif t == "racer" then
		g:egg(v3(3.6, 3, 5) * s, v3(0, 3.6, -0.6) * s, body, FINE)
		g:ball(v3(0, 5, -0.4) * s, 1.2 * s, P.cream, FINE)
		g:box(v3(5.6, 0.4, 1.4) * s, v3(0, 5.2, -4.6) * s, P.ink, FINE)
	else
		g:box(v3(4.2, 2, 5) * s, v3(0, 4.2, -0.6) * s, P.sky)
		g:box(v3(4.4, 0.6, 5.2) * s, v3(0, 5.4, -0.6) * s, body, FINE)
	end
	return g
end

function Goods.wagon(k: Kit, at: At, s: number, body: Look, kind: string)
	local g = k:group("Wagon", at)
	body = tinned(body)
	g:box(v3(4.6, 1, 9) * s, v3(0, 1.8, 0) * s, P.ink, FINE)
	for _, x in SIDES do
		for _, z in { -2.6, 2.6 } do
			g:rod(v3(x * 1.7, 1.1, z) * s, v3(x * 2.5, 1.1, z) * s, 1.1 * s, L.brass, FINE)
		end
	end
	if kind == "engine" then
		g:rod(v3(0, 4.4, -1.6) * s, v3(0, 4.4, 4.6) * s, 2 * s, body)
		g:rod(v3(0, 4.4, 4.4) * s, v3(0, 4.4, 5) * s, 1.6 * s, L.brass, FINE)
		g:box(v3(4.8, 5.4, 3.4) * s, v3(0, 5, -2.8) * s, body)
		g:box(v3(5.6, 0.6, 4.4) * s, v3(0, 7.9, -2.8) * s, P.ink, FINE)
		g:cyl(v3(0, 6, 3) * s, 0.7 * s, 2.2 * s, P.ink, FINE)
		g:cyl(v3(0, 8, 3) * s, 1.1 * s, 0.6 * s, L.brass, FINE)
		g:ball(v3(0, 6.4, 0.8) * s, 0.9 * s, L.brass, FINE)
	else
		g:box(v3(4.6, 2.8, 8.6) * s, v3(0, 3.6, 0) * s, body)
		for i = 0, 3 do
			g:ball(v3((i % 2 - 0.5) * 1.8, 5.2, -2.7 + i * 1.8) * s, 1.4 * s, if kind == "coal" then P.ink else L.oakLight, FINE)
		end
	end
end

-- Boxes and paper ----------------------------------------------------------------------------------------------
-- A cardboard product box: coloured, a paler band, words. `lean` tips it sideways.
function Goods.pack(k: Kit, at: At, w: number, h: number, d: number, look: Look, band: Look, words: string?, lean: number?): Kit
	local g = k:group("Pack", at):at(CFrame.Angles(0, 0, rad(lean or 0)))
	g:box(v3(w, h, d), v3(0, h / 2, 0), look)
	g:box(v3(w + 0.1, h * 0.12, d + 0.1), v3(0, h * 0.06, 0), Kit.shade(look, 0.7), FINE)
	if words then
		sign(g, v3(0, h * 0.8, d / 2), w * 0.9, h * 0.3, words, band, P.ink.c, { thick = 0.3 })
	else
		g:box(v3(w * 0.9, h * 0.2, 0.3), v3(0, h * 0.8, d / 2), band, FINE)
	end
	return g
end
-- The same with a window and something looking out: returns the pen on the shelf inside the window
function Goods.windowPack(k: Kit, at: At, w: number, h: number, d: number, look: Look, words: string): Kit
	local g = k:group("Pack", at)
	g:box(v3(w, h, d * 0.3), v3(0, h / 2, -d * 0.35), look)
	g:box(v3(w, h * 0.3, d), v3(0, h * 0.85, 0), look)
	g:box(v3(w, h * 0.08, d), v3(0, h * 0.04, 0), look, FINE)
	for _, x in SIDES do
		g:box(v3(w * 0.06, h * 0.7, d), v3(x * w * 0.47, h * 0.35, 0), look, FINE)
	end
	sign(g, v3(0, h * 0.85, d / 2 + 0.1), w * 0.94, h * 0.24, words, P.paper, P.ink.c, { thick = 0.3 })
	return g:at(v3(0, h * 0.08, 0.1 * d))
end
-- Flat game boxes in a pile, the words on their long sides
function Goods.pile(k: Kit, at: At, w: number, d: number, titles: { { any } }): number
	local g = k:group("Games", at)
	local y = 0
	for i, t in titles do
		local h = 2.6 + i * 7 % 3 * 0.5
		local cf = CFrame.new((i * 5 % 3 - 1) * 0.6, y + h / 2, 0) * CFrame.Angles(0, rad((i * 7 % 5 - 2) * 2.4), 0)
		local ww = w * (1 - i * 3 % 4 * 0.05)
		g:box(v3(ww, h, d), cf, t[2])
		g:box(v3(ww + 0.12, 0.3, d + 0.12), cf * CFrame.new(0, -h * 0.05, 0), Kit.shade(t[2], 0.7), FINE)
		sign(g, cf * CFrame.new(0, 0, d / 2 + 0.05), ww * 0.86, h * 0.76, t[1], t[2], P.paper.c, { thick = 0.2 })
		y += h
	end
	return y
end
-- Cardboard removal box with tape and a stamp
function Goods.carton(k: Kit, at: At, size: Vector3, words: string?, q: boolean?, tone: number?)
	local g = k:group("Carton", at)
	local card = Kit.shade(P.card, tone or 1)
	g:box(size, v3(0, size.Y / 2, 0), card, { q = q })
	g:box(v3(size.X * 0.16, size.Y + 0.14, size.Z + 0.14), v3(0, size.Y / 2, 0), Kit.paint(P.card, rgb(214, 190, 150)), FINE)
	if words then
		sign(g, CFrame.new(-size.X * 0.04, size.Y * 0.4, size.Z / 2 + 0.05), size.X * 0.78, size.Y * 0.34, words, card, P.ink.c, {
			thick = 0.2,
			font = Enum.Font.SpecialElite,
			turn = (size.X * 7) % 5 - 2,
		})
	end
end

-- Classics ----------------------------------------------------------------------------------------------------------
local RINGS = { "coral", "peach", "mustard", "mint", "sky", "lilac" }
function Goods.rings(k: Kit, at: At, s: number, wrong: boolean?)
	local g = k:group("Rings", at)
	g:cyl(Vector3.zero, 5 * s, 0.8 * s, L.oakLight)
	g:cyl(v3(0, 0.8, 0) * s, 0.7 * s, 11 * s, L.oakLight, FINE)
	for i = 1, 5 do
		local r = 5.2 - i * 0.7
		if wrong and i == 4 then
			r = 5
		end
		g:cyl(v3(0, 0.8 + (i - 1) * 1.8, 0) * s, r * s, 1.75 * s, P[RINGS[i]])
	end
	g:ball(v3(0, 12, 0) * s, 1.5 * s, P.coral)
end

function Goods.top(k: Kit, at: At, s: number, a: Look, b: Look, tilt: number)
	local g = k:group("SpinningTop", at):at(CFrame.Angles(0, 0, rad(tilt)))
	a = tinned(a)
	b = tinned(b)
	g:lathe(Vector3.zero, { { 0.4 * s, 1 * s }, { 1.8 * s, 1 * s }, { 3.4 * s, 1 * s } }, L.brass)
	g:lathe(v3(0, 3, 0) * s, { { 4.6 * s, 1.1 * s }, { 5 * s, 0.7 * s } }, a)
	g:lathe(v3(0, 4.8, 0) * s, { { 4.6 * s, 0.7 * s }, { 3.4 * s, 0.7 * s }, { 2 * s, 0.7 * s } }, b)
	g:cyl(v3(0, 6.9, 0) * s, 0.4 * s, 2.6 * s, P.tin, FINE)
	g:ball(v3(0, 9.8, 0) * s, 0.9 * s, a, FINE)
end

function Goods.blocks(k: Kit, at: At, s: number, letters: string)
	local g = k:group("LetterBlocks", at)
	for i = 1, #letters do
		local size = 5 * s
		local cf = CFrame.new((i - (#letters + 1) / 2) * 5.4 * s, size / 2, i % 2 * 0.8 * s)
			* CFrame.Angles(0, rad((i * 13) % 5 * 5 - 10), 0)
		g:box(Vector3.one * size, cf, L.oakLight)
		sign(
			g,
			cf * CFrame.new(0, 0, size / 2),
			size * 0.86,
			size * 0.86,
			string.sub(letters, i, i),
			L.oak,
			P[RINGS[i % 6 + 1]].c:Lerp(P.ink.c, 0.45),
			{ thick = 0.3 }
		)
	end
end

function Goods.jack(k: Kit, at: At, s: number, box: Look, out: number)
	local g = k:group("JackInTheBox", at)
	g:box(v3(7, 7, 7) * s, v3(0, 3.5, 0) * s, box)
	g:box(v3(5, 5, 0.3) * s, v3(0, 3.5, 3.5) * s, P.mustard, FINE)
	g:rod(v3(3.5, 3.4, 0) * s, v3(5, 3.4, 0) * s, 0.35 * s, L.brass, FINE)
	g:rod(v3(5, 3.4, 0) * s, v3(5, 5.6, 0) * s, 0.35 * s, L.brass, FINE)
	g:box(v3(7, 0.6, 7) * s, CFrame.new(v3(0, 8.8, -4.6) * s) * CFrame.Angles(rad(104), 0, 0), box, FINE)
	if out > 0 then
		for i = 0, 4 do
			g:cyl(v3(math.sin(i * 1.3) * 0.5, 7 + i * out * 0.18, 0) * s, 2 * s, 0.5 * s, P.tin, FINE)
		end
		local y = 7 + out
		g:ball(v3(0, y, 0) * s, 2.3 * s, P.peach)
		g:egg(v3(3.4, 3.8, 3.4) * s, CFrame.new(v3(0.5, y + 2.6, -0.2) * s) * CFrame.Angles(0, 0, rad(-20)), P.plum, FINE)
		g:ball(v3(1.6, y + 4.6, 0) * s, 0.7 * s, L.brass, FINE)
	end
end

function Goods.horse(k: Kit, at: At, s: number, coat: Look)
	local g = k:group("RockingHorse", at)
	for _, x in SIDES do
		for i = 0, 4 do
			local a0, a1 = rad(-40 + i * 16), rad(-24 + i * 16)
			g:rod(
				v3(x * 2.6, 14 - math.cos(a0) * 14, math.sin(a0) * 14) * s,
				v3(x * 2.6, 14 - math.cos(a1) * 14, math.sin(a1) * 14) * s,
				0.5 * s,
				L.oak,
				FINE
			)
		end
		for _, z in { -4, 4 } do
			g:rod(v3(x * 1.8, 9, z * 0.9) * s, v3(x * 2.5, 1, z * 1.3) * s, 0.8 * s, coat, FINE)
		end
	end
	g:egg(v3(5.6, 6, 12) * s, v3(0, 10, 0) * s, coat)
	g:rod(v3(0, 11, 4) * s, v3(0, 17, 7.4) * s, 1.6 * s, coat)
	g:egg(v3(3, 3.4, 6) * s, CFrame.new(v3(0, 17.4, 9) * s) * CFrame.Angles(rad(24), 0, 0), coat)
	for i = 0, 4 do
		g:ball(v3(0, 12.6 + i * 1.5, 2.8 + i * 0.9) * s, 1.2 * s, P.cream, FINE)
	end
	g:egg(v3(2, 7, 2) * s, CFrame.new(v3(0, 9.6, -7) * s) * CFrame.Angles(rad(24), 0, 0), P.cream, FINE)
	g:box(v3(5.8, 1, 4.4) * s, v3(0, 13, -0.4) * s, P.plum, FINE)
	for _, x in SIDES do
		g:ball(v3(x * 1.3, 18.4, 9) * s, 0.4 * s, P.ink, FINE)
	end
end

function Goods.drum(k: Kit, at: At, s: number, look: Look)
	local g = k:group("Drum", at)
	look = tinned(look)
	g:cyl(Vector3.zero, 5 * s, 6 * s, look)
	g:cyl(Vector3.zero, 5.3 * s, 0.8 * s, P.mustard, FINE)
	g:cyl(v3(0, 5.4, 0) * s, 5.3 * s, 0.8 * s, P.mustard, FINE)
	g:cyl(v3(0, 6.1, 0) * s, 4.8 * s, 0.2 * s, P.paper, FINE)
	for i = 0, 5 do
		local a = rad(i * 36)
		g:rod(
			v3(math.cos(a) * 5.1, if i % 2 == 0 then 0.8 else 5.4, math.sin(a) * 5.1) * s,
			v3(math.cos(a + 0.63) * 5.1, if i % 2 == 0 then 5.4 else 0.8, math.sin(a + 0.63) * 5.1) * s,
			0.18 * s,
			P.cream,
			FINE
		)
	end
	for _, z in SIDES do
		g:rod(v3(-4, 6.8, z * 1.6) * s, v3(5, 7, z * -0.8) * s, 0.35 * s, L.oakLight, FINE)
	end
end

function Goods.globeSnow(k: Kit, at: At, s: number, base: Look, inside: number)
	local g = k:group("SnowGlobe", at)
	g:lathe(Vector3.zero, { { 3.8 * s, 1.2 * s }, { 3.2 * s, 1 * s } }, base)
	g:egg(v3(5.4, 1.6, 5.4) * s, v3(0, 2.6, 0) * s, P.paper, FINE)
	g:ball(v3(0, 5.2, 0) * s, 3.7 * s, P.glass, FINE)
	if inside == 1 then
		g:box(v3(2, 1.8, 2) * s, v3(0, 4, 0) * s, P.coral, FINE)
		g:wedge(v3(2.4, 1.2, 1.2) * s, v3(0, 5.4, -0.6) * s, P.choc, FINE)
		g:wedge(v3(2.4, 1.2, 1.2) * s, CFrame.new(v3(0, 5.4, 0.6) * s) * CFrame.Angles(0, math.pi, 0), P.choc, FINE)
	elseif inside == 2 then
		for i = 0, 2 do
			g:cyl(v3(0, 3.2 + i * 1.3, 0) * s, (1.7 - i * 0.5) * s, 1.3 * s, P.moss, FINE)
		end
	else
		g:rod(v3(0, 3.2, 0) * s, v3(0, 5, 0) * s, 0.4 * s, P.pink, FINE) -- one sock
		g:egg(v3(1, 1.1, 2.4) * s, v3(0, 3.5, 0.7) * s, P.pink, FINE)
	end
end

function Goods.nesting(k: Kit, at: At, s: number, coat: Look)
	local g = k:group("NestingDoll", at)
	g:cyl(Vector3.zero, 2.7 * s, 0.8 * s, coat, FINE)
	g:egg(v3(7, 9.4, 7) * s, v3(0, 4.4, 0) * s, coat)
	g:ball(v3(0, 9.6, 0) * s, 2.7 * s, coat)
	g:egg(v3(3.6, 3.6, 1.6) * s, v3(0, 9.6, 1.9) * s, P.peach, FINE)
	eyes(g, 0, 10 * s, 2.7 * s, 0.8 * s, 0.28 * s)
	g:egg(v3(4, 5, 1.4) * s, v3(0, 4.4, 3) * s, P.cream, FINE)
	g:ball(v3(0, 4.6, 3.6) * s, 0.9 * s, P.coral, FINE)
end

function Goods.pin(k: Kit, at: At, s: number, band: Look)
	local g = k:group("Skittle", at)
	g:egg(v3(3.6, 8, 3.6) * s, v3(0, 3.8, 0) * s, P.cream)
	g:cyl(v3(0, 7, 0) * s, 0.95 * s, 1 * s, band, FINE)
	g:ball(v3(0, 8.8, 0) * s, 1.25 * s, P.cream, FINE)
end

function Goods.balloon(k: Kit, at: At, s: number, a: Look, b: Look)
	local g = k:group("HotAirBalloon", at)
	g:ball(v3(0, 14, 0) * s, 5.6 * s, a)
	for i = 0, 2 do
		g:egg(v3(11.5, 11.5, 3) * s, CFrame.new(v3(0, 14, 0) * s) * CFrame.Angles(0, rad(i * 60), 0), b, FINE)
	end
	for _, x in SIDES do
		for _, z in SIDES do
			g:rod(v3(x * 1.5, 3, z * 1.5) * s, v3(x * 3.2, 10, z * 3.2) * s, 0.14 * s, P.choc, FINE)
		end
	end
	g:box(v3(3.6, 3, 3.6) * s, v3(0, 1.6, 0) * s, L.oak)
	g:ball(v3(0, 4, 0) * s, 1.1 * s, P.peach, FINE)
end

function Goods.castle(k: Kit, at: At, s: number)
	local g = k:group("BlockCastle", at)
	for _, x in SIDES do
		g:cyl(v3(x * 7, 0, 0) * s, 2.6 * s, 9 * s, P.sky)
		for i = 0, 3 do
			g:cyl(v3(x * 7, 9 + i * 1.1, 0) * s, (3.2 - i * 0.8) * s, 1.12 * s, P.coral, FINE)
		end
	end
	g:box(v3(11, 5, 4) * s, v3(0, 2.5, 0) * s, L.oakLight)
	for i = 0, 3 do
		g:box(v3(1.7, 1.7, 4) * s, v3(-4.4 + i * 2.95, 5.8, 0) * s, P[RINGS[i + 1]], FINE)
	end
	g:cyl(v3(0, 0, 0.4) * s, 2 * s, 3.8 * s, P.choc, FINE)
end

function Goods.xylophone(k: Kit, at: At, s: number)
	local g = k:group("Xylophone", at):at(CFrame.Angles(rad(-24), 0, 0))
	for i = 0, 6 do
		g:box(v3(2.2, 0.7, 9.6 - i * 0.8) * s, v3(-7.8 + i * 2.6, 3, 0) * s, P[RINGS[i % 6 + 1]])
	end
	for _, z in SIDES do
		g:bar(v3(-9, 2.4, z * 3.2) * s, v3(9, 2.4, z * 1.8) * s, 0.8 * s, 0.8 * s, L.oak, FINE)
	end
	g:rod(v3(-6, 4, 2) * s, v3(3, 4.4, 5) * s, 0.25 * s, L.oakLight, FINE)
	g:ball(v3(-6, 4, 2) * s, 0.9 * s, P.plum, FINE)
end

function Goods.pencils(k: Kit, at: At, s: number)
	local g = k:group("Crayons", at)
	g:box(v3(14, 7, 4.4) * s, v3(0, 3.5, 0) * s, P.mustard)
	sign(g, v3(0, 3.6, 2.25 * s), 11 * s, 4 * s, "ALL BROWNS", P.paper, P.choc.c)
	for i = 0, 6 do
		local look = Kit.paint(P.choc, Color3.fromRGB(92 + i * 16, 62 + i * 13, 48 + i * 11))
		g:cyl(v3(-5.4 + i * 1.8, 5, 0) * s, 0.8 * s, (5 + i * 5 % 3) * s, look, FINE)
		g:cyl(v3(-5.4 + i * 1.8, 10 + i * 5 % 3, 0) * s, 0.4 * s, 1 * s, look, FINE)
	end
end

function Goods.boat(k: Kit, at: At, s: number, hull: Look, sail: Look)
	local g = k:group("Boat", at)
	g:box(v3(9, 2.4, 4) * s, v3(0, 1.6, 0) * s, hull)
	g:wedge(v3(4, 2.4, 3) * s, CFrame.new(v3(6, 1.6, 0) * s) * CFrame.Angles(0, rad(-90), 0) * CFrame.Angles(0, 0, math.pi), hull)
	g:cyl(v3(0.6, 2.8, 0) * s, 0.3 * s, 12 * s, L.oak, FINE)
	g:wedge(v3(0.3, 9, 5.4) * s, CFrame.new(v3(-2.4, 8.6, 0) * s) * CFrame.Angles(0, rad(90), 0), sail)
	g:wedge(v3(0.3, 7, 3.6) * s, CFrame.new(v3(2.8, 7.6, 0) * s) * CFrame.Angles(0, rad(-90), 0), P.cream, FINE)
	g:box(v3(1.8, 1, 0.2) * s, v3(1.6, 14.4, 0) * s, P.coral, FINE)
end

function Goods.helicopter(k: Kit, at: At, s: number, body: Look)
	local g = k:group("Helicopter", at)
	body = tinned(body)
	g:egg(v3(6, 6, 8.4) * s, v3(0, 4.6, 1) * s, body)
	g:egg(v3(4.8, 4.2, 4) * s, v3(0, 5, 3.4) * s, P.sky, FINE)
	g:rod(v3(0, 5, -2) * s, v3(0, 6.4, -10) * s, 0.7 * s, body)
	g:box(v3(0.5, 4, 2) * s, v3(0, 7.6, -10) * s, P.mustard, FINE)
	g:cyl(v3(0, 7.4, 0.6) * s, 0.4 * s, 1.8 * s, P.tin, FINE)
	g:box(v3(20, 0.3, 1.4) * s, CFrame.new(v3(0, 9.2, 0.6) * s) * CFrame.Angles(0, rad(24), 0), P.ink, FINE)
	g:box(v3(1.4, 0.3, 20) * s, CFrame.new(v3(0, 9.3, 0.6) * s) * CFrame.Angles(0, rad(24), 0), P.ink, FINE)
	for _, x in SIDES do
		g:rod(v3(x * 2.4, 0.5, -2.6) * s, v3(x * 2.4, 0.5, 4.4) * s, 0.35 * s, P.tin, FINE)
	end
end

function Goods.hatRabbit(k: Kit, at: At, s: number)
	local g = k:group("MagicSet", at)
	g:cyl(Vector3.zero, 6 * s, 0.7 * s, P.ink)
	g:cyl(v3(0, 0.7, 0) * s, 3.8 * s, 6.6 * s, P.ink)
	g:cyl(v3(0, 1.2, 0) * s, 3.9 * s, 1.4 * s, P.plum, FINE)
	for _, x in SIDES do -- only the ears dare
		g:egg(v3(1.6, 7, 1) * s, CFrame.new(v3(x * 1.3, 9.6, 0) * s) * CFrame.Angles(0, 0, rad(x * -8)), P.paper, FINE)
		g:egg(v3(0.8, 5, 0.4) * s, CFrame.new(v3(x * 1.3, 9.6, 0.5) * s) * CFrame.Angles(0, 0, rad(x * -8)), P.pink, FINE)
	end
	g:rod(v3(5, 0.5, 5) * s, v3(-5, 0.5, 6) * s, 0.4 * s, P.ink, FINE)
	g:rod(v3(-5, 0.5, 6) * s, v3(-6.4, 0.5, 6.14) * s, 0.42 * s, P.cream, FINE)
end

-- Somebody spilled a tin of paint: the pool runs to `edge` and `drop` studs down
function Goods.paintSpill(k: Kit, at: At, s: number, look: Look, edge: number, drop: number)
	local g = k:group("PaintSpill", at)
	local wet = Kit.paint({ c = look.c, m = M.SmoothPlastic, r = 0.16 }, look.c)
	g:rod(v3(-3, 2.4, -2) * s, v3(2.6, 2.4, 1) * s, 2.5 * s, P.tin)
	g:rod(v3(2.5, 2.4, 0.94) * s, v3(2.7, 2.4, 1.05) * s, 2.2 * s, wet, FINE)
	g:egg(v3(12 * s, 0.7, edge * 1.3), v3(4 * s, 0.2, edge * 0.45), wet, FINE)
	for i = 0, 3 do
		local x, len = (1 + i * 2.2) * s, drop * (1 - i * 7 % 4 * 0.22)
		g:egg(v3(1.7, len * 2, 0.8), v3(x, -len * 0.8, edge + 0.3), wet, FINE)
	end
end

function Goods.gameBoard(k: Kit, at: At, s: number)
	local g = k:group("Board", at)
	g:box(v3(17, 1, 10) * s, v3(0, 0.5, 0) * s, P.choc)
	for x = 0, 5 do
		for z = 0, 2 do
			if (x + z) % 2 == 0 then
				g:box(v3(2.6, 0.2, 2.8) * s, v3(-6.6 + x * 2.65, 1.05, -2.9 + z * 2.9) * s, P.cream, FINE)
			end
		end
	end
	for i, q in { { -5, -3 }, { -1, 0 }, { 3, -3 }, { 6, 0 }, { 0.6, 3 } } do
		local look = if i % 2 == 0 then P.cream else P.plum
		g:lathe(v3(q[1], 1.1, q[2]) * s, { { 1.1 * s, 0.6 * s }, { 0.5 * s, 2 + i % 3 * 0.8 } }, look, FINE)
		g:ball(v3(q[1], 4.2, q[2]) * s, 0.9 * s, look, FINE)
	end
end

function Goods.mouse(k: Kit, at: At, s: number, fur: Look)
	local g = k:group("Mouse", at)
	g:egg(v3(3, 3.6, 3) * s, v3(0, 1.8, 0) * s, fur, FINE)
	g:ball(v3(0, 4.2, 0.3) * s, 1.3 * s, fur, FINE)
	for _, x in SIDES do
		g:egg(v3(1.8, 1.8, 0.5) * s, v3(x * 1.3, 5.4, 0) * s, Kit.shade(fur, 1.2), FINE)
	end
	g:ball(v3(0, 4.1, 1.6) * s, 0.3 * s, P.ink, FINE)
end

-- Model aeroplane, finished in bare wood and tissue, on a brass stand; or hanging: no stand
function Goods.glider(k: Kit, at: At, s: number, wood: Look, tissue: Look, stand: boolean?)
	local g = k:group("ModelPlane", at)
	local y = if stand then 7 else 0
	if stand then
		g:cyl(Vector3.zero, 2.6 * s, 0.6 * s, L.oakDark, FINE)
		g:rod(v3(0, 0.6, 0) * s, v3(0, y - 1, 0) * s, 0.22 * s, L.brass, FINE)
	end
	g:rod(v3(0, y, 5) * s, v3(0, y, 1) * s, 1.1 * s, wood)
	g:rod(v3(0, y, 1) * s, v3(0, y + 0.3, -6.4) * s, 0.7 * s, wood, FINE)
	g:rod(v3(0, y, 5) * s, v3(0, y, 5.8) * s, 0.7 * s, L.brass, FINE)
	g:box(v3(4.6, 0.5, 0.15) * s, CFrame.new(v3(0, y, 6) * s) * CFrame.Angles(0, 0, 0.7), L.oakDark, FINE)
	for _, dy in { 1.6, -0.8 } do
		g:box(v3(15, 0.25, 2.8) * s, v3(0, y + dy, 2) * s, tissue)
		g:box(v3(15.1, 0.34, 0.4) * s, v3(0, y + dy, 3.3) * s, wood, FINE)
	end
	for _, x in { -5.4, -2, 2, 5.4 } do
		g:rod(v3(x, y - 0.8, 2.6) * s, v3(x, y + 1.6, 2.6) * s, 0.12 * s, L.oakDark, FINE)
	end
	g:box(v3(5.4, 0.2, 1.8) * s, v3(0, y + 0.4, -6) * s, tissue, FINE)
	g:wedge(v3(0.2, 2.4, 2) * s, CFrame.new(v3(0, y + 1.6, -6) * s) * CFrame.Angles(0, math.pi, 0), tissue, FINE)
end

-- A plane drawn from the side, nose to the left, `w` long: seen from above it would be a cross. `two` gives it a second wing.
function Goods.sideView(k: Kit, at: CFrame, w: number, look: Look, two: boolean?)
	local d = k:at(at)
	d:egg(v3(0.8, 0.19, 0.03) * w, v3(0.02, 0, 0) * w, look, FINE)
	d:rod(v3(-0.3, 0.005, -0.01) * w, v3(-0.3, 0.005, 0.014) * w, 0.1 * w, look, FINE) -- cowling
	d:box(v3(0.025, 0.36, 0.02) * w, CFrame.new(-0.43 * w, 0.005 * w, 0) * CFrame.Angles(0, 0, 0.12), look, FINE)
	d:box(v3(0.12, 0.19, 0.02) * w, CFrame.new(0.39 * w, 0.1 * w, 0) * CFrame.Angles(0, 0, -0.35), look, FINE) -- fin
	d:egg(v3(0.13, 0.1, 0.03) * w, v3(0.04, 0.1, 0) * w, look, FINE) -- a head, looking out
	d:box(v3(0.3, 0.035, 0.05) * w, CFrame.new(-0.1 * w, -0.1 * w, 0) * CFrame.Angles(0, 0, -0.06), look, FINE)
	if two then
		d:box(v3(0.3, 0.035, 0.05) * w, CFrame.new(-0.14 * w, 0.2 * w, 0) * CFrame.Angles(0, 0, -0.06), look, FINE)
		for _, x in { -0.24, -0.04 } do
			d:bar(v3(x, -0.1, 0) * w, v3(x - 0.02, 0.2, 0) * w, 0.015 * w, 0.015 * w, look, FINE)
		end
	end
	d:bar(v3(-0.16, -0.1, 0) * w, v3(-0.2, -0.2, 0) * w, 0.02 * w, 0.02 * w, look, FINE)
	d:rod(v3(-0.2, -0.21, -0.01) * w, v3(-0.2, -0.21, 0.02) * w, 0.055 * w, look, FINE)
end

-- Model kit: a flat box with the thing on its lid
function Goods.kit(k: Kit, at: At, w: number, h: number, look: Look, words: string)
	local g = k:group("ModelKit", at)
	g:box(v3(w, h, 3), v3(0, h / 2, 0), look)
	g:box(v3(w + 0.1, 0.5, 3.1), v3(0, 0.5, 0), Kit.shade(look, 0.6), FINE)
	g:egg(v3(w * 0.8, h * 0.13, 0.2), v3(w * 0.06, h * 0.2, 1.5), Kit.shade(look, 1.5), FINE) -- a cloud below
	Goods.sideView(g, CFrame.new(0, h * 0.44, 1.65) * CFrame.Angles(0, 0, -0.16), w * 0.84, P.cream, words == "BIPLANE 1:9")
	sign(g, v3(0, h * 0.87, 1.5), w * 0.94, h * 0.16, words, Kit.shade(look, 0.7), P.cream.c, { thick = 0.2 })
end

-- Lead soldier: more paint on him than courage
function Goods.soldier(k: Kit, at: At, s: number, coat: Look)
	local g = k:group("LeadSoldier", at)
	g:cyl(Vector3.zero, 1.7 * s, 0.5 * s, P.moss, FINE)
	g:cyl(v3(0, 0.5, 0) * s, 0.8 * s, 3.2 * s, P.ink)
	g:cyl(v3(0, 3.7, 0) * s, 1.1 * s, 3 * s, tinned(coat))
	g:ball(v3(0, 7.4, 0) * s, 0.75 * s, P.peach, FINE)
	g:cyl(v3(0, 7.7, 0) * s, 0.85 * s, 1.7 * s, P.ink, FINE)
	g:rod(v3(1.3, 3, 0.5) * s, v3(1.4, 9.4, 0.2) * s, 0.16 * s, P.tin, FINE)
end

Goods.eyes = eyes
Goods.RINGS = RINGS
-- The hospital's own mark, a heart with a stitch in it (a red cross belongs to the Red Cross). `w` = studs across.
function Goods.heart(k: Kit, at: CFrame, w: number, look: Look)
	local d = k:at(at)
	d:box(v3(0.6, 0.6, 0.16) * w, CFrame.Angles(0, 0, rad(45)), look, FINE)
	for _, e in SIDES do
		local x = e * 0.212 * w
		d:rod(v3(x, 0.212 * w, -0.08 * w), v3(x, 0.212 * w, 0.079 * w), 0.3 * w, look, FINE)
	end
	d:box(v3(0.05, 0.4, 0.05) * w, CFrame.new(0, 0, 0.09 * w) * CFrame.Angles(0, 0, 0.3), P.cream, FINE)
	for i = -1, 1 do
		d:box(v3(0.16, 0.04, 0.05) * w, CFrame.new(i * -0.04 * w, i * 0.12 * w, 0.09 * w) * CFrame.Angles(0, 0, 0.3), P.cream, FINE)
	end
end

-- The General's badge, as on his hat (GeneralModel): a biscuit with a bite out of it. `w` = studs across, faces +Z.
function Goods.biscuit(k: Kit, at: CFrame, w: number)
	local b = k:at(at)
	local s = w / 0.86
	local dough: Look = { c = rgb(196, 122, 52), m = M.SmoothPlastic }
	local dark: Look = { c = rgb(104, 60, 30), m = M.SmoothPlastic }
	for i = 2, 11 do
		local a = i / 12 * 2 * math.pi + 0.3
		local x, y = math.cos(a) * 0.34 * s, math.sin(a) * 0.34 * s
		b:rod(v3(x, y, 0), v3(x, y, 0.07 * s), 0.09 * s, dough, FINE)
	end
	b:rod(v3(-0.02 * s, -0.02 * s, 0), v3(-0.02 * s, -0.02 * s, 0.09 * s), 0.33 * s, Kit.shade(dough, 1.06), FINE)
	for _, e in SIDES do
		b:egg(v3(0.17, 0.2, 0.06) * s, CFrame.new((e * 0.13 - 0.02) * s, 0.04 * s, 0.09 * s) * CFrame.Angles(0, 0, rad(e * 16)), dark, FINE)
	end
	b:box(v3(0.26, 0.05, 0.05) * s, v3(-0.02, -0.17, 0.09) * s, dark, FINE)
end

return Goods
