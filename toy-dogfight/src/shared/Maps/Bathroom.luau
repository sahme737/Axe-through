--!strict
-- OPERATION RUBBER DUCK: a grand old bathroom, flooded, in the morning sun. Pure data; see docs/OPS.md 6 and 7.
-- 40 studs = 1 m. The flood stands at y = 20 and counts as the floor for planes. The dressing room lies one step
-- higher (its floor is y = 20) and is still dry; the airing cupboard is under water like the bathroom.
--
--            x -352          -204 | -200                                   210 | 214        350
--   z -165                   porthole=|=> MIRROR CABINET > throne   shower=====|=hole
--            basket cave            |  Mother Duck      sink lake                | linen shelves
--                                   |                                       door=|=
--            dressing table     door=|=      T H E   B A T H  (ring, plug)       |
--                                   |                                    louvre=|=  boiler
--   z  165            wardrobe=====|=   three tall windows, morning sun
--
-- The big circuit: porthole, through the mirror cabinet, past the throne, behind the shower's waterfall, airing
-- cupboard, door, along (or under) the bath, main door, basket cave, porthole.
local Types = require(script.Parent.Parent.Types)
local Tools = require(script.Parent.Tools)

local v3 = Vector3.new
local face, view, toy, smash = Tools.face, Tools.view, Tools.toy, Tools.smash

local Map = {}

Map.Bounds = { min = v3(-352, 0, -165), max = v3(350, 172, 165) } -- up to the glass of the roof light
Map.Water = 20 -- surface of the flood
-- The tub is a long oval: `straight` = half its straight part, `radius` = half its inside width.
Map.Tub = { x = 52, z = 38, straight = 50, radius = 60, wall = 6, under = 42, floor = 46, water = 62, rim = 75 }

Map.Rooms = {
	{ id = "Bathroom", name = "Bathroom", min = v3(-200, 0, -165), max = v3(210, 160, 165), home = 0 },
	{ id = "Dressing", name = "Dressing Room", min = v3(-352, 20, -155), max = v3(-204, 135, 150), home = 0 },
	{ id = "Airing", name = "Airing Cupboard", min = v3(214, 0, -165), max = v3(350, 145, 140), home = 0 },
} :: { Types.Room }

Map.Openings = {
	{ id = "MainDoor", rooms = { "Dressing", "Bathroom" }, position = v3(-202, 69, 42), size = v3(4, 98, 64) },
	{ id = "Porthole", rooms = { "Dressing", "Bathroom" }, position = v3(-202, 97, -130), size = v3(4, 42, 42) },
	{ id = "Wardrobe", rooms = { "Dressing", "Bathroom" }, position = v3(-202, 58, 121), size = v3(4, 44, 40) },
	{ id = "AiringDoor", rooms = { "Bathroom", "Airing" }, position = v3(212, 65, -40), size = v3(4, 90, 52) },
	{ id = "Waterfall", rooms = { "Bathroom", "Airing" }, position = v3(212, 66, -132), size = v3(4, 40, 40) },
	{ id = "Louvre", rooms = { "Bathroom", "Airing" }, position = v3(212, 121, 108), size = v3(4, 36, 42) },
} :: { Types.Opening }

-- Launch points ---------------------------------------------------------------------------------
-- The squad starts on the towel rack on the east wall: the whole harbour, Mother Duck and all, lies in front of it.
Map.Shelves = {
	{ room = "Bathroom", cf = face(v3(186, 131, 38), v3(-1, -0.18, -0.24)) },
	{ room = "Bathroom", cf = face(v3(186, 131, 60), v3(-1, -0.17, -0.3)) },
	{ room = "Bathroom", cf = face(v3(186, 131, 15), v3(-1, -0.18, -0.1)) },
	{ room = "Bathroom", cf = face(v3(186, 132, 80), v3(-1, -0.17, -0.36)) },
	{ room = "Bathroom", cf = face(v3(186, 133, -6), v3(-1, -0.18, 0.04)) },
	{ room = "Bathroom", cf = face(v3(176, 146, 26), v3(-1, -0.24, -0.16)) },
	{ room = "Bathroom", cf = face(v3(176, 146, 50), v3(-1, -0.24, -0.26)) },
	{ room = "Bathroom", cf = face(v3(-22, 143, -140), v3(0.1, -0.1, 1)) }, -- on the mirror cabinet
	{ room = "Bathroom", cf = face(v3(-34, 58, 143), v3(-1, 0.05, -0.25)) }, -- window sill

	{ room = "Dressing", cf = face(v3(-222, 122, 104), v3(-0.75, -0.04, -1)) }, -- on the wardrobe
	{ room = "Dressing", cf = face(v3(-330, 92, -20), v3(1, -0.05, 0.6)) },
	{ room = "Dressing", cf = face(v3(-318, 74, 36), v3(1, 0.05, 0)) }, -- dressing table
	{ room = "Dressing", cf = face(v3(-332, 98, 118), v3(0.4, 0, -1)) },
	{ room = "Dressing", cf = face(v3(-268, 92, -138), v3(-0.1, 0.05, 1)) },

	{ room = "Airing", cf = face(v3(338, 130, -92), v3(-0.6, -0.05, 1)) }, -- top of the linen shelves
	{ room = "Airing", cf = face(v3(338, 130, 24), v3(-0.6, -0.05, -1)) },
	{ room = "Airing", cf = face(v3(282, 126, 84), v3(-0.1, -0.1, -1)) }, -- on the boiler
	{ room = "Airing", cf = face(v3(240, 100, 124), v3(0, -0.1, -1)) },
	{ room = "Airing", cf = face(v3(300, 100, -150), v3(-0.1, 0, 1)) },
} :: { Types.Shelf }

Map.Bases = {} :: { Types.BaseSpot }

-- Guards. Near the later steps, none within 100 of the start.
Map.Toys = {
	toy("Bathroom", "gun1", "gun", 6, v3(-62, 62, -130)), -- vanity, west end
	toy("Bathroom", "gun2", "gun", 6, v3(74, 62, -130)), -- vanity, east end
	toy("Bathroom", "gun3", "gun", 6, v3(56, 46, 156)), -- window sill, over the taps
	toy("Airing", "gun1", "gun", 6, v3(334, 84, -12)), -- linen shelf
	toy("Dressing", "tank1", "tank", 7, v3(-322, 28, -100), v3(-322, 28, -34)),
	toy("Dressing", "tank2", "tank", 7, v3(-222, 28, -20), v3(-222, 28, -120)),
} :: { Types.Target }

-- Household things. The client draws them, standing on the solid below the position.
Map.Smash = {
	smash("Bathroom", "duck", v3(40, 62, -128)), -- the small one, by the basin
	smash("Bathroom", "vase", v3(-64, 46, 156)),
	smash("Bathroom", "can", v3(-122, 46, 156)),
	smash("Bathroom", "plant", v3(138, 46, 156)),
	smash("Bathroom", "candles", v3(-36, 62, -127)),
	smash("Bathroom", "crate", v3(-124, 50, 100), 8), -- at the foot of the lighthouse
	smash("Bathroom", "cookies", v3(92, 46, 156)),
	smash("Bathroom", "books", v3(16, 46, 156)),
	smash("Bathroom", "cushion", v3(-166, 76, -132)), -- top of Mount Towel

	smash("Dressing", "lamp", v3(-338, 66, 74), 8),
	smash("Dressing", "hats", v3(-222, 124, 136)),
	smash("Dressing", "cushion", v3(-284, 48, 118)),
	smash("Dressing", "parcels", v3(-336, 28, 134)),
	smash("Dressing", "gramophone", v3(-338, 60, -76), 8),
	smash("Dressing", "umbrella", v3(-214, 34, -10), 10),
	smash("Dressing", "teddy", v3(-332, 28, -138)),

	smash("Airing", "crate", v3(232, 34, 122)),
	smash("Airing", "teddy", v3(338, 86, 38)),
	smash("Airing", "vase", v3(338, 56, -74)),
	smash("Airing", "hats", v3(336, 117, -46), 8),
	smash("Airing", "can", v3(338, 55, 14)),
	smash("Airing", "books", v3(256, 60, -96)), -- on the ironing board
} :: { Types.Target }

-- Stunt lines ------------------------------------------------------------------------------------------
Map.Secrets = {
	{
		id = "mirror",
		name = "Through the Mirror",
		hint = "The mirror cabinet is open at both ends. Follow the toothpaste arrow.",
		gates = {
			{ cf = face(v3(-56, 97, -147), v3(1, 0, 0)), radius = 10 },
			{ cf = face(v3(64, 97, -147), v3(1, 0, 0)), radius = 10 },
		},
	},
	{
		id = "waterfall",
		name = "Behind the Waterfall",
		hint = "Every good waterfall hides a cave. Ours has a shower head.",
		gates = {
			{ cf = face(v3(180, 67, -113), v3(0.92, 0, -0.39)), radius = 13 },
			{ cf = face(v3(226, 66, -132), v3(1, 0, 0)), radius = 16 },
		},
	},
	{
		id = "under",
		name = "Under the Bath",
		hint = "The ducklings know a tunnel between the lion's paws.",
		gates = {
			{ cf = face(v3(-30, 31.2, 38), v3(1, 0, 0)), radius = 9 },
			{ cf = face(v3(134, 31.2, 38), v3(1, 0, 0)), radius = 9 },
		},
	},
	{
		id = "wardrobe",
		name = "Behind the Coats",
		hint = "There is a draught in the wardrobe, and it smells of soap.",
		gates = {
			{ cf = face(v3(-226, 58, 121), v3(1, 0, 0)), radius = 14 },
			{ cf = face(v3(-194, 58, 121), v3(1, 0, 0)), radius = 14 },
		},
	},
	{
		id = "ring",
		name = "Thread the Plug Ring",
		hint = "Who hung a ring on the plug chain, and why is it just as wide as a plane?",
		gates = {
			{ cf = face(v3(-6, 97, 38), v3(1, 0, 0)), radius = 18 },
			{ cf = face(v3(52, 97, 38), v3(1, 0, 0)), radius = 14 },
		},
	},
} :: { Types.SecretLine }

Map.Pickups = {
	{ id = "B1", room = "Bathroom", position = v3(4, 96, -147), kinds = { "rocket" }, bonus = true }, -- in the mirror cabinet
	{ id = "B2", room = "Bathroom", position = v3(52, 31.2, 38), kinds = { "glue" }, bonus = true }, -- under the bath
	{ id = "B3", room = "Bathroom", position = v3(187, 96, 40), kinds = { "rocket" } },
	{ id = "D1", room = "Dressing", position = v3(-278, 58, 22), kinds = { "glue" } },
	{ id = "A1", room = "Airing", position = v3(270, 64, -40), kinds = { "glue" } },
	{ id = "A2", room = "Airing", position = v3(262, 118, 40), kinds = { "rocket" } },
} :: { Types.PickupSpot }

-- Operation --------------------------------------------------------------------------------------------
local TUB = Map.Tub
-- A closed loop: two straights and two round ends in `steps` pieces each.
local function oval(y: number, straight: number, radius: number, steps: number): { Vector3 }
	local list: { Vector3 } = {}
	for _, side in { 1, -1 } do
		for i = 0, steps do
			local a = math.pi * i / steps
			table.insert(list, v3(TUB.x + side * (straight + math.sin(a) * radius), y, TUB.z - side * math.cos(a) * radius))
		end
		for _, x in { 17, -17 } do
			table.insert(list, v3(TUB.x + side * x, y, TUB.z + side * radius))
		end
	end
	return list
end

Map.Op = {
	start = { v3(180, 131, 38) },
	enemies = {
		v3(-320, 104, 96),
		v3(-310, 106, -44),
		v3(-236, 74, -112),
		v3(-176, 44, 142), -- low, behind the lighthouse
		v3(266, 100, -122),
		v3(298, 58, -138),
	},
	crumbs = { v3(125, 136, -152) }, -- on the cistern: from up there he sees everything
	finish = { v3(52, 80, 38) },
	bubbles = {
		v3(38, 106, -12), -- over the bath, straight ahead
		v3(-34, 92, -108), -- over the sink lake
		v3(-268, 50, -60), -- in the laundry basket cave
	},
	-- The Mother Duck's open hat. She sits at `duckSeat` (waterline, middle of her body) and looks at `duckLook`. Keep her
	-- inside a radius of 34 and under y 108. The invisible solid model "MotherDuckSolid" stands in for her body.
	duck = { v3(-126, 104, -72) },
	duckSeat = { v3(-126, 20, -72) },
	duckLook = { v3(30, 20, 16) },
	boats = {
		v3(-84, 20, -20),
		v3(-84, 20, 40),
		v3(-84, 20, 94),
		v3(-70, 20, 122),
		v3(-42, 20, 134),
		v3(20, 20, 134),
		v3(84, 20, 134),
		v3(146, 20, 134),
		v3(177, 20, 122),
		v3(189, 20, 92),
		v3(189, 20, 38),
		v3(189, 20, -16),
		v3(177, 20, -44),
		v3(146, 20, -56),
		v3(84, 20, -56),
		v3(20, 20, -56),
		v3(-40, 20, -56),
		v3(-72, 20, -46),
	},
	plug = { v3(TUB.x, TUB.water, TUB.z) }, -- on the water over the drain: the ship spins down here
	drain = { v3(TUB.x, TUB.floor, TUB.z) },
	chain = { v3(TUB.x, 97, TUB.z) }, -- middle of the ring on the plug chain: fly through along X, 15 clear all round
	golden = { -- every one with 12 free all round
		v3(-103, 58, 148), -- before the sill between fern and shells
		v3(147, 66, -138), -- between throne and shower wall
		v3(-330, 118, 84), -- over the lamp beside the dressing table mirror
		v3(322, 40, 116), -- in the dark behind the boiler
		v3(-176, 100, -128), -- on the summit of Mount Towel
		v3(52, 32, -4), -- in the shadow under the bath, off the tunnel
		v3(231, 62, 88), -- behind the boiler pipe, over the hamper
	},
	models = {
		plug = "BathPlug", -- plug and the chain up to the ring
		chain = "PlugChain", -- the ring and the chain from it up to the curtain rail
		bath = "BathWater",
		flood = "FloodWater",
		shower = "Shower",
	},
} :: Types.OpSpots

-- The Soggy Biscuit's way round the plug, on the bath's water.
Map.Boss = { path = oval(TUB.water, TUB.straight, 38, 6), clear = 18 } :: Types.BossPath

-- Flight waypoints --------------------------------------------------------------------------------------
-- key, x, y, z, room, tight. Every link below is clear for a sphere of radius 6.
local POINTS: { { any } } = {
	-- bathroom, over the bath
	{ "start", 146, 120, 34, "Bathroom" },
	{ "bW", -84, 96, 40, "Bathroom" },
	{ "bWH", -40, 118, 38, "Bathroom" },
	{ "bMid", 52, 118, -20, "Bathroom" },
	{ "bNW", -40, 100, -30, "Bathroom" },
	{ "bN", 40, 100, -66, "Bathroom" },
	{ "bNE", 140, 100, -66, "Bathroom" },
	{ "bE", 188, 104, 34, "Bathroom" },
	{ "bSE", 176, 104, 118, "Bathroom" },
	{ "bS", 52, 104, 134, "Bathroom" },
	{ "bSW", -76, 100, 122, "Bathroom" },
	{ "ring1", -10, 97, 38, "Bathroom" },
	{ "ring2", 114, 97, 38, "Bathroom" },
	-- bathroom, skimming the flood
	{ "lW", -84, 36, 44, "Bathroom" },
	{ "lSW", -84, 38, 120, "Bathroom" },
	{ "lS", 20, 34, 132, "Bathroom" },
	{ "lSE", 186, 36, 128, "Bathroom" },
	{ "lE", 189, 38, 30, "Bathroom" },
	{ "lNE", 182, 36, -60, "Bathroom" },
	{ "lN", 60, 34, -70, "Bathroom" },
	{ "lNW", -56, 36, -60, "Bathroom" },
	{ "lDoor", -170, 40, 40, "Bathroom" },
	-- under the bath
	{ "uW", -54, 31.2, 38, "Bathroom", true },
	{ "uM", 52, 31.2, 38, "Bathroom", true },
	{ "uE", 158, 31.2, 38, "Bathroom", true },
	-- along the north wall: porthole, mirror cabinet, throne, shower
	{ "nPort", -170, 97, -132, "Bathroom" },
	{ "nDuck", -104, 97, -144, "Bathroom" },
	{ "nMid", -84, 95, -106, "Bathroom" },
	{ "mirW", -60, 97, -147, "Bathroom", true },
	{ "mirE", 68, 97, -147, "Bathroom", true },
	{ "nThrone", 104, 100, -112, "Bathroom" },
	{ "sink", 6, 78, -110, "Bathroom" },
	{ "shIn", 184, 80, -84, "Bathroom" },
	{ "shower", 184, 66, -122, "Bathroom" },
	{ "hole", 212, 66, -132, "Airing", true },
	-- round the duck, over her hat
	{ "dW", -178, 92, -60, "Bathroom" },
	{ "dOver", -126, 128, -72, "Bathroom" },
	{ "dS", -120, 84, -10, "Bathroom" },
	-- doors
	{ "door", -202, 80, 42, "Bathroom" },
	{ "port", -202, 97, -130, "Bathroom" },
	{ "robe", -202, 58, 121, "Bathroom", true },
	{ "robeB", -170, 62, 98, "Bathroom" },
	{ "aDoor", 212, 72, -40, "Airing" },
	{ "louvre", 212, 121, 108, "Airing" },
	-- dressing room
	{ "rDoor", -240, 80, 42, "Dressing" },
	{ "rC", -284, 84, 30, "Dressing" },
	{ "rLow", -276, 44, 30, "Dressing" },
	{ "rN", -270, 100, -60, "Dressing" },
	{ "rNW", -324, 84, -110, "Dressing" },
	{ "rNE", -240, 97, -128, "Dressing" },
	{ "rW", -326, 72, -40, "Dressing" },
	{ "bask1", -268, 50, -8, "Dressing" },
	{ "bask2", -268, 50, -60, "Dressing" },
	{ "bask3", -268, 50, -116, "Dressing" },
	{ "rS", -290, 82, 112, "Dressing" },
	{ "robe1", -254, 62, 118, "Dressing" },
	-- airing cupboard
	{ "aC", 262, 80, -40, "Airing" },
	{ "aLow", 264, 38, -30, "Airing" },
	{ "aN", 262, 80, -128, "Airing" },
	{ "aNE", 304, 84, -132, "Airing" },
	{ "aE", 300, 78, -20, "Airing" },
	{ "aS", 262, 84, 34, "Airing" },
	{ "aW", 234, 90, 76, "Airing" },
	{ "aSW", 236, 118, 106, "Airing" },
	{ "aSH", 290, 130, 80, "Airing" },
	{ "aSEm", 316, 80, 64, "Airing" },
	{ "aSE", 334, 84, 90, "Airing" },
	{ "aLSE", 332, 40, 92, "Airing" },
	{ "aLW", 234, 38, 60, "Airing" },
}
local LINKS: { { string } } = {
	{ "start", "bMid", "bE", "bNE", "bWH" },
	{ "dOver", "bW", "bWH", "bNW" },
	{ "bW", "bWH", "bNW", "bSW", "ring1", "dS", "lW" },
	{ "bWH", "bMid", "bNW", "bSW" },
	{ "bMid", "bN", "bNW", "bNE", "bE" },
	{ "bNW", "bN", "dS", "lNW", "sink" },
	{ "bN", "bNE", "sink", "nThrone", "lN" },
	{ "bNE", "bE", "nThrone", "shIn", "aDoor", "lNE" },
	{ "bE", "bSE", "ring2", "lE" },
	{ "bSE", "bS", "louvre", "lSE" },
	{ "bS", "bSW", "lS" },
	{ "bSW", "lSW" },
	{ "ring1", "ring2" },
	{ "lW", "lSW", "lNW", "uW", "lDoor" },
	{ "lSW", "lS" },
	{ "lS", "lSE" },
	{ "lSE", "lE" },
	{ "lE", "lNE", "uE" },
	{ "lNE", "lN", "aDoor" },
	{ "lN", "lNW", "sink" },
	{ "uW", "uM" },
	{ "uM", "uE" },
	{ "lDoor", "door", "robeB" },
	{ "robeB", "bW", "door" },
	{ "nPort", "port", "nDuck", "dW" },
	{ "nDuck", "mirW", "nMid" },
	{ "nMid", "sink", "bNW" },
	{ "mirW", "mirE" },
	{ "mirE", "nThrone" },
	{ "shIn", "shower", "lNE" },
	{ "shower", "hole" },
	{ "dW", "dS", "dOver" },
	{ "dS", "door", "lDoor" },
	{ "robe", "robeB", "robe1" },
	{ "door", "rDoor", "bW" },
	{ "port", "rNE" },
	{ "rDoor", "rC", "rLow", "robe1" },
	{ "rC", "rN", "rW", "rS", "rLow" },
	{ "rN", "rNE", "rNW" },
	{ "rNW", "rW", "bask3" },
	{ "rNE", "bask3" },
	{ "bask1", "rLow", "bask2" },
	{ "bask2", "bask3" },
	{ "rS", "robe1" },
	{ "hole", "aN" },
	{ "aDoor", "aC" },
	{ "louvre", "aSW" },
	{ "aC", "aN", "aE", "aS", "aLow" },
	{ "aN", "aNE" },
	{ "aNE", "aE" },
	{ "aE", "aS", "aSEm" },
	{ "aSEm", "aSE" },
	{ "aS", "aW", "aSH", "aLW" },
	{ "aW", "aSW", "aLW" },
	{ "aSW", "aSH" },
	{ "aSH", "aSE" },
	{ "aSE", "aLSE" },
	{ "aLSE", "aLow" },
	{ "aLW", "aLow" },
}
Map.Nav, Map.NavIds = Tools.nav(POINTS, LINKS)

Map.Events = {} :: { Types.RoomEvent }

-- Light: dawn. The sun comes in low from +Z (15 degrees up; if Studio stops latitude at 90 it is 21), the shade is cool and
-- deep enough to let the brass lamps and the frosted panes glow. Not as dark as docs/LOOK.md 2.1's first try.
Map.Mood = {
	clock = 10.34,
	latitude = 97,
	ambient = Color3.new(0.64, 0.67, 0.7),
	outdoor = Color3.new(0.42, 0.44, 0.5),
	sun = Color3.new(0.16, 0.08, 0),
	brightness = 6.5,
	exposure = 0.22,
	low = { ambient = Color3.new(0.47, 0.51, 0.55), exposure = 0.08 }, -- without shadows it is bright enough
	sky = 0.4,
	specular = 0.9,
	fog = 0.27,
	haze = 1.6,
	fogColor = Color3.new(0.86, 0.72, 0.56),
	bloom = 0.4,
	contrast = 0.14,
	saturation = 0,
	tint = Color3.new(1, 0.955, 0.88),
} :: Types.Mood

Map.Spectate = {
	view("Bathroom", v3(176, 112, 112), v3(-70, 50, -24), 66), -- the whole harbour
	view("Bathroom", v3(-184, 126, 100), v3(60, 56, -10), 66),
	view("Bathroom", v3(120, 74, -78), v3(-126, 60, -60), 62),
	view("Dressing", v3(-226, 96, 60), v3(-330, 48, -20), 66),
	view("Airing", v3(232, 92, -120), v3(300, 58, 90), 68),
} :: { Types.View }
Map.Menu = Map.Spectate

return Map
