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
	Skin: number,
	Scale: number,
	Models: { Model },
	Parts: { BasePart },
	Offsets: { CFrame },
	PartAxe: { number }, -- which axe slot each part belongs to
	Phase: number,
	Radius: number,
}

local rigs: { [Player]: Rig } = {}
local folder: Folder
local pausedUntil = 0 -- hit-pause for the local player's ring

-- Freezes your own axe ring for a moment (crit hit-pause). Visual only.
function AxeOrbit.hitPause(seconds: number)
	pausedUntil = math.max(pausedUntil, os.clock() + seconds)
end

-- Axes look a little bigger as you level, in 5% steps so rigs rebuild rarely.
local function scaleFor(level: number): number
	local o = Config.Orbit
	local grow = math.min((level - 1) * o.GrowPerLevel, o.MaxGrow)
	return o.AxeScale * (1 + math.floor(grow * 20) / 20)
end

-- An owned cosmetic skin recolours the axe; Power still comes from the equipped axe.
local function lookFor(axeIndex: number, skin: number): Config.AxeDef
	local def = Config.Axes[axeIndex] or Config.Axes[1]
	local s = Config.AxeSkins[skin]
	if not s then
		return def
	end
	return { Name = def.Name, Power = def.Power, Cost = def.Cost, Blade = s.Blade, Edge = s.Edge, Handle = s.Handle, Glow = s.Glow }
end

local function destroyRig(rig: Rig)
	for _, m in rig.Models do
		m:Destroy()
	end
end

local function buildRig(count: number, axeIndex: number, skin: number, scale: number): Rig
	local def = lookFor(axeIndex, skin)
	local rig: Rig = {
		Count = count,
		AxeIndex = axeIndex,
		Skin = skin,
		Scale = scale,
		Models = {},
		Parts = {},
		Offsets = {},
		PartAxe = {},
		Phase = 0,
		Radius = Formulas.orbitRadius(count),
	}
	for slot = 1, count do
		local model = Models.buildAxe(def, scale)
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
		local skinAttr = player:GetAttribute("EquippedSkin")
		local skin = if type(skinAttr) == "number" then skinAttr else 0
		local levelAttr = player:GetAttribute("Level")
		local scale = scaleFor(if type(levelAttr) == "number" then levelAttr else 1)
		if not rig or rig.Count ~= count or rig.AxeIndex ~= axeIndex or rig.Skin ~= skin or rig.Scale ~= scale then
			if rig then
				destroyRig(rig)
			end
			rig = buildRig(count, axeIndex, skin, scale)
			rigs[player] = rig
		end
		local r = rig :: Rig
		local speed = player:GetAttribute("SpeedMult")
		local mult = if type(speed) == "number" then speed else 1
		if not (player == Players.LocalPlayer and os.clock() < pausedUntil) then
			r.Phase += dt * Config.Orbit.RevsPerSecond * mult * math.pi * 2
		end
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
