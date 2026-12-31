--!strict
-- "The trail" and "Operation Midnight": the wreck of a black plane with a tag on its wing (round x = 0), the toy store at night (x = 400), and in its
-- stock room The Keep, General Rook's fortress, with the whole squadron before it (x = 800).
-- Two films are cut from it, so the clock goes by places: 0 the wreck, 10 the street, 20 the Keep, 30 his squadron, 40 you in the dark.

local Cast = require(script.Parent.Cast)
local Fx = require(script.Parent.Fx)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, Z, ZERO = Vector3.yAxis, Vector3.zAxis, Vector3.zero
local M = Enum.Material
local L = Pen.L
local ease, mix, breath = Tl.ease, Tl.mix, Tl.breath
local S = 1.25

local Shop = {}

local BOX: { Pen.Look } = {
	{ c = rgb(168, 126, 84), m = M.Cardboard },
	{ c = rgb(150, 108, 70), m = M.Cardboard },
	{ c = rgb(184, 142, 98), m = M.Cardboard },
}
local TAPE: Pen.Look = { c = rgb(206, 176, 126), r = 0.1 }

local function words(plate: BasePart, text: string, ink: Color3, wide: number, high: number)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.fromScale(wide, high), UDim2.fromScale((1 - wide) / 2, (1 - high) / 2)
	label.BackgroundTransparency = 1
	label.Text, label.TextScaled, label.TextColor3 = text, true, ink
	label.Font = Enum.Font.SpecialElite
	label.Parent = gui
	gui.Parent = plate
end

-- A parcel, packed: straight cardboard with tape over the lid. What is on its front is printed on one sheet: the seam, the end of the
-- tape, a label, on some "this way up". n picks which, so the dice of whoever calls stay as they are
local INK = rgb(58, 42, 36)
local function parcel(k: Pen.Pen, look: Pen.Look, size: Vector3, n: number)
	k.block(look, size, ZERO)
	k.block({ c = TAPE.c, r = 0.12, sharp = true }, v3(1.1, 0.06, size.Z - 0.5), v3(0, size.Y / 2 + 0.01, 0))
	local plate = k.block({ c = look.c, t = 1 }, v3(size.X, size.Y, 0.06), v3(0, 0, size.Z / 2 + 0.01))
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence = Enum.NormalId.Back, 1
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 24
	gui.Parent = plate
	local function print(
		on: Instance,
		x: number,
		y: number,
		w: number,
		h: number,
		c: Color3,
		turn: number?
	): Frame -- studs from its middle, up is up
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position, f.Size = UDim2.new(0.5, x * 24, 0.5, -y * 24), UDim2.fromOffset(w * 24, h * 24)
		f.BackgroundColor3, f.BorderSizePixel, f.Rotation = c, 0, turn or 0
		f.Parent = on
		return f
	end
	local top, side = size.Y / 2, if n % 2 == 0 then 1 else -1
	print(gui, 0, top - 0.42, size.X - 0.8, 0.09, look.c:Lerp(rgb(30, 18, 12), 0.6))
	print(gui, 0, top - 1.2 - n % 3 * 0.25, 1.1, 1.9 + n % 3 * 0.5, TAPE.c)
	local label = print(gui, side * size.X * 0.21, -size.Y * 0.1, 2.5, 1.8, rgb(214, 206, 188), n % 5 - 2)
	for i = 0, 2 do -- who it is for
		print(label, -0.25 - i % 2 * 0.2, 0.5 - i * 0.36, 1.7 - i % 2 * 0.5, 0.14, INK)
	end
	print(label, 0.85, -0.5, 0.5, 0.5, rgb(150, 52, 42))
	if n % 3 ~= 1 then -- this way up
		local x, y = -side * size.X * 0.25, -size.Y * 0.225
		for _, s in { -0.45, 0.45 } do
			print(gui, x + s, y - 0.2, 0.2, 1.1, INK)
			for _, t in { -1, 1 } do
				print(gui, x + s + t * 0.15, y + 0.3, 0.2, 0.55, INK, t * -42)
			end
		end
		print(gui, x, y - 0.95, 1.5, 0.16, INK)
	end
end

local TAG = cfn(0.4, 1.9, 2) * ang(rad(-22), rad(34), rad(-5))
local function wreck(parent: Instance, p: Pen.Pen)
	for i = -6, 6 do
		p.block(
			{ c = L.walnut.c:Lerp(rgb(132, 86, 56), (i * 5 % 7) / 9), m = M.Wood, r = 0.1 },
			v3(90, 1, 6.6),
			v3((i * 13 % 9), -0.5, i * 6.7 + 4)
		)
	end
	p.block({ c = rgb(56, 74, 64), m = M.Plaster }, v3(180, 90, 2), v3(0, 45, -25))
	p.block({ c = rgb(56, 74, 64), m = M.Plaster }, v3(2, 90, 150), v3(-62, 45, 48))
	p.block({ c = rgb(56, 74, 64), m = M.Plaster }, v3(2, 90, 170), v3(90, 45, 56))
	p.block({ c = rgb(56, 74, 64), m = M.Plaster }, v3(180, 90, 2), v3(10, 45, 140))
	p.block({ c = rgb(96, 96, 92), m = M.Plaster }, v3(180, 2, 170), v3(15, 90, 56))
	p.block(L.walnut, v3(200, 1, 170), v3(0, -0.7, 56))
	p.block({ c = rgb(204, 196, 180) }, v3(180, 9, 1.6), v3(0, 4.5, -23.6))
	p.block({ c = rgb(214, 206, 190) }, v3(180, 1.2, 2.4), v3(0, 9.4, -23.4))
	-- a sofa leg and the edge of the rug: we are small
	p.drum(L.mahogany, v3(-15, 5, -10), Y, 5, 10)
	p.drum(L.brass, v3(-15, 0.8, -10), Y, 5.4, 1.6)
	p.block({ c = rgb(118, 62, 38), m = M.Leather }, v3(40, 14, 30), v3(-24, 17, -14))
	for i = 0, 26 do
		p.rod(
			{ c = rgb(196, 176, 138) },
			v3(-26 + i * 1.1, 0.12, 13 + math.sin(i * 2.3) * 0.3),
			v3(-26 + i * 1.1 + math.sin(i * 1.7) * 0.4, 0.12, 15.4),
			0.3
		)
	end
	p.block({ c = rgb(122, 38, 40), m = M.Carpet }, v3(32, 0.5, 26), v3(-12, 0.25, 28))
	Props.heap(parent, "dart", Props.look(Props.THEIRS), p.cf * cfn(-4, 0, -4.2) * ang(0, rad(48), 0))
	for i = 1, 14 do -- what fell off
		local a, r = i * 2.4, 4 + i * 0.42
		p.ball(
			if i % 3 == 0 then L.brass else L.iron,
			v3(0.5, 0.3, 0.4) * (0.7 + i % 4 * 0.25),
			v3(math.cos(a) * r - 2, 0.14, math.sin(a) * r)
		)
	end
	-- the tag on its wing, on a bit of string
	local r = p.at(TAG)
	local card: Pen.Look = { c = rgb(232, 210, 164) } -- light and plain, black words: it hangs in the dark and has to be read
	words(r.block(card, v3(4.4, 2.3, 0.1), ZERO), "TOY STORE", rgb(22, 14, 14), 0.8, 0.7)
	r.block(card, v3(0.7, 1.5, 0.1), v3(-2.5, 0, 0))
	r.drum(L.brass, v3(-2.3, 0, 0), Z, 0.6, 0.16)
	r.block({ c = rgb(120, 44, 38) }, v3(4.4, 0.12, 0.12), v3(0, 0.92, 0))
	r.block({ c = rgb(120, 44, 38) }, v3(4.4, 0.12, 0.12), v3(0, -0.92, 0))
	r.rod(L.pine, v3(-2.3, 0, 0), v3(-3.8, 1.5, -0.8), 0.09)
end

-- A window of the neighbours: stone round it, a sash with six panes set back in the wall, curtains, a sill
local STONE: Pen.Look = { c = rgb(134, 126, 124), m = M.Concrete }
local SASH: Pen.Look = { c = rgb(186, 178, 164), m = M.Wood }
local function house(k: Pen.Pen, warm: boolean, n: number)
	local cloth: Pen.Look = { c = if warm then rgb(150, 74, 46) else rgb(62, 56, 78), m = M.Fabric }
	k.block({
		c = if warm then rgb(150, 98, 54) else rgb(26, 32, 52),
		m = if warm then M.Neon else M.SmoothPlastic,
	}, v3(9, 11, 0.3), v3(0, 0, 0.1))
	for _, s in { -1, 1 } do -- curtains, drawn a different way behind each
		k.drum(cloth, v3(s * (3.8 - (n + s) % 2 * 0.4), 0, 0.1), Y, 1.6 + (n + s) % 2 * 0.7, 10.6)
		k.block(STONE, v3(1.3, 11.4, 1.6), v3(s * 5.1, 0, 0.7))
		k.block(SASH, v3(0.7, 11, 0.7), v3(s * 4.2, 0, 1))
	end
	if warm and n % 2 == 0 then -- somebody stands behind it
		k.ball({ c = rgb(42, 26, 24) }, v3(2, 2.4, 0.3), v3(0.6, 0.4, 0.42))
		k.ball({ c = rgb(42, 26, 24) }, v3(4, 6, 0.3), v3(0.6, -3.4, 0.42))
	end
	k.block(
		{ c = rgb(150, 170, 200), m = M.Glass, r = 0.25, t = if warm then 0.88 else 0.72, sharp = true },
		v3(8.6, 10.8, 0.1),
		v3(0, 0, 1.05)
	)
	for _, y in { -5.2, 0.4, 5.2 } do
		k.block(SASH, v3(8.4, 0.6, 0.7), v3(0, y, 1.05))
	end
	k.block(SASH, v3(0.4, 10.8, 0.5), v3(0, 0, 1.05))
	k.block(STONE, v3(12.6, 1.7, 2), v3(0, 6.5, 0.8)) -- the lintel
	k.block(STONE, v3(13, 0.9, 3), v3(0, -6, 1.3)) -- the sill
end

local function street(parent: Instance, p: Pen.Pen)
	Living.around(
		parent,
		p.cf * cfn(0, 120, 30),
		v3(560, 420, 440),
		{ rgb(6, 8, 14), rgb(10, 14, 22), rgb(18, 25, 36), rgb(32, 40, 52), rgb(44, 50, 60) }
	)
	-- it has rained for hours: black stones, a skin of water between them, and every light drawn out over it towards us
	local rng = Random.new(12)
	p.block({ c = rgb(20, 23, 31), r = 0.3 }, v3(556, 2, 436), v3(0, -1.1, 30))
	for row = 0, 12 do
		for i = 0, 13 do
			p.ball(
				{ c = rgb(34, 37, 47):Lerp(rgb(50, 52, 62), rng:NextNumber()), m = M.Slate, r = 0.2 },
				v3(rng:NextNumber(2.7, 3.3), 0.7, rng:NextNumber(2, 2.4)),
				cfn(-32 + i * 3.3 + row % 2 * 1.6, -0.08, 38 + row * 2.6) * ang(0, rng:NextNumber(-0.12, 0.12), 0)
			)
		end
	end
	local LENS = v3(-11, 0.16, 76)
	for _, one in
		{
			{ v3(-23, 0.16, 12), 15, 0.62, rgb(255, 112, 42) },
			{ v3(23, 0.16, 12), 15, 0.66, rgb(255, 112, 42) },
			{ v3(0, 0.16, 12), 9, 0.84, rgb(190, 130, 80) },
			{ v3(-40, 0.16, 18), 9, 0.5, rgb(255, 190, 110) },
		}
	do
		local a: Vector3, wide: number = one[1] :: any, one[2] :: any
		local ray = Props.beam(parent, one[4] :: any, wide * 0.8, wide * 0.5, (one[3] :: any) - 0.08)
		ray(p.at(a).cf.Position, p.at(a:Lerp(LENS, 0.86)).cf.Position, 1)
	end
	p.block({ c = rgb(96, 96, 108), m = M.Concrete }, v3(260, 1.6, 14), v3(0, 0.8, 5))
	-- the shop
	local green: Pen.Look = { c = rgb(34, 72, 66), m = M.Wood, r = 0.08 }
	p.block({ c = rgb(104, 58, 50), m = M.Brick }, v3(84, 34, 20), v3(0, 47, -12))
	p.block(green, v3(72, 4, 3), v3(0, 30.6, -0.6))
	p.block(green, v3(72, 5, 3), v3(0, 3.2, -0.6))
	for _, x in { -34.5, -12, 12, 34.5 } do
		p.block(green, v3(3, 30, 3.4), v3(x, 16, -0.6))
		p.block(L.gold, v3(1.6, 1, 0.4), v3(x, 28, 1.3))
	end
	p.block({ c = rgb(24, 26, 44) }, v3(92, 30, 1), v3(0, 17, -19))
	p.block(L.oak, v3(68, 1, 18), v3(0, 5.6, -10))
	for _, x in { -23.2, 23.2 } do
		p.block({ c = rgb(220, 230, 240), m = M.Glass, r = 0.2, t = 0.86 }, v3(19, 24, 0.2), v3(x, 17.4, -0.4))
	end
	p.block({ c = rgb(44, 62, 54), m = M.Wood, r = 0.1 }, v3(19, 23.6, 1.6), v3(0, 14, -0.6)) -- the door
	p.block({ c = rgb(104, 76, 52), m = M.Neon }, v3(12, 9, 0.6), v3(0, 19.4, 0.1))
	p.block({ c = rgb(44, 62, 54), m = M.Wood }, v3(0.8, 9, 0.8), v3(0, 19.4, 0.2))
	p.ball(L.brass, Vector3.one * 1.4, v3(6.6, 12.6, 0.9))
	-- the awning: one cloth on an iron frame, sagging a little between its ribs, and the same stripes hanging down in front
	local WIDE, STRIPES = 73.8, 18
	local step = WIDE / STRIPES
	local BACK, FRONT = v3(0, 36.4, 0.4), v3(0, 31.2, 11.2)
	local function on(t: number, sag: number): Vector3 -- along the slope, 0 at the wall
		return BACK:Lerp(FRONT, t) - v3(0, math.sin(t * math.pi) * sag, 0)
	end
	for i = 0, STRIPES - 1 do
		local cloth: Pen.Look = {
			c = if i % 2 == 0 then rgb(30, 66, 55) else rgb(204, 192, 164),
			m = M.Fabric,
			sharp = true, -- one cloth: no groove between the stripes
		}
		local x = -WIDE / 2 + (i + 0.5) * step
		for k = 0, 1 do
			local a, b = on(k / 2, 0.7), on((k + 1) / 2, 0.7)
			p.block(cloth, v3(step + 0.02, 0.3, (b - a).Magnitude + 0.1), CFrame.lookAt((a + b) / 2, b) * cfn(x, 0, 0))
		end
		-- the valance: a straight band sewn to the front edge, its lower end cut round
		p.block(cloth, v3(step + 0.02, 2, 0.26), v3(x, 30.2, 11.3))
		p.drum({ c = cloth.c, m = M.Fabric }, v3(x, 29.2, 11.3), Z, step, 0.26)
	end
	p.block({ c = rgb(20, 38, 34), m = M.Fabric, sharp = true }, v3(WIDE, 0.24, 0.34), v3(0, 31, 11.32)) -- the seam
	for _, s in { -1, 1 } do -- its cheeks: cloth from the arm up to the wall
		p.tri(
			{ c = rgb(26, 56, 48), m = M.Fabric, sharp = true },
			v3(s * (WIDE / 2 - 0.1), 31.2, 0.5),
			v3(s * (WIDE / 2 - 0.1), 31.2, 11.1),
			v3(s * (WIDE / 2 - 0.1), 36.2, 0.5),
			0.24
		)
	end
	p.rod(L.iron, v3(-WIDE / 2 - 0.6, 31, 10.9), v3(WIDE / 2 + 0.6, 31, 10.9), 0.55)
	for _, x in { -36, -12, 12, 36 } do -- ribs, and stays down to the posts
		p.rod(L.iron, v3(x, 35.6, 0.6), v3(x, 30.9, 10.9), 0.4)
		p.rod(L.iron, v3(x, 25.6, 1), v3(x, 30.9, 10.7), 0.4)
	end
	for _, s in { -1, 1 } do
		p.ball(L.brass, Vector3.one * 1.1, v3(s * (WIDE / 2 + 0.8), 31, 10.9))
	end
	p.block(green, v3(75, 1.4, 1.6), v3(0, 36.8, 0.2)) -- the board it rolls up under
	-- its sign: half of the paint has gone
	p.block({ c = rgb(28, 52, 50), m = M.Wood }, v3(50, 10, 1.6), v3(0, 42.4, -1.4))
	p.block(L.gold, v3(51, 0.7, 2), v3(0, 47.6, -1.4))
	p.block(L.gold, v3(51, 0.7, 2), v3(0, 37.2, -1.4))
	words(p.block({ c = rgb(24, 44, 42), m = M.Wood }, v3(46, 8, 0.4), v3(0, 42.4, -0.5)), "TOY STORE", rgb(196, 184, 156), 0.9, 0.8)
	for _, x in { -26, 0, 26 } do -- windows of who sleeps upstairs
		p.block({ c = rgb(210, 202, 188) }, v3(11, 13, 1), v3(x, 56, -1.6))
		p.block({
			c = if x == 26 then rgb(140, 96, 56) else rgb(48, 58, 88),
			m = if x == 26 then M.Neon else M.SmoothPlastic,
			r = if x == 26 then 0 else 0.3,
		}, v3(9, 11, 1.2), v3(x, 56, -1.6))
		p.block({ c = rgb(210, 202, 188) }, v3(0.8, 11, 1.4), v3(x, 56, -1.6))
		p.block({ c = rgb(210, 202, 188) }, v3(9, 0.8, 1.4), v3(x, 56, -1.6))
	end
	-- behind both windows somebody is at work: a furnace glow, and before it what they build
	local dark: Pen.Look = { c = rgb(16, 15, 22) }
	for _, s in { -1, 1 } do
		p.block({ c = rgb(214, 92, 30), m = M.Neon }, v3(19, 13, 0.5), v3(s * 23.2, 12.6, -15))
		p.block({ c = rgb(112, 44, 26), m = M.Neon }, v3(19, 12, 0.5), v3(s * 23.2, 25, -15.2))
		for i = 0, 2 do -- noses, wings, propellers in a row
			local at = v3(s * 23.2 + (i - 1) * 6.4, 9.4 + i % 2 * 0.8, -9 - i)
			p.drum(dark, at + v3(0, 2, 0), Z, 3, 5)
			p.block(dark, v3(6, 0.5, 2), at + v3(0, 2.2, 0))
			p.block(dark, v3(0.5, 6.4, 0.3), cfn(at + v3(0, 2, 2.8)) * ang(0, 0, rad(20 + i * 50)))
			p.block(dark, v3(0.5, 4, 1.6), at + v3(0, 4, -2))
		end
		p.rod(dark, v3(s * 23.2 - 9, 25, -10), v3(s * 23.2 + 9, 25, -10), 0.6)
		p.rod(dark, v3(s * 25, 25, -10), v3(s * 25, 19, -10), 0.4)
		p.block(dark, v3(2.4, 1.6, 1.6), v3(s * 25, 18.4, -10)) -- a hook
	end
	-- the houses beside it, a lamp
	for _, s in { -1, 1 } do
		p.block({ c = if s < 0 then rgb(66, 62, 84) else rgb(84, 64, 72), m = M.Brick }, v3(60, 58, 20), v3(s * 73, 28, -14))
		p.tri({ c = rgb(40, 38, 56), m = M.RoofShingles }, v3(s * 43, 57, -14), v3(s * 103, 57, -14), v3(s * 43, 80, -14), 22)
		for i = 0, 3 do
			house(p.at(v3(s * (58 + i % 2 * 18), 18 + i // 2 * 20, -4)), (i + s) % 3 == 0, i + s)
		end
	end
	p.rod(L.iron, v3(-44, 0, 16), v3(-44, 34, 16), 1.6)
	p.drum(L.iron, v3(-44, 1.4, 16), Y, 4, 2.8)
	p.ball({ c = rgb(255, 214, 142), m = M.Neon }, v3(5, 6, 5), v3(-44, 37, 16))
	p.drum(L.iron, v3(-44, 40.4, 16), Y, 6, 1)
	Living.shaft(parent, p.cf * cfn(-44, 37, 16), p.cf * cfn(-43, -6, 17), 4, 3, rgb(255, 196, 118), 0.6)
end

-- The Keep as it stands in the stock room (server/Maps/ToyStore/Back), at 0.4 and with what a film needs of it: the steel gatehouse in
-- the middle, the broad crate bastion with its bean bags to the left, the tall tower with the banner to the right
local FORT, SMALL, ROOF = v3(0, 0, -8), 0.4, 26.9
local GUN: Pen.Look = { c = rgb(74, 78, 84), m = M.Metal, r = 0.14 }
local GUN_DARK: Pen.Look = { c = rgb(60, 63, 68), m = M.Metal, r = 0.12 }
local PLATE: Pen.Look = { c = rgb(92, 97, 102), m = M.DiamondPlate, r = 0.06 }
local RUST: Pen.Look = { c = rgb(94, 64, 48), m = M.CorrodedMetal }
local PLANK: Pen.Look = { c = rgb(100, 76, 56), m = M.WoodPlanks }
local BEAM: Pen.Look = { c = rgb(74, 50, 34), m = M.Wood }
local SACK: Pen.Look = { c = rgb(106, 92, 68) }
local OLIVE: Pen.Look = { c = rgb(98, 104, 74), m = M.Metal, r = 0.08 }
local TIN: Pen.Look = { c = rgb(166, 170, 172), m = M.Metal, r = 0.2 }
local BADGE: Pen.Look = { c = rgb(186, 150, 92), m = M.Metal, r = 0.12 }
local SLIT: Pen.Look = { c = rgb(255, 168, 72), m = M.Neon }
local RED_LENS: Pen.Look = { c = rgb(255, 84, 52), m = M.Neon }

local PARK = { -25, -13.4, 13.4, 25 } -- the squadron, two rows, a lane to the gate between them
local function fort(_parent: Instance, p: Pen.Pen)
	local stone: Pen.Look = { c = rgb(62, 60, 78), m = M.Concrete }
	p.block({ c = rgb(88, 86, 98), m = M.Concrete, r = 0.05 }, v3(260, 2, 170), v3(0, -1, 24))
	p.block(stone, v3(240, 110, 2), v3(0, 55, -48))
	p.block(stone, v3(240, 110, 2), v3(0, 55, 96))
	for _, s in { -1, 1 } do
		p.block(stone, v3(2, 110, 150), v3(s * 100, 55, 24))
	end
	p.block({ c = rgb(50, 50, 66), m = M.Concrete }, v3(240, 2, 150), v3(0, 111, 24))
	for i = 1, 5 do -- courses of the wall
		p.block({ c = rgb(50, 48, 64), m = M.Concrete }, v3(240, 0.5, 0.4), v3(0, i * 13, -46.9))
	end
	-- shelves full of boxes, going up into the dark
	local rng = Random.new(31)
	for row = 0, 2 do
		for _, s in { -1, 1 } do
			p.block(L.iron, v3(46, 1.2, 14), v3(s * 66, 15 + row * 19, -36))
			for i = 0, 4 do
				local h, w = rng:NextNumber(7, 15), rng:NextNumber(6, 8.6)
				local look = BOX[rng:NextInteger(1, 3)]
				local at = cfn(s * 66 - 18 + i * 9, 15.6 + row * 19 + h / 2, -36) * ang(0, rad(rng:NextNumber(-8, 8)), 0)
				parcel(p.at(at), look, v3(w, h, 10), row * 5 + i + (s + 1) * 4)
			end
		end
	end
	for _, x in { -89, -43, 43, 89 } do
		p.block(L.iron, v3(1.6, 72, 1.6), v3(x, 36, -30))
	end

	-- the fort, in the studs of the map
	local f = p.at(FORT)
	local function box(look: Pen.Look, size: Vector3, at: CFrame | Vector3): BasePart
		local cf = if typeof(at) == "Vector3" then cfn(at) else at :: CFrame
		return f.block(look, size * SMALL, cfn(cf.Position * SMALL) * cf.Rotation)
	end
	local function rod(look: Pen.Look, a: Vector3, b: Vector3, r: number)
		f.rod(look, a * SMALL, b * SMALL, r * 2 * SMALL)
	end
	local function ball(look: Pen.Look, size: Vector3, at: CFrame | Vector3)
		local cf = if typeof(at) == "Vector3" then cfn(at) else at :: CFrame
		f.ball(look, size * SMALL, cfn(cf.Position * SMALL) * cf.Rotation)
	end
	local function crate(at: CFrame, w: number, h: number, d: number, tone: number, text: string?)
		local wood: Pen.Look, dark: Pen.Look =
			{ c = PLANK.c:Lerp(rgb(0, 0, 0), 1 - tone), m = M.WoodPlanks }, { c = BEAM.c:Lerp(rgb(0, 0, 0), 1 - tone), m = M.Wood }
		local body = box(wood, v3(w, h, d), at * cfn(0, h / 2, 0))
		for _, y in { 1.2, h - 1.2 } do
			box(dark, v3(w + 1, 2.4, d + 1), at * cfn(0, y, 0))
		end
		for _, s in { -1, 1 } do
			box(dark, v3(2.4, h, 1), at * cfn(s * (w / 2 - 1.2), h / 2, d / 2 + 0.3))
		end
		if text then
			words(body, text, rgb(40, 32, 28), 0.66, 0.34)
		else
			box(
				dark,
				v3(math.sqrt((w - 5) ^ 2 + (h - 5) ^ 2), 1.8, 0.8),
				at * cfn(0, h / 2, d / 2 + 0.2) * ang(0, 0, math.atan2(h - 5, w - 5))
			)
		end
	end
	local function sacks(a: Vector3, b: Vector3, rows: number)
		local n = math.max(1, math.floor((b - a).Magnitude / 5.6))
		local turn = if math.abs(b.X - a.X) > math.abs(b.Z - a.Z) then 0 else 90
		for row = 0, rows - 1 do
			for i = 0, n - 1 - row % 2 do
				ball(
					{ c = SACK.c:Lerp(rgb(40, 34, 26), (i * 3 + row * 2) % 5 * 0.08) },
					v3(7, 3.9, 5),
					cfn(a:Lerp(b, (i + 0.5 + row % 2 * 0.5) / n) + v3(0, 1.6 + row * 3.1, 0))
						* ang(0, rad(turn + (i * 7 + row * 5) % 9 - 4), rad((i * 5 + row) % 7 - 3))
				)
			end
		end
	end
	local function slit(at: CFrame, w: number)
		box(GUN_DARK, v3(w + 2.4, 4.6, 1), at)
		box(SLIT, v3(w, 1.7, 0.6), at * cfn(0, -0.2, 0.4))
		box(GUN_DARK, v3(w + 3, 1, 2.6), at * cfn(0, 2.6, 1))
	end
	local function barrel(at: CFrame, r: number, long: number)
		local a, b, c = at * v3(0, 0, 4), at * v3(0, 0.8, 4 + long * 0.45), at * v3(0, 1.4, 4 + long)
		rod(GUN, a, b, r * 1.5)
		rod(TIN, b, c, r)
		rod(GUN, c, at * v3(0, 1.6, 7 + long), r * 1.45)
		rod(L.cork, at * v3(0, 1.6, 6.8 + long), at * v3(0, 1.6, 7.3 + long), r * 0.9)
	end
	-- left: broad and low, four barrels behind a shield
	crate(cfn(-62, 0, 0) * ang(0, rad(3), 0), 32, 26, 30, 0.95, "SECTOR 1")
	crate(cfn(-60, 26, -1) * ang(0, rad(-5), 0), 27, 22, 26, 0.82)
	box(PLATE, v3(30, 2, 28), v3(-60, 49, -1))
	box(RUST, v3(15, 21, 1), cfn(-44, 10, 17) * ang(rad(-14), 0, rad(3)))
	sacks(v3(-73, 50, 10), v3(-47, 50, 10), 2)
	slit(cfn(-61, 38, 12.8) * ang(0, rad(-5), 0), 13)
	rod(GUN, v3(-60, 50, 0), v3(-60, 58, 0), 8)
	for _, s in { -1, 1 } do
		box(OLIVE, v3(8.6, 12, 1), cfn(-60 + s * 5.4, 65, 5) * ang(rad(-10), rad(s * 14), 0))
		for _, y in { 62, 66 } do
			barrel(cfn(-60 + s * 2, y, 0), 0.7, 13)
		end
	end
	ball(RED_LENS, Vector3.one * 3.2, v3(-60, 72, 4.6))
	-- right: twice as tall, steel over crates, the banner down its front, one long gun
	crate(cfn(60, 0, -3) * ang(0, rad(-3), 0), 34, 27, 32, 0.9, "SECTOR 2")
	box(PLATE, v3(29, 26, 27), v3(60, 40, -4))
	box(GUN, v3(26, 27, 24), v3(60, 66, -4))
	for _, y in { 53, 79.6 } do
		box(GUN, v3(33, 2.2, 30), v3(60, y, -4))
	end
	for _, s in { -1, 1 } do
		box(GUN, v3(2.6, 53, 2.6), v3(60 + s * 13.6, 53.5, 9.2))
		for i = 0, 5 do
			ball(TIN, Vector3.one * 1.4, v3(60 + s * 13.6, 31 + i * 9, 10.8))
		end
	end
	slit(cfn(60, 76, 8.6), 11)
	slit(cfn(45.4, 64, -4) * ang(0, rad(-90), 0), 11)
	slit(cfn(45, 42, -4) * ang(0, rad(-90), 0), 13)
	sacks(v3(46, 80.7, 8), v3(74, 80.7, 8), 1)
	-- his banner, as on the map: wider than tall, plain dark cloth, and on it his badge, a chess rook
	local cloth = cfn(60, 65.5, 10.4) * ang(rad(-2), 0, rad(-1.2))
	rod(L.brass, cloth * v3(-12.4, 6.9, 0.3), cloth * v3(12.4, 6.9, 0.3), 0.5)
	for i = 0, 6 do
		local long = 10.6 + i * 5 % 7 * 0.53
		box(
			{ c = if i % 2 == 0 then rgb(46, 50, 58) else rgb(37, 41, 49) },
			v3(3.3, long, 0.5),
			cloth * cfn(-9.3 + i * 3.1, 6.7 - long / 2, i % 2 * 0.3) * ang(0, rad(i % 2 * 12 - 6), 0)
		)
	end
	local badge = cloth * cfn(0, 0.2, 0.7)
	for _, b in
		{
			{ 0, -3.4, 6.4, 1.3 },
			{ 0, -2.2, 4.8, 1.1 },
			{ 0, 0, 3.4, 3.4 },
			{ 0, 2, 5, 1.2 },
			{ -1.9, 3.2, 1.2, 1.3 },
			{ 0, 3.2, 1.2, 1.3 },
			{ 1.9, 3.2, 1.2, 1.3 },
		}
	do
		box(BADGE, v3(b[3], b[4], 0.5), badge * cfn(b[1], b[2], 0))
	end
	rod(GUN, v3(60, 80, -4), v3(60, 86, -4), 8.8)
	box(OLIVE, v3(13, 8, 12), v3(60, 90, -5))
	barrel(cfn(60, 90, -2) * ang(rad(-6), rad(-24), 0), 1.7, 22)
	ball(RED_LENS, Vector3.one * 3.2, v3(55.4, 93, 1.6))
	-- the wall between them
	crate(cfn(-36.4, 0, -1) * ang(0, rad(2), 0), 20, 30, 13, 0.88)
	crate(cfn(35.4, 0, -1) * ang(0, rad(-3), 0), 17, 24, 13, 1, "FUEL")
	box(GUN, v3(18, 11, 12), v3(35.4, 29.4, -1))
	box(PLATE, v3(13, 20, 0.9), cfn(-35, 10, 8.4) * ang(rad(-12), 0, rad(-5)))
	box(RUST, v3(11, 15, 0.9), cfn(31, 8, 8.6) * ang(rad(-16), 0, rad(6)))
	slit(cfn(-38, 24, 6.4), 10)
	slit(cfn(35.6, 30, 5.4), 9)
	sacks(v3(-46, 30, 2), v3(-26, 30, 2), 2)
	-- the gatehouse: two steel piers, a steel lintel, the door with a furnace behind bars
	for _, s in { -1, 1 } do
		box(GUN, v3(9, 52, 17), v3(s * 19, 26, 0))
		box(RUST, v3(10, 3, 18), v3(s * 19, 1.5, 0))
		box(GUN_DARK, v3(1.6, 47, 1), v3(s * 15.4, 26.5, 9)) -- dull: bright tin glares in the floodlight
		for i = 0, 3 do
			ball(TIN, Vector3.one * 1.6, v3(s * 21.4, 8 + i * 12, 8.8))
		end
		rod({ c = rgb(255, 96, 64), m = M.Neon }, v3(s * 19, 46, 8.4), v3(s * 19, 49.4, 8.4), 1.9)
	end
	words(box(GUN_DARK, v3(49, 14, 19), v3(0, 59, 0)), "THE KEEP", rgb(240, 224, 186), 0.84, 0.62)
	box(PLATE, v3(51, 2, 21), v3(0, 66, 0))
	box(BEAM, v3(28, 44, 3), v3(0, 22, 5))
	for _, s in { -1, 1 } do
		box(PLATE, v3(13, 42, 1), v3(s * 7, 22, 6.9))
		for _, y in { 5, 16, 39 } do
			box(GUN, v3(13.4, 2.4, 0.8), v3(s * 7, y, 7.8))
			for j = 0, 2 do
				ball(TIN, Vector3.one * 1.2, v3(s * (3 + j * 4.4), y, 8.3))
			end
		end
	end
	rod(GUN, v3(0, 26, 7), v3(0, 26, 9.4), 8)
	rod({ c = rgb(255, 150, 60), m = M.Neon }, v3(0, 26, 9.2), v3(0, 26, 10), 6)
	for i = -1, 1 do
		rod(GUN, v3(i * 3.4, 19.6, 10.6), v3(i * 3.4, 32.4, 10.6), 0.6)
	end
	for i = 0, 7 do
		local a = i * math.pi / 4
		ball(L.brass, Vector3.one * 1.6, v3(math.cos(a) * 7.1, 26 + math.sin(a) * 7.1, 9.4))
	end
	-- on its roof he speaks: the command post behind him, nothing in front of him
	box({ c = rgb(46, 44, 50) }, v3(34, 38, 13), v3(0, 86, -21))
	box(PLATE, v3(37, 2, 17), v3(0, 106, -20.5))
	slit(cfn(0, 101, -14.2), 25)
	rod(TIN, v3(13, 107, -23), v3(13, 134, -23), 0.5)
	for i = 0, 2 do
		rod(TIN, v3(9 + i, 117 + i * 6, -23), v3(17 - i, 117 + i * 6, -23), 0.25)
	end
	ball(RED_LENS, Vector3.one * 2.4, v3(13, 134.6, -23))
	-- before it: lamps that lead to the gate, tank traps from rulers, two oil drums
	for i = 0, 5 do
		for _, s in { -1, 1 } do
			rod(GUN, v3(s * 13, 0, 22 + i * 13), v3(s * 13, 0.8, 22 + i * 13), 1.5)
			rod(SLIT, v3(s * 13, 0.8, 22 + i * 13), v3(s * 13, 1.5, 22 + i * 13), 1)
		end
	end
	for i, q in { { -40, 31 }, { -24, 29 }, { 25, 30 }, { 44, 33 } } do
		local g = f.at(cfn(q[1] * SMALL, 4.4 * SMALL, q[2] * SMALL) * ang(0, i * 1.3, 0))
		for _, d in { v3(1, 1, 0.5), v3(-1, 1, 0.5), v3(0, 0.75, -1.2) } do
			g.rod(if i % 2 == 0 then RUST else GUN, d * -5.4 * SMALL, d * 5.4 * SMALL, 1.5 * SMALL)
		end
	end
	for i, q in { { -26, 12 }, { -22.6, 16.4 } } do
		rod(if i == 1 then RUST else OLIVE, v3(q[1], 0, q[2]), v3(q[1], 8, q[2]), 2.9)
		rod(GUN, v3(q[1], 3.7, q[2]), v3(q[1], 4.3, q[2]), 3.1)
	end
end

function Shop.build(parent: Instance, origin: CFrame, _real: boolean, crew: { number }): any
	local model = Instance.new("Model")
	model.Name = "ShopSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	local out, inside = p.at(v3(400, 0, 0)), p.at(v3(800, 0, 0))
	wreck(model, p)
	street(model, out)
	fort(model, inside)

	local lamps: { [string]: { Light } } = {
		wreck = {
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(16, 15, 6), v3(0, 1, 0)),
				"SpotLight",
				{ Range = 44, Brightness = 0.8, Angle = 60, Color = rgb(150, 190, 220), Shadows = true }
			),
			Living.lamp(
				model,
				origin * cfn(-3, 5, 0),
				"PointLight",
				{ Range = 22, Brightness = 2, Color = rgb(255, 120, 52), Shadows = false }
			),
			Living.lamp( -- on your face
				model,
				origin * CFrame.lookAt(v3(9.6, 7.4, 4), v3(3.4, 3.6, -3.4)),
				"SpotLight",
				{ Range = 24, Brightness = 0.45, Angle = 44, Color = rgb(190, 220, 240), Shadows = false }
			),
		},
		tag = { -- the fire finds the tag
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(4.4, 5.4, 9), TAG.Position),
				"SpotLight",
				{ Range = 18, Brightness = 0.16, Angle = 34, Color = rgb(255, 206, 158), Shadows = false }
			),
		},
		street = {
			Living.lamp(
				model,
				out.cf * cfn(-44, 36, 18),
				"PointLight",
				{ Range = 50, Brightness = 1.8, Color = rgb(255, 176, 96), Shadows = false }
			),
			Living.lamp(
				model,
				out.cf * cfn(-23, 10, 6),
				"PointLight",
				{ Range = 34, Brightness = 1.6, Color = rgb(255, 110, 44), Shadows = false }
			),
			Living.lamp(
				model,
				out.cf * cfn(23, 10, 6),
				"PointLight",
				{ Range = 34, Brightness = 1.6, Color = rgb(255, 110, 44), Shadows = false }
			),
			Living.lamp(
				model,
				out.cf * CFrame.lookAt(v3(0, 34, 22), v3(0, 38, 0)),
				"SpotLight",
				{ Range = 40, Brightness = 0.35, Angle = 100, Color = rgb(150, 180, 220), Shadows = false }
			),
		},
		fort = { -- floodlights on the floor, warm; one cold lamp behind, so that the outline stands out
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(0, 5, 26), v3(0, 19, -5)),
				"SpotLight",
				{ Range = 60, Brightness = 3.4, Angle = 60, Color = rgb(214, 226, 240), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(-17, 1.4, 17), v3(-24, 16, -7)),
				"SpotLight",
				{ Range = 52, Brightness = 4.4, Angle = 68, Color = rgb(255, 150, 70), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(17, 1.4, 17), v3(24, 22, -7)),
				"SpotLight",
				{ Range = 60, Brightness = 5, Angle = 84, Color = rgb(255, 150, 70), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(2, 5, -34), v3(0, 34, -47)),
				"SpotLight",
				{ Range = 60, Brightness = 7, Angle = 130, Color = rgb(84, 140, 200), Shadows = false }
			),
		},
		squad = {
			Living.lamp( -- on the squadron
				model,
				inside.cf * cfn(0, 16, 26),
				"PointLight",
				{ Range = 50, Brightness = 3, Color = rgb(190, 204, 255), Shadows = false }
			),
		},
		shelves = {}, -- else they are black
		speech = { -- behind him the cold light of his searchlights; from below, only when he speaks, the fires in the yard
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(3, ROOF + 13.5, -13), v3(0, ROOF + 6, -5.6)),
				"SpotLight",
				{ Range = 24, Brightness = 3.4, Angle = 70, Color = rgb(160, 210, 240), Shadows = false }
			),
			Living.lamp( -- on the wall: he is a shape before it
				model,
				inside.cf * CFrame.lookAt(v3(0, ROOF + 1, -9), v3(1, ROOF + 7, -14)),
				"SpotLight",
				{ Range = 22, Brightness = 5, Angle = 120, Color = rgb(74, 130, 160), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(-4.4, ROOF + 2, 3), v3(0, ROOF + 6.6, -5.6)),
				"SpotLight",
				{ Range = 22, Brightness = 0, Angle = 50, Color = rgb(255, 150, 80), Shadows = false }
			),
		},
		peek = { -- a searchlight goes over your face
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(10, 10, 30), v3(17.4, 4.6, 45.4)),
				"SpotLight",
				{ Range = 34, Brightness = 0, Angle = 34, Color = rgb(206, 230, 246), Shadows = true }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(25.4, 7, 36.6), v3(17.4, 4.6, 45.4)),
				"SpotLight",
				{ Range = 24, Brightness = 0, Angle = 50, Color = rgb(255, 146, 72), Shadows = false }
			),
		},
		engines = {
			Living.lamp(
				model,
				inside.cf * cfn(-14, 3, 24),
				"PointLight",
				{ Range = 30, Brightness = 0, Color = rgb(255, 130, 60), Shadows = false }
			),
		},
	}

	for _, s in { -1, 1 } do
		table.insert(
			lamps.shelves,
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(s * 50, 40, 12), v3(s * 66, 32, -36)),
				"SpotLight",
				{ Range = 60, Brightness = 1.5, Angle = 100, Color = rgb(255, 214, 170), Shadows = false }
			)
		)
	end

	local you = Cast.mini(model, crew[1], 1, S)
	you.helmet(1)
	local rook = Cast.general(model, 1.5)
	rook.face("angry")
	local planes = {}
	for i = 1, 8 do
		planes[i] = Props.plane(model, ({ "comet", "dart", "dart", "comet" })[(i - 1) % 4 + 1], Props.look(Props.THEIRS), nil, 1.4)
	end
	local mine = Props.plane(model, "sprout", Props.look(Props.OURS), nil) -- you landed beside the one that chased you
	local shown = Living.lamp( -- on it, wherever it is: white and orange, yours
		model,
		origin,
		"SpotLight",
		{ Range = 26, Brightness = 0, Angle = 60, Color = rgb(255, 226, 196), Shadows = false }
	)
	lamps.mine = { shown }
	local nav, nq = Pen.group(model, "Nav")
	nq.ball({ c = rgb(255, 36, 24), m = M.Neon }, Vector3.one * 0.8, ZERO)
	nq.ball({ c = rgb(255, 60, 40), m = M.Neon, t = 0.8 }, Vector3.one * 2, ZERO)
	local rain = Fx.fall(model, 100, 17, false, rgb(170, 190, 212))
	-- a grating between the searchlight and you, over your head: its bars go across your face
	local grating, gq = Pen.group(model, "Grating")
	local bars = gq.at(CFrame.lookAt(v3(11.85, 8.65, 33.85), v3(17.4, 5, 45.4)))
	for i = -9, 9 do
		bars.block(L.iron, v3(0.12, 3.6, 0.06), v3(i * 0.25, 0, 0))
	end
	-- where you hide: a gap between two cartons. They are not in the picture before
	local hide, hq = Pen.group(model, "Cartons")
	for i, b in { { 9, 40.4, 8, 10, -7 }, { 26.2, 40.6, 9, 9, 9 } } do
		local k = hq.at(cfn(b[1], b[4] / 2, b[2]) * ang(0, rad(b[5]), 0))
		parcel(k, BOX[i], v3(b[3], b[4], 7), i * 2)
		k.block({ c = TAPE.c, r = 0.12, sharp = true }, v3(1.1, b[4] - 0.6, 7.06), ZERO)
	end
	local fires = { Fx.fire(model, 5), Fx.fire(model, 9), Fx.fire(model, 14) }
	local COLD = rgb(190, 224, 246)
	local dust, ash = Fx.air(model, 36, 4, false), Fx.air(model, 40, 7, true)
	local beams = {}
	for i = 1, 4 do
		beams[i] = Fx.search(model, 1.4, 10, COLD)
	end
	local HEADS = { v3(-24, 29.6, -6), v3(24, 38, -8), v3(-9, 26, -4), v3(40, 3, 6) }
	local OUT = v3(0, -500, 0)

	local function draw(T: number)
		local shop, squad, dark = T >= 20, T >= 30, T >= 40
		Living.only(lamps.wreck, T < 10)
		Living.only(lamps.tag, T < 10)
		Living.only(lamps.street, T >= 10 and not shop)
		Living.only(lamps.fort, shop)
		Living.only(lamps.squad, shop)
		Living.only(lamps.shelves, shop and not squad or T >= 35 and not dark)
		Living.only(lamps.speech, squad and T < 35)
		-- the wreck still burns
		if T < 10 then
			mine.place(origin * cfn(11.6, 2.5, -10) * ang(0, rad(152), 0) * ang(rad(6), 0, 0));
			(shown.Parent :: BasePart).CFrame = origin * CFrame.lookAt(v3(9, 8, 4), v3(11.6, 2.5, -10))
		end
		shown:SetAttribute("Now", if T < 10 then 1.3 elseif not shop then 0.9 else 0)
		fires[1](origin * v3(-4.4, 1.4, -3), T, if T < 10 then 2.5 else 0)
		fires[2](origin * v3(-8.4, 0.2, 1.8), T + 3, if T < 10 then 1.4 else 0)
		lamps.wreck[2]:SetAttribute("Now", if T < 10 then 2 * Fx.flicker(T, 1) else 0)
		if T < 10 then
			local near = ease(T, -0.6, 0.8)
			local up = ease(T, 1.7, 2.2)
			you.pose(origin * cfn(v3(3.6, 0.05, -3.4)) * ang(0, rad(218), 0), {
				drop = 0.62 * near,
				lean = v3(-26 * near, 0, 0),
				head = v3(-16 * near + 38 * up, mix(0, 14, up), 0),
				legL = v3(96 * near, 0, 10),
				kneeL = 104 * near,
				legR = v3(12 * near, 0, 8),
				kneeR = 96 * near,
				armL = v3(42 * near, 0, 6),
				elbowL = 40,
				armR = v3(62 * near, 0, 4),
				elbowR = 24,
			})
		elseif dark then
			-- you, in the dark
			local rise = ease(T, 40.1, 40.7)
			you.pose(inside.cf * cfn(17.4, 0, 45.4) * ang(0, rad(14), 0), {
				drop = mix(0.8, 0.16, rise),
				lean = v3(mix(-22, -10, rise), 0, 0),
				head = v3(mix(-12, 10, rise), mix(-16, 0, rise) + breath(T, 1), 0),
				legL = v3(mix(74, 20, rise), 0, 8),
				kneeL = mix(120, 26, rise),
				legR = v3(mix(60, 4, rise), 0, 8),
				kneeR = mix(120, 26, rise),
				armL = v3(30, 0, 10),
				elbowL = 50,
				armR = v3(24, 0, 10),
				elbowR = 60,
			})
		else
			you.show(false)
		end
		if dark then
			hide.place(inside.cf)
			grating.place(inside.cf)
		else
			hide.show(false)
			grating.show(false)
		end
		-- alone, low, down the street
		if T < 10 or shop then
			if shop then
				mine.group.show(false)
			end
			nav.show(false)
		else
			local s = T - 10
			mine.place(out.cf * cfn(-8.4 + s * 4, 8.6 + s * 1.6, 77 - s * 27) * ang(0, rad(-8), 0) * ang(rad(5), 0, rad(-14 + s * 7)))
			local tail = (mine.group.cf * cfn(-3, -3, 12)).Position;
			(shown.Parent :: BasePart).CFrame = CFrame.lookAt(tail, mine.group.cf.Position)
			nav.place(mine.group.cf * cfn(-4.6, 0.7, -0.4))
		end
		mine.spin(if T < 10 then 0 else T)
		rain(out.cf * v3(-7, 13, 47), T, if T < 20 then 0.42 else 0)
		-- the squadron, noses to the door
		for i, plane in planes do
			local row = (i - 1) // 4
			local x = PARK[(i - 1) % 4 + 1] * (1 + row * 0.12)
			plane.place(
				inside.cf
					* cfn(x, 2.6 + (if squad then math.sin(T * 47 + i) * 0.04 else 0), 15 + row * 13 + i % 2)
					* ang(0, rad(180 + x * 0.5), 0)
					* ang(rad(6), 0, 0)
			)
			plane.spin(if squad then T * ease(T, 29, 31) + i else i)
		end
		lamps.engines[1]:SetAttribute("Now", if T >= 35 and not dark then 2.4 * Fx.flicker(T, 2) else 0)
		-- searchlights, up through the dust, across the picture: towards the lens they would fold, and show an edge
		for i, beam in beams do
			local a = T * (0.5 + i * 0.13) + i * 1.9
			local from: Vector3 = HEADS[i]
			local to: Vector3 = from + v3(math.sin(a) * 30, 34 + math.sin(a * 0.7 + i) * 8, 5 + math.cos(a * 0.8) * 3)
			if i == 3 then -- the one on the gate looks down into the yard
				to = v3(math.sin(T * 0.75 - 0.6) * 26, 1, 22)
			end
			if dark and i == 4 then -- the one that finds you, on its way over your hiding place
				from, to = v3(30, 24, 30), v3(17.4 + (T - 41.05) * 16, 1, 47)
			end
			if shop then
				beam(inside.cf * from :: Vector3, inside.cf * to :: Vector3, if dark then 0.5 else 1)
			else
				beam(origin * OUT, origin * (OUT + Y), 0)
			end
		end
		fires[3](inside.cf * v3(-10.2, 3, -3.4), T, if shop then 1.1 else 0) -- an oil drum
		lamps.squad[1]:SetAttribute("Now", if dark then 0.4 elseif T < 32 and squad then 6 else 2.4)
		if dark then
			dust(inside.cf * v3(17, 5, 41), T, 1)
		elseif squad then
			dust(inside.cf * (if T < 32 then v3(3, 34, -6) elseif T < 35 then v3(-2, 32, -1) else v3(-17, 4, 31)), T, 1)
		else
			dust(inside.cf * v3(-7, 6, 48), T, if shop then 0.8 else 0)
		end
		ash(origin * v3(4, 4, 1), T, if T < 10 then 1 else 0)
		-- it goes over your face, and the bars with it; then it comes back and stays near
		local sweep = math.exp(-((T - 41.05) / 0.26) ^ 2)
		local rests = ease(T, 41.3, 42.2)
		lamps.peek[1]:SetAttribute("Now", if dark then 0.05 + sweep * 1.7 + rests * 0.55 else 0)
		if dark then
			local x = if T < 41.4 then (T - 41.05) * 5 else mix(1.75, -0.6, ease(T, 41.4, 44)); -- the shadows wander
			(lamps.peek[1].Parent :: BasePart).CFrame = inside.cf :: CFrame
				* CFrame.lookAt(v3(10 + x, 10, 30 - x * 0.5), v3(17.4, 4.8, 45.4))
		end
		lamps.peek[2]:SetAttribute("Now", if dark then 0.28 else 0)
		-- the General over his army
		local talks = T > 32.3 and T < 34
		local up = ease(T, 31.9, 32.4)
		lamps.speech[3]:SetAttribute("Now", up * 1.1)
		rook.talk(if talks then math.max(0, math.sin(T * 14)) * 0.13 else 0)
		rook.pose(inside.cf * cfn(0, ROOF, -4.8) * ang(0, math.pi, 0), {
			lean = v3(2, math.sin(T * 0.5) * 3, 0),
			head = v3(mix(-16, 0, up), if squad and T < 32 then math.sin(T * 0.9) * 16 else 4, 0),
			armL = v3(-20, 122, 14), -- his hands behind his back
			armR = v3(-20, 122, 14),
			elbowL = 70,
			elbowR = 70,
			legL = v3(2, 0, 6),
			legR = v3(-2, 0, 6),
		})
	end
	local function mini(m: Cast.Mini): () -> (CFrame, number)
		return function()
			return m.head(), 1.2 * m.scale
		end
	end
	return {
		draw = draw,
		lamps = lamps,
		who = {
			you = mini(you),
			rook = mini(rook),
			tag = function()
				return origin * TAG, 2.3
			end,
			squad = function()
				return inside.cf * cfn(0, 4, 22), 12
			end,
			engine = function()
				return planes[6].group.cf, 6
			end,
			fort = function()
				return inside.cf * cfn(0, 18, -8), 26
			end,
			plane = function()
				return mine.group.cf, 6
			end,
			mine = function()
				return mine.group.cf, 6
			end,
		},
	}
end

return Shop
