--!strict
-- The cutscenes as data: when each shot ends, where the camera stands, its light, the words and the sounds. The script, word for word: docs/SCRIPT.md.
-- Who does what in them: client/Story/<Set>.luau. Played by client/Controllers/Cutscene.luau.
-- Camera keys: { eye, looks at, vertical field of view, roll? } in the set's own studs; it moves from `from` to `till` over the shot.
-- Words: at most 8 a line, 9 lines in the opening, 6 in the others, a third of a second a word. Sounds: names of Config/Sounds.

export type Key = { any } -- { Vector3 eye, Vector3 at, number fov, number? roll in degrees }
export type Shot = {
	name: string,
	to: number, -- the shot ends here, seconds from the start
	from: Key,
	till: Key,
	look: string,
	play: number?, -- the scene's own clock when the shot starts; left out: the film's
	who: { string }, -- whom or what it is about: must be seen (tests/story.luau)
	face: boolean?, -- and from the front
	wide: boolean?, -- a picture of a place: they may be small
	since: number?, -- seconds into the shot: earlier it is only on its way
	least: number?, -- share of the shot it is in the picture, if it leaves
	blur: { number }?, -- { sharp at this distance, soft beyond by this many studs }
	shake: number?, -- studs, dying away over the shot
	ease: boolean?, -- false: the camera moves evenly
	hand: number?, -- somebody holds the camera: 1 = in the middle of an attack
	slow: { number }?, -- { from, to (seconds into the shot), how fast the scene runs meanwhile }. The next shot says with `play` where it goes on
	fade: { any }?, -- { another look, from, to (seconds into the shot) }: the light changes while we watch
}
export type Line = { at: number, to: number, text: string, who: string? }
export type Sound = { at: number, name: string, volume: number?, pitch: number? }
export type Loop = { name: string, from: number, to: number, volume: { number }, pitch: number? } -- volume: at the start, at the end
export type Track = { at: number, name: string, soft: boolean? } -- soft: it comes up slowly (Sounds.MusicFade); else on its first beat
export type Film = {
	set: string,
	time: number,
	shots: { Shot },
	lines: { Line },
	sounds: { Sound },
	short: number, -- the 3 seconds shown to who has seen it start here
	music: string?, -- Sounds.Music; silence if nothing is said
	loops: { Loop }?, -- engines
	tracks: { Track }?, -- other music from here on; a name that is none in Sounds.Music: silence
	black: number?, -- from here on black: the propeller has filled the lens
	title: number?, -- from here on black, and the name of the operation (Config/Ops)
	real: boolean?, -- in the real house, if it stands
	hold: boolean?, -- its last picture stays until the new map is there
}
export type Look = {
	sun: Vector3, -- towards the sun, in the set
	bright: number,
	ambient: Color3,
	outdoor: Color3,
	exposure: number,
	tint: Color3,
	contrast: number,
	saturation: number,
	bloom: number,
	lamps: { [string]: number }?, -- the set's own lamps, times their strength; not named = 1
}

local v3, rgb = Vector3.new, Color3.fromRGB
local Story = {}

Story.Wide = 2.17 -- the picture's width by its height, at least: a squarer screen gets black bars
Story.Voices = { ROOK = rgb(255, 92, 72), ["UNKNOWN VOICE"] = rgb(150, 196, 255), YOU = rgb(255, 255, 255) } :: { [string]: Color3 } -- others: orange

Story.SkipSize = 74
Story.Fade = 0.25 -- out of the last picture into the game
Story.Short = 3 -- seconds, once it was seen
Story.House = 5 -- seconds to wait for the real living room
Story.FlyNow = 3 -- from this second of a film that ends in the air SKIP says so
Story.SkipWords = { skip = "SKIP", fly = "FLY NOW", wait = "READY!" } -- wait: tapped, but the map is still coming
Story.TrailLeast = 3 -- seconds of the trail; then it ends as soon as the map is there and nobody is in the middle of a sentence
Story.Hold = 14 -- seconds the last picture of the trail waits for the map

-- Light -------------------------------------------------------------------------------------------------------------
-- Two worlds: the gold of the evening before, and after it teal and graphite with fire in it.
local LOW = v3(-0.158, 0.394, -0.905) -- the evening sun, straight through the window
local function look(
	sun: Vector3,
	bright: number,
	ambient: Color3,
	exposure: number,
	tint: Color3,
	contrast: number,
	saturation: number,
	bloom: number,
	lamps: any?
): Look
	return {
		sun = sun,
		bright = bright,
		ambient = ambient,
		outdoor = ambient:Lerp(rgb(110, 118, 140), 0.12),
		exposure = exposure,
		tint = tint,
		contrast = contrast,
		saturation = saturation,
		bloom = bloom,
		lamps = lamps,
	}
end
local COLD, STEEL = rgb(222, 240, 250), rgb(206, 232, 246)
Story.Looks = {
	golden = look(LOW, 3.5, rgb(118, 100, 104), 0.12, rgb(255, 244, 226), 0.14, 0.04, 0.3),
	close = look(LOW, 3.4, rgb(120, 102, 106), 0.1, rgb(255, 242, 224), 0.14, 0.04, 0.3),
	-- the light goes
	storm = look(LOW, 1.5, rgb(70, 82, 94), 0.14, COLD, 0.2, -0.08, 0.6, { sky = 0.3, fill = 1.3, dial = 0.5, key = 0.25, jar = 0 }),
	window = look(LOW, 0.6, rgb(56, 68, 84), 0.08, STEEL, 0.24, -0.1, 0.8, { sky = 0.12, fill = 0.7, dial = 0.4, key = 0, jar = 0 }),
	attack = look(
		LOW,
		0.5,
		rgb(74, 84, 102),
		0.2,
		rgb(236, 240, 246),
		0.22,
		0,
		0.7,
		{ sky = 0.3, fill = 1.2, dial = 0.3, key = 0.3, jar = 0 }
	),
	jar = look(LOW, 0.45, rgb(66, 76, 94), 0.2, rgb(236, 240, 246), 0.22, 0, 0.6, { sky = 0.2, fill = 1, dial = 0.3, key = 0, jar = 0.5 }),
	hearth = look(
		v3(-0.5, 0.3, -0.81),
		0.2,
		rgb(24, 28, 40),
		0.1,
		rgb(255, 238, 224),
		0.3,
		0.02,
		0.7,
		{ sky = 0, fill = 0.2, key = 0, jar = 0 }
	),
	hero = look(
		LOW,
		0.5,
		rgb(68, 76, 96),
		0.12,
		rgb(246, 242, 244),
		0.22,
		0.02,
		0.6,
		{ sky = 0.2, fill = 1, dial = 0.2, key = 0, jar = 0 }
	),
	-- the shop: moonlight outside, sodium and searchlights inside
	wreck = look(v3(0.5, 0.5, -0.7), 1.1, rgb(48, 58, 80), 0.14, COLD, 0.26, -0.02, 0.6),
	street = look(v3(-0.45, 0.6, 0.66), 1.2, rgb(40, 52, 82), 0.1, STEEL, 0.26, 0, 0.8),
	stock = look(v3(0.3, 0.9, 0.3), 0.3, rgb(50, 58, 80), 0.3, rgb(236, 242, 250), 0.26, 0.02, 0.7),
	speech = look(
		v3(0.3, 0.9, 0.3),
		0.1,
		rgb(36, 44, 60),
		0.3,
		rgb(250, 240, 234),
		0.28,
		0.02,
		0.6,
		{ fort = 0.4, squad = 0.35, shelves = 0.3 }
	),
	peek = look(v3(0.3, 0.9, 0.3), 0.15, rgb(27, 36, 52), 0.34, rgb(234, 242, 252), 0.26, 0, 0.6),
	-- the bathroom: the sun just over the edge, blood orange behind them; whoever stands before it still has a face
	bath = look(v3(0.62, 0.1, -0.75), 4.2, rgb(78, 94, 108), 0.24, rgb(255, 240, 226), 0.2, 0.08, 0.6),
	deck = look(v3(0.62, 0.24, -0.75), 3.4, rgb(76, 88, 102), 0.22, rgb(255, 238, 224), 0.2, 0.04, 0.6),
	-- the museum: moon through the dome
	museum = look(v3(0.25, 0.86, -0.44), 1.5, rgb(38, 46, 72), 0.1, rgb(228, 238, 255), 0.28, -0.02, 0.8),
	eyes = look(v3(0.25, 0.86, -0.44), 0.6, rgb(28, 32, 50), 0.12, rgb(246, 234, 236), 0.3, 0.02, 0.9),
	roof = look(v3(-0.3, 0.6, 0.75), 2, rgb(44, 54, 74), 0.14, rgb(232, 240, 250), 0.26, -0.06, 0.6),
	cage = look(LOW, 0.7, rgb(38, 42, 60), 0.12, rgb(246, 240, 238), 0.28, 0, 0.6),
	dusk = look(
		LOW,
		0.12,
		rgb(20, 26, 44),
		0.08,
		rgb(222, 232, 252),
		0.3,
		-0.06,
		0.8,
		{ sky = 0.15, dial = 0.2, key = 0.1, fill = 0.4, jar = 0, candle = 0.3, again = 0.2, cage = 0.2 }
	),
} :: { [string]: Look }

-- Sound -------------------------------------------------------------------------------------------------------------
-- What is the same in every film: static before a voice on the radio, one heavy hit under the title
Story.Radio = { TOWER = true, ROOK = true } :: { [string]: boolean }
Story.Static = 0.3 -- seconds before the voice
Story.Hit = "FilmHit"
local function swarm(i: number, from: number, to: number): Loop -- one of five engines, nearer and nearer
	return { name = "EngineOther", from = from, to = to, volume = { 0.05, 0.9 }, pitch = ({ 0.55, 0.7, 0.62, 0.84, 0.48 })[i] }
end
local function drone(at: number): Track -- under Rook, from its beginning. "Silence" a MusicFade before the attack: never both
	return { at = at, name = "FilmDrone", soft = true }
end

-- Films -------------------------------------------------------------------------------------------------------------
Story.Films = {
	-- "The Ambush"
	opening = {
		set = "Opening",
		real = true,
		time = 30,
		black = 29.92,
		short = 27,
		tracks = {
			{ at = 10.78, name = "FilmAttack" },
			{ at = 19.2, name = "Silence" },
			drone(20.4),
			{ at = 24.2, name = "Silence" },
			{ at = 25.6, name = "FilmFinale" },
		}, -- before it only the room and the tea
		loops = {
			swarm(1, 6.6, 10.2),
			swarm(2, 7.1, 10.2),
			swarm(3, 7.7, 10.2),
			swarm(4, 8.3, 10.2),
			swarm(5, 8.9, 10.2),
		},
		shots = {
			{
				name = "evening",
				to = 3.3,
				look = "golden",
				who = { "maddox", "hatch" },
				wide = true,
				from = { v3(13.6, 15.6, 23), v3(0.6, 4, -6), 48 },
				till = { v3(11.4, 12.6, 20), v3(1, 4.2, -6), 48 },
				blur = { 28, 60 },
			},
			{
				name = "you",
				to = 6,
				look = "close",
				who = { "you" },
				face = true,
				from = { v3(14.8, 3.2, -8.4), v3(19.6, 2.9, -1.6), 48 },
				till = { v3(15.5, 3.1, -7.5), v3(19.5, 3.2, -1.6), 43 },
				blur = { 7.6, 18 },
			},
			{
				name = "rings",
				to = 8.1,
				look = "close",
				fade = { "storm", 0.3, 1.5 },
				who = { "tea" },
				from = { v3(7.4, 12.4, 6.4), v3(3, 5, -3.4), 42 },
				till = { v3(5, 9.4, 1.6), v3(2.8, 5.2, -3.4), 38 },
				blur = { 9, 20 },
				hand = 0.3,
			},
			{
				name = "faces",
				to = 9.4,
				look = "storm",
				who = { "maddox", "hatch" },
				face = true,
				from = { v3(-9.4, 1.8, -5), v3(-9, 3.3, 5), 42 },
				till = { v3(-9.2, 1.8, -3.6), v3(-9, 3.4, 5), 40 },
				blur = { 10, 26 },
				hand = 0.4,
			},
			{
				name = "window",
				to = 10.6,
				look = "window",
				who = { "maddox", "hatch" },
				wide = true,
				from = { v3(-9, 2.4, 14.4), v3(-12, 27, -80), 40 },
				till = { v3(-9.1, 2.6, 12.6), v3(-13, 28, -80), 40 },
				hand = 0.3,
			},
			{
				name = "break",
				to = 12.4,
				play = 10.32,
				look = "window",
				who = { "raider" },
				wide = true,
				least = 0.55,
				slow = { 0.32, 1.42, 0.26 }, -- nobody breathes
				from = { v3(-7, 13, -38), v3(-9, 25, -99), 56 },
				till = { v3(-7, 13.6, -35), v3(-9, 25, -99), 60 },
				shake = 0.6,
				hand = 0.5,
			},
			{
				name = "strafe",
				to = 14.6,
				play = 12.4,
				look = "attack",
				who = { "cup" },
				from = { v3(-11, 2, 17.6), v3(1.6, 6.4, -1), 50 },
				till = { v3(-9.6, 1.8, 16.8), v3(2.4, 9.6, -1), 54 },
				shake = 0.5,
				hand = 1,
			},
			{
				name = "scramble",
				to = 17.6,
				look = "attack",
				who = { "ally" },
				least = 0.6,
				from = { v3(-8, 3, 28), v3(4, 4, 11), 50 },
				till = { v3(-7, 6, 29.4), v3(-21, 11, 15), 54 },
				hand = 1,
			},
			{
				name = "jar",
				to = 20.4,
				look = "jar",
				who = { "maddox" },
				face = true,
				since = 0.4,
				from = { v3(-17.4, 3.2, 14.4), v3(-6.2, 2.95, 8.8), 40 },
				till = { v3(-15, 3.6, 13.2), v3(-6.2, 3.5, 8.8), 32 },
				blur = { 10, 30 },
				hand = 0.6,
			},
			{
				name = "rook",
				to = 23.4,
				look = "hearth",
				who = { "rook" },
				face = true,
				from = { v3(-37.6, 3.4, 0.2), v3(-51, 7.6, 2.4), 40 },
				till = { v3(-41, 4.4, 0.8), v3(-51, 8.15, 2.4), 36 },
				blur = { 12, 40 },
			},
			{
				name = "goggles",
				to = 25.6,
				look = "hero",
				who = { "you" },
				face = true,
				from = { v3(7.8, 2.4, 9.8), v3(16.4, 3.35, 12.2), 40 },
				till = { v3(9.8, 2.6, 10.4), v3(16.4, 3.8, 12.2), 35 },
				blur = { 7.4, 16 },
				hand = 0.25,
			},
			{
				name = "throttle",
				to = 26.9,
				look = "hero",
				who = { "plane" },
				from = { v3(12.4, 1.5, 7.6), v3(19, 4.4, 12), 50 },
				till = { v3(12, 1.5, 8), v3(19, 4.6, 12), 46 },
				blur = { 8, 26 },
				hand = 0.5,
			},
			{
				name = "go",
				to = 30,
				look = "hero",
				who = { "plane" },
				from = { v3(-22, 1, 13), v3(20, 4.2, 12.2), 15 },
				till = { v3(-20.6, 1.5, 12.6), v3(20, 5, 12.2), 38 },
				hand = 0.5,
			},
		},
		lines = {
			{ at = 0.5, to = 3.1, text = "Sunday, 6:40 PM. The last quiet night." },
			{ at = 3.5, to = 5.9, who = "TOWER", text = "All pilots, stand down. You earned it." },
			{ at = 6.9, to = 8.8, who = "TOWER", text = "Contacts inbound. Dozens of them!" },
			{ at = 12.5, to = 14.4, who = "TOWER", text = "They're in the house! SCRAMBLE!" },
			{ at = 15.9, to = 17.8, who = "HATCH", text = "I'm hit! I'm going down!" },
			{ at = 18.7, to = 20.3, who = "MADDOX", text = "Forget us! GO!" },
			{ at = 21.5, to = 23.3, who = "ROOK", text = "Your squadron is finished." },
			{ at = 23.8, to = 25.5, who = "YOU", text = "You took my team." },
			{ at = 27.2, to = 28.9, who = "YOU", text = "Now I take everything." },
		},
		sounds = {
			{ at = 10.78, name = "SmashGlass" },
			{ at = 10.79, name = "FilmHit" },
			{ at = 10.86, name = "SmashGlass", pitch = 0.5 },
			{ at = 11.9, name = "FlyBy" },
			{ at = 12.6, name = "Gun" },
			{ at = 12.75, name = "Gun" },
			{ at = 12.9, name = "Gun" },
			{ at = 13.1, name = "BigBoom" },
			{ at = 13.2, name = "SmashCrockery" },
			{ at = 14.1, name = "FlyBy" },
			{ at = 14.7, name = "Launch" },
			{ at = 15.3, name = "Gun" },
			{ at = 15.5, name = "Gun" },
			{ at = 15.72, name = "PlaneBurst" },
			{ at = 16.9, name = "FlyBy" },
			{ at = 18.2, name = "Stomp" },
			{ at = 18.3, name = "SmashGlass", volume = 0.3 },
			{ at = 25.7, name = "PlaneStart" },
			{ at = 27, name = "Launch" },
			{ at = 28.2, name = "RocketBoom" },
			{ at = 29.5, name = "FlyBy" },
		},
	},
	-- straight after the opening, and while the map changes
	trail = {
		set = "Shop",
		time = 8,
		short = 5,
		hold = true,
		tracks = { drone(5.2) },
		shots = {
			{
				name = "wreck",
				to = 3,
				play = 0.3,
				look = "wreck",
				who = { "you" },
				face = true,
				from = { v3(11.6, 1.8, 4), v3(1.6, 2.5, -3.6), 42 },
				till = { v3(9.4, 2.2, 1.6), v3(2.4, 2.85, -3.6), 36 },
				blur = { 10, 26 },
				hand = 0.25,
			},
			{
				name = "street",
				to = 5.2,
				play = 10,
				look = "street",
				who = { "plane" },
				wide = true,
				since = 0.3,
				least = 0.7,
				from = { v3(388, 2.6, 76), v3(399, 18, 0), 50 },
				till = { v3(389, 3, 71), v3(400, 22, 0), 50 },
				hand = 0.3,
			},
			{
				name = "keep",
				to = 8,
				play = 20.6,
				look = "stock",
				who = { "fort" },
				from = { v3(789, 2, 60), v3(800.6, 16, -8), 48 },
				till = { v3(793, 2.6, 50), v3(800.6, 21, -8), 52 },
			},
		},
		lines = {
			{ at = 0.6, to = 2.8, who = "YOU", text = "He left a trail. Big mistake." },
			{ at = 6, to = 7.8, who = "ROOK", text = "Let them come." },
		},
		sounds = {
			{ at = 3.1, name = "FlyBy" },
			{ at = 5.2, name = "Stomp", volume = 0.5 },
			{ at = 5.4, name = "ShipCreak", volume = 0.5 },
		},
	},
	-- "Operation Midnight"
	toystorm = {
		set = "Shop",
		time = 20,
		short = 17,
		title = 18.8,
		tracks = { drone(6), { at = 12.4, name = "Silence" }, { at = 13.7, name = "FilmAttack" }, { at = 17.8, name = "Silence" } },
		shots = {
			{
				name = "tag",
				to = 1.5,
				play = 0.6,
				look = "wreck",
				who = { "tag" },
				from = { v3(5.6, 2.6, 9.4), v3(0.6, 2.2, 1.6), 32 },
				till = { v3(4.6, 2.4, 7.6), v3(0.4, 2.1, 1.7), 30 },
				blur = { 8, 16 },
				hand = 0.25,
			},
			{
				name = "wreck",
				to = 3.8,
				play = 1.3,
				look = "wreck",
				who = { "you" },
				face = true,
				from = { v3(11, 1.8, 3.4), v3(1.8, 2.25, -3.6), 42 },
				till = { v3(9.2, 2.2, 1.4), v3(2.4, 2.85, -3.6), 36 },
				blur = { 9, 26 },
				hand = 0.25,
			},
			{
				name = "street",
				to = 6,
				play = 10,
				look = "street",
				who = { "plane" },
				wide = true,
				since = 0.3,
				least = 0.7,
				from = { v3(388, 2.6, 76), v3(399, 18, 0), 50 },
				till = { v3(389, 3, 71), v3(400, 22, 0), 50 },
				hand = 0.3,
			},
			{
				name = "keep",
				to = 9.4,
				play = 21,
				look = "stock",
				who = { "fort" },
				from = { v3(789, 1.8, 62), v3(800.6, 12, -8), 46 },
				till = { v3(795, 3, 46), v3(800.6, 24, -8), 56 },
			},
			{
				name = "ranks",
				to = 11.3,
				play = 30,
				look = "stock",
				who = { "squad" },
				from = { v3(805.6, 41, -11.1), v3(797, 12, 16), 56 },
				till = { v3(803.6, 39.4, -11.6), v3(798, 10, 18), 54 },
			},
			{
				name = "rook",
				to = 13.7,
				play = 32,
				look = "speech",
				who = { "rook" },
				face = true,
				from = { v3(795.6, 30.3, 6.6), v3(800, 31.8, -5.6), 38 },
				till = { v3(797, 30.8, 3), v3(800, 32.3, -5.6), 34 },
				blur = { 12, 50 },
			},
			{
				name = "engines",
				to = 15.4,
				play = 35,
				look = "stock",
				who = { "engine" },
				least = 0.6,
				from = { v3(777, 1.5, 38), v3(784, 4.4, 24), 48 },
				till = { v3(785, 1.7, 38), v3(787, 4.6, 24), 48 },
				hand = 0.8,
			},
			{
				name = "dark",
				to = 20,
				play = 40.4,
				look = "peek",
				who = { "you" },
				face = true,
				from = { v3(813.4, 3.4, 34.6), v3(817.4, 2.6, 45.4), 29 },
				till = { v3(815.4, 3.6, 38), v3(817.4, 3.45, 45.4), 25 },
				blur = { 9, 30 },
			},
		},
		lines = {
			{ at = 0.5, to = 3.4, who = "YOU", text = "Every one of his planes came from here." },
			{ at = 6.7, to = 9.2, who = "TOWER", text = "That's a fortress. You'd need an army." },
			{ at = 11.6, to = 13.5, who = "ROOK", text = "At dawn, we finish them!" },
			{ at = 16.5, to = 18.5, who = "YOU", text = "He's not getting a dawn." },
		},
		sounds = {
			{ at = 3.9, name = "FlyBy" },
			{ at = 6, name = "Stomp", volume = 0.5 },
			{ at = 6.2, name = "ShipCreak", volume = 0.5 },
			{ at = 13.7, name = "PlaneStart" },
		},
	},
	-- "Operation Deep Water"
	rubberduck = {
		set = "Duck",
		time = 20,
		short = 17,
		title = 18.8,
		tracks = { drone(0), { at = 11.7, name = "Silence" }, { at = 13, name = "FilmAttack" }, { at = 18, name = "Silence" } },
		shots = {
			{
				name = "ship",
				to = 3,
				look = "bath",
				who = { "ship" },
				from = { v3(-48.6, 1.6, 43.6), v3(-2, 19, 0), 46 },
				till = { v3(-44, 1.8, 40), v3(-2, 21, 0), 48 },
				hand = 0.2,
			},
			{
				name = "guns",
				to = 4.6,
				look = "deck",
				who = { "gun" },
				from = { v3(-21, 9.4, 17), v3(-4, 12, 2), 40 },
				till = { v3(-19, 9.4, 14.4), v3(-4, 12.4, 2), 38 },
				blur = { 15, 40 },
				hand = 0.3,
			},
			{
				name = "rook",
				to = 7.6,
				look = "deck",
				who = { "rook" },
				face = true,
				from = { v3(-12.8, 11.2, -0.4), v3(-5, 14.45, -8), 40 },
				till = { v3(-11.6, 11.8, -1.8), v3(-5, 14.85, -8), 34 },
				blur = { 13, 50 },
			},
			{
				name = "stare",
				to = 10.4,
				look = "deck",
				who = { "hatch" },
				face = true,
				from = { v3(-13.2, 10.8, 7), v3(-18.8, 13.4, -2), 40 },
				till = { v3(-14.2, 11.4, 5.4), v3(-18.8, 13.9, -2), 34 },
				blur = { 9, 40 },
				hand = 0.25,
			},
			{
				name = "fin",
				to = 13,
				look = "bath",
				who = { "fin" },
				from = { v3(-41, 1.5, 21), v3(-24, 6, 2), 46 },
				till = { v3(-39, 1.6, 18.4), v3(-24, 6.6, 2), 46 },
				hand = 0.3,
			},
			{
				name = "maddox",
				to = 15.4,
				look = "deck",
				who = { "maddox" },
				face = true,
				since = 0.5,
				from = { v3(-30.6, 11.4, 9), v3(-23.4, 12.6, -0.6), 40 },
				till = { v3(-28.4, 12, 7.2), v3(-23.4, 13.6, -0.6), 32 },
				blur = { 9, 40 },
				hand = 0.7,
			},
			{
				name = "low",
				to = 17,
				look = "bath",
				who = { "plane" },
				least = 0.7,
				from = { v3(-44, 1.4, 14), v3(-41.4, 8.4, -60), 25 },
				till = { v3(-44, 1.4, 15), v3(-41.4, 15, -60), 44 },
				hand = 0.8,
			},
			{
				name = "you",
				to = 20,
				play = 30,
				look = "bath",
				who = { "you" },
				face = true,
				from = { v3(-52.6, 7, -21), v3(-47.6, 8.1, -34), 32 },
				till = { v3(-51.4, 7.6, -16.6), v3(-47.6, 9.1, -30.4), 27 },
				blur = { 14, 50 },
				hand = 0.5,
			},
		},
		lines = {
			{ at = 4.9, to = 7.4, who = "ROOK", text = "Your pilot will come. They always do." },
			{ at = 8.2, to = 10.1, who = "HATCH", text = "Then you should be scared." },
			{ at = 13.5, to = 15.3, who = "MADDOX", text = "It's a trap! Turn back!" },
			{ at = 16.5, to = 18.6, who = "YOU", text = "I don't leave my team behind." },
		},
		sounds = {
			{ at = 0.4, name = "ShipCreak", volume = 0.6 },
			{ at = 3.1, name = "Clank" },
			{ at = 11.9, name = "ShipCreak" },
			{ at = 13.7, name = "Stomp", volume = 0.35 },
			{ at = 14.3, name = "Stomp", volume = 0.35 },
			{ at = 15.6, name = "FlyBy" },
			{ at = 16.7, name = "FlyBy" },
			{ at = 17, name = "Launch", volume = 0.7 },
		},
	},
	-- "Operation Boneyard"
	bigbones = {
		set = "Bones",
		time = 20,
		short = 17,
		title = 18.8,
		-- the drone stops with him
		tracks = { drone(0), { at = 7, name = "Silence" }, { at = 14, name = "FilmFinale" }, { at = 18.2, name = "Silence" } },
		shots = {
			{
				name = "hall",
				to = 3.4,
				look = "museum",
				who = { "rook" },
				wide = true,
				from = { v3(-15, 1.6, 21), v3(1, 19, -40), 58 },
				till = { v3(-12, 1.6, 15), v3(4, 21, -40), 58 },
			},
			{
				name = "egg",
				to = 7,
				look = "museum",
				who = { "rook", "egg" },
				face = true,
				from = { v3(-7.6, 6.5, 5.6), v3(2.6, 5.7, -3), 33 },
				till = { v3(-7.2, 6.8, 4.6), v3(2.5, 6, -3), 30 },
				blur = { 11, 40 },
			},
			{
				name = "wakes",
				to = 10,
				look = "eyes",
				who = { "rook", "skull" },
				from = { v3(-3.6, 5, 4.6), v3(4.4, 13.6, -7.4), 62 },
				till = { v3(-2.6, 5, 3.4), v3(5, 14, -7.4), 62 },
			},
			{
				name = "eye",
				to = 11.4,
				look = "eyes",
				who = { "skull" },
				from = { v3(7.6, 42, 4), v3(17.1, 47.6, -30.9), 40 },
				till = { v3(10.8, 44.4, -1), v3(17.1, 48.4, -30.9), 36 },
				hand = 0.4,
			},
			{
				name = "turn",
				to = 14,
				look = "eyes",
				who = { "rook" },
				face = true,
				since = 1.3,
				from = { v3(1.3, 5.2, -16), v3(2.3, 5.6, -4), 38 },
				till = { v3(1.7, 5.8, -12.8), v3(2.2, 6, -4), 33 },
				blur = { 10, 40 },
			},
			{
				name = "skylight",
				to = 16.6,
				look = "roof",
				who = { "you" },
				face = true,
				from = { v3(-1.4, 95, 7), v3(1, 98.65, 16.6), 42 },
				till = { v3(-0.4, 96, 9.4), v3(1, 99.1, 16.6), 38 },
				blur = { 10, 40 },
				hand = 0.25,
			},
			{
				name = "dive",
				to = 20,
				look = "roof",
				who = { "plane" },
				least = 0.6,
				slow = { 0.34, 1.35, 0.3 },
				from = { v3(4, 65, 3), v3(1.9, 97, -1), 50, 27 },
				till = { v3(4, 63, 3), v3(1.9, 97, -1), 60, 27 },
				shake = 0.5,
				hand = 0.7,
			},
		},
		lines = {
			{ at = 0.7, to = 3.2, who = "TOWER", text = "No fortress. No ship. Nowhere to run." },
			{ at = 3.9, to = 6.7, who = "ROOK", text = "I built one army. I'll build another." },
			{ at = 12.4, to = 13.9, who = "ROOK", text = "What... is that?" },
			{ at = 14.4, to = 16.3, who = "YOU", text = "This is for my team." },
			{ at = 17.1, to = 18.7, who = "YOU", text = "It ends tonight." },
		},
		sounds = {
			{ at = 0.5, name = "Stomp", volume = 0.25 },
			{ at = 1.5, name = "Stomp", volume = 0.25 },
			{ at = 2.5, name = "Stomp", volume = 0.25 },
			{ at = 5.3, name = "Clank" },
			{ at = 8.1, name = "FilmHit", volume = 0.6 },
			{ at = 10.1, name = "BossRoar", volume = 0.8 },
			{ at = 16.7, name = "FlyBy" },
			{ at = 16.9, name = "SmashGlass" },
			{ at = 16.97, name = "SmashGlass", pitch = 0.5 },
			{ at = 17.9, name = "Launch" },
		},
	},
	-- "The Order"
	epilogue = {
		set = "Epilogue",
		real = true,
		time = 12,
		short = 9,
		tracks = { drone(4.8), { at = 7.2, name = "Silence" }, { at = 8.4, name = "FilmBox" } },
		shots = {
			{
				name = "table",
				to = 2.6,
				look = "golden",
				who = { "maddox" },
				face = true,
				from = { v3(12.6, 4.4, 19.4), v3(9.4, 3.5, 6), 42 },
				till = { v3(12.2, 4.4, 18), v3(9.6, 3.6, 6), 41 },
				blur = { 9, 30 },
			},
			{
				name = "you",
				to = 5,
				look = "close",
				who = { "you" },
				face = true,
				from = { v3(9.8, 3.2, 14.4), v3(11.9, 4.9, 5), 36 },
				till = { v3(10.4, 3.4, 12.6), v3(13, 5.1, 5), 32 },
				blur = { 9, 24 },
			},
			{
				name = "cage",
				to = 8.4,
				look = "cage",
				who = { "rook" },
				face = true,
				from = { v3(-11.2, 6.2, 24.2), v3(-15.2, 6.35, 13.4), 36 },
				till = { v3(-12.6, 6.9, 20.4), v3(-15.3, 7.3, 13.4), 21 },
				blur = { 11, 30 },
			},
			{
				name = "box",
				to = 12,
				look = "dusk",
				who = { "box" },
				from = { v3(23, 2.8, 15.6), v3(12, 4.2, 4), 40 },
				till = { v3(19.6, 3.4, 11.4), v3(12.2, 4.6, 4), 36 },
				blur = { 12, 24 },
				hand = 0.15,
			},
		},
		lines = {
			{ at = 0.5, to = 2.5, who = "MADDOX", text = "I told you to forget us." },
			{ at = 3.2, to = 4.7, who = "YOU", text = "Never." },
			{ at = 5.9, to = 7.9, who = "ROOK", text = "You think I gave the orders?" },
			{ at = 9.4, to = 11.7, who = "UNKNOWN VOICE", text = "Rook has failed. Wake the others." },
		},
		sounds = {
			{ at = 5, name = "Clank", volume = 0.5 },
		},
	},
} :: { [string]: Film }

for _, film in Story.Films do
	for _, line in film.lines do
		if line.who and Story.Radio[line.who] then
			table.insert(film.sounds, { at = math.max(line.at - Story.Static, 0), name = "FilmRadio" })
		end
	end
	if film.title then
		table.insert(film.sounds, { at = film.title, name = Story.Hit })
	end
	table.sort(film.sounds, function(a: Sound, b: Sound): boolean
		return a.at < b.at
	end)
end

return Story
