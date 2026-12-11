--!strict
-- Goal celebration cutscenes (docs/PLAN_CELEBRATIONS.md). The server sends the scorer's celebration
-- (Cutscene remote) just before the goal; after the short goal banner a chevron wipe covers the cut
-- and every client stages the same scene from local clones: the scorer (and, by move, the teammates
-- or the other team) on the water in front of the goal that was scored into, the funnel and crowd
-- behind. Moves are posed in code (whole-body CFrames, so they work with the part ducks and the mesh
-- ducks alike) with their own camera shots, slow motion, splashes, shockwaves and a big shout word,
-- dressed with letterbox bars and a team-coloured title card.
--   Quackuuu      swim at the camera, crouch, leap with a spin, splash down, chest out: "QUACKUUU!"
--   QuackAttack   the team quacks at the other team three times, then a mega quack blows them away
--   Geyser        bubbles, the scorer sinks, a geyser blasts them up, a flip, a belly flop, dazed
-- The server's phase ends after the move (or on a majority skip vote); then the Replay controller
-- wipes into the goal replay and calls GoalCutscene.stop() under the wipe. Live models, name tags,
-- team rings, blob shadows and the camera are put back on every exit path. The shop's TRY IT plays a
-- move locally on a stand-in duck (GoalCutscene.preview).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local CutsceneTime = require(Shared:WaitForChild("CutsceneTime"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Overlay = require(script.Parent:WaitForChild("ReplayOverlay"))
local Water = require(script.Parent:WaitForChild("Water"))
local WaterSurface = require(script.Parent:WaitForChild("WaterSurface"))

local C = Config.Cutscene
local W = Config.Replay.Wipe
local RENDER_NAME = "GoalCutscene"
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local BUBBLE = Config.texture("Bubble", SPARK)
local GLOW = Config.texture("RingGlow", SPARK)
local LOGO = Font.fromEnum(Enum.Font.FredokaOne)
local BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local HEAVY = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local FX_SCALE = if TOUCH then C.TouchScale else 1
local PIVOT = Config.Expressions.SquashPivot -- studs below the root centre that squash is anchored at
local BLINK_TIME = 0.16

local GoalCutscene = {}

----------------------------------------------------------------------------------------------------
-- State
----------------------------------------------------------------------------------------------------

type Actor = {
	Role: string, -- "Scorer" | "Mate" | "Foe"
	Index: number, -- 1-based within its role
	Count: number, -- how many share the role
	Source: Model?, -- the live duck it copies (nil for the preview stand-in)
	Clone: Model,
	Root: BasePart,
	Parts: { BasePart },
	Offsets: { CFrame },
	Frames: { CFrame }, -- scratch for BulkMoveTo
	Pose: CFrame, -- stage space, this frame
	Squash: number, -- Y scale this frame (1 = rest; under 1 squashed, over 1 stretched), volume kept
	Glyph: string, -- the face this frame: "" (eyes), "Happy" (^ ^) or "Spiral" (@ @)
	Meshes: { MeshEntry },
	Bodies: { BodyEntry }, -- v3 MeshPart bodies: squashed through Size
	Pupils: { BasePart },
	Glyphs: { TextLabel },
	ShownGlyph: string,
	ShownSquash: number,
	ShownBlink: number,
	BlinkAt: number, -- real time of the next blink
	Flap: number, -- wings out this frame, 0 (folded) .. 1 (spread)
	ShownFlap: number,
}

-- Line: how far the eye line is above the piece (v3 iris / pupil / shine; 0 = blink about its own centre)
type MeshEntry = { Mesh: SpecialMesh, Base: Vector3, BaseOffset: Vector3, Eye: boolean, Wing: boolean, Line: number }
type BodyEntry = { Part: MeshPart, Size: Vector3 }

local WINGS = { DuckWings = true, WingL = true, WingR = true }

type Pending = {
	Id: string,
	Scorer: Model,
	Mates: { Model },
	Foes: { Model },
	Sign: number,
	Team: string,
	ScorerName: string,
}

local playing = false
local isPreview = false
local token = 0 -- bumped on every start and stop: stale delays and wipes check it
local pending: Pending? = nil
local current: Pending? = nil
local move: any = nil
local stage = CFrame.identity
local actors: { Actor } = {}
local scorer: Actor? = nil
local scene: Folder? = nil
local hiddenParts: { [BasePart]: number } = {}
local hiddenTags: { BillboardGui } = {}
local fxFolder: Instance? = nil -- Workspace.LocalFx (team rings), parked while we play
local fired: { [string]: boolean } = {}
local ct = 0 -- cutscene time (slow motion stretches it)
local realT = 0
local shake = 0
local shotIndex = 0
local lookSmooth: Vector3? = nil
local column: Part? = nil -- the geyser's water column
local columnTop: Part? = nil
local bubbles: ParticleEmitter? = nil
local starsOn = false
local timed: { ParticleEmitter } = {} -- the scene's emitters, slowed with the slow motion
local starParts: { BasePart } = {} -- dizzy stars round the Geyser scorer's head
local applyFace: (Actor, number) -> ()
local retime: (number) -> ()
local updateStars: () -> ()
local voted = false
local finishing = false -- a wipe out has been asked for
local skipRemote: RemoteEvent
local match: Instance

-- ui
local gui: ScreenGui
local topBar: Frame
local bottomBar: Frame
local card: Frame
local cardTab: Frame
local cardTabGradient: UIGradient
local cardTeam: TextLabel
local cardName: TextLabel
local cardMove: TextLabel
local shoutLabel: TextLabel
local shoutScale: UIScale
local uiTweens: { Tween } = {}
local previewSkip: TextButton
local previewHidden: { ScreenGui } = {} -- the home menu's guis, hidden while the shop preview plays

----------------------------------------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------------------------------------

local function smooth01(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * (3 - 2 * t)
end

-- smootherstep: zero velocity and acceleration at both ends (camera moves, spins)
local function smoother01(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- a damped spring's settle after an impulse at s = 0: starts at `amount`, rings at `freq` rad/s
local function spring(s: number, amount: number, decay: number, freq: number): number
	if s < 0 then
		return 0
	end
	return amount * math.exp(-s * decay) * math.cos(s * freq)
end

-- like spring, but starting from rest (a sine phase): for settles that aren't an impact
local function wobble(s: number, amount: number, decay: number, freq: number): number
	if s < 0 then
		return 0
	end
	return amount * math.exp(-s * decay) * math.sin(s * freq)
end

local function easeOut(x: number): number
	local t = math.clamp(x, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

local function easeIn(x: number): number
	local t = math.clamp(x, 0, 1)
	return t * t
end

-- 0 outside [a, b], rising to 1 in the middle (a sine hump)
local function hump(t: number, a: number, b: number): number
	if t <= a or t >= b then
		return 0
	end
	return math.sin(math.pi * (t - a) / (b - a))
end

local function num(v: any, fallback: number): number
	return if type(v) == "number" then v else fallback
end

local function inMatch(): boolean
	return Players.LocalPlayer:GetAttribute("InMatch") ~= false
end

local function count(n: number): number
	return math.max(1, math.floor(n * FX_SCALE + 0.5))
end

-- stage space -> world
local function world(v: Vector3): Vector3
	return stage:PointToWorldSpace(v)
end

local function holder(pos: Vector3, life: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p.Parent = scene
	task.delay(life, function()
		p:Destroy()
	end)
	return p
end

-- an expanding glowing ring (shockwave) facing `normal`
local function shockwave(pos: Vector3, normal: Vector3, color: Color3, size: number, time: number)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Transparency = 1
	ring.Size = Vector3.new(1, 0.1, 1)
	ring.CFrame = CFrame.lookAt(pos, pos + normal.Unit) * CFrame.Angles(-math.pi / 2, 0, 0)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = 3
	sg.CanvasSize = Vector2.new(256, 256)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = GLOW
	img.ImageColor3 = color
	img.Parent = sg
	sg.Parent = ring
	ring.Parent = scene
	local info = TweenInfo.new(time, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(size, 0.1, size) }):Play()
	TweenService:Create(img, info, { ImageTransparency = 1 }):Play()
	task.delay(time + 0.1, function()
		ring:Destroy()
	end)
end

-- a ring that flies from `from` to `to` while it grows (a quack's sound wave)
local function soundWave(from: Vector3, to: Vector3, color: Color3, size: number, time: number)
	local dir = to - from
	if dir.Magnitude < 0.1 then
		return
	end
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Transparency = 1
	ring.Size = Vector3.new(1.5, 0.1, 1.5)
	local face = CFrame.lookAt(from, to) * CFrame.Angles(-math.pi / 2, 0, 0)
	ring.CFrame = face
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.LightInfluence = 0
	sg.Brightness = 4
	sg.CanvasSize = Vector2.new(256, 256)
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = GLOW
	img.ImageColor3 = color
	img.Parent = sg
	sg.Parent = ring
	ring.Parent = scene
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(size, 0.1, size), CFrame = face + dir }):Play()
	TweenService:Create(img, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
	task.delay(time + 0.1, function()
		ring:Destroy()
	end)
end

local function burstEmitter(pos: Vector3, texture: string, colors: { Color3 }, amount: number, speed: NumberRange, size: number, life: number)
	local h = holder(pos, life * 3 + 0.5) -- long enough for the slow motion (emitters follow it)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	local points = {}
	for i, c in colors do
		table.insert(points, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colors - 1), c))
	end
	if #points == 1 then
		table.insert(points, ColorSequenceKeypoint.new(1, colors[1]))
	end
	e.Color = ColorSequence.new(points)
	e.LightEmission = 1
	e.Rate = 0
	e.Enabled = false
	-- a crisp starburst: tight speed band and light drag, so the sparks fly out as a ring of points
	-- that slow and fall (a heavy drag reads as a fuzzy ball)
	e.Speed = NumberRange.new(speed.Max * 0.8, speed.Max)
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Drag = 1.2
	e.Acceleration = Vector3.new(0, -12, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.55), NumberSequenceKeypoint.new(0.7, size * 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Parent = h
	e:Emit(count(amount))
end

-- a word that pops over a duck ("QUACK!") and floats up
local function comicWord(pos: Vector3, text: string, color: Color3, size: number)
	local h = holder(pos, 1.2)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size * 1.6, size * 0.6)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = h
	bb.Parent = h
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.FontFace = LOGO
	l.TextColor3 = color
	l.Rotation = math.random(-12, 12)
	l.Parent = bb
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(18, 30, 74)
	st.Thickness = 3
	st.Parent = l
	local sc = Instance.new("UIScale")
	sc.Scale = 0.2
	sc.Parent = l
	TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(h, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) }):Play()
	TweenService:Create(l, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.75), { TextTransparency = 1 }):Play()
	TweenService:Create(st, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.75), { Transparency = 1 }):Play()
end

local function teamColors(team: string): (Color3, Color3)
	local info = Config.Teams[team]
	if info then
		return info.Color, info.Dark
	end
	return Color3.fromRGB(255, 205, 60), Color3.fromRGB(170, 110, 20)
end

local function splash(local_: Vector3, power: number, big: boolean?)
	Water.splash(Geo.clampInPool(world(local_), 2), power, big)
end

----------------------------------------------------------------------------------------------------
-- Actors: display copies of the ducks, every part anchored and moved with its offset from the root
----------------------------------------------------------------------------------------------------

local STRIP = {
	"LuaSourceContainer",
	"Attachment",
	"Constraint",
	"WeldConstraint",
	"NoCollisionConstraint",
	"JointInstance",
	"ParticleEmitter",
	"Trail",
	"Beam",
	"Sound",
	"BillboardGui", -- name tags (the eye glyphs' SurfaceGuis stay: the cutscene drives its own faces)
	"ScreenGui",
}

local function strip(copy: Model): BasePart?
	for _, d in copy:GetDescendants() do
		for _, class in STRIP do
			if d:IsA(class) then
				if d.Parent then
					d:Destroy()
				end
				break
			end
		end
	end
	local root = copy:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
		end
	end
	return root
end

local function copyOf(model: Model): Model?
	local was = model.Archivable
	model.Archivable = true
	local ok, copy = pcall(function()
		return model:Clone()
	end)
	model.Archivable = was
	if not ok or not copy then
		return nil
	end
	return copy :: Model
end

local function addActor(clone: Model, root: BasePart, role: string, index: number, total: number, source: Model?)
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local frames: { CFrame } = {}
	local base = root.CFrame:Inverse()
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(offsets, base * d.CFrame)
			table.insert(frames, d.CFrame)
		end
	end
	local meshes: { MeshEntry } = {}
	local bodies: { BodyEntry } = {}
	local pupils: { BasePart } = {}
	local glyphs: { TextLabel } = {}
	for _, p in parts do
		local eye = p:GetAttribute("Eye") == true
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			local line = p:GetAttribute("EyeLine")
			table.insert(meshes, {
				Mesh = mesh,
				Base = mesh.Scale,
				BaseOffset = mesh.Offset,
				Eye = eye,
				Wing = WINGS[p.Name] == true,
				Line = if typeof(line) == "number" then line else 0,
			})
		elseif p:IsA("MeshPart") then
			table.insert(bodies, { Part = p, Size = p.Size })
		end
		if p:GetAttribute("Pupil") == true then
			table.insert(pupils, p)
		end
		local g = p:FindFirstChild("Glyph")
		if g and g:IsA("SurfaceGui") then
			g.Enabled = false
			local l = g:FindFirstChildOfClass("TextLabel")
			if l then
				l.Rotation = 0 -- a copy of a spinning @ keeps its tilt
				table.insert(glyphs, l)
			end
		end
	end
	local a: Actor = {
		Role = role,
		Index = index,
		Count = total,
		Source = source,
		Clone = clone,
		Root = root,
		Parts = parts,
		Offsets = offsets,
		Frames = frames,
		Pose = CFrame.identity,
		Squash = 1,
		Glyph = "",
		Meshes = meshes,
		Bodies = bodies,
		Pupils = pupils,
		Glyphs = glyphs,
		ShownGlyph = "",
		ShownSquash = 1,
		ShownBlink = 1,
		Flap = 0,
		ShownFlap = 0,
		BlinkAt = realT + 0.6 + math.random() * 1.6,
	}
	table.insert(actors, a)
	if role == "Scorer" then
		scorer = a
	end
	clone.Parent = scene
	if source then
		local liveRoot = source:FindFirstChild("Root")
		if liveRoot and liveRoot:IsA("BasePart") then
			WaterSurface.setStandIn(liveRoot, root) -- the blob shadow follows the copy
		end
	end
end

local function actorFrom(model: Model, role: string, index: number, total: number)
	if not model.Parent then
		return
	end
	local copy = copyOf(model)
	if not copy then
		return
	end
	local root = strip(copy)
	if not root then
		copy:Destroy()
		return
	end
	DuckModel.neutralFace(copy) -- like Replay: no hidden pupils (blank eyes), mid-blink or squash from the live duck
	copy.Name = model.Name .. "_Celebration"
	addActor(copy, root, role, index, total, model)
end

-- the shop preview's stand-ins: the local player's duck in their equipped colour and hat (or, for
-- the extras, a given free colour and hat)
local function standIn(colorId: string?, hatId: string?): (Model, BasePart)
	local p = Players.LocalPlayer
	local item = Catalog.get(colorId or p:GetAttribute("EquipColor")) or Catalog.get(Config.Shop.Defaults.Color)
	local hat = hatId or p:GetAttribute("EquipHat")
	local finish: DuckModel.Finish? = nil
	if item and (item.Material or item.Reflectance or item.Sparkle) then
		finish = { Material = item.Material, Reflectance = item.Reflectance, Sparkle = item.Sparkle }
	end
	local model = Instance.new("Model")
	model.Name = "CelebrationPreview"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Size = Vector3.one * (Config.Duck.Radius * 2)
	root.Parent = model
	model.PrimaryPart = root
	DuckModel.build(model, root, if item and item.Color then item.Color else Color3.fromRGB(214, 236, 60), if type(hat) == "string" then hat else "None", finish)
	strip(model)
	return model, root
end

local function hidePart(p: Instance)
	if p:IsA("BasePart") and hiddenParts[p] == nil then
		hiddenParts[p] = p.LocalTransparencyModifier
		p.LocalTransparencyModifier = 1
	end
end

local function hideModel(model: Instance)
	hidePart(model)
	for _, d in model:GetDescendants() do
		hidePart(d)
	end
end

-- a never-moving part far below the pool: blob shadows of hidden ducks that aren't in the cast
local function parkShadow(liveRoot: Instance?)
	local folder = scene
	if not folder or not liveRoot or not liveRoot:IsA("BasePart") then
		return
	end
	for _, a in actors do
		if a.Source and a.Source:FindFirstChild("Root") == liveRoot then
			return -- in the cast: its shadow follows the copy
		end
	end
	local park = Instance.new("Part")
	park.Anchored, park.CanCollide, park.CanQuery, park.CanTouch = true, false, false, false
	park.Transparency = 1
	park.CFrame = CFrame.new(0, -1000, 0)
	park.Parent = folder
	WaterSurface.setStandIn(liveRoot, park)
end

-- live ducks out of the shot (all of them, cast or not), with their name tags and team rings
local function hideLive()
	local arena = Workspace:FindFirstChild("Arena")
	local ducks = arena and arena:FindFirstChild("Ducks")
	if not ducks then
		return
	end
	for _, m in ducks:GetChildren() do
		if m:IsA("Model") then
			hideModel(m)
			parkShadow(m:FindFirstChild("Root"))
		end
	end
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if pg then
		for _, child in pg:GetChildren() do
			if child:IsA("BillboardGui") and child.Enabled then
				local adornee = child.Adornee
				if adornee and adornee:IsDescendantOf(ducks) then
					child.Enabled = false
					table.insert(hiddenTags, child)
				end
			end
		end
	end
	local fx = Workspace:FindFirstChild("LocalFx")
	if fx then
		fxFolder = fx
		fx.Parent = nil
	end
end

----------------------------------------------------------------------------------------------------
-- Poses (stage space: the duck faces -Z; Y is the duck's centre above the water)
----------------------------------------------------------------------------------------------------

local FLOAT = C.FloatY
local FACE_BACK = CFrame.Angles(0, math.pi, 0) -- facing +Z (toward the goal)

local function bob(t: number, phase: number): number
	return 0.12 * math.sin(t * 3.1 + phase)
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- a duck facing `target` from `pos` (flat)
local function facing(pos: Vector3, target: Vector3): CFrame
	local d = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
	if d.Magnitude < 0.01 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, pos + d)
end

local function mateSpot(i: number): Vector3
	local spots = C.MateSpots
	local s = spots[((i - 1) % #spots) + 1]
	local ring = (i - 1) // #spots
	return s + Vector3.new(math.sign(s.X) * ring * 5, 0, ring * 3)
end

-- a flapping beat for wings: 0..1 at `rate` flaps per second
local function flapAt(t: number, rate: number): number
	return 0.5 + 0.5 * math.sin(t * rate * TAU)
end

-- a hop cycle: height, squash and wing flap at time k into a hop of `period` seconds (airborne for
-- the first 75%, then a landing squash that settles)
local function hopCycle(k: number, period: number, height: number): (number, number, number)
	local air = period * 0.75
	if k < air then
		local u = k / air
		local y = 4 * height * u * (1 - u)
		-- stretched leaving and arriving, round at the top
		local sy = 1 + 0.16 * (1 - math.sin(math.pi * u))
		return y, sy, math.sin(math.pi * u)
	end
	local s = k - air
	return 0, 1 - 0.22 * math.exp(-s * 18) * math.cos(s * 22), 0
end

-- teammates cheering: bob, then hop with squash, stretch and flapping wings once `from` has passed.
-- Each mate has its own rhythm so they never move in lockstep.
local function cheer(a: Actor, i: number, t: number, from: number): CFrame
	local base = mateSpot(i)
	local phase = i * 1.7
	local y = FLOAT + bob(t, phase)
	local roll = 0.06 * math.sin(t * 4.3 + phase)
	if t > from then
		local period = 0.58 + (i % 3) * 0.09
		local h = t - from - i * 0.21 -- each mate starts a beat later, from the ground
		if h > 0 then
			local hy, sy, fl = hopCycle(h % period, period, 1.9 + (i % 2) * 0.5)
			y += hy
			a.Squash = sy
			a.Flap = fl
			roll += 0.12 * math.sin(h * TAU / period + phase) * smooth01(h / 0.3)
		end
		a.Glyph = "Happy"
	end
	return facing(Vector3.new(base.X, y, base.Z), Vector3.new(0, y, -14)) * CFrame.Angles(0, 0, roll)
end

local function poseQuackuuu(a: Actor, t: number): CFrame
	local m = move
	local leapAt = num(m.LeapAt, 1.05)
	local air = num(m.LeapTime, 1)
	local land = leapAt + air
	if a.Role ~= "Scorer" then
		return cheer(a, a.Index, t, land + 0.1)
	end
	local crouch = 0.32 -- anticipation before the leap
	local sink = 0.65
	if t < leapAt - crouch then
		-- swims in, slowing down, with a waddle
		local u = easeOut(t / math.max(0.01, leapAt - crouch))
		local z = num(m.SwimFrom, 9) * (1 - u)
		local waddle = 0.1 * math.sin(t * 9) * (1 - 0.6 * u)
		a.Flap = 0.15 * flapAt(t, 3)
		return at(0, FLOAT + bob(t, 0), z) * CFrame.Angles(-0.05, 0, waddle)
	elseif t < leapAt then
		-- anticipation: sinks and squashes down, nose dipping, wings tucked
		local u = smooth01((t - (leapAt - crouch)) / crouch)
		a.Squash = 1 - 0.24 * u
		return at(0, FLOAT - sink * u, 0) * CFrame.Angles(-0.2 * u, 0, 0)
	elseif t < land then
		local u = (t - leapAt) / air
		-- from the crouch height back to the float line, on a parabola
		local y = (FLOAT - sink) * (1 - u) + FLOAT * u + 4 * num(m.LeapHeight, 10) * u * (1 - u)
		local yaw = num(m.Spins, 1) * TAU * smoother01((u - 0.08) / 0.8)
		local bank = 0.3 * math.sin(math.pi * u)
		local dipOut = -0.2 * (1 - smooth01(u / 0.1)) -- the crouch's nose dip eases out
		local lean = math.rad(num(m.ChestOut, 28)) * smooth01((u - 0.55) / 0.45)
		-- stretched off the water, round at the top, stretched again falling
		a.Squash = 1 + 0.32 * math.exp(-u * 9) + 0.12 * smooth01((u - 0.8) / 0.2)
		a.Flap = flapAt(t, 7) * hump(u, 0, 1)
		return at(0, y, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(lean + dipOut, 0, bank)
	end
	-- the landing: a hard squash that springs back with overshoot, then the shout pose
	local s = t - land
	local dip = -0.75 * math.exp(-s * 6) * math.sin(s * 13)
	local lean = math.rad(num(m.ChestOut, 28))
	local shoutAt = num(m.ShoutAt, land)
	local shouting = t >= shoutAt and t < shoutAt + 1.5
	local shout = if shouting then 0.03 * math.sin(t * 55) else 0
	a.Squash = 1 - spring(s, 0.36, 7, 15)
	if shouting then
		a.Squash += 0.1 * smooth01((t - shoutAt) / 0.15) -- chest puffed out for the shout
		a.Flap = 0.85 + 0.15 * math.sin(t * 40)
	else
		a.Flap = 0.6 * math.exp(-s * 3)
	end
	if t >= shoutAt - 0.05 then
		a.Glyph = "Happy"
	end
	return at(0, FLOAT + dip + bob(t, 0) * 0.5, 0) * CFrame.Angles(lean + shout, shout * 0.6, 0)
end

local function attackPos(a: Actor): Vector3
	if a.Role == "Scorer" then
		return Vector3.new(0, 0, -1)
	elseif a.Role == "Mate" then
		local side = if a.Index % 2 == 1 then -1 else 1
		local rank = (a.Index + 1) // 2
		return Vector3.new(side * 6 * rank, 0, 1.5 * rank)
	end
	local spread = num(C.FoeSpread, 7)
	return Vector3.new((a.Index - (a.Count + 1) / 2) * spread, 0, -num(C.FoeLine, 15))
end

-- a quack at `tb`: a quick breath in (leaning back, stretched tall) then the beak thrusts forward
-- with the body squashing behind it. Returns forward offset (z), pitch, squash and wing flap.
local function quack(t: number, tb: number, power: number): (number, number, number, number)
	local inhale = hump(t, tb - 0.2, tb + 0.02)
	local thrust = 0
	local k = t - tb
	if k > 0 and k < 0.5 then
		-- fast out, slower back
		thrust = if k < 0.08 then easeOut(k / 0.08) else 1 - smooth01((k - 0.08) / 0.42)
	end
	local dz = (0.35 * inhale - 1.1 * thrust) * power
	local pitch = (0.16 * inhale - 0.3 * thrust) * power
	local sy = 1 + (0.12 * inhale - 0.16 * thrust) * power
	local flap = math.max(inhale * 0.3, thrust)
	return dz, pitch, sy, flap
end

local function poseQuackAttack(a: Actor, t: number): CFrame
	local m = move
	local beats: { number } = m.Beats or { 1.2, 1.85, 2.5 }
	local mega = num(m.MegaAt, 3.35)
	local p = attackPos(a)
	local phase = a.Index * 1.3 + (if a.Role == "Foe" then 4 else 0)
	if a.Role ~= "Foe" then
		local intro = easeOut(t / 1.0)
		local z = p.Z + 4 * (1 - intro)
		local y = FLOAT + bob(t, phase)
		local dz, pitch, sy, flap = 0, 0, 1, 0.15 * flapAt(t, 2.5 + a.Index * 0.3)
		for _, tb in beats do
			local qz, qp, qs, qf = quack(t, tb + a.Index * 0.04, 1)
			dz += qz
			pitch += qp
			sy += qs - 1
			flap = math.max(flap, qf)
		end
		local qz, qp, qs, qf = quack(t, mega, 1.7)
		dz += qz
		pitch += qp
		sy += qs - 1
		flap = math.max(flap, qf)
		y += 1.0 * hump(t, mega - 0.15, mega + 0.45)
		if t > mega + 0.9 then
			-- the win: hopping, happy
			local period = 0.6 + (a.Index % 3) * 0.08
			local h = t - mega - 0.9 - a.Index * 0.17
			if h > 0 then
				local hy, hs, hf = hopCycle(h % period, period, 1.5)
				y += hy
				sy = hs
				flap = math.max(flap, hf)
			end
			a.Glyph = "Happy"
		end
		a.Squash = sy
		a.Flap = flap
		return at(p.X, y, z + dz) * CFrame.Angles(pitch, 0, 0.06 * math.sin(t * 4 + phase))
	end
	-- the other team: drifts in, flinches back on every quack (squashing as it ducks), then gets
	-- blown away tumbling and lands dazed. (A positive X turn tips the nose up: leaning back.)
	local intro = easeOut(t / 1.0)
	local z = p.Z - 4 * (1 - intro)
	local y = FLOAT + bob(t, phase)
	local pitch = 0
	local yaw = 0
	local roll = 0.05 * math.sin(t * 3 + phase)
	local sy = 1
	local flinch = num(m.Flinch, 1.4)
	for i, tb in beats do
		local k = t - tb - 0.12
		if k > 0 then
			z -= flinch * easeOut(k / 0.25)
			pitch += 0.35 * math.exp(-k * 6) * (1 + i * 0.2)
			y += 0.6 * hump(k, 0, 0.3)
			sy -= spring(k, 0.14, 9, 18)
		end
	end
	local k = t - mega - 0.1
	if k > 0 then
		local fly = 0.95
		local u = math.clamp(k / fly, 0, 1)
		z -= num(m.BlowBack, 9) * easeOut(u)
		y += 24 * u * (1 - u) -- up to 6 studs
		pitch = (TAU + 0.5) * smoother01(u) -- one tumble over backwards, ending leaning back
		yaw = (a.Index - (a.Count + 1) / 2) * 0.9 * smooth01(u)
		roll += 0.4 * math.sin(u * math.pi)
		sy = 1 + 0.18 * math.exp(-u * 6)
		a.Flap = flapAt(t, 9) * (1 - u) -- flailing
		if k > fly then
			local s = k - fly
			pitch = 0.5 + 0.15 * math.sin(s * 3) -- dazed, leaning back
			y = FLOAT + bob(t, phase) - 0.3 * smooth01(s / 0.3)
			sy = 1 - spring(s, 0.25, 8, 16)
			a.Glyph = "Spiral"
		end
	end
	a.Squash = sy
	return at(p.X, y, z) * FACE_BACK * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
end

local function geyserMate(a: Actor, t: number): CFrame
	local m = move
	local count_ = math.max(1, a.Count)
	local ang = math.pi * 0.62 + (a.Index - 1) / math.max(1, count_ - 1) * math.pi * 0.76
	if count_ == 1 then
		ang = math.pi
	end
	-- angle measured from -Z round the scorer: behind-left to behind-right of the camera's view
	local r = num(m.MateRing, 9)
	local pos = Vector3.new(math.sin(ang) * r, 0, -math.cos(ang) * r)
	local y = FLOAT + bob(t, a.Index)
	local land = num(m.LandAt, 3.4)
	local launch = num(m.LaunchAt, 1.1)
	local push = 0
	if t > land then
		-- the flop's wave lifts them and pushes them back, then they cheer
		local s = t - land - a.Index * 0.05
		y += 2.6 * hump(s, 0, 0.55) + 0.9 * hump(s, 0.55, 0.9)
		push = 2.5 * easeOut(s / 0.5)
		a.Flap = hump(s, 0, 0.9)
		if s > 0.9 then
			local period = 0.6 + (a.Index % 3) * 0.08
			local h = s - 0.9 - a.Index * 0.2
			if h > 0 then
				local hy, hs, hf = hopCycle(h % period, period, 1.4)
				y += hy
				a.Squash = hs
				a.Flap = hf
			end
			a.Glyph = "Happy"
		end
	end
	local out = pos.Unit * push
	local look = facing(pos + out + Vector3.new(0, y, 0), Vector3.new(0, y, 0))
	-- watching the scorer fly: lean back while it's up there
	local up = if t > launch and t < land then 0.45 * smooth01((t - launch) / 0.4) * (1 - smooth01((t - land + 0.4) / 0.4)) else 0
	return look * CFrame.Angles(up, 0, 0.07 * math.sin(t * 4 + a.Index))
end

local FLOP = -1.35 -- the belly flop: nose down, lying flat on the water

local function poseGeyser(a: Actor, t: number): CFrame
	local m = move
	if a.Role ~= "Scorer" then
		return geyserMate(a, t)
	end
	local sink = num(m.SinkAt, 0.7)
	local launch = num(m.LaunchAt, 1.1)
	local apex = num(m.Apex, 2.25)
	local land = num(m.LandAt, 3.4)
	local height = num(m.Height, 26)
	local depth = 3.4
	local spinRate = 2
	if t < sink then
		-- the water boils under it: a nervous jitter growing, eyes wide
		local jitter = 0.06 * smooth01(t / sink)
		a.Flap = 0.3 * flapAt(t, 6) * smooth01(t / sink)
		return at(math.sin(t * 47) * jitter, FLOAT + bob(t, 0), math.cos(t * 41) * jitter) * CFrame.Angles(0, 0, math.sin(t * 30) * jitter)
	elseif t < launch then
		-- pulled under, squashing as it goes
		local u = smooth01((t - sink) / (launch - sink))
		a.Squash = 1 - 0.2 * u
		return at(0, FLOAT - depth * u, 0) * CFrame.Angles(-0.2 * u, 0, 0)
	end
	local flipFrom, flipTo = apex - 0.35, apex + 0.45
	local spin = (math.min(t, land) - launch) * spinRate
	if t < apex then
		-- blasted up: stretched long by the speed, easing off near the top
		local u = easeOut((t - launch) / (apex - launch))
		local y = (FLOAT - depth) + (height - (FLOAT - depth)) * u
		local flip = TAU * smoother01((t - flipFrom) / (flipTo - flipFrom))
		local k = (t - launch) / (apex - launch)
		a.Squash = 1 + 0.4 * (1 - k) * (1 - k)
		a.Flap = flapAt(t, 6) * smooth01((k - 0.5) / 0.5)
		return at(0, y, 0) * CFrame.Angles(0, spin, 0) * CFrame.Angles(-flip, 0, 0)
	elseif t < land then
		-- the fall: after the flip it spreads out flat (wings wide) for the belly flop
		local u = easeIn((t - apex) / (land - apex))
		local y = height + (FLOAT - 0.35 - height) * u
		local flip = TAU * smoother01((t - flipFrom) / (flipTo - flipFrom))
		local spread = smooth01((t - flipTo) / math.max(0.05, land - flipTo - 0.1))
		a.Flap = 1 - 0.3 * spread + 0.3 * spread * flapAt(t, 8)
		a.Squash = 1 + 0.1 * smooth01((u - 0.7) / 0.3)
		a.Glyph = if spread > 0.5 then "Happy" else ""
		return at(0, y, 0) * CFrame.Angles(0, spin, 0) * CFrame.Angles(-flip + FLOP * spread, 0, 0)
	end
	-- SPLAT: lands flat on its belly, jiggles, then springs back upright, dizzy
	local s = t - land
	local hold = 0.42
	local yaw = spin + s * 0.6
	if s < hold then
		local jiggle = spring(s, 0.12, 6, 30)
		a.Squash = 1 - spring(s, 0.3, 6, 24) -- flattened by the impact (along its length while it lies flat)
		a.Flap = 1
		a.Glyph = "Spiral"
		return at(0, FLOAT - 0.35 - 0.3 * math.exp(-s * 6) * math.sin(s * 12), 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(FLOP + jiggle, 0, 0)
	end
	local r = s - hold
	local up = smoother01(r / 0.35)
	local pitch = FLOP * (1 - up) + wobble(r - 0.35, 0.22, 5, 10) -- upright with a wobble past it
	local rise = -0.35 * (1 - up)
	local bounce = if r > 0.35 then -0.25 * math.exp(-(r - 0.35) * 6) * math.sin((r - 0.35) * 14) else 0
	a.Squash = 1 - wobble(r - 0.3, 0.2, 7, 16)
	a.Flap = 0.5 * math.exp(-r * 3)
	a.Glyph = "Spiral"
	return at(0, FLOAT + rise + bounce, 0)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(pitch + 0.1 * math.sin(r * 2.4), 0, 0.3 * up + 0.08 * math.sin(r * 1.7))
end

local POSES: { [string]: (Actor, number) -> CFrame } = {
	Quackuuu = poseQuackuuu,
	QuackAttack = poseQuackAttack,
	Geyser = poseGeyser,
}

----------------------------------------------------------------------------------------------------
-- Moments (each fires once when the cutscene time passes it)
----------------------------------------------------------------------------------------------------

local function once(name: string, time: number): boolean
	if fired[name] or ct < time then
		return false
	end
	fired[name] = true
	return true
end

local function showShout(text: string, color: Color3)
	shoutLabel.Text = text
	shoutLabel.Visible = true
	shoutLabel.TextTransparency = 0
	local h = TextFx.get(shoutLabel)
	if h then
		h:setColors(WHITE, color)
	end
	shoutScale.Scale = 2.4
	shoutLabel.Rotation = -6
	local t1 = TweenService:Create(shoutScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
	table.insert(uiTweens, t1)
	t1:Play()
	TextFx.shine(shoutLabel, 0.6)
	local my = token
	task.delay(1.6, function()
		if my ~= token then
			return
		end
		local t2 = TweenService:Create(shoutScale, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.01 })
		table.insert(uiTweens, t2)
		t2:Play()
	end)
end

local function climax(color: Color3)
	if once("shout", num(move.ShoutAt, 2)) then
		showShout(tostring(move.Shout or "GOAL!"), color)
		shake += 0.9
		local s = scorer
		if s then
			local pos = stage * s.Pose
			burstEmitter(pos.Position + Vector3.new(0, 2, 0), SPARK, { WHITE, color, Color3.fromRGB(255, 220, 80) }, 70, NumberRange.new(25, 50), 1.6, 1.4)
		end
	end
end

local function momentsQuackuuu(color: Color3)
	local m = move
	local leap = num(m.LeapAt, 1.05)
	local land = leap + num(m.LeapTime, 1)
	if once("takeoff", leap) then
		splash(Vector3.new(0, 0, 0), 1.3)
		Audio.play("CelebWhoosh")
	end
	if once("land", land) then
		splash(Vector3.new(0, 0, 0), 3, true)
		shockwave(world(Vector3.new(0, 0.3, 0)), stage.UpVector, WHITE, 34, 0.7)
		shockwave(world(Vector3.new(0, 0.3, 0)), stage.UpVector, color, 22, 0.5)
		Audio.play("BigSplash")
		Audio.play("CelebShout")
		shake += 1.2
	end
	climax(color)
end

local function momentsQuackAttack(color: Color3)
	local m = move
	local beats: { number } = m.Beats or {}
	local mega = num(m.MegaAt, 3.35)
	local foeZ = -num(C.FoeLine, 15)
	for i, tb in beats do
		if once("beat" .. i, tb + 0.05) then
			Audio.play("CelebQuack")
			shake += 0.35
			for _, a in actors do
				if a.Role ~= "Foe" then
					local p = attackPos(a)
					local beak = Vector3.new(p.X, FLOAT + 1.5, p.Z - 2.2)
					soundWave(world(beak), world(Vector3.new(p.X * 0.7, FLOAT + 1.6, foeZ + 1)), color, 7 + i * 1.5, 0.45)
					comicWord(world(beak + Vector3.new(0, 2.6, 0)), "QUACK!", if i % 2 == 0 then Color3.fromRGB(255, 220, 70) else WHITE, 4 + i * 0.6)
				end
			end
		end
	end
	if once("mega", mega + 0.05) then
		Audio.play("CelebQuack")
		Audio.play("CelebWhoosh")
		shake += 1.1
		local beak = Vector3.new(0, FLOAT + 2.4, -3.2)
		soundWave(world(beak), world(Vector3.new(0, FLOAT + 2, foeZ - 2)), WHITE, 26, 0.5)
		soundWave(world(beak), world(Vector3.new(0, FLOAT + 2, foeZ - 2)), color, 18, 0.42)
		comicWord(world(beak + Vector3.new(0, 3.5, 0)), "QUAAACK!!", Color3.fromRGB(255, 220, 70), 8)
	end
	if once("blown", mega + 1.05) then
		for _, a in actors do
			if a.Role == "Foe" then
				local p = attackPos(a)
				splash(Vector3.new(p.X, 0, p.Z - num(m.BlowBack, 9)), 1.8)
			end
		end
		Audio.play("BigSplash")
		shake += 0.5
	end
	climax(color)
end

local function setColumn(bottom: number, top: number)
	local c = column
	local cap = columnTop
	if not c or not cap then
		return
	end
	local h = top - bottom
	if h < 0.2 then
		c.Transparency = 1
		cap.Transparency = 1
		return
	end
	c.Transparency = 0.25
	cap.Transparency = 0.15
	local r = num(move.ColumnRadius, 3.2)
	c.Size = Vector3.new(h, r * 2, r * 2)
	c.CFrame = stage * CFrame.new(0, bottom + h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	-- the foamy cap sits under the duck, not round it (it used to hide the duck on the way up)
	cap.Size = Vector3.new(r * 2.2, r * 1.1, r * 2.2)
	cap.CFrame = stage * CFrame.new(0, top - r * 0.3, 0)
	local e = cap:FindFirstChildOfClass("ParticleEmitter")
	if e then
		e.Enabled = h > 2
	end
end

local function buildGeyser()
	local function waterPart(shape: Enum.PartType): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(200, 238, 255)
		p.Reflectance = 0.15
		p.Transparency = 1
		p.CastShadow = false
		p.Parent = scene
		return p
	end
	column = waterPart(Enum.PartType.Cylinder)
	local cap = waterPart(Enum.PartType.Ball)
	cap.Color = Color3.fromRGB(240, 250, 255)
	columnTop = cap
	local spray = Instance.new("ParticleEmitter")
	spray.Texture = SPARK
	spray.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	spray.LightEmission = 0.4
	spray.Rate = 90 * FX_SCALE
	spray.Speed = NumberRange.new(12, 26)
	spray.SpreadAngle = Vector2.new(70, 70)
	spray.Lifetime = NumberRange.new(0.6, 1.1)
	spray.Acceleration = Vector3.new(0, -60, 0)
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0.2) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	spray.Enabled = false
	spray.Parent = cap
	-- boiling water before the launch
	local h = holder(world(Vector3.new(0, 0.2, 0)), 30)
	local b = Instance.new("ParticleEmitter")
	b.Texture = BUBBLE
	b.Color = ColorSequence.new(WHITE)
	b.LightEmission = 0.3
	b.Rate = 0
	b.Speed = NumberRange.new(3, 8)
	b.SpreadAngle = Vector2.new(60, 60)
	b.Lifetime = NumberRange.new(0.4, 0.8)
	b.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.1) })
	b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	b.Acceleration = Vector3.new(0, -10, 0)
	b.Parent = h
	b.Shape = Enum.ParticleEmitterShape.Disc
	b.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	h.Size = Vector3.new(7, 0.2, 7)
	bubbles = b
	-- dizzy stars over the scorer's head after the belly flop: little glowing stars on a tilted orbit
	for i = 1, 3 do
		local st = Instance.new("Part")
		st.Name = "DizzyStar"
		st.Shape = Enum.PartType.Ball
		st.Anchored = true
		st.CanCollide = false
		st.CanQuery = false
		st.CanTouch = false
		st.CastShadow = false
		st.Material = Enum.Material.Neon
		st.Color = if i == 2 then Color3.fromRGB(255, 250, 210) else Color3.fromRGB(255, 214, 60)
		st.Size = Vector3.one * 0.5
		st.Transparency = 1
		local glint = Instance.new("ParticleEmitter")
		glint.Texture = SPARK
		glint.Color = ColorSequence.new(Color3.fromRGB(255, 236, 140))
		glint.LightEmission = 1
		glint.Rate = 10
		glint.Lifetime = NumberRange.new(0.25, 0.45)
		glint.Speed = NumberRange.new(0)
		glint.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		glint.Enabled = false
		glint.Parent = st
		st.Parent = scene
		table.insert(starParts, st)
	end
end

local function momentsGeyser(color: Color3)
	local m = move
	local launch = num(m.LaunchAt, 1.1)
	local apex = num(m.Apex, 2.25)
	local land = num(m.LandAt, 3.4)
	local b = bubbles
	if b then
		b.Rate = if ct >= num(m.BubbleFrom, 0.1) and ct < launch then 140 * FX_SCALE else 0
	end
	if once("rumble", num(m.BubbleFrom, 0.1)) then
		shake += 0.25
	end
	if once("sink", num(m.SinkAt, 0.7)) then
		Water.diveSplash(world(Vector3.zero), 1)
	end
	if once("launch", launch) then
		Water.burst(world(Vector3.zero), 1.2)
		splash(Vector3.zero, 3, true)
		Audio.play("CelebGeyser")
		Audio.play("CelebWhoosh")
		shake += 1
	end
	if once("apex", apex - 0.1) then
		local s = scorer
		if s then
			burstEmitter((stage * s.Pose).Position, SPARK, { WHITE, color, Color3.fromRGB(255, 220, 80) }, 120, NumberRange.new(30, 60), 1.8, 1.6)
		end
	end
	-- the column follows the duck up, then falls back down
	local s = scorer
	if s then
		local y = s.Pose.Position.Y
		if ct >= launch and ct < apex then
			setColumn(-2, math.max(0, y - 2.4))
		elseif ct >= apex and ct < land + 0.4 then
			local u = smooth01((ct - apex) / (land + 0.4 - apex))
			local top = num(m.Height, 26) - 2.4
			setColumn(-2, top * (1 - u))
		else
			setColumn(0, 0)
		end
	end
	if once("flop", land) then
		splash(Vector3.zero, 3.5, true)
		Water.burst(world(Vector3.zero), 1)
		shockwave(world(Vector3.new(0, 0.3, 0)), stage.UpVector, WHITE, 44, 0.8)
		shockwave(world(Vector3.new(0, 0.3, 0)), stage.UpVector, color, 28, 0.6)
		Audio.play("BigSplash")
		shake += 1.5
	end
	starsOn = ct > land + 0.3
	climax(color)
end

local MOMENTS: { [string]: (Color3) -> () } = {
	Quackuuu = momentsQuackuuu,
	QuackAttack = momentsQuackAttack,
	Geyser = momentsGeyser,
}

----------------------------------------------------------------------------------------------------
-- Camera
----------------------------------------------------------------------------------------------------

local function speedAt(t: number): number
	return CutsceneTime.speedAt(move, t)
end

local function vec(v: any, fallback: Vector3): Vector3
	return if typeof(v) == "Vector3" then v else fallback
end

local function updateCamera(dt: number)
	local shots = move.Shots
	if type(shots) ~= "table" or #shots == 0 then
		return
	end
	local idx = #shots
	for i, s in shots do
		if ct < num(s.T1, 0) then
			idx = i
			break
		end
	end
	local s = shots[idx]
	if idx ~= shotIndex then
		shotIndex = idx
		lookSmooth = nil -- a cut
	end
	local t0, t1 = num(s.T0, 0), num(s.T1, 1)
	local u = smoother01((ct - t0) / math.max(0.01, t1 - t0))
	local from = vec(s.From, Vector3.new(0, 3, -16))
	local to = vec(s.To, from)
	local pos = from:Lerp(to, u)
	local look = vec(s.Look, Vector3.new(0, 1.5, 0))
	if s.Track == true then
		local sc = scorer
		if sc then
			look += Vector3.new(sc.Pose.Position.X, sc.Pose.Position.Y - FLOAT, sc.Pose.Position.Z)
			-- FollowY: the camera itself climbs with the scorer (the Geyser flight stays in frame)
			pos += Vector3.new(0, math.max(0, sc.Pose.Position.Y - FLOAT) * num(s.FollowY, 0), 0)
		end
	end
	local smoothed = lookSmooth
	if smoothed then
		smoothed = smoothed:Lerp(look, math.min(1, dt * 7))
	else
		smoothed = look
	end
	lookSmooth = smoothed
	local fov0 = num(s.Fov, 55)
	local fov = fov0 + (num(s.FovTo, fov0) - fov0) * u
	local wpos = world(pos)
	wpos = Vector3.new(wpos.X, math.max(wpos.Y, Geo.WaterY + 0.5), wpos.Z)
	local cf = CFrame.lookAt(wpos, world(smoothed))
	-- handheld sway plus the decaying impact shake
	shake = math.max(0, shake - dt * C.ShakeDecay * math.max(shake, 0.3))
	local sway = math.rad(0.18)
	local amp = sway + math.rad(1) * shake
	cf *= CFrame.Angles(math.sin(realT * 1.3) * amp + math.sin(realT * 23.1) * math.rad(0.8) * shake, math.cos(realT * 1.1) * amp + math.cos(realT * 19.7) * math.rad(0.8) * shake, 0)
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = cf
	cam.FieldOfView = fov + shake * 4
end

----------------------------------------------------------------------------------------------------
-- UI: letterbox, title card, the shout word
----------------------------------------------------------------------------------------------------

local function frame(parent: Instance, size: UDim2, pos: UDim2, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function text(parent: Instance, value: string, font: Font, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = value
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = WHITE
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function buildUi()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = Instance.new("ScreenGui")
	gui.Name = "GoalCutscene"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4 -- under the HUD (5): its logo and the skip pill sit on the bars
	gui.Enabled = false
	gui.Parent = pg
	local navy = Config.Replay.Letterbox.Color
	topBar = frame(gui, UDim2.fromScale(1, C.Letterbox), UDim2.fromScale(0, -C.Letterbox), navy, 0)
	bottomBar = frame(gui, UDim2.fromScale(1, C.Letterbox), UDim2.fromScale(0, 1), navy, 0)
	bottomBar.AnchorPoint = Vector2.new(0, 1)

	-- title card, top left under the bar (the bottom belongs to the skip pill and touch buttons)
	card = frame(gui, UDim2.fromOffset(380, 84), UDim2.new(0, -420, C.Letterbox, 16), Config.Replay.Style.Navy, 0.1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card
	local cs = Instance.new("UIStroke")
	cs.Color = WHITE
	cs.Transparency = 0.75
	cs.Thickness = 1.5
	cs.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function rescale()
		local vp = Workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(vp.Y / 720, 0.65, 1.2)
	end
	cardTab = frame(card, UDim2.new(0, 96, 1, 0), UDim2.new(), WHITE, 0)
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 14)
	tc.Parent = cardTab
	cardTabGradient = Instance.new("UIGradient")
	cardTabGradient.Rotation = 90
	cardTabGradient.Parent = cardTab
	local goal = text(cardTab, "GOAL", HEAVY, 15)
	goal.Size = UDim2.new(1, 0, 0, 20)
	goal.Position = UDim2.fromOffset(0, 14)
	goal.TextXAlignment = Enum.TextXAlignment.Center
	TextFx.apply(goal, "Small")
	cardTeam = text(cardTab, "BLUE", LOGO, 26)
	cardTeam.Size = UDim2.new(1, 0, 0, 32)
	cardTeam.Position = UDim2.fromOffset(0, 36)
	cardTeam.TextXAlignment = Enum.TextXAlignment.Center
	TextFx.apply(cardTeam, "Label")
	cardName = text(card, "", LOGO, 28)
	cardName.Size = UDim2.new(1, -116, 0, 36)
	cardName.Position = UDim2.fromOffset(108, 8)
	cardName.TextTruncate = Enum.TextTruncate.AtEnd
	TextFx.apply(cardName, "Title", { thickness = 3, shadowOffset = Vector2.new(0, 3) })
	cardMove = text(card, "", BOLD, 18)
	cardMove.Size = UDim2.new(1, -116, 0, 26)
	cardMove.Position = UDim2.fromOffset(108, 46)
	TextFx.apply(cardMove, "Small")

	-- the big word at the climax
	shoutLabel = Instance.new("TextLabel")
	shoutLabel.Name = "Shout"
	shoutLabel.BackgroundTransparency = 1
	shoutLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	shoutLabel.Position = UDim2.fromScale(0.5, 0.3)
	shoutLabel.Size = UDim2.fromScale(0.8, 0.2)
	shoutLabel.TextScaled = true
	shoutLabel.Text = ""
	shoutLabel.Visible = false
	shoutLabel.Parent = gui
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = C.ShoutTextSize
	limit.Parent = shoutLabel
	shoutScale = Instance.new("UIScale")
	shoutScale.Parent = shoutLabel
	TextFx.apply(shoutLabel, "Title", { thickness = 6, shadowOffset = Vector2.new(0, 8) })

	-- the shop preview's own close pill (in a match the HUD's skip pill is used)
	previewSkip = Instance.new("TextButton")
	previewSkip.Name = "PreviewSkip"
	previewSkip.AnchorPoint = Vector2.new(0.5, 1)
	previewSkip.Position = UDim2.new(0.5, 0, 1, -18)
	previewSkip.Size = UDim2.fromOffset(170, 44)
	previewSkip.BackgroundColor3 = Config.Replay.Style.Navy
	previewSkip.BackgroundTransparency = 0.1
	previewSkip.Text = "Close preview"
	previewSkip.FontFace = LOGO
	previewSkip.TextSize = 20
	previewSkip.TextColor3 = WHITE
	previewSkip.Visible = false
	previewSkip.Parent = gui
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(1, 0)
	pc.Parent = previewSkip
	rescale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

local function uiTween(inst: Instance, info: TweenInfo, goal: { [string]: any })
	local tw = TweenService:Create(inst, info, goal)
	table.insert(uiTweens, tw)
	tw:Play()
end

local function showUi(info: Pending)
	for _, tw in uiTweens do
		tw:Cancel()
	end
	table.clear(uiTweens)
	gui.Enabled = true
	shoutLabel.Visible = false
	local slide = TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	topBar.Position = UDim2.fromScale(0, -C.Letterbox)
	bottomBar.Position = UDim2.fromScale(0, 1 + C.Letterbox)
	uiTween(topBar, slide, { Position = UDim2.fromScale(0, 0) })
	uiTween(bottomBar, slide, { Position = UDim2.fromScale(0, 1) })
	local c1, c2 = teamColors(info.Team)
	cardTabGradient.Color = ColorSequence.new(c1, c2)
	local team = Config.Teams[info.Team]
	cardTeam.Text = if team then team.Name else string.upper(info.Team)
	cardName.Text = info.ScorerName
	local item = Catalog.get(info.Id)
	cardMove.Text = if item then item.Icon .. "  " .. item.Name else info.Id
	local top = math.max(16, GuiService.TopbarInset.Max.Y + 8) -- clear of Roblox's top-bar buttons
	card.Position = UDim2.new(0, -420, C.Letterbox, top)
	local my = token
	task.delay(C.CardDelay, function()
		if my ~= token then
			return
		end
		uiTween(card, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0, 24, C.Letterbox, top) })
		task.delay(C.CardHold, function()
			if my ~= token then
				return
			end
			uiTween(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0, -420, C.Letterbox, top) })
		end)
	end)
end

local function hideUi()
	for _, tw in uiTweens do
		tw:Cancel()
	end
	table.clear(uiTweens)
	gui.Enabled = false
	shoutLabel.Visible = false
	previewSkip.Visible = false
	gui.DisplayOrder = 4
	for _, g in previewHidden do
		if g.Parent then
			g.Enabled = true
		end
	end
	table.clear(previewHidden)
end

----------------------------------------------------------------------------------------------------
-- Play / stop
----------------------------------------------------------------------------------------------------

-- the dizzy stars orbit over the scorer's head, popping in one after another
function updateStars()
	local sc = scorer
	if #starParts == 0 or not sc then
		return
	end
	local head = (stage * sc.Pose).Position + Vector3.new(0, 3.2, 0)
	for i, st in starParts do
		local on = starsOn
		local ang = realT * 5 + (i - 1) * TAU / #starParts
		local off = CFrame.Angles(0.35, 0, 0.2) * Vector3.new(math.cos(ang) * 1.5, 0, math.sin(ang) * 1.5)
		st.CFrame = CFrame.new(head + off)
		local want = if on then 0 else 1
		if st.Transparency ~= want then
			st.Transparency = want
			local e = st:FindFirstChildOfClass("ParticleEmitter")
			if e then
				e.Enabled = on
			end
		end
	end
end

-- eyes: a glyph over them (^ ^ happy, @ @ dizzy) or pupils, blinks now and then, and the mesh
-- squash. Only writes what changed.
function applyFace(a: Actor, sy: number)
	local glyph = a.Glyph
	if glyph ~= a.ShownGlyph then
		a.ShownGlyph = glyph
		local text = if glyph ~= "" then (Config.Expressions.Glyphs :: { [string]: string })[glyph] or "" else ""
		for _, l in a.Glyphs do
			l.Text = text
			local g = l.Parent
			if g and g:IsA("SurfaceGui") then
				g.Enabled = text ~= ""
			end
		end
		for _, p in a.Pupils do
			p.Transparency = if text ~= "" then 1 else 0
		end
	end
	local blink = 1
	if glyph == "" then
		local since = realT - a.BlinkAt
		if since >= 0 then
			blink = 1 - 0.92 * hump(since, 0, BLINK_TIME)
			if since > BLINK_TIME then
				a.BlinkAt = realT + 1.8 + math.random() * 2.2
			end
		end
	end
	local flap = math.clamp(a.Flap, 0, 1)
	if math.abs(sy - a.ShownSquash) < 0.002 and math.abs(blink - a.ShownBlink) < 0.01 and math.abs(flap - a.ShownFlap) < 0.01 then
		return
	end
	a.ShownSquash, a.ShownBlink, a.ShownFlap = sy, blink, flap
	local sx = 1 / math.sqrt(sy)
	-- the v3 duck (MeshPart body) only has short free wing tips: they spread and lift less
	local v3 = #a.Bodies > 0
	local spread = if v3 then Config.Duck3.WingSpread else 0.5
	local lift = if v3 then Config.Duck3.WingLift else 0.35
	for _, e in a.Meshes do
		if e.Wing then
			-- wings spread out and lift: wider, a little thinner, raised
			e.Mesh.Scale = Vector3.new(e.Base.X * sx * (1 + spread * flap), e.Base.Y * sy * (1 - 0.15 * flap), e.Base.Z * sx)
			e.Mesh.Offset = e.BaseOffset + Vector3.new(0, lift * flap, 0)
		else
			local ey = if e.Eye then sy * blink else sy
			e.Mesh.Scale = Vector3.new(e.Base.X * sx, e.Base.Y * ey, e.Base.Z * sx)
			if e.Line ~= 0 then
				-- v3: the blink closes this piece onto the eyeballs' line, not about its own centre
				e.Mesh.Offset = e.BaseOffset + Vector3.new(0, e.Line * (1 - blink) * sy, 0)
			end
		end
	end
	for _, b in a.Bodies do
		b.Part.Size = Vector3.new(b.Size.X * sx, b.Size.Y * sy, b.Size.Z * sx)
	end
end

-- particles follow the slow motion
function retime(speed: number)
	local k = math.clamp(speed, 0.05, 1)
	for i = #timed, 1, -1 do
		local e = timed[i]
		if e.Parent then
			e.TimeScale = k
		else
			table.remove(timed, i)
		end
	end
end

local function render(dt: number)
	if not playing then
		return
	end
	realT += dt
	local length = num(move.Length, 5)
	if ct < length then
		ct = math.min(length, ct + dt * speedAt(ct))
	end
	local poseFn = POSES[current and current.Id or ""] or poseQuackuuu
	for _, a in actors do
		a.Squash = 1
		a.Glyph = ""
		a.Flap = 0
		a.Pose = poseFn(a, ct)
		local sy = math.clamp(a.Squash, 0.45, 1.8)
		local wcf = stage * a.Pose
		if math.abs(sy - 1) < 0.002 then
			for i, off in a.Offsets do
				a.Frames[i] = wcf * off
			end
		else
			-- squash and stretch about the duck's bottom, volume kept
			local sx = 1 / math.sqrt(sy)
			for i, off in a.Offsets do
				local q = off.Position
				a.Frames[i] = wcf * CFrame.new(q.X * sx, PIVOT + (q.Y - PIVOT) * sy, q.Z * sx) * off.Rotation
			end
		end
		Workspace:BulkMoveTo(a.Parts, a.Frames, Enum.BulkMoveMode.FireCFrameChanged)
		applyFace(a, sy)
	end
	updateStars()
	retime(speedAt(ct))
	local info = current
	if info then
		local c1 = teamColors(info.Team)
		local fn = MOMENTS[info.Id]
		if fn then
			fn(c1)
		end
	end
	updateCamera(dt)
	if isPreview and ct >= length and realT > length + 0.6 then
		GoalCutscene.finish()
	end
end

-- Everything back: clones, live models, tags, rings, shadows, the camera, the HUD.
function GoalCutscene.stop()
	if not playing then
		pending = nil
		return
	end
	playing = false
	token += 1
	RunService:UnbindFromRenderStep(RENDER_NAME)
	for p, v in hiddenParts do
		p.LocalTransparencyModifier = v
	end
	table.clear(hiddenParts)
	for _, tag in hiddenTags do
		tag.Enabled = true
	end
	table.clear(hiddenTags)
	WaterSurface.clearStandIns()
	local fx = fxFolder
	if fx and fx.Parent == nil then
		fx.Parent = Workspace
	end
	fxFolder = nil
	local folder = scene
	if folder then
		folder:Destroy()
	end
	scene = nil
	table.clear(actors)
	scorer = nil
	column, columnTop, bubbles = nil, nil, nil
	starsOn = false
	table.clear(starParts)
	table.clear(timed)
	current = nil
	move = nil
	pending = nil
	if not isPreview then
		Hud.hideReplay(false)
	end
	hideUi()
	CameraRig.resume()
	isPreview = false
end

-- Leave under a wipe (the preview's end, or the server moving on without a replay).
function GoalCutscene.finish()
	if not playing or finishing then
		return
	end
	finishing = true
	local my = token
	if W.Enabled then
		Overlay.wipe(function()
			if my == token then
				GoalCutscene.stop()
			end
		end)
	else
		GoalCutscene.stop()
	end
end

function GoalCutscene.isPlaying(): boolean
	return playing
end

-- true when a celebration has been announced for the goal in progress (the Replay controller then
-- waits for the server's Replay phase instead of its own timer)
function GoalCutscene.isPending(): boolean
	return pending ~= nil or (playing and not isPreview)
end

-- skip: a vote. When this vote makes the majority, cut out at once under the wipe.
local function onSkip()
	if not playing then
		return
	end
	if isPreview then
		GoalCutscene.finish()
		return
	end
	if voted then
		return
	end
	voted = true
	skipRemote:FireServer("Celebrate")
	local yes = num(match:GetAttribute("SkipVotes"), 0)
	local need = num(match:GetAttribute("SkipNeeded"), 1)
	Hud.setSkipVoted(true)
	if yes + 1 >= need then
		Overlay.setWord(W.Word)
		GoalCutscene.finish()
	end
end

local function begin(info: Pending, preview: boolean)
	local m = C.Moves[info.Id]
	if not m then
		return
	end
	if playing then
		GoalCutscene.stop()
	end
	pcall(function()
		local mod = script.Parent:FindFirstChild("Social")
		if mod and mod:IsA("ModuleScript") then
			local S = (require :: any)(mod)
			if type(S) == "table" and type(S.stopAll) == "function" then
				S.stopAll() -- emotes off the live ducks before they're copied
			end
		end
	end)
	playing = true
	isPreview = preview
	token += 1
	current = info
	move = m
	ct, realT, shake = 0, 0, 0
	shotIndex = 0
	lookSmooth = nil
	voted = false
	finishing = false
	table.clear(fired)
	local inward = Vector3.new(-info.Sign, 0, 0)
	local base = Vector3.new(info.Sign * (Config.Arena.HalfLength - C.StageInset), Geo.WaterY, 0)
	stage = CFrame.lookAt(base, base + inward)
	local folder = Instance.new("Folder")
	folder.Name = "GoalCutscene"
	folder.Parent = Workspace
	scene = folder
	folder.DescendantAdded:Connect(function(d)
		if d:IsA("ParticleEmitter") then
			table.insert(timed, d)
		end
	end)
	if preview then
		local model, root = standIn()
		addActor(model, root, "Scorer", 1, 1, nil)
		-- extras so the preview looks like the real thing: two teammates, and the other team
		for i, look in { { "Sunny", "Goggles" }, { "Sky", "None" } } do
			local m2, r2 = standIn(look[1], look[2])
			addActor(m2, r2, "Mate", i, 2, nil)
		end
		if info.Id == "QuackAttack" then
			for i, look in { { "Cherry", "None" }, { "Tangerine", "Goggles" }, { "Grape", "None" } } do
				local m3, r3 = standIn(look[1], look[2])
				addActor(m3, r3, "Foe", i, 3, nil)
			end
		end
		hideLive() -- (a match may be running while you browse the shop)
	else
		actorFrom(info.Scorer, "Scorer", 1, 1)
		for i, m2 in info.Mates do
			actorFrom(m2, "Mate", i, #info.Mates)
		end
		if info.Id == "QuackAttack" then
			for i, f in info.Foes do
				actorFrom(f, "Foe", i, #info.Foes)
			end
		end
		hideLive()
	end
	if info.Id == "Geyser" then
		buildGeyser()
	end
	if not scorer then
		GoalCutscene.stop()
		return
	end
	CameraRig.suspend()
	showUi(info)
	if preview then
		-- over the home menu: its guis step aside, and our own close pill stands in for the HUD's
		gui.DisplayOrder = 9
		previewSkip.Visible = true
		local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			for _, g in pg:GetChildren() do
				if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.DisplayOrder < 20 then
					g.Enabled = false
					table.insert(previewHidden, g)
				end
			end
		end
	else
		Hud.showSkip("celebration", onSkip)
	end
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 12, render) -- after the menu stage (+10)
	render(0)
end

-- The shop's TRY IT: plays a celebration on a stand-in duck in front of the blue goal.
function GoalCutscene.preview(id: string)
	-- home screen only (in a match it would take the camera and fight the goal replay)
	if not C.Moves[id] or inMatch() or playing then
		return
	end
	local info: Pending = {
		Id = id,
		Scorer = Instance.new("Model"),
		Mates = {},
		Foes = {},
		Sign = 1,
		Team = "Blue",
		ScorerName = Players.LocalPlayer.DisplayName,
	}
	pending = nil
	Overlay.setWord(C.WipeWord)
	if W.Enabled then
		Overlay.wipe(function()
			if inMatch() or playing then
				return -- a match started (or a goal cutscene began) during the wipe in
			end
			begin(info, true)
		end)
	else
		begin(info, true)
	end
end

local function onCutscene(id: unknown, scorerModel: unknown, mates: unknown, foes: unknown, sign: unknown, team: unknown, delay: unknown)
	if type(id) ~= "string" or not C.Moves[id] or typeof(scorerModel) ~= "Instance" or not (scorerModel :: Instance):IsA("Model") then
		return
	end
	if not inMatch() then
		return
	end
	local function models(list: unknown): { Model }
		local out: { Model } = {}
		if type(list) == "table" then
			for _, m in list :: { any } do
				if typeof(m) == "Instance" and (m :: Instance):IsA("Model") then
					table.insert(out, m :: Model)
				end
			end
		end
		return out
	end
	local model = scorerModel :: Model
	local name = model:GetAttribute("DisplayName")
	local info: Pending = {
		Id = id,
		Scorer = model,
		Mates = models(mates),
		Foes = models(foes),
		Sign = if type(sign) == "number" and sign < 0 then -1 else 1,
		Team = if type(team) == "string" then team else "Blue",
		ScorerName = if type(name) == "string" then name else model.Name,
	}
	if playing then
		GoalCutscene.stop()
	end
	pending = info
	token += 1
	local my = token
	local wait = if type(delay) == "number" then math.clamp(delay, 0, 5) else Config.Match.GoalBanner
	-- the wipe covers the screen `delay` after the goal: the cut into the celebration
	task.delay(math.max(0, wait - (if W.Enabled then W.In else 0)), function()
		if my ~= token or pending ~= info or not inMatch() then
			return
		end
		local st = match:GetAttribute("State")
		if st ~= "Goal" then
			pending = nil
			return
		end
		Overlay.setWord(C.WipeWord)
		local function go()
			if my == token and pending == info then
				pending = nil
				begin(info, false)
			end
		end
		if W.Enabled then
			Overlay.wipe(go)
		else
			go()
		end
	end)
end

function GoalCutscene.start()
	skipRemote = Net.get(Net.ToServer.SkipReplay)
	match = ReplicatedStorage:WaitForChild("Match")
	buildUi()
	previewSkip.Activated:Connect(function()
		onSkip()
	end)
	Net.get(Net.ToClient.Cutscene).OnClientEvent:Connect(onCutscene)
	-- the server's phase ended (time up or a majority skipped). The Replay controller wipes into the
	-- replay and stops us under its wipe; without a replay to follow, leave under our own wipe.
	match:GetAttributeChangedSignal("Cutscene"):Connect(function()
		local cut = match:GetAttribute("Cutscene")
		if (cut == nil or cut == "") and playing and not isPreview then
			Overlay.setWord(W.Word)
			local my = token
			task.delay(0.2, function()
				if my == token and playing and match:GetAttribute("State") ~= "Replay" then
					GoalCutscene.finish()
				end
			end)
		end
	end)
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		if st == "Replay" and playing and not isPreview then
			-- the Replay controller normally takes over under its wipe; if it didn't, leave anyway
			local my = token
			task.delay(W.In + W.Hold + 0.5, function()
				if my == token and playing then
					GoalCutscene.finish()
				end
			end)
		end
		if st ~= "Goal" and st ~= "Replay" then
			-- the server moved on (kickoff, results, a reset): out now
			pending = nil
			-- (when our own wipe out is already coming in, e.g. a solo skip with no replay to follow,
			-- its callback stops us under cover: no hard cut)
			if playing and not isPreview and not finishing then
				GoalCutscene.stop()
				if W.Enabled then
					Overlay.reveal()
				end
			end
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("InMatch"):Connect(function()
		if playing and isPreview then
			GoalCutscene.stop() -- a match is starting (or anything else changed): the preview gives way
		end
		if not inMatch() then
			pending = nil
			if playing and not isPreview then
				GoalCutscene.stop()
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if not playing then
			return
		end
		local k = io.KeyCode
		if io.UserInputType == Enum.UserInputType.Keyboard then
			if not processed and (k == Enum.KeyCode.Space or k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter) then
				onSkip()
			end
		elseif
			k == Enum.KeyCode.ButtonA
			-- touch: a tap anywhere skips, after the same short grace as the replay's
			or (io.UserInputType == Enum.UserInputType.Touch and not processed and realT >= Config.Hud.ReplayTapGrace)
		then
			onSkip()
		end
	end)
	-- a duck that spawns mid-cutscene (a bot filling a leaver's spot) stays out of the shot
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local ducks = arena:WaitForChild("Ducks")
		ducks.ChildAdded:Connect(function(m)
			if playing and m:IsA("Model") then
				task.defer(function()
					if playing then
						hideModel(m)
						local r = m:WaitForChild("Root", 5)
						if playing then
							parkShadow(r)
						end
					end
				end)
			end
		end)
		-- ...and so does its name tag
		local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
		pg.ChildAdded:Connect(function(child)
			if not playing or not child:IsA("BillboardGui") then
				return
			end
			task.defer(function()
				local adornee = child.Adornee
				if playing and child.Enabled and adornee and adornee:IsDescendantOf(ducks) then
					child.Enabled = false
					table.insert(hiddenTags, child)
				end
			end)
		end)
	end)
end

return GoalCutscene
