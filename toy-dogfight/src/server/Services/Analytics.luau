--!strict
-- Roblox Analytics: first-session funnel, parts in and out, match events. Never throws, never yields, stays under the rate limit.
-- Events only arrive from published games, not from Studio. API checked against create.roblox.com on 2026-12-28.
--
--   Analytics.step(player, step)     first-session funnel, each step sent once per player for ever. Steps, in order:
--                                    "join" | "fly" | "hit" | "capture" | "match" | "piece" | "match2"
--                                    GAMEPLAY CODE CALLS ONLY: Analytics.step(player, "hit") when a player first damages an enemy
--                                    (cheap enough to call on every hit). All the others are sent by the data services.
--   Analytics.event(player, name, value?, field1?, field2?, field3?)    custom event; at most 100 names in the whole game
--   Analytics.economy(player, isSource, kind, sku, parts, balance)      only Profile calls this
--   Analytics.match(player, finished, won, score, planeId, level)       only Profile calls this
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

-- Order is the funnel's step number on the dashboard: never reorder, only add at the end.
local STEPS = { "join", "fly", "hit", "capture", "match", "piece", "match2" }
local LABELS =
	{ "Joined", "Pressed Fly", "First hit", "First room captured", "Finished a match", "Built a kit piece", "Played a second match" }

local Analytics = {}
local ctx: { [string]: any } = {}
local early: { [Player]: { [string]: boolean } } = {} -- steps reached before the save had loaded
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

function Analytics.step(player: Player, step: string)
	local number = table.find(STEPS, step)
	local data = ctx.Profile and ctx.Profile.get(player)
	if not number or not data then
		return
	end
	if ctx.Profile.status(player) ~= "ready" then
		early[player] = early[player] or {}
		early[player][step] = true
		return
	end
	if data.steps[step] or not room(1) then
		return
	end
	data.steps[step] = true
	try(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, number, LABELS[number])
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

function Analytics.match(player: Player, finished: boolean, won: boolean, score: number, planeId: string, level: number)
	local band = if level < 3 then "1-2" elseif level < 6 then "3-5" elseif level < 11 then "6-10" elseif level < 21 then "11-20" else "21+"
	local result = if not finished then "Part" elseif won then "Win" else "Loss"
	Analytics.event(player, "MatchResult", score, "Result - " .. result, "Plane - " .. planeId, "Level - " .. band)
end

function Analytics.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onReady(function(player: Player)
		Analytics.step(player, "join")
		local waiting = early[player]
		early[player] = nil
		if waiting then
			for _, step in STEPS do
				if waiting[step] then
					Analytics.step(player, step)
				end
			end
		end
	end)
end

function Analytics.start(_: any)
	Net.event("Play").OnServerEvent:Connect(function(player: Player)
		Analytics.step(player, "fly")
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		early[player] = nil
	end)
end

return Analytics
