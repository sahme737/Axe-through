--!strict
-- Remote names in one place. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

-- client -> server
Net.ToServer = {
	SetBoost = "SetBoost", -- (on: boolean) the meter itself is counted on the server
	SkipReplay = "SkipReplay", -- (phase: string?) a skip vote: "Celebrate" (the goal celebration cutscene) or "Replay"
	-- (nil = "Replay"; the goal replay also sends it when it reaches its end). Match counts a majority.
	Lobby = "Lobby", -- (action: string, arg: unknown) home screen, squads, tutorial (Session.luau)
	ShopBuy = "ShopBuy", -- (itemId: string) buy a cosmetic with Bread
	ShopEquip = "ShopEquip", -- (itemId: string) wear an owned cosmetic
	Trailer = "Trailer", -- (action: string, arg: unknown) trailer capture tools; the server ignores it outside Studio
}

-- server -> client
Net.ToClient = {
	Goal = "Goal", -- (scoringTeam: string, scorer: string, assist: string, speed: number, position: Vector3, goalId: number)
	Feed = "Feed", -- (name: string, team: string, kind: string, detail: string, points: number)
	BallHit = "BallHit", -- (position: Vector3, speed: number, power: number, duck: Model) speed = ball speed after the hit; power = how hard the duck hit it (closing speed, capped); duck = who hit it
	MatchEnd = "MatchEnd", -- (winner: string, mvp: string)
	Notice = "Notice", -- (kind: string, a: unknown, b: unknown) home screen: squad invites, toasts, teleports
	ShopResult = "ShopResult", -- (ok: boolean, message: string)
	Reward = "Reward", -- ({ Total, Lines = { {label, amount} }, Chest = { Kind, Id?, Bread? }, Vip })
	Celebrate = "Celebrate", -- (dunkId: string, mouth: Vector3, outward: Vector3, team: string, scorer: string)
	Cutscene = "Cutscene", -- (id: string, scorer: Model, mates: { Model }, foes: { Model }, goalSign: number, team: string, delay: number)
	-- the scorer's celebration; fired just before Goal. delay = seconds from now to the cut into it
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

-- wave 2 (docs/SPEC_WAVE2.md): progression, results, bonk, client hits
Net.Meta = {
	-- client -> server
	Bonk = "Bonk", -- (victim: Model) attacker's client claims a bonk; server validates (Ducks/Bots, Config.Bonk)
	BallTouch = "BallTouch", -- (clientBallPos: Vector3, duckVel: Vector3, clientDuckPos: Vector3, ballVelBefore: Vector3?) a client claims its own duck's touch (Config.Ball.ClientHit); ballVelBefore only from the ball's owner (Config.Ball.Ownership), who has already applied the kick
	ClientInfo = "ClientInfo", -- (device: string) once per join: "Phone" | "Tablet" | "PC" | "Console" (analytics only)
	Progress = "Progress", -- (action: string, arg: unknown) "Reroll" (slot: number) | "Board"; 2 per second
	SetLook = "SetLook", -- (name: string) Studio only (ignored on live servers): switch the stadium look, Config.Looks
	-- server -> client
	BallKick = "BallKick", -- (normal: Vector3, duckVel: Vector3) to the ball's owner only: run BallPhysics.kick on the ball with this contact (a touch the server detected: a bot, another player, a block)
	Bonked = "Bonked", -- (victim: Model, attacker: Model, dir: Vector3) everyone shows it; the victim's owner applies the spin
	ProgressUpdate = "ProgressUpdate", -- (data: { Quests, Streak, Unlocks, Board? }) this player's meta state
	LevelUp = "LevelUp", -- (level: number, rewards: { { Kind: string, Id: string?, Amount: number? } })
	PlayOfGame = "PlayOfGame", -- (goalId: number, scorer: string, speedKmh: number) at results; clients play their kept clip
	Awards = "Awards", -- (payload: { Players = { { Name, Team, IsBot, Awards = { string }, Highlight: string, Xp: number, RankDelta: number? } }, Winner: string }) results screen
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
	for _, name in Net.Meta do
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
