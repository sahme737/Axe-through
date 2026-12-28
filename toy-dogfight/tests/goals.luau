--!nocheck
local D = require("./lib/data")
local monday = 1766966400 -- 29 December 2025 00:00 UTC

local function goal(s, p, id)
	for _, g in s.Profile.view(p).goals do
		if g.id == id then
			return g
		end
	end
end
local function finishDaily(s, p, how)
	for i, g in s.Profile.get(p).daily do
		if i <= how then
			g.progress = s.Economy.goal(g.id).target
		end
	end
end

-- 1. Counting, claiming once, the bonus for all three
do
	local s = D.server({ epoch = monday + 3600 })
	local ann = s.join("Ann", 1)
	s.slots[3] = ann
	local d = s.Profile.get(ann)
	for _, bad in { 0 / 0, 1 / 0, -3, "x", {} } do
		s.Goals.count(3, "down", bad)
	end
	s.Goals.count(3, "nonsense")
	s.Goals.count(3, "match")
	s.Goals.count(4, "down") -- a bot
	assert(next(d.stats) == nil)
	s.Goals.count(3, "down", 3)
	s.Goals.count(3, "down")
	assert(d.stats.down == 4 and d.medals.firstDown and not d.medals.down100 and d.parts == 10)
	for _, state in d.daily do
		assert(not s.act(ann, "ClaimGoal", { id = state.id }).ok, "claimed too early")
	end
	s.wait(5)
	finishDaily(s, ann, 3)
	local total, before = 0, d.parts
	for _, state in d.daily do
		local r = s.act(ann, "ClaimGoal", { id = state.id })
		assert(r.ok and not s.act(ann, "ClaimGoal", { id = state.id }).ok, "claimed twice")
		total += r.parts + r.bonus
		s.wait(2)
	end
	assert(total == 40 + 60 + 90 + 40 and d.parts == before + total)
	assert(goal(s, ann, d.daily[1].id).claimed and not s.act(ann, "ClaimGoal", { id = "w_shot" }).ok)
	s.quietCheck()
end

-- 2. Midnight while playing: finished goals are paid, new ones start, and a clock that jumps back changes nothing
do
	local s = D.server({ epoch = monday + 2 * 86400 - 60 }) -- Tuesday 23:59
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	local old = d.daily[1].id
	finishDaily(s, ann, 2)
	assert(s.act(ann, "ClaimGoal", { id = old }).ok)
	local gift = s.act(ann, "ClaimDaily")
	assert(gift.ok and gift.parts == 30 and gift.streak == 1 and not s.act(ann, "ClaimDaily").ok)
	assert(d.parts == 70)
	d.weekly[1].progress = 5
	s.wait(70)
	assert(d.parts == 130, "unclaimed finished goal paid once, " .. d.parts)
	assert(d.daily[1].id ~= old and d.daily[1].progress == 0 and not d.dailyBonus and d.weekly[1].progress == 5)
	assert(s.Profile.view(ann).dailyReady)
	s.wait(5)
	assert(d.parts == 130)
	gift = s.act(ann, "ClaimDaily")
	assert(gift.parts == 40 and gift.streak == 2)
	local parts, today = d.parts, d.daily[1].id
	s.h.epoch -= 86400
	s.wait(5)
	assert(d.daily[1].id == today and not s.act(ann, "ClaimDaily").ok and d.parts == parts, "clock went back")
	s.quietCheck()
end

-- 3. Sunday midnight: the week turns with the day
do
	local s = D.server({ epoch = monday - 30 })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	for _, w in d.weekly do
		w.progress = s.Economy.goal(w.id).target
	end
	s.wait(40)
	assert(d.parts == 200 + 250 + 300 + 250 and d.weekly[1].progress == 0)
	assert(s.Profile.view(ann).weekResetAt == monday + 7 * 86400)
	s.quietCheck()
end

-- 4. Away for weeks: finished goals wait in the save and are paid at the next visit, once
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	finishDaily(s, ann, 3)
	s.h.removePlayer(ann)
	s.wait(2)
	for _ = 1, 2 do
		s = D.server({ cloud = cloud, epoch = monday + 20 * 86400 })
		ann = s.join("Ann", 1)
		assert(s.Profile.get(ann).parts == 40 + 60 + 90 + 40)
		s.h.removePlayer(ann)
		s.wait(2)
	end
	s.quietCheck()
end

-- 5. Mastery, medals across a match, badge only when an id exists, kits
do
	local s = D.server({ epoch = monday })
	s.Config.Badges.firstDown = 777
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	s.Profile.finishMatch(ann, { eligible = true, won = false, mvp = false, score = 4350, planeId = "sprout" })
	assert(d.stats.mastery_sprout == 29 and d.stats.score == 4350)
	s.state:SetAttribute("MatchId", 2)
	local before = d.parts
	local sum = s.Profile.finishMatch(ann, { eligible = false, won = false, mvp = false, score = 150, planeId = "sprout" })
	assert(d.stats.mastery_sprout == 30 and d.parts == before + 60 and sum.parts == 60)
	s.Goals.countFor(ann, "down")
	s.wait(1)
	assert(s.badges["1/777"])
	-- build the Dart
	s.Profile.grant(ann, "test", 450 - d.parts, 0)
	d.parts = 450
	for i = 1, 8 do
		assert(not s.act(ann, "Equip", { slot = "Plane", id = "dart" }).ok)
		local r = s.act(ann, "BuildPiece", { planeId = "dart" })
		assert(r.ok and r.pieces == i and r.total == 8 and r.finished == (i == 8), r.error)
		s.wait(1)
	end
	assert(d.parts == 0 and d.owned.dart and not s.act(ann, "BuildPiece", { planeId = "dart" }).ok)
	assert(not s.act(ann, "BuildPiece", { planeId = "loop" }).ok and not s.act(ann, "BuildPiece", { planeId = "sprout" }).ok)
	local told
	s.Kits.onChange(function(p)
		told = p
	end)
	assert(s.act(ann, "Equip", { slot = "Plane", id = "dart" }).ok and told == ann and s.Kits.equipped(ann).Plane == "dart")
	assert(not s.act(ann, "Equip", { slot = "Trail", id = "p_classic" }).ok and not s.act(ann, "Equip", { slot = "owned", id = "dart" }).ok)
	s.quietCheck()
end

-- 6. Analytics: the first-session funnel once each and in order, one economy event per reason, under the limit
do
	local cloud = D.cloud()
	cloud.latency = 1
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1, 0.2)
	s.h.fire(ann, "Play") -- before the save has loaded
	s.wait(4)
	for _ = 1, 20 do
		s.Analytics.step(ann, "hit")
		s.Profile.reward(ann, "down", 4, 12)
	end
	s.Goals.countFor(ann, "basePercent", 0.4) -- not a whole percent yet
	s.Goals.countFor(ann, "smash")
	s.Goals.countFor(ann, "battery", 3)
	s.Goals.countFor(ann, "basePercent", 2)
	s.Goals.countFor(ann, "capture") -- gone: ignored
	assert(s.Profile.get(ann).stats.battery == 3 and s.Profile.get(ann).stats.basePercent == 2 and not s.Profile.get(ann).stats.capture)
	s.Profile.finishMatch(ann, { eligible = true, won = true, mvp = false, score = 500, planeId = "sprout" })
	assert(s.act(ann, "BuildPiece", { planeId = "dart" }).ok)
	s.state:SetAttribute("MatchId", 2)
	s.Profile.reward(ann, "down", 4, 12)
	local steps = {}
	for _, e in s.log do
		if e.kind == "step" then
			table.insert(steps, e.n)
		end
	end
	assert(table.concat(steps, ",") == "1,2,3,4", table.concat(steps, ","))
	local firsts = {}
	for _, e in s.log do
		if e.name == "First" then
			table.insert(firsts, e.fields.CustomField01 .. "/" .. e.value)
		end
	end
	assert(
		table.concat(firsts, ",") == "Step - hit/0,Step - smash/0,Step - battery/0,Step - baseHit/0,Step - piece/1",
		table.concat(firsts, ",")
	)
	assert(s.count("economy", "sku", "down") == 1 and s.count("economy", "sku", "kit_dart") == 1)
	-- sources minus sinks is exactly the balance, once this match's earnings are flushed
	s.Profile.flushLog(ann)
	local net = 0
	for _, e in s.log do
		if e.kind == "economy" then
			net += e.flow == "Source" and e.amount or -e.amount
		end
	end
	assert(net == s.Profile.get(ann).parts, "analytics balance " .. net)
	s.wait(61)
	local n = #s.log
	for _ = 1, 1000 do
		s.Analytics.event(ann, "Spam")
	end
	assert(#s.log - n <= 140 * 0.7 + 1, "rate limit")
	s.quietCheck()
end
print("goals ok")
