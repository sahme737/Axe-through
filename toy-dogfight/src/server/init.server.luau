--!strict
-- Server bootstrap: init every service in order, then start them. See docs/TECH.md.
local ORDER = {
	"HouseBuilder",
	"Analytics",
	"Profile",
	"Slots",
	"Planes",
	"Rooms",
	"Pickups",
	"Train",
	"Weapons",
	"Bots",
	"Goals",
	"Kits",
	"Shop",
	"Social",
	"Match",
}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage.Shared.Net)
require(ReplicatedStorage.Shared.MeshKit).loadServer() -- uploaded meshes, once their ids exist

local state = Instance.new("Folder")
state.Name = "MatchState"
state.Parent = ReplicatedStorage

local ctx: { [string]: any } = {}
for _, name in ORDER do
	ctx[name] = (require :: any)(script.Services:FindFirstChild(name))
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
state:SetAttribute("Ready", true)
