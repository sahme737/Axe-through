--!strict
-- What the windows look out on: wet lawn, hedge, trees, a path and a shed. No plane ever gets here.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material
local Garden = {}

function Garden.build(root: Kit)
	local k = root:group("Garden")
	local rng = k.rng
	local grass: Look = { c = rgb(98, 142, 66), m = M.Grass }
	local leaves = { rgb(82, 128, 58), rgb(66, 110, 54), rgb(110, 148, 66), rgb(58, 94, 52), rgb(126, 152, 74) }
	local off: Kit.Opts = { shadow = false }
	k:span(-620, -10, 104, 660, -6, 420, grass, off)
	k:span(-520, -10, -420, 560, -6, -154, grass, off)
	-- terrace
	k:span(-360, -6, 104, 400, -4, 132, { c = rgb(172, 164, 148), m = M.Pavement }, off)

	-- leafy mass: dark core, then many small bright clumps on the side that faces the house
	local function cloud(at: Vector3, size: number, count: number)
		k:egg(v3(1.25, 1.05, 1.25) * size, at, { c = rgb(44, 72, 42), m = M.LeafyGrass }, off)
		for i = 1, count do
			local u = 1 - 2 * (i - 0.5) / count
			local ring = math.sqrt(1 - u * u)
			local a = i * 2.4
			local dir = v3(math.cos(a) * ring, u * 0.85, math.sin(a) * ring)
			if dir.Z < 0.45 then
				local s = size * rng:NextNumber(0.3, 0.52)
				local c = leaves[rng:NextInteger(1, #leaves)]
				local lit = 0.8 + u * 0.25 + rng:NextNumber(-0.08, 0.08)
				k:egg(
					v3(s, s * 0.7, s * 0.9),
					CFrame.new(at + dir * size * rng:NextNumber(0.52, 0.66))
						* CFrame.Angles(rng:NextNumber(-0.5, 0.5), a, rng:NextNumber(-0.5, 0.5)),
					Kit.shade({ c = c, m = M.LeafyGrass }, lit),
					off
				)
			end
		end
	end
	local bark: Look = { c = rgb(84, 66, 52), m = M.Wood }
	local function tree(x: number, z: number, h: number, size: number)
		k:rod(v3(x, -6, z), v3(x + 3, h * 0.55, z), size * 0.075, bark, off)
		k:rod(v3(x + 2, h * 0.4, z), v3(x - size * 0.45, h * 0.8, z), size * 0.04, bark, off)
		k:rod(v3(x + 3, h * 0.45, z), v3(x + size * 0.5, h * 0.75, z), size * 0.04, bark, off)
		cloud(v3(x, h, z), size, 30)
		cloud(v3(x - size * 0.5, h * 0.74, z - 8), size * 0.5, 14)
	end
	-- clipped hedge with a gate gap, and a softer line of shrubs in front
	for i = 0, 21 do
		if i ~= 8 then
			k:box(v3(44, 34, 22), v3(-440 + i * 44, 10, 206), { c = leaves[i % 2 + 1], m = M.LeafyGrass }, off)
			k:egg(v3(50, 12, 24), v3(-440 + i * 44, 27, 206), { c = leaves[i % 3 + 1], m = M.LeafyGrass }, off)
		end
	end
	for _, t in
		{
			{ -330, 246, 92, 62 },
			{ -236, 262, 116, 76 },
			{ -148, 240, 88, 56 },
			{ -52, 262, 112, 72 },
			{ 60, 246, 98, 62 },
			{ 158, 262, 112, 74 },
			{ 262, 242, 92, 58 },
			{ 362, 262, 112, 76 },
		}
	do
		tree(t[1], t[2], t[3], t[4])
	end
	-- far tree line, soft with distance
	for i = 0, 17 do
		k:egg(v3(120, rng:NextNumber(70, 120), 40), v3(-560 + i * 68, 16, 380), { c = rgb(150, 176, 150), m = M.LeafyGrass }, off)
	end
	-- flower borders by the terrace
	local petals = { rgb(226, 108, 120), rgb(244, 206, 92), rgb(150, 116, 196), rgb(242, 238, 230) }
	for i = 0, 34 do
		local x = -340 + i * 21 + rng:NextNumber(-4, 4)
		local z = rng:NextNumber(142, 158)
		k:egg(v3(18, 14, 14), v3(x, -1, z), { c = leaves[i % #leaves + 1], m = M.LeafyGrass }, off)
		for _ = 1, 2 do
			k:ball(
				v3(x + rng:NextNumber(-6, 6), rng:NextNumber(4, 8), z - rng:NextNumber(3, 6)),
				1.6,
				{ c = petals[rng:NextInteger(1, 4)], m = M.SmoothPlastic },
				off
			)
		end
	end
	-- shed
	local shed = k:group("Shed", v3(-196, -6, 200))
	local planks: Look = { c = rgb(122, 142, 132), m = M.WoodPlanks }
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
	cloud(v3(-60, 60, -260), 80, 12)
	cloud(v3(70, 66, -270), 86, 12)
	-- rain falling outside; vfx may tune or switch it by this name
	local cloudPart = k:span(
		-360,
		150,
		128,
		400,
		152,
		190,
		{ c = rgb(255, 255, 255), m = M.SmoothPlastic, t = 1 },
		{ shadow = false, name = "RainOutside" }
	)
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
