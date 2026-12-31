--!strict
-- Every plane in the air: bot flight, checking what players say about theirs, history for fair hits, health, going down, coming back.
--   Planes.list[n]: alive, state (Flight), prev, stats, health, life ...    Planes.at(n, time): where it was, nil if not flying then
--   Planes.refuel(n): its client just filled the boost tank up
--   Planes.spawn(n, cf?): cf = there instead of from a shelf      Planes.away(n): off the map, and it does not come back by itself
--   Planes.hurt(n, by, damage, weapon, pos, shotId?, slow?), Planes.heal(n, amount), Planes.spawn(n), Planes.unprotect(n), Planes.occupantChanged(n)
-- `Hit`.slow = share of its speed the ice took for Combat.Slow.time; nil when it did not take (a roll, or the last ice melted a moment ago).
--   Robots: Flight.freeze here. People freeze themselves from the message, as their client flies the plane; the server only keeps the rests honest.
-- `Hit` with weapon "ram" throws the plane: its client applies Flight.push(state, (position - pos).Unit * ramKnock).
-- Calls out: Match.clock(), Match.phase, Match.downed(n, by, assists, pos), Match.home(team), Bases.underFire(team), Batteries.lost(n, pos),
--   Bots.input(n, dt), Bots.contact(n, contact), Bots.hurt(n, by), Targets.soft(pos), Weapons.lost(n), Slots.leave(player, text),
--   Slots.mates(a, b), Slots.mercy(n), Slots.newcomer(n), Analytics.step(player, "hit")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Flight)
local Flight = require(Shared.Flight)
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)
local Snapshot = require(Shared.Snapshot)
local Twist = require(Shared.Twist)
local Types = require(Shared.Types)

local N = Config.Net
local HISTORY = 72 -- samples; a full second at 60 steps a second and a bit
local ZERO = Vector3.zero
local BOUNCED = 0.4 -- seconds between counted crashes of a player's plane
local ICE_GRACE = 0.4 -- seconds until a person's client must fly slower after ice: the way there and back
local ICE_SLACK = 1.02 -- in place of Net.speedSlack meanwhile, or full speed would pass for a slow plane
local ICE_LEAD = 3 -- studs, in place of Net.positionSlack
local AHEAD = 0.1 -- seconds a player's plane is carried on between updates; more would poke through walls

export type Plane = {
	n: number,
	team: number,
	alive: boolean,
	tookOff: number, -- when this pilot's first flight of the match began, 0 = not yet
	health: number,
	stats: Types.PlaneStats,
	state: Flight.State,
	prev: Vector3, -- position one step ago
	life: number, -- goes up with every launch
	spawnedAt: number,
	shelf: Vector3?, -- it took off from here
	launched: CFrame?,
	parked: boolean, -- standing on its shelf while its pilot is in the hangar, warmup only
	protectedUntil: number,
	respawnAt: number?,
	fell: Vector3?, -- where it went down
	firedAt: number,
	-- who hurt it: slot -> damage and last time
	damage: { [number]: { amount: number, at: number, log: { { at: number, amount: number } } } }, -- log: single hits, for `Down`.dealt
	lastBy: number,
	lastHit: number,
	ramAt: number,
	-- people only: the last accepted update
	base: Vector3,
	baseAt: number, -- when it was accepted
	heardAt: number, -- newest packet of any kind
	stamp: number, -- the client's own time on it
	lag: number, -- usual difference between our time and the stamp
	tokens: number, -- studs it may still move
	reserve: number, -- studs of boost above cruise it may still use
	heard: boolean, -- since launch
	lean: number,
	strikes: number,
	strikeAt: number,
	graceUntil: number,
	activeAt: number,
	warned: boolean, -- told that the seat is about to go
	crashAt: number,
	rolledAt: number,
	iced: number, -- share of the speed it took
	icedAt: number, -- people: last ice that took
	braking: boolean, -- its air brake is out, for the others to see
	brakedAt: number,
	gotAt: number, -- people: last time they shot somebody down, or took off
	marked: boolean, -- robots: a person shot it below BotRules.glueBelow, no more healing in this life
	foughtAt: number, -- last damage dealt to or taken from another plane
	behind: { [number]: number }, -- people only: enemy slot -> when it last sat behind this plane
	-- ring of past positions
	times: { number },
	places: { Vector3 },
	head: number,
	count: number,
}

local Planes = {}
Planes.list = {} :: { Plane }
Planes.escaped = 0 -- times the safety net caught a plane outside the house
Planes.rejected = 0 -- movement updates refused, for tests and analytics

local ctx: { [string]: any } = {}
local random = Random.new()
local now = 0
local sendAt = 0
local checkAt = 0
local shelfUsed: { [number]: number } = {}
local correct: RemoteEvent

local function slotOf(n: number): any
	return ctx.Slots.list[n]
end

function Planes.look(n: number): Vector3
	return Flight.look(Planes.list[n].state)
end

function Planes.velocity(n: number): Vector3
	local s = Planes.list[n].state
	return Flight.look(s) * s.speed
end

function Planes.protected(n: number): boolean
	return Planes.list[n].protectedUntil > now
end

-- Past positions -------------------------------------------------------------------------------------------------------

local function remember(p: Plane)
	p.head = p.head % HISTORY + 1
	p.times[p.head] = now
	p.places[p.head] = p.state.position
	p.count = math.min(p.count + 1, HISTORY)
end

function Planes.at(n: number, time: number): Vector3?
	local p = Planes.list[n]
	if not p.alive or p.count == 0 then
		return nil
	end
	local i = p.head
	if time >= p.times[i] then
		return p.places[i]
	end
	for _ = 2, p.count do
		local before = (i - 2) % HISTORY + 1
		local t = p.times[before]
		if time >= t then
			local a, b = p.places[before], p.places[i]
			return a + (b - a) * ((time - t) / math.max(p.times[i] - t, 1e-6))
		end
		i = before
	end
	return nil -- before it launched
end

-- Launching ------------------------------------------------------------------------------------------------------------

local function sendCorrect(p: Plane)
	local player = slotOf(p.n).player
	p.graceUntil = now + 1.2
	p.strikes = 0
	if player then
		correct:FireClient(player, CFrame.new(p.state.position) * CFrame.fromEulerAnglesYXZ(p.state.pitch, p.state.yaw, 0), p.state.speed)
	end
end

-- Where a friend or squad mate took off a moment ago: launch next to them
local function besideMate(n: number): Vector3?
	if ctx.Slots.isBot(n) then
		return nil
	end
	local best: Plane? = nil
	for _, q in Planes.list do
		if q.n ~= n and q.alive and q.shelf and now - q.spawnedAt <= MatchConfig.Respawn.wingTime and (not best or q.spawnedAt > best.spawnedAt) and ctx.Slots.mates(n, q.n) then
			best = q
		end
	end
	return if best then best.shelf else nil
end

-- Home at the start and while it is being shot at; otherwise our end of the Hallway, seconds from the fight
local function launchFrom(p: Plane): (string, number?)
	local home = ctx.Match.home(p.team)
	if not p.fell or ctx.Bases.underFire(p.team) then
		return home, nil
	end
	return Missions.Launch.front, RoomRules.side(home)
end

-- A newcomer's first launch: the home shelf that looks at something to smash
local function firstShelf(room: string, used: { [number]: number }): number?
	local best, bestScore = nil :: number?, 150
	for i, s in Layout.Shelves do
		if s.room == room and not used[i] then
			for _, thing in Layout.Smash do
				if thing.room == room then
					local d = thing.position - s.cf.Position
					local off = math.deg(math.acos(math.clamp(s.cf.LookVector:Dot(d.Unit), -1, 1)))
					local score = d.Magnitude + 2.5 * off
					if score < bestScore and off < 45 and not Collide.blocked(s.cf.Position, thing.position + Vector3.new(0, thing.radius, 0)) then
						best, bestScore = i, score
					end
				end
			end
		end
	end
	return best
end

-- From one of the shelves, by the rules of Battle
local function shelfFor(p: Plane): CFrame
	local n = p.n
	local room, side = launchFrom(p)
	local enemies = {}
	for _, other in Planes.list do
		if other.alive and other.team ~= p.team then
			table.insert(enemies, other.state.position)
		end
	end
	for i, at in shelfUsed do
		if now - at > 1.5 then
			shelfUsed[i] = nil
		end
	end
	local used = {}
	for i in shelfUsed do
		used[i] = 1
	end
	for i, s in Layout.Shelves do -- somebody in the hangar is still standing there
		for _, q in Planes.list do
			if q.parked and q.n ~= n and q.shelf == s.cf.Position then
				used[i] = 1
			end
		end
	end
	local mate = besideMate(n)
	local shelf = if not mate and not p.fell and ctx.Slots.newcomer(n) and ctx.Match.live() then firstShelf(room, used) else nil
	shelf = shelf or RoomRules.shelf(room, enemies, random:NextNumber(), used, mate, side)
	shelfUsed[shelf] = now
	return Layout.Shelves[shelf].cf
end

function Planes.away(n: number)
	local p, slot = Planes.list[n], slotOf(n)
	p.alive, p.respawnAt, p.fell, p.parked = false, nil, nil, false
	p.tookOff = 0
	p.activeAt = workspace:GetServerTimeNow()
	local set = ctx.Slots.set
	set(slot, "Alive", false)
	set(slot, "Health", 0)
	set(slot, "Protected", false)
	set(slot, "Parked", false)
	set(slot, "RespawnAt", 0)
end

function Planes.spawn(n: number, at: CFrame?)
	local p, slot = Planes.list[n], slotOf(n)
	if slot.player then
		ctx.Slots.refreshLook(slot.player, true) -- a newly equipped plane arrives with the next launch
	end
	local stats = Twist.stats(ctx.Ops.twist(), Config.Planes[slot.attrs.PlaneId] or Config.Planes[Config.DefaultPlane], p.team)
	local cf = at or (if ctx.Match.mode == "Op" then ctx.Ops.launch(n) else shelfFor(p))
	p.shelf, p.launched = cf.Position, cf
	p.stats = stats
	p.state = Flight.new(cf, stats.speed * MatchConfig.Respawn.launchSpeed)
	p.prev = cf.Position
	p.alive = true
	p.life += 1
	p.health = stats.health
	p.spawnedAt = now
	p.respawnAt = nil
	p.fell = nil
	p.damage = {}
	p.lastBy = 0
	p.lean = 0
	p.braking = false
	p.marked = false
	p.count, p.head = 0, 0
	p.base, p.baseAt = cf.Position, now
	p.heard, p.heardAt = false, now
	p.tokens = N.positionSlack
	p.reserve = 1e3
	p.protectedUntil = now + MatchConfig.Respawn.protection
	p.parked = slot.busy and ctx.Match.phase == "Warmup"
	if p.parked then
		p.state.speed = 0
		p.protectedUntil = math.huge
	end
	remember(p)
	local set = ctx.Slots.set
	set(slot, "Parked", p.parked)
	set(slot, "MaxHealth", stats.health)
	set(slot, "Health", stats.health)
	set(slot, "Special", "")
	set(slot, "SpecialAmmo", 0)
	set(slot, "Protected", true)
	set(slot, "RespawnAt", 0)
	set(slot, "Alive", true)
	sendCorrect(p)
	Broadcast.all("Spawn", { slot = n, cf = cf })
	if ctx.Slots.mercy(n) then
		ctx.Weapons.give(n, MatchConfig.Mercy.special)
	end
	if not slot.player then
		ctx.Bots.launched(n)
	end
end

-- The hangar opened or closed. In warmup the plane waits on a shelf meanwhile; play starts with everybody in the air.
function Planes.waitOnShelf(n: number)
	local p = Planes.list[n]
	if ctx.Match.phase == "Warmup" and p.parked ~= ctx.Slots.list[n].busy then
		Planes.spawn(n)
	end
end

function Planes.unprotect(n: number)
	local p = Planes.list[n]
	if p.protectedUntil > 0 and not p.parked then
		p.protectedUntil = 0
		ctx.Slots.set(slotOf(n), "Protected", false)
	end
end

function Planes.occupantChanged(n: number)
	local p = Planes.list[n]
	for _, other in Planes.list do -- the new pilot gets no credit for the old one's hits
		other.damage[n] = nil
		if other.lastBy == n then
			other.lastBy = 0
		end
	end
	p.heard = false
	p.tookOff = 0
	p.heardAt = now
	p.activeAt = now
	p.stamp = -math.huge
	p.strikes = 0
end

-- Health ---------------------------------------------------------------------------------------------------------------

function Planes.heal(n: number, amount: number): boolean
	local p = Planes.list[n]
	if not p.alive or p.health >= p.stats.health or (p.marked and ctx.Slots.isBot(n)) then
		return false
	end
	p.health = math.min(p.stats.health, p.health + amount)
	ctx.Slots.set(slotOf(n), "Health", p.health)
	return true
end

local function down(p: Plane, by: number, weapon: string)
	p.alive = false
	p.health = 0
	p.fell = p.state.position
	local slot = slotOf(p.n)
	local killer = by
	if killer == 0 and p.lastBy ~= 0 and now - p.lastHit <= Combat.Crash.creditTime then
		killer = p.lastBy
	end
	local assists = {}
	for who, d in p.damage do
		if who ~= killer and d.amount >= Combat.Assist.minDamage and now - d.at <= Combat.Assist.window then
			table.insert(assists, who)
		end
	end
	table.sort(assists, function(a, b)
		return p.damage[a].amount > p.damage[b].amount
	end)
	local dealt: number? = nil -- what they took off the plane that got them
	if killer ~= 0 then
		Planes.list[killer].gotAt = now
		local sum, d = 0, Planes.list[killer].damage[p.n]
		for _, hit in if d then d.log else {} do
			sum += if now - hit.at <= Combat.DealtWindow then hit.amount else 0
		end
		dealt = math.round(sum)
	end
	if ctx.Match.mode == "Op" then
		p.respawnAt = ctx.Ops.respawn(p.n)
	else
		p.respawnAt = now + MatchConfig.Respawn.time
	end
	local set = ctx.Slots.set
	set(slot, "Health", 0)
	set(slot, "Alive", false)
	set(slot, "Protected", false)
	set(slot, "RespawnAt", p.respawnAt or 0)
	Broadcast.all("Down", {
		slot = p.n,
		by = killer,
		weapon = weapon,
		pos = p.state.position,
		vel = Flight.velocity(p.state),
		assist = assists[1],
		dealt = dealt,
	})
	ctx.Weapons.lost(p.n)
	ctx.Batteries.lost(p.n, p.state.position)
	ctx.Match.downed(p.n, killer, assists, p.state.position)
end

local function freeze(p: Plane, share: number): boolean
	if ctx.Slots.isBot(p.n) then
		return Flight.freeze(p.state, share)
	end
	local S = Combat.Slow
	if p.rolledAt > p.icedAt and p.icedAt + S.time > p.rolledAt then
		p.icedAt = math.min(p.icedAt, p.rolledAt - S.time) -- the roll shook it off; the rest counts from there
	end
	local since = now - p.icedAt
	if (since > S.time and since < S.time + S.rest) or now - p.rolledAt < Config.Roll.time then
		return false
	end
	p.icedAt, p.iced = now, share
	return true
end

-- by 0 = the house did it. Returns true when the hit counted.
function Planes.hurt(n: number, by: number, amount: number, weapon: string, pos: Vector3, id: number?, slow: number?): boolean
	local p = Planes.list[n]
	if not p.alive or p.protectedUntil > now or amount <= 0 or ctx.Match.calm() then
		return false
	end
	local took = math.min(p.health, amount)
	p.health -= took
	if by ~= 0 then
		local d = p.damage[by]
		if not d then
			d = { amount = 0, at = now, log = {} }
			p.damage[by] = d
		elseif now - d.at > Combat.Assist.window then
			d.amount = 0
		end
		d.amount += amount
		d.at = now
		while d.log[1] and now - d.log[1].at > Combat.DealtWindow do
			table.remove(d.log, 1)
		end
		table.insert(d.log, { at = now, amount = took })
		if ctx.Match.live() then
			ctx.Slots.list[by].tally.damage += took
		end
		p.lastBy = by
		p.lastHit = now
		p.foughtAt = now
		Planes.list[by].foughtAt = now
		local shooter = slotOf(by).player
		if shooter then
			p.marked = p.marked or p.health < p.stats.health * MatchConfig.BotRules.glueBelow
			ctx.Analytics.step(shooter, "hit")
			ctx.Ops.acted(by)
		end
	end
	ctx.Slots.set(slotOf(n), "Health", math.round(p.health * 10) / 10)
	local ice = if slow and p.health > 0.01 and freeze(p, slow) then slow else nil
	Broadcast.all("Hit", { slot = n, by = by, damage = amount, pos = pos, weapon = weapon, id = id, slow = ice })
	if p.health <= 0.01 then
		down(p, by, weapon)
	elseif not slotOf(n).player and weapon ~= "ram" then -- bumping into somebody starts no fight
		ctx.Bots.hurt(n, by)
	end
	return true
end

local function crash(p: Plane, speed: number, pos: Vector3)
	if now - p.crashAt < BOUNCED then
		return
	end
	p.crashAt = now
	Broadcast.all("Bounce", { slot = p.n, pos = pos })
	if ctx.Targets.soft(pos) then
		return -- flying into the family's things is free
	end
	if speed >= Config.Bounce.hardSpeed then
		ctx.Ops.crashed(p.n)
	end
	local C, hard = Combat.Crash, Config.Bounce.hardSpeed
	if speed >= hard then
		local player = slotOf(p.n).player
		if player then
			ctx.Analytics.crash(player)
			if ctx.Profile.level(player) < C.freeLevel then
				return
			end
		end
		local share = math.clamp((speed - hard) / (C.fullSpeed - hard), 0, 1)
		Planes.hurt(p.n, 0, C.hardMin + (C.hardMax - C.hardMin) * share, "crash", pos)
	elseif C.softDamage > 0 then
		Planes.hurt(p.n, 0, C.softDamage, "crash", pos)
	end
end

-- What a player tells us ------------------------------------------------------------------------------------------------

-- A straight line may cut a corner the plane flew round. Accept if either half-way guess is clear.
local function reachable(p: Plane, to: Vector3, yaw: number, pitch: number): boolean
	local from = p.base
	if not Collide.blocked(from, to) then
		return true
	end
	local d = (to - from).Magnitude
	if d < 2 or d > 80 then
		return false
	end
	for _, share in { 0.35, 0.6 } do
		local a = from + Flight.look(p.state) * (d * share)
		if not Collide.blocked(from, a) and not Collide.blocked(a, to) then
			return true
		end
		local b = to - Flight.direction(yaw, pitch) * (d * share)
		if not Collide.blocked(from, b) and not Collide.blocked(b, to) then
			return true
		end
	end
	return false
end

-- The longest run of boost one tank allows, in studs over what the plane may always fly
local function tank(p: Plane): number
	return (p.stats.boostSpeed - p.stats.speed) * p.stats.boostTime * 1.4 + 80
end

-- Its client fills the tank up after an escape (docs/FIGHT.md): allow the boost that follows
function Planes.refuel(n: number)
	local p = Planes.list[n]
	p.reserve = math.max(p.reserve, tank(p))
end

-- An enemy that was behind and is now in front has overshot. Wider than the client's own rule: it saw it a little earlier.
local function overshots(p: Plane)
	local look, at = Flight.look(p.state), p.state.position
	for _, q in Planes.list do
		if q.team ~= p.team then
			local to = q.state.position - at
			local near = q.alive and to.Magnitude <= Combat.Threat.range * 1.3
			if near and look:Dot(to) < 0 then
				p.behind[q.n] = now
			elseif p.behind[q.n] then
				if near and now - p.behind[q.n] <= Config.AirBrake.overshoot + 0.5 then
					Planes.refuel(p.n)
				end
				p.behind[q.n] = nil
			end
		end
	end
end

local function strike(p: Plane)
	Planes.rejected += 1
	if now < p.graceUntil then
		return -- still on its way back from the last correction
	end
	if now - p.strikeAt > N.strikeWindow then
		p.strikes = 0
		p.strikeAt = now
	end
	p.strikes += 1
	if p.strikes >= N.strikes then
		p.state.position = p.base
		p.baseAt = now
		p.tokens = N.positionSlack
		sendCorrect(p)
	end
end

local function hear(player: Player, data: any)
	local n = ctx.Slots.of(player)
	local own = Snapshot.unpackOwn(data)
	if not n or not own then
		return
	end
	local p = Planes.list[n]
	if not p.alive or p.parked then
		return
	end
	now = workspace:GetServerTimeNow()
	if own.active then
		p.activeAt = now
	end
	if own.time <= p.stamp and p.stamp < now + 1 then
		return -- late or repeated packet
	end
	local gap = math.max(0, now - p.baseAt)
	local stats = p.stats
	local dive = 1 + Config.Handling.diveSpeed
	local fastest = if ctx.Jobs.boostAllowed(n, 2) then stats.boostSpeed else stats.speed * Config.Handling.fast -- a carrier's arms are full
	local top = fastest * dive * N.speedSlack
	local cold, slack = now - p.icedAt, N.positionSlack
	if cold > ICE_GRACE and cold < Combat.Slow.time and p.rolledAt < p.icedAt then -- their client has heard of it by now
		local H = Config.Handling
		local most = if own.boosting then fastest else math.min(fastest, stats.speed * H.fast)
		local down = 1 + H.diveSpeed * math.clamp((p.base.Y - own.position.Y) / math.max((own.position - p.base).Magnitude, 1), 0, 1)
		top = math.min(top, most * down * ICE_SLACK * (1 - p.iced * (1 - math.exp(-H.speedResponse * (cold - ICE_GRACE)))))
		slack = ICE_LEAD
	end
	local tokens = math.min(p.tokens + top * gap, slack + top * math.clamp(gap, 0.12, 1.5))
	local moved = (own.position - p.base).Magnitude
	-- boost can not last for ever: the long run allows cruise plus what one tank refills
	local over = math.max(0, stats.boostSpeed - stats.speed * Config.Handling.fast) -- what boost adds to a full lever
	local duty = stats.boostTime / (stats.boostTime + stats.boostRefill)
	local reserve = math.min(p.reserve + (stats.speed * Config.Handling.fast * dive * 1.1 + over * duty * 1.2) * gap, tank(p))
	local box = Layout.Bounds
	local at = own.position
	local inside = at.X > box.min.X and at.X < box.max.X and at.Y > box.min.Y and at.Y < box.max.Y and at.Z > box.min.Z and at.Z < box.max.Z
	if moved > tokens or moved > reserve or not inside or not reachable(p, at, own.yaw, own.pitch) then
		strike(p)
		return
	end
	local s = p.state
	local beforeStamp = p.stamp
	local first = not p.heard

	-- did the last heading run it into something? Their own report counts too, whichever is worse.
	local bump, where = own.crash, at
	local dt = own.time - beforeStamp
	if not first and dt > 0 and dt <= 0.08 and s.rollTime <= 0 and moved > 0 then
		local velocity = Flight.look(s) * s.speed
		local hit, normal = Collide.cast(p.base, velocity * (dt * 0.9), stats.radius)
		if hit and normal then
			local into = -velocity:Dot(normal)
			if into >= Config.Bounce.hardSpeed * 1.05 and into > bump then
				bump, where = into, hit - normal * stats.radius
			end
		end
	end

	p.tokens = tokens - moved
	p.reserve = reserve - moved
	p.base, p.baseAt = at, now
	p.stamp = own.time
	p.heard = true
	p.heardAt = now
	local lag = now - own.time
	p.lag = if first or math.abs(lag - p.lag) > 0.5 then lag elseif lag < p.lag then lag else p.lag + (lag - p.lag) * 0.02
	s.yaw, s.pitch, p.lean = own.yaw, math.clamp(own.pitch, -1.2, 1.2), own.lean
	s.speed = math.min(own.speed, fastest * dive * 1.1)
	s.boosting = own.boosting and ctx.Jobs.boostAllowed(n)
	-- one press lasts `time`, then it cools down, whatever the client says
	local air = Config.AirBrake
	if own.braking == true and not s.boosting and now - p.brakedAt >= air.cooldown * 0.9 then
		p.brakedAt = now
	end
	p.braking = own.braking == true and not s.boosting and now - p.brakedAt <= air.time + 0.3
	if own.rolling and now - p.rolledAt >= Config.Roll.cooldown * 0.9 then
		p.rolledAt = now
	end
	if bump > 0 then
		crash(p, math.min(bump, 200), where)
	end
end

-- Every step -----------------------------------------------------------------------------------------------------------

local NO_INPUT: Types.FlightInput = { steer = Vector2.zero, boost = false, roll = 0, brake = false }

local function stepPerson(p: Plane, dt: number)
	local s = p.state
	s.rollTime = math.max(0, p.rolledAt + Config.Roll.time - now)
	local silent = now - p.heardAt
	if not p.heard or silent > N.staleAfter then
		p.braking = false
		Flight.step(s, NO_INPUT, p.stats, dt, Collide.cast) -- fly it on until we hear from them
		p.lean = s.bank
	else
		local ahead = math.clamp(now - p.stamp - p.lag, 0, AHEAD)
		local on = Flight.look(s) * (s.speed * ahead)
		s.position = Collide.cast(p.base, on, p.stats.radius * 0.9) or p.base + on -- they are turning away from that wall
	end
	local player = slotOf(p.n).player
	if ctx.Match.phase == "Warmup" or ctx.Match.phase == "Results" then
		p.activeAt = now -- between matches anyone may be in the hangar: the seat stays theirs
		p.heardAt = math.max(p.heardAt, now - N.staleAfter - dt)
	elseif silent > N.staleBot and ctx.Match.mode == "Battle" then
		ctx.Slots.leave(player, "Lost contact with your plane, so a robot took over.")
	else -- alone in a mission, leaving ends it: a locked phone or a long look at something else gets time
		local S = MatchConfig.Seating
		local idle = now - p.activeAt
		local least = if ctx.Match.mode == "Op" and ctx.Ops.watching(p.n) then S.filmTime else S.idleTime
		if idle > least then
			ctx.Slots.leave(player, "Your seat was kept free. Tap PLAY when ready")
		elseif idle > least - (S.idleTime - S.idleWarn) then
			if not p.warned then
				p.warned = true
				Broadcast.to(player, "Notice", { text = "Still there? Move your plane to stay in" })
			end
		else
			p.warned = false
		end
	end
end

local function rams()
	local C = Combat.Crash
	for i = 1, #Planes.list do
		local a = Planes.list[i]
		if not a.alive or now - a.ramAt < C.ramCooldown or a.protectedUntil > now then
			continue
		end
		for j = i + 1, #Planes.list, 2 do -- the other parity is the other team
			local b = Planes.list[j]
			if b.alive and now - b.ramAt >= C.ramCooldown and b.protectedUntil <= now then
				local apart = a.state.position - b.state.position
				if apart.Magnitude < a.stats.radius + b.stats.radius then
					a.ramAt, b.ramAt = now, now
					local way = if apart.Magnitude > 0.1 then apart.Unit else Vector3.yAxis
					local mid = b.state.position + apart / 2
					Flight.push(a.state, way * C.ramKnock)
					Flight.push(b.state, -way * C.ramKnock)
					Planes.hurt(a.n, b.n, C.ramDamage, "ram", mid)
					Planes.hurt(b.n, a.n, C.ramDamage, "ram", mid)
					break
				end
			end
		end
	end
end

function Planes.step(dt: number, time: number)
	now = time
	local checking = now >= checkAt
	if checking then
		checkAt = now + 0.1
	end
	local box = Layout.Bounds
	for _, p in Planes.list do
		if not p.alive then
			if p.respawnAt and now >= p.respawnAt then
				Planes.spawn(p.n)
			end
			continue
		end
		local s = p.state
		p.prev = s.position
		if p.parked then
			p.activeAt, p.heardAt = now, now
			remember(p)
			continue
		end
		if p.tookOff == 0 and ctx.Match.live() then
			p.tookOff = now
			p.gotAt = now
		end
		if slotOf(p.n).player then
			stepPerson(p, dt)
			if checking then
				overshots(p)
			end
		else
			local rolling = s.rollTime > 0
			local input: Types.FlightInput = ctx.Bots.input(p.n, dt)
			p.braking = input.brake
			local contact = Flight.step(s, input, p.stats, dt, Collide.cast)
			if s.rollTime > 0 and not rolling then
				p.rolledAt = now
			end
			p.lean = Flight.lean(s)
			if contact then
				ctx.Bots.contact(p.n, contact)
				crash(p, contact.speed, contact.position)
			end
			local q = s.position -- safety net: should never happen, and never lasts
			if p.alive and (q.X < box.min.X or q.X > box.max.X or q.Y < box.min.Y or q.Y > box.max.Y or q.Z < box.min.Z or q.Z > box.max.Z) then
				Planes.escaped += 1
				Planes.spawn(p.n, if ctx.Match.mode == "Op" and p.team == 2 then p.launched else nil)
			end
		end
		if p.alive then
			remember(p)
			if p.protectedUntil > 0 and now >= p.protectedUntil then
				Planes.unprotect(p.n)
			end
		end
	end
	rams()
	if now >= sendAt then
		sendAt = math.max(sendAt + 1 / N.broadcastRate, now)
		local poses: { Snapshot.Pose } = {}
		for _, p in Planes.list do
			if p.alive then
				local s = p.state
				table.insert(poses, {
					slot = p.n,
					position = s.position,
					yaw = s.yaw,
					pitch = s.pitch,
					lean = p.lean,
					speed = s.speed,
					boosting = s.boosting,
					rolling = s.rollTime > 0,
					firing = now - p.firedAt < 0.2,
					braking = p.braking,
				})
			end
		end
		Broadcast.snapshot(Snapshot.packAll(now, poses))
	end
end

-- New match: everyone back on a shelf, nothing carried over
function Planes.reset()
	now = workspace:GetServerTimeNow()
	table.clear(shelfUsed)
	for _, p in Planes.list do
		p.alive = false
		p.fell = nil
		p.tookOff = 0
	end
	for _, bots in { false, true } do -- people first, so friends find shelves side by side
		for _, p in Planes.list do
			if ctx.Slots.isBot(p.n) == bots then
				Planes.spawn(p.n)
			end
		end
	end
end

function Planes.init(context: { [string]: any })
	ctx = context
	correct = Net.event("Correct")
	for n = 1, MatchConfig.Seats do
		Planes.list[n] = {
			n = n,
			team = (n + 1) % 2 + 1,
			alive = false,
			tookOff = 0,
			health = 0,
			stats = Config.Planes[Config.DefaultPlane],
			state = Flight.new(CFrame.new(), 0),
			prev = ZERO,
			life = 0,
			spawnedAt = -10,
			shelf = nil,
			parked = false,
			protectedUntil = 0,
			respawnAt = nil,
			fell = nil,
			firedAt = -10,
			damage = {},
			lastBy = 0,
			lastHit = 0,
			ramAt = -10,
			base = ZERO,
			baseAt = 0,
			heardAt = 0,
			stamp = -math.huge,
			lag = 0,
			tokens = 0,
			reserve = 0,
			heard = false,
			lean = 0,
			strikes = 0,
			strikeAt = 0,
			graceUntil = 0,
			activeAt = 0,
			warned = false,
			crashAt = -10,
			rolledAt = -10,
			iced = 0,
			icedAt = -10,
			braking = false,
			brakedAt = -math.huge,
			gotAt = 0,
			marked = false,
			foughtAt = -10,
			behind = {},
			times = table.create(HISTORY, 0),
			places = table.create(HISTORY, ZERO),
			head = 0,
			count = 0,
		}
	end
end

function Planes.start(_: any)
	local allowed = ctx.Slots.limiter(N.sendRate * 1.6, 12)
	Net.unreliable("State").OnServerEvent:Connect(function(player: Player, data: any)
		if allowed(player) then
			hear(player, data)
		end
	end)
end

return Planes
