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

-- THROW: a player's axes fly out to a spot and come back like boomerangs
type ThrowAnim = { To: Vector3, Start: number, Fly: number }
local throws: { [Player]: ThrowAnim } = {}

function AxeOrbit.throw(player: Player, to: Vector3, flySeconds: number)
	throws[player] = { To = to, Start = os.clock(), Fly = math.max(flySeconds, 0.05) }
end

-- Moves the ring's slot frames along the throw: out to the target, a quick spin
-- there, then back to the ring. Returns false once the axes are home.
local function throwFrames(th: ThrowAnim, slotCf: { CFrame }, count: number, t: number): boolean
	local e = t - th.Start
	if e >= th.Fly * 2 then
		return false
	end
	local k = if e < th.Fly then e / th.Fly else 1 - (e - th.Fly) / th.Fly -- 0 -> 1 -> 0
	local eased = 1 - (1 - k) * (1 - k)
	for slot = 1, count do
		local home = slotCf[slot].Position
		local a = (slot - 1) * (math.pi * 2 / count) + t * 9
		local spot = th.To + Vector3.new(math.cos(a) * 1.8, 0.8 + math.sin(t * 10 + slot) * 0.3, math.sin(a) * 1.8)
		local pos = home:Lerp(spot, eased) + Vector3.new(0, math.sin(k * math.pi) * 3, 0)
		slotCf[slot] = CFrame.new(pos) * CFrame.Angles(0, t * 28 + slot, 0) * CFrame.Angles(math.rad(75), 0, 0)
	end
	return true
end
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

local function buildRig(count: number, axeIndex: number, skin: number, scale: number, parent: Instance?): Rig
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
		model.Parent = parent or folder
		table.insert(rig.Models, model)
	end
	return rig
end

local parts: { BasePart } = {}
local cframes: { CFrame } = {}

-- CFrame of axe slot `slot` of `count` around `centre` (shared by the live rings and the intro's ring).
local function slotFrame(centre: Vector3, phase: number, slot: number, count: number, radius: number, t: number): CFrame
	local a = phase + (slot - 1) * (math.pi * 2 / count)
	local bob = math.sin(t * 6 + slot) * 0.15
	local pos = centre + Vector3.new(math.cos(a) * radius, bob, math.sin(a) * radius)
	-- handle points at the player, blades sweep tangentially, slight tilt so the blade face reads from above
	return CFrame.lookAt(pos, Vector3.new(centre.X, pos.Y, centre.Z)) * CFrame.Angles(0, 0, math.rad(18))
end

-- With more than Orbit.InnerRingAxes axes the ring splits in two: the first ones turn
-- close to the player, the rest sweep the full radius the other way (the server's reach
-- is the full radius either way).
local function ringFrame(centre: Vector3, phase: number, slot: number, count: number, radius: number, t: number): CFrame
	local inner, outer = Formulas.ringSplit(count)
	if outer == 0 then
		return slotFrame(centre, phase, slot, count, radius, t)
	end
	if slot <= inner then
		return slotFrame(centre, phase, slot, inner, radius * Config.Orbit.InnerRingScale, t)
	end
	return slotFrame(centre, phase * Config.Orbit.OuterSpin, slot - inner, outer, radius, t)
end

-- The intro trailer hides your own ring while it shows a clone of you with its own.
local localHidden = false
function AxeOrbit.setLocalHidden(on: boolean)
	localHidden = on
end

-- A standalone ring for a local actor (the intro trailer's avatar clone).
-- place(centre, phase) moves it; destroy() removes it. Visual only.
export type Ring = {
	Count: number,
	Radius: number,
	place: (centre: Vector3, phase: number) -> (),
	destroy: () -> (),
}
function AxeOrbit.makeRing(count: number, axeIndex: number, scale: number, parent: Instance): Ring
	local rig = buildRig(count, axeIndex, 0, scale, parent)
	local ringParts: { BasePart } = {}
	local ringCframes: { CFrame } = {}
	local slotCf: { CFrame } = table.create(count)
	local ring: Ring = {
		Count = count,
		Radius = rig.Radius,
		place = function(centre: Vector3, phase: number)
			local t = os.clock()
			for slot = 1, count do
				slotCf[slot] = ringFrame(centre, phase, slot, count, rig.Radius, t)
			end
			table.clear(ringParts)
			table.clear(ringCframes)
			for i, part in rig.Parts do
				if part.Parent then
					table.insert(ringParts, part)
					table.insert(ringCframes, slotCf[rig.PartAxe[i]] * rig.Offsets[i])
				end
			end
			if #ringParts > 0 then
				workspace:BulkMoveTo(ringParts, ringCframes, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end,
		destroy = function()
			destroyRig(rig)
		end,
	}
	return ring
end

local function step(dt: number)
	table.clear(parts)
	table.clear(cframes)
	local t = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local count = player:GetAttribute("AxeCount")
		local axeIndex = player:GetAttribute("EquippedAxe")
		local rig = rigs[player]
		local hidden = localHidden and player == Players.LocalPlayer
		if hidden or not root or type(count) ~= "number" or type(axeIndex) ~= "number" then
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
		-- GIANT axes from a boss's power orb: bigger axes on a wider ring
		local giantUntil = player:GetAttribute("GiantUntil")
		local giant = type(giantUntil) == "number" and serverNow < giantUntil
		if giant then
			scale *= Config.Fight.Orb.Scale
		end
		if not rig or rig.Count ~= count or rig.AxeIndex ~= axeIndex or rig.Skin ~= skin or rig.Scale ~= scale then
			local keepPhase = if rig then rig.Phase else 0
			if rig then
				destroyRig(rig)
			end
			rig = buildRig(count, axeIndex, skin, scale)
			rig.Phase = keepPhase -- no snap when the axes grow (GIANT) or change
			rigs[player] = rig
		end
		local r = rig :: Rig
		local speed = player:GetAttribute("SpeedMult")
		local mult = if type(speed) == "number" then speed else 1
		if not (player == Players.LocalPlayer and os.clock() < pausedUntil) then
			r.Phase += dt * Config.Orbit.RevsPerSecond * mult * math.pi * 2
		end
		local centre = (root :: BasePart).Position + Vector3.new(0, Config.Orbit.Height, 0)
		local slotCf = table.create(r.Count) :: { CFrame }
		local radius = r.Radius + (if giant then Config.Fight.Orb.ExtraRadius else 0)
		for slot = 1, r.Count do
			slotCf[slot] = ringFrame(centre, r.Phase, slot, r.Count, radius, t)
		end
		local th = throws[player]
		if th and not throwFrames(th, slotCf, r.Count, t) then
			throws[player] = nil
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
		throws[player] = nil
		local rig = rigs[player]
		if rig then
			destroyRig(rig)
			rigs[player] = nil
		end
	end)
end

return AxeOrbit
