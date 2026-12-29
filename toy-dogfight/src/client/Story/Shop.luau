--!strict
-- "One fort. Paid in biscuits.": the wreck of a black plane and the receipt under its wing (round x = 0), the toy shop at night (x = 400), and
-- in its stock room the fort of General Crumbs with a squadron being wound up (x = 800).

local Cast = require(script.Parent.Cast)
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
local BISCUIT: Pen.Look = { c = rgb(190, 126, 62), m = M.Cardboard }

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
	Props.heap(parent, "dart", Props.look(Props.THEIRS), p.cf * cfn(-3.4, 0, -2.6) * ang(0, rad(48), 0))
	for i = 1, 14 do -- what fell off: screws, a wind-up spring, biscuit crumbs
		local a, r = i * 2.4, 4 + i * 0.42
		p.ball(
			if i % 3 == 0 then L.brass else BISCUIT,
			v3(0.5, 0.3, 0.4) * (0.7 + i % 4 * 0.25),
			v3(math.cos(a) * r - 2, 0.14, math.sin(a) * r)
		)
	end
	-- the receipt: a long curl of till paper, torn at the end, with the fort drawn on it
	local r = p.at(cfn(3.4, 0.06, 1.6) * ang(0, rad(-14), 0))
	local paper: Pen.Look = { c = rgb(236, 226, 200) }
	r.block(paper, v3(5, 0.06, 8.4), v3(0, 0, 0))
	for i = 0, 5 do
		local a = i / 5 * rad(150)
		r.block(paper, v3(5, 0.06, 0.62), cfn(0, 1 - math.cos(a) * 1, -4.4 - math.sin(a) * 1) * ang(a, 0, 0))
	end
	for i = 0, 7 do
		r.tri(paper, v3(-2.2 + i * 0.62, 0, 4.2), v3(-2.2 + i * 0.62, 0, 4.5 + i % 3 * 0.2), v3(-1.6 + i * 0.62, 0, 4.2), 0.06)
	end
	local ink: Pen.Look, stamp: Pen.Look = { c = rgb(64, 54, 60) }, { c = rgb(170, 36, 40) }
	for i, w in { 3.2, 2.2 } do
		r.block(ink, v3(w, 0.03, 0.34), v3(0, 0.05, -3.9 + i * 0.6))
	end
	-- wall, two towers with teeth, a gate, a flag
	for _, b in
		{
			{ 0, 0.6, 2, 1.2 },
			{ -1.35, 0.2, 0.9, 2 },
			{ 1.35, 0.2, 0.9, 2 },
			{ -1.65, -0.95, 0.28, 0.4 },
			{ -1.05, -0.95, 0.28, 0.4 },
			{ 1.65, -0.95, 0.28, 0.4 },
			{ 1.05, -0.95, 0.28, 0.4 },
			{ -0.6, -0.1, 0.24, 0.3 },
			{ -0.1, -0.1, 0.24, 0.3 },
			{ 0.4, -0.1, 0.24, 0.3 },
			{ 0, -0.9, 0.09, 1.8 },
		}
	do
		r.block(ink, v3(b[3], 0.03, b[4]), v3(b[1], 0.05, b[2]))
	end
	r.block(paper, v3(0.7, 0.03, 0.75), v3(0, 0.056, 0.83))
	r.drum(paper, v3(0, 0.056, 0.46), Y, 0.7, 0.03)
	r.block(stamp, v3(0.95, 0.035, 0.6), v3(0.5, 0.055, -1.5))
	for i = 0, 2 do
		r.block(ink, v3(1.4, 0.03, 0.16), v3(-1.1, 0.05, 1.7 + i * 0.5))
	end
	local paid = r.at(cfn(1.2, 0.06, 2.4) * ang(rad(-90), 0, rad(14)))
	paid.drum({ c = rgb(196, 134, 70) }, ZERO, Z, 1.9, 0.04)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		paid.drum({ c = rgb(196, 134, 70) }, v3(math.cos(a) * 0.95, math.sin(a) * 0.95, 0), Z, 0.34, 0.04)
		if i % 2 == 0 then
			paid.drum({ c = rgb(110, 64, 32) }, v3(math.cos(a) * 0.5, math.sin(a) * 0.5, 0.02), Z, 0.2, 0.04)
		end
	end
end

local function street(parent: Instance, p: Pen.Pen)
	Living.around(
		parent,
		p.cf * cfn(0, 120, 30),
		v3(560, 420, 440),
		{ rgb(16, 20, 46), rgb(26, 36, 74), rgb(52, 66, 112), rgb(104, 98, 132), rgb(150, 116, 120) }
	)
	local rng = Random.new(12)
	for _ = 1, 40 do
		p.ball(
			{ c = rgb(226, 230, 255), m = M.Neon },
			Vector3.one * rng:NextNumber(0.4, 1),
			v3(rng:NextNumber(-190, 190), rng:NextNumber(70, 200), -186)
		)
	end
	p.drum({ c = rgb(246, 240, 214), m = M.Neon }, v3(-62, 92, -184), Z, 26, 1)
	local wet: Pen.Look = { c = rgb(46, 50, 66), m = M.Slate, r = 0.18 }
	p.block(wet, v3(556, 2, 436), v3(0, -1.1, 30))
	for _ = 1, 90 do
		p.ball(
			{ c = rgb(58, 62, 80), m = M.Slate, r = 0.2 },
			v3(rng:NextNumber(4, 7), 1, rng:NextNumber(3, 5)),
			v3(rng:NextNumber(-60, 60), -0.1, rng:NextNumber(12, 72))
		)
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
	p.block({ c = rgb(206, 158, 96), m = M.Neon }, v3(12, 9, 0.6), v3(0, 19.4, 0.1))
	p.block({ c = rgb(44, 62, 54), m = M.Wood }, v3(0.8, 9, 0.8), v3(0, 19.4, 0.2))
	p.ball(L.brass, Vector3.one * 1.4, v3(6.6, 12.6, 0.9))
	for i = 0, 17 do -- the awning
		local cloth: Pen.Look = { c = if i % 2 == 0 then rgb(30, 62, 52) else rgb(206, 194, 166) }
		p.block(cloth, v3(4.1, 0.6, 12), cfn(-34.8 + i * 4.1, 33.6, 4.8) * ang(rad(24), 0, 0))
		p.drum(cloth, v3(-34.8 + i * 4.1, 31, 10.2), Z, 4.1, 0.6)
	end
	-- its sign: a gilded teddy between two stars
	p.block({ c = rgb(28, 52, 50), m = M.Wood }, v3(50, 10, 1.6), v3(0, 42.4, -1.4))
	p.block(L.gold, v3(51, 0.7, 2), v3(0, 47.6, -1.4))
	p.block(L.gold, v3(51, 0.7, 2), v3(0, 37.2, -1.4))
	local bear = p.at(v3(0, 41.4, -0.3))
	bear.ball(L.gold, v3(5, 5, 1.6), v3(0, 1.2, 0))
	for _, s in { -1, 1 } do
		bear.ball(L.gold, v3(2.2, 2.2, 1.2), v3(s * 2, 3.6, 0))
		bear.ball(L.ink, v3(0.7, 0.8, 0.5), v3(s * 0.9, 1.8, 0.8))
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2 + math.pi / 2
			p.tri(
				L.gold,
				v3(s * 14, 42.4, -0.4),
				v3(s * 14 + math.cos(a) * 3.6, 42.4 + math.sin(a) * 3.6, -0.4),
				v3(s * 14 - math.sin(a) * 1.4, 42.4 + math.cos(a) * 1.4, -0.4),
				0.5
			)
			p.tri(
				L.gold,
				v3(s * 14, 42.4, -0.4),
				v3(s * 14 + math.cos(a) * 3.6, 42.4 + math.sin(a) * 3.6, -0.4),
				v3(s * 14 + math.sin(a) * 1.4, 42.4 - math.cos(a) * 1.4, -0.4),
				0.5
			)
		end
	end
	bear.ball(L.ink, v3(1.2, 0.8, 0.6), v3(0, 0.8, 0.9))
	for _, x in { -26, 0, 26 } do -- windows of who sleeps upstairs
		p.block({ c = rgb(210, 202, 188) }, v3(11, 13, 1), v3(x, 56, -1.6))
		p.block({
			c = if x == 26 then rgb(190, 140, 84) else rgb(48, 58, 88),
			m = if x == 26 then M.Neon else M.SmoothPlastic,
			r = if x == 26 then 0 else 0.3,
		}, v3(9, 11, 1.2), v3(x, 56, -1.6))
		p.block({ c = rgb(210, 202, 188) }, v3(0.8, 11, 1.4), v3(x, 56, -1.6))
		p.block({ c = rgb(210, 202, 188) }, v3(9, 0.8, 1.4), v3(x, 56, -1.6))
	end
	-- in the left window what it should be, in the right one what it is
	Props.toy(parent, "teddy", 1, 1, p.cf * cfn(-28, 6, -8) * ang(0, math.pi, 0))
	Props.toy(parent, "ball", 1, 0.8, p.cf * cfn(-18, 6, -7) * ang(0, math.pi, 0))
	local dark: Pen.Look = { c = rgb(22, 20, 32) }
	for i = 0, 6 do
		p.block(dark, v3(2, 8 + (i * 5 % 4) * 2, 2), v3(15.6 + i * 2.6, 10, -13))
	end
	-- the houses beside it, a lamp
	for _, s in { -1, 1 } do
		p.block({ c = if s < 0 then rgb(66, 62, 84) else rgb(84, 64, 72), m = M.Brick }, v3(60, 58, 20), v3(s * 73, 28, -14))
		p.tri({ c = rgb(40, 38, 56), m = M.RoofShingles }, v3(s * 43, 57, -14), v3(s * 103, 57, -14), v3(s * 43, 80, -14), 22)
		for i = 0, 3 do
			local warm = (i + s) % 3 == 0
			p.block(
				{ c = if warm then rgb(176, 126, 76) else rgb(42, 50, 78), m = if warm then M.Neon else M.SmoothPlastic, r = 0.2 },
				v3(9, 11, 1),
				v3(s * (58 + i % 2 * 18), 18 + i // 2 * 20, -3.8)
			)
		end
	end
	p.rod(L.iron, v3(-44, 0, 16), v3(-44, 34, 16), 1.6)
	p.drum(L.iron, v3(-44, 1.4, 16), Y, 4, 2.8)
	p.ball({ c = rgb(255, 214, 142), m = M.Neon }, v3(5, 6, 5), v3(-44, 37, 16))
	p.drum(L.iron, v3(-44, 40.4, 16), Y, 6, 1)
end

-- Fort Crumbs as it stands in the stock room (server/Maps/ToyStore/Back), at 0.4 and with what a film needs of it: the steel gatehouse in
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
local DOUGH: Pen.Look, DOUGH_DARK: Pen.Look = { c = rgb(196, 122, 52) }, { c = rgb(104, 60, 30) }
local SLIT: Pen.Look = { c = rgb(255, 168, 72), m = M.Neon }
local RED_LENS: Pen.Look = { c = rgb(255, 84, 52), m = M.Neon }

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

local PARK = { -25, -13.4, 13.4, 25 } -- the squadron, a lane to the gate between them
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
				p.block(
					BOX[rng:NextInteger(1, 3)],
					v3(w, h, 10),
					cfn(s * 66 - 18 + i * 9, 15.6 + row * 19 + h / 2, -36) * ang(0, rad(rng:NextNumber(-8, 8)), 0)
				)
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
	crate(cfn(-62, 0, 0) * ang(0, rad(3), 0), 32, 26, 30, 0.95, "PROPERTY OF ME")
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
	crate(cfn(60, 0, -3) * ang(0, rad(-3), 0), 34, 27, 32, 0.9, "ALSO MINE")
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
	-- his banner, as on the map: wider than tall, plain brown cloth, and on it the badge from his hat, a biscuit somebody has bitten
	local cloth = cfn(60, 65.5, 10.4) * ang(rad(-2), 0, rad(-1.2))
	rod(L.brass, cloth * v3(-12.4, 6.9, 0.3), cloth * v3(12.4, 6.9, 0.3), 0.5)
	for i = 0, 6 do
		local long = 10.6 + i * 5 % 7 * 0.53
		box(
			{ c = if i % 2 == 0 then rgb(58, 40, 30) else rgb(49, 33, 25) },
			v3(3.3, long, 0.5),
			cloth * cfn(-9.3 + i * 3.1, 6.7 - long / 2, i % 2 * 0.3) * ang(0, rad(i % 2 * 12 - 6), 0)
		)
	end
	local badge = cloth * cfn(0, 0.4, 1)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.3
		if i ~= 0 and i ~= 1 then
			rod(DOUGH, badge * v3(math.cos(a) * 3.6, math.sin(a) * 3.6, -0.6), badge * v3(math.cos(a) * 3.6, math.sin(a) * 3.6, 0.5), 1)
		end
	end
	rod(DOUGH, badge * v3(-0.2, -0.2, -0.6), badge * v3(-0.2, -0.2, 0.6), 3.5)
	for _, s in { -1, 1 } do
		ball(DOUGH_DARK, v3(1.8, 2.1, 0.6), badge * cfn(s * 1.4 - 0.2, 0.4, 0.7) * ang(0, 0, rad(s * 16)))
	end
	box(DOUGH_DARK, v3(2.8, 0.55, 0.5), badge * cfn(-0.2, -1.8, 0.7))
	rod(GUN, v3(60, 80, -4), v3(60, 86, -4), 8.8)
	box(OLIVE, v3(13, 8, 12), v3(60, 90, -5))
	barrel(cfn(60, 90, -2) * ang(rad(-6), rad(-24), 0), 1.7, 22)
	ball(RED_LENS, Vector3.one * 3.2, v3(55.4, 93, 1.6))
	-- the wall between them
	crate(cfn(-36.4, 0, -1) * ang(0, rad(2), 0), 20, 30, 13, 0.88)
	crate(cfn(35.4, 0, -1) * ang(0, rad(-3), 0), 17, 24, 13, 1, "GLUE")
	box(GUN, v3(18, 11, 12), v3(35.4, 29.4, -1))
	box(PLATE, v3(13, 20, 0.9), cfn(-35, 10, 8.4) * ang(rad(-12), 0, rad(-5)))
	box(RUST, v3(11, 15, 0.9), cfn(31, 8, 8.6) * ang(rad(-16), 0, rad(6)))
	slit(cfn(-38, 24, 6.4), 10)
	slit(cfn(35.6, 30, 5.4), 9)
	sacks(v3(-46, 30, 2), v3(-26, 30, 2), 2)
	-- the gatehouse: two steel piers, a lintel cut from a biscuit tin, the door with a furnace behind bars
	for _, s in { -1, 1 } do
		box(GUN, v3(9, 52, 17), v3(s * 19, 26, 0))
		box(RUST, v3(10, 3, 18), v3(s * 19, 1.5, 0))
		box(GUN_DARK, v3(1.6, 47, 1), v3(s * 15.4, 26.5, 9)) -- dull: bright tin glares in the floodlight
		for i = 0, 3 do
			ball(TIN, Vector3.one * 1.6, v3(s * 21.4, 8 + i * 12, 8.8))
		end
		rod({ c = rgb(255, 96, 64), m = M.Neon }, v3(s * 19, 46, 8.4), v3(s * 19, 49.4, 8.4), 1.9)
	end
	words(box(GUN_DARK, v3(49, 14, 19), v3(0, 59, 0)), "FORT CRUMBS", rgb(240, 224, 186), 0.84, 0.62)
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
				{ Range = 44, Brightness = 1, Angle = 60, Color = rgb(255, 196, 128), Shadows = true }
			),
			Living.lamp(
				model,
				origin * cfn(-6, 4, 4),
				"PointLight",
				{ Range = 16, Brightness = 1, Color = rgb(255, 120, 60), Shadows = false }
			),
			Living.lamp( -- on your face
				model,
				origin * CFrame.lookAt(v3(9.6, 7.4, 4), v3(3.4, 3.6, -3.4)),
				"SpotLight",
				{ Range = 24, Brightness = 0.3, Angle = 44, Color = rgb(255, 214, 164), Shadows = false }
			),
		},
		street = {
			Living.lamp(
				model,
				out.cf * cfn(-44, 36, 18),
				"PointLight",
				{ Range = 50, Brightness = 2.6, Color = rgb(255, 200, 130), Shadows = false }
			),
			Living.lamp(
				model,
				out.cf * cfn(-23, 24, -8),
				"PointLight",
				{ Range = 34, Brightness = 2.4, Color = rgb(255, 200, 126), Shadows = false }
			),
			Living.lamp(
				model,
				out.cf * cfn(23, 20, -12),
				"PointLight",
				{ Range = 26, Brightness = 1.6, Color = rgb(255, 176, 104), Shadows = false }
			),
			Living.lamp(
				model,
				out.cf * CFrame.lookAt(v3(0, 34, 22), v3(0, 38, 0)),
				"SpotLight",
				{ Range = 40, Brightness = 3, Angle = 100, Color = rgb(255, 210, 150), Shadows = false }
			),
		},
		fort = { -- floodlights on the floor, warm; one cold lamp behind, so that the outline stands out
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(0, 5, 26), v3(0, 19, -5)),
				"SpotLight",
				{ Range = 60, Brightness = 5, Angle = 60, Color = rgb(255, 206, 144), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(-17, 1.4, 17), v3(-24, 16, -7)),
				"SpotLight",
				{ Range = 52, Brightness = 5, Angle = 68, Color = rgb(255, 176, 96), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(17, 1.4, 17), v3(24, 22, -7)),
				"SpotLight",
				{ Range = 60, Brightness = 6, Angle = 84, Color = rgb(255, 176, 96), Shadows = false }
			),
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(2, 5, -34), v3(0, 34, -47)),
				"SpotLight",
				{ Range = 60, Brightness = 5, Angle = 130, Color = rgb(96, 128, 220), Shadows = false }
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
		speech = { -- from below, like a candle under his chin
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(-2, ROOF + 0.4, 3.4), v3(0, ROOF + 6, -5.6)),
				"SpotLight",
				{ Range = 20, Brightness = 0.8, Angle = 80, Color = rgb(255, 140, 62), Shadows = true }
			),
		},
		peek = { -- the fort's light falls on them
			Living.lamp(
				model,
				inside.cf * CFrame.lookAt(v3(13.6, 10.4, 30), v3(17.4, 5, 45.4)),
				"SpotLight",
				{ Range = 30, Brightness = 0.5, Angle = 60, Color = rgb(255, 206, 150), Shadows = false }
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

	local minis: { Cast.Mini } = {}
	for i = 1, 3 do
		minis[i] = Cast.mini(model, crew[i], i, S)
	end
	local you = minis[1]
	local crumbs = Cast.general(model, 1.5)
	-- a tin orderly winds every plane
	local planes, orderlies = {}, {}
	for i = 1, 4 do
		planes[i] = Props.plane(model, ({ "comet", "dart", "mallard", "dart" })[i], Props.look(Props.THEIRS))
	end
	for i = 1, 2 do
		orderlies[i] = Cast.mini(model, nil, i + 1, 1.05)
	end
	local flyers = {}
	for i = 1, 3 do
		flyers[i] = Props.plane(model, ({ "sprout", "bumble", "loop" })[i], Props.look(Props.OURS), crew[i])
	end
	-- the peeping place: a gap between two cartons. They are not in the picture before
	local hide, hq = Pen.group(model, "Cartons")
	for i, b in { { 9, 40.4, 8, 10, -7 }, { 26.2, 40.6, 9, 9, 9 } } do
		local k = hq.at(cfn(b[1], b[4] / 2, b[2]) * ang(0, rad(b[5]), 0))
		k.block(BOX[i], v3(b[3], b[4], 7), ZERO)
		k.block(TAPE, v3(1.3, b[4] + 0.06, 7.06), ZERO)
	end
	local smoke = Props.puffs(model, 10, { rgb(90, 86, 92), rgb(120, 116, 120), rgb(70, 68, 76) }, 5)
	local smoke2 = Props.puffs(model, 10, { rgb(90, 86, 92), rgb(120, 116, 120), rgb(70, 68, 76) }, 6)

	local function draw(T: number)
		-- the lamps of one shot: his face when he speaks, and your faces between the cartons
		lamps.speech[1]:SetAttribute("Now", if T >= 13 and T < 16.6 then 2 else 0.8)
		lamps.squad[1]:SetAttribute("Now", if T >= 16.6 then 0.6 else 3)
		if T > 14 then
			hide.place(inside.cf)
		else
			hide.show(false)
		end
		-- the wreck still smokes
		smoke((origin * v3(-3.4, 3.6, -2.6)), T % 1.3, 2.4)
		smoke2((origin * v3(-3, 3.8, -2.4)), (T + 0.65) % 1.3, 2)
		if T < 5.9 then
			local near = ease(T, 0.2, 1.4)
			local base = origin * cfn(v3(3.6, 0.05, -3.4)) * ang(0, rad(188), 0)
			you.helmet(1)
			you.pose(base, {
				drop = 0.62 * near,
				lean = v3(-26 * near, 0, 0),
				head = v3(-14 * near + 34 * ease(T, 1.5, 2), mix(0, 20, ease(T, 1.5, 2)), 0),
				legL = v3(96 * near, 0, 10),
				kneeL = 104 * near,
				legR = v3(12 * near, 0, 8),
				kneeR = 96 * near,
				armL = v3(42 * near, 0, 6),
				elbowL = 40,
				armR = v3(62 * near, 0, 4),
				elbowR = 24,
			})
			for i = 2, 3 do
				local mate = minis[i]
				mate.helmet(1)
				mate.pose(
					origin * cfn(if i == 2 then v3(-2.8, 0.05, -9) else v3(7.6, 0.05, -5.4)) * ang(0, rad(if i == 2 then 196 else 150), 0),
					{
						lean = v3(-8, 0, 0),
						head = v3(-18, breath(T, i) * 6, 0),
						armL = v3(if i == 2 then 40 else 14, 0, 12),
						armR = v3(16, 0, 14),
						elbowL = if i == 2 then 100 else 60,
						elbowR = 70,
						legL = v3(5, 0, 5),
						legR = v3(-5, 0, 5),
					}
				)
			end
		elseif T > 15.8 then
			for i, mini in minis do
				mini.helmet(1)
				local up = ease(T, 16.7 + i * 0.12, 17.1 + i * 0.12) * (1 - ease(T, 19.2, 19.6) * 0.5)
				local spot = ({ v3(17.4, 0, 45.4), v3(20.8, 0, 47), v3(13.8, 0, 47.6) })[i]
				mini.pose(inside.cf * cfn(spot - v3(0, 0, 0)) * ang(0, rad(({ 14, 4, 24 })[i]), 0), {
					drop = mix(1.1, 0.12, up),
					lean = v3(-14, 0, 0),
					head = v3(8, mix(-20, 8, ease(T, 18, 18.6)) * (if i == 1 then 1 else -0.5), breath(T, i) * 3),
					legL = v3(mix(74, 20, up), 0, 8),
					kneeL = mix(120, 26, up),
					legR = v3(mix(60, 4, up), 0, 8),
					kneeR = mix(120, 26, up),
					armL = v3(70, 0, 10),
					elbowL = 50,
					armR = v3(60, 0, 10),
					elbowR = 60,
				})
			end
		end
		-- over the roofs to the shop
		for i, plane in flyers do
			if T < 5.6 or T > 9.6 then
				plane.group.show(false)
			else
				local s = T - 5.8 - (i - 1) * 0.35
				local at = v3(-20 + (i - 1) * 13 + s * 5, 12 + i * 3 + s * 4.4, 62 - s * 17)
				plane.place(out.cf * cfn(at) * ang(0, rad(-14), 0) * ang(rad(13), 0, rad(-10 + math.sin(T * 2 + i) * 6)))
			end
			plane.spin(T + i)
		end
		-- the squadron on its runway, being wound up
		for i, plane in planes do
			plane.place(inside.cf * cfn(PARK[i], 2.6, 16 + i % 2) * ang(0, rad(180 + PARK[i] * 0.9), 0) * ang(rad(6), 0, 0))
			plane.spin(if i == 4 then T else 0)
		end
		for i, mini in orderlies do
			local wind = math.sin(T * 9 + i)
			mini.pose(inside.cf * cfn(PARK[i + 1] * 0.98, 0.1, 21.6) * ang(0, rad(PARK[i + 1] * 0.9), 0), {
				lean = v3(-14 + wind * 6, 0, 0),
				armL = v3(80 + wind * 24, 0, 6),
				armR = v3(80 - wind * 24, 0, 6),
				elbowL = 30,
				elbowR = 30,
				legL = v3(12, 0, 6),
				legR = v3(-12, 0, 6),
			})
		end
		-- the General over his army
		local loud = T > 13.3 and T < 15.6
		local point = ease(T, 14.6, 14.9) * (1 - ease(T, 16.2, 16.6))
		local jab = math.max(0, math.sin(T * 11)) * 8
		crumbs.talk(if loud or (T > 9.8 and T < 11.6) then math.max(0, math.sin(T * 15)) * 0.16 else 0)
		crumbs.pose(inside.cf * cfn(0, ROOF, -5.6) * ang(0, math.pi, 0), {
			lean = v3(3 - (if loud then 6 else 0), math.sin(T * 0.8) * 8, 0),
			head = v3(-10 + (if loud then 6 else 0), mix(18, -8, ease(T, 13.2, 14)), 0),
			armR = v3(mix(18, 52, point) + point * jab, 0, mix(10, 34, point)), -- a wagging finger, never a straight arm
			elbowR = mix(80, 98, point) - point * jab,
			armL = v3(-26, 0, 12),
			elbowL = 70,
			legL = v3(3, 0, 5),
			legR = v3(-3, 0, 5),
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
			crumbs = mini(crumbs),
			receipt = function()
				return origin * cfn(3.4, 0.2, 1.6), 5
			end,
			fort = function()
				return inside.cf * cfn(0, 18, -8), 26
			end,
			plane = function()
				return flyers[1].group.cf, 6
			end,
		},
	}
end

return Shop
