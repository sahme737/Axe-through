--!strict
-- The place behind the menu: a model builder's workbench at night (previews/ui/menu3/option_A.png, tools/blender/menu/scene_a.py).
-- A warm lamp on your plane, a cool window behind it, tools on the wall. A small real 3D set far away from every map, so that
-- maps can change behind it. x across, y up, z towards you; the bench top is at 0.
-- Uploaded meshes: planes need nothing here, PlaneModel takes them when built with { show = true }. Things on the bench are pieces
-- of the sets "workshop" and "stand" in Config/Models (names: PIECES below): a piece with ids replaces its parts, "shelf" and
-- "coins" are only there with ids. If the meshes arrive while the bench stands, it is built again.
--   HangarSet.show(on, early?)                 the set and its camera; restores the light when it goes
--   HangarSet.plane(model, key)        a new plane flies in, the old one takes off. Build it with { scale = HangarSet.fit(id) }. The same key changes nothing
--   HangarSet.key()                    which plane stands there
--   HangarSet.next(model?, key)        the plane you could have next, in the shadow behind yours
--   HangarSet.shot(name, now?)         "home" | "hangar" | "missile": where the camera goes
--   HangarSet.jet(): boolean            a jet stands here: Home plays its idle
--   HangarSet.crew(people)             pilots on their feet by the plane, waving: { who = userId?, kind = 1..3, at = "owner" | "star" | "left" | "right" }
--   HangarSet.room(screen, x, logo?)   the owner stands left of this place of a UiKit screen: there the posters begin. The lamp hangs
--                                      between logo.right and logo.free, or above logo.top
--   HangarSet.face(at): x, y            just above that one's head in the picture; nil if nobody stands there
--   HangarSet.tap()                    the plane answers: engine, a shake
--   HangarSet.spot(name): x, y         where a thing of the set is in the picture
--   HangarSet.within(screen, x, y): x, y the same place in the pixels of a UiKit screen, notch or not
--   HangarSet.hide(on)                 no plane on its stand (a missile shows off there, or a look has its own picture)
--   HangarSet.demo(id?)                a missile flies at a target over the bench, over and over; nil ends it
--   HangarSet.frame(x)                 -1..1: where across the picture the plane stands (the menu covers one side)
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Demo = require(script.Parent.Demo)
local UiKit = require(script.Parent.UiKit)
local Avatars = require(script.Parent.Avatars)
local Cast = require(script.Parent.Story.Cast)
local Quality = require(script.Parent.Controllers.Quality)
local MeshKit = require(Shared.MeshKit)
local Ui = require(Shared.Config.Ui)
local PlaneModel = require(Shared.PlaneModel)
local Theme = require(Shared.Config.Theme)

local V3, rgb = Vector3.new, Color3.fromRGB
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local HangarSet = {}

local AT = CFrame.new(0, 6000, 0)

-- Everything on the bench is drawn in the units of scene_a.py; one of them is 1.1 studs
local UNIT = 1.1
local HERO = V3(-2.57, 5.24, -0.04) -- studs: your plane on its stand, nose to the right and towards you, the near wing down
local TURN = CFrame.fromOrientation(math.rad(-5.8), math.rad(-135), math.rad(-24))
local NEXT = V3(4, 7, -10) -- the plane you could have next, on a stand by the wall
local NEXT_TURN = CFrame.fromOrientation(math.rad(-23.9), math.rad(152.3), math.rad(8))
-- So that every plane is as big in the picture as the first jet
local FIT: { [string]: number } = { sprout = 1.2, dart = 1.2, bumble = 1.12, loop = 1.2, comet = 1.06, mallard = 1.08, talon = 1, manta = 0.92, grizzly = 1.02, arrow = 0.8, saucer = 1.1 }
local M = Enum.Material
local NEON = M.Neon
local COLORS: MeshKit.Finishes = {
	Walnut = { color = rgb(80, 51, 35), reflect = 0.05, material = M.Wood },
	WalnutB = { color = rgb(70, 45, 31), reflect = 0.05, material = M.Wood },
	WalnutC = { color = rgb(90, 57, 38), reflect = 0.05, material = M.Wood },
	Seam = { color = rgb(24, 16, 13) },
	Peg = { color = rgb(34, 35, 40), material = M.Concrete },
	Hole = { color = rgb(12, 12, 15) },
	Frame = { color = rgb(46, 50, 56), reflect = 0.03, material = M.Wood },
	Steel = { color = rgb(152, 156, 162), reflect = 0.18, material = M.Metal },
	Old = { color = rgb(92, 92, 96), reflect = 0.1, material = M.Metal },
	Iron = { color = rgb(48, 54, 62), reflect = 0.08, material = M.Metal },
	Brass = { color = rgb(190, 140, 66), reflect = 0.22, material = M.Metal },
	Rubber = { color = rgb(24, 25, 28), reflect = 0.02 },
	Grip = { color = rgb(158, 42, 34), reflect = 0.08 },
	Handle = { color = rgb(150, 94, 52), reflect = 0.06, material = M.Wood },
	Bristle = { color = rgb(66, 40, 28) },
	Glass = { color = rgb(170, 190, 204), reflect = 0.12, clear = 0.62, material = M.Glass },
	PaintRust = { color = rgb(176, 74, 24), reflect = 0.05 },
	PaintSlate = { color = rgb(52, 62, 72), reflect = 0.05 },
	PaintBone = { color = rgb(168, 164, 152), reflect = 0.05 },
	Print = { color = rgb(16, 23, 42) },
	PrintB = { color = rgb(14, 20, 37) },
	Line = { color = rgb(96, 108, 132) },
	Sprue = { color = rgb(120, 122, 124), reflect = 0.05 },
	Shade = { color = rgb(164, 144, 112), reflect = 0.06 },
	Inner = { color = rgb(226, 190, 132), material = NEON },
	Bulb = { color = rgb(255, 226, 176), material = NEON },
	Far = { color = rgb(196, 216, 240), clear = 0.35, material = NEON },
	FarWarm = { color = rgb(255, 208, 150), clear = 0.3, material = NEON },
	-- uploaded meshes: the colour comes from their pictures
	Baked = { color = rgb(255, 255, 255) },
	Wood = { color = rgb(255, 255, 255) },
	View = { color = rgb(255, 255, 255) },
	PrintA = { color = rgb(255, 255, 255) },
}
-- The night in the window, from the roofs up
local SKY = { rgb(38, 63, 98), rgb(34, 58, 92), rgb(30, 52, 85), rgb(25, 45, 76), rgb(20, 38, 67), rgb(17, 32, 58) }

local folder: Folder? = nil
local shown = false
local clock = 0
type Parked = { model: Model, key: string, spin: number }
local current: Parked? = nil
local waiting: Parked? = nil
local leaving: { model: Model, t: number }? = nil
local arrive = 1 -- 0..1: flying in
local tapped = 9
local side, sideGoal = 0, 0
type Shot = { eye: Vector3, look: Vector3, fov: number, up: number? } -- up: the picture that much higher, in half heights
local SHOTS: { [string]: Shot } = {
	home = { eye = V3(1.87, 9.46, 22.55), look = V3(1.87, 4.95, 0), fov = 29.8 },
	hangar = { eye = V3(1.2, 9.2, 21), look = V3(-2.2, 4.1, 0), fov = 34 },
	missile = { eye = V3(0, 8.2, 24), look = V3(0, 5, -3), fov = 36 },
	winner = { eye = V3(-8.2, 4.6, 18.7), look = V3(-1.6, 4.1, 0), fov = 38 },
	look = { eye = V3(-1.4, 10.2, 16.5), look = V3(-3.4, 4.4, 0), fov = 36 },
}
local HOME_FOV = SHOTS.home.fov
local shot, from, moved = SHOTS.home, SHOTS.home, 1
local aspect = 16 / 9
local glass: UiKit.Screen? = nil -- an empty one over the whole glass: ViewportSize stops at the notch, the picture does not
local hidden = false
local demo = false
local mount: Model? = nil -- the stand of your plane: goes when the plane does

-- Building ----------------------------------------------------------------------------------------------------

local function light(parent: Instance, at: Vector3, class: string, props: { [string]: any })
	local holder = Instance.new("Part")
	holder.Name = "Lamp"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = true, false, false, false, false
	holder.Size, holder.Transparency = V3(0.2, 0.2, 0.2), 1
	holder.CFrame = AT * CFrame.new(at)
	if props.Aim then
		holder.CFrame = AT * CFrame.lookAt(at, props.Aim)
		props.Aim = nil
		props.Face = Enum.NormalId.Front
	end
	local lamp: any = (Instance :: any).new(class)
	for key, value in props do
		lamp[key] = value
	end
	lamp.Parent = holder
	holder.Parent = parent
end

local block, ball, drum, rod = MeshKit.block, MeshKit.ball, MeshKit.drum, MeshKit.rod

-- The same dice every night
local seed = 7
local function dice(a: number, b: number): number
	seed = (seed * 1103 + 377) % 65521
	return a + (b - a) * seed / 65521
end

type Draw = (MeshKit.List) -> ()
local PIECES: { [string]: Draw } = {}

function PIECES.bench(l) -- long boards, a rail at the back
	for i = 0, 8 do
		block(l, ({ "Walnut", "WalnutB", "WalnutC" })[i * 2 % 3 + 1], V3(90, 1.2, 3.28), CFrame.new(dice(-3, 3), -0.6 + dice(-0.015, 0.015), 13.5 - i * 3.34))
		block(l, "Seam", V3(90, 1, 0.12), CFrame.new(0, -0.52, 11.83 - i * 3.34))
	end
	block(l, "WalnutB", V3(90, 2.2, 0.5), CFrame.new(0, 1.1, -15.4))
end

function PIECES.wall(l)
	block(l, "Peg", V3(90, 40, 0.4), CFrame.new(0, 20, -16))
	for i = 0, 14 do
		for k = 0, 5 do
			drum(l, "Hole", V3(-2.4 + i * 1.7, 3.4 + k * 1.7, -15.8), Z, 0.2, 0.04)
		end
	end
end

function PIECES.window(l) -- night, far lights out of focus, painted bars
	local wx = -13
	for i, color in SKY do
		COLORS["Sky" .. i] = { color = color, material = NEON }
		block(l, "Sky" .. i, V3(19, 3.1, 0.1), CFrame.new(wx, 4 + i * 3, -15.72))
	end
	for i = 1, 30 do
		local wide = dice(0.16, 1) * dice(0.5, 1)
		drum(l, if i % 4 == 0 then "FarWarm" else "Far", V3(wx + dice(-9, 9), 6.2 + dice(0, 1) ^ 1.4 * 16, -15.62 + i * 0.002), Z, wide, 0.02)
	end
	for _, x in { -9.4, -3.1, 3.1, 9.4 } do
		block(l, "Frame", V3(0.7, 18, 0.9), CFrame.new(wx + x, 14.5, -15.35))
	end
	for _, y in { 5.7, 14, 23.3 } do
		block(l, "Frame", V3(19.5, 0.7, 0.95), CFrame.new(wx, y, -15.35))
	end
	block(l, "Frame", V3(21, 0.5, 2.4), CFrame.new(wx, 5.1, -15))
end

local function spanner(l: MeshKit.List, cf: CFrame, long: number, wide: number, slot: string)
	block(l, slot, V3(wide * 0.5, long - wide, 0.16), cf)
	local top, low = cf * CFrame.new(0, long / 2 - wide * 0.4, 0), cf * CFrame.new(0, -long / 2 + wide * 0.35, 0)
	drum(l, slot, top.Position, cf.ZVector, wide * 1.35, 0.2)
	block(l, "Hole", V3(wide * 0.56, wide * 0.8, 0.24), top * CFrame.new(0, wide * 0.42, 0))
	drum(l, slot, low.Position, cf.ZVector, wide * 1.1, 0.2)
	drum(l, "Hole", low.Position, cf.ZVector, wide * 0.6, 0.24)
end

local function pliers(l: MeshKit.List, at: Vector3, k: number)
	for _, s in { -1, 1 } do
		local a, b, c, d = at + V3(s * 0.16, 1.1, 0) * k, at + V3(s * 0.62, 0.1, 0) * k, at + V3(s * 0.74, -1.3, 0) * k, at + V3(s * 0.42, -2.7, 0) * k
		rod(l, "Grip", a, b, 0.3 * k)
		rod(l, "Grip", b, c, 0.34 * k)
		rod(l, "Grip", c, d, 0.32 * k)
		block(l, "Old", V3(0.34, 1.5, 0.26) * k, CFrame.new(at + V3(s * 0.2, 1.9, 0) * k) * CFrame.Angles(0, 0, s * 0.08))
	end
	drum(l, "Steel", at + V3(0, 1.15, 0) * k, Z, 0.7 * k, 0.4 * k)
end

local function hammer(l: MeshKit.List, at: Vector3, k: number)
	rod(l, "Handle", at - Y * 2.6 * k, at + Y * 1.8 * k, 0.42 * k)
	block(l, "Iron", V3(2.3, 0.8, 0.7) * k, CFrame.new(at + Y * 2.1 * k))
	drum(l, "Steel", at + V3(1.3, 2.1, 0) * k, X, 0.9 * k, 0.4 * k)
end

function PIECES.spanners(l)
	for i, long in { 3.2, 3.9, 4.6, 5.4, 6 } do
		spanner(l, CFrame.new(-2 + i * 1.45, 12.2 - long * 0.5, -15.6), long, 0.8 + i * 0.06, if i % 2 == 0 then "Steel" else "Old")
	end
end
function PIECES.pliers(l)
	pliers(l, V3(7.6, 9.6, -15.5), 1.2)
	pliers(l, V3(16.6, 9.4, -15.5), 1.1)
end
function PIECES.hammers(l)
	hammer(l, V3(10.8, 7.6, -15.4), 1.1)
	hammer(l, V3(13.8, 8.2, -15.4), 0.9)
end

function PIECES.vice(l)
	local v = CFrame.new(-11.8, 0, -8.2) * CFrame.Angles(0, math.rad(38), 0)
	drum(l, "Iron", v * V3(0, 0.3, 0), Y, 4.4, 0.6)
	block(l, "Iron", V3(2.6, 2.4, 2.4), v * CFrame.new(0, 1.7, 0))
	block(l, "Iron", V3(4.4, 1.9, 1.4), v * CFrame.new(0, 3.6, -1.1))
	block(l, "Iron", V3(4.4, 1.9, 1.3), v * CFrame.new(0, 3.6, 1.2))
	block(l, "Steel", V3(4.6, 0.7, 0.3), v * CFrame.new(0, 4.3, -0.3))
	block(l, "Steel", V3(4.6, 0.7, 0.3), v * CFrame.new(0, 4.3, 0.46))
	rod(l, "Steel", v * V3(0, 2.6, 1.6), v * V3(0, 2.6, 4), 0.6)
	rod(l, "Steel", v * V3(-1.6, 2.1, 3.7), v * V3(1.8, 3.2, 3.7), 0.24)
	ball(l, "Steel", V3(0.6, 0.6, 0.6), v * CFrame.new(-1.6, 2.1, 3.7))
	ball(l, "Steel", V3(0.6, 0.6, 0.6), v * CFrame.new(1.8, 3.2, 3.7))
end

function PIECES.brushes(l)
	drum(l, "Old", V3(-6.8, 1.1, -9.6), Y, 2, 2.2)
	for i = 0, 5 do
		local a = i * 1.05
		local foot, top = V3(-6.8 + math.cos(a) * 0.4, 1, -9.6 + math.sin(a) * 0.4), V3(-6.8 + math.cos(a) * 1.3, 4.6 + i % 3 * 0.6, -9.6 + math.sin(a) * 1.1)
		rod(l, if i % 2 == 0 then "Grip" else "Handle", foot, top, 0.2)
		local dir = (top - foot).Unit
		rod(l, "Brass", top, top + dir * 0.4, 0.26)
		rod(l, "Bristle", top + dir * 0.4, top + dir * 1.1, 0.3)
	end
end

function PIECES.jars(l)
	if MeshKit.meshesFor("workshop").shelf then -- glass does not bake: the jars on the uploaded shelf (upload/workshop.json)
		for i, slot in { "PaintSlate", "PaintRust", "PaintBone", "PaintSlate", "PaintRust" } do
			local at = V3(10.45 + i * 1.75, 15.65, -13.4 - i % 2 * 0.35)
			drum(l, slot, at + Y * 0.54, Y, 1.3, 1)
			drum(l, "Glass", at + Y * 0.72, Y, 1.44, 1.44)
			drum(l, "Old", at + Y * 1.55, Y, 1.37, 0.29)
		end
	end
	for _, jar in { { -4, -10.6, "PaintRust", 0.8, 1.5 }, { -2.2, -11.4, "PaintSlate", 0.8, 1.5 }, { -3, -8.8, "PaintBone", 0.8, 1.5 }, { 3, -11.6, "PaintSlate", 0.95, 2.3 }, { 11.6, -11, "PaintRust", 0.9, 1.8 } } :: { any } do
		local at, wide, tall = V3(jar[1], 0, jar[2]), jar[4], jar[5]
		drum(l, jar[3], at + Y * tall * 0.34, Y, wide * 1.8, tall * 0.62)
		drum(l, "Glass", at + Y * tall * 0.45, Y, wide * 2, tall * 0.9)
		drum(l, "Old", at + Y * tall * 0.97, Y, wide * 1.9, tall * 0.18)
	end
end

-- Half a plan of a plane as points from nose to tail, drawn twice in light lines
local function blueprint(l: MeshKit.List, slot: string, cf: CFrame, wide: number, deep: number, half: { Vector2 }, k: number)
	block(l, slot, V3(wide, 0.03, deep), cf)
	local function line(a: Vector2, b: Vector2, thick: number)
		local mid, way = (a + b) / 2, b - a
		block(l, "Line", V3(way.Magnitude, 0.012, thick), cf * CFrame.new(mid.X, 0.02, mid.Y) * CFrame.Angles(0, -math.atan2(way.Y, way.X), 0))
	end
	local w, d = wide / 2 - 0.3, deep / 2 - 0.3
	line(Vector2.new(-w, -d), Vector2.new(w, -d), 0.05)
	line(Vector2.new(-w, d), Vector2.new(w, d), 0.05)
	line(Vector2.new(-w, -d), Vector2.new(-w, d), 0.05)
	line(Vector2.new(w, -d), Vector2.new(w, d), 0.05)
	for i = 1, #half - 1 do
		for _, s in { -1, 1 } do
			line(Vector2.new(half[i].X * k, half[i].Y * k * s), Vector2.new(half[i + 1].X * k, half[i + 1].Y * k * s), 0.045)
		end
	end
	line(Vector2.new(-w, 0), Vector2.new(w, 0), 0.02)
end

function PIECES.plans(l)
	local jet = { { -5.6, 0 }, { -3.6, 0.5 }, { -1.6, 0.8 }, { 2, 3.6 }, { 3, 3.6 }, { 2.6, 1.1 }, { 4.6, 2.2 }, { 5.2, 2.2 }, { 4.6, 0.6 }, { 5, 0 } }
	local wing = { { -3.6, 0 }, { 2.8, 5.2 }, { 3.4, 4.6 }, { 1.6, 3 }, { 2.6, 2 }, { 1.5, 1 }, { 2.6, 0 } }
	local function points(list: { { number } }): { Vector2 }
		local out = {}
		for i, p in list do
			out[i] = Vector2.new(p[1], p[2])
		end
		return out
	end
	blueprint(l, "Print", CFrame.new(-3.6, 0.03, 1.6) * CFrame.Angles(0, math.rad(-17), 0), 14, 9.8, points(jet), 1.1)
	blueprint(l, "PrintB", CFrame.new(11.5, 0.05, -4.4) * CFrame.Angles(0, math.rad(14), 0), 12, 8.4, points(wing), 0.7)
end

function PIECES.caliper(l) -- a steel rule here
	local rule = CFrame.new(-8.2, 0.12, 0.6) * CFrame.Angles(0, math.rad(14), 0)
	block(l, "Steel", V3(7.4, 0.08, 0.7), rule)
	for i = 0, 17 do
		block(l, "Hole", V3(0.04, 0.02, if i % 5 == 0 then 0.4 else 0.22), rule * CFrame.new(-3.5 + i * 0.41, 0.05, -0.14))
	end
end

function PIECES.screwdriver(l)
	rod(l, "Grip", V3(-10.8, 0.4, 5.2), V3(-8.6, 0.4, 4), 0.7)
	rod(l, "Steel", V3(-8.6, 0.4, 4), V3(-5.4, 0.3, 2.3), 0.2)
end

function PIECES.spanner(l) -- the one that lies there
	spanner(l, CFrame.new(-6.6, 0.12, 5.6) * CFrame.Angles(math.rad(-90), 0, math.rad(-76)), 4.4, 0.8, "Steel")
	block(l, "Old", V3(5, 0.2, 0.5), CFrame.new(3.6, 0.14, 6.8) * CFrame.Angles(0, math.rad(-20), 0))
end

function PIECES.sprue(l) -- a frame of kit parts
	local kit = CFrame.new(7.4, 0.14, 4.6) * CFrame.Angles(0, math.rad(12), 0)
	for _, z in { -1.7, 0, 1.7 } do
		block(l, "Sprue", V3(7, 0.16, 0.16), kit * CFrame.new(0, 0, z))
	end
	for i = -3, 3 do
		block(l, "Sprue", V3(0.16, 0.16, 3.4), kit * CFrame.new(i * 1.16, 0, 0))
		if i % 2 == 0 then
			block(l, "Sprue", V3(0.8, 0.14, 1), kit * CFrame.new(i * 1.16 + 0.55, 0, 0.8))
		else
			drum(l, "Sprue", kit * V3(i * 1.16 + 0.55, 0, -0.8), Y, 0.8, 0.16)
		end
	end
end

function PIECES.bolts(l)
	for i = 1, 9 do
		local slot, long = if i % 2 == 0 then "Brass" else "Steel", dice(0.7, 1.3)
		local f = CFrame.new(dice(-9, 4), 0.2, dice(1.4, 6.6)) * CFrame.Angles(0, dice(0, 6), 0)
		rod(l, slot, f * V3(-long / 2, 0, 0), f * V3(long / 2, 0, 0), 0.22)
		drum(l, slot, f * V3(long / 2, 0, 0), f.XVector, 0.42, 0.2)
		drum(l, if i % 3 == 0 then "Brass" else "Old", V3(dice(-9, 4), 0.12, dice(1.4, 6.8)), Y, dice(0.34, 0.56), 0.2)
	end
end

local LAMP, DOWN = V3(-6.9, 9.9, -3.4), V3(0.437, -0.841, 0.319).Unit
function PIECES.lamp(l) -- an enamel shade in rings, wide at the open end, on a jointed arm
	for _, ring in { { 0, 4.7, 0.3 }, { 0.3, 4.3, 0.42 }, { 0.66, 3.8, 0.42 }, { 1.02, 3.1, 0.42 }, { 1.36, 2.3, 0.4 }, { 1.8, 1.4, 0.7 }, { 2.4, 1.1, 0.6 } } do
		drum(l, "Shade", LAMP - DOWN * ring[1], DOWN, ring[2], ring[3])
	end
	drum(l, "Inner", LAMP + DOWN * 0.16, DOWN, 4.3, 0.04)
	-- the uploaded shade has no bulb in it, and is open further down
	l.keep = true
	ball(l, "Bulb", V3(1.24, 1.24, 1.24), CFrame.new(LAMP + DOWN * (if MeshKit.meshesFor("workshop").lamp then 0.4 else 0.1)))
	l.keep = false
	local neck, elbow, foot = LAMP - DOWN * 2.6, V3(-12, 14.2, -9.5), V3(-9.6, 0.6, -12.9)
	for _, z in { -0.16, 0.16 } do
		rod(l, "Old", neck + Z * z, elbow + Z * z, 0.18)
		rod(l, "Old", elbow + Z * z, foot + Z * z, 0.18)
	end
	drum(l, "Brass", elbow, Z, 0.84, 0.7)
	drum(l, "Brass", neck, Z, 0.8, 0.6)
	drum(l, "Shade", foot - Y * 0.25, Y, 3.4, 0.7)
end

local STAND_FOOT = V3(-1.76, 0, -0.99) -- of the uploaded one
-- A steel foot with an arm that bends up to `top` (studs)
local function stand(at: Vector3, top: Vector3): Model
	local l = MeshKit.list("stand")
	drum(l, "Iron", at + Y * 0.15, Y, 4.8, 0.3)
	drum(l, "Iron", at + Y * 0.33, Y, 4.5, 0.1)
	drum(l, "Brass", at + Y * 0.36, Y, 3.4, 0.08)
	drum(l, "Iron", at + Y * 0.37, Y, 3.22, 0.09)
	drum(l, "Rubber", at + Y * 0.55, Y, 0.66, 0.44)
	local a, b = at + Y * 1.5, V3(at.X * 0.45 + top.X * 0.55, top.Y * 0.72, at.Z * 0.45 + top.Z * 0.55)
	rod(l, "Iron", at + Y * 0.3, a, 0.33)
	rod(l, "Iron", a, b, 0.33)
	rod(l, "Iron", b, top, 0.33)
	for _, p in { a, b } do
		ball(l, "Iron", V3(0.33, 0.33, 0.33), CFrame.new(p))
	end
	local model = MeshKit.build("Stand", l.specs, COLORS, { meshes = "stand" })
	local mesh = model:FindFirstChild("stand_Baked")
	if mesh and mesh:IsA("BasePart") then -- one mesh for every stand: made for yours, turned and stretched for the others
		local reach, made = top - at, V3(-2.09, 4.74, 0.16) - STAND_FOOT
		local turn = CFrame.Angles(0, math.atan2(-reach.Z, reach.X) - math.atan2(-made.Z, made.X), 0)
		local k = reach.Y / made.Y
		local joint: any = (model.PrimaryPart :: BasePart):FindFirstChild("stand_Baked")
		local middle = joint.C0.Position - STAND_FOOT
		mesh.Size *= V3(1, k, 1)
		joint.C0 = CFrame.new(at) * turn * CFrame.new(middle * V3(1, k, 1))
		mesh.CFrame = joint.C0
	end
	MeshKit.place(model, AT)
	return model
end

local NO_SHADOW = { bench = true, wall = true, window = true, lamp = true, plans = true }

-- The lamp hangs elsewhere: its light stays
local slid = Vector3.zero -- studs
local function slide(home: Instance?, to: Vector3)
	local model: any = home and home:FindFirstChild("Workshop")
	if not model or (to - slid).Magnitude < 0.02 then
		return
	end
	for _, joint in model.PrimaryPart:GetChildren() do
		if joint:IsA("JointInstance") and joint.Part1 and joint.Part1:GetAttribute("Piece") == "lamp" then
			joint.C0 += to - slid
		end
	end
	slid = to
end

local function workshop(home: Instance)
	seed = 7
	local specs: { MeshKit.Spec } = {}
	for _, name in { "bench", "wall", "window", "spanners", "pliers", "hammers", "vice", "brushes", "jars", "plans", "caliper", "screwdriver", "spanner", "sprue", "bolts", "lamp" } do
		local l = MeshKit.list(name)
		PIECES[name](l)
		table.move(l.specs, 1, #l.specs, #specs + 1, specs)
	end
	local model = MeshKit.build("Workshop", specs, COLORS, { scale = UNIT, meshes = "workshop" })
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Material == NEON or NO_SHADOW[part:GetAttribute("Piece") or ""]) then
			part.CastShadow = false
		end
	end
	slid = Vector3.zero
	MeshKit.place(model, AT)
	model.Parent = home
	if Theme.Picture.window ~= "" then -- shines by itself: a lit picture would be black at night
		local pane = Instance.new("Part")
		pane.Name = "Night"
		pane.Anchored, pane.CanCollide, pane.CanQuery, pane.CanTouch, pane.CastShadow = true, false, false, false, false
		pane.Size, pane.Transparency = V3(19, 18, 0.05) * UNIT, 1
		pane.CFrame = AT * CFrame.new(V3(-13, 14.5, -15.56) * UNIT)
		local gui: any = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 0, 1
		gui.SizingMode, gui.CanvasSize = Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(1024, 970)
		local image = Instance.new("ImageLabel")
		image.Size, image.BackgroundTransparency, image.Image = UDim2.fromScale(1, 1), 1, Theme.Picture.window
		image.Parent = gui
		gui.Parent = pane
		pane.Parent = model
	end
	mount = stand(V3(-1.76, 0, -1), HERO - V3(0, 0.5, 0.2))
end

-- Judged in Studio, where lamps are much stronger close by than in our own pictures. front and right shine into the
-- pilots' faces: worked out from a Studio picture so that white skin stays a light grey. What the plane lost gets it back from jet,
-- which is so narrow that it passes the owner by. All of it judged on white planes with GAIN=10 (docs/TECH.md)
local LIGHT = { lamp = 0.3, lampBack = 7, lampAngle = 78, front = 0.38, right = 0.6, jet = 0.24, moon = 0.42, night = 0.26, vice = 3.4 }

local function build(): Folder
	local home = Instance.new("Folder")
	home.Name = "HangarSet"
	workshop(home)
	-- light: the warm lamp, moon and night through the window, a cool rim, a soft front, a little orange from the right
	local lampAt = LAMP * UNIT
	-- (the lamp's light comes from well above its shade: from inside it the wing right under it is burnt white and the bench stays dark)
	light(home, lampAt - DOWN * LIGHT.lampBack, "SpotLight", { Name = "BenchLight", Aim = lampAt + DOWN * 10, Angle = LIGHT.lampAngle, Range = 44, Brightness = LIGHT.lamp, Color = rgb(255, 186, 110), Shadows = true })
	light(home, V3(-15, 21.5, -16.6), "SpotLight", { Aim = V3(0, 2.2, 0), Angle = 60, Range = 60, Brightness = LIGHT.moon, Color = rgb(128, 176, 255), Shadows = false })
	light(home, V3(-14.3, 14, -16.4), "SpotLight", { Aim = V3(0, 2.2, 0), Angle = 120, Range = 40, Brightness = LIGHT.night, Color = rgb(110, 160, 255), Shadows = false })
	light(home, V3(16.5, 14.3, -14.3), "SpotLight", { Aim = V3(8.8, 5.5, -6.6), Angle = 90, Range = 24, Brightness = 1.3, Color = rgb(120, 160, 230), Shadows = false })
	light(home, V3(6.6, 15.4, 17.6), "SpotLight", { Name = "FrontLight", Aim = V3(0, 4.4, 0), Angle = 60, Range = 40, Brightness = LIGHT.front, Color = rgb(240, 236, 236), Shadows = false })
	light(home, V3(16.5, 3.3, 4.4), "SpotLight", { Name = "RightLight", Aim = V3(2.2, 4.4, 0), Angle = 80, Range = 24, Brightness = LIGHT.right, Color = rgb(255, 140, 70), Shadows = false })
	light(home, V3(4, 16, -6), "SpotLight", { Aim = V3(8, 11, -17), Angle = 110, Range = 24, Brightness = 2.5, Color = rgb(255, 206, 150), Shadows = false }) -- the tools on the wall
	light(home, V3(-16, 8.5, 3), "SpotLight", { Name = "ViceLight", Aim = V3(-12.2, 3.4, -7.8), Angle = 36, Range = 22, Brightness = LIGHT.vice, Color = rgb(255, 214, 170), Shadows = false }) -- dark iron on the left; past the plane
	light(home, V3(-4, 15, 17.6), "SpotLight", { Name = "JetLight", Aim = HERO - X, Angle = 26, Range = 40, Brightness = LIGHT.jet, Color = rgb(240, 236, 236), Shadows = false })
	return home
end

-- The plane -----------------------------------------------------------------------------------------------------

function HangarSet.fit(id: string): number
	return FIT[id] or 1
end

local function park() -- your plane and its stand, if they are to be seen
	local parent = if hidden then nil else folder
	if current then
		current.model.Parent = parent
	end
	if mount then
		mount.Parent = if demo then folder else parent -- a missile stands there too
	end
end

-- inPlace: the same plane, better drawn: takes the old one's place in the same frame instead of flying in
function HangarSet.plane(model: Model, key: string, inPlace: boolean?)
	if current and current.key == key then
		model:Destroy()
		return
	end
	if current and inPlace then
		local old = current.model
		MeshKit.place(model, (old.PrimaryPart :: BasePart).CFrame)
		current = { model = model, key = key, spin = current.spin }
		park()
		old:Destroy()
		return
	end
	if leaving then
		leaving.model:Destroy()
		leaving = nil
	end
	if current then
		leaving = { model = current.model, t = 0 }
	end
	arrive = if current and shown then 0 else 1
	current = { model = model, key = key, spin = 0 }
	park()
end

function HangarSet.hide(on: boolean)
	hidden = on
	park()
end

function HangarSet.demo(id: string?)
	if folder then
		Demo.show(id, folder, AT * CFrame.new(HERO + V3(0, 0.35, 0)))
		demo = id ~= nil
		park()
	end
end

function HangarSet.next(model: Model?, key: string)
	if waiting and waiting.key == key then
		if model then
			model:Destroy()
		end
		return
	end
	if waiting then
		waiting.model:Destroy()
		waiting = nil
	end
	if model then
		waiting = { model = model, key = key, spin = 0 }
		MeshKit.place(model, AT * CFrame.new(NEXT) * NEXT_TURN)
		stand(V3(6.2, 0, -10.3), NEXT + V3(0.4, -0.4, -0.5)).Parent = model -- they come and go together
		model.Parent = folder
	end
end

-- The uploaded meshes came while the bench was standing. All in one go: no frame without a bench. The camera knows nothing of it
local SETS = { "soft", "workshop", "stand" }
local plain, came = false, false -- built without them; they are here now
local function rebuild(home: Folder)
	local old = home:FindFirstChild("Workshop")
	if old then
		old:Destroy()
	end
	if mount then
		mount:Destroy()
	end
	workshop(home)
	park()
end

local function freshen()
	if folder and plain and came and shown and shot ~= SHOTS.winner then -- in flight and on the results it waits for the menu
		plain = false
		rebuild(folder)
	end
end

-- The pilots ----------------------------------------------------------------------------------------------------------------
-- Where they stand is said in the picture, so that they are as big and as free on every screen: x across it (0..1), how far
-- from the lens, how big, how far turned away from you (degrees)
type Spot = { shot: string, x: number, far: number, size: number, turn: number }
export type Person = { who: number?, kind: number, at: string }
type Stood = { key: string, spot: Spot, mini: Cast.Mini, since: number, star: boolean }
local STAND: { [string]: Spot } = {
	owner = { shot = "home", x = 0.572, far = 22.6, size = 1.3, turn = 12 },
	star = { shot = "winner", x = 0.5, far = 12.8, size = 1.3, turn = 8 },
	left = { shot = "winner", x = 0.695, far = 16, size = 1.2, turn = 4 },
	right = { shot = "winner", x = 0.875, far = 16, size = 1.2, turn = -6 },
}
local crew: { [string]: Stood } = {}
local bench: Folder? = nil

local lens: (Shot) -> CFrame
local function standing(spot: Spot): CFrame
	local view = SHOTS[spot.shot]
	local cf = lens(view)
	local e = cf.Position
	local ahead = (cf.LookVector * V3(1, 0, 1)).Unit
	local p = ahead * spot.far + Y * (2.6 * spot.size - e.Y)
	local wide = p:Dot(cf.LookVector) * math.tan(math.rad(view.fov / 2)) * aspect
	p = e + p + cf.RightVector * (spot.x * 2 - 1) * wide
	local feet = V3(p.X, 0.06, p.Z)
	return CFrame.lookAt(feet, V3(e.X, feet.Y, e.Z)) * CFrame.Angles(0, math.rad(spot.turn), 0)
end

-- The two lamps that shine into your face on the menu stand to the winner on the end screen just as they do to you: seen from him
-- (he looks along -Z) { where, what they aim at }. So he is as bright as you are there, wherever the screen puts him
local FACE: { [string]: { Vector3 } } = {
	FrontLight = { V3(-0.6, 15.3, -18), V3(3.5, 4.3, 0.4) },
	RightLight = { V3(-12.2, 3.2, -6.3), V3(1.3, 4.3, 0.1) },
}
local JET = CFrame.lookAt(V3(-4, 15, 17.6), HERO - X)
local lit: CFrame? = nil -- where he stands whom they follow
local home: { [string]: CFrame } = {} -- their places on the menu
local function follow(star: CFrame?)
	if not folder or star == lit then
		return
	end
	for name, from in FACE do
		local lamp: any = folder:FindFirstChild(name, true)
		local holder = lamp.Parent
		home[name] = home[name] or holder.CFrame
		holder.CFrame = if star then CFrame.lookAt((AT * star) * from[1], (AT * star) * from[2]) else home[name]
	end
	local jet: any = folder:FindFirstChild("JetLight", true)
	-- the winners stand in it: there it goes over their heads, to the nose beside them
	jet.Parent.CFrame = AT * (if star then CFrame.lookAt(V3(-4, 17, 13), V3(0.8, 5, 2.8)) else JET)
	jet.Angle = if star then 24 else 26
	if star then
		slide(folder, Vector3.zero)
	end
	lit = star
end

function HangarSet.crew(people: { Person })
	follow(if #people > 0 and people[1].at == "star" then standing(STAND.star) else nil)
	local want: { [string]: Person } = {}
	for _, person in people do
		want[person.at] = person
	end
	for at, stood in crew do
		if not want[at] then
			stood.mini.model:Destroy()
			crew[at] = nil
		end
	end
	local parent = bench or Instance.new("Folder")
	parent.Name = "Crew"
	bench = parent
	parent.Parent = folder
	for at, person in want do
		local key = `{person.who}{person.kind}{Avatars.ready(person.who)}`
		local old = crew[at]
		if not old or old.key ~= key then
			if old then
				old.mini.model:Destroy()
			end
			local spot = STAND[at]
			local mini = Cast.mini(parent, person.who, person.kind, spot.size)
			mini.model.Name = at
			crew[at] = { key = key, spot = spot, mini = mini, since = if old then old.since else clock, star = at == "star" }
		end
	end
end


local function pose(stood: Stood)
	local t = clock - stood.since
	local spot = stood.spot
	local round = t % (if stood.star then 5 else 7) -- waves, rests, waves
	local wave = math.clamp(math.min(round / 0.3, (3.2 - round) / 0.4), 0, 1)
	local jump = if t < 0.9 and stood.star then math.abs(math.sin(t / 0.9 * math.pi * 2)) * 0.7 * (1 - t / 0.9) else 0
	local breath = math.sin(clock * 1.7 + spot.x * 9)
	local cheer = if stood.star and round > 3.6 and round < 4.6 then math.sin((round - 3.6) * math.pi) else 0
	local at = standing(spot)
	if stood.star then
		follow(at)
	end
	stood.mini.pose(AT * at * CFrame.new(0, jump, 0), {
		drop = 0.02 + breath * 0.012,
		lean = V3(0, breath * 1.5, wave * -3),
		head = V3(-3 + breath * 1.5, wave * 6, wave * 5),
		armR = V3(4, 0, 9 + wave * 138 + wave * math.sin(t * 11) * 15 + cheer * 150),
		elbowR = 14 + wave * 14,
		armL = V3(-12, 0, 34 + cheer * 120),
		elbowL = 58 - cheer * 40,
		legL = V3(0, 0, 5),
		legR = V3(0, 0, 5),
	})
end

function HangarSet.face(at: string): (number?, number?)
	local stood = crew[at]
	if not stood then
		return nil, nil
	end
	local spot = stood.spot
	local cf = lens(SHOTS[spot.shot])
	local p = cf:PointToObjectSpace((standing(spot) * CFrame.new(0, 4.4 * spot.size, 0)).Position)
	local tall = math.tan(math.rad(SHOTS[spot.shot].fov / 2)) * -p.Z
	return 0.5 + p.X / (2 * tall * aspect), 0.5 - p.Y / (2 * tall)
end

function HangarSet.jet(): boolean -- a jet stands here, engine running
	return shown and current ~= nil and current.model:GetAttribute("Jet") ~= nil
end

function HangarSet.key(): string
	return if current then current.key else ""
end

function HangarSet.tap()
	tapped = 0
end

function HangarSet.frame(x: number)
	sideGoal = x
	if not shown then
		side = x
	end
end

function HangarSet.shot(name: string, now: boolean?)
	local next = SHOTS[name] or SHOTS.home
	if next ~= shot then
		from, shot, moved = shot, next, if now then 1 else 0
	end
end

local function eye(): (CFrame, number)
	local k = moved * moved * (3 - 2 * moved)
	local e, l, fov = from.eye:Lerp(shot.eye, k), from.look:Lerp(shot.look, k), from.fov + (shot.fov - from.fov) * k
	-- never quite still
	e = l + CFrame.Angles(0, math.sin(clock * 0.21) * 0.035, 0) * (e - l) + V3(0, math.sin(clock * 0.33) * 0.2, 0)
	-- slides the plane to one side of the picture
	local wide = (e - l).Magnitude * math.tan(math.rad(fov / 2)) * aspect
	local up = ((from.up or 0) + ((shot.up or 0) - (from.up or 0)) * k) * wide / aspect
	return AT * CFrame.lookAt(e, l) * CFrame.new(-side * wide, -up, 0), fov
end

-- That shot at rest, where the camera is going
function lens(of: Shot): CFrame
	local e = of.eye
	local tall = (e - of.look).Magnitude * math.tan(math.rad(of.fov / 2))
	return CFrame.lookAt(e, of.look) * CFrame.new(-sideGoal * tall * aspect, -(of.up or 0) * tall, 0)
end

-- Where something of the set is in the picture, 0..1 from the top left: "plane" | "next"
function HangarSet.spot(name: string): (number, number)
	local cf, fov = eye()
	local p = cf:PointToObjectSpace((AT * CFrame.new(if name == "next" then NEXT + V3(-0.4, 0.4, 1) else HERO)).Position)
	local tall = math.tan(math.rad(fov / 2)) * -p.Z
	return 0.5 + p.X / (2 * tall * aspect), 0.5 - p.Y / (2 * tall)
end

function HangarSet.within(screen: UiKit.Screen, x: number, y: number): (number, number)
	local all = glass
	if not all then
		return x * screen.width, y * screen.height
	end
	local corner = screen.gui.AbsolutePosition - all.gui.AbsolutePosition
	return (x * all.glass.X - corner.X) / screen.scale, (y * all.glass.Y - corner.Y) / screen.scale
end

-- whole: how wide plane and pilot are together at full size, in heights of the picture; most: never bigger than this; hand: from
-- his middle to his hand and a gap; nose: how far right of the middle he stands at most; apart: from the nose to his middle
local ROOM = { apart = 0.1435, whole = 1.25, most = 0.93, hand = 0.175, nose = 0.16 }
-- a little smaller and lower than there is room for: the logo hangs over the tail. up: see Shot
local LOGO = { desk = { k = 0.96, up = 0.06 }, phone = { k = 0.84, up = 0.015 } }
local SHADE = { at = (LAMP + DOWN * 0.1) * UNIT, wide = 2.55 * UNIT, gap = 14 } -- the open end of the lamp; pixels it stays away from the logo

-- Beside the logo if the shade fits before the next plane's plate, else higher up
local function clear(screen: UiKit.Screen, logo: { right: number, top: number, free: number })
	local all = glass :: UiKit.Screen
	local cf, tall = lens(SHOTS.home), all.glass.Y / 2 / math.tan(math.rad(SHOTS.home.fov / 2))
	local left: number = math.huge
	local low: number = -math.huge
	local right: number = -math.huge
	local near: number = math.huge
	for i = 1, 16 do
		local a = i * math.pi / 8
		local p = cf:PointToObjectSpace(SHADE.at + CFrame.lookAt(V3(0, 0, 0), DOWN) * (V3(math.cos(a), math.sin(a), 0) * SHADE.wide))
		left, low = math.min(left, p.X / -p.Z), math.max(low, p.Y / p.Z)
		right = math.max(right, p.X / -p.Z)
		near = math.min(near, -p.Z)
	end
	local function px(across: number): number -- from the middle of the glass
		return across * screen.scale + screen.gui.AbsolutePosition.X - all.gui.AbsolutePosition.X - all.glass.X / 2
	end
	local aside = math.max(px(logo.right) + SHADE.gap - left * tall, 0)
	if right * tall + aside < px(logo.free) - 6 then
		slide(folder, cf.RightVector * (aside / tall * near))
	else
		local top = logo.top * screen.scale + screen.gui.AbsolutePosition.Y - all.gui.AbsolutePosition.Y - all.glass.Y / 2
		slide(folder, cf.UpVector * (math.max((low :: number) * tall - top + SHADE.gap * 0.6, 0) / tall * -cf:PointToObjectSpace(SHADE.at).Z * 1.1))
	end
end

function HangarSet.room(screen: UiKit.Screen, x: number, logo: { right: number, top: number, free: number }?)
	local all = glass
	if all then
		local wide = all.glass.X / all.glass.Y
		local at = (x * screen.scale + screen.gui.AbsolutePosition.X - all.gui.AbsolutePosition.X) / all.glass.X
		-- the narrower the picture left of the posters, the further back the lens stands: plane and pilot fit there side by side,
		-- and the wing stays clear of the name and the doors under it
		local plan = if screen.height < Ui.Scale.small then LOGO.phone else LOGO.desk
		local k = math.clamp(at * wide / ROOM.whole, 0.55, ROOM.most) * plan.k
		SHOTS.home.fov = math.deg(2 * math.atan(math.tan(math.rad(HOME_FOV / 2)) / k))
		SHOTS.home.up = plan.up
		local stands = math.min(at - ROOM.hand * k / wide, 0.5 + ROOM.nose * k / wide)
		STAND.owner.x = stands
		HangarSet.frame(math.min(2 * (stands - 0.5) - 2 * (ROOM.apart * k / wide - 0.0075), 0)) -- the nose never in his face
		if logo and shot == SHOTS.home then
			clear(screen, logo)
		end
	end
end

local stood = 0 -- seconds the camera has been here, with this light

local function step(dt: number)
	clock += dt
	stood = if Lighting:FindFirstChild("FilmGrade") then 0 else stood + math.min(dt, 0.1)
	tapped += dt
	moved = math.min(moved + dt / 0.9, 1)
	arrive = math.min(arrive + dt / 0.8, 1)
	side += (sideGoal - side) * (1 - math.exp(-6 * dt))
	Demo.step(dt)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		if glass and glass.glass.Y > 0 then
			aspect = glass.glass.X / glass.glass.Y
		end
		camera.CFrame, camera.FieldOfView = eye()
	end
	if current then
		local rock = if tapped < 1 then math.sin(tapped * 24) * 0.05 * (1 - tapped) else 0
		local away = (1 - arrive) ^ 2 -- in from the window, onto the stand
		local idle = CFrame.Angles(math.sin(clock * 0.7) * 0.008, math.sin(clock * 0.5) * 0.014, rock + math.sin(clock * 0.9) * 0.012 - away)
		MeshKit.place(current.model, AT * CFrame.new(HERO + V3(-away * 12, away * 5, -away * 9)) * TURN * idle)
		current.spin += dt * (if tapped < 1.4 or arrive < 1 then 40 else 18)
		if current.model:GetAttribute("Jet") then
			PlaneModel.animate(current.model, clock, if tapped < 1.4 or arrive < 1 then 1.1 else 0.4, false, math.clamp(math.sin(clock * 1.1) * 3, -1, 1) * 0.5 + 0.5)
		else
			PlaneModel.spin(current.model, current.spin, true, 0.985) -- fainter than in flight: here you look at the plane, not at its speed
		end
	end
	for _, stood in crew do
		pose(stood)
	end
	if leaving then
		leaving.t += dt / 0.55
		local t = leaving.t
		if t >= 1 then
			leaving.model:Destroy()
			leaving = nil
		else -- takes off over your head
			MeshKit.place(leaving.model, AT * CFrame.new(HERO + V3(t * t * 16, 2 * t + t * t * 9, t * t * 26)) * TURN * CFrame.Angles(t * 0.5, 0, t * 0.5))
		end
	end
end

-- Light belongs to the map while you fly; here it is night
local MOOD: { [string]: any } = {
	Ambient = rgb(66, 70, 82), -- the stand and the tools are dark metal: with less they are black on the best graphics
	OutdoorAmbient = rgb(66, 70, 82),
	Brightness = 0,
	ClockTime = 0,
	ExposureCompensation = 0.15,
	EnvironmentDiffuseScale = 0.1,
	EnvironmentSpecularScale = 0.3, -- all there is to reflect is the night: metal shows its own colour instead
}
-- What the map hangs into the air stays out of here
local AIR: { [string]: { [string]: any } } = {
	HouseGrade = { Enabled = false },
	HouseBloom = { Enabled = false },
	HouseRays = { Enabled = false },
	Atmosphere = { Density = 0 },
}
local function put(thing: any, values: { [string]: any })
	for key, value in values do
		local now = thing[key]
		local same = now == value
		if type(now) == "number" then
			same = math.abs(now - value) < 1e-3
		elseif typeof(now) == "Color3" then
			same = math.abs(now.R - value.R) + math.abs(now.G - value.G) + math.abs(now.B - value.B) < 0.01
		end
		if not same then
			thing[key] = value
		end
	end
end
-- Every frame: a map that comes meanwhile brings its own light. A film over the menu has the light to itself
local early = false -- behind the loading page the set and its lamps stand already, but the light of the map is still wanted
local function hold()
	if early or Lighting:FindFirstChild("FilmGrade") then
		return
	end
	put(Lighting, MOOD)
	for name, values in AIR do
		local thing = Lighting:FindFirstChild(name)
		if thing then
			put(thing, values)
		end
	end
end

-- The light of the map we are in now, which need not be the one we came from
local function giveBack()
	for _, name in { "HouseGrade", "HouseBloom" } do
		local thing: any = Lighting:FindFirstChild(name)
		if thing then
			thing.Enabled = true
		end
	end
	Quality.relight()
end

-- Lens: your plane is sharp, the wall and the things in front are not (Roblox leaves that out on weak devices); warm, a bit more contrast
local lensFx: { any } = {}
local function lensOn(on: boolean)
	if on and #lensFx == 0 then
		for class, props in {
			DepthOfFieldEffect = { FocusDistance = 21, InFocusRadius = 5, FarIntensity = 0.35, NearIntensity = 0.2 },
			ColorCorrectionEffect = { Contrast = 0.12, TintColor = rgb(255, 250, 242) },
			BloomEffect = { Intensity = 0.35, Size = 30, Threshold = 1.4 },
		} :: { [string]: { [string]: any } } do
			local effect: any = (Instance :: any).new(class)
			effect.Name = "Bench" .. class
			for key, value in props do
				effect[key] = value
			end
			table.insert(lensFx, effect)
		end
	end
	for _, effect in lensFx do
		effect.Parent = if on then Lighting else nil
	end
end

function HangarSet.show(on: boolean, soon: boolean?)
	early = on and soon == true
	if on == shown then
		if on then
			hold()
		end
		return
	end
	shown = on
	if on then
		if not glass then
			glass = UiKit.screen("Glass", 0, true)
		end
		local home = folder or build()
		if not folder then
			plain = not MeshKit.ready(SETS)
			MeshKit.onReady(function()
				task.spawn(function()
					MeshKit.preload(SETS)
					came = true
					freshen()
				end)
			end, SETS)
		end
		folder = home
		freshen()
		home.Parent = workspace
		park()
		if waiting then
			waiting.model.Parent = home
		end
		if bench then
			bench.Parent = home
		end
		hold()
		lensOn(true)
		stood = 0
		step(0) -- the camera is here from the first moment: Roblox lights only what is about it
		RunService:BindToRenderStep("HangarSet", Enum.RenderPriority.Camera.Value + 2, step)
		RunService:BindToRenderStep("HangarLight", Enum.RenderPriority.Last.Value + 1, hold) -- after Effects, which leans Ambient to the room
	else
		RunService:UnbindFromRenderStep("HangarSet")
		RunService:UnbindFromRenderStep("HangarLight")
		lensOn(false)
		if folder then
			folder.Parent = nil
		end
		HangarSet.crew({})
		giveBack()
	end
end

-- Everything in it, and whether the bench has its own meshes (or none will come)
function HangarSet.model(): Instance?
	return folder
end
function HangarSet.settled(): boolean
	return folder ~= nil and not plain
end

function HangarSet.stood(): number
	return if shown then stood else 0
end

function HangarSet.shown(): boolean
	return shown
end

return HangarSet
