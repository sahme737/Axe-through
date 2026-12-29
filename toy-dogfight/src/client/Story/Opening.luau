--!strict
-- "The Quiet Evening". Two tin pilots have the evening off on a side table: Bram stirs a cup of tea bigger than he is, old Pip fishes in the
-- goldfish's bowl, you listen to the radio with your friends. Then General Crumbs' black squadron comes out of the sun.
-- Opening.build(parent, origin, real, crew) -> { draw(T), lamps, hide }     crew = user ids: you first, then the friends flying with you

local Cast = require(script.Parent.Cast)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, ZERO = Vector3.yAxis, Vector3.zero
local span, ease, mix, breath = Tl.span, Tl.ease, Tl.mix, Tl.breath

export type Scene = { draw: (number) -> (), lamps: { [string]: { Light } }, hide: { string }?, who: { [string]: () -> (CFrame, number) } } -- who: middle of the face or thing (faces look along -Z), how high it is
local Opening = {}

local S = 1.25 -- how big a mini is: about five studs with his boots on
local HIP = 1.3 * S
local BURST = 14.05 -- through the curtains
local BOMB = 16.4 -- the tea goes up
local RUN = 18
local HITS = { 20.25, 20.95 }
local JAR = 22.7 -- the jar is over them
local LIFT = 24.1 -- after his last word
local GO = 28.7

local SIT = { legL = v3(88, 0, 5), legR = v3(82, 0, 5), kneeL = 82, kneeR = 74 }
local function with(a: any, b: any): any
	local out = table.clone(a)
	for key, value in b do
		out[key] = value
	end
	return out
end

local function flat(at: Vector3, to: Vector3): CFrame
	return CFrame.lookAt(at, v3(to.X, at.Y, to.Z))
end

local function build(parent: Instance, origin: CFrame, real: boolean, crew: { number }, calm: boolean): Scene
	local set = Living.build(parent, origin, real)
	local model = set.model
	local acts = set.acts
	local red, cream = rgb(226, 102, 34), rgb(236, 220, 190) -- the squad's orange
	local function at(p: Vector3): CFrame
		return origin * cfn(p)
	end

	local you = Cast.mini(model, crew[1], 1, S)
	local bram = Cast.mini(model, nil, 2, S)
	local pip = Cast.mini(model, nil, 3, S)
	local mates: { Cast.Mini } = {}
	for i = 2, math.min(#crew, 3) do
		mates[i - 1] = Cast.mini(model, crew[i], 1, S)
	end
	local crumbs = Cast.general(model, 1.7)
	local egg = Props.egg(model, 3.1)

	-- three red planes on the paper runway, noses to the mantelpiece
	local GROUND = 2.5
	local fleet = {
		Props.plane(model, "sprout", Props.look(Props.OURS), crew[1]),
		Props.plane(model, "bumble", Props.look(Props.OURS)),
		Props.plane(model, "loop", Props.look(Props.OURS)),
	}
	local bare = Props.look(Props.OURS)
	bare.rider = true
	local waits = Props.plane(model, "sprout", bare) -- yours, with an empty seat: nobody sits in the plane and in the deck chair
	local WEST = ang(0, rad(90), 0)
	local parked = { v3(20, GROUND, 12.2), v3(9, GROUND, 12.2), v3(-2, GROUND, 12.2) }
	local wrecks = { Props.wreck(model, "bumble", Props.look(Props.OURS)), Props.wreck(model, "loop", Props.look(Props.OURS)) }
	local smoke = { rgb(255, 214, 130), rgb(226, 214, 200), rgb(150, 140, 142), rgb(246, 238, 226) }
	local puffs = { Props.puffs(model, 16, smoke, 4), Props.puffs(model, 16, smoke, 9) }
	local steam = Props.puffs(model, 12, { rgb(196, 112, 48), rgb(226, 170, 110) }, 21)
	local chutes = { Props.chute(model, red, cream), Props.chute(model, cream, rgb(196, 140, 44)) }
	local jar = Props.jar(model)

	-- the black squadron: five out of the sun, over your head
	local raiders = {}
	for i = 1, 5 do
		raiders[i] = Props.plane(model, ({ "comet", "dart", "dart", "mallard", "dart" })[i], Props.look(Props.THEIRS))
	end
	local WEDGE = { ZERO, v3(-11, 3, -16), v3(11, 2, -18), v3(-3, 9, -34), v3(19, 8, -40) }
	local function raid(T: number)
		local s = T - BURST
		for i, plane in raiders do
			local o = WEDGE[i]
			local z, cf
			if T < 15.8 then
				z = -88 + s * (if s < 0 then 120 else 96) + o.Z
				local x = -9 + o.X * mix(1, 0.55, math.exp(-((z + 90) / 40) ^ 2)) + math.max(z + 60, 0) * (o.X * 0.012 - 0.04)
				local y = 21 + o.Y * 0.8 - Tl.ease(z, -70, 0) * 6 + math.max(z - 10, 0) * 0.3
				local bank = math.sin(T * 3 + i) * 8 - o.X * 1.2
				cf = at(v3(x, y, z)) * ang(0, math.pi, 0) * ang(rad(3), 0, rad(bank))
			else -- once round the room, then one after another over the table
				local u = (T - 16.05 - i * 0.32) * 74
				if i == 4 then
					u = (T - 19.9) * 80
				elseif i == 5 then
					u = (T - 20.6) * 80
				end
				local low = if i > 3 then 20 + math.max(-u, 0) * 0.1 + math.max(u, 0) * 0.25 else 13 + (u / 34) ^ 2 * 3
				cf = at(v3(-18 + i * 5, low, -8 + i * 3))
					* ang(0, rad(if i > 3 then 86 else -112 + i * 6), 0)
					* cfn(0, 0, -u)
					* ang(rad(math.clamp(u * 0.2, -10, 14)), 0, rad(-14 + i * 7))
			end
			plane.place(cf)
			plane.spin(T + i)
		end
	end

	local function squad(T: number)
		-- take-off: a roll, a jump, and then they come for you
		for i, plane in { fleet[2], fleet[3] } do
			local start = parked[i + 1]
			local go = RUN - 0.1 + (2 - i) * 0.5
			local s = math.max(T - go, 0)
			local path = function(u: number): Vector3
				local x = start.X - 13 * u * u - 3 * u
				local up = math.max(u - 0.75, 0)
				return v3(x, GROUND + up * up * 9.5, start.Z + (if i == 1 then up * up * 2 else -up * up * 5))
			end
			local p, q = path(s), path(s + 0.05)
			local away = T >= HITS[i]
			if away then
				plane.group.show(false)
			else
				local dir = q - p
				local rot = if s > 0 then CFrame.lookAt(ZERO, dir) else WEST
				plane.place(
					at(p)
						* rot
						* ang(rad(if s < 0.75 then 6 * (1 - s) else 0), 0, rad(if s > 0.75 then (if i == 1 then -12 else 14) else 0))
						* cfn(0, if s > 0 and s < 0.75 then math.sin(T * 60) * 0.05 else 0, 0)
				)
			end
			plane.spin(if T > RUN - 0.9 then T else 0)
			local hit = HITS[i]
			local hs = hit - go
			local hp, hq = path(hs), path(hs + 0.05)
			wrecks[i](at(hp) * CFrame.lookAt(ZERO, hq - hp), (hq - hp) / 0.05, T - hit)
			puffs[i]((at(hp)).Position, T - hit, 9)
			-- and down they come
			local spot = v3(-6.9 - (i - 1) * 4.4, 0, 7.8 + (i - 1) * 0.6)
			local mini = if i == 1 then bram else pip
			if T >= hit then
				local fall = T - hit
				local land = JAR - 0.12 + i * 0.05
				local k = span(T, hit, land)
				local swayX = math.sin(T * 3 + i * 2) * (1 - k) * 1.4
				local from = hp + v3(0, 3, 0)
				local down = from:Lerp(spot, k ^ 0.85) + v3(swayX, math.max(1 - fall * 1.6, 0) * fall * 10, 0)
				local lifted = if T > LIFT then (T - LIFT) ^ 2 * 34 else 0
				local cf = at(down + v3(0, lifted, 0)) * ang(0, rad(232 - i * 14), rad(swayX * 5))
				local panic = math.sin(T * 17 + i * 2)
				if T < land then
					mini.pose(cf, {
						armL = v3(164, 0, 12),
						armR = v3(164, 0, 12),
						elbowL = 8,
						elbowR = 8,
						legL = v3(18 + panic * 24, 0, 8),
						legR = v3(18 - panic * 24, 0, 8),
						kneeL = 34,
						kneeR = 34,
						head = v3(-14, 12, 0),
					})
				else -- hands on the glass
					mini.pose(cf, {
						lean = v3(-8, 0, 0),
						armL = v3(112 + panic * 10, 0, 16),
						armR = v3(112 - panic * 10, 0, 16),
						elbowL = 34,
						elbowR = 34,
						legL = v3(6, 0, 6),
						legR = v3(-8, 0, 6),
						kneeR = 12,
						head = v3(10 + panic * 4, 0, 0),
					})
				end
				local shut = ease(T, land - 0.1, land + 0.35)
				local size = math.min(fall / 0.3, 1)
				if fall < 0.12 or shut >= 1 then
					chutes[i].show(false)
				else
					chutes[i].place(cf * cfn(0, 4.2 - 6 * (1 - size) - shut * 7, shut * 4) * ang(rad(shut * 74), T * 0.3, 0))
				end
			else
				chutes[i].show(false)
			end
		end
		-- the jar comes down on its strings
		local drop = ease(T, JAR - 0.75, JAR)
		local high = 54 * (1 - drop) + (if T > LIFT then (T - LIFT) ^ 2 * 34 else 0)
		if T < JAR - 0.8 or T > 24.6 then
			jar.show(false)
		else
			local swing = math.sin(T * 5) * (if T > LIFT then 3 else 1 - drop)
			jar.place(at(v3(-9.2, high + 0.05, 8.2)) * ang(0, rad(-14), rad(swing)))
		end
	end

	local STEP = v3(8.2, 4.4, -6.4)
	local SEAT = v3(-18.6, 11.4, 0.4)
	local CHAIR = cfn(19.2, 0, -2.2) * ang(0, rad(38), 0)
	local tip = v3(-13.6, 17.6, -5.6)
	local pole: Pen.Group, line: Pen.Group, float: Pen.Group
	do
		local g, p = Pen.group(model, "Rod")
		p.rod(Pen.L.pine, v3(0, 0, 0.8), v3(0, 0, -8.6), 0.17)
		p.drum(Pen.L.brass, v3(0, -0.2, 0.2), Vector3.xAxis, 0.6, 0.3)
		pole = g
		local g2, p2 = Pen.group(model, "Line")
		p2.rod(Pen.L.ivory, ZERO, v3(0, -7, 0), 0.05)
		line = g2
		local g3, p3 = Pen.group(model, "Float")
		p3.ball({ c = rgb(190, 40, 36) }, v3(0.7, 0.8, 0.7), ZERO)
		p3.ball(Pen.L.ivory, v3(0.66, 0.6, 0.66), v3(0, 0.3, 0))
		float = g3
	end

	local function peace(T: number)
		if T < HITS[1] then -- Bram, his whole weight on the spoon
			if T < 15.9 then
				local turn = math.min(T, 11.4) * 2.3
				local grip = v3(6.75 + math.cos(turn) * 1.35, 9 + math.sin(turn) * 0.25, -5.1 + math.sin(turn) * 1.35)
				local cf = flat(STEP, v3(3, 0, -3.6))
				local top = origin * grip
				local calm = T < 11.4
				bram.pose(origin * cf, {
					lean = if calm then v3(-10 - math.sin(turn) * 10, 0, math.cos(turn) * 9) else v3(-22 * ease(T, 11.4, 11.9), 0, 0),
					head = if calm then v3(-4, math.sin(T * 0.9) * 14, 0) else v3(mix(0, 8, ease(T, 12.6, 13.2)), 0, 0),
					grabL = if calm then top + Y * 0.45 else nil,
					grabR = if calm then top - Y * 0.35 else nil,
					armL = v3(26, 0, 18),
					armR = v3(26, 0, 18),
					legL = v3(18, 0, 7),
					legR = v3(-16, 0, 7),
					kneeR = 4,
				})
			else -- runs for his plane
				local k = span(T, 15.9, 18)
				local stride = math.sin(T * 17)
				bram.pose(origin * flat(v3(mix(9.6, 3.4, k), 0.05, mix(1, 10.4, k)), v3(0, 0, 15.6)), {
					lean = v3(-20, 0, 0),
					legL = v3(stride * 52, 0, 0),
					legR = v3(-stride * 52, 0, 0),
					kneeL = 40 + stride * 30,
					kneeR = 40 - stride * 30,
					armL = v3(-stride * 60, 0, 8),
					armR = v3(stride * 60, 0, 8),
					elbowL = 80,
					elbowR = 80,
				})
				if k >= 1 then
					bram.show(false)
				end
			end
		end
		local fishing = T < 15.6
		if T < HITS[2] then
			if fishing then
				local meet = ease(T, 6.1, 6.7) * (1 - ease(T, 9.2, 9.8))
				local cf = flat(SEAT, v3(-11, 0, -2.4)) * cfn(0, 0.34 * S - HIP, 0)
				local bend = v3(-12 - meet * 20 + breath(T, 2), 0, 0)
				local hold = origin * cf * cfn(0.42, 3.05, -1.75 - meet * 0.35)
				pip.pose(
					origin * cf,
					with(SIT, {
						lean = bend,
						head = v3(4 - meet * 22, math.sin(T * 0.7) * 8 * (1 - meet), meet * 9 * math.sin(T * 1.3)),
						grabL = hold.Position,
						grabR = hold.Position + hold.LookVector * -0.6,
						kneeL = 78 + math.sin(T * 2.4) * 9,
					})
				)
				local bob = math.sin(T * 2.1) * 0.1 - math.max(0, 1 - math.abs(T - 8.5) / 0.18) * 1.3 -- it has taken the bait. twice
				local top = tip + v3(0, bob * 0.4, 0)
				pole.place(CFrame.lookAt(hold.Position, origin * top))
				line.place(at(top))
				float.place(at(tip + v3(0, -6.8 + bob, 0)))
			else
				local k = span(T, 15.6, 18)
				local stride = math.sin(T * 18)
				pip.pose(origin * flat(v3(mix(-14, -7.4, k), 0.05, mix(4, 9.6, k)), v3(0, 0, 16)), {
					lean = v3(-16, 0, 0),
					legL = v3(stride * 48, 0, 0),
					legR = v3(-stride * 48, 0, 0),
					kneeL = 40 + stride * 30,
					kneeR = 40 - stride * 30,
					armL = v3(150 + stride * 20, 0, 14),
					armR = v3(150 - stride * 20, 0, 14),
				})
				if k >= 1 then
					pip.show(false)
				end
				pole.show(false)
				line.show(false)
				float.show(false)
			end
		end
		-- you, feet up
		if T < 8.95 or calm then -- too far from the cup for the first pictures: they come when it is about you
			you.show(false)
			for _, mate in mates do
				mate.show(false)
			end
		elseif T < 27.2 then
			local alert = ease(T, 10.7, 11.2)
			local seat = CHAIR * cfn(0, 1.5 - HIP + 0.36, 0.1)
			you.helmet(0)
			you.pose(origin * seat, {
				lean = v3(mix(38, 14, alert), 0, 0),
				head = v3(mix(-24, -6, alert) + breath(T, 0) * 1.5, mix(16, -12, ease(T, 9.6, 10.2)) + mix(0, 34, alert), 0),
				legL = v3(96, 0, 6),
				legR = v3(108, 0, 2),
				kneeL = 40,
				kneeR = 34 + math.sin(T * 5.2) * 5 * (1 - alert), -- one foot keeps time with the music
				armL = v3(mix(20, 52, alert), 0, 14),
				armR = v3(mix(30, 48, alert), 0, 12),
				elbowL = 60,
				elbowR = 72,
			})
			local spots = { { flat(v3(24.4, 2.2, -1.4), v3(16, 0, -9)), 0.4 }, { cfn(24.6, 0, -8) * ang(0, rad(110), 0), 1.9 } }
			for i, mate in mates do
				local spot = spots[i]
				if i == 1 then
					mate.pose(
						origin * (spot[1] :: CFrame) * cfn(0, 0.34 * S - HIP, 0),
						with(SIT, {
							lean = v3(6 + breath(T, 3), 0, 0),
							head = v3(4, mix(0, 40, alert), breath(T, 1) * 4),
							armL = v3(-18, 0, 20),
							armR = v3(-18, 0, 20),
							elbowL = 6,
							elbowR = 6,
						})
					)
				else
					mate.pose(origin * (spot[1] :: CFrame), {
						lean = v3(-4, 0, 0),
						head = v3(-6, breath(T, 5) * 12, 0),
						armL = v3(26, 0, 6),
						armR = v3(26, 0, 6),
						elbowL = 100,
						elbowR = 100,
						legL = v3(4, 0, 5),
						legR = v3(-6, 0, 6),
					})
				end
			end
		end
	end

	local function general(T: number)
		if T < 21.6 or T > 27.6 then
			crumbs.show(false)
			egg.show(false)
			return
		end
		local base = origin * flat(v3(-51, 2.4, 2.4), v3(-38, 0, -0.6))
		local point = ease(T, 25.5, 25.85)
		local speak = if T > 24.95 and T < 26.8 then math.max(0, math.sin((T - 24.95) * 15)) * 0.16 else 0
		crumbs.talk(speak)
		crumbs.pose(base, {
			lean = v3(4 - point * 10, mix(-10, 6, point), 0),
			head = v3(mix(14, -8, ease(T, 24.6, 25.4)), mix(-22, 0, ease(T, 24.6, 25.4)), 0),
			armR = v3(mix(-24, 56, point), 0, mix(10, 8, point)), -- a bent arm and one finger
			elbowR = mix(50, 52, point),
			armL = v3(20, 0, 30),
			elbowL = 96,
			legL = v3(3, 0, 5),
			legR = v3(-3, 0, 5),
		})
		egg.place(base * cfn(-1.9, 4.5, -1.15) * ang(rad(-16), T * 0.12, rad(20)))
	end

	local function start(T: number)
		local plane, other = fleet[1], waits
		if T < GO then
			plane, other = waits, fleet[1]
		end
		other.group.show(false)
		plane.spin(if T > 27.9 then T else 0)
		local s = math.max(T - GO, 0)
		local u = 8 * s + 26 * s * s
		local up = math.max(s - 0.62, 0)
		local p = parked[1] - v3(u, -up * up * 16, 0)
		plane.place(
			at(p)
				* WEST
				* ang(rad(5 * (1 - math.min(s * 2, 1)) + up * 26), 0, rad(up * -16))
				* cfn(0, if T > 27.9 and s < 0.5 then math.sin(T * 63) * 0.05 else 0, 0)
		)
		if T >= 27.2 and T < GO then
			-- standing in front of your plane: cap on, goggles down
			you.helmet(if T < 27.55 then 1 else 1 + ease(T, 27.85, 28.05))
			local cf = origin * cfn(16.4, 0.1, 12.2) * ang(0, rad(74), 0)
			local reach = ease(T, 27.55, 27.8) * (1 - ease(T, 28.1, 28.35))
			you.pose(cf, { lean = v3(-3, 0, 0), head = v3(mix(-16, 2, ease(T, 27.3, 28)), mix(-14, 0, ease(T, 27.3, 28)), 0) })
			local head = you.head()
			local l, r = (head * cfn(-0.75, 0.25, -0.66)).Position, (head * cfn(0.75, 0.25, -0.66)).Position
			you.pose(cf, {
				lean = v3(-3, 0, 0),
				head = v3(mix(-16, 2, ease(T, 27.3, 28)), mix(-14, 0, ease(T, 27.3, 28)), 0),
				grabL = if reach > 0.02 then (cf * cfn(-1, 1.7, -0.4)).Position:Lerp(l, reach) else nil,
				grabR = if reach > 0.02 then (cf * cfn(1, 1.7, -0.4)).Position:Lerp(r, reach) else nil,
				swing = 1.1,
				armL = v3(-6, 0, 12),
				armR = v3(-6, 0, 12),
				legL = v3(2, 0, 8),
				legR = v3(-2, 0, 8),
			})
		elseif T >= GO then
			you.show(false)
		end
	end

	local rings = { time = 4 }
	local spoon = { stop = 11.4 }
	local fish = { from = 5.8, to = 9.2 }
	local fall = { gap = 0.055 }
	local gone = { time = 1.6 }
	local cross = { cross = { 12.2, 12.6, 14.3, 14.6 } }
	-- you have your own light: warm on the face, a cold edge behind. On only while the picture is about you
	local function mine(from: Vector3, to: Vector3, bright: number, wide: number, color: Color3): Light
		return Living.lamp(
			model,
			origin * CFrame.lookAt(from, to),
			"SpotLight",
			{ Range = 24, Brightness = bright, Angle = wide, Color = color, Shadows = false }
		)
	end
	local WARM, EDGE = rgb(255, 214, 172), rgb(255, 236, 214)
	local chair, stand = v3(19.4, 4, -1.8), v3(16.4, 4.3, 12.2)
	local face: { { on: number, off: number, base: number, lamp: Light } } = {
		{ on = 9, off = 11.4, base = 1.2, lamp = mine(v3(11.6, 7.4, -9), chair, 1.2, 34, WARM) },
		{ on = 9, off = 11.4, base = 2.5, lamp = mine(v3(25.4, 10, 5), chair, 2.5, 40, EDGE) },
		{ on = 27.2, off = 28.7, base = 1.2, lamp = mine(v3(8.4, 7.6, 6.4), stand, 1.2, 34, WARM) },
		{ on = 27.2, off = 28.7, base = 2.5, lamp = mine(v3(22.4, 11, 16.6), stand, 2.5, 40, EDGE) },
	}
	set.lamps.face = {}
	for i, one in face do
		set.lamps.face[i] = one.lamp
	end
	local clear: { number } = {}
	for i, wall in set.walls do
		clear[i] = wall.Transparency
	end
	local function draw(T: number)
		for _, one in face do
			one.lamp:SetAttribute("Now", if T >= one.on and T < one.off then one.base else 0)
		end
		local close = T >= 6.2 and T < 9 -- nose to nose with the goldfish: nothing in between
		for i, wall in set.walls do
			wall.Transparency = if close then (if i == 1 then 1 elseif i == 2 then 0.88 else 0.8) else clear[i]
		end
		acts.curtains(T - BURST, nil, T)
		acts.dominoes(T - 15.7, fall, T)
		acts.rings(T - 11.2, rings, T)
		acts.spoon(T - BOMB, spoon, T)
		acts.geyser(T - BOMB, nil, T)
		acts.fish(T, fish, T)
		acts.radio(T - 10.6, gone, T)
		acts.sunlight(T, cross, T)
		steam((at(v3(3, 7, -3.4))).Position, T - BOMB, 4.6)
		raid(T)
		peace(T)
		squad(T)
		general(T)
		start(T)
	end
	local function mini(m: Cast.Mini): () -> (CFrame, number)
		return function()
			return m.head(), 1.2 * m.scale
		end
	end
	local function thing(g: Pen.Group, size: number): () -> (CFrame, number)
		return function()
			return g.cf, size
		end
	end
	return {
		draw = draw,
		lamps = set.lamps,
		hide = set.hide,
		who = {
			you = mini(you),
			bram = mini(bram),
			pip = mini(pip),
			crumbs = mini(crumbs),
			raider = thing(raiders[1].group, 6),
			ally = function(): (CFrame, number) -- the plane, then who sat in it
				if fleet[2].group.cf.Position.Y < origin.Y - 500 then
					return bram.head(), 6
				end
				return fleet[2].group.cf, 6
			end,
			plane = function(): (CFrame, number)
				local g = fleet[1].group
				return if g.cf.Position.Y < origin.Y - 500 then waits.group.cf else g.cf, 6
			end,
			goldfish = thing(set.groups.goldfish, 3),
			tea = function(): (CFrame, number)
				return set.groups.tea.cf * cfn(0, 5.4, 0), 6
			end,
		},
	}
end

function Opening.build(parent: Instance, origin: CFrame, real: boolean, crew: { number }): Scene
	return build(parent, origin, real, crew, false)
end
-- The table and the two pilots, without you and your friends: for the epilogue
function Opening.table(parent: Instance, origin: CFrame, real: boolean, crew: { number }): Scene
	return build(parent, origin, real, crew, true)
end

return Opening
