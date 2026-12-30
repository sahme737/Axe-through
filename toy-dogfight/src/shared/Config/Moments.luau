--!strict
-- One moving moment per room (docs/LOOK.md 3 and 12): numbers and colours of Controllers/Moments, client/Cartoon and client/SunBeams.
-- Decoration only: nothing here touches a plane. Studs and seconds.
local v3 = Vector3.new
local rgb = Color3.fromRGB

return {
	lowRate = 15, -- frames a second on Low, where only the cat and the coat move

	-- The giant cat outside the kitchen window (Shared/CatModel). `at` = under its belly; it faces -Z, through the glass
	Cat = {
		at = CFrame.new(-182, 35, 121.5), -- on "CatLedge"
		glass = 102.6, -- z of the pane, outside
		sees = 170, -- it follows the nearest plane this far
		yaw = 40, -- degrees its head turns, at the most
		pitch = 28,
		follow = 5, -- 1/s; the eyes are quicker than the head
		eyes = 14,
		slide = 0.5, -- studs a pupil moves when its model does not say
		near = 30, -- studs from the glass in front of it: it cannot resist
		again = 8, -- seconds between two bats
		bat = { up = 0.16, hold = 0.22, down = 0.45, turn = 95 }, -- degrees, when the paw does not say how it taps
		print = { seconds = 3.5, size = 2.2, clear = 0.45, color = rgb(238, 240, 232), out = 5 }, -- out: studs to the side of the paw
		blink = { every = 4.3, shut = 0.16 },
		tail = { degrees = 10, seconds = 3.1 },
	},

	-- The long coat in the hall is hiding a toy bear
	Bear = {
		near = 80, -- your plane, from the coat, seen from above
		again = 20,
		taps = 2,
		tap = 0.28, -- seconds each
		lift = 24, -- degrees of the toe
		peek = 0.35, -- seconds to come out
		least = 0.9, -- it looks at least so long, then until you look back or for `most`
		most = 5,
		shut = 0.12,
		look = 14, -- degrees from the middle of your view that count as looking
		back = 1.6, -- studs the eyes hide behind the coat
		hat = { up = 1.6, tip = 24 },
		flap = 25,
	},

	-- Loose popcorn on the living room rug: it hops out of the bowl when a fort is hit, and lies there a while
	Popcorn = {
		count = 6,
		again = 2.5, -- seconds between two frights
		up = { 20, 34 }, -- studs/s
		out = { 5, 13 },
		gravity = 60,
		bounce = 0.42,
		size = 1.5,
		lies = 5, -- seconds, then it shrinks away
		colors = { rgb(236, 226, 198), rgb(228, 196, 118) },
	},

	-- Once a match, from its place along the terrace. It arrives with the final whistle
	Snail = { travel = 110, stretch = 0.05, seconds = 2.6 },

	Cloth = { swing = 42, twist = 9, seconds = 1.9, gust = 7.3 },

	-- The cartoon on the television: a cat in a bathtub after a paper plane. Muted, so a plane crossing it is a clear dark shape
	Cartoon = {
		rate = 12, -- frames a second
		hide = 3, -- seconds under the tub when a fort loses a stage
		sky = { rgb(112, 146, 150), rgb(196, 176, 142) },
		sun = rgb(214, 190, 140),
		far = rgb(110, 134, 120),
		near = rgb(88, 116, 92),
		ground = rgb(74, 98, 78),
		tub = rgb(206, 200, 186),
		rim = rgb(182, 174, 160),
		feet = rgb(150, 122, 76),
		cat = rgb(172, 112, 66),
		stripe = rgb(126, 76, 46),
		dark = rgb(52, 44, 44),
		paper = rgb(222, 216, 200),
		fold = rgb(176, 170, 158),
		foam = rgb(214, 222, 220),
	},

	-- Six shafts of sun from the window bays to the floor, and gold dust in them. High and Medium
	Sun = {
		fallback = v3(0.35, 0.55, 0.76), -- towards the sun, where nobody can be asked
		bays = { -- middle of the glass, width
			{ at = v3(-238, 80, 102), wide = 40 },
			{ at = v3(-126, 80, 102), wide = 40 },
			{ at = v3(0, 90, 152), wide = 34 },
			{ at = v3(131, 80, 122), wide = 38 },
			{ at = v3(185, 80, 122), wide = 38 },
			{ at = v3(290, 80, 122), wide = 44 },
		},
		reach = 170,
		far = 165, -- studs from the lens to the middle of a shaft: beyond it is not drawn, so that few lie over each other
		clear = 0.9, -- where it is brightest: the middle, at the glass
		color = rgb(255, 226, 170),
		dust = { rate = 9, color = rgb(255, 212, 130), glow = 0.6, clear = 0.35, size = 0.34 },
		swirl = { within = 12, gap = 0.1, count = 3, pool = 3 },
	},
}
