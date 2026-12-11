--!strict
-- Stadium looks (Config.Looks): which one is active, and how to put its sky side on screen
-- (Lighting, post effects, Atmosphere, Sky, clouds, terrain water). The arena's colours, materials
-- and extra parts are ArenaBuilder.applyLook (server); the crowd tint is the Crowd controller.
--
-- The active look is Config.Look. In Studio only, the Workspace attribute "Look" overrides it, so
-- looks can be compared live for screenshots:
--     workspace:SetAttribute("Look", "Trailer")
-- from the command bar (server or client view; a client-side change is passed to the server over
-- the SetLook remote, which live servers ignore). Outside Studio the attribute is never read.
--
-- With the default look ("Current") selected at startup nothing here runs: the place file's
-- Lighting (default.project.json) is the look.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent:WaitForChild("Config"))

local StadiumLook = {}

StadiumLook.Attribute = "Look"
StadiumLook.Default = "Current"

local studio = RunService:IsStudio()

function StadiumLook.isStudio(): boolean
	return studio
end

-- True for a name in Config.Looks.
function StadiumLook.valid(name: any): boolean
	return type(name) == "string" and Config.Looks[name] ~= nil
end

-- Name of the active look.
function StadiumLook.name(): string
	if studio then
		local v = Workspace:GetAttribute(StadiumLook.Attribute)
		if StadiumLook.valid(v) then
			return v :: string
		end
	end
	return if StadiumLook.valid(Config.Look) then Config.Look else StadiumLook.Default
end

function StadiumLook.get(): Config.Look
	return Config.Looks[StadiumLook.name()]
end

-- True while the game is exactly as shipped (nothing needs applying).
function StadiumLook.isDefault(): boolean
	return StadiumLook.name() == StadiumLook.Default
end

-- A Config.Colors key in the active look (the look's override, else Config.Colors, else fallback).
function StadiumLook.color(look: Config.Look, key: string, fallback: Color3?): Color3
	local c = look.Colors[key]
	if c then
		return c
	end
	local base = (Config.Colors :: any)[key]
	if typeof(base) == "Color3" then
		return base
	end
	return fallback or Color3.new(1, 1, 1)
end

-- Studio only: fn(name) whenever the Workspace attribute changes to another valid look.
function StadiumLook.changed(fn: (string) -> ())
	if not studio then
		return
	end
	local last = StadiumLook.name()
	Workspace:GetAttributeChangedSignal(StadiumLook.Attribute):Connect(function()
		local now = StadiumLook.name()
		if now ~= last then
			last = now
			fn(now)
		end
	end)
end

local function setAll(inst: Instance?, props: { [string]: any })
	if not inst then
		return
	end
	for k, v in props do
		local ok, err = pcall(function()
			(inst :: any)[k] = v
		end)
		if not ok then
			warn(`StadiumLook: {inst:GetFullName()}.{k}: {err}`)
		end
	end
end

local SKY_FACES = { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" }
-- Roblox's own sky textures, for when the painted skybox is not shown. The place file's Sky
-- (default.project.json) sets no faces, so these are its baseline. They are written out here and
-- never read back from the instance: a Sky that already wears the painted faces would otherwise
-- be remembered as "the default" and Sunset / Night would restore the day skybox.
local DEFAULT_SKY: { [string]: string } = {
	Bk = "rbxasset://textures/sky/sky512_bk.tex",
	Dn = "rbxasset://textures/sky/sky512_dn.tex",
	Ft = "rbxasset://textures/sky/sky512_ft.tex",
	Lf = "rbxasset://textures/sky/sky512_lf.tex",
	Rt = "rbxasset://textures/sky/sky512_rt.tex",
	Up = "rbxasset://textures/sky/sky512_up.tex",
}

-- True when the look wants the painted skybox and all six faces are uploaded (Config.Textures.Sky*).
function StadiumLook.hasSkybox(look: Config.Look): boolean
	if not look.Skybox then
		return false
	end
	for _, face in SKY_FACES do
		if Config.texture("Sky" .. face, "") == "" then
			return false
		end
	end
	return true
end

-- The sky for the look. The painted skybox is a daytime sky, so it shows only while `day` is true
-- (Moods passes false for Sunset and Night); it replaces the moving clouds, which would double up
-- with the painted ones. Otherwise Roblox's default sky and the clouds are put back.
-- Clients only (Moods calls it on every mood change): the server never touches the skybox faces or
-- the clouds' Enabled, so nothing painted replicates and each client's mood decides its own sky.
function StadiumLook.applySky(look: Config.Look, day: boolean)
	if not RunService:IsClient() then
		return
	end
	local painted = day and StadiumLook.hasSkybox(look)
	local sky = Lighting:FindFirstChild("Sky")
	if sky and sky:IsA("Sky") then
		for _, face in SKY_FACES do
			local id = if painted then Config.texture("Sky" .. face, "") else DEFAULT_SKY[face]
			local prop = "Skybox" .. face
			if (sky :: any)[prop] ~= id then
				(sky :: any)[prop] = id
			end
		end
	end
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Enabled = not painted
	end
end

-- Lighting, its Atmosphere, Sky and post effects (the instances default.project.json makes, by name).
-- The skybox faces are not part of this (see applySky: each client's Moods puts them on).
function StadiumLook.applyLighting(look: Config.Look)
	setAll(Lighting, look.Lighting)
	setAll(Lighting:FindFirstChild("Atmosphere"), look.Atmosphere)
	setAll(Lighting:FindFirstChild("Sky"), look.Sky)
	setAll(Lighting:FindFirstChild("Bloom"), look.Bloom)
	setAll(Lighting:FindFirstChild("ColorCorrection"), look.ColorCorrection)
	setAll(Lighting:FindFirstChild("SunRays"), look.SunRays)
end

-- Terrain water and the clouds.
function StadiumLook.applyWater(look: Config.Look)
	local terrain = Workspace.Terrain
	local W = look.Water
	terrain.WaterColor = W.Color
	terrain.WaterTransparency = W.Transparency
	terrain.WaterReflectance = W.Reflectance
	terrain.WaterWaveSize = W.WaveSize
	terrain.WaterWaveSpeed = W.WaveSpeed
	setAll(terrain:FindFirstChildOfClass("Clouds"), look.Clouds)
end

-- The Day mood under the active look, in Config.Moods.Presets' shape (Moods tweens to it). With
-- the default look this is Config.Moods.Presets.Day itself.
function StadiumLook.dayPreset(): { [string]: any }
	local day = Config.Moods.Presets.Day :: { [string]: any }
	if StadiumLook.isDefault() then
		return day
	end
	local look = StadiumLook.get()
	local L, At, B = look.Lighting, look.Atmosphere, look.Bloom
	local function pick(v: any, default: any): any
		return if v ~= nil then v else default
	end
	return {
		ClockTime = pick(L.ClockTime, day.ClockTime),
		Brightness = pick(L.Brightness, day.Brightness),
		Ambient = pick(L.Ambient, day.Ambient),
		OutdoorAmbient = pick(L.OutdoorAmbient, day.OutdoorAmbient),
		ColorShift_Top = pick(L.ColorShift_Top, day.ColorShift_Top),
		ExposureCompensation = pick(L.ExposureCompensation, day.ExposureCompensation),
		AtmosphereDensity = pick(At.Density, day.AtmosphereDensity),
		AtmosphereColor = pick(At.Color, day.AtmosphereColor),
		AtmosphereDecay = pick(At.Decay, day.AtmosphereDecay),
		AtmosphereHaze = pick(At.Haze, day.AtmosphereHaze),
		BloomIntensity = pick(B.Intensity, day.BloomIntensity),
		BloomThreshold = pick(B.Threshold, day.BloomThreshold),
		Accent = day.Accent,
	}
end

return StadiumLook
