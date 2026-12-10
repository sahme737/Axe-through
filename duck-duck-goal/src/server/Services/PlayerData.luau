--!strict
-- Saves each player's Bread, owned cosmetics, equipped items, stats and processed purchase ids in a
-- DataStore. Loads with retries and a session lock (so two servers never write over each other),
-- autosaves, and saves on leave and on shutdown. A failed load never saves over the stored data:
-- the player plays on a temporary profile and is told their items will not save this visit.
-- State the client shows is published as Player attributes: Bread, Owned, Equip<Kind> (EquipTag
-- included), DataReady. Progression publishes Level/XpInto/XpNeed/StreakCount, Ranked RankTier/RankPoints.
--
-- Schema v2 (wave 2): Xp, Quests, Streak, Weekly, Ranked, Equip.Tag, Stats.{Assists, Saves, Tricks,
-- Screamers, GoldenGoals}, Flags.{FirstChestDone, StarterHatGiven, TutorialFinished}. Every field is optional on load
-- (absent = default), so v1 saves load unchanged. Unknown top-level keys are kept and written back.
--
-- API for other services:
--   PlayerData.get(player) -> Profile?          PlayerData.changed(player)  (republish + mark dirty)
--   PlayerData.saveNow(player) -> boolean       PlayerData.getFlag / setFlag(player, key, value)
--   PlayerData.grant(player, itemId, source) -> boolean   adds an item to Owned once (true if new);
--       fires PlayerData.Granted (player, itemId, source). Doesn't save: call saveNow before a toast.
--   PlayerData.Loaded (BindableEvent: player)   PlayerData.isLoaded / isSaveable / canSpend
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))

local S = Config.Shop
local SS = Config.Session
local VERSION = 2
local MAX_PURCHASE_IDS = 50
local MAX_OWNED = 500 -- owned ids kept (known or not); a guard against junk data
local MAX_ID_LENGTH = 64

export type Stats = {
	Matches: number,
	Wins: number,
	Goals: number,
	Assists: number,
	Saves: number,
	Tricks: number,
	Screamers: number,
	GoldenGoals: number,
}
export type QuestEntry = { Id: string, Progress: number, Done: boolean }
export type Profile = {
	Version: number,
	Bread: number,
	Owned: { [string]: boolean },
	Equip: { [string]: string },
	Stats: Stats,
	Purchases: { string }, -- recent processed receipt ids (newest last)
	Flags: { [string]: boolean | number | string }, -- small per-player settings (TutorialDone, ...)
	Xp: number, -- total XP ever (level is worked out from it)
	Quests: { Day: number, List: { QuestEntry }, Rerolled: boolean }, -- Day = UTC day number
	Streak: { Count: number, LastDay: number, Cycles: number, Total: number },
	Weekly: { Week: number, Xp: number },
	-- Pending: points before this match's up-front loss (cleared when the match finishes; a save
	-- that still has it means they left early, so the loss stands and it's dropped on load)
	Ranked: { Points: number, Best: number, Played: number, Pending: number? },
	Extra: { [string]: any }, -- unknown top-level keys from the store, written back untouched
	Lock: { JobId: string, Time: number }?,
}

local KNOWN_KEYS = {
	Version = true,
	Bread = true,
	Owned = true,
	Equip = true,
	Stats = true,
	Purchases = true,
	Flags = true,
	Xp = true,
	Quests = true,
	Streak = true,
	Weekly = true,
	Ranked = true,
	Lock = true,
}
local MAX_EXTRA_KEYS = 20

type Session = {
	Profile: Profile,
	Saveable: boolean, -- false when the load failed: never write this profile over the store
	Dirty: boolean,
	Saving: boolean,
	Removed: boolean,
	Released: boolean, -- the lock was handed back before a teleport: saves keep it released
}

local PlayerData = {}
PlayerData.Loaded = Instance.new("BindableEvent") -- (player) after a profile is ready
PlayerData.Granted = Instance.new("BindableEvent") -- (player, itemId, source) an item was granted

local store: DataStore? = nil
local sessions: { [Player]: Session } = {}
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)

local function newProfile(): Profile
	local equip = table.clone(S.Defaults)
	return {
		Version = VERSION,
		Bread = S.StartingBread,
		Owned = {},
		Equip = equip,
		Stats = { Matches = 0, Wins = 0, Goals = 0, Assists = 0, Saves = 0, Tricks = 0, Screamers = 0, GoldenGoals = 0 },
		Purchases = {},
		Flags = {},
		Xp = 0,
		Quests = { Day = 0, List = {}, Rerolled = false },
		Streak = { Count = 0, LastDay = 0, Cycles = 0, Total = 0 },
		Weekly = { Week = 0, Xp = 0 },
		Ranked = { Points = 0, Best = 0, Played = 0, Pending = nil },
		Extra = {},
		Lock = nil,
	}
end

local function num(v: unknown, default: number): number
	return if type(v) == "number" and v == v then v else default
end

-- Bring stored data up to the current shape, dropping anything malformed. Owned ids the catalog
-- doesn't know (an item renamed or taken out for now) are kept, so nobody loses a purchase.
local function migrate(raw: unknown): Profile
	local p = newProfile()
	if type(raw) ~= "table" then
		return p
	end
	local t = raw :: { [string]: any }
	p.Bread = math.clamp(math.floor(num(t.Bread, S.StartingBread)), 0, S.MaxBread)
	if type(t.Owned) == "table" then
		local count = 0
		for id, on in t.Owned do
			if on == true and type(id) == "string" and #id <= MAX_ID_LENGTH and count < MAX_OWNED then
				p.Owned[id] = true
				count += 1
			end
		end
	end
	if type(t.Equip) == "table" then
		for kind, id in t.Equip do
			local item = Catalog.get(id)
			if type(kind) == "string" and item and item.Kind == kind then
				p.Equip[kind] = id
			end
		end
	end
	if type(t.Stats) == "table" then
		local st = p.Stats :: any
		for key in st do
			st[key] = math.max(0, num(t.Stats[key], 0))
		end
	end
	-- v2 fields (absent in v1 saves: defaults stand)
	p.Xp = math.max(0, math.floor(num(t.Xp, 0)))
	if type(t.Quests) == "table" then
		p.Quests.Day = num(t.Quests.Day, 0)
		p.Quests.Rerolled = t.Quests.Rerolled == true
		if type(t.Quests.List) == "table" then
			for _, q in t.Quests.List do
				if type(q) == "table" and type(q.Id) == "string" and #q.Id <= MAX_ID_LENGTH and #p.Quests.List < 5 then
					table.insert(p.Quests.List, { Id = q.Id, Progress = math.max(0, num(q.Progress, 0)), Done = q.Done == true })
				end
			end
		end
	end
	if type(t.Streak) == "table" then
		p.Streak.Count = math.clamp(math.floor(num(t.Streak.Count, 0)), 0, 7)
		p.Streak.LastDay = num(t.Streak.LastDay, 0)
		p.Streak.Cycles = math.max(0, num(t.Streak.Cycles, 0))
		p.Streak.Total = math.max(0, num(t.Streak.Total, 0))
	end
	if type(t.Weekly) == "table" then
		p.Weekly.Week = num(t.Weekly.Week, 0)
		p.Weekly.Xp = math.max(0, num(t.Weekly.Xp, 0))
	end
	if type(t.Ranked) == "table" then
		-- (Pending is dropped on purpose: a save that still has it left a ranked match early)
		p.Ranked.Points = math.max(0, num(t.Ranked.Points, 0))
		p.Ranked.Best = math.clamp(math.floor(num(t.Ranked.Best, 0)), 0, #Config.Ranked.Tiers) -- a tier index
		p.Ranked.Played = math.max(0, num(t.Ranked.Played, 0))
	end
	local extra = 0
	for k, v in t do
		if type(k) == "string" and not KNOWN_KEYS[k] and k ~= "Extra" and extra < MAX_EXTRA_KEYS then
			p.Extra[k] = v
			extra += 1
		end
	end
	if type(t.Purchases) == "table" then
		for _, id in t.Purchases do
			if type(id) == "string" then
				table.insert(p.Purchases, id)
			end
		end
	end
	if type(t.Flags) == "table" then
		for k, v in t.Flags do
			if type(k) == "string" and (type(v) == "boolean" or type(v) == "number" or (type(v) == "string" and #v <= 200)) then
				p.Flags[k] = v
			end
		end
	end
	if type(t.Lock) == "table" and type(t.Lock.JobId) == "string" and type(t.Lock.Time) == "number" then
		p.Lock = { JobId = t.Lock.JobId, Time = t.Lock.Time }
	end
	return p
end

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

-- The table actually stored: the profile's fields with Extra's unknown keys back at the top level.
local function storedForm(p: Profile, lock: { JobId: string, Time: number }?): { [string]: any }
	local out: { [string]: any } = {}
	for k, v in p.Extra do
		out[k] = deepCopy(v)
	end
	out.Version = VERSION
	out.Bread = p.Bread
	out.Owned = table.clone(p.Owned)
	out.Equip = table.clone(p.Equip)
	out.Stats = table.clone(p.Stats)
	out.Purchases = table.clone(p.Purchases)
	out.Flags = table.clone(p.Flags)
	out.Xp = p.Xp
	out.Quests = deepCopy(p.Quests)
	out.Streak = table.clone(p.Streak)
	out.Weekly = table.clone(p.Weekly)
	out.Ranked = table.clone(p.Ranked)
	out.Lock = lock
	return out
end

local function keyFor(userId: number): string
	return "u_" .. tostring(userId)
end

local function publish(player: Player, session: Session)
	local p = session.Profile
	player:SetAttribute("Bread", p.Bread)
	player:SetAttribute("Owned", Catalog.ownedText(p.Owned))
	for kind, id in p.Equip do
		player:SetAttribute("Equip" .. kind, id)
	end
end

-- Writes the profile with UpdateAsync, keeping (or releasing) our lock. Returns success.
local function write(player: Player, session: Session, release: boolean): boolean
	local ds = store
	if not ds or not session.Saveable then
		return false
	end
	local key = keyFor(player.UserId)
	local stolen = false
	for attempt = 1, 4 do
		-- a deep copy taken per attempt, so a retry writes the newest consistent state
		local snapshot = storedForm(session.Profile, if release then nil else { JobId = jobId, Time = os.time() })
		local ok, err = pcall(function()
			ds:UpdateAsync(key, function(old: unknown)
				-- another server took the session over (ours went stale): don't write over it
				if type(old) == "table" then
					local lock = (old :: any).Lock
					if type(lock) == "table" and lock.JobId ~= jobId and type(lock.Time) == "number" then
						if os.time() - lock.Time < S.LockStaleSeconds then
							stolen = true
							return nil
						end
					end
				end
				return snapshot
			end)
		end)
		if ok then
			if stolen then
				warn("[PlayerData] session for", player.Name, "is held by another server; not saving")
				session.Saveable = false
				return false
			end
			return true
		end
		warn("[PlayerData] save failed for", player.Name, err)
		task.wait(attempt * 2)
	end
	return false
end

local function save(player: Player, release: boolean): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	-- one save at a time per player
	while session.Saving do
		task.wait(0.1)
	end
	session.Saving = true
	local wasDirty = session.Dirty
	session.Dirty = false
	-- once the player has left, every save releases the lock (a queued autosave must not re-take it)
	local ok = write(player, session, release or session.Removed or session.Released)
	if not ok and wasDirty then
		session.Dirty = true
	end
	session.Saving = false
	return ok
end

local function load(player: Player)
	local profile: Profile? = nil
	local saveable = false
	local ds = store
	if ds then
		local key = keyFor(player.UserId)
		local started = os.clock()
		local failures = 0
		-- a live lock means another server still has them (often still saving as they hop servers);
		-- wait for it to be released, or to go stale (LockStaleSeconds without a refresh = crashed)
		while os.clock() - started < S.LockStaleSeconds + 30 do
			local locked = false
			local ok, result = pcall(function()
				return ds:UpdateAsync(key, function(old: unknown)
					local p = migrate(old)
					local lock = p.Lock
					if lock and lock.JobId ~= jobId and os.time() - lock.Time < S.LockStaleSeconds then
						locked = true
						return nil -- leave it alone; try again shortly
					end
					return storedForm(p, { JobId = jobId, Time = os.time() })
				end)
			end)
			if not player.Parent then
				if ok and not locked then
					-- they left while loading: give the lock back so their next server isn't kept waiting
					pcall(function()
						ds:UpdateAsync(key, function(old: unknown)
							local p = migrate(old)
							if p.Lock and p.Lock.JobId == jobId then
								return storedForm(p, nil)
							end
							return nil
						end)
					end)
				end
				return
			end
			if ok and not locked then
				profile = migrate(result)
				saveable = true
				break
			end
			if not ok then
				failures += 1
				warn("[PlayerData] load failed for", player.Name, result)
			end
			if failures >= 6 then
				break -- DataStore is failing: play on a temporary profile
			end
			-- a lock just handed back by a teleport (or about to be) frees up within seconds: retry
			-- quickly at first, then settle into the slower wait
			local lockWait = if os.clock() - started < SS.FastLockWindow then SS.FastLockRetry else SS.LockRetry
			task.wait(if locked then lockWait else failures * 2)
		end
	end
	if not player.Parent then
		return
	end
	local final = profile or newProfile()
	sessions[player] =
		{ Profile = final, Saveable = saveable, Dirty = false, Saving = false, Removed = false, Released = false }
	if not saveable then
		player:SetAttribute("DataWarning", "Your items can't be saved right now. Rejoin later to keep progress.")
	end
	publish(player, sessions[player])
	player:SetAttribute("DataReady", true)
	PlayerData.Loaded:Fire(player)
end

----------------------------------------------------------------------------------------------------
-- API for Shop
----------------------------------------------------------------------------------------------------

function PlayerData.get(player: Player): Profile?
	local session = sessions[player]
	return if session then session.Profile else nil
end

function PlayerData.isSaveable(player: Player): boolean
	local session = sessions[player]
	return session ~= nil and session.Saveable
end

-- May this player spend Bread? Not on a temporary profile (nothing it buys would be kept). Studio
-- without DataStore access still allows it, so the shop can be tested there.
function PlayerData.canSpend(player: Player): boolean
	local session = sessions[player]
	if not session then
		return false
	end
	return session.Saveable or (store == nil and RunService:IsStudio())
end

-- Before a teleport: save each player's profile and hand back its session lock, so the server they
-- land on can load it at once. Waits up to Config.Session.TeleportReleaseWait for the saves.
-- Later saves on this server keep the lock released (PlayerData.teleportFailed takes it back).
function PlayerData.releaseForTeleport(players: { Player })
	local pending = 0
	for _, player in players do
		local session = sessions[player]
		if session and session.Saveable and not session.Removed then
			session.Released = true
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < SS.TeleportReleaseWait do
		task.wait(0.1)
	end
end

-- The teleport fell through and the player is staying: take the session lock back.
function PlayerData.teleportFailed(player: Player)
	local session = sessions[player]
	if not session or not session.Released or session.Removed then
		return
	end
	session.Released = false
	task.spawn(save, player, false)
end

-- Call after changing a profile: republishes attributes and marks it for the next save.
function PlayerData.changed(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	session.Dirty = true
	publish(player, session)
end

-- Save right away (used after a Robux purchase, which must be stored before it is confirmed).
function PlayerData.saveNow(player: Player): boolean
	return save(player, false)
end

function PlayerData.hasPurchase(profile: Profile, purchaseId: string): boolean
	return table.find(profile.Purchases, purchaseId) ~= nil
end

function PlayerData.addPurchase(profile: Profile, purchaseId: string)
	table.insert(profile.Purchases, purchaseId)
	while #profile.Purchases > MAX_PURCHASE_IDS do
		table.remove(profile.Purchases, 1)
	end
end

-- Small saved settings for other systems (tutorial done, last difficulty...). Nil until loaded.
function PlayerData.getFlag(player: Player, key: string): (boolean | number | string)?
	local session = sessions[player]
	return if session then session.Profile.Flags[key] else nil
end

function PlayerData.setFlag(player: Player, key: string, value: (boolean | number | string)?)
	local session = sessions[player]
	if not session then
		return
	end
	session.Profile.Flags[key] = value
	session.Dirty = true
end

-- Adds an item to the player's Owned set once. Returns true when it's new. Unknown ids are
-- refused. Republishes and marks dirty; the caller saves (PlayerData.saveNow) before any toast.
function PlayerData.grant(player: Player, itemId: string, source: string): boolean
	local session = sessions[player]
	local item = Catalog.get(itemId)
	if not session or not item then
		return false
	end
	local p = session.Profile
	if p.Owned[itemId] then
		return false
	end
	p.Owned[itemId] = true
	PlayerData.changed(player)
	PlayerData.Granted:Fire(player, itemId, source)
	return true
end

-- True once the player's profile is ready (or PlayerData.Loaded has fired for them).
function PlayerData.isLoaded(player: Player): boolean
	return sessions[player] ~= nil
end

function PlayerData.start()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(S.DataStore)
	end)
	if ok then
		store = result
	else
		warn("[PlayerData] DataStores unavailable (in Studio, turn on API access); progress won't save:", result)
	end

	Players.PlayerAdded:Connect(load)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if not session or session.Removed then
			return -- shutdown is already saving it
		end
		session.Removed = true
		save(player, true)
		sessions[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(S.AutosaveSeconds)
			for player, session in sessions do
				-- every profile is written, dirty or not, which also refreshes its session lock
				if not session.Removed and not session.Saving and session.Saveable then
					task.spawn(save, player, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		for player, session in sessions do
			if not session.Removed then
				session.Removed = true
				task.spawn(function()
					save(player, true)
					sessions[player] = nil
				end)
			end
		end
		-- wait for every save, including ones PlayerRemoving started
		local start = os.clock()
		while next(sessions) ~= nil and os.clock() - start < 25 do
			task.wait(0.1)
		end
	end)
end

return PlayerData
