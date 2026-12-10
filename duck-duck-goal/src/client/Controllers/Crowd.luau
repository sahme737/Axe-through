--!strict
-- A stadium full of little duck fans, built locally (no network cost). They jump up and down
-- when someone scores.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))

local A = Config.Arena
local E = Config.Effects

local Crowd = {}

local parts: { BasePart } = {}
local homes: { CFrame } = {}
local phases: { number } = {}
local cheerUntil = 0

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "Crowd"
	local rng = Random.new(7)
	local colors = Config.Colors.Crowd
	local o = A.Origin
	-- rough outline length, to space fans evenly along each row
	local samples = 200
	local base = 0
	local prev = Geo.outline(0).Point
	for i = 1, samples do
		local p = Geo.outline(i / samples).Point
		base += (p - prev).Magnitude
		prev = p
	end
	for row = 0, A.StandRows - 1 do
		local off = 4 + (row + 0.55) * A.StandRowDepth
		local y = Geo.WallTopY + 1 + row * A.StandRowRise
		local length = base + 2 * math.pi * off
		local spacing = if UserInputService.TouchEnabled then E.CrowdSpacingTouch else E.CrowdSpacing
		local count = math.floor(length / spacing)
		for i = 0, count - 1 do
			if rng:NextNumber() > 0.14 then
				local t = (i + rng:NextNumber(-0.2, 0.2)) / count
				local e = Geo.outline(t)
				local pos = e.Point + e.Normal * off + Vector3.new(0, y - o.Y + 1.0, 0)
				local fan = Instance.new("Part")
				fan.Name = "Fan"
				fan.Anchored = true
				fan.CanCollide = false
				fan.CanQuery = false
				fan.CanTouch = false
				fan.CastShadow = false
				fan.Size = Vector3.new(1.7, 2.1, 1.7)
				fan.Color = colors[rng:NextInteger(1, #colors)]
				fan.Material = Enum.Material.SmoothPlastic
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = fan
				local cf = CFrame.lookAt(pos, pos - e.Normal)
				fan.CFrame = cf
				fan.Parent = folder
				table.insert(parts, fan)
				table.insert(homes, cf)
				table.insert(phases, rng:NextNumber(0, math.pi * 2))
			end
		end
	end
	folder.Parent = Workspace
end

function Crowd.cheer(seconds: number)
	cheerUntil = os.clock() + seconds
end

function Crowd.start()
	task.spawn(function()
		Workspace:WaitForChild("Arena")
		build()
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		Crowd.cheer(3)
	end)
	local settled = true
	local moved: { CFrame } = {}
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < cheerUntil then
			settled = false
			for i, home in homes do
				local hop = math.abs(math.sin(now * 9 + phases[i])) * E.CrowdBounce
				moved[i] = home + Vector3.new(0, hop, 0)
			end
			Workspace:BulkMoveTo(parts, moved, Enum.BulkMoveMode.FireCFrameChanged)
		elseif not settled then
			settled = true
			Workspace:BulkMoveTo(parts, homes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return Crowd
