--!strict
-- Remotes. The server creates them all at start-up; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = { "Fire", "Special", "Ready", "Play", "Leave", "Correct", "Game", "Profile", "Again", "Busy", "Here" }
local UNRELIABLE = { "State", "Snapshot" }
local FUNCS = { "Action" }

local Net = {}

local function folder(): Instance
	if RunService:IsServer() then
		local found = ReplicatedStorage:FindFirstChild("Remotes")
		if found then
			return found
		end
		local made = Instance.new("Folder")
		made.Name = "Remotes"
		for _, name in EVENTS do
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = made
		end
		for _, name in UNRELIABLE do
			local e = Instance.new("UnreliableRemoteEvent")
			e.Name = name
			e.Parent = made
		end
		for _, name in FUNCS do
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = made
		end
		made.Parent = ReplicatedStorage
		return made
	end
	return ReplicatedStorage:WaitForChild("Remotes")
end

local root = folder()

function Net.event(name: string): RemoteEvent
	return root:WaitForChild(name) :: RemoteEvent
end

function Net.unreliable(name: string): UnreliableRemoteEvent
	return root:WaitForChild(name) :: UnreliableRemoteEvent
end

function Net.func(name: string): RemoteFunction
	return root:WaitForChild(name) :: RemoteFunction
end

return Net
