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

return Formulas
