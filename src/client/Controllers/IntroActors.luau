--!strict
-- Client-only actors for the intro trailer (Intro.luau): a clone of your avatar, simple
-- buddy dummies, the zone boss, a trail and an aura. Everything lives in
-- workspace.IntroStage and cleanup() destroys it all at once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local MonsterModels = require(Shared.MonsterModels)

local IntroActors = {}

local I = Config.Intro
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FACE = "rbxasset://textures/face.png" -- Roblox's built-in classic smile

local stage: Folder? = nil

-- Creates the stage folder (once per trailer; cleanup() ends it).
function IntroActors.begin(): Folder
	IntroActors.cleanup()
	local f = Instance.new("Folder")
	f.Name = "IntroStage"
	f.Parent = workspace
	stage = f
	return f
end

-- The live stage folder, or nil once the trailer has ended (never recreated by a late thread).
function IntroActors.folder(): Folder?
	local f = stage
	if f and f.Parent then
		return f
	end
	return nil
end

function IntroActors.cleanup()
	local f = stage
	stage = nil
	if f then
		f:Destroy()
	end
end

local function plain(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

-- An actor stands with its feet at `pos` and faces `look` (flattened).
export type Actor = {
	Model: Model,
	place: (pos: Vector3, look: Vector3) -> (),
	anim: (name: string, speed: number?) -> (), -- "Idle" | "Walk" | "Run" | "Cheer"
	setVisible: (visible: boolean) -> (),
}

local function flatLook(look: Vector3): Vector3
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, 1)
end

----------------------------------------------------------------------
-- Your avatar, cloned (R15 or R6), playing Roblox's default animations
----------------------------------------------------------------------
local BODY_PARTS: { [string]: boolean } = {}
for _, name in {
	"HumanoidRootPart", "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg",
} do
	BODY_PARTS[name] = true
end

local function cloneCharacter(): Model?
	local character = Players.LocalPlayer.Character
	if not character or not character:FindFirstChildOfClass("Humanoid") then
		return nil
	end
	-- characters aren't Archivable, so Clone() would return nil: allow it just for the copy
	local was = character.Archivable
	character.Archivable = true
	local ok, clone = pcall(function()
		return character:Clone()
	end)
	character.Archivable = was
	if not ok or not clone then
		return nil
	end
	local junk: { Instance } = {}
	for _, d in clone:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("BillboardGui") or d:IsA("ForceField") or d:IsA("Sound")
			or d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("Light") then
			table.insert(junk, d) -- scripts, name tags, and the real trail / aura (the trailer adds its own)
		elseif d:IsA("BasePart") and not d:FindFirstAncestorWhichIsA("Accoutrement") then
			if d.Parent ~= clone or not BODY_PARTS[d.Name] then
				table.insert(junk, d)
			end
		end
	end
	for _, d in junk do
		d:Destroy()
	end
	return clone
end

local function avatarActor(parent: Instance): Actor?
	local model = cloneCharacter()
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	pcall(function()
		humanoid.RequiresNeck = false
		humanoid.EvaluateStateMachine = false
	end)
	model.PrimaryPart = root
	root.Anchored = true
	plain(model)
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 0 -- the real character may be hidden right now
			table.insert(parts, d)
		end
	end
	-- root height over the soles (measured from a foot, the hip height as a fallback)
	local footOffset = root.Size.Y / 2 + math.max(humanoid.HipHeight, 2)
	local foot = model:FindFirstChild("RightFoot") or model:FindFirstChild("Right Leg")
	if foot and foot:IsA("BasePart") then
		local measured = root.Position.Y - (foot.Position.Y - foot.Size.Y / 2)
		if measured > 0.5 and measured < 12 then
			footOffset = measured
		end
	end
	local animator: Animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local ids = I.Anims[if humanoid.RigType == Enum.HumanoidRigType.R15 then "R15" else "R6"] or {}
	local tracks: { [string]: AnimationTrack } = {}
	local failed: { [string]: boolean } = {}
	local current: AnimationTrack? = nil
	local currentName = ""
	model.Parent = parent

	local function track(name: string): AnimationTrack?
		local have = tracks[name]
		if have or failed[name] then
			return have
		end
		local id = ids[name]
		if not id then
			failed[name] = true
			return nil
		end
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. tostring(id)
		a.Parent = model
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if not ok or not loaded then
			failed[name] = true
			return nil
		end
		loaded.Priority = Enum.AnimationPriority.Action
		loaded.Looped = true
		tracks[name] = loaded
		return loaded
	end

	return {
		Model = model,
		place = function(pos: Vector3, look: Vector3)
			local at = pos + Vector3.new(0, footOffset, 0)
			root.CFrame = CFrame.lookAt(at, at + flatLook(look))
		end,
		anim = function(name: string, speed: number?)
			if name ~= currentName then
				currentName = name
				local nextTrack = track(name)
				local old = current
				if old and old ~= nextTrack then
					old:Stop(0.2)
				end
				current = nextTrack
				if nextTrack then
					nextTrack:Play(0.2)
				end
			end
			local cur = current
			if cur and speed then
				cur:AdjustSpeed(speed)
			end
		end,
		setVisible = function(visible: boolean)
			for _, p in parts do
				p.LocalTransparencyModifier = if visible then 0 else 1
			end
		end,
	}
end

----------------------------------------------------------------------
-- Buddy: a blocky dummy built from parts, with a code walk cycle (no assets, no yields)
----------------------------------------------------------------------
type Limb = { Part: BasePart, Rest: CFrame, Pivot: CFrame?, Swing: number }

local function dummyActor(parent: Instance, colors: { Color3 }): Actor
	local skin, shirt, legs = colors[1], colors[2], colors[3]
	local model = Instance.new("Model")
	model.Name = "Buddy"
	local limbs: { Limb } = {}
	local function part(name: string, size: Vector3, rest: CFrame, color: Color3, pivot: CFrame?, swing: number): BasePart
		local p = Models.makePart({ Name = name, Size = size, CFrame = rest, Color = color }, model)
		table.insert(limbs, { Part = p, Rest = rest, Pivot = pivot, Swing = swing })
		return p
	end
	-- feet at the origin, facing -Z (CFrame.lookAt convention)
	part("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), shirt, nil, 0)
	local head = part("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.6, 0), skin, nil, 0)
	part("LeftArm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0), skin, CFrame.new(-1.5, 3.9, 0), 1)
	part("RightArm", Vector3.new(1, 2, 1), CFrame.new(1.5, 3, 0), skin, CFrame.new(1.5, 3.9, 0), -1)
	part("LeftLeg", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0), legs, CFrame.new(-0.5, 2, 0), -1)
	part("RightLeg", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0), legs, CFrame.new(0.5, 2, 0), 1)
	local face = Instance.new("Decal")
	face.Texture = FACE
	face.Face = Enum.NormalId.Front
	face.Parent = head
	model.Parent = parent

	local mode = "Idle"
	local rate = 1
	local partsList: { BasePart } = {}
	local cframes: { CFrame } = {}
	return {
		Model = model,
		place = function(pos: Vector3, look: Vector3)
			local t = os.clock() * 9 * rate
			local walking = mode == "Walk" or mode == "Run"
			local amp = if mode == "Run" then 0.9 else 0.6
			local bob = if walking then math.abs(math.sin(t)) * 0.25 else math.sin(os.clock() * 3) * 0.05
			local base = CFrame.lookAt(pos, pos + flatLook(look)) * CFrame.new(0, bob, 0)
			table.clear(partsList)
			table.clear(cframes)
			for _, l in limbs do
				local cf = l.Rest
				local pivot = l.Pivot
				if pivot then
					local angle = 0
					if walking then
						angle = math.sin(t) * amp * l.Swing
					elseif mode == "Cheer" and l.Part.Name:find("Arm") then
						angle = math.pi * 0.85 + math.sin(os.clock() * 10) * 0.15 -- arms up, waving
					end
					cf = pivot * CFrame.Angles(angle, 0, 0) * pivot:Inverse() * l.Rest
				end
				table.insert(partsList, l.Part)
				table.insert(cframes, base * cf)
			end
			workspace:BulkMoveTo(partsList, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end,
		anim = function(name: string, speed: number?)
			mode = name
			rate = speed or 1
		end,
		setVisible = function(visible: boolean)
			for _, l in limbs do
				l.Part.LocalTransparencyModifier = if visible then 0 else 1
			end
		end,
	}
end

-- Your avatar, or a blocky stand-in when it can't be cloned (no character yet).
function IntroActors.hero(): Actor?
	local f = IntroActors.folder()
	if not f then
		return nil
	end
	local ok, actor = pcall(avatarActor, f)
	if ok and actor then
		return actor
	end
	return dummyActor(f, I.BuddyColors[1])
end

function IntroActors.buddy(index: number): Actor?
	local f = IntroActors.folder()
	if not f then
		return nil
	end
	return dummyActor(f, I.BuddyColors[(index - 1) % #I.BuddyColors + 1])
end

----------------------------------------------------------------------
-- The zone boss (the same look MonsterView draws), facing -Z toward the hub
----------------------------------------------------------------------
export type Boss = { Model: Model, Height: number, place: (cf: CFrame) -> () }

function IntroActors.boss(zone: number, at: CFrame): Boss?
	local f = IntroActors.folder()
	if not f then
		return nil
	end
	local def = Formulas.monsterDef(zone)
	local model, height = MonsterModels.build(def.Model, Formulas.zoneTheme(zone), Formulas.monsterScale(zone, "Boss"), true, at,
		zone >= Config.Monsters.GlowEyesFromZone)
	model.Parent = f
	return {
		Model = model,
		Height = height,
		place = function(cf: CFrame)
			model:PivotTo(cf)
		end,
	}
end

----------------------------------------------------------------------
-- Trail and aura on an actor (same look as Cosmetics.luau)
----------------------------------------------------------------------
-- A ground ribbon behind the actor's feet. Returns a switch.
function IntroActors.trail(model: Model, def: Config.BoostDef): (boolean) -> ()
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not root then
		return function(_on: boolean) end
	end
	local feet = -2.9 -- the root (or the stand-in's torso) sits about 3 studs over the soles
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-1.1, feet, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(1.1, feet, 0)
	a1.Parent = root
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Lifetime = 0.7
	t.MinLength = 0.05
	t.LightEmission = 0.7
	t.LightInfluence = 0.2
	t.FaceCamera = false
	t.Color = ColorSequence.new(def.ColorA, def.ColorB)
	t.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.7, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	t.WidthScale = NumberSequence.new(1, 0.3)
	t.Enabled = false
	t.Parent = root
	return function(on: boolean)
		if on and not t.Enabled then
			t:Clear()
		end
		t.Enabled = on
	end
end

-- A sparkle cloud and glow around the actor. Returns a switch.
function IntroActors.aura(model: Model, def: Config.BoostDef): (boolean) -> ()
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not root then
		return function(_on: boolean) end
	end
	local attach = Instance.new("Attachment")
	attach.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(def.ColorA, def.ColorB)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 2
	e.Rate = 40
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
	e.Enabled = false
	e.Parent = attach
	local light = Instance.new("PointLight")
	light.Color = def.ColorA
	light.Brightness = 1.5
	light.Range = 10
	light.Enabled = false
	light.Parent = root
	return function(on: boolean)
		e.Enabled = on
		light.Enabled = on
	end
end

----------------------------------------------------------------------
-- One-shot 3D effects
----------------------------------------------------------------------
-- A golden ring that expands on the ground (level up, rebirth).
function IntroActors.shockwave(feet: Vector3, color: Color3, size: number)
	local f = IntroActors.folder()
	if not f then
		return
	end
	local ring = Models.makePart({ Name = "Shockwave", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2, 2),
		CFrame = CFrame.new(feet + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = color,
		Material = Enum.Material.Neon, Shadow = false }, f)
	ring.Transparency = 0.2
	local tw = TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.2, size, size), Transparency = 1 })
	tw.Completed:Once(function()
		ring:Destroy()
	end)
	tw:Play()
end

-- Trophies that pop up from a point and fade (banking).
function IntroActors.trophies(at: Vector3, count: number)
	local f = IntroActors.folder()
	if not f then
		return
	end
	for i = 1, count do
		local coin = Models.makePart({ Name = "Trophy", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.9, CFrame = CFrame.new(at),
			Color = Config.Palette.UiYellow, Material = Enum.Material.Neon, Shadow = false }, f)
		local a = i / count * math.pi * 2
		local goal = at + Vector3.new(math.cos(a) * 3, 7 + (i % 3), math.sin(a) * 3)
		local tw = TweenService:Create(coin, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = goal, Transparency = 1 })
		tw.Completed:Once(function()
			coin:Destroy()
		end)
		tw:Play()
	end
end

return IntroActors
