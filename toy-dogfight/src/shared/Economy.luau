--!strict
-- Pure reward, price, level, goal and calendar maths. No instances, no clock: pass the time in.
--
--   Economy.day(t) / Economy.nextDay(t): number          UTC day number; unix time of the next reset
--   Economy.level(xp): Level                             { level, into, need, stars }
--   Economy.levelParts(oldXp, newXp): number             parts for every level and star gained between the two
--   Economy.price(id): number?                           coins for a plane or missile, 0 = free; nil = unknown or never sold
--   Economy.starsNeeded(id): number?                     a plane or hat that is earned with this many mission stars
--   Economy.missile(id): Missile?
--   Economy.cosmetic(id): Kits.Cosmetic?
--   Economy.action(name): (parts, xp)                    "down" | "assist" | "toy" | "smash" | "basePercent" | "jobWin" | "ko" | "finish" | "win"
--   Economy.bonus(amount): number                        the friends share, rounded
--   Economy.daily(day, level): { GoalDef }
--   Economy.goal(id): GoalDef?
--   Economy.masteryRank(points): number                  0 to 5
--   Economy.picks(level): number                         level choices earned so far
--   Economy.offer(seed, owned, have): { string }         tops `have` up to two looks to choose from; the same input, the same answer
--
-- Missions. `ops` = the save's { [id]: { stars, best, fails, step } }, each a list with one number per level.
--   Economy.operation(id): Operation? · Economy.opOrder: { id } in the order they are played
--   Economy.opOpen(ops, id, level): (boolean, string?)   may it be started; the text says what is missing
--   Economy.openOps(ops): { { id, level } }              everything that may be started
--   Economy.nextOp(ops): (id, level)                     what to play next
--   Economy.totalStars(ops): number                      over all operations and levels
--   Economy.opStats(ops) -> stats read from the saved missions · Economy.opEvents(result) -> what a finished one counts
--   Economy.opPay(result, was, flown): (rows, xp)        coins for a mission by reason: "op" | "stars" | "first" | "golden" | "gift"
--   Economy.shelf(): { { id, price, what } }             planes and missiles for coins, cheapest first
local Goals = require(script.Parent.Config.Goals)
local Kits = require(script.Parent.Config.Kits)
local Ops = require(script.Parent.Config.Ops)

export type Level = { level: number, into: number, need: number, stars: number }

local DAY = 86400
local Economy = {}

function Economy.day(t: number): number
	return math.floor(t / DAY)
end

function Economy.nextDay(t: number): number
	return (Economy.day(t) + 1) * DAY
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

local byId: { [string]: Kits.Cosmetic } = {}
for _, item in Kits.Cosmetics do
	byId[item.id] = item
end

function Economy.starsNeeded(id: string): number?
	local item: any = Kits.Planes[id] or byId[id]
	return if item then item.stars else nil
end

function Economy.missile(id: string): any
	return Kits.Missiles[id]
end

function Economy.price(id: string): number?
	local item: any = Kits.Planes[id] or Kits.Missiles[id]
	return if item and not item.stars then item.price else nil
end

function Economy.shelf(): { { id: string, price: number, what: string } }
	local out: { { id: string, price: number, what: string } } = {}
	for what, list in { plane = Kits.Planes, missile = Kits.Missiles } :: { [string]: any } do
		for id in list do
			local price = Economy.price(id)
			if price and price > 0 then
				table.insert(out, { id = id, price = price, what = what })
			end
		end
	end
	table.sort(out, function(a: any, b: any)
		return if a.price ~= b.price then a.price < b.price else a.id < b.id
	end)
	return out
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

-- One goal from each group, turning over by number so the same goal never comes up twice running (when there is a choice),
-- and never two that count the same thing. The last group goes first: it has the fewest to choose from.
local function pick(groups: { [string]: { Goals.GoalDef } }, slots: { string }, number: number, level: number): { Goals.GoalDef }
	local out: { Goals.GoalDef } = {}
	local counted: { [string]: boolean } = {}
	for i = #slots, 1, -1 do
		local allowed: { Goals.GoalDef } = {}
		for _, def in groups[slots[i]] do
			if level >= def.level then
				table.insert(allowed, def)
			end
		end
		if #allowed > 0 then
			local def = allowed[(number + i) % #allowed + 1]
			if counted[def.event] and #allowed > 2 then
				def = allowed[(number + i + 2) % #allowed + 1] -- two on: tomorrow's is the next one
			end
			counted[def.event] = true
			table.insert(out, 1, def)
		end
	end
	return out
end

function Economy.daily(day: number, level: number): { Goals.GoalDef }
	return pick(Goals.Daily, Goals.DailySlots, day, level)
end

local goals: { [string]: Goals.GoalDef } = {}
for _, group in Goals.Daily do
	for _, def in group do
		goals[def.id] = def
	end
end

function Economy.goal(id: string): Goals.GoalDef?
	return goals[id]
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
		if
			item.price > 0
			and item.price <= Kits.Picks.maxPrice
			and not item.vip
			and not item.earn
			and not item.stars
			and not owned[item.id]
		then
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

-- Missions ---------------------------------------------------------------------------------------------------------------------

type OpState = { stars: { number }, best: { number }, fails: { number }, step: { number } }
type Progress = { [string]: OpState }

Economy.OP_LEVELS = 3
Economy.opOrder = Ops.Order :: { string }

function Economy.newOp(): OpState
	return { stars = { 0, 0, 0 }, best = { 0, 0, 0 }, fails = { 0, 0, 0 }, step = { 0, 0, 0 } }
end

function Economy.operation(id: any): any
	return if type(id) == "string" then Ops.Operations[id] else nil
end

local function won(ops: Progress, id: string, level: number): boolean
	return ops[id] ~= nil and (ops[id].stars[level] or 0) > 0
end

function Economy.opOpen(ops: Progress, id: any, level: any): (boolean, string?)
	local op = Economy.operation(id)
	if not op or type(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > Economy.OP_LEVELS then
		return false, "Unknown mission"
	end
	if op.needs and not won(ops, id, 1) and not won(ops, op.needs.op, op.needs.level or 1) then
		return false, "Win " .. Ops.Operations[op.needs.op].name .. " first"
	end
	if level > 1 and not won(ops, id, level - 1) and not won(ops, id, level) then
		return false, "Win it on " .. Ops.Levels[level - 1].name .. " first"
	end
	return true, nil
end

function Economy.openOps(ops: Progress): { { id: string, level: number } }
	local out = {}
	for level = 1, Economy.OP_LEVELS do
		for _, id in Economy.opOrder do
			if Economy.opOpen(ops, id, level) then
				table.insert(out, { id = id, level = level })
			end
		end
	end
	return out
end

-- The first one never won, every mission on Easy before any on Hard; then the first with stars missing; then the first again
function Economy.nextOp(ops: Progress): (string, number)
	local open = Economy.openOps(ops)
	for _, want in { 1, 3 } do
		for _, at in open do
			if (if ops[at.id] then ops[at.id].stars[at.level] else 0) < want then
				return at.id, at.level
			end
		end
	end
	return open[1].id, open[1].level
end

function Economy.totalStars(ops: Progress): number
	local total = 0
	for id, op in ops do
		if Ops.Operations[id] then
			for _, n in op.stars do
				total += n
			end
		end
	end
	return total
end

-- What the medals read from the saved missions: set, never added up, so it is right for old saves and late ones too.
-- Won = with a best time. A star given for helping a little (`story`) counts as a star, not as beating anyone
function Economy.opStats(ops: Progress): { [string]: number }
	local stats: { [string]: number } =
		{ beatToystorm = 0, beatRubberduck = 0, beatBigbones = 0, legend = 0, allStars = Economy.totalStars(ops) }
	for id, event in { toystorm = "beatToystorm", rubberduck = "beatRubberduck", bigbones = "beatBigbones" } :: { [string]: string } do
		local op = ops[id]
		local bests: { number } = if op then op.best else {}
		for level, best in bests do
			if best > 0 then
				stats[event] += 1
				stats.legend += if level == 3 then 1 else 0
			end
		end
	end
	return stats
end

-- What a finished mission counts for goals and medals, for somebody who did enough. Also used for one flown before the save had loaded
function Economy.opEvents(result: any): { { event: string, amount: number } }
	local out = {}
	local function count(event: string, on: boolean?, amount: number?)
		if on then
			table.insert(out, { event = event, amount = amount or 1 })
		end
	end
	local won = result.success
	count("round", true)
	count("roundWin", won)
	count("mvp", result.mvp)
	count("op", true)
	count("golden", result.golden, result.toys)
	count("opWin", won)
	count("opStar", won, result.stars)
	count("opHard", won and result.level >= 2)
	count("opFriend", won and result.friend)
	return out
end

-- Gold Rush hides more toys, each worth less: `result.gold` = coins for those that were found
local GOLD_MOST = math.max(Ops.Golden.coins, Ops.TwistRules.gold.toys * Ops.TwistRules.gold.coins)

-- `was` = stars they had on this level, `flown` = missions finished before this one
function Economy.opPay(result: any, was: number, flown: number): ({ { reason: string, parts: number } }, number)
	local P, level: number = Ops.Pay, result.level
	local step: number = P.round
	local scale: number = Ops.Operations[result.id].pay
	local function round(coins: number): number
		return math.floor(coins / step + 0.5) * step
	end
	local win = P.win[level] :: number
	local stars = 0 :: number
	local first = 0 :: number
	local flewFor = 1 :: number
	if result.success then
		local new = math.max(0, result.stars - was)
		stars = P.star * result.stars + P.newStar * new
		if was == 0 then
			first = P.first[level]
		elseif new == 0 then
			win *= P.repeats
		end
	else
		local close = result.closeness or 0
		local least = win * P.repeats + P.star -- a one-star win with nothing new in it: failing never pays more
		win *= P.fail[1] + (P.fail[2] - P.fail[1]) * (if close == close then math.clamp(close, 0, 1) else 0)
		win = math.min(win, least)
		flewFor = if result.airtime then math.clamp(result.airtime / P.fullFrom, 0, 1) ^ 2 else 1 -- squared: in a straight line, losing Legend at once paid as much a minute as winning Easy
		win *= flewFor
	end
	local total: number = round((win + stars + first) * scale)
	stars = round(stars * scale)
	first = round(first * scale)
	local op: number = total - stars - first -- so the lines always add up
	if flown == 0 then
		op += math.max(0, P.firstEver - total)
	end
	local rows: { { reason: string, parts: number } } =
		{ { reason = "op", parts = op }, { reason = "stars", parts = stars }, { reason = "first", parts = first } }
	if result.golden then
		table.insert(rows, { reason = "golden", parts = math.floor(math.clamp(result.gold or Ops.Golden.coins, 0, GOLD_MOST) * flewFor + 0.5) })
	end
	for _, gift in P.gifts do
		if flown + 1 == gift.flown then
			table.insert(rows, { reason = "gift", parts = gift.coins })
		end
	end
	return rows, if result.success then P.xp.win[level] else math.floor(P.xp.fail * flewFor + 0.5)
end

return Economy
