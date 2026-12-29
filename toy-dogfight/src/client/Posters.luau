--!strict
-- Film posters for the missions: night, one hard light, somebody very big. Small real 3D scenes in a ViewportFrame, until
-- painted pictures are uploaded (Theme.Picture.poster); after the paintings in previews/ui/menu3.
--   Posters.new(id, props, parent, options): Poster     id "toystorm" | "rubberduck" | "bigbones" | "battle"; `dark`: only shapes
--   Posters.crumbs(), skull(), ship(): Model            General Crumbs from the chest up, Rexy's head, the Soggy Biscuit
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GeneralModel = require(Shared.GeneralModel)
local MeshKit = require(Shared.MeshKit)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local Theme = require(Shared.Config.Theme)
local Bold = require(script.Parent.Bold)
local OpArt = require(script.Parent.OpArt)
local UiKit = require(script.Parent.UiKit)

local V3, rgb, cfn, angles = Vector3.new, Color3.fromRGB, CFrame.new, CFrame.Angles
local Y, Z = Vector3.yAxis, Vector3.zAxis
local rad = math.rad
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local NEON = Enum.Material.Neon
type List = MeshKit.List

local Posters = {}

local PAINT: MeshKit.Finishes = {
	BlockA = { color = rgb(150, 66, 44) },
	BlockB = { color = rgb(96, 82, 84) },
	BlockC = { color = rgb(176, 112, 62) },
	BlockD = { color = rgb(74, 72, 92) },
	Flag = { color = rgb(196, 52, 38) },
	FlagBlue = { color = rgb(46, 104, 206) },
	RedA = { color = rgb(142, 48, 40) },
	RedB = { color = rgb(104, 40, 42) },
	BlueA = { color = rgb(44, 78, 142) },
	BlueB = { color = rgb(38, 58, 104) },
	Lit = { color = rgb(255, 196, 104), material = NEON },
	Ember = { color = rgb(255, 120, 40), material = NEON, clear = 0.966 },
	Moon = { color = rgb(214, 232, 236), material = NEON },
	MoonGlow = { color = rgb(120, 190, 214), material = NEON, clear = 0.97 },
	MoonWarm = { color = rgb(226, 226, 222), material = NEON },
	Bar = { color = rgb(18, 34, 48) },
	BarBlue = { color = rgb(12, 26, 62) },
	Wave = { color = rgb(22, 50, 62), reflect = 0.1 },
	WaveUp = { color = rgb(48, 92, 104), reflect = 0.1 },
	Foam = { color = rgb(190, 214, 220) },
	RedGlow = { color = rgb(255, 60, 40), material = NEON, clear = 0.97 },
	BlueGlow = { color = rgb(50, 130, 255), material = NEON, clear = 0.97 },
	RedTrail = { color = rgb(255, 130, 90), material = NEON, clear = 0.6 },
	BlueTrail = { color = rgb(120, 190, 255), material = NEON, clear = 0.6 },
	Spark = { color = rgb(255, 226, 180), material = NEON, clear = 0.2 },
}

-- The stars of the show ----------------------------------------------------------------------------------------------

function Posters.crumbs(scale: number?): Model
	return GeneralModel.build({ scale = (scale or 1) * 4.2, bust = true })
end

-- Rexy's head, his nose towards -Z, the jaw hanging open
local function skull(l: List)
	OpArt.head(l)
	local from = #l.specs
	OpArt.jaw(l)
	for i = from + 1, #l.specs do
		local spec = l.specs[i]
		spec.cf = cfn(0, 5.4, -7) * angles(rad(-26), 0, 0) * spec.cf
	end
end

local function ship(l: List)
	OpArt.hull(l)
	local from = #l.specs
	for _, z in { -5, 9 } do
		OpArt.mast(l)
		for k = from + 1, #l.specs do
			local spec = l.specs[k]
			spec.cf = cfn(0, 10, z) * spec.cf
		end
		from = #l.specs
	end
end

local function make(name: string, draw: (List) -> (), scale: number?): Model
	local list = MeshKit.list(name)
	draw(list)
	return MeshKit.build(name, list.specs, OpArt.Paint, { scale = scale })
end
function Posters.skull(scale: number?): Model
	return make("Rexy", skull, scale)
end
function Posters.ship(scale: number?): Model
	return make("Soggy", ship, scale)
end

-- The pictures ------------------------------------------------------------------------------------------------------
-- The lens is at the origin and looks along -z, 40 degrees high: at 30 studs a poster is about 16 wide and 22 high

type Scene = { sky: { Color3 }, light: Color3, from: Vector3, ambient: Color3, title: { string }, draw: (Instance, boolean) -> () }

-- `night`: how far everything of it goes under in `into`
local function put(world: Instance, model: Model, cf: CFrame, dark: boolean?, into: Color3?, night: number?)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Material ~= NEON then
			if dark then
				part.Color, part.Reflectance = rgb(8, 10, 14), 0
			elseif into then
				part.Color = part.Color:Lerp(into, night or 0.5)
			end
		end
	end
	MeshKit.place(model, cf)
	model.Parent = world
end

local function jet(world: Instance, cf: CFrame, scale: number, team: number, into: Color3, night: number)
	put(world, PlaneModel.build("talon", { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = team } :: any, { detail = false, scale = scale }), cf, false, into, night)
end

-- A soft light in the air: thin discs, one in front of the other
local function glow(l: List, slot: string, at: Vector3, wide: number, tall: number, n: number)
	for i = 1, n do
		local k = i / n
		ball(l, slot, V3(wide * k, tall * k, 0.1), cfn(at + Z * i * 0.05))
	end
end

local SCENES: { [string]: Scene } = {}

SCENES.toystorm = {
	sky = { rgb(20, 24, 58), rgb(58, 26, 44), rgb(120, 40, 22) },
	light = rgb(255, 150, 84),
	from = V3(-0.7, -0.4, 0.45), -- from the right, a little behind him
	ambient = rgb(60, 50, 66),
	title = { "TOY", "RAID" },
	draw = function(world, dark)
		local l = MeshKit.list("fort")
		glow(l, "Ember", V3(9, 2, -74), 46, 54, 18)
		-- Fort Crumbs, out of building blocks: a wall, two corner towers, a keep
		local z = -38
		local slots = { "BlockA", "BlockB", "BlockC", "BlockD" }
		local function wall(x: number, wide: number, rows: number, dz: number)
			for row = 0, rows - 1 do
				for i = 0, wide - 1 do
					block(l, slots[(i * 3 + row * 5 + math.floor(x * 7)) % 4 + 1], V3(1.78, 1.78, 1.78), cfn(x + (i - (wide - 1) / 2) * 1.8, -12.4 + row * 1.8, z + dz))
				end
			end
			for i = 0, wide - 1 do
				if i % 2 == 0 or wide < 3 then
					block(l, slots[(i + rows) % 4 + 1], V3(0.9, 1, 1.2), cfn(x + (i - (wide - 1) / 2) * 1.8, -12.4 + rows * 1.8 - 0.4, z + dz))
				end
			end
		end
		wall(0, 9, 4, 0)
		wall(-6.4, 3, 6, 0.8)
		wall(6.4, 3, 5, 0.8)
		wall(-3.2, 2, 8, -1.6)
		wall(1.6, 4, 6, -2.4)
		for i = 0, 3 do -- a pointed roof
			block(l, "BlockA", V3(3.4 - i * 0.9, 0.9, 3.4 - i * 0.9), cfn(-3.2, 2.5 + i * 0.85, z - 1.6))
		end
		rod(l, "BlockD", V3(-3.2, 5.6, z - 1.6), V3(-3.2, 8, z - 1.6), 0.16)
		tri(l, "Flag", V3(-3.2, 7.9, z - 1.6), V3(-0.9, 7.4, z - 1.6), V3(-3.2, 6.8, z - 1.6), 0.1)
		for _, spot in { V3(-6.4, -6.6, 1.72), V3(-3.4, -1.6, -0.6), V3(1.4, -4.6, -1.4), V3(6.6, -7.6, 1.72), V3(-1.4, -9.4, 0.92), V3(3.2, -8.4, 0.92) } do
			block(l, "Lit", V3(0.5, 1, 0.1), cfn(spot + Z * z))
		end
		put(world, MeshKit.build("Fort", l.specs, PAINT), cfn(0, 0, 0), dark)
		put(world, Posters.crumbs(1.45), cfn(1.8, -0.4, -54) * angles(0, math.pi + rad(6), 0), dark, rgb(40, 14, 14), 0.35)
		if not dark then
			jet(world, cfn(3.6, -1.4, -21) * angles(rad(8), rad(-52), rad(24)), 0.42, Paints.Squad, rgb(16, 18, 26), 0.72)
		end
	end,
}

SCENES.rubberduck = {
	sky = { rgb(6, 22, 32), rgb(20, 66, 82), rgb(10, 30, 38) },
	light = rgb(255, 196, 132),
	from = V3(-0.5, -0.5, -0.7),
	ambient = rgb(56, 80, 92),
	title = { "RUBBER", "DUCK" },
	draw = function(world, dark)
		local l = MeshKit.list("sea")
		local moon = V3(4, 8.4, -86)
		glow(l, "MoonGlow", moon - Z * 4, 46, 46, 18)
		drum(l, "Moon", moon, Z, 22, 0.3)
		block(l, "Bar", V3(0.9, 24, 0.3), cfn(moon + Z)) -- the round window of the bathroom
		block(l, "Bar", V3(24, 0.9, 0.3), cfn(moon + Z - Y))
		for row = 0, 5 do
			for i = -7, 7 do
				local x, d = i * 3.3 + (row % 2) * 1.6, -52 + row * 5
				local h = math.sin(i * 1.7 + row * 2.1)
				ball(l, if (i + row) % 3 == 0 then "WaveUp" else "Wave", V3(5.6, 2.6, 4), cfn(x, -11.4 - row * 0.3 + h * 0.7, d) * angles(rad(-12), 0, rad(h * 16)))
				if (i * 5 + row * 3) % 4 == 0 then
					ball(l, "Foam", V3(2, 0.24, 0.7), cfn(x + 0.8, -10.1 - row * 0.3 + h * 0.7, d + 0.6) * angles(rad(-12), 0, rad(h * 22)))
				end
			end
		end
		glow(l, "Ember", V3(2.6, -2, -46), 15, 17, 11) -- a lantern on deck
		put(world, MeshKit.build("Sea", l.specs, PAINT), cfn(0, 0, 0), dark)
		put(world, Posters.ship(0.42), cfn(1.6, -11.2, -44) * angles(0, rad(62), 0) * angles(rad(9), 0, rad(-6)), dark, rgb(18, 12, 10), 0.25)
		if not dark then
			jet(world, cfn(-3.7, 0.2, -21) * angles(rad(-4), rad(112), rad(-30)), 0.36, Paints.Squad, rgb(10, 14, 18), 0.78)
		end
	end,
}

SCENES.bigbones = {
	sky = { rgb(12, 28, 78), rgb(26, 62, 138), rgb(8, 18, 48) },
	light = rgb(236, 232, 226),
	from = V3(0.55, -0.75, -0.35),
	ambient = rgb(70, 80, 116),
	title = { "BIG", "BONES" },
	draw = function(world, dark)
		local l = MeshKit.list("hall")
		drum(l, "MoonWarm", V3(1, 9.6, -92), Z, 40, 0.3)
		for i = -5, 5 do -- the great window of the museum
			block(l, "BarBlue", V3(0.5, 80, 0.4), cfn(i * 7.4 + 2, 0, -88) * angles(0, 0, rad(-3)))
			block(l, "BarBlue", V3(80, 0.5, 0.4), cfn(0, i * 7.4 + 1, -88) * angles(0, 0, rad(-3)))
		end
		put(world, MeshKit.build("Hall", l.specs, PAINT), cfn(0, 0, 0), dark)
		put(world, Posters.skull(0.62), cfn(8.6, -4.4, -42) * angles(0, rad(66), 0) * angles(rad(6), 0, rad(-4)), dark, rgb(40, 44, 70), 0.12)
		if not dark then
			jet(world, cfn(-3.6, -3.6, -21) * angles(rad(-14), rad(-58), rad(20)), 0.24, Paints.Squad, rgb(10, 14, 26), 0.8)
		end
	end,
}

SCENES.battle = {
	sky = { rgb(16, 20, 48), rgb(46, 34, 72), rgb(14, 14, 26) },
	light = rgb(255, 214, 170),
	from = V3(-0.45, -0.7, -0.5),
	ambient = rgb(78, 80, 104),
	title = { "BATTLE", "6 V 6" },
	draw = function(world, dark)
		local l = MeshKit.list("clash")
		local moon = V3(0, 13, -88)
		glow(l, "RedGlow", V3(-17, -12, -80), 44, 40, 12)
		glow(l, "BlueGlow", V3(17, -12, -80), 44, 40, 12)
		drum(l, "MoonWarm", moon, Z, 25, 0.3)
		for i = -3, 3 do -- the window of the living room
			block(l, "BarBlue", V3(0.7, 80, 0.4), cfn(i * 11 + 5.5, 6, -84))
			block(l, "BarBlue", V3(80, 0.7, 0.4), cfn(0, i * 11 + 3, -84))
		end
		-- a fort each, as they stand in the house
		for side = -1, 1, 2 do
			local a, b, flag = if side < 0 then "RedA" else "BlueA", if side < 0 then "RedB" else "BlueB", if side < 0 then "Flag" else "FlagBlue"
			local x, z = side * 7.4, -40
			local function wall(cx: number, wide: number, rows: number, dz: number)
				for row = 0, rows - 1 do
					for i = 0, wide - 1 do
						block(l, if (i + row) % 2 == 0 then a else b, V3(1.78, 1.78, 1.78), cfn(cx + (i - (wide - 1) / 2) * 1.8, -14 + row * 1.8, z + dz))
					end
				end
				for i = 0, wide - 1, 2 do
					block(l, a, V3(0.9, 1, 1.2), cfn(cx + (i - (wide - 1) / 2) * 1.8, -14 + rows * 1.8 - 0.4, z + dz))
				end
			end
			wall(x, 5, 4, 0)
			wall(x - side * 3, 2, 6, 0.8)
			wall(x + side * 2.4, 3, 9, -1.8)
			rod(l, "BlockD", V3(x + side * 2.4, 1.6, z - 1.8), V3(x + side * 2.4, 7, z - 1.8), 0.18)
			tri(l, flag, V3(x + side * 2.4, 6.9, z - 1.8), V3(x - side * 1.6, 5.6, z - 1.8), V3(x + side * 2.4, 4.3, z - 1.8), 0.1)
			for _, spot in { V3(-3, -5.4, 1.72), V3(-2.4, -9.2, 1.72), V3(2.4, -0.8, -0.9), V3(1, -9.4, 0.92) } do
				block(l, "Lit", V3(0.5, 1, 0.1), cfn(x + side * spot.X, spot.Y, z + spot.Z))
			end
		end
		for i = 0, 4 do -- tracers, from the red one to the blue one
			local at = V3(-0.4, 4.2, -23):Lerp(V3(0.4, 0.9, -21), 0.1 + i * 0.17)
			block(l, "Spark", V3(0.09, 0.09, 0.7), CFrame.lookAt(at, V3(0.5, 0.5, -20.8)))
		end
		put(world, MeshKit.build("Clash", l.specs, PAINT), cfn(0, 0, 0), dark)
		jet(world, cfn(-2.5, 5.2, -24) * angles(rad(-14), rad(-60), rad(-30)), 0.6, 1, rgb(30, 14, 18), 0.18)
		jet(world, cfn(1.7, -0.9, -20) * angles(rad(16), rad(52), rad(34)), 0.66, 2, rgb(12, 18, 34), 0.12)
	end,
}

export type Poster = { gui: any, inner: any, view: any, title: { string }, set: (dark: boolean) -> () }

-- options: dark (only the shape of the boss), title (false: no dark foot for letters), plain (no edge)
function Posters.new(id: string, props: { [string]: any }, parent: Instance?, options: any?): Poster
	local o: any = options or {}
	local scene = SCENES[id] or SCENES.toystorm
	local box = UiKit.group(props, parent)
	local inner = UiKit.new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true }, box)
	if not o.plain then
		UiKit.stroke(inner, Theme.Glass.line, 1, 0.76)
	end
	UiKit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, scene.sky[1]), ColorSequenceKeypoint.new(0.5, scene.sky[2]), ColorSequenceKeypoint.new(0.86, scene.sky[3]), ColorSequenceKeypoint.new(1, scene.sky[3]) }) }, inner)
	local picture = Theme.Picture.poster[id] or ""
	if picture ~= "" then -- a rendered picture instead of the drawn stand-in
		local image = UiKit.new("ImageLabel", { Name = "Art", Size = UDim2.fromScale(1, 1), Image = picture, ScaleType = Enum.ScaleType.Crop }, inner)
		local function tint(dark: boolean)
			image.ImageColor3 = if dark then Bold.seat else Color3.new(1, 1, 1)
		end
		tint(o.dark == true)
		if o.title ~= false then
			UiKit.fade(UiKit.new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.46), BackgroundColor3 = Bold.ink, ZIndex = 2 }, inner), 1, 0.05, 90)
		end
		return { gui = box, inner = inner, view = image, title = scene.title, set = tint }
	end
	local view = UiKit.new("ViewportFrame", { Name = "Art", Size = UDim2.fromScale(1, 1), Ambient = scene.ambient, LightColor = scene.light, LightDirection = scene.from }, inner)
	local world = UiKit.new("WorldModel", {}, view)
	local cam = UiKit.new("Camera", { FieldOfView = 40, CFrame = CFrame.identity }, view)
	view.CurrentCamera = cam
	local function draw(dark: boolean)
		world:ClearAllChildren()
		scene.draw(world, dark)
	end
	draw(o.dark == true)
	if o.title ~= false then
		local shade = UiKit.new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.46), BackgroundColor3 = Bold.ink, ZIndex = 2 }, inner)
		UiKit.fade(shade, 1, 0.05, 90)
	end
	return { gui = box, inner = inner, view = view, title = scene.title, set = draw }
end

return Posters
