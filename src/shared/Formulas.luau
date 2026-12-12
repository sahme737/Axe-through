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

----------------------------------------------------------------------
-- Package 1: rings, quests, gifts and launch pads (docs/PLAN_FUN.md)
----------------------------------------------------------------------
-- How many axes fly in the inner and the outer ring.
function Formulas.ringSplit(count: number): (number, number)
	local inner = Config.Orbit.InnerRingAxes
	if count <= inner then
		return count, 0
	end
	return inner, count - inner
end

function Formulas.zoneStartZ(zone: number): number
	local W = Config.World
	return W.LaneStartZ + (zone - 1) * (W.ZoneLength + W.GateLength)
end

-- Centre of the HOME pad in the gate strip after `zone`.
function Formulas.homePadPos(zone: number): Vector3
	local L = Config.Launch
	return Vector3.new(L.PadX, 0.2, Formulas.zoneStartZ(zone) + Config.World.ZoneLength + L.PadFromZoneEnd)
end

-- Where the hub's pad drops a player whose best zone is `zone` (just before its first row).
function Formulas.launchLanding(zone: number): Vector3
	local z = math.clamp(math.floor(zone), 1, Config.Zones.Count)
	return Vector3.new(0, 3.5, Formulas.zoneStartZ(z) - Config.Launch.LandBeforeZone)
end

-- Flight time and arc height for a launch between two points.
function Formulas.flight(from: Vector3, to: Vector3): (number, number)
	local L = Config.Launch
	local dist = (Vector3.new(to.X, 0, to.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
	return math.clamp(dist / L.Speed, L.MinTime, L.MaxTime), math.clamp(dist * L.ArcPerStud, L.MinArc, L.MaxArc)
end

-- Point on the flight arc at progress a (0..1).
function Formulas.flightPoint(from: Vector3, to: Vector3, arc: number, a: number): Vector3
	local t = math.clamp(a, 0, 1)
	return from:Lerp(to, t) + Vector3.new(0, 4 * arc * t * (1 - t), 0)
end

function Formulas.questTier(questsDone: number): number
	return math.floor(math.max(questsDone, 0) / Config.Quests.TierEvery) + 1
end

function Formulas.questDef(kind: string): Config.QuestDef?
	for _, def in Config.Quests.Kinds do
		if def.Kind == kind then
			return def
		end
	end
	return nil
end

function Formulas.questGoal(def: Config.QuestDef, tier: number): number
	return def.Goals[math.clamp(tier, 1, #def.Goals)]
end

-- "Chop 120 Lilac Thicket", "Chop 50 in a row" ...
function Formulas.questText(kind: string, goal: number, zone: number): string
	if kind == "Chop" then
		return string.format("Chop %d plants", goal)
	elseif kind == "ChopZone" then
		return string.format("Chop %d %s", goal, Formulas.zoneName(math.max(zone, 1)))
	elseif kind == "Combo" then
		return string.format("Chop %d in a row", goal)
	elseif kind == "Golden" then
		return string.format("Chop %d golden plant%s", goal, if goal == 1 then "" else "s")
	elseif kind == "Bank" then
		return string.format("Bank Wins %d times", goal)
	elseif kind == "Monster" then
		return string.format("Beat %d plant monster%s", goal, if goal == 1 then "" else "s")
	elseif kind == "Gem" then
		return string.format("Find %d gem%s", goal, if goal == 1 then "" else "s")
	elseif kind == "FieldClear" then
		return if goal == 1 then "Clear a whole field" else string.format("Clear %d whole fields", goal)
	end
	return "Quest"
end

-- Seconds of play at which gift number `index` (1-based) opens.
function Formulas.giftAt(index: number): number
	local g = Config.Gifts
	local n = #g.Schedule
	if index <= n then
		return g.Schedule[index].At
	end
	return g.Schedule[n].At + (index - n) * g.RepeatEvery
end

function Formulas.giftDef(index: number): Config.GiftDef
	local g = Config.Gifts
	return g.Schedule[index] or g.Repeat
end

-- "1:05" from seconds
function Formulas.clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

----------------------------------------------------------------------
-- Package 2, Plant Pals (docs/PLAN_PALS.md)
----------------------------------------------------------------------
-- How many pal species there are: one per monster of the roster.
function Formulas.palSpeciesCount(): number
	return #Config.Monsters.Roster
end

-- The species a zone's seeds grow into (zones past the roster repeat it).
function Formulas.palSpecies(zone: number): number
	return ((math.max(zone, 1) - 1) % #Config.Monsters.Roster) + 1
end

-- Pals are kept by key "species_rarity", e.g. "3_2" = a Rare Wheatling.
function Formulas.palKey(species: number, rarity: number): string
	return string.format("%d_%d", species, rarity)
end

-- (species, rarity) of a key, or nil when it is not a real pal.
function Formulas.palParse(key: any): (number?, number?)
	if type(key) ~= "string" or #key > 8 then
		return nil, nil
	end
	local a, b = string.match(key, "^(%d+)_(%d+)$")
	local species, rarity = tonumber(a), tonumber(b)
	if species and rarity and species >= 1 and species <= #Config.Monsters.Roster and rarity >= 1 and rarity <= #Config.Pals.Rarities then
		return species, rarity
	end
	return nil, nil
end

-- "Rare Wheatling"
function Formulas.palName(species: number, rarity: number): string
	local def = Config.Monsters.Roster[species]
	local r = Config.Pals.Rarities[rarity]
	return (if r then r.Name else "?") .. " " .. (if def then def.Name else "Pal")
end

-- Wins multiplier from the buddy that follows you ("" = none).
function Formulas.palWinsMult(equipped: string): number
	local _, rarity = Formulas.palParse(equipped)
	local r = rarity and Config.Pals.Rarities[rarity]
	return 1 + (if r then r.WinsBonus else 0)
end

-- XP multiplier from the Pal Book (entries = different pals collected).
function Formulas.palBookMult(entries: number): number
	return 1 + Config.Pals.BookXpBonus * math.max(entries, 0)
end

-- Seconds a seed needs in a pot. `first` = the player's very first seed.
function Formulas.palGrow(species: number, royal: boolean, first: boolean): number
	local c = Config.Pals
	if first then
		return c.FirstGrow
	elseif royal then
		return c.RoyalGrow
	end
	return c.BaseGrow + c.GrowPerSpecies * math.max(species, 1)
end

function Formulas.palPotCount(): number
	return #Config.Pals.PotEntries
end

-- Pots a player with this many Pal Book entries may use.
function Formulas.palPotsOpen(entries: number): number
	local open = 0
	for _, need in Config.Pals.PotEntries do
		if entries >= need then
			open += 1
		end
	end
	return open
end

-- Ground position of greenhouse pot `slot` (1-based), on an arc around the centre.
function Formulas.palPotPos(slot: number): Vector3
	local c = Config.Pals
	local n = #c.PotEntries
	local a = math.rad(c.ArcFrom + (c.ArcTo - c.ArcFrom) * (if n > 1 then (slot - 1) / (n - 1) else 0.5))
	return c.Center + Vector3.new(math.cos(a) * c.ArcRadius, 0, math.sin(a) * c.ArcRadius)
end

return Formulas
