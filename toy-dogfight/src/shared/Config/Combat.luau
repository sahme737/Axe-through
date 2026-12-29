--!strict
-- Weapons, damage, aim help, pickups, drops. Maths: docs/DESIGN.md sections 4 and 5.
local Types = require(script.Parent.Parent.Types)

local Weapons: { [string]: Types.WeaponDef } = {
	-- 10 hits on a 100-health plane: 1.1 s if every pellet lands, about 3 to 4 s in a real chase. docs/FIGHT.md
	pellet = {
		id = "pellet",
		name = "Pellet gun",
		kind = "gun",
		damage = 10,
		speed = 320, -- 8x cruise: lead a crossing plane by about 1/8 of the distance
		life = 0.6, -- 192 studs: across a kitchen, not across the house
		radius = 2.2, -- fat pellets: close counts
		rate = 8, -- one remote each: 8/s per player is cheap
		ammo = 0,
		count = 1,
		spread = 0.5,
		splash = 0,
		gravity = 0,
		homing = 0,
		arm = 0,
	},
	-- 70: two down anything, one finishes a hurt plane. A late roll (Flight.Roll.shake) or a wall beats it, weaving does not.
	rocket = {
		id = "rocket",
		name = "Bottle rocket",
		kind = "rocket",
		damage = 70,
		speed = 84, -- faster than the fastest boost (68), so running alone does not work
		life = 3.6, -- 302 studs
		radius = 5,
		rate = 0.8,
		ammo = 2,
		count = 1,
		spread = 0,
		splash = 7, -- a close pass on a wall still stings
		gravity = 0,
		homing = 120, -- degrees/s: turn radius 40, about a hard turning plane's own
		arm = 0.2,
	},
	-- 6 x 8 = 48 up close, one or two bands at the edge of range.
	band = {
		id = "band",
		name = "Rubber band blaster",
		kind = "spread",
		damage = 8,
		speed = 240,
		life = 0.35, -- 84 studs: a short-range answer to a tail
		radius = 1.3,
		rate = 1.6,
		ammo = 4,
		count = 6,
		spread = 7,
		splash = 0,
		gravity = 0,
		homing = 0,
		arm = 0,
	},
	-- Lobbed ahead, bounces, bursts. Clears a defended switch ring.
	marble = {
		id = "marble",
		name = "Marble bomb",
		kind = "bomb",
		damage = 50,
		speed = 55, -- on top of the plane's own speed (Inherit)
		life = 2.2, -- bursts when time runs out
		radius = 2.5,
		rate = 1.2,
		ammo = 3,
		count = 1,
		spread = 0,
		splash = 26, -- wider than the 14-stud switch ring, so guarding one has a price
		gravity = 70, -- drops 35 studs in the first second
		homing = 0,
		arm = 0.15,
	},
	-- Dropped behind. Punishes chasers and blind corners.
	tack = {
		id = "tack",
		name = "Thumbtack mines",
		kind = "mine",
		damage = 32,
		speed = 0,
		life = 18, -- about three passes through a doorway
		radius = 5, -- a cluster nine studs across fills a third of a ring
		rate = 1.6,
		ammo = 3,
		count = 1,
		spread = 0,
		splash = 0,
		gravity = 0, -- hangs in the air, spinning
		homing = 0,
		arm = 0.8, -- the dropper is 32 studs away by then
	},
	-- The train prize. Also takes the room it bursts in.
	firework = {
		id = "firework",
		name = "Big firework",
		kind = "blast",
		damage = 85, -- full damage inside BlastCore; fades to BlastEdge at the rim
		speed = 95,
		life = 1.6, -- 152 studs, then bursts by itself
		radius = 4,
		rate = 1,
		ammo = 1,
		count = 1,
		spread = 0,
		splash = 48, -- half the kitchen's short side
		gravity = 0,
		homing = 0,
		arm = 0.25,
	},

	-- THE MISSILE SLOT (Kits.Missiles; ammo and refill: Missiles.loadout below). Each is best at one thing and worse at another than the bottle rocket.
	-- Slow and stubborn: turns twice as tightly, but any boost outruns it, and everybody hears it quack.
	duck = {
		id = "duck",
		name = "Quackers",
		kind = "rocket",
		damage = 65,
		speed = 56,
		life = 6, -- 336 studs
		radius = 6,
		rate = 0.8,
		ammo = 2,
		count = 1,
		spread = 0,
		splash = 7,
		gravity = 0,
		homing = 200, -- radius 16
		arm = 0.2,
	},
	-- 5 x 17 = 85 if all sting; usually three do. Best at someone flying straight, or at three things in a row.
	swarm = {
		id = "swarm",
		name = "Angry bees",
		kind = "rocket",
		damage = 17,
		speed = 78,
		life = 3,
		radius = 3.5,
		rate = 0.8,
		ammo = 2,
		count = 5,
		spread = 26,
		splash = 0,
		gravity = 0,
		homing = 100,
		arm = 0.2,
	},
	-- Half the damage; then they are slow for a moment and your gun does the rest.
	lolly = {
		id = "lolly",
		name = "Ice lolly",
		kind = "rocket",
		damage = 32,
		speed = 84,
		life = 3.6,
		radius = 5,
		rate = 0.8,
		ammo = 2,
		count = 1,
		spread = 0,
		splash = 0,
		gravity = 0,
		homing = 120,
		arm = 0.2,
		slow = 0.4, -- of its speed gone for Combat.Slow.time
	},
	-- Lobbed, bounces twice, bursts into six. No homing: the best at forts and bosses, the hardest at planes.
	party = {
		id = "party",
		name = "Party bomb",
		kind = "bomb",
		damage = 45,
		speed = 55,
		life = 2.2,
		radius = 4,
		rate = 1,
		ammo = 2,
		count = 1,
		spread = 0,
		splash = 18,
		gravity = 60,
		homing = 0,
		arm = 0.15,
		split = 6, -- poppers, Combat.Split
	},
	-- Slower than every plane's cruise and hardly turns: a plane hit by it was not looking. Never downs a Sprout by itself.
	pickle = {
		id = "pickle",
		name = "The Big Pickle",
		kind = "rocket",
		damage = 95,
		speed = 44,
		life = 6, -- 264 studs
		radius = 8,
		rate = 0.5,
		ammo = 1,
		count = 1,
		spread = 0,
		splash = 28,
		gravity = 0,
		homing = 40, -- radius 63
		arm = 0.4,
	},
	-- Falls out of Night Manta (BombBay). Nobody picks it
	pudding = {
		id = "pudding",
		name = "Pudding bomb",
		kind = "bomb",
		damage = 26, -- on things x Missions.Base.special, as all of these
		speed = 0, -- on top of the plane's own speed
		life = 3,
		radius = 4,
		rate = 1,
		ammo = 0,
		count = 1,
		spread = 0,
		splash = 14,
		gravity = 90,
		homing = 0,
		arm = 0,
	},
}

return {
	Weapons = Weapons,
	Primary = "pellet",
	Specials = { "rocket", "band", "marble", "tack", "firework" }, -- from pickups and the train
	Loadout = { "rocket", "duck", "swarm", "lolly", "party", "pickle" }, -- the Missile slot, in Kits.Missiles order

	-- Share of the plane's velocity added to the shot (all others: 0, they fly at `speed`)
	Inherit = { marble = 1, party = 1, pudding = 1 } :: { [string]: number },
	-- Special ammo multiplier by plane, rounded up. The train firework is never multiplied.
	AmmoScale = { mallard = 1.5 } :: { [string]: number },

	Splash = {
		edge = 0.3, -- share of damage at the rim, straight line from full damage at the centre
		selfDamage = false, -- all ages: your own toy never hurts you
		friendlyFire = false,
		needsSight = true, -- a wall or cupboard door protects you
	},
	BlastCore = 16, -- studs of full firework damage
	BlastEdge = 0.35, -- share of firework damage at the rim
	BonusAmmo = 2, -- x ammo from the gold pickups in the shortcuts (PickupSpot.bonus)
	MarbleBounces = 2,
	MarbleBounceKeep = 0.65, -- speed kept each bounce
	MarbleFuse = 14, -- studs from an enemy that sets it off
	MinesPerPlane = 4, -- the oldest vanishes; keeps doorways passable

	-- The shot bends towards the lead point of the best target inside this cone. Never homes afterwards.
	AimHelp = {
		range = 170, -- studs; further shots are pure skill
		degrees = { touch = 12, gamepad = 12, mouse = 11 } :: { [string]: number },
		strength = { touch = 0.92, gamepad = 0.92, mouse = 0.9 } :: { [string]: number }, -- share of the gap closed
		serverMax = 25, -- degrees between plane nose and shot the server accepts as help: a locked shot (LockOn.shotCone)
		robots = 12, -- robots get no more help than an unlocked player
		needsSight = true,
	},

	-- The LOCK button (client): holds on to one enemy, aims your shots at them and leans the nose after them
	LockOn = {
		range = 180, -- studs
		cone = 60, -- degrees from the nose to take somebody
		keepRange = 1.2, -- x range before it starts to slip
		keepCone = 110,
		keepTime = 1.5, -- seconds out of range or view before it lets go
		wallTime = 0.7, -- the same when only a wall is in the way
		shotCone = 25, -- degrees a locked shot leaves the nose by
		steer = 0.75, -- stick it adds; steering clearly the other way still wins
		strength = 0.85, -- share of the way to the lead point a locked shot goes
		-- Locked bullets swing across a plane instead of drilling it: 2.2 to 2.6 s from the first
		-- shot to down at 60 to 80 studs, 1.5 s at 35, against somebody who weaves a little (tests/fight.luau)
		sway = 14, -- degrees to either side, before the nose counts
		swayRange = 55, -- studs: no wider than at this distance
		swayTime = 0.9, -- seconds there and back
		swayNose = 10, -- degrees: with the nose nearer than this it swings less, down to
		swayLeast = 0.5, -- this share with the nose dead on
		cycle = 4, -- seconds: presses closer together than this walk through everybody in range, then let go
		missileSlack = 8, -- degrees past Lock.cone a missile may leave the rail; further off it waits for the nose
		missileWait = 2.5, -- seconds it waits
		serverSlack = 20, -- what the server allows at that moment
		serverWatch = 45, -- and while it counts how long you have had them in view
	},

	-- Every person's plane grows a missile back when it carries nothing. Robots do not.
	Missiles = {
		id = "rocket", -- for whoever has nothing else in the slot
		ammo = 1,
		first = 2, -- seconds after a launch
		refill = 8, -- seconds after the last special was used up
		-- The slot: seconds instead of `refill`. Ammo is always `ammo` x POWER x AmmoScale
		loadout = { rocket = 8, duck = 8, swarm = 8, lolly = 7, party = 7, pickle = 12 } :: { [string]: number },
		pickupIsYours = true, -- a rocket pickup gives the missile you have in the slot
	},

	-- WeaponDef.slow: speed x (1 - slow). Turning stays, so nobody is helpless; a roll shakes the ice off. Hit again: the time starts again, it never adds up
	Slow = { time = 2.5, rest = 3 }, -- after it no new ice for `rest`
	-- WeaponDef.split: where it bursts, this many poppers fly out flat, evenly round, and burst at the first touch or after `time`
	Split = { damage = 0.3, splash = 9, speed = 45, time = 0.45, most = 2 }, -- damage x the bomb's; one target takes at most `most` of them: 45 + 27 = 72, like a rocket
	-- PlaneStats.bombBay: a `weapon` falls when an enemy thing (never a plane) is in the box below, in sight
	BombBay = { weapon = "pudding", down = { 10, 110 }, ahead = 45, side = 14, mostAlive = 3 },

	-- Rocket lock
	Lock = {
		range = 180,
		minRange = 20,
		cone = 25, -- degrees half angle
		time = 0.55, -- seconds to lock: long enough to see it coming
		keep = 0.4, -- seconds a lock survives outside the cone
		blind = 0.4, -- seconds without sight after which a flying missile loses its target for good
		unlockedDamage = 1, -- it can be fired without a lock and just flies straight
		warnTarget = true, -- the target sees and hears the lock: a roll should be a choice, not luck
	},

	-- An enemy on your tail (client, Controllers/Threat): the warning before the answer
	Threat = {
		range = 110, -- studs
		cone = 20, -- degrees: how far off its nose you are
		time = 0.5, -- seconds in there before it counts
		quiet = 3, -- seconds after the last hit or lock that still count as fighting
		closeRange = 35, -- your own locked target nearer than this and ahead of you, or
		wideAngle = 60, -- further off your nose than this: "SLOW DOWN!"
	},

	-- Server fairness
	Rewind = {
		refusedInRow = 3, -- shots of one person refused in a row before the server log says so, once
		max = 0.35, -- seconds: interpolation 0.12 + 230 ms round trip. Worse connections must lead their shots
		originSlack = 14, -- studs between the claimed muzzle and where the server has you
		directionSlack = 40, -- degrees between plane nose and claimed shot
		rateSlack = 1.15, -- allowed over weapon rate, measured with a token bucket
		rateBurst = 3,
	},
	MuzzleGap = 5, -- studs in front of the plane centre where shots start
	SpecialCooldown = 0.25, -- seconds between the last pellet and a special; stops double-tap mistakes

	Crash = {
		softDamage = 0, -- bumps are free
		freeLevel = 4, -- people below this pilot level only bounce: walls never hurt somebody still learning
		hardMin = 10, -- at Bounce.hardSpeed
		hardMax = 35, -- at fullSpeed and above: three bad crashes, not one, end a Sprout
		fullSpeed = 72,
		creditTime = 6, -- a crash this soon after a hit counts for the last attacker
		ramDamage = 22, -- each, enemy planes only; teammates pass through each other
		ramCooldown = 1,
		ramKnock = 32,
	},

	Assist = {
		window = 10, -- seconds
		minDamage = 20, -- a fifth of a Sprout
	},
	DealtWindow = 20, -- seconds: "You took 62 off them" on the down card

	HitFeedback = {
		lowHealth = 0.5, -- share of health where smoke and the glue hint start
		markerTime = 0.18, -- seconds
		numbers = true, -- small damage numbers for the shooter
	},

	-- Respawn seconds are measured from the pickup being taken. rocket > the rest because it is easiest to use.
	Pickups = {
		radius = 9, -- plus the plane's radius
		off = { "band", "marble", "tack" }, -- not on the map: too much to choose from in a fight (docs/FIGHT.md). The weapons still work
		respawn = { rocket = 20, band = 15, marble = 15, tack = 15, glue = 18 } :: { [string]: number },
		glueHeal = 50, -- half a Sprout
		glueNeedsDamage = true, -- a full-health plane flies through and leaves it
		sameKindRefills = true, -- same kind tops up to full ammo; full ammo leaves the pickup alone
		newKindReplaces = true, -- except while carrying the firework
		fireworkBlocksPickups = true,
		readyAtStart = true,
	},

	-- What a shot-down plane leaves behind
	Drop = {
		parts = 4, -- worth: about one shoot-down reward, for whoever is brave enough to grab it
		heal = 10, -- a little repair, so finishing a fight near the wreck pays
		radius = 10,
		life = 14,
		sink = 8, -- studs/s down
		floor = 14, -- height it stops at, still flyable
		maxInWorld = 14, -- the oldest goes first
		ownerDelay = 1, -- seconds before the downed plane's own team can take it
	},
}
