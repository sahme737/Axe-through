--!strict
-- Every tunable number and colour for Duck Duck Goal lives here (game designer owns it).
-- Units are studs and seconds. 1 stud/s is about 1 km/h, so speeds read straight as km/h.

local Config = {}

----------------------------------------------------------------------------------------------------
-- Arena. The pool is a rounded rectangle with a vertical edge; a flat deck runs round it, then a
-- glass quarter pipe curves up into the dome. Goals stand on the deck at the two ends of the X axis.
-- See ArenaGeometry for the cross-section.
----------------------------------------------------------------------------------------------------
Config.Arena = {
	Origin = Vector3.new(0, 0, 0), -- centre of the water surface
	HalfLength = 128, -- X, pool edge to pool edge / 2 (goal to goal)
	HalfWidth = 84, -- Z
	CornerRadius = 46,
	FloorDepth = 12, -- pool floor is this far below the water surface
	LipHeight = 1, -- pool edge (and the deck) above the water
	EdgeRampWidth = 5, -- invisible climb-out ramp under the lip: reaches this far into the pool...
	EdgeRampDepth = 2.5, -- ...and starts this far below the water
	CopingWidth = 3, -- grey strip round the lip
	RailRadius = 0.7, -- chrome rail on the coping (visual only, ducks pass through)
	RailOffset = 0.8, -- rail centre, outward from the pool edge
	RailHeight = 1.6, -- rail centre above the water
	DeckWidth = 22, -- flat deck from the pool edge to the foot of the glass
	GlassRadius = 30, -- glass quarter pipe from the deck up to vertical
	GlassWallHeight = 14, -- vertical glass above the quarter pipe
	DomeInset = 70, -- how far the dome curves inward between the vertical glass and the ceiling
	CeilingHeight = 130, -- top of the dome (flat invisible lid) above the water
	CornerSegments = 12, -- pieces per rounded corner for the pool, deck and glass rings
	RampSteps = 9, -- pieces along the glass quarter pipe
	DomeSteps = 6, -- pieces along the dome curve
	TileSize = 8, -- pool floor grid
	FrontWallGap = 2, -- vertical glass -> stand front wall
	FrontWallHeight = 8, -- above the deck; the lower chevron strip runs along its top
	FrontWallThickness = 1.5,
	StandRows = 12, -- per tier (two tiers)
	StandRowDepth = 3.2,
	StandRowRise = 2.6,
	StandCornerSegments = 8,
	WalkwayWidth = 4, -- between the tiers
	WalkwayRise = 4, -- riser at the back of the walkway; the upper chevron strip runs along it
	SectionLength = 25, -- seating section length between stair aisles
	AisleWidth = 3,
	BotMargin = 6, -- bots keep their targets this far in from the foot of the glass
}

Config.Goal = {
	MouthRadius = 14,
	ThroatRadius = 6.5,
	Depth = 16, -- funnel length along its axis
	Tilt = 35, -- degrees the mouth leans back from vertical (mouth faces inward and up)
	MouthHeight = 15.5, -- mouth centre above the water (the lower lip is about 4 above the water)
	EdgeOffset = 10, -- mouth centre distance out from the pool edge (the goal stands on the deck)
	ScoreDepth = 6.5, -- ball centre this deep inside the funnel counts as a goal
	ScoreRadius = 8,
	Segments = 30,
	SparkRate = 120, -- per goal, split over two swirling emitters
	SparkSpin = 90, -- degrees per second the spark emitters orbit the funnel axis (client)
	InnerTransparency = 0.1, -- glowing inner skin, so the rings read
	ShellReflectance = 0.12,
	CageHoops = 4, -- open wire cage behind the funnel
	CageDepth = 4, -- deeper pokes the cage tip through the deck
	CageStruts = 6,
	CageTube = 0.25,
	BaseRadius = 9, -- disc on the deck under the funnel
	BotDunkRange = 45, -- bot attackers jump under a lined-up ball this close to the goal
}

-- Stadium dressing (ArenaBuilder builds it on the server, Crowd adds the fans on each client).
Config.Stadium = {
	GlassTransparency = 0.9, -- faint sheen on the quarter pipe so the ramp reads; the rest is clear
	GlassReflectance = 0.1,
	NetStudsPerTile = 16, -- net_grid.png cell
	NetTransparency = 0.15,
	NetFallbackRings = 5, -- cable rings when the NetGrid texture isn't uploaded yet
	NetCableSize = 0.18,
	Ribs = 16,
	RibSize = 1.2,
	RibHaloSize = 1.9,
	RibHaloTransparency = 0.75,
	RibApexRise = 22, -- ribs meet this far above the ceiling lid
	ChevronLength = 14, -- panel length (studs)
	ChevronHeight = 3,
	ChevronPost = 0.6,
	ChevronStudsPerTileU = 14, -- 4 chevrons per 14 studs
	ChevronTextureTransparency = 0.45,
	CrowdStripHeight = 2.2,
	CrowdStudsPerTileU = 35, -- crowd_row.png has 22 fans per tile, about 1.6 studs each
	CrowdMix = { 0.42, 0.2, 0.14, 0.1, 0.04, 0.06, 0.04 }, -- weights for Config.Colors.Crowd
	CrowdBounce = 1.2, -- studs a crowd strip jumps when cheering
	FanSpacing = 3.6, -- fallback per-fan crowd (tier 1 only) until the CrowdRow texture is uploaded
	FanSpacingTouch = 5.5,
	RoofDepth = 12,
	RoofHeight = 9, -- above the top row
	Flags = 40,
	FlagPoleHeight = 8,
	FlagSize = Vector2.new(3, 2),
	FlagWave = 0.35, -- radians
	FloodlightOffset = 150, -- from the pool edge, at the four corners
	FloodlightHeight = 128, -- head centre above the water
	ChevronTowerHeight = 70,
	ChevronTowerWidth = 14,
	ChevronTowerBaseY = 40,
	ChevronTowerOffset = 148, -- behind the stands at each end
	ChevronTowerZ = 34, -- two per end, either side of the middle
	Mountains = 18,
	MountainDistance = NumberRange.new(350, 600), -- from the pool edge
	MountainHeight = NumberRange.new(150, 260),
	Hills = 14,
	HillDistance = NumberRange.new(250, 330),
	CityTowers = 34,
	CityDistance = NumberRange.new(175, 245),
	CityHeight = NumberRange.new(30, 90),
	Jumbotron = Vector2.new(40, 18),
}

----------------------------------------------------------------------------------------------------
-- Physics (shared by player ducks on their own client and by bots on the server)
----------------------------------------------------------------------------------------------------
Config.Gravity = 100

Config.Duck = {
	Radius = 1.6, -- collision sphere
	Density = 2.0,
	Friction = 0.05,
	Elasticity = 0.3,
	FloatFraction = 0.4, -- share of the body under water when floating still
	WaterDragH = 0.5, -- per second, horizontal, scaled by how submerged
	WaterDragV = 4.0, -- per second, vertical (stops endless bobbing)
	AirDrag = 0.03,
	SwimSpeed = 34,
	SwimAccel = 14, -- how fast we reach SwimSpeed (per second)
	SwimMaxAccel = 260,
	GroundSpeed = 30, -- driving on ramps and deck
	AirControl = 45, -- studs/s^2 of steering while airborne
	TurnRate = 16, -- radians per second the duck turns to face where it's going
	BoostAccel = 190,
	BoostTopSpeed = 82,
	BoostDrain = 33, -- per second (100 lasts about 3 s)
	BoostRegen = 14, -- per second, after RegenDelay
	BoostRegenDelay = 0.6,
	BoostMax = 100,
	JumpSpeed = 46,
	DodgeSpeed = 34, -- second jump in the air: a burst toward the stick direction
	DodgeLift = 12,
	DodgeWindow = 1.5, -- seconds after leaving the water when the dodge is allowed
	DiveAccel = 270, -- pushes down while Dive is held in water
	MaxDiveDepth = 10.5, -- can't push below this depth (floor is 12)
	UnderwaterSpeed = 30,
	MaxSpeed = 120, -- hard cap
	GroundProbe = 2.3, -- ray length below the centre that counts as standing on something
}

Config.Ball = {
	Radius = 5.5,
	Density = 0.06,
	Friction = 0.25,
	Elasticity = 0.72,
	FloatFraction = 0.22,
	WaterDragH = 0.35,
	WaterDragV = 2.2,
	AirDrag = 0.015,
	MaxSpeed = 170,
	SpawnHeight = 18,
	-- Extra kick on contact, on top of normal physics, so hits feel punchy.
	HitMultiplier = 0.55,
	HitLift = 0.18,
	HitMinSpeed = 3,
	HitCooldown = 0.15,
	TouchRange = 0.8, -- added to the two radii
	MaxHitSpeed = 100, -- relative speed used for the extra kick is capped here (anti-exploit)
	StuckTime = 8, -- seconds nearly still before the ball is dropped at the centre again
}

----------------------------------------------------------------------------------------------------
-- Match rules and scoring
----------------------------------------------------------------------------------------------------
Config.Match = {
	TeamSize = 3,
	Length = 180, -- seconds
	CountdownTime = 3,
	GoalCelebration = 4,
	ResultsTime = 10,
	MercyGoals = 0, -- 0 = off
	KickoffSpots = { -- blue side (negative X); red mirrors it
		Vector3.new(-70, 0, 0),
		Vector3.new(-85, 0, -38),
		Vector3.new(-85, 0, 38),
	},
	OutOfBoundsMargin = 12,
}

Config.Points = {
	Goal = 100,
	Assist = 50,
	Save = 50,
	Shot = 10,
	Touch = 2,
	AssistWindow = 5, -- seconds
	ShotLookahead = 2.2, -- seconds of predicted flight checked for "on target"
}

export type TeamInfo = { Name: string, Color: Color3, Dark: Color3, Sign: number }
Config.Teams = {
	Blue = { Name = "BLUE", Color = Color3.fromRGB(46, 128, 255), Dark = Color3.fromRGB(24, 70, 170), Sign = -1 },
	Red = { Name = "RED", Color = Color3.fromRGB(255, 72, 72), Dark = Color3.fromRGB(170, 30, 30), Sign = 1 },
} :: { [string]: TeamInfo }

----------------------------------------------------------------------------------------------------
-- Bots
----------------------------------------------------------------------------------------------------
Config.Bots = {
	Names = {
		"Mallardonna",
		"Duck Duck Goose",
		"Quackles Darwin",
		"Puddles",
		"Sir Quacksalot",
		"Captain Paddle",
		"Waddles",
		"Bubbles",
		"Drake Splash",
		"Feathers",
	},
	ThinkRate = 0.1, -- seconds between decisions
	ApproachOffset = 3, -- studs behind the ball when lining up a shot
	BoostDistance = 30, -- boost when the target is farther than this
	JumpReach = 10, -- horizontal distance to try a jump at a high ball
	KeeperDistance = 20, -- keeper waits this far out from its goal
	ClearRadius = 45, -- keeper attacks the ball when it's this close to the goal
	Mistake = 0.12, -- 0..1, random aim error
}

----------------------------------------------------------------------------------------------------
-- Look
----------------------------------------------------------------------------------------------------
Config.Colors = {
	Water = Color3.fromRGB(38, 196, 186),
	WaterDeep = Color3.fromRGB(20, 128, 140),
	PoolTile = Color3.fromRGB(44, 120, 122),
	PoolGrout = Color3.fromRGB(30, 92, 96),
	-- stadium (sampled from the trailer, GRAPHICS_SPEC palette)
	Deck = Color3.fromRGB(196, 172, 136), -- sandy concrete, a little less orange than #C9A57A under the warm sun
	DeckTrim = Color3.fromRGB(176, 142, 102), -- groove at the foot of the glass
	Coping = Color3.fromRGB(110, 106, 102), -- #6E6A66
	Rail = Color3.fromRGB(217, 210, 202), -- #D9D2CA chrome
	Glass = Color3.fromRGB(221, 246, 248), -- #DDF6F8, a faint sheen on the quarter pipe
	Net = Color3.fromRGB(74, 68, 70), -- #4A4446 dome cables
	Rib = Color3.fromRGB(191, 244, 248), -- #BFF4F8 white-hot rib core
	RibHalo = Color3.fromRGB(57, 212, 220), -- #39D4DC cyan halo
	FrontWall = Color3.fromRGB(216, 190, 152), -- #D8BE98
	Tread = Color3.fromRGB(230, 210, 172), -- #E6D2AC seats / steps
	Riser = Color3.fromRGB(207, 182, 132), -- #CFB684 step fronts
	Aisle = Color3.fromRGB(236, 222, 194),
	Wall = Color3.fromRGB(222, 204, 173), -- stand back wall
	Roof = Color3.fromRGB(240, 234, 222),
	Chevron = { -- panel base colours, in order round the stadium
		Color3.fromRGB(226, 211, 92), -- #E2D35C yellow
		Color3.fromRGB(74, 154, 208), -- #4A9AD0 blue
		Color3.fromRGB(224, 87, 58), -- #E0573A red
	},
	ChevronPost = Color3.fromRGB(21, 16, 18), -- #151012
	Flags = {
		Color3.fromRGB(224, 87, 58),
		Color3.fromRGB(74, 154, 208),
		Color3.fromRGB(226, 211, 92),
		Color3.fromRGB(255, 255, 255),
	},
	Floodlight = Color3.fromRGB(240, 242, 246), -- truss and head
	LightTowerGlow = Color3.fromRGB(127, 230, 240), -- #7FE6F0 chevron light towers
	LightTowerBacking = Color3.fromRGB(221, 246, 248),
	Sand = Color3.fromRGB(214, 190, 150),
	Mountain = Color3.fromRGB(168, 151, 136), -- #A89788
	MountainDark = Color3.fromRGB(140, 125, 112), -- #8C7D70
	Hill = Color3.fromRGB(188, 161, 122), -- #BCA17A
	HillDark = Color3.fromRGB(149, 131, 92), -- #95835C
	City = { Color3.fromRGB(215, 195, 168), Color3.fromRGB(205, 182, 150), Color3.fromRGB(226, 210, 186) },
	GoalOuter = Color3.fromRGB(245, 89, 42), -- #F5592A
	GoalInnerRed = Color3.fromRGB(254, 76, 13),
	GoalInnerBlue = Color3.fromRGB(43, 107, 255), -- #2B6BFF
	GoalRimBlue = Color3.fromRGB(62, 140, 255), -- #3E8CFF
	GoalBase = Color3.fromRGB(90, 80, 80), -- #5A5050
	GoalCage = Color3.fromRGB(200, 196, 192), -- #C8C4C0
	Crowd = { -- weights in Config.Stadium.CrowdMix
		Color3.fromRGB(246, 214, 52), -- #F6D634
		Color3.fromRGB(240, 196, 40),
		Color3.fromRGB(84, 120, 220), -- #5478DC
		Color3.fromRGB(232, 88, 54), -- #E85836
		Color3.fromRGB(250, 140, 60),
		Color3.fromRGB(245, 240, 230),
		Color3.fromRGB(240, 150, 170),
	},
	DuckBody = {
		Color3.fromRGB(214, 236, 60), -- the trailer's yellow-green
		Color3.fromRGB(255, 214, 40),
		Color3.fromRGB(246, 70, 70),
		Color3.fromRGB(214, 92, 220),
		Color3.fromRGB(255, 150, 40),
		Color3.fromRGB(80, 220, 120),
		Color3.fromRGB(90, 190, 255),
	},
	Beak = Color3.fromRGB(255, 140, 30),
	BallPanels = {
		{ Color3.fromRGB(240, 50, 50), Color3.fromRGB(255, 206, 40), Color3.fromRGB(40, 90, 230) },
		{ Color3.fromRGB(255, 120, 30), Color3.fromRGB(255, 220, 60), Color3.fromRGB(240, 60, 60) },
	},
}

-- Cosmetic toppers the bots wear (and players get one at random until the shop exists).
Config.Hats = { "None", "Mohawk", "Goggles", "PirateHat", "Mohawk", "Goggles" }

Config.Camera = {
	-- trailer framing (graphics spec 13): eye ~6 studs up, ~25 back, ~59 deg vertical FOV
	Distance = 25,
	Height = 6,
	LookHeight = 3, -- free cam orbit point above the duck
	BallCamAim = 6.5, -- ball cam look point above the duck (plus the reach toward the ball)
	FieldOfView = 62,
	BallCamDefault = true,
	Smooth = 18, -- higher = snappier
	MouseSensitivity = 0.0045,
	BoostFovKick = 6,
}

-- HUD look (graphics spec 12). Sizes are pixels at 1280x720 (the HUD's UIScale handles other
-- screens). TextSizes are the trailer's; no text is drawn smaller than MinTextSize (project rule
-- until the phone pass; set it to 0 to see the trailer's exact sizes).
Config.Hud = {
	MinTextSize = 15,
	FlashLead = 0.15, -- the goal's white flash starts this long before the kickoff cut
	Navy = Color3.fromRGB(46, 51, 82), -- #2E3352
	NavyTransparency = 0.12,
	Chip = Color3.fromRGB(35, 41, 80), -- #232950
	BlueBox = { Color3.fromRGB(118, 171, 253), Color3.fromRGB(79, 143, 245) },
	RedBox = { Color3.fromRGB(254, 142, 155), Color3.fromRGB(240, 108, 124) },
	BlueDot = Color3.fromRGB(79, 139, 255),
	RedDot = Color3.fromRGB(255, 90, 110),
	BoostDisc = { Color3.fromRGB(42, 72, 168), Color3.fromRGB(20, 54, 129) }, -- centre, edge
	BoostCharge = Color3.fromRGB(246, 155, 68), -- #F69B44
	BoostActive = Color3.fromRGB(58, 168, 255), -- #3AA8FF
	Dunck = Color3.fromRGB(253, 201, 82), -- #FDC952
	DunckShadow = Color3.fromRGB(90, 58, 85), -- #5A3A55
	BluePill = { Color3.fromRGB(134, 179, 245), Color3.fromRGB(69, 135, 236) },
	RedPill = { Color3.fromRGB(255, 154, 166), Color3.fromRGB(240, 86, 106) },
	OrangePill = { Color3.fromRGB(255, 190, 110), Color3.fromRGB(245, 120, 40) },
	Badge = Color3.fromRGB(206, 182, 103), -- #CEB667
	FeedKind = Color3.fromRGB(217, 210, 192),
	FeedDetail = Color3.fromRGB(200, 204, 216),
	TextSizes = {
		Clock = 26,
		ScoreNumber = 22,
		TeamLabel = 12,
		Tag = 11,
		BoostNumber = 27,
		BoostWord = 10,
		Feed = 12,
		FeedSmall = 11,
		Hint = 13,
		HintKey = 11,
		Dunck = 140,
		ScoresPill = 20,
		Sub = 16,
		Countdown = 140,
	} :: { [string]: number },
}

Config.Effects = {
	RingSize = 8, -- team ring diameter on the water (about 2.6x the duck's width)
	TagMaxDistance = 260,
	-- indicators (graphics spec 11)
	RingColors = { Blue = Color3.fromRGB(89, 201, 239), Red = Color3.fromRGB(240, 140, 140) },
	RingBrightness = 1.5,
	LandingSize = 18, -- ball landing circle diameter (about 1.6x the ball)
	LandingSpin = 0.8, -- radians per second
	LandingTransparency = 0.05,
	Tag = {
		Background = Color3.fromRGB(46, 51, 82), -- navy pill #2E3352
		BackgroundTransparency = 0.12,
		DotColors = { Blue = Color3.fromRGB(79, 139, 255), Red = Color3.fromRGB(255, 90, 110) },
		StrokeThickness = 1.5,
		StrokeTransparency = 0.2,
		StudsPerChar = 0.34, -- billboard width grows with the name, in studs at distance
		MinStuds = 3,
		MaxStuds = 8,
		HeightStuds = 0.8, -- plus 10 px, so near tags are big and far tags keep a minimum size
		TextMin = 12,
		TextMax = 28,
		Offset = 5.2, -- studs above the duck's centre
	},
	-- underwater: terrain water draws its own teal fog, so this is only a light touch (spec 3)
	Underwater = {
		Tint = Color3.fromRGB(216, 242, 240),
		Saturation = -0.05,
		Contrast = 0.05,
		Brightness = 0,
		Blur = 2, -- 0 = no blur
	},
	-- fake blob shadows on the water under ducks and the ball (spec 1.6)
	Shadow = {
		Color = Color3.fromRGB(11, 59, 54),
		Lift = 0.1, -- above the water surface
		TransparencyNear = 0.35, -- body touching the water
		TransparencyFar = 0.8, -- body FadeHeight studs up
		FadeHeight = 30,
		HideHeight = 70, -- no shadow above this
		SizeScale = 1.1, -- x body diameter
		Stretch = 1.4, -- along the sun direction
		Offset = 0.5, -- x height, pushed away from the sun
	},
	-- goal: chevron banner panels (CollectionService tag "ChevronPanel") flash white (spec 5.3)
	ChevronFlash = {
		Tag = "ChevronPanel",
		TextureName = "Chevrons",
		Whiten = 0.8, -- panel colour lerp toward white
		In = 0.12,
		Hold = 1.5,
		Out = 0.6,
	},
}

----------------------------------------------------------------------------------------------------
-- Audio. Ids stay empty until Syed has previewed and approved each sound (see docs/SOUNDS.md).
----------------------------------------------------------------------------------------------------
-- Physics never touches terrain: ducks and the ball are in Bodies, which skips the Default group.
Config.CollisionGroups = { Arena = "Arena", Bodies = "Bodies" }

Config.Water = {
	-- terrain water look (the pool is filled with real terrain water; see ArenaBuilder.fillWater)
	Color = Color3.fromRGB(6, 80, 64), -- deep green-teal from the trailer (tuned in Studio)
	TerrainTransparency = 0,
	TerrainReflectance = 0.5,
	WaveSize = 0.12,
	WaveSpeed = 12,
	SplashSpeed = 16, -- vertical speed crossing the surface that makes a splash
	ParticleScaleTouch = 0.5, -- particle counts and rates on tablets/phones
	-- spray look (graphics spec 2): sun-lit, never glowing, never pure white
	SprayColorA = Color3.fromRGB(234, 246, 246), -- #EAF6F6
	SprayColorB = Color3.fromRGB(207, 232, 232), -- #CFE8E8
	FoamColor = Color3.fromRGB(242, 244, 238), -- #F2F4EE, warm off-white
	StreakSquash = 1.6, -- stretches droplet streaks along their velocity
	Splash = { -- crown splash (2.1); sizes scale by power^0.5
		SheetSize = { 6, 13 },
		BallSheetSize = { 9, 16 },
		SheetLifetime = NumberRange.new(0.75, 0.9),
		Drops = 18, -- + DropsPerPower * power
		DropsPerPower = 30,
		DropSize = { 0.6, 0.25 },
		DropSpeed = NumberRange.new(25, 55),
		Mist = 2, -- + MistPerPower * power
		MistPerPower = 2,
		RingSize = { 3, 10 },
		BallRingSize = { 6, 18 },
		BallColumn = 25, -- tall narrow streaks when the ball drops in (2.2)
	},
	Wake = { MinSpeed = 6, RatePerSpeed = 0.6, MaxRate = 30, RippleEvery = 0.25, IdleRippleEvery = 1.1 },
	Bow = { MinSpeed = 28, RatePerSpeed = 2, MaxRate = 60 },
	Tail = { StreakRate = 140, MistRate = 40 }, -- boost rooster tail (2.4)
	BallTrail = { MinSpeed = 60, Lifetime = 0.15, Transparency = 0.6, LightEmission = 0.3 }, -- 2.7
	-- foam islands on the surface (1.4); skipped until Config.Textures.FoamPatches has an id
	Foam = {
		Lift = 0.12, -- above Geo.WaterY (raise to 0.2 if the waves hide it)
		Margin = 2, -- foam stays where ArenaGeometry.signedDistance < -Margin
		Color = Color3.fromRGB(238, 241, 232), -- #EEF1E8
		Tile = 48, -- studs per texture tile (top and bottom layers)
		TopTransparency = 0.55, -- tuned in Studio: sparse islands like the trailer
		BottomTransparency = 0.6,
		SparseTile = 96, -- second, sparser top layer so the repeat doesn't show
		SparseTransparency = 1, -- 1 skips the sparse layer (it made the foam too dense)
		Drift = Vector2.new(0.6, 0.35), -- studs per second (the sparse layer drifts the other way)
	},
}

----------------------------------------------------------------------------------------------------
-- Smooth meshes (tools/meshgen -> assets/meshes). Paste each piece's asset id after the one-time
-- Studio import; a model switches from its part-built fallback once all its pieces have ids.
----------------------------------------------------------------------------------------------------
Config.Meshes = {
	Scale = 1, -- SpecialMesh scale (the OBJs are in studs)
	Reflectance = 0.06,
	Yaw = 180, -- degrees; the 3D Importer (World Forward = Front) stored the meshes turned 180 about Y
	Ids = {
		DuckBody = "106050592590179",
		DuckWings = "71601388632677",
		DuckBeak = "125188108183319",
		DuckEyeWhites = "105858579735721",
		DuckPupils = "126775921581045",
		DuckEyeShine = "84326520375345",
		HatMohawk = "134584884147456",
		HatGogglesStrap = "110871820575604",
		HatGogglesLenses = "78269797768324",
		HatPirate = "92911044288095",
		HatPirateSkull = "104794022817622",
		BallPanelA = "103612179617643",
		BallPanelB = "77045179385100",
		BallPanelC = "74167345081769",
		BallPanelWhite = "82732935997716",
		BallCap = "138513618194948",
		GoalShell = "75139067985801",
		GoalRim = "126972615946958",
		GoalInner = "124951615827341",
		GoalRings = "72756407613428",
		GoalBack = "87874396160110",
		ChevronPanel = "98889551764464",
		ChevronArrows = "132210212957271",
		FloodlightHead = "82250524542999",
		FloodlightLamps = "131033069765219",
		CrowdDuck = "72799835132580",
	} :: { [string]: string },
}

----------------------------------------------------------------------------------------------------
-- Generated textures (tools/texgen -> assets/textures), uploaded once in Studio. Use
-- Config.texture(name, fallback): it returns "rbxassetid://<id>" once the id is filled in, else the
-- built-in fallback so nothing breaks before the upload.
----------------------------------------------------------------------------------------------------
Config.Textures = {
	Bubble = "110948753872078", -- assets/textures/bubble.png
	ChevronOverlay = "98037025343938", -- assets/textures/chevron_overlay.png
	CrowdRow = "101839248602044", -- assets/textures/crowd_row.png
	DropletStreak = "97472055733141", -- assets/textures/droplet_streak.png
	FoamChunk = "127108773169561", -- assets/textures/foam_chunk.png
	FoamPatches = "126399201139437", -- assets/textures/foam_patches.png
	FoamRing = "133735862636342", -- assets/textures/foam_ring.png
	LandingDashes = "95515526264628", -- assets/textures/landing_dashes.png
	NetGrid = "106396854437924", -- assets/textures/net_grid.png
	PoolTile = "81713882610782", -- assets/textures/pool_tile.png
	RibReflection = "95179517456863", -- assets/textures/rib_reflection.png
	RingGlow = "113034268735635", -- assets/textures/ring_glow.png
	SplashSheet4x4 = "136871338346863", -- assets/textures/splash_sheet_4x4.png
	SprayMist = "85387299513650", -- assets/textures/spray_mist.png
	UiRing = "103272283321681", -- assets/textures/ui_ring.png
} :: { [string]: string }

function Config.texture(name: string, fallback: string): string
	local id = Config.Textures[name]
	local n = if id then string.match(id, "%d+") else nil
	return if n then "rbxassetid://" .. n else fallback
end

Config.Sounds = {
	Splash = { Id = "", Volume = 0.6 },
	BigSplash = { Id = "", Volume = 0.8 },
	BallHit = { Id = "", Volume = 0.7 },
	BallHitHard = { Id = "", Volume = 0.9 },
	Boost = { Id = "", Volume = 0.4 }, -- looped while boosting
	Jump = { Id = "", Volume = 0.5 },
	Quack = { Id = "", Volume = 0.6 },
	Goal = { Id = "", Volume = 1 },
	CrowdLoop = { Id = "", Volume = 0.35 }, -- looped
	CrowdCheer = { Id = "", Volume = 0.9 },
	Countdown = { Id = "", Volume = 0.7 },
	Whistle = { Id = "", Volume = 0.8 },
	Underwater = { Id = "", Volume = 0.5 }, -- looped while the camera is under water
}
Config.Music = { Id = "", Volume = 0.3 }

return Config
