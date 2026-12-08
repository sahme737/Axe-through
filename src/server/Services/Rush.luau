--!strict
-- Side-by-side competition on one server:
--   * Live server board: every player's plants chopped since joining ("ServerChops"
--     attribute, replicated to everyone); the leader wears a crown.
--   * Golden Rush: every few minutes a race starts for the whole server. Each zone
--     gets extra golden plants; most golden plants chopped in the time wins.
-- Race state lives in workspace attributes: RushState ("idle" | "soon" | "live"),
-- RushAt (server time the current phase ends). Scores are the "RushScore" attribute.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Analytics = require(script.Parent.Analytics)

local Rush = {}

local R = Config.Rush
local live = false
local serverChops: { [Player]: number } = {}
local rushScores: { [Player]: number } = {}

function Rush.isLive(): boolean
	return live
end

-- Called once per chop tick with the plants a player broke.
function Rush.onKills(player: Player, kills: number, goldenKills: number)
	local total = (serverChops[player] or 0) + kills
	serverChops[player] = total
	player:SetAttribute("ServerChops", total)
	if live and goldenKills > 0 then
		local score = (rushScores[player] or 0) + goldenKills
		rushScores[player] = score
		player:SetAttribute("RushScore", score)
	end
end

local function setPhase(state: string, seconds: number)
	workspace:SetAttribute("RushState", state)
	workspace:SetAttribute("RushAt", workspace:GetServerTimeNow() + seconds)
end

local function finish()
	live = false
	World.setGoldenTarget(Config.Golden.PerZone)
	setPhase("idle", R.Interval)

	type Entry = { Player: Player, Score: number }
	local ranking: { Entry } = {}
	for player, score in rushScores do
		if player.Parent == Players and score >= R.MinScore then
			table.insert(ranking, { Player = player, Score = score })
		end
	end
	table.sort(ranking, function(a, b)
		return a.Score > b.Score
	end)

	local top: { { Name: string, Score: number } } = {}
	for i = 1, math.min(3, #ranking) do
		table.insert(top, { Name = ranking[i].Player.DisplayName, Score = ranking[i].Score })
	end

	local placeOf: { [Player]: number } = {}
	local podium = #Players:GetPlayers() >= R.MinPlayersForPodium
	for i, e in ranking do
		placeOf[e.Player] = i
		local s = PlayerData.get(e.Player)
		if s then
			local plants = if podium then (R.PrizePlants[i] or R.JoinPlants) else R.JoinPlants
			local prize = Formulas.zoneWins(s.Profile.BestZone) * plants
			PlayerData.addWins(e.Player, prize, true)
			Analytics.source(e.Player, prize, s.Profile.Wins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "GoldenRush")
			PlayerData.sync(e.Player)
			-- below the podium player count every scorer is "joined in" (place shown as 4+)
			Net.get(Net.ToClient.Rush):FireClient(e.Player, "end", top, if podium then i else math.max(i, 4), prize)
		end
	end
	-- players who didn't score still see the podium
	for _, player in Players:GetPlayers() do
		if not placeOf[player] then
			Net.get(Net.ToClient.Rush):FireClient(player, "end", top, 0, 0)
		end
	end
	table.clear(rushScores)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("RushScore", nil)
	end
end

local function runRace()
	setPhase("soon", R.Warning)
	Net.get(Net.ToClient.Rush):FireAllClients("warn", R.Warning)
	task.wait(R.Warning)

	table.clear(rushScores)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("RushScore", 0)
	end
	live = true
	World.setGoldenTarget(R.GoldenPerZone)
	setPhase("live", R.Duration)
	Net.get(Net.ToClient.Rush):FireAllClients("start", R.Duration)
	task.wait(R.Duration)
	finish()
end

----------------------------------------------------------------------
-- Crown over the leader's head (only with 2+ players, so a solo player
-- doesn't get a meaningless crown). During a rush it follows the race leader.
----------------------------------------------------------------------
local crownOn: Player? = nil

local function removeCrown(player: Player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local crown = head and head:FindFirstChild("LeaderCrown")
	if crown then
		crown:Destroy()
	end
end

local function addCrown(player: Player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head or head:FindFirstChild("LeaderCrown") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "LeaderCrown"
	gui.Size = UDim2.fromScale(3, 3)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "👑"
	label.TextScaled = true
	label.Font = Config.Ui.Font
	label.Parent = gui
	gui.Adornee = head
	gui.Parent = head
end

local function updateCrown()
	local leader: Player? = nil
	if #Players:GetPlayers() >= 2 then
		local scores = if live then rushScores else serverChops
		local best = 0
		for player, score in scores do
			if score > best and player.Parent == Players then
				best = score
				leader = player
			end
		end
	end
	if crownOn and crownOn ~= leader then
		removeCrown(crownOn)
	end
	crownOn = leader
	if leader then
		addCrown(leader) -- also re-adds it after a respawn
	end
end

function Rush.start()
	workspace:SetAttribute("RushState", "idle")
	workspace:SetAttribute("RushAt", workspace:GetServerTimeNow() + R.FirstDelay)
	Players.PlayerRemoving:Connect(function(player)
		serverChops[player] = nil
		rushScores[player] = nil
		if crownOn == player then
			crownOn = nil
		end
	end)
	task.spawn(function()
		task.wait(R.FirstDelay)
		while true do
			local ok, err = pcall(runRace)
			if not ok then
				warn("[Rush] race failed: " .. tostring(err))
				live = false
				World.setGoldenTarget(Config.Golden.PerZone)
				setPhase("idle", R.Interval)
			end
			task.wait(R.Interval)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.ServerBoard.CrownSeconds)
			pcall(updateCrown)
		end
	end)
end

return Rush
