--!strict
-- Server entry point. Order matters: remotes, arena, ducks and ball, then bots, the match and the
-- session (mode, home screen requests, tutorial). Wave 2 meta services (analytics, progression,
-- ranked, crown/board, Golden Ball) start before the match so their hooks are in place.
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
local Session = require(Services.Session)
local Feel = require(Services.Feel)
local Social = require(Services.Social)
local Analytics = require(Services.Analytics)
local Progression = require(Services.Progression)
local Ranked = require(Services.Ranked)
local Leaderboard = require(Services.Leaderboard)
local Events = require(Services.Events)
local Trailer = require(Services.Trailer)

-- v3 duck and ball MeshParts (PBR) are made once here, before any duck or ball is built
do
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local MeshKit = require(Shared:WaitForChild("MeshKit"))
	local pieces = table.clone(require(Shared:WaitForChild("DuckModel")).Meshes)
	for _, name in require(Shared:WaitForChild("BallModel")).Meshes do
		table.insert(pieces, name)
	end
	MeshKit.preload(pieces, 5)
end

local arena = ArenaBuilder.build()
Ducks.init(arena)
Ball.create(arena)
Ducks.start()
Ball.start()
Bots.start()
Analytics.start()
PlayerData.start()
Shop.start()
Ranked.start()
Progression.start()
Leaderboard.start()
Match.start(arena)
Events.start()
Feel.start()
-- tricks feed quests, stats and Play of the Game (Feel.OnTrick is P4's hook; absent before that merge)
local feelHooks = Feel :: any
if feelHooks.OnTrick == nil and Match.noteTricks then
	feelHooks.OnTrick = Match.noteTricks
end
Social.start()
Session.start() -- picks this server's mode (home screen, bot game or tutorial) and starts the match
Trailer.start() -- Studio only: trailer capture tools (docs/PLAN_TRAILER.md)
