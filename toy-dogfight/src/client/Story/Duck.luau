--!strict
-- "Operation Deep Water": the warship at sunrise, two pilots in a jar at the end of a plank, a fin below them, and three planes low over the water.
local Cast = require(script.Parent.Cast)
local Fx = require(script.Parent.Fx)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local M = Enum.Material
local L = Pen.L
local ease, mix, breath = Tl.ease, Tl.mix, Tl.breath
local S = 1.25

local Duck = {}
local DECK = 9.2
local JAR = v3(-19, DECK + 0.4, -3)
local TAP = -24
local SEAT = v3(0, 2.6, 0.5) -- your head, in the plane
local SLIP = 11.9 -- the ship rolls, the jar slides
local SEEN = 13.15 -- he sees your planes
local RAID = 15.4 -- and here you come
local COCKPIT = 30 -- the scene's clock from here on: close to you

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
		{ rgb(98, 112, 126), rgb(156, 134, 110), rgb(196, 130, 70), rgb(204, 114, 50), rgb(204, 156, 92) } -- not brighter: it stands behind everybody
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
		for i = 0, 6 do -- the arch, in steps behind its moulding
			local dx = (i + 0.5) / 7 * HALF
			local y = SPRING + math.sqrt(HALF * HALF - dx * dx)
			for _, s in { -1, 1 } do
				p.block(wall, v3(HALF / 7 + 0.1, 94 - y, 4), v3(x + s * dx, (94 + y) / 2, -94))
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
	for i = 0, 8 do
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
			local r = rng:NextNumber(2.8, 6.8) * (1.15 - d * 0.6)
			p.ball(
				if i % 7 == 0 then film else foam,
				Vector3.one * r,
				at + v3(math.cos(a) * d * wide, (1 - d) * high * rng:NextNumber(0.4, 1), math.sin(a) * d * wide * 0.7)
			)
		end
	end
	drift(v3(-88, 0, -40), 24, 30, 13)
	drift(v3(-50, 0, -52), 24, 32, 4) -- they come through this one
	drift(v3(30, 0, -52), 26, 32, 9)
	drift(v3(86, 0, 26), 24, 30, 10)
	drift(v3(-96, 0, 66), 18, 22, 8)
	drift(v3(24, 0, 28), 11, 16, 3)
	drift(v3(-62, 0, 132), 30, 34, 12)
	drift(v3(14, 0, 134), 34, 32, 9)
end

function Duck.build(parent: Instance, origin: CFrame, _real: boolean, crew: { number }): any
	local model = Instance.new("Model")
	model.Name = "DuckSet"
	model.Parent = parent
	local p = Pen.new(model, origin)
	tub(model, p)
	local ship = Props.star(model, "galleon")
	for _, d in model:GetDescendants() do -- its guns are cold: a glowing mouth looks like a yellow disc from near
		if d:IsA("BasePart") and d.Material == M.Neon and d:FindFirstAncestor("GalleonCannon") then
			d.Material, d.Color = M.SmoothPlastic, rgb(16, 14, 16)
		end
	end
	p.block(L.oak, v3(19, 0.7, 4), v3(-15, DECK, -3)) -- the plank
	p.block(L.walnut, v3(1, 1.2, 4.4), v3(-7.4, DECK + 0.3, -3))
	for i = 0, 5 do
		p.ball(L.iron, v3(0.5, 0.4, 0.5), v3(-9 - i * 2.6, DECK + 0.4, -3 + (i % 2 * 2 - 1) * 1.5))
	end
	local jar = Props.jar(model)
	-- what goes round below: one never sees more of it
	local fin, fq = Pen.group(model, "Fin")
	if not fq.sculpt("mission", "fin") then
		local hide: Pen.Look = { c = rgb(22, 27, 34), r = 0.16 }
		local swept = fq.at(ang(rad(24), 0, 0))
		swept.tri(hide, v3(0, -1, 2), v3(0, -1, -2.8), v3(0, 6, 2), 0.5)
		swept.tri(hide, v3(0, -1, 1.9), v3(0, -1, 3.2), v3(0, 0.8, 1.9), 0.42)
		fq.ball(hide, v3(1.7, 0.9, 7.4), v3(0, -0.1, 0.6))
	end
	local foamy: Pen.Look = { c = rgb(206, 222, 224), t = 0.35, r = 0.1 }
	for _, s in { -1, 1 } do
		for i = 1, 6 do -- the wave it pushes, open behind it
			fq.block(
				{ c = foamy.c, t = 0.2 + i * 0.12, r = 0.1 },
				v3(0.5 + i * 0.1, 0.1, 3.4),
				cfn(s * (0.5 + i * 1.05), 0.12, -3.4 + i * 2.9) * ang(0, rad(s * 20), 0)
			)
		end
	end
	local spray = Fx.sparks(model, 26, 81, rgb(214, 226, 228))
	local hatch, maddox = Cast.mini(model, nil, 3, S), Cast.mini(model, nil, 2, S)
	local rook = Cast.general(model, 1.6)
	local open = Props.look(Props.OURS)
	open.rider = true
	local you = Cast.mini(model, crew[1], 1, 0.95)
	local flyers, mist, drops = {}, {}, {}
	for i = 1, 3 do
		flyers[i] = Props.plane(
			model,
			({ "sprout", "bumble", "loop" })[i],
			if i == 1 then open else Props.look(Props.OURS),
			if i == 1 then nil else crew[i],
			1.2
		)
		mist[i] = Fx.spray(model, rgb(206, 214, 212))
		drops[i] = Fx.sparks(model, 22, 60 + i, rgb(222, 230, 228))
	end
	local rush: { BasePart } = {} -- the water that races by under you
	for i = 1, 18 do
		rush[i] = p.block({ c = rgb(196, 206, 200), t = 1, r = 0.2 }, v3(0.5, 0.1, 9), v3(0, -20, 0))
	end
	local dust = Fx.air(model, 32, 9, false)
	local lamps: { [string]: { Light } } = {
		-- from the deck lantern: warm from below left
		rook = {
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-15, 11, 4), v3(-5, 15, -7)),
				"SpotLight",
				{ Range = 30, Brightness = 1, Angle = 50, Color = rgb(255, 168, 96), Shadows = false }
			),
		},
		-- on the jar, from the side of the dawn
		jar = {
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-13, 17, -18), v3(-19, 13, -3)),
				"SpotLight",
				{ Range = 34, Brightness = 1.4, Angle = 50, Color = rgb(255, 186, 120), Shadows = false }
			),
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-6, 12, 9), v3(-19, 13, -3)),
				"SpotLight",
				{ Range = 30, Brightness = 0.5, Angle = 50, Color = rgb(150, 190, 214), Shadows = false }
			),
		},
		-- her side, from where we first see her
		ship = {
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-26, 5, 34), v3(1, 19, 2)), -- never on the water: it would lie there like snow
				"SpotLight",
				{ Range = 60, Brightness = 3.4, Angle = 50, Color = rgb(150, 192, 214), Shadows = false }
			),
			Living.lamp( -- and warm along her rail
				model,
				origin * CFrame.lookAt(v3(-20, 15, 17), v3(-3, 13, 2)),
				"SpotLight",
				{ Range = 36, Brightness = 1.8, Angle = 60, Color = rgb(255, 206, 160), Shadows = false }
			),
		},
		stare = { -- on Hatch's face, from where he looks
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-9, 15, 5), v3(-18.6, 14, -2)),
				"SpotLight",
				{ Range = 26, Brightness = 0.9, Angle = 30, Color = rgb(255, 226, 198), Shadows = false }
			),
		},
		cry = { -- on Maddox, from where we stand
			Living.lamp(
				model,
				origin * CFrame.lookAt(v3(-33, 17, 10), v3(-22.6, 13, -0.4)),
				"SpotLight",
				{ Range = 32, Brightness = 0.9, Angle = 40, Color = rgb(206, 220, 230), Shadows = false }
			),
		},
	}
	local fill = Living.lamp( -- flies in front of the lead plane
		model,
		origin,
		"SpotLight",
		{ Range = 40, Brightness = 0, Angle = 100, Color = rgb(255, 214, 176), Shadows = false }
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
			rgb(255, 178, 110),
			0.93
		)
	end

	local function draw(T: number)
		Living.only(lamps.ship, T < RAID)
		Living.only(lamps.cry, T >= 13 and T < RAID)
		Living.only(lamps.stare, T >= 7.6 and T < 10.4)
		Living.only(lamps.rook, T >= 4.6 and T < 7.6)
		ship.pose(origin * cfn(3, -1, 0) * ang(0, rad(8), 0), { clock = T })
		dust(origin * v3(-18, 13, -2), T, if T < COCKPIT then 0.6 else 0)
		-- the fin: round and round, then past us
		local a = T * 0.62 - 4.75
		local at = v3(-25 + math.cos(a) * 9, 0, 4 + math.sin(a) * 8)
		local seat = origin * CFrame.lookAt(at, at + v3(-math.sin(a), 0, math.cos(a)))
		fin.place(seat * ang(0, 0, math.sin(T * 2.6) * 0.05))
		local beat = T % 0.7
		spray((seat * cfn(0, 0.2, -2.4)).Position, beat + 0.02, v3(0, 0.5, 0), 6)
		-- the jar at the very end of the plank
		local rolled = T - SLIP
		local slip = ease(T, SLIP, SLIP + 0.7) * 3
		local hit = T - SEEN - 0.55 -- his fists on the glass
		local rock = math.sin(T * 1.9) * 1.4
			+ (if rolled > 0 then math.exp(-rolled * 2) * math.sin(rolled * 11) * 9 else 0)
			+ (if hit > 0 then math.exp(-(hit % 0.62) * 9) * math.sin(hit % 0.62 * 30) * 1.6 else 0)
		local stand = origin * cfn(JAR - v3(slip, 0, 0)) * ang(0, 0, rad(rock))
		jar.place(stand * ang(0, rad(-64), 0))
		edge.place(stand)
		local close = T >= 7.6 and T < 10.4 or T >= 13 and T < RAID
		for i, clear in { 0.91, 0.5, 0.5 } do
			jar.parts[i].Transparency = if close then 1 elseif i == 2 then 0.8 else clear
		end
		-- Hatch: arms crossed low, his eyes on Rook. He does not move
		local jolt = if rolled > 0 then math.exp(-rolled * 2) * math.sin(rolled * 11) else 0
		hatch.pose(stand * cfn(0.6, 0.4, 1.2) * ang(0, rad(-122), 0), {
			lean = v3(-5, 0, jolt * 12),
			head = v3(7 + breath(T, 2), breath(T, 1) * 2, 0),
			armL = v3(24, 34, 6),
			armR = v3(24, 34, 6),
			elbowL = 88,
			elbowR = 88,
			legL = v3(4, 0, 9),
			legR = v3(-4, 0, 9),
		})
		-- Maddox: behind him, hurt; then at the glass
		local up = ease(T, SEEN, SEEN + 0.4)
		local bang = if hit > 0 then math.exp(-(hit % 0.62) * 6) else 0
		local spot = v3(mix(-2.4, -1.5, up), 0.4, mix(-0.4, 2.6, up))
		maddox.pose(stand * cfn(spot) * ang(0, rad(mix(-140, -217, up)), 0), {
			lean = v3(mix(-14, -9, up), 0, jolt * -14),
			head = v3(mix(-10, 5, up), breath(T, 4) * 3, 0),
			armL = v3(mix(12, 122 - bang * 12, up), 0, mix(10, 16, up)),
			armR = v3(mix(20, 134 - (1 - bang) * 14, up), 0, mix(10, 14, up)),
			elbowL = mix(60, 26 + bang * 16, up),
			elbowR = mix(70, 26 + (1 - bang) * 16, up),
			legL = v3(8, 0, 7),
			legR = v3(-6, 0, 7),
		})
		-- Rook on his own deck, the dawn behind him
		local turned = ease(T, 4.7, 6)
		rook.talk(if T > 5.1 and T < 7.2 then math.max(0, math.sin(T * 13)) * 0.12 else 0)
		rook.pose(origin * cfn(-5, DECK + 0.2, -8) * ang(0, rad(mix(96, 152, turned)), 0), {
			lean = v3(3, 0, 0),
			head = v3(mix(-2, 5, turned), mix(-24, 0, turned), 0),
			armL = v3(-20, 122, 14),
			armR = v3(-20, 122, 14),
			elbowL = 70,
			elbowR = 70,
			legL = v3(2, 0, 7),
			legR = v3(-2, 0, 7),
		})
		-- three planes, wheels in the water
		for i, plane in flyers do
			local lane = ({ 0, -15, 14 })[i]
			local cf: CFrame
			local s = T - RAID - ({ 0, 0.16, 0.3 })[i]
			if i > 1 and not crew[i] then -- nobody beside you: then you come alone
				plane.group.show(false)
				mist[i](origin * v3(0, -40, 0), false, 1)
				drops[i](origin * v3(0, -40, 0), -1, Y, 1)
				continue
			end
			if T >= COCKPIT then
				s = T - COCKPIT
				cf = origin
					* cfn(-48 + lane, 7 + math.sin(T * 2.4 + i * 2) * 0.35 - math.abs(lane) * 0.08, -34 - math.abs(lane) * 0.7 + s * 2)
					* ang(0, math.pi, 0)
					* ang(rad(-3), 0, rad(math.sin(T * 1.8 + i) * 5))
			elseif T >= RAID then -- the other two start a little further back
				cf = origin
					* cfn(-41 + lane, 4.6 + i % 2 + math.sin(T * 5 + i) * 0.4 + ease(s, 1, 1.5) * 2.4, -60 + s * 50)
					* ang(0, math.pi, 0)
					* ang(rad(-3 + ease(s, 0.9, 1.4) * 10), 0, rad(math.sin(T * 3 + i) * 7))
			else
				plane.group.show(false)
				mist[i](origin * v3(0, -40, 0), false, 1)
				drops[i](origin * v3(0, -40, 0), -1, Y, 1)
				if i == 1 then
					you.pose(origin * cfn(0, -900, 0), {})
					fill:SetAttribute("Now", 0)
				end
				continue
			end
			plane.place(cf)
			plane.spin(T + i)
			local under = origin:PointToObjectSpace(cf.Position)
			local k = (s + i * 0.13) % 0.4
			drops[i](
				origin * v3(under.X, 0.4, under.Z - k * (if T >= COCKPIT then 30 else 0)),
				if under.Z > -6 then -1 else k + 0.02,
				v3(0, 0.8, if T >= COCKPIT then -1 else 0.4),
				15
			)
			mist[i](origin * v3(under.X, 0.8, under.Z - 3), T < COCKPIT, 1.8)
			if i == 1 then
				local how: Cast.Pose = {
					lean = v3(-10, 0, 0),
					head = v3(9, -20 * (1 - ease(T, COCKPIT + 0.1, COCKPIT + 0.5)) - 6, 0),
					armL = v3(44, 0, 4),
					elbowL = 34,
					armR = v3(44, 0, 6),
					elbowR = 34,
					legL = v3(100, 0, 0),
					legR = v3(100, 0, 0),
				}
				you.helmet(2)
				you.pose(cf, how)
				you.pose(cf * cfn(SEAT - cf:PointToObjectSpace(you.head().Position)), how)
				-- low over the water it goes ahead of all three: the window is behind them
				local low = T < COCKPIT
				fill:SetAttribute("Now", if low then 1 else 0.8);
				(fill.Parent :: BasePart).CFrame =
					CFrame.lookAt((cf * (if low then cfn(-3, 5, -20) else cfn(9, 3, -12))).Position, cf.Position)
			end
		end
		for i, one in rush do
			if T < COCKPIT then
				one.Transparency = 1
				continue
			end
			local k = ((T - COCKPIT) * 0.9 + i * 0.618) % 1
			one.Transparency = 0.5
			one.CFrame = origin * cfn(-48 + (i * 7.3 % 60) - 30, 0.1, 20 - k * 100)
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
			hatch = face(hatch),
			maddox = face(maddox),
			rook = face(rook),
			you = face(you),
			ship = function()
				return origin * cfn(0, 20, 0), 30
			end,
			jar = function()
				return jar.cf * cfn(0, 6, 0), 12
			end,
			gun = function()
				return origin * cfn(-8.5, 11.4, 6), 4
			end,
			fin = function()
				return fin.cf * cfn(0, 2.6, 0), 5
			end,
			plane = function()
				return flyers[1].group.cf * cfn(0, 1, 0), 6
			end,
		},
	}
end

return Duck
