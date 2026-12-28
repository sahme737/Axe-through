--!strict
-- Match rules, scoring, rooms, train, room events, seats and bots. Maths: docs/DESIGN.md sections 1, 6, 7, 8, 9.

export type BotTier = {
	id: string,
	aimError: number, -- degrees of slow wander around the lead point
	reaction: number, -- seconds before reacting to a new target or threat
	turn: number, -- share of the plane's turn it uses
	burst: number, -- seconds of fire
	pause: number, -- seconds between bursts
	fireAngle: number, -- opens fire inside this many degrees
	range: number, -- opens fire inside this many studs
	damageToPlayers: number, -- multiplier on hits against people; bots hurt bots at full
	rollChance: number, -- chance to roll away a rocket
	useSpecial: number, -- chance per second to use a special when it makes sense
	boost: number, -- chance per decision to boost when useful
}

local Bots: { [string]: BotTier } = {
	-- Someone's first match: flies nicely, misses a lot, always beatable.
	rookie = {
		id = "rookie",
		aimError = 6,
		reaction = 0.8,
		turn = 0.7,
		burst = 0.7,
		pause = 1.4,
		fireAngle = 7,
		range = 110,
		damageToPlayers = 0.5,
		rollChance = 0.1,
		useSpecial = 0.08,
		boost = 0.15,
	},
	-- Fair company for most players.
	regular = {
		id = "regular",
		aimError = 3.8,
		reaction = 0.5,
		turn = 0.86,
		burst = 1,
		pause = 0.9,
		fireAngle = 6,
		range = 140,
		damageToPlayers = 0.75,
		rollChance = 0.35,
		useSpecial = 0.2,
		boost = 0.35,
	},
	-- Keeps good players honest.
	sharp = {
		id = "sharp",
		aimError = 2.2,
		reaction = 0.3,
		turn = 0.97,
		burst = 1.3,
		pause = 0.55,
		fireAngle = 5,
		range = 165,
		damageToPlayers = 0.9,
		rollChance = 0.65,
		useSpecial = 0.35,
		boost = 0.6,
	},
}

return {
	Seats = 12, -- odd = Red, even = Blue
	TeamSize = 6,

	Phases = {
		warmup = 12, -- free flying, nothing scores; long enough to load, short enough not to wait
		playing = 240,
		finale = 60, -- playing + finale = five minutes
		results = 18, -- three result pages of 5 s and a breath
		firstMatchWarmup = 6, -- when only one human is on the server
	},

	Score = {
		perRoomSecond = 1, -- three rooms: 3 points a second in total to fight for
		finaleScale = 2, -- rooms only
		capture = 10, -- team points when a room turns your colour
		down = 2, -- team points per shoot-down: about a seventh of the total, rooms decide
		tieBreak = { "rooms", "captures", "downs" }, -- then a draw: both teams get the winner's reward
	},

	-- Player score: the results table and MVP. Never team points.
	PlayerScore = {
		down = 100,
		assist = 50,
		pass = 50, -- each switch pass that moved the room
		capture = 100, -- the pass that finished it, on top of `pass`
		guardDown = 50, -- on top of `down`, when the enemy was within Capture.guardRange of a switch
		prize = 75, -- took the firework from the train
		drop = 10,
	},
	-- Highest player score of either team; ties: more captures, more downs, fewer deaths. Bots only if no human scored.
	MvpBotsAllowed = false,

	-- Light switch rule: first pass turns the enemy's light off (neutral), second turns yours on.
	Capture = {
		step = 1, -- progress per pass; -1 is full Red, +1 full Blue
		contestedStep = 0.5, -- while planes of both teams are within guardRange: twice as many passes
		guardRange = 45, -- studs from the ring centre: a circling defender of any type stays inside it
		passCooldown = 1.5, -- seconds per plane; flying back through takes 6 to 11 s anyway
		ringForgive = 3, -- studs added to Layout switch radius, so a wingtip brush counts
		ringRadius = 14, -- what Layout switches should use: three wingspans across
		driftDelay = 10, -- seconds without a pass before half-done progress starts sliding back
		driftRate = 0.1, -- per second, towards the owner's full colour; a neutral room slides to 0
		protectedCanCapture = false,
	},

	-- Rooms at the start: homes are lit, the hallway is dark. Layout.Rooms[].home must agree.
	Homes = { red = "Kitchen", blue = "Living" },
	SwapHomesEachMatch = true, -- both teams get both sides

	Respawn = {
		time = 3,
		finaleTime = 3, -- same at the end: no surprise rule
		protection = 2.5, -- seconds; ends early when you fire. 160 studs: clear of the shelf
		protectionNoRooms = 3.5, -- when your team holds nothing you launch from home anyway
		launchSpeed = 1.2, -- x cruise, so nobody hangs off the shelf
		enemyClear = 80, -- prefer a shelf with no enemy this close; else the shelf furthest from any enemy
	},

	-- Help for the team that is behind. Shown to both teams as "Underdog". Checked every second.
	Comeback = {
		gap = 120, -- points behind to start. Simulated: 90 made strong and weak teams win equally often, 120 keeps skill ahead
		clearGap = 75, -- points behind to stop, so it does not flicker
		step = 2, -- progress per pass is x this: one clean pass flips a room
		respawn = 2.2, -- seconds
	},

	Train = {
		runs = { 70, 185 }, -- seconds of play: mid-game and just before the finale
		warning = 8, -- "coming" call
		speed = 46, -- slower than every plane
		prizeRadius = 11, -- from the prize on the last coach, plus the plane's radius
		prizeHeight = 6, -- the box floats above the roof
		lostOnDown = true, -- shot down with the firework: it is gone
		fireworkHold = 40, -- seconds before it fires itself; no hoarding for the last second
	},

	-- Every room event is a pure function of seconds since play began, so late joiners agree.
	-- on when (t - first) % every < length, for t >= first. `warning` seconds of cue before each.
	RoomEvents = {
		steam = { room = "Kitchen", first = 25, every = 45, length = 12, warning = 3, radius = 24, height = 100, lift = 42 }, -- lift studs/s: floor to shelf height in 2 s
		fan = { room = "Living", first = 40, every = 60, length = 16, warning = 3, radius = 75, height = 70, swirl = 26, down = 10, bladeRadius = 32, bladeHeight = 5, bladeDamage = 15 }, -- under 1/2 cruise: bends the path, never traps
		door = { room = "Hallway", first = 55, every = 50, length = 10, warning = 3, gust = 34 }, -- +/- half of cruise along the hall: ride it or fight it
	},

	Streaks = {
		{ count = 3, text = "Hat trick", parts = 4 },
		{ count = 5, text = "High flyer", parts = 8 },
		{ count = 8, text = "House ace", parts = 15 },
	},
	StreakEnder = { from = 3, parts = 4, score = 50 }, -- for shooting down someone on a streak

	Seating = {
		partySameTeam = true, -- friends first, balance second
		maxHumanGap = 1, -- humans per team differ by at most this unless a party prevents it
		swapAtResults = true, -- rebalance only between matches
		idleTime = 40, -- seconds without input: back to the home screen, bot takes over
		lateJoinShare = 60, -- seconds played needed for win and finish rewards
	},

	BotTiers = Bots,
	BotTeams = {
		-- By the mean level of humans in the match. Each entry fills bot seats in order, repeating.
		{ maxLevel = 2, mix = { "rookie", "rookie", "regular" } },
		{ maxLevel = 8, mix = { "regular", "rookie", "regular" } },
		{ maxLevel = 20, mix = { "regular", "sharp", "regular" } },
		{ maxLevel = 999, mix = { "sharp", "regular", "sharp" } },
	},
	BotFirstMatch = "rookie", -- all enemy bots, for a human's first match when they are the only human
	BotRules = {
		think = 0.25, -- seconds between decisions, spread over frames
		attackersPerHuman = 2, -- bots allowed to chase the same person at once
		capturers = 2, -- per team, bots heading for a switch
		defenders = 1,
		sightRange = 220,
		keepTarget = 5, -- seconds before switching without a reason
		glueBelow = 0.4, -- share of health where it looks for glue
		wantPrize = 1, -- bots per team that go for the train
		avoidAhead = 0.8, -- seconds of wall look-ahead
		leaveHumanCaptures = 3, -- seconds a bot holds off a switch a human teammate is lining up for
	},
	BotPlanes = { "sprout", "dart", "bumble", "loop", "comet", "mallard" }, -- cycled, so players meet every kit
	-- Shown with a small robot icon: we never pretend a bot is a person.
	BotNames = {
		"Biscuit",
		"Captain Crumb",
		"Pickles",
		"Waffles",
		"Sprocket",
		"Marmalade",
		"Noodle",
		"Buttons",
		"Professor Fluff",
		"Teaspoon",
		"Jellybean",
		"Doodle",
		"Rusty",
		"Pancake",
		"Wobbles",
		"Mittens",
		"Turnip",
		"Zip",
		"Cork",
		"Domino",
		"Peanut",
		"Skittle",
		"Crumpet",
		"Tumble",
	},
}
