--!strict
-- Squads and the friends bonus, on this server only. No player-written text anywhere: squad codes are made here.
--
-- FOR GAMEPLAY CODE:
--   Social.squadOf(player): number          squad number, 0 = none: the slot's Squad attribute
--   Social.onChange(fn(player))             that player's squad changed
--   Social.groups(players): { { Player } }  everyone given, exactly once, in groups that belong on one team: squads first, then
--                                           Roblox friends, at most Config.Match.TeamSize each. Biggest first. Seat a group at a time
--   Social.friendsBonus(player): boolean    a Roblox friend is on this server (Profile.finishMatch already uses it)
--
-- Actions: SquadCreate -> {code} · SquadJoin {code} -> {code} · SquadLeave
-- The profile view gets `squad = { code, members = {names} }?` and `friends = { names of friends here who are not in it }`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Shop)
local Match = require(ReplicatedStorage.Shared.Config.Match)

type Squad = { number: number, code: string, members: { Player } }

local Social = {}
local ctx: { [string]: any } = {}
local byCode: { [string]: Squad } = {}
local squads: { [Player]: Squad } = {}
local friends: { [Player]: { [Player]: boolean } } = {} -- both ways, players on this server only
local hooks: { (Player) -> () } = {}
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

local function join(player: Player, _: any, args: { [string]: any }): (any, string?)
	local text = args.code
	if type(text) ~= "string" or #text > 20 then
		return nil, "No squad with that code here"
	end
	local squad = byCode[string.upper((string.gsub(text, "%s", "")))]
	if not squad then
		return nil, "No squad with that code here"
	end
	if squads[player] == squad then
		return { code = squad.code }
	end
	if #squad.members >= Config.Squad.size then
		return nil, "That squad is full"
	end
	leave(player)
	table.insert(squad.members, player)
	squads[player] = squad
	announce(player)
	for _, other in squad.members do
		ctx.Profile.changed(other)
	end
	ctx.Analytics.event(player, "SquadJoined", #squad.members)
	return { code = squad.code }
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
	ctx.Profile.action("SquadLeave", function(player: Player)
		leave(player)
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
