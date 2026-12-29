--!strict
-- "Finally. Peace and quiet.": General Crumbs shuts the Golden Egg away in the museum at night. What stands behind him is not as old as it looks.
local Cast = require(script.Parent.Cast)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y = Vector3.yAxis
local M = Enum.Material
local L = Pen.L
local ease, mix, breath = Tl.ease, Tl.mix, Tl.breath
local S = 1.25

local Bones = {}
local SPOT = v3(3.4, 0, 0) -- the case
local WAKE = 11.6
local BACK = -58 -- where he stands
local STAND = cfn(0, 3, BACK) * ang(0, rad(34), 0) -- half turned, so that one sees how long he is; +z is his front

local function hall(parent: Instance, p: Pen.Pen)
	local pale: Pen.Look, dark: Pen.Look =
		{ c = rgb(156, 150, 148), m = M.Marble, r = 0.16 }, { c = rgb(72, 70, 82), m = M.Marble, r = 0.16 }
	for i = -5, 5 do
		for k = -6, 5 do
			p.block(if (i + k) % 2 == 0 then pale else dark, v3(14, 1, 14), v3(i * 14, -0.5, k * 14))
		end
	end
	local wall: Pen.Look, trim: Pen.Look = { c = rgb(104, 104, 128), m = M.Plaster }, { c = rgb(26, 70, 70), m = M.Wood, r = 0.08 }
	p.block(wall, v3(180, 120, 3), v3(0, 60, BACK - 28))
	p.block(trim, v3(180, 16, 1), v3(0, 8, BACK - 26))
	p.block(L.brass, v3(180, 0.8, 1.3), v3(0, 16.2, BACK - 26))
	p.block(wall, v3(180, 120, 3), v3(0, 60, 88))
	p.block(L.mahogany, v3(26, 44, 2), v3(0, 22, 86))
	p.block(L.brass, v3(0.8, 44, 2.4), v3(0, 22, 85.8))
	for _, s in { -1, 1 } do
		p.block(wall, v3(3, 120, 240), v3(s * 79, 60, -10))
		p.block(trim, v3(1, 16, 240), v3(s * 77, 8, -10))
		p.block(L.brass, v3(1.3, 0.8, 240), v3(s * 77, 16.2, -10))
		for i = 0, 3 do -- columns
			local at = v3(s * 58, 0, 34 - i * 42)
			p.block(pale, v3(15, 4, 15), at + v3(0, 2, 0))
			p.drum(pale, at + v3(0, 5.4, 0), Y, 13, 3)
			p.drum(pale, at + v3(0, 42, 0), Y, 10, 72)
			for f = 0, 9 do
				local a = f / 10 * math.pi * 2
				p.rod(dark, at + v3(math.cos(a) * 4.95, 8, math.sin(a) * 4.95), at + v3(math.cos(a) * 4.95, 76, math.sin(a) * 4.95), 0.6)
			end
			p.drum(pale, at + v3(0, 79, 0), Y, 14, 4)
			p.block(pale, v3(17, 4, 17), at + v3(0, 83, 0))
			p.ball({ c = rgb(255, 206, 136), m = M.Neon }, v3(3, 4, 3), at + v3(-s * 7.6, 26, 0))
			p.rod(L.brass, at + v3(-s * 4, 22, 0), at + v3(-s * 7.6, 23.6, 0), 0.8)
		end
	end
	-- the great window at the end, blue with moonlight
	Living.sky(
		parent,
		p.cf * cfn(0, 66, BACK - 27),
		v3(56, 82, 2),
		{ rgb(150, 178, 226), rgb(96, 126, 190), rgb(48, 68, 122), rgb(28, 40, 82) }
	)
	for i = -2, 2 do
		p.block(L.iron, v3(1.4, 82, 2), v3(i * 14, 66, BACK - 24))
	end
	for i = 0, 5 do
		p.block(L.iron, v3(56, 1.2, 2), v3(0, 28 + i * 16, BACK - 24))
	end
	-- his plinth among older things: ropes, brass posts, a plate
	p.block(dark, v3(60, 3, 42), v3(0, 1.5, BACK + 4))
	p.block(L.brass, v3(12, 0.4, 4), cfn(0, 3.6, BACK + 25.6) * ang(rad(30), 0, 0))
	for i = -3, 3 do
		local at = v3(i * 9, 0, BACK + 32)
		p.rod(L.brass, at, at + v3(0, 9, 0), 0.9)
		p.drum(L.brass, at + v3(0, 0.4, 0), Y, 4, 0.8)
		p.ball(L.brass, Vector3.one * 1.6, at + v3(0, 9.4, 0))
		if i < 3 then
			for k = 0, 5 do
				local a, c = k / 6, (k + 1) / 6
				p.rod(
					{ c = rgb(126, 26, 36) },
					at + v3(a * 9, 8.4 - math.sin(a * math.pi) * 2.4, 0),
					at + v3(c * 9, 8.4 - math.sin(c * math.pi) * 2.4, 0),
					0.8
				)
			end
		end
	end
	for _, c in { { -40, 22, 30 }, { 42, 12, -22 }, { -42, -24, 12 }, { 44, 46, 40 } } do -- other cases
		local k = p.at(cfn(c[1], 0, c[2]) * ang(0, rad(c[3]), 0))
		k.block(L.walnut, v3(15, 9, 11), v3(0, 4.5, 0))
		k.block(L.brass, v3(15.4, 0.6, 11.4), v3(0, 9, 0))
		k.block({ c = rgb(190, 214, 230), m = M.Glass, r = 0.2, t = 0.82 }, v3(14.4, 11, 10.4), v3(0, 14.8, 0))
		k.ball({ c = rgb(196, 164, 124), m = M.Slate }, v3(6, 7, 5), v3(0, 13, 0))
		k.drum(L.brassDark, v3(0, 9.8, 0), Y, 5, 1)
	end
	-- the star of the evening
	p.block(L.walnut, v3(5.6, 1, 5.6), SPOT + v3(0, 0.5, 0))
	p.block({ c = rgb(84, 48, 34), m = M.Wood, r = 0.12 }, v3(4.2, 6, 4.2), SPOT + v3(0, 4, 0))
	p.block(L.brass, v3(4.8, 0.5, 4.8), SPOT + v3(0, 7.2, 0))
	p.ball({ c = rgb(120, 22, 40) }, v3(3.8, 1.2, 3.8), SPOT + v3(0, 7.8, 0))
	p.block(L.gold, v3(2.4, 1.2, 0.1), SPOT + v3(0, 5.2, 2.16))
end

function Bones.build(parent: Instance, origin: CFrame, _real: boolean, crew: { number }): any
	local model = Instance.new("Model")
	model.Name = "BonesSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	hall(model, p)
	local rexy = Props.star(model, "rexy")
	local crumbs = Cast.general(model, 1.7)
	local egg = Props.egg(model, 3.2)
	local dome, dq = Pen.group(model, "Dome")
	dq.drum({ c = rgb(206, 226, 240), m = M.Glass, r = 0.25, t = 0.74 }, v3(0, 2.4, 0), Y, 4.4, 4.8)
	dq.ball({ c = rgb(206, 226, 240), m = M.Glass, r = 0.25, t = 0.74 }, v3(4.4, 3, 4.4), v3(0, 4.8, 0))
	dq.ball(L.brass, Vector3.one * 0.8, v3(0, 6.5, 0))
	dq.drum(L.brass, v3(0, 0.1, 0), Y, 4.8, 0.3)
	dq.rod(L.pine, v3(0, 6.6, 0), v3(0, 90, 0), 0.12)
	local coals: { BasePart } = {} -- his eyes: cold, until something wakes them
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and string.find(d.Name, "^Eye") then
			table.insert(coals, d)
		end
	end
	local collar: { Light } = {} -- what glows in it when it opens
	for _, d in model:GetDescendants() do
		if d:IsA("PointLight") then
			table.insert(collar, d)
		end
	end
	-- the skylight: an iron ring with panes, one of them lifted out
	for i = 0, 15 do
		local a, c = i / 16 * math.pi * 2, (i + 1) / 16 * math.pi * 2
		p.rod(L.iron, v3(math.cos(a) * 17, 97, math.sin(a) * 17), v3(math.cos(c) * 17, 97, math.sin(c) * 17), 2)
		if i % 2 == 0 and i ~= 4 then
			p.rod(L.iron, v3(math.cos(a) * 17, 97, math.sin(a) * 17), v3(math.cos(a) * 4, 101, math.sin(a) * 4), 0.8)
		end
	end
	for i = -1, 1 do
		p.block({ c = rgb(70, 76, 92), m = M.Plaster }, v3(180, 3, 50), v3(0, 99, i * 84 - (if i == 0 then 1000 else 0)))
		if i ~= 0 then
			p.block({ c = rgb(70, 76, 92), m = M.Plaster }, v3(62, 3, 120), v3(i * 50, 99, 0))
		end
	end
	Living.around(model, origin * cfn(0, 160, 0), v3(500, 200, 500), { rgb(30, 40, 86), rgb(34, 46, 95), rgb(38, 52, 104) })
	p.drum({ c = rgb(244, 240, 220), m = M.Neon }, v3(-26, 250, 62), Y, 34, 1)
	local minis: { Cast.Mini } = {}
	for i = 1, 3 do
		minis[i] = Cast.mini(model, crew[i], i, S)
		minis[i].helmet(1)
	end
	local lamps: { [string]: { Light } } = {
		hall = {
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(2, 92, 10), v3(2, 0, 2)),
				"SpotLight",
				{ Range = 60, Brightness = 5, Angle = 34, Color = rgb(196, 214, 255), Shadows = true }
			),
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(12, 26, 16), v3(1, 10, 0)),
				"SpotLight",
				{ Range = 44, Brightness = 2, Angle = 44, Color = rgb(255, 214, 160), Shadows = true }
			),
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-26, 5, BACK + 52), v3(0, 48, BACK + 34)),
				"SpotLight",
				{ Range = 60, Brightness = 2.6, Angle = 50, Color = rgb(150, 178, 255), Shadows = false }
			),
			-- old bones, warm edges: from both sides of him, and up from the floor
			Living.lamp(
				model,
				origin * STAND * CFrame.lookAt(v3(-34, 30, -8), v3(0, 32, 10)),
				"SpotLight",
				{ Range = 60, Brightness = 7, Angle = 100, Color = rgb(255, 170, 88), Shadows = false }
			),
			Living.lamp(
				model,
				origin * STAND * CFrame.lookAt(v3(30, 48, 2), v3(0, 38, 22)),
				"SpotLight",
				{ Range = 60, Brightness = 6, Angle = 90, Color = rgb(255, 178, 100), Shadows = false }
			),
			Living.lamp(
				model,
				origin * STAND * CFrame.lookAt(v3(-8, 1, 46), v3(0, 36, 16)),
				"SpotLight",
				{ Range = 60, Brightness = 3, Angle = 80, Color = rgb(255, 206, 150), Shadows = false }
			),
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-4, 86, 2), v3(1, 100, 16)),
				"SpotLight",
				{ Range = 34, Brightness = 1.5, Angle = 60, Color = rgb(255, 206, 150), Shadows = false }
			),
			Living.lamp(
				model,
				origin * cfn(SPOT + v3(0, 10, 2)),
				"PointLight",
				{ Range = 13, Brightness = 1.4, Color = rgb(255, 200, 90), Shadows = false }
			),
			Living.lamp(
				model,
				origin * cfn(50, 26, -8),
				"PointLight",
				{ Range = 34, Brightness = 2, Color = rgb(255, 186, 110), Shadows = false }
			),
			Living.lamp(
				model,
				origin * cfn(-50, 26, -8),
				"PointLight",
				{ Range = 34, Brightness = 2, Color = rgb(255, 186, 110), Shadows = false }
			),
		},
	}
	local ember = Living.lamp(
		model,
		origin * STAND * cfn(0, 48, 42),
		"PointLight",
		{ Range = 26, Brightness = 0, Color = rgb(255, 70, 40), Shadows = false }
	)
	lamps.eyes = { ember }
	local read = Living.lamp( -- on him and the egg while he puts it down; away from the bones
		model,
		origin * CFrame.lookAt(v3(-7, 15, -14), v3(2.4, 8.4, 1.2)),
		"SpotLight",
		{ Range = 34, Brightness = 1.4, Angle = 50, Color = rgb(255, 220, 176), Shadows = false }
	)
	lamps.egg = { read }
	Living.shaft(model, origin * cfn(1, 88, 8), origin * cfn(2, 0, 2), 14, 1.4, rgb(176, 200, 255), 0.95)

	local PLACE = 5 -- the egg is on its cushion
	local function draw(T: number)
		-- asleep, then not
		local awake = ease(T, WAKE + 0.6, WAKE + 2)
		rexy.pose(origin * STAND * ang(0, math.pi, 0), {
			clock = if T < WAKE then 0 else T,
			asleep = 0,
			ajar = awake, -- his collar glows with his eyes
			bite = awake * 0.35 * (0.6 + 0.4 * math.sin(T * 2.2)),
			wag = if T > 14 then 0.4 else 0,
		})
		for _, one in collar do
			one.Brightness *= 0.3 -- made for a fight far away: here the camera is at his neck
		end
		read:SetAttribute("Now", if T >= 3.8 and T < 7.4 then 1.4 else 0)
		local near = T >= 11 and T < 14
		lamps.hall[4]:SetAttribute("Now", if near then 3.5 else 7)
		lamps.hall[5]:SetAttribute("Now", if near then 3 else 6)
		local spark = if T < WAKE then 0 else ease(T, WAKE, WAKE + 0.16) * (if T < WAKE + 0.5 then 0.6 + 0.4 * math.sin(T * 50) else 1)
		for _, coal in coals do
			coal.Color = rgb(26, 18, 16):Lerp(rgb(255, 84, 30), spark)
			coal.Material = if spark > 0 then M.Neon else M.SmoothPlastic
		end
		ember:SetAttribute("Now", spark * 3)
		-- he comes with the egg in his arms, puts it down, steps back
		local walk = ease(T, 0, 2.7)
		local step = math.sin(T * 9) * (1 - ease(T, 2.3, 2.8))
		local put = ease(T, 4.2, PLACE)
		local proud = ease(T, 7.2, 7.8)
		local turned = ease(T, 14.5, 15.7)
		local at = v3(mix(-6, mix(0.6, -1.4, proud), walk), 0.05 + math.abs(step) * 0.16, mix(26, mix(2.4, 1.4, proud), walk))
		local heading = mix(mix(-14, -34, walk), -168, proud) -- first to the case, then to us
		local watch = if T < 3.8 then ease(T, 2.45, 2.95) * 160 else 0 -- did anybody see him?
		local base = origin * cfn(at) * ang(0, rad(heading + watch), 0)
		local scared = ease(T, 14.4, 14.7)
		crumbs.talk(if T > 7.9 and T < 10 or T > 15 and T < 16 then math.max(0, math.sin(T * 14)) * 0.15 else scared * 0.1)
		crumbs.pose(base, {
			lean = v3(mix(8, mix(0, 6, proud), put) + scared * -4, turned * 10, 0),
			head = v3(mix(4, 8, proud) + (if T > 9.6 and T < 14 then 4 else 0), turned * 20, 0),
			legL = v3(step * 30, 0, 5),
			legR = v3(-step * 30, 0, 5),
			kneeL = math.max(0, step) * 30,
			kneeR = math.max(0, -step) * 30,
			armL = v3(mix(mix(64, 92, put), -26, proud) + scared * 60, 0, mix(4, 20, proud)),
			armR = v3(mix(mix(64, 92, put), -26, proud) + scared * 28, 0, mix(4, 20, proud)),
			elbowL = mix(56, mix(24, 80, proud), put) + scared * 20,
			elbowR = mix(56, mix(24, 80, proud), put), -- that hand has a pointing finger: at the dog, not up
		})
		local arms = base * cfn(0, 4.6 + put * 1.2, -2.3 - put * 0.4)
		local home = origin * cfn(SPOT + v3(0, 9.45, 0))
		egg.place(arms:Lerp(home, ease(T, 4.4, PLACE)))
		dome.place(
			origin
				* cfn(SPOT + v3(0, 7.6 + (1 - ease(T, 4.4, 6.6)) * 46, 0))
				* ang(0, 0, rad(math.sin(T * 3) * 2 * (1 - ease(T, 5.6, 6.6))))
		)
		-- up at the skylight
		for i, mini in minis do
			local spot = ({ v3(1, 95.6, 17.4), v3(-4.6, 95.8, 17), v3(6.4, 95.8, 16.6) })[i]
			mini.pose(origin * cfn(spot) * ang(0, rad(({ 6, -10, 22 })[i]), 0), {
				lean = v3(-34, 0, 0),
				head = v3(8 + breath(T, i) * 3, breath(T, i * 2) * 9, 0),
				armL = v3(66, 0, 18),
				armR = v3(66, 0, 18),
				elbowL = 56,
				elbowR = 56,
			})
		end
	end
	local function face(m: Cast.Mini): () -> (CFrame, number)
		return function()
			return m.head(), 1.2 * m.scale
		end
	end
	return {
		draw = draw,
		lamps = lamps,
		who = {
			you = face(minis[1]),
			crumbs = face(crumbs),
			egg = function()
				return egg.cf, 3.2
			end,
			skull = function()
				return origin * STAND * cfn(0, 46.6, 34), 14
			end,
		},
	}
end

return Bones
