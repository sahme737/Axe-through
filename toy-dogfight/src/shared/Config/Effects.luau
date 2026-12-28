--!strict
-- Every number and colour for effects, room ambience and quality tiers. Studs, seconds, degrees.
-- Only two textures are used, both shipped with every Roblox client. Everything else is made of parts.
export type Level = "Low" | "Medium" | "High"
export type Tier<T> = { Low: T, Medium: T, High: T }

-- A small part flying about: kit bits, confetti, paint drops, leaves.
export type Chip = {
	shape: "Block" | "Ball",
	size: Vector3,
	vary: number, -- 0..1 random share of size
	material: Enum.Material,
	clear: number, -- transparency
	life: number,
	gravity: number, -- studs/s2 down; negative floats up
	drag: number, -- 1/s
	spin: number, -- radians/s
	flutter: number, -- studs/s of sideways sway
	speed: number, -- default launch speed
	along: boolean?, -- long axis follows the flight
}

-- One pooled particle emitter kind. `texture`: "spark" (star glint) or "puff" (soft cloud).
export type Emitter = {
	texture: "spark" | "puff",
	size: { number }, -- start, end
	clear: { number }, -- start, end transparency
	life: { number },
	speed: { number },
	spread: number,
	drag: number,
	gravity: number,
	glow: number, -- light emission
	pool: Tier<number>,
}

local rgb = Color3.fromRGB
local v3 = Vector3.new
local M = Enum.Material

local Chips: { [string]: Chip } = {
	bricks = {
		shape = "Block",
		size = v3(0.8, 0.5, 1.1),
		vary = 0.35,
		material = M.SmoothPlastic,
		clear = 0,
		life = 1.3,
		gravity = 70,
		drag = 0.5,
		spin = 11,
		flutter = 0,
		speed = 34,
	},
	confetti = {
		shape = "Block",
		size = v3(0.8, 0.06, 0.55),
		vary = 0.3,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2,
		gravity = 16,
		drag = 1.9,
		spin = 9,
		flutter = 5,
		speed = 38,
	},
	bubbles = {
		shape = "Ball",
		size = v3(1.5, 1.5, 1.5),
		vary = 0.5,
		material = M.Glass,
		clear = 0.45,
		life = 1.6,
		gravity = -7,
		drag = 2.2,
		spin = 0,
		flutter = 4,
		speed = 22,
	},
	paint = {
		shape = "Ball",
		size = v3(0.8, 0.8, 0.8),
		vary = 0.5,
		material = M.SmoothPlastic,
		clear = 0,
		life = 0.9,
		gravity = 75,
		drag = 0.4,
		spin = 0,
		flutter = 0,
		speed = 36,
	},
	leaves = {
		shape = "Block",
		size = v3(1.1, 0.07, 0.7),
		vary = 0.35,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2.4,
		gravity = 10,
		drag = 1.6,
		spin = 5,
		flutter = 9,
		speed = 28,
	},
	glass = {
		shape = "Block",
		size = v3(0.9, 0.1, 0.7),
		vary = 0.5,
		material = M.Glass,
		clear = 0.3,
		life = 1.2,
		gravity = 60,
		drag = 0.8,
		spin = 12,
		flutter = 0,
		speed = 32,
	},
	stars = {
		shape = "Block",
		size = v3(0.65, 0.65, 0.14),
		vary = 0.4,
		material = M.Neon,
		clear = 0,
		life = 1.4,
		gravity = 22,
		drag = 1.2,
		spin = 13,
		flutter = 0,
		speed = 40,
	},
	sparks = {
		shape = "Block",
		size = v3(0.14, 0.14, 1.7),
		vary = 0.4,
		material = M.Neon,
		clear = 0,
		life = 0.9,
		gravity = 36,
		drag = 1.3,
		spin = 0,
		flutter = 0,
		speed = 58,
		along = true,
	},
	gears = {
		shape = "Block",
		size = v3(0.6, 0.6, 0.25),
		vary = 0.2,
		material = M.Metal,
		clear = 0,
		life = 1,
		gravity = 0,
		drag = 1.5,
		spin = 12,
		flutter = 0,
		speed = 16,
	}, -- earned parts on their way to a plane
	lines = {
		shape = "Block",
		size = v3(0.1, 0.1, 9),
		vary = 0.4,
		material = M.Neon,
		clear = 0.45,
		life = 0.34,
		gravity = 0,
		drag = 0,
		spin = 0,
		flutter = 0,
		speed = 0,
		along = true,
	},
	marbles = {
		shape = "Ball",
		size = v3(0.9, 0.9, 0.9),
		vary = 0.2,
		material = M.Glass,
		clear = 0.1,
		life = 1.2,
		gravity = 60,
		drag = 0.3,
		spin = 0,
		flutter = 0,
		speed = 42,
	},
}

local Emitters: { [string]: Emitter } = {
	-- paint specks off a hit
	spray = {
		texture = "puff",
		size = { 0.75, 0.15 },
		clear = { 0, 0.4 },
		life = { 0.18, 0.36 },
		speed = { 16, 34 },
		spread = 42,
		drag = 3,
		gravity = 40,
		glow = 0.1,
		pool = { Low = 10, Medium = 16, High = 28 },
	},
	spark = {
		texture = "spark",
		size = { 0.9, 0 },
		clear = { 0, 0.3 },
		life = { 0.18, 0.42 },
		speed = { 14, 40 },
		spread = 60,
		drag = 3,
		gravity = 20,
		glow = 0.8,
		pool = { Low = 6, Medium = 10, High = 16 },
	},
	puff = {
		texture = "puff",
		size = { 1.2, 4 },
		clear = { 0.45, 1 },
		life = { 0.3, 0.6 },
		speed = { 3, 11 },
		spread = 180,
		drag = 3,
		gravity = -4,
		glow = 0.15,
		pool = { Low = 6, Medium = 10, High = 14 },
	},
	glitter = {
		texture = "spark",
		size = { 0.8, 0 },
		clear = { 0, 0.2 },
		life = { 0.6, 1.3 },
		speed = { 6, 34 },
		spread = 180,
		drag = 2,
		gravity = 14,
		glow = 1,
		pool = { Low = 3, Medium = 6, High = 10 },
	},
}

return {
	Textures = {
		spark = "rbxasset://textures/particles/sparkles_main.dds",
		puff = "rbxasset://textures/particles/smoke_main.dds",
	} :: { [string]: string },
	Chips = Chips,
	Emitters = Emitters,

	Colors = {
		-- light colours of a held room; plane colours come from Paints.Team, splats from Splat.paint
		lit = { [1] = rgb(232, 26, 24), [2] = rgb(18, 84, 255) } :: { [number]: Color3 },
		ambient = { [1] = rgb(190, 92, 78), [2] = rgb(78, 112, 196) } :: { [number]: Color3 },
		unlit = rgb(84, 80, 74), -- a lampshade with the light off
		nobody = rgb(150, 158, 170),
		white = rgb(255, 255, 255),
		cream = rgb(255, 246, 224),
		gold = rgb(255, 208, 92),
		brass = rgb(226, 178, 86),
		golden = rgb(255, 200, 76),
		air = rgb(236, 244, 255),
		pickup = {
			glue = rgb(120, 220, 130),
			rocket = rgb(255, 146, 60),
			band = rgb(255, 214, 80),
			marble = rgb(110, 190, 250),
			tack = rgb(200, 210, 224),
			firework = rgb(255, 208, 92),
		} :: { [string]: Color3 },
	},

	-- Caps. Chips and splats are shared by everything; the least important effects give way first.
	Caps = {
		chips = { Low = 60, Medium = 130, High = 260 },
		reserve = 0.35, -- share of chips only important effects may use
		splats = { Low = 36, Medium = 80, High = 150 },
		pops = { Low = 5, Medium = 8, High = 14 },
		lights = { Low = 0, Medium = 1, High = 2 },
		bursts = { Low = 3, Medium = 5, High = 8 }, -- planes falling apart at once
		amount = { Low = 0.4, Medium = 0.7, High = 1 }, -- scales every count below
		range = { Low = 170, Medium = 260, High = 420 }, -- small effects further from the camera are skipped
		slotRange = { Low = 140, Medium = 260, High = 500 }, -- trails of other planes
	},

	-- The mini avatar of a real player in the cockpit. Sizes are studs for a pilot of size 1; each plane scales them.
	Avatar = {
		head = 1.25, -- a big toy head, so people know themselves from behind
		shoulders = 1.6, -- over both arms
		headMost = 3, -- times the body's own scale: a normal head needs about 2.6
		lift = 0.36, -- how far above the peg pilot's neck
		shoulder = 48, -- degrees the arms reach forward, then the bend
		elbow = 50,
		largest = 4, -- anything longer that they wear shrinks to this, so it cannot hide the plane
		tallest = 2.3, -- and hats that rise further than this above the middle of the head: they stay under the aim
		reach = 3.4, -- what floats further than this from the neck is left off
		leaveOff = { "Waist", "Pants", "Shorts", "LeftShoe", "RightShoe", "DressSkirt" }, -- hidden in the hull, or through it
		planes = { Low = 5, Medium = 8, High = 12 }, -- how many planes show one; you come first
		remember = 24,
		retry = { 2, 6, 18 }, -- seconds between tries when Roblox does not answer
		restart = 120, -- and then another round
		Parachute = { most = { Low = 1, Medium = 4, High = 8 }, time = 3.4, fall = 7, sway = 16, size = 1.15, canopy = 4.2 },
	},

	Splat = {
		life = 22, fade = 2, size = { 1.7, 2.9 }, thick = 0.07, drops = { Low = 0, Medium = 1, High = 2 },
		-- Lighter than the team colours, with cream drops: on dark wood the plain red looked like blood
		paint = { rgb(255, 128, 98), rgb(84, 170, 255) },
		drop = rgb(255, 244, 214),
	},
	Muzzle = { sparks = 2, puffs = 1 },
	Impact = { spray = 7, sparks = 2 },
	-- A confirmed hit: white pop plus paint flying back at the shooter. Misses only leave a splat.
	Hit = { flash = 3.4, flashTime = 0.1, spray = 14, sparks = 7, chips = 4 },
	White = { time = 0.06, gap = 1 / 3, clear = 0.15 }, -- a plane that is hit turns white; `gap` keeps it to 3 a second
	-- 0..1, sent to CameraRig.kick
	Kick = {
		hitTaken = 0.5,
		bigHitTaken = 0.8,
		bigHit = 20,
		down = 1,
		ownDown = 0.45,
		bounce = 0.55,
		boost = 0.35,
		blast = 0.8,
		blastRange = 110,
	},

	-- Big booms. `radius` of the pop follows the real splash size.
	Blast = {
		rocket = { radius = 7, chips = 10, style = "confetti", sparks = 14, glitter = 0, light = 0 },
		marble = { radius = 20, chips = 20, style = "marbles", sparks = 20, glitter = 8, light = 24 },
		firework = { radius = 48, chips = 70, style = "sparks", sparks = 34, glitter = 40, light = 60 },
	} :: { [string]: { radius: number, chips: number, style: string, sparks: number, glitter: number, light: number } },
	BlastColors = { rgb(255, 214, 92), rgb(255, 118, 146), rgb(116, 214, 255), rgb(150, 236, 150) },

	Burst = {
		life = 2.7, -- under the 3 s respawn
		poofGap = 0.07, -- pieces vanish one by one
		out = 22, -- studs/s apart
		up = 16,
		keep = 0.55, -- of the plane's own speed
		gravity = 62,
		bounce = 0.5,
		slide = 0.8,
		spin = 9,
		radius = 0.8, -- half thickness used against walls
		chips = 16, -- victim's own burst look; the shooter's look adds the same again
		own = { chips = 1.7, pop = 11, popTime = 0.24, sparks = 22, glitter = 14 }, -- the one you shot down yourself
		prebuild = 0.35, -- seconds between building the pieces of one plane and the next, ahead of need
	},

	Boost = { streakLife = 0.22, streakWidth = 0.55, jet = 16, startPuff = 6, slack = 1.38 }, -- slack: over cruise counts as boosting for other planes
	-- White streaks rushing past the camera as your boost bites
	SpeedLines = { seconds = 0.25, count = 22, near = 9, far = 20, ahead = 60, speed = 70 },
	Roll = { rate = 6.5, hold = 0.3, sparks = 5 }, -- radians/s of lean that reads as a barrel roll
	TrailTint = 0.45, -- how far a trail leans to the colour of its pilot's mastery rank
	Sputter = { rate = 7, boltGap = 1.1 },
	Protect = { size = 12, clear = 0.72 },
	Spawn = { glitter = 16, puffs = 4 },
	Prize = { rate = 14 },
	Drop = { reach = 26, lean = 0.45, glint = 1.6 }, -- a wreck's parts lean towards your plane inside `reach`
	Streak = { [3] = 14, [5] = 24, [8] = 40 } :: { [number]: number }, -- stars per milestone
	-- Flourishes for `Game "Moment"`
	Moment = {
		triple = { fans = 3, gap = 0.13, stars = 9 },
		storm = { rings = 5, gap = 0.1, toys = 10, glitter = 26 },
		payback = { chips = 16, sparks = 14 },
	},
	Wingmates = { seconds = 3, width = 1.1, sag = 5, reach = 320, pairs = 2 }, -- the ribbon between two planes
	Secret = { chips = 26, glitter = 24, pop = 9, all = 2.2 }, -- all: times as much for the last one
	Collect = { chips = 7, sparks = 6, pull = 260 }, -- pull: how hard bits chase the plane

	Capture = {
		sweep = 170, -- studs/s the new colour runs through the room from the switch
		fade = 0.45,
		chips = 26,
		glitter = 14,
		unlitBrightness = 0.5, -- of a lamp's own brightness while nobody holds the room
		litBrightness = 1.35,
		lampMix = { 0.3, 0.4 }, -- Red, Blue: how far a lamp's light turns to the owner's colour. 0.75 drowned the room; warm bulbs need more to look blue
		ambientMix = 0.14, -- how much the room you are in takes its owner's colour
		unlitAmbient = 0.88,
		ambientSpeed = 2.4, -- 1/s
		leverAngle = 24, -- degrees either way; middle = nobody
		leverSpeed = 9,
		pulse = 1, -- slow pulses a second on a contested ring
	},

	-- A captured room is shut for a while: solid ring, a padlock in the top of it, one pulse when it opens
	Lock = {
		bright = 0, -- towards white. Even 0.12 turned a glowing blue ring cyan; the padlock tells it is locked
		height = 12.4, -- above the ring's middle: planes go under it
		body = v3(5, 4, 1.8),
		plate = v3(1, 1.7, 2),
		bow = {
			{ size = v3(0.8, 2.6, 0.8), at = CFrame.new(-1.5, 3, 0) },
			{ size = v3(0.8, 2.6, 0.8), at = CFrame.new(1.5, 3, 0) },
			{ size = v3(3.8, 0.8, 0.8), at = CFrame.new(0, 4.4, 0) },
		},
		brass = rgb(238, 184, 72),
		steel = rgb(206, 214, 224),
		dark = rgb(72, 52, 40),
		lift = 1.3, -- how far the bow springs up
		pulse = 0.8,
		sparks = 16,
		buzz = 0.4,
		buzzRate = 48, -- radians/s
		buzzSway = 0.7, -- studs
		buzzSparks = 5,
		fireworkWait = 1, -- seconds a firework's burst and the capture it makes may be apart
	},
	Dome = { color = rgb(214, 240, 255), pop = 7, chips = 24, glitter = 22 },
	Bonus = { gap = 0.4, reach = 200, glitter = 3, taken = 14 },

	Finale = { tint = rgb(255, 238, 208), saturation = 0.1, contrast = 0.06, seconds = 2.5 },
	Confetti = { seconds = 6, rate = 26, ahead = 34, width = 46, above = 20, perRoom = 16 },

	-- HOUSE SURPRISES (docs/POLISH.md D1). Local to this screen and worked out from MatchState alone, so they always end.
	Blackout = {
		fadeIn = 0.9,
		fadeOut = 1.4,
		cue = 5, -- seconds of warning: the lamps sink slowly to `cueDip` of the way
		cueDip = 0.3,
		sun = 0.22, -- share of the daylight left: moonlight
		ambient = rgb(92, 108, 158), -- blue, and bright enough to see furniture on a phone outdoors
		outdoor = rgb(76, 92, 140),
		night = 0.4, -- hour on the clock: the sky outside the windows
		tint = rgb(206, 218, 255),
		brightness = 0.03, -- lifts the darkest corners
		keep = { Lamp = 0.3, Glow = 0.28, Fire = 0.6, Window = 0 } :: { [string]: number }, -- share of its light that stays
		fire = { Flame = true, FireEmbers = true, FireLight = true } :: { [string]: boolean }, -- glowing parts that burn
		window = rgb(44, 56, 98), -- the panes at night
		engine = 1.7, -- studs: the light at the back of every plane
		outline = 0, -- transparency of the line round enemies
	},
	Golden = { ambient = rgb(224, 172, 84), mix = 0.5, power = 1.5, window = 0.5, gap = 0.28, glitter = 5, stars = 22 },
	Rockets = { gap = 0.3, reach = 190, sparks = 5, start = 8, above = 26 },

	-- AMBIENCE ---------------------------------------------------------------------------------------------------
	Ambience = {
		range = { Low = 190, Medium = 300, High = 600 }, -- a room further away than this stands still
		scale = { Low = 0.35, Medium = 0.65, High = 1 }, -- of every rate below
		steam = { idle = 2, cue = 14, on = 34, streaks = 16, clear = 0.8, lid = 14 }, -- clear: never hides a plane
		fan = { cueSpeed = 7, speed = 17, slow = 1.1, dust = 20 }, -- radians/s; slow: 1/s wind-up and wind-down
		door = { open = 105, rattle = 2, leaves = 12, streaks = 26, response = 5 }, -- leaves per second
		leafColors = { rgb(226, 132, 58), rgb(202, 88, 52), rgb(236, 186, 76), rgb(140, 164, 70) },
		rainOutside = { Low = 60, Medium = 130, High = 220 },
		panes = { -- window glass, as HouseBuilder cuts it: rain runs down the outside
			{ center = v3(-210, 72, 102.5), size = v3(224, 72, 0.4) },
			{ center = v3(0, 86, 152.5), size = v3(48, 52, 0.4) },
			{ center = v3(158, 73, 122.5), size = v3(108, 70, 0.4) },
			{ center = v3(290, 73, 122.5), size = v3(108, 70, 0.4) },
		},
		paneRate = 0.0016, -- drops a second per square stud
		dust = { -- where the sun comes in
			{ center = v3(-210, 56, 58), size = v3(200, 70, 70) },
			{ center = v3(0, 72, 104), size = v3(56, 66, 60) },
			{ center = v3(224, 56, 74), size = v3(230, 70, 76) },
		},
		dustRate = 7,
		cups = { v3(-206, 35.4, 9), v3(-172, 35.4, 20) }, -- breakfast tea on the kitchen table
		cupRate = 2.5,
		trainRate = 12,
		pendulum = { degrees = 9, seconds = 1.6 },
	},

	-- QUALITY ----------------------------------------------------------------------------------------------------
	Quality = {
		start = { phone = "Medium", console = "High", computer = "High" } :: { [string]: Level },
		grace = 10, -- seconds after joining that do not count: everything is loading
		window = 2, -- seconds of frames averaged per reading
		drop = { phone = 28, console = 40, computer = 45 } :: { [string]: number }, -- fps below this ...
		dropFor = 4, -- ... for this long: one level down
		raise = { phone = 52, console = 56, computer = 57 } :: { [string]: number },
		raiseFor = 25,
		retry = 90, -- seconds before trying again a level that was too heavy; doubles every time
		hitch = 0.25, -- longer frames are loading or a hidden window, not load
		globalShadows = { Low = false, Medium = true, High = true },
		lampShadows = { Low = false, Medium = false, High = true },
		brightness = { Low = 0.6, Medium = 1, High = 1 }, -- of the sun: without shadows it reaches every corner
	},
	Settings = { quality = "Quality", reducedShake = "ReduceShake", reducedFlash = "ReduceFlash" }, -- keys read from ctx.Settings
}
