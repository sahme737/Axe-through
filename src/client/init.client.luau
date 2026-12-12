--!strict
-- Client entry point.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
-- wait for the server to load our save so the HUD starts with real numbers
if player:GetAttribute("DataLoaded") ~= true then
	-- small status line so a slow load doesn't look broken
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadingStatus"
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.8, 0.08)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = "Loading your save..."
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	local conn = player:GetAttributeChangedSignal("LoadStatus"):Connect(function()
		local status = player:GetAttribute("LoadStatus")
		label.Text = if type(status) == "string" then status else "Loading your save..."
	end)
	if player:GetAttribute("DataLoaded") ~= true then
		player:GetAttributeChangedSignal("DataLoaded"):Wait()
	end
	conn:Disconnect()
	gui:Destroy()
end

-- mesh templates for locally built models (orbiting axes); falls back to parts on timeout
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meshes")).waitClient(15)

local Controllers = script:WaitForChild("Controllers")
require(Controllers.Audio).start()
require(Controllers.Effects).start()
require(Controllers.PlantView).start()
require(Controllers.Hud).start()
require(Controllers.Juice).start()
require(Controllers.Goals).start()
require(Controllers.Travel).start()
require(Controllers.PalView).start()
require(Controllers.Race).start()
require(Controllers.MonsterView).start()
require(Controllers.HealthView).start()
require(Controllers.AxeOrbit).start()
require(Controllers.Fight).start()
require(Controllers.CameraRig).start()
-- last: the first-join intro trailer takes over the camera, HUD and music once everything is running
require(Controllers.Intro).start()
