--!strict
-- The server crown and the weekly XP board (Config.Leaderboard).
--   Crown: the human with the most XP earned this server visit (at least one finished match, at
--   least CrownMinHumans humans on the server; a tie goes to whoever got there first). Player
--   attribute Crown = true.
--   Weekly board: OrderedDataStore QL_WeeklyXp_<week>. A player's weekly XP is written at match end
--   at most once per WriteEvery seconds (a skipped write is retried by the next match end or when
--   they leave); the top Top entries are read every ReadEvery seconds and cached. Names come from
--   UserService (display names only). Budget with 8 players: ~8 writes/min and 1 read per 5 min.
--
-- API (Progression calls these):
--   Leaderboard.noteXp(player, xpThisMatch, weeklyXp)   after a finished match's XP is in the profile
--   Leaderboard.board(player) -> { Ok, Top = {{Rank, Name, Xp}}, You: number?, YouXp: number }
--   Leaderboard.week() -> number
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local L = Config.Leaderboard

local Leaderboard = {}

type Entry = { Rank: number, UserId: number, Name: string, Xp: number }

local visitXp: { [Player]: { Xp: number, At: number } } = {}
local lastWrite: { [Player]: number } = {}
-- weekly XP not yet written, with the week it belongs to (a write that waits past Monday 00:00
-- UTC still goes to its own week's board, never as the new week's score)
local pendingWrite: { [Player]: { Xp: number, Week: number } } = {}
local cache: { Ok: boolean, Week: number, Top: { Entry } } = { Ok = false, Week = -1, Top = {} }
local names: { [number]: string } = {}
local crownHolder: Player? = nil

function Leaderboard.week(): number
	return (os.time() - L.WeekOffset) // 604800
end

local function storeFor(week: number): OrderedDataStore?
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(L.StorePrefix .. tostring(week))
	end)
	return if ok then result else nil
end

local function write(player: Player, xp: number, week: number)
	local store = storeFor(week)
	if not store then
		return
	end
	lastWrite[player] = os.clock()
	pendingWrite[player] = nil
	local userId = player.UserId
	task.spawn(function()
		local ok, err = pcall(function()
			store:SetAsync(tostring(userId), math.floor(xp))
		end)
		if not ok then
			warn("[Leaderboard] write failed", err)
		end
	end)
end

local function refreshCrown()
	local humans = #Players:GetPlayers()
	local best: Player? = nil
	local bestXp, bestAt = 0, math.huge
	if humans >= L.CrownMinHumans then
		for p, v in visitXp do
			if p.Parent and v.Xp > 0 and (v.Xp > bestXp or (v.Xp == bestXp and v.At < bestAt)) then
				best, bestXp, bestAt = p, v.Xp, v.At
			end
		end
	end
	if best == crownHolder then
		return
	end
	local old = crownHolder
	if old and old.Parent then
		old:SetAttribute("Crown", false)
	end
	crownHolder = best
	if best then
		best:SetAttribute("Crown", true)
	end
end

function Leaderboard.noteXp(player: Player, xp: number, weeklyXp: number)
	local v = visitXp[player]
	if not v then
		v = { Xp = 0, At = os.clock() }
		visitXp[player] = v
	end
	if xp > 0 then
		v.Xp += xp
		v.At = os.clock() -- when they reached this total (ties go to the earlier one)
	end
	refreshCrown()
	if weeklyXp <= 0 then
		return
	end
	local week = Leaderboard.week()
	local old = pendingWrite[player]
	if old and old.Week ~= week then
		write(player, old.Xp, old.Week) -- last week's leftover goes to last week's board first
		lastWrite[player] = nil
	end
	if os.clock() - (lastWrite[player] or -math.huge) >= L.WriteEvery then
		write(player, weeklyXp, week)
	else
		pendingWrite[player] = { Xp = weeklyXp, Week = week }
	end
end

local function fetchNames(ids: { number })
	local missing = {}
	for _, id in ids do
		if not names[id] and id > 0 then
			table.insert(missing, id)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok and type(infos) == "table" then
		for _, info in infos :: { any } do
			if type(info) == "table" and type(info.Id) == "number" and type(info.DisplayName) == "string" then
				names[info.Id] = info.DisplayName
			end
		end
	end
end

local function read()
	local week = Leaderboard.week()
	local store = storeFor(week)
	if not store then
		cache.Ok = false
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, L.Top)
	end)
	if not ok or not pages then
		cache.Ok = false
		return
	end
	local got, page = pcall(function()
		return (pages :: DataStorePages):GetCurrentPage()
	end)
	if not got or type(page) ~= "table" then
		cache.Ok = false
		return
	end
	local top: { Entry } = {}
	local ids = {}
	for i, row in page :: { any } do
		local id = tonumber(row.key)
		local value = tonumber(row.value)
		if id and value then
			table.insert(top, { Rank = i, UserId = id, Name = "", Xp = value })
			table.insert(ids, id)
		end
	end
	fetchNames(ids)
	for _, e in top do
		e.Name = names[e.UserId] or "Duck"
	end
	cache = { Ok = true, Week = week, Top = top }
end

function Leaderboard.board(player: Player): { [string]: any }
	local rows = {}
	local you: number? = nil
	local okNow = cache.Ok and cache.Week == Leaderboard.week()
	if okNow then
		for _, e in cache.Top do
			table.insert(rows, { Rank = e.Rank, Name = e.Name, Xp = e.Xp })
			if e.UserId == player.UserId then
				you = e.Rank
			end
		end
	end
	return { Ok = okNow, Top = rows, You = you }
end

function Leaderboard.start()
	task.spawn(function()
		while true do
			read()
			task.wait(L.ReadEvery)
		end
	end)
	-- leftovers that hit the write limit go out once the limit allows (or when they leave)
	task.spawn(function()
		while true do
			task.wait(L.WriteEvery / 2)
			for p, pending in pendingWrite do
				if p.Parent and os.clock() - (lastWrite[p] or -math.huge) >= L.WriteEvery then
					write(p, pending.Xp, pending.Week)
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(refreshCrown)
	Players.PlayerRemoving:Connect(function(p: Player)
		local pending = pendingWrite[p]
		if pending then
			write(p, pending.Xp, pending.Week)
		end
		visitXp[p] = nil
		lastWrite[p] = nil
		pendingWrite[p] = nil
		if crownHolder == p then
			crownHolder = nil
		end
		task.defer(refreshCrown)
	end)
end

return Leaderboard
