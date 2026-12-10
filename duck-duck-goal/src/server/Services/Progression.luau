--!strict
-- XP and levels, daily quests, the forgiving 7-day streak, earned duck collection grants, earned
-- name-tag styles and the starter hat (Config.Progression, Config.Quests, Config.Streak).
-- Everything is decided here on the server; grants go into the profile and are saved BEFORE any
-- toast (LevelUp / ProgressUpdate) is sent. Quest progress, XP and the streak come only from a
-- finished match that passed the reward checks (Shop.Rewards.MinSeconds and the AFK guard).
-- Publishes Player attributes Level, XpInto, XpNeed, StreakCount (EquipTag comes from PlayerData).
--
-- API (callers guard with `if Progression.fn then`):
--   Progression.grantStarterHat(player) -> boolean   idempotent (Flags.StarterHatGiven): grants
--       Config.FirstSession.StarterHat (equipped only when newly given and no hat is worn), saves,
--       then sends ProgressUpdate Unlocks { Kind = "Item", Id, Source = "StarterHat" } (the NEW HAT
--       card). True when newly given.
--   Progression.tutorialFinished(player)   the tutorial goal scored (Session sets Flags.TutorialFinished
--       first): starter hat + collection (Pond Pal) in ONE save, then one toast.
--   A skipped tutorial's starter hat comes with the player's first counted match (matchEnd, when
--   Stats.Matches is 1 after Shop counted it), inside the match-end save.
--   Progression.addStat(player, stat, n)   adds to the player's duck match stat (duck attribute), e.g.
--       "Strips", "Bursts", "HeadDribbles"; counts for quests/awards at match end
--   Progression.rankedUnlocked(player) -> boolean
--   Progression.levelOf(xp) -> (level, xpInto, xpNeed)
--   Progression.matchEnd(player, duck, ctx) -> Result      (Match, at results; mutates the profile)
--   Progression.flush(player, result)                      (Match, after the save: sends the toasts)
--   Progression.sendUpdate(player, extra?)                 full ProgressUpdate (+ extra fields)
-- Remote Progress (client -> server, RequestsPerSecond): "Reroll" (slot 1-3) | "Board" | "Clip".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local Net = require(Shared:WaitForChild("Net"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local Leaderboard = require(script.Parent:WaitForChild("Leaderboard"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Shop = require(script.Parent:WaitForChild("Shop"))

local PR = Config.Progression
local Q = Config.Quests
local ST = Config.Streak

local Progression = {}

export type Reward = { Kind: string, Id: string?, Amount: number? }
export type Unlock = { Kind: string, Id: string, Source: string }
export type Result = {
	Xp: number, -- total XP gained (match + quests + streak + level-ups don't add XP)
	MatchXp: number,
	LevelUps: { { Level: number, Rewards: { Reward } } },
	Unlocks: { Unlock },
	QuestDone: { string },
	StreakDay: number?, -- the streak day counted by this match, if any
}
export type MatchContext = {
	Won: boolean,
	AwardCount: number,
	Golden: boolean,
}

local updateRemote: RemoteEvent
local levelRemote: RemoteEvent
local requests: { [Player]: number } = {}
local clips: { [Player]: number } = {}
local rng = Random.new()

local function today(): number
	return os.time() // 86400
end

local function bread(player: Player, profile: PlayerData.Profile, amount: number, source: string)
	if amount <= 0 then
		return
	end
	profile.Bread = math.min(Config.Shop.MaxBread, profile.Bread + amount)
	Analytics.economy(player, source, amount)
end

function Progression.need(level: number): number
	return math.min(PR.Base + PR.Step * (level - 1), PR.MaxNeed)
end

function Progression.levelOf(xp: number): (number, number, number)
	local level = 1
	local rest = xp
	while level < PR.MaxLevel do
		local need = Progression.need(level)
		if rest < need then
			return level, rest, need
		end
		rest -= need
		level += 1
	end
	return PR.MaxLevel, 0, 0
end

local function publish(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local level, into, need = Progression.levelOf(profile.Xp)
	player:SetAttribute("Level", level)
	player:SetAttribute("XpInto", into)
	player:SetAttribute("XpNeed", need)
	player:SetAttribute("StreakCount", profile.Streak.Count)
end

function Progression.rankedUnlocked(player: Player): boolean
	local level = player:GetAttribute("Level")
	return type(level) == "number" and level >= Config.Ranked.UnlockLevel
end

----------------------------------------------------------------------------------------------------
-- Items and the collection
----------------------------------------------------------------------------------------------------

local function grantItem(player: Player, id: string, source: string, unlocks: { Unlock }): boolean
	if PlayerData.grant(player, id, source) then
		table.insert(unlocks, { Kind = "Item", Id = id, Source = source })
		return true
	end
	return false
end

-- The starter hat into `unlocks` (no save, no toast). Once per player (Flags.StarterHatGiven); worn
-- only when newly given and the player still wears the default hat. True when newly given.
local function giveStarterHat(player: Player, profile: PlayerData.Profile, unlocks: { Unlock }): boolean
	if PlayerData.getFlag(player, "StarterHatGiven") == true then
		return false
	end
	local fs = (Config :: any).FirstSession
	local id = if type(fs) == "table" and type(fs.StarterHat) == "string" then fs.StarterHat else PR.StarterHat
	local item = Catalog.get(id)
	if not item then
		return false
	end
	PlayerData.setFlag(player, "StarterHatGiven", true)
	local fresh = grantItem(player, id, "StarterHat", unlocks)
	local worn = profile.Equip[item.Kind]
	if fresh and (worn == nil or worn == Config.Shop.Defaults[item.Kind]) then
		profile.Equip[item.Kind] = id
	end
	PlayerData.changed(player)
	if Shop.refresh then
		Shop.refresh(player)
	end
	return fresh
end

local function collectionProgress(player: Player, profile: PlayerData.Profile, entry: typeof(PR.Collection[1])): number
	local check = entry.Check
	if check == "Level" then
		return (Progression.levelOf(profile.Xp))
	elseif check == "Stat" then
		local v = (profile.Stats :: any)[entry.Stat or ""]
		return if type(v) == "number" then v else 0
	elseif check == "Tutorial" then
		-- really finished (the goal scored), not skipped
		return if PlayerData.getFlag(player, Config.Tutorial.FinishedFlag) == true then 1 else 0
	elseif check == "Streak" then
		return if profile.Streak.Cycles >= 1 then entry.Target else profile.Streak.Count
	elseif check == "RankBest" then
		return profile.Ranked.Best
	end
	return 0
end

local function checkCollection(player: Player, unlocks: { Unlock })
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	for _, entry in PR.Collection do
		if not profile.Owned[entry.Id] and collectionProgress(player, profile, entry) >= entry.Target then
			grantItem(player, entry.Id, "Collection", unlocks)
		end
	end
end

local function collectionState(player: Player, profile: PlayerData.Profile): { [string]: any }
	local out = {}
	for _, entry in PR.Collection do
		out[entry.Id] = {
			Progress = math.min(collectionProgress(player, profile, entry), entry.Target),
			Target = entry.Target,
			Text = entry.Text,
			Owned = profile.Owned[entry.Id] == true,
		}
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- XP and levels
----------------------------------------------------------------------------------------------------

local function levelRewards(level: number): { Reward }
	local list = PR.Levels[level]
	if list then
		return list :: any
	end
	return { { Kind = "Bread", Amount = PR.DefaultBread + PR.DefaultPerTen * (level // 10) } }
end

-- Adds XP; each level crossed grants its rewards (into the profile) and is recorded in result.
local function addXp(player: Player, profile: PlayerData.Profile, amount: number, result: Result)
	if amount <= 0 then
		return
	end
	local before = Progression.levelOf(profile.Xp)
	profile.Xp += amount
	result.Xp += amount
	local after = Progression.levelOf(profile.Xp)
	for level = before + 1, after do
		local given: { Reward } = {}
		for _, r in levelRewards(level) do
			if r.Kind == "Bread" and r.Amount then
				bread(player, profile, r.Amount, "LevelUp")
				table.insert(given, { Kind = "Bread", Amount = r.Amount })
			elseif r.Kind == "Item" and r.Id then
				local id = r.Id :: string
				if grantItem(player, id, "LevelUp", result.Unlocks) then
					table.insert(given, { Kind = "Item", Id = id })
				elseif r.OwnedBread then
					bread(player, profile, r.OwnedBread, "LevelUp")
					table.insert(given, { Kind = "Bread", Amount = r.OwnedBread })
				end
			elseif r.Kind == "Unlock" and r.Id then
				table.insert(given, { Kind = "Unlock", Id = r.Id })
				table.insert(result.Unlocks, { Kind = "Unlock", Id = r.Id :: string, Source = "LevelUp" })
			end
		end
		table.insert(result.LevelUps, { Level = level, Rewards = given })
		Analytics.progression(player, "Level", level, "L" .. level)
	end
end

----------------------------------------------------------------------------------------------------
-- Quests
----------------------------------------------------------------------------------------------------

local questById: { [string]: typeof(Q.Pool[1]) } = {}
for _, q in Q.Pool do
	questById[q.Id] = q
end

local function pickQuest(tier: string, exclude: { [string]: boolean }): string?
	local pool = {}
	for _, q in Q.Pool do
		if q.Tier == tier and not exclude[q.Id] then
			table.insert(pool, q.Id)
		end
	end
	if #pool == 0 then
		return nil
	end
	return pool[rng:NextInteger(1, #pool)]
end

-- New quests at 00:00 UTC (also drops quests that left the pool).
local function ensureDay(profile: PlayerData.Profile)
	local day = today()
	local quests = profile.Quests
	local valid = #quests.List == #Q.PerTier
	for _, q in quests.List do
		if not questById[q.Id] then
			valid = false
		end
	end
	if quests.Day == day and valid then
		return
	end
	quests.Day = day
	quests.Rerolled = false
	quests.List = {}
	local used = {}
	for _, tier in Q.PerTier do
		local id = pickQuest(tier, used)
		if id then
			used[id] = true
			table.insert(quests.List, { Id = id, Progress = 0, Done = false })
		end
	end
end

local function questState(profile: PlayerData.Profile): { [string]: any }
	local list = {}
	for _, q in profile.Quests.List do
		local def = questById[q.Id]
		if def then
			table.insert(list, {
				Id = q.Id,
				Progress = math.min(q.Progress, def.Target),
				Done = q.Done,
				Target = def.Target,
				Text = def.Text,
				Tier = def.Tier,
			})
		end
	end
	return { List = list, Rerolled = profile.Quests.Rerolled, Day = profile.Quests.Day }
end

local function stat(duck: Ducks.Duck, name: string): number
	local v = duck.Model:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function progressQuests(player: Player, profile: PlayerData.Profile, duck: Ducks.Duck, won: boolean, result: Result)
	ensureDay(profile)
	local allBefore = true
	for _, q in profile.Quests.List do
		allBefore = allBefore and q.Done
	end
	for _, q in profile.Quests.List do
		local def = questById[q.Id]
		if def and not q.Done then
			local add = 0
			if def.Stat == "Play" then
				add = 1
			elseif def.Stat == "Win" then
				add = if won then 1 else 0
			else
				add = stat(duck, def.Stat)
			end
			if add > 0 then
				q.Progress = math.min(def.Target, q.Progress + add)
				if q.Progress >= def.Target then
					q.Done = true
					table.insert(result.QuestDone, q.Id)
					local reward = Q.Rewards[def.Tier]
					if reward then
						bread(player, profile, reward.Bread, "Quest")
						addXp(player, profile, reward.Xp, result)
					end
				end
			end
		end
	end
	local allNow = #profile.Quests.List > 0
	for _, q in profile.Quests.List do
		allNow = allNow and q.Done
	end
	if allNow and not allBefore then
		addXp(player, profile, Q.AllDoneXp, result)
	end
end

local function reroll(player: Player, slot: unknown)
	local profile = PlayerData.get(player)
	if not profile or type(slot) ~= "number" or slot ~= math.floor(slot) then
		return
	end
	ensureDay(profile)
	local entry = profile.Quests.List[slot]
	if not entry or entry.Done or profile.Quests.Rerolled then
		return
	end
	local def = questById[entry.Id]
	if not def then
		return
	end
	local used = {}
	for _, q in profile.Quests.List do
		used[q.Id] = true
	end
	local id = pickQuest(def.Tier, used)
	if not id then
		return
	end
	profile.Quests.List[slot] = { Id = id, Progress = 0, Done = false }
	profile.Quests.Rerolled = true
	PlayerData.changed(player)
	Analytics.event("QuestReroll", player, slot)
	Progression.sendUpdate(player)
end

----------------------------------------------------------------------------------------------------
-- Streak
----------------------------------------------------------------------------------------------------

local function countStreak(player: Player, profile: PlayerData.Profile, result: Result)
	local s = profile.Streak
	local day = today()
	if s.LastDay >= day then
		return
	end
	-- a missed day only pauses it; after day 7 it wraps to day 1 and a new cycle starts
	if s.Count >= #ST.Days then
		s.Count = 1
		s.Cycles += 1
	else
		s.Count += 1
	end
	s.LastDay = day
	s.Total += 1
	result.StreakDay = s.Count
	local r = ST.Days[s.Count]
	if not r then
		return
	end
	local kind, amount, id = r.Kind, r.Amount, r.Id
	if r.Later and (s.Cycles >= 1 or (id and profile.Owned[id])) then
		kind, amount, id = r.Later.Kind, r.Later.Amount, nil
	end
	if kind == "Bread" and amount then
		bread(player, profile, amount, "Streak")
	elseif kind == "Xp" and amount then
		addXp(player, profile, amount, result)
	elseif kind == "Item" and id then
		grantItem(player, id, "Streak", result.Unlocks)
	end
end

local function streakState(profile: PlayerData.Profile): { [string]: any }
	local s = profile.Streak
	return { Count = s.Count, Cycles = s.Cycles, Total = s.Total, LastDay = s.LastDay, Today = s.LastDay == today() }
end

----------------------------------------------------------------------------------------------------
-- Match end
----------------------------------------------------------------------------------------------------

local function newResult(): Result
	return { Xp = 0, MatchXp = 0, LevelUps = {}, Unlocks = {}, QuestDone = {}, StreakDay = nil }
end

-- XP from the match itself (before the cap).
local function matchXp(duck: Ducks.Duck, ctx: MatchContext): number
	local X = PR.MatchXp
	local goalXp = X.Goal * (if ctx.Golden then Config.GoldenBall.XpGoalMultiplier else 1)
	local xp = X.Played
		+ (if ctx.Won then X.Win else 0)
		+ stat(duck, "Goals") * goalXp
		+ stat(duck, "Assists") * X.Assist
		+ stat(duck, "Saves") * X.Save
		+ stat(duck, "Shots") * X.Shot
		+ stat(duck, "TrickPts") * X.TrickPoints
		+ math.min(ctx.AwardCount, Config.Awards.MaxPerPlayer) * X.Award
	return math.floor(math.min(xp, X.Cap) + 0.5)
end

-- A finished, counted match for this player: career stats, XP, quests, streak, collection, weekly
-- XP and the crown. Mutates the profile; Match saves it and then calls Progression.flush.
function Progression.matchEnd(player: Player, duck: Ducks.Duck, ctx: MatchContext): Result
	local result = newResult()
	local profile = PlayerData.get(player)
	if not profile then
		return result
	end
	local st = profile.Stats
	st.Assists += stat(duck, "Assists")
	st.Saves += stat(duck, "Saves")
	st.Tricks += stat(duck, "Tricks")
	st.Screamers += stat(duck, "Screamers")
	if ctx.Golden then
		st.GoldenGoals += stat(duck, "Goals")
	end
	local xp = matchXp(duck, ctx)
	result.MatchXp = xp
	addXp(player, profile, xp, result)
	progressQuests(player, profile, duck, ctx.Won, result)
	countStreak(player, profile, result)
	checkCollection(player, result.Unlocks)
	-- a skipped tutorial: the starter hat with the first counted match (Shop has counted it)
	if st.Matches == 1 and PlayerData.getFlag(player, Config.Tutorial.FinishedFlag) ~= true then
		giveStarterHat(player, profile, result.Unlocks)
	end
	-- weekly board and server crown
	local week = Leaderboard.week()
	if profile.Weekly.Week ~= week then
		profile.Weekly.Week = week
		profile.Weekly.Xp = 0
	end
	profile.Weekly.Xp += result.Xp
	Leaderboard.noteXp(player, result.Xp, profile.Weekly.Xp)
	PlayerData.changed(player)
	publish(player)
	return result
end

-- After the save: the toasts (level-ups, quest ticks, streak day, new items).
function Progression.flush(player: Player, result: Result)
	if not player.Parent then
		return
	end
	for _, lv in result.LevelUps do
		levelRemote:FireClient(player, lv.Level, lv.Rewards)
	end
	Progression.sendUpdate(player, {
		Unlocks = result.Unlocks,
		QuestDone = result.QuestDone,
		StreakDay = result.StreakDay,
		XpGained = result.Xp,
	})
end

function Progression.sendUpdate(player: Player, extra: { [string]: any }?)
	local profile = PlayerData.get(player)
	if not profile or not player.Parent then
		return
	end
	ensureDay(profile)
	local data: { [string]: any } = {
		Quests = questState(profile),
		Streak = streakState(profile),
		Collection = collectionState(player, profile),
		Unlocks = {},
		Ranked = { Points = player:GetAttribute("RankPoints"), Tier = player:GetAttribute("RankTier") },
	}
	if extra then
		for k, v in extra do
			data[k] = v
		end
	end
	updateRemote:FireClient(player, data)
end

-- Grants, saves, then toasts (used outside match end: tutorial, starter hat).
local function grantAndToast(player: Player, unlocks: { Unlock })
	if #unlocks == 0 then
		return
	end
	task.spawn(function()
		PlayerData.saveNow(player)
		Progression.sendUpdate(player, { Unlocks = unlocks })
	end)
end

function Progression.grantStarterHat(player: Player): boolean
	local profile = PlayerData.get(player)
	if not profile then
		return false
	end
	local unlocks: { Unlock } = {}
	local fresh = giveStarterHat(player, profile, unlocks)
	grantAndToast(player, unlocks)
	return fresh
end

function Progression.tutorialFinished(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local unlocks: { Unlock } = {}
	giveStarterHat(player, profile, unlocks)
	checkCollection(player, unlocks)
	task.spawn(function()
		PlayerData.saveNow(player) -- the one save for the tutorial's flags and grants
		if #unlocks > 0 and player.Parent then
			Progression.sendUpdate(player, { Unlocks = unlocks })
		end
	end)
end

function Progression.addStat(player: Player, statName: string, n: number)
	local duck = Ducks.forPlayer(player)
	if not duck or type(n) ~= "number" or n ~= n then
		return
	end
	local v = duck.Model:GetAttribute(statName)
	duck.Model:SetAttribute(statName, (if type(v) == "number" then v else 0) + n)
end

----------------------------------------------------------------------------------------------------

local function onProgress(player: Player, action: unknown, arg: unknown)
	local n = (requests[player] or 0) + 1
	requests[player] = n
	if n > PR.RequestsPerSecond or type(action) ~= "string" or not PlayerData.isLoaded(player) then
		return
	end
	if action == "Reroll" then
		reroll(player, arg)
	elseif action == "Board" then
		local board = Leaderboard.board(player)
		local profile = PlayerData.get(player)
		board.YouXp = if profile and profile.Weekly.Week == Leaderboard.week() then profile.Weekly.Xp else 0
		updateRemote:FireClient(player, { Board = board })
	elseif action == "Clip" then
		local c = (clips[player] or 0) + 1
		clips[player] = c
		if c <= PR.ClipEventsPerVisit then
			Analytics.event("ClipStarted", player, 1)
		end
	end
end

local function onLoaded(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	ensureDay(profile)
	publish(player)
	-- milestones already met (an older save, or the tutorial finished on another server)
	local unlocks: { Unlock } = {}
	checkCollection(player, unlocks)
	grantAndToast(player, unlocks)
	Progression.sendUpdate(player)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(function()
		if player:GetAttribute("TutorialDone") == true then
			local u: { Unlock } = {}
			checkCollection(player, u)
			grantAndToast(player, u)
		end
	end)
end

function Progression.start()
	updateRemote = Net.get(Net.Meta.ProgressUpdate)
	levelRemote = Net.get(Net.Meta.LevelUp)
	Net.get(Net.Meta.Progress).OnServerEvent:Connect(onProgress)
	PlayerData.Loaded.Event:Connect(onLoaded)
	for _, p in Players:GetPlayers() do
		if PlayerData.isLoaded(p) then
			task.spawn(onLoaded, p)
		end
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		requests[p] = nil
		clips[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			table.clear(requests)
		end
	end)
end

return Progression
