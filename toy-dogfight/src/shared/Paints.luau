--!strict
-- How a look changes a plane: colours per slot, paint patterns, decals and propellers.
-- Ids and colours come from Config/Kits; unknown ids fall back to the defaults. No images: everything is raised plastic.
local Kits = require(script.Parent.Config.Kits)
local MeshKit = require(script.Parent.MeshKit)
local Types = require(script.Parent.Types)

type List = MeshKit.List
type Finishes = MeshKit.Finishes

local Paints = {}

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local v3 = Vector3.new
local rgb = Color3.fromRGB

Paints.Team = {
	[1] = rgb(214, 26, 38),
	[2] = rgb(20, 88, 240),
}

Paints.Shop = -1 -- "team" of a plane that shows a paint for sale: cream wings, so only the paint has a colour

Paints.Squad = -2 -- "team" of the players' planes in the menu, the hangar and the missions: worn off-white and graphite, one
-- orange accent. Battle keeps red and blue. A paint you bought still shows on the body.
Paints.Crumbs = -3 -- "team" of General Crumbs' planes: near-black with dull red

type Livery = { light: Color3, dark: Color3, accent: Color3 } -- wings and tail, body and undersides, stripes
local LIVERY: { [number]: Livery } = {
	[Paints.Squad] = { light = rgb(214, 210, 198), dark = rgb(70, 74, 80), accent = rgb(226, 102, 34) },
	[Paints.Crumbs] = { light = rgb(44, 45, 50), dark = rgb(92, 32, 32), accent = rgb(150, 40, 36) },
}

function Paints.livery(team: number): boolean
	return LIVERY[team] ~= nil
end

-- With no team each plane shows its own plastic colour.
Paints.Kit = {
	sprout = rgb(86, 186, 84),
	dart = rgb(255, 196, 40),
	bumble = rgb(255, 138, 36),
	loop = rgb(28, 178, 168),
	comet = rgb(142, 88, 220),
	mallard = rgb(244, 102, 158),
	talon = rgb(226, 92, 20),
	manta = rgb(122, 84, 214),
	grizzly = rgb(126, 160, 62),
	arrow = rgb(0, 190, 226),
	saucer = rgb(52, 196, 150),
} :: { [string]: Color3 }

local byId: { [string]: Kits.Cosmetic } = {}
for _, item in Kits.Cosmetics do
	byId[item.id] = item
end

-- The reward for all six house secrets. Works before (and without) an entry in Config/Kits.
local EXPLORER: Kits.Cosmetic = {
	id = "d_explorer",
	slot = "Decal",
	name = "Explorer",
	price = 0,
	level = 1,
	order = 99,
	vip = false,
	main = rgb(28, 140, 132),
	accent = rgb(52, 44, 58),
	design = "explorer",
}
byId.explorer = byId.d_explorer or EXPLORER
byId.d_explorer = byId.explorer

local function find(id: string, slot: string, fallback: string): Kits.Cosmetic
	local item = byId[id]
	if item and item.slot == slot then
		return item
	end
	return byId[fallback]
end

-- The fire behind each jet: glow and heart.
local FLAMES: { [string]: { Color3 } } = {
	talon = { rgb(255, 128, 30), rgb(255, 236, 160) },
	manta = { rgb(60, 226, 200), rgb(220, 255, 246) },
	grizzly = { rgb(255, 104, 40), rgb(255, 220, 130) },
	arrow = { rgb(96, 130, 255), rgb(226, 236, 255) },
	saucer = { rgb(130, 255, 110), rgb(240, 255, 200) },
}

-- What each jet is painted when you have not chosen a paint: bare hull and darker panels. The toy planes stay cream.
local METAL: { [string]: { Color3 } } = {
	talon = { rgb(126, 134, 142), rgb(58, 65, 73) },
	manta = { rgb(66, 71, 80), rgb(38, 41, 47) },
	grizzly = { rgb(112, 118, 104), rgb(58, 62, 54) },
	arrow = { rgb(62, 67, 76), rgb(38, 41, 47) },
	saucer = { rgb(168, 174, 180), rgb(66, 71, 78) },
}

function Paints.paintOf(look: Types.Look): Kits.Cosmetic
	return find(look.paint, "Paint", Kits.Defaults.Paint)
end

function Paints.designOf(decal: string): string
	return find(decal, "Decal", Kits.Defaults.Decal).design or "none"
end

-- What stands on the canopy: a name in PlaneModel's HATS, "none" for none.
function Paints.hatOf(hat: string?): string
	return find(hat or "", "Hat", "h_none").design or "none"
end

-- The colour a trail leans to from mastery rank 3; nil below that.
function Paints.trailTint(rank: number): Color3?
	return if rank >= 5 then rgb(255, 196, 64) elseif rank >= 3 then rgb(255, 224, 150) else nil
end

-- Paint never wears the other side's colour: on a red plane blues go green (dark ones go charcoal), on a blue plane reds
-- go amber and pinks lilac. The shop shows the paint as it is; only a plane with a team is shifted.
function Paints.forTeam(color: Color3, team: number): Color3
	local h, s, v = color:ToHSV()
	if team == 1 and h > 0.5 and h < 0.8 and s > 0.2 then
		return if v < 0.5 then Color3.fromHSV(0.4, s * 0.45, v * 0.85) else Color3.fromHSV(0.44, s * 0.8, v)
	elseif team == 2 and s > 0.2 and h > 0.8 then
		return Color3.fromHSV(0.73, s * 0.7, v)
	elseif team == 2 and s > 0.35 and h < 0.1 then
		return Color3.fromHSV(0.115, s, v)
	end
	return color
end

function Paints.finishes(planeId: string, look: Types.Look): Finishes
	local paint = Paints.paintOf(look)
	local decal = find(look.decal, "Decal", Kits.Defaults.Decal)
	local prop = find(look.propeller, "Propeller", Kits.Defaults.Propeller)
	local main = Paints.forTeam(paint.main or rgb(244, 240, 228), look.team)
	local accent = Paints.forTeam(paint.accent or rgb(70, 78, 92), look.team)
	local metal = METAL[planeId]
	if metal and paint.id == Kits.Defaults.Paint then
		main, accent = metal[1], metal[2]
	end
	local team = if look.team == Paints.Shop then rgb(236, 226, 204) else Paints.Team[look.team] or Paints.Kit[planeId] or Paints.Kit.sprout
	local livery = LIVERY[look.team]
	if livery then
		-- jets have a big hull and small panels, the toy planes the other way round: light is always on top
		team = if metal then livery.dark else livery.light
		if paint.id == Kits.Defaults.Paint then
			main, accent = if metal then livery.light else livery.dark, if metal then rgb(58, 61, 67) else rgb(46, 49, 54)
		end
	end
	local colors = prop.colors or { rgb(60, 64, 74), rgb(250, 210, 80) }
	if metal and prop.id == Kits.Defaults.Propeller then
		colors = { rgb(52, 55, 60), rgb(150, 156, 164) }
	end
	if livery and prop.id == Kits.Defaults.Propeller then
		colors = { rgb(48, 51, 56), livery.accent }
	end
	local gloss = (paint.reflectance or 0.06) + 0.03
	local cream = MeshKit.Finishes.Cream
	local rank = (look :: any).mastery or 0
	local bright = team.R * 0.3 + team.G * 0.59 + team.B * 0.11 -- the back, where the mastery stripe runs
	local clear = if paint.material == Enum.Material.Glass then 0.3 else 0
	local fire = FLAMES[planeId] or FLAMES.talon
	local hat = find(look.hat or "", "Hat", "h_none")
	local out: Finishes = {
		HatA = { color = hat.main or cream.color, reflect = 0.08 },
		HatB = { color = hat.accent or cream.color, reflect = 0.08 },
		HatYolk = { color = hat.accent or cream.color, reflect = 0.04 },
		HatTea = { color = rgb(134, 74, 34), reflect = 0.2 },
		HatBiscuit = { color = rgb(206, 134, 66) },
		FlameA = { color = fire[1], clear = 0.5, material = Enum.Material.Neon },
		FlameB = { color = fire[2], clear = 0.05, material = Enum.Material.Neon },
		Lamp = { color = rgb(255, 238, 170), material = Enum.Material.Neon },
		LightA = { color = rgb(255, 216, 70), material = Enum.Material.Neon },
		LightB = {
			color = if prop.id ~= Kits.Defaults.Propeller and colors[2] then colors[2] else rgb(255, 110, 40),
			material = Enum.Material.Neon,
		},
		Stealth = { color = rgb(50, 54, 62), reflect = 0.05 }, -- graphite, never flat black
		Canopy = { color = rgb(58, 50, 38), reflect = 0.22, clear = 0.35 }, -- smoked gold
		Frame = { color = rgb(36, 39, 44), reflect = 0.05 },
		Helmet = { color = rgb(214, 210, 198), reflect = 0.12 },
		Shell = { color = rgb(212, 212, 204), reflect = 0.06 }, -- off-white: missiles, stencils
		Line = { color = rgb(8, 9, 12), clear = 0.45 },
		Stencil = { color = rgb(196, 198, 192) },
		Burnt = { color = rgb(104, 84, 78), reflect = 0.12, material = Enum.Material.Metal },
		Gun = { color = rgb(92, 96, 102), reflect = 0.15, material = Enum.Material.Metal },
		NavL = { color = rgb(255, 70, 50), material = Enum.Material.Neon },
		NavR = { color = rgb(90, 255, 170), material = Enum.Material.Neon },
		Brass = if metal then { color = rgb(92, 96, 102), reflect = 0.15, material = Enum.Material.Metal } else MeshKit.Finishes.Brass,
		Steel = if metal then { color = rgb(150, 155, 162), reflect = 0.15, material = Enum.Material.Metal } else MeshKit.Finishes.Steel,
		Dark = if metal then { color = rgb(26, 28, 32), reflect = 0.04 } else MeshKit.Finishes.Dark,
		Paint = { color = main, reflect = gloss, clear = clear, material = paint.material },
		Trim = {
			color = accent,
			reflect = gloss,
			material = if paint.material == Enum.Material.Metal then Enum.Material.Metal else Enum.Material.SmoothPlastic,
		},
		Team = { color = team, reflect = 0.04 }, -- hardly shiny: a mirrored sky turns red into pink
		Top = { color = team, reflect = 0.04 }, -- wing tops
		Stripe = if metal then { color = rgb(226, 224, 214), reflect = 0.05 } else cream,
		StripeMid = if look.team == 2 then { color = team, reflect = 0.04 } else cream, -- uploaded meshes only
		Map = { color = rgb(226, 186, 118), reflect = 0.03 },
		Gold = { color = rgb(255, 190, 44), reflect = 0.26 },
		Pearl = { color = rgb(255, 246, 222), reflect = 0.14 },
		Plate = if rank >= 4 then { color = rgb(255, 190, 44), reflect = 0.26 } else { color = rgb(190, 112, 62), reflect = 0.2 },
		ToyGold = { color = rgb(255, 190, 44), reflect = 0.24 }, -- the bolt-on upgrades
		ToyBright = { color = if look.team == 1 then rgb(255, 214, 60) else rgb(255, 140, 40), reflect = 0.12 },
		ToyWood = { color = rgb(226, 168, 100), reflect = 0.05 },
		ToyCork = { color = rgb(214, 160, 100), reflect = 0.02 },
		PlateInk = { color = rgb(84, 48, 30), reflect = 0.04 },
		-- readable on any back: a dark stripe on a light one, a cream one on a dark one
		Mastery = if bright > 0.42 then { color = rgb(58, 62, 78), reflect = 0.1 } else cream,
		Hub = { color = team, reflect = 0.04 },
		Scarf = { color = team, reflect = 0 },
		Goggles = { color = rgb(120, 214, 240), reflect = 0.25 },
		Glass2 = { color = rgb(120, 190, 222), reflect = 0.3 },
		DecalA = { color = decal.main or rgb(255, 255, 255), reflect = 0.08 },
		DecalB = { color = decal.accent or rgb(40, 44, 54), reflect = 0.08 },
		PropA = { color = colors[1], reflect = 0.14 },
		PropB = { color = colors[2] or colors[1], reflect = 0.14 },
	}
	if livery then
		local steel: MeshKit.Finish = { color = rgb(92, 96, 102), reflect = 0.15, material = Enum.Material.Metal }
		out.Stripe = { color = livery.accent, reflect = 0.04 }
		out.StripeMid = out.Stripe
		out.Scarf = { color = livery.accent }
		out.LightA = { color = rgb(255, 240, 214), material = Enum.Material.Neon }
		out.Wood = { color = rgb(96, 74, 58), reflect = 0.04 }
		out.Brass, out.Gold, out.ToyGold = steel, { color = rgb(168, 170, 170), reflect = 0.24 }, steel
		out.Steel = { color = rgb(130, 134, 140), reflect = 0.15, material = Enum.Material.Metal }
		out.Hub = { color = rgb(86, 90, 96), reflect = 0.12 }
		out.Leather = { color = rgb(74, 56, 44) }
		out.ToyBright = { color = livery.accent, reflect = 0.06 }
		out.ToyWood, out.ToyCork = { color = rgb(120, 96, 74) }, { color = rgb(150, 122, 92) }
		out.Stealth = { color = if look.team == Paints.Squad then rgb(150, 150, 146) else rgb(30, 31, 35), reflect = 0.05 }
	end
	return out
end

-- Flat designs --------------------------------------------------------------------------------------
-- A canvas lies on a wing: u to the right, v towards the nose, both -0.5..0.5 of `size`.

-- The soft bulge on a wing's top, so paint follows it: centre and radii in the canvas plane.
export type Belly = { x: number, rx: number, rz: number, height: number }
type Canvas = { list: List, cf: CFrame, size: number, lift: number, belly: Belly? }

local function put(c: Canvas, layer: number, u: number, v: number): (number, number)
	local base = c.lift
	local b = c.belly
	if b then -- paint hugs the wing; stickers (no belly) stay flat
		local dx, dz = (u * c.size - b.x) / b.rx, v * c.size / b.rz
		base = b.height * math.sqrt(math.max(1 - dx * dx - dz * dz, 0)) + 0.05
	end
	local top = base + layer * 0.03
	return top * 0.5, top -- centre height, thickness: buried in the wing, raised by a sticker's edge
end

local function disc(c: Canvas, slot: string, u: number, v: number, d: number, layer: number)
	local h, t = put(c, layer, u, v)
	MeshKit.drum(c.list, slot, c.cf * v3(u * c.size, h, -v * c.size), c.cf.YVector, d * c.size, t)
end

local function bar(c: Canvas, slot: string, u: number, v: number, w: number, l: number, angle: number, layer: number)
	local h, t = put(c, layer, u, v)
	MeshKit.block(
		c.list,
		slot,
		v3(w * c.size, t, l * c.size),
		c.cf * CFrame.new(u * c.size, h, -v * c.size) * CFrame.Angles(0, math.rad(angle), 0)
	)
end

-- soft oval, pillowy like a puffy sticker
local function puff(c: Canvas, slot: string, u: number, v: number, w: number, l: number, angle: number, layer: number)
	local _, base = put(c, layer, u, v)
	local top = base + 0.05
	MeshKit.ball(
		c.list,
		slot,
		v3(w * c.size, top * 2, l * c.size),
		c.cf * CFrame.new(u * c.size, 0, -v * c.size) * CFrame.Angles(0, math.rad(angle), 0)
	)
end

local function spike(c: Canvas, slot: string, corner: Vector2, a: Vector2, b: Vector2, layer: number)
	local h, t = put(c, layer, 0, 0)
	local function p(q: Vector2): Vector3
		return c.cf * v3(q.X * c.size, h, -q.Y * c.size)
	end
	MeshKit.tri(c.list, slot, p(corner), p(a), p(b), t)
end

local v2 = Vector2.new
local WING: { [string]: (Canvas) -> () } = {}

function WING.star(c: Canvas)
	for i = 0, 4 do
		local a = i * 72
		local r = math.rad(a)
		puff(c, "DecalA", -math.sin(r) * 0.22, math.cos(r) * 0.22, 0.25, 0.72, a, 1)
	end
end

function WING.stripe(c: Canvas)
	bar(c, "DecalB", 0, 0, 0.52, 1.35, 0, 0)
	bar(c, "DecalA", 0, 0, 0.3, 1.36, 0, 1)
end

function WING.smile(c: Canvas)
	disc(c, "DecalA", 0, 0, 1.05, 0)
	disc(c, "DecalB", -0.2, 0.16, 0.18, 1)
	disc(c, "DecalB", 0.2, 0.16, 0.18, 1)
	bar(c, "DecalB", 0, -0.24, 0.3, 0.11, 0, 1)
	bar(c, "DecalB", -0.23, -0.15, 0.11, 0.26, 40, 1)
	bar(c, "DecalB", 0.23, -0.15, 0.11, 0.26, -40, 1)
end

function WING.paw(c: Canvas)
	puff(c, "DecalA", 0, -0.18, 0.62, 0.5, 0, 0)
	puff(c, "DecalA", -0.4, 0.1, 0.24, 0.34, 20, 0)
	puff(c, "DecalA", -0.15, 0.32, 0.24, 0.36, 6, 0)
	puff(c, "DecalA", 0.15, 0.32, 0.24, 0.36, -6, 0)
	puff(c, "DecalA", 0.4, 0.1, 0.24, 0.34, -20, 0)
end

function WING.bolt(c: Canvas)
	spike(c, "DecalB", v2(0.1, -0.12), v2(-0.42, -0.12), v2(0.1, 0.72), 0)
	spike(c, "DecalB", v2(-0.1, 0.12), v2(0.42, 0.12), v2(-0.1, -0.72), 0)
	spike(c, "DecalA", v2(0.04, -0.05), v2(-0.27, -0.05), v2(0.04, 0.46), 1)
	spike(c, "DecalA", v2(-0.04, 0.05), v2(0.27, 0.05), v2(-0.04, -0.46), 1)
end

function WING.checks(c: Canvas)
	bar(c, "DecalA", 0, 0, 1.0, 1.0, 0, 0)
	for _, q in { v2(0, 1), v2(1, 0), v2(0, -1), v2(-1, 0) } do
		bar(c, "DecalB", q.X / 3, q.Y / 3, 1 / 3, 1 / 3, 0, 1)
	end
end

function WING.crown(c: Canvas)
	bar(c, "DecalA", 0, -0.28, 0.9, 0.3, 0, 0)
	for i = -1, 1 do
		bar(c, "DecalA", i * 0.29, 0.0, 0.3, 0.3, 45, 0)
		c.list.detail, c.list.group = true, "pattern"
		disc(c, "DecalB", i * 0.33, 0.24 + (if i == 0 then 0.06 else 0), 0.17, 1)
		c.list.detail, c.list.group = false, nil
	end
end

-- A compass rose with a dotted route across the map.
function WING.explorer(c: Canvas)
	disc(c, "Gold", 0, 0, 1.18, 0)
	disc(c, "Pearl", 0, 0, 1.0, 1)
	-- slim points lying on the paper, long ones over short ones
	local _, top = put(c, 1, 0, 0)
	local function point(slot: string, long: number, wide: number, angle: number)
		MeshKit.ball(
			c.list,
			slot,
			v3(wide * c.size, 0.14, long * c.size),
			c.cf * CFrame.new(0, top, 0) * CFrame.Angles(0, math.rad(angle), 0)
		)
	end
	point("DecalB", 1.06, 0.24, 0)
	point("DecalA", 1.0, 0.22, 90)
	c.list.detail, c.list.group = true, "pattern"
	point("Gold", 0.74, 0.14, 45)
	point("Gold", 0.74, 0.14, -45)
	bar(c, "DecalB", 0.62, 0.42, 0.09, 0.24, 20, 0)
	bar(c, "DecalB", 0.56, 0.72, 0.09, 0.24, -30, 0)
	bar(c, "DecalB", -0.62, -0.5, 0.09, 0.3, 45, 0)
	bar(c, "DecalB", -0.62, -0.5, 0.09, 0.3, -45, 0)
	c.list.detail, c.list.group = false, nil
end

function Paints.decal(list: List, id: string, cf: CFrame, size: number, lift: number)
	local item = find(id, "Decal", Kits.Defaults.Decal)
	local draw = WING[item.design or "none"]
	if draw then
		draw({ list = list, cf = cf, size = size, lift = lift })
	end
end

-- Designs that belong on the nose and body: the stripe down the spine, teeth and flames.
export type Nose = { center: Vector3, radius: number, back: number } -- widest nose point, and where the cowling ends
export type Hull = { center: Vector3, size: Vector3 } -- the fuselage ellipsoid

function Paints.noseDecal(list: List, body: List, id: string, nose: Nose, hull: Hull)
	local design = find(id, "Decal", Kits.Defaults.Decal).design
	local n, r = nose.center, nose.radius
	if design == "stripe" then
		local s = hull.size
		MeshKit.ball(body, "DecalB", v3(s.X * 0.6, s.Y * 1.05, s.Z * 1.004), CFrame.new(hull.center))
		MeshKit.ball(body, "DecalA", v3(s.X * 0.42, s.Y * 1.08, s.Z * 1.008), CFrame.new(hull.center))
	elseif design == "teeth" then
		for _, side in { -1, 1 } do
			-- a wide grin on the cheek, with three pointed teeth hanging from the top lip
			local face = CFrame.new(n) * CFrame.Angles(0, 0, math.rad(side * -20))
			MeshKit.ball(
				list,
				"DecalB",
				v3(r * 0.3, r * 0.72, r * 1.15),
				face * CFrame.new(side * r * 0.9, 0, 0) * CFrame.Angles(math.rad(-10), 0, 0)
			)
			for i = -1, 1 do
				MeshKit.ball(
					list,
					"DecalA",
					v3(r * 0.22, r * (0.5 - math.abs(i) * 0.1), r * 0.28),
					face * CFrame.new(side * r * 0.98, r * 0.14, i * r * 0.31 + r * 0.02)
				)
			end
			MeshKit.drum(list, "DecalA", n + v3(side * r * 0.84, r * 0.5, -r * 0.2), v3(side, 0.55, 0), r * 0.4, r * 0.14)
			MeshKit.drum(list, "Dark", n + v3(side * r * 0.88, r * 0.52, -r * 0.24), v3(side, 0.55, 0), r * 0.2, r * 0.16)
		end
	elseif design == "flames" then
		local z = nose.back
		for i = 0, 5 do
			local a = math.rad(i * 60 + 30)
			local dir = v3(math.sin(a), math.cos(a), 0)
			local long = if i % 2 == 0 then 1.0 else 0.78
			local spot = MeshKit.frame(v3(n.X, n.Y, z + r * 0.35) + dir * r * 0.86, dir, Z)
			MeshKit.ball(list, "DecalA", v3(r * 0.36, r * 2.3 * long, r * 0.62), spot)
			MeshKit.ball(list, "DecalB", v3(r * 0.44, r * 1.4 * long, r * 0.32), spot * CFrame.new(0, -r * 0.2, 0))
		end
	end
end

-- Paint patterns ------------------------------------------------------------------------------------

local PATTERN: { [string]: (Canvas) -> () } = {}

function PATTERN.stripes(c: Canvas)
	bar(c, "Trim", -0.54, 0, 0.2, 1.3, 0, 0)
	bar(c, "Trim", 0.54, 0, 0.2, 1.3, 0, 0)
end

function PATTERN.checks(c: Canvas)
	for i = -2, 1 do
		for j = 0, 1 do
			if (i + j) % 2 == 0 then
				bar(c, "Trim", (i + 0.5) * 0.37, (j - 0.5) * 0.6, 0.37, 0.6, 0, -0.5)
			end
		end
	end
end

function PATTERN.dots(c: Canvas)
	disc(c, "Trim", -0.54, 0.3, 0.3, 0)
	disc(c, "Trim", 0.52, 0.34, 0.24, 0)
	disc(c, "Trim", 0.52, -0.36, 0.32, 0)
	disc(c, "Trim", -0.56, -0.34, 0.2, 0)
end

function PATTERN.splash(c: Canvas)
	puff(c, "Trim", -0.5, 0.28, 0.62, 0.44, 24, -1)
	puff(c, "Trim", 0.46, -0.3, 0.7, 0.4, -18, -1)
	puff(c, "Trim", 0.68, 0.34, 0.26, 0.22, 0, -1)
end

function PATTERN.panels(c: Canvas)
	bar(c, "Trim", -0.6, 0, 0.05, 1.3, 0, -0.5)
	bar(c, "Trim", 0.6, 0, 0.05, 1.3, 0, -0.5)
	bar(c, "Trim", 0, -0.5, 1.2, 0.05, 0, -0.5)
end

function Paints.pattern(list: List, id: string, cf: CFrame, size: number, belly: Belly)
	local paint = find(id, "Paint", Kits.Defaults.Paint)
	local draw = PATTERN[paint.pattern or "plain"]
	if draw then
		draw({ list = list, cf = cf, size = size, lift = 0, belly = belly })
	end
end

-- Bands and spots on the front half of the body, where the paint is: on the cowling and on the stretch up to `seam`,
-- where the team's half begins. `shell` is the painted ellipsoid.
function Paints.bodyPattern(list: List, id: string, nose: Nose, shell: Hull, seam: number)
	local pattern = find(id, "Paint", Kits.Defaults.Paint).pattern
	local c, s = shell.center, shell.size
	local function radius(z: number): number -- of what you see at z
		local f = (z - c.Z) / (s.Z / 2)
		local r = s.Y / 2 * math.sqrt(math.max(1 - f * f, 0))
		return if z <= nose.back then math.max(r, nose.radius) else r
	end
	local z1, z2 = nose.center.Z, (nose.back + seam) / 2
	if pattern == "stripes" or pattern == "panels" then
		for _, z in { z1, z2 } do
			MeshKit.drum(list, "Trim", v3(c.X, c.Y, z), Z, radius(z) * 2 + 0.07, if pattern == "stripes" then 0.36 else 0.08)
		end
	elseif pattern == "dots" or pattern == "splash" then
		for i, z in { z1, z2 } do
			for _, side in { -1, 1 } do
				local r = radius(z)
				local d = r * (if pattern == "splash" then 0.95 elseif i == 1 then 0.56 else 0.44)
				local dir = v3(side * 0.8, if i == 1 then 0.6 else 0.2, 0).Unit
				MeshKit.ball(list, "Trim", v3(0.26, d, d), MeshKit.frame(v3(c.X, c.Y, z) + dir * (r - 0.02), dir))
			end
		end
	elseif pattern == "checks" then -- gingham: bands round the body crossed by bands along it
		for _, z in { z1, z2 } do
			MeshKit.drum(list, "Trim", v3(c.X, c.Y, z), Z, radius(z) * 2 + 0.07, 0.36)
		end
		local r = math.max(radius(z1), radius(z2)) * 2 + 0.05
		local long, at = seam - z1 + 0.5, CFrame.new(c.X, c.Y, (seam + z1 - 0.5) / 2)
		MeshKit.block(list, "Trim", v3(nose.radius * 0.36, r, long), at)
		MeshKit.block(list, "Trim", v3(r, nose.radius * 0.36, long), at)
	elseif pattern == "twoTone" then
		MeshKit.ball(list, "Trim", v3(s.X * 1.02, s.Y * 0.74, s.Z), CFrame.new(c - Y * s.Y * 0.16))
	end
end

-- Propellers ----------------------------------------------------------------------------------------

-- `spinner`: width and length of the hub.
function Paints.propeller(list: List, id: string, hub: string, at: Vector3, size: number, blades: number, spinner: Vector2, twin: boolean)
	local item = find(id, "Propeller", Kits.Defaults.Propeller)
	local style = item.style or "round"
	local count = item.blades or blades
	if item.id == Kits.Defaults.Propeller then
		count = blades -- the standard propeller is the one from the kit
	end
	if twin then
		count = math.min(count, 4) -- two of them: keep the part count down
	end
	MeshKit.ball(list, "Hub", v3(spinner.X, spinner.X, spinner.Y), CFrame.new(at), hub)
	list.keep = true -- a bought propeller also shows on an uploaded mesh
	local reach = size / 2
	for i = 0, count - 1 do
		local base = CFrame.new(at) * CFrame.Angles(0, 0, i / count * math.pi * 2)
		local twist = CFrame.Angles(0, math.rad(24), 0)
		if style == "paddle" then
			MeshKit.block(list, "PropA", v3(0.46, reach * 0.56, 0.12), base * CFrame.new(0, reach * 0.6, 0) * twist)
			MeshKit.drum(list, "PropB", base * v3(0, reach * 0.86, 0), (base * twist).ZVector, 0.52, 0.15)
		elseif style == "ruler" then
			MeshKit.block(list, "PropA", v3(0.44, reach * 0.94, 0.1), base * CFrame.new(0, reach * 0.52, 0) * twist)
			list.detail = true
			for k = 1, 3 do
				MeshKit.block(list, "PropB", v3(0.26, 0.05, 0.14), base * CFrame.new(-0.08, reach * (0.2 + k * 0.2), 0) * twist)
			end
			list.detail = false
		elseif style == "spoon" then
			MeshKit.rod(list, "PropB", base * v3(0, 0.1, 0), base * v3(0, reach * 0.66, 0), 0.15)
			MeshKit.ball(list, "PropA", v3(0.62, reach * 0.52, 0.2), base * CFrame.new(0, reach * 0.74, 0) * twist)
		elseif style == "petal" then
			MeshKit.ball(list, "PropA", v3(0.7, reach * 0.86, 0.16), base * CFrame.new(0, reach * 0.52, 0) * twist)
		elseif style == "scythe" then
			MeshKit.ball(
				list,
				"PropA",
				v3(0.4, reach * 0.7, 0.13),
				base * CFrame.new(0.06, reach * 0.4, 0) * CFrame.Angles(0, 0, math.rad(-14)) * twist
			)
			MeshKit.ball(
				list,
				"PropB",
				v3(0.3, reach * 0.5, 0.12),
				base * CFrame.new(0.02, reach * 0.78, 0) * CFrame.Angles(0, 0, math.rad(32)) * twist
			)
		else
			MeshKit.ball(list, "PropA", v3(0.46, reach * 1.0, 0.14), base * CFrame.new(0, reach * 0.5, 0) * twist)
			list.detail = true
			MeshKit.ball(list, "PropB", v3(0.36, reach * 0.3, 0.17), base * CFrame.new(0, reach * 0.86, 0) * twist)
			list.detail = false
		end
	end
	if style == "petal" then
		MeshKit.ball(list, "PropB", v3(spinner.X * 1.25, spinner.X * 1.25, spinner.Y * 0.6), CFrame.new(at))
	end
	list.keep = false
end

local _ = X
return Paints
