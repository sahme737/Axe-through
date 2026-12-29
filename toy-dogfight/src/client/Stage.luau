--!strict
-- The map on this client (docs/OPS.md 7). The server swaps workspace.House for another one; parts arrive over several frames.
--   Stage.begin()             before any controller: Layout is the server's map, and stays so
--   Stage.onHouse(fn(house))  runs for each map once all its parts are here (at once if one stands)
--   Stage.onGone(fn)          the map goes: forget every part of it. Runs before Layout changes
--   Stage.follow(add, gone)   both, with add(d) for everything in it, also what comes later
--   Stage.tone(tier, level, mood) -> a colour of Config.Effects.Quality for the map we are in
--   Stage.dim(level) -> { ambient, exposure } of the map we are in
--   Stage.house() -> the complete map or nil
--   Stage.film(on): a cutscene runs (on) or is over: the mission waits a while for this player's plane. The server hears by itself when a map is complete
--   Stage.filming(): a cutscene runs, and the light is its own
--   Stage.card(on): the same for the briefing, story included. The server hears "map complete" only when both are over
-- Layout.onChange is for what is worked out from positions; this is for what needs the parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Layout)
local Collide = require(ReplicatedStorage.Shared.Collide)
local Net = require(ReplicatedStorage.Shared.Net)

local GIVE_UP = 12 -- seconds after MapReady and the first part: fly with what is here rather than wait for ever
local LOOK = 0.15

local Stage = {}

local arrivals: { (Instance) -> () } = {}
local leaves: { () -> () } = {}
local standing: Instance? = nil
local begun, waiting = false, false
local arriving: Instance? = nil -- the house being waited for, since
local readyAt = 0
local filming, reading = false, false

local function state(): Instance?
	return ReplicatedStorage:FindFirstChild("MatchState")
end

local function tell() -- "Here": see services/Ops
	if filming or reading then
		Net.event("Here"):FireServer("film")
	elseif standing then
		Net.event("Here"):FireServer(Layout.map)
	end
end

function Stage.filming(): boolean
	return filming
end

function Stage.film(on: boolean)
	if filming ~= on then
		filming = on
		if not reading then
			tell()
		end
	end
end

function Stage.card(on: boolean)
	if reading ~= on then
		reading = on
		if not filming then
			tell()
		end
	end
end

local function complete(house: Instance, need: any): boolean
	if type(need) ~= "number" then
		return true
	end
	local have = 0
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") then
			have += 1
		end
	end
	return have >= need
end

-- Returns true while there is something to wait for
local function look(): boolean
	local s = state()
	local id = s and s:GetAttribute("Map")
	local ready = s == nil or id == nil or s:GetAttribute("MapReady") == true
	local house = workspace:FindFirstChild("House")
	if standing and (standing ~= house or not ready or (type(id) == "string" and id ~= Layout.map)) then
		standing = nil
		Collide.forget()
		for _, fn in leaves do
			task.spawn(fn)
		end
	end
	if type(id) == "string" and id ~= Layout.map and Layout.has(id) then
		Layout.use(id)
	end
	if not ready or house ~= arriving then
		arriving, readyAt = house, os.clock()
	end
	if standing then
		return false
	end
	if not house or not ready then
		return id ~= nil
	end
	if id ~= nil and house:GetAttribute("Map") ~= id then
		return true
	end
	if game:IsLoaded() and (complete(house, house:GetAttribute("Parts")) or os.clock() - readyAt > GIVE_UP) then
		standing = house
		Collide.forget()
		if not filming and not reading then
			tell()
		end
		for _, fn in arrivals do
			task.spawn(fn, house)
		end
		return false
	end
	return true
end

local function check()
	if waiting then
		return
	end
	if look() then
		waiting = true
		task.spawn(function()
			while look() do
				task.wait(LOOK)
			end
			waiting = false
		end)
	end
end

function Stage.begin()
	if begun then
		return
	end
	begun = true
	local s = state()
	if s then
		s:GetAttributeChangedSignal("Map"):Connect(check)
		s:GetAttributeChangedSignal("MapReady"):Connect(check)
	end
	workspace.ChildAdded:Connect(function(child)
		if child.Name == "House" then
			check()
		end
	end)
	workspace.ChildRemoved:Connect(function(child)
		if child == standing then
			check()
		end
	end)
	if not game:IsLoaded() then
		task.spawn(function()
			game.Loaded:Wait()
			check()
		end)
	end
	check()
end

-- A colour the house has by level of detail, for the map we are in: `mood` is what the map says instead of the house's `High`
function Stage.tone(tier: any, level: string, mood: Color3): Color3
	local own: Color3, full: Color3 = tier[level], tier.High
	if mood == full then
		return own
	end
	return Color3.new(
		math.clamp(mood.R * own.R / math.max(full.R, 0.01), 0, 1),
		math.clamp(mood.G * own.G / math.max(full.G, 0.01), 0, 1),
		math.clamp(mood.B * own.B / math.max(full.B, 0.01), 0, 1)
	)
end

-- What this map says of ambient and exposure at this level of detail
function Stage.dim(level: string): { ambient: Color3, exposure: number }
	local mood = Layout.Mood
	return if level == "Low" and mood.low then mood.low else mood
end

function Stage.house(): Instance?
	return standing
end

function Stage.onHouse(fn: (Instance) -> ())
	Stage.begin()
	table.insert(arrivals, fn)
	if standing then
		task.spawn(fn, standing)
	end
end

function Stage.onGone(fn: () -> ())
	table.insert(leaves, fn)
end

function Stage.follow(add: (Instance) -> (), gone: () -> ())
	Stage.onGone(gone)
	Stage.onHouse(function(house)
		house.DescendantAdded:Connect(function(d) -- goes with the house
			task.defer(function()
				if standing == house and d:IsDescendantOf(house) then
					add(d)
				end
			end)
		end)
		for _, d in house:GetDescendants() do
			add(d)
		end
	end)
end

return Stage
