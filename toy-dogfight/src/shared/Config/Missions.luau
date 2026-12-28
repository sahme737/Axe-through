--!strict
-- "Smash their base!": bases, toy guards, smashables, batteries and POWER, team jobs, bots, controls, goals.
-- Rules and maths: docs/MISSIONS.md, which wins over DESIGN.md and POLISH.md. Positions: Layout (docs/MISSIONS.md section 8).
-- Shares (0..1) are shares of ONE base's full health. Health itself differs per match (Base.seat), and players only ever see the bar.
local Types = require(script.Parent.Parent.Types)

export type ToyDef = {
	health: number,
	scale: number, -- of its ToyModel
	radius: number, -- to hit it: kinder than the model
	speed: number,
	back: number,
	batteries: number,
	guard: boolean,
	range: number,
	every: number,
}
export type JobDef = {
	shape: "attack" | "carry" | "race", -- attack: Owner's thing, the others stop it. carry and race: both teams want the same
	length: number, -- seconds at most
	share: number, -- of a base's full health, moved by winning
	health: number?, -- share of a base's full health the thing itself has
	repairs: boolean?, -- mends your base instead of hurting theirs
	ours: string, -- what the owner reads; both teams, when `theirs` is missing. At most six words
	theirs: string?,
	won: string, -- the winners read
	lost: string,
}
export type GoalRow = { id: string, text: string, event: string, target: number, reward: number, level: number }
export type MedalRow = { id: string, text: string, event: string, target: number, reward: number }

local Toys: { [string]: ToyDef } = {
	-- 12 pellets = 1.5 s of hits. Slower than a walking pace: lining it up is the first thing a newcomer can do.
	tank = { health = 84, scale = 1.3, radius = 7, speed = 8, back = 25, batteries = 3, guard = true, range = 90, every = 2.4 },
	-- 16 pellets = 2 s: one good pass
	gun = { health = 112, scale = 1.3, radius = 6, speed = 0, back = 30, batteries = 3, guard = true, range = 110, every = 1.6 },
	-- 40 pellets = 5 s: two or three planes, and both teams want it. Unarmed, belongs to nobody
	blimp = { health = 280, scale = 1, radius = 13, speed = 10, back = 45, batteries = 6, guard = false, range = 0, every = 0 },
}

local Jobs: { [string]: JobDef } = {
	bomber = {
		shape = "attack",
		length = 32, -- 2 s to wind up, 30 s of flight
		share = 0.08,
		health = 0.05,
		ours = "Guard our bomber!",
		theirs = "Pop their bomber!",
		won = "BOMBER GOT THROUGH!",
		lost = "BOMBER POPPED!",
	},
	plan = {
		shape = "carry",
		length = 45,
		share = 0.08,
		ours = "Steal their plan! Fly it home!",
		won = "WE GOT THE PLAN!",
		lost = "THEY GOT OUR PLAN!",
	},
	jar = {
		shape = "carry",
		length = 45,
		share = 0.08,
		health = 0.03,
		repairs = true, -- the pilot mends your base
		ours = "Smash the jar! Save the pilot!",
		won = "PILOT SAVED!",
		lost = "THEY SAVED THE PILOT!",
	},
	boats = {
		shape = "race",
		length = 35,
		share = 0.08,
		ours = "Pop the most boats!",
		won = "SPLASH! THEIR BASE IS SOAKED!",
		lost = "SPLASH! WE GOT SOAKED!",
	},
	toaster = {
		shape = "attack",
		length = 42, -- toast at 7, 12 ... 42 s: eight slices
		share = 0.08, -- all eight; each slice lands its own eighth
		health = 0.05,
		ours = "Guard our toaster!",
		theirs = "Stop their toaster!",
		won = "TOAST ATTACK!",
		lost = "TOASTER STOPPED!",
	},
	train = {
		shape = "carry",
		length = 50,
		share = 0.08,
		ours = "Catch the train! Grab the firework!",
		won = "KABOOM!",
		lost = "THEIR FIREWORK HIT US!",
	},
}

local Daily: { [string]: { GoalRow } } = {
	easy = { -- one or two matches
		{ id = "e_match", text = "Finish %d matches", event = "match", target = 2, reward = 40, level = 1 },
		{ id = "e_battery", text = "Collect %d batteries", event = "battery", target = 80, reward = 40, level = 1 },
		{ id = "e_smash", text = "Smash %d household things", event = "smash", target = 25, reward = 40, level = 1 },
		{ id = "e_toy", text = "Pop %d enemy toys", event = "toy", target = 5, reward = 40, level = 1 },
	},
	medium = { -- two or three
		{ id = "m_shot", text = "Shoot down %d planes", event = "down", target = 25, reward = 60, level = 1 },
		{ id = "m_base", text = "Knock %d%% off their base", event = "basePercent", target = 20, reward = 60, level = 1 },
		{ id = "m_job", text = "Win %d team jobs", event = "jobWin", target = 5, reward = 60, level = 1 },
		{ id = "m_help", text = "Help shoot down %d planes", event = "assist", target = 12, reward = 60, level = 1 },
		{ id = "m_special", text = "Land %d special hits", event = "special", target = 12, reward = 60, level = 2 },
	},
	hard = { -- three or four, or one very good one
		{ id = "h_win", text = "Win %d matches", event = "win", target = 2, reward = 90, level = 1 },
		{ id = "h_power", text = "Reach POWER 5, %d times", event = "power5", target = 2, reward = 90, level = 1 },
		{ id = "h_guard", text = "Shoot down %d planes near your base", event = "guardDown", target = 8, reward = 90, level = 3 },
		{ id = "h_streak", text = "Get a hat trick %d times", event = "streak3", target = 4, reward = 90, level = 4 },
		{ id = "h_dodge", text = "Roll away from %d rockets", event = "dodge", target = 4, reward = 90, level = 5 },
	},
}

local Weekly: { [string]: { GoalRow } } = {
	play = {
		{ id = "w_match", text = "Finish %d matches this week", event = "match", target = 12, reward = 200, level = 1 },
		{ id = "w_points", text = "Score %d points this week", event = "score", target = 25000, reward = 200, level = 1 },
	},
	team = {
		{ id = "w_job", text = "Win %d team jobs this week", event = "jobWin", target = 22, reward = 250, level = 1 },
		{ id = "w_win", text = "Win %d matches this week", event = "win", target = 8, reward = 250, level = 1 },
	},
	skill = {
		{ id = "w_shot", text = "Shoot down %d planes this week", event = "down", target = 150, reward = 300, level = 1 },
		{ id = "w_smash", text = "Smash %d household things this week", event = "smash", target = 180, reward = 300, level = 1 },
	},
	friends = {
		{ id = "w_friends", text = "Finish %d matches with a friend", event = "friendMatch", target = 5, reward = 250, level = 1 },
	},
}

-- These replace firstCapture, capture50 and capture500; the other medals stay
local Medals: { MedalRow } = {
	{ id = "firstJob", text = "Win your first team job", event = "jobWin", target = 1, reward = 10 },
	{ id = "firstKo", text = "Smash a whole base", event = "ko", target = 1, reward = 20 },
	{ id = "job50", text = "Win 50 team jobs", event = "jobWin", target = 50, reward = 150 },
	{ id = "smash1000", text = "Smash 1,000 household things", event = "smash", target = 1000, reward = 500 },
	{ id = "toy500", text = "Pop 500 enemy toys", event = "toy", target = 500, reward = 1000 },
}

-- The toys' only weapon. Same shape as Combat.Weapons, so Weapons flies it like a pellet; `by` is 0.
local Cork: Types.WeaponDef = {
	id = "cork",
	name = "Cork",
	kind = "gun",
	damage = 5, -- 20 corks for a Sprout, and never the last one (Guards.least)
	speed = 70, -- 1.4 s over 100 studs: a plane crossing at 40 has moved 56 studs
	life = 1.6, -- 112 studs
	radius = 2,
	rate = 1, -- the toy's own `every` decides
	ammo = 0,
	count = 1,
	spread = 1.5,
	splash = 0,
	gravity = 0,
	homing = 0,
	arm = 0,
}

return {
	Goal = "Smash their base!", -- the only line that explains the game

	-- Replaces Config.Match.Phases.playing/finale/endBeat and .Homes
	Match = {
		playing = 210,
		finale = 60, -- 4:30 in all; about half end sooner
		endBeat = 3, -- time ran out
		koBeat = 5, -- a base fell: time for the joke
		homes = { { "Kitchen", "Living" } }, -- sides swap every match; nobody lives in the Hallway
	},

	Base = {
		-- Full health = the sum over all 12 seats when play starts, the same for both bases. Never changes during a match.
		seat = { person = 2400, rookie = 130, regular = 750, sharp = 1700 } :: { [string]: number },
		-- This server's next match uses health x tune. After each match: down to `min`, up to `max`.
		tune = { earlyKo = 195, up = 1.2, leftOver = 0.35, down = 0.85, min = 0.5, max = 2 }, -- KO before earlyKo seconds: x up. Weakest base still above leftOver at time up: x down
		withoutJobs = 0.85, -- x health while Jobs is not built yet (docs/MISSIONS.md, stage 1)
		gun = 1, -- pellets, bands: x their damage
		special = 2, -- rockets, marbles: a missile must feel like the big one
		downShare = 0.0055, -- every plane of theirs that goes down costs their base this ("a new plane")...
		downPerPerson = 0.00025, -- ...minus this for each person in the match, down to
		downLeast = 0.0025,
		toyShare = 0.005, -- every guard toy of theirs that pops
		finaleScale = 2, -- direct hits in the last minute; jobs, planes and toys stay as they are
		scale = 0.65, -- of ToyModel "base": 33 studs wide, fits between the rails on the table
		stages = { 0.75, 0.5, 0.25 }, -- ToyModel.stage 1, 2, 3; the last one is called out: "BASE IS BREAKING!"
		underFire = 5, -- seconds after a hit on it that its team relaunches at home
		guardRange = 120, -- studs from the base: a shoot-down in here is a guard
	},
	-- The way back: cushions pop up round the base of a team this far behind
	Pillows = { on = 0.2, off = 0.1, scale = 0.5 }, -- x direct hits. Jobs, planes and toys count in full
	TieBreak = { "downs", "toys" }, -- after equal bases to a tenth of a percent; then a draw, both teams get the win reward

	Toys = Toys,
	Guards = {
		least = 0.3, -- corks never take a plane below this share of its health
		newcomer = 0.5, -- x cork damage for people below Newcomer.level
		atOnce = 2, -- toys shooting at one plane
		quiet = 12, -- seconds of play before any toy fires
		turn = 60, -- degrees a second a gun follows: you see it coming
	},
	Cork = Cork,

	Smash = {
		health = 21, -- three pellets
		radius = 7,
		back = 30, -- seconds
		clear = 30, -- and not with a plane this near
		batteries = 1,
		ram = true, -- flying into one smashes it and costs nothing: the easiest joke in the game
		spree = { count = 5, time = 12 }, -- the HOUSE WRECKER moment
	},

	-- "Batteries", never "bolts": bolts sound like Parts, the money
	Batteries = {
		perPower = 10,
		maxPower = 5, -- so 40 fill it
		wreck = 2, -- + the victim's POWER: a strong pilot is worth hunting
		lose = 5, -- when shot down: at most this many, only from the bar you are filling. A POWER step is never lost
		botShare = 0.5, -- of every bundle, rounded up by turns
		botMax = 3, -- highest POWER of a robot
		firstMatch = 5, -- a person's very first match starts with a half-full bar
		radius = 16, -- plus the plane's radius: the line you shot along goes through it
		pop = 14, -- studs it jumps up from what broke
		floor = 18, -- lowest it hangs
		life = 14,
		ownerDelay = 1, -- seconds before the downed plane's own team can take it
		maxInWorld = 40, -- the oldest goes first
	},
	-- Index = POWER. Speed, turning and health never change: the plane you learned stays the plane you fly
	Power = {
		plane = { 1, 1.1, 1.2, 1.3, 1.4 }, -- x gun damage to planes: a Sprout takes 15, 13, 12, 11, 11 hits
		things = { 1, 1.25, 1.5, 1.75, 2 }, -- x all damage to bases, toys, job things and smashables
		missiles = { 1, 1, 2, 2, 3 }, -- Combat.Missiles.ammo
		look = { "plain", "fat pop-guns, cotton-reel pods", "brass nose ring", "twin kazoo boosters", "big wind-up key, turning" },
	},

	Jobs = Jobs,
	JobRules = {
		at = { 40, 95, 150, 205 }, -- seconds of play: one every 55 s, the last over by 255
		warning = 3, -- the name and the marker come first
		order = { "bomber", "plan", "jar", "boats", "toaster", "train" }, -- a shuffled bag: none twice until all have been
		first = "bomber", -- the first job in a newcomer's first match, and it is theirs: follow the big slow friend
		batteries = 4, -- to everybody on the winning team
		repairBelow = 0.92, -- `jar` waits until both bases are below this
		carryRadius = 12, -- plus the plane's radius, to take the plan or the pilot
		homeRange = 30, -- studs from your base's box: delivered
		carrierBoost = false, -- a carrier cannot boost: chasers catch up at 18 studs/s
		dropTime = 8, -- seconds it hangs where the carrier fell; then the plan goes back, the pilot returns to the middle
		bomberTime = 30, -- seconds from room to room, both ways the same
		wind = 2, -- seconds before the bomber moves
		boats = 7, -- six round a rubber duck
		boatsToWin = 4,
		boatHealth = 0.002, -- share of base health, and at least
		boatLeast = 28,
		boatSpeed = 6, -- studs/s round the pool
		boatRadius = 6,
		firstToast = 7, -- seconds
		toastEvery = 5,
		slices = 8,
		toastFlight = 3, -- seconds in the air
		fireworkRange = 48, -- studs from their base's box: the train job is won
	},

	Launch = {
		front = "Hallway", -- relaunch here on your own half, 5 to 6 s from their base; home at the start and while your base is under fire
	},

	Newcomer = {
		level = 3, -- below this pilot level
		peace = 45, -- seconds of play in which robots leave them alone unless they shoot first
		chasers = 1, -- robots after them, ever
		noMissiles = true, -- robots do not lock missiles on somebody without a ROLL button
	},

	Bots = {
		peace = 20, -- seconds of play in which robots only go for toys, bases and smashables
		roles = { "base", "base", "toys", "job", "job", "fight" }, -- per team, nearest first; people fill none. No job on: "job" = "fight"
		guards = 1, -- of them turn back while their own base is under fire
		baseTime = 20, -- seconds on one role before they may change
		rammable = 0.2, -- chance to fly through a smashable on the way
	},

	Controls = {
		rollLevel = 3, -- the ROLL button appears at this pilot level, with its hint. Q, E and the bumpers always work
		autoFire = { touch = true, mouse = false, gamepad = false } :: { [string]: boolean }, -- default of the AutoFire setting
		autoFireRange = 170, -- studs, only at what is LOCKED and in sight
		autoFireCone = 20, -- degrees from the nose to its lead point
		-- LOCK takes the lowest: studs + 2.5 x degrees + this
		lockRank = { job = -30, plane = 0, toy = 60, base = 120 } :: { [string]: number },
		lockLetGo = { job = 0, toy = 25, base = 50 } :: { [string]: number }, -- studs: nearer than this it lets go, so nobody is steered into a wall
	},

	-- First flight. Ends when done, or after `time`. Then one hint each, the first time it matters
	Tutorial = {
		{ id = "steer", time = 6, text = "Drag to steer" },
		{ id = "fire", time = 10, text = "Hold FIRE!" }, -- points at the nearest smashable ahead; done at the first thing that breaks
		{ id = "base", time = 20, text = "Smash their base!" }, -- arrow; done at the first hit on it
	},
	Hints = {
		lock = "Tap LOCK!", -- first plane in lock range after `base`
		missile = "Tap MISSILE!", -- first lock with a missile aboard
		boost = "Hold BOOST!", -- first launch from the Hallway
		battery = "Grab batteries!", -- first bundle in view
		roll = "Tap ROLL to dodge!", -- when the button appears
	},

	-- Player score (table, MVP, mastery). Never decides who wins
	Score = { down = 100, assist = 50, guardDown = 50, toy = 40, smash = 10, basePercent = 20, jobHelp = 100, jobWin = 50, ko = 200 },
	-- jobHelp: did something for the job that was won (hit, carried, popped, or flew within 80 studs of it for 5 s); jobWin: everybody on the team
	JobHelp = { range = 80, time = 5 },
	-- An average match: 45 for playing + 14 downs 28 + 6 assists 12 + 3 toys 6 + 8% base 8 + 2 jobs 12 + moments 6 = 117
	Parts = {
		finish = 30,
		win = 30,
		down = 2,
		assist = 2,
		toy = 2,
		smash = 0,
		basePercent = 1,
		jobWin = 6,
		ko = 6,
		mvp = 15,
		actionCap = 160,
	},
	-- The same match: 219
	Xp = {
		finish = 70,
		win = 40,
		down = 5,
		assist = 3,
		toy = 3,
		smash = 0,
		basePercent = 1,
		jobWin = 12,
		ko = 12,
		mvp = 25,
		actionCap = 500,
	},
	MasteryDivide = 150, -- was 100: matches score more now

	-- New callouts for Config.Match.Moments. `last` becomes "won a job or finished a base in the last 10 s"
	Moments = {
		wrecker = { parts = 2, score = 50, rank = 6, text = "HOUSE WRECKER" },
		ko = { parts = 0, score = 0, rank = 10, text = "BASE SMASHED" }, -- paid as `ko`
		saved = { parts = 0, score = 50, rank = 6, text = "JUST IN TIME" }, -- shot their carrier down within 60 studs of their base
	},

	Daily = Daily,
	Weekly = Weekly,
	Medals = Medals,
}
