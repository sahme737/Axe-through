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
local Pals = require(script.Parent.Pals)

local M = Config.Monsters
local C = Config.Combat
local W = Config.World
local F = Config.Fight
local FB = F.Boss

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
	-- fight pack (bosses): the attack being wound up, a charge in flight, dizzy / down
	Attack: string, -- "" | "Stomp" | "Charge" | "Thorns"
	LastAttack: string,
	ChargeTo: Vector3,
	Charging: boolean,
	ChargeHit: { [Player]: boolean },
	Thorns: { Vector3 },
	DizzyUntil: number, -- after a charge: weak spot on its back
	StaggerUntil: number, -- fell over at a health step: double damage + weak spot
	StaggerIndex: number, -- next Config.Fight.Stagger.At entry
	Angry: boolean,
	-- minions: a little hop back when hit
	KnockVel: Vector3,
	KnockAt: number,
	WeakToast: { [Player]: number },
	-- punchy boss fights (docs/PLAN_BOSS.md): phases, roar, power orbs, fight timer
	Phase: number, -- 1, 2 (angry) or 3 (enraged): one more per stagger
	PhaseShown: number, -- the phase it has roared into
	Enraged: boolean,
	RoarUntil: number,
	Orbs: { Orb },
	NextOrb: number,
	OrbSeq: number,
	FightStart: number, -- os.clock() of the first hit of this fight, 0 = no fight
	PhaseLockUntil: number, -- the next fall can't come before this (each phase gets its turn)
	RewardedIndex: number, -- falls up to this StaggerIndex have paid out (once per fight)
}
export type Orb = { Id: number, Pos: Vector3, Expires: number }

local Monsters = {}
Monsters.List = {} :: { Monster }
-- os.clock() until which a player's axes are GIANT from a power orb (read by Chop)
Monsters.Giant = {} :: { [Player]: number }
-- the movement lock (teleport / fly farming), set by Chop.start (Chop requires this module)
Monsters.isLocked = function(_player: Player, _now: number): boolean
	return false
end

local rng = Random.new()
local folder: Folder
local lastBlockedToast: { [Player]: number } = {}
local lastGateToast: { [Player]: number } = {}
local wakeCount: { [number]: number } = {}
local bossByZone: { [number]: Monster } = {}

type Target = { Player: Player, Pos: Vector3 }
type Fighter = { Player: Player, Pos: Vector3, Zone: number, Axe: number, Level: number, Hittable: boolean }
-- Every player's position and zone, gathered once per tick (cheap for many monsters).
local fighters: { Fighter } = {}

local function remote(): RemoteEvent
	return Net.get(Net.ToClient.Monster)
end

-- os.clock() time -> server time, for attributes the clients read
local function stime(t: number): number
	return workspace:GetServerTimeNow() + (t - os.clock())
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
	m.Attack = ""
	m.Root:SetAttribute("AttackAt", nil)
	m.Root:SetAttribute("Attack", nil)
	m.Root:SetAttribute("ChargeTo", nil)
	m.Root:SetAttribute("Thorns", nil)
end

local function attackEvery(m: Monster): number
	if m.Boss then
		return if m.Enraged then FB.EnragedGap elseif m.Angry then FB.AngryGap else FB.AttackGap
	end
	return C.MinionAttackEvery
end

-- Back to a fresh fight: not angry, not dizzy, no charge in flight.
local function resetFight(m: Monster)
	m.Charging = false
	m.ChargeHit = {}
	m.Thorns = {}
	m.DizzyUntil = 0
	m.StaggerUntil = 0
	m.StaggerIndex = 1
	m.Angry = false
	m.Enraged = false
	m.Phase = 1
	m.PhaseShown = 1
	m.RoarUntil = 0
	m.Orbs = {}
	m.FightStart = 0
	m.PhaseLockUntil = 0
	m.RewardedIndex = 1
	m.KnockVel = Vector3.zero
	m.Root:SetAttribute("Orbs", nil)
	m.Root:SetAttribute("Phase", nil)
	m.Root:SetAttribute("Enraged", nil)
	m.Root:SetAttribute("RoarUntil", nil)
	m.Root:SetAttribute("FightStart", nil)
	m.Root:SetAttribute("DizzyUntil", nil)
	m.Root:SetAttribute("StaggerUntil", nil)
	m.Root:SetAttribute("Angry", nil)
	m.Root:SetAttribute("Charging", nil)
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
		NextAttack = now + (if boss then FB.AttackGap else C.MinionAttackEvery),
		AttackLands = 0,
		Scale = scale,
		Expires = if kind == "WakeUp" then now + M.WakeUp.Lifetime else math.huge,
		Attack = "",
		LastAttack = "",
		ChargeTo = at,
		Charging = false,
		ChargeHit = {},
		Thorns = {},
		DizzyUntil = 0,
		StaggerUntil = 0,
		StaggerIndex = 1,
		Angry = false,
		KnockVel = Vector3.zero,
		KnockAt = 0,
		WeakToast = {},
		Phase = 1,
		PhaseShown = 1,
		Enraged = false,
		RoarUntil = 0,
		Orbs = {},
		NextOrb = 0,
		OrbSeq = 0,
		FightStart = 0,
		PhaseLockUntil = 0,
		RewardedIndex = 1,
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
	resetFight(m)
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
-- the finish: fight time (first hit to last) and its grade from Config.Fight.Grade
local function gradeFor(seconds: number): (string, number)
	for _, g in F.Grade do
		if seconds <= g.Seconds then
			return g.Name, g.BonusPlants
		end
	end
	return "C", 0
end

local function defeat(m: Monster, now: number)
	m.Alive = false
	m.Root:SetAttribute("Alive", false) -- before clearing AttackAt, so clients don't play a stomp
	local fightSeconds = if m.FightStart > 0 then now - m.FightStart else 0
	local grade, bonusPlants = gradeFor(fightSeconds)
	cancelAttack(m)
	resetFight(m)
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
			local wins = Formulas.zoneWins(m.Zone) * plants * mult * Rewards.winsMult(player, s, now)
			local xp = Formulas.zoneXp(m.Zone) * plants * mult * Rewards.xpMult(s)
			s.PendingWins += wins
			PlayerData.addXp(player, xp)
			-- a guaranteed gem on top
			local gem = Formulas.zoneWins(m.Zone) * Config.Drops.GemPlants * Rewards.winsMult(player, s, now)
			s.PendingWins += gem
			Net.get(Net.ToClient.Drop):FireClient(player, "gem", fxPos, gem)
			-- bosses: a bonus for a fast fight, shared out like the main reward
			local bonus = 0
			if m.Boss and bonusPlants > 0 then
				bonus = Formulas.zoneWins(m.Zone) * bonusPlants * mult * Rewards.winsMult(player, s, now)
				s.PendingWins += bonus
			end
			remote():FireClient(player, "defeated", m.Name, m.Boss, wins + gem + bonus, xp, helpers, fxPos,
				if m.Boss then grade else nil, if m.Boss then fightSeconds else nil, bonus)
			if m.Boss then
				Rewards.openChest(player, s, m.Zone, fxPos, now)
				Badges.award(player, M.Badge)
				openGate(player, s, m.Zone)
			end
			Quests.progress(player, "Monster", 1)
			Quests.progress(player, "Gem", 1)
			Pals.onMonster(player, s, m.Kind, m.Zone, fxPos)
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

----------------------------------------------------------------------
-- Fight pack: damage multipliers, stagger, weak spot, knock
----------------------------------------------------------------------
-- Is `from` behind the monster (opposite the way it faces)?
local function behind(m: Monster, from: Vector3): boolean
	local to = Vector3.new(from.X - m.Pos.X, 0, from.Z - m.Pos.Z)
	if to.Magnitude < 0.1 then
		return false
	end
	local look = Vector3.new(-math.sin(m.Yaw), 0, -math.cos(m.Yaw))
	return look:Dot(to.Unit) < F.WeakSpot.BehindDot
end

-- power orbs (defined with the Boss Brawl code below, where the den helpers are)
local spawnOrb: (m: Monster, now: number, extra: boolean) -> ()

-- Is the boss still in its fall, or in a phase that hasn't had its turn yet?
local function holdingStep(m: Monster, now: number): boolean
	return now < m.StaggerUntil + 0.5 or m.PhaseShown < m.Phase or now < m.PhaseLockUntil
end

-- The boss falls over: no attacks for a few seconds, double damage, weak spot, and a
-- small Wins burst for everyone who helped.
local function stagger(m: Monster, now: number)
	local steps = F.Stagger.At
	while m.StaggerIndex <= #steps and m.Hp <= steps[m.StaggerIndex] * m.MaxHp do
		m.StaggerIndex += 1
	end
	-- StaggerUntil goes out before AttackAt is cleared, so clients don't play the
	-- cancelled attack as if it landed
	m.StaggerUntil = now + F.Stagger.Seconds
	m.Root:SetAttribute("StaggerUntil", stime(m.StaggerUntil))
	m.Charging = false
	m.Root:SetAttribute("Charging", nil)
	cancelAttack(m)
	m.DizzyUntil = 0
	m.Root:SetAttribute("DizzyUntil", nil)
	m.NextAttack = m.StaggerUntil + attackEvery(m) * 0.5
	-- every fall starts the next phase; it roars into it when it gets up (bossStep)
	m.Phase = math.min(m.StaggerIndex, #steps + 1)
	m.Root:SetAttribute("Phase", m.Phase)
	-- the orbs and the Wins burst come once per fall per fight (a heal that undoes a
	-- fall doesn't pay twice)
	local firstTime = m.StaggerIndex > m.RewardedIndex
	if firstTime then
		m.RewardedIndex = m.StaggerIndex
		for _ = 1, F.Orb.OnStagger do
			spawnOrb(m, now, true)
		end
	end
	local fxPos = Vector3.new(m.Pos.X, m.HalfHeight * 2, m.Pos.Z)
	local told: { [Player]: boolean } = {}
	for player, dmg in m.Damage do
		local s = PlayerData.get(player)
		if s and player.Parent then
			told[player] = true
			local wins = 0
			if firstTime and dmg > 0 then
				wins = Formulas.zoneWins(m.Zone) * F.Stagger.RewardPlants * Rewards.winsMult(player, s, now)
				s.PendingWins += wins
				PlayerData.addXp(player, Formulas.zoneXp(m.Zone) * F.Stagger.RewardPlants * Rewards.xpMult(s))
				PlayerData.sync(player)
			end
			remote():FireClient(player, "stagger", m.Name, fxPos, wins)
		end
	end
	-- everyone else fighting in the zone still gets the "hit its back" cue
	for _, f in fighters do
		if f.Zone == m.Zone and not told[f.Player] and Formulas.canHurtMonster(m.Zone, f.Axe, f.Level) then
			remote():FireClient(f.Player, "stagger", m.Name, fxPos, 0)
		end
	end
end

-- One hit on one monster from a player at `from` (their position, or where their
-- thrown axes came from). Applies the fight multipliers; true if the weak spot was hit.
local function applyDamage(m: Monster, player: Player, damage: number, from: Vector3, now: number): boolean
	local mult = F.HitMult
	local weak = false
	if m.Boss then
		local down = now < m.StaggerUntil
		local special = if down then F.Stagger.DamageMult else 1
		if (down or now < m.DizzyUntil) and behind(m, from) then
			special = math.max(special, F.WeakSpot.Mult)
			weak = true
		end
		mult *= special
	elseif now - m.KnockAt >= F.MinionKnockEvery then
		m.KnockAt = now
		local away = Vector3.new(m.Pos.X - from.X, 0, m.Pos.Z - from.Z)
		if away.Magnitude > 0.1 then
			m.KnockVel = away.Unit * F.MinionKnockSpeed
		end
	end
	damage *= mult
	if m.Boss and m.FightStart == 0 then
		m.FightStart = now -- the fight clock starts on the first hit
		m.Root:SetAttribute("FightStart", stime(now))
	end
	local holding = m.Boss and holdingStep(m, now)
	local before = m.Hp
	local newHp = before - damage
	local floorStep = if m.Boss then F.Stagger.At[m.StaggerIndex] else nil
	local stepHp = if floorStep then floorStep * m.MaxHp else nil
	if m.Boss then
		-- one hit never crosses more than the next step, and while it is down or still
		-- in the phase it just roared into it can't be knocked past it at all (nor
		-- finished off before its last phase has had its turn): every step gets its own
		-- fall, and every phase its turn to fight back. Compared in HP, with a relative
		-- margin, so it holds for any boss size.
		local margin = m.MaxHp * 1e-9
		if stepHp and not holding then
			newHp = math.max(newHp, stepHp)
		elseif holding then
			-- a sliver of the bar stays, so it reads as "tough", not as stuck at zero
			newHp = math.max(newHp, math.min(before, (stepHp or 0) + math.max(F.Stagger.HoldFloor * m.MaxHp, margin)))
		end
	end
	local dealt = math.max(before - math.max(newHp, 0), 0)
	m.Hp = newHp
	if dealt > 0 or not m.Boss then
		m.Damage[player] = (m.Damage[player] or 0) + dealt
	end
	m.LastHit = now
	if weak and now - (m.WeakToast[player] or -math.huge) >= 0.4 then
		m.WeakToast[player] = now
		remote():FireClient(player, "weak", Vector3.new(m.Pos.X, m.HalfHeight * 1.4, m.Pos.Z), F.WeakSpot.Mult)
	end
	if m.Hp <= 0 then
		defeat(m, now)
		return weak
	end
	if m.Boss then
		if stepHp and m.Hp <= stepHp and not holding then
			stagger(m, now)
		end
	end
	sendHp(m, false)
	return weak
end

-- The monster a THROW aims at: the nearest alive one in the player's zone that they
-- can hurt, within `range` of `pos`.
function Monsters.throwTarget(p: PlayerData.Profile, pos: Vector3, range: number): Monster?
	local myZone = World.zoneAt(pos.Z)
	if myZone == 0 or not Monsters.zoneOpen(p, myZone) or not Formulas.canHurtMonster(myZone, p.EquippedAxe, p.Level) then
		return nil
	end
	local best: Monster? = nil
	local bestD = range
	for _, m in Monsters.List do
		if m.Alive and m.Zone == myZone then
			local d = Vector3.new(m.Pos.X - pos.X, 0, m.Pos.Z - pos.Z).Magnitude - m.HitRadius
			-- no throwing at a boss from farther than it can fight back
			local reach = if m.Boss then M.AggroRange * 2 - 2 - m.HitRadius else bestD
			if d <= bestD and d <= reach then
				bestD = d
				best = m
			end
		end
	end
	return best
end

-- Thrown axes land on `m` (Throw.luau checks the target when it was thrown).
function Monsters.throwHit(player: Player, m: Monster, damage: number, from: Vector3, now: number)
	if not m.Alive or Health.isBonked(player) then
		return
	end
	applyDamage(m, player, damage, from, now)
end

function Monsters.position(m: Monster): Vector3
	return Vector3.new(m.Pos.X, m.HalfHeight, m.Pos.Z)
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
			if m.Boss then
				-- never from outside its stomp ring (GIANT axes reach further for plants only)
				reach = math.min(reach, math.min(C.BossStompRadius * m.Scale, C.BossStompRadiusMax) - 1)
			end
			if dx * dx + dz * dz <= reach * reach and Monsters.zoneOpen(p, m.Zone) then
				if Formulas.canHurtMonster(m.Zone, p.EquippedAxe, p.Level) then
					hitAny = true
					applyDamage(m, player, damage, pos, now)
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


local prevFighterPos: { [Player]: Vector3 } = {}
local orbBlockedUntil: { [Player]: number } = {} -- jumped too far in one tick: no orb pickups for a moment

local function gatherFighters(now: number)
	for _, f in fighters do
		prevFighterPos[f.Player] = f.Pos
	end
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

-- Minions: wind-up (clients show a "!"), then the bonk lands on whoever is still in
-- range. Returns true while winding up. Bosses use bossStep below.
local function updateAttack(m: Monster, now: number): boolean
	local range = attackRange(m)
	if m.AttackLands > 0 then
		if now < m.AttackLands then
			return true
		end
		cancelAttack(m)
		m.NextAttack = now + attackEvery(m)
		for _, t in playersNear(m, range) do
			Health.damage(t.Player, attackDamage(m), now)
		end
		return false
	end
	if now >= m.NextAttack and #playersNear(m, range * 0.9) > 0 then
		local windup = C.MinionWindup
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

----------------------------------------------------------------------
-- Boss Brawl: the boss walks around its den and takes turns with three attacks,
-- each shown on the ground first. Stomp: a red ring, jump. Charge: a red arrow,
-- step aside (it is dizzy after, with a weak spot). Thorns (when angry): red
-- circles, run out of them.
----------------------------------------------------------------------
-- keep a point inside the boss's zone and near its den
local function clampToDen(m: Monster, pos: Vector3, extra: number): Vector3
	local centre = World.denCenter(m.Zone)
	local off = Vector3.new(pos.X - centre.X, 0, pos.Z - centre.Z)
	local limit = FB.RoamRadius + extra
	if off.Magnitude > limit then
		off = off.Unit * limit
	end
	return clampToZone(m.Zone, Vector3.new(centre.X + off.X, 0, centre.Z + off.Z))
end

local function windupFor(m: Monster, base: number): number
	return base * (if m.Enraged then FB.EnragedWindupMult elseif m.Angry then FB.AngryWindupMult else 1)
end

local function pickAttack(m: Monster, dist: number): string
	local options: { { Name: string, Weight: number } } = {}
	local stompR = attackRange(m)
	if dist <= stompR * 0.9 then
		table.insert(options, { Name = "Stomp", Weight = 3 })
	end
	if dist >= FB.Charge.MinDistance then
		table.insert(options, { Name = "Charge", Weight = if dist > stompR then 4 else 2 })
	end
	if m.Angry then
		table.insert(options, { Name = "Thorns", Weight = 2.5 })
	elseif dist > FB.Charge.Length * 0.8 then
		-- someone hanging back out of charge reach (throwing from afar) gets thorns too
		table.insert(options, { Name = "Thorns", Weight = 3 })
	end
	local total = 0
	for _, o in options do
		if o.Name == m.LastAttack and #options > 1 then
			o.Weight *= 0.35 -- rarely the same move twice in a row
		end
		total += o.Weight
	end
	local roll = rng:NextNumber() * total
	for _, o in options do
		roll -= o.Weight
		if roll <= 0 then
			return o.Name
		end
	end
	return if #options > 0 then options[#options].Name else ""
end

local function startAttack(m: Monster, kind: string, targets: { Target }, target: Vector3, now: number)
	local windup = 0
	if kind == "Stomp" then
		windup = windupFor(m, C.BossWindup)
	elseif kind == "Charge" then
		windup = windupFor(m, FB.Charge.Windup)
		local dir = Vector3.new(target.X - m.Pos.X, 0, target.Z - m.Pos.Z)
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
		m.ChargeTo = clampToDen(m, m.Pos + dir * FB.Charge.Length, 10)
		faceToward(m, m.ChargeTo)
		m.Root:SetAttribute("ChargeTo", m.ChargeTo)
	elseif kind == "Thorns" then
		windup = windupFor(m, FB.Thorns.Windup)
		local count = if m.Enraged then FB.Thorns.EnragedCount elseif m.Angry then FB.Thorns.AngryCount else FB.Thorns.Count
		local spots: { Vector3 } = {}
		-- the farthest fighters first: thorns are the answer to hanging back
		local order = table.clone(targets)
		table.sort(order, function(x: Target, y: Target): boolean
			local dx = Vector3.new(x.Pos.X - m.Pos.X, 0, x.Pos.Z - m.Pos.Z).Magnitude
			local dy = Vector3.new(y.Pos.X - m.Pos.X, 0, y.Pos.Z - m.Pos.Z).Magnitude
			return dx > dy
		end)
		for _, t in order do
			if #spots >= count then
				break
			end
			table.insert(spots, clampToZone(m.Zone, Vector3.new(t.Pos.X + rng:NextNumber(-1.5, 1.5), 0, t.Pos.Z + rng:NextNumber(-1.5, 1.5))))
		end
		while #spots < count do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(attackRange(m) * 0.4, attackRange(m) * 0.4 + FB.Thorns.Spread)
			table.insert(spots, clampToZone(m.Zone, m.Pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)))
		end
		m.Thorns = spots
		local parts = table.create(#spots) :: { string }
		for i, v in spots do
			parts[i] = string.format("%.1f,%.1f", v.X, v.Z)
		end
		m.Root:SetAttribute("Thorns", table.concat(parts, ";"))
	else
		return
	end
	m.Attack = kind
	m.LastAttack = kind
	m.AttackLands = now + windup
	m.Root:SetAttribute("Attack", kind)
	m.Root:SetAttribute("AttackAt", stime(m.AttackLands))
end

-- the attack lands
local function landAttack(m: Monster, now: number)
	local kind = m.Attack
	local thorns = m.Thorns
	-- clear the wind-up first (clients play the slam when AttackAt goes away)
	cancelAttack(m)
	m.NextAttack = now + attackEvery(m)
	if kind == "Stomp" then
		for _, t in playersNear(m, attackRange(m)) do
			if not Health.isAirborne(t.Player) then
				Health.damage(t.Player, attackDamage(m), now)
				Health.knockback(t.Player, m.Pos, C.BossKnockback)
			end
		end
	elseif kind == "Charge" then
		m.Charging = true
		m.ChargeHit = {}
		m.Root:SetAttribute("Charging", stime(now))
	elseif kind == "Thorns" then
		local r = FB.Thorns.Radius
		local reach = M.AggroRange * 2 + r + 4 -- anyone the boss could be fighting
		for _, t in playersNear(m, reach) do
			for _, spot in thorns do
				local dx, dz = t.Pos.X - spot.X, t.Pos.Z - spot.Z
				if dx * dx + dz * dz <= r * r then
					Health.damage(t.Player, attackDamage(m) * FB.Thorns.DamageMult, now)
					Health.knockback(t.Player, spot, C.BossKnockback * 0.5)
					break
				end
			end
		end
		m.Thorns = {}
	end
end

-- the boss runs along its arrow; anyone on the path gets bowled over (once per charge)
local function stepCharge(m: Monster, now: number, dt: number)
	local from = m.Pos
	local delta = m.ChargeTo - m.Pos
	local stepLen = math.min(delta.Magnitude, FB.Charge.Speed * dt)
	if delta.Magnitude > 0.05 then
		m.Pos += delta.Unit * stepLen
	end
	local seg = m.Pos - from
	local half = FB.Charge.Width / 2 + 1
	for _, t in playersNear(m, FB.Charge.Length + 10) do
		if not m.ChargeHit[t.Player] and not Health.isAirborne(t.Player) then
			local pt = Vector3.new(t.Pos.X, 0, t.Pos.Z)
			local along = if seg.Magnitude > 1e-3 then math.clamp((pt - from):Dot(seg.Unit), 0, seg.Magnitude) else 0
			local closest = from + (if seg.Magnitude > 1e-3 then seg.Unit * along else Vector3.zero)
			if (pt - closest).Magnitude <= half then
				m.ChargeHit[t.Player] = true
				Health.damage(t.Player, attackDamage(m), now)
				Health.knockback(t.Player, closest, FB.Charge.Knockback)
			end
		end
	end
	if (m.ChargeTo - m.Pos).Magnitude < 0.1 then
		m.Charging = false
		m.Root:SetAttribute("Charging", nil)
		m.DizzyUntil = now + FB.Charge.DizzySeconds
		m.Root:SetAttribute("DizzyUntil", stime(m.DizzyUntil))
		m.NextAttack = m.DizzyUntil + attackEvery(m) * 0.5
	end
end

----------------------------------------------------------------------
-- Punchy boss fights (docs/PLAN_BOSS.md): power orbs and the roar into a new phase
----------------------------------------------------------------------
local function sendOrbs(m: Monster)
	if #m.Orbs == 0 then
		m.Root:SetAttribute("Orbs", nil)
		return
	end
	local parts = table.create(#m.Orbs) :: { string }
	for i, o in m.Orbs do
		parts[i] = string.format("%d,%.1f,%.1f", o.Id, o.Pos.X, o.Pos.Z)
	end
	m.Root:SetAttribute("Orbs", table.concat(parts, ";"))
end

-- a new orb on the ground somewhere around the boss (extra: the stagger's bonus orbs
-- may go past Max)
spawnOrb = function(m: Monster, now: number, extra: boolean)
	local O = F.Orb
	if #m.Orbs >= (if extra then O.Max + O.OnStagger else O.Max) then
		return
	end
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(O.MinDistance, O.MaxDistance)
	local pos = clampToDen(m, m.Pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 6)
	m.OrbSeq += 1
	table.insert(m.Orbs, { Id = m.OrbSeq, Pos = pos, Expires = now + O.Lifetime })
	sendOrbs(m)
end

local function stepOrbs(m: Monster, now: number, dt: number)
	local O = F.Orb
	local changed = false
	for i = #m.Orbs, 1, -1 do
		if now >= m.Orbs[i].Expires then
			table.remove(m.Orbs, i)
			changed = true
		end
	end
	-- orbs only come while someone is fighting it
	local fighting = m.FightStart > 0 and now - m.LastHit < 6
	if not fighting then
		m.NextOrb = now + O.Every * 0.5 -- the first one comes soon after the fight starts
	elseif now >= m.NextOrb then
		m.NextOrb = now + O.Every
		spawnOrb(m, now, false)
	end
	if #m.Orbs > 0 then
		local r2 = O.PickupRadius * O.PickupRadius
		for _, f in fighters do
			-- no pickups while movement-locked, or by a jump from far off since the last tick
			local prev = prevFighterPos[f.Player]
			if prev and Vector3.new(f.Pos.X - prev.X, 0, f.Pos.Z - prev.Z).Magnitude > Config.Speed.MaxWalk * Config.Passes.FastWalk.WalkMult * dt + O.PickupSlack then
				orbBlockedUntil[f.Player] = now + O.JumpBlockSeconds
			end
			local fair = (orbBlockedUntil[f.Player] or 0) <= now
			if f.Zone == m.Zone and fair and Formulas.canHurtMonster(m.Zone, f.Axe, f.Level) and not Health.isBonked(f.Player)
				and not Monsters.isLocked(f.Player, now) then
				for i = #m.Orbs, 1, -1 do
					local o = m.Orbs[i]
					local dx, dz = f.Pos.X - o.Pos.X, f.Pos.Z - o.Pos.Z
					if dx * dx + dz * dz <= r2 then
						table.remove(m.Orbs, i)
						changed = true
						local untilT = math.min(math.max(Monsters.Giant[f.Player] or 0, now) + O.Seconds, now + O.Seconds * O.MaxStack)
						Monsters.Giant[f.Player] = untilT
						f.Player:SetAttribute("GiantUntil", stime(untilT))
						remote():FireClient(f.Player, "orb", Vector3.new(o.Pos.X, 1.5, o.Pos.Z), O.Seconds)
						break
					end
				end
			end
		end
	end
	if changed then
		sendOrbs(m)
	end
end

-- getting up into a new phase: it roars, everyone near is pushed back, and it is
-- faster from now on (phase 2 angry, phase 3 enraged)
local function roar(m: Monster, now: number)
	m.PhaseShown = m.Phase
	m.Angry = m.Phase >= 2
	m.Enraged = m.Phase >= 3
	m.Root:SetAttribute("Angry", if m.Angry then true else nil)
	m.Root:SetAttribute("Enraged", if m.Enraged then true else nil)
	m.RoarUntil = now + FB.RoarSeconds
	m.PhaseLockUntil = m.RoarUntil + F.Stagger.MinPhaseSeconds
	m.Root:SetAttribute("RoarUntil", stime(m.RoarUntil))
	m.NextAttack = m.RoarUntil + attackEvery(m) * 0.5
	local told: { [Player]: boolean } = {}
	for _, t in playersNear(m, FB.RoarRadius) do
		Health.knockback(t.Player, m.Pos, FB.RoarKnockback)
	end
	local fxPos = Vector3.new(m.Pos.X, m.HalfHeight * 2, m.Pos.Z)
	for _, f in fighters do
		if f.Zone == m.Zone then
			told[f.Player] = true
			remote():FireClient(f.Player, "phase", m.Name, m.Phase, fxPos, #F.Stagger.At + 1)
		end
	end
	for player in m.Damage do
		if not told[player] and player.Parent then
			remote():FireClient(player, "phase", m.Name, m.Phase, fxPos, #F.Stagger.At + 1)
		end
	end
end

local function bossStep(m: Monster, now: number, dt: number)
	-- an abandoned boss slowly heals, and forgets who hit it once it is full
	if m.Hp < m.MaxHp and now - m.LastHit > M.BossHealDelay then
		-- the fight clock keeps running until it is back to full (no restarting it
		-- by walking off for a moment)
		m.Hp = math.min(m.MaxHp, m.Hp + m.MaxHp * M.BossHealPerSecond * dt)
		-- healed well back past a fall: that phase comes again (calmer, its fall to
		-- come; it pays out only the first time)
		local passed = F.Stagger.At[m.StaggerIndex - 1]
		if passed and m.Hp > (passed + F.Stagger.RollbackMargin) * m.MaxHp and now >= m.StaggerUntil then
			m.StaggerIndex -= 1
			m.Phase = m.StaggerIndex
			m.PhaseShown = m.Phase
			m.Angry = m.Phase >= 2
			m.Enraged = m.Phase >= 3
			m.PhaseLockUntil = 0
			m.Root:SetAttribute("Phase", m.Phase)
			m.Root:SetAttribute("Angry", if m.Angry then true else nil)
			m.Root:SetAttribute("Enraged", if m.Enraged then true else nil)
		end
		if m.Hp >= m.MaxHp then
			clearShares(m)
			resetFight(m)
		end
		sendHp(m, m.Hp >= m.MaxHp)
	end
	stepOrbs(m, now, dt)
	if m.Charging then
		stepCharge(m, now, dt)
		place(m)
		return
	end
	if now < m.StaggerUntil or now < m.DizzyUntil then
		place(m) -- down or dizzy: stands still, back open to hits
		return
	end
	if m.PhaseShown < m.Phase then
		roar(m, now)
	end
	if now < m.RoarUntil then
		place(m)
		return
	end
	if m.AttackLands > 0 then
		if now >= m.AttackLands then
			landAttack(m, now)
		end
		place(m)
		return
	end

	local targets = playersNear(m, M.AggroRange * 2)
	local target = nearest(m, targets)
	if target and now >= m.NextAttack then
		local dist = Vector3.new(target.X - m.Pos.X, 0, target.Z - m.Pos.Z).Magnitude
		local kind = pickAttack(m, dist)
		if kind ~= "" then
			faceToward(m, target)
			startAttack(m, kind, targets, target, now)
			place(m)
			return
		end
	end

	-- walk: toward the nearest fighter (keeping a little distance), else back home
	local goal: Vector3
	if target then
		local away = Vector3.new(m.Pos.X - target.X, 0, m.Pos.Z - target.Z)
		goal = if away.Magnitude > FB.KeepDistance
			then Vector3.new(target.X, 0, target.Z) + away.Unit * FB.KeepDistance
			else m.Pos
	else
		goal = World.denCenter(m.Zone)
	end
	goal = clampToDen(m, goal, 0)
	local delta = goal - m.Pos
	local speed = if m.Enraged then FB.EnragedSpeed elseif m.Angry then FB.AngrySpeed else FB.Speed
	if delta.Magnitude > 0.3 then
		m.Pos += delta.Unit * math.min(delta.Magnitude, speed * dt)
	end
	if target then
		faceToward(m, target)
	elseif delta.Magnitude > 0.3 then
		faceToward(m, goal)
	else
		m.Yaw = math.pi -- home: face the way players come in
	end
	place(m)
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

	if m.Boss then
		bossStep(m, now, dt)
		return
	end
	local windingUp = updateAttack(m, now)

	-- knocked back by a hit: slide a little, fading fast
	if m.KnockVel.Magnitude > 0.2 then
		m.Pos = clampToZone(m.Zone, m.Pos + m.KnockVel * dt)
		m.KnockVel *= math.exp(-8 * dt)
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
		Monsters.Giant[player] = nil
		prevFighterPos[player] = nil
		orbBlockedUntil[player] = nil
		for _, m in Monsters.List do
			m.WeakToast[player] = nil
			m.Damage[player] = nil -- a helper who leaves gets nothing; the rest still share
		end
	end)
end

return Monsters
