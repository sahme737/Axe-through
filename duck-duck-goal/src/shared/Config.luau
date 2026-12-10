--!strict
-- Every tunable number and colour for Duck Duck Goal lives here (game designer owns it).
-- Units are studs and seconds. 1 stud/s is about 1 km/h, so speeds read straight as km/h.

local Config = {}

----------------------------------------------------------------------------------------------------
-- Arena. The pool is a rounded rectangle; goals sit at the two ends of the X axis.
----------------------------------------------------------------------------------------------------
Config.Arena = {
	Origin = Vector3.new(0, 0, 0), -- centre of the water surface
	HalfLength = 140, -- X, goal to goal
	HalfWidth = 95, -- Z
	CornerRadius = 50, -- must be bigger than RampRadius
	FloorDepth = 12, -- pool floor is this far below the water surface
	RampRadius = 36, -- quarter-pipe radius where the floor curves up into the wall
	WallTop = 40, -- height of the wall above the water (the vertical part starts at RampRadius - FloorDepth)
	CeilingHeight = 130, -- invisible lid so the ball can't leave
	PerimeterSegments = 112, -- wall pieces around the pool
	RampSteps = 9, -- pieces along the quarter-pipe profile
	TileSize = 8, -- pool floor grid
	StandRows = 12,
	StandRowDepth = 3.2,
	StandRowRise = 2.4,
}

Config.Goal = {
	MouthRadius = 14,
	ThroatRadius = 6.5,
	Depth = 16, -- funnel length along its axis
	Tilt = 35, -- degrees the mouth leans back from vertical (mouth faces inward and up)
	MouthHeight = 12, -- mouth centre above the water
	InsetFromWall = 16, -- mouth centre distance in from the end wall
	ScoreDepth = 6.5, -- ball centre this deep inside the funnel counts as a goal
	ScoreRadius = 8,
	Segments = 30,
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
	Ramp = Color3.fromRGB(232, 206, 164),
	RampDark = Color3.fromRGB(208, 178, 134),
	Wall = Color3.fromRGB(238, 216, 178),
	Rim = Color3.fromRGB(250, 236, 206),
	Stands = Color3.fromRGB(226, 200, 160),
	Rib = Color3.fromRGB(196, 236, 255),
	Net = Color3.fromRGB(70, 74, 84),
	Sand = Color3.fromRGB(226, 186, 130),
	Rock = Color3.fromRGB(206, 140, 92),
	RockDark = Color3.fromRGB(170, 104, 70),
	GoalOuter = Color3.fromRGB(255, 108, 36),
	GoalInnerRed = Color3.fromRGB(255, 60, 24),
	GoalInnerBlue = Color3.fromRGB(40, 110, 255),
	GoalRimBlue = Color3.fromRGB(70, 150, 255),
	Banner = { Color3.fromRGB(255, 92, 70), Color3.fromRGB(255, 206, 60), Color3.fromRGB(60, 150, 255) },
	Crowd = {
		Color3.fromRGB(255, 214, 40),
		Color3.fromRGB(255, 196, 30),
		Color3.fromRGB(255, 230, 90),
		Color3.fromRGB(240, 80, 60),
		Color3.fromRGB(70, 140, 255),
		Color3.fromRGB(255, 255, 255),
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
	Distance = 22,
	Height = 7,
	LookHeight = 2.5,
	FieldOfView = 78,
	BallCamDefault = true,
	Smooth = 18, -- higher = snappier
	MouseSensitivity = 0.0045,
	BoostFovKick = 8,
}

Config.Effects = {
	RingSize = 6,
	TagMaxDistance = 260,
	CrowdSpacing = 3.6,
	CrowdSpacingTouch = 5.5, -- fewer fans on tablets and phones
	CrowdBounce = 1.6,
}

----------------------------------------------------------------------------------------------------
-- Audio. Ids stay empty until Syed has previewed and approved each sound (see docs/SOUNDS.md).
----------------------------------------------------------------------------------------------------
-- Physics never touches terrain: ducks and the ball are in Bodies, which skips the Default group.
Config.CollisionGroups = { Arena = "Arena", Bodies = "Bodies" }

Config.Water = {
	-- terrain water look (the pool is filled with real terrain water; see ArenaBuilder.fillWater)
	Color = Color3.fromRGB(8, 84, 76), -- deep teal from the trailer
	TerrainTransparency = 0.08,
	TerrainReflectance = 1,
	WaveSize = 0.12,
	WaveSpeed = 12,
	SplashSpeed = 16, -- vertical speed crossing the surface that makes a splash
	ParticleScaleTouch = 0.5, -- particle counts and rates on tablets/phones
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
	Bubble = "", -- assets/textures/bubble.png
	ChevronOverlay = "", -- assets/textures/chevron_overlay.png
	CrowdRow = "", -- assets/textures/crowd_row.png
	DropletStreak = "", -- assets/textures/droplet_streak.png
	FoamChunk = "", -- assets/textures/foam_chunk.png
	FoamPatches = "", -- assets/textures/foam_patches.png
	FoamRing = "", -- assets/textures/foam_ring.png
	LandingDashes = "", -- assets/textures/landing_dashes.png
	NetGrid = "", -- assets/textures/net_grid.png
	PoolTile = "", -- assets/textures/pool_tile.png
	RibReflection = "", -- assets/textures/rib_reflection.png
	RingGlow = "", -- assets/textures/ring_glow.png
	SplashSheet4x4 = "", -- assets/textures/splash_sheet_4x4.png
	SprayMist = "", -- assets/textures/spray_mist.png
	UiRing = "", -- assets/textures/ui_ring.png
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
