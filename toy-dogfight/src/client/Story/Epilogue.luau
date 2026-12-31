--!strict
-- After the third win: the same table, everybody back, nobody celebrating. Rook behind bars, and not worried. And far away in the dark a music
-- box that nobody has wound up begins to turn.
local MeshKit = require(game:GetService("ReplicatedStorage").Shared.MeshKit)

local Cast = require(script.Parent.Cast)
local Fx = require(script.Parent.Fx)
local Living = require(script.Parent.Living)
local Opening = require(script.Parent.Opening)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, Z, ZERO = Vector3.yAxis, Vector3.zAxis, Vector3.zero
local M = Enum.Material
local L = Pen.L
local ease, breath = Tl.ease, Tl.breath

local Epilogue = {}
local CAGE = v3(-17, 0, 11)
local BOX = v3(12.6, 0, 4)
local PLACE = v3(13, 1.75, 5)

function Epilogue.build(parent: Instance, origin: CFrame, real: boolean, crew: { number }): any
	local evening = Opening.table(parent, origin, real, crew)
	local model = Instance.new("Model")
	model.Name = "EpilogueSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	-- the cage: a dark floor, straight bars, nothing else
	local c = p.at(CAGE)
	local iron: Pen.Look = { c = rgb(58, 56, 60), m = M.Metal, r = 0.12 }
	if not c.sculpt("keepsake", "cage") then
		c.drum(iron, v3(0, 0.6, 0), Y, 13, 1.2)
		c.drum(L.brassDark, v3(0, 1.25, 0), Y, 13.2, 0.2)
		c.drum({ c = rgb(40, 38, 42), m = M.Slate }, v3(0, 1.4, 0), Y, 12.4, 0.2)
		local n = 20
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			local foot, top = v3(math.cos(a) * 6.1, 1.2, math.sin(a) * 6.1), v3(math.cos(a) * 6.1, 9.6, math.sin(a) * 6.1)
			c.rod(iron, foot, top, 0.24)
			c.rod(iron, top, v3(math.cos(a) * 3.8, 12.4, math.sin(a) * 3.8), 0.2)
			c.rod(iron, v3(math.cos(a) * 3.8, 12.4, math.sin(a) * 3.8), v3(0, 13.6, 0), 0.2)
		end
		for _, y in { 3, 9.6 } do
			for i = 0, n - 1 do
				local a, b = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
				c.rod(iron, v3(math.cos(a) * 6.1, y, math.sin(a) * 6.1), v3(math.cos(b) * 6.1, y, math.sin(b) * 6.1), 0.22)
			end
		end
		c.ball(iron, Vector3.one * 1, v3(0, 14, 0))
	end
	local rook = Cast.general(model, 1.5)
	rook.face("proud")
	local smile, sq = Pen.group(model, "Smile") -- only the corners of his mouth
	for _, s in if MeshKit.whole("rook") then {} else { -1, 1 } do -- the sculpted one has lips
		sq.block(
			{ c = rgb(20, 16, 18) },
			v3(if s < 0 then 0.2 else 0.13, 0.045, 0.06) * 1.5,
			cfn(s * 0.21 * 1.5, (if s < 0 then -0.1 else -0.125) * 1.5, -0.47 * 1.5) * ang(0, 0, rad(s * (if s < 0 then 42 else 24)))
		)
	end
	local you = Cast.mini(model, crew[1], 1, 1.25)
	local egg = Props.egg(model, 3)
	egg.place(origin * cfn(1.6, 1.62, 5.2) * ang(0, 0, rad(6)))
	-- the music box
	local m = p.at(cfn(BOX) * ang(0, rad(26), 0))
	local wood: Pen.Look = { c = rgb(72, 34, 46), m = M.Wood, r = 0.16 }
	if not m.sculpt("keepsake", "musicbox") then
		m.block(wood, v3(5.4, 2.4, 4), v3(0, 1.4, 0))
		m.block(L.brass, v3(5.6, 0.24, 4.2), v3(0, 2.6, 0))
		m.block({ c = rgb(34, 20, 44) }, v3(4.8, 0.1, 3.4), v3(0, 2.74, 0))
		for _, s in { -1, 1 } do
			for _, k in { -1, 1 } do
				m.ball(L.brass, v3(0.7, 0.5, 0.7), v3(s * 2.4, 0.2, k * 1.7))
			end
		end
		for i = -2, 2 do
			m.drum(L.gold, v3(i * 0.9, 1.4, 2.02), Z, 0.42, 0.08)
		end
	end
	local lid, lq = Pen.group(model, "Lid")
	if not lq.sculpt("keepsake", "lid") then
		lq.block(wood, v3(5.4, 0.5, 4), v3(0, 0.25, 2))
		lq.block({ c = rgb(26, 34, 52), r = 0.35 }, v3(4.4, 0.06, 3), v3(0, -0.02, 2))
	end
	local crank, kq = Pen.group(model, "Crank")
	if not kq.sculpt("keepsake", "crank") then
		kq.rod(L.brass, ZERO, v3(0.9, 0, 0), 0.24)
		kq.rod(L.brass, v3(0.9, 0, 0), v3(0.9, 1.1, 0), 0.24)
		kq.rod(L.ebony, v3(0.9, 1.1, 0), v3(1.7, 1.1, 0), 0.4)
	end
	local doll, dq = Pen.group(model, "Doll")
	local tin: Pen.Look = { c = rgb(188, 182, 204), r = 0.2 }
	local figure = dq.sculpt("keepsake", "doll")
	if not figure then
		dq.rod(tin, v3(0, 0, 0), v3(0, 1.1, 0), 0.16)
		dq.rod(tin, v3(0, 1, 0), v3(0.5, 0.7, 0.3), 0.14)
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			dq.ball({ c = rgb(120, 40, 74) }, v3(0.7, 0.1, 0.9), ang(0, a, 0) * cfn(0, 1.15, 0.5) * ang(rad(12), 0, 0))
		end
		dq.ball({ c = rgb(120, 40, 74) }, v3(0.44, 0.7, 0.36), v3(0, 1.5, 0))
		dq.ball(tin, v3(0.46, 0.54, 0.46), v3(0, 2.1, 0))
		dq.ball(L.ink, v3(0.36, 0.34, 0.36), v3(0, 2.36, 0.12))
	end
	for _, s in { -1, 1 } do
		if not figure then
			dq.rod(tin, v3(s * 0.2, 1.7, 0), v3(s * 0.55, 2.2, -0.1), 0.12)
			dq.rod(tin, v3(s * 0.55, 2.2, -0.1), v3(s * 0.12, 2.75, -0.05), 0.12)
		end
	end
	-- her face, of china: as metal like the rest of her it would only show the dark room it looks into
	local china: Pen.Look, brow: Pen.Look = { c = rgb(236, 214, 204), r = 0 }, { c = rgb(70, 40, 44) }
	dq.ball(china, v3(0.42, 0.5, 0.32), v3(0, 2.08, -0.1))
	for _, s in { -1, 1 } do
		dq.ball({ c = rgb(255, 60, 60), m = M.Neon }, v3(0.08, 0.09, 0.05), v3(s * 0.09, 2.12, -0.235))
		dq.rod(brow, v3(s * 0.05, 2.19, -0.235), v3(s * 0.14, 2.215, -0.215), 0.022)
		dq.ball({ c = rgb(222, 130, 126) }, v3(0.09, 0.07, 0.04), v3(s * 0.12, 2.01, -0.21))
	end
	dq.ball({ c = rgb(176, 40, 52) }, v3(0.08, 0.035, 0.04), v3(0, 1.95, -0.235))
	local glow = Living.lamp(
		model,
		m.cf * cfn(-1.4, 3.3, 1.2),
		"PointLight",
		{ Range = 12, Brightness = 0, Color = rgb(150, 190, 255), Shadows = false }
	)
	-- she is what the last shot is about: a small footlight before the box and an edge from behind find her when she rises
	local stage = {
		Living.lamp(
			model,
			CFrame.lookAt(m.cf * v3(2.6, 6.4, 7.5), m.cf * v3(0, 4.3, 0)),
			"SpotLight",
			{ Range = 18, Brightness = 0, Angle = 30, Color = rgb(255, 226, 206), Shadows = false }
		),
		Living.lamp(
			model,
			CFrame.lookAt(m.cf * v3(-5, 7.4, 0.6), m.cf * v3(0, 4.6, 0)),
			"SpotLight",
			{ Range = 14, Brightness = 0, Angle = 34, Color = rgb(140, 190, 255), Shadows = false }
		),
	}
	local cageLamp = Living.lamp(
		model,
		origin * CFrame.lookAt(CAGE + v3(12, 8, 6), CAGE + v3(1, 7, 2)),
		"SpotLight",
		{ Range = 34, Brightness = 3, Angle = 50, Color = rgb(255, 168, 96), Shadows = true }
	)
	local lamps = table.clone(evening.lamps)
	local corner = Living.lamp( -- a last bit of light on one corner of his mouth
		model,
		origin * CFrame.lookAt(CAGE + v3(6.4, 7.4, 9), CAGE + v3(1.5, 6.4, 1.8)),
		"SpotLight",
		{ Range = 16, Brightness = 0, Angle = 12, Color = rgb(255, 214, 168), Shadows = false }
	)
	lamps.box, lamps.cage = { glow, stage[1], stage[2] }, { cageLamp, corner }
	lamps.again = {
		Living.lamp(
			model,
			origin * CFrame.lookAt(PLACE + v3(-3, 7, 11), PLACE + v3(0, 3.6, 0)),
			"SpotLight",
			{ Range = 24, Brightness = 0.8, Angle = 34, Color = rgb(255, 206, 150), Shadows = false }
		),
	}

	local dust = Fx.air(model, 40, 15, false)
	local scene: any = { lamps = lamps, hide = evening.hide, alone = false }
	function scene.draw(T: number)
		evening.draw(T)
		-- the last picture: the same four lamps from its first moment to its end, and none of the house. One more that goes on takes
		-- the place of another on the wall behind, and the wall jumps
		local last = T >= 8.4
		scene.alone = last
		for _, name in { "sky", "dial", "candle" } do
			Living.only(lamps[name], not last)
		end
		Living.only(lamps.box, last)
		Living.only(lamps.cage, T >= 5 and T < 8.4) -- he is not in the last picture
		Living.only(lamps.again, T < 5)
		-- you, on a box that somebody left here: elbows on your knees
		if T >= 5 then
			you.show(false)
		else
			you.helmet(0)
			you.pose(origin * cfn(PLACE) * ang(0, rad(196), 0), {
				lean = v3(-20 + breath(T, 0), 0, 0),
				head = v3(-13 + breath(T, 3) * 1.4, -8, 0),
				legL = v3(84, 0, 9),
				legR = v3(84, 0, 9),
				kneeL = 82,
				kneeR = 82,
				armL = v3(48, -34, 0),
				armR = v3(48, -34, 0),
				elbowL = 58,
				elbowR = 58,
			})
		end
		-- he has not moved since they locked him up. Now he lifts his head
		local up = ease(T, 5.2, 6.2)
		rook.talk(if T > 6 and T < 7.6 then math.max(0, math.sin(T * 13)) * 0.12 else 0)
		rook.pose(origin * cfn(CAGE + v3(1.6, 1.5, 2.4)) * ang(0, rad(201), 0), {
			lean = v3(3 - up * 4, 0, 0),
			head = v3(-16 * (1 - up) + 2, -6 * (1 - up), up * 3),
			armL = v3(-20, 122, 14),
			armR = v3(-20, 122, 14),
			elbowL = 70,
			elbowR = 70,
			legL = v3(2, 0, 7),
			legR = v3(-2, 0, 7),
		})
		local smiles = ease(T, 7.5, 7.8)
		smile.place(if smiles > 0 then rook.head() * cfn(0, -0.03 * (1 - smiles), 0.06 * (1 - smiles)) else origin * cfn(0, -900, 0))
		corner:SetAttribute("Now", smiles * 1.6)
		-- the music box
		dust(origin * (BOX + v3(0, 4, 0)), T, if T >= 8.4 then 0.8 else 0)
		local open = ease(T, 8.9, 10.4)
		lid.place(m.cf * cfn(0, 2.72, -2) * ang(rad(-105 * open), 0, 0))
		crank.place(m.cf * cfn(2.7, 1.4, 0) * ang(math.max(T - 8, 0) * 2.6, 0, 0))
		local rise = ease(T, 9.6, 10.6)
		local turn = (T - 10.7) * 2.2
		doll.place(m.cf * cfn(0, 2.76 - 2.9 * (1 - rise), 0) * ang(0, math.pi + (if turn < 0 then turn else 0), 0)) -- and stops, looking at you
		glow:SetAttribute("Now", 0.03 + open * 0.27)
		stage[1]:SetAttribute("Now", 0.03 + rise * 0.29)
		stage[2]:SetAttribute("Now", 0.03 + rise * 0.23)
	end
	local who = table.clone(evening.who)
	who.you = function()
		return you.head(), 1.2 * 1.25
	end
	who.rook = function()
		return rook.head(), 1.2 * 1.5
	end
	who.box = function()
		return m.cf * cfn(0, 3, 0), 5
	end
	scene.who = who
	return scene
end

return Epilogue
