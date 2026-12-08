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

local Chop = {}

local lastPos: { [Player]: Vector3 } = {}
local blockedUntil: { [Player]: number } = {}
local lastViolation: { [Player]: number } = {}

local function boostMult(list: { Config.BoostDef }, index: number): number
	local def = list[index]
	return if def then def.Mult else 1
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

	-- bank pending wins when back in the hub ("Return +3 Wins")
	if World.isInHub(pos) and s.PendingWins > 0 then
		local amount = PlayerData.bank(player)
		Analytics.banked(player, amount, p.Wins)
		Analytics.step(player, "FirstBank")
		changed = true
	end

	-- movement sanity: farther than walk speed allows means teleport / fly farming
	local prev = lastPos[player]
	lastPos[player] = pos
	if prev then
		local m = Config.Movement
		local flat = Vector3.new(pos.X - prev.X, 0, pos.Z - prev.Z).Magnitude
		local allowed = Formulas.walkSpeed(s.SpeedMult) * dt * m.StepTolerance + m.StepSlack
		if flat > allowed then
			-- one burst can be phone lag; two within a second is treated as cheating
			if now - (lastViolation[player] or -math.huge) < 1 then
				blockedUntil[player] = now + m.ViolationCooldown
			end
			lastViolation[player] = now
		end
	end
	local teleported = (blockedUntil[player] or 0) > now or (prev ~= nil and Vector3.new(pos.X - prev.X, 0, pos.Z - prev.Z).Magnitude
		> Formulas.walkSpeed(s.SpeedMult) * dt * Config.Movement.StepTolerance + Config.Movement.StepSlack)

	if not teleported and not World.isInHub(pos) then
		local axes = Formulas.axeCount(p.Level)
		local axeDef = Config.Axes[p.EquippedAxe] or Config.Axes[1]
		local perHit = Formulas.hitDamage(axeDef.Power, boostMult(Config.Trails, p.EquippedTrail), p.Rebirths)
		local damage = perHit * axes * Config.Orbit.RevsPerSecond * s.SpeedMult * dt
		local radius = Formulas.orbitRadius(axes) + Config.Orbit.HitPadding
		local xpMult = Formulas.rebirthMult(p.Rebirths) * boostMult(Config.Auras, p.EquippedAura)

		local batch: { number } = {}
		local kills = 0
		World.query(pos, radius, function(plant)
			if not plant.Alive then
				return
			end
			plant.Hp -= damage
			if plant.Hp <= 0 then
				World.kill(plant)
				kills += 1
				local xp = Formulas.zoneXp(plant.Zone) * xpMult
				PlayerData.addXp(player, xp)
				local winsMult = if s.DoubleWins then Config.Passes.DoubleWins.Mult else 1
				s.PendingWins += Formulas.zoneWins(plant.Zone) * winsMult
				if plant.Zone > p.BestZone then
					p.BestZone = plant.Zone
					Badges.check(player)
					Analytics.progression(player, "Zones", plant.Zone)
				end
				p.TotalChopped += 1
				local bp = plant.Pos -- the Body collider is tall and invisible; effects go at plant height
				table.insert(batch, bp.X)
				table.insert(batch, bp.Y + 2)
				table.insert(batch, bp.Z)
				table.insert(batch, plant.Zone)
				table.insert(batch, xp)
			else
				World.showDamage(plant)
			end
		end)

		if kills > 0 then
			Analytics.step(player, "FirstChop")
			if p.Level >= Config.AxeMilestones[2] then
				Analytics.step(player, "SecondAxe")
			end
			changed = true
			s.LastChop = now
			local before = s.Streak
			s.Streak += kills
			local steps = math.floor(s.Streak / Config.Speed.ChopsPerStep) - math.floor(before / Config.Speed.ChopsPerStep)
			if steps > 0 and s.SpeedMult < Config.Speed.Max then
				s.SpeedMult = math.min(s.SpeedMult + Config.Speed.Step * steps, Config.Speed.Max)
				Net.get(Net.ToClient.SpeedUp):FireClient(player, s.SpeedMult)
			end
			Net.get(Net.ToClient.Chopped):FireClient(player, batch)
		end
	end

	-- the speed chain breaks when you stop chopping
	if s.SpeedMult > 1 and now - s.LastChop > Config.Speed.ResetAfter then
		s.SpeedMult = 1
		s.Streak = 0
		changed = true
	end

	local walk = Formulas.walkSpeed(s.SpeedMult)
	if humanoid.WalkSpeed ~= walk then
		humanoid.WalkSpeed = walk
	end

	if changed then
		PlayerData.sync(player)
	end
end

function Chop.start()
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
		blockedUntil[player] = nil
		lastViolation[player] = nil
	end)
end

return Chop
