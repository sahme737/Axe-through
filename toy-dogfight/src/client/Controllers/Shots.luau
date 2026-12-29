--!strict
-- Everything that is fired. Your own shots leave the muzzle at once and are matched with the server's `Shot` later;
-- everyone else's are flown from the event. Nothing here decides a hit: `ShotEnd` and `Hit` do.
-- Your own hits are shown from here, when the tracer lands on your screen: Hud.hit(slot, damage, total, streak),
-- Effects.hit(data), Audio.hit(streak), a light tap. The rest must not also react to a raw `Hit` with your own slot in `by`.
-- Toys, bases and smashables (target numbers above 12, drawn by Things): a pellet that hits one gets no word from the server,
-- every client ends it with TargetRules.sweep. Your hits on them come as `TargetHit` and are shown the same way:
-- Hud.hit(n, damage, total, streak, pos), Effects.thingHit(n, pos, damage, true), Audio.hit(streak). Corks are `Shot` with slot 0.
-- Projectiles are pooled by weapon and capped by quality. Pellets and bands that hit the house end here, by our own
-- cast: the server sends nothing for those.
--   Shots.homing(slot): studs from that plane to the nearest enemy missile still following it, else nil. A missile loses its target as on
--     the server: a roll that STARTS near enough (Flight.Roll.shake), or too long without sight (Combat.Lock.blind).
-- The missiles of the loadout look and move their own way (client/Missiles.luau). A party bomb bursts into poppers wherever it ends:
--     every client draws the same ones (Ballistics.poppers), the server sends nothing for them. A `Hit` with `slow` freezes the plane.
--   Shots.stats(): counts, for tests.   Shots.clear(): new match
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Flight = require(Shared.Flight)
local Flying = require(Shared.Config.Flight)
local Fx = require(Shared.Config.Effects)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local OpRules = require(Shared.OpRules)
local Paints = require(Shared.Paints)
local Missiles = require(script.Parent.Parent.Missiles)
local PickupModel = require(Shared.PickupModel)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

local CAP: { [string]: number } = { Low = 60, Medium = 110, High = 170 } -- projectiles in the air at once
local FAR = 280 -- studs: pellets fired further away are not drawn
local JOIN = 0.14 -- seconds in which a shot slides from the gun it left onto its true line
local FORGET = 1.5 -- seconds the server has to confirm a shot
local STALE = 1 -- seconds past its life before anything still here is removed
local SCALE: { [string]: number } = { marble = 0.85, firework = 0.9, tack = 1.5 }
local PARK = CFrame.new(0, 4200, 0)
local QUACK = 0.75 -- seconds
local FRESH: { [string]: boolean } = { pudding = true, popper = true } -- built and flown by Missiles, nose -Z
for _, id in Combat.Loadout do
	FRESH[id] = true
end
local LOOP: { [string]: number } = { rocket = 1, duck = 0.8, swarm = 1, lolly = 1.25, pickle = 0.6 } -- pitch of the flying noise
local POPPER: Types.WeaponDef = {
	id = "popper",
	name = "Popper",
	kind = "bomb",
	damage = 0,
	speed = Combat.Split.speed,
	life = Combat.Split.time,
	radius = 1,
	rate = 1,
	ammo = 0,
	count = 1,
	spread = 0,
	splash = Combat.Split.splash,
	gravity = 0,
	homing = 0,
	arm = 0,
}

type Proj = {
	root: BasePart, -- a lone part, or the anchored PrimaryPart of `model` with the rest welded to it
	model: Model?,
	id: number, -- server id, 0 = not told yet or none
	slot: number,
	team: number,
	own: boolean,
	weapon: Types.WeaponDef,
	straight: boolean,
	pos: Vector3,
	vel: Vector3,
	turn: CFrame,
	age: number,
	stop: number, -- straight shots: age at which it ends
	normal: Vector3?, -- of the wall it ends on
	hit: boolean, -- ends on a plane
	offset: Vector3, -- from its true line to the gun it left
	sim: Ballistics.Shot?,
	target: number?,
	rolled: boolean?, -- was its target rolling a frame ago; nil = not looked yet
	blind: number, -- seconds since it last saw its target
	look: number, -- until it looks again
	things: { Types.Target }?, -- what a straight shot could meet that is not a plane
	gone: boolean,
	key: string, -- names its sound loop
	nth: number, -- of the shots of one press
	quack: number, -- seconds until a duck says something
}
type Held = { data: any, n: number, id: number, at: number } -- a hit of yours whose tracer is still on its way
type Combo = { total: number, streak: number, at: number }
type Press = { weapon: string, origin: Vector3, at: number, shots: { Proj }, serials: { number } }

local Shots = {}

local ctx: { [string]: any } = {}
local match: Instance
local home: Folder
local fireEvent: RemoteEvent
local specialEvent: RemoteEvent
local clock = 0
local now = 0 -- server time, once a frame
local live: { Proj } = {}
local byId: { [number]: Proj } = {}
local pools: { [string]: { Proj } } = {}
local made = 0
local pending: { Press } = {}
local held: { Held } = {}
local combos: { [number]: Combo } = {} -- by target number
local side = 0
local nextFire, lastFire, lastSpecial = 0, -10, -10
local serial: { [Proj]: number } = {} -- goes up each time a pooled projectile is used again
local parts: { BasePart } = {}
local places: { CFrame } = {}
local targets: { Ballistics.Target } = {}
local spareTargets: { Ballistics.Target } = {}
local helps: { [string]: Ballistics.Help } = {}
for kind, degrees in Combat.AimHelp.degrees do
	helps[kind] = { degrees = degrees, strength = Combat.AimHelp.strength[kind] }
end

local function level(): string
	local quality: any = ctx.Quality
	return if quality then quality.level() else "Medium"
end

local function teamOf(slot: number): number
	return (slot + 1) % 2 + 1
end

local function slotAttribute(slot: number, key: string): any
	local slots = match:FindFirstChild("Slots")
	local f = slots and slots:FindFirstChild(tostring(slot))
	return f and f:GetAttribute(key)
end

-- Looks -------------------------------------------------------------------------------------------------------

local function plainPart(size: Vector3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Material = material
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

local function buildRoot(weapon: Types.WeaponDef): BasePart
	if weapon.id == "pellet" then
		return plainPart(Vector3.new(0.42, 0.42, 3.4), Enum.Material.Neon)
	elseif weapon.id == "band" then
		local band = plainPart(Vector3.new(0.3, 0.3, 3), Enum.Material.SmoothPlastic)
		band.Color = Color3.fromRGB(255, 158, 74)
		return band
	elseif weapon.id == "cork" then
		local cork = plainPart(Vector3.new(1.1, 1.1, 1.7), Enum.Material.SmoothPlastic)
		cork.Color = Color3.fromRGB(206, 158, 104)
		return cork
	end
	if FRESH[weapon.id] or OpRules.weapon(weapon.id) then
		return Missiles.build(weapon.id).PrimaryPart :: BasePart
	end
	local model = PickupModel.build(weapon.id, { scale = SCALE[weapon.id] or 0.8, detail = level() ~= "Low" })
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	return model.PrimaryPart :: BasePart
end

-- Models stand nose up; in the air the nose goes first
local LIE = CFrame.Angles(math.rad(-90), 0, 0)
local function facing(weapon: Types.WeaponDef, dir: Vector3): CFrame
	if dir.Magnitude < 1e-3 then
		return CFrame.identity
	end
	local up = if math.abs(dir.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	local cf = CFrame.lookAt(Vector3.zero, dir, up)
	return if weapon.kind == "blast" then cf * LIE else cf
end

-- The pool -------------------------------------------------------------------------------------------------------

local function retire(i: number)
	local p = live[i]
	live[i] = live[#live]
	live[#live] = nil
	p.gone = true
	if byId[p.id] == p then
		byId[p.id] = nil :: any
	end
	p.id = 0
	p.sim = nil
	ctx.Effects.dress(p.root, p.weapon.id, p.team, false)
	local audio: any = ctx.Audio
	if audio and p.weapon.kind == "rocket" then
		audio.stopLoop(p.key)
	end
	p.root.CFrame = PARK
	table.insert(pools[p.weapon.id], p)
end

local function room(weapon: Types.WeaponDef, own: boolean, origin: Vector3, slot: number): boolean
	local camera = workspace.CurrentCamera
	local small = weapon.kind == "gun" or weapon.kind == "spread"
	if small and not own and slot > 0 and camera and (camera.CFrame.Position - origin).Magnitude > FAR then
		return false
	end
	if #live < CAP[level()] then
		return true
	end
	if small and not own and slot > 0 then
		return false
	end
	for i, p in live do -- something that matters: the oldest stranger's pellet makes way
		if p.straight and not p.own then
			retire(i)
			return true
		end
	end
	return #live < CAP.High + 20
end

local function muzzle(slot: number, origin: Vector3): Vector3 -- offset from the true line to a gun
	local cf = ctx.RemotePlanes.pose(slot)
	local model: Model? = ctx.RemotePlanes.model(slot)
	local body = model and model.PrimaryPart
	if not cf or not body then
		return Vector3.zero
	end
	side = 1 - side
	local mark = body:FindFirstChild(if side == 0 then "MuzzleL" else "MuzzleR")
	if not mark or not mark:IsA("Attachment") then
		return Vector3.zero
	end
	local off = cf * mark.CFrame.Position - origin
	return if off.Magnitude < 30 then off else Vector3.zero
end

local function launch(weapon: Types.WeaponDef, slot: number, origin: Vector3, dir: Vector3, own: boolean, offset: Vector3, velocity: Vector3?, side_: number?): Proj?
	if not room(weapon, own, origin, slot) then
		return nil
	end
	local pool = pools[weapon.id]
	if not pool then
		pool = {}
		pools[weapon.id] = pool
	end
	local p = table.remove(pool)
	if not p then
		local root = buildRoot(weapon)
		made += 1
		p = {
			root = root,
			model = if root.Parent and root.Parent:IsA("Model") then root.Parent else nil,
			id = 0,
			slot = slot,
			team = 0,
			own = own,
			weapon = weapon,
			straight = weapon.kind == "gun" or weapon.kind == "spread",
			pos = origin,
			vel = dir,
			turn = CFrame.identity,
			age = 0,
			stop = 0,
			normal = nil,
			hit = false,
			offset = offset,
			sim = nil,
			target = nil,
			rolled = nil,
			blind = 0,
			look = 0,
			things = nil,
			gone = false,
			key = "shot" .. made,
			nth = 1,
			quack = 0,
		}
		local whole: Instance = root.Parent or root
		whole.Parent = home
	end
	local q = p :: Proj
	serial[q] = (serial[q] or 0) + 1
	q.weapon = weapon -- a turret's cork flies further than a toy's
	q.slot, q.team, q.own, q.pos, q.age, q.hit, q.offset, q.gone, q.target = slot, teamOf(slot), own, origin, 0, false, offset, false, nil
	q.team = side_ or q.team
	q.normal, q.things = nil, nil
	q.nth, q.quack = 1, 0
	q.rolled, q.blind, q.look = nil, 0, 0
	q.turn = facing(weapon, dir)
	if q.straight then
		q.vel = dir * weapon.speed
		q.stop = weapon.life
		local at, normal = Collide.cast(origin, dir * (weapon.speed * weapon.life), 0)
		if at then -- the house never moves: one ray settles where it stops
			q.stop, q.normal = (at - origin).Magnitude / weapon.speed, normal
		end
		if slot > 0 then -- what toys and bosses throw is only for planes
			q.things = ctx.Things.near(origin, dir, q.stop * weapon.speed, q.team)
		end
		if weapon.id == "pellet" then
			q.root.Color = (Paints.Team[q.team] or Color3.fromRGB(240, 236, 224)):Lerp(Color3.new(1, 1, 1), 0.35)
		end
	else
		q.sim = Ballistics.new(weapon, origin, dir, velocity)
	end
	q.root.CFrame = q.turn + (origin + offset)
	if weapon.id ~= "pellet" or level() ~= "Low" then
		ctx.Effects.dress(q.root, weapon.id, q.team, true)
	end
	table.insert(live, q)
	return q
end

-- Your trigger ----------------------------------------------------------------------------------------------------------

local function gatherTargets(): { Ballistics.Target }
	table.clear(targets)
	local mine = ctx.Pilot.team()
	for n = 1, MatchConfig.Seats do
		if teamOf(n) ~= mine then
			local cf = ctx.RemotePlanes.pose(n)
			if cf and slotAttribute(n, "Protected") ~= true then
				local t: Ballistics.Target = spareTargets[n]
				if not t then
					t = { position = Vector3.zero, velocity = Vector3.zero, slot = n } :: Ballistics.Target
					spareTargets[n] = t
				end
				t.position, t.velocity = cf.Position, ctx.RemotePlanes.velocity(n)
				table.insert(targets, t)
			end
		end
	end
	return targets
end

Shots.targets = gatherTargets -- enemy planes that can be hit now; one shared table, do not keep it. The rest: Things.targets()

local function predict(weapon: Types.WeaponDef, slot: number, origin: Vector3, dir: Vector3, velocity: Vector3?, target: number?)
	local press: Press = { weapon = weapon.id, origin = origin, at = clock, shots = {}, serials = {} }
	local offset = if weapon.kind == "mine" then Vector3.zero else muzzle(slot, origin)
	for i, way in Ballistics.fan(weapon, dir) do
		local p = launch(weapon, slot, origin, way, true, offset, velocity)
		if p then
			p.target, p.nth = target, i
			press.shots[i], press.serials[i] = p, serial[p]
		end
	end
	table.insert(pending, press)
	ctx.Effects.muzzle(slot, weapon.id, origin + offset, dir)
	if ctx.Audio then
		ctx.Audio.shot(weapon.id)
	end
end

local function flyingFirework(slot: number): Proj?
	for _, p in live do
		if p.weapon.kind == "blast" and p.slot == slot then
			return p
		end
	end
	return nil
end

local function unconfirmed(weapon: string): number
	local n = 0
	for _, press in pending do
		if press.weapon == weapon then
			n += 1
		end
	end
	return n
end

-- Where a shot goes: at the locked enemy if there is one and the nose is near enough, else with the usual help
local LOCKED: Ballistics.Help = { degrees = Combat.LockOn.shotCone, strength = Combat.LockOn.strength }
local only: { Ballistics.Target } = {}
local ORDER = { "op", "job", "toy", "base", "smash" } -- planes come before all of these
local group: { Ballistics.Target } = {}
local function aimed(origin: Vector3, look: Vector3, weapon: Types.WeaponDef): Vector3
	local held = if weapon.kind == "rocket" then ctx.Lock.target() else ctx.Lock.sight()
	if held then
		only[1] = held
		local dir, got = Ballistics.aim(origin, look, only, weapon, LOCKED)
		if got then
			return dir
		end
	end
	local help = helps[ctx.Input.kind()]
	local dir, got = Ballistics.aim(origin, look, gatherTargets(), weapon, help)
	if got then
		return dir
	end
	local things = ctx.Things.targets()
	for _, name in ORDER do
		table.clear(group)
		for _, t in things do
			if t.group == name then
				table.insert(group, t)
			end
		end
		dir, got = Ballistics.aim(origin, look, group, weapon, help)
		if got then
			return dir
		end
	end
	return look
end

-- Does this special follow a lock? All missiles but the party bomb
function Shots.homes(id: any): boolean
	local weapon = if type(id) == "string" then Combat.Weapons[id] else nil
	return weapon ~= nil and weapon.kind == "rocket"
end

local owedTo = 0
local owedAt = -math.huge -- a missile asked for while the locked enemy was too far off the nose
local function trigger()
	local state: Flight.State?, slot: number? = ctx.Pilot.state, ctx.Pilot.slot
	if not state or not slot or ctx.Pilot.over() then
		return
	end
	local input = ctx.Input
	local look = Flight.look(state)
	local origin = state.position + look * Combat.MuzzleGap
	if Collide.blocked(state.position, origin) then
		origin = state.position -- nose in the wallpaper: shoot from inside, as the server does
	end

	local locked = ctx.Lock.slot ~= 0
	local homes = Shots.homes(slotAttribute(slot, "Special"))
	if locked and input.specialWaiting() and homes and not ctx.Lock.clear() then
		input.takeSpecial()
		owedAt, owedTo = clock, ctx.Lock.slot
	end
	if owedTo ~= ctx.Lock.slot or clock - owedAt > Combat.LockOn.missileWait or not homes or input.away() then
		owedTo = 0
	end
	local owed = owedTo ~= 0 and ctx.Lock.clear()
	ctx.Lock.waiting = owedTo ~= 0 and not owed
	local waiting = input.specialWaiting() or owed
	if waiting then
		if flyingFirework(slot) then
			input.takeSpecial()
			specialEvent:FireServer(origin, look, ctx.RemotePlanes.time()) -- the second press bursts it
			waiting = false
		else
			local id, ammo = slotAttribute(slot, "Special"), slotAttribute(slot, "SpecialAmmo")
			local weapon = if type(id) == "string" then Combat.Weapons[id] else nil
			if not weapon or type(ammo) ~= "number" or ammo - unconfirmed(weapon.id) <= 0 then
				waiting = false -- nothing to fire: let the press run out, do not hold up the gun
			elseif clock - lastFire >= Combat.SpecialCooldown and clock - lastSpecial >= 1 / weapon.rate then
				input.takeSpecial()
				lastSpecial = clock
				owedTo = 0
				local dir, target = look, nil :: number?
				if weapon.kind == "spread" then
					dir = aimed(origin, look, weapon)
				elseif weapon.kind == "rocket" then
					target = if locked then ctx.Lock.slot else ctx.Hud.lockTarget()
					if locked then
						dir = aimed(origin, look, weapon)
					end
				end
				specialEvent:FireServer(origin, dir, ctx.RemotePlanes.time(), target)
				if weapon.kind == "mine" then
					local back = state.position - look * (ctx.Pilot.stats().radius + weapon.radius * 0.5)
					origin = if Collide.blocked(state.position, back) then state.position else back
				end
				predict(weapon, slot, origin, dir, look * state.speed, target)
			end
		end
	end

	if (input.firing() or input.auto()) and not waiting and clock >= nextFire then
		local weapon = Combat.Weapons[Combat.Primary]
		local rate = weapon.rate * (ctx.Pilot.stats().gunRate or 1)
		nextFire = math.max(nextFire + 1 / rate, clock)
		if nextFire - clock < 0.5 / rate then
			nextFire = clock + 1 / rate
		end
		lastFire = clock
		local dir = aimed(origin, look, weapon)
		fireEvent:FireServer(origin, dir, ctx.RemotePlanes.time())
		predict(weapon, slot, origin, dir)
	end
end

-- News from the server ----------------------------------------------------------------------------------------------------

local function isVector(v: any): boolean
	return typeof(v) == "Vector3" and v == v
end

-- Which of our presses is this? The origin we sent comes back unchanged.
local function confirm(weapon: string, origin: Vector3): Press?
	local loose: number? = nil
	for i, press in pending do
		if press.weapon == weapon then
			if (press.origin - origin).Magnitude < 0.05 then
				return table.remove(pending, i)
			end
			loose = loose or i
		end
	end
	return if loose then table.remove(pending, loose) else nil
end

local function shot(data: any)
	local from = if data.slot == 0 and type(data.from) == "number" then data.from else nil -- a toy, a target of a mission, or 0 = its boss
	local weapon: Types.WeaponDef? = nil
	if type(data.weapon) == "string" then
		weapon = if not from then Combat.Weapons[data.weapon] elseif from > 0 and from <= OpRules.FIRST then Missions.Cork else OpRules.weapon(data.weapon)
	end
	if not weapon or type(data.slot) ~= "number" or type(data.id) ~= "number" or not isVector(data.origin) or not isVector(data.dir) then
		return
	end
	if data.dir.Magnitude < 0.5 then
		return
	end
	local target = if type(data.target) == "number" then data.target else nil
	local own = data.slot == ctx.Pilot.slot
	local late = data.late == true -- it was already lying there when we joined
	if own and not late then
		local press = confirm(weapon.id, data.origin)
		if press then
			for i, p in press.shots do
				if not p.gone and serial[p] == press.serials[i] then
					p.id = data.id + i - 1
					p.target = target -- the server may not have granted the lock
					byId[p.id] = p
				end
			end
			return
		end
	end
	local toy = from ~= nil
	local offset = if late or toy or weapon.kind == "mine" then Vector3.zero else muzzle(data.slot, data.origin)
	local velocity = data.dir * (if type(data.vel) == "number" then data.vel else 0)
	local drew = false
	for i, way in Ballistics.fan(weapon, data.dir) do
		local p = launch(weapon, data.slot, data.origin, way, own, offset, velocity, if from then (if from == 0 or from > OpRules.FIRST then 2 else ctx.Things.team(from)) else nil)
		if p then
			drew = true
			if late and p.sim and type(data.age) == "number" and data.age >= 0 then
				p.age, p.sim.age = data.age, data.age
			end
			p.id = data.id + i - 1
			p.target, p.nth = target, i
			byId[p.id] = p
		end
	end
	if drew and toy then
		ctx.Effects.emit("puff", data.origin, data.dir, Color3.fromRGB(255, 246, 226), 2)
	elseif drew and not late then
		ctx.Effects.muzzle(data.slot, weapon.id, data.origin + offset, data.dir)
	end
end

local function indexOf(p: Proj): number?
	return table.find(live, p)
end

local function finish(i: number, pos: Vector3, normal: Vector3?, hit: boolean, n: number?)
	local p = live[i]
	local kind, id = p.weapon.kind, p.weapon.id
	if id == "duck" and (hit or normal) then
		Missiles.sit(if normal then pos + normal * 0.6 else pos, n)
	end
	if hit or normal or kind == "bomb" or kind == "blast" then
		ctx.Effects.impact(p.weapon.id, pos, normal, p.team, hit)
	elseif kind == "rocket" or kind == "mine" then
		ctx.Effects.emit("puff", pos, nil, Color3.fromRGB(255, 246, 226), 4) -- it just ran out
	end
	local slot, team, split = p.slot, p.team, p.weapon.split
	retire(i)
	if split then
		for _, to in Ballistics.poppers(p.weapon, pos) do
			local q = launch(POPPER, slot, pos, (to - pos).Unit, false, Vector3.zero, nil, team)
			if q and q.sim then
				q.sim.bounces = 0 -- the first touch bursts it
			end
		end
	end
end

-- Something that is not a plane was hit: it shakes and sheds bits. Yours are counted by the server first (TargetHit)
local function shaken(n: number, pos: Vector3, damage: number, own: boolean?)
	local react: ((number, Vector3, number, boolean?) -> ())? = ctx.Effects.thingHit
	if react then
		react(n, pos, damage, own)
	end
end

local function shotEnd(data: any)
	local p = if type(data.id) == "number" then byId[data.id] else nil
	if not p or not isVector(data.pos) then
		return -- already ended here, or never drawn
	end
	local hit = type(data.hit) == "number"
	if hit and not p.own and data.hit > MatchConfig.Seats then
		shaken(data.hit, data.pos, p.weapon.damage)
	end
	if p.straight then
		-- let the pellet get there: its end point is on its line, a moment ahead
		local at = (data.pos - (p.pos - p.vel * p.age)).Magnitude / p.weapon.speed
		if at > p.age then
			p.stop, p.hit, p.normal = at, hit, nil
			return
		end
	end
	local i = indexOf(p)
	if i then
		finish(i, data.pos, if isVector(data.normal) then data.normal else nil, hit, if hit then data.hit else nil)
	end
end

-- Your hits ----------------------------------------------------------------------------------------------------------------

local function landed(h: Held)
	local slot, damage = h.n, h.data.damage
	local combo = combos[slot]
	if not combo or clock - combo.at > math.max(Flying.HitMark.reset, Fx.Hit.streak) then
		combo = { total = 0, streak = 0, at = 0 }
		combos[slot] = combo
	end
	combo.total += damage
	combo.streak += 1
	combo.at = clock
	if h.data.shut == true then -- armour: a ping and a grey spark, and none of the praise
		combo.streak = 0
		ctx.Things.ping(slot, h.data.pos)
		return
	end
	ctx.Hud.hit(slot, damage, combo.total, combo.streak, h.data.pos)
	if slot > MatchConfig.Seats then
		shaken(slot, h.data.pos, damage, true)
	else
		ctx.Effects.hit(h.data)
	end
	ctx.Audio.hit(combo.streak)
	ctx.Haptics.pulse("light")
end

local function arrive(h: Held)
	if byId[h.id] then
		table.insert(held, h)
	else
		landed(h) -- its tracer has landed already, or it never had one
	end
end

local function thingHit(data: any)
	if type(data.n) == "number" and type(data.damage) == "number" and isVector(data.pos) then
		arrive({ data = data, n = data.n, id = if type(data.shot) == "number" then data.shot else 0, at = clock })
	end
end

local function hit(data: any)
	if type(data.slow) == "number" and type(data.slot) == "number" and data.slow > 0 then
		local state: Flight.State? = if data.slot == ctx.Pilot.slot then ctx.Pilot.state else nil
		if state then
			Flight.freeze(state, math.min(data.slow, 0.8)) -- you fly your plane, so the ice is yours to apply
		end
		Missiles.freeze(data.slot, data.slow)
	end
	local me = ctx.Pilot.slot
	if not me or data.by ~= me or data.slot == me or type(data.slot) ~= "number" or type(data.damage) ~= "number" then
		return
	end
	arrive({ data = data, n = data.slot, id = if type(data.id) == "number" then data.id else 0, at = clock })
end

local function release(dt: number) -- dt: until we look again
	local i = 1
	while i <= #held do
		local h = held[i]
		if not byId[h.id] or clock + dt - h.at > Flying.HitMark.hold then
			table.remove(held, i)
			landed(h)
		else
			i += 1
		end
	end
end

local function down(slot: any) -- news of something falling never waits, so neither do the hits before it
	local i = 1
	while i <= #held do
		if held[i].n == slot then
			landed(table.remove(held, i) :: Held)
		else
			i += 1
		end
	end
	if type(slot) == "number" then
		combos[slot] = nil :: any
	end
end

function Shots.clear()
	table.clear(held)
	table.clear(combos)
	for i = #live, 1, -1 do
		retire(i)
	end
	table.clear(pending)
	Missiles.clear()
end

-- Flying --------------------------------------------------------------------------------------------------------------------

-- Your own pellet over a plane as you see it: end it there, the server's word follows
local function touches(p: Proj, to: Vector3): Vector3?
	for n = 1, MatchConfig.Seats do
		if teamOf(n) ~= p.team then
			local cf = ctx.RemotePlanes.pose(n)
			if cf and Ballistics.sweep(p.pos, to, cf.Position, cf.Position, p.weapon.radius + 3.6) then
				return cf.Position
			end
		end
	end
	return nil
end

local function flyStraight(i: number, p: Proj, dt: number): boolean -- true: still here
	local last = p.age
	p.age += dt
	local at = math.min(p.age, p.stop)
	local to = p.pos + p.vel * (at - last)
	local near, spot = math.huge, to
	local struck = 0
	if p.own then
		local mid = touches(p, to)
		if mid then
			local dir = p.vel.Unit
			near = math.max(0, (mid - p.pos):Dot(dir) - 3)
			spot = p.pos + dir * near
		end
	end
	for _, thing in p.things or {} do
		local share = if ctx.Things.up(thing.n) then TargetRules.sweep(thing, p.pos, to, p.weapon.radius, now) else nil
		if share and share * (to - p.pos).Magnitude < near then
			near = share * (to - p.pos).Magnitude
			spot = p.pos:Lerp(to, share)
			struck = thing.n
		end
	end
	if near < math.huge then
		if struck ~= 0 and not p.own then
			shaken(struck, spot, p.weapon.damage)
		end
		finish(i, spot, nil, true)
		return false
	end
	p.pos = to
	if p.age >= p.stop then
		if p.hit or p.normal then
			finish(i, to, p.normal, p.hit)
		else
			retire(i)
		end
		return false
	end
	return true
end

-- Every client decides this for what it draws, by the server's rules; ShotEnd still has the last word
local LOOK = 0.1 -- seconds between two looks
local function lost(p: Proj, n: number, at: Vector3, dt: number): boolean
	local rolling, was = ctx.RemotePlanes.rolling(n), p.rolled
	p.rolled = rolling
	if rolling and was == false and (at - p.pos).Magnitude <= Flying.Roll.shake then
		return true
	end
	p.look -= dt
	if p.look <= 0 then
		p.look = LOOK
		p.blind = if Collide.blocked(p.pos, at) then p.blind + LOOK else 0
	end
	return p.blind > Combat.Lock.blind
end

local function flyOther(i: number, p: Proj, sim: Ballistics.Shot, dt: number): boolean
	local aim: Vector3? = nil
	local n = p.target
	if n then
		local cf = if n > MatchConfig.Seats then ctx.Things.pose(n) else ctx.RemotePlanes.pose(n)
		if not cf or (n <= MatchConfig.Seats and lost(p, n, cf.Position, dt)) then
			p.target = nil -- for good
		else
			aim = cf.Position
		end
	end
	local ended, normal = Ballistics.move(sim, dt, Collide.cast, aim)
	p.pos, p.vel, p.age = sim.position, sim.velocity, sim.age
	if ended == "wall" then
		finish(i, p.pos, normal, false)
		return false
	elseif ended and (p.age > p.weapon.life + STALE or p.weapon.kind ~= "mine") then
		finish(i, p.pos, nil, false)
		return false
	end
	if p.weapon.kind == "mine" then
		p.turn = CFrame.Angles(0.35 * math.sin(clock * 2), p.age * 2.4, 0)
	elseif p.weapon.kind == "bomb" then
		p.turn = if p.weapon.id == "pudding" then CFrame.Angles(math.sin(p.age * 11) * 0.25, p.age * 2, math.cos(p.age * 9) * 0.25) else CFrame.fromAxisAngle(Vector3.xAxis, dt * 7) * p.turn
	else
		p.turn = facing(p.weapon, p.vel)
		if FRESH[p.weapon.id] then
			p.turn *= Missiles.turn(p.weapon.id, p.age, p.nth)
		end
	end
	return true
end

local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	now = workspace:GetServerTimeNow()
	for i = #pending, 1, -1 do
		if clock - pending[i].at > FORGET then
			table.remove(pending, i)
		end
	end
	for i = #live, 1, -1 do
		local p = live[i]
		if p then
			local sim = p.sim
			if sim then
				flyOther(i, p, sim, dt)
			else
				flyStraight(i, p, dt)
			end
		end
	end
	Missiles.step(dt)
	release(dt)
	trigger() -- after the flying, so a new shot is drawn at the gun
	table.clear(parts)
	table.clear(places)
	local audio, me = ctx.Audio, ctx.Pilot.slot
	local ownAt: CFrame? = ctx.Pilot.cframe()
	for _, p in live do
		if p.slot == 0 and p.model then
			p.turn = facing(p.weapon, p.vel) * Missiles.turn(p.weapon.id, p.age, p.id % 7)
		end
		local join = 1 - p.age / JOIN
		local cf = p.turn + (if join > 0 then p.pos + p.offset * join else p.pos)
		if p.model then
			if p.weapon.id == "swarm" then
				cf += facing(p.weapon, p.vel) * Missiles.wander("swarm", p.age, p.nth)
			end
			PickupModel.place(p.model, cf)
		else -- pellets and bands: single parts, many at once
			table.insert(parts, p.root)
			table.insert(places, cf)
		end
		if audio and p.weapon.kind == "rocket" then
			if p.nth == 1 then -- five bees, one buzz
				audio.loop(p.key, if p.weapon.id == "swarm" then "SwarmLoop" else "RocketLoop", p.pos, { pitch = LOOP[p.weapon.id] })
			end
			if p.weapon.id == "duck" then
				p.quack -= dt
				if p.quack <= 0 then
					p.quack = QUACK
					audio.at("Quack", p.pos)
				end
			end
			if p.target == me and ownAt and p.id ~= 0 then
				audio.threat(p.id, (p.pos - ownAt.Position).Magnitude)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Shots.homing(slot: number): number?
	local cf: CFrame? = ctx.RemotePlanes.pose(slot)
	local near: number? = nil
	if cf then
		for _, p in live do
			if p.sim and p.target == slot and p.team ~= teamOf(slot) then
				local d = (p.pos - cf.Position).Magnitude
				near = if near then math.min(near, d) else d
			end
		end
	end
	return near
end

function Shots.stats(): { [string]: number }
	local waiting, ids = 0, 0
	for _, pool in pools do
		waiting += #pool
	end
	for _ in byId do
		ids += 1
	end
	return { live = #live, idle = waiting, made = made, pending = #pending, ids = ids }
end

function Shots.init(context: { [string]: any })
	ctx = context
	match = ReplicatedStorage:WaitForChild("MatchState")
	home = Instance.new("Folder")
	home.Name = "Shots"
	home.Parent = workspace
	Missiles.init(ctx, home)
	fireEvent, specialEvent = Net.event("Fire"), Net.event("Special")
end

function Shots.start(_: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if type(data) ~= "table" then
			return
		end
		if kind == "Shot" then
			shot(data)
		elseif kind == "ShotEnd" then
			shotEnd(data)
		elseif kind == "Hit" then
			hit(data)
		elseif kind == "Down" then
			down(data.slot)
		elseif kind == "TargetHit" then
			thingHit(data)
		elseif kind == "TargetDown" then
			down(data.n)
			if data.by == ctx.Pilot.slot then
				ctx.Haptics.pulse("medium")
			end
		elseif kind == "Phase" and data.phase == "Warmup" and not data.late then
			Shots.clear()
		end
	end)
	-- after the camera and the planes, before the marks on screen
	RunService:BindToRenderStep("Shots", Enum.RenderPriority.Camera.Value + 5, step)
end

return Shots
