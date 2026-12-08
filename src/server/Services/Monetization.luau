--!strict
-- Game passes (2x Wins, Auto-Collect) and the Wins Pack product.
-- All ids are 0 until Syed creates them; with id 0 nothing here does anything.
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

-- Grants a developer product. Returns true only once the grant is saved, so
-- Roblox is never told "Granted" for something the player could lose.
local inFlight: { [string]: boolean } = {}

local function grantProduct(player: Player, productId: number, purchaseId: string): boolean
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
	if productId ~= Config.Products.WinsPack.Id or productId == 0 then
		return false
	end
	local amount = Config.Products.WinsPack.BestZonePlants * Formulas.zoneWins(p.BestZone)
	PlayerData.addWins(player, amount, false) -- bought Wins don't rank on the board
	table.insert(p.Receipts, 1, purchaseId)
	while #p.Receipts > Config.ReceiptHistory do
		table.remove(p.Receipts)
	end
	PlayerData.sync(player)
	-- no rollback on a failed save: the Wins and the receipt stay together in memory,
	-- and Roblox's retry takes the "granted before" path above
	local saved = if RunService:IsStudio() and PlayerData.isOffline() then true else PlayerData.saveNow(player)
	if saved then
		Analytics.source(player, amount, p.Wins, Enum.AnalyticsEconomyTransactionType.IAP.Name, "WinsPack")
	end
	return saved
end

function Monetization.start()
	PlayerData.Loaded:Connect(function(player: Player)
		refreshPasses(player)
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local s = PlayerData.get(player)
		if not purchased or not s or passId == 0 then
			return
		end
		-- set directly: UserOwnsGamePassAsync can return a cached false right after buying
		if passId == Config.Passes.DoubleWins.Id then
			s.DoubleWins = true
		elseif passId == Config.Passes.AutoCollect.Id then
			s.AutoCollect = true
		end
		PlayerData.sync(player)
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
		local ok, granted = pcall(grantProduct, player, receipt.ProductId, purchaseId)
		inFlight[purchaseId] = nil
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
					local amount = PlayerData.bank(player, true)
					if amount > 0 then
						Net.get(Net.ToClient.Toast):FireClient(player, "Auto +" .. Formulas.short(amount) .. " Wins", "auto")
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
