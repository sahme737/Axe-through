--!nocheck
-- docs/POLISH.md, data side: records, mastery, secrets, plane of the day, test flights, level choices, friend goal, price change.
local D = require("./lib/data")
local monday = 1766966400
local lines = {}
for i = 1, 6 do
	lines[i] = { id = "line" .. i, name = "Line " .. i, hint = "", gates = {} }
end
local ALL = { dart = true, bumble = true, loop = true, comet = true, mallard = true }

local function match(s, id)
	s.state:SetAttribute("MatchId", id)
	s.state:SetAttribute("Phase", "Playing")
end
local function finish(s, p, plane, extra)
	local info = { eligible = true, won = false, mvp = false, score = 0, planeId = plane or "sprout" }
	for k, v in extra or {} do
		info[k] = v
	end
	return s.Profile.finishMatch(p, info)
end
local function put(cloud, data, v)
	D.put(cloud, 1, { v = v or 3, data = data })
end

-- 1. Cheaper kits: pieces stay, the difference comes back once
do
	local cloud = D.cloud()
	put(cloud, {
		parts = 100,
		xp = 500,
		kits = { loop = 3, comet = 8, mallard = 1, dart = 5 },
		owned = { comet = true },
		medals = { firstDown = true },
	}, 1)
	for _ = 1, 2 do
		local s = D.server({ cloud = cloud, epoch = monday })
		local ann = s.join("Ann", 1)
		local d = s.Profile.get(ann)
		assert(d.parts == 100 + 4 * 13 + 12 * 45 + 16 * 4, "refund " .. d.parts)
		assert(d.kits.loop == 3 and d.kits.comet == 8 and d.kits.dart == 5 and d.owned.comet and d.medals.firstDown and d.xp == 500)
		s.h.removePlayer(ann)
		s.wait(2)
		s.quietCheck()
	end
	assert(D.record(cloud, 1).v == 3)
end

-- 1b. The old game's saves: finished goals are paid once under the old rules, the rest swapped, nothing earned is lost
do
	local cloud = D.cloud()
	local E = D.server({}).Economy
	put(cloud, {
		parts = 1000,
		xp = 5000,
		day = E.day(monday),
		week = E.week(monday),
		daily = {
			{ id = "e_pass", progress = 6 }, -- finished, not claimed: 40
			{ id = "m_down", progress = 5 }, -- half way
			{ id = "h_prize", progress = 1 },
		},
		weekly = {
			{ id = "w_score", progress = 15000, claimed = true },
			{ id = "w_capture", progress = 25 }, -- 250
			{ id = "w_down", progress = 10 },
			{ id = "w_friends", progress = 3 },
		},
		stats = { capture = 60, down = 90, mastery_sprout = 40 },
		medals = { firstDown = true, firstCapture = true, capture50 = true, firstPrize = true },
		records = { captures = 5, score = 9000, downs = 12 },
	}, 2)
	for _ = 1, 2 do
		local s = D.server({ cloud = cloud, epoch = monday })
		local ann = s.join("Ann", 1)
		local d = s.Profile.get(ann)
		assert(d.parts == 1290 and d.xp == 5000, "paid once: " .. d.parts)
		assert(#d.daily == 3 and #d.weekly == 4 and d.daily[1].claimed and s.Economy.goal(d.daily[1].id))
		assert(d.daily[2].id == "m_shot" and d.daily[2].progress == 12 and s.Economy.goal(d.daily[3].id) and d.daily[3].progress == 0)
		assert(d.weekly[1].id == "w_points" and d.weekly[1].claimed and d.weekly[2].id == "w_win" and d.weekly[2].claimed)
		assert(d.weekly[3].id == "w_shot" and d.weekly[3].progress == 30 and d.weekly[4].progress == 3)
		for i = 1, 4 do
			assert(not s.act(ann, "ClaimGoal", { id = d.weekly[i].id }).ok, "claimed twice")
			s.wait(1)
		end
		assert(d.medals.firstCapture and d.medals.capture50 and d.medals.firstPrize and d.stats.mastery_sprout == 40)
		local view = s.Profile.view(ann)
		assert(
			#view.goals == 7
				and view.records.score == 9000
				and view.records.downs == 12
				and not view.records.captures
				and not view.records.base
		)
		assert(s.Profile.records(ann, { base = 34.7 })[1].value == 34)
		d.records.base = nil
		s.h.removePlayer(ann)
		s.wait(2)
		s.quietCheck()
	end
	-- all three finished: the bonus for all comes too, at the next day
	put(cloud, {
		day = E.day(monday),
		daily = { { id = "e_drop", progress = 5 }, { id = "m_event", progress = 6 }, { id = "h_streak", progress = 2 } },
	}, 2)
	local s = D.server({ cloud = cloud, epoch = monday + 86400 })
	local ann = s.join("Ann", 1)
	assert(s.Profile.get(ann).parts == 40 + 60 + 90 + 40, "all three " .. s.Profile.get(ann).parts)
	s.quietCheck()
end

-- 2. Records: only when beaten, never for bad numbers, kept in the save
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	local list = s.Profile.records(ann, { downs = 7, captures = 4, base = 0, score = 900.6, streak = 0 / 0, damage = "9", hacked = 5 })
	assert(#list == 2 and list[1].key == "score" and list[1].value == 900 and list[1].old == 0 and list[2].key == "downs")
	local sent, to = s.game("Record")
	assert(sent.list == list and to == ann)
	assert(#s.Profile.records(ann, { downs = 7, score = 900 }) == 0, "equal is not a new best")
	list = s.Profile.records(ann, { downs = 8, damage = 1 / 0 })
	assert(#list == 1 and list[1].old == 7 and s.Profile.view(ann).records.downs == 8 and not s.Profile.get(ann).records.hacked)
	s.h.removePlayer(ann)
	s.wait(2)
	assert(D.record(cloud, 1).data.records.downs == 8)
	cloud.fail = "before"
	ann = s.join("Ann", 1, 1)
	assert(#s.Profile.records(ann, { downs = 1 }) == 0, "no false records while the save is not loaded")
	s.quietCheck()
end

-- 3. Secrets: once each, outside the match cap, all six give the look
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday, secrets = lines })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	s.slots[5] = ann
	s.Profile.reward(ann, "down", 160, 0)
	for _, bad in { "nope", 5, {}, "" } do
		assert(not s.Profile.foundSecret(ann, bad))
	end
	for i, line in lines do
		assert(not d.owned.d_explorer and not s.act(ann, "BuyCosmetic", { id = "d_explorer" }).ok)
		assert(s.Profile.foundSecret(ann, line.id) and not s.Profile.foundSecret(ann, line.id))
		local e, to = s.game("Secret")
		assert(e.slot == 5 and e.id == line.id and e.count == i and e.total == 6 and to == ann)
		assert(d.parts == 160 + 20 * i, "paid " .. d.parts)
		s.wait(1)
	end
	assert(d.owned.d_explorer and s.act(ann, "Equip", { slot = "Decal", id = "d_explorer" }).ok)
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday, secrets = lines })
	ann = s.join("Ann", 1)
	assert(not s.Profile.foundSecret(ann, "line1") and s.Profile.view(ann).secrets.line6 and s.Kits.equipped(ann).Decal == "d_explorer")
	local bob = s.join("Bob", 2)
	s.Profile.grant(bob, "test", 99999, 5e6)
	assert(
		not s.act(bob, "BuyCosmetic", { id = "d_explorer" }).ok and not s.act(bob, "Equip", { slot = "Decal", id = "d_explorer" }).ok,
		"never sold"
	)
	assert(not s.Profile.view(bob).owned.d_explorer)
	s.quietCheck()
end

-- 4. Plane of the day: three matches really played, no more, whatever they try
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday + 3600 })
	local ann = s.join("Ann", 1)
	local d, view = s.Profile.get(ann), s.Profile.view(ann)
	local loan = view.loaner
	assert(loan ~= "sprout" and view.loanerLeft == 3 and view.tomorrow ~= loan and view.flying == "sprout")
	local other = loan == "dart" and "bumble" or "dart"
	assert(not s.act(ann, "TryPlane", { planeId = other }).ok and not s.act(ann, "TryPlane", { planeId = "sprout" }).ok)
	local told = 0
	s.Kits.onChange(function()
		told += 1
	end)
	assert(s.act(ann, "TryPlane", { planeId = loan }).left == 3 and told == 1)
	assert(s.Profile.flyingPlane(ann) == loan and s.Profile.view(ann).flying == loan and d.equipped.Plane == "sprout")
	s.Kits.refresh(ann) -- VIP ending, for one, tidies the save
	assert(d.equipped.Plane == "sprout" and s.Profile.flyingPlane(ann) == loan)
	s.wait(200) -- sitting at the workbench uses nothing
	assert(d.loanerUsed == 0)
	s.slots[1], s.plane[1] = ann, "sprout"
	s.state:SetAttribute("Phase", "Playing")
	s.wait(100) -- still flying the old plane
	assert(d.loanerUsed == 0)
	s.plane[1] = loan
	s.state:SetAttribute("Phase", "Warmup")
	s.wait(100)
	assert(d.loanerUsed == 0, "warmup is not a match")
	for m = 2, 4 do
		match(s, m)
		s.wait(50)
		assert(d.loanerUsed == m - 2, "too short to count")
		s.wait(15)
		assert(d.loanerUsed == m - 1, "counted after a minute")
		s.wait(100)
		assert(d.loanerUsed == m - 1 and s.Profile.flyingPlane(ann) == loan, "once a match, and free to the end of it")
		finish(s, ann, loan)
	end
	assert(s.Profile.view(ann).loanerLeft == 0)
	match(s, 5)
	s.wait(2)
	assert(s.Profile.flyingPlane(ann) == "sprout" and not s.act(ann, "TryPlane", { planeId = loan }).ok)
	assert(D.record(cloud, 1).data.equipped.Plane == "sprout", "a loan is never saved as equipped")
	-- leaving and coming back does not refill it; the next day does
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday + 7200 })
	ann = s.join("Ann", 1)
	assert(s.Profile.view(ann).loaner == loan and s.Profile.view(ann).loanerLeft == 0)
	local promised = s.Profile.view(ann).tomorrow
	s.h.epoch += 86400
	s.wait(3)
	assert(s.Profile.view(ann).loaner == promised and s.Profile.view(ann).loanerLeft == 3, "tomorrow came true")
	s.h.epoch -= 2 * 86400
	s.wait(3)
	assert(s.Profile.view(ann).loaner == promised)
	s.quietCheck()
end

-- 5. Leaving early every time does not make a loan endless; equipping your own plane ends it
do
	local s = D.server({ epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	s.slots[1], s.plane[1] = ann, d.loaner
	for m = 1, 3 do
		match(s, m)
		assert(s.act(ann, "TryPlane", { planeId = d.loaner }).ok)
		s.wait(70) -- and gone, without finishMatch
	end
	match(s, 4)
	assert(not s.act(ann, "TryPlane", { planeId = d.loaner }).ok)
	d.loanerUsed = 0
	s.wait(3)
	assert(s.act(ann, "TryPlane", { planeId = d.loaner }).ok and s.act(ann, "Equip", { slot = "Plane", id = "sprout" }).ok)
	assert(s.Profile.flyingPlane(ann) == "sprout")
	s.quietCheck()
end

-- 6. SNAP IT ON from the results card, a test flight at piece 4, once
do
	local s = D.server({ epoch = monday })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	local id = d.loaner == "loop" and "dart" or "loop"
	s.Profile.grant(ann, "test", 5000, 0)
	match(s, 1)
	finish(s, ann)
	s.state:SetAttribute("Phase", "Results")
	for i = 1, 4 do
		assert(not s.act(ann, "TryPlane", { planeId = id }).ok)
		local r = s.act(ann, "BuildPiece", { planeId = id })
		assert(r.ok and r.pieces == i and r.testFlight == (i == 4) and r.nextCost == s.Economy.pieceCost(id, i))
		s.wait(1)
	end
	assert(s.Profile.view(ann).testFlights[1] == id)
	assert(s.act(ann, "TryPlane", { planeId = id }).left == 1)
	s.slots[1], s.plane[1] = ann, id
	match(s, 2)
	s.wait(70)
	assert(d.tested[id] and s.Profile.flyingPlane(ann) == id and d.loanerUsed == 0, "the rest of the match is free")
	match(s, 3)
	s.wait(2)
	assert(s.Profile.flyingPlane(ann) == "sprout" and not s.act(ann, "TryPlane", { planeId = id }).ok)
	for _ = 5, 8 do
		assert(s.act(ann, "BuildPiece", { planeId = id }).ok)
		s.wait(1)
	end
	assert(d.owned[id] and s.act(ann, "Equip", { slot = "Plane", id = id }).ok and s.Profile.flyingPlane(ann) == id, "FLY IT")
	s.quietCheck()
end

-- 7. Mastery: rank for the slot, twice as fast in the plane of the day only for someone who owns all six
do
	for _, all in { true, false } do
		local cloud = D.cloud()
		local owned = table.clone(ALL)
		owned.comet = all or nil
		put(cloud, { owned = owned, xp = 10 })
		local s = D.server({ cloud = cloud, epoch = monday })
		local ann = s.join("Ann", 1)
		local d = s.Profile.get(ann)
		if all then
			assert(
				s.Profile.view(ann).loaner and s.Profile.view(ann).loanerLeft == 0 and not s.act(ann, "TryPlane", { planeId = d.loaner }).ok
			)
		else
			assert(d.loaner == "comet" and s.Profile.view(ann).loanerLeft == 3)
		end
		finish(s, ann, d.loaner, { score = 2400 })
		assert(d.stats["mastery_" .. d.loaner] == (all and 32 or 16))
		assert(s.Profile.mastery(ann, d.loaner) == (all and 1 or 0) and s.Profile.view(ann).mastery[d.loaner] == (all and 1 or 0))
		match(s, 2)
		local plain = d.loaner == "sprout" and "dart" or "sprout"
		finish(s, ann, plain, { score = 2400 })
		assert(
			d.stats["mastery_" .. plain] == 16 and s.Profile.view(ann).masteryPoints[plain] == 16 and s.Profile.mastery(ann, "nope") == 0
		)
		s.quietCheck()
	end
end

-- 8. Level choices: the offer sits still through rejoining, only the two in it can be taken, one per level choice
do
	local cloud = D.cloud()
	put(cloud, { xp = 180 + 242 + 304 }) -- level 4: two choices
	local s, ann, d, view
	local first
	for _ = 1, 4 do
		s = D.server({ cloud = cloud, epoch = monday })
		ann = s.join("Ann", 1)
		d, view = s.Profile.get(ann), s.Profile.view(ann)
		assert(view.level == 4 and view.picks == 2 and #view.pickOffer == 2)
		first = first or view.pickOffer
		assert(view.pickOffer[1] == first[1] and view.pickOffer[2] == first[2], "rerolled")
		s.h.removePlayer(ann)
		s.wait(2)
	end
	ann = s.join("Ann", 1)
	d = s.Profile.get(ann)
	for _, bad in { "p_gold", "d_explorer", "dart", 5, {} } do
		assert(not s.act(ann, "PickLook", { id = bad }).ok)
		s.wait(1.5)
	end
	assert(d.picksUsed == 0)
	-- buying one of the two swaps only that one
	s.Profile.grant(ann, "test", 2000, 0)
	d.owned[first[1]] = true
	assert(s.Profile.view(ann).pickOffer[1] == first[2] and #s.Profile.view(ann).pickOffer == 2)
	local r = s.act(ann, "PickLook", { id = first[2] })
	assert(r.ok and r.picks == 1 and d.owned[first[2]] and not s.act(ann, "PickLook", { id = first[2] }).ok)
	s.wait(2)
	assert(s.act(ann, "PickLook", { id = s.Profile.view(ann).pickOffer[1] }).picks == 0)
	s.wait(2)
	assert(s.Profile.view(ann).pickOffer == nil and not s.act(ann, "PickLook", { id = "p_sky" }).ok)
	s.quietCheck()
end

-- 9. The friend goal: added to a week already running, counts squads and friends, not strangers
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local week = s.Economy.week(monday)
	put(
		cloud,
		{ week = week, weekly = { { id = "w_match", progress = 4 }, { id = "w_win", progress = 1 }, { id = "w_shot", progress = 9 } } }
	)
	local ann, bob = s.join("Ann", 1), s.join("Bob", 2)
	local d = s.Profile.get(ann)
	assert(#d.weekly == 4 and d.weekly[4].id == "w_friends" and d.weekly[1].progress == 4)
	local landed
	s.Goals.onMedal(function(p, medal)
		landed = medal.id
	end)
	s.Goals.countFor(ann, "friendMatch")
	finish(s, ann)
	assert(d.weekly[4].progress == 0, "strangers")
	local code = s.act(ann, "SquadCreate").code
	assert(s.act(bob, "SquadJoin", { code = code }).ok)
	match(s, 2)
	finish(s, ann)
	finish(s, ann)
	assert(d.weekly[4].progress == 1 and d.stats.friendMatch == 1)
	match(s, 3)
	finish(s, ann, "sprout", { eligible = false })
	assert(d.weekly[4].progress == 1)
	s.Goals.countFor(ann, "ko")
	assert(landed == "firstKo" and d.medals.firstKo)
	s.quietCheck()
end

-- 10. Analytics
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1)
	match(s, 1)
	for _, kind in { "double", "double", "payback" } do
		s.Analytics.moment(ann, kind)
	end
	s.h.fire(ann, "Again")
	assert(s.count("custom", "name", "FlyAgain") == 0, "only during results")
	finish(s, ann)
	s.state:SetAttribute("Phase", "Results")
	for _ = 1, 50 do
		s.h.fire(ann, "Again")
	end
	assert(s.count("custom", "name", "FlyAgain") == 1)
	local function event(name)
		for _, e in s.log do
			if e.name == name then
				return e.value, e.fields.CustomField01
			end
		end
	end
	assert(event("Power") == nil, "no plane, no power")
	s.Analytics.matchEnd(true, 181.4, 0.12)
	s.Analytics.job("bomber", 0)
	local len, how = event("MatchEnd")
	assert(len == 181 and how == "How - KO" and s.count("custom", "name", "MatchEnd") == 1 and select(2, event("Job")) == "Job - bomber")
	s.slots[1], s.slots[5] = ann, ann
	s.Analytics.matchEnd(false, 270, 0.05)
	s.slots[1], s.slots[5] = nil, nil
	assert(s.log[#s.log].fields.CustomField03 == "People - 2")
	for _, case in { { 0, 1, "Nobody" }, { 1, 1, "Owner" }, { 2, 1, "Other team" }, { 2, 0, "Team" }, { 2, nil, "Team" } } do
		s.Analytics.job("toaster", case[1], case[2])
		assert(s.log[#s.log].fields.CustomField02 == "Winner - " .. case[3], case[3])
	end
	local total = event("Moments")
	assert(total == 3 and s.count("custom", "name", "Moment") == 2)
	local n, first = event("SessionMatch")
	assert(n == 1 and first == "First session - Yes" and s.count("custom", "name", "ReturnDay") == 0)
	match(s, 2)
	finish(s, ann)
	assert(s.count("custom", "name", "Moments") == 2, "a match without moments counts as none")
	s.slots[2], s.power = ann, 4
	match(s, 3)
	finish(s, ann)
	assert(event("Power") == 4)
	s.slots[2], s.power = nil, nil
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, epoch = monday + 3 * 86400 })
	ann = s.join("Ann", 1)
	local days, band = event("ReturnDay")
	assert(days == 3 and band == "Day - 3")
	finish(s, ann)
	local _, again = event("SessionMatch")
	assert(again == "First session - No")
	-- a full server's worth of results in one second stays under Roblox's limit
	local people = { ann }
	for i = 2, 12 do
		people[i] = s.join("P" .. i, i, 0.1)
	end
	s.wait(62)
	local before = #s.log
	match(s, 9)
	for _, p in people do
		for _, k in { "double", "triple", "payback", "slipped", "thread" } do
			s.Analytics.moment(p, k)
		end
		for _, k in { "down", "assist", "toy", "basePercent", "drop", "streak" } do
			s.Profile.reward(p, k, 10, 0)
		end
		finish(s, p, "sprout", { won = true, score = 500 })
	end
	local sent = #s.log - before
	assert(sent <= 120 + 20 * 12, "limit")
	assert(s.count("custom", "name", "Moments") >= 12, "nobody's summary was dropped: " .. s.count("custom", "name", "Moments"))
	s.quietCheck()
end

-- 10b. `First` counts seconds from the first FLY of the visit, also for what happened before the save had loaded
do
	local cloud = D.cloud()
	cloud.latency = 6
	local s = D.server({ cloud = cloud, epoch = monday })
	local ann = s.join("Ann", 1, 1)
	local function value(step)
		for _, e in s.log do
			if e.name == "First" and e.fields.CustomField01 == "Step - " .. step then
				return e.value
			end
		end
		return nil
	end
	s.Analytics.step(ann, "piece")
	s.h.fire(ann, "Play")
	s.wait(2)
	s.Analytics.step(ann, "hit")
	s.wait(1)
	s.Analytics.step(ann, "hit")
	assert(value("hit") == nil, "the save is still loading")
	local waited = 3
	while s.Profile.status(ann) ~= "ready" and waited < 60 do
		s.wait(1)
		waited += 1
	end
	s.wait(1)
	assert(value("hit") == 2 and value("piece") == 0, `{s.Profile.status(ann)} hit {value("hit")} piece {value("piece")}`)
	s.h.fire(ann, "Play")
	s.wait(5)
	s.Analytics.step(ann, "smash")
	assert(value("smash") == waited + 6, `smash {value("smash")}, {waited + 6}`)
	s.quietCheck()
end

-- 11. Crashes: one number a match, also none, also when they give up, and first matches apart
do
	local s = D.server({ epoch = monday })
	local ann, bob = s.join("Ann", 1), s.join("Bob", 2)
	local function last()
		for i = #s.log, 1, -1 do
			local e = s.log[i]
			if e.name == "Crashes" then
				return `{e.player.Name} {e.value} {e.fields.CustomField01} {e.fields.CustomField02}`
			end
		end
	end
	s.state:SetAttribute("Phase", "Warmup")
	s.h.fire(ann, "Play")
	s.h.fire(bob, "Play")
	s.Analytics.crash(ann)
	match(s, 1)
	for _ = 1, 3 do
		s.Analytics.crash(ann)
	end
	finish(s, ann)
	assert(last() == "Ann 3 First match - Yes How - Finished", last())
	s.Analytics.crash(bob)
	s.h.removePlayer(bob)
	assert(last() == "Bob 1 First match - Yes How - Left", last())
	match(s, 2)
	finish(s, ann)
	assert(last() == "Ann 0 First match - No How - Finished", last())
	match(s, 3)
	s.Analytics.crash(ann)
	s.h.fire(ann, "Leave")
	assert(last() == "Ann 1 First match - No How - Left", last())
	for _ = 1, 50 do
		s.h.fire(ann, "Play")
		s.h.fire(ann, "Leave")
	end
	s.wait(1)
	s.h.removePlayer(ann)
	assert(s.count("custom", "name", "Crashes") == 4, "nothing for someone who was in the menu")
	s.quietCheck()
end
print("comeback ok")
