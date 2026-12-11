--!strict
-- Arena moods, all local (Config.Moods): the server picks Day, Sunset or Night at each match start
-- (Match attribute Mood) and this tweens Lighting, its Atmosphere and Bloom to the preset. Day is
-- the active stadium look's lighting (Config.Looks, Shared/StadiumLook). Night
-- (and a little at Sunset, the preset's Accent) brightens the accents: the dimmed rib strips go
-- back to full colour, the goal glow lights get brighter and, on Medium and High only, a few
-- SpotLights shine from the floodlight lamps (Low gets no extra lights). The home menu, and a
-- player's first Config.FirstSession.DayMatches matches, always see Day (see firstMatches).
-- Golden Ball matches (Match attribute Golden): the ball turns gold with sparkles, locally.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local StadiumLook = require(Shared:WaitForChild("StadiumLook"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local M = Config.Moods
local player = Players.LocalPlayer

local Moods = {}

local current = ""
local accent = 0 -- shown accent 0..1
local accentFrom, accentTo, accentStart = 0, 0, 0
local accentConn: RBXScriptConnection? = nil
local tweens: { Tween } = {}

local ribs: { BasePart } = {}
local ribBase: { Color3 } = {}
local goalLights: { PointLight } = {}
local goalLightBase: { number } = {}
local floodSpots: { SpotLight } = {}
local floodFolder: Folder? = nil

-- Still in the first DayMatches matches? Reads the Player attribute MatchesPlayed when the server
-- sets it; until then the fallback is NewPlayer or Level <= 1 (no client-visible match count yet).
local function firstMatches(): boolean
	local FS = (Config :: any).FirstSession
	local limit = if type(FS) == "table" and type(FS.DayMatches) == "number" then FS.DayMatches else 3
	local played = player:GetAttribute("MatchesPlayed")
	if type(played) == "number" then
		return played < limit
	end
	local level = player:GetAttribute("Level")
	return player:GetAttribute("NewPlayer") == true or (type(level) == "number" and level <= 1)
end

local function wanted(match: Instance): string
	if Quality.inMenu() then
		return "Day"
	end
	if M.NewPlayerDay and firstMatches() then
		return "Day"
	end
	local mood = match:GetAttribute("Mood")
	if type(mood) == "string" and M.Presets[mood] then
		return mood
	end
	return "Day"
end

-- The rib strips' resting colour under the active look: what ArenaBuilder paints them (the look's
-- RibStrip colour, else the rib colour dimmed by RibStripDim).
local function ribRestColour(): Color3
	local look = StadiumLook.get()
	return look.Colors.RibStrip or Config.Colors.Rib:Lerp(Color3.new(0, 0, 0), Config.Stadium.RibStripDim)
end

-- Finds the accent parts and lights. Base values (rib strip colour, goal light brightness) are read
-- off the instances, which must show no accent then; with fromLook they come from the active look
-- and Config instead: after a live look switch the instances may still wear our own accent or the
-- old look's colour.
local function collectAccents(arena: Instance, fromLook: boolean?)
	table.clear(ribs)
	table.clear(ribBase)
	table.clear(goalLights)
	table.clear(goalLightBase)
	local lamps: { BasePart } = {}
	local rest = ribRestColour()
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "RibStrip" then
				table.insert(ribs, d)
				table.insert(ribBase, if fromLook then rest else d.Color)
			elseif d.Name == "FloodlightLamps" then
				table.insert(lamps, d)
			end
		elseif d:IsA("PointLight") and d.Name == "GoalLight" then
			table.insert(goalLights, d)
			table.insert(goalLightBase, if fromLook then Config.Goal.LightBrightness else d.Brightness)
		end
	end
	-- floodlight spots: a few local lights, made once, off until Night on Medium and High
	local old = floodFolder
	if old then
		old:Destroy()
	end
	table.clear(floodSpots)
	local folder = Instance.new("Folder")
	folder.Name = "MoodLights"
	local step = math.max(1, math.floor(#lamps / math.max(1, M.FloodLights)))
	local i = 1
	while i <= #lamps and #floodSpots < M.FloodLights do
		local lamp = lamps[i]
		local p = Instance.new("Part")
		p.Name = "FloodSpot"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Transparency = 1
		p.Size = Vector3.one
		p.CFrame = CFrame.lookAt(lamp.Position, Config.Arena.Origin)
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Color = M.FloodColor
		spot.Range = M.FloodRange
		spot.Angle = M.FloodAngle
		spot.Brightness = 0
		spot.Shadows = false
		spot.Enabled = false
		spot.Parent = p
		p.Parent = folder
		table.insert(floodSpots, spot)
		i += step
	end
	folder.Parent = Workspace
	floodFolder = folder
end

local function applyAccent(a: number)
	accent = a
	local full = StadiumLook.color(StadiumLook.get(), "Rib") -- the active look's rib colour
	local k = math.clamp(a * M.RibBoost, 0, 1)
	for i, p in ribs do
		p.Color = ribBase[i]:Lerp(full, k)
	end
	for i, l in goalLights do
		l.Brightness = goalLightBase[i] * (1 + (M.GoalLightBoost - 1) * a)
	end
	local lights = Quality.level() > 1 and a > 0.5
	for _, s in floodSpots do
		s.Enabled = lights
		s.Brightness = if lights then M.FloodBrightness * a else 0
	end
end

-- Post effects by graphics tier (Config.Quality): no Bloom on Low, SunRays on High only. The
-- ColorCorrection grade stays on every tier (it is the look, and it is cheap).
local function applyPostTier()
	local tier = Quality.get()
	local bloom = Lighting:FindFirstChild("Bloom")
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Enabled = tier.Bloom
	end
	local rays = Lighting:FindFirstChild("SunRays")
	if rays and rays:IsA("SunRaysEffect") then
		rays.Enabled = tier.SunRays
	end
end

local function tweenAccent(to: number, time: number)
	accentFrom, accentTo, accentStart = accent, to, os.clock()
	if accentConn then
		return
	end
	accentConn = RunService.Heartbeat:Connect(function()
		local k = math.clamp((os.clock() - accentStart) / math.max(time, 1e-3), 0, 1)
		applyAccent(accentFrom + (accentTo - accentFrom) * k)
		if k >= 1 then
			local c = accentConn
			if c then
				c:Disconnect()
			end
			accentConn = nil
		end
	end)
end

local function play(inst: Instance?, goal: { [string]: any }, info: TweenInfo)
	if inst then
		local tw = TweenService:Create(inst, info, goal)
		table.insert(tweens, tw)
		tw:Play()
	end
end

local function apply(name: string, instant: boolean)
	if name == current then
		return
	end
	current = name
	-- Day is the active stadium look's own lighting (Config.Looks); with the default look that is
	-- M.Presets.Day unchanged
	local P: { [string]: any }? = if name == "Day" then StadiumLook.dayPreset() else (M.Presets :: { [string]: any })[name]
	if not P then
		return
	end
	for _, tw in tweens do
		tw:Cancel()
	end
	table.clear(tweens)
	local time = if instant then 0 else M.TweenTime
	local info = TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	play(Lighting, {
		ClockTime = P.ClockTime,
		Brightness = P.Brightness,
		Ambient = P.Ambient,
		OutdoorAmbient = P.OutdoorAmbient,
		ColorShift_Top = P.ColorShift_Top,
		ExposureCompensation = P.ExposureCompensation,
	}, info)
	play(Lighting:FindFirstChildOfClass("Atmosphere"), {
		Density = P.AtmosphereDensity,
		Color = P.AtmosphereColor,
		Decay = P.AtmosphereDecay,
		Haze = P.AtmosphereHaze,
	}, info)
	play(Lighting:FindFirstChildOfClass("BloomEffect"), {
		Intensity = P.BloomIntensity,
		Threshold = P.BloomThreshold,
	}, info)
	-- the look's painted skybox is a daytime sky: Sunset and Night get Roblox's sky and clouds back
	StadiumLook.applySky(StadiumLook.get(), name == "Day")
	tweenAccent(P.Accent or 0, time)
end

----------------------------------------------------------------------------------------------------
-- Golden Ball look
----------------------------------------------------------------------------------------------------

local goldBall: Model? = nil
local goldSaved: { [BasePart]: { Color3 | Enum.Material | number } } = {}
local goldSparkles: ParticleEmitter? = nil
local goldLooks: { [SurfaceAppearance]: BasePart } = {} -- PBR looks lifted off while gilded

local function ungild()
	for p, v in goldSaved do
		if p.Parent then
			p.Color = v[1] :: Color3
			p.Material = v[2] :: Enum.Material
			p.Reflectance = v[3] :: number
		end
	end
	table.clear(goldSaved)
	for look, p in goldLooks do
		if p.Parent then
			look.Parent = p
		else
			look:Destroy()
		end
	end
	table.clear(goldLooks)
	local s = goldSparkles
	if s then
		s:Destroy()
	end
	goldSparkles = nil
	goldBall = nil
end

local function gild(ball: Model)
	if goldBall == ball then
		return
	end
	ungild()
	goldBall = ball
	local G = M.Golden
	for _, p in ball:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			goldSaved[p] = { p.Color, p.Material, p.Reflectance }
			p.Color = G.Color
			p.Material = G.Material
			p.Reflectance = G.Reflectance
			-- a PBR SurfaceAppearance (v3 ball) would hide the metal; lift it off until ungild
			local look = p:FindFirstChildOfClass("SurfaceAppearance")
			if look then
				goldLooks[look] = p
				look.Parent = nil
			end
		end
	end
	local root = ball:FindFirstChild("Root")
	if root and root:IsA("BasePart") then
		local e = Instance.new("ParticleEmitter")
		e.Name = "GoldenSparkles"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.new(1, 1, 1), G.Color)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Rate = math.max(1, G.Sparkles * Quality.scale())
		e.Lifetime = NumberRange.new(0.5, 0.9)
		e.Speed = NumberRange.new(0.5, 2)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0) })
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.Parent = root
		goldSparkles = e
	end
end

local function updateGolden(match: Instance)
	local arena = Workspace:FindFirstChild("Arena")
	local ball = arena and arena:FindFirstChild("Ball")
	if match:GetAttribute("Golden") == true and ball and ball:IsA("Model") then
		gild(ball)
	elseif goldBall then
		ungild()
	end
end

function Moods.start()
	local match = ReplicatedStorage:WaitForChild("Match")
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		-- the arena streams in: collect once everything has loaded, and pick up late accents
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		collectAccents(arena)
		accent = 0
		apply(wanted(match), true)
		local recollect = false
		arena.DescendantAdded:Connect(function(d: Instance)
			local accentPart = d:IsA("BasePart") and (d.Name == "RibStrip" or d.Name == "FloodlightLamps")
			local light = d:IsA("PointLight") and d.Name == "GoalLight"
			if (accentPart or light) and not recollect then
				-- batch a streamed-in burst into one re-collect
				recollect = true
				task.delay(0.5, function()
					recollect = false
					-- base colours are read with the accent off, then the current accent goes back on
					local a = accent
					applyAccent(0)
					collectAccents(arena)
					applyAccent(a)
				end)
			end
		end)
		local function refresh()
			apply(wanted(match), false)
		end
		match:GetAttributeChangedSignal("Mood"):Connect(refresh)
		player:GetAttributeChangedSignal("InMatch"):Connect(refresh)
		player:GetAttributeChangedSignal("NewPlayer"):Connect(refresh)
		player:GetAttributeChangedSignal("MatchesPlayed"):Connect(refresh)
		player:GetAttributeChangedSignal("Level"):Connect(refresh)
		applyPostTier()
		Quality.changed(function()
			applyAccent(accent)
			applyPostTier()
		end)
		-- Studio only: the stadium look was switched (Workspace attribute "Look"). Tell the server
		-- (it repaints the arena and sets Lighting for everyone), then put the mood back on top,
		-- again once the server's Lighting values have arrived.
		StadiumLook.changed(function(name: string)
			Net.get(Net.Meta.SetLook):FireServer(name)
			local function again()
				-- the server repaints the rib strips for the new look. Base values are taken from
				-- the look (not read off the parts, and without first writing the old base colours
				-- back over the server's new ones), then the accent goes back on top
				local a = accent
				collectAccents(arena, true)
				applyAccent(a)
				current = ""
				apply(wanted(match), true)
			end
			again()
			task.delay(0.75, again)
		end)
		-- the menu stage reports itself to Quality without a signal: look again now and then
		while true do
			task.wait(1)
			refresh()
			updateGolden(match)
		end
	end)
	match:GetAttributeChangedSignal("Golden"):Connect(function()
		updateGolden(match)
	end)
end

return Moods
