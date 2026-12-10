--!strict
-- Client entry point.
local Controllers = script:WaitForChild("Controllers")

require(Controllers.Input).start()
require(Controllers.DuckControl).start()
require(Controllers.CameraRig).start()
require(Controllers.Effects).start()
require(Controllers.Crowd).start()
require(Controllers.Hud).start()
require(Controllers.Audio).start()
