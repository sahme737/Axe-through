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
local Analytics = require(Services.Analytics)
local Badges = require(Services.Badges)
local Daily = require(Services.Daily)
local Monetization = require(Services.Monetization)
local Leaderboards = require(Services.Leaderboards)
local Rewards = require(Services.Rewards)
local Rush = require(Services.Rush)

-- mesh templates first (no-op while Config.Meshes is empty), so the world uses them
require(ReplicatedStorage.Shared.Meshes).loadServer()
World.build()
Cosmetics.start()
Shop.start()
Chop.start()
Badges.start()
Daily.start()
Monetization.start()
Leaderboards.start()
Rewards.start()
Rush.start()
PlayerData.Loaded:Connect(function(player: Player)
	Analytics.step(player, "Joined")
end)
game:GetService("Players").PlayerRemoving:Connect(Analytics.forget)
-- last, so every system is listening before the first profile loads
PlayerData.start()

print("[AxeThrough] server ready:", #World.Plants, "plants")
