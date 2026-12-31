--!strict
-- Builds the map that is on into workspace.House: the house itself, or server/Maps/<Id>. See docs/OPS.md 7.
--   HouseBuilder.onStand(fn) -> now and after every change, once the map can be flown through
--   HouseBuilder.stale()   -> the house stands with plain parts whose meshes have come since; HouseBuilder.again() builds it once more
--   HouseBuilder.use(id)   -> clears the old one away, changes Layout, builds the new one, sets the light
-- MatchState attributes: Map = id; MapReady = the folder is complete; MapParts = how many parts it has.
-- Names other systems use: "FanBlades" and "FrontDoor" (models, pivot on the axle / hinge), "KettleSpout" and "KettleLid",
-- "Fort_<room>" (the solid box of a base), "RainOutside", "FireEmbers". Tag HouseLight: see tagLights. Anything with the attribute RoomLight = <room id> may be tinted.
local Lighting = game:GetService("Lighting")

local House = script.Parent.Parent.House
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(ReplicatedStorage.Shared.Layout)
local Collide = require(ReplicatedStorage.Shared.Collide)
local Types = require(ReplicatedStorage.Shared.Types)
local Soft = require(ReplicatedStorage.Shared.Soft)
local MeshKit = require(ReplicatedStorage.Shared.MeshKit)
local Sculpt = require(ReplicatedStorage.Shared.Sculpt)
local MeshOrder = require(ReplicatedStorage.Shared.Config.MeshOrder)
local Places = require(ReplicatedStorage.Shared.Config.Places)
local Kit = require(House.Kit)
local Shell = require(House.Shell)
local Garden = require(House.Garden)
local Railway = require(House.Railway)
local Kitchen = require(House.Kitchen)
local Hall = require(House.Hall)
local Living = require(House.Living)
local Secrets = require(House.Secrets)
local Mess = require(House.Mess)

local HouseBuilder = {}

local function section(folder: Folder, name: string, room: string): Kit.Kit
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = folder
	return Kit.new(f, room)
end

-- Everything that lights the house or shows daylight gets the tag HouseLight, so a client can dim or recolour it
-- (blackout, golden room). Attributes: Room = room id; Kind = Lamp (a Light), Fire (a Light), Glow (neon part) or
-- Window (glass part); BaseColor and, for lights, BaseBrightness = what to go back to when no tint is running.
-- Left out, because they should stay lit in the dark: the train and the glow stars.
local function roomAt(p: Vector3): string
	local best, near = "", math.huge
	for _, r in Layout.Rooms do
		local gap = Vector3.new(math.max(r.min.X - p.X, p.X - r.max.X, 0), 0, math.max(r.min.Z - p.Z, p.Z - r.max.Z, 0)).Magnitude
		if gap < near then
			best, near = r.id, gap
		end
	end
	return best
end

local function tagLights(house: Folder)
	for _, d in house:GetDescendants() do
		local kind: string? = nil
		local part: BasePart? = nil
		if d:IsA("Light") then
			kind = if d.Name == "FireLight" then "Fire" else "Lamp"
			part = d.Parent :: BasePart
			d:SetAttribute("BaseColor", d.Color)
			d:SetAttribute("BaseBrightness", d.Brightness)
		elseif d:IsA("BasePart") and d.Name ~= "GlowStar" and not d:FindFirstAncestor("Outside") then
			kind = if d.Material == Enum.Material.Neon
				then "Glow"
				elseif d.Name == "Glass" and math.max(d.Size.X, d.Size.Z) > 30 then "Window"
				else nil
			part = d
			if kind then
				d:SetAttribute("BaseColor", d.Color)
			end
		end
		if kind and part then
			d:SetAttribute("Room", roomAt(part.CFrame.Position))
			d:SetAttribute("Kind", kind)
			d:AddTag("HouseLight")
		end
	end
end

-- Shadows cost the most on phones, so only things whose shadow somebody can see have one: nothing small above 100 studs (the
-- slabs that keep the sun out stay), nothing shorter than 10 studs unless it stands on the kitchen table or a sunny sill.
local function thinShadows(house: Folder)
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local p, size = d.CFrame.Position, d.Size
			local long = math.max(size.X, size.Y, size.Z)
			if d:FindFirstAncestor("Outside") then
				d.CastShadow = long >= 2
				continue
			end
			local table_ = p.X > -272 and p.X < -138 and p.Z > -13 and p.Z < 41 and p.Y > 28 and p.Y < 60
			local sill = p.Z > 84 and p.Y > 28 and p.Y < 70
			if (p.Y > 100 and long < 60) or (long < 10 and not table_ and not sill) or long < 2 then
				d.CastShadow = false
			end
		end
	end
end

-- Each base is solid: an invisible box, the client draws the fort inside it. A soft lamp in front keeps it easy to see.
local function forts(house: Folder)
	for _, base in Layout.Bases do
		local k = section(house, "Fort" .. base.room, base.room)
		local clear: Kit.Look = { c = Color3.new(1, 1, 1), m = Enum.Material.SmoothPlastic, t = 1 }
		k:box(base.half * 2, base.cf, clear, { q = true, shadow = false, name = "Fort_" .. base.room })
		local spot = k:box(Vector3.one * 0.4, base.cf * CFrame.new(0, 16, -base.half.Z - 14), clear, { shadow = false, name = "FortLight" })
		k:lamp(spot, 46, 0.9, Color3.fromRGB(255, 236, 206))
	end
end

local function buildHouse(): Folder
	local house = Instance.new("Folder")
	Shell.build(section(house, "Shell", "None"))
	Garden.build(section(house, "Outside", "None"))
	Kitchen.build(section(house, "Kitchen", "Kitchen"))
	Hall.build(section(house, "Hallway", "Hallway"))
	Living.build(section(house, "Living", "Living"))
	Secrets.build(section(house, "Secrets", "None"))
	Mess.build(section(house, "Mess", "None"))
	Sculpt.cast(house, "House")
	Soft.folder(house)
	forts(house)
	tagLights(house)
	thinShadows(house)
	local rails = section(house, "Railway", "None")
	Railway.build(rails)
	Sculpt.cast(house, "House")
	Soft.folder(rails.parent)
	return house
end

-- The folder of the map Layout has now, not yet in the world.
function HouseBuilder.build(): Folder
	local house: Folder
	if Layout.map == "House" then
		house = buildHouse()
	else
		local maps = script.Parent.Parent:FindFirstChild("Maps")
		local module = maps and maps:FindFirstChild(Layout.map)
		assert(module, "no server/Maps/" .. Layout.map)
		house = (require :: any)(module).build()
		Sculpt.cast(house, Layout.map)
		Soft.folder(house)
		forts(house)
		tagLights(house)
	end
	house.Name = "House"
	house:SetAttribute("Map", Layout.map)
	return house
end

local function setMood(m: Types.Mood)
	local base = require(ReplicatedStorage.Shared.Maps.House).Mood
	Lighting.ClockTime = m.clock
	Lighting.GeographicLatitude = m.latitude
	Lighting.Ambient = m.ambient
	Lighting.OutdoorAmbient = m.outdoor
	Lighting.Brightness = m.brightness
	Lighting.ExposureCompensation = m.exposure
	Lighting.EnvironmentDiffuseScale = m.sky
	Lighting.EnvironmentSpecularScale = m.specular or base.specular :: number
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density = m.fog
		air.Haze = m.haze or base.haze :: number
		air.Color = m.fogColor or base.fogColor :: Color3
	end
	local grade = Lighting:FindFirstChild("HouseGrade")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.TintColor = m.tint
		grade.Contrast = m.contrast or base.contrast :: number
		grade.Saturation = m.saturation or base.saturation :: number
	end
	local bloom = Lighting:FindFirstChild("HouseBloom")
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Intensity = m.bloom
	end
end

-- The house's windows face +Z. Roblox tilts the noon sun by latitude; pick the tilt that shines in through them.
local function aimSun()
	local ok = pcall(function()
		if Lighting:GetSunDirection().Z < 0.3 then
			Lighting.GeographicLatitude = -Lighting.GeographicLatitude + 47
		end
	end)
	if not ok then
		return -- headless tests have no sun
	end
end

local standing: { () -> () } = {}

-- Runs fn when a map is up and can be flown through (Layout.onChange comes earlier, before it is built). At once if one is.
function HouseBuilder.onStand(fn: () -> ())
	table.insert(standing, fn)
	if workspace:FindFirstChild("House") then
		fn()
	end
end

local built = 0 -- how many meshes of its own it could be built with
local settled = false -- nothing more will come for it

-- Another map in the same server. Nobody may be flying. Does not yield; clients see MapReady when it is complete.
function HouseBuilder.use(id: string, afresh: boolean?)
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local old = workspace:FindFirstChild("House")
	if old and old:GetAttribute("Map") == id and not afresh then
		return
	end
	if state then
		state:SetAttribute("MapReady", false)
	end
	if old then
		old:Destroy()
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			terrain:Clear()
		end
	end
	Collide.forget()
	Layout.use(id)
	if state then
		state:SetAttribute("Map", id)
	end
	built, settled = MeshKit.progress(MeshOrder.map(id))
	local house = HouseBuilder.build()
	local parts = 0
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	house:SetAttribute("Parts", parts)
	house.Parent = workspace
	for _, fn in standing do
		fn()
	end
	setMood(Layout.Mood)
	if id == "House" then
		aimSun()
	end
	if state then
		state:SetAttribute("MapParts", parts)
		state:SetAttribute("MapReady", true)
	end
end

-- Mission maps are built for every flight; only the house may stand for hours.
function HouseBuilder.stale(): boolean
	if settled or Layout.map ~= "House" then
		return false
	end
	local n, final = MeshKit.progress(MeshOrder.map("House"))
	settled = final and n <= built
	return final and n > built
end

function HouseBuilder.again()
	HouseBuilder.use("House", true)
end

-- A server for Battle only (docs/OPS.md 2)
function HouseBuilder.battle(): boolean
	return (Places.Battle ~= 0 and game.PlaceId == Places.Battle) or workspace:GetAttribute("StartMode") == "Battle"
end

function HouseBuilder.init(_ctx: any)
	Sculpt.wait("House", MeshOrder.Start) -- all other services start after this one
	HouseBuilder.use("House") -- also in the hangar: the opening film plays in the real living room
end

return HouseBuilder
