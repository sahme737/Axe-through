--!strict
-- What the operation uses (Layout.Op): alarm boxes, the Golden Egg's glass, the crane, Rexy's rope, the pillar.
local Layout = require(game:GetService("ReplicatedStorage").Shared.Maps.Museum)
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Bits = require(script.Parent.Bits)
type Kit = Kit.Kit

local v3 = Vector3.new
local rgb = Color3.fromRGB
local L, P = Kit.L, Bits.P
local FLAT, QUIET = Bits.FLAT, Bits.QUIET
local flat = Bits.flat
local Op = Layout.Op

local Operation = {}

local function main(k: Kit, part: BasePart)
	(k.parent :: Model).PrimaryPart = part
end

-- A real alarm: red enamel box, brass gongs, and a glass dome with a lamp in a cage. Middle = the pen.
local function alarm(root: Kit, n: number, at: Vector3, yaw: number)
	-- what holds it up does not go with it
	local mount = root:group("AlarmMount" .. n, at)
	if n == 1 then -- iron arm from the wall, over the mammoth's shoulder
		mount:box(v3(1, 9, 5), v3(-16.6, -6, 0), P.iron, FLAT)
		mount:bar(v3(-16.4, -6, 0), v3(3, -6, 0), 1.6, 1.4, P.iron, FLAT)
		mount:rod(v3(-16.4, -14, 0), v3(-6, -6.4, 0), 0.5, P.iron, FLAT)
	elseif n == 3 then -- pipe from the ceiling
		mount:rod(v3(0, 6, 0), v3(0, 40, 0), 0.6, P.iron, FLAT)
		mount:rod(v3(0, 39, 0), v3(0, 40, 0), 2.4, P.iron, FLAT)
		mount:hoop(CFrame.Angles(0, yaw, 0), 6.8, 0.7, 14, P.iron, FLAT)
	end
	local k = root:group("Alarm" .. n, CFrame.new(at) * CFrame.Angles(0, yaw, 0))
	local red, deep = flat(176, 28, 30, 0.12), flat(112, 20, 24, 0.08)
	main(k, k:box(v3(9, 9, 6), v3(0, -0.6, 0), red, FLAT))
	k:box(v3(9.8, 0.8, 6.8), v3(0, -4.9, 0), deep, FLAT)
	k:box(v3(9.8, 0.8, 6.8), v3(0, 3.7, 0), deep, FLAT)
	for _, s in { -1, 1 } do
		local f = k:at(CFrame.new(0, -0.6, s * 3) * CFrame.Angles(0, if s == 1 then 0 else math.pi, 0))
		for _, x in { -3.9, 3.9 } do
			for _, y in { -3.4, 3.4 } do
				f:rod(v3(x, y, 0), v3(x, y, 0.3), 0.3, P.iron, FLAT)
			end
		end
		f:rod(v3(0, 0.6, 0), v3(0, 0.6, 0.9), 3.3, P.brass, FLAT) -- gong
		f:rod(v3(0, 0.6, 0.9), v3(0, 0.6, 1.3), 2.6, P.brass, FLAT)
		f:rod(v3(0, 0.6, 1.3), v3(0, 0.6, 1.7), 0.7, P.iron, FLAT)
		Bits.sign(f, v3(0, -3.3, 0.1), 5.6, 1.1, "ALARM", red, rgb(238, 230, 212), Enum.Font.GothamBold)
	end
	k:cyl(v3(0, 4.1, 0), 2.9, 0.8, P.iron, FLAT)
	k:egg(v3(3.6, 5.4, 3.6), v3(0, 6.2, 0), { c = rgb(255, 70, 52), m = Enum.Material.Neon }, { name = "Lamp", shadow = false })
	k:egg(v3(5, 7, 5), v3(0, 6, 0), { c = rgb(255, 120, 104), m = Enum.Material.Glass, t = 0.6, r = 0.1 }, FLAT)
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.78
		local o = v3(math.cos(a), 0, math.sin(a))
		k:rod(o * 2.9 + v3(0, 4.6, 0), o * 2.7 + v3(0, 8, 0), 0.18, P.iron, FLAT)
		k:rod(o * 2.7 + v3(0, 8, 0), v3(0, 10, 0), 0.18, P.iron, FLAT)
	end
	k:hoop(CFrame.new(0, 7, 0) * CFrame.Angles(math.pi / 2, 0, 0), 2.9, 0.3, 10, P.iron, FLAT)
	local mesh = k:sculpt("mission", "alarm", nil, { keep = { "Lamp" } })
	if mesh then
		main(k, mesh)
	end
end

local function egg(root: Kit)
	local at = Op.egg[1]
	-- the stand stays, its glass goes up. Thin and low: planes come from every side
	local s = root:group("EggStand", v3(at.X, 0, at.Z))
	s:cyl(v3(0, 0, 0), 9, 1.4, P.stoneDark, QUIET)
	s:cyl(v3(0, 1.4, 0), 7.4, 1.2, P.stoneLight, FLAT)
	s:cyl(v3(0, 2.6, 0), 4.6, 14, P.marbleGreen, QUIET)
	s:cyl(v3(0, 4, 0), 5.3, 1, P.brass, FLAT)
	s:cyl(v3(0, 16.6, 0), 6.4, 1.4, P.brass, FLAT)
	s:cyl(v3(0, 18, 0), 3, 6.6, P.brass, FLAT)
	s:cyl(v3(0, 24.6, 0), 5, 1, P.brass, FLAT)
	s:egg(v3(10, 3.6, 10), v3(0, 26, 0), P.rope) -- cushion
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.78
		s:ball(v3(math.cos(a) * 5, 26, math.sin(a) * 5), 0.8, P.brass)
	end
	for i = 0, 7 do -- fluted shaft
		local a = i * math.pi / 4
		s:rod(v3(math.cos(a) * 4.6, 5, math.sin(a) * 4.6), v3(math.cos(a) * 4.6, 16.6, math.sin(a) * 4.6), 0.6, P.marbleGreen, FLAT)
	end
	for _, d in { 0, math.pi } do
		Bits.board(s, CFrame.Angles(0, d, 0) * CFrame.new(0, 11, 5.5), 7.6, 3, "THE GOLDEN EGG\nDO NOT TOUCH")
	end
	local shine = s:box(v3(0.4, 0.4, 0.4), v3(0, 47, 0), Bits.CLEAR, { shadow = false, name = "EggLight" })
	s:lamp(shine, 36, 2.6, rgb(255, 206, 128)) -- no shadows: Rexy walks past, all six sides would be drawn anew

	local g = root:group("EggGlass", at)
	local glass: Bits.Look = { c = P.glass.c, m = P.glass.m, t = 0.82 }
	main(g, g:cyl(v3(0, -7, 0), 8, 16, glass, FLAT))
	g:egg(v3(16, 9, 16), v3(0, 9, 0), glass, FLAT)
	g:cyl(v3(0, -7.6, 0), 8.4, 1, P.brass, FLAT)
	g:ball(v3(0, 14, 0), 1.2, P.brass, FLAT)
end

-- The museum's own lifting crane, riveted iron, on the balcony's corner; the crate hangs at Op.crane.
local function crane(root: Kit)
	local at = Op.crane[1]
	local foot = v3(148, 60, -112)
	local k = root:group("Crane")
	local paint = P.iron
	k:box(v3(13, 3, 13), foot + v3(0, 1.5, 0), P.stoneDark, QUIET)
	main(k, k:cyl(foot + v3(0, 3, 0), 3.4, 3, P.brass, FLAT))
	for _, x in { -2.2, 2.2 } do
		for _, z in { -2.2, 2.2 } do
			k:rod(foot + v3(x, 4, z), foot + v3(x, 48, z), 0.5, paint, FLAT)
		end
	end
	k:box(v3(3, 46, 3), foot + v3(0, 27, 0), Bits.CLEAR, QUIET)
	for i = 0, 5 do
		local y = 6 + i * 7
		k:rod(foot + v3(-2.2, y, 2.2), foot + v3(2.2, y + 7, 2.2), 0.35, paint, FLAT)
		k:rod(foot + v3(2.2, y, -2.2), foot + v3(-2.2, y + 7, -2.2), 0.35, paint, FLAT)
		k:rod(foot + v3(-2.2, y, -2.2), foot + v3(-2.2, y + 7, 2.2), 0.35, paint, FLAT)
	end
	-- arm
	local top = foot + v3(0, 49, 0)
	local d = v3(at.X - foot.X, 0, at.Z - foot.Z).Unit
	local tip = v3(at.X, top.Y, at.Z) + d * 6
	local back = top - d * 14
	for _, o in { v3(0, 0, 0), v3(0, 4, 0) } do
		k:bar(back + o, tip + o * 0.4, 1.4, 0.9, paint, FLAT)
	end
	for i = 0, 7 do
		local a, b = back:Lerp(tip, i / 8), back:Lerp(tip, (i + 1) / 8)
		local lift = 4 * (1 - 0.6 * (i + 1) / 8)
		k:rod(if i % 2 == 0 then a else a + v3(0, lift, 0), if i % 2 == 0 then b + v3(0, lift, 0) else b, 0.3, paint, FLAT)
	end
	k:box(v3(6, 6, 6), CFrame.new(back) * CFrame.Angles(0, math.atan2(d.X, d.Z), 0), P.stoneDark, FLAT)
	k:box(v3(6.4, 7, 6.4), CFrame.new(top + v3(0, 1, 0)) * CFrame.Angles(0, math.atan2(d.X, d.Z), 0), P.marbleGreen, FLAT)
	k:box(
		v3(6.6, 3, 4),
		CFrame.new(top + v3(0, 2.2, 0)) * CFrame.Angles(0, math.atan2(d.X, d.Z), 0) * CFrame.new(0, 0, 1.4),
		L.glassJar,
		FLAT
	)
	-- rope, hook and basket; the part Hook lifts, everything named Basket goes with it
	local hook = k:cyl(v3(at.X, at.Y + 14, at.Z), 1.4, 2.4, P.brass, { name = "Hook", shadow = false })
	hook:SetAttribute("Lifts", true)
	k:rod(v3(at.X, at.Y + 16, at.Z), v3(at.X, top.Y, at.Z), 0.35, L.steel, FLAT)
	local mesh = k:sculpt("mission", "crane", nil, { keep = { "Hook" } })
	if mesh then
		main(k, mesh)
	end
	local b = k:group("Basket", at)
	-- an open packing crate full of wood wool
	for _, x in { -1, 1 } do
		for i = 0, 2 do
			b:box(v3(0.6, 2, 14), v3(x * 7, -7 + i * 2.4, 0), Kit.shade(L.oak, 0.9 + i * 0.07), FLAT)
			b:box(v3(14, 2, 0.6), v3(0, -7 + i * 2.4, x * 7), Kit.shade(L.oak, 1.04 - i * 0.07), FLAT)
		end
		for _, z in { -1, 1 } do
			b:box(v3(1.6, 7.6, 1.6), v3(x * 7, -4.6, z * 7), P.iron, FLAT)
			b:rod(v3(x * 7, -1, z * 7), v3(0, 14, 0), 0.22, L.steel, FLAT)
		end
	end
	b:box(v3(14, 0.8, 14), v3(0, -8.2, 0), L.oakDark, FLAT)
	local rng = b.rng
	b:egg(v3(13, 4, 13), v3(0, -5.6, 0), flat(168, 142, 92))
	for i = 1, 26 do
		local a, r = i * 2.4, 1.2 * math.sqrt(i)
		local p = v3(math.cos(a) * r, -3.9 - r * 0.12, math.sin(a) * r)
		b:rod(
			p,
			p + v3(rng:NextNumber(-3, 3), rng:NextNumber(0, 1.2), rng:NextNumber(-3, 3)),
			0.16,
			flat(190 - i % 3 * 16, 162 - i % 3 * 14, 106),
			FLAT
		)
	end
	b:sculpt("mission", "basket")
	local glow = k:box(v3(0.4, 0.4, 0.4), at + v3(0, 5, 0), Bits.CLEAR, FLAT)
	k:lamp(glow, 32, 1.8, rgb(255, 224, 150))
end

local function stand(root: Kit)
	local k = root:group("RexyStand")
	local points = {}
	for i = 0, 9 do
		local a = i * 2 * math.pi / 10 + 0.31
		table.insert(points, v3(math.cos(a) * 40, 0.3, math.sin(a) * 24 - 2))
	end
	main(k, k:cyl(v3(0, 0.3, 0), 1, 0.2, P.brass, FLAT))
	Bits.ropes(k, points, true)
	Bits.plaque(k, CFrame.new(-22, 0.3, 26) * CFrame.Angles(0, -0.2, 0), 13, "TYRANNOSAURUS REX\n66 MILLION YEARS. SLEEPS LIGHTLY")
end

-- Rexy sits at Op.sit with his back to the gallery and wags: the tail is 43 studs long and swings about 12 to the side here
-- (client/OpModels). Only the foot is solid. Nothing leans on it.
local function pillar(root: Kit)
	local k = root:group("TailPillar", v3(14, 0, 102))
	main(k, k:cyl(v3(0, 0, 0), 3.4, 2, P.stoneDark, QUIET))
	k:cyl(v3(0, 2, 0), 2.9, 1.2, P.stoneLight, FLAT)
	for i = 0, 3 do
		k:cyl(v3(0, 3.2 + i * 6, 0), 2.3, 6, P.marble, FLAT)
	end
	k:cyl(v3(0, 27.2, 0), 3.2, 1.6, P.stoneLight, FLAT)
	for i = 0, 7 do
		local a = i * math.pi / 4
		k:rod(v3(math.cos(a) * 2.3, 3.4, math.sin(a) * 2.3), v3(math.cos(a) * 2.3, 27, math.sin(a) * 2.3), 0.3, P.stoneLight, FLAT)
	end
	-- a Greek vase, black on clay; the best piece in the house
	local black, clay = flat(34, 30, 30, 0.12), flat(158, 86, 50, 0.08)
	local y = 28.8
	for i, q in
		{
			{ 1.5, 0.5 },
			{ 1, 0.7 },
			{ 1.7, 0.7 },
			{ 2.5, 0.8 },
			{ 3, 0.9 },
			{ 3.15, 1.2 },
			{ 2.9, 0.8 },
			{ 2.2, 0.6 },
			{ 1.2, 1.6 },
			{ 1.9, 0.5 },
		}
	do
		k:cyl(v3(0, y, 0), q[1], q[2], if i == 6 or i == 3 then clay else black, FLAT)
		y += q[2]
	end
	for _, s in { -1, 1 } do
		k:hoop(CFrame.new(s * 1.5, 35.4, 0), 1.7, 0.4, 7, black, FLAT, if s == 1 then -170 else -10, if s == 1 then 10 else 170)
	end
end

function Operation.build(k: Kit)
	for i, at in Op.alarms do
		alarm(k, i, at, ({ 0.6, 0, 0.8, 0 })[i])
	end
	egg(k)
	crane(k)
	stand(k)
	pillar(k)
end

return Operation
