--!strict
-- Goal replay dressing, driven by the Replay controller:
--  * a chevron wipe (orange, yellow, a navy band carrying the word REPLAY, yellow, orange) that
--    covers the cut into the replay and the cut back to the kickoff
--  * letterbox bars that slide in
--  * a small REPLAY badge with a pulsing red dot (top right; bottom right is for touch buttons)
--  * a lower-third card: team tab, scorer, shot speed, assist
--  * the dunk's white flash
--  * a small "Next kickoff!" pill (top centre) when the replay is skipped for us (AutoSkipReplay)
--  * the badge word changes for Play of the Game (CardInfo.Badge)
-- Two screen guis: "ReplayOverlay" sits under the HUD (the HUD's logo and skip pill stay on top) and
-- "ReplayWipe" over everything, the goal flash included. Colours follow the home menu's UiKit
-- (copied into Config.Replay.Style). Nothing allocates per frame: the wipe and slides are tweens and
-- the dot pulse only writes numbers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Input = require(script.Parent:WaitForChild("Input"))
local TextFx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TextFx"))

local R = Config.Replay
local ST = R.Style
local W = R.Wipe
local LB = R.Letterbox
local WHITE = Color3.new(1, 1, 1)

local HEAVY = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
local BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local MEDIUM = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
local LOGO = Font.fromEnum(Enum.Font.FredokaOne)

local CARD_W, CARD_H = 430, 96
local CARD_HIDDEN_X = -(CARD_W + 60)

export type CardInfo = { Team: string, Scorer: string, Assist: string, Speed: number, Badge: string? }

local ReplayOverlay = {}

----------------------------------------------------------------------------------------------------
-- helpers (UiKit style)
----------------------------------------------------------------------------------------------------

local minText = 15

local function ts(size: number): number
	return math.max(size, minText)
end

local function corner(parent: Instance, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0, ST.Corner)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = if parent:IsA("TextLabel") then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

local function frame(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2?, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundColor3 = color or WHITE
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function label(parent: Instance, text: string, font: Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.Parent = parent
	return l
end

local function padding(parent: Instance, left: number, right: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, left)
	p.PaddingRight = UDim.new(0, right)
	p.Parent = parent
end

local function row(parent: Instance, gap: number)
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, gap)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
end

----------------------------------------------------------------------------------------------------
-- state
----------------------------------------------------------------------------------------------------

local overlayGui: ScreenGui
local root: Frame -- everything in the overlay gui, hidden between replays
local topBar: Frame
local bottomBar: Frame
local badge: Frame
local badgeScale: UIScale
local badgeWord: TextLabel
local pill: Frame
local pillLabel: TextLabel
local pillScale: UIScale
local pillToken = 0
local dotHalo: Frame
local haloScale: UIScale
local card: Frame
local cardTab: Frame
local cardTabGradient: UIGradient
local cardTabFill: Frame
local cardTabFillGradient: UIGradient
local cardTeam: TextLabel
local cardName: TextLabel
local speedChip: Frame
local speedText: TextLabel
local assistText: TextLabel
local assistBox: Frame -- assistText's clear holder in the card's info row

local wipeGui: ScreenGui
local holder: Frame -- the moving chevron band
local flash: Frame
local builtSize = Vector2.zero
local xStart, xCover, xEnd = 0, 0, 0

local active: { Tween } = {} -- slides to cancel when the overlay hides
local pulseConn: RBXScriptConnection? = nil
local pulseT = 0

----------------------------------------------------------------------------------------------------
-- build
----------------------------------------------------------------------------------------------------

local function buildOverlay()
	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "ReplayOverlay"
	overlayGui.ResetOnSpawn = false
	overlayGui.IgnoreGuiInset = true
	overlayGui.ScreenInsets = Enum.ScreenInsets.None
	overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	overlayGui.DisplayOrder = 4 -- under the HUD (5): its logo and the skip pill sit on the bars

	root = frame(overlayGui, UDim2.fromScale(1, 1), UDim2.new(), nil, nil, 1)
	root.Name = "Root"
	root.Visible = false

	topBar = frame(root, UDim2.fromScale(1, LB.Height), UDim2.fromScale(0, -LB.Height), nil, LB.Color, LB.Transparency)
	topBar.Name = "TopBar"
	bottomBar = frame(root, UDim2.fromScale(1, LB.Height), UDim2.fromScale(0, 1 + LB.Height), Vector2.new(0, 1), LB.Color, LB.Transparency)
	bottomBar.Name = "BottomBar"

	-- a 1280x720 stage scaled to the screen (UIScale floor 0.65; Config.Hud.TouchScaleMin on touch)
	local stage = frame(root, UDim2.fromOffset(1280, 720), UDim2.new(), nil, nil, 1)
	stage.Name = "Stage"
	local scale = Instance.new("UIScale")
	scale.Parent = stage
	local function fit()
		local v = overlayGui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		local s = Input.uiScale(v, 0.65)
		scale.Scale = s
		stage.Size = UDim2.fromOffset(v.X / s, v.Y / s)
	end
	fit()
	overlayGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	-- REPLAY badge: centred in the top bar, top right
	badge = frame(stage, UDim2.fromOffset(0, 32), UDim2.new(1, -28, LB.Height * 0.5, 0), Vector2.new(1, 0.5), ST.Navy, ST.Glass)
	badge.Name = "Badge"
	badge.AutomaticSize = Enum.AutomaticSize.X
	corner(badge, UDim.new(0.5, 0))
	stroke(badge, WHITE, 2, 0.45)
	padding(badge, 12, 14)
	row(badge, 9)
	badgeScale = Instance.new("UIScale")
	badgeScale.Parent = badge
	local dotBox = frame(badge, UDim2.fromOffset(12, 12), UDim2.new(), nil, nil, 1)
	dotBox.LayoutOrder = 1
	dotHalo = frame(dotBox, UDim2.fromOffset(12, 12), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), R.Badge.Dot, 0.5)
	corner(dotHalo, UDim.new(1, 0))
	haloScale = Instance.new("UIScale")
	haloScale.Parent = dotHalo
	local dot = frame(dotBox, UDim2.fromOffset(12, 12), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), R.Badge.Dot, 0)
	corner(dot, UDim.new(1, 0))
	-- in a clear holder so the TextFx shadow stays out of the badge's row layout
	local wordHolder = frame(badge, UDim2.fromScale(0, 1), UDim2.new(), nil, nil, 1)
	wordHolder.LayoutOrder = 2
	wordHolder.AutomaticSize = Enum.AutomaticSize.X
	local word = label(wordHolder, R.Badge.Text, HEAVY, ts(17), WHITE)
	badgeWord = word
	word.AutomaticSize = Enum.AutomaticSize.X
	word.Size = UDim2.fromScale(0, 1)
	word.ZIndex = 2
	TextFx.apply(word, "Label", { font = HEAVY })

	-- lower third: bottom left, above the bottom bar
	card = frame(stage, UDim2.fromOffset(CARD_W, CARD_H), UDim2.new(0, CARD_HIDDEN_X, 1 - LB.Height, -18), Vector2.new(0, 1), nil, 1)
	card.Name = "Card"
	local shadow = frame(card, UDim2.fromScale(1, 1), UDim2.fromOffset(4, 6), nil, Color3.fromRGB(8, 10, 28), 0.7)
	corner(shadow, UDim.new(0, ST.Corner + 2))
	local body = frame(card, UDim2.fromScale(1, 1), UDim2.new(), nil, ST.Navy, ST.Glass)
	corner(body, UDim.new(0, ST.Corner + 2))
	stroke(body, WHITE, 2, 0.45)
	cardTab = frame(body, UDim2.new(0, 106, 1, 0), UDim2.new(), nil, WHITE, 0)
	corner(cardTab, UDim.new(0, ST.Corner + 2))
	cardTabGradient = gradient(cardTab, WHITE, WHITE)
	-- squares off the tab's right edge (vertical gradient, so the colours line up row for row)
	cardTabFill = frame(body, UDim2.new(0, 22, 1, 0), UDim2.fromOffset(106 - 22, 0), nil, WHITE, 0)
	cardTabFillGradient = gradient(cardTabFill, WHITE, WHITE)
	-- tab: GOAL (y 16-38) over the team name (y 42-74)
	local goalWord = label(cardTab, "GOAL", BOLD, ts(15), WHITE)
	goalWord.Size = UDim2.new(1, 0, 0, 22)
	goalWord.Position = UDim2.fromOffset(0, 16)
	goalWord.ZIndex = 3
	TextFx.apply(goalWord, "Small")
	cardTeam = label(cardTab, "", HEAVY, 26, WHITE)
	cardTeam.Size = UDim2.new(1, -12, 0, 32)
	cardTeam.Position = UDim2.fromOffset(6, 42)
	cardTeam.TextScaled = true
	cardTeam.ZIndex = 3
	local teamSize = Instance.new("UITextSizeConstraint")
	teamSize.MaxTextSize = 26
	teamSize.MinTextSize = 15
	teamSize.Parent = cardTeam
	TextFx.apply(cardTeam, "Display", { stroke = ST.Plum })
	-- scorer: FredokaOne like the menu's titles, cut with "..." before the card's edge
	cardName = label(body, "", LOGO, ts(28), WHITE)
	cardName.Size = UDim2.new(1, -140, 0, 36)
	cardName.Position = UDim2.fromOffset(124, 12)
	cardName.TextXAlignment = Enum.TextXAlignment.Left
	cardName.TextTruncate = Enum.TextTruncate.AtEnd
	cardName.ZIndex = 2
	TextFx.apply(cardName, "Title", { stroke = ST.Navy, thickness = 2.5, shadowOffset = Vector2.new(0, 3) })
	local info = frame(body, UDim2.new(1, -140, 0, 30), UDim2.fromOffset(124, 54), nil, nil, 1)
	row(info, 10)
	speedChip = frame(info, UDim2.fromOffset(0, 28), UDim2.new(), nil, WHITE, 0)
	speedChip.AutomaticSize = Enum.AutomaticSize.X
	speedChip.LayoutOrder = 1
	corner(speedChip, UDim.new(0.5, 0))
	gradient(speedChip, ST.GoldTop, ST.GoldBottom)
	padding(speedChip, 12, 12)
	speedText = label(speedChip, "", HEAVY, ts(17), ST.Navy)
	speedText.AutomaticSize = Enum.AutomaticSize.X
	speedText.Size = UDim2.fromScale(0, 1)
	TextFx.apply(speedText, "Label", { font = HEAVY, top = ST.Navy, bottom = ST.Navy, thickness = 0, shadow = false })
	-- assist: in a clear holder (shadow out of the row layout), cut with "..." at the card's edge
	assistBox = frame(info, UDim2.fromScale(0, 1), UDim2.new(), nil, nil, 1)
	assistBox.LayoutOrder = 2
	assistBox.AutomaticSize = Enum.AutomaticSize.X
	assistText = label(assistBox, "", MEDIUM, ts(17), WHITE)
	assistText.AutomaticSize = Enum.AutomaticSize.X
	assistText.Size = UDim2.fromScale(0, 1)
	assistText.TextTruncate = Enum.TextTruncate.AtEnd
	assistText.ZIndex = 2
	local assistMax = Instance.new("UISizeConstraint")
	assistMax.MaxSize = Vector2.new(150, 40)
	assistMax.Parent = assistText
	TextFx.apply(assistText, "Small", { top = WHITE, bottom = ST.LightText })

	-- AutoSkip pill: outside Root (shown with no replay), its own scale, top centre
	pill = frame(overlayGui, UDim2.fromOffset(0, 44), UDim2.fromScale(0.5, R.AutoSkipPill.Y), Vector2.new(0.5, 0.5), ST.Navy, ST.Glass)
	pill.Name = "AutoSkipPill"
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Visible = false
	corner(pill, UDim.new(0.5, 0))
	stroke(pill, WHITE, 2, 0.45)
	padding(pill, 20, 20)
	pillScale = Instance.new("UIScale")
	pillScale.Parent = pill
	local pillHolder = frame(pill, UDim2.fromScale(0, 1), UDim2.new(), nil, nil, 1)
	pillHolder.AutomaticSize = Enum.AutomaticSize.X
	pillLabel = label(pillHolder, R.AutoSkipPill.Text, HEAVY, ts(22), WHITE)
	pillLabel.AutomaticSize = Enum.AutomaticSize.X
	pillLabel.Size = UDim2.fromScale(0, 1)
	pillLabel.ZIndex = 2
	TextFx.apply(pillLabel, "Label", { font = HEAVY })

	overlayGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function buildWipeGui()
	wipeGui = Instance.new("ScreenGui")
	wipeGui.Name = "ReplayWipe"
	wipeGui.ResetOnSpawn = false
	wipeGui.IgnoreGuiInset = true
	wipeGui.ScreenInsets = Enum.ScreenInsets.None
	wipeGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	wipeGui.DisplayOrder = 25 -- over the HUD's goal flash (20)
	holder = frame(wipeGui, UDim2.fromOffset(0, 0), UDim2.new(), nil, nil, 1)
	holder.Name = "Band"
	holder.Visible = false
	flash = frame(wipeGui, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, 1)
	flash.Name = "Flash"
	flash.Active = false
	wipeGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- one chevron (">", tip at mid height) of horizontal thickness t whose left edge on the top row is
-- at x0: two rotated bars meeting exactly at the outer tip
local function chevron(x0: number, t: number, color: Color3, h: number, a: number, z: number)
	local tanA, sinA, cosA = math.tan(a), math.sin(a), math.cos(a)
	local w = t * cosA -- bar thickness across it
	local len = (h / 2) / cosA + w * tanA + 8
	local tipX, tipY = x0 + t + tanA * h / 2, h / 2
	for _, side in { -1, 1 } do
		-- top bar runs down-right to the tip (side -1); the bottom bar is its mirror
		local dx, dy = sinA, -side * cosA -- from the tip back along the bar is -d
		local nx, ny = cosA, side * sinA -- toward the outer edge
		local cx = tipX - nx * w / 2 - dx * len / 2
		local cy = tipY - ny * w / 2 - dy * len / 2
		local bar = frame(holder, UDim2.fromOffset(w, len), UDim2.fromOffset(cx, cy), Vector2.new(0.5, 0.5), color, 0)
		bar.Rotation = side * math.deg(a)
		bar.ZIndex = z
	end
end

-- the word on the band: REPLAY, or the goal celebration's word (GoalCutscene sets it before its wipe)
local wipeWord: string = W.Word
local wordLabel: TextLabel? = nil

-- (re)build the band for the current screen size
local function ensureBand()
	local v = wipeGui.AbsoluteSize
	if v.X < 1 or v.Y < 1 then
		v = Workspace.CurrentCamera.ViewportSize
	end
	if (v - builtSize).Magnitude < 1 then
		return
	end
	builtSize = v
	holder:ClearAllChildren()
	local sw, sh = v.X, v.Y
	local a = math.rad(math.clamp(W.Angle, 5, 40))
	local shift = math.tan(a) * sh / 2
	local navyT = sw + shift + sw * 0.04
	-- front (right, leading) to back
	local parts: { { any } } = {
		{ ST.Orange, sw * 0.035, sw * 0.016 },
		{ ST.GoldTop, sw * 0.05, sw * 0.012 },
		{ ST.Navy, navyT, sw * 0.012 },
		{ ST.GoldTop, sw * 0.05, sw * 0.016 },
		{ ST.Orange, sw * 0.035, 0 },
	}
	local right = 0
	local navyX0 = 0
	local lastX0 = 0
	for i, p in parts do
		local t = p[2] :: number
		local x0 = right - t
		chevron(x0, t, p[1] :: Color3, sh, a, 1)
		if i == 3 then
			navyX0 = x0
		end
		lastX0 = x0
		right = x0 - (p[3] :: number)
	end
	xStart = -shift - 2
	xCover = -navyX0 - shift - sw * 0.02
	xEnd = sw - lastX0 + 2
	-- the word rides in the middle of the navy band (centred on screen when covering)
	local box = frame(holder, UDim2.fromOffset(sw * 0.6, sh * 0.2), UDim2.fromOffset(navyX0 + navyT / 2 + shift / 2, sh / 2), Vector2.new(0.5, 0.5), nil, 1)
	box.Rotation = -5
	box.ZIndex = 3
	-- a title like the menu's: TextFx Title (white into pale gold, navy outline) over a solid gold drop
	local l = label(box, wipeWord, LOGO, 100, WHITE)
	wordLabel = l
	l.Size = UDim2.fromScale(1, 1)
	l.TextScaled = true
	l.ZIndex = 4
	local maxSize = Instance.new("UITextSizeConstraint")
	maxSize.MaxTextSize = math.floor(math.clamp(sh * 0.14, 30, 100))
	maxSize.Parent = l
	local drop = math.max(3, sh * 0.008)
	TextFx.apply(l, "Title", {
		stroke = ST.Navy,
		thickness = 6,
		shadowColor = ST.GoldBottom,
		shadowStroke = ST.Navy,
		shadowTransparency = 0,
		shadowOffset = Vector2.new(0, drop),
	})
end

----------------------------------------------------------------------------------------------------
-- wipe: idle -> in -> hold (covered: callbacks run, the cut happens) -> out -> idle
----------------------------------------------------------------------------------------------------

local phase = "idle"
local wipeToken = 0
local callbacks: { () -> () } = {}
local queued = false -- a wipe was asked while the last one was leaving

local beginIn: () -> ()

local function beginOut(token: number)
	if token ~= wipeToken then
		return
	end
	phase = "out"
	local tw = TweenService:Create(holder, TweenInfo.new(W.Out, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { Position = UDim2.fromOffset(xEnd, 0) })
	tw.Completed:Once(function()
		if token ~= wipeToken then
			return
		end
		holder.Visible = false
		phase = "idle"
		if queued then
			queued = false
			beginIn()
		end
	end)
	tw:Play()
end

local function covered(token: number)
	if token ~= wipeToken then
		return
	end
	phase = "hold"
	local list = table.clone(callbacks)
	table.clear(callbacks)
	for _, fn in list do
		task.spawn(fn)
	end
	task.delay(W.Hold, beginOut, token)
end

function beginIn()
	ensureBand()
	wipeToken += 1
	local token = wipeToken
	phase = "in"
	holder.Position = UDim2.fromOffset(xStart, 0)
	holder.Visible = true
	local tw = TweenService:Create(holder, TweenInfo.new(W.In, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(xCover, 0) })
	tw.Completed:Once(function()
		covered(token)
	end)
	tw:Play()
end

-- Swipe the band in; `onCovered` runs while the screen is covered (make the cut there), then it
-- swipes out. A wipe asked while one is coming in shares it.
function ReplayOverlay.wipe(onCovered: (() -> ())?)
	if phase == "hold" then
		if onCovered then
			task.spawn(onCovered)
		end
		return
	end
	if onCovered then
		table.insert(callbacks, onCovered)
	end
	if phase == "idle" then
		beginIn()
	elseif phase == "out" then
		queued = true
	end
end

-- Sets the word the band carries from the next wipe on.
function ReplayOverlay.setWord(word: string)
	wipeWord = word
	local l = wordLabel
	if l and l.Parent then
		l.Text = word
	end
end

-- After a hard cut (the server moved on): show the band covering and swipe it out.
function ReplayOverlay.reveal()
	if phase ~= "idle" then
		return
	end
	ensureBand()
	wipeToken += 1
	local token = wipeToken
	phase = "hold"
	holder.Position = UDim2.fromOffset(xCover, 0)
	holder.Visible = true
	task.delay(W.Hold, beginOut, token)
end

----------------------------------------------------------------------------------------------------
-- bars, badge, card
----------------------------------------------------------------------------------------------------

local function play(inst: Instance, info: TweenInfo, goal: { [string]: any })
	local tw = TweenService:Create(inst, info, goal)
	table.insert(active, tw)
	tw:Play()
end

local function stopPulse()
	local c = pulseConn
	if c then
		c:Disconnect()
	end
	pulseConn = nil
end

local function pulse(dt: number)
	pulseT += dt * R.Badge.PulseSpeed
	local v = 0.5 + 0.5 * math.sin(pulseT)
	haloScale.Scale = 1 + v * 0.9
	dotHalo.BackgroundTransparency = 0.35 + 0.65 * v
end

-- Bars slide in, the badge pops in, the card is filled (it comes in with showCard).
function ReplayOverlay.show(info: CardInfo)
	ReplayOverlay.hide()
	root.Visible = true
	local slide = TweenInfo.new(LB.Time, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	topBar.Position = UDim2.fromScale(0, -LB.Height)
	bottomBar.Position = UDim2.fromScale(0, 1 + LB.Height)
	play(topBar, slide, { Position = UDim2.fromScale(0, 0) })
	play(bottomBar, slide, { Position = UDim2.fromScale(0, 1) })
	badgeWord.Text = info.Badge or R.Badge.Text
	badge.Visible = R.ShowLabel or info.Badge ~= nil
	if badge.Visible then
		badgeScale.Scale = 0.6
		play(badgeScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15), { Scale = 1 })
		pulseT = 0
		pulseConn = RunService.RenderStepped:Connect(pulse)
	end
	local team = Config.Teams[info.Team]
	local c1 = if team then team.Color else ST.NavyTop
	local c2 = if team then team.Dark else ST.Navy
	cardTabGradient.Color = ColorSequence.new(c1, c2)
	cardTabFillGradient.Color = ColorSequence.new(c1, c2)
	cardTeam.Text = if team then team.Name else string.upper(info.Team)
	cardName.Text = info.Scorer
	speedChip.Visible = info.Speed > 0
	speedText.Text = string.format("%d KM/H", math.floor(info.Speed + 0.5))
	assistBox.Visible = info.Assist ~= ""
	assistText.Text = "Assist  " .. info.Assist
	card.Position = UDim2.new(0, CARD_HIDDEN_X, 1 - LB.Height, -18)
end

function ReplayOverlay.showCard()
	play(card, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0, 28, 1 - LB.Height, -18) })
end

function ReplayOverlay.hideCard()
	play(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0, CARD_HIDDEN_X, 1 - LB.Height, -18) })
end

-- Everything off at once (used under the wipe or on a hard exit).
function ReplayOverlay.hide()
	for _, tw in active do
		tw:Cancel()
	end
	table.clear(active)
	stopPulse()
	root.Visible = false
	flash.BackgroundTransparency = 1
end

-- The dunk's white flash.
function ReplayOverlay.flash()
	local D = R.Dunk
	flash.BackgroundTransparency = D.FlashPeak
	play(flash, TweenInfo.new(D.FlashTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
end

-- A small pill (top centre) for `hold` seconds: the replay was skipped for us.
function ReplayOverlay.showPill(text: string, hold: number)
	pillToken += 1
	local token = pillToken
	pillLabel.Text = text
	local v = overlayGui.AbsoluteSize
	if v.X < 1 or v.Y < 1 then
		v = Workspace.CurrentCamera.ViewportSize
	end
	local s = Input.uiScale(v, 0.65)
	pill.Visible = true
	pillScale.Scale = s * 0.6
	TweenService:Create(pillScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = s }):Play()
	task.delay(hold, function()
		if token == pillToken then
			pill.Visible = false
		end
	end)
end

function ReplayOverlay.hidePill()
	pillToken += 1
	pill.Visible = false
end

function ReplayOverlay.start()
	minText = if Input.Touch then Config.Hud.TouchMinTextSize else Config.Hud.MinTextSize
	buildOverlay()
	buildWipeGui()
end

return ReplayOverlay
