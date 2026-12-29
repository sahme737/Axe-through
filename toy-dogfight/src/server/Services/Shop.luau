--!strict
-- Looks for parts, passes (VIP and sets of looks), and promo codes. Nothing here can ever make a plane stronger or give parts for Robux.
--
--   Shop.isVip(player): boolean            for the slot's Vip attribute (changes are announced through Kits.onChange)
--   Shop.receipt(info)                     MarketplaceService.ProcessReceipt
--
-- Actions: BuyCosmetic {id} -> {id} · Prompt {product} (a key from Config.Shop) · RedeemCode {code} -> {parts, item?}
-- A receipt is confirmed only once the look AND the purchase id are stored. Until then Roblox keeps asking, and the purchase id
-- in the save makes a repeat harmless.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Config = require(Shared.Config.Shop)

export type Code = { parts: number?, item: string?, untilDay: number? } -- untilDay: last UTC day it works (Economy.day)

local MAX_RECEIPTS = 500 -- far more looks than exist

local Shop = {}

-- PROMO CODES, capitals and digits. Kept on the server so nobody can read them out of the game files. Free gifts only.
-- Example: Shop.Codes.FIRSTFLIGHT = { parts = 50 }
Shop.Codes = {} :: { [string]: Code }

local ctx: { [string]: any } = {}
local vip: { [Player]: boolean } = {}

local function product(id: number): Config.Product?
	for _, item in Config.Products do
		if item.id ~= 0 and item.id == id then
			return item
		end
	end
	return nil
end

function Shop.isVip(player: Player): boolean
	local data = ctx.Profile.get(player)
	return data ~= nil and (data.vip or vip[player] == true)
end

-- Passes --------------------------------------------------------------------------------------------------------------

-- The looks are never written into the save as owned: they are there while Roblox says the pass is (a refund or the end of a free
-- trial takes them off again). The save only remembers the last answer, for when Roblox can't be asked.
local function setPass(player: Player, key: string, value: boolean): boolean
	local data = ctx.Profile.get(player)
	if not data then
		return false
	end
	local before = data.passes[key] == true
	data.passes[key] = value or nil
	if key == "vip" then
		vip[player] = value
		data.vip = value
	end
	if before ~= value then
		ctx.Kits.refresh(player) -- takes looks off when it ended, and tells the slot either way
	end
	return before ~= value
end

local function ask(player: Player, id: number): any -- { Owned, Active } or nil
	local ok, answer = pcall(function()
		return MarketplaceService:GetPassOwnershipAsync(player, id)
	end)
	return if ok and type(answer) == "table" then answer else nil
end

-- `bought`: Roblox just reported a purchase. Ask Roblox again rather than trusting the event alone.
local function checkPass(player: Player, pass: Config.Pass, bought: boolean)
	if pass.id == 0 then
		setPass(player, pass.key, false)
		return
	end
	for try = 1, 6 do
		local answer = ask(player, pass.id)
		if ctx.Profile.get(player) == nil then
			return
		end
		if answer and (answer.Active or not bought) then
			if setPass(player, pass.key, answer.Active == true) and bought then
				ctx.Analytics.event(player, "LooksBought", 1, "Pass - " .. pass.key)
			end
			return
		end
		task.wait(2 * try)
	end
	-- No answer: keep what the save said last time
end

-- Receipts -----------------------------------------------------------------------------------------------------------

function Shop.receipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local later, granted = Enum.ProductPurchaseDecision.NotProcessedYet, Enum.ProductPurchaseDecision.PurchaseGranted
	local player = game:GetService("Players"):GetPlayerByUserId(info.PlayerId)
	local item = product(info.ProductId)
	if not player or not item then
		return later
	end
	local data = ctx.Profile.get(player)
	if not data or ctx.Profile.status(player) ~= "ready" then
		return later
	end
	local id = tostring(info.PurchaseId)
	if ctx.Profile.receiptSaved(player, id) then
		return granted
	end
	if not table.find(data.receipts, id) then
		-- No yields from here to the save: the look and the purchase id always travel together
		for _, look in item.grants do
			data.owned[look] = true
		end
		table.insert(data.receipts, id)
		while #data.receipts > MAX_RECEIPTS do
			table.remove(data.receipts, 1)
		end
		ctx.Analytics.event(player, "LooksBought", 1, "Product - " .. item.key)
		ctx.Profile.changed(player)
	end
	ctx.Profile.save(player)
	return if ctx.Profile.receiptSaved(player, id) then granted else later
end

-- Actions ------------------------------------------------------------------------------------------------------------

local function buy(player: Player, data: any, args: { [string]: any }): (any, string?)
	local item = if type(args.id) == "string" then Economy.cosmetic(args.id) else nil
	if not item then
		return nil, "Unknown item"
	end
	if ctx.Profile.owns(data, item.id) then
		return nil, "You already own that"
	elseif item.earn or item.stars then
		return nil, item.earn or "Earn it with stars"
	end
	if Economy.level(data.xp).level < item.level then
		return nil, "Reach level " .. item.level .. " first"
	end
	if not ctx.Profile.spend(player, item.price, item.id) then
		return nil, "Not enough coins yet"
	end
	data.owned[item.id] = true
	ctx.Profile.changed(player)
	return { id = item.id }
end

local function prompt(player: Player, data: any, args: { [string]: any }): (any, string?)
	local key = args.product
	if type(key) ~= "string" then
		return nil, "Unknown item"
	end
	local pass = Config.Passes[key]
	if pass then
		if pass.id == 0 then
			return nil, "Not available yet"
		end
		local spare = #pass.grants > 0 -- never let anyone pay for looks they already earned
		for _, look in pass.grants do
			spare = spare and data.owned[look] == true
		end
		local answer = ask(player, pass.id)
		local owned = if answer then answer.Owned == true else data.passes[key] == true -- someone on a free trial may still buy
		if owned or spare then
			return nil, "You already own that"
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.id)
		return {}
	end
	for _, item in Config.Products do
		if item.key == key and item.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, item.id)
			return {}
		end
	end
	return nil, "Unknown item"
end

local function redeem(player: Player, data: any, args: { [string]: any }): (any, string?)
	local text = args.code
	if type(text) ~= "string" or #text > 40 then
		return nil, "That code doesn't work"
	end
	local name = string.upper((string.gsub(text, "%s", "")))
	local code = Shop.Codes[name]
	if not code then
		return nil, "That code doesn't work"
	end
	if data.codes[name] then
		return nil, "You already used that code"
	end
	if code.untilDay and Economy.day(os.time()) > code.untilDay then
		return nil, "That code has ended"
	end
	data.codes[name] = true
	if code.item and Economy.cosmetic(code.item) then
		data.owned[code.item] = true
	end
	local parts = ctx.Profile.grant(player, "code", code.parts or 0, 0, "TimedReward")
	ctx.Profile.changed(player)
	return { parts = parts, item = code.item }
end

function Shop.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onReady(function(player: Player)
		for _, pass in Config.Passes do
			task.spawn(checkPass, player, pass, false)
		end
	end)
	ctx.Profile.action("BuyCosmetic", buy, { rate = 2, burst = 6 })
	ctx.Profile.action("Prompt", prompt, { rate = 1, burst = 3 })
	ctx.Profile.action("RedeemCode", redeem, { rate = 0.5, burst = 3 })
	MarketplaceService.ProcessReceipt = Shop.receipt
end

function Shop.start(_: any)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		for _, pass in Config.Passes do
			if bought and passId ~= 0 and passId == pass.id then
				checkPass(player, pass, true)
			end
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		vip[player] = nil
	end)
end

return Shop
