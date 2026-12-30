--!strict
-- The set of "The Ambush" and of the ending: a little table pushed over the arm of the sofa, with what a squadron needs for a quiet evening.
-- Its top is y = 0; -z is the window, +x the sofa, -x the mantelpiece. It stands in the real living room when the house is there; when
-- another map stands, the same corner is built round it, far away, with the window, the sofa and the mantel in the same places.
--   Living.AT             where the table's middle is in the house
--   Living.build(parent, origin, real, chipped?) -> Set    chipped: the cup, after the attack
local Fx = require(script.Parent.Fx)
local Pen = require(script.Parent.Pen)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local X, Y, Z, ZERO = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis, Vector3.zero
local L = Pen.L
local M = Enum.Material

export type Set = {
	model: Instance,
	lamps: { [string]: { Light } },
	acts: { [string]: (number, any, number) -> () }, -- (seconds since it began, below 0 before, its data, the scene's clock)
	groups: { [string]: Pen.Group },
	hide: { string }?, -- parts of the real room that would be in the way
}

local Living = {}
Living.AT = CFrame.new(281, 44.6, 23) * CFrame.Angles(0, math.pi, 0)

local WIN = { x0 = -63, x1 = 45, y0 = -6.6, y1 = 63.4, z = -99 }
local FLOOR, TOP = -44.6, 75.4

local function lamp(parent: Instance, cf: CFrame, class: string, props: { [string]: any }): Light
	local mount: Part = Instance.new("Part")
	mount.Name = "Lamp"
	mount.Anchored, mount.CanCollide, mount.CanQuery, mount.CanTouch, mount.CastShadow = true, false, false, false, false
	mount.Size, mount.Transparency, mount.CFrame = v3(0.2, 0.2, 0.2), 1, cf
	local light: any = (Instance :: any).new(class)
	for key, value in props do
		light[key] = value
	end
	light:SetAttribute("Base", props.Brightness)
	light.Parent = mount
	mount.Parent = parent
	return light
end
Living.lamp = lamp

-- These lamps only now: in other shots nobody sees what they light (Films.light)
function Living.only(lamps: { Light }, on: boolean)
	for _, one in lamps do
		if one:GetAttribute("On") ~= on then
			one:SetAttribute("On", on)
		end
	end
end

-- A sheet of sky: one smooth gradient, `colors` from the top down
local function sky(parent: Instance, cf: CFrame, size: Vector3, colors: { Color3 }): BasePart
	local part = Instance.new("Part")
	part.Name = "Sky"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = M.Neon
	part.Color = colors[math.ceil(#colors / 2)]
	part.Size, part.CFrame = size, cf
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(16, 512)
	local sheet = Instance.new("Frame")
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BorderSizePixel = 0
	sheet.BackgroundColor3 = Color3.new(1, 1, 1)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	local keys = {}
	for i, c in colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	shade.Color = ColorSequence.new(keys)
	shade.Parent = sheet
	sheet.Parent = gui
	gui.Parent = part
	part.Parent = parent
	return part
end
Living.sky = sky

-- Sky all the way round and above: wherever a shot looks, and however wide the screen is, it never sees the day of the real world outside
function Living.around(parent: Instance, middle: CFrame, size: Vector3, colors: { Color3 })
	for i = 0, 3 do
		local wide, deep = if i % 2 == 0 then size.X else size.Z, if i % 2 == 0 then size.Z else size.X
		sky(parent, middle * CFrame.Angles(0, i * math.pi / 2, 0) * cfn(0, 0, -deep / 2), v3(wide + 4, size.Y, 2), colors)
	end
	sky(parent, middle * cfn(0, size.Y / 2, 0) * CFrame.Angles(math.pi / 2, 0, 0), v3(size.X + 4, size.Z + 4, 2), { colors[1], colors[1] })
end

-- Light you can see: a wide faint beam between two points
local function shaft(parent: Instance, a: CFrame, b: CFrame, wide: number, grow: number, color: Color3, clear: number): Beam
	local mount = Instance.new("Part")
	mount.Name = "Shaft"
	mount.Anchored, mount.CanCollide, mount.CanQuery, mount.CanTouch, mount.CastShadow = true, false, false, false, false
	mount.Size, mount.Transparency, mount.CFrame = v3(0.2, 0.2, 0.2), 1, a
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	to.CFrame = a:Inverse() * b
	from.Parent, to.Parent = mount, mount
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = from, to
	beam.FaceCamera, beam.Segments = true, 1
	beam.Width0, beam.Width1 = wide, wide * grow
	beam.Color = ColorSequence.new(color)
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, clear),
		NumberSequenceKeypoint.new(0.6, clear + (1 - clear) * 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Parent = mount
	mount.Parent = parent
	return beam
end
Living.shaft = shaft

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- The corner of the room, when the house is not there -----------------------------------------------------------------

local function corner(p: Pen.Pen)
	local green: Pen.Look = { c = rgb(74, 94, 80), m = M.Plaster }
	local trim: Pen.Look = { c = rgb(60, 80, 68), m = M.Wood }
	local white: Pen.Look = { c = rgb(214, 208, 194) }
	local black: Pen.Look = { c = rgb(60, 62, 60) }
	local leather: Pen.Look = { c = rgb(142, 78, 44), m = M.Leather, r = 0.05 }
	local dark: Pen.Look = { c = rgb(84, 46, 30), m = M.Leather }
	local z = WIN.z
	for i = 0, 17 do
		p.block(
			{ c = L.walnut.c:Lerp(rgb(140, 92, 60), (i * 7 % 5) / 7), m = M.Wood, r = 0.06 },
			v3(330, 1, 11.8),
			v3(56, FLOOR - 0.5, z + 6 + i * 12)
		)
	end
	local function wall(x0: number, x1: number, y0: number, y1: number)
		p.block(green, v3(x1 - x0, y1 - y0, 3), v3((x0 + x1) / 2, (y0 + y1) / 2, z - 1.5))
	end
	wall(-104, WIN.x0, FLOOR, TOP)
	wall(WIN.x1, 218, FLOOR, TOP)
	wall(WIN.x0, WIN.x1, FLOOR, WIN.y0)
	wall(WIN.x0, WIN.x1, WIN.y1, TOP)
	p.block(white, v3(330, 2, 220), v3(56, TOP + 1, 6))
	p.block(green, v3(3, 124, 220), v3(-104.5, 16, 6))
	p.block(green, v3(3, 124, 220), v3(219, 16, 6))
	p.block(green, v3(330, 124, 3), v3(56, 16, 118))
	p.block(trim, v3(326, 28, 16), v3(56, FLOOR + 14, z + 8))
	p.block(L.oak, v3(326, 1.8, 18), v3(56, FLOOR + 29, z + 9))
	local w, h = WIN.x1 - WIN.x0, WIN.y1 - WIN.y0
	local cx, cy = (WIN.x0 + WIN.x1) / 2, (WIN.y0 + WIN.y1) / 2
	for _, x in { WIN.x0, cx, WIN.x1 } do
		p.block(black, v3(3.2, h, 4), v3(x, cy, z))
	end
	for i, y in { WIN.y0, WIN.y0 + h * 0.3, WIN.y0 + h * 0.62, WIN.y1 } do
		p.block(black, v3(w, if i % 2 == 1 then 2.6 else 1, 3), v3(cx, y, z))
	end
	for i = 1, 5 do
		p.block(black, v3(0.9, h, 2), v3(WIN.x0 + i * w / 6, cy, z))
	end
	p.block(white, v3(w + 10, 4, 3), v3(cx, WIN.y1 + 3, z + 1))
	-- the sofa: its near arm goes under the table
	if not p.sculpt("seats", "sofa", cfn(57, FLOOR, -9) * ang(0, math.pi, 0)) then
		p.block(leather, v3(7.4, 22, 34), v3(5, -13, -9))
		p.drum(leather, v3(5, -5.8, -9), Z, 9.2, 35)
		p.block(leather, v3(112, 26, 9), v3(57, -14, -21))
		p.drum(leather, v3(57, 0.6, -22), X, 10, 110)
		for i = 0, 2 do
			p.block(leather, v3(30.6, 13, 26), v3(25 + i * 31, -19, -4))
			p.ball(leather, v3(30.6, 4, 24), v3(25 + i * 31, -12.4, -4))
			for k = 0, 3 do
				p.ball(dark, v3(1.5, 1.5, 0.8), v3(14 + i * 31 + k * 7.6, -9 + k % 2 * 5, -16.6))
			end
		end
	end
	-- the mantel
	local b = p.at(cfn(-57, 0, 23) * ang(0, rad(90), 0)) -- +z comes out of the breast
	b.block(green, v3(80, 124, 40), v3(0, 16, -20))
	local marble = b.sculpt("living", "hearth", v3(0, FLOOR, -46))
	if not marble then
		b.block(L.marble, v3(77, 1.6, 17), v3(0, 1.6, 3))
		b.block(L.marble, v3(74, 1.4, 14), v3(0, 0.1, 2))
		b.block(L.marble, v3(66, 4, 4), v3(0, -2.6, 2))
	end
	for _, s in { -1, 1 } do
		if not marble then
			b.block(L.marble, v3(9, 39, 3.4), v3(s * 28.5, -23, 1.7))
		end
		b.drum(L.brass, v3(s * 11, 3, 4), Y, 5, 0.8)
		b.rod(L.brass, v3(s * 11, 3, 4), v3(s * 11, 8, 4), 1)
		b.drum(L.ivory, v3(s * 11, 11, 4), Y, 1.8, 7)
		b.ball(L.flame, v3(0.9, 2.4, 0.9), v3(s * 11, 16, 4))
	end
	b.block(L.brass, v3(44, 18, 1.2), v3(0, 21.4, 0.8))
	b.block({ c = rgb(150, 172, 164) }, v3(40, 14, 1.4), v3(0, 21.4, 0.9))
	b.ball({ c = rgb(52, 82, 108) }, v3(22, 6, 1), v3(-1, 21.4, 1.6))
	b.tri({ c = rgb(52, 82, 108) }, v3(9, 21.4, 1.6), v3(15, 21.4, 1.6), v3(15, 26, 1.6), 0.6)
	b.tri({ c = rgb(52, 82, 108) }, v3(9, 21.4, 1.6), v3(15, 21.4, 1.6), v3(15, 17, 1.6), 0.6)
end

-- Evening behind the glass: it hides the garden's blue noon
-- { how far down the sheet, before, when they come, while they are here }: at last all that is left of the day is a line of ember behind the houses
type Tone = { any }
local TONES: { Tone } = {
	{ 0, rgb(70, 78, 124), rgb(7, 10, 16), rgb(5, 7, 12) },
	{ 0.2, rgb(142, 112, 142), rgb(9, 13, 20), rgb(7, 10, 16) },
	{ 0.38, rgb(222, 138, 112), rgb(18, 22, 32), rgb(9, 13, 20) },
	{ 0.47, rgb(240, 160, 104), rgb(66, 36, 40), rgb(13, 16, 24) },
	{ 0.53, rgb(250, 174, 100), rgb(140, 58, 38), rgb(24, 20, 27) },
	{ 0.578, rgb(255, 188, 104), rgb(226, 102, 42), rgb(56, 26, 27) },
	{ 0.6, rgb(255, 196, 110), rgb(250, 146, 64), rgb(226, 92, 34) },
	{ 0.63, rgb(255, 202, 118), rgb(255, 158, 70), rgb(160, 56, 28) },
	{ 1, rgb(226, 156, 104), rgb(30, 20, 22), rgb(20, 14, 18) },
}
local function evening(parent: Instance, p: Pen.Pen, real: boolean): (number) -> ()
	-- in the real garden just before its far wall: the same sky and the same roofs, a little smaller
	local k0 = if real then 0.774 else 1
	local far = -420 * k0
	local sheet = sky(parent, p.cf * cfn(-30, 150 * k0, far), v3(1700, 900, 2 / k0) * k0, { TONES[1][2], TONES[3][2], TONES[9][2] })
	local dir = v3(-0.158, 0.394, -0.905)
	local sun = p.drum({ c = rgb(255, 242, 206), m = M.Neon }, dir * ((-far - 14) / 0.905), Z, 58 * k0, 1)
	sun.CastShadow = false
	local shade2 = sheet:FindFirstChildWhichIsA("UIGradient", true) :: UIGradient
	local high = sun.CFrame
	local shown = -1
	local function dark(k: number)
		if math.abs(k - shown) < 0.004 then
			return
		end
		shown = k
		local keys = {}
		for i, tone in TONES do
			local c: Color3 = if k <= 1 then (tone[2] :: Color3):Lerp(tone[3], k) else (tone[3] :: Color3):Lerp(tone[4], k - 1)
			keys[i] = ColorSequenceKeypoint.new(tone[1], c)
		end
		shade2.Color = ColorSequence.new(keys)
		sheet.Color = (TONES[4][2] :: Color3):Lerp(TONES[4][3], math.min(k, 1))
		-- it goes down behind the houses while nobody looks
		sun.Color = rgb(255, 242, 206):Lerp(rgb(226, 74, 26), math.min(k * 2, 1))
		sun.CFrame = p.cf * cfn(0, -k * 300 * k0, 0) * p.cf:Inverse() * high
		sun.Transparency = if k > 0.75 then 1 else 0
	end
	dark(0)
	local shade: Pen.Look = { c = rgb(112, 74, 74) }
	local near: Pen.Look = { c = rgb(62, 46, 48) }
	for i = -6, 6 do
		local h, x = 40 + (i * 31 % 23), i * 52 - 20
		p.block(shade, v3(52, h * 2, 4) * k0, v3(x, -50, -390 + i % 3 * 4) * k0).CastShadow = false
		for _, s in { -1, 1 } do
			p.tri(shade, v3(x, h - 50, -390) * k0, v3(x + s * 30, h - 50, -390) * k0, v3(x, h - 26, -390) * k0, 4).CastShadow = false
		end
	end
	for i, spot in if real then {} else { v3(-120, -10, -240), v3(-92, 8, -252), v3(-146, 16, -246), v3(70, -16, -230), v3(98, 4, -240) } do
		p.ball(near, v3(48, 60 - i * 3, 30) * k0, spot * k0).CastShadow = false
	end
	return dark
end

-- Things on the table -----------------------------------------------------------------------------------------------

local function radio(p: Pen.Pen): Pen.Pen
	local r = p.at(cfn(18.5, 0, -11.5) * ang(0, rad(-24), 0) * cfn(0, 0, 0))
	if r.sculpt("table", "radio") then
		return r
	end
	r.block(L.mahogany, v3(13, 8.4, 5), v3(0, 4.8, 0))
	r.drum(L.mahogany, v3(0, 8.8, 0), Z, 13, 5)
	r.drum({ c = rgb(76, 38, 28), m = M.Wood, r = 0.1 }, v3(0, 8.8, 0), Z, 13.5, 4)
	r.block({ c = rgb(168, 130, 80), m = M.Carpet }, v3(6.6, 6.4, 0.2), v3(-2.2, 7.4, 2.5))
	for i = 0, 3 do
		r.block(L.mahogany, v3(0.36, 6.6, 0.4), v3(-4.6 + i * 1.6, 7.4, 2.6))
	end
	for i = 0, 1 do
		r.drum(L.brass, v3(-3.4 + i * 3.2, 2.2, 2.7), Z, 1.7, 0.7)
		r.drum(L.ivory, v3(-3.4 + i * 3.2, 2.2, 3.0), Z, 1.1, 0.5)
	end
	r.block(L.brass, v3(4.2, 4.2, 0.3), v3(3.9, 7.2, 2.45))
	r.block(L.brass, v3(12.4, 0.4, 0.2), v3(0, 3.6, 2.5))
	for _, s in { -1, 1 } do
		r.ball(L.ink, v3(1.4, 0.9, 1.4), v3(s * 5, 0.3, 0))
	end
	return r
end

local CUP = v3(3, 0, -3.4)
local CANDLE = v3(-17, 0, -11.6)
local BOOKS = v3(-22, 0, 4)

local function clutter(p: Pen.Pen)
	local rng = Random.new(7)
	-- the table: polished oak, a shelf of a foot down the outside of the sofa
	for i = 0, 4 do
		p.block(
			{ c = rgb(150, 94, 54):Lerp(rgb(112, 66, 40), rng:NextNumber()), m = M.Wood, r = 0.1 },
			v3(55, 2, 7.45),
			v3(0, -1, -12.8 + i * 7.5)
		)
	end
	for _, s in { -1, 1 } do
		p.block(L.walnut, v3(57, 2.4, 1.4), v3(0, -1.1, 2.2 + s * 19.4))
		p.block(L.walnut, v3(1.4, 2.4, 40), v3(s * 28, -1.1, 2.2))
		p.block(L.walnut, v3(3, FLOOR * -1 - 2, 3), v3(-26, FLOOR / 2 - 1, 2.2 + s * 16))
	end
	p.block(L.walnut, v3(3, 3, 30), v3(-26, FLOOR + 3, 2.2))
	-- a runway of blue sugar paper between two school rulers
	p.block({ c = rgb(44, 52, 82) }, v3(52, 0.1, 10.6), v3(0, 0.05, 12.2))
	for i = 0, 6 do
		p.block(L.white, v3(3.6, 0.05, 0.5), v3(22 - i * 7.4, 0.12, 12.2))
	end
	p.block(L.pine, v3(52, 0.26, 1.7), v3(0, 0.13, 6.2))
	for i = 0, 17 do
		p.block(L.ink, v3(0.14, 0.04, if i % 3 == 0 then 1.1 else 0.6), v3(-25.5 + i * 3, 0.27, 5.8))
	end
	-- a pile of books
	if not p.sculpt("table", "books", BOOKS) then
		local tall = 0
		for i, spec in
			{
				{ 13, 3.2, 10, rgb(104, 36, 32) },
				{ 12, 2.6, 9.4, rgb(44, 66, 60) },
				{ 11, 3.2, 9, rgb(158, 118, 58) },
				{ 10, 2.4, 8.4, rgb(38, 48, 84) },
			}
		do
			local b = p.at(cfn(BOOKS + Y * tall) * ang(0, rad(({ 4, -7, 8, -3 })[i]), 0))
			local w, h, d = spec[1] :: number, spec[2] :: number, spec[3] :: number
			local cover: Pen.Look = { c = spec[4] :: Color3, m = M.Leather, r = 0.04 }
			b.block(cover, v3(w, 0.36, d), v3(0, 0.18, 0))
			b.block(cover, v3(w, 0.36, d), v3(0, h - 0.18, 0))
			b.block(cover, v3(w, h, 0.5), v3(0, h / 2, d / 2))
			b.block({ c = rgb(220, 204, 170) }, v3(w - 0.7, h - 0.7, d - 0.7), v3(0, h / 2, -0.2))
			for _, x in { -0.34, 0.34 } do
				b.block(L.brassDark, v3(0.4, h + 0.06, 0.6), v3(x * w, h / 2, d / 2))
			end
			b.block(L.brassDark, v3(w * 0.36, h * 0.3, 0.6), v3(0, h * 0.5, d / 2))
			tall += h
		end
	end
	-- sugar, a pencil, the evening paper
	local sugar: Pen.Look = { c = rgb(242, 236, 224), m = M.Sand }
	for _, s in { v3(8.8, 1.1, -7), v3(8.4, 3.3, -6.4), v3(11.4, 1.1, -5.4), v3(9.4, 1.1, -10), v3(12.4, 1.1, -8.4) } do
		local cf = cfn(s) * ang(0, rad(s.X * 37), 0)
		if not p.sculpt("table", "sugar", cf) then
			p.block(sugar, v3(2.2, 2.2, 2.2), cf)
		end
	end
	local pencil = p.at(cfn(2, 0.6, -14) * ang(0, rad(4), 0))
	if not pencil.sculpt("table", "pencil") then
		pencil.rod({ c = rgb(206, 158, 40), r = 0.1 }, v3(-9, 0, 0), v3(8, 0, 0), 1.1)
		pencil.rod(L.pine, v3(8, 0, 0), v3(9.4, 0, 0), 0.8)
		pencil.rod(L.ink, v3(9.4, 0, 0), v3(10, 0, 0), 0.36)
		pencil.rod(L.brassDark, v3(-10.2, 0, 0), v3(-9, 0, 0), 1.16)
		pencil.rod({ c = rgb(190, 98, 92) }, v3(-11.4, 0, 0), v3(-10.2, 0, 0), 1.1)
	end
	local news = p.at(cfn(19, 0.06, -1.6) * ang(0, rad(-16), 0))
	if not news.sculpt("table", "news") then
		news.block({ c = rgb(222, 210, 180) }, v3(14, 0.1, 10), ZERO)
		for i = 0, 5 do
			news.block({ c = rgb(110, 100, 88) }, v3(5.6, 0.03, 0.3), v3(-3.3, 0.07, -3.6 + i * 1.2))
			news.block({ c = rgb(110, 100, 88) }, v3(5.6, 0.03, 0.3), v3(3.3, 0.07, -2.4 + i * 1.2))
		end
	end
	-- a deck chair made of two matches and a stamp-sized strip of linen
	local d = p.at(cfn(19.2, 0, -2.2) * ang(0, rad(38), 0))
	if d.sculpt("keepsake", "deckchair") then
		return
	end
	for _, s in { -1, 1 } do
		d.rod(L.pine, v3(s * 1.5, 0.1, -2.4), v3(s * 1.5, 4.4, 2.6), 0.26)
		d.rod(L.pine, v3(s * 1.7, 0.1, 2), v3(s * 1.7, 2.6, -1.2), 0.26)
		d.ball(L.redDark, v3(0.5, 0.5, 0.6), v3(s * 1.5, 4.5, 2.7))
	end
	for i = 0, 6 do
		local k = i / 6
		d.block(
			{ c = if i % 2 == 0 then rgb(182, 56, 44) else rgb(232, 218, 188) },
			v3(2.8, 0.12, 0.92),
			cfn(0, 1.0 + 3.1 * k - math.sin(k * math.pi) * 0.7, -1.7 + 4 * k) * ang(rad(-38 + 10 * (0.5 - k)), 0, 0)
		)
	end
	d.drum(L.cork, v3(-3.4, 0.9, -1.2), Y, 1.8, 1.8) -- a cork, with a thimble of cocoa on it
	d.drum(L.steel, v3(-3.4, 2.3, -1.2), Y, 1.1, 1)
end

local function cup(parent: Instance, origin: CFrame, chipped: boolean?): Pen.Group
	local body, q = Pen.group(parent, "Cup")
	local rim: Pen.Look = { c = rgb(176, 124, 48), r = 0.05 } -- paint, not metal: the sun stands right behind it
	if not q.sculpt("table", if chipped then "chipped" else "cup") then
		q.drum(L.china, v3(0, 0.3, 0), Y, 13, 0.4)
		q.drum(L.gold, v3(0, 0.42, 0), Y, 13.1, 0.14)
		q.drum(L.china, v3(0, 0.48, 0), Y, 12.5, 0.14)
		q.drum(L.chinaBlue, v3(0, 0.56, 0), Y, 10.6, 0.06)
		q.drum(L.china, v3(0, 0.6, 0), Y, 9.8, 0.08)
		q.drum(L.china, v3(0, 0.9, 0), Y, 5.6, 0.8)
		local wall: Pen.Look, band: Pen.Look = table.clone(L.china), table.clone(L.chinaBlue)
		wall.sharp, band.sharp, rim.sharp = true, true, true -- rounded staves would show every seam
		local n = 20
		for i = 0, n - 1 do -- the wall: staves, so that it is really hollow
			local turned = ang(0, i / n * math.pi * 2, 0)
			local gone = if not chipped then 0 elseif i == 1 then 1.7 elseif i == 0 or i == 2 then 1.1 elseif i == 3 then 0.5 else 0
			q.block(wall, v3(1.56, 3.7 - gone, 0.34), turned * cfn(0, 4.8 - gone / 2, 4.72) * ang(rad(3), 0, 0))
			if gone == 0 then
				q.block(band, v3(1.60, 0.62, 0.4), turned * cfn(0, 5.7, 4.77) * ang(rad(3), 0, 0))
				q.block(rim, v3(1.61, 0.14, 0.46), turned * cfn(0, 6.66, 4.84))
			else -- a piece is out of the rim: bare clay
				q.block(
					{ c = rgb(150, 124, 98), m = M.Slate },
					v3(1.56, 0.14, 0.36),
					turned * cfn(0, 6.66 - gone, 4.8) * ang(0, 0, rad(i * 14 - 18))
				)
			end
			q.block(wall, v3(1.42, 2.7, 0.34), turned * cfn(0, 2.15, 3.72) * ang(rad(42), 0, 0))
		end
		if chipped then -- and a crack runs down from there
			local down = ang(0, rad(15), 0)
			for i, x in { 0, 0.22, 0.02, 0.3, 0.16 } do
				q.block(
					L.ink,
					v3(0.07, 0.62, 0.08),
					down * cfn(x, 5 - i * 0.5, 4.88 - i * 0.03) * ang(rad(3), 0, rad(if i % 2 == 0 then -24 else 24))
				)
			end
		end
		for i = 0, 6 do
			local a, c = rad(-74 + i * 24), rad(-50 + i * 24)
			q.rod(
				L.china,
				v3(-4.5 - math.cos(a) * 2.6, 4.2 + math.sin(a) * 2, 0),
				v3(-4.5 - math.cos(c) * 2.6, 4.2 + math.sin(c) * 2, 0),
				0.7
			)
		end
	end
	q.drum(L.tea, v3(0, 5.4, 0), Y, 9.3, 0.3)
	q.ball({ c = rgb(214, 134, 72), t = 0.72 }, v3(3.4, 0.05, 1.5), cfn(-1.6, 5.56, -1.8) * ang(0, rad(24), 0)) -- the window in it
	body.place(origin * cfn(CUP))
	return body
end

-- A stump in a brass dish. It burns until they come
local function candle(parent: Instance, p: Pen.Pen): Pen.Group
	local q = p.at(CANDLE)
	if not q.sculpt("keepsake", "candle") then
		q.drum(L.brass, v3(0, 0.3, 0), Y, 7, 0.5)
		q.drum(L.brassDark, v3(0, 0.6, 0), Y, 6.2, 0.3)
		q.drum(L.brass, v3(0, 1.3, 0), Y, 3.6, 1.4)
		local wax: Pen.Look = { c = rgb(214, 196, 158), r = 0.05 }
		q.drum(wax, v3(0, 3.6, 0), Y, 3, 5.2)
		for i, d in { { 0.2, 3 }, { 1.7, 5 }, { 2.9, 2.2 }, { 4.4, 4 } } do
			q.rod(
				wax,
				v3(math.cos(d[1]) * 1.4, 6.2, math.sin(d[1]) * 1.4),
				v3(math.cos(d[1]) * 1.6, 6.2 - d[2] * 0.8, math.sin(d[1]) * 1.6),
				0.5 + i % 2 * 0.14
			)
		end
		q.rod(L.soot, v3(0, 6, 0), v3(0.1, 7, 0), 0.16)
	end
	local flame, f = Pen.group(parent, "Flame")
	f.ball({ c = rgb(255, 150, 52), m = M.Neon, t = 0.2 }, v3(1.1, 2.6, 1.1), v3(0, 1.1, 0))
	f.ball({ c = rgb(255, 224, 150), m = M.Neon }, v3(0.6, 1.5, 0.6), v3(0, 0.8, 0))
	return flame
end

function Living.build(parent: Instance, origin: CFrame, real: boolean, chipped: boolean?): Set
	local model = Instance.new("Model")
	model.Name = "LivingSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	local dark = evening(model, p, real)
	if not real then
		corner(p)
	end
	clutter(p)
	local flame = candle(model, p)
	local r = radio(p)
	local lamps: { [string]: { Light } } = {}
	lamps.dial = {
		lamp(model, r.cf * cfn(3.9, 7.2, 4), "PointLight", { Range = 13, Brightness = 1.6, Color = rgb(255, 190, 104), Shadows = false }),
	}
	lamps.fire = { -- the hearth's glow on whoever stands on the mantel
		lamp(
			model,
			origin * CFrame.lookAt(v3(-40, -9, 8), v3(-52, 10, 2)),
			"SpotLight",
			{ Range = 44, Brightness = 2.4, Angle = 80, Color = rgb(255, 122, 48), Shadows = true }
		),
		lamp(model, origin * cfn(-50, 14, -8), "PointLight", { Range = 22, Brightness = 1.2, Color = rgb(255, 176, 96), Shadows = false }),
	}
	lamps.candle = {
		lamp(
			model,
			origin * cfn(CANDLE + v3(0, 8, 0)),
			"PointLight",
			{ Range = 24, Brightness = 1.3, Color = rgb(255, 172, 88), Shadows = false }
		),
	}
	lamps.sky = {
		lamp(
			model,
			origin * CFrame.lookAt(v3(-8, 46, WIN.z + 40), v3(0, 0, 6)),
			"SpotLight",
			{ Range = 60, Brightness = 2.4, Angle = 110, Color = rgb(255, 190, 130), Shadows = false }
		),
	}
	lamps.fill = {
		lamp(model, origin * cfn(14, 26, 44), "PointLight", { Range = 56, Brightness = 0.8, Color = rgb(158, 164, 206), Shadows = false }),
	}
	lamps.jar = {
		lamp(
			model,
			origin * CFrame.lookAt(v3(6, 9, 26), v3(-9, 4, 8)),
			"SpotLight",
			{ Range = 40, Brightness = 1.6, Angle = 50, Color = rgb(255, 206, 160), Shadows = false }
		),
	}
	lamps.key = {
		lamp(
			model,
			origin * CFrame.lookAt(v3(4, 14, 16), v3(18, 4, -3)),
			"SpotLight",
			{ Range = 36, Brightness = 2.4, Angle = 64, Color = rgb(255, 190, 124), Shadows = true }
		),
	}

	local dial = r.block({ c = rgb(255, 206, 128), m = M.Neon }, v3(3.6, 3.6, 0.3), v3(3.9, 7.2, 2.52))
	r.block(L.ink, v3(0.18, 3.2, 0.1), cfn(3.9, 7.2, 2.74) * ang(0, 0, rad(24)))
	local shafts = {
		shaft(model, origin * cfn(-22, 48, WIN.z + 9), origin * cfn(-10, 0, 16), 12, 1.5, rgb(255, 190, 110), 0.9),
		shaft(model, origin * cfn(-14, 54, WIN.z + 9), origin * cfn(4, 0, 22), 9, 1.8, rgb(255, 204, 130), 0.88),
		shaft(model, origin * cfn(-5, 46, WIN.z + 9), origin * cfn(17, 0, 14), 11, 1.5, rgb(255, 190, 110), 0.91),
	}

	local tea = cup(model, origin, chipped)
	local seat, sq = Pen.group(model, "Sugar") -- the lump Hatch sits on
	if not sq.sculpt("table", "sugar", ang(0, rad(-89), 0)) then
		sq.block({ c = rgb(242, 236, 224), m = M.Sand }, v3(2.2, 2.2, 2.2), ang(0, rad(-89), 0))
	end
	seat.place(origin * cfn(-2.4, 1.1, 4.2))
	local spoon, sp = Pen.group(model, "Spoon")
	if not sp.sculpt("table", "spoon") then
		sp.rod(L.steel, v3(0, 0.6, 0), v3(0, 12.4, 0), 0.4)
		sp.ball(L.steel, v3(2, 3.2, 0.6), v3(0, -0.6, 0))
		sp.ball(L.steel, v3(1, 1.8, 0.5), v3(0, 12.4, 0))
	end
	local rings = {}
	for i = 1, 4 do
		rings[i] = {
			p.drum({ c = rgb(204, 134, 74), t = 1 }, CUP, Y, 1, 0.04),
			p.drum({ c = L.tea.c, m = M.Plaster, t = 1 }, CUP, Y, 1, 0.05),
		}
	end
	-- curtains, half drawn: loose folds on rings, with a gap for the last of the sun
	type Fold = { part: BasePart, k: number }
	local folds: { [number]: { Fold } } = { [-1] = {}, [1] = {} }
	local long = 76
	for _, s in { -1, 1 } do
		for i = 0, 9 do
			local c = if i % 2 == 0 then rgb(172, 122, 70) else rgb(138, 92, 54)
			local wide = if i % 2 == 0 then 6 else 5
			folds[s][i + 1] = { part = p.drum({ c = c }, ZERO, Y, wide, long), k = i / 9 }
		end
	end
	local middle, rail = -15, WIN.y1 + 5
	local function curtains(open: number, fly: number, clock: number, gap: number)
		for _, s in { -1, 1 } do
			local outer = if s < 0 then WIN.x0 - 6 else WIN.x1 + 6
			local inner = middle + s * gap -- what of the window is left open between them
			local to = outer - s * 14
			for i, f in folds[s] do
				local x = outer + (inner + (to - inner) * open - outer) * f.k
				local sway = math.sin(clock * 0.8 + i * 0.7) * 0.5 + fly * (30 + 16 * math.sin(i * 1.9)) * (0.3 + 0.7 * f.k)
				local cf = origin
					* cfn(x, rail, WIN.z + 9 + (if i % 2 == 0 then 1.6 else 0))
					* ang(rad(-sway), 0, rad(s * fly * 20 * f.k))
					* ang(0, 0, rad(90))
				f.part.CFrame = cf * cfn(-long / 2, 0, 0)
			end
		end
	end

	local drops: { { part: BasePart, vel: Vector3, size: number, wait: number, from: Vector3 } } = {}
	local spray = Random.new(11)
	for i = 1, 44 do
		local up = i <= 22
		local size = if up then 2.5 - i * 0.065 else spray:NextNumber(0.4, 1.2)
		local a = spray:NextNumber(0, 6.28)
		local out = if up then spray:NextNumber(1, 8) else spray:NextNumber(5, 20)
		drops[i] = {
			part = p.ball({ c = L.teaDrop.c, r = 0.25, t = 1 }, Vector3.one * size, ZERO),
			vel = v3(math.cos(a) * out, if up then 58 - i * 1.8 else spray:NextNumber(30, 64), math.sin(a) * out),
			size = size,
			wait = if up then i * 0.022 else spray:NextNumber(0, 0.16),
			from = CUP + v3(math.cos(a) * 1.5, 5, math.sin(a) * 1.5),
		}
	end
	local G = 96

	local acts: { [string]: (number, any, number) -> () } = {}
	function acts.curtains(t: number, gap: any, clock: number)
		curtains(
			smooth(t / 0.4),
			if t <= 0 then 0 else math.exp(-t * 0.75) * math.min(t / 0.16, 1) * (0.74 + 0.26 * math.sin(t * 7)),
			clock,
			gap or 15
		)
	end
	function acts.rings(t: number, data: any, clock: number)
		local shake = if t < 0 or t > data.time then 0 else math.min(t / 0.8, 1)
		for i, pair in rings do
			local k = (clock * 1.5 + i / 4) % 1
			local wide = 0.6 + k * 8.2
			pair[1].Size, pair[2].Size = v3(0.03, wide + 0.5, wide + 0.5), v3(0.05, wide, wide)
			pair[1].Transparency = if shake > 0 then 1 - 0.8 * shake * (1 - k) else 1
			pair[2].Transparency = if shake > 0 then 0.1 else 1
			local cf = origin * CFrame.fromMatrix(CUP + v3(0, 5.56 + 0.02 * (4 - math.floor(k * 4)), 0), Y, -X, Z)
			pair[1].CFrame, pair[2].CFrame = cf, cf * cfn(0.008, 0, 0)
		end
		local j = shake * 0.07
		tea.place(
			origin
				* cfn(CUP)
				* cfn(math.sin(clock * 61) * j, math.abs(math.sin(clock * 47)) * j * 0.8, math.cos(clock * 53) * j)
				* ang(0, 0, math.sin(clock * 57) * j * 0.12)
		)
	end
	function acts.spoon(t: number, _data: any, _clock: number)
		-- it leans on the rim; then it flies
		local low, top = CUP + v3(-1.6, 2.4, 1.4), CUP + v3(5, 12.2, -3)
		local up = (top - low).Unit
		local cf = CFrame.fromMatrix(low, up:Cross(Z).Unit, up)
		if t > 0 then
			local s = math.min(t, 1.5)
			cf = cfn(3 + 14 * s, 62 * s - 48 * s * s, 5 * s) * cf * ang(s * 9, 0, s * 4)
			cf = cf.Rotation + v3(cf.X, math.max(cf.Y, 0.6), cf.Z)
		end
		spoon.place(origin * cf)
	end
	function acts.geyser(t: number, _data: any, _clock: number)
		for _, d in drops do
			local s = t - d.wait
			if s <= 0 or s > 1.15 then
				d.part.Transparency = 1
				continue
			end
			local at = d.from + d.vel * s - v3(0, G / 2 * s * s, 0)
			local long1 = math.clamp(1 + math.abs(d.vel.Y - G * s) / 60, 1, 2)
			if at.Y < 0.3 and math.abs(at.X) < 28 and math.abs(at.Z - 2) < 20 then
				at, long1 = v3(at.X, 0.12, at.Z), 0.16
			end
			d.part.Transparency = 0.1
			d.part.Size = v3(d.size / math.sqrt(long1), d.size * long1, d.size / math.sqrt(long1))
			d.part.CFrame = origin * cfn(at)
		end
	end
	function acts.radio(t: number, data: any)
		local on = 1
		if t > 0 then -- the station goes
			on = if t > data.time then 0.12 else if Fx.calm then 1 - 0.88 * t / data.time else 0.55 + 0.45 * math.cos(t * 7.5)
		end
		dial.Color = rgb(96, 60, 34):Lerp(rgb(255, 206, 128), on)
		lamps.dial[1]:SetAttribute("Now", 1.6 * on)
	end
	function acts.dark(k: number, _data: any, clock: number) -- 0 evening, 1 they come, 2 night
		dark(k)
		local burns = math.max(0, 1 - k / 0.7) ^ 0.5 -- it sinks into its wick
		flame.place(
			origin
				* cfn(CANDLE + v3(0, if burns > 0 then 6.6 - 1.6 * (1 - burns) else -900, 0))
				* ang(math.sin(clock * 5) * 0.08, 0, math.sin(clock * 3.7) * 0.1 + k * 0.7)
		)
		lamps.candle[1]:SetAttribute("Now", burns * 1.3 * Fx.flicker(clock, 4))
	end
	function acts.sunlight(_t: number, data: any, clock: number)
		local k = 1 - (data.dark or 0) -- wings cross the sun: the shafts blink
		for _, at in data.cross do
			k *= 1 - (if Fx.calm then 0.3 else 0.6) * math.clamp(1 - math.abs(clock - at) / 0.22, 0, 1)
		end
		for i, beam in shafts do
			beam.Brightness = k * (0.92 + 0.08 * math.sin(clock * 0.6 + i))
		end
	end
	return { model = model, lamps = lamps, acts = acts, groups = { tea = tea, seat = seat }, hide = { "Drape" } }
end

return Living
