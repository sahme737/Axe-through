--!nocheck
-- docs/OPS.md, saving side: buying whole planes and missiles, mission progress and pay, stars, old saves with pieces.
local D = require("./lib/data")
local monday = 1766966400

local function mission(s, id, mode)
	s.state:SetAttribute("MatchId", id)
	s.state:SetAttribute("Mode", mode or "Op")
	s.state:SetAttribute("Phase", "Playing")
end
local function result(extra)
	local r = {
		id = "toystorm",
		level = 1,
		success = true,
		stars = 1,
		seconds = 200,
		step = 3,
		closeness = 1,
		mvp = false,
		score = 0,
		planeId = "sprout",
	}
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end
local function has(unlocks, kind, id)
	for _, u in unlocks do
		if u.kind == kind and u.id == id then
			return u
		end
	end
end
local function row(sum, name)
	for _, r in sum.rows do
		if r.reason == name then
			return r.parts
		end
	end
end

-- 1. A first mission from start to end: pay, unlocks, next one, once only
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	local d, view = s.Profile.get(ann), s.Profile.view(ann)
	assert(view.nextOp == "toystorm" and view.nextLevel == 1 and view.opsWon == 0 and view.opStars == 0 and next(view.ops) == nil)
	assert(s.Profile.opOpen(ann, "toystorm", 1) and not s.Profile.opOpen(ann, "rubberduck", 1) and not s.Profile.opOpen(ann, "toystorm", 2))
	mission(s, 2)
	assert(s.Profile.reward(ann, "down", 2, 5) == 0 and s.Profile.reward(ann, "golden", 50, 0) == 0, "a mission pays at the end")
	d.parts, d.stats.down = 0, 5
	d.medals = { firstOp = true, firstDown = true, winToystorm = true, golden1 = true }
	local r = s.Profile.finishOp(ann, result({ stars = 2, golden = true }))
	local sum = r.rewards
	assert(
		r.stars == 2
			and row(sum, "golden") == 50
			and not row(sum, "actions")
			and row(sum, "stars") == 40
			and row(sum, "first") == 40
			and row(sum, "op") == 140,
		"won"
	)
	assert(sum.levelBefore == 1 and sum.levelAfter == 2 and row(sum, "level") == 25 and d.parts == 140 + 40 + 40 + 50 + 25)
	assert(r.wasStars == 0 and r.newStars == 2 and r.newBest and r.best == 200 and r.nextId == "rubberduck" and r.nextLevel == 1)
	assert(
		has(r.unlocks, "op", "rubberduck")
			and has(r.unlocks, "level", "toystorm").level == 2
			and has(r.unlocks, "afford", "duck").price == 150
	)
	assert(not has(r.unlocks, "afford", "dart") and not has(r.unlocks, "op", "bigbones"))
	local parts = d.parts
	assert(s.Profile.finishOp(ann, result({ stars = 3 })) == r and d.parts == parts and d.ops.toystorm.stars[1] == 2, "paid twice")
	assert(d.stats.opWin == 1 and d.stats.opStar == 2 and d.stats.op == 1 and d.stats.round == 1 and not d.stats.match and not d.stats.win)
	view = s.Profile.view(ann)
	assert(view.ops.toystorm.stars == 2 and view.ops.toystorm.best == 200 and view.ops.toystorm.level == 1 and view.opsWon == 1)
	-- worse again: nothing gets worse; better: only what is new is paid
	mission(s, 3)
	r = s.Profile.finishOp(ann, result({ stars = 1, seconds = 250 }))
	assert(
		r.wasStars == 2
			and r.newStars == 0
			and not r.newBest
			and r.best == 200
			and row(r.rewards, "op") == 120
			and row(r.rewards, "stars") == 10
	)
	mission(s, 4)
	r = s.Profile.finishOp(ann, result({ stars = 3, seconds = 150 }))
	assert(r.newStars == 1 and r.newBest and r.best == 150 and row(r.rewards, "stars") == 40 and not row(r.rewards, "first"))
	assert(row(r.rewards, "gift") == 375, "the third mission")
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday })
	ann = s.join("Ann", 1)
	view = s.Profile.view(ann)
	assert(view.ops.toystorm.stars == 3 and view.ops.toystorm.best == 150 and view.nextOp == "rubberduck" and view.opsWon == 3)
	s.quietCheck()
end

-- 2. Failing: pays, counts for the help, never touches stars; a win wipes the count
do
	local s = D.server({ epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	mission(s, 2)
	local r = s.Profile.finishOp(ann, result({ success = false, stars = 3, step = 2, closeness = 0.3 }))
	assert(row(r.rewards, "op") == 150 and has(r.unlocks, "afford", "duck") and not row(r.rewards, "stars"), "the duck, won or not")
	assert(r.best == 0 and not r.newBest and r.nextId == "toystorm" and d.ops.toystorm.stars[1] == 0 and not d.stats.opWin)
	local fails, step = s.Profile.opHelp(ann, "toystorm", 1)
	assert(fails == 1 and step == 2 and s.Profile.opHelp(ann, "toystorm", 2) == 0 and s.Profile.opHelp(ann, "nope", 9) == 0)
	mission(s, 3)
	s.Profile.finishOp(ann, result({ success = false, step = 1, closeness = 0 }))
	fails, step = s.Profile.opHelp(ann, "toystorm", 1)
	assert(fails == 2 and step == 2, "the furthest of them")
	assert(s.Profile.view(ann).ops.toystorm.fails[1] == 2)
	mission(s, 4)
	s.Profile.finishOp(ann, result())
	fails, step = s.Profile.opHelp(ann, "toystorm", 1)
	assert(fails == 0 and step == 0)
	-- did nothing at all, bad numbers, unknown mission
	mission(s, 5)
	local parts = d.parts
	r = s.Profile.finishOp(ann, result({ level = 2, eligible = false, stars = 3 }))
	assert(d.parts == parts and #r.unlocks == 0 and d.ops.toystorm.stars[2] == 0 and d.stats.op == 3)
	mission(s, 6)
	r = s.Profile.finishOp(ann, result({ seconds = 0 / 0, score = 1 / 0, closeness = 0 / 0, stars = 99 }))
	assert(d.ops.toystorm.stars[1] == 3 and d.ops.toystorm.best[1] == 200 and d.parts == d.parts)
	mission(s, 7)
	parts = d.parts
	for _, bad in { { id = "nope" }, { level = 4 }, { level = 0 } } do
		assert(#s.Profile.finishOp(ann, result(bad)).rewards.rows == 0 and d.parts == parts)
	end
	s.quietCheck()
end

-- 3. A battle and a mission after each other; friends bonus; MVP is an honour
do
	local s = D.server({ epoch = monday })
	local ann = s.join("Ann", 1)
	s.friends["1-2"] = true
	s.join("Bob", 2)
	mission(s, 2)
	local r = s.Profile.finishOp(ann, result({ mvp = true }))
	assert(row(r.rewards, "friends") == 20 and not row(r.rewards, "mvp") and s.Profile.get(ann).stats.mvp == 1)
	mission(s, 3, "Battle")
	assert(s.Profile.reward(ann, "down", 2, 5) == 2)
	local sum = s.Profile.finishMatch(ann, { eligible = true, won = true, mvp = true, score = 0, planeId = "sprout" })
	assert(row(sum, "finish") == 30 and row(sum, "win") == 30 and not row(sum, "mvp") and s.Profile.get(ann).stats.round == 2)
	s.quietCheck()
end

-- 4. Flown while the save was not loaded: the stars, the first win and the bonus land in the real one, no double pay
do
	local function play(known)
		local cloud = D.cloud()
		D.put(cloud, 1, {
			v = 4,
			data = {
				parts = 1000,
				stats = known and { op = 9, round = 9 } or {},
				ops = known and { toystorm = { stars = { 3, 0, 0 }, best = { 100, 0, 0 } } } or {},
			},
		})
		cloud.fail = "before"
		local s = D.server({ cloud = cloud, epoch = monday })
		local ann = s.join("Ann", 1, 12)
		assert(s.Profile.status(ann) == "temporary")
		mission(s, 2)
		local r = s.Profile.finishOp(ann, result({ stars = 2 }))
		assert(not has(r.unlocks, "afford", "duck") and r.nextId == "rubberduck")
		cloud.fail = nil
		s.wait(40)
		assert(s.Profile.status(ann) == "ready")
		s.quietCheck()
		return s.Profile.get(ann), s, ann
	end
	local d = play(false)
	-- 140 + 2 x 10 + 2 x 10 + 40, level 2 (25), and the medal for the first win (20)
	assert(
		d.parts == 1000 + 220 + 25 + 20 + 10 and d.ops.toystorm.stars[1] == 2 and d.stats.op == 1 and d.stats.opWin == 1,
		"late " .. d.parts
	)
	assert(d.owned.h_teacup and d.medals.firstOp, "2 stars: the hat is there at once, not at the next visit")
	d = play(true)
	assert(
		d.parts == 1000 + 140 + 25 + 20 + 10 and d.ops.toystorm.stars[1] == 3 and d.ops.toystorm.best[1] == 100 and d.stats.op == 10,
		"known " .. d.parts
	)
end

-- 5. Whole planes and missiles
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	assert(s.Kits.equipped(ann).Missile == "rocket" and s.Profile.view(ann).owned.rocket and not s.Profile.view(ann).owned.duck)
	assert(
		not s.act(ann, "Equip", { slot = "Missile", id = "duck" }).ok
			and s.act(ann, "BuyMissile", { id = "duck" }).error == "Not enough coins yet"
	)
	s.Profile.grant(ann, "test", 2000, 0)
	local r = s.act(ann, "BuyMissile", { id = "duck" })
	assert(r.ok and r.id == "duck" and r.parts == 1850 and d.parts == 1850 and s.Profile.view(ann).owned.duck)
	s.wait(4)
	for _, bad in { "duck", "rocket", "dart", "nope", 5, {} } do
		assert(not s.act(ann, "BuyMissile", { id = bad }).ok)
		s.wait(1)
	end
	assert(s.act(ann, "BuyPlane", { id = "talon" }).parts == 850)
	s.wait(4)
	for _, bad in { "talon", "sprout", "duck", "manta", 0 / 0 } do
		assert(not s.act(ann, "BuyPlane", { id = bad }).ok)
		s.wait(1)
	end
	d.parts = 1e6
	assert(string.find(s.act(ann, "BuyPlane", { id = "saucer" }).error, "15 stars") and not s.act(ann, "BuyPiece", { id = "dart" }).ok)
	assert(
		d.parts == 1e6
			and not s.act(ann, "Equip", { slot = "Missile", id = "talon" }).ok
			and not s.act(ann, "Equip", { slot = "Plane", id = "duck" }).ok
	)
	assert(s.act(ann, "Equip", { slot = "Missile", id = "duck" }).ok and s.act(ann, "Equip", { slot = "Plane", id = "talon" }).ok)
	assert(s.count("custom", "name", "Bought") == 2 and s.count("custom", "name", "First") == 1 and s.count("economy", "sku", "duck") == 1)
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday })
	ann = s.join("Ann", 1)
	assert(s.Kits.equipped(ann).Missile == "duck" and s.Kits.equipped(ann).Plane == "talon")
	s.quietCheck()
end

-- 6. The Saucer and the hats: at their number of stars, once, also when it was reached before they existed
do
	local cloud = D.cloud()
	local full = { stars = { 3, 3, 0 }, best = { 9, 9, 0 }, fails = { 0, 0, 0 }, step = { 0, 0, 0 } }
	D.put(cloud, 1, { v = 4, data = { ops = { toystorm = full, rubberduck = full, bigbones = { stars = { 2, 0, 0 } } } } })
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	assert(s.Profile.view(ann).opStars == 14 and not d.owned.saucer)
	for _, item in s.KitsConfig.Cosmetics do
		if item.stars then
			assert((d.owned[item.id] == true) == (item.stars <= 14), item.id)
			assert(not s.act(ann, "BuyCosmetic", { id = item.id }).ok)
			s.wait(1)
		end
	end
	mission(s, 2)
	local r = s.Profile.finishOp(ann, result({ id = "bigbones", stars = 3 }))
	assert(has(r.unlocks, "plane", "saucer") and d.owned.saucer and s.act(ann, "Equip", { slot = "Plane", id = "saucer" }).ok)
	mission(s, 3)
	assert(not has(s.Profile.finishOp(ann, result({ id = "bigbones", level = 2, stars = 3 })).unlocks, "plane", "saucer"))
	s.quietCheck()
end

-- 6b. Hats: on the last star they need, worn, kept; no money, pick or robot ever gets one, nor the Saucer
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	s.Profile.grant(ann, "test", 100000, 100000) -- rich, high level, no stars
	s.Profile.grant(ann, "test", 100000, 100000)
	local parts, hats, everything = d.parts, 0, {}
	assert(s.Kits.equipped(ann).Hat == "h_none")
	for _, item in s.KitsConfig.Cosmetics do
		if item.stars then
			hats += 1
			for _, name in { "BuyCosmetic", "BuyPlane", "BuyMissile", "PickLook" } do
				assert(not s.act(ann, name, { id = item.id }).ok, name .. " " .. item.id)
			end
			assert(not s.act(ann, "Equip", { slot = "Hat", id = item.id }).ok)
			assert(item.slot == "Hat" and item.earn and item.level > 12, item.id .. ": robots wear looks up to level 12")
			s.wait(4)
		end
	end
	assert(hats == 8 and d.parts == parts and parts >= 200000)
	assert(not s.act(ann, "BuyPlane", { id = "saucer" }).ok and not s.act(ann, "TryPlane", { planeId = "saucer" }).ok and d.parts == parts)
	assert(not table.find(s.h.require("Shared/Config/Match").BotPlanes, "saucer"))
	for _ = 1, 60 do -- every look a pick could ever give
		local offer = s.Economy.offer(7, everything, {})
		for _, id in offer do
			assert(not s.Economy.starsNeeded(id), "offered " .. id)
			everything[id] = true
		end
	end
	mission(s, 2)
	local r = s.Profile.finishOp(ann, result({ stars = 1 }))
	assert(not has(r.unlocks, "look", "h_teacup") and not d.owned.h_teacup)
	mission(s, 3)
	r = s.Profile.finishOp(ann, result({ stars = 3 }))
	assert(has(r.unlocks, "look", "h_teacup") and not has(r.unlocks, "look", "h_cone"))
	assert(s.act(ann, "Equip", { slot = "Hat", id = "h_teacup" }).ok and not s.act(ann, "Equip", { slot = "Decal", id = "h_teacup" }).ok)
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday })
	assert(s.Kits.equipped(s.join("Ann", 1)).Hat == "h_teacup")
	s.quietCheck()
end

-- 6c. A fail pays by the time flown, squared (half of it: a quarter), or losing at once would pay best; leaving `airtime` out pays in full; a win never minds
do
	local E = D.server({}).Economy
	local function pay(airtime, success)
		local rows, xp =
			E.opPay({ id = "toystorm", level = 1, success = success == true, stars = 1, closeness = 1, airtime = airtime }, 3, 9)
		return rows[1].parts, xp
	end
	local full, xp = pay(nil)
	assert(
		full > 100
			and pay(120) == full
			and pay(999) == full
			and pay(0) == 0
			and pay(-5) == 0
			and pay(60) < full * 0.3
			and pay(60) > full * 0.2
	)
	assert(select(2, pay(60)) == xp / 4 and pay(1, true) == pay(nil, true))
end

-- 6d. The golden toy is its own row, on a fail by the time flown. `story`: a won mission counts with one star, nothing else moves
do
	local s = D.server({ epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	local function golden(id, extra)
		mission(s, id)
		extra.golden = true
		return row(s.Profile.finishOp(ann, result(extra)).rewards, "golden") or 0
	end
	assert(golden(2, { success = false, airtime = 0 }) == 0 and golden(3, { success = false, airtime = 60 }) == 13)
	assert(golden(4, { success = false, airtime = 500 }) == 50 and golden(5, { airtime = 10 }) == 50)
	assert(golden(6, { eligible = false }) == 0)

	local ben = s.join("Ben", 2)
	d = s.Profile.get(ben)
	mission(s, 7)
	local r = s.Profile.finishOp(ben, result({ eligible = false, story = true, success = false, stars = 3, golden = true }))
	assert(r.stars == 0 and #r.rewards.rows == 0 and #r.unlocks == 0 and s.Profile.opHelp(ben, "toystorm", 1) == 0, "lost: nothing")
	mission(s, 8)
	r = s.Profile.finishOp(ben, result({ eligible = false, story = true, stars = 3, golden = true }))
	assert(r.stars == 1 and r.newStars == 1 and r.best == 0 and not r.newBest and #r.rewards.rows == 0 and r.nextId == "rubberduck")
	assert(has(r.unlocks, "op", "rubberduck") and has(r.unlocks, "level", "toystorm") and s.Profile.opOpen(ben, "rubberduck", 1))
	assert(d.parts == 0 and d.xp == 0 and d.ops.toystorm.best[1] == 0 and (d.stats.op or 0) == 0 and (d.stats.opWin or 0) == 0)
	-- the first win they really fly pays like a first win; a story after that takes nothing away
	mission(s, 9)
	r = s.Profile.finishOp(ben, result())
	assert(row(r.rewards, "first") == 40 and r.wasStars == 1 and r.newStars == 0 and d.ops.toystorm.best[1] == 200)
	mission(s, 10)
	s.Profile.finishOp(ben, result({ stars = 3, seconds = 100 }))
	mission(s, 11)
	r = s.Profile.finishOp(ben, result({ eligible = false, story = true }))
	assert(r.stars == 1 and r.newStars == 0 and d.ops.toystorm.stars[1] == 3 and d.ops.toystorm.best[1] == 100)
	-- eligible wins over story
	mission(s, 12)
	r = s.Profile.finishOp(ben, result({ story = true, stars = 2 }))
	assert(r.stars == 2 and #r.rewards.rows > 0)
	s.quietCheck()

	local function late(extra)
		local cloud = D.cloud()
		D.put(cloud, 1, { v = 4, data = { parts = 1000 } })
		cloud.fail = "before"
		local t = D.server({ cloud = cloud, epoch = monday })
		local cat = t.join("Cat", 1, 12)
		assert(t.Profile.status(cat) == "temporary")
		mission(t, 2)
		local answer = t.Profile.finishOp(cat, result(extra))
		cloud.fail = nil
		t.wait(40)
		assert(t.Profile.status(cat) == "ready")
		t.quietCheck()
		return t.Profile.get(cat), answer, t, cat
	end
	local got, answer, t, cat = late({ eligible = false, story = true, stars = 3 })
	assert(
		answer.stars == 1 and got.ops.toystorm.stars[1] == 1 and got.ops.toystorm.best[1] == 0 and t.Profile.opOpen(cat, "rubberduck", 1)
	)
	assert(got.parts == 1000 and got.xp == 0 and (got.stats.op or 0) == 0 and (got.stats.opWin or 0) == 0, "late story")
	local plain = late({}).parts
	assert(late({ golden = true }).parts == plain + 50 + 10, "late golden, once, and its medal")
end

-- 6e. Mission medals (badges): who was beaten, Legend, stars, golden toy, a friend flying too, pilots
do
	local s = D.server({ epoch = monday })
	for _, id in { "winToystorm", "winRubberduck", "winBigbones", "legend1", "golden1", "pilots10", "stars15", "stars27", "friends1" } do
		assert(s.Config.Badges[id] == 0, id)
		s.Config.Badges[id] = 500 + #id
	end
	s.friends["1-2"] = true
	local ann, ben = s.join("Ann", 1), s.join("Ben", 2)
	s.wait(2)
	local d, turn = s.Profile.get(ann), 1
	local function fly(extra)
		turn += 1
		mission(s, turn)
		s.Profile.finishOp(ann, result(extra))
		return d.medals
	end
	assert(not fly({ success = false }).winToystorm and not fly({ success = false, golden = true, eligible = false }).golden1)
	assert(not fly({ eligible = false, story = true }).winToystorm, "a star for helping a little beats nobody")
	assert(fly({ success = false, golden = true }).golden1 and not d.medals.friends1)
	assert(fly({}).winToystorm and not d.medals.friends1 and not d.medals.legend1, "a friend who only watches")
	s.slots[3] = ben
	assert(not fly({ success = false }).friends1 and fly({}).friends1)
	assert(fly({ id = "rubberduck", level = 3, stars = 3 }).winRubberduck and d.medals.legend1 and not d.medals.winBigbones)
	for level = 1, 3 do
		fly({ level = level, stars = 3 })
	end
	assert(not d.medals.stars15)
	assert(fly({ id = "bigbones", stars = 3 }).winBigbones and d.medals.stars15 and d.stats.allStars == 15)
	for _, more in { { "rubberduck", 1 }, { "rubberduck", 2 }, { "bigbones", 2 } } do
		fly({ id = more[1], level = more[2], stars = 3 })
	end
	assert(not d.medals.stars27 and fly({ id = "bigbones", level = 3, stars = 3 }).stars27 and d.stats.allStars == 27)
	s.Goals.countFor(ann, "pilot", 9)
	assert(not d.medals.pilots10)
	s.Goals.countFor(ann, "pilot")
	assert(d.medals.pilots10)
	s.Goals.countFor(ann, "golden", 5)
	assert(d.stats.golden == 1, "only finishOp counts it")
	s.wait(1)
	assert(s.badges["1/511"] and s.badges["1/508"])

	-- flown before the save had loaded: nothing is missing afterwards
	local cloud = D.cloud()
	D.put(cloud, 1, { v = 4, data = { parts = 0 } })
	cloud.fail = "before"
	s = D.server({ cloud = cloud, epoch = monday })
	s.friends["1-2"] = true
	ann, ben = s.join("Ann", 1, 12), s.join("Ben", 2, 1)
	s.slots[1], s.slots[3] = ann, ben
	mission(s, 2)
	s.Profile.finishOp(ann, result({ level = 3, golden = true, mvp = true }))
	cloud.fail = nil
	s.wait(40)
	d = s.Profile.get(ann)
	assert(s.Profile.status(ann) == "ready" and d.medals.winToystorm and d.medals.legend1 and d.medals.golden1)
	assert(d.stats.opHard == 1 and d.stats.mvp == 1 and d.stats.roundWin == 1 and d.stats.opStar == 1)
	assert(d.medals.friends1, "with a friend")
	s.quietCheck()
end

-- 7. Old saves: pieces become coins. The two ways it can go wrong: paid again after a lost save, or something lost
do
	local E = D.server({}).Economy
	local old = {
		parts = 100,
		xp = 500,
		owned = { bumble = true, p_sky = true },
		kits = { dart = 3, bumble = 8, loop = 8, comet = 7, mallard = 1, sprout = 5, ghost = 4, talon = 6 },
		tested = { dart = true },
		equipped = { Plane = "loop", Paint = "p_sky" },
		stats = { match = 7, down = 3 },
		medals = { firstDown = true },
		streak = 5,
		streakDay = E.day(monday),
		firstWinDay = 5,
		day = E.day(monday),
		daily = { { id = "e_smash", progress = 25 }, { id = "m_base", progress = 20 }, { id = "h_win", progress = 2, claimed = true } },
		dailyBonus = false,
		week = 2921,
		weekly = {
			{ id = "w_shot", progress = 150 },
			{ id = "w_win", progress = 7 },
			{ id = "w_points", progress = 25000, claimed = true },
		},
	}
	local pieces = 10 * 13 + 40 * 37 + 64 * 4 -- Dart 3, Comet 7, Puddle 1; Bumble and Loop were finished
	local want = 100 + pieces + 60 + 40 + 300 -- m_base, all three of the day, w_shot
	local cloud = D.cloud()
	D.put(cloud, 1, { v = 3, data = old })
	-- the server dies before it ever saves what it worked out: nothing is stored, so nothing can be paid twice
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	assert(s.Profile.get(ann).parts == want, "paid " .. s.Profile.get(ann).parts .. " not " .. want)
	local stored = D.record(cloud, 1)
	assert(
		stored.v == 3 and stored.data.parts == 100 and stored.data.kits.dart == 3 or stored.v == 4 and stored.data.parts == want,
		"half a migration was stored"
	)
	for turn = 1, 3 do
		s = D.server({ cloud = cloud, epoch = monday })
		ann = s.join("Ann", 1, 230) -- the first server's lock has to go stale
		local d = s.Profile.get(ann)
		assert(s.Profile.status(ann) == "ready" and d.parts == want, `turn {turn}: {d.parts}, not {want}`)
		assert(d.owned.bumble and d.owned.loop and not d.owned.dart and not d.owned.comet and not d.owned.talon and d.owned.p_sky)
		assert(
			not d.kits
				and not d.tested
				and not d.weekly
				and not d.streak
				and d.stats.round == 7
				and d.stats.match == 7
				and d.medals.firstDown
		)
		assert(s.Kits.equipped(ann).Plane == "loop" and s.Kits.equipped(ann).Missile == "rocket")
		assert(not s.act(ann, "ClaimDaily").ok, "had today's gift already")
		assert(#d.daily == 3 and d.daily[3].claimed and not s.act(ann, "ClaimGoal", { id = d.daily[2].id }).ok)
		s.h.removePlayer(ann)
		s.wait(2)
		assert(D.record(cloud, 1).v == 4 and D.record(cloud, 1).data.parts == want)
		s.quietCheck()
	end
	-- broken pieces of data never stop it and never give anything
	for _, kits in { "x", { dart = "8" }, { dart = -3 }, { dart = 0 }, {} } do
		cloud = D.cloud()
		D.put(cloud, 1, {
			v = 3,
			data = {
				parts = 5,
				kits = kits,
				daily = "x",
				weekly = { 5, { id = 5 } },
				owned = "x",
				stats = "x",
				ops = { toystorm = 5, x = { stars = "no" } },
			},
		})
		s = D.server({ cloud = cloud, epoch = monday })
		ann = s.join("Ann", 1)
		assert(s.Profile.status(ann) == "ready" and s.Profile.get(ann).parts == 5 and not s.Profile.get(ann).owned.dart)
		s.quietCheck()
	end
	-- more than eight is still one plane
	cloud = D.cloud()
	D.put(cloud, 1, { v = 3, data = { kits = { dart = 99 } } })
	s = D.server({ cloud = cloud, epoch = monday })
	assert(s.Profile.get(s.join("Ann", 1)).owned.dart)
end

-- 8. Analytics: start, steps, end
do
	local s = D.server({ epoch = monday })
	local ann = s.join("Ann", 1)
	mission(s, 2)
	s.Analytics.opStart("toystorm", 1, 2)
	s.Analytics.opStep("toystorm", 1, 2)
	s.Profile.finishOp(ann, result({ success = false, step = 2, closeness = 0.4 }))
	local function fields(name)
		for _, e in s.log do
			if e.name == name then
				return `{e.value} {e.fields.CustomField01}, {e.fields.CustomField02}, {e.fields.CustomField03}`
			end
		end
	end
	assert(fields("OpStart") == "2 Op - toystorm, Level - 1, nil", fields("OpStart"))
	assert(fields("OpStep") == "2 Op - toystorm, Level - 1, Step - 2")
	assert(fields("OpEnd") == "200 Op - toystorm 1, How - Failed - step 2, Plane - sprout", fields("OpEnd"))
	assert(s.count("step", "name", "Finished a mission or battle") == 1 and s.count("custom", "name", "MatchResult") == 0)
	s.quietCheck()
end

-- 9. Cutscenes seen: known ones only, kept, also when the save came late, spam stopped
do
	local cloud = D.cloud()
	D.put(cloud, 1, { v = 4, data = { parts = 5, seen = { toystorm = true, bigbones = "yes" } } }) -- not in older saves at all
	cloud.fail = "before"
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1, 12)
	assert(s.act(ann, "Seen", { id = "opening" }).ok and s.Profile.view(ann).seen.opening)
	cloud.fail = nil
	s.wait(40)
	local seen = s.Profile.view(ann).seen
	assert(s.Profile.status(ann) == "ready" and seen.opening and seen.toystorm and not seen.bigbones and not seen.epilogue)
	for _, bad in { "nope", "", 5, {}, true, 0 / 0 } do
		assert(not s.act(ann, "Seen", { id = bad }).ok)
		s.wait(1.1)
	end
	assert(not s.act(ann, "Seen", {}).ok)
	s.wait(6)
	local ok = 0
	for _ = 1, 50 do
		ok += s.act(ann, "Seen", { id = "epilogue" }).ok and 1 or 0
	end
	assert(ok <= 5, "spam " .. ok)
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday })
	ann = s.join("Ann", 1)
	local count = 0
	for _ in s.Profile.get(ann).seen do
		count += 1
	end
	assert(count == 3 and s.Profile.get(ann).seen.epilogue)
	assert(next(s.Profile.view(s.join("Bob", 2)).seen) == nil)
	s.quietCheck()
end
print("op saves ok")
