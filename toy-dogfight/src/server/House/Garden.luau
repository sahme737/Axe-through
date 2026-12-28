--!strict
-- What the windows look out on: wet lawn, hedge, trees, a path and a shed. No plane ever gets here.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit

local v3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material
local Garden = {}

function Garden.build(root: Kit)
	local k = root:group("Garden")
	local rng = k.rng
	local grass = { c = rgb(98, 142, 66), m = M.Grass }
	local leaves = { rgb(82, 128, 58), rgb(66, 110, 54), rgb(110, 148, 66), rgb(58, 94, 52), rgb(126, 152, 74) }
	local off = { shadow = false }
	k:span(-520, -10, 104, 560, -6, 420, grass, off)
	k:span(-520, -10, -420, 560, -6, -154, grass, off)
	-- terrace
	k:span(-360, -6, 104, 400, -4, 132, { c = rgb(172, 164, 148), m = M.Pavement }, off)

	local function cloud(at: Vector3, size: number, count: number)
		for i = 1, count do
			local a = i * 2.4
			local up = rng:NextNumber(-0.35, 0.55)
			local out = rng:NextNumber(0.35, 0.75)
			local s = size * rng:NextNumber(0.55, 0.85)
			k:egg(v3(s, s * 0.82, s), CFrame.new(at + v3(math.cos(a) * out, up, math.sin(a) * out) * size) * CFrame.Angles(0, a, 0.2), { c = leaves[rng:NextInteger(1, #leaves)], m = M.LeafyGrass }, off)
		end
	end
	local function tree(x: number, z: number, h: number, size: number)
		k:rod(v3(x, -6, z), v3(x + 3, h * 0.6, z), size * 0.09, { c = rgb(92, 72, 56), m = M.Wood }, off)
		k:rod(v3(x + 3, h * 0.5, z), v3(x - size * 0.4, h * 0.95, z), size * 0.05, { c = rgb(92, 72, 56), m = M.Wood }, off)
		cloud(v3(x, h, z), size, 11)
	end
	-- hedge line
	for i = 0, 26 do
		local x = -500 + i * 40
		k:egg(v3(56, rng:NextNumber(54, 72), 40), v3(x, 8, 226 + (i % 3) * 6), { c = leaves[i % #leaves + 1], m = M.LeafyGrass }, off)
	end
	for _, t in {
		{ -420, 250, 96, 74 }, { -330, 214, 82, 58 }, { -246, 262, 112, 80 }, { -150, 218, 78, 56 }, { -70, 256, 104, 76 }, { 6, 232, 96, 62 },
		{ 78, 260, 108, 74 }, { 150, 220, 76, 54 }, { 226, 264, 110, 82 }, { 306, 218, 84, 58 }, { 392, 256, 104, 76 }, { 480, 240, 90, 66 },
	} do
		tree(t[1], t[2], t[3], t[4])
	end
	-- flower borders by the terrace
	local petals = { rgb(226, 108, 120), rgb(244, 206, 92), rgb(150, 116, 196), rgb(242, 238, 230) }
	for i = 0, 34 do
		local x = -340 + i * 21 + rng:NextNumber(-4, 4)
		local z = rng:NextNumber(142, 158)
		k:egg(v3(18, 14, 14), v3(x, -1, z), { c = leaves[i % #leaves + 1], m = M.LeafyGrass }, off)
		for _ = 1, 3 do
			k:ball(v3(x + rng:NextNumber(-6, 6), rng:NextNumber(4, 8), z - rng:NextNumber(3, 6)), 1.6, { c = petals[rng:NextInteger(1, 4)], m = M.SmoothPlastic }, off)
		end
	end
	-- shed
	local shed = k:group("Shed", v3(-196, -6, 200))
	local planks = { c = rgb(122, 142, 132), m = M.WoodPlanks }
	shed:span(-22, 0, -14, 22, 42, 14, planks, off)
	shed:box(v3(28, 1.6, 34), CFrame.new(-12, 49, 0) * CFrame.Angles(0, 0, math.rad(32)), { c = rgb(96, 78, 70), m = M.RoofShingles }, off)
	shed:box(v3(28, 1.6, 34), CFrame.new(12, 49, 0) * CFrame.Angles(0, 0, math.rad(-32)), { c = rgb(96, 78, 70), m = M.RoofShingles }, off)
	shed:span(-7, 0, -15, 7, 34, -14, Kit.shade(planks, 0.7), off)
	-- front path behind the front door
	k:span(-26, -6, -230, 26, -5, -154, { c = rgb(186, 172, 146), m = M.Pebble }, off)
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			k:egg(v3(30, 30, 24), v3(s * 40, 4, -168 - i * 20), { c = leaves[i + 1], m = M.LeafyGrass }, off)
		end
	end
	cloud(v3(-60, 60, -260), 80, 9)
	cloud(v3(70, 66, -270), 86, 9)
	-- rain falling outside; vfx may tune or switch it by this name
	local cloudPart = k:span(-360, 150, 128, 400, 152, 190, { c = rgb(255, 255, 255), m = M.SmoothPlastic, t = 1 }, { shadow = false, name = "RainOutside" })
	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.Speed = NumberRange.new(150, 180)
	rain.Lifetime = NumberRange.new(1, 1.1)
	rain.Rate = 220
	rain.Size = NumberSequence.new(0.5)
	rain.Squash = NumberSequence.new(3)
	rain.Transparency = NumberSequence.new(0.55)
	rain.Color = ColorSequence.new(rgb(220, 232, 240))
	rain.LightInfluence = 1
	rain.SpreadAngle = Vector2.new(2, 2)
	rain.Parent = cloudPart
end

return Garden
