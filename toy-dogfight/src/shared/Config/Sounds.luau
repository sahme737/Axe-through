--!strict
-- Every sound in the game. Briefs for each slot: docs/SOUNDS.md.
-- Ids are in Sounds.Picks at the bottom: a first set chosen by name and length, NOT yet heard (Syed's OK, 2026-12-28).
-- He listens in the game and swaps what he dislikes. An empty id is silent and costs nothing.

export type SoundDef = {
	id: string,
	volume: number, -- 0..1, before the bus
	pitchMin: number, -- playback speed, picked at random between the two
	pitchMax: number,
	from: number?, -- seconds to skip at the start of the recording
	loop: { number }?, -- loops: the steady part of the recording, from and to
	length: number, -- seconds the voice is held at normal pitch: set it to the asset's real length. Loops ignore it
	bus: string, -- a key of Buses
	priority: number, -- 0..100, higher steals a voice from lower
	voices: number, -- how many of this sound may overlap
	cooldown: number, -- seconds before the same sound may start again
	range: string, -- a key of Ranges, used when played at a position
	duck: string?, -- a key of Ducks: what gets quieter while this plays
	fade: number?, -- seconds it takes to die away when its time is up; else at once
	like: string?, -- while this id is empty, borrow that slot's approved sound...
	likePitch: number?, -- ...at this pitch
}
export type MusicDef = { id: string, volume: number, fallback: string?, next: string? } -- next: plays after it, instead of the same again

local function sound(bus: string, priority: number, volume: number, length: number, extra: { [string]: any }?): SoundDef
	local def: { [string]: any } = {
		id = "",
		volume = volume,
		pitchMin = 1,
		pitchMax = 1,
		length = length,
		bus = bus,
		priority = priority,
		voices = 2,
		cooldown = 0.05,
		range = "Room",
		duck = nil,
	}
	for key, value in extra or {} do
		def[key] = value
	end
	return def :: any
end

local Sounds = {}

Sounds.ShotVoices = 18 -- one-shot sounds playing at once
Sounds.LoopVoices = 7 -- engines and other loops playing at once (yours, your boost, the nearest others)
Sounds.LoopTimeout = 0.6 -- a loop nobody refreshes for this long fades out
Sounds.LoopFade = 0.18
Sounds.MusicFade = 1.2
Sounds.MusicWait = 12 -- a track that has not loaded by then gives its turn to the next

-- Volume of each bus at full settings. "Sfx" is the player's one effects slider: it scales every bus but Music.
Sounds.Buses = {
	Music = 0.5,
	Engines = 0.55,
	World = 0.85,
	Smash = 0.9, -- household things and toys breaking
	Ui = 0.7,
	Alerts = 1,
	Key = 1, -- your downs, POWER UP, Moments, the knock-out and the rocket warning: nothing ever ducks these
} :: { [string]: number }

-- One-shots at once on a bus. When it is full, the least important one on it gives way.
Sounds.BusVoices = { Key = 3, Alerts = 5, Ui = 4, World = 10, Smash = 4 } :: { [string]: number }

-- Each sound already playing on the bus makes the next one this much softer, so five things at once are a crash, not a roar.
Sounds.Crowd = { Smash = 0.72 } :: { [string]: number }
Sounds.OwnBreak = { priority = 25, volume = 1.25 } -- what YOU broke comes first and a little louder

-- Studs. Full volume up to min, silent and not even started beyond max.
Sounds.Ranges = {
	Close = { min = 15, max = 220 },
	Room = { min = 30, max = 450 },
	House = { min = 70, max = 1100 },
} :: { [string]: { min: number, max: number } }

-- Multipliers on other buses while a cue plays.
Sounds.Ducks = {
	Kill = { Music = 0.3, Engines = 0.3, World = 0.3, Smash = 0.35, Ui = 0.4, Alerts = 0.4 },
	Warning = { Music = 0.45, Engines = 0.5, World = 0.8, Smash = 0.7 },
	Cue = { Music = 0.35, Engines = 0.6, World = 0.75, Smash = 0.6 },
	Big = { Music = 0.12, Engines = 0.4, World = 0.6, Smash = 0.45 },
} :: { [string]: { [string]: number } }
Sounds.DuckHold = { Kill = 0.2 } :: { [string]: number } -- fixed seconds; the others last as long as their sound
Sounds.DuckAttack = 0.06 -- seconds to go down
Sounds.DuckRelease = 0.5 -- seconds to come back

Sounds.Engine = {
	ownPitch = { 0.65, 1.6 }, -- at the slowest and at full boost speed: you hear the speed lever
	otherPitch = { 0.65, 1.45 },
	ownVolume = { 0.45, 1 },
	otherVolume = { 0.6, 1 },
	boostPitch = 1.1, -- extra, while boosting
	response = 7, -- how fast pitch follows speed, 1/s
	doppler = 0.12, -- largest pitch change as a plane passes
	dopplerSpeed = 1400, -- closing speed that would shift pitch by 1
	flyByDistance = 45, -- a plane passing closer than this whooshes
	flyBySpeed = 70, -- if it was closing at least this fast
}

Sounds.Warning = {
	slow = 0.5, -- seconds between beeps when the rocket is far
	fast = 0.12,
	pitch = 1.35, -- at the end, 1 at the start
	far = 220, -- studs that count as far
	speed = 90, -- guessed closing speed when nobody reports the real distance
	timeout = 5, -- longer than a rocket lives
}

Sounds.Whiz = { distance = 14, range = 220 } -- enemy pellets passing this close to the camera

-- What each household thing sounds like when it breaks: six groups, so there are few sounds to choose; pitch tells kinds apart.
Sounds.Smash = {
	cereal = { "SmashCardboard", 1 },
	parcels = { "SmashCardboard", 0.92 },
	crate = { "SmashCardboard", 0.8 },
	blocks = { "SmashCardboard", 1.12 },
	chess = { "SmashCardboard", 1.25 },
	popcorn = { "SmashCardboard", 1.35 },
	plates = { "SmashCrockery", 1 },
	teapot = { "SmashCrockery", 0.88 },
	cookies = { "SmashCrockery", 0.94 },
	fruitbowl = { "SmashCrockery", 1.1 },
	vase = { "SmashGlass", 1 },
	lamp = { "SmashGlass", 1.12 },
	candles = { "SmashGlass", 1.25 },
	jar = { "SmashGlass", 0.85 },
	duck = { "SmashSqueak", 1 },
	teddy = { "SmashSqueak", 0.8 },
	ball = { "SmashSqueak", 1.2 },
	clock = { "SmashSpring", 1 },
	gramophone = { "SmashSpring", 0.82 },
	globe = { "SmashSpring", 1.15 },
	can = { "SmashSpring", 1.3 },
	books = { "SmashPaper", 0.88 },
	hats = { "SmashPaper", 1.1 },
	umbrella = { "SmashPaper", 1 },
	plant = { "SmashPaper", 1.2 },
	cushion = { "SmashPaper", 0.75 },
	tank = { "ToyPop", 1 },
	gun = { "ToyPop", 1.15 },
	popgun = { "ToyPop", 1.15 },
	toaster = { "ToyPop", 0.85 },
	boat = { "ToyPop", 1.3 },
	blimp = { "BlimpPop", 1 },
	bomber = { "BlimpPop", 0.85 },
} :: { [string]: { any } }
Sounds.SmashOther = { "SmashCardboard", 1 } :: { any } -- a kind not listed

Sounds.StagePitch = { 1, 0.93, 0.86 } -- a base topples lower and heavier each time
Sounds.Battery = { top = 1.6, notes = 4, gap = 0.07 } -- pitch at a full bar (1 at an empty one), notes per bundle, seconds between them
Sounds.PowerStep = 0.06 -- each POWER is this much higher
Sounds.LowHealth = 0.35 -- share of health; the smoke starts earlier (Combat.HitFeedback.lowHealth)
Sounds.CountdownWarmup = 3
Sounds.CountdownFinale = 10
Sounds.CountdownHot = 3 -- the last ones use CountdownLast

Sounds.Hit = { step = 0.03, steps = 8, gap = 0.045, wait = 6 } -- each hit in a row is this much higher, up to so many steps; hits that land
-- together tick one after the other, `gap` seconds apart, at most `wait` of them
Sounds.Reward = { sound = "BoostStart", pitch = 1.3, volume = 1.3 } -- the happy whoosh of "overshot" and "slipped"
Sounds.Brake = { sound = "BoostEmpty", pitch = 0.8 } -- the air brake: a puff

-- `kind` of the Moment event, plainest first. When several land together only the highest plays.
Sounds.Moments = {
	{ kind = "medal", sound = "MomentMedal" }, -- also any kind not listed here
	{ kind = "slipped", sound = "MomentSlipped" },
	{ kind = "thread", sound = "MomentThread" },
	{ kind = "wingmates", sound = "MomentWingmates" },
	{ kind = "payback", sound = "MomentPayback" },
	{ kind = "ender", sound = "MomentEnder" },
	{ kind = "wrecker", sound = "MomentWrecker" },
	{ kind = "double", sound = "MomentDouble" },
	{ kind = "saved", sound = "MomentSaved" },
	{ kind = "last", sound = "MomentLast" },
	{ kind = "triple", sound = "MomentTriple" },
	{ kind = "storm", sound = "MomentStorm" },
	{ kind = "ko", sound = "" }, -- the knock-out is its own sound
}
Sounds.MomentGather = 0.06 -- seconds to wait for a better one
Sounds.MomentAfterKill = 0.22 -- lets the kill sting speak first

Sounds.KoFanfare = 1.5 -- seconds of crashing before win or lose, after a knock-out
Sounds.KoBeat = 5.2
Sounds.EndBeat = 3.2 -- a level gained in the end beat rings after it

-- First entry whose key is found in the weapon id (lower case) wins. The last is the default.
Sounds.Weapons = {
	{ key = "firework", fire = "FireworkLaunch", own = "FireworkLaunch", boom = "FireworkBoom" },
	{ key = "rocket", fire = "RocketLaunch", own = "RocketLaunch", boom = "RocketBoom" },
	{ key = "duck", fire = "RocketLaunch", own = "RocketLaunch", boom = "Quack" },
	{ key = "swarm", fire = "SwarmLaunch", own = "SwarmLaunch", boom = "BandSnap" },
	{ key = "lolly", fire = "RocketLaunch", own = "RocketLaunch", boom = "IceHit" },
	{ key = "party", fire = "MarbleDrop", own = "MarbleDrop", boom = "PartyBoom" },
	{ key = "pickle", fire = "BigLaunch", own = "BigLaunch", boom = "BigBoom" },
	{ key = "pudding", fire = "MarbleDrop", own = "MarbleDrop", boom = "PuddingSplat" },
	{ key = "band", fire = "BandTwang", own = "BandTwang", boom = "BandSnap" },
	{ key = "marble", fire = "MarbleDrop", own = "MarbleDrop", boom = "MarbleBoom" },
	{ key = "tack", fire = "BandSnap", own = "BandSnap", boom = "BandSnap" }, -- no longer handed out
	{ key = "cork", fire = "Cork", own = "Cork", boom = "" },
	-- thrown in missions (OpRules.weapon)
	{ key = "soap", fire = "Cork", own = "Cork", boom = "" },
	{ key = "sponge", fire = "Cannon", own = "Cannon", boom = "" }, -- the galleon
	{ key = "bubbles", fire = "MarbleDrop", own = "MarbleDrop", boom = "" },
	{ key = "bones", fire = "BandTwang", own = "BandTwang", boom = "" },
	{ key = "springs", fire = "BandTwang", own = "BandTwang", boom = "" },
	{ key = "", fire = "Gun", own = "GunOwn", boom = "" },
}

-- Planes that sound like a jet (`PlaneId` of the slot). Idle fades in below `idleUnder` (0..1 speed), only on your own plane.
Sounds.Jets = { talon = true, manta = true, grizzly = true, arrow = true } :: { [string]: boolean }
Sounds.JetIdleUnder = 0.4

-- What a mission step's big moment sounds like, by its `payoff` (Config/Ops): seconds after the step is done, slot, pitch.
-- Timed to OpProps.CHANGE. The glugs and pours are several short sounds; with one long recording, one row is enough.
Sounds.Payoffs = {
	shutter = { { 0.4, "Shutter", 1 }, { 2, "Shutter", 0.92 } },
	ballpit = { { 0.3, "KnockOut", 1 }, { 1.4, "BallPour", 1 }, { 2.6, "BallPour", 1.1 }, { 3.8, "BallPour", 0.92 } },
	duckhat = { { 0.7, "Quack", 1 }, { 1.3, "Quack", 1.15 } },
	galleon = { { 0.8, "ShipCreak", 1 }, { 2.4, "ShipCreak", 0.88 } },
	drain = {
		{ 0.7, "DrainGlug", 1 },
		{ 1.9, "DrainGlug", 0.93 },
		{ 3, "DrainGlug", 0.86 },
		{ 4, "DrainGlug", 0.8 },
		{ 4.8, "DrainGlug", 0.9 },
		{ 5.4, "DrainGlug", 1.05 },
		{ 5.9, "DrainGlug", 1.25 },
	},
	crane = { { 0.6, "Alarm", 1 } },
	wake = { { 3.8, "BossRoar", 1 } },
	gooddog = { { 1.2, "SmashSqueak", 0.7 }, { 4, "BaseStage", 0.9 } }, -- he sits; his tail meets the pillar
} :: { [string]: { { any } } }
Sounds.BossCry = { Museum = { 1.1, "BossRoar", 1.1 } } :: { [string]: { any } } -- by map: after the horn of each boss phase

Sounds.List = {
	-- Engines and loops
	EngineOwn = sound("Engines", 100, 0.5, 0),
	EngineBoost = sound("Engines", 95, 0.45, 0),
	EngineOther = sound("Engines", 40, 0.6, 0, { range = "Room" }),
	RocketLoop = sound("World", 60, 0.5, 0, { range = "Room" }),
	TrainLoop = sound("World", 45, 0.6, 0, { range = "House" }),

	JetCruise = sound("Engines", 100, 0.42, 0, { like = "EngineBoost", likePitch = 0.8 }), -- your jet; EngineOwn's place
	JetIdle = sound("Engines", 94, 0.3, 0, { like = "EngineBoost", likePitch = 0.55 }), -- under it when slow; also for a jet standing in the hangar
	JetBurner = sound("Engines", 95, 0.5, 0, { like = "RocketLoop", likePitch = 0.55 }), -- afterburner, while boosting
	JetOther = sound("Engines", 41, 0.6, 0, { range = "Room", like = "EngineBoost", likePitch = 0.8 }),
	SwarmLoop = sound("World", 60, 0.4, 0, { range = "Room", like = "EngineOther", likePitch = 1.7 }),

	-- Flying
	BoostStart = sound("World", 55, 0.45, 0.5, { pitchMin = 0.97, pitchMax = 1.05, voices = 1, cooldown = 0.3 }),
	BoostEmpty = sound("World", 50, 0.35, 0.4, { voices = 1, cooldown = 1 }),
	Roll = sound("World", 55, 0.5, 0.5, { pitchMin = 0.95, pitchMax = 1.08, voices = 1, cooldown = 0.3 }),
	BounceOwn = sound("World", 60, 0.5, 0.35, { pitchMin = 0.9, pitchMax = 1.12, cooldown = 0.35 }),
	Bounce = sound("World", 15, 0.35, 0.35, { pitchMin = 0.9, pitchMax = 1.15, cooldown = 0.1, range = "Close" }),
	CrashOwn = sound("World", 70, 0.65, 0.6, { pitchMin = 0.95, pitchMax = 1.05, voices = 1, cooldown = 0.5 }),
	FlyBy = sound("World", 35, 0.55, 0.7, { pitchMin = 0.92, pitchMax = 1.1, cooldown = 0.35, range = "Close" }),
	Launch = sound("World", 65, 0.6, 1, { voices = 1, cooldown = 1 }),

	-- Weapons
	GunOwn = sound("World", 55, 0.32, 0.15, { pitchMin = 0.96, pitchMax = 1.06, voices = 4, cooldown = 0.04 }),
	Gun = sound("World", 20, 0.4, 0.15, { pitchMin = 0.9, pitchMax = 1.08, voices = 5, cooldown = 0.03 }),
	Whiz = sound("World", 42, 0.4, 0.3, { pitchMin = 0.9, pitchMax = 1.2, cooldown = 0.12, range = "Close" }),
	RocketLaunch = sound("World", 60, 0.6, 0.8, { pitchMin = 0.96, pitchMax = 1.05, cooldown = 0.08 }),
	RocketBoom = sound("World", 65, 0.75, 1.1, { pitchMin = 0.92, pitchMax = 1.06, voices = 3, cooldown = 0.05 }),
	BandTwang = sound("World", 52, 0.55, 0.35, { pitchMin = 0.94, pitchMax = 1.1, voices = 3 }),
	BandSnap = sound("World", 25, 0.4, 0.2, { pitchMin = 0.9, pitchMax = 1.15, voices = 3, range = "Close" }),
	MarbleDrop = sound("World", 50, 0.5, 0.6, { pitchMin = 0.95, pitchMax = 1.05 }),
	MarbleBoom = sound("World", 68, 0.8, 1.1, { pitchMin = 0.92, pitchMax = 1.05 }),
	FireworkLaunch = sound("World", 75, 0.75, 1.2, { cooldown = 0.2, range = "House" }),
	FireworkBoom = sound("World", 85, 0.95, 2.2, { voices = 1, cooldown = 0.3, range = "House", duck = "Cue" }),
	SwarmLaunch = sound("World", 60, 0.5, 0.6, { pitchMin = 0.95, pitchMax = 1.08, like = "BandTwang", likePitch = 1.35 }),
	IceHit = sound("World", 62, 0.6, 0.8, { pitchMin = 0.96, pitchMax = 1.06, voices = 2, like = "SmashGlass", likePitch = 1.4 }),
	PartyBoom = sound("World", 66, 0.7, 1.2, { pitchMin = 0.95, pitchMax = 1.1, voices = 3, like = "FireworkBoom", likePitch = 1.2 }),
	BigLaunch = sound("World", 70, 0.65, 1.2, { voices = 1, cooldown = 0.2, like = "FireworkLaunch", likePitch = 0.6 }),
	BigBoom = sound(
		"World",
		84,
		0.95,
		2.2,
		{ voices = 1, cooldown = 0.3, range = "House", duck = "Cue", like = "PlaneBurst", likePitch = 0.6 }
	),
	PuddingSplat = sound("World", 66, 0.75, 0.9, { pitchMin = 0.92, pitchMax = 1.06, like = "PickupRepair", likePitch = 0.6 }),
	PelletHit = sound("World", 8, 0.3, 0.12, { pitchMin = 0.85, pitchMax = 1.2, voices = 3, cooldown = 0.05, range = "Close" }),
	PlaneHit = sound("World", 22, 0.4, 0.15, { pitchMin = 0.92, pitchMax = 1.12, voices = 3, cooldown = 0.04, range = "Close" }),

	-- Things that break. An empty one borrows a neighbour, so two ids already cover most of the house
	SmashCardboard = sound("Smash", 40, 0.65, 0.8, { pitchMin = 0.95, pitchMax = 1.06, voices = 2, cooldown = 0.06 }),
	SmashCrockery = sound("Smash", 42, 0.6, 1, { pitchMin = 0.95, pitchMax = 1.06, voices = 2, cooldown = 0.06 }),
	SmashGlass = sound(
		"Smash",
		42,
		0.55,
		0.8,
		{ pitchMin = 0.95, pitchMax = 1.06, voices = 2, cooldown = 0.06, like = "SmashCrockery", likePitch = 1.3 }
	),
	SmashPaper = sound(
		"Smash",
		38,
		0.55,
		0.8,
		{ pitchMin = 0.95, pitchMax = 1.06, voices = 2, cooldown = 0.06, like = "SmashCardboard", likePitch = 1.3 }
	),
	Quack = sound("World", 58, 0.55, 0.5, { pitchMin = 0.72, pitchMax = 0.8, voices = 2, cooldown = 0.3, like = "SmashSqueak" }), -- the duck missile, on its way
	SmashSqueak = sound("Smash", 44, 0.6, 0.5, { pitchMin = 0.97, pitchMax = 1.04, voices = 2, cooldown = 0.06 }),
	SmashSpring = sound("Smash", 43, 0.6, 1, { pitchMin = 0.96, pitchMax = 1.05, voices = 2, cooldown = 0.06 }),
	ToyPop = sound(
		"Smash",
		50,
		0.7,
		1,
		{ pitchMin = 0.96, pitchMax = 1.05, voices = 2, cooldown = 0.06, like = "SmashSpring", likePitch = 0.9 }
	),
	BlimpPop = sound("Smash", 55, 0.8, 1.6, { voices = 1, cooldown = 0.3, range = "House" }),

	-- Toys and bases
	Cork = sound("World", 30, 0.5, 0.2, { pitchMin = 0.94, pitchMax = 1.08, voices = 3, cooldown = 0.05 }),
	CorkHit = sound("Alerts", 77, 0.45, 0.25, { pitchMin = 0.96, pitchMax = 1.06, cooldown = 0.1 }),
	ToyHit = sound("World", 48, 0.45, 0.15, { pitchMin = 0.94, pitchMax = 1.08, voices = 2, cooldown = 0.07 }),
	BaseHit = sound("World", 50, 0.5, 0.25, { pitchMin = 0.92, pitchMax = 1.08, voices = 3, cooldown = 0.07 }),
	PillowHit = sound("World", 50, 0.5, 0.25, { pitchMin = 0.92, pitchMax = 1.08, voices = 3, cooldown = 0.07 }),
	BaseStage = sound("World", 80, 0.85, 1.8, { cooldown = 0.5, range = "House", like = "SmashCrockery", likePitch = 0.75 }),
	KnockOut = sound("Key", 99, 1, 4.5, { voices = 1, cooldown = 3, duck = "Big" }),

	-- Fight feedback for you
	HitMark = sound("Alerts", 72, 0.4, 0.12, { voices = 3, cooldown = 0.03 }), -- no random pitch: Audio.hit climbs instead
	HitTaken = sound("Alerts", 78, 0.5, 0.25, { pitchMin = 0.94, pitchMax = 1.06, cooldown = 0.08 }),
	LowHealth = sound("Alerts", 82, 0.5, 2, { voices = 1, cooldown = 4 }),
	RocketWarning = sound("Key", 98, 0.6, 0.25, { cooldown = 0.08, duck = "Warning" }),
	PlaneBurst = sound("World", 66, 0.75, 1.8, { pitchMin = 0.93, pitchMax = 1.07, voices = 3 }),
	DownOwn = sound("Alerts", 90, 0.7, 2.4, { voices = 1, cooldown = 1, duck = "Cue" }),
	Takedown = sound("Key", 96, 0.75, 0.7, { voices = 1, cooldown = 0.1, duck = "Kill" }),
	Assist = sound("Alerts", 74, 0.45, 0.4, { voices = 1, cooldown = 0.2 }),
	Streak = sound("Alerts", 84, 0.6, 2.5, { voices = 1, cooldown = 0.5 }),

	-- Moments: one family, rising. With only MomentMedal approved the rest are that sound, higher each time
	MomentMedal = sound("Key", 94, 0.55, 0.9, { voices = 1, cooldown = 0.2 }),
	MomentSlipped = sound("Key", 94, 0.5, 0.7, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.05 }),
	MomentThread = sound("Key", 94, 0.55, 0.8, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.11 }),
	MomentWingmates = sound("Key", 94, 0.55, 0.9, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.17 }),
	MomentPayback = sound("Key", 94, 0.6, 0.9, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.24 }),
	MomentEnder = sound("Key", 94, 0.6, 0.9, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.31 }),
	MomentWrecker = sound("Key", 94, 0.6, 1, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.38 }),
	MomentDouble = sound("Key", 94, 0.6, 0.9, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.45 }),
	MomentSaved = sound("Key", 94, 0.65, 1, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.53 }),
	MomentLast = sound("Key", 94, 0.65, 1.1, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.62 }),
	MomentTriple = sound("Key", 94, 0.7, 1.1, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.71 }),
	MomentStorm = sound("Key", 94, 0.8, 3, { voices = 1, cooldown = 0.2, like = "MomentMedal", likePitch = 1.80, duck = "Cue" }),

	-- Batteries and POWER
	Battery = sound("Alerts", 71, 0.45, 0.2, { voices = 3, cooldown = 0.04 }),
	PowerUp = sound("Key", 95, 0.8, 1.3, { voices = 1, cooldown = 0.5, duck = "Cue" }),
	PowerMax = sound("Key", 95, 0.9, 2, { voices = 1, cooldown = 0.5, duck = "Big", like = "PowerUp", likePitch = 1.12 }),

	-- Calls: one toy-band family. Good news goes up, bad news goes down
	BaseAlarm = sound("Alerts", 83, 0.5, 2.4, { voices = 1, cooldown = 14 }),
	BreakingTheirs = sound("Alerts", 93, 0.7, 2.6, { voices = 1, cooldown = 3, duck = "Cue" }),
	BreakingOurs = sound("Alerts", 93, 0.7, 2, { voices = 1, cooldown = 3, duck = "Cue" }),
	PillowsUp = sound("Alerts", 85, 0.6, 1, { voices = 1, cooldown = 3 }),
	JobComing = sound("Alerts", 89, 0.6, 1, { voices = 1, cooldown = 3, duck = "Cue" }),
	JobWon = sound("Alerts", 92, 0.7, 1.3, { voices = 1, cooldown = 1, duck = "Cue", like = "BreakingTheirs", likePitch = 1.12 }),
	JobLost = sound("Alerts", 91, 0.6, 3, { voices = 1, cooldown = 1, duck = "Cue", like = "BreakingOurs", likePitch = 1.12 }),
	JobNobody = sound("Alerts", 70, 0.45, 0.6, { voices = 1, cooldown = 1, like = "Notice", likePitch = 0.85 }),

	-- Missions
	StepDone = sound("Alerts", 92, 0.65, 2, { voices = 1, cooldown = 1, duck = "Cue" }),
	BossWarning = sound("Key", 97, 0.65, 1.2, { voices = 1, cooldown = 2, duck = "Big" }),
	BossRoar = sound("Alerts", 95, 0.85, 3, { pitchMin = 0.62, pitchMax = 0.68, voices = 1, cooldown = 1, duck = "Cue" }),
	Stomp = sound("World", 82, 0.95, 1.1, { pitchMin = 0.6, pitchMax = 0.68, cooldown = 0.2, range = "House" }),
	Clank = sound("World", 74, 0.7, 0.8, { cooldown = 0.2, range = "House", like = "PlaneHit", likePitch = 0.72 }), -- a boss opens or shuts
	ShutHit = sound(
		"World",
		60,
		0.5,
		0.4,
		{ pitchMin = 0.94, pitchMax = 1.04, voices = 2, cooldown = 0.08, like = "ToyHit", likePitch = 0.55 }
	),
	TailSweep = sound("World", 82, 0.95, 0.8, { cooldown = 0.2, range = "House", like = "Roll", likePitch = 0.55 }),
	Bite = sound("World", 80, 0.8, 0.5, { cooldown = 0.2, like = "SmashCardboard", likePitch = 0.6 }),
	Cannon = sound(
		"World",
		62,
		0.7,
		1,
		{ pitchMin = 0.95, pitchMax = 1.05, voices = 3, cooldown = 0.08, like = "RocketBoom", likePitch = 0.75 }
	),
	ShipCreak = sound("Alerts", 80, 0.7, 1.4, { cooldown = 0.4, like = "JobNobody", likePitch = 0.5 }),
	DrainGlug = sound("Alerts", 86, 0.8, 0.8, { cooldown = 0.2, like = "Notice", likePitch = 0.5 }),
	Shutter = sound("Alerts", 86, 0.7, 1.8, { cooldown = 0.4, like = "BaseStage", likePitch = 1.2 }),
	Alarm = sound("Alerts", 90, 0.55, 2, { voices = 1, cooldown = 1, like = "FinaleStart", likePitch = 1.1 }),
	BallPour = sound("Alerts", 86, 0.7, 2, { voices = 3, cooldown = 0.4, like = "MarbleBoom", likePitch = 1.2 }),
	OpWin = sound("Alerts", 97, 0.8, 4.5, { voices = 1, cooldown = 3, duck = "Big" }),
	OpFail = sound("Alerts", 97, 0.6, 3, { voices = 1, cooldown = 3, duck = "Big", like = "Lose", likePitch = 1.08 }),

	-- Match
	DomePop = sound("Alerts", 90, 0.65, 0.8, { voices = 1, cooldown = 2, duck = "Cue" }),
	Countdown = sound("Alerts", 88, 0.5, 0.15, { voices = 1, cooldown = 0.3 }),
	CountdownLast = sound("Alerts", 93, 0.6, 0.25, { voices = 1, cooldown = 0.3, like = "Countdown", likePitch = 1.3 }),
	SecretFound = sound("Alerts", 92, 0.7, 1.6, { voices = 1, cooldown = 0.5, duck = "Cue" }),
	MatchStart = sound("Alerts", 95, 0.75, 4, { voices = 1, cooldown = 2, duck = "Big" }),
	FinaleStart = sound("Alerts", 97, 0.85, 2, { voices = 1, cooldown = 2, duck = "Big" }),
	-- Films (Config/Story). Music for them: Sounds.Music
	FilmHit = sound("Key", 99, 0.9, 4, { voices = 1, cooldown = 0.3, fade = 2.4 }), -- the title, the window: it rumbles on into what follows
	FilmRadio = sound("Alerts", 90, 0.4, 0.25, { voices = 1, cooldown = 0.2 }), -- before a voice on the radio
	Win = sound("Alerts", 97, 0.8, 4, { voices = 1, cooldown = 3, duck = "Big" }),
	Lose = sound("Alerts", 97, 0.65, 3, { voices = 1, cooldown = 3, duck = "Big" }),
	Draw = sound("Alerts", 97, 0.65, 2.5, { voices = 1, cooldown = 3, duck = "Big" }),
	TrainWhistle = sound("Alerts", 89, 0.65, 1.8, { voices = 1, cooldown = 2, duck = "Cue" }),
	TrainPrize = sound("Alerts", 87, 0.6, 1, { voices = 1, cooldown = 1 }),
	Notice = sound("Alerts", 60, 0.35, 0.4, { voices = 1, cooldown = 0.5 }),

	-- Pickups
	PickupWeapon = sound("Alerts", 76, 0.5, 0.5, { voices = 1, cooldown = 0.1 }),
	PickupGold = sound("Alerts", 79, 0.6, 0.8, { voices = 1, cooldown = 0.1 }),
	PickupRepair = sound("Alerts", 76, 0.5, 0.6, { voices = 1, cooldown = 0.1 }),

	-- Menus. UI code asks for these with Audio.play(name)
	UiTap = sound("Ui", 80, 0.35, 0.1, { pitchMin = 0.98, pitchMax = 1.03, voices = 2, cooldown = 0.03 }),
	UiHover = sound("Ui", 30, 0.12, 0.08, { voices = 1, cooldown = 0.05 }),
	UiOpen = sound("Ui", 80, 0.4, 0.25, { voices = 1 }),
	UiClose = sound("Ui", 80, 0.35, 0.2, { voices = 1 }),
	UiError = sound("Ui", 82, 0.4, 0.3, { voices = 1, cooldown = 0.2 }),
	UiPlay = sound("Ui", 85, 0.6, 0.8, { voices = 1, cooldown = 0.5 }),
	UiEquip = sound("Ui", 81, 0.45, 0.3, { voices = 1 }),
	UiBuy = sound("Ui", 83, 0.5, 0.6, { voices = 1, cooldown = 0.2 }),
	UiClaim = sound("Ui", 84, 0.55, 1, { voices = 1, cooldown = 0.2 }),
	UiCount = sound("Ui", 40, 0.25, 0.08, { voices = 2, cooldown = 0.05 }),
	UiGoalDone = sound("Ui", 84, 0.55, 0.9, { voices = 1, cooldown = 0.5 }),
	PieceSnap = sound("Ui", 86, 0.65, 0.4, { pitchMin = 0.98, pitchMax = 1.03, voices = 2 }),
	KitDone = sound("Ui", 93, 0.8, 3, { voices = 1, cooldown = 1, duck = "Big" }),
	StarSlam = sound("Ui", 92, 0.75, 1.2, { voices = 3, cooldown = 0.1 }), -- pitch it up a little for each star
	Coins = sound("Ui", 87, 0.6, 1.8, { voices = 2, cooldown = 0.3 }),
	Mvp = sound("Ui", 93, 0.8, 3, { voices = 1, cooldown = 1, duck = "Big", like = "KitDone" }),
	PlaneStart = sound("Ui", 88, 0.6, 2, { voices = 1, cooldown = 0.6, like = "EngineOwn", likePitch = 0.9 }), -- the plane on the menu starts up
	NewBest = sound("Ui", 90, 0.65, 1, { voices = 2, cooldown = 0.15 }),
	LevelPick = sound("Ui", 89, 0.6, 1, { voices = 1, cooldown = 0.3 }),
	LevelUp = sound("Ui", 88, 0.6, 1.3, { voices = 1, cooldown = 1, duck = "Cue" }),
} :: { [string]: SoundDef }

-- Looping tracks. With no id, the fallback plays instead. Straight action-film music, no comedy (docs/SOUNDS.md).
Sounds.Music = {
	Menu = { id = "rbxassetid://1842923656", volume = 0.45, next = "Menu2" }, -- Syed picked these three (2026-12-30), they take turns: Halls Of Power
	Menu2 = { id = "rbxassetid://70604994196808", volume = 0.4, fallback = "Menu", next = "Menu3" }, -- Syed found it: Adventure Time (8-Bit), Zombie Commando (DistroKid on Roblox)
	Menu3 = { id = "rbxassetid://1847858233", volume = 0.45, fallback = "Menu", next = "Menu" }, -- Alert Message A
	Match = { id = "rbxassetid://1847681727", volume = 0.38 }, -- Syed approved: Motivating Forces A
	Finale = { id = "rbxassetid://1846614281", volume = 0.5, fallback = "Match" }, -- Syed approved: Save The World A
	Results = { id = "rbxassetid://1848189802", volume = 0.45, fallback = "Menu" }, -- Syed approved: High Society C
	ToyStore = { id = "rbxassetid://1842889775", volume = 0.4, fallback = "Match" }, -- Syed approved: Night Heist
	Bathroom = { id = "", volume = 0.4, fallback = "Match" },
	Museum = { id = "rbxassetid://1847858442", volume = 0.4, fallback = "Match" }, -- Syed approved: Invisible Shield A
	Boss = { id = "rbxassetid://1847792377", volume = 0.5, fallback = "Finale" }, -- Syed approved: Fight For Survival C
	FilmAttack = { id = "rbxassetid://1843530144", volume = 0.7, fallback = "Finale" }, -- Syed picked: Dark Omen. The raid
	FilmFinale = { id = "rbxassetid://1837823187", volume = 0.7, fallback = "FilmAttack" }, -- Syed picked: This Is the Hour. You strike back
	FilmDrone = { id = "rbxassetid://9044041042", volume = 0.6 }, -- Syed picked: Menacing Shadows A (2:06). Under Rook; never with FilmAttack
	FilmBox = { id = "rbxassetid://1840269204", volume = 0.6, fallback = "Results" }, -- Syed picked: The Music Box. Last shot of the ending
} :: { [string]: MusicDef }
Sounds.PhaseMusic = {
	Hangar = "Menu",
	Briefing = "Match",
	Warmup = "Match",
	Playing = "Match",
	Finale = "Finale",
	Results = "Results",
} :: { [string]: string }
Sounds.MapMusic = { ToyStore = "ToyStore", Bathroom = "Bathroom", Museum = "Museum" } :: { [string]: string } -- instead of Match

-- id, seconds the recording lasts, name. A recording longer than its slot is faded out.
Sounds.Picks = {
	EngineOwn = { 105643892285314, 8.9, "Custom V6 engine sound rev (version 2)" }, -- Syed picked
	EngineBoost = { 9114742802, 14.1, "Hair Dryer 3" },
	EngineOther = { 9114657257, 14.3, "Grass Trimmer 2" }, -- Syed picked
	RocketLoop = { 9119380593, 18.6, "Soldering From Sparklers 1" },
	TrainLoop = { 2367520566, 7.65, "Train Move Sound" }, -- Syed picked
	BoostStart = { 9126229267, 0.7, "Whoosh By Fast Airy Swooshing" },
	BoostEmpty = { 9117018196, 1.0, "Mouth Poof Blowing A Burst Of Air 13" },
	Roll = { 137665907743101, 1, "Dodge3" }, -- Syed picked
	BounceOwn = { 9120371080, 2, "Vehicle Door Bump Slamming Metal Door 6" }, -- Syed picked
	Bounce = { 9120371080, 2, "Vehicle Door Bump Slamming Metal Door 6" }, -- Syed picked
	CrashOwn = { 9117447963, 1.0, "Plastic Break Impact Plastic Window Thud 2" },
	FlyBy = { 9126229255, 1.2, "Whoosh By Fast Airy Swooshing" },
	Launch = { 90856500472439, 1.93, "a train take off" }, -- Syed picked
	GunOwn = { 116776351426986, 0.25, "PelletGunHit" }, -- Syed picked
	Gun = { 9116312491, 0.44, "Lip Pops Dry Plosive Short Snaps 2" }, -- Syed picked
	Whiz = { 9119137862, 0.82, "Silencer Dry 3" }, -- Syed picked
	RocketLaunch = { 105480408742150, 2.27, "Fire Rocket1" }, -- Syed picked
	RocketBoom = { 126799724964079, 3.62, "Crack1" }, -- Syed picked
	BandTwang = { 9126163554, 0.8, "Violin String Pluck Single Notes" },
	BandSnap = { 9125885829, 1.6, "Rubber Glove Snaps" },
	MarbleDrop = { 9114596112, 0.6, "Glass Clinks 11" },
	MarbleBoom = { 9114185963, 2.2, "Dropping Beads 3 (marbles)" },
	FireworkLaunch = { 9114447096, 5.9, "Fireworks Fast 1 (whistler)" },
	FireworkBoom = { 9114466793, 0.91, "Flash Bulb 2 (pop and crackle)" },
	PelletHit = { 9125759315, 0.6, "Plastic Switch Single Clicks" },
	PlaneHit = { 9125672726, 1.25, "Metal Impact Sledge Hammer Hits" }, -- Syed picked
	SmashCardboard = { 9113562807, 0.9, "Box Grab Department Store Type 10" },
	SmashCrockery = { 9117653229, 1.7, "Plate Break Concrete Floor 7" },
	SmashGlass = { 9114592829, 1.4, "Glass Breaks 11" },
	SmashPaper = { 9125903298, 1.3, "Scrapbook Large Ripped Apart" },
	SmashSqueak = { 9125994785, 0.5, "Squeaky toy" },
	SmashSpring = { 9113854411, 0.8, "Comic Boinks 2" },
	ToyPop = { 9113816567, 3.1, "Clock Mechanism 5 (broken gears, springs)" },
	BlimpPop = { 9125369608, 1.8, "Balloon Pops Snap Rubbery (deflate hiss)" },
	Cork = { 9119669065, 0.5, "Suction Pop 4 (thumb out of bottle)" },
	CorkHit = { 9113863766, 0.5, "Comic Tube Bounce 7" },
	ToyHit = { 9113133466, 0.6, "Anvil Hits Ringing Metal Clinks 4" },
	BaseHit = { 6962154328, 1, "Bullet Hit Concrete-2" }, -- Syed picked
	PillowHit = { 9113819357, 0.8, "Cloth Flap 5 (muffled whump)" },
	BaseStage = { 9113715812, 1.8, "Cans Fall Off Shelf Onto Floor 1" },
	KnockOut = { 9120257370, 3.9, "Trash Can Knock Over Metal Garbage Can 3" },
	HitMark = { 9119717950, 0.4, "Switch Clicks Metallic 7" },
	HitTaken = { 9117482548, 0.7, "Plastic Cup 28" },
	LowHealth = { 1839090417, 6, "Heart Beat OL" }, -- Syed picked
	RocketWarning = { 103170247521805, 2, "rocket sound" }, -- Syed picked
	PlaneBurst = { 107105111698066, 4, "Fire Burst" }, -- Syed picked
	DownOwn = { 9116547012, 4.1, "Metal Crash 9" }, -- Syed picked
	Takedown = { 140615626179933, 1, "Mine explosion: from the game Runker 51, replace before publishing" }, -- Syed picked
	Assist = { 9126073064, 1.1, "Synth Sparkle Tone Ding, short" },
	Streak = { 205020732, 2.5, "godlike" }, -- Syed picked
	MomentMedal = { 125093373997610, 1, "medal clip sound: probably from the app Medal, replace before publishing" }, -- Syed picked
	MomentStorm = { 937898383, 3, "killing spree" }, -- Syed picked
	Battery = { 9119834248, 0.7, "Synth Sparkle Tone 4" },
	PowerUp = { 9117886786, 2, "Power Up Sweeteners 17" },
	PowerMax = { 9116426026, 5.1, "Magic Transformation 7" },
	BaseAlarm = { 139859524926265, 4, "Instability Storm Alarm part 2" }, -- Syed picked
	BreakingTheirs = { 100622259488750, 3, "modded toc mission complete 3: from the game Ready or Not, replace before publishing" }, -- Syed picked
	BreakingOurs = { 105575035417432, 2, "retreat" }, -- Syed picked
	PillowsUp = { 9125639438, 1.2, "Magic Poofs Short Breathy Bursts" },
	JobComing = { 9120217120, 1.5, "Toy Phone Receiver Up And Down 15" },
	JobWon = { 1840084163, 2, "Gameshow positive sting" },
	JobLost = { 750116540, 3, "Mission Failed - We'll get them next time: from Call of Duty, Syed keeps it unless someone claims it" }, -- Syed picked
	JobNobody = { 9120797840, 0.9, "Wood Beam Impact Resonant Clunks 11" },
	DomePop = { 9113944476, 1.3, "Cork Pull 9" },
	Countdown = { 9119981262, 0.7, "Temple Blocks Impact 16" },
	SecretFound = { 9116421550, 1.5, "Magic Transformation 6" },
	MatchStart = { 116592858052712, 5, "LMS Starting Sound from Bite By Night: another Roblox game, replace before publishing" }, -- Syed picked
	FinaleStart = { 9113087812, 3.7, "Alarm Clock 4" },
	Win = { 1848264262, 6, "Big Top Playtime - Tag2" },
	Lose = { 9038903672, 7, "Trombone Sting 8" },
	Draw = { 1841186421, 3, "Round One (a)" },
	TrainWhistle = { 9120223374, 1.8, "Toy Train Whistle 14" },
	TrainPrize = { 9116394545, 1.43, "Magic Glows Chiming Hits 1" },
	Notice = { 9112752818, 0.7, "Bubble Wobble Comic Bloops 3" },
	PickupWeapon = { 9116287198, 0.7, "Light Switch Wall Plastic Flip On Off 20" },
	PickupGold = { 9125444738, 1.6, "Coins Drop 3 Inch Medallions" },
	PickupRepair = { 9117048315, 1.1, "Mustard Squirt 5" },
	UiTap = { 117649901456711, 1, "ui_button_click" }, -- Syed picked
	UiHover = { 15675032796, 0.13, "Roblox_UI_Small_Click" },
	UiOpen = { 9118103227, 1.0, "Record Sleeve Pulled Out Back In 9" },
	UiClose = { 9118107443, 1.0, "Record Sleeve Pulled Out Back In 16" },
	UiError = { 17208353912, 0.38, "Roblox GUI Negative" },
	UiPlay = { 15674975792, 1, "Roblox Whoosh 03" },
	UiEquip = { 9113957594, 0.5, "Crab Claw Smaller Snaps Plasticky 1" },
	UiBuy = { 10066947742, 1, "Roblox UI Purchase" },
	UiClaim = { 9126076118, 0.8, "Sparkle burst ding" },
	UiCount = { 9114064658, 0.5, "Dial Switch Twisting Sharp Ticking 5" },
	UiGoalDone = { 12222253, 1, "victory" },
	PieceSnap = { 9119716158, 0.5, "Cassette Deck Button Clicks 12" },
	KitDone = { 1845411858, 5, "Top Prize" },
	NewBest = { 9114873538, 1.0, "Ink Stamp Action 14" },
	LevelPick = { 9125724621, 1.1, "Paper Tear Fast Harsh Rip" },
	LevelUp = { 1841173394, 6, "Magical (a)" },
	-- missions, 2026-12-28; unheard
	StepDone = { 1844692556, 2, "Game Show fanfare" },
	BossWarning = { 9114402205, 1.2, "Dual Air Horns 2" },
	BossRoar = { 9114624343, 3, "Goblin Growl 2" },
	Stomp = { 9113480915, 1.1, "Body Fall Thud 2" },
	OpFail = { 750116540, 3, "Mission Failed - We'll get them next time: from Call of Duty, Syed keeps it unless someone claims it" }, -- Syed picked
	OpWin = { 1791973896, 3, "Mission Completed" }, -- Syed picked
	StarSlam = { 9117969687, 1.8, "Punch Kit Beefy Hit 2" },
	Coins = { 127645268874265, 2, "CoinTransfer_01" },
	FilmHit = { 9114224800, 4, "Earthquake Explosion 2 (goes on longer: faded)" }, -- Syed picked
	FilmRadio = { 9119588836, 0.3, "provisional, film shortlist: radio static" },
} :: { [string]: { any } }
Sounds.LoopParts = { -- without the switching on and off
	EngineOwn = { 1.5, 7.5 },
	EngineOther = { 3, 11 },
	EngineBoost = { 3, 11 },
	RocketLoop = { 2, 16 },
	TrainLoop = { 1, 7 },
} :: { [string]: { number } }
for name, pick in Sounds.Picks do
	local def = Sounds.List[name]
	def.id = "rbxassetid://" .. string.format("%d", pick[1])
	if def.length > 0 then
		def.length = math.min(pick[2], math.max(def.length * 1.5, def.length + 0.3))
	end
	def.loop = Sounds.LoopParts[name]
end

return Sounds
