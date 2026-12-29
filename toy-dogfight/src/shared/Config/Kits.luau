--!strict
-- Planes, missiles, and every look a player can earn. All prices are in earned coins (`parts` in code).
-- Team colour always stays on wing tips, tail and prop hub: a paint never hides which side you are on.

export type Kit = {
	id: string,
	name: string,
	role: string, -- shown on the card
	good: string, -- one strength, plain words
	weak: string, -- one weakness, plain words
	price: number, -- coins, the whole plane; 0 = everyone has it
	stars: number?, -- set: never sold; it is yours at this many stars from operations. Its price is then not used, and is above 0 so nobody starts with it
	unit: number, -- old: parts per piece weight, until services/Kits stops selling pieces
	order: number, -- in the hangar
	starter: boolean,
}

export type Missile = {
	id: string, -- Config.Combat.Weapons
	name: string,
	text: string, -- on the card, 8 words at most
	price: number,
	order: number,
}

export type Slot = "Paint" | "Decal" | "Trail" | "Burst" | "Propeller" | "Hat"

export type Cosmetic = {
	id: string,
	slot: Slot,
	name: string,
	price: number, -- parts; 0 = everyone owns it
	earn: string?, -- set: never sold, offered or given to bots; this says how to get it. Its price is not used, and is above 0 so nobody starts with it
	stars: number?, -- hats: yours at this many stars from operations; `earn` says the same in words
	level: number, -- pilot level needed to buy; 1 = none
	order: number,
	vip: boolean, -- true: could join the VIP set later. Until Syed creates VIP it is sold for parts like the rest
	-- Paint
	main: Color3?,
	accent: Color3?,
	material: Enum.Material?,
	reflectance: number?,
	pattern: string?, -- "plain" | "twoTone" | "stripes" | "checks" | "dots" | "splash" | "panels"
	-- Decal, Hat: drawn from parts by PlaneModel, no uploaded images
	design: string?,
	-- Trail, Burst: colours in order; Propeller uses the first two
	colors: { Color3 }?,
	style: string?, -- Trail "ribbon"|"twin"|"dots"|"dash"; Burst "bricks"|"confetti"|"stars"|"bubbles"|"paint"|"sparks"|"leaves"; Propeller "round"|"paddle"|"scythe"|"petal"|"spoon"|"ruler"
	width: number?, -- trail studs
	life: number?, -- trail seconds: kept short so trails never hide a fight
	glow: number?, -- 0..1 light emission
	blades: number?,
}

local rgb = Color3.fromRGB
local M = Enum.Material

-- Side-grades: nobody wins a duel by price (tools/balance.luau). Prices against pay: docs/OPS.md 9
local Planes: { [string]: Kit } = {
	sprout = { id = "sprout", name = "Sprout", role = "All-rounder", good = "Good at everything", weak = "Best at nothing", price = 0, unit = 0, order = 1, starter = true },
	dart = { id = "dart", name = "Dart", role = "Light", good = "Fast and quick to turn", weak = "Breaks easily", price = 450, unit = 10, order = 2, starter = false },
	bumble = { id = "bumble", name = "Bumble", role = "Tough", good = "Takes the most hits", weak = "Slow, can't run away", price = 450, unit = 10, order = 3, starter = false },
	talon = { id = "talon", name = "Talon-7", role = "Jet", good = "Afterburner that lasts and lasts", weak = "Long wait for the next boost", price = 1000, unit = 22, order = 4, starter = false }, -- the first jet, by mission five
	loop = { id = "loop", name = "Loop", role = "Turner", good = "Tightest turn in the house", weak = "Slow in a straight line", price = 1100, unit = 24, order = 5, starter = false },
	grizzly = { id = "grizzly", name = "Grizzly", role = "Tank buster", good = "Huge nose gun. BONK!", weak = "Slow, few shots", price = 1500, unit = 33, order = 6, starter = false },
	comet = { id = "comet", name = "Comet", role = "Racer", good = "Fast, with hard hits", weak = "Wide turns", price = 1800, unit = 40, order = 7, starter = false },
	manta = { id = "manta", name = "Night Manta", role = "Bomber", good = "Drops bombs all by itself", weak = "Big and easy to hit", price = 2400, unit = 53, order = 8, starter = false },
	mallard = { id = "mallard", name = "Puddle", role = "Carrier", good = "Carries more missiles", weak = "Weaker pellet gun", price = 2800, unit = 64, order = 9, starter = false },
	arrow = { id = "arrow", name = "Dark Arrow", role = "Speed", good = "Fastest thing in the house", weak = "Widest turns of all", price = 3500, unit = 77, order = 10, starter = false },
	saucer = { id = "saucer", name = "The Saucer", role = "Mystery", good = "Spins round on the spot", weak = "Tickles more than it hits", price = 99999, stars = 15, unit = 2222, order = 11, starter = false },
}

-- The missile your plane carries: one at a time. How they work: Config.Combat
local Missiles: { [string]: Missile } = {
	rocket = { id = "rocket", name = "Bottle rocket", text = "Fast and simple. Whoosh!", price = 0, order = 1 },
	duck = { id = "duck", name = "Quackers", text = "Slow, but never gives up. QUACK!", price = 150, order = 2 }, -- right after the first mission, won or not
	swarm = { id = "swarm", name = "Angry bees", text = "Five at once. Bzzz!", price = 400, order = 3 },
	lolly = { id = "lolly", name = "Ice lolly", text = "Slows them right down. Brrr!", price = 700, order = 4 },
	party = { id = "party", name = "Party bomb", text = "Bounces, then bursts into six pops!", price = 1200, order = 5 },
	pickle = { id = "pickle", name = "The Big Pickle", text = "Very slow. VERY big.", price = 2000, order = 6 },
}

local Cosmetics: { Cosmetic } = {
	-- PAINTS -------------------------------------------------------------------------------------------------
	{ id = "p_classic", slot = "Paint", name = "Classic plastic", price = 0, level = 1, order = 1, vip = false, main = rgb(244, 240, 228), accent = rgb(70, 78, 92), material = M.SmoothPlastic, reflectance = 0.06, pattern = "plain" },
	{ id = "p_sky", slot = "Paint", name = "Summer sky", price = 150, level = 1, order = 2, vip = false, main = rgb(116, 196, 240), accent = rgb(250, 250, 250), material = M.SmoothPlastic, reflectance = 0.06, pattern = "twoTone" },
	{ id = "p_lemon", slot = "Paint", name = "Lemon drop", price = 150, level = 1, order = 3, vip = false, main = rgb(255, 214, 64), accent = rgb(255, 250, 220), material = M.SmoothPlastic, reflectance = 0.08, pattern = "plain" },
	{ id = "p_mint", slot = "Paint", name = "Mint chip", price = 250, level = 1, order = 4, vip = false, main = rgb(150, 226, 194), accent = rgb(84, 56, 44), material = M.SmoothPlastic, reflectance = 0.06, pattern = "dots" },
	{ id = "p_tangerine", slot = "Paint", name = "Tangerine", price = 250, level = 3, order = 5, vip = false, main = rgb(255, 142, 48), accent = rgb(255, 236, 200), material = M.SmoothPlastic, reflectance = 0.08, pattern = "stripes" },
	{ id = "p_bubblegum", slot = "Paint", name = "Bubblegum", price = 400, level = 4, order = 6, vip = false, main = rgb(255, 150, 196), accent = rgb(255, 236, 246), material = M.SmoothPlastic, reflectance = 0.1, pattern = "splash" },
	{ id = "p_picnic", slot = "Paint", name = "Picnic cloth", price = 600, level = 6, order = 7, vip = false, main = rgb(250, 246, 238), accent = rgb(76, 160, 92), material = M.SmoothPlastic, reflectance = 0, pattern = "checks" },
	{ id = "p_wood", slot = "Paint", name = "Carved wood", price = 800, level = 8, order = 8, vip = false, main = rgb(196, 142, 88), accent = rgb(118, 78, 46), material = M.Wood, reflectance = 0, pattern = "panels" },
	{ id = "p_cardboard", slot = "Paint", name = "Cardboard box", price = 800, level = 10, order = 9, vip = false, main = rgb(200, 164, 116), accent = rgb(240, 234, 220), material = M.Cardboard, reflectance = 0, pattern = "panels" },
	{ id = "p_midnight", slot = "Paint", name = "Midnight", price = 1200, level = 12, order = 10, vip = false, main = rgb(38, 46, 84), accent = rgb(255, 226, 130), material = M.SmoothPlastic, reflectance = 0.14, pattern = "dots" },
	{ id = "p_tin", slot = "Paint", name = "Tin toy", price = 1800, level = 15, order = 11, vip = false, main = rgb(196, 204, 212), accent = rgb(58, 150, 160), material = M.Metal, reflectance = 0.22, pattern = "panels" },
	{ id = "p_glass", slot = "Paint", name = "Jelly see-through", price = 2500, level = 20, order = 12, vip = true, main = rgb(150, 236, 220), accent = rgb(255, 255, 255), material = M.Glass, reflectance = 0.12, pattern = "plain" },
	{ id = "p_copper", slot = "Paint", name = "Copper kettle", price = 3200, level = 26, order = 13, vip = true, main = rgb(206, 124, 84), accent = rgb(72, 60, 56), material = M.Metal, reflectance = 0.28, pattern = "twoTone" },
	{ id = "p_gold", slot = "Paint", name = "Trophy gold", price = 6000, level = 40, order = 14, vip = false, main = rgb(244, 190, 74), accent = rgb(255, 240, 190), material = M.Metal, reflectance = 0.32, pattern = "panels" }, -- the long goal: proof of play, never sold

	-- DECALS -------------------------------------------------------------------------------------------------
	{ id = "d_none", slot = "Decal", name = "No sticker", price = 0, level = 1, order = 1, vip = false, design = "none" },
	{ id = "d_star", slot = "Decal", name = "Gold star", price = 100, level = 1, order = 2, vip = false, design = "star", main = rgb(255, 206, 70), accent = rgb(255, 255, 255) },
	{ id = "d_stripe", slot = "Decal", name = "Racing stripe", price = 100, level = 1, order = 3, vip = false, design = "stripe", main = rgb(255, 255, 255), accent = rgb(40, 44, 54) },
	{ id = "d_smile", slot = "Decal", name = "Big smile", price = 200, level = 2, order = 4, vip = false, design = "smile", main = rgb(255, 255, 255), accent = rgb(40, 44, 54) },
	{ id = "d_paw", slot = "Decal", name = "Paw print", price = 300, level = 4, order = 5, vip = false, design = "paw", main = rgb(92, 66, 58), accent = rgb(255, 240, 224) },
	{ id = "d_bolt", slot = "Decal", name = "Lightning", price = 400, level = 6, order = 6, vip = false, design = "bolt", main = rgb(255, 226, 60), accent = rgb(255, 150, 40) },
	{ id = "d_checks", slot = "Decal", name = "Finish line", price = 500, level = 9, order = 7, vip = false, design = "checks", main = rgb(250, 250, 250), accent = rgb(34, 36, 42) },
	{ id = "d_teeth", slot = "Decal", name = "Shark grin", price = 900, level = 13, order = 8, vip = false, design = "teeth", main = rgb(255, 255, 255), accent = rgb(216, 72, 86) },
	{ id = "d_flames", slot = "Decal", name = "Hot nose", price = 1200, level = 17, order = 9, vip = true, design = "flames", main = rgb(255, 146, 40), accent = rgb(255, 224, 90) },
	{ id = "d_crown", slot = "Decal", name = "House crown", price = 3000, level = 30, order = 10, vip = false, design = "crown", main = rgb(250, 200, 80), accent = rgb(130, 80, 190) },
	{ id = "d_explorer", slot = "Decal", name = "House explorer", price = 1, level = 99, order = 11, vip = false, earn = "Find all six house secrets", design = "explorer", main = rgb(28, 140, 132), accent = rgb(52, 44, 58) },

	-- TRAILS (at most 0.9 s long) -----------------------------------------------------------------------------
	{ id = "t_air", slot = "Trail", name = "Thin air", price = 0, level = 1, order = 1, vip = false, colors = { rgb(255, 255, 255) }, style = "twin", width = 0.4, life = 0.45, glow = 0.1 },
	{ id = "t_chalk", slot = "Trail", name = "Chalk line", price = 200, level = 2, order = 2, vip = false, colors = { rgb(250, 250, 244), rgb(206, 214, 226) }, style = "ribbon", width = 0.8, life = 0.7, glow = 0 },
	{ id = "t_mint", slot = "Trail", name = "Mint breeze", price = 300, level = 3, order = 3, vip = false, colors = { rgb(170, 246, 214), rgb(96, 206, 180) }, style = "twin", width = 0.7, life = 0.7, glow = 0.3 },
	{ id = "t_bubbles", slot = "Trail", name = "Soap bubbles", price = 500, level = 5, order = 4, vip = false, colors = { rgb(196, 236, 255), rgb(240, 206, 255) }, style = "dots", width = 1.4, life = 0.9, glow = 0.35 },
	{ id = "t_sunset", slot = "Trail", name = "Sunset", price = 700, level = 8, order = 5, vip = false, colors = { rgb(255, 204, 92), rgb(255, 128, 88), rgb(190, 96, 190) }, style = "ribbon", width = 0.9, life = 0.8, glow = 0.4 },
	{ id = "t_stitch", slot = "Trail", name = "Stitching", price = 900, level = 11, order = 6, vip = false, colors = { rgb(255, 244, 220), rgb(226, 96, 108) }, style = "dash", width = 0.7, life = 0.8, glow = 0.1 },
	{ id = "t_rainbow", slot = "Trail", name = "Rainbow ribbon", price = 1800, level = 16, order = 7, vip = false, colors = { rgb(240, 84, 84), rgb(250, 164, 60), rgb(250, 226, 80), rgb(96, 206, 120), rgb(84, 164, 244), rgb(166, 108, 226) }, style = "ribbon", width = 1.1, life = 0.85, glow = 0.35 },
	{ id = "t_glowstick", slot = "Trail", name = "Glow stick", price = 2200, level = 22, order = 8, vip = true, colors = { rgb(150, 255, 120), rgb(70, 230, 200) }, style = "twin", width = 0.8, life = 0.85, glow = 1 },
	{ id = "t_stardust", slot = "Trail", name = "Stardust", price = 4000, level = 34, order = 9, vip = false, colors = { rgb(255, 246, 200), rgb(255, 206, 96), rgb(180, 150, 255) }, style = "dots", width = 1.2, life = 0.9, glow = 0.9 },

	-- BURSTS: what your plane breaks into, and the shoot-down flourish you leave on others -------------------
	{ id = "b_bricks", slot = "Burst", name = "Loose bolts", price = 0, level = 1, order = 1, vip = false, colors = { rgb(244, 240, 228), rgb(70, 78, 92) }, style = "bricks" },
	{ id = "b_confetti", slot = "Burst", name = "Confetti", price = 400, level = 3, order = 2, vip = false, colors = { rgb(250, 96, 120), rgb(255, 206, 80), rgb(96, 200, 240), rgb(130, 220, 130) }, style = "confetti" },
	{ id = "b_bubbles", slot = "Burst", name = "Bubble pop", price = 600, level = 7, order = 3, vip = false, colors = { rgb(196, 236, 255), rgb(255, 214, 246) }, style = "bubbles" },
	{ id = "b_paint", slot = "Burst", name = "Paint pots", price = 900, level = 10, order = 4, vip = false, colors = { rgb(64, 170, 230), rgb(250, 190, 60), rgb(236, 104, 160) }, style = "paint" },
	{ id = "b_leaves", slot = "Burst", name = "Autumn leaves", price = 1200, level = 14, order = 5, vip = false, colors = { rgb(226, 120, 52), rgb(200, 72, 52), rgb(236, 184, 72) }, style = "leaves" },
	{ id = "b_stars", slot = "Burst", name = "Star shower", price = 2400, level = 24, order = 6, vip = true, colors = { rgb(255, 236, 140), rgb(255, 255, 255) }, style = "stars" },
	{ id = "b_sparkler", slot = "Burst", name = "Grand sparkler", price = 4500, level = 36, order = 7, vip = false, colors = { rgb(255, 226, 150), rgb(255, 150, 90), rgb(160, 220, 255) }, style = "sparks" },

	-- PROPELLERS ---------------------------------------------------------------------------------------------
	{ id = "r_standard", slot = "Propeller", name = "Standard", price = 0, level = 1, order = 1, vip = false, colors = { rgb(60, 64, 74), rgb(250, 210, 80) }, style = "round", blades = 2 },
	{ id = "r_paddle", slot = "Propeller", name = "Red paddles", price = 150, level = 1, order = 2, vip = false, colors = { rgb(222, 92, 84), rgb(250, 246, 236) }, style = "paddle", blades = 3 },
	{ id = "r_ruler", slot = "Propeller", name = "School rulers", price = 350, level = 5, order = 3, vip = false, colors = { rgb(236, 196, 116), rgb(70, 60, 50) }, style = "ruler", blades = 2 },
	{ id = "r_spoon", slot = "Propeller", name = "Teaspoons", price = 700, level = 9, order = 4, vip = false, colors = { rgb(206, 212, 220), rgb(150, 158, 170) }, style = "spoon", blades = 3 },
	{ id = "r_petal", slot = "Propeller", name = "Daisy", price = 1000, level = 12, order = 5, vip = false, colors = { rgb(255, 255, 250), rgb(255, 206, 70) }, style = "petal", blades = 6 },
	{ id = "r_scythe", slot = "Propeller", name = "Swept blades", price = 1600, level = 18, order = 6, vip = false, colors = { rgb(84, 92, 110), rgb(96, 214, 220) }, style = "scythe", blades = 5 },
	{ id = "r_brass", slot = "Propeller", name = "Polished brass", price = 3000, level = 28, order = 7, vip = true, colors = { rgb(226, 178, 86), rgb(120, 84, 46) }, style = "round", blades = 4 },

	-- HATS for your plane: only from stars, 27 in all. `design` is the model PlaneModel builds
	{ id = "h_none", slot = "Hat", name = "No hat", price = 0, level = 1, order = 1, vip = false, design = "none" },
	{ id = "h_teacup", slot = "Hat", name = "Teacup", price = 1, stars = 2, level = 99, order = 2, vip = false, earn = "Get 2 stars", design = "teacup", main = rgb(250, 246, 238), accent = rgb(110, 170, 220) },
	{ id = "h_cone", slot = "Hat", name = "Traffic cone", price = 1, stars = 4, level = 99, order = 3, vip = false, earn = "Get 4 stars", design = "cone", main = rgb(255, 128, 40), accent = rgb(255, 255, 255) },
	{ id = "h_sock", slot = "Hat", name = "Lost sock", price = 1, stars = 6, level = 99, order = 4, vip = false, earn = "Get 6 stars", design = "sock", main = rgb(96, 190, 170), accent = rgb(255, 214, 90) },
	{ id = "h_egg", slot = "Hat", name = "Fried egg", price = 1, stars = 9, level = 99, order = 5, vip = false, earn = "Get 9 stars", design = "egg", main = rgb(255, 255, 250), accent = rgb(255, 196, 50) },
	{ id = "h_chef", slot = "Hat", name = "Chef's hat", price = 1, stars = 12, level = 99, order = 6, vip = false, earn = "Get 12 stars", design = "chef", main = rgb(255, 255, 255), accent = rgb(226, 230, 236) },
	{ id = "h_duck", slot = "Hat", name = "Tiny duck", price = 1, stars = 18, level = 99, order = 7, vip = false, earn = "Get 18 stars", design = "duck", main = rgb(255, 214, 50), accent = rgb(255, 140, 40) },
	{ id = "h_wizard", slot = "Hat", name = "Wizard hat", price = 1, stars = 22, level = 99, order = 8, vip = false, earn = "Get 22 stars", design = "wizard", main = rgb(86, 70, 170), accent = rgb(255, 226, 110) },
	{ id = "h_crumbs", slot = "Hat", name = "The General's hat", price = 1, stars = 27, level = 99, order = 9, vip = false, earn = "Get all 27 stars", design = "general", main = rgb(44, 45, 52), accent = rgb(216, 132, 36) },
}

return {
	Planes = Planes,
	Missiles = Missiles,
	-- The order pieces are built in, for every kit. BuildPiece always builds the next one.
	-- Propeller last, so the finished plane spins to life.
	PieceOrder = { "fuselage", "wheels", "wingL", "wingR", "tail", "cockpit", "engine", "propeller" },
	-- Price of piece n = unit x weight n. Sum is 45. Early pieces are cheap so match one already builds something.
	PieceWeight = { 4, 4, 5, 5, 6, 6, 7, 8 },
	Cosmetics = Cosmetics,
	TestFlight = { pieces = 4 }, -- of 8: one free match, once per plane
	-- A choice of two looks at these levels, then at every `every` levels after the last
	Picks = { levels = { 2, 4, 6, 8, 10 }, every = 5, maxPrice = 1200 },
	Defaults = {
		Plane = "sprout",
		Paint = "p_classic",
		Decal = "d_none",
		Trail = "t_air",
		Burst = "b_bricks",
		Propeller = "r_standard",
		Hat = "h_none",
		Missile = "rocket",
	},
}
