--!strict
-- "Bath time, gentlemen.": the galleon on the bath, two friends in a jam jar at the end of a plank, and something yellow going round below.
local Cast = require(script.Parent.Cast)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local X, Y, Z, ZERO = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis, Vector3.zero
local M = Enum.Material
local L = Pen.L
local ease, mix, breath = Tl.ease, Tl.mix, Tl.breath
local S = 1.25

local Duck = {}
local DECK = 9.2
local GONE = { Cannon2 = 9 } -- one gun is in the paint shop: it would stand before two faces and a bathrobe
local JAR = v3(-19, DECK + 0.4, -3)
local TAP = -24
local SEAT = v3(0, 2.6, 0.5) -- your head, in the plane
local PUSH = 14.2 -- the plank gives a creak, and a little more

local function tub(parent: Instance, p: Pen.Pen)
	-- as in the bathroom of the mission (server/Maps/Bathroom): a beaten copper bath with a cream rim, deep turquoise water, dark green
	-- tiles, and behind the arched windows a low golden dawn
	local copper: Pen.Look, seam: Pen.Look =
		{ c = rgb(178, 100, 66), m = M.Metal, r = 0.22 }, { c = rgb(122, 70, 48), m = M.Metal, r = 0.14 }
	local rim: Pen.Look = { c = rgb(222, 212, 190), r = 0.14 }
	p.block({ c = rgb(0, 128, 144), r = 0.06, t = 0.06 }, v3(240, 2, 230), v3(0, -1, 40))
	p.block({ c = rgb(8, 54, 64) }, v3(240, 1, 230), v3(0, -9, 40))
	for _, s in { -1, 1 } do
		p.block(copper, v3(10, 46, 230), cfn(s * 121, -1, 40) * ang(0, 0, rad(-s * 8)))
		p.block(seam, v3(1, 1.4, 230), v3(s * 115.4, 8, 40))
		p.drum(rim, v3(s * 125, 22, 40), Z, 10, 230)
	end
	p.block(copper, v3(250, 46, 10), cfn(0, -1, -72) * ang(rad(-8), 0, 0))
	p.block(seam, v3(250, 1.4, 1), v3(0, 8, -66.6))
	for i = -11, 11 do -- plates and rivets
		p.block(seam, v3(1.2, 32, 0.6), cfn(i * 11 + 4, 5, -66.2) * ang(rad(-8), 0, 0))
		p.ball(L.brass, v3(1.5, 1.5, 1), v3(i * 11 - 1.5, 15, -68))
	end
	p.drum(rim, v3(0, 22, -76), X, 10, 256)
	p.block(copper, v3(250, 46, 10), v3(0, -1, 156))
	local tile: Pen.Look, joint: Pen.Look = { c = rgb(44, 78, 68), r = 0.18 }, { c = rgb(26, 46, 42) }
	local wall: Pen.Look, frieze: Pen.Look = { c = rgb(166, 154, 132), m = M.Plaster }, { c = rgb(34, 44, 58), r = 0.1 }
	local diamond: Pen.Look, trim: Pen.Look = { c = rgb(186, 118, 58), r = 0.1 }, { c = rgb(204, 194, 172), m = M.Wood }
	local iron: Pen.Look = { c = rgb(44, 38, 36), m = M.Metal, r = 0.05 }
	Living.sky(
		parent,
		p.cf * cfn(10, 66, -112),
		v3(420, 110, 2),
		{ rgb(150, 164, 176), rgb(226, 196, 156), rgb(255, 176, 92), rgb(255, 150, 66), rgb(255, 206, 120) }
	)
	local HALF, SPRING = 26, 64
	local function strip(x0: number, x1: number) -- a pier of the wall
		local w, x = x1 - x0, (x0 + x1) / 2
		p.block(wall, v3(w, 126, 4), v3(x, 75, -94))
		p.block(joint, v3(w, 26, 1), v3(x, 35, -91.8))
		local n = math.max(1, math.floor(w / 9 + 0.5))
		for i = 1, n do
			for row = 0, 2 do
				p.block(
					{ c = tile.c:Lerp(rgb(66, 104, 90), (i * 3 + row * 5) % 7 / 9), r = 0.18 },
					v3(w / n - 0.5, 8, 1),
					v3(x0 + (i - 0.5) * w / n, 26.4 + row * 8.5, -91.2)
				)
			end
		end
		p.block(frieze, v3(w, 7, 1.4), v3(x, 51.6, -91.4))
		p.block(trim, v3(w, 1, 2), v3(x, 55.6, -91.2))
		for i = 1, math.max(1, math.floor(w / 13)) do
			local at = x0 + (i - 0.5) * w / math.max(1, math.floor(w / 13))
			p.block(diamond, v3(3.4, 3.4, 0.6), cfn(at, 51.6, -90.6) * ang(0, 0, rad(45)))
		end
	end
	strip(-150, -84)
	strip(-32, -16)
	strip(36, 52)
	strip(104, 150)
	p.block(wall, v3(200, 44, 4), v3(10, 113, -94))
	for _, x in { -58, 10, 78 } do -- the windows
		for i = 0, 9 do -- the arch, in steps behind its moulding
			local dx = (i + 0.5) / 10 * HALF
			local y = SPRING + math.sqrt(HALF * HALF - dx * dx)
			for _, s in { -1, 1 } do
				p.block(wall, v3(HALF / 10 + 0.1, 94 - y, 4), v3(x + s * dx, (94 + y) / 2, -94))
			end
		end
		for i = 0, 11 do
			local a, b = i / 12 * math.pi, (i + 1) / 12 * math.pi
			p.rod(
				trim,
				v3(x + math.cos(a) * HALF, SPRING + math.sin(a) * HALF, -91.6),
				v3(x + math.cos(b) * HALF, SPRING + math.sin(b) * HALF, -91.6),
				3.4
			)
		end
		for _, s in { -1, 1 } do
			p.rod(trim, v3(x + s * HALF, 20, -91.6), v3(x + s * HALF, SPRING, -91.6), 3.4)
		end
		p.block(trim, v3(HALF * 2, 1.4, 1.4), v3(x, SPRING, -93))
		for i = -2, 2 do
			p.block(iron, v3(0.9, SPRING - 20, 0.9), v3(x + i * HALF / 2.5, (SPRING + 20) / 2, -93.4))
		end
		for _, y in { 36, 50 } do
			p.block(iron, v3(HALF * 2, 0.9, 0.9), v3(x, y, -93.4))
		end
		for i = 1, 5 do
			local a = i / 6 * math.pi
			p.rod(iron, v3(x, SPRING, -93.4), v3(x + math.cos(a) * HALF, SPRING + math.sin(a) * HALF, -93.4), 0.9)
		end
		for i = 0, 7 do
			local a, b = i / 8 * math.pi, (i + 1) / 8 * math.pi
			p.rod(
				iron,
				v3(x + math.cos(a) * 11, SPRING + math.sin(a) * 11, -93.4),
				v3(x + math.cos(b) * 11, SPRING + math.sin(b) * 11, -93.4),
				0.9
			)
		end
	end
	-- the room round it, and behind us the shower curtain
	for _, s in { -1, 1 } do
		p.block(wall, v3(2, 110, 280), v3(s * 150, 100, 36))
		p.block(tile, v3(3, 62, 280), v3(s * 150, 18, 36))
		p.block(frieze, v3(4, 7, 280), v3(s * 150, 51.6, 36))
	end
	p.block({ c = rgb(188, 180, 162), m = M.Plaster }, v3(310, 2, 280), v3(0, 135, 36))
	for i = 0, 25 do
		p.drum({ c = if i % 2 == 0 then rgb(206, 198, 178) else rgb(186, 178, 158) }, v3(-140 + i * 11.2, 74, 146 + i % 2 * 3), Y, 13, 118)
	end
	p.block({ c = rgb(44, 70, 62) }, v3(300, 16, 8), v3(0, 24, 144))
	p.rod(L.brass, v3(-150, 128, 146), v3(150, 128, 146), 2.4)
	-- taps, a sponge as an island, bottles as cliffs
	for _, s in { -1, 1 } do
		p.drum(L.brass, v3(TAP + s * 13, 33, -74), Y, 5, 14)
		p.rod(L.brass, v3(TAP + s * 13 - 5, 41, -74), v3(TAP + s * 13 + 5, 41, -74), 2.4)
		p.rod(L.brass, v3(TAP + s * 13, 41, -79), v3(TAP + s * 13, 41, -69), 2.4)
		p.ball(L.ivory, Vector3.one * 3, v3(TAP + s * 13, 42.4, -74))
	end
	p.rod(L.brass, v3(TAP - 13, 31, -74), v3(TAP + 13, 31, -74), 4.6)
	p.rod(L.brass, v3(TAP, 31, -74), v3(TAP, 37, -64), 5.4)
	p.rod(L.brass, v3(TAP, 37, -64), v3(TAP, 32, -54), 5.4)
	p.ball({ c = rgb(150, 220, 226), m = M.Glass, r = 0.3, t = 0.25 }, v3(1.8, 2.8, 1.8), v3(TAP, 26, -53))
	p.block({ c = rgb(222, 176, 84), m = M.Sand }, v3(34, 13, 22), cfn(62, 3, -36) * ang(0, rad(24), rad(4)))
	for i = 0, 11 do
		p.ball({ c = rgb(176, 130, 56), m = M.Sand }, v3(3, 1, 3) * (0.6 + i % 3 * 0.3), v3(52 + i * 11 % 24, 9.8, -42 + i * 7 % 15))
	end
	local function bottle(at: Vector3, c: Color3, w: number, h: number)
		p.drum({ c = c, r = 0.16 }, at + v3(0, h / 2, 0), Y, w, h)
		p.ball({ c = c, r = 0.16 }, v3(w, w * 0.5, w), at + v3(0, h, 0))
		p.drum(L.ivory, at + v3(0, h + w * 0.34, 0), Y, w * 0.44, w * 0.4)
		p.drum({ c = rgb(230, 220, 196) }, at + v3(0, h * 0.5, 0), Y, w + 0.1, h * 0.36)
	end
	bottle(v3(96, 19, -76), rgb(40, 92, 86), 15, 34)
	bottle(v3(78, 19, -77), rgb(176, 86, 58), 12, 24)
	bottle(v3(-100, 19, -76), rgb(66, 74, 118), 16, 30)
	-- foam: drifts along the rim and one iceberg
	local rng = Random.new(6)
	local foam: Pen.Look, film: Pen.Look = { c = rgb(240, 236, 226), r = 0.04 }, { c = rgb(214, 230, 232), r = 0.3, t = 0.7 }
	local function drift(at: Vector3, wide: number, count: number, high: number)
		for i = 1, count do
			local a, d = rng:NextNumber(0, 6.28), math.sqrt(rng:NextNumber())
			local r = rng:NextNumber(2.4, 6) * (1.15 - d * 0.6)
			p.ball(
				if i % 7 == 0 then film else foam,
				Vector3.one * r,
				at + v3(math.cos(a) * d * wide, (1 - d) * high * rng:NextNumber(0.4, 1), math.sin(a) * d * wide * 0.7)
			)
		end
	end
	drift(v3(-88, 0, -40), 24, 40, 13)
	drift(v3(-50, 0, -30), 24, 60, 5.5) -- they come through this one
	drift(v3(30, 0, -52), 26, 44, 9)
	drift(v3(86, 0, 26), 24, 40, 10)
	drift(v3(-78, 0, 66), 22, 34, 8)
	drift(v3(24, 0, 28), 11, 16, 3)
	drift(v3(-62, 0, 132), 30, 50, 12)
	drift(v3(14, 0, 134), 34, 46, 9)
end

function Duck.build(parent: Instance, origin: CFrame, _real: boolean, crew: { number }): any
	local model = Instance.new("Model")
	model.Name = "DuckSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	tub(model, p)
	local ship = Props.star(model, "galleon")
	p.block(L.oak, v3(19, 0.7, 4), v3(-15, DECK, -3)) -- the plank
	p.block(L.walnut, v3(1, 1.2, 4.4), v3(-7.4, DECK + 0.3, -3))
	for i = 0, 5 do
		p.ball(L.iron, v3(0.5, 0.4, 0.5), v3(-9 - i * 2.6, DECK + 0.4, -3 + (i % 2 * 2 - 1) * 1.5))
	end
	local jar = Props.jar(model)
	local rope, rq = Pen.group(model, "Rope")
	rq.rod(L.pine, ZERO, v3(0, 0.1, 11), 0.3)
	local shark, sq = Pen.group(model, "Fin") -- cardboard, held on by a belt. it works anyway
	local card: Pen.Look = { c = rgb(94, 102, 116), m = M.Cardboard }
	sq.tri(card, v3(0, 0, 1.8), v3(0, 0, -2.6), v3(0, 5.6, 1.8), 0.4)
	sq.tri(card, v3(0, 0, 1.8), v3(0, 0, 2.6), v3(0, 5.6, 1.8), 0.4)
	sq.block({ c = rgb(176, 120, 72), m = M.Cardboard }, v3(0.44, 0.5, 5), v3(0, 0.1, 0))
	local duck = Props.toy(model, "duck", 1, 1.35, origin)
	local bram, pip = Cast.mini(model, nil, 2, S), Cast.mini(model, nil, 3, S)
	local crumbs = Cast.general(model, 1.45, true)
	local china: Pen.Look = { c = rgb(158, 146, 126) } -- in the full dawn: any lighter and it burns out
	local cupg, cq = Pen.group(model, "HisCup")
	cq.drum(china, v3(0, 0.36, 0), Y, 1, 0.72)
	cq.drum(L.tea, v3(0, 0.7, 0), Y, 0.86, 0.1)
	cq.drum(china, v3(0, 0, 0), Y, 1.7, 0.12)
	local ring, rr = Pen.group(model, "SwimRing") -- in case he falls in. nobody may laugh
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		rr.ball(
			{ c = if i // 2 % 2 == 0 then rgb(206, 70, 64) else rgb(236, 230, 214), r = 0.12 },
			v3(1.05, 0.95, 1.05),
			v3(math.cos(a) * 1.55, 0, math.sin(a) * 1.55)
		)
	end
	local open = Props.look(Props.OURS) -- you sit in the first one, large as in the room before
	open.rider = true
	local you = Cast.mini(model, crew[1], 1, 0.95)
	local flyers, wakes, bursts = {}, {}, {}
	for i = 1, 3 do
		flyers[i] = Props.plane(
			model,
			({ "sprout", "bumble", "loop" })[i],
			if i == 1 then open else Props.look(Props.OURS),
			if i == 1 then nil else crew[i]
		)
		wakes[i] = Props.puffs(model, 12, { rgb(244, 240, 228), rgb(214, 226, 222) }, 30 + i)
		bursts[i] = Props.puffs(model, 22, { rgb(222, 212, 192), rgb(214, 216, 206), rgb(226, 220, 204) }, 40 + i)
	end
	local ripples = {}
	for i = 1, 3 do
		ripples[i] = p.drum({ c = rgb(150, 206, 204), r = 0.2, t = 0.5 }, v3(0, 0.05, 0), Y, 1, 0.06)
	end
	local lamps: { [string]: { Light } } = {
		ship = {
			Living.lamp( -- the dawn on a bathrobe
				model,
				origin * CFrame.lookAt(v3(-15, 21, -23), v3(-3.2, 15, -7.4)),
				"SpotLight",
				{ Range = 34, Brightness = 1.4, Angle = 60, Color = rgb(255, 204, 140), Shadows = false }
			),
			Living.lamp( -- and what comes back from the wall behind us
				model,
				origin * CFrame.lookAt(v3(-34, 20, 12), v3(-19, 13, -3)),
				"SpotLight",
				{ Range = 44, Brightness = 2, Angle = 60, Color = rgb(255, 214, 164), Shadows = false }
			),
			Living.lamp( -- on the ship, from where we first see her
				model,
				origin * CFrame.lookAt(v3(-34, 26, 40), v3(-2, 10, 4)),
				"SpotLight",
				{ Range = 60, Brightness = 3, Angle = 70, Color = rgb(255, 206, 150), Shadows = false }
			),
			Living.lamp(
				model,
				origin * cfn(-20, 3, -3),
				"PointLight",
				{ Range = 20, Brightness = 0.7, Color = rgb(70, 206, 206), Shadows = false }
			),
		},
	}
	local fill = Living.lamp( -- flies in front of the lead plane: a face, not a shadow
		model,
		origin,
		"SpotLight",
		{ Range = 26, Brightness = 0, Angle = 70, Color = rgb(255, 214, 168), Shadows = false }
	)
	lamps.fill = { fill }
	-- close to the jar its glass would lie like a veil over two faces: then only its edges are there
	local edge, eq = Pen.group(model, "JarEdge")
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		eq.block({ c = rgb(224, 240, 236), r = 0.3, t = 0.25 }, v3(1.5, 0.5, 0.4), ang(0, a, 0) * cfn(0, 0.3, 5.7))
	end
	for i = 0, 2 do
		Living.shaft(
			model,
			origin * cfn(10 + i * 34, 84, -86),
			origin * cfn(-24 + i * 30, 2, -34 + i * 4),
			14,
			1.5,
			rgb(255, 204, 136),
			0.95
		)
	end

	local function draw(T: number)
		ship.pose(origin * cfn(3, -1, 0) * ang(0, rad(8), 0), { clock = T, down = GONE })
		-- she goes round and round: you see her back, then her face
		local a = T * 0.8 + 0.7
		local circle = v3(-20 + math.cos(a) * 13, -1, -3 + math.sin(a) * 13)
		local near = ease(T, 10.6, 12.4)
		local at = circle:Lerp(v3(-21, -0.6, -6), near)
		local way = v3(-math.sin(a), 0, math.cos(a)):Lerp(v3(-0.7, 0, 0.7), near)
		local seat = origin * CFrame.lookAt(at, at + way) * ang(rad(math.sin(T * 2) * 2 + 8 * near), 0, 0)
		duck.place(seat)
		shark.place(seat * cfn(0, 7.6, 3.4) * ang(rad(-14), 0, math.sin(T * 5) * 0.04))
		for i, one in ripples do
			local k = (T * 0.5 + i / 3) % 1
			one.Size = v3(0.06, 8 + k * 22, 8 + k * 22)
			one.Transparency = 0.45 + k * 0.55
			one.CFrame = origin * CFrame.fromMatrix(v3(at.X, 0.08 + i * 0.02, at.Z), Y, -X, Z)
		end
		-- the jar at the very end
		local slip = ease(T, PUSH, PUSH + 0.25) * 1.2 + ease(T, 15.7, 15.9) * 0.6
		local rock = math.sin(T * 2.2) * 2 + (if T > PUSH then math.exp(-(T - PUSH) * 1.6) * math.sin((T - PUSH) * 16) * 7 else 0)
		local stand = origin * cfn(JAR - v3(slip, 0, 0)) * ang(0, 0, rad(rock))
		jar.place(stand * ang(0, rad(-64), 0))
		edge.place(stand)
		local close = T > 3.6 and T < 7.2 or T > 13.6 and T < 16.6
		for i, clear in { 0.91, 0.5, 0.5 } do
			jar.parts[i].Transparency = if close then 1 elseif i == 2 then 0.8 else clear
		end
		rope.place(stand * cfn(0, 13, 0))
		for i, mini in { bram, pip } do
			local side = i * 2 - 3
			local fear = math.sin(T * 9 + i * 2) * 5
			local calm = i == 2 and T > 13.6 -- he has more important things to ask
			local how: any = {
				lean = v3(if calm then -6 else -10, 0, 0),
				head = if calm then v3(6, 0, math.sin(T * 1.6) * 5) else v3(-26 * (1 - ease(T, 7.2, 7.6)), breath(T, i) * 16, 0),
				armL = v3(if calm then 30 else 96 + fear, 0, 14),
				armR = v3(if calm then 100 + fear else 96 - fear, 0, 12),
				elbowL = 40,
				elbowR = 40,
				legL = v3(7, 0, 6),
				legR = v3(-7, 0, 6),
			}
			mini.pose(stand * cfn(side * 1.05, 0.4, side * 1.25) * ang(0, rad(if i == 1 then 112 else 146), 0), how)
		end
		-- the General in his bathrobe
		local base = origin * cfn(-3.2, DECK + 0.2, -7.4) * ang(0, rad(52), 0)
		local loud = T > 7.6 and T < 9.4
		local sip = ease(T, 9.5, 9.9) * (1 - ease(T, 10.4, 10.8))
		crumbs.talk(if loud then math.max(0, math.sin(T * 14)) * 0.15 else 0)
		local pose: Cast.Pose = {
			lean = v3(4, 0, 0),
			head = v3(mix(-6, 8, sip), breath(T, 1) * 5, 0),
			armR = v3(mix(44, 62, sip), 0, 4),
			elbowR = mix(56, 84, sip),
			armL = v3(-16, 0, 30),
			elbowL = 70,
			legL = v3(3, 0, 6),
			legR = v3(-3, 0, 6),
		}
		crumbs.pose(base, pose)
		cupg.place(cfn(crumbs.hand(1).Position + v3(0, 0.3, 0)) * base.Rotation * ang(rad(-20 * sip), 0, 0))
		ring.place(base * cfn(0, 2.5, 0) * ang(rad(4), 0, rad(3)))
		-- here you come, wheels in the water
		for i, plane in flyers do
			local s = T - 16.4 - ({ 0, 0.15, 0.3 })[i]
			if s < 0 then
				plane.group.show(false)
				wakes[i](origin * v3(0, -40, 0), -1, 1)
				bursts[i](origin * v3(0, -40, 0), -1, 1)
				if i == 1 then
					you.pose(origin * cfn(0, -900, 0), {})
					fill:SetAttribute("Now", 0)
				end
			else
				local lane = ({ 0, -14, 11 })[i]
				local spot = v3(-49 + lane + s * 2.9, 6 + i % 2 * 1 + math.sin(T * 2.4 + i) * 0.4, -32 - math.abs(lane) * 0.6 + s * 7.6)
				local cf = origin * cfn(spot) * ang(0, rad(200), 0) * ang(rad(-4), 0, rad(math.sin(T * 1.8 + i) * 8))
				plane.place(cf)
				plane.spin(T + i)
				if i == 1 then
					local go = ease(T, 17.3, 17.7) * (1 - ease(T, 19, 19.4))
					local how: Cast.Pose = {
						lean = v3(-4, 0, 0),
						head = v3(2, -34, 0), -- he looks at us
						armL = v3(40, 0, 4),
						elbowL = 30,
						armR = v3(mix(40, 84, go), 0, mix(10, 20, go)), -- a fist in the air, elbow bent
						elbowR = mix(30, 88, go),
						legL = v3(100, 0, 0),
						legR = v3(100, 0, 0),
					}
					you.helmet(1)
					you.pose(cf, how)
					you.pose(cf * cfn(SEAT - cf:PointToObjectSpace(you.head().Position)), how)
					fill:SetAttribute("Now", 2);
					(fill.Parent :: BasePart).CFrame = CFrame.lookAt((cf * cfn(6, 5, -12)).Position, cf.Position)
				end
				bursts[i](origin * v3(spot.X, 4, spot.Z + 4 - math.max(s - 0.3, 0) * 7), s - 0.3, 3.4)
				local k = (s + i * 0.2) % 0.6
				wakes[i](origin * v3(spot.X, 0.4, spot.Z - 5 - k * 14), k + 0.05, 2.8)
			end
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
			bram = face(bram),
			pip = face(pip),
			crumbs = face(crumbs),
			ship = function()
				return origin * cfn(0, 20, 0), 30
			end,
			duck = function()
				return duck.cf * cfn(0, 6, 0), 12
			end,
			plane = function()
				return you.head(), 1.2 * you.scale
			end,
		},
	}
end

return Duck
