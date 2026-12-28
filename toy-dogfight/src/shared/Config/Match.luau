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
		damageToPlayers = 0.4,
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

-- The changing house: shape and strength are always the same, only the times differ from match to match.
-- on when (t - first) % every < length, for t >= first. `warning` seconds of cue before each.
type Times = { first: number, every: number, length: number }
local function timetable(steam: Times, fan: Times, door: Times)
	return {
		steam = { room = "Kitchen", first = steam.first, every = steam.every, length = steam.length, warning = 3, radius = 24, height = 100, lift = 30 }, -- lift studs/s: floor to shelf height in 3 s
		fan = { room = "Living", first = fan.first, every = fan.every, length = fan.length, warning = 3, radius = 75, height = 70, swirl = 16, down = 6, bladeRadius = 32, bladeHeight = 5, bladeDamage = 15 }, -- under 1/2 cruise: bends the path, never traps
		door = { room = "Hallway", first = door.first, every = door.every, length = door.length, warning = 3, gust = 20 }, -- +/- half of cruise along the hall: ride it or fight it
	}
end

return {
	Seats = 12, -- odd = Red, even = Blue
	TeamSize = 6,

	Phases = {
		warmup = 12, -- free flying, nothing scores; long enough to load, short enough not to wait
		playing = 240,
		finale = 60, -- playing + finale = five minutes
		endBeat = 3, -- first part of results: the winner's colours, before any card
		results = 21, -- endBeat, then three result pages of 5 s and a breath
		again = 3, -- everybody pressed FLY AGAIN: seconds until the next match
		firstMatchWarmup = 6, -- before somebody's very first match, when they are the only person
		benchWarmup = 25, -- warmup lasts up to this long while somebody seated is at the workbench
		benchClosed = 3, -- and at least this long after the last one is done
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
	-- Highest player score of either team; ties: more captures, more downs, fewer deaths. A person comes before
	-- any bot from `MvpLeast` points up (about two rooms); below that the highest score wins, bot or not.
	MvpBotsAllowed = false,
	MvpLeast = 300,

	-- Light switch rule: first pass turns the enemy's light off (neutral), second turns yours on.
	Capture = {
		step = 1, -- progress per pass; -1 is full Red, +1 full Blue
		lock = 12, -- seconds a freshly captured room cannot be passed by the other team: every capture is worth something
		fireworkLock = 20, -- the same after the big firework took it
		guardRange = 45, -- studs from the ring centre: shoot-downs in here are guards, and both teams in here make it contested
		passCooldown = 1.5, -- seconds per plane; flying back through takes 6 to 11 s anyway
		ringForgive = 5, -- studs added to Layout switch radius, so a near miss counts
		ringRadius = 17, -- what Layout switches should use: four wingspans across
		driftDelay = 15, -- seconds without a pass before half-done progress starts sliding back
		driftRate = 0.1, -- per second, towards the owner's full colour; a neutral room slides to 0
		protectedCanCapture = true, -- a pass that did nothing felt like a bug; it ends the protection instead
	},

	-- Home rooms, Red's and Blue's. These three take turns, then again with the sides swapped. The Hallway joins the other two, and
	-- as a home it won 3 matches in 4: whoever faces it starts with the third room lit too. Otherwise the third is dark.
	Homes = { { "Kitchen", "Living" }, { "Hallway", "Living" }, { "Kitchen", "Hallway" } },

	Respawn = {
		time = 3,
		finaleTime = 3, -- same at the end: no surprise rule
		protection = 3.5, -- seconds; ends early when you fire. 140 studs: clear of the shelf
		protectionNoRooms = 4.5, -- when your team holds nothing you launch from home anyway
		wingTime = 3, -- a friend or squad mate who launched this recently: take the shelf next to theirs
		launchSpeed = 1.2, -- x cruise, so nobody hangs off the shelf
		enemyClear = 80, -- prefer a shelf with no enemy this close; else the shelf furthest from any enemy
	},

	-- Help for the team that is behind. Shown to both teams as "Underdog". Checked every second. Rooms change hands as slowly for
	-- them as for anyone; what they hold and take is worth more.
	Comeback = {
		gap = 120, -- points behind to start. Simulated: 90 made strong and weak teams win equally often, 120 keeps skill ahead
		clearGap = 75, -- points behind to stop, so it does not flicker
		step = 1, -- progress per pass is x this. 2 let one pass flip a room and made leads worthless
		roomScale = 2, -- their rooms' points a second are x this
		captureScale = 2, -- and the team points of their captures
		respawn = 2.2, -- seconds
	},

	Train = {
		runs = { 70, 236 }, -- seconds of play: the second opens in the last minute
		openAfter = 13, -- the prize rides under a glass dome until then, so it is a race and not luck
		warning = 8, -- "coming" call
		speed = 30, -- slower than every plane
		prizeRadius = 11, -- from the prize on the last coach, plus the plane's radius
		prizeHeight = 6, -- the box floats above the roof
		lostOnDown = true, -- shot down with the firework: it is gone
		fireworkHold = 40, -- seconds before it fires itself; no hoarding for the last second
	},

	-- Every room event is a pure function of seconds since play began, so late joiners agree. One of these a match
	-- (`MatchState.Timetable`); read them with RoomRules.events(timetable).
	RoomEvents = {
		timetable({ first = 25, every = 45, length = 12 }, { first = 40, every = 60, length = 16 }, { first = 55, every = 50, length = 10 }),
		timetable({ first = 50, every = 70, length = 18 }, { first = 20, every = 50, length = 12 }, { first = 35, every = 60, length = 14 }), -- long steam, early fan
		timetable({ first = 15, every = 55, length = 12 }, { first = 65, every = 75, length = 20 }, { first = 30, every = 40, length = 8 }), -- short gusts, long fan
	},

	-- One big change at 2:00, a different one every match
	Surprises = {
		at = 120, -- seconds of play: after the first train, well before the second
		warning = 5, -- clients count it in
		order = { "blackout", "golden", "rockets" },
		blackout = { length = 20, botSight = 110 }, -- robots see no further than a person in the dark
		golden = { length = 30, scale = 3 }, -- one room's points a second x this
		rockets = { length = 20, respawn = 6 }, -- every launch and every pickup spot; spots come back this fast
	},

	-- Skill callouts. The only table of what they need and pay. `rank`: which one is the moment of the match.
	Moments = {
		double = { count = 2, parts = 2, score = 0, rank = 5 },
		triple = { count = 3, parts = 4, score = 0, rank = 8 },
		storm = { count = 4, parts = 8, score = 0, rank = 9 }, -- 4 and more
		payback = { parts = 2, score = 50, rank = 4 },
		ender = { parts = 0, score = 0, rank = 4 }, -- paid by StreakEnder
		slipped = { parts = 0, score = 25, rank = 1 },
		thread = { parts = 0, score = 25, rank = 6 },
		last = { parts = 0, score = 50, rank = 7 },
		wingmates = { parts = 2, score = 0, rank = 3 }, -- each
	} :: { [string]: { count: number?, parts: number, score: number, rank: number } },
	MomentRules = {
		chain = 9, -- seconds from one down to the next
		payback = 60, -- seconds
		thread = 0.2, -- share of health
		last = 10, -- seconds before the end
		personBonus = 1.5, -- rank: a person's moment beats a robot's of about the same worth
	},

	-- Quiet help for a person having a bad time. Never announced, never touches what people do to each other.
	Mercy = {
		downs = 3, -- times down since their own last shoot-down or capture
		damage = 0.6, -- x what robots do to them
		chasers = 1, -- robots after them at once
		special = "rocket", -- waiting on their next launch
	},

	-- Results titles: true or not given. Yours when you are the best of your team at it; the first that fits, in this order.
	Titles = {
		{ stat = "kills", text = "Ace", least = 4 },
		{ stat = "captures", text = "Switch master", least = 2 },
		{ stat = "guards", text = "Door guard", least = 2 },
		{ stat = "assists", text = "Best helper", least = 2 },
		{ stat = "dodges", text = "Rocket dodger", least = 1 },
		{ stat = "drops", text = "Parts collector", least = 3 },
		{ stat = "safe", text = "Hard to hit", least = -3 }, -- minus the times down; only after a full match
	},
	TitleFallback = "Good flying",

	-- Stunt lines (Layout.Secrets)
	Secrets = {
		gateTime = 11, -- seconds from one gate to the next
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
		{ maxLevel = 3, mix = { "rookie" } },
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
		wantPrize = 2, -- bots per team that go for the train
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
