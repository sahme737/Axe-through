--!strict
-- Builds the whole house into workspace.House, once, before anything else starts. See docs/TECH.md.
-- Names other systems use: "FanBlades" and "FrontDoor" (models, pivot on the axle / hinge), "KettleSpout" and "KettleLid",
-- "SwitchLever", "RainOutside", "FireEmbers". Anything with the attribute RoomLight = <room id> may be tinted.
local Lighting = game:GetService("Lighting")

local House = script.Parent.Parent.House
local Kit = require(House.Kit)
local Shell = require(House.Shell)
local Garden = require(House.Garden)
local Railway = require(House.Railway)
local Kitchen = require(House.Kitchen)
local Hall = require(House.Hall)
local Living = require(House.Living)

local HouseBuilder = {}

local function section(folder: Folder, name: string, room: string): Kit.Kit
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = folder
	return Kit.new(f, room)
end

function HouseBuilder.build(): Folder
	local house = Instance.new("Folder")
	house.Name = "House"
	Shell.build(section(house, "Shell", "None"))
	Garden.build(section(house, "Outside", "None"))
	Kitchen.build(section(house, "Kitchen", "Kitchen"))
	Hall.build(section(house, "Hallway", "Hallway"))
	Living.build(section(house, "Living", "Living"))
	Railway.build(section(house, "Railway", "None"))
	Railway.switches(section(house, "Switches", "None"))
	return house
end

-- The windows face +Z. Roblox tilts the noon sun by latitude; pick the tilt that shines in through them.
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

function HouseBuilder.init(_ctx: any)
	HouseBuilder.build().Parent = workspace
	aimSun()
end

return HouseBuilder
