--!nocheck
local H = require("../tools/harness")
local h = H.new({ side = "shared" })
local E, G, K, S = h.require("Shared/Economy"), h.require("Shared/Config/Goals"), h.require("Shared/Config/Kits"), h.require("Shared/Config/Shop")

-- calendar: Monday 29 December 2025 00:00 UTC
local monday = 1766966400
assert(os.date("!%A %H:%M", monday) == "Monday 00:00")
assert(E.day(monday) == E.day(monday - 1) + 1 and E.nextDay(monday - 1) == monday and E.nextDay(monday) == monday + 86400)
assert(E.week(monday) == E.week(monday - 1) + 1 and E.nextWeek(monday - 1) == monday and E.nextWeek(monday) == monday + 7 * 86400)
for d = 1, 6 do
	assert(E.week(monday + d * 86400) == E.week(monday))
end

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

-- kits: DESIGN section 10
local totals = { sprout = 0, dart = 450, bumble = 450, loop = 1260, comet = 2340, mallard = 3600 }
for id, total in totals do
	assert(E.kitTotal(id) == total, id)
end
assert(E.pieceCost("dart", 0) == 40 and E.pieceCost("dart", 7) == 80 and E.pieceCost("dart", 8) == nil)
assert(E.pieceCost("sprout", 0) == nil and E.pieceCost("nope", 0) == nil)

-- criterion 38: second plane in about three ordinary matches, losing half, with the tutorial and one easy goal
do
	local parts, at = G.TutorialReward, 0
	local level = 0
	for match = 1, 6 do
		local before = level
		level += 200
		parts += 30 + (match % 2) * 30 + 60 + E.levelParts(before, level) + (match == 1 and G.FirstWin or 0)
		if at == 0 and parts >= 450 then
			at = match
		end
	end
	assert(at >= 2 and at <= 4, "second plane at match " .. at)
end

-- goals: always one per group, legal for the level, and never the same twice running when there is a choice
for level = 1, 6 do
	local last = {}
	for day = 20000, 20200 do
		local list = E.daily(day, level)
		assert(#list == 3)
		for i, def in list do
			assert(def.level <= level and def.id:sub(1, 2) ~= "w_")
			if i < 3 or level >= 3 then
				assert(def.id ~= last[i], def.id .. " two days running")
			end
			last[i] = def.id
		end
		local week = E.weekly(day, level)
		assert(#week == 3 and week[1].id:sub(1, 2) == "w_")
	end
end
assert(E.goal("w_down").target == 50 and E.goal("zzz") == nil)

-- streak
local function streak(last, today, n, ready, new, parts)
	local a, b, c = E.streak(last, today, n)
	assert(a == ready and b == new and c == parts, `streak {last} {today} {n}: {a} {b} {c}`)
end
streak(0, 100, 0, true, 1, 30) -- first ever
streak(100, 100, 1, false, 1, 30) -- same day
streak(100, 99, 1, false, 1, 30) -- clock went back
streak(100, 101, 1, true, 2, 40)
streak(100, 102, 4, true, 5, 80) -- one missed day is forgiven
streak(100, 103, 6, true, 3, 50) -- longer: three back, not zero
streak(100, 200, 2, true, 1, 30)
streak(100, 101, 6, true, 7, 200)
streak(100, 101, 7, true, 8, 30) -- the ladder starts again, the count goes on

assert(E.masteryRank(29.9) == 0 and E.masteryRank(30) == 1 and E.masteryRank(1e6) == 5)
assert(E.bonus(120) == 12 and E.bonus(0) == 0)

-- criterion 37: Robux buys looks only, nothing is live, and the trophies stay earned
for _, p in S.Products do
	assert(p.id == 0, p.key .. " is live without Syed's id")
	assert(#p.grants > 0)
	for _, id in p.grants do
		local item = E.cosmetic(id)
		assert(item and not K.Planes[id] and not item.vip, p.key .. " grants " .. id)
		assert(id ~= "p_gold" and id ~= "d_crown", "trophies are never sold")
		assert(string.find(p.text, item.name, 1, true), p.key .. " must name " .. item.name)
	end
end
for _, p in S.Passes do
	assert(p.id == 0)
end
for _, medal in G.Medals do
	assert(S.Badges[medal.id] == 0, medal.id)
end
local vip = 0
for _, item in K.Cosmetics do
	vip += item.vip and 1 or 0
	assert(not item.vip or (item.id ~= "p_gold" and item.id ~= "d_crown"))
end
assert(vip == 6, "the VIP text says six looks")
print("economy ok")
