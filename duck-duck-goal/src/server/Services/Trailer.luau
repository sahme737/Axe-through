--!strict
-- Trailer capture tools, Studio only (docs/PLAN_TRAILER.md). In a live server start() returns at
-- once and the Trailer remote is never listened to.
--   "Mode" (on: boolean): on = watch the bots' 3v3 as a spectator (InMatch true, no duck), so the
--     HUD, goal banner, celebrations and replays all play while the client director runs the camera.
--     off = back to the home screen (InMatch false).
--   "Celebration" (id: string): "Cycle" | "Off" | a Config.Cutscene.Moves id: every duck wears it, so
--     the next goal plays that celebration. Cycle moves on after each goal.
-- While anyone is in trailer mode the clock is kept from running out (Config.Trailer.KeepClock).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Ducks = require(script.Parent.Ducks)
local Match = require(script.Parent.Match)
local Bots = require(script.Parent.Bots)
local Ball = require(script.Parent.Ball)

local T = Config.Trailer

local Trailer = {}

local watchers: { [Player]: boolean } = {}
local celebration = "Off"
local cycleIndex = 1
local lastGoals = -1
local lastRequest: { [Player]: number } = {}
local originals: { [Model]: unknown } = {} -- each duck's own Celebration before we forced one
local skills: { [Model]: unknown } = {} -- each bot's own Skill before BotSkill

local function hasDuck(player: Player): boolean
	for _, d in Ducks.List do
		if d.Player == player then
			return true
		end
	end
	return false
end

local function anyWatcher(): boolean
	return next(watchers) ~= nil
end

local function currentId(): string?
	if celebration == "Off" then
		return nil
	elseif celebration == "Cycle" then
		return T.Celebrations[cycleIndex]
	end
	return celebration
end

local function restoreCelebrations()
	for model, id in originals do
		if model.Parent then
			model:SetAttribute("Celebration", id)
		end
	end
	table.clear(originals)
end

local function restoreSkills()
	for model, skill in skills do
		if model.Parent then
			model:SetAttribute("Skill", skill)
		end
	end
	table.clear(skills)
end

local function setMode(player: Player, on: boolean)
	if on then
		-- only over the public 3v3: leaving a Bots/Ranked/Tutorial game would stall or penalise it
		if Match.kind() ~= "Online" then
			warn("[Trailer] trailer mode needs the Online match (home screen), not", Match.kind())
			return
		end
		if hasDuck(player) then
			Match.leave(player) -- gives the slot to a bot; sets InMatch false, set again below
		end
		watchers[player] = true
		Bots.setKeepers(not T.NoKeepers)
		Match.setHoldPhases(true)
		Ball.setSuctionGrace(not T.NoSuctionGrace)
		player:SetAttribute("Trailer", true)
		player:SetAttribute("InMatch", true)
	else
		watchers[player] = nil
		player:SetAttribute("Trailer", nil)
		if not hasDuck(player) then
			player:SetAttribute("InMatch", false)
		end
		if not anyWatcher() then
			restoreCelebrations()
			restoreSkills()
			Bots.setKeepers(true)
			Match.setHoldPhases(false)
			Ball.setSuctionGrace(true)
		end
	end
end

local function onRequest(player: Player, action: unknown, arg: unknown)
	local now = os.clock()
	if now - (lastRequest[player] or -math.huge) < 0.15 then
		return
	end
	lastRequest[player] = now
	if action == "Mode" and type(arg) == "boolean" then
		setMode(player, arg)
	elseif action == "Celebration" and type(arg) == "string" then
		if arg == "Off" or arg == "Cycle" or Config.Cutscene.Moves[arg] ~= nil then
			celebration = arg
			cycleIndex = 1
			if arg == "Off" then
				restoreCelebrations()
			end
		end
	end
end

local function goals(state: Instance): number
	local b = state:GetAttribute("ScoreBlue")
	local r = state:GetAttribute("ScoreRed")
	return (if type(b) == "number" then b else 0) + (if type(r) == "number" then r else 0)
end

local function tick(state: Instance)
	if not anyWatcher() then
		return
	end
	-- keep the match going: no full time and results screen in the middle of a take
	local clock = state:GetAttribute("Clock")
	if state:GetAttribute("State") == "Playing" and type(clock) == "number" and clock < T.KeepClock and state:GetAttribute("Overtime") ~= true then
		state:SetAttribute("Clock", Config.Match.Length)
	end
	-- forced celebration: Cycle moves on once a goal has gone in (score changed)
	local g = goals(state)
	if lastGoals >= 0 and g > lastGoals and celebration == "Cycle" then
		cycleIndex = cycleIndex % #T.Celebrations + 1
	end
	lastGoals = g
	-- livelier footage: bots at BotSkill (Bots reads Skill live)
	local botSkill = T.BotSkill
	if botSkill then
		for _, d in Ducks.List do
			local m = d.Model
			if d.IsBot and m.Parent and m:GetAttribute("Skill") ~= botSkill then
				if skills[m] == nil then
					skills[m] = m:GetAttribute("Skill")
				end
				m:SetAttribute("Skill", botSkill)
			end
		end
	end
	local id = currentId()
	if id then
		for _, d in Ducks.List do
			if d.Model.Parent and d.Model:GetAttribute("Celebration") ~= id then
				if originals[d.Model] == nil then
					originals[d.Model] = d.Model:GetAttribute("Celebration")
				end
				d.Model:SetAttribute("Celebration", id)
			end
		end
	end
end

function Trailer.start()
	if not RunService:IsStudio() or not T.Enabled then
		return
	end
	Net.get(Net.ToServer.Trailer).OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player: Player)
		watchers[player] = nil
		lastRequest[player] = nil
	end)
	-- going home (menu button, results HOME) or getting a duck ends trailer mode
	local function watch(player: Player)
		player:GetAttributeChangedSignal("InMatch"):Connect(function()
			if watchers[player] and (player:GetAttribute("InMatch") ~= true or hasDuck(player)) then
				setMode(player, false)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	local state = ReplicatedStorage:WaitForChild("Match")
	task.spawn(function()
		while true do
			task.wait(0.25)
			tick(state)
		end
	end)
end

return Trailer
