--!strict
-- Quack, emotes and quick-chat phrases. Clients ask; the server checks the request (a known emote
-- id or phrase index, the player has a duck, cooldowns) and tells every client to show it.
-- Phrases are fixed text from Config.Social.Phrases, so nothing a player types reaches anyone.
-- Bots join in: they celebrate goals and say GG at full time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))

local S = Config.Social

local Social = {}

local lastQuack: { [Player]: number } = {}
local lastEmote: { [Player]: number } = {}
local lastChat: { [Player]: number } = {}
local emoteRemote: RemoteEvent
local chatRemote: RemoteEvent
local matchState: Configuration
local rng = Random.new()

local validEmote: { [string]: boolean } = { Quack = true }
for _, e in S.Emotes do
	validEmote[e.Id] = true
end

local function canShow(): boolean
	-- not while the goal replay plays (the live ducks are hidden then)
	return matchState:GetAttribute("State") ~= "Replay"
end

local function onEmote(player: Player, id: unknown)
	if type(id) ~= "string" or not validEmote[id] or not canShow() then
		return
	end
	local duck = Ducks.forPlayer(player)
	if not duck then
		return
	end
	local now = os.clock()
	if id == "Quack" then
		if now - (lastQuack[player] or -math.huge) < S.QuackCooldown then
			return
		end
		lastQuack[player] = now
	else
		if now - (lastEmote[player] or -math.huge) < S.EmoteCooldown then
			return
		end
		lastEmote[player] = now
	end
	emoteRemote:FireAllClients(duck.Model, id)
end

local function onChat(player: Player, index: unknown)
	if type(index) ~= "number" or index ~= index or index % 1 ~= 0 or index < 1 or index > #S.Phrases or not canShow() then
		return
	end
	local duck = Ducks.forPlayer(player)
	if not duck then
		return
	end
	local now = os.clock()
	if now - (lastChat[player] or -math.huge) < S.ChatCooldown then
		return
	end
	lastChat[player] = now
	chatRemote:FireAllClients(duck.Model, index)
end

local function botsCelebrate(team: string)
	for _, duck in Ducks.List do
		if duck.IsBot and duck.Team == team and rng:NextNumber() < S.BotCelebrateChance then
			local model = duck.Model
			task.delay(rng:NextNumber(0.4, 1.4), function()
				if model.Parent and matchState:GetAttribute("State") == "Goal" then
					local pick = if rng:NextNumber() < 0.4 then "Quack" else S.Emotes[rng:NextInteger(1, #S.Emotes)].Id
					emoteRemote:FireAllClients(model, pick)
				end
			end)
		end
	end
end

local function botsSayGG()
	local gg = table.find(S.Phrases, "GG!")
	if not gg then
		return
	end
	for _, duck in Ducks.List do
		if duck.IsBot and rng:NextNumber() < S.BotGGChance then
			local model = duck.Model
			task.delay(rng:NextNumber(0.8, 2.5), function()
				if model.Parent then
					chatRemote:FireAllClients(model, gg)
				end
			end)
		end
	end
end

function Social.start()
	matchState = ReplicatedStorage:WaitForChild("Match") :: Configuration
	emoteRemote = Net.get(Net.Feel.EmotePlayed)
	chatRemote = Net.get(Net.Feel.ChatShown)
	Net.get(Net.Feel.Emote).OnServerEvent:Connect(onEmote)
	Net.get(Net.Feel.QuickChat).OnServerEvent:Connect(onChat)
	-- bots react to goals (the Goal state starts right as the goal is awarded)
	local function scores(): (number, number)
		local b = matchState:GetAttribute("ScoreBlue")
		local r = matchState:GetAttribute("ScoreRed")
		return if type(b) == "number" then b else 0, if type(r) == "number" then r else 0
	end
	local lastBlue, lastRed = scores()
	local function onScore()
		local b, r = scores()
		if b > lastBlue then
			botsCelebrate("Blue")
		elseif r > lastRed then
			botsCelebrate("Red")
		end
		lastBlue, lastRed = b, r
	end
	matchState:GetAttributeChangedSignal("ScoreBlue"):Connect(onScore)
	matchState:GetAttributeChangedSignal("ScoreRed"):Connect(onScore)
	matchState:GetAttributeChangedSignal("State"):Connect(function()
		if matchState:GetAttribute("State") == "Results" then
			botsSayGG()
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		lastQuack[p] = nil
		lastEmote[p] = nil
		lastChat[p] = nil
	end)
end

return Social
