--!strict
-- Shared types. See docs/TECH.md.

export type PlaneStats = {
	speed: number, -- cruise, studs/s
	boostSpeed: number,
	boostTime: number, -- seconds of boost in a full tank
	boostRefill: number, -- seconds to refill from empty
	turn: number, -- degrees/s, yaw
	pitch: number, -- degrees/s
	health: number,
	damage: number, -- multiplier on the primary gun
	radius: number, -- collision sphere
	gunRate: number?, -- x the primary gun's shots per second (Grizzly)
	bombBay: number?, -- seconds from bomb to bomb: drops small bombs on enemy things below by itself (Night Manta), Config.Combat.BombBay
	brakeTurn: number?, -- replaces Handling.brakeTurn (The Saucer)
}

export type FlightInput = {
	steer: Vector2, -- x: right +1, y: up +1
	boost: boolean,
	roll: number, -- -1 left, 0 none, 1 right (edge triggered by the caller)
	brake: boolean,
	throttle: number?, -- -1 slowest, 0 or nil cruise, 1 fastest
}

export type FlightState = {
	position: Vector3,
	yaw: number, -- radians
	pitch: number, -- radians, nose up positive
	bank: number, -- radians, visual and used for the turn feel
	speed: number,
	boost: number, -- 0..1 tank
	boosting: boolean,
	rollTime: number, -- seconds left of a barrel roll, 0 = none
	rollDir: number,
	rollCooldown: number,
	knock: Vector3, -- velocity added by bounces, fades out
	stun: number, -- seconds of reduced control after a hard crash
	ice: number?, -- seconds left of Flight.freeze (Config.Combat.Slow), nil or 0 = none
	iceShare: number?, -- of its speed gone meanwhile
	iceRest: number?, -- seconds in which no new ice takes
}

export type Contact = { position: Vector3, normal: Vector3, speed: number, hard: boolean }

export type WeaponDef = {
	id: string,
	name: string,
	kind: "gun" | "rocket" | "spread" | "bomb" | "mine" | "blast",
	damage: number,
	speed: number,
	life: number, -- seconds
	radius: number, -- hit radius added to the plane's
	rate: number, -- shots per second
	ammo: number, -- 0 = unlimited
	count: number, -- pellets per shot
	spread: number, -- degrees
	splash: number, -- studs, 0 = none
	gravity: number,
	homing: number, -- degrees/s
	arm: number, -- seconds before it can hit
	slow: number?, -- Config.Combat.Slow
	split: number?, -- Config.Combat.Split
}

export type Room = {
	id: string,
	name: string,
	min: Vector3, -- inside faces
	max: Vector3,
	home: number, -- 0 neutral, 1 or 2 = default home team
}

export type Shelf = { room: string, cf: CFrame } -- launch points, several per room
export type Switch = { room: string, cf: CFrame, radius: number } -- ring centre, ring faces LookVector
export type PickupSpot = { id: string, room: string, position: Vector3, kinds: { string }, bonus: boolean? }
export type SecretLine = { id: string, name: string, hint: string, gates: { { cf: CFrame, radius: number } } } -- fly the gates in order, either way round; gate faces LookVector
export type NavPoint = { id: number, position: Vector3, room: string, links: { number }, tight: boolean }

export type Look = {
	paint: string,
	decal: string,
	trail: string,
	burst: string,
	propeller: string,
	team: number,
	mastery: number?, -- 0-5: rank of the plane being flown
	toys: number?, -- POWER 2-5 of this match: the add-ons it wears
	hat: string?, -- cosmetic id, slot Hat
	rider: boolean?, -- a real player sits in it: open cockpit, no peg pilot (client/Avatars)
}

export type PieceInfo = { name: string, label: string, parts: { string } }

export type GoalView = { id: string, text: string, progress: number, target: number, reward: number, claimed: boolean }

-- Per operation, the best over its levels: stars 0-3, seconds on `level`, the highest won (0 = none). Lists have one number per level
export type OpView = { stars: number, best: number, level: number, byLevel: { number }, fails: { number } }

export type ProfileView = {
	parts: number, -- coins
	xp: number,
	level: number,
	owned: { [string]: boolean }, -- planes, missiles and cosmetics by id
	equipped: { Plane: string, Paint: string, Decal: string, Trail: string, Burst: string, Propeller: string, Hat: string, Missile: string },
	ops: { [string]: OpView }, -- only those flown to the end at least once
	opsWon: number,
	opStars: number, -- all of them, for the Saucer and the hats
	nextOp: string, -- what the big PLAY button offers
	nextLevel: number,
	goals: { GoalView },
	goalsResetAt: number, -- next UTC midnight
	dailyReady: boolean, -- the welcome gift can be taken
	dailyParts: number, -- and what it is, always the same
	settings: { [string]: any },
	stats: { [string]: number },
	tutorialDone: boolean,
	vip: boolean,
	status: string, -- "loading" | "ready" | "temporary" (not being saved right now)
	levelInto: number,
	levelNeed: number,
	stars: number, -- ace stars after level 50, not mission stars
	medals: { [string]: boolean },
	squad: any?,
	friends: { string }, -- names of friends in this server
	-- Polish pass (docs/POLISH.md)
	records: { [string]: number }, -- best in one match: score, downs, base, streak, damage
	mastery: { [string]: number }, -- mastery rank 0-5 per plane
	masteryPoints: { [string]: number },
	secrets: { [string]: boolean }, -- stunt lines found
	seen: { [string]: boolean }, -- cutscenes: "opening", an operation's id, "epilogue"
	tried: { [string]: boolean }, -- planes that had their TRY IT today
	flying: string, -- the plane at the next launch
	picks: number, -- unspent level choices
	pickOffer: { string }?, -- two cosmetic ids to choose from
}

-- Something shots can hit that is not a plane (docs/MISSIONS.md 11). Numbers: 1-12 planes, 101/102 bases, 110+i Layout.Toys, 140+i Layout.Smash, 201+ job things, 301+ those of an operation (OpRules)
export type Target = {
	n: number,
	id: string,
	group: "base" | "toy" | "smash" | "job" | "op",
	kind: string,
	room: string,
	position: Vector3,
	to: Vector3?, -- other end of its lane
	half: Vector3?, -- a box instead of a ball
	radius: number,
	grow: number?, -- x radius to be hit, nil = 1 (OpRules.grow)
}
export type BaseSpot = { room: string, cf: CFrame, half: Vector3, plan: Vector3, toaster: Vector3 }

-- Maps (docs/OPS.md 6 and 7) ------------------------------------------------------------------------------
-- A hole in a wall. `size` is the clear hole; its thin axis (X or Z) crosses the wall.
export type Opening = { id: string, rooms: { string }, position: Vector3, size: Vector3 }
-- A changing thing. `min`/`max` is the zone it acts in, `push` its direction.
export type RoomEvent = {
	room: string,
	kind: "steam" | "fan" | "door",
	position: Vector3, -- where it comes from (kettle spout, fan hub, front door)
	radius: number,
	min: Vector3,
	max: Vector3,
	push: Vector3,
}
export type View = { room: string, cf: CFrame, fov: number }
-- The light of a map. The house's numbers are the reference (LOOK.md 2.1); what is left out stays as in the house.
export type Mood = {
	clock: number, -- Lighting.ClockTime
	latitude: number, -- GeographicLatitude
	ambient: Color3,
	outdoor: Color3,
	brightness: number,
	exposure: number,
	sky: number, -- EnvironmentDiffuseScale
	specular: number?, -- EnvironmentSpecularScale
	fog: number, -- Atmosphere.Density
	haze: number?,
	fogColor: Color3?,
	bloom: number, -- BloomEffect.Intensity
	contrast: number?,
	saturation: number?,
	tint: Color3,
	sun: Color3?, -- Lighting.ColorShift_Top: a warm dawn, a cold moon
	low: { ambient: Color3, exposure: number }?, -- instead of these two at the Low level
}
-- Named places of an operation: every key a list of points. `models` and `gated` are the two exceptions.
export type OpSpots = { [string]: any }
export type BossPath = { path: { Vector3 }, clear: number } -- a closed loop
export type MapData = {
	Bounds: { min: Vector3, max: Vector3 },
	Rooms: { Room },
	Openings: { Opening },
	Shelves: { Shelf },
	Bases: { BaseSpot }, -- two of them = a map for Battle
	Toys: { Target },
	Smash: { Target },
	Jobs: any?, -- hook, pool, route (Battle only)
	Secrets: { SecretLine },
	Pickups: { PickupSpot },
	Nav: { NavPoint },
	NavIds: { [string]: number },
	Events: { RoomEvent },
	Spectate: { View },
	Track: { Vector3 }?,
	Op: OpSpots,
	Boss: BossPath?,
	Mood: Mood,
	Menu: { View },
	Duct: any?, -- house only
}

return nil
