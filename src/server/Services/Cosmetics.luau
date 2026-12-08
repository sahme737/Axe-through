--!strict
-- Puts the equipped Trail (ground ribbon) and Aura (sparkle cloud) on a character.
-- Built server-side so every player sees them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local PlayerData = require(script.Parent.PlayerData)

local Cosmetics = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function clear(root: BasePart)
	for _, name in { "AxeTrail", "AxeTrailA0", "AxeTrailA1", "AuraFx", "AuraLight", "AuraAttach" } do
		local existing = root:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end
end

function Cosmetics.apply(player: Player)
	local s = PlayerData.get(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not s or not root then
		return
	end
	clear(root)
	local p = s.Profile

	local trail = Config.Trails[p.EquippedTrail]
	if trail then
		-- a flat ribbon at foot level, like the trailer's glowing ground streak
		local a0 = Instance.new("Attachment")
		a0.Name = "AxeTrailA0"
		a0.Position = Vector3.new(-1.1, -2.9, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Name = "AxeTrailA1"
		a1.Position = Vector3.new(1.1, -2.9, 0)
		a1.Parent = root
		local t = Instance.new("Trail")
		t.Name = "AxeTrail"
		t.Attachment0 = a0
		t.Attachment1 = a1
		t.Lifetime = 0.7
		t.MinLength = 0.05
		t.LightEmission = 0.7
		t.LightInfluence = 0.2
		t.FaceCamera = false
		t.Color = ColorSequence.new(trail.ColorA, trail.ColorB)
		t.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.7, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		t.WidthScale = NumberSequence.new(1, 0.3)
		t.Parent = root
	end

	local aura = Config.Auras[p.EquippedAura]
	if aura then
		local attach = Instance.new("Attachment")
		attach.Name = "AuraAttach"
		attach.Parent = root
		local e = Instance.new("ParticleEmitter")
		e.Name = "AuraFx"
		e.Texture = SPARKLE
		e.Color = ColorSequence.new(aura.ColorA, aura.ColorB)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Brightness = 2
		e.Rate = 34
		e.Lifetime = NumberRange.new(0.6, 1.1)
		e.Speed = NumberRange.new(1.5, 4)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, 4, 0)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(0.3, 1.3),
			NumberSequenceKeypoint.new(1, 0),
		})
		e.Transparency = NumberSequence.new(0.1, 1)
		e.Shape = Enum.ParticleEmitterShape.Cylinder
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		e.Parent = attach
		local light = Instance.new("PointLight")
		light.Name = "AuraLight"
		light.Color = aura.ColorA
		light.Brightness = 1.5
		light.Range = 10
		light.Parent = root
	end
end

function Cosmetics.start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("HumanoidRootPart", 10)
			Cosmetics.apply(player)
		end)
		if player.Character then
			Cosmetics.apply(player)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	PlayerData.Loaded:Connect(function(player: Player)
		Cosmetics.apply(player)
	end)
end

return Cosmetics
