--!nocheck
local H = require("../tools/harness")
local h = H.new({ side = "shared" })
local E, G, K, S =
	h.require("Shared/Economy"), h.require("Shared/Config/Goals"), h.require("Shared/Config/Kits"), h.require("Shared/Config/Shop")

-- calendar: Monday 29 December 2025 00:00 UTC
local monday = 1766966400
assert(os.date("!%A %H:%M", monday) == "Monday 00:00")
assert(E.day(monday) == E.day(monday - 1) + 1 and E.nextDay(monday - 1) == monday and E.nextDay(monday) == monday + 86400)

-- levels
assert(E.level(0).level == 1 and E.level(179).level == 1 and E.level(180).level == 2 and E.level(-5).level == 1)
assert(E.level(180).need == 242 and E.level(180 + 242).level == 3)
local top = 0
for n = 1, 49 do
	top += 180 + 62 * (n - 1)
end
assert(E.level(top - 1).level == 49 and E.level(top).level == 50 and E.level(top + 3199).stars == 0 and E.level(top + 3200).stars == 1)
assert(E.levelParts(0, 179) == 0 and E.levelParts(0, 180) == 25)
assert(E.levelParts(0, top) == 44 * 25 + 5 * 150 and E.levelParts(top, top + 6400) == 300)
-- the same XP in any number of steps pays the same
local pieces, xp = 0, 0
while xp < top + 5000 do
	pieces += E.levelParts(xp, xp + 137)
	xp += 137
end
assert(pieces == E.levelParts(0, xp), "split level-ups")

-- docs/OPS.md 9: prices, and what missions pay
assert(E.price("sprout") == 0 and E.price("dart") == 450 and E.price("rocket") == 0 and E.price("duck") == 150 and E.price("nope") == nil)
assert(E.price("saucer") == nil and E.starsNeeded("saucer") == 15 and E.starsNeeded("dart") == nil, "earned, never sold")
local cheapest = 0
for _, item in E.shelf() do
	assert(item.price >= cheapest and item.id ~= "saucer" and item.id ~= "sprout")
	cheapest = item.price
end
local function pay(result, was, flown)
	local rows, xp = E.opPay(result, was, flown)
	local total = 0
	for _, row in rows do
		assert(row.parts >= 0 and row.parts % 1 == 0, row.reason .. " " .. row.parts)
		total += row.parts
	end
	return total, xp
end
local O = h.require("Shared/Config/Ops")
assert(pay({ id = "toystorm", level = 1, success = true, stars = 1 }, 0, 0) == 200, "the first mission")
assert(pay({ id = "toystorm", level = 1, success = false, closeness = 0 }, 0, 0) == E.price("duck"), "the first missile, won or not")
assert(pay({ id = "toystorm", level = 1, success = true, stars = 2 }, 3, 9) == 140, "a repeat")
for id in O.Operations do
	for level = 1, 3 do
		local again = pay({ id = id, level = level, success = true, stars = 1 }, 3, 9)
		local low, high =
			pay({ id = id, level = level, success = false, closeness = 0 }, 3, 9),
			pay({ id = id, level = level, success = false, closeness = 1 }, 3, 9)
		assert(low > 0 and high >= 0.6 * again and high <= again, "failing pays well, never better than winning")
		for step = 0, 10 do -- at least 60% of what the same steps are worth in a win
			assert(pay({ id = id, level = level, success = false, closeness = step / 10 }, 3, 9) >= 0.6 * again * step / 10 - 3)
		end
		assert(pay({ id = id, level = level, success = false, closeness = 0 / 0 }, 3, 9) == low)
		assert(
			pay({ id = id, level = level, success = true, stars = 3 }, 0, 9)
				> pay({ id = id, level = level, success = true, stars = 3 }, 3, 9)
		)
	end
end
-- the first jet and the duck: after three wins (with 100 from the first flight, levels and medals), by mission five also when any two fail
for lost = 0, 31 do
	local ops, coins, flown, fails = {}, 0, 0, 0
	for i = 0, 4 do
		local won = not bit32.btest(lost, bit32.lshift(1, i))
		fails += won and 0 or 1
		local id, level = E.nextOp(ops)
		ops[id] = ops[id] or E.newOp()
		coins += pay({ id = id, level = level, success = won, stars = 1, closeness = 0.5 }, ops[id].stars[level], flown)
		ops[id].stars[level] = won and 1 or ops[id].stars[level]
		flown += 1
		if flown == 3 and fails == 0 then
			assert(coins + 125 >= E.price("talon") + E.price("duck"), "coins after three: " .. coins)
		end
	end
	assert(fails > 2 or coins >= E.price("talon") + E.price("duck"), "coins after five: " .. coins)
end
-- what opens what
do
	local ops = {}
	local function win(id, level, stars)
		ops[id] = ops[id] or E.newOp()
		ops[id].stars[level] = stars
	end
	local function next_()
		local id, level = E.nextOp(ops)
		return id .. level
	end
	assert(E.opOpen(ops, "toystorm", 1) and not E.opOpen(ops, "toystorm", 2) and next_() == "toystorm1")
	assert(
		select(2, E.opOpen(ops, "rubberduck", 1)) == "Win MIDNIGHT first"
			and select(2, E.opOpen(ops, "toystorm", 2)) == "Win it on Easy first"
	)
	for _, bad in { "nope", 5, {}, false } do
		assert(not E.opOpen(ops, bad, 1) and not E.opOpen(ops, "toystorm", type(bad) == "number" and bad or 1.5))
	end
	assert(not E.opOpen(ops, "toystorm", 0) and not E.opOpen(ops, "toystorm", 4) and not E.opOpen(ops, "toystorm", 0 / 0))
	win("bigbones", 1, 1) -- as a guest of a friend: counts, opens its own next level and nothing else
	assert(E.opOpen(ops, "bigbones", 2) and not E.opOpen(ops, "rubberduck", 1) and next_() == "toystorm1")
	win("toystorm", 1, 1)
	assert(E.opOpen(ops, "rubberduck", 1) and next_() == "rubberduck1")
	win("rubberduck", 1, 2)
	assert(next_() == "toystorm2" and E.totalStars(ops) == 4)
	for id in O.Operations do
		for level = 1, 3 do
			win(id, level, 3)
		end
	end
	assert(E.totalStars(ops) == 27 and next_() == "toystorm1" and #E.openOps(ops) == 9)
	win("toystorm", 3, 2)
	assert(next_() == "toystorm3", "stars missing")
end

-- goals: always one per group, legal for the level, and never the same twice running when there is a choice
for level = 1, 6 do
	local last = {}
	for day = 20000, 20200 do
		local list = E.daily(day, level)
		assert(#list == 3)
		for i, def in list do
			assert(def.level <= level)
			if i < 3 or level >= 3 then
				assert(def.id ~= last[i], def.id .. " two days running")
			end
			last[i] = def.id
		end
	end
end
assert(E.goal("m_op").target == 2 and E.goal("w_shot") == nil and E.goal("zzz") == nil)
-- every goal can be done in missions alone: these events hardly or never happen there
local BATTLE = {
	match = true,
	win = true,
	basePercent = true,
	jobWin = true,
	guardDown = true,
	ko = true,
	prize = true,
	streak3 = true,
	dodge = true,
	special = true,
}
for _, list in G.Daily do
	for _, def in list do
		assert(not BATTLE[def.event], def.id .. " needs a battle")
		assert(string.format(def.text, def.target) ~= "")
	end
end

-- docs/MISSIONS.md section 12: what an average match pays
do
	local function pay(jobs)
		local parts, xp = 6, 0 -- moments: 6
		for name, n in { finish = 1, win = 0.5, down = 14, assist = 6, toy = 3, smash = 15, basePercent = 8, jobWin = jobs } do
			local p, x = E.action(name)
			parts += p * n
			xp += x * n
		end
		return parts, xp
	end
	local parts, xp = pay(2)
	assert(parts == 117 and xp == 219, `average match {parts} {xp}`)
	parts, xp = pay(0)
	assert(parts == 105 and xp == 195, `stage 1 match {parts} {xp}`)
	assert(E.action("capture") == 0 and E.action("pass") == 0)
end

assert(E.masteryRank(29.9) == 0 and E.masteryRank(30) == 1 and E.masteryRank(1e6) == 5)
assert(E.bonus(120) == 12 and E.bonus(0) == 0)

-- criterion 37: Robux buys looks only, nothing is live, and the trophies stay earned
assert(#S.Products == 0, "everything we sell is bought once: a pass")
for key, p in S.Passes do
	assert(p.key == key and p.id == 0, p.key .. " is live without Syed's id")
	assert(#p.grants > 0 or key == "vip")
	for _, id in p.grants do
		local item = E.cosmetic(id)
		assert(item and not K.Planes[id] and not item.vip and not item.earn, p.key .. " grants " .. id)
		assert(id ~= "p_gold" and id ~= "d_crown", "trophies are never sold")
		assert(string.find(p.text, item.name, 1, true), p.key .. " must name " .. item.name)
	end
end
assert(K.Planes.mallard.name == "Puddle", "the Grumman Mallard is a real plane")
for _, medal in G.Medals do
	assert(S.Badges[medal.id] == 0, medal.id)
end
local vip = 0
for _, item in K.Cosmetics do
	vip += item.vip and 1 or 0
	assert(not item.vip or (item.id ~= "p_gold" and item.id ~= "d_crown"))
end
assert(vip == 6, "the VIP text says six looks")

-- level choices at 2, 4, 6, 8, 10, 15 ... 50
local expect = { [1] = 0, [2] = 1, [3] = 1, [4] = 2, [9] = 4, [10] = 5, [14] = 5, [15] = 6, [20] = 7, [50] = 13 }
for level, n in expect do
	assert(E.picks(level) == n, "picks at " .. level)
end
local owned, used = {}, 0
while true do
	local o = E.offer(1234 + used, owned, {})
	assert(table.concat(o, ",") == table.concat(E.offer(1234 + used, owned, {}), ","), "same input, same offer")
	if #o == 0 then
		break
	end
	for _, id in o do
		local item = E.cosmetic(id)
		assert(item.price > 0 and item.price <= 1200 and not item.vip and not item.earn and not owned[id])
	end
	assert(#o == 2 or used > 20)
	assert(o[1] ~= o[2])
	local kept = E.offer(99, owned, { o[1] })
	assert(kept[1] == o[1], "an open offer keeps what it had")
	owned[o[1]] = true
	used += 1
end
assert(used >= 13, "enough looks for every level choice, " .. used)

-- The three goals of a day never count the same thing, and none comes back the day after
for _, level in { 1, 5 } do
	local before = {}
	for day = 20000, 20400 do
		local kinds, today = {}, {}
		for _, def in E.daily(day, level) do
			assert(not kinds[def.event], "two goals of one kind on day " .. day)
			assert(not before[def.id], def.id .. " two days running, day " .. day)
			kinds[def.event], today[def.id] = true, true
		end
		before = today
	end
end
print("economy ok")
