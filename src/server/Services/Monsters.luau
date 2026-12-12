--!strict
-- Plant monsters (docs/PLAN_MONSTERS.md), three kinds:
--   Boss   - a big boss guards the far end of each Config.Monsters.BossZones zone. Beating
--            it (3%+ of the damage) opens the gate to the next zone for good, per player.
--   Minion - a few roaming monsters in the other zones from MinionFirstZone on.
--   WakeUp - any chopped plant may spring alive as a mini monster (Chop calls onPlantKilled).
--
-- The server owns everything: position, HP, who hit what, rewards, attacks and the
-- gates. Each monster is one invisible anchored part in workspace.Monsters with
-- attributes; clients build the cute model locally and animate it (MonsterView.luau).
-- Axes hurt monsters through Chop.luau, which calls Monsters.hit every tick.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Rewards = require(script.Parent.Rewards)
local Badges = require(script.Parent.Badges)
local Health = require(script.Parent.Health)
local Quests = require(script.Parent.Quests)

local M = Config.Monsters
local C = Config.Combat
local W = Config.World

export type Monster = {
	Root: BasePart,
	Zone: number,
	Kind: string, -- "Boss" | "Minion" | "WakeUp"
	Boss: boolean,
	Def: Config.MonsterDef,
	Name: string,
	Hp: number,
	MaxHp: number,
	Alive: boolean,
	Pos: Vector3, -- on the ground
	Yaw: number,
	Target: Vector3,
	NextWander: number,
	HalfHeight: number,
	HitRadius: number,
	Damage: { [Player]: number },
	LastHit: number,
	HpSentAt: number,
	NextAttack: number,
	AttackLands: number, -- 0 = not winding up
	Scale: number,
	Expires: number, -- wake-ups only: falls back asleep at this os.clock()
}

local Monsters = {}
Monsters.List = {} :: { Monster }

local rng = Random.new()
local folder: Folder
local lastBlockedToast: { [Player]: number } = {}
local lastGateToast: { [Player]: number } = {}
local wakeCount: { [number]: number } = {}
local bossByZone: { [number]: Monster } = {}

local function boostMult(list: { Config.BoostDef }, index: number): number
	local def = list[index]
	return if def then def.Mult else 1
end

local function remote(): RemoteEvent
	return Net.get(Net.ToClient.Monster)
end

----------------------------------------------------------------------
-- Boss gates
----------------------------------------------------------------------
local function gateOpen(p: PlayerData.Profile, bossZone: number): boolean
	return table.find(p.BossGates, bossZone) ~= nil
end

-- May this player be in (and chop) `zone`? Every boss gate before it must be open.
function Monsters.zoneOpen(p: PlayerData.Profile, zone: number): boolean
	for _, k in M.BossZones do
		if k < zone and not gateOpen(p, k) then
			return false
		end
	end
	return true
end

local function openGate(player: Player, s: PlayerData.Session, bossZone: number)
	local p = s.Profile
	if gateOpen(p, bossZone) or bossZone >= Config.Zones.Count then
		return
	end
	table.insert(p.BossGates, bossZone)
	PlayerData.markDirty(player)
	remote():FireClient(player, "gate", bossZone, Formulas.zoneName(bossZone + 1))
end

-- Push anyone standing past a gate they haven't opened back in front of it
-- (the wall is solid on their screen; this catches lag and exploits).
local function enforceGates(now: number)
	for _, player in Players:GetPlayers() do
		local s = PlayerData.get(player)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if s and char and root then
			for _, k in M.BossZones do
				if k < Config.Zones.Count and not gateOpen(s.Profile, k) and root.Position.Z > World.gateZ(k) - 0.4 then
					local dest = Vector3.new(root.Position.X, root.Position.Y, World.gateZ(k) - 4)
					World.markMoved(player, dest)
					char:PivotTo(CFrame.new(dest) * CFrame.Angles(0, math.pi, 0))
					root.AssemblyLinearVelocity = Vector3.zero
					if now - (lastGateToast[player] or -math.huge) > 3 then
						lastGateToast[player] = now
						local boss = bossByZone[k]
						remote():FireClient(player, "closed", if boss then boss.Name else "the boss")
					end
					break
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Spawning
----------------------------------------------------------------------
-- Random spot inside a zone's field, kept off the walls (and out of a boss den).
local function randomSpot(zone: number): Vector3
	local half = W.ZoneWidth / 2 - 4
	local z0 = World.zoneStartZ(zone)
	local spot = Vector3.zero
	for _ = 1, 6 do
		spot = Vector3.new(rng:NextNumber(-half, half), 0, z0 + rng:NextNumber(4, W.ZoneLength - 4))
		if not Formulas.isBossZone(zone) or (spot - World.denCenter(zone)).Magnitude > M.DenRadius + 4 then
			break
		end
	end
	return spot
end

local function clampToZone(zone: number, pos: Vector3): Vector3
	local half = W.ZoneWidth / 2 - 3
	local z0 = World.zoneStartZ(zone)
	return Vector3.new(math.clamp(pos.X, -half, half), 0, math.clamp(pos.Z, z0 + 3, z0 + W.ZoneLength - 3))
end

local function place(m: Monster)
	local cf = CFrame.new(m.Pos.X, m.HalfHeight, m.Pos.Z) * CFrame.Angles(0, m.Yaw, 0)
	if m.Root.CFrame ~= cf then
		m.Root.CFrame = cf
	end
end

local function sendHp(m: Monster, force: boolean)
	local now = os.clock()
	if not force and now - m.HpSentAt < M.HpReplicateInterval then
		return
	end
	m.HpSentAt = now
	m.Root:SetAttribute("Hp", math.floor(math.clamp(m.Hp / m.MaxHp, 0, 1) * 1000 + 0.5) / 1000)
	local helpers = 0
	for player, dmg in m.Damage do
		helpers += 1
		if m.Boss then
			player:SetAttribute("BossShare", math.floor(math.clamp(dmg / m.MaxHp, 0, 1) * 100 + 0.5) / 100)
		end
	end
	m.Root:SetAttribute("Helpers", helpers)
end

local function clearShares(m: Monster)
	if m.Boss then
		for player in m.Damage do
			player:SetAttribute("BossShare", nil)
		end
	end
	m.Damage = {}
	m.Root:SetAttribute("Helpers", 0)
end

local function cancelAttack(m: Monster)
	m.AttackLands = 0
	m.Root:SetAttribute("AttackAt", nil)
end

local function attackEvery(m: Monster): number
	return if m.Boss then C.BossStompEvery else C.MinionAttackEvery
end

local function create(zone: number, kind: string, pos: Vector3?): Monster
	local def = Formulas.monsterDef(zone)
	local boss = kind == "Boss"
	local scale = Formulas.monsterScale(zone, kind)
	local size = Vector3.new(4, 5, 4) * scale
	local name = if boss then def.Boss else def.Name
	local root = Instance.new("Part")
	root.Name = kind
	root.Size = size
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Transparency = 1
	root:SetAttribute("Zone", zone)
	root:SetAttribute("Kind", kind)
	root:SetAttribute("Boss", boss)
	root:SetAttribute("Model", def.Model)
	root:SetAttribute("DisplayName", name)
	root:SetAttribute("Scale", scale)
	root:SetAttribute("Alive", true)
	root:SetAttribute("Hp", 1)
	local maxHp = Formulas.monsterHp(zone, kind)
	local at = pos or (if boss then World.denCenter(zone) else randomSpot(zone))
	local now = os.clock()
	local m: Monster = {
		Root = root,
		Zone = zone,
		Kind = kind,
		Boss = boss,
		Def = def,
		Name = name,
		Hp = maxHp,
		MaxHp = maxHp,
		Alive = true,
		Pos = at,
		Yaw = if boss then math.pi else rng:NextNumber(0, math.pi * 2), -- bosses face the way players come in
		Target = at,
		NextWander = 0,
		HalfHeight = size.Y / 2,
		-- a boss's hit radius stops growing at BossHitRadiusMax, so nobody's axe ring can
		-- reach it from outside its (capped) stomp ring
		HitRadius = if boss then math.min(M.BossHitRadius * scale, M.BossHitRadiusMax) else M.MinionHitRadius * scale,
		Damage = {},
		LastHit = 0,
		HpSentAt = 0,
		NextAttack = now + (if boss then C.BossStompEvery else C.MinionAttackEvery),
		AttackLands = 0,
		Scale = scale,
		Expires = if kind == "WakeUp" then now + M.WakeUp.Lifetime else math.huge,
	}
	place(m)
	root.Parent = folder
	table.insert(Monsters.List, m)
	return m
end

local function remove(m: Monster)
	local i = table.find(Monsters.List, m)
	if i then
		table.remove(Monsters.List, i)
	end
	if m.Kind == "WakeUp" then
		wakeCount[m.Zone] = math.max((wakeCount[m.Zone] or 1) - 1, 0)
	end
	clearShares(m)
	-- the client plays its poof on Alive = false; give it a moment before the box goes
	task.delay(1.5, function()
		m.Root:Destroy()
	end)
end

local function wake(m: Monster)
	cancelAttack(m)
	m.NextAttack = os.clock() + attackEvery(m)
	m.Hp = m.MaxHp
	m.Damage = {}
	m.LastHit = 0
	m.Alive = true
	m.Pos = if m.Boss then World.denCenter(m.Zone) else randomSpot(m.Zone)
	m.Yaw = if m.Boss then math.pi else m.Yaw
	m.Target = m.Pos
	place(m)
	sendHp(m, true)
	m.Root:SetAttribute("Alive", true)
	if m.Boss then
		-- tell the players this boss still stands in the way of
		local zoneName = Formulas.zoneName(m.Zone)
		for _, player in Players:GetPlayers() do
			local s = PlayerData.get(player)
			if s and s.Profile.BestZone >= m.Zone and not gateOpen(s.Profile, m.Zone) then
				remote():FireClient(player, "woke", m.Name, zoneName)
			end
		end
	end
end

-- Chop calls this for every plant broken: maybe it springs alive.
function Monsters.onPlantKilled(zone: number, pos: Vector3)
	local w = M.WakeUp
	if (wakeCount[zone] or 0) >= w.MaxPerZone or rng:NextNumber() >= w.Chance then
		return
	end
	wakeCount[zone] = (wakeCount[zone] or 0) + 1
	local m = create(zone, "WakeUp", Vector3.new(pos.X, 0, pos.Z))
	sendHp(m, true)
	m.NextAttack = os.clock() + C.MinionAttackEvery -- a moment to notice it first
end

----------------------------------------------------------------------
-- Defeat and rewards
----------------------------------------------------------------------
local function defeat(m: Monster, now: number)
	m.Alive = false
	m.Root:SetAttribute("Alive", false) -- before clearing AttackAt, so clients don't play a stomp
	cancelAttack(m)
	m.Root:SetAttribute("Hp", 0)
	local fxPos = Vector3.new(m.Pos.X, m.HalfHeight, m.Pos.Z)
	if m.Boss then
		Health.dropSap(m.Pos, C.SapCountBoss)
	elseif rng:NextNumber() < C.SapChanceMinion then
		Health.dropSap(m.Pos, 1)
	end

	local total, top, helpers = 0, 0, 0
	for _, dmg in m.Damage do
		total += dmg
		top = math.max(top, dmg)
	end
	for _, dmg in m.Damage do
		if dmg / math.max(total, 1e-9) >= M.MinShare then
			helpers += 1
		end
	end

	local plants = Formulas.monsterRewardPlants(m.Kind)
	for player, dmg in m.Damage do
		local s = PlayerData.get(player)
		local mult = Formulas.monsterRewardMult(dmg, total, top, helpers)
		if s and player.Parent and mult > 0 then
			local p = s.Profile
			local wins = Formulas.zoneWins(m.Zone) * plants * mult * Rewards.winsMult(player, s, now)
			local xp = Formulas.zoneXp(m.Zone) * plants * mult * Formulas.rebirthMult(p.Rebirths) * boostMult(Config.Auras, p.EquippedAura)
				* (if s.Vip then Config.Passes.Vip.XpMult else 1)
			s.PendingWins += wins
			PlayerData.addXp(player, xp)
			-- a guaranteed gem on top
			local gem = Formulas.zoneWins(m.Zone) * Config.Drops.GemPlants * Rewards.winsMult(player, s, now)
			s.PendingWins += gem
			Net.get(Net.ToClient.Drop):FireClient(player, "gem", fxPos, gem)
			remote():FireClient(player, "defeated", m.Name, m.Boss, wins + gem, xp, helpers, fxPos)
			if m.Boss then
				Rewards.openChest(player, s, m.Zone, fxPos, now)
				Badges.award(player, M.Badge)
				openGate(player, s, m.Zone)
			end
			Quests.progress(player, "Monster", 1)
			Quests.progress(player, "Gem", 1)
			PlayerData.sync(player)
		end
	end

	if m.Kind == "WakeUp" then
		remove(m)
		return
	end
	clearShares(m)
	task.delay(if m.Boss then M.BossRespawn else M.MinionRespawn, function()
		if not m.Alive then
			wake(m)
		end
	end)
end

-- Called by Chop every tick for a player in the lane: every alive monster that the
-- axe ring touches takes `damage` (the same number a plant would), if the player
-- meets that zone's gate. Returns true if any monster was hit.
function Monsters.hit(player: Player, p: PlayerData.Profile, pos: Vector3, ringRadius: number, damage: number, now: number): boolean
	if Health.isBonked(player) then
		return false -- seeing stars: no chopping until you pop back
	end
	local hitAny = false
	local blockedZone = 0
	-- only monsters in the zone you stand in: no hitting a boss from the gate strip,
	-- where it can't fight back
	local myZone = World.zoneAt(pos.Z)
	if myZone == 0 then
		return false
	end
	for _, m in table.clone(Monsters.List) do -- defeat() may remove wake-ups from the list
		if m.Alive and m.Zone == myZone then
			local dx, dz = m.Pos.X - pos.X, m.Pos.Z - pos.Z
			local reach = ringRadius + m.HitRadius
			if dx * dx + dz * dz <= reach * reach and Monsters.zoneOpen(p, m.Zone) then
				if Formulas.canHurtMonster(m.Zone, p.EquippedAxe, p.Level) then
					hitAny = true
					local dealt = math.min(damage, m.Hp)
					m.Hp -= damage
					m.Damage[player] = (m.Damage[player] or 0) + dealt
					m.LastHit = now
					if m.Hp <= 0 then
						defeat(m, now)
					else
						sendHp(m, false)
					end
				else
					blockedZone = m.Zone
				end
			end
		end
	end
	if blockedZone > 0 and now - (lastBlockedToast[player] or -math.huge) >= M.BlockedToastEvery then
		lastBlockedToast[player] = now
		remote():FireClient(player, "blocked", Formulas.monsterGateText(blockedZone))
	end
	return hitAny
end

----------------------------------------------------------------------
-- Behaviour
----------------------------------------------------------------------
type Target = { Player: Player, Pos: Vector3 }
type Fighter = { Player: Player, Pos: Vector3, Zone: number, Axe: number, Level: number, Hittable: boolean }

-- Every player's position and zone, gathered once per tick (cheap for many monsters).
local fighters: { Fighter } = {}

local function gatherFighters(now: number)
	table.clear(fighters)
	for _, player in Players:GetPlayers() do
		local s = PlayerData.get(player)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if s and root and humanoid and humanoid.Health > 0 then
			table.insert(fighters, {
				Player = player,
				Pos = root.Position,
				Zone = World.zoneAt(root.Position.Z),
				Axe = s.Profile.EquippedAxe,
				Level = s.Profile.Level,
				Hittable = Health.canBeHit(player, now),
			})
		end
	end
end

-- Players in this monster's zone within `range` who can fight it: monsters leave
-- alone anyone who can't hurt them yet (below the zone's axe/level gate) and anyone
-- seeing stars or shielded.
local function playersNear(m: Monster, range: number): { Target }
	local out = {}
	for _, f in fighters do
		if f.Zone == m.Zone and f.Hittable and Formulas.canHurtMonster(m.Zone, f.Axe, f.Level) then
			local dx, dz = f.Pos.X - m.Pos.X, f.Pos.Z - m.Pos.Z
			if dx * dx + dz * dz <= range * range then
				table.insert(out, { Player = f.Player, Pos = f.Pos })
			end
		end
	end
	return out
end

local function nearest(m: Monster, list: { Target }): Vector3?
	local best: Vector3? = nil
	local bestD = math.huge
	for _, t in list do
		local d = (Vector3.new(t.Pos.X, 0, t.Pos.Z) - m.Pos).Magnitude
		if d < bestD then
			bestD = d
			best = t.Pos
		end
	end
	return best
end

local function attackRange(m: Monster): number
	return if m.Boss then math.min(C.BossStompRadius * m.Scale, C.BossStompRadiusMax) else C.MinionAttackRange * m.Scale
end

local function attackDamage(m: Monster): number
	local zones = math.max(m.Zone - 1, 0)
	if m.Boss then
		return C.BossDamage + C.BossDamagePerZone * zones
	end
	local dmg = C.MinionDamage + C.MinionDamagePerZone * zones
	return if m.Kind == "WakeUp" then dmg * M.WakeUp.DamageMult else dmg
end

-- Wind-up (clients show a "!" or a red ring), then the hit lands on whoever is still
-- in range. A boss stomp misses anyone in the air. Returns true while winding up.
local function updateAttack(m: Monster, now: number): boolean
	local range = attackRange(m)
	if m.AttackLands > 0 then
		if now < m.AttackLands then
			return true
		end
		cancelAttack(m)
		m.NextAttack = now + attackEvery(m)
		for _, t in playersNear(m, range) do
			if not (m.Boss and Health.isAirborne(t.Player)) then
				Health.damage(t.Player, attackDamage(m), now)
				if m.Boss then
					Health.knockback(t.Player, m.Pos, C.BossKnockback)
				end
			end
		end
		return false
	end
	if now >= m.NextAttack and #playersNear(m, if m.Boss then range else range * 0.9) > 0 then
		local windup = if m.Boss then C.BossWindup else C.MinionWindup
		m.AttackLands = now + windup
		m.Root:SetAttribute("AttackAt", workspace:GetServerTimeNow() + windup)
		return true
	end
	return false
end

local function faceToward(m: Monster, at: Vector3)
	local d = Vector3.new(at.X - m.Pos.X, 0, at.Z - m.Pos.Z)
	if d.Magnitude > 0.1 then
		-- a CFrame looks down -Z: this yaw points the look vector at `at`
		m.Yaw = math.atan2(-d.X, -d.Z)
	end
end

local function step(m: Monster, now: number, dt: number)
	if m.Kind == "WakeUp" and now >= m.Expires and (next(m.Damage) == nil or now - m.LastHit > M.WakeUp.Lifetime / 3) then
		-- nobody fought it: it yawns and goes back to sleep (clients sink it, no poof)
		m.Alive = false
		m.Root:SetAttribute("Slept", true)
		m.Root:SetAttribute("Alive", false)
		cancelAttack(m)
		remove(m)
		return
	end

	local windingUp = updateAttack(m, now)
	if m.Boss then
		local target = nearest(m, playersNear(m, M.AggroRange * 2))
		if target and not windingUp then
			faceToward(m, target)
		end
		-- an abandoned boss slowly heals, and forgets who hit it once it is full
		if m.Hp < m.MaxHp and now - m.LastHit > M.BossHealDelay then
			m.Hp = math.min(m.MaxHp, m.Hp + m.MaxHp * M.BossHealPerSecond * dt)
			if m.Hp >= m.MaxHp then
				clearShares(m)
			end
			sendHp(m, m.Hp >= m.MaxHp)
		end
		place(m)
		return
	end

	local speed = M.MinionSpeed
	local chase = nearest(m, playersNear(m, M.AggroRange))
	if chase then
		speed = M.ChaseSpeed
		local away = Vector3.new(m.Pos.X - chase.X, 0, m.Pos.Z - chase.Z)
		if away.Magnitude > M.KeepDistance then
			m.Target = clampToZone(m.Zone, Vector3.new(chase.X, 0, chase.Z) + away.Unit * M.KeepDistance)
		else
			m.Target = m.Pos
		end
	elseif now >= m.NextWander or (m.Target - m.Pos).Magnitude < 1 then
		m.Target = randomSpot(m.Zone)
		m.NextWander = now + rng:NextNumber(3, 7)
	end

	local delta = m.Target - m.Pos
	local dist = delta.Magnitude
	if dist > 0.2 and not windingUp then
		m.Pos += delta.Unit * math.min(dist, speed * dt)
		faceToward(m, m.Target)
	end
	if chase then
		faceToward(m, chase)
	end
	place(m)
end

function Monsters.start()
	folder = Instance.new("Folder")
	folder.Name = "Monsters"
	folder.Parent = workspace

	for zone = 1, Config.Zones.Count do
		if Formulas.hasMinions(zone) then
			for _ = 1, M.MinionsPerZone do
				sendHp(create(zone, "Minion"), true)
			end
		end
		if Formulas.isBossZone(zone) then
			local boss = create(zone, "Boss")
			sendHp(boss, true)
			bossByZone[zone] = boss
		end
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Config.Server.Tick then
			return
		end
		local stepDt = math.min(acc, 0.5)
		acc = 0
		local now = os.clock()
		gatherFighters(now)
		for _, m in table.clone(Monsters.List) do -- wake-ups may fall asleep (removed) mid-loop
			if m.Alive then
				step(m, now, stepDt)
			end
		end
		enforceGates(now)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastBlockedToast[player] = nil
		lastGateToast[player] = nil
		for _, m in Monsters.List do
			m.Damage[player] = nil -- a helper who leaves gets nothing; the rest still share
		end
	end)
end

return Monsters
