--!strict
-- How much detail this device gets. Starts from the kind of device, then follows the frame rate slowly enough
-- that it never flickers. A choice in Settings wins over all of it.
--
-- Quality.level(): "Low" | "Medium" | "High"
-- Quality.onChange(fn): () -> ()      fn(level); returns a function that stops it
-- Quality.pick(tier)                  tier[level]
-- Quality.shake(): number             1, or 0 with reduced shake: multiply camera kicks by it
-- Quality.flash(): boolean            false with reduced shake (or a ReduceFlash setting): no white flashes
-- Quality.dim(share)                  Effects only: share of the daylight left. Lighting.Brightness is written nowhere else
-- Quality.device(): "phone" | "console" | "computer" ; Quality.fps(): number
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Effects = require(ReplicatedStorage.Shared.Config.Effects)
local Q = Effects.Quality

export type Level = Effects.Level
local ORDER: { Level } = { "Low", "Medium", "High" }

local Quality = {}

local ctx: any = nil
local device = "computer"
local index = 3 -- what the frame rate allows
local manual: number? = nil
local shown = 0 -- last level told to everyone
local listeners: { [number]: (Level) -> () } = {}
local nextListener = 0
local lampShadows: { [Light]: boolean } = {} -- house lights that were built to cast shadows
local sun = 1
local fps = 60

local clock, frames, sum = 0, 0, 0
local slowFor, fastFor = 0, 0
local blockedUntil: { [number]: number } = {}
local blockTime: { [number]: number } = {}
local settingTimer = 0
local calm = false
local steady = false
local daylight = 1

function Quality.level(): Level
	return ORDER[manual or index]
end

function Quality.pick<T>(tier: Effects.Tier<T>): T
	return (tier :: any)[Quality.level()]
end

function Quality.shake(): number
	return if calm then 0 else 1
end

function Quality.flash(): boolean
	return not (calm or steady)
end

local function setSun()
	Lighting.Brightness = sun * Quality.pick(Q.brightness) * daylight
end

function Quality.dim(share: number)
	if share ~= daylight then
		daylight = share
		setSun()
	end
end

function Quality.device(): string
	return device
end

function Quality.fps(): number
	return fps
end

function Quality.onChange(fn: (Level) -> ()): () -> ()
	nextListener += 1
	local id = nextListener
	listeners[id] = fn
	return function()
		listeners[id] = nil
	end
end

local function apply()
	local now = manual or index
	if now == shown then
		return
	end
	shown = now
	Lighting.GlobalShadows = Quality.pick(Q.globalShadows)
	setSun()
	local lamps = Quality.pick(Q.lampShadows)
	for light in lampShadows do
		light.Shadows = lamps
	end
	for _, fn in listeners do
		fn(Quality.level())
	end
end

local function detect(): string
	if GuiService:IsTenFootInterface() then
		return "console"
	elseif UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return "phone"
	end
	return "computer"
end

local function readSettings()
	local settings = ctx and ctx.Settings
	if not settings or not settings.get then
		return
	end
	local wanted = table.find(ORDER, settings.get(Effects.Settings.quality)) :: number?
	if wanted ~= manual then
		manual = wanted
		slowFor, fastFor = 0, 0
	end
	calm = settings.get(Effects.Settings.reducedShake) == true
	steady = settings.get(Effects.Settings.reducedFlash) == true
end

local function judge(seconds: number)
	if fps < Q.drop[device] then
		slowFor += seconds
		fastFor = 0
	elseif fps >= Q.raise[device] then
		fastFor += seconds
		slowFor = 0
	else
		slowFor, fastFor = 0, 0
	end
	if slowFor >= Q.dropFor and index > 1 then
		-- this level was too much: wait before trying it again, longer each time
		blockTime[index] = if blockTime[index] then blockTime[index] * 2 else Q.retry
		blockedUntil[index] = clock + blockTime[index]
		index -= 1
		slowFor, fastFor = 0, 0
	elseif fastFor >= Q.raiseFor and index < #ORDER and clock >= (blockedUntil[index + 1] or 0) then
		index += 1
		slowFor, fastFor = 0, 0
	end
end

local function step(dt: number)
	clock += dt
	settingTimer -= dt
	if settingTimer <= 0 then
		settingTimer = 0.5
		readSettings()
		apply()
	end
	if clock < Q.grace or dt > Q.hitch then
		return
	end
	frames += 1
	sum += dt
	if sum >= Q.window then
		fps = frames / sum
		local seconds = sum
		frames, sum = 0, 0
		if not manual then
			judge(seconds)
			apply()
		end
	end
end

local function addLamp(d: Instance)
	if d:IsA("Light") and d.Shadows then
		lampShadows[d] = true
		d.Shadows = Quality.pick(Q.lampShadows)
	end
end

function Quality.init(c: any)
	ctx = c
	device = detect()
	index = table.find(ORDER, Q.start[device]) or 2
	sun = Lighting.Brightness
end

function Quality.start(c: any)
	ctx = c
	readSettings()
	apply()
	RunService.RenderStepped:Connect(step)
	task.spawn(function()
		if not game:IsLoaded() then
			game.Loaded:Wait() -- models must arrive whole
		end
		local house = workspace:WaitForChild("House")
		house.DescendantAdded:Connect(addLamp)
		for _, d in house:GetDescendants() do
			addLamp(d)
		end
	end)
end

return Quality
