--!strict
-- OPERATION TOY STORM: Puddlewick Toys, a toy shop at night. Layout and named places: Shared/Maps/ToyStore.luau.
local Kit = require(script.Parent.Parent.House.Kit)
local Back = require(script.Back)
local Edges = require(script.Edges)
local Floor = require(script.Floor)
local Goods = require(script.Goods)
local Plaza = require(script.Plaza)
local Shell = require(script.Shell)
local Shelves = require(script.Shelves)
local Street = require(script.Street)

local ToyStore = {}

local function section(folder: Folder, name: string, room: string): Kit.Kit
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = folder
	return Kit.new(f, room)
end

-- Lamps you do not see: low pools of warm shelf light in the canyons, blue from the window side. Between them it is night.
-- x, y, z, range, brightness, colour
local POOLS = {
	{ -190, 44, 18, 54, 3.2, 255, 176, 104 },
	{ -192, 40, -66, 54, 2.9, 255, 176, 104 },
	{ -126, 40, 14, 50, 3.3, 255, 180, 104 },
	{ -126, 40, -56, 50, 2.9, 255, 180, 104 },
	{ 132, 42, 10, 50, 3.3, 255, 182, 108 },
	{ 132, 42, -60, 50, 2.9, 255, 182, 108 },
	{ 64, 34, -22, 50, 2.9, 255, 180, 104 },
	{ -34, 40, -80, 52, 2.9, 255, 186, 112 },
	{ -170, 56, -118, 50, 1.8, 150, 220, 210 },
	{ 178, 84, 16, 56, 2.9, 255, 196, 126 },
	{ 146, 66, 118, 60, 2, 110, 150, 255 },
	{ -30, 74, 122, 60, 1.8, 110, 150, 255 },
}

function ToyStore.build(): Folder
	local map = Instance.new("Folder")
	map.Name = "ToyStore"
	Shell.build(section(map, "Shell", "ToyShop"))
	Street.build(section(map, "Outside", "None"))
	Shelves.build(section(map, "Shelves", "ToyShop"))
	Edges.build(section(map, "Edges", "ToyShop"))
	Floor.build(section(map, "Floor", "ToyShop"))
	Floor.walls(section(map, "Walls", "ToyShop"))
	Floor.ward(section(map, "Ward", "DollHospital"))
	Plaza.build(section(map, "Plaza", "ToyShop"))
	Back.build(section(map, "Hospital", "DollHospital"), section(map, "StockRoom", "StockRoom"))
	local pools = section(map, "Pools", "ToyShop")
	for _, q in POOLS do
		pools:poolLamp(Vector3.new(q[1], q[2], q[3]), q[4], q[5], Color3.fromRGB(q[6], q[7], q[8]))
	end
	-- shadows only where somebody can see them: nothing short, nothing under the ceiling, nothing across the street
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local long = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			if long < 9 or d.Transparency > 0.5 or (d.CFrame.Y > 112 and long < 60) or d:FindFirstAncestor("Outside") then
				d.CastShadow = false
			end
		end
	end
	return map
end

ToyStore.Goods = Goods
return ToyStore
