--!strict
-- The people of the cutscenes. A mini is a small jointed figure: a real person's own avatar from the hips up with flying trousers and
-- boots under it, or a tin pilot of the house when there is no avatar. Poses are plain angles, so any moment can be drawn.
--   Cast.mini(parent, userId?, kind, scale) -> Mini     kind 1..3: which tin pilot stands in
--   mini.pose(cf, pose)                                  cf = between the feet, -Z is forward
--   mini.helmet(k)                                       0 none, 1 cap on, 2 goggles down (real avatars; tin pilots only drop their goggles)
--   Cast.general(parent, scale) -> Mini                  General Rook, with mini.talk(open) for his jaw and mini.face(name) for his brows
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Avatars = require(script.Parent.Parent.Avatars)
local Pen = require(script.Parent.Pen)
local Figures = require(ReplicatedStorage.Shared.Figures)
local GeneralModel = require(ReplicatedStorage.Shared.GeneralModel)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local L = Pen.L

-- Degrees. Arms and legs: x + swings forward, z + lifts away from the body, y turns about their own length. Knees and elbows: one bend
export type Pose = {
	lean: Vector3?,
	drop: number?, -- hips lower than standing, studs at scale 1
	head: Vector3?,
	armL: Vector3?,
	armR: Vector3?,
	elbowL: number?,
	elbowR: number?,
	legL: Vector3?,
	legR: Vector3?,
	kneeL: number?,
	kneeR: number?,
	grabL: Vector3?, -- the hand goes there (world), as far as the arm reaches
	grabR: Vector3?,
	reach: number?, -- how far it is on its way there, 0..1; left out: there
	swing: number?, -- while grabbing: elbow out to the side, 0..1
}
export type Mini = {
	model: Instance,
	scale: number,
	pose: (CFrame, Pose) -> (),
	place: (CFrame) -> (), -- as the last pose
	show: (boolean) -> (),
	helmet: (number) -> (),
	talk: (number) -> (),
	face: (string) -> (), -- Rook: one of GeneralModel.Faces
	hand: (number) -> CFrame, -- -1 left, 1 right: where it is now
	head: () -> CFrame,
	strap: (number) -> Vector3, -- where a hand takes the goggles, -1 left, 1 right
}
-- A real head, measured (scale 1, from the neck): every avatar has another one, and the helmet is made to fit it
type Skull = { at: Vector3, w: number, h: number, d: number }

local Cast = {}

type Bit = { part: BasePart, joint: string, own: CFrame, sized: boolean? }
type Bones = { shoulder: Vector3, upper: number, hip: Vector3, thigh: number, stand: number, slide: number? }
local BONES: Bones = { shoulder = v3(0.66, -0.24, 0), upper = 0.62, hip = v3(0.3, -1.42, 0), thigh = 0.62, stand = 2.72 }

local ZERO = Vector3.zero
local function turn(a: Vector3): CFrame
	return CFrame.fromEulerAnglesXYZ(rad(a.X), rad(a.Y), rad(a.Z))
end

-- A limb from a to b: it hangs along -Y
local function hang(a: Vector3, b: Vector3, right: Vector3): CFrame
	local up = (a - b).Unit
	local z = right:Cross(up)
	if z.Magnitude < 0.05 then
		z = Z
	end
	z = z.Unit
	return CFrame.fromMatrix(a, up:Cross(z), up, z)
end

-- Something to draw into one joint
local function brush(model: Instance, bits: { Bit }, joint: string): Pen.Pen
	local g, pen = Pen.group(model)
	g.model.Name = joint
	local real = (pen :: any).keep
	local out = pen :: any
	-- every part drawn is noted with its joint
	local function noting(p: any): any
		for _, name in { "block", "ball", "rod", "drum", "tri", "wedge" } do
			local draw = p[name]
			p[name] = function(...)
				local part = draw(...)
				table.insert(bits, { part = part, joint = joint, own = part.CFrame })
				return part
			end
		end
		local at = p.at
		p.at = function(cf)
			return noting(at(cf))
		end
		return p
	end
	assert(real, "film cast needs a real avatar model")
	return noting(out)
end

-- The sculpted figure instead of the drawn one, if it is uploaded: a mesh for each joint. `only`: just the pieces that begin with it
local function sculpted(model: Instance, bits: { Bit }, who: string, only: { string }?): boolean
	local made = Figures.parts(who, 1)
	for _, one in made or {} do
		if only and not table.find(only, string.sub(one.piece, 1, -2)) then
			one.part:Destroy()
			continue
		end
		one.part.Anchored = true
		one.part.Parent = model
		table.insert(bits, { part = one.part, joint = one.joint, own = one.cf })
	end
	return made ~= nil
end

-- Legs, boots and belt: everybody's
local function legs(model: Instance, bits: { Bit }, b: Bones, cloth: Pen.Look, boot: Pen.Look)
	local hips = brush(model, bits, "torso")
	hips.ball(cloth, v3(1.16, 0.7, 0.82), v3(0, b.hip.Y + 0.1, 0))
	hips.drum(L.leatherDark, v3(0, b.hip.Y + 0.36, 0), Y, 1.02, 0.16)
	hips.block(L.brass, v3(0.24, 0.2, 0.08), v3(0, b.hip.Y + 0.36, -0.5))
	if sculpted(model, bits, "young", { "leg", "shin" }) then
		return
	end
	for _, side in { "L", "R" } do
		local thigh = brush(model, bits, "leg" .. side)
		thigh.rod(cloth, ZERO, v3(0, -b.thigh, 0), 0.52)
		thigh.ball(cloth, v3(0.54, 0.54, 0.54), v3(0, 0, 0))
		thigh.ball(cloth, v3(0.48, 0.48, 0.48), v3(0, -b.thigh, 0))
		local shin = brush(model, bits, "shin" .. side)
		shin.rod(boot, v3(0, -0.08, 0), v3(0, -0.56, 0), 0.46)
		shin.drum(L.fleece, v3(0, -0.12, 0), Y, 0.54, 0.14)
		shin.ball(boot, v3(0.46, 0.36, 0.86), v3(0, -0.54, -0.16))
		shin.block(L.ink, v3(0.4, 0.09, 0.74), v3(0, -0.665, -0.16))
	end
end

local function eyes(p: Pen.Pen, y: number, z: number, apart: number, size: number, skin: Pen.Look, brow: Pen.Look, cross: number)
	for _, s in { -1, 1 } do
		p.ball(L.ivory, v3(size, size * 1.1, size * 0.6), v3(s * apart, y, z))
		p.ball(L.black, v3(size * 0.56, size * 0.62, size * 0.3), v3(s * apart * 0.96, y - size * 0.03, z - size * 0.2))
		p.ball(
			{ c = rgb(255, 255, 255), m = Enum.Material.Neon },
			Vector3.one * size * 0.14,
			v3(s * apart * 0.96 + size * 0.1, y + size * 0.14, z - size * 0.33)
		)
		p.ball(
			skin,
			v3(size * 1.16, size * 0.78, size * 0.84),
			cfn(s * apart, y + size * 0.4, z - size * 0.02) * ang(rad(-14), 0, rad(-s * cross))
		) -- lid
		p.block(
			brow,
			v3(size * 1.36, size * 0.3, size * 0.34),
			cfn(s * apart * 1.05, y + size * 0.84, z - size * 0.12) * ang(0, rad(-s * 12), rad(-s * cross))
		)
	end
end

local function goggles(p: Pen.Pen, w: number)
	for _, s in { -1, 1 } do
		p.drum(L.brass, v3(s * w * 0.225, 0, 0), Z, w * 0.4, w * 0.16)
		p.drum(L.leatherDark, v3(s * w * 0.225, 0, w * 0.05), Z, w * 0.45, w * 0.12)
		p.drum(
			{ c = rgb(255, 188, 92), m = Enum.Material.Glass, r = 0.4, t = 0.12 },
			v3(s * w * 0.225, 0, -w * 0.03),
			Z,
			w * 0.33,
			w * 0.13
		)
	end
	p.block(L.brassDark, v3(w * 0.12, w * 0.07, w * 0.1), v3(0, 0, -w * 0.02))
end

-- A leather flying cap for a head `w` wide, its middle at the pen
local function cap(p: Pen.Pen, w: number, leather: Pen.Look, back: number?)
	back = back or 0.07
	p.ball(leather, v3(w * 1.12, w * 1.06, w * 1.14), v3(0, w * (0.1 + (back :: number) * 0.4), w * (back :: number)))
	p.ball(leather, v3(w * 0.09, w * 1.1, w * 1.18), v3(0, w * (0.1 + (back :: number) * 0.4), w * (back :: number))) -- the seam over the top
	for _, s in { -1, 1 } do
		p.ball(leather, v3(w * 0.22, w * 0.62, w * 0.5), v3(s * w * 0.5, -w * 0.2, w * 0.1))
		p.drum(L.brassDark, v3(s * w * 0.6, -w * 0.14, w * 0.08), X, w * 0.17, w * 0.05)
	end
	p.rod(leather, v3(-w * 0.5, -w * 0.42, w * 0.02), v3(0, -w * 0.62, -w * 0.12), w * 0.08)
	p.rod(leather, v3(w * 0.5, -w * 0.42, w * 0.02), v3(0, -w * 0.62, -w * 0.12), w * 0.08)
end

-- The same cap for a real avatar's head, round, square, small or tall. Roblox draws eyes up to a quarter of the head's height above its middle:
-- nothing comes lower than BROW in front, and the chin straps hang open beside the jaw: under it there is only the chest
local BROW, SKIN = 0.42, 0.07 -- of its height (the eyes of Roblox's own faces reach up to 0.39); how thick the leather is
local function helmet(p: Pen.Pen, s: Skull, leather: Pen.Look)
	local w, h, d = s.w + SKIN * 2, s.h, s.d + SKIN * 2
	local top, low = h * 0.5 + SKIN * 0.4, h * BROW
	local crown = v3(0, h * 0.56, 0)
	p.block(leather, v3(w * 0.93, top - low, d * 0.95), v3(0, (top + low) / 2, 0))
	p.ball(leather, v3(w * 1.18, h * 0.66, d * 1.1), crown)
	p.ball(leather, v3(w * 0.07, h * 0.69, d * 1.12), crown) -- the seam over the top
	p.block(leather, v3(w * 0.98, top + h * 0.42, d * 0.56), v3(0, (top - h * 0.42) / 2, d * 0.22)) -- the back of it, down to the neck
	for _, side in { -1, 1 } do
		p.ball(leather, v3(0.2, h * 0.82, d * 0.5), v3(side * w * 0.5, 0, d * 0.03))
		p.drum(L.brassDark, v3(side * (w * 0.5 + 0.09), -h * 0.04, d * 0.03), X, h * 0.17, 0.06)
		p.rod(leather, v3(side * w * 0.5, -h * 0.34, d * 0.02), v3(side * (w * 0.5 + 0.03), -h * 0.49, -d * 0.05), 0.08)
		p.block(L.brassDark, v3(0.06, 0.1, 0.12), v3(side * (w * 0.5 + 0.03), -h * 0.47, -d * 0.04))
	end
end

type Kind = {
	skin: Pen.Look,
	jacket: Pen.Look,
	trousers: Pen.Look,
	leather: Pen.Look,
	scarf: Pen.Look,
	hair: Pen.Look,
	face: string,
	who: string,
}
local KINDS: { Kind } = {
	{
		skin = { c = rgb(214, 158, 116), r = 0.02 },
		jacket = { c = rgb(108, 58, 36), m = Enum.Material.Leather, r = 0.06 },
		trousers = L.khaki,
		leather = { c = rgb(92, 52, 34), m = Enum.Material.Leather, r = 0.05 },
		scarf = { c = rgb(188, 34, 32) },
		hair = { c = rgb(64, 40, 28) },
		face = "young",
		who = "young", -- his sculpted figure
	},
	{
		skin = { c = rgb(232, 184, 146), r = 0.02 },
		jacket = { c = rgb(74, 82, 54), r = 0.02 },
		trousers = { c = rgb(84, 74, 58) },
		leather = { c = rgb(66, 44, 34), m = Enum.Material.Leather, r = 0.05 },
		scarf = { c = rgb(226, 206, 160) },
		hair = { c = rgb(186, 84, 32) },
		face = "beard",
		who = "maddox",
	},
	{
		skin = { c = rgb(140, 92, 64), r = 0.02 },
		jacket = { c = rgb(150, 98, 54), m = Enum.Material.Leather, r = 0.05 },
		trousers = { c = rgb(58, 62, 76) },
		leather = { c = rgb(120, 74, 44), m = Enum.Material.Leather, r = 0.05 },
		scarf = { c = rgb(222, 160, 50) },
		hair = { c = rgb(38, 28, 26) },
		face = "old",
		who = "hatch",
	},
}

local GREY: Pen.Look = { c = rgb(92, 86, 84), r = 0.02 }

local function tin(model: Instance, bits: { Bit }, b: Bones, k: Kind)
	local t = brush(model, bits, "torso")
	t.ball(k.jacket, v3(1.44, 1.46, 0.98), v3(0, -0.72, 0))
	t.ball(k.jacket, v3(1.5, 0.66, 0.9), v3(0, -0.4, 0))
	t.drum(k.jacket, v3(0, -1.12, 0), Y, 1.1, 0.4)
	t.block(L.brassDark, v3(0.05, 0.84, 0.05), cfn(0.05, -0.78, -0.5) * ang(rad(3), 0, 0))
	for _, s in { -1, 1 } do
		t.block(k.jacket, v3(0.36, 0.3, 0.1), cfn(s * 0.36, -0.92, -0.44) * ang(0, rad(-s * 18), 0))
		t.block(L.brass, v3(0.07, 0.07, 0.05), cfn(s * 0.36, -0.84, -0.51))
	end
	for i = 0, 7 do -- sheepskin collar
		local a = i / 8 * math.pi * 2
		t.ball(L.fleece, v3(0.46, 0.36, 0.4), v3(math.sin(a) * 0.44, -0.08 - 0.06 * math.cos(a), -math.cos(a) * 0.36))
	end
	t.drum(k.scarf, v3(0, 0.02, 0), Y, 0.78, 0.2)
	t.block(k.scarf, v3(0.3, 0.72, 0.1), cfn(-0.28, -0.4, -0.52) * ang(rad(8), 0, rad(10)))
	for _, side in { "L", "R" } do
		local upper = brush(model, bits, "arm" .. side)
		upper.ball(k.jacket, v3(0.52, 0.52, 0.52), ZERO)
		upper.rod(k.jacket, ZERO, v3(0, -b.upper, 0), 0.42)
		upper.ball(k.jacket, v3(0.42, 0.42, 0.42), v3(0, -b.upper, 0))
		local fore = brush(model, bits, "fore" .. side)
		fore.rod(k.jacket, ZERO, v3(0, -0.4, 0), 0.38)
		fore.drum(L.fleece, v3(0, -0.4, 0), Y, 0.46, 0.14)
		fore.ball(k.leather, v3(0.34, 0.4, 0.36), v3(0, -0.58, 0))
		fore.rod(k.leather, v3(if side == "L" then 0.1 else -0.1, -0.5, -0.08), v3(if side == "L" then 0.2 else -0.2, -0.66, -0.2), 0.13)
	end
	local h = brush(model, bits, "head")
	h.drum(k.skin, v3(0, 0.02, 0), Y, 0.5, 0.3)
	h.ball(k.skin, v3(1.08, 1.2, 1.1), v3(0, 0.66, 0))
	h.ball(k.skin, v3(0.78, 0.6, 0.78), v3(0, 0.36, -0.12))
	h.ball({ c = k.skin.c:Lerp(rgb(200, 80, 60), 0.25) }, v3(0.24, 0.26, 0.3), v3(0, 0.6, -0.6))
	eyes(h, 0.74, -0.47, 0.23, 0.26, k.skin, k.hair, 15)
	h.block({ c = rgb(110, 46, 40) }, v3(0.3, 0.045, 0.08), cfn(0, 0.36, -0.53))
	if k.face == "beard" then
		for i = -3, 3 do
			h.ball(k.hair, v3(0.3, 0.46, 0.3), v3(i * 0.15, 0.22 + math.abs(i) * 0.075, -0.45 + math.abs(i) * 0.08))
		end
		for _, s in { -1, 1 } do
			h.ball(k.hair, v3(0.36, 0.15, 0.2), cfn(s * 0.17, 0.45, -0.58) * ang(0, 0, rad(-s * 16)))
		end
	elseif k.face == "old" then
		for _, s in { -1, 1 } do
			h.ball(GREY, v3(0.38, 0.14, 0.2), cfn(s * 0.17, 0.45, -0.57) * ang(0, rad(-s * 14), rad(-s * 12)))
			h.ball(GREY, v3(0.14, 0.26, 0.16), cfn(s * 0.34, 0.34, -0.5) * ang(0, 0, rad(s * 8)))
		end
	else
		h.ball(k.hair, v3(0.62, 0.24, 0.3), cfn(0.1, 1.12, -0.42) * ang(rad(20), 0, rad(-12)))
	end
	cap(h.at(v3(0, 0.72, 0)), 1.1, k.leather)
	goggles(brush(model, bits, "goggles"), 1.12)
end

local HAT = 1.9 -- times as wide as the head, at most

-- With its mesh, whichever kind that is
local function shrink(part: BasePart, k: number)
	local parent, box = part.Parent, Instance.new("Model")
	part.Parent = box
	box:ScaleTo(k)
	part.Parent = parent
	box:Destroy()
end

-- White skin would shine under our lamps and lose its face: no skin is lighter than this. Darker ones stay as they are
local PALEST = 212 / 255
local function pale(c: Color3): Color3
	local k = PALEST / math.max(c.R, c.G, c.B, PALEST)
	return Color3.new(c.R * k, c.G * k, c.B * k)
end
local PAINTED = { "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3" }

local TUCK = 0.05 -- how deep an avatar's arm sits in its body: no gap at the shoulder

-- The real avatar: its parts keep the shape client/Avatars gave them, and hang on our joints, its arms on its own shoulders
local function person(model: Instance, bits: { Bit }, userId: number, scale: number): (Skull?, Bones?)
	local figure = Avatars.figure(userId, scale)
	if not figure then
		return nil, nil
	end
	local own: Bones? = nil
	local arms: { [string]: { upper: CFrame, fore: CFrame } } = {}
	local parts: { BasePart } = {}
	local sleeves = false -- a 3D jacket keeps its rest shape whatever the arms do, so those arms hang and move with the body
	for _, d in figure:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("At") then
			table.insert(parts, d)
			sleeves = sleeves or (d:GetAttribute("On") ~= "Head" and d:FindFirstChildWhichIsA("WrapLayer") ~= nil)
			if not d:GetAttribute("On") then
				d.Color = pale(d.Color)
			end
		elseif d:IsA("BodyColors") then -- or it would paint them again
			for _, name in PAINTED do
				(d :: any)[name] = pale((d :: any)[name])
			end
		end
	end
	for _, side in { "Left", "Right" } do
		local upper, lower = figure:FindFirstChild(side .. "UpperArm", true), figure:FindFirstChild(side .. "LowerArm", true)
		if upper and lower and upper:IsA("BasePart") and lower:IsA("BasePart") then
			local a, c = upper:GetAttribute("At") :: CFrame, lower:GetAttribute("At") :: CFrame
			arms[side] = {
				upper = a * cfn(0, upper.Size.Y * 0.42 / scale, 0),
				fore = CFrame.new((a * cfn(0, -upper.Size.Y * 0.46 / scale, 0)).Position) * c.Rotation,
			}
			if not own then
				local top, half = arms[side].upper.Position, upper.Size.X / scale / 2
				local bones = table.clone(BONES)
				bones.shoulder = v3(math.abs(top.X) - TUCK, top.Y, top.Z)
				bones.upper = upper.Size.Y * 0.88 / scale
				bones.slide = half
				own = bones
			end
		end
	end
	for _, d in figure:GetDescendants() do
		if d:IsA("JointInstance") then
			d:Destroy()
		end
	end
	local head = figure:FindFirstChild("Head", true)
	local skull: Skull = { at = v3(0, 0.62, 0), w = 1.2, h = 1.2, d = 1.2 }
	if head and head:IsA("BasePart") then
		local size, at = head.Size / scale, head:GetAttribute("At") :: CFrame?
		-- the old block head is a brick as wide as two and drawn as one
		local wide = if not head:IsA("MeshPart") and size.X > size.Y * 1.5 then size.Y * 1.2 else size.X
		skull = { at = if at then at.Position else skull.at, w = wide, h = size.Y, d = if head:IsA("MeshPart") then size.Z else wide }
	end
	local skullWide = math.clamp(math.max(skull.w, skull.d), 0.6, 1.5)
	for _, part in parts do
		local at = part:GetAttribute("At") :: CFrame
		local joint, base = "torso", CFrame.identity
		for side, arm in arms do
			if sleeves then
				break
			end
			local short = string.sub(side, 1, 1)
			if part.Name == side .. "UpperArm" then
				joint, base = "arm" .. short, arm.upper
			elseif part.Name == side .. "LowerArm" or part.Name == side .. "Hand" then
				joint, base = "fore" .. short, arm.fore
			end
		end
		if part.Name == "Head" or (joint == "torso" and part.Name ~= "UpperTorso" and part.Name ~= "LowerTorso" and at.Y > 0.1) then
			joint = if part.Name == "Head" then "head" else "hat"
		end
		local left, right = arms.Left, arms.Right
		local on = part:GetAttribute("On") -- long hair hangs below the chin and is still hair; a shoulder plate goes with the arm
		if on == "Head" then
			joint = "hat"
		elseif on and sleeves then
			joint = "torso"
		elseif on == "LeftUpperArm" and left then
			joint, base = "armL", left.upper
		elseif on == "RightUpperArm" and right then
			joint, base = "armR", right.upper
		end
		if joint == "hat" and not part:FindFirstChildWhichIsA("WrapLayer") then
			-- a huge hat shrinks on the crown of the head: in a film we want to see the face under it
			local k = skullWide * HAT * scale / math.max(part.Size.X, part.Size.Z)
			if k < 1 then
				shrink(part, k)
				local crown = v3(0, 1, 0)
				at = cfn(crown + (at.Position - crown) * k) * at.Rotation
			end
		end
		part.Anchored = true
		part.CastShadow = true
		table.insert(bits, { part = part, joint = joint, own = base:Inverse() * at, sized = true })
	end
	local rider = figure:FindFirstChild("Rider")
	if rider then
		rider.Parent = model
	end
	figure:Destroy()
	helmet(brush(model, bits, "cap"), skull, KINDS[1].leather)
	local eyewear = brush(model, bits, "goggles")
	local wide = math.min(skull.w * 0.94, skull.h * 1.05)
	goggles(eyewear, wide)
	for _, side in { -1, 1 } do -- their band, round the leather
		eyewear.rod(L.leatherDark, v3(side * wide * 0.44, 0, 0.02), v3(side * (skull.w / 2 + SKIN + 0.03), 0, skull.d * 0.42), 0.09)
	end
	return skull, own
end

local HIDE = cfn(0, -900, 0)

local function rig(model: Instance, bits: { Bit }, b: Bones, scale: number, skull: Skull?): Mini
	local real, front = skull ~= nil, 0.58
	local crown = if skull then skull.at else v3(0, 0.66, 0) -- the middle of the head
	local parts: { BasePart }, own: { CFrame } = {}, {}
	for i, bit in bits do
		if not bit.sized then
			bit.part.Size *= scale
		end
		parts[i], own[i] = bit.part, cfn(bit.own.Position * scale) * bit.own.Rotation
	end
	local cfs: { CFrame } = table.create(#parts, CFrame.identity)
	local at: { [string]: CFrame } = {}
	local root, last = CFrame.identity, {} :: Pose
	local worn = if real then 0 else 1
	local jaw, brows = 0, GeneralModel.Faces.calm
	local mini = { model = model, scale = scale } :: any
	local function j(base: CFrame, offset: Vector3, r: CFrame): CFrame
		return base * cfn(offset * scale) * r
	end
	local function write()
		for i, bit in bits do
			cfs[i] = at[bit.joint] * own[i]
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	function mini.pose(cf: CFrame, p: Pose)
		root, last = cf, p
		local hips = cf * cfn(0, (b.stand + b.hip.Y - (p.drop or 0)) * scale, 0)
		local torso = hips * turn(p.lean or ZERO) * cfn(0, -b.hip.Y * scale, 0)
		at.torso = torso
		local headAt = torso * turn(p.head or ZERO)
		at.head, at.jaw = headAt, headAt * cfn(0, -jaw * scale, 0)
		for i, side in { "browL", "browR" } do
			local s, brow = i * 2 - 3, GeneralModel.Brow
			at[side] = headAt * cfn(v3(brow.X * s, brow.Y + brows[1], brow.Z) * scale) * ang(0, 0, rad(s * brows[2]))
		end
		at.hat = if worn > 0 and real then root * HIDE else headAt
		local middle = headAt * cfn(crown * scale)
		at.cap = if worn > 0 then middle else root * HIDE
		local up = 1 - math.clamp(worn - 1, 0, 1)
		if worn <= 0 then
			at.goggles = root * HIDE
		elseif skull then -- before the eyes; pushed up they stand on the hem of the cap, over them
			local above = skull.h * BROW + math.min(skull.w * 0.94, skull.h * 1.05) * 0.22
			at.goggles = middle
				* cfn(v3(0, skull.h * 0.12 + (above - skull.h * 0.12) * up, -(skull.d / 2 + 0.05 + SKIN * 1.6 * up)) * scale)
				* ang(rad(16 * up), 0, 0)
		else
			at.goggles = middle * ang(rad(34 * up + 2), 0, 0) * cfn(0, 0.06 * scale, -front * scale)
		end
		for _, side in { "L", "R" } do
			local s = if side == "L" then -1 else 1
			local arm = j(torso, v3(b.shoulder.X * s, b.shoulder.Y, b.shoulder.Z), CFrame.identity)
				* turn(((p :: any)["arm" .. side] or ZERO) * v3(1, s, s))
			local slide = (b.slide or 0) * scale -- an arm lifted sideways ends in the body, not beside it
			local function tucked(along: Vector3): Vector3
				return torso.RightVector * (-s * slide * math.clamp(along:Dot(torso.RightVector) * s, 0, 1))
			end
			if slide > 0 then
				arm += tucked(-arm.UpVector)
			end
			at["arm" .. side] = arm
			at["fore" .. side] = arm * cfn(0, -b.upper * scale, 0) * ang(rad((p :: any)["elbow" .. side] or 12), 0, 0)
			local goal: Vector3? = (p :: any)["grab" .. side]
			if goal then
				local from = arm.Position
				local a, c = b.upper * scale, 0.62 * scale
				local gap = goal - from
				local d = math.clamp(gap.Magnitude, math.abs(a - c) + 0.05, a + c - 0.01)
				local dir = gap.Unit
				local along = (a * a - c * c + d * d) / (2 * d)
				local out = torso:VectorToWorldSpace(v3(s * (p.swing or 0.45), -1, 0.25))
				out = (out - dir * out:Dot(dir)).Unit
				local elbow = from + dir * along + out * math.sqrt(math.max(a * a - along * along, 0))
				local wrist = from + dir * d
				local k = p.reach or 1
				local upper = arm:Lerp(hang(from, elbow, torso.RightVector), k)
				local lower = at["fore" .. side]:Lerp(hang(elbow, wrist, torso.RightVector), k)
				at["arm" .. side] = upper
				at["fore" .. side] = lower.Rotation + upper * v3(0, -b.upper * scale, 0) -- they stay joined on the way
			end
			local leg = hips * cfn(b.hip.X * s * scale, 0, 0) * turn(((p :: any)["leg" .. side] or ZERO) * v3(1, s, s))
			at["leg" .. side] = leg
			at["shin" .. side] = leg * cfn(0, -b.thigh * scale, 0) * ang(rad(-((p :: any)["knee" .. side] or 0)), 0, 0)
		end
		write()
	end
	function mini.place(cf: CFrame)
		mini.pose(cf, last)
	end
	function mini.show(on: boolean)
		if not on then
			mini.pose(Pen.origin * HIDE, last)
		end
	end
	function mini.helmet(k: number)
		worn = k
	end
	function mini.face(name: string)
		brows = GeneralModel.Faces[name]
	end
	function mini.talk(open: number)
		jaw = open
	end
	function mini.hand(side: number): CFrame
		return (at[if side < 0 then "foreL" else "foreR"] or root) * cfn(0, -0.62 * scale, 0)
	end
	function mini.head(): CFrame
		return (at.head or root) * cfn(crown * scale)
	end
	function mini.strap(side: number): Vector3
		return (at.goggles or root) * (v3(side * ((if skull then skull.w else 1.1) / 2 + 0.16), -0.05, 0) * scale)
	end
	return mini
end

local function holder(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

function Cast.mini(parent: Instance, userId: number?, kind: number, scale: number): Mini
	local model = holder(parent, "Mini")
	local bits: { Bit } = {}
	local k = KINDS[(kind - 1) % #KINDS + 1]
	local skull: Skull?, own: Bones? = nil, nil
	if userId and userId > 0 and Avatars.ready(userId) then
		skull, own = person(model, bits, userId, scale)
	end
	if skull then
		legs(model, bits, BONES, k.trousers, L.boot)
		-- the waist of a flying jacket: an avatar's body ends above the belt
		brush(model, bits, "torso").ball(k.leather, v3(0.86, 0.94, 0.52), v3(0, BONES.hip.Y + 0.64, 0.02))
	elseif not sculpted(model, bits, k.who) then
		tin(model, bits, BONES, k)
		legs(model, bits, BONES, k.trousers, L.boot)
	end
	return rig(model, bits, own or BONES, scale, skull)
end

-- General Rook. His shape and paint: Shared/GeneralModel, the same everywhere in the game
function Cast.general(parent: Instance, scale: number): Mini
	local model = holder(parent, "Crumbs")
	local bits: { Bit } = {}
	if sculpted(model, bits, "rook") then
		return rig(model, bits, GeneralModel.Bones :: any, scale, nil)
	end
	for _, joint in { "torso", "key", "head", "browL", "browR", "jaw", "armL", "armR", "foreL", "foreR", "legL", "legR", "shinL", "shinR" } do
		local pen = brush(model, bits, if joint == "key" then "torso" else joint)
		local base = if joint == "key" then cfn(GeneralModel.Key) else CFrame.identity
		for _, spec in GeneralModel.specs(if joint == "head" then "skull" else joint) do
			local f = GeneralModel.Paint[spec.slot]
			local look: Pen.Look = { c = f.color, m = f.material, r = f.reflect, t = f.clear }
			local cf = base * spec.cf
			if spec.shape == "Ball" then
				pen.ball(look, spec.size, cf)
			elseif spec.shape == "Cyl" then
				local half = cf.XVector * spec.size.X / 2
				pen.rod(look, cf.Position - half, cf.Position + half, spec.size.Y)
			elseif spec.shape == "Wedge" then -- right angle at the low back edge
				local y, z = cf.YVector * spec.size.Y / 2, cf.ZVector * spec.size.Z / 2
				pen.tri(look, cf.Position - y + z, cf.Position - y - z, cf.Position + y + z, spec.size.X)
			else
				pen.block(look, spec.size, cf)
			end
		end
	end
	return rig(model, bits, GeneralModel.Bones :: any, scale, nil)
end

return Cast
