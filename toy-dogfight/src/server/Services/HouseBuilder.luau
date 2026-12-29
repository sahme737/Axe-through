--!strict
-- Builds the whole house into workspace.House, once, before anything else starts. See docs/TECH.md.
-- Names other systems use: "FanBlades" and "FrontDoor" (models, pivot on the axle / hinge), "KettleSpout" and "KettleLid",
-- "Fort_<room>" (the solid box of a base), "RainOutside", "FireEmbers". Tag HouseLight: see tagLights. Anything with the attribute RoomLight = <room id> may be tinted.
local Lighting = game:GetService("Lighting")

local House = script.Parent.Parent.House
local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)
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
			local x = part.CFrame.X
			d:SetAttribute("Room", if x < -62 then "Kitchen" elseif x < 62 then "Hallway" else "Living")
			d:SetAttribute("Kind", kind)
			d:AddTag("HouseLight")
		end
	end
end

-- Shadows cost the most on phones, so only things whose shadow somebody can see have one: nothing small above 100 studs (the
-- slabs that keep the sun out stay), nothing shorter than 10 studs unless it stands on the kitchen table or a sunny sill.
local function thinShadows(house: Folder)
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow and not d:FindFirstAncestor("Outside") then
			local p, size = d.CFrame.Position, d.Size
			local long = math.max(size.X, size.Y, size.Z)
			local table_ = p.X > -272 and p.X < -138 and p.Z > -13 and p.Z < 41 and p.Y > 28 and p.Y < 60
			local sill = p.Z > 84 and p.Y > 28 and p.Y < 70
			if (p.Y > 100 and long < 60) or (long < 10 and not table_ and not sill) then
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

function HouseBuilder.build(): Folder
	local house = Instance.new("Folder")
	house.Name = "House"
	Shell.build(section(house, "Shell", "None"))
	Garden.build(section(house, "Outside", "None"))
	Kitchen.build(section(house, "Kitchen", "Kitchen"))
	Hall.build(section(house, "Hallway", "Hallway"))
	Living.build(section(house, "Living", "Living"))
	Secrets.build(section(house, "Secrets", "None"))
	Mess.build(section(house, "Mess", "None"))
	forts(house)
	tagLights(house)
	thinShadows(house)
	Railway.build(section(house, "Railway", "None"))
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
