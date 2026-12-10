--!strict
-- First thing on screen: the branded loading card (or the same card carried over from a teleport).
-- It fades once the server says this player is ready, or after a time limit either way.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TeleportService = game:GetService("TeleportService")

local LoadingCard = require(script.Parent:WaitForChild("LoadingCard"))

local MAX_TIME = 28 -- a little over Config.Session.DataWait (Shared isn't loaded yet)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local arriving = TeleportService:GetArrivingTeleportGui()
local gui: ScreenGui = if arriving and arriving:IsA("ScreenGui") then arriving else LoadingCard.build("Getting the pool ready")
gui.Name = "LoadingCard"
gui.Parent = playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()
LoadingCard.animate(gui)

local start = os.clock()
if not game:IsLoaded() then
	game.Loaded:Wait()
end
while player:GetAttribute("Ready") ~= true and os.clock() - start < MAX_TIME do
	task.wait(0.1)
end
task.wait(0.4) -- a moment for the home screen or the duck to appear behind the card
if gui.Parent then
	LoadingCard.fade(gui)
end
