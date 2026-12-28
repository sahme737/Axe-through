--!strict
-- The one way to send `Game` and `Snapshot`. Only to clients whose controllers are running: events sent to a client that is
-- still loading pile up in Roblox's queue and are lost. A client says so with `Ready`; pressing Play counts as well.
--   Broadcast.all(kind, data), Broadcast.to(player, kind, data), Broadcast.snapshot(buffer)
--   Broadcast.onReady(fn(player)): send a late joiner what is already in the world. Mark those events `late = true`, so clients
--     show the thing but skip its launch sound and banner.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Broadcast = {}

local gameEvent = Net.event("Game")
local snapshots = Net.unreliable("Snapshot")
local loading: { [Player]: boolean } = {}
local hooks: { (Player) -> () } = {}

function Broadcast.isReady(player: Player): boolean
	return player.Parent ~= nil and not loading[player]
end

function Broadcast.all(kind: string, data: { [string]: any })
	if next(loading) == nil then
		gameEvent:FireAllClients(kind, data)
		return
	end
	for _, player in Players:GetPlayers() do
		if not loading[player] then
			gameEvent:FireClient(player, kind, data)
		end
	end
end

function Broadcast.to(player: Player, kind: string, data: { [string]: any })
	if Broadcast.isReady(player) then
		gameEvent:FireClient(player, kind, data)
	end
end

function Broadcast.snapshot(data: buffer)
	if next(loading) == nil then
		snapshots:FireAllClients(data)
		return
	end
	for _, player in Players:GetPlayers() do
		if not loading[player] then
			snapshots:FireClient(player, data)
		end
	end
end

function Broadcast.onReady(fn: (Player) -> ())
	table.insert(hooks, fn)
end

function Broadcast.ready(player: Player)
	if not loading[player] then
		return -- once per player, however often they say it
	end
	loading[player] = nil
	for _, fn in hooks do
		local ok, err = pcall(fn, player)
		if not ok then
			warn("Broadcast: " .. tostring(err))
		end
	end
end

local function added(player: Player)
	loading[player] = true
end
Players.PlayerAdded:Connect(added)
Players.PlayerRemoving:Connect(function(player: Player)
	loading[player] = nil
end)
for _, player in Players:GetPlayers() do
	added(player)
end
Net.event("Ready").OnServerEvent:Connect(Broadcast.ready)

return Broadcast
