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
local open = { products = { set_picnic = 55 } }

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
	assert(s.act(ann, "Prompt", { product = "set_picnic" }).ok and s.prompts[1] == 55)
	assert(receipt(s, "A") == "PurchaseGranted" and receipt(s, "A") == "PurchaseGranted")
	local d = s.Profile.get(ann)
	assert(d.owned.p_picnic and d.owned.r_petal and d.owned.b_leaves and #d.receipts == 1 and d.parts == 0)
	assert(s.count("custom", "name", "LooksBought") == 1)
	assert(D.record(cloud, 1).data.receipts[1] == "A", "saved before it is confirmed")
	s.wait(2)
	assert(not s.act(ann, "Prompt", { product = "set_picnic" }).ok, "never sell the same looks twice")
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
	assert(not s.act(ann, "Prompt", { product = "set_picnic" }).ok and receipt(s, "A") == "NotProcessedYet")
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
	assert(s.act(ann, "BuyCosmetic", { id = "p_sky" }).error == "Not enough parts")
	s.Profile.grant(ann, "test", 10000, 0)
	assert(s.act(ann, "BuyCosmetic", { id = "p_sky" }).ok and d.parts == 9850)
	assert(not s.act(ann, "BuyCosmetic", { id = "p_sky" }).ok and not s.act(ann, "BuyCosmetic", { id = "p_classic" }).ok and d.parts == 9850)
	s.wait(3)
	assert(string.find(s.act(ann, "BuyCosmetic", { id = "p_gold" }).error, "level 40") and d.parts == 9850)
	assert(not s.act(ann, "BuyCosmetic", { id = "dart" }).ok, "planes are only built")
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
print("shop ok")
