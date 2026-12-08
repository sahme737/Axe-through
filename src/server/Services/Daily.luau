--!strict
-- Daily reward: claim once per CooldownHours; the streak breaks after StreakWindowHours.
-- Reward = Config.Daily.Rewards[day] x Wins per plant in your best zone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local Analytics = require(script.Parent.Analytics)

local Daily = {}

local lastRequest: { [Player]: number } = {}

local function claim(player: Player)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < 1 then
		return
	end
	lastRequest[player] = now
	local s = PlayerData.get(player)
	if not s then
		return
	end
	local p = s.Profile
	local t = os.time()
	local cooldown = Config.Daily.CooldownHours * 3600
	if p.LastDailyClaim > 0 and t - p.LastDailyClaim < cooldown then
		Net.get(Net.ToClient.Toast):FireClient(player, "Daily reward not ready yet", "bad")
		return
	end
	local window = Config.Daily.StreakWindowHours * 3600
	if p.LastDailyClaim > 0 and t - p.LastDailyClaim <= window then
		p.DailyStreak += 1
	else
		p.DailyStreak = 1
	end
	p.LastDailyClaim = t
	local rewards = Config.Daily.Rewards
	local day = ((p.DailyStreak - 1) % #rewards) + 1
	local amount = rewards[day] * Formulas.zoneWins(p.BestZone)
	PlayerData.addWins(player, amount, true)
	PlayerData.sync(player)
	Net.get(Net.ToClient.DailyClaimed):FireClient(player, day, amount)
	Analytics.custom(player, "DailyClaim", day)
	Analytics.source(player, amount, p.Wins, Enum.AnalyticsEconomyTransactionType.TimedReward.Name, "DailyDay" .. day)
end

function Daily.start()
	Net.get(Net.ToServer.ClaimDaily).OnServerEvent:Connect(claim)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return Daily
