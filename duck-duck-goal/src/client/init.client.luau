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
require(Controllers.GoalCutscene).start() -- after Replay (it starts the wipe overlay)
require(Controllers.Audio).start()
require(Controllers.Celebrations).start()
require(Controllers.ShopUi).start()
require(Controllers.Juice).start()
require(Controllers.Social).start()
-- last: the home screen hides the HUD and touch buttons it finds while we have no duck
require(Controllers.Home).start()
require(Controllers.TutorialUi).start()
require(Controllers.Trailer).start() -- Studio only: trailer capture cameras (docs/PLAN_TRAILER.md)
