--!strict
-- Client entry point.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
-- wait for the server to load our save so the HUD starts with real numbers
if player:GetAttribute("DataLoaded") ~= true then
	player:GetAttributeChangedSignal("DataLoaded"):Wait()
end

local Controllers = script:WaitForChild("Controllers")
require(Controllers.Audio).start()
require(Controllers.Effects).start()
require(Controllers.PlantView).start()
require(Controllers.Hud).start()
require(Controllers.AxeOrbit).start()
require(Controllers.CameraRig).start()
