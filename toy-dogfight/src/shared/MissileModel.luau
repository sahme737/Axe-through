--!strict
-- The missiles of the loadout (Config.Combat.Loadout): workshop metal, workshop paint, and whatever was lying about in the house.
--   MissileModel.build(id, scale?): Model     nose -Z, about 4 studs long, the pickle 7. "rocket" "duck" "swarm" (the pod) "bee" (one
--                                              of its five) "lolly" "party" "pickle"; anything else is a bottle rocket
local MeshKit = require(script.Parent.MeshKit)

type List = MeshKit.List

local MissileModel = {}

local V3, cfn, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local M = Enum.Material

local PAINT: MeshKit.Finishes = {
	Red = { color = rgb(176, 30, 34), reflect = 0.08 },
	Paper = { color = rgb(226, 214, 188), reflect = 0.02 },
	Brass = { color = rgb(196, 148, 62), reflect = 0.2, material = M.Metal },
	Steel = { color = rgb(150, 155, 162), reflect = 0.15, material = M.Metal },
	Gun = { color = rgb(66, 70, 76), reflect = 0.1, material = M.Metal },
	Ink = { color = rgb(24, 24, 28), reflect = 0.06 },
	Shell = { color = rgb(216, 214, 204), reflect = 0.06 },
	Hazard = { color = rgb(240, 180, 24), reflect = 0.08 },
	Stick = { color = rgb(178, 136, 86), material = M.Wood },
	Duck = { color = rgb(250, 190, 22), reflect = 0.12 },
	Orange = { color = rgb(226, 98, 22), reflect = 0.12 },
	Ice = { color = rgb(120, 206, 240), reflect = 0.25, clear = 0.3, material = M.Glass },
	Frost = { color = rgb(226, 246, 252), reflect = 0.05 },
	Syrup = { color = rgb(206, 30, 74), reflect = 0.16 },
	Teal = { color = rgb(20, 140, 134), reflect = 0.08 },
	Violet = { color = rgb(104, 60, 170), reflect = 0.08 },
	Pickle = { color = rgb(66, 104, 40), reflect = 0.12 },
	Leaf = { color = rgb(74, 128, 48), reflect = 0.04 },
	Wart = { color = rgb(108, 144, 58), reflect = 0.1 },
	Wing = { color = rgb(196, 210, 218), reflect = 0.2, clear = 0.35 },
	Eye = { color = rgb(255, 60, 40), material = M.Neon },
	Fire = { color = rgb(255, 170, 50), material = M.Neon },
}

local DRAW: { [string]: (List) -> () } = {}

local function fins(l: List, slot: string, count: number, r: number, out: number, z0: number, z1: number, turn: number?)
	for i = 0, count - 1 do
		local a = i / count * 2 * pi + (turn or 0)
		local d = V3(sin(a), cos(a), 0)
		tri(l, slot, d * r + Z * z1, d * out + Z * (z1 + (z1 - z0) * 0.15), d * r + Z * z0, 0.12)
	end
end

function DRAW.rocket(l) -- a proper firework: varnished paper, brass cap, a stick and a lit fuse
	rod(l, "Red", V3(0, 0, -1.5), V3(0, 0, 1.4), 1.1)
	drum(l, "Paper", V3(0, 0, 0), Z, 1.14, 1)
	for _, z in { -0.56, 0.56, -1.36, 1.3 } do
		drum(l, "Brass", V3(0, 0, z), Z, 1.18, 0.1)
	end
	ball(l, "Brass", V3(1.1, 1.1, 2.5), cfn(0, 0, -1.5))
	ball(l, "Ink", V3(0.3, 0.3, 0.5), cfn(0, 0, -2.6))
	fins(l, "Gun", 3, 0.5, 1.25, 0.2, 1.4)
	rod(l, "Stick", V3(0.6, -0.42, -0.9), V3(0.6, -0.42, 3.8), 0.18)
	drum(l, "Ink", V3(0, 0, 1.45), Z, 0.8, 0.1)
	ball(l, "Fire", V3(0.34, 0.34, 0.6), cfn(0, 0, 1.7))
end

function DRAW.duck(l) -- a bath duck strapped to a rocket motor. It did not ask for this
	rod(l, "Gun", V3(0, -0.72, -1.7), V3(0, -0.72, 1.7), 0.9)
	ball(l, "Hazard", V3(0.9, 0.9, 1.6), cfn(0, -0.72, -1.7))
	drum(l, "Steel", V3(0, -0.72, 1.8), Z, 1, 0.34)
	drum(l, "Fire", V3(0, -0.72, 1.98), Z, 0.66, 0.06)
	fins(l, "Red", 4, 0.4, 1.15, 0.6, 1.6, pi / 4)
	ball(l, "Duck", V3(2, 1.6, 2.7), cfn(0, 0.25, 0.25))
	ball(l, "Duck", V3(0.9, 0.55, 1.2), cfn(0, 0.72, 1.55) * CFrame.Angles(rad(-34), 0, 0))
	ball(l, "Duck", V3(1.5, 1.45, 1.5), cfn(0, 1.4, -0.7))
	ball(l, "Orange", V3(0.8, 0.26, 0.9), cfn(0, 1.28, -1.5) * CFrame.Angles(rad(8), 0, 0))
	ball(l, "Orange", V3(0.66, 0.22, 0.7), cfn(0, 1.13, -1.42))
	for _, s in { -1, 1 } do
		ball(l, "Ink", V3(0.28, 0.4, 0.12), cfn(0, 1.4, -0.7) * CFrame.Angles(0, rad(s * -34), 0) * cfn(0, 0.2, -0.72))
		ball(l, "Duck", V3(0.4, 0.9, 1.5), cfn(s * 0.95, 0.35, 0.4) * CFrame.Angles(rad(16), 0, rad(s * -10)))
	end
	for _, z in { -0.45, 0.85 } do -- jubilee clips
		ball(l, "Steel", V3(2.06 - math.abs(z) * 0.1, 1.68 - math.abs(z) * 0.1, 0.2), cfn(0, 0.25, z))
		drum(l, "Steel", V3(0, -0.72, z), Z, 0.98, 0.2)
	end
end

function DRAW.bee(l) -- tin, wound up, and furious
	for i = 0, 3 do
		drum(l, if i % 2 == 0 then "Hazard" else "Ink", V3(0, 0, -0.4 + i * 0.42), Z, 1.16 - math.abs(i - 1) * 0.2, 0.44)
	end
	ball(l, "Gun", V3(0.95, 0.95, 1), cfn(0, 0, -0.85))
	rod(l, "Steel", V3(0, -0.12, -1.2), V3(0, -0.12, -2.1), 0.12) -- it goes in first
	ball(l, "Hazard", V3(0.6, 0.6, 0.8), cfn(0, 0, 1.15))
	for _, s in { -1, 1 } do
		ball(l, "Eye", V3(0.3, 0.2, 0.36), cfn(s * 0.3, 0.12, -1.16) * CFrame.Angles(0, 0, rad(s * 24)))
		ball(l, "Wing", V3(1.9, 0.06, 0.7), cfn(s * 0.95, 0.52, 0.1) * CFrame.Angles(0, rad(s * -18), rad(s * 22)))
		ball(l, "Wing", V3(1.3, 0.06, 0.5), cfn(s * 0.75, 0.42, 0.62) * CFrame.Angles(0, rad(s * -30), rad(s * 12)))
	end
end

function DRAW.swarm(l) -- a pod with five tubes and somebody at home in each
	drum(l, "Gun", V3(0, 0, 0.3), Z, 3, 2.6)
	drum(l, "Hazard", V3(0, 0, 0.9), Z, 3.06, 0.5)
	drum(l, "Ink", V3(0, 0, 1.4), Z, 3.06, 0.2)
	drum(l, "Steel", V3(0, 0, -0.98), Z, 3.1, 0.14)
	block(l, "Steel", V3(0.4, 0.5, 1.8), cfn(0, 1.6, 0.3))
	for i = 0, 4 do
		local a = i / 5 * 2 * pi
		local at = V3(sin(a) * 0.92, cos(a) * 0.92, 0)
		drum(l, "Ink", at - Z * 1.03, Z, 0.86, 0.14)
		ball(l, "Hazard", V3(0.62, 0.62, 0.7), cfn(at - Z * 1.1))
		rod(l, "Steel", at - Z * 1.3, at - Z * 1.9, 0.1)
		for _, s in { -1, 1 } do
			ball(l, "Eye", V3(0.17, 0.11, 0.14), cfn(at + V3(s * 0.15, 0.08, -1.42)) * CFrame.Angles(0, 0, rad(s * 24)))
		end
	end
end

function DRAW.lolly(l) -- a block of ice with a red heart, icicles in front
	block(l, "Ice", V3(1.5, 0.95, 2.7), cfn(0, 0, -0.1))
	drum(l, "Ice", V3(0, 0, -1.45), Y, 1.5, 0.95)
	block(l, "Syrup", V3(0.8, 0.5, 2.4), cfn(0, 0, -0.3))
	block(l, "Frost", V3(1.56, 1, 0.3), cfn(0, 0, 1.15))
	for i = 0, 4 do
		local x = (i - 2) * 0.32
		local long = 1.5 - math.abs(i - 2) * 0.35
		ball(l, "Frost", V3(0.24, 0.24, long), cfn(x, (i % 2 - 0.5) * 0.4, -2.2 - long * 0.2 + math.abs(i - 2) * 0.25))
	end
	for i = 0, 4 do
		block(
			l,
			"Frost",
			V3(0.4, 0.06, 0.4),
			cfn((i * 3 % 5 - 2) * 0.28, if i % 2 == 0 then 0.49 else -0.49, i * 0.5 - 1.2) * CFrame.Angles(0, i, 0)
		)
	end
	block(l, "Stick", V3(0.5, 0.2, 2), cfn(0, 0, 2.1))
	drum(l, "Steel", V3(0, 0, 1.4), Z, 1.05, 0.24)
	fins(l, "Steel", 4, 0.4, 1.15, 1.1, 2, pi / 4)
end

function DRAW.party(l) -- an old iron bomb with six crackers strapped round it
	ball(l, "Gun", V3(2.5, 2.5, 2.5), cfn(0, 0, 0))
	for _, z in { -0.4, 0.4 } do -- straps
		drum(l, "Steel", V3(0, 0, z), Z, 2.72, 0.12)
	end
	drum(l, "Brass", V3(0, 1.24, 0), Y, 0.8, 0.36)
	rod(l, "Stick", V3(0, 1.4, 0), V3(0.3, 1.95, 0.2), 0.14)
	ball(l, "Fire", V3(0.42, 0.42, 0.42), cfn(0.34, 2.05, 0.22))
	local wraps = { "Red", "Teal", "Violet" }
	for i = 0, 5 do
		local a = (i + 0.5) / 6 * 2 * pi
		local at = V3(sin(a), cos(a), 0) * 1.42
		rod(l, wraps[i % 3 + 1], at - Z * 0.7, at + Z * 0.7, 0.62)
		drum(l, "Hazard", at, Z, 0.66, 0.24)
		for _, s in { -1, 1 } do
			ball(l, wraps[i % 3 + 1], V3(0.7, 0.7, 0.36), cfn(at + Z * s * 0.95))
		end
	end
end

function DRAW.pickle(l) -- the biggest one in the jar: bent, warty, stalk and leaves still on, a firework tied under it
	local spine = { V3(0, -0.1, -2.1), V3(0, 0.16, -0.9), V3(0, 0.2, 0.7), V3(0, 0.02, 2.1) }
	for i, at in spine do
		local wide = if i == 1 or i == 4 then 1.8 else 2.1
		ball(l, "Pickle", V3(wide, wide, if i == 1 or i == 4 then 2.6 else 3.4), cfn(at) * CFrame.Angles((2.5 - i) * 0.12, 0, 0))
	end
	for i = 0, 25 do -- bumps in crooked rows
		local z = -2.7 + (i % 9) * 0.68
		local a = i * 2.4 + 0.4
		local f = math.abs(z) / 3.4
		local r = 1.02 * math.sqrt(math.max(0, 1 - f * f * f))
		local d = 0.3 + (i % 3) * 0.08
		ball(l, "Wart", V3(d, d, d * 1.2), cfn(cos(a) * r, sin(a) * r + 0.2 - z * z * 0.045, z))
	end
	-- the stalk, bent, and four small leaves for fins
	drum(l, "Wart", V3(0, -0.1, 3.3), Z, 0.9, 0.3)
	rod(l, "Pickle", V3(0, -0.1, 3.2), V3(0, 0.1, 3.8), 0.42)
	rod(l, "Pickle", V3(0, 0.08, 3.75), V3(0, 0.6, 4.2), 0.32)
	for i = 0, 3 do
		local turn = cfn(0, -0.1, 3.1) * CFrame.Angles(0, 0, i * pi / 2 + pi / 4)
		ball(l, "Leaf", V3(0.12, 1.5, 0.85), turn * cfn(0, 0.95, 0.2) * CFrame.Angles(rad(38), 0, 0))
		ball(l, "Wart", V3(0.15, 1.3, 0.1), turn * cfn(0, 0.92, 0.2) * CFrame.Angles(rad(38), 0, 0))
	end
	-- what makes it go
	rod(l, "Red", V3(0, -1.22, -1.2), V3(0, -1.22, 1.7), 0.62)
	rod(l, "Paper", V3(0, -1.22, -0.2), V3(0, -1.22, 0.5), 0.65)
	ball(l, "Red", V3(0.62, 0.62, 1.1), cfn(0, -1.22, -1.2))
	drum(l, "Fire", V3(0, -1.22, 1.72), Z, 0.42, 0.08)
	for _, z in { -0.7, 1.1 } do -- kitchen string
		drum(l, "Paper", V3(0, -0.08, z), Z, 2.42, 0.13)
	end
end

function MissileModel.build(id: string, scale: number?): Model
	local list = MeshKit.list(id);
	(DRAW[id] or DRAW.rocket)(list)
	return MeshKit.build(
		"Missile_" .. id,
		list.specs,
		PAINT,
		{ scale = scale, sculpt = { set = "missiles", piece = if DRAW[id] then id else "rocket" } }
	)
end

local _ = X
return MissileModel
