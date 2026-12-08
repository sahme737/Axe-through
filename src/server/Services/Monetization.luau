--!strict
-- Game passes (2x Wins, Auto-Collect) and the Wins Pack product.
-- All ids are 0 until Syed creates them; with id 0 nothing here does anything.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)

local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)

local Monetization = {}

local function ownsPass(player: Player, id: number): boolean
	if id == 0 then
		return false
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	return ok and owns == true
end

local function refreshPasses(player: Player)
	local s = PlayerData.get(player)
	if not s then
		return
	end
	s.DoubleWins = ownsPass(player, Config.Passes.DoubleWins.Id)
	s.AutoCollect = ownsPass(player, Config.Passes.AutoCollect.Id)
	PlayerData.sync(player)
end

-- Grants a developer product. Returns true when the grant is saved.
local function grantProduct(player: Player, productId: number, purchaseId: string): boolean
	local s = PlayerData.get(player)
	if not s then
		return false
	end
	local p = s.Profile
	if table.find(p.Receipts, purchaseId) then
		return true -- already granted (Roblox retried the receipt)
	end
	if productId == Config.Products.WinsPack.Id and productId ~= 0 then
		local amount = Config.Products.WinsPack.BestZonePlants * Formulas.zoneWins(p.BestZone)
		PlayerData.addWins(player, amount, false) -- bought Wins don't rank on the board
		Analytics.source(player, amount, p.Wins, Enum.AnalyticsEconomyTransactionType.IAP.Name, "WinsPack")
	else
		return false
	end
	table.insert(p.Receipts, 1, purchaseId)
	while #p.Receipts > Config.ReceiptHistory do
		table.remove(p.Receipts)
	end
	if not PlayerData.saveNow(player) then
		-- roll back so a retry doesn't double-grant
		table.remove(p.Receipts, 1)
		local amount = Config.Products.WinsPack.BestZonePlants * Formulas.zoneWins(p.BestZone)
		p.Wins = math.max(0, p.Wins - amount)
		PlayerData.sync(player)
		return false
	end
	PlayerData.sync(player)
	return true
end

function Monetization.start()
	PlayerData.Loaded:Connect(function(player: Player)
		refreshPasses(player)
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and (passId == Config.Passes.DoubleWins.Id or passId == Config.Passes.AutoCollect.Id) then
			refreshPasses(player)
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, granted = pcall(grantProduct, player, receipt.ProductId, tostring(receipt.PurchaseId))
		if ok and granted then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Auto-Collect: bank pending Wins on a timer for pass owners
	task.spawn(function()
		while true do
			task.wait(Config.Passes.AutoCollect.Interval)
			PlayerData.forEach(function(player, s)
				if s.AutoCollect and s.PendingWins > 0 then
					local amount = PlayerData.bank(player)
					if amount > 0 then
						Analytics.banked(player, amount, s.Profile.Wins)
						Analytics.step(player, "FirstBank")
						PlayerData.sync(player)
					end
				end
			end)
		end
	end)
end

return Monetization
