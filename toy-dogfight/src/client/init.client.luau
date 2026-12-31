--!strict
-- Client bootstrap: init every controller in order, then start them. See docs/TECH.md.
local ORDER = {
	"Quality",
	"Settings",
	"Audio",
	"Haptics",
	"Input",
	"TouchControls",
	"CameraRig",
	"Lock",
	"Pilot",
	"RemotePlanes",
	"Things",
	"Shots",
	"Threat",
	"Effects",
	"Parachutes",
	"Ambience",
	"Moments",
	"Hud",
	"Feed",
	"Goals",
	"ShopUi",
	"Hangar",
	"Results",
	"Tutorial",
	"Cutscene",
	"Briefing",
	"Mission",
	"Home",
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Fetch = require(script.Fetch)
Fetch.begin()
local state = ReplicatedStorage:WaitForChild("MatchState")
local lit, why = pcall(function() -- behind the page: Roblox needs seconds to light it, and they count from now
	require(script.HangarSet).show(true, true)
end)
if not lit then -- Home shows it again: nothing below may wait for this
	warn(`[Client] hangar: {why}`)
end
while not state:GetAttribute("Ready") do
	state:GetAttributeChangedSignal("Ready"):Wait()
end
Fetch.start() -- the loading page counts from here: before, there is no world to show

require(script.Stage).begin() -- the map the server flies in

local ctx: { [string]: any } = {}
for _, name in ORDER do
	ctx[name] = (require :: any)(script.Controllers:FindFirstChild(name))
end
for _, name in ORDER do
	if ctx[name].init then
		ctx[name].init(ctx)
	end
end
for _, name in ORDER do
	if ctx[name].start then
		ctx[name].start(ctx)
	end
end
-- every listener is connected: the server may start sending us the match
require(ReplicatedStorage.Shared.Net).event("Ready"):FireServer()
