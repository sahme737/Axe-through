--!strict
-- Daily and weekly goals, sign-in gift, mastery, medals, tutorial reward.
--
-- FOR GAMEPLAY CODE:
--   Goals.count(slot, event, amount?)      something countable happened (Config.Goals Event names). Bots and bad input are ignored,
--                                          so call it for any slot. Goals and medals only: the parts for the act itself still
--                                          go through Profile.reward. "match", "win", "mvp", "friendMatch" and "score" are counted by
--                                          Profile.finishMatch; calling them here does nothing.
--                                          Whole numbers only: "battery" takes the bundle's size, "basePercent" whole percents
--                                          (keep the fraction yourself until it makes one).
--   Goals.countFor(player, event, amount?) the same, when you hold a Player
--   Goals.onMedal(fn(player, medal))       a medal just landed; medal = { id, text, reward }
--
-- Used by Profile: Goals.finish(player, eligible, won, mvp, score, planeId): number   mastery parts paid
-- Actions: ClaimGoal {id} -> {parts, bonus} · ClaimDaily -> {parts, streak} · TutorialDone -> {parts}
-- Days and weeks are UTC. The day's goals are fixed when the player is first seen that day, so a level-up never swaps them.
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Config = require(Shared.Config.Goals)
local Kits = require(Shared.Config.Kits)
local Shop = require(Shared.Config.Shop)

local EVENTS: { [string]: boolean } = {
	match = true,
	win = true,
	down = true,
	assist = true,
	guardDown = true,
	battery = true,
	smash = true,
	toy = true,
	basePercent = true,
	power5 = true,
	ko = true,
	jobWin = true,
	drop = true,
	special = true,
	pickup = true,
	glue = true,
	prize = true,
	dodge = true,
	streak3 = true,
	mvp = true,
	score = true,
	friendMatch = true,
}
local MATCH_END: { [string]: boolean } = { match = true, win = true, mvp = true, score = true, friendMatch = true }
-- goal event -> first-session step
local FIRSTS: { [string]: string } = { smash = "smash", battery = "battery", basePercent = "baseHit", match = "match" }
local HITS: { [string]: boolean } = { down = true, assist = true, special = true }

local Goals = {}
local ctx: { [string]: any } = {}
local medalHooks: { (Player, any) -> () } = {}

local function finished(state: any): boolean
	local def = Economy.goal(state.id)
	return def ~= nil and state.progress >= def.target
end

local function payGoal(player: Player, state: any): number
	local def = Economy.goal(state.id)
	if not def or state.claimed or state.progress < def.target then
		return 0
	end
	state.claimed = true
	return ctx.Profile.grant(player, "goal", def.reward, 0, "TimedReward")
end

local function payAll(player: Player, data: any): number
	if data.dailyBonus or #data.daily < #Config.DailySlots then
		return 0
	end
	for _, state in data.daily do
		if not state.claimed then
			return 0
		end
	end
	data.dailyBonus = true
	return ctx.Profile.grant(player, "goalsAll", Config.DailyAllBonus, 0, "TimedReward")
end

local function start(defs: { any }): { any }
	local list = {}
	for _, def in defs do
		table.insert(list, { id = def.id, progress = 0, claimed = false })
	end
	return list
end

-- An update took a goal out of the game: the new one in its place, already ticked off if the old one was
local function renew(list: { any }, defs: { any })
	for i = #list, 1, -1 do
		if not Economy.goal(list[i].id) then
			local def = defs[i]
			for _, other in list do
				if def and other.id == def.id then
					def = nil
				end
			end
			if def then
				local done = list[i].claimed
				list[i] = { id = def.id, progress = if done then def.target else 0, claimed = done }
			else
				table.remove(list, i)
			end
		end
	end
end

-- New day or week: pay what was finished but not claimed, then hand out new goals. Never runs backwards.
local function roll(player: Player, data: any)
	if ctx.Profile.status(player) ~= "ready" then
		return
	end
	local t = os.time()
	local day, week = Economy.day(t), Economy.week(t)
	local level = Economy.level(data.xp).level
	renew(data.daily, Economy.daily(data.day, level))
	renew(data.weekly, Economy.weekly(data.week, level))
	if day > data.day then
		for _, state in data.daily do
			payGoal(player, state)
		end
		payAll(player, data)
		data.day = day
		data.daily = start(Economy.daily(day, level))
		data.dailyBonus = false
		ctx.Profile.changed(player)
	end
	if week > data.week then
		for _, state in data.weekly do
			payGoal(player, state)
		end
		data.week = week
		data.weekly = start(Economy.weekly(week, level))
		ctx.Profile.changed(player)
	elseif #data.weekly < #Config.WeeklySlots then -- a kind of goal added by an update in mid-week
		for _, slot in Config.WeeklySlots do
			local there = false
			for _, def in Config.Weekly[slot] do
				for _, state in data.weekly do
					there = there or state.id == def.id
				end
			end
			if not there then
				for _, def in Economy.weekly(week, level) do
					if table.find(Config.Weekly[slot], def) then
						table.insert(data.weekly, start({ def })[1])
						ctx.Profile.changed(player)
					end
				end
			end
		end
	end
end

local function badge(player: Player, medal: string)
	local id = Shop.Badges[medal] or 0
	if id == 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			if not BadgeService:UserHasBadgeAsync(player.UserId, id) then
				BadgeService:AwardBadgeAsync(player.UserId, id)
			end
		end)
		if not ok then
			warn("Goals: badge " .. medal .. ": " .. tostring(err)) -- tried again on the next join
		end
	end)
end

local function medals(player: Player, data: any)
	if ctx.Profile.status(player) ~= "ready" then
		return
	end
	for _, medal in Config.Medals do
		if not data.medals[medal.id] and (data.stats[medal.event] or 0) >= medal.target then
			data.medals[medal.id] = true
			ctx.Profile.grant(player, "medal", medal.reward, 0, "Gameplay")
			badge(player, medal.id)
			for _, fn in medalHooks do
				local ok, err = pcall(fn, player, medal)
				if not ok then
					warn("Goals: " .. tostring(err))
				end
			end
		end
	end
end

local function add(player: Player, event: string, amount: number)
	local data = ctx.Profile.get(player)
	if not data then
		return
	end
	roll(player, data)
	data.stats[event] = (data.stats[event] or 0) + amount
	for _, list in { data.daily, data.weekly } do
		for _, state in list do
			local def = Economy.goal(state.id)
			if def and def.event == event then
				state.progress = math.min(def.target, state.progress + amount)
			end
		end
	end
	medals(player, data)
	if ctx.Analytics then
		if HITS[event] then
			ctx.Analytics.step(player, "hit")
		elseif FIRSTS[event] then
			ctx.Analytics.step(player, FIRSTS[event])
		end
	end
	ctx.Profile.changed(player)
end

function Goals.countFor(player: Player, event: string, amount: number?)
	local n: any = if amount == nil then 1 else amount
	if type(n) ~= "number" or n ~= n or n < 1 or n > 1e6 or not EVENTS[event] or MATCH_END[event] then
		return
	end
	add(player, event, math.floor(n))
end

function Goals.count(slot: number, event: string, amount: number?)
	local player = ctx.Slots and ctx.Slots.player(slot)
	if player then
		Goals.countFor(player, event, amount)
	end
end

function Goals.onMedal(fn: (Player, any) -> ())
	table.insert(medalHooks, fn)
end

function Goals.finish(player: Player, eligible: boolean, won: boolean, mvp: boolean, score: number, planeId: string): number
	local data = ctx.Profile.get(player)
	if not data then
		return 0
	end
	if eligible then
		add(player, "match", 1)
		if won then
			add(player, "win", 1)
		end
		if mvp then
			add(player, "mvp", 1)
		end
		if ctx.Social and ctx.Social.together(player) then
			add(player, "friendMatch", 1)
		end
	end
	local paid = 0
	if score > 0 then
		add(player, "score", math.floor(score))
		if Kits.Planes[planeId] and ctx.Profile.status(player) == "ready" then
			local key = "mastery_" .. planeId
			local old = data.stats[key] or 0
			local new = old
				+ score / Config.Mastery.divide * (if ctx.Kits.doubleMastery(player, planeId) then Kits.Loaner.ownedMastery else 1)
			data.stats[key] = new
			for rank = Economy.masteryRank(old) + 1, Economy.masteryRank(new) do
				paid += ctx.Profile.grant(player, "mastery", Config.Mastery.parts[rank], 0, "Gameplay")
			end
		end
	end
	return paid
end

local function claimGoal(player: Player, data: any, args: { [string]: any }): (any, string?)
	local id = args.id
	if type(id) ~= "string" then
		return nil, "Unknown goal"
	end
	roll(player, data)
	for _, list in { data.daily, data.weekly } do
		for _, state in list do
			if state.id == id then
				if state.claimed then
					return nil, "Already claimed"
				elseif not finished(state) then
					return nil, "Not finished yet"
				end
				local parts = payGoal(player, state)
				local bonus = payAll(player, data)
				ctx.Analytics.event(player, "GoalClaimed", 1, "Goal - " .. id)
				ctx.Profile.changed(player)
				return { parts = parts, bonus = bonus }
			end
		end
	end
	return nil, "That goal has ended"
end

local function claimDaily(player: Player, data: any): (any, string?)
	local today = Economy.day(os.time())
	local ready, streak, parts = Economy.streak(data.streakDay, today, data.streak)
	if not ready then
		return nil, "Come back tomorrow"
	end
	data.streakDay = today
	data.streak = streak
	ctx.Profile.grant(player, "gift", parts, 0, "TimedReward")
	ctx.Analytics.event(player, "GiftClaimed", streak)
	return { parts = parts, streak = streak }
end

local function tutorialDone(player: Player, data: any): (any, string?)
	if data.tutorialDone then
		return { parts = 0 }
	end
	data.tutorialDone = true
	return { parts = ctx.Profile.grant(player, "tutorial", Config.TutorialReward, 0, "Onboarding") }
end

function Goals.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onReady(function(player: Player, data: any)
		roll(player, data)
		medals(player, data)
		for id in data.medals do
			badge(player, id)
		end
	end)
	ctx.Profile.action("ClaimGoal", claimGoal, { rate = 2, burst = 8 })
	ctx.Profile.action("ClaimDaily", claimDaily, { rate = 1, burst = 3 })
	ctx.Profile.action("TutorialDone", tutorialDone, { rate = 1, burst = 3 })
end

function Goals.start(_: any)
	task.spawn(function() -- midnight while playing
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = ctx.Profile.get(player)
				if data then
					roll(player, data)
				end
			end
		end
	end)
end

return Goals
