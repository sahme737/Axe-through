--!strict
-- How planes fly. Studs, seconds, degrees. 40 studs = 1 m. 2026-12-28: everything 40% slower after Syed played it ("so SO fast").
-- Maths and proof: docs/DESIGN.md sections 2 and 3.
local Types = require(script.Parent.Parent.Types)

-- Turn radius = speed / (turn in radians). Two circles of the widest turner fit side by side in the 200-wide kitchen.
local Planes: { [string]: Types.PlaneStats } = {
	-- Reference plane: turn radius 29, kitchen length in 7 s, 15 pellets to shoot down.
	sprout = {
		speed = 40,
		boostSpeed = 58,
		boostTime = 3,
		boostRefill = 5,
		turn = 90,
		pitch = 68,
		health = 100,
		damage = 1,
		radius = 4, -- just inside the 9-stud wingspan: near misses miss
	},
	-- Quick and nimble, 11 pellets to shoot down. Radius 29.
	dart = {
		speed = 44,
		boostSpeed = 65,
		boostTime = 2.6,
		boostRefill = 4.5,
		turn = 96,
		pitch = 73,
		health = 76, -- 11 pellets, 4 fewer than Sprout
		damage = 1,
		radius = 3.6,
	},
	-- Slow and tough: 20 pellets. Hits a bit harder because it gets fewer chances. Radius 27.
	bumble = {
		speed = 35,
		boostSpeed = 50,
		boostTime = 3,
		boostRefill = 5.5,
		turn = 83,
		pitch = 61,
		health = 134, -- 20 pellets
		damage = 1.1,
		radius = 4.6, -- big target
	},
	-- Tightest circle in the house, radius 23. 18 pellets to down a Sprout instead of 15. Cannot chase or escape in a straight line.
	loop = {
		speed = 36,
		boostSpeed = 52,
		boostTime = 2.4,
		boostRefill = 5,
		turn = 101,
		pitch = 76,
		health = 77, -- 11 pellets
		damage = 0.85,
		radius = 4.2, -- two wings: taller target
	},
	-- Hit and run: 300 studs of boost, radius 33. Loses any turning fight.
	comet = {
		speed = 43,
		boostSpeed = 68,
		boostTime = 4.4,
		boostRefill = 6.5,
		turn = 83,
		pitch = 62,
		health = 104, -- 15 pellets
		damage = 1.2, -- its passes are short, so they count
		radius = 4,
	},
	-- Twin engines, 1.5x special ammo (Combat.AmmoScale). Slightly weak gun: lives off pickups. Radius 28.
	mallard = {
		speed = 38,
		boostSpeed = 55,
		boostTime = 3,
		boostRefill = 5.5,
		turn = 86,
		pitch = 64,
		health = 112, -- 16 pellets
		damage = 0.95,
		radius = 4.4,
	},
	-- Twin-tail jet: 6.5 s of afterburner, 416 studs, twice the living room; then 9 s to fill it. Radius 29.
	talon = {
		speed = 43,
		boostSpeed = 64,
		boostTime = 6.5,
		boostRefill = 9, -- a share of time boosting like Sprout's: longer runs, not more of them
		turn = 86,
		pitch = 68,
		health = 108, -- 11 pellets
		damage = 1.05,
		radius = 4.2,
	},
	-- Flying wing. While something of theirs that is not a plane lies below it, a bomb falls by itself. Radius 27.
	manta = {
		speed = 37,
		boostSpeed = 54,
		boostTime = 3,
		boostRefill = 5.5,
		turn = 80,
		pitch = 62,
		health = 122,
		damage = 0.97,
		radius = 4.8, -- wide: the biggest target
		bombBay = 1.2, -- seconds from bomb to bomb: one or two in a pass. Combat.BombBay
	},
	-- Tank buster. Half the shots, each worth two: 5 thumps down a Sprout. Radius 27.
	grizzly = {
		speed = 35,
		boostSpeed = 49,
		boostTime = 3,
		boostRefill = 5.5,
		turn = 81,
		pitch = 62,
		health = 122,
		damage = 2.15,
		gunRate = 0.5, -- x the pellet gun's rate
		radius = 4.4,
	},
	-- The fastest thing in the house: 74 is still under a bottle rocket (84). Widest circle: radius 36, two of them still fit the kitchen.
	arrow = {
		speed = 47,
		boostSpeed = 74,
		boostTime = 3.2,
		boostRefill = 6,
		turn = 75,
		pitch = 58,
		health = 100,
		damage = 1.45, -- it passes and is gone
		radius = 3.8,
	},
	-- Air brake in: 11 studs/s and 270 degrees/s, so it faces the other way in 0.7 s. The softest gun pays for it. Radius 24.
	saucer = {
		speed = 37,
		boostSpeed = 53,
		boostTime = 2.6,
		boostRefill = 5,
		turn = 90,
		pitch = 70,
		health = 94,
		damage = 0.86,
		radius = 4.2,
		brakeTurn = 3, -- instead of Handling.brakeTurn
	},
}

return {
	Planes = Planes,
	DefaultPlane = "sprout",

	-- Handling shared by every plane
	Handling = {
		steerResponse = 12, -- 1/s ease towards stick input; 90% of the turn in 0.19 s: crisp, and still no jerk on the first frame
		steerRelease = 18, -- 1/s when the stick is let go or thrown the other way: under 6 degrees of drift, so aim stops where you stop
		speedResponse = 2.5, -- 1/s ease towards target speed; boost is felt in under half a second
		maxPitch = 65, -- degrees; no upside-down flying, so phone players never lose the horizon
		levelRate = 45, -- degrees/s nose returns to level with the stick centred
		levelDelay = 0.25, -- seconds of centred stick before levelling starts, so lining up a climb holds
		maxBank = 58, -- degrees of visual lean at full turn
		bankResponse = 6, -- 1/s ease of the lean
		diveSpeed = 0.12, -- up to +12% speed nose fully down; x sin(pitch)
		climbSpeed = 0.1, -- up to -10% nose fully up
		slow = 0.25, -- throttle right back: x cruise. Syed, 2026-12-28: "slow down further"
		fast = 1.3, -- throttle right open: x cruise. Boost is still faster
		slowTurn = 1.7, -- turning at the slowest: round on the spot, about 9 studs across; "easier to turn around when slowed"
		fastTurn = 0.94,
		minSpeed = 9, -- slowest a plane ever flies on its own
		bounceSpeed = 18, -- a wall never slows you below this
		brakeSpeed = 0.3, -- cruise multiplier while braking; never under minSpeed
		brakeTurn = 1.6, -- turn multiplier while braking: whoever is behind you flies past
		brakeResponse = 6, -- 1/s: how fast the air brake bites (speedResponse for everything else)
		boostTurn = 0.85, -- turn multiplier while boosting: straight lines pay
		boostMinStart = 0.15, -- of the tank, so a drained boost does not stutter
		boostRefillDelay = 0.6, -- seconds after letting go
	},

	Boost = {
		surge = 0.45, -- share of the missing boost speed handed over at once, so the button is felt on the first frame
	},

	Roll = {
		time = 0.55, -- one full spin
		cooldown = 2.4, -- rockets come about every 6 s at most; you can always dodge one, not two
		sidestep = 16, -- studs moved sideways over the roll: nearly two wingspans, so a tracked pellet stream misses
		turnScale = 0.6, -- steering kept while rolling
		breaksLock = true, -- a homing rocket loses this target for good, if
		shake = 60, -- it is inside this many studs when the roll STARTS (0.7 s of missile). Earlier does nothing
	},

	-- One press: throw the brakes out for a moment, let them overshoot
	AirBrake = {
		time = 1.2, -- seconds
		cooldown = 3,
		lockSteer = 0, -- LockOn.steer against a plane with its air brake out,
		near = 80, -- studs: near enough for "BRAKE!". From further off they do not fly past in time
		matched = 14, -- studs/s: unless you are at most this much faster than it. Slow down to stay on them
		overshoot = 2.5, -- seconds from the press in which an enemy that was behind you and is now ahead counts as "overshot"
	},

	Bounce = {
		hardSpeed = 34, -- studs/s INTO the surface; Sprout needs steeper than 58 degrees, so scrapes are free
		keep = 0.55, -- of the into-surface speed handed back as knock
		minKnock = 14, -- always pushed clear of the wall
		knockFade = 3.5, -- 1/s
		hardStun = 0.45, -- seconds of 40% steering after a hard crash
		stunSteer = 0.4,
		turnAway = 140, -- degrees/s the nose is swung along the wall after a touch, so nobody sticks to walls
		cooldown = 0.4, -- seconds between counted contacts
	},

	-- Automatic wall help. Can be switched off in settings.
	WallHelp = {
		lookAhead = 0.9, -- seconds of flight checked ahead
		steer = 0.45, -- share of full turn added away from the wall; less than a player's own full stick
	},

	-- Help lining up: the plane leans towards the enemy or ring you are nearly pointing at. Every device; a switch in settings.
	LineUp = {
		cone = 22, -- degrees from the nose where it starts
		range = 150, -- studs, enemies
		ringRange = 150,
		steer = 0.45, -- most stick it adds: always less than your own
		settle = 0.35, -- seconds it takes to close the gap
		calmAngle = 9, -- degrees: closer than this your own stick is softened
		calm = 0.5,
		letGo = 0.55, -- steering this hard the other way: it lets go
	},

	Input = {
		throttleRate = 0.8, -- of the whole lever a second, on keys and gamepad
		throttleWheel = 0.12, -- one notch of the mouse wheel
		stickDeadzone = 0.1,
		stickCurve = 1.7, -- exponent: fine near the centre
		stickRadius = 60, -- px at 1x scale on a phone
		mouseDeadzone = 0.04, -- share of screen height
		mouseFull = 0.4, -- share of screen height from the centre that means full turn
		rollSwipe = 90, -- px flick on the right side within rollSwipeTime = roll
		rollSwipeTime = 0.22,
		brakeSwipe = 45, -- px flick down there = air brake. Shorter: FIRE sits 58 px above the edge of a small phone
		tapHold = 0.08, -- seconds a still thumb rests on a button before it counts, so a flick that starts there presses nothing
		tapStill = 10, -- px
		brakeTap = 0.3, -- seconds between two taps on S = air brake
		invertY = true, -- default setting: pull back to climb, like a real plane (Syed, 2026-12-28)
	},

	Camera = {
		distance = 24,
		phone = 21, -- on a phone: 14% bigger, the aim still well clear of the plane
		height = 7,
		lookAhead = 30, -- studs ahead of the nose
		follow = 9, -- 1/s ease
		roll = 0.25, -- share of bank the camera shares; more makes small screens sickening
		fov = 72,
		boostFov = 82,
		-- What boosting and braking do to the view, on top of boostFov. All of these are off with "Less camera shake"
		boostBack = 5, -- studs the plane runs away from you as it takes off
		brakeIn = 6, -- studs you are thrown towards it
		brakeFov = 62,
		pull = 9, -- 1/s, twice over: about half a second, for the distance and the view alike
		lens = { 18, 35 }, -- studs from the camera: batteries are gone at the first, whole at the second
		rim = 0.3, -- and up to twice as far away they fade over this share of the half screen, before its edge cuts them
		lane = 5, -- studs either side of the line to your own plane that they keep free
		diveFov = 4, -- degrees wider, straight down
		fovResponse = 9, -- 1/s: the view opens with the boost, not after it
		minDistance = 9, -- when squeezed by furniture
		radius = 1.5, -- camera collision
		spectate = 40, -- distance of the slow orbit while waiting to respawn
		punch = { degrees = 5, seconds = 0.25 }, -- the view tightens when you shoot someone down
	},

	-- The aim circle sits as far away as what you are chasing, so it lies over the target instead of behind it
	Aim = {
		near = 30, -- studs
		far = 120, -- also with no target
		response = 10, -- 1/s
	},

	-- Your own hits
	HitMark = {
		hold = 0.2, -- seconds a hit may wait for its tracer to arrive on your screen
		reset = 1, -- seconds without a hit before the running total starts again
	},

	-- Vibration, 0..1 for the two motors of a gamepad; phones get the closest built-in tap
	Haptics = {
		light = { small = 0.35, large = 0, seconds = 0.06 }, -- you hit
		medium = { small = 0.5, large = 0.45, seconds = 0.12 }, -- you were hit
		strong = { small = 0.8, large = 1, seconds = 0.3 }, -- a plane went down, theirs or yours
		gap = 0.1, -- seconds between two of the same strength
	},

	Net = {
		sendRate = 20, -- own plane, per second
		broadcastRate = 20,
		interpolation = 0.12, -- seconds others are shown behind: two updates plus jitter
		extrapolateMax = 0.2, -- then hold still rather than guess through a wall
		history = 1, -- seconds kept per plane
		speedSlack = 1.25, -- allowed over boost speed, dive bonus and gusts included
		positionSlack = 14, -- studs of forgiveness on top, about one lost update
		strikes = 4, -- bad updates in strikeWindow before the server sends Correct
		strikeWindow = 2,
		staleAfter = 1.5, -- no updates for this long: the server coasts the plane straight on
		staleBot = 8, -- no updates for this long: a bot takes the seat
		smoothCorrect = 0.2, -- seconds to blend small corrections
	},
}
