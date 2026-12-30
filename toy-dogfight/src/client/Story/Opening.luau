--!strict
-- "The Ambush". The squadron has the evening off on a side table: Maddox and Hatch round a cup of tea, you by the radio. Then General Rook's black
-- squadron comes through the window. Hatch is shot down, Maddox is caught, you are the only one who gets away. The script: docs/SCRIPT.md
-- Opening.build(parent, origin, real, crew) -> { draw(T), lamps, hide }     crew = user ids: you first, then the friends flying with you
local Cast = require(script.Parent.Cast)
local Fx = require(script.Parent.Fx)
local Living = require(script.Parent.Living)
local Pen = require(script.Parent.Pen)
local Props = require(script.Parent.Props)
local Tl = require(script.Parent.Tl)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, Z, ZERO = Vector3.yAxis, Vector3.zAxis, Vector3.zero
local M = Enum.Material
local span, ease, mix, breath = Tl.span, Tl.ease, Tl.mix, Tl.breath

export type Scene = { draw: (number) -> (), lamps: { [string]: { Light } }, hide: { string }?, who: { [string]: () -> (CFrame, number) } } -- who: middle of the face or thing (faces look along -Z), how high it is
local Opening = {}

local S = 1.25 -- how big a mini is: about five studs with his boots on
local HIP = 1.3 * S
-- when, on the scene's clock (Config/Story: it is the film's, but for the moment the window breaks)
local DARK = 7.4
local UP = 8.1 -- they are on their feet
local BURST = 10.5
local STRAFE = 12.4
local BOMB = 13.1 -- the cup
local LOST = 14.15 -- Maddox' plane
local RUN = 14.3 -- Hatch takes off
local HIT = 15.72
local BAIL = 16.2
local JAR = 18.2
local ROOK, SPEAKS = 20.4, 21.4
local STAND, SEATED = 23.4, 25.6
local GO = 26.95

local GROUND = 2.5
local PLANES = { v3(20, GROUND, 12.2), v3(9, GROUND, 12.2), v3(-2, GROUND, 12.2) } -- yours, Hatch's, Maddox'
local CUP = v3(3, 0, -3.4)
local SEAT = v3(0, 2.6, 0.5) -- your head, in your plane
local CAUGHT = v3(-6.2, 0.05, 8.8)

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

local function running(t: number, bent: number): Cast.Pose
	local stride = math.sin(t * 15)
	return {
		lean = v3(-22 - bent, stride * 8, 0),
		head = v3(16 + bent * 0.6, -stride * 6, 0),
		drop = 0.1 + math.abs(stride) * 0.12,
		legL = v3(stride * 58 + 8, 0, 0),
		legR = v3(-stride * 58 + 8, 0, 0),
		kneeL = 46 - stride * 40,
		kneeR = 46 + stride * 40,
		armL = v3(-stride * 62, 0, 8),
		armR = v3(stride * 62, 0, 8),
		elbowL = 88,
		elbowR = 88,
	}
end

local function build(parent: Instance, origin: CFrame, real: boolean, crew: { number }, calm: boolean): Scene
	local set = Living.build(parent, origin, real, calm)
	local model = set.model
	local acts, lamps = set.acts, set.lamps
	local function at(p: Vector3): CFrame
		return origin * cfn(p)
	end
	local maddox = Cast.mini(model, nil, 2, S)
	local hatch = Cast.mini(model, nil, 3, S)

	local function seated(m: Cast.Mini, spot: Vector3, to: Vector3, how: any)
		m.pose(origin * flat(spot, to) * cfn(0, 0.34 * S - HIP, 0), with(SIT, how))
	end
	-- a quiet evening: Maddox on the sugar, Hatch across from him
	local function rest(T: number)
		seated(maddox, v3(8.6, 4.4, -6.2), v3(4, 0, 12), {
			lean = v3(-12 + breath(T, 2) * 1.4, 0, 0),
			head = v3(-4, 16 + math.sin(T * 0.6) * 10, 0),
			armL = v3(44, 0, 6),
			armR = v3(44, 0, 6),
			elbowL = 30,
			elbowR = 34,
			kneeR = 70,
		})
		seated(hatch, v3(-2.4, 2.2, 4.2), v3(6, 0, 14), {
			lean = v3(8 + breath(T, 5), 0, 0),
			head = v3(-2, -14 + math.sin(T * 0.8) * 9, 0),
			armL = v3(-20, 0, 20),
			armR = v3(-20, 0, 20),
			elbowL = 8,
			elbowR = 8,
			legR = v3(70, 0, 5),
			kneeR = 40,
		})
	end
	local function mini(m: Cast.Mini): () -> (CFrame, number)
		return function()
			return m.head(), 1.2 * m.scale
		end
	end
	local NONE = { time = 1.6 }
	if calm then -- for the ending: the table and the two pilots
		return {
			draw = function(T: number)
				Living.only(lamps.fire, false)
				Living.only(lamps.key, T < 5)
				Living.only(lamps.jar, T < 5)
				acts.dark(0.55, nil, 0)
				acts.curtains(-1, nil, T)
				acts.rings(-1, NONE, T)
				acts.spoon(-1, nil, T)
				acts.geyser(-1, nil, T)
				acts.radio(-1, NONE, T)
				acts.sunlight(T, { cross = {}, dark = 0.4 }, T)
				rest(T)
				-- Maddox came over to you: first before us, while he says it, then behind your shoulder
				local near = T < 2.6
				maddox.pose(
					origin * flat(if near then v3(8.9, 0.05, 9) else v3(8.6, 0.05, 1.6), if near then v3(11.4, 0, 14) else v3(13, 0, 6)),
					{
						lean = v3(-4 + breath(T, 2), 0, 0),
						head = v3(3 + breath(T, 1), if near then -24 + ease(T, 1.7, 2.3) * 14 else 0, 0),
						armL = v3(24, 34, 6),
						armR = v3(24, 34, 6),
						elbowL = 88,
						elbowR = 88,
						legL = v3(4, 0, 8),
						legR = v3(-4, 0, 8),
					}
				)
				if T >= 5 then -- they have gone to bed; only the box is awake
					maddox.show(false)
					hatch.show(false)
				end
			end,
			lamps = lamps,
			hide = set.hide,
			who = { maddox = mini(maddox), hatch = mini(hatch) },
		}
	end

	local you = Cast.mini(model, crew[1], 1, S)
	local mates: { Cast.Mini } = {}
	for i = 2, math.min(#crew, 3) do
		mates[i - 1] = Cast.mini(model, crew[i], 1, S)
	end
	local rook = Cast.general(model, 1.7)
	rook.face("angry")

	local ours = Props.look(Props.OURS)
	local fleet = { [2] = Props.plane(model, "bumble", ours, nil, 1.3), [3] = Props.plane(model, "loop", ours, nil, 1.3) }
	local bare = Props.look(Props.OURS)
	bare.rider = true
	local waits = Props.plane(model, "sprout", bare) -- yours, with an empty seat: you take it yourself, goggles down
	local pilot = Cast.mini(model, crew[1], 1, 0.95)
	local WEST = ang(0, rad(90), 0)
	local wrecks = { Props.wreck(model, "bumble", ours), Props.wreck(model, "loop", ours) }
	local blasts = {}
	for i = 1, 4 do
		blasts[i] = Fx.blast(model, i * 4)
	end
	local chute = Props.chute(model, rgb(226, 102, 34), rgb(200, 188, 166))
	local jar = Props.jar(model, true)

	-- far out, before the last light: many. Only their shapes; the first five come through the window
	local swarm = {}
	for i = 1, 14 do
		local g, q = Pen.group(model, "Swarm")
		local black: Pen.Look = { c = rgb(10, 11, 15), m = M.Slate }
		q.block(black, v3(1.9, 1.9, 11), ZERO)
		q.block(black, v3(19, 0.5, 3), v3(0, 0.2, -1.4))
		q.block(black, v3(7, 0.4, 1.8), v3(0, 0.4, 5))
		q.block(black, v3(0.4, 3, 2), v3(0, 1.6, 5))
		q.drum(black, v3(0, 0, -5), Z, 2.5, 2)
		local rank = math.floor((math.sqrt(8 * i - 7) - 1) / 2) -- one, two, three, ...
		local file = i - rank * (rank + 1) / 2 - 1 - rank / 2
		swarm[i] = { g = g, at = v3(file * 21 + (i * 7 % 5 - 2) * 1.6, rank * 3 + (i * 5 % 7 - 3) * 2.6, -rank * 24 - i * 5 % 9) }
	end
	local raiders = {}
	for i = 1, 5 do
		raiders[i] = Props.plane(model, ({ "comet", "dart", "dart", "comet", "dart" })[i], Props.look(Props.THEIRS), nil, 1.8)
	end
	-- what a film needs of a battle
	local fires = {}
	for i = 1, 5 do
		fires[i] = Fx.fire(model, i * 3)
	end
	local RED = rgb(255, 120, 56)
	local bullets = { Fx.tracers(model, 9, RED), Fx.tracers(model, 9, RED) }
	local sparks = { Fx.sparks(model, 16, 3), Fx.sparks(model, 16, 8), Fx.sparks(model, 14, 12) }
	local splinters = { Fx.sparks(model, 11, 21, rgb(126, 78, 46)), Fx.sparks(model, 11, 25, rgb(214, 206, 190)) }
	local smoke = Fx.trail(model, true)
	local glass = Fx.shards(model, 60, 17, function(rng: Random): (Vector3, Vector3)
		local x, y = rng:NextNumber(-34, 14), rng:NextNumber(2, 50)
		local near = rng:NextNumber() ^ 2 -- a few come very close
		return v3(x, y, -97), v3((-4 - x) * near * 1.2 + rng:NextNumber(-12, 12), (8 - y) * near + rng:NextNumber(-8, 22), 62 + near * 84)
	end)

	local ash, dust = Fx.air(model, 30, 6, true), Fx.air(model, 20, 9, false)
	-- what stays: holes in the table along the line they shot, soot on the wall over the mantel, a wing that will not fly again, your own paint
	local scars, sp = Pen.group(model, "Scars")
	local marks: { { g: Pen.Group, at: number } } = {} -- each comes when it is made, not before
	local function mark(when: number): Pen.Pen
		local g, pen = Pen.group(model, "Scars")
		table.insert(marks, { g = g, at = when })
		return pen
	end
	local rng = Random.new(41)
	local burnt: Pen.Look, hole: Pen.Look, torn: Pen.Look =
		{ c = rgb(26, 20, 20) }, { c = rgb(10, 8, 8) }, { c = rgb(150, 108, 72), m = M.Wood }
	for i = 0, 17 do
		local k = i / 17
		local p = v3(mix(17, -9, k) + rng:NextNumber(-1.4, 1.4), 0.14, mix(-3, 9, k) + rng:NextNumber(-1.2, 1.2))
		local wide = rng:NextNumber(0.6, 1.15)
		local q = mark(STRAFE + 1.5 * k + 0.04)
		local char = q.block({ c = hole.c, t = 1 }, v3(wide * 1.7, 0.02, wide * 1.7), v3(p.X, 0.14, p.Z)) -- its rim is burnt, not cut
		Pen.soft(Pen.sheet(char, Enum.NormalId.Top), 0.5, 0.5, 1, hole.c, 0.04, 14, 2.4)
		q.block(
			torn,
			v3(0.18, 0.1, wide * 1.6),
			cfn(p + v3(0, 0.06, 0)) * ang(rad(rng:NextNumber(10, 34)), rng:NextNumber(0, 6.2), 0) * cfn(0, 0, wide * 0.6)
		)
	end
	for _, one in
		{ { CUP, 13, BOMB + 0.1 }, { PLANES[3], 9, LOST + 0.1 }, { v3(14.6, 0, 18.4), 5, LOST + 0.1 }, { v3(-13, 0, 5.4), 5, 17.6 } }
	do
		local q = mark(one[3] :: number)
		-- scorched: soot in the wood, no plate on it. Blackest in the middle, never quite round, and it has no edge
		local at, wide = one[1] :: Vector3, (one[2] :: number) * 1.5
		local board = Pen.sheet(q.block({ c = burnt.c, t = 1 }, v3(wide, 0.02, wide), v3(at.X, 0.15, at.Z)), Enum.NormalId.Top)
		for i = 1, 3 do -- so many steps that you see none
			local a, r = i * 2.1 + rng:NextNumber(-0.4, 0.4), rng:NextNumber(0.11, 0.17)
			Pen.soft(board, 0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r, rng:NextNumber(0.5, 0.64), rgb(20, 13, 10), 0.6, 20)
		end
		Pen.soft(board, 0.5, 0.5, 0.9, rgb(12, 8, 7), 0.3, 36, 1.4)
	end
	for i = 1, 3 do -- soot over the fireplace, wider the higher it went, no edge
		local at, size = v3(-56.7 + i * 0.03, 3 + i * 6, 1.5 + math.sin(i * 2.4) * 3), v3(0.02, 16 + i * 3, 12 + i * 5)
		Pen.soft(Pen.sheet(sp.block({ c = burnt.c, t = 1 }, size, at), Enum.NormalId.Right), 0.5, 0.5, 1, rgb(16, 14, 14), 0.45, 30, 1.4)
	end
	Props.heap(scars.model, "loop", ours, origin * cfn(3, 0.1, 19.6) * ang(0, rad(70), 0))
	local heap: { { part: BasePart, at: CFrame } } = {}
	for _, d in scars.model:GetChildren() do
		local root = if d:IsA("Model") then d.PrimaryPart else nil
		if root then
			table.insert(heap, { part = root, at = root.CFrame })
		end
	end
	local scratches, wp = Pen.group(model, "Scratches") -- on your nose and wings
	for i = 1, 12 do
		local s = i % 2 * 2 - 1
		local on = if i <= 8
			then v3(s * rng:NextNumber(1.6, 4.4), 0.62, rng:NextNumber(-1.3, 0.5))
			else v3(s * 0.98, rng:NextNumber(0.7, 1.6), rng:NextNumber(-2.4, 0))
		wp.block(
			if i % 3 == 0 then { c = rgb(168, 172, 176), m = M.Metal, r = 0.2 } else burnt,
			if i <= 8 then v3(0.12, 0.05, rng:NextNumber(0.4, 1.3)) else v3(0.05, 0.1, rng:NextNumber(0.5, 1.2)),
			cfn(on) * ang(0, rad(rng:NextNumber(-24, 24)), 0)
		)
	end

	local WEDGE = { ZERO, v3(-12, 3, -14), v3(12, 2, -16), v3(-4, 9, -30), v3(18, 8, -36) }
	-- where Hatch's plane is; after the hit it only falls
	local function flight(t: number): Vector3
		local u = math.max(math.min(t, HIT) - RUN, 0)
		local up = math.max(u - 0.7, 0)
		local p = v3(9 - 13 * u * u - 3 * u, GROUND + up * up * 9.5, 12.2 + up * up * 1.6)
		local s = math.max(t - HIT, 0)
		local gone = (1 - math.exp(-1.5 * s)) / 1.5
		return p + v3(-40 * gone, 11 * gone - 7 * s * s, 5 * gone)
	end
	local FALL = HIT + 1.05 -- and there it blows up

	local function raid(T: number)
		for i, plane in raiders do
			local o = WEDGE[i]
			local cf: CFrame? = nil
			if T >= 9.4 and T < STRAFE then
				local z = -99 + (T - BURST) * 128 + o.Z
				local near = ease(z, -80, 10)
				local x = mix(-9, -3.6, near) + o.X * mix(1, 0.7, near)
				local y = mix(24 + o.Y + 20 * (1 - ease(z, -250, -110)), 9.4 + o.Y * 0.9, near) + math.max(z - 14, 0) * 0.2
				cf = at(v3(x, y, z)) * ang(0, math.pi, 0) * ang(rad(4 - near * 8), 0, rad(math.sin(T * 3 + i) * 7 - o.X * 1.1))
			elseif T >= STRAFE and T < 14.6 and i <= 3 then
				-- straight over the table, and over your head
				local from, to = v3(34 - i * 6, 27, -60), v3(-12 + i * 7, 8.6 + i, 18)
				local dir = (to - from).Unit
				local u = (T - (12.75 + (i - 1) * 0.62)) * 84
				cf = origin
					* CFrame.lookAt(from + dir * u, from + dir * (u + 1))
					* ang(rad(math.clamp(u * 0.08 - 3, 0, 8)), 0, rad(({ -14, 20, -8 })[i]))
			elseif T >= 14.6 and T < 17.6 and i == 4 then -- he is the one who gets Hatch
				local s = math.max(T - HIT - 0.05, 0)
				local function chase(t: number): Vector3
					return flight(math.min(t, HIT) - 0.12)
						+ v3(15 - 40 * math.max(t - HIT, 0), 3.4 + 11 * s + 5 * s * s, 1 + 2 * s + 6 * s * s) -- he flies on as he came
				end
				local p, q = chase(T), chase(T + 0.05)
				cf = origin * CFrame.lookAt(p, q + v3(-0.01, 0, 0)) * ang(0, 0, rad(-6 - 40 * math.min(s, 1)))
			elseif T >= 26.9 and i <= 3 then -- after you
				cf = at(v3(66 - (T - GO) * 24 + i * 7, 17 + i * 3 - (T - GO) * 1.4, 12 + (i - 2) * 13))
					* WEST
					* ang(rad(-3), 0, rad(math.sin(T * 3 + i * 2) * 9))
			end
			if cf then
				plane.place(cf)
				plane.spin(T + i)
			else
				plane.group.show(false)
			end
		end
		for i, one in swarm do
			if T < 8.9 or T >= STRAFE then
				one.g.show(false)
			else
				local s = T - 9.4
				local spot = v3(-20, 46 - s * 4, -262 + s * 84 - 30 * math.max(T - BURST, 0)) + one.at
				one.g.place(
					at(spot)
						* ang(0, math.pi, 0)
						* ang(rad(5), 0, rad(math.sin(T * 2.2 + i * 1.7) * 9))
						* cfn(0, math.sin(T * 1.7 + i) * 1.4, 0)
				)
			end
		end
		glass(origin, if T < STRAFE then T - BURST else -1)
	end

	-- holes along the table, and what jumps out of them
	local function guns(T: number)
		local on = T > STRAFE and T < 14.3
		local k = span(T, STRAFE, 13.9)
		local goal = v3(mix(17, -9, k), 0.3, mix(-3, 9, k))
		bullets[1](origin * (goal + v3(28, 24, -58)), origin * goal, T, on)
		local chasing = T > 15 and T < HIT + 0.1
		local mark = flight(T)
		if T > GO then
			local run = v3(mix(16, -14, (T * 1.4) % 1), 0.4, 12.2 + math.sin(T * 9) * 6)
			bullets[2](origin * v3(58, 20, 18), origin * run, T, T > 27.4)
		else
			bullets[2](origin * (mark + v3(15, 3.6, 1)), origin * (mark + v3(-3, 0, 0)), T, chasing)
		end
		-- each hit is a small fountain: three of them take turns
		for i, spark in sparks do
			local s, where, up = -1, ZERO, Y :: Vector3
			if on then
				local beat = 0.36
				local n = math.floor((T - STRAFE - i * beat / 3) / beat)
				s = (T - STRAFE - i * beat / 3) - n * beat
				local when = span(T - s, STRAFE, 13.9)
				where = v3(mix(17, -9, when), 0.3, mix(-3, 9, when))
				s = if n >= 0 then s else -1
				up = Y + v3(-0.3, 0, 0.5)
			elseif T >= HIT and T < 17.6 then
				s = T - (if i == 1 then HIT elseif i == 2 then HIT + 0.16 else FALL)
				where = flight(T - math.max(s, 0))
				up = v3(-0.5, 0.5, 0.4)
			elseif T >= JAR and T < 19.4 and i == 1 then
				s, where = T - JAR, v3(-11, 0.4, 9.6)
			elseif T >= GO then
				s = T - ({ 28.2, 28.75, 29.2 })[i]
				where = ({ v3(6, 0.4, 18.4), v3(-3, 0.4, 5.4), v3(-9, 0.4, 19) })[i]
				up = Y * 1.3
			end
			spark(origin * (where :: Vector3), s, origin:VectorToWorldSpace(up), 17)
		end
		splinters[1](origin * v3(4, 0.5, 5), if on then T - 12.95 else -1, origin:VectorToWorldSpace(v3(-0.7, 1, 0.8)), 20)
		splinters[2](origin * (CUP + v3(0, 4, 0)), T - BOMB, origin:VectorToWorldSpace(v3(-0.4, 0.9, 0.7)), 26)
	end

	local FIRES: { { any } } = { -- where, since, how big
		{ CUP + v3(0, 0.4, 0), BOMB + 0.1, 3 },
		{ v3(17.4, 9, -12), 13.6, 2.4 },
		{ v3(14.6, 0.2, 18.4), LOST, 2.1 },
		{ v3(-23, 11, 5), 14.4, 2.6 },
		{ v3(-13, 0.2, 5.4), GO + 0.3, 1.8 },
	}
	local glows: { Light } = {}
	for i, spot in { v3(3, 3.4, -3.4), v3(17.4, 12, -12), v3(14.6, 3.2, 18.4), v3(-19, 9, 5) } do -- the two on the left share one
		glows[i] = Living.lamp(model, at(spot), "PointLight", { Range = 34, Brightness = 0, Color = rgb(255, 122, 48), Shadows = false })
	end
	local flash = Living.lamp(model, at(CUP), "PointLight", { Range = 56, Brightness = 0, Color = rgb(255, 150, 66), Shadows = false })
	lamps.burn = table.clone(glows)
	table.insert(lamps.burn, flash)
	local function burning(T: number)
		for i, one in FIRES do
			local where, since, big = one[1] :: Vector3, one[2] :: number, one[3] :: number
			local k = ease(T, since, since + 0.7)
			if T >= ROOK and T < STAND then -- two of them are behind him then
				where = ({ v3(-55.4, 2.4, -4), v3(-55.6, 2.4, 8.4), v3(-56, 2.4, 2), v3(-55, 2.4, 14), v3(-55, 2.4, -11) })[i]
				k, big = 1, ({ 2.6, 2.8, 2, 2.4, 2.2 })[i]
			end
			fires[i](origin * where, T, if k > 0 then big * k else 0)
			if glows[i] then
				-- one of them burns at your elbow: there it is only a glow, or your face and your white plane go white
				local near = if i == 3 and T >= STAND then 0.2 else 1
				glows[i]:SetAttribute("Now", if T >= ROOK and T < STAND then 0 else k * 1.5 * near * Fx.flicker(T, i))
			end
		end
		local hits: { { any } } = {
			{ BOMB, CUP + v3(0, 6, 0), 8, 6 },
			{ LOST, PLANES[3] + v3(0, 1.4, 0), 5.4, 6 },
			{ HIT, flight(HIT), 4, 5 },
			{ FALL, flight(FALL), 9, 6 },
			{ 28.2, v3(6, 1, 18.4), 5, 6 },
			{ 28.75, v3(-3, 1, 5.2), 5, 0 }, -- fire and smoke only: three flashes in a second would be too many for some eyes
			{ 29.2, v3(-9, 1, 19), 5, 6 },
		}
		local light, spot = 0, CUP
		for i, one in hits do
			local s = T - (one[1] :: number)
			if (i > 4) == (T >= GO) then -- the last three use the first three again
				blasts[if i > 4 then i - 4 else i](origin * (one[2] :: Vector3), s, one[3] :: number)
			end
			local bright = Fx.pulse(s, one[4] :: number)
			if bright > 0 then
				light, spot = bright, one[2]
			end
		end
		flash:SetAttribute("Now", light);
		(flash.Parent :: BasePart).CFrame = at(spot + v3(0, 3, 3))
		-- the blast threw it aside: Hatch comes down where it was
		set.groups.seat.place(origin * (if T < 14.6 then cfn(-2.4, 1.1, 4.2) else cfn(-20, 1.1, -3) * ang(0, 1, 0)))
		if T >= BOMB + 0.08 then -- the fire hides how it goes
			set.groups.tea.show(false)
		end
	end

	local function people(T: number)
		-- Maddox
		if T < UP then
			rest(T)
		elseif T < STRAFE then
			local turned = ease(T, 8.2, 8.7)
			local duck = ease(T, 11.2, 11.55)
			for i, m in { maddox, hatch } do
				local spot = if i == 1 then v3(-6.2, 0.05, 4.4) else v3(-12, 0.05, 5.6)
				local side = if i == 1 then 1 else -1
				m.pose(origin * flat(spot, v3(-9, 0, -40)) * ang(0, rad(side * 38 * (1 - turned)), 0), {
					drop = duck * 0.7,
					lean = v3(3 - duck * 34, side * -8 * (1 - turned), 0),
					head = v3(mix(-2, 12, ease(T, 8.7, 9.2)) + duck * 14, side * 20 * (1 - turned), 0),
					armL = v3(mix(6, 120, duck), 0, 10),
					armR = v3(mix(if i == 1 then 24 else 8, 120, duck), 0, 10),
					elbowL = mix(22, 80, duck),
					elbowR = mix(if i == 1 then 60 else 22, 80, duck),
					legL = v3(mix(6, 60, duck), 0, 6),
					legR = v3(mix(-6, 40, duck), 0, 6),
					kneeL = duck * 90,
					kneeR = duck * 80,
				})
			end
		elseif T < 14.6 then
			local k = (T - STRAFE) / 2.2
			local a = v3(mix(7.4, -4.2, k), 0.05, mix(2.6, 13.4, k))
			maddox.pose(origin * flat(a, a + v3(-11.6, 0, 10.8)), running(T, ease(T, 13, 13.2) * 14 * (1 - ease(T, 13.5, 13.9))))
			local b = v3(mix(-3.4, 8.4, k), 0.05, mix(3.4, 9, k))
			hatch.pose(origin * flat(b, b + v3(12, 0, 5.6)), running(T + 0.2, 6))
			if k > 0.95 then
				hatch.show(false)
			end
		elseif T >= 17.6 and T < ROOK then
			-- he turns round to you. Then the jar
			local spun = ease(T, 17.9, 18.25)
			local lens = v3(-15.4, 0, 13.4)
			local slam = ease(T, 18.32, 18.46)
			local cry = if T > 18.7 and T < 20.1 then math.sin(T * 13) * 5 else 0
			maddox.pose(origin * flat(CAUGHT, lens) * ang(0, rad(-104 * (1 - spun)), 0), {
				lean = v3(mix(-4, -13, slam) + cry * 0.4, 0, 0),
				head = v3(mix(2, 9, slam) + cry, 0, 0),
				armL = v3(mix(20, 124, slam) + cry, 0, mix(10, 18, slam)),
				armR = v3(mix(20, 134, slam) - cry * 0.4, 0, mix(10, 16, slam)),
				elbowL = mix(50, 24, slam),
				elbowR = mix(50, 22, slam),
				legL = v3(12, 0, 8),
				legR = v3(-14, 0, 8),
				kneeR = 10,
			})
		elseif T >= 14.6 then
			maddox.show(false)
		end
		-- Hatch comes down on his parachute
		if T >= 14.6 then
			if T < BAIL or T >= ROOK then
				hatch.show(false)
				chute.show(false)
			else
				local late = T >= 17.6
				local s = T - BAIL
				local p = if late
					then v3(-2.6, 0.05 + 7 * (1 - span(T, 17.6, 18)), 4.4)
					else flight(BAIL) + v3(-6 * s, 12 * s - 7 * s * s, 7 * s)
				local tumble = if late then 0 else math.max(0, 1 - s * 1.2) ^ 2
				local cf = at(p) * ang(0, rad(if late then 118 else 150), 0) * ang(tumble * 3, 0, tumble * 2)
				local kick = math.sin(T * 14)
				local hangs: Cast.Pose = {
					drop = 0,
					lean = v3(-6, 0, kick * 4),
					head = v3(-8, 14, 0),
					armL = v3(160, 0, 14),
					armR = v3(160, 0, 14),
					elbowL = 10,
					elbowR = 10,
					legL = v3(14 + kick * 26, 0, 8),
					legR = v3(14 - kick * 26, 0, 8),
					kneeL = 34,
					kneeR = 34,
				}
				local kneels: Cast.Pose = { -- on one knee, holding his arm
					drop = 0.75,
					lean = v3(-24, 0, -8),
					head = v3(4 + breath(T, 1) * 2, 18, 0),
					armL = v3(20, 0, 4),
					elbowL = 70,
					armR = v3(52, -50, 0),
					elbowR = 84,
					legL = v3(96, 0, 10),
					kneeL = 100,
					legR = v3(0, 0, 8),
					kneeR = 92,
				}
				hatch.pose(cf, Tl.pose(T, { { 17.96, hangs }, { 18.4, kneels } }, 0.44))
				local size = math.min(s / 0.35, 1)
				if s < 0.1 or T > 18.5 then
					chute.show(false)
				else
					local shut = ease(T, 17.95, 18.5)
					chute.place(cf * cfn(0, 4.2 - 6 * (1 - size) - shut * 6, shut * 6) * ang(rad(shut * 80), T * 0.3, 0))
				end
			end
		end
	end

	local function machines(T: number)
		-- Hatch's: a roll, a jump, and then he comes for it
		local plane = fleet[2]
		if T >= FALL then
			plane.group.show(false)
		else
			local p, q = flight(T), flight(T + 0.05)
			local s = T - RUN
			local rot = if s > 0 then CFrame.lookAt(ZERO, q - p) else WEST
			local hurt = math.max(T - HIT, 0)
			plane.place(
				at(p)
					* rot
					* ang(rad(if s < 0.7 then 6 else 0), 0, rad(if hurt > 0 then -hurt * 150 else (if s > 0.7 then -10 else 0)))
					* cfn(0, if s > 0 and s < 0.7 then math.sin(T * 60) * 0.05 else 0, 0)
			)
		end
		plane.spin(if T > RUN - 1.4 then T else 0)
		wrecks[1](at(flight(FALL)) * WEST, v3(-14, -4, 4), T - FALL)
		smoke(function(t: number): Vector3
			return origin * flight(t)
		end, T, HIT, FALL, 2.6)
		-- Maddox' never leaves the ground
		if T >= LOST or (T >= 9.4 and T < STRAFE) then -- it would stand before the window
			fleet[3].group.show(false)
		else
			fleet[3].place(at(PLANES[3]) * WEST * ang(rad(6), 0, 0))
		end
		fleet[3].spin(0)
		wrecks[2](at(PLANES[3]) * WEST, v3(16, 14, -18), T - LOST) -- away from him: he runs past in front of it
		-- the jar
		local drop = ease(T, JAR - 0.4, JAR) ^ 2
		if T < JAR - 0.5 or T >= ROOK then
			jar.show(false)
		else
			local ring = math.exp(-(T - JAR) * 7) * math.sin((T - JAR) * 40)
			jar.place(
				at(v3(-4.9, 46 * (1 - drop) + 0.05 + math.abs(if T > JAR then ring * 0.3 else 0), 7.8))
					* ang(0, 0, rad(if T > JAR then ring * 3 else 0))
			)
		end
		-- yours
		local mine = waits
		local s = math.max(T - GO, 0)
		local up = math.max(s - 2.5, 0)
		local shiver = if T > SEATED and s < 2.2 then math.sin(T * 63) * 0.05 else 0
		mine.place(
			at(PLANES[1] + v3(-2.6 * s - 3.1 * s * s, up * up * 1.4, 0))
				* WEST
				* ang(rad(6 * (1 - math.min(s * 1.2, 1)) + up * 4), 0, rad(math.sin(T * 5) * s * 0.8))
				* cfn(0, shiver, 0)
		)
		if T < SEATED then
			pilot.show(false)
		else
			local cf = mine.group.cf
			local how: Cast.Pose = {
				lean = v3(-8 - math.min(s, 1) * 6, 0, 0),
				head = v3(6, mix(30, 0, ease(T, 26.1, 26.5)), 0),
				armL = v3(60, 0, 4),
				elbowL = 30,
				armR = v3(60, 0, 4),
				elbowR = 30,
				legL = v3(100, 0, 0),
				legR = v3(100, 0, 0),
			}
			pilot.helmet(2)
			pilot.pose(cf, how)
			pilot.pose(cf * cfn(SEAT - cf:PointToObjectSpace(pilot.head().Position)), how)
		end
		scratches.place(mine.group.cf)
		mine.spin(if T < SEATED then 0 else T * ease(T, SEATED, SEATED + 0.8))
	end

	local CHAIR = cfn(19.2, 0, -2.2) * ang(0, rad(38), 0)
	local function yourself(T: number)
		if T < 9.4 then -- feet up, eyes shut
			local alert = ease(T, 6.5, 7)
			you.helmet(0)
			you.pose(origin * CHAIR * cfn(0, 1.5 - HIP + 0.36, 0.1), {
				lean = v3(mix(38, 14, alert), 0, 0),
				head = v3(mix(-20, -6, alert) + breath(T, 0) * 1.5, mix(10, 24, alert), 0),
				legL = v3(96, 0, 6),
				legR = v3(108, 0, 2),
				kneeL = 40,
				kneeR = 34,
				armL = v3(mix(20, 52, alert), 0, 14),
				armR = v3(mix(30, 48, alert), 0, 12),
				elbowL = 60,
				elbowR = 72,
			})
		elseif T >= STAND and T < SEATED then
			you.helmet(1 + ease(T, 24.95, 25.15))
			local cf = origin * cfn(16.4, 0.1, 12.2) * ang(0, rad(76), 0)
			local rise = ease(T, 23.5, 24.3)
			local reach = ease(T, 24.5, 24.85) * (1 - ease(T, 25.2, 25.5))
			local how: Cast.Pose = {
				lean = v3(mix(-12, -2, rise), 0, 0),
				head = v3(mix(-26, 4, rise), mix(-10, 0, rise), 0), -- he looks up, and then at us
				armL = v3(-6, 0, 12),
				armR = v3(-6, 0, 12),
				legL = v3(3, 0, 10),
				legR = v3(-3, 0, 10),
				swing = 1.1,
			}
			you.pose(cf, how)
			if reach > 0 then
				how.grabL, how.grabR, how.reach = you.strap(-1), you.strap(1), reach
				you.pose(cf, how)
			end
		else
			you.show(false)
		end
		local spots = { { flat(v3(24.4, 2.2, -1.4), v3(16, 0, -9)), 0.4 }, { cfn(24.6, 0, -8) * ang(0, rad(110), 0), 1.9 } }
		for i, mate in mates do
			if T >= 9.4 then
				mate.show(false)
			elseif i == 1 then
				mate.pose(
					origin * (spots[1][1] :: CFrame) * cfn(0, 0.34 * S - HIP, 0),
					with(SIT, { lean = v3(6 + breath(T, 3), 0, 0), armL = v3(-18, 0, 20), armR = v3(-18, 0, 20), elbowL = 6, elbowR = 6 })
				)
			else
				mate.pose(origin * (spots[2][1] :: CFrame), {
					lean = v3(-4, 0, 0),
					head = v3(-6, breath(T, 5) * 8, 0),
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

	-- on the mantelpiece, with the fire behind him: only a shape. Then he lifts his head
	local function general(T: number)
		if T < ROOK or T >= STAND then
			rook.show(false)
			return
		end
		local up = ease(T, 20.9, SPEAKS)
		rook.talk(if T > SPEAKS + 0.1 and T < 23 then math.max(0, math.sin((T - SPEAKS) * 13)) * 0.12 else 0)
		rook.pose(origin * flat(v3(-51, 2.4, 2.4), v3(-38, 0, 0)), {
			lean = v3(2, mix(-16, -2, up), 0),
			head = v3(mix(-24, 0, up), mix(-14, 0, up), 0),
			armL = v3(-20, 122, 14), -- his hands behind his back
			armR = v3(-20, 122, 14),
			elbowL = 70,
			elbowR = 70,
			legL = v3(2, 0, 6),
			legR = v3(-2, 0, 6),
		})
	end

	local function lit(
		name: string,
		from: Vector3,
		to: Vector3,
		bright: number,
		wide: number,
		color: Color3,
		on: number,
		off: number,
		range: number?
	): (number) -> ()
		local one = Living.lamp(
			model,
			origin * CFrame.lookAt(from, to),
			"SpotLight",
			{ Range = range or 24, Brightness = 0, Angle = wide, Color = color, Shadows = false }
		)
		lamps[name] = lamps[name] or {}
		table.insert(lamps[name], one)
		return function(T: number)
			one:SetAttribute("Now", if T >= on and T < off then bright * ease(T, on - 0.01, on + 0.02) else 0)
		end
	end
	local WARM, EDGE, FIRE, TEAL = rgb(255, 214, 172), rgb(255, 236, 214), rgb(255, 134, 62), rgb(150, 214, 236)
	local chair, stand = v3(19.4, 4, -1.8), v3(16.4, 4.3, 12.2)
	local own = {
		lit("face", v3(11.6, 7.4, -9), chair, 0.6, 34, WARM, 3.3, 6),
		lit("face", v3(25.4, 10, 5), chair, 1.1, 40, EDGE, 3.3, 6),
		lit("face", v3(-13, 9, -12), v3(-9, 4, 5), 0.9, 44, TEAL, UP, 9.4, 32), -- the cold from the window
		lit("face", v3(1, 7, 10), v3(-9, 4, 5), 1.6, 40, FIRE, UP, 9.4), -- the last lamp in the room
		lit("face", v3(6, 10, 0), v3(-4, 4, 9), 2.2, 60, FIRE, 17.6, ROOK, 32),
		lit("face", v3(-20, 7, 17), CAUGHT + v3(0, 4, 0), 0.7, 40, TEAL, 17.6, ROOK, 32),
		lit("face", v3(9, 6, 5), stand, 0.6, 40, TEAL, STAND, SEATED),
		lit("face", v3(20, 7, 23), stand, 0.5, 60, FIRE, STAND, SEATED),
		lit("face", v3(21, 6, 23), v3(19, 4, 12), 0.3, 60, FIRE, SEATED, 30, 40),
		lit("face", v3(24, 11, 7), stand, 0.4, 50, FIRE, STAND, SEATED),
		lit("face", v3(4, 7, 2), v3(19, 4, 12), 0.8, 50, TEAL, SEATED, 30, 40),
		lit("rook", v3(-53.6, 4, 2.4), v3(-58, 11, 2.4), 7, 150, rgb(255, 104, 34), ROOK, STAND, 30), -- the wall behind him
	}
	local his = Living.lamp(
		model,
		origin * CFrame.lookAt(v3(-41, 3.6, 6), v3(-51, 9.4, 2.4)),
		"SpotLight",
		{ Range = 22, Brightness = 0, Angle = 40, Color = rgb(255, 176, 120), Shadows = false }
	)
	table.insert(lamps.rook, his)

	local rings = { time = 1.7 }
	local tea = { time = 1.6 }
	local cross = { cross = { 7.2, 7.8 }, dark = 0 }
	local function draw(T: number)
		for _, one in own do
			one(T)
		end
		his:SetAttribute("Now", ease(T, SPEAKS - 0.5, SPEAKS + 0.1) * (if T < STAND then 0.95 else 0))
		-- at most ten at once, and one that throws shadows
		local hearth = T >= ROOK and T < STAND
		Living.only(lamps.fire, T < UP or hearth)
		lamps.fire[1].Shadows = hearth
		Living.only(lamps.key, not hearth)
		Living.only(lamps.dial, T < STRAFE)
		local gloom = ease(T, 6.4, DARK)
		cross.dark = gloom * 0.94
		acts.dark(gloom + ease(T, 12.1, 12.6), nil, T)
		acts.curtains(T - BURST, if T >= UP then 32 else nil, T)
		acts.rings(T - 6.1, rings, T)
		acts.spoon(T - BOMB, nil, T)
		acts.geyser(T - BOMB, nil, T)
		acts.radio(T - 6.2, tea, T)
		acts.sunlight(T, cross, T)
		raid(T)
		guns(T)
		local after = T >= LOST + 0.2
		scars.place(if T >= 17.6 then origin else origin * cfn(0, -900, 0))
		for _, one in marks do
			one.g.place(if T >= one.at then origin else origin * cfn(0, -900, 0))
		end
		for _, one in heap do
			one.part.CFrame = if after then one.at else one.at + v3(0, -900, 0)
		end
		if T < UP then
			dust(origin * v3(8, 7, 4), T, 0.7)
			ash(origin * ZERO, T, 0)
		else
			dust(origin * ZERO, T, 0)
			local near = if T < 12.4
				then v3(-8, 5, 6)
				elseif T < 14.6 then v3(-6, 5, 12)
				elseif T < 17.6 then v3(-12, 8, 20)
				elseif T < ROOK then v3(-11, 5, 11)
				elseif T < STAND then v3(-46, 9, 1.6)
				elseif T < GO then v3(14, 5, 11)
				else v3(-14, 6, 12)
			ash(origin * near, T, ease(T, 10.6, 11.4))
		end
		burning(T)
		people(T)
		machines(T)
		yourself(T)
		general(T)
	end
	local function thing(g: Pen.Group, size: number): () -> (CFrame, number)
		return function()
			return g.cf, size
		end
	end
	return {
		draw = draw,
		lamps = lamps,
		hide = set.hide,
		who = {
			you = mini(you),
			maddox = mini(maddox),
			hatch = mini(hatch),
			rook = mini(rook),
			raider = thing(raiders[1].group, 6),
			ally = function(): (CFrame, number) -- the plane, then who sat in it
				if fleet[2].group.cf.Position.Y < origin.Y - 500 then
					return hatch.head(), 6
				end
				return fleet[2].group.cf, 6
			end,
			plane = function(): (CFrame, number)
				return waits.group.cf, 6
			end,
			cup = function(): (CFrame, number)
				return at(CUP + v3(0, 6, 0)), 8
			end,
			tea = function(): (CFrame, number)
				return at(CUP + v3(0, 5.4, 0)), 6
			end,
		},
	}
end

function Opening.build(parent: Instance, origin: CFrame, real: boolean, crew: { number }): Scene
	return build(parent, origin, real, crew, false)
end
-- The table and the two pilots, without you and your friends: for the ending
function Opening.table(parent: Instance, origin: CFrame, real: boolean, crew: { number }): Scene
	return build(parent, origin, real, crew, true)
end

return Opening
