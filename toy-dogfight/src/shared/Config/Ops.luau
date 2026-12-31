--!strict
-- The three operations as data: services/Ops runs them step by step. Rules and maths: docs/OPS.md 6, 8 and 9.
-- Distances in studs, times in seconds, `PerLevel` = { Easy, Hard, Legend }. Places are the keys of `Op` in Shared/Maps/<map>.luau.
-- Words: a sentence for the player has at most 6, a line of General Rook at most 8. Rook is calm, cold and sure: threats, orders, respect; docs/SCRIPT.md.

export type PerLevel = { number }

export type Line = { text: string, mood: string } -- mood "proud" | "cross" | "shocked" | "scared" | "relieved"

-- Every attack is announced: `warn` seconds of a mark on the spot or the mouth before it does anything
export type Attack = {
	id: string,
	kind: string, -- "aimed" flies at where the person will be | "ring" flat, all round | "bite" at whoever is within `range` of the head | "stomp" a ring on the floor, `radius` wide and `high` high | "sweep" the tail: everybody within `range` who is behind or beside him, from `low` to `high` above the floor
	every: number, -- seconds from one to the next, all persons together
	warn: number,
	damage: number, -- each piece that hits, on a 100-health plane; x Levels.damage
	speed: number, -- 0 = at once
	radius: number,
	count: number,
	range: number,
	high: number?,
	low: number?,
}

export type Target = {
	id: string,
	at: string?, -- key of `Op`: one target per point, in order...
	part: string?, -- ...or the parts with this name (Cannon1, Cannon2...) of the boss model
	model: string?, -- Op.models name without its number: what breaks
	count: number,
	health: number, -- each, on Easy for one person; x Levels.health x People.health
	radius: number,
	easy: { health: number, radius: number }?, -- instead, on Easy: it stays as big as it is drawn, but is hit more easily
	after: string?, -- cannot be hurt until all targets of this id are down
	speed: number?, -- sails its loop, studs/s
	shoots: Attack?,
	drops: string?, -- "key" | "pilot" | "batteries": what appears there
}

export type Carry = {
	id: string, -- "key" | "pilot" | "egg": what to draw
	from: string, -- key of `Op`
	to: string,
	range: number, -- brought: within this of `to`
	many: boolean, -- true: one plane may carry them all, on a string behind it
	wanted: boolean, -- true: enemy planes go for whoever carries it
}

-- Enemy planes that appear at `at` seconds of the step. Never more alive than Levels.enemies, and Rules.baits harmless ones on top
export type Wave = {
	at: number,
	count: PerLevel,
	plane: string,
	role: string, -- "bait" crosses in front, does not shoot | "hunt" goes for people | "carrier" goes for who carries, else hunts
	tier: { string }, -- Config.Match.BotTiers, per level
	phase: number?, -- set: `at` counts from the start of this phase of the boss
	hold: boolean?, -- true: from the start of Step.hold
}

-- What a phase is about opens and shuts by turns, open first. Shut: the boss attacks and takes Rules.shutTakes of every hit, and every hit of a person
-- opens it Rules.crack sooner. Open: no attacks, shoot!
export type Rhythm = {
	shut: number, -- seconds
	open: number,
	most: number, -- share of the phase's health it can lose in one opening; then a chunk flies off, with batteries, and it snaps shut
}

-- After what was carried has arrived: guard it. A bar fills up in `time`, and nobody can fail
export type Hold = {
	at: string, -- key of `Op`, for the arrow
	name: string, -- over the bar
	text: string,
	time: number,
	quicker: number, -- seconds less for every enemy plane shot down
	line: Line,
}

export type Phase = {
	id: string,
	text: string,
	targets: string, -- id of the Target of this phase
	speed: number, -- of the boss on its path
	attacks: { Attack },
	rhythm: Rhythm?,
	line: Line,
}

export type Boss = {
	name: string,
	phases: { Phase },
	chase: { time: number, rest: number }?, -- walks its loop towards whoever hit it last, for `time`; then leaves that person alone for `rest`
	low: Line, -- at Boss.lowAt of all its health
}

export type Step = {
	id: string,
	verb: string, -- the icon: "smash" | "carry" | "rescue" | "boss"
	text: string,
	count: number, -- MatchState.Op.Need: things smashed, or brought
	arrow: string, -- key of `Op` the arrow starts at; then the nearest target that is left, or `to` while you carry
	goal: number, -- seconds it should take a new player alone. Not a limit: for tests and the length check
	targets: { Target },
	early: string?, -- id of a later step whose targets are here and shooting already. Popped early counts then
	carry: Carry?,
	hold: Hold?,
	boss: Boss?,
	waves: { Wave },
	line: Line, -- as it starts
	done: Line,
	payoff: string, -- the big thing the client shows
	payoffTime: number, -- seconds; the clock stands still, nobody shoots
}

export type Operation = {
	id: string,
	name: string,
	order: number,
	map: string, -- as in Layout.use
	verb: string, -- for the poster
	pitch: string,
	needs: { op: string, level: number }?, -- won before this one opens
	time: PerLevel, -- seconds to win, payoffs not counted
	quick: PerLevel, -- the second star: seconds at most
	pay: number, -- x everything in Pay for a win or a fail
	steps: { Step },
	brief: { Line },
	win: { Line },
	fail: { Line },
}

local function line(text: string, mood: string): Line
	return { text = text, mood = mood }
end

local EASY_HUNT = { "rookie", "regular", "sharp" }

local SOAP: Attack = { id = "soap", kind = "aimed", every = 4, warn = 1, damage = 8, speed = 60, radius = 3, count = 1, range = 120 }

-- 1. MIDNIGHT -------------------------------------------------------------------------------------------------
-- Health 3 x 75 + 3 x 70 + 160 + 200 = 795; the gate gives in in one opening or two, the core in two. docs/OPS.md 9
local ToyStorm: Operation = {
	id = "toystorm",
	name = "MIDNIGHT",
	order = 1,
	map = "ToyStore",
	verb = "smash",
	pitch = "Destroy his fortress before dawn!",
	time = { 300, 330, 330 },
	quick = { 175, 215, 240 },
	pay = 1,
	steps = {
		{
			id = "lights",
			verb = "smash",
			text = "Destroy the 3 searchlights",
			count = 3,
			arrow = "lights",
			goal = 45,
			targets = {
				{
					id = "light",
					at = "lights",
					model = "Searchlight",
					count = 3,
					health = 75,
					radius = 8,
					drops = "batteries",
				},
			},
			waves = {
				{ at = 18, count = { 2, 2, 3 }, plane = "sprout", role = "bait", tier = EASY_HUNT },
				{ at = 35, count = { 0, 1, 2 }, plane = "dart", role = "hunt", tier = EASY_HUNT },
			},
			line = line("Who is inside my walls?", "cross"),
			done = line("Lights out? My gunners still see you.", "proud"),
			payoff = "sign", -- the shop sign flickers on
			payoffTime = 3,
		},
		{
			id = "key",
			verb = "carry",
			text = "Bring the key to the lock",
			count = 1,
			arrow = "key",
			goal = 40,
			targets = {},
			carry = { id = "key", from = "key", to = "lock", range = 25, many = false, wanted = true },
			hold = {
				at = "shutter",
				name = "The shutter",
				text = "Guard the shutter",
				time = 18,
				quicker = 4,
				line = line("Nobody opens that shutter. Close in!", "cross"),
			},
			waves = {
				{ at = 4, count = { 1, 2, 3 }, plane = "dart", role = "carrier", tier = EASY_HUNT },
				{ at = 25, count = { 1, 1, 2 }, plane = "sprout", role = "carrier", tier = EASY_HUNT },
				{ at = 0, count = { 2, 2, 4 }, plane = "sprout", role = "hunt", tier = EASY_HUNT, hold = true },
				{ at = 8, count = { 1, 1, 2 }, plane = "dart", role = "hunt", tier = EASY_HUNT, hold = true },
			},
			line = line("That key opens my Keep. Stop them!", "cross"),
			done = line("They're inside. Gunners, to your posts!", "cross"),
			payoff = "shutter",
			payoffTime = 4,
		},
		{
			id = "fort",
			verb = "boss",
			text = "Destroy The Keep",
			count = 5,
			arrow = "turrets",
			goal = 110,
			targets = {
				{
					id = "turret",
					at = "turrets",
					model = "FortTurret",
					count = 3,
					health = 70,
					radius = 8,
					easy = { health = 50, radius = 11 },
					shoots = {
						id = "cork",
						kind = "aimed",
						every = 3.5,
						warn = 0.9,
						damage = 8,
						speed = 70,
						radius = 3,
						count = 1,
						range = 130,
					},
					drops = "batteries",
				},
				{
					id = "gate",
					at = "gate",
					model = "FortGate",
					count = 1,
					health = 160,
					radius = 12,
					after = "turret",
				},
				{
					id = "core",
					at = "core",
					model = "FortCore",
					count = 1,
					health = 200,
					radius = 14,
					easy = { health = 150, radius = 16 },
					after = "gate",
				},
			},
			boss = {
				name = "The Keep",
				phases = {
					{
						id = "turrets",
						text = "Destroy the 3 turrets",
						targets = "turret",
						speed = 0,
						attacks = {},
						line = line("Turrets, fire! Leave nothing in the air!", "proud"),
					},
					{
						id = "gate",
						text = "Break the gate",
						targets = "gate",
						speed = 0,
						rhythm = { shut = 4, open = 9, most = 1 },
						attacks = {
							{
								id = "cork",
								kind = "aimed",
								every = 3.5,
								warn = 0.9,
								damage = 8,
								speed = 70,
								radius = 3,
								count = 3,
								range = 140,
							},
						},
						line = line("Hold that gate! Not one step back!", "cross"),
					},
					{
						id = "core",
						text = "Hit the glowing core",
						targets = "core",
						speed = 0,
						rhythm = { shut = 4, open = 9, most = 0.5 },
						attacks = {
							{
								id = "springs",
								kind = "ring",
								every = 9,
								warn = 1.4,
								damage = 10,
								speed = 40,
								radius = 3,
								count = 10,
								range = 110,
							},
							{
								id = "cork",
								kind = "aimed",
								every = 3.5,
								warn = 0.9,
								damage = 8,
								speed = 70,
								radius = 3,
								count = 3,
								range = 140,
							},
						},
						line = line("The core? You wouldn't dare.", "proud"),
					},
				},
				low = line("My walls have never fallen. Never!", "cross"),
			},
			waves = {
				{ at = 8, count = { 1, 1, 3 }, plane = "sprout", role = "hunt", tier = EASY_HUNT, phase = 1 },
				{ at = 1, count = { 1, 1, 3 }, plane = "bumble", role = "hunt", tier = EASY_HUNT, phase = 2 },
				{ at = 2, count = { 2, 2, 2 }, plane = "sprout", role = "bait", tier = EASY_HUNT, phase = 2 },
				{ at = 1, count = { 2, 2, 4 }, plane = "dart", role = "hunt", tier = EASY_HUNT, phase = 3 },
				{ at = 2, count = { 2, 2, 2 }, plane = "sprout", role = "bait", tier = EASY_HUNT, phase = 3 },
			},
			line = line("This is The Keep. Nobody breaks it.", "proud"),
			done = line("My fortress! You will answer for this!", "shocked"),
			payoff = "ballpit",
			payoffTime = 7,
		},
	},
	brief = { line("One pilot against my fortress? Come.", "proud"), line("You should have kept running, pilot.", "proud") },
	win = {
		line("You broke my Keep. I'll break you.", "cross"),
		line("Enjoy tonight. My warship is waiting.", "proud"),
	},
	fail = { line("My Keep still stands. Try again.", "proud"), line("At dawn, I finish what I started.", "proud") },
}

-- 2. DEEP WATER ----------------------------------------------------------------------------------------------
-- Health 3 x 25 + 4 x 95 + 3 x 95 + 200 + 300 = 1,240; foam opens twice on the mast, three times on the hull
local RubberDuck: Operation = {
	id = "rubberduck",
	name = "DEEP WATER",
	order = 2,
	map = "Bathroom",
	verb = "rescue",
	pitch = "Free your team. Sink his warship!",
	needs = { op = "toystorm", level = 1 },
	time = { 300, 330, 330 },
	quick = { 175, 215, 240 },
	pay = 1.1,
	steps = {
		{
			id = "pilots",
			verb = "rescue",
			text = "Bring 3 pilots to Mother Duck",
			count = 3,
			arrow = "bubbles",
			goal = 45,
			early = "boats",
			targets = {
				{ id = "bubble", at = "bubbles", count = 3, health = 25, radius = 9, drops = "pilot" },
			},
			carry = { id = "pilot", from = "bubbles", to = "duck", range = 30, many = true, wanted = true },
			hold = {
				at = "duck",
				name = "Mother Duck",
				text = "Guard Mother Duck",
				time = 15,
				quicker = 4,
				line = line("Surround that duck! Nobody gets away!", "cross"),
			},
			waves = {
				{ at = 20, count = { 1, 2, 3 }, plane = "sprout", role = "carrier", tier = EASY_HUNT },
				{ at = 45, count = { 1, 2, 2 }, plane = "dart", role = "carrier", tier = EASY_HUNT },
				{ at = 0, count = { 2, 2, 4 }, plane = "sprout", role = "hunt", tier = EASY_HUNT, hold = true },
				{ at = 8, count = { 1, 1, 2 }, plane = "mallard", role = "hunt", tier = EASY_HUNT, hold = true },
			},
			line = line("Nobody frees my prisoners. Stop them!", "cross"),
			done = line("You have your team. Not your escape.", "proud"),
			payoff = "duckhat", -- quack, hat open, three pilots wave
			payoffTime = 4,
		},
		{
			id = "boats",
			verb = "smash",
			text = "Sink the 4 gunboats",
			count = 4,
			arrow = "boats",
			goal = 45,
			targets = {
				{
					id = "boat",
					at = "boats",
					count = 4,
					health = 95,
					radius = 8,
					speed = 9,
					shoots = SOAP,
					drops = "batteries",
				},
			},
			waves = {
				{ at = 12, count = { 1, 2, 3 }, plane = "sprout", role = "bait", tier = EASY_HUNT },
				{ at = 35, count = { 1, 2, 3 }, plane = "mallard", role = "hunt", tier = EASY_HUNT },
			},
			line = line("Gunboats, surround them! No way out!", "cross"),
			done = line("Enough. I'll finish this myself.", "cross"),
			payoff = "galleon", -- the curtain opens, the ship sails out
			payoffTime = 4,
		},
		{
			id = "galleon",
			verb = "boss",
			text = "Sink The Black Tide",
			count = 5,
			arrow = "boss",
			goal = 95,
			targets = {
				{ id = "cannon", part = "Cannon", count = 3, health = 95, radius = 8, drops = "batteries" },
				{ id = "mast", part = "Mast", count = 1, health = 200, radius = 11, easy = { health = 160, radius = 13 }, after = "cannon" },
				{ id = "hull", part = "Hull", count = 1, health = 300, radius = 16, easy = { health = 230, radius = 18 }, after = "mast" },
			},
			boss = {
				name = "The Black Tide",
				phases = {
					{
						id = "cannons",
						text = "Destroy the 3 cannons",
						targets = "cannon",
						speed = 8,
						attacks = {
							{
								id = "sponge",
								kind = "aimed",
								every = 3.2,
								warn = 1,
								damage = 10,
								speed = 60,
								radius = 4,
								count = 1,
								range = 140,
							},
						},
						line = line("All cannons, fire at my command!", "proud"),
					},
					{
						id = "mast",
						text = "Knock down the mast",
						targets = "mast",
						speed = 11,
						rhythm = { shut = 4, open = 9, most = 0.5 },
						attacks = {
							{
								id = "bubbles",
								kind = "ring",
								every = 6,
								warn = 1.4,
								damage = 9,
								speed = 34,
								radius = 4,
								count = 10,
								range = 90,
							},
						},
						line = line("Hold course! Keep those guns firing!", "cross"),
					},
					{
						id = "hull",
						text = "Hit the broken hull",
						targets = "hull",
						speed = 14,
						rhythm = { shut = 4, open = 9, most = 0.4 },
						attacks = {
							{
								id = "sponge",
								kind = "aimed",
								every = 3.6,
								warn = 1,
								damage = 10,
								speed = 60,
								radius = 4,
								count = 2,
								range = 140,
							},
							{
								id = "bubbles",
								kind = "ring",
								every = 8,
								warn = 1.4,
								damage = 9,
								speed = 34,
								radius = 4,
								count = 12,
								range = 90,
							},
						},
						line = line("She's taking water. Hold your posts!", "cross"),
					},
				},
				low = line("This ship does not sink. Fight on!", "cross"),
			},
			waves = {
				{ at = 10, count = { 1, 1, 3 }, plane = "dart", role = "hunt", tier = EASY_HUNT, phase = 1 },
				{ at = 1, count = { 1, 1, 3 }, plane = "sprout", role = "hunt", tier = EASY_HUNT, phase = 2 },
				{ at = 2, count = { 2, 2, 2 }, plane = "sprout", role = "bait", tier = EASY_HUNT, phase = 2 },
				{ at = 1, count = { 2, 2, 4 }, plane = "mallard", role = "hunt", tier = EASY_HUNT, phase = 3 },
				{ at = 2, count = { 2, 2, 2 }, plane = "sprout", role = "bait", tier = EASY_HUNT, phase = 3 },
			},
			line = line("The Black Tide has never lost.", "proud"),
			done = line("Keep them away from that ring!", "cross"),
			payoff = "drain", -- waits up to Rules.finisher for somebody to fly through `chain`, then goes by itself
			payoffTime = 8,
		},
	},
	brief = { line("I knew you would come for them.", "proud"), line("I have your team. Come and try.", "proud") },
	win = { line("You sank my ship. Now it's personal.", "cross"), line("You took my ship. Not me.", "proud") },
	fail = { line("Nobody leaves my ocean, pilot.", "proud"), line("Your team stays with me. For now.", "proud") },
}

-- 3. BONEYARD ------------------------------------------------------------------------------------------------
-- Health 25 + 4 x 110 + 3 x 230 = 1,155; the collar opens 2, 2 and 3 times
local BONES: Attack = {
	id = "bones",
	kind = "aimed",
	every = 3.4,
	warn = 1.2,
	damage = 9,
	speed = 60,
	radius = 4,
	count = 3,
	range = 170,
}
-- He lunges with the whole neck: the jaws shut where you would be if you just flew on
local BITE: Attack = { id = "bite", kind = "bite", every = 9, warn = 1.1, damage = 25, speed = 0, radius = 15, count = 1, range = 70 }
-- Where people fly: the collar is at 38. Safe in front of him, above 62, or further off than 66 behind him
local TAIL: Attack = {
	id = "tail",
	kind = "sweep",
	every = 9,
	warn = 1.4,
	damage = 14,
	speed = 0,
	radius = 8,
	count = 1,
	range = 66,
	low = 14,
	high = 62,
}

local BigBones: Operation = {
	id = "bigbones",
	name = "BONEYARD",
	order = 3,
	map = "Museum",
	verb = "boss",
	pitch = "Take the egg. Stop the T-Rex!",
	needs = { op = "rubberduck", level = 1 },
	time = { 300, 330, 330 },
	quick = { 175, 215, 240 },
	pay = 1.2,
	steps = {
		{
			id = "egg",
			verb = "carry",
			text = "Bring the egg to the crane",
			count = 1,
			arrow = "egg",
			goal = 45,
			targets = {
				{ id = "glass", at = "egg", model = "EggGlass", count = 1, health = 25, radius = 12, drops = "egg" },
			},
			carry = { id = "egg", from = "egg", to = "crane", range = 25, many = false, wanted = true },
			hold = {
				at = "crane",
				name = "The crane",
				text = "Guard the crane",
				time = 25,
				quicker = 4,
				line = line("Bring that crane down! Now!", "cross"),
			},
			waves = {
				{ at = 12, count = { 2, 3, 3 }, plane = "sprout", role = "carrier", tier = EASY_HUNT },
				{ at = 32, count = { 1, 1, 2 }, plane = "loop", role = "carrier", tier = EASY_HUNT },
				{ at = 0, count = { 2, 2, 4 }, plane = "sprout", role = "hunt", tier = EASY_HUNT, hold = true },
				{ at = 8, count = { 1, 1, 2 }, plane = "loop", role = "hunt", tier = EASY_HUNT, hold = true },
			},
			line = line("Step away from that egg.", "cross"),
			done = line("You took it. Sound every alarm!", "cross"),
			payoff = "crane", -- the crane swings the egg up through the dome; all alarm lamps start turning
			payoffTime = 4,
		},
		{
			id = "alarms",
			verb = "smash",
			text = "Smash the 4 alarm boxes",
			count = 4,
			arrow = "alarms",
			goal = 45,
			targets = {
				{
					id = "alarm",
					at = "alarms",
					model = "Alarm",
					count = 4,
					health = 110,
					radius = 8,
					drops = "batteries",
				},
			},
			waves = {
				{ at = 10, count = { 1, 2, 3 }, plane = "sprout", role = "bait", tier = EASY_HUNT },
				{ at = 34, count = { 1, 2, 3 }, plane = "comet", role = "hunt", tier = EASY_HUNT },
			},
			line = line("Quiet! Something in here is listening.", "shocked"),
			done = line("Too late. It's awake.", "shocked"),
			payoff = "wake", -- lights die one by one, two eyes glow, the roar
			payoffTime = 6,
		},
		{
			id = "rexy",
			verb = "boss",
			text = "Break the T-Rex's glowing collar",
			count = 3,
			arrow = "boss",
			goal = 85,
			targets = {
				{ id = "collar1", part = "Collar", count = 1, health = 230, radius = 13, easy = { health = 210, radius = 15 }, drops = "batteries" },
				{
					id = "collar2",
					part = "Collar",
					count = 1,
					health = 230,
					radius = 13,
					easy = { health = 210, radius = 15 },
					after = "collar1",
					drops = "batteries",
				},
				{ id = "collar3", part = "Collar", count = 1, health = 230, radius = 13, easy = { health = 210, radius = 15 }, after = "collar2" },
			},
			boss = {
				name = "T-Rex",
				phases = {
					{
						id = "stomp",
						text = "Shoot the glowing collar",
						targets = "collar1",
						speed = 11,
						rhythm = { shut = 4, open = 9, most = 0.5 },
						attacks = {
							TAIL,
							{
								id = "stomp",
								kind = "stomp",
								every = 9,
								warn = 1.3,
								damage = 12,
								speed = 45,
								radius = 60,
								count = 1,
								range = 60,
								high = 30,
							},
						},
						line = line("That collar holds its rage. Keep away!", "cross"),
					},
					{
						id = "bones",
						text = "Watch out for flying bones",
						targets = "collar2",
						speed = 14,
						rhythm = { shut = 4, open = 9, most = 0.5 },
						attacks = { BONES, TAIL },
						line = line("It throws bones like missiles. Good.", "proud"),
					},
					{
						id = "bite",
						text = "One more hit! Dodge the bite",
						targets = "collar3",
						speed = 17,
						rhythm = { shut = 4, open = 8, most = 0.34 },
						attacks = { BITE, TAIL, BONES },
						line = line("One of us leaves here. Not you.", "proud"),
					},
				},
				chase = { time = 8, rest = 10 },
				low = line("It should have beaten you by now!", "cross"),
			},
			waves = {
				{ at = 1, count = { 1, 1, 3 }, plane = "sprout", role = "hunt", tier = EASY_HUNT, phase = 2 },
				{ at = 2, count = { 2, 2, 2 }, plane = "sprout", role = "bait", tier = EASY_HUNT, phase = 2 },
				{ at = 1, count = { 2, 2, 4 }, plane = "bumble", role = "hunt", tier = EASY_HUNT, phase = 3 },
				{ at = 2, count = { 2, 2, 2 }, plane = "sprout", role = "bait", tier = EASY_HUNT, phase = 3 },
			},
			line = line("Face it, pilot. I'll face the winner.", "proud"),
			done = line("It obeys you. Not me. Impossible.", "shocked"),
			payoff = "gooddog",
			payoffTime = 7,
		},
	},
	brief = { line("No army tonight. Just you and me.", "proud"), line("This egg buys my next army.", "proud") },
	win = { line("You beat me. Remember this night, pilot.", "proud"), line("No more running. Well flown, pilot.", "proud") },
	fail = { line("You were close, pilot. I felt it.", "proud"), line("The egg is mine. So is tonight.", "proud") },
}

return {
	Operations = { toystorm = ToyStorm, rubberduck = RubberDuck, bigbones = BigBones } :: { [string]: Operation },
	Order = { "toystorm", "rubberduck", "bigbones" },

	-- An operation opens by `needs`. Level 2 of it opens when level 1 is won, level 3 when 2 is
	Levels = {
		-- spare: planes each PERSON has after the first; nil = as many as you like, never a reason to fail
		{ name = "Easy", health = 1, damage = 0.5, warn = 1.3, enemies = 3, spare = nil :: number?, time = 5 },
		{ name = "Hard", health = 1.8, damage = 0.9, warn = 1, enemies = 3, spare = 4 :: number?, time = 4 },
		{ name = "Legend", health = 2.6, damage = 1.2, warn = 0.85, enemies = 4, spare = 5 :: number?, time = 4 },
	}, -- `time`: seconds before a downed person flies again

	-- Index = people in the squad. A person does about twice what the wingman did whose seat they took
	People = {
		health = { 1, 1.5, 2 },
		enemies = { 0, 0, 1 }, -- added to every "hunt" and "carrier" wave
	},

	Wingmen = {
		squad = 3, -- people + robots
		tier = { "regular", "regular", "sharp" },
		plane = { "bumble", "dart" },
		things = 0.4, -- x their damage to targets and bosses: company, not a replacement
		lastHit = false, -- a target never breaks to a robot: it stops at 1 health
		mvp = false,
		stay = 60, -- studs: they fly near a person, never ahead of them to the target
	},

	Rules = {
		reach = { near = 14 }, -- added to the plane's radius, to pick up what is carried
		drop = 15, -- seconds a dropped thing hangs where it fell, then it is back at `from`
		dropFall = true, -- it sinks to 30 studs above the floor, so it is never out of reach
		carrierGun = true,
		carrierBoost = true,
		firstHit = 10, -- seconds: something to shoot at must be in front of everybody by then
		leastHealth = { 0.3, 0, 0 }, -- toys, ship and dinosaur never take a plane below this share: on Easy only planes and hard crashes finish somebody
		finisher = 6, -- seconds the finish waits for a person to set it off
		missiles = 2, -- x missile damage to targets and bosses: a missile must feel like the big one
		freeze = 0.5, -- x the ice lolly's slow, on a boss
		shutTakes = 0.1, -- x every hit on something shut: a dull PING, never nothing
		crack = 0.25, -- seconds sooner open for every hit of a person while shut...
		shutLeast = 2.6, -- ...but never shut for less: also with three fast shooters two attacks begin (0.6 s + attackGap)
		chunk = 3, -- batteries that fly out with a chunk
		pieceAt = 0.5, -- share of a target's health at which a small piece flies off, once; `chunk` batteries with it if it is what a boss phase opens and shuts
		approach = 6, -- seconds a new phase waits for the first hit of a person before its open time runs
		baits = 2, -- harmless planes alive at once, above Levels.enemies
		attackGap = 1.9, -- seconds between two different attacks of one turn
		linesGap = 9, -- seconds at least between two lines of the General; never while a step's sentence is new (3 s)
		lowAt = 0.1, -- share of boss health for `low`
		triple = { window = 2, count = 3, damage = 0.06, text = "TRIPLE STRIKE!" }, -- people or wingmen that hit the boss within `window`: takes this share of the phase. Then not for 12 s
		tripleRest = 12,
	},

	-- Easy, quiet: nobody has hit what there is to hit for `after` seconds. Until the next hit it is hit in a wider ring, with more aim help. Attribute Mercy
	Mercy = { level = 1, after = 12, grow = 1.4, share = 0.3 }, -- share that people must have done before wingmen finish a target

	-- 1: seconds without progress (nothing hit, brought or carried). Counts again after every progress
	Help = {
		arrow = 20, -- the arrow pulses, a wingman flies ahead to the place
		weaken = 40, -- what is left of the nearest target's health x `by`
		by = 0.5,
		again = 15, -- and once more after each of these
		text = "Backup is here!",
		-- After fails in a row of the same operation on Easy
		retryTime = 30, -- after one: seconds more
		retryStep = 2, -- after this many: starts at the last step reached; stars count as always
	},
	-- Easy, time at zero, once
	Overtime = { seconds = 30, wingmen = 1, text = "Overtime! Backup is here!" },

	-- One star each. 3 levels x 3 operations x 3 stars = 27
	Stars = {
		{ id = "done", text = "Mission complete" },
		{ id = "quick", text = "Quick finish" }, -- Operation.quick; overtime never is
		{ id = "safe", text = "Nobody lost a plane" }, -- people only. On Easy instead:
	},
	EasyStar = { id = "golden", text = "Found the golden toy" }, -- one person finding it is enough for all

	-- One of `Op.golden`, by turns, never the same twice running. Glints and hums within 60 studs
	Golden = { coins = 50, radius = 12 },

	-- A mission its starter has won before on this level comes with one of these, from a shuffled bag. Pay, stars and time stay the same.
	-- MatchState.Op.Twist = id. `text` is the one line of the briefing. What they do to planes: Shared/Twist
	Twists = {
		{ id = "rockets", name = "MISSILE STORM", text = "Missiles come back at once!" },
		{ id = "ducks", name = "DUCK SQUADRON", text = "Every missile is a duck!" },
		{ id = "turbo", name = "FULL THROTTLE", text = "Your boost never runs out!" },
		{ id = "tiny", name = "SWARM", text = "Twice the planes, half the size!" },
		{ id = "gold", name = "GOLD HUNT", text = "Find 3 golden toys!" },
	},
	TwistRules = {
		rockets = 3, -- seconds until the next missile
		-- enemy planes: twice as many (as far as there are seats), drawn at `size`, hit at `radius` of the normal one; each half as tough and half as strong
		tiny = { size = 0.5, radius = 0.75, health = 0.5, damage = 0.5, planes = 2, most = 6 },
		gold = { toys = 3, coins = 20 }, -- each, in place of Golden.coins
	},

	-- Coins. A win: (win + star x stars + first + newStar x new stars) x Operation.pay, to the nearest 5.
	-- Nothing new in it (no first win of this level, no new star): win x repeats + star x stars.
	-- A fail: win x (low to high by closeness) x Operation.pay. Closeness = Closeness shares of the steps
	Pay = {
		win = { 140, 210, 300 },
		star = 10,
		first = { 40, 60, 100 },
		newStar = 10,
		fail = { 0.35, 0.9 }, -- shares of `win`: always over 60% of what the same steps are worth in a win
		fullFrom = 120, -- seconds a person flew for all of a fail; before that (seconds / this) squared: half the time, a quarter
		mvp = 0, -- an honour, not a wage
		repeats = 0.85,
		round = 5,
		firstEver = 150, -- the very first operation pays at least this, won or not: the price of the duck
		active = 3, -- hits, pick-ups or shoot-downs a person needs to be paid at all: no coins for leaving the phone on the table
		xp = { win = { 200, 260, 330 }, fail = 120 },
		-- Once each, for operations flown to the end, won or not. Together with the above: the first jet after the third (OPS.md 9)
		gifts = { { flown = 3, coins = 375 } },
	},
	-- Who joined later is paid for: all but `grace` seconds, or `time` seconds, or this `part` of the mission, or this share of the best score
	Late = { grace = 5, time = 60, part = 0.5, work = 0.25 },
	Closeness = { 0.25, 0.25, 0.5 }, -- weight of each step; inside a step the share of its health gone, or things brought

	-- For the MVP and the compliments, never for coins. The best number wins; robots are left out
	Score = {
		damage = 1, -- per 10 health taken off a target or boss
		down = 5,
		assist = 3,
		smash = 1,
		pickup = 4,
		brought = 12,
		escort = 6, -- shot a plane off somebody who was carrying
		golden = 8,
	},
	-- One true compliment each: the first in this list whose number is the squad's best and at least `least`; nobody gets the same twice. The last fits everyone
	Titles = {
		{ id = "carrier", stat = "brought", least = 1, text = "Safe hands" },
		{ id = "escort", stat = "escort", least = 1, text = "Bodyguard" },
		{ id = "golden", stat = "golden", least = 1, text = "Sharpest eyes" },
		{ id = "breaker", stat = "damage", least = 20, text = "Heaviest hitter" },
		{ id = "ace", stat = "down", least = 2, text = "Ace pilot" },
		{ id = "smasher", stat = "smash", least = 4, text = "Wrecking crew" },
		{ id = "helper", stat = "assist", least = 1, text = "Best wingman" },
		{ id = "flyer", stat = "", least = 0, text = "Brave pilot" },
	},

	-- What he shouts about. At most one every Rules.linesGap seconds, each once per mission
	Events = {
		crashes = { need = 3, line = line("The walls fight for me tonight.", "proud") }, -- hard crashes of one person
		idle = { need = 25, line = line("Why so quiet, pilot? Fight me.", "proud") }, -- seconds without a shot
		downed = { need = 2, line = line("Get up, pilot. I'm not finished.", "proud") },
		spree = { need = 5, line = line("You would wreck everything to reach me.", "cross") }, -- smashables within 15 s
		golden = { need = 1, line = line("That gold was mine. I'll remember this.", "cross") },
		dropped = { need = 1, line = line("They dropped it. Take it, now!", "proud") },
		overtime = { need = 1, line = line("More of you? Good. Come closer.", "proud") },
	} :: { [string]: { need: number, line: Line } },

	-- The first visit: no menu, no briefing. Midnight on Easy; seconds after the plane flies. What `at` shows waits up to 8 s more for the player
	FirstFlight = {
		op = "toystorm",
		level = 1,
		noHunters = true, -- nobody shoots at them in step 1
		beats = {
			{ at = 0, id = "steer", text = "Drag to steer" },
			{ at = 3, id = "tower", text = "" }, -- `Op.tower` bursts as they fly through it; the nose is led there
			{ at = 8, id = "tv", text = "" }, -- the step's line, from the shop television
			{ at = 10, id = "fire", text = "Hold FIRE!" },
			{ at = 14, id = "light1", text = "" }, -- falls like a tree; at 24 its health is 1
			{ at = 25, id = "bait", text = "" }, -- two slow robots cross in front
			{ at = 40, id = "light2", text = "" }, -- into the claw machine: batteries
			{ at = 45, id = "power", text = "POWER UP!" },
			{ at = 55, id = "missile", text = "Tap MISSILE!" }, -- given, with the target locked
			{ at = 70, id = "light3", text = "" },
			{ at = 80, id = "key", text = "" }, -- comes down on a parachute
		},
		light1Health = 40, -- 4 pellets
		powerAt = 45, -- POWER 2 whatever the batteries say
	},
}
