--!strict
-- Pure reward, price, level, goal and calendar maths. No instances, no clock: pass the time in.
--
--   Economy.day(t) / Economy.week(t): number            UTC day number; week number starting Monday 00:00 UTC
--   Economy.nextDay(t) / Economy.nextWeek(t): number    unix time of the next reset
--   Economy.level(xp): Level                             { level, into, need, stars }
--   Economy.levelParts(oldXp, newXp): number             parts for every level and star gained between the two
--   Economy.pieceCost(planeId, built): number?           price of the next piece; nil = unknown plane or finished
--   Economy.kitTotal(planeId): number
--   Economy.cosmetic(id): Kits.Cosmetic?
--   Economy.action(name): (parts, xp)                    "down" | "assist" | "toy" | "smash" | "basePercent" | "jobWin" | "ko" | "finish" | "win" | "mvp"
--   Economy.bonus(amount): number                        the friends share, rounded
--   Economy.daily(day, level) / weekly(week, level): { GoalDef }
--   Economy.goal(id): GoalDef?
--   Economy.streak(lastDay, today, streak): (ready, newStreak, parts)
--   Economy.masteryRank(points): number                  0 to 5
--   Economy.loaner(day, owned, last): string             the free plane; `owned` = { [planeId]: true }, `last` = yesterday's
--   Economy.picks(level): number                         level choices earned so far
--   Economy.offer(seed, owned, have): { string }         tops `have` up to two looks to choose from; the same input, the same answer
local Goals = require(script.Parent.Config.Goals)
local Kits = require(script.Parent.Config.Kits)

export type Level = { level: number, into: number, need: number, stars: number }

local DAY = 86400
local Economy = {}

function Economy.day(t: number): number
	return math.floor(t / DAY)
end

function Economy.nextDay(t: number): number
	return (Economy.day(t) + 1) * DAY
end

-- 1 January 1970 was a Thursday, so day 4 was the first Monday
local WEEK_SHIFT = 4 - Goals.WeekResetDay

function Economy.week(t: number): number
	return math.floor((Economy.day(t) + WEEK_SHIFT) / 7)
end

function Economy.nextWeek(t: number): number
	return ((Economy.week(t) + 1) * 7 - WEEK_SHIFT) * DAY
end

function Economy.level(xp: number): Level
	local L = Goals.Level
	local left = math.max(0, xp)
	local level = 1
	while level < L.max do
		local need = L.base + L.step * (level - 1)
		if left < need then
			return { level = level, into = left, need = need, stars = 0 }
		end
		left -= need
		level += 1
	end
	local stars = math.floor(left / L.starXp)
	return { level = level, into = left - stars * L.starXp, need = L.starXp, stars = stars }
end

function Economy.levelParts(oldXp: number, newXp: number): number
	local a, b = Economy.level(oldXp), Economy.level(newXp)
	local parts = 0
	for n = a.level + 1, b.level do
		parts += if n % 10 == 0 then Goals.Level.partsEvery10 else Goals.Level.parts
	end
	return parts + math.max(0, b.stars - a.stars) * Goals.Level.starParts
end

function Economy.pieceCost(planeId: string, built: number): number?
	local kit = Kits.Planes[planeId]
	local weight = Kits.PieceWeight[built + 1]
	if not kit or kit.starter or not weight then
		return nil
	end
	return kit.unit * weight
end

function Economy.kitTotal(planeId: string): number
	local total = 0
	for built = 0, #Kits.PieceOrder - 1 do
		total += Economy.pieceCost(planeId, built) or 0
	end
	return total
end

local byId: { [string]: Kits.Cosmetic } = {}
for _, item in Kits.Cosmetics do
	byId[item.id] = item
end

function Economy.cosmetic(id: string): Kits.Cosmetic?
	return byId[id]
end

function Economy.action(name: string): (number, number)
	return (Goals.Parts :: { [string]: number })[name] or 0, (Goals.Xp :: { [string]: number })[name] or 0
end

function Economy.bonus(amount: number): number
	return math.floor(amount * Goals.FriendBonus + 0.5)
end

-- One goal from each group, turning over by number so the same goal never comes up twice running (when there is a choice).
local function pick(groups: { [string]: { Goals.GoalDef } }, slots: { string }, number: number, level: number): { Goals.GoalDef }
	local out: { Goals.GoalDef } = {}
	for i, slot in slots do
		local allowed: { Goals.GoalDef } = {}
		for _, def in groups[slot] do
			if level >= def.level then
				table.insert(allowed, def)
			end
		end
		if #allowed > 0 then
			table.insert(out, allowed[(number + i) % #allowed + 1])
		end
	end
	return out
end

function Economy.daily(day: number, level: number): { Goals.GoalDef }
	return pick(Goals.Daily, Goals.DailySlots, day, level)
end

function Economy.weekly(week: number, level: number): { Goals.GoalDef }
	return pick(Goals.Weekly, Goals.WeeklySlots, week, level)
end

local goals: { [string]: Goals.GoalDef } = {}
for _, groups in { Goals.Daily, Goals.Weekly } do
	for _, group in groups do
		for _, def in group do
			goals[def.id] = def
		end
	end
end

function Economy.goal(id: string): Goals.GoalDef?
	return goals[id]
end

function Economy.streak(lastDay: number, today: number, streak: number): (boolean, number, number)
	local S = Goals.Streak
	local ready = today > lastDay -- a clock that went backwards never pays twice
	local new = streak
	if ready then
		local missed = today - lastDay - 1
		if streak <= 0 or missed <= S.graceDays then
			new = math.max(0, streak) + 1
		else
			new = math.max(1, streak - S.lossDays)
		end
	end
	return ready, new, S.parts[(math.max(1, new) - 1) % #S.parts + 1]
end

function Economy.masteryRank(points: number): number
	local rank = 0
	for i, need in Goals.Mastery.ranks do
		if points >= need then
			rank = i
		end
	end
	return rank
end

local planes: { string } = {}
for id in Kits.Planes do
	table.insert(planes, id)
end
table.sort(planes, function(a, b)
	return Kits.Planes[a].order < Kits.Planes[b].order
end)

function Economy.loaner(day: number, owned: { [string]: boolean }, last: string): string
	local missing = false
	for _, id in planes do
		missing = missing or not owned[id]
	end
	-- the next one along after yesterday's, skipping your own until you own them all
	local from = table.find(planes, last) or day % #planes
	for step = 1, #planes do
		local id = planes[(from + step - 1) % #planes + 1]
		if not missing or not owned[id] then
			return id
		end
	end
	return planes[1]
end

function Economy.picks(level: number): number
	local P = Kits.Picks
	local count = 0
	for _, at in P.levels do
		count += if level >= at then 1 else 0
	end
	return count + math.max(0, math.floor((level - P.levels[#P.levels]) / P.every))
end

function Economy.offer(seed: number, owned: { [string]: boolean }, have: { string }): { string }
	local out: { string } = {}
	for _, id in have do
		local item = byId[id]
		if item and not owned[id] and #out < 2 then
			table.insert(out, id)
		end
	end
	local pool: { Kits.Cosmetic } = {}
	for _, item in Kits.Cosmetics do
		if item.price > 0 and item.price <= Kits.Picks.maxPrice and not item.vip and not item.earn and not owned[item.id] then
			table.insert(pool, item)
		end
	end
	local random = Random.new(seed)
	random:Shuffle(pool)
	for pass = 1, 2 do -- two different kinds of look first, any two after that
		for _, item in pool do
			local first = byId[out[1] or ""]
			if #out < 2 and not table.find(out, item.id) and (pass == 2 or not first or first.slot ~= item.slot) then
				table.insert(out, item.id)
			end
		end
	end
	return out
end

return Economy
