--!strict
-- Robot pilots. They fly the same planes with the same Flight code and pull the same triggers as people (Weapons.fire / special).
-- Skill is only Config.Match.BotTiers: aim wander, reaction, how hard they turn. Jobs and manners: docs/MISSIONS.md section 9.
--   Bots.input(n, dt) each step -> FlightInput      Bots.contact(n, contact), Bots.hurt(n, by), Bots.threat(n, shot), Bots.launched(n), Bots.reset(n)
-- Calls out: Slots.mercy(n), Slots.newcomer(n), Weapons.fire/special/locked, Targets.list/up/team, Bases.underFire(team), Batteries.drops, Pickups.list, Match.clock/live/home
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Match)
local Flight = require(Shared.Flight)
local Layout = require(Shared.Layout)
local Missions = require(Shared.Config.Missions)
local RoomRules = require(Shared.RoomRules)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

local RULES = Config.BotRules
local ROLES = Missions.Bots
-- Attack runs on things that do not move: open fire inside `far`, break off at `near` (base: from its middle), fly out to `out`, turn round
local RUN = { far = 170, base = 46, toy = 24, out = 95, time = 4.5 }
local rad, min, max, clamp = math.rad, math.min, math.max, math.clamp
local PI, TAU = math.pi, 2 * math.pi

type Brain = {
	n: number,
	input: Types.FlightInput,
	thinkAt: number,
	-- what it wants
	job: string, -- "fight" | "attack" | "guard" | "glue" | "pickup" | "roam"
	role: string, -- given by the team: "fight" | "base" | "toys" | "guard"
	thing: number, -- target it is making runs at, 0 = none
	thingAt: number, -- chosen
	lined: boolean, -- flying straight at it: may shoot
	outUntil: number, -- breaking away from it until then
	out: Vector3,
	ram: number, -- a smashable it is about to fly through
	ramUntil: number,
	ramSeen: number, -- the last one it thought about
	goal: Vector3, -- where it is flying to
	direct: boolean, -- the goal is in sight
	fits: boolean, -- the plane could fly straight to its target
	tight: boolean, -- must be hit exactly (a ring, a pickup)
	path: { number },
	step: number,
	goalNode: number,
	-- fighting
	target: number, -- 0 = none
	targetLife: number,
	targetAt: number, -- chosen
	seenAt: number,
	reactAt: number, -- may not shoot before
	aimX: number, -- degrees off the lead point
	aimY: number,
	driftX: number,
	driftY: number,
	driftAt: number,
	firing: boolean,
	burstEnd: number,
	-- dodging
	shot: any,
	rollAt: number, -- 0 = will not
	hurtBy: number,
	hurtAt: number,
	jinkAt: number,
	jink: number,
	-- flying
	lookAt: number, -- next look ahead
	avoid: Vector3?,
	avoidEnd: number,
	lastYaw: number,
	lastPitch: number,
	rateX: number, -- how fast the aim point moves, in shares of full turn
	rateY: number,
	squeeze: boolean, -- the wall is close: brake while turning away
	wall: Vector3, -- normal of the last thing it bumped
	extend: number, -- until this time fly straight on: the goal is inside the turning circle
	boostEnd: number,
	bold: boolean, -- takes shortcuts
	-- stuck check
	markAt: number,
	mark: Vector3,
	bumps: number,
	jams: number, -- stuck checks failed in a row
}

local Bots = {}
Bots.brains = {} :: { Brain }
Bots.freed = 0 -- times the stuck check had to act

local ctx: { [string]: any } = {}
local random = Random.new()
local now = 0
local teamAt = 0

-- The nav graph, solved once: next[a][b] = first node on the way ------------------------------------------------------------

local NAV = Layout.Nav
local COUNT = #NAV
type Table = { next: { { number } }, cost: { { number } } }

local function solve(tightCost: number): Table
	local nexts: { { number } }, costs: { { number } } = {}, {}
	for goal = 1, COUNT do
		local cost: { number }, nextOf: { number }, done: { boolean } = {}, {}, {}
		for i = 1, COUNT do
			cost[i], nextOf[i], done[i] = math.huge, 0, false
		end
		cost[goal] = 0
		for _ = 1, COUNT do
			local best, bestCost = 0, math.huge
			for i = 1, COUNT do
				if not done[i] and cost[i] < bestCost then
					best, bestCost = i, cost[i]
				end
			end
			if best == 0 then
				break
			end
			done[best] = true
			local at = NAV[best]
			for _, link in at.links do
				local other = NAV[link]
				local length = (other.position - at.position).Magnitude * (if other.tight or at.tight then tightCost else 1) + 6
				if bestCost + length < cost[link] then
					cost[link], nextOf[link] = bestCost + length, best
				end
			end
		end
		nexts[goal], costs[goal] = nextOf, cost
	end
	return { next = nexts, cost = costs }
end
local CALM, BOLD = solve(3), solve(1.1) -- next[goal][from]

local function clear(a: Vector3, b: Vector3, radius: number): boolean
	return Collide.cast(a, b - a, radius) == nil
end

-- The best graph point to start from or arrive at: near, in sight, and preferably in front
local function nodeNear(p: Vector3, look: Vector3?, radius: number): number
	local best: { number }, score: { number } = {}, {}
	for i, node in NAV do
		local d = node.position - p
		local length = d.Magnitude
		if length < 130 then
			local s = length
			if look and length > 1 then
				s += (1 - look:Dot(d) / length) * 35
			end
			local at = #best + 1
			while at > 1 and score[at - 1] > s do
				at -= 1
			end
			if at <= 6 then
				table.insert(best, at, i)
				table.insert(score, at, s)
				best[7], score[7] = nil, nil
			end
		end
	end
	for _, i in best do
		if clear(p, NAV[i].position, radius) then
			return i
		end
	end
	return best[1] or 1
end

local homeNodes: { [string]: number } = {} -- above each fort, and the middle of the Hallway
local thingNodes: { [number]: number } = {}
local spotNodes: { number } = {}

-- Seeing ---------------------------------------------------------------------------------------------------------------------

local seen: { [number]: { at: number, yes: boolean } } = {}
local function sees(a: number, b: number): boolean
	local key = min(a, b) * 16 + max(a, b)
	local s = seen[key]
	if not s then
		s = { at = -1, yes = false }
		seen[key] = s
	end
	if now - s.at > 0.2 then
		local p, q = ctx.Planes.list[a].state.position, ctx.Planes.list[b].state.position
		s.at = now
		s.yes = (p - q).Magnitude <= RULES.sightRange and not Collide.blocked(p, q)
	end
	return s.yes
end

local planeNode: { { at: number, node: number } } = {}
local function nodeOf(n: number): number
	local c = planeNode[n]
	if not c then
		c = { at = -1, node = 1 }
		planeNode[n] = c
	end
	if now - c.at > 0.7 then
		c.at = now
		c.node = nodeNear(ctx.Planes.list[n].state.position, nil, 1)
	end
	return c.node
end

local function target(n: number): any
	local p = ctx.Planes.list[n]
	return if p and p.alive and p.protectedUntil <= now then p else nil
end

-- Orders for the whole team --------------------------------------------------------------------------------------------------------

local rolesUntil = { 0, 0 }

local function foeBase(team: number): number
	return TargetRules.BASE + 3 - team
end

local function costTo(b: Brain, role: string, team: number): number
	local from = nodeOf(b.n)
	if role == "base" then
		return CALM.cost[homeNodes[ctx.Match.home(3 - team)]][from]
	elseif role == "toys" then
		local best = math.huge
		for _, e in ctx.Targets.list do
			if e.alive and e.team ~= team and e.target.group == "toy" then
				best = min(best, CALM.cost[thingNodes[e.target.n]][from])
			end
		end
		return best
	end
	return 0
end

local function orders(team: number)
	local crew: { Brain } = {}
	for _, b in Bots.brains do
		if ctx.Planes.list[b.n].team == team and ctx.Slots.isBot(b.n) then
			table.insert(crew, b)
		end
	end
	if now >= rolesUntil[team] and ctx.Match.live() and ctx.Match.home(team) ~= "" then
		rolesUntil[team] = now + ROLES.baseTime
		local free = table.clone(crew)
		for _, wanted in ROLES.roles do
			local role = if wanted == "job" then "fight" else wanted -- no jobs yet
			local best, bestCost = 0, math.huge
			for i, b in free do
				local cost = costTo(b, role, team)
				if cost <= bestCost then
					best, bestCost = i, cost
				end
			end
			local b = table.remove(free, best)
			if b then
				b.role = role
			end
		end
	end
	-- somebody goes home while the base is being shot at
	local need = if ctx.Match.live() and ctx.Bases.underFire(team) then ROLES.guards else 0
	for _, b in crew do
		if b.role == "guard" then
			if need > 0 then
				need -= 1
			else
				b.role = "fight"
			end
		end
	end
	for _ = 1, need do
		local best, bestCost = nil :: Brain?, math.huge
		for _, b in crew do
			if b.role == "fight" and ctx.Planes.list[b.n].alive then
				local cost = CALM.cost[homeNodes[ctx.Match.home(team)]][nodeOf(b.n)]
				if cost < bestCost then
					best, bestCost = b, cost
				end
			end
		end
		if best then
			best.role = "guard"
		end
	end
end

-- Choosing whom to fight ----------------------------------------------------------------------------------------------------------------

local function chasers(victim: number, except: number): number
	local count = 0
	for _, b in Bots.brains do
		if b.n ~= except and b.target == victim and b.job == "fight" and ctx.Planes.list[b.n].alive then
			count += 1
		end
	end
	return count
end

local function attackers(victim: number): number -- how many bots may go for them at once
	if ctx.Slots.isBot(victim) then
		return 3
	end
	return if ctx.Slots.newcomer(victim) then Missions.Newcomer.chasers elseif ctx.Slots.mercy(victim) then Config.Mercy.chasers else RULES.attackersPerHuman
end

-- The first seconds are for toys and bases; newcomers are left alone for longer, unless they started it
local function peace(b: Brain, victim: number): boolean
	local clock = ctx.Match.clock()
	if clock < 0 then
		return false
	elseif ctx.Slots.newcomer(victim) then
		return clock < Missions.Newcomer.peace and not (b.hurtBy == victim and now - b.hurtAt < 6)
	end
	return clock < ROLES.peace
end

local function pickTarget(b: Brain, p: any, range: number)
	local current = if b.target > 0 then target(b.target) else nil
	if current and (current.life ~= b.targetLife or peace(b, b.target)) then
		current = nil
	end
	if current and sees(b.n, b.target) then
		b.seenAt = now
	end
	if current and now - b.targetAt < RULES.keepTarget and now - b.seenAt < 2 then
		return
	end
	local look = Flight.look(p.state)
	local best, bestScore = 0, math.huge
	for _, q in ctx.Planes.list do
		if q.team ~= p.team and target(q.n) and not peace(b, q.n) then
			local d = q.state.position - p.state.position
			local length = d.Magnitude
			if length <= range and sees(b.n, q.n) then
				local score = length * (1 + 0.6 * (1 - look:Dot(d) / max(length, 1)))
				if q.n == b.hurtBy and now - b.hurtAt < 3 then
					score *= 0.5
				end
				if q.health < q.stats.health * 0.4 then
					score *= 0.75
				end
				if chasers(q.n, b.n) >= attackers(q.n) then
					score += 1e4
				end
				if score < bestScore then
					best, bestScore = q.n, score
				end
			end
		end
	end
	if bestScore >= 1e4 then
		best = 0
	end
	if best ~= b.target then
		b.target = best
		if best > 0 then
			b.targetLife = ctx.Planes.list[best].life
			b.reactAt = now + ctx.Slots.list[b.n].tier.reaction * (0.8 + random:NextNumber() * 0.4)
			b.firing = false
			b.burstEnd = 0
		end
	end
	b.targetAt = now
	b.seenAt = now
end

-- Routes ------------------------------------------------------------------------------------------------------------------------------------

local function flyTo(b: Brain, p: any, to: Vector3, goalNode: number, tight: boolean)
	local at = p.state.position
	b.tight = tight
	if (to - at).Magnitude < 240 and clear(at, to, p.stats.radius * 0.9) then
		b.direct = true
		b.goal = to
		b.goalNode = 0
		return
	end
	b.direct = false
	local routes = if b.bold then BOLD else CALM
	local look = Flight.look(p.state)
	local current = b.path[b.step]
	if b.goalNode ~= goalNode or not current then
		local start = nodeNear(at, look, p.stats.radius * 0.9)
		b.path = { start }
		b.step = 1
		b.goalNode = goalNode
		local i = start
		for _ = 1, 40 do
			if i == goalNode or i == 0 then
				break
			end
			i = routes.next[goalNode][i]
			if i ~= 0 then
				table.insert(b.path, i)
			end
		end
	end
	-- skip ahead to the furthest point of the route in sight
	for ahead = min(#b.path, b.step + 2), b.step + 1, -1 do
		if clear(at, NAV[b.path[ahead]].position, p.stats.radius * 0.95) then
			b.step = ahead
			break
		end
	end
	local node = NAV[b.path[b.step]]
	if b.step >= #b.path and (node.position - at).Magnitude < 20 then
		b.goalNode = -1 -- arrived without seeing the goal: look for another way next time
	end
	b.goal = node.position
	b.tight = node.tight
end

-- Attack runs: line up from a distance, shoot, break off before the wall, come back
local function flyRun(b: Brain, p: any, n: number)
	local target = TargetRules.byNumber[n]
	local at, look = p.state.position, Flight.look(p.state)
	local centre = TargetRules.aim(target, now)
	b.job = "attack"
	b.lined = false
	if now < b.outUntil then
		if (b.out - at).Magnitude > 24 then
			flyTo(b, p, b.out, nodeNear(b.out, nil, 2), false)
			return
		end
		b.outUntil = 0
	end
	local d = centre - at
	local length = d.Magnitude
	local near = if target.group == "base" then RUN.base else RUN.toy
	local off = Ballistics.angle(look, d)
	if length < near or (length < near * 2 and off > 60) then
		-- out past it, to whichever side is open
		local yaw = Flight.angles(look)
		local best, bestSpace = at + look * 40, 0
		for i = 0, 5 do
			local side = (if (i + b.n) % 2 == 0 then 1 else -1) * (0.5 + 0.45 * (i // 2))
			local dir = Flight.direction(yaw + side, 0.32)
			local wall = Collide.cast(at, dir * RUN.out, p.stats.radius + 1)
			local space = if wall then (wall - at).Magnitude - 12 else RUN.out
			if space > bestSpace then
				best, bestSpace = at + dir * space, space
			end
			if not wall then
				break
			end
		end
		b.out, b.outUntil = best, now + RUN.time
		flyTo(b, p, b.out, nodeNear(b.out, nil, 2), false)
		return
	end
	if length < RUN.far and TargetRules.sees(target, at, now) then
		b.direct, b.goal, b.goalNode, b.tight, b.lined = true, centre, 0, false, true
		return
	end
	local over = centre + Vector3.new(0, if target.group == "base" then 30 else 16, 0)
	flyTo(b, p, over, if target.group == "base" then homeNodes[target.room] else thingNodes[n], false)
end

local function pickThing(b: Brain, p: any)
	if b.thing > 0 and not ctx.Targets.up(b.thing) then
		b.thing = 0
	end
	if b.role == "base" then
		b.thing = foeBase(p.team)
		return
	end
	if b.thing > 0 and now - b.thingAt < ROLES.baseTime then
		return
	end
	local best, bestCost = 0, math.huge
	for _, e in ctx.Targets.list do
		if e.alive and e.team ~= p.team and e.target.group ~= "base" then
			local cost = CALM.cost[thingNodes[e.target.n]][nodeOf(b.n)] + (if e.target.group == "smash" then 160 else 0) + (e.target.n * 17 + b.n * 31) % 60
			if cost < bestCost then
				best, bestCost = e.target.n, cost
			end
		end
	end
	b.thing, b.thingAt = best, now
end

-- One smashable in five on the way gets flown through
local function flyThrough(b: Brain, p: any, look: Vector3): boolean
	local at = p.state.position
	if b.ram > 0 then
		if now < b.ramUntil and ctx.Targets.up(b.ram) then
			b.direct, b.goalNode, b.tight = true, 0, true
			b.goal = TargetRules.byNumber[b.ram].position + Vector3.new(0, 4, 0)
			return true
		end
		b.ram = 0
	end
	for _, e in ctx.Targets.list do
		local target = e.target
		if e.alive and target.group == "smash" and target.n ~= b.ramSeen then
			local to = target.position + Vector3.new(0, 4, 0)
			local d = to - at
			if d.Magnitude < 75 and d.Magnitude > 20 and Ballistics.angle(look, d) < 22 and not Collide.blocked(at, to) then
				b.ramSeen = target.n
				if random:NextNumber() < ROLES.rammable then
					b.ram, b.ramUntil = target.n, now + 2.5
				end
				return false
			end
		end
	end
	return false
end

-- Deciding, four times a second ----------------------------------------------------------------------------------------------------------------

local function nearestSpot(b: Brain, p: any, glue: boolean, range: number, ahead: boolean): number
	local at, look = p.state.position, Flight.look(p.state)
	local best, bestCost = 0, range
	for i, spot in ctx.Pickups.list do
		if spot.ready and (spot.kind == "glue") == glue then
			local d = spot.info.position - at
			local length = d.Magnitude
			if ahead then
				if length < bestCost and length > 1 and look:Dot(d) / length > 0.5 and clear(at, spot.info.position, 2.5) then
					best, bestCost = i, length
				end
			else
				local cost = CALM.cost[spotNodes[i]][nodeOf(b.n)]
				if cost < bestCost then
					best, bestCost = i, cost
				end
			end
		end
	end
	return best
end

local function useSpecial(b: Brain, p: any, tier: Config.BotTier, look: Vector3)
	local attrs = ctx.Slots.list[b.n].attrs
	local id = attrs.Special
	if id == "" or id == "firework" or now < b.reactAt or random:NextNumber() > tier.useSpecial * RULES.think * 3 then
		return
	end
	local muzzle = p.state.position + look * Combat.MuzzleGap
	if id == "tack" then -- someone is on its tail
		for _, q in ctx.Planes.list do
			if q.team ~= p.team and target(q.n) then
				local d = p.state.position - q.state.position
				if d.Magnitude < 90 and Flight.look(q.state):Dot(d.Unit) > 0.85 and look:Dot(d.Unit) > 0.3 then
					ctx.Weapons.special(b.n, muzzle, look, nil, nil)
					return
				end
			end
		end
		return
	end
	if b.lined and b.job == "attack" then
		local d = b.goal - p.state.position
		if (id == "rocket" or id == "marble") and Ballistics.angle(look, d) < 8 and d.Magnitude < (if id == "marble" then 80 else 150) then
			ctx.Weapons.special(b.n, muzzle, look, nil, b.thing)
		end
		return
	end
	local q = if b.target > 0 then target(b.target) else nil
	if not q or not sees(b.n, b.target) or (id == "rocket" and Missions.Newcomer.noMissiles and ctx.Slots.newcomer(b.target)) then
		return
	end
	local to = q.state.position - p.state.position
	local d, angle = to.Magnitude, Ballistics.angle(look, to)
	if id == "rocket" then
		local locked = ctx.Weapons.locked(b.n)
		if locked == b.target and angle < Combat.Lock.cone then
			ctx.Weapons.special(b.n, muzzle, look, nil, locked)
		end
	elseif id == "band" then
		if d < 70 and angle < 9 then
			ctx.Weapons.special(b.n, muzzle, look, nil, nil)
		end
	elseif id == "marble" then
		if d > 25 and d < 85 and angle < 12 then
			ctx.Weapons.special(b.n, muzzle, look, nil, nil)
		end
	end
end

local function think(b: Brain, p: any)
	local slot = ctx.Slots.list[b.n]
	local tier = slot.tier
	local at, look = p.state.position, Flight.look(p.state)
	local special = slot.attrs.Special
	b.tight = false

	-- stuck?
	if now - b.markAt > 1.8 then
		if (at - b.mark).Magnitude < 20 and (b.bumps >= 2 or (at - b.mark).Magnitude < 10) then
			Bots.freed += 1
			b.goalNode, b.path, b.step = -1, {}, 1
			b.target, b.ram, b.outUntil = 0, 0, 0
			-- towards the nearest open flight line, or the widest space there is
			local node = NAV[nodeNear(at, nil, p.stats.radius * 0.9)]
			local out = node.position - at
			if out.Magnitude < 14 then
				out = NAV[node.links[random:NextInteger(1, #node.links)]].position - at
			end
			if not clear(at, at + out, p.stats.radius * 0.9) then
				local widest = -1
				for _ = 1, 10 do
					local dir = Flight.direction(random:NextNumber() * TAU, (random:NextNumber() - 0.5) * 1.6)
					local hit = Collide.cast(at, dir * 90, p.stats.radius * 0.95)
					local space = if hit then (hit - at).Magnitude else 90
					if space > widest then
						out, widest = dir, space
					end
				end
			end
			b.avoid, b.avoidEnd = out.Unit, now + 1.2
			b.jams += 1
			if b.jams >= 2 then -- still there: a firm nudge the right way
				Flight.push(p.state, out.Unit * Combat.Crash.ramKnock)
				p.state.yaw, p.state.pitch = Flight.angles(out.Unit)
				p.state.swing = 0
			end
		else
			b.jams = 0
		end
		b.markAt, b.mark, b.bumps = now, at, 0
	end

	-- on its way to a base it only minds whoever is close or has shot at it
	local sight = if b.role == "fight" then RULES.sightRange elseif b.role == "guard" then 180 elseif now - b.hurtAt < 3 then 80 else 50
	pickTarget(b, p, sight)
	useSpecial(b, p, tier, look)
	local enemy = if b.target > 0 then target(b.target) else nil
	b.lined = false

	-- 3 low health: glue
	if p.health < p.stats.health * RULES.glueBelow and special ~= "firework" then
		local i = nearestSpot(b, p, true, 260, false)
		if i > 0 then
			b.job = "glue"
			flyTo(b, p, ctx.Pickups.list[i].info.position, spotNodes[i], true)
			return
		end
	end
	-- 4 batteries hanging about
	if now >= b.outUntil and not (enemy and (enemy.state.position - at).Magnitude < 60) then
		for _, d in ctx.Batteries.drops do
			local way = d.pos - at
			if way.Magnitude < 90 and Ballistics.angle(look, way) < 50 and clear(at, d.pos, p.stats.radius * 0.9) then
				b.job, b.direct, b.goalNode, b.tight, b.goal = "pickup", true, 0, false, d.pos
				return
			end
		end
	end
	-- something useful right in front
	if special ~= "firework" and now >= b.outUntil then
		local i = 0
		if special == "" then
			i = nearestSpot(b, p, false, 85, true)
		end
		if i == 0 and p.health < p.stats.health * 0.6 then
			i = nearestSpot(b, p, true, 70, true)
		end
		if i > 0 and not (enemy and (enemy.state.position - at).Magnitude < 70) then
			b.job = "pickup"
			flyTo(b, p, ctx.Pickups.list[i].info.position, spotNodes[i], true)
			return
		end
	end
	if not enemy and flyThrough(b, p, look) then
		b.job = "pickup"
		return
	end
	-- 5 its base is under fire: go and see who does it
	if b.role == "guard" and not enemy then
		b.job = "guard"
		local home = homeNodes[ctx.Match.home(p.team)]
		flyTo(b, p, NAV[home].position, home, false)
		return
	end
	-- 6 bases and toys. Nobody to fight in the first seconds: everybody does this
	if not enemy and ctx.Match.live() and (b.role == "base" or b.role == "toys" or ctx.Match.clock() < ROLES.peace) then
		pickThing(b, p)
		if b.thing > 0 then
			flyRun(b, p, b.thing)
			return
		end
	end
	-- 7 fight
	if enemy then
		b.job = "fight"
		b.fits = sees(b.n, b.target) and clear(at, enemy.state.position, p.stats.radius * 0.9)
		if b.fits then
			b.direct, b.goalNode = true, 0
			b.goal = enemy.state.position -- the aim point is worked out every step
		else
			flyTo(b, p, enemy.state.position, nodeOf(b.target), false)
		end
		return
	end
	-- 8 look for one
	b.job = "roam"
	local best, bestCost = 0, math.huge
	for _, q in ctx.Planes.list do
		if q.team ~= p.team and q.alive then
			local cost = CALM.cost[nodeOf(q.n)][nodeOf(b.n)] + (q.n * 13 + b.n * 29) % 80 -- not all after the same one
			if chasers(q.n, b.n) >= min(attackers(q.n), RULES.attackersPerHuman) then
				cost += 300
			end
			if cost < bestCost then
				best, bestCost = q.n, cost
			end
		end
	end
	if best > 0 then
		flyTo(b, p, ctx.Planes.list[best].state.position, nodeOf(best), false)
	else
		local i = homeNodes[RoomRules.roomAt(at) or "Hallway"]
		flyTo(b, p, NAV[i].position, i, false)
	end
end

-- Hands on the stick, every step ---------------------------------------------------------------------------------------------------------------------

local function wrap(a: number): number
	return (a + PI) % TAU - PI
end

local function shoot(b: Brain, p: any, tier: Config.BotTier, look: Vector3, dt: number): Vector3?
	-- the hand never quite follows the eye
	if now >= b.driftAt then
		b.driftAt = now + 0.45 + random:NextNumber() * 0.7
		local a, r = random:NextNumber() * TAU, tier.aimError * math.sqrt(random:NextNumber())
		b.driftX, b.driftY = math.cos(a) * r, math.sin(a) * r
	end
	local ease = min(1, dt * 3)
	b.aimX += (b.driftX - b.aimX) * ease
	b.aimY += (b.driftY - b.aimY) * ease
	local w = Combat.Weapons[Combat.Primary]
	local at = p.state.position
	local lead: Vector3, d: number
	local wide = 0 -- degrees more it may be off: a fort fills the window
	if b.lined then
		lead = b.goal
		d = (lead - at).Magnitude
		wide = math.deg(math.atan(TargetRules.byNumber[b.thing].radius / max(d, 1))) * 0.7
	else
		local q = if b.target > 0 then target(b.target) else nil
		if not q or q.life ~= b.targetLife or not sees(b.n, b.target) then
			return nil
		end
		lead = Ballistics.lead(at, q.state.position, Flight.look(q.state) * q.state.speed, w.speed)
		d = (q.state.position - at).Magnitude
	end
	local yaw, pitch = Flight.angles(lead - at)
	local wish = Flight.direction(yaw + rad(b.aimX), pitch + rad(b.aimY))
	local onTarget = now >= b.reactAt and d < tier.range and Ballistics.angle(look, wish) < tier.fireAngle + wide
	if now >= b.burstEnd and (b.firing or onTarget) then -- squeezes when lined up, then lets go for a moment
		b.firing = not b.firing
		b.burstEnd = now + (if b.firing then tier.burst else tier.pause) * (0.7 + random:NextNumber() * 0.6)
	end
	if b.firing and onTarget and now - p.firedAt >= 1 / w.rate then
		ctx.Weapons.fire(b.n, at + look * Combat.MuzzleGap, Ballistics.turn(look, wish, Combat.AimHelp.robots), nil)
	end
	return wish
end

local function lookAhead(b: Brain, p: any, want: Vector3)
	local s = p.state
	local look = Flight.look(s)
	-- about to fly into an enemy: slip past
	local velocity = look * s.speed
	for _, q in ctx.Planes.list do
		if q.alive and q.team ~= p.team then
			local d = q.state.position - s.position
			if d.Magnitude < 75 then
				local relative = Flight.look(q.state) * q.state.speed - velocity
				local t = -d:Dot(relative) / max(relative:Dot(relative), 1)
				if t > 0 and t < 0.75 then
					local miss = d + relative * t
					if miss.Magnitude < p.stats.radius + q.stats.radius + 4 then
						local away = if miss.Magnitude > 0.5 then -miss.Unit else Vector3.yAxis
						b.avoid, b.avoidEnd = (look + away * 0.8).Unit, now + 0.25
						return
					end
				end
			end
		end
	end
	-- it takes a whole turning circle to miss a wall straight ahead
	local reach = max(s.speed * RULES.avoidAhead, s.speed / rad(p.stats.turn) * 1.5)
	local radius = p.stats.radius + (if b.tight then 0.2 else 1)
	local wall = Collide.cast(s.position, look * reach, radius)
	if not wall then
		return
	end
	b.squeeze = (wall - s.position).Magnitude < reach * 0.55
	local goal = (b.goal - s.position).Magnitude
	if b.tight and Ballistics.angle(look, want) < 12 and goal < reach and not Collide.cast(s.position, want * goal, p.stats.radius * 0.8) then
		return -- threading a tunnel on purpose
	end
	local yaw, pitch = Flight.angles(want)
	local best, bestScore = want, -math.huge
	for i = 0, 10 do
		local dir = want
		if i > 0 then
			local side = if i % 2 == 0 then 1 else -1
			local ring = (i + 1) // 2 -- 1..5
			local up = if ring == 4 then 0.7 elseif ring == 5 then -0.7 else 0
			local turn = if ring <= 3 then ring * 0.6 else 0.5
			dir = Flight.direction(yaw + side * turn, clamp(pitch + up, -1, 1))
		end
		local hit = Collide.cast(s.position, dir * reach, p.stats.radius * 0.95)
		local space = if hit then (hit - s.position).Magnitude / reach else 1
		local score = space * 2 + dir:Dot(want) * 0.7 + dir:Dot(look) * 0.5
		if score > bestScore then
			best, bestScore = dir, score
		end
	end
	if best ~= want then
		b.avoid, b.avoidEnd = best, now + 0.3
	end
end

function Bots.input(n: number, dt: number): Types.FlightInput
	local b, p = Bots.brains[n], ctx.Planes.list[n]
	local tier = ctx.Slots.list[n].tier
	local s = p.state
	local input = b.input
	if now >= b.thinkAt then
		b.thinkAt = now + RULES.think * (0.9 + random:NextNumber() * 0.2)
		think(b, p)
	end
	local look = Flight.look(s)
	local wish = shoot(b, p, tier, look, dt)
	local to = b.goal - s.position
	local fighting = b.job == "fight" and wish ~= nil and b.fits -- it can be seen through gaps no plane fits through: fly round
	local distance = to.Magnitude
	local want = if distance > 1 then to / distance else look
	if fighting then
		local q = ctx.Planes.list[b.target]
		to = q.state.position - s.position
		distance = to.Magnitude
		want = wish :: Vector3
		if distance < 34 and look:Dot(to) > 0 and Flight.look(q.state):Dot(look) < 0.2 then -- about to ram: over the top or past the side
			want = (want + Vector3.new(0, if b.n % 2 == 0 then 0.9 else -0.7, 0)).Unit
		end
	end
	-- somebody is shooting it from behind and it can not answer: jink
	if now - b.hurtAt < 1.4 and not (fighting and look:Dot(want) > 0.8) then
		if now > b.jinkAt then
			b.jinkAt = now + 0.5 + random:NextNumber() * 0.5
			b.jink = (random:NextNumber() - 0.5) * 1.5
		end
		local yaw, pitch = Flight.angles(want)
		want = Flight.direction(yaw + b.jink * tier.turn, pitch + b.jink * 0.3)
	end
	if now >= b.lookAt and now >= b.avoidEnd then
		b.lookAt = now + 0.1
		lookAhead(b, p, want)
	end
	local avoiding = b.avoid ~= nil and now < b.avoidEnd
	if avoiding then
		want = b.avoid :: Vector3
	end

	local yaw, pitch = Flight.angles(want)
	local turn = wrap(yaw - s.yaw)
	local angle = Ballistics.angle(look, want)
	local radius = s.speed / rad(p.stats.turn * tier.turn)
	local brake = false
	if not avoiding and not fighting and distance < radius * 2 and angle > 45 then
		-- the goal is inside the turning circle: slow down, or fly on and come back
		brake = true
		if angle > 70 and distance < radius * 1.1 then
			b.extend = now + 0.5
		end
	end
	local effort = if avoiding then 1 else tier.turn -- anyone pulls hard in front of a wall
	-- a good pilot leads the turn instead of trailing it: add how fast the aim point itself is moving
	local ease = min(1, dt * 8)
	if fighting and not avoiding and dt > 0 then
		b.rateX += (clamp(wrap(yaw - b.lastYaw) / dt / rad(p.stats.turn), -1, 1) - b.rateX) * ease
		b.rateY += (clamp((pitch - b.lastPitch) / dt / rad(p.stats.pitch), -1, 1) - b.rateY) * ease
	else
		b.rateX, b.rateY = 0, 0
	end
	b.lastYaw, b.lastPitch = yaw, pitch
	local x = clamp(-turn * 3.2 - b.rateX * 0.8, -1, 1) * effort
	local y = clamp((clamp(pitch, -1, 1) - s.pitch) * 3.5 + b.rateY * 0.8, -1, 1) * effort
	if now < b.extend and not avoiding then
		x *= 0.15
	end
	if fighting and distance < 45 and angle < 50 then
		brake = true -- stay behind it
	end
	if avoiding and (angle > 40 or b.squeeze and angle > 15) then
		brake = true
	end
	input.steer = Vector2.new(x, y)

	-- boost: long clear ways, and getting out of trouble
	if now > b.boostEnd and s.boost > 0.5 and angle < 18 and not avoiding then
		local far = distance > (if fighting then 110 else 140)
		local scared = now - b.hurtAt < 0.6
		if (far or scared) and random:NextNumber() < tier.boost * dt * 1.6 then
			b.boostEnd = now + 0.5 + random:NextNumber() * 1.2
		end
	end
	input.boost = now < b.boostEnd and not brake and angle < 50
	input.brake = brake and not input.boost

	-- a rocket on its tail
	input.roll = 0
	if b.shot then
		if b.shot.age == math.huge or b.shot.target ~= n then
			b.shot = nil
		elseif b.rollAt > 0 and now >= b.rollAt and (b.shot.position - s.position).Magnitude < 62 then
			input.roll = if random:NextNumber() < 0.5 then -1 else 1
			b.rollAt = 0
		end
	end
	return input
end

-- What happens to it --------------------------------------------------------------------------------------------------------------------------------------

function Bots.contact(n: number, contact: Types.Contact)
	local b, s = Bots.brains[n], ctx.Planes.list[n].state
	b.bumps += 1
	b.ram = 0
	if not b.direct then
		b.goalNode = -1 -- find the way again from here
	end
	-- leave the wall, roughly towards where it was going; in a corner both walls count
	local normal = contact.normal
	if now < b.avoidEnd and b.wall:Dot(normal) < 0.7 then
		normal = (normal + b.wall).Unit
	end
	local want = b.goal - s.position
	want = if want.Magnitude > 1 then want.Unit else Flight.look(s)
	local along = want - normal * want:Dot(normal)
	b.avoid = (normal + (if along.Magnitude > 0.1 then along.Unit * 0.8 else Vector3.zero)).Unit
	b.avoidEnd = now + 0.55
	b.wall = normal
end

function Bots.hurt(n: number, by: number)
	if by == 0 then
		return
	end
	local b = Bots.brains[n]
	b.hurtBy, b.hurtAt = by, now
	if b.role == "fight" and b.target ~= by and random:NextNumber() < 0.25 then
		b.targetAt = 0 -- maybe turn on the attacker
	end
end

function Bots.threat(n: number, shot: any)
	local b = Bots.brains[n]
	local tier = ctx.Slots.list[n].tier
	b.shot = shot
	b.rollAt = if random:NextNumber() < tier.rollChance then now + tier.reaction else 0
end

function Bots.launched(n: number)
	local b, p = Bots.brains[n], ctx.Planes.list[n]
	Bots.reset(n)
	b.mark, b.markAt = p.state.position, now
	b.goal = p.state.position + Flight.look(p.state) * 80
	b.direct = true
	b.thinkAt = now + 0.35 + random:NextNumber() * 0.3 -- clear of the shelf first
end

function Bots.reset(n: number)
	local b = Bots.brains[n]
	b.job = "roam"
	b.thing, b.thingAt, b.lined, b.outUntil, b.ram, b.ramSeen = 0, 0, false, 0, 0, 0
	b.path, b.step, b.goalNode = {}, 1, -1
	b.target, b.targetAt, b.shot, b.rollAt = 0, 0, nil, 0
	b.hurtBy, b.hurtAt, b.avoid, b.extend, b.boostEnd = 0, -10, nil, 0, 0
	b.bumps, b.jams = 0, 0
	b.thinkAt = now + random:NextNumber() * RULES.think
	b.bold = random:NextNumber() < ctx.Slots.list[n].tier.turn - 0.6
end

function Bots.step(_dt: number, time: number)
	now = time
	if now >= teamAt then
		teamAt = now + 0.5
		orders(1)
		orders(2)
	end
end

function Bots.init(context: { [string]: any })
	ctx = context
	for n = 1, Config.Seats do
		Bots.brains[n] = {
			n = n,
			input = { steer = Vector2.zero, boost = false, roll = 0, brake = false },
			thinkAt = 0,
			job = "roam",
			role = "fight",
			thing = 0,
			thingAt = 0,
			lined = false,
			outUntil = 0,
			out = Vector3.zero,
			ram = 0,
			ramUntil = 0,
			ramSeen = 0,
			goal = Vector3.zero,
			direct = true,
			fits = false,
			tight = false,
			path = {},
			step = 1,
			goalNode = -1,
			target = 0,
			targetLife = 0,
			targetAt = 0,
			seenAt = 0,
			reactAt = 0,
			aimX = 0,
			aimY = 0,
			driftX = 0,
			driftY = 0,
			driftAt = 0,
			firing = false,
			burstEnd = 0,
			shot = nil,
			rollAt = 0,
			hurtBy = 0,
			hurtAt = -10,
			jinkAt = 0,
			jink = 0,
			lookAt = 0,
			avoid = nil,
			avoidEnd = 0,
			wall = Vector3.zero,
			squeeze = false,
			lastYaw = 0,
			lastPitch = 0,
			rateX = 0,
			rateY = 0,
			extend = 0,
			boostEnd = 0,
			bold = false,
			markAt = 0,
			mark = Vector3.zero,
			bumps = 0,
			jams = 0,
		}
	end
	for _, room in Layout.Rooms do
		homeNodes[room.id] = nodeNear((room.min + room.max) / 2, nil, 1.5)
	end
	for _, spot in Layout.Bases do
		homeNodes[spot.room] = nodeNear(spot.plan, nil, 1.5)
	end
	for _, thing in TargetRules.list do
		if thing.group ~= "base" then -- bases move house every match
			local middle = if thing.to then (thing.position + thing.to) / 2 else thing.position
			thingNodes[thing.n] = nodeNear(middle + Vector3.new(0, thing.radius + 5, 0), nil, 1.5)
		end
	end
	for i, spot in Layout.Pickups do
		spotNodes[i] = nodeNear(spot.position, nil, 1.5)
	end
end

return Bots
