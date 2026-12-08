--!strict
-- Server entry point. Order matters: remotes, then data, then the world, then systems.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
Net.setup()

local Services = script:WaitForChild("Services")
local PlayerData = require(Services.PlayerData)
local World = require(Services.World)
local Cosmetics = require(Services.Cosmetics)
local Chop = require(Services.Chop)
local Shop = require(Services.Shop)

World.build()
PlayerData.start()
Cosmetics.start()
Shop.start()
Chop.start()

print("[AxeThrough] server ready:", #World.Plants, "plants")
