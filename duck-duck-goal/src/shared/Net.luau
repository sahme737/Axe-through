--!strict
-- Remote names in one place. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

-- client -> server
Net.ToServer = {
	SetBoost = "SetBoost", -- (on: boolean) the meter itself is counted on the server
	SkipReplay = "SkipReplay", -- () this player is done with the goal replay (skipped or finished)
	Lobby = "Lobby", -- (action: string, arg: unknown) home screen, squads, tutorial (Session.luau)
	ShopBuy = "ShopBuy", -- (itemId: string) buy a cosmetic with Bread
	ShopEquip = "ShopEquip", -- (itemId: string) wear an owned cosmetic
}

-- server -> client
Net.ToClient = {
	Goal = "Goal", -- (scoringTeam: string, scorer: string, assist: string, speed: number, position: Vector3)
	Feed = "Feed", -- (name: string, team: string, kind: string, detail: string, points: number)
	BallHit = "BallHit", -- (position: Vector3, speed: number, power: number, duck: Model) speed = ball speed after the hit; power = how hard the duck hit it (closing speed, capped); duck = who hit it
	MatchEnd = "MatchEnd", -- (winner: string, mvp: string)
	Notice = "Notice", -- (kind: string, a: unknown, b: unknown) home screen: squad invites, toasts, teleports
	ShopResult = "ShopResult", -- (ok: boolean, message: string)
	Reward = "Reward", -- ({ Total, Lines = { {label, amount} }, Chest = { Kind, Id?, Bread? }, Vip })
	Celebrate = "Celebrate", -- (dunkId: string, mouth: Vector3, outward: Vector3, team: string, scorer: string)
}

-- game feel and social (Services/Feel, Services/Social)
Net.Feel = {
	-- client -> server
	Emote = "Emote", -- (id: string) "Quack" or a Config.Social.Emotes id; validated and rate-limited
	QuickChat = "QuickChat", -- (index: number) into Config.Social.Phrases; validated and rate-limited
	-- server -> client
	Trick = "Trick", -- (duck: Model, names: { string }, points: number, combo: number)
	NearMiss = "NearMiss", -- (goalSign: number, position: Vector3)
	EmotePlayed = "EmotePlayed", -- (duck: Model, id: string)
	ChatShown = "ChatShown", -- (duck: Model, index: number)
}

local FOLDER = "Remotes"

function Net.setup(): Folder
	assert(RunService:IsServer(), "Net.setup is server-only")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for _, name in Net.ToServer do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	for _, name in Net.ToClient do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	for _, name in Net.Feel do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
	return folder
end

function Net.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
