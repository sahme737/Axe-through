--!strict
-- General Crumbs: an old tin officer who has stood on a shelf for eighty years, thinking. Chipped paint, a long coat, two
-- coals for eyes and a key in his back. He looks frightening; what he does is not.
--   GeneralModel.build(options?): Model     { scale = 1, bust = false, robe = false, offset = nil }. Faces -Z, the PrimaryPart "Body" is at his neck;
--                                           his soles are GeneralModel.Stand * scale below it. 5.9 tall with his hat at scale 1, so 25 studs at 4.2
--   GeneralModel.pose(model, name, clock, talk?)   once a frame: "stand" "point" "fist" "shock" "down" (he winds down); talk 0..1
--   GeneralModel.specs(joint, robe?)        the bare parts of one joint, for people with bones of their own (client/Story/Cast):
--                                           "torso" "head" "jaw" "armL" "armR" "foreL" "foreR" "legL" "legR" "shinL" "shinR" "key"
--   GeneralModel.Paint                      finishes by slot
local MeshKit = require(script.Parent.MeshKit)

type List = MeshKit.List

local GeneralModel = {}

local V3, cfn, angles, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local M = Enum.Material

GeneralModel.Stand = 3.3
GeneralModel.Bones = { shoulder = V3(0.8, -0.24, 0), upper = 0.78, hip = V3(0.32, -1.72, 0), thigh = 0.86, stand = 3.3 }
GeneralModel.Key = V3(0, -0.72, 0.5)
local BONES = GeneralModel.Bones

GeneralModel.Paint = {
	Tin = { color = rgb(186, 164, 138), reflect = 0.08 }, -- painted skin
	TinDark = { color = rgb(122, 98, 80), reflect = 0.05 },
	Chip = { color = rgb(84, 80, 78), reflect = 0.12, material = M.Metal }, -- bare metal
	Rust = { color = rgb(108, 62, 40) },
	Coat = { color = rgb(38, 46, 58), reflect = 0.05 },
	CoatDark = { color = rgb(26, 31, 40), reflect = 0.04 },
	Lining = { color = rgb(122, 26, 30), reflect = 0.04 },
	Robe = { color = rgb(170, 186, 194), material = M.Fabric },
	RobeTrim = { color = rgb(178, 104, 118), material = M.Fabric },
	Brass = { color = rgb(178, 134, 60), reflect = 0.18, material = M.Metal },
	BrassDark = { color = rgb(112, 82, 42), reflect = 0.1, material = M.Metal },
	Boot = { color = rgb(24, 22, 24), reflect = 0.14 },
	Glove = { color = rgb(206, 200, 184), reflect = 0.03 },
	Hair = { color = rgb(152, 150, 146), reflect = 0.06 },
	HairDark = { color = rgb(104, 102, 100), reflect = 0.04 },
	Socket = { color = rgb(20, 14, 14) },
	Eye = { color = rgb(255, 150, 36), material = M.Neon },
	Tooth = { color = rgb(214, 198, 160), reflect = 0.06 },
	Biscuit = { color = rgb(186, 122, 60), material = M.Cardboard },
	BiscuitDark = { color = rgb(104, 60, 30), material = M.Cardboard },
	Ribbon = { color = rgb(44, 78, 128) },
	None = { color = rgb(0, 0, 0), clear = 1 },
} :: MeshKit.Finishes

local function each(fn: (number) -> ())
	fn(-1)
	fn(1)
end

local DRAW: { [string]: (List, boolean, number) -> () } = {}

-- origin: the neck
function DRAW.torso(l, robe)
	local coat, dark = if robe then "Robe" else "Coat", if robe then "Robe" else "CoatDark"
	-- a chest like a boiler, square shoulders, a narrow waist
	ball(l, coat, V3(1.66, 1.3, 1.04), cfn(0, -0.56, -0.02))
	block(l, coat, V3(1.5, 0.3, 0.66), cfn(0, -0.16, 0.02))
	drum(l, coat, V3(0, -1.14, 0), Y, 1.08, 0.9)
	drum(l, if robe then "RobeTrim" else "Boot", V3(0, -1.52, 0), Y, 1.14, 0.2)
	if not robe then
		block(l, "Brass", V3(0.34, 0.28, 0.1), cfn(0, -1.52, -0.56))
		-- a double breast that has been buttoned for eighty years
		block(l, "CoatDark", V3(0.86, 1.2, 0.1), cfn(0, -0.8, -0.5) * angles(rad(4), 0, 0))
	end
	each(function(s)
		if not robe then
			for i = 0, 3 do
				drum(l, "Brass", V3(s * 0.32, -0.42 - i * 0.28, -0.555 + i * 0.012), Z, 0.13, 0.08)
			end
		end
		-- the high collar, its corners up to his cheekbones
		block(
			l,
			if robe then "RobeTrim" else "Lining",
			V3(0.42, 0.52, 0.09),
			cfn(s * 0.24, 0.12, -0.4) * angles(rad(-10), rad(s * -28), rad(s * -8))
		)
		block(l, dark, V3(0.12, 0.6, 0.6), cfn(s * 0.46, 0.14, -0.02) * angles(0, 0, rad(s * -9)))
		-- epaulettes: brass boards and a heavy fringe, one of them missing a few
		block(l, "Brass", V3(0.66, 0.1, 0.7), cfn(s * 0.82, 0.02, 0) * angles(0, 0, rad(s * -7)))
		drum(l, "BrassDark", V3(s * 1.02, 0, 0), Y, 0.7, 0.13)
		for i = 0, 7 do
			if s == 1 and (i == 2 or i == 5) then
				continue
			end
			local a = i / 7 * pi - pi / 2
			rod(l, "Brass", V3(s * (1 + cos(a) * 0.34), -0.05, sin(a) * 0.34), V3(s * (1.02 + cos(a) * 0.38), -0.34, sin(a) * 0.37), 0.075)
		end
	end)
	block(l, dark, V3(0.86, 0.62, 0.12), cfn(0, 0.14, 0.32)) -- collar at the back
	-- the skirts of a greatcoat, down to his boots, blood red inside
	for i = 0, 11 do
		local a = (i + 0.5) / 12 * 2 * pi
		if not robe and (i == 0 or i == 11) then
			continue -- open in front
		end
		local out = V3(sin(a), 0, -cos(a))
		local turn = angles(0, -a, 0)
		block(l, if i % 2 == 0 then coat else dark, V3(0.42, 1.62, 0.1), cfn(V3(0, -2.34, 0) + out * 0.66) * turn * angles(rad(11), 0, 0))
		if not robe and (i == 1 or i == 10) then
			block(
				l,
				"Lining",
				V3(0.3, 1.5, 0.06),
				cfn(V3(0, -2.32, 0) + out * 0.56) * turn * angles(rad(11), rad(if i == 1 then 24 else -24), 0)
			)
		end
	end
	if robe then
		each(function(s)
			rod(l, "RobeTrim", V3(s * 0.42, 0.02, -0.36), V3(-s * 0.1, -1.4, -0.6), 0.24)
			rod(l, "RobeTrim", V3(s * 0.08, -1.55, -0.6), V3(s * 0.26, -2.4, -0.74), 0.12)
		end)
	else
		block(l, "Lining", V3(0.26, 1.72, 0.06), cfn(0.04, -0.78, -0.59) * angles(rad(3), 0, rad(40))) -- sash
	end
	for i = 0, 3 do -- medals he gave himself: biscuits, mostly
		local x, y = -0.24 - (i % 2) * 0.24, -0.4 - math.floor(i / 2) * 0.36
		local z = -0.6 + (i % 2) * 0.05
		block(l, if i % 3 == 0 then "Lining" else "Ribbon", V3(0.14, 0.17, 0.05), cfn(x, y, z))
		drum(l, if i == 1 then "Brass" else "Biscuit", V3(x, y - 0.17, z - 0.02), Z, 0.2, 0.06)
	end
end

-- origin: the hole in his back, behind the neck
function DRAW.key(l)
	rod(l, "BrassDark", V3(0, 0, -0.1), V3(0, 0, 0.5), 0.16)
	drum(l, "BrassDark", V3(0, 0, 0.02), Z, 0.42, 0.1)
	each(function(s)
		drum(l, "Brass", V3(s * 0.36, 0, 0.62), Y, 0.66, 0.12)
		drum(l, "Socket", V3(s * 0.38, 0, 0.62), Y, 0.3, 0.14)
	end)
	block(l, "Brass", V3(0.5, 0.12, 0.26), cfn(0, 0, 0.56))
end

local function arm(l: List, robe: boolean)
	local coat = if robe then "Robe" else "Coat"
	ball(l, coat, V3(0.58, 0.58, 0.58), cfn(0, 0, 0))
	rod(l, coat, Vector3.zero, V3(0, -BONES.upper, 0), 0.44)
end
local function fore(l: List, robe: boolean, side: number, pointing: boolean)
	local coat = if robe then "Robe" else "Coat"
	ball(l, coat, V3(0.44, 0.44, 0.44), cfn(0, 0, 0))
	rod(l, coat, Vector3.zero, V3(0, -0.5, 0), 0.4)
	drum(l, if robe then "RobeTrim" else "Lining", V3(0, -0.44, 0), Y, 0.54, 0.28)
	drum(l, "Brass", V3(0, -0.29, 0), Y, 0.56, 0.045)
	-- never an open hand: a flat raised palm looks like a salute. Left a fist, right a fist with one finger out
	block(l, "Glove", V3(0.38, 0.36, 0.26), cfn(0, -0.76, -0.02))
	for i = 0, 3 do
		if not (pointing and i == 0) then
			local x = (-0.142 + i * 0.095) * side
			rod(l, "Glove", V3(x, -0.93, 0.02), V3(x, -0.97, -0.18), 0.105) -- knuckles
			rod(l, "Glove", V3(x, -0.97, -0.18), V3(x, -0.76, -0.2), 0.095) -- curled in
		end
	end
	if pointing then
		rod(l, "Glove", V3(-0.142 * side, -0.9, -0.02), V3(-0.142 * side, -1.32, -0.07), 0.12)
	end
	rod(l, "Glove", V3(-0.19 * side, -0.72, -0.12), V3(0.06 * side, -0.84, -0.27), 0.11) -- thumb across
end
function DRAW.armL(l, robe)
	arm(l, robe)
end
DRAW.armR = DRAW.armL
function DRAW.foreL(l, robe)
	fore(l, robe, -1, false)
end
function DRAW.foreR(l, robe)
	fore(l, robe, 1, true)
end
function DRAW.legL(l)
	rod(l, "CoatDark", Vector3.zero, V3(0, -BONES.thigh, 0), 0.46)
	block(l, "Lining", V3(0.05, 0.8, 0.1), cfn(0, -0.42, 0) * cfn(0.22, 0, 0))
end
DRAW.legR = DRAW.legL
function DRAW.shinL(l)
	rod(l, "Boot", V3(0, 0.12, 0), V3(0, -0.62, 0), 0.46)
	drum(l, "Boot", V3(0, 0.1, 0), Y, 0.52, 0.08)
	ball(l, "Boot", V3(0.44, 0.36, 0.98), cfn(0, -0.58, -0.2))
	block(l, "Socket", V3(0.4, 0.09, 0.84), cfn(0, -0.695, -0.17))
	drum(l, "Brass", V3(0, -0.5, 0.3), X, 0.2, 0.05) -- spur
end
DRAW.shinR = DRAW.shinL

-- origin: the neck
function DRAW.head(l)
	drum(l, "TinDark", V3(0, 0.12, 0), Y, 0.46, 0.5)
	-- a long hollow face, pressed out of two halves
	ball(l, "Tin", V3(1.02, 1.22, 1.06), cfn(0, 0.98, 0.02))
	block(l, "Tin", V3(0.74, 0.62, 0.5), cfn(0, 0.72, -0.2))
	each(function(s)
		-- cheekbones like a pair of knives over holes
		block(l, "Tin", V3(0.36, 0.15, 0.42), cfn(s * 0.33, 0.8, -0.32) * angles(rad(8), rad(s * 34), rad(s * 24)))
		ball(l, "TinDark", V3(0.16, 0.44, 0.4), cfn(s * 0.37, 0.54, -0.24) * angles(0, 0, rad(s * -6)))
		-- eyes: two coals at the back of two caves, under a brow that never moves
		ball(l, "Socket", V3(0.4, 0.27, 0.3), cfn(s * 0.23, 1.0, -0.38) * angles(0, 0, rad(s * 14)))
		ball(l, "Eye", V3(0.24, 0.075, 0.12), cfn(s * 0.225, 0.985, -0.51) * angles(0, rad(s * -10), rad(s * 17)), "Eye")
		block(l, "Tin", V3(0.46, 0.13, 0.3), cfn(s * 0.24, 1.15, -0.42) * angles(rad(12), rad(s * -14), rad(s * 19)))
		block(l, "HairDark", V3(0.42, 0.08, 0.14), cfn(s * 0.27, 1.19, -0.56) * angles(rad(8), rad(s * -14), rad(s * 23)))
		-- whiskers and a moustache with points you could hang a hat on
		block(l, "Hair", V3(0.12, 0.66, 0.34), cfn(s * 0.5, 0.74, -0.02) * angles(0, 0, rad(s * -5)))
		ball(l, "Hair", V3(0.5, 0.2, 0.24), cfn(s * 0.21, 0.56, -0.54) * angles(0, rad(s * -14), rad(s * -16)))
		ball(l, "Hair", V3(0.44, 0.15, 0.16), cfn(s * 0.52, 0.52, -0.46) * angles(0, rad(s * -30), rad(s * 16)))
		ball(l, "HairDark", V3(0.36, 0.085, 0.09), cfn(s * 0.78, 0.68, -0.34) * angles(0, rad(s * -34), rad(s * 46)))
		drum(l, "Chip", V3(s * 0.44, 0.4, -0.12), X, 0.14, 0.1) -- jaw rivets
	end)
	-- a nose like a rudder
	tri(l, "Tin", V3(0, 0.68, -0.44), V3(0, 0.68, -0.82), V3(0, 1.12, -0.44), 0.15)
	block(l, "TinDark", V3(0.17, 0.06, 0.3), cfn(0, 0.67, -0.6))
	-- where the paint has gone
	ball(l, "Chip", V3(0.2, 0.26, 0.06), cfn(-0.36, 1.28, -0.32) * angles(rad(18), rad(40), rad(20)))
	ball(l, "Rust", V3(0.07, 0.3, 0.05), cfn(-0.41, 1.08, -0.35) * angles(0, rad(46), 0))
	ball(l, "Chip", V3(0.05, 0.24, 0.16), cfn(0.505, 1.12, -0.1))
	block(l, "TinDark", V3(0.02, 0.4, 0.04), cfn(0, 1.34, -0.42) * angles(rad(24), 0, 0)) -- the seam
	-- monocle in front of the right coal, its chain gone down his coat
	for i = 0, 11 do
		local a, b = i / 12 * 2 * pi, (i + 1) / 12 * 2 * pi
		local at = V3(0.235, 0.99, -0.62)
		rod(l, "Brass", at + V3(cos(a), sin(a), 0) * 0.19, at + V3(cos(b), sin(b), 0) * 0.19, 0.04)
	end
	rod(l, "Brass", V3(0.41, 0.9, -0.6), V3(0.52, 0.05, -0.42), 0.022)
	-- the hat: a black half moon much wider than he is, brought low over his eyes, its points drooping
	local hat = cfn(0, 1.34, 0) * angles(rad(4), 0, 0)
	drum(l, "CoatDark", hat * V3(0, 0.12, 0), hat.YVector, 1.12, 0.5)
	drum(l, "BrassDark", hat * V3(0, -0.08, 0), hat.YVector, 1.2, 0.1)
	for flap, n in { 12, 8 } do
		local face = hat * cfn(0, 0, if flap == 1 then -0.5 else 0.44) * angles(rad(if flap == 1 then 7 else -7), 0, 0)
		local middle = face * V3(0, -0.04, 0)
		local function edge(k: number): Vector3
			local a = rad(-13 + 206 * k / n)
			local x = cos(a)
			return face * V3(x * 1.62, sin(a) * 1.26 - math.abs(x) ^ 6 * 0.16, -0.3 * (if flap == 1 then 1 else -1) * (x * x - 1) * 0.5)
		end
		for k = 0, n - 1 do
			local a, b = edge(k), edge(k + 1)
			local half = (a + b) / 2
			tri(l, "Boot", half, middle, a, 0.2)
			tri(l, "Boot", half, middle, b, 0.2)
			local d = b - a
			rod(l, if flap == 1 then "Brass" else "BrassDark", a - d * 0.06, b + d * 0.06, 0.13)
		end
	end
	each(function(s) -- a tassel on each point
		local at = hat * V3(s * 1.58, -0.42, -0.3)
		ball(l, "Brass", V3(0.16, 0.16, 0.16), cfn(at))
		rod(l, "Lining", at, at - Y * 0.34, 0.12)
	end)
	-- his badge: a biscuit with a bite out of it
	local badge = hat * cfn(0, 0.56, -0.74) * angles(rad(7), 0, 0)
	for i = 0, 11 do
		local a = i / 12 * 2 * pi + 0.3
		if i ~= 0 and i ~= 1 then
			drum(l, "Biscuit", badge * V3(cos(a) * 0.34, sin(a) * 0.34, 0), badge.ZVector, 0.18, 0.12)
		end
	end
	drum(l, "Biscuit", badge * V3(-0.02, -0.02, 0), badge.ZVector, 0.66, 0.14)
	each(function(s)
		ball(l, "BiscuitDark", V3(0.17, 0.2, 0.06), badge * cfn(s * 0.13 - 0.02, 0.04, -0.08) * angles(0, 0, rad(s * -16)))
	end)
	block(l, "BiscuitDark", V3(0.26, 0.05, 0.05), badge * cfn(-0.02, -0.17, -0.08))
	-- a scar somebody soldered
	rod(l, "Chip", V3(-0.42, 1.12, -0.5), V3(-0.2, 0.62, -0.56), 0.05)
	for i = 0, 2 do
		local at = V3(-0.42, 1.12, -0.52):Lerp(V3(-0.2, 0.62, -0.58), 0.2 + i * 0.3)
		rod(l, "Chip", at - V3(0.07, 0.03, 0), at + V3(0.07, 0.03, 0), 0.035)
	end
end

-- origin: the neck; it slides down when he speaks, like a nutcracker's
function DRAW.jaw(l)
	block(l, "Tin", V3(0.54, 0.34, 0.5), cfn(0, 0.26, -0.24))
	ball(l, "Tin", V3(0.42, 0.3, 0.26), cfn(0, 0.18, -0.48))
	block(l, "Socket", V3(0.46, 0.06, 0.3), cfn(0, 0.44, -0.36))
	for i = -2, 2 do
		block(l, "Tooth", V3(0.075, 0.11, 0.05), cfn(i * 0.085, 0.45, -0.5 + math.abs(i) * 0.015))
	end
	ball(l, "Hair", V3(0.2, 0.42, 0.18), cfn(0, 0.02, -0.54) * angles(rad(-12), 0, 0)) -- a beard like a trowel
	ball(l, "HairDark", V3(0.11, 0.26, 0.1), cfn(0, -0.2, -0.56) * angles(rad(-12), 0, 0))
end

function GeneralModel.specs(joint: string, robe: boolean?): { MeshKit.Spec }
	local l = MeshKit.list(joint)
	DRAW[joint](l, robe == true, 1)
	return l.specs
end

-- One model with real joints --------------------------------------------------------------------------------------------

local S = BONES.shoulder
-- joint = { name of the joint it hangs from, where }
local TREE: { { any } } = {
	{ "torso", nil, Vector3.zero },
	{ "key", "torso", GeneralModel.Key },
	{ "head", "torso", Vector3.zero },
	{ "jaw", "head", Vector3.zero },
	{ "armL", "torso", V3(-S.X, S.Y, S.Z) },
	{ "foreL", "armL", V3(0, -BONES.upper, 0) },
	{ "armR", "torso", S },
	{ "foreR", "armR", V3(0, -BONES.upper, 0) },
	{ "legL", nil, V3(-BONES.hip.X, BONES.hip.Y, 0) },
	{ "shinL", "legL", V3(0, -BONES.thigh, 0) },
	{ "legR", nil, BONES.hip },
	{ "shinR", "legR", V3(0, -BONES.thigh, 0) },
}

export type Options = { scale: number?, bust: boolean?, robe: boolean?, offset: Vector3? }

function GeneralModel.build(options: Options?): Model
	local opt: Options = options or {}
	local all: { MeshKit.Spec } = {}
	local origin: { [string]: Vector3 } = {}
	for _, row in TREE do
		local joint: string, on: string?, offset: Vector3 = row[1], row[2], row[3]
		if opt.bust and (string.find(joint, "leg") or string.find(joint, "shin")) then
			continue
		end
		local at = (if on then origin[on] else opt.offset or Vector3.zero) + offset
		origin[joint] = at
		local l = MeshKit.list(joint)
		l.spin, l.on = joint, on
		ball(l, "None", V3(0.05, 0.05, 0.05), cfn(0, 0, 0), joint) -- the pin it turns on
		DRAW[joint](l, opt.robe == true, 1)
		for _, spec in l.specs do
			spec.cf = cfn(at) * spec.cf
			table.insert(all, spec)
		end
	end
	local model = MeshKit.build("GeneralCrumbs", all, GeneralModel.Paint, { scale = opt.scale })
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			d:SetAttribute("Spin", nil) -- he is posed, not spun
			d:SetAttribute("Rest", d.C0.Position)
		end
	end
	model:SetAttribute("Scale", opt.scale or 1)
	GeneralModel.pose(model, "stand", 0)
	return model
end

-- Degrees: x + forward, z + away from the body
type Pose = { torso: Vector3?, head: Vector3?, armL: Vector3?, armR: Vector3?, foreL: number?, foreR: number?, key: number?, jaw: number? }
local POSES: { [string]: (number) -> Pose } = {
	stand = function(t)
		return {
			torso = V3(1, sin(t * 0.7) * 3, 0),
			head = V3(4 + sin(t * 1.1) * 2, sin(t * 0.5) * 16, 0),
			armL = V3(-26, 34, 46), -- hands on his hips
			armR = V3(-26, 34, 46),
			foreL = 84,
			foreR = 84,
			key = 0.5,
		}
	end,
	point = function(t)
		local jab = math.max(0, sin(t * 6)) * 7
		return {
			torso = V3(-9, -14, 0),
			head = V3(-5, 14, 0),
			armL = V3(-26, 34, 46),
			foreL = 84,
			armR = V3(50 + jab, -10, 8), -- from a bent elbow, one finger: never a straight arm
			foreR = 42 - jab,
			key = 1.4,
		}
	end,
	fist = function(t)
		local shake = sin(t * 19)
		return {
			torso = V3(-6, sin(t * 3) * 5, 0),
			head = V3(-8, shake * 3, 0),
			armR = V3(-26, 34, 46),
			foreR = 84,
			armL = V3(70 + shake * 9, 0, 26),
			foreL = 92 + shake * 14,
			key = 2.4,
			jaw = 0.3,
		}
	end,
	shock = function(t)
		local tremble = sin(t * 34)
		return {
			torso = V3(12, 0, tremble),
			head = V3(10 + tremble, 0, 0),
			armL = V3(64, 0, 42 + tremble * 3),
			armR = V3(34, 0, 40 - tremble * 3), -- the finger points at you, never up
			foreL = 88,
			foreR = 52,
			key = 6,
			jaw = 1,
		}
	end,
	down = function(t) -- `clock` counts from the moment he runs out: two jerks, then nothing
		local k = 1 - math.exp(-t * 1.3) * math.abs(cos(t * 5))
		return {
			torso = V3(-24 * k, 0, 4 * k),
			head = V3(-34 * k, 10 * k, 0),
			armL = V3(24 * k, 0, 4),
			armR = V3(20 * k, 0, 4),
			foreL = 8,
			foreR = 10,
			key = 0.7 * math.exp(-t),
			jaw = k * 0.5,
		}
	end,
}

local function turn(a: Vector3?): CFrame
	local v = a or Vector3.zero
	return CFrame.fromEulerAnglesXYZ(rad(v.X), rad(v.Y), rad(v.Z))
end

function GeneralModel.pose(model: Model, name: string, clock: number, talk: number?)
	local p: any = (POSES[name] or POSES.stand)(clock)
	local scale = model:GetAttribute("Scale") :: number
	for _, d in model:GetDescendants() do
		if not d:IsA("Motor6D") then
			continue
		end
		local rest = d:GetAttribute("Rest")
		if typeof(rest) ~= "Vector3" then
			continue
		end
		local joint = d.Name
		local side = string.sub(joint, -1)
		if joint == "key" then
			d.C0 = cfn(rest) * angles(0, 0, clock * (p.key or 0) * 1.6)
		elseif joint == "jaw" then
			d.C0 = cfn(rest - Y * math.max(p.jaw or 0, talk or 0) * 0.17 * scale)
		elseif joint == "torso" then -- he bends at the belt, not at the neck
			local belt = Y * BONES.hip.Y * scale
			d.C0 = cfn(rest + belt) * turn(p.torso) * cfn(-belt)
		elseif joint == "head" then
			d.C0 = cfn(rest) * turn(p.head)
		elseif joint == "armL" or joint == "armR" then
			local a: Vector3 = p[joint] or Vector3.zero
			local s = if side == "L" then -1 else 1
			d.C0 = cfn(rest) * turn(V3(a.X, a.Y * s, a.Z * s))
		elseif joint == "foreL" or joint == "foreR" then
			d.C0 = cfn(rest) * angles(rad(p[joint] or 0), 0, 0)
		end
	end
end

return GeneralModel
