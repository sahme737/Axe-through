--!strict
-- Map `ToyStore`: Puddlewick Toys at night. Pure data (docs/OPS.md 6 and 7). Floor y = 0, front window at z = 160,
-- stock room at the back (z < -148). server/Maps/ToyStore builds it, tests/house.luau ToyStore proves it.
--
--             z -340  +-----------------------------------------+
--                     |            STOCK ROOM, Fort Crumbs      |
--     +---------------+ hatch                                   |
--     | DOLL HOSPITAL |                                         |
--     +---counter-----+------lock-[ SHUTTER ]-------------------+  -148
--     |t | canyon |A| canyon |B| ball pit + net  |    |C|canyon| model
--     |e |   1    | |   2    | | helter-skelter  |lane| |  3   | railway
--     |d |        | |        |claw machine       |    | |      | + tunnel
--     |s    till, wrapping table               START      front door
--     +----------------- front window, neon sign, rainy street -+  160
local Types = require(script.Parent.Parent.Types)
local Tools = require(script.Parent.Tools)

local v3 = Vector3.new
local face, view, toy, smash = Tools.face, Tools.view, Tools.toy, Tools.smash

local ToyStore = {}

ToyStore.Bounds = { min = v3(-240, 0, -340), max = v3(240, 150, 160) }

ToyStore.Rooms = {
	{ id = "ToyShop", name = "Toy Shop", min = v3(-240, 0, -140), max = v3(240, 150, 160), home = 1 },
	{ id = "DollHospital", name = "Doll Hospital", min = v3(-240, 0, -300), max = v3(-64, 118, -148), home = 0 },
	{ id = "StockRoom", name = "Stock Room", min = v3(-56, 0, -340), max = v3(240, 130, -148), home = 2 },
} :: { Types.Room }

ToyStore.Openings = {
	{ id = "Counter", rooms = { "ToyShop", "DollHospital" }, position = v3(-175, 33, -144), size = v3(70, 66, 8) },
	{ id = "Skylight", rooms = { "ToyShop", "DollHospital" }, position = v3(-96, 98, -144), size = v3(40, 32, 8) },
	{ id = "ShutterDoor", rooms = { "ToyShop", "StockRoom" }, position = v3(46, 35, -144), size = v3(76, 70, 8) },
	{ id = "ParcelHatch", rooms = { "DollHospital", "StockRoom" }, position = v3(-60, 54, -178), size = v3(8, 40, 44) },
} :: { Types.Opening }

-- Launch points. The first eight are the squad's, round Op.start, above the window display. None in the stock room: it is shut.
ToyStore.Shelves = {
	{ room = "ToyShop", cf = face(v3(46, 60, 138), v3(0, 0.02, -1)) },
	{ room = "ToyShop", cf = face(v3(28, 54, 136), v3(0.06, 0.05, -1)) },
	{ room = "ToyShop", cf = face(v3(64, 54, 136), v3(-0.02, 0.05, -1)) },
	{ room = "ToyShop", cf = face(v3(10, 62, 138), v3(0.12, 0.02, -1)) },
	{ room = "ToyShop", cf = face(v3(80, 64, 138), v3(-0.14, 0.02, -1)) },
	{ room = "ToyShop", cf = face(v3(46, 78, 140), v3(0, -0.06, -1)) },
	{ room = "ToyShop", cf = face(v3(26, 78, 140), v3(0.08, -0.06, -1)) },
	{ room = "ToyShop", cf = face(v3(66, 78, 140), v3(-0.08, -0.06, -1)) },
	{ room = "DollHospital", cf = face(v3(-216, 62, -284), v3(0.45, 0, 1)) },
	{ room = "DollHospital", cf = face(v3(-196, 90, -286), v3(0.1, -0.05, 1)) },
	{ room = "DollHospital", cf = face(v3(-156, 90, -286), v3(-0.1, -0.05, 1)) },
	{ room = "DollHospital", cf = face(v3(-120, 90, -284), v3(-0.25, 0, 1)) },
	{ room = "DollHospital", cf = face(v3(-82, 74, -280), v3(-0.8, 0, 1)) },
	{ room = "DollHospital", cf = face(v3(-226, 84, -240), v3(1, -0.1, 0.4)) },
	{ room = "DollHospital", cf = face(v3(-76, 86, -250), v3(-1, -0.1, 0.4)) },
} :: { Types.Shelf }

ToyStore.Bases = {} :: { Types.BaseSpot }

ToyStore.Toys = {
	toy("ToyShop", "gun1", "gun", 6, v3(120, 5, -130)), -- in the back lane, near the shutter
	toy("ToyShop", "tank1", "tank", 7, v3(-196, 8, -119), v3(-90, 8, -119)),
	toy("DollHospital", "gun1", "gun", 6, v3(-90, 40, -178)), -- on the end of the conveyor belt
	toy("StockRoom", "tank1", "tank", 7, v3(-20, 8, -198), v3(112, 8, -198)),
	toy("StockRoom", "tank2", "tank", 7, v3(176, 8, -170), v3(176, 8, -300)),
	toy("StockRoom", "gun1", "gun", 6, v3(202, 41, -326)),
	toy("StockRoom", "gun2", "gun", 6, v3(-42, 60, -298)),
} :: { Types.Target }

-- Drawn by the client, standing on the solid below `position`.
ToyStore.Smash = {
	smash("ToyShop", "parcels", v3(-146, 48, 107)), -- on the wrapping table
	smash("ToyShop", "fruitbowl", v3(-184, 46, 107)), -- by the till
	smash("ToyShop", "hats", v3(98, 80, 32)),
	smash("ToyShop", "cushion", v3(-92, 77, -44)),
	smash("ToyShop", "crate", v3(-92, 78, -88)),
	smash("ToyShop", "toaster", v3(222, 6, 130)),
	smash("ToyShop", "popcorn", v3(-24, 7, 98)),
	smash("ToyShop", "plates", v3(96, 76, -76)),
	smash("DollHospital", "plates", v3(-226, 44, -206)),
	smash("DollHospital", "popcorn", v3(-128, 46, -232)),
	smash("DollHospital", "cushion", v3(-222, 44, -258)),
	smash("DollHospital", "fruitbowl", v3(-76, 46, -262)),
	smash("StockRoom", "crate", v3(140, 6, -164)),
	smash("StockRoom", "parcels", v3(-30, 42, -178)), -- on the conveyor
	smash("StockRoom", "toaster", v3(176, 41, -326)),
	smash("StockRoom", "hats", v3(-46, 41, -178)),
} :: { Types.Target }

-- Stunt lines -------------------------------------------------------------------------------------------
ToyStore.Secrets = {
	{
		id = "shelves",
		name = "Shelf Shock",
		hint = "Somebody pushed the boxes off a shelf. From the other side.",
		gates = {
			{ cf = face(v3(-160, 38, -80), v3(1, 0, 0)), radius = 10.5 },
			{ cf = face(v3(-92, 38, -80), v3(1, 0, 0)), radius = 10.5 },
		},
	},
	{
		id = "helter",
		name = "Under the Helter-Skelter",
		hint = "The queue goes round it. You do not have to.",
		gates = {
			{ cf = face(v3(-10, 19, 24), v3(0, 0, -1)), radius = 9 },
			{ cf = face(v3(-10, 19, -24), v3(0, 0, -1)), radius = 9 },
		},
	},
	{
		id = "claw",
		name = "Claw Dodger",
		hint = "OUT OF ORDER. So is its glass.",
		gates = {
			{ cf = face(v3(-107, 46, 75), v3(1, 0, 0)), radius = 17 },
			{ cf = face(v3(-53, 46, 75), v3(1, 0, 0)), radius = 17 },
		},
	},
	{
		id = "tunnel",
		name = "Mind the Train",
		hint = "The 10:15 to Lower Puddle is late. Its tunnel is free.",
		gates = {
			{ cf = face(v3(196, 54, -94), v3(0, 0, 1)), radius = 12 },
			{ cf = face(v3(196, 54, -30), v3(0, 0, 1)), radius = 12 },
		},
	},
} :: { Types.SecretLine }

ToyStore.Pickups = {
	{ id = "T1", room = "ToyShop", position = v3(-126, 38, -80), kinds = { "rocket" }, bonus = true }, -- between the two holes in the shelves
	{ id = "T2", room = "ToyShop", position = v3(196, 54, -62), kinds = { "rocket" }, bonus = true }, -- in the tunnel
	{ id = "T3", room = "ToyShop", position = v3(46, 40, -86), kinds = { "glue" } }, -- before the shutter
	{ id = "T4", room = "ToyShop", position = v3(-194, 60, 60), kinds = { "glue", "rocket" } },
	{ id = "T5", room = "DollHospital", position = v3(-160, 70, -214), kinds = { "glue" } },
	{ id = "T6", room = "StockRoom", position = v3(180, 60, -200), kinds = { "glue", "rocket" } },
} :: { Types.PickupSpot }

-- Flight waypoints: key, x, y, z, room, tight ----------------------------------------------------------------
local S, D, K = "ToyShop", "DollHospital", "StockRoom"
ToyStore.Nav, ToyStore.NavIds = Tools.nav({
	-- the front of the shop
	{ "fE", 46, 58, 112, S },
	{ "fM", -20, 56, 108, S },
	{ "fW", -80, 66, 128, S },
	{ "fTill", -168, 74, 78, S },
	{ "fTillE", -124, 72, 118, S },
	{ "fDoor", 150, 54, 112, S },
	{ "fC", 20, 50, 62, S },
	{ "m1", -194, 52, 72, S },
	{ "m2", -127, 52, 74, S },
	{ "m3", 132, 56, 72, S },
	-- canyon 1 (giant teddies), 2 (games and robots), 3 (old friends)
	{ "c1S", -194, 46, 26, S },
	{ "c1M", -194, 44, -32, S },
	{ "c1N", -194, 38, -80, S },
	{ "c2S", -126, 46, 26, S },
	{ "c2M", -126, 44, -32, S },
	{ "c2N", -126, 38, -80, S },
	{ "c3S", 132, 48, 26, S },
	{ "c3M", 132, 46, -32, S },
	{ "c3N", 132, 44, -80, S },
	-- through the shelves
	{ "gapA", -160, 38, -80, S, true },
	{ "gapB", -92, 38, -80, S, true },
	-- the wide lane past the tower
	{ "lS", 48, 52, 30, S },
	{ "lM", 52, 48, -24, S },
	{ "lN", 46, 42, -84, S },
	{ "west", -60, 54, 12, S },
	{ "westS", -48, 54, 38, S },
	{ "pit", -36, 46, -72, S },
	-- the lane along the back wall
	{ "b1", -194, 44, -119, S },
	{ "b2", -126, 44, -119, S },
	{ "b3", -60, 44, -121, S },
	{ "b4", 46, 42, -119, S },
	{ "b5", 132, 46, -119, S },
	-- high
	{ "h1", -194, 104, -40, S },
	{ "h1S", -190, 104, 50, S },
	{ "h2", -126, 104, -30, S },
	{ "h2N", -110, 98, -118, S },
	{ "h4", 52, 104, -40, S },
	{ "h4S", 40, 106, 76, S },
	{ "h5", 134, 106, -20, S },
	{ "h5S", 124, 106, 60, S },
	{ "h6", 204, 122, 10, S },
	-- claw machine
	{ "claw", -80, 46, 75, S, true },
	{ "clawE", -34, 50, 72, S },
	-- under the helter-skelter, and through its gallery
	{ "hsIn", -10, 19, 52, S },
	{ "hs0", -10, 19, 0, S, true },
	{ "hsOut", -14, 24, -48, S },
	{ "hs1", -10, 117, 0, S, true },
	{ "hsE", 36, 117, 0, S },
	{ "hsW", -58, 117, 0, S },
	-- railway: along the tunnel and over the little town
	{ "r0", 196, 54, -119, S },
	{ "r1", 196, 54, -60, S, true },
	{ "r2", 196, 56, -12, S },
	{ "r3", 196, 68, 34, S },
	-- doll hospital
	{ "arch", -175, 40, -144, S },
	{ "dS", -175, 44, -178, D },
	{ "dW", -208, 62, -224, D },
	{ "dN", -160, 64, -262, D },
	{ "dE", -96, 60, -224, D },
	{ "dHi", -100, 94, -184, D },
	{ "sky", -96, 98, -144, D },
	{ "hatchD", -92, 56, -178, D },
	-- stock room
	{ "hatch", -60, 56, -178, K },
	{ "door", 46, 38, -144, K },
	{ "s1", 46, 44, -184, K },
	{ "s2", -32, 62, -200, K },
	{ "s3", 176, 56, -186, K },
	{ "s4", -34, 78, -300, K },
	{ "s5", 172, 60, -312, K },
	{ "sBack", 46, 72, -322, K },
	{ "court", 46, 78, -276, K },
	{ "sTop", 46, 116, -226, K },
	{ "sHiE", 176, 116, -250, K },
	{ "sHiW", -26, 112, -250, K },
}, {
	{ "fE", "fM", "fDoor", "fC", "lS", "h4S" },
	{ "fM", "fW", "fC", "clawE", "hsIn" },
	{ "fW", "fTillE" },
	{ "fTillE", "fTill", "h1S" },
	{ "fTill", "m1", "m2", "h1S" },
	{ "fDoor", "m3", "r3" },
	{ "fC", "lS", "hsIn", "clawE" },
	{ "m1", "c1S", "m2" },
	{ "m2", "c2S", "claw" },
	{ "m3", "c3S", "r3", "h5" },
	{ "c1S", "c1M" },
	{ "c1M", "c1N", "h1" },
	{ "c1N", "b1", "gapA" },
	{ "c2S", "c2M" },
	{ "c2M", "c2N", "h2" },
	{ "c2N", "b2", "gapA", "gapB" },
	{ "c3S", "c3M" },
	{ "c3M", "c3N", "h5" },
	{ "c3N", "b5" },
	{ "gapB", "pit" },
	{ "claw", "clawE" },
	{ "clawE", "westS" },
	{ "westS", "west" },
	{ "west", "pit" },
	{ "pit", "lN", "b3", "lM" },
	{ "lS", "lM", "h4" },
	{ "lM", "lN", "h4" },
	{ "lN", "b4" },
	{ "b1", "b2", "arch", "h1" },
	{ "b2", "b3", "arch", "h2N" },
	{ "b3", "b4" },
	{ "b4", "b5", "door" },
	{ "b5", "r0", "h5" },
	{ "h1", "h1S", "h2" },
	{ "h2", "h2N", "h1S", "hsW" },
	{ "h2N", "sky" },
	{ "h4", "h5", "hsE", "h4S" },
	{ "h4S", "h5S" },
	{ "h5S", "h5" },
	{ "h5", "h6" },
	{ "h6", "r3" },
	{ "hsIn", "hs0" },
	{ "hs0", "hsOut" },
	{ "hsOut", "pit", "lM" },
	{ "hs1", "hsE", "hsW" },
	{ "r0", "r1" },
	{ "r1", "r2" },
	{ "r2", "r3", "h6", "c3S" },
	{ "arch", "dS" },
	{ "dS", "dW", "dN", "dE", "hatchD" },
	{ "dW", "dN" },
	{ "dN", "dE", "dHi" },
	{ "dE", "hatchD", "dHi" },
	{ "dHi", "sky" },
	{ "hatchD", "hatch" },
	{ "hatch", "s2" },
	{ "door", "s1" },
	{ "s1", "s2", "s3", "sTop" },
	{ "s2", "s4", "sHiW" },
	{ "s3", "s5", "sHiE" },
	{ "s4", "sBack", "sHiW" },
	{ "s5", "sBack", "sHiE" },
	{ "court", "sBack", "s4", "s5" },
	{ "sTop", "sHiE", "sHiW" },
})

ToyStore.Events = {} :: { Types.RoomEvent }

-- Places the operation needs (docs/OPS.md 6 and 8). Every entry is a list; `models` and `gated` stand at the end. ---------
ToyStore.Op = {
	start = { v3(46, 64, 141) },
	enemies = {
		v3(-194, 46, -60), -- canyon 1
		v3(-126, 46, -50), -- canyon 2
		v3(132, 46, -60), -- canyon 3
		v3(-160, 70, -230), -- doll hospital
		v3(196, 56, -118), -- behind the mountain
		v3(-120, 46, -119), -- back lane
	},
	crumbs = { v3(108, 101, -128) }, -- on the ledge beside the shop television
	finish = { v3(20, 60, -80) }, -- between the net and the shutter, the fort behind it
	lights = { v3(90, 98, -14), v3(-84, 98, 34), v3(-160, 98, -86) },
	key = { v3(14, 72, 78) },
	lock = { v3(-10, 42, -132) },
	shutter = { v3(46, 35, -144) },
	turrets = { v3(-14, 62, -240), v3(106, 91, -244), v3(46, 80, -240) },
	gate = { v3(46, 22, -235) },
	core = { v3(46, 28, -276) },
	net = { v3(-34, 98, -72) },

	tower = { v3(46, 44, 30) }, -- the block tower: straight through its middle
	tv = { v3(46, 105, -133) }, -- middle of the screen, facing the launch line (+Z)
	golden = { -- the golden toy, one spot a run; the first four are near a step's place
		v3(-80, 55, 78), -- in the claw machine
		v3(-50, 24, -126), -- behind the ball pit, beside the lock
		v3(-205, 108, -112), -- over the teddies, behind searchlight 3
		v3(46, 50, -318), -- behind the fort
		v3(-126, 32, -80), -- between the two holes in the shelves
		v3(196, 50, -78), -- in the railway tunnel
		v3(-10, 20, 0), -- in the tunnel under the helter-skelter
		v3(-216, 52, -270), -- the dark corner of the doll hospital
	},

	-- More than the table asks for:
	pour = { -- where the balls run when the net bursts: from the pit past the shutter, down the lane to the front window
		v3(-34, 84, -72),
		v3(20, 16, -76),
		v3(50, 4, -30),
		v3(50, 3, 30),
		v3(30, 3, 90),
		v3(20, 3, 134),
	},
	late = { v3(52, 48, -10) }, -- a kinder place to come back in step 3, facing the shutter
	crumbsFort = { v3(46, 104, -252) }, -- his balcony over the fort, step 3
	enemiesStock = { v3(-28, 60, -310), v3(176, 60, -320), v3(176, 100, -220) }, -- once the shutter is up
	rise = { v3(0, 74, 0) }, -- how far Shutter goes up into its box (the parcel hatch's flap is part of it)

	models = {
		Searchlight1 = "Searchlight1", -- part Head turns; pivot at the foot, so it can topple
		Searchlight2 = "Searchlight2", -- topples towards +Z, through ClawRoof into the claw machine
		Searchlight3 = "Searchlight3",
		ShutterLock = "ShutterLock",
		Shutter = "Shutter",
		FortTurret1 = "FortTurret1",
		FortTurret2 = "FortTurret2",
		FortTurret3 = "FortTurret3",
		FortGate = "FortGate",
		FortCore = "FortCore",
		FortShell = "FortShell",
		PitNet = "PitNet",
		BlockTower = "BlockTower", -- not solid; one child Model "Block" per block
		ShopTv = "ShopTv", -- part "Screen" with an empty SurfaceGui "CrumbsShow"
		ShopSign = "ShopSign", -- neon letters, attribute Letter = 1, 2, 3 ... from the street's left, and Lit = its colour; dark until step 1 is done
		ClawMachine = "ClawMachine",
		ClawRoof = "ClawRoof", -- the hatch in its roof
	},
	gated = { { "b4", "door" }, { "door", "s1" }, { "hatchD", "hatch" }, { "hatch", "s2" } },
} :: Types.OpSpots

-- Closed: night and rain outside, blue moonlight through the front window, a few warm pools inside. The ambient stays high
-- (docs/LOOK.md 2.1: Studio is much darker than Blender) and is blue, so the shade is cold and never black.
ToyStore.Mood = {
	clock = 22.63, -- the moon stands where the house's sun stands: it shines in through the front window
	latitude = 82,
	ambient = Color3.new(0.68, 0.74, 0.95), -- judged in Studio: with less the stock room and the fort are black
	outdoor = Color3.new(0.36, 0.44, 0.68),
	sun = Color3.new(0, 0.03, 0.1),
	brightness = 3,
	exposure = 0.7,
	sky = 0.35,
	specular = 0.6,
	fog = 0.22,
	haze = 1.2,
	fogColor = Color3.fromRGB(74, 90, 130),
	bloom = 0.5,
	contrast = 0.14,
	saturation = 0.04,
	tint = Color3.new(0.97, 0.985, 1),
} :: Types.Mood

ToyStore.Spectate = {
	view(S, v3(62, 66, 146), v3(10, 46, -60), 68),
	view(S, v3(-60, 84, -130), v3(20, 70, 160), 68),
	view(S, v3(-194, 60, 60), v3(-200, 40, -80), 66),
	view(D, v3(-90, 76, -166), v3(-190, 34, -270), 66),
	view(K, v3(46, 64, -156), v3(46, 40, -290), 70),
} :: { Types.View }
ToyStore.Menu = { ToyStore.Spectate[1], ToyStore.Spectate[2] } :: { Types.View }

return ToyStore
