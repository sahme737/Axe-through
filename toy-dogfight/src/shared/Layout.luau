--!strict
-- Every position in the house. Pure data: rooms, openings, launch shelves, light switches, pickups,
-- the train track, flight waypoints, room events and menu cameras. Floor y = 0, ceiling y = 120, 40 studs = 1 m.
-- HouseBuilder builds the walls and the railway from this file; tests/house.luau proves every point is clear.
local Types = require(script.Parent.Types)

-- A hole in a wall. `size` is the clear hole; its thin axis (X here) crosses the wall.
export type Opening = { id: string, rooms: { string }, position: Vector3, size: Vector3 }
-- A changing thing. `min`/`max` is the zone it acts in, `push` its direction.
export type RoomEvent = {
	room: string,
	kind: "steam" | "fan" | "door",
	position: Vector3, -- where it comes from (kettle spout, fan hub, front door)
	radius: number,
	min: Vector3,
	max: Vector3,
	push: Vector3,
}
export type View = { room: string, cf: CFrame, fov: number }

local v3 = Vector3.new
-- Same as CFrame.lookAt; written out because the headless test runtime gets lookAt wrong.
local function face(from: Vector3, toward: Vector3): CFrame
	local forward = toward.Unit
	local right = forward:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(from, right, right:Cross(forward), -forward)
end

local Layout = {}

Layout.Bounds = { min = v3(-344, 0, -150), max = v3(384, 120, 150) }

Layout.Rooms = {
	{ id = "Kitchen", name = "Kitchen", min = v3(-344, 0, -100), max = v3(-64, 120, 100), home = 1 },
	{ id = "Hallway", name = "Hallway", min = v3(-60, 0, -150), max = v3(60, 120, 150), home = 0 },
	{ id = "Living", name = "Living Room", min = v3(64, 0, -120), max = v3(384, 120, 120), home = 2 },
} :: { Types.Room }

-- The duct runs from wall to wall above the hallway, with a missing panel underneath in the middle.
Layout.Duct = { min = v3(-60, 95, -60), max = v3(60, 117, -38), dropMin = v3(-13, 94, -60), dropMax = v3(13, 95, -38) }

Layout.Openings = {
	{ id = "KitchenDoor", rooms = { "Kitchen", "Hallway" }, position = v3(-62, 43, 34), size = v3(4, 86, 40) },
	{ id = "Hatch", rooms = { "Kitchen", "Hallway" }, position = v3(-62, 61, -50), size = v3(4, 30, 40) },
	{ id = "DuctKitchen", rooms = { "Kitchen", "Hallway" }, position = v3(-62, 106, -49), size = v3(4, 22, 22) },
	{ id = "Arch", rooms = { "Hallway", "Living" }, position = v3(62, 46, 0), size = v3(4, 92, 68) },
	{ id = "Gallery", rooms = { "Hallway", "Living" }, position = v3(62, 76, -93), size = v3(4, 32, 36) },
	{ id = "DuctLiving", rooms = { "Hallway", "Living" }, position = v3(62, 106, -49), size = v3(4, 22, 22) },
} :: { Opening }

-- Launch points ---------------------------------------------------------------------------------
-- The plane starts here, already moving along LookVector. 80 studs ahead are clear for radius 6.
Layout.Shelves = {
	{ room = "Kitchen", cf = face(v3(-306, 106, -90), v3(0.25, 0, 1)) }, -- on top of the wall cabinets
	{ room = "Kitchen", cf = face(v3(-122, 106, -90), v3(-0.15, 0, 1)) },
	{ room = "Kitchen", cf = face(v3(-122, 47, -82), v3(0, 0, 1)) }, -- the long counter
	{ room = "Kitchen", cf = face(v3(-326, 48, -48), v3(1, 0.05, 0.1)) }, -- beside the range
	{ room = "Kitchen", cf = face(v3(-326, 48, 36), v3(1, 0.05, 0.05)) },
	{ room = "Kitchen", cf = face(v3(-76, 101, 77), v3(-1, 0, -0.15)) }, -- on the dresser
	{ room = "Kitchen", cf = face(v3(-150, 50, 86), v3(0, 0.08, -1)) }, -- window sill
	{ room = "Kitchen", cf = face(v3(-262, 50, 86), v3(0.3, 0.24, -1)) },

	{ room = "Hallway", cf = face(v3(48, 44, -93), v3(-0.1, 0, 1)) }, -- telephone table
	{ room = "Hallway", cf = face(v3(47, 86, -133), v3(-0.2, 0, 1)) }, -- on the grandfather clock
	{ room = "Hallway", cf = face(v3(-49, 86, -128), v3(0, 0, 1)) }, -- hat shelf
	{ room = "Hallway", cf = face(v3(0, 83, -138), v3(0, 0, 1)) }, -- over the front door
	{ room = "Hallway", cf = face(v3(0, 82, 138), v3(0, 0, -1)) }, -- stair landing
	{ room = "Hallway", cf = face(v3(-43, 72, 136), v3(0.1, 0.05, -1)) },
	{ room = "Hallway", cf = face(v3(22, 94, 138), v3(0, -0.05, -1)) },
	{ room = "Hallway", cf = face(v3(-22, 94, 138), v3(0.1, -0.05, -1)) },

	{ room = "Living", cf = face(v3(125, 112, -110), v3(0, -0.05, 1)) }, -- tall bookcases
	{ room = "Living", cf = face(v3(312, 112, -110), v3(-0.05, -0.05, 1)) },
	{ room = "Living", cf = face(v3(331, 58, -30), v3(-1, 0, -0.05)) }, -- mantelpiece
	{ room = "Living", cf = face(v3(331, 58, 30), v3(-1, 0.12, 0.05)) },
	{ room = "Living", cf = face(v3(78, 58, -56), v3(1, 0, 0)) }, -- piano
	{ room = "Living", cf = face(v3(224, 78, -91), v3(0, 0, 1)) }, -- on the television
	{ room = "Living", cf = face(v3(74, 62, 92), v3(1, 0, -0.1)) }, -- gramophone sideboard
} :: { Types.Shelf }

-- The light rings are gone (docs/MISSIONS.md 12). Kept empty until nothing reads it any more.
Layout.Switches = {} :: { Types.Switch }

-- Missions (docs/MISSIONS.md 8 and 11) ---------------------------------------------------------------------
-- Each home's fort: `cf` is the middle of its box, `half` the box in cf's own axes, front = LookVector. The box
-- stands in workspace.House as an invisible solid part named "Fort_<room>"; clients draw the ToyModel inside it.
Layout.Bases = {
	{
		room = "Kitchen", -- on the table, inside the rails, facing the windows
		cf = face(v3(-205, 43, 14), v3(0, 0, 1)),
		half = v3(17, 13, 12),
		plan = v3(-205, 72, 14),
		toaster = v3(-106, 46, -87), -- on the counter by the hatch
	},
	{
		room = "Living", -- on the sofa, facing the room
		cf = face(v3(224, 44.4, 27), v3(0, 0, -1)),
		half = v3(17, 13, 12),
		plan = v3(224, 74, 27),
		toaster = v3(73, 58, -85), -- on the piano by the gallery
	},
} :: { Types.BaseSpot }

-- `n` is filled in by TargetRules. Ids are unique in the whole house and safe as attribute names.
local function target(
	group: "toy" | "smash",
	room: string,
	name: string,
	kind: string,
	radius: number,
	at: Vector3,
	to: Vector3?
): Types.Target
	return { n = 0, id = room .. "_" .. name, group = group, kind = kind, room = room, position = at, to = to, radius = radius }
end
local function toy(room: string, name: string, kind: string, radius: number, at: Vector3, to: Vector3?): Types.Target
	return target("toy", room, name, kind, radius, at, to)
end
-- Radii as in Config.Missions.Toys
Layout.Toys = {
	toy("Kitchen", "gun1", "gun", 6, v3(-150, 37, 7)), -- on the table
	toy("Kitchen", "gun2", "gun", 6, v3(-172, 46, -86)), -- on the counter
	toy("Kitchen", "tank1", "tank", 7, v3(-285, 8, -47), v3(-110, 8, -47)),
	toy("Kitchen", "tank2", "tank", 7, v3(-290, 8, 80), v3(-170, 8, 80)),
	toy("Living", "gun1", "gun", 6, v3(242, 24, -22)), -- on the coffee table
	toy("Living", "gun2", "gun", 6, v3(330, 54, 0)), -- on the mantel
	toy("Living", "tank1", "tank", 7, v3(112, 8, -52), v3(225, 8, -52)),
	toy("Living", "tank2", "tank", 7, v3(150, 8, 86), v3(280, 8, 86)),
	toy("Hallway", "blimp", "blimp", 13, v3(0, 68, -80), v3(0, 68, 40)),
} :: { Types.Target }

-- Household things that break. `position` is the middle of the hit ball. House props with the attribute
-- Smash = <id> are the thing itself: hide them while it is broken (their walls stay). The others are drawn
-- by the client, standing on the solid below `position`.
local function smash(room: string, kind: string, at: Vector3, radius: number?): Types.Target
	return target("smash", room, kind, kind, radius or 7, at)
end
Layout.Smash = {
	smash("Kitchen", "cereal", v3(-174, 37, 6)),
	smash("Kitchen", "plates", v3(-222, 43, -88)),
	smash("Kitchen", "teapot", v3(-291, 43, -87)),
	smash("Kitchen", "duck", v3(-327, 43, 58)), -- in the sink
	smash("Kitchen", "popcorn", v3(-318, 46, 0)), -- on the range
	smash("Kitchen", "fruitbowl", v3(-216, 42, 94)),
	smash("Kitchen", "cookies", v3(-331, 43, -66)),
	smash("Kitchen", "can", v3(-146, 42, 94)),
	smash("Kitchen", "vase", v3(-78, 42, 70)),
	smash("Kitchen", "crate", v3(-74, 14, -14)),

	smash("Hallway", "hats", v3(-53, 82, -103)),
	smash("Hallway", "lamp", v3(51, 41, -105)),
	smash("Hallway", "umbrella", v3(-49, 14, -142)),
	smash("Hallway", "vase", v3(-54, 38, -60)),
	smash("Hallway", "parcels", v3(0, 8, -136)),
	smash("Hallway", "clock", v3(43, 66, -133)),
	smash("Hallway", "ball", v3(50, 8, 140)),
	smash("Hallway", "plant", v3(-48, 62, 142)),

	smash("Living", "lamp", v3(334, 62, -90), 11),
	smash("Living", "cushion", v3(262, 40, 28)),
	smash("Living", "books", v3(207, 24, -24)),
	smash("Living", "globe", v3(364, 40, 98), 13),
	smash("Living", "blocks", v3(258, 8, -66)),
	smash("Living", "teddy", v3(190, 40, 28)),
	smash("Living", "gramophone", v3(75, 38, 65)),
	smash("Living", "candles", v3(72, 57, -70)),
	smash("Living", "chess", v3(312, 35, 84)),
	smash("Living", "popcorn", v3(188, 27, -85)),
} :: { Types.Target }

Layout.Jobs = {
	hook = v3(0, 60, 0), -- the jam jar and the pilot hang here
	pool = v3(0, 0, -90), -- middle of the paddling pool, on the floor
	-- The bomber's way between the homes, clear for a ball of 10. From the kitchen: points 2 to 9. From the
	-- living room: points 8 down to 1. (Point 1 and 9 are the last stretch to the other base.)
	route = {
		v3(-160, 64, 20),
		v3(-128, 66, 24),
		v3(-62, 62, 34),
		v3(-38, 62, 26),
		v3(0, 62, 8),
		v3(38, 62, 0),
		v3(62, 62, 0),
		v3(116, 64, 0),
		v3(170, 66, 8),
	},
}

-- Stunt lines ------------------------------------------------------------------------------------------
-- Fly the gates in order, either way round. A gate faces the way the line runs; its disc never touches anything
-- solid. House/Secrets.luau draws the reward and the hint for each; tests/secrets.luau flies them all.
Layout.Secrets = {
	{
		id = "cupboard",
		name = "Cupboard Run",
		hint = "Someone dropped biscuit crumbs by the kitchen cupboards. Follow them.",
		gates = {
			{ cf = face(v3(-140, 19.4, -86), v3(-1, 0, 0)), radius = 10 },
			{ cf = face(v3(-204, 19.4, -86), v3(-1, 0, 0)), radius = 10 },
			{ cf = face(v3(-272, 19.4, -74), v3(-0.8, 0, 1)), radius = 13 },
		},
	},
	{
		id = "duct",
		name = "Duct Dash",
		hint = "A red ribbon flutters high on the wall. Where is the wind coming from?",
		gates = {
			{ cf = face(v3(-50, 106, -49), v3(1, 0, 0)), radius = 10 },
			{ cf = face(v3(50, 106, -49), v3(1, 0, 0)), radius = 10 },
		},
	},
	{
		id = "chimney",
		name = "Up the Chimney",
		hint = "Fairy lights hang out above the fireplace. Start down where the logs are kept.",
		gates = {
			{ cf = face(v3(361, 52, 2), v3(0, 0.8, 1)), radius = 17 },
			{ cf = face(v3(363, 92, 42), v3(0, 0, 1)), radius = 15 },
		},
	},
	{
		id = "sofa",
		name = "Under the Sofa",
		hint = "Marbles always roll to the same dark place.",
		gates = {
			{ cf = face(v3(176, 9.4, 32), v3(1, 0, 0)), radius = 9 },
			{ cf = face(v3(272, 9.4, 32), v3(1, 0, 0)), radius = 9 },
		},
	},
	{
		id = "tv",
		name = "Behind the TV",
		hint = "A crayon line runs along the living room wall. It goes somewhere.",
		gates = {
			{ cf = face(v3(192, 45, -108.3), v3(1, 0, 0)), radius = 10.5 },
			{ cf = face(v3(256, 45, -108.3), v3(1, 0, 0)), radius = 10.5 },
		},
	},
	{
		id = "chair",
		name = "Chair Threader",
		hint = "One kitchen chair was left askew, with a ribbon on it. What does it point at?",
		gates = {
			{ cf = face(v3(-132, 35.6, 67), v3(1, 0, -0.5)), radius = 10 },
			{ cf = face(v3(-66, 60, 34), v3(1, 0, -0.35)), radius = 16 },
		},
	},
} :: { Types.SecretLine }

-- Pickups float here. `bonus`: gold, double ammo, only on the shortcuts ---------------------------------------------------------------------------------
Layout.Pickups = {
	{ id = "K1", room = "Kitchen", position = v3(-190, 19, -85), kinds = { "rocket" }, bonus = true }, -- inside the cabinets
	{ id = "K2", room = "Kitchen", position = v3(-296, 60, 0), kinds = { "glue" } }, -- in front of the hood
	{ id = "K3", room = "Kitchen", position = v3(-204, 13, 14), kinds = { "band", "marble" } }, -- under the table
	{ id = "K4", room = "Kitchen", position = v3(-132, 35.6, 67), kinds = { "band" } }, -- through the chair back
	{ id = "K5", room = "Kitchen", position = v3(-262, 74, 60), kinds = { "rocket", "marble" } },
	{ id = "K6", room = "Kitchen", position = v3(-130, 100, -36), kinds = { "glue" } },
	{ id = "K7", room = "Kitchen", position = v3(-108, 15, -44), kinds = { "marble", "band" } }, -- low, where the crumbs lead in

	{ id = "H1", room = "Hallway", position = v3(-30, 106, -49), kinds = { "rocket" }, bonus = true }, -- in the duct
	{ id = "H2", room = "Hallway", position = v3(0, 40, -122), kinds = { "glue" } },
	{ id = "H3", room = "Hallway", position = v3(0, 20, 134), kinds = { "marble" } }, -- under the landing
	{ id = "H4", room = "Hallway", position = v3(0, 88, 128), kinds = { "band", "rocket" } }, -- over the landing
	{ id = "H5", room = "Hallway", position = v3(0, 13, -40), kinds = { "band" } },
	{ id = "H6", room = "Hallway", position = v3(-28, 62, -90), kinds = { "marble" } },

	{ id = "L1", room = "Living", position = v3(224, 40, -109), kinds = { "rocket" }, bonus = true }, -- behind the television
	{ id = "L2", room = "Living", position = v3(224, 9.4, 32), kinds = { "marble" }, bonus = true }, -- under the sofa
	{ id = "L3", room = "Living", position = v3(361, 54, 0), kinds = { "rocket" }, bonus = true }, -- up the chimney
	{ id = "L4", room = "Living", position = v3(120, 70, -70), kinds = { "band" } },
	{ id = "L5", room = "Living", position = v3(312, 20, 4), kinds = { "glue" } }, -- low, between the hearth and the sofa
	{ id = "L6", room = "Living", position = v3(306, 80, -60), kinds = { "band", "marble" } },
	{ id = "L7", room = "Living", position = v3(130, 60, 60), kinds = { "band" } },
	{ id = "L8", room = "Living", position = v3(224, 32, -56), kinds = { "marble", "rocket" } },
} :: { Types.PickupSpot }

-- Train track ----------------------------------------------------------------------------------------
-- A closed loop at rail-top height. Corners {x, z, radius} are rounded into true arcs, then sampled
-- every ~4 studs. It goes round the kitchen table, over the hall on a toy bridge, along the living
-- room window ledge, round the games table and back behind the sofa.
Layout.TrackSurface = 30 -- table and ledge tops that carry it
Layout.TrackHeight = 31.6 -- top of the rails
Layout.TrackClosed = true -- the last point joins the first
local CORNERS = {
	{ -262, 32, 18 },
	{ -130, 32, 40 },
	{ -100, 42, 40 },
	{ -30, 42, 44 },
	{ 28, 20, 44 },
	{ 96, 20, 30 },
	{ 113, 110, 30 },
	{ 337.5, 110, 25.5 },
	{ 337.5, 59, 25.5 },
	{ 128, 59, 26 },
	{ 106, 4, 26 },
	{ 30, 4, 44 },
	{ -28, 26, 44 },
	{ -98, 26, 34 },
	{ -132, -4, 34 },
	{ -262, -4, 18 },
}
local function buildTrack(): { Vector3 }
	local y = Layout.TrackHeight
	local raw: { Vector3 } = {}
	local n = #CORNERS
	for i, corner in CORNERS do
		local a, b = CORNERS[(i - 2) % n + 1], CORNERS[i % n + 1]
		local p = v3(corner[1], y, corner[2])
		local dirIn = (p - v3(a[1], y, a[2])).Unit
		local dirOut = (v3(b[1], y, b[2]) - p).Unit
		local turn = math.acos(math.clamp(dirIn:Dot(dirOut), -1, 1))
		local tangent = corner[3] * math.tan(turn / 2)
		local start = p - dirIn * tangent
		local side = if dirIn:Cross(dirOut).Y > 0 then 1 else -1
		local centre = start + v3(dirIn.Z, 0, -dirIn.X) * side * corner[3]
		local steps = math.max(2, math.ceil(turn * corner[3] / 4))
		for s = 0, steps do
			local spin = CFrame.Angles(0, side * turn * s / steps, 0)
			table.insert(raw, centre + spin:VectorToWorldSpace(start - centre))
		end
	end
	-- fill the straights
	local points: { Vector3 } = {}
	for i, p in raw do
		local q = raw[i % #raw + 1]
		if (q - p).Magnitude < 0.5 then
			continue -- two arcs meeting: one shared point
		end
		local steps = math.max(1, math.round((q - p).Magnitude / 4))
		for s = 0, steps - 1 do
			table.insert(points, p:Lerp(q, s / steps))
		end
	end
	return points
end
Layout.Track = buildTrack()

-- Flight waypoints --------------------------------------------------------------------------------------
-- key, x, y, z, room, tight. Every link below is clear for a sphere of radius 6.
local POINTS: { { any } } = {
	-- kitchen, middle height
	{ "kC", -204, 66, 14, "Kitchen" },
	{ "kW", -290, 64, 14, "Kitchen" },
	{ "kE", -128, 64, 24, "Kitchen" },
	{ "kN", -180, 60, -52, "Kitchen" },
	{ "kNW", -286, 58, -52, "Kitchen" },
	{ "kNE", -96, 61, -50, "Kitchen" },
	{ "kS", -204, 58, 76, "Kitchen" },
	{ "kSW", -290, 58, 62, "Kitchen" },
	{ "kSE", -102, 60, 64, "Kitchen" },
	-- kitchen, high
	{ "kHN", -204, 99, -46, "Kitchen" },
	{ "kHW", -292, 100, -8, "Kitchen" },
	{ "kHE", -100, 101, -46, "Kitchen" },
	{ "kHS", -204, 99, 62, "Kitchen" },
	-- kitchen, low
	{ "kLN", -204, 15, -46, "Kitchen" },
	{ "kLNW", -288, 14, -40, "Kitchen" },
	{ "kLW", -292, 14, 14, "Kitchen" },
	{ "kLE", -108, 13, 20, "Kitchen" },
	{ "kLS", -204, 15, 82, "Kitchen" },
	{ "kLSW", -290, 18, 64, "Kitchen" },
	{ "kLSE", -95, 16, 56, "Kitchen" },
	{ "kLNE", -108, 15, -44, "Kitchen" },
	{ "kUnder", -204, 13, 14, "Kitchen", true },
	-- through the cabinets
	{ "kT0", -80, 20, -80, "Kitchen" },
	{ "kT1", -106, 19, -85, "Kitchen", true },
	{ "kT2", -190, 19, -85, "Kitchen", true },
	{ "kT3", -262, 19, -85, "Kitchen", true },
	{ "kT4", -286, 19, -56, "Kitchen" },
	{ "kT5", -204, 19, -62, "Kitchen" },
	-- through the pulled-out chair
	{ "kCh1", -156, 35.6, 78, "Kitchen" },
	{ "kCh2", -108, 38, 55, "Kitchen", true },
	-- openings between kitchen and hall
	{ "door", -62, 62, 34, "Kitchen" },
	{ "doorLow", -62, 13, 34, "Kitchen", true },
	{ "hatch", -62, 61, -50, "Kitchen" },
	{ "ductK", -66, 106, -49, "Kitchen" },
	-- hallway
	{ "hC", 0, 60, 0, "Hallway" },
	{ "hN", 0, 62, -88, "Hallway" },
	{ "hNN", 0, 46, -126, "Hallway" },
	{ "hD", 0, 84, -49, "Hallway" },
	{ "hS", 0, 64, 52, "Hallway" },
	{ "hSS", 0, 72, 96, "Hallway" },
	{ "hLand", 0, 86, 132, "Hallway" },
	{ "hW", -38, 62, 26, "Hallway" },
	{ "hE", 38, 62, 0, "Hallway" },
	{ "hHatch", -36, 61, -46, "Hallway" },
	{ "hGal", 36, 76, -90, "Hallway" },
	{ "hLN", 0, 14, -88, "Hallway" },
	{ "hLC", -20, 13, -16, "Hallway" },
	{ "hLS", -16, 13, 66, "Hallway" },
	{ "hUnder", 0, 22, 134, "Hallway" },
	{ "hUnderE", 44, 24, 104, "Hallway" },
	-- the duct
	{ "ductW", -34, 106, -49, "Hallway", true },
	{ "ductM", 0, 106, -49, "Hallway", true },
	{ "ductE", 34, 106, -49, "Hallway", true },
	-- openings between hall and living room
	{ "arch", 62, 62, 0, "Living" },
	{ "archLow", 62, 13, -14, "Living" },
	{ "gallery", 62, 76, -93, "Living" },
	{ "ductL", 68, 106, -49, "Living" },
	-- living room, middle height
	{ "lC", 224, 66, 0, "Living" },
	{ "lW", 116, 62, 0, "Living" },
	{ "lE", 304, 64, 0, "Living" },
	{ "lN", 224, 80, -64, "Living" },
	{ "lNW", 120, 70, -70, "Living" },
	{ "lNE", 300, 78, -62, "Living" },
	{ "lS", 205, 60, 96, "Living" },
	{ "lSW", 118, 62, 72, "Living" },
	{ "lSE", 318, 66, 78, "Living" },
	-- living room, high
	{ "lHW", 130, 104, -40, "Living" },
	{ "lHE", 296, 104, -44, "Living" },
	{ "lHS", 224, 104, 80, "Living" },
	-- living room, low
	{ "lLW", 134, 14, -20, "Living" },
	{ "lLN", 224, 28, -56, "Living" },
	{ "lLE", 312, 18, 0, "Living" },
	{ "lLS", 224, 9, 78, "Living" },
	{ "lLSW", 142, 14, 84, "Living" },
	-- under the sofa
	{ "sofaW", 140, 9.4, 32, "Living" },
	{ "sofa", 224, 9.4, 32, "Living", true },
	{ "sofaE", 298, 9.4, 32, "Living" },
	-- behind the television
	{ "tv0", 160, 46, -80, "Living" },
	{ "tv1", 184, 42, -109, "Living", true },
	{ "tv2", 264, 42, -109, "Living", true },
	{ "tv3", 284, 46, -86, "Living" },
	-- in at the fireplace, up the flue, out above the mantel (or out through the log store)
	{ "fire", 361, 20, 0, "Living", true },
	{ "flue", 361, 54, 0, "Living", true },
	{ "flueTop", 361, 92, 0, "Living", true },
	{ "flueOut", 318, 92, 0, "Living" },
	{ "logs", 361, 20, -48, "Living", true },
	{ "lNEE", 342, 40, -72, "Living" },
}
local LINKS: { { string } } = {
	-- kitchen
	{ "kC", "kW", "kE", "kS" },
	{ "kE", "door", "kNE", "kSE", "kN" },
	{ "kW", "kNW", "kSW", "kHW", "kLW" },
	{ "kN", "kNW", "kNE", "kHN", "kLN" },
	{ "kNW", "kT4", "kHN" },
	{ "kNE", "hatch", "kHE", "kT0" },
	{ "kS", "kSW", "kSE", "kHS", "kLS", "kCh1" },
	{ "kSW", "kLSW" },
	{ "kSE", "kLSE", "door" },
	{ "kHN", "kHW", "kHE" },
	{ "kHS", "kHW", "kSE", "kSW" },
	{ "kHE", "ductK", "kE" },
	{ "kLN", "kLNW", "kLNE", "kT5" },
	{ "kLNE", "kT0", "kLE", "kN" },
	{ "kLNW", "kLW", "kT4" },
	{ "kLW", "kUnder", "kLSW" },
	{ "kUnder", "kLE" },
	{ "kLE", "kT0", "doorLow" },
	{ "kLS", "kLSW" },
	{ "kLSE", "doorLow" },
	{ "kT0", "kT1" },
	{ "kT1", "kT2" },
	{ "kT2", "kT3", "kT5" },
	{ "kT3", "kT4" },
	{ "kCh1", "kCh2" },
	{ "kCh2", "kE" },
	-- hallway
	{ "door", "hW" },
	{ "doorLow", "hLC" },
	{ "hatch", "hHatch" },
	{ "ductK", "ductW" },
	{ "ductW", "ductM" },
	{ "ductM", "ductE", "hD" },
	{ "ductE", "ductL" },
	{ "hC", "hN", "hS", "hW", "hE", "hHatch", "hD" },
	{ "hN", "hNN", "hD", "hHatch", "hGal", "hLN" },
	{ "hNN", "hLN" },
	{ "hS", "hSS", "hW", "hLS" },
	{ "hSS", "hLand", "hUnder" },
	{ "hE", "arch", "hS" },
	{ "hGal", "gallery" },
	{ "hLN", "hLC" },
	{ "hLC", "archLow", "hLS" },
	{ "hLS", "hUnder", "hUnderE" },
	{ "hUnder", "hUnderE" },
	-- living room
	{ "arch", "lW" },
	{ "archLow", "lLW" },
	{ "gallery", "lNW" },
	{ "ductL", "lHW" },
	{ "lC", "lW", "lE" },
	{ "lW", "lNW", "lSW", "lHW", "lLW", "lN", "lS" },
	{ "lN", "lNW", "lNE", "lLN", "lC" },
	{ "lNW", "tv0", "lHW" },
	{ "lNE", "lE", "lHE", "tv3", "lNEE" },
	{ "lE", "lSE", "lLE", "lHE", "lS", "lN" },
	{ "lS", "lSW", "lSE", "lHS", "lLS" },
	{ "lSW", "lHS", "lLSW" },
	{ "lSE", "lHS" },
	{ "lHE", "flueOut" },
	{ "lLW", "sofaW", "lLN" },
	{ "lLN", "lLE", "tv0", "tv3" },
	{ "lLE", "fire", "sofaE" },
	{ "lLS", "lLSW", "sofa" },
	{ "sofaW", "sofa", "lLSW" },
	{ "sofa", "sofaE" },
	{ "tv0", "tv1" },
	{ "tv1", "tv2" },
	{ "tv2", "tv3" },
	{ "fire", "flue", "logs" },
	{ "flue", "flueTop" },
	{ "flueTop", "flueOut" },
	{ "flueOut", "lE" },
	{ "logs", "lNEE" },
}

local function buildNav(): { Types.NavPoint }
	local nav: { Types.NavPoint } = {}
	local ids: { [string]: number } = {}
	for i, p in POINTS do
		ids[p[1]] = i
		nav[i] = { id = i, position = v3(p[2], p[3], p[4]), room = p[5], links = {}, tight = p[6] == true }
	end
	for _, row in LINKS do
		local a = assert(ids[row[1]], row[1])
		for i = 2, #row do
			local b = assert(ids[row[i]], row[i])
			if not table.find(nav[a].links, b) then
				table.insert(nav[a].links, b)
				table.insert(nav[b].links, a)
			end
		end
	end
	return nav
end
Layout.Nav = buildNav()
-- Nav ids by name, for tests and scripted moments: Layout.NavIds.flue
Layout.NavIds = (function()
	local ids: { [string]: number } = {}
	for i, p in POINTS do
		ids[p[1]] = i
	end
	return ids
end)()

-- One changing thing per room -------------------------------------------------------------------------------
-- `radius` > 0: the zone is an upright cylinder round `position`, from min.Y to max.Y. 0: the whole min..max box.
-- Strengths and timing live in Config.Match.RoomEvents; `push` only gives the direction.
Layout.Events = {
	{
		room = "Kitchen",
		kind = "steam",
		position = v3(-227.7, 44.5, 14), -- tip of the kettle's spout
		radius = 24,
		min = v3(-251.7, 44, -10),
		max = v3(-203.7, 100, 38),
		push = v3(0, 1, 0),
	},
	{
		room = "Hallway",
		kind = "door",
		position = v3(0, 44, -150), -- middle of the front door
		radius = 0,
		min = v3(-60, 0, -150),
		max = v3(60, 120, 150),
		push = v3(0, 0, 1),
	},
	{
		room = "Living",
		kind = "fan",
		position = v3(224, 101, 0), -- blade height, on the axle
		radius = 75,
		min = v3(149, 31, -75),
		max = v3(299, 101, 75),
		push = v3(0, -1, 0), -- and round the axle, clockwise from above
	},
} :: { RoomEvent }

-- Menu background cameras ------------------------------------------------------------------------------------
local function view(room: string, from: Vector3, at: Vector3, fov: number): View
	return { room = room, cf = face(from, at - from), fov = fov }
end
Layout.Spectate = {
	view("Kitchen", v3(-112, 56, 58), v3(-280, 46, -20), 62),
	view("Kitchen", v3(-300, 74, -56), v3(-160, 40, 60), 64),
	view("Hallway", v3(10, 48, -128), v3(-6, 48, 60), 66),
	view("Hallway", v3(12, 88, 118), v3(-6, 34, -60), 66),
	view("Living", v3(108, 58, 66), v3(320, 44, -20), 62),
	view("Living", v3(300, 70, -84), v3(150, 34, 70), 64),
} :: { View }

return Layout
