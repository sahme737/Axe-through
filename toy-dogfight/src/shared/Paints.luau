--!strict
-- How a look changes a plane: colours per slot, paint patterns, decals and propellers.
-- Ids and colours come from Config/Kits; unknown ids fall back to the defaults. No images: everything is raised plastic.
local Kits = require(script.Parent.Config.Kits)
local MeshKit = require(script.Parent.MeshKit)
local Surfaces = require(script.Parent.Config.Surfaces)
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
Paints.Crumbs = -3 -- "team" of General Rook's planes: near-black with dull red

type Livery = { light: Color3, dark: Color3, accent: Color3 } -- wings and tail, body and undersides, stripes
local LIVERY: { [number]: Livery } = {
	[Paints.Squad] = { light = rgb(214, 210, 198), dark = rgb(70, 74, 80), accent = rgb(226, 102, 34) },
	[Paints.Crumbs] = { light = rgb(44, 45, 50), dark = rgb(92, 32, 32), accent = rgb(150, 40, 36) },
}

function Paints.livery(team: number): boolean
	return LIVERY[team] ~= nil
end

-- Does this plane wear its paint from nose to tail? Everywhere but in Battle, where wings and tail say whose it is, and not
-- on the General's planes. Then the paint's second colour is on the stripes and the trim.
function Paints.whole(look: Types.Look): boolean
	return Paints.Team[look.team] == nil and look.team ~= Paints.Crumbs and Paints.paintOf(look).id ~= Kits.Defaults.Paint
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
	local whole = Paints.whole(look)
	if whole then
		team = if metal then accent else main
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
		HatRook = { color = rgb(216, 132, 36) },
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
		Bubble = { color = rgb(74, 66, 52), reflect = 0.16, clear = 0.5 }, -- the same, seen through more easily
		Dome = { color = rgb(120, 128, 130), reflect = 0.12, clear = 0.72 }, -- over a real player: they are to be seen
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
	-- white plastic glares in the workshop's lamps: a sticker is paper
	for _, slot in { "DecalA", "DecalB" } do
		local h, sat, v = out[slot].color:ToHSV()
		out[slot] =
			{ color = if sat < 0.1 and v > 0.86 then Color3.fromHSV(0.12, 0.07, 0.86) else Color3.fromHSV(h, sat, math.min(v, 0.94)) }
	end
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
	if whole then
		out.Team = if metal then out.Trim else out.Paint
		out.Top = out.Team
		out.Stripe = if metal then out.Paint else out.Trim
		out.StripeMid = out.Stripe
		out.Scarf = { color = accent }
		out.Hub = out.Trim
	end
	return out
end

-- Flat designs --------------------------------------------------------------------------------------
-- A canvas lies on a wing: u to the right, v towards the nose, both -0.5..0.5 of `size`. `curve` says how the wing bends there
-- (Config/Surfaces, height = a + bx + cz + dx2 + ez2 + fxz in studs): each shape follows it and rises a hair above it, so
-- nothing stands off the plane like a plate.

export type Curve = { number }
type Canvas = { list: List, cf: CFrame, size: number, curve: Curve }

local HAIR = 0.022 -- how far a sticker rises above what is under it

function Paints.flat(height: number): Curve
	return { height, 0, 0, 0, 0, 0 }
end

-- The curve of the other wing, and of a canvas turned half round.
function Paints.mirrored(k: Curve): Curve
	return { k[1], -k[2], k[3], k[4], k[5], -k[6] }
end
local function halfTurned(k: Curve): Curve
	return { k[1], -k[2], -k[3], k[4], k[5], k[6] }
end

-- Where (u, v) is on the surface: Y straight up from it, Z along the shape, which is turned by `angle`; and how much the
-- surface falls away from that plane for each square stud along X and Z.
local function lie(c: Canvas, u: number, v: number, angle: number): (CFrame, number, number)
	local k = c.curve
	local x, z = u * c.size, -v * c.size
	local up = v3(-(k[2] + 2 * k[4] * x + k[6] * z), 1, -(k[3] + 2 * k[5] * z + k[6] * x)).Unit
	local s, o = math.sin(math.rad(angle)), math.cos(math.rad(angle))
	local along = v3(s, 0, o)
	along = (along - up * along:Dot(up)).Unit
	local on = v3(x, k[1] + k[2] * x + k[3] * z + k[4] * x * x + k[5] * z * z + k[6] * x * z, z)
	return c.cf * CFrame.fromMatrix(on, up:Cross(along), up, along),
		-(k[4] * o * o + k[5] * s * s - k[6] * s * o),
		-(k[4] * s * s + k[5] * o * o + k[6] * s * o)
end

-- A soft oval: the cap of an ellipsoid that comes out of the surface exactly at its edge, so it has no side to see.
local CAP = 0.68
local function oval(c: Canvas, slot: string, u: number, v: number, w: number, l: number, angle: number?, hair: number?)
	if w == l then -- a round one turns with the way the wing bends most
		angle = math.deg(math.atan2(-c.curve[6], c.curve[5] - c.curve[4])) / 2
	end
	local cf, bendX, bendZ = lie(c, u, v, angle or 0)
	local up, rx, rz = hair or HAIR, w * c.size / 2, l * c.size / 2
	local dropX, dropZ = math.max(up + bendX * rx * rx, 0.008), math.max(up + bendZ * rz * rz, 0.008)
	local deep = math.max(dropX, dropZ) / CAP
	local function full(r: number, drop: number): number
		return 2 * r / math.sqrt(1 - (1 - drop / deep) ^ 2)
	end
	MeshKit.ball(c.list, slot, v3(full(rx, dropX), deep * 2, full(rz, dropZ)), cf * CFrame.new(0, up - deep, 0))
end

-- What lies on a round sticker of width `w` in the middle of the canvas lies on this one.
local function over(c: Canvas, w: number, hair: number?): Canvas
	local up, r = hair or HAIR, w * c.size / 2
	local k = c.curve
	return { list = c.list, cf = c.cf, size = c.size, curve = { k[1] + up, k[2], k[3], k[4] - up / (r * r), k[5] - up / (r * r), k[6] } }
end

-- A thin straight-edged piece; long ones are laid in several, so that they bend with the wing.
local function tile(c: Canvas, slot: string, u: number, v: number, w: number, l: number, angle: number?, hair: number?)
	local up = hair or HAIR
	local turn = math.rad(angle or 0)
	local _, _, bend = lie(c, u, v, angle or 0)
	local long = l * c.size
	local n = math.clamp(math.ceil(long * math.sqrt(math.max(bend, 0) / 0.06)), 1, 4)
	for i = 1, n do
		local d = ((i - 0.5) / n - 0.5) * l
		local cf, bx, bz = lie(c, u + math.sin(turn) * d, v - math.cos(turn) * d, angle or 0)
		local wide, part = w * c.size, long / n
		local thick = up + 0.02 + math.max(bx, 0) * wide * wide / 4 + math.max(bz, 0) * part * part / 4
		MeshKit.block(c.list, slot, v3(wide, thick, part + (if n > 1 then 0.01 else 0)), cf * CFrame.new(0, up - thick / 2, 0))
	end
end

-- A right triangle: its corner at (u, v), one point at u = `side`, the other at v = `far`. Its three points lie on the surface.
local function spike(c: Canvas, slot: string, u: number, v: number, side: number, far: number, hair: number)
	local a, b, d = lie(c, u, v, 0), lie(c, side, v, 0), lie(c, u, far, 0)
	local _, bx, bz = lie(c, u, v, 0)
	local long = (a.Position - d.Position).Magnitude
	local wide = (a.Position - b.Position).Magnitude
	local up = a.YVector * (0.016 + hair + 0.16 * (math.max(bz, 0) * long * long + math.max(bx, 0) * wide * wide)) -- it is flat, the wing is not
	local thick = 0.09
	local sink = up - a.YVector * (thick / 2)
	MeshKit.tri(c.list, slot, a.Position + sink, b.Position + sink, d.Position + sink, thick)
end

local WING: { [string]: (Canvas) -> () } = {}

function WING.star(c: Canvas)
	for i = 0, 4 do
		local a = i * 72
		local r = math.rad(a)
		oval(c, "DecalA", -math.sin(r) * 0.22, math.cos(r) * 0.22, 0.25, 0.72, a)
	end
end

function WING.stripe(c: Canvas)
	tile(c, "DecalB", 0, 0, 0.52, 1.2, 0, 0.014)
	tile(c, "DecalA", 0, 0, 0.3, 1.2)
end

function WING.smile(c: Canvas)
	oval(c, "DecalB", 0, 0, 1.12, 1.12, 0, 0.042) -- a dark rim, so that it shows on a white plane too
	oval(c, "DecalA", 0, 0, 1.04, 1.04, 0, 0.055)
	local on = over(c, 1.04, 0.055)
	for _, side in { -1, 1 } do
		oval(on, "DecalB", side * 0.18, 0.15, 0.15, 0.24, 0, 0.012)
	end
	for i = -2, 2 do -- the mouth
		local a = i * 27
		local r = math.rad(a)
		oval(on, "DecalB", math.sin(r) * 0.3, 0.03 - math.cos(r) * 0.3, 0.085, 0.21, 90 + a, 0.012)
	end
end

function WING.paw(c: Canvas)
	oval(c, "DecalA", 0, -0.18, 0.62, 0.5)
	oval(c, "DecalA", -0.4, 0.1, 0.24, 0.34, 20)
	oval(c, "DecalA", -0.15, 0.32, 0.24, 0.36, 6)
	oval(c, "DecalA", 0.15, 0.32, 0.24, 0.36, -6)
	oval(c, "DecalA", 0.4, 0.1, 0.24, 0.34, -20)
end

function WING.bolt(c: Canvas)
	for i, slot in { "DecalB", "DecalA" } do
		local w, l, d = if i == 1 then 0.42 else 0.27, if i == 1 then 0.72 else 0.46, if i == 1 then 0.1 else 0.04
		for _, s in { -1, 1 } do
			spike(c, slot, d * s, -0.12 * s * (if i == 1 then 1 else 0.42), -w * s, l * s, 0.008 * (i - 1))
		end
	end
end

function WING.checks(c: Canvas)
	for i = -1, 1 do
		for j = -1, 1 do
			tile(c, if (i + j) % 2 == 0 then "DecalA" else "DecalB", i / 3, j / 3, 1 / 3, 1 / 3)
		end
	end
end

-- Three tall points on a band; gems on the points and along the band.
function WING.crown(c: Canvas)
	tile(c, "DecalA", 0, -0.36, 0.94, 0.2)
	for _, s in { -1, 1 } do
		spike(c, "DecalA", 0, -0.28, s * 0.25, 0.42, 0)
		spike(c, "DecalA", s * 0.47, -0.28, s * 0.09, 0.34, 0)
	end
	c.list.detail, c.list.group = true, "sticker" -- jets keep these too
	tile(c, "DecalB", 0, -0.35, 1.08, 0.32, 0, 0.008) -- a dark edge all round, so that it shows on a yellow plane too
	for _, s in { -1, 1 } do
		spike(c, "DecalB", 0, -0.3, s * 0.36, 0.56, -0.012)
		spike(c, "DecalB", s * 0.54, -0.3, s * 0.03, 0.47, -0.012)
	end
	for i = -1, 1 do
		oval(c, "DecalB", i * 0.46, if i == 0 then 0.47 else 0.39, 0.2, 0.2, 0, 0.05)
		oval(c, "DecalB", i * 0.29, -0.36, 0.15, 0.13, 0, 0.04)
	end
	c.list.detail, c.list.group = false, nil
end

-- A desk globe on its brass stand and a dotted route across the map. Never a compass rose: four points on a pale disc on a wing
-- look like the mark of a real air force. Nothing here has four arms, and the lines on the globe run one way only.
function WING.explorer(c: Canvas)
	oval(c, "DecalA", 0, 0, 1, 1, 0, 0.055)
	local on = over(c, 1, 0.055)
	oval(on, "Map", -0.2, 0.17, 0.36, 0.28, 30, 0.01) -- land
	oval(on, "Map", 0.2, -0.16, 0.28, 0.4, -20, 0.01)
	for i, wide in { 0.66, 0.92, 0.66 } do -- circles of latitude, tilted as on every globe
		local d = (i - 2) * 0.27
		oval(on, "Pearl", d * 0.34, d * 0.94, 0.05, wide, 70, 0.028)
	end
	for i = 0, 2 do -- the arm that holds it, on one side only
		local r = math.rad(100 + i * 32)
		tile(c, "Gold", math.sin(r) * 0.6, math.cos(r) * 0.6, 0.085, 0.36, -10 - i * 32, 0.03)
	end
	tile(c, "Gold", 0, -0.72, 0.62, 0.13, 0, 0.034)
	c.list.detail, c.list.group = true, "pattern"
	tile(c, "DecalB", 0.62, 0.42, 0.09, 0.24, 20)
	tile(c, "DecalB", 0.56, 0.72, 0.09, 0.24, -30)
	tile(c, "DecalB", -0.6, -0.3, 0.09, 0.24, 25)
	c.list.detail, c.list.group = false, nil
end

-- front: right way up for somebody before the nose (shop, workshop), not for whoever flies behind it.
function Paints.decal(list: List, id: string, cf: CFrame, size: number, curve: Curve, front: boolean?)
	local item = find(id, "Decal", Kits.Defaults.Decal)
	local draw = WING[item.design or "none"]
	if draw and front then
		draw({ list = list, cf = cf * CFrame.Angles(0, math.pi, 0), size = size, curve = halfTurned(curve) })
	elseif draw then
		draw({ list = list, cf = cf, size = size, curve = curve })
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

-- The same on the uploaded noses: a shark's eye and grin, or flames that lick back over the cowling. False: nothing to draw there.
-- The canvas has Z along the plane, so v is towards the nose and u is up, or down on the other side: `s` says which.
local function shark(c: Canvas, s: number)
	oval(c, "DecalA", s * 0.27, -0.02, 0.32, 0.32, 0, 0.03)
	oval(c, "Dark", s * 0.27, 0.03, 0.16, 0.18, 0, 0.044)
	oval(c, "DecalB", -s * 0.2, 0.02, 0.3, 1.02, s * 8, 0.026)
	for i = -2, 2 do -- teeth hang from the upper lip
		oval(c, "DecalA", -s * (0.15 + i * 0.022), i * 0.165 + 0.02, 0.24 - math.abs(i) * 0.03, 0.14, 0, 0.042)
	end
end
local function burning(c: Canvas, s: number)
	for i = -1, 1 do
		local long = if i == 0 then 1.1 else 0.8
		oval(c, "DecalA", s * i * 0.24, 0.5 - long / 2, 0.25, long, s * i * 7, 0.026)
	end
	for i = -1, 1 do
		local long = if i == 0 then 0.66 else 0.46
		oval(c, "DecalB", s * i * 0.23, 0.46 - long / 2, 0.13, long, s * i * 7, 0.04)
	end
end

function Paints.flushNose(list: List, id: string, planeId: string): boolean
	local design = find(id, "Decal", Kits.Defaults.Decal).design
	local shape = (Surfaces.Planes :: any)[planeId]
	if not shape or (design ~= "teeth" and design ~= "flames") then
		return false
	end
	for _, patch in if design == "teeth" then { shape.face } else shape.flames do
		for _, side in { 1, -1 } do
			local up = v3(patch.up[1] * side, patch.up[2], patch.up[3])
			local long = if patch.across then v3(side, 0, 0) else Z -- across: a face that looks forward, on a round thing
			local along = (long - up * up:Dot(long)).Unit
			local c: Canvas = {
				list = list,
				cf = CFrame.fromMatrix(v3(patch.at[1] * side, patch.at[2], patch.at[3]), up:Cross(along), up, along),
				size = patch.size,
				curve = if side > 0 then patch.curve else Paints.mirrored(patch.curve),
			}
			if design == "teeth" then
				shark(c, -side)
			else
				burning(c, side)
			end
		end
	end
	return true
end

-- Paint patterns ------------------------------------------------------------------------------------

local PATTERN: { [string]: (Canvas) -> () } = {}

function PATTERN.stripes(c: Canvas)
	tile(c, "Trim", -0.5, 0, 0.18, 1.1)
	tile(c, "Trim", 0.5, 0, 0.18, 1.1)
end

function PATTERN.checks(c: Canvas)
	for i = -2, 1 do
		for j = 0, 1 do
			if (i + j) % 2 == 0 then
				tile(c, "Trim", (i + 0.5) * 0.3, (j - 0.5) * 0.44, 0.3, 0.44)
			end
		end
	end
end

function PATTERN.dots(c: Canvas)
	oval(c, "Trim", -0.4, 0.3, 0.3, 0.3)
	oval(c, "Trim", 0.42, 0.26, 0.24, 0.24)
	oval(c, "Trim", 0.36, -0.36, 0.32, 0.32)
	oval(c, "Trim", -0.36, -0.3, 0.2, 0.2)
end

function PATTERN.splash(c: Canvas)
	oval(c, "Trim", -0.34, 0.24, 0.56, 0.4, 24)
	oval(c, "Trim", 0.32, -0.26, 0.6, 0.36, -18)
	oval(c, "Trim", 0.46, 0.3, 0.24, 0.2)
end

function PATTERN.panels(c: Canvas)
	tile(c, "Trim", -0.5, 0, 0.05, 1.1)
	tile(c, "Trim", 0.5, 0, 0.05, 1.1)
end

function Paints.pattern(list: List, id: string, cf: CFrame, size: number, curve: Curve)
	local paint = find(id, "Paint", Kits.Defaults.Paint)
	local draw = PATTERN[paint.pattern or "plain"]
	if draw then
		draw({ list = list, cf = cf, size = size, curve = curve })
	end
end

-- The pattern on an uploaded jet: on its painted panels, beside the wing sticker and never under it. `listOf`: the list of a piece.
-- `covered`: the wings wear something else.
function Paints.jetPattern(listOf: (string) -> List, id: string, planeId: string, covered: boolean)
	local shape = (Surfaces.Planes :: any)[planeId]
	for _, patch in if shape then shape.paint or {} else {} do
		if covered and patch.on == "wing" then
			continue
		end
		for _, side in { -1, 1 } do
			local up = v3(patch.up[1] * side, patch.up[2], patch.up[3])
			local along = (Z - up * up.Z).Unit
			local list = listOf(if patch.on == "wing" then (if side < 0 then "wingL" else "wingR") else "fuselage")
			Paints.pattern(
				list,
				id,
				CFrame.fromMatrix(v3(patch.at[1] * side, patch.at[2], patch.at[3]), up:Cross(along), up, along),
				patch.size,
				if side > 0 then patch.curve else Paints.mirrored(patch.curve)
			)
		end
	end
end

-- Where the bands and spots of a paint go on the uploaded bodies, front to back: clear of the cockpit, the exhausts and the belts.
-- The first `front` lie on the painted half; the others show only when the whole plane wears its paint.
local ROUND: { [string]: { front: number, at: { number } } } = {
	sprout = { front = 2, at = { -2.1, -0.65, 1.1, 2.0 } },
	dart = { front = 2, at = { -2.8, -1.05, 1.3, 2.2 } },
	bumble = { front = 2, at = { -2.0, -0.7, 0.6, 2.1 } },
	loop = { front = 2, at = { -1.75, -0.85, 0.8, 1.4 } },
	comet = { front = 2, at = { -2.8, -0.3, 0.9, 2.0 } },
	mallard = { front = 1, at = { -2.3, 1.4, 2.3 } },
}

-- How thick the uploaded body is at z, and how high its middle lies there. 0: it is not round there.
local function girth(planeId: string, z: number): (number, number)
	local shape = (Surfaces.Planes :: any)[planeId]
	if not shape or not shape.radius then
		return 0, 0
	end
	local at = (z - Surfaces.From) / Surfaces.Step + 1
	local i = math.floor(at)
	local a, b = shape.radius[i] or 0, shape.radius[i + 1] or 0
	if a == 0 or b == 0 then
		return 0, 0
	end
	local f = at - i
	return a + (b - a) * f, shape.middle[i] + (shape.middle[i + 1] - shape.middle[i]) * f
end

-- The racing stripe along the uploaded back, bending with it; false when that is not measured.
function Paints.flushStripe(list: List, planeId: string): boolean
	local shape = (Surfaces.Planes :: any)[planeId]
	if not shape or not shape.back then
		return false
	end
	local back, slope = shape.back :: { number }, shape.shoulder :: { number }
	local n = #back
	local function gap(m: number): boolean
		return back[m] == 0 or back[m + 1] == 0 or math.abs(back[m + 1] - back[m]) > Surfaces.Step * 0.9
	end
	-- each stretch is as wide as its narrowest place bears
	local width: { number } = {}
	local from = 1
	for m = 1, n do
		if m == n or gap(m) then
			local most = 0.03
			for q = from, m do
				most = math.max(most, slope[q])
			end
			for q = from, m do
				width[q] = math.clamp(0.022 / most, 0.24, 0.6)
			end
			from = m + 1
		end
	end
	local i = 1
	while i < n do
		if gap(i) then
			i += 1
			continue
		end
		-- as long a piece as stays within a hair of the back
		local j = i + 1
		while j < n and not gap(j) do
			local good = true
			for m = i + 1, j do
				local f = (m - i) / (j + 1 - i)
				good = good and math.abs(back[i] + (back[j + 1] - back[i]) * f - back[m]) < 0.016
			end
			if not good then
				break
			end
			j += 1
		end
		local a = v3(0, back[i], Surfaces.From + (i - 1) * Surfaces.Step)
		local b = v3(0, back[j], Surfaces.From + (j - 1) * Surfaces.Step)
		local drop = 0 -- how far the back falls away 0.2 to the side
		for m = i, j do
			drop = math.max(drop, slope[m])
		end
		local cf = CFrame.fromMatrix((a + b) / 2, X, (b - a).Unit:Cross(X), (b - a).Unit)
		for k, slot in { "DecalB", "DecalA" } do
			local wide = width[i] * (if k == 1 then 1 else 0.6)
			local thick = 0.06 + drop * (wide / 0.4) ^ 2
			MeshKit.block(
				list,
				slot,
				v3(wide, thick, (b - a).Magnitude + 0.03),
				cf * CFrame.new(0, (if k == 1 then 0.018 else 0.032) - thick / 2, 0)
			)
		end
		i = j
	end
	return true
end

-- The same as bodyPattern on an uploaded body: flush, and over all of it when all of it is painted.
function Paints.flushPattern(list: List, id: string, planeId: string, whole: boolean)
	local pattern = find(id, "Paint", Kits.Defaults.Paint).pattern
	local places = ROUND[planeId]
	if not places then
		return
	end
	local function ring(z: number, wide: number)
		local a, y = girth(planeId, z - wide / 2)
		local b = girth(planeId, z + wide / 2)
		if a > 0 and b > 0 then
			MeshKit.drum(list, "Trim", v3(0, y, z), Z, math.max(a, b) * 2 + 0.07, wide)
		end
	end
	local function spot(z: number, side: number, angle: number, w: number, l: number, turn: number)
		local r, y = girth(planeId, z)
		local before, after = girth(planeId, z - 0.2), girth(planeId, z + 0.2)
		if r == 0 or before == 0 or after == 0 then
			return
		end
		local a = math.rad(angle) * side
		local up = v3(math.sin(a), math.cos(a), 0)
		local c: Canvas = {
			list = list,
			cf = CFrame.fromMatrix(v3(0, y, z) + up * r, up:Cross(Z), up, Z),
			size = math.min(r, 1.1),
			curve = { 0, 0, (after - before) / 0.4, -0.5 / r, 0, 0 },
		}
		oval(c, "Trim", 0, 0, w, l, turn, 0.026)
	end
	for i, z in places.at do
		if i > places.front and not whole then
			break
		end
		if pattern == "stripes" then
			ring(z, 0.24)
		elseif pattern == "checks" then
			ring(z - 0.13, 0.1)
			ring(z + 0.13, 0.1)
		elseif pattern == "dots" then
			for _, side in { -1, 1 } do
				spot(z, side, if i % 2 == 0 then 74 else 48, 0.44, 0.44, 0)
				spot(z + 0.3, side, if i % 2 == 0 then 38 else 96, 0.3, 0.3, 0)
			end
		elseif pattern == "splash" then
			for _, side in { -1, 1 } do
				spot(z, side, if i % 2 == 0 then 72 else 46, 0.62, 0.9, side * 20)
				spot(z + 0.34, side, if i % 2 == 0 then 30 else 98, 0.26, 0.3, 0)
			end
		end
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
	list.fine = true
	MeshKit.ball(list, "Hub", v3(spinner.X, spinner.X, spinner.Y), CFrame.new(at), hub)
	list.fine = nil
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
