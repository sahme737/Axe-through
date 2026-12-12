--!strict
-- Loads, holds and saves each player's progress. The server is the only writer;
-- clients read state from attributes on their Player object.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

export type Profile = {
	Version: number,
	Level: number,
	Xp: number,
	Wins: number,
	Rebirths: number,
	OwnedAxes: { number },
	OwnedTrails: { number },
	OwnedAuras: { number },
	EquippedAxe: number,
	EquippedTrail: number, -- 0 = none
	EquippedAura: number, -- 0 = none
	TotalChopped: number,
	-- Version 2
	WinsEarned: number, -- lifetime Wins from play (ranks the global board; packs excluded)
	BestZone: number,
	DailyStreak: number, -- days claimed in the current streak
	LastDailyClaim: number, -- os.time() of the last claim, 0 = never
	Receipts: { string }, -- last purchase ids granted (idempotent ProcessReceipt)
	Badges: { [string]: boolean },
	Funnel: { [string]: boolean },
	-- Version 3
	EquippedSkin: number, -- 0 = none (cosmetic axe skin, Config.AxeSkins)
	BoostUntil: number, -- os.time() when a bought / ad 2x Wins boost ends, 0 = none
	BossGates: { number }, -- boss zones whose gate this player has opened (plant monsters)
	IntroSeen: boolean, -- watched or skipped the first-join intro trailer (no version bump: v3 keeps unknown fields)
	-- Version 4 (package 1)
	Quests: { Quest }, -- the active quick quests (Quests.luau fills and replaces them)
	QuestsDone: number,
	ZoneStars: { number }, -- zones whose whole field this player has cleared at least once
	-- Version 5 (package 2, Plant Pals; Pals.luau owns the rules)
	Seeds: { Seed }, -- the seed bag, oldest first
	Pots: { Pot }, -- one per greenhouse pot; Species 0 = empty
	Pals: { [string]: number }, -- Pal Book: "species_rarity" -> how many hatched
	EquippedPal: string, -- the buddy that follows you, "" = none
	PalPity: number, -- hatches in a row below the pity rarity
	SeedsFound: number,
	PalsHatched: number,
}

export type Seed = { Species: number, Royal: boolean }
export type Pot = { Species: number, Royal: boolean, ReadyAt: number, Grow: number } -- ReadyAt: os.time()

export type Quest = { Kind: string, Goal: number, Progress: number, Zone: number }

export type Session = {
	Profile: Profile,
	CanSave: boolean,
	Dirty: boolean,
	PendingWins: number,
	SpeedMult: number,
	Streak: number,
	LastChop: number,
	Saving: boolean,
	Released: boolean,
	FinalSaved: boolean,
	DoubleWins: boolean,
	AutoCollect: boolean,
	ExtraAxe: boolean,
	Vip: boolean,
	FastWalk: boolean,
	TurboSpin: boolean,
	Premium: boolean,
	OwnedSkins: { [number]: boolean },
	JoinedAt: number, -- os.clock() when the profile loaded (free gift timer)
	GiftIndex: number, -- the next free gift of this visit (1-based)
}

local PlayerData = {}

local sessions: { [Player]: Session } = {}
local store: DataStore? = nil
local loadedSignal = Instance.new("BindableEvent")
PlayerData.Loaded = loadedSignal.Event -- (player)
local introSignal = Instance.new("BindableEvent")
PlayerData.IntroFinished = introSignal.Event -- (player, skipped: boolean, second: number) for analytics

local function emptyPots(): { Pot }
	local pots = {}
	for i = 1, Formulas.palPotCount() do
		pots[i] = { Species = 0, Royal = false, ReadyAt = 0, Grow = 0 }
	end
	return pots
end

local function defaultProfile(): Profile
	return {
		Version = 5,
		Level = 1,
		Xp = 0,
		Wins = 0,
		Rebirths = 0,
		OwnedAxes = { 1 },
		OwnedTrails = {},
		OwnedAuras = {},
		EquippedAxe = 1,
		EquippedTrail = 0,
		EquippedAura = 0,
		TotalChopped = 0,
		WinsEarned = 0,
		BestZone = 1,
		DailyStreak = 0,
		LastDailyClaim = 0,
		Receipts = {},
		Badges = {},
		Funnel = {},
		EquippedSkin = 0,
		BoostUntil = 0,
		BossGates = {},
		IntroSeen = false,
		Quests = {},
		QuestsDone = 0,
		ZoneStars = {},
		Seeds = {},
		Pots = emptyPots(),
		Pals = {},
		EquippedPal = "",
		PalPity = 0,
		SeedsFound = 0,
		PalsHatched = 0,
	}
end

local function boolMap(v: any): { [string]: boolean }
	local out = {}
	if type(v) == "table" then
		for k, flag in v do
			if type(k) == "string" and flag == true then
				out[k] = true
			end
		end
	end
	return out
end

-- Fill missing fields and drop bad values from older or hand-edited saves.
local function reconcile(raw: any): Profile
	local p = defaultProfile()
	if type(raw) ~= "table" then
		return p
	end
	local function num(key: string, min: number, max: number)
		local v = raw[key]
		if type(v) == "number" and v == v and v >= min and v <= max then
			(p :: any)[key] = v
		end
	end
	local function list(key: string, maxIndex: number)
		local v = raw[key]
		if type(v) == "table" then
			local out = {}
			for _, i in v do
				if type(i) == "number" and i >= 1 and i <= maxIndex and i % 1 == 0 and not table.find(out, i) then
					table.insert(out, i)
				end
			end
			(p :: any)[key] = out
		end
	end
	num("Level", 1, 1e6)
	num("Xp", 0, math.huge)
	num("Wins", 0, math.huge)
	num("Rebirths", 0, 1e6)
	num("TotalChopped", 0, math.huge)
	list("OwnedAxes", #Config.Axes)
	list("OwnedTrails", #Config.Trails)
	list("OwnedAuras", #Config.Auras)
	if not table.find(p.OwnedAxes, 1) then
		table.insert(p.OwnedAxes, 1)
	end
	num("EquippedAxe", 1, #Config.Axes)
	num("EquippedTrail", 0, #Config.Trails)
	num("EquippedAura", 0, #Config.Auras)
	if not table.find(p.OwnedAxes, p.EquippedAxe) then
		p.EquippedAxe = 1
	end
	if p.EquippedTrail ~= 0 and not table.find(p.OwnedTrails, p.EquippedTrail) then
		p.EquippedTrail = 0
	end
	if p.EquippedAura ~= 0 and not table.find(p.OwnedAuras, p.EquippedAura) then
		p.EquippedAura = 0
	end

	-- Version 2 fields
	num("WinsEarned", 0, math.huge)
	num("BestZone", 1, 1e4)
	num("DailyStreak", 0, 1e6)
	num("LastDailyClaim", 0, 1e11)
	p.Badges = boolMap(raw.Badges)
	p.Funnel = boolMap(raw.Funnel)
	if type(raw.Receipts) == "table" then
		for _, id in raw.Receipts do
			if type(id) == "string" and #p.Receipts < Config.ReceiptHistory then
				table.insert(p.Receipts, id)
			end
		end
	end

	-- migrate v1 -> v2: count current Wins as earned, and mark funnel steps the
	-- player already passed so the funnel only measures new players
	local version = if type(raw.Version) == "number" then raw.Version else 1
	if version < 2 then
		p.WinsEarned = p.Wins
		p.BestZone = 1
		local f = p.Funnel
		f.Joined = true
		if p.TotalChopped > 0 then
			f.FirstChop = true
		end
		if p.Level >= 5 or p.Rebirths > 0 then
			f.SecondAxe = true
		end
		if p.Wins > 0 or p.TotalChopped > 0 then
			f.FirstBank = true
		end
		if #p.OwnedAxes > 1 then
			f.FirstAxeBought = true
		end
		if #p.OwnedTrails > 0 then
			f.FirstTrail = true
		end
		if p.Rebirths > 0 then
			f.FirstRebirth = true
		end
	end
	-- Version 3 fields (ownership of the skin is re-checked against the pass on join)
	num("EquippedSkin", 0, #Config.AxeSkins)
	if p.EquippedSkin % 1 ~= 0 then
		p.EquippedSkin = 0
	end
	num("BoostUntil", 0, 1e11)
	list("BossGates", 1e4)
	-- saves from before boss gates: anyone who already chopped past a boss zone has its gate open
	for _, k in Config.Monsters.BossZones do
		if p.BestZone > k and not table.find(p.BossGates, k) then
			table.insert(p.BossGates, k)
		end
	end
	-- intro trailer: saves from before it that already have progress count as seen
	if raw.IntroSeen == true or (raw.IntroSeen == nil and (p.TotalChopped > 0 or p.Rebirths > 0)) then
		p.IntroSeen = true
	end
	-- Version 4 fields: quests are checked against Config (a removed kind is dropped and refilled)
	num("QuestsDone", 0, 1e9)
	p.QuestsDone = math.floor(p.QuestsDone)
	list("ZoneStars", 1e4)
	if type(raw.Quests) == "table" then
		for _, q in raw.Quests do
			if #p.Quests >= Config.Quests.Slots then
				break
			end
			if
				type(q) == "table"
				and type(q.Kind) == "string"
				and Formulas.questDef(q.Kind) ~= nil
				and type(q.Goal) == "number"
				and q.Goal == q.Goal
				and q.Goal >= 1
				and q.Goal <= 1e6
				and type(q.Progress) == "number"
				and q.Progress == q.Progress
				and q.Progress >= 0
			then
				local zone = if type(q.Zone) == "number" and q.Zone == q.Zone then math.clamp(math.floor(q.Zone), 1, Config.Zones.Count) else 1
				table.insert(p.Quests, { Kind = q.Kind, Goal = math.floor(q.Goal), Progress = math.min(math.floor(q.Progress), math.floor(q.Goal)), Zone = zone })
			end
		end
	end
	-- Version 5 fields: Plant Pals. Anything that isn't a real species / rarity is dropped.
	local species = Formulas.palSpeciesCount()
	local function whole(v: any, min: number, max: number): number?
		return if type(v) == "number" and v == v and v >= min and v <= max then math.floor(v) else nil
	end
	if type(raw.Seeds) == "table" then
		for _, seed in raw.Seeds do
			local sp = type(seed) == "table" and whole(seed.Species, 1, species)
			if sp and #p.Seeds < Config.Pals.SeedBag then
				table.insert(p.Seeds, { Species = sp, Royal = seed.Royal == true })
			end
		end
	end
	if type(raw.Pots) == "table" then
		for i, pot in p.Pots do
			local saved = raw.Pots[i]
			local sp = type(saved) == "table" and whole(saved.Species, 1, species)
			local readyAt = type(saved) == "table" and whole(saved.ReadyAt, 0, 1e11)
			local grow = type(saved) == "table" and whole(saved.Grow, 1, 1e6)
			if sp and readyAt and grow then
				-- never further away than a fresh planting, so a bad value can't jam the pot
				pot.Species, pot.Royal, pot.ReadyAt, pot.Grow = sp, saved.Royal == true, math.min(readyAt, os.time() + grow), grow
			end
		end
	end
	if type(raw.Pals) == "table" then
		for key, count in raw.Pals do
			local n = whole(count, 1, 1e9)
			local sp, rarity = Formulas.palParse(key)
			if n and sp and rarity then
				local clean = Formulas.palKey(sp, rarity) -- "03_2" and "3_2" are the same pal
				p.Pals[clean] = math.min((p.Pals[clean] or 0) + n, 1e9)
			end
		end
	end
	if type(raw.EquippedPal) == "string" and p.Pals[raw.EquippedPal] ~= nil then
		p.EquippedPal = raw.EquippedPal
	end
	num("PalPity", 0, 1e6)
	num("SeedsFound", 0, 1e9)
	num("PalsHatched", 0, 1e9)
	p.PalPity, p.SeedsFound, p.PalsHatched = math.floor(p.PalPity), math.floor(p.SeedsFound), math.floor(p.PalsHatched)
	-- keep fields this server doesn't know (saved by a newer server during an update),
	-- so an old server can't wipe them
	for k, v in raw do
		if type(k) == "string" and k ~= "Lock" and (p :: any)[k] == nil then
			(p :: any)[k] = v
		end
	end
	p.Version = math.max(5, if type(raw.Version) == "number" then raw.Version else 5)
	return p
end

local function keyFor(player: Player): string
	return "p_" .. player.UserId
end

local function withRetries<T>(label: string, fn: () -> T): (boolean, T | string)
	local lastErr: any = nil
	for attempt = 1, 4 do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(string.format("[PlayerData] %s failed (try %d): %s", label, attempt, tostring(result)))
		task.wait(attempt * 1.5)
	end
	return false, tostring(lastErr)
end

local function joinList(list: { number }): string
	local parts = table.create(#list)
	for i, v in list do
		parts[i] = tostring(v)
	end
	return table.concat(parts, ",")
end

function PlayerData.sync(player: Player)
	local s = sessions[player]
	if not s then
		return
	end
	local p = s.Profile
	player:SetAttribute("Level", p.Level)
	player:SetAttribute("Xp", p.Xp)
	player:SetAttribute("Wins", p.Wins)
	player:SetAttribute("Rebirths", p.Rebirths)
	player:SetAttribute("PendingWins", s.PendingWins)
	player:SetAttribute("SpeedMult", s.SpeedMult)
	player:SetAttribute("AxeCount", PlayerData.axeCount(s))
	player:SetAttribute("EquippedAxe", p.EquippedAxe)
	player:SetAttribute("EquippedTrail", p.EquippedTrail)
	player:SetAttribute("EquippedAura", p.EquippedAura)
	player:SetAttribute("OwnedAxes", joinList(p.OwnedAxes))
	player:SetAttribute("OwnedTrails", joinList(p.OwnedTrails))
	player:SetAttribute("OwnedAuras", joinList(p.OwnedAuras))
	player:SetAttribute("BestZone", p.BestZone)
	player:SetAttribute("BossGates", joinList(p.BossGates))
	local cooldown = Config.Daily.CooldownHours * 3600
	player:SetAttribute("DailyReadyAt", if p.LastDailyClaim == 0 then 0 else p.LastDailyClaim + cooldown)
	local window = Config.Daily.StreakWindowHours * 3600
	local streakAlive = p.LastDailyClaim > 0 and os.time() - p.LastDailyClaim <= window
	local nextDay = if streakAlive then (p.DailyStreak % #Config.Daily.Rewards) + 1 else 1
	player:SetAttribute("DailyDay", nextDay)
	player:SetAttribute("HasDoubleWins", s.DoubleWins)
	player:SetAttribute("HasAutoCollect", s.AutoCollect)
	player:SetAttribute("HasExtraAxe", s.ExtraAxe)
	player:SetAttribute("HasVip", s.Vip)
	player:SetAttribute("HasFastWalk", s.FastWalk)
	player:SetAttribute("HasTurboSpin", s.TurboSpin)
	player:SetAttribute("IsPremium", s.Premium)
	local skins = {}
	for i in s.OwnedSkins do
		table.insert(skins, i)
	end
	table.sort(skins)
	player:SetAttribute("OwnedSkins", joinList(skins))
	player:SetAttribute("EquippedSkin", if s.OwnedSkins[p.EquippedSkin] then p.EquippedSkin else 0)
	player:SetAttribute("BoostEnds", p.BoostUntil) -- os.time(); clients compare with GetServerTimeNow()
	player:SetAttribute("IntroSeen", p.IntroSeen)
	player:SetAttribute("ZoneStars", joinList(p.ZoneStars))
	player:SetAttribute("QuestsDone", p.QuestsDone)
	-- Plant Pals: "3,3r,5" (r = Royal) | "species:royal:readyAt:grow;..." | "3_2:1;..." | "3_2"
	local seeds = table.create(#p.Seeds)
	for i, seed in p.Seeds do
		seeds[i] = tostring(seed.Species) .. (if seed.Royal then "r" else "")
	end
	player:SetAttribute("Seeds", table.concat(seeds, ","))
	local pots = table.create(#p.Pots)
	for i, pot in p.Pots do
		pots[i] = string.format("%d:%d:%d:%d", pot.Species, if pot.Royal then 1 else 0, pot.ReadyAt, pot.Grow)
	end
	player:SetAttribute("Pots", table.concat(pots, ";"))
	local pals = {}
	for key, count in p.Pals do
		table.insert(pals, key .. ":" .. count)
	end
	table.sort(pals)
	player:SetAttribute("Pals", table.concat(pals, ";"))
	player:SetAttribute("EquippedPal", p.EquippedPal)

	-- player list (leaderstats)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local wins = Instance.new("IntValue")
		wins.Name = "Wins"
		wins.Parent = stats
		local reb = Instance.new("IntValue")
		reb.Name = "Rebirths"
		reb.Parent = stats
		stats.Parent = player
	end
	local winsValue = stats:FindFirstChild("Wins") :: IntValue?
	local rebValue = stats:FindFirstChild("Rebirths") :: IntValue?
	if winsValue then
		winsValue.Value = math.floor(math.min(p.Wins, 2 ^ 53))
	end
	if rebValue then
		rebValue.Value = p.Rebirths
	end
end

-- Different pals in the Pal Book (species x rarity).
function PlayerData.palEntries(p: Profile): number
	local n = 0
	for _ in p.Pals do
		n += 1
	end
	return n
end

-- Axes in the ring: level milestones plus the +1 Axe pass.
function PlayerData.axeCount(s: Session): number
	return Formulas.axeCount(s.Profile.Level) + (if s.ExtraAxe then Config.Passes.ExtraAxe.Axes else 0)
end

function PlayerData.get(player: Player): Session?
	return sessions[player]
end

-- Session lock: each save carries { JobId, Time }. A server only writes while it
-- holds the lock, so a fast server hop can't overwrite newer data with older data.
local LOCK_STALE_SECONDS = 1800

local function lockIsOurs(old: any): boolean
	if type(old) ~= "table" or type(old.Lock) ~= "table" then
		return true
	end
	local lock = old.Lock
	return lock.JobId == game.JobId or os.time() - (tonumber(lock.Time) or 0) > LOCK_STALE_SECONDS
end

-- Called after every successful save (the leaderboards use it to submit scores).
PlayerData.SaveHooks = {} :: { (Player, Profile) -> () }

local function save(player: Player, s: Session, releasing: boolean)
	if not s.CanSave or not store then
		return
	end
	if not releasing and (s.Released or s.Saving or not s.Dirty) then
		return
	end
	if releasing and s.FinalSaved and not s.Dirty then
		return -- BindToClose and PlayerRemoving both ask; one final save is enough
	end
	-- saves never overlap: the final save waits for an in-flight autosave
	while s.Saving do
		task.wait(0.1)
	end
	s.Saving = true
	local dataStore = store :: DataStore
	local snapshot: any = table.clone(s.Profile)
	snapshot.Lock = if releasing then nil else { JobId = game.JobId, Time = os.time() }
	local lostLock = false
	local ok = withRetries("save " .. player.UserId, function()
		dataStore:UpdateAsync(keyFor(player), function(old: any)
			-- our load always writes a lock, so a missing or foreign lock means
			-- another server has written since: never overwrite it
			if type(old) ~= "table" or type(old.Lock) ~= "table" or not lockIsOurs(old) then
				lostLock = true
				return nil
			end
			return snapshot
		end)
		return true
	end)
	s.Saving = false
	if releasing and ok and not lostLock then
		s.FinalSaved = true
	end
	if lostLock then
		warn("[PlayerData] Another server holds the lock for " .. player.UserId .. "; save skipped.")
		s.CanSave = false
	elseif ok then
		s.Dirty = false
		for _, hook in PlayerData.SaveHooks do
			task.spawn(hook, player, s.Profile)
		end
	end
end
PlayerData._save = save

local function releaseLock(player: Player, dataStore: DataStore)
	pcall(function()
		dataStore:UpdateAsync(keyFor(player), function(old: any)
			if type(old) ~= "table" or type(old.Lock) ~= "table" or old.Lock.JobId ~= game.JobId then
				return nil
			end
			old.Lock = nil
			return old
		end)
	end)
end

local function load(player: Player)
	local profile = defaultProfile()
	local canSave = false
	if store then
		local dataStore = store :: DataStore
		local loaded: any = nil
		local claimed = false
		for attempt = 1, 7 do
			local force = attempt == 7 -- after ~30 s, assume the old server died without releasing
			local ok = withRetries("load " .. player.UserId, function()
				dataStore:UpdateAsync(keyFor(player), function(old: any)
					if not force and not lockIsOurs(old) then
						claimed = false
						return nil
					end
					local data: any = if type(old) == "table" then old else {}
					data.Lock = { JobId = game.JobId, Time = os.time() }
					loaded = data
					claimed = true
					return data
				end)
				return true
			end)
			if not ok or claimed or not player.Parent then
				break
			end
			player:SetAttribute("LoadStatus", "Waiting for your save from another server...")
			task.wait(5)
		end
		if claimed then
			profile = reconcile(loaded)
			canSave = true
		else
			warn("[PlayerData] Could not load data; this session will not save so nothing is overwritten.")
		end
	end
	if not player.Parent then
		-- left while loading: give the lock back so their next server doesn't wait
		if canSave and store then
			releaseLock(player, store :: DataStore)
		end
		return
	end
	sessions[player] = {
		Profile = profile,
		CanSave = canSave,
		Dirty = false,
		PendingWins = 0,
		SpeedMult = 1,
		Streak = 0,
		LastChop = 0,
		Saving = false,
		Released = false,
		FinalSaved = false,
		DoubleWins = false,
		AutoCollect = false,
		ExtraAxe = false,
		Vip = false,
		FastWalk = false,
		TurboSpin = false,
		Premium = false,
		OwnedSkins = {},
		JoinedAt = os.clock(),
		GiftIndex = 1,
	}
	PlayerData.sync(player)
	player:SetAttribute("LoadStatus", nil)
	player:SetAttribute("DataLoaded", true)
	loadedSignal:Fire(player)
end

----------------------------------------------------------------------
-- Mutations used by other services
----------------------------------------------------------------------
function PlayerData.addXp(player: Player, amount: number)
	local s = sessions[player]
	if not s then
		return
	end
	local p = s.Profile
	local oldLevel = p.Level
	local oldAxes = PlayerData.axeCount(s)
	p.Xp += amount
	local guard = 0
	while p.Xp >= Formulas.xpToNext(p.Level) and guard < 500 do
		p.Xp -= Formulas.xpToNext(p.Level)
		p.Level += 1
		guard += 1
	end
	s.Dirty = true
	if p.Level ~= oldLevel then
		local newAxes = PlayerData.axeCount(s)
		Net.get(Net.ToClient.LevelUp):FireClient(player, oldLevel, p.Level, newAxes - oldAxes, newAxes)
	end
end

-- earned = true for Wins that come from play (counts toward the global board)
function PlayerData.addWins(player: Player, amount: number, earned: boolean?)
	local s = sessions[player]
	if not s then
		return
	end
	s.Profile.Wins += amount
	if earned then
		s.Profile.WinsEarned += amount
	end
	s.Dirty = true
end

-- Moves pending Wins into the bank. Returns the amount banked (0 if none).
function PlayerData.bank(player: Player, silent: boolean?): number
	local s = sessions[player]
	if not s or s.PendingWins <= 0 then
		return 0
	end
	local amount = s.PendingWins
	s.PendingWins = 0
	PlayerData.addWins(player, amount, true)
	if not silent then
		Net.get(Net.ToClient.Banked):FireClient(player, amount)
	end
	return amount
end

-- True when DataStores are unavailable (unpublished place / API access off).
function PlayerData.isOffline(): boolean
	return store == nil
end

-- Saves immediately (used before confirming a purchase). Returns true on success.
function PlayerData.saveNow(player: Player): boolean
	local s = sessions[player]
	if not s or not s.CanSave or not store then
		return false
	end
	while s.Saving do
		task.wait(0.1)
	end
	if s.Released then
		return false
	end
	s.Dirty = true
	PlayerData._save(player, s, false)
	return s.CanSave and not s.Dirty
end

function PlayerData.spendWins(player: Player, amount: number): boolean
	local s = sessions[player]
	if not s or s.Profile.Wins < amount then
		return false
	end
	s.Profile.Wins -= amount
	s.Dirty = true
	return true
end

function PlayerData.markDirty(player: Player)
	local s = sessions[player]
	if s then
		s.Dirty = true
	end
end

function PlayerData.forEach(fn: (Player, Session) -> ())
	for player, s in sessions do
		fn(player, s)
	end
end

-- The client says the first-join intro ended (watched or skipped). The only thing it
-- can change is IntroSeen false -> true, once per session; the arguments are only
-- used for analytics and are type- and range-checked.
local introAsked: { [Player]: number } = {}
local function introDone(player: Player, skipped: any, second: any)
	local now = os.clock()
	if now - (introAsked[player] or -math.huge) < 2 then
		return
	end
	introAsked[player] = now
	local s = sessions[player]
	if not s or s.Profile.IntroSeen then
		return
	end
	s.Profile.IntroSeen = true
	s.Dirty = true
	player:SetAttribute("IntroSeen", true)
	local sec = if type(second) == "number" and second == second then math.clamp(math.floor(second), 0, 60) else 0
	introSignal:Fire(player, skipped == true, sec)
end

function PlayerData.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStores unavailable (enable Studio API access to save): " .. tostring(result))
	end

	Net.get(Net.ToServer.IntroDone).OnServerEvent:Connect(introDone)
	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		introAsked[player] = nil
		local s = sessions[player]
		if s then
			-- unbanked wins are kept on leave so players don't lose a run
			if s.PendingWins > 0 then
				s.Profile.Wins += s.PendingWins
				s.Profile.WinsEarned += s.PendingWins
				s.PendingWins = 0
				s.Dirty = true
			end
			s.Released = true
			save(player, s, true)
			sessions[player] = nil
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Config.AutosaveSeconds)
			for player, s in sessions do
				task.spawn(save, player, s, false)
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local threads = 0
		for player, s in sessions do
			threads += 1
			task.spawn(function()
				if s.PendingWins > 0 then
					s.Profile.Wins += s.PendingWins
					s.Profile.WinsEarned += s.PendingWins
					s.PendingWins = 0
					s.Dirty = true
				end
				s.Released = true
				save(player, s, true)
				threads -= 1
			end)
		end
		local deadline = os.clock() + 25
		while threads > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return PlayerData
