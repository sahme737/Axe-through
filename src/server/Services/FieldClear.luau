--!strict
-- Field clears (docs/PLAN_FUN.md): break every plant of a zone before the first ones
-- grow back and everyone who did a fair share is paid. The first clear of each zone
-- also earns that zone's star, for good. Chop reports each player's kills per zone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Rewards = require(script.Parent.Rewards)
local Analytics = require(script.Parent.Analytics)
local Quests = require(script.Parent.Quests)
local Pals = require(script.Parent.Pals)

local FieldClear = {}

local F = Config.FieldClear

type Run = { Count: number, Start: number }
-- chops by each player in each zone inside the current window
local runs: { [Player]: { [number]: Run } } = {}
local paidAt: { [Player]: { [number]: number } } = {}

local function pay(player: Player, s: PlayerData.Session, zone: number, now: number)
	local p = s.Profile
	local first = table.find(p.ZoneStars, zone) == nil
	if first then
		table.insert(p.ZoneStars, zone)
		PlayerData.markDirty(player)
	end
	local plants = if first then F.FirstRewardPlants else F.RewardPlants
	local wins = Formulas.zoneWins(zone) * plants * Rewards.winsMult(player, s, now)
	local xp = Formulas.zoneXp(zone) * plants * Rewards.xpMult(s)
	s.PendingWins += wins
	PlayerData.addXp(player, xp)
	Analytics.custom(player, if first then "FieldClearFirst" else "FieldClear", zone)
	Net.get(Net.ToClient.FieldClear):FireClient(player, zone, wins, first, #p.ZoneStars)
	Quests.progress(player, "FieldClear", 1)
	Pals.onFieldClear(player, s, zone)
	PlayerData.sync(player)
end

-- `kills` plants of `zone` were just broken by `player`.
function FieldClear.onKills(player: Player, zone: number, kills: number, now: number)
	local mine = runs[player]
	if not mine then
		mine = {}
		runs[player] = mine
	end
	local run = mine[zone]
	if not run or now - run.Start > F.Window then
		run = { Count = 0, Start = now }
		mine[zone] = run
	end
	run.Count += kills

	if World.ZoneAlive[zone] ~= 0 then
		return
	end
	-- the field is empty: pay everyone whose share inside the window is big enough
	local total = #World.ZonePlants[zone]
	for other, theirs in runs do
		local r = theirs[zone]
		if r then
			theirs[zone] = nil
			local s = PlayerData.get(other)
			local paid = paidAt[other]
			if not paid then
				paid = {}
				paidAt[other] = paid
			end
			if
				s
				and other.Parent
				and now - r.Start <= F.Window
				and r.Count >= total * F.MinShare
				and now - (paid[zone] or -math.huge) >= F.Cooldown
			then
				paid[zone] = now
				pay(other, s, zone, now)
			end
		end
	end
end

function FieldClear.start()
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		paidAt[player] = nil
	end)
end

return FieldClear
