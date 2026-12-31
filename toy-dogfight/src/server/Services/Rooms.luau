--!strict
-- Whose home each room is: `Rooms/<id>.Owner` (0, 1, 2), for lamps and colours. Set once a match. Nothing is captured any more.
--   Rooms.reset(redHome, blueHome), Rooms.owners[id]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Layout)

local Rooms = {}
Rooms.owners = {} :: { [string]: number }

local folders: { [string]: Folder } = {}

function Rooms.reset(redHome: string, blueHome: string)
	for id, folder in folders do
		Rooms.owners[id] = if id == redHome then 1 elseif id == blueHome then 2 else 0
		folder:SetAttribute("Owner", Rooms.owners[id])
	end
end

function Rooms.init(_: any)
	local root = Instance.new("Folder")
	root.Name = "Rooms"
	Layout.onChange(function()
		for _, folder in folders do
			folder:Destroy()
		end
		table.clear(folders)
		table.clear(Rooms.owners)
		for _, room in Layout.Rooms do
			local folder = Instance.new("Folder")
			folder.Name = room.id
			folder.Parent = root
			folders[room.id] = folder
		end
		Rooms.reset("", "")
	end)
	root.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

return Rooms
