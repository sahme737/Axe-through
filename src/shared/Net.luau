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
	ClaimGift = "ClaimGift", -- () open the free gift (the server checks the play time)
	EquipPal = "EquipPal", -- (key: string) the pal that follows you, "" = none (must be in your Pal Book)
	Throw = "Throw", -- () fling your axes at the nearest monster (the server picks it; cooldown)
}

-- server -> client
Net.ToClient = {
	Chopped = "Chopped", -- ({ x, y, z, zone, xp, flags, ... }) batched each tick; flags: 1 = crit, 2 = golden, 4 = overkill
	Toast = "Toast", -- (text: string, kind: string)
	LevelUp = "LevelUp", -- (oldLevel, newLevel, axesGained, totalAxes)
	Banked = "Banked", -- (wins: number)
	SpeedUp = "SpeedUp", -- (mult: number)
	DailyClaimed = "DailyClaimed", -- (day: number, amount: number)
	Drop = "Drop", -- (kind "gem" | "chest", pos: Vector3, amount: number, rewardKind: string?, rewardText: string?)
	Combo = "Combo", -- (milestone: number, word: string, bonusWins: number)
	-- ("woke", bossName, zoneName) | ("defeated", name, boss, wins, xp, helpers, pos) | ("blocked", gateText)
	-- | ("bonked", seconds) | ("sap", pos, heal) | ("knock", velocity)
	-- | ("stagger", bossName, pos, wins) | ("weak", pos, mult)
	Monster = "Monster",
	Rush = "Rush", -- ("warn", seconds) | ("start", seconds) | ("end", top: { {Name, Score} }, place: number, prize: number)
	Gift = "Gift", -- (index: number, wins: number, extra: string) a free gift was opened
	Quest = "Quest", -- (text: string, wins: number, questsDone: number, chest: boolean) a quest was finished and paid
	FieldClear = "FieldClear", -- (zone: number, wins: number, first: boolean, stars: number)
	-- ("seed", species, royal, pos: Vector3?, first: boolean) | ("full") | ("planted", slot, species, royal)
	-- | ("hatched", slot, species, rarity, isNew, dupWins, entries, potOpened: boolean)
	Pal = "Pal",
	Launch = "Launch", -- (from: Vector3, to: Vector3, seconds: number, arc: number, kind "Home" | "Out")
	Thrown = "Thrown", -- (thrower: Player, to: Vector3, flySeconds: number, atMonster: boolean) to everyone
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
