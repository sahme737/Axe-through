--!nocheck
local D = require("./lib/data")
local function receipt(s, id, product, user)
	local result
	s.h.spawn(function()
		result = s.Shop.receipt({ PurchaseId = id, ProductId = product or 55, PlayerId = user or 1 })
	end)
	local t = 0
	while not result and t < 40 do
		s.wait(0.5)
		t += 0.5
	end
	return result and result.Name
end
local open = { products = { test_product = 55 } }

-- 1. Nothing is for sale until there is an id
do
	local s = D.server()
	local ann = s.join("Ann", 1)
	for _, key in { "vip", "set_picnic", "set_sweets", "nope" } do
		assert(not s.act(ann, "Prompt", { product = key }).ok)
		s.wait(1.5)
	end
	assert(#s.prompts == 0 and receipt(s, "x", 0) == "NotProcessedYet", "id 0 is never a product")
	s.quietCheck()
end

-- 2. A receipt grants once, survives rejoining, and a repeat is harmless
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, products = open.products })
	local ann = s.join("Ann", 1)
	assert(s.act(ann, "Prompt", { product = "test_product" }).ok and s.prompts[1] == 55)
	assert(receipt(s, "A") == "PurchaseGranted" and receipt(s, "A") == "PurchaseGranted")
	local d = s.Profile.get(ann)
	assert(d.owned.p_picnic and d.owned.r_petal and d.owned.b_leaves and #d.receipts == 1 and d.parts == 0)
	assert(s.count("custom", "name", "LooksBought") == 1)
	assert(D.record(cloud, 1).data.receipts[1] == "A", "saved before it is confirmed")
	s.wait(2)
	assert(receipt(s, "B", 999) == "NotProcessedYet" and receipt(s, "C", 55, 42) == "NotProcessedYet")
	s.h.removePlayer(ann)
	s.wait(2)
	s = D.server({ cloud = cloud, products = open.products })
	ann = s.join("Ann", 1)
	assert(receipt(s, "A") == "PurchaseGranted" and #s.Profile.get(ann).receipts == 1 and s.count("custom", "name", "LooksBought") == 0)
	s.quietCheck()
end

-- 3. Store down during the purchase: not confirmed until it is stored
do
	local cloud = D.cloud()
	local s = D.server({ cloud = cloud, products = open.products })
	local ann = s.join("Ann", 1)
	cloud.fail = "before"
	assert(receipt(s, "A") == "NotProcessedYet" and s.Profile.get(ann).owned.p_picnic)
	assert(D.record(cloud, 1).data.receipts[1] == nil)
	cloud.fail = nil
	assert(receipt(s, "A") == "PurchaseGranted" and #s.Profile.get(ann).receipts == 1)
	-- two deliveries at the same moment
	local a, b
	s.h.spawn(function()
		a = s.Shop.receipt({ PurchaseId = "D", ProductId = 55, PlayerId = 1 })
	end)
	s.h.spawn(function()
		b = s.Shop.receipt({ PurchaseId = "D", ProductId = 55, PlayerId = 1 })
	end)
	s.wait(5)
	assert(a.Name == "PurchaseGranted" and b.Name == "PurchaseGranted" and #s.Profile.get(ann).receipts == 2)
	s.quietCheck()
end

-- 4. Temporary profile, or leaving mid-purchase: whatever is confirmed is stored
do
	local cloud = D.cloud()
	cloud.fail = "before"
	local s = D.server({ cloud = cloud, products = open.products })
	local ann = s.join("Ann", 1, 10)
	assert(not s.act(ann, "Prompt", { product = "test_product" }).ok and receipt(s, "A") == "NotProcessedYet")
	assert(not s.Profile.get(ann).owned.p_picnic)
	cloud.fail = nil
	s.wait(25)
	cloud.latency = 1
	local result
	s.h.spawn(function()
		result = s.Shop.receipt({ PurchaseId = "A", ProductId = 55, PlayerId = 1 })
	end)
	s.wait(0.5)
	s.h.removePlayer(ann)
	s.wait(8)
	local saved = D.record(cloud, 1).data
	assert(result and (result.Name == "NotProcessedYet" or saved.receipts[1] == "A"))
	assert(saved.receipts[1] == "A" and saved.owned.p_picnic)
	s.quietCheck()
end

-- 5. Looks for parts
do
	local s = D.server()
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	assert(s.act(ann, "BuyCosmetic", { id = "p_sky" }).error == "Not enough coins yet")
	s.Profile.grant(ann, "test", 10000, 0)
	assert(s.act(ann, "BuyCosmetic", { id = "p_sky" }).ok and d.parts == 9850)
	assert(
		not s.act(ann, "BuyCosmetic", { id = "p_sky" }).ok and not s.act(ann, "BuyCosmetic", { id = "p_classic" }).ok and d.parts == 9850
	)
	s.wait(3)
	assert(string.find(s.act(ann, "BuyCosmetic", { id = "p_gold" }).error, "level 40") and d.parts == 9850)
	assert(not s.act(ann, "BuyCosmetic", { id = "dart" }).ok, "planes have their own request")
	assert(s.act(ann, "Equip", { slot = "Paint", id = "p_sky" }).ok)
	s.quietCheck()
end

-- 6. VIP: looks while owned, kept when Roblox cannot answer, taken off when it ended
do
	local cloud = D.cloud()
	local pass = { cloud = cloud, passes = { vip = 9 }, ownsPass = false }
	local s = D.server(pass)
	local ann = s.join("Ann", 1)
	assert(not s.Shop.isVip(ann) and not s.act(ann, "Equip", { slot = "Paint", id = "p_glass" }).ok)
	assert(s.act(ann, "Prompt", { product = "vip" }).ok and s.prompts[1] == 9)
	local finished = s.h.services.MarketplaceService.PromptGamePassPurchaseFinished
	finished:Fire(ann, 9, true) -- a false report: Roblox says no
	s.wait(1)
	assert(not s.Shop.isVip(ann))
	s.ownsPass = true
	s.wait(20)
	assert(s.Shop.isVip(ann) and s.act(ann, "Equip", { slot = "Paint", id = "p_glass" }).ok and s.Profile.get(ann).parts == 0)
	assert(s.Profile.view(ann).vip and not s.act(ann, "Prompt", { product = "vip" }).ok)
	s.h.removePlayer(ann)
	s.wait(2)
	pass.ownsPass = "error"
	s = D.server(pass)
	ann = s.join("Ann", 1, 60)
	assert(s.Shop.isVip(ann) and s.Kits.equipped(ann).Paint == "p_glass")
	s.h.removePlayer(ann)
	s.wait(2)
	pass.ownsPass = false
	s = D.server(pass)
	ann = s.join("Ann", 1, 3)
	assert(not s.Shop.isVip(ann) and s.Kits.equipped(ann).Paint == "p_classic")
	s.quietCheck()
end

-- 7. Codes
do
	local s = D.server()
	local ann = s.join("Ann", 1)
	assert(next(s.Shop.Codes) == nil, "codes ship only when Syed wants them")
	s.Shop.Codes.HELLO = { parts = 50, item = "d_star" }
	s.Shop.Codes.OLD = { parts = 50, untilDay = 5 }
	assert(s.act(ann, "RedeemCode", { code = " hello " }).parts == 50 and not s.act(ann, "RedeemCode", { code = "HELLO" }).ok)
	assert(not s.act(ann, "RedeemCode", { code = "old" }).ok)
	assert(not s.act(ann, "RedeemCode", { code = "HELLO" }).ok and s.Profile.get(ann).parts == 50 and s.Profile.get(ann).owned.d_star)
	s.quietCheck()
end

-- 8. Squads, friends and teams
do
	local s = D.server()
	s.friends["3-4"] = true
	local p = {}
	for i = 1, 8 do
		p[i] = s.join("P" .. i, i, 0.5)
	end
	s.wait(2)
	local code = s.act(p[1], "SquadCreate").code
	assert(#code == 5 and not string.find(code, "[AEIOUY]") and s.act(p[1], "SquadCreate").code == code)
	assert(s.act(p[2], "SquadJoin", { code = " " .. string.lower(code) }).ok)
	assert(s.act(p[3], "SquadJoin", { code = code }).ok and s.act(p[5], "SquadJoin", { code = code }).ok)
	assert(s.act(p[6], "SquadJoin", { code = code }).error == "That squad is full")
	assert(s.Social.squadOf(p[1]) == 1 and s.Social.squadOf(p[2]) == 1 and s.Social.squadOf(p[6]) == 0)
	assert(#s.Profile.view(p[1]).squad.members == 4 and s.Profile.view(p[3]).friends[1] == "P4")
	local groups = s.Social.groups(p)
	assert(#groups[1] == 5 and #groups == 4, "squad of four plus a friend") -- 1 2 3 5 and 4
	local seen = 0
	for _, g in groups do
		seen += #g
	end
	assert(seen == 8)
	assert(s.Social.friendsBonus(p[3]) and not s.Social.friendsBonus(p[1]))
	s.h.removePlayer(p[4])
	s.h.removePlayer(p[2])
	assert(not s.Social.friendsBonus(p[3]) and #s.Profile.view(p[1]).squad.members == 3)
	for _, i in { 1, 3, 5 } do
		assert(s.act(p[i], "SquadLeave").ok)
	end
	s.wait(3)
	assert(s.Social.squadOf(p[1]) == 0 and not s.act(p[7], "SquadJoin", { code = code }).ok, "an empty squad is gone")
	s.quietCheck()
end

-- 9. TeamUp
do
	local s = D.server()
	for _, pair in { "1-2", "1-3", "1-4", "1-5", "1-6", "2-7" } do
		s.friends[pair] = true
	end
	local p = {}
	for i = 1, 8 do
		p[i] = s.join("P" .. i, i, 0.5)
	end
	s.wait(1)
	local function team(i)
		s.wait(11)
		return s.act(p[i], "TeamUp")
	end
	local r = team(8)
	assert(not r.ok and s.Social.squadOf(p[8]) == 0, "no friends, no squad of one")
	assert(s.act(p[7], "SquadCreate").ok and s.act(p[2], "SquadJoin", { code = s.Profile.view(p[7]).squad.code }).ok)
	local taken = s.Social.squadOf(p[2])
	local changed = {}
	s.Social.onChange(function(who)
		changed[who] = (changed[who] or 0) + 1
	end)
	r = team(1)
	assert(
		r.ok and r.count == 3 and r.code == s.Profile.view(p[1]).squad.code and #s.Profile.view(p[1]).squad.members == 4,
		"up to the limit"
	)
	assert(s.Social.squadOf(p[2]) == taken and s.Social.squadOf(p[8]) == 0, "nobody is taken out of another squad, no strangers")
	local inside, told = {}, {}
	for i = 3, 6 do
		if s.Social.squadOf(p[i]) == s.Social.squadOf(p[1]) then
			table.insert(inside, i)
			assert(changed[p[i]] == 1)
		end
	end
	for _, m in s.h.sent do
		if m.name == "Game" and m.args[1] == "Notice" then
			assert(m.args[2].text == "P1 teamed up with you")
			told[m.to] = (told[m.to] or 0) + 1
		end
	end
	assert(#inside == 3)
	for i = 1, 8 do
		assert((told[p[i]] or 0) == (table.find(inside, i) and 1 or 0), "notice " .. i)
	end
	r = team(1)
	assert(r.ok and r.count == 0, "already together")
	-- two walk out: one place goes to the friend left over, nobody who left comes back for ten minutes, not even after rejoining
	local gone, gone2 = inside[1], inside[2]
	assert(s.act(p[gone], "SquadLeave").ok and s.act(p[gone2], "SquadLeave").ok)
	s.h.removePlayer(p[gone])
	s.wait(3)
	p[gone] = s.join("P" .. gone, gone)
	r = team(1)
	assert(r.count == 1 and s.Social.squadOf(p[gone]) == 0 and s.Social.squadOf(p[gone2]) == 0)
	assert(s.act(p[gone], "SquadJoin", { code = r.code }).ok, "they may always come back themselves")
	assert(s.act(p[gone], "SquadLeave").ok)
	s.wait(590)
	assert(s.act(p[1], "TeamUp").ok and s.Social.squadOf(p[gone]) == 0, "left alone for the whole ten minutes")
	s.wait(20)
	r = team(1)
	assert(#s.Profile.view(p[1]).squad.members == 4, "after ten minutes they can be asked again")
	-- a dropped connection is not walking out
	local mate = s.Social.squadOf(p[3]) == s.Social.squadOf(p[1]) and 3 or 4
	s.h.removePlayer(p[mate])
	s.wait(3)
	p[mate] = s.join("P" .. mate, mate)
	assert(team(1).count == 1)
	-- spam
	s.wait(20)
	local ok = 0
	for _ = 1, 100 do
		ok += s.act(p[1], "TeamUp").ok and 1 or 0
	end
	assert(ok <= 2, "spam " .. ok)
	s.quietCheck()
end

-- 10. Sets are passes: there while the pass is, never written into the save, nothing sold twice
do
	local cloud = D.cloud()
	local options = { cloud = cloud, passes = { set_picnic = 21, set_sweets = 22 }, ownsPass = {} }
	local s = D.server(options)
	local ann = s.join("Ann", 1)
	local d = s.Profile.get(ann)
	assert(s.act(ann, "Prompt", { product = "set_picnic" }).ok and s.prompts[1] == 21)
	assert(not s.act(ann, "Prompt", { product = "set_kitchen" }).ok, "no id, not for sale")
	local finished = s.h.services.MarketplaceService.PromptGamePassPurchaseFinished
	finished:Fire(ann, 21, false)
	finished:Fire(ann, 99, true)
	s.wait(1)
	assert(not s.Profile.owns(d, "p_picnic"))
	options.ownsPass[21] = true
	finished:Fire(ann, 21, true)
	s.wait(1)
	local view = s.Profile.view(ann)
	assert(view.owned.p_picnic and view.owned.r_petal and view.owned.b_leaves and not view.owned.p_bubblegum and not view.vip)
	assert(not d.owned.p_picnic and s.count("custom", "name", "LooksBought") == 1)
	assert(
		s.act(ann, "Equip", { slot = "Paint", id = "p_picnic" }).ok
			and s.act(ann, "BuyCosmetic", { id = "p_picnic" }).error == "You already own that"
	)
	assert(not s.act(ann, "Prompt", { product = "set_picnic" }).ok, "never sold twice")
	-- all the looks of a set earned with parts already
	s.wait(3)
	for _, id in s.Config.Passes.set_sweets.grants do
		d.owned[id] = true
	end
	assert(not s.act(ann, "Prompt", { product = "set_sweets" }).ok)
	s.h.removePlayer(ann)
	s.wait(2)
	-- Roblox can't be asked: keep what was known. Refunded: gone, and the plane is painted plain again
	options.ownsPass = "error"
	s = D.server(options)
	ann = s.join("Ann", 1, 60)
	assert(s.Kits.equipped(ann).Paint == "p_picnic")
	s.h.removePlayer(ann)
	s.wait(2)
	options.ownsPass = {}
	s = D.server(options)
	ann = s.join("Ann", 1, 3)
	assert(s.Kits.equipped(ann).Paint == "p_classic" and not s.Profile.view(ann).owned.p_picnic and s.Profile.view(ann).owned.p_bubblegum)
	-- a free trial shows the looks and can still be bought
	options.ownsPass = { [21] = "trial" }
	s = D.server(options)
	ann = s.join("Bob", 2)
	assert(s.Profile.view(ann).owned.p_picnic and s.act(ann, "Prompt", { product = "set_picnic" }).ok)
	s.quietCheck()
end

-- 11. The squad code in an invite
do
	local s = D.server()
	local host = s.join("Host", 1)
	local made = s.act(host, "InviteData")
	assert(made.ok and #made.data <= 200 and made.code == s.Profile.view(host).squad.code and s.act(host, "InviteData").code == made.code)
	local now = math.floor(s.h.epoch + s.h.now)
	local bad = {
		"squad:ZZZZZ:" .. now,
		"squad:" .. made.code,
		"squad:" .. made.code .. ":" .. (now - 7300),
		"squad:" .. made.code .. ":" .. (now + 9999),
		"squad:" .. made.code .. ":x",
		made.code,
		"{}",
		string.rep("squad:", 9999),
		5,
		{},
		true,
	}
	for i, text in bad do
		s.launch[100 + i] = text
		local p = s.join("Bad" .. i, 100 + i, 1)
		assert(s.Social.squadOf(p) == 0, "bad launch data " .. i)
		s.h.removePlayer(p)
	end
	-- Roblox hands it over late
	local friend = s.join("Friend", 2, 3)
	assert(s.Social.squadOf(friend) == 0)
	s.launch[2] = made.data
	s.wait(2)
	assert(s.Social.squadOf(friend) == s.Social.squadOf(host) and s.game("Notice").text == "You are in Host's squad")
	s.wait(12)
	assert(s.act(friend, "SquadLeave").ok)
	s.wait(12)
	assert(s.Social.squadOf(friend) == 0, "once per join")
	for i = 3, 6 do
		s.launch[i] = made.data
		s.join("P" .. i, i, 1.5)
	end
	assert(#s.Profile.view(host).squad.members == 4, "never over the limit")
	for _, p in table.clone(s.h.players) do
		s.act(p, "SquadLeave")
	end
	s.launch[9] = made.data
	assert(s.Social.squadOf(s.join("Late", 9)) == 0, "that squad is gone")
	s.quietCheck()
end
print("shop ok")
