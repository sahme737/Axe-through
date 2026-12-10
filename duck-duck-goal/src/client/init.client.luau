--!strict
-- Client entry point.
local StarterGui = game:GetService("StarterGui")

local Controllers = script:WaitForChild("Controllers")

-- Tab is our scoreboard, so hide Roblox's player list
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

require(Controllers.Input).start()
require(Controllers.DuckControl).start()
require(Controllers.CameraRig).start()
require(Controllers.Water).start()
require(Controllers.WaterSurface).start()
require(Controllers.Effects).start()
require(Controllers.Crowd).start()
require(Controllers.Hud).start()
require(Controllers.Replay).start()
require(Controllers.Audio).start()
require(Controllers.Celebrations).start()
require(Controllers.ShopUi).start()
