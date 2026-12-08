--!strict
-- Pure maths shared by server and client. No Instances here, so it is easy to test.
local Config = require(script.Parent.Config)

local Formulas = {}

function Formulas.xpToNext(level: number): number
	return math.floor(Config.Level.BaseXp * Config.Level.Growth ^ (level - 1))
end

function Formulas.axeCount(level: number): number
	local count = 0
	for _, need in Config.AxeMilestones do
		if level >= need then
			count += 1
		end
	end
	return math.max(count, 1)
end

-- Level needed for the next axe, or nil when all milestones are reached.
function Formulas.nextAxeLevel(level: number): number?
	for _, need in Config.AxeMilestones do
		if need > level then
			return need
		end
	end
	return nil
end

function Formulas.rebirthMult(rebirths: number): number
	return 1 + Config.Rebirth.PerRebirth * rebirths
end

function Formulas.rebirthLevel(rebirths: number): number
	return Config.Rebirth.BaseLevel + Config.Rebirth.LevelPerRebirth * rebirths
end

function Formulas.zoneTheme(zone: number): Config.ZoneTheme
	local themes = Config.ZoneThemes
	return themes[((zone - 1) % #themes) + 1]
end

function Formulas.zoneName(zone: number): string
	local themes = Config.ZoneThemes
	local lap = math.floor((zone - 1) / #themes)
	local name = Formulas.zoneTheme(zone).Name
	if lap > 0 then
		name ..= " " .. string.rep("I", lap + 1)
	end
	return name
end

function Formulas.zoneHp(zone: number): number
	return Config.Zones.BaseHp * Config.Zones.HpGrowth ^ (zone - 1)
end

function Formulas.zoneXp(zone: number): number
	return math.floor(Config.Zones.BaseXp * Config.Zones.XpGrowth ^ (zone - 1))
end

function Formulas.zoneWins(zone: number): number
	return math.floor(Config.Zones.BaseWins * Config.Zones.WinsGrowth ^ (zone - 1))
end

-- Damage one axe deals each time it passes through a plant.
function Formulas.hitDamage(axePower: number, trailMult: number, rebirths: number): number
	return axePower * trailMult * Formulas.rebirthMult(rebirths)
end

function Formulas.orbitRadius(axes: number): number
	local o = Config.Orbit
	return math.min(o.BaseRadius + o.RadiusPerAxe * (axes - 1), o.MaxRadius)
end

function Formulas.walkSpeed(speedMult: number): number
	local s = Config.Speed
	return math.min(s.BaseWalk + s.WalkPerMult * (speedMult - 1), s.MaxWalk)
end

-- 1234 -> "1.23K", 3.3e12 -> "3.3T"
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td" }

function Formulas.short(n: number): string
	if n ~= n then
		return "0"
	end
	local negative = n < 0
	n = math.abs(n)
	if n < 1000 then
		local s = tostring(math.floor(n))
		return if negative then "-" .. s else s
	end
	local tier = math.min(math.floor(math.log10(n) / 3), #SUFFIXES - 1)
	local scaled = n / 10 ^ (tier * 3)
	local text: string
	if scaled >= 100 then
		text = string.format("%d", math.floor(scaled))
	else
		if scaled >= 10 then
			text = string.format("%.1f", math.floor(scaled * 10) / 10)
		else
			text = string.format("%.2f", math.floor(scaled * 100) / 100)
		end
		-- trim trailing zeros after the point: 1.50K -> 1.5K, 2.00M -> 2M
		text = string.gsub(text, "%.?0+$", "") :: string
	end
	return (if negative then "-" else "") .. text .. SUFFIXES[tier + 1]
end

function Formulas.mult(x: number): string
	local s = string.format("%.2f", x)
	s = string.gsub(s, "%.?0+$", "") :: string
	return "x" .. s
end

----------------------------------------------------------------------
-- Plant monsters (Config.Monsters)
----------------------------------------------------------------------
-- Zone under a Z position (0 = hub or gate strip); same maths as World.zoneAt, for clients.
function Formulas.zoneAt(z: number): number
	local W = Config.World
	if z < W.LaneStartZ then
		return 0
	end
	local span = W.ZoneLength + W.GateLength
	local k = math.floor((z - W.LaneStartZ) / span) + 1
	local within = (z - W.LaneStartZ) - (k - 1) * span
	if k > Config.Zones.Count or within > W.ZoneLength then
		return 0
	end
	return k
end

function Formulas.isBossZone(zone: number): boolean
	return table.find(Config.Monsters.BossZones, zone) ~= nil
end

function Formulas.hasMinions(zone: number): boolean
	local m = Config.Monsters
	return zone >= m.MinionFirstZone and (m.MinionsInBossZones or not Formulas.isBossZone(zone))
end

function Formulas.hasMonsters(zone: number): boolean
	return Formulas.isBossZone(zone) or Formulas.hasMinions(zone)
end

function Formulas.monsterDef(zone: number): Config.MonsterDef
	local roster = Config.Monsters.Roster
	return roster[((zone - 1) % #roster) + 1]
end

-- Axe tier and level that each unlock hurting this zone's monsters.
function Formulas.monsterGate(zone: number): (number, number)
	local m = Config.Monsters
	local gate = m.Gates[zone]
	if gate then
		return gate.Axe, gate.Level
	end
	local first, last = math.huge, 0
	for z in m.Gates do
		first = math.min(first, z)
		last = math.max(last, z)
	end
	if zone < first or last == 0 then
		return 1, 1
	end
	local base = m.Gates[last]
	local extra = zone - last
	return math.min(base.Axe + extra, #Config.Axes), base.Level + extra * m.GateLevelPerZone
end

function Formulas.canHurtMonster(zone: number, equippedAxe: number, level: number): boolean
	local axe, lvl = Formulas.monsterGate(zone)
	return equippedAxe >= axe or level >= lvl
end

function Formulas.monsterGateText(zone: number): string
	local axe, lvl = Formulas.monsterGate(zone)
	local def = Config.Axes[axe]
	return string.format("Needs %s or Level %d", if def then def.Name else "a better axe", lvl)
end

-- Short form for tight spots (boss bar): "Lv 15 or Copper Axe"
function Formulas.monsterGateShort(zone: number): string
	local axe, lvl = Formulas.monsterGate(zone)
	local def = Config.Axes[axe]
	return string.format("Lv %d or %s", lvl, if def then def.Name else "better axe")
end

-- kind: "Boss" | "Minion" | "WakeUp"
function Formulas.monsterHp(zone: number, kind: string): number
	local m = Config.Monsters
	local plants = if kind == "Boss" then (m.BossHpPlants[zone] or 50) elseif kind == "WakeUp" then m.WakeUp.HpPlants else m.MinionHpPlants
	return Formulas.zoneHp(zone) * plants
end

function Formulas.monsterRewardPlants(kind: string): number
	local m = Config.Monsters
	return if kind == "Boss" then m.BossRewardPlants elseif kind == "WakeUp" then m.WakeUp.RewardPlants else m.MinionRewardPlants
end

function Formulas.monsterScale(zone: number, kind: string): number
	local m = Config.Monsters
	local grow = 1 + m.ScalePerZone * math.max(zone - 1, 0)
	local base = if kind == "Boss" then m.BossScale elseif kind == "WakeUp" then m.WakeUp.Scale else m.MinionScale
	return base * grow
end

-- Share of a monster's full reward for one helper: 0 below MinShare of the damage,
-- else at least MinReward (the top damage dealer gets 1), times the team bonus.
function Formulas.monsterRewardMult(damage: number, total: number, top: number, helpers: number): number
	local m = Config.Monsters
	if total <= 0 or top <= 0 or damage / total < m.MinShare then
		return 0
	end
	local base = m.MinReward + (1 - m.MinReward) * math.clamp(damage / top, 0, 1)
	local team = 1 + math.min(m.TeamBonusPerHelper * math.max(helpers - 1, 0), m.TeamBonusMax)
	return base * team
end

return Formulas
