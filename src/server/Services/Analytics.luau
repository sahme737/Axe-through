--!strict
-- Thin, pcall-wrapped AnalyticsService helpers: the onboarding funnel (each step
-- logged once per player, remembered in the profile) and economy events.
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent.PlayerData)

local Analytics = {}

local lastBankLog: { [Player]: number } = {}
local bankedSinceLog: { [Player]: number } = {}

function Analytics.step(player: Player, stepName: string)
	if not Config.Analytics.Enabled then
		return
	end
	local s = PlayerData.get(player)
	if not s or s.Profile.Funnel[stepName] then
		return
	end
	local index = table.find(Config.Analytics.Funnel, stepName)
	if not index then
		return
	end
	s.Profile.Funnel[stepName] = true
	PlayerData.markDirty(player)
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, index, stepName)
		end)
	end)
end

local function economy(player: Player, flow: Enum.AnalyticsEconomyFlowType, amount: number, balance: number, transactionType: string, sku: string)
	if not Config.Analytics.Enabled or amount <= 0 then
		return
	end
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogEconomyEvent(player, flow, "Wins", math.floor(amount), math.floor(balance), transactionType, sku)
		end)
	end)
end

function Analytics.source(player: Player, amount: number, balance: number, transactionType: string, sku: string)
	economy(player, Enum.AnalyticsEconomyFlowType.Source, amount, balance, transactionType, sku)
end

function Analytics.sink(player: Player, amount: number, balance: number, transactionType: string, sku: string)
	economy(player, Enum.AnalyticsEconomyFlowType.Sink, amount, balance, transactionType, sku)
end

-- Banking happens often; group it to one economy event per player per interval.
function Analytics.banked(player: Player, amount: number, balance: number)
	bankedSinceLog[player] = (bankedSinceLog[player] or 0) + amount
	local now = os.clock()
	if now - (lastBankLog[player] or 0) >= Config.Analytics.EconomyBankInterval then
		lastBankLog[player] = now
		local total = bankedSinceLog[player]
		bankedSinceLog[player] = 0
		Analytics.source(player, total, balance, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "BankWins")
	end
end

function Analytics.progression(player: Player, path: string, level: number)
	if not Config.Analytics.Enabled then
		return
	end
	-- levelName is required in practice: an empty one logs "Event field levelName is invalid"
	local levelName = string.format("%s %d", path, level)
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogProgressionCompleteEvent(player, path, level, levelName)
		end)
	end)
end

function Analytics.custom(player: Player, name: string, value: number)
	if not Config.Analytics.Enabled then
		return
	end
	task.spawn(function()
		pcall(function()
			AnalyticsService:LogCustomEvent(player, name, value)
		end)
	end)
end

function Analytics.forget(player: Player)
	lastBankLog[player] = nil
	bankedSinceLog[player] = nil
end

return Analytics
