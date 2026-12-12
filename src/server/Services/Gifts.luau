--!strict
-- Free gifts for time played this visit (docs/PLAN_FUN.md). The timer starts when the
-- save loads and lives only in the session, so rejoining restarts it at the first gift
-- and there is nothing to gain from hopping servers. The client shows a countdown from
-- the "GiftReadyAt" attribute and asks to open the gift; the server checks the clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local Analytics = require(script.Parent.Analytics)
local Pals = require(script.Parent.Pals)

local Gifts = {}

local lastAsk: { [Player]: number } = {}

local function publish(player: Player, s: PlayerData.Session)
	local left = Formulas.giftAt(s.GiftIndex) - (os.clock() - s.JoinedAt)
	player:SetAttribute("GiftIndex", s.GiftIndex)
	-- server time, so the client's countdown matches whatever its own clock says
	player:SetAttribute("GiftReadyAt", workspace:GetServerTimeNow() + left)
end

local function claim(player: Player)
	local now = os.clock()
	if now - (lastAsk[player] or -math.huge) < 0.5 then
		return
	end
	lastAsk[player] = now
	local s = PlayerData.get(player)
	if not s then
		return
	end
	local index = s.GiftIndex
	if now - s.JoinedAt < Formulas.giftAt(index) then
		publish(player, s) -- the client's clock was ahead: send the real time again
		return
	end
	local p = s.Profile
	local def = Formulas.giftDef(index)
	s.GiftIndex = index + 1
	local zone = math.clamp(p.BestZone, 1, Config.Zones.Count)
	local wins = Formulas.zoneWins(zone) * def.Plants * Rewards.winsMult(player, s, now)
	PlayerData.addWins(player, wins, true)
	Analytics.source(player, wins, p.Wins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Gift")
	Analytics.custom(player, "GiftOpened", index)
	local extra = ""
	if def.Boost == "PowerBoost" or def.Boost == "WinsBoost" then
		local seconds = def.Seconds or 60
		Rewards.giveBoost(player, def.Boost, seconds, Config.Gifts.BoostMult, now)
		extra = string.format("%s %s for %ds!", Formulas.mult(Config.Gifts.BoostMult), if def.Boost == "PowerBoost" then "Power" else "Wins", seconds)
	end
	if def.Seed and Pals.giftSeed(player, s) then
		extra = if extra == "" then "+ 🌱 a seed!" else extra .. "  + 🌱 seed"
	end
	Net.get(Net.ToClient.Gift):FireClient(player, index, wins, extra)
	if def.Chest then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local at = if root then root.Position else Config.World.SpawnPosition + Vector3.new(0, 3, 0)
		Rewards.openChest(player, s, zone, at + Vector3.new(0, 1, 0), now)
	end
	publish(player, s)
	PlayerData.sync(player)
end

function Gifts.start()
	Net.get(Net.ToServer.ClaimGift).OnServerEvent:Connect(claim)
	local function ready(player: Player)
		local s = PlayerData.get(player)
		if s then
			publish(player, s)
		end
	end
	PlayerData.Loaded:Connect(ready)
	for _, player in Players:GetPlayers() do
		ready(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAsk[player] = nil
	end)
end

return Gifts
