--!strict
-- Every colour, size, time and line of text on screen. Sizes are design units: the screen is always at least 520 units
-- high (a phone) and 720 on a desktop, so 16 units is about 11 px on the smallest phone. Never go below `Text.tiny`.
local rgb = Color3.fromRGB

export type Step = { id: string, touch: string, mouse: string, gamepad: string }

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"

local GOAL = "Shoot planes, light rooms. Top score wins!"

return {
	Title = { "TOY", "DOGFIGHT" }, -- working title: Syed picks the final name

	Color = {
		ink = rgb(9, 15, 28), -- darkest navy: page background
		navy = rgb(18, 30, 54),
		navyUp = rgb(29, 46, 79), -- raised surfaces
		navyLine = rgb(74, 98, 142), -- hairlines on navy
		cream = rgb(248, 240, 222), -- card stock
		creamDown = rgb(232, 219, 192),
		paperInk = rgb(24, 34, 56), -- text on card
		paperMute = rgb(98, 98, 108),
		paperLine = rgb(206, 190, 158),
		light = rgb(252, 249, 240), -- text on navy
		mute = rgb(172, 186, 212),
		brass = rgb(233, 178, 76),
		brassUp = rgb(255, 220, 138),
		brassDown = rgb(136, 88, 26),
		good = rgb(74, 170, 104),
		goodUp = rgb(142, 220, 150),
		warn = rgb(255, 126, 58),
		dark = rgb(108, 116, 134), -- nobody's room
	},
	-- [0] nobody, [1] Red, [2] Blue. Red is always a square mark, Blue a round one.
	Team = {
		[0] = { name = "Nobody", main = rgb(150, 158, 176), up = rgb(196, 202, 216), down = rgb(84, 92, 112) },
		[1] = { name = "Red", main = rgb(222, 50, 50), up = rgb(255, 104, 88), down = rgb(134, 20, 28) },
		[2] = { name = "Blue", main = rgb(32, 108, 226), up = rgb(104, 174, 255), down = rgb(18, 58, 134) },
	},
	-- Used instead when "High contrast markers" is on
	TeamContrast = {
		[0] = { name = "Nobody", main = rgb(235, 235, 235), up = rgb(255, 255, 255), down = rgb(40, 40, 40) },
		[1] = { name = "Red", main = rgb(255, 84, 0), up = rgb(255, 146, 60), down = rgb(110, 26, 0) },
		[2] = { name = "Blue", main = rgb(0, 176, 255), up = rgb(110, 220, 255), down = rgb(0, 44, 110) },
	},

	Font = {
		display = { OSWALD, Enum.FontWeight.Bold },
		head = { OSWALD, Enum.FontWeight.SemiBold },
		number = { OSWALD, Enum.FontWeight.SemiBold },
		body = { MONTSERRAT, Enum.FontWeight.SemiBold },
		strong = { MONTSERRAT, Enum.FontWeight.ExtraBold },
	} :: { [string]: { any } },
	Text = { tiny = 14, small = 16, body = 18, big = 22, head = 28, title = 40, huge = 64 },

	Scale = {
		phoneHeight = 520, -- design height below this many pixels
		deskHeight = 720, -- and above this one; in between 1 unit = 1 pixel
		minWidth = 900,
		max = 2.2,
	},
	Touch = 62, -- smallest touch target in units: 44 px on a 375 px high phone
	TopLeft = 176, -- units at the top left that belong to Roblox's own buttons

	Time = {
		fast = 0.12,
		normal = 0.22,
		slow = 0.45,
		banner = 1.5, -- seconds each
		bannerPhone = 1, -- a kill or an assist on a phone
		callout = { 1.5, 1.7, 2 }, -- a skill callout, by size
		merge = 1.2, -- things you did within this many seconds become one callout
		beatMoment = 1.1, -- seconds into the end beat: the moment of the match joins the winner's name
		hitLit = 1.5, -- ROLL stays lit after a hit
		drain = 0.3, -- lost health running out of the bar
		feed = 5,
		results = { 7, 5 }, -- seconds on "your haul", then on "everyone"
		count = 1.1, -- one number counting up
		snap = 0.5, -- a kit piece flying to its place
		turn = 22, -- degrees per second of a plane on its stand
		hitArc = 1.1,
	},

	Hud = {
		markRange = 220, -- names over enemies
		friendRange = 320,
		leadRange = 170,
		leadCone = 20, -- degrees
		closeGap = 40, -- points behind: one more room could still win it
		arrowInset = 74, -- units from the edge
		streakFrom = 3,
		goalTime = 30, -- the aim of the game stays under the score this long at the start of a match
	},

	-- Units from the bottom right corner of the safe area to the middle of each button
	TouchButtons = {
		fire = { x = 104, y = 116, size = 136 },
		boost = { x = 232, y = 70, size = 96 },
		special = { x = 232, y = 186, size = 96 },
		lock = { x = 340, y = 122, size = 96 },
	},
	Stick = { zone = 0.45, size = 168, knob = 74, home = Vector2.new(140, 136) }, -- home: from the bottom left
	-- The speed lever: middle of its foot, from the bottom left, clear of the stick at rest
	Lever = { x = 284, y = 40, w = 62, h = 196, handle = 40 },
	RollButton = { x = 116, y = 262, w = 150, h = 62 }, -- always there, clear of FIRE

	-- Skill callouts (docs/POLISH.md, B). `size` 1-3 is how loud, `rank` decides which one is the headline when several land
	Moments = {
		storm = { text = "HOUSE STORM", size = 3, rank = 90 },
		triple = { text = "TRIPLE DOWN", size = 2, rank = 80 },
		payback = { text = "PAYBACK", size = 2, rank = 75 },
		last = { text = "LAST SECOND", size = 2, rank = 72 },
		double = { text = "DOUBLE DOWN", size = 1, rank = 70 },
		ender = { text = "STREAK ENDED", size = 1, rank = 60 },
		thread = { text = "BY A THREAD", size = 1, rank = 55 },
		wingmates = { text = "WINGMATES", size = 1, rank = 50 },
		slipped = { text = "SLIPPED IT!", size = 1, rank = 30 },
	} :: { [string]: { text: string, size: number, rank: number } },
	Callout = { desk = { 44, 52, 62 }, phone = { 36, 42, 48 } }, -- letter height by size

	-- One a match, at two minutes
	Surprises = {
		blackout = { name = "BLACKOUT", line = "Follow the glow", up = rgb(226, 238, 255), down = rgb(120, 158, 236) },
		golden = { name = "GOLDEN ROOM", line = "One room scores triple", up = rgb(255, 240, 184), down = rgb(240, 176, 52) },
		rockets = { name = "ROCKET RUSH", line = "Rockets for everyone", up = rgb(255, 222, 170), down = rgb(255, 118, 58) },
	} :: { [string]: { name: string, line: string, up: Color3, down: Color3 } },

	-- What each mastery rank adds to the plane
	Mastery = { "Stripe", "Bronze plate", "Trail tint", "Gold plate", "Gold wing tips" },

	-- Results tiles: which number, what to call it, how much one of it is worth when choosing your best
	Stats = {
		{ key = "kills", record = "downs", label = "shot down", headline = "SHOT DOWN", weight = 100 },
		{ key = "captures", record = "captures", label = "rooms turned", headline = "ROOMS TURNED", weight = 120 },
		{ key = "assists", record = "", label = "assists", headline = "ASSISTS", weight = 50 },
		{ key = "damage", record = "damage", label = "damage", headline = "DAMAGE", weight = 0.4 },
		{ key = "streak", record = "streak", label = "in a row", headline = "IN A ROW", weight = 60 },
	},
	Titles = { -- why you got it
		["Switch master"] = "Most switches flown",
		["Best helper"] = "Most assists",
		["Hard to hit"] = "Fewest times down",
		["Parts collector"] = "Most parts picked up",
		["Door guard"] = "Most downs by a switch",
		["Rocket dodger"] = "Most rockets shaken off",
		["Ace"] = "Most planes shot down",
		["Good flying"] = "See you up there",
	} :: { [string]: string },

	Rooms = { "Kitchen", "Hallway", "Living" },
	RoomNames = { Kitchen = "Kitchen", Hallway = "Hallway", Living = "Living room" } :: { [string]: string },
	RoomShort = { Kitchen = "Kitchen", Hallway = "Hallway", Living = "Living" } :: { [string]: string }, -- beside a padlock or x3

	Special = {
		rocket = { name = "Bottle rocket", short = "MISSILE" },
		band = { name = "Rubber bands", short = "BANDS" },
		marble = { name = "Marble bomb", short = "MARBLE" },
		tack = { name = "Thumbtacks", short = "TACKS" },
		firework = { name = "Big firework", short = "FIREWORK" },
		glue = { name = "Glue", short = "GLUE" },
		pellet = { name = "Pellets", short = "PELLETS" },
	} :: { [string]: { name: string, short: string } },

	-- share of the standard Roblox chat window, top left in flight
	Chat = { desk = Vector2.new(0.75, 0.55), touch = Vector2.new(0.65, 0.5) },

	Keys = {
		mouse = { fire = "CLICK", boost = "SHIFT", special = "F", lock = "R", roll = "Q  E", speed = "W  S", menu = "M" },
		gamepad = { fire = "RT", boost = "A", special = "X", lock = "LT", roll = "LB  RB", speed = "R STICK", menu = "BACK" },
	},

	-- Tutorial: one line at a time, at most eight words
	Tutorial = {
		stepTime = 15, -- moves on by itself
		readTime = 5, -- the first line has nothing to do, only to read
		steps = {
			{ id = "goal", touch = GOAL, mouse = GOAL, gamepad = GOAL },
			{ id = "steer", touch = "Pull the stick down to climb", mouse = "Pull the mouse down to climb", gamepad = "Pull the left stick down to climb" },
			{ id = "fire", touch = "Hold FIRE to shoot enemy planes", mouse = "Hold click to shoot enemy planes", gamepad = "Hold right trigger to shoot enemy planes" },
			{ id = "lock", touch = "Near an enemy? Tap LOCK to auto-aim", mouse = "Near an enemy? Right-click to auto-aim", gamepad = "Near an enemy? Left trigger to auto-aim" },
			{ id = "speed", touch = "Slide the lever: faster or slower", mouse = "W is faster, S is slower", gamepad = "Right stick: faster or slower" },
			{ id = "ring", touch = "Fly through the ring, light your room", mouse = "Fly through the ring, light your room", gamepad = "Fly through the ring, light your room" },
			{ id = "special", touch = "Tap the missile button to fire it", mouse = "Press F to fire your missile", gamepad = "Press X to fire your missile" },
		} :: { Step },
		steerPlain = "Steer up to climb, down to dive", -- when "Pull back to climb" is off
		done = "You know it all. Have fun!",
	},
	-- Shown once each, ever
	Hints = {
		rocket = { touch = "Rocket behind! Tap ROLL", mouse = "Rocket behind! Press Q or E to roll", gamepad = "Rocket behind! Use a bumper to roll" },
		glue = { touch = "Find glue to repair", mouse = "Find glue to repair", gamepad = "Find glue to repair" },
		crash = { touch = "Turn before the wall", mouse = "Turn before the wall", gamepad = "Turn before the wall" },
		locked = { touch = "Just turned, so locked. Try another room", mouse = "Just turned, so locked. Try another room", gamepad = "Just turned, so locked. Try another room" },
		down = { touch = "Your team's rooms launch you again", mouse = "Your team's rooms launch you again", gamepad = "Your team's rooms launch you again" },
		roll = { touch = "Being shot? Tap ROLL", mouse = "Being shot? Press Q or E", gamepad = "Being shot? Press LB or RB" },
		loop = { touch = "Can't out-turn it? Boost away", mouse = "Can't out-turn it? Boost away", gamepad = "Can't out-turn it? Boost away" },
	} :: { [string]: { touch: string, mouse: string, gamepad: string } },

	Reward = {
		finish = "Match finished",
		secret = "House secret",
		win = "Victory",
		draw = "A draw",
		down = "Shoot-downs",
		assist = "Assists",
		pass = "Switch passes",
		capture = "Rooms turned",
		prize = "Train prize",
		drop = "Wreck parts",
		mvp = "Best pilot",
		streak = "Streaks",
		streakEnd = "Streaks ended",
		friends = "Flying with friends",
		mastery = "Plane mastery",
		firstWin = "First win today",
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
		{ key = "ReduceShake", label = "Less camera shake", kind = "switch", default = false, group = "Comfort" },
		{ key = "vibration", label = "Vibration", kind = "switch", default = true, group = "Comfort" },
		{ key = "HighContrast", label = "High contrast markers", kind = "switch", default = false, group = "Comfort" },
		{ key = "Quality", label = "Picture quality", kind = "choice", default = "Auto", options = { "Auto", "Low", "Medium", "High" }, group = "Comfort" },
		{ key = "Music", label = "Music", kind = "slider", default = 0.6, group = "Sound" },
		{ key = "Sfx", label = "Sounds", kind = "slider", default = 0.8, group = "Sound" },
	} :: { { key: string, label: string, kind: string, default: any, group: string, options: { string }? } },

	Tips = {
		"Two ways to score: shoot planes down and light up rooms.",
		"Fly through a light switch to turn the room your color.",
		"A room that was just turned is locked for a few seconds.",
		"A roll shakes off a rocket.",
		"The firework on the train takes any room you burst it in.",
		"Rooms score double in the last minute.",
		"Every shot-down plane drops parts. Grab them.",
	},

	-- Scales for the comparison bars on the workbench: 0 at `low`, full at `high`
	Bars = {
		{ label = "Speed", key = "speed", low = 30, high = 45 },
		{ label = "Turning", key = "turn", low = 65, high = 91 },
		{ label = "Strength", key = "health", low = 50, high = 138 },
		{ label = "Boost", key = "boostRange", low = 80, high = 300 }, -- boostSpeed x boostTime
		{ label = "Pellet power", key = "damage", low = 0.6, high = 1.22 },
	},
}
