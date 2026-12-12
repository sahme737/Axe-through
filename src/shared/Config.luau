--!strict
-- Every tunable number and colour for Axe Through lives here.
-- Values were read off the original game's trailer (see docs/VIDEO_BREAKDOWN.md).

export type AxeDef = {
	Name: string,
	Power: number,
	Cost: number,
	Blade: Color3,
	Edge: Color3,
	Handle: Color3,
	Glow: boolean?,
}

export type BoostDef = {
	Name: string,
	Rarity: string,
	Mult: number,
	Cost: number,
	ColorA: Color3,
	ColorB: Color3,
}

export type ChestReward = { Kind: string, Weight: number, Plants: number?, Seconds: number?, Mult: number? }

export type SoundDef = { Id: string, Volume: number, PitchMin: number, PitchMax: number }

export type ZoneTheme = {
	Name: string,
	Style: string, -- "bush" | "tree" | "grass" | "cactus" | "bulb" | "crystal" | "pod" | "shroom" | "coral" | "reed"
	Main: Color3,
	Accent: Color3,
	Ground: Color3,
	Border: Color3,
}

local rgb = Color3.fromRGB

local Config = {}

----------------------------------------------------------------------
-- Player / orbiting axes
----------------------------------------------------------------------
Config.Orbit = {
	BaseRadius = 6.5, -- studs from the character to the axe heads
	RadiusPerAxe = 0.35, -- ring grows a little with more axes
	MaxRadius = 11,
	RevsPerSecond = 1.15, -- at Speed x1
	Height = -1.4, -- relative to HumanoidRootPart
	AxeScale = 1.25,
	HitPadding = 1.6, -- extra reach so the blade tips count
	GrowPerLevel = 0.004, -- axes look bigger as you level (visual only; reach is unchanged)
	MaxGrow = 0.5, -- at most +50% size
	InnerRingAxes = 8, -- more axes than this: the first 8 make an inner ring, the rest an outer one
	InnerRingScale = 0.62, -- inner ring radius as a share of the full radius
	OuterSpin = -0.7, -- the outer ring turns the other way, a little slower
}

-- "Speed x1.4!" chain: chopping keeps adding speed, stopping resets it.
Config.Speed = {
	Step = 0.4,
	ChopsPerStep = 10,
	Max = 5.0,
	ResetAfter = 2.5, -- seconds without a chop
	BaseWalk = 18,
	WalkPerMult = 5,
	MaxWalk = 36,
}

-- Anti-cheat: the server ignores chopping when a character moves farther per tick
-- than walk speed allows (teleport / fly farming).
Config.Movement = {
	StepTolerance = 1.5, -- x the allowed walk distance per tick
	StepSlack = 2, -- studs of slack per tick (lag, jumps)
	ViolationCooldown = 1, -- seconds with no chopping after a violation
}

Config.Server = {
	Tick = 0.1, -- chop loop period
	GridCell = 8, -- spatial grid cell size (studs)
	RespawnClearRadius = 5, -- a plant won't respawn on top of a player (collider corner + body)
	PadCooldown = 1.5, -- seconds between pad actions per axe
	PadReach = 12, -- max studs from a pad to buy/equip on it
	HpReplicateInterval = 0.25, -- how often a damaged plant's HP is sent to clients
}

Config.Camera = {
	PitchDegrees = 32, -- trailer sits about 30-35 degrees down, close to the player
	StartDistance = 24,
	MinDistance = 14,
	MaxDistance = 60,
	Fov = 70,
	KeyTurnSpeed = 2.2, -- radians/s for Q/E
	MouseSensitivity = 0.006,
	TouchSensitivity = 0.008,
	FollowSmoothing = 14,
}

Config.Level = {
	BaseXp = 50, -- Level 1 -> 2 costs 50 (matches "0/50" in the trailer)
	Growth = 1.6, -- Level 54 -> 3.3T, Level 55 -> 5.3T in the trailer
}

-- The level at which you own axe #n. The trailer's spacing (1, 5, 12, 22, 35, 55, 80) gave 3 axes in
-- the first minute and then one in the next 20; these keep a new axe coming every 2 to 3 minutes
-- for the first 15 (tools/pacing/sim.py). Axes past Orbit.InnerRingAxes fly in a second, outer ring.
Config.AxeMilestones = { 1, 3, 6, 10, 14, 18, 22, 26, 30, 34, 38, 43, 48, 54, 61, 69 }

Config.Rebirth = {
	PerRebirth = 0.8, -- multiplier = 1 + 0.8 * rebirths (x5.8 at 6, x6.6 at 7 in the trailer)
	BaseLevel = 30,
	LevelPerRebirth = 5,
}

----------------------------------------------------------------------
-- World layout (studs)
----------------------------------------------------------------------
Config.World = {
	HubSize = Vector2.new(120, 104), -- X by Z, centred on origin
	SpawnPosition = Vector3.new(0, 0.5, -14),
	LaneStartZ = 58, -- first zone starts here
	ReturnLineZ = 52, -- crossing back below this banks your Wins
	ZoneWidth = 56,
	ZoneLength = 64,
	GateLength = 10,
	PlantSpacing = 4.5,
	PlantJitter = 0.5, -- keep jitter*2 + gaps below the collider overlap or players slip through
	-- invisible blocker per plant: wider than the spacing (neighbours overlap, so
	-- even jittered gaps stay under a character's width) and taller than a jump
	PlantCollider = Vector3.new(5, 12, 5),
	HpBarHeight = 5.8, -- studs above the ground for plant HP bars (clears the tallest foliage)
	RespawnTime = 25,
	BorderHeight = 3,
}

----------------------------------------------------------------------
-- Zones (endless: themes repeat, numbers keep scaling)
----------------------------------------------------------------------
Config.Zones = {
	Count = 12, -- raise for more zones; each adds ~170 plants
	BaseHp = 20, -- 20, 80, 320 ... zone 8 = 328K, zone 9 = 1.31M (matches the trailer)
	HpGrowth = 4,
	BaseXp = 8, -- playtest: 30 took Level 1 -> 6 in ~6 s
	XpGrowth = 3.6,
	BaseWins = 1,
	WinsGrowth = 2,
}

Config.ZoneThemes = {
	{ Name = "Thorn Bushes", Style = "bush", Main = rgb(70, 160, 84), Accent = rgb(236, 190, 90), Ground = rgb(122, 104, 74), Border = rgb(124, 190, 84) },
	{ Name = "Lilac Thicket", Style = "tree", Main = rgb(212, 150, 205), Accent = rgb(240, 180, 220), Ground = rgb(72, 52, 104), Border = rgb(160, 120, 200) },
	{ Name = "Wheat Spikes", Style = "grass", Main = rgb(228, 160, 60), Accent = rgb(245, 200, 110), Ground = rgb(84, 56, 38), Border = rgb(200, 126, 90) },
	{ Name = "Cactus Flats", Style = "cactus", Main = rgb(88, 163, 145), Accent = rgb(214, 91, 108), Ground = rgb(228, 205, 151), Border = rgb(82, 190, 170) },
	{ Name = "Onion Patch", Style = "bulb", Main = rgb(236, 196, 168), Accent = rgb(120, 190, 90), Ground = rgb(140, 90, 60), Border = rgb(240, 170, 120) },
	{ Name = "Pale Reeds", Style = "reed", Main = rgb(190, 200, 150), Accent = rgb(150, 170, 110), Ground = rgb(110, 116, 84), Border = rgb(140, 196, 90) },
	{ Name = "Crystal Thorns", Style = "crystal", Main = rgb(58, 42, 85), Accent = rgb(170, 100, 255), Ground = rgb(40, 34, 60), Border = rgb(140, 90, 230) },
	{ Name = "Spike Pods", Style = "pod", Main = rgb(222, 178, 120), Accent = rgb(250, 120, 160), Ground = rgb(165, 114, 49), Border = rgb(240, 200, 130) },
	{ Name = "Red Shrooms", Style = "shroom", Main = rgb(214, 56, 48), Accent = rgb(250, 240, 225), Ground = rgb(150, 105, 70), Border = rgb(255, 110, 90) },
	{ Name = "Frost Coral", Style = "coral", Main = rgb(222, 218, 245), Accent = rgb(160, 150, 230), Ground = rgb(120, 112, 170), Border = rgb(200, 210, 255) },
} :: { ZoneTheme }

----------------------------------------------------------------------
-- Axes (bought with Wins on the pads in the hub)
----------------------------------------------------------------------
Config.Axes = {
	{ Name = "Starter Axe", Power = 10, Cost = 0, Blade = rgb(170, 170, 178), Edge = rgb(225, 225, 232), Handle = rgb(120, 78, 44) },
	{ Name = "Iron Axe", Power = 25, Cost = 120, Blade = rgb(120, 126, 136), Edge = rgb(200, 205, 215), Handle = rgb(60, 50, 44) },
	{ Name = "Copper Axe", Power = 60, Cost = 400, Blade = rgb(196, 110, 62), Edge = rgb(240, 170, 120), Handle = rgb(70, 44, 30) },
	{ Name = "Shadow Axe", Power = 150, Cost = 500, Blade = rgb(52, 52, 64), Edge = rgb(120, 120, 140), Handle = rgb(28, 28, 34) },
	{ Name = "Blaze Axe", Power = 380, Cost = 1600, Blade = rgb(252, 108, 25), Edge = rgb(255, 214, 170), Handle = rgb(40, 30, 28) },
	{ Name = "Emerald Axe", Power = 950, Cost = 5000, Blade = rgb(46, 190, 110), Edge = rgb(190, 255, 210), Handle = rgb(30, 40, 34) },
	{ Name = "Frost Axe", Power = 2400, Cost = 16000, Blade = rgb(200, 228, 245), Edge = rgb(255, 255, 255), Handle = rgb(36, 44, 60), Glow = true },
	{ Name = "Golden Axe", Power = 6000, Cost = 52000, Blade = rgb(240, 200, 60), Edge = rgb(255, 240, 170), Handle = rgb(40, 34, 30) },
	{ Name = "Royal Axe", Power = 15000, Cost = 165000, Blade = rgb(110, 70, 220), Edge = rgb(200, 180, 255), Handle = rgb(30, 26, 44), Glow = true },
	{ Name = "Ruby Axe", Power = 37000, Cost = 530000, Blade = rgb(220, 40, 70), Edge = rgb(255, 170, 190), Handle = rgb(40, 24, 30), Glow = true },
	{ Name = "Void Axe", Power = 93000, Cost = 1700000, Blade = rgb(30, 20, 50), Edge = rgb(170, 90, 255), Handle = rgb(20, 16, 30), Glow = true },
	{ Name = "Celestial Axe", Power = 230000, Cost = 5400000, Blade = rgb(120, 230, 255), Edge = rgb(255, 250, 200), Handle = rgb(250, 250, 255), Glow = true },
} :: { AxeDef }

----------------------------------------------------------------------
-- Trails multiply Axe Power; Auras multiply XP. Both cost Wins.
-- Trail names, rarities and multipliers are copied from the trailer's Trails menu.
----------------------------------------------------------------------
Config.Trails = {
	{ Name = "Breeze", Rarity = "Common", Mult = 1.25, Cost = 75, ColorA = rgb(255, 255, 255), ColorB = rgb(170, 220, 255) },
	{ Name = "Ember", Rarity = "Uncommon", Mult = 1.5, Cost = 600, ColorA = rgb(255, 170, 40), ColorB = rgb(255, 60, 40) },
	{ Name = "Aqua", Rarity = "Rare", Mult = 2, Cost = 3000, ColorA = rgb(90, 230, 255), ColorB = rgb(40, 120, 255) },
	{ Name = "Volt", Rarity = "Epic", Mult = 2.75, Cost = 15000, ColorA = rgb(255, 240, 60), ColorB = rgb(130, 255, 60) },
	{ Name = "Prism", Rarity = "Legendary", Mult = 3.75, Cost = 45000, ColorA = rgb(255, 90, 220), ColorB = rgb(150, 90, 255) },
	{ Name = "Nebula", Rarity = "Mythic", Mult = 5, Cost = 110000, ColorA = rgb(190, 80, 255), ColorB = rgb(80, 220, 255) },
	{ Name = "Nebula II", Rarity = "Mythic", Mult = 7, Cost = 240000, ColorA = rgb(120, 255, 90), ColorB = rgb(30, 200, 120) },
	{ Name = "Nebula III", Rarity = "Mythic", Mult = 9.8, Cost = 1400000, ColorA = rgb(70, 240, 200), ColorB = rgb(40, 150, 255) },
	{ Name = "Nebula IV", Rarity = "Mythic", Mult = 13.7, Cost = 8600000, ColorA = rgb(80, 160, 255), ColorB = rgb(180, 80, 255) },
} :: { BoostDef }

Config.Auras = {
	{ Name = "Spark", Rarity = "Common", Mult = 1.25, Cost = 120, ColorA = rgb(255, 245, 140), ColorB = rgb(255, 210, 60) },
	{ Name = "Sunburst", Rarity = "Uncommon", Mult = 1.6, Cost = 1200, ColorA = rgb(255, 200, 80), ColorB = rgb(255, 120, 30) },
	{ Name = "Frostbite", Rarity = "Rare", Mult = 2.1, Cost = 7000, ColorA = rgb(200, 245, 255), ColorB = rgb(80, 180, 255) },
	{ Name = "Toxic", Rarity = "Epic", Mult = 2.8, Cost = 35000, ColorA = rgb(200, 255, 90), ColorB = rgb(60, 220, 60) },
	{ Name = "Galaxy", Rarity = "Legendary", Mult = 3.8, Cost = 160000, ColorA = rgb(230, 140, 255), ColorB = rgb(110, 60, 255) },
	{ Name = "Inferno", Rarity = "Mythic", Mult = 5.5, Cost = 900000, ColorA = rgb(255, 150, 60), ColorB = rgb(255, 40, 40) },
} :: { BoostDef }

Config.RarityColors = {
	Common = rgb(220, 220, 230),
	Uncommon = rgb(110, 230, 110),
	Rare = rgb(90, 180, 255),
	Epic = rgb(200, 110, 255),
	Legendary = rgb(255, 205, 60),
	Mythic = rgb(255, 80, 120),
} :: { [string]: Color3 }

----------------------------------------------------------------------
-- Palette for the hub and UI (sampled from the trailer)
----------------------------------------------------------------------
Config.Palette = {
	Grass = rgb(122, 182, 80),
	GrassDark = rgb(98, 156, 66),
	Path = rgb(214, 196, 160),
	PathGrout = rgb(150, 132, 104),
	Stone = rgb(118, 114, 106),
	StoneLight = rgb(146, 140, 130),
	Hedge = rgb(74, 140, 62),
	TreeLeaf = rgb(70, 138, 60),
	TreeLeafDark = rgb(54, 112, 50),
	TreeTrunk = rgb(140, 86, 46),
	PurpleLeaf = rgb(150, 110, 190),
	Flower = rgb(250, 140, 170),
	Pedestal = rgb(236, 230, 214),
	PadOwned = rgb(249, 149, 37),
	PadEquipped = rgb(90, 200, 120),
	PadLocked = rgb(225, 59, 54),

	UiText = rgb(255, 255, 255),
	UiYellow = rgb(255, 221, 51),
	UiStroke = rgb(20, 14, 30),
	UiBarGreen = rgb(90, 220, 60),
	UiBarBack = rgb(30, 70, 26),
	UiPanel = rgb(92, 44, 150),
	UiPanelDark = rgb(56, 26, 96),
	UiCard = rgb(70, 34, 116),
	UiBlue = rgb(40, 150, 255),
	UiGreen = rgb(52, 200, 80),
	UiGray = rgb(120, 116, 130),
	UiRed = rgb(230, 50, 60),
	UiNextAxe = rgb(140, 255, 90),
	UiRebirth = rgb(200, 130, 255),
	HpRed = rgb(235, 30, 40),
	FootGlow = rgb(120, 220, 255),
}

Config.Ui = {
	Font = Enum.Font.FredokaOne,
	MaxFloatingNumbers = 28,
	MaxBanners = 3, -- centre banners on screen at once (oldest is dropped)
	MinScale = 0.5, -- smallest UIScale (phones); keep every text row >= 22 design px
	StrokeThickness = 3,
	FootGlowSize = 6.5, -- studs across
	ZoneSignFadeNear = 28, -- zone signs are hidden when the camera is closer than this (studs)
	ZoneSignFadeFar = 48, -- and fully shown from this far away, so they never fill the screen
}

----------------------------------------------------------------------
-- Milestone 3: instant rewards and side-by-side competition (docs/PLAN_M3.md).
-- Every bonus below is earned by playing; nothing random is ever sold.
----------------------------------------------------------------------
-- Combo: the chop streak (same counter as the speed chain) shown big on screen.
-- Hitting a milestone pays pending Wins worth BonusPlants plants of the zone you are chopping
-- (not your best zone, so farming zone 1 never beats pushing forward).
Config.Combo = {
	ShowFrom = 5, -- counter appears from this many chops in a row
	Milestones = { 25, 50, 100, 200, 400, 800 },
	BonusPlants = { 5, 10, 25, 50, 100, 200 },
	Words = { "NICE!", "GREAT!", "AWESOME!", "AMAZING!", "INSANE!", "LEGENDARY!" },
}

-- Crits: each chop tick may crit, multiplying that tick's damage.
Config.Crit = {
	Chance = 0.12,
	Mult = 5,
}

-- Lucky drops when a plant breaks. Gems pay instantly; chests open with a surprise.
Config.Drops = {
	GemChance = 0.03,
	GemPlants = 10, -- a gem is worth this many plants of the zone it dropped in
	MaxGemsPerTick = 2,
	TrailFallbackPlants = 120, -- a Trail chest when you own every trail pays Wins worth this many plants
	ChestChance = 0.004,
	ChestCooldown = 45, -- seconds between chests for one player
	-- chest rewards, picked by weight
	ChestRewards = {
		{ Kind = "Wins", Weight = 55, Plants = 40 }, -- Wins worth 40 plants of the zone the chest dropped in
		{ Kind = "PowerBoost", Weight = 20, Seconds = 30, Mult = 2 },
		{ Kind = "WinsBoost", Weight = 20, Seconds = 30, Mult = 2 },
		{ Kind = "Trail", Weight = 5 }, -- cheapest trail you don't own (Wins x3 if you own them all)
	} :: { ChestReward },
}

-- Golden plants: a few per zone, worth much more. When one breaks another appears.
Config.Golden = {
	PerZone = 2,
	RewardMult = 10, -- XP and Wins
	Color = rgb(255, 205, 60),
	Tint = 0.65, -- how far plant colours move toward gold (client-side)
}

-- Golden Rush: a server-wide race. Most golden plants chopped in the time wins.
-- Every zone gets the same number of golden plants, so new and strong players
-- each have targets where they play.
Config.Rush = {
	FirstDelay = 120, -- seconds after the server starts
	Interval = 480, -- from the end of one race to the next warning (full cycle 480 + 20 + 60 s)
	Warning = 20, -- countdown before it starts
	Duration = 60,
	GoldenPerZone = 10, -- golden plants per zone while a rush is live
	PrizePlants = { 300, 150, 75 }, -- 1st, 2nd, 3rd: Wins worth this many plants of their best zone
	JoinPlants = 25, -- everyone else with MinScore
	MinScore = 1,
	MinPlayersForPodium = 2, -- with fewer players on the server, everyone who scored gets JoinPlants (no free 1st place solo)
}

-- Live board of this server: plants chopped since joining. The leader wears a crown.
Config.ServerBoard = {
	Rows = 3,
	RefreshSeconds = 1,
	CrownSeconds = 2,
}

----------------------------------------------------------------------
-- Package 1, "never a dull minute" (docs/PLAN_FUN.md): overkill, field clears, a free
-- gift timer, quick quests, launch pads home and back, and the Rebirth Rush.
----------------------------------------------------------------------
-- Overkill: plants you could break in a blink no longer need the ring to touch them. A
-- shockwave reaches further out, so a new axe lets you flatten the zones behind you.
Config.Overkill = {
	Ticks = 2, -- a plant counts as overkill when one hit takes at least 1/Ticks of its full HP
	ExtraRadius = 7, -- studs the shockwave reaches past the axe ring
	BannerCooldown = 25, -- seconds between "OVERKILL!" banners
}

-- Fight pack (docs/PLAN_FIGHT.md): juicier, shorter monster fights, bosses that move
-- and use three attacks you can dodge, and the THROW button.
Config.Fight = {
	HitMult = 1.6, -- monsters take this x the ring damage (fights ~40% shorter)
	-- minions hop back a little when your axes hit them
	MinionKnockSpeed = 9, -- studs/s, fades out fast
	MinionKnockEvery = 0.5, -- seconds between knocks for one minion
	-- Punchy boss fights (docs/PLAN_BOSS.md): hitting a monster counts as chopping, so
	-- the speed chain keeps climbing in the plant-free den instead of resetting.
	Power = {
		StepEvery = 0.6, -- seconds of hitting a monster per Config.Speed.Step of speed
	},
	-- bosses fall over at these fractions of their health; each fall starts a new phase
	-- (phase 2 at 66%: angry, adds thorn balls; phase 3 at 33%: enraged, fastest)
	Stagger = {
		At = { 0.66, 0.33 },
		Seconds = 3,
		DamageMult = 2, -- every hit counts double while it is down
		RewardPlants = 5, -- each helper gets Wins and XP worth this many plants of the zone
		MinPhaseSeconds = 5, -- after the roar, every phase fights at least this long before the next fall
		HoldFloor = 0.04, -- while a fall or a new phase holds, a hit leaves at least this much of the bar past the step
		RollbackMargin = 0.1, -- an abandoned boss heals this far past a fall before that phase comes again
	},
	-- after a charge the boss is dizzy and shows a glowing weak spot on its back
	WeakSpot = {
		Mult = 3, -- hits from behind (and thrown axes from behind) while it is dizzy or down
		BehindDot = -0.2, -- the hit comes from behind when (facing . toward-attacker) is below this
	},
	Boss = {
		Speed = 5, -- studs/s while it walks around its den
		AngrySpeed = 8,
		KeepDistance = 6,
		RoamRadius = 16, -- from the den centre
		AttackGap = 2.4, -- seconds between attacks
		AngryGap = 1.5,
		AngryWindupMult = 0.8, -- phase 2 and 3 wind-ups are this much shorter
		-- phase 3 (enraged): even faster
		EnragedSpeed = 10,
		EnragedGap = 1.1,
		EnragedWindupMult = 0.7,
		-- getting up into a new phase: a roar that pushes everyone near it back (no damage)
		RoarRadius = 14,
		RoarKnockback = 26,
		RoarSeconds = 1.2, -- it stands roaring this long before it fights again
		Charge = {
			Windup = 1.0,
			Speed = 42, -- studs/s
			Length = 26,
			Width = 7, -- the arrow on the ground; you are hit inside it
			Knockback = 34,
			DizzySeconds = 2.6,
			MinDistance = 8, -- only charges at someone at least this far away
		},
		Thorns = {
			Windup = 1.3,
			Count = 3,
			AngryCount = 5,
			EnragedCount = 7,
			Radius = 4.5,
			Spread = 9, -- extra balls land this far around the boss
			DamageMult = 0.6, -- x the stomp damage
		},
	},
	-- power orbs pop up around a boss during the fight: run over one for GIANT axes
	Orb = {
		Every = 5, -- seconds between orbs while someone is fighting it
		Max = 3, -- orbs on the ground at once
		Lifetime = 9, -- seconds before an orb fizzles out
		MinDistance = 7, -- studs from the boss
		MaxDistance = 15,
		PickupRadius = 4,
		PickupSlack = 4, -- studs past a full-speed walk a player may move in one server tick and still pick one up
		JumpBlockSeconds = 1.5, -- after a longer jump (teleport), no pickups for this long
		OnStagger = 2, -- extra orbs when the boss falls over
		Seconds = 5, -- how long GIANT axes last
		MaxStack = 2, -- grabbing more orbs stacks GIANT up to this many x Seconds ahead
		DamageMult = 2, -- ring damage while giant (plants and monsters)
		ExtraRadius = 4, -- studs added to the ring's reach (a boss is still only hit from inside its stomp ring)
		Scale = 1.8, -- the axes look this much bigger (client)
	},
	-- the finish: fight time from the first hit to the last, graded, with a bonus
	Grade = {
		{ Name = "S", Seconds = 22, BonusPlants = 80 },
		{ Name = "A", Seconds = 30, BonusPlants = 40 },
		{ Name = "B", Seconds = 45, BonusPlants = 15 },
		{ Name = "C", Seconds = math.huge, BonusPlants = 0 },
	} :: { { Name: string, Seconds: number, BonusPlants: number } },
	Throw = {
		Cooldown = 4, -- seconds
		Range = 44, -- studs to the target
		FlySeconds = 0.35, -- each way
		MonsterSeconds = 1.6, -- a thrown hit = this many seconds of the ring's damage
		PlantSeconds = 0.6, -- plants along the path take this many seconds of ring damage
		PathRadius = 4, -- studs either side of the flight path
		PathStep = 3,
		Free = 26, -- with no monster near, the axes fly this far ahead
	},
}

-- Field clear: break every plant of a zone before the first ones grow back.
Config.FieldClear = {
	Window = 40, -- seconds a player's chops in one zone count toward the same clear
	MinShare = 0.2, -- of the zone's plants a player must have chopped to be paid
	Cooldown = 90, -- seconds before the same player is paid for the same zone again
	RewardPlants = 60, -- Wins and XP worth this many plants of that zone
	FirstRewardPlants = 300, -- the first time ever in a zone: a star, and this instead
}

-- Free gifts for time played this visit. Seconds after joining; after the last one a
-- gift comes every RepeatEvery seconds. Wins are counted in plants of your best zone.
export type GiftDef = { At: number, Plants: number, Boost: string?, Seconds: number?, Chest: boolean?, Seed: boolean? }
Config.Gifts = {
	Schedule = {
		{ At = 120, Plants = 60, Seed = true }, -- the first seed, so the greenhouse starts early
		{ At = 300, Plants = 120, Boost = "PowerBoost", Seconds = 60 },
		{ At = 600, Plants = 200, Chest = true },
		{ At = 900, Plants = 300, Boost = "WinsBoost", Seconds = 90, Seed = true },
		{ At = 1500, Plants = 500, Chest = true },
		{ At = 2400, Plants = 1000, Boost = "PowerBoost", Seconds = 120 },
	} :: { GiftDef },
	RepeatEvery = 900,
	Repeat = { At = 0, Plants = 400, Chest = true, Seed = true } :: GiftDef,
	BoostMult = 2,
}

-- Quick quests: three at a time, paid the moment they are done, then replaced.
-- Goals holds one goal per tier; a player's tier rises every TierEvery quests done.
-- MinZone = the best zone a player needs before this kind is offered.
export type QuestDef = { Kind: string, Goals: { number }, RewardPlants: number, MinZone: number }
Config.Quests = {
	Slots = 3,
	TierEvery = 6,
	ChestEvery = 5, -- every 5th quest done also opens a chest
	BankMinPlants = 20, -- a trip home counts for "Bank" only with Wins worth this many plants of your best zone
	Kinds = {
		{ Kind = "Chop", Goals = { 100, 200, 350, 500 }, RewardPlants = 40, MinZone = 1 }, -- any plants
		{ Kind = "ChopZone", Goals = { 60, 120, 200, 300 }, RewardPlants = 50, MinZone = 2 }, -- plants of your best zone
		{ Kind = "Combo", Goals = { 25, 50, 100, 200 }, RewardPlants = 40, MinZone = 1 }, -- reach a chop streak
		{ Kind = "Golden", Goals = { 2, 3, 5, 8 }, RewardPlants = 50, MinZone = 1 },
		{ Kind = "Bank", Goals = { 2, 3, 4, 5 }, RewardPlants = 30, MinZone = 1 }, -- trips home with Wins
		{ Kind = "Monster", Goals = { 1, 2, 3, 5 }, RewardPlants = 70, MinZone = 3 },
		{ Kind = "Gem", Goals = { 2, 4, 6, 8 }, RewardPlants = 40, MinZone = 1 },
		{ Kind = "FieldClear", Goals = { 1, 1, 2, 3 }, RewardPlants = 80, MinZone = 3 },
	} :: { QuestDef },
}

-- Launch pads: step on HOME in any gate strip to fly back to the hub; step on the hub's
-- pad to fly out to your best zone. The server decides where you land.
Config.Launch = {
	PadSize = Vector3.new(8, 0.4, 3.6),
	HubPadSize = Vector3.new(9, 0.4, 9),
	HubPadPosition = Vector3.new(17, 0.2, 40),
	HubLanding = Vector3.new(0, 3.5, 34),
	PadX = 21, -- lane pads sit near the right kerb of each gate strip
	PadFromZoneEnd = 2.4, -- studs into the gate strip (in front of a boss gate wall)
	LandBeforeZone = 2.6, -- the pad out drops you this far before your best zone's first row
	Speed = 150, -- studs per second of flight
	MinTime = 1.6,
	MaxTime = 3.2,
	ArcPerStud = 0.12, -- arc height per stud flown...
	MinArc = 16,
	MaxArc = 60, -- ...between these
	Cooldown = 2, -- seconds after landing before a pad takes you again
	LandGrace = 0.6, -- seconds after landing before chopping and the movement check resume (lag)
	TouchHeight = 6, -- a player this far above a pad still counts as standing on it
	HomeColor = rgb(255, 150, 60),
	OutColor = rgb(80, 200, 255),
}

-- Rebirth Rush: a rebirth starts with a short power boost, so the re-climb feels fast.
Config.RebirthRush = { Seconds = 60, Mult = 2 }

----------------------------------------------------------------------
-- Package 2, Plant Pals (docs/PLAN_PALS.md): monsters drop seeds, seeds grow in the hub
-- greenhouse in real time (also while you are away), and hatch into a pal of a random
-- rarity that follows you. One species per zone theme (Config.Monsters.Roster), four
-- rarities each: the Pal Book. Seeds and pals are only ever earned by playing.
----------------------------------------------------------------------
export type PalRarity = { Name: string, Weight: number, RoyalWeight: number, WinsBonus: number, Scale: number, DupPlants: number, Color: Color3 }
Config.Pals = {
	-- Weight = chance out of the total for a normal seed, RoyalWeight for a boss's Royal seed.
	-- WinsBonus = extra Wins while this pal is your buddy. DupPlants = Wins (in plants of your
	-- best zone) paid when you hatch one you already have.
	Rarities = {
		{ Name = "Common", Weight = 68, RoyalWeight = 0, WinsBonus = 0.03, Scale = 0.36, DupPlants = 25, Color = rgb(220, 220, 230) },
		{ Name = "Rare", Weight = 23, RoyalWeight = 70, WinsBonus = 0.06, Scale = 0.4, DupPlants = 60, Color = rgb(90, 180, 255) },
		{ Name = "Epic", Weight = 8, RoyalWeight = 25, WinsBonus = 0.12, Scale = 0.44, DupPlants = 150, Color = rgb(200, 110, 255) },
		{ Name = "Golden", Weight = 1, RoyalWeight = 5, WinsBonus = 0.25, Scale = 0.48, DupPlants = 500, Color = rgb(255, 205, 60) },
	} :: { PalRarity },
	PityHatches = 12, -- this many hatches in a row below Epic and the next one is Epic at least
	PityRarity = 3,
	BookXpBonus = 0.01, -- +1% XP for every Pal Book entry (species x rarity), for good
	SeedBag = 12, -- seeds you can carry; more are not picked up
	-- Pal Book entries needed to open each pot (the first three are open from the start)
	PotEntries = { 0, 0, 0, 5, 14 },
	-- growing time in seconds: the very first seed is quick so the reveal comes early
	FirstGrow = 20,
	BaseGrow = 90,
	GrowPerSpecies = 20, -- later zones' seeds take longer (species 10: 290 s)
	RoyalGrow = 900,
	-- where seeds come from: chance per monster beaten (per player who helped), and every
	-- field clear. A player who has never found a seed always gets one from a monster.
	SeedChance = { WakeUp = 0.2, Minion = 0.4, Boss = 1 } :: { [string]: number },
	FieldClearSeed = true,
	-- greenhouse (west lawn of the hub): pots stand on an arc around Center, open to the path
	Center = Vector3.new(-30, 0, 6),
	ArcRadius = 11,
	ArcFrom = 110, -- degrees; 180 = due west of Center
	ArcTo = 250,
	PotRadius = 1.5,
	PotHeight = 1.6,
	StepRadius = 3.2, -- standing this close to a pot plants a seed or picks the pal
	ActionGap = 0.5, -- seconds between two pot actions of one player
	HarvestGap = 3.2, -- seconds after a hatch before the same player plants again (the reveal takes 3)
	LockedToastEvery = 4,
	-- the buddy that follows you (client visuals)
	FollowBehind = 3.2,
	FollowSide = 2.4,
	FollowSpeed = 9, -- how fast it catches up (1/s)
	HopHeight = 0.7,
	HopsPerSecond = 2.6,
	TeleportDistance = 40, -- further than this and it pops next to you
}

----------------------------------------------------------------------
-- Plant monsters (docs/PLAN_MONSTERS.md). Cute living plants, three kinds:
--   * BOSS GATES: a big boss guards the far end of zones 3, 6, 9 and 12. Beat it
--     (or help beat it) to open the gate to the next zone, for good.
--   * MINIONS roam the other zones from MinionFirstZone on.
--   * WAKE-UPS: any chopped plant may spring alive as a mini monster.
-- Beatable solo; friends make it faster and share the reward. Each zone needs an
-- axe tier OR a level to hurt its monsters. HP and rewards are counted in "plants"
-- of that zone, so a player who belongs there takes about the same time anywhere.
----------------------------------------------------------------------
export type MonsterDef = { Name: string, Boss: string, Model: string }

Config.Monsters = {
	BossZones = { 3, 6, 9, 12 }, -- a gate boss at the end of each; the gate after it opens per player
	BossHpPlants = { [3] = 60, [6] = 95, [9] = 120, [12] = 140 } :: { [number]: number }, -- default 50
	BossRewardPlants = 150, -- Wins and XP worth this many plants of the zone
	BossRespawn = 90, -- seconds after a boss is beaten (others still need it to open their gate)
	BossHealDelay = 15, -- seconds without a hit before an abandoned boss heals
	BossHealPerSecond = 0.05, -- fraction of max HP per second
	BossDenFromEnd = 12, -- the boss stands this far before the zone's far edge, in a plant-free den
	DenRadius = 11,

	MinionFirstZone = 4,
	MinionsInBossZones = false,
	MinionsPerZone = 3,
	MinionHpPlants = 6, -- ~9 s solo for a player who chops this zone's plants in 1.5 s
	MinionRewardPlants = 15,
	MinionRespawn = 30,

	WakeUp = {
		Chance = 0.03, -- per plant broken
		MaxPerZone = 4, -- awake at once
		Lifetime = 45, -- seconds before it yawns and goes back to sleep
		HpPlants = 3,
		RewardPlants = 8,
		Scale = 0.7,
		DamageMult = 0.5, -- gentler bonks
	},

	-- damage share: helpers with at least MinShare of the damage get a reward of
	-- at least MinReward of the full amount (top damage gets all of it), plus a team bonus
	MinShare = 0.03,
	MinReward = 0.5,
	TeamBonusPerHelper = 0.1,
	TeamBonusMax = 0.5,
	-- gates: zone z's monsters need axe tier Gates[z].Axe equipped OR Level Gates[z].Level.
	-- Zones before the first entry need nothing (wake-ups there are for everyone).
	-- Zone 3 is the first boss: an Iron Axe or Level 8, what a new player has by then.
	Gates = {
		[3] = { Axe = 2, Level = 8 },
		[4] = { Axe = 3, Level = 15 },
		[5] = { Axe = 4, Level = 22 },
		[6] = { Axe = 5, Level = 30 },
		[7] = { Axe = 6, Level = 40 },
		[8] = { Axe = 7, Level = 50 },
		[9] = { Axe = 8, Level = 62 },
		[10] = { Axe = 9, Level = 75 },
		[11] = { Axe = 10, Level = 90 },
		[12] = { Axe = 11, Level = 110 },
	} :: { [number]: { Axe: number, Level: number } },
	GateLevelPerZone = 20, -- zones past the table: +1 axe tier (capped) and +this many levels each
	BlockedToastEvery = 6, -- seconds between "Needs Copper Axe" messages
	GateWallHeight = 24,
	-- movement and size
	MinionSpeed = 7, -- studs/s while wandering
	ChaseSpeed = 10,
	AggroRange = 22, -- a minion walks toward the nearest player inside this
	KeepDistance = 4.5, -- and stops this close
	MinionHitRadius = 2.6, -- added to the axe ring radius (x the monster scale)
	BossHitRadius = 2.3, -- x the boss scale...
	BossHitRadiusMax = 6, -- ...up to this; keep (Orbit.MaxRadius + Orbit.HitPadding + this) < Combat.BossStompRadiusMax
	MinionScale = 1, -- grows by ScalePerZone each zone ("bigger and bigger")
	BossScale = 2.4,
	ScalePerZone = 0.08,
	HpReplicateInterval = 0.2,
	GlowEyesFromZone = 7, -- monsters from this zone on get glowing pupils
	GlowEyeColor = rgb(255, 80, 40),
	-- one monster per zone theme (same order as ZoneThemes)
	Roster = {
		{ Name = "Bramble", Boss = "King Bramble", Model = "Bramble" },
		{ Name = "Lilac", Boss = "Queen Lilac", Model = "Lilac" },
		{ Name = "Wheatling", Boss = "King Wheatling", Model = "Wheatling" },
		{ Name = "Prickles", Boss = "King Prickles", Model = "Prickles" },
		{ Name = "Sniffles", Boss = "King Sniffles", Model = "Sniffles" },
		{ Name = "Cattail Kid", Boss = "Captain Cattail", Model = "CattailKid" },
		{ Name = "Gemmy", Boss = "King Gemmy", Model = "Gemmy" },
		{ Name = "Pea Pod", Boss = "Big Pea Pod", Model = "PeaPod" },
		{ Name = "Bouncy", Boss = "King Bouncy", Model = "Bouncy" },
		{ Name = "Chilly", Boss = "Queen Chilly", Model = "Chilly" },
	} :: { MonsterDef },
	Badge = "BossSlayer", -- Config.Badges key, awarded for the first boss
}

-- Monsters fight back (Syed, 2026-12-08). Kid friendly: telegraphed attacks you can
-- dodge, health comes back when you step out of the fight, and at 0 you are just
-- "Bonked!" back to the start of the zone with everything kept.
Config.Combat = {
	MaxHealth = 100,
	-- minions: a wind-up squash with a "!" then a bonk on anyone still close
	MinionAttackEvery = 2.6, -- seconds between bonks for one minion
	MinionWindup = 0.7,
	MinionAttackRange = 6, -- studs at scale 1 (grows with the monster)
	MinionDamage = 8, -- health per bonk in the first monster zone
	MinionDamagePerZone = 0.75,
	-- bosses: a slow stomp with a red ring on the ground; jump to dodge
	BossStompEvery = 5,
	BossWindup = 1.1,
	BossStompRadius = 7, -- studs at scale 1 (x the boss scale)...
	BossStompRadiusMax = 20, -- ...up to this: always more than the farthest an axe ring can hit the boss from
	BossDamage = 20,
	BossDamagePerZone = 1,
	BossKnockback = 26, -- studs/s push away from the boss
	JumpClearance = 0.8, -- studs above standing height that count as "in the air"
	MaxDamagePerHit = 35,
	-- healing
	RegenDelay = 4, -- seconds without being hit ("catch your breath")
	RegenPerSecond = 12, -- health per second once out of the fight
	BuddyRange = 14, -- another player this close...
	BuddyRegenMult = 1.5, -- ...heals you faster
	BuddyInCombatPerSecond = 3, -- and a little even mid-fight
	SapChanceMinion = 0.4,
	SapCountBoss = 3,
	SapHeal = 30,
	SapLifetime = 20,
	SapPickupRadius = 3.5,
	SapColor = rgb(170, 255, 90),
	-- Bonked
	BonkDelay = 1.6, -- seconds of dizzy stars before popping back
	SpawnShield = 3, -- seconds nobody can hit you after popping back
}

----------------------------------------------------------------------
-- HUD icons: rendered 3D pictures (tools/blender/icons, previews in the project files)
-- that replace the emoji on the buttons. Upload the chosen set's PNGs as Images, then
-- paste each "rbxassetid://..." here. Empty = the emoji named in IconEmoji is shown.
----------------------------------------------------------------------
Config.Icons = {
	Trophy = "rbxassetid://79679011384647",
	Rebirth = "rbxassetid://125066290903673",
	Trail = "rbxassetid://99998048188579",
	Aura = "rbxassetid://86571763133473",
	Pals = "rbxassetid://93683269797516",
	Gift = "rbxassetid://91376273956513",
	Gem = "rbxassetid://81894586986856",
	Quests = "rbxassetid://120118382273322",
	Gear = "rbxassetid://131683077853112",
	Star = "rbxassetid://108724578484273",
	Lock = "rbxassetid://77725626097464",
	Seed = "rbxassetid://108408648478989",
	Axe = "rbxassetid://140679522563125",
	Crown = "rbxassetid://75248964915949",
} :: { [string]: string }
Config.IconEmoji = {
	Trophy = "🏆", Rebirth = "🔄", Trail = "💨", Aura = "✨", Pals = "🌱", Gift = "🎁", Gem = "💎",
	Quests = "📋", Gear = "⚙", Star = "⭐", Lock = "🔒", Seed = "🌱", Axe = "🪓", Crown = "👑",
} :: { [string]: string }

----------------------------------------------------------------------
-- 3D models (milestone 3). Generated by tools/meshgen; import
-- assets/meshes/AxeThroughMeshes.obj once in Studio, then paste each
-- MeshPart's MeshId here (docs/MESHES.md has a script that prints this block).
-- Empty = the old part-built model is used instead.
----------------------------------------------------------------------
Config.Meshes = {
	-- Axe
	AxeBlade = "rbxassetid://106873484355943",
	AxeEdge = "rbxassetid://119994838738350",
	AxeHandle = "rbxassetid://93881494743847",
	AxeMetal = "rbxassetid://131496103193133",
	-- Thorn
	ThornBody = "rbxassetid://77892273458728",
	ThornSpikes = "rbxassetid://101432531771012",
	-- Blossom
	BlossomTrunk = "rbxassetid://137494823044332",
	BlossomCanopy = "rbxassetid://120221567069247",
	-- Wheat
	WheatLeaves = "rbxassetid://89008712451954",
	WheatBase = "rbxassetid://110465706861657",
	-- Cactus
	CactusBody = "rbxassetid://100073553866261",
	CactusFlowers = "rbxassetid://79912077183812",
	-- Onion
	OnionBody = "rbxassetid://107942343300850",
	OnionLeaves = "rbxassetid://132010344357757",
	-- Reeds
	ReedBlades = "rbxassetid://122396010865136",
	ReedHeads = "rbxassetid://72090440990780",
	-- Crystal
	CrystalBody = "rbxassetid://113446981995331",
	CrystalTips = "rbxassetid://111377353460614",
	-- Pod
	PodStalk = "rbxassetid://77179477000125",
	PodBands = "rbxassetid://118446493433355",
	PodBody = "rbxassetid://103567226281372",
	PodSpikes = "rbxassetid://95658122533277",
	PodSpots = "rbxassetid://86956074775588",
	-- Shroom
	ShroomStem = "rbxassetid://89023527101755",
	ShroomCap = "rbxassetid://96839558195075",
	ShroomSpots = "rbxassetid://88556243582121",
	-- Coral
	CoralBranches = "rbxassetid://128694716462210",
	CoralTips = "rbxassetid://91283711083816",
	-- TreeTiered
	TreeTrunk = "rbxassetid://117614947122804",
	TreeCanopyTiered = "rbxassetid://112371604358614",
	-- TreeRound
	TreeCanopyRound = "rbxassetid://80953801218525",
	-- Hedge
	HedgeSegment = "rbxassetid://106713347387210",
	-- Hub
	Cobble1 = "rbxassetid://117314508335945",
	Cobble2 = "rbxassetid://113248884502115",
	Cobble3 = "rbxassetid://128853316044176",
	WallBlock = "rbxassetid://130351473313334",
	Pillar = "rbxassetid://117718767988262",
	PillarBall = "rbxassetid://99359818634196",
	ShopPost = "rbxassetid://73985168735344",
	Trophy = "rbxassetid://116851844546178",
	FlowerPetals = "rbxassetid://94665925979599",
	FlowerStem = "rbxassetid://134156350767042",
	FlowerCentre = "rbxassetid://115626351391519",
	GrassTuft = "rbxassetid://83906053446476",
	-- optional detail pieces (v2); each model works without them
	AxeRidge = "rbxassetid://114942860347948",
	AxeWrap = "rbxassetid://115308648875765",
	ThornBodyB = "rbxassetid://95979883501848",
	BlossomFlowers = "rbxassetid://93803269254664",
	WheatLeavesB = "rbxassetid://104547803959501",
	ShroomGills = "rbxassetid://133559001600490",
	PodSpikesBase = "rbxassetid://135134094939077",
	TreeCanopyTieredB = "rbxassetid://109591844524382",
	TreeCanopyRoundB = "rbxassetid://74504246502636",
	HedgeSegmentB = "rbxassetid://106711413823308",
	Rock1 = "rbxassetid://120643445066054",
	Rock2 = "rbxassetid://135959148882245",
	ZoneTuft = "rbxassetid://138424959086976",
	Shard = "rbxassetid://106159241041122",
} :: { [string]: string }
-- Plant monster pieces (tools/meshgen/gen_monsters.py -> assets/meshes/AxeThroughMonsters.obj).
-- Same upload steps as above; empty = the part-built monster is used.
Config.MonsterMeshes = {} :: { [string]: string }
Config.MeshScale = {
	Axe = 0.85, -- mesh axe: head at 5.4 studs, about 7.4 tall at scale 1
	Plant = 1.0,
	Tree = 1.45,
}
Config.Scatter = {
	TuftsPerZone = 70, -- non-colliding grass clumps between plants (mesh only)
	RocksPerZone = 14,
	HubRocks = 18,
}

----------------------------------------------------------------------
-- Audio. Only Roblox-licensed audio from the Creator Store. Swap ids here
-- as "rbxassetid://1234567890"; an empty Id means that sound is silent.
----------------------------------------------------------------------
-- Picked by Syed by ear in the sound picker place (tools/soundpicker), 2026-12-08.
Config.Sounds = {
	Chop = { Id = "rbxassetid://9114559794", Volume = 0.35, PitchMin = 1, PitchMax = 1.2 },
	LevelUp = { Id = "rbxassetid://9116422213", Volume = 0.6, PitchMin = 1, PitchMax = 1 },
	Buy = { Id = "rbxassetid://99366249808641", Volume = 0.6, PitchMin = 1, PitchMax = 1 },
	Bank = { Id = "rbxassetid://9126073026", Volume = 0.6, PitchMin = 1, PitchMax = 1 },
	SpeedUp = { Id = "rbxassetid://9125648134", Volume = 0.45, PitchMin = 1, PitchMax = 1 },
	Rebirth = { Id = "rbxassetid://9119816710", Volume = 0.7, PitchMin = 1, PitchMax = 1 },
	Error = { Id = "rbxassetid://9125946536", Volume = 0.5, PitchMin = 1, PitchMax = 1 },
	Click = { Id = "rbxassetid://15675059323", Volume = 0.4, PitchMin = 1, PitchMax = 1 },
	Reward = { Id = "rbxassetid://9045967401", Volume = 0.6, PitchMin = 1, PitchMax = 1 },
	Crit = { Id = "rbxassetid://9113263649", Volume = 0.45, PitchMin = 0.95, PitchMax = 1.1 },
	Gem = { Id = "rbxassetid://9119834602", Volume = 0.45, PitchMin = 0.95, PitchMax = 1.2 },
	Chest = { Id = "rbxassetid://16480580064", Volume = 0.7, PitchMin = 1, PitchMax = 1 },
	Combo = { Id = "rbxassetid://9113867249", Volume = 0.6, PitchMin = 1, PitchMax = 1 },
	RushStart = { Id = "rbxassetid://9117261163", Volume = 0.7, PitchMin = 1, PitchMax = 1 },
	RushEnd = { Id = "rbxassetid://1839997929", Volume = 0.7, PitchMin = 1, PitchMax = 1 },
	-- plant monsters
	BossWake = { Id = "rbxassetid://9114625030", Volume = 0.7, PitchMin = 1, PitchMax = 1 }, -- a big silly yawn / roar
	MonsterBeaten = { Id = "rbxassetid://9125640290", Volume = 0.6, PitchMin = 0.95, PitchMax = 1.1 }, -- cartoon poof
	Stomp = { Id = "rbxassetid://9114036371", Volume = 0.7, PitchMin = 0.9, PitchMax = 1 }, -- boss ground thump
	Bonk = { Id = "rbxassetid://9113438543", Volume = 0.55, PitchMin = 0.95, PitchMax = 1.15 }, -- you get hit: boing / bonk
	Bonked = { Id = "rbxassetid://9120297827", Volume = 0.6, PitchMin = 1, PitchMax = 1 }, -- dizzy birds tweet
	Heal = { Id = "rbxassetid://9116421827", Volume = 0.5, PitchMin = 1, PitchMax = 1.1 }, -- sap pickup sparkle
	-- package 1 (picked by ear 2026-12-12)
	Gift = { Id = "rbxassetid://9126076118", Volume = 0.6, PitchMin = 1, PitchMax = 1 }, -- opening a free gift
	QuestDone = { Id = "rbxassetid://115778296381875", Volume = 0.6, PitchMin = 1, PitchMax = 1 }, -- a quest finished
	FieldClear = { Id = "rbxassetid://3918093916", Volume = 0.7, PitchMin = 1, PitchMax = 1 }, -- a whole field cleared
	Overkill = { Id = "rbxassetid://9116385087", Volume = 0.5, PitchMin = 0.95, PitchMax = 1.1 }, -- shockwave boom
	Launch = { Id = "rbxassetid://9119900977", Volume = 0.6, PitchMin = 1, PitchMax = 1 }, -- launch pad whoosh
	Land = { Id = "rbxassetid://12222054", Volume = 0.5, PitchMin = 1, PitchMax = 1 }, -- landing thump
	-- package 2, Plant Pals (picked by ear 2026-12-12)
	Seed = { Id = "rbxassetid://9117834431", Volume = 0.5, PitchMin = 1, PitchMax = 1.15 }, -- a seed found
	Plant = { Id = "rbxassetid://9125539811", Volume = 0.5, PitchMin = 1, PitchMax = 1.1 }, -- a seed goes in a pot
	PalReady = { Id = "rbxassetid://9126073001", Volume = 0.5, PitchMin = 1, PitchMax = 1 }, -- a pot finished growing
	Hatch = { Id = "rbxassetid://9125994785", Volume = 0.7, PitchMin = 1, PitchMax = 1 }, -- a pal pops out
	HatchRare = { Id = "rbxassetid://9119220836", Volume = 0.8, PitchMin = 1, PitchMax = 1 }, -- an Epic or Golden pal pops out
	-- fight pack (empty until Syed picks them by ear)
	Throw = { Id = "", Volume = 0.6, PitchMin = 0.95, PitchMax = 1.1 }, -- axes thrown
	Catch = { Id = "", Volume = 0.4, PitchMin = 1, PitchMax = 1.1 }, -- axes back in the ring
	Stagger = { Id = "", Volume = 0.7, PitchMin = 1, PitchMax = 1 }, -- a boss falls over dizzy
	Charge = { Id = "", Volume = 0.6, PitchMin = 1, PitchMax = 1 }, -- a boss charges
	Thorns = { Id = "", Volume = 0.5, PitchMin = 0.9, PitchMax = 1.1 }, -- thorn balls land
	WeakHit = { Id = "", Volume = 0.5, PitchMin = 1, PitchMax = 1.2 }, -- your axes hit a weak spot
	-- punchy boss fights (docs/PLAN_BOSS.md): empty until Syed picks them by ear
	Orb = { Id = "", Volume = 0.6, PitchMin = 1, PitchMax = 1.1 }, -- you grab a power orb (GIANT axes)
	Roar = { Id = "", Volume = 0.7, PitchMin = 0.9, PitchMax = 1 }, -- a boss gets up into a new phase
	BossFinish = { Id = "", Volume = 0.8, PitchMin = 1, PitchMax = 1 }, -- the slow-mo last hit on a boss
	GradeS = { Id = "", Volume = 0.7, PitchMin = 1, PitchMax = 1 }, -- the time grade stamps on screen
} :: { [string]: SoundDef }
-- Background music plays these tracks in order, then starts over. One track = it loops.
Config.Music = {
	Volume = 0.25,
	Tracks = {
		"rbxassetid://1839029058", -- Happyland (APM), the trap game's lobby track
		"rbxassetid://139242395374944", -- Playground Adventure (FunziWorld Music), the trap game's 2nd lobby track
		"rbxassetid://1837386058", -- Pop It (APM), picked in the sound picker
	} :: { string },
	-- First-join intro trailer track (Syed's pick, the same as the trap game's intro): "Pirate Battle (30)"
	-- (APM, 30.9 s). About 141 BPM, a bar hit every 1.70 s from 1.09 s, climax 24.9-27.4 s. Plays once;
	-- the playlist above is ducked while it plays (Audio.duckMusic).
	Intro = { Id = "rbxassetid://1842943982", Volume = 0.35 },
}
Config.MaxChopSoundsPerSecond = 12

----------------------------------------------------------------------
-- First-join intro trailer (client only, docs/PLAN_INTRO.md). Every moment is a
-- beat number n on the music grid: time = FirstBeat + n * 60 / Bpm. A multiple of 4
-- is a bar downbeat. Shot geometry is in Controllers/Intro.luau (it films the real
-- world from World.luau); timings, captions, colours and fonts are here.
----------------------------------------------------------------------
Config.Intro = {
	Enabled = true,
	Music = { Bpm = 141, BeatsPerBar = 4, FirstBeat = 1.09 },
	EndBeat = 64, -- hand-off to the normal camera (28.3 s)
	SkipAfter = 1, -- seconds before Skip shows
	WaitForSave = 15, -- the intro waits at most this long for the IntroSeen attribute
	CharacterWait = 8, -- and for your character (the avatar clone is made from it)
	MusicLoadWait = 4, -- and for the track to load, then plays anyway
	MusicSyncSeconds = 8, -- how long the intro watches for the audio to start (late phone loads)
	MusicSnapDrift = 0.3, -- drift under this snaps the clock to the audio; more seeks the audio to the clock
	AppearanceWait = 5, -- the intro waits at most this long for your accessories to load (the clone copies them)
	MusicStopFade = 1.5, -- the track fades out over this long after the hand-off
	MusicResumeFade = 1.2, -- the playlist fades back in over this long
	LiteFrameTime = 1 / 30, -- average frame time in the first second above this = lite mode (fewer effects)
	DisplayOrder = 50,
	Fov = 70,

	-- shot starts (beats); each shot runs to the next one
	Shots = {
		Chop = 0,
		Pop = 8,
		LevelUp = 12,
		Bank = 16,
		Shop = 22,
		Trails = 28,
		Boss = 32,
		Rebirth = 44,
		Endless = 50,
		Title = 56,
		Swoop = 60,
	},
	-- single moments (beats)
	Beats = {
		Banked = 20, -- crossing the return line
		Bought = 26, -- the ring turns into Blaze Axes
		BossWake = 32,
		TeamUp = 36,
		BossBeaten = 40,
		GateOpen = 41,
		Rebirth = 46,
		TitleSub = 58,
		TitleOut = 62,
	},
	-- caption cards: { beat, line 1, line 2 (optional) }; the card leaves when the next one arrives
	Captions = {
		{ 0, "AXES SPIN", "CHOP THE THORNS!" },
		{ 8, "PLANTS POP", "+WINS  +XP" },
		{ 12, "LEVEL UP!", "MORE AXES!" },
		{ 16, "BANK YOUR WINS", "AT THE HUB" },
		{ 22, "BUY STRONGER AXES", "" },
		{ 28, "TRAILS & AURAS", "MORE POWER!" },
		{ 32, "BOSS GATES!", "BEAT THE BOSS" },
		{ 36, "TEAM UP!", "SHARE THE WINS" },
		{ 40, "GATE OPEN!", "NEXT ZONE!" },
		{ 44, "REBIRTH!", "PERMANENT POWER!" },
		{ 50, "ENDLESS ZONES!", "HOW FAR CAN YOU GO?" },
	} :: { { any } },
	CaptionEndBeat = 55.5, -- the last card leaves before the title
	Title = "AXE THROUGH",
	TitleSub = "Chop your way through!",
	SkipText = "SKIP ⏩",
	BankText = "+1.2K WINS",
	BoughtText = "BOUGHT BLAZE AXE!",
	-- what the hero carries in each part (axe index into Config.Axes, axe count)
	Hero = {
		StartAxe = 1,
		StartCount = 3,
		LevelCount = 6,
		BoughtAxe = 5, -- Blaze
		Trail = 5, -- Prism (Config.Trails)
		Aura = 5, -- Galaxy (Config.Auras)
		RebirthAxe = 12, -- Celestial, one big axe after rebirth
		EndlessCount = 8,
		WalkSpeed = 9, -- studs/s in the chop shots
		RunSpeed = 15, -- the endless sprint
	},
	BossZone = 3,
	EndlessZone = 5,

	-- look
	Font = Enum.Font.LuckiestGuy, -- headline captions (GRAPHICS_GUIDE section 7)
	SubFont = Enum.Font.FredokaOne,
	CaptionPalette = { rgb(255, 221, 51), rgb(124, 255, 107), rgb(94, 231, 255), rgb(255, 143, 216), rgb(255, 154, 60) },
	CardTop = 0.16, -- share of the screen height
	CardHeight = 0.24,
	CardWidth = 0.56, -- leaves the top-right corner free for Skip (667 px phones too)
	CardTilt = -3, -- degrees
	CardPopSeconds = 0.34,
	CardSlamFrom = 1.6, -- slam-in stays clear of Skip (0.56 x 1.6 < 0.9 of the width)
	CardSpinDeg = 14,
	CardSwayDeg = 1.6,
	CardSwayHz = 1.4,
	CardBreathe = 0.025,
	CardLineStagger = 0.12,
	CardOutSeconds = 0.18,
	TextMin = 22, -- px: readable on the smallest phones
	TextMax = 96,
	Stroke = 4,
	TitleColor = rgb(255, 221, 51),
	SubColor = rgb(255, 255, 255),
	SkipColor = rgb(40, 150, 255),
	SkipHeightPx = 56,
	SkipWidthPx = 132,
	SkipTopPx = 8, -- inside the CoreUISafeInsets area (already below the top bar and notch)
	SkipFadeSeconds = 0.3,
	FadeInSeconds = 0.9,
	-- camera punches (degrees, negative = push in), shakes (radians), flashes, speed lines; beats
	FovPunches = {
		{ 0, -4, 0.4 },
		{ 12, -6, 0.5 },
		{ 20, -5, 0.4 },
		{ 26, -4, 0.35 },
		{ 32, -5, 0.45 },
		{ 40, -8, 0.6 },
		{ 46, -7, 0.5 },
		{ 56, -8, 0.6 },
	} :: { { number } },
	Shakes = {
		{ 12, 0.35, 0.014 },
		{ 40, 0.5, 0.028 },
		{ 46, 0.4, 0.02 },
		{ 56, 0.4, 0.022 },
	} :: { { number } },
	Flashes = {
		{ 0, rgb(255, 255, 255), 0.85, 0.35 },
		{ 12, rgb(255, 221, 51), 0.7, 0.35 },
		{ 20, rgb(255, 227, 110), 0.7, 0.35 },
		{ 40, rgb(255, 255, 255), 0.55, 0.4 },
		{ 46, rgb(200, 130, 255), 0.6, 0.4 },
		{ 56, rgb(255, 255, 255), 0.5, 0.45 },
	} :: { { any } },
	SpeedLines = {
		{ 50, 56, 0.8 },
		{ 60, 64, 1 },
	} :: { { number } },
	SpeedLineCount = 18,
	SpeedLineLiteCount = 8,
	ConfettiCount = 36, -- UI confetti on the title (skipped in lite mode)
	ConfettiColors = { rgb(255, 90, 120), rgb(255, 221, 51), rgb(110, 230, 255), rgb(150, 255, 110), rgb(210, 130, 255) },
	SwoopFovExtra = 20, -- the swoop starts this much wider and settles on Config.Camera.Fov
	-- Roblox's own default animations (public). R15 / R6 ids; a missing one just slides.
	Anims = {
		R15 = { Idle = 507766666, Walk = 507777826, Run = 507767714, Cheer = 507770677 },
		R6 = { Idle = 180435571, Walk = 180426354, Run = 180426354, Cheer = 129423030 },
	} :: { [string]: { [string]: number } },
	BuddyColors = { { rgb(255, 204, 153), rgb(80, 160, 255), rgb(40, 60, 120) }, { rgb(190, 130, 90), rgb(255, 120, 80), rgb(60, 50, 50) } }, -- skin, shirt, legs
}

----------------------------------------------------------------------
-- Milestone 2: leaderboards, badges, daily reward, passes, analytics.
-- Every id is 0 until Syed creates it on the Creator Dashboard; 0 = feature skipped.
----------------------------------------------------------------------
Config.Leaderboards = {
	Size = 10,
	RefreshSeconds = 60,
	MinBudget = 2,
	MinWinsToList = 100, -- don't write players below this (and 0 rebirths)
	WinsSuffix = "_TopWins", -- appended to DataStoreName
	RebirthsSuffix = "_TopRebirths",
	-- far corners of the hub by the lane, angled toward the spawn, so they don't
	-- crowd the screen at spawn
	WinsBoardPosition = Vector3.new(-40, 0, 40),
	RebirthsBoardPosition = Vector3.new(40, 0, 40),
	BoardSize = Vector2.new(12, 15),
}

Config.Badges = { Zone5 = 0, Zone10 = 0, FirstRebirth = 0, Rebirth10 = 0, FirstAxe = 0, BossSlayer = 0 } :: { [string]: number }

Config.Daily = {
	CooldownHours = 20,
	StreakWindowHours = 48,
	Rewards = { 50, 75, 110, 150, 225, 300, 625 }, -- x zoneWins(BestZone); loops after day 7 (x2.5 after Iron Axe went to 120)
	AutoOpenDelay = 3,
}

-- RobuxPrice = the price to set on the website; the UI shows the live price from GetProductInfo.
-- Milestone 4 adds ExtraAxe, Vip, FastWalk, TurboSpin (docs/PLAN_M4.md). None blocks free players.
Config.Passes = {
	DoubleWins = { Id = 0, RobuxPrice = 199, Mult = 2, Name = "2x Wins", Text = "Double Wins from every plant you chop." },
	AutoCollect = { Id = 0, RobuxPrice = 149, Interval = 10, Name = "Auto-Collect", Text = "Your Wins bank every 10 s. No walking back!" },
	ExtraAxe = { Id = 0, RobuxPrice = 249, Axes = 1, Name = "+1 Axe", Text = "One more axe spinning around you, forever." },
	Vip = { Id = 0, RobuxPrice = 299, XpMult = 1.2, Name = "VIP", Text = "Gold VIP tag, [VIP] chat tag and +20% XP." },
	FastWalk = { Id = 0, RobuxPrice = 99, WalkMult = 1.25, Name = "Fast Walk", Text = "Walk 25% faster everywhere." },
	-- "Auto-Chop" in the pitch: chopping is already automatic, so this keeps your axes spinning fast
	TurboSpin = { Id = 0, RobuxPrice = 199, MinSpeed = 2, Name = "Turbo Spin", Text = "Axes always spin at least x2 and the speed never drops below it." },
}

-- Developer products. Boost products are also the reward for the optional rewarded ad
-- (Roblox requires ad rewards to be products you can buy in the shop).
Config.Products = {
	WinsPack = { Id = 0, RobuxPrice = 29, BestZonePlants = 300, Name = "Wins Pack", Text = "Wins worth 300 plants from your best zone." },
	WinsPackBig = { Id = 0, RobuxPrice = 99, BestZonePlants = 1500, Name = "Big Wins Pack", Text = "Wins worth 1,500 plants from your best zone." },
	WinsPackHuge = { Id = 0, RobuxPrice = 299, BestZonePlants = 6000, Name = "Huge Wins Pack", Text = "Wins worth 6,000 plants from your best zone." },
	BoostMult = 2, -- Wins multiplier while a bought / ad boost (Boost15, Boost5) runs
	Boost15 = { Id = 0, RobuxPrice = 49, Minutes = 15, Name = "2x Wins 15 min", Text = "Double Wins for 15 minutes. Stacks with everything!" },
	Boost5 = { Id = 0, RobuxPrice = 19, Minutes = 5, Name = "2x Wins 5 min", Text = "Double Wins for 5 minutes." },
}

-- Optional rewarded video ad: a button in the Store that plays an ad and grants Products.Boost5.
-- Needs Boost5.Id, ads enabled for the experience in Creator Hub (Monetization > Ads) and an
-- eligible player (Roblox hides ads from under-13s and some regions; the button then never shows).
Config.Ads = {
	Enabled = true,
	PlacementId = 0, -- optional placement id from Creator Hub; 0 = none
	Cooldown = 300, -- seconds between ad offers for one player
	Text = "Watch an ad: 2x Wins for 5 min",
}

-- Roblox Premium members get a small Wins bonus (Premium Payouts also pay us for their playtime).
Config.Premium = { WinsMult = 1.1 }

-- Cosmetic axe skins (game passes): change the look of your axes only, never their Power.
export type SkinDef = { Name: string, PassId: number, RobuxPrice: number, Blade: Color3, Edge: Color3, Handle: Color3, Glow: boolean? }
Config.AxeSkins = {
	{ Name = "Rainbow", PassId = 0, RobuxPrice = 149, Blade = rgb(255, 90, 200), Edge = rgb(120, 230, 255), Handle = rgb(255, 220, 80), Glow = true },
	{ Name = "Lava", PassId = 0, RobuxPrice = 149, Blade = rgb(255, 80, 20), Edge = rgb(255, 210, 90), Handle = rgb(40, 20, 20), Glow = true },
	{ Name = "Galaxy", PassId = 0, RobuxPrice = 199, Blade = rgb(70, 40, 160), Edge = rgb(230, 170, 255), Handle = rgb(20, 16, 40), Glow = true },
} :: { SkinDef }

-- Game feel (client only): screen shake, hit-pause, mega chops, flying Wins, fireworks.
Config.Juice = {
	ShakeCrit = 0.25, -- studs of camera shake
	ShakeGolden = 0.45,
	ShakeMega = 0.8,
	ShakeRebirth = 1.2,
	ShakeTime = 0.18,
	HitPause = 0.05, -- seconds the local axe ring freezes on a crit
	MegaChopKills = 8, -- plants broken in one server tick for "MEGA CHOP!"
	MegaCooldown = 20, -- seconds between mega chops (strong players clear 8+ every tick)
	ShakeCooldown = 0.4, -- crit / golden shakes at most this often
	MegaSlowMo = 0.35, -- debris speed during a mega chop
	MegaSlowTime = 0.35,
	FovPunch = 6, -- degrees
	FlyingCoins = 8,
	CounterTickTime = 0.6,
	ComboPitchMax = 0.5, -- chop sound pitch rises up to +50% with the combo
	ComboPitchAt = 100, -- combo at which the pitch is maxed
}

Config.ReceiptHistory = 50

Config.Analytics = {
	Enabled = true,
	EconomyBankInterval = 60,
	Funnel = { "Joined", "FirstChop", "SecondAxe", "FirstBank", "FirstAxeBought", "FirstTrail", "FirstRebirth" },
}

-- Light anti-spam on client requests.
Config.RequestsPerSecond = 6

-- DataStore. Bump the version suffix to wipe test data.
Config.DataStoreName = "AxeThrough_v1"
Config.AutosaveSeconds = 120

return Config
