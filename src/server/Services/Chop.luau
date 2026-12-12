--!strict
-- Server-authoritative chopping. Ten times a second, every plant inside a player's
-- axe ring takes damage = hit damage x axes x spins per second x time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Analytics = require(script.Parent.Analytics)
local Badges = require(script.Parent.Badges)
local Rewards = require(script.Parent.Rewards)
local Rush = require(script.Parent.Rush)
local Monsters = require(script.Parent.Monsters)
local Quests = require(script.Parent.Quests)
local FieldClear = require(script.Parent.FieldClear)

local Chop = {}
-- os.clock() until which a player's axes are away on a throw (set by Throw.luau)
Chop.Throwing = {} :: { [Player]: number }

-- plants broken per zone in the current player tick (reused, cleared each tick)
local zoneKills: { [number]: number } = {}

-- seconds of monster hitting not yet turned into speed (Config.Fight.Power)
local fightPower: { [Player]: number } = {}

local lastPos: { [Player]: Vector3 } = {}
local blockedUntil: { [Player]: number } = {}
local lastViolation: { [Player]: number } = {}

local function boostMult(list: { Config.BoostDef }, index: number): number
	local def = list[index]
	return if def then def.Mult else 1
end

-- Walk speed with the Fast Walk pass (the movement check uses the same number).
local function walkFor(s: PlayerData.Session): number
	return Formulas.walkSpeed(s.SpeedMult) * (if s.FastWalk then Config.Passes.FastWalk.WalkMult else 1)
end

-- Turbo Spin pass: the speed chain never drops below MinSpeed.
local function minSpeed(s: PlayerData.Session): number
	return if s.TurboSpin then Config.Passes.TurboSpin.MinSpeed else 1
end

-- Damage every plant within `radius` of any of `points` (the axe ring, or the path of
-- thrown axes) and pay for what breaks. Plants a hit all but breaks from full health
-- (overkillHp) also feel it out to radius + extraRadius. Returns true if any broke.
function Chop.strike(player: Player, s: PlayerData.Session, points: { Vector3 }, radius: number, extraRadius: number,
	damage: number, overkillHp: number, crit: boolean, now: number): boolean
	local p = s.Profile
	local xpMult = Rewards.xpMult(s)
	local winsMult = Rewards.winsMult(player, s, now)
	local batch: { number } = {}
	local kills = 0
	local goldenKills = 0
	local gems = 0
	local topZone = 0
	table.clear(zoneKills)
	-- overkill: plants this hit all but breaks from full health feel a shockwave
	-- past the ring, so a strong player flattens the zones behind them
	-- a plant near two points of a throw's path is still hit once
	local seen: { [any]: boolean }? = if #points > 1 then {} else nil
	for _, at in points do
		World.query(at, radius + extraRadius, function(plant, dist)
			-- no chopping through a boss gate you haven't opened (Monsters.luau)
			if not plant.Alive or not Monsters.zoneOpen(p, plant.Zone) then
				return
			end
			if seen then
				if seen[plant] then
					return
				end
				seen[plant] = true
			end
			local overkill = plant.MaxHp <= overkillHp
			if dist > radius and not overkill then
				return
			end
			plant.Hp -= damage
			if plant.Hp <= 0 then
				local golden = plant.Golden -- read before kill(), which moves the gold elsewhere
				World.kill(plant)
				Monsters.onPlantKilled(plant.Zone, plant.Pos) -- maybe it springs alive
				kills += 1
				zoneKills[plant.Zone] = (zoneKills[plant.Zone] or 0) + 1
				topZone = math.max(topZone, plant.Zone)
				local goldMult = if golden then Config.Golden.RewardMult else 1
				if golden then
					goldenKills += 1
				end
				local xp = Formulas.zoneXp(plant.Zone) * xpMult * goldMult
				PlayerData.addXp(player, xp)
				s.PendingWins += Formulas.zoneWins(plant.Zone) * winsMult * goldMult
				if plant.Zone > p.BestZone then
					p.BestZone = plant.Zone
					Badges.check(player)
					Analytics.progression(player, "Zones", plant.Zone)
				end
				p.TotalChopped += 1
				local bp = plant.Pos -- the Body collider is tall and invisible; effects go at plant height
				local fxPos = Vector3.new(bp.X, bp.Y + 2, bp.Z)
				if Rewards.onKill(player, s, plant.Zone, fxPos, now, gems < Config.Drops.MaxGemsPerTick) then
					gems += 1
				end
				table.insert(batch, fxPos.X)
				table.insert(batch, fxPos.Y)
				table.insert(batch, fxPos.Z)
				table.insert(batch, plant.Zone)
				table.insert(batch, xp)
				table.insert(batch, (if crit then 1 else 0) + (if golden then 2 else 0) + (if overkill then 4 else 0))
			else
				World.showDamage(plant)
			end
		end)
	end

	if kills > 0 then
		Analytics.step(player, "FirstChop")
		if p.Level >= Config.AxeMilestones[2] then
			Analytics.step(player, "SecondAxe")
		end
		s.LastChop = now
		local before = s.Streak
		s.Streak += kills
		local steps = math.floor(s.Streak / Config.Speed.ChopsPerStep) - math.floor(before / Config.Speed.ChopsPerStep)
		if steps > 0 and s.SpeedMult < Config.Speed.Max then
			s.SpeedMult = math.min(s.SpeedMult + Config.Speed.Step * steps, Config.Speed.Max)
			Net.get(Net.ToClient.SpeedUp):FireClient(player, s.SpeedMult)
		end
		Rewards.onCombo(player, s, before, s.Streak, topZone, now)
		Rush.onKills(player, kills, goldenKills)
		Quests.progress(player, "Chop", kills)
		Quests.progress(player, "Combo", kills)
		if goldenKills > 0 then
			Quests.progress(player, "Golden", goldenKills)
		end
		for zone, count in zoneKills do
			Quests.progress(player, "ChopZone", count, zone)
			FieldClear.onKills(player, zone, count, now)
		end
		player:SetAttribute("Combo", s.Streak)
		Net.get(Net.ToClient.Chopped):FireClient(player, batch)
	end
	return kills > 0
end

-- Locked out by the movement check (teleport / fly farming): no chopping, no throws.
function Chop.isLocked(player: Player, now: number): boolean
	return (blockedUntil[player] or 0) > now
end

-- The axe ring's damage per second for this player right now (no crit), and its reach.
function Chop.ringDamage(player: Player, s: PlayerData.Session, now: number): (number, number)
	local p = s.Profile
	local axes = PlayerData.axeCount(s)
	local axeDef = Config.Axes[p.EquippedAxe] or Config.Axes[1]
	local perHit = Formulas.hitDamage(axeDef.Power, boostMult(Config.Trails, p.EquippedTrail), p.Rebirths)
	local perSecond = perHit * axes * Config.Orbit.RevsPerSecond * s.SpeedMult * Rewards.powerMult(player, now)
	local radius = Formulas.orbitRadius(axes) + Config.Orbit.HitPadding
	-- GIANT axes from a boss's power orb
	if (Monsters.Giant[player] or 0) > now then
		perSecond *= Config.Fight.Orb.DamageMult
		radius += Config.Fight.Orb.ExtraRadius
	end
	return perSecond, radius
end

-- Hitting a monster counts as chopping: the speed chain doesn't break in a plant-free
-- boss den, and it keeps climbing one step per Config.Fight.Power.StepEvery seconds.
local function keepPower(player: Player, s: PlayerData.Session, now: number, dt: number)
	s.LastChop = now
	if s.SpeedMult >= Config.Speed.Max then
		fightPower[player] = 0
		return
	end
	local acc = (fightPower[player] or 0) + dt
	local every = Config.Fight.Power.StepEvery
	if acc >= every then
		local steps = math.floor(acc / every)
		acc -= steps * every
		local before = s.SpeedMult
		s.SpeedMult = math.min(s.SpeedMult + Config.Speed.Step * steps, Config.Speed.Max)
		-- the "Speed xN!" banner only on whole numbers here, so it doesn't crowd out the
		-- fight banners (the speed readout follows the SpeedMult attribute)
		if math.floor(s.SpeedMult + 1e-6) > math.floor(before + 1e-6) then
			Net.get(Net.ToClient.SpeedUp):FireClient(player, s.SpeedMult)
		end
	end
	fightPower[player] = acc
end

local function tickPlayer(player: Player, s: PlayerData.Session, now: number, dt: number)
	local char = player.Character
	if not char then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local p = s.Profile
	local pos = root.Position
	local changed = false

	-- Turbo Spin floor applies everywhere, including the hub right after joining
	if s.SpeedMult < minSpeed(s) then
		s.SpeedMult = minSpeed(s)
		changed = true
	end

	-- bank pending wins when back in the hub ("Return +3 Wins")
	if World.isInHub(pos) and s.PendingWins > 0 then
		local amount = PlayerData.bank(player)
		Analytics.banked(player, amount, p.Wins)
		Analytics.step(player, "FirstBank")
		-- a trip only counts for the "bring Wins home" quest with a real haul
		if amount >= Formulas.zoneWins(math.clamp(p.BestZone, 1, Config.Zones.Count)) * Config.Quests.BankMinPlants then
			Quests.progress(player, "Bank", 1)
		end
		changed = true
	end

	-- in a launch pad flight (Travel.luau): no chopping and no movement check; the
	-- server puts the character at the landing spot and marks it (World.markMoved).
	-- Wins still bank above, the moment the flight crosses into the hub.
	if World.Flying[player] then
		lastPos[player] = pos
		if changed then
			PlayerData.sync(player)
		end
		return
	end

	-- movement sanity: farther than walk speed allows means teleport / fly farming
	local prev = lastPos[player]
	lastPos[player] = pos
	local moved = World.MovedTo[player]
	if moved then
		-- the server moved them (Bonked, boss gate): measure from where it put them
		World.MovedTo[player] = nil
		prev = moved
	end
	if prev then
		local m = Config.Movement
		local flat = Vector3.new(pos.X - prev.X, 0, pos.Z - prev.Z).Magnitude
		local allowed = walkFor(s) * dt * m.StepTolerance + m.StepSlack
		if flat > allowed then
			-- one burst can be phone lag; two within a second is treated as cheating
			if now - (lastViolation[player] or -math.huge) < 1 then
				blockedUntil[player] = now + m.ViolationCooldown
			end
			lastViolation[player] = now
		end
	end
	local teleported = (blockedUntil[player] or 0) > now or (prev ~= nil and Vector3.new(pos.X - prev.X, 0, pos.Z - prev.Z).Magnitude
		> walkFor(s) * dt * Config.Movement.StepTolerance + Config.Movement.StepSlack)

	-- axes away on a THROW (Throw.luau): the ring doesn't chop until they're back
	local throwing = (Chop.Throwing[player] or 0) > now
	if not teleported and not throwing and not World.isInHub(pos) then
		local perSecond, radius = Chop.ringDamage(player, s, now)
		local crit = Rewards.rollCrit()
		local damage = perSecond * dt
		-- overkill is judged on the normal hit, so a lucky crit doesn't flatten your own zone
		local overkillHp = damage * Config.Overkill.Ticks
		if crit then
			damage *= Config.Crit.Mult
		end
		if Chop.strike(player, s, { pos }, radius, Config.Overkill.ExtraRadius, damage, overkillHp, crit, now) then
			changed = true
		end
		-- plant monsters in reach take the same damage (if the player meets the zone's gate)
		if Monsters.hit(player, p, pos, radius, damage, now) then
			keepPower(player, s, now, dt)
			changed = true
		end
	end

	-- the speed chain breaks when you stop chopping (or hitting monsters)
	-- (also the combo: any streak resets, not only once the speed has gone up)
	if (s.Streak > 0 or s.SpeedMult > minSpeed(s)) and now - s.LastChop > Config.Speed.ResetAfter then
		fightPower[player] = 0
		s.SpeedMult = minSpeed(s)
		s.Streak = 0
		Quests.reset(player, "Combo")
		player:SetAttribute("Combo", 0)
		changed = true
	end

	local walk = walkFor(s)
	if humanoid.WalkSpeed ~= walk then
		humanoid.WalkSpeed = walk
	end

	if changed then
		PlayerData.sync(player)
	end
end

function Chop.start()
	Monsters.isLocked = Chop.isLocked -- orb pickups honour the movement lock
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Config.Server.Tick then
			return
		end
		local step = math.min(acc, 0.5)
		acc = 0
		local now = os.clock()
		PlayerData.forEach(function(player, s)
			tickPlayer(player, s, now, step)
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastPos[player] = nil
		World.MovedTo[player] = nil
		blockedUntil[player] = nil
		lastViolation[player] = nil
		Chop.Throwing[player] = nil
		fightPower[player] = nil
	end)
end

return Chop
