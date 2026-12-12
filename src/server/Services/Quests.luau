--!strict
-- Quick quests (docs/PLAN_FUN.md): every player always has Config.Quests.Slots small
-- goals. Other services report what happened (Quests.progress / Quests.reach); a
-- finished quest is paid at once and replaced. Everything is decided here on the
-- server; clients only read the "Quests" attribute and get a remote for the banner.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local Rewards = require(script.Parent.Rewards)
local Analytics = require(script.Parent.Analytics)

local Quests = {}

local Q = Config.Quests
local rng = Random.new()

-- players whose "Quests" attribute is out of date; sent once per frame (Quests.start),
-- because one chop tick can move several quests
local stale: { [Player]: boolean } = {}

-- "Kind:Goal:Progress:Zone;..." for the HUD.
local function publishNow(player: Player, p: PlayerData.Profile)
	local parts = table.create(#p.Quests)
	for i, q in p.Quests do
		parts[i] = string.format("%s:%d:%d:%d", q.Kind, q.Goal, q.Progress, q.Zone)
	end
	player:SetAttribute("Quests", table.concat(parts, ";"))
end

local function publish(player: Player, _p: PlayerData.Profile)
	stale[player] = true
end

-- A new quest of a kind the player doesn't have now (and not `avoid`, the one just done).
local function pick(s: PlayerData.Session, avoid: string?): PlayerData.Quest?
	local p = s.Profile
	local options: { Config.QuestDef } = {}
	for _, def in Q.Kinds do
		-- Auto-Collect owners never walk Wins home, so they aren't asked to
		if def.MinZone <= p.BestZone and def.Kind ~= avoid and not (def.Kind == "Bank" and s.AutoCollect) then
			local active = false
			for _, q in p.Quests do
				if q.Kind == def.Kind then
					active = true
					break
				end
			end
			if not active then
				table.insert(options, def)
			end
		end
	end
	if #options == 0 then
		return nil
	end
	local def = options[rng:NextInteger(1, #options)]
	return { Kind = def.Kind, Goal = Formulas.questGoal(def, Formulas.questTier(p.QuestsDone)), Progress = 0, Zone = math.clamp(p.BestZone, 1, Config.Zones.Count) }
end

local function fill(player: Player, s: PlayerData.Session, avoid: string?)
	local p = s.Profile
	local changed = false
	while #p.Quests < Q.Slots do
		local q = pick(s, avoid)
		if not q then
			break
		end
		table.insert(p.Quests, q)
		changed = true
	end
	if changed then
		PlayerData.markDirty(player)
	end
	publish(player, p)
end

local function complete(player: Player, s: PlayerData.Session, slot: number)
	local p = s.Profile
	local q = p.Quests[slot]
	local def = Formulas.questDef(q.Kind)
	local now = os.clock()
	local plants = if def then def.RewardPlants else 40
	local zone = math.clamp(p.BestZone, 1, Config.Zones.Count)
	local wins = Formulas.zoneWins(zone) * plants * Rewards.winsMult(player, s, now)
	local xp = Formulas.zoneXp(zone) * plants * Rewards.xpMult(s)
	PlayerData.addWins(player, wins, true)
	PlayerData.addXp(player, xp)
	Analytics.source(player, wins, p.Wins, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Quest")
	p.QuestsDone += 1
	Analytics.custom(player, "QuestDone", p.QuestsDone)
	local chest = p.QuestsDone % Q.ChestEvery == 0
	Net.get(Net.ToClient.Quest):FireClient(player, Formulas.questText(q.Kind, q.Goal, q.Zone), wins, p.QuestsDone, chest)
	if chest then
		-- at the player, or at the spawn if the character isn't there (paid on load)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local at = if root then root.Position else Config.World.SpawnPosition + Vector3.new(0, 3, 0)
		Rewards.openChest(player, s, zone, at + Vector3.new(0, 1, 0), now)
	end
	table.remove(p.Quests, slot)
	PlayerData.markDirty(player)
	fill(player, s, q.Kind)
	PlayerData.sync(player)
end

-- Finishes every quest that reached its goal (highest slot first, so removals don't shift the rest).
local function settle(player: Player, s: PlayerData.Session)
	local p = s.Profile
	for slot = #p.Quests, 1, -1 do
		local q = p.Quests[slot]
		if q and q.Progress >= q.Goal then
			complete(player, s, slot)
		end
	end
end

-- `amount` more of `kind` happened. `zone` matters for "ChopZone" (plants of that zone only).
function Quests.progress(player: Player, kind: string, amount: number, zone: number?)
	local s = PlayerData.get(player)
	if not s or amount <= 0 then
		return
	end
	local p = s.Profile
	local changed, done = false, false
	for _, q in p.Quests do
		if q.Kind == kind and q.Progress < q.Goal and (kind ~= "ChopZone" or q.Zone == zone) then
			q.Progress = math.min(q.Progress + amount, q.Goal)
			changed = true
			done = done or q.Progress >= q.Goal
		end
	end
	if not changed then
		return
	end
	s.Dirty = true
	if done then
		settle(player, s)
	else
		publish(player, p)
	end
end

-- A running count of `kind` (the chop streak) went from `before` to `after`. The quest
-- is done when the count climbs past the goal while the quest is active: a streak that
-- was already past it when the quest arrived doesn't count, a fresh one has to be built.
-- Until then the quest shows the current count.
function Quests.reach(player: Player, kind: string, before: number, after: number)
	local s = PlayerData.get(player)
	if not s then
		return
	end
	local p = s.Profile
	local changed, done = false, false
	for _, q in p.Quests do
		if q.Kind == kind and q.Progress < q.Goal then
			if before < q.Goal and after >= q.Goal then
				q.Progress = q.Goal
				changed = true
				done = true
			elseif after < q.Goal and q.Progress ~= math.floor(after) then
				q.Progress = math.floor(after)
				changed = true
			end
		end
	end
	if not changed then
		return
	end
	s.Dirty = true
	if done then
		settle(player, s)
	else
		publish(player, p)
	end
end

function Quests.start()
	Rewards.onGem = function(player: Player)
		Quests.progress(player, "Gem", 1)
	end
	local function ready(player: Player)
		local s = PlayerData.get(player)
		if s then
			-- a saved quest that was already at its goal (the server closed mid-reward) is paid now
			settle(player, s)
			fill(player, s, nil)
			publishNow(player, s.Profile)
			stale[player] = nil
		end
	end
	game:GetService("RunService").Heartbeat:Connect(function()
		for player in stale do
			stale[player] = nil
			local s = PlayerData.get(player)
			if s and player.Parent then
				publishNow(player, s.Profile)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		stale[player] = nil
	end)
	PlayerData.Loaded:Connect(ready)
	for _, player in Players:GetPlayers() do
		ready(player)
	end
end

return Quests
