--!strict
-- Player saves, the only way to earn or spend parts and XP, and the Action remote.
--
-- FOR GAMEPLAY CODE (all safe to call at any time, with any player, before the save has loaded or after they left):
--   Profile.reward(player, reason, parts, xp): number
--       In-match earnings ("down", "assist", "toy", "basePercent", "jobWin", "ko", "streak", a moment ...).
--       Applies the per-match cap (Config.Goals.Parts.actionCap), sends `Game` Reward {reason, amount, xp} and returns the
--       parts really paid. Amounts come from Economy.action(name). "finish" and "win" are ignored: use finishMatch.
--       In a mission (MatchState.Mode "Op") the names in Config.Goals.Parts pay nothing, so the same calls can stay in: finishOp pays.
--       "golden" is ignored too: say `golden` in the OpResult.
--   Profile.finishMatch(player, { eligible, won, mvp, score, planeId }): Summary
--       A BATTLE. Once per player when Results begins. `won` is also true for a draw. `eligible` = played Seating.lateJoinShare
--       seconds and still here. Pays finish, win, friends bonus and mastery, and counts the goals
--       "match", "win", "mvp", "round" and "score" (do not count those yourself). A second call for the same MatchId pays
--       nothing and returns the first summary. The returned table goes straight into the `Results` rewards field.
--   Profile.finishOp(player, OpResult): OpAnswer
--       A MISSION. Once per person when it ends, success or not; the same MatchId rule. OpResult = { id, level (1-3), success,
--       stars (1-3, only when won), seconds, step (the furthest one reached), closeness (0..1 of the whole mission, Config.Ops.Closeness),
--       mvp, score, planeId, airtime? (seconds this person flew: a fail pays in full from Ops.Pay.fullFrom; left out = in full), eligible? (false = did less than Ops.Pay.active: keeps what they earned in flight, nothing more) }.
--       golden? = the golden toy was found while they were in the squad: Ops.Golden.coins (or `gold` coins, Gold Rush), its own row "golden".
--       story? (with eligible = false) = helped too little to be paid: a won mission still counts as won with one star, so the next one
--       opens. Nothing else is paid, counted or saved, and their first real win later pays like a first win.
--       Saves stars, best time, tries failed in a row and the step reached; pays; opens the next one. Answer, for `OpResults`:
--       { rewards = Summary, unlocks = { { kind = "op"|"level"|"plane"|"look"|"afford", id, level?, price?, what? } }, stars, wasStars, best, newBest,
--       newStars, nextId, nextLevel }. "plane" and "look" = earned with stars, theirs now; "afford" = they can buy it since this mission.
--   Profile.opOpen(player, id, level): (boolean, string?)   may this person START it? The text says what is missing. Joining somebody
--       else's is always fine and counts in full
--   Profile.opHelp(player, id, level): (number, number)     tries failed in a row, and the furthest step reached in them (0 = none)
--   Profile.records(player, { score, downs, base, streak, damage }): { { key, value, old } }
--       New personal bests. Call once at the end of the match, before finishMatch; sends `Game` Record itself.
--   Profile.foundSecret(player, id): boolean   a stunt line flown. True (and `Game` Secret, and 20 parts) only the first time ever;
--       ids come from Layout.Secrets. The last one also gives the Explorer look
--   Profile.flyingPlane(player): string        the plane to launch: the one being tried if there is one, else the equipped one
--   Profile.mastery(player, planeId): number   rank 0 to 5, for the slot's Mastery attribute
--   Profile.get(player): Data?        live saved data, read only; defaults while loading; nil once they have left
--   Profile.level(player): number     pilot level, 1 if unknown
--   Profile.status(player): "loading" | "ready" | "temporary" | "gone"
--   Profile.view(player): ProfileView?
--   Profile.onLeave(player)           final save and release. Connected to PlayerRemoving here; calling it twice is harmless
--   The match is told apart by MatchState's MatchId attribute, which must change every match.
--
-- FOR THE OTHER DATA SERVICES:
--   Profile.grant(player, reason, parts, xp, kind?)   uncapped, only when "ready": goals, gifts, level-ups follow by themselves
--   Profile.spend(player, parts, sku): boolean        only when "ready" and they can afford it
--   Profile.save(player): boolean                     true once everything up to now is safely stored
--   Profile.changed(player)                           send the client a new view soon
--   Profile.onReady(fn(player, data))                 the real save has arrived (new or old). Must not yield
--   Profile.onView(fn(player, data, view))            add fields to the view. Must not yield
--   Profile.action(name, fn(player, data, args), rule?)  handle an Action. rule = { rate, burst, any }. `any` = also works
--                                                     without a loaded save. fn returns a table of extra results, or nil and an error text
--
-- Saving: one UpdateAsync key per player with a session lock inside the record. If a load fails or another server still holds
-- the lock, the player flies on a temporary profile that is NEVER written; loading goes on in the background and match
-- earnings made meanwhile are added to the real save when it arrives. A save whose lock was taken is never written either.
-- Studio without DataStore access: an in-memory store for the session, see useMemory.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Economy = require(Shared.Economy)
local Goals = require(Shared.Config.Goals)
local Kits = require(Shared.Config.Kits)
local HouseMap = require(Shared.Maps.House)
local Layout = require(Shared.Layout)
local Shop = require(Shared.Config.Shop)
local Net = require(Shared.Net)

local SAVE = Shop.Save
local VERSION = 4
local MAX_PARTS = 1e9

export type GoalState = { id: string, progress: number, claimed: boolean }
-- One operation. One number per level in each list, 0 = nothing yet
export type OpState = {
	stars: { number }, -- best
	best: { number }, -- seconds, won ones only
	fails: { number }, -- in a row, back to 0 when won
	step: { number }, -- furthest step reached in those
}
export type OpResult = {
	id: string,
	level: number,
	success: boolean,
	stars: number?,
	seconds: number,
	step: number?,
	closeness: number?,
	mvp: boolean?,
	score: number?,
	planeId: string,
	airtime: number?,
	eligible: boolean?,
	golden: boolean?,
	toys: number?, -- how many: Gold Rush hides three
	gold: number?,
	story: boolean?,
	friend: boolean?, -- filled in here: a friend flew too
}
export type Unlock = { kind: string, id: string, level: number?, price: number?, what: string? }
export type Data = {
	parts: number,
	xp: number,
	owned: { [string]: boolean },
	ops: { [string]: OpState },
	equipped: { [string]: string },
	day: number, -- the UTC day `daily` belongs to
	daily: { GoalState },
	giftDay: number, -- the last UTC day the welcome gift was taken
	stats: { [string]: number },
	medals: { [string]: boolean },
	settings: { [string]: any },
	tutorialDone: boolean,
	vip: boolean, -- last known answer, used when Roblox cannot be asked
	passes: { [string]: boolean }, -- the same for every pass, by key
	codes: { [string]: boolean },
	receipts: { string }, -- purchase ids already granted
	steps: { [string]: boolean }, -- first-session funnel steps already sent
	records: { [string]: number },
	secrets: { [string]: boolean },
	tried: { [string]: number }, -- plane -> the UTC day it was last tried
	seen: { [string]: boolean }, -- cutscenes: "opening", an operation, "epilogue"
	picksUsed: number,
	pickOffer: { string }, -- stored, so rejoining never changes the choice
	firstDay: number, -- first and latest UTC day seen
	lastDay: number,
}
export type Row = { reason: string, parts: number, xp: number }
export type Summary = {
	rows: { Row },
	parts: number,
	xp: number,
	levelBefore: number,
	levelAfter: number,
	before: Economy.Level,
	after: Economy.Level,
}
type MatchRecord = {
	parts: number,
	xp: number,
	summary: Summary?,
	op: any, -- what finishOp answered
	counted: { [string]: boolean },
	flown: { [string]: number }, -- seconds of play in each plane that is not theirs
	tried: { [string]: boolean }, -- theirs until this mission or battle is over
}
type Session = {
	player: Player,
	key: string,
	lock: string,
	status: "loading" | "ready" | "temporary",
	data: Data,
	carryParts: number, -- match earnings made while the save was not loaded
	carryXp: number,
	carrySettings: { [string]: any },
	carrySeen: { [string]: boolean },
	carryOps: { OpResult }, -- missions flown while the save was not loaded
	busy: boolean, -- a save is running
	leaving: boolean, -- the next write also releases the lock
	removed: boolean,
	released: boolean,
	claiming: boolean, -- the loader is asking the store right now
	sleeper: thread?, -- the loader, while it waits to try again
	nextSave: number,
	saved: { [string]: boolean }, -- receipts known to be in the store
	dirty: boolean,
	log: { [string]: number }, -- parts earned this match, by reason, for one analytics event each
}
type Bucket = { tokens: number, at: number }
type Rule = { rate: number?, burst: number?, any: boolean? }
type Handler = (player: Player, data: Data, args: { [string]: any }) -> ({ [string]: any }?, string?)

local Profile = {}

local ctx: any = {}
local sessions: { [Player]: Session } = {}
local pending: { [Session]: boolean } = {} -- everything BindToClose must wait for
local readyHooks: { (Player, Data) -> () } = {}
local viewHooks: { (Player, Data, any) -> () } = {}
local handlers: { [string]: { fn: Handler, rule: Rule } } = {}
local buckets: { [Player]: { [string]: Bucket } } = {}
local matchId: any = nil
local matches: { [number]: MatchRecord } = {} -- by UserId, this match only: rejoining does not reset the cap

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end

-- Data ---------------------------------------------------------------------------------------------------------------

local function fresh(): Data
	return {
		parts = 0,
		xp = 0,
		owned = {},
		ops = {},
		equipped = copy(Kits.Defaults),
		day = 0,
		daily = {},
		giftDay = 0,
		stats = {},
		medals = {},
		settings = {},
		tutorialDone = false,
		vip = false,
		passes = {},
		codes = {},
		receipts = {},
		steps = {},
		records = {},
		secrets = {},
		seen = {},
		tried = {},
		picksUsed = 0,
		pickOffer = {},
		firstDay = 0,
		lastDay = 0,
	}
end

-- Version 2 goals: { target, reward, id now (if renamed), target now (if it lives on) }. Used by the migration only
local OLD_GOALS: { [string]: { any } } = {
	e_match = { 2, 40, false, 2 },
	e_pickup = { 8, 40 },
	e_pass = { 6, 40 },
	e_drop = { 5, 40 },
	m_down = { 10, 60, "m_shot", 25 },
	m_capture = { 5, 60 },
	m_assist = { 7, 60, "m_help", 12 },
	m_special = { 8, 60, false, 12 },
	m_event = { 6, 60 },
	h_win = { 2, 90, false, 2 },
	h_guard = { 5, 90, false, 8 },
	h_prize = { 2, 90 },
	h_streak = { 2, 90, false, 4 },
	h_dodge = { 4, 90, false, 4 },
	w_match = { 12, 200, false, 12 },
	w_score = { 15000, 200, "w_points", 25000 },
	w_capture = { 25, 250 },
	w_win = { 8, 250, false, 8 },
	w_down = { 50, 300, "w_shot", 150 },
	w_special = { 35, 300 },
	w_friends = { 5, 250, false, 5 },
}

-- Version 3 goals of a week or gone from the day: { target, reward, target now (if it lives on) }. Used by the migration only
local OLD_GOALS_3: { [string]: { number } } = {
	m_base = { 20, 60 },
	m_job = { 3, 60 },
	h_win = { 2, 90, 3 },
	h_power = { 2, 90 },
	h_guard = { 8, 90 },
	w_match = { 12, 200 },
	w_points = { 25000, 200 },
	w_win = { 8, 250 },
	w_job = { 11, 250 },
	w_shot = { 150, 300 },
	w_smash = { 180, 300 },
	w_friends = { 5, 250 },
}
-- What finishes the rest, only to see whether all three of a day were done
local OLD_TARGETS_3: { [string]: number } = {
	e_match = 2,
	e_battery = 80,
	e_smash = 25,
	e_toy = 5,
	m_shot = 25,
	m_help = 12,
	m_special = 12,
	h_streak = 4,
	h_dodge = 4,
}

-- MIGRATIONS[n] turns version n data into version n + 1. Never edit an old one.
local MIGRATIONS: { [number]: (any) -> any } = {
	-- 1 -> 2: Loop, Comet and Mallard got cheaper. Built pieces stay, and what they cost too much comes back.
	-- The new fields start empty (see clean).
	[1] = function(data)
		local kits = if type(data.kits) == "table" then data.kits else {}
		local spent = { 4, 8, 13, 18, 24, 30, 37, 45 } -- weight of the first n pieces
		for id, less in { loop = 4, comet = 12, mallard = 16 } :: { [string]: number } do
			local built = kits[id]
			if finite(built) and finite(data.parts) then
				data.parts += less * (spent[math.clamp(math.floor(built), 0, 8)] or 0)
			end
		end
		return data
	end,
	-- 2 -> 3: "Smash their base!". Goals finished under the old targets are paid now, progress in the ones that live on is
	-- scaled to the new target, and Goals swaps the rest for new ones. Medals, old records and counts stay as they are.
	[2] = function(data)
		for _, key in { "daily", "weekly" } do
			for _, goal in if type(data[key]) == "table" then data[key] else {} do
				local old = if type(goal) == "table" then OLD_GOALS[goal.id] else nil
				if old and finite(goal.progress) and goal.claimed ~= true then
					if goal.progress >= old[1] then
						data.parts = (if finite(data.parts) then data.parts else 0) + old[2]
						goal.claimed = true
					elseif old[4] then
						goal.progress = math.floor(goal.progress / old[1] * old[4])
					end
				end
				if old and old[3] then
					goal.id = old[3]
				end
			end
		end
		return data
	end,
	-- 3 -> 4: missions. Planes are bought whole: pieces of an unfinished kit come back as coins, at what they cost, and a finished one is
	-- theirs. Weekly goals, the streak and the bonus for all three are gone: whatever was finished is paid.
	[3] = function(data)
		data.parts = if finite(data.parts) then data.parts else 0
		data.owned = if type(data.owned) == "table" then data.owned else {}
		local spent = { 4, 8, 13, 18, 24, 30, 37, 45 } -- weight of the first n pieces
		local unit: { [string]: number } = { dart = 10, bumble = 10, loop = 24, comet = 40, mallard = 64 }
		for id, built in if type(data.kits) == "table" then data.kits else {} do
			local n = if unit[id] and finite(built) then math.clamp(math.floor(built), 0, 8) else 0
			if n == 8 then
				data.owned[id] = true
			elseif n > 0 then
				data.parts += unit[id] * spent[n]
			end
		end
		local day, all = if type(data.daily) == "table" then data.daily else {}, 0
		for _, list in { day, if type(data.weekly) == "table" then data.weekly else {} } do
			for _, goal in list do
				if type(goal) ~= "table" or type(goal.id) ~= "string" or not finite(goal.progress) then
					continue
				end
				local old = OLD_GOALS_3[goal.id]
				local target = if old then old[1] else OLD_TARGETS_3[goal.id]
				if list == day and (goal.claimed == true or (target and goal.progress >= target)) then
					all += 1
				end
				if old and goal.claimed ~= true then
					if goal.progress >= old[1] then
						data.parts += old[2]
						goal.claimed = true
					elseif old[3] then
						goal.progress = math.floor(goal.progress / old[1] * old[3])
					end
				end
			end
		end
		if all == 3 and data.dailyBonus ~= true then
			data.parts += 40
		end
		data.giftDay = data.streakDay
		if type(data.stats) == "table" and finite(data.stats.match) then
			data.stats.round = data.stats.match
		end
		for _, key in
			{ "kits", "tested", "week", "weekly", "dailyBonus", "streak", "streakDay", "firstWinDay", "loaner", "loanerDay", "loanerUsed" }
		do
			data[key] = nil
		end
		return data
	end,
}

-- Fill what is missing and drop what has the wrong type, so nothing later has to check.
local MAP_TYPES: { [string]: string } = {
	owned = "boolean",
	stats = "number",
	medals = "boolean",
	codes = "boolean",
	passes = "boolean",
	steps = "boolean",
	records = "number",
	secrets = "boolean",
	seen = "boolean",
	tried = "number",
}
local function clean(data: any): Data
	for key, default in (fresh() :: any) :: { [string]: any } do
		local value = data[key]
		if type(value) ~= type(default) or (type(value) == "number" and not finite(value)) then
			data[key] = default
		end
	end
	for key, want in MAP_TYPES do
		for k, v in data[key] do
			if type(k) ~= "string" or type(v) ~= want or (want == "number" and not finite(v)) then
				data[key][k] = nil
			end
		end
	end
	local list = {}
	for _, goal in data.daily do
		if type(goal) == "table" and type(goal.id) == "string" and finite(goal.progress) then
			table.insert(list, { id = goal.id, progress = goal.progress, claimed = goal.claimed == true })
		end
	end
	data.daily = list
	local ops: { [string]: OpState } = {}
	for id, saved in data.ops do
		if type(id) == "string" and type(saved) == "table" then
			local op = Economy.newOp()
			for key, values in op :: any do
				for level in values do
					local value = if type(saved[key]) == "table" then saved[key][level] else nil
					values[level] = if finite(value) then math.max(0, value) else 0
				end
			end
			ops[id] = op -- also of a mission that is not in the game right now
		end
	end
	data.ops = ops
	data.parts = math.clamp(math.floor(data.parts), 0, MAX_PARTS)
	data.xp = math.max(0, math.floor(data.xp))
	local offer: { string } = {}
	for _, id in data.pickOffer do
		if type(id) == "string" and Economy.cosmetic(id) then
			table.insert(offer, id)
		end
	end
	data.pickOffer = offer
	return data
end

-- Store --------------------------------------------------------------------------------------------------------------

local storeCache: any = nil
local proven = false -- the real store has answered: never swap it after that

-- STUDIO ONLY. A place that is not published, or has "Studio access to API services" off, has no DataStores. Then this session
-- keeps profiles in memory, so everything can be built and claimed while playtesting. RunService:IsStudio() is false on every
-- live server, so a real player can never get this store.
local function useMemory(why: string): boolean
	if proven or not RunService:IsStudio() then
		return false
	end
	local records: { [string]: any } = {}
	storeCache = {
		UpdateAsync = function(_: any, key: string, fn: (any) -> any): any
			local new = fn(copy(records[key]))
			if new ~= nil then
				records[key] = copy(new)
			end
			return new
		end,
	}
	print(`[Studio] No DataStore access ({why}). Profiles are kept in memory and are lost when you press Stop.`)
	return true
end

local function denied(err: any): boolean -- not allowed, as opposed to a store that is slow today
	local text = string.lower(tostring(err))
	for _, mark in { "403", "502", "not allowed", "not enabled", "must publish", "rejected request" } do
		if string.find(text, mark, 1, true) then
			return true
		end
	end
	return false
end

local function store(): any -- throws without DataStore access, so only call it inside pcall
	if not storeCache and not (game.GameId == 0 and useMemory("the place is not published")) then
		storeCache = DataStoreService:GetDataStore(SAVE.store)
	end
	return storeCache
end

local claim: (s: Session) -> (string, Data?)
claim = function(s: Session): (string, Data?) -- "ok" | "locked" | "bad" | "error"
	local result, data = "error", nil :: any
	local ok, err = pcall(function()
		store():UpdateAsync(s.key, function(old: any): (any, any)
			result, data = "error", nil
			if old == nil then
				data = fresh()
			elseif type(old) ~= "table" or type(old.data) ~= "table" or not finite(old.v) or old.v > VERSION then
				result = "bad" -- damaged, or written by a newer server: leave it exactly as it is
				return nil
			else
				local lock = old.lock
				if type(lock) == "table" and lock.id ~= s.lock and finite(lock.at) and os.time() - lock.at < SAVE.lockStale then
					result = "locked"
					return nil
				end
				local good, made = pcall(function()
					local d = copy(old.data)
					for v = old.v, VERSION - 1 do
						d = MIGRATIONS[v](d)
					end
					return clean(d)
				end)
				if not good then
					warn("Profile: cannot read " .. s.key .. ": " .. tostring(made))
					result = "bad"
					return nil
				end
				data = made
			end
			result = "ok"
			return { v = VERSION, lock = { id = s.lock, at = os.time() }, data = copy(data) }, { s.player.UserId }
		end)
	end)
	if not ok then
		if denied(err) and useMemory(tostring(err)) then
			return claim(s)
		end
		warn("Profile: load failed: " .. tostring(err))
		return "error", nil
	end
	proven = true
	return result, data
end

local function write(s: Session): string -- "ok" | "lost" | "error"
	local result, release = "error", false
	local receipts: { string } = {}
	local ok, err = pcall(function()
		store():UpdateAsync(s.key, function(old: any): (any, any)
			if type(old) ~= "table" or type(old.lock) ~= "table" or old.lock.id ~= s.lock then
				result = "lost"
				return nil
			end
			result = "ok"
			release = s.leaving
			receipts = table.clone(s.data.receipts)
			local new = { v = VERSION, lock = nil :: any, data = copy(s.data) }
			if not release then
				new.lock = { id = s.lock, at = os.time() }
			end
			return new, { s.player.UserId }
		end)
	end)
	if not ok then
		warn("Profile: save failed: " .. tostring(err))
		return "error"
	end
	if result == "ok" then
		for _, id in receipts do
			s.saved[id] = true
		end
		s.released = s.released or release
	end
	return result
end

local startLoader: (s: Session) -> ()

local function saveSession(s: Session): boolean
	while s.busy do
		task.wait(0.1)
	end
	if s.released or s.status ~= "ready" then
		return false
	end
	s.busy = true
	local result = "error"
	for try = 1, SAVE.saveTries do
		result = write(s)
		if result ~= "error" then
			break
		end
		if try < SAVE.saveTries then
			task.wait(2 ^ (try - 1) + math.random() * 0.3)
		end
	end
	s.busy = false
	s.nextSave = os.clock() + SAVE.autosave
	if result == "lost" then
		-- Also seen when a releasing write was stored but Roblox reported an error: then nothing is missing
		warn("Profile: another server owns " .. s.key .. "; this copy will not be saved")
		s.status = "temporary"
		if not s.leaving then
			startLoader(s)
		end
	end
	return result == "ok"
end

local function finalSave(s: Session)
	s.leaving = true
	if s.status == "ready" then
		saveSession(s)
	end
	pending[s] = nil
end

local function call(fn: any, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("Profile: " .. tostring(err))
	end
end

startLoader = function(s: Session)
	task.spawn(function()
		local tries = 0
		while true do
			s.claiming = true
			local result, data = claim(s)
			s.claiming = false
			if result == "ok" and data then
				for key, value in s.carrySettings do
					data.settings[key] = value
				end
				s.carrySettings = {}
				for id in s.carrySeen do
					data.seen[id] = true
				end
				s.carrySeen = {}
				s.data = data
				s.status = "ready"
				s.nextSave = os.clock() + SAVE.autosave * (0.5 + 0.5 * math.random())
				for _, id in data.receipts do
					s.saved[id] = true
				end
				-- First what was earned meanwhile, so the hooks see all of it: stars give planes and hats, counts give medals
				for _, flown in s.carryOps do
					-- They were paid as if nothing was new; now it is known what was
					local done = Profile.saveOp(data, flown)
					if flown.story then
						continue
					end
					local rows = Economy.opPay(flown, done.paidStars, data.stats.op or 0)
					local owed = -(flown :: any).paid
					for _, row in rows do
						owed += row.parts
					end
					data.parts += math.max(0, owed)
					for _, count in Economy.opEvents(flown) do
						data.stats[count.event] = (data.stats[count.event] or 0) + count.amount
					end
				end
				s.carryOps = {}
				local parts, xp = s.carryParts, s.carryXp
				s.carryParts, s.carryXp = 0, 0
				if parts > 0 or xp > 0 then
					data.parts = math.min(MAX_PARTS, data.parts + parts + Economy.levelParts(data.xp, data.xp + xp))
					data.xp += xp
				end
				if sessions[s.player] == s then
					for _, fn in readyHooks do
						call(fn, s.player, data)
					end
				end
				if s.leaving then
					finalSave(s)
				else
					Profile.changed(s.player)
				end
				return
			end
			if s.leaving then
				pending[s] = nil
				return
			end
			tries += 1
			if result == "bad" or tries >= SAVE.quickLoads then
				if s.status == "loading" then
					s.status = "temporary"
					warn("Profile: " .. s.key .. " is on a temporary profile (" .. result .. ")")
					Profile.changed(s.player)
				end
				if result == "bad" then
					return
				end
			end
			s.sleeper = coroutine.running()
			task.wait(if s.status == "temporary" then SAVE.slowLoad else 2 ^ (tries - 1))
			s.sleeper = nil
		end
	end)
end

local function open(player: Player)
	if sessions[player] then
		return
	end
	local s: Session = {
		player = player,
		key = "u_" .. player.UserId,
		lock = game.JobId .. "/" .. HttpService:GenerateGUID(false),
		status = "loading",
		data = fresh(),
		carryParts = 0,
		carryXp = 0,
		carrySettings = {},
		carrySeen = {},
		carryOps = {},
		busy = false,
		leaving = false,
		removed = false,
		released = false,
		claiming = false,
		sleeper = nil,
		nextSave = math.huge,
		saved = {},
		dirty = true,
		log = {},
	}
	sessions[player] = s
	pending[s] = true
	startLoader(s)
end

function Profile.onLeave(player: Player)
	local s = sessions[player]
	if not s or s.removed then
		return
	end
	s.removed = true
	task.defer(function() -- let every other service finish its own goodbye first
		Profile.flushLog(player)
		sessions[player] = nil
		buckets[player] = nil
		s.leaving = true
		if s.sleeper then
			task.cancel(s.sleeper)
			s.sleeper = nil
			pending[s] = nil
		elseif not s.claiming then
			finalSave(s)
		end -- still asking the store: the loader sees `leaving` and finishes the job
	end)
end

function Profile.save(player: Player): boolean
	local s = sessions[player]
	return s ~= nil and saveSession(s)
end

-- Is this purchase id in the store (not only in memory)?
function Profile.receiptSaved(player: Player, id: string): boolean
	local s = sessions[player]
	return s ~= nil and s.status == "ready" and s.saved[id] == true
end

-- Reading ------------------------------------------------------------------------------------------------------------

function Profile.get(player: Player): Data?
	local s = sessions[player]
	return if s then s.data else nil
end

function Profile.status(player: Player): string
	local s = sessions[player]
	return if s then s.status else "gone"
end

function Profile.level(player: Player): number
	local s = sessions[player]
	return if s then Economy.level(s.data.xp).level else 1
end

function Profile.owns(data: Data, id: string): boolean
	if data.owned[id] then
		return true
	end
	local kit = Kits.Planes[id]
	if kit then
		return kit.starter
	elseif Kits.Missiles[id] then
		return Kits.Missiles[id].price == 0
	end
	for key in data.passes do
		local pass = Shop.Passes[key]
		if pass and table.find(pass.grants, id) then
			return true
		end
	end
	local item = Economy.cosmetic(id)
	return item ~= nil and not item.earn and (item.price == 0 or (item.vip and data.vip))
end

local function goalViews(list: { GoalState }): { any }
	local out = {}
	for _, state in list do
		local def = Economy.goal(state.id)
		if def then
			table.insert(out, {
				id = def.id,
				text = string.format(def.text, def.target),
				progress = math.min(state.progress, def.target),
				target = def.target,
				reward = def.reward,
				claimed = state.claimed,
			})
		end
	end
	return out
end

function Profile.view(player: Player): any
	local s = sessions[player]
	if not s then
		return nil
	end
	local data, t = s.data, os.time()
	local level = Economy.level(data.xp)
	local owned: { [string]: boolean } = {}
	for id in Kits.Planes do
		owned[id] = Profile.owns(data, id) or nil
	end
	for id in Kits.Missiles do
		owned[id] = Profile.owns(data, id) or nil
	end
	for _, item in Kits.Cosmetics do
		owned[item.id] = Profile.owns(data, item.id) or nil
	end
	local mastery: { [string]: number }, points: { [string]: number } = {}, {}
	for id in Kits.Planes do
		points[id] = math.floor(data.stats["mastery_" .. id] or 0)
		mastery[id] = Economy.masteryRank(points[id])
	end
	local records: { [string]: number } = {}
	for _, key in Goals.Records do
		records[key] = data.records[key]
	end
	local ops: { [string]: any } = {}
	for id, op in data.ops do
		local stars, best, top = 0, 0, 0
		for at, n in op.stars do
			stars = math.max(stars, n)
			top = if n > 0 then at else top
			best = if n > 0 then op.best[at] else best
		end
		ops[id] = { stars = stars, best = best, level = top, byLevel = table.clone(op.stars), fails = table.clone(op.fails) }
	end
	local nextOp, nextLevel = Economy.nextOp(data.ops)
	local view: any = {
		parts = data.parts,
		xp = data.xp,
		level = level.level,
		owned = owned,
		-- per operation: stars = most ever, level = highest won (0 = none), best = seconds at that level, byLevel = stars on each
		ops = ops,
		opsWon = data.stats.opWin or 0,
		opStars = Economy.totalStars(data.ops),
		nextOp = nextOp, -- what the big PLAY button offers
		nextLevel = nextLevel,
		equipped = table.clone(data.equipped),
		goals = goalViews(data.daily),
		goalsResetAt = Economy.nextDay(t),
		dailyReady = Economy.day(t) > data.giftDay and s.status == "ready",
		settings = table.clone(data.settings),
		stats = table.clone(data.stats),
		tutorialDone = data.tutorialDone,
		vip = data.vip,
		-- Beyond Types.ProfileView:
		status = s.status, -- "loading" | "ready" | "temporary" (nothing is being saved: say so)
		levelInto = level.into,
		levelNeed = level.need,
		stars = level.stars,
		dailyParts = Goals.Gift, -- the welcome gift, always the same
		medals = table.clone(data.medals),
		records = records,
		mastery = mastery,
		masteryPoints = points,
		secrets = table.clone(data.secrets),
		seen = table.clone(data.seen),
	}
	for _, fn in viewHooks do
		call(fn, player, data, view)
	end
	return view
end

function Profile.changed(player: Player)
	local s = sessions[player]
	if s then
		s.dirty = true
	end
end

function Profile.onReady(fn: (Player, Data) -> ())
	table.insert(readyHooks, fn)
end

function Profile.onView(fn: (Player, Data, any) -> ())
	table.insert(viewHooks, fn)
end

-- Earning and spending -----------------------------------------------------------------------------------------------

local function tell(player: Player, reason: string, parts: number, xp: number)
	Broadcast.to(player, "Reward", { reason = reason, amount = parts, xp = xp })
end

local function pay(s: Session, reason: string, parts: number, xp: number)
	local data = s.data
	local bonus = Economy.levelParts(data.xp, data.xp + xp)
	data.xp += xp
	data.parts = math.min(MAX_PARTS, data.parts + parts + bonus)
	if parts > 0 or xp > 0 then
		tell(s.player, reason, parts, xp)
	end
	if bonus > 0 then
		tell(s.player, "level", bonus, 0)
		if s.status == "ready" and ctx.Analytics then
			ctx.Analytics.economy(s.player, true, "Gameplay", "level", bonus, data.parts)
		end
	end
	s.dirty = true
end

local function amounts(parts: any, xp: any): (number, number)
	local p = if finite(parts) then math.clamp(math.floor(parts), 0, 100000) else 0
	local x = if finite(xp) then math.clamp(math.floor(xp), 0, 100000) else 0
	return p, x
end

-- This match's record. Survives leaving and rejoining the same server; dropped when MatchId changes.
local function record(player: Player): MatchRecord
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local id = if state then state:GetAttribute("MatchId") else nil
	if id ~= matchId then
		matchId = id
		table.clear(matches)
	end
	local r = matches[player.UserId]
	if not r then
		r = { parts = 0, xp = 0, summary = nil :: Summary?, op = nil :: any, counted = {}, flown = {}, tried = {} }
		matches[player.UserId] = r
		local s = sessions[player]
		if s and ctx.Analytics and (s.data.stats.round or 0) >= 1 then
			ctx.Analytics.step(player, "match2")
		end
	end
	return r
end

-- True the first time `name` happens to this player in this match
function Profile.once(player: Player, name: string): boolean
	local r = record(player)
	if r.counted[name] then
		return false
	end
	r.counted[name] = true
	return true
end

function Profile.thisMatch(player: Player): MatchRecord
	return record(player)
end

local FINISH_ONLY = { finish = true, win = true, op = true, stars = true, first = true, gift = true, golden = true }

function Profile.reward(player: Player, reason: string, parts: number, xp: number?): number
	local s = sessions[player]
	if not s or FINISH_ONLY[reason] then
		return 0
	end
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	if state and state:GetAttribute("Mode") == "Op" and (Goals.Parts :: any)[reason] then
		return 0 -- a mission pays for the whole (Config.Ops.Pay); moments and the golden toy still pay at once
	end
	local p, x = amounts(parts, xp)
	local r = record(player)
	p = math.min(p, math.max(0, Goals.Parts.actionCap - r.parts))
	x = math.min(x, math.max(0, Goals.Xp.actionCap - r.xp))
	if p == 0 and x == 0 then
		return 0
	end
	r.parts += p
	r.xp += x
	if s.status == "ready" then
		s.log[reason] = (s.log[reason] or 0) + p
	else
		s.carryParts += p
		s.carryXp += x
	end
	pay(s, reason, p, x)
	return p
end

function Profile.grant(player: Player, reason: string, parts: number, xp: number?, kind: string?): number
	local s = sessions[player]
	if not s or s.status ~= "ready" then
		return 0
	end
	local p, x = amounts(parts, xp)
	pay(s, reason, p, x)
	if p > 0 and ctx.Analytics then
		ctx.Analytics.economy(player, true, kind or "Gameplay", reason, p, s.data.parts)
	end
	return p
end

function Profile.spend(player: Player, parts: number, sku: string): boolean
	local s = sessions[player]
	if not s or s.status ~= "ready" or not finite(parts) or parts < 0 or s.data.parts < parts then
		return false
	end
	s.data.parts -= parts
	s.dirty = true
	if parts > 0 and ctx.Analytics then
		ctx.Analytics.economy(player, false, "Shop", sku, parts, s.data.parts)
	end
	return true
end

-- One analytics event per earning reason per match instead of one per shot-down plane
function Profile.flushLog(player: Player)
	local s = sessions[player]
	if not s or s.status ~= "ready" then
		return
	end
	for reason, parts in s.log do
		if parts > 0 and ctx.Analytics then
			ctx.Analytics.economy(player, true, "Gameplay", reason, parts, s.data.parts)
		end
	end
	table.clear(s.log)
end

type Give = (reason: string, parts: number, xp: number) -> ()

-- Both kinds of ending: what was earned in flight, what `reward` gives for the end, mastery and levels, on one list
local function settle(
	player: Player,
	s: Session,
	r: MatchRecord,
	info: {
		eligible: boolean,
		won: boolean,
		mvp: boolean,
		score: number,
		planeId: string,
		op: OpResult?,
	},
	reward: (give: Give) -> ()
): Summary
	local actionParts, actionXp = r.parts, r.xp
	local rows: { Row } = {}
	local sum: Summary = {
		rows = rows,
		parts = 0,
		xp = 0,
		levelBefore = 1,
		levelAfter = 1,
		before = Economy.level(math.max(0, s.data.xp - actionXp)),
		after = Economy.level(0),
	}
	r.summary = sum
	local function row(reason: string, parts: number, xp: number)
		if parts > 0 or xp > 0 then
			table.insert(rows, { reason = reason, parts = parts, xp = xp })
			sum.parts += parts
			sum.xp += xp
		end
	end
	local function give(reason: string, parts: number, xp: number)
		row(reason, parts, xp)
		if s.status == "ready" then
			s.log[reason] = (s.log[reason] or 0) + parts
		else
			s.carryParts += parts
			s.carryXp += xp
		end
		pay(s, reason, parts, xp)
	end
	row("actions", actionParts, actionXp) -- already paid in flight
	if info.eligible then
		reward(give)
		if ctx.Social and ctx.Social.friendsBonus(player) then
			give("friends", Economy.bonus(sum.parts), Economy.bonus(sum.xp))
		end
		if ctx.Analytics then
			ctx.Analytics.played(player)
		end
	end
	if ctx.Goals then
		row("mastery", ctx.Goals.finish(player, info.eligible, info.won, info.mvp, info.score, info.planeId, info.op), 0)
	end
	row("level", Economy.levelParts(math.max(0, s.data.xp - sum.xp), s.data.xp), 0)
	sum.after = Economy.level(s.data.xp)
	sum.levelBefore, sum.levelAfter = sum.before.level, sum.after.level
	Profile.flushLog(player)
	return sum
end

local function nothing(): Summary
	local none = Economy.level(0)
	return { rows = {}, parts = 0, xp = 0, levelBefore = 1, levelAfter = 1, before = none, after = none }
end

local function points(score: any): number
	return if finite(score) then math.clamp(score, 0, 1e6) else 0
end

function Profile.finishMatch(
	player: Player,
	info: { eligible: boolean, won: boolean, mvp: boolean, score: number, planeId: string }
): Summary
	local s = sessions[player]
	if not s then
		return nothing()
	end
	local r = record(player)
	if r.summary then
		return r.summary
	end
	local clean = {
		eligible = info.eligible,
		won = info.won,
		mvp = info.mvp,
		score = points(info.score),
		planeId = info.planeId,
		op = nil :: OpResult?,
	}
	local sum = settle(player, s, r, clean, function(give)
		give("finish", Economy.action("finish"))
		if info.won then
			give("win", Economy.action("win"))
		end
	end)
	if ctx.Analytics then
		ctx.Analytics.match(player, info.eligible, info.won, clean.score, info.planeId, sum.levelAfter)
	end
	return sum
end

-- Missions ---------------------------------------------------------------------------------------------------------------------

-- Writes the result down. Also run on the real save when a mission was flown before it had loaded
function Profile.saveOp(
	data: Data,
	result: OpResult
): { stars: number, wasStars: number, paidStars: number, best: number, newBest: boolean }
	local op = data.ops[result.id]
	if not op then
		op = Economy.newOp()
		data.ops[result.id] = op
	end
	local n = result.level
	local was, old = op.stars[n], op.best[n]
	local stars = if result.success then math.clamp(math.floor(result.stars or 1), 1, 3) else 0
	local paid = if old > 0 then was else 0 -- a star from `story` has no time: it was never paid for
	local newBest = false
	if result.story then
		stars = math.min(stars, 1)
		op.stars[n] = math.max(was, stars)
	elseif result.success then
		op.stars[n] = math.max(was, stars)
		newBest = old == 0 or result.seconds < old
		op.best[n] = if newBest then result.seconds else old
		op.fails[n], op.step[n] = 0, 0
	else
		op.fails[n] += 1
		op.step[n] = math.max(op.step[n], result.step or 1)
	end
	return { stars = stars, wasStars = was, paidStars = paid, best = op.best[n], newBest = newBest }
end

-- Planes and hats that come with stars. Also run at load, so a changed number of stars never leaves anyone out
local function starGifts(data: Data): { string }
	local got: { string } = {}
	local total = Economy.totalStars(data.ops)
	local function check(id: string)
		local need = Economy.starsNeeded(id)
		if need and total >= need and not data.owned[id] then
			data.owned[id] = true
			table.insert(got, id)
		end
	end
	for id in Kits.Planes do
		check(id)
	end
	for _, item in Kits.Cosmetics do
		check(item.id)
	end
	return got
end

function Profile.finishOp(player: Player, given: OpResult): any
	local s = sessions[player]
	local id, level = given.id, math.floor(given.level)
	if not s or not Economy.operation(id) or level < 1 or level > Economy.OP_LEVELS then
		return { rewards = nothing(), unlocks = {}, wasStars = 0, best = 0, newBest = false, newStars = 0, nextId = id, nextLevel = 1 }
	end
	local r = record(player)
	if r.summary then
		return r.op
			or { rewards = r.summary, unlocks = {}, wasStars = 0, best = 0, newBest = false, newStars = 0, nextId = id, nextLevel = 1 }
	end
	local data = s.data
	local result: OpResult = table.clone(given)
	result.level = level
	result.seconds = if finite(given.seconds) then math.clamp(math.floor(given.seconds * 10 + 0.5) / 10, 0.1, 3600) else 3600
	result.eligible = given.eligible ~= false
	result.friend = ctx.Social ~= nil and ctx.Social.friendFlying(player)
	local before: { [string]: boolean } = {}
	for _, open in Economy.openOps(data.ops) do
		before[open.id .. open.level] = true
	end
	local ready = s.status == "ready"
	result.story = given.story == true and not result.eligible and given.success
	local keep = result.eligible or result.story
	local done = { stars = 0, wasStars = 0, paidStars = 0, best = 0, newBest = false }
	if keep then
		done = Profile.saveOp(data, result)
	end
	result.stars = done.stars
	-- Without the save nobody knows what is new: pay the least now, the rest when it arrives
	local pay, xp = Economy.opPay(result, if ready then done.paidStars else 3, if ready then data.stats.op or 0 else math.huge)
	if not ready and keep then
		local carried: any = table.clone(result)
		carried.paid = 0
		for _, row in pay do
			carried.paid += row.parts
		end
		table.insert(s.carryOps, carried)
	end
	local sum = settle(player, s, r, {
		eligible = result.eligible :: boolean,
		won = result.success,
		mvp = result.mvp == true,
		score = points(result.score),
		planeId = result.planeId,
		op = result,
	}, function(give)
		for i, row in pay do
			give(row.reason, row.parts, if i == 1 then xp else 0)
		end
	end)

	local unlocks: { Unlock } = {}
	for _, open in Economy.openOps(data.ops) do
		if not before[open.id .. open.level] then
			table.insert(unlocks, { kind = if open.level == 1 then "op" else "level", id = open.id, level = open.level })
		end
	end
	for _, got in starGifts(data) do
		table.insert(unlocks, { kind = if Kits.Planes[got] then "plane" else "look", id = got })
	end
	for _, item in Economy.shelf() do
		if ready and item.price <= data.parts and item.price > data.parts - sum.parts and not Profile.owns(data, item.id) then
			table.insert(unlocks, { kind = "afford", id = item.id, price = item.price, what = item.what })
		end
	end
	local nextId, nextLevel = Economy.nextOp(data.ops)
	local answer = {
		rewards = sum,
		unlocks = unlocks,
		stars = done.stars,
		wasStars = done.wasStars,
		best = done.best,
		newBest = done.newBest and result.success,
		newStars = math.max(0, done.stars - done.wasStars),
		nextId = nextId,
		nextLevel = nextLevel,
	}
	r.op = answer
	if ctx.Analytics then
		ctx.Analytics.op(player, result, done.stars)
	end
	s.dirty = true
	return answer
end

function Profile.opOpen(player: Player, id: string, level: number): (boolean, string?)
	local s = sessions[player]
	return Economy.opOpen(if s then s.data.ops else {}, id, level)
end

function Profile.opHelp(player: Player, id: string, level: number): (number, number)
	local s = sessions[player]
	local op = if s then s.data.ops[id] else nil
	return if op then op.fails[level] or 0 else 0, if op then op.step[level] or 0 else 0
end

-- Bests, secrets, planes ----------------------------------------------------------------------------------------------------

function Profile.records(player: Player, stats: { [string]: number }): { { key: string, value: number, old: number } }
	local list: { { key: string, value: number, old: number } } = {}
	local s = sessions[player]
	if not s or s.status ~= "ready" then
		return list -- without the save we don't know what the old best was
	end
	for _, key in Goals.Records do
		local value: any = stats[key]
		local old = s.data.records[key] or 0
		if finite(value) and math.floor(value) > old then
			local new = math.min(math.floor(value), 1e6)
			s.data.records[key] = new
			table.insert(list, { key = key, value = new, old = old })
		end
	end
	if #list > 0 then
		s.dirty = true
		Broadcast.to(player, "Record", { list = list })
	end
	return list
end

local function secretLines(): { any }
	return (Layout :: any).Secrets or {} -- of the map that is on
end

-- Every line of the HOUSE found: the look, whichever map is on. Also run at load, so it can never be missed.
local function explorer(data: Data)
	for _, line in HouseMap.Secrets do
		if not data.secrets[line.id] then
			return
		end
	end
	data.owned[Goals.Secrets.look] = true
end

function Profile.foundSecret(player: Player, id: string): boolean
	local s = sessions[player]
	if not s or s.status ~= "ready" or type(id) ~= "string" or s.data.secrets[id] then
		return false
	end
	for _, line in secretLines() do
		if line.id == id then
			s.data.secrets[id] = true
			explorer(s.data)
			local count = 0
			for _, other in secretLines() do
				count += if s.data.secrets[other.id] then 1 else 0
			end
			local slot = if ctx.Slots then ctx.Slots.of(player) else nil
			Broadcast.to(player, "Secret", { slot = slot, id = id, count = count, total = #secretLines() })
			Profile.grant(player, "secret", Goals.Secrets.parts, 0)
			if ctx.Analytics then
				ctx.Analytics.event(player, "SecretFound", count, "Secret - " .. id)
			end
			return true
		end
	end
	return false
end

function Profile.flyingPlane(player: Player): string
	return ctx.Kits.equipped(player).Plane
end

function Profile.mastery(player: Player, planeId: string): number
	local s = sessions[player]
	return if s then Economy.masteryRank(s.data.stats["mastery_" .. tostring(planeId)] or 0) else 0
end

-- Actions ------------------------------------------------------------------------------------------------------------

function Profile.action(name: string, fn: Handler, rule: Rule?)
	handlers[name] = { fn = fn, rule = rule or {} }
end

local function allowed(player: Player, name: string, rate: number, burst: number): boolean
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local b = mine[name]
	if not b then
		b = { tokens = burst, at = now }
		mine[name] = b
	end
	b.tokens = math.min(burst, b.tokens + (now - b.at) * rate)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function invoke(player: Player, name: any, args: any): { [string]: any }
	local s = sessions[player]
	if not s then
		return { ok = false, error = "Not in the game" }
	end
	if not allowed(player, "*", Shop.Remote.rate, Shop.Remote.burst) then
		return { ok = false, error = "Too fast, wait a moment" }
	end
	local handler = if type(name) == "string" and #name <= 32 then handlers[name] else nil
	if not handler or (args ~= nil and type(args) ~= "table") then
		return { ok = false, error = "Unknown request" }
	end
	if not allowed(player, name, handler.rule.rate or 3, handler.rule.burst or 6) then
		return { ok = false, error = "Too fast, wait a moment" }
	end
	if s.status ~= "ready" and not handler.rule.any then
		return {
			ok = false,
			error = if s.status == "loading"
				then "Your save is still loading"
				else "Your save can't be reached right now. You can keep flying",
		}
	end
	local good, result, problem = pcall(handler.fn, player, s.data, args or {})
	if not good then
		warn("Profile: action " .. name .. " failed: " .. tostring(result))
		return { ok = false, error = "Something went wrong" }
	end
	if not result then
		return { ok = false, error = problem or "Not possible" }
	end
	result.ok = true
	return result
end

local MAX_SETTINGS = 40

function Profile.init(context: { [string]: any })
	ctx = context
	Profile.onReady(function(_: Player, data: Data)
		explorer(data)
		starGifts(data)
	end)
	Net.func("Action").OnServerInvoke = invoke

	Profile.action("GetProfile", function(player)
		return { profile = Profile.view(player) }, nil
	end, { any = true, rate = 1, burst = 5 })

	-- A cutscene was watched or skipped (docs/OPS.md 10)
	Profile.action("Seen", function(player, data, args)
		local id = args.id
		if id ~= "opening" and id ~= "epilogue" and not Economy.operation(id) then
			return nil, "Unknown scene"
		end
		data.seen[id] = true
		local s = sessions[player]
		if s and s.status ~= "ready" then
			s.carrySeen[id] = true
		end
		Profile.changed(player)
		return { id = id }, nil
	end, { any = true, rate = 1, burst = 5 })

	-- The Settings screen owns the names; here only the shape is checked
	Profile.action("SetSetting", function(player, data, args)
		local key, value = args.key, args.value
		if type(key) ~= "string" or #key > 24 or not string.match(key, "^%a%w*$") then
			return nil, "Unknown setting"
		end
		local good = type(value) == "boolean"
			or (finite(value) and math.abs(value) <= 1000)
			or (type(value) == "string" and #value <= 24 and string.match(value, "^%w*$") ~= nil)
		if not good then
			return nil, "Unknown setting"
		end
		if data.settings[key] == nil then
			local count = 0
			for _ in data.settings do
				count += 1
			end
			if count >= MAX_SETTINGS then
				return nil, "Unknown setting"
			end
		end
		data.settings[key] = value
		local s = sessions[player]
		if s and s.status ~= "ready" then
			s.carrySettings[key] = value -- keep it when the save arrives
		end
		Profile.changed(player)
		return {}, nil
	end, { any = true, rate = 5, burst = 20 })
end

function Profile.start(_: any)
	Players.PlayerRemoving:Connect(Profile.onLeave)
	Players.PlayerAdded:Connect(open)
	for _, player in Players:GetPlayers() do
		task.spawn(open, player)
	end

	task.spawn(function() -- autosave
		while true do
			task.wait(1)
			for _, s in sessions do
				if s.status == "ready" and not s.busy and not s.removed and os.clock() >= s.nextSave then
					s.nextSave = os.clock() + SAVE.autosave
					task.spawn(saveSession, s)
				end
			end
		end
	end)
	task.spawn(function() -- views, at most four a second
		while true do
			task.wait(0.25)
			for player, s in sessions do
				if s.dirty then
					s.dirty = false
					Net.event("Profile"):FireClient(player, Profile.view(player))
				end
			end
		end
	end)

	game:BindToClose(function()
		for player in table.clone(sessions) do
			Profile.onLeave(player)
		end
		local limit = os.clock() + SAVE.closeWait
		while next(pending) and os.clock() < limit do
			task.wait(0.1)
		end
	end)
end

return Profile
