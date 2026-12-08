--!strict
-- Draws the ring of spinning axes around every player (visual only; damage is server-side).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)

local AxeOrbit = {}

type Rig = {
	Count: number,
	AxeIndex: number,
	Models: { Model },
	Parts: { BasePart },
	Offsets: { CFrame },
	PartAxe: { number }, -- which axe slot each part belongs to
	Phase: number,
	Radius: number,
}

local rigs: { [Player]: Rig } = {}
local folder: Folder

local function destroyRig(rig: Rig)
	for _, m in rig.Models do
		m:Destroy()
	end
end

local function buildRig(count: number, axeIndex: number): Rig
	local def = Config.Axes[axeIndex] or Config.Axes[1]
	local rig: Rig = {
		Count = count,
		AxeIndex = axeIndex,
		Models = {},
		Parts = {},
		Offsets = {},
		PartAxe = {},
		Phase = 0,
		Radius = Formulas.orbitRadius(count),
	}
	for slot = 1, count do
		local model = Models.buildAxe(def, Config.Orbit.AxeScale)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(rig.Parts, d)
				table.insert(rig.Offsets, d.CFrame) -- built around the identity pivot
				table.insert(rig.PartAxe, slot)
			end
		end
		model.Parent = folder
		table.insert(rig.Models, model)
	end
	return rig
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

local function step(dt: number)
	table.clear(parts)
	table.clear(cframes)
	local t = os.clock()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local count = player:GetAttribute("AxeCount")
		local axeIndex = player:GetAttribute("EquippedAxe")
		local rig = rigs[player]
		if not root or type(count) ~= "number" or type(axeIndex) ~= "number" then
			if rig then
				destroyRig(rig)
				rigs[player] = nil
			end
			continue
		end
		if not rig or rig.Count ~= count or rig.AxeIndex ~= axeIndex then
			if rig then
				destroyRig(rig)
			end
			rig = buildRig(count, axeIndex)
			rigs[player] = rig
		end
		local r = rig :: Rig
		local speed = player:GetAttribute("SpeedMult")
		local mult = if type(speed) == "number" then speed else 1
		r.Phase += dt * Config.Orbit.RevsPerSecond * mult * math.pi * 2
		local centre = root.Position + Vector3.new(0, Config.Orbit.Height, 0)
		local slotCf = table.create(r.Count) :: { CFrame }
		for slot = 1, r.Count do
			local a = r.Phase + (slot - 1) * (math.pi * 2 / r.Count)
			local bob = math.sin(t * 6 + slot) * 0.15
			local pos = centre + Vector3.new(math.cos(a) * r.Radius, bob, math.sin(a) * r.Radius)
			-- handle points at the player, blades sweep tangentially, slight tilt so the blade face reads from above
			slotCf[slot] = CFrame.lookAt(pos, Vector3.new(centre.X, pos.Y, centre.Z)) * CFrame.Angles(0, 0, math.rad(18))
		end
		for i, part in r.Parts do
			table.insert(parts, part)
			table.insert(cframes, slotCf[r.PartAxe[i]] * r.Offsets[i])
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function AxeOrbit.start()
	folder = Instance.new("Folder")
	folder.Name = "LocalAxes"
	folder.Parent = workspace
	RunService.RenderStepped:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		local rig = rigs[player]
		if rig then
			destroyRig(rig)
			rigs[player] = nil
		end
	end)
end

return AxeOrbit
