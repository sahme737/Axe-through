--!nocheck
local D = require("./lib/data")

-- 1. New player: earn, leave, rejoin elsewhere, everything is there; the lock is released
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1)
	assert(s.Profile.status(ann) == "ready")
	assert(D.record(cloud, 1).lock, "locked while playing")
	assert(s.Profile.reward(ann, "down", 4, 12) == 4)
	assert(s.act(ann, "SetSetting", { key = "music", value = false }).ok)
	assert(s.act(ann, "TutorialDone").parts == 40 and s.act(ann, "TutorialDone").parts == 0, "tutorial once")
	s.h.removePlayer(ann)
	s.Profile.reward(ann, "down", 4, 12) -- same moment as leaving: still counts, the save runs just after
	s.wait(2)
	assert(s.Profile.get(ann) == nil and s.Profile.reward(ann, "down", 4, 12) == 0 and s.Profile.status(ann) == "gone")
	local r = D.record(cloud, 1)
	assert(r.lock == nil and r.data.parts == 48 and r.data.xp == 24 and r.v == 3, "saved " .. r.data.parts)
	s.quietCheck()
	local s2 = D.server({ cloud = cloud })
	local again = s2.join("Ann", 1)
	local view = s2.act(again, "GetProfile").profile
	assert(view.parts == 48 and view.settings.music == false and view.tutorialDone and view.status == "ready")
	assert(#view.goals == 7 and view.weekResetAt > view.goalsResetAt - 1 and view.owned.sprout and not view.owned.dart)
	s2.quietCheck()
end

-- 2. Store down at join: plays on, nothing is written, match earnings arrive when the save does
do
	local cloud = D.cloud()
	D.put(cloud, 1, { v = 2, data = { parts = 5000, xp = 9000, owned = { dart = true }, tutorialDone = true, future = { keep = 1 } } })
	local before = cloud.data.u_1
	cloud.fail = "before"
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1, 1)
	assert(s.Profile.status(ann) == "loading" and not s.act(ann, "ClaimDaily").ok)
	s.wait(12)
	assert(s.Profile.status(ann) == "temporary" and s.Profile.view(ann).status == "temporary")
	assert(s.Profile.reward(ann, "down", 4, 12) == 4 and s.Profile.get(ann).parts == 4)
	assert(not s.act(ann, "BuildPiece", { planeId = "dart" }).ok and not s.act(ann, "ClaimDaily").ok)
	assert(s.act(ann, "SetSetting", { key = "music", value = 0.3 }).ok)
	s.Profile.save(ann)
	assert(cloud.data.u_1 == before and cloud.writes == 0, "a failed load must never write")
	cloud.fail = nil
	s.wait(30)
	assert(s.Profile.status(ann) == "ready", "recovers by itself")
	local d = s.Profile.get(ann)
	assert(d.parts == 5004 and d.xp == 9012 and d.owned.dart and d.future.keep == 1 and d.settings.music == 0.3, "carried over " .. d.parts)
	s.h.removePlayer(ann)
	s.wait(2)
	assert(D.record(cloud, 1).data.parts == 5004)

	-- leaving while still failing writes nothing either
	cloud.fail = "before"
	before = cloud.data.u_1
	local bob = s.join("Ann", 1, 15)
	s.Profile.reward(bob, "down", 4, 12)
	s.h.removePlayer(bob)
	cloud.fail = nil
	s.wait(60)
	assert(cloud.data.u_1 == before, "temporary profile saved over the old one")
	s.quietCheck()
end

-- 3. Damaged or newer saves are left alone
for _, bad in { { v = 1, data = "oops" }, { v = 99, data = { parts = 7 } }, { parts = 3 } } do
	local cloud = D.cloud()
	D.put(cloud, 1, bad)
	local before = cloud.data.u_1
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1, 3)
	assert(s.Profile.status(ann) == "temporary")
	s.Profile.reward(ann, "down", 4, 12)
	s.wait(100)
	s.h.removePlayer(ann)
	s.close()
	assert(cloud.data.u_1 == before)
	s.quietCheck()
end

-- 4. Wrong types inside a good save are repaired, not fatal
do
	local cloud = D.cloud()
	D.put(
		cloud,
		1,
		{
			v = 1,
			data = {
				parts = "many",
				xp = 500.7,
				owned = { dart = "yes", loop = true },
				daily = { 5, { id = "e_match" } },
				equipped = { Plane = "loop", Paint = "p_gold" },
			},
		}
	)
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	assert(s.Profile.status(ann) == "ready" and d.parts == 0 and d.xp == 500 and not d.owned.dart and #d.daily == 3)
	local look = s.Kits.equipped(ann)
	assert(look.Plane == "loop" and look.Paint == "p_classic" and look.Propeller == "r_standard")
	s.quietCheck()
end

-- 5. Two servers, one player
do
	local cloud = D.cloud()
	local one = D.server({ cloud = cloud })
	local annOne = one.join("Ann", 1)
	one.Profile.reward(annOne, "down", 100, 0)
	local record = D.record(cloud, 1)
	local firstLock = record.lock.id
	-- the second server starts while the first still holds the profile
	local two = D.server({ cloud = cloud })
	local annTwo = two.join("Ann", 1, 12)
	assert(two.Profile.status(annTwo) == "temporary" and D.record(cloud, 1).lock.id == firstLock, "a live lock is respected")
	two.Profile.reward(annTwo, "down", 7, 0)
	-- the first never saves again (crashed): after lockStale the second takes over
	two.wait(230)
	assert(two.Profile.status(annTwo) == "ready" and D.record(cloud, 1).lock.id ~= firstLock)
	assert(two.Profile.get(annTwo).parts == 7, "unsaved parts of the crashed server are gone, this server's are kept")
	-- the first wakes up and tries to save its old copy
	local now = cloud.data.u_1
	cloud.latency = 0
	assert(one.Profile.save(annOne) == false and cloud.data.u_1 == now, "the old server must not write")
	assert(one.Profile.status(annOne) == "temporary")
	two.h.removePlayer(annTwo)
end

-- 6. The usual case: a quick rejoin while the old server is still saving waits a moment, then loads the new data
do
	local cloud = D.cloud()
	cloud.latency = 1
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1, 4)
	s.Profile.reward(ann, "down", 60, 0)
	s.h.removePlayer(ann)
	local back = s.join("Ann", 1, 0.1)
	s.wait(8)
	assert(s.Profile.status(back) == "ready" and s.Profile.get(back).parts == 60)
	assert(s.Profile.reward(back, "down", 160, 0) == 100, "the match cap survives a rejoin")
	s.quietCheck()
end

-- 7. Leaving in the middle of an autosave: the last reward is in, and written once
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1)
	s.Profile.reward(ann, "down", 10, 0)
	cloud.latency = 1
	s.h.spawn(function()
		s.Profile.save(ann)
	end)
	s.wait(1.5) -- written, still waiting for the answer
	s.Profile.reward(ann, "down", 5, 0)
	s.h.removePlayer(ann)
	s.wait(5)
	local r = D.record(cloud, 1)
	assert(r.data.parts == 15 and r.lock == nil, "leave mid-save " .. r.data.parts)
	s.quietCheck()
end

-- 8. Saves retry, autosave runs, a write that "failed" after storing does no harm
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1)
	s.Profile.reward(ann, "down", 10, 0)
	s.wait(70)
	assert(D.record(cloud, 1).data.parts == 10, "autosave")
	s.Profile.reward(ann, "down", 10, 0)
	cloud.failNext = 3
	s.h.removePlayer(ann)
	s.wait(12)
	assert(D.record(cloud, 1).data.parts == 20 and D.record(cloud, 1).lock == nil, "retried")
	local bob = s.join("Bob", 2)
	s.Profile.reward(bob, "down", 9, 0)
	cloud.fail = "after"
	s.h.removePlayer(bob)
	s.wait(20)
	assert(D.record(cloud, 2).data.parts == 9 and D.record(cloud, 2).lock == nil)
	s.quietCheck()
end

-- 9. Leaving while loading releases the lock
do
	local cloud = D.cloud()
	cloud.latency = 2
	local s = D.server({ cloud = cloud })
	local ann = s.join("Ann", 1, 0.5)
	s.Profile.reward(ann, "down", 5, 0)
	s.h.removePlayer(ann)
	s.wait(12)
	local r = D.record(cloud, 1)
	assert(r and r.lock == nil and r.data.parts == 5)
	s.quietCheck()
end

-- 10. Shutdown saves everyone, also with the store failing for a while
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud })
	local all = {}
	for i = 1, 12 do
		all[i] = s.join("P" .. i, i, 0.1)
	end
	s.wait(3)
	for i, p in all do
		s.Profile.reward(p, "down", i, 0)
	end
	cloud.failNext = 14
	s.close()
	for i = 1, 12 do
		assert(D.record(cloud, i).data.parts == i and D.record(cloud, i).lock == nil, "shutdown " .. i)
	end
	s.quietCheck()
end

-- 11. Rewards: cap, bad numbers, finishMatch exactly once
do
	local s = D.server()
	local ann = s.join("Ann", 1)
	for _, bad in { 0 / 0, 1 / 0, -5, "9", {} } do
		assert(s.Profile.reward(ann, "down", bad, bad) == 0)
		assert(not s.Profile.spend(ann, bad, "x"))
	end
	assert(s.Profile.reward(ann, "win", 1000, 1000) == 0, "finish rewards only through finishMatch")
	local paid = 0
	for _ = 1, 60 do
		paid += s.Profile.reward(ann, "down", 4, 12)
	end
	assert(paid == 160, "cap " .. paid)
	local info = { eligible = true, won = true, mvp = true, score = 2500, planeId = "sprout" }
	local sum = s.Profile.finishMatch(ann, info)
	local parts, xp = s.Profile.get(ann).parts, s.Profile.get(ann).xp
	assert(
		xp == s.GoalsConfig.Xp.actionCap + 70 + 40 + 25
			and sum.levelBefore == 1
			and sum.levelAfter == s.Profile.level(ann)
			and sum.levelAfter > 1
	)
	assert(s.Profile.finishMatch(ann, info) == sum and s.Profile.get(ann).parts == parts, "paid twice")
	local function row(name)
		for _, r in sum.rows do
			if r.reason == name then
				return r.parts
			end
		end
	end
	assert(
		row("actions") == 160
			and row("finish") == 30
			and row("win") == 30
			and row("mvp") == 15
			and row("firstWin") == 50
			and not row("friends")
	)
	local total = 0
	for _, r in sum.rows do
		total += r.parts
	end
	assert(total == parts, `rows {total}, balance {parts}`)
	s.state:SetAttribute("MatchId", 2)
	sum = s.Profile.finishMatch(ann, { eligible = true, won = true, mvp = false, score = 0 / 0, planeId = "nope" })
	assert(sum ~= nil and row("finish") == 30 and row("firstWin") == nil, "new match pays, first win only once a day")
	s.state:SetAttribute("MatchId", 3)
	sum = s.Profile.finishMatch(ann, { eligible = false, won = true, mvp = true, score = 100, planeId = "sprout" })
	assert(row("finish") == nil and row("win") == nil, "too short to count")
	assert(s.Profile.get(ann).stats.match == 2 and s.Profile.get(ann).stats.win == 2)
	-- friends bonus on finish + win + actions
	s.friends["1-2"] = true
	local bob = s.join("Bob", 2)
	s.state:SetAttribute("MatchId", 4)
	s.Profile.reward(bob, "down", 40, 0)
	sum = s.Profile.finishMatch(bob, { eligible = true, won = false, mvp = false, score = 0, planeId = "sprout" })
	assert(row("friends") == 7 and s.Social.friendsBonus(ann))
	s.quietCheck()
end

-- 12. Garbage and spam on the Action remote
do
	local s = D.server()
	local ann = s.join("Ann", 1)
	s.Profile.grant(ann, "test", 1000, 0)
	local before = s.Profile.get(ann).parts
	local names = {
		"BuildPiece",
		"Equip",
		"BuyCosmetic",
		"ClaimGoal",
		"SetSetting",
		"RedeemCode",
		"SquadJoin",
		"Prompt",
		"",
		"init",
		"__index",
		string.rep("x", 9999),
		5,
		true,
		{},
		0 / 0,
	}
	local values = { 0 / 0, 1 / 0, -1, "", string.rep("x", 100000), {}, true, "nope", "sprout", s.h.env.Vector3.zero }
	for _, name in names do
		for _, v in values do
			local r = s.act(ann, name, v)
			assert(type(r) == "table" and r.ok == false and type(r.error) == "string")
			r = s.act(ann, name, { planeId = v, slot = v, id = v, key = v, value = v, code = v, product = v })
			assert(type(r) == "table" and (not r.ok or (name == "SetSetting" and (v == "nope" or v == "sprout"))), tostring(name))
			s.wait(2.1)
		end
	end
	assert(s.act(ann, nil).ok == false)
	assert(not s.act(ann, "SetSetting", { key = "a b", value = 1 }).ok and s.act(ann, "SetSetting", { key = "shake", value = 0.5 }).ok)
	assert(s.Profile.get(ann).parts == before)
	s.wait(20)
	local ok = 0
	for _ = 1, 500 do
		ok += s.act(ann, "GetProfile").ok and 1 or 0
	end
	assert(ok <= 5, "spam let through " .. ok)
	for i = 1, 60 do
		s.wait(0.5)
		s.act(ann, "SetSetting", { key = "k" .. i, value = true })
	end
	local n = 0
	for _ in s.Profile.get(ann).settings do
		n += 1
	end
	assert(n == 40, "settings capped, got " .. n)
	s.quietCheck()
	assert(not s.h.warnings, s.h.warnings and s.h.warnings[1])
end
-- 13. Studio without DataStore access: everything works in memory. Never on a live server, never over a store that answers
do
	for _, why in { "unpublished", "id0", "denied" } do
		local cloud = D.cloud()
		cloud.unpublished = why ~= "denied"
		cloud.fail = why == "denied" and "denied" or nil
		local s = D.server({ studio = true, cloud = cloud, gameId = why == "id0" and 0 or 5 })
		local ann = s.join("Ann", 1)
		assert(s.Profile.status(ann) == "ready", why .. ": " .. s.Profile.status(ann))
		s.Profile.reward(ann, "down", 100, 0)
		assert(s.act(ann, "BuildPiece", { planeId = "dart" }).ok, why .. ": can build")
		assert(s.Profile.save(ann), why .. ": saves in memory")
		s.quietCheck()
		s.h.removePlayer(ann)
		s.wait(3)
		local back = s.join("Ann", 1)
		assert(s.Profile.get(back).kits.dart == 1, why .. ": still there after rejoining the session")
		assert(cloud.writes == 0, "nothing reached a real store")

		local live = D.server({ studio = false, cloud = cloud, gameId = why == "id0" and 0 or 5 })
		local bob = live.join("Bob", 2)
		live.wait(30)
		assert(live.Profile.status(bob) == "temporary", why .. ": a live server never uses memory")
		assert(not live.act(bob, "BuildPiece", { planeId = "dart" }).ok)
	end
	-- a store that is only slow today, or that already answered, is kept
	local cloud = D.cloud()
	cloud.fail = "before"
	local s = D.server({ studio = true, cloud = cloud })
	local ann = s.join("Ann", 1)
	assert(s.Profile.status(ann) ~= "ready", "an ordinary failure is not a missing permission")
	cloud.fail = nil
	s.wait(60)
	assert(s.Profile.status(ann) == "ready")
	cloud.fail = "denied"
	local bob = s.join("Bob", 2)
	assert(s.Profile.status(bob) ~= "ready", "no switching after the real store has answered")
end
print("profile ok")
