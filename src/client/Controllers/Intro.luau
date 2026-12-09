--!strict
-- First-join intro trailer (docs/PLAN_INTRO.md). A ~28 s fly-through of the real world, cut to
-- the beat of "Pirate Battle (30)" (Config.Music.Intro, beat grid in Config.Intro.Music), that
-- teaches the loop: axes chop plants -> plants pop into Wins and XP -> level up for more axes ->
-- bank Wins at the hub -> buy axes, trails and auras -> boss gates -> rebirth -> title -> hand-off.
--
-- Client only: the camera is Scriptable, every actor is built on this device (IntroActors: a clone
-- of your avatar with its own axe ring, buddies, the boss) and destroyed at the end. The server only
-- hears "IntroDone(skipped)", which can do nothing but set IntroSeen. One RenderStepped director
-- evaluates the whole timeline from the clock, so skip, death and the natural end all run the same
-- restore code: camera, controls, HUD, CoreGui, your character, monsters, plants and music.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local IntroMath = require(Shared.IntroMath)
local Net = require(Shared.Net)
local Audio = require(script.Parent.Audio)
local AxeOrbit = require(script.Parent.AxeOrbit)
local CameraRig = require(script.Parent.CameraRig)
local Effects = require(script.Parent.Effects)
local IntroActors = require(script.Parent.IntroActors)
local MonsterView = require(script.Parent.MonsterView)

local Intro = {}

local I = Config.Intro
local M: IntroMath.Music = I.Music
local W = Config.World
local P = Config.Palette
local player = Players.LocalPlayer

local DIRECTOR = "AxeIntroDirector"
local SKIP_ACTION = "AxeIntroSkip"
local GROUND = 0.2 -- feet height on the hub paths and zone ground
local PLUS_Z = Vector3.new(0, 0, 1)

local playing = false
local played = false -- once per session, whatever the attribute says

local ease = IntroMath.ease
local easeCubic = IntroMath.easeCubic
local easeOut = IntroMath.easeOut
local seg = IntroMath.seg
local lerp = IntroMath.lerp

local function beat(n: number): number
	return IntroMath.onBeat(M, n)
end

local function zoneStartZ(zone: number): number
	return W.LaneStartZ + (zone - 1) * (W.ZoneLength + W.GateLength)
end

-- same maths as World.denCenter / World.gateZ (server-only module)
local function denCenter(zone: number): Vector3
	return Vector3.new(0, GROUND, zoneStartZ(zone) + W.ZoneLength - Config.Monsters.BossDenFromEnd)
end

local function gateZ(zone: number): number
	return zoneStartZ(zone) + W.ZoneLength + W.GateLength / 2
end

local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- Roblox's movement controls (PlayerModule), or nil.
local function controls(): any?
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(function()
			return require(module :: any):GetControls()
		end)
		if ok then
			return result
		end
	end
	return nil
end

-- Runs fn and only warns on an error, so one failing restore step never blocks the others.
local function try(label: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[Intro] " .. label .. ": " .. tostring(err))
	end
end

local function tell(skipped: boolean, second: number)
	task.spawn(function()
		pcall(function()
			Net.get(Net.ToServer.IntroDone):FireServer(skipped, second)
		end)
	end)
end

local function characterParts(): { BasePart }
	local out: { BasePart } = {}
	local character = player.Character
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

----------------------------------------------------------------------
-- Real plants on the hero's path pop locally (LocalTransparencyModifier) and come back at the end
----------------------------------------------------------------------
type PlantRef = { Model: Model, Pos: Vector3, Popped: boolean, Parts: { BasePart } }

local function collectPlants(zone: number): { PlantRef }
	local out: { PlantRef } = {}
	local plants = workspace:FindFirstChild("Plants")
	local folder = plants and plants:FindFirstChild(string.format("Zone%02d", zone))
	if not folder then
		return out
	end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") and m.PrimaryPart and m:GetAttribute("Alive") ~= false then
			local pos = (m.PrimaryPart :: BasePart).Position
			table.insert(out, { Model = m, Pos = Vector3.new(pos.X, 0, pos.Z), Popped = false, Parts = {} })
		end
	end
	return out
end

----------------------------------------------------------------------
-- The trailer
----------------------------------------------------------------------
local emergencyRestore: (() -> ())? = nil

local function run()
	playing = true
	played = true
	local conns: { RBXScriptConnection } = {}
	local finished = false
	local lite = false
	local t0 = os.clock()
	local restoreAll: (() -> ())? = nil

	-- shot and moment times on the music grid
	local S = I.Shots
	local B = I.Beats
	local sChop, sPop, sLevel, sBank = beat(S.Chop), beat(S.Pop), beat(S.LevelUp), beat(S.Bank)
	local sShop, sTrails, sBoss, sRebirth = beat(S.Shop), beat(S.Trails), beat(S.Boss), beat(S.Rebirth)
	local sEndless, sTitle, sSwoop, tEnd = beat(S.Endless), beat(S.Title), beat(S.Swoop), beat(I.EndBeat)
	local bBought, bWake, bTeam, bBeaten = beat(B.Bought), beat(B.BossWake), beat(B.TeamUp), beat(B.BossBeaten)
	local bGate, bRebirth = beat(B.GateOpen), beat(B.Rebirth)
	local H = I.Hero

	-- world anchors (World.luau layout)
	local den = denCenter(I.BossZone)
	local gateWallZ = gateZ(I.BossZone)
	local rebirthSpot = v3(0, GROUND, 14)
	local hubHalf = W.HubSize.Y / 2
	local spacing = 9.5 -- World.buildShop pad spacing
	local padX = -(-(#Config.Axes - 1) * spacing / 2 + (H.BoughtAxe - 1) * spacing)
	local padZ = -hubHalf + 5 + 7.5
	local z1, z2, z5 = zoneStartZ(1), zoneStartZ(2), zoneStartZ(I.EndlessZone)

	----------------------------------------------------------------------
	-- Take over: hide the HUD and CoreGui, stop controls and the gameplay camera
	----------------------------------------------------------------------
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "AxeIntro"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = I.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Skip lives in its own ScreenGui inside the device's safe area (clears notches and the top bar)
	local skipGui = Instance.new("ScreenGui")
	skipGui.Name = "AxeIntroSkip"
	skipGui.ResetOnSpawn = false
	skipGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	skipGui.DisplayOrder = I.DisplayOrder + 1
	skipGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local savedGuis: { [ScreenGui]: boolean } = {}
	local guisHidden = true
	local function hideGui(g: Instance)
		if guisHidden and g:IsA("ScreenGui") and g ~= gui and g ~= skipGui and savedGuis[g] == nil then
			savedGuis[g] = g.Enabled
			g.Enabled = false
		end
	end
	local function restoreGuis()
		guisHidden = false
		for g, was in savedGuis do
			if g.Parent then
				g.Enabled = was
			end
		end
		table.clear(savedGuis)
	end
	local savedCore: { [Enum.CoreGuiType]: boolean } = {}
	local ctl: any? = nil

	local charParts: { BasePart } = {} -- your real character is hidden until the swoop
	local charHidden = true
	local charFx: { [Instance]: boolean } = {} -- your real trail / aura, switched off locally
	local plantLists: { [number]: { PlantRef } } = {}
	local poppedPlants: { PlantRef } = {}
	local gateWall: BasePart? = nil
	local gateGuis: { [SurfaceGui]: boolean } = {} -- the gate's lock text, hidden while it "opens"
	for _, wall in CollectionService:GetTagged("BossGate") do
		if wall:IsA("BasePart") and wall:GetAttribute("Zone") == I.BossZone then
			gateWall = wall
		end
	end
	local function hideCharacterBit(d: Instance)
		if d:IsA("BasePart") then
			table.insert(charParts, d)
			if charHidden then
				d.LocalTransparencyModifier = 1
			end
		elseif (d:IsA("Trail") or d:IsA("ParticleEmitter") or d:IsA("Light")) and charFx[d] == nil then
			charFx[d] = (d :: any).Enabled
			;(d :: any).Enabled = false
		end
	end
	local function restoreCharacterFx()
		for d, was in charFx do
			if d.Parent then
				(d :: any).Enabled = was
			end
		end
		table.clear(charFx)
	end

	local function restoreWorld()
		for _, ref in poppedPlants do
			for _, part in ref.Parts do
				part.LocalTransparencyModifier = 0
			end
		end
		table.clear(poppedPlants)
		local wall = gateWall
		if wall then
			wall.LocalTransparencyModifier = 0
		end
		for g, was in gateGuis do
			g.Enabled = was
		end
		table.clear(gateGuis)
		for _, part in characterParts() do
			part.LocalTransparencyModifier = 0
		end
		restoreCharacterFx()
		AxeOrbit.setLocalHidden(false)
		MonsterView.setStageHidden(false)
		IntroActors.cleanup()
	end

	-- Set before anything is taken over: a setup error at any point puts it all back.
	emergencyRestore = function()
		local alreadyFinished = finished
		finished = true
		if not alreadyFinished then
			tell(true, os.clock() - t0)
		end
		local finish = restoreAll
		if finish then
			finish()
			gui:Destroy()
			return
		end
		for _, c in conns do
			c:Disconnect()
		end
		try("world", restoreWorld)
		try("guis", restoreGuis)
		for item, was in savedCore do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(item, was)
			end)
		end
		local c = ctl
		if c then
			pcall(function()
				c:Enable()
			end)
		end
		try("camera", function()
			local cam = workspace.CurrentCamera
			if cam then
				cam.CameraType = Enum.CameraType.Custom
			end
			CameraRig.setSuspended(false)
		end)
		gui:Destroy()
		skipGui:Destroy()
		Audio.stopIntroMusic(0.5)
		Audio.duckMusic(false, I.MusicResumeFade)
		playing = false
	end

	-- Take over
	for _, g in playerGui:GetChildren() do
		hideGui(g)
	end
	table.insert(conns, playerGui.ChildAdded:Connect(hideGui))
	for _, item in Enum.CoreGuiType:GetEnumItems() do
		if item ~= Enum.CoreGuiType.All then
			local ok, on = pcall(function()
				return StarterGui:GetCoreGuiEnabled(item)
			end)
			if ok then
				savedCore[item] = on
				pcall(function()
					StarterGui:SetCoreGuiEnabled(item, false)
				end)
			end
		end
	end
	ctl = controls()
	local c0 = ctl
	if c0 then
		pcall(function()
			c0:Disable()
		end)
	end
	CameraRig.setSuspended(true)
	AxeOrbit.setLocalHidden(true)
	MonsterView.setStageHidden(true)
	gui.Parent = playerGui
	skipGui.Parent = playerGui
	local realCharacter = player.Character
	if realCharacter then
		for _, d in realCharacter:GetDescendants() do
			hideCharacterBit(d)
		end
		-- accessories that load late are hidden too
		table.insert(conns, realCharacter.DescendantAdded:Connect(hideCharacterBit))
	end

	local stage = IntroActors.begin()

	----------------------------------------------------------------------
	-- Screen furniture: black cover, flashes, speed lines, comic words, caption cards, title, Skip
	----------------------------------------------------------------------
	local function stroke(parent: Instance, thickness: number)
		local s = Instance.new("UIStroke")
		s.Thickness = thickness
		s.Color = P.UiStroke
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = parent
		return s
	end
	local function textLimit(label: TextLabel | TextButton, max: number?)
		local c = Instance.new("UITextSizeConstraint")
		c.MinTextSize = I.TextMin
		c.MaxTextSize = max or I.TextMax
		c.Parent = label
	end

	-- Skip: top-right below Roblox's top bar, phone-sized, from second SkipAfter
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.AnchorPoint = Vector2.new(1, 0)
	skip.Position = UDim2.new(1, -12, 0, I.SkipTopPx)
	skip.Size = UDim2.fromOffset(I.SkipWidthPx, I.SkipHeightPx)
	skip.BackgroundColor3 = I.SkipColor
	skip.AutoButtonColor = true
	skip.Font = I.SubFont
	skip.Text = I.SkipText
	skip.TextScaled = true
	skip.TextColor3 = Color3.new(1, 1, 1)
	skip.ZIndex = 90
	skip.Visible = false
	do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = skip
		local border = stroke(skip, 3)
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke(skip, 2)
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.18, 0)
		pad.PaddingBottom = UDim.new(0.18, 0)
		pad.PaddingLeft = UDim.new(0.08, 0)
		pad.PaddingRight = UDim.new(0.08, 0)
		pad.Parent = skip
		textLimit(skip, 30)
	end
	local skipScale = Instance.new("UIScale")
	skipScale.Scale = 0
	skipScale.Parent = skip
	skip.Parent = skipGui

	local black = Instance.new("Frame")
	black.Name = "Black"
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BorderSizePixel = 0
	black.Size = UDim2.fromScale(1, 1)
	black.ZIndex = 100
	black.Parent = gui
	TweenService:Create(black, TweenInfo.new(I.FadeInSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()

	local function flash(color: Color3, startAlpha: number, seconds: number)
		local f = Instance.new("Frame")
		f.Name = "Flash"
		f.BackgroundColor3 = color
		f.BackgroundTransparency = startAlpha
		f.BorderSizePixel = 0
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = 40
		f.Parent = gui
		local tw = TweenService:Create(f, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
		tw.Completed:Once(function()
			f:Destroy()
		end)
		tw:Play()
	end

	-- speed lines rushing out from the middle, drawn by the director each frame
	local streaks: { Frame } = {}
	local streakAngle: { number } = {}
	local streakPhase: { number } = {}
	for i = 1, I.SpeedLineCount do
		local f = Instance.new("Frame")
		f.Name = "Streak"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BorderSizePixel = 0
		f.Visible = false
		f.ZIndex = 45
		f.Parent = gui
		streaks[i] = f
		streakAngle[i] = (i / I.SpeedLineCount) * math.pi * 2 + (i % 3) * 0.07
		streakPhase[i] = (i * 0.37) % 1
	end
	local function drawStreaks(strength: number, now: number)
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local active = if lite then I.SpeedLineLiteCount else I.SpeedLineCount
		local reach = math.max(size.X, size.Y) * 0.5
		for i, f in streaks do
			if strength <= 0.01 or i > active then
				f.Visible = false
			else
				local cycle = (now * 1.9 + streakPhase[i]) % 1
				local inner = 0.45 + cycle * 0.4
				local length = (0.08 + 0.12 * cycle) * strength
				local dx, dy = math.cos(streakAngle[i]), math.sin(streakAngle[i])
				local cx = size.X * 0.5 + dx * reach * (inner + length * 0.5)
				local cy = size.Y * 0.5 + dy * reach * (inner + length * 0.5)
				f.Position = UDim2.fromScale(cx / size.X, cy / size.Y)
				f.Size = UDim2.new(0, reach * length, 0, 3)
				f.Rotation = math.deg(math.atan2(dy, dx))
				f.BackgroundTransparency = 1 - 0.65 * strength * (1 - cycle * 0.6)
				f.Visible = true
			end
		end
	end

	-- comic word (+1.2K WINS, BOUGHT ...): pops big, then drifts up and fades
	local function popWord(text: string, color: Color3, y: number)
		local l = Instance.new("TextLabel")
		l.Name = "Word"
		l.BackgroundTransparency = 1
		l.Font = I.Font
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = color
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, y)
		l.Size = UDim2.fromScale(0.56, 0.13)
		l.Rotation = math.random(-8, 8)
		l.ZIndex = 65
		local s = stroke(l, I.Stroke)
		textLimit(l)
		local scale = Instance.new("UIScale")
		scale.Scale = 0.3
		scale.Parent = l
		l.Parent = gui
		local pop = TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.1 })
		local drift = TweenService:Create(l, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.35),
			{ Position = UDim2.fromScale(0.5, y - 0.07), TextTransparency = 1 })
		local fade = TweenService:Create(s, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.35), { Transparency = 1 })
		drift.Completed:Once(function()
			l:Destroy()
		end)
		pop:Play()
		drift:Play()
		fade:Play()
	end

	-- caption card: slams in big and spinning, overshoots, sways and breathes, then shrinks away
	type Card = { frame: Frame, lines: { TextLabel }, scales: { UIScale }, outer: UIScale, born: number, dyingAt: number? }
	local card: Card? = nil
	local cardCount = 0
	local motion: IntroMath.CardMotion = {
		popSeconds = I.CardPopSeconds,
		slamFrom = I.CardSlamFrom,
		spinDeg = I.CardSpinDeg,
		swayDeg = I.CardSwayDeg,
		swayHz = I.CardSwayHz,
		breathe = I.CardBreathe,
	}
	local function dropCard(now: number)
		local c = card
		if c and not c.dyingAt then
			c.dyingAt = now
		end
	end
	local function updateCard(now: number)
		local c = card
		if not c then
			return
		end
		local out = 1
		local dying = c.dyingAt
		if dying then
			out = IntroMath.cardOut(now - dying, I.CardOutSeconds)
			if now - dying >= I.CardOutSeconds then
				c.frame:Destroy()
				card = nil
				return
			end
		end
		local age = now - c.born
		local _, rot = IntroMath.cardPose(age, motion)
		c.frame.Rotation = I.CardTilt + rot
		c.outer.Scale = math.max(out, 0.001)
		-- the slam-in never grows past the Skip button's left edge
		local cap = math.huge
		local screenW = gui.AbsoluteSize.X
		local halfW = c.frame.AbsoluteSize.X / 2
		if screenW > 1 and halfW > 1 then
			local skipLeft = math.min(skip.AbsolutePosition.X + skipGui.AbsolutePosition.X, screenW - I.SkipWidthPx - 12)
			cap = math.max(1, (skipLeft - screenW / 2) / halfW)
		end
		for i, line in c.lines do
			local sc = math.min(IntroMath.cardPose(age - (i - 1) * I.CardLineStagger, motion), cap)
			c.scales[i].Scale = math.max(sc, 0.001)
			line.Visible = sc > 0.01
		end
	end
	local function showCard(texts: { string }, top: number?, height: number?, width: number?, firstColor: Color3?): Card
		local old = card
		if old then
			old.frame:Destroy()
		end
		cardCount += 1
		local palette = I.CaptionPalette
		local accent = palette[(cardCount - 1) % #palette + 1]
		local f = Instance.new("Frame")
		f.Name = "Card"
		f.BackgroundTransparency = 1
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(0.5, top or I.CardTop)
		f.Size = UDim2.fromScale(width or I.CardWidth, height or I.CardHeight)
		f.Rotation = I.CardTilt
		f.ZIndex = 60
		local outer = Instance.new("UIScale")
		outer.Parent = f
		local lines: { TextLabel } = {}
		local scales: { UIScale } = {}
		local n = #texts
		for i, text in texts do
			local l = Instance.new("TextLabel")
			l.Name = "Line" .. i
			l.BackgroundTransparency = 1
			l.Font = I.Font
			l.TextScaled = true
			l.Text = text
			l.TextColor3 = if i == 1 then (firstColor or Color3.new(1, 1, 1)) else accent
			-- line 1 is the big one
			local share = if n == 1 then 1 elseif i == 1 then 0.58 else 0.42
			l.Size = UDim2.fromScale(1, share)
			l.Position = UDim2.fromScale(0, if i == 1 then 0 else 0.58)
			l.ZIndex = 61
			l.Visible = false
			stroke(l, I.Stroke)
			textLimit(l)
			local sc = Instance.new("UIScale")
			sc.Scale = 0.001
			sc.Parent = l
			l.Parent = f
			lines[i] = l
			scales[i] = sc
		end
		f.Parent = gui
		local c: Card = { frame = f, lines = lines, scales = scales, outer = outer, born = os.clock(), dyingAt = nil }
		card = c
		return c
	end

	-- title (AXE THROUGH / Chop your way through!) is a card of its own, bigger and centred
	local titleCard: Card? = nil
	local function fadeTitle(seconds: number)
		local c = titleCard
		if not c then
			return
		end
		for _, d in c.frame:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(seconds), { TextTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(seconds), { Transparency = 1 }):Play()
			end
		end
	end

	-- UI confetti from the title
	local function confetti(count: number)
		local colors = I.ConfettiColors
		for i = 1, count do
			local f = Instance.new("Frame")
			f.Name = "Confetti"
			f.BackgroundColor3 = colors[(i - 1) % #colors + 1]
			f.BorderSizePixel = 0
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.45)
			f.Size = UDim2.fromOffset(10 + (i % 3) * 4, 6 + (i % 2) * 4)
			f.Rotation = math.random(0, 180)
			f.ZIndex = 55
			f.Parent = gui
			local a = i / count * math.pi * 2 + math.random() * 0.4
			local reach = 0.25 + math.random() * 0.3
			local up = TweenService:Create(f, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromScale(0.5 + math.cos(a) * reach * 0.8, 0.45 + math.sin(a) * reach * 0.6 - 0.08),
				Rotation = f.Rotation + 180,
			})
			local down = TweenService:Create(f, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromScale(0.5 + math.cos(a) * reach, 1.05),
				Rotation = f.Rotation + 420,
				BackgroundTransparency = 0.4,
			})
			up.Completed:Once(function()
				down:Play()
			end)
			down.Completed:Once(function()
				f:Destroy()
			end)
			up:Play()
		end
	end


	----------------------------------------------------------------------
	-- Actors
	----------------------------------------------------------------------
	local hero = IntroActors.hero()
	local buddies: { IntroActors.Actor } = {}
	local buddyRings: { AxeOrbit.Ring } = {}
	local boss: IntroActors.Boss? = nil
	local bossHitAt = -10
	local ring: AxeOrbit.Ring? = nil
	local phase = 0
	local spin = 1.4 -- ring speed multiplier (the trailer's chain is always going)
	local setTrail: (boolean) -> () = function(_on: boolean) end
	local setAura: (boolean) -> () = function(_on: boolean) end
	if hero then
		setTrail = IntroActors.trail(hero.Model, Config.Trails[H.Trail] or Config.Trails[1])
		setAura = IntroActors.aura(hero.Model, Config.Auras[H.Aura] or Config.Auras[1])
	end
	local function setRing(axeIndex: number, count: number, scale: number?)
		local old = ring
		if old then
			old.destroy()
		end
		ring = AxeOrbit.makeRing(count, axeIndex, scale or Config.Orbit.AxeScale, stage)
	end
	setRing(H.StartAxe, H.StartCount)
	for _, zone in { 1, 2, I.BossZone, I.EndlessZone } do
		plantLists[zone] = collectPlants(zone)
	end

	-- the hero's feet, facing, animation and its speed at time t (nil = off stage)
	local function heroAt(t: number): (Vector3?, Vector3, string, number)
		local w, r = H.WalkSpeed, H.RunSpeed
		if t < sChop then
			return v3(-12, GROUND, z1 - 3), PLUS_Z, "Idle", 1
		elseif t < sPop then
			return v3(-12, GROUND, z1 - 3 + w * (t - sChop)), PLUS_Z, "Walk", 0.9
		elseif t < sBank then
			return v3(10, GROUND, z2 + 4 + w * (t - sPop)), PLUS_Z, "Walk", 0.9
		elseif t < sShop then
			return v3(0, GROUND, z1 + 6 - 7 * (t - sBank)), -PLUS_Z, "Walk", 0.8
		elseif t < sTrails then
			local a = seg(t, sShop, bBought)
			return v3(padX, GROUND, lerp(padZ + 10, padZ, a)), -PLUS_Z, if a < 1 then "Walk" else "Idle", 0.8
		elseif t < sBoss then
			return v3(-36 + (r + 2) * (t - sTrails), GROUND, -32), Vector3.new(1, 0, 0), "Run", 1
		elseif t < sRebirth then
			local a = seg(t, sBoss, bTeam)
			local anim = if t >= bBeaten then "Cheer" elseif a < 1 then "Walk" else "Idle"
			return den + v3(0, 0, lerp(-22, -11, a)), PLUS_Z, anim, 0.8
		elseif t < sEndless then
			return rebirthSpot, -PLUS_Z, if t >= bRebirth then "Cheer" else "Idle", 1
		elseif t < sTitle then
			return v3(-6, GROUND, z5 + 3 + r * (t - sEndless)), PLUS_Z, "Run", 1.1
		end
		return nil, PLUS_Z, "Idle", 1
	end

	local heroShown = true
	local function chopPlants(feet: Vector3, radius: number)
		local zone = Formulas.zoneAt(feet.Z)
		local list = plantLists[zone]
		if not list then
			return
		end
		local theme = Formulas.zoneTheme(zone)
		local reach = radius + Config.Orbit.HitPadding * 0.6
		local reach2 = reach * reach
		local pops = 0
		for _, ref in list do
			if not ref.Popped then
				local dx, dz = ref.Pos.X - feet.X, ref.Pos.Z - feet.Z
				if dx * dx + dz * dz <= reach2 then
					ref.Popped = true
					pops += 1
					for _, d in ref.Model:GetDescendants() do
						if d:IsA("BasePart") and d.Name ~= "Body" then
							d.LocalTransparencyModifier = 1
							table.insert(ref.Parts, d)
						end
					end
					table.insert(poppedPlants, ref)
					local at = ref.Pos + v3(0, 2, 0)
					Effects.burst(at, theme.Main, theme.Accent, if lite then 3 else 5)
					if #poppedPlants % 3 == 0 then
						Effects.number(at + v3(0, 1, 0), "+" .. Formulas.short(Formulas.zoneXp(zone) * 40))
					end
					Audio.play("Chop", 1 + math.min(#poppedPlants, 100) / 200)
					if pops >= (if lite then 3 else 6) then
						break
					end
				end
			end
		end
		if pops > 0 and not lite then
			Effects.sparkle(feet + v3(0, 2, 0), P.UiText, 3)
		end
	end

	----------------------------------------------------------------------
	-- One-shot events, in time order
	----------------------------------------------------------------------
	type Event = { at: number, run: () -> () }
	local events: { Event } = {}
	local function at(time: number, fn: () -> ())
		table.insert(events, { at = time, run = fn })
	end
	for _, c in I.Captions do
		local texts: { string } = {}
		for i = 2, #c do
			local s = c[i]
			if type(s) == "string" and s ~= "" then
				table.insert(texts, s)
			end
		end
		at(beat(c[1] :: number), function()
			showCard(texts)
		end)
	end
	at(beat(I.CaptionEndBeat), function()
		dropCard(os.clock())
	end)
	for _, f in I.Flashes do
		at(beat(f[1] :: number), function()
			flash(f[2] :: Color3, f[3] :: number, f[4] :: number)
		end)
	end
	local function heroFeet(): Vector3
		local feet = heroAt(os.clock() - t0)
		return feet or rebirthSpot
	end
	at(sLevel, function()
		setRing(H.StartAxe, H.LevelCount)
		local feet = heroFeet()
		IntroActors.shockwave(feet, P.UiYellow, 34)
		Effects.sparkle(feet + v3(0, 3, 0), P.UiYellow, if lite then 20 else 45)
		Audio.play("LevelUp")
	end)
	at(beat(B.Banked), function()
		IntroActors.trophies(heroFeet() + v3(0, 3, 0), if lite then 5 else 10)
		popWord(I.BankText, P.UiYellow, 0.62)
		Audio.play("Bank")
	end)
	at(bBought, function()
		setRing(H.BoughtAxe, H.LevelCount)
		Effects.sparkle(heroFeet() + v3(0, 3, 0), P.UiGreen, 30)
		popWord(I.BoughtText, P.UiNextAxe, 0.62)
		Audio.play("Buy")
	end)
	at(sTrails, function()
		setTrail(true)
		setAura(true)
	end)
	at(sBoss, function()
		setTrail(false)
	end)
	at(bWake, function()
		boss = IntroActors.boss(I.BossZone, CFrame.new(den - v3(0, 30, 0)))
		Audio.play("BossWake")
	end)
	at(bTeam, function()
		if lite then
			return
		end
		for i = 1, 2 do
			local b = IntroActors.buddy(i)
			if b then
				b.anim("Walk", 1)
				table.insert(buddies, b)
				table.insert(buddyRings, AxeOrbit.makeRing(2, 2 + i, Config.Orbit.AxeScale, stage))
			end
		end
	end)
	for n = B.TeamUp, B.BossBeaten - 0.5, 0.5 do
		at(beat(n), function()
			local bs = boss
			if not bs then
				return
			end
			bossHitAt = os.clock() - t0
			local top = den + v3(math.random(-3, 3), bs.Height * 0.7, -2)
			Effects.sparkle(top, P.UiText, if lite then 6 else 14)
			Effects.number(top + v3(0, 1, 0), "-" .. Formulas.short(Formulas.zoneHp(I.BossZone) * 3), P.HpRed, "💥 ")
			Audio.play("Crit")
		end)
	end
	at(bBeaten, function()
		local bs = boss
		boss = nil
		local theme = Formulas.zoneTheme(I.BossZone)
		local mid = den + v3(0, if bs then bs.Height / 2 else 4, 0)
		if bs then
			bs.Model:Destroy()
		end
		Effects.burst(mid, theme.Main, theme.Accent, if lite then 20 else 40)
		Effects.sparkle(mid, P.UiYellow, 30)
		Audio.play("MonsterBeaten")
		for _, b in buddies do
			b.anim("Cheer", 1)
		end
	end)
	at(bGate, function()
		local wall = gateWall
		if wall then
			for _, g in wall:GetChildren() do
				if g:IsA("SurfaceGui") and gateGuis[g] == nil then
					gateGuis[g] = g.Enabled
					g.Enabled = false
				end
			end
		end
		Audio.play("Reward")
	end)
	at(sRebirth, function()
		for _, b in buddies do
			b.Model:Destroy()
		end
		table.clear(buddies)
		for _, r in buddyRings do
			r.destroy()
		end
		table.clear(buddyRings)
	end)
	at(bRebirth, function()
		setRing(H.RebirthAxe, 1, Config.Orbit.AxeScale * 1.8)
		IntroActors.shockwave(rebirthSpot, P.UiRebirth, 44)
		Effects.fireworks(rebirthSpot)
		popWord("POWER " .. Formulas.mult(Formulas.rebirthMult(1)), P.UiRebirth, 0.62)
		Audio.play("Rebirth")
	end)
	at(sEndless, function()
		setRing(H.RebirthAxe, H.EndlessCount)
		setTrail(true)
		spin = 3
	end)
	at(sTitle, function()
		dropCard(os.clock())
		local h = hero
		if h then
			h.setVisible(false)
		end
		heroShown = false
		local old = ring
		ring = nil
		if old then
			old.destroy()
		end
		setTrail(false)
		setAura(false)
		titleCard = showCard({ I.Title }, 0.32, 0.2, 0.86, I.TitleColor) -- below the Skip button
		if not lite then
			confetti(I.ConfettiCount)
		end
	end)
	at(beat(B.TitleSub), function()
		local c = titleCard
		if not c then
			return
		end
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Font = I.SubFont
		sub.TextScaled = true
		sub.Text = I.TitleSub
		sub.TextColor3 = I.SubColor
		sub.AnchorPoint = Vector2.new(0.5, 0)
		sub.Position = UDim2.fromScale(0.5, 1.02)
		sub.Size = UDim2.fromScale(0.7, 0.42)
		sub.ZIndex = 61
		stroke(sub, I.Stroke - 1)
		textLimit(sub, 54)
		local sc = Instance.new("UIScale")
		sc.Scale = 0.3
		sc.Parent = sub
		sub.Parent = c.frame -- its own pop; it rocks with the title frame
		TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
	at(sSwoop, function()
		-- your real character and axes come back for the landing
		charHidden = false
		for _, part in characterParts() do
			part.LocalTransparencyModifier = 0
		end
		AxeOrbit.setLocalHidden(false)
		MonsterView.setStageHidden(false)
	end)
	at(beat(B.TitleOut), function()
		fadeTitle(0.6)
	end)
	table.sort(events, function(a: Event, b: Event): boolean
		return a.at < b.at
	end)

	----------------------------------------------------------------------
	-- Camera
	----------------------------------------------------------------------
	local titleFrom, titleTo, titleLook = v3(0, 46, 6), v3(0, 42, 14), v3(0, 0, 170)
	local bossOrbitR = 28
	local function bossOrbit(ang: number): Vector3
		return den + v3(math.sin(ang) * bossOrbitR, 13, -math.cos(ang) * bossOrbitR)
	end
	local function endPose(): (CFrame, Vector3)
		local root = rootPart()
		local pos = if root then root.Position else W.SpawnPosition + v3(0, 3, 0)
		return CameraRig.pose(pos), pos + v3(0, 1.5, 0)
	end

	local function cameraAt(t: number, feet: Vector3?): (CFrame, number)
		local hp = feet or rebirthSpot
		local fov = I.Fov
		if t < sChop then
			local a = easeOut(seg(t, 0, sChop))
			return CFrame.lookAt(v3(40, 70, -10):Lerp(v3(26, 48, 22), a), v3(0, 0, 150):Lerp(v3(-12, 2, 80), a)), fov
		elseif t < sPop then
			local a = easeCubic(seg(t, sChop, sPop))
			local ang = lerp(math.pi - 1.5, math.pi - 0.35, a)
			local d, h = lerp(15, 20, a), lerp(6, 11, a)
			return CFrame.lookAt(hp + v3(math.sin(ang) * d, h, math.cos(ang) * d), hp + v3(0, 2, 5)), fov
		elseif t < sLevel then
			local a = easeOut(seg(t, sPop, sLevel))
			return CFrame.lookAt(hp + v3(7, 4.5, 12):Lerp(v3(5, 3.5, 8.5), a), hp + v3(0, 2.2, 0)), fov
		elseif t < sBank then
			local a = easeCubic(seg(t, sLevel, sBank))
			return CFrame.lookAt(hp + v3(5, 3.5, 8.5):Lerp(v3(0, 30, -13), a), hp + v3(0, 1, lerp(0, 4, a))), fov
		elseif t < sShop then
			local a = ease(seg(t, sBank, sShop))
			return CFrame.lookAt(v3(12, 8, 28):Lerp(v3(6, 5.5, 33), a), hp + v3(0, 2.5, 0)), fov
		elseif t < sTrails then
			local a = easeCubic(seg(t, sShop, sTrails))
			return CFrame.lookAt(v3(40, 9, -22):Lerp(v3(padX - 12, 7, padZ + 15), a), v3(36, 5, -47):Lerp(v3(padX, 3.5, padZ - 4), a)), fov
		elseif t < sBoss then
			return CFrame.lookAt(hp + v3(-5, 5, 15), hp + v3(4, 2, 0)), fov
		elseif t < bTeam then
			local a = easeOut(seg(t, sBoss, bTeam))
			return CFrame.lookAt(den + v3(6, 3.5, -32):Lerp(v3(4, 4.5, -26), a), den + v3(0, 6, 0)), fov
		elseif t < bBeaten then
			local a = ease(seg(t, bTeam, bBeaten))
			return CFrame.lookAt(bossOrbit(lerp(-0.95, -0.25, a)), den + v3(0, 3, -4)), fov
		elseif t < sRebirth then
			local a = easeCubic(seg(t, bBeaten, sRebirth))
			local look = (den + v3(0, 3, -4)):Lerp(v3(0, 7, gateWallZ), a)
			return CFrame.lookAt(bossOrbit(-0.25):Lerp(v3(0, 15, den.Z - 22), a), look), fov
		elseif t < sEndless then
			local a = ease(seg(t, sRebirth, sEndless))
			local ang, r = lerp(0.5, 2.3, a), lerp(17, 13, a)
			return CFrame.lookAt(rebirthSpot + v3(math.sin(ang) * r, lerp(7, 5, a), -math.cos(ang) * r), rebirthSpot + v3(0, 2.5, 0)), fov
		elseif t < sTitle then
			return CFrame.lookAt(hp + v3(0, 26, -15), hp + v3(0, 0, 5)), fov
		elseif t < sSwoop then
			local a = easeOut(seg(t, sTitle, sSwoop))
			return CFrame.lookAt(titleFrom:Lerp(titleTo, a), titleLook), fov
		end
		-- the swoop: a curve down to exactly the view CameraRig starts with
		local endCF, focus = endPose()
		local k = easeCubic(seg(t, sSwoop, tEnd))
		if k >= 1 then
			return endCF, Config.Camera.Fov
		end
		local mid = titleTo:Lerp(endCF.Position, 0.5) + v3(16, 8, 0)
		local pos = IntroMath.bezier(titleTo, mid, endCF.Position, k)
		local look = titleLook:Lerp(focus, easeCubic(seg(t, sSwoop, tEnd - 0.15)))
		return CFrame.lookAt(pos, look), lerp(Config.Camera.Fov + I.SwoopFovExtra, Config.Camera.Fov, k)
	end

	local function holdCamera(cf: CFrame, fov: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		cam.FieldOfView = fov
		cam.CFrame = cf
	end

	----------------------------------------------------------------------
	-- Actors each frame
	----------------------------------------------------------------------
	local function actorsAt(t: number, dt: number)
		local feet, look, anim, speed = heroAt(t)
		local h = hero
		if feet and h and heroShown then
			h.place(feet, look)
			h.anim(anim, speed)
		end
		phase += dt * Config.Orbit.RevsPerSecond * spin * math.pi * 2
		local r = ring
		if feet and r then
			r.place(feet + v3(0, 1.6, 0), phase)
			if anim == "Walk" or anim == "Run" then
				chopPlants(feet, r.Radius)
			end
		end
		-- buddies flank the hero in the boss fight
		for i, b in buddies do
			local side = if i == 1 then -1 else 1
			local walkIn = seg(t, bTeam, bTeam + 1.2)
			local spot = den + v3(side * lerp(14, 8, walkIn), 0, lerp(-16, -8, walkIn))
			b.place(spot, (den - spot))
			local br = buddyRings[i]
			if br then
				br.place(spot + v3(0, 1.6, 0), -phase * 0.9)
			end
		end
		local bs = boss
		if bs then
			local rise = IntroMath.backOut(seg(t, bWake, bWake + 0.6))
			local y = lerp(-bs.Height - 1, 0, rise)
			local hit = t - bossHitAt
			local wobble = if hit < 0.3 then math.sin(hit * 40) * 0.12 * (1 - hit / 0.3) else 0
			local sway = math.sin(t * 2.2) * 0.05
			bs.place(CFrame.new(den + v3(0, y, 0)) * CFrame.Angles(sway + wobble, 0, wobble * 0.7))
		end
		local wall = gateWall
		if wall and t >= bGate then
			wall.LocalTransparencyModifier = seg(t, bGate, bGate + 1.2)
		end
		if charHidden then
			for _, part in charParts do
				part.LocalTransparencyModifier = 1
			end
		end
	end

	----------------------------------------------------------------------
	-- Ending (every path comes here)
	----------------------------------------------------------------------
	restoreAll = function()
		pcall(function()
			RunService:UnbindFromRenderStep(DIRECTOR)
		end)
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		pcall(function()
			ContextActionService:UnbindAction(SKIP_ACTION)
		end)
		try("world", restoreWorld)
		try("camera", function()
			local cam = workspace.CurrentCamera
			if cam then
				local root = rootPart()
				if root then
					cam.CFrame = CameraRig.pose(root.Position)
				end
				cam.FieldOfView = Config.Camera.Fov
				cam.CameraType = Enum.CameraType.Custom
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					cam.CameraSubject = humanoid
				end
			end
			CameraRig.setSuspended(false) -- the gameplay camera takes over from this same view
		end)
		try("guis", restoreGuis)
		for item, was in savedCore do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(item, was)
			end)
		end
		local c = ctl
		if c then
			pcall(function()
				c:Enable()
			end)
		end
		skipGui:Destroy()
		try("music", function()
			Audio.stopIntroMusic(I.MusicStopFade) -- the track's ending rings out under the hand-off
			Audio.duckMusic(false, I.MusicResumeFade)
		end)
		playing = false
		emergencyRestore = nil
	end

	local function finish(skipped: boolean, abort: boolean)
		if finished then
			return
		end
		finished = true
		tell(skipped or abort, os.clock() - t0)
		pcall(function()
			RunService:UnbindFromRenderStep(DIRECTOR)
		end)
		local restore = restoreAll :: () -> ()
		if skipped and not abort then
			-- Skip: a quick fade to black, then the same hand-off as the last shot
			black.BackgroundTransparency = 1
			TweenService:Create(black, TweenInfo.new(I.SkipFadeSeconds, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 }):Play()
			task.delay(I.SkipFadeSeconds, function()
				restore()
				local clear = TweenService:Create(black, TweenInfo.new(I.SkipFadeSeconds, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
				clear:Play()
				task.delay(I.SkipFadeSeconds, function()
					gui:Destroy()
				end)
			end)
			return
		end
		restore()
		gui:Destroy()
	end

	table.insert(conns, skip.Activated:Connect(function()
		if os.clock() - t0 >= I.SkipAfter then
			finish(true, false)
		end
	end))
	ContextActionService:BindActionAtPriority(SKIP_ACTION, function(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin and os.clock() - t0 >= I.SkipAfter then
			finish(true, false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonStart)

	-- death or a new character ends it cleanly
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		table.insert(conns, humanoid.Died:Connect(function()
			finish(false, true)
		end))
	end
	table.insert(conns, player.CharacterAdded:Connect(function()
		finish(false, true)
	end))
	table.insert(conns, player.CharacterRemoving:Connect(function()
		finish(false, true)
	end))

	-- music: hold the playlist, start the trailer's track; the clock starts with it
	Audio.duckMusic(true, 0.3)
	Audio.playIntroMusic()
	t0 = os.clock()
	local synced = false

	----------------------------------------------------------------------
	-- The director: one RenderStepped for everything (no yields in here)
	----------------------------------------------------------------------
	local frames, frameSum = 0, 0
	local liteDecided = false
	local nextEvent = 1
	local skipShown = false
	RunService:BindToRenderStep(DIRECTOR, Enum.RenderPriority.Camera.Value + 3, function(dt: number)
		if finished then
			return
		end
		local ok, err = pcall(function()
			if not synced then
				local pos = Audio.introMusicTime()
				if pos and pos > 0 then
					synced = true
					local drift = (os.clock() - t0) - pos
					if math.abs(drift) <= I.MusicSnapDrift then
						t0 = os.clock() - pos -- small: snap the clock to the audio
					else
						-- the track started late: seek it to the trailer instead of rewinding the picture
						Audio.seekIntroMusic(os.clock() - t0)
					end
				elseif os.clock() - t0 > I.MusicSyncSeconds then
					synced = true -- no audio (muted or failed): the clock runs on its own
				end
			end
			local t = os.clock() - t0
			-- lite mode: a slow first second trims the optional effects
			if t < 1 then
				if dt < 0.25 then
					frames += 1
					frameSum += dt
				end
			elseif not liteDecided then
				liteDecided = true
				lite = frames == 0 or frameSum / frames > I.LiteFrameTime
			end
			if t >= I.SkipAfter and not skipShown then
				skipShown = true
				skip.Visible = true
				TweenService:Create(skipScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			if t >= tEnd then
				holdCamera(cameraAt(tEnd, nil))
				finish(false, false)
				return
			end
			while nextEvent <= #events and events[nextEvent].at <= t do
				local ev = events[nextEvent]
				nextEvent += 1
				local evOk, evErr = pcall(ev.run)
				if not evOk then
					warn("[Intro] event failed: " .. tostring(evErr))
				end
			end
			local now = os.clock()
			updateCard(now)
			local feet = heroAt(t)
			actorsAt(t, dt)
			local cf, fov = cameraAt(t, feet)
			local rattle = IntroMath.shake(M, I.Shakes, t)
			if rattle > 0 then
				cf *= CFrame.Angles((math.random() - 0.5) * rattle, (math.random() - 0.5) * rattle, 0)
			end
			holdCamera(cf, IntroMath.fov(M, fov, I.FovPunches, t)) -- punches on the big beats
			drawStreaks(IntroMath.window(M, I.SpeedLines, t), now)
		end)
		if not ok then
			warn("[Intro] frame failed, ending the intro: " .. tostring(err))
			finish(false, true)
		end
	end)
end

----------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------
function Intro.isPlaying(): boolean
	return playing
end

-- Runs the trailer; if its setup throws, everything it turned off is put back.
local function play()
	if playing or played then
		return
	end
	local ok, err = xpcall(run, debug.traceback)
	if not ok then
		warn("[Intro] trailer failed, restoring the game: " .. tostring(err))
		local restore = emergencyRestore
		emergencyRestore = nil
		if restore then
			try("emergency restore", restore)
		end
		playing = false
	end
end

-- Plays the trailer the first time you join (IntroSeen is false), once the save, your character
-- and the music are ready (or the waits run out).
function Intro.start()
	if not I.Enabled then
		return
	end
	task.spawn(function()
		local deadline = os.clock() + I.WaitForSave
		while player:GetAttribute("IntroSeen") == nil and os.clock() < deadline do
			task.wait(0.1)
		end
		if player:GetAttribute("IntroSeen") ~= false then
			return -- seen before, or the save never said
		end
		deadline = os.clock() + I.CharacterWait
		while not rootPart() and os.clock() < deadline do
			task.wait(0.1)
		end
		-- the avatar clone copies your accessories, so give them a moment to load
		deadline = os.clock() + I.AppearanceWait
		while not player:HasAppearanceLoaded() and os.clock() < deadline do
			task.wait(0.1)
		end
		deadline = os.clock() + I.MusicLoadWait
		while not Audio.introMusicLoaded() and os.clock() < deadline do
			task.wait(0.1)
		end
		play()
	end)
end

return Intro
