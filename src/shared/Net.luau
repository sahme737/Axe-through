--!strict
-- Remote names in one place. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

-- client -> server
Net.ToServer = {
	BuyTrail = "BuyTrail", -- (index: number)
	EquipTrail = "EquipTrail", -- (index: number)
	BuyAura = "BuyAura", -- (index: number)
	EquipAura = "EquipAura", -- (index: number)
	Rebirth = "Rebirth", -- ()
	ClaimDaily = "ClaimDaily", -- ()
	EquipSkin = "EquipSkin", -- (index: number, 0 = none)
	RequestAd = "RequestAd", -- () play the rewarded ad (server checks product id and cooldown)
	IntroDone = "IntroDone", -- (skipped: boolean, second: number?) the first-join intro ended; only sets IntroSeen
}

-- server -> client
Net.ToClient = {
	Chopped = "Chopped", -- ({ x, y, z, zone, xp, flags, ... }) batched each tick; flags: 1 = crit, 2 = golden
	Toast = "Toast", -- (text: string, kind: string)
	LevelUp = "LevelUp", -- (oldLevel, newLevel, axesGained, totalAxes)
	Banked = "Banked", -- (wins: number)
	SpeedUp = "SpeedUp", -- (mult: number)
	DailyClaimed = "DailyClaimed", -- (day: number, amount: number)
	Drop = "Drop", -- (kind "gem" | "chest", pos: Vector3, amount: number, rewardKind: string?, rewardText: string?)
	Combo = "Combo", -- (milestone: number, word: string, bonusWins: number)
	-- ("woke", bossName, zoneName) | ("defeated", name, boss, wins, xp, helpers, pos) | ("blocked", gateText)
	-- | ("bonked", seconds) | ("sap", pos, heal) | ("knock", velocity)
	Monster = "Monster",
	Rush = "Rush", -- ("warn", seconds) | ("start", seconds) | ("end", top: { {Name, Score} }, place: number, prize: number)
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
	folder.Parent = ReplicatedStorage
	return folder
end

function Net.get(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(FOLDER)
	return folder:WaitForChild(name) :: RemoteEvent
end

return Net
