--!strict
-- The toy planes, each made of 8 kit pieces: six propeller planes here, five fancy ones in Jets.luau. Forward is -Z, up is +Y, wingspan about 9 studs.
--
--   PlaneModel.build(planeId, look, options?): Model   anchored PrimaryPart "Body", all else welded to it.
--       Move it with PlaneModel.place(model, cf) or model:PivotTo(cf). Never anchor the other parts.
--       Every part has the attribute "Piece". Attachments on Body: MuzzleL, MuzzleR, Tail, WingL, WingR, Special, Seat.
--       `look.rider` opens the cockpit for a real player's mini avatar: client/Avatars seats it at Seat, size "SeatSize".
--   PlaneModel.spin(model, angle)                      turns the propeller(s); call it every frame.
--       `look.mastery` 0-5 adds, one on top of the other: 1 a painted stripe down the back, 2 a bronze nameplate, 3 the
--       attribute "TrailTint" (Color3, for the trail), 4 the nameplate in gold, 5 gold wing tips. Attribute "Mastery".
--       Decal "d_explorer" (or "explorer"): map-paper wings, a globe on each, and a small one behind the pilot.
--       `look.toys` = POWER (0 or 1 plain) bolts on toy upgrades, one on top of the other: 2 fat pop-guns and cotton-reel
--       pods, 3 a brass nose ring, 4 twin kazoo boosters, 5 a big wind-up key at the back. For show: hit sizes never change.
--       The key turns with PlaneModel.wind(model, angle); PlaneModel.spin does it too.
--       Attribute "Toys"; parts are named ToyGun, ToyPod, ToyRing, ToyKazoo, ToyKey.
--   PlaneModel.animate(model, clock, power, firing?, doors?)   jets only (attribute "Jet"): call it every frame instead of
--       spin. Flames follow `power` (0 parked, 0.5 cruising, 1 boost). On a propeller plane it does nothing.
--   PlaneModel.pieces(planeId): {PieceInfo}            in building order.
--   PlaneModel.split(planeId, look): {[piece]: Model}  each piece as its own Model at its place on the plane, for the burst.
--   PlaneModel.sprue(planeId, built): Model            the kit frame, facing -Z, centred on its PrimaryPart.
local Avatar = require(script.Parent.Config.Effects).Avatar
local GeneralModel = require(script.Parent.GeneralModel)
local Jets = require(script.Parent.Jets)
local Kits = require(script.Parent.Config.Kits)
local MeshKit = require(script.Parent.MeshKit)
local Paints = require(script.Parent.Paints)
local Surfaces = require(script.Parent.Config.Surfaces)
local Types = require(script.Parent.Types)

type List = MeshKit.List
type Spec = MeshKit.Spec

local PlaneModel = {}

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local v3 = Vector3.new
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local SIDES = { -1, 1 }

PlaneModel.Order = Kits.PieceOrder :: { string }
PlaneModel.MaxParts = 69 -- plus the invisible Body: small things go until a plane is this light
PlaneModel.MostParts = 135 -- what a plane may weigh wearing everything at once: nothing that was bought is ever left out
PlaneModel.Ids = { "sprout", "dart", "bumble", "loop", "comet", "mallard", "talon", "manta", "grizzly", "arrow", "saucer" }

local LABELS: { [string]: string } = {
	fuselage = "Fuselage",
	wingL = "Left wing",
	wingR = "Right wing",
	tail = "Tail",
	engine = "Engine",
	propeller = "Propeller",
	wheels = "Wheels",
	cockpit = "Cockpit",
}
local LABEL_OVERRIDES: { [string]: { [string]: string } } = {
	mallard = { wheels = "Floats", engine = "Twin engines", propeller = "Propellers" },
}

-- A place for a raised decal: Y points away from the surface.
type Spot = { piece: string, cf: CFrame, under: CFrame, size: number, lift: number } -- under: the same, Y pointing down
local FLAT = Paints.flat(0.02)

type Plane = {
	lists: { [string]: List },
	marks: { [string]: Vector3 }, -- attachments
	spots: { Spot },
	props: { { at: Vector3, size: number, blades: number, spinner: Vector2 } },
	nose: Paints.Nose,
	hull: Paints.Hull,
	team: number,
	tips: { { piece: string, cf: CFrame, chord: number, thick: number } }, -- right at the wing tips, X along the wing
	plate: Vector2, -- height and z of the nameplate
	back: Paints.Hull?, -- a raised back that covers the hull's own
	dial: Vector3, -- where the explorer's globe stands
	seat: Vector3, -- the pilot's neck
	seatSize: number, -- 1 = Sprout's pilot
	seatBack: number, -- how much further back a real player sits
	hinges: { [string]: { at: Vector3, axis: Vector3, range: number } }, -- doors
	flames: { [string]: { from: Vector3, dir: Vector3, size: Vector3 } }?, -- jets
	shell: Paints.Hull?, -- the painted front, when the body is not one ellipsoid
	seam: number?,
	plain: boolean?, -- no paint pattern on the body
	peg: number, -- first of the cockpit parts that make room for a real player
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function new(team: number): Plane
	local lists: { [string]: List } = {}
	for _, piece in PlaneModel.Order do
		lists[piece] = MeshKit.list(piece)
	end
	return {
		lists = lists,
		marks = {},
		spots = {},
		props = {},
		nose = { center = Vector3.zero, radius = 1, back = 0 },
		hull = { center = Vector3.zero, size = Vector3.one },
		team = team,
		tips = {},
		plate = Vector2.zero,
		dial = Vector3.zero,
		seat = Vector3.zero,
		seatSize = 1,
		seatBack = 0,
		hinges = {},
		peg = math.huge,
	}
end

-- Marks everything `fn` adds as fine detail, dropped on low quality.
local function detail(list: List, fn: () -> ())
	list.detail = true
	fn()
	list.detail = false
end

-- Marks parts that go only when a very busy look would otherwise break the part budget.
local function spare(list: List, fn: () -> ())
	list.detail, list.group = true, "spare"
	fn()
	list.detail, list.group = false, nil
end

-- Wings ---------------------------------------------------------------------------------------------

type Wing = {
	root: Vector3, -- right-hand side; mirrored for the left
	span: number, -- length of one side, without the round tip
	rootZ: Vector2, -- leading, trailing edge at the root
	tipZ: Vector2, -- ... at the tip
	thick: number,
	rise: number, -- dihedral, degrees
	tipAt: number, -- where the team colour starts, 0..1
	camber: number, -- belly height added, 0 = flat
	gun: number?, -- distance out of the gun
	decal: number?, -- decal distance out, 0..1
	decalSize: number?,
}

local function wing(p: Plane, side: number, w: Wing, tag: string?)
	local piece = if side < 0 then "wingL" else "wingR"
	local list = p.lists[piece]
	local rise = math.rad(w.rise)
	local out = v3(side * math.cos(rise), math.sin(rise), 0)
	local up = v3(-side * math.sin(rise), math.cos(rise), 0)
	local root = v3(w.root.X * side, w.root.Y, 0)
	local rot = CFrame.fromMatrix(Vector3.zero, out * side, up, Z)
	local function pt(u: number, z: number, lift: number?): Vector3
		return root + out * u + Z * z + up * (lift or 0)
	end
	local function edge(u: number): (number, number)
		local f = u / w.span
		return w.rootZ.X + (w.tipZ.X - w.rootZ.X) * f, w.rootZ.Y + (w.tipZ.Y - w.rootZ.Y) * f
	end
	-- A slab is a wedge: full thickness at the front, thin at the back, so the chase camera sees a wing and not a plank.
	local function slab(slot: string, u: number, width: number, front: number, back: number, raise: number, slant: number?)
		local spec = block(
			list,
			slot,
			v3(width, w.thick, back - front),
			rot * CFrame.Angles(0, math.pi + (slant or 0), 0) + pt(u, (front + back) / 2, raise)
		)
		spec.shape = "Wedge"
	end
	-- one panel between two distances out: a slab, triangles for the taper, a round leading edge
	local function panel(slot: string, u0: number, u1: number, thick: number)
		local l0, t0 = edge(u0)
		local l1, t1 = edge(u1)
		-- a taper too small to see is one slab; a real one gets a triangle
		local bendL, bendT = math.abs(l0 - l1) > 0.24, math.abs(t0 - t1) > 0.24
		local front = if bendL then math.max(l0, l1) else (l0 + l1) / 2
		local back = if bendT then math.min(t0, t1) else (t0 + t1) / 2
		slab(slot, (u0 + u1) / 2, u1 - u0, front, back, 0)
		if bendL and l0 < l1 then
			tri(list, slot, pt(u0, l1), pt(u1, l1), pt(u0, l0), thick)
		elseif bendL then
			tri(list, slot, pt(u1, l0), pt(u0, l0), pt(u1, l1), thick)
		end
		if bendT and t0 > t1 then
			tri(list, slot, pt(u0, t1), pt(u1, t1), pt(u0, t0), thick)
		elseif bendT then
			tri(list, slot, pt(u1, t0), pt(u0, t0), pt(u1, t1), thick)
		end
		list.detail, list.group = true, "edge"
		if u0 == 0 then
			rod(list, slot, pt(u0, l0), pt(u1, l1), thick)
		else -- the last stretch thins out into the round tip
			local a, d = pt(u0, l0), pt(u1, l1) - pt(u0, l0)
			ball(list, slot, v3(d.Magnitude * 2.3, thick, thick), MeshKit.frame(a, d))
		end
		list.detail, list.group = false, nil
	end
	local cut = w.span * w.tipAt
	-- From behind you must see at once whose plane it is: the whole top is the team's. The paint you own is underneath
	-- (and on the body), where it shows in every turn. "Top" is the team colour too; only the explorer's map replaces it.
	panel(if w.camber <= 0 and tag == nil then "Top" else "Team", 0, cut, w.thick)
	panel("Team", cut, w.span, w.thick)
	do
		local l0, t0 = edge(0)
		local l, t = edge(w.span * 0.9)
		list.group = "under"
		slab("Paint", w.span * 0.47, w.span * 0.86, math.max(l0, l) - 0.02, math.min(t0, t) - 0.06, -0.05)
		list.group = nil
	end
	-- round tip
	local l1, t1 = edge(w.span)
	local chord = t1 - l1 + w.thick * 0.5
	local lean = CFrame.Angles(math.atan(w.thick / (t1 - l1)), 0, 0)
	ball(
		list,
		"Team",
		v3(chord * 0.95, w.thick * 0.72, chord),
		rot * CFrame.Angles(math.atan(w.thick / (t1 - l1)) * 0.8, 0, 0) + pt(w.span, (l1 + t1) / 2 - w.thick * 0.12, -w.thick * 0.3)
	)
	-- belly: a soft bulge along the sloping top
	local bellyU, bellyR = cut * 0.42, cut * 0.525
	if w.camber > 0 then
		local l, t = edge(bellyU)
		ball(list, "Top", v3(bellyR * 2, w.camber * 2, (t - l) * 0.84), rot * lean + pt(bellyU, (l + t) / 2 - (t - l) * 0.03, -0.02))
	end
	-- team stripes: Red has one broad stripe, Blue two thin ones, so shape tells the teams apart too
	local rake = math.rad(-16 * side) -- raked back like an arrowhead
	local function stripe(u: number, width: number)
		local l, t = edge(u)
		if math.abs(w.tipZ.X - w.rootZ.X) > 0.4 then
			l = math.max(l, w.tipZ.X) -- swept wing: the stripe lies on the sloping part only
		end
		list.detail = tag ~= nil
		local short = (t - l) * 0.02 + width * 0.14 -- a raked band stays inside the wing's edges
		slab("Stripe", u, width, l + short, t - short, 0.045, rake)
		list.detail = false
	end
	if p.team == 2 then
		stripe(cut + 0.14, 0.17)
		stripe(cut + 0.46, 0.17)
	else
		stripe(cut + 0.3, 0.4)
	end
	if Paints.livery(p.team) then -- panel lines: along the chord twice, and the flap
		list.detail, list.group, list.keep = true, "lines", true
		for _, u in { cut - 0.04, w.span * 0.95 } do
			local l, t = edge(u)
			slab("Line", u, 0.045, l + 0.14, t - 0.12, 0.022)
		end
		local mid = (cut + w.span) / 2
		local l, t = edge(mid)
		local back = (t - l) * 0.24
		block(list, "Line", v3(w.span - cut - 0.1, 0.06, 0.055), rot * lean + pt(mid, t - back, w.thick * (back / (t - l) - 0.5)))
		list.detail, list.group, list.keep = false, nil, false
	end
	if w.gun then
		local l = edge(w.gun)
		rod(list, "Brass", pt(w.gun, l + 0.4, -0.02), pt(w.gun, l - 0.55, -0.02), 0.2)
		if tag == nil then
			p.marks[if side < 0 then "MuzzleL" else "MuzzleR"] = pt(w.gun, l - 0.6)
		end
	end
	if w.decal then
		local u = w.span * w.decal
		local l, t = edge(u)
		local f = math.min(math.abs(u - bellyU) / bellyR, 1)
		table.insert(p.spots, {
			piece = piece,
			cf = CFrame.fromMatrix(pt(u, (l + t) / 2), out * side, up, Z) * lean,
			under = CFrame.fromMatrix(pt(u, (l + t) / 2, -w.thick / 2 - 0.05), out * -side, -up, Z),
			size = w.decalSize or 1.3,
			lift = w.camber * math.sqrt(1 - f * f) + 0.03,
		})
	end
	if tag == nil then
		table.insert(p.tips, {
			piece = piece,
			cf = CFrame.fromMatrix(pt(w.span + chord * 0.27, (l1 + t1) / 2 - w.thick * 0.12, -w.thick * 0.24), out * side, up, Z)
				* CFrame.Angles(math.atan(w.thick / (t1 - l1)) * 0.8, 0, 0),
			chord = chord,
			thick = w.thick,
		})
		p.marks[if side < 0 then "WingL" else "WingR"] = pt(w.span + chord * 0.45, (l1 + t1) / 2)
	end
end

local function wings(p: Plane, w: Wing, tag: string?)
	for _, side in SIDES do
		wing(p, side, w, tag)
	end
end

-- Shared bits ---------------------------------------------------------------------------------------

local function propeller(p: Plane, center: Vector3, size: number, blades: number, spinner: Vector2)
	table.insert(p.props, { at = center, size = size, blades = blades, spinner = spinner })
end

local PAINTED = 0.62 -- share of the body length under the front shell
local SEAM = -0.155 -- where that shell dips into the body, -1 nose .. 1 tail

-- The main body ellipsoid, and where nose decals sit.
local function hull(p: Plane, size: Vector3, center: Vector3, noseAt: Vector3, noseRadius: number, noseBack: number)
	-- Far away the body is what you see, so its back half and top are the team's. A second, shorter shell over the front
	-- half carries the paint you own.
	ball(p.lists.fuselage, "Team", size, CFrame.new(center))
	ball(
		p.lists.fuselage,
		"Paint",
		v3(size.X * 1.06, size.Y * 1.06, size.Z * PAINTED),
		CFrame.new(center - Z * size.Z * (0.5 - PAINTED / 2))
	)
	-- a ring hides the ragged line where the two meet
	p.lists.fuselage.group = "seam"
	drum(p.lists.fuselage, "Trim", center + Z * (SEAM * size.Z / 2), Z, size.Y * math.sqrt(1 - SEAM * SEAM) + 0.09, 0.16)
	p.lists.fuselage.group = nil
	p.hull = { size = size, center = center }
	p.nose = { center = noseAt, radius = noseRadius, back = noseBack }
end

-- Team stripes across a fin that is one ellipsoid of `size` at `cf`; `up` is where along its height, -1..1.
local function finStripes(p: Plane, list: List, size: Vector3, cf: CFrame, up: number)
	local function one(f: number, height: number)
		local r = math.sqrt(math.max(1 - f * f, 0))
		ball(list, "Stripe", v3(size.X * r + 0.1, height, size.Z * r * 1.0), cf * CFrame.new(0, f * size.Y / 2, 0))
	end
	if p.team == 2 then
		one(up + 0.14, size.Y * 0.11)
		one(up - 0.14, size.Y * 0.11)
	else
		one(up, size.Y * 0.24)
	end
end

-- A little peg pilot: head, helmet, goggles, scarf.
local function pilot(p: Plane, x: number, y: number, z: number, s: number)
	local list = p.lists.cockpit
	p.seat, p.seatSize, p.peg = v3(x, y - 0.34 * s, z), s, #list.specs + 1
	ball(list, "Leather", v3(0.74, 0.74, 0.74) * s, at(x, y + 0.03 * s, z + 0.04 * s))
	ball(list, "Skin", v3(0.62, 0.6, 0.6) * s, at(x, y - 0.04 * s, z - 0.09 * s))
	for _, side in SIDES do
		spare(list, function()
			drum(list, "Goggles", v3(x + side * 0.16 * s, y + 0.07 * s, z - 0.37 * s), Z, 0.27 * s, 0.14 * s)
		end)
	end
	detail(list, function()
		drum(list, "Scarf", v3(x, y - 0.34 * s, z), Y, 0.56 * s, 0.16 * s)
	end)
end

-- Room for a real player: the peg pilot and the glass dome go, a low windscreen and a leather rim come.
local function openCockpit(p: Plane)
	local list = p.lists.cockpit
	local s = p.seatSize
	p.seat += v3(0, Avatar.lift * s, p.seatBack)
	local rest: { Spec } = {}
	for i, spec in list.specs do
		if i < p.peg then
			table.insert(rest, spec)
		end
	end
	list.specs = rest
	local top = p.seat.Y - 0.3 * s
	drum(list, "Leather", v3(p.seat.X, top - 0.1, p.seat.Z), Y, 1.5 * s, 0.3)
	list.keep = true
	block(list, "Glass", v3(1.15 * s, 0.7 * s, 0.08), at(p.seat.X, top + 0.25 * s, p.seat.Z - 0.95 * s) * CFrame.Angles(math.rad(25), 0, 0))
	list.keep = false
end

-- The jets have a closed cockpit: a real player sits in a tub on the hull, a seat behind them, under a clear dome high enough for a
-- big head with its hair. (0, neck, z) is where the head begins; `hull` how high the hull is there; `pod`: how
-- tall the painted fairing is that carries it, where the hull is too narrow.
local ROOMS: { [string]: { neck: number, z: number, hull: number, size: number, wide: number, long: number, pod: number } } = {
	talon = { neck = 0.78, z = -2.1, hull = 0.55, size = 0.52, wide = 1.24, long = 2.7, pod = 0.8 },
	grizzly = { neck = 0.91, z = -1.7, hull = 0.68, size = 0.54, wide = 1.28, long = 2.5, pod = 0.8 },
	arrow = { neck = 0.71, z = -3.5, hull = 0.48, size = 0.5, wide = 1.18, long = 3.0, pod = 1 },
	manta = { neck = 1, z = -0.9, hull = 0.8, size = 0.5, wide = 1.24, long = 2.6, pod = 1 },
}
local ROOM = 1.8 -- from the neck to the glass, times the size of the avatar: the head takes 1.25 of it, its hair up to 1.6
PlaneModel.HeadRoom = ROOM - 0.08

local function closedCockpit(p: Plane, planeId: string)
	local room = ROOMS[planeId]
	local list = p.lists.cockpit
	table.clear(list.specs)
	p.seat, p.seatSize = v3(0, room.neck, room.z), room.size
	p.dial = v3(0, p.dial.Y, math.max(p.dial.Z, room.z + room.long / 2 + 0.45))
	local s, z = room.size, room.z
	local mid = room.hull + 0.02
	local tall = (room.neck + ROOM * s - mid) * 2
	list.keep, list.group = true, "baked"
	ball(list, "Paint", v3(room.wide * 1.32, room.pod, room.long + 1.1), at(0, room.hull + 0.16 - room.pod / 2, z + 0.1))
	ball(list, "Frame", v3(room.wide + 0.12, 0.36, room.long + 0.14), at(0, mid, z)) -- the sill
	ball(list, "Leather", v3(room.wide - 0.08, 0.42, room.long - 0.1), at(0, mid, z)) -- and what it is lined with
	block(list, "Dark", v3(0.8, 0.75, 0.2) * s, at(0, room.neck - 0.05 * s, z + 0.98 * s) * CFrame.Angles(math.rad(-10), 0, 0)) -- the seat, its rest behind the neck
	block(list, "Team", v3(0.56, 0.26, 0.24) * s, at(0, room.neck + 0.3 * s, z + 1.02 * s) * CFrame.Angles(math.rad(-10), 0, 0))
	ball(list, "Dome", v3(room.wide, tall, room.long), at(0, mid, z))
	local bow = 0.3 -- of the length, in front of the face: a hoop, never a disc, or it would hide them
	local k = math.sqrt(1 - (bow * 2) ^ 2) / 2
	local last: Vector3? = nil
	for i = -3, 3 do
		local a = math.rad(i * 28)
		local here = v3(math.sin(a) * room.wide * k, mid + math.cos(a) * tall * k, z - room.long * bow)
		if last then
			rod(list, "Frame", last, here, 0.09)
		end
		last = here
	end
	list.keep, list.group = false, nil
end

local function wheel(list: List, x: number, y: number, z: number, size: number, width: number)
	ball(list, "Rubber", v3(width * 1.6, size, size), at(x, y, z))
	drum(list, "Hub", v3(x, y, z), X, size * 0.68, width * 1.68)
	detail(list, function()
		drum(list, "Brass", v3(x, y, z), X, size * 0.2, width * 1.86)
	end)
end

-- A band around the body at z.
local function band(p: Plane, slot: string, z: number, width: number)
	local h = p.hull
	local f = (z - h.center.Z) / (h.size.Z / 2)
	drum(p.lists.fuselage, slot, v3(h.center.X, h.center.Y, z), Z, h.size.Y * math.sqrt(1 - f * f) + 0.06, width)
end

-- The planes ----------------------------------------------------------------------------------------

local BUILDERS: { [string]: (team: number) -> Plane } = {}

-- Sprout: friendly, round nose, low capsule wings, big bubble.
function BUILDERS.sprout(team: number): Plane
	local p = new(team)
	local f = p.lists.fuselage
	hull(p, v3(2.05, 2.05, 7.0), v3(0, 0, 0.5), v3(0, 0, -2.05), 1.07, -1.35)
	ball(f, "Paint", v3(1.5, 1.2, 4.6), at(0, -0.5, -0.4)) -- belly
	wings(p, {
		root = v3(0.55, -0.42, 0),
		span = 3.25,
		rootZ = Vector2.new(-1.3, 0.75),
		tipZ = Vector2.new(-1.25, 0.65),
		thick = 0.3,
		rise = 6,
		tipAt = 0.72,
		camber = 0.24,
		gun = 1.35,
		decal = 0.44,
		decalSize = 1.3,
	})
	local t = p.lists.tail
	ball(t, "Team", v3(3.5, 0.26, 1.3), at(0, 0.2, 3.35))
	ball(t, "Team", v3(0.28, 2.2, 1.45), at(0, 0.85, 3.45))
	finStripes(p, t, v3(0.28, 2.2, 1.45), at(0, 0.85, 3.45), 0.4)
	local e = p.lists.engine
	drum(e, "Paint", v3(0, 0, -2.0), Z, 2.14, 1.25)
	ball(e, "Team", v3(2.14, 2.14, 1.1), at(0, 0, -2.6))
	drum(e, "Brass", v3(0, 0, -1.35), Z, 2.22, 0.16)
	drum(e, "Dark", v3(0, 0, -3.02), Z, 1.12, 0.16)
	drum(e, "Trim", v3(0, 0, -2.86), Z, 1.42, 0.22)
	for _, side in SIDES do
		detail(e, function()
			rod(e, "Steel", v3(side * 0.72, -0.72, -1.9), v3(side * 0.86, -0.92, -0.7), 0.26)
		end)
	end
	propeller(p, v3(0, 0, -3.35), 4.2, 2, Vector2.new(0.75, 0.9))
	local w = p.lists.wheels
	for _, side in SIDES do
		rod(w, "Steel", v3(side * 1.15, -0.5, -0.95), v3(side * 1.4, -1.75, -1.2), 0.17)
		wheel(w, side * 1.48, -1.8, -1.2, 1.15, 0.42)
	end
	rod(w, "Steel", v3(0, -0.3, 3.2), v3(0, -0.8, 3.5), 0.13)
	drum(w, "Rubber", v3(0, -0.85, 3.5), X, 0.46, 0.2)
	local c = p.lists.cockpit
	drum(c, "Dark", v3(0, 0.78, -0.1), Y, 1.2, 0.5)
	pilot(p, 0, 1.28, 0, 1.0)
	c.keep = true
	ball(c, "Glass", v3(1.35, 1.6, 2.1), at(0, 0.98, -0.1))
	c.keep = false
	detail(c, function()
		drum(c, "Team", v3(0, 0.98, -0.1), Z, 1.58, 0.1)
	end)
	p.marks.Tail = v3(0, 0.1, 4.1)
	p.marks.Special = v3(0, -1.0, -0.4)
	p.plate = Vector2.new(0.22, 1.25)
	p.dial = v3(0, 1.36, 1.75)
	return p
end

-- Dart: a slim little racer with a needle nose, swept wings and a V tail.
function BUILDERS.dart(team: number): Plane
	local p = new(team)
	local f = p.lists.fuselage
	hull(p, v3(1.35, 1.35, 8.0), v3(0, 0, 0.3), v3(0, 0.02, -2.75), 0.62, -1.9)
	spare(f, function()
		ball(f, "Paint", v3(1.0, 0.85, 5), at(0, -0.3, -0.7))
	end)
	ball(f, "Team", v3(0.62, 0.9, 3.4), at(0, 0.55, 1.35))
	wings(p, {
		root = v3(0.35, -0.12, 0),
		span = 3.25,
		rootZ = Vector2.new(-1.25, 0.75),
		tipZ = Vector2.new(0.05, 0.85),
		thick = 0.22,
		rise = 3,
		tipAt = 0.68,
		camber = 0.16,
		gun = 0.95,
		decal = 0.36,
		decalSize = 1.0,
	})
	local t = p.lists.tail
	for _, side in SIDES do -- V tail
		local tilt = CFrame.Angles(0, 0, math.rad(side * -40))
		ball(t, "Team", v3(0.22, 2.7, 1.25), at(side * 0.75, 0.85, 3.45) * tilt)
		finStripes(p, t, v3(0.22, 2.7, 1.25), at(side * 0.75, 0.85, 3.45) * tilt, 0.42)
	end
	ball(t, "Team", v3(0.9, 0.9, 1.5), at(0, 0.05, 3.6))
	local e = p.lists.engine
	ball(e, "Paint", v3(1.32, 1.32, 3.6), at(0, 0, -2.1))
	spare(e, function()
		drum(e, "Brass", v3(0, 0, -1.95), Z, 1.36, 0.14)
	end)
	drum(e, "Team", v3(0, 0, -3.1), Z, 1.12, 0.5)
	for _, side in SIDES do
		spare(e, function()
			ball(e, "Dark", v3(0.34, 0.5, 1.0), at(side * 0.55, -0.32, -2.2))
		end)
		detail(e, function()
			rod(e, "Brass", v3(side * 0.44, 0.24, -2.1), v3(side * 0.74, 0.24, -1.4), 0.24)
		end)
	end
	propeller(p, v3(0, 0, -3.65), 3.5, 2, Vector2.new(0.72, 1.7))
	local w = p.lists.wheels
	for _, side in SIDES do -- racing spats
		rod(w, "Trim", v3(side * 0.6, -0.3, -0.5), v3(side * 0.95, -1.35, -0.7), 0.2)
		ball(w, "Team", v3(0.46, 0.8, 1.6), at(side * 1.0, -1.45, -0.6))
		drum(w, "Rubber", v3(side * 1.0, -1.65, -0.7), X, 0.72, 0.24)
	end
	detail(w, function()
		drum(w, "Rubber", v3(0, -0.45, 3.6), X, 0.36, 0.16)
	end)
	local c = p.lists.cockpit
	drum(c, "Dark", v3(0, 0.45, 0.05), Y, 0.8, 0.4)
	pilot(p, 0, 0.82, 0.05, 0.72)
	c.keep = true
	ball(c, "Glass", v3(0.92, 1.05, 2.3), at(0, 0.6, -0.05))
	c.keep = false
	detail(c, function()
		drum(c, "Team", v3(0, 0.6, 0.35), Z, 1.0, 0.09)
	end)
	p.marks.Tail = v3(0, 0.05, 4.4)
	p.marks.Special = v3(0, -0.7, -0.4)
	p.plate = Vector2.new(0.12, 0.85)
	p.dial = v3(0, 1.2, 2.2)
	p.back = { size = v3(0.62, 0.9, 3.4), center = v3(0, 0.55, 1.35) }
	return p
end

-- Bumble: a flying barrel with stubby thick wings and twin round fins.
function BUILDERS.bumble(team: number): Plane
	local p = new(team)
	local f = p.lists.fuselage
	hull(p, v3(3.1, 3.1, 7.0), v3(0, 0.1, 0.6), v3(0, 0.1, -2.2), 1.5, -1.6)
	band(p, "Trim", 1.35, 0.5)
	detail(f, function()
		for _, side in SIDES do
			drum(f, "Brass", v3(side * 1.48, 0.45, 0.1), X, 0.62, 0.16) -- portholes
			drum(f, "Glass2", v3(side * 1.5, 0.45, 0.1), X, 0.42, 0.18)
		end
	end)
	wings(p, {
		root = v3(1.0, -0.1, 0),
		span = 2.7,
		rootZ = Vector2.new(-1.5, 1.1),
		tipZ = Vector2.new(-1.4, 1.0),
		thick = 0.52,
		rise = 4,
		tipAt = 0.62,
		camber = 0.3,
		gun = 1.0,
		decal = 0.46,
		decalSize = 0.86,
	})
	local t = p.lists.tail
	ball(t, "Team", v3(4.6, 0.36, 1.4), at(0, 0.5, 3.6))
	for _, side in SIDES do
		ball(t, "Team", v3(0.38, 2.0, 1.75), at(side * 2.1, 0.72, 3.65))
		finStripes(p, t, v3(0.38, 2.0, 1.75), at(side * 2.1, 0.72, 3.65), 0.36)
	end
	ball(t, "Team", v3(0.9, 0.9, 1.2), at(0, 0.4, 3.9))
	local e = p.lists.engine
	drum(e, "Paint", v3(0, 0.1, -2.1), Z, 3.0, 0.9)
	detail(e, function()
		drum(e, "Brass", v3(0, 0.1, -1.6), Z, 3.1, 0.18)
	end)
	drum(e, "Team", v3(0, 0.1, -2.72), Z, 3.06, 0.4)
	drum(e, "Dark", v3(0, 0.1, -2.86), Z, 2.4, 0.18)
	for i = 0, 4 do -- chunky radial cylinders
		local a = i / 5 * math.pi * 2
		local dir = v3(math.sin(a), math.cos(a), 0)
		spare(e, function()
			rod(e, "Steel", v3(0, 0.1, -2.92) + dir * 0.4, v3(0, 0.1, -2.92) + dir * 1.12, 0.46)
		end)
	end
	spare(e, function()
		drum(e, "Brass", v3(0, 0.1, -2.98), Z, 0.9, 0.4)
	end)
	propeller(p, v3(0, 0.1, -3.4), 4.6, 3, Vector2.new(0.8, 0.8))
	local w = p.lists.wheels
	for _, side in SIDES do
		rod(w, "Trim", v3(side * 1.0, -0.9, -0.8), v3(side * 1.45, -1.95, -1.0), 0.3)
		wheel(w, side * 1.6, -2.0, -1.0, 1.5, 0.62)
	end
	spare(w, function()
		drum(w, "Rubber", v3(0, -0.85, 3.3), X, 0.62, 0.3)
	end)
	spare(w, function()
		rod(w, "Steel", v3(0, -0.3, 3.1), v3(0, -0.85, 3.3), 0.16)
	end)
	local c = p.lists.cockpit
	drum(c, "Dark", v3(0, 1.3, -0.85), Y, 1.5, 0.6)
	pilot(p, 0, 1.85, -0.75, 1.1)
	c.keep = true
	ball(c, "Glass", v3(1.7, 1.75, 2.0), at(0, 1.5, -0.8))
	c.keep = false
	detail(c, function()
		drum(c, "Team", v3(0, 1.5, -0.75), Z, 1.74, 0.12)
	end)
	p.marks.Tail = v3(0, 0.2, 4.3)
	p.marks.Special = v3(0, -1.5, -0.2)
	p.plate = Vector2.new(0.5, 0.95)
	p.dial = v3(0, 2.0, 1.55)
	return p
end

-- Loop: an open-cockpit biplane with struts, wires and a round rudder.
function BUILDERS.loop(team: number): Plane
	local p = new(team)
	local f = p.lists.fuselage
	hull(p, v3(1.75, 1.75, 7.2), v3(0, 0, 0.55), v3(0, 0, -1.7), 0.92, -1.3)
	detail(f, function()
		ball(f, "Trim", v3(1.1, 0.9, 2.6), at(0, 0.55, 1.9)) -- headrest fairing
	end)
	local low: Wing = {
		root = v3(0.5, -0.5, 0),
		span = 3.0,
		rootZ = Vector2.new(-0.75, 0.85),
		tipZ = Vector2.new(-0.75, 0.85),
		thick = 0.24,
		rise = 4,
		tipAt = 0.7,
		camber = 0,
		gun = nil,
	}
	local top: Wing = {
		root = v3(0.0, 1.75, 0),
		span = 3.75,
		rootZ = Vector2.new(-1.35, 0.35),
		tipZ = Vector2.new(-1.35, 0.35),
		thick = 0.24,
		rise = 2,
		tipAt = 0.72,
		camber = 0,
		gun = 1.2,
		decal = 0.44,
		decalSize = 1.25,
	}
	wings(p, low, "low")
	wings(p, top)
	for _, side in SIDES do
		local list = p.lists[if side < 0 then "wingL" else "wingR"]
		for _, z in { -0.5, 0.2 } do
			spare(list, function()
				rod(list, "Wood", v3(side * 2.75, -0.35, z + 0.3), v3(side * 2.75, 1.72, z - 0.25), 0.17)
			end)
		end
		detail(list, function()
			rod(list, "Wood", v3(side * 0.55, 0.5, -0.75), v3(side * 0.75, 1.68, -0.85), 0.15)
		end)
		detail(list, function()
			rod(list, "Steel", v3(side * 0.7, -0.35, 0), v3(side * 2.7, 1.7, -0.4), 0.06)
			rod(list, "Steel", v3(side * 2.7, -0.3, 0), v3(side * 0.8, 1.7, -0.4), 0.06)
		end)
	end
	local t = p.lists.tail
	ball(t, "Team", v3(3.3, 0.22, 1.35), at(0, 0.3, 3.5))
	drum(t, "Team", v3(0, 0.95, 3.65), X, 1.6, 0.2) -- round rudder
	finStripes(p, t, v3(0.16, 1.6, 1.6), at(0, 0.95, 3.65), 0.3)
	local e = p.lists.engine
	drum(e, "Paint", v3(0, 0, -1.75), Z, 1.85, 0.9)
	ball(e, "Team", v3(1.85, 1.85, 0.9), at(0, 0, -2.18))
	drum(e, "Dark", v3(0, 0, -2.5), Z, 1.3, 0.2)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local dir = v3(math.sin(a), math.cos(a), 0)
		detail(e, function()
			rod(e, "Brass", v3(0, 0, -2.05) + dir * 0.7, v3(0, 0, -2.05) + dir * 1.16, 0.36)
		end)
	end
	detail(e, function()
		drum(e, "Trim", v3(0, 0, -1.4), Z, 1.92, 0.16)
	end)
	propeller(p, v3(0, 0, -2.85), 4.0, 2, Vector2.new(0.62, 0.7))
	local w = p.lists.wheels
	for _, side in SIDES do
		rod(w, "Wood", v3(side * 0.45, -0.7, -1.1), v3(side * 1.15, -1.85, -0.9), 0.15)
		detail(w, function()
			rod(w, "Wood", v3(side * 0.45, -0.7, -0.1), v3(side * 1.15, -1.85, -0.9), 0.15)
		end)
		wheel(w, side * 1.3, -1.85, -0.9, 1.3, 0.26)
	end
	detail(w, function()
		rod(w, "Steel", v3(-1.3, -1.85, -0.9), v3(1.3, -1.85, -0.9), 0.14)
	end)
	detail(w, function()
		rod(w, "Wood", v3(0, -0.35, 3.2), v3(0, -0.8, 3.8), 0.16)
	end)
	local c = p.lists.cockpit
	drum(c, "Leather", v3(0, 0.72, 0.55), Y, 1.15, 0.42)
	drum(c, "Dark", v3(0, 0.76, 0.55), Y, 0.9, 0.42)
	pilot(p, 0, 1.22, 0.6, 1.0)
	p.seatBack = 0.4 -- big hair clears the top wing
	c.keep = true
	block(c, "Glass", v3(0.95, 0.6, 0.08), at(0, 1.1, -0.1) * CFrame.Angles(math.rad(25), 0, 0))
	c.keep = false
	spare(c, function()
		block(c, "Brass", v3(1.05, 0.1, 0.12), at(0, 0.84, -0.22))
	end)
	p.marks.Tail = v3(0, 0.1, 4.2)
	p.marks.Special = v3(0, -0.9, -0.2)
	p.plate = Vector2.new(0.3, 1.15)
	p.dial = v3(0, 1.36, 1.75)
	return p
end

-- Comet: a huge engine in front, the pilot far back, swept fin, six fat exhausts.
function BUILDERS.comet(team: number): Plane
	local p = new(team)
	local f = p.lists.fuselage
	hull(p, v3(1.85, 1.85, 7.4), v3(0, 0, 1.3), v3(0, -0.05, -2.9), 0.88, -0.5)
	ball(f, "Team", v3(0.9, 1.3, 3.8), at(0, 0.62, 2.9)) -- razor back
	wings(p, {
		root = v3(0.55, -0.4, 0),
		span = 3.45,
		rootZ = Vector2.new(-1.1, 1.25),
		tipZ = Vector2.new(0.35, 1.55),
		thick = 0.27,
		rise = 5,
		tipAt = 0.68,
		camber = 0.22,
		gun = 1.25,
		decal = 0.38,
		decalSize = 1.15,
	})
	local t = p.lists.tail
	tri(t, "Team", v3(0, 0.5, 4.75), v3(0, 0.5, 2.7), v3(0, 2.6, 4.75), 0.26) -- swept fin
	ball(t, "Team", v3(0.3, 2.5, 0.95), at(0, 1.45, 4.85))
	finStripes(p, t, v3(0.3, 2.5, 1.5), at(0, 1.45, 4.68), 0.25)
	for _, side in SIDES do
		tri(t, "Team", v3(side * 0.2, 0.25, 4.75), v3(side * 0.2, 0.25, 3.3), v3(side * 1.75, 0.35, 4.75), 0.2)
		ball(t, "Team", v3(2.0, 0.24, 0.7), at(side * 0.95, 0.3, 4.75))
	end
	local e = p.lists.engine
	drum(e, "Paint", v3(0, 0, -2.0), Z, 1.76, 3.0)
	ball(e, "Team", v3(1.76, 1.76, 2.4), at(0, 0, -3.45))
	spare(e, function()
		drum(e, "Trim", v3(0, 0, -3.55), Z, 1.82, 0.2)
	end)
	spare(e, function()
		drum(e, "Trim", v3(0, 0, -0.62), Z, 1.86, 0.2)
	end)
	spare(e, function()
		ball(e, "Dark", v3(0.8, 0.7, 2.2), at(0, -0.85, -2.3)) -- scoop
	end)
	for _, side in SIDES do
		for i = 0, 2 do
			detail(e, function()
				rod(e, "Brass", v3(side * 0.6, 0.32, -2.9 + i * 0.78), v3(side * 1.22, 0.46, -2.5 + i * 0.78), 0.36)
			end)
		end
	end
	propeller(p, v3(0, 0, -4.6), 4.3, 3, Vector2.new(0.95, 1.3))
	local w = p.lists.wheels
	for _, side in SIDES do
		rod(w, "Steel", v3(side * 1.25, -0.4, 0), v3(side * 1.45, -1.7, -0.45), 0.18)
		detail(w, function()
			block(w, "Trim", v3(0.1, 0.95, 0.6), at(side * 1.62, -1.05, -0.25) * CFrame.Angles(math.rad(-18), 0, 0))
		end)
		wheel(w, side * 1.4, -1.8, -0.5, 1.1, 0.34)
	end
	detail(w, function()
		drum(w, "Rubber", v3(0, -0.65, 4.3), X, 0.44, 0.2)
	end)
	detail(w, function()
		rod(w, "Steel", v3(0, -0.2, 4.1), v3(0, -0.65, 4.3), 0.14)
	end)
	local c = p.lists.cockpit
	drum(c, "Dark", v3(0, 0.75, 1.6), Y, 1.0, 0.5)
	pilot(p, 0, 1.2, 1.65, 0.85)
	c.keep = true
	ball(c, "Glass", v3(1.05, 1.35, 2.2), at(0, 0.95, 1.5))
	c.keep = false
	detail(c, function()
		drum(c, "Team", v3(0, 0.95, 1.95), Z, 1.24, 0.1)
	end)
	p.marks.Tail = v3(0, 0.1, 5.1)
	p.marks.Special = v3(0, -0.9, 0.4)
	p.plate = Vector2.new(0.1, 2.0)
	p.dial = v3(0, 1.72, 3.0)
	p.back = { size = v3(0.9, 1.3, 3.8), center = v3(0, 0.62, 2.9) }
	return p
end

-- Mallard: twin engines on a high wing, a boat nose, two big floats.
function BUILDERS.mallard(team: number): Plane
	local p = new(team)
	local f = p.lists.fuselage
	hull(p, v3(2.1, 2.1, 8.2), v3(0, 0, 0.7), v3(0, 0, -1.9), 0.82, -1.2)
	spare(f, function()
		ball(f, "Paint", v3(1.75, 1.3, 5.6), at(0, -0.55, -0.3)) -- hull
	end)
	detail(f, function()
		for _, side in SIDES do
			for i = 0, 1 do
				drum(f, "Brass", v3(side * (0.95 - i * 0.02), 0.22, 0.3 + i * 0.72), X, 0.46, 0.12)
			end
		end
	end)
	wings(p, {
		root = v3(0.0, 1.12, 0),
		span = 4.3,
		rootZ = Vector2.new(-1.05, 0.8),
		tipZ = Vector2.new(-0.95, 0.7),
		thick = 0.32,
		rise = 3,
		tipAt = 0.81,
		camber = 0.2,
		gun = 0.9,
		decal = 0.71,
		decalSize = 0.86,
	})
	local t = p.lists.tail
	ball(t, "Team", v3(0.5, 2.4, 1.6), at(0, 0.8, 4.0))
	ball(t, "Team", v3(3.9, 0.28, 1.25), at(0, 1.85, 4.15)) -- T tail
	spare(t, function()
		ball(t, "Team", v3(0.6, 0.6, 1.7), at(0, 1.85, 4.1))
	end)
	local flat = CFrame.Angles(0, 0, math.rad(-90))
	finStripes(p, t, v3(0.28, 3.9, 1.25), at(0, 1.85, 4.15) * flat, 0.55)
	finStripes(p, t, v3(0.28, 3.9, 1.25), at(0, 1.85, 4.15) * flat, -0.55)
	local e = p.lists.engine
	for _, side in SIDES do
		ball(e, "Team", v3(1.3, 1.3, 3.4), at(side * 1.95, 1.18, -0.6))
		spare(e, function()
			drum(e, "Trim", v3(side * 1.95, 1.18, -1.65), Z, 1.34, 0.6)
		end)
		spare(e, function()
			drum(e, "Dark", v3(side * 1.95, 1.18, -1.98), Z, 1.0, 0.14)
		end)
		detail(e, function()
			rod(e, "Brass", v3(side * 1.95, 0.6, -1.2), v3(side * 2.05, 0.55, -0.2), 0.24)
		end)
		propeller(p, v3(side * 1.95, 1.18, -2.3), 2.6, 3, Vector2.new(0.55, 0.7))
	end
	local w = p.lists.wheels
	for _, side in SIDES do -- floats
		ball(w, "Team", v3(1.1, 1.0, 6.2), at(side * 1.75, -1.75, -0.2))
		detail(w, function()
			ball(w, "Trim", v3(0.8, 0.4, 5.0), at(side * 1.75, -1.42, -0.1))
		end)
		detail(w, function()
			tri(w, "Team", v3(side * 1.75, -1.7, 2.7), v3(side * 1.75, -1.7, 2.0), v3(side * 1.75, -0.95, 2.7), 0.14)
		end)
		rod(w, "Steel", v3(side * 0.7, -0.3, -1.1), v3(side * 1.7, -1.5, -1.3), 0.17)
		spare(w, function()
			rod(w, "Steel", v3(side * 0.7, -0.3, 0.8), v3(side * 1.7, -1.5, 0.9), 0.17)
		end)
	end
	detail(w, function()
		rod(w, "Steel", v3(-1.75, -1.6, -0.9), v3(1.75, -1.6, -0.9), 0.14)
	end)
	local c = p.lists.cockpit
	drum(c, "Dark", v3(0, 0.72, -1.9), Y, 1.15, 0.5)
	pilot(p, 0, 1.08, -1.85, 0.85)
	c.keep = true
	ball(c, "Glass", v3(1.4, 1.35, 1.9), at(0, 0.82, -1.95))
	c.keep = false
	detail(c, function()
		drum(c, "Team", v3(0, 0.82, -1.75), Z, 1.42, 0.1)
	end)
	p.marks.Tail = v3(0, 0.1, 4.8)
	p.marks.Special = v3(0, -1.0, -0.6)
	p.plate = Vector2.new(0.25, 1.8)
	p.dial = v3(0, 1.55, 1.75)
	return p
end

Jets.add(BUILDERS, { new = new })
for id, labels in Jets.Labels do
	LABEL_OVERRIDES[id] = labels
end

-- Propellers and decals come from the look ----------------------------------------------------------

local function addPropellers(p: Plane, id: string)
	local list = p.lists.propeller
	for i, prop in p.props do
		local hub = if i == 1 then "Propeller" else "Propeller" .. i
		list.spin = hub
		list.bought = true
		Paints.propeller(list, id, hub, prop.at, prop.size, prop.blades, prop.spinner, #p.props > 1)
		list.keep, list.bought = true, nil
		-- the breath of a turning propeller: two thin discs, truly round, the smaller one inside, so that its rim is soft
		list.fine = true
		for k, name in { "Blur" .. i, "Blur" .. i .. "In" } do
			local blur = drum(list, "Blur", prop.at, Z, prop.size * (if k == 1 then 1 else 0.86), if k == 1 then 0.05 else 0.07, name)
			blur.detail = true
		end
		list.fine = false
		list.keep = false
	end
	list.spin = nil
end

-- What a well-flown plane wears. Never on the nose, tail or the inner half of the tips: those are the team's.
local function addMastery(p: Plane, rank: number, look: Types.Look)
	local fuselage = p.lists.fuselage
	local size, center = p.hull.size, p.hull.center
	fuselage.keep = true
	if rank >= 1 then
		if Paints.designOf(look.decal) == "stripe" then -- the sticker already runs down the back: go round instead
			band(p, "Mastery", p.plate.Y + 0.62, 0.16)
			fuselage.specs[#fuselage.specs].name = "MasteryStripe"
		else
			local on = p.back or p.hull
			local wide, tall = if p.back then 0.74 else 0.56, if p.back then 1.18 else 1.08 -- a narrow back needs a prouder stripe
			ball(fuselage, "Mastery", v3(on.size.X * wide, on.size.Y * tall, on.size.Z * 1.006), CFrame.new(on.center), "MasteryStripe")
		end
	end
	if rank >= 2 then -- one plate right through the body shows on both sides
		local y, z, long = p.plate.X, p.plate.Y, 0.78
		local fy = y / (size.Y / 2)
		local fz = math.max(math.abs(z - long / 2 - center.Z), math.abs(z + long / 2 - center.Z)) / (size.Z / 2)
		local wide = size.X * math.sqrt(math.max(1 - fy * fy - fz * fz, 0.1)) + 0.14
		block(fuselage, "Plate", v3(wide, 0.44, long), at(0, center.Y + y, z), "MasteryPlate")
		fuselage.group, fuselage.detail = "mastery", true
		block(fuselage, "PlateInk", v3(wide + 0.05, 0.1, long * 0.66), at(0, center.Y + y, z)) -- engraved line
		if rank >= 4 then
			for _, dz in SIDES do -- round ends
				drum(fuselage, "Plate", v3(0, center.Y + y, z + dz * long / 2), X, 0.44, wide - 0.02)
			end
		end
		fuselage.group, fuselage.detail = nil, false
	end
	fuselage.keep = false
	if rank >= 5 then
		for _, tip in p.tips do
			local list = p.lists[tip.piece]
			list.keep = true
			ball(list, "Gold", v3(tip.chord * 0.5, tip.thick * 0.95, tip.chord * 0.72), tip.cf, "MasteryTip" .. string.sub(tip.piece, -1))
			list.group, list.detail = "mastery", true
			for i = -1, 1 do -- three pearls across the tip
				local d = tip.thick * (if i == 0 then 0.62 else 0.46)
				ball(list, "Pearl", v3(d, d, d), tip.cf * at(0, tip.thick * (if i == 0 then 0.42 else 0.34), i * tip.chord * 0.2))
			end
			list.group, list.detail = nil, false
			list.keep = false
		end
	end
end

-- A small globe on a brass stand behind the pilot.
local function addDial(p: Plane)
	local list = p.lists.cockpit
	local face = CFrame.new(p.dial) * CFrame.Angles(0, 0, math.rad(-52)) -- leans far over: from above its lines are not rings
	list.keep, list.bought = true, true
	ball(list, "DecalA", v3(1.12, 1.12, 1.12), face, "ExplorerDial")
	for i = -1, 1 do -- circles of latitude
		local d = math.sqrt(0.56 ^ 2 - (i * 0.26) ^ 2) * 2
		drum(list, "Pearl", face * v3(0, i * 0.26, 0), face.YVector, d + 0.03, 0.05)
	end
	list.group, list.detail = "pattern", true
	for i, a in { v3(-0.5, 0.5, 0), v3(-0.9, 2.9, 0), v3(-0.35, -1.3, 0) } do -- land, seen from behind, from in front and from the side
		ball(
			list,
			"Map",
			if i == 2 then v3(0.36, 0.56, 0.12) else v3(0.54, 0.38, 0.12),
			CFrame.new(p.dial) * CFrame.Angles(0, a.Y, 0) * CFrame.Angles(a.X, 0, 0) * at(0, 0, 0.53)
		)
	end
	rod(list, "Gold", p.dial - v3(0, 0.5, 0), p.dial - v3(0, 1.05, 0), 0.24)
	list.group, list.detail = nil, false
	list.keep, list.bought = false, nil
end

-- Toy upgrades. Everything sits on the plane's own guns, wings, nose and tail, so it fits all six.
-- Finishing touches (group "toy") go first when a plane wears everything at once.
local function addToys(p: Plane, level: number)
	local function touch(list: List, fn: () -> ())
		list.detail, list.group = true, "toy"
		fn()
		list.detail, list.group = false, nil
	end
	local engine, tail, fuselage = p.lists.engine, p.lists.tail, p.lists.fuselage
	for _, side in SIDES do
		local list = p.lists[if side < 0 then "wingL" else "wingR"]
		local gun = p.marks[if side < 0 then "MuzzleL" else "MuzzleR"]
		list.keep = true
		if level >= 2 and gun then
			for i = #list.specs, 1, -1 do -- instead of the thin gun it came with
				if list.specs[i].slot == "Brass" then
					table.remove(list.specs, i)
				end
			end
			rod(list, "ToyGold", gun + v3(0, 0, 1.5), gun, 0.46, "ToyGun")
			rod(list, "ToyBright", gun + v3(0, 0, 0.1), gun - Z * 0.3, 0.74, "ToyGun")
			spare(list, function() -- the bore: without it the gun looks plugged, so it goes late
				drum(list, "Dark", gun - Z * 0.28, Z, 0.46, 0.08, "ToyGun")
			end)
		end
		if level >= 2 then
			local tip = p.marks[if side < 0 then "WingL" else "WingR"]
			local out = tip.X * 0.56
			local at0 = v3(out, (if gun then gun.Y else 0) + (tip.Y - (if gun then gun.Y else 0)) * 0.4 - 0.62, tip.Z * 0.6 + 0.1)
			rod(list, "ToyBright", at0 - Z * 0.8, at0 + Z * 0.8, 0.72, "ToyPod")
			ball(list, "ToyCork", v3(0.66, 0.66, 1.0), CFrame.new(at0 - Z * 0.85), "ToyPod")
			touch(list, function()
				drum(list, "ToyWood", at0 + Z * 0.8, Z, 0.96, 0.2, "ToyPod")
			end)
		end
		list.keep = false
	end
	if level >= 3 then
		engine.keep = true
		drum(engine, "ToyGold", v3(p.nose.center.X, p.nose.center.Y, p.nose.center.Z), Z, p.nose.radius * 2 + 0.26, 0.42, "ToyRing")
		engine.keep = false
	end
	if level >= 4 then
		fuselage.keep = true
		for _, list in { fuselage, p.lists.cockpit } do -- half hidden by the kazoos and the key: these may go if they must
			for _, spec in list.specs do
				if
					spec.name == "MasteryPlate"
					or spec.name == "MasteryStripe"
					or (list ~= fuselage and (spec.slot == "DecalA" or spec.slot == "DecalB"))
				then
					spec.detail, spec.group = true, "edge"
				end
			end
		end
		local h = p.hull
		local z = h.center.Z + h.size.Z * 0.2
		local x = h.size.X * 0.5 * 0.92 + 0.16
		for _, side in SIDES do
			local a = v3(h.center.X + side * x, h.center.Y - h.size.Y * 0.1, z)
			rod(fuselage, "ToyBright", a - Z, a + Z * 1.1, 0.54, "ToyKazoo")
			touch(fuselage, function()
				rod(fuselage, "ToyGold", a + Z * 0.9, a + Z * 1.35, 0.8, "ToyKazoo")
			end)
		end
		fuselage.keep = false
	end
	if level >= 5 then
		tail.keep = true
		local a = p.marks.Tail
		local s = 1.9
		tail.spin, tail.axis = "ToyKey", Z
		rod(tail, "ToyGold", a - Z * 0.4, a + Z * s * 0.55, 0.3, "ToyKey")
		for _, side in SIDES do
			drum(tail, "ToyGold", a + v3(side * s * 0.3, 0, s * 0.45), Y, s * 0.56, 0.24)
			touch(tail, function()
				drum(tail, "Dark", a + v3(side * s * 0.32, 0, s * 0.45), Y, s * 0.24, 0.28)
			end)
		end
		tail.spin, tail.axis = nil, nil
		tail.keep = false
	end
end

-- HATS ------------------------------------------------------------------------------------------------

-- How high `spec` reaches at (x, z), or nil when it is not there.
local function reach(spec: Spec, x: number, z: number): number?
	local cf, half = spec.cf, spec.size / 2
	local from, dir = cf:PointToObjectSpace(v3(x, 20, z)), cf:VectorToObjectSpace(v3(0, -1, 0))
	if spec.shape == "Ball" then
		local a, b = from / half, dir / half
		local k, m = b:Dot(b), a:Dot(b)
		local d = m * m - k * (a:Dot(a) - 1)
		return if d >= 0 then 20 + (m + math.sqrt(d)) / k else nil
	end
	local near: any, far: any = -1000, 1000 -- others as their box: near enough under a hat
	for _, axis in { X, Y, Z } do
		local o, v, h = from:Dot(axis), dir:Dot(axis), half:Dot(axis)
		if math.abs(v) > 1e-5 then
			local a, b = (-h - o) / v, (h - o) / v
			near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
		elseif math.abs(o) > h then
			return nil
		end
	end
	return if near <= far then 20 - near else nil
end

-- The top of whatever stands at (x, z), or nil.
local function topAt(p: Plane, x: number, z: number): number?
	local best = -1000
	for _, piece in PlaneModel.Order do
		for _, spec in p.lists[piece].specs do
			if spec.spin == nil then
				best = math.max(best, reach(spec, x, z) or -1000)
			end
		end
	end
	return if best > -1000 then best else nil
end

-- Each hat stands on the origin, its front towards -Z, about 1.1 wide and at most 1.5 tall. Three or four parts say what it is;
-- what `bits` adds goes when the plane wears too much.
local HATS: { [string]: (list: List, o: CFrame, bits: (fn: () -> ()) -> ()) -> () } = {
	teacup = function(list, o, bits)
		drum(list, "HatA", o * v3(0, 0.05, 0), o.YVector, 1.36, 0.1) -- saucer
		drum(list, "HatA", o * v3(0, 0.22, 0), o.YVector, 0.6, 0.26)
		drum(list, "HatA", o * v3(0, 0.56, 0), o.YVector, 0.94, 0.5)
		drum(list, "HatB", o * v3(0, 0.7, 0), o.YVector, 0.97, 0.12)
		drum(list, "HatTea", o * v3(0, 0.8, 0), o.YVector, 0.8, 0.06)
		bits(function()
			drum(list, "HatB", o * v3(0.54, 0.54, 0), o.ZVector, 0.46, 0.12) -- ear
		end)
	end,
	cone = function(list, o, _bits)
		block(list, "HatA", v3(1.16, 0.12, 1.16), o * at(0, 0.06, 0))
		drum(list, "HatA", o * v3(0, 0.3, 0), o.YVector, 0.8, 0.5)
		ball(list, "HatA", v3(0.81, 1.6, 0.81), o * at(0, 0.55, 0))
		drum(list, "HatB", o * v3(0, 0.46, 0), o.YVector, 0.84, 0.2)
		drum(list, "HatB", o * v3(0, 0.92, 0), o.YVector, 0.74, 0.16)
	end,
	sock = function(list, o, bits)
		drum(list, "HatB", o * v3(0, 0.14, 0), o.YVector, 1.04, 0.28) -- ribbed cuff
		rod(list, "HatA", o * v3(0, 0.2, 0), o * v3(0, 0.78, 0.1), 0.88)
		ball(list, "HatB", v3(0.92, 0.8, 0.86), o * at(0, 0.86, 0.16)) -- heel
		rod(list, "HatA", o * v3(0, 0.88, 0.2), o * v3(0, 0.62, 1.0), 0.7)
		ball(list, "HatB", v3(0.72, 0.66, 0.6), o * at(0, 0.58, 1.08)) -- toes
		bits(function()
			drum(list, "HatB", o * v3(0, 0.48, 0.05), o.YVector, 0.93, 0.12)
		end)
	end,
	egg = function(list, o, bits)
		ball(list, "HatA", v3(1.4, 0.2, 1.24), o * at(0, 0.08, 0))
		ball(list, "HatA", v3(0.86, 0.17, 0.8), o * at(-0.44, 0.06, 0.42))
		ball(list, "HatYolk", v3(0.68, 0.56, 0.68), o * at(0.06, 0.18, -0.04))
		bits(function()
			ball(list, "HatA", v3(0.7, 0.15, 0.9), o * at(0.5, 0.05, 0.3))
			ball(list, "HatA", v3(0.17, 0.08, 0.12), o * at(-0.06, 0.42, -0.16)) -- the shine
		end)
	end,
	chef = function(list, o, bits)
		drum(list, "HatB", o * v3(0, 0.26, 0), o.YVector, 0.82, 0.52)
		for i = 0, 2 do
			local turn = o * CFrame.Angles(0, i * math.pi * 2 / 3, 0)
			ball(list, "HatA", v3(0.8, 0.66, 0.8), turn * at(0, 0.76, -0.27))
		end
		bits(function()
			ball(list, "HatA", v3(0.76, 0.6, 0.76), o * at(0.02, 1.02, 0))
		end)
	end,
	duck = function(list, o, bits)
		ball(list, "HatA", v3(0.84, 0.62, 1.12), o * at(0, 0.29, 0.06))
		ball(list, "HatA", v3(0.62, 0.62, 0.62), o * at(0, 0.8, -0.24))
		ball(list, "HatB", v3(0.36, 0.13, 0.36), o * at(0, 0.74, -0.6))
		ball(list, "HatA", v3(0.4, 0.2, 0.46), o * at(0, 0.52, 0.6) * CFrame.Angles(math.rad(-34), 0, 0)) -- tail
		bits(function()
			ball(list, "Dark", v3(0.56, 0.1, 0.1), o * at(0, 0.9, -0.44)) -- both eyes in one
			ball(list, "HatA", v3(1.0, 0.34, 0.66), o * at(0, 0.36, 0.14)) -- wings
		end)
	end,
	wizard = function(list, o, bits)
		drum(list, "HatA", o * v3(0, 0.05, 0), o.YVector, 1.42, 0.1)
		drum(list, "HatA", o * v3(0, 0.26, 0), o.YVector, 0.8, 0.46)
		ball(list, "HatA", v3(0.81, 1.3, 0.81), o * at(0, 0.49, 0))
		drum(list, "HatB", o * v3(0, 0.16, 0), o.YVector, 0.88, 0.16)
		ball(list, "HatA", v3(0.42, 0.42, 0.86), o * at(0, 1.02, 0.24) * CFrame.Angles(math.rad(-28), 0, 0)) -- the bent tip
		bits(function()
			ball(list, "HatB", v3(0.28, 0.28, 0.28), o * at(0, 1.2, 0.62))
		end)
	end,
	general = function(list, o, bits) -- his cap: a low tower with battlements, a brim like a blade
		drum(list, "HatA", o * v3(0, 0.05, 0), o.YVector, 1.2, 0.14)
		drum(list, "HatA", o * v3(0, 0.26, 0), o.YVector, 1.1, 0.34)
		drum(list, "HatA", o * v3(0, 0.47, 0), o.YVector, 1.26, 0.12)
		for i = 0, 5 do
			local a = (i + 0.5) / 6 * 2 * math.pi
			block(list, "HatA", v3(0.38, 0.17, 0.18), o * at(math.sin(a) * 0.53, 0.6, -math.cos(a) * 0.53) * CFrame.Angles(0, -a, 0))
		end
		block(list, "Dark", v3(0.86, 0.07, 0.5), o * at(0, 0.0, -0.68) * CFrame.Angles(math.rad(-14), 0, 0))
		bits(function() -- his tower, on the side the chase camera sees too
			for _, side in SIDES do
				GeneralModel.rook(list, "HatRook", o * at(0, 0.29, side * 0.62), 0.34, 0.08)
			end
		end)
	end,
}

-- On top of the canopy, or on the nose when a real head fills the cockpit.
local function addHat(p: Plane, id: string?, rider: boolean?)
	local make = HATS[Paints.hatOf(id)]
	if not make then
		return
	end
	local s = p.seatSize
	local z = if rider then p.seat.Z - 1.9 * s else p.seat.Z
	local top = topAt(p, p.seat.X, z)
	while not (top and topAt(p, p.seat.X, z - 0.25)) and z < p.seat.Z do -- a short nose: closer to the windscreen
		z += 0.1
		top = topAt(p, p.seat.X, z)
	end
	if not top then
		return
	end
	local slope = (topAt(p, p.seat.X, z + 0.25) or top) - (topAt(p, p.seat.X, z - 0.25) or top)
	local tilt = math.clamp(math.atan(slope / 0.5), -0.35, 0.35)
	local list = p.lists.cockpit
	local first = #list.specs + 1
	list.keep, list.fine, list.bought = true, true, true
	make(list, CFrame.new(p.seat.X, top - 0.06, z) * CFrame.Angles(-tilt, 0, 0), function(fn)
		list.detail, list.group = true, "mastery"
		fn()
		list.detail, list.group = false, nil
	end)
	list.keep, list.fine, list.bought = false, nil, nil
	for i = first, #list.specs do
		list.specs[i].name = "Hat"
	end
end

local function levelOf(value: any): number
	return if type(value) == "number" and value == value then math.clamp(math.floor(value), 0, 5) else 0
end

local function rankOf(look: any): number
	local rank = look.mastery
	return if type(rank) == "number" and rank == rank then math.clamp(math.floor(rank), 0, 5) else 0
end

-- Slots that change colour with the look, by piece. Works for parts and uploaded meshes alike.
local function recolorFor(look: Types.Look, sculpted: boolean?): { [string]: string }
	local out: { [string]: string } = {}
	-- Gold stripes on golden map paper would drown the team colour, so an explorer keeps white ones.
	local explorer = Paints.designOf(look.decal) == "explorer"
	local gold = rankOf(look) >= 5 and not explorer
	for _, piece in { "wingL", "wingR" } do
		if explorer then
			out[piece .. ".Top"] = "Map"
			out[piece .. ".Paint"] = "Map"
			if sculpted then -- its wing is one mesh, "Team", tip and all
				out[piece .. ".Team"] = "Map"
			end
		end
		if sculpted and not explorer and Paints.whole(look) and Paints.paintOf(look).pattern == "twoTone" then
			out[piece .. ".Paint"] = "Trim" -- underneath
		end
		if gold then
			out[piece .. ".Stripe"] = "Gold"
			if look.team ~= 2 then
				out[piece .. ".StripeMid"] = "Gold"
			end
		end
	end
	return out
end

local FINEST = 230 -- parts with { fine = true, gear = true }: one or two planes on screen at most

-- Where the fire leaves the baked hull, when that is not where the parts have it
local BAKED_FLAMES: { [string]: Vector3 } = { manta = v3(0, 0.12, 1.9) }
-- Baked hulls that have these pieces in them already: no parts at all
local CLOSED: { [string]: { [string]: boolean } } = { manta = { cockpit = true, tail = true, propeller = true } }

-- The Manta's baked panes show nobody, and whoever flies it would like to be seen: a low smoked bubble on its back, and through
-- it the head of the peg pilot. It never opens.
local function bubble(p: Plane)
	local list = p.lists.cockpit
	table.clear(list.specs)
	local s, neck = 0.48, 0.84
	p.seat, p.seatSize = v3(0, neck, -0.95), s
	list.keep, list.group = true, "baked"
	list.fine = true
	ball(list, "Helmet", v3(0.52, 0.52, 0.56), at(0, neck + 0.26, -0.9))
	ball(list, "Goggles", v3(0.42, 0.2, 0.4), at(0, neck + 0.27, -1.02))
	ball(list, "Skin", v3(0.4, 0.3, 0.42), at(0, neck + 0.14, -0.98))
	list.fine = nil
	ball(list, "Bubble", v3(1.02, 1.36, 2.5), at(0, 0.78, -0.86))
	ball(list, "Frame", v3(0.05, 1.39, 2.53), at(0, 0.78, -0.86))
	list.keep, list.group = false, nil
end

local function specsFor(
	planeId: string,
	look: Types.Look,
	fine: boolean?,
	gear: boolean?,
	low: boolean?,
	baked: boolean?,
	smooth: boolean?, -- sculpted, one of the propeller planes or the saucer
	front: boolean? -- seen from before its nose: stickers the right way up for that
): ({ Spec }, Plane)
	local make = BUILDERS[planeId] or BUILDERS.sprout
	local p = make(look.team)
	local dome = look.rider == true and ROOMS[planeId] ~= nil and (baked or not CLOSED[planeId])
	if dome then
		closedCockpit(p, planeId)
	elseif look.rider then
		openCockpit(p)
	elseif baked and CLOSED[planeId] then
		bubble(p)
	end
	addHat(p, look.hat, look.rider and not dome) -- before the stripes and the dial, so it stands on the bare plane
	addPropellers(p, look.propeller)
	local fuselage, engine = p.lists.fuselage, p.lists.engine
	for _, list in p.lists do
		list.bought = true -- the pattern of the paint and the sticker on the nose
	end
	fuselage.keep, engine.keep = true, true
	fuselage.detail, fuselage.group = true, "pattern"
	local size, middle = p.hull.size, p.hull.center
	local shell: Paints.Hull = {
		size = v3(size.X * 1.06, size.Y * 1.06, size.Z * PAINTED),
		center = middle - Z * size.Z * (0.5 - PAINTED / 2),
	}
	if smooth and not p.plain then
		Paints.flushPattern(fuselage, look.paint, planeId, Paints.whole(look))
	elseif baked or smooth then -- the jets, and the saucer
		for _, piece in { "fuselage", "wingL", "wingR" } do
			local list = p.lists[piece]
			list.keep, list.detail, list.group = true, true, "pattern"
		end
		Paints.jetPattern(function(piece)
			return p.lists[piece]
		end, look.paint, planeId, Paints.designOf(look.decal) == "explorer")
		for _, piece in { "wingL", "wingR" } do
			local list = p.lists[piece]
			list.keep, list.detail, list.group = false, false, nil
		end
	elseif not p.plain then
		Paints.bodyPattern(fuselage, look.paint, p.nose, p.shell or shell, p.seam or middle.Z + SEAM * size.Z / 2)
	end
	fuselage.detail, fuselage.group = false, nil
	if (smooth or baked) and Paints.designOf(look.decal) == "stripe" and Paints.flushStripe(fuselage, planeId) then
		fuselage.keep = true -- it lies on the uploaded back
	elseif not ((smooth or baked) and Paints.flushNose(engine, look.decal, planeId)) then
		Paints.noseDecal(engine, fuselage, look.decal, p.nose, p.hull)
	end
	for _, list in p.lists do
		list.bought = nil
	end
	fuselage.keep, engine.keep = false, false
	local explorer = Paints.designOf(look.decal) == "explorer"
	if explorer then
		addDial(p)
		for _, piece in { "wingL", "wingR" } do -- the map on top needs the parts more than the underside does
			local specs = p.lists[piece].specs
			for i = #specs, 1, -1 do
				if specs[i].group == "under" then
					table.remove(specs, i)
				end
			end
		end
	end
	if Paints.livery(look.team) and not p.flames then
		fuselage.keep, fuselage.detail, fuselage.group = true, true, "lines"
		for _, f in { -0.36, 0.16, 0.5 } do
			band(p, "Line", p.hull.center.Z + f * p.hull.size.Z / 2, 0.05)
		end
		fuselage.keep, fuselage.detail, fuselage.group = false, false, nil
	end
	addMastery(p, rankOf(look), look)
	addToys(p, levelOf((look :: any).toys))
	local measured = if baked or smooth then (Surfaces.Planes :: any)[planeId] else nil
	for i, spot in p.spots do
		local list = p.lists[spot.piece]
		local shape = if measured then measured.spots[(i + 1) // 2] else nil
		local top, under = if shape then shape.top else Paints.flat(spot.lift), if shape then shape.under else FLAT
		if i % 2 == 1 then -- left before right
			top, under = Paints.mirrored(top), Paints.mirrored(under)
		end
		list.keep, list.bought = true, true
		list.detail, list.group = true, "below" -- the pattern under the wings goes before the one on the nose
		if not explorer and not baked then -- the map covers the wing paint
			Paints.pattern(list, look.paint, spot.under, spot.size, under)
			if smooth and Paints.whole(look) and Paints.designOf(look.decal) == "none" then
				Paints.pattern(list, look.paint, spot.cf, spot.size, top)
			end
		end
		list.detail, list.group = false, nil
		local first = #list.specs + 1
		Paints.decal(list, look.decal, spot.cf, spot.size, top, front)
		for i = first, #list.specs do
			local spec = list.specs[i]
			if not spec.detail then
				spec.detail, spec.group = true, "sticker"
			end
		end
		list.keep, list.bought = false, nil
	end
	local specs: { Spec } = {}
	local closed = if baked then CLOSED[planeId] else nil
	for _, piece in PlaneModel.Order do
		for _, spec in p.lists[piece].specs do
			if
				(spec.group ~= "fine" or fine)
				and (spec.group ~= "gear" or gear)
				and (spec.group ~= "baked" or baked or dome)
				and not (closed and closed[piece] and spec.name ~= "Hat" and spec.group ~= "baked")
			then
				table.insert(specs, spec)
			end
		end
	end
	-- what an uploaded mesh stands in for is no part of the bill
	local meshes = if smooth or baked then MeshKit.meshesFor(planeId) else {}
	local function covered(spec: Spec): boolean
		return meshes[spec.piece] ~= nil and not spec.keep and not (look.rider == true and spec.piece == "cockpit")
	end
	-- A busy look costs the plane its own small trim, never anything that was bought: hat, sticker, pattern and propeller stay
	-- (`bought`), and so do all the parts that are not trim. So a plane that wears everything may weigh more than the budget:
	-- MostParts at the very most.
	local budget = if fine or gear then FINEST elseif low and p.flames then PlaneModel.MaxParts - 11 else PlaneModel.MaxParts
	if Paints.livery(look.team) and not low then
		budget += 8 -- its panel lines: only the few planes of a mission wear them
	end
	for _, spec in specs do
		budget += if covered(spec) then 1 else 0
	end
	for _, pass in { "bits", "toy", "mastery", "spare", "seam", "under", "edge", "lines", "late" } do
		local i = 1
		while #specs > budget and i <= #specs do
			local spec = specs[i]
			if
				(spec.detail or pass == "under" or pass == "seam")
				and not spec.bought
				and spec.slot ~= "Blur"
				and (spec.group or "bits") == pass
				and not covered(spec)
			then
				table.remove(specs, i)
			else
				i += 1
			end
		end
	end
	return specs, p
end

local function fullLook(look: any): Types.Look
	local l = look or {}
	local full: any = {
		paint = l.paint or "",
		decal = l.decal or "",
		trail = l.trail or "",
		burst = l.burst or "",
		propeller = l.propeller or "",
		team = l.team or 0,
		mastery = rankOf(l),
		toys = levelOf(l.toys),
		rider = l.rider == true,
		hat = if type(l.hat) == "string" then l.hat else nil,
	}
	return full
end

-- fine: panel lines, stencil numbers, vents (jets only), for the shop, the menu and your own plane. gear: wheels down, for a
-- plane that stands. Together up to about 200 parts: never for everybody in a fight.
-- show: this plane is looked at from close by (menu, shop, end screen, films): the finest uploaded meshes, "<id>Menu".
-- front: seen from before the nose, so stickers are the right way up for that; `show` planes are, unless this is false.
export type BuildOptions = { detail: boolean?, scale: number?, fine: boolean?, gear: boolean?, show: boolean?, front: boolean? }

-- The uploaded jets are baked: one hull with worn metal, panel lines and numbers in its pictures. Whole or not at all, or the
-- hull would sit inside the parts. Your paint is the colour of the hull under all that wear, its pattern lies flush on it (Paints.jetPattern).
local function bakedSet(planeId: string, show: boolean): string?
	if planeId == "saucer" then
		return nil -- sculpted like the propeller planes
	end
	for _, set in if show then { planeId .. "Menu", planeId } else { planeId } do
		if MeshKit.whole(set) and Jets.Labels[planeId] then
			return set
		end
	end
	return nil
end

-- A toy plane with its uploaded, sculpted meshes (tools/blender/smooth/planes.py): the same measures as the parts, so all that is
-- added to a plane fits both. The colours of the player show through its pictures. Whole or not at all.
local function sculpted(planeId: string): boolean
	return (Jets.Labels[planeId] == nil or planeId == "saucer") and MeshKit.whole(planeId)
end

-- What the pictures of a sculpted plane show already
local function bare(specs: { Spec }): { Spec }
	local out: { Spec } = {}
	for _, spec in specs do
		if spec.group ~= "lines" then
			table.insert(out, spec)
		end
	end
	return out
end

function PlaneModel.build(planeId: string, look: Types.Look?, options: BuildOptions?): Model
	local full = fullLook(look)
	local opt: BuildOptions = options or {}
	local scale = opt.scale or 1
	local baked = bakedSet(planeId, opt.show == true and opt.detail ~= false)
	local smooth = sculpted(planeId)
	local front = if opt.front == nil then opt.show == true else opt.front
	local specs, p = specsFor(planeId, full, opt.fine, opt.gear, opt.detail == false, baked ~= nil, smooth, front)
	if smooth then
		specs = bare(specs)
	end
	local recolor = recolorFor(full, smooth)
	local finishes = Paints.finishes(planeId, full)
	if baked then
		if Paints.livery(full.team) then
			-- the stripes that carried the accent are not on the baked hull: its panels do, or a squad jet is all grey
			if not Paints.whole(full) then
				finishes.Team = finishes.Stripe
			end
		end
		if Paints.paintOf(full).id ~= Kits.Defaults.Paint then
			for _, piece in { "fuselage", "wingL", "wingR", "engine" } do
				recolor[piece .. ".Stealth"] = "Paint"
			end
		end
		local flames = BAKED_FLAMES[planeId]
		for _, flame in if flames then p.flames or {} else {} do
			flame.from = v3(flame.from.X, flames.Y, flames.Z)
		end
	end
	local model = MeshKit.build(planeId, specs, finishes, {
		detail = opt.detail,
		scale = scale,
		meshes = baked or if smooth then planeId else nil,
		parts = if full.rider and not (baked and CLOSED[planeId]) then { cockpit = true } else nil, -- an uploaded cockpit has the peg pilot in it
		bare = if opt.gear then nil else { ["wheels.Rubber"] = baked ~= nil }, -- wheels up
		recolor = recolor,
	})
	local barrels = model:FindFirstChild("engine_Gun")
	if barrels then -- the Grizzly's gun from a mesh turns like the one from parts
		barrels.Name = "GunSpin";
		((model.PrimaryPart :: BasePart):FindFirstChild("engine_Gun") :: Instance).Name = "GunSpin"
	end
	local keyJoint = (model.PrimaryPart :: BasePart):FindFirstChild("ToyKey")
	if keyJoint then -- not a propeller: it winds at its own slow pace
		keyJoint:SetAttribute("Spin", nil)
	end
	local root = model.PrimaryPart :: BasePart
	for name, flame in p.flames or {} do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part:SetAttribute("From", flame.from * scale)
			part:SetAttribute("Dir", flame.dir)
			part:SetAttribute("Full", flame.size * scale)
		end
	end
	for name, hinge in p.hinges do -- doors turn about their edge, not their middle
		local part, joint = model:FindFirstChild(name), root:FindFirstChild(name)
		if part and part:IsA("BasePart") and joint and joint:IsA("Motor6D") then
			local pivot = CFrame.new(hinge.at * scale)
			joint.C1 = part.CFrame:Inverse() * pivot
			joint.C0 = pivot
			joint:SetAttribute("Spin", nil)
			joint:SetAttribute("Hinge", hinge.axis * hinge.range)
		end
	end
	local gun = root:FindFirstChild("GunSpin")
	if gun then -- turns with the trigger, not with the fans
		gun:SetAttribute("Spin", nil)
	end
	if p.flames then
		model:SetAttribute("Jet", true)
		PlaneModel.thrust(model, 0.45)
		for name in p.flames do -- parts lie where their joints say, also before physics has seen them
			local part, joint = model:FindFirstChild(name), root:FindFirstChild(name)
			if part and part:IsA("BasePart") and joint and joint:IsA("JointInstance") then
				part.CFrame = joint.C0
			end
		end
	end
	local rank = rankOf(full)
	model:SetAttribute("Mastery", rank)
	model:SetAttribute("Toys", (full :: any).toys)
	model:SetAttribute("TrailTint", Paints.trailTint(rank))
	model:SetAttribute("PlaneId", planeId)
	model:SetAttribute("Team", full.team)
	model:SetAttribute("SeatSize", p.seatSize * scale)
	model:SetAttribute("SeatClosed", if full.rider and ROOMS[planeId] and (baked or not CLOSED[planeId]) then true else nil) -- glass over it
	p.marks.Seat = p.seat
	local body = model.PrimaryPart :: BasePart
	for name, position in p.marks do
		local mark = Instance.new("Attachment")
		mark.Name = name
		mark.CFrame = CFrame.new(position * scale)
		mark.Parent = body
	end
	return model
end

-- A hat alone, for its shop picture; nil for "no hat".
function PlaneModel.hat(id: string, scale: number?): Model?
	local make = HATS[Paints.hatOf(id)]
	if not make then
		return nil
	end
	local list = MeshKit.list("hat")
	list.fine = true
	make(list, CFrame.new(), function(fn)
		fn()
	end)
	return MeshKit.build("Hat", list.specs, Paints.finishes("sprout", fullLook({ hat = id })), { scale = scale or 1 })
end

PlaneModel.place = MeshKit.place

-- `fast` shows the soft blur disc instead of leaving sharp blades to strobe.
function PlaneModel.spin(model: Model, angle: number, fast: boolean?, clear: number?)
	MeshKit.spin(model, angle)
	PlaneModel.blur(model, fast == true, clear)
	PlaneModel.wind(model, os.clock() * 3)
end

-- How long the fire behind a jet is: 0 = parked, 0.5 = cruising, 1 = boost. Does nothing on planes with propellers.
function PlaneModel.thrust(model: Model, power: number, flicker: number?)
	local root = model.PrimaryPart
	if not root or not model:GetAttribute("Jet") then
		return
	end
	local k = math.clamp(power, 0, 1.2)
	for i = 1, 2 do
		for _, name in { "Flame" .. i, "FlameCore" .. i } do
			local part, joint = model:FindFirstChild(name), root:FindFirstChild(name)
			if part and part:IsA("BasePart") and joint and joint:IsA("JointInstance") then
				local full, from, dir =
					part:GetAttribute("Full") :: Vector3, part:GetAttribute("From") :: Vector3, part:GetAttribute("Dir") :: Vector3
				local along = Vector3.new(math.abs(dir.X), math.abs(dir.Y), math.abs(dir.Z))
				local long = full:Dot(along) * (0.14 + 0.86 * k) * (1 + (flicker or 0) * 0.12)
				local wide = 0.72 + 0.28 * k
				part.Size = (full - along * full:Dot(along)) * wide + along * long
				joint.C0 = CFrame.new(from + dir * long * 0.34) -- a third of it is up the pipe
			end
		end
	end
end

-- Everything on a jet that moves, in one call a frame (cheap; nothing happens on a propeller plane): `power` as in
-- thrust, `clock` in seconds, `firing` turns the Grizzly's gun, `doors` 0..1 opens the Manta's bomb bay.
function PlaneModel.animate(model: Model, clock: number, power: number, firing: boolean?, doors: number?)
	local root = model.PrimaryPart
	if not root or not model:GetAttribute("Jet") then
		return
	end
	PlaneModel.thrust(model, power, math.sin(clock * 47) * 0.6 + math.sin(clock * 83) * 0.4)
	MeshKit.spin(model, clock * (if model:GetAttribute("PlaneId") == "saucer" then 1.6 + power * 2 else 9))
	local gun = root:FindFirstChild("GunSpin")
	if gun and gun:IsA("Motor6D") and firing then
		gun.C0 = CFrame.new(gun.C0.Position) * CFrame.Angles(0, 0, clock * 21)
	end
	PlaneModel.doors(model, doors or 0)
end

function PlaneModel.doors(model: Model, open: number)
	local root = model.PrimaryPart
	for _, name in { "DoorL", "DoorR" } do
		local joint = root and root:FindFirstChild(name)
		local hinge = joint and joint:GetAttribute("Hinge")
		if joint and joint:IsA("Motor6D") and typeof(hinge) == "Vector3" then
			joint.C0 = CFrame.new(joint.C0.Position) * CFrame.fromAxisAngle(hinge.Unit, hinge.Magnitude * math.clamp(open, 0, 1))
		end
	end
end

-- Turns the wind-up key of POWER 5; does nothing on other planes.
function PlaneModel.wind(model: Model, angle: number)
	local root = model.PrimaryPart
	local joint = root and root:FindFirstChild("ToyKey")
	if joint and joint:IsA("Motor6D") then
		joint.C0 = CFrame.new(joint.C0.Position) * CFrame.Angles(0, 0, angle)
	end
end

local BLURS = { "Blur1", "Blur1In", "Blur2", "Blur2In" }
function PlaneModel.blur(model: Model, fast: boolean, clear: number?) -- clear: of each of its two discs
	local shown = if fast then clear or 0.91 else 1
	for _, name in BLURS do
		local blur = model:FindFirstChild(name)
		if blur and blur:IsA("BasePart") and blur.Transparency ~= shown then
			blur.Transparency = shown
		end
	end
end

-- Where stickers and patterns lie, for tools/blender/smooth/surface.py, which measures the uploaded shapes there.
function PlaneModel.places(planeId: string): any
	local _, p = specsFor(planeId, fullLook(nil))
	return { spots = p.spots, nose = p.nose, hull = p.hull, shell = p.shell, seam = p.seam, plain = p.plain == true }
end

function PlaneModel.pieces(planeId: string): { Types.PieceInfo }
	local specs = specsFor(planeId, fullLook(nil))
	local out: { Types.PieceInfo } = {}
	local override = LABEL_OVERRIDES[planeId]
	for _, piece in PlaneModel.Order do
		local parts: { string } = {}
		local n = 0
		for _, spec in specs do
			if spec.piece == piece then
				n += 1
				table.insert(parts, spec.name or (piece .. n))
			end
		end
		table.insert(out, { name = piece, label = (override and override[piece]) or LABELS[piece], parts = parts })
	end
	return out
end

-- Every piece as its own Model whose PrimaryPart sits at the piece's centre (plane space, plane at the origin).
-- Move them with PlaneModel.place(piece, planeCFrame * offset); start from piece.PrimaryPart.CFrame.
function PlaneModel.split(planeId: string, look: Types.Look?, options: BuildOptions?): { [string]: Model }
	local full = fullLook(look)
	local opt: BuildOptions = options or {}
	local scale = opt.scale or 1
	local smooth = sculpted(planeId)
	local specs = specsFor(planeId, full, nil, nil, nil, nil, smooth)
	local finishes = Paints.finishes(planeId, full)
	if smooth then
		specs = bare(specs)
	end
	local out: { [string]: Model } = {}
	for _, piece in PlaneModel.Order do
		local mine, center = PlaneModel.pieceSpecs(specs, piece)
		local others: { [string]: boolean } = { cockpit = full.rider == true }
		for _, other in PlaneModel.Order do
			others[other] = others[other] or other ~= piece
		end
		local model = MeshKit.build(piece, mine, finishes, {
			detail = opt.detail,
			scale = scale,
			root = "Root",
			recolor = recolorFor(full, smooth),
			meshes = if smooth then planeId else nil,
			parts = others,
		})
		model:SetAttribute("Piece", piece)
		local offset = CFrame.new(center * scale)
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				d.CFrame = offset * d.CFrame
			end
		end
		out[piece] = model
	end
	return out
end

PlaneModel.pieceSpecs = MeshKit.pieceSpecs

-- The kit frame -------------------------------------------------------------------------------------

type Cell = { piece: string, x: number, y: number, w: number, h: number, turn: CFrame }

-- The frame lies in the XY plane and is seen from -Z.
-- Wings and fuselage show their best side; every cell is a window in the frame.
local TOP = CFrame.fromMatrix(Vector3.zero, v3(-1, 0, 0), v3(0, 0, -1), v3(0, -1, 0)) -- plan view, nose up
local SIDE = CFrame.fromMatrix(Vector3.zero, v3(0, 0, -1), v3(0, 1, 0), v3(1, 0, 0)) -- profile
local FRONT = CFrame.new()
local CELLS: { Cell } = {
	{ piece = "wingL", x = 4.6, y = 2.35, w = 4.4, h = 3.3, turn = TOP },
	{ piece = "wingR", x = -4.6, y = 2.35, w = 4.4, h = 3.3, turn = TOP },
	{ piece = "tail", x = 0, y = 2.35, w = 4.0, h = 3.3, turn = TOP },
	{ piece = "fuselage", x = 2.45, y = -1.05, w = 8.6, h = 2.7, turn = SIDE },
	{ piece = "cockpit", x = -4.6, y = -1.05, w = 4.4, h = 2.7, turn = SIDE },
	{ piece = "engine", x = 4.6, y = -4.1, w = 4.4, h = 2.8, turn = FRONT },
	{ piece = "propeller", x = 0, y = -4.1, w = 4.0, h = 2.8, turn = FRONT },
	{ piece = "wheels", x = -4.6, y = -4.1, w = 4.4, h = 2.8, turn = FRONT },
}

local function isBuilt(built: any, piece: string): boolean
	if type(built) == "number" then
		local i = table.find(PlaneModel.Order, piece)
		return i ~= nil and i <= built
	elseif type(built) == "table" then
		return built[piece] == true or table.find(built, piece) ~= nil
	end
	return false
end

-- `built`: how many pieces are built (in PlaneModel.Order), or a set/list of piece names.
-- Children: Model per piece still on the frame (attribute "Piece"), and frame parts (attribute "Frame").
function PlaneModel.sprue(planeId: string, built: any, look: Types.Look?): Model
	local full = fullLook(look)
	local specs, p = specsFor(planeId, full)
	local finishes = Paints.finishes(planeId, full)
	local plastic: MeshKit.Finish = { color = MeshKit.shade(finishes.Paint.color, 0.86), reflect = 0.08 }

	local frame = MeshKit.list("frame")
	local W, H, D = 7.1, 5.75, 0.42
	local corners = { v3(-W, H - 1.35, 0), v3(W, H - 1.35, 0), v3(W, -H, 0), v3(-W, -H, 0) }
	for i, a in corners do
		local b = corners[i % 4 + 1]
		rod(frame, "Frame", a, b, D)
		ball(frame, "Frame", v3(D, D, D), CFrame.new(a))
	end
	-- runners between the windows
	rod(frame, "Frame", v3(-W, 0.5, 0), v3(W, 0.5, 0), 0.32)
	rod(frame, "Frame", v3(-W, -2.6, 0), v3(W, -2.6, 0), 0.32)
	rod(frame, "Frame", v3(-2.2, 0.5, 0), v3(-2.2, H - 1.35, 0), 0.32)
	rod(frame, "Frame", v3(2.2, 0.5, 0), v3(2.2, H - 1.35, 0), 0.32)
	rod(frame, "Frame", v3(-2.2, 0.5, 0), v3(-2.2, -H, 0), 0.32)
	rod(frame, "Frame", v3(2.2, -2.6, 0), v3(2.2, -H, 0), 0.32)
	-- name tab
	block(frame, "Frame", v3(4.4, 0.8, 0.3), CFrame.new(0, -H - 0.35, 0))
	block(frame, "Trim", v3(3.9, 0.5, 0.36), CFrame.new(0, -H - 0.35, 0))

	local pieces: { { cell: Cell, specs: { Spec }, scale: number, turn: CFrame } } = {}
	for _, cell in CELLS do
		local mine, _, box = PlaneModel.pieceSpecs(specs, cell.piece)
		local turn = cell.turn
		if cell.piece == "propeller" and p.props[2] == nil then
			turn = CFrame.Angles(0, 0, math.pi / 2) -- blades lie along the window
		end
		local seen = turn:VectorToWorldSpace(box)
		local k = math.min((cell.w - 0.7) / math.abs(seen.X), (cell.h - 0.5) / math.abs(seen.Y), 1.15)
		-- little gates that hold the piece; they stay behind when it is snapped off
		local half = math.abs(seen.Y) * k / 2
		local top, bottom = cell.y + cell.h / 2 + 0.12, cell.y - cell.h / 2 - 0.12
		local there = not isBuilt(built, cell.piece)
		for _, dx in { -0.18 * cell.w, 0.18 * cell.w } do
			local reach = if there then math.max(top - (cell.y + half * 0.55), 0.4) else 0.45
			rod(frame, "Frame", v3(cell.x + dx, top, 0), v3(cell.x + dx, top - reach, 0), 0.16)
			rod(frame, "Frame", v3(cell.x + dx, bottom, 0), v3(cell.x + dx, bottom + reach, 0), 0.16)
		end
		if there then
			table.insert(pieces, { cell = cell, specs = mine, scale = k, turn = turn })
		end
	end
	local frameFinishes: MeshKit.Finishes = { Frame = plastic, Trim = finishes.Trim }
	local model = MeshKit.build(planeId .. "Kit", frame.specs, frameFinishes, { root = "Root" })
	local root = model.PrimaryPart :: BasePart
	for _, entry in pieces do
		local sub =
			MeshKit.build(entry.cell.piece, entry.specs, finishes, { scale = entry.scale, root = "Root", recolor = recolorFor(full) })
		sub:SetAttribute("Piece", entry.cell.piece)
		local where = CFrame.new(entry.cell.x, entry.cell.y, 0) * entry.turn
		for _, d in sub:GetChildren() do
			if d:IsA("BasePart") then
				d.CFrame = where * d.CFrame
			end
		end
		-- the piece rides on the frame
		local subRoot = sub.PrimaryPart :: BasePart
		subRoot.Anchored = false
		local weld = Instance.new("Weld")
		weld.Name = "Gate"
		weld.Part0 = root
		weld.Part1 = subRoot
		weld.C0 = where
		weld.Parent = subRoot
		sub.Parent = model
	end
	return model
end

return PlaneModel
