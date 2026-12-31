--!strict
-- "Operation Boneyard": Rook locks the Golden Egg away in the museum at night. Behind him two lights go on in a skull.
local Cast = require(script.Parent.Cast)
local Fx = require(script.Parent.Fx)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, Z = Vector3.yAxis, Vector3.zAxis
local M = Enum.Material
local L = Pen.L
local ease, mix, breath = Tl.ease, Tl.mix, Tl.breath

local Bones = {}
local SPOT = v3(3.4, 0, 0) -- the display case
local WAKE = 8.1 -- the eyes
local SHUT = 5.3 -- the lid
local STOOD = v3(2.1, 0, -4.1) -- where Rook stands, behind the case
local DIVE = 16.9 -- through the skylight
local SEATS = { v3(0, 2.6, 0.5), v3(0, 2.6, 0.5), v3(0, 2.6, 0.5) } -- their heads, in their planes
local LENS = v3(2.1, -34, 4).Unit -- from the skylight to where the camera lies: that way they dive
local TOP = 3 -- of the plinth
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
	p.block(wall, v3(180, 98, 3), v3(0, 49, BACK - 28))
	p.block(trim, v3(180, 16, 1), v3(0, 8, BACK - 26))
	p.block(L.brass, v3(180, 0.8, 1.3), v3(0, 16.2, BACK - 26))
	p.block(wall, v3(180, 98, 3), v3(0, 49, 88))
	p.block(L.mahogany, v3(26, 44, 2), v3(0, 22, 86))
	p.block(L.brass, v3(0.8, 44, 2.4), v3(0, 22, 85.8))
	for _, s in { -1, 1 } do
		p.block(wall, v3(3, 98, 240), v3(s * 79, 49, -10))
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
	p.block({ c = rgb(34, 32, 40), m = M.Marble, r = 0.16 }, v3(6, 0.7, 6), SPOT + v3(0, 0.35, 0))
	p.block({ c = rgb(48, 46, 56), m = M.Marble, r = 0.14 }, v3(4.8, TOP - 0.9, 4.8), SPOT + v3(0, TOP / 2 + 0.2, 0))
	p.block(L.brassDark, v3(5.2, 0.3, 5.2), SPOT + v3(0, TOP - 0.15, 0))
	p.ball({ c = rgb(60, 14, 26) }, v3(3.4, 0.7, 3.4), SPOT + v3(0, TOP + 0.05, 0))
	for _, x in { -1, 1 } do -- the case: edges and clear sides, no Glass: it would hide what is inside
		for _, z in { -1, 1 } do
			p.block(L.brass, v3(0.14, 3.1, 0.14), SPOT + v3(x * 2.4, TOP + 1.55, z * 2.4))
		end
		p.block({ c = rgb(190, 214, 230), r = 0.3, t = 0.9 }, v3(0.05, 3, 4.7), SPOT + v3(x * 2.4, TOP + 1.55, 0))
	end
	p.block({ c = rgb(190, 214, 230), r = 0.3, t = 0.92 }, v3(4.7, 3, 0.05), SPOT + v3(0, TOP + 1.55, 2.4))
end

function Bones.build(parent: Instance, origin: CFrame, _real: boolean, crew: { number }): any
	local model = Instance.new("Model")
	model.Name = "BonesSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	hall(model, p)
	local rexy = Props.star(model, "rexy")
	local rook = Cast.general(model, 1.7)
	local egg = Props.egg(model, 2.5)
	egg.place(origin * cfn(SPOT + v3(0, TOP + 1.5, 0)))
	local lid, lq = Pen.group(model, "Lid") -- hinged on his left
	for _, s in { -1, 1 } do
		lq.block(L.brass, v3(0.18, 0.18, 4.9), v3(s * 2.4, 0, 2.4))
		lq.block(L.brass, v3(4.9, 0.18, 0.18), v3(0, 0, 2.4 + s * 2.4))
	end
	lq.block({ c = rgb(190, 214, 230), r = 0.3, t = 0.85 }, v3(4.7, 0.05, 4.7), v3(0, 0, 2.4))
	lq.drum(L.iron, v3(1.2, -0.35, 4.95), Z, 0.9, 0.3) -- the lock
	lq.drum(L.brass, v3(1.2, -0.35, 5.02), Z, 0.62, 0.22)
	lq.drum(L.iron, v3(1.2, -0.35, 5.05), Z, 0.44, 0.22)
	lq.ball({ c = rgb(255, 120, 50), m = M.Neon }, Vector3.one * 0.2, v3(1.2, -0.35, 5.12))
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
	-- the skylight: a glass dome on an iron ring. The light of the hall stands in its glass
	local dome, dq = Pen.group(model, "Dome")
	for _, d in { { 33, 98.4 }, { 8, 101 } } do
		dq.drum({ c = rgb(236, 206, 160), m = M.Neon, t = 0.92 }, v3(0, d[2], 0), Y, d[1], 0.12).CastShadow = false
	end
	local rises = Living.shaft(model, origin * cfn(0, 98, 0), origin * cfn(1, 118, 5), 24, 1.2, rgb(255, 206, 140), 0.94)
	local moon, mq = Pen.group(model, "Moon") -- low behind them: the night outside
	mq.ball({ c = rgb(214, 226, 244), m = M.Neon }, Vector3.one * 22, v3(44, 108, 190))
	local frame: Pen.Look = { c = rgb(128, 140, 156), r = 0.06 } -- frost on it: dark iron would be lost before the night
	for i = 0, 31 do
		local a, c = i / 32 * math.pi * 2, (i + 1) / 32 * math.pi * 2
		p.rod(frame, v3(math.cos(a) * 17, 97, math.sin(a) * 17), v3(math.cos(c) * 17, 97, math.sin(c) * 17), 2)
		p.ball(frame, Vector3.one * 2, v3(math.cos(a) * 17, 97, math.sin(a) * 17)) -- closes the bend
		if i % 4 == 0 and i ~= 8 then
			p.rod(frame, v3(math.cos(a) * 17, 97, math.sin(a) * 17), v3(math.cos(a) * 4, 101, math.sin(a) * 4), 0.8)
		end
	end
	for i = -1, 1 do
		p.block({ c = rgb(70, 76, 92), m = M.Plaster }, v3(180, 3, 50), v3(0, 99, i * 84 - (if i == 0 then 1000 else 0)))
		if i ~= 0 then
			p.block({ c = rgb(70, 76, 92), m = M.Plaster }, v3(62, 3, 120), v3(i * 50, 99, 0))
			p.block({ c = rgb(62, 68, 84), m = M.Plaster }, v3(38, 3, 44), v3(0, 99, if i < 0 then -39 else 45))
		end
	end
	Living.around(
		model,
		origin * cfn(0, 160, 0),
		v3(500, 200, 500),
		{ rgb(15, 23, 42), rgb(18, 27, 42), rgb(52, 72, 92), rgb(92, 116, 134), rgb(52, 70, 90) }
	)
	p.drum({ c = rgb(214, 226, 244), m = M.Neon }, v3(12, 250, -22), Y, 46, 1) -- the moon, right over the skylight
	local minis: { Cast.Mini } = {}
	for i = 1, 3 do
		minis[i] = Cast.mini(model, if i == 1 then crew[1] else nil, ({ 1, 3, 2 })[i], 1.1) -- you, Hatch, Maddox
		minis[i].helmet(2)
	end
	local open = Props.look(Props.OURS)
	open.rider = true
	local flyers = {}
	for i = 1, 3 do
		flyers[i] = Props.plane(model, ({ "sprout", "bumble", "loop" })[i], open, nil, 1.2)
	end
	local panes = Fx.shards(model, 48, 23, function(rng: Random): (Vector3, Vector3)
		local a, r = rng:NextNumber(0, 6.28), math.sqrt(rng:NextNumber()) * 13
		return v3(math.cos(a) * r, 97, math.sin(a) * r), v3(math.cos(a) * r * 0.9, -rng:NextNumber(14, 44), math.sin(a) * r * 0.9)
	end)
	local dust = Fx.air(model, 44, 12, false)
	local snow = Fx.fall(model, 90, 31, true, rgb(214, 226, 238))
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
				{ Range = 44, Brightness = 2, Angle = 44, Color = rgb(255, 214, 160), Shadows = false }
			),
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-26, 5, BACK + 52), v3(0, 48, BACK + 34)),
				"SpotLight",
				{ Range = 60, Brightness = 2.6, Angle = 50, Color = rgb(150, 178, 255), Shadows = false }
			),
			-- old bones: cold edges from both sides, and a little up from the floor
			Living.lamp(
				model,
				origin * STAND * CFrame.lookAt(v3(-34, 30, -8), v3(0, 32, 10)),
				"SpotLight",
				{ Range = 60, Brightness = 4.4, Angle = 100, Color = rgb(132, 170, 236), Shadows = false }
			),
			Living.lamp(
				model,
				origin * STAND * CFrame.lookAt(v3(30, 48, 2), v3(0, 38, 22)),
				"SpotLight",
				{ Range = 60, Brightness = 3, Angle = 90, Color = rgb(150, 184, 240), Shadows = false }
			),
			Living.lamp(
				model,
				origin * STAND * CFrame.lookAt(v3(-8, 1, 46), v3(0, 36, 16)),
				"SpotLight",
				{ Range = 60, Brightness = 1.2, Angle = 80, Color = rgb(255, 190, 130), Shadows = false }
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
	lamps.roof = {
		Living.lamp( -- out of the dome, from below
			model,
			origin * CFrame.lookAt(v3(0, 98.4, -4), v3(1, 108, 9)),
			"SpotLight",
			{ Range = 34, Brightness = 1.1, Angle = 110, Color = rgb(255, 208, 146), Shadows = false }
		),
		Living.lamp( -- the moon at their backs
			model,
			origin * CFrame.lookAt(v3(-6, 124, 26), v3(1, 107, 8)),
			"SpotLight",
			{ Range = 40, Brightness = 1.6, Angle = 80, Color = rgb(196, 218, 246), Shadows = false }
		),
		Living.lamp( -- and enough from the front to know who it is
			model,
			origin * CFrame.lookAt(v3(-8, 118, -16), v3(1, 108, 8)),
			"SpotLight",
			{ Range = 44, Brightness = 0.9, Angle = 60, Color = rgb(206, 222, 246), Shadows = false }
		),
	}
	lamps.frame = { -- from the hall up to the skylight: its ribs, and the planes that come through
		Living.lamp(
			model,
			origin * CFrame.lookAt(v3(-6, 66, 12), v3(0, 97, 0)),
			"SpotLight",
			{ Range = 60, Brightness = 3.4, Angle = 80, Color = rgb(150, 186, 236), Shadows = false }
		),
	}
	lamps.gold = { -- what the egg throws up into his face
		Living.lamp(
			model,
			origin * CFrame.lookAt(SPOT + v3(-0.6, TOP + 1.4, -0.2), STOOD + v3(0, 8, 0)),
			"SpotLight",
			{ Range = 16, Brightness = 1.3, Angle = 80, Color = rgb(255, 186, 84), Shadows = false }
		),
		Living.lamp(
			model,
			origin * cfn(SPOT + v3(0, TOP + 2.4, 1.6)),
			"PointLight",
			{ Range = 9, Brightness = 0.9, Color = rgb(255, 196, 96), Shadows = false }
		),
	}
	local ember = Living.lamp(
		model,
		origin * STAND * cfn(0, 48, 42),
		"PointLight",
		{ Range = 26, Brightness = 0, Color = rgb(255, 70, 40), Shadows = false }
	)
	local glare = Living.lamp( -- and on him, when he turns
		model,
		origin * CFrame.lookAt(v3(9, 16, -20), STOOD + v3(0, 7, 0)),
		"SpotLight",
		{ Range = 40, Brightness = 0, Angle = 50, Color = rgb(255, 84, 44), Shadows = false }
	)
	lamps.eyes = { ember, glare }
	local follows = Living.lamp( -- on Rook as he crosses the hall: he is the one they are looking for
		model,
		origin,
		"SpotLight",
		{ Range = 26, Brightness = 0, Angle = 46, Color = rgb(255, 214, 178), Shadows = false }
	)
	lamps.walks = { follows }
	local moonbeam = Living.shaft(model, origin * cfn(1, 88, 8), origin * cfn(2, 0, 2), 16, 1.4, rgb(168, 196, 255), 0.93)

	local function draw(T: number)
		-- the lamps of this place only: eight at the most
		local up, dive = T >= 14 and T < 16.6, T >= 16.6
		for i, one in lamps.hall do
			local on = if up
				then i <= 1
				elseif dive then i <= 5 and i ~= 2
				elseif T < 3.4 then i ~= 6 and i ~= 2
				elseif T < 7 then i ~= 3 and i ~= 6
				elseif T < 11.4 then i <= 5
				else i <= 3
			Living.only({ one }, on)
		end
		Living.only(lamps.roof, up)
		Living.only(lamps.frame, dive)
		Living.only({ lamps.gold[1] }, T >= 3.4 and T < 10 or T >= 11.4 and T < 14)
		Living.only({ lamps.gold[2] }, T < 10)
		-- asleep, then not
		local awake = ease(T, WAKE + 1.7, WAKE + 3)
		rexy.pose(origin * STAND * ang(0, math.pi, 0), {
			clock = math.max(T - WAKE, 0), -- nothing jumps when he wakes
			asleep = 0,
			ajar = awake, -- his collar glows with his eyes
			bite = awake * 0.5 * (0.6 + 0.4 * math.sin(T * 2.2)),
			wag = 0,
		})
		for _, one in collar do
			one.Brightness = awake * 0.6 -- steady and small: made for a fight far away, and here the camera is at his neck
			one.Enabled = T >= 10 and T < 14
		end
		-- one slow breath of ember, it sinks, and then they are there and stay
		local spark = if Fx.calm
			then ease(T, WAKE, WAKE + 0.8)
			else math.max(
				0.55 * ease(T, WAKE, WAKE + 0.3) * (1 - 0.75 * ease(T, WAKE + 0.3, WAKE + 0.6)),
				ease(T, WAKE + 0.55, WAKE + 0.95)
			)
		for _, coal in coals do
			coal.Color = rgb(26, 18, 16):Lerp(rgb(255, 72, 26), spark)
			coal.Material = if spark > 0 then M.Neon else M.SmoothPlastic
		end
		ember:SetAttribute("Now", if T < 14 then spark * 3 else 0)
		glare:SetAttribute("Now", if T >= 10 and T < 14 then spark * 0.7 else 0)
		moonbeam(if T < 14 then 1 else 0)
		dust(origin * v3(2, 8, 2), T, if T < 14 then 0.9 else 0)
		snow(origin * (if T < 16.6 then v3(1, 108, 4) else v3(3, 84, 1)), T, if T < 14 then 0 elseif T < 16.6 then 0.9 else 0.5)
		-- Rook: across the hall to the case, shuts it, stops moving, turns round
		local walk = Tl.span(T, -2, 3)
		local arrived = ease(T, 2.6, 3.3)
		local step = math.sin(T * 6.2) * (1 - arrived)
		local press = ease(T, SHUT - 0.9, SHUT) * (1 - ease(T, SHUT + 0.7, SHUT + 1.3))
		local froze = ease(T, WAKE + 0.35, WAKE + 0.5)
		local turned = ease(T, 11.5, 12.9)
		local at = v3(mix(-17, STOOD.X, walk), 0.05 + math.abs(step) * 0.12, mix(-2, STOOD.Z, walk))
		follows:SetAttribute("Now", if T < 3.4 then 0.8 else 0);
		(follows.Parent :: BasePart).CFrame = origin * CFrame.lookAt(at + v3(-7, 11, 9), at + v3(0, 4, 0))
		local facing = mix(-96, -180, arrived) -- to the case: his face to us
		local base = origin * cfn(at) * ang(0, rad(facing - turned * 192), 0)
		rook.talk(if T > 4.1 and T < 6.4 or T > 12.6 and T < 13.6 then math.max(0, math.sin(T * 13)) * 0.12 else froze * 0.05)
		rook.face(if froze > 0.5 then "shocked" else "calm")
		local hood = ease(T, SHUT - 0.6, SHUT)
		local hinge = origin * cfn(SPOT + v3(2.4, TOP + 3.12, 0)) * ang(0, rad(-90), 0) * ang(rad(-96 * (1 - hood ^ 2)), 0, 0)
		lid.place(hinge)
		local edge = (hinge * cfn(-1.8, 0.1, 2.5)).Position -- far enough in: his fist stays off his mouth
		rook.pose(base, {
			lean = v3(mix(3, -9, press) - froze * 2, turned * 6, 0),
			head = v3(mix(2, -6, press) + froze * 3 + turned * 14, mix(0, 14, froze) * (1 - turned), 0),
			legL = v3(step * 24, 0, 6),
			legR = v3(-step * 24, 0, 6),
			kneeL = math.max(0, step) * 24,
			kneeR = math.max(0, -step) * 24,
			armR = v3(-20, 122, 14),
			armL = v3(-20, 122, 14):Lerp(v3(4, 0, 12), froze):Lerp(v3(60, 0, 8), press),
			elbowR = 70,
			elbowL = mix(mix(70, 24, froze), 40, press),
			grabL = if press > 0 then edge else nil,
			reach = press, -- the arm away from the lens: nothing goes over his face
		})
		-- over the skylight: you in front, one of them at each side. Then you tip over, down through the glass
		for i, plane in flyers do
			local mini = minis[i]
			if T < 14 then
				plane.group.show(false)
				mini.show(false)
				continue
			end
			local cf: CFrame
			if T < 16.6 then
				local tip = ease(T, 16 + (i - 1) * 0.12, 17)
				local spot: Vector3 = ({ v3(1, 107, 5), v3(-9.4, 108.6, 12), v3(10.6, 109, 13) })[i]
				cf = origin
					* cfn(spot + v3(0, math.sin(T * 2.1 + i * 2) * 0.35 - tip * 6, -tip * 2))
					* ang(rad(5 - tip * 70), 0, rad(math.sin(T * 1.5 + i) * 4))
			else
				-- you straight at the lens, one of them at each side, a length behind
				local s = T - DIVE
				local lane = ({ v3(0, 0, 0), v3(-8.4, 6, 0), v3(8.4, 8, 1) })[i]
				local at = v3(1.9, 97, -1) + LENS * (13 * s + 9.4 * math.max(s, 0) ^ 2) + lane
				cf = origin
					* CFrame.lookAt(at, at + LENS, Z)
					* ang(rad(4 + i % 2 * 3), 0, rad(math.sin(T * 2.6 + i) * 12 + ({ 0, 14, -14 })[i]))
			end
			plane.place(cf)
			plane.spin(T + i)
			local how: Cast.Pose = {
				lean = v3(-10, 0, 0),
				head = v3(4 + breath(T, i) * 2, ({ 0, -14, 14 })[i] + breath(T, i * 2) * 3, 0),
				armL = v3(44, 0, 4),
				elbowL = 34,
				armR = v3(44, 0, 6),
				elbowR = 34,
				legL = v3(100, 0, 0),
				legR = v3(100, 0, 0),
			}
			mini.pose(cf, how)
			mini.pose(cf * cfn(SEATS[i] - cf:PointToObjectSpace(mini.head().Position)), how)
		end
		dome.show(T >= 14 and T < DIVE)
		moon.show(T >= 14 and T < 16.6)
		if T >= 14 and T < 16.6 then
			moon.place(origin)
		end
		rises(if T >= 14 and T < 16.6 then 1 else 0)
		if T >= 14 and T < DIVE then
			dome.place(origin)
		end
		panes(origin, if T > 16.6 then T - DIVE else -1)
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
			rook = face(rook),
			egg = function()
				return egg.cf, 2.5
			end,
			skull = function()
				return origin * STAND * cfn(0, 46.6, 34), 14
			end,
			plane = function()
				return flyers[1].group.cf, 6
			end,
		},
	}
end

return Bones
