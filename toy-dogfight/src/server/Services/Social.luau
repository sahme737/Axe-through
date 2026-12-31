--!strict
-- Squads and the friends bonus, on this server only. No player-written text anywhere: squad codes are made here.
--
-- FOR GAMEPLAY CODE:
--   Social.squadOf(player): number          squad number, 0 = none: the slot's Squad attribute
--   Social.onChange(fn(player))             that player's squad changed
--   Social.groups(players): { { Player } }  everyone given, exactly once, in groups that belong on one team: squads first, then
--                                           Roblox friends, at most Config.Match.TeamSize each. Biggest first. Seat a group at a time
--   Social.friendsBonus(player): boolean    a Roblox friend is on this server (Profile.finishMatch already uses it)
--   Social.friendFlying(player): boolean    one is in a seat right now (the "win with a friend" medal)
--
-- Action TeamUp -> {count, code}: every Roblox friend here who is in no squad joins yours, up to the size limit. `count` = how many
--   joined now. Fails when that would leave you alone. Someone who walked out of a squad with you is left alone for a while.
-- Action InviteData -> {data, code}: put `data` in ExperienceInviteOptions.LaunchData. Makes a squad first if there is none. A friend
--   who joins this server through that invite lands in the squad. Old, full or unknown ones are ignored without a word.
-- Actions: SquadCreate -> {code} · SquadJoin {code} -> {code} · SquadLeave
-- The profile view gets `squad = { code, members = {names} }?` and `friends = { names of friends here who are not in it }`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Broadcast = require(script.Parent.Parent.Broadcast)
local Config = require(ReplicatedStorage.Shared.Config.Shop)
local Match = require(ReplicatedStorage.Shared.Config.Match)

type Squad = { number: number, code: string, members: { Player } }

local Social = {}
local ctx: { [string]: any } = {}
local byCode: { [string]: Squad } = {}
local squads: { [Player]: Squad } = {}
local friends: { [Player]: { [Player]: boolean } } = {} -- both ways, players on this server only
local hooks: { (Player) -> () } = {}
local walked: { [number]: { [number]: number } } = {} -- who left (UserId) -> squad mate (UserId) -> when; outlives a rejoin
local count = 0
local random = Random.new()

local function announce(player: Player)
	ctx.Profile.changed(player)
	for _, fn in hooks do
		local ok, err = pcall(fn, player)
		if not ok then
			warn("Social: " .. tostring(err))
		end
	end
end

function Social.onChange(fn: (Player) -> ())
	table.insert(hooks, fn)
end

function Social.squadOf(player: Player): number
	local squad = squads[player]
	return if squad then squad.number else 0
end

function Social.friendsBonus(player: Player): boolean
	return friends[player] ~= nil and next(friends[player]) ~= nil
end

-- A friend who is in a plane's seat too, not one who only watches
function Social.friendFlying(player: Player): boolean
	for friend in friends[player] or {} do
		if ctx.Slots.of(friend) then
			return true
		end
	end
	return false
end

local function leave(player: Player)
	local squad = squads[player]
	if not squad then
		return
	end
	squads[player] = nil
	local i = table.find(squad.members, player)
	if i then
		table.remove(squad.members, i)
	end
	if #squad.members == 0 then
		byCode[squad.code] = nil
	end
	announce(player)
	for _, other in squad.members do
		ctx.Profile.changed(other)
	end
end

-- Leaving on purpose, as opposed to a lost connection
local function walkOut(player: Player)
	local squad = squads[player]
	if not squad then
		return
	end
	local now = os.clock()
	local mine: { [number]: number } = {}
	for id, at in walked[player.UserId] or {} do
		if now - at < Config.Squad.leaveAlone then
			mine[id] = at
		end
	end
	for _, other in squad.members do
		if other ~= player then
			mine[other.UserId] = now
		end
	end
	walked[player.UserId] = if next(mine) then mine else nil
	leave(player)
end

local function newCode(): string
	local letters = Config.Squad.codeLetters
	while true do
		local out = {}
		for i = 1, Config.Squad.codeLength do
			local n = random:NextInteger(1, #letters)
			out[i] = string.sub(letters, n, n)
		end
		local code = table.concat(out)
		if not byCode[code] then
			return code
		end
	end
end

local function create(player: Player): (any, string?)
	local squad = squads[player]
	if not squad then
		count += 1
		squad = { number = count, code = newCode(), members = { player } }
		byCode[squad.code] = squad
		squads[player] = squad
		announce(player)
	end
	return { code = squad.code }
end

local function enter(player: Player, squad: Squad, how: string): string?
	if squads[player] == squad then
		return nil
	elseif #squad.members >= Config.Squad.size then
		return "That squad is full"
	end
	walkOut(player)
	table.insert(squad.members, player)
	squads[player] = squad
	announce(player)
	for _, other in squad.members do
		ctx.Profile.changed(other)
	end
	ctx.Analytics.event(player, "SquadJoined", #squad.members, how)
	return nil
end

local function invite(player: Player): (any, string?)
	create(player)
	local code = squads[player].code
	return { data = `squad:{code}:{os.time()}`, code = code }
end

-- Launch data is written by the inviter's device, so it is worth exactly as much as a typed code
local function invited(player: Player)
	for _ = 1, 10 do -- Roblox may take a few seconds to hand it over
		local ok, info = pcall(function()
			return player:GetJoinData()
		end)
		local text: any = if ok and type(info) == "table" then info.LaunchData else nil
		if type(text) == "string" and text ~= "" then
			local code, at = string.match(string.sub(text, 1, 200), "^squad:(%u+):(%d+)$")
			local age = os.time() - (tonumber(at) or 0)
			local squad = if code then byCode[code] else nil
			if squad and age <= Config.Squad.inviteLife and age >= -300 and not squads[player] then
				local host = squad.members[1]
				if not enter(player, squad, "How - Invite") then
					Broadcast.to(player, "Notice", { text = `You are in {host.DisplayName}'s squad` })
				end
			end
			return
		end
		task.wait(1)
		if not friends[player] then
			return -- gone
		end
	end
end

local function join(player: Player, _: any, args: { [string]: any }): (any, string?)
	local text = args.code
	if type(text) ~= "string" or #text > 20 then
		return nil, "No squad with that code here"
	end
	local squad = byCode[string.upper((string.gsub(text, "%s", "")))]
	if not squad then
		return nil, "No squad with that code here"
	end
	local problem = enter(player, squad, "How - Code")
	if problem then
		return nil, problem
	end
	return { code = squad.code }
end

local function teamUp(player: Player): (any, string?)
	local own = squads[player]
	local room = Config.Squad.size - (if own then #own.members else 1)
	local coming: { Player } = {}
	for other in friends[player] or {} do
		local left = walked[other.UserId]
		local at = if left then left[player.UserId] else nil
		if #coming < room and not squads[other] and not (at and os.clock() - at < Config.Squad.leaveAlone) then
			table.insert(coming, other)
		end
	end
	if #coming == 0 and (not own or #own.members < 2) then
		return nil, "No friends here to team up with"
	end
	create(player)
	local squad = squads[player]
	for _, other in coming do
		table.insert(squad.members, other)
		squads[other] = squad
	end
	for _, other in coming do
		announce(other)
		Broadcast.to(other, "Notice", { text = player.DisplayName .. " teamed up with you" })
	end
	for _, member in squad.members do
		ctx.Profile.changed(member)
	end
	if #coming > 0 then
		ctx.Analytics.event(player, "SquadJoined", #squad.members, "How - Team up")
	end
	return { count = #coming, code = squad.code }
end

function Social.groups(players: { Player }): { { Player } }
	local here: { [Player]: { Player } } = {}
	for _, player in players do
		here[player] = { player }
	end
	local function merge(a: Player, b: Player)
		local x, y = here[a], here[b]
		if x and y and x ~= y and #x + #y <= Match.TeamSize then
			for _, player in y do
				table.insert(x, player)
				here[player] = x
			end
		end
	end
	for _, player in players do
		local squad = squads[player]
		if squad then
			for _, other in squad.members do
				merge(player, other)
			end
		end
	end
	for _, player in players do
		for other in friends[player] or {} do
			merge(player, other)
		end
	end
	local out: { { Player } }, seen: { [any]: boolean } = {}, {}
	for _, player in players do
		local group = here[player]
		if not seen[group] then
			seen[group] = true
			table.insert(out, group)
		end
	end
	table.sort(out, function(a: { Player }, b: { Player })
		return #a > #b
	end)
	return out
end

local function added(player: Player)
	if friends[player] then
		return
	end
	friends[player] = {}
	task.spawn(invited, player)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				for try = 1, 3 do
					local ok, yes = pcall(function()
						return player:IsFriendsWithAsync(other.UserId)
					end)
					if ok then
						-- Either may have left while Roblox was answering
						if yes and friends[player] and friends[other] then
							friends[player][other] = true
							friends[other][player] = true
							ctx.Profile.changed(player)
							ctx.Profile.changed(other)
						end
						return
					end
					task.wait(5 * try)
				end
			end)
		end
	end
end

local function removed(player: Player)
	leave(player)
	for other in friends[player] or {} do
		if friends[other] then
			friends[other][player] = nil
			ctx.Profile.changed(other)
		end
	end
	friends[player] = nil
end

function Social.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onView(function(player: Player, _: any, view: any)
		local squad = squads[player]
		if squad then
			local names = {}
			for _, member in squad.members do
				table.insert(names, member.DisplayName)
			end
			view.squad = { code = squad.code, members = names }
		end
		view.friends = {}
		for other in friends[player] or {} do
			if not squad or squads[other] ~= squad then
				table.insert(view.friends, other.DisplayName)
			end
		end
	end)
	ctx.Profile.action("SquadCreate", create, { rate = 0.5, burst = 3, any = true })
	ctx.Profile.action("SquadJoin", join, { rate = 0.5, burst = 4, any = true })
	ctx.Profile.action("InviteData", invite, { rate = 0.5, burst = 3, any = true })
	ctx.Profile.action("TeamUp", teamUp, { rate = 0.2, burst = 2, any = true })
	ctx.Profile.action("SquadLeave", function(player: Player)
		walkOut(player)
		return {}
	end, { rate = 1, burst = 4, any = true })
end

function Social.start(_: any)
	Players.PlayerAdded:Connect(added)
	Players.PlayerRemoving:Connect(removed)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
end

return Social
