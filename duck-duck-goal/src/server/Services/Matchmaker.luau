--!strict
-- Play Online matchmaking across servers (Config.Online). Published game only: Studio can't reserve
-- servers or teleport, so Session switches its one server in place there instead.
--
-- Every online match runs on its own reserved server and is listed in a MemoryStore sorted map per
-- team size ("DuckballOnline_v1_<size>"), keyed by its PrivateServerId:
--   { Code = access code, Size = n, Humans = people with a duck, Open = still takes people,
--     Claims = { [userId string] = os.time() a seat was claimed by someone travelling there } }
-- Lobby side, Matchmaker.find: claim seats in a listed match that is open and has room (matches
--   with people waiting first, then the oldest), or reserve a new server and list it.
-- Match side, Matchmaker.host: the reserved server's heartbeat keeps its listing fresh (people,
--   open or not, claims that arrived or ran out). A listing nobody refreshes expires (EntryTtl).
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Match = require(script.Parent:WaitForChild("Match"))

local O = Config.Online

local Matchmaker = {}

type Listing = { Code: string, Size: number, Humans: number, Open: boolean, Claims: { [string]: number } }

local maps: { [number]: MemoryStoreSortedMap } = {}
local function mapFor(size: number): MemoryStoreSortedMap
	local m = maps[size]
	if not m then
		m = MemoryStoreService:GetSortedMap(O.MapName .. tostring(size))
		maps[size] = m
	end
	return m
end

local function isListing(v: unknown): boolean
	if type(v) ~= "table" then
		return false
	end
	local t = v :: any
	return type(t.Code) == "string" and type(t.Size) == "number" and type(t.Humans) == "number" and type(t.Claims) == "table"
end

-- claims still held (not run out); `here` = userIds already on the match server (their claim is done)
local function liveClaims(l: Listing, now: number, here: { [string]: boolean }?): number
	local n = 0
	for uid, at in l.Claims do
		if type(at) ~= "number" or now - at > O.SeatHold or (here and here[uid]) then
			l.Claims[uid] = nil
		else
			n += 1
		end
	end
	return n
end

local function freeSeats(l: Listing, now: number): number
	return l.Size * 2 - l.Humans - liveClaims(l, now, nil)
end

----------------------------------------------------------------------------------------------------
-- Lobby side
----------------------------------------------------------------------------------------------------

-- Claims seats for `group` in a listed match of `size`. Returns its access code, or nil.
local function claim(group: { Player }, size: number): string?
	local map = mapFor(size)
	local ok, items = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Ascending, O.ScanCount)
	end)
	if not ok or type(items) ~= "table" then
		warn("[Matchmaker] couldn't read listings:", items)
		return nil
	end
	local now = os.time()
	type Candidate = { Key: string, Humans: number, Waiting: number }
	local candidates: { Candidate } = {}
	for _, item in items :: { any } do
		local v = item.value
		if isListing(v) and v.Open == true and v.Size == size then
			local l = v :: Listing
			local taken = l.Humans + liveClaims(l, now, nil)
			if l.Size * 2 - taken >= #group then
				table.insert(candidates, { Key = item.key, Humans = taken, Waiting = taken })
			end
		end
	end
	-- people already waiting first (so two searchers meet), fullest first
	table.sort(candidates, function(a, b)
		return a.Waiting > b.Waiting
	end)
	for _, c in candidates do
		local code: string? = nil
		local done, err = pcall(function()
			map:UpdateAsync(c.Key, function(old: any)
				-- (MemoryStore may run this again after a write conflict: only the last run counts)
				code = nil
				if not isListing(old) or old.Open ~= true then
					return nil
				end
				local l = old :: Listing
				if freeSeats(l, os.time()) < #group then
					return nil
				end
				for _, p in group do
					l.Claims[tostring(p.UserId)] = os.time()
				end
				code = l.Code
				return l
			end, O.EntryTtl)
		end)
		if not done then
			warn("[Matchmaker] claim failed:", err)
		elseif code then
			return code
		end
	end
	return nil
end

-- Reserves a new server for an online match of `size` and lists it with `group`'s seats claimed.
local function create(group: { Player }, size: number): string?
	local ok, code, serverId = pcall(function()
		return TeleportService:ReserveServer(game.PlaceId)
	end)
	if not ok or type(code) ~= "string" then
		warn("[Matchmaker] couldn't reserve a server:", code)
		return nil
	end
	local claims: { [string]: number } = {}
	for _, p in group do
		claims[tostring(p.UserId)] = os.time()
	end
	local listing: Listing = { Code = code, Size = size, Humans = 0, Open = true, Claims = claims }
	if type(serverId) == "string" and serverId ~= "" then
		local listed, err = pcall(function()
			mapFor(size):SetAsync(serverId, listing, O.EntryTtl)
		end)
		if not listed then
			-- still a match: it just can't be found by others (bots fill in after the search)
			warn("[Matchmaker] couldn't list the new match:", err)
		end
	end
	return code
end

-- Finds (or makes) an online match of `size` with room for `group`. Returns the reserved server's
-- access code, and whether it was an existing match.
function Matchmaker.find(group: { Player }, size: number): (string?, boolean)
	local code = claim(group, size)
	if code then
		return code, true
	end
	return create(group, size), false
end

----------------------------------------------------------------------------------------------------
-- Match side
----------------------------------------------------------------------------------------------------

-- On a reserved server: the size this server is listed under, or nil when it isn't a listed online
-- match. Teleport data travels through the client, so a listing outranks it.
function Matchmaker.listedSize(): number?
	local key = game.PrivateServerId
	if key == "" then
		return nil
	end
	for _, size in Config.Match.Sizes do
		local ok, v = pcall(function()
			return mapFor(size):GetAsync(key)
		end)
		if ok and isListing(v) then
			return size
		end
	end
	return nil
end

local hosting = false

-- Called on a reserved server running a matchmade online match: keeps its listing fresh.
function Matchmaker.host()
	if hosting then
		return
	end
	hosting = true
	local key = game.PrivateServerId
	if key == "" then
		return
	end
	local function beat(closing: boolean)
		local size = Match.teamSize()
		local here: { [string]: boolean } = {}
		for _, p in Players:GetPlayers() do
			here[tostring(p.UserId)] = true
		end
		-- people on the server count even before their duck spawns (a profile can take a while)
		local humans = math.max(Match.humanCount(), #Players:GetPlayers())
		local open = not closing and Match.joinOpen()
		pcall(function()
			mapFor(size):UpdateAsync(key, function(old: any)
				if not isListing(old) then
					return nil -- never listed, or expired: it can't be listed again without its code
				end
				local l = old :: Listing
				local now = os.time()
				liveClaims(l, now, here)
				l.Humans = humans
				l.Open = open and l.Size * 2 - humans > 0
				return l
			end, if closing then 1 else O.EntryTtl)
		end)
	end
	game:BindToClose(function()
		beat(true)
	end)
	task.spawn(function()
		while true do
			beat(false)
			task.wait(O.Heartbeat)
		end
	end)
end

return Matchmaker
