--!strict
-- Game passes, developer products, cosmetic axe skins, the Premium bonus and the optional
-- rewarded video ad. All ids are 0 until Syed creates them; with id 0 nothing here does anything.
-- Nothing random is ever sold.
local AdService = game:GetService("AdService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)
local Quests = require(script.Parent.Quests)

local Monetization = {}

local Pa = Config.Passes
local Pr = Config.Products

local function toast(player: Player, text: string, kind: string)
	Net.get(Net.ToClient.Toast):FireClient(player, text, kind)
end

local function ownsPass(player: Player, id: number): boolean
	if id == 0 then
		return false
	end
	for attempt = 1, 3 do -- a failed lookup would cost a paying owner their perk all session
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok then
			return owns == true
		end
		task.wait(attempt)
	end
	return false
end

-- Sets the session flag for a pass id. Returns true if the id was one of ours.
local function setPass(s: PlayerData.Session, passId: number, owned: boolean): boolean
	if passId == 0 then
		return false
	end
	if passId == Pa.DoubleWins.Id then
		s.DoubleWins = owned
	elseif passId == Pa.AutoCollect.Id then
		s.AutoCollect = owned
	elseif passId == Pa.ExtraAxe.Id then
		s.ExtraAxe = owned
	elseif passId == Pa.Vip.Id then
		s.Vip = owned
	elseif passId == Pa.FastWalk.Id then
		s.FastWalk = owned
	elseif passId == Pa.TurboSpin.Id then
		s.TurboSpin = owned
	else
		for i, skin in Config.AxeSkins do
			if skin.PassId == passId then
				s.OwnedSkins[i] = if owned then true else nil
				return true
			end
		end
		return false
	end
	return true
end

local function refreshPasses(player: Player)
	local s = PlayerData.get(player)
	if not s then
		return
	end
	-- only ever turn flags on here: a slow lookup must not undo a purchase made meanwhile
	for _, id in { Pa.DoubleWins.Id, Pa.AutoCollect.Id, Pa.ExtraAxe.Id, Pa.Vip.Id, Pa.FastWalk.Id, Pa.TurboSpin.Id } do
		if id ~= 0 and ownsPass(player, id) then
			setPass(s, id, true)
		end
	end
	for _, skin in Config.AxeSkins do
		if skin.PassId ~= 0 and ownsPass(player, skin.PassId) then
			setPass(s, skin.PassId, true)
		end
	end
	s.Premium = player.MembershipType == Enum.MembershipType.Premium
	PlayerData.sync(player)
end

----------------------------------------------------------------------
-- Developer products. Returns true only once the grant is saved, so Roblox is
-- never told "Granted" for something the player could lose.
----------------------------------------------------------------------
local inFlight: { [string]: boolean } = {}

local packs = { Pr.WinsPack, Pr.WinsPackBig, Pr.WinsPackHuge }
local boostProducts = { Pr.Boost15, Pr.Boost5 }

-- Applies the product to the profile. Returns (granted, analytics sku, Wins amount).
local function applyProduct(player: Player, s: PlayerData.Session, productId: number): (boolean, string, number)
	local p = s.Profile
	for _, pack in packs do
		if pack.Id ~= 0 and pack.Id == productId then
			local amount = pack.BestZonePlants * Formulas.zoneWins(p.BestZone)
			PlayerData.addWins(player, amount, false) -- bought Wins don't rank on the board
			toast(player, "+" .. Formulas.short(amount) .. " Wins!", "good")
			return true, pack.Name, amount
		end
	end
	for _, boost in boostProducts do
		if boost.Id ~= 0 and boost.Id == productId then
			p.BoostUntil = math.max(p.BoostUntil, os.time()) + boost.Minutes * 60 -- stacks time
			s.Dirty = true
			toast(player, string.format("%s Wins for %d min!", Formulas.mult(Pr.BoostMult), boost.Minutes), "good")
			return true, boost.Name, 0
		end
	end
	return false, "", 0
end

local function grantProduct(player: Player, productId: number, purchaseId: string, channel: string): boolean
	local s = PlayerData.get(player)
	if not s then
		return false
	end
	local p = s.Profile
	-- a session that can't save must not grant (it would be lost on leave)
	if not s.CanSave and not (RunService:IsStudio() and PlayerData.isOffline()) then
		return false
	end
	if table.find(p.Receipts, purchaseId) then
		-- granted before; only confirm once that grant is on disk
		if s.Dirty and not PlayerData.isOffline() then
			return PlayerData.saveNow(player)
		end
		return true
	end
	local granted, sku, amount = applyProduct(player, s, productId)
	if not granted then
		return false
	end
	table.insert(p.Receipts, 1, purchaseId)
	while #p.Receipts > Config.ReceiptHistory do
		table.remove(p.Receipts)
	end
	PlayerData.sync(player)
	-- no rollback on a failed save: the grant and the receipt stay together in memory,
	-- and Roblox's retry takes the "granted before" path above
	local saved = if RunService:IsStudio() and PlayerData.isOffline() then true else PlayerData.saveNow(player)
	if saved then
		if amount > 0 then
			Analytics.source(player, amount, p.Wins, Enum.AnalyticsEconomyTransactionType.IAP.Name, sku)
		end
		Analytics.custom(player, if channel == "AdReward" then "AdRewardGranted" else "ProductBought", productId)
	end
	return saved
end

----------------------------------------------------------------------
-- Skins (cosmetic): equip one you own, or 0 for none
----------------------------------------------------------------------
local lastRequest: { [Player]: number } = {}
local function allow(player: Player): boolean
	local now = os.clock()
	if now - (lastRequest[player] or 0) < 1 / Config.RequestsPerSecond then
		return false
	end
	lastRequest[player] = now
	return true
end

local function equipSkin(player: Player, raw: unknown)
	if not allow(player) or typeof(raw) ~= "number" then
		return
	end
	local index = raw :: number
	if index ~= index or index % 1 ~= 0 or index < 0 or index > #Config.AxeSkins then
		return
	end
	local s = PlayerData.get(player)
	if not s or (index ~= 0 and not s.OwnedSkins[index]) then
		return
	end
	s.Profile.EquippedSkin = index
	PlayerData.markDirty(player)
	PlayerData.sync(player)
end

----------------------------------------------------------------------
-- Rewarded ad: the client only asks; the server checks and plays it. The reward is
-- granted by Roblox through ProcessReceipt (channel AdReward), never from the result.
----------------------------------------------------------------------
local lastAd: { [Player]: number } = {}
local adBusy: { [Player]: boolean } = {}

local function requestAd(player: Player)
	local a = Config.Ads
	if not a.Enabled or Pr.Boost5.Id == 0 or not allow(player) or adBusy[player] then
		return
	end
	local now = os.clock()
	if now - (lastAd[player] or -math.huge) < a.Cooldown then
		local left = math.ceil(a.Cooldown - (now - (lastAd[player] or now)))
		toast(player, string.format("Next ad in %d:%02d", left // 60, left % 60), "bad")
		return
	end
	lastAd[player] = now
	player:SetAttribute("AdReadyAt", workspace:GetServerTimeNow() + a.Cooldown)
	adBusy[player] = true
	local ok, result = pcall(function()
		local reward = AdService:CreateAdRewardFromDevProductId(Pr.Boost5.Id)
		if a.PlacementId ~= 0 then
			return AdService:ShowRewardedVideoAdAsync(player, reward, a.PlacementId)
		end
		return AdService:ShowRewardedVideoAdAsync(player, reward)
	end)
	adBusy[player] = nil
	if not player.Parent then
		lastAd[player] = nil -- left mid-ad: PlayerRemoving already cleaned up
		return
	end
	if not ok or result ~= Enum.ShowAdResult.ShowCompleted then
		-- not shown or closed early: let them try again soon
		lastAd[player] = now - a.Cooldown + 30
		player:SetAttribute("AdReadyAt", workspace:GetServerTimeNow() + 30)
	end
	Analytics.custom(player, "AdShown", if ok and result == Enum.ShowAdResult.ShowCompleted then 1 else 0)
end

function Monetization.start()
	PlayerData.Loaded:Connect(function(player: Player)
		refreshPasses(player)
	end)
	Players.PlayerMembershipChanged:Connect(function(player)
		local s = PlayerData.get(player)
		if s then
			s.Premium = player.MembershipType == Enum.MembershipType.Premium
			PlayerData.sync(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		lastAd[player] = nil
		adBusy[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local s = PlayerData.get(player)
		if not purchased or not s then
			return
		end
		-- set directly: UserOwnsGamePassAsync can return a cached false right after buying
		if setPass(s, passId, true) then
			toast(player, "Thanks for your support!", "good")
			PlayerData.sync(player)
		end
	end)
	Net.get(Net.ToServer.EquipSkin).OnServerEvent:Connect(equipSkin)
	Net.get(Net.ToServer.RequestAd).OnServerEvent:Connect(function(player)
		task.spawn(requestAd, player)
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local purchaseId = tostring(receipt.PurchaseId)
		if inFlight[purchaseId] then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		inFlight[purchaseId] = true
		-- Roblox re-sends pending receipts right at join, before the save has loaded
		local waited = 0
		while player.Parent and not PlayerData.get(player) and waited < 60 do
			waited += task.wait(0.5)
		end
		local channel = if receipt.ProductPurchaseChannel == Enum.ProductPurchaseChannel.AdReward then "AdReward" else "Robux"
		local ok, granted = pcall(grantProduct, player, receipt.ProductId, purchaseId, channel)
		inFlight[purchaseId] = nil
		if ok and granted then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Auto-Collect: bank pending Wins on a timer for pass owners
	task.spawn(function()
		while true do
			task.wait(Pa.AutoCollect.Interval)
			PlayerData.forEach(function(player, s)
				if s.AutoCollect and s.PendingWins > 0 then
					local amount = PlayerData.bank(player, true)
					if amount > 0 then
						Net.get(Net.ToClient.Toast):FireClient(player, "Auto +" .. Formulas.short(amount) .. " Wins", "auto")
						Analytics.banked(player, amount, s.Profile.Wins)
						Analytics.step(player, "FirstBank")
						-- a "bring Wins home" quest given before the pass was bought still moves
						-- (same minimum haul as walking it home)
						local best = math.clamp(s.Profile.BestZone, 1, Config.Zones.Count)
						if amount >= Formulas.zoneWins(best) * Config.Quests.BankMinPlants then
							Quests.progress(player, "Bank", 1)
						end
						PlayerData.sync(player)
					end
				end
			end)
		end
	end)
end

return Monetization
