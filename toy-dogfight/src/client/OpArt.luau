--!strict
-- How the stars of the missions are drawn: old, heavy and a little frightening, so that what they do is funnier.
-- Each function fills a list of parts round its own joint; OpModels builds, places and moves them.
--   OpArt.Paint                     finishes by slot; "Collar" and "Eye" glow, the rest is worn
--   OpArt.<name>(list)              origins: see the line above each function
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GeneralModel = require(Shared.GeneralModel)
local MeshKit = require(Shared.MeshKit)
local OpRules = require(Shared.OpRules)

type List = MeshKit.List

local V3, cfn, angles, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local ball, block, rod, drum, tri, frame = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri, MeshKit.frame
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local M = Enum.Material
local P = OpRules.Parts

local OpArt = {}

OpArt.Paint = {
	Gold = { color = rgb(206, 158, 66), reflect = 0.2, material = M.Metal },
	Brass = { color = rgb(150, 112, 56), reflect = 0.12, material = M.Metal },
	Iron = { color = rgb(56, 58, 64), reflect = 0.08, material = M.Metal },
	Steel = { color = rgb(128, 134, 142), reflect = 0.12, material = M.Metal },
	Wood = { color = rgb(112, 76, 50), material = M.Wood },
	WoodDark = { color = rgb(70, 48, 36), material = M.Wood },
	WoodPale = { color = rgb(148, 108, 72), material = M.Wood },
	Oxblood = { color = rgb(118, 34, 34), material = M.Wood },
	Rope = { color = rgb(150, 124, 84) },
	Sail = { color = rgb(196, 178, 142), material = M.Fabric },
	SailDark = { color = rgb(158, 138, 106), material = M.Fabric },
	Rook = GeneralModel.Paint.Rook, -- his emblem
	Ink = { color = rgb(26, 24, 30), reflect = 0.03 },
	Flag = { color = rgb(30, 28, 34), material = M.Fabric },
	White = { color = rgb(232, 226, 210), reflect = 0.05 },
	Red = { color = rgb(170, 32, 38), reflect = 0.08 },
	Navy = { color = rgb(30, 42, 74), reflect = 0.06 },
	Bone = { color = rgb(214, 194, 156), material = M.Limestone },
	BoneDark = { color = rgb(158, 134, 98), material = M.Limestone },
	Tooth = { color = rgb(240, 228, 196), reflect = 0.08 },
	Claw = { color = rgb(62, 50, 42), reflect = 0.08 },
	Leather = { color = rgb(74, 40, 28), material = M.Leather },
	Eye = { color = rgb(255, 150, 40), material = M.Neon },
	Fire = { color = rgb(255, 176, 84), material = M.Neon },
	Collar = { color = rgb(66, 34, 22), reflect = 0.1 },
	Weak = { color = rgb(255, 138, 44), material = M.Neon }, -- what is behind the armour of a boss; OpModels puts it out
	Plate = { color = rgb(46, 48, 54), reflect = 0.06, material = M.Metal },
	PlateEdge = { color = rgb(96, 94, 92), reflect = 0.12, material = M.Metal },
	Duck = { color = rgb(250, 190, 22), reflect = 0.12 },
	Orange = { color = rgb(226, 98, 22), reflect = 0.12 },
	Soap = { color = rgb(196, 238, 255), reflect = 0.25, clear = 0.62 },
	Shine = { color = rgb(255, 255, 255), clear = 0.25 },
} :: MeshKit.Finishes

local function each(fn: (number) -> ())
	fn(-1)
	fn(1)
end
local function fine(l: List, fn: () -> ())
	l.detail = true
	fn()
	l.detail = false
end
-- everything drawn after the first `n` parts, bigger round `at`
local function grow(l: List, n: number, at: Vector3, k: number)
	for i = n + 1, #l.specs do
		local spec = l.specs[i]
		spec.size *= k
		spec.cf = CFrame.new(at + (spec.cf.Position - at) * k) * spec.cf.Rotation
	end
end
-- a pointed thing: a tooth, a claw, a blade; `wide` along `back`, sharp at `tip`
local function spike(l: List, slot: string, root: Vector3, tip: Vector3, back: Vector3, thick: number)
	tri(l, slot, root, root + back, tip, thick)
end

-- Rexy ----------------------------------------------------------------------------------------------------------------
-- A museum skeleton who was given a job. Hips over the origin, he looks at -Z.

local HIPS, NECK, HEAD = V3(0, 29, 0), P.Collar, P.Head

local function vertebra(l: List, at: Vector3, dir: Vector3, wide: number, spine: number, slot: string)
	drum(l, slot, at, dir, wide, wide * 0.72)
	fine(l, function()
		drum(l, "BoneDark", at + dir.Unit * wide * 0.42, dir, wide * 0.72, wide * 0.3)
	end)
	local up = V3(0, 1, 0.35).Unit
	local back = V3(0, 0, wide * 0.6)
	block(l, slot, V3(wide * 0.22, spine, wide * 0.6), CFrame.fromMatrix(at + up * (wide * 0.4 + spine / 2), X, up, X:Cross(up)))
	fine(l, function() -- wings to both sides
		rod(l, slot, at + V3(-wide * 0.95, wide * 0.22, 0) + back * 0.3, at + V3(wide * 0.95, wide * 0.22, 0) + back * 0.3, wide * 0.24)
	end)
end

-- origin: the floor under the hips
function OpArt.trunk(l: List)
	local from, to = HIPS + V3(0, 2, 5), NECK + V3(0, 0, 3)
	local function back(f: number): Vector3
		return from:Lerp(to, f) + V3(0, sin(f * pi) * 2.8, 0)
	end
	for i = 0, 9 do
		local f = i / 9
		vertebra(l, back(f), back(f + 0.05) - back(f - 0.05), 3.5 - math.abs(f - 0.35) * 1.4, 3.6 - f * 1.4, "Bone")
	end
	rod(l, "Steel", back(0) - Y * 1.6, back(1) - Y * 1.6, 0.5) -- the rod the museum put in
	each(function(s)
		-- pelvis: a great blade, a boot in front, a spur behind
		ball(l, "Bone", V3(1.6, 8.4, 13), cfn(s * 2.9, 31, 1.4) * angles(rad(-8), 0, rad(s * -10)))
		ball(l, "BoneDark", V3(1.9, 3.4, 3.4), cfn(s * 3.7, 29, 1))
		rod(l, "Bone", V3(s * 2.6, 28, -1), V3(s * 0.9, 18.5, -6.5), 1.7)
		rod(l, "Bone", V3(s * 2.6, 28, 3), V3(s * 0.9, 21, 9), 1.3)
		for i = 0, 6 do -- ribs in three bends, deepest behind the shoulders
			local at = back(0.24 + i * 0.105) - Y * 0.4
			local deep = 1 - math.abs(i - 3.6) * 0.13
			local a = at + V3(s * 5.2 * deep, -2.4, 0.4)
			local b = at + V3(s * 6.4 * deep, -7.4 * deep, -0.8)
			local c = at + V3(s * 2.6 * deep, -13 * deep, -2.6)
			rod(l, "Bone", at, a, 1)
			rod(l, "Bone", a, b, 0.95)
			rod(l, if i % 2 == 0 then "BoneDark" else "Bone", b, c, 0.8)
			ball(l, "Bone", V3(1, 1, 1), cfn(a))
			ball(l, "Bone", V3(0.95, 0.95, 0.95), cfn(b))
		end
		-- shoulder blade, and very small arms he is very proud of
		local shoulder = NECK + V3(s * 4.4, -8.5, 6)
		local top = shoulder + V3(s * 1.2, 8, 9)
		ball(l, "Bone", V3((top - shoulder).Magnitude, 2.8, 0.9), frame((shoulder + top) / 2, top - shoulder, X))
		local elbow = shoulder + V3(s * 1, -4.6, 1)
		local wrist = elbow + V3(-s * 0.8, 0.6, -4)
		rod(l, "Bone", shoulder, elbow, 1.2)
		ball(l, "BoneDark", V3(1.6, 1.6, 1.6), cfn(elbow))
		rod(l, "Bone", elbow, wrist, 0.9)
		each(function(k)
			spike(l, "Claw", wrist + V3(k * 0.5, 0, 0), wrist + V3(k * 0.8, -1.4, -2.6), V3(0, 0.9, 0), 0.5)
		end)
	end)
	fine(l, function()
		for i = 0, 3 do -- belly ribs
			local at = V3(0, 24.4 - i * 0.7, -1 - i * 3)
			each(function(s)
				rod(l, "BoneDark", at, at + V3(s * 3, 1.6, 1), 0.6)
			end)
		end
	end)
end

-- origin: where the neck begins, P.Collar
function OpArt.head(l: List)
	local to = HEAD - NECK
	for i = 0, 3 do
		vertebra(l, to * (i * 0.16) + Y * sin(i / 3 * pi) * 0.8, to, 3.2, 1.8, if i % 2 == 0 then "BoneDark" else "Bone")
	end
	local h = to + V3(0, 0.6, 0)
	local function at(x: number, y: number, z: number): Vector3
		return h + V3(x, y, z)
	end
	local first = #l.specs
	ball(l, "Bone", V3(6.2, 5.2, 6.6), cfn(at(0, 1.4, 3.6))) -- brain case
	block(l, "Bone", V3(5.6, 1.4, 5), cfn(at(0, 3.9, 3.4)) * angles(rad(-6), 0, 0))
	-- the snout: a long beam falling to the nose, open sides, a heavy jaw line
	local a, b = at(0, 5, 2), at(0, 1.4, -11)
	block(l, "Bone", V3((b - a).Magnitude, 1.8, 3.2), frame((a + b) / 2, b - a))
	ball(l, "Bone", V3(3.6, 2.6, 15), CFrame.lookAt((a + b) / 2 + Y * 0.5, b + Y * 0.5))
	block(l, "Bone", V3(3.6, 3.2, 4), cfn(at(0, -0.2, -10.8)) * angles(rad(-14), 0, 0))
	ball(l, "Bone", V3(4, 3.6, 3), cfn(at(0, -0.3, -12.3)))
	block(l, "Ink", V3(3.4, 4, 9), cfn(at(0, 0.8, -4.5)))
	each(function(s)
		local x = s * 2.7
		tri(l, "Bone", at(x + s * 0.7, -1.9, 0.5), at(x - s * 0.8, -1.9, -12.2), at(x + s * 0.4, 1.2, 0.5), 1.5)
		tri(l, "Bone", at(x - s * 0.6, 2.2, -9.4), at(x, 2.2, -5.6), at(x - s * 0.7, -1.6, -9.4), 1.3)
		rod(l, "Bone", at(s * 3, 3.6, -3.4), at(s * 3.5, -1.2, -3), 1.4) -- bar before the eye
		rod(l, "Bone", at(s * 3.4, 4, 3.4), at(s * 4.2, -1.4, 4.6), 1.6) -- and behind
		rod(l, "Bone", at(s * 3.4, -1.4, 0), at(s * 4.4, -1.6, 6.4), 1.5) -- cheek
		ball(l, "BoneDark", V3(2.2, 2.8, 2.6), cfn(at(s * 4.1, -1.8, 6)))
		-- the eye: a coal deep in its hole under a hard brow
		ball(l, "Ink", V3(2.6, 3.6, 4.4), cfn(at(s * 2.7, 1.7, 0.6)))
		ball(l, "Eye", V3(1.2, 0.9, 1.7), cfn(at(s * 3.8, 1.9, -0.1)) * angles(rad(14), 0, 0), "Eye")
		block(l, "Bone", V3(2, 1.5, 6.4), cfn(at(s * 3.2, 4, 0.2)) * angles(rad(-17), rad(s * -8), rad(s * -10)))
		spike(l, "Bone", at(s * 3.6, 4.4, 1.4), at(s * 4, 7, 2.8), V3(0, -0.6, 3), 1.1) -- a horn over it
		ball(l, "Ink", V3(0.8, 1.1, 1.9), cfn(at(s * 1.72, 0.7, -11.6)) * angles(rad(-20), 0, 0))
		for i = 0, 7 do -- teeth, long and short, all raked back
			local z = -12 + i * 1.75
			local out = s * (1.5 + math.min(i, 5) * 0.34)
			local long = if i == 1 or i == 4 then 4.6 elseif i % 2 == 0 then 3.4 else 2.5
			spike(l, "Tooth", at(out, -1.7, z), at(out + s * 0.2, -1.7 - long, z + 1.1), V3(0, 0, 1.35), 0.75)
		end
	end)
	fine(l, function()
		for i = 0, 3 do -- a scarred ridge along the nose
			ball(l, "BoneDark", V3(1.3, 1, 1.8), cfn(a:Lerp(b, 0.15 + i * 0.2) + Y * 1.6))
		end
		rod(l, "Ink", at(-1.7, 4.8, -2), at(0.7, 3.9, -4.8), 0.25)
		rod(l, "Ink", at(-1.2, 4.6, -3.4), at(1.5, 3.7, -5.2), 0.2)
	end)
	grow(l, first, h, 1.22)
end

-- origin: its hinge
function OpArt.jaw(l: List)
	each(function(s)
		local a, b = V3(s * 3.9, 0, 0), V3(s * 0.9, -1.2, -15)
		block(l, "Bone", V3((b - a).Magnitude, 1.7, 1.2), frame((a + b) / 2, b - a))
		tri(l, "Bone", a + V3(0, 0, -6), a + V3(0, 0, 0.4), a + V3(0, -3, -4), 1.1)
		ball(l, "BoneDark", V3(1.8, 2.4, 2.6), cfn(a))
		for i = 0, 6 do
			local p = a:Lerp(b, 0.36 + i * 0.1)
			local long = if i % 2 == 0 then 3 else 2.1
			spike(l, "Tooth", p + V3(0, 0.6, 0), p + V3(0, 0.6 + long, 1), V3(0, 0, 1.2), 0.7)
		end
	end)
	ball(l, "Bone", V3(3.4, 2.4, 3.4), cfn(0, -1.6, -14.8))
	grow(l, 0, Vector3.zero, 1.22)
end

-- origin: the hip
function OpArt.leg(l: List)
	local knee, ankle, foot = V3(0, -12, -5.4), V3(0, -23, 3.2), V3(0, -27.2, -0.6)
	rod(l, "Bone", V3(0, 0.6, 0), knee, 2.4)
	ball(l, "Bone", V3(3.6, 3.8, 3.6), cfn(0, 0.4, 0))
	ball(l, "Bone", V3(3.8, 3.6, 4.2), cfn(knee))
	ball(l, "BoneDark", V3(2, 2.6, 1.6), cfn(knee + V3(0, 0.4, -2)))
	rod(l, "Bone", knee, ankle, 1.7)
	rod(l, "BoneDark", knee + V3(1.3, -0.6, 0.8), ankle + V3(0.7, 0.6, 0), 0.8)
	ball(l, "BoneDark", V3(2.8, 2.6, 3), cfn(ankle))
	for i = -1, 1 do
		rod(l, "Bone", ankle + V3(i * 0.7, 0, 0), foot + V3(i * 1.2, 0, 0), 1)
		local toe = foot + V3(i * 2.8, -0.5, -4.6)
		rod(l, "Bone", foot + V3(i * 1.2, 0, 0), toe, 1.3)
		ball(l, "BoneDark", V3(1.5, 1.4, 1.6), cfn(toe))
		spike(l, "Claw", toe + V3(0, 0.6, -0.3), toe + V3(i * 0.6, -0.4, -3.4), V3(0, -1.2, 0), 1)
	end
	spike(l, "Claw", foot + V3(0, 0.4, 0.8), foot + V3(0, -0.2, 3), V3(0, -1, 0), 0.8)
end

-- origin: the end of the bone before it; 6.4 long, the first of six is the thickest
function OpArt.tail(l: List, i: number)
	local w = 3.4 - i * 0.44
	rod(l, "BoneDark", V3(0, 0, -0.4), V3(0, 0, 6.4), w * 0.34)
	for k = 0, 1 do
		vertebra(l, V3(0, 0, 1.5 + k * 3.2), Z, w - k * 0.2, math.max(2.8 - i * 0.5, 0.5), if k == 0 then "Bone" else "BoneDark")
		if i < 4 then
			spike(l, "Bone", V3(0, -w * 0.4, 1.2 + k * 3.2), V3(0, -w * 0.4 - 2.6 + i * 0.5, 3 + k * 3.2), V3(0, 0, 1), 0.5)
		end
	end
	if i == 5 then -- it still has its label
		fine(l, function()
			rod(l, "Rope", V3(0, 0, 5), V3(0.6, -2.4, 5.4), 0.16)
			block(l, "White", V3(2.8, 1.8, 0.14), cfn(0.8, -3.2, 5.5) * angles(0, rad(20), rad(-12)))
			block(l, "Red", V3(2, 0.3, 0.2), cfn(0.8, -3, 5.5) * angles(0, rad(20), rad(-12)))
		end)
	end
end

-- origin: its middle; Z along the neck
function OpArt.collar(l: List)
	for i = 0, 11 do
		local a = (i + 0.5) / 12 * 2 * pi
		local turn = angles(0, 0, a)
		block(l, "Leather", V3(1.5, 2.9, 3.6), turn * cfn(4.7, 0, 0))
		block(l, "Collar", V3(0.9, 1.5, 1.5), turn * cfn(5.4, 0, 0))
		fine(l, function()
			each(function(s)
				block(l, "Iron", V3(1.7, 2.9, 0.5), turn * cfn(4.75, 0, s * 1.75))
			end)
		end)
		local b = i / 12 * 2 * pi
		local out = V3(cos(b), sin(b), 0)
		spike(l, "Iron", out * 5.2 - Z * 0.8, out * 8.4, Z * 1.6, 0.9)
		spike(l, "Iron", out * 5.2 + Z * 0.8, out * 8.4, Z * -1.6, 0.9)
	end
	drum(l, "Brass", V3(0, -9.2, -0.4), Z, 5, 0.5) -- his name tag
	drum(l, "Gold", V3(0, -9.2, -0.4), Z, 4.2, 0.6)
	block(l, "Ink", V3(2.4, 0.5, 0.8), cfn(0, -9, -0.4))
	each(function(s) -- a bone, of course
		ball(l, "Ink", V3(0.8, 0.8, 0.8), cfn(s * 1.2, -8.7, -0.4))
		ball(l, "Ink", V3(0.8, 0.8, 0.8), cfn(s * 1.2, -9.4, -0.4))
	end)
end

-- The Black Tide -----------------------------------------------------------------------------------------------------------
-- A black old galleon that somebody patched with iron. Origin on the water, bow at -Z.

local STATIONS = { -19, -16.5, -13, -7, 0, 8, 14, 18.5 }
local FULL = { 0.06, 0.4, 0.7, 0.93, 1, 0.98, 0.9, 0.8 } -- how wide she is there
local LEVELS = { -4, -0.6, 2.8, 6.2, 9.4, 12.4 }
local WIDE = { 2.4, 6, 8.2, 9.3, 9.6, 9.1 }
local function shell(i: number, j: number, s: number): Vector3
	local z = STATIONS[i]
	local rake = if i == 1 then (LEVELS[j] - 12) * -0.32 elseif i == 8 then (LEVELS[j] - 4) * 0.2 else 0
	return V3(s * WIDE[j] * FULL[i], LEVELS[j] + (z / 19) ^ 2 * 1.9, z + rake)
end

function OpArt.hull(l: List)
	local slots = { "WoodDark", "Wood", "WoodDark", "Oxblood", "Wood" }
	each(function(s)
		for j = 1, 5 do
			for i = 1, 7 do
				local a = (shell(i, j, s) + shell(i, j + 1, s)) / 2
				local b = (shell(i + 1, j, s) + shell(i + 1, j + 1, s)) / 2
				local up = (shell(i, j + 1, s) + shell(i + 1, j + 1, s)) - (shell(i, j, s) + shell(i + 1, j, s))
				local tall = up.Magnitude / 2
				local slot = if (i * 3 + j * 5) % 11 == 0 then "WoodPale" else slots[j]
				block(l, slot, V3((b - a).Magnitude + 0.5, tall + 0.1, 1.1), frame((a + b) / 2, b - a, up))
			end
		end
		for i = 1, 7 do -- rails
			local a, b = shell(i, 6, s) + Y * 0.2, shell(i + 1, 6, s) + Y * 0.2
			block(l, "Brass", V3((b - a).Magnitude + 0.3, 0.6, 1.7), frame((a + b) / 2, b - a))
			local c, d = shell(i, 4, s), shell(i + 1, 4, s)
			fine(l, function()
				block(l, "WoodPale", V3((d - c).Magnitude + 0.3, 0.45, 1.6), frame((c + d) / 2, d - c))
			end)
		end
		for i = 0, 3 do -- gun ports; their lids and the fire behind: OpArt.lids, OpArt.embers
			local at = V3(s * 9.8, 7.6, -7 + i * 6)
			block(l, "Ink", V3(0.8, 2, 2.4), cfn(at))
		end
		fine(l, function() -- shrouds from the rail to where the mast is
			for k = 0, 2 do
				rod(l, "Rope", V3(s * 9.2, 12.6, 0 + k * 2.6), V3(s * 1.4, 34, 2), 0.24)
			end
			for k = 0, 4 do
				local f = 0.14 + k * 0.13
				local near, far = V3(s * 9.2, 12.6, 0):Lerp(V3(s * 1.4, 34, 2), f), V3(s * 9.2, 12.6, 5.2):Lerp(V3(s * 1.4, 34, 2), f)
				rod(l, "Rope", near, far, 0.18)
			end
			block(l, "Plate", V3(0.6, 3.4, 4), cfn(s * 9.45, 3.8, 3) * angles(0, 0, rad(s * -18))) -- a patch
			for i = 0, 2 do
				ball(l, "Iron", V3(0.5, 0.5, 0.5), cfn(s * 9.7, 3 + i * 0.9, 1.8 + i * 1.1))
			end
		end)
	end)
	-- decks
	block(l, "WoodPale", V3(17, 0.8, 26), cfn(0, 10, 1))
	block(l, "WoodPale", V3(11, 0.8, 7), cfn(0, 11, -13))
	block(l, "Ink", V3(12, 11, 28), cfn(0, 4, 1)) -- nothing to see through the seams
	-- the stern castle: two rows of lit windows, gilt and rot
	block(l, "Wood", V3(16.4, 5.4, 7.4), cfn(0, 13, 15))
	block(l, "Oxblood", V3(15.4, 4.4, 6.6), cfn(0, 17.6, 15.6) * angles(rad(-4), 0, 0))
	block(l, "WoodPale", V3(17.4, 0.7, 8.6), cfn(0, 15.6, 15))
	block(l, "Brass", V3(17, 0.8, 8), cfn(0, 20.1, 15.6) * angles(rad(-4), 0, 0))
	local stern = 19.1
	block(l, "WoodDark", V3(15.6, 13, 1), cfn(0, 6, 18.8) * angles(rad(9), 0, 0))
	for row = 0, 1 do
		for i = -2, 2 do
			local at = V3(i * 2.8, 13 + row * 4.4, stern + row * 0.35)
			block(l, "Weak", V3(1.9, 2.7, 0.4), cfn(at)) -- lit only while her ports are open
			block(l, "WoodDark", V3(0.22, 2.8, 0.6), cfn(at))
			block(l, "WoodDark", V3(2, 0.22, 0.6), cfn(at))
			fine(l, function()
				block(l, "Brass", V3(2.5, 0.35, 0.8), cfn(at - Y * 1.6))
			end)
		end
	end
	block(l, "Plate", V3(6.6, 7.6, 0.6), cfn(0, 7.4, 19.7) * angles(rad(9), 0, 0)) -- an iron plate with his tower on it
	GeneralModel.rook(l, "Rook", cfn(0, 7.4, 20.1) * angles(rad(9), 0, 0), 4.6, 0.5)
	each(function(s) -- lanterns and corner posts
		rod(l, "Brass", V3(s * 7.4, 20, 18.6), V3(s * 7.6, 22.6, 19.4), 0.4)
		drum(l, "Fire", V3(s * 7.6, 23.8, 19.4), Y, 1.5, 2)
		drum(l, "Iron", V3(s * 7.6, 25, 19.4), Y, 2, 0.5)
		drum(l, "Iron", V3(s * 7.6, 22.7, 19.4), Y, 1.9, 0.4)
		ball(l, "Brass", V3(1.4, 11, 1.4), cfn(s * 8.1, 15, 18.7))
	end)
	-- bow: a long bowsprit, a ram and an armoured prow
	rod(l, "WoodDark", V3(0, 11, -15), V3(0, 19, -31), 1.3)
	rod(l, "WoodDark", V3(0, 12.6, -18.4), V3(0, -3.4, -15.4), 1.4)
	fine(l, function()
		rod(l, "Rope", V3(0, 18.6, -30.4), V3(0, 43, 0), 0.2)
		each(function(s)
			rod(l, "Rope", V3(0, 17, -27), V3(s * 5, 12.6, -14.4), 0.2)
		end)
	end)
	each(function(s) -- two armour plates that meet in an edge, a slit of light in each
		block(l, "Plate", V3(4.6, 7.6, 0.8), cfn(s * 1.75, 8.4, -19.9) * angles(0, rad(s * -38), 0))
		block(l, "PlateEdge", V3(4.8, 0.6, 1.1), cfn(s * 1.75, 12, -19.9) * angles(0, rad(s * -38), 0))
		block(l, "PlateEdge", V3(4.8, 0.6, 1.1), cfn(s * 1.75, 4.8, -19.9) * angles(0, rad(s * -38), 0))
		block(l, "Ink", V3(2.9, 1.1, 0.5), cfn(s * 1.9, 9.8, -20.2) * angles(0, rad(s * -38), rad(s * 9)))
		block(l, "Eye", V3(2.3, 0.45, 0.4), cfn(s * 1.92, 9.8, -20.36) * angles(0, rad(s * -38), rad(s * 9)), "Eye")
		fine(l, function()
			for i = 0, 2 do
				ball(l, "Iron", V3(0.5, 0.5, 0.5), cfn(s * (0.9 + i * 0.95), 6.2, -20.95 + i * 0.75))
			end
		end)
	end)
	rod(l, "PlateEdge", V3(0, 3.6, -20.6), V3(0, 12.8, -21.6), 0.9)
end

-- origin: its foot on the deck
function OpArt.mast(l: List)
	rod(l, "WoodDark", V3(0, 0, 0), V3(0, 24, 0), 1.8)
	rod(l, "Wood", V3(0, 23, 0), V3(0, 40, 0), 1.2)
	for k = 0, 2 do
		drum(l, "Iron", V3(0, 5 + k * 7, 0), Y, 2.1, 0.5)
	end
	drum(l, "Wood", V3(0, 27.6, 0), Y, 5, 0.7) -- crow's nest
	drum(l, "WoodDark", V3(0, 28.8, 0), Y, 5.4, 0.5)
	fine(l, function()
		for i = 0, 7 do
			local a = i / 8 * 2 * pi
			rod(l, "WoodDark", V3(cos(a) * 2.4, 27.6, sin(a) * 2.4), V3(cos(a) * 2.5, 29, sin(a) * 2.5), 0.4)
		end
	end)
	for k = 0, 1 do -- two old square sails, full of wind and holes
		local w, y, h = 25 - k * 8, 14.4 + k * 19.6, 12 - k * 3.4
		rod(l, "WoodDark", V3(-w / 2 - 1.6, y + h / 2, -0.6), V3(w / 2 + 1.6, y + h / 2, -0.6), 0.9)
		for i = 0, 6 do
			local x = (i - 3) / 7
			for j = 0, 2 do
				if (k == 0 and i == 5 and j == 2) or (k == 1 and i == 1 and j == 2) then
					continue -- a cannon ball was here
				end
				local v = (j - 1) / 3
				local belly = -0.8 - 3.6 * (1 - (x * 2) ^ 2 * 0.8) * (1 - (v * 1.7) ^ 2 * 0.7)
				block(
					l,
					if (i + j * 2 + k) % 5 == 0 then "SailDark" else "Sail",
					V3(w / 7 * (1 + math.abs(x) * 1.3) + 0.5, h / 3 + 0.5, 0.3),
					cfn(x * w, y - v * h, belly) * angles(rad(-v * 34), rad(x * 78), 0)
				)
			end
		end
		for i = -3, 3 do -- a torn hem
			spike(
				l,
				"Sail",
				V3((i - 0.4) * w / 7, y - h / 2 - 0.1, -1.6),
				V3(i * w / 7, y - h / 2 - 1.2 - (i * i) % 3 * 0.6, -1.4),
				V3(w / 9, 0, 0),
				0.25
			)
		end
	end
	GeneralModel.rook(l, "Rook", cfn(0, 14.6, -4.95), 5, 0.4) -- his tower
	-- a black flag, in three folds
	for i = 0, 2 do
		block(
			l,
			"Flag",
			V3(0.25, 4.4 - i * 0.5, 3.2),
			cfn(sin(i * 1.6) * 0.5, 38 - i * 0.3, 2 + i * 3) * angles(0, rad(if i % 2 == 0 then 14 else -14), 0)
		)
	end
	each(function(s)
		GeneralModel.rook(l, "Rook", cfn(s * 0.24, 37.8, 3.4) * angles(0, rad(90), 0), 2.3, 0.2) -- the same tower
	end)
end

-- origin: the middle of the barrel, points at -Z
function OpArt.cannon(l: List)
	rod(l, "Iron", V3(0, 0, 3.4), V3(0, 0, -5.4), 3.2)
	rod(l, "Iron", V3(0, 0, 3.6), V3(0, 0, 0.4), 4)
	drum(l, "Gold", V3(0, 0, 0.3), Z, 4.3, 0.5)
	drum(l, "Gold", V3(0, 0, -2.8), Z, 3.6, 0.4)
	drum(l, "Gold", V3(0, 0, -5.4), Z, 4.3, 1.1)
	drum(l, "Fire", V3(0, 0, -5.95), Z, 2.3, 0.12)
	drum(l, "Gold", V3(0, 0, 3.7), Z, 4.2, 0.5)
	ball(l, "Iron", V3(1.5, 1.5, 1.8), cfn(0, 0, 4.6))
	each(function(s)
		block(l, "Oxblood", V3(0.9, 2.4, 6.6), cfn(s * 2.3, -1.9, 0.6))
		tri(l, "Oxblood", V3(s * 2.3, -0.7, 0), V3(s * 2.3, -0.7, 3.8), V3(s * 2.3, 0.7, 0), 0.9)
		for k = 0, 1 do
			drum(l, "WoodDark", V3(s * 3, -3.2, -1.6 + k * 4.4), X, 2.1, 0.8)
			drum(l, "Iron", V3(s * 3.3, -3.2, -1.6 + k * 4.4), X, 0.9, 0.5)
		end
	end)
end

-- Armour of the bosses: dark plates over something hot. Shut they touch, open they stand apart ------------------------------------------
-- Every plate function draws one half, s = -1 or 1; `...Hot` is what lies behind it

local function rivet(l: List, at: Vector3)
	ball(l, "PlateEdge", V3(0.5, 0.5, 0.5), cfn(at))
end

-- origin: the middle of the collar. A ring of plates that slides along the neck
function OpArt.collarPlates(s: number): (List) -> ()
	return function(l)
		for i = 0, 11 do
			local turn = angles(0, 0, (i + 0.5) / 12 * 2 * pi)
			block(l, "Plate", V3(0.9, 3.5, 2.5), turn * cfn(6.4, 0, s * 1.27))
			block(l, "PlateEdge", V3(1.2, 3.6, 0.45), turn * cfn(6.45, 0, s * 0.28))
			fine(l, function()
				rivet(l, turn * V3(6.9, 0, s * 1.7))
			end)
		end
	end
end
function OpArt.collarHot(l: List)
	for i = 0, 11 do
		-- twelve coals in an iron grate: spots of fire to aim at, not one flat band of light
		local turn = angles(0, 0, (i + 0.5) / 12 * 2 * pi)
		block(l, "PlateEdge", V3(0.6, 3.2, 4.8), turn * cfn(5.6, 0, 0))
		block(l, "PlateEdge", V3(0.9, 0.5, 4.8), angles(0, 0, i / 12 * 2 * pi) * cfn(6.05, 0, 0))
		ball(l, "Weak", V3(1.3, 2.1, 3.5), turn * cfn(5.85, 0, 0))
	end
end

-- origin: the foot of the mast. An iron boiler under the crow's nest, in two halves
local BOILER = 24.4
function OpArt.boiler(s: number): (List) -> ()
	return function(l)
		for i = -2, 2 do
			local turn = angles(0, rad(i * 36), 0)
			block(l, "Plate", V3(0.8, 7.4, 3.2), cfn(0, BOILER, 0) * turn * cfn(s * 4.7, 0, 0))
			each(function(e)
				block(l, "PlateEdge", V3(1.1, 0.6, 3.4), cfn(0, BOILER + e * 3.1, 0) * turn * cfn(s * 4.75, 0, 0))
			end)
			fine(l, function()
				rivet(l, cfn(0, BOILER, 0) * turn * V3(s * 5.2, 0, 1.2))
			end)
		end
	end
end
function OpArt.boilerHot(l: List)
	drum(l, "Weak", V3(0, BOILER, 0), Y, 7, 6.2)
	each(function(s)
		drum(l, "Iron", V3(0, BOILER + s * 3.4, 0), Y, 8, 0.6)
	end)
	drum(l, "Iron", V3(0, BOILER, 0), Y, 7.3, 0.6)
end

-- origin: the hinge along the side of the hull, at its upper edge. Lids over the four ports of that side
OpArt.Hinge = V3(10.4, 10.6, 0)
function OpArt.lids(s: number): (List) -> ()
	return function(l)
		for i = 0, 3 do
			local z = -7 + i * 6
			block(l, "Plate", V3(0.7, 5.6, 5.5), cfn(s * 0.2, -2.8, z))
			each(function(e)
				block(l, "PlateEdge", V3(0.9, 0.6, 5.5), cfn(s * 0.25, -2.8 + e * 2.5, z))
				fine(l, function()
					rivet(l, V3(s * 0.6, -2.8, z + e * 2))
				end)
			end)
		end
		rod(l, "PlateEdge", V3(0, 0, -10), V3(0, 0, 14), 0.8)
	end
end
function OpArt.embers(l: List)
	each(function(s)
		for i = 0, 3 do
			block(l, "Weak", V3(0.7, 4.4, 4.6), cfn(s * 9.95, 7.8, -7 + i * 6))
			block(l, "Iron", V3(0.9, 4.5, 0.4), cfn(s * 10, 7.8, -7 + i * 6))
		end
	end)
end

-- origin: the hinge behind the heart of the Tidying Machine, which is 7 in front of it. Two half shells
function OpArt.shell(s: number): (List) -> ()
	return function(l)
		for row = -1, 1 do
			for col = -1, 1 do
				local turn = cfn(0, 0, 7) * angles(0, rad(-s * col * 60), 0) * angles(0, 0, rad(s * row * 52))
				block(l, "Plate", V3(0.9, 6.6, if row == 0 then 7.6 else 5.6), turn * cfn(s * 6.7, 0, 0))
				block(l, "PlateEdge", V3(1.2, 0.6, if row == 0 then 7.6 else 5.6), turn * cfn(s * 6.75, 3, 0))
				fine(l, function()
					rivet(l, turn * V3(s * 7.2, 0, 1.6))
					rivet(l, turn * V3(s * 7.2, 0, -1.6))
				end)
			end
		end
	end
end

-- origin: the middle of the gate's face, it looks at +Z. Two leaves over the furnace
function OpArt.leaf(s: number): (List) -> ()
	return function(l)
		block(l, "Plate", V3(7.6, 17, 1.2), cfn(s * 3.85, 0, 1.6))
		each(function(e)
			block(l, "PlateEdge", V3(7.6, 0.8, 1.6), cfn(s * 3.85, e * 8, 1.6))
			block(l, "PlateEdge", V3(0.7, 17, 1.6), cfn(s * (3.85 + e * 3.45), 0, 1.6))
			fine(l, function()
				rivet(l, V3(s * 3.85 + 2.2, e * 4.6, 2.3))
				rivet(l, V3(s * 3.85 - 2.2, e * 4.6, 2.3))
			end)
		end)
		block(l, "PlateEdge", V3(0.9, 9, 0.5), cfn(s * 3.85, 0, 2.2) * angles(0, 0, rad(s * 36)))
	end
end
function OpArt.furnace(l: List)
	block(l, "Weak", V3(14, 15.6, 0.8), cfn(0, 0, 0.2))
	for i = -2, 2 do
		block(l, "Iron", V3(0.6, 16, 0.6), cfn(i * 2.8, 0, 0.7))
	end
	each(function(e)
		block(l, "Iron", V3(16, 1, 1.4), cfn(0, e * 8.4, 0.4))
	end)
end

-- Mother Duck ---------------------------------------------------------------------------------------------------------------
-- A real rubber duck, wet and shining, printed eyes, no expression at all. She is just very, very big. Origin at the waterline.

function OpArt.mother(l: List)
	ball(l, "Duck", V3(54, 38, 62), cfn(0, 12, 6))
	ball(l, "Duck", V3(48, 34, 40), cfn(0, 17, -8)) -- breast
	ball(l, "Duck", V3(26, 13, 30), cfn(0, 21, 31) * angles(rad(-30), 0, 0)) -- tail
	ball(l, "Duck", V3(16, 8, 18), cfn(0, 30, 42) * angles(rad(-50), 0, 0))
	ball(l, "Duck", V3(27, 22, 27), cfn(0, 38, -11)) -- neck
	ball(l, "Duck", V3(35, 33, 35), cfn(0, 56, -12))
	-- beak: two lips with a seam, a little up at the end, like every rubber duck
	ball(l, "Orange", V3(17, 6.4, 20), cfn(0, 53.4, -31) * angles(rad(10), 0, 0))
	ball(l, "Orange", V3(14.4, 5, 15), cfn(0, 50.2, -29.4) * angles(rad(-6), 0, 0))
	ball(l, "Ink", V3(15.6, 1, 17), cfn(0, 51.6, -30.4) * angles(rad(3), 0, 0))
	each(function(s)
		-- moulded wings, just a swelling with three grooves
		ball(l, "Duck", V3(9, 21, 34), cfn(s * 25.4, 19, 9) * angles(rad(16), 0, rad(s * -10)))
		ball(l, "Duck", V3(6, 12, 18), cfn(s * 26.4, 25, 20) * angles(rad(28), 0, rad(s * -10)))
		-- printed eyes: flat black, one white dot, a hair out of register
		local eye = cfn(0, 56, -12) * angles(0, rad(s * -33), 0) * angles(rad(17), 0, 0)
		ball(l, "Ink", V3(6.4, 8.4, 1.6), eye * cfn(0, 0, -17.1))
		ball(l, "White", V3(2, 2.4, 0.8), eye * cfn(s * -0.9 + 0.6, 1.9, -17.9))
		fine(l, function()
			ball(l, "Orange", V3(1.6, 1, 2), cfn(s * 2.6, 56, -34.6) * angles(rad(16), 0, 0))
		end)
	end)
	drum(l, "Navy", V3(0, 71.6, -12), Y, 27, 2) -- an admiral's cap; the crown opens
	drum(l, "Gold", V3(0, 73.6, -12), Y, 24, 2)
	ball(l, "Ink", V3(21, 2.4, 14), cfn(0, 71, -24) * angles(rad(-10), 0, 0)) -- peak
end

-- What the crown shuts on, origin of the duck: a dark way down, a steel rim, two hinges at the back
function OpArt.hatch(l: List)
	drum(l, "Ink", V3(0, 74.62, -12), Y, 19.4, 0.16)
	for i = 0, 15 do
		local a, b = i / 16 * 2 * pi, (i + 1) / 16 * 2 * pi
		rod(l, "Steel", V3(cos(a) * 9.8, 74.6, -12 + sin(a) * 9.8), V3(cos(b) * 9.8, 74.6, -12 + sin(b) * 9.8), 0.7)
	end
	each(function(s)
		block(l, "Steel", V3(2.6, 3, 1), cfn(s * 4.4, 73.9, 0.5))
		rod(l, "Brass", V3(s * 4.4 - 1.7, 74.8, 0.2), V3(s * 4.4 + 1.7, 74.8, 0.2), 1.3)
	end)
end
-- half of a strut, origin: its eye
function OpArt.strut(d: number): (List) -> ()
	return function(l)
		ball(l, "Steel", V3(1.4, 1.4, 1.4), cfn(0, 0, 0))
		rod(l, "Steel", V3(0, 0, 0), V3(0, 0, -10.6), d)
	end
end

-- origin: the hinge at the back of the cap
function OpArt.crown(l: List)
	drum(l, "Navy", V3(0, 2.6, -10), Y, 23.4, 5)
	drum(l, "White", V3(0, 6.4, -10), Y, 28, 3)
	drum(l, "White", V3(0, 8.2, -10), Y, 24, 1.4)
	drum(l, "Iron", V3(0, 3.4, -21.9), Z, 5.4, 0.8)
	GeneralModel.rook(l, "Rook", cfn(0, 3.4, -22.4), 2.9, 0.4)
	fine(l, function()
		each(function(s)
			for i = 0, 3 do
				ball(l, "Gold", V3(2.4, 0.9, 0.7), cfn(s * (3 + i * 1.5), 2.2 + i * 0.5, -21.4 + i * 0.5) * angles(0, 0, rad(s * 34)))
			end
		end)
	end)
end

-- Things to steal ---------------------------------------------------------------------------------------------------------------

-- origin: a little below the bow; as wide as a plane
function OpArt.key(l: List)
	for i = 0, 15 do
		local a, b = i / 16 * 2 * pi, (i + 1) / 16 * 2 * pi
		rod(l, "Gold", V3(cos(a) * 3, 4.4 + sin(a) * 3, 0), V3(cos(b) * 3, 4.4 + sin(b) * 3, 0), 0.85)
	end
	for i = 0, 2 do -- a clover inside the ring
		local a = i / 3 * 2 * pi + pi / 2
		drum(l, "Brass", V3(cos(a) * 1.6, 4.4 + sin(a) * 1.6, 0), Z, 2.3, 0.5)
		drum(l, "Red", V3(cos(a) * 1.6, 4.4 + sin(a) * 1.6, 0), Z, 1, 0.7)
	end
	rod(l, "Gold", V3(0, 1.6, 0), V3(0, -7.8, 0), 1.1)
	for i, y in { 1, 0.2, -4, -7.7 } do
		drum(l, "Brass", V3(0, y, 0), Y, 2.2 - i * 0.12, 0.45)
	end
	block(l, "Gold", V3(3, 3.4, 0.6), cfn(1.8, -5.9, 0))
	block(l, "Ink", V3(1.2, 0.6, 0.7), cfn(2.8, -5.2, 0))
	block(l, "Ink", V3(0.7, 0.8, 0.7), cfn(1.8, -7.3, 0))
end

-- origin: its middle
function OpArt.egg(l: List)
	ball(l, "Gold", V3(7.4, 10, 7.4), cfn(0, 0, 0))
	local function round(y: number, slot: string, wide: number, out: number)
		drum(l, slot, V3(0, y, 0), Y, 7.4 * math.sqrt(1 - (y / 5) ^ 2) + out, wide)
	end
	round(0, "Navy", 1.7, 0.16)
	round(1, "Brass", 0.3, 0.3)
	round(-1, "Brass", 0.3, 0.3)
	round(3.3, "Brass", 0.24, 0.26)
	round(-3.3, "Brass", 0.24, 0.26)
	for i = 0, 7 do
		local a = i / 8 * 2 * pi
		ball(l, if i % 2 == 0 then "Red" else "White", V3(1, 1, 1), cfn(cos(a) * 3.7, 0, sin(a) * 3.7))
	end
	for i = 0, 3 do -- ribs all the way round
		ball(l, "Brass", V3(7.62, 10.2, 0.34), angles(0, (i + 0.5) * pi / 4, 0))
	end
	ball(l, "Red", V3(1.4, 1.2, 1.4), cfn(0, 5.1, 0))
end

return OpArt
