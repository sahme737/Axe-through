--!strict
-- Plant Pals (docs/PLAN_PALS.md). Monsters, field clears and some free gifts hand out
-- seeds; a seed planted in a greenhouse pot grows in real time (os.time(), so also while
-- the player is away) and hatches into a pal of a random rarity. Pals fill the Pal Book
-- (species x rarity); one of them follows the player and adds a little Wins.
--
-- The server rolls and owns everything. Clients read the "Seeds", "Pots", "Pals" and
-- "EquippedPal" attributes and the Pal remote, and only draw. Pots are stepped on, like
-- the shop pads: there is nothing to press and nothing is ever sold.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Rewards = require(script.Parent.Rewards)
local Analytics = require(script.Parent.Analytics)

local Pals = {}

local C = Config.Pals
local rng = Random.new()

local nextAction: { [Player]: number } = {}
local lastLocked: { [Player]: number } = {}
local lastFull: { [Player]: number } = {}
local lastEquip: { [Player]: number } = {}
local potPos: { Vector3 } = {}

local function fire(player: Player, ...: any)
	Net.get(Net.ToClient.Pal):FireClient(player, ...)
end

-- Puts a seed in the player's bag. Returns false when the bag is full (the player is told,
-- at most every 20 s). `pos` is where the seed pops up in the world, if anywhere.
function Pals.giveSeed(player: Player, s: PlayerData.Session, species: number, royal: boolean, pos: Vector3?): boolean
	local p = s.Profile
	if #p.Seeds >= C.SeedBag then
		local now = os.clock()
		if now - (lastFull[player] or -math.huge) > 20 then
			lastFull[player] = now
			fire(player, "full")
		end
		return false
	end
	local first = p.SeedsFound == 0
	table.insert(p.Seeds, { Species = math.clamp(species, 1, Formulas.palSpeciesCount()), Royal = royal })
	p.SeedsFound += 1
	s.Dirty = true
	fire(player, "seed", species, royal, pos, first)
	Analytics.custom(player, if royal then "RoyalSeedFound" else "SeedFound", species)
	PlayerData.sync(player)
	return true
end

-- A monster of `kind` ("WakeUp" | "Minion" | "Boss") in `zone` was beaten with this player's help.
function Pals.onMonster(player: Player, s: PlayerData.Session, kind: string, zone: number, pos: Vector3)
	local chance = C.SeedChance[kind] or 0
	if s.Profile.SeedsFound == 0 then
		chance = 1 -- the first one is a sure thing, so everybody meets the greenhouse
	end
	if rng:NextNumber() < chance then
		Pals.giveSeed(player, s, Formulas.palSpecies(zone), kind == "Boss", pos)
	end
end

-- The player was paid for clearing the whole field of `zone`.
function Pals.onFieldClear(player: Player, s: PlayerData.Session, zone: number)
	if not C.FieldClearSeed then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	Pals.giveSeed(player, s, Formulas.palSpecies(zone), false, if root then root.Position else nil)
end

-- A free gift with a seed inside: the species of the player's best zone.
function Pals.giftSeed(player: Player, s: PlayerData.Session): boolean
	return Pals.giveSeed(player, s, Formulas.palSpecies(math.clamp(s.Profile.BestZone, 1, Config.Zones.Count)), false, nil)
end

local function rollRarity(p: PlayerData.Profile, royal: boolean): number
	local total = 0
	local rarity = 0
	for i, r in C.Rarities do
		local w = if royal then r.RoyalWeight else r.Weight
		total += w
		if rarity == 0 and w > 0 then
			rarity = i -- the fallback if rounding walks off the end
		end
	end
	local roll = rng:NextNumber() * total
	for i, r in C.Rarities do
		local w = if royal then r.RoyalWeight else r.Weight
		if w > 0 then
			if roll < w then
				rarity = i
				break
			end
			roll -= w
		end
	end
	rarity = math.max(rarity, 1)
	if p.PalPity >= C.PityHatches then
		rarity = math.max(rarity, C.PityRarity)
	end
	return rarity
end

local function plant(player: Player, s: PlayerData.Session, slot: number)
	local p = s.Profile
	local seed = table.remove(p.Seeds, 1)
	local pot = p.Pots[slot]
	if not seed or not pot then
		return
	end
	-- only the very first seed is quick: nothing hatched yet and nothing else growing
	local first = p.PalsHatched == 0 and not seed.Royal
	for _, other in p.Pots do
		if other.Species > 0 then
			first = false
		end
	end
	local grow = Formulas.palGrow(seed.Species, seed.Royal, first)
	pot.Species, pot.Royal, pot.Grow, pot.ReadyAt = seed.Species, seed.Royal, grow, os.time() + grow
	s.Dirty = true
	fire(player, "planted", slot, seed.Species, seed.Royal)
	Analytics.custom(player, "SeedPlanted", seed.Species)
	PlayerData.sync(player)
end

local function harvest(player: Player, s: PlayerData.Session, slot: number, now: number)
	local p = s.Profile
	local pot = p.Pots[slot]
	local species = pot.Species
	local rarity = rollRarity(p, pot.Royal)
	pot.Species, pot.Royal, pot.ReadyAt, pot.Grow = 0, false, 0, 0

	local key = Formulas.palKey(species, rarity)
	local before = PlayerData.palEntries(p)
	local isNew = p.Pals[key] == nil
	p.Pals[key] = (p.Pals[key] or 0) + 1
	p.PalsHatched += 1
	p.PalPity = if rarity >= C.PityRarity then 0 else p.PalPity + 1
	local entries = if isNew then before + 1 else before

	-- one you already have still pays: Wins straight to the bank (you are standing at home)
	local dupWins = 0
	if not isNew then
		local zone = math.clamp(p.BestZone, 1, Config.Zones.Count)
		dupWins = Formulas.zoneWins(zone) * C.Rarities[rarity].DupPlants * Rewards.winsMult(player, s, now)
		PlayerData.addWins(player, dupWins, true)
		Analytics.source(player, dupWins, p.Wins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "PalDuplicate")
	end
	-- the first pal walks with you, and a rarer one takes over from a buddy you have.
	-- A player who sent their buddy home keeps it that way.
	local _, equippedRarity = Formulas.palParse(p.EquippedPal)
	if (p.PalsHatched == 1 and p.EquippedPal == "") or (equippedRarity ~= nil and rarity > equippedRarity) then
		p.EquippedPal = key
	end
	s.Dirty = true
	local potOpened = Formulas.palPotsOpen(entries) > Formulas.palPotsOpen(before)
	fire(player, "hatched", slot, species, rarity, isNew, dupWins, entries, potOpened)
	Analytics.custom(player, "PalHatched", rarity)
	if isNew then
		Analytics.progression(player, "PalBook", entries)
	end
	PlayerData.sync(player)
end

-- The player stands at pot `slot`: pick a grown pal, or plant the oldest seed of the bag.
local function stepOn(player: Player, s: PlayerData.Session, slot: number, now: number)
	local p = s.Profile
	local pot = p.Pots[slot]
	if not pot then
		return
	end
	if slot > Formulas.palPotsOpen(PlayerData.palEntries(p)) then
		if now - (lastLocked[player] or -math.huge) > C.LockedToastEvery then
			lastLocked[player] = now
			Net.get(Net.ToClient.Toast):FireClient(player, string.format("🔒 Collect %d pals to open this pot", C.PotEntries[slot] or 0), "bad")
		end
		return
	end
	if pot.Species > 0 then
		if os.time() >= pot.ReadyAt then
			nextAction[player] = now + C.HarvestGap
			harvest(player, s, slot, now)
		end
	elseif #p.Seeds > 0 then
		nextAction[player] = now + C.ActionGap
		plant(player, s, slot)
	end
end

local function equip(player: Player, key: any)
	local now = os.clock()
	if now - (lastEquip[player] or -math.huge) < 0.3 then
		return
	end
	lastEquip[player] = now
	local s = PlayerData.get(player)
	if not s or type(key) ~= "string" then
		return
	end
	local p = s.Profile
	if key ~= "" and (Formulas.palParse(key) == nil or p.Pals[key] == nil) then
		return
	end
	if p.EquippedPal ~= key then
		p.EquippedPal = key
		s.Dirty = true
		PlayerData.sync(player)
	end
end

function Pals.start()
	for slot = 1, Formulas.palPotCount() do
		potPos[slot] = Formulas.palPotPos(slot)
	end
	Net.get(Net.ToServer.EquipPal).OnServerEvent:Connect(equip)
	Players.PlayerRemoving:Connect(function(player)
		nextAction[player] = nil
		lastLocked[player] = nil
		lastFull[player] = nil
		lastEquip[player] = nil
	end)

	local reach = C.StepRadius * C.StepRadius
	task.spawn(function()
		while true do
			task.wait(0.2)
			local now = os.clock()
			PlayerData.forEach(function(player, s)
				if s.Released or player.Parent == nil or now < (nextAction[player] or 0) or World.Flying[player] then
					return
				end
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local humanoid = char and char:FindFirstChildOfClass("Humanoid")
				if not root or not humanoid or humanoid.Health <= 0 then
					return
				end
				local pos = root.Position
				if not World.isInHub(pos) or pos.Y > C.PotHeight + 9 then
					return
				end
				for slot, at in potPos do
					local dx, dz = pos.X - at.X, pos.Z - at.Z
					if dx * dx + dz * dz <= reach then
						-- one bad pot must not stop the loop for the whole server
						local ok, err = pcall(stepOn, player, s, slot, now)
						if not ok then
							nextAction[player] = now + 2
							warn("[Pals] pot step failed:", err)
						end
						break
					end
				end
			end)
		end
	end)
end

return Pals
