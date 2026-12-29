--!strict
-- Who sits where. 12 seats, odd = Red, even = Blue, each held by a person or a bot. The only place that maps player <-> slot.
--   Slots.list[n], Slots.get(n), Slots.of(player), Slots.player(n), Slots.set(slot, attribute, value), Slots.add(slot, attribute, n)
--   Slots.join(player), Slots.leave(player, notice?), Slots.refreshLook(player) (called by itself when equipment changes)
--   Slots.limiter(rate, burst) -> allowed(player): a rate limit for one remote
--   Slots.newcomer(n): a person below pilot level Newcomer.level. Slots.first(): the only person here is about to fly their very first match
--   Slots.mates(a, b): two people who are friends or in one squad.  Slots.mercy(n): a person having a bad time, see Config.Match.Mercy
--   Slots.squad(players): everybody out, then these into the squad's seats 1, 3, 5 (missions)
--   Slots.admit(): who waits gets the free seats
--   slot.tally, slot.losses: counts that no attribute shows
-- Calls out: Profile.flyingPlane(player), Profile.mastery(player, planeId), Match.recount(), Moments.forget(slot), Kits.equipped(player), Kits.onChange(fn), Shop.isVip(player), Profile.get(player).stats, Profile.level(player),
--   Social.squadOf(player), Social.groups(players), Social.onChange(fn), Match.seated(slot), Bases.share(team), Bases.forget(slot),
--   Planes.occupantChanged(slot), Weapons.forget(slot), Bots.reset(slot)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Config = require(Shared.Config.Match)
local FlightConfig = require(Shared.Config.Flight)
local GoalsConfig = require(Shared.Config.Goals)
local Kits = require(Shared.Config.Kits)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local Ops = require(Shared.Config.Ops)

export type Tally = { damage: number, parts: number, dodges: number, guards: number, streak: number, base: number }
export type Slot = {
	n: number,
	team: number,
	folder: Folder,
	player: Player?,
	tier: Config.BotTier,
	attrs: { [string]: any }, -- what the folder's attributes hold, for cheap reads
	streak: number, -- shoot-downs since the last time down
	busy: boolean, -- in the hangar: their client says so (`Busy`)
	losses: number, -- times down since they last shot a plane down or popped a toy
	learning: boolean, -- a person whose pilot level is still below Newcomer.level
	tally: Tally, -- this match
	pilot: number, -- goes up whenever someone else takes the seat
}

local Slots = {}
Slots.list = {} :: { Slot }

local ctx: { [string]: any } = {}
local bySeat: { [Player]: Slot } = {}
local waiting: { Player } = {}
local inHangar: { [Player]: boolean } = {} -- in the hangar; survives a change of seat
local random = Random.new()
local botNames: { string } = {}
local botPlane = { 0, 3 } -- per team, so each side flies every kind

local EXPLORER = GoalsConfig.Secrets.look
local LOOKS = { "Paint", "Decal", "Trail", "Burst", "Propeller" } -- robots pick theirs from these
local PLAIN = { "Hat", "Missile" } -- and have the usual one of these
local STATS = { "Kills", "Deaths", "Assists", "Toys", "Smashed", "BaseDamage", "Jobs", "Score" }

local function noTally(): Tally
	return { damage = 0, parts = 0, dodges = 0, guards = 0, streak = 0, base = 0 }
end

function Slots.other(team: number): number
	return 3 - team
end

function Slots.set(s: Slot, key: string, value: any)
	if s.attrs[key] ~= value then
		s.attrs[key] = value
		s.folder:SetAttribute(key, value)
	end
end

function Slots.add(s: Slot, key: string, amount: number)
	Slots.set(s, key, (s.attrs[key] or 0) + amount)
end

function Slots.get(n: number): Slot?
	return Slots.list[n]
end

function Slots.of(player: Player): number?
	local s = bySeat[player]
	return if s then s.n else nil
end

function Slots.player(n: number): Player?
	local s = Slots.list[n]
	return if s then s.player else nil
end

function Slots.isBot(n: number): boolean
	return Slots.list[n].player == nil
end

function Slots.humans(): number
	local count = 0
	for _, s in Slots.list do
		count += if s.player then 1 else 0
	end
	return count
end

function Slots.clearStats(s: Slot)
	for _, key in STATS do
		Slots.set(s, key, 0)
	end
	s.streak = 0
	s.losses = 0
	s.tally = noTally()
end

-- Friends on Roblox or in one squad
function Slots.mates(a: number, b: number): boolean
	local x, y = Slots.list[a].player, Slots.list[b].player
	return x ~= nil and y ~= nil and x ~= y and #ctx.Social.groups({ x, y }) == 1
end

function Slots.mercy(n: number): boolean
	local s = Slots.list[n]
	return s.player ~= nil and s.losses >= Config.Mercy.downs
end

function Slots.newcomer(n: number): boolean
	return Slots.list[n].learning
end

-- One token bucket per player; forgets players who left
function Slots.limiter(rate: number, burst: number): (Player) -> boolean
	local buckets: { [Player]: { left: number, at: number } } = setmetatable({}, { __mode = "k" }) :: any
	return function(player: Player): boolean
		local now = os.clock()
		local b = buckets[player]
		if not b then
			b = { left = burst, at = now }
			buckets[player] = b
		end
		b.left = math.min(burst, b.left + (now - b.at) * rate)
		b.at = now
		if b.left < 1 then
			return false
		end
		b.left -= 1
		return true
	end
end

-- Bots ------------------------------------------------------------------------------------------------------------------

local function freeName(): string
	local used = {}
	for _, s in Slots.list do
		used[s.attrs.Name or ""] = true
	end
	for _ = 1, #Config.BotNames do
		if #botNames == 0 then
			botNames = table.clone(Config.BotNames)
			random:Shuffle(botNames)
		end
		local name = table.remove(botNames) :: string
		if not used[name] then
			return name
		end
	end
	return "Robot"
end

local function botLook(s: Slot)
	for _, kind in LOOKS do
		local choices = {}
		for _, c in Kits.Cosmetics do
			if c.slot == kind and c.level <= 12 then -- the rare ones stay special
				table.insert(choices, c.id)
			end
		end
		Slots.set(s, kind, if random:NextNumber() < 0.45 or #choices == 0 then (Kits.Defaults :: any)[kind] else choices[random:NextInteger(1, #choices)])
	end
end

local function makeBot(s: Slot)
	s.player = nil
	s.busy = false
	s.learning = false
	s.pilot += 1
	Slots.set(s, "Name", freeName())
	Slots.set(s, "UserId", 0)
	Slots.set(s, "Squad", 0)
	Slots.set(s, "Vip", false)
	Slots.set(s, "Mastery", 0)
	Slots.set(s, "Explorer", false)
	for _, kind in PLAIN do
		Slots.set(s, kind, (Kits.Defaults :: any)[kind])
	end
end

local function botPlaneFor(s: Slot)
	botPlane[s.team] = botPlane[s.team] % #Config.BotPlanes + 1
	Slots.set(s, "PlaneId", Config.BotPlanes[botPlane[s.team]])
	botLook(s)
end

-- Bot skill follows the people playing; called at the start of every match and when seats change
function Slots.retier()
	if ctx.Match.mode ~= "Battle" then
		ctx.Ops.crew()
		return
	end
	local sum, humans, first = 0, 0, nil :: Slot?
	for _, s in Slots.list do
		if s.player then
			sum += ctx.Profile.level(s.player)
			humans += 1
			first = s
		end
	end
	local level = if humans > 0 then sum / humans else 1
	local mix = Config.BotTeams[#Config.BotTeams].mix
	for _, row in Config.BotTeams do
		if level <= row.maxLevel then
			mix = row.mix
			break
		end
	end
	local data = if humans == 1 and first and first.player then ctx.Profile.get(first.player) else nil
	local beginner = data ~= nil and ((data.stats and data.stats.match) or 0) < 1
	local count = { 0, 0 }
	for _, s in Slots.list do
		if not s.player then
			count[s.team] += 1
			local id = mix[(count[s.team] - 1) % #mix + 1]
			if beginner and first and s.team ~= first.team then
				id = Config.BotFirstMatch
			end
			s.tier = Config.BotTiers[id]
		end
	end
end

-- People ----------------------------------------------------------------------------------------------------------------

-- Paint and stickers change at once; another plane only with a launch, so nobody's plane swaps in mid-air
function Slots.refreshLook(player: Player, plane: boolean?)
	local s = bySeat[player]
	if not s then
		return
	end
	s.learning = ctx.Profile.level(player) < Missions.Newcomer.level
	local equipped = ctx.Kits.equipped(player)
	if plane then
		local id = ctx.Profile.flyingPlane(player) -- a loaner or test flight comes before their own
		Slots.set(s, "PlaneId", if FlightConfig.Planes[id] then id else FlightConfig.DefaultPlane)
		Slots.set(s, "Mastery", ctx.Profile.mastery(player, s.attrs.PlaneId))
	end
	for _, kind in LOOKS do
		Slots.set(s, kind, equipped[kind] or (Kits.Defaults :: any)[kind])
	end
	for _, kind in PLAIN do
		Slots.set(s, kind, equipped[kind] or (Kits.Defaults :: any)[kind])
	end
	Slots.set(s, "Explorer", s.attrs.Decal == EXPLORER)
	Slots.set(s, "Vip", ctx.Shop.isVip(player) == true)
end

-- The only person here, about to fly their very first match
function Slots.first(): boolean
	if Slots.humans() ~= 1 then
		return false
	end
	for player in bySeat do
		local data = ctx.Profile.get(player)
		return data ~= nil and ctx.Profile.status(player) ~= "loading" and ((data.stats and data.stats.match) or 0) < 1
	end
	return false
end

local function squadOf(player: Player): number
	return ctx.Social.squadOf(player) or 0
end

local function humansOn(team: number): number
	local count = 0
	for _, s in Slots.list do
		if s.player and s.team == team then
			count += 1
		end
	end
	return count
end

local function botSeat(team: number): Slot?
	local best: Slot? = nil
	for _, s in Slots.list do -- prefer a seat that is waiting to launch: nobody sees a plane vanish
		if s.team == team and not s.player and (not best or (best.attrs.Alive and not s.attrs.Alive)) then
			best = s
		end
	end
	return best
end

local function pickSeat(player: Player): Slot?
	if ctx.Match.mode ~= "Battle" then
		for i = 1, Ops.Wingmen.squad do
			local s = Slots.list[2 * i - 1]
			if not s.player then
				return s
			end
		end
		return nil
	end
	local red, blue = humansOn(1), humansOn(2)
	local team = if red < blue then 1 elseif blue < red then 2 else nil
	if not team then -- even: help the side that is losing
		team = if ctx.Bases.share(1) <= ctx.Bases.share(2) then 1 else 2
	end
	if Config.Seating.partySameTeam then -- squad or friends already flying: join them if they have room
		local everyone = { player }
		for other in bySeat do
			table.insert(everyone, other)
		end
		for _, group in ctx.Social.groups(everyone) do
			if table.find(group, player) then
				for _, other in group do
					local s = bySeat[other]
					if s then
						team = s.team
						break
					end
				end
			end
		end
	end
	local t = team :: number
	return botSeat(t) or botSeat(Slots.other(t))
end

local function sit(s: Slot, player: Player)
	bySeat[player] = s
	s.player = player
	s.busy = inHangar[player] == true
	s.pilot += 1
	Slots.set(s, "Name", player.DisplayName)
	Slots.set(s, "UserId", player.UserId)
	Slots.set(s, "Squad", squadOf(player))
	Slots.clearStats(s)
	Slots.refreshLook(player, true)
	ctx.Weapons.forget(s.n)
	ctx.Moments.forget(s.n)
	ctx.Bases.forget(s.n)
	ctx.Jobs.forget(s.n)
	ctx.Planes.occupantChanged(s.n)
end

function Slots.squad(players: { Player })
	for player, s in bySeat do
		makeBot(s)
		bySeat[player] = nil
	end
	for _, player in players do
		local i = table.find(waiting, player)
		if i then
			table.remove(waiting, i)
		end
	end
	for _, s in Slots.list do
		Slots.clearStats(s)
		ctx.Bots.reset(s.n)
	end
	for i, player in players do
		sit(Slots.list[2 * i - 1], player)
	end
end

function Slots.join(player: Player)
	if ctx.Match.mode == "Hangar" then
		return
	end
	if bySeat[player] or player.Parent == nil then
		return
	end
	local s = pickSeat(player)
	if not s then
		if not table.find(waiting, player) then
			table.insert(waiting, player)
			Broadcast.to(player, "Notice", { text = "All seats are taken. You are next!" })
		end
		return
	end
	local i = table.find(waiting, player)
	if i then
		table.remove(waiting, i)
	end
	sit(s, player)
	Slots.retier()
	ctx.Match.seated(s.n)
	ctx.Match.recount()
end

function Slots.admit()
	for _, player in table.clone(waiting) do
		Slots.join(player)
	end
end

function Slots.leave(player: Player, notice: string?)
	local i = table.find(waiting, player)
	if i then
		table.remove(waiting, i)
	end
	ctx.Ops.left(player)
	local s = bySeat[player]
	if not s then
		return
	end
	bySeat[player] = nil
	inHangar[player] = nil
	makeBot(s) -- keeps the plane, the score and the fight it is in
	s.losses = 0
	ctx.Weapons.forget(s.n)
	ctx.Moments.forget(s.n)
	ctx.Bases.forget(s.n)
	ctx.Jobs.forget(s.n)
	ctx.Planes.occupantChanged(s.n)
	ctx.Bots.reset(s.n)
	ctx.Planes.waitOnShelf(s.n)
	Slots.retier()
	ctx.Match.recount()
	ctx.Match.hangarWait()
	if notice and player.Parent then
		Broadcast.to(player, "Notice", { text = notice })
	end
	local nextUp = table.remove(waiting, 1)
	if nextUp then
		Slots.join(nextUp)
	end
end

-- Teams between matches: squads together, humans even, as few people moved as possible --------------------------------------

export type Group = { size: number, level: number, red: number, members: { any } }

-- Pure, so it can be tested: returns the team of each group. `red` = members on Red now.
function Slots.split(groups: { Group }, size: number): { number }
	local order: { number } = {}
	for i in groups do
		table.insert(order, i)
	end
	table.sort(order, function(a, b)
		if groups[a].size ~= groups[b].size then
			return groups[a].size > groups[b].size
		elseif groups[a].level ~= groups[b].level then
			return groups[a].level > groups[b].level
		end
		return a < b
	end)
	local count, level, result = { 0, 0 }, { 0, 0 }, {}
	for _, i in order do
		local g = groups[i]
		local team
		if count[1] ~= count[2] then
			team = if count[1] < count[2] then 1 else 2
		elseif math.abs(level[1] - level[2]) > 4 then
			team = if level[1] < level[2] then 1 else 2
		else
			team = if g.red * 2 >= g.size then 1 else 2
		end
		if count[team] + g.size > size then
			team = 3 - team
		end
		result[i] = team
		count[team] += g.size
		level[team] += g.level
	end
	return result
end

function Slots.rebalance()
	local people: { Player } = {}
	for _, s in Slots.list do
		if s.player then
			table.insert(people, s.player)
		end
	end
	local groups: { Group } = {}
	for _, members in if Config.Seating.partySameTeam then ctx.Social.groups(people) else {} do
		local g: Group = { size = #members, level = 0, red = 0, members = members }
		for _, player in members do
			g.level += ctx.Profile.level(player)
			g.red += if bySeat[player].team == 1 then 1 else 0
		end
		table.insert(groups, g)
	end
	local teams = Slots.split(groups, Config.TeamSize)
	local moving: { { player: Player, team: number } } = {}
	for i, g in groups do
		for _, player in g.members do
			local s = bySeat[player]
			if s.team ~= teams[i] then
				bySeat[player] = nil
				makeBot(s)
				table.insert(moving, { player = player, team = teams[i] })
			end
		end
	end
	for _, m in moving do
		local s = botSeat(m.team) or botSeat(3 - m.team)
		if s then
			sit(s, m.player)
		end
	end
	for player, s in bySeat do
		Slots.set(s, "Squad", squadOf(player))
	end
	for _, s in Slots.list do
		if not s.player then
			botPlaneFor(s)
			ctx.Bots.reset(s.n)
		end
	end
	Slots.retier()
end

function Slots.init(context: { [string]: any })
	ctx = context
	local root = Instance.new("Folder")
	root.Name = "Slots"
	for n = 1, Config.Seats do
		local folder = Instance.new("Folder")
		folder.Name = tostring(n)
		local s: Slot = {
			n = n,
			team = (n + 1) % 2 + 1,
			folder = folder,
			player = nil,
			tier = Config.BotTiers.rookie,
			attrs = {},
			streak = 0,
			busy = false,
			losses = 0,
			learning = false,
			tally = noTally(),
			pilot = 0,
		}
		Slots.list[n] = s
		Slots.set(s, "Team", s.team)
		makeBot(s)
		botPlaneFor(s)
		Slots.clearStats(s)
		for key, value in { Alive = false, Health = 0, MaxHealth = 100, Special = "", SpecialAmmo = 0, Protected = false, Parked = false, RespawnAt = 0 } :: { [string]: any } do
			Slots.set(s, key, value)
		end
		folder.Parent = root
	end
	root.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

function Slots.start(_: any)
	local allowed = Slots.limiter(1, 3)
	Net.event("Play").OnServerEvent:Connect(function(player: Player)
		if allowed(player) then
			Broadcast.ready(player) -- nobody presses Play before their screen works
			ctx.Match.play(player)
		end
	end)
	local allowedBusy = Slots.limiter(2, 6)
	Net.event("Busy").OnServerEvent:Connect(function(player: Player, busy: any)
		local s = bySeat[player]
		if s and type(busy) == "boolean" and s.busy ~= busy and allowedBusy(player) then
			s.busy = busy
			inHangar[player] = if busy then true else nil
			ctx.Planes.waitOnShelf(s.n)
			ctx.Match.hangarWait()
		end
	end)
	Net.event("Leave").OnServerEvent:Connect(function(player: Player)
		if allowed(player) then
			Slots.leave(player)
		end
	end)
	ctx.Kits.onChange(function(player: Player)
		Slots.refreshLook(player)
	end)
	ctx.Social.onChange(function(player: Player)
		local s = bySeat[player]
		if s then
			Slots.set(s, "Squad", squadOf(player))
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		Slots.leave(player)
	end)
end

return Slots
