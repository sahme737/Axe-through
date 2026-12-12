--!strict
-- Instant rewards: crits, lucky gems and chests, timed boosts and combo bonuses.
-- The server rolls everything and pays out at once; the client only animates it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local Cosmetics = require(script.Parent.Cosmetics)
local Analytics = require(script.Parent.Analytics)

local Rewards = {}

type Boosts = { PowerUntil: number, PowerMult: number, WinsUntil: number, WinsMult: number }

local boosts: { [Player]: Boosts } = {}
local lastChest: { [Player]: number } = {}
local rng = Random.new()

local function boostsFor(player: Player): Boosts
	local b = boosts[player]
	if not b then
		b = { PowerUntil = 0, PowerMult = 1, WinsUntil = 0, WinsMult = 1 }
		boosts[player] = b
	end
	return b
end

function Rewards.powerMult(player: Player, now: number): number
	local b = boosts[player]
	return if b and b.PowerUntil > now then b.PowerMult else 1
end

-- Every Wins multiplier for chopping: the 2x Wins pass, a chest boost, a bought or
-- ad boost (saved, so it survives a rejoin), the Premium bonus and the pal that follows you.
function Rewards.winsMult(player: Player, s: PlayerData.Session, now: number): number
	local pass = if s.DoubleWins then Config.Passes.DoubleWins.Mult else 1
	local b = boosts[player]
	local boost = if b and b.WinsUntil > now then b.WinsMult else 1
	local paid = if s.Profile.BoostUntil > os.time() then Config.Products.BoostMult else 1
	local premium = if s.Premium then Config.Premium.WinsMult else 1
	return pass * boost * paid * premium * Formulas.palWinsMult(s.Profile.EquippedPal)
end

function Rewards.rollCrit(): boolean
	return rng:NextNumber() < Config.Crit.Chance
end

-- Adds `seconds` of a boost (stacking time, not strength) and tells clients when it ends.
local function giveBoost(player: Player, kind: string, seconds: number, mult: number, now: number)
	local b = boostsFor(player)
	local serverNow = workspace:GetServerTimeNow()
	if kind == "PowerBoost" then
		b.PowerUntil = math.max(b.PowerUntil, now) + seconds
		b.PowerMult = mult
		player:SetAttribute("PowerBoostEnds", serverNow + (b.PowerUntil - now))
	else
		b.WinsUntil = math.max(b.WinsUntil, now) + seconds
		b.WinsMult = mult
		player:SetAttribute("WinsBoostEnds", serverNow + (b.WinsUntil - now))
	end
end

Rewards.giveBoost = giveBoost

-- Every XP multiplier a player carries: rebirths, the equipped aura, VIP and the Pal Book.
function Rewards.xpMult(s: PlayerData.Session): number
	local p = s.Profile
	local aura = Config.Auras[p.EquippedAura]
	return Formulas.rebirthMult(p.Rebirths)
		* (if aura then aura.Mult else 1)
		* (if s.Vip then Config.Passes.Vip.XpMult else 1)
		* Formulas.palBookMult(PlayerData.palEntries(p))
end

-- Gem drops are counted by the quests (set by Quests.start; Rewards can't require Quests,
-- which needs Rewards for its chests).
Rewards.onGem = nil :: ((Player) -> ())?

local function pickChestReward(): Config.ChestReward
	local list = Config.Drops.ChestRewards
	local total = 0
	for _, r in list do
		total += r.Weight
	end
	local roll = rng:NextNumber() * total
	for _, r in list do
		roll -= r.Weight
		if roll <= 0 then
			return r
		end
	end
	return list[1]
end

local function openChest(player: Player, s: PlayerData.Session, zone: number, pos: Vector3, now: number)
	local p = s.Profile
	local reward = pickChestReward()
	local kind = reward.Kind
	local amount = 0
	local text = ""
	if kind == "Trail" then
		local free: number? = nil
		for i in Config.Trails do
			if not table.find(p.OwnedTrails, i) then
				free = i
				break
			end
		end
		if free then
			local def = Config.Trails[free]
			table.insert(p.OwnedTrails, free)
			local current = Config.Trails[p.EquippedTrail]
			if not current or def.Mult > current.Mult then
				p.EquippedTrail = free
			end
			PlayerData.markDirty(player)
			Cosmetics.apply(player)
			Analytics.step(player, "FirstTrail")
			text = "Free trail: " .. def.Name .. "!"
		else
			kind = "Wins"
			amount = Formulas.zoneWins(zone) * Config.Drops.TrailFallbackPlants
		end
	elseif kind == "PowerBoost" or kind == "WinsBoost" then
		local seconds = reward.Seconds or 30
		local mult = reward.Mult or 2
		giveBoost(player, kind, seconds, mult, now)
		text = string.format("%s %s for %ds!", Formulas.mult(mult), if kind == "PowerBoost" then "Power" else "Wins", seconds)
	else
		amount = Formulas.zoneWins(zone) * (reward.Plants or 40)
	end
	if kind == "Wins" then
		amount *= Rewards.winsMult(player, s, now)
		PlayerData.addWins(player, amount, true)
		Analytics.source(player, amount, p.Wins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Chest")
		text = "+" .. Formulas.short(amount) .. " Wins"
	end
	Net.get(Net.ToClient.Drop):FireClient(player, "chest", pos, amount, kind, text)
end

-- Monsters.luau pays a chest to everyone who helped beat a boss.
Rewards.openChest = openChest

-- Called for each plant a player breaks. Returns true if a gem dropped
-- (Chop caps gems per tick with allowGem).
function Rewards.onKill(player: Player, s: PlayerData.Session, zone: number, pos: Vector3, now: number, allowGem: boolean): boolean
	local d = Config.Drops
	if now - (lastChest[player] or -math.huge) >= d.ChestCooldown and rng:NextNumber() < d.ChestChance then
		lastChest[player] = now
		openChest(player, s, zone, pos, now)
		return false
	end
	if allowGem and rng:NextNumber() < d.GemChance then
		local amount = Formulas.zoneWins(zone) * d.GemPlants * Rewards.winsMult(player, s, now)
		s.PendingWins += amount
		Net.get(Net.ToClient.Drop):FireClient(player, "gem", pos, amount)
		if Rewards.onGem then
			Rewards.onGem(player)
		end
		return true
	end
	return false
end

-- Pays every combo milestone crossed between `before` and `after` chops (one banner,
-- named after the highest). `zone` is the highest zone broken this tick.
function Rewards.onCombo(player: Player, s: PlayerData.Session, before: number, after: number, zone: number, now: number)
	local c = Config.Combo
	local hit: number? = nil
	local plants = 0
	for i, m in c.Milestones do
		if before < m and after >= m then
			hit = i
			plants += c.BonusPlants[i] or 0
		end
	end
	if not hit then
		return
	end
	local bonus = Formulas.zoneWins(zone) * plants * Rewards.winsMult(player, s, now)
	s.PendingWins += bonus
	Net.get(Net.ToClient.Combo):FireClient(player, c.Milestones[hit], c.Words[hit] or "WOW!", bonus)
end

function Rewards.start()
	Players.PlayerRemoving:Connect(function(player)
		boosts[player] = nil
		lastChest[player] = nil
	end)
end

return Rewards
