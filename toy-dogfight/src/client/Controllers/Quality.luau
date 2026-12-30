--!strict
-- How much detail this device gets. Starts from the kind of device, then follows the frame rate slowly enough
-- that it never flickers. A choice in Settings wins over all of it.
--
-- Quality.level(): "Low" | "Medium" | "High"
-- Quality.onChange(fn): () -> ()      fn(level); returns a function that stops it
-- Quality.relight()                   the light of the map we are in, now
-- Quality.pick(tier)                  tier[level]
-- Quality.shake(): number             1, or 0 with reduced shake: multiply camera kicks by it
-- Quality.flash(): boolean            false with reduced shake (or a ReduceFlash setting): no white flashes
-- Quality.device(): "phone" | "console" | "computer" ; Quality.fps(): number
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Effects = require(ReplicatedStorage.Shared.Config.Effects)
local Q = Effects.Quality
local House = require(ReplicatedStorage.Shared.Maps.House)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Lighten = require(script.Parent.Parent.Lighten)
local Stage = require(script.Parent.Parent.Stage)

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
local fps = 60

local clock, frames, sum = 0, 0, 0
local slowFor, fastFor = 0, 0
local blockedUntil: { [number]: number } = {}
local blockTime: { [number]: number } = {}
local settingTimer = 0
local before: number? = nil -- frames a second before the last step down; nil once we know what it was worth
local floor = 0 -- a device that is held at 30, whatever we draw, is not slow; forgotten after a while, on another map and after a film
local floorUntil, floorFor = 0, 0
local filmed = false
local droppedAt = 0
local lighter = false -- parts of the map may be out of sight now
local calm = false
local steady = false
local owed, owedAll = false, false -- light of the map that a film kept us from setting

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

-- What the map's Mood says about these, by thing and property
local MOOD: { [string]: { [string]: string } } = {
	Lighting = { EnvironmentSpecularScale = "specular" },
	Atmosphere = { Density = "fog", Haze = "haze" },
	HouseGrade = { Contrast = "contrast", Saturation = "saturation" },
	HouseBloom = { Intensity = "bloom" },
}
-- The house's numbers, which the place file has too; Low puts others in their place. From its Mood, not from Lighting:
-- whoever joins during a mission finds another map's light there
local placed: { [string]: { [string]: number } } = {}
local function setAir()
	local low = Quality.level() == "Low"
	for name, values in Q.low do
		local thing: any = if name == "Lighting" then Lighting else Lighting:FindFirstChild(name)
		if thing then
			local own = placed[name]
			if not own then
				own = {}
				local home: any = House.Mood
				for key in values do
					local field = MOOD[name] and MOOD[name][key]
					own[key] = field and home[field] or thing[key]
				end
				placed[name] = own
			end
			local mood: any = Layout.Mood
			for key, value in values do
				local field = MOOD[name] and MOOD[name][key]
				local wanted = field and mood[field]
				if type(wanted) == "number" and Layout.map ~= "House" then
					thing[key] = wanted -- a map with its own air keeps it at every level
				else
					thing[key] = if low then value else own[key]
				end
			end
		end
	end
end

local function setSun()
	if Stage.filming() then -- the light is the film's, every frame: ours would flash up for one
		owed = true
		return
	end
	owed = false
	setAir()
	local mood = Layout.Mood
	Lighting.Brightness = mood.brightness * Quality.pick(Q.brightness)
	Lighting.ExposureCompensation = Stage.dim(Quality.level()).exposure + Quality.pick(Q.exposure)
	Lighting.EnvironmentDiffuseScale = mood.sky * Quality.pick(Q.sky)
	Lighting.OutdoorAmbient = Stage.tone(Q.outdoor, Quality.level(), mood.outdoor) -- Ambient itself belongs to Effects, which tints it by room
	Lighting.ColorShift_Top = mood.sun or Color3.new()
	local rays = Lighting:FindFirstChild("HouseRays")
	if rays and rays:IsA("SunRaysEffect") then
		rays.Enabled = Quality.pick(Q.rays)
	end
end

-- All of this map's light, after the menu had its own
function Quality.relight()
	if Stage.filming() then
		owedAll = true
		return
	end
	owedAll = false
	Lighting.ClockTime = Layout.Mood.clock
	Lighting.Ambient = Stage.tone(Q.ambient, Quality.level(), Stage.dim(Quality.level()).ambient)
	setSun()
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

local function held(at: number): boolean
	return math.abs(at - Q.cap) <= Q.near
end

local function forget()
	floor, before = 0, nil
	slowFor, fastFor = 0, 0
end

local function judge(seconds: number)
	if clock >= floorUntil then
		floor = 0
	end
	local film = Stage.filming()
	local least = if film then table.find(ORDER, Q.filmLeast) or 1 else 1
	if before and clock >= droppedAt + Q.settle then
		if held(before) and held(fps) and index < #ORDER then -- as fast as before, and just what a limit allows
			floor = fps * 0.9
			floorFor = math.max(floorFor * 2, Q.floorFor) -- the next look whether that is still so comes later each time
			floorUntil = clock + floorFor
			index += 1
			blockedUntil[index] = nil
		else
			floorFor = 0
		end
		before = nil
	end
	if fps < math.min(if film then Q.dropSoon else Q.drop[device], if floor > 0 then floor else math.huge) then
		slowFor += seconds
		fastFor = 0
	elseif fps >= Q.raise[device] then
		fastFor += seconds
		slowFor = 0
	else
		slowFor, fastFor = 0, 0
	end
	local patience = if clock < Q.soon and fps < Q.dropSoon then Q.window else Q.dropFor -- the first film must not stutter
	if slowFor >= patience and index > least then
		-- this level was too much: wait before trying it again, longer each time
		if clock < Q.soon then
			blockedUntil[index] = clock -- perhaps it was only the loading: back up as soon as it runs well
		else
			blockTime[index] = if blockTime[index] then blockTime[index] * 2 else Q.retry
			blockedUntil[index] = clock + blockTime[index]
		end
		index -= 1
		before, droppedAt = fps, clock
		slowFor, fastFor = 0, 0
	elseif film and index <= least then
		slowFor = 0 -- as low as a film may go: what it costs says nothing about flying
	elseif fastFor >= Q.raiseFor and index < #ORDER and clock >= (blockedUntil[index + 1] or 0) then
		index += 1
		slowFor, fastFor = 0, 0
	end
end

local function step(dt: number)
	clock += dt
	if (owed or owedAll) and not Stage.filming() then
		if owedAll then
			Quality.relight()
		else
			setSun()
		end
	end
	settingTimer -= dt
	if settingTimer <= 0 then
		settingTimer = 0.5
		readSettings()
		apply()
	end
	local film = Stage.filming()
	if filmed and not film then
		forget()
	end
	filmed = film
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

-- After whoever moves the camera, and before the picture is drawn: also when it has jumped to another room
local function lighten()
	-- in Studio the attribute NoLighten of workspace shows all: to compare the frame rate
	if Stage.filming() or (RunService:IsStudio() and workspace:GetAttribute("NoLighten") == true) then
		if lighter then -- a film looks at the house from everywhere, and hides things in it itself
			lighter = false
			Lighten.pause()
		end
	elseif Stage.house() then
		local camera = workspace.CurrentCamera
		if camera and camera.CFrame.Position.Y < Q.lighten.high then -- (the hangar is far above every map)
			lighter = true
			Lighten.look(camera.CFrame.Position, Quality.level())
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
end

function Quality.start(c: any)
	ctx = c
	readSettings()
	apply()
	RunService.RenderStepped:Connect(step)
	RunService:BindToRenderStep("Lighten", Enum.RenderPriority.Last.Value + 2, lighten)
	Stage.follow(addLamp, function()
		table.clear(lampShadows)
	end)
	Stage.onGone(function()
		Lighten.set(nil)
		forget()
	end)
	Stage.onHouse(function(house)
		Lighten.set(house)
		setSun() -- the server has just set the light of this map, for High
	end)
end

return Quality
