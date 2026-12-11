--!strict
-- What this server is for, and the home screen's requests.
--   Public server   "Online": players land on the home screen (its own match runs with bots behind it).
--   Reserved server "Online" (a matchmade 1v1/2v2/3v3: Matchmaker.luau, Config.Online), "Bots" (vs bots
--   and co-op), "Ranked" (light: you or your squad + bots vs bots) or "Tutorial", picked by the
--   teleport that made it.
-- Play Online (size 1-3) finds a listed online match with room or reserves a new one (Matchmaker);
-- that server waits Config.Online.SearchTime for people before bots fill in.
-- Studio can't teleport, so there the server switches its own mode in place (Config.Session); Play
-- Online then only meets people on the same Studio server.
-- Also runs co-op squads (invite people on this server, then teleport together) and saves
-- TutorialDone through PlayerData flags.
-- First session (Config.FirstSession): when the tutorial ends, the same server switches in place to
-- a Bots Easy match (no trip home). The starter hat comes with the tutorial goal, or after the first
-- finished match for a skipped tutorial. "Easy until ready": NewPlayer players get Easy preselected
-- and keep an Online match's bots at Easy.
-- Published: ReplicatedStorage.Session attributes Kind, Difficulty, Studio; Player attributes Ready,
-- TutorialDone, InMatch (Match), SquadHost (userId of your squad's leader, 0 = none), NewPlayer,
-- FirstMatch (no finished match yet: TutorialUi's first-match tips).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Match = require(script.Parent:WaitForChild("Match"))
local Tutorial = require(script.Parent:WaitForChild("Tutorial"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Matchmaker = require(script.Parent:WaitForChild("Matchmaker"))

local S = Config.Session
local FS = Config.FirstSession
local FLAG = Config.Tutorial.SaveFlag
-- set only when the tutorial goal really scores (a skip sets FLAG alone): Pond Pal reads it
local FINISHED_FLAG = Config.Tutorial.FinishedFlag

local Session = {}

local info: Configuration
local notice: RemoteEvent
local isStudio = RunService:IsStudio()
local reserved = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
local kindChosen = not reserved -- a reserved server learns its mode from the first arrival
local requests: { [Player]: { Count: number, Since: number } } = {}
local squadOf: { [Player]: Player } = {} -- member (or leader) -> leader
local invites: { [Player]: { [number]: number } } = {} -- invitee -> leader userId -> time sent
local teleporting: { [Player]: boolean } = {}
local teleportStamp: { [Player]: number } = {} -- os.clock() of each player's latest accepted teleport (watchdog)
local declined: { [Player]: { [number]: number } } = {} -- invitee -> leader userId -> blocked until
local lastLeave: { [Player]: number } = {}
local inviteLog: { [Player]: { Count: number, Since: number } } = {} -- leader -> invites this minute

local function isDifficulty(v: unknown): boolean
	return type(v) == "string" and table.find(Config.Difficulty.Order, v) ~= nil
end

local function toast(player: Player, text: string)
	notice:FireClient(player, "Toast", text, nil)
end

local function setKind(kind: string, difficulty: string?, size: number?, search: boolean?)
	Match.configure(kind, difficulty, size, search)
	info:SetAttribute("Kind", kind)
	info:SetAttribute("Difficulty", Match.difficulty())
	info:SetAttribute("TeamSize", Match.teamSize())
end

local function tutorialDone(player: Player): boolean
	-- (TutorialAssumed: the profile never loaded here, so "done" was only assumed; the next server
	-- must read the real flag instead of saving the guess)
	return player:GetAttribute("TutorialDone") == true and player:GetAttribute("TutorialAssumed") ~= true
end

----------------------------------------------------------------------------------------------------
-- First session: starter hat, "Easy until ready"
----------------------------------------------------------------------------------------------------

-- Progression is P1's module (wave 2); loaded on first use so this file works with or without it.
local progression: any = nil
local function getProgression(): any
	if progression == nil then
		progression = false
		local m = script.Parent:FindFirstChild("Progression")
		if m and m:IsA("ModuleScript") then
			local ok, mod = pcall(require, m)
			if ok then
				progression = mod
			else
				warn("[Session] Progression failed to load:", mod)
			end
		end
	end
	return if progression then progression else nil
end

-- Analytics is P1's module too: every call guarded and wrapped in a pcall.
local analytics: any = nil
local function track(fnName: string, ...: any)
	if analytics == nil then
		analytics = false
		local m = script.Parent:FindFirstChild("Analytics")
		if m and m:IsA("ModuleScript") then
			local ok, mod = pcall(require, m)
			analytics = if ok then mod else false
		end
	end
	local fn = analytics and analytics[fnName]
	if fn then
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[Session] Analytics." .. fnName .. " failed:", err)
		end
	end
end

-- The tutorial goal scored: Progression grants the starter hat and Pond Pal and saves once.
-- Returns true when it took care of the save.
local function tutorialRewards(player: Player): boolean
	local P = getProgression()
	if P and P.tutorialFinished then
		local ok, err = pcall(P.tutorialFinished, player)
		if ok then
			return true
		end
		warn("[Session] tutorialFinished failed:", err)
	end
	return false
end

-- The player's level from their saved XP (the Level attribute may not be published yet).
local function levelOf(player: Player): number
	local P = getProgression()
	local profile = PlayerData.get(player)
	if P and P.levelOf and profile then
		local ok, level = pcall(P.levelOf, profile.Xp)
		if ok and type(level) == "number" then
			return level
		end
	end
	local level = player:GetAttribute("Level")
	return if type(level) == "number" then level else 1
end

local function isNewbie(player: Player): boolean
	local profile = PlayerData.get(player)
	return profile ~= nil and profile.Stats.Matches < FS.EasyMatches and profile.Stats.Wins == 0
end

local function savedDifficulty(player: Player): string
	local saved = PlayerData.getFlag(player, "Difficulty")
	return if isDifficulty(saved) then saved :: string else S.DefaultDifficulty
end

-- NewPlayer and FirstMatch from the saved stats. While NewPlayer, Vs bots preselects Easy
-- (the Difficulty attribute the home screen reads); afterwards it goes back to the saved choice.
local function refreshNewbie(player: Player)
	if not player.Parent then
		return
	end
	local newbie = isNewbie(player)
	local was = player:GetAttribute("NewPlayer")
	player:SetAttribute("NewPlayer", newbie)
	local profile = PlayerData.get(player)
	player:SetAttribute("FirstMatch", profile ~= nil and profile.Stats.Matches == 0)
	if profile then
		player:SetAttribute("MatchesPlayed", profile.Stats.Matches) -- Moods: Day for the first FirstSession.DayMatches
	end
	if newbie ~= was then
		player:SetAttribute("Difficulty", if newbie then FS.EasyDifficulty else savedDifficulty(player))
	end
end

-- An Online match plays its bots at Easy while a NewPlayer is in it (Bots reads Skill live).
local function easeOnlineBots()
	local newbie = false
	if info:GetAttribute("Kind") == "Online" then
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("InMatch") == true and p:GetAttribute("NewPlayer") == true then
				newbie = true
				break
			end
		end
	end
	for _, d in Ducks.List do
		if d.IsBot then
			local m = d.Model
			local skill = m:GetAttribute("Skill")
			if newbie and skill ~= FS.EasyDifficulty then
				m:SetAttribute("NewbieEased", skill)
				m:SetAttribute("Skill", FS.EasyDifficulty)
			elseif not newbie then
				local before = m:GetAttribute("NewbieEased")
				if type(before) == "string" then
					m:SetAttribute("Skill", before)
					m:SetAttribute("NewbieEased", nil)
				end
			end
		end
	end
end

-- Results are up: the stats (counted by Shop as the results start) may have ended "Easy until
-- ready". (A skipped tutorial's starter hat comes with Progression.matchEnd, in the match-end save.)
local function onResults()
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMatch") == true then
			refreshNewbie(p)
		end
	end
end

local function rankedUnlockLevel(): number
	local R = (Config :: any).Ranked
	if type(R) == "table" and type(R.UnlockLevel) == "number" then
		return R.UnlockLevel
	end
	return S.RankedUnlockLevel
end

-- "You + 2 BOTS vs 3 BOTS" for the Ranked loading card (every bot is labelled).
local function rankedLine(humans: number): string
	local teamSize = Config.Match.TeamSize
	local friends = math.clamp(humans - 1, 0, teamSize - 1)
	local bots = teamSize - 1 - friends
	local parts = {}
	if friends > 0 then
		table.insert(parts, string.format("%d %s", friends, if friends == 1 then "friend" else "friends"))
	end
	if bots > 0 then
		table.insert(parts, string.format("%d %s", bots, if bots == 1 then "BOT" else "BOTS"))
	end
	return string.format(S.Text.RankedLoading, table.concat(parts, " + "), teamSize)
end

----------------------------------------------------------------------------------------------------
-- Squads
----------------------------------------------------------------------------------------------------

local function members(leader: Player): { Player }
	local list = { leader }
	for member, l in squadOf do
		if l == leader and member ~= leader and member.Parent then
			table.insert(list, member)
		end
	end
	return list
end

local function setSquad(player: Player, leader: Player?)
	squadOf[player] = leader
	if player.Parent then
		player:SetAttribute("SquadHost", if leader then leader.UserId else 0)
	end
end

local function leaveSquad(player: Player)
	local leader = squadOf[player]
	if not leader then
		return
	end
	if leader == player then
		-- the leader leaving breaks the squad up
		for _, m in members(player) do
			if m ~= player then
				setSquad(m, nil)
				toast(m, player.DisplayName .. " closed the squad")
			end
		end
	else
		toast(leader, player.DisplayName .. " left your squad")
	end
	setSquad(player, nil)
	-- a squad of one is no squad
	if leader ~= player and leader.Parent and #members(leader) <= 1 then
		setSquad(leader, nil)
	end
end

-- `quiet`: an automatic invite (a friend arriving from the leader's Roblox invite), so the leader
-- gets no "invite sent" toast.
local function invite(leader: Player, target: Player, quiet: boolean?)
	if target == leader or not target.Parent then
		return
	end
	-- spam guard: a leader sends at most InvitesPerMinute invites a minute
	local now0 = os.clock()
	local log = inviteLog[leader]
	if not log or now0 - log.Since > 60 then
		log = { Count = 0, Since = now0 }
		inviteLog[leader] = log
	end
	if log.Count >= S.InvitesPerMinute then
		if not quiet then
			toast(leader, S.Text.InviteLimit)
		end
		return
	end
	local block = declined[target]
	if block and (block[leader.UserId] or 0) > os.clock() then
		if not quiet then
			toast(leader, S.Text.InviteBlocked)
		end
		return
	end
	local mine = squadOf[leader]
	if mine and mine ~= leader then
		toast(leader, "Only the squad leader can invite")
		return
	end
	if squadOf[target] then
		toast(leader, target.DisplayName .. " is already in a squad")
		return
	end
	if #members(leader) >= S.SquadMax then
		toast(leader, "Your squad is full")
		return
	end
	local pending = invites[target]
	if not pending then
		pending = {}
		invites[target] = pending
	end
	local now = os.clock()
	local last = pending[leader.UserId]
	if last and now - last < S.InviteCooldown then
		return
	end
	pending[leader.UserId] = now
	log.Count += 1
	notice:FireClient(target, "SquadInvite", leader.UserId, leader.DisplayName)
	if not quiet then
		toast(leader, "Invite sent to " .. target.DisplayName)
	end
end

local function accept(player: Player, leaderId: number)
	local pending = invites[player]
	local sent = pending and pending[leaderId]
	if not pending or not sent then
		return
	end
	pending[leaderId] = nil
	local leader = Players:GetPlayerByUserId(leaderId)
	if os.clock() - sent > S.InviteExpiry or not leader then
		toast(player, "That invite ran out")
		return
	end
	local theirs = squadOf[leader]
	if theirs and theirs ~= leader then
		toast(player, leader.DisplayName .. " joined another squad")
		return
	end
	if #members(leader) >= S.SquadMax then
		toast(player, leader.DisplayName .. "'s squad is full")
		return
	end
	leaveSquad(player)
	setSquad(leader, leader)
	setSquad(player, leader)
	toast(leader, player.DisplayName .. " joined your squad!")
	toast(player, "You joined " .. leader.DisplayName .. "'s squad")
end

----------------------------------------------------------------------------------------------------
-- Switching mode: teleport, or in place in Studio
----------------------------------------------------------------------------------------------------

-- Switches this server's own mode (Studio, or a failed teleport with one person on the server).
-- `players` get a duck (or the tutorial); everyone else goes back to the home screen.
local function switchInPlace(kind: string, difficulty: string?, players: { Player }, size: number?, search: boolean?)
	Tutorial.stop()
	Match.stop()
	setKind(kind, difficulty, size, search)
	for _, p in players do
		-- (the loading card's line: an online match is "Finding players", not "Heading back home")
		notice:FireClient(p, "Arrived", if kind == "Online" then "OnlineMatch" else kind, nil)
	end
	if kind == "Tutorial" then
		local p = players[1]
		if p then
			Tutorial.start(p)
		end
		return
	end
	Match.begin()
	for _, p in players do
		Match.join(p)
	end
end

local function teleport(players: { Player }, options: TeleportOptions): boolean
	-- save and hand back their session locks first, so the next server loads them straight away
	PlayerData.releaseForTeleport(players)
	for attempt = 1, S.TeleportRetries do
		-- someone who left meanwhile would fail the whole group's teleport
		local here = {}
		for _, p in players do
			if p.Parent then
				table.insert(here, p)
			end
		end
		if #here == 0 then
			return false
		end
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, here, options)
		end)
		if ok then
			-- watchdog: a teleport that was accepted but never took the player away (no
			-- TeleportInitFailed either) would leave Play and Home locked until they rejoined
			local stamp = os.clock()
			for _, p in here do
				teleportStamp[p] = stamp
			end
			task.delay(S.TeleportWatchdog, function()
				for _, p in here do
					-- (only this teleport's own lock: a retry has a newer stamp)
					if p.Parent and teleporting[p] and teleportStamp[p] == stamp then
						teleporting[p] = nil
						PlayerData.teleportFailed(p)
						notice:FireClient(p, "TeleportFailed", nil, nil)
						toast(p, "Couldn't travel there. Please try again.")
					end
				end
			end)
			return true
		end
		warn("[Session] teleport failed (attempt " .. attempt .. "):", err)
		task.wait(S.TeleportRetryDelay)
	end
	for _, p in players do
		PlayerData.teleportFailed(p)
	end
	return false
end

-- Sends `players` to a new reserved server running `kind` (Bots or Tutorial). Returns true once
-- they're on their way (or, in Studio, once the server has switched).
local function startPrivate(players: { Player }, kind: string, difficulty: string?, size: number?): boolean
	for _, p in players do
		if teleporting[p] then
			return false
		end
	end
	if isStudio and S.StudioInPlace then
		-- a Studio server holds one game at a time: don't end someone else's bot game or lesson
		-- (a Studio search match switched in place is someone's game too)
		if info:GetAttribute("Kind") ~= "Online" or Match.isSearch() then
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("InMatch") == true and not table.find(players, p) then
					for _, q in players do
						toast(q, "Studio runs one game at a time. Someone else is playing it.")
					end
					return false
				end
			end
		end
		switchInPlace(kind, difficulty, players, size)
		return true
	end
	-- the loading card's line: the difficulty, or for Ranked who plays whom
	local detail = if kind == "Ranked" then rankedLine(#players) else difficulty
	for _, p in players do
		teleporting[p] = true
		notice:FireClient(p, "Teleport", kind, detail)
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData({ Kind = kind, Difficulty = difficulty or S.DefaultDifficulty, Size = size })
	local ok = teleport(players, options)
	if ok then
		return true -- on their way (TeleportInitFailed clears the flag if it falls over)
	end
	-- a live public server never switches mode in place: other people share it
	for _, p in players do
		teleporting[p] = nil
		notice:FireClient(p, "TeleportFailed", nil, nil)
		toast(p, "Couldn't start the game. Please try again.")
	end
	return false
end

-- Travels to a public server (the home screen). `find`: a team size to start Play Online with there.
local function travelHome(player: Player, find: number?)
	if teleporting[player] then
		return
	end
	teleporting[player] = true
	notice:FireClient(player, "Teleport", "Online", nil)
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ Kind = "Online", TutorialDone = tutorialDone(player), Find = find })
	if not teleport({ player }, options) then
		teleporting[player] = nil
		notice:FireClient(player, "TeleportFailed", nil, nil)
		toast(player, "Couldn't get back home. Please try again.")
	end
end

-- Back to the home screen: leave the match here, or travel to a public server.
local function goHome(player: Player)
	track("matchStep", player, "Home")
	local kind = info:GetAttribute("Kind")
	if kind == "Online" and not reserved then
		Match.leave(player)
		lastLeave[player] = os.clock()
		return
	end
	if not reserved or isStudio then
		-- this server switched in place (Studio). If others still play its game, just step out;
		-- otherwise switch it back.
		local others = false
		for _, p in Players:GetPlayers() do
			if p ~= player and p:GetAttribute("InMatch") == true then
				others = true
			end
		end
		local lesson = kind == "Tutorial" and Tutorial.player() == player
		if others and not lesson then
			Match.leave(player)
			lastLeave[player] = os.clock()
		else
			switchInPlace("Online", nil, {})
		end
		return
	end
	travelHome(player, nil)
end
Session.goHome = goHome

-- After the tutorial (finished or skipped inside it): this same server becomes a Bots Easy match,
-- with a fresh 3-2-1. No trip home, so a new player's first kickoff costs one teleport in all.
local function startFirstMatch(player: Player)
	if not player.Parent then
		return
	end
	switchInPlace("Bots", Config.Tutorial.FirstMatchDifficulty, { player })
end

----------------------------------------------------------------------------------------------------
-- Play Online: matchmaking (Config.Online)
----------------------------------------------------------------------------------------------------

-- Studio: one server holds one game, so Play Online joins its online match when that is the same
-- size and still open, or switches the server in place to a new searching online match.
local function findOnlineStudio(player: Player, size: number)
	local kind = info:GetAttribute("Kind")
	local mine = Ducks.forPlayer(player) ~= nil
	-- (people other than the one asking)
	local people = Match.humanCount() - (if mine then 1 else 0)
	if kind == "Online" and Match.teamSize() == size and people > 0 and Match.joinOpen() then
		local ok = Match.join(player)
		if not ok then
			toast(player, "This match is full of people")
		end
		return
	end
	if people > 0 then
		toast(player, "Studio runs one game at a time. Someone else is playing it.")
		return
	end
	switchInPlace("Online", nil, { player }, size, true)
end

-- Play Online with `size` ducks a side: claim a seat in a listed match or start a new one, then
-- travel there (the match server waits for people, then fills with bots).
local function findOnline(player: Player, size: number)
	if teleporting[player] then
		return
	end
	if os.clock() - (lastLeave[player] or -math.huge) < S.RejoinCooldown then
		toast(player, S.Text.Busy)
		return
	end
	leaveSquad(player)
	if isStudio and S.StudioInPlace then
		findOnlineStudio(player, size)
		return
	end
	if reserved then
		-- a match server's home screen: search from a public server
		travelHome(player, size)
		return
	end
	teleporting[player] = true
	notice:FireClient(player, "Teleport", "OnlineMatch", string.format("Finding a %dV%d match", size, size))
	track("event", "OnlineSearch" .. size, player, 1)
	local code = Matchmaker.find({ player }, size)
	if not player.Parent then
		return
	end
	if code then
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = code
		options:SetTeleportData({ Kind = "Online", Size = size, TutorialDone = tutorialDone(player) })
		if teleport({ player }, options) then
			return
		end
	end
	teleporting[player] = nil
	notice:FireClient(player, "TeleportFailed", nil, nil)
	toast(player, Config.Online.Text.Failed)
end

----------------------------------------------------------------------------------------------------
-- Requests from the home screen
----------------------------------------------------------------------------------------------------

local function allowed(player: Player): boolean
	local now = os.clock()
	local r = requests[player]
	if not r or now - r.Since > S.LobbyWindow then
		r = { Count = 0, Since = now }
		requests[player] = r
	end
	r.Count += 1
	return r.Count <= S.LobbyRate
end

-- `extra`: the team size for PlayBots and StartCoop (PlayOnline sends it as `arg`)
local function onLobby(player: Player, action: unknown, arg: unknown, extra: unknown)
	if type(action) ~= "string" or not allowed(player) or player:GetAttribute("Ready") ~= true then
		return
	end
	local kind = info:GetAttribute("Kind")
	if action == "PlayOnline" then
		-- (an old client sends no size: the classic 3v3)
		findOnline(player, Match.sizeOf(arg))
	elseif action == "PlayBots" then
		if not isDifficulty(arg) then
			return
		end
		PlayerData.setFlag(player, "Difficulty", arg :: string)
		leaveSquad(player)
		startPrivate({ player }, "Bots", arg :: string, Match.sizeOf(extra))
	elseif action == "StartCoop" then
		if not isDifficulty(arg) then
			return
		end
		local leader = squadOf[player]
		if leader and leader ~= player then
			toast(player, "The squad leader starts the game")
			return
		end
		PlayerData.setFlag(player, "Difficulty", arg :: string)
		local group = members(player)
		-- the whole squad plays on Blue: the team is at least as big as the squad
		local size = math.max(Match.sizeOf(extra), math.min(#group, Config.Match.TeamSize))
		if startPrivate(group, "Bots", arg :: string, size) then
			for _, m in group do
				if m.Parent then
					setSquad(m, nil)
				end
			end
		end
	elseif action == "PlayRanked" then
		local unlock = rankedUnlockLevel()
		if levelOf(player) < unlock then
			toast(player, string.format(S.Text.RankedLocked, unlock))
			return
		end
		local leader = squadOf[player]
		if leader and leader ~= player then
			toast(player, S.Text.RankedLeader)
			return
		end
		local group = members(player)
		-- every squad member needs Ranked unlocked too
		for _, m in group do
			if m ~= player and levelOf(m) < unlock then
				toast(player, string.format(S.Text.RankedSquadLocked, m.DisplayName, unlock))
				toast(m, string.format(S.Text.RankedLocked, unlock))
				return
			end
		end
		if startPrivate(group, "Ranked", nil, Config.Match.TeamSize) then
			for _, m in group do
				if m.Parent then
					setSquad(m, nil)
				end
			end
		end
	elseif action == "PlayAgain" then
		-- results screen: stay on this server for a fresh match (Match counts the votes, P1)
		if kind == "Tutorial" or kind == "Waiting" then
			return
		end
		if player:GetAttribute("InMatch") ~= true then
			-- watching from home: the rejoin cooldown applies before anything (no leave/rejoin wipes)
			if os.clock() - (lastLeave[player] or -math.huge) < S.RejoinCooldown then
				toast(player, S.Text.Busy)
				return
			end
			Match.join(player)
			return
		end
		local vote = (Match :: any).votePlayAgain
		if vote then
			vote(player)
		end
	elseif action == "Tutorial" then
		leaveSquad(player)
		startPrivate({ player }, "Tutorial", nil)
	elseif action == "SkipTutorial" then
		if PlayerData.getFlag(player, FLAG) ~= true then
			track("event", "TutorialSkipped", player, 1)
		end
		PlayerData.setFlag(player, FLAG, true)
		player:SetAttribute("TutorialDone", true)
		-- skipped from inside the lesson: straight into the first match on this server
		if kind == "Tutorial" and Tutorial.player() == player then
			startFirstMatch(player)
		end
	elseif action == "TutorialPlay" then
		Tutorial.letsPlay(player)
	elseif action == "Home" then
		goHome(player)
	elseif action == "SquadInvite" then
		if type(arg) ~= "number" or kind ~= "Online" then
			return
		end
		local target = Players:GetPlayerByUserId(arg)
		if target then
			invite(player, target)
		end
	elseif action == "SquadAccept" then
		if type(arg) == "number" then
			accept(player, arg)
		end
	elseif action == "SquadDecline" then
		if type(arg) == "number" then
			local pending = invites[player]
			if pending and pending[arg] then
				pending[arg] = nil
				local block = declined[player] or {}
				declined[player] = block
				block[arg] = os.clock() + S.DeclineBlock
				local leader = Players:GetPlayerByUserId(arg)
				if leader then
					-- neutral wording: the leader isn't told who said no
					toast(leader, S.Text.Declined)
				end
			end
		end
	elseif action == "SquadLeave" then
		leaveSquad(player)
	end
end

----------------------------------------------------------------------------------------------------
-- Arrivals
----------------------------------------------------------------------------------------------------

type JoinData = { Kind: string?, Difficulty: string?, TutorialDone: boolean, SquadLeader: number?, Size: number?, Find: number? }

local function readJoinData(player: Player): JoinData
	local out: JoinData = { Kind = nil, Difficulty = nil, TutorialDone = false, SquadLeader = nil, Size = nil, Find = nil }
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or type(data) ~= "table" then
		return out
	end
	-- teleport data travels through the client, so only trust it for this player's own choices
	local tp = (data :: any).TeleportData
	if type(tp) == "table" then
		if tp.Kind == "Bots" or tp.Kind == "Ranked" or tp.Kind == "Tutorial" or tp.Kind == "Online" then
			out.Kind = tp.Kind
		end
		if isDifficulty(tp.Difficulty) then
			out.Difficulty = tp.Difficulty
		end
		out.TutorialDone = tp.TutorialDone == true
		if type(tp.Size) == "number" and table.find(Config.Match.Sizes, tp.Size) then
			out.Size = tp.Size
		end
		if type(tp.Find) == "number" and table.find(Config.Match.Sizes, tp.Find) then
			out.Find = tp.Find
		end
	end
	-- a Roblox invite from a squad leader carries "squad:<leader userId>"
	local launch = (data :: any).LaunchData
	if type(launch) == "string" then
		local id = string.match(launch, "^squad:(%d+)$")
		out.SquadLeader = if id then tonumber(id) else nil
	end
	return out
end

local function waitForData(player: Player)
	local start = os.clock()
	while player.Parent and not PlayerData.isLoaded(player) and os.clock() - start < S.DataWait do
		task.wait(0.2)
	end
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Ready", false)
	player:SetAttribute("InMatch", false)
	player:SetAttribute("SquadHost", 0)
	local join = readJoinData(player)

	if not kindChosen then
		kindChosen = true
		local wanted = join.Kind or "Bots"
		local size = join.Size
		-- a server listed by the matchmaker is an online match of its listed size, whatever the
		-- (client-relayed) teleport data says
		-- (only an Online trip looks it up; an unlisted "Online" server plays as a bots game, so
		-- edited teleport data can't turn a private bots trip into an online match)
		if wanted == "Online" then
			local listed = Matchmaker.listedSize()
			if listed then
				size = listed
			else
				wanted = "Bots"
			end
		end
		local kind = if wanted == "Tutorial" or wanted == "Ranked" or wanted == "Online" then wanted else "Bots"
		-- (an Online reserved server is a matchmade match: it searches for people first)
		setKind(kind, join.Difficulty, size, kind == "Online")
		if kind ~= "Tutorial" then
			Match.begin()
		end
		if kind == "Online" then
			Matchmaker.host()
		end
	end

	waitForData(player)
	-- the first arrival may still be reading the matchmaker's listing to pick this server's mode
	local waitStart = os.clock()
	while player.Parent and info:GetAttribute("Kind") == "Waiting" and os.clock() - waitStart < 10 do
		task.wait(0.1)
	end
	if not player.Parent then
		return
	end
	if info:GetAttribute("Kind") == "Waiting" then
		travelHome(player, nil) -- this server never picked its mode
		return
	end
	-- (a profile that still hasn't loaded after DataWait says nothing about the tutorial: don't send a
	-- returning player through it again; a real new player can start it from the home screen)
	local assumed = not PlayerData.isLoaded(player)
	player:SetAttribute("TutorialAssumed", assumed) -- (kept out of teleport data: see tutorialDone)
	local done = PlayerData.getFlag(player, FLAG) == true or join.TutorialDone or assumed
	if done and PlayerData.getFlag(player, FLAG) ~= true then
		PlayerData.setFlag(player, FLAG, true)
	end
	if isStudio and S.StudioAlwaysTutorial then
		done = false
	end
	player:SetAttribute("TutorialDone", done)
	player:SetAttribute("Difficulty", savedDifficulty(player))
	refreshNewbie(player) -- (a new player gets Easy preselected)
	player:SetAttribute("Ready", true)

	local kind = info:GetAttribute("Kind")
	if not reserved and kind ~= "Online" then
		return -- Studio, switched in place: the home screen lets them join or wait
	elseif kind == "Ranked" and PlayerData.isLoaded(player) and levelOf(player) < rankedUnlockLevel() then
		-- teleport data comes through the client: check the unlock again here
		toast(player, string.format(S.Text.RankedLocked, rankedUnlockLevel()))
		goHome(player)
	elseif kind == "Online" and reserved then
		if not Match.join(player) then
			-- the match filled up on the way here: look for another one from a public server
			toast(player, "That match just filled up. Finding another one...")
			travelHome(player, Match.teamSize())
		end
	elseif kind == "Bots" or kind == "Ranked" then
		local ok = Match.join(player)
		if not ok then
			goHome(player)
		end
	elseif kind == "Tutorial" then
		if not Tutorial.isActive() then
			Tutorial.start(player)
		else
			goHome(player)
		end
	elseif join.Find then
		-- sent home from a match server's Play Online: carry on searching from here
		findOnline(player, join.Find)
	elseif join.SquadLeader then
		-- came from a friend's Roblox invite: offer their squad
		-- launch data comes from the client, so only offer the squad if they really are friends
		local leader = Players:GetPlayerByUserId(join.SquadLeader)
		if leader then
			local ok, friends = pcall(function()
				return leader:IsFriendsWith(player.UserId)
			end)
			if ok and friends then
				invite(leader, player, true)
			end
		end
	end
end

local function onPlayerRemoving(player: Player)
	leaveSquad(player)
	squadOf[player] = nil
	invites[player] = nil
	declined[player] = nil
	lastLeave[player] = nil
	inviteLog[player] = nil
	requests[player] = nil
	teleporting[player] = nil
	teleportStamp[player] = nil
	Tutorial.playerLeft(player)
end

function Session.start()
	info = Instance.new("Configuration")
	info.Name = "Session"
	info:SetAttribute("Studio", isStudio)
	info:SetAttribute("Reserved", reserved)
	info.Parent = ReplicatedStorage
	notice = Net.get(Net.ToClient.Notice)

	if not reserved then
		setKind("Online", nil, Config.Match.TeamSize, false)
		Match.begin()
	else
		info:SetAttribute("Kind", "Waiting")
	end

	-- the tutorial counts as done the moment its goal scores
	Tutorial.OnFinished = function(player: Player)
		PlayerData.setFlag(player, FLAG, true)
		PlayerData.setFlag(player, FINISHED_FLAG, true)
		-- hat + Pond Pal + one save (before TutorialDone, so Progression's watcher finds nothing new)
		if not tutorialRewards(player) then
			task.spawn(PlayerData.saveNow, player)
		end
		player:SetAttribute("TutorialDone", true)
	end
	Tutorial.OnPlay = startFirstMatch
	Tutorial.OnProgress = function(player: Player, step: string)
		track("onboarding", player, step)
	end
	Tutorial.init()
	-- a profile that loads after we stopped waiting (a slow session-lock takeover) still counts
	PlayerData.Loaded.Event:Connect(function(player: Player)
		if not player.Parent then
			return
		end
		if PlayerData.getFlag(player, FLAG) == true then
			player:SetAttribute("TutorialDone", true)
		end
		refreshNewbie(player)
	end)
	local matchState = ReplicatedStorage:WaitForChild("Match") :: Configuration
	matchState:GetAttributeChangedSignal("State"):Connect(function()
		if matchState:GetAttribute("State") == "Results" and info:GetAttribute("Kind") ~= "Tutorial" then
			task.delay(0.5, onResults) -- after Shop has counted the match
		end
	end)
	task.spawn(function()
		while true do
			task.wait(S.NewbieCheck)
			easeOnlineBots()
		end
	end)

	Net.get(Net.ToServer.Lobby).OnServerEvent:Connect(onLobby)
	TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
		warn("[Session] teleport init failed:", player.Name, result, message)
		teleporting[player] = nil
		PlayerData.teleportFailed(player)
		if player.Parent then
			notice:FireClient(player, "TeleportFailed", nil, nil)
			toast(player, "Couldn't travel there. Please try again.")
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return Session
