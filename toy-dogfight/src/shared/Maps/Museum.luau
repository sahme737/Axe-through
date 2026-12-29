--!strict
-- OPERATION BIG BONES: a natural history museum at night. Pure data, same fields as the house's (docs/OPS.md 6 and 7).
--
--   north (-z)                    pulpit (General Crumbs) over the grand stair
--   +-- Planets ----+---------- Great Hall ------------+--- Egypt ----+- Gift shop -+
--   | rocket        = upper door  balcony    crane  up = pyramid======| hatch       |
--   |      sun      |  mammoth    REXY (dome)  whale   = (tunnel)     | mummy's way |
--   |  moon lander  arch  sea snail   EGG    dodo      gate  boat    door  plushes  |
--   +===telescope===+------ start (south gallery) -----+--------------+-------------+
--   x -338       -168/-160                      160/168            328/336       446
--
-- Rexy sleeps under the dome and guards the Golden Egg; later he stomps a ring round its stand, where nothing solid
-- stands. Loops: every wall has a low arch, a high door and a short cut (telescope, pyramid, mummy's coffin); the
-- whale can be flown through from mouth to tail. 1 m of this museum = 20 studs. The dome rises to 160.
local Types = require(script.Parent.Parent.Types)
local Tools = require(script.Parent.Tools)

local v3 = Vector3.new
local face, view, toy, smash = Tools.face, Tools.view, Tools.toy, Tools.smash

local Map = {}

Map.Bounds = { min = v3(-338, 0, -125), max = v3(446, 160, 125) }

Map.Rooms = {
	{ id = "Planets", name = "Planets Room", min = v3(-338, 0, -100), max = v3(-168, 120, 100), home = 0 },
	{ id = "GreatHall", name = "Great Hall", min = v3(-160, 0, -125), max = v3(160, 160, 125), home = 0 },
	{ id = "Egypt", name = "Ancient Egypt", min = v3(168, 0, -100), max = v3(328, 112, 100), home = 0 },
	{ id = "GiftShop", name = "Gift Shop", min = v3(336, 0, -80), max = v3(446, 100, 80), home = 0 },
} :: { Types.Room }

Map.Openings = {
	{ id = "PlanetsArch", rooms = { "Planets", "GreatHall" }, position = v3(-164, 42, 50), size = v3(8, 84, 56) },
	{ id = "PlanetsUpper", rooms = { "Planets", "GreatHall" }, position = v3(-164, 84, -70), size = v3(8, 44, 44) },
	{ id = "Telescope", rooms = { "Planets", "GreatHall" }, position = v3(-164, 102, 80), size = v3(8, 24, 24) },
	{ id = "TempleGate", rooms = { "GreatHall", "Egypt" }, position = v3(164, 40, 50), size = v3(8, 80, 52) },
	{ id = "EgyptUpper", rooms = { "GreatHall", "Egypt" }, position = v3(164, 84, -70), size = v3(8, 44, 44) },
	{ id = "PyramidTunnel", rooms = { "GreatHall", "Egypt" }, position = v3(164, 17, -40), size = v3(8, 26, 28) },
	{ id = "ShopDoor", rooms = { "Egypt", "GiftShop" }, position = v3(332, 36, 40), size = v3(8, 72, 50) },
	{ id = "ShopHatch", rooms = { "Egypt", "GiftShop" }, position = v3(332, 70, -50), size = v3(8, 36, 40) },
	{ id = "MummysWay", rooms = { "Egypt", "GiftShop" }, position = v3(332, 30, -6), size = v3(8, 44, 26) },
} :: { Types.Opening }

Map.Shelves = {
	-- the south gallery, over the front doors: the whole hall lies ahead
	{ room = "GreatHall", cf = face(v3(0, 72, 114), v3(0, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(-14, 72, 114), v3(-0.05, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(14, 72, 114), v3(0, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(-28, 72, 114), v3(-0.02, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(28, 71, 114), v3(-0.05, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(-41, 72, 114), v3(0.05, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(42, 70, 114), v3(-0.15, 0, -1)) },
	{ room = "GreatHall", cf = face(v3(-100, 79, -106), v3(0.6, 0, 1)) }, -- the balcony

	{ room = "Planets", cf = face(v3(-326, 44, 82), v3(1, 0.05, -0.1)) },
	{ room = "Planets", cf = face(v3(-326, 38, -14), v3(1, 0, 0.2)) },
	{ room = "Planets", cf = face(v3(-184, 74, 88), v3(-1, 0, -0.55)) },
	{ room = "Planets", cf = face(v3(-184, 40, -88), v3(-1, 0.15, 0.2)) },

	{ room = "Egypt", cf = face(v3(316, 78, -88), v3(-0.2, 0, 1)) },
	{ room = "Egypt", cf = face(v3(180, 80, 90), v3(1, 0, -0.35)) },
	{ room = "Egypt", cf = face(v3(316, 74, 90), v3(-1, 0, -0.3)) },
	{ room = "Egypt", cf = face(v3(180, 60, 8), v3(0.7, 0.1, 1)) },

	{ room = "GiftShop", cf = face(v3(434, 70, -66), v3(-0.35, 0, 1)) },
	{ room = "GiftShop", cf = face(v3(434, 70, 66), v3(-0.6, 0, -1)) },
	{ room = "GiftShop", cf = face(v3(348, 78, 70), v3(0.6, 0, -1)) },
} :: { Types.Shelf }
Map.Bases = {} :: { Types.BaseSpot }

Map.Toys = {
	toy("GreatHall", "gun1", "gun", 6, v3(72, 66, -112)), -- balcony, on the way to the crane
	toy("GreatHall", "gun2", "gun", 6, v3(-146, 66, -104)), -- the other end of it
	toy("Planets", "gun1", "gun", 6, v3(-240, 12, -88)),
	toy("Planets", "tank1", "tank", 7, v3(-300, 8, 88), v3(-200, 8, 88)),
	toy("Egypt", "gun1", "gun", 6, v3(306, 18, 84)),
	toy("Egypt", "tank1", "tank", 7, v3(196, 8, 26), v3(300, 8, 26)),
	toy("Egypt", "tank2", "tank", 7, v3(190, 8, 84), v3(280, 8, 84)),
} :: { Types.Target }

Map.Smash = {
	smash("GreatHall", "parcels", v3(-64, 8, 112)),
	smash("GreatHall", "umbrella", v3(66, 14, 114)),
	smash("GreatHall", "books", v3(-74, 68, -114)),
	smash("GreatHall", "crate", v3(120, 8, -112)),
	smash("GreatHall", "plant", v3(-60, 8, -112)),
	smash("GreatHall", "hats", v3(-120, 8, -112)),

	smash("Planets", "gramophone", v3(-186, 14, 6)),
	smash("Planets", "crate", v3(-206, 8, -40)),
	smash("Planets", "books", v3(-216, 8, -88)),
	smash("Planets", "lamp", v3(-186, 14, -60)),
	smash("Planets", "vase", v3(-262, 12, 56)),

	smash("Egypt", "vase", v3(180, 22, -84)),
	smash("Egypt", "candles", v3(214, 22, -92)),
	smash("Egypt", "fruitbowl", v3(300, 22, -92)),
	smash("Egypt", "plant", v3(180, 22, 4)),
	smash("Egypt", "crate", v3(300, 8, 60)),

	smash("GiftShop", "teddy", v3(392, 30, 6)),
	smash("GiftShop", "cookies", v3(376, 30, 6)),
	smash("GiftShop", "duck", v3(408, 30, 6)),
	smash("GiftShop", "can", v3(351, 26, -70)),
	smash("GiftShop", "plates", v3(434, 36, 20)),
	smash("GiftShop", "gramophone", v3(434, 36, -20)),
} :: { Types.Target }

Map.Secrets = {
	{
		id = "whale",
		name = "Belly of the Whale",
		hint = "Between the jaws, through the ribs, out under the tail.",
		gates = {
			{ cf = face(v3(67.6, 97, 46.9), v3(0.54, 0, -0.84)), radius = 11 },
			{ cf = face(v3(94.6, 97, 4.9), v3(0.54, 0, -0.84)), radius = 11 },
			{ cf = face(v3(121.6, 99, -37.1), v3(0.54, 0.06, -0.84)), radius = 9 },
		},
	},
	{
		id = "telescope",
		name = "Down the Telescope",
		hint = "That telescope is very long. It must go through the wall.",
		gates = {
			{ cf = face(v3(-196, 102, 80), v3(1, 0, 0)), radius = 10 },
			{ cf = face(v3(-132, 102, 80), v3(1, 0, 0)), radius = 10 },
		},
	},
	{
		id = "pyramid",
		name = "Tomb Raid",
		hint = "Sand on the hall floor? It blows out of a hole under the balcony.",
		gates = {
			{ cf = face(v3(164, 17, -40), v3(1, 0, 0)), radius = 10 },
			{ cf = face(v3(248, 17, -40), v3(1, 0, 0)), radius = 10 },
			{ cf = face(v3(296, 17, -40), v3(1, 0, 0)), radius = 10 },
		},
	},
	{
		id = "mummy",
		name = "Mummy's Way Out",
		hint = "One coffin has no back. Mummies like shopping too.",
		gates = {
			{ cf = face(v3(322, 30, -6), v3(1, 0, 0)), radius = 10 },
			{ cf = face(v3(342, 30, -6), v3(1, 0, 0)), radius = 10 },
		},
	},
	{
		id = "ammonite",
		name = "The Oldest Hoop",
		hint = "A snail from the sea makes a very good hoop.",
		gates = {
			{ cf = face(v3(-74, 86, 60), v3(0, 0, -1)), radius = 10 },
			{ cf = face(v3(-98, 84, -30), v3(-0.45, 0, -1)), radius = 14 },
		},
	},
} :: { Types.SecretLine }

Map.Pickups = {
	{ id = "G1", room = "GreatHall", position = v3(94.6, 97, 4.9), kinds = { "rocket" }, bonus = true }, -- in the whale
	{ id = "G2", room = "GreatHall", position = v3(-112, 26, -106), kinds = { "glue" } }, -- under the balcony
	{ id = "G3", room = "Planets", position = v3(-222, 94, -62), kinds = { "glue" } },
	{ id = "G4", room = "Egypt", position = v3(248, 17, -40), kinds = { "rocket" }, bonus = true }, -- in the pyramid
	{ id = "G5", room = "Egypt", position = v3(204, 60, 60), kinds = { "glue" } },
	{ id = "G6", room = "GiftShop", position = v3(391, 62, 0), kinds = { "rocket", "glue" } },
} :: { Types.PickupSpot }

Map.Events = {} :: { Types.RoomEvent }

-- Operation -----------------------------------------------------------------------------------------------------
Map.Op = {
	start = { v3(0, 72, 114) },
	enemies = {
		v3(-314, 92, 10),
		v3(-222, 36, -74),
		v3(-100, 34, -106),
		v3(296, 86, 10),
		v3(210, 90, -84),
		v3(391, 66, -44),
	},
	crumbs = { v3(0, 91, -108) }, -- in the pulpit over the stairs
	finish = { v3(0, 34, 66) },
	egg = { v3(0, 33, 37) }, -- in front of its mother
	crane = { v3(122, 84, -92) }, -- the basket, over the east end of the balcony
	alarms = { v3(-143, 49, -16), v3(-92, 71, -88), v3(-206, 80, 6), v3(248, 78, -40) }, -- over the mammoth, banisters, planets, pyramid
	sleep = { v3(0, 0, 0) },
	sit = { v3(0, 0, 74) },
	golden = { -- hiding places of the golden toy, free 12
		v3(147, 13.7, 112), -- in the corner behind the dodo
		v3(0, 20, 111), -- under the gallery everybody starts from
		v3(-318, 100, -70), -- on the rocket's nose
		v3(270, 95, -88), -- over the wall of coffins
		v3(433, 13.5, 66.5), -- behind the lucky dip
		v3(-118, 14, -106), -- in the dark under the balcony
	},
	models = {
		eggGlass = "EggGlass",
		crane = "Crane",
		alarm1 = "Alarm1",
		alarm2 = "Alarm2",
		alarm3 = "Alarm3",
		alarm4 = "Alarm4",
		stand = "RexyStand",
		pillar = "TailPillar", -- 15 studs beside his loop, where his tail swings; PrimaryPart = its foot
	},
	-- The hall's lamps: models "HallLamp1" to "HallLamp12" (attribute Dark = the same number). Put them out in this order,
	-- from the front doors to Rexy; the moonlight in the dome stays on.
	lamps = {
		v3(-60, 44, 121),
		v3(60, 44, 121),
		v3(-155, 62, 100),
		v3(155, 62, 100),
		v3(-155, 74, 8),
		v3(155, 74, 8),
		v3(-104, 44, -82),
		v3(104, 44, -82),
		v3(-62, 76, -84),
		v3(62, 76, -84),
		v3(-33, 22, -42),
		v3(33, 22, -42),
	},
}
Map.Boss = {
	clear = 24,
	path = {
		v3(0, 0, 0),
		v3(40, 0, 2),
		v3(78, 0, 12),
		v3(94, 0, 22),
		v3(102, 0, 37),
		v3(94, 0, 52),
		v3(78, 0, 62),
		v3(40, 0, 72),
		v3(0, 0, 74),
		v3(-40, 0, 72),
		v3(-78, 0, 62),
		v3(-94, 0, 52),
		v3(-102, 0, 37),
		v3(-94, 0, 22),
		v3(-78, 0, 12),
		v3(-40, 0, 2),
	},
} :: Types.BossPath

-- Deep night: blue moonlight, cool shade, small warm pools on the exhibits. The ambient stays high enough that nothing is
-- black (docs/LOOK.md 2.1: Studio is much darker than Blender); judge it in Studio before turning it down.
Map.Mood = {
	clock = 22.6,
	latitude = 30,
	ambient = Color3.new(0.54, 0.6, 0.8),
	outdoor = Color3.new(0.38, 0.46, 0.7),
	brightness = 4,
	exposure = 0.32,
	sky = 0.35,
	specular = 0.9, -- polished marble and brass
	fog = 0.2,
	haze = 1,
	fogColor = Color3.fromRGB(62, 80, 124),
	bloom = 0.45,
	contrast = 0.16,
	saturation = 0,
	tint = Color3.new(0.97, 0.985, 1),
} :: Types.Mood

-- Flight waypoints: key, x, y, z, room, tight ---------------------------------------------------------------------
local G, P, E, S = "GreatHall", "Planets", "Egypt", "GiftShop"
Map.Nav, Map.NavIds = Tools.nav({
	-- great hall, middle height
	{ "gC", 0, 72, 24, G },
	{ "gN", 0, 72, -50, G },
	{ "gS", 0, 74, 100, G },
	{ "gW", -96, 68, 20, G },
	{ "gE", 92, 58, 30, G },
	{ "gNW", -96, 82, -62, G },
	{ "gNE", 84, 74, -58, G },
	{ "gSW", -114, 64, 88, G },
	{ "gSE", 92, 58, 92, G },
	-- high
	{ "gHW", -52, 116, 10, G },
	{ "gHN", 10, 114, -72, G },
	{ "gDome", 0, 138, 0, G },
	{ "gHS", 0, 112, 76, G },
	-- low
	{ "gLC", 0, 58, 0, G },
	{ "gLW", -100, 18, 10, G },
	{ "gLE", 100, 18, 10, G },
	{ "gLS", 0, 18, 88, G },
	{ "gLNW", -88, 26, -58, G },
	{ "gLNE", 88, 26, -58, G },
	{ "gUW", -88, 28, -106, G }, -- under the balcony
	{ "gUWW", -146, 28, -104, G },
	{ "gUWS", -145, 28, -62, G },
	{ "gUE", 88, 28, -106, G },
	{ "gUEE", 142, 34, -100, G },
	{ "gUES", 143, 19, -40, G },
	-- through the doors
	{ "arch", -164, 44, 50, G },
	{ "archIn", -128, 46, 48, G },
	{ "upW", -164, 84, -70, G },
	{ "upWIn", -138, 84, -70, G },
	{ "gate", 164, 42, 50, G },
	{ "gateIn", 130, 46, 46, G },
	{ "upE", 164, 84, -70, G },
	{ "upEIn", 138, 84, -66, G },
	{ "tun", 164, 17, -40, G, true },
	-- the whale, mouth to tail
	{ "wh0", 48, 92, 78, G },
	{ "wh1", 67.6, 97, 46.9, G, true },
	{ "wh2", 94.6, 97, 4.9, G, true },
	{ "wh3", 121.6, 99, -37.1, G, true },
	{ "am0", -74, 86, 90, G },
	{ "am1", -74, 86, 60, G, true }, -- the sea snail
	-- the telescope
	{ "te1", -120, 102, 80, G },
	{ "te2", -164, 102, 80, G, true },
	{ "te3", -208, 102, 80, P, true },
	-- planets
	{ "pE", -190, 48, 52, P },
	{ "pS", -240, 60, 90, P },
	{ "pW", -322, 58, 62, P },
	{ "pN", -240, 60, -88, P },
	{ "pNE", -186, 80, -72, P },
	{ "pHS", -240, 104, 82, P },
	{ "pHW", -322, 104, 20, P },
	{ "pHN", -240, 104, -84, P },
	{ "pHE", -184, 104, 0, P },
	{ "pLE", -196, 22, 48, P },
	{ "pLC", -253, 26, 0, P },
	{ "pLN", -232, 24, -70, P },
	{ "pLS", -254, 22, 78, P },
	-- mummy corner
	{ "eW", 190, 46, 50, E },
	{ "eC", 248, 58, 56, E },
	{ "eE", 306, 48, 40, E },
	{ "eHN", 248, 98, -46, E },
	{ "eHC", 248, 90, 40, E },
	{ "eNW", 186, 84, -70, E },
	{ "eN", 248, 66, -86, E },
	{ "eNE", 310, 70, -50, E },
	{ "eLN", 306, 17, -40, E },
	{ "eLNW", 197, 17, -40, E },
	{ "ePy", 248, 17, -40, E, true },
	{ "eLE", 312, 30, -6, E },
	{ "eLS", 248, 16, 84, E },
	{ "eLW", 197, 18, 26, E },
	-- gift shop
	{ "door", 332, 38, 40, S },
	{ "hatch", 332, 70, -50, S },
	{ "mum", 332, 30, -6, S, true },
	{ "sW", 356, 44, 36, S },
	{ "sC", 391, 62, 0, S },
	{ "sN", 380, 66, -52, S },
	{ "sS", 398, 60, 54, S },
	{ "sMum", 354, 32, -8, S },
	{ "sE", 416, 62, 4, S },
	{ "sL", 391, 16, -34, S },
}, {
	{ "gC", "gN", "gS", "gW", "gE", "gLC", "gDome", "gHS" },
	{ "gN", "gNW", "gNE", "gHN", "gLC", "gW" },
	{ "gS", "gSW", "gSE", "gHS" },
	{ "gW", "gNW", "gSW", "gHW", "gLW", "archIn" },
	{ "gE", "gNE", "gSE", "gLE", "gateIn", "gLC" },
	{ "gNW", "upWIn", "gHW", "gHN", "gLNW" },
	{ "gNE", "upEIn", "gLNE" },
	{ "gSW", "archIn" },
	{ "am0", "gS", "am1", "te1" },
	{ "am1", "gNW" },
	{ "gSE", "gateIn" },
	{ "gHW", "gDome", "gHN", "gHS" },
	{ "gHN", "gDome" },
	{ "gHS", "gDome", "wh0", "te1" },
	{ "gLW", "gLNW", "gLS", "archIn" },
	{ "gLE", "gLNE", "gLS", "gateIn", "gUES" },
	{ "gLNW", "gUW", "gUWS" },
	{ "gLNE", "gUE" },
	{ "gUW", "gUWW" },
	{ "gUWW", "gUWS" },
	{ "gUE", "gUEE" },
	{ "gUEE", "gUES" },
	{ "gUES", "tun" },
	{ "arch", "archIn", "pE", "pLE" },
	{ "upW", "upWIn", "pNE" },
	{ "gate", "gateIn", "eW" },
	{ "upE", "upEIn", "eNW" },
	{ "tun", "eLNW" },
	{ "wh0", "wh1", "gS" },
	{ "wh1", "wh2" },
	{ "wh2", "wh3" },
	{ "wh3", "upEIn" },
	{ "te1", "te2" },
	{ "te2", "te3" },
	{ "te3", "pHS" },
	{ "pE", "pS", "pLE" },
	{ "pS", "pW", "pHS", "pLS" },
	{ "pW", "pHW" },
	{ "pN", "pNE", "pHN", "pLN" },
	{ "pNE", "pHE", "pHN" },
	{ "pHS", "pHE", "pHW" },
	{ "pHN", "pHE" },
	{ "pLE", "pLC", "pLS" },
	{ "pLC", "pLN", "pLS" },
	{ "eW", "eC", "eLW", "eHC", "eLS" },
	{ "eC", "eE", "eHC", "eLS" },
	{ "eE", "door", "eLE", "eNE", "eHC" },
	{ "eHN", "eHC", "eNW", "eNE" },
	{ "eN", "eNW", "eNE" },
	{ "eNE", "hatch", "eLN" },
	{ "eLN", "ePy", "eLE" },
	{ "ePy", "eLNW" },
	{ "eLNW", "eLW" },
	{ "eLE", "mum" },
	{ "door", "sW" },
	{ "hatch", "sN" },
	{ "mum", "sMum" },
	{ "sW", "sC", "sS", "sMum" },
	{ "sC", "sN", "sS", "sE" },
	{ "sN", "sE", "sL" },
	{ "sS", "sE" },
	{ "sMum", "sL" },
})

Map.Spectate = {
	view(G, v3(78, 30, 94), v3(8, 58, -30), 76), -- egg, Rexy, moon, whale; mammoth and planets on the left, crane on the right
	view(G, v3(-110, 84, -100), v3(60, 56, 60), 68),
	view(P, v3(-186, 66, 84), v3(-280, 60, -40), 68),
	view(E, v3(312, 66, 84), v3(220, 36, -50), 68),
	view(S, v3(348, 60, 62), v3(420, 40, -40), 68),
} :: { Types.View }
Map.Menu = Map.Spectate

return Map
