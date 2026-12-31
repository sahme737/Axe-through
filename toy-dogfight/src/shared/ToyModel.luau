--!strict
-- Everything toy that is not a plane or a train: the two bases, the wind-up guards, the job things, everything in the
-- house that smashes, and the battery. Built from parts, like the planes. Forward is -Z, up is +Y. Ids as in docs/MISSIONS.md.
--
--   ToyModel.build(kind, look?): Model      look = { team = 1 | 2, detail = false (phones), scale = 1 }. Anchored PrimaryPart
--       "Body", all else welded: move it with ToyModel.place(model, cf). Things that stand have their origin in the middle of
--       their underside, boats at the waterline, things that fly in the middle (Kinds[kind].center tells).
--   ToyModel.around(kind, position, yaw?, scale?): CFrame   where to place it so that its MIDDLE is at `position`.
--   ToyModel.split(kind, look?): { Model }  the same toy in pieces, each at its place, for the big mess. Attribute "Piece".
--       Start each from `toyCFrame * piece.PrimaryPart.CFrame`. Some pieces only exist here: shards, feathers, a cuckoo.
--   ToyModel.stage(model, 0-3)              damage on a base: 0 proud ... 3 nearly done. Other kinds only get the attribute.
--   ToyModel.turn(model, name, angle)       turns "Key", "Turret", "Barrel" or "Propeller", in radians. Barrel: up is +.
--   ToyModel.Kinds[kind]                    { size, center, radius, pieces } at scale 1: box, its middle, radius of a fair hit
--                                           ball round that middle (the rules use Config/Missions), pieces that split gives.
-- "pillows" is a ring of cushions round "base": give it the base's own CFrame and scale. "pool": the water is 5.4 up.
-- Attachments: "Muzzle" on Barrel; "Smoke" on Body (base, boat, tank); "Flag" on Body (base).
--   ToyModel.aim(model, hot)                the lamps and sight slits of a guard ("Sight"): dull amber, or bright orange while
--       it has somebody in its sights. Nothing happens on other kinds.
-- Guards are old tin war toys: gun metal, olive, bare worn edges, slits and lamps, never eyes. Household things have no faces.
-- Red wears a square with a chevron, Blue a disc with two bars: no real army, sign or vehicle anywhere.
local Data = require(script.Parent.Config.Models)
local MeshKit = require(script.Parent.MeshKit)
local Paints = require(script.Parent.Paints)

type List = MeshKit.List
type Spec = MeshKit.Spec

local ToyModel = {}

export type Look = { team: number?, detail: boolean?, scale: number? }
export type Info = { size: Vector3, center: Vector3, radius: number, pieces: number }

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local v3 = Vector3.new
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local SIDES = { -1, 1 }

-- What a builder gets: the list to fill, the team, whether it is the smashed version, and places for attachments.
type Toy = { list: List, team: number, broken: boolean, marks: { [string]: { on: string?, at: Vector3 } } }

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function turned(x: number, y: number, z: number, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

-- Small bits a phone leaves out.
local function detail(l: List, fn: () -> ())
	l.detail = true
	fn()
	l.detail = false
end

-- Parts seen only in some damage stages.
local function during(l: List, from: number?, to: number?, fn: () -> ())
	l.from, l.to = from, to
	fn()
	l.from, l.to = nil, nil
end

-- Shared bits ---------------------------------------------------------------------------------------
-- A face is a frame lying on a surface: Z points out of it, Y is up, X to the right.

local function face(position: Vector3, out: Vector3): CFrame
	local z = out.Unit
	local up = if math.abs(z.Y) > 0.99 then Z else Y
	local x = up:Cross(z).Unit
	return CFrame.fromMatrix(position, x, z:Cross(x), z)
end

-- The face on an ellipsoid of `size` round `center`, in the direction `out`.
local function onBall(center: Vector3, size: Vector3, out: Vector3): CFrame
	local h = size / 2
	local k = 1 / math.sqrt((out.X / h.X) ^ 2 + (out.Y / h.Y) ^ 2 + (out.Z / h.Z) ^ 2)
	local p = out * k
	return face(center + p, v3(p.X / h.X ^ 2, p.Y / h.Y ^ 2, p.Z / h.Z ^ 2))
end

-- A headlamp: a steel rim and a lens that ToyModel.aim lights up.
local function lamp(l: List, f: CFrame, d: number)
	drum(l, "GunMetal", f.Position, f.ZVector, d, d * 0.7)
	ball(l, "Sight", v3(d * 0.74, d * 0.74, d * 0.4), f * at(0, 0, d * 0.3), "Sight")
end

-- A sight slit: a dark slot in a steel frame, a glow in the dark. `tilt` slants it, radians.
local function slit(l: List, f: CFrame, w: number, h: number, tilt: number?)
	local g = f * CFrame.Angles(0, 0, tilt or 0)
	block(l, "Ink", v3(w, h, 0.3), g)
	block(l, "Sight", v3(w * 0.8, math.max(h * 0.36, 0.1), 0.36), g, "Sight")
end

-- The team's mark, stencilled on a dark plate: Red a square with a chevron, Blue a disc with two bars (never a pale
-- disc: that is what real air forces wear).
-- From damage stage `cracked` a split runs through it.
local function badge(l: List, team: number, f: CFrame, s: number, thick: number?, cracked: number?)
	local t = thick or 0.3
	l.keep = true -- not in a mesh: each team has its own
	if team == 2 then
		drum(l, "Ink", f.Position, f.ZVector, s * 1.1, t)
	else
		block(l, "Ink", v3(s, s, t), f)
	end
	detail(l, function()
		for _, side in SIDES do
			if team == 2 then
				block(l, "Badge", v3(s * 0.62, s * 0.15, t + 0.16), f * at(0, side * s * 0.16, 0))
			else
				block(
					l,
					"Badge",
					v3(s * 0.5, s * 0.17, t + 0.13 + side * 0.03),
					f * at(side * s * 0.16, 0, 0) * CFrame.Angles(0, 0, side * -0.75)
				)
			end
		end
	end)
	l.keep = false
	if cracked then
		during(l, cracked, nil, function()
			block(l, "Soot", v3(s * 0.1, s * 0.62, t + 0.22), f * at(s * 0.14, s * 0.2, 0) * CFrame.Angles(0, 0, 0.5))
			block(l, "Soot", v3(s * 0.08, s * 0.5, t + 0.24), f * at(s * 0.02, -s * 0.22, 0) * CFrame.Angles(0, 0, -0.4))
		end)
	end
end

-- A brass wind-up key sticking out along `dir`. Turns about that line.
local function key(l: List, position: Vector3, dir: Vector3, s: number)
	local f = MeshKit.frame(position + dir.Unit * s * 0.26, dir) -- X out, Y across, Z flat side
	l.spin, l.axis = "Key", dir.Unit
	rod(l, "Brass", position - dir.Unit * s * 0.1, position + dir.Unit * s * 0.62, s * 0.17, "Key")
	for _, side in SIDES do
		drum(l, "Brass", f * v3(s * 0.4, side * s * 0.3, 0), f.ZVector, s * 0.56, s * 0.13)
		detail(l, function()
			drum(l, "Ink", f * v3(s * 0.4, side * s * 0.32, 0), f.ZVector, s * 0.24, s * 0.15)
		end)
	end
	l.spin, l.axis = nil, nil
end

-- A pencil from a to b (b is the pointed end, or the rubber end when `rubber`).
local function pencil(l: List, slot: string, a: Vector3, b: Vector3, d: number, rubber: boolean?)
	local dir = (b - a).Unit
	rod(l, slot, a, b, d)
	if rubber then
		rod(l, "Silver", b - dir * d * 0.2, b + dir * d * 0.7, d * 1.1)
		ball(l, "Eraser", v3(d * 1.9, d * 1.06, d * 1.06), MeshKit.frame(b + dir * d * 0.9, dir))
	else
		ball(l, "Wood", v3(d * 2.8, d * 0.96, d * 0.96), MeshKit.frame(b, dir))
		ball(l, "Ink", v3(d * 1.0, d * 0.42, d * 0.42), MeshKit.frame(b + dir * d * 1.15, dir))
	end
end

-- A cotton reel standing at y: wooden rims and a fat roll of thread.
local function reel(l: List, thread: string, x: number, y: number, z: number, d: number, h: number)
	local rim = h * 0.13
	drum(l, "Wood", v3(x, y + rim / 2, z), Y, d, rim)
	drum(l, "Wood", v3(x, y + h - rim / 2, z), Y, d, rim)
	drum(l, thread, v3(x, y + h / 2, z), Y, d * 0.76, h - rim * 1.6)
	detail(l, function() -- turns of thread
		for i = -1, 1 do
			drum(l, thread, v3(x, y + h / 2 + i * h * 0.22, z), Y, d * 0.81, h * 0.12)
		end
	end)
end

-- A wooden peg person. `hat` is a colour slot.
local function peg(l: List, cf: CFrame, s: number, coat: string, hat: string)
	local up = cf.YVector
	drum(l, coat, cf * v3(0, s * 0.5, 0), up, s * 0.8, s)
	ball(l, coat, v3(s * 0.8, s * 0.6, s * 0.8), cf * at(0, s, 0))
	ball(l, "Skin", v3(s, s, s) * 0.86, cf * at(0, s * 1.5, 0))
	drum(l, hat, cf * v3(0, s * 1.84, 0), up, s * 0.92, s * 0.34)
	detail(l, function() -- goggles, one dark band
		block(l, "Ink", v3(s * 0.7, s * 0.2, s * 0.3), cf * at(0, s * 1.54, -s * 0.31))
	end)
end

-- A wooden toy block with a raised panel front and back.
local function cube(l: List, slot: string, s: number, cf: CFrame)
	block(l, slot, v3(s, s, s), cf)
	detail(l, function()
		block(l, "Cream", v3(s * 0.7, s * 0.7, s * 1.05), cf)
		drum(l, slot, cf.Position, cf.ZVector, s * 0.4, s * 1.1)
	end)
end

-- A tapered rod: big end at a.
local function horn(l: List, slot: string, a: Vector3, b: Vector3, da: number, db: number, steps: number)
	for i = 1, steps do
		local f = (i - 1) / steps
		rod(l, slot, a:Lerp(b, f), a:Lerp(b, i / steps), da + (db - da) * (i - 0.5) / steps)
	end
end

local BUILD: { [string]: (Toy) -> () } = {}

-- The base ------------------------------------------------------------------------------------------
-- A biscuit-tin keep on a big book, between cotton-reel towers, with a ruler to land on.

local TOP = 3.8 -- top of the book

function BUILD.base(t: Toy)
	local l = t.list
	l.piece = "book"
	block(l, "TeamDark", v3(49, 0.9, 34), at(0, 0.45, 0))
	block(l, "Paper", v3(46.6, 2.4, 32.2), at(0.3, 2, 0))
	block(l, "TeamDark", v3(49, 0.8, 34), at(0, TOP - 0.4, 0))
	rod(l, "TeamDark", v3(-24.3, 1.9, -16.96), v3(-24.3, 1.9, 16.96), 3.74)
	drum(l, "Cream", v3(0, TOP, 1), Y, 29, 0.24) -- a paper doily
	detail(l, function()
		for _, z in { -11, 11 } do
			rod(l, "Gold", v3(-24.35, 1.9, z - 0.5), v3(-24.35, 1.9, z + 0.5), 3.95)
		end
		block(l, "Yellow", v3(1.8, 0.16, 5.5), turned(9, 1.9, -18.6, -24, 0, 0)) -- bookmark
	end)

	l.piece = "tin"
	drum(l, "Team", v3(0, 11.8, 4), Y, 19, 16)
	drum(l, "Gold", v3(0, 4.3, 4), Y, 19.6, 0.9)
	drum(l, "Gold", v3(0, 19.4, 4), Y, 19.6, 0.8)
	badge(l, t.team, face(v3(0, 14.9, -5.5), -Z), 6.6, 0.7, 2)
	for _, side in SIDES do -- a biscuit on each side of the tin
		drum(l, "Biscuit", v3(side * 9.45, 12.4, 4), X, 7, 0.7)
		detail(l, function()
			for i = 0, 2 do
				local a = i * 2.1 + 0.5
				ball(l, "Choc", v3(0.7, 1.3, 1.3), at(side * 9.75, 12.4 + math.cos(a) * 1.9, 4 + math.sin(a) * 1.9))
			end
		end)
	end
	during(l, 2, nil, function() -- a bite out of the front, biscuits behind it
		ball(l, "Ink", v3(6.6, 6.2, 2.4), turned(-5.2, 8.6, -3.4, 0, 30, 14))
		drum(l, "Biscuit", v3(-5.9, 7.8, -4.4), v3(-0.45, 0.35, -1), 3.8, 0.9)
		drum(l, "Biscuit", v3(-3.9, 9.4, -5.0), v3(-0.2, 0.7, -1), 3.2, 0.8)
	end)
	during(l, 1, nil, function() -- sticking plasters
		block(l, "Plaster", v3(5.6, 1.7, 0.5), CFrame.new(5.4, 8.2, -3.95) * CFrame.Angles(0, math.rad(-33), math.rad(38)))
		block(l, "Cream", v3(1.6, 1.3, 0.6), CFrame.new(5.4, 8.2, -3.97) * CFrame.Angles(0, math.rad(-33), math.rad(38)))
		ball(l, "Soot", v3(5.4, 4.2, 1.2), turned(7.7, 15.6, -1.0, 0, -58, 20))
	end)
	during(l, 3, nil, function()
		block(l, "Plaster", v3(5.6, 1.7, 0.5), CFrame.new(5.4, 8.2, -3.99) * CFrame.Angles(0, math.rad(-33), math.rad(-46)))
		ball(l, "Soot", v3(6.4, 5, 1.4), turned(-7.2, 15.4, -1.9, 0, 50, -20))
	end)

	l.piece = "biscuits" -- in the tin until the lid moves
	for i, slot in { "Biscuit", "Choc", "Biscuit" } do
		drum(l, slot, v3(1.5 - i, 17.6 + i, 4 + i * 0.4), v3(0.12 * (i - 2), 1, 0.05), 15 - i * 0.6, 0.9)
	end

	l.piece = "lid"
	drum(l, "Team", v3(0, 21.1, 4), Y, 20.2, 2.6)
	drum(l, "Gold", v3(0, 19.95, 4), Y, 20.6, 0.5)
	ball(l, "Team", v3(18.6, 3, 18.6), at(0, 22.2, 4))
	for i = 0, 7 do -- battlements of sugar lumps and toy bricks
		local a = i * math.pi / 4 + math.pi / 8
		local p = v3(math.sin(a) * 8.6, 23.4, 4 + math.cos(a) * 8.6)
		block(l, if i % 2 == 0 then "Cream" else "Yellow", v3(3, 2.6, 2.4), CFrame.new(p) * CFrame.Angles(0, a, 0))
	end

	l.piece = "flag"
	reel(l, "Yellow", 0, 23.2, 4, 7, 5.4)
	pencil(l, "Orange", v3(0, 27, 4), v3(0, 38, 4), 1.05)
	block(l, "Team", v3(10, 6, 0.4), at(5.4, 34.2, 4))
	block(l, "Gold", v3(10.2, 0.4, 0.5), at(5.4, 31.1, 4))
	badge(l, t.team, face(v3(5.6, 34.4, 4), -Z), 3.7, 0.8)

	l.piece = "reelL"
	reel(l, "Team", -17.5, TOP, -9, 10.4, 9.6)
	badge(l, t.team, face(v3(-17.5, 8.6, -13.1), -Z), 4, 0.6)
	during(l, 1, nil, function()
		ball(l, "Soot", v3(4, 3.6, 1.2), turned(-21, 9.2, -10.6, 0, 65, 0))
	end)
	l.piece = "towerL"
	reel(l, "Yellow", -17.5, 13.4, -9, 9.2, 8.4)
	drum(l, "Ink", v3(-17.5, 17.6, -12.6), Z, 2.2, 0.7) -- look-out
	l.piece = "thimble"
	drum(l, "Silver", v3(-17.5, 22.2, -9), Y, 8.2, 0.9)
	drum(l, "Silver", v3(-17.5, 24.4, -9), Y, 7.4, 4.4)
	ball(l, "Silver", v3(7.4, 5, 7.4), at(-17.5, 26.6, -9))
	pencil(l, "Teal", v3(-17.5, 28, -9), v3(-17.5, 34.6, -9), 0.8, true)
	tri(l, "Team", v3(-17.3, 34.2, -9), v3(-11.2, 34.2, -9), v3(-17.3, 30.6, -9), 0.35)

	l.piece = "reelR"
	reel(l, "Teal", 17.5, TOP, -9, 10.4, 9.2)
	badge(l, t.team, face(v3(17.5, 8.4, -13.1), -Z), 4, 0.6)
	during(l, 1, nil, function()
		ball(l, "Soot", v3(3.6, 3, 1.2), turned(20.6, 6.8, -11.6, 0, -50, 0))
	end)
	l.piece = "bricks"
	cube(l, "Purple", 4.7, turned(17.4, TOP + 2.35, 10.6, 0, 12, 0))
	cube(l, "Orange", 4.6, turned(17.6, TOP + 7, 10.4, 0, -9, 0))

	l.piece = "ruler" -- the landing strip
	block(l, "Wood", v3(6.4, 0.8, 34), at(17.5, 13.4, -0.3))
	block(l, "Cream", v3(1.1, 0.2, 5), at(17.2, 13.8, -12))
	block(l, "Cream", v3(1.1, 0.2, 5), at(17.2, 13.8, -3))
	block(l, "Cream", v3(1.1, 0.2, 5), at(17.2, 13.8, 6))
	detail(l, function()
		for i = 0, 8 do
			local long = if i % 2 == 0 then 1.7 else 1
			block(l, "Ink", v3(long, 0.2, 0.34), at(20.7 - long / 2, 13.76, -15.8 + i * 3.9))
		end
	end)
	for _, side in SIDES do -- drawing pins mark the end
		ball(l, if side < 0 then "Cherry" else "Green", v3(1.5, 1.3, 1.5), at(17.5 + side * 2.6, 14.3, -16.5))
	end

	l.piece = "sock" -- the wind sock is a sock
	pencil(l, "Purple", v3(22.6, TOP, 13), v3(22.6, 23, 13), 0.8, true)
	for i = 0, 3 do
		local a, b = v3(22.6, 22.2 - i * 0.35, 12.6 - i * 1.7), v3(22.6, 21.85 - i * 0.35, 10.9 - i * 1.7)
		rod(l, if i % 2 == 0 then "Orange" else "Cream", a, b, 2.5 - i * 0.1)
	end
	ball(l, "Orange", v3(2.1, 3.7, 2.3), turned(22.6, 19.9, 5.3, -18, 0, 0))

	l.piece = "mug"
	drum(l, "Cream", v3(-15.6, 9.6, 9.4), Y, 11, 11.6)
	drum(l, "Teal", v3(-15.6, 12.6, 9.4), Y, 11.2, 1.5)
	drum(l, "Teal", v3(-15.6, 6.6, 9.4), Y, 11.2, 1.5)
	drum(l, "Choc", v3(-15.6, 15.2, 9.4), Y, 9.6, 0.7)
	rod(l, "Cream", v3(-20.5, 12.8, 9.4), v3(-23.2, 11.6, 9.4), 1.5)
	rod(l, "Cream", v3(-23.2, 11.9, 9.4), v3(-23.2, 7.6, 9.4), 1.5)
	rod(l, "Cream", v3(-23.2, 7.8, 9.4), v3(-20.5, 6.4, 9.4), 1.5)
	rod(l, "Silver", v3(-14, 13, 11), v3(-10.8, 23, 13.4), 0.7) -- teaspoon
	ball(l, "Silver", v3(2.6, 3.8, 1), turned(-10.2, 24.6, 13.8, 14, -20, -18))
	pencil(l, "Pink", v3(-17, 13, 9), v3(-19, 22.6, 11), 0.95)

	during(l, 1, nil, function()
		ball(l, "Soot", v3(4.6, 5, 1.2), turned(-19.6, 10.4, 5.6, 0, 46, 10))
	end)

	l.piece = "gate"
	for _, side in SIDES do
		block(l, "Yellow", v3(3, 6.4, 4), at(side * 4.9, TOP + 3.2, -11.5))
	end
	block(l, "Team", v3(13.6, 1.9, 4.6), at(0, 11.1, -11.5))
	block(l, "Ink", v3(7, 6.4, 1), at(0, TOP + 3.2, -10.6))
	during(l, 1, nil, function()
		block(l, "Plaster", v3(4.6, 1.3, 0.4), turned(1.2, 11.1, -13.8, 0, 0, 14))
		block(l, "Cream", v3(1.4, 1.05, 0.5), turned(1.2, 11.1, -13.8, 0, 0, 14))
	end)
	l.piece = "guards"
	peg(l, at(-5, 12, -11.5), 2.1, "Teal", "Gold")
	peg(l, at(5, 12, -11.5), 2.1, "Purple", "Cherry")
	l.piece = "door" -- lolly sticks
	for i = -1, 1 do
		rod(l, "Wood", v3(i * 2.2, TOP + 1, -12.6), v3(i * 2.2, TOP + 5.4, -12.6), 1.9)
	end
	block(l, "WoodDark", v3(6.6, 0.8, 0.5), at(0, TOP + 4.4, -13.6))
	block(l, "WoodDark", v3(6.6, 0.8, 0.5), at(0, TOP + 1.8, -13.6))

	l.piece = "wallL"
	cube(l, "Green", 5.2, turned(-9.3, TOP + 2.6, -11.4, 0, 4, 0))
	cube(l, "Pink", 3.6, turned(-9.6, TOP + 7, -11.4, 0, -12, 0))
	l.piece = "wallR"
	cube(l, "Pink", 5.2, turned(9.3, TOP + 2.6, -11.4, 0, -5, 0))
	cube(l, "Sky", 3.6, turned(9.4, TOP + 7, -11.4, 0, 14, 0))

	l.piece = "dominoes"
	for i = 0, 1 do
		local cf = turned(-21.2, TOP + 4.2, -1.4 + i * 4.9, 0, i * 7 - 3, 0)
		block(l, "Ink", v3(1.4, 8.4, 4.3), cf)
		detail(l, function()
			for k = -1, 1 do
				drum(l, "Cream", cf * v3(0, k * 2.4, if k == 0 then 0 else k * 0.9), X, 0.9, 1.5)
			end
		end)
	end

	l.piece = "bunting"
	during(l, nil, 1, function()
		local a, b = v3(-17.5, 22.6, -13), v3(0, 20.4, -7)
		for i = 0, 3 do
			local p, q = a:Lerp(b, i / 4) - Y * (i * (4 - i) * 0.45), a:Lerp(b, (i + 1) / 4) - Y * ((i + 1) * (3 - i) * 0.45)
			rod(l, "String", p, q, 0.22)
			local m, d = p:Lerp(q, 0.5), (q - p).Unit
			local slot = ({ "Pink", "Teal", "Orange", "Green" })[i + 1]
			tri(l, slot, m, m - d * 1.3, m - Y * 2.5, 0.2)
			tri(l, slot, m, m + d * 1.3, m - Y * 2.5, 0.2)
		end
	end)

	l.piece = "crumbs" -- bits lying about after a bad day
	during(l, 2, nil, function()
		drum(l, "Biscuit", v3(-6.4, TOP + 0.5, -15), v3(0.1, 1, 0.15), 3.4, 0.8)
		ball(l, "Choc", v3(1.4, 1, 1.4), at(-9.3, TOP + 0.4, -15.6))
		ball(l, "Biscuit", v3(1.8, 1.3, 1.6), at(6.6, TOP + 0.5, -15.4))
	end)
	t.marks.Smoke = { at = v3(4, 21, 2) }
	t.marks.Flag = { at = v3(0, 38, 4) }
end

-- How the pieces of a base lean and fall. `about` is the point they turn on, `move` how far they go.
type Pose = { about: Vector3, turn: Vector3, move: Vector3? }
local BASE_POSES: { { [string]: Pose } } = {
	{
		flag = { about = v3(0, 23.2, 4), turn = v3(0, 0, 7) },
		thimble = { about = v3(-17.5, 21.8, -9), turn = v3(6, 0, 9) },
		sock = { about = v3(22.6, TOP, 13), turn = v3(0, 0, -7) },
		wallL = { about = v3(-9.4, TOP, -11.4), turn = v3(0, 13, 0) },
	},
	{
		flag = { about = v3(0, 23.2, 4), turn = v3(-6, 0, 17), move = v3(-1.2, 0.9, 0) },
		lid = { about = v3(9.5, 19.8, 4), turn = v3(0, 6, -11), move = v3(0.8, 0.2, 0) },
		towerL = { about = v3(-21.5, 13.4, -9), turn = v3(0, 20, 9), move = v3(-0.6, 0, 0) },
		thimble = { about = v3(-21.5, 13.4, -9), turn = v3(0, 20, 14), move = v3(-1.2, 0.4, 0) },
		sock = { about = v3(22.6, TOP, 13), turn = v3(6, 0, -12) },
		mug = { about = v3(-15.6, TOP, 14.6), turn = v3(6, 0, 0) },
		wallL = { about = v3(-9.4, TOP, -11.4), turn = v3(0, 24, 0), move = v3(0, 0, -1) },
		wallR = { about = v3(9.4, TOP, -11.4), turn = v3(0, -22, 0), move = v3(0.6, 0, -0.8) },
		door = { about = v3(-3.3, TOP, -12.6), turn = v3(0, 38, 0) },
		ruler = { about = v3(17.5, 13, 10), turn = v3(0, 7, 0) },
	},
	{
		flag = { about = v3(0, 23.2, 4), turn = v3(-10, -20, 38), move = v3(-3, -3.2, 1) },
		lid = { about = v3(0, 21, 4), turn = v3(0, 20, -58), move = v3(14.2, -7.8, 1.5) },
		towerL = { about = v3(-17.5, 17.6, -9), turn = v3(0, 25, 90), move = v3(4.5, -9.2, -7.3) },
		thimble = { about = v3(-17.5, 22.2, -9), turn = v3(-14, 0, 12), move = v3(0, -8.4, 0) },
		sock = { about = v3(22.6, TOP, 13), turn = v3(24, 0, -8) },
		mug = { about = v3(-15.6, TOP, 14.6), turn = v3(15, 0, 6), move = v3(0, 0.4, 0) },
		wallL = { about = v3(-9.4, TOP, -11.4), turn = v3(0, 38, 0), move = v3(1.4, 0, 1.6) },
		wallR = { about = v3(9.4, TOP, -11.4), turn = v3(0, -30, 0), move = v3(0.8, 0, -1.6) },
		door = { about = v3(0, TOP, -12.6), turn = v3(-84, 0, 6), move = v3(0.5, 0.6, -1.6) },
		ruler = { about = v3(17.5, 13, -9), turn = v3(15, 9, 0), move = v3(0, 0.4, 0) },
		bricks = { about = v3(17.5, TOP, 10.5), turn = v3(0, 40, 0), move = v3(1.5, -0.1, 3.4) },
		guards = { about = v3(0, 12, -11.5), turn = v3(0, 0, 0), move = v3(0, 0, 0.4) },
		dominoes = { about = v3(-20.4, TOP, 1), turn = v3(0, 0, -24), move = v3(-0.6, 0.2, 0) },
	},
}

-- Wind-up enemies -----------------------------------------------------------------------------------

-- An old tin tank: olive hull, team turret and skirts, bare metal where the paint has worn off, two slits that glow.
function BUILD.tank(t: Toy)
	local l = t.list
	for _, side in SIDES do
		l.piece = if side < 0 then "trackL" else "trackR"
		local x = side * 3.1
		block(l, "Tread", v3(2, 3.1, 7), at(x, 1.65, 0))
		for _, z in SIDES do
			drum(l, "Tread", v3(x, 1.65, z * 3.5), X, 3.06, 1.96)
		end
		for i = 1, 3 do
			drum(l, "GunMetal", v3(x, 1.5, (i - 2) * 3.4), X, 2.2, 2.2)
			detail(l, function()
				drum(l, "Worn", v3(x, 1.5, (i - 2) * 3.4), X, 0.8, 2.4)
			end)
		end
		block(l, "Team", v3(0.3, 1.1, 8.2), at(side * 4.12, 2.95, 0)) -- skirt
		detail(l, function()
			block(l, "Worn", v3(0.34, 0.16, 8.24), at(side * 4.12, 2.42, 0))
			for i = 0, 2 do -- treads
				block(l, "GunMetal", v3(2.1, 0.4, 0.5), at(x, 0.2, -2.4 + i * 2.4))
			end
		end)
	end
	l.piece = "body"
	block(l, "Olive", v3(4.4, 2.4, 8), at(0, 2.6, 0))
	block(l, "Olive", v3(4.36, 2.5, 1.9), turned(0, 2.75, -4.35, 32, 0, 0)) -- sloping bow
	for _, z in SIDES do
		rod(l, "Olive", v3(-2.18, 2.7, z * 4), v3(2.18, 2.7, z * 4), 2.4)
	end
	block(l, "Team", v3(7.8, 0.44, 7.6), at(0, 3.78, 0))
	for _, side in SIDES do
		lamp(l, face(v3(side * 2.95, 4.25, -3.7), v3(0, 0.05, -1)), 0.9)
	end
	detail(l, function()
		block(l, "Worn", v3(7.86, 0.16, 7.66), at(0, 3.6, 0)) -- the edge, down to the tin
		block(l, "Ink", v3(2.2, 0.36, 0.3), turned(0, 3.05, -5.32, 32, 0, 0)) -- driver's slot
		for _, side in SIDES do -- grille over the engine
			block(l, "Ink", v3(0.9, 0.1, 1.9), at(side * 1.9, 4.02, 2.6))
		end
		rod(l, "Rust", v3(-3.4, 4.1, 3.4), v3(-3.4, 5.3, 3.8), 0.5) -- exhaust
	end)
	badge(l, t.team, face(v3(0, 4.0, 2.75), v3(0, 1, 0.01)), 1.7, 0.24)
	l.piece = "key"
	key(l, v3(0, 3.0, 5.2), Z, 4)
	l.piece = "turret"
	l.spin, l.axis = "Turret", Y
	drum(l, "GunMetal", v3(0, 4.3, -0.4), Y, 4.6, 0.8, "Turret")
	drum(l, "Team", v3(0, 5.35, -0.4), Y, 4.9, 1.5)
	ball(l, "Team", v3(4.86, 2.4, 4.86), at(0, 6.05, -0.4))
	drum(l, "Worn", v3(0, 4.66, -0.4), Y, 4.98, 0.2)
	block(l, "GunMetal", v3(3.7, 1.7, 0.8), at(0, 5.6, -2.5)) -- mantlet
	for _, side in SIDES do -- slits that slope down to the gun
		slit(l, face(v3(side * 1.18, 6.0, -2.86), -Z), 1.15, 0.42, side * -0.24)
	end
	block(l, "TeamDark", v3(4, 0.3, 1.5), turned(0, 6.72, -2.35, 14, 0, 0)) -- a peak over them
	drum(l, "GunMetal", v3(0.9, 7.35, 0.7), Y, 1.8, 0.7) -- hatch
	detail(l, function()
		rod(l, "Worn", v3(-1.5, 6.6, 0.9), v3(-1.5, 7.7, 1.1), 0.14) -- aerial, snapped off
	end)
	l.piece = "barrel"
	l.on, l.spin, l.axis = "Turret", "Barrel", X
	ball(l, "GunMetal", v3(1.7, 1.7, 1.7), at(0, 5.5, -2.8), "Barrel")
	rod(l, "Olive", v3(0, 5.5, -2.8), v3(0, 5.5, -4.4), 1.3)
	rod(l, "GunMetal", v3(0, 5.5, -4.2), v3(0, 5.5, -5.9), 0.95)
	rod(l, "GunMetal", v3(0, 5.5, -5.7), v3(0, 5.5, -6.8), 1.6) -- muzzle brake
	rod(l, "Worn", v3(0, 5.5, -6.1), v3(0, 5.5, -6.3), 1.68)
	drum(l, "Ink", v3(0, 5.5, -6.76), Z, 1.1, 0.2)
	l.on, l.spin, l.axis = nil, nil, nil
	t.marks.Muzzle = { on = "Barrel", at = v3(0, 5.5, -6.9) }
	t.marks.Smoke = { at = v3(0, 4.5, 4) }
end

-- An anti-aircraft gun that shoots corks, on a cotton reel of wire, behind a riveted shield in the team's colour.
function BUILD.gun(t: Toy)
	local l = t.list
	l.piece = "stand"
	drum(l, "GunMetal", v3(0, 0.45, 0), Y, 8, 0.9)
	drum(l, "Team", v3(0, 1.1, 0), Y, 7, 0.6)
	drum(l, "Worn", v3(0, 0.92, 0), Y, 7.1, 0.12)
	drum(l, "Olive", v3(0, 1.8, 0), Y, 5, 0.9)
	drum(l, "Rust", v3(0, 3.1, 0), Y, 3.6, 1.8) -- wire, not thread
	drum(l, "Olive", v3(0, 4.3, 0), Y, 5, 0.8)
	detail(l, function()
		for i = -1, 1 do
			drum(l, "Rust", v3(0, 3.1 + i * 0.6, 0), Y, 3.8, 0.24)
		end
		for i = 0, 3 do -- bolts
			local a = i * math.pi / 2 + 0.785
			drum(l, "Worn", v3(math.sin(a) * 3.7, 0.95, math.cos(a) * 3.7), Y, 0.5, 0.3)
		end
	end)
	badge(l, t.team, face(v3(0, 1.9, -3.5), v3(0, 0.55, -1)), 1.7, 0.4)
	l.piece = "cradle"
	l.spin, l.axis = "Turret", Y
	drum(l, "GunMetal", v3(0, 5, 0), Y, 4.4, 0.7, "Turret")
	for _, side in SIDES do
		block(l, "Olive", v3(0.7, 2.9, 1.8), at(side * 1.75, 6.4, 0))
		drum(l, "GunMetal", v3(side * 1.75, 7.6, 0), X, 1.8, 0.9)
		block(l, "Team", v3(2, 3.5, 0.34), turned(side * 2.05, 7.55, -1.5, 0, side * -16, 0)) -- the shield, in two halves
		block(l, "Worn", v3(2.06, 0.18, 0.4), turned(side * 2.05, 9.22, -1.5, 0, side * -16, 0))
		slit(l, turned(side * 1.95, 8.35, -1.68, 0, 180 + side * -16, side * -13), 1.3, 0.44)
		detail(l, function()
			for _, up in SIDES do
				ball(l, "Worn", v3(0.26, 0.26, 0.2), turned(side * 2.75, 7.2 + up * 1.2, -1.5, 0, side * -16, 0) * at(0, 0, -0.18))
			end
		end)
	end
	l.piece = "gun"
	l.on, l.spin, l.axis = "Turret", "Barrel", X
	ball(l, "GunMetal", v3(2.3, 2.3, 2.3), at(0, 7.6, 0), "Barrel")
	rod(l, "GunMetal", v3(0, 7.6, -4.4), v3(0, 7.6, 1.6), 1.7)
	rod(l, "Olive", v3(0, 7.6, -2.6), v3(0, 7.6, -0.8), 1.9)
	rod(l, "Worn", v3(0, 7.6, -4.7), v3(0, 7.6, -4.2), 2.3)
	drum(l, "Ink", v3(0, 7.6, -4.72), Z, 1.8, 0.1)
	detail(l, function() -- cooling holes
		for i = 0, 2 do
			drum(l, "Ink", v3(0, 7.6, -3.9 + i * 0.5), X, 0.26, 1.78)
		end
	end)
	rod(l, "Worn", v3(0, 7.6, 1.6), v3(0, 7.6, 3.2), 0.6) -- the pump and its handle
	rod(l, "WoodDark", v3(-1.1, 7.6, 3.2), v3(1.1, 7.6, 3.2), 0.8)
	l.piece = "cork"
	horn(l, "Cork", v3(0, 7.6, -6), v3(0, 7.6, -4.5), 2.1, 1.7, 2)
	local line = { v3(0, 7.0, -5.8), v3(0.5, 5.2, -5.5), v3(0.7, 4.4, -4.3), v3(0.6, 5.2, -3), v3(0.3, 6.6, -2.4) }
	for i = 1, #line - 1 do
		rod(l, "String", line[i], line[i + 1], 0.2)
	end
	l.on, l.spin, l.axis = nil, nil, nil
	t.marks.Muzzle = { on = "Barrel", at = v3(0, 7.6, -6.2) }
end

-- A tin patrol boat: team hull, olive cabin with slits, lamps on the bow. y = 0 is the waterline.
function BUILD.boat(t: Toy)
	local l = t.list
	local function plan(slot: string, y: number, h: number, w: number, long: number, name: string?)
		block(l, slot, v3(w, h, long - w), at(0, y, 0), name)
		drum(l, slot, v3(0, y, -(long - w) / 2), Y, w - 0.02, h - 0.04)
		drum(l, slot, v3(0, y, (long - w) / 2), Y, w - 0.02, h - 0.04)
	end
	l.piece = "hull"
	plan("Team", 0, 2.6, 5.8, 13.4)
	ball(l, "Team", v3(5.6, 2.6, 13.2), at(0, -1.2, 0))
	plan("GunMetal", 1.35, 0.6, 6.2, 13.9)
	l.piece = "deck"
	plan("Wood", 1.65, 0.3, 5.2, 12.8)
	for _, side in SIDES do -- lamps on the bow
		lamp(l, face(v3(side * 1.75, 1.35, -5.75), v3(side * 0.5, 0, -1)), 1.05)
	end
	detail(l, function()
		for _, side in SIDES do
			for i = 0, 1 do -- old tyres for fenders
				drum(l, "Tread", v3(side * 2.92, -0.05, i * 3 - 0.6), X, 1.7, 0.3)
				drum(l, "Team", v3(side * 2.96, -0.05, i * 3 - 0.6), X, 0.8, 0.34)
			end
		end
	end)
	l.piece = "cabin"
	block(l, "Olive", v3(3.6, 2.4, 3.6), at(0, 2.9, -0.7))
	drum(l, "Olive", v3(0, 2.9, -2.5), Y, 3.58, 2.36)
	block(l, "TeamDark", v3(4.1, 0.5, 3.8), at(0, 4.3, -0.7))
	drum(l, "TeamDark", v3(0, 4.3, -2.6), Y, 4.08, 0.46)
	block(l, "Ink", v3(3.72, 0.5, 2.6), at(0, 3.35, -0.7)) -- slits down both sides
	for _, side in SIDES do
		slit(l, face(v3(side * 0.78, 3.35, -4.12), v3(side * 0.42, 0, -1)), 1.2, 0.46, side * -0.12)
	end
	block(l, "Worn", v3(3.7, 0.16, 3.7), at(0, 1.95, -0.7))
	l.piece = "captain"
	peg(l, at(0, 4.4, -2.7), 1.4, "Olive", "GunMetal")
	l.piece = "funnel"
	drum(l, "GunMetal", v3(0, 6, 0.6), v3(0, 1, 0.12), 2.1, 3.4)
	drum(l, "Team", v3(0, 6.7, 0.7), v3(0, 1, 0.12), 2.24, 0.9)
	drum(l, "Ink", v3(0, 7.7, 0.82), v3(0, 1, 0.12), 2.3, 0.5)
	l.piece = "key"
	block(l, "GunMetal", v3(2.2, 1.2, 2.2), at(0, 2.3, 4))
	key(l, v3(0, 2.8, 4), Y, 2.9)
	badge(l, t.team, face(v3(0, 1.9, -4.7), v3(0, 1, -0.01)), 1.5, 0.3)
	t.marks.Smoke = { at = v3(0, 8.1, 0.9) }
end

-- Yesterday's news, folded. y = 0 is the waterline.
function BUILD.paperboat(t: Toy)
	local l = t.list
	for _, side in SIDES do
		l.piece = if side < 0 then "sideL" else "sideR"
		local x = side * 1.15
		local lean = CFrame.new(x, 0.7, 0) * CFrame.Angles(0, 0, side * -0.42)
		block(l, "News", v3(0.2, 2.5, 3.4), lean)
		tri(l, "News", lean * v3(0, 1.25, -1.7), lean * v3(0, 1.25, -4.4) - X * side * 1.3, lean * v3(0, -1.25, -1.7), 0.2)
		tri(l, "News", lean * v3(0, 1.25, 1.7), lean * v3(0, 1.25, 4.4) - X * side * 1.3, lean * v3(0, -1.25, 1.7), 0.2)
		detail(l, function()
			for i = 0, 2 do
				block(l, "NewsInk", v3(0.24, 0.16, 2.6 - i * 0.5), lean * at(0, 0.7 - i * 0.5, 0))
			end
		end)
	end
	l.piece = "sail"
	tri(l, "News", v3(0, -0.4, 0), v3(0, -0.4, -2.7), v3(0, 4.4, 0), 0.6)
	tri(l, "News", v3(0, -0.4, 0), v3(0, -0.4, 2.7), v3(0, 4.4, 0), 0.6)
	block(l, "NewsInk", v3(0.66, 0.9, 1.1), at(0, 1.6, -0.6))
	detail(l, function()
		for i = 0, 2 do
			block(l, "NewsInk", v3(0.66, 0.16, 1.1), at(0, 1.9 - i * 0.4, 0.7))
		end
	end)
	l.piece = "flag"
	rod(l, "Wood", v3(0, 3.6, 0), v3(0, 6.6, 0), 0.24)
	tri(l, "Team", v3(0, 6.5, 0), v3(0, 6.5, 2.3), v3(0, 4.9, 0), 0.2)
	if t.broken then
		l.piece = "scrap"
		tri(l, "News", v3(0, 0.6, -3.4), v3(1.6, 0.6, -3.4), v3(0, 0.9, -1.8), 0.16)
	end
end

-- A patched-up tin airship that bombs. Origin in the middle of the balloon.
function BUILD.bomber(t: Toy)
	local l = t.list
	l.piece = "balloon"
	ball(l, "Team", v3(9.4, 9.2, 22), at(0, 1.6, -0.4))
	local function hoop(slot: string, z: number, w: number)
		local f = (z + 0.4) / 11
		drum(l, slot, v3(0, 1.6, z), Z, 9.3 * math.sqrt(1 - f * f) + 0.14, w)
	end
	hoop("GunMetal", -3.4, 0.7)
	hoop("GunMetal", 3.4, 0.7)
	hoop("Olive", -7.4, 2.2)
	ball(l, "GunMetal", v3(5.6, 5.6, 4.6), at(0, 1.6, -9.4)) -- steel nose
	for _, side in SIDES do
		slit(l, onBall(v3(0, 1.6, -9.4), v3(5.6, 5.6, 4.6), v3(side * 0.62, 0.5, -1)), 1.7, 0.5, side * -0.2)
	end
	local c, size = v3(0, 1.6, -0.4), v3(9.4, 9.2, 22)
	for _, side in SIDES do
		badge(l, t.team, onBall(c, size, v3(side, 0.12, 0.02)), 3.2, 0.5)
	end
	local cut = onBall(c, size, v3(-0.75, 0.75, -1.15)) * CFrame.Angles(0, 0, 0.5)
	block(l, "Worn", v3(3.4, 2, 0.4), cut) -- riveted patches
	block(l, "TeamDark", v3(2.9, 1.5, 0.5), cut)
	block(l, "Olive", v3(2.5, 2.5, 0.4), onBall(c, size, v3(-0.7, 0.9, 1.5)) * CFrame.Angles(0, 0, 0.3)) -- a sewn-on patch
	l.piece = "tail"
	for i = 0, 2 do -- tin fins
		local a = math.rad(({ 0, 118, -118 })[i + 1])
		local out = v3(math.sin(a), math.cos(a), 0)
		local foot = v3(0, 1.6, 9.2) + out * 1.2
		tri(l, "TeamDark", foot + out * 0.4, foot + out * 0.4 - Z * 3.6, foot + out * 4.2, 0.4)
		block(l, "GunMetal", v3(0.45, 3.9, 1.7), CFrame.fromMatrix(foot + out * 2.2 + Z * 0.8, out:Cross(Z), out, Z))
	end
	l.piece = "key"
	key(l, v3(0, 1.6, 10.4), Z, 4.2)
	l.piece = "basket" -- a steel gondola
	block(l, "Olive", v3(3.8, 2.2, 6.4), at(0, -5.2, -0.4))
	block(l, "GunMetal", v3(4.5, 0.5, 7), at(0, -4.1, -0.4))
	block(l, "Ink", v3(3.9, 0.5, 5.2), at(0, -4.8, -0.4)) -- slits down both sides
	block(l, "Worn", v3(3.96, 0.2, 6.5), at(0, -6.1, -0.4))
	lamp(l, face(v3(0, -5.9, -3.6), v3(0, -0.4, -1)), 1.1)
	detail(l, function()
		for i = 0, 3 do
			block(l, "Olive", v3(4, 0.5, 0.3), at(0, -4.8, -2.2 + i * 1.2))
		end
	end)
	for _, x in SIDES do
		for _, z in { -3.3, 2.5 } do
			rod(l, "String", v3(x * 1.9, -4.1, z), v3(x * 2.6, -1.4, z * 1.1), 0.24)
		end
	end
	l.piece = "crew"
	peg(l, at(0, -4.6, -1.9), 1.5, "Olive", "GunMetal")
	peg(l, at(0.3, -4.6, 1.1), 1.4, "GunMetal", "Olive")
	l.piece = "load" -- one enormous marble in a string bag
	local m = v3(0, -8.5, -0.4)
	ball(l, "Ink", v3(4.6, 4.6, 4.6), CFrame.new(m))
	for i, slot in { "Rust", "Orange", "Rust" } do -- swirls
		ball(l, slot, v3(2.6, 4.76, 4.76), CFrame.new(m) * CFrame.Angles(0.5, i * math.pi / 3, 0.35))
	end
	for _, side in SIDES do
		rod(l, "String", v3(side * 1.9, -5.6, -0.4), m + v3(side * 2.2, 0.8, 0), 0.24)
	end
	l.piece = "propeller"
	rod(l, "Silver", v3(0, -5, -3.4), v3(0, -5, -4.7), 0.7)
	l.spin, l.axis = "Propeller", Z
	ball(l, "Gold", v3(1.2, 1.2, 1.3), at(0, -5, -4.9), "Propeller")
	for i = 0, 2 do -- three wooden spoons
		local a = i * math.pi * 2 / 3
		local out = v3(math.sin(a), math.cos(a), 0)
		rod(l, "Wood", v3(0, -5, -4.9), v3(0, -5, -4.9) + out * 1.8, 0.36)
		ball(l, "Wood", v3(1.5, 0.95, 0.36), MeshKit.frame(v3(0, -5, -4.9) + out * 2.1, out))
	end
	l.spin, l.axis = nil, nil
end

-- Things that smash ---------------------------------------------------------------------------------

local function loop(l: List, slot: string, position: Vector3, axis: Vector3, d: number)
	drum(l, slot, position, axis, d, d * 0.36)
	detail(l, function()
		drum(l, "Choc", position, axis, d * 0.4, d * 0.4)
	end)
end

function BUILD.cereal(t: Toy)
	local l = t.list
	l.piece = "front"
	if t.broken then
		block(l, "Orange", v3(7.6, 5.6, 0.3), at(0, 9.1, -1.2))
	else
		block(l, "Orange", v3(7.6, 12, 2.7), at(0, 6, 0))
	end
	block(l, "Yellow", v3(7.7, 1.5, if t.broken then 0.4 else 2.8), at(0, 10.8, if t.broken then -1.2 else 0))
	loop(l, "Cherry", v3(0, 10.8, -1.45), Z, 1.2)
	loop(l, "Green", v3(-2.2, 10.8, -1.45), Z, 1.2)
	loop(l, "Purple", v3(2.2, 10.8, -1.45), Z, 1.2)
	l.piece = "bowl"
	if t.broken then
		block(l, "Orange", v3(7.6, 6, 0.3), at(0, 3.1, -1.2))
	end
	drum(l, "Cherry", v3(0, 7.2, -1.35), Z, 4.6, 0.4) -- one giant loop
	drum(l, "Cream", v3(0, 7.2, -1.35), Z, 2.1, 0.5)
	block(l, "Teal", v3(3.4, 2.4, 0.8), at(0, 1.9, -1.35)) -- the bowl
	for _, side in SIDES do
		tri(l, "Teal", v3(side * 1.68, 3.1, -1.35), v3(side * 3.2, 3.1, -1.35), v3(side * 1.68, 0.7, -1.35), 0.8)
	end
	ball(l, "Cream", v3(6.2, 1.1, 1.3), at(0, 3.2, -1.4))
	detail(l, function()
		for i, slot in { "Yellow", "Cherry", "Green" } do
			loop(l, slot, v3((i - 2) * 1.5, 3.6, -1.95), v3(0.2 * (i - 2), 0.3, -1), 1.1)
		end
	end)
	l.piece = "back"
	if t.broken then
		block(l, "Orange", v3(7.6, 12, 0.3), at(0, 6, 1.2))
		block(l, "Cream", v3(7, 11.4, 0.2), at(0, 6, 1))
	end
	l.piece = "flap"
	block(l, "Orange", v3(7.6, 0.2, 1.9), turned(0, 12.5, -1.7, 38, 0, 0))
	block(l, "Paper", v3(6.8, 0.9, 2.1), at(0, 12, 0))
	if t.broken then
		for k = 1, 3 do
			l.piece = "loops" .. k
			for i = 0, 3 do
				local slot = ({ "Yellow", "Cherry", "Green", "Purple" })[(i + k) % 4 + 1]
				loop(
					l,
					slot,
					v3((k - 2) * 2.4 + math.sin(i * 2) * 0.8, 3 + k * 2 + i * 0.7, math.cos(i * 2.4) * 0.6),
					v3(math.sin(i), 1, math.cos(i * 3)),
					1.3
				)
			end
		end
	end
end

function BUILD.plates(t: Toy)
	local l = t.list
	local rings = { "Teal", "Cherry", "Sky", "Yellow", "Pink", "Teal" }
	for i = 1, 6 do -- a stack that should have been put away
		l.piece = "plate" .. i
		local y = (i - 1) * 0.95
		local up = v3(math.sin(i * 1.9) * 0.035, 1, math.cos(i * 2.3) * 0.035)
		local c = v3(math.sin(i * 2.4) * 0.45, y, math.cos(i * 1.7) * 0.4)
		drum(l, "Cream", c + Y * 0.3, up, 6.4, 0.6)
		drum(l, rings[i], c + Y * 0.72, up, 10.4, 0.3)
		drum(l, "Cream", c + Y * 0.84, up, 9.7, 0.26)
		if i == 6 or t.broken then
			drum(l, rings[i], c + Y * 0.9, up, 7, 0.24)
			drum(l, "Cream", c + Y * 0.94, up, 6.3, 0.24)
		end
	end
	if t.broken then
		for k = 1, 2 do
			l.piece = "shards" .. k
			for i = 0, 2 do
				local a = i * 2 + k
				local c = v3(math.sin(a) * 2, 2 + i * 1.2, math.cos(a) * 2)
				tri(
					l,
					if i == 1 then rings[k] else "Cream",
					c,
					c + v3(math.cos(a), 0.2, math.sin(a)) * 2,
					c + v3(-math.sin(a), 0.4, math.cos(a)) * 1.6,
					0.3
				)
			end
		end
	end
end

function BUILD.toaster(t: Toy)
	local l = t.list
	for i, z in { -1.25, 1.25 } do
		l.piece = "toast" .. i
		local y = if i == 1 then 8.1 else 7.3
		local f = turned(if i == 1 then -0.3 else 0.3, y, z, 0, 0, if i == 1 then 4 else -5)
		block(l, "Crust", v3(6, 4.6, 1), f)
		block(l, "Toast", v3(5.2, 4, 1.12), f)
		for _, side in SIDES do
			drum(l, "Crust", f * v3(side * 1.55, 2.1, 0), Z, 2.88, 0.96)
			drum(l, "Toast", f * v3(side * 1.5, 2, 0), Z, 2.18, 1.06)
		end
	end
	for _, side in SIDES do -- the shell comes apart in two halves
		l.piece = if side < 0 then "shellL" else "shellR"
		block(l, "Teal", v3(4.9, 4, 6), at(side * 2.45, 3.1, 0))
		block(l, "Teal", v3(4.9, 1.6, 4), at(side * 2.45, 5.42, 0))
		for _, z in SIDES do
			rod(l, "Teal", v3(0, 5.18, z * 1.98), v3(side * 4.86, 5.18, z * 1.98), 2)
		end
		drum(l, "Silver", v3(side * 4.9, 3.6, 0), X, 4.4, 0.6)
		block(l, "Silver", v3(4.95, 0.7, 6.2), at(side * 2.47, 0.95, 0))
		for _, z in SIDES do
			drum(l, "Ink", v3(side * 3.6, 0.3, z * 2.1), Y, 1.3, 0.6)
		end
	end
	l.piece = "works"
	for _, z in { -1.25, 1.25 } do
		block(l, "Ink", v3(7, 0.3, 1.5), at(0, 6.15, z))
	end
	if t.broken then
		for i = 0, 3 do
			rod(l, "Orange", v3(-3, 1.8 + i, 0), v3(3, 1.8 + i, 0), 0.3)
		end
	end
	l.piece = "lever"
	rod(l, "Cream", v3(5.2, 4.6, 0), v3(6.1, 4.6, 0), 0.6)
	block(l, "Cherry", v3(0.9, 0.9, 2.1), at(6.2, 4.6, 0))
	for i, slot in { "Cream", "Yellow" } do -- dials
		drum(l, slot, v3((i - 1.5) * 3.4, 2.9, -3.1), Z, 1.5, 0.5)
		detail(l, function()
			block(l, "Ink", v3(0.2, 0.7, 0.6), turned((i - 1.5) * 3.4, 3.1, -3.12, 0, 0, i * 40))
		end)
	end
end

-- Somebody is still in there.
function BUILD.jamjar(t: Toy)
	local l = t.list
	l.piece = "jam"
	drum(l, "Jam", v3(0, 0.8, 0), Y, 4.3, 1.2)
	l.piece = "pilot"
	local f = at(0, 1.2, 0)
	drum(l, "Team", f * v3(0, 0.75, 0), Y, 1.5, 1.5)
	for _, side in SIDES do -- hands on the glass
		rod(l, "Team", v3(side * 0.7, 2.4, 0), v3(side * 1.25, 3.3, -1.2), 0.44)
		ball(l, "Skin", v3(0.6, 0.6, 0.4), at(side * 1.28, 3.4, -1.4))
	end
	ball(l, "WoodDark", v3(2.1, 2.1, 2.1), at(0, 3.55, 0.1))
	ball(l, "Skin", v3(1.75, 1.7, 1.7), at(0, 3.4, -0.32))
	for _, side in SIDES do
		drum(l, "Brass", v3(side * 0.4, 3.62, -1.1), Z, 0.74, 0.3)
		drum(l, "Ink", v3(side * 0.4, 3.62, -1.14), Z, 0.54, 0.36)
	end
	detail(l, function()
		ball(l, "Ink", v3(0.4, 0.5, 0.3), at(0, 2.95, -1.1))
	end)
	l.piece = "glass"
	if t.broken then
		for i = 0, 5 do
			l.piece = if i % 2 == 0 then "glassA" else "glassB"
			local a = i * math.pi / 3
			local c = v3(math.sin(a) * 2.4, 1 + (i % 2) * 2, math.cos(a) * 2.4)
			local side = v3(math.cos(a), 0, -math.sin(a))
			tri(l, "Jar", c, c + side * 2.2, c + Y * 3, 0.24)
		end
	else
		drum(l, "Jar", v3(0, 2.85, 0), Y, 5, 5.3)
		drum(l, "Jar", v3(0, 0.12, 0), Y, 4.6, 0.24)
	end
	l.piece = "lid"
	drum(l, "Cherry", v3(0, 5.9, 0), Y, 4.8, 1)
	drum(l, "Cream", v3(0, 5.9, 0), Y, 4.95, 0.34)
	drum(l, "Cream", v3(0, 6.42, 0), Y, 3, 0.14)
	for i = 0, 2 do -- air holes, thank goodness
		drum(l, "Ink", v3(math.sin(i * 2.1) * 0.7, 6.46, math.cos(i * 2.1) * 0.7), Y, 0.4, 0.14)
	end
end

function BUILD.duck(t: Toy)
	local l = t.list
	l.piece = "body"
	ball(l, "Duck", v3(5.6, 4.5, 6.9), at(0, 2.25, 0.4))
	ball(l, "Duck", v3(4.4, 3.6, 3.6), at(0, 2.9, -1.1))
	drum(l, "Duck", v3(0, 0.35, 0.4), Y, 3.9, 0.7)
	l.piece = "tail"
	ball(l, "Duck", v3(2.6, 1.4, 3.2), turned(0, 3.6, 3.3, 42, 0, 0))
	for _, side in SIDES do
		l.piece = if side < 0 then "wingL" else "wingR"
		ball(l, "Duck", v3(1.1, 2.4, 4), turned(side * 2.7, 2.8, 0.8, 16, 0, side * -14))
		ball(l, "Duck", v3(0.9, 1.4, 2.2), turned(side * 2.75, 3.5, 2.3, 34, side * -8, 0))
	end
	l.piece = "head"
	ball(l, "Duck", v3(4, 3.9, 3.9), at(0, 5.7, -1.5))
	ball(l, "Duck", v3(0.9, 1.7, 1), turned(0, 7.7, -1.1, -28, 0, 0)) -- tuft
	for _, side in SIDES do
		ball(l, "Ink", v3(0.62, 0.85, 0.3), face(v3(side * 1.08, 6.3, -3.12), v3(side * 0.5, 0.15, -1))) -- painted on
	end
	l.piece = "beak"
	ball(l, "Orange", v3(2.4, 0.75, 2.2), turned(0, 5.55, -3.6, 10, 0, 0))
	ball(l, "Orange", v3(1.9, 0.6, 1.6), turned(0, 5.0, -3.4, -10, 0, 0))
end

local function corn(l: List, position: Vector3, i: number)
	local f = CFrame.new(position) * CFrame.Angles(i, i * 2, i * 0.7)
	ball(l, if i % 5 == 1 then "Yellow" else "Popcorn", v3(1.8, 1.6, 1.7), f)
	ball(l, "Cream", v3(1.4, 1.4, 1.4), f * at(0.65, 0.3, 0.2))
end

function BUILD.popcorn(t: Toy)
	local l = t.list
	l.piece = "bowl"
	for i, slot in { "Cherry", "Cream", "Cherry", "Cream", "Cherry" } do
		drum(l, slot, v3(0, 0.45 + (i - 1) * 0.9, 0), Y, ({ 6.4, 8, 9.2, 10.1, 10.8 })[i], 0.92)
	end
	drum(l, "Popcorn", v3(0, 4.5, 0), Y, 10.1, 0.4)
	for i = 0, 15 do
		l.piece = "corn" .. (i % 4 + 1)
		local r = math.sqrt((i + 0.4) / 16) * 4.3
		local a = i * 2.4
		corn(l, v3(math.sin(a) * r, 6.6 - r * r * 0.1, math.cos(a) * r), i)
	end
end

function BUILD.books(t: Toy)
	local l = t.list
	local row = {
		{ "Cherry", 2.6, 10.4 },
		{ "Teal", 1.8, 9 },
		{ "Yellow", 2.8, 11 },
		{ "Purple", 2, 9.6 },
		{ "Green", 2.4, 10.2 },
		{ "Orange", 2.1, 9.2 },
	}
	local x = -8
	for i, b in row do
		l.piece = "book" .. i
		local slot, w, h = b[1] :: string, b[2] :: number, b[3] :: number
		local f = at(x + w / 2, h / 2, 0)
		if i == #row then -- the last one leans
			f = at(x + 0.25, 0, 0) * CFrame.Angles(0, 0, math.rad(13)) * at(w / 2 + 0.2, h / 2, 0)
		end
		x += w + 0.08
		for _, side in SIDES do
			block(l, slot, v3(0.3, h, 7.2), f * at(side * (w / 2 - 0.15), 0, 0))
		end
		rod(l, slot, f * v3(0, 0.03 - h / 2, -3.2), f * v3(0, h / 2 - 0.03, -3.2), w - 0.03)
		block(l, "Paper", v3(w - 0.5, h - 0.7, 6.4), f * at(0, 0, 0.2))
		detail(l, function()
			local band = if slot == "Yellow" then "Cherry" else "Gold"
			rod(l, band, f * v3(0, h * 0.28, -3.24), f * v3(0, h * 0.36, -3.24), w + 0.1)
			rod(l, band, f * v3(0, -h * 0.36, -3.24), f * v3(0, -h * 0.28, -3.24), w + 0.1)
		end)
	end
end

-- The one behind the reading chair, life size: 71 tall.
function BUILD.floorlamp(t: Toy)
	local l = t.list
	l.piece = "foot"
	drum(l, "Gold", v3(0, 0.7, 0), Y, 14, 1.4)
	drum(l, "Brass", v3(0, 1.9, 0), Y, 10, 1)
	l.piece = "pole"
	rod(l, "Brass", v3(0, 2, 0), v3(0, 70, 0), 1.6)
	ball(l, "Teal", v3(5, 7, 5), at(0, 30, 0))
	ball(l, "Gold", v3(2.6, 2.6, 2.6), at(0, 70.4, 0))
	l.piece = "bulb"
	ball(l, "Glow", v3(5, 6, 5), at(0, 58, 0))
	l.piece = "shade"
	drum(l, "Shade", v3(0, 62.4, 0), Y, 21.4, 13)
	drum(l, "Glow", v3(0, 55.8, 0), Y, 20, 0.3)
	drum(l, "Cherry", v3(0, 56.6, 0), Y, 22.4, 1.4)
	drum(l, "Cherry", v3(0, 68.6, 0), Y, 22.4, 1.2)
	l.piece = "chain"
	rod(l, "Brass", v3(6, 55.6, -5), v3(6, 48, -5), 0.3)
	ball(l, "Brass", v3(1.6, 1.6, 1.6), at(6, 47.6, -5))
end

function BUILD.lamp(t: Toy)
	local l = t.list
	l.piece = "foot"
	drum(l, "WoodDark", v3(0, 0.4, 0), Y, 7, 0.8)
	drum(l, "Gold", v3(0, 0.95, 0), Y, 5.6, 0.4)
	l.piece = "vase"
	ball(l, "Teal", v3(6, 6.4, 6), at(0, 4, 0))
	drum(l, "Cream", v3(0, 4, 0), Y, 6.1, 0.9)
	drum(l, "Teal", v3(0, 7.2, 0), Y, 2.4, 1)
	drum(l, "Gold", v3(0, 7.8, 0), Y, 2.7, 0.4)
	l.piece = "stem"
	rod(l, "Brass", v3(0, 7.8, 0), v3(0, 18, 0), 0.6)
	ball(l, "Brass", v3(1.2, 1.2, 1.2), at(0, 18.4, 0))
	l.piece = "bulb"
	ball(l, "Glow", v3(3, 3.6, 3), at(0, 11.4, 0))
	l.piece = "shade"
	drum(l, "Shade", v3(0, 13.4, 0), Y, 11.4, 7.4)
	drum(l, "Glow", v3(0, 9.62, 0), Y, 10.6, 0.2)
	drum(l, "Cherry", v3(0, 10.1, 0), Y, 11.8, 0.8)
	drum(l, "Cherry", v3(0, 16.8, 0), Y, 11.8, 0.7)
	l.piece = "chain"
	rod(l, "Brass", v3(3, 9.6, -2.4), v3(3, 6.8, -2.4), 0.16)
	ball(l, "Brass", v3(0.8, 0.8, 0.8), at(3, 6.6, -2.4))
end

function BUILD.cushion(t: Toy)
	local l = t.list
	if t.broken then -- a proper feather explosion
		for i = 0, 1 do
			l.piece = "cloth" .. (i + 1)
			ball(l, "Cloth", v3(9, 3.4, 16), turned(i * 9 - 4.5, 2.6, 0, 0, 0, 20 - i * 40))
		end
		for k = 1, 5 do
			l.piece = "feathers" .. k
			for i = 0, 2 do
				local a = k * 1.3 + i * 2
				local c = v3(math.sin(k * 1.26) * 4, 3 + i * 0.5, math.cos(k * 1.26) * 4) + v3(math.sin(a), 0, math.cos(a)) * 1.1
				ball(l, "Feather", v3(0.9, 0.5, 3), CFrame.new(c) * CFrame.Angles(i * 0.4, a, 0.3))
			end
		end
	else
		l.piece = "cloth1"
		ball(l, "Cloth", v3(16.6, 6.6, 16.6), at(0, 3.1, 0))
		block(l, "Cloth", v3(13.4, 3.4, 13.4), at(0, 3, 0))
		for i = 0, 3 do -- soft round edges, a tassel on each corner
			local f = at(0, 3, 0) * CFrame.Angles(0, i * math.pi / 2, 0)
			rod(l, "Cloth", f * v3(-6.7, 0, 6.7), f * v3(6.7, 0, 6.7), 3.36)
			ball(l, "Cloth", v3(3.5, 3.4, 3.5), f * at(6.7, 0, 6.7))
			ball(l, "ClothTrim", v3(2, 2, 2), f * at(8.3, 0, 8.3))
			local spot = onBall(v3(0, 3.1, 0), v3(16.6, 6.6, 16.6), f:VectorToWorldSpace(v3(1, 0.72, 0)))
			drum(l, "ClothTrim", spot.Position, spot.ZVector, 2.6, 0.3)
		end
	end
	l.piece = "button"
	drum(l, "ClothTrim", v3(0, 6.4, 0), Y, 2, 0.4)
end

function BUILD.teapot(t: Toy)
	local l = t.list
	l.piece = "pot"
	ball(l, "Sky", v3(8, 6.8, 8), at(0, 3.7, 0))
	drum(l, "Cream", v3(0, 0.4, 0), Y, 5, 0.8)
	drum(l, "Cream", v3(0, 3.9, 0), Y, 8.12, 0.7)
	l.piece = "lid"
	drum(l, "Cream", v3(0, 6.75, 0), Y, 5, 0.4)
	ball(l, "Sky", v3(4.6, 2, 4.6), at(0, 6.9, 0))
	ball(l, "Cherry", v3(1.4, 1.4, 1.4), at(0, 8.4, 0))
	l.piece = "spout"
	horn(l, "Sky", v3(3, 2.6, 0), v3(5.6, 5.4, 0), 2.4, 1.4, 3)
	rod(l, "Cream", v3(5.45, 5.2, 0), v3(5.95, 5.8, 0), 1.6)
	drum(l, "Ink", v3(5.98, 5.84, 0), v3(0.5, 0.6, 0), 1.1, 0.1)
	l.piece = "handle"
	local pts = { v3(-3.3, 5.4, 0), v3(-5.4, 5.8, 0), v3(-6.3, 4.2, 0), v3(-5.5, 2.4, 0), v3(-3.5, 2, 0) }
	for i = 1, #pts - 1 do
		rod(l, "Cream", pts[i], pts[i + 1], 0.95)
		if i > 1 then
			ball(l, "Cream", v3(0.95, 0.95, 0.95), CFrame.new(pts[i]))
		end
	end
	if t.broken then
		l.piece = "tea"
		for i = 0, 3 do
			ball(l, "Choc", v3(1.4, 1.1, 1.4) * (1 - i * 0.14), at(math.sin(i * 2) * 1.4, 2 + i, math.cos(i * 2) * 1.4))
		end
	end
end

function BUILD.fruitbowl(t: Toy)
	local l = t.list
	l.piece = "bowl"
	drum(l, "Purple", v3(0, 0.4, 0), Y, 5.6, 0.8)
	for i = 0, 3 do
		drum(l, if i == 2 then "Yellow" else "Purple", v3(0, 1.2 + i * 0.85, 0), Y, ({ 8, 9.8, 11.2, 12 })[i + 1], 0.87)
	end
	drum(l, "Ink", v3(0, 4.16, 0), Y, 11.2, 0.14)
	l.piece = "apple"
	ball(l, "Cherry", v3(4.4, 4.1, 4.4), at(-2.7, 5.6, -1.9))
	rod(l, "WoodDark", v3(-2.7, 7.4, -1.9), v3(-2.4, 8.5, -1.9), 0.34)
	ball(l, "Green", v3(1.7, 0.4, 0.9), turned(-1.7, 8.2, -1.9, 0, 0, 24))
	l.piece = "orange"
	ball(l, "Orange", v3(4.3, 4.2, 4.3), at(2.4, 5.6, -2.2))
	ball(l, "Green", v3(0.8, 0.5, 0.8), at(2.4, 7.7, -2.2))
	l.piece = "pear"
	ball(l, "Green", v3(3.8, 3.8, 3.8), at(-2.4, 5.5, 2.5))
	ball(l, "Green", v3(2.4, 3.6, 2.4), at(-2.2, 7.3, 2.4))
	rod(l, "WoodDark", v3(-2.2, 8.8, 2.4), v3(-1.9, 9.8, 2.4), 0.3)
	l.piece = "bananas"
	for i = 0, 1 do
		local pts = { v3(0.6, 9, 0.8 + i * 1.3), v3(2.6, 8.5, 1.2 + i * 1.3), v3(4.4, 7.1, 1.4 + i * 1.3), v3(5.4, 5, 1.4 + i * 1.3) }
		for k = 1, 3 do
			rod(l, "Yellow", pts[k], pts[k + 1], 1.5)
			ball(l, "Yellow", v3(1.5, 1.5, 1.5), CFrame.new(pts[k + 1]))
		end
	end
	rod(l, "Choc", v3(-0.1, 9.1, 0.9), v3(0.8, 9, 1.6), 1)
	l.piece = "grapes"
	for i = 0, 6 do
		local a = i * 0.9
		ball(
			l,
			"Purple",
			v3(1.5, 1.5, 1.5),
			at(math.sin(a) * 1.1 + 0.1, 5.9 - i * 0.12 + (if i == 0 then 0.8 else 0), -4 + math.cos(a) * 0.9)
		)
	end
end

function BUILD.alarm(t: Toy)
	local l = t.list
	l.piece = "case"
	drum(l, "Cherry", v3(0, 4.1, 0), Z, 6.6, 3)
	drum(l, "Gold", v3(0, 4.1, -1.45), Z, 6.8, 0.5)
	for _, side in SIDES do
		rod(l, "Gold", v3(side * 1.7, 1.6, 0), v3(side * 2.4, 0.3, 0), 0.7)
		ball(l, "Gold", v3(1, 0.8, 1), at(side * 2.45, 0.4, 0))
	end
	l.piece = "dial"
	drum(l, "Cream", v3(0, 4.1, -1.6), Z, 5.8, 0.5)
	for i = 0, 11 do
		l.detail = i % 3 ~= 0
		local a = i * math.pi / 6
		block(l, "Ink", v3(0.24, if l.detail then 0.4 else 0.75, 0.2), at(0, 4.1, -1.82) * CFrame.Angles(0, 0, a) * at(0, 2.4, 0))
		l.detail = false
	end
	l.piece = "hands"
	rod(l, "Ink", v3(0, 4.1, -2.15), v3(1.2, 5.1, -2.15), 0.34)
	rod(l, "Ink", v3(0, 4.1, -2.15), v3(-1.9, 5.2, -2.15), 0.26)
	drum(l, "Brass", v3(0, 4.1, -2.2), Z, 0.7, 0.4)
	for _, side in SIDES do
		l.piece = if side < 0 then "bellL" else "bellR"
		local up = v3(side * 0.62, 1, 0).Unit
		local c = v3(side * 2.15, 7.4, 0)
		rod(l, "Brass", c - up * 1.1, c + up * 1.1, 0.4)
		ball(l, "Gold", v3(1.9, 3.4, 3.4), MeshKit.frame(c + up * 0.1, up))
		drum(l, "Gold", c - up * 0.1, up, 3.4, 0.4)
		ball(l, "Brass", v3(0.6, 0.6, 0.6), CFrame.new(c + up * 1.2))
	end
	l.piece = "hammer"
	rod(l, "Silver", v3(0, 7, 0), v3(0, 8.8, 0), 0.34)
	block(l, "Silver", v3(1.7, 0.8, 0.8), at(0, 8.8, 0))
	l.piece = "key"
	key(l, v3(0, 4.1, 1.5), Z, 1.8)
end

-- The collectible -----------------------------------------------------------------------------------

-- A fat battery with a lightning flash. Origin in the middle.
function BUILD.battery(t: Toy)
	local l = t.list
	local f = CFrame.Angles(0, 0, math.rad(-16))
	local up = f.YVector
	l.piece = "case"
	drum(l, "Green", f * v3(0, -0.2, 0), up, 3, 3.4)
	drum(l, "Glow", f * v3(0, 1.45, 0), up, 3.24, 0.4)
	drum(l, "Glow", f * v3(0, -1.85, 0), up, 3.24, 0.4)
	drum(l, "Ink", f * v3(0, -2.2, 0), up, 2.9, 0.4)
	for _, side in SIDES do -- the flash, front and back
		local z = side * 1.2
		tri(l, "Cream", f * v3(0.2, -0.45, z), f * v3(-0.95, -0.45, z), f * v3(0.2, 1.2, z), 0.9)
		tri(l, "Cream", f * v3(-0.2, 0.05, z), f * v3(0.95, 0.05, z), f * v3(-0.2, -1.6, z), 0.96)
	end
	l.piece = "cap"
	drum(l, "BoltGold", f * v3(0, 1.95, 0), up, 2.9, 0.7)
	drum(l, "Silver", f * v3(0, 2.5, 0), up, 1.3, 0.7)
end

-- Neutral and job things ----------------------------------------------------------------------------

-- Nobody's: a goldfish that somebody filled with gas. Origin in the middle.
function BUILD.blimp(t: Toy)
	local l = t.list
	local c, size = v3(0, 1.4, 0), v3(12, 12.4, 19)
	l.piece = "balloon"
	ball(l, "Orange", size, CFrame.new(c))
	for i, z in { -2.6, 1.6, 5.4 } do
		local f = z / 9.5
		drum(l, "Cream", v3(0, 1.4, z), Z, 12.16 * math.sqrt(1 - f * f) + 0.14, 1.5 - i * 0.2)
	end
	for _, side in SIDES do
		local f = onBall(c, size, v3(side * 0.62, 0.24, -1)) -- portholes where a fish would look out
		drum(l, "Brass", f.Position, f.ZVector, 2.6, 0.5)
		drum(l, "Ink", f.Position, f.ZVector, 1.9, 0.64)
	end
	local lip = onBall(c, size, v3(0, -0.12, -1))
	rod(l, "Brass", lip * v3(-1.5, 0, 0), lip * v3(1.5, 0, 0), 0.6) -- the seam of its jaw
	ball(l, "Brass", v3(1, 1, 0.8), onBall(c, size, v3(0, 0.1, -1)))
	l.piece = "tail"
	for _, side in SIDES do
		ball(l, "Yellow", v3(0.7, 6.4, 3.4), turned(0, 1.4 + side * 2.4, 11, side * -36, 0, 0))
	end
	ball(l, "Yellow", v3(0.6, 4.4, 7.4), turned(0, 7.6, 1.6, 14, 0, 0)) -- back fin
	for _, side in SIDES do
		l.piece = if side < 0 then "finL" else "finR"
		ball(l, "Yellow", v3(4.4, 0.6, 3), turned(side * 7, 0.6, -0.6, 0, side * -26, side * -24))
	end
	l.piece = "cup" -- the crew sits in a teacup
	drum(l, "Sky", v3(0, -7.4, 0), Y, 4.4, 2.6)
	drum(l, "Cream", v3(0, -6.2, 0), Y, 4.8, 0.5)
	drum(l, "Cream", v3(0, -8.8, 0), Y, 6.4, 0.4)
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.78
		rod(l, "String", v3(math.sin(a) * 2.2, -6.2, math.cos(a) * 2.2), v3(math.sin(a) * 3, -3, math.cos(a) * 3), 0.24)
	end
	l.piece = "crew"
	peg(l, at(0, -7, -0.4), 1.6, "Purple", "Yellow")
	l.piece = "propeller"
	rod(l, "Silver", v3(0, -7.4, 2), v3(0, -7.4, 3.5), 0.6)
	l.spin, l.axis = "Propeller", Z
	ball(l, "Gold", v3(1, 1, 1.1), at(0, -7.4, 3.7), "Propeller")
	for _, side in SIDES do
		ball(l, "Wood", v3(2.4, 0.9, 0.34), at(side * 1.5, -7.4, 3.7))
	end
	l.spin, l.axis = nil, nil
end

-- Cushions round a base. Same origin and scale as "base": put it at the base's own CFrame.
function BUILD.pillows(t: Toy)
	local l = t.list
	local n = 0
	local function pillow(x: number, z: number, yaw: number)
		n += 1
		l.piece = "pillow" .. n
		local slot = ({ "TeamCloth", "Feather", "ClothTrim" })[n % 3 + 1]
		local trim = if slot == "ClothTrim" then "Feather" else "ClothTrim"
		local f = turned(x, 6.8, z, 0, yaw, 0) * CFrame.Angles(math.rad(-14), 0, math.rad((n % 3 - 1) * 5))
		ball(l, slot, v3(17.4, 15, 6.2), f)
		block(l, slot, v3(11.8, 10, 4.4), f)
		detail(l, function()
			for _, side in SIDES do
				ball(l, trim, v3(1.8, 1.8, 1.8), f * at(side * 6, 5.2, 0))
			end
		end)
		drum(l, trim, f * v3(0, 0, -3), f.ZVector, 1.9, 0.6)
	end
	for i = -1, 1 do
		pillow(i * 17.5, -21.5, 0)
	end
	for i = 0, 1 do
		pillow(-29, -8.6 + i * 17, 90)
		pillow(29, -8.6 + i * 17, -90)
	end
	for i = -1, 1 do
		pillow(i * 17.5, 21.5, 180)
	end
end

-- The other team's secret plan of their fort. Origin in the middle, faces -Z and +Z.
function BUILD.plan(t: Toy)
	local l = t.list
	l.piece = "sheet"
	block(l, "Blueprint", v3(13.4, 9.4, 0.3), at(0, 0, 0))
	block(l, "Cream", v3(12.6, 0.24, 0.4), at(0, 4.2, 0))
	block(l, "Cream", v3(12.6, 0.24, 0.4), at(0, -4.2, 0))
	l.piece = "drawing" -- a fort, in chalk
	local lines = 0
	local function line(x: number, y: number, w: number, h: number, tilt: number?)
		lines += 1 -- a hair thicker each time, so crossings do not flicker
		block(l, "Cream", v3(w, h, 0.4 + lines * 0.02), turned(x, y, 0, 0, 0, tilt or 0))
	end
	line(0, -2.9, 9.4, 0.36)
	line(-1.9, -0.9, 0.36, 4)
	line(1.9, -0.9, 0.36, 4)
	line(0, 1, 4.6, 0.36)
	line(-4, -1.6, 0.36, 2.8)
	line(4, -1.6, 0.36, 2.8)
	line(-3, -0.2, 2.3, 0.36)
	line(3, -0.2, 2.3, 0.36)
	line(0, 2.1, 0.3, 2.2)
	tri(l, "Yellow", v3(0.1, 3.2, 0), v3(2.2, 3.2, 0), v3(0.1, 1.9, 0), 0.5)
	for _, side in SIDES do -- X marks the loose brick
		block(l, "Cherry", v3(2, 0.44, 0.56), turned(0, -1.1, 0, 0, 0, side * 45))
	end
	l.piece = "rolls"
	for _, side in SIDES do
		rod(l, "Blueprint", v3(side * 6.9, -4.9, 0), v3(side * 6.9, 4.9, 0), 1.6)
		for _, up in SIDES do
			ball(l, "Gold", v3(1.2, 1, 1.2), at(side * 6.9, up * 5.2, 0))
		end
	end
	l.piece = "seal"
	badge(l, t.team, face(v3(4.4, -3.5, -0.1), -Z), 2.5, 0.8)
	drum(l, "Team", v3(4.4, -3.5, 0.1), Z, 3.3, 0.6)
end

-- Toast, on its way. Origin in the middle, lies flat.
function BUILD.slice(t: Toy)
	local l = t.list
	local f = CFrame.Angles(math.rad(-90), 0, 0)
	l.piece = "bread"
	block(l, "Crust", v3(6, 4.8, 1.1), f * at(0, -0.6, 0))
	block(l, "Toast", v3(5.2, 4.2, 1.24), f * at(0, -0.6, 0))
	for _, side in SIDES do
		drum(l, "Crust", f * v3(side * 1.55, 1.7, 0), Y, 2.9, 1.06)
		drum(l, "Toast", f * v3(side * 1.5, 1.6, 0), Y, 2.2, 1.18)
	end
	l.piece = "butter"
	block(l, "Yellow", v3(1.7, 1.5, 0.5), f * at(0.2, -1.6, 0.7) * CFrame.Angles(0, 0, 0.4))
end

-- A paddling pool, 52 across; the water is 5.4 up.
function BUILD.pool(t: Toy)
	local l = t.list
	local colors = { "Cherry", "Cream", "Yellow", "Cream", "Teal", "Cream" }
	local n = 18
	l.piece = "water"
	drum(l, "Water", v3(0, 2.8, 0), Y, 47.6, 5.2)
	detail(l, function()
		for i = 0, 2 do -- ripples
			local a = i * 2.1
			drum(l, "Foam", v3(math.sin(a) * 9, 5.42, math.cos(a) * 9), Y, 4.4 - i * 0.7, 0.08)
			drum(l, "Water", v3(math.sin(a) * 9, 5.45, math.cos(a) * 9), Y, 3.6 - i * 0.7, 0.08)
		end
	end)
	for ring = 0, 1 do
		for i = 0, n - 1 do
			l.piece = "wall" .. (i // 3 + 1)
			local a, b = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
			local r = 23.9 + ring * 0.2
			local y = 2 + ring * 3.2
			l.detail = false
			rod(l, colors[(i // 1 + ring) % 6 + 1], v3(math.sin(a) * r, y, math.cos(a) * r), v3(math.sin(b) * r, y, math.cos(b) * r), 3.9)
		end
	end
end

-- The pilot from the jam jar, free at last, hanging from a hanky. Origin in the middle.
function BUILD.pilot(t: Toy)
	local l = t.list
	l.piece = "pilot"
	drum(l, "Olive", v3(0, -3.4, 0), Y, 2.6, 2.8)
	ball(l, "Olive", v3(2.6, 1.6, 2.6), at(0, -2, 0))
	for _, side in SIDES do
		ball(l, "Ink", v3(1.1, 0.9, 1.7), at(side * 0.7, -5, -0.3))
		rod(l, "Olive", v3(side * 1.1, -2.4, 0), v3(side * 2.6, -0.6, -0.3), 0.8)
		ball(l, "Skin", v3(1.1, 1.1, 1.1), at(side * 2.7, -0.4, -0.3))
		drum(l, "Brass", v3(side * 0.68, 0.15, -1.75), Z, 1.24, 0.5)
		drum(l, "Ink", v3(side * 0.68, 0.15, -1.82), Z, 0.9, 0.6)
	end
	ball(l, "WoodDark", v3(3.6, 3.5, 3.5), at(0, -0.1, 0.2))
	ball(l, "Skin", v3(3, 2.9, 2.9), at(0, -0.3, -0.45))
	rod(l, "Cherry", v3(-1, -1.6, 0.6), v3(-2.6, -1.8, 2.6), 0.8) -- scarf
	drum(l, "Cherry", v3(0, -1.6, 0), Y, 2.4, 0.6)
	l.piece = "hanky"
	ball(l, "Cream", v3(9, 3.6, 9), at(0, 5, 0))
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.785
		local spot = onBall(v3(0, 5, 0), v3(9, 3.6, 9), v3(math.sin(a), 0.62, math.cos(a)))
		drum(l, "Cherry", spot.Position, spot.ZVector, 1.9, 0.3)
		rod(l, "String", v3(math.sin(a) * 4.1, 4.8, math.cos(a) * 4.1), v3(math.sin(a) * 1.4, 0, math.cos(a) * 1.4), 0.18)
	end
end

-- What the cork gun and the tanks shoot. Flies nose first.
function BUILD.cork(t: Toy)
	local l = t.list
	l.piece = "cork"
	horn(l, "Cork", v3(0, 0, -1.1), v3(0, 0, 1.1), 2, 1.5, 2)
	drum(l, "Cherry", v3(0, 0, -1.15), Z, 1.6, 0.2)
	rod(l, "String", v3(0, 0, 1.1), v3(0, 0.3, 2.6), 0.24)
end

-- More things that smash ----------------------------------------------------------------------------

function BUILD.vase(t: Toy)
	local l = t.list
	l.piece = "pot"
	drum(l, "Cream", v3(0, 0.4, 0), Y, 3.8, 0.8)
	ball(l, "Sky", v3(6.6, 7, 6.6), at(0, 3.8, 0))
	drum(l, "Cream", v3(0, 3.8, 0), Y, 6.74, 1)
	l.piece = "neck"
	drum(l, "Sky", v3(0, 7.6, 0), Y, 3, 1.8)
	drum(l, "Cream", v3(0, 8.6, 0), Y, 4, 0.6)
	for i, slot in { "Pink", "Yellow", "Purple", "Orange", "Cherry" } do
		l.piece = "flower" .. i
		local a = i * 1.257
		local r = if i == 5 then 0 else 2.6
		local tip = v3(math.sin(a) * r, 12.6 + (i % 2) * 1.4 + (if i == 5 then 1.4 else 0), math.cos(a) * r)
		rod(l, "Green", v3(0, 7.6, 0), tip, 0.4)
		local f = face(tip, v3(tip.X, 3, tip.Z - 2.6))
		for k = 0, 2 do -- three long petals crossed make six
			ball(l, slot, v3(3.4, 1.2, 0.7), f * CFrame.Angles(0, 0, k * math.pi / 3))
		end
		ball(l, if slot == "Yellow" then "Orange" else "Yellow", v3(1.2, 1.2, 0.9), f * at(0, 0, 0.3))
	end
end

function BUILD.can(t: Toy)
	local l = t.list
	l.piece = "body"
	drum(l, "Green", v3(0, 3.3, 0), Y, 7, 6.4)
	drum(l, "Yellow", v3(0, 0.4, 0), Y, 7.4, 0.8)
	drum(l, "Yellow", v3(0, 6.4, 0), Y, 7.3, 0.6)
	drum(l, "Water", v3(0, 6.7, 0), Y, 6.2, 0.14)
	l.piece = "spout"
	horn(l, "Green", v3(-3, 1.6, 0), v3(-7.2, 6.8, 0), 1.9, 1.1, 3)
	l.piece = "rose"
	drum(l, "Yellow", v3(-7.5, 7.2, 0), v3(-0.62, 0.78, 0), 3, 0.9)
	detail(l, function()
		for i = 0, 3 do
			local f = MeshKit.frame(v3(-7.78, 7.55, 0), v3(-0.62, 0.78, 0))
			drum(l, "Ink", f * v3(0.02, math.sin(i * 1.57) * 0.8, math.cos(i * 1.57) * 0.8), f.XVector, 0.4, 0.14)
		end
	end)
	l.piece = "handle"
	local pts = { v3(2.4, 6.4, 0), v3(3.4, 9.2, 0), v3(6, 8.6, 0), v3(6.6, 5, 0), v3(3.4, 1.8, 0) }
	for i = 1, #pts - 1 do
		rod(l, "Yellow", pts[i], pts[i + 1], 0.9)
		ball(l, "Yellow", v3(0.9, 0.9, 0.9), CFrame.new(pts[i + 1]))
	end
	if t.broken then
		l.piece = "splash"
		for i = 0, 4 do
			ball(l, "Water", v3(1.3, 1.7, 1.3) * (1 - i * 0.1), at(math.sin(i * 2) * 1.6, 7.6 + i * 0.6, math.cos(i * 2) * 1.6))
		end
	end
end

function BUILD.hats(t: Toy)
	local l = t.list
	l.piece = "straw"
	drum(l, "Popcorn", v3(0, 0.3, 0), Y, 11, 0.6)
	drum(l, "Popcorn", v3(0, 1.8, 0), Y, 7, 2.8)
	drum(l, "Cherry", v3(0, 1.3, 0), Y, 7.14, 1.1)
	l.piece = "topper"
	drum(l, "Ink", turned(0.3, 3.5, 0, 0, 0, 3).Position, v3(-0.05, 1, 0), 9, 0.5)
	drum(l, "Ink", v3(0.2, 6.4, 0), v3(-0.05, 1, 0), 6, 5.6)
	drum(l, "Purple", v3(0.25, 4.5, 0), v3(-0.05, 1, 0), 6.14, 1.3)
	l.piece = "bobble"
	ball(l, "Teal", v3(6, 6, 6), at(-0.1, 10, 0))
	drum(l, "Cream", v3(0, 9.6, 0), Y, 6.4, 1.3)
	ball(l, "Cream", v3(2.4, 2.4, 2.4), at(-0.2, 13.4, 0))
	l.piece = "party"
	horn(l, "Pink", v3(6.6, 0, -1.4), v3(6.6, 5.6, -1.4), 4, 0.6, 8)
	ball(l, "Yellow", v3(1.5, 1.5, 1.5), at(6.6, 5.9, -1.4))
	detail(l, function()
		for i = 0, 2 do
			ball(l, "Yellow", v3(0.8, 0.8, 0.5), at(6.6 + (i - 1) * 0.8, 1 + i * 0.9, -3.15 + i * 0.38))
		end
	end)
end

function BUILD.parcels(t: Toy)
	local l = t.list
	local rows = {
		{ v3(9, 6, 8), v3(0, 3, 0), 6, "Cherry", "Cream" },
		{ v3(6.4, 4.6, 6), v3(-0.8, 8.3, 0.2), -14, "Teal", "Yellow" },
		{ v3(4, 3.2, 4), v3(-0.5, 12.2, 0), 22, "Purple", "Pink" },
		{ v3(4.8, 4.4, 4.8), v3(7.4, 2.2, -1.4), -20, "Yellow", "Cherry" },
	}
	for i, r in rows do
		l.piece = "parcel" .. i
		local s, p = r[1] :: Vector3, r[2] :: Vector3
		local slot, tape = r[4] :: string, r[5] :: string
		local f = CFrame.new(p) * CFrame.Angles(0, math.rad(r[3] :: number), 0)
		block(l, slot, s, f)
		block(l, tape, v3(s.X * 0.17, s.Y + 0.16, s.Z + 0.16), f)
		block(l, tape, v3(s.X + 0.16, s.Y + 0.14, s.Z * 0.17), f)
		if i ~= 1 then -- the top ones have a bow
			for _, side in SIDES do
				ball(l, tape, v3(1.9, 0.9, 1.1), f * at(side * 0.9, s.Y / 2 + 0.5, 0) * CFrame.Angles(0, 0, side * 0.4))
			end
		end
	end
	if t.broken then
		for k = 1, 2 do
			l.piece = "paper" .. k
			for i = 0, 3 do
				local slot = ({ "Cherry", "Yellow", "Teal", "Pink" })[(i + k) % 4 + 1]
				block(
					l,
					slot,
					v3(1.6, 0.14, 1.1),
					turned((k - 1.5) * 5 + math.sin(i * 2), 7 + i, math.cos(i * 2) * 1.6, i * 40, i * 70, 20)
				)
			end
		end
	end
end

local function cookie(l: List, position: Vector3, axis: Vector3, d: number)
	drum(l, "Biscuit", position, axis, d, d * 0.24)
	local f = MeshKit.frame(position, axis)
	for i = 0, 2 do
		local a = i * 2.1 + d
		ball(l, "Choc", v3(d * 0.32, d * 0.2, d * 0.2), f * at(0, math.sin(a) * d * 0.27, math.cos(a) * d * 0.27))
	end
end

function BUILD.cookies(t: Toy)
	local l = t.list
	l.piece = "jar"
	drum(l, "Cream", v3(0, 3.5, 0), Y, 8, 6)
	ball(l, "Cream", v3(8, 2.4, 8), at(0, 0.9 + 0.3, 0))
	drum(l, "Teal", v3(0, 1.6, 0), Y, 8.14, 0.9)
	drum(l, "Ink", v3(0, 6.5, 0), Y, 7, 0.2)
	drum(l, "Teal", v3(0, 3.9, -3.85), Z, 3.6, 0.5)
	l.piece = "cookie1" -- the label
	cookie(l, v3(0, 3.9, -4.3), v3(0, 0, -1), 2.6)
	l.piece = "cookie2"
	cookie(l, v3(-1.6, 7.4, -0.6), v3(-0.6, 0.6, -0.3), 4)
	l.piece = "cookie3"
	cookie(l, v3(1.8, 7.2, 0.8), v3(0.7, 0.6, 0.1), 3.8)
	l.piece = "cookie4"
	cookie(l, v3(5.8, 1.9, -1.8), v3(1, 0.24, -0.6), 3.8)
	l.piece = "lid"
	drum(l, "Teal", v3(0.5, 9, 0.2), v3(0.16, 1, 0.04), 7.6, 0.8)
	ball(l, "Teal", v3(5.8, 2, 5.8), CFrame.new(0.55, 9.4, 0.2) * CFrame.Angles(0, 0, -0.16))
	ball(l, "Cherry", v3(1.6, 1.6, 1.6), at(0.8, 10.8, 0.25))
end

function BUILD.teddy(t: Toy)
	local l = t.list
	l.piece = "body"
	ball(l, "Fur", v3(8, 8.6, 7), at(0, 4.3, 0))
	ball(l, "FurPale", v3(5, 5.6, 2), at(0, 4.1, -2.75))
	ball(l, "Plaster", v3(1.6, 1.6, 0.6), at(1, 5.2, -3.6)) -- a mended tummy
	l.piece = "bow"
	for _, side in SIDES do
		ball(l, "Cherry", v3(2.4, 1.6, 1), turned(side * 1.2, 7.9, -3, 0, 0, side * 18))
	end
	ball(l, "Cherry", v3(1, 1, 1.1), at(0, 7.9, -3.2))
	l.piece = "head"
	ball(l, "Fur", v3(7.4, 6.8, 6.8), at(0, 10.8, 0))
	ball(l, "FurPale", v3(3.6, 2.8, 2.4), at(0, 10, -3))
	ball(l, "Ink", v3(1.3, 1, 0.9), at(0, 10.7, -4.1))
	for _, side in SIDES do
		ball(l, "Ink", v3(0.8, 0.8, 0.5), onBall(v3(0, 10.8, 0), v3(7.4, 6.8, 6.8), v3(side * 0.42, 0.3, -1))) -- boot buttons
		ball(l, "Fur", v3(2.8, 2.8, 1.5), at(side * 2.9, 13.6, 0.2))
		ball(l, "FurPale", v3(1.7, 1.7, 0.8), at(side * 2.9, 13.6, -0.4))
	end
	for _, side in SIDES do
		local s = if side < 0 then "L" else "R"
		l.piece = "arm" .. s
		ball(l, "Fur", v3(2.6, 5.4, 2.6), turned(side * 4.5, 5.6, -1.2, 40, 0, side * 24))
		ball(l, "FurPale", v3(1.7, 1.7, 0.9), at(side * 5.2, 3.9, -3.2))
		l.piece = "leg" .. s
		ball(l, "Fur", v3(3.2, 3.2, 5.6), turned(side * 2.7, 1.6, -3.4, 0, side * -16, 0))
		ball(l, "FurPale", v3(2.3, 2.3, 0.9), face(v3(side * 3.45, 1.7, -5.95), v3(side * 0.28, 0, -1)))
	end
end

function BUILD.blocks(t: Toy)
	local l = t.list
	local rows = { { 0, 0, 0, "Cherry" }, { 7, 0, 2, "Yellow" }, { 3, 6, 1, "Teal" }, { -7.4, 0, 3, "Green" }, { 2.6, 12, 0.8, "Purple" } }
	for i, r in rows do
		l.piece = "block" .. i
		cube(l, r[4] :: string, 6, turned(r[1] :: number, 3 + (r[2] :: number), r[3] :: number, 0, i * 40, 0))
	end
end

-- A turned chess piece: collar, body, head.
function BUILD.chess(t: Toy)
	local l = t.list
	l.piece = "board"
	block(l, "WoodDark", v3(17, 1.2, 17), at(0, 0.6, 0))
	block(l, "Cream", v3(15.2, 0.2, 15.2), at(0, 1.22, 0))
	for x = 0, 3 do
		for z = 0, 3 do
			if (x + z) % 2 == 0 then
				block(l, "Ink", v3(3.8, 0.24, 3.8), at(-5.7 + x * 3.8, 1.24, -5.7 + z * 3.8))
			end
		end
	end
	local function man(name: string, slot: string, x: number, z: number, h: number)
		l.piece = name
		drum(l, slot, v3(x, 1.8, z), Y, 3, 1)
		horn(l, slot, v3(x, 2.2, z), v3(x, h, z), 2.3, 1.3, 2)
		drum(l, slot, v3(x, h, z), Y, 2.4, 0.5)
	end
	man("king", "Cream", -1.9, 1.9, 7)
	ball(l, "Cream", v3(2.4, 2.2, 2.4), at(-1.9, 8.1, 1.9))
	drum(l, "Gold", v3(-1.9, 9.2, 1.9), Y, 1.9, 0.9)
	man("queen", "Cherry", 1.9, -1.9, 6.4)
	ball(l, "Cherry", v3(2.2, 2.2, 2.2), at(1.9, 7.4, -1.9))
	ball(l, "Gold", v3(1, 1, 1), at(1.9, 8.8, -1.9))
	man("knight", "Cherry", 5.7, 1.9, 4)
	block(l, "Cherry", v3(1.5, 3.4, 1.9), turned(5.7, 5.6, 1.9, -12, 0, 0))
	block(l, "Cherry", v3(1.4, 1.4, 2.8), turned(5.7, 6.7, 0.9, -18, 0, 0))
	man("pawnA", "Cream", -5.7, -1.9, 3.8)
	ball(l, "Cream", v3(2, 2, 2), at(-5.7, 4.8, -1.9))
	man("pawnB", "Cherry", -1.9, -5.7, 3.8)
	ball(l, "Cherry", v3(2, 2, 2), at(-1.9, 4.8, -5.7))
end

function BUILD.candles(t: Toy)
	local l = t.list
	l.piece = "tray"
	drum(l, "Brass", v3(0, 0.3, 0), Y, 11, 0.6)
	drum(l, "Gold", v3(0, 0.7, 0), Y, 10, 0.3)
	drum(l, "Brass", v3(6.4, 0.7, 0), Y, 2.4, 0.6)
	for i, r in { { -2.3, 1.2, 9.4, "Cherry" }, { 2.4, 0.9, 6.6, "Cream" }, { 0.2, -2.6, 4.6, "Teal" } } do
		l.piece = "candle" .. i
		local x, z, h, slot = r[1] :: number, r[2] :: number, r[3] :: number, r[4] :: string
		drum(l, slot, v3(x, 0.8 + h / 2, z), Y, 3.3, h)
		drum(l, slot, v3(x, 0.9 + h, z), Y, 3.6, 0.4) -- melted lip
		ball(l, slot, v3(0.9, 2.2, 0.8), at(x + 0.9, h - 0.2, z - 1.4))
		rod(l, "Ink", v3(x, h + 0.8, z), v3(x, h + 1.7, z), 0.2)
		ball(l, "Flame", v3(1.2, 2.2, 1.2), at(x, h + 2.4, z))
		ball(l, "Glow", v3(0.7, 1.2, 0.8), at(x, h + 2.1, z - 0.3))
	end
end

function BUILD.gramophone(t: Toy)
	local l = t.list
	l.piece = "box"
	block(l, "WoodDark", v3(10, 0.8, 10), at(0, 0.4, 0))
	block(l, "Wood", v3(9, 3.6, 9), at(0, 2.5, 0))
	block(l, "WoodDark", v3(9.6, 0.6, 9.6), at(0, 4.4, 0))
	for _, side in SIDES do -- knobs
		drum(l, "Brass", v3(side * 3.2, 2.5, -4.6), Z, 1, 0.5)
	end
	block(l, "Brass", v3(2.8, 1, 0.3), at(0, 2.5, -4.5)) -- the maker's plate
	l.piece = "record"
	drum(l, "Ink", v3(0, 4.95, -0.6), Y, 7.6, 0.4)
	drum(l, "Cherry", v3(0, 5.1, -0.6), Y, 2.8, 0.3)
	drum(l, "Gold", v3(0, 5.3, -0.6), Y, 0.6, 0.4)
	l.piece = "arm"
	rod(l, "Brass", v3(3.4, 4.6, 3.4), v3(3.4, 7, 3.4), 0.7)
	rod(l, "Brass", v3(3.4, 6.6, 3.4), v3(1.4, 5.6, -0.4), 0.5)
	l.piece = "horn"
	rod(l, "Brass", v3(3.4, 6.8, 3.4), v3(2.4, 9, 2.4), 0.9)
	local a, b = v3(2.4, 9, 2.4), v3(-1.6, 13.4, -4)
	for i = 0, 5 do -- a horn flares
		local d = 1.4 + (i / 5) ^ 1.8 * 8
		rod(l, "Gold", a:Lerp(b, i / 6), a:Lerp(b, (i + 1) / 6), d)
	end
	local d = (b - a).Unit
	rod(l, "Orange", b, b + d * 0.5, 10.4)
	rod(l, "Yellow", b, b + d * 0.6, 9.2)
	rod(l, "Brass", b, b + d * 0.66, 6)
	rod(l, "Choc", b, b + d * 0.72, 3)
	l.piece = "crank"
	rod(l, "Brass", v3(4.4, 2.6, 0), v3(6, 2.6, 0), 0.5)
	rod(l, "Brass", v3(5.9, 2.6, 0), v3(5.9, 4.6, 0), 0.5)
	rod(l, "Cherry", v3(5.8, 4.6, 0), v3(7.4, 4.6, 0), 0.9)
end

local function carrot(l: List, a: Vector3, dir: Vector3)
	local d = dir.Unit
	horn(l, "Orange", a, a - d * 3, 1.7, 0.9, 2) -- the rest is in the soil
	ball(l, "Orange", v3(1.2, 1.66, 1.66), MeshKit.frame(a, d))
	for i = -1, 1 do
		local f = MeshKit.frame(a, d) * CFrame.Angles(i * 1.4, 0, i * 0.34)
		ball(l, "Green", v3(2.8, 0.7, 0.5), f * at(1.6, 0, 0))
	end
end

function BUILD.crate(t: Toy)
	local l = t.list
	for _, side in SIDES do
		l.piece = if side < 0 then "slatsL" else "slatsR"
		for i = 0, 2 do
			block(l, "Wood", v3(0.6, 1.8, 9), at(side * 6, 1.4 + i * 2.2, 0))
			block(l, "Wood", v3(12, 1.8, 0.6), at(0, 1.4 + i * 2.2, side * 4.6))
		end
		for _, z in SIDES do
			block(l, "WoodDark", v3(1.2, 7.4, 1.2), at(side * 5.5, 3.7, z * 4.1))
		end
	end
	l.piece = "floor"
	block(l, "WoodDark", v3(11.6, 0.6, 8.6), at(0, 0.5, 0))
	block(l, "Choc", v3(11, 0.6, 8), at(0, 5.6, 0))
	for i, r in { { -3.6, -1.6, -0.5 }, { -0.6, 1.2, 0.1 }, { 2.6, -1.4, 0.45 }, { 4, 1.8, 0.7 }, { -3.4, 2, -0.7 } } do
		l.piece = "carrot" .. i
		carrot(l, v3(r[1], 7.4 + (i % 2) * 0.7, r[2]), v3(r[3], 1, (i % 3 - 1) * 0.25))
	end
end

-- 12 across, like the one under the stairs
function BUILD.ball(t: Toy)
	local l = t.list
	local c = v3(0, 6, 0)
	if t.broken then -- six floppy patches
		for i, slot in { "Cherry", "Cream", "Yellow", "Cream", "Teal", "Cream" } do
			l.piece = "patch" .. i
			local a = i * math.pi / 3
			local f = CFrame.new(c) * CFrame.Angles(0, a, 0) * at(0, 0, -4)
			ball(l, slot, v3(5, 10, 1.2), f)
		end
	else
		l.piece = "ball"
		ball(l, "Cream", v3(12, 12, 12), CFrame.new(c))
		for i, slot in { "Cherry", "Teal", "Yellow" } do -- a flat egg through the ball shows as a stripe from pole to pole
			ball(l, slot, v3(8, 12.5, 12.5), CFrame.new(c) * CFrame.Angles(0.3, i * math.pi / 3, 0))
		end
	end
	l.piece = "face"
	local up = CFrame.Angles(0.3, 0, 0).YVector
	drum(l, "Cream", c + up * 6.2, up, 3, 0.4)
	drum(l, "Ink", c + up * 6.24, up, 0.7, 0.42)
end

-- Three brollies in a stand; smashed, they open.
function BUILD.umbrella(t: Toy)
	local l = t.list
	l.piece = "stand"
	drum(l, "Sky", v3(0, 7.6, 0), Y, 9.6, 15.2)
	drum(l, "Cream", v3(0, 0.5, 0), Y, 10.4, 1)
	drum(l, "Cream", v3(0, 15.2, 0), Y, 11, 1.2)
	drum(l, "Ink", v3(0, 15.8, 0), Y, 9, 0.1)
	for i, slot in { "Cherry", "Yellow", "Purple" } do
		l.piece = "umbrella" .. i
		local a = i * 2.1
		local foot, tip = v3(math.cos(a) * 1.4, 3, math.sin(a) * 1.4), v3(math.cos(a) * 4.4, 33, math.sin(a) * 4.4)
		local d = (tip - foot).Unit
		rod(l, "WoodDark", foot, tip, 0.6)
		if t.broken then
			local f = MeshKit.frame(foot + d * 20, d)
			ball(l, slot, v3(7, 17, 17), f * at(1, 0, 0))
			ball(l, "Cream", v3(7.2, 17.1, 5), f * at(1, 0, 0))
		else
			horn(l, slot, foot + d * 6, foot + d * 22, 1.2, 3.2, 3)
			rod(l, "Cream", foot + d * 14, foot + d * 14.8, 3)
		end
		rod(l, "Wood", tip, tip + v3(1.6, 1.4, 0), 1) -- crook
		rod(l, "Wood", tip + v3(1.6, 1.4, 0), tip + v3(3.2, 0.2, 0), 1)
	end
	if t.broken then
		l.piece = "puddle"
		drum(l, "Water", v3(0, 0.3, -5.4), Y, 7, 0.4)
	end
end

-- As tall as the one in the living room: the middle of the world is 37 up.
function BUILD.globe(t: Toy)
	local l = t.list
	l.piece = "foot"
	drum(l, "WoodDark", v3(0, 0.8, 0), Y, 16, 1.6)
	drum(l, "Gold", v3(0, 1.9, 0), Y, 12, 0.6)
	l.piece = "post"
	horn(l, "WoodDark", v3(0, 1.8, 0), v3(0, 23, 0), 4.4, 2.6, 3)
	ball(l, "Gold", v3(5, 4, 5), at(0, 13, 0))
	l.piece = "world"
	local c, size = v3(0, 37, 0), v3(22, 22, 22)
	ball(l, "Sky", size, CFrame.new(c))
	for i = 0, 8 do
		local a, u = i * 2.4, 0.8 - i * 0.2
		local r = math.sqrt(1 - u * u)
		local out = v3(math.cos(a) * r, u, math.sin(a) * r)
		ball(l, if i % 3 == 0 then "Yellow" else "Green", v3(8 + i % 3 * 2, 7, 1.6), onBall(c, size, out) * CFrame.Angles(0, 0, i))
	end
	l.piece = "ring" -- a brass arc round the back
	local tilt = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(23))
	local last: Vector3? = nil
	for i = 0, 7 do
		local a = i / 7 * math.pi
		local p = tilt * v3(0, math.cos(a) * 12.3, math.sin(a) * 12.3)
		if last then
			rod(l, "Gold", last, p, 1.1)
		end
		last = p
	end
	l.piece = "pins"
	for _, side in SIDES do
		ball(l, "Cherry", v3(2.2, 2.6, 2.2), tilt * at(0, side * 12.4, 0))
	end
end

function BUILD.plant(t: Toy)
	local l = t.list
	l.piece = "pot"
	horn(l, "Terracotta", v3(0, 5, 0), v3(0, 0, 0), 6.6, 4.8, 2)
	drum(l, "Terracotta", v3(0, 5.3, 0), Y, 7.6, 1.3)
	l.piece = "soil"
	drum(l, "Choc", v3(0, 5.95, 0), Y, 6.4, 0.2)
	ball(l, "Choc", v3(4, 1.4, 4), at(0, 6, 0))
	for i = 0, 9 do
		l.piece = "leaf" .. (i % 5 + 1)
		local a = i * 1.257 + (if i > 4 then 0.6 else 0)
		local high = if i > 4 then 1 else 0.35
		local dir = v3(math.sin(a), 0.7 + high, math.cos(a)).Unit
		local base = v3(0, 6, 0)
		rod(l, "Green", base, base + dir * 3.4, 0.5)
		ball(l, if i % 2 == 0 then "Green" else "Teal", v3(6, 0.8, 2.8), MeshKit.frame(base + dir * 5.6, dir))
	end
end

-- The grandfather clock in the hall, life size: 80 tall.
function BUILD.clock(t: Toy)
	local l = t.list
	local function box(slot: string, y0: number, y1: number, w: number, d: number)
		block(l, slot, v3(w, y1 - y0, d), at(0, (y0 + y1) / 2, 0))
	end
	l.piece = "plinth"
	box("WoodDark", 0, 4, 22, 17)
	box("Wood", 4, 21, 20, 15.6)
	box("WoodDark", 21, 22.6, 22, 17)
	drum(l, "Gold", v3(0, 12.5, -7.9), Z, 8, 0.4)
	l.piece = "trunk"
	box("WoodDark", 22.6, 56, 14.4, 11)
	block(l, "Ink", v3(10, 28, 0.6), at(0, 39, -5.6))
	for _, side in SIDES do
		rod(l, "Wood", v3(side * 6.4, 23, -5.6), v3(side * 6.4, 55.6, -5.6), 1.8)
	end
	l.piece = "pendulum"
	rod(l, "Brass", v3(0, 52, -6.4), v3(1.6, 32, -6.4), 0.6)
	drum(l, "Gold", v3(1.7, 31, -6.4), Z, 5.8, 0.9)
	l.piece = "weights"
	for _, side in SIDES do
		rod(l, "Brass", v3(side * 3.4, 40 + side * 3, -6.3), v3(side * 3.4, 47 + side * 3, -6.3), 1.7)
		rod(l, "Brass", v3(side * 3.4, 47 + side * 3, -6.3), v3(side * 3.4, 53, -6.3), 0.24)
	end
	l.piece = "hood"
	box("WoodDark", 56, 57.6, 22, 17)
	box("Wood", 57.6, 75, 19.2, 15.6)
	box("WoodDark", 75, 77, 22.8, 18)
	for i = -1, 1 do
		ball(l, "Gold", v3(2.8, 3.2, 2.8), at(i * 9, 78.4, -5))
	end
	l.piece = "dial"
	drum(l, "Gold", v3(0, 66.4, -7.8), Z, 16, 0.9)
	drum(l, "Cream", v3(0, 66.4, -8.1), Z, 14, 0.9)
	for i = 0, 11 do
		l.detail = i % 3 ~= 0
		block(
			l,
			"Ink",
			v3(0.6, if l.detail then 0.9 else 1.8, 0.4),
			at(0, 66.4, -8.5) * CFrame.Angles(0, 0, i * math.pi / 6) * at(0, 5.8, 0)
		)
		l.detail = false
	end
	rod(l, "Ink", v3(0, 66.4, -9.2), v3(2.6, 69.2, -9.2), 0.8) -- ten past ten, nearly
	rod(l, "Ink", v3(0, 66.4, -9.2), v3(-4.9, 69, -9.2), 0.6)
	ball(l, "Brass", v3(1.6, 1.6, 1), at(0, 66.4, -9.2))
	if t.broken then
		l.piece = "cuckoo" -- it was a cuckoo clock all along
		for i = 0, 5 do
			drum(l, "Silver", v3(0, 78 + i * 0.9, 0), Y, 3 - (i % 2) * 0.5, 0.5)
		end
		ball(l, "Yellow", v3(4.4, 4.4, 5), at(0, 85, 0))
		ball(l, "Orange", v3(1.4, 1.2, 2.4), at(0, 85, -3))
		for _, side in SIDES do
			ball(l, "Ink", v3(0.7, 0.7, 0.4), face(v3(side * 1.3, 86, -1.8), v3(side * 0.6, 0.2, -1)))
		end
	end
end

-- Kinds ---------------------------------------------------------------------------------------------

ToyModel.Order = { "base", "pillows", "tank", "gun", "blimp", "battery" }
ToyModel.Jobs = { "bomber", "plan", "jamjar", "pilot", "boat", "paperboat", "pool", "toaster", "slice", "cork" }
ToyModel.Smashables = {
	"cereal",
	"plates",
	"teapot",
	"duck",
	"popcorn",
	"fruitbowl",
	"cookies",
	"can",
	"vase",
	"crate", -- kitchen
	"hats",
	"lamp",
	"umbrella",
	"parcels",
	"clock",
	"ball",
	"plant", -- hallway
	"floorlamp",
	"cushion",
	"books",
	"globe",
	"blocks",
	"teddy",
	"gramophone",
	"candles",
	"chess",
	"alarm", -- living room
}
for _, list in { ToyModel.Jobs, ToyModel.Smashables } do
	for _, kind in list do
		table.insert(ToyModel.Order, kind)
	end
end
ToyModel.Stages = 3
-- Ids from Config/Missions that share a model. build, split and Kinds take either name.
local ALIAS: { [string]: string } = { jar = "jamjar", boats = "boat", popgun = "gun", bolt = "battery" }

ToyModel.Kinds = {
	base = { size = v3(50.8, 39.8, 38.1), center = v3(-0.9, 19.8, -2.1), radius = 20, pieces = 20 },
	pillows = { size = v3(65, 14.7, 50), center = v3(0, 6.8, 0), radius = 20, pieces = 10 },
	tank = { size = v3(7, 6.1, 12.7), center = v3(0, 3.2, 0.8), radius = 4.6, pieces = 6 },
	gun = { size = v3(8, 9.3, 10), center = v3(0, 4.7, -1), radius = 5, pieces = 4 },
	blimp = { size = v3(17.9, 18.9, 23), center = v3(0, 0.5, 1.8), radius = 9, pieces = 7 },
	battery = { size = v3(4.2, 5.6, 3.4), center = v3(-0, 0.1, 0), radius = 2.4, pieces = 2 },
	bomber = { size = v3(10.2, 17.8, 26.2), center = v3(0, -1.9, 1.2), radius = 9.4, pieces = 7 },
	plan = { size = v3(15.4, 11.4, 1.6), center = v3(0, 0, 0), radius = 3.7, pieces = 4 },
	jamjar = { size = v3(5, 6.5, 5), center = v3(0, 3.3, 0), radius = 3.1, pieces = 5 },
	pilot = { size = v3(9, 12.3, 9), center = v3(0, 0.7, 0), radius = 5.6, pieces = 2 },
	boat = { size = v3(6.3, 10.6, 13.9), center = v3(0, 2.8, 0), radius = 5.4, pieces = 6 },
	paperboat = { size = v3(3.5, 7.1, 9.3), center = v3(0, 3.1, 0), radius = 3.4, pieces = 5 },
	pool = { size = v3(51.4, 7.1, 52), center = v3(0, 3.6, 0), radius = 26, pieces = 7 },
	toaster = { size = v3(11.9, 11.7, 6.5), center = v3(0.7, 5.9, -0.2), radius = 5.4, pieces = 6 },
	slice = { size = v3(6, 1.7, 6.2), center = v3(0, 0.2, -0.1), radius = 2.2, pieces = 2 },
	cork = { size = v3(1.9, 1.9, 3.9), center = v3(0, 0, 0.7), radius = 1.3, pieces = 1 },
	cereal = { size = v3(7.7, 13.2, 3.9), center = v3(0, 6.6, -0.6), radius = 4.1, pieces = 7 },
	plates = { size = v3(11.3, 6, 11.1), center = v3(-0, 2.9, -0), radius = 5.1, pieces = 8 },
	teapot = { size = v3(13.3, 9.1, 8.1), center = v3(-0.1, 4.5, 0), radius = 5.6, pieces = 5 },
	duck = { size = v3(6.6, 8.5, 9.3), center = v3(0, 4.2, -0.1), radius = 4.5, pieces = 6 },
	popcorn = { size = v3(10.8, 7.8, 10.8), center = v3(0, 3.9, 0), radius = 5.4, pieces = 5 },
	fruitbowl = { size = v3(12.1, 9.8, 12), center = v3(0.1, 4.9, 0), radius = 6, pieces = 6 },
	cookies = { size = v3(11.3, 11.7, 8.8), center = v3(1.6, 5.8, -0.3), radius = 5.8, pieces = 6 },
	can = { size = v3(16, 9.6, 7.4), center = v3(-1, 4.8, 0), radius = 5.9, pieces = 5 },
	vase = { size = v3(7.7, 16.4, 6.8), center = v3(0, 8.2, -0), radius = 5.3, pieces = 7 },
	crate = { size = v3(12.6, 10.8, 9.8), center = v3(0, 5.4, 0), radius = 6.2, pieces = 8 },
	hats = { size = v3(14, 14.6, 11), center = v3(1.5, 7.3, 0), radius = 7.2, pieces = 4 },
	lamp = { size = v3(11.8, 19, 11.8), center = v3(0, 9.5, 0), radius = 7.9, pieces = 6 },
	umbrella = { size = v3(13.4, 34.8, 11), center = v3(1.2, 17.4, -0), radius = 10, pieces = 5 },
	parcels = { size = v3(15.4, 14.9, 8.9), center = v3(2.8, 7.4, -0), radius = 7.1, pieces = 6 },
	clock = { size = v3(22.8, 80, 18.7), center = v3(0, 40, -0.35), radius = 20, pieces = 7 },
	ball = { size = v3(12, 12.8, 12.5), center = v3(0, 6.2, 0), radius = 6.4, pieces = 7 },
	plant = { size = v3(11.4, 13.4, 11), center = v3(0, 6.7, 0.5), radius = 6.7, pieces = 7 },
	floorlamp = { size = v3(22.4, 71.7, 22.4), center = v3(0, 35.9, 0), radius = 12, pieces = 5 },
	cushion = { size = v3(18.6, 6.8, 18.6), center = v3(-0, 3.2, 0), radius = 7.4, pieces = 8 },
	books = { size = v3(14.5, 11, 8.3), center = v3(-0.8, 5.5, -0.55), radius = 6.2, pieces = 6 },
	globe = { size = v3(23.6, 49.7, 25.1), center = v3(-0.1, 24.8, 0), radius = 12, pieces = 5 },
	blocks = { size = v3(21.7, 18, 11.1), center = v3(-0.4, 9, 1.3), radius = 9.1, pieces = 5 },
	teddy = { size = v3(12.2, 15, 10), center = v3(0, 7.5, -1.5), radius = 6.9, pieces = 7 },
	gramophone = { size = v3(13.9, 18.1, 12.9), center = v3(0.5, 9.1, -1.5), radius = 8.3, pieces = 5 },
	candles = { size = v3(13.1, 12.9, 11), center = v3(1.1, 6.5, 0), radius = 6.5, pieces = 4 },
	chess = { size = v3(17, 9.6, 17), center = v3(0, 4.8, 0), radius = 7.9, pieces = 6 },
	alarm = { size = v3(7.5, 9.2, 5.6), center = v3(0, 4.6, 0.4), radius = 4.1, pieces = 7 },
} :: { [string]: Info }

for alias, kind in ALIAS do
	ToyModel.Kinds[alias] = ToyModel.Kinds[kind]
end

local SIZE: { [string]: number } = { tank = 0.8 } -- drawn at one size, built at another

local cache: { [string]: { specs: { Spec }, marks: { [string]: { on: string?, at: Vector3 } } } } = {}

local function specsFor(kind: string, team: number, broken: boolean): ({ Spec }, { [string]: { on: string?, at: Vector3 } })
	local id = `{kind}/{team}/{broken}`
	local got = cache[id]
	if not got then
		local toy: Toy = { list = MeshKit.list(kind), team = team, broken = broken, marks = {} }
		BUILD[kind](toy)
		local k = SIZE[kind]
		if k then
			for _, spec in toy.list.specs do
				spec.size *= k
				spec.cf = CFrame.new(spec.cf.Position * k) * spec.cf.Rotation
			end
			for _, mark in toy.marks do
				mark.at *= k
			end
		end
		got = { specs = toy.list.specs, marks = toy.marks }
		cache[id] = got
	end
	return got.specs, got.marks
end

local function finishesFor(team: number): MeshKit.Finishes
	local color = Paints.Team[team] or Paints.Kit.bumble
	local out: MeshKit.Finishes = table.clone(Data.Toys) :: any
	out.Team = { color = color, reflect = 0.12 }
	out.TeamCloth = { color = color, material = Enum.Material.SmoothPlastic }
	out.TeamDark = { color = MeshKit.shade(color, 0.82), reflect = 0.12 }
	return out
end

local function read(kind: string, look: Look?): (string, number, boolean?, number)
	local l: Look = look or {}
	local name = ALIAS[kind] or kind
	return if BUILD[name] then name else "parcels", l.team or 0, l.detail, l.scale or 1
end

-- Parts by name, joints by the part they carry -------------------------------------------------------

local function show(part: BasePart, shown: boolean)
	local clear = part:GetAttribute("Clear")
	if type(clear) ~= "number" then
		clear = part.Transparency
		part:SetAttribute("Clear", clear)
	end
	part.Transparency = if shown then clear :: number else 1
end

local function homeOf(joint: JointInstance): CFrame
	local home = joint:GetAttribute("Home")
	if typeof(home) ~= "CFrame" then
		home = joint.C0
		joint:SetAttribute("Home", home)
	end
	return home :: CFrame
end

function ToyModel.stage(model: Model, stage: number)
	local s = if stage == stage then math.clamp(math.floor(stage), 0, ToyModel.Stages) else 0
	model:SetAttribute("Stage", s)
	local root = model.PrimaryPart
	if not root or model:GetAttribute("Kind") ~= "base" then
		return
	end
	local scale = model:GetAttribute("Scale") :: number
	local poses = BASE_POSES[s]
	for _, joint in root:GetChildren() do
		local part = if joint:IsA("Weld") then joint.Part1 else nil
		if part and joint:IsA("Weld") then
			local from, to = part:GetAttribute("From"), part:GetAttribute("To")
			if from or to then
				show(part, s >= ((from or 0) :: number) and s <= ((to or ToyModel.Stages) :: number))
			end
			local home = homeOf(joint)
			local pose = poses and poses[part:GetAttribute("Piece") :: string]
			if pose then
				local about = pose.about * scale
				local r = pose.turn
				local go = CFrame.new(about + (pose.move or Vector3.zero) * scale)
					* CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
					* CFrame.new(-about)
				joint.C0 = go * home
			else
				joint.C0 = home
			end
		end
	end
end

function ToyModel.turn(model: Model, name: string, angle: number)
	local part = model:FindFirstChild(name)
	local root = model.PrimaryPart
	if not part or not root then
		return
	end
	local joint = root:FindFirstChild(name)
	if not joint then
		local turret = model:FindFirstChild("Turret")
		joint = turret and turret:FindFirstChild(name)
	end
	if joint and joint:IsA("Motor6D") then
		joint.C0 = homeOf(joint) * CFrame.fromAxisAngle(joint:GetAttribute("Spin") :: Vector3, angle)
	end
end

local CALM, HOT = Color3.fromRGB(176, 104, 38), Color3.fromRGB(255, 112, 20)

function ToyModel.aim(model: Model, hot: boolean)
	if (model:GetAttribute("Hot") == true) == hot then
		return
	end
	model:SetAttribute("Hot", hot)
	for _, part in model:GetChildren() do
		if part.Name == "Sight" and part:IsA("BasePart") then
			part.Color = if hot then HOT else CALM
		end
	end
end

ToyModel.place = MeshKit.place

-- Where to `place` a toy so that its middle is at `position`: Layout and TargetRules give middles.
function ToyModel.around(kind: string, position: Vector3, yaw: number?, scale: number?): CFrame
	local info = ToyModel.Kinds[kind] or ToyModel.Kinds.parcels
	return CFrame.new(position) * CFrame.Angles(0, yaw or 0, 0) * CFrame.new(-info.center * (scale or 1))
end

function ToyModel.build(kindName: string, look: Look?): Model
	local kind, team, fine, scale = read(kindName, look)
	local specs, marks = specsFor(kind, team, false)
	local model = MeshKit.build(
		kind,
		specs,
		finishesFor(team),
		{ detail = fine, scale = scale, sculpt = { set = "guards", piece = kind, tint = "Team" } }
	)
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Team", team)
	model:SetAttribute("Scale", scale)
	for name, mark in marks do
		local on = (if mark.on then model:FindFirstChild(mark.on) else model.PrimaryPart) :: BasePart
		local a = Instance.new("Attachment")
		a.Name = name
		a.CFrame = on.CFrame:Inverse() * CFrame.new(mark.at * scale)
		a.Parent = on
	end
	ToyModel.stage(model, 0)
	return model
end

-- Every piece is its own Model, its PrimaryPart at the piece's middle, where it sat on a toy standing at the origin.
-- Start each from `toyCFrame * piece.PrimaryPart.CFrame`.
function ToyModel.split(kindName: string, look: Look?): { Model }
	local kind, team, fine, scale = read(kindName, look)
	local all = specsFor(kind, team, true)
	local finishes = finishesFor(team)
	local specs: { Spec } = {}
	local order: { string } = {}
	for _, spec in all do
		if spec.from == nil then
			table.insert(specs, spec)
			if not table.find(order, spec.piece) then
				table.insert(order, spec.piece)
			end
		end
	end
	local out: { Model } = {}
	for _, piece in order do
		local mine, center = MeshKit.pieceSpecs(specs, piece)
		local model = MeshKit.build(piece, mine, finishes, { detail = fine, scale = scale, root = "Root" })
		model:SetAttribute("Piece", piece)
		model:SetAttribute("Kind", kind)
		local offset = CFrame.new(center * scale)
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				d.CFrame = offset * d.CFrame
			end
		end
		table.insert(out, model)
	end
	return out
end

-- For the test and for filling in the table above: the box round the whole toy, unscaled.
function ToyModel.measure(kind: string): (Vector3, Vector3)
	local lo, hi = v3(1e9, 1e9, 1e9), v3(-1e9, -1e9, -1e9)
	for _, spec in specsFor(kind, 1, false) do
		if spec.from == nil then
			local a, b = MeshKit.box(spec)
			lo, hi = lo:Min(a), hi:Max(b)
		end
	end
	return hi - lo, (lo + hi) / 2
end

return ToyModel
