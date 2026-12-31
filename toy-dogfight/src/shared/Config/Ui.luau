--!strict
-- Every time, place and line of text on screen (colours and fonts: Theme). Sizes are design units: the screen is always at least 520 units
-- high (a phone) and 720 on a desktop, so 16 units is about 11 px on the smallest phone. Never go below `Text.tiny`.
local rgb = Color3.fromRGB

export type Step = { id: string, time: number, touch: string, mouse: string, gamepad: string }

local Theme = require(script.Parent.Theme)

-- The rules, jobs and hints of a mission have their own words in Config/Missions; what is here is only how they read per device.
-- In flight every line is at most six words.

return {
	Title = { "POCKET", "AIR FORCE" }, -- the menu shows it until the logo is there; src/first/Loading has its own copy

	-- the look lives in Config/Theme
	Color = Theme.Hud,
	Team = Theme.Team,
	TeamContrast = Theme.TeamContrast,
	Font = Theme.Font,
	Text = Theme.Text,

	Scale = {
		phoneHeight = 520, -- design height below this many pixels
		deskHeight = 720, -- and above this one; in between 1 unit = 1 pixel
		minWidth = 900,
		small = 600, -- lower than this many units: the layout for a phone
		settle = 0.12, -- seconds a new size must last before a screen is built for it
		max = 2.2,
	},
	Touch = 62, -- smallest touch target in units: 44 px on a 375 px high phone
	MoreFrom = 5, -- missions flown before the menu shows more than Coins and Stars (medals, secrets)
	SecretsLevel = 4, -- the SECRETS tab and everything that mentions it: one thing less to wonder about before that
	TopLeft = 176, -- units at the top left that belong to Roblox's own buttons
	TopBar = 58, -- and how far down they reach, in pixels

	Time = {
		fast = 0.12,
		normal = 0.22,
		slow = 0.45,
		banner = 1.5, -- seconds each
		bannerPhone = 1, -- a kill or an assist on a phone
		burst = 0.9, -- a plane you took down bursts, POP!, for this long; only then the banner
		callout = { 1.5, 1.7, 2 }, -- a skill callout, by size
		calloutMost = 2, -- and none longer than this, whatever joins it
		read = 0.8, -- news on screen for less than this was not read
		merge = 1.2, -- things you did within this many seconds become one callout
		beatMoment = 1.1, -- seconds into the end beat: the moment of the match joins the winner's name
		hitLit = 1.5, -- ROLL stays lit after a hit
		drain = 0.3, -- lost health running out of the bar
		feed = 3.5, -- lines of who got whom
		count = 1.1, -- one number counting up
		turn = 22, -- degrees per second of a plane on its stand
		hitArc = 1.1,
	},

	Hud = {
		hurt = { share = 0.3, edge = 0.05, clear = 0.78, breath = 0.4, seconds = 2.4 }, -- red edges: from this share of health, share of the screen wide
		markRange = 220, -- names over enemies
		friendRange = 320,
		leadRange = 170,
		leadCone = 20, -- degrees
		arrowInset = 74, -- units from the edge
		thumbLeft = 360, -- and up to here from the left: the stick and the speed lever
		thumbs = Vector2.new(240, 300), -- on touch an edge marker stays this far from the right and from the bottom
		pinTop = 290, -- a marker's pin stands above its thing only below this line: over it are the bars and the news
		gate = Vector2.new(26, 36), -- studs of a doorway the "through here" frame covers
		gateSmall = 46, -- units it is wide at least, and at most
		gateLarge = 150,
		goalNear = 45, -- studs: in a mission the arrow goes when you are this near
		goalHide = 75, -- studs: this near their base you do not need the arrow to it
		flash = 0.35, -- seconds a base bar flashes when it is hit
		breaking = 0.25, -- share of a base: its bar glows and pulses
		fly = 0.75, -- seconds the little fort takes from a shot-down plane up to its bar
	},

	-- Units from the bottom right corner of the safe area to the middle of each button
	TouchButtons = {
		fire = { x = 104, y = 116, size = 136 },
		boost = { x = 232, y = 70, size = 96 },
		special = { x = 232, y = 186, size = 96 },
		lock = { x = 340, y = 128, size = 96 },
	},
	Stick = { zone = 0.45, size = 168, knob = 74, home = Vector2.new(140, 136) }, -- home: from the bottom left
	-- The speed lever: middle of its foot, from the bottom left, clear of the stick at rest
	Lever = { x = 284, y = 40, w = 62, h = 196, handle = 40 },
	RollButton = { x = 116, y = 262, w = 150, h = 62, matches = 1, missions = 2 }, -- after this many finished battles or missions; its place stays empty until then

	-- Skill callouts (docs/POLISH.md, B). `size` 1-3 is how loud, `rank` decides which one is the headline when several land
	Moments = {
		ko = { text = "BASE SMASHED", size = 3, rank = 100 },
		storm = { text = "HOUSE STORM", size = 3, rank = 90 },
		triple = { text = "TRIPLE DOWN", size = 2, rank = 80 },
		payback = { text = "PAYBACK", size = 2, rank = 75 },
		wrecker = { text = "HOUSE WRECKER", size = 2, rank = 74 },
		saved = { text = "JUST IN TIME", size = 2, rank = 73 },
		last = { text = "LAST SECOND", size = 2, rank = 72 },
		double = { text = "DOUBLE DOWN", size = 1, rank = 70 },
		ender = { text = "STREAK ENDED", size = 1, rank = 60 },
		thread = { text = "BY A THREAD", size = 1, rank = 55 },
		wingmates = { text = "WINGMATES", size = 1, rank = 50 },
		slipped = { text = "SLIPPED IT!", size = 2, rank = 62 },
		-- these two come from Threat on this screen, not from the server
		overshot = { text = "OVERSHOT!", size = 2, rank = 63 },
		lost = { text = "LOST THEM!", size = 1, rank = 40 },
	} :: { [string]: { text: string, size: number, rank: number } },
	Callout = { desk = { 44, 52, 62 }, phone = { 36, 42, 48 } }, -- letter height by size

	-- What each mastery rank adds to the plane
	Mastery = { "Stripe", "Bronze plate", "Trail tint", "Gold plate", "Gold wing tips" },

	-- A fight (client/Warnings): one warning at a time
	Fight = {
		missile = "MISSILE!",
		roll = "ROLL!", -- it is near enough to be shaken off
		turn = "TURN HARD!", -- no roll to use
		behind = "BEHIND YOU!",
		slow = "SLOW DOWN!",
		pop = "POP!",
		full = "Boost full!", -- under OVERSHOT! and SLIPPED IT!
		hot = { rgb(255, 150, 70), rgb(216, 66, 40), rgb(255, 224, 186) },
		grey = { rgb(150, 160, 178), rgb(92, 102, 122) }, -- their lock lets go
		under = 0.715, -- share of the screen height where the warning begins: below your plane
		ringNear = 120, -- units: the thin ring, a missile at Roll.shake
		ringFar = 330, -- three times as far away and more
		popAfter = 0.25, -- the burst first
		popTime = 0.65,
		popUp = 64, -- units above it
		loud = 6, -- banners from this priority up come between your own lines in a fight; the others wait for the end of it
		hits = 1.5, -- seconds their health bar stays after your last hit
		hide = 0.18, -- seconds in which job line, base marker and other names leave when a fight starts
		back = 0.9, -- and in which they come back
	},

	Through = "THIS WAY", -- the marker stands in a doorway on the way to its goal
	-- Team jobs while they run; what each is called and how it ends is in Missions.Jobs
	Job = {
		home = "Fly it home!", -- you carry it
		throw = "Fire it at their base!", -- the train's firework: it goes to them
		guard = "Guard your friend!", -- a friend carries it
		thief = "Stop the thief!", -- they have the plan
		stop = "Stop them! Get it back!",
		pilot = "Save the pilot!", -- the jar is broken
		pips = 8, -- toaster: slices landed. Boats: the half on the left is yours
		slice = Color3.fromRGB(255, 206, 128),
	},

	Briefing = { twist = 1.2, time = 2.5, least = 0.6, long = 14, lost = 1.5 }, -- seconds: longer with a twist to read; with the map there; before a tap skips it; longest wait for a map; a film that ended without a word
	SeatKept = "Your seat was kept free. Tap PLAY when ready", -- the server's own words when somebody was away for too long
	-- In a mission (client/Controllers/Mission)
	Mission = {
		hold = "GUARD IT!", -- the last part of a step: stay and guard
		open = "OPEN!", -- at the end of the boss's bar
		shut = "CRACK IT!", -- as the sign on the boss
		shutColor = Color3.fromRGB(112, 120, 126),
		speaker = "GENERAL ROOK",
		waiting = "They are choosing. You fly next!", -- sat down while the squad looks at its results
		late = "You came late. It still counts!", -- and at the coins:
		noCoins = "COINS NEXT TIME!",
		out = "NO PLANES LEFT. CHEER THEM ON!",
		line = 3.2, -- seconds a line of the General stays
		quiet = 3, -- none that long after a new sentence
		hurry = 20, -- the clock turns red
		callTime = 3,
		callRest = 4,
		callOpen = 3, -- seconds the calls stay open for a gamepad that does nothing
		callPad = "D-PAD:  LEFT = NEXT   RIGHT = SAY IT",
		calls = {
			{ id = "help", text = "HELP!", icon = "help" },
			{ id = "follow", text = "FOLLOW ME!", icon = "follow" },
			{ id = "nice", text = "NICE!", icon = "nice" },
			{ id = "thanks", text = "THANKS!", icon = "thanks" },
		},
	},
	-- The end screen (docs/OPS.md 8): seconds at which each beat begins, and from when the big button works
	Ending = {
		beats = { 0, 2, 4, 6, 8, 10 },
		press = 3,
		offer = { op = "rubberduck", plane = "talon", text = "FLY THE TALON-7 NEXT, FREE" }, -- after this mission is won: the free try of a plane, once a day like every other
		battle = { key = "SawBattle", title = "BATTLE: 6 V 6", text = "Red or blue, in the whole house" }, -- shown once, when every mission is won
	},
	NextPlanes = { "talon", "manta", "arrow" }, -- what the menu saves for, in this order; then the cheapest one missing
	-- Why somebody is the MVP: the first line that is true, with how many. Broke: ids of Config/Ops targets
	Why = {
		brought = { key = { "Brought the key home", "Brought the key home" }, pilot = { "Saved a pilot", "Saved %d pilots" }, egg = { "Saved the egg", "Saved the egg" } },
		order = { "core", "collar", "hull", "mast", "gate", "cannon", "turret", "alarm", "light", "boat" },
		broke = {
			core = { "Destroyed the core", "Destroyed the core" },
			collar = { "Broke the T-Rex's collar", "Broke %d collars" },
			hull = { "Sank The Black Tide", "Sank The Black Tide" },
			mast = { "Knocked down the mast", "Knocked down the mast" },
			gate = { "Broke the gate", "Broke the gate" },
			cannon = { "Destroyed a cannon", "Destroyed %d cannons" },
			turret = { "Destroyed a turret", "Destroyed %d turrets" },
			alarm = { "Broke an alarm", "Broke %d alarms" },
			light = { "Broke a searchlight", "Broke %d searchlights" },
			boat = { "Sank a gunboat", "Sank %d gunboats" },
		},
		golden = { "Found the golden toy", "Found the golden toy" },
		kills = { "Shot down a plane", "Shot down %d planes" },
		smashed = { "Smashed one thing", "Smashed %d things" },
	},
	-- Results tiles: which number, what to call it, how much one of it is worth when choosing your best
	Stats = {
		{ key = "kills", record = "downs", label = "shot down", headline = "SHOT DOWN", weight = 100 },
		{ key = "base", record = "base", label = "off their base", headline = "BASE DAMAGE", suffix = "%", weight = 30 },
		{ key = "smashed", record = "", label = "things smashed", headline = "SMASHED", weight = 18 },
		{ key = "toys", record = "", label = "targets destroyed", headline = "TARGETS DESTROYED", weight = 60 },
		{ key = "jobs", record = "", label = "jobs helped", headline = "JOBS HELPED", weight = 110 },
	} :: { { key: string, record: string, label: string, headline: string, suffix: string?, weight: number } },
	Titles = { -- why you got it
		["Base basher"] = "Most damage to their base",
		["House wrecker"] = "Most things smashed",
		["Best helper"] = "Most assists",
		["Hard to hit"] = "Fewest times down",
		["Door guard"] = "Most downs near your base",
		["Rocket dodger"] = "Most rockets shaken off",
		["Ace"] = "Most planes shot down",
		["Good flying"] = "See you up there",
	} :: { [string]: string },

	Special = {
		rocket = { name = "Bottle rocket", short = "MISSILE" },
		duck = { name = "Quackers", short = "QUACKERS" },
		swarm = { name = "Angry bees", short = "BEES" },
		lolly = { name = "Ice lolly", short = "LOLLY" },
		party = { name = "Party bomb", short = "PARTY" },
		pickle = { name = "The Big Pickle", short = "PICKLE" },
		pudding = { name = "Pudding bomb", short = "PUDDING" },
		band = { name = "Rubber bands", short = "BANDS" },
		marble = { name = "Marble bomb", short = "MARBLE" },
		firework = { name = "Big firework", short = "FIREWORK" },
		glue = { name = "Glue", short = "GLUE" },
		pellet = { name = "Pellets", short = "PELLETS" },
	} :: { [string]: { name: string, short: string } },

	-- share of the standard Roblox chat window, top left in flight
	Chat = { desk = Vector2.new(0.75, 0.55), touch = Vector2.new(0.65, 0.5) },

	Keys = {
		mouse = { fire = "CLICK", boost = "SHIFT", brake = "S S", special = "F", lock = "R", roll = "Q  E", speed = "W  S", menu = "M" },
		gamepad = { fire = "RT", boost = "A", brake = "B", special = "X", lock = "LT", roll = "LB  RB", speed = "R STICK", menu = "BACK" },
	},

	-- The first flight: two prompts; seconds after which each goes by itself
	Tutorial = {
		beat = 4, -- seconds a prompt of the very first flight stays (Ops.FirstFlight)
		boostStep = 2, -- of the first mission: BOOST comes, this many seconds after the step has begun
		boostAfter = 2,
		missileStep = 3, -- MISSILE comes by now even if its moment was missed
		steps = {
			{ id = "steer", time = 6, touch = "Drag to steer", mouse = "Move the mouse to steer", gamepad = "Left stick to steer" },
			{ id = "fire", time = 12, touch = "Hold FIRE!", mouse = "Hold click to fire!", gamepad = "Hold RT to fire!" },
		} :: { Step },
		steer = 1, -- seconds of steering that are enough
	},
	-- Shown once each, ever, the first time it is any use
	Hints = {
		lock = { touch = "Tap LOCK!", mouse = "Press R to LOCK!", gamepad = "LT to LOCK!" },
		missile = { touch = "Tap MISSILE!", mouse = "Press F: missile!", gamepad = "Press X: missile!" },
		boost = { touch = "Hold BOOST!", mouse = "Hold SHIFT to boost!", gamepad = "Hold A to boost!" },
		battery = { touch = "Grab batteries!", mouse = "Grab batteries!", gamepad = "Grab batteries!" },
		roll = { touch = "Tap ROLL to dodge!", mouse = "Press Q or E to dodge!", gamepad = "Bumpers to dodge!" },
		brake = { touch = "Flick down to brake!", mouse = "Tap S twice to brake!", gamepad = "Press B to brake!" }, -- somebody sits behind you
		job = { touch = "Follow the marker!", mouse = "Follow the marker!", gamepad = "Follow the marker!" }, -- the first team job is on
	} :: { [string]: { touch: string, mouse: string, gamepad: string } },
	HintTime = 4,
	BatteryNear = 130, -- studs: the first bundle this near gets its hint

	Reward = {
		finish = "Match finished",
		secret = "House secret",
		win = "Victory",
		draw = "A draw",
		down = "Shoot-downs",
		assist = "Assists",
		toy = "Targets destroyed",
		basePercent = "Base damage",
		jobWin = "Team jobs won",
		ko = "Base smashed",
		drop = "Wreck coins",
		friends = "Flying with friends",
		mastery = "Plane mastery",
		level = "New level",
		tutorial = "Flight school",
		actions = "In the fight",
	} :: { [string]: string },

	Settings = {
		-- key, label, kind, default. Keys are what ctx.Settings.get(key) takes.
		{ key = "Sensitivity", label = "Steering speed", kind = "slider", default = 0.5, group = "Flying" },
		{ key = "InvertY", label = "Pull back to climb", kind = "switch", default = true, group = "Flying" },
		{ key = "LineUp", label = "Help me line up", kind = "switch", default = true, group = "Flying" },
		{ key = "WallHelp", label = "Help me miss walls", kind = "switch", default = true, group = "Flying" },
		-- its default is set per device: Missions.Controls.autoFire
		{ key = "AutoFire", label = "Shoot when locked", kind = "switch", default = true, group = "Flying" },
		{ key = "ReduceShake", label = "Less camera shake", kind = "switch", default = false, group = "Comfort" },
		{ key = "vibration", label = "Vibration", kind = "switch", default = true, group = "Comfort" },
		{ key = "HighContrast", label = "High contrast markers", kind = "switch", default = false, group = "Comfort" },
		{ key = "Quality", label = "Picture quality", kind = "choice", default = "Auto", options = { "Auto", "Low", "Medium", "High" }, group = "Comfort" },
		{ key = "Music", label = "Music", kind = "slider", default = 0.6, group = "Sound" },
		{ key = "Sfx", label = "Sounds", kind = "slider", default = 0.8, group = "Sound" },
	} :: { { key: string, label: string, kind: string, default: any, group: string, options: { string }? } },

	-- The loading page (src/first draws it, client/Fetch says how far it is). Seconds; the clock runs from the first line of the client
	Loading = {
		longest = 11, -- then it goes, whatever is missing
		light = 5, -- the camera has stood so long where the page opens, its lamps on: Roblox lights a place only when the camera is there (Studio: 1 s at graphics 21, 4-5 on Automatic)
		film = 6, -- so long before that the set of the first film is begun at the latest
		late = 1, -- if that film hangs, or anything breaks, the page goes so long after its time
		fade = 0.9, -- the first film begins so long after the page was told to go: it fades for so long (src/first/Loading)
		pictures = 3, -- after the shapes: at most so long for the pictures of a SurfaceAppearance
		calm = 0.25, -- nothing on its way for so long: all is here
		cover = 1, -- a film later in the game: at most so long in the dark
		look = 0.15,
		tip = 3.5,
	},
	Tips = {
		"Smash their base before they smash yours.",
		"Every shot-down plane hurts their base.",
		"Batteries fill your POWER. More POWER, bigger bangs.",
		"Fly right through the cereal. It costs you nothing.",
		"Hits on a base count double in the last minute.",
		"A POWER you have reached is yours for the match.",
		"Far behind? Pillows pop up to protect your base.",
	},
}
