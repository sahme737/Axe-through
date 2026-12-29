--!strict
-- What hangs from the hall's ceiling: a blue whale's skeleton to fly through and two pteranodons.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Bits = require(script.Parent.Bits)
type Kit = Kit.Kit

local v3 = Vector3.new
local rad = math.rad
local L, P = Kit.L, Bits.P
local FLAT = Bits.FLAT
local flat = Bits.flat

local Hanging = {}

-- Blue whale, 146 studs from chin to tail: a quarter of it is skull. Fly in between the jaws, through the ribs, out under the tail.
local function whale(root: Kit)
	local d = v3(0.54, 0, -0.84).Unit
	-- local z = towards the mouth, x to the whale's left
	local k = root:group("Whale", CFrame.fromMatrix(v3(67.6, 97, 46.9), Vector3.new(0, 1, 0):Cross(-d), Vector3.yAxis, -d))
	local b, dark, stone = P.boneSmooth, P.boneDark, P.bone -- rods and balls take the stone, egg shapes cannot
	-- a chain of round bones, each joint filled
	local function chain(list: { Vector3 }, r0: number, r1: number, look: Bits.Look)
		local n = #list - 1
		for i = 1, n do
			local r = r0 + (r1 - r0) * (i - 0.5) / n
			k:rod(list[i], list[i + 1], r, look, FLAT)
			if i < n then
				k:ball(list[i + 1], r * 0.98, look, FLAT)
			end
		end
	end
	-- skull: brain case, the long flat beak in three beams, and the two great bows of the lower jaw
	k:egg(v3(26, 13, 17), v3(0, 15, -10), b)
	k:egg(v3(16, 9, 12), v3(0, 19, -13), dark, FLAT)
	k:egg(v3(9, 5, 14), v3(0, 20.6, -4), b, FLAT)
	for _, s in { -1, 1 } do
		k:egg(v3(9, 8, 10), CFrame.new(s * 14.6, 12.4, -8) * CFrame.Angles(0, s * 0.3, 0), b)
		k:egg(v3(6, 5, 6), v3(s * 15.6, 11, -2.6), dark, FLAT) -- the socket: far back and low
		chain({ v3(s * 12, 15, -4), v3(s * 12.4, 17, 8), v3(s * 9.6, 17.4, 22), v3(s * 5.4, 15, 36), v3(s * 1.4, 11, 47) }, 2.6, 1.2, stone)
		chain({ v3(s * 4, 18.4, -4), v3(s * 3.6, 20, 10), v3(s * 3, 19, 26), v3(s * 1.4, 14, 42) }, 2, 1, stone)
		chain({
			v3(s * 15, 6, -10),
			v3(s * 19, 0, 0),
			v3(s * 20.4, -6, 11),
			v3(s * 18.4, -10.6, 23),
			v3(s * 13, -13.4, 35),
			v3(s * 5.4, -14.4, 44),
			v3(s * 0.6, -14.4, 47),
		}, 2.7, 1.5, b)
		k:egg(v3(3, 7, 6), v3(s * 18.4, 4.6, -3), b, FLAT)
		for i = 0, 11 do -- what is left of the baleen
			k:box(
				v3(0.35, 7.4 - math.abs(i - 4) * 0.5, 1.3),
				CFrame.new(s * (11.6 - i * 0.62), 11.4 - math.max(0, i - 6) * 0.6, 2 + i * 2.9) * CFrame.Angles(0, 0, s * 0.16),
				flat(86, 78, 72),
				FLAT
			)
		end
	end
	for i = 0, 4 do
		k:box(v3(17 - i * 2.6, 1, 5), v3(0, 17.6 - i * 0.5, 4 + i * 7.6), dark, FLAT) -- palate
	end
	-- back bone, 34 of them, with their blades and wings
	local function back(z: number): Vector3
		local t = (-z - 17) / 129
		return v3(0, 14 + 2.6 * math.sin(t * math.pi) - 5 * t ^ 3, z)
	end
	local z = -17
	for i = 0, 33 do
		local t = i / 33
		local r = 2.5 * (1 - t ^ 1.6 * 0.72)
		local long = 4.6 - t * 1.7
		local a, c = back(z), back(z - long * 0.74)
		k:rod(a, c, r, stone, FLAT)
		k:rod(c, back(z - long), r * 0.66, dark, FLAT)
		if i < 31 then
			local mid = (a + c) / 2
			local tall = if i < 4 then 3 else 6.4 * (1 - t * 0.8)
			k:box(v3(0.7, tall, long * 0.5), CFrame.new(mid + v3(0, r + tall * 0.42, -0.6)) * CFrame.Angles(-0.28, 0, 0), b, FLAT)
			if i > 1 and i < 25 then
				local wide = if i < 15 then 5 else 7 * (1 - t * 0.7)
				k:box(v3(wide * 2, 0.7, long * 0.44), mid, b, FLAT)
			end
			if i >= 19 then
				k:box(v3(0.6, 3.4 * (1.2 - t), 1.4), mid - v3(0, r + 1.2, 0), dark, FLAT)
			end
		end
		z -= long
	end
	-- ribs: fifteen pairs, thin and deep, open below. The middle of the ring stays free
	for i = 0, 14 do
		local rz = -23 - i * 3.9
		local deep = math.sin((i + 2.4) / 18 * math.pi) ^ 0.6
		local top = back(rz)
		for _, s in { -1, 1 } do
			local q = {
				top + v3(s * 2, 0.4, 0),
				v3(s * 10.6 * deep, top.Y - 0.6, rz - 0.6),
				v3(s * 17 * deep, 14 - 9 * deep, rz - 1.8),
				v3(s * 18 * deep, 14 - 19 * deep, rz - 3.4),
				v3(s * 13.4 * deep, 14 - 28 * deep, rz - 5),
			}
			chain(q, 0.95, 0.5, stone)
		end
	end
	for _, s in { -1, 1 } do
		-- shoulder blade, arm and four fingers, held like oars
		k:egg(v3(2, 12, 15), CFrame.new(s * 16.6, 3, -25) * CFrame.Angles(0.2, 0, s * 0.35), b, FLAT)
		local elbow, wrist = v3(s * 24, -8, -30), v3(s * 30, -12.6, -36)
		chain({ v3(s * 18, -3, -25), elbow }, 2.4, 2.4, stone)
		k:rod(elbow + v3(0, 0, 1.4), wrist + v3(0, 0, 1.2), 1.1, b, FLAT)
		k:rod(elbow - v3(0, 0, 1.4), wrist - v3(0, 0, 1.6), 0.9, stone, FLAT)
		k:egg(v3(4, 2, 5), CFrame.new(wrist) * CFrame.Angles(0, 0, s * -0.6), dark, FLAT)
		for f = 0, 3 do
			local last = wrist + v3(0, 0, 1.8 - f * 1.2)
			for j = 1, 4 - f // 3 do
				local p = last + v3(s * (3.1 - f * 0.35), -1.7, -2.2 - f * 0.8)
				k:rod(last:Lerp(p, 0.08), last:Lerp(p, 0.86), 0.8 - j * 0.1, if j % 2 == 0 then stone else b, FLAT)
				last = p
			end
		end
	end
	-- the steel that carries it all
	for _, zed in { 30, -14, -52, -92, -130 } do
		local p = if zed > 0 then v3(0, 18, zed) elseif zed == -14 then v3(0, 22, zed) else back(zed) + v3(0, 5, 0)
		for _, x in { -5, 5 } do
			k:rod(p, v3(x, 30.4, zed), 0.18, P.iron, FLAT)
		end
	end
	Bits.spot(root, v3(108, 74, 72), v3(76, 98, 34), 3.6, 74)
	Bits.spot(root, v3(84, 66, -30), v3(108, 100, -12), 3.2, 80, Color3.fromRGB(196, 212, 255))
end

-- A pteranodon of bones, wings out. s = size, one unit of wing = 30 studs each side.
local function bird(root: Kit, name: string, at: CFrame, s: number)
	local k = root:group(name, at) -- local z = nose
	local b = P.boneSmooth
	k:rod(v3(0, 0, -8) * s, v3(0, 1, 8) * s, 1 * s, P.boneDark, FLAT)
	for i = -3, 4 do
		k:egg(v3(2.8, 2.8, 1.6) * s, v3(0, 0.6, i * 2.2) * s, b, FLAT)
	end
	for i = 0, 3 do
		k:hoop(CFrame.new(v3(0, -2.6, -3 + i * 2.6) * s), 3.2 * s, 0.6 * s, 8, b, FLAT, 20, 340)
	end
	for _, d in { -1, 1 } do
		local shoulder, elbow, wrist, tip = v3(d * 1.6, 0.6, 5) * s, v3(d * 11, 4, 8) * s, v3(d * 19, 3, 12) * s, v3(d * 38, 5, -5) * s
		Bits.bone(k, shoulder, elbow, 0.9 * s, b, FLAT)
		Bits.bone(k, elbow, wrist, 0.75 * s, b, FLAT)
		k:rod(wrist, wrist:Lerp(tip, 0.5) + v3(0, 1.4, 0) * s, 0.6 * s, b, FLAT)
		k:rod(wrist:Lerp(tip, 0.5) + v3(0, 1.4, 0) * s, tip, 0.42 * s, b, FLAT)
		for i = 0, 2 do
			k:rod(wrist, wrist + v3(d * (0.4 + i), -2.4, 1.6 - i) * s, 0.25 * s, b, FLAT)
		end
		Bits.bone(k, v3(d * 1.4, 0, -7) * s, v3(d * 3, -2, -15) * s, 0.5 * s, b, FLAT)
	end
	k:rod(v3(0, 1, 8) * s, v3(0, 5, 13) * s, 0.9 * s, b, FLAT)
	k:egg(v3(4, 4.4, 6) * s, v3(0, 5.6, 14.6) * s, b)
	k:wedge(v3(2.4, 2, 13) * s, CFrame.new(v3(0, 5.4, 23) * s) * CFrame.Angles(0, math.pi, 0), b, FLAT)
	k:wedge(v3(2, 1.4, 11) * s, CFrame.new(v3(0, 3.4, 21.6) * s) * CFrame.Angles(0.12, math.pi, math.pi), P.boneDark, FLAT)
	k:wedge(v3(1, 3.4, 11) * s, CFrame.new(v3(0, 8, 8) * s) * CFrame.Angles(0.5, math.pi, 0), P.boneDark, FLAT)
	for _, d in { -1, 1 } do -- empty sockets
		k:egg(v3(0.8, 2, 2.4) * s, v3(d * 1.75, 6.2, 15.6) * s, P.ink, FLAT)
	end
	for _, p in { v3(0, 1, 4), v3(-11, 4, 8), v3(11, 4, 8) } do
		local from = p * s
		local top = (at * from).Y
		k:rod(from, from + at:VectorToObjectSpace(v3(0, 126 - top, 0)), 0.16, L.steel, FLAT)
	end
end

function Hanging.build(k: Kit)
	whale(k)
	bird(k, "BoneBird1", CFrame.new(-72, 106, -36) * CFrame.Angles(0, rad(62), 0) * CFrame.Angles(0.08, 0, rad(-16)), 0.92)
	bird(k, "BoneBird2", CFrame.new(-126, 106, 6) * CFrame.Angles(0, rad(38), 0) * CFrame.Angles(-0.1, 0, rad(12)), 0.62)
end

return Hanging
