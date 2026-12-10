--!strict
-- Roblox analytics (AnalyticsService), every call wrapped in a pcall so a failing or missing API
-- never breaks the game. Events carry three custom fields: Field01 "Mode-Difficulty" (set by Match),
-- Field02 the device the client reported once (ClientInfo, checked against Config.Analytics.Devices),
-- Field03 the player's match-count bucket (M1-3 / M4-10 / M11+).
--
-- API (callers guard optional use with `if Analytics.fn then`):
--   Analytics.onboarding(player, step)            step number 1-10 or its name in Config.Analytics.Onboarding;
--                                                 each step is logged at most once per server visit, and only
--                                                 for players whose profile was brand new (saved flag OnbNew),
--                                                 so veterans never fill in steps they did long ago
--   Analytics.matchStep(player, stepName)         Match funnel: Kickoff, FirstTouch, Minute2, FullTime,
--                                                 PlayAgain, Home (once per player per match id)
--   Analytics.economy(player, source, amount, sku?, balanceAfter?)   Bread in (MatchReward, Chest, Quest, Streak,
--                                                 LevelUp, GoldenBall, IAP)
--   Analytics.spend(player, amount, kind, itemId) Bread out (ShopBuy)
--   Analytics.progression(player, path, level, name?)  "Level" level-ups, "Ranked" tier-ups
--   Analytics.event(name, player, value?)         custom: MatchEnd, Bonk, ClipStarted, QuestReroll,
--                                                 TutorialSkipped, PostMatchPlayAgain, PostMatchHome
--   Analytics.setMode(kind, difficulty)           Match calls this on configure and each round
--   Analytics.setMatchId(id)                      Match calls this at each round start
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))

local A = Config.Analytics

local Analytics = {}

local modeText = "Online-Medium"
local matchId = ""
local device: { [Player]: string } = {}
local onboarded: { [Player]: { [number]: boolean } } = {}
local funnelDone: { [Player]: { Id: string, Steps: { [string]: boolean } } } = {}

local api = AnalyticsService :: any

local function bucket(player: Player): string
	local profile = PlayerData.get(player)
	local matches = if profile then profile.Stats.Matches else 0
	for _, b in A.Buckets do
		if matches <= b.Max then
			return b.Name
		end
	end
	return "M11+"
end

local function fields(player: Player): { [string]: string }
	return {
		[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = modeText,
		[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = device[player] or "Unknown",
		[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = bucket(player),
	}
end

local function try(what: string, fn: () -> ())
	if not A.Enabled then
		return
	end
	local ok, err = pcall(fn)
	if not ok then
		warn("[Analytics]", what, err)
	end
end

function Analytics.setMode(kind: string, difficulty: string)
	modeText = kind .. "-" .. difficulty
end

function Analytics.setMatchId(id: string)
	matchId = id
end

function Analytics.onboarding(player: Player, step: number | string)
	local n: number? = nil
	if type(step) == "number" then
		n = step
	elseif type(step) == "string" then
		n = table.find(A.Onboarding, step)
	end
	if not n or n < 1 or n > #A.Onboarding or n ~= math.floor(n) or not player.Parent then
		return
	end
	if PlayerData.getFlag(player, "OnbNew") ~= true then
		return
	end
	local done = onboarded[player]
	if not done then
		done = {}
		onboarded[player] = done
	end
	if done[n] then
		return
	end
	done[n] = true
	local stepNumber = n
	try("onboarding", function()
		api:LogOnboardingFunnelStepEvent(player, stepNumber, A.Onboarding[stepNumber], fields(player))
	end)
end

function Analytics.matchStep(player: Player, stepName: string)
	local step = A.MatchFunnel[stepName]
	if not step or matchId == "" or not player.Parent then
		return
	end
	local rec = funnelDone[player]
	if not rec or rec.Id ~= matchId then
		rec = { Id = matchId, Steps = {} }
		funnelDone[player] = rec
	end
	if rec.Steps[stepName] then
		return
	end
	-- PlayAgain and Home share the last step ("PostMatch"): only the first counts, and a custom event
	-- records which one it was
	local postMatch = stepName == "PlayAgain" or stepName == "Home"
	if postMatch and (rec.Steps.Home or rec.Steps.PlayAgain) then
		return
	end
	rec.Steps[stepName] = true
	local id = rec.Id
	local logged = if postMatch then A.PostMatchStep else stepName
	try("matchStep", function()
		api:LogFunnelStepEvent(player, "Match", id, step, logged, fields(player))
	end)
	if postMatch then
		Analytics.event("PostMatch" .. stepName, player, 1)
	end
end

local function balance(player: Player): number
	local profile = PlayerData.get(player)
	return if profile then profile.Bread else 0
end

local SOURCE_TYPES: { [string]: string } = {
	MatchReward = "Gameplay",
	Chest = "Gameplay",
	Quest = "Gameplay",
	Streak = "TimedReward",
	LevelUp = "Gameplay",
	GoldenBall = "Gameplay",
	IAP = "IAP",
}

function Analytics.economy(player: Player, source: string, amount: number, sku: string?, balanceAfter: number?)
	if amount <= 0 or not player.Parent then
		return
	end
	local transaction = SOURCE_TYPES[source] or "Gameplay"
	try("economy", function()
		api:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			A.Currency,
			math.floor(amount),
			math.floor(balanceAfter or balance(player)),
			transaction,
			sku or source,
			fields(player)
		)
	end)
end

function Analytics.spend(player: Player, amount: number, kind: string, itemId: string)
	if amount <= 0 or not player.Parent then
		return
	end
	try("spend", function()
		api:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			A.Currency,
			math.floor(amount),
			balance(player),
			Enum.AnalyticsEconomyTransactionType.Shop.Name,
			kind .. ":" .. itemId,
			fields(player)
		)
	end)
end

function Analytics.progression(player: Player, path: string, level: number, name: string?)
	if not player.Parent then
		return
	end
	try("progression", function()
		api:LogProgressionCompleteEvent(player, path, level, name, fields(player))
	end)
end

function Analytics.event(name: string, player: Player, value: number?)
	if typeof(player) ~= "Instance" or not player.Parent then
		return
	end
	try("event", function()
		api:LogCustomEvent(player, name, value or 1, fields(player))
	end)
end

local function onClientInfo(player: Player, d: unknown)
	if device[player] ~= nil then
		return -- once per join
	end
	if type(d) == "string" and table.find(A.Devices, d) then
		device[player] = d
	else
		device[player] = "Unknown"
	end
end

function Analytics.start()
	Net.get(Net.Meta.ClientInfo).OnServerEvent:Connect(onClientInfo)
	-- the onboarding funnel only follows brand-new profiles: marked once, on the first load of a
	-- profile with no matches played (the flags are saved, so they survive the tutorial teleport)
	local function onLoaded(player: Player)
		if not player.Parent then
			return
		end
		-- a temporary profile (the load failed) is skipped: it would make a veteran look new
		if PlayerData.getFlag(player, "OnbSeen") ~= true and PlayerData.isSaveable(player) then
			local profile = PlayerData.get(player)
			if profile then
				PlayerData.setFlag(player, "OnbSeen", true)
				if profile.Stats.Matches == 0 and PlayerData.getFlag(player, Config.Tutorial.SaveFlag) ~= true then
					PlayerData.setFlag(player, "OnbNew", true)
				end
			end
		end
		Analytics.onboarding(player, 1)
		if player:GetAttribute("Ready") == true then
			Analytics.onboarding(player, 2)
		end
	end
	PlayerData.Loaded.Event:Connect(onLoaded)
	local function onAdded(player: Player)
		if PlayerData.isLoaded(player) then
			onLoaded(player)
		end
		player:GetAttributeChangedSignal("Ready"):Connect(function()
			if player:GetAttribute("Ready") == true then
				Analytics.onboarding(player, 2)
			end
		end)
	end
	Players.PlayerAdded:Connect(onAdded)
	for _, p in Players:GetPlayers() do
		task.spawn(onAdded, p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		device[p] = nil
		onboarded[p] = nil
		funnelDone[p] = nil
	end)
end

return Analytics
