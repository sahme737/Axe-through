--!strict
-- The things you fly through: chunky, about 4 studs, readable from across a room.
--   PickupModel.build(kind, options?): Model   anchored PrimaryPart at the centre; move with PickupModel.place(model, cf).
-- Kinds are the weapon ids plus "glue" and "parts"; unknown kinds give the parts pile. Upright, nose +Y.
-- { bonus = true } is the gold one with double ammo: gold trim on a gold stand, attribute Bonus.
local MeshKit = require(script.Parent.MeshKit)

type List = MeshKit.List

local PickupModel = {}

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local v3 = Vector3.new
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local rgb = Color3.fromRGB

PickupModel.Kinds = { "rocket", "band", "marble", "tacks", "glue", "firework", "parts" }

local FINISHES: MeshKit.Finishes = {
	Orange = { color = rgb(255, 132, 36), reflect = 0.12 },
	Yellow = { color = rgb(255, 208, 56), reflect = 0.12 },
	Teal = { color = rgb(24, 176, 166), reflect = 0.12 },
	Purple = { color = rgb(138, 84, 214), reflect = 0.12 },
	Pink = { color = rgb(255, 104, 164), reflect = 0.12 },
	Green = { color = rgb(74, 190, 92), reflect = 0.12 },
	Paper = { color = rgb(255, 246, 226), reflect = 0.03 },
	Band = { color = rgb(232, 158, 84), reflect = 0.02 },
	Bottle = { color = rgb(120, 226, 160), reflect = 0.15, clear = 0.35 },
	Marble = { color = rgb(120, 212, 246), reflect = 0.18, clear = 0.62 },
	Gold = { color = rgb(255, 190, 48), reflect = 0.3 },
	Glow = { color = rgb(255, 224, 120), material = Enum.Material.Neon },
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local BUILD: { [string]: (List) -> () } = {}

-- A paper rocket standing in a green glass bottle.
function BUILD.rocket(l: List)
	drum(l, "Bottle", v3(0, -1.25, 0), Y, 1.5, 1.7)
	ball(l, "Bottle", v3(1.5, 1.2, 1.5), at(0, -0.4, 0))
	drum(l, "Bottle", v3(0, 0.1, 0), Y, 0.62, 0.7)
	rod(l, "Wood", v3(0.32, -1.6, 0), v3(0.32, 1.4, 0), 0.14)
	drum(l, "Orange", v3(0, 1.15, 0), Y, 0.95, 1.7)
	drum(l, "Paper", v3(0, 1.15, 0), Y, 1.0, 0.45)
	drum(l, "Yellow", v3(0, 1.95, 0), Y, 1.02, 0.16)
	ball(l, "Yellow", v3(0.94, 1.7, 0.94), at(0, 2.0, 0))
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2 + 0.6
		local out = v3(math.sin(a), 0, math.cos(a))
		tri(l, "Yellow", v3(0, 0.25, 0) + out * 0.4, v3(0, 0.25, 0) + out * 1.05, v3(0, 1.2, 0) + out * 0.4, 0.14)
	end
end

-- A toy blaster loaded with a stretched rubber band.
function BUILD.band(l: List)
	block(l, "Teal", v3(0.62, 0.8, 3.0), at(0, 0.45, -0.2))
	rod(l, "Teal", v3(0, 0.86, -1.7), v3(0, 0.86, 1.3), 0.62)
	block(l, "Purple", v3(0.56, 1.5, 0.85), at(0, -0.55, 0.95) * CFrame.Angles(math.rad(-16), 0, 0))
	drum(l, "Yellow", v3(0, 0.5, -1.75), Z, 1.0, 0.3)
	rod(l, "Dark", v3(0, 0.5, -1.7), v3(0, 0.5, -1.98), 0.5)
	block(l, "Yellow", v3(0.24, 0.6, 0.2), at(0, -0.15, 0.2))
	ball(l, "Yellow", v3(0.3, 0.7, 0.5), at(0, 1.25, 1.25))
	for _, side in { -1, 1 } do
		rod(l, "Band", v3(side * 0.42, 1.18, 1.3), v3(side * 0.42, 0.98, -1.9), 0.2)
	end
	drum(l, "Purple", v3(0, 0.45, -0.3), X, 0.5, 0.76) -- right through: a button on both sides
	rod(l, "Band", v3(-0.42, 1.18, 1.35), v3(0.42, 1.18, 1.35), 0.2)
	rod(l, "Band", v3(-0.42, 0.98, -1.9), v3(0.42, 0.98, -1.9), 0.2)
end

-- A big glass marble with a colour swirl.
function BUILD.marble(l: List)
	ball(l, "Orange", v3(0.9, 2.7, 1.8), at(0, 0, 0) * CFrame.Angles(0.3, 0.5, 0.5))
	ball(l, "Yellow", v3(1.8, 2.6, 0.8), at(0, 0, 0) * CFrame.Angles(0.2, 1.0, -0.6))
	ball(l, "Purple", v3(0.8, 2.6, 1.6), at(0, 0, 0) * CFrame.Angles(1.1, 0.2, 0.9))
	l.keep = true
	ball(l, "Marble", v3(3, 3, 3), at(0, 0, 0))
	l.keep = false
	drum(l, "Brass", v3(0, -1.45, 0), Y, 1.7, 0.4)
	drum(l, "Brass", v3(0, -1.65, 0), Y, 2.0, 0.2)
end

-- Three drawing pins.
function BUILD.tacks(l: List)
	local function pin(slot: string, cf: CFrame, s: number)
		local up = cf.YVector
		drum(l, slot, cf * v3(0, 0.05 * s, 0), up, 1.7 * s, 0.3 * s)
		drum(l, slot, cf * v3(0, 0.55 * s, 0), up, 0.85 * s, 0.9 * s)
		ball(l, slot, v3(1.35, 0.55, 1.35) * s, cf * CFrame.new(0, 1.05 * s, 0))
		rod(l, "Steel", cf * v3(0, 0, 0), cf * v3(0, -1.25 * s, 0), 0.16 * s)
	end
	pin("Pink", at(-1.05, -0.4, 0.1) * CFrame.Angles(0.15, 0, 0.35), 1)
	pin("Yellow", at(1.05, -0.45, 0.1) * CFrame.Angles(0.2, 0, -0.4), 0.95)
	pin("Green", at(0.0, 1.0, -0.1) * CFrame.Angles(-0.35, 0, 0.05), 0.95)
end

-- A squeezy glue bottle: repairs you. The plus sign says so.
function BUILD.glue(l: List)
	drum(l, "Paper", v3(0, -0.55, 0), Y, 1.9, 2.1)
	ball(l, "Paper", v3(1.9, 1.3, 1.9), at(0, 0.5, 0))
	ball(l, "Paper", v3(1.9, 0.5, 1.9), at(0, -1.6, 0))
	drum(l, "Orange", v3(0, 1.1, 0), Y, 1.05, 0.5)
	ball(l, "Orange", v3(0.85, 2.2, 0.85), at(0, 1.35, 0))
	drum(l, "Orange", v3(0, 2.3, 0), Y, 0.32, 0.3)
	drum(l, "Green", v3(0, -0.55, 0), Y, 1.94, 1.25)
	for _, side in { -1, 1 } do
		block(l, "Paper", v3(0.86, 0.28, 0.12), at(0, -0.55, side * 0.95))
		block(l, "Paper", v3(0.28, 0.86, 0.14), at(0, -0.55, side * 0.95))
	end
	ball(l, "Paper", v3(0.4, 0.4, 0.4), at(0, 2.5, 0))
end

-- The train prize: a fat party firework.
function BUILD.firework(l: List)
	rod(l, "Wood", v3(0.0, -2.9, 0.62), v3(0.0, 1.0, 0.62), 0.2)
	drum(l, "Purple", v3(0, 0, 0), Y, 1.5, 2.9)
	drum(l, "Yellow", v3(0, 1.2, 0), Y, 1.58, 0.3)
	drum(l, "Yellow", v3(0, -1.2, 0), Y, 1.58, 0.3)
	drum(l, "Pink", v3(0, 0.45, 0), Y, 1.56, 0.36)
	drum(l, "Teal", v3(0, -0.45, 0), Y, 1.56, 0.36)
	drum(l, "Pink", v3(0, 1.62, 0), Y, 1.95, 0.24)
	ball(l, "Pink", v3(1.7, 2.6, 1.7), at(0, 1.7, 0))
	ball(l, "Glow", v3(0.55, 0.55, 0.55), at(0, 3.0, 0))
	drum(l, "Dark", v3(0, -1.5, 0), Y, 1.1, 0.2)
	rod(l, "Paper", v3(0, -1.5, 0), v3(-0.3, -2.3, -0.2), 0.12)
	ball(l, "Glow", v3(0.42, 0.42, 0.42), at(-0.3, -2.35, -0.2))
end

-- Loose kit pieces: a studded brick, a cog, a wheel and a bit of sprue.
function BUILD.parts(l: List)
	block(l, "Yellow", v3(1.7, 0.7, 1.0), at(-0.35, -0.55, 0.1) * CFrame.Angles(0.1, 0.5, 0.12))
	for _, x in { -0.42, 0.42 } do
		drum(
			l,
			"Yellow",
			(at(-0.35, -0.55, 0.1) * CFrame.Angles(0.1, 0.5, 0.12)) * v3(x, 0.42, 0),
			(CFrame.Angles(0.1, 0.5, 0.12)).YVector,
			0.55,
			0.3
		)
	end
	local cog = at(0.65, 0.35, -0.35) * CFrame.Angles(0.5, 0.35, 0)
	drum(l, "Teal", cog.Position, cog.ZVector, 1.25, 0.36)
	for i = 0, 2 do
		block(l, "Teal", v3(0.36, 1.65, 0.34), cog * CFrame.Angles(0, 0, math.rad(i * 60)))
	end
	drum(l, "Paper", cog.Position, cog.ZVector, 0.5, 0.42)
	local wheel = at(-0.75, 0.55, -0.1) * CFrame.Angles(0, 0.5, 0.3)
	ball(l, "Rubber", v3(0.55, 1.15, 1.15), wheel)
	drum(l, "Orange", wheel.Position, wheel.XVector, 0.6, 0.6)
	rod(l, "Pink", v3(-1.1, -0.95, 0.7), v3(1.2, -0.75, 0.6), 0.24)
	rod(l, "Pink", v3(0.6, -0.8, 0.62), v3(0.95, 0.0, 0.8), 0.24)
end

local ALIAS: { [string]: string } = {
	bottle = "rocket",
	bottleRocket = "rocket",
	bottle_rocket = "rocket",
	rubber = "band",
	bands = "band",
	rubberBand = "band",
	rubber_band = "band",
	blaster = "band",
	bomb = "marble",
	marbleBomb = "marble",
	marble_bomb = "marble",
	mine = "tacks",
	mines = "tacks",
	thumbtack = "tacks",
	thumbtacks = "tacks",
	tack = "tacks",
	health = "glue",
	repair = "glue",
	prize = "firework",
	drop = "parts",
}

-- The gold version: which colour turns gold, and where the stand's top sits.
local BONUS: { [string]: { trim: { string }, stand: number } } = {
	rocket = { trim = { "Yellow", "Orange" }, stand = -2.05 },
	band = { trim = { "Yellow", "Purple" }, stand = -1.25 },
	marble = { trim = { "Yellow", "Brass" }, stand = -1.72 },
	tacks = { trim = { "Yellow", "Steel" }, stand = -1.45 },
	glue = { trim = { "Orange" }, stand = -1.75 },
	firework = { trim = { "Yellow", "Teal" }, stand = -2.6 },
	parts = { trim = { "Yellow" }, stand = -0.95 },
}

local function addStand(l: List, top: number)
	l.keep = true
	drum(l, "Gold", v3(0, top - 0.4, 0), Y, 2.6, 0.8, "Stand")
	drum(l, "Glow", v3(0, top - 0.42, 0), Y, 3.0, 0.24, "StandGlow")
	l.keep = false
end

export type Options = { scale: number?, detail: boolean?, bonus: boolean? }

function PickupModel.build(kind: string, options: Options?): Model
	local opt: Options = options or {}
	local id = if BUILD[kind] then kind else ALIAS[kind] or "parts"
	local list = MeshKit.list(id)
	BUILD[id](list)
	local recolor: { [string]: string } = {}
	if opt.bonus then
		local gold = BONUS[id]
		for _, slot in gold.trim do
			recolor[id .. "." .. slot] = "Gold"
		end
		addStand(list, gold.stand)
	end
	local model = MeshKit.build(
		kind,
		list.specs,
		FINISHES,
		{ scale = opt.scale, detail = opt.detail, sculpt = { set = "pickups", piece = id, tint = BONUS[id].trim[1] }, recolor = recolor }
	)
	model:SetAttribute("Bonus", opt.bonus == true)
	model:SetAttribute("Kind", id)
	return model
end

PickupModel.place = MeshKit.place

return PickupModel
