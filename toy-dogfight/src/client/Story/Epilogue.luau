--!strict
-- After the third win: the same table, the same tea, everybody back. General Crumbs has a cage, a wheel and a view. And at the edge of the
-- light a music box that nobody has wound up begins to turn.
local Cast = require(script.Parent.Cast)
local Living = require(script.Parent.Living)
local Opening = require(script.Parent.Opening)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, Z, ZERO = Vector3.yAxis, Vector3.zAxis, Vector3.zero
local M = Enum.Material
local L = Pen.L
local ease = Tl.ease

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
	-- the cage: brass wire, a wheel, a water bottle, his biscuit
	local c = p.at(CAGE)
	c.drum(L.redDark, v3(0, 0.6, 0), Y, 13, 1.2)
	c.drum(L.brass, v3(0, 1.25, 0), Y, 13.2, 0.2)
	c.drum({ c = rgb(206, 168, 108), m = M.Sand }, v3(0, 1.4, 0), Y, 12.4, 0.2)
	local n = 22
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local foot, top = v3(math.cos(a) * 6.1, 1.2, math.sin(a) * 6.1), v3(math.cos(a) * 6.1, 9.6, math.sin(a) * 6.1)
		if i == 3 or i == 5 then -- he has bent two of them apart. He still does not fit through
			local b = a + rad(if i == 3 then -11 else 11)
			local bow = v3(math.cos(b) * 6.4, 6.9, math.sin(b) * 6.4)
			local low = v3(math.cos(a) * 6.1, 4, math.sin(a) * 6.1)
			c.rod(L.brass, foot, low, 0.2)
			c.rod(L.brass, low, bow, 0.2)
			c.rod(L.brass, bow, top, 0.2)
		elseif i == 4 then -- and one has gone
			c.rod(L.brass, foot, v3(math.cos(a) * 6.1, 5, math.sin(a) * 6.1), 0.2)
		else
			c.rod(L.brass, foot, top, 0.2)
		end
		c.rod(L.brass, top, v3(math.cos(a) * 3.8, 12.4, math.sin(a) * 3.8), 0.2)
		c.rod(L.brass, v3(math.cos(a) * 3.8, 12.4, math.sin(a) * 3.8), v3(0, 13.6, 0), 0.2)
	end
	for _, y in { 5, 9.6 } do
		for i = 0, n - 1 do
			local a, b = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
			c.rod(L.brass, v3(math.cos(a) * 6.1, y, math.sin(a) * 6.1), v3(math.cos(b) * 6.1, y, math.sin(b) * 6.1), 0.22)
		end
	end
	c.ball(L.brass, Vector3.one * 1, v3(0, 14, 0))
	local wheel, wq = Pen.group(model, "Wheel")
	for i = 0, 15 do
		local a, b = i / 16 * math.pi * 2, (i + 1) / 16 * math.pi * 2
		for _, x in { -1, 1 } do
			wq.rod(L.steel, v3(x, math.cos(a) * 2.8, math.sin(a) * 2.8), v3(x, math.cos(b) * 2.8, math.sin(b) * 2.8), 0.16)
		end
		wq.rod(L.steel, v3(-1, math.cos(a) * 2.8, math.sin(a) * 2.8), v3(1, math.cos(a) * 2.8, math.sin(a) * 2.8), 0.14)
	end
	local crumbs = Cast.general(model, 1.35)
	local you = Cast.mini(model, crew[1], 1, 1.25)
	local egg = Props.egg(model, 3)
	egg.place(origin * cfn(-2.6, 1.7, 4.2) * ang(0, 0, rad(6)))
	-- the music box
	local m = p.at(cfn(BOX) * ang(0, rad(26), 0))
	local wood: Pen.Look = { c = rgb(72, 34, 46), m = M.Wood, r = 0.16 }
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
	local lid, lq = Pen.group(model, "Lid")
	lq.block(wood, v3(5.4, 0.5, 4), v3(0, 0.25, 2))
	lq.block({ c = rgb(150, 176, 206), r = 0.6 }, v3(4.4, 0.06, 3), v3(0, -0.02, 2))
	local crank, kq = Pen.group(model, "Crank")
	kq.rod(L.brass, ZERO, v3(0.9, 0, 0), 0.24)
	kq.rod(L.brass, v3(0.9, 0, 0), v3(0.9, 1.1, 0), 0.24)
	kq.rod(L.ebony, v3(0.9, 1.1, 0), v3(1.7, 1.1, 0), 0.4)
	local doll, dq = Pen.group(model, "Doll")
	local tin: Pen.Look = { c = rgb(188, 182, 204), r = 0.2 }
	dq.rod(tin, v3(0, 0, 0), v3(0, 1.1, 0), 0.16)
	dq.rod(tin, v3(0, 1, 0), v3(0.5, 0.7, 0.3), 0.14)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		dq.ball({ c = rgb(120, 40, 74) }, v3(0.7, 0.1, 0.9), ang(0, a, 0) * cfn(0, 1.15, 0.5) * ang(rad(12), 0, 0))
	end
	dq.ball({ c = rgb(120, 40, 74) }, v3(0.44, 0.7, 0.36), v3(0, 1.5, 0))
	dq.ball(tin, v3(0.46, 0.54, 0.46), v3(0, 2.1, 0))
	dq.ball(L.ink, v3(0.36, 0.34, 0.36), v3(0, 2.36, 0.12))
	for _, s in { -1, 1 } do
		dq.rod(tin, v3(s * 0.2, 1.7, 0), v3(s * 0.55, 2.2, -0.1), 0.12)
		dq.rod(tin, v3(s * 0.55, 2.2, -0.1), v3(s * 0.12, 2.75, -0.05), 0.12)
		dq.ball({ c = rgb(255, 60, 60), m = M.Neon }, Vector3.one * 0.1, v3(s * 0.09, 2.12, -0.22))
	end
	local glow =
		Living.lamp(model, m.cf * cfn(0, 4, 0), "PointLight", { Range = 12, Brightness = 0, Color = rgb(150, 190, 255), Shadows = false })
	local cageLamp = Living.lamp(
		model,
		origin * CFrame.lookAt(CAGE + v3(9, 10, 13), CAGE + v3(0, 5, 0)),
		"SpotLight",
		{ Range = 34, Brightness = 2.4, Angle = 60, Color = rgb(255, 206, 150), Shadows = true }
	)
	local lamps = table.clone(evening.lamps)
	lamps.box, lamps.cage = { glow }, { cageLamp }
	lamps.again = {
		Living.lamp(
			model,
			origin * CFrame.lookAt(PLACE + v3(-3, 7, 11), PLACE + v3(0, 3.6, 0)),
			"SpotLight",
			{ Range = 24, Brightness = 1.2, Angle = 34, Color = rgb(255, 214, 164), Shadows = false }
		),
	}

	local function hold(i: number, turn: number): Vector3 -- a bent bar, where it is widest
		local a = i / n * math.pi * 2 + rad(turn)
		return origin * (CAGE + v3(math.cos(a) * 6.3, 6.4, math.sin(a) * 6.3))
	end
	local function draw(T: number)
		evening.draw(1 + T * 0.92)
		-- and you, on a box that somebody left here. You are gone before it opens
		if T >= 3.8 then
			you.show(false)
		else
			you.helmet(0)
			you.pose(origin * cfn(PLACE) * ang(0, rad(196), 0), {
				lean = v3(10 + math.sin(T * 1.1), 0, 0),
				head = v3(4, -12 + math.sin(T * 0.8) * 8, math.sin(T * 1.7) * 3),
				legL = v3(86, 0, 6),
				legR = v3(80, 0, 6),
				kneeL = 70 + math.sin(T * 2.2) * 10,
				kneeR = 60 - math.sin(T * 2.2) * 10,
				armL = v3(-22, 0, 18),
				armR = v3(-22, 0, 18),
				elbowL = 6,
				elbowR = 6,
			})
		end
		local stamp = math.abs(math.sin(T * 5))
		wheel.place(origin * cfn(CAGE + v3(-1.6, 4.6, -3.2)) * ang(0, rad(30), 0) * ang(T * 0.7, 0, 0))
		local base = origin * cfn(CAGE + v3(0.9, 1.5, 3.3)) * ang(0, rad(208), 0)
		crumbs.talk(if T > 4.3 and T < 6.2 then math.max(0, math.sin(T * 15)) * 0.16 else 0)
		crumbs.pose(base, {
			lean = v3(-8, 0, 0),
			head = v3(4 + stamp * 3, math.sin(T * 1.3) * 10, 0),
			grabL = hold(5, 11),
			grabR = hold(3, -11),
			armL = v3(84, 0, 16),
			armR = v3(84, 0, 16),
			elbowL = 34,
			elbowR = 34,
			legL = v3(4, 0, 6),
			legR = v3(-4 + stamp * 16, 0, 6),
			kneeR = stamp * 26,
		})
		local open = ease(T, 7.7, 8.7)
		lid.place(m.cf * cfn(0, 2.72, -2) * ang(rad(-105 * open), 0, 0))
		crank.place(m.cf * cfn(2.7, 1.4, 0) * ang(math.max(T - 7.1, 0) * 3.4, 0, 0))
		local rise = ease(T, 8.2, 9)
		local turn = math.max(T - 7.1, 0) * 2.6 * (1 - ease(T, 9.3, 9.6)) -- and stops, looking at you
		doll.place(m.cf * cfn(0, 2.76 - 2.9 * (1 - rise), 0) * ang(0, math.pi + turn * (1 - ease(T, 9, 9.5)), 0))
		glow:SetAttribute("Now", open * (1.2 + math.sin(T * 7) * 0.2))
	end
	local who = table.clone(evening.who)
	who.you = function()
		return you.head(), 1.2 * 1.25
	end
	who.crumbs = function()
		return crumbs.head(), 1.2 * 1.35
	end
	who.box = function()
		return m.cf * cfn(0, 3, 0), 5
	end
	return { draw = draw, lamps = lamps, hide = evening.hide, who = who }
end

return Epilogue
