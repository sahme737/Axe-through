--!strict
-- Draws the tutorial (server: Tutorial.luau, attributes on ReplicatedStorage.Tutorial): the step
-- card with device-matched how-to text and progress dots, hints, glowing hoops and a bobbing arrow
-- in the world, a sparkle burst and "NICE!" when a step is done, the welcome card and the finish
-- card with confetti ("LET'S PLAY!": the server then starts the first match in place). Ball cam aims
-- at the current hoop (CameraRig.setFocus). Also the first match's tips (Config.FirstSession.Tips:
-- dive, jump, bonk), top-centre under the score pill, each skipped if the player already did it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TextFx = require(Shared:WaitForChild("TextFx"))
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))
local Input = require(script.Parent:WaitForChild("Input"))

local T = Config.Tutorial
local FS = Config.FirstSession
local HC = Config.Home
local WHITE = UiKit.WHITE
local NAVY = HC.Navy
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local CHEERS = { "NICE!", "GREAT!", "AWESOME!", "SPLASHY!", "QUACKTASTIC!" }
local SEGMENTS = 24

local TutorialUi = {}

local info: Configuration
local lobby: RemoteEvent
local gui: ScreenGui
local card: Frame
local cardScale: UIScale
local stepPill: TextLabel
local titleLabel: TextLabel
local textLabel: TextLabel
local dots: { Frame } = {}
local hintPill: Frame
local hintLabel: TextLabel
local cheer: TextLabel
local cheerScale: UIScale
local welcome: Frame
local welcomeScale: UIScale
local finish: Frame
local finishScale: UIScale
local finishCount: TextLabel
local skipButton: TextButton
local markers: Folder? = nil
local hoop: Model? = nil
local hoopParts: { BasePart } = {}
local arrowAnchor: Part? = nil
local arrowLabel: TextLabel? = nil
local arrowCaption: TextLabel? = nil
local lastTarget: Vector3? = nil
local finishToken = 0
local wasActive = false

local function mine(): boolean
	return info:GetAttribute("Active") == true and info:GetAttribute("Player") == player.UserId
end

local function stepById(id: unknown): Config.TutorialStep?
	for _, s in T.Steps do
		if s.Id == id then
			return s
		end
	end
	return nil
end

local function deviceText(step: { Keyboard: string, Gamepad: string, Touch: string }): string
	local t = UserInputService:GetLastInputType()
	if t == Enum.UserInputType.Touch then
		return step.Touch
	elseif t.Name:sub(1, 7) == "Gamepad" then
		return step.Gamepad
	end
	return step.Keyboard
end

----------------------------------------------------------------------------------------------------
-- World markers
----------------------------------------------------------------------------------------------------

local function folder(): Folder
	local f = markers
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "TutorialMarkers"
		f.Parent = Workspace
		markers = f
	end
	return f
end

local function clearHoop()
	local h = hoop
	hoop = nil
	table.clear(hoopParts)
	if h then
		h:Destroy()
	end
end

local function colorFor(kind: string): Color3
	if kind == "Dive" then
		return T.Colors.Dive
	elseif kind == "Air" then
		return T.Colors.Air
	end
	return T.Colors.Hoop
end

-- A glowing ring of neon segments (built round the origin in the XY plane; placed every frame).
local function buildHoop(kind: string, radius: number)
	clearHoop()
	local model = Instance.new("Model")
	model.Name = "Hoop"
	local color = colorFor(kind)
	local r = radius * 0.8
	local segLen = 2 * math.pi * r / SEGMENTS * 1.08
	for i = 1, SEGMENTS do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(segLen, 0.9, 0.9)
		p:SetAttribute("Angle", (i - 1) / SEGMENTS * math.pi * 2)
		p:SetAttribute("Ring", r)
		p.Parent = model
		table.insert(hoopParts, p)
	end
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Transparency = 1
	core.Size = Vector3.one
	core.Parent = model
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 2.5
	light.Brightness = 2
	light.Parent = core
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = SPARKLES
	sparkle.Color = ColorSequence.new(color, WHITE)
	sparkle.LightEmission = 1
	sparkle.Rate = 14
	sparkle.Lifetime = NumberRange.new(0.6, 1.2)
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) })
	sparkle.Parent = core
	model.PrimaryPart = core
	model.Parent = folder()
	hoop = model
end

local function ensureArrow(): (Part, TextLabel, TextLabel)
	local anchor = arrowAnchor
	local l = arrowLabel
	local cap = arrowCaption
	if anchor and anchor.Parent and l and cap then
		return anchor, l, cap
	end
	anchor = Instance.new("Part")
	anchor.Name = "ArrowAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = folder()
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(150, 150)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	cap = UiKit.label(bb, "", UiKit.HEAVY, 26, WHITE)
	cap.Size = UDim2.new(1, 0, 0, 34)
	UiKit.stroke(cap, NAVY, 3)
	l = UiKit.label(bb, "▼", UiKit.HEAVY, 80, T.Colors.Arrow)
	l.Size = UDim2.new(1, 0, 1, -34)
	l.Position = UDim2.fromOffset(0, 30)
	UiKit.stroke(l, NAVY, 4)
	arrowAnchor, arrowLabel, arrowCaption = anchor, l, cap
	return anchor, l, cap
end

local function clearArrow()
	local a = arrowAnchor
	arrowAnchor, arrowLabel, arrowCaption = nil, nil, nil
	if a then
		a:Destroy()
	end
end

local function burst(at: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = at
	p.Parent = folder()
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLES
	e.Color = ColorSequence.new(color, WHITE)
	e.LightEmission = 1
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.6, 1.3)
	e.Speed = NumberRange.new(14, 30)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = p
	e:Emit(if UserInputService.TouchEnabled then 40 else 80)
	task.delay(2, function()
		p:Destroy()
	end)
end

local function ballRoot(): BasePart?
	local arena = Workspace:FindFirstChild("Arena")
	local ball = arena and arena:FindFirstChild("Ball")
	local root = ball and ball:FindFirstChild("Root")
	return if root and root:IsA("BasePart") then root else nil
end

local function onRender()
	if not mine() then
		return
	end
	local kind = info:GetAttribute("Kind")
	local target = info:GetAttribute("Target")
	local now = os.clock()
	-- hoop: vertical ones turn to face the duck, the dive hoop lies flat; segments shimmer
	local h = hoop
	if h and typeof(target) == "Vector3" then
		local cf: CFrame
		if kind == "Dive" then
			cf = CFrame.new(target) * CFrame.Angles(math.rad(90), now * 0.6, 0)
		else
			local duck = DuckControl.Root
			local from = if duck then duck.Position else target - Vector3.xAxis
			local dir = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
			cf = if dir.Magnitude > 0.5 then CFrame.lookAt(target, target + dir.Unit) else CFrame.new(target)
		end
		local pulse = 1 + math.sin(now * 4) * 0.05
		for _, p in hoopParts do
			local a = (p:GetAttribute("Angle") :: number) + now * 0.5
			local r = (p:GetAttribute("Ring") :: number) * pulse
			local local_ = Vector3.new(math.cos(a) * r, math.sin(a) * r, 0)
			-- the cylinder's axis (X) runs along the ring's tangent
			p.CFrame = cf * CFrame.new(local_) * CFrame.Angles(0, 0, a + math.pi / 2)
		end
		local core = h.PrimaryPart
		if core then
			core.CFrame = cf
		end
	end
	-- arrow over the hoop, the ball or the goal
	local anchor = arrowAnchor
	local l = arrowLabel
	if anchor and l then
		local at: Vector3? = nil
		if kind == "Ball" then
			local b = ballRoot()
			at = if b then b.Position + Vector3.new(0, Config.Ball.Radius + 6, 0) else nil
		elseif typeof(target) == "Vector3" then
			local lift = if kind == "Goal" then 14 elseif kind == "Dive" then 16 else (info:GetAttribute("Radius") :: number? or 6) + 5
			at = target + Vector3.new(0, lift, 0)
		end
		if at then
			anchor.Position = at + Vector3.new(0, math.sin(now * 5) * 1.2, 0)
			-- hide the "HERE" arrow while it would sit behind the step card or the hint pill at the top
			local bb = anchor:FindFirstChildOfClass("BillboardGui")
			if bb then
				-- (WorldToScreenPoint uses the same inset-relative space as AbsolutePosition)
				local screen = Workspace.CurrentCamera:WorldToScreenPoint(anchor.Position)
				local guard = card.AbsolutePosition.Y + card.AbsoluteSize.Y + (if hintPill.Visible then hintPill.AbsoluteSize.Y + 30 else 0) + 12
				local top = screen.Y - bb.AbsoluteSize.Y / 2
				bb.Enabled = not card.Visible or screen.Z <= 0 or top > guard
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Screen
----------------------------------------------------------------------------------------------------

local function setScorePillHidden(hidden: boolean)
	local hud = playerGui:FindFirstChild("Hud")
	local pill = hud and hud:FindFirstChild("ScorePill", true)
	if pill and pill:IsA("GuiObject") then
		pill.Visible = not hidden
	end
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "TutorialUi"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	gui.Enabled = false
	local stage = UiKit.stage(gui)

	card = UiKit.frame(stage, UDim2.fromOffset(660, 150), UDim2.new(0.5, 0, 0, 22), Vector2.new(0.5, 0), WHITE, 0.04)
	UiKit.corner(card, UDim.new(0, 24))
	UiKit.borderStroke(card, NAVY, 3, 0.2)
	cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	local pill = UiKit.frame(card, UDim2.fromOffset(150, 34), UDim2.new(0.5, 0, 0, -17), Vector2.new(0.5, 0), HC.Bots[1])
	UiKit.corner(pill, UDim.new(0.5, 0))
	UiKit.gradient(pill, HC.Bots[1], HC.Bots[2])
	UiKit.borderStroke(pill, WHITE, 3)
	stepPill = UiKit.label(pill, "", UiKit.HEAVY, 19, NAVY)
	titleLabel = UiKit.label(card, "", UiKit.LOGO, 40, HC.CardText)
	titleLabel.Size = UDim2.new(1, -40, 0, 48)
	titleLabel.Position = UDim2.fromOffset(20, 20)
	UiKit.fx(titleLabel, "Display", { top = Color3.fromRGB(40, 110, 200), bottom = HC.CardText, thickness = 0, shadowTransparency = 0.8, shadowOffset = Vector2.new(0, 3) })
	textLabel = UiKit.label(card, "", UiKit.BOLD, 24, HC.SubText)
	textLabel.Size = UDim2.new(1, -40, 0, 46)
	textLabel.Position = UDim2.fromOffset(20, 66)
	UiKit.fit(textLabel, 24)
	-- progress dots inside the card's bottom edge (they used to hang under it and collide with the hint)
	local dotRow = UiKit.frame(card, UDim2.new(1, 0, 0, 18), UDim2.new(0.5, 0, 1, -12), Vector2.new(0.5, 1), nil, 1)
	local dl = Instance.new("UIListLayout")
	dl.FillDirection = Enum.FillDirection.Horizontal
	dl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dl.VerticalAlignment = Enum.VerticalAlignment.Center
	dl.Padding = UDim.new(0, 10)
	dl.Parent = dotRow
	for _ = 1, #T.Steps do
		local d = UiKit.frame(dotRow, UDim2.fromOffset(14, 14), UDim2.new(), nil, WHITE, 0.3)
		UiKit.corner(d, UDim.new(0.5, 0))
		UiKit.borderStroke(d, NAVY, 2, 0.3)
		table.insert(dots, d)
	end

	hintPill = UiKit.frame(stage, UDim2.fromOffset(0, 46), UDim2.new(0.5, 0, 0, 188), Vector2.new(0.5, 0), Color3.fromRGB(255, 236, 140))
	hintPill.AutomaticSize = Enum.AutomaticSize.X
	hintPill.Visible = false
	UiKit.corner(hintPill, UDim.new(0.5, 0))
	UiKit.borderStroke(hintPill, NAVY, 2, 0.3)
	local hp = Instance.new("UIPadding")
	hp.PaddingLeft = UDim.new(0, 20)
	hp.PaddingRight = UDim.new(0, 20)
	hp.Parent = hintPill
	hintLabel = UiKit.label(hintPill, "", UiKit.BOLD, 22, NAVY)
	hintLabel.AutomaticSize = Enum.AutomaticSize.X
	hintLabel.Size = UDim2.fromScale(0, 1)
	hintLabel.TextWrapped = false

	cheer = UiKit.label(stage, "", UiKit.LOGO, 96, WHITE)
	cheer.Size = UDim2.fromOffset(800, 120)
	cheer.AnchorPoint = Vector2.new(0.5, 0.5)
	cheer.Position = UDim2.fromScale(0.5, 0.42)
	cheer.TextWrapped = false
	cheer.Visible = false
	cheerScale = Instance.new("UIScale")
	cheerScale.Parent = cheer
	UiKit.fx(cheer, "Title", { top = Color3.fromRGB(255, 250, 170), bottom = Color3.fromRGB(255, 160, 50), thickness = 7, shadowOffset = Vector2.new(0, 8) })

	-- welcome
	welcome = UiKit.frame(stage, UDim2.fromOffset(640, 250), UDim2.fromScale(0.5, 0.45), Vector2.new(0.5, 0.5), WHITE)
	welcome.Visible = false
	UiKit.corner(welcome, UDim.new(0, 28))
	UiKit.borderStroke(welcome, WHITE, 4)
	UiKit.gradient(welcome, Color3.fromRGB(255, 255, 255), Color3.fromRGB(226, 244, 255))
	welcomeScale = Instance.new("UIScale")
	welcomeScale.Parent = welcome
	local wd = UiKit.label(welcome, "🦆", UiKit.BOLD, 84, WHITE)
	wd.Size = UDim2.new(1, 0, 0, 100)
	wd.Position = UDim2.fromOffset(0, 6)
	wd.TextWrapped = false
	TweenService:Create(wd, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 12 }):Play()
	local wt = UiKit.label(welcome, T.Text.WelcomeTitle, UiKit.LOGO, 48, HC.CardText)
	wt.Size = UDim2.new(1, -40, 0, 58)
	wt.Position = UDim2.fromOffset(20, 104)
	UiKit.fx(wt, "Display", { top = Color3.fromRGB(40, 110, 200), bottom = HC.CardText, thickness = 0, shadowTransparency = 0.8, shadowOffset = Vector2.new(0, 3) })
	local ws = UiKit.label(welcome, T.Text.WelcomeSub, UiKit.BOLD, 24, HC.SubText)
	ws.Size = UDim2.new(1, -40, 0, 60)
	ws.Position = UDim2.fromOffset(20, 168)

	-- finish
	finish = UiKit.frame(stage, UDim2.fromOffset(680, 380), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), WHITE)
	finish.Visible = false
	UiKit.corner(finish, UDim.new(0, 30))
	UiKit.borderStroke(finish, WHITE, 4)
	finishScale = Instance.new("UIScale")
	finishScale.Parent = finish
	local band = UiKit.frame(finish, UDim2.new(1, 0, 0, 140), UDim2.new(), nil, HC.Coop[1])
	UiKit.corner(band, UDim.new(0, 30))
	UiKit.gradient(band, HC.Coop[1], HC.Coop[2])
	UiKit.frame(band, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 1, -30), nil, HC.Coop[2])
	local ft = UiKit.label(band, T.Text.FinishTitle, UiKit.LOGO, 64, WHITE)
	ft.TextWrapped = false
	UiKit.fx(ft, "Title", { shadow = false }) -- (colour emoji would get a ghost copy)
	local fs = UiKit.label(finish, T.Text.FinishSub, UiKit.BOLD, 26, HC.SubText)
	fs.Size = UDim2.new(1, -40, 0, 70)
	fs.Position = UDim2.fromOffset(20, 150)
	local go = UiKit.chunky(finish, T.Text.FinishButton, UDim2.fromOffset(340, 86), HC.Gold, 44, { Shine = true, Depth = 8 })
	go.Holder.AnchorPoint = Vector2.new(0.5, 0)
	go.Holder.Position = UDim2.new(0.5, 0, 0, 226)
	go.Root.Activated:Connect(function()
		finishToken += 1
		Audio.play("UiClick")
		lobby:FireServer("TutorialPlay", nil) -- the first match starts right here
	end)
	finishCount = UiKit.label(finish, "", UiKit.MEDIUM, 19, HC.SubText)
	finishCount.Size = UDim2.new(1, 0, 0, 26)
	finishCount.Position = UDim2.new(0, 0, 1, -40)

	skipButton = Instance.new("TextButton")
	skipButton.Text = "Skip tutorial  ›"
	skipButton.FontFace = UiKit.HEAVY
	skipButton.TextSize = 20
	skipButton.TextColor3 = NAVY
	skipButton.BackgroundColor3 = WHITE
	skipButton.BackgroundTransparency = 0.12
	skipButton.Size = UDim2.fromOffset(180, 44)
	skipButton.AnchorPoint = Vector2.new(1, 0)
	skipButton.Position = UDim2.new(1, -24, 0, 140) -- under the shop's button and toasts
	if Input.Touch then
		-- thumb-sized (the stage uses the touch UIScale floor)
		skipButton.Size = UDim2.fromOffset(math.max(200, Config.Hud.TapMin), Config.Hud.TapMin)
	end
	skipButton.Parent = stage
	UiKit.corner(skipButton, UDim.new(0.5, 0))
	UiKit.borderStroke(skipButton, NAVY, 2, 0.4)
	skipButton.Activated:Connect(function()
		Audio.play("UiClick")
		lobby:FireServer("SkipTutorial", nil) -- the server starts the first match right here
	end)

	gui.Parent = playerGui
end

local function confetti()
	local holder = UiKit.frame(gui, UDim2.fromScale(1, 1), UDim2.new(), nil, nil, 1)
	holder.ZIndex = 0
	local colors = Config.Celebrations.Confetti.Colors
	local count = if UserInputService.TouchEnabled then 50 else 90
	for i = 1, count do
		local c = UiKit.frame(holder, UDim2.fromOffset(math.random(10, 18), math.random(16, 26)), UDim2.new(math.random(), 0, -0.05, 0), Vector2.new(0.5, 0.5), colors[(i % #colors) + 1])
		c.Rotation = math.random(0, 360)
		local t = math.random(18, 34) / 10
		TweenService:Create(c, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.08, 0),
			Rotation = c.Rotation + math.random(-540, 540),
		}):Play()
	end
	task.delay(3.6, function()
		holder:Destroy()
	end)
end

local function showCheer()
	cheer.Text = CHEERS[math.random(1, #CHEERS)]
	cheer.Visible = true
	cheer.TextTransparency = 0
	cheerScale.Scale = 0.3
	TweenService:Create(cheerScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TextFx.shine(cheer, 0.6)
	task.delay(1.0, function()
		TweenService:Create(cheer, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		task.wait(0.32)
		cheer.Visible = false
	end)
end

local function refreshStep()
	local active = mine()
	-- a goal replay in the tutorial gets the whole screen (REPLAY badge, tap to skip)
	local match = ReplicatedStorage:FindFirstChild("Match")
	local cut = if match then match:GetAttribute("Cutscene") else nil
	gui.Enabled = active
		and not (match ~= nil and match:GetAttribute("State") == "Replay")
		and not (type(cut) == "string" and cut ~= "") -- nor the goal celebration
	if active ~= wasActive then
		wasActive = active
		setScorePillHidden(active)
		if not active then
			clearHoop()
			clearArrow()
			CameraRig.setFocus(nil)
			finish.Visible = false
			welcome.Visible = false
			lastTarget = nil
		end
	end
	if not active then
		return
	end
	-- the goal replay brings the score pill back when it ends, so hide it again on every change
	setScorePillHidden(true)
	local id = info:GetAttribute("Step")
	local index = info:GetAttribute("Index")
	local idx = if type(index) == "number" then index else 0
	local kind = info:GetAttribute("Kind")
	local step = stepById(id)

	welcome.Visible = id == "Welcome"
	if id == "Welcome" then
		UiKit.popIn(welcomeScale)
	end
	card.Visible = step ~= nil
	skipButton.Visible = id ~= "Done" and id ~= "Leaving" and id ~= "Goal"
	hintPill.Visible = false
	for i, d in dots do
		local done = i < idx or id == "Done" or id == "Goal"
		local current = i == idx and step ~= nil
		d.BackgroundColor3 = if done then T.Colors.HoopDone elseif current then T.Colors.Hoop else WHITE
		d.BackgroundTransparency = if done or current then 0 else 0.3
		d.Size = if current then UDim2.fromOffset(18, 18) else UDim2.fromOffset(14, 14)
	end

	if step then
		stepPill.Text = string.format("STEP %d OF %d", idx, #T.Steps)
		titleLabel.Text = step.Title
		textLabel.Text = deviceText(step)
		UiKit.popIn(cardScale)
	end

	-- world markers for this step
	local target = info:GetAttribute("Target")
	if kind == "Hoop" or kind == "Dive" or kind == "Air" then
		local radius = info:GetAttribute("Radius")
		buildHoop(kind :: string, if type(radius) == "number" and radius > 0 then radius else 7)
		local _, _, cap = ensureArrow()
		cap.Text = if kind == "Dive" then "DIVE HERE" elseif kind == "Air" then "JUMP!" else "SWIM HERE"
		CameraRig.setFocus(if typeof(target) == "Vector3" then target else nil)
	elseif kind == "Ball" then
		clearHoop()
		local _, _, cap = ensureArrow()
		cap.Text = "BALL"
		CameraRig.setFocus(nil)
	elseif kind == "Goal" and id ~= "Goal" then
		clearHoop()
		local _, _, cap = ensureArrow()
		cap.Text = "RED GOAL"
		CameraRig.setFocus(nil)
	else
		clearHoop()
		clearArrow()
		CameraRig.setFocus(nil)
	end
	if typeof(target) == "Vector3" then
		lastTarget = target
	end

	if id == "Leaving" then
		-- still here (the trip home may have failed): keep the card and its button up
		finish.Visible = true
	elseif id == "Done" then
		finishToken += 1
		local token = finishToken
		finish.Visible = true
		UiKit.popIn(finishScale)
		Audio.play("TutorialFinish")
		confetti()
		task.spawn(function()
			for n = math.floor(T.FinishTime), 1, -1 do
				if token ~= finishToken or not finish.Visible then
					return
				end
				finishCount.Text = string.format(T.Text.FinishCount, n)
				task.wait(1)
			end
		end)
	else
		finish.Visible = false
	end
end

local function refreshHint()
	if not mine() then
		return
	end
	local step = stepById(info:GetAttribute("Step"))
	if not step or info:GetAttribute("Hint") ~= true then
		hintPill.Visible = false
		return
	end
	local help = info:GetAttribute("Help")
	local text = step.Hint
	if step.Kind == "Goal" and help == 2 then
		text = "The ball is right by the goal. Swim under it and JUMP!"
	elseif step.Kind == "Goal" and help == 1 then
		text = "The goal is sucking harder now. Push the ball close to it!"
	end
	hintLabel.Text = "💡  " .. text
	if not hintPill.Visible then
		hintPill.Visible = true
		local s = hintPill:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		s.Parent = hintPill
		UiKit.popIn(s :: UIScale)
	end
end

local function onPulse()
	if not mine() then
		return
	end
	Audio.play("TutorialStep")
	showCheer()
	local at = lastTarget
	local kind = info:GetAttribute("Kind")
	if kind == "Ball" then
		local b = ballRoot()
		at = if b then b.Position else at
	end
	if at then
		burst(at, T.Colors.HoopDone)
	end
	-- flash the hoop green as it goes
	for _, p in hoopParts do
		p.Color = T.Colors.HoopDone
	end
end

----------------------------------------------------------------------------------------------------
-- First-match tips (Config.FirstSession.Tips; the server sets the FirstMatch attribute)
----------------------------------------------------------------------------------------------------

local tipGui: ScreenGui
local tipPill: Frame
local tipLabel: TextLabel
local tipScale: UIScale
local tipDone: { [string]: boolean } = {} -- the player already did it: no tip
local tipSeen: { [string]: boolean } = {} -- shown (or its moment passed) this match
local tipShowing: { Keyboard: string, Gamepad: string, Touch: string }? = nil
local tipToken = 0
local TIP_WINDOW = 10 -- seconds after its moment a tip may still show (joined late, replay)

local function buildTips()
	tipGui = Instance.new("ScreenGui")
	tipGui.Name = "FirstTips"
	tipGui.ResetOnSpawn = false
	tipGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	tipGui.DisplayOrder = 5 -- under menus and the replay overlay
	local stage = UiKit.stage(tipGui)
	tipPill = UiKit.frame(stage, UDim2.fromOffset(0, 50), UDim2.new(0.5, 0, 0, FS.TipTop), Vector2.new(0.5, 0), FS.TipColors[1])
	tipPill.AutomaticSize = Enum.AutomaticSize.X
	tipPill.Visible = false
	UiKit.corner(tipPill, UDim.new(0.5, 0))
	UiKit.gradient(tipPill, FS.TipColors[1], FS.TipColors[2])
	UiKit.borderStroke(tipPill, NAVY, 3, 0.15)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.Parent = tipPill
	tipScale = Instance.new("UIScale")
	tipScale.Parent = tipPill
	tipLabel = UiKit.label(tipPill, "", UiKit.HEAVY, FS.TipTextSize, NAVY)
	tipLabel.AutomaticSize = Enum.AutomaticSize.X
	tipLabel.Size = UDim2.fromScale(0, 1)
	tipLabel.TextWrapped = false
	tipGui.Parent = playerGui
end

local function hideTip()
	tipToken += 1
	tipShowing = nil
	tipPill.Visible = false
end

local function showTip(tip: { Keyboard: string, Gamepad: string, Touch: string })
	tipToken += 1
	local token = tipToken
	tipShowing = tip
	tipLabel.Text = "💡  " .. deviceText(tip)
	tipPill.Visible = true
	UiKit.popIn(tipScale)
	Audio.play("TutorialStep")
	task.delay(FS.TipTime, function()
		if token == tipToken then
			hideTip()
		end
	end)
end

local function myDuck(): Model?
	local root = DuckControl.Root
	local model = root and root.Parent
	return if model and model:IsA("Model") then model else nil
end

local function updateTips()
	local match = ReplicatedStorage:FindFirstChild("Match")
	local live = match ~= nil
		and player:GetAttribute("FirstMatch") == true
		and player:GetAttribute("InMatch") == true
		and match:GetAttribute("Kind") ~= "Tutorial"
	if not live or not match then
		if tipShowing then
			hideTip()
		end
		return
	end
	-- did it already? (dived under or jumped over the water)
	local root = DuckControl.Root
	if root then
		local y = root.Position.Y
		if y < Geo.WaterY - T.DiveDepth then
			tipDone.Dive = true
		elseif y > Geo.WaterY + T.AirHeight then
			tipDone.Jump = true
		end
	end
	if match:GetAttribute("State") ~= "Playing" or match:GetAttribute("Overtime") == true then
		if tipShowing then
			hideTip()
		end
		return
	end
	local clock = match:GetAttribute("Clock")
	local played = Config.Match.Length - (if type(clock) == "number" then clock else Config.Match.Length)
	for _, tip in FS.Tips do
		if not tipSeen[tip.Id] and played >= tip.At then
			tipSeen[tip.Id] = true
			if not tipDone[tip.Id] and played < tip.At + TIP_WINDOW then
				showTip(tip)
			end
			break
		end
	end
end

function TutorialUi.start()
	lobby = Net.get(Net.ToServer.Lobby)
	info = ReplicatedStorage:WaitForChild("Tutorial") :: Configuration
	buildGui()
	-- a step change sets several attributes at once: rebuild once, at the end of the frame
	local pending = false
	local function schedule()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			refreshStep()
			refreshHint()
		end)
	end
	for _, name in { "Active", "Step", "Index", "Kind", "Target", "Player" } do
		info:GetAttributeChangedSignal(name):Connect(function()
			if name == "Target" and info:GetAttribute("Kind") == "Ball" then
				return -- the ball is followed every frame; no rebuild
			end
			schedule()
		end)
	end
	task.spawn(function()
		local match = ReplicatedStorage:WaitForChild("Match", 30)
		if match then
			local function refresh()
				local cut = match:GetAttribute("Cutscene")
				gui.Enabled = mine() and match:GetAttribute("State") ~= "Replay" and not (type(cut) == "string" and cut ~= "")
			end
			match:GetAttributeChangedSignal("State"):Connect(refresh)
			match:GetAttributeChangedSignal("Cutscene"):Connect(refresh)
		end
	end)
	info:GetAttributeChangedSignal("Hint"):Connect(refreshHint)
	info:GetAttributeChangedSignal("Help"):Connect(refreshHint)
	info:GetAttributeChangedSignal("Pulse"):Connect(onPulse)
	UserInputService.LastInputTypeChanged:Connect(function()
		if mine() then
			local step = stepById(info:GetAttribute("Step"))
			if step then
				textLabel.Text = deviceText(step)
			end
		end
	end)
	RunService.RenderStepped:Connect(onRender)
	refreshStep()

	-- first-match tips
	buildTips()
	RunService.Heartbeat:Connect(updateTips)
	Net.get(Net.Meta.Bonked).OnClientEvent:Connect(function(_victim: unknown, attacker: unknown)
		local mine_ = myDuck()
		if mine_ and attacker == mine_ then
			tipDone.Bonk = true
		end
	end)
	player:GetAttributeChangedSignal("FirstMatch"):Connect(function()
		if player:GetAttribute("FirstMatch") ~= true then
			hideTip()
		else
			table.clear(tipSeen)
		end
	end)
	-- a fresh kickoff (play again, or a new round) shows the tips again if still in the first match
	task.spawn(function()
		local match = ReplicatedStorage:WaitForChild("Match", 30)
		if match then
			match:GetAttributeChangedSignal("State"):Connect(function()
				if match:GetAttribute("State") == "Results" then
					table.clear(tipSeen)
				end
			end)
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(function()
		local tip = tipShowing
		if tip then
			tipLabel.Text = "💡  " .. deviceText(tip)
		end
	end)
end

return TutorialUi
