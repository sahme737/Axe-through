--!strict
-- General Rook: a die-cast commander. A graphite coat to the knees, a collar like a wall, a low steel cap cut like the top of a chess
-- rook, and two narrow lights under its brim. He keeps still; that is what frightens people.
--   GeneralModel.build(options?): Model     { scale = 1, bust = false, robe = false, offset = nil }. Faces -Z, the PrimaryPart "Body" is at his neck;
--                                           his soles are GeneralModel.Stand * scale below it. 5.1 tall with his cap at scale 1 (robe: the same coat)
--   GeneralModel.pose(model, name, clock, talk?)   once a frame: "stand" "point" "fist" "shock" "fear" "ease" "down" (he gives up); talk 0..1
--                                           sculpted (Shared/Figures "rook") once his meshes are uploaded, else from parts
--   GeneralModel.specs(joint, robe?)        the bare parts of one joint, for people with bones of their own (client/Story/Cast):
--                                           "torso" "head" "jaw" "armL" "armR" "foreL" "foreR" "legL" "legR" "shinL" "shinR" "key"
--                                           "head" has his brows in it; to move them take "skull", "browL" and "browR" (at GeneralModel.Brow)
--   GeneralModel.Faces                      brows by expression: { up, turn in degrees (+ is angry) }
--   GeneralModel.rook(list, slot, at, w, thick)   his emblem, `w` wide and 1.25 w high, flat, the same from both sides
--   GeneralModel.Paint                      finishes by slot
local Figures = require(script.Parent.Figures)
local MeshKit = require(script.Parent.MeshKit)

type List = MeshKit.List

local GeneralModel = {}

local V3, cfn, angles, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local Y, Z = Vector3.yAxis, Vector3.zAxis
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local M = Enum.Material

GeneralModel.Stand = 3.3
GeneralModel.Bones = { shoulder = V3(0.8, -0.24, 0), upper = 0.78, hip = V3(0.32, -1.72, 0), thigh = 0.86, stand = 3.3 }
GeneralModel.Key = V3(0, -0.72, 0.5)
local BONES = GeneralModel.Bones

GeneralModel.Brow = V3(0.21, 1.075, -0.5) -- his left is -X
GeneralModel.Faces = {
	calm = { 0, 8 },
	angry = { -0.035, 19 },
	proud = { 0.02, 4 },
	shocked = { 0.085, -3 },
	scared = { 0.06, -17 },
	relieved = { -0.045, -3 },
} :: { [string]: { number } }
local BROW = GeneralModel.Brow

GeneralModel.Paint = {
	Tin = { color = rgb(142, 130, 120), reflect = 0.06 }, -- painted skin
	TinDark = { color = rgb(100, 89, 81), reflect = 0.04 },
	Chip = { color = rgb(66, 60, 58), reflect = 0.08, material = M.Metal },
	Hair = { color = rgb(74, 74, 78), reflect = 0.04 },
	Socket = { color = rgb(14, 12, 14) },
	Eye = { color = rgb(255, 150, 36), material = M.Neon },
	Coat = { color = rgb(52, 57, 66), reflect = 0.05 },
	CoatDark = { color = rgb(36, 39, 47), reflect = 0.04 },
	Lining = { color = rgb(104, 30, 30), reflect = 0.03 },
	Steel = { color = rgb(74, 77, 84), reflect = 0.14, material = M.Metal },
	SteelDark = { color = rgb(48, 50, 56), reflect = 0.1, material = M.Metal },
	Boot = { color = rgb(22, 21, 24), reflect = 0.16 },
	Glove = { color = rgb(24, 23, 26), reflect = 0.1 },
	Rook = { color = rgb(216, 132, 36), reflect = 0.05 }, -- the one bright thing on him
	None = { color = rgb(0, 0, 0), clear = 1 },
} :: MeshKit.Finishes

local function each(fn: (number) -> ())
	fn(-1)
	fn(1)
end

-- A plain tower with three battlements. Its middle at `at`, its face along the Z axis of `at`
function GeneralModel.rook(l: List, slot: string, at: CFrame, w: number, thick: number)
	block(l, slot, V3(w, 0.2 * w, thick), at * cfn(0, -0.525 * w, 0))
	block(l, slot, V3(0.76 * w, 0.14 * w, thick), at * cfn(0, -0.36 * w, 0))
	block(l, slot, V3(0.5 * w, 0.52 * w, thick), at * cfn(0, -0.04 * w, 0))
	block(l, slot, V3(0.84 * w, 0.22 * w, thick), at * cfn(0, 0.31 * w, 0))
	for i = -1, 1 do
		block(l, slot, V3(0.17 * w, 0.24 * w, thick), at * cfn(i * 0.335 * w, 0.53 * w, 0))
	end
end

local DRAW: { [string]: (List) -> () } = {}

-- origin: the neck
function DRAW.chest(l)
	-- a broad flat chest over a narrow waist, closed down the middle
	block(l, "Coat", V3(0.92, 0.76, 0.86), cfn(0, -0.48, 0))
	block(l, "Coat", V3(0.7, 0.92, 0.8), cfn(0, -1.16, 0))
	ball(l, "Coat", V3(1.5, 1.16, 0.86), cfn(0, -0.52, 0.03))
	drum(l, "Coat", V3(0, -1.2, 0.04), Y, 0.94, 0.8)
	block(l, "CoatDark", V3(0.3, 0.9, 0.1), cfn(0, -1.12, -0.42))
	each(function(s)
		block(l, "Coat", V3(0.5, 0.74, 0.66), cfn(s * 0.56, -0.47, 0.03) * angles(0, rad(s * -24), rad(s * -3)))
		block(l, "Coat", V3(0.34, 0.92, 0.6), cfn(s * 0.39, -1.14, 0.03) * angles(0, rad(s * -26), rad(s * -9)))
		-- lapels like two blades, from the belt to the shoulders, with a thread of red along the edge
		local lay = cfn(0, 0, -0.475) * angles(0, rad(s * -11), 0)
		local top, low, inner = lay * V3(s * 0.64, -0.1, 0), lay * V3(s * 0.05, -1.02, 0), lay * V3(s * 0.08, -0.1, 0)
		tri(l, "CoatDark", inner, top, low, 0.07)
		rod(l, "Lining", top, low:Lerp(top, 0.06), 0.05)
		-- shoulders: two sharp plates, the points a little higher than the neck
		block(l, "CoatDark", V3(0.72, 0.17, 0.7), cfn(s * 0.76, -0.03, 0.02) * angles(0, 0, rad(s * 9)))
		tri(l, "SteelDark", V3(s * 0.46, 0.06, 0.38), V3(s * 0.46, 0.06, -0.38), V3(s * 1.17, 0.18, 0.38), 0.06)
		tri(l, "SteelDark", V3(s * 1.17, 0.18, -0.16), V3(s * 1.17, 0.18, 0.38), V3(s * 0.46, 0.06, -0.38), 0.06)
		-- the collar: a wall round his neck, open in front, dull red inside
		for i, a in { 47, 80, 116, 154 } do
			local h = ({ 0.46, 0.66, 0.78, 0.82 })[i]
			local at = angles(0, rad(-s * a), 0) * cfn(0, h / 2 - 0.08, -0.5) * angles(rad(-9), 0, 0)
			block(l, "CoatDark", V3(0.4, h, 0.08), at)
			block(l, "Lining", V3(0.36, h - 0.05, 0.03), at * cfn(0, 0, 0.05))
		end
	end)
	for i = 0, 1 do
		block(l, "Steel", V3(0.3, 0.06, 0.06), cfn(0, -1.16 - i * 0.18, -0.48))
	end
	drum(l, "Boot", V3(0, -1.54, 0), Y, 1.12, 0.17) -- belt
	block(l, "SteelDark", V3(0.32, 0.22, 0.08), cfn(0, -1.54, -0.56))
end

-- The skirts of his coat, to the knee, split in front. Origin: the belt, so that they can swing
local BELT = V3(0, -1.54, 0)
function DRAW.coat(l)
	for i = 0, 11 do
		local a = (i + 0.5) / 12 * 2 * pi
		local out = V3(sin(a), 0, -cos(a))
		local turn = angles(0, -a, 0)
		local front = i == 0 or i == 11
		local open = if i == 0 then 13 elseif i == 11 then -13 else 0
		block(
			l,
			if i % 2 == 0 then "Coat" else "CoatDark",
			V3(0.4, 1.3, 0.09),
			cfn(V3(0, -0.66, 0) + out * 0.64) * turn * angles(rad(10), 0, rad(open))
		)
		if front or i == 1 or i == 10 then
			block(l, "Lining", V3(0.36, 1.24, 0.05), cfn(V3(0, -0.66, 0) + out * 0.575) * turn * angles(rad(10), 0, rad(open)))
		end
	end
end

function DRAW.torso(l)
	DRAW.chest(l)
	local from = #l.specs
	DRAW.coat(l)
	for i = from + 1, #l.specs do
		l.specs[i].cf = cfn(BELT) * l.specs[i].cf
	end
end

-- origin: his back, behind the neck: a flat steel winder. He does not talk about it
function DRAW.key(l)
	drum(l, "SteelDark", V3(0, 0, -0.02), Z, 0.36, 0.1)
	rod(l, "SteelDark", V3(0, 0, 0), V3(0, 0, 0.16), 0.12)
	block(l, "Steel", V3(0.44, 0.13, 0.07), cfn(0, 0, 0.18))
end

function DRAW.armL(l)
	ball(l, "Coat", V3(0.5, 0.52, 0.54), cfn(0, 0, 0))
	rod(l, "Coat", Vector3.zero, V3(0, -BONES.upper, 0), 0.41)
end
DRAW.armR = DRAW.armL

local function fore(l: List, side: number, pointing: boolean)
	ball(l, "Coat", V3(0.41, 0.41, 0.41), cfn(0, 0, 0))
	rod(l, "Coat", Vector3.zero, V3(0, -0.44, 0), 0.37)
	drum(l, "CoatDark", V3(0, -0.42, 0), Y, 0.45, 0.26)
	drum(l, "Lining", V3(0, -0.555, 0), Y, 0.42, 0.03)
	drum(l, "Glove", V3(0, -0.6, 0), Y, 0.34, 0.1)
	-- never an open hand: a flat raised palm looks like a salute. Left a fist, right a fist with one finger out
	block(l, "Glove", V3(0.32, 0.32, 0.22), cfn(0, -0.78, -0.02))
	for i = 0, 3 do
		if not (pointing and i == 0) then
			local x = (-0.12 + i * 0.08) * side
			rod(l, "Glove", V3(x, -0.92, 0.01), V3(x, -0.96, -0.16), 0.095) -- knuckles
			rod(l, "Glove", V3(x, -0.96, -0.16), V3(x, -0.78, -0.18), 0.085) -- curled in
		end
	end
	if pointing then
		rod(l, "Glove", V3(-0.12 * side, -0.9, -0.02), V3(-0.12 * side, -1.26, -0.06), 0.1)
	end
	rod(l, "Glove", V3(-0.16 * side, -0.74, -0.11), V3(0.05 * side, -0.85, -0.24), 0.095) -- thumb across
end
function DRAW.foreL(l)
	fore(l, -1, false)
end
function DRAW.foreR(l)
	fore(l, 1, true)
end
function DRAW.legL(l)
	rod(l, "CoatDark", Vector3.zero, V3(0, -BONES.thigh, 0), 0.42)
end
DRAW.legR = DRAW.legL
function DRAW.shinL(l)
	rod(l, "Boot", V3(0, 0.1, 0), V3(0, -0.6, 0), 0.41)
	drum(l, "SteelDark", V3(0, 0.0, 0), Y, 0.46, 0.06)
	ball(l, "Boot", V3(0.4, 0.34, 0.86), cfn(0, -0.58, -0.16))
	block(l, "Socket", V3(0.38, 0.09, 0.78), cfn(0, -0.695, -0.14))
end
DRAW.shinR = DRAW.shinL

-- origin: GeneralModel.Brow on his side
local function brow(l: List, s: number)
	block(l, "Tin", V3(0.36, 0.12, 0.2), cfn(0, 0.03, 0.04) * angles(rad(14), rad(s * -16), 0))
	block(l, "Hair", V3(0.3, 0.045, 0.06), cfn(s * 0.02, 0.0, -0.05) * angles(rad(14), rad(s * -16), 0))
end
function DRAW.browL(l)
	brow(l, -1)
end
function DRAW.browR(l)
	brow(l, 1)
end

-- origin: the neck
function DRAW.skull(l)
	drum(l, "TinDark", V3(0, 0.14, 0), Y, 0.5, 0.56)
	ball(l, "Tin", V3(0.94, 1.16, 1.02), cfn(0, 0.86, 0.04))
	block(l, "Tin", V3(0.62, 0.5, 0.34), cfn(0, 0.8, -0.27))
	block(l, "Hair", V3(0.93, 0.5, 0.5), cfn(0, 1.03, 0.31))
	each(function(s)
		block(l, "Socket", V3(0.27, 0.16, 0.12), cfn(s * 0.2, 0.985, -0.42))
		ball(l, "Eye", V3(0.185, 0.062, 0.1), cfn(s * 0.2, 0.975, -0.47) * angles(0, rad(s * -10), rad(s * 9)), "Eye")
		-- cheekbones like the edge of a shovel, hollow under them
		block(l, "Tin", V3(0.27, 0.11, 0.3), cfn(s * 0.28, 0.85, -0.32) * angles(rad(8), rad(s * 32), rad(s * 14)))
		block(l, "TinDark", V3(0.1, 0.32, 0.36), cfn(s * 0.33, 0.62, -0.25) * angles(0, rad(s * 24), rad(s * -7)))
		block(l, "TinDark", V3(0.02, 0.18, 0.04), cfn(s * 0.21, 0.63, -0.44) * angles(0, 0, rad(s * 24))) -- the line beside his mouth
	end)
	block(l, "Tin", V3(0.15, 0.22, 0.2), cfn(0, 1.0, -0.42)) -- between the eyes
	tri(l, "Tin", V3(0, 0.72, -0.42), V3(0, 0.72, -0.6), V3(0, 1.08, -0.42), 0.12)
	block(l, "TinDark", V3(0.16, 0.05, 0.16), cfn(0, 0.71, -0.47))
	block(l, "Tin", V3(0.38, 0.13, 0.12), cfn(0, 0.62, -0.41))
	-- an old cut through brow and cheek, and where the paint has gone
	rod(l, "Chip", V3(-0.33, 0.9, -0.475), V3(-0.27, 0.6, -0.445), 0.022)
	-- the cap: low, steel, cut like the top of a tower, brought down over his eyes. Everything of it is above 1.3
	drum(l, "SteelDark", V3(0, 1.36, 0.03), Y, 1.07, 0.13)
	drum(l, "Steel", V3(0, 1.47, 0.03), Y, 1.0, 0.14)
	drum(l, "SteelDark", V3(0, 1.57, 0.03), Y, 1.1, 0.08)
	for i = 0, 5 do
		local a = (i + 0.5) / 6 * 2 * pi
		block(l, "SteelDark", V3(0.33, 0.17, 0.15), cfn(sin(a) * 0.465, 1.69, 0.03 - cos(a) * 0.465) * angles(0, -a, 0))
	end
	for i = -2, 2 do -- the brim, a blade in five pieces
		local a = rad(i * 23)
		local long = 0.3 - math.abs(i) * 0.05
		block(
			l,
			"Boot",
			V3(0.33, 0.045, long),
			cfn(sin(a) * 0.55, 1.315 - 0.01 * math.abs(i), 0.03 - cos(a) * (0.46 + long / 2)) * angles(0, -a, 0) * angles(rad(-17), 0, 0)
		)
	end
	GeneralModel.rook(l, "Rook", cfn(0, 1.49, -0.53), 0.19, 0.06)
end

function DRAW.head(l)
	DRAW.skull(l)
	each(function(s)
		local from = #l.specs
		brow(l, s)
		for i = from + 1, #l.specs do
			l.specs[i].cf = cfn(BROW.X * s, BROW.Y, BROW.Z) * angles(0, 0, rad(s * GeneralModel.Faces.calm[2])) * l.specs[i].cf
		end
	end)
end

-- origin: the neck; it slides down when he speaks
function DRAW.jaw(l)
	block(l, "Tin", V3(0.64, 0.26, 0.5), cfn(0, 0.4, -0.17))
	each(function(s)
		block(l, "Tin", V3(0.12, 0.34, 0.4), cfn(s * 0.34, 0.45, -0.08) * angles(0, rad(s * 14), rad(s * -8)))
	end)
	block(l, "Tin", V3(0.36, 0.2, 0.16), cfn(0, 0.36, -0.46)) -- the chin
	block(l, "Socket", V3(0.36, 0.13, 0.1), cfn(0, 0.51, -0.4)) -- his mouth: a line, and dark when it opens
	block(l, "TinDark", V3(0.33, 0.07, 0.05), cfn(0, 0.495, -0.445))
end

function GeneralModel.specs(joint: string, _robe: boolean?): { MeshKit.Spec }
	local l = MeshKit.list(joint)
	DRAW[joint](l)
	return l.specs
end

-- One model with real joints --------------------------------------------------------------------------------------------

local S = BONES.shoulder
-- joint = { name of the joint it hangs from, where }
local TREE: { { any } } = {
	{ "torso", nil, Vector3.zero },
	{ "coat", "torso", BELT }, -- pose() leaves it alone; whoever moves him lets it swing (OpModels)
	{ "key", "torso", GeneralModel.Key },
	{ "head", "torso", Vector3.zero },
	{ "jaw", "head", Vector3.zero },
	{ "browL", "head", V3(-BROW.X, BROW.Y, BROW.Z) },
	{ "browR", "head", BROW },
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
	local sculpted = Figures.parts("rook", opt.scale or 1)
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
		if not sculpted then
			DRAW[if joint == "head" then "skull" elseif joint == "torso" then "chest" else joint](l)
		end
		for _, spec in l.specs do
			spec.cf = cfn(at) * spec.cf
			table.insert(all, spec)
		end
	end
	local model = MeshKit.build("GeneralCrumbs", all, GeneralModel.Paint, { scale = opt.scale })
	for _, one in sculpted or {} do
		local pin = model:FindFirstChild(if one.piece == "chest" then "torso" elseif one.joint == "head" then "head" else one.piece)
		if pin and pin:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Name, weld.Part0, weld.Part1 = one.piece, pin, one.part
			weld.C0 = cfn(one.own.Position * (opt.scale or 1))
			one.part.Anchored = false
			one.part.CFrame = pin.CFrame * weld.C0
			weld.Parent = pin
			one.part.Parent = model
		else
			one.part:Destroy() -- a bust has no legs
		end
	end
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
type Pose = {
	torso: Vector3?,
	head: Vector3?,
	armL: Vector3?,
	armR: Vector3?,
	foreL: number?,
	foreR: number?,
	key: number?,
	jaw: number?,
	face: string?, -- of GeneralModel.Faces
}
local BEHIND, BENT = V3(-20, 122, 14), 70 -- a hand behind his back
local POSES: { [string]: (number) -> Pose } = {
	stand = function(t) -- hands behind his back, his eyes go round slowly
		return {
			torso = V3(0, sin(t * 0.5) * 2, 0),
			head = V3(-4 + sin(t * 0.8), sin(t * 0.4) * 13, 0),
			armL = BEHIND,
			armR = BEHIND,
			foreL = BENT,
			foreR = BENT,
			key = 0.2,
			face = "calm",
		}
	end,
	point = function(t) -- one finger, chin up: an order
		local push = math.max(0, sin(t * 2.4)) * 5
		return {
			torso = V3(3, -12, 0),
			head = V3(4, 12, 0),
			armL = BEHIND,
			foreL = BENT,
			armR = V3(50 + push, -10, 8), -- from a bent elbow, one finger: never a straight arm
			foreR = 42 - push,
			key = 0.3,
			face = "proud",
		}
	end,
	fist = function(t) -- a fist closes in front of him, his head comes down
		local grip = sin(t * 9) * math.max(0, sin(t * 1.7))
		return {
			torso = V3(-5, sin(t * 1.1) * 3, 0),
			head = V3(-10, grip, 0),
			armR = BEHIND,
			foreR = BENT,
			armL = V3(34 + grip, 26, 12),
			foreL = 92 + grip * 2,
			key = 0.5,
			face = "angry",
		}
	end,
	shock = function(t) -- half a step back, one arm up in front of him
		local tremble = sin(t * 23)
		return {
			torso = V3(9, 6, tremble * 0.3),
			head = V3(6 + tremble * 0.4, -6, 0),
			armL = V3(44, 42, 20),
			armR = V3(-14, 0, 22), -- the finger points at the floor, never up
			foreL = 86,
			foreR = 28,
			key = 1.4,
			jaw = 0.35,
			face = "shocked",
		}
	end,
	fear = function(t) -- shoulders in, his eyes go to the door
		return {
			torso = V3(5, 4, 0),
			head = V3(-5, sin(t * 3.1) * 15, 0),
			armL = V3(18, 48, 8),
			armR = V3(-12, 0, 16),
			foreL = 80,
			foreR = 34,
			key = 1.8,
			jaw = 0.15,
			face = "scared",
		}
	end,
	ease = function(t) -- he breathes out
		return {
			torso = V3(-2 + sin(t * 1.3), 0, 0),
			head = V3(-10 + sin(t * 1.3) * 2, -6, 3),
			armL = V3(2, 0, 9),
			armR = V3(-4, 0, 9),
			foreL = 16,
			foreR = 18,
			key = 0.1,
			face = "relieved",
		}
	end,
	down = function(t) -- `clock` counts from the moment he gives up: the head sinks, then nothing
		local k = 1 - math.exp(-t * 1.6)
		return {
			torso = V3(-13 * k, 0, 2 * k),
			head = V3(-26 * k, 6 * k, 0),
			armL = V3(12 * k, 0, 6),
			armR = V3(10 * k, 0, 6),
			foreL = 10,
			foreR = 12,
			key = 0.7 * math.exp(-t),
			face = "relieved",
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
	local face = GeneralModel.Faces[p.face or "calm"]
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
			d.C0 = cfn(rest - Y * math.max(p.jaw or 0, talk or 0) * 0.13 * scale)
		elseif joint == "browL" or joint == "browR" then
			d.C0 = cfn(rest + Y * face[1] * scale) * angles(0, 0, rad(if side == "L" then -face[2] else face[2]))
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
