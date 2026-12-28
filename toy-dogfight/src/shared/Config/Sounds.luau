--!strict
-- Every sound in the game. Briefs for each slot: docs/SOUNDS.md.
-- An id stays "" until Syed has listened to it and said yes. "" is silent and costs nothing.
-- An approved id is written as "rbxassetid://<number>".

export type SoundDef = {
	id: string,
	volume: number, -- 0..1, before the bus
	pitchMin: number, -- playback speed, picked at random between the two
	pitchMax: number,
	length: number, -- seconds the voice is held at normal pitch: set it to the asset's real length. Loops ignore it
	bus: string, -- a key of Buses
	priority: number, -- 0..100, higher steals a voice from lower
	voices: number, -- how many of this sound may overlap
	cooldown: number, -- seconds before the same sound may start again
	range: string, -- a key of Ranges, used when played at a position
	duck: string?, -- a key of Ducks: what gets quieter while this plays
}
export type MusicDef = { id: string, volume: number, fallback: string? }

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

-- Volume of each bus at full settings. "Sfx" is the player's one effects slider: it scales every bus but Music.
Sounds.Buses = {
	Music = 0.5,
	Engines = 0.55,
	World = 0.85,
	Ui = 0.7,
	Alerts = 1,
} :: { [string]: number }

-- Studs. Full volume up to min, silent and not even started beyond max.
Sounds.Ranges = {
	Close = { min = 15, max = 220 },
	Room = { min = 30, max = 450 },
	House = { min = 70, max = 1100 },
} :: { [string]: { min: number, max: number } }

-- Multipliers on other buses while a cue plays.
Sounds.Ducks = {
	Warning = { Music = 0.45, Engines = 0.5, World = 0.8 },
	Cue = { Music = 0.35, Engines = 0.6, World = 0.75 },
	Big = { Music = 0.12, Engines = 0.4, World = 0.6 },
} :: { [string]: { [string]: number } }
Sounds.DuckAttack = 0.06 -- seconds to go down
Sounds.DuckRelease = 0.5 -- seconds to come back

Sounds.Engine = {
	ownPitch = { 0.8, 1.35 }, -- at speed 0 and at full boost speed
	otherPitch = { 0.75, 1.25 },
	ownVolume = { 0.55, 1 },
	otherVolume = { 0.6, 1 },
	boostPitch = 1.08, -- extra, while boosting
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
Sounds.RoomEvents = { steam = "KettleOn", fan = "FanOn", door = "DoorOpen" } :: { [string]: string } -- by `kind` of the RoomEvent
Sounds.LowHealth = 0.35 -- same share as the smoke in Config.Combat
Sounds.CountdownWarmup = 3
Sounds.CountdownFinale = 10

-- First entry whose key is found in the weapon id (lower case) wins. The last is the default.
Sounds.Weapons = {
	{ key = "firework", fire = "FireworkLaunch", own = "FireworkLaunch", boom = "FireworkBoom" },
	{ key = "rocket", fire = "RocketLaunch", own = "RocketLaunch", boom = "RocketBoom" },
	{ key = "band", fire = "BandTwang", own = "BandTwang", boom = "BandSnap" },
	{ key = "marble", fire = "MarbleDrop", own = "MarbleDrop", boom = "MarbleBoom" },
	{ key = "tack", fire = "TackDrop", own = "TackDrop", boom = "TackPop" },
	{ key = "mine", fire = "TackDrop", own = "TackDrop", boom = "TackPop" },
	{ key = "", fire = "Gun", own = "GunOwn", boom = "" },
}

Sounds.List = {
	-- Engines and loops
	EngineOwn = sound("Engines", 100, 0.5, 0),
	EngineBoost = sound("Engines", 95, 0.45, 0),
	EngineOther = sound("Engines", 40, 0.6, 0, { range = "Room" }),
	RocketLoop = sound("World", 60, 0.5, 0, { range = "Room" }),
	TrainLoop = sound("World", 45, 0.6, 0, { range = "House" }),
	SteamLoop = sound("World", 30, 0.4, 0, { range = "Room" }),
	FanLoop = sound("World", 30, 0.4, 0, { range = "Room" }),
	WindLoop = sound("World", 30, 0.5, 0, { range = "Room" }),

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
	TackDrop = sound("World", 45, 0.45, 0.4, { pitchMin = 0.95, pitchMax = 1.1, range = "Close" }),
	TackPop = sound("World", 55, 0.65, 0.4, { pitchMin = 0.95, pitchMax = 1.08 }),
	FireworkLaunch = sound("World", 75, 0.75, 1.2, { cooldown = 0.2, range = "House" }),
	FireworkBoom = sound("World", 85, 0.95, 2.2, { voices = 1, cooldown = 0.3, range = "House", duck = "Cue" }),
	PelletHit = sound("World", 8, 0.3, 0.12, { pitchMin = 0.85, pitchMax = 1.2, voices = 3, cooldown = 0.05, range = "Close" }),
	PlaneHit = sound("World", 22, 0.4, 0.15, { pitchMin = 0.92, pitchMax = 1.12, voices = 3, cooldown = 0.04, range = "Close" }),

	-- Fight feedback for you
	HitMark = sound("Alerts", 72, 0.4, 0.12, { pitchMin = 0.98, pitchMax = 1.04, voices = 3, cooldown = 0.04 }),
	HitTaken = sound("Alerts", 78, 0.5, 0.25, { pitchMin = 0.94, pitchMax = 1.06, cooldown = 0.08 }),
	LowHealth = sound("Alerts", 82, 0.5, 0.8, { voices = 1, cooldown = 4 }),
	RocketWarning = sound("Alerts", 98, 0.6, 0.12, { cooldown = 0.08, duck = "Warning" }),
	PlaneBurst = sound("World", 66, 0.75, 1.2, { pitchMin = 0.93, pitchMax = 1.07, voices = 3 }),
	DownOwn = sound("Alerts", 90, 0.7, 1.2, { voices = 1, cooldown = 1, duck = "Cue" }),
	Takedown = sound("Alerts", 86, 0.65, 0.7, { cooldown = 0.1, duck = "Cue" }),
	Assist = sound("Alerts", 74, 0.45, 0.4, { voices = 1, cooldown = 0.2 }),
	Streak = sound("Alerts", 84, 0.6, 1, { voices = 1, cooldown = 0.5 }),

	-- Match
	CaptureOurs = sound("Alerts", 92, 0.75, 1.3, { cooldown = 0.4, duck = "Cue" }),
	CaptureTheirs = sound("Alerts", 91, 0.65, 1, { cooldown = 0.4, duck = "Cue" }),
	Countdown = sound("Alerts", 88, 0.5, 0.15, { voices = 1, cooldown = 0.3 }),
	MatchStart = sound("Alerts", 95, 0.75, 1.5, { voices = 1, cooldown = 2, duck = "Big" }),
	FinaleStart = sound("Alerts", 97, 0.85, 2, { voices = 1, cooldown = 2, duck = "Big" }),
	Win = sound("Alerts", 97, 0.8, 4, { voices = 1, cooldown = 3, duck = "Big" }),
	Lose = sound("Alerts", 97, 0.65, 3, { voices = 1, cooldown = 3, duck = "Big" }),
	Draw = sound("Alerts", 97, 0.65, 2.5, { voices = 1, cooldown = 3, duck = "Big" }),
	TrainWhistle = sound("Alerts", 89, 0.65, 1.8, { voices = 1, cooldown = 2, duck = "Cue" }),
	TrainPrize = sound("Alerts", 87, 0.6, 1, { voices = 1, cooldown = 1 }),
	Notice = sound("Alerts", 60, 0.35, 0.4, { voices = 1, cooldown = 0.5 }),

	-- Pickups
	PickupWeapon = sound("Alerts", 76, 0.5, 0.5, { voices = 1, cooldown = 0.1 }),
	PickupRepair = sound("Alerts", 76, 0.5, 0.6, { voices = 1, cooldown = 0.1 }),
	PartsGrab = sound("Alerts", 70, 0.45, 0.35, { pitchMin = 0.96, pitchMax = 1.12, voices = 3, cooldown = 0.06 }),

	-- House changes
	KettleOn = sound("World", 48, 0.5, 1.5, { voices = 1, cooldown = 1 }),
	FanOn = sound("World", 48, 0.5, 1, { voices = 1, cooldown = 1 }),
	DoorOpen = sound("World", 48, 0.6, 1.3, { voices = 1, cooldown = 1 }),
	RoomEventOff = sound("World", 28, 0.35, 0.6, { voices = 1, cooldown = 1 }),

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
	LevelUp = sound("Ui", 88, 0.6, 1.3, { voices = 1, cooldown = 1, duck = "Cue" }),
} :: { [string]: SoundDef }

-- Looping tracks. With no id, the fallback plays instead, so one approved track already covers a match.
Sounds.Music = {
	Menu = { id = "", volume = 0.5 },
	Match = { id = "", volume = 0.4 },
	Finale = { id = "", volume = 0.55, fallback = "Match" },
	Results = { id = "", volume = 0.45, fallback = "Menu" },
} :: { [string]: MusicDef }
Sounds.PhaseMusic = { Warmup = "Match", Playing = "Match", Finale = "Finale", Results = "Results" } :: { [string]: string }

return Sounds
