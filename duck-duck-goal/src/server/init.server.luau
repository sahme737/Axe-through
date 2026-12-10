--!strict
-- Server entry point. Order matters: remotes, arena, ducks and ball, then bots and the match.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
Net.setup()

local Services = script:WaitForChild("Services")
local ArenaBuilder = require(Services.ArenaBuilder)
local Ducks = require(Services.Ducks)
local Ball = require(Services.Ball)
local Bots = require(Services.Bots)
local Match = require(Services.Match)
local PlayerData = require(Services.PlayerData)
local Shop = require(Services.Shop)

local arena = ArenaBuilder.build()
Ducks.init(arena)
Ball.create(arena)
Ducks.start()
Ball.start()
Bots.start()
PlayerData.start()
Shop.start()
Match.start(arena)
