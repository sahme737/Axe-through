--!strict
-- Every number and colour for effects, room ambience and quality tiers. Studs, seconds, degrees.
-- Only two textures are used, both shipped with every Roblox client. Everything else is made of parts.
export type Level = "Low" | "Medium" | "High"
export type Tier<T> = { Low: T, Medium: T, High: T }

-- A small part flying about: kit bits, confetti, paint drops, leaves.
export type Chip = {
	shape: "Block" | "Ball" | "Disc" | "Flake", -- Disc: size.X is its thickness. Flake: a flat round-edged bit, every one a little different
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
	bricks = { -- bits of a broken toy: torn panels with round edges, bent this way and that (the name is older than the look)
		shape = "Flake",
		size = v3(1, 0.26, 1.2),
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
		shape = "Flake",
		size = v3(1.2, 0.09, 0.75),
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
	-- What falls out of the household. Big and few: a joke has to read from 100 studs on a phone
	flakes = {
		shape = "Disc",
		size = v3(0.3, 1.5, 1.5),
		vary = 0.35,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2,
		gravity = 46,
		drag = 0.9,
		spin = 10,
		flutter = 2,
		speed = 30,
	},
	loops = {
		shape = "Ball",
		size = v3(1.2, 1.2, 1.2),
		vary = 0.25,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2,
		gravity = 60,
		drag = 0.5,
		spin = 6,
		flutter = 0,
		speed = 32,
	},
	popcorn = {
		shape = "Ball",
		size = v3(1.7, 1.5, 1.7),
		vary = 0.4,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2.2,
		gravity = 52,
		drag = 0.6,
		spin = 8,
		flutter = 1,
		speed = 40,
	},
	-- the dots of a word in the air: they stay where they are put
	dots = {
		shape = "Ball",
		size = v3(3, 3, 3),
		vary = 0.12,
		material = M.Neon,
		clear = 0,
		life = 1.6,
		gravity = 0,
		drag = 0,
		spin = 0,
		flutter = 0,
		speed = 0,
	},
	feathers = {
		shape = "Block",
		size = v3(1.2, 0.14, 3.5),
		vary = 0.35,
		material = M.SmoothPlastic,
		clear = 0,
		life = 3.4,
		gravity = 7,
		drag = 2.3,
		spin = 2.4,
		flutter = 8,
		speed = 34,
	},
	shards = {
		shape = "Block",
		size = v3(1.3, 0.2, 1),
		vary = 0.5,
		material = M.SmoothPlastic,
		clear = 0,
		life = 1.4,
		gravity = 62,
		drag = 0.5,
		spin = 13,
		flutter = 0,
		speed = 34,
	},
	drops = {
		shape = "Ball",
		size = v3(0.9, 0.9, 0.9),
		vary = 0.5,
		material = M.Glass,
		clear = 0.2,
		life = 1.2,
		gravity = 72,
		drag = 0.3,
		spin = 0,
		flutter = 0,
		speed = 38,
	},
	-- a whole paddling pool of it
	splash = {
		shape = "Ball",
		size = v3(2.4, 2.4, 2.4),
		vary = 0.5,
		material = M.Glass,
		clear = 0.25,
		life = 1.1,
		gravity = 80,
		drag = 0.2,
		spin = 0,
		flutter = 0,
		speed = 42,
	},
	pages = {
		shape = "Block",
		size = v3(1.9, 0.06, 2.5),
		vary = 0.2,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2.6,
		gravity = 14,
		drag = 1.9,
		spin = 4,
		flutter = 8,
		speed = 32,
	},
	biscuits = {
		shape = "Disc",
		size = v3(0.6, 2.2, 2.2),
		vary = 0.25,
		material = M.SmoothPlastic,
		clear = 0,
		life = 1.9,
		gravity = 60,
		drag = 0.4,
		spin = 9,
		flutter = 0,
		speed = 42,
	},
	petals = {
		shape = "Ball",
		size = v3(0.9, 0.3, 0.9),
		vary = 0.3,
		material = M.SmoothPlastic,
		clear = 0,
		life = 2.6,
		gravity = 12,
		drag = 1.8,
		spin = 4,
		flutter = 6,
		speed = 26,
	},
	spoons = {
		shape = "Block",
		size = v3(0.7, 0.25, 4.2),
		vary = 0.15,
		material = M.Metal,
		clear = 0,
		life = 2.2,
		gravity = 58,
		drag = 0.4,
		spin = 11,
		flutter = 0,
		speed = 44,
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
	-- fat cotton of a plane coming apart; `core` is its middle, in the team's colour
	cotton = {
		texture = "puff",
		size = { 3, 9 },
		clear = { 0.15, 1 },
		life = { 0.7, 0.9 },
		speed = { 14, 30 },
		spread = 180,
		drag = 5,
		gravity = -3,
		glow = 0.1,
		pool = { Low = 3, Medium = 5, High = 8 },
	},
	core = {
		texture = "puff",
		size = { 2.4, 6 },
		clear = { 0.05, 1 },
		life = { 0.6, 0.85 },
		speed = { 4, 12 },
		spread = 180,
		drag = 5,
		gravity = -3,
		glow = 0.2,
		pool = { Low = 3, Medium = 5, High = 8 },
	},
	-- one of these rides on each piece for a moment and leaves a thin line of puffs
	wake = {
		texture = "puff",
		size = { 0.7, 1.7 },
		clear = { 0.25, 1 },
		life = { 0.4, 0.6 },
		speed = { 0, 1 },
		spread = 180,
		drag = 1,
		gravity = 0,
		glow = 0.1,
		pool = { Low = 0, Medium = 8, High = 24 },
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
		-- light colours of a home; plane colours come from Paints.Team, splats from Splat.paint
		lit = { [1] = rgb(232, 26, 24), [2] = rgb(18, 84, 255) } :: { [number]: Color3 },
		ambient = { [1] = rgb(190, 92, 78), [2] = rgb(78, 112, 196) } :: { [number]: Color3 },
		nobody = rgb(150, 158, 170),
		white = rgb(255, 255, 255),
		cream = rgb(255, 246, 224),
		gold = rgb(255, 208, 92),
		brass = rgb(226, 178, 86),
		air = rgb(236, 244, 255),
		pickup = {
			glue = rgb(120, 220, 130),
			rocket = rgb(255, 146, 60),
			duck = rgb(255, 208, 40),
			swarm = rgb(255, 206, 50),
			lolly = rgb(150, 230, 255),
			party = rgb(255, 110, 170),
			pickle = rgb(110, 190, 70),
			pudding = rgb(255, 214, 110),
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
		brim = 1, -- how far a hat may reach to each side under a closed glass dome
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
		life = 22,
		fade = 2,
		size = { 1.7, 2.9 },
		thick = 0.07,
		drops = { Low = 0, Medium = 1, High = 2 },
		-- Lighter than the team colours, with cream drops: on dark wood the plain red looked like blood
		paint = { rgb(255, 128, 98), rgb(84, 170, 255) },
		drop = rgb(255, 244, 214),
	},
	Muzzle = { sparks = 2, puffs = 1 },
	Impact = { spray = 7, sparks = 2 },
	-- A confirmed hit: white pop plus paint flying back at the shooter. Misses only leave a splat.
	Hit = { flash = 3.4, flashTime = 0.08, spray = 14, sparks = 7, streak = 1.2, least = 0.04, pop = 0.13 }, -- streak: seconds without a hit before the tick starts low again
	-- What is hit turns white. Every hit of yours shows, while the target is small on screen; anything that fills a good part of it (your own
	-- plane, a fort, somebody nearer than `near`) keeps to one flash per `gap`: three a second is the safe limit
	White = { time = 0.08, gap = 1 / 3, clear = 0.15, near = 20 },
	Hurt = { chips = 3, puffs = 4 }, -- off your own plane
	-- The air brake: two flaps snap up behind the wings and the air spills over them
	Brake = {
		pairs = 4, -- planes that can show them at once
		open = 68, -- degrees
		snap = 14, -- 1/s
		start = 7, -- puffs as they open, then
		gap = 0.09, -- seconds between two more
		size = v3(0.42, 0.22, 1.7), -- X is a share of the half span
		out = 0.55, -- of the half span
	},
	-- They flew past, or you shook the missile: a happy whoosh, and the boost tank fills with sparks
	Reward = { stars = 5, rings = 3, gap = 0.09, out = 7, sparks = 12, streaks = 0.7 },
	-- 0..1, sent to CameraRig.kick
	-- So that you find them: a thin line in their colour round the nearest enemies in sight. High and Medium
	Outline = {
		count = 4,
		keep = 0.8, -- one already marked counts as this much nearer
		pale = 0.12,
		clear = 0.62, -- where it is strongest
		-- studs from the camera: nothing nearer, whole from, whole to, nothing beyond
		near = 40,
		full = 60,
		fade = 140,
		range = 220,
	},
	-- Speed you can feel: lines off the wing tips from this share of full boost, dust off a table you skim
	Tips = { from = 0.72, width = 0.16, life = 0.32, clear = 0.45 },
	Skid = { height = 4.5, speed = 24, gap = 0.07, level = 0.35, count = 2 },
	-- client/Shiver. angle in degrees; hang = held at the top, else at the foot
	Shiver = {
		within = 10, -- studs from its edge
		large = 14, -- half of a long thing that counts, at the most
		gap = 0.08,
		atOnce = 14,
		most = 60, -- parts; bigger models stay out
		speed = 50, -- studs/s that shake it fully
		seconds = 0.9, -- to come to rest
		rate = 5.5, -- shakes a second
		names = {
			Flame = { hang = false, angle = 24 },
			Plant = { hang = false, angle = 3.5 },
			LandingPlant = { hang = false, angle = 3.5 },
			Raincoat = { hang = true, angle = 5 },
			Duffel = { hang = true, angle = 5 },
			ChildCoat = { hang = true, angle = 7 },
			Scarf = { hang = true, angle = 9 },
			Blanket = { hang = true, angle = 2.5 },
			Pants = { hang = true, angle = 9 },
			Sock = { hang = true, angle = 10 },
			Doodle = { hang = true, angle = 9 },
			CrayonPlane = { hang = true, angle = 6 },
		} :: { [string]: { hang: boolean, angle: number } },
		drapes = { WindowLedge = true } :: { [string]: boolean }, -- models whose parts named Drape are curtains
		drape = { hang = true, angle = 3 },
	},
	Kick = {
		brake = 0.3,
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
		duck = { radius = 7, chips = 12, style = "bubbles", sparks = 10, glitter = 0, light = 0 },
		swarm = { radius = 3.5, chips = 3, style = "stars", sparks = 5, glitter = 0, light = 0 },
		lolly = { radius = 6, chips = 12, style = "glass", sparks = 12, glitter = 6, light = 0 },
		party = { radius = 18, chips = 24, style = "confetti", sparks = 18, glitter = 10, light = 24 },
		popper = { radius = 6, chips = 6, style = "confetti", sparks = 6, glitter = 0, light = 0 },
		pickle = { radius = 28, chips = 34, style = "confetti", sparks = 26, glitter = 10, light = 40 },
		pudding = { radius = 14, chips = 14, style = "paint", sparks = 8, glitter = 0, light = 0 },
		marble = { radius = 20, chips = 20, style = "marbles", sparks = 20, glitter = 8, light = 24 },
		firework = { radius = 48, chips = 70, style = "sparks", sparks = 34, glitter = 40, light = 60 },
	} :: { [string]: { radius: number, chips: number, style: string, sparks: number, glitter: number, light: number } },
	BlastColors = { rgb(255, 214, 92), rgb(255, 118, 146), rgb(116, 214, 255), rgb(150, 236, 150) },

	Burst = {
		least = 0.12, -- share of the screen's width it covers at its peak, however far away
		farthest = 60, -- studs across, at the most
		flash = { radius = 9, time = 0.3, hold = 0.65, light = 40, color = rgb(255, 214, 150) },
		-- a ring that opens towards you: widths across in studs; yours is gold and has a second one behind it
		ring = { pool = 6, from = 4, to = 26, thick = 1.2, time = 0.9, wider = 1.7, second = 0.1, clear = 0.1 },
		puffs = { after = 0.05, cotton = 9, core = 5, low = { cotton = 4, core = 2 } },
		wake = { time = 0.6, rate = 26 },
		seed = { gravity = 18, spin = 17, lean = 0.45, drag = 1.6 }, -- one wing comes down like a sycamore seed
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
		own = { chips = 1.7, sparks = 22, glitter = 14 }, -- the one you shot down yourself
		prebuild = 0.35, -- seconds between building the pieces of one plane and the next, ahead of need
	},

	Boost = { streakLife = 0.22, streakWidth = 0.55, jet = 16, startPuff = 6 },
	-- White streaks rushing past the camera as your boost bites
	SpeedLines = { seconds = 0.25, count = 22, near = 9, far = 20, ahead = 60, speed = 70 },
	Roll = { rate = 6.5, hold = 0.3, sparks = 5 }, -- radians/s of lean that reads as a barrel roll
	TrailTint = 0.45, -- how far a trail leans to the colour of its pilot's mastery rank
	Sputter = { rate = 6, worst = 15, bad = 0.25, boltGap = 1.1, dark = rgb(150, 142, 138) }, -- under `bad` of its health: thicker and grey
	Protect = { size = 12, clear = 0.72 },
	Spawn = { glitter = 16, puffs = 4 },
	Prize = { rate = 14 },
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

	-- Lamps burn in the colour of the team that lives there; so does the air, a little
	Home = {
		glass = 0.35, -- how much of the team colour a glowing shade or bulb takes: all of it is a flat red blob
		pale = 0.25,
		ambientMix = 0.12, -- a tint brighter than the room is dimmed first: it colours the shade and does not lift it
		ambientSpeed = 2.4,
	},
	Dome = { color = rgb(214, 240, 255), pop = 7, chips = 24, glitter = 22 },
	Bonus = { gap = 0.4, reach = 200, glitter = 3, taken = 14 },

	Finale = { tint = rgb(255, 247, 232), saturation = 0.05, contrast = 0.03, seconds = 2.5 },
	Confetti = { seconds = 6, rate = 26, ahead = 34, width = 46, above = 20 },

	-- THINGS THAT BREAK (docs/MISSIONS.md 4; the jokes are in client/Reactions). Seconds from the hit unless noted.
	Things = {
		shows = { Low = 3, Medium = 5, High = 8 }, -- at once; more than that burst plainly. Your own always gets one more
		range = { Low = 190, Medium = 300, High = 420 }, -- further away: a plain burst
		walls = { Low = false, Medium = true, High = true }, -- pieces bounce off the real furniture
		sets = 40, -- built toys kept for the next time
		copies = 2, -- of the same one
		prebuild = 0.4, -- seconds between two built ahead
		life = 2.4,
		poofGap = 0.05,
		gravity = 62,
		bounce = 0.5,
		slide = 0.8,
		spin = 8,
		push = 13, -- studs/s the blow adds
		coin = 1.1, -- seconds a plate or lid rings on the floor
		tilt = 0.62,
		partly = { clock = { "hood", "dial", "cuckoo" } } :: { [string]: { string } }, -- furniture of which only these pieces break
		table = 15, -- studs round it that count as the surface it stood on
		shakeRange = 230,
		dust = rgb(255, 246, 224),
		hit = { gap = 0.1, big = 30, pop = 6, stars = 7, bigFeathers = 7 },

		cereal = { crouch = 0.14, stop = 0.86, bang = 1.12, height = 11, turns = 3, shed = 0.05, flakes = 30, loops = 12 },
		plates = { hold = 0.72, go = 1.14, gap = 0.13, rate = 10.5, lean = 6.4, shards = 12 },
		popcorn = { first = { 0.14, 0.34, 0.46 }, go = 0.56, stop = 1.7, last = 2.15, beat = 15, gap = 0.06, gush = 3, speed = 1.15 },
		duck = { go = 0.18, top = 0.72, fall = 1.24, height = 27, drop = 0.42, hop = 0.5, drops = 12 },
		teapot = { lift = 0.6, quiet = 1.2, bang = 1.62, high = 6, tea = 12 },
		books = { start = 0.18, gap = 0.1, fall = 0.26, late = 0.6, lie = 66, pages = 12 },
		cushion = { go = 0.13, feathers = 34 },
		fruitbowl = { first = 0.4, gap = 0.13, speed = 17, flip = 1.15 },
		lamp = { land = 0.75, hop = 8, crooked = 17, faint = 1.75 },
		alarm = { go = 0.7, reach = 8 },
		clock = { go = 0.55, reach = 17, bird = 0.85, call = 0.36, jump = 13 },
		globe = { go = 1.15, speed = 60 },
		tank = { go = 0.42, key = 62, spring = 4.5, off = 0.95 },
		gun = { recoil = 2.6, cork = 78, droop = 0.5, fall = 1.25 },
		blimp = { go = 0.4, flop = 2.9, speed = 74, margin = 14 },
		bomber = { go = 0.3, high = 34, balloon = 1.7, look = 0.75, drop = 1.4 },
		toaster = { go = 0.5, toast = 74, peep = 0.7, duck = 1.35, bang = 1.45, faint = 2.05 },
		boat = { stand = 0.4, under = 1, deep = 15, oh = 1.75 },
		jar = { go = 0.16, plop = 0.6 },

		-- `play`: the borrowed joke, for kinds without their own. `at`: when its bits come out. The rest: what comes out of it
		gags = {
			vase = { play = "flip", at = 0.5, style = "petals", colors = "flowers", count = 18 },
			parcels = { play = "burst", at = 0.1, style = "confetti", colors = "gifts", count = 26 },
			hats = { play = "float", at = 0.1, style = "pages", colors = "gifts", count = 5 },
			umbrella = { play = "float", at = 0.1, style = "petals", colors = "gifts", count = 8 },
			ball = { play = "ping", at = 0.02, style = "stars", colors = "gifts", count = 8 },
			crate = { play = "burst", at = 0.1, style = "biscuits", colors = "carrots", count = 18 },
			cookies = { play = "jump", at = 0.75, style = "biscuits", colors = "biscuits", count = 18 },
			can = { play = "fizz", at = 0.35, style = "drops", colors = "water", count = 10 },
			chess = { play = "topple", at = 0.2, style = "shards", colors = "chess", count = 10 },
			blocks = { play = "topple", at = 0.2, style = "bricks", colors = "gifts", count = 12 },
			teddy = { play = "flip", at = 1.45, style = "feathers", colors = "feathers", count = 12 },
			gramophone = { play = "spin", at = 1.2, style = "gears", colors = "brass", count = 10 },
			globe = { play = "spin", at = 1.2, style = "drops", colors = "water", count = 12 },
			candles = { play = "topple", at = 0.2, style = "drops", colors = "china", count = 8 },
			plant = { play = "jump", at = 0.75, style = "petals", colors = "leaves", count = 20 },
			-- the ones with their own joke still need bits for hits, and for when no pieces fit
			cereal = { play = "jump", at = 0.7, style = "flakes", colors = "flakes", count = 26 },
			plates = { play = "burst", at = 0.1, style = "shards", colors = "china", count = 20 },
			popcorn = { play = "burst", at = 0.1, style = "popcorn", colors = "popcorn", count = 26 },
			duck = { play = "jump", at = 0.1, style = "drops", colors = "water", count = 18 },
			teapot = { play = "burst", at = 0.1, style = "drops", colors = "tea", count = 16 },
			books = { play = "topple", at = 0.1, style = "pages", colors = "pages", count = 18 },
			cushion = { play = "burst", at = 0.1, style = "feathers", colors = "feathers", count = 26 },
			fruitbowl = { play = "burst", at = 0.1, style = "loops", colors = "fruit", count = 18 },
			floorlamp = { play = "flip", at = 0.8, style = "shards", colors = "china", count = 12 },
			lamp = { play = "flip", at = 0.8, style = "shards", colors = "china", count = 12 },
			clock = { play = "jump", at = 0.7, style = "gears", colors = "brass", count = 14 },
			tank = { play = "burst", at = 0.1, style = "bricks", colors = "team", count = 18 },
			gun = { play = "burst", at = 0.1, style = "bricks", colors = "team", count = 18 },
			blimp = { play = "float", at = 0.1, style = "confetti", colors = "gifts", count = 30 },
			base = { play = "burst", at = 0.1, style = "bricks", colors = "team", count = 14 },
			bomber = { play = "float", at = 0.1, style = "confetti", colors = "gifts", count = 30 },
			toaster = { play = "burst", at = 0.1, style = "biscuits", colors = "crumbs", count = 20 },
			boat = { play = "flip", at = 0.1, style = "drops", colors = "water", count = 16 },
			boats = { play = "flip", at = 0.1, style = "drops", colors = "water", count = 16 },
			jar = { play = "burst", at = 0.1, style = "drops", colors = "jam", count = 20 },
			other = { play = "burst", at = 0.1, style = "bricks", colors = "gifts", count = 18 },
		} :: { [string]: { play: string, at: number, style: string, colors: string, count: number } },
		colors = {
			flakes = { rgb(246, 178, 62), rgb(255, 206, 96), rgb(232, 150, 48) },
			loops = { rgb(240, 74, 86), rgb(92, 190, 92), rgb(154, 96, 214), rgb(255, 206, 60) },
			popcorn = { rgb(255, 244, 206), rgb(255, 226, 140), rgb(255, 250, 232) },
			china = { rgb(255, 246, 226), rgb(64, 186, 184), rgb(255, 246, 226), rgb(240, 96, 104) },
			feathers = { rgb(255, 255, 255), rgb(255, 250, 238), rgb(236, 242, 255) },
			water = { rgb(120, 206, 255), rgb(196, 236, 255) },
			tea = { rgb(176, 104, 48), rgb(206, 138, 72) },
			pages = { rgb(255, 250, 232), rgb(250, 236, 204) },
			biscuits = { rgb(222, 160, 86), rgb(238, 184, 110), rgb(196, 130, 66) },
			fruit = { rgb(232, 62, 58), rgb(255, 150, 40), rgb(150, 206, 70), rgb(142, 84, 190) },
			carrots = { rgb(255, 140, 40), rgb(255, 156, 58), rgb(112, 190, 84) },
			flowers = { rgb(255, 120, 164), rgb(255, 206, 70), rgb(255, 255, 255), rgb(110, 186, 88) },
			leaves = { rgb(98, 176, 84), rgb(130, 204, 100), rgb(78, 150, 76) },
			gifts = { rgb(255, 104, 120), rgb(84, 186, 246), rgb(255, 206, 70), rgb(150, 224, 140) },
			jam = { rgb(236, 76, 132), rgb(255, 128, 164) }, -- strawberry pink: plain red on a small person is no joke
			crumbs = { rgb(222, 160, 86), rgb(246, 206, 130), rgb(120, 74, 44) },
			butter = { rgb(255, 226, 88), rgb(255, 240, 150) },
			chess = { rgb(255, 242, 214), rgb(72, 58, 56) },
			brass = { rgb(238, 184, 72), rgb(214, 222, 230) },
			spoons = { rgb(222, 230, 238) },
			wood = { rgb(206, 148, 92), rgb(170, 112, 64) },
		} :: { [string]: { Color3 } },
		-- A fort at 75, 50 and 25 percent. `crash`: where (ToyModel "base", unscaled) something goes over
		stage = {
			{ crash = { v3(-17, 24, -9) }, pop = 7, bricks = 14, biscuits = 6, kick = 0.3 },
			{ crash = { v3(-17, 16, -9), v3(9, 21, 4) }, pop = 8, bricks = 16, biscuits = 12, kick = 0.45 },
			{ crash = { v3(-10, 10, -14), v3(14, 14, 6), v3(0, 6, -13) }, pop = 10, bricks = 18, biscuits = 20, kick = 0.65 },
		},
	},

	-- HOW A TEAM JOB ENDS (client/Payoffs; docs/MISSIONS.md 6). Seconds; studs
	Jobs = {
		again = 6, -- the event and the caller may both tell us
		fps = { Low = 15, Medium = 30, High = 60 }, -- how often the welds of a squashed fort move
		-- how a fort gives: down to 1 - `down` of its height, `lean` to one side, `hold`, then springs back in `back`
		give = {
			splat = { down = 0.55, lean = 0, quick = 0.07, hold = 0.42, back = 1.1, rate = 17 },
			sag = { down = 0.36, lean = 0.3, quick = 0.45, hold = 1.1, back = 1, rate = 9 },
			nod = { down = 0.14, lean = 0.08, quick = 0.05, hold = 0, back = 0.5, rate = 24 },
			soak = { down = 0.28, lean = 0, quick = 0.12, hold = 0.75, back = 0.9, rate = 13 },
			tug = { down = -0.07, lean = 0, quick = 0.06, hold = 0, back = 0.3, rate = 24 },
			proud = { down = -0.3, lean = 0, quick = 0.1, hold = 0.12, back = 1.1, rate = 13 },
		} :: { [string]: { down: number, lean: number, quick: number, hold: number, back: number, rate: number } },
		kick = 0.55,
		bomber = { oh = 0.35, fall = 0.8, radius = 8, bricks = 22, up = 44, rise = 24, ends = 4.4 },
		plan = { tugs = { 0.15, 0.42, 0.68 }, out = 8, scale = 1.7, look = 0.85, drop = 1.3, sag = 1.8, bricks = 14, ends = 3.6 },
		jar = { scale = 1.5, land = 0.55, run = 1.9, laps = 2.5, bow = 0.75, beats = 5, ends = 4 },
		boats = {
			spin = 0.55,
			arrive = 1,
			tip = 1.35,
			over = 1.65,
			splash = 0.32,
			pour = 0.75,
			hat = 2,
			slide = 3.3,
			high = 30,
			drops = 7,
			ends = 4.3,
		},
		slice = { scale = 2, stick = 0.7, crumbs = 9, butter = 3 },
		toaster = { fall = 0.8, high = 52, sit = 1, slide = 1.3, ends = 3.6 },
		-- "BANG!" in stars, three by five. Written stroke by stroke, held, dropped
		train = {
			word = { "110101110101110", "010101111101101", "110101101101101", "011100101101011", "010010010000010" },
			dot = 3.4,
			up = 30,
			write = 0.5,
			hold = 1.3,
		},
		late = { stars = 8 }, -- a stopped attack: a small cheer
	},
	-- Whoever carries the plan, the pilot or the firework glows for everyone; so does what hangs in the air
	Carrier = {
		size = 15,
		clear = { own = 0.93, others = 0.78 },
		pulse = 7, -- radians/s: faster than a battery, this one is urgent
		gap = 0.13, -- seconds between two stars left behind
		stars = 14,
		hang = 17,
		hangClear = 0.84,
	},

	-- KNOCK-OUT: five seconds. Chips stay inside Caps.chips like everything else
	Ko = {
		length = 5,
		hop = 0.45, -- shudders until here
		boom = 0.95, -- hangs in the air until here
		high = 5,
		each = 0.045, -- between pieces, from the top down
		lid = 104, -- studs/s straight up: about 3.3 s of flight
		pop = 14, -- small on purpose: the pieces are the show, not the flash
		bricks = 30,
		shudder = 0.3,
		punch = 7,
		punchTime = 0.45,
		fountain = 2.9,
		gap = 0.07,
		rain = 3.3,
		rainRate = { Low = 12, Medium = 26, High = 48 }, -- chips a second
		rainRange = 260, -- nearer than this it rains on you too
		rainAhead = 34,
		rainWide = 30,
		confettiAfter = 2.4,
		guests = { Low = 1, Medium = 3, High = 5 }, -- whole household things that sail out of the tin
		rooms = {
			Kitchen = {
				fountain = { "flakes", "popcorn", "flakes", "spoons", "biscuits" },
				gush = 2, -- pieces each time
				speed = 1.25,
				spread = 0.3,
				life = 2.2,
				rain = { "popcorn", "popcorn", "flakes", "loops" },
				guests = { "cereal", "popcorn", "plates", "duck", "fruitbowl" },
			},
			Living = {
				fountain = { "feathers", "feathers", "feathers", "biscuits", "feathers" },
				gush = 4, -- a burst pillow: more, wider, and it hangs in the air
				speed = 3.2,
				spread = 0.75,
				life = 3.4,
				rain = { "feathers" },
				guests = { "cushion", "books", "cushion", "teapot", "alarm" },
			},
		} :: {
			[string]: {
				fountain: { string },
				gush: number,
				speed: number,
				spread: number,
				life: number,
				rain: { string },
				guests: { string },
			},
		},
		paint = {} :: { [string]: string }, -- style -> colours, where the names differ
	},

	-- POWER UP: batteries fly in, then the plane pops. Bigger every time
	PowerUp = {
		batteries = 8, -- bits that fly in
		pop = { 7, 8, 9, 12 }, -- POWER 2 to 5
		stars = { 10, 13, 16, 30 },
		glitter = { 12, 16, 20, 34 },
		after = 0.32, -- seconds until the bits have arrived
		kick = 0.3,
		color = rgb(255, 224, 84),
		spark = rgb(120, 240, 150),
	},
	-- The glow round a battery bundle
	Battery = {
		glint = 1.6, -- seconds
		halo = 5.5,
		clear = 0.84,
		pulse = 3, -- radians/s: a slow breath
		color = rgb(255, 226, 96),
		colors = { rgb(255, 214, 64), rgb(110, 224, 130), rgb(255, 250, 226) },
		perBattery = 3, -- bits that fly to whoever takes it
		most = 14,
	},

	-- AMBIENCE ---------------------------------------------------------------------------------------------------
	Ambience = {
		range = { Low = 190, Medium = 300, High = 600 }, -- a room further away than this stands still
		scale = { Low = 0.35, Medium = 0.65, High = 1 }, -- of every rate below
		shiver = { Low = false, Medium = true, High = true },
		-- the kettle and the fan are only furniture now: no push, no blades, no warnings
		steam = { idle = 3, boil = 22, every = 24, lasts = 3.6, lid = 14 }, -- seconds between two boils
		fan = { speed = 1.5 }, -- radians/s
		rainOutside = { Low = 60, Medium = 130, High = 220 },
		panes = { -- window glass, as HouseBuilder cuts it: rain runs down the outside
			{ center = v3(-210, 72, 102.5), size = v3(224, 72, 0.4) },
			{ center = v3(0, 86, 152.5), size = v3(48, 52, 0.4) },
			{ center = v3(158, 73, 122.5), size = v3(108, 70, 0.4) },
			{ center = v3(290, 73, 122.5), size = v3(108, 70, 0.4) },
		},
		paneRate = 0.0016, -- drops a second per square stud
		cups = { v3(-206, 35.4, 9), v3(-172, 35.4, 20) }, -- breakfast tea on the kitchen table
		cupRate = 2.5,
		trainRate = 12,
		pendulum = { degrees = 9, seconds = 1.6 },
		-- the flooded bathroom, particles a second at each mark
		water = { mist = 9, whirl = 7, fall = 14, bubbles = 3, dust = 9 },
		-- foam that goes round in the whirl (turns a second), and rings that widen on the water: each `seconds` long, by `grow` of its size; how many of the nearest move
		rings = { most = { Low = 0, Medium = 8, High = 16 }, seconds = 5, grow = 0.3, look = 0.5, spin = 0.22 },
		wake = { most = { Low = 1, Medium = 2, High = 5 }, high = 11, slow = 14, rate = 46, look = 0.1 }, -- planes that raise spray: below `high` studs over the water, faster than `slow`; `look` = seconds between two choices
	},

	-- QUALITY ----------------------------------------------------------------------------------------------------
	Quality = {
		start = { phone = "Medium", console = "High", computer = "High" } :: { [string]: Level },
		grace = 4, -- seconds after joining that do not count: everything is loading
		soon = 25, -- in the first seconds, below `dropSoon` fps, one slow reading is enough: the opening film plays now
		dropSoon = 30, -- during a film at any time: only below this, and never under `filmLeast`
		filmLeast = "Medium" :: Level, -- its sun needs shadows
		window = 2, -- seconds of frames averaged per reading
		drop = { phone = 40, console = 45, computer = 45 } :: { [string]: number }, -- fps below this ...
		dropFor = 4, -- ... for this long: one level down
		raise = { phone = 52, console = 56, computer = 57 } :: { [string]: number },
		raiseFor = 25,
		settle = 5, -- seconds after a step down before we look what it was worth
		cap = 30, -- frames a second a phone allows to save power. Before and after the step within `near` of it: no slow device, back up
		near = 2,
		floorFor = 60, -- seconds until we forget that, twice as long each time it turns out true again
		retry = 90, -- seconds before trying again a level that was too heavy; doubles every time
		hitch = 0.25, -- longer frames are loading or a hidden window, not load
		globalShadows = { Low = false, Medium = true, High = true },
		lampShadows = { Low = false, Medium = false, High = true },
		lighten = { -- client/Lighten: what of the map need not be drawn
			least = { Low = 0.09, Medium = 0.015, High = 0 }, -- loose dressing smaller than this share of its distance: about 30 pixels of a phone, 5, never
			largest = 40, -- studs: nothing longer counts as loose dressing
			lampFar = { Low = 170, Medium = 260, High = 1e4 }, -- lamps further away are out
			lampThrough = { Low = 110, Medium = 160, High = 200 }, -- and so are lamps of other rooms, seen through a door
			cell = 24, -- studs: what lies together comes and goes together
			area = 72, -- studs: asked first, for all of them at once
			margin = 2, -- openings count as this much wider, for their frames
			high = 1000, -- studs: above that is no map
			eye = 16, -- studs: for a lens anywhere in a cell this big, the same is needed
			ahead = 16, -- studs: what comes into view within so many is shown a little at a time before; 0.2 seconds at full boost
			-- to switch parts costs too (Roblox builds its batches anew): on High only what stays out of sight, and what is worth it
			rest = { Low = 0.5, Medium = 0.5, High = 2 }, -- seconds something must have been needless before it goes
			tiny = { Low = 0, Medium = 0, High = 4 }, -- studs: groups without a bigger part never go
			budget = 24, -- parts a frame shown before their time, or hidden
			lamp = 8, -- and a lamp counts as so many
			spots = 40, -- groups of things of the next cell on our way, worked out in a frame
			kept = 400, -- cells remembered
			plain = 12, -- studs: on Low, smaller dressing has colour only and no Roblox material: many kinds become one
			sheets = { Low = -1, Medium = 0.7, High = 1 }, -- of a shaft of light (SoftLight.beam): none, the inner two, all
			standIns = { crown = "soft_ball_S", hedge = "soft_box_LLL" }, -- on Low: the trees behind the windows, 2900 triangles each, are these
			leaf = Color3.fromRGB(66, 112, 58),
		},
		-- The place file is lit for shadows (brightness 8, exposure 0.18, sky 0.5; numbers chosen by eye in Studio). Low has none, so it gets its own, flatter light:
		-- brightness 1.8, exposure 0, sky 0.35, as it was before
		brightness = { Low = 0.225, Medium = 1, High = 1 }, -- of the sun: without shadows it reaches every corner
		exposure = { Low = -0.18, Medium = 0, High = 0 }, -- added to the place's own: without shadows white walls glare
		sky = { Low = 0.7, Medium = 1, High = 1 }, -- of the sky's light on everything, indoors too when there are no shadows
		ambient = { -- what is left where no light falls; Effects leans it to whoever lives in the room
			Low = Color3.new(0.8, 0.77, 0.73),
			Medium = Color3.new(0.82, 0.78, 0.72),
			High = Color3.new(0.82, 0.78, 0.72),
		},
		outdoor = {
			Low = Color3.new(0.5, 0.52, 0.56),
			Medium = Color3.new(0.58, 0.58, 0.6),
			High = Color3.new(0.58, 0.58, 0.6),
		},
		-- What else the place file sets for the shadowed look, as Low keeps it: fog, grade, bloom, shine
		low = {
			Lighting = { EnvironmentSpecularScale = 0.8 },
			Atmosphere = { Density = 0.28, Haze = 1.4 },
			HouseGrade = { Contrast = 0.08, Saturation = 0.08 },
			HouseBloom = { Intensity = 0.35, Threshold = 1.4 },
		} :: { [string]: { [string]: number } },
		rays = { Low = false, Medium = false, High = true }, -- Lighting.HouseRays
	},
	Settings = { quality = "Quality", reducedShake = "ReduceShake", reducedFlash = "ReduceFlash" }, -- keys read from ctx.Settings
}
