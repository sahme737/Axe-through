--!strict
-- The shop: buying cosmetics with Bread, equipping them, Robux Bread bundles (developer products),
-- the VIP pass, Bread rewards and the free (earned-only) chest after each match, and the scorer's
-- dunk explosion, which every client draws. Everything sold is looks only.
-- Wave 2: earned items (Catalog.isEarned: collection ducks, name-tag styles) can't be bought and
-- never drop or go on bots; a player's first chest is always an item (Flags.FirstChestDone); a
-- Golden Ball match pays GoldenBall.GoalBread per goal outside the cap; analytics economy events.
--
-- API: Shop.lookFor(player), Shop.botLook(), Shop.onDuckSpawned(duck), Shop.refresh(player)
--   (re-dress a player's duck after a grant/equip), Shop.celebrate(...),
--   Shop.eligible(duck) -> (earns, winBonus)   the AFK guard + MinSeconds check, shared with Progression
--   Shop.rewardMatch(winner, mvp, scale?, golden?) -> { [Player]: payload }   grants (no toast)
--   Shop.sendReward(player, payload)            the Reward toast, after the save
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local Net = require(Shared:WaitForChild("Net"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local S = Config.Shop

-- the currency's display name (the saved field stays Bread)
local function currency(): string
	local name = (S :: any).CurrencyName
	return if type(name) == "string" and name ~= "" then name else "Splash Coins"
end

local Shop = {}

local rng = Random.new()
local joinedAt: { [Player]: number } = {}
local requests: { [Player]: number } = {}
local vipCache: { [Player]: boolean } = {}
local pendingReceipts: { [string]: boolean } = {} -- receipts whose grant is still being saved
local lastRestyle: { [Player]: number } = {}
local restyleQueued: { [Player]: boolean } = {}
local matchState: Configuration? = nil
local resultRemote: RemoteEvent
local rewardRemote: RemoteEvent
local celebrateRemote: RemoteEvent

----------------------------------------------------------------------------------------------------
-- Looks
----------------------------------------------------------------------------------------------------

local function isVip(player: Player): boolean
	return vipCache[player] == true
end

local function lookFromIds(hat: string, color: string, trail: string, dunk: string, celebration: string): Ducks.Look
	local colorItem = Catalog.get(color) or Catalog.get(S.Defaults.Color)
	assert(colorItem, "default colour missing from Config.Shop.Items")
	local finish: DuckModel.Finish? = nil
	if colorItem.Material or colorItem.Reflectance or colorItem.Sparkle then
		finish = { Material = colorItem.Material, Reflectance = colorItem.Reflectance, Sparkle = colorItem.Sparkle }
	end
	return {
		Color = colorItem.Color or Color3.new(1, 1, 0),
		ColorId = colorItem.Id,
		Finish = finish,
		Hat = hat,
		Trail = trail,
		Dunk = dunk,
		Celebration = celebration,
	}
end

-- What a player's duck wears: their equipped items, falling back to defaults for anything they
-- can't use (a lapsed VIP colour, say).
function Shop.lookFor(player: Player): Ducks.Look
	local profile = PlayerData.get(player)
	local vip = isVip(player)
	local picks: { [string]: string } = {}
	for _, kind in S.Kinds do
		local id = if profile then profile.Equip[kind] else nil
		local item = Catalog.get(id)
		if profile and item and item.Kind == kind and Catalog.canUse(item, profile.Owned, vip) then
			picks[kind] = item.Id
		else
			picks[kind] = S.Defaults[kind]
		end
	end
	return lookFromIds(picks.Hat, picks.Color, picks.Trail, picks.Dunk, picks.Celebration)
end

local function randomOf(list: { Catalog.Item }): string
	return list[rng:NextInteger(1, #list)].Id
end

-- Bots wear random items (shop ones included) so players see what's for sale.
function Shop.botLook(): Ducks.Look
	local hats = Catalog.ofKind("Hat")
	local colors = {}
	for _, item in Catalog.ofKind("Color") do
		if not item.Vip and not Catalog.isEarned(item) then
			table.insert(colors, item)
		end
	end
	local trails = {}
	for _, item in Catalog.ofKind("Trail") do
		if item.Price > 0 then
			table.insert(trails, item)
		end
	end
	local dunks = {}
	for _, item in Catalog.ofKind("Dunk") do
		if item.Price > 0 then
			table.insert(dunks, item)
		end
	end
	local trail = if #trails > 0 and rng:NextNumber() < S.BotTrailChance then randomOf(trails) else S.Defaults.Trail
	local dunk = if #dunks > 0 and rng:NextNumber() < S.BotDunkChance then randomOf(dunks) else S.Defaults.Dunk
	local picks = Config.Cutscene.BotPicks
	local celebration = if #picks > 0 then picks[rng:NextInteger(1, #picks)] else S.Defaults.Celebration
	return lookFromIds(randomOf(hats), randomOf(colors), trail, dunk, celebration)
end

-- Bring the player's duck (if they have one) up to their current look. Trail, dunk and VIP are
-- attributes and change at once; a new hat or colour rebuilds the duck's parts, at most once per
-- RestyleCooldown (the latest pick wins) and never during the goal replay, which hides the live
-- ducks' parts and would show freshly built ones.
local function rebuildBody(player: Player)
	local duck = Ducks.forPlayer(player)
	if not duck then
		return
	end
	local look = Shop.lookFor(player)
	local m = duck.Model
	if m:GetAttribute("Hat") ~= look.Hat or m:GetAttribute("ColorId") ~= look.ColorId then
		Ducks.restyle(duck, look)
		lastRestyle[player] = os.clock()
	end
end

-- the goal replay, or the celebration cutscene: both hide the live ducks and show clones
local function inReplay(): boolean
	local st = matchState
	if st == nil then
		return false
	end
	local cut = st:GetAttribute("Cutscene")
	return st:GetAttribute("State") == "Replay" or (type(cut) == "string" and cut ~= "")
end

local function refreshDuck(player: Player)
	local duck = Ducks.forPlayer(player)
	if not duck then
		return
	end
	local look = Shop.lookFor(player)
	local m = duck.Model
	m:SetAttribute("Trail", look.Trail)
	m:SetAttribute("Dunk", look.Dunk)
	m:SetAttribute("Celebration", look.Celebration)
	m:SetAttribute("Vip", isVip(player))
	if m:GetAttribute("Hat") == look.Hat and m:GetAttribute("ColorId") == look.ColorId then
		return
	end
	if restyleQueued[player] then
		return -- the queued rebuild will pick up the latest look
	end
	restyleQueued[player] = true
	task.spawn(function()
		while player.Parent and (os.clock() - (lastRestyle[player] or -math.huge) < S.RestyleCooldown or inReplay()) do
			task.wait(0.2)
		end
		restyleQueued[player] = nil
		if player.Parent then
			rebuildBody(player)
		end
	end)
end

function Shop.refresh(player: Player)
	refreshDuck(player)
end

-- Match calls this when a player's duck is spawned, so it wears their look from the start.
function Shop.onDuckSpawned(duck: Ducks.Duck)
	local player = duck.Player
	if player then
		duck.Model:SetAttribute("Vip", isVip(player))
	end
end

----------------------------------------------------------------------------------------------------
-- Requests
----------------------------------------------------------------------------------------------------

local function allow(player: Player): boolean
	local n = (requests[player] or 0) + 1
	requests[player] = n
	return n <= S.RequestsPerSecond
end

local function reply(player: Player, ok: boolean, message: string)
	resultRemote:FireClient(player, ok, message)
end

local function onBuy(player: Player, id: unknown)
	if not allow(player) then
		return
	end
	local item = Catalog.get(id)
	local profile = PlayerData.get(player)
	if not item or not profile then
		return
	end
	if not PlayerData.canSpend(player) then
		reply(player, false, S.NoSaveBuyText)
		return
	end
	if item.Vip then
		reply(player, false, "That one comes with VIP.")
		return
	end
	if Catalog.isEarned(item) and not profile.Owned[item.Id] then
		reply(player, false, item.Name .. " can't be bought: earn it by playing!")
		return
	end
	if Catalog.canUse(item, profile.Owned, isVip(player)) then
		reply(player, false, "You already have " .. item.Name .. ".")
		return
	end
	if item.Price <= 0 then
		return
	end
	if profile.Bread < item.Price then
		reply(player, false, string.format("You need %d more %s.", item.Price - profile.Bread, currency()))
		return
	end
	profile.Bread -= item.Price
	profile.Owned[item.Id] = true
	-- buying equips it right away
	profile.Equip[item.Kind] = item.Id
	PlayerData.changed(player)
	refreshDuck(player)
	reply(player, true, "Got " .. item.Name .. "!")
	Analytics.spend(player, item.Price, item.Kind, item.Id)
	if PlayerData.getFlag(player, "FirstBuyDone") ~= true then
		PlayerData.setFlag(player, "FirstBuyDone", true)
		Analytics.onboarding(player, "FirstShopBuy")
	end
end

local function onEquip(player: Player, id: unknown)
	if not allow(player) then
		return
	end
	local item = Catalog.get(id)
	local profile = PlayerData.get(player)
	if not item or not profile then
		return
	end
	if not Catalog.canUse(item, profile.Owned, isVip(player)) then
		reply(player, false, if item.Vip then "That one comes with VIP." else "You don't own that yet.")
		return
	end
	if profile.Equip[item.Kind] == item.Id then
		return
	end
	profile.Equip[item.Kind] = item.Id
	PlayerData.changed(player)
	refreshDuck(player)
end

----------------------------------------------------------------------------------------------------
-- Robux: Bread bundles and the VIP pass
----------------------------------------------------------------------------------------------------

type Bundle = { ProductId: number, Robux: number, Bread: number, Name: string, Items: { string }? }

local function bundleFor(productId: number): Bundle?
	if productId <= 0 then
		return nil
	end
	if S.StarterPack.ProductId == productId then
		return S.StarterPack
	end
	for _, b in S.Bundles do
		if b.ProductId == productId then
			return b
		end
	end
	return nil
end

local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local bundle = bundleFor(tonumber(info.ProductId) or 0)
	if not bundle then
		warn("[Shop] receipt for an unknown product", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- granted when they next join
	end
	-- a purchase right after joining can arrive before the profile has loaded
	local waited = 0
	while not PlayerData.isLoaded(player) and player.Parent and waited < 15 do
		task.wait(0.5)
		waited += 0.5
	end
	local profile = PlayerData.get(player)
	if not profile or not PlayerData.isSaveable(player) then
		-- a temporary profile can't keep it: Roblox offers the receipt again on a later visit
		if profile and player.Parent then
			reply(player, false, S.NoSaveReceiptText)
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if pendingReceipts[purchaseId] then
		-- the same receipt is still being saved: only confirm once that save has gone through
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if PlayerData.hasPurchase(profile, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	pendingReceipts[purchaseId] = true
	local before = profile.Bread
	profile.Bread = math.min(S.MaxBread, profile.Bread + bundle.Bread)
	local granted = profile.Bread - before
	-- fixed items (the Starter Pack): the ones not owned yet
	local newItems: { string } = {}
	for _, id in bundle.Items or {} do
		if Catalog.get(id) and not profile.Owned[id] then
			profile.Owned[id] = true
			table.insert(newItems, id)
		end
	end
	PlayerData.addPurchase(profile, purchaseId)
	PlayerData.changed(player)
	-- the grant must be stored before Roblox is told it went through
	local saved = PlayerData.saveNow(player)
	pendingReceipts[purchaseId] = nil
	if not saved then
		-- take back only this grant (other Bread may have arrived while the save was retrying)
		profile.Bread = math.max(0, profile.Bread - granted)
		for _, id in newItems do
			profile.Owned[id] = nil
		end
		local i = table.find(profile.Purchases, purchaseId)
		if i then
			table.remove(profile.Purchases, i)
		end
		PlayerData.changed(player)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local names: { string } = {}
	for _, id in newItems do
		local it = Catalog.get(id)
		if it then
			table.insert(names, it.Name)
		end
	end
	local extra = if #names > 0 then " and " .. table.concat(names, " + ") else ""
	reply(player, true, string.format("+%d %s%s! Thanks for supporting the game.", bundle.Bread, currency(), extra))
	Analytics.economy(player, "IAP", granted, tostring(bundle.ProductId))
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function setVip(player: Player, on: boolean)
	vipCache[player] = on
	player:SetAttribute("Vip", on)
	refreshDuck(player)
end

local checkVip: (Player) -> ()
checkVip = function(player: Player)
	local passId = S.Vip.PassId
	if passId <= 0 then
		setVip(player, false)
		return
	end
	for attempt = 1, 3 do
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if not player.Parent then
			return
		end
		if ok then
			setVip(player, owns == true)
			return
		end
		task.wait(attempt * 2)
	end
	-- Roblox's service is having trouble: try again in a minute rather than drop their perks
	task.delay(60, function()
		if player.Parent and not vipCache[player] then
			checkVip(player)
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Match hooks
----------------------------------------------------------------------------------------------------

-- The scorer's dunk explosion, drawn by every client at the goal mouth.
function Shop.celebrate(duck: Ducks.Duck?, goalSign: number, team: string)
	local dunk = if duck then duck.Model:GetAttribute("Dunk") else nil
	local item = Catalog.get(dunk)
	if not item or item.Kind ~= "Dunk" or item.Price <= 0 then
		return
	end
	local cf = Geo.goalFrame(goalSign)
	local name = if duck then duck.Name else ""
	celebrateRemote:FireAllClients(item.Id, cf.Position, -cf.LookVector, team, name)
end

local function pickChest(owned: { [string]: boolean }): Catalog.Item?
	local pool: { Catalog.Item } = {}
	local total = 0
	for _, item in Config.Shop.Items do
		if item.Chest and not owned[item.Id] and item.Price > 0 and not Catalog.isEarned(item) then
			table.insert(pool, item)
			total += 1 / item.Price
		end
	end
	if #pool == 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	for _, item in pool do
		roll -= 1 / item.Price
		if roll <= 0 then
			return item
		end
	end
	return pool[#pool]
end

local function statOf(duck: Ducks.Duck, name: string): number
	local v = duck.Model:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

-- How long a player has been in this match: from Match's MatchJoinedAt (os.time, set when they get
-- a duck) when present, else from when they joined the server. Nil when they aren't in the match.
local function secondsInMatch(player: Player): number?
	local inMatch = player:GetAttribute("InMatch")
	if inMatch == false then
		return nil
	end
	local at = player:GetAttribute("MatchJoinedAt")
	if type(at) == "number" then
		return os.time() - at
	end
	local joined = joinedAt[player]
	return if joined then os.clock() - joined else nil
end

-- The reward checks: the player was in the match at least MinSeconds and was active (AFK guard:
-- touched the ball or swam about). Returns (earns, winBonus): winBonus needs a touch or WinDistance.
function Shop.eligible(duck: Ducks.Duck): (boolean, boolean)
	local R = S.Rewards
	local player = duck.Player
	if not player or not PlayerData.get(player) then
		return false, false
	end
	local played = secondsInMatch(player)
	local touched = duck.Touches >= R.ActiveTouches
	local active = touched or duck.Distance >= R.ActiveDistance
	local earns = played ~= nil and played >= R.MinSeconds and active
	return earns, earns and (touched or duck.Distance >= R.WinDistance)
end

-- Pays every player who finished the match and opens their free chest. `scale` (default 1) scales
-- the Bread, e.g. Config.Shop.Rewards.BotDifficultyScale for an easy bot game; `golden` adds the
-- Golden Ball goal Bread. Grants go into the profiles; nothing is sent: Match saves, then calls
-- Shop.sendReward with each payload.
function Shop.rewardMatch(winner: string, mvp: Ducks.Duck?, scale: number?, golden: boolean?): { [Player]: { [string]: any } }
	local R = S.Rewards
	local G = Config.GoldenBall
	local mult = math.clamp(scale or 1, 0, 1)
	local out: { [Player]: { [string]: any } } = {}
	for _, duck in Ducks.List do
		local player = duck.Player
		local profile = if player then PlayerData.get(player) else nil
		local earns, winBonus = Shop.eligible(duck)
		local won = duck.Team == winner and winBonus
		if player and profile and earns then
			local lines: { { any } } = {}
			local total = 0
			local function add(label: string, amount: number)
				if amount > 0 then
					table.insert(lines, { label, amount })
					total += amount
				end
			end
			local goals = statOf(duck, "Goals")
			add("Played", R.Played)
			add("Win", if won then R.Win else 0)
			add("Goals", goals * R.Goal)
			add("Assists", statOf(duck, "Assists") * R.Assist)
			add("Saves", statOf(duck, "Saves") * R.Save)
			add("Shots", statOf(duck, "Shots") * R.Shot)
			add("MVP", if duck == mvp then R.Mvp else 0)
			total = math.floor(math.min(total, R.Cap) * mult + 0.5)
			local vip = isVip(player)
			if vip then
				local bonus = math.floor(total * (S.Vip.BreadMultiplier - 1) + 0.5)
				table.insert(lines, { "VIP bonus", bonus })
				total += bonus
			end
			local matchBread = total
			-- Golden Ball goals: outside the cap
			local goldenBread = if golden then math.min(goals, G.MaxGoals) * G.GoalBread else 0
			if goldenBread > 0 then
				table.insert(lines, { "Golden goals", goldenBread })
				total += goldenBread
			end

			-- free chest: earned only, never sold; the first one is always an item
			local chest: { [string]: any }
			local first = S.Chest.GuaranteedFirst and PlayerData.getFlag(player, "FirstChestDone") ~= true
			local lucky = duck.Touches >= S.Chest.ItemTouches and rng:NextNumber() < S.Chest.ItemChance
			local item = if first or lucky then pickChest(profile.Owned) else nil
			local chestBread = 0
			if item then
				profile.Owned[item.Id] = true
				chest = { Kind = "Item", Id = item.Id }
			else
				chestBread = rng:NextInteger(S.Chest.BreadMin, S.Chest.BreadMax)
				total += chestBread
				chest = { Kind = "Bread", Bread = chestBread }
			end
			if first then
				PlayerData.setFlag(player, "FirstChestDone", true)
			end

			local before = profile.Bread
			profile.Bread = math.min(S.MaxBread, profile.Bread + total)
			profile.Stats.Matches += 1
			profile.Stats.Goals += goals
			if won then
				profile.Stats.Wins += 1
			end
			PlayerData.changed(player)
			-- each event carries the amount really added (after the MaxBread cap) and the running balance
			local running = before
			for _, part in { { "MatchReward", matchBread }, { "GoldenBall", goldenBread }, { "Chest", chestBread } } do
				local added = math.min(part[2] :: number, math.max(0, S.MaxBread - running))
				running += added
				Analytics.economy(player, part[1] :: string, added, nil, running)
			end
			out[player] = { Total = total, Lines = lines, Chest = chest, Vip = vip }
		end
	end
	return out
end

function Shop.sendReward(player: Player, payload: { [string]: any })
	if player.Parent then
		rewardRemote:FireClient(player, payload)
	end
end

----------------------------------------------------------------------------------------------------

function Shop.start()
	matchState = ReplicatedStorage:FindFirstChild("Match") :: Configuration?
	task.spawn(function()
		matchState = ReplicatedStorage:WaitForChild("Match") :: Configuration
	end)
	resultRemote = Net.get(Net.ToClient.ShopResult)
	rewardRemote = Net.get(Net.ToClient.Reward)
	celebrateRemote = Net.get(Net.ToClient.Celebrate)
	Net.get(Net.ToServer.ShopBuy).OnServerEvent:Connect(onBuy)
	Net.get(Net.ToServer.ShopEquip).OnServerEvent:Connect(onEquip)

	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		if not bought or passId ~= S.Vip.PassId or passId <= 0 then
			return
		end
		-- this event can be spoofed: ask Roblox before granting anything
		task.spawn(function()
			local owns = false
			for attempt = 1, 3 do
				local ok, result = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
				end)
				if ok then
					owns = result == true
					break
				end
				task.wait(attempt)
			end
			if not player.Parent then
				return
			end
			if not owns then
				-- not confirmed yet (or spoofed): the normal ownership check tries again shortly
				task.delay(10, function()
					if player.Parent and not vipCache[player] then
						checkVip(player)
					end
				end)
				return
			end
			-- the gold duck goes on straight away
			local profile = PlayerData.get(player)
			if profile then
				profile.Equip.Color = S.Vip.ColorId
				PlayerData.changed(player)
			end
			setVip(player, true)
			reply(player, true, "Welcome to VIP!")
		end)
	end)

	local function onAdded(player: Player)
		joinedAt[player] = os.clock()
		task.spawn(checkVip, player)
	end
	Players.PlayerAdded:Connect(onAdded)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player] = nil
		requests[player] = nil
		vipCache[player] = nil
		lastRestyle[player] = nil
		restyleQueued[player] = nil
	end)
	PlayerData.Loaded.Event:Connect(function(player: Player)
		refreshDuck(player)
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			table.clear(requests)
		end
	end)
end

return Shop
