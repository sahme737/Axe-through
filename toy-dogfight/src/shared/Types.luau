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
	rider: boolean?, -- a real player sits in it: open cockpit, no peg pilot (client/Avatars)
}

export type PieceInfo = { name: string, label: string, parts: { string } }

export type KitView = { planeId: string, pieces: number, total: number, owned: boolean }
export type GoalView = { id: string, text: string, progress: number, target: number, reward: number, claimed: boolean }

export type ProfileView = {
	parts: number, -- the currency
	xp: number,
	level: number,
	owned: { [string]: boolean }, -- planes and cosmetics by id
	kits: { [string]: number }, -- planeId -> pieces built
	equipped: { Plane: string, Paint: string, Decal: string, Trail: string, Burst: string, Propeller: string },
	goals: { GoalView },
	goalsResetAt: number, -- next UTC midnight; weekly goals (ids start "w_") reset at weekResetAt
	weekResetAt: number,
	streak: number,
	dailyReady: boolean,
	settings: { [string]: any },
	stats: { [string]: number },
	tutorialDone: boolean,
	vip: boolean,
	status: string, -- "loading" | "ready" | "temporary" (not being saved right now)
	levelInto: number,
	levelNeed: number,
	stars: number,
	dailyDay: number,
	dailyParts: number,
	firstWinReady: boolean,
	medals: { [string]: boolean },
	squad: any?,
	friends: { string }, -- names of friends in this server
	-- Polish pass (docs/POLISH.md)
	records: { [string]: number }, -- best in one match: score, downs, base, streak, damage
	mastery: { [string]: number }, -- mastery rank 0-5 per plane
	masteryPoints: { [string]: number },
	secrets: { [string]: boolean }, -- stunt lines found
	flying: string, -- the plane at the next launch
	testFlights: { string }, -- planes with a free test flight ready
	loaner: string?, -- today's free plane
	loanerLeft: number, -- matches left in it today
	tomorrow: string?,
	picks: number, -- unspent level choices
	pickOffer: { string }?, -- two cosmetic ids to choose from
}

-- Something shots can hit that is not a plane (docs/MISSIONS.md 11). Numbers: 1-12 planes, 101/102 bases, 110+i Layout.Toys, 140+i Layout.Smash, 201+ job things
export type Target = {
	n: number,
	id: string,
	group: "base" | "toy" | "smash" | "job",
	kind: string,
	room: string,
	position: Vector3,
	to: Vector3?, -- other end of its lane
	half: Vector3?, -- a box instead of a ball
	radius: number,
}
export type BaseSpot = { room: string, cf: CFrame, half: Vector3, plan: Vector3, toaster: Vector3 }

return nil
