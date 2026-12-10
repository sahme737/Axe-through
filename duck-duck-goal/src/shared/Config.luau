--!strict
-- Every tunable number and colour for Duckball lives here (game designer owns it).
-- Units are studs and seconds. 1 stud/s is about 1 km/h, so speeds read straight as km/h.

local Config = {}

----------------------------------------------------------------------------------------------------
-- Arena. A rounded-rectangle pool, deep, its tiled walls curving into the floor like a bowl. Right
-- at the pool edge (grey coping + chrome rail) a solid sand-coloured quarter pipe rises from the
-- water to vertical and ends at the stand front wall (chevron strip on top); a glass dome with a
-- cable net and glowing ribs arches over everything from there. No flat deck: ducks swim out
-- and ride up the wall. Goals hang on the slope at the two ends of the X axis. See ArenaGeometry.
----------------------------------------------------------------------------------------------------
Config.Arena = {
	Origin = Vector3.new(0, 0, 0), -- centre of the water surface
	HalfLength = 128, -- X, pool edge to pool edge / 2 (goal to goal)
	HalfWidth = 84, -- Z
	CornerRadius = 46,
	FloorDepth = 24, -- pool floor is this far below the water surface
	BowlRadius = 10, -- underwater, the tiled wall curves into the floor with this radius
	BowlSteps = 3, -- pieces along that curve
	LipHeight = 0.8, -- pool edge (coping, foot of the curved wall) above the water
	EdgeRampWidth = 5, -- invisible climb-out ramp under the lip: reaches this far into the pool...
	EdgeRampDepth = 2.5, -- ...and starts this far below the water
	SkirtDrop = 5, -- invisible skirt from the ramp's pool edge slopes down to the wall this much lower
	CopingWidth = 2.5, -- grey band at the foot of the curved wall (part of the same curve)
	RailRadius = 0.7, -- chrome rail on the coping (visual only, ducks pass through)
	RailOffset = 0.6, -- rail centre, outward from the pool edge
	RailHeight = 1.7, -- rail centre above the water
	WallRadius = 24, -- solid sand quarter pipe from the pool edge up to vertical
	WallHeight = 4, -- vertical sand wall above the quarter pipe; its top is the stand front wall top
	WallSteps = 8, -- pieces along the quarter pipe
	GlassWallHeight = 14, -- vertical glass above the sand wall before the dome curves in
	DomeInset = 70, -- how far the dome curves inward between the vertical glass and the ceiling
	CeilingHeight = 130, -- top of the dome (flat invisible lid) above the water
	CornerSegments = 10, -- pieces per rounded corner for the pool, wall and glass rings
	DomeSteps = 6, -- pieces along the dome curve
	TileSize = 8, -- pool floor grid
	FloorStripes = 5, -- light-blue lane lines along X on the pool floor
	FloorStripeWidth = 1.4,
	FloorStripeInset = 16, -- stripes stop this far from the end walls
	FrontWallThickness = 1.5,
	StandRows = 12, -- per tier (two tiers)
	StandRowDepth = 3.2,
	StandRowRise = 2.6,
	StandCornerSegments = 8,
	WalkwayWidth = 4, -- between the tiers
	WalkwayRise = 4, -- riser at the back of the walkway; the upper chevron strip runs along it
	SectionLength = 25, -- seating section length between stair aisles
	AisleWidth = 3,
	BotMargin = 6, -- bots keep their targets this far in from the pool edge
	-- Boost strips: glowing blue chevron strips running up the curved wall at the four corners
	-- (trailer 0.3 s, 1 s, 6-7 s; clip 2 at 23-26 s shows them flanking each goal). A duck on one is
	-- raced down the wall and out into the pool (DuckPhysics reads Speed and Accel; Geo.boostStripAt gives the direction).
	BoostStrips = {
		Spots = { -- outline piece (2/4/6/8 are the corners) and fraction along it
			{ Piece = 2, F = 0.5 },
			{ Piece = 4, F = 0.5 },
			{ Piece = 6, F = 0.5 },
			{ Piece = 8, F = 0.5 },
		},
		Width = 10, -- studs across
		Reach = 3, -- catch band in front of the strip's foot (the water there gives no push now)
		Speed = 90, -- studs/s target along the strip, down the wall and out into the pool (was 60)
		Accel = 200, -- studs/s^2 push while below Speed (was 120)
		-- the ball rides the strips too (Ball.luau): its centre sits a radius off the wall, so it is
		-- caught that much further out
		BallSpeed = 95,
		BallAccel = 220,
		BallCooldown = 1.5, -- seconds the ball ignores strips after leaving one
		Chevrons = 9, -- V marks on the sand wall part of a strip...
		GlassChevrons = 5, -- ...and more up the glass above it (visual only)
		PointDown = true, -- the trailer's marks are "V" (pointing down); false flips them to "^"
	},
}

Config.Goal = {
	MouthRadius = 17, -- was 14: Syed found scoring far too hard (Dec 9)
	ThroatRadius = 7.5,
	Depth = 16, -- funnel length along its axis
	Tilt = 30, -- degrees the mouth faces above horizontal (inward and up)
	MouthHeight = 19, -- mouth centre above the water; the lower lip is about 4.3 above the water
	EdgeOffset = 1, -- mouth centre distance out from the pool edge: the lower lip hangs over the
	-- water and the throat rests on the curved wall
	ScoreDepth = 6.5, -- ball centre this deep inside the funnel counts as a goal
	ScoreRadius = 9.5,
	SwallowTime = 1.0, -- on a goal the ball is drawn down the funnel into the throat over this long
	SwallowExtra = 3, -- studs past the throat it ends up (out of sight inside the funnel)
	SwallowSpin = 9, -- radians it spins while being swallowed
	SwallowMaxEntry = 40, -- studs/s: cap on the incoming speed along the funnel axis it keeps
	Segments = 30,
	-- suction: the throat sucks water in, and a ball near the mouth with it
	SuctionRadius = 32, -- from the mouth centre
	SuctionAccel = 260, -- studs/s^2 at the mouth centre, fading to 0 at SuctionRadius
	SuctionLift = 120, -- extra upward pull (same fade) on a ball below the mouth, so one rolling up
	-- on the water in front of a goal gets lifted over the lip instead of stalling against it
	SuctionCone = 62, -- degrees off the funnel axis, measured from the throat; wide enough to reach the water in front of the lip
	SparkRate = 110, -- per stream (SparkStreams of them per goal swirl into the throat)
	SparkStreams = 3,
	GlitterRings = 8, -- orbiting glitter emitters spread over the inner surface
	GlitterRate = 35, -- per ring
	-- (how many of these run, and how fast, depends on the graphics tier: Config.Quality)
	WaterRate = 400, -- per suction water stream (3 in front of the mouth, spiralling in); was 40, Syed wants a jetstream (400 is the engine cap)
	WaterSize = { 1.7, 0.6 }, -- suction droplet streak size, start and end (was 0.55, 0.15)
	SparkSpin = 90, -- degrees per second the spark emitters orbit the funnel axis (client)
	SparkleScroll = 6, -- studs per second the sparkle texture on the inner skin flows inward
	SparkleSegments = 12, -- inner skin pieces carrying the sparkle texture
	InnerTransparency = 0.1, -- glowing inner skin, so the rings read
	ShellReflectance = 0.12,
	LightBrightness = 1.5, -- glow light in each funnel (was 3: it stained the water red)
	LightRange = 24, -- was 34
	CageHoops = 4, -- open wire cage behind the funnel
	CageDepth = 4,
	CageStruts = 6,
	CageTube = 0.25,
	BaseRadius = 9, -- orange ring on the curved wall under the funnel
	InnerLighten = 0.14, -- inner skin colour blended this far toward white, so the funnel stands out
	-- water rings flowing into the throat (client, Crowd; mesh GoalWaveRing), and the foam streak
	-- texture (Config.Textures.GoalFoam) that scrolls inward over the inner skin
	Waves = {
		Count = 10,
		Speed = 9, -- studs per second along the axis
		Reach = 0.92, -- fraction of Depth the rings travel before they vanish
		Inset = 0.25, -- studs inside the inner skin
		Spin = 0.6, -- radians per second (the ring's wavy edge turns)
		Wobble = 0.03, -- radians of tilt wobble
		MinTransparency = 0.08,
		ColorRed = Color3.fromRGB(255, 236, 200),
		ColorBlue = Color3.fromRGB(220, 240, 255),
	},
	FoamScroll = 14, -- studs per second the foam streaks flow inward
	FoamTransparency = 0.15,
	-- Syed (Dec 10): the suction must read strongly, like water rushing into a drain. Streams of
	-- scrolling foam-water (Beams, client, Crowd) pour over the whole lip and spiral down to the
	-- throat, and a sheet of water is pulled up off the pool surface into the lower lip.
	Inflow = {
		-- Syed (Dec 10, 5 PM): "need a lot more water ... like a jetstream", so the streams overlap into
		-- solid sheets (then "maybe 5x more": counts x2, widths x1.6, near-opaque body): each stream is a translucent water body plus foam scrolling on top of it
		Inner = 110, -- streams around the lip down the inside of the funnel (kept wholly inside it)
		Outer = 0, -- streams pulled up off the pool surface into the lower lip (off: Syed wants the water strictly inside the goal)
		Spiral = 0.6, -- radians each inner stream turns on its way down (a whirlpool twist)
		Speed = 2.4, -- texture tiles per second (the water's flow speed)
		TileLength = 8, -- studs per texture tile
		InnerWidth = { 7, 4.5 }, -- at the lip, at the throat
		OuterWidth = { 20, 12 }, -- on the pool, at the lip
		OuterReach = { 6, 20 }, -- studs out from the lip where the outer streams start (nearest, farthest)
		OuterSpread = 42, -- studs wide across the pool in front of the goal
		Transparency = 0, -- foam layer (the foam texture's own alpha does the rest)
		LightEmission = 0.3,
		Color = Color3.fromRGB(240, 252, 255),
		BodyTransparency = 0.08, -- solid water layer under the foam
		BodyColor = Color3.fromRGB(120, 205, 240),
		TierShare = { 0.1, 0.35, 1 }, -- share of the streams shown on Low, Medium, High (Quality.level); Low kept light for phones
	},
}

-- wave 2 (P4): a defender of a goal who touches the ball within SuctionGraceRadius of its mouth
-- turns that goal's suction off for SuctionGrace seconds, so a clearance isn't sucked back in (Ball.luau)
Config.Goal.SuctionGrace = 0.6

-- Goal whirlpool (Syed picked option B "Heavy whirlpool", Dec 11): a body of lighter team-coloured
-- water lining the whole funnel with foam arms twisting into the throat. Client only (GoalWater
-- controller): a few textured MeshPart shells that fit just inside the collision cone and only ever
-- SPIN about the funnel axis (the spiral textures then read as water running inward), plus a modest
-- inward spray. It replaces the old goal water (Config.Goal.Inflow streams, Waves rings, the foam and
-- sparkle sheets, the spark / glitter / suction emitters) as soon as its four meshes
-- (Config.Meshes.Ids) and its looks (src/shared/Looks/Goal*.model.json map ids, then LooksUploaded =
-- true below) are in; until then the old goal FX stay exactly as they were. Meshes: tools/meshgen/goalwater.py; textures:
-- tools/blender/goal/game_textures.py. One texture set serves both teams: the maps are white / grey
-- and the part colours below tint them.
export type WhirlpoolLayer = {
	Mesh: string, -- Config.Meshes.Ids key
	Look: string, -- SurfaceAppearance in Shared.Looks ("" = the one Config.Meshes.Pbr names for the mesh)
	Turns: number, -- turns per second about the funnel axis (negative = the other way)
	Paint: string, -- "Body" (part colour = BodyBlend), "Foam" (look tinted by Foam colour) or "Throat"
}
export type WhirlpoolTier = {
	Layers: { string }, -- Whirlpool.Layers keys built at this graphics tier
	SprayRate: number, -- particles per second per spray emitter (0 = no spray)
	Burst: number, -- particles each spray emitter throws when a goal is scored
}
Config.Goal.Whirlpool = {
	Enabled = true, -- false = keep the old goal FX even with the assets uploaded
	Meshes = { "GoalWaterBody", "GoalFoamArms", "GoalLipFoam", "GoalThroat" },
	-- Set true by hand once the map ids are pasted into ALL five looks: src/shared/Looks/
	-- GoalWaterBody, GoalWaterLow, GoalFoamArms, GoalLipFoam and GoalThroat .model.json. While it is
	-- false the old goal FX stay, even with the four mesh ids filled in (so pasting only the mesh ids
	-- can never show untextured shells). A script never reads a look's maps to find this out.
	LooksUploaded = true,
	-- the meshes could not be loaded in time (a slow phone): GoalWater tries again after RetryEvery
	-- seconds, doubling up to RetryMax, and builds the water as soon as they are in
	RetryEvery = 5,
	RetryMax = 60,
	RetryRounds = 10, -- then it gives up for this session (the goal keeps no whirlpool and no spray)
	-- +1 or -1: which way the shells turn. The water must travel INTO the throat; if it climbs out
	-- in Studio (a mirrored import), flip this
	Direction = 1,
	Layers = {
		-- opaque water: the map's alpha lays white crests and the dark throat over the part colour
		Body = { Mesh = "GoalWaterBody", Look = "", Turns = 0.33, Paint = "Body" },
		-- Low tier: the same shell wearing body + foam arms + lip foam baked into one opaque map
		Baked = { Mesh = "GoalWaterBody", Look = "GoalWaterLow", Turns = 0.33, Paint = "Body" },
		Foam = { Mesh = "GoalFoamArms", Look = "", Turns = 0.67, Paint = "Foam" }, -- alpha blended
		Lip = { Mesh = "GoalLipFoam", Look = "", Turns = -0.33, Paint = "Foam" }, -- alpha blended, top 40% only
		Throat = { Mesh = "GoalThroat", Look = "", Turns = 1, Paint = "Throat" }, -- opaque
	} :: { [string]: WhirlpoolLayer },
	-- by graphics tier (Quality.level): Low, Medium, High. At most two alpha-blended shells ever
	-- overlap (Foam and Lip, High only); the body and the throat are opaque
	Tiers = {
		{ Layers = { "Baked" }, SprayRate = 0, Burst = 0 },
		{ Layers = { "Body", "Foam", "Throat" }, SprayRate = 12, Burst = 6 },
		{ Layers = { "Body", "Foam", "Lip", "Throat" }, SprayRate = 25, Burst = 12 },
	} :: { WhirlpoolTier },
	BodyBlend = 0.35, -- water colour = the goal's inner colour blended this far toward white
	ThroatDarken = 0.8, -- throat colour = the inner colour blended this far toward black
	FoamRed = Color3.fromRGB(255, 249, 240), -- foam tint on the orange goal (multiplies the white map)
	FoamBlue = Color3.fromRGB(242, 251, 255),
	-- a goal scored in this funnel: the whirlpool races for a moment and the spray bursts
	SurgeBoost = 2.6, -- spin speed x this, easing back over SurgeTime
	SurgeTime = 1.4,
	-- inward spray: SprayEmitters emitters orbit just inside the mouth and throw droplet streaks down
	-- the wall toward the throat (everything stays inside the funnel)
	SprayEmitters = 2,
	SprayRadius = 0.7, -- orbit radius, share of the funnel radius at SprayDepth
	SprayDepth = 1.5, -- studs inside the mouth plane
	SprayAimDepth = 0.7, -- aims at the axis this share of Depth in
	SprayLean = 0.5, -- and leans this far along its orbit, so the droplets spiral
	SprayOrbit = 0.2, -- orbit turns per second
	SpraySize = { 1.5, 0.5 }, -- droplet streak size, start and end (few, larger particles)
	SprayLife = { 0.8, 1.0 },
	SpraySpeed = { 11, 15 },
	SpraySpread = 12,
	SprayColor = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 238, 250) },
	-- the uploaded funnel meshes (GoalShell, GoalRim, GoalInner, GoalBack) were modelled for a mouth
	-- radius of 14, before MouthRadius went to 17. With the whirlpool on, ArenaBuilder stretches them
	-- across the funnel axis so the visible funnel matches the collision cone the water is fitted to
	FunnelMeshRadius = 14,
	InnerFit = 1.24, -- GoalInner (the skin behind the water) is stretched this much: just outside the cone
}
Config.Goal.SuctionGraceRadius = 70

-- Stadium dressing (ArenaBuilder builds it on the server, Crowd adds the fans on each client).
Config.Stadium = {
	GlassTransparency = 0.94, -- faint sheen on the vertical glass above the sand wall; the dome is clear
	GlassReflectance = 0.1,
	WallReflectance = 0.04, -- the solid sand quarter pipe
	WallGridStudsPerTile = 12, -- faint panel grid on the sand wall (net_grid.png, tinted)
	WallGridTransparency = 0.7,
	WallGridMinQuality = 3, -- the grid is 9 textures per wall segment (~400): High only
	RibStripWidth = 1.3, -- glowing rib strips lying on the sand wall and running down into the pool
	RibStripHaloWidth = 3, -- wider faint glow under each strip on the wall
	RibStripHaloTransparency = 0.7,
	RibFloorReach = 14, -- underwater, rib strips carry on this far across the pool floor
	BoostBackingTransparency = 0.35, -- dark blue strip under the chevrons
	BoostChevronBar = 0.9, -- width of each glowing chevron arm
	BoostChevronAngle = 38, -- degrees each arm rises from horizontal
	NetStudsPerTile = 16, -- net_grid.png cell
	NetTransparency = 0.15,
	NetCornerSegments = 5, -- the net rides a coarse visual shell: pieces per corner...
	NetDomeSteps = 3, -- ...and up the dome (one more for the vertical glass)
	NetMinQuality = 2, -- no dome net on Low
	NetFallbackRings = 5, -- cable rings when the NetGrid texture isn't uploaded yet
	NetCableSize = 0.18,
	Ribs = 16,
	RibSize = 1.2,
	RibHaloSize = 1.9,
	RibHaloTransparency = 0.75,
	RibHaloMinQuality = 2, -- the 128 translucent halo tubes go on Low
	RibStripDim = 0.3, -- rib strips on the sand wall and in the pool, darkened by this share (readability)
	UpperChevronMinQuality = 2, -- the chevron strip behind the walkway goes on Low (the front-wall one stays)
	RibApexRise = 22, -- ribs meet this far above the ceiling lid
	ChevronLength = 14, -- panel length (studs)
	ChevronHeight = 3,
	ChevronPost = 0.6,
	ChevronStudsPerTileU = 14, -- 4 chevrons per 14 studs
	ChevronTextureTransparency = 0.45,
	-- Crowd strips (Crowd controller): one per section per row, standing on the tread. Taller than the
	-- apparent rise between rows seen from the pool (2.6 - 3.2 x tan(view angle)), so the ducks
	-- overlap the row behind and only a sliver of seat shows.
	CrowdStripHeight = 2.3,
	CrowdStudsPerTileU = 18.4, -- crowd_row_a/b and crowd_far (1024x128): keep at 8 x CrowdStripHeight
	CrowdLegacyStudsPerTileU = 35, -- old crowd_row.png (22 fans per tile), used only while CrowdRowA/B are empty
	CrowdFarFromRow = 12, -- rows from this index up (0 = front row; 12 = the upper tier) use CrowdFar
	CrowdMix = { 0.4, 0.15, 0.11, 0.08, 0.11, 0.05, 0.03, 0.07 }, -- weights for Config.Colors.Crowd (fallback fans)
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
	-- the mountain ring mesh (Config.Meshes.Ids.MountainRing) is authored at 1/10 scale
	MountainRingScale = 10,
	-- extra height on top of that, so the peaks clear the upper stands from pool level
	MountainRingHeight = 1.6,
	MountainRingColor = Color3.fromRGB(255, 255, 255), -- multiplies its colour map
	MountainRingFallbackColor = Color3.fromRGB(168, 151, 136), -- when the colour map is not uploaded
	-- new crowd strips (Config.Textures.CrowdDucks*): sections this close to an end (share of
	-- HalfLength from the middle) wear that end's team strip, this often
	CrowdTeamFrom = 0.55,
	CrowdTeamShare = 0.75,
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
	BoostRegen = 20, -- per second, after RegenDelay (was 14: the tank was empty 72% of the time)
	KickoffBoost = 50, -- boost every duck holds at a kickoff (was 33)
	BoostRegenDelay = 0.6,
	BoostMax = 100,
	JumpSpeed = 46,
	-- jumps leap forward, not straight up (Syed's reference clip): the jump also pushes this much
	-- along the stick (or the way the duck faces), never past JumpMaxFlat sideways speed
	JumpForward = 20,
	JumpMaxFlat = 44, -- just above SwimSpeed, so hopping isn't a free speed mode
	-- jump timing (feel pass): a press that can't jump yet (still under from a landing, dash already
	-- used in the air) is remembered for JumpBuffer seconds and fires the moment it can; and a duck
	-- that just left the water without jumping (bobbed up, nudged by the ball) can still jump for
	-- JumpCoyote seconds. Players only (bots press when they mean it).
	JumpBuffer = 0.18,
	JumpCoyote = 0.12,
	DodgeSpeed = 34, -- second jump in the air: a burst toward the stick direction
	DodgeLift = 12,
	DodgeWindow = 1.5, -- seconds after leaving the water when the dodge is allowed
	-- deep dive (trailer 2-3 s, 8-9 s): hold Dive to plunge nose-down almost to the floor, let go to
	-- shoot back up and burst out of the water
	DiveAccel = 430, -- pushes down while Dive is held in water (buoyancy pushes back ~150 net)
	DiveFloorMargin = 2.5, -- deepest dive: the duck's centre stops this far above the pool floor
	DiveBrakeDecel = 260, -- studs/s^2 the plunge slows at near the bottom, so it stops without hitting the floor
	DiveDragV = 1.2, -- vertical water drag while plunging or surging (WaterDragV otherwise)
	DivePitch = 0.75, -- radians the nose tips down (or up) at full vertical speed under water
	SurfaceAccel = 170, -- extra upward push after letting go of a deep dive
	BurstSpeed = 74, -- vertical speed leaving the water after a full-depth dive (was 56)
	BurstForward = 34, -- forward speed added on a full-depth burst, scaled with depth like the height
	BurstMaxFlat = 80, -- sideways speed cap after the burst's forward push
	BurstMinDepth = 5, -- dive at least this deep to burst out (shallower just bobs up)
	BurstMinFraction = 0.45, -- burst speed at BurstMinDepth, as a share of BurstSpeed (lower = depth matters more)
	UnderwaterSpeed = 32,
	MaxSpeed = 120, -- hard cap
	GroundProbe = 2.3, -- ray length below the centre that counts as standing on something
	BoostAttributeStep = 5, -- the Boost attribute changes in steps of this (and at 0 and full); the HUD smooths it
}

-- Server sanity checks on player-owned ducks (Ducks.luau). A player's duck moves on their own
-- client, so the server watches what it reports. Every check is generous on purpose: boost strips,
-- dive bursts, forward leaps, air boosts and knocks from the ball or other ducks are all legit, so
-- each has an exemption window. A "calm" clamps the duck's velocity server-side (it keeps playing);
-- a "rescue" puts it back on its kickoff spot.
Config.Duck.AntiCheat = {
	-- fastest legit speed: the quickest of boost / strip / burst, plus an air dodge on top, never past
	-- Config.Duck.MaxSpeed (DuckPhysics clamps to it every step). Sustained speed over that times
	-- SpeedHeadroom for longer than OverLimitTime is a rescue.
	SpeedHeadroom = 1.2, -- room for a falling duck on a hitching phone (gravity between client clamps)
	OverLimitTime = 0.25, -- seconds over the limit (decays while under it) before a rescue
	-- one frame faster than SpikeFactor x BoostTopSpeed: rescue at once, unless the duck was just
	-- knocked (touching the ball or another duck and slow a frame ago): then it's the victim of a
	-- fling and only has its velocity clamped to VictimClampFactor x BoostTopSpeed
	SpikeFactor = 2,
	VictimClampFactor = 1,
	-- position jumps: moving further than MaxSpeed x JumpFactor x time (+ JumpSlack studs) over a
	-- half-second window is a teleport (rescue)
	JumpFactor = 1.25, -- (was 1.5: 180 studs/s passed, over twice a legal boost)
	JumpSlack = 15, -- (was 4; raised with the tighter JumpFactor so a half-second packet stall while boosting isn't a rescue)
	-- boost meter: horizontal speed over SwimSpeed x BoostSpeedFactor for longer than BoostViolationTime
	-- while the server's meter isn't being used (empty, or not boosting) is a strike (calm).
	-- StrikesToRescue strikes within StrikeMemory seconds is a rescue.
	BoostSpeedFactor = 1.3,
	BoostViolationTime = 0.7,
	BoostTail = 0.8, -- seconds after the server last saw the meter in use (network lag + speed bleeding off)
	StrikesToRescue = 3,
	StrikeMemory = 15,
	-- exemption windows (seconds) for the boost meter and speed checks
	ContactSlack = 4, -- studs added to the radii: this close to the ball or another duck counts as touching
	HitGrace = 1.2, -- after touching the ball or another duck
	StripGrace = 2.5, -- after being on (or right next to) a boost strip
	WallGrace = 1.5, -- after being out of the pool (on the wall or deck)
	AirMax = 2.6, -- an airborne duck is exempt this long after takeoff (or its last boost): leaps, bursts, dodges
	LandGrace = 1, -- after landing from the air
	-- the exemptions above are a budget: at most ExemptBudget seconds of fast travel on them alone
	-- (no boost meter in use); it drains back at ExemptDecay per second. 0 switches the budget off.
	ExemptBudget = 6,
	ExemptDecay = 1,
	-- height: higher than HeightLimit studs above the water, not standing on anything, not falling,
	-- and no boost for HeightBoostGrace seconds, for HeightTime seconds: rescue
	HeightLimit = 48, -- ~1.3 x the highest dive burst + dodge without boost
	HeightBoostGrace = 3.5, -- a full air boost up to the dome and the fall back take under ~2.5 s
	HeightTime = 0.5,
	CalmTime = 0.25, -- seconds the server holds a calmed duck's physics before handing it back
}

-- wave 2 (P4) exemption windows for the new moves (seconds), on top of the ones above
Config.Duck.AntiCheat.ClientHitGrace = 1.2 -- after the server accepts a client-detected ball touch (BallTouch)
Config.Duck.AntiCheat.BonkGrace = 2 -- victim and attacker, after a bonk (on top of Config.Bonk.SpinTime)
Config.Duck.AntiCheat.WallSlack = 2 -- a duck this close (plus Radius + Wall.Probe) to the wall counts as riding it

-- Air-boost aim assist (client, DuckControl): airborne and boosting, with the predicted ball (Lead s
-- ahead) within Range studs and Cone degrees of the camera aim, the aim is blended toward the ball by
-- Strength, never pitching up more than MaxPitch degrees
Config.Duck.AirAssist = {
	Enabled = true,
	Lead = 0.25,
	Range = 60,
	Cone = 50, -- was 35: a high ball fell outside the cone, which is when help matters most
	Strength = 0.75, -- was 0.6
	MaxPitch = 55,
}

-- Wall riding (DuckPhysics): the ground probe runs along the last surface normal. At MinSpeed or more
-- StickAccel holds the duck on surfaces up to MaxAngle degrees from flat (StickFrom degrees and up get
-- the stick force); below MinSpeed for DetachTime it lets go. A jump on the wall pushes JumpNormal x
-- JumpSpeed along the normal plus a full JumpSpeed up.
Config.Duck.Wall = {
	Enabled = true,
	Probe = 3.2,
	MinSpeed = 26,
	StickAccel = 80,
	MaxAngle = 95,
	StickFrom = 25,
	DetachTime = 0.25,
	JumpNormal = 0.7,
}

Config.Ball = {
	Radius = 5.5,
	-- (was 0.06: the ball outweighed the duck, so every hit stopped the duck dead (it kept about a
	-- sixth of its speed). At 0.02 the duck keeps over half its speed and swims through its hits and
	-- pushes, as in the game Syed compared ours with. The ball's own flight is unchanged: every force
	-- on it scales with its mass.)
	Density = 0.02,
	Friction = 0.25,
	Elasticity = 0.72,
	FloatFraction = 0.22,
	WaterDragH = 0.28, -- was 0.35: a pushed ball keeps rolling a little longer
	WaterDragV = 2.2,
	AirDrag = 0.015,
	MaxSpeed = 170,
	SpawnHeight = 18,
	-- Extra kick on contact, on top of normal physics, so hits feel punchy.
	-- (0.9 in review 2, 0.7 and 0.55 before. Down to 0.6 with the lighter ball: the physical bounce
	-- off the duck now gives the ball about 1.05x the duck's speed on its own, was 0.65x, so the total
	-- is a little stronger than before, not a cannon)
	HitMultiplier = 0.6,
	HitLift = 0.32, -- was 0.25, 0.18 before: hits loft the ball more (the compared game's kickoff hit sends it high)
	HitMinSpeed = 3,
	-- dribbling: a duck swimming into the ball slower than HitMinSpeed relative to it still carries
	-- it, so the ball rolls ahead at DribbleCarry x the duck's speed toward it instead of stalling
	DribbleCarry = 1.2,
	DribbleMinSpeed = 8, -- duck speed toward the ball needed to carry it
	HitCooldown = 0.15,
	TouchRange = 0.8, -- added to the two radii
	MaxHitSpeed = 100, -- relative speed used for the extra kick is capped here (anti-exploit)
	StuckTime = 4, -- (was 8) seconds nearly still before the ball is dropped at the centre again
}

-- wave 2 (P4): client-detected hits. The owner's client spots its own duck touching the ball and sends
-- BallTouch(clientBallPos, duckVel); the server checks it (Ball.luau) and applies the normal kick.
-- Server detection stays on for bots, and for players as a fallback: after an accepted claim the
-- server's own detection skips that duck for DedupeWindow seconds (so one touch never kicks twice).
Config.Ball.ClientHit = {
	Enabled = true,
	MaxLagDistance = 14, -- server duck surface to server ball surface
	MaxClaimSpeed = 110, -- claimed duck speed
	SpeedTolerance = 30, -- claimed speed vs the speed the server sees
	MaxBallOffset = 14, -- claimed ball position vs the server ball (MaxLagDistance also caps claimed vs server duck)
	MaxPerSecond = 12,
	DedupeWindow = 0.35,
	ContactSlack = 1, -- claimed ball to claimed duck: within the two radii + TouchRange + this
	MinDirectionDot = 0.4, -- (was 0.3) claimed contact direction vs the server's duck-to-ball direction
	-- hard hits (relative speed HardHit or more) are a token bucket per player: HardBurst in a row,
	-- refilling at HardPerSecond. A real duck can't ram the ball harder than that; a forged stream of
	-- claims could (about 6 kicks a second before).
	HardHit = 40,
	HardBurst = 3,
	HardPerSecond = 1.5,
	LocalResponse = true, -- the hitter's client pushes its copy of the ball at once (the server's answer follows)
}

-- Feel pass (Syed, Dec 10: "their ball push and jump timing was incredibly smooth compared to ours").
-- The ball used to live on the server only, so every push and hit a player made showed up a round
-- trip later and their duck bumped into a ball that hadn't moved yet. Now the server hands the ball's
-- simulation (network ownership) to a player: that client runs the ball's forces (BallPhysics) and
-- its own duck's hits and pushes directly, so they are instant. The server still decides touch
-- credit and goals, applies everyone else's touches through the owner (BallKick), and watches the
-- ball (Ball.luau watchOwned). Enabled = false puts the ball back on the server.
Config.Ball.Ownership = {
	Enabled = true,
	SoloAlways = true, -- one player in the match (vs bots, tutorial): they hold the ball all match
	-- several players: the nearest inside Radius holds it, until past Release or someone else is
	-- Margin studs nearer (after MinHold seconds, so it doesn't flip in a scrum)
	Radius = 50,
	Release = 70,
	Margin = 8,
	MinHold = 0.5,
	MaxPing = 0.25, -- seconds; a laggier player never holds the ball (everyone else would see it late)
	Check = 0.1, -- seconds between ownership decisions
	-- sanity checks on a client-held ball; a failure hands it back to the server for Penalty seconds
	SettleTime = 0.3, -- no checks this long after a handover
	SpeedSlack = 1.15, -- x Ball.MaxSpeed
	JumpWindow = 0.25, -- teleport check: furthest move in this window is MaxSpeed x JumpFactor x time + JumpSlack
	JumpFactor = 1.5,
	JumpSlack = 12,
	SpeedFrames = 3, -- frames in a row over the speed cap before it counts
	GainWindow = 0.2, -- speed gained between two samples this far apart: over GainLimit + GainPerSecond x time...
	GainLimit = 45,
	GainPerSecond = 300, -- (gravity is 100, buoyancy pushes a sunk ball up at up to 3x that)
	GainReach = 14, -- ...with no duck within this of the ball's surface (and off strips, away from goals)
	Penalty = 20, -- seconds; doubles with every failed check, up to PenaltyMax
	PenaltyMax = 600,
}

----------------------------------------------------------------------------------------------------
-- Match rules and scoring
----------------------------------------------------------------------------------------------------
Config.Match = {
	TeamSize = 3,
	Length = 180, -- seconds
	CountdownTime = 3,
	GoalCelebration = 4, -- goal banner up to the white flash (the flash is the cut into the replay)
	-- when the scorer's celebration cutscene follows (Config.Cutscene), the banner is this short and
	-- the cutscene plays between it and the replay
	GoalBanner = 1.6,
	-- skipping the celebration or the replay needs MORE than this share of the people who saw the goal
	-- (solo: 1 press; 2 people: both; 3: 2; 4: 3; 6: 4). Watching the replay to the end is a vote too.
	SkipShare = 0.5,
	-- one press skips the celebration AND the replay that follows it (a press during the celebration
	-- is a replay vote too), so a goal costs one tap instead of two
	SkipBoth = true,
	OvertimeMax = 120, -- seconds of golden-goal overtime before the match ends as a draw (0 = no limit)
	FreshRejoinGap = 20, -- seconds out of the match before rejoining a bots-only match earns a fresh kickoff again
	-- a bot's goal against a team with a human gets no celebration cutscene when the bot's own team
	-- has no human to enjoy it (banner and replay only): a kid never sits through a bot's party
	RivalBotCutscene = false,
	ReplayTime = 7, -- (was 10; review 2: every goal stopped play for about 20 s) longest the goal replay may run (Config.Replay); ends early once every
	-- player has skipped or finished it. The clock is stopped and the ducks wait on their kickoff spots.
	ResultsTime = 25, -- wave 2: banner, Play of the Game, podium and awards (ends early once every
	-- human has voted PLAY AGAIN: Match.votePlayAgain)
	MercyGoals = 0, -- 0 = off
	KickoffSpots = { -- blue side (negative X); red mirrors it
		Vector3.new(-70, 0, 0),
		Vector3.new(-85, 0, -38),
		Vector3.new(-85, 0, 38),
	},
	OutOfBoundsMargin = 12,
	-- buzzer-beater (wave 2): at 0:00 play goes on while the ball is in the air or flying at a goal
	-- mouth; Match attribute Buzzer = true until it lands, a goal scores or MaxTime runs out
	Buzzer = {
		AirborneHeight = 2, -- ball bottom this far above the water (or sand) counts as in the air
		NearGoal = 70, -- studs from a goal mouth...
		TowardSpeed = 20, -- ...moving toward it at least this fast
		LandGrace = 0.25, -- seconds back on the water before it ends
		MaxTime = 6,
	},
}

-- Goal replay (trailer 23-37 s): each client records every duck and the ball and, at the goal,
-- wipes into a cinematic replay of the last few seconds: a high crane over the build-up, a chase
-- behind the scorer at the shot, a tracking shot of the flight, a goal-side shot across the pool and
-- a shot down the funnel as the ball is swallowed, with slow motion on the shot and on the dunk.
-- Letterbox bars, a REPLAY badge and a lower-third card dress it. Times are seconds of recorded play
-- unless they say otherwise. The whole replay (plus Hold and the wipe out) fits in
-- Config.Match.ReplayTime - EndSlack; the start is trimmed when it would not.
Config.Replay = {
	Enabled = true,
	SampleRate = 30, -- recorded frames per second
	BufferSeconds = 9, -- how much play the recorder keeps
	Before = 3, -- (was 4.5) play shown before the goal (trimmed from the start if it would not fit)
	After = 0.6, -- play shown after the goal, at least Config.Goal.SwallowTime + AfterSwallow
	AfterSwallow = 0.35, -- ...so the ball is seen all the way down the throat
	MinSeconds = 1.2, -- with less recorded than this (just joined) there is no replay
	-- slow motion on the dunk...
	SlowMo = 0.35, -- playback speed
	SlowMoSeconds = 0.55, -- covers this much play before the goal...
	SlowMoAfter = 0.65, -- ...and this much after (the ball going down the funnel)
	SlowMoRamp = 0.25, -- play eased into and out of slow motion
	-- ...and on the shot (the scorer's last touch); dropped first when the replay would not fit
	HitSlowMo = 0.35,
	HitSlowBefore = 0.15,
	HitSlowAfter = 0.3,
	HitSlowRamp = 0.2,
	Hold = 0.75, -- real seconds frozen on the last frame (the wipe out starts inside it)
	EndSlack = 0.7, -- real seconds the replay leaves free before Config.Match.ReplayTime (lag)
	SplashSpeed = 22, -- a replayed body crossing the surface faster than this (studs/s) splashes
	TeleportJump = 40, -- a recorded ball jumping this far in one sample (respawn) ends the replay there
	ShowLabel = true, -- the small REPLAY badge (top right)
	SkipCooldown = 0.25, -- server: seconds between a player's SkipReplay requests
	-- the scorer's last touch: the latest sample within Window seconds before the goal where the
	-- ball's velocity changes by Jump studs/s or more with the scorer (any duck for an own goal)
	-- within the two radii + Config.Ball.TouchRange + Reach of it
	LastTouch = { Window = 3.5, Jump = 12, Reach = 3 },
	Shots = {
		MinShot = 0.6, -- no shot shorter than this (recorded seconds)
		CraneMin = 0.9, -- build-up before the chase needed for the opening crane shot
		MaxPitch = 38, -- degrees the camera may look up or down (no staring at the sky or the floor)
		-- 1: high crane slowly orbiting the ball (studs; Orbit degrees per recorded second)
		Crane = { Radius = 44, Height = 30, Orbit = 10, StartAngle = 35, Lead = 6, Smooth = 3, Fov = 52 },
		-- 2: chase behind the scorer at the shot: Lead seconds before the touch to After seconds after;
		-- looks between the duck and the ball (BallBias), then holds its heading as the ball flies off
		Chase = { Lead = 1.0, After = 0.55, Back = 13, Up = 5, Side = 3.5, BallBias = 0.65, Smooth = 7, Fov = 64 },
		-- 3: tracking shot beside the flying ball from the outer side, looking across the pool
		Track = { Side = 20, Back = 9, Height = 7, Lead = 7, MinFlight = 0.7, Smooth = 5, Fov = 58 },
		-- 4: goal side: just in from the end wall, Side studs off to one side of the goal, raised, looking across at the
		-- incoming ball with the funnel in frame. Starts Lead seconds of play before the slow motion
		Goal = { Lead = 0.45, Out = 10, Side = 36, Height = 12, PushIn = 5, FunnelBias = 0.5, Roll = 4, Smooth = 4, Fov = 62 },
		-- 5: down the funnel: in front of and above the mouth along its axis, looking into the throat
		-- as the ball is swallowed. Starts Lead seconds of play before the goal
		Funnel = { Lead = 0.12, Dist = 30, Side = 9, BallBias = 0.4, Smooth = 4, Fov = 55 },
	},
	Camera = {
		HitPunch = 8, -- field of view kick (degrees) at the shot...
		DunkPunch = 10, -- ...and the dunk
		PunchDecay = 5,
		ShakeAngle = 0.22, -- handheld sway (degrees)
		ShakeSpeed = 1, -- sway rate multiplier
		HitShake = 1.1, -- extra shake (degrees) at the shot and the dunk, decaying
		DunkShake = 1.4,
		ShakeDecay = 5,
	},
	Dunk = { SplashPower = 2.6, FlashPeak = 0.45, FlashTime = 0.35 }, -- FlashPeak: white's transparency
	-- transitions: a chevron band (orange, yellow, navy, yellow, orange) swipes across with a word
	-- on it; real seconds
	Wipe = { Enabled = true, In = 0.28, Hold = 0.12, Out = 0.34, Angle = 28, Word = "REPLAY" },
	Letterbox = { Height = 0.07, Color = Color3.fromRGB(6, 9, 24), Transparency = 0, Time = 0.45 },
	Badge = { Text = "REPLAY", Dot = Color3.fromRGB(255, 64, 80), PulseSpeed = 3.2 },
	Card = { Delay = 0.7, Hold = 3.4 }, -- real seconds after the replay starts, and on screen (it
	-- also leaves at the dunk)
	-- colour grade while the replay plays (a ColorCorrectionEffect in Lighting), more in slow motion
	Grade = { Saturation = 0.16, SlowSaturation = 0.12, Contrast = 0.1, Brightness = 0.02, Tint = Color3.fromRGB(255, 250, 242), FadeTime = 0.35 },
	-- soft depth of field on the ball (off on touch and below quality tier MinTier: Quality.level(),
	-- 1 Low, 2 Medium, 3 High)
	Dof = { Enabled = true, FarIntensity = 0.18, InFocusRadius = 28, MinTier = 3 },
	-- the home menu's look (UiKit / Config.Home on the menu branch), copied here, not required:
	-- keycap buttons (glossy face over a darker base, lift on hover, sink on press, a ring on click),
	-- FredokaOne titles in white with a navy outline, see-through navy glass panels, gold primary.
	-- values match the menu branch's Config.Home (keycap bases = face colour 35% toward black).
	Style = {
		Navy = Color3.fromRGB(18, 34, 78), -- Config.Home.Navy
		Glass = 0.25, -- panel transparency (Config.Home.Glass)
		GoldTop = Color3.fromRGB(255, 222, 74), -- primary (Config.Home.Gold): face gradient...
		GoldBottom = Color3.fromRGB(255, 160, 30),
		GoldBase = Color3.fromRGB(166, 104, 20), -- ...and the darker keycap base under it
		KeyBase = Color3.fromRGB(30, 46, 90), -- base under a navy keycap
		KeyDepth = 4, -- pixels the keycap face sits above its base
		LightText = Color3.fromRGB(214, 226, 255),
		NavyTop = Color3.fromRGB(46, 70, 138),
		Orange = Color3.fromRGB(255, 138, 40),
		Plum = Color3.fromRGB(52, 26, 66),
		Rim = 0.1, -- white rim transparency
		Corner = 16,
	},
	-- wave 2 (P3): every goal's recording is kept (trimmed) for Play of the Game (Replay.playClip)
	KeepGoals = 8, -- clips kept per match (oldest dropped)
	KeepSeconds = 6, -- recorded seconds kept per clip, ending AfterGoal past the goal
	PotgBadge = "PLAY OF THE GAME", -- badge word while a kept clip plays
	PotgMaxDefault = 8, -- seconds, when Config.Results.PotgMax is missing
	-- AutoSkipReplay (server attribute): no replay, a small pill instead (top centre)
	AutoSkipPill = { Text = "Next kickoff!", Hold = 3.2, Y = 0.2 },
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
	-- think rate, aim error, boost and jump reach are per skill level: Config.Difficulty
	ApproachOffset = 3, -- studs behind the ball when lining up a shot
	KeeperDistance = 20, -- keeper waits this far out from its goal
	ClearRadius = 45, -- keeper attacks the ball when it's this close to the goal
}

----------------------------------------------------------------------------------------------------
-- Look
----------------------------------------------------------------------------------------------------
Config.Colors = {
	Water = Color3.fromRGB(40, 170, 232),
	WaterDeep = Color3.fromRGB(18, 104, 180),
	PoolTile = Color3.fromRGB(24, 84, 150), -- deep pool blue so the water reads blue with a faint grid
	PoolGrout = Color3.fromRGB(14, 56, 110),
	PoolStripe = Color3.fromRGB(120, 214, 240), -- light-blue lane lines on the floor
	PoolTileTint = Color3.fromRGB(96, 140, 200), -- multiplies the pale pool_tile.png down to pool blue
	-- stadium (sampled from the trailer, GRAPHICS_SPEC palette)
	SandWall = Color3.fromRGB(205, 176, 134), -- the curved quarter pipe round the pool (#CDB086)
	SandWallGrid = Color3.fromRGB(150, 122, 88), -- its faint panel lines
	BoostBacking = Color3.fromRGB(26, 52, 110), -- boost strip base, dark blue
	BoostChevron = Color3.fromRGB(110, 220, 255), -- glowing cyan chevron marks
	Coping = Color3.fromRGB(110, 106, 102), -- #6E6A66
	Rail = Color3.fromRGB(217, 210, 202), -- #D9D2CA chrome
	Glass = Color3.fromRGB(221, 246, 248), -- #DDF6F8, a faint sheen on the vertical glass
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
	GoalBase = Color3.fromRGB(245, 110, 50), -- orange base ring on the curved wall (clip 3)
	GoalCage = Color3.fromRGB(200, 196, 192), -- #C8C4C0
	Crowd = { -- weights in Config.Stadium.CrowdMix (the trailer's mix, also baked into the crowd textures)
		Color3.fromRGB(246, 214, 52), -- #F6D634
		Color3.fromRGB(240, 196, 40),
		Color3.fromRGB(250, 140, 60), -- orange
		Color3.fromRGB(232, 88, 54), -- #E85836 red
		Color3.fromRGB(84, 120, 220), -- #5478DC blue
		Color3.fromRGB(245, 240, 230), -- white
		Color3.fromRGB(240, 150, 170), -- pink
		Color3.fromRGB(150, 108, 214), -- purple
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
	-- deep dive (trailer 2.3 s): the camera follows the duck under the surface, closer and behind it,
	-- looking a little down so the surface fills the top of the screen and the tiles the bottom
	UnderwaterStart = 2.5, -- duck depth (studs below the surface) where the underwater framing starts
	UnderwaterFull = 6, -- ...and is complete
	UnderwaterDistance = 16,
	UnderwaterHeight = 4, -- above the duck
	UnderwaterLookAhead = 14, -- look point ahead of the duck...
	UnderwaterLookHeight = -1.5, -- ...and this far above it (negative = below)
	UnderwaterBlendSpeed = 5, -- per second
	WaterlineBand = 1, -- the camera never rests closer than this to the surface (no half-under flicker)
}

-- HUD look (graphics spec 12). Sizes are pixels at 1280x720 (the HUD's UIScale handles other
-- screens). TextSizes are the trailer's; no text is drawn smaller than MinTextSize (set it to 0 to
-- see the trailer's exact sizes). On touch screens the floor is TouchMinTextSize, so the smallest
-- text is still 10 px at the UIScale floor of 0.5 (phone rule).
Config.Hud = {
	MinTextSize = 15,
	TouchMinTextSize = 20,
	ScaleMin = 0.5, -- HUD UIScale range (1280x720 = 1)
	ScaleMax = 1.4,
	SlideJump = true, -- touch: the thumb holding BOOST can slide onto JUMP (boost stays on, one jump per slide)
	SwipeDiveFreeCam = false, -- touch: the swipe-down dive works in ball cam only (in free cam the drag looks down)
	ChipText = "LOCAL MATCH", -- fallback chip text when the match mode is unknown (the trailer's words)
	-- the chip under the score names the mode (Match Kind / Difficulty attributes); OVERTIME overrides
	ModeChips = {
		Bots = "VS BOTS · %s", -- %s = EASY / MEDIUM / HARD
		Coop = "CO-OP · %s", -- Bots mode with more than one person on Blue
		Online = "ONLINE %dV%d", -- %d = team size
		Tutorial = "TUTORIAL",
	},
	-- Phone pass. Every 1280x720 menu-style gui (social panel, in-match menu, tutorial, replay
	-- overlay, shop) uses one UIScale floor on touch screens (Input.uiScale). The match HUD keeps
	-- ScaleMin so the BOOST/JUMP layout is unchanged, and gives its small buttons invisible hit areas
	-- at least TapPoints screen points across instead.
	TouchScaleMin = 0.7,
	TapPoints = 44, -- smallest touch target, in screen points (Apple / Roblox guideline)
	TapMin = 64, -- smallest touch target in 1280x720 layout px at TouchScaleMin (64 x 0.7 = 44.8 pt)
	-- the thumbstick starts anywhere left of this share of the screen width (Input); buttons on the
	-- left keep to the upper half so they never sit where the stick starts
	StickZone = 0.45,
	-- "YOU" marker over your duck at each kickoff
	YouMarker = {
		Text = "YOU",
		Seconds = 5,
		Offset = 9, -- studs above the duck's centre (over the name tag)
		TextSize = 30,
		Color = Color3.fromRGB(255, 226, 74),
		Stroke = Color3.fromRGB(18, 34, 78),
	},
	YourTeamTag = "YOU", -- small tag on your team's side of the score pill
	YourTeamScored = "YOUR TEAM SCORED!",
	TheyScored = "THEY SCORED!",
	YourGoalSub = "YOUR GOAL!  ·  %d KM/H", -- the banner's sub line only when you scored or assisted
	YourAssistSub = "YOUR ASSIST!",
	DiveDisc = { Color3.fromRGB(40, 120, 190), Color3.fromRGB(18, 70, 140) }, -- touch DIVE disc: centre, edge
	DiveRing = Color3.fromRGB(110, 220, 255),
	BallCamOnIcon = "🎯", -- touch ball-cam toggle: ball cam on (camera follows the ball)
	BallCamOffIcon = "👀", -- ...off (drag on the right half to look around)
	ReplayTapGrace = 0.5, -- touch: seconds into a replay before a tap anywhere skips it
	BoostSmoothing = 9, -- boost dial: per-second catch-up toward the server's Boost (sent in steps of 5)
	-- ClientInfo (analytics only): a touch device whose shorter screen side is at least this many
	-- pixels reports "Tablet", otherwise "Phone"
	TabletMinShortSide = 600,
	LogoImage = "rbxassetid://82491409763030", -- Syed's splash logo (assets/logo/duckball_logo.png, 1024x383) as rbxassetid://...; used on the home screen, HUD and (copy the id) LoadingCard. Text logo until set
	LogoSize = Vector2.new(213, 127), -- trailer logo box
	LogoTouchScale = 0.85, -- smaller on phones/tablets, where it sits beside Roblox's menu buttons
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
	-- full meter (clip 2): the disc turns gold, white number with a navy outline, navy BOOST word
	BoostFullDisc = { Color3.fromRGB(255, 226, 92), Color3.fromRGB(250, 170, 20) }, -- centre, edge
	BoostFullRing = Color3.fromRGB(255, 214, 70),
	BoostFullWord = Color3.fromRGB(40, 44, 90),
	CountdownStroke = Color3.fromRGB(30, 36, 86), -- clip 2: white bubbly numerals, thick navy outline
	-- top-centre score pill: the trailer's layout, dressed up (glossy navy, team wings, chevrons,
	-- inset clock, drop shadow) with goal pops, a last-seconds clock pulse and an OVERTIME chip
	Score = {
		Size = Vector2.new(320, 54), -- the trailer's pill is 262x48
		Top = 14, -- pixels from the top of the screen
		NavyTop = Color3.fromRGB(64, 72, 118), -- vertical gradient, top to bottom
		NavyBottom = Color3.fromRGB(28, 32, 58),
		Transparency = 0.06,
		RimTransparency = 0.72, -- thin white outline
		SheenTransparency = 0.7, -- white highlight across the top half, at its top edge (fades to clear)
		-- soft drop shadow: stacked dark layers, each a little bigger and offset down
		ShadowColor = Color3.fromRGB(8, 10, 28),
		ShadowLayers = 3,
		ShadowSpread = 2.5, -- extra pixels per layer, each side
		ShadowOffset = 4, -- pixels down
		ShadowAlpha = 0.17, -- opacity of each layer (they stack toward the middle)
		-- team wings: each half fades in its team colour from the outer edge
		WingBlue = Color3.fromRGB(64, 140, 255),
		WingRed = Color3.fromRGB(255, 76, 98),
		WingTransparency = 0.4, -- at the outer edge
		WingReach = 0.9, -- fraction of the half before it has faded out
		-- score boxes (colours are BlueBox / RedBox)
		BoxSize = 40,
		BoxInset = 7,
		BoxCorner = 9,
		BoxRimThickness = 2,
		BoxRimTransparency = 0.15,
		BoxSheenTransparency = 0.55, -- glossy highlight on the top half of each box
		-- chevrons beside the team names ("BLUE <<" and ">> RED"): small drawn bars
		ChevronsTowardName = true, -- true: they point at the team name; false: toward the clock
		ChevronBlue = Color3.fromRGB(160, 200, 255),
		ChevronRed = Color3.fromRGB(255, 170, 180),
		ChevronLength = 8,
		ChevronThickness = 2.5,
		ChevronGap = 6, -- pixels between the two chevrons
		ChevronFade = 0.5, -- transparency of the chevron further from the name
		-- darker inset box behind the clock
		InsetSize = Vector2.new(82, 38),
		InsetColor = Color3.fromRGB(12, 15, 34),
		InsetTransparency = 0.3,
		-- white bold text with a thin dark outline
		TextStroke = Color3.fromRGB(14, 16, 40),
		TextStrokeThickness = 1.25,
		TextStrokeTransparency = 0.25,
		-- goal: the scoring box pops and flashes, and a glow sweeps across that team's half
		PopScale = 1.35,
		PopUpTime = 0.14, -- back-out ease up to PopScale
		PopDownTime = 0.26, -- then back to 1
		FlashTime = 0.45, -- white flash on the box fades out over this
		SweepBlue = Color3.fromRGB(150, 205, 255),
		SweepRed = Color3.fromRGB(255, 160, 175),
		SweepTransparency = 0.3, -- brightest part of the sweep
		SweepTime = 0.6,
		-- last seconds of regulation: the clock flashes ClockWarn and fades back to white each second
		WarnSeconds = 10,
		ClockWarn = Color3.fromRGB(255, 70, 86),
		WarnTime = 0.6,
		WarnScale = 1.15,
		ClockOvertime = Color3.fromRGB(255, 196, 64), -- +m:ss in overtime
		-- kickoff countdown: a soft glint drifts across the sheen
		ShimmerTransparency = 0.6,
		ShimmerTime = 1.4,
		ShimmerPause = 0.35,
		-- the "LOCAL MATCH" / OVERTIME chip under the pill
		ChipTop = 80, -- clear of the pill (14 + 54) and its shadow
		ChipColors = { Color3.fromRGB(46, 54, 100), Color3.fromRGB(28, 33, 68) }, -- top, bottom
		ChipOvertime = { Color3.fromRGB(255, 196, 100), Color3.fromRGB(242, 116, 34) },
		ChipRimTransparency = 0.8,
	},
	-- touch: the boost dial is the BOOST button (bottom-right, where the trailer's dial is) and a
	-- matching JUMP disc sits to its left. Centres are pixels from the bottom-right corner.
	Touch = {
		BoostCenter = Vector2.new(104, 100),
		BoostScale = 1.35, -- dial size on touch (x the trailer's 102 px)
		BoostHit = 1.3, -- hit area, x the drawn dial
		JumpCenter = Vector2.new(268, 84),
		JumpSize = 104,
		JumpHit = 1.2,
		-- DIVE: hold to dive, let go to burst out (the swipe-down gesture still works in ball cam); above the
		-- gap between BOOST and JUMP, clear of both
		DiveCenter = Vector2.new(196, 246),
		DiveSize = 92,
		DiveHit = 1.15,
		-- ball-cam toggle: a small camera icon above BOOST (off = drag on the right half to look)
		CamCenter = Vector2.new(62, 262),
		CamSize = 64,
		-- top of the whole right-hand button cluster, in HUD px from the bottom (other guis stay above it)
		ClusterTop = 300,
		PressedScale = 0.92,
	},
	Dunck = Color3.fromRGB(253, 201, 82), -- #FDC952
	DunckShadow = Color3.fromRGB(90, 58, 85), -- #5A3A55
	-- goal banner lines (Syed: something funny, never the same one twice in a row). A shuffle bag
	-- shows every line before any repeats.
	GoalLines = {
		"QUACKTASTIC!",
		"WHAT A QUACKER!",
		"SPLASH CITY!",
		"FOWL PLAY!",
		"BILL-IANT!",
		"EGG-CELLENT!",
		"SLURRRP!",
		"DOWN THE DRAIN!",
		"BEAK-AUTIFUL!",
		"PADDLE POWER!",
		"WADDLE WE HAVE HERE?!",
		"QUACK ATTACK!",
	},
	GoalLineOvertime = "GOLDEN EGG!", -- the golden-goal winner in overtime
	GoalTextTop = Color3.fromRGB(255, 255, 255), -- banner text fill: white fading into the team colour
	GoalTextStroke = Color3.fromRGB(18, 34, 78), -- thick navy outline (the menu's Navy)
	GoalTextStrokeThickness = 5,
	GoalWobble = 9, -- degrees the banner swings in from
	GoalShineTime = 0.7, -- shine sweep across the letters
	GoalDroplets = 14, -- splash droplets bursting out behind the text (fewer on touch)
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
		BoostNumber = 30,
		BoostWord = 11,
		Feed = 12,
		FeedSmall = 11,
		Hint = 13,
		HintKey = 11,
		Dunck = 140,
		ScoresPill = 20,
		Sub = 16,
		SubMin = 15, -- the goal banner's sub line never shrinks below this (touch: TouchMinTextSize)
		Countdown = 140,
		BoardTitle = 38,
		BoardSub = 16,
		BoardName = 16,
		BoardCell = 17,
		YouTag = 11,
	} :: { [string]: number },
	-- TextFx fills (top, bottom) for the big in-match words (Config.TextFx presets do the rest)
	CountdownFill = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 212, 255) }, -- 3-2-1
	GoFill = { Color3.fromRGB(255, 252, 226), Color3.fromRGB(255, 186, 46) }, -- GO!
	OvertimeFill = { Color3.fromRGB(255, 244, 200), Color3.fromRGB(253, 180, 50) }, -- OVERTIME! banner
	BoardTitleFill = { Color3.fromRGB(255, 246, 210), Color3.fromRGB(253, 190, 64) }, -- SCOREBOARD / WINS!
	FeedKindFill = { Color3.fromRGB(255, 236, 170), Color3.fromRGB(232, 196, 104) }, -- GOAL / SAVE in the feed
	BoostWordFill = { Color3.fromRGB(236, 242, 255), Color3.fromRGB(184, 202, 245) },
	BoostFullNumberBottom = Color3.fromRGB(255, 246, 214), -- full meter: white number fades to cream
	BoostFullWordStroke = Color3.fromRGB(255, 240, 180), -- full meter: light rim round the navy BOOST
	BadgeTop = Color3.fromRGB(240, 220, 140), -- feed "+100" badge: BadgeTop into Badge
	-- wave 2 (P2): match chips under the score pill
	BuzzerChip = {
		Text = "BUZZER!", -- Match attribute Buzzer: play runs on past 0:00 while the ball is in the air
		Fill = { Color3.fromRGB(255, 120, 90), Color3.fromRGB(226, 50, 70) },
		PulseSeconds = 0.35,
	},
	GoldenChip = {
		Text = "GOLDEN BALL · 2X GOAL XP", -- Match attribute Golden
		Fill = { Color3.fromRGB(255, 232, 120), Color3.fromRGB(240, 160, 30) },
		TextColor = Color3.fromRGB(90, 52, 10),
	},
}

-- One type system for every in-match word (src/shared/TextFx.luau; the menu reuses it). Each preset
-- gives the label a font, a vertical gradient fill (UIGradient, top to bottom), a dark navy
-- Contextual outline (UIStroke; Contextual so the gradient never tints it) and a soft drop shadow
-- (a dark copy of the label offset down, kept in sync). The label's TextColor3 becomes a tint
-- multiplied into the fill (white = the fill as set). A label whose parent has a UIListLayout /
-- UIGridLayout gets no shadow (a sibling copy would join the layout): wrap it in a Frame for one.
-- Shine (TextFx.shine) and Pop (TextFx.pop) are one-shot tweens; static text costs nothing per frame.
Config.TextFx = {
	Presets = {
		-- big banners: goal lines, 3-2-1 GO!, OVERTIME!, results, the replay wipe word
		Title = {
			Font = Font.fromEnum(Enum.Font.FredokaOne),
			Top = Color3.fromRGB(255, 255, 255),
			Bottom = Color3.fromRGB(255, 214, 120),
			Stroke = Color3.fromRGB(18, 30, 74),
			StrokeThickness = 5,
			StrokeTransparency = 0,
			Shadow = true,
			ShadowColor = Color3.fromRGB(8, 14, 44),
			ShadowOffset = Vector2.new(0, 6), -- pixels (the HUD's UIScale scales it)
			ShadowTransparency = 0.35,
		},
		-- score numbers, the clock, the boost number, team names on cards
		Display = {
			Font = Font.fromName("Montserrat", Enum.FontWeight.Bold),
			Top = Color3.fromRGB(255, 255, 255),
			Bottom = Color3.fromRGB(208, 222, 255),
			Stroke = Color3.fromRGB(12, 16, 46),
			StrokeThickness = 2,
			StrokeTransparency = 0.05,
			Shadow = true,
			ShadowColor = Color3.fromRGB(6, 10, 32),
			ShadowOffset = Vector2.new(0, 2),
			ShadowTransparency = 0.45,
		},
		-- pills, feed names, scoreboard rows, team labels, chips
		Label = {
			Font = Font.fromName("BuilderSans", Enum.FontWeight.Bold),
			Top = Color3.fromRGB(255, 255, 255),
			Bottom = Color3.fromRGB(220, 228, 246),
			Stroke = Color3.fromRGB(14, 18, 48),
			StrokeThickness = 1.5,
			StrokeTransparency = 0.15,
			Shadow = true,
			ShadowColor = Color3.fromRGB(6, 10, 32),
			ShadowOffset = Vector2.new(0, 2),
			ShadowTransparency = 0.55,
		},
		-- sub lines, hints, details, name tags
		Small = {
			Font = Font.fromName("BuilderSans", Enum.FontWeight.SemiBold),
			Top = Color3.fromRGB(255, 255, 255),
			Bottom = Color3.fromRGB(228, 233, 246),
			Stroke = Color3.fromRGB(14, 18, 48),
			StrokeThickness = 1.25,
			StrokeTransparency = 0.3,
			Shadow = true,
			ShadowColor = Color3.fromRGB(6, 10, 32),
			ShadowOffset = Vector2.new(0, 1),
			ShadowTransparency = 0.6,
		},
	},
	-- TextFx.shine: a bright slanted band sweeps once across the letters
	ShineTime = 0.7,
	ShineDelay = 0.15,
	ShinePeak = 0.1, -- transparency at the band's centre (0 = solid white)
	ShineWidth = 0.09, -- half-width of the band, as a fraction of the label
	ShineRotation = 20, -- degrees of slant
	-- TextFx.pop: a quick scale punch (UIScale)
	PopScale = 1.18,
	PopUpTime = 0.09,
	PopDownTime = 0.22,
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
		-- size: the pill is HeightStuds tall in the world, clamped to MinPx..MaxPx (pixels at 720 px
		-- screen height; on smaller screens never below MinScreenScale of that), so near tags stay small
		HeightStuds = 0.9,
		MinPx = 14,
		MaxPx = 21,
		MinScreenScale = 0.8, -- phones: keep names readable
		AspectBase = 1.2, -- pill width = height x (AspectBase + AspectPerChar x letters)
		AspectPerChar = 0.27,
		AspectMax = 8,
		TextMin = 8,
		TextMax = 20,
		TextStrokeThickness = 1, -- the name's navy outline (TextFx Small)
		Offset = 4.3, -- studs above the duck's centre (just over the head); the pointer tip sits here
		-- never hide the ball: a tag whose screen rect touches the ball's screen circle fades out
		BallPadding = 1.1, -- x the ball's on-screen radius
		OverlapFade = 0.88, -- 1 = invisible while overlapping
		FadeSpeed = 14, -- per second
	},
	-- underwater: terrain water draws its own teal fog, so this is only a light touch (spec 3)
	-- trailer 2.3 s / clip3: clear light teal, tiles visible, the bright wavy surface above
	Underwater = {
		Tint = Color3.fromRGB(200, 228, 255), -- pushes the terrain's deep fog toward light pool blue
		Saturation = 0.08,
		Contrast = 0.08,
		Brightness = 0.1, -- lifts the dark terrain fog to the trailer's bright, sunlit water
		Blur = 1, -- 0 = no blur (mild softness only, spec 3)
		-- drifting specks and small bubbles around the camera, so the water reads as water
		Motes = {
			Rate = 22, -- per second (x the graphics tier's Particles, Config.Quality)
			Box = Vector3.new(30, 12, 30), -- emitter volume centred ahead of the camera
			Ahead = 22, -- studs in front of the camera (far enough that no speck sits right at the lens and looks huge)
			Size = NumberRange.new(0.12, 0.3),
			Lifetime = NumberRange.new(2.5, 4),
			Rise = 2.5, -- studs per second upward drift
			Transparency = 0.45,
		},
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
	-- readability outlines (Highlight, outline only, hidden behind walls): 6 ducks + the ball, well
	-- under Roblox's 31-highlight limit together with the hit flash and the bubble dunk
	Outline = {
		Ball = true,
		BallColor = Color3.fromRGB(255, 255, 255),
		BallTransparency = 0.4,
		Ducks = true,
		DuckColors = { Blue = Color3.fromRGB(70, 150, 255), Red = Color3.fromRGB(255, 80, 96) },
		DuckTransparency = 0.35,
		OthersMinTier = 2, -- graphics tier (1 Low .. 3 High) from which the other ducks keep their outline; below it only your own duck and the ball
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
	-- wave 2 (P3): nameplate chips. Lv chip left of the name in the owner's EquipTag style
	-- (Config.Progression.TagStyles), BOT chip on every bot in every mode, crown for the server
	-- champ (player attribute Crown), ranked tier icon (RankTier) in Ranked matches
	Chips = {
		LevelFormat = "Lv %d",
		BotText = "BOT",
		BotTop = Color3.fromRGB(220, 228, 246),
		BotBottom = Color3.fromRGB(170, 182, 210),
		BotStroke = Color3.fromRGB(30, 36, 86),
		ChipFill = Color3.fromRGB(26, 30, 60), -- chip background behind the gradient text
		CrownIcon = "👑",
		TierIcons = { Puddle = "💧", Pond = "🪷", Lake = "🧊", River = "🌊", Ocean = "🐳", Legend = "🏆" } :: { [string]: string },
		AspectPerChip = 0.55, -- extra pill width (x height) per chip, plus AspectPerChar per letter
	},
}

----------------------------------------------------------------------------------------------------
-- Graphics quality tiers (client Quality controller). The tier is the lowest of: the player's
-- saved Roblox graphics level (Automatic counts as High), a short frame-time probe after the arena
-- loads, and TouchMax on phones and tablets. Every effect reads its budget from Tiers[tier].
-- Levels: 1 = Low, 2 = Medium, 3 = High.
----------------------------------------------------------------------------------------------------
Config.Quality = {
	SavedLowMax = 3, -- saved graphics level 1..3 = Low
	SavedMediumMax = 6, -- 4..6 = Medium, 7..10 = High
	TouchMax = 2, -- touch devices (Input.Touch) never go above Medium; Low comes only from the saved level or the probe
	-- after the probe the tier keeps adapting (Quality.monitor): see the comment there
	Monitor = {
		Enabled = true,
		Window = 4, -- seconds averaged per window
		DropWindows = 2, -- slow windows in a row before the tier drops
		RecoverWindows = 8, -- smooth windows in a row before it rises again
		RecoverFrameTime = 1 / 56, -- "smooth": the average frame is faster than this
		RelapseSeconds = 90, -- dropping again this soon after a recovery keeps the tier down for the session
	},
	ProbeDelay = 4, -- seconds after the arena appears before the probe starts (loading hitches)
	ProbeSeconds = 3, -- frames averaged over this long
	MediumFrameTime = 1 / 48, -- average frame slower than this: at most Medium
	LowFrameTime = 1 / 32, -- slower than this: Low
	Tiers = {
		{ -- Low (slow devices: saved graphics 1-3 or a slow frame probe, phones included)
			Name = "Low",
			Particles = 0.3, -- water, underwater motes, menu sparkles: counts and rates x this
			Lifetime = 0.5, -- duck water effect lifetimes x this
			BoostFoam = false, -- long white foam trail behind a boosting duck
			TailMist = false, -- mist in the boost rooster tail
			SprayRepeats = 1, -- goal spray bursts
			ArenaDetail = 1, -- server parts/textures tagged MinQuality above this are hidden locally
			SparkStreams = 1, -- goal emitters per goal (of Config.Goal.SparkStreams / GlitterRings / 3)
			GlitterRings = 2,
			SuctionStreams = 1,
			GoalRate = 0.5, -- goal emitter rates x this
			GoalLight = false,
			CrowdRowsPerStrip = 4, -- seat rows drawn by one crowd strip (fans tiled up it)
			CrowdSectionLength = 60, -- studs per crowd strip along the stand (aisle gaps between)
			CrowdCheerRows = 12, -- rows from the front that jump on a goal (12 = lower tier only, 0 = none)
			Celebration = 0.4, -- dunk explosion particle counts x this
			Flakes = 0, -- tumbling confetti parts / mini ducks x this
			Rockets = 3,
			FlashLights = false, -- PointLight flashes in dunk explosions
			MenuDof = false,
			Bloom = false, -- post effects (Moods): none on Low
			SunRays = false,
			DuckOutlines = false, -- Highlight outlines on ducks (Effects); the ball keeps its outline on every tier
			HitFlash = false, -- the ball's white Highlight flash on a hit (Juice)
		},
		{ -- Medium (the most a touch device gets, TouchMax: phones and tablets; older PCs)
			Name = "Medium",
			Particles = 0.6,
			Lifetime = 0.8,
			BoostFoam = true,
			TailMist = false,
			SprayRepeats = 1,
			ArenaDetail = 2,
			SparkStreams = 2,
			GlitterRings = 4,
			SuctionStreams = 2,
			GoalRate = 0.7,
			GoalLight = true,
			CrowdRowsPerStrip = 3,
			CrowdSectionLength = 25,
			CrowdCheerRows = 24,
			Celebration = 0.6,
			Flakes = 0.3,
			Rockets = 5,
			FlashLights = true,
			MenuDof = true,
			Bloom = true,
			SunRays = false, -- a full-screen pass phones can do without
			DuckOutlines = true,
			HitFlash = true,
		},
		{ -- High
			Name = "High",
			Particles = 1,
			Lifetime = 1,
			BoostFoam = true,
			TailMist = true,
			SprayRepeats = 2,
			ArenaDetail = 3,
			SparkStreams = 3,
			GlitterRings = 8,
			SuctionStreams = 3,
			GoalRate = 1,
			GoalLight = true,
			CrowdRowsPerStrip = 2,
			CrowdSectionLength = 25,
			CrowdCheerRows = 24,
			Celebration = 1,
			Flakes = 1,
			Rockets = 7,
			FlashLights = true,
			MenuDof = true,
			Bloom = true,
			SunRays = true,
			DuckOutlines = true,
			HitFlash = true,
		},
	},
	-- goal emitters only run for a goal near the camera or in front of it, never in the home menu
	GoalNear = 70, -- studs from the goal mouth: always on
	GoalViewDistance = 420, -- further than this: off
	GoalViewCone = 0.35, -- dot(camera look, direction to the goal) above this counts as in view
	GoalCheckEvery = 0.2, -- seconds
}

export type QualityTier = typeof(Config.Quality.Tiers[1])

----------------------------------------------------------------------------------------------------
-- Audio. Ids stay empty until Syed has previewed and approved each sound (see docs/SOUNDS.md).
----------------------------------------------------------------------------------------------------
-- Physics never touches terrain: ducks and the ball are in Bodies, which skips the Default group.
Config.CollisionGroups = { Arena = "Arena", Bodies = "Bodies" }

Config.Water = {
	-- terrain water look (the pool is filled with real terrain water; see ArenaBuilder.fillWater)
	Color = Color3.fromRGB(10, 92, 156), -- clear pool blue, tuned in Studio (Syed: the old green-teal looked off)
	TerrainTransparency = 0.25, -- a little see-through so dived ducks and the floor tiles show (was 0)
	TerrainReflectance = 0.5,
	WaveSize = 0.12,
	WaveSpeed = 12,
	SplashSpeed = 16, -- vertical speed crossing the surface that makes a splash
	-- spray look (graphics spec 2): sun-lit, never glowing, never pure white
	SprayColorA = Color3.fromRGB(234, 246, 246), -- #EAF6F6
	SprayColorB = Color3.fromRGB(207, 232, 232), -- #CFE8E8
	FoamColor = Color3.fromRGB(242, 244, 238), -- #F2F4EE, warm off-white
	StreakSquash = 1.6, -- stretches droplet streaks along their velocity
	-- Splashes are tall like the trailer (11 s duck landing: a sheet several duck-heights high;
	-- 15 s / 26 s / clip3: the ball throws a column and spray fans higher than itself).
	Splash = { -- crown splash (2.1); sizes scale by power^0.5
		SheetSize = { 9, 19 }, -- was 6-13
		BallSheetSize = { 14, 27 }, -- was 9-16
		SheetLifetime = NumberRange.new(0.85, 1.05),
		Drops = 24, -- + DropsPerPower * power
		DropsPerPower = 36,
		DropSize = { 0.85, 0.35 },
		DropSpeed = NumberRange.new(35, 68), -- was 25-55; ~8-20 studs up
		DropSpread = 32, -- degrees from vertical (narrower = taller crown)
		Mist = 3, -- + MistPerPower * power
		MistPerPower = 3,
		MistSize = { 4, 12 },
		RingSize = { 4, 15 },
		BallRingSize = { 9, 26 },
		BallColumn = 40, -- tall narrow streaks when the ball drops in (2.2)
		ColumnSpeed = NumberRange.new(55, 85), -- ~20-30 studs up, higher than the ball
		BallSlant = 0.35, -- share of the ball's horizontal speed that adds to its splash (wall slams)
		-- dive entry (duck plunging from the surface): a narrow sheet, a ring and a burst of bubbles
		DiveSpeed = 14, -- downward speed through DiveDepth that counts as a dive entry
		DiveDepth = 1.6, -- studs below the surface
		DiveSheetScale = 0.7, -- x SheetSize
		DiveDrops = 18,
		DiveBubbles = 24,
		-- burst out of a deep dive (trailer 2.8 s, clip2 0:29): a white column round the duck
		BurstMinDepth = 5, -- deepest point of the dive, studs below the surface
		SoundGap = 0.08, -- seconds between splash sounds (Splash / BigSplash), whoever splashed
		BigSoundPower = 1.5, -- a splash this strong (or the ball landing) plays BigSplash, weaker ones Splash
		BurstColumn = 34,
		BurstColumnSpeed = NumberRange.new(50, 80),
		BurstPower = 2.2, -- crown splash power on top of the column
	},
	Wake = {
		MinSpeed = 6,
		RatePerSpeed = 0.6,
		MaxRate = 30,
		RippleEvery = 0.25,
		IdleRippleEvery = 1.1,
		BoostRate = 26, -- long white foam trail behind a boosting duck (clip3)
		BoostLifetime = NumberRange.new(2.4, 3.2),
	},
	Bow = { MinSpeed = 28, RatePerSpeed = 2, MaxRate = 60 },
	Tail = { StreakRate = 140, MistRate = 40 }, -- boost rooster tail (2.4)
	BallTrail = { MinSpeed = 60, Lifetime = 0.15, Transparency = 0.6, LightEmission = 0.3 }, -- 2.7
	-- the ball's blob shadow is bigger and darker than Config.Effects.Shadow (clip3: a long dark
	-- ellipse on the water under the flying ball)
	BallShadow = { SizeScale = 1.25, Stretch = 2.0, TransparencyFar = 0.62 },
	BubbleRate = 40, -- per second behind a body moving under water (was 30)
	BubbleIdleRate = 8,
	-- foam islands on the surface (1.4); skipped until Config.Textures.FoamPatches has an id
	Foam = {
		Lift = 0.12, -- above Geo.WaterY (raise to 0.2 if the waves hide it)
		Margin = 2, -- foam stays where ArenaGeometry.signedDistance < -Margin
		Color = Color3.fromRGB(238, 241, 232), -- #EEF1E8
		Tile = 72, -- studs per texture tile (top and bottom layers); was 48: fewer islands
		TopTransparency = 0.66, -- was 0.55, which read as ~30% white blotches on the blue water
		BottomTransparency = 0.72, -- was 0.6
		-- denser foam churned up in front of each goal mouth
		GoalPatch = { Size = Vector2.new(26, 34), Inset = 4, Tile = 30, Transparency = 0.45 },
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
		DuckEyeWhites = "87008212453594",
		DuckPupils = "92949501093309",
		DuckEyeShine = "118542328368131",
		HatMohawk = "134584884147456",
		HatGogglesStrap = "88204876330112",
		HatGogglesLenses = "94714500542487",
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
		-- v3 vinyl ball (tools/meshgen v3, UV-mapped), imported on Teamz3808. The Duck3 / Hat3 slots are
		-- for duck A "Trailer match" (Syed's pick, 2026-12-11; tools/blender/duck/export_game.py ->
		-- assets/meshes/Duck3*.obj, Hat3*.obj): empty until that export is uploaded, so ducks stay v2.
		-- The first v3 duck's old uploads do NOT fit these slots (different meshes and UVs). Fill all
		-- nine Duck3 ids together with the three map ids in src/shared/Looks/Duck3Body.model.json.
		Duck3Body = "99863068233308",
		Duck3Wings = "76125929901240",
		Duck3BeakUpper = "79581574009142",
		Duck3BeakLower = "102931214541495",
		Duck3Mouth = "87888541456026",
		Duck3EyeWhites = "137069614109143",
		Duck3Iris = "93572070712297",
		Duck3Pupils = "92226550726634",
		Duck3EyeShine = "105520638390161",
		Hat3Mohawk = "85150200648798",
		Hat3GogglesStrap = "87005065554078",
		Hat3GogglesLenses = "90923514354590",
		Ball3PanelA = "140638030503111",
		Ball3PanelB = "101050761504593",
		Ball3PanelC = "78121848502401",
		Ball3PanelWhite = "102587622321265",
		Ball3Cap = "101378265733019",
		GoalWaveRing = "133559774962147", -- unit ring for the inward-flowing goal water (Crowd)
		-- goal whirlpool shells (Config.Goal.Whirlpool; assets/meshes/GoalWhirlpool.obj holds all four).
		-- Empty = the old goal FX stay. Fill all four, paste the map ids into src/shared/Looks/Goal*.model.json
		-- and then set Config.Goal.Whirlpool.LooksUploaded = true
		GoalWaterBody = "72385974510469",
		GoalFoamArms = "95934552801669",
		GoalLipFoam = "102368852876794",
		GoalThroat = "87211719165487",
		-- assets/meshes/MountainRing.obj (tools/blender/env/mountains.py): the desert mountain ring.
		-- Loaded by ArenaBuilder itself (not MeshKit); empty = the wedge mountains and hills stay.
		MountainRing = "91809971251937",
	} :: { [string]: string },
	-- Which PBR look (a SurfaceAppearance in src/shared/Looks, holding the assets/textures/pbr map ids)
	-- each v3 MeshPart wears. Looks are built by Rojo, because a script can't set a SurfaceAppearance's
	-- maps and AssetService:CreateSurfaceAppearanceAsync only takes EditableImages. AlphaMode Overlay
	-- lets the part colour (team / shop colour) show through the colour map's alpha.
	Pbr = {
		Duck3Body = "Duck3Body",
		Ball3PanelA = "Ball3",
		Ball3PanelB = "Ball3",
		Ball3PanelC = "Ball3",
		Ball3PanelWhite = "Ball3",
		Ball3Cap = "Ball3",
		GoalWaterBody = "GoalWaterBody",
		GoalFoamArms = "GoalFoamArms",
		GoalLipFoam = "GoalLipFoam",
		GoalThroat = "GoalThroat",
	} :: { [string]: string },
}

-- v3 glossy rubber duck (DuckModel meshDuck3): colours of the plain-material pieces, and where the
-- face glyph panels sit (must match tools/meshgen v3 eye and beak positions).
Config.Duck3 = {
	Sclera = Color3.fromRGB(250, 250, 248),
	Iris = Color3.fromRGB(170, 196, 216), -- pale grey-blue, like Syed's original
	Mouth = Color3.fromRGB(176, 46, 30), -- inside the open beak (Duck3Mouth lines both bill halves)
	Mohawk = Color3.fromRGB(196, 150, 238), -- pastel purple
	GogglesRim = Color3.fromRGB(246, 150, 190), -- pink rubber rim and strap
	GogglesLens = Color3.fromRGB(220, 240, 255),
	-- duck A: eyeball centres (+-0.446, 1.779, -1.507) r 0.31, iris centres x +-0.53; lid front z -1.90;
	-- upper beak tip (0, 1.27, -2.44), lower beak tip (0, 0.82, -2.13), bill hinge (0, 1.20, -1.50)
	-- FrontZ: just in front of the lids (the glyph panels); BrowZ: the angry brows rest on the forehead
	-- above the lids (it is at z -1.63 there). No MouthY / MouthZ: this duck builds no surprised "O"
	-- blob, its bill is already open (a blob between the bill tips reads as a ball held in the beak).
	Face = { EyeX = 0.49, EyeY = 1.80, FrontZ = -1.90, BrowZ = -1.74 },
	-- share of Config.Expressions.LookMax this duck's pupils use: its eyes face a little sideways, so
	-- a full flat shift carries the iris over the lid and the outer rim (the mesh clears the eyeball
	-- itself up to the full LookMax either way)
	LookScale = 0.65,
	-- Goal cutscene wing flap for this duck (the free tips are short, so they move less than the v2
	-- wings' 0.5 / 0.35): sideways spread as a fraction of the piece width, and lift in studs.
	-- The tip roots are buried about 0.5 studs inside the body, so the flap never opens a gap.
	WingSpread = 0.2,
	WingLift = 0.12,
	-- Set true by hand once the three Duck3Body map ids are pasted into
	-- src/shared/Looks/Duck3Body.model.json. Until then the v2 duck stays, so mesh ids without map
	-- ids can never show an unpainted duck (same idea as Config.Goal.Whirlpool.LooksUploaded).
	LookUploaded = true,
}

----------------------------------------------------------------------------------------------------
-- Generated textures (tools/texgen -> assets/textures), uploaded once in Studio. Use
-- Config.texture(name, fallback): it returns "rbxassetid://<id>" once the id is filled in, else the
-- built-in fallback so nothing breaks before the upload.
----------------------------------------------------------------------------------------------------
Config.Textures = {
	Bubble = "110948753872078", -- assets/textures/bubble.png
	GoalFoam = "70388592864611", -- assets/textures/pbr/GoalFoam_Color.png (foam streaks flowing into the funnel)
	ChevronOverlay = "98037025343938", -- assets/textures/chevron_overlay.png
	CrowdRow = "101839248602044", -- assets/textures/crowd_row.png (old flat crowd, fallback only)
	CrowdRowA = "92328749742775", -- assets/textures/crowd_row_a.png (lower tier)
	CrowdRowB = "93066373535908", -- assets/textures/crowd_row_b.png (lower tier, second variant)
	CrowdFar = "123013393214191", -- assets/textures/crowd_far.png (upper tier, denser)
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
	-- Environment pass 2 (tools/blender/env). All empty until Syed approves the uploads; each one
	-- falls back to today's look while empty (default sky, wedge mountains, tinted pool_tile.png,
	-- Concrete wall, crowd_row_a/b strips).
	SkyBk = "119211435706662", -- assets/textures/sky/sky_bk.png  (the skybox is used only when all six are filled)
	SkyDn = "73076177136447", -- assets/textures/sky/sky_dn.png
	SkyFt = "110157938974277", -- assets/textures/sky/sky_ft.png
	SkyLf = "71473425841770", -- assets/textures/sky/sky_lf.png
	SkyRt = "131114251868198", -- assets/textures/sky/sky_rt.png
	SkyUp = "109846003781107", -- assets/textures/sky/sky_up.png
	MountainRing = "136035943176452", -- assets/textures/mountain_ring.png (colour map of Config.Meshes.Ids.MountainRing)
	PoolTileTeal = "104106652385832", -- assets/textures/pool_tile_teal.png (teal floor tiles with soft caustics)
	-- assets/textures/pbr/Sandstone_Color.png: put the id here AND the three Sandstone map ids in
	-- default.project.json (MaterialService.Sandstone); a script cannot set a MaterialVariant's maps
	SandstoneColor = "94272294165001",
	CrowdDucksA = "123692423487061", -- assets/textures/crowd_ducks_a.png (rendered from the game's duck mesh; lower tier)
	CrowdDucksB = "118317682330375", -- assets/textures/crowd_ducks_b.png
	CrowdDucksFar = "124256180421569", -- assets/textures/crowd_ducks_far.png (two ranks; upper tier)
	CrowdDucksRed = "83138744174399", -- assets/textures/crowd_ducks_red.png (team section behind the red goal)
	CrowdDucksBlue = "122756789598020", -- assets/textures/crowd_ducks_blue.png
} :: { [string]: string }

function Config.texture(name: string, fallback: string): string
	local id = Config.Textures[name]
	local n = if id then string.match(id, "%d+") else nil
	return if n then "rbxassetid://" .. n else fallback
end

-- A slot: Id is the one sound (or the first variant); Ids, when set, lists variants played at random.
-- Ids are Syed's picks (docs/SOUNDS.md); an empty Id stays silent.
export type SoundEntry = { Id: string, Volume: number, Ids: { string }? }

Config.Sounds = {
	Splash = { Id = "9117946641", Ids = { "9117946641", "9117947974" }, Volume = 0.6 },
	BigSplash = { Id = "9117940443", Ids = { "9117940443", "9117942767" }, Volume = 0.8 },
	BallHit = { Id = "9119319842", Volume = 0.7 },
	BallHitHard = { Id = "4458219865", Volume = 0.9 },
	Boost = { Id = "9120591369", Volume = 0.4 }, -- looped while boosting
	Jump = { Id = "117021636310112", Volume = 0.5 },
	Quack = { Id = "99644023500630", Volume = 0.6 },
	CrowdGasp = { Id = "112505990385783", Volume = 0.8 }, -- near miss ("OOOH!")
	Trick = { Id = "1839997929", Volume = 0.6 }, -- our own trick callout
	Bonk = { Id = "83468484649065", Volume = 0.5 }, -- hard duck-on-duck bump
	Emote = { Id = "72264591133889", Volume = 0.5 }, -- emote / quick-chat pop
	Goal = { Id = "77661182776010", Volume = 1 },
	CrowdLoop = { Id = "92992847410436", Volume = 0.35 }, -- looped
	CrowdCheer = { Id = "122540217912958", Ids = { "122540217912958", "82729512768591", "95167383414860" }, Volume = 0.9 },
	Countdown = { Id = "118321728499028", Volume = 0.7 },
	Whistle = { Id = "9118115021", Volume = 0.8 },
	Horn = { Id = "711198008", Volume = 0.9 }, -- stadium air horn on GO and at full time (falls back to Whistle)
	Underwater = { Id = "9126147241", Volume = 0.5 }, -- looped while the camera is under water
	DunkConfetti = { Id = "119895178119003", Volume = 0.9 }, -- cannon pops
	DunkBubbles = { Id = "109359226723492", Volume = 0.9 }, -- big bubble pop
	DunkFireworks = { Id = "108875729772405", Volume = 0.9 }, -- rocket bursts
	ChestOpen = { Id = "101084698363197", Volume = 0.8 },
	TutorialStep = { Id = "18448089848", Volume = 0.7 }, -- tutorial: a step done ("Nice!")
	TutorialFinish = { Id = "81614326929268", Volume = 0.9 }, -- tutorial: finished
	UiClick = { Id = "117649901456711", Volume = 0.5 }, -- home screen buttons
	UiSwoosh = { Id = "134487107455539", Volume = 0.4 }, -- a home menu screen slides in
	UiInvite = { Id = "103324063373698", Volume = 0.7 }, -- a squad invite arrives
	Purchase = { Id = "90531793028786", Volume = 0.7 },
	-- wave 2 (docs/SPEC_WAVE2.md); all silent until Syed approves an id
	Squeak = { Id = "", Volume = 0.6 }, -- rubber-duck squeak on every ball hit and bump (signature sound)
	DiveIn = { Id = "", Volume = 0.6 }, -- a duck dives under
	BurstOut = { Id = "", Volume = 0.7 }, -- a duck bursts out of the water after a dive
	StripWhoosh = { Id = "", Volume = 0.6 }, -- a duck or the ball rides a boost strip
	SuctionHum = { Id = "", Volume = 0.5 }, -- looped near a goal, rising as the ball gets close (warns defenders)
	Tick = { Id = "", Volume = 0.6 }, -- each of the last 10 seconds of the match
	Buzzer = { Id = "", Volume = 0.9 }, -- full-time buzzer at 0:00
	CameraFlash = { Id = "", Volume = 0.4 }, -- paparazzi camera flashes during goal replays
	NewItem = { Id = "", Volume = 0.8 }, -- a new hat/item is given (starter hat, chest item)
	AwardPop = { Id = "", Volume = 0.7 }, -- each award badge pops on the results screen
	ResultsWin = { Id = "", Volume = 0.9 }, -- results screen, your team won
	ResultsLose = { Id = "", Volume = 0.7 }, -- results screen, your team lost (friendly, not sad)
	CountdownTick = { Id = "", Volume = 0.6 }, -- next-kickoff countdown on the results screen
	BonkSpin = { Id = "", Volume = 0.6 }, -- a duck spins out after a Quack Bonk
	BuzzerBeater = { Id = "", Volume = 0.9 }, -- a goal scored after 0:00 (buzzer-beater)
	Sploosh = { Id = "", Volume = 0.6 }, -- the SPLOOSH comic word on a big splash
	LevelUp = { Id = "", Volume = 0.8 }, -- you reach a new level
	QuestDone = { Id = "", Volume = 0.7 }, -- a daily quest is completed
	StreakDay = { Id = "", Volume = 0.7 }, -- daily streak reward claimed
	Unlock = { Id = "", Volume = 0.8 }, -- a collection duck or name-tag style unlocks
	GoldenStart = { Id = "", Volume = 0.9 }, -- a Golden Ball event starts
	Crown = { Id = "", Volume = 0.7 }, -- you take the server crown
	RankUp = { Id = "", Volume = 0.9 }, -- you go up a ranked tier
	-- goal celebration cutscenes (Config.Cutscene)
	CelebShout = { Id = "99493921142707", Volume = 1 }, -- the long "QUACKUUU!" shout as the Quackuuu! duck lands
	CelebQuack = { Id = "6239232266", Volume = 0.9 }, -- a loud honking QUACK (each beat of Quack Attack, layered per duck)
	CelebGeyser = { Id = "9120558177", Volume = 0.9 }, -- a geyser roaring up (Geyser Launch)
	CelebWhoosh = { Id = "9125648149", Volume = 0.7 }, -- a fast spin/launch whoosh (the leap, the geyser launch)
} :: { [string]: SoundEntry }
-- background music: the tracks take turns, one per match
Config.Music = { Id = "106305358189075", Ids = { "106305358189075", "85489731488738" }, Volume = 0.3 } :: SoundEntry

-- Shop and cosmetics (docs/PLAN_SHOP.md). Everything here is looks only: nothing changes speed,
-- boost, jump, dive, ball power or the duck's collision sphere. Prices are in Bread (earned in
-- matches, or bought in bundles). Product and pass ids stay 0 until Syed creates them on his
-- account; the shop shows "Coming soon" for anything at 0.
export type ShopItem = {
	Id: string,
	Kind: string, -- "Hat" | "Color" | "Trail" | "Dunk" | "Celebration"
	Name: string,
	Price: number, -- Bread; 0 = free for everyone
	Icon: string, -- emoji shown on the shop card
	Color: Color3?, -- Color items: body colour; others: card tint
	Material: Enum.Material?, -- Color items: body material (Chrome, Lava Glow)
	Reflectance: number?,
	Sparkle: boolean?, -- Color items: twinkling stars on the body (Galaxy)
	Vip: boolean?, -- only VIP pass owners can equip it
	Earned: boolean?, -- wave 2: earned only (levels, streak, milestones); never sold, never in the chest
	Chest: boolean?, -- can drop from the free post-match chest
	Blurb: string?,
}
Config.Shop = {
	DataStore = "DuckDuckGoalPlayers_v1",
	AutosaveSeconds = 120,
	LockStaleSeconds = 300, -- a session lock not refreshed for this long is stale (its server crashed);
	-- locks are refreshed on every autosave, so this must stay well over AutosaveSeconds
	RestyleCooldown = 1, -- seconds between rebuilds of one duck's hat/colour (the latest pick wins)
	UiScaleMinTouch = 0.7, -- shop screens' UIScale floor on touch, so 15 px text stays >= 10.5 px
	-- currency display name and icon (Syed, Dec 10); the saved field and code names stay "Bread"
	CurrencyName = "Splash Coins",
	CurrencyShort = "COINS",
	CurrencyIcon = "💧",
	StartingBread = 250, -- new profiles only (wave 2)
	MaxBread = 10_000_000,
	RequestsPerSecond = 6, -- buy/equip requests a player may send per second
	-- a temporary profile (the save failed to load) can't buy: nothing it gets would be kept
	NoSaveBuyText = "Shopping is paused: your items can't be saved right now. Rejoin later!",
	NoSaveReceiptText = "Your Splash Coins will arrive once saving works again. Try rejoining!",
	Rewards = {
		Played = 25,
		Win = 25,
		Goal = 10,
		Assist = 5,
		Save = 5,
		Shot = 2,
		Mvp = 15,
		Cap = 150, -- most Bread from one match (before the VIP bonus)
		MinSeconds = 60, -- a player must have been in the match this long to earn
		-- AFK guard: a player earns anything (Played, chest...) only with at least ActiveTouches ball
		-- touches or ActiveDistance studs swum while unfrozen this match; the Win bonus needs a touch
		-- or WinDistance studs
		ActiveTouches = 1,
		ActiveDistance = 150,
		WinDistance = 400,
		-- bot games pay less on easier difficulties (Match passes the scale to Shop.rewardMatch)
		BotDifficultyScale = { Easy = 0.7, Medium = 0.7, Hard = 1 } :: { [string]: number },
	},
	Chest = {
		ItemChance = 0.12, -- else Bread (was 0.25: the chest gave away its 12 items, 46% of the shop, in about 41 matches)
		ItemTouches = 3, -- ball touches this match needed for an item (fewer: coins); the guaranteed first chest is exempt
		BreadMin = 20,
		BreadMax = 60,
		GuaranteedFirst = true, -- a player's first chest is always an item (Flags.FirstChestDone)
	},
	Vip = {
		PassId = 2117779172, -- "VIP Duck" game pass, 299 R$ (Teamz3808, universe 10783891133)
		Price = 299, -- shown on the card only; Roblox charges what the pass is set to
		BreadMultiplier = 1.5,
		ColorId = "Gold", -- equipped automatically when the pass is bought
		TagColor = Color3.fromRGB(255, 205, 60),
	},
	Bundles = {
		{ ProductId = 3742593787, Robux = 80, Bread = 500, Name = "Coin Pouch" },
		{ ProductId = 3742594004, Robux = 200, Bread = 1400, Name = "Coin Bucket" },
		{ ProductId = 3742594150, Robux = 450, Bread = 3500, Name = "Coin Barrel" },
		{ ProductId = 3742594252, Robux = 1000, Bread = 8500, Name = "Coin Fountain" },
	} :: { { ProductId: number, Robux: number, Bread: number, Name: string } },
	-- Starter Pack: a developer product with FIXED contents (never random): the Items below plus Bread.
	-- Hidden while ProductId is 0 (Syed creates the product on Roblox, then the id goes here). Shown
	-- first in the coins tab until the player owns every item in it. Robux is only the fallback
	-- shown until the live price loads.
	StarterPack = { ProductId = 0, Robux = 99, Bread = 500, Name = "Starter Pack", Items = { "Fire", "Confetti" } } :: { ProductId: number, Robux: number, Bread: number, Name: string, Items: { string }? },
	-- Tag (name-tag style, wave 2) is equipped like the others but isn't part of the duck's look
	Defaults = { Hat = "None", Color = "Classic", Trail = "NoTrail", Dunk = "NoDunk", Tag = "TagPlain", Celebration = "Quackuuu" } :: { [string]: string },
	Kinds = { "Hat", "Color", "Trail", "Dunk", "Celebration" },
	Items = {
		-- hats
		{ Id = "None", Kind = "Hat", Name = "No Hat", Price = 0, Icon = "🦆" },
		{ Id = "Goggles", Kind = "Hat", Name = "Goggles", Price = 0, Icon = "🥽" },
		{ Id = "Mohawk", Kind = "Hat", Name = "Mohawk", Price = 300, Icon = "🤘", Chest = true },
		{ Id = "PropellerCap", Kind = "Hat", Name = "Propeller Cap", Price = 450, Icon = "🧢", Chest = true },
		{ Id = "CowboyHat", Kind = "Hat", Name = "Cowboy Hat", Price = 600, Icon = "🤠", Chest = true },
		{ Id = "PirateHat", Kind = "Hat", Name = "Pirate Hat", Price = 750, Icon = "🏴‍☠️", Chest = true },
		{ Id = "VikingHelmet", Kind = "Hat", Name = "Viking Helmet", Price = 1000, Icon = "⚔️", Chest = true },
		{ Id = "Crown", Kind = "Hat", Name = "Crown", Price = 1500, Icon = "👑", Chest = true },
		-- colours: the seven M1 colours are free
		{ Id = "Classic", Kind = "Color", Name = "Classic", Price = 0, Icon = "🟡", Color = Color3.fromRGB(214, 236, 60) },
		{ Id = "Sunny", Kind = "Color", Name = "Sunny", Price = 0, Icon = "🟡", Color = Color3.fromRGB(255, 214, 40) },
		{ Id = "Cherry", Kind = "Color", Name = "Cherry", Price = 0, Icon = "🔴", Color = Color3.fromRGB(246, 70, 70) },
		{ Id = "Grape", Kind = "Color", Name = "Grape", Price = 0, Icon = "🟣", Color = Color3.fromRGB(214, 92, 220) },
		{ Id = "Tangerine", Kind = "Color", Name = "Tangerine", Price = 0, Icon = "🟠", Color = Color3.fromRGB(255, 150, 40) },
		{ Id = "Lime", Kind = "Color", Name = "Lime", Price = 0, Icon = "🟢", Color = Color3.fromRGB(80, 220, 120) },
		{ Id = "Sky", Kind = "Color", Name = "Sky", Price = 0, Icon = "🔵", Color = Color3.fromRGB(90, 190, 255) },
		{ Id = "Bubblegum", Kind = "Color", Name = "Bubblegum", Price = 200, Icon = "🩷", Color = Color3.fromRGB(255, 140, 200), Chest = true },
		{ Id = "Mint", Kind = "Color", Name = "Mint", Price = 200, Icon = "🩵", Color = Color3.fromRGB(150, 245, 210), Chest = true },
		{ Id = "Midnight", Kind = "Color", Name = "Midnight", Price = 400, Icon = "🌙", Color = Color3.fromRGB(46, 52, 110), Reflectance = 0.15, Chest = true },
		{
			Id = "LavaGlow",
			Kind = "Color",
			Name = "Lava Glow",
			Price = 800,
			Icon = "🌋",
			Color = Color3.fromRGB(255, 96, 30),
			Material = Enum.Material.Neon,
			Chest = true,
		},
		{
			Id = "Chrome",
			Kind = "Color",
			Name = "Chrome",
			Price = 1200,
			Icon = "🪩",
			Color = Color3.fromRGB(205, 212, 225),
			Material = Enum.Material.Metal,
			Reflectance = 0.55,
		},
		{
			Id = "Galaxy",
			Kind = "Color",
			Name = "Galaxy",
			Price = 1500,
			Icon = "🌌",
			Color = Color3.fromRGB(70, 30, 140),
			Reflectance = 0.2,
			Sparkle = true,
		},
		{
			Id = "Gold",
			Kind = "Color",
			Name = "VIP Gold",
			Price = 0,
			Icon = "🏆",
			Color = Color3.fromRGB(255, 196, 40),
			Material = Enum.Material.Metal,
			Reflectance = 0.35,
			Vip = true,
		},
		-- boost trails (drawn on every client while the duck boosts)
		{ Id = "NoTrail", Kind = "Trail", Name = "Standard", Price = 0, Icon = "💨" },
		{ Id = "Rainbow", Kind = "Trail", Name = "Rainbow", Price = 600, Icon = "🌈", Chest = true, Blurb = "A rainbow streak behind your boost" },
		{ Id = "Bubbles", Kind = "Trail", Name = "Bubbles", Price = 900, Icon = "🫧", Chest = true, Blurb = "A stream of shiny bubbles" },
		{ Id = "Fire", Kind = "Trail", Name = "Fire", Price = 1500, Icon = "🔥", Blurb = "Flames and sparks off your tail" },
		-- dunk explosions (everyone sees the scorer's)
		{ Id = "NoDunk", Kind = "Dunk", Name = "Standard", Price = 0, Icon = "💦" },
		{ Id = "Confetti", Kind = "Dunk", Name = "Confetti Cannon", Price = 1000, Icon = "🎉", Blurb = "Two cannons blast confetti across the pool" },
		{ Id = "BubbleBurst", Kind = "Dunk", Name = "Bubble Burst", Price = 1500, Icon = "🫧", Blurb = "A giant bubble swells and pops into hundreds" },
		{ Id = "Fireworks", Kind = "Dunk", Name = "Fireworks", Price = 2500, Icon = "🎆", Blurb = "Rockets burst into colour under the dome" },
		-- goal celebrations (a cutscene everyone watches after you score; Config.Cutscene). Free for now
		{ Id = "Quackuuu", Kind = "Celebration", Name = "Quackuuu!", Price = 0, Icon = "🌀", Blurb = "Leap, spin, SPLASH, and shout it to the dome" },
		{ Id = "QuackAttack", Kind = "Celebration", Name = "Quack Attack", Price = 0, Icon = "📣", Blurb = "Your whole team quacks the other team into the water" },
		{ Id = "Geyser", Kind = "Celebration", Name = "Geyser Launch", Price = 0, Icon = "⛲", Blurb = "A geyser blasts you sky-high for a belly flop" },
		-- earned duck collection (wave 2): granted by milestones (Config.Progression.Collection)
		{ Id = "PondPal", Kind = "Color", Name = "Pond Pal", Price = 0, Earned = true, Icon = "🦆", Color = Color3.fromRGB(40, 190, 180) },
		{ Id = "BathBomb", Kind = "Color", Name = "Bath Bomb", Price = 0, Earned = true, Icon = "🛁", Color = Color3.fromRGB(255, 120, 200), Sparkle = true },
		{ Id = "SunsetDuck", Kind = "Color", Name = "Sunset", Price = 0, Earned = true, Icon = "🌅", Color = Color3.fromRGB(255, 130, 110) },
		{ Id = "SplashHero", Kind = "Color", Name = "Splash Hero", Price = 0, Earned = true, Icon = "💦", Color = Color3.fromRGB(40, 220, 255) },
		{ Id = "Lifeguard", Kind = "Color", Name = "Lifeguard", Price = 0, Earned = true, Icon = "🛟", Color = Color3.fromRGB(235, 50, 50) },
		{ Id = "Trickster", Kind = "Color", Name = "Trickster", Price = 0, Earned = true, Icon = "🌀", Color = Color3.fromRGB(150, 255, 60), Material = Enum.Material.Neon },
		{ Id = "GoldenHour", Kind = "Color", Name = "Golden Hour", Price = 0, Earned = true, Icon = "🌟", Color = Color3.fromRGB(240, 170, 60), Material = Enum.Material.Metal, Reflectance = 0.15 },
		{ Id = "Champion", Kind = "Color", Name = "Champion", Price = 0, Earned = true, Icon = "🏅", Color = Color3.fromRGB(245, 240, 230), Reflectance = 0.3 },
		{ Id = "LakeLegend", Kind = "Color", Name = "Lake Legend", Price = 0, Earned = true, Icon = "🧊", Color = Color3.fromRGB(170, 220, 255), Material = Enum.Material.Ice },
		{ Id = "NightOwl", Kind = "Color", Name = "Night Owl", Price = 0, Earned = true, Icon = "🦉", Color = Color3.fromRGB(140, 70, 230), Material = Enum.Material.Neon },
		{ Id = "Diamond", Kind = "Color", Name = "Diamond", Price = 0, Earned = true, Icon = "💎", Color = Color3.fromRGB(200, 240, 255), Material = Enum.Material.Glass, Reflectance = 0.5 },
		-- name-tag styles (wave 2): TagPlain is free for everyone; the rest are earned. Gradient and
		-- stroke colours are in Config.Progression.TagStyles (keyed by these ids)
		{ Id = "TagPlain", Kind = "Tag", Name = "Plain", Price = 0, Icon = "🏷️" },
		{ Id = "TagSplash", Kind = "Tag", Name = "Splash", Price = 0, Earned = true, Icon = "💧" },
		{ Id = "TagStreaky", Kind = "Tag", Name = "Streaky", Price = 0, Earned = true, Icon = "🔥" },
		{ Id = "TagSunset", Kind = "Tag", Name = "Sunset", Price = 0, Earned = true, Icon = "🌇" },
		{ Id = "TagBubblegum", Kind = "Tag", Name = "Bubblegum", Price = 0, Earned = true, Icon = "🍬" },
		{ Id = "TagRainbow", Kind = "Tag", Name = "Rainbow", Price = 0, Earned = true, Icon = "🌈" },
		{ Id = "TagGalaxy", Kind = "Tag", Name = "Galaxy", Price = 0, Earned = true, Icon = "🌌" },
	} :: { ShopItem },
	-- Bots wear random shop items so players see what's for sale: chance a bot has a trail or a dunk
	BotTrailChance = 0.4,
	BotDunkChance = 0.35,
}

-- Dunk explosions and boost trails (Celebrations controller, drawn on every client)
Config.Celebrations = {
	PillSeconds = 3.2, -- "NAME · FIREWORKS DUNK" pill
	-- particle counts, rockets, flakes and light flashes follow the graphics tier (Config.Quality)
	Confetti = {
		Colors = {
			Color3.fromRGB(255, 70, 90),
			Color3.fromRGB(255, 205, 50),
			Color3.fromRGB(70, 200, 255),
			Color3.fromRGB(120, 230, 90),
			Color3.fromRGB(230, 110, 255),
		},
		Blasts = 3, -- bursts per cannon, 0.35 s apart
		PerBlast = 90,
		Speed = { 70, 120 },
		Spread = 26, -- degrees
	},
	Bubbles = {
		GrowTime = 0.9,
		Size = 26, -- giant bubble diameter at full size
		PopCount = 160,
		Speed = { 20, 60 },
	},
	Fireworks = {
		Rockets = 7,
		Interval = 0.26, -- seconds between launches (randomised +-30%)
		Spread = 16, -- studs either side of the goal the rockets launch from
		Rise = { 45, 70 }, -- studs a rocket climbs
		RiseTime = 0.9,
		BurstCount = 90, -- streaks in a shell (the willow glitter adds 60% more)
		BurstSpeed = { 30, 36 }, -- narrow, so each shell bursts round
		Drag = 1.3,
		Gravity = 9,
		Life = { 1.3, 1.8 },
		CrackleAt = 0.9, -- seconds after the burst
		CrackleCount = 60,
		Colors = {
			Color3.fromRGB(255, 80, 80),
			Color3.fromRGB(255, 210, 60),
			Color3.fromRGB(80, 200, 255),
			Color3.fromRGB(150, 255, 120),
			Color3.fromRGB(255, 120, 230),
		},
	},
	PropellerSpin = 720, -- degrees per second
}

-- Goal celebration cutscenes (docs/PLAN_CELEBRATIONS.md, GoalCutscene controller). After the goal
-- banner (Config.Match.GoalBanner) every client wipes into the scorer's celebration, staged on the
-- water in front of the goal that was scored into with local clones of the ducks, then wipes into the
-- goal replay. Distances are studs in stage space: the scorer at the origin facing out toward the
-- pool (-Z), the goal behind (+Z), +X to the scorer's left as the camera sees it. Times are seconds of
-- cutscene time (slow motion stretches them).
Config.Cutscene = {
	Enabled = true,
	StageInset = 36, -- stage centre this far in from the end wall the goal is on
	FloatY = 0.35, -- a floating duck's centre above the water
	MateSpots = { Vector3.new(-8, 0, 5), Vector3.new(8, 0, 5) }, -- teammates behind and beside the scorer
	FoeLine = 15, -- Quack Attack: the other team floats this far in front, facing back
	FoeSpread = 7,
	WipeWord = "CELEBRATE", -- on the chevron wipe into the cutscene
	EndSlack = 0.4, -- the server's phase runs this much past Length (the wipe out, lag)
	Letterbox = 0.085, -- bar height (share of the screen)
	CardDelay = 0.35, -- title card (team tab, scorer, move name) slides in...
	CardHold = 2.6, -- ...and stays this long
	ShoutTextSize = 110, -- the big word at the climax (scaled with the screen)
	TouchScale = 0.6, -- particle counts on touch devices
	ShakeDecay = 4,
	-- per celebration: Length (cutscene seconds), Shout (word slammed on screen) and ShoutAt,
	-- SlowMo windows { At, Width, Speed } (playback speed dips to Speed around At), and Shots: camera
	-- moves { T0, T1, From, To, Look, LookTo?, Fov, FovTo? } in stage space, eased; Look points are
	-- relative to the scorer's live position when Track is set
	Moves = {
		Quackuuu = {
			Length = 4.8,
			Shout = "QUACKUUU!",
			ShoutAt = 2.05,
			SwimFrom = 9, -- starts this far back (toward the goal) and swims at the camera
			LeapAt = 1.05, -- crouch before this, take off at it
			LeapTime = 1.0, -- in the air
			LeapHeight = 10,
			Spins = 1, -- full turns in the air
			ChestOut = 28, -- degrees the duck leans back for the shout
			SlowMo = { { At = 1.55, Width = 0.5, Speed = 0.3 } },
			Shots = {
				{ T0 = 0, T1 = 1.05, From = Vector3.new(-9, 3, -22), To = Vector3.new(-5, 2.2, -16), Look = Vector3.new(0, 1.5, 0), Fov = 50, Track = true },
				{ T0 = 1.05, T1 = 2.05, From = Vector3.new(6, 0.8, -13), To = Vector3.new(4, 1.2, -11), Look = Vector3.new(0, 3, 0), Fov = 62, Track = true },
				{ T0 = 2.05, T1 = 4.8, From = Vector3.new(0, 1.2, -9), To = Vector3.new(-7, 2.6, -10.5), Look = Vector3.new(0, 2, 0), Fov = 58, FovTo = 46, Track = true },
			},
		},
		QuackAttack = {
			Length = 5.0,
			Shout = "QUACK ATTACK!",
			ShoutAt = 3.35,
			Beats = { 1.2, 1.85, 2.5 }, -- a team quack on each beat...
			MegaAt = 3.35, -- ...then the mega quack that blows them away
			Flinch = 1.4, -- studs the other team slides back on each beat
			BlowBack = 9,
			SlowMo = { { At = 3.5, Width = 0.45, Speed = 0.35 } },
			Shots = {
				-- side-on stand-off, then a reverse from beside the other team so the quacking faces fill the
				-- frame, then a wide side shot so the mega quack blows them away in full view
				{ T0 = 0, T1 = 1.15, From = Vector3.new(-30, 6, -7.5), To = Vector3.new(-24, 4.5, -7.5), Look = Vector3.new(0, 1.5, -7.5), Fov = 52 },
				{ T0 = 1.15, T1 = 3.2, From = Vector3.new(-13, 2.5, -15), To = Vector3.new(-11, 2.5, -13), Look = Vector3.new(0, 2, -2), Fov = 55 },
				{ T0 = 3.2, T1 = 5.0, From = Vector3.new(-26, 9, -12), To = Vector3.new(-30, 11, -15), Look = Vector3.new(0, 1.5, -15), Fov = 60, FovTo = 56 },
			},
		},
		Geyser = {
			Length = 5.2,
			Shout = "SPLASHDOWN!",
			ShoutAt = 3.4,
			BubbleFrom = 0.1, -- the water starts to boil...
			SinkAt = 0.7, -- ...the scorer sinks...
			LaunchAt = 1.1, -- ...and the geyser fires
			Apex = 2.25, -- top of the flight (a flip around it)
			LandAt = 3.4, -- belly flop
			Height = 26, -- low enough that the camera can ride up beside the duck
			ColumnRadius = 3.2,
			MateRing = 9, -- teammates float round the scorer at this radius
			SlowMo = { { At = 2.25, Width = 0.55, Speed = 0.3 } },
			Shots = {
				{ T0 = 0, T1 = 1.1, From = Vector3.new(-16, 4, -18), To = Vector3.new(-12, 3, -14), Look = Vector3.new(0, 0.5, 0), Fov = 54 },
				-- rides up beside the duck (FollowY: share of the duck's height the camera climbs)
				{ T0 = 1.1, T1 = 3.4, From = Vector3.new(-14, 1, -14), To = Vector3.new(-12, 1, -12), Look = Vector3.new(0, 0.5, 0), Fov = 55, Track = true, FollowY = 0.8 },
				{ T0 = 3.4, T1 = 5.2, From = Vector3.new(0, 18, -14), To = Vector3.new(-4, 12, -11), Look = Vector3.new(0, 0, 0), Fov = 56, Track = true },
			},
		},
	} :: { [string]: any },
	BotPicks = { "Quackuuu", "QuackAttack", "Geyser" }, -- bots celebrate with a random one of these
}

----------------------------------------------------------------------------------------------------
-- Wave 2 VFX (package P3): comic words, duck expressions, replay camera flashes, ball heat comet,
-- arena moods, bonk visuals. Client only; every effect is pooled and reads Config.Quality tiers.
----------------------------------------------------------------------------------------------------

-- Pooled 3D pop words (Controllers/ComicWords, TextFx Title). They work with no sound.
Config.ComicWords = {
	Max = 3, -- on screen at once (oldest reused)...
	MaxLow = 2, -- ...on Low
	Life = 0.9, -- seconds: pop, wobble, fade
	PopTime = 0.12,
	FadeFrom = 0.65, -- fraction of Life where the fade starts
	Rise = 3, -- studs it floats up
	Wobble = 9, -- degrees
	MaxDistance = 160, -- studs from the camera
	Height = 0.085, -- billboard height as a fraction of the screen height
	SmallScale = 0.65, -- QUACK!, WHOOSH!
	BallSploosh = 50, -- ball landing at this speed (studs/s) or more: SPLOOSH!
	StripCooldown = 2.5, -- seconds between WHOOSH! words
	Navy = Color3.fromRGB(18, 30, 74),
	Fills = { -- top, bottom
		Yellow = { Color3.fromRGB(255, 250, 170), Color3.fromRGB(255, 196, 40) },
		Pink = { Color3.fromRGB(255, 200, 235), Color3.fromRGB(255, 92, 170) },
		Cyan = { Color3.fromRGB(200, 250, 255), Color3.fromRGB(40, 200, 255) },
	} :: { [string]: { Color3 } },
	Words = {
		Sploosh = { Text = "SPLOOSH!", Fill = "Cyan", Small = false },
		Bonk = { Text = "BONK!", Fill = "Yellow", Small = false },
		Bump = { Text = "BONK!", Fill = "Yellow", Small = true }, -- an ordinary hard bump
		Quack = { Text = "QUACK!", Fill = "Yellow", Small = true },
		Whoosh = { Text = "WHOOSH!", Fill = "Cyan", Small = true },
		Gulp = { Text = "GULP!", Fill = "Pink", Small = false },
	} :: { [string]: { Text: string, Fill: string, Small: boolean } },
}

-- Duck faces (Controllers/Expressions; face parts made by DuckModel, flagged Face)
Config.Expressions = {
	BlinkEvery = { 2.5, 5 }, -- seconds between blinks
	BlinkTime = 0.12,
	BlinkScale = 0.12, -- eye height while closed
	LookRange = 80, -- pupils follow the ball within this many studs
	LookMax = 0.07, -- studs a pupil may move off centre
	LookRate = 20, -- pupil updates per second
	MaxDistance = 140, -- no face work on ducks further from the camera
	ScoredTime = 2, -- ^^ eyes after own team scores
	ConcededTime = 1.5, -- surprised O beak
	BonkFallback = 0.9, -- seconds of spiral eyes when Config.Bonk.SpinTime is missing
	SpiralSpin = 540, -- degrees per second
	Glyphs = { Spiral = "@", Happy = "^" },
	GlyphColor = Color3.fromRGB(20, 20, 30),
	Stars = { Count = 3, Radius = 1.6, Height = 3.4, Spin = 2.4, Size = 0.9, Pool = 3, Color = Color3.fromRGB(255, 226, 80) },
	-- squash and stretch (Y scale, seconds); Medium and High only
	Jump = { Scale = 1.15, Time = 0.12, MinVy = 28 },
	Land = { Scale = 0.85, Time = 0.12, MinVy = 30 },
	Hit = { Scale = 0.9, Time = 0.12, MinPower = 45 },
	SquashPivot = -1, -- studs below the root centre the squash is anchored at
}

-- Paparazzi camera flashes in the stands during goal replays (Crowd.flash*, run from Replay).
-- Safety: tiny sprites only, never full screen, never lights.
Config.CameraFlash = {
	Enabled = true,
	Rate = 6, -- flashes per second through the replay...
	RateLow = 3,
	Burst = 25, -- ...plus a burst at the touch and at the dunk
	BurstLow = 10,
	BurstTime = 0.5,
	MaxVisible = 4,
	Life = 0.22, -- seconds per flash (pop, then fade)
	Glint = 0.12, -- the cross-shaped lens glint
	ScreenSize = 0.11, -- sprite size as a fraction of the screen height (about 1% of the screen)
	Tries = 6, -- random seats tried per flash to find one in view
	Color = Color3.fromRGB(255, 255, 255),
	GlintColor = Color3.fromRGB(220, 236, 255),
	SoundGap = 0.3, -- CameraFlash sound at most once per this many seconds (bursts only)
}

-- Comet trail after a screamer (Water; ball attribute Heat 0..1 set by the server)
Config.BallHeat = {
	Width = 4,
	Lifetime = 0.5,
	Top = Color3.fromRGB(255, 150, 40), -- flame orange...
	Bottom = Color3.fromRGB(255, 80, 170), -- ...to pink
	Embers = 20, -- per second at full heat (Medium and High)
	GlowBrightness = 2.5, -- rim glow light at full heat, tinted by the last touch's team (Medium and High)
	GlowRange = 14,
	MinHeat = 0.05,
	-- server side (Ball.luau): Heat = 1 after a hit leaving at Speed (nil: Config.Juice.ScreamerSpeed),
	-- then cools to 0 over DecayTime seconds, CoolRate times faster while the ball is under CoolSpeed
	Speed = nil :: number?,
	DecayTime = 3,
	CoolSpeed = 50,
	CoolRate = 4,
}

-- Arena moods (Controllers/Moods; Match attribute Mood: Day / Sunset / Night). Day is the
-- project's lighting (default.project.json). The client tweens to the preset.
Config.Moods = {
	TweenTime = 2.5,
	NewPlayerDay = true, -- a player's first Config.FirstSession.DayMatches matches always see Day
	Presets = {
		Day = {
			ClockTime = 14,
			Brightness = 3,
			Ambient = Color3.new(0.5, 0.5, 0.55),
			OutdoorAmbient = Color3.new(0.6, 0.58, 0.56),
			ColorShift_Top = Color3.new(1, 0.95, 0.86),
			ExposureCompensation = -0.15,
			AtmosphereDensity = 0.12,
			AtmosphereColor = Color3.new(0.86, 0.84, 0.8),
			AtmosphereDecay = Color3.new(0.84, 0.72, 0.6),
			AtmosphereHaze = 0.4,
			BloomIntensity = 0.4,
			BloomThreshold = 1.8,
			Accent = 0, -- 0..1: night accents (ribs, goal glow, floodlights)
		},
		Sunset = {
			ClockTime = 17.8,
			Brightness = 2.6,
			Ambient = Color3.fromRGB(150, 118, 130),
			OutdoorAmbient = Color3.fromRGB(176, 136, 128),
			ColorShift_Top = Color3.fromRGB(255, 196, 140),
			ExposureCompensation = 0,
			AtmosphereDensity = 0.2,
			AtmosphereColor = Color3.fromRGB(255, 196, 160),
			AtmosphereDecay = Color3.fromRGB(255, 140, 110),
			AtmosphereHaze = 1.2,
			BloomIntensity = 0.6,
			BloomThreshold = 1.5,
			Accent = 0.35,
		},
		Night = {
			ClockTime = 20.5,
			Brightness = 1.4,
			-- kept fairly bright so the pool reads on a phone
			Ambient = Color3.fromRGB(110, 118, 160),
			OutdoorAmbient = Color3.fromRGB(120, 130, 178),
			ColorShift_Top = Color3.fromRGB(190, 210, 255),
			ExposureCompensation = 0.35,
			AtmosphereDensity = 0.18,
			AtmosphereColor = Color3.fromRGB(90, 110, 170),
			AtmosphereDecay = Color3.fromRGB(60, 70, 130),
			AtmosphereHaze = 0.6,
			BloomIntensity = 0.9,
			BloomThreshold = 1.2,
			Accent = 1,
		},
	} :: { [string]: { [string]: any } },
	-- Night accents (scaled by the preset's Accent)
	RibBoost = 1, -- rib strips lerp back from their dimmed colour to the full rib colour
	GoalLightBoost = 1.6, -- goal glow light brightness x this at full accent
	FloodLights = 4, -- SpotLights added at floodlight lamps at night (Medium and High only)
	FloodBrightness = 3,
	FloodRange = 60,
	FloodAngle = 70,
	FloodColor = Color3.fromRGB(235, 242, 255),
	-- Golden Ball match (Match attribute Golden): the ball goes gold with sparkles, locally
	Golden = {
		Color = Color3.fromRGB(255, 205, 60),
		Material = Enum.Material.Metal,
		Reflectance = 0.25,
		Sparkles = 10, -- per second (x Quality particles)
	},
}

----------------------------------------------------------------------------------------------------
-- Stadium looks (Shared/StadiumLook, ArenaBuilder.applyLook, Moods, Crowd). A look is one complete
-- grade of the arena: Lighting, its post effects, Atmosphere, Sky, the clouds, the terrain water and
-- the environment colours / materials, plus a few cheap extra parts (wall seams, wall cap, roof
-- overhang). Config.Look picks the one every server starts with.
--   "Current" is the old look: default.project.json's Lighting, Config.Colors, Config.Water,
--   Config.Stadium. When it is selected at startup nothing is applied at all. Its values here are
--   used to switch BACK to it live in Studio; keep them equal to default.project.json.
--   "Trailer" grades toward the Unreal trailer (previews/pro/env/AUDIT.md has the reasoning).
--   "Vivid" is a punchier Roblox-native take with the same exposure and shadow fixes.
-- In Studio only, the look can be switched live for screenshots:
--   workspace:SetAttribute("Look", "Trailer")     (command bar, server or client view)
-- A look's Lighting / Atmosphere / Bloom values are the Day mood; Sunset and Night
-- (Config.Moods) still tween over them on the client.
-- Lighting.Technology cannot be set by a script: it stays "Future" from default.project.json.
----------------------------------------------------------------------------------------------------
export type Look = {
	Lighting: { [string]: any }, -- Lighting properties
	Atmosphere: { [string]: any },
	Sky: { [string]: any },
	Bloom: { [string]: any },
	ColorCorrection: { [string]: any },
	SunRays: { [string]: any },
	Clouds: { [string]: any }, -- Terrain.Clouds
	Water: { Color: Color3, Transparency: number, Reflectance: number, WaveSize: number, WaveSpeed: number },
	Colors: { [string]: Color3 }, -- overrides of Config.Colors keys (ArenaBuilder.applyLook lists the ones it paints)
	Materials: { [string]: Enum.Material }, -- by the same keys; unlisted parts keep the material they were built with
	WallReflectance: number,
	WallGridTransparency: number, -- the High-only panel grid texture on the sand wall (1 = hidden; the seam parts replace it)
	GlassTransparency: number,
	GlassReflectance: number,
	CrowdTint: Color3, -- multiplies the crowd strip textures (Crowd controller)
	Seams: boolean, -- panel seam lines on the sand wall (thin parts; none on Low)
	WallCap: boolean, -- pale cap along the top of the sand wall, and a soft dark line under the chevron strip
	Overhang: number, -- studs the roof canopy is extended inward so it shades the upper rows (0 = none)
	-- pass 2: each of these only does something once its assets are uploaded (Config.Textures / Config.Meshes.Ids)
	Skybox: boolean, -- the painted skybox (Config.Textures.Sky*) in the Day mood; it replaces the moving clouds
	MountainMesh: boolean, -- the mountain ring mesh instead of the wedge mountains and hills
	PoolTileTexture: string, -- Config.Textures key for the pool floor and walls ("" = pool_tile.png with the PoolTileTint)
	PoolTileStuds: number, -- studs per tile of that texture
	WallVariant: string, -- MaterialVariant name (MaterialService) for the sand wall ("" = plain material)
	NewCrowd: boolean, -- the rendered crowd strips (Config.Textures.CrowdDucks*), with team sections
	CrowdTintBack: Color3, -- crowd tint at the very top row (rows blend from CrowdTint to this: shade under the roof)
	RibHaloTransparency: number, -- the wide glow round the dome ribs
}

Config.Look = "Trailer" -- Syed picked it from Studio screenshots (2026-12-11)

Config.Looks = {
	Current = {
		Lighting = { -- = default.project.json
			ClockTime = 14,
			GeographicLatitude = 30,
			Brightness = 3,
			Ambient = Color3.new(0.5, 0.5, 0.55),
			OutdoorAmbient = Color3.new(0.6, 0.58, 0.56),
			ColorShift_Top = Color3.new(1, 0.95, 0.86),
			ColorShift_Bottom = Color3.new(0, 0, 0),
			EnvironmentDiffuseScale = 0.7,
			EnvironmentSpecularScale = 0.6,
			ShadowSoftness = 0.35,
			ExposureCompensation = -0.15,
		},
		Atmosphere = { Density = 0.12, Offset = 0, Color = Color3.new(0.86, 0.84, 0.8), Decay = Color3.new(0.84, 0.72, 0.6), Glare = 0, Haze = 0.4 },
		Sky = { SunAngularSize = 12 },
		Bloom = { Intensity = 0.4, Size = 28, Threshold = 1.8 },
		ColorCorrection = { Brightness = 0.02, Contrast = 0.15, Saturation = 0.2, TintColor = Color3.new(1, 0.99, 0.96) },
		SunRays = { Intensity = 0.05, Spread = 0.5 },
		Clouds = { Cover = 0.55, Density = 0.6, Color = Color3.new(1, 1, 1) }, -- = ArenaBuilder's sky()
		Water = {
			Color = Config.Water.Color,
			Transparency = Config.Water.TerrainTransparency,
			Reflectance = Config.Water.TerrainReflectance,
			WaveSize = Config.Water.WaveSize,
			WaveSpeed = Config.Water.WaveSpeed,
		},
		Colors = {}, -- everything from Config.Colors
		Materials = {},
		WallReflectance = Config.Stadium.WallReflectance,
		WallGridTransparency = Config.Stadium.WallGridTransparency,
		GlassTransparency = Config.Stadium.GlassTransparency,
		GlassReflectance = Config.Stadium.GlassReflectance,
		CrowdTint = Color3.new(1, 1, 1),
		Seams = false,
		WallCap = false,
		Overhang = 0,
		Skybox = false,
		MountainMesh = false,
		PoolTileTexture = "",
		PoolTileStuds = 16,
		WallVariant = "",
		NewCrowd = false,
		CrowdTintBack = Color3.new(1, 1, 1),
		RibHaloTransparency = Config.Stadium.RibHaloTransparency,
	},

	-- Toward the trailer: lower exposure, a warm key over cool fill so shadows read, haze for depth
	-- (far stands lose saturation), a calm bloom, deep teal water you can see the lane lines through,
	-- a matte sandstone wall with seams, stands and crowd a step darker than the pool.
	Trailer = {
		Lighting = {
			ClockTime = 15.2, -- a lower sun (roughly 40-45 degrees up): longer, readable shadows (14 = high sun, flat)
			GeographicLatitude = 30,
			Brightness = 2.2, -- was 3: with the old ambient this is what burnt the cream wall to white
			Ambient = Color3.fromRGB(74, 82, 96), -- cool fill, about 60% of the old one, so shade is shade
			OutdoorAmbient = Color3.fromRGB(104, 112, 126),
			ColorShift_Top = Color3.fromRGB(255, 236, 204), -- warm key
			ColorShift_Bottom = Color3.new(0, 0, 0),
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.8, -- more sky in the water, glass and rubber highlights
			ShadowSoftness = 0.4,
			ExposureCompensation = -0.12, -- pass 2: +0.18 after the first Studio screenshots (A read a bit dim)
		},
		Atmosphere = {
			Density = 0.3, -- the far stand (250-300 studs) and the mountains sit in warm haze
			Offset = 0.1,
			Color = Color3.fromRGB(206, 198, 186),
			Decay = Color3.fromRGB(198, 170, 138),
			Glare = 0.15,
			Haze = 1.4,
		},
		Sky = { SunAngularSize = 9 },
		Bloom = { Intensity = 0.16, Size = 24, Threshold = 2.4 }, -- only the hottest neon and sun glitter bloom (pass 2: calmer, the ribs dominated)
		ColorCorrection = { Brightness = 0, Contrast = 0.1, Saturation = 0.1, TintColor = Color3.fromRGB(255, 249, 238) }, -- pass 2: saturation 0.04 -> 0.1 (the crowd went grey)
		SunRays = { Intensity = 0.04, Spread = 0.6 },
		Clouds = { Cover = 0.68, Density = 0.72, Color = Color3.fromRGB(214, 216, 222) }, -- moody, partly cloudy
		Water = {
			Color = Color3.fromRGB(14, 112, 104), -- the trailer's deep teal-green
			Transparency = 0.6, -- the floor grid and lane lines show through
			Reflectance = 0.3, -- less sky wash, so the body colour stays teal
			WaveSize = 0.18,
			WaveSpeed = 10,
		},
		Colors = {
			SandWall = Color3.fromRGB(184, 159, 123), -- pass 2: a touch darker so the wall stays mid cream at the higher exposure
			SandWallGrid = Color3.fromRGB(128, 104, 76),
			WallSeam = Color3.fromRGB(120, 98, 72),
			WallCap = Color3.fromRGB(214, 198, 170),
			Coping = Color3.fromRGB(116, 112, 106),
			PoolTile = Color3.fromRGB(20, 98, 96),
			PoolTileTint = Color3.fromRGB(120, 196, 184),
			PoolStripe = Color3.fromRGB(130, 230, 222),
			-- pass 2: stands a step lighter and warmer again (they had gone dark and grey)
			Tread = Color3.fromRGB(194, 174, 138),
			Riser = Color3.fromRGB(168, 146, 110),
			Aisle = Color3.fromRGB(202, 186, 154),
			Wall = Color3.fromRGB(174, 152, 120),
			Roof = Color3.fromRGB(208, 200, 186),
			Overhang = Color3.fromRGB(150, 140, 124),
			Sand = Color3.fromRGB(196, 174, 138),
			-- pass 2: Neon glows by how bright its colour is, so darker cyan = a calmer glow
			Rib = Color3.fromRGB(104, 190, 208), -- dome rib cores
			RibHalo = Color3.fromRGB(50, 170, 184),
			RibStrip = Color3.fromRGB(66, 122, 134), -- the strips lying on the sand wall and pool floor
		},
		Materials = {
			SandWall = Enum.Material.Concrete, -- fine grain instead of flat plastic (physics is CustomPhysicalProperties, unchanged)
			Tread = Enum.Material.Concrete,
			TreadAlt = Enum.Material.Concrete,
			Wall = Enum.Material.Concrete,
			PoolStripe = Enum.Material.Neon, -- lane lines stay readable through the water
		},
		WallReflectance = 0,
		WallGridTransparency = 1,
		GlassTransparency = 0.9,
		GlassReflectance = 0.16,
		CrowdTint = Color3.fromRGB(232, 222, 206), -- shaded but still warm and colourful (pass 2: was 196, 188, 180, too grey)
		Seams = true,
		WallCap = true,
		Overhang = 26,
		Skybox = true,
		MountainMesh = true,
		PoolTileTexture = "PoolTileTeal",
		PoolTileStuds = 32, -- 4 x 4 tiles per image: 8-stud tiles, as before
		WallVariant = "Sandstone",
		NewCrowd = true,
		CrowdTintBack = Color3.fromRGB(178, 166, 154), -- top rows, under the roof overhang
		RibHaloTransparency = 0.9, -- pass 2: the ribs dominated the frame
	},

	-- Punchy and clean, like the top Roblox sports games: saturated, crisp shadows, bright aqua
	-- water, but with the same exposure fix (nothing burns out) and stands that sit behind the pool.
	Vivid = {
		Lighting = {
			ClockTime = 14.6,
			GeographicLatitude = 30,
			Brightness = 2.6,
			Ambient = Color3.fromRGB(88, 94, 114),
			OutdoorAmbient = Color3.fromRGB(118, 124, 144),
			ColorShift_Top = Color3.fromRGB(255, 244, 220),
			ColorShift_Bottom = Color3.new(0, 0, 0),
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 1,
			ShadowSoftness = 0.2, -- crisper
			ExposureCompensation = -0.25,
		},
		Atmosphere = {
			Density = 0.2,
			Offset = 0.05,
			Color = Color3.fromRGB(200, 220, 242), -- clean blue haze
			Decay = Color3.fromRGB(160, 196, 232),
			Glare = 0.1,
			Haze = 0.8,
		},
		Sky = { SunAngularSize = 11 },
		Bloom = { Intensity = 0.45, Size = 26, Threshold = 1.7 },
		ColorCorrection = { Brightness = 0, Contrast = 0.18, Saturation = 0.2, TintColor = Color3.new(1, 1, 1) },
		SunRays = { Intensity = 0.08, Spread = 0.6 },
		Clouds = { Cover = 0.45, Density = 0.5, Color = Color3.new(1, 1, 1) },
		Water = {
			Color = Color3.fromRGB(0, 132, 188), -- bright aqua (Syed disliked an earlier green-teal)
			Transparency = 0.5,
			Reflectance = 0.4,
			WaveSize = 0.15,
			WaveSpeed = 12,
		},
		Colors = {
			SandWall = Color3.fromRGB(220, 186, 130),
			SandWallGrid = Color3.fromRGB(150, 118, 78),
			WallSeam = Color3.fromRGB(146, 114, 74),
			WallCap = Color3.fromRGB(240, 226, 196),
			PoolTile = Color3.fromRGB(16, 100, 172),
			PoolTileTint = Color3.fromRGB(112, 170, 228),
			PoolStripe = Color3.fromRGB(150, 232, 255),
			Tread = Color3.fromRGB(186, 170, 150),
			Riser = Color3.fromRGB(160, 142, 120),
			Aisle = Color3.fromRGB(198, 186, 168),
			Wall = Color3.fromRGB(150, 140, 130),
			Roof = Color3.fromRGB(236, 232, 226),
			Overhang = Color3.fromRGB(170, 164, 156),
		},
		Materials = {
			PoolStripe = Enum.Material.Neon,
		},
		WallReflectance = 0.02,
		WallGridTransparency = 1,
		GlassTransparency = 0.92,
		GlassReflectance = 0.14,
		CrowdTint = Color3.fromRGB(212, 212, 220),
		Seams = true,
		WallCap = true,
		Overhang = 26,
		Skybox = false,
		MountainMesh = true,
		PoolTileTexture = "",
		PoolTileStuds = 16,
		WallVariant = "",
		NewCrowd = true,
		CrowdTintBack = Color3.fromRGB(180, 180, 192),
		RibHaloTransparency = Config.Stadium.RibHaloTransparency,
	},
} :: { [string]: Look }

-- The extra parts a look may add (ArenaBuilder; all visual only, no collision, no shadows except
-- the overhang). Seam rings and the cap are hidden on Low, the up-and-down seams on Low and Medium.
Config.LookExtras = {
	SeamWidth = 0.3,
	SeamThin = 0.1, -- part thickness; half of it stands proud of the wall
	SeamTransparency = 0, -- opaque: hundreds of see-through parts would cost sorting on phones
	SeamRingSteps = { 3, 6, 8 }, -- wall steps (of Config.Arena.WallSteps) that get a seam ring; 8 = top of the curve
	SeamStraightSpacing = 20.5, -- studs between up-and-down seams on the straight sides
	SeamCornerEvery = 2, -- up-and-down seam at every Nth corner segment line (of Config.Arena.CornerSegments)
	SeamRingMinQuality = 2,
	SeamUpMinQuality = 3, -- ~400 thin parts, in place of the High-only grid texture
	CapHeight = 0.7,
	CapProud = 0.35, -- studs the cap stands out from the wall face
	ShadeLineHeight = 0.6, -- soft dark line under the front chevron strip (a fake contact shadow)
	ShadeLineTransparency = 0.55,
	ShadeLineColor = Color3.fromRGB(70, 56, 40),
	OverhangThickness = 1.2,
	OverhangLipHeight = 2.2,
	OverhangScreenGap = 34, -- half-width of the gap left in the overhang in front of the jumbotron (sight line from the pool)
}

-- Bonk visuals (Juice; the rules are Config.Bonk, package P4)
Config.BonkFx = {
	ShakeNear = 40, -- studs: camera shake when the bonk is this close
	ShakeAmount = 0.6,
	ShakeDuration = 0.35,
	ShimmerRate = 6, -- sparkles per second on an immune victim (Medium and High)
	ShimmerFallback = 5, -- seconds, when Config.Bonk.VictimImmune is missing
	ShimmerPool = 3,
	ShimmerColor = Color3.fromRGB(200, 240, 255),
	RingColor = Color3.fromRGB(255, 226, 80),
	RingSize = 12,
}

----------------------------------------------------------------------------------------------------
-- Home screen, match modes and the tutorial (docs/TUTORIAL_HOME_PLAN.md)
----------------------------------------------------------------------------------------------------

-- Bot skill presets. Opponent bots use the level picked on the home screen; bot teammates use
-- Session.TeammateDifficulty; online servers use Session.OnlineDifficulty.
export type BotSkill = {
	ThinkRate: number, -- seconds between decisions
	Mistake: number, -- radians of random steering error
	SpeedScale: number, -- share of full swim input (1 = as fast as a player)
	BoostDistance: number, -- boost when the target is farther than this
	BoostMin: number, -- only start boosting with at least this much meter
	JumpReach: number, -- horizontal reach for jumping at a high ball
	DunkRange: number, -- attackers try a dunk jump with the ball this close to the goal
	Lead: number, -- how far ahead of a moving ball they aim (1 = normal)
	DodgeChance: number, -- 0..1 chance (rolled once per jump) to take the mid-air dash into the ball for a header
	ReactionDelay: number, -- seconds old the ball position/velocity the bot reacts to is
	Dives: boolean, -- deep-dive and burst up at high balls
	Strips: boolean, -- climb to a corner boost strip and ride it down when the play is far away
	AirBoost: boolean, -- boost at the ball while airborne
}
Config.Difficulty = {
	Order = { "Easy", "Medium", "Hard" },
	Easy = {
		ThinkRate = 0.28,
		Mistake = 0.4,
		SpeedScale = 0.85, -- was 0.68 (wave 2)
		BoostDistance = 70,
		BoostMin = 70, -- was 45: SpeedScale only slows swimming, so Easy boosts less often instead (and never at kickoff: KickoffBoost is 50)
		JumpReach = 6,
		DunkRange = 30,
		Lead = 0.4,
		DodgeChance = 0.15,
		ReactionDelay = 0.45,
		Dives = false,
		Strips = false,
		AirBoost = false,
	} :: BotSkill,
	Medium = {
		ThinkRate = 0.1,
		Mistake = 0.12,
		SpeedScale = 1,
		BoostDistance = 30,
		BoostMin = 8,
		JumpReach = 10,
		DunkRange = 60, -- (was Config.Goal.BotDunkRange, raised in the "easier scoring" pass)
		Lead = 1,
		DodgeChance = 0.5, -- was 1 (wave 2)
		ReactionDelay = 0.25,
		Dives = false,
		Strips = false,
		AirBoost = false,
	} :: BotSkill,
	Hard = {
		ThinkRate = 0.05,
		Mistake = 0.035,
		SpeedScale = 1,
		BoostDistance = 20,
		BoostMin = 4,
		JumpReach = 13,
		DunkRange = 72,
		Lead = 1.25,
		DodgeChance = 1,
		ReactionDelay = 0.08,
		Dives = true,
		Strips = true,
		AirBoost = true,
	} :: BotSkill,
	Blurb = {
		Easy = "Slow, friendly ducks",
		Medium = "A fair game",
		Hard = "Fast ducks that love to dunk",
	},
}

-- wave 2 (P4) kid add: when a team leads by Lead or more and the trailing team has a human, the
-- leading team's bots quietly ease off (no UI)
Config.Difficulty.Ease = { Lead = 3, SpeedScale = 0.85, MistakeAdd = 0.12, BoostMin = 75 } -- BoostMin: eased bots boost less (SpeedScale doesn't slow a boost)
-- Bots let a human teammate be the star: when roles are ranked (Bots.rankTeam) a human counts as this
-- many studs closer to the ball, so the bots take the support and defence roles around them.
Config.Difficulty.HumanFirst = 30
-- how the Dives / Strips / AirBoost bots do it (Bots.luau)
Config.Difficulty.Moves = {
	DiveBallHeight = NumberRange.new(12, 34), -- ball this far above the bot...
	DiveReach = 22, -- ...within this flat distance: hold Dive, then let go to burst up at it
	DiveHold = 0.75,
	DiveCooldown = 4,
	StripFar = 90, -- the bot's target is at least this far away...
	StripNear = 40, -- ...and a strip foot is this close...
	StripAlign = 0.55, -- ...and riding it heads this well toward the target (dot)
	StripClimb = 0.55, -- aim this share of Config.Arena.WallRadius up the wall from the strip foot
	StripGiveUp = 3, -- seconds before giving up on reaching the strip
	StripCooldown = 8,
	AirBoostRange = 40, -- airborne with the ball this close and above: boost at it
}

Config.Session = {
	-- Studio can't teleport, so the server switches its own mode in place instead. A live teleport
	-- that fails also switches in place when the player is alone on the server.
	StudioInPlace = true,
	StudioAlwaysTutorial = false, -- true: every Studio join starts with the tutorial (testing)
	TeleportRetries = 3,
	TeleportWatchdog = 40, -- seconds after an accepted teleport before a player still here is unlocked again
	TeleportRetryDelay = 2,
	DefaultDifficulty = "Medium",
	TeammateDifficulty = "Medium", -- bot teammates in bot and co-op games
	NewPlayerTeammates = "Easy", -- ...while a NewPlayer is on the server (Medium mates scored most of a new kid's goals)
	OnlineDifficulty = "Medium", -- bots filling an online match
	SquadMax = 3, -- you plus two (one team)
	InviteCooldown = 6, -- seconds between squad invites to the same player
	InviteExpiry = 30, -- seconds a squad invite stays open
	InvitesPerMinute = 8, -- most squad invites one leader may send in a minute
	DeclineBlock = 90, -- after "No thanks", that leader can't invite that player again for this long
	RejoinCooldown = 4, -- seconds after leaving an online match before Play online works again
	DataWait = 25, -- seconds to wait for a saved profile before treating the player as new
	LobbyRate = 12, -- lobby requests per player per LobbyWindow seconds
	LobbyWindow = 5,
	WelcomeAutoStart = 2, -- whole seconds (was 3: two welcome cards in a row cost 7 s) seconds the first-join welcome card waits before starting the tutorial
	-- saves are released before a teleport; the arriving server retries a held lock every
	-- FastLockRetry seconds for the first FastLockWindow seconds (then every LockRetry seconds)
	TeleportReleaseWait = 6, -- most seconds a teleport waits for those saves
	FastLockRetry = 1.5,
	FastLockWindow = 10,
	LockRetry = 6,
	Text = {
		InviteLimit = "Slow down! Try inviting again in a minute.",
		InviteBlocked = "Couldn't invite them right now",
		Declined = "Couldn't join right now",
		-- wave 2 (P5)
		RankedLocked = "Ranked unlocks at Level %d. Keep playing!",
		RankedLeader = "The squad leader starts the game",
		RankedSquadLocked = "%s needs Level %d for Ranked", -- (name, level) a squad member below the unlock
		RankedLoading = "You + %s vs %d BOTS", -- %s = "2 BOTS", "1 friend + 1 BOT", "2 friends"; %d = team size
		Busy = "Just a moment...",
	},
	-- wave 2 (P5): Ranked (light) starts from here; the tier and points live in Config.Ranked (P1)
	RankedUnlockLevel = 3, -- used when Config.Ranked.UnlockLevel is missing
	NewbieCheck = 1, -- seconds between checks that keep Online bots at Easy while a new player plays
}

Config.Home = {
	Background = Color3.fromRGB(10, 34, 66),
	BackgroundTransparency = 0.45,
	Card = Color3.fromRGB(255, 255, 255),
	CardText = Color3.fromRGB(22, 40, 74),
	SubText = Color3.fromRGB(88, 104, 134),
	Navy = Color3.fromRGB(18, 34, 78),
	Bots = { Color3.fromRGB(255, 196, 60), Color3.fromRGB(255, 138, 40) },
	Coop = { Color3.fromRGB(96, 228, 140), Color3.fromRGB(32, 178, 150) },
	Online = { Color3.fromRGB(110, 190, 255), Color3.fromRGB(64, 110, 255) },
	Competitive = { Color3.fromRGB(190, 130, 255), Color3.fromRGB(110, 60, 210) }, -- coming soon
	Neutral = { Color3.fromRGB(245, 248, 255), Color3.fromRGB(214, 224, 242) },
	Chip = {
		Easy = Color3.fromRGB(96, 210, 120),
		Medium = Color3.fromRGB(255, 186, 60),
		Hard = Color3.fromRGB(255, 86, 86),
	},
	Toast = Color3.fromRGB(24, 40, 80),
	MenuKey = Enum.KeyCode.M, -- opens the in-match menu
	BackKeys = { Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB }, -- back one menu screen
	Gold = { Color3.fromRGB(255, 222, 74), Color3.fromRGB(255, 160, 30) }, -- the big PLAY button
	Glass = Color3.fromRGB(16, 30, 70), -- see-through panels over the 3D stage
	GlassTransparency = 0.25,
	Transition = 0.32, -- seconds for a screen to slide in
	-- The 3D showroom behind the menus (MenuStage.luau). Local parts, far from the arena.
	Stage = {
		Origin = Vector3.new(0, 520, -1600),
		MainHeight = 3.2, -- centre podium (your duck)
		SideHeight = 2.4,
		MainDiameter = 12,
		SideDiameter = 10,
		SideSpacing = 14,
		SideTagGap = 5, -- studs: side podiums' name plates are SideSpacing minus this wide, so neighbours never touch
		LineupTagWidth = 8, -- studs: every name plate on the 3-duck lineups (seen at an angle, wider ones met)
		DuckScale = 2.4, -- ducks on the podiums, times the normal duck
		DuckTurn = -28, -- degrees: ducks face a little to the side (a 3/4 view) rather than straight on
		TagSize = Vector2.new(11, 1.7), -- name plate over a podium duck, in studs
		-- lights on the stage (kept soft: strong ones bleach the ducks under the game's bloom)
		PodiumGlow = 0.25,
		KeyLight = 1.0,
		SignGlow = 1.1, -- a hovered sign's light
		TagHeight = 4.6, -- name plate height above the podium top, times DuckScale
		PodiumTop = Color3.fromRGB(255, 255, 255),
		RimMain = Color3.fromRGB(255, 214, 60),
		RimSide = Color3.fromRGB(90, 220, 255),
		FloorDiameter = 220,
		Floor = Color3.fromRGB(26, 120, 190),
		Shallow = Color3.fromRGB(70, 196, 230),
		Lane = Color3.fromRGB(150, 240, 255),
		WallRadius = 92,
		WallHeight = 80,
		SkyTop = Color3.fromRGB(30, 60, 160),
		SkyMid = Color3.fromRGB(60, 150, 235),
		SkyBottom = Color3.fromRGB(150, 236, 255),
		-- floating beach balls: offset from Origin, W = scale of the real ball
		Balls = {
			{ X = -58, Y = 14, Z = -20, W = 0.8 }, -- (out wide, off the Main and Co-op frames: at -34, 14, -30 it sat on the left duck's head on Co-op)
			{ X = 30, Y = 20, Z = -40, W = 1 },
			{ X = -60, Y = 26, Z = -10, W = 0.9 },
			{ X = 56, Y = 9, Z = -14, W = 0.6 },
			{ X = -30, Y = 32, Z = -60, W = 1.2 }, -- (left of the duck: centred, it bobbed onto the duck's head on PC)
		} :: { { X: number, Y: number, Z: number, W: number } },
		-- camera shots for each menu screen (Eye and Look are offsets from Origin; ducks face +Z)
		Shots = {
			-- duck right of centre; FitTop = the top of the name plate over the duck (FitHalfWidth = half its width), kept below the level/quests panel when that panel
			-- reaches over it: first slide sideways up to MaxPan studs (the duck moves right), then pull
			-- back at most MaxBack studs (more made the duck vanish on phones); MaxTilt 0 = never aim up
			Main = { Eye = Vector3.new(-7, 7.5, 30), Look = Vector3.new(-6.5, 5, 0), FitTop = Vector3.new(0, 15.2, 0), FitHalfWidth = 6.5, MaxTilt = 0, MaxPan = 11, MaxBack = 5 },
			-- facing the four mode signs; FitWidth = half-width in studs kept in view at Look (narrow screens pull back)
			Modes = { Eye = Vector3.new(0, 9.2, 31), Look = Vector3.new(0, 7.4, 4), FitWidth = 22.6 },
			Difficulty = { Eye = Vector3.new(-13, 8, 40), Look = Vector3.new(-12, 5, 0) }, -- lineup on the right
			Squad = { Eye = Vector3.new(12, 8, 40), Look = Vector3.new(11, 5, 0) }, -- lineup on the left
		} :: { [string]: { Eye: Vector3, Look: Vector3, FitWidth: number?, FitTop: Vector3?, FitHalfWidth: number?, MaxTilt: number?, MaxPan: number?, MaxBack: number? } },
		-- the pool round the stage: a see-through water surface over the tiled floor
		Water = {
			Diameter = 122,
			Y = 0.6, -- surface height above the floor
			Color = Color3.fromRGB(40, 176, 236),
			Transparency = 0.42,
			Edge = Color3.fromRGB(255, 255, 255), -- the pool's rim
		},
		-- tiered duck crowd behind the stage (the back arc only; the camera never looks behind)
		Stands = {
			Radius = 63, -- front of the lowest row
			Rows = 6, -- (fewer on low graphics)
			RowDepth = 3.4,
			RowRise = 2.8,
			ArcFrom = 192, -- degrees round the stage (270 = straight behind the podium)
			ArcTo = 348,
			Segment = 9.2, -- studs per row piece
			StudsPerTileU = 36.8, -- the 1024x128 crowd textures: 8 x the row height
			Riser = Color3.fromRGB(24, 44, 110),
			Rail = Color3.fromRGB(255, 214, 60),
		},
		-- the Modes screen's four signs standing in the water (the cards are drawn on them)
		Signs = {
			Size = Vector3.new(9, 13, 0.6), -- board, in studs (keep Canvas the same shape)
			Canvas = Vector2.new(290, 420), -- card layout pixels on the board
			Spacing = 11, -- centre to centre
			Z = 6, -- in front of the podiums
			Bottom = 1.2, -- board's lower edge above the floor
			ArcBack = 0.2, -- outer signs sit this much further back per stud from the centre
			HoverLift = 0.6,
			HoverForward = 0.8,
			PropUp = 3.25, -- the 3D prop sits over the card's picture, this far above the board's centre
			PropForward = 2.2,
			TopRoom = 1, -- studs above the board kept clear of the screen's title (short screens tilt up, then pull back)
		},
		Parallax = Vector2.new(1.6, 0.8), -- studs the camera leans with the mouse
		MaxTilt = 5, -- studs a shot may raise its aim to keep its subject under the top panel (FitTop / signs)
		CameraSmooth = 4, -- higher = the camera reaches each shot faster
		FieldOfView = 50,
		FocusRadius = 26, -- depth of field: sharp this far around the subject
		BotColor = Color3.fromRGB(196, 204, 220), -- an empty co-op spot (a bot will play)
	},
	-- The bot ducks you face at each difficulty, shown on the podiums (Color = a shop colour id)
	Rivals = {
		Easy = {
			{ Name = "Puddles", Color = "Sunny", Hat = "None" },
			{ Name = "Pip", Color = "Sky", Hat = "Goggles" },
			{ Name = "Bubbles", Color = "Lime", Hat = "None" },
		},
		Medium = {
			{ Name = "Splash", Color = "Tangerine", Hat = "Goggles" },
			{ Name = "Quackers", Color = "Cherry", Hat = "Mohawk" },
			{ Name = "Ripple", Color = "Grape", Hat = "PropellerCap" },
		},
		Hard = {
			{ Name = "Captain Dunk", Color = "Midnight", Hat = "PirateHat" },
			{ Name = "King Quack", Color = "Cherry", Hat = "Crown" },
			{ Name = "Tsunami", Color = "Midnight", Hat = "VikingHelmet" },
		},
	} :: { [string]: { { Name: string, Color: string, Hat: string } } },
	Icons = { Easy = "🐣", Medium = "🦆", Hard = "🔥" } :: { [string]: string },
	Stars = { Easy = 1, Medium = 2, Hard = 3 } :: { [string]: number },
	-- wave 2 (P2): the Ranked card (replaces "Competitive, coming soon") and the meta strip
	Ranked = {
		Colors = { Color3.fromRGB(190, 130, 255), Color3.fromRGB(110, 60, 210) },
		UnlockLevel = 3, -- fallback when Config.Ranked has no UnlockLevel
		Icons = {
			Puddle = "💧",
			Pond = "🪷",
			Lake = "🏞️",
			River = "🌊",
			Ocean = "🐋",
			Legend = "👑",
		} :: { [string]: string },
	},
	-- ProgressUi (level bar, quests, streak, collection, weekly board, level-up / tier-up cards)
	Progress = {
		StripPos = Vector2.new(410, 20), -- the meta strip on the Main screen, right of the logo (x is a cap)
		ChipRowMinHeight = 590, -- layout px: shorter screens (narrow phones) leave out the Golden Ball / champ chips
		StripButtonHeight = 96, -- QUESTS / STREAK / DUCKS / BOARD height in layout px (~52 pt on a phone)
		CounterRoom = 240, -- layout px kept free at the right for the shop counter
		Bar = { Color3.fromRGB(120, 240, 140), Color3.fromRGB(40, 196, 120) },
		BarBack = Color3.fromRGB(14, 26, 60),
		Quests = { Color3.fromRGB(255, 196, 60), Color3.fromRGB(255, 138, 40) },
		Streak = { Color3.fromRGB(255, 130, 200), Color3.fromRGB(232, 72, 158) },
		CollectionColors = { Color3.fromRGB(96, 228, 140), Color3.fromRGB(32, 178, 150) },
		Board = { Color3.fromRGB(110, 190, 255), Color3.fromRGB(64, 110, 255) },
		Tiers = {
			Easy = Color3.fromRGB(96, 210, 120),
			Medium = Color3.fromRGB(255, 186, 60),
			Hard = Color3.fromRGB(255, 86, 86),
		} :: { [string]: Color3 },
		RequestsPerSecond = 2, -- Progress remote, matches the server's limit
		BoardTimeout = 6, -- seconds before the board says it is resting
		BoardResting = "Board is resting. Check back soon!",
		ChampText = "👑 Server champ!",
		ChipSeconds = 3, -- each queued meta toast in a match (shown only in Goal / Replay / Results)
		CardSeconds = 3.2, -- level-up / tier-up card
		-- fallbacks when the server's payload or Config.Quests / Config.Streak don't name these
		QuestText = {
			Play = "Play 3 matches",
			Touch = "Touch the ball 25 times",
			Shots = "Take 3 shots on goal",
			Bursts = "Burst out of a deep dive 4 times",
			Strips = "Ride a boost strip 3 times",
			Goals = "Score 2 goals",
			Assist = "Get an assist",
			Saves = "Make 2 saves",
			Tricks = "Land 2 tricks",
			Aerial = "3 aerial touches",
			Screamer = "Hit a 100 km/h screamer",
			Win = "Win a match (any mode)",
			Dribble = "Land a HEAD DRIBBLE",
		} :: { [string]: string },
		QuestReward = { Easy = "40 XP + 30", Medium = "60 XP + 50", Hard = "90 XP + 80" } :: { [string]: string },
		StreakRewards = { "50 coins", "75 XP", "100 coins", "Streaky tag", "150 coins", "150 XP", "Sunset duck" },
		-- the duck collection grid (earned only); Catalog items with Earned = true win over these
		Collection = {
			{ Id = "PondPal", Name = "Pond Pal", Milestone = "Finish the tutorial", Color = Color3.fromRGB(40, 200, 190) },
			{ Id = "BathBomb", Name = "Bath Bomb", Milestone = "Reach Level 5", Color = Color3.fromRGB(255, 120, 200) },
			{ Id = "SunsetDuck", Name = "Sunset", Milestone = "Complete a 7-day streak", Color = Color3.fromRGB(255, 140, 110) },
			{ Id = "SplashHero", Name = "Splash Hero", Milestone = "Score 25 goals", Color = Color3.fromRGB(40, 220, 255) },
			{ Id = "Lifeguard", Name = "Lifeguard", Milestone = "Make 30 saves", Color = Color3.fromRGB(235, 50, 50) },
			{ Id = "Trickster", Name = "Trickster", Milestone = "Land 50 tricks", Color = Color3.fromRGB(150, 255, 60) },
			{ Id = "GoldenHour", Name = "Golden Hour", Milestone = "Score a Golden Ball goal", Color = Color3.fromRGB(230, 170, 60) },
			{ Id = "Champion", Name = "Champion", Milestone = "Win 25 matches", Color = Color3.fromRGB(240, 236, 226) },
			{ Id = "LakeLegend", Name = "Lake Legend", Milestone = "Reach Lake tier in Ranked", Color = Color3.fromRGB(160, 220, 255) },
			{ Id = "NightOwl", Name = "Night Owl", Milestone = "Reach Level 20", Color = Color3.fromRGB(140, 80, 230) },
			{ Id = "Diamond", Name = "Diamond", Milestone = "Reach Level 50", Color = Color3.fromRGB(210, 240, 255) },
		} :: { { Id: string, Name: string, Milestone: string, Color: Color3 } },
		-- Golden Ball chip on Home ("GOLDEN BALL in 1:42:10" / "LIVE!"); Config.GoldenBall fields of the
		-- same names win, so the chip agrees with the server's schedule
		Golden = {
			EveryHours = 3,
			WindowMinutes = 15,
			WeekendStartHour = 17, -- Saturday and Sunday, UTC
			WeekendEndHour = 19,
			Live = "GOLDEN BALL LIVE!",
			Soon = "GOLDEN BALL in %s",
		},
	},
}

-- wave 2 (P2): the results screen (Results.luau). Server-side numbers (Match.ResultsTime, awards,
-- highlights) are P1's; these are the screen's timing and layout.
Config.Results = {
	BannerTime = 2.5, -- seconds of the big team-relative banner
	PotgMax = 8, -- the Play of the Game clip is cut at this many seconds (skippable)
	PlayAgainCountdown = 15, -- the ring on PLAY AGAIN; the server starts the next match at 0
	TickFrom = 5, -- CountdownTick plays each second from here
	Banners = { Win = "YOU WIN!", CloseLoss = "Close one!", Other = "Good game!", Draw = "Good game!" },
	-- a spectator (no team) sees the team name
	TeamWins = "%s WINS!",
	PotgTitle = "PLAY OF THE GAME",
	-- SAVE CLIP: hidden unless PolicyService allows it (ads allowed = 13+, content sharing not off)
	SaveClip = { Enabled = true, Text = "SAVE CLIP", Saving = "RECORDING...", Done = "SAVED!" },
	PotgPillHeight = 96, -- SAVE CLIP / SKIP height in board px (~52 pt on a phone)
	Fill = { Color3.fromRGB(255, 246, 210), Color3.fromRGB(253, 190, 64) },
	LoseFill = { Color3.fromRGB(235, 248, 255), Color3.fromRGB(150, 205, 255) },
	Backdrop = Color3.fromRGB(10, 22, 56),
	BackdropTransparency = 0.35,
	MaxCardsPerPlayer = 2,
	CardsVisible = 3, -- award cards shown at once; swipe for more
	CardSize = Vector2.new(184, 96),
	XpBarTime = 1.2,
	-- award ids (Config.Awards) -> card icon and fallback text
	Awards = {
		Mvp = { Icon = "⭐", Text = "MVP" },
		Sharpshooter = { Icon = "🎯", Text = "Sharpshooter" },
		Playmaker = { Icon = "🤝", Text = "Playmaker" },
		Wall = { Icon = "🧱", Text = "The Wall" },
		TopSpeed = { Icon = "⚡", Text = "Top Speed" },
		SplashStar = { Icon = "💦", Text = "Splash Star" },
		SkyDuck = { Icon = "🪽", Text = "Sky Duck" },
		Magnet = { Icon = "🧲", Text = "Ball Magnet" },
		Trickster = { Icon = "🌀", Text = "Trickster" },
		Dribbler = { Icon = "👑", Text = "Dribble King" },
		Clutch = { Icon = "🔥", Text = "Clutch!" },
		NeverGiveUp = { Icon = "💪", Text = "Never Gave Up" },
		TeamPlayer = { Icon = "🦆", Text = "Team Player" },
		GoodSport = { Icon = "😊", Text = "Good Sport" },
	} :: { [string]: { Icon: string, Text: string } },
	-- the 3D podium (a ViewportFrame of local duck clones)
	Podium = {
		Heights = { 1.6, 2.6, 1.2 }, -- left, centre (MVP), right
		Spacing = 6.2,
		Camera = { Eye = Vector3.new(0, 7, 19), Look = Vector3.new(0, 3, 0), Fov = 40 },
		Top = Color3.fromRGB(255, 255, 255),
		Rim = Color3.fromRGB(255, 214, 60),
		Spot = Color3.fromRGB(255, 244, 190),
		Spin = 0.6, -- MVP turn speed (rad/s)
	},
}

export type TutorialStep = {
	Id: string,
	Kind: string, -- "Hoop" (on the water), "Dive" (under it), "Air" (above it), "Ball", "Goal"
	Pos: Vector3?, -- hoop centre, from the arena origin
	Radius: number?, -- how close (horizontally) counts as through the hoop
	Title: string,
	Keyboard: string,
	Gamepad: string,
	Touch: string,
	Hint: string,
}
Config.Tutorial = {
	Team = "Blue",
	WelcomeTime = 2, -- (was 4) welcome card before the first step
	StepPause = 1.4, -- "Nice!" between steps
	HintAfter = 15, -- seconds on a step before its hint shows
	BoostNeeded = 0.35, -- seconds of boosting needed on the way to the boost hoop
	DiveDepth = 5, -- the duck's centre this far under the water counts as diving
	AirHeight = 4, -- ...and this far above it as jumping
	HoopVertical = 3, -- extra vertical slack for a hoop on the water
	BallStart = Vector3.new(20, 3, 0), -- bump-the-ball step: the ball drops here (from the origin)
	ScoreBallStart = Vector3.new(80, 3, 0), -- score step: the ball starts here, on the way to the goal
	-- the goal's suction grows the longer the score step takes (help level 0, 1, 2)
	Suction = { 1.2, 1.8, 2.6 }, -- (base suction got stronger in the "easier scoring" pass)
	StepTimeout = 40, -- a hoop or bump step counts as done after this long (a stuck or confused child still gets to the goal)
	HelpAfter = { 12, 25 }, -- (was 25, 50) -- seconds into the score step for help levels 1 and 2
	SetupDistance = 22, -- help level 2: the ball is set up this far in front of the goal mouth
	BallLeash = 7, -- seconds the ball may sit far from the goal (help 1+) before it's put back
	LeashDistance = 120,
	FinishTime = 3, -- the "LET'S PLAY!" card, then this server switches to a Bots Easy match (or press the button)
	FirstMatchDifficulty = "Easy", -- the match that follows the tutorial on the same server
	SaveFlag = "TutorialDone",
	FinishedFlag = "TutorialFinished", -- set only when the tutorial goal scores (not on a skip): Pond Pal
	Colors = {
		Hoop = Color3.fromRGB(255, 214, 64),
		HoopDone = Color3.fromRGB(120, 255, 150),
		Dive = Color3.fromRGB(90, 220, 255),
		Air = Color3.fromRGB(255, 120, 220),
		Arrow = Color3.fromRGB(255, 236, 120),
	},
	Steps = {
		{
			Id = "Swim",
			Kind = "Hoop",
			Pos = Vector3.new(-35, 2.5, 0),
			Radius = 7,
			Title = "SWIM",
			Keyboard = "Press W A S D to swim through the ring",
			Gamepad = "Use the left stick to swim through the ring",
			Touch = "Drag on the left of the screen to swim through the ring",
			Hint = "The camera follows the ring. Just swim forward!",
		},
		{
			Id = "Boost",
			Kind = "Hoop",
			Pos = Vector3.new(40, 2.5, -40),
			Radius = 7,
			Title = "BOOST",
			Keyboard = "Hold SHIFT (or the left mouse button) to zoom to the far ring",
			Gamepad = "Hold RT to zoom to the far ring",
			Touch = "Hold the BOOST dial to zoom to the far ring",
			Hint = "Boost on the way there. It refills by itself.",
		},
		{
			Id = "Touch",
			Kind = "Ball",
			Title = "BUMP THE BALL",
			Keyboard = "Swim into the ball to hit it",
			Gamepad = "Swim into the ball to hit it",
			Touch = "Swim into the ball to hit it",
			Hint = "Boost into it for a harder hit!",
		},
		{
			Id = "Score",
			Kind = "Goal",
			Title = "SCORE A GOAL!",
			Keyboard = "Push the ball into the RED goal",
			Gamepad = "Push the ball into the RED goal",
			Touch = "Push the ball into the RED goal",
			Hint = "Get close to the goal: it sucks the ball in!",
		},
	} :: { TutorialStep },
	-- wave 2 (P5): card texts
	Text = {
		WelcomeTitle = "Hi! Let's learn to play",
		WelcomeSub = "Swim, boost, bump the ball... and score your first goal!",
		FinishTitle = "YOU DID IT! 🎉",
		FinishSub = "You scored your first goal. Now let's play a real match!",
		FinishButton = "LET'S PLAY!",
		FinishCount = "Your first match starts in %d...",
	},
}

-- First session (docs/SPEC_WAVE2.md section 1; Session.luau, Tutorial.luau, TutorialUi.luau).
-- Progression (P1) reads StarterHat and GuaranteedFirstChest.
Config.FirstSession = {
	StarterHat = "PropellerCap", -- granted when the tutorial goal scores, or after match 1 if skipped
	GuaranteedFirstChest = true, -- the first chest is always an item (Flags.FirstChestDone, P1)
	-- "Easy until ready": while Stats.Matches < EasyMatches and Stats.Wins == 0 the player has the
	-- NewPlayer attribute: Vs bots preselects Easy, and an Online match's bots play at Easy
	EasyMatches = 3,
	EasyDifficulty = "Easy",
	DayMatches = 3, -- the first matches use the Day mood (Moods: Player attribute MatchesPlayed when set, else NewPlayer or Level <= 1)
	-- in-match tips during the first match only, top-centre under the score pill. At = seconds of
	-- match clock played; skipped if the player already did it (dived / jumped / bonked)
	TipTime = 5,
	TipTop = 118, -- layout px from the top (under the score pill and mode chip)
	TipTextSize = 24,
	TipColors = { Color3.fromRGB(255, 246, 196), Color3.fromRGB(255, 214, 92) }, -- gradient top, bottom
	Tips = {
		{
			Id = "Dive",
			At = 20,
			Keyboard = "Hold Q or CTRL to DIVE. Let go to burst out!",
			Gamepad = "Hold LT to DIVE. Let go to burst out!",
			Touch = "Hold DIVE to dive under. Let go to burst out!",
		},
		{
			Id = "Jump",
			At = 45,
			Keyboard = "Press SPACE to JUMP. Press it again in the air to dash!",
			Gamepad = "Press A to JUMP. Press it again in the air to dash!",
			Touch = "Tap JUMP to jump. Tap again in the air to dash!",
		},
		{
			Id = "Bonk",
			At = 70,
			Keyboard = "BOOST into a rival duck to BONK them!",
			Gamepad = "BOOST into a rival duck to BONK them!",
			Touch = "BOOST into a rival duck to BONK them!",
		},
	},
}

-- Game feel: shot juice, trick callouts with a light combo bonus, near misses, bump shakes
-- (server: Services/Feel.luau; client: Controllers/Juice.luau). Kept subtle on purpose.
Config.Juice = {
	-- camera shake: amplitude in studs of camera offset, decays over Duration seconds
	Shake = {
		MaxOffset = 0.45, -- hard cap for all shakes added together
		MaxRoll = 1.2, -- degrees
		Frequency = 22, -- wobble speed
		-- ball hits: only when our duck hit it or was close (Near studs); scaled by speed
		HitNear = 18,
		HitMinSpeed = 45, -- slower taps don't shake
		HitFullSpeed = 130, -- full HitAmount at this speed
		HitAmount = 0.28,
		HitPowerScale = 1.4, -- hit power (closing speed) x this is compared with the speeds above
		HitDuration = 0.22,
		-- duck-on-duck bumps involving our duck
		BumpMinSpeed = 28, -- closing speed (studs/s) for a bump to count
		BumpFullSpeed = 90,
		BumpAmount = 0.32,
		BumpDuration = 0.25,
		BumpBonkSpeed = 55, -- above this a little "BONK!" pops at the contact point
		BumpCooldown = 0.5, -- per other duck
		-- goals: everyone, fading with distance from the goal
		GoalAmount = 0.35,
		GoalDuration = 0.45,
		GoalNear = 120,
	},
	-- impact punch: the field of view snaps in a few degrees and eases back (reads like a tiny freeze)
	Punch = { MinSpeed = 70, Fov = 3.5, Time = 0.14 },
	-- every duck-to-ball hit gets feedback sized by how HARD the duck hit it (its closing speed, so
	-- nudging an already-fast ball while dribbling stays small): the first tier whose Power it
	-- reaches, top down. A ball leaving at ScreamerSpeed always gets the Screamer tier (pink).
	-- Ring = white shock ring (studs across at its widest), Sparks = sparkle count, Flash = how white
	-- the ball flashes (0..1), Recoil = the hitting duck's head-back tilt (radians).
	-- Shake/punch only for our own duck (Shake above).
	Hit = {
		{ Power = 80, Ring = 13, Sparks = 18, Flash = 0.4, Recoil = 0.26 }, -- hard
		{ Power = 50, Ring = 10, Sparks = 10, Flash = 0.25, Recoil = 0.18 }, -- solid
		{ Power = 25, Ring = 6, Sparks = 4, Flash = 0.1, Recoil = 0.08 }, -- tap (softer touches show nothing extra)
	},
	HitScreamer = { Power = 0, Ring = 16, Sparks = 30, Flash = 0.55, Recoil = 0.32 },
	HitRepeat = 0.35, -- the same duck's ring/flash/recoil wait this long unless the new hit is a bigger tier
	HitRingTime = 0.28,
	HitFlashTime = 0.16,
	HitRecoilTime = 0.3,
	HitDuckRange = 12, -- fallback when the server names no hitter: the nearest duck within this
	ScreamerSpeed = 100, -- km/h (studs/s) for a SCREAMER
	-- ball trail colour by speed (Water's ball trail): first entry whose Speed the ball reaches, top down
	TrailColors = {
		{ Speed = 100, Color = Color3.fromRGB(255, 92, 140) }, -- screamer pink
		{ Speed = 85, Color = Color3.fromRGB(255, 160, 60) }, -- orange
		{ Speed = 70, Color = Color3.fromRGB(255, 226, 92) }, -- yellow
		{ Speed = 0, Color = Color3.new(1, 1, 1) },
	},
	-- tricks: bonus points on top of the normal shot/save/goal points. One touch can earn several
	-- (shown together); they're credited once, when the shot or save is detected or when it goes in.
	Tricks = {
		Aerial = { Text = "AERIAL", Points = 20 }, -- touch while flying (AirHeight above water/ground)
		Dive = { Text = "DIVE SHOT", Points = 20 }, -- touch within DiveWindow s of being deep under water
		Long = { Text = "LONG SHOT", Points = 15 }, -- touch at least LongDistance from the goal mouth
		Screamer = { Text = "SCREAMER", Points = 15 }, -- ball leaves at ScreamerSpeed or more
		Teamwork = { Text = "TEAMWORK", Points = 20 }, -- goal after TeamworkDucks teammates touched it in TeamworkWindow s
		SuperSave = { Text = "SUPER SAVE", Points = 25 }, -- an aerial save
		HeadDribble = { Text = "HEAD DRIBBLE", Points = 20 }, -- wave 2: carried / balanced the ball for HeadDribble.Time s
		BuzzerBeater = { Text = "BUZZER BEATER", Points = 30 }, -- wave 2: scored while the Match attribute Buzzer is on
	},
	-- head dribble (Feel): carry touches, or the ball resting on the duck's head (ball bottom within
	-- RestHeight of the duck's top, flat offset RestFlat or less), by the same duck with gaps of Gap s or
	-- less, lasting Time s. The longest run feeds the duck's DribbleBest stat.
	HeadDribble = { Time = 2.5, Gap = 0.5, RestHeight = 1.5, RestFlat = 2.5 },
	-- Match stats from Feel: a burst is a duck leaving the water (bottom Height above it, rising at
	-- MinRise or more) within Window s of being deep; a strip ride is getting onto a boost strip
	BurstStat = { Height = 1, MinRise = 20, Window = 1.5 },
	AirHeight = 4,
	DiveDepth = 4, -- below the water surface
	DiveWindow = 1.2,
	LongDistance = 110,
	TeamworkDucks = 3,
	TeamworkWindow = 8,
	GoalCreditWindow = 3, -- a goal credits the scorer's tricks from a touch up to this long before
	-- combo: tricks by the same duck within Window seconds chain; the bonus (trick points only) grows
	-- by Step per link up to Max. Goal/shot/save points are never multiplied.
	Combo = { Window = 10, Step = 0.5, Max = 2 },
	-- near miss: the ball heads at a goal mouth at MinSpeed or faster, comes within Config.Goal.MouthRadius
	-- + Extra of its centre, and gets more than Leave studs further out again without going in
	NearMiss = { Extra = 6, Leave = 10, MinSpeed = 25, Cooldown = 5, Texts = { "OOOH!", "SO CLOSE!", "ALMOST!" } },
	-- callouts: big text for our own tricks and near misses, under the score pill
	Callout = { Y = 0.2, TextSize = 46, SubSize = 24, Time = 1.6, AfterKickoff = 0.9 }, -- AfterKickoff: a held goal trick waits this long after GO
	TrickColor = Color3.fromRGB(255, 214, 70),
	ComboColor = Color3.fromRGB(255, 120, 170),
	NearMissColor = Color3.new(1, 1, 1),
	CalloutStroke = Color3.fromRGB(30, 36, 86),
}

-- Social: quack, emotes and quick-chat phrases (server: Services/Social.luau; client:
-- Controllers/Social.luau). Phrases are fixed text, so nothing typed goes to other players.
-- The buttons fold out from the left screen edge, away from the touch controls (bottom-right).
-- Emotes are free; a later shop wave can gate entries here.
Config.Social = {
	QuackCooldown = 1.2,
	EmoteCooldown = 2.5,
	ChatCooldown = 3,
	BubbleTime = 2.5, -- seconds a speech bubble stays over a duck
	BubbleOffset = 7.4, -- studs above the duck's centre (over its name tag)
	BubbleMaxDistance = 220,
	Emotes = {
		{ Id = "Spin", Icon = "🌀", Name = "Spin", Time = 0.8 },
		{ Id = "Flip", Icon = "🤸", Name = "Flip", Time = 0.9 },
		{ Id = "Dance", Icon = "💃", Name = "Dance", Time = 1.6 },
		{ Id = "Hearts", Icon = "💖", Name = "Love", Time = 1.4 },
		{ Id = "Party", Icon = "🎉", Name = "Party", Time = 1.2 },
	},
	Phrases = { "Nice shot!", "Pass!", "Thanks!", "So close!", "GG!" },
	QuackTime = 0.45,
	-- bots join in: after a goal each bot on the scoring team may celebrate, and they say GG at the end
	BotCelebrateChance = 0.5,
	BotGGChance = 0.6,
	-- layout (1280x720 pixels, scaled with the HUD)
	ButtonSize = 58,
	EdgeX = 14,
	CenterY = 0.5, -- of the screen height
	-- touch: the buttons sit side by side in the upper left, under the MENU button (out of the
	-- thumbstick's lower-left start area), at least Config.Hud.TapMin across
	TouchTop = 190, -- layout px from the top
	EmoteCell = 50,
	PanelAutoClose = 6,
	TextSize = 20,
	BubbleTextSize = 22,
}

-- Roblox badges. Make each badge in Creator Hub (Experience > Engagement > Badges), then paste its
-- id here; a badge with id 0 is skipped. Icons to upload are in assets/badges/.
Config.Badges = {
	FirstSplash = 0, -- play your first match
	FirstDunk = 0, -- score a goal
	HatTrick = 0, -- 3 goals in one match
	Screamer = 0, -- a shot at Config.Juice.ScreamerSpeed or faster
	AerialDunk = 0, -- score with an aerial touch
	FirstWin = 0, -- win a match
	HotStreak = 0, -- win HotStreakWins matches in a row (in one server visit)
	HotStreakWins = 3,
}

----------------------------------------------------------------------------------------------------
-- Wave 2 server meta (package P1; docs/SPEC_WAVE2.md sections 2, 3, 5, 7-11)
----------------------------------------------------------------------------------------------------
-- XP, levels, name-tag styles and the earned duck collection (Services/Progression.luau)
Config.Progression = {
	-- XP from one finished match (needs Shop.Rewards.MinSeconds and the AFK guard)
	MatchXp = {
		Played = 40,
		Win = 25,
		Goal = 15, -- doubled in a Golden Ball match
		Assist = 10,
		Save = 10,
		Shot = 3,
		TrickPoints = 0.25, -- x trick points
		Award = 10, -- each award card (at most Awards.MaxPerPlayer)
		Cap = 180,
	},
	-- Need(L) = min(Base + Step x (L - 1), MaxNeed) XP from level L to L + 1
	Base = 100,
	Step = 40,
	MaxNeed = 1200,
	MaxLevel = 100,
	StarterHat = "PropellerCap", -- fallback when Config.FirstSession.StarterHat is missing
	SaveWait = 4, -- seconds results wait for the match-end saves before showing rewards
	-- level rewards; any level not listed pays DefaultBread + DefaultPerTen x floor(L / 10)
	-- Kind "Bread" (Amount) | "Item" (Id; OwnedBread is paid instead if it's already owned) | "Unlock" (Id)
	Levels = {
		[2] = { { Kind = "Bread", Amount = 50 } },
		[3] = { { Kind = "Item", Id = "TagSplash" }, { Kind = "Unlock", Id = "Ranked" } },
		[4] = { { Kind = "Bread", Amount = 75 } },
		[5] = { { Kind = "Item", Id = "BathBomb" } },
		[6] = { { Kind = "Bread", Amount = 100 } },
		[7] = { { Kind = "Bread", Amount = 100 } },
		[8] = { { Kind = "Item", Id = "TagSunset" } },
		[9] = { { Kind = "Bread", Amount = 100 } },
		[10] = { { Kind = "Item", Id = "CowboyHat", OwnedBread = 400 } },
		[12] = { { Kind = "Bread", Amount = 150 } },
		[14] = { { Kind = "Bread", Amount = 150 } },
		[15] = { { Kind = "Item", Id = "TagBubblegum" } },
		[20] = { { Kind = "Item", Id = "NightOwl" } },
		[25] = { { Kind = "Item", Id = "TagRainbow" } },
		[30] = { { Kind = "Item", Id = "VikingHelmet", OwnedBread = 600 } },
		[40] = { { Kind = "Item", Id = "TagGalaxy" } },
		[50] = { { Kind = "Item", Id = "Diamond" } },
	} :: { [number]: { { Kind: string, Id: string?, Amount: number?, OwnedBread: number? } } },
	DefaultBread = 50,
	DefaultPerTen = 10,
	-- name-tag styles (Catalog Kind "Tag"): gradient fill (top to bottom) and text stroke
	TagStyles = {
		TagPlain = { Top = Color3.fromRGB(255, 255, 255), Bottom = Color3.fromRGB(255, 255, 255), Stroke = Color3.fromRGB(30, 36, 86) },
		TagSplash = { Top = Color3.fromRGB(150, 235, 255), Bottom = Color3.fromRGB(40, 160, 255), Stroke = Color3.fromRGB(10, 50, 120) },
		TagStreaky = { Top = Color3.fromRGB(255, 220, 90), Bottom = Color3.fromRGB(255, 110, 40), Stroke = Color3.fromRGB(110, 40, 10) },
		TagSunset = { Top = Color3.fromRGB(255, 190, 110), Bottom = Color3.fromRGB(255, 90, 150), Stroke = Color3.fromRGB(100, 30, 70) },
		TagBubblegum = { Top = Color3.fromRGB(255, 200, 235), Bottom = Color3.fromRGB(255, 110, 200), Stroke = Color3.fromRGB(120, 30, 100) },
		TagRainbow = { Top = Color3.fromRGB(255, 120, 120), Bottom = Color3.fromRGB(110, 200, 255), Stroke = Color3.fromRGB(40, 40, 110) },
		TagGalaxy = { Top = Color3.fromRGB(180, 140, 255), Bottom = Color3.fromRGB(60, 30, 140), Stroke = Color3.fromRGB(20, 10, 60) },
	} :: { [string]: { Top: Color3, Bottom: Color3, Stroke: Color3 } },
	-- earned ducks: granted once when the milestone is checked (match end, level-up, tutorial done).
	-- Check: "Level" (Target) | "Stat" (Stats[Stat] >= Target) | "Tutorial" | "Streak" (a full 7-day
	-- cycle) | "RankBest" (best Ranked tier index >= Target)
	Collection = {
		{ Id = "PondPal", Check = "Tutorial", Target = 1, Text = "Finish the tutorial" },
		{ Id = "BathBomb", Check = "Level", Target = 5, Text = "Reach level 5" },
		{ Id = "SunsetDuck", Check = "Streak", Target = 7, Text = "Complete a 7-day streak" },
		{ Id = "SplashHero", Check = "Stat", Stat = "Goals", Target = 25, Text = "Score 25 goals" },
		{ Id = "Lifeguard", Check = "Stat", Stat = "Saves", Target = 30, Text = "Make 30 saves" },
		{ Id = "Trickster", Check = "Stat", Stat = "Tricks", Target = 50, Text = "Land 50 tricks" },
		{ Id = "GoldenHour", Check = "Stat", Stat = "GoldenGoals", Target = 1, Text = "Score a Golden Ball goal" },
		{ Id = "Champion", Check = "Stat", Stat = "Wins", Target = 25, Text = "Win 25 matches" },
		{ Id = "LakeLegend", Check = "RankBest", Target = 3, Text = "Reach Lake tier in Ranked" },
		{ Id = "NightOwl", Check = "Level", Target = 20, Text = "Reach level 20" },
		{ Id = "Diamond", Check = "Level", Target = 50, Text = "Reach level 50" },
	} :: { { Id: string, Check: string, Stat: string?, Target: number, Text: string } },
	RequestsPerSecond = 2, -- Progress remote (reroll, board, clip)
	ClipEventsPerVisit = 5, -- ClipStarted analytics events counted per server visit
}

-- Daily quests (00:00 UTC reset; one free same-tier reroll a day). Stat = the per-duck match stat
-- (duck model attribute) that counts toward it; "Play" and "Win" are special.
Config.Quests = {
	PerTier = { "Easy", "Medium", "Hard" }, -- one of each a day
	Rewards = {
		Easy = { Xp = 40, Bread = 30 },
		Medium = { Xp = 60, Bread = 50 },
		Hard = { Xp = 90, Bread = 80 },
	} :: { [string]: { Xp: number, Bread: number } },
	AllDoneXp = 50,
	Pool = {
		{ Id = "Play", Text = "Play 3 matches", Target = 3, Tier = "Easy", Stat = "Play" },
		{ Id = "Touch", Text = "Touch the ball 25 times", Target = 25, Tier = "Easy", Stat = "Touches" },
		{ Id = "Shots", Text = "Take 3 shots on goal", Target = 3, Tier = "Easy", Stat = "Shots" },
		{ Id = "Bursts", Text = "Burst out of a deep dive 4 times", Target = 4, Tier = "Easy", Stat = "Bursts" },
		{ Id = "Strips", Text = "Ride a boost strip 3 times", Target = 3, Tier = "Easy", Stat = "Strips" },
		{ Id = "Goals", Text = "Score 2 goals", Target = 2, Tier = "Medium", Stat = "Goals" },
		{ Id = "Assist", Text = "Get an assist", Target = 1, Tier = "Medium", Stat = "Assists" },
		{ Id = "Saves", Text = "Make 2 saves", Target = 2, Tier = "Medium", Stat = "Saves" },
		{ Id = "Tricks", Text = "Land 2 tricks", Target = 2, Tier = "Medium", Stat = "Tricks" },
		{ Id = "Aerial", Text = "3 aerial touches", Target = 3, Tier = "Medium", Stat = "Aerials" },
		{ Id = "Screamer", Text = "Hit a 100 km/h screamer", Target = 1, Tier = "Hard", Stat = "Screamers" },
		{ Id = "Win", Text = "Win a match (any mode)", Target = 1, Tier = "Hard", Stat = "Win" },
		{ Id = "Dribble", Text = "Land a HEAD DRIBBLE", Target = 1, Tier = "Hard", Stat = "HeadDribbles" },
	} :: { { Id: string, Text: string, Target: number, Tier: string, Stat: string } },
}

-- Forgiving 7-day streak: a day counts on the first finished match of a new UTC day; a missed day
-- pauses it (never resets). After day 7 it wraps to day 1 and Cycles goes up. Later = later cycles.
Config.Streak = {
	Days = {
		{ Kind = "Bread", Amount = 50 },
		{ Kind = "Xp", Amount = 75 },
		{ Kind = "Bread", Amount = 100 },
		{ Kind = "Item", Id = "TagStreaky", Later = { Kind = "Xp", Amount = 100 } },
		{ Kind = "Bread", Amount = 150 },
		{ Kind = "Xp", Amount = 150 },
		{ Kind = "Item", Id = "SunsetDuck", Later = { Kind = "Bread", Amount = 300 } },
	} :: { { Kind: string, Amount: number?, Id: string?, Later: { Kind: string, Amount: number }? } },
}

-- Post-match awards (Services/Awards.luau). Each goes to its best qualifier (ties share); every
-- human with none gets a fallback. Text: {n} = the stat. Stat = per-duck match attribute.
Config.Awards = {
	MaxPerPlayer = 2, -- cards (and award XP) per player, in list order
	List = {
		{ Id = "Mvp", Text = "MVP", Stat = "Points", Min = 1 },
		{ Id = "Sharpshooter", Text = "{n} goals!", Stat = "Goals", Min = 2 },
		{ Id = "Playmaker", Text = "Playmaker", Stat = "Assists", Min = 1 },
		{ Id = "Wall", Text = "The Wall", Stat = "Saves", Min = 2 },
		{ Id = "TopSpeed", Text = "Top Speed {n} km/h", Stat = "TopHit", Min = 60 },
		{ Id = "SplashStar", Text = "Splash Star", Stat = "Bursts", Min = 3 },
		{ Id = "SkyDuck", Text = "Sky Duck", Stat = "Aerials", Min = 2 },
		{ Id = "Magnet", Text = "Ball Magnet", Stat = "Touches", Min = 12 },
		{ Id = "Trickster", Text = "Trickster", Stat = "TrickPts", Min = 40 },
		{ Id = "Dribbler", Text = "Dribble King {n} s", Stat = "DribbleBest", Min = 2, Decimals = 1 },
		{ Id = "Clutch", Text = "Clutch!", Stat = "LateGoal", Min = 1 },
		{ Id = "NeverGiveUp", Text = "Never Gave Up", Stat = "LateAct", Min = 1, LosersOnly = true },
	} :: { { Id: string, Text: string, Stat: string, Min: number, Decimals: number?, LosersOnly: boolean? } },
	TeamPlayer = { Id = "TeamPlayer", Text = "{n} touches", Stat = "Touches", Min = 1 },
	GoodSport = { Id = "GoodSport", Text = "Good Sport" },
	ClutchWindow = 30, -- an equaliser in the last 30 s is clutch
	LateWindow = 60, -- Never Gave Up: scored or saved in the last 60 s
	-- personal highlight: the first that matches ({n} = the number). (Not under Config.Results,
	-- which P2 owns for the screen's layout and timing.)
	Highlights = {
		HatTrick = "Hat trick!",
		Winner = "You scored the winner!",
		Screamer = "Your {n} km/h screamer!",
		Saves = "{n} saves kept it close!",
		FirstGoal = "Your first goal!",
		CloseOne = "Close one! Rematch?",
		Touches = "{n} touches. Next one's yours!",
		Fallback = "Good game! Next one's yours!",
	},
	-- Play of the Game score per goal: ball speed + these
	Potg = { PerTrick = 20, Buzzer = 30, OvertimeWinner = 25, Aerial = 15, TrickWindow = 3 },
}

-- Ranked, light (Services/Ranked.luau): you (or your squad) + bots vs bots set by your tier
Config.Ranked = {
	UnlockLevel = 3,
	Tiers = {
		{ Id = "Puddle", Points = 0, Opponents = "Easy", Teammates = "Medium" },
		{ Id = "Pond", Points = 100, Opponents = "Medium", Teammates = "Medium" },
		{ Id = "Lake", Points = 250, Opponents = "Medium", Teammates = "Medium", ReactionDelay = 0.15 },
		{ Id = "River", Points = 450, Opponents = "Hard", Teammates = "Hard" },
		{ Id = "Ocean", Points = 700, Opponents = "Hard", Teammates = "Hard" },
		{ Id = "Legend", Points = 1000, Opponents = "Hard", Teammates = "Hard", Mistake = 0.02 },
	} :: { { Id: string, Points: number, Opponents: string, Teammates: string, ReactionDelay: number?, Mistake: number? } },
	Win = 20,
	PerMargin = 1, -- per goal of winning margin...
	MaxMargin = 3, -- ...up to this many
	Mvp = 5,
	Loss = -8, -- also for leaving early (taken at kickoff, given back when the match is finished)
	Placements = 5, -- the first ranked matches never lose points
	PayScale = "Hard", -- Bread scale (Shop.Rewards.BotDifficultyScale key)
}

-- Golden Ball windows (Services/Events.luau, all from os.time() in UTC so every server agrees)
Config.GoldenBall = {
	EveryHours = 3, -- a window starts every 3 hours on the hour (00, 03, 06 ... UTC)...
	WindowMinutes = 15, -- ...and lasts this long
	-- Golden Hour: weekend days (os.date "!*t" wday: 1 = Sunday, 7 = Saturday) from StartHour to EndHour UTC
	GoldenHour = { Days = { 1, 7 }, StartHour = 17, EndHour = 19 },
	GoalBread = 10, -- Bread per golden goal, outside Shop.Rewards.Cap...
	MaxGoals = 3, -- ...for at most this many goals a match
	XpGoalMultiplier = 2,
	-- arena mood picked at each match start (Match attribute Mood); a golden match forces GoldenMood
	MoodWeights = { Day = 0.5, Sunset = 0.3, Night = 0.2 } :: { [string]: number },
	GoldenMood = "Sunset",
	PublishEvery = 30, -- seconds between updates of the Match attributes GoldenLive/GoldenNext/GoldenEnd
}

-- Server crown and the weekly board (Services/Leaderboard.luau)
Config.Leaderboard = {
	StorePrefix = "QL_WeeklyXp_", -- OrderedDataStore per week
	WeekOffset = 345600, -- week = floor((os.time() - WeekOffset) / 604800): resets Monday 00:00 UTC
	WriteEvery = 60, -- a player's weekly XP is written at most once per this many seconds
	ReadEvery = 300, -- the top board is read (and cached) this often
	Top = 50,
	CrownMinHumans = 2,
}

-- Analytics (Services/Analytics.luau)
Config.Analytics = {
	Enabled = true,
	Devices = { "Phone", "Tablet", "PC", "Console" },
	Onboarding = {
		"Joined",
		"Ready",
		"TutorialStart",
		"SwimBoostDone",
		"BumpDone",
		"TutorialGoal",
		"FirstKickoff",
		"FirstMatchEnd",
		"SecondMatchStart",
		"FirstShopBuy",
	},
	-- Match funnel steps (funnel "Match", session id = the match id). PlayAgain and Home both log the
	-- last step as "PostMatch" (a stable step name) plus a custom event naming the choice.
	MatchFunnel = { Kickoff = 1, FirstTouch = 2, Minute2 = 3, FullTime = 4, PlayAgain = 5, Home = 5 } :: { [string]: number },
	PostMatchStep = "PostMatch",
	Minute2At = 120, -- seconds of play for the Minute2 step
	Currency = "SplashCoins", -- analytics currency name (players see "Splash Coins"; the saved field is still Bread)
	Buckets = { { Max = 3, Name = "M1-3" }, { Max = 10, Name = "M4-10" }, { Max = math.huge, Name = "M11+" } },
}

-- Quack Bonk (wave 2, P4: Services/Bonk.luau validates, DuckControl spins the victim; P3 draws it).
-- Boost into an opponent at closing speed MinSpeed or more: a cartoon spin-out. No points, no feed.
Config.Bonk = {
	Enabled = true,
	RequireBoost = true,
	MinSpeed = 55, -- closing speed (studs/s), checked by the attacker's client (and for bots on the server)
	ServerMinSpeedShare = 0.6, -- the server wants the attacker moving at least this share of MinSpeed
	SpinTime = 0.9,
	SpinTurns = 2,
	ControlDuring = 0.25, -- share of steering the victim keeps; no boost while spinning
	Knock = 22,
	KnockUp = 14,
	BoostRefund = 15,
	AttackerCooldown = 3,
	VictimImmune = 5, -- after any bonk (model attribute BonkImmune, a faint shimmer)
	PairCooldown = 10, -- same attacker on the same victim
	AntiChainCount = 2, -- this many bonks on one victim within AntiChainWindow...
	AntiChainWindow = 30,
	AntiChainImmune = 15, -- ...gives at least this long immune (and until the first of them is AntiChainWindow old)
	KickoffGrace = 3, -- after GO
	ClaimRange = 4.5, -- added to the two radii
	MaxLag = 10, -- added on top, on server positions
	MaxClaimsPerSecond = 4,
	BotChance = 0.3, -- Hard bots only, rolled once per contact when already on course
	BotRollCooldown = 1.5,
}

-- Trailer capture tools (docs/PLAN_TRAILER.md). Studio only: both the server service and the client
-- director check RunService:IsStudio() and do nothing in a live server.
Config.Trailer = {
	Enabled = true,
	ToggleKey = Enum.KeyCode.T, -- with Shift: trailer mode on/off (spectator, menu hidden)
	HudKey = Enum.KeyCode.H, -- HUD mode: Auto / On / Off
	CelebrationKey = Enum.KeyCode.C, -- celebration forced on the next goal
	HoldKey = Enum.KeyCode.P, -- hold the current shot (no auto cuts)
	ShotTime = NumberRange.new(3.2, 5.2), -- auto director: seconds per shot
	BotSkill = "Hard", -- every bot plays at this Config.Difficulty tier while anyone watches (nil: leave)
	NoKeepers = true, -- the third bot of each team plays support, not keeper (more goals on camera)
	NoSuctionGrace = true, -- a defender's clearance doesn't switch the goal's pull off
	KeepClock = 40, -- the server puts the clock back to full when it drops below this (no full time)
	Celebrations = { "Quackuuu", "QuackAttack", "Geyser" }, -- "Cycle" walks these, one per goal
	LabelTime = 1.6, -- the corner label shows this long after a key press (off-camera otherwise)
	-- ScreenGuis the HUD toggle hides while the ball is in play (goal banner, replay overlay and
	-- celebration guis are left to their own controllers)
	HideGuis = { "Hud", "TouchControls", "Juice", "Social", "DunkPill", "Progress", "FirstTips" },
	-- hidden the whole time trailer mode is on (unless HUD mode is On): menu button, coin counter
	AlwaysHideGuis = { "HomeOverlay", "Shop" },
	Shots = {
		Chase = { Fov = 72, Back = 16, Up = 5.5, Lag = 5 },
		Skim = { Fov = 55, Side = 26, Up = 1.4, Lag = 3 },
		Tele = { Fov = 24, Height = 40, Out = 8, Lag = 6 }, -- Out: past the pool edge, inside the glass
		Crane = { Fov = 50, RadiusX = 200, RadiusZ = 150, Height = NumberRange.new(60, 115), Spin = 0.09 },
		Under = { Fov = 76, Depth = 7, Back = 18, Lag = 4 },
		-- behind the ball looking at the funnel it is heading for (InsideChance: from inside the funnel)
		Goal = { Fov = 62, Behind = 24, Up = 6, Inside = 3, InsideChance = 0.3, Lag = 5 },
		Crowd = { Fov = 50, Inset = 34, Up = 9, Pan = 0.06 },
		Dome = { Fov = 62, Time = 6, From = Vector3.new(-40, 118, 10), To = Vector3.new(0, 30, -95) },
		Hero = { Fov = 45, Radius = 22, Up = 5, Spin = 0.35 },
	},
}

return Config
