--!strict
-- Roblox Analytics: first-session funnel, parts in and out, match events. Never throws, never yields, stays under the rate limit.
-- Events only arrive from published games, not from Studio. API checked against create.roblox.com on 2026-12-28.
--
--   Analytics.step(player, step)     first-session steps, each sent once per player for ever. GAMEPLAY CODE CALLS ONLY "hit" when a
--                                    player damages a plane and "baseHit" when they hit the base (cheap enough for every hit); the data services send the rest.
--       Funnel, in order: "join" | "fly" | "match" | "match2". Everyone who gets further did these, so its drop-off is true
--       Custom event `First`: "hit" | "smash" | "baseHit" | "battery" | "buy"; value = seconds since they first pressed FLY this visit
--       (0 = not flown yet, only possible for "buy", the first plane or missile). Not in the funnel: Roblox marks skipped steps as done, which would hide them
--   Analytics.crash(player)          their plane hit a wall hard enough to count. Sent as one `Crashes` per match; only play counts
--   Analytics.matchEnd(ko, length, gap)   once, when Results begins: a base fell or time ran out, seconds of play, and the gap between
--                                    the bars (0 to 1)
--                                    the people flying are counted here
--   Analytics.job(kind, winner, owner?)   once per job when it ends; winner = team, 0 nobody; owner = the team whose job it was, 0 or
--                                    nil when both teams wanted the same thing
--   Analytics.opStart(id, level, people)  a mission begins          } GAMEPLAY CODE, once each for the whole squad
--   Analytics.opStep(id, level, step)     a step was reached, 1 too }
--   Analytics.op(player, result, stars)   its end, per person: only Profile.finishOp calls this
--   Analytics.moment(player, kind)   a skill moment (docs/POLISH.md B). Counted, and sent as one event at the end of the match
--   Analytics.event(player, name, value?, field1?, field2?, field3?)    custom event; at most 100 names in the whole game
--   Analytics.economy(player, isSource, kind, sku, parts, balance)      only Profile calls this
--   Analytics.match(player, finished, won, score, planeId, level)       only Profile calls this
--
-- Custom events: MatchResult (score), SessionMatch (nth match since joining), Moments (how many in the match),
-- Moment (by kind), FlyAgain (once a match, divide by MatchResult), ReturnDay (days since the first visit, once a day),
-- MatchEnd (length; field 1 KO or time, field 2 the gap, field 3 people flying) and Job, both once per server and not per player, Power (highest in a match),
-- First (see step), Crashes (0 counts too; field 1 first match yes/no, field 2 finished or left),
-- SecretFound, LookPicked, FreeFlight, Bought (missions and battles finished by then), OpStart, OpStep (the step), OpEnd (seconds), GoalClaimed, GiftClaimed, SquadJoined, LooksBought.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Economy)
local Net = require(ReplicatedStorage.Shared.Net)

-- Order is the funnel's step number on the dashboard: never reorder, only add at the end.
local STEPS = { "join", "fly", "match", "match2" }
local LABELS = { "Joined", "Pressed Fly", "Finished a mission or battle", "Played a second one" }
local FIRSTS = { "hit", "smash", "baseHit", "battery", "buy" }

local Analytics = {}
local ctx: { [string]: any } = {}
local early: { [Player]: { [string]: number } } = {} -- steps reached before the save had loaded, and when
local flew: { [Player]: number } = {} -- when they first pressed FLY this visit
local moments: { [Player]: { [string]: number } } = {}
local session: { [Player]: { first: boolean, matches: number } } = {}
local crashes: { [Player]: number } = {} -- this match; nil = not flying
local windowStart, sent = 0, 0

-- Roblox allows 120 + 20 x players a minute. Custom events stop at 70% so the funnel and economy always fit.
local function room(share: number): boolean
	local now = os.clock()
	if now - windowStart >= 60 then
		windowStart, sent = now, 0
	end
	if sent >= (120 + 20 * #Players:GetPlayers()) * share then
		return false
	end
	sent += 1
	return true
end

local function try(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("Analytics: " .. tostring(err))
	end
end

function Analytics.step(player: Player, step: string, at: number?) -- `at`: only for the replay below
	local when = at or os.clock()
	local number = table.find(STEPS, step)
	local data = ctx.Profile and ctx.Profile.get(player)
	if (not number and not table.find(FIRSTS, step)) or not data then
		return
	end
	if ctx.Profile.status(player) ~= "ready" then
		early[player] = early[player] or {}
		early[player][step] = early[player][step] or when
		return
	end
	if data.steps[step] or not room(1) then
		return
	end
	data.steps[step] = true
	try(function()
		if number then
			AnalyticsService:LogOnboardingFunnelStepEvent(player, number, LABELS[number])
		else
			local seconds = if flew[player] then math.max(0, math.floor(when - flew[player] + 0.5)) else 0
			local field = { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = "Step - " .. step }
			AnalyticsService:LogCustomEvent(player, "First", seconds, field)
		end
	end)
end

function Analytics.event(player: Player, name: string, value: number?, field1: string?, field2: string?, field3: string?)
	if not room(0.7) then
		return
	end
	local keys = Enum.AnalyticsCustomFieldKeys
	local fields: { [string]: any } = {}
	fields[keys.CustomField01.Name] = field1
	fields[keys.CustomField02.Name] = field2
	fields[keys.CustomField03.Name] = field3
	try(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1, fields)
	end)
end

function Analytics.economy(player: Player, isSource: boolean, kind: string, sku: string, parts: number, balance: number)
	if parts <= 0 or not room(1) then
		return
	end
	local flow = Enum.AnalyticsEconomyFlowType
	try(function()
		AnalyticsService:LogEconomyEvent(player, if isSource then flow.Source else flow.Sink, "Parts", parts, balance, kind, sku)
	end)
end

local function playing(): boolean
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local phase = if state then state:GetAttribute("Phase") else nil
	return phase == "Playing" or phase == "Finale"
end

function Analytics.crash(player: Player)
	if playing() then
		crashes[player] = (crashes[player] or 0) + 1
	end
end

local function sendCrashes(player: Player, how: string, first: boolean)
	Analytics.event(player, "Crashes", crashes[player] or 0, "First match - " .. (if first then "Yes" else "No"), "How - " .. how)
end

-- Out of a running match, by the button or by closing the game
local function quit(player: Player)
	local data = ctx.Profile.get(player)
	if crashes[player] and data and playing() and ctx.Profile.once(player, "quit") then
		sendCrashes(player, "Left", (data.stats.round or 0) == 0)
	end
	crashes[player] = nil
end

-- What a battle and a mission both send at the end
function Analytics.wrap(player: Player, finished: boolean)
	local matches = ctx.Profile.get(player).stats.round or 0 -- a finished one is already in it
	sendCrashes(player, if finished then "Finished" else "Joined late", matches <= (if finished then 1 else 0))
	crashes[player] = 0
	local total = 0
	for kind, count in moments[player] or {} do
		total += count
		Analytics.event(player, "Moment", count, "Moment - " .. kind)
	end
	moments[player] = nil
	Analytics.event(player, "Moments", total)
	local n = ctx.Slots and ctx.Slots.of(player)
	local slot = if n then ctx.Slots.get(n) else nil
	local power = if slot then slot.attrs.Power else nil
	if type(power) == "number" then
		Analytics.event(player, "Power", power, "Power - " .. power)
	end
end

function Analytics.match(player: Player, finished: boolean, won: boolean, score: number, planeId: string, level: number)
	local band = if level < 3 then "1-2" elseif level < 6 then "3-5" elseif level < 11 then "6-10" elseif level < 21 then "11-20" else "21+"
	local result = if not finished then "Part" elseif won then "Win" else "Loss"
	Analytics.event(player, "MatchResult", score, "Result - " .. result, "Plane - " .. planeId, "Level - " .. band)
	Analytics.wrap(player, finished)
end

-- Roblox ties every event to a player; for what happened to the whole match, one of them stands for all
local function once(name: string, value: number, field1: string, field2: string?, field3: string?)
	local player = Players:GetPlayers()[1]
	if player then
		Analytics.event(player, name, value, field1, field2, field3)
	end
end

function Analytics.matchEnd(ko: boolean, length: number, gap: number)
	local band = if gap < 0.1 then "under 10%" elseif gap < 0.2 then "10-20%" elseif gap < 0.4 then "20-40%" else "over 40%"
	once("MatchEnd", math.floor(length + 0.5), if ko then "How - KO" else "How - Time", "Gap - " .. band, "People - " .. ctx.Slots.humans())
end

function Analytics.job(kind: string, winner: number, owner: number?)
	local who = if winner == 0 then "Nobody" elseif not owner or owner == 0 then "Team" elseif winner == owner then "Owner" else "Other team"
	once("Job", 1, "Job - " .. kind, "Winner - " .. who)
end

function Analytics.opStart(id: string, level: number, people: number)
	once("OpStart", people, "Op - " .. id, "Level - " .. level)
end

function Analytics.opStep(id: string, level: number, step: number)
	once("OpStep", step, "Op - " .. id, "Level - " .. level, "Step - " .. step)
end

function Analytics.op(player: Player, result: { [string]: any }, stars: number)
	local how = if result.eligible == false
		then "Joined late"
		elseif result.success then "Won - " .. stars
		else "Failed - step " .. (result.step or 1)
	Analytics.event(player, "OpEnd", result.seconds, `Op - {result.id} {result.level}`, "How - " .. how, "Plane - " .. result.planeId)
	Analytics.wrap(player, result.eligible ~= false)
end

function Analytics.moment(player: Player, kind: string)
	if type(kind) ~= "string" then
		return
	end
	local mine = moments[player]
	if not mine then
		mine = {}
		moments[player] = mine
	end
	mine[kind] = (mine[kind] or 0) + 1
end

function Analytics.played(player: Player)
	local s = session[player]
	if s then
		s.matches += 1
		Analytics.event(player, "SessionMatch", s.matches, if s.first then "First session - Yes" else "First session - No")
	end
end

local function visit(player: Player, data: any)
	local today = Economy.day(os.time())
	session[player] = { first = data.firstDay == 0 and (data.stats.round or 0) == 0, matches = 0 }
	if data.firstDay == 0 then
		data.firstDay = today
	elseif today > data.lastDay then
		local days = today - data.firstDay
		local band = if days <= 7 then tostring(days) elseif days <= 14 then "8-14" elseif days <= 30 then "15-30" else "31+"
		Analytics.event(player, "ReturnDay", days, "Day - " .. band)
	end
	data.lastDay = math.max(today, data.lastDay)
end

function Analytics.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onReady(function(player: Player, data: any)
		visit(player, data)
		Analytics.step(player, "join")
		local waiting = early[player]
		early[player] = nil
		if waiting then
			for _, list in { STEPS, FIRSTS } do
				for _, step in list do
					if waiting[step] then
						Analytics.step(player, step, waiting[step])
					end
				end
			end
		end
	end)
end

function Analytics.start(_: any)
	Net.event("Play").OnServerEvent:Connect(function(player: Player)
		flew[player] = flew[player] or os.clock()
		Analytics.step(player, "fly")
		crashes[player] = crashes[player] or 0
	end)
	Net.event("Leave").OnServerEvent:Connect(quit)
	Net.event("Again").OnServerEvent:Connect(function(player: Player)
		local state = ReplicatedStorage:FindFirstChild("MatchState")
		if ctx.Profile.get(player) and state and state:GetAttribute("Phase") == "Results" and ctx.Profile.once(player, "again") then
			Analytics.event(player, "FlyAgain", 1)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		quit(player)
		early[player] = nil
		flew[player] = nil
		moments[player] = nil
		session[player] = nil
	end)
end

return Analytics
