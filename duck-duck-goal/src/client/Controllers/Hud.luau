--!strict
-- HUD: logo, score pill and clock, boost dial, shot feed, countdown, goal banner (rotating funny lines), goal flash,
-- scoreboard and results. Reads match state from ReplicatedStorage.Match attributes and stats from
-- duck models. Layout is in 1280x720 pixels (graphics spec 12); a UIScale fits it to the screen.
-- Colours and the trailer's text sizes live in Config.Hud; every word is dressed by TextFx
-- (Config.TextFx presets: Title for banners and the countdown, Display for numbers and the clock,
-- Label for pills, names and rows, Small for sub lines and hints). On touch the boost dial is the BOOST
-- button, a matching JUMP disc sits beside it, a DIVE disc above them and a small ball-cam toggle
-- (Input owns what they do). Small touch buttons get invisible hit areas at least
-- Config.Hud.TapPoints across (tapArea); the scoreboard hint moves under the score chip on touch (out of
-- the thumbstick's lower-left start area), and tapping the score pill opens the scoreboard too.
-- The chip under the score names the mode (Match Kind / Difficulty); a "YOU" tag marks your team's
-- side of the pill and a "YOU" marker floats over your duck at each kickoff.
-- During the goal replay (Replay controller) the HUD shows only the logo and the "Skip replay" pill
-- (showReplay / hideReplay); the replay's own bars, badge and card are in ReplayOverlay.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local Input = require(script.Parent:WaitForChild("Input"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))

local H = Config.Hud
local player = Players.LocalPlayer
local NAVY = H.Navy
local WHITE = Color3.new(1, 1, 1)

local BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local MEDIUM = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
local HEAVY = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
local DISPLAY = Font.fromName("Montserrat", Enum.FontWeight.Bold)
local LOGO = Font.fromEnum(Enum.Font.FredokaOne)

local Hud = {}

-- set by Hud.start; safe no-ops until then
function Hud.showReplay(_onSkip: () -> ()) end
function Hud.hideReplay(_waiting: boolean) end
function Hud.showSkip(_noun: string, _onSkip: () -> ()) end -- the pill for "replay" or "celebration"
function Hud.setSkipVoted(_voted: boolean) end -- this player voted; the pill shows the count
function Hud.setClip(_on: boolean) end

local gui: ScreenGui
local match: Configuration

local MIN_TEXT = if Input.Touch then H.TouchMinTextSize else H.MinTextSize
local T = H.Touch

-- text size: the trailer's size, but never under the project's minimum
local function ts(name: string): number
	return math.max(H.TextSizes[name] or 15, MIN_TEXT)
end

local function corner(parent: Instance, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(1, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = if parent:IsA("TextLabel") then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function gradient(parent: Instance, top: Color3, bottom: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = parent
	return g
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

local function frame(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2?, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundColor3 = color or NAVY
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function padding(parent: Instance, left: number, right: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, left)
	p.PaddingRight = UDim.new(0, right)
	p.Parent = parent
end

local function num(v: unknown): number
	return if type(v) == "number" then v else 0
end

local function fitText(l: TextLabel, size: number, minSize: number?)
	-- shrink long words (OVERTIME!) to fit, never grow past the set size (nor under minSize)
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.floor(size)
	if minSize then
		c.MinTextSize = math.floor(math.min(minSize, size))
	end
	c.Parent = l
end

-- Touch: invisible hit areas at least Config.Hud.TapPoints screen points across, centred on a small
-- button. Resized whenever the HUD's scale changes (Hud.start's rescale). w = 0: as wide as the parent.
type TapArea = { Button: TextButton, W: number, H: number }
local tapAreas: { TapArea } = {}
local hudScale = 1

local function sizeTapArea(a: TapArea)
	local tap = Input.tapPx(hudScale)
	local h = math.max(a.H, tap)
	if a.W <= 0 then
		a.Button.Size = UDim2.new(1, 0, 0, h)
	else
		a.Button.Size = UDim2.fromOffset(math.max(a.W, tap), h)
	end
end

local function tapArea(parent: GuiObject, w: number, h: number, onTap: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = "TapArea"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.Text = ""
	b.ZIndex = 8
	b.Parent = parent
	b.Activated:Connect(onTap)
	local a: TapArea = { Button = b, W = w, H = h }
	table.insert(tapAreas, a)
	sizeTapArea(a)
	return b
end

----------------------------------------------------------------------------------------------------
-- Pieces
----------------------------------------------------------------------------------------------------

local logoHolder: Frame

local function buildLogo()
	-- trailer: 213x127 at (27, 27), but Roblox's menu buttons sit there, so it goes just right of
	-- them (placeLogo); smaller on touch screens
	local size = H.LogoSize
	logoHolder = frame(gui, UDim2.fromOffset(size.X, size.Y), UDim2.fromOffset(18, 60), nil, nil, 1)
	logoHolder.Name = "Logo"
	if Input.Touch then
		local s = Instance.new("UIScale")
		s.Scale = H.LogoTouchScale
		s.Parent = logoHolder
	end
	if H.LogoImage ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = H.LogoImage
		img.ScaleType = Enum.ScaleType.Fit
		img.Size = UDim2.fromScale(1, 1)
		img.Parent = logoHolder
		return
	end
	-- text placeholder: one word on one line, cream-orange "DUCK" + green-teal "BALL!", thick dark
	-- plum outline with a mint glow behind
	local row = frame(logoHolder, UDim2.new(1, 0, 0, 56), UDim2.fromOffset(4, 22), nil, nil, 1)
	row.Name = "Row"
	row.Rotation = -5
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local function word(text: string, order: number, size: number, top: Color3, bottom: Color3, outline: number)
		-- a mint copy with a fatter stroke behind, peeking out round the dark outline
		local mint = Color3.fromRGB(120, 240, 200)
		local box = frame(row, UDim2.fromScale(0, 1), UDim2.new(), nil, nil, 1)
		box.AutomaticSize = Enum.AutomaticSize.X
		box.LayoutOrder = order
		local glow = label(box, text, LOGO, size, mint)
		glow.AutomaticSize = Enum.AutomaticSize.X
		glow.Size = UDim2.fromScale(0, 1)
		stroke(glow, mint, outline + 4, 0.35)
		local l = label(box, text, LOGO, size, WHITE)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.ZIndex = 2
		stroke(l, Color3.fromRGB(52, 26, 66), outline)
		gradient(l, top, bottom)
	end
	word("DUCK", 1, 40, Color3.fromRGB(255, 236, 178), Color3.fromRGB(255, 150, 54), 5)
	word("BALL!", 2, 40, Color3.fromRGB(176, 255, 120), Color3.fromRGB(36, 206, 186), 5)
end

-- keep the logo clear of Roblox's top-bar buttons: just right of them, at the top
local function placeLogo(scale: number)
	local inset = GuiService.TopbarInset
	local x, y = 27, 27
	if inset.Width > 0 then
		-- TopbarInset is in screen pixels; the HUD is scaled, so convert
		x = (inset.Min.X - gui.AbsolutePosition.X + 6) / scale
		y = math.max(inset.Min.Y + 4, 4) / scale
	end
	logoHolder.Position = UDim2.fromOffset(math.max(x, 8), y)
end

-- per-team goal effects: the score box pop, its white flash and the glow sweep across that half.
-- Tweens are made once and replayed, so a goal allocates nothing.
type TeamFx = {
	Scale: UIScale,
	Pop: Tween,
	PopDown: Tween,
	FlashFrame: Frame,
	Flash: Tween,
	SweepGradient: UIGradient,
	SweepFrom: Vector2,
	Sweep: Tween,
}

type ScorePill = {
	Root: Frame,
	Chip: Frame,
	Blue: TextLabel,
	Red: TextLabel,
	Clock: TextLabel,
	Tag: TextLabel,
	YouBlue: Frame,
	YouRed: Frame,
	BlueFx: TeamFx,
	RedFx: TeamFx,
	ClockScale: UIScale,
	ClockFade: Tween,
	ClockBump: Tween,
	ChipGradient: UIGradient,
	ShimmerGradient: UIGradient,
	Shimmer: Tween,
}

local S = H.Score
local CLEAR_LEFT = Vector2.new(-1, 0)
local CLEAR_RIGHT = Vector2.new(1, 0)

-- transparency ramp along a frame's width: `a` at the left edge to `b` at `at`, then `b`
local function ramp(a: number, b: number, at: number): NumberSequence
	if at >= 0.999 then
		return NumberSequence.new(a, b)
	end
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, a),
		NumberSequenceKeypoint.new(at, b),
		NumberSequenceKeypoint.new(1, b),
	})
end

-- a bright band in the middle of an otherwise clear gradient; slide it with Offset -1 -> 1
local function band(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- one "<" (dir -1) or ">" (dir 1) made of two rounded bars, centred at (x, centre)
local function chevron(parent: GuiObject, x: number, dir: number, color: Color3, transparency: number)
	local len, thick = S.ChevronLength, S.ChevronThickness
	local holder = frame(parent, UDim2.fromOffset(len, len * 1.5), UDim2.new(0, x, 0.5, 0), Vector2.new(0.5, 0.5), nil, 1)
	holder.ZIndex = 5
	local dy = len * 0.35
	for _, arm in { -1, 1 } do
		-- "<": top arm "/" (-45), bottom arm "\" (45); ">" mirrors
		local bar = frame(holder, UDim2.fromOffset(len, thick), UDim2.new(0.5, 0, 0.5, arm * dy), Vector2.new(0.5, 0.5), color, transparency)
		bar.Rotation = arm * 45 * -dir
		corner(bar)
	end
end

local function buildScorePill(): ScorePill
	-- trailer layout (score box, BLUE, clock, RED, score box; 262x48 at y 16), grown to S.Size and
	-- dressed up. Root is a clear holder so the shadow can sit under the body (ZIndex is per sibling).
	local w, h = S.Size.X, S.Size.Y
	local root = frame(gui, UDim2.fromOffset(w, h), UDim2.new(0.5, 0, 0, S.Top), Vector2.new(0.5, 0), nil, 1)
	root.Name = "ScorePill"

	-- soft drop shadow
	for i = S.ShadowLayers, 1, -1 do
		local grow = S.ShadowSpread * i * 2
		local layer = frame(root, UDim2.new(1, grow, 1, grow), UDim2.new(0.5, 0, 0.5, S.ShadowOffset), Vector2.new(0.5, 0.5), S.ShadowColor, 1 - S.ShadowAlpha)
		layer.ZIndex = 1
		corner(layer)
	end

	-- glossy navy body
	local body = frame(root, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, S.Transparency)
	body.Name = "Body"
	body.ZIndex = 2
	corner(body)
	gradient(body, S.NavyTop, S.NavyBottom)
	stroke(body, WHITE, 1, S.RimTransparency)

	-- a half-width overlay with a horizontal transparency gradient (wings and sweeps)
	local function half(x: number, color: Color3, transparency: NumberSequence, z: number): UIGradient
		local f = frame(body, UDim2.fromScale(0.5, 1), UDim2.fromScale(x, 0), nil, color)
		f.ZIndex = z
		corner(f)
		local g = Instance.new("UIGradient")
		g.Transparency = transparency
		g.Parent = f
		return g
	end
	half(0, S.WingBlue, ramp(S.WingTransparency, 1, S.WingReach), 1)
	half(
		0.5,
		S.WingRed,
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1 - S.WingReach, 1),
			NumberSequenceKeypoint.new(1, S.WingTransparency),
		}),
		1
	)
	local blueSweep = half(0, S.SweepBlue, band(S.SweepTransparency), 2)
	blueSweep.Offset = CLEAR_LEFT
	local redSweep = half(0.5, S.SweepRed, band(S.SweepTransparency), 2)
	redSweep.Offset = CLEAR_RIGHT

	-- white sheen over the top half, and the countdown glint that drifts across it
	local function topHalf(z: number): Frame
		local f = frame(body, UDim2.new(1, -h * 0.4, 0.5, -2), UDim2.new(0.5, 0, 0, 2), Vector2.new(0.5, 0), WHITE)
		f.ZIndex = z
		corner(f)
		return f
	end
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Transparency = ramp(S.SheenTransparency, 1, 1)
	sheen.Parent = topHalf(3)
	local shimmer = Instance.new("UIGradient")
	shimmer.Transparency = band(S.ShimmerTransparency)
	shimmer.Offset = CLEAR_LEFT
	shimmer.Parent = topHalf(3)

	-- darker inset behind the clock
	local inset = frame(body, UDim2.fromOffset(S.InsetSize.X, S.InsetSize.Y), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), S.InsetColor, S.InsetTransparency)
	inset.ZIndex = 4
	corner(inset, UDim.new(0, 10))
	stroke(inset, WHITE, 1, 0.88)
	local clock = label(inset, "3:00", DISPLAY, ts("Clock"), WHITE)
	clock.Size = UDim2.fromScale(1, 1)
	clock.ZIndex = 2
	local clockScale = Instance.new("UIScale")
	clockScale.Parent = clock
	TextFx.apply(clock, "Display")

	-- glossy score boxes with a strong rim, a pop scale and a white flash
	local boxSize = S.BoxSize
	local function box(x: number, colors: { Color3 }): (TextLabel, Frame, UIScale)
		local b = frame(body, UDim2.fromOffset(boxSize, boxSize), UDim2.new(x, (if x == 0 then 1 else -1) * (S.BoxInset + boxSize / 2), 0.5, 0), Vector2.new(0.5, 0.5), WHITE) -- centred, so the pop grows from the middle
		b.ZIndex = 6
		corner(b, UDim.new(0, S.BoxCorner))
		gradient(b, colors[1], colors[2])
		stroke(b, WHITE, S.BoxRimThickness, S.BoxRimTransparency)
		local scale = Instance.new("UIScale")
		scale.Parent = b
		local gloss = frame(b, UDim2.new(1, -6, 0.5, -3), UDim2.new(0.5, 0, 0, 3), Vector2.new(0.5, 0), WHITE)
		corner(gloss, UDim.new(0, S.BoxCorner - 3))
		local gg = Instance.new("UIGradient")
		gg.Rotation = 90
		gg.Transparency = ramp(S.BoxSheenTransparency, 1, 1)
		gg.Parent = gloss
		local flashFrame = frame(b, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, 1)
		corner(flashFrame, UDim.new(0, S.BoxCorner))
		local l = label(b, "0", DISPLAY, ts("ScoreNumber"), WHITE)
		l.Size = UDim2.fromScale(1, 1)
		l.ZIndex = 3
		TextFx.apply(l, "Display")
		return l, flashFrame, scale
	end
	local blue, blueFlash, blueScale = box(0, H.BlueBox)
	local red, redFlash, redScale = box(1, H.RedBox)

	-- team names with chevrons between them and the clock
	local boxEdge = S.BoxInset + boxSize
	local insetEdge = w / 2 - S.InsetSize.X / 2
	local len, gap = S.ChevronLength, S.ChevronGap
	local nearX = insetEdge - 6 - len / 2 -- chevron nearest the clock, from the pill's edge
	local farX = nearX - gap
	local nameRight = farX - len / 2 - 4
	local function side(text: string, mirrored: boolean, color: Color3)
		local function at(px: number): number
			return if mirrored then w - px else px
		end
		local l = label(body, text, BOLD, ts("TeamLabel"), WHITE)
		l.ZIndex = 5
		l.Size = UDim2.new(0, nameRight - boxEdge - 4, 1, 0)
		l.AnchorPoint = Vector2.new(0.5, 0)
		l.Position = UDim2.fromOffset(at((boxEdge + 4 + nameRight) / 2), 0)
		TextFx.apply(l, "Label")
		-- blue's chevrons point left at its name ("BLUE <<"), red's right (">> RED"); flipped if not
		-- ChevronsTowardName. The one next to the name is solid, the other faded.
		local toward = if S.ChevronsTowardName then 1 else -1
		local dir = (if mirrored then 1 else -1) * toward
		local fade = S.ChevronFade
		chevron(body, at(farX), dir, color, if toward == 1 then 0 else fade)
		chevron(body, at(nearX), dir, color, if toward == 1 then fade else 0)
	end
	side("BLUE", false, S.ChevronBlue)
	side("RED", true, S.ChevronRed)

	-- "YOU" tags: a small gold pill under your team's score box, on the pill's bottom edge
	local function youTag(mirrored: boolean): Frame
		local size = ts("YouTag")
		local x = S.BoxInset + boxSize / 2
		local t = frame(root, UDim2.fromOffset(0, size + 6), UDim2.new(if mirrored then 1 else 0, if mirrored then -x else x, 1, 0), Vector2.new(0.5, 0.5), WHITE)
		t.Name = if mirrored then "YouRed" else "YouBlue"
		t.AutomaticSize = Enum.AutomaticSize.X
		t.ZIndex = 7
		t.Visible = false
		corner(t)
		padding(t, 8, 8)
		gradient(t, H.YouMarker.Color, H.BoostFullDisc[2])
		stroke(t, H.YouMarker.Stroke, 1.5, 0.2)
		local l = label(t, H.YourTeamTag, HEAVY, size, H.YouMarker.Stroke)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.ZIndex = 8
		return t
	end
	local youBlue = youTag(false)
	local youRed = youTag(true)

	-- mode / OVERTIME chip ("VS BOTS · MEDIUM"): trailer 91x17; grows to fit the minimum text size, and sits
	-- under the bigger pill and its shadow
	local textSize = ts("Tag")
	local chip = frame(gui, UDim2.fromOffset(0, math.max(17, textSize + 7)), UDim2.new(0.5, 0, 0, S.ChipTop), Vector2.new(0.5, 0), WHITE, 0.08)
	chip.AutomaticSize = Enum.AutomaticSize.X
	corner(chip)
	padding(chip, 12, 12)
	stroke(chip, WHITE, 1, S.ChipRimTransparency)
	local chipGradient = gradient(chip, S.ChipColors[1], S.ChipColors[2])
	local minSize = Instance.new("UISizeConstraint")
	minSize.MinSize = Vector2.new(91, 0)
	minSize.Parent = chip
	local tag = label(chip, H.ChipText, BOLD, textSize, WHITE)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromScale(0, 1)
	tag.ZIndex = 2
	TextFx.apply(tag, "Label", { shadowOffset = Vector2.new(0, 1) })

	local function teamFx(scale: UIScale, flashFrame: Frame, sweep: UIGradient, from: Vector2): TeamFx
		local fx: TeamFx = {
			Scale = scale,
			Pop = TweenService:Create(scale, TweenInfo.new(S.PopUpTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = S.PopScale }),
			PopDown = TweenService:Create(scale, TweenInfo.new(S.PopDownTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }),
			FlashFrame = flashFrame,
			Flash = TweenService:Create(flashFrame, TweenInfo.new(S.FlashTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }),
			SweepGradient = sweep,
			SweepFrom = from,
			Sweep = TweenService:Create(sweep, TweenInfo.new(S.SweepTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Offset = -from }),
		}
		fx.Pop.Completed:Connect(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				fx.PopDown:Play()
			end
		end)
		return fx
	end

	return {
		Root = root,
		Chip = chip,
		Blue = blue,
		Red = red,
		Clock = clock,
		Tag = tag,
		YouBlue = youBlue,
		YouRed = youRed,
		-- blue sweeps left to right across its half, red right to left
		BlueFx = teamFx(blueScale, blueFlash, blueSweep, CLEAR_LEFT),
		RedFx = teamFx(redScale, redFlash, redSweep, CLEAR_RIGHT),
		ClockScale = clockScale,
		ClockFade = TweenService:Create(clock, TweenInfo.new(S.WarnTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextColor3 = WHITE }),
		ClockBump = TweenService:Create(clockScale, TweenInfo.new(S.WarnTime * 0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }),
		ChipGradient = chipGradient,
		ShimmerGradient = shimmer,
		Shimmer = TweenService:Create(
			shimmer,
			TweenInfo.new(S.ShimmerTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, S.ShimmerPause),
			{ Offset = CLEAR_RIGHT }
		),
	}
end

-- goal: pop and flash the box, sweep the team's glow across its half
local function popTeam(fx: TeamFx)
	fx.Scale.Scale = 1
	fx.Pop:Play()
	fx.FlashFrame.BackgroundTransparency = 0
	fx.Flash:Play()
	fx.SweepGradient.Offset = fx.SweepFrom
	fx.Sweep:Play()
end

-- One clockwise arc of the boost ring, built from two half-clipped rings whose UIGradients hide
-- the unfilled part. Uses the ui_ring texture once its id is in Config.Textures, else a UIStroke.
type Arc = { Left: UIGradient, Right: UIGradient, Paint: (Color3) -> () }

local RING_THICKNESS = 8
local HALF_MASK = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1),
	NumberSequenceKeypoint.new(1, 1),
})

local function ringShape(parent: GuiObject, color: Color3, transparency: number): (Instance, (Color3) -> ())
	local image = Config.texture("UiRing", "")
	if image ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = image
		img.ImageColor3 = color
		img.ImageTransparency = transparency
		img.Size = UDim2.fromScale(1, 1)
		img.Parent = parent
		return img, function(c: Color3)
			img.ImageColor3 = c
		end
	end
	-- fallback: a circle's outer stroke; the stroke sits outside the frame, so inset by its width
	local f = frame(parent, UDim2.new(1, -RING_THICKNESS * 2, 1, -RING_THICKNESS * 2), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), WHITE, 1)
	corner(f)
	local s = stroke(f, color, RING_THICKNESS, transparency)
	return s, function(c: Color3)
		s.Color = c
	end
end

local function buildArc(parent: GuiObject, color: Color3): Arc
	local function half(x: number): (UIGradient, (Color3) -> ())
		local clip = frame(parent, UDim2.fromScale(0.5, 1), UDim2.fromScale(x, 0), nil, nil, 1)
		clip.ClipsDescendants = true
		local holder = frame(clip, UDim2.fromScale(2, 1), UDim2.fromScale(if x == 0 then 0 else -1, 0), nil, nil, 1)
		local shape, paint = ringShape(holder, color, 0)
		local g = Instance.new("UIGradient")
		g.Transparency = HALF_MASK
		g.Parent = shape
		return g, paint
	end
	local left, paintL = half(0)
	local right, paintR = half(0.5)
	return {
		Left = left,
		Right = right,
		Paint = function(c: Color3)
			paintL(c)
			paintR(c)
		end,
	}
end

local function setArc(arc: Arc, frac: number)
	-- the opaque half of each gradient points along its rotation: 0 = left, 90 = up, 180 = right
	local deg = math.clamp(frac, 0, 1) * 360
	arc.Right.Rotation = math.clamp(deg, 0, 180) -- 12 o'clock to 6, through 3
	arc.Left.Rotation = 180 + math.clamp(deg - 180, 0, 180) -- 6 o'clock to 12, through 9
end

type Dial = {
	Root: Frame,
	Track: GuiObject,
	Arc: Arc,
	Disc: Frame,
	Layers: { Frame },
	Number: TextLabel,
	NumberFx: TextFx.Handle,
	WordFx: TextFx.Handle,
	Full: boolean,
}

-- navy disc with a soft lighter centre (radial gradient faked with concentric layers)
local function discShape(parent: GuiObject, size: number, colors: { Color3 }): (Frame, { Frame })
	local disc = frame(parent, UDim2.fromOffset(size, size), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), colors[2])
	corner(disc)
	local layers: { Frame } = {}
	for _, s in { 0.86, 0.68, 0.48 } do
		local layer = frame(disc, UDim2.fromScale(s, s), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), colors[1], 0.62)
		corner(layer)
		table.insert(layers, layer)
	end
	return disc, layers
end

-- touch press feedback: shrink a little and light up (a white veil over the disc)
local function pressFeedback(target: GuiObject, disc: GuiObject, base: number): (boolean) -> ()
	local scale = Instance.new("UIScale")
	scale.Scale = base
	scale.Parent = target
	local veil = frame(disc, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, 1)
	veil.ZIndex = 3
	corner(veil)
	local info = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	return function(on: boolean)
		TweenService:Create(scale, info, { Scale = if on then base * T.PressedScale else base }):Play()
		TweenService:Create(veil, info, { BackgroundTransparency = if on then 0.78 else 1 }):Play()
	end
end

-- an invisible round-ish hit area, centred on its parent
local function hitButton(parent: GuiObject, name: string, share: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromScale(0.5, 0.5)
	b.Size = UDim2.fromScale(share, share)
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.Text = ""
	b.ZIndex = 5
	b.Parent = parent
	return b
end

local function buildDial(): Dial
	-- trailer: 102 across, centre (1191, 636); disc 84; ring 8 thick
	local size = 102
	local root = frame(gui, UDim2.fromOffset(size, size), UDim2.new(1, -89, 1, -84), Vector2.new(0.5, 0.5), nil, 1)
	root.Name = "BoostDial"
	local wordSize = ts("BoostWord")
	if Input.Touch then
		-- the dial is the BOOST button: same corner as the trailer, bigger for a thumb
		root.Position = UDim2.new(1, -T.BoostCenter.X, 1, -T.BoostCenter.Y)
		-- the word is scaled up with the dial, so it needs less base size to stay readable
		wordSize = math.max(H.TextSizes.BoostWord, math.ceil(MIN_TEXT / T.BoostScale))
	end
	local track = frame(root, UDim2.fromScale(1, 1), UDim2.new(), nil, nil, 1)
	ringShape(track, WHITE, 0.85)
	local arc = buildArc(root, H.BoostCharge)

	local disc, layers = discShape(root, 84, H.BoostDisc)
	local numberSize = ts("BoostNumber")
	local n = label(disc, "0", DISPLAY, numberSize, WHITE)
	n.AnchorPoint = Vector2.new(0.5, 0.5)
	n.Size = UDim2.new(1, 0, 0, numberSize + 4)
	n.Position = UDim2.fromScale(0.5, 0.42)
	n.ZIndex = 2
	local numberFx = TextFx.apply(n, "Display")
	local word = label(disc, "BOOST", BOLD, wordSize, WHITE)
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Size = UDim2.new(1, 0, 0, wordSize + 2)
	word.Position = UDim2.fromScale(0.5, 0.72)
	word.ZIndex = 2
	local wordFx = TextFx.apply(word, "Label", { top = H.BoostWordFill[1], bottom = H.BoostWordFill[2], shadowOffset = Vector2.new(0, 1) })

	if Input.Touch then
		local pressed = pressFeedback(root, disc, T.BoostScale)
		Input.bindBoostButton(hitButton(root, "BoostButton", T.BoostHit), pressed)
	end
	return {
		Root = root,
		Track = track,
		Arc = arc,
		Disc = disc,
		Layers = layers,
		Number = n,
		NumberFx = numberFx,
		WordFx = wordFx,
		Full = false,
	}
end

-- full meter: gold disc, white number in a navy outline, navy word (clip 2)
local function setDialFull(dial: Dial, full: boolean)
	dial.Full = full
	local colors = if full then H.BoostFullDisc else H.BoostDisc
	dial.Disc.BackgroundColor3 = colors[2]
	for _, layer in dial.Layers do
		layer.BackgroundColor3 = colors[1]
	end
	local P = Config.TextFx.Presets
	if full then
		dial.NumberFx:setColors(WHITE, H.BoostFullNumberBottom, H.BoostFullWord)
		dial.WordFx:setColors(H.BoostFullWord, H.BoostFullWord, H.BoostFullWordStroke)
	else
		dial.NumberFx:setColors(P.Display.Top, P.Display.Bottom, P.Display.Stroke)
		dial.WordFx:setColors(H.BoostWordFill[1], H.BoostWordFill[2], P.Label.Stroke)
	end
end

local function buildJump(): Frame
	-- touch only: a navy disc with a white ring, like the dial, to the dial's left
	local size = T.JumpSize
	local root = frame(gui, UDim2.fromOffset(size, size), UDim2.new(1, -T.JumpCenter.X, 1, -T.JumpCenter.Y), Vector2.new(0.5, 0.5), nil, 1)
	root.Name = "JumpButton"
	local disc, _ = discShape(root, size, H.BoostDisc)
	stroke(disc, WHITE, 3, 0.15)
	local word = label(disc, "JUMP", BOLD, math.max(ts("BoostWord"), MIN_TEXT), WHITE)
	word.Size = UDim2.fromScale(1, 1)
	word.ZIndex = 2
	TextFx.apply(word, "Label")
	local pressed = pressFeedback(root, disc, 1)
	Input.bindJumpButton(hitButton(root, "Hit", T.JumpHit), pressed)
	return root
end

-- touch only: the DIVE disc (hold to dive, let go to burst out), above the gap between BOOST and JUMP
local function buildDive(): Frame
	local size = T.DiveSize
	local root = frame(gui, UDim2.fromOffset(size, size), UDim2.new(1, -T.DiveCenter.X, 1, -T.DiveCenter.Y), Vector2.new(0.5, 0.5), nil, 1)
	root.Name = "DiveButton"
	local disc, _ = discShape(root, size, H.DiveDisc)
	stroke(disc, H.DiveRing, 3, 0.1)
	local word = label(disc, "DIVE", BOLD, math.max(ts("BoostWord"), MIN_TEXT), WHITE)
	word.Size = UDim2.fromScale(1, 1)
	word.ZIndex = 2
	TextFx.apply(word, "Label")
	local pressed = pressFeedback(root, disc, 1)
	Input.bindDiveButton(hitButton(root, "Hit", T.DiveHit), pressed)
	return root
end

-- touch only: a small ball-cam toggle above BOOST (gold ring = ball cam on; off = drag to look)
local function buildCamToggle(): Frame
	local size = T.CamSize
	local root = frame(gui, UDim2.fromOffset(size, size), UDim2.new(1, -T.CamCenter.X, 1, -T.CamCenter.Y), Vector2.new(0.5, 0.5), NAVY, 0.3)
	root.Name = "BallCamButton"
	corner(root)
	local ring = stroke(root, WHITE, 3, 0.1)
	local icon = label(root, "", BOLD, math.floor(size * 0.5), WHITE)
	icon.Size = UDim2.fromScale(1, 1)
	icon.ZIndex = 2
	local function refresh()
		icon.Text = if Input.BallCam then H.BallCamOnIcon else H.BallCamOffIcon
		ring.Color = if Input.BallCam then H.YouMarker.Color else WHITE
	end
	refresh()
	Input.onBallCamChanged(refresh)
	tapArea(root, size, size, Input.toggleBallCam)
	return root
end

local feedList: Frame
local feedHint: Frame
local FEED_ROW = math.max(18, ts("Feed") + 10)
local FEED_NAME_MAX = 190 -- long names are cut with "..." so a row never runs past its pill

local function buildFeed()
	-- trailer: rows left-aligned at x 65 above the scoreboard hint (x 65-184, y 654-682)
	feedList = frame(gui, UDim2.fromOffset(520, 5 * (FEED_ROW + 4)), UDim2.new(0, 65, 1, -78), Vector2.new(0, 1), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = feedList

	local keyW = math.max(35, ts("HintKey") * 2.4 + 4)
	local textW = math.ceil(ts("Hint") * 5.4) -- "Scoreboard" in TextFx Small, with room for its outline
	local hintH = math.max(28, ts("Hint") + 12)
	local hintW = 4 + keyW + 9 + textW + 14
	local hint = frame(gui, UDim2.fromOffset(hintW, hintH), UDim2.new(0, 65, 1, -38), Vector2.new(0, 1), NAVY, H.NavyTransparency)
	if Input.Touch then
		-- out of the thumbstick's lower-left start area: centred under the score chip
		hint.AnchorPoint = Vector2.new(0.5, 0)
		hint.Position = UDim2.new(0.5, 0, 0, H.Score.ChipTop + math.max(17, ts("Tag") + 7) + 6)
	end
	corner(hint) -- the trailer's hint is a full pill
	feedHint = hint
	local key = frame(hint, UDim2.fromOffset(keyW, hintH - 7), UDim2.new(0, 4, 0.5, 0), Vector2.new(0, 0.5), NAVY, 1)
	corner(key, UDim.new(0, 5))
	stroke(key, WHITE, 1, 0.3)
	local k = label(key, if Input.Touch then "TAP" else "TAB", BOLD, ts("HintKey"), WHITE)
	k.Size = UDim2.fromScale(1, 1)
	TextFx.apply(k, "Label", { shadow = false })
	local t = label(hint, "Scoreboard", MEDIUM, ts("Hint"), WHITE)
	t.Size = UDim2.new(0, textW + 6, 1, 0)
	t.Position = UDim2.fromOffset(4 + keyW + 9, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	TextFx.apply(t, "Small")
	if Input.Touch then
		tapArea(hint, hintW, hintH, function()
			Input.Scoreboard = not Input.Scoreboard
		end)
	end
end

local feedOrder = 0
local function pushFeed(name: string, team: string, kind: string, detail: string, points: number)
	feedOrder += 1
	-- a CanvasGroup so the whole row fades as one
	local row = Instance.new("CanvasGroup")
	row.Size = UDim2.fromOffset(0, FEED_ROW)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.BackgroundColor3 = NAVY
	row.BackgroundTransparency = 0.25
	row.BorderSizePixel = 0
	row.GroupTransparency = 1
	row.LayoutOrder = feedOrder
	corner(row)
	padding(row, 9, 4)
	local maxSize = Instance.new("UISizeConstraint")
	maxSize.MaxSize = Vector2.new(510, FEED_ROW)
	maxSize.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local dot = frame(row, UDim2.fromOffset(8, 8), UDim2.new(), nil, if team == "Red" then H.RedDot else H.BlueDot)
	dot.LayoutOrder = 1
	corner(dot)
	-- each word sits in its own clear holder, so its TextFx shadow stays out of the row's layout
	local function text(t: string, preset: string, size: number, order: number, overrides: TextFx.Overrides?): TextLabel
		local holder = frame(row, UDim2.fromOffset(0, FEED_ROW), UDim2.new(), nil, nil, 1)
		holder.AutomaticSize = Enum.AutomaticSize.X
		holder.LayoutOrder = order
		local l = label(holder, t, BOLD, size, WHITE)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.ZIndex = 2
		TextFx.apply(l, preset, overrides)
		return l
	end
	local nameLabel = text(name, "Label", ts("Feed"), 2)
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local nameMax = Instance.new("UISizeConstraint")
	nameMax.MaxSize = Vector2.new(FEED_NAME_MAX, FEED_ROW)
	nameMax.Parent = nameLabel
	text(string.upper(kind), "Label", ts("FeedSmall"), 3, { top = H.FeedKindFill[1], bottom = H.FeedKindFill[2] })
	if detail ~= "" then
		text(detail, "Small", ts("FeedSmall"), 4, { top = WHITE, bottom = H.FeedDetail })
	end
	local badge = frame(row, UDim2.fromOffset(0, FEED_ROW - 6), UDim2.new(), nil, WHITE)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.LayoutOrder = 5
	corner(badge)
	padding(badge, 8, 8)
	gradient(badge, H.BadgeTop, H.Badge)
	local bl = label(badge, "+" .. points, BOLD, ts("FeedSmall"), NAVY)
	bl.AutomaticSize = Enum.AutomaticSize.X
	bl.Size = UDim2.fromScale(0, 1)
	bl.ZIndex = 2
	TextFx.apply(bl, "Label", { top = NAVY, bottom = NAVY, thickness = 0, shadow = false })
	row.Parent = feedList

	-- keep the last five
	local rows = {}
	for _, child in feedList:GetChildren() do
		if child:IsA("CanvasGroup") then
			table.insert(rows, child)
		end
	end
	table.sort(rows, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #rows > 5 do
		local old = table.remove(rows, 1)
		if old then
			old:Destroy()
		end
	end
	-- in, hold, dim to 60%, then out (trailer: older rows fade)
	TweenService:Create(row, TweenInfo.new(0.15), { GroupTransparency = 0 }):Play()
	task.delay(3, function()
		if row.Parent then
			TweenService:Create(row, TweenInfo.new(0.8), { GroupTransparency = 0.4 }):Play()
		end
	end)
	task.delay(5.6, function()
		if row.Parent then
			local t = TweenService:Create(row, TweenInfo.new(0.4), { GroupTransparency = 1 })
			t:Play()
			t.Completed:Wait()
			row:Destroy()
		end
	end)
end

type Banner = {
	Root: Frame,
	Scale: UIScale,
	Big: TextLabel,
	BigFx: TextFx.Handle, -- Title preset; fill recoloured per banner (team colour, overtime gold)
	Pill: Frame,
	PillGradient: UIGradient,
	PillText: TextLabel,
	Sub: TextLabel,
	Droplets: { Frame },
}

local function buildBanner(): Banner
	-- trailer: DUNCK! text block centred at y ~275, "BLUE SCORES" pill 193x37 at y 365-403
	local root = frame(gui, UDim2.fromOffset(760, 260), UDim2.fromScale(0.5, 0.46), Vector2.new(0.5, 0.5), nil, 1)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	-- the goal line: Title preset (FredokaOne, white into the team colour, navy outline, soft drop)
	local big = label(root, "GOAL!", LOGO, ts("Dunck"), WHITE)
	fitText(big, ts("Dunck"))
	big.Size = UDim2.new(1, 0, 0, 150)
	big.ZIndex = 2
	local bigFx = TextFx.apply(big, "Title", { thickness = H.GoalTextStrokeThickness, stroke = H.GoalTextStroke })
	-- splash droplets behind the text
	local drops: { Frame } = {}
	local count = if Input.Touch then math.floor(H.GoalDroplets / 2) else H.GoalDroplets
	for i = 1, count do
		local d = frame(root, UDim2.fromOffset(14, 14), UDim2.fromScale(0.5, 0.3), Vector2.new(0.5, 0.5), WHITE, 1)
		corner(d, UDim.new(1, 0))
		d.ZIndex = 0
		drops[i] = d
	end
	-- "BLUE SCORES" pill: y 166-206, clear of the line's shadow (150 + 6) above and the sub line below
	local pill = frame(root, UDim2.fromOffset(0, 40), UDim2.new(0.5, 0, 0, 166), Vector2.new(0.5, 0), WHITE)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.ZIndex = 2
	corner(pill, UDim.new(0, 20))
	padding(pill, 30, 30)
	stroke(pill, WHITE, 2, 0.35)
	local minSize = Instance.new("UISizeConstraint")
	minSize.MinSize = Vector2.new(193, 40)
	minSize.Parent = pill
	local pg = gradient(pill, H.BluePill[1], H.BluePill[2])
	local pt = label(pill, "BLUE SCORES", BOLD, ts("ScoresPill"), WHITE)
	pt.AutomaticSize = Enum.AutomaticSize.X
	pt.Size = UDim2.fromScale(0, 1)
	pt.AnchorPoint = Vector2.new(0.5, 0)
	pt.Position = UDim2.fromScale(0.5, 0)
	pt.ZIndex = 2
	TextFx.apply(pt, "Label", { thickness = 2 })
	-- scorer, speed and assist: y 216-242, shrinks to fit rather than running off the sides
	local sub = label(root, "", BOLD, ts("Sub"), WHITE)
	sub.Size = UDim2.new(1, -40, 0, 26)
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.new(0.5, 0, 0, 216)
	sub.ZIndex = 2
	fitText(sub, ts("Sub") + 2, math.max(H.TextSizes.SubMin or 15, MIN_TEXT))
	TextFx.apply(sub, "Label")
	return {
		Root = root,
		Scale = scale,
		Big = big,
		BigFx = bigFx,
		Pill = pill,
		PillGradient = pg,
		PillText = pt,
		Sub = sub,
		Droplets = drops,
	}
end

-- shuffle bag of goal lines: every line once before any repeats, never the same line twice running
local goalBag: { string } = {}
local lastGoalLine = ""
local function nextGoalLine(): string
	if #goalBag == 0 then
		for _, line in H.GoalLines do
			table.insert(goalBag, line)
		end
		for i = #goalBag, 2, -1 do
			local j = math.random(1, i)
			goalBag[i], goalBag[j] = goalBag[j], goalBag[i]
		end
		if #goalBag > 1 and goalBag[#goalBag] == lastGoalLine then
			goalBag[#goalBag], goalBag[1] = goalBag[1], goalBag[#goalBag]
		end
	end
	local line = table.remove(goalBag) or "GOAL!"
	lastGoalLine = line
	return line
end

-- the fancy extras for a goal banner: team fill, wobble in, a shine sweep and a droplet burst
local function dressGoalBanner(b: Banner, teamColor: Color3, light: Color3)
	b.BigFx:setColors(H.GoalTextTop, teamColor)
	TextFx.shine(b.Big, H.GoalShineTime)
	b.Root.Rotation = -H.GoalWobble
	TweenService:Create(b.Root, TweenInfo.new(0.55, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	for i, d in b.Droplets do
		local a = (i / #b.Droplets) * math.pi * 2 + math.random() * 0.4
		local dist = 180 + math.random() * 160
		local size = 8 + math.random() * 12
		d.BackgroundColor3 = if i % 3 == 0 then WHITE else light
		d.BackgroundTransparency = 0.1
		d.Size = UDim2.fromOffset(size, size)
		d.Position = UDim2.fromScale(0.5, 0.3)
		TweenService:Create(d, TweenInfo.new(0.7 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(a) * dist, 0.3, math.sin(a) * dist * 0.5 + 40),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(size * 0.4, size * 0.4),
		}):Play()
	end
end

local bannerToken = 0
local function showBanner(b: Banner, big: string, pillText: string?, pillColors: { Color3 }?, sub: string, seconds: number)
	bannerToken += 1
	local token = bannerToken
	b.Big.Text = big
	-- plain banners (OVERTIME!) use the gold fill and no shine; dressGoalBanner overrides after
	b.BigFx:setColors(H.OvertimeFill[1], H.OvertimeFill[2])
	local oldShine = b.Big:FindFirstChild("TextFxShine")
	if oldShine then
		oldShine:Destroy()
	end
	b.Root.Rotation = 0
	b.Pill.Visible = pillText ~= nil
	if pillText then
		b.PillText.Text = pillText
		local c = pillColors or H.BluePill
		b.PillGradient.Color = ColorSequence.new(c[1], c[2])
	end
	b.Sub.Text = sub
	b.Root.Visible = true
	-- pop-in: 0.6 -> 1.08 -> 1 over 0.35 s
	b.Scale.Scale = 0.6
	local grow = TweenService:Create(b.Scale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.08 })
	grow:Play()
	grow.Completed:Connect(function()
		if token == bannerToken then
			TweenService:Create(b.Scale, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Scale = 1 }):Play()
		end
	end)
	task.delay(seconds, function()
		if token == bannerToken then
			local t = TweenService:Create(b.Scale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
			t:Play()
			t.Completed:Wait()
			if token == bannerToken then
				b.Root.Visible = false
			end
		end
	end)
end

local function hideBanner(b: Banner)
	bannerToken += 1
	b.Root.Visible = false
end

----------------------------------------------------------------------------------------------------
-- Goal replay: the "Skip replay" pill (bottom centre, on the replay's letterbox bar), a keycap like
-- the home menu's buttons (Config.Replay.Style): a glossy navy face over a darker base that lifts on
-- hover, sinks on press and rings on click, with the key in a gold keycap. The pill is a button, so
-- a tap or click skips too.
----------------------------------------------------------------------------------------------------

local skipTap: () -> () = function() end -- set in Hud.start

type ReplayUi = {
	Skip: TextButton,
	Badge: Frame,
	Key: TextLabel,
	Text: TextLabel,
	Wait: Frame,
}

local function buildReplayUi(): ReplayUi
	local RS = Config.Replay.Style
	local depth = RS.KeyDepth
	local textSize = math.max(17, MIN_TEXT)
	local skip = Instance.new("TextButton")
	skip.Name = "SkipReplay"
	skip.AutoButtonColor = false
	skip.Text = ""
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.new(0.5, 0, 1, -22)
	skip.Size = UDim2.fromOffset(0, 44 + depth)
	skip.AutomaticSize = Enum.AutomaticSize.X
	skip.BackgroundTransparency = 1
	skip.BorderSizePixel = 0
	skip.Visible = false
	skip.Parent = gui
	if Input.Touch then
		-- (a tap anywhere skips too, in Replay; this keeps the pill itself a full-size target)
		tapArea(skip, 0, 44 + depth, function()
			skipTap()
		end)
	end
	-- darker base, then the face on top of it
	local base = frame(skip, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, depth), nil, RS.KeyBase, 0)
	corner(base)
	local face = frame(skip, UDim2.fromOffset(0, 44), UDim2.new(), nil, WHITE, 0)
	face.AutomaticSize = Enum.AutomaticSize.X
	face.ZIndex = 2
	corner(face)
	gradient(face, RS.NavyTop, RS.Navy)
	stroke(face, WHITE, 2.5, RS.Rim)
	padding(face, 6, 20)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = face
	local pressInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local hovering = false
	local function setLift(y: number)
		TweenService:Create(face, pressInfo, { Position = UDim2.fromOffset(0, y) }):Play()
	end
	skip.MouseEnter:Connect(function()
		hovering = true
		setLift(-2)
	end)
	skip.MouseLeave:Connect(function()
		hovering = false
		setLift(0)
	end)
	skip.MouseButton1Down:Connect(function()
		setLift(depth - 1)
	end)
	skip.MouseButton1Up:Connect(function()
		setLift(if hovering then -2 else 0)
	end)
	skip.Activated:Connect(function()
		-- a ring grows out of the face and fades
		local ring = frame(skip, UDim2.new(1, 0, 0, 44), UDim2.new(0.5, 0, 0, 22), Vector2.new(0.5, 0.5), WHITE, 1)
		ring.ZIndex = 3
		corner(ring)
		local rs = Instance.new("UIStroke")
		rs.Color = RS.GoldTop
		rs.Thickness = 3
		rs.Parent = ring
		local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ring, info, { Size = UDim2.new(1, 18, 0, 62) }):Play()
		TweenService:Create(rs, info, { Transparency = 1 }):Play()
		task.delay(0.4, function()
			ring:Destroy()
		end)
	end)
	-- the key: a small gold keycap
	local keyHolder = frame(face, UDim2.fromOffset(0, 34), UDim2.new(), nil, nil, 1)
	keyHolder.AutomaticSize = Enum.AutomaticSize.X
	keyHolder.LayoutOrder = 1
	local keyBase = frame(keyHolder, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 4), nil, RS.GoldBase, 0)
	corner(keyBase, UDim.new(0, 9))
	local badge = frame(keyHolder, UDim2.fromOffset(0, 30), UDim2.new(), nil, WHITE, 0)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.ZIndex = 2
	corner(badge, UDim.new(0, 9))
	gradient(badge, RS.GoldTop, RS.GoldBottom)
	padding(badge, 10, 10)
	local minBadge = Instance.new("UISizeConstraint")
	minBadge.MinSize = Vector2.new(32, 30)
	minBadge.Parent = badge
	local key = label(badge, "A", HEAVY, math.max(16, MIN_TEXT), RS.Navy)
	key.AutomaticSize = Enum.AutomaticSize.X
	key.Size = UDim2.fromScale(0, 1)
	key.ZIndex = 3
	TextFx.apply(key, "Label", { font = HEAVY, top = RS.Navy, bottom = RS.Navy, thickness = 0, shadow = false })
	-- in a clear holder so the TextFx shadow stays out of the face's row layout
	local textHolder = frame(face, UDim2.fromScale(0, 1), UDim2.new(), nil, nil, 1)
	textHolder.LayoutOrder = 2
	textHolder.AutomaticSize = Enum.AutomaticSize.X
	textHolder.ZIndex = 3
	local text = label(textHolder, "Skip replay", LOGO, textSize, WHITE)
	text.AutomaticSize = Enum.AutomaticSize.X
	text.Size = UDim2.fromScale(0, 1)
	text.ZIndex = 2
	-- the home menu's keycap face: FredokaOne (Title's font) at label size
	TextFx.apply(text, "Label", { font = LOGO, stroke = RS.Navy, thickness = 2, strokeTransparency = 0 })

	local wait = frame(gui, UDim2.fromOffset(0, 36), UDim2.new(0.5, 0, 1, -30), Vector2.new(0.5, 1), NAVY, H.NavyTransparency)
	wait.Name = "ReplayWait"
	wait.AutomaticSize = Enum.AutomaticSize.X
	wait.Visible = false
	corner(wait)
	padding(wait, 18, 18)
	local wt = label(wait, "Waiting for the other players", MEDIUM, textSize, WHITE)
	wt.AutomaticSize = Enum.AutomaticSize.X
	wt.Size = UDim2.fromScale(0, 1)
	wt.ZIndex = 2
	TextFx.apply(wt, "Small")
	return { Skip = skip, Badge = keyHolder, Key = key, Text = text, Wait = wait }
end

-- what the pill skips ("replay" or "celebration"), and whether this player already voted
local skipNoun = "replay"
local skipVoted = false

-- the skip key for the device in use: A on a gamepad, SPACE on a keyboard, none (tap) on touch.
-- With more than one person watching, skipping is a majority vote (Match attributes SkipVotes and
-- SkipNeeded): the count shows once anyone has voted, and "Voted" once this player has.
local function refreshSkipKey(ui: ReplayUi)
	local last = UserInputService:GetLastInputType()
	local pad = string.sub(last.Name, 1, 7) == "Gamepad"
	local touch = last == Enum.UserInputType.Touch or (Input.Touch and not pad and not UserInputService.KeyboardEnabled)
	local votes = if match then match:GetAttribute("SkipVotes") else nil
	local need = if match then match:GetAttribute("SkipNeeded") else nil
	local y = if type(votes) == "number" then votes else 0
	local n = if type(need) == "number" then need else 1
	local tally = if n > 1 and (y > 0 or skipVoted) then string.format("  %d/%d", y, n) else ""
	if skipVoted then
		ui.Badge.Visible = false
		ui.Text.Text = "Voted to skip" .. tally
		return
	end
	if pad then
		ui.Key.Text = "A"
		ui.Badge.Visible = true
		ui.Text.Text = "Skip " .. skipNoun .. tally
	elseif touch then
		ui.Badge.Visible = false
		ui.Text.Text = "Tap to skip " .. skipNoun .. tally
	else
		ui.Key.Text = "SPACE"
		ui.Badge.Visible = true
		ui.Text.Text = "Skip " .. skipNoun .. tally
	end
end

----------------------------------------------------------------------------------------------------
-- Scoreboard / results
----------------------------------------------------------------------------------------------------

-- One row of the board. Rows are built once and their text updated in place (the board refreshes
-- twice a second while open), so cells skip the shadow copy.
type BoardRow = { Frame: Frame, Gradient: UIGradient, Stroke: UIStroke, Cells: { TextLabel }, Team: string }

type Board = { Root: Frame, Title: TextLabel, Sub: TextLabel, Rows: Frame, Headers: { [string]: BoardRow }, Pool: { BoardRow } }

local COLUMNS = { { "Points", "PTS" }, { "Goals", "G" }, { "Assists", "A" }, { "Saves", "SV" }, { "Shots", "SH" } }
local ROW_H = math.max(30, math.max(ts("BoardName"), ts("BoardCell")) + 12)

local function boardRow(parent: Frame, header: boolean): BoardRow
	local row = frame(parent, UDim2.new(1, 0, 0, ROW_H), UDim2.new(), nil, WHITE, if header then 0 else 0.6)
	corner(row, UDim.new(0, 8))
	local g = gradient(row, WHITE, WHITE)
	local st = stroke(row, H.Dunck, 2)
	st.Enabled = false
	local cells: { TextLabel } = {}
	local nameCell = label(row, "", BOLD, ts("BoardName"), WHITE)
	nameCell.Size = UDim2.new(0.45, -16, 1, 0)
	nameCell.Position = UDim2.fromOffset(12, 0)
	nameCell.TextXAlignment = Enum.TextXAlignment.Left
	nameCell.TextTruncate = Enum.TextTruncate.AtEnd
	TextFx.apply(nameCell, "Label", { shadow = false })
	cells[1] = nameCell
	for i = 1, #COLUMNS do
		local c = label(row, "", BOLD, ts("BoardCell"), WHITE)
		c.Size = UDim2.new(0.11, 0, 1, 0)
		c.Position = UDim2.new(0.45 + (i - 1) * 0.11, 0, 0, 0)
		TextFx.apply(c, if header then "Label" else "Display", { shadow = false, thickness = if header then nil else 1.5 })
		cells[i + 1] = c
	end
	return { Frame = row, Gradient = g, Stroke = st, Cells = cells, Team = "" }
end

local function paintRow(r: BoardRow, team: string)
	if r.Team ~= team then
		r.Team = team
		local colors = if team == "Red" then H.RedBox else H.BlueBox
		r.Gradient.Color = ColorSequence.new(colors[1], colors[2])
	end
end

local function setCell(l: TextLabel, text: string)
	if l.Text ~= text then
		l.Text = text
	end
end

local function buildBoard(): Board
	local root = frame(gui, UDim2.fromOffset(620, 430), UDim2.fromScale(0.5, 0.52), Vector2.new(0.5, 0.5), NAVY, 0.08)
	if Input.Touch then
		-- keep it left of the touch buttons
		root.AnchorPoint = Vector2.new(0, 0.5)
		root.Position = UDim2.new(0, 20, 0.52, 0)
	end
	root.Visible = false
	root.ZIndex = 10
	corner(root, UDim.new(0, 18))
	stroke(root, WHITE, 1.5, 0.8)
	local titleSize = ts("BoardTitle")
	local title = label(root, "SCOREBOARD", LOGO, titleSize, WHITE)
	title.Size = UDim2.new(1, -40, 0, 50)
	title.Position = UDim2.fromOffset(20, 8)
	title.ZIndex = 12
	fitText(title, titleSize, MIN_TEXT)
	TextFx.apply(title, "Title", { top = H.BoardTitleFill[1], bottom = H.BoardTitleFill[2], thickness = 3, shadowOffset = Vector2.new(0, 3) })
	local subSize = ts("BoardSub")
	local sub = label(root, "", BOLD, subSize, WHITE)
	sub.Size = UDim2.new(1, -40, 0, subSize + 6)
	sub.Position = UDim2.fromOffset(20, 60)
	sub.ZIndex = 12
	fitText(sub, subSize + 1, MIN_TEXT)
	TextFx.apply(sub, "Small", { top = H.FeedKindFill[1], bottom = H.FeedKindFill[2] })
	local top = 60 + subSize + 12
	local rows = frame(root, UDim2.new(1, -40, 1, -(top + 10)), UDim2.fromOffset(20, top), nil, nil, 1)
	rows.ZIndex = 11
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = rows
	-- team header rows, built once
	local headers: { [string]: BoardRow } = {}
	for _, team in { "Blue", "Red" } do
		local r = boardRow(rows, true)
		paintRow(r, team)
		local info = Config.Teams[team]
		r.Cells[1].Text = if info then info.Name else team
		for i, col in COLUMNS do
			r.Cells[i + 1].Text = col[2]
		end
		headers[team] = r
	end
	return { Root = root, Title = title, Sub = sub, Rows = rows, Headers = headers, Pool = {} }
end

local function fillBoard(board: Board)
	local arena = Workspace:FindFirstChild("Arena")
	local ducksFolder = arena and arena:FindFirstChild("Ducks")
	local order = 0
	local used = 0
	for _, team in { "Blue", "Red" } do
		order += 1
		board.Headers[team].Frame.LayoutOrder = order
		local list = {}
		if ducksFolder then
			for _, d in ducksFolder:GetChildren() do
				if d:IsA("Model") and d:GetAttribute("Team") == team then
					table.insert(list, d)
				end
			end
		end
		table.sort(list, function(a, b)
			return num(a:GetAttribute("Points")) > num(b:GetAttribute("Points"))
		end)
		for _, d in list do
			order += 1
			used += 1
			local r = board.Pool[used]
			if not r then
				r = boardRow(board.Rows, false)
				board.Pool[used] = r
			end
			r.Frame.Visible = true
			r.Frame.LayoutOrder = order
			paintRow(r, team)
			local name = d:GetAttribute("DisplayName")
			setCell(r.Cells[1], (if type(name) == "string" then name else d.Name) .. (if d:GetAttribute("IsBot") then "  (bot)" else ""))
			for i, col in COLUMNS do
				setCell(r.Cells[i + 1], tostring(num(d:GetAttribute(col[1]))))
			end
			r.Stroke.Enabled = d:GetAttribute("OwnerUserId") == player.UserId
		end
	end
	for i = used + 1, #board.Pool do
		board.Pool[i].Frame.Visible = false
	end
end

----------------------------------------------------------------------------------------------------

function Hud.start()
	match = ReplicatedStorage:WaitForChild("Match") :: Configuration
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	-- full screen up to the device's notch / rounded corners (the top bar is ours too; the logo
	-- steps around Roblox's buttons)
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5 -- the touch buttons are in here, above other screen guis
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui

	buildLogo()
	local pill = buildScorePill()
	local dial = buildDial()
	local jump = if Input.Touch then buildJump() else nil
	local dive = if Input.Touch then buildDive() else nil
	local camToggle = if Input.Touch then buildCamToggle() else nil
	buildFeed()
	local banner = buildBanner()
	local replayUi = buildReplayUi()
	local board = buildBoard()
	-- kickoff 3-2-1 / GO! (clip 2): white bubbly numerals in a thick navy outline
	local countdown = label(gui, "", LOGO, ts("Countdown"), WHITE)
	countdown.AnchorPoint = Vector2.new(0.5, 0.5)
	countdown.Size = UDim2.fromOffset(420, 170)
	countdown.Position = UDim2.fromScale(0.5, 0.4)
	countdown.ZIndex = 3
	fitText(countdown, ts("Countdown"))
	local countdownFx = TextFx.apply(countdown, "Title", {
		top = H.CountdownFill[1],
		bottom = H.CountdownFill[2],
		stroke = H.CountdownStroke,
		thickness = 7,
		shadowOffset = Vector2.new(0, 8),
	})
	gui.Parent = player:WaitForChild("PlayerGui")

	local function rescale()
		local v = gui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		local scale = math.clamp(math.min(v.X / 1280, v.Y / 720), H.ScaleMin, H.ScaleMax)
		uiScale.Scale = scale
		placeLogo(scale)
		hudScale = scale
		for _, a in tapAreas do
			sizeTapArea(a)
		end
	end
	rescale()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(rescale)

	-- full-screen white flash at the goal cut (spec 2.8); its own unscaled gui above everything
	local flashGui = Instance.new("ScreenGui")
	flashGui.Name = "HudFlash"
	flashGui.ResetOnSpawn = false
	flashGui.IgnoreGuiInset = true
	flashGui.DisplayOrder = 20
	local flash = frame(flashGui, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, 1)
	flash.Active = false
	flashGui.Parent = gui.Parent

	-- touch: tapping the score pill (or its chip) opens the scoreboard too
	if Input.Touch then
		tapArea(pill.Root, S.Size.X, S.Size.Y, function()
			Input.Scoreboard = not Input.Scoreboard
		end)
	end

	-- the chip names the mode, from the Match Kind / Difficulty / TeamSize attributes; co-op is a
	-- Bots match with more than one person on Blue
	local modeLabel = H.ChipText
	local function refreshMode()
		local kind = match:GetAttribute("Kind")
		local diff = match:GetAttribute("Difficulty")
		local d = string.upper(if type(diff) == "string" then diff else "")
		local MC = H.ModeChips
		if kind == "Bots" then
			local people = 0
			local arena = Workspace:FindFirstChild("Arena")
			local ducksFolder = arena and arena:FindFirstChild("Ducks")
			if ducksFolder then
				for _, m in ducksFolder:GetChildren() do
					if m:GetAttribute("IsBot") == false and m:GetAttribute("Team") == "Blue" then
						people += 1
					end
				end
			end
			modeLabel = string.format(if people > 1 then MC.Coop else MC.Bots, d)
		elseif kind == "Online" then
			local n = num(match:GetAttribute("TeamSize"))
			if n <= 0 then
				n = Config.Match.TeamSize
			end
			modeLabel = string.format(MC.Online, n, n)
		elseif kind == "Tutorial" then
			modeLabel = MC.Tutorial
		else
			modeLabel = H.ChipText
		end
	end

	-- your team's side of the pill gets a "YOU" tag (while you have a duck)
	local myTeam: string? = nil
	-- my goals / assists so far (to tell my goal from a same-named duck's), reset per duck
	local statDuck: Model? = nil
	local myGoals, myAssists = 0, 0
	local function refreshYou()
		local duck = DuckControl.Duck
		if duck ~= statDuck then
			statDuck = duck
			myGoals = if duck then num(duck:GetAttribute("Goals")) else 0
			myAssists = if duck then num(duck:GetAttribute("Assists")) else 0
		end
		local t = duck and duck:GetAttribute("Team")
		myTeam = if t == "Blue" or t == "Red" then t else nil
		pill.YouBlue.Visible = myTeam == "Blue"
		pill.YouRed.Visible = myTeam == "Red"
	end

	-- score, clock, tag
	-- a score that goes up pops its box (a reset to 0 or joining mid-match doesn't)
	local lastBlue = num(match:GetAttribute("ScoreBlue"))
	local lastRed = num(match:GetAttribute("ScoreRed"))
	local lastPulse = -1 -- the clock second last pulsed in the final WarnSeconds
	local shimmering = false
	local wasOvertime: string? = nil -- which chip look is showing: "Mode", "Overtime" or "Buzzer"
	local function refreshScore()
		local b = num(match:GetAttribute("ScoreBlue"))
		local r = num(match:GetAttribute("ScoreRed"))
		pill.Blue.Text = tostring(b)
		pill.Red.Text = tostring(r)
		if b > lastBlue then
			popTeam(pill.BlueFx)
		end
		if r > lastRed then
			popTeam(pill.RedFx)
		end
		lastBlue, lastRed = b, r
		local secs = num(match:GetAttribute("Clock"))
		local ot = match:GetAttribute("Overtime") == true
		local buzzer = match:GetAttribute("Buzzer") == true
		local state = match:GetAttribute("State")
		pill.Clock.Text = string.format("%s%d:%02d", if ot then "+" else "", secs // 60, secs % 60)
		-- BUZZER! (play runs on past 0:00 while the ball is in the air) beats OVERTIME beats the mode
		pill.Tag.Text = if buzzer then H.BuzzerChip.Text elseif ot then "OVERTIME" else modeLabel
		local chipKey = if buzzer then "Buzzer" elseif ot then "Overtime" else "Mode"
		if chipKey ~= wasOvertime then
			wasOvertime = chipKey
			local c = if buzzer then H.BuzzerChip.Fill elseif ot then H.Score.ChipOvertime else H.Score.ChipColors
			pill.ChipGradient.Color = ColorSequence.new(c[1], c[2])
			if buzzer then
				TextFx.pop(pill.Tag, 1.25)
			end
		end
		-- last seconds of regulation: one red flash and bump per second, fading back to white; during
		-- the buzzer the 0:00 keeps flashing
		local warn = not ot and state == "Playing" and secs > 0 and secs <= H.Score.WarnSeconds
		if buzzer and state == "Playing" then
			warn = true
			secs = -10 - (os.clock() // H.BuzzerChip.PulseSeconds) -- a new "second" each pulse
		end
		if warn then
			if secs ~= lastPulse then
				lastPulse = secs
				pill.Clock.TextColor3 = H.Score.ClockWarn
				pill.ClockScale.Scale = H.Score.WarnScale
				pill.ClockFade:Play()
				pill.ClockBump:Play()
			end
		else
			-- settled: -2 in regulation (white), -3 in overtime (gold), so leaving overtime resets it
			local settled = if ot then -3 else -2
			if lastPulse ~= settled then
				lastPulse = settled
				pill.ClockFade:Cancel()
				pill.ClockBump:Cancel()
				pill.ClockScale.Scale = 1
				pill.Clock.TextColor3 = if ot then H.Score.ClockOvertime else WHITE
			end
		end
		-- kickoff countdown: a soft glint drifts across the sheen
		local shimmer = state == "Countdown"
		if shimmer ~= shimmering then
			shimmering = shimmer
			if shimmer then
				pill.ShimmerGradient.Offset = CLEAR_LEFT
				pill.Shimmer:Play()
			else
				pill.Shimmer:Cancel()
				pill.ShimmerGradient.Offset = CLEAR_LEFT
			end
		end
	end
	for _, attr in { "ScoreBlue", "ScoreRed", "Clock", "Overtime", "State", "Buzzer" } do
		match:GetAttributeChangedSignal(attr):Connect(refreshScore)
	end
	-- the buzzer's 0:00 flashes on its own beat (the clock attribute doesn't change)
	task.spawn(function()
		while gui.Parent do
			if match:GetAttribute("Buzzer") == true then
				refreshScore()
				task.wait(H.BuzzerChip.PulseSeconds)
			else
				match:GetAttributeChangedSignal("Buzzer"):Wait()
			end
		end
	end)
	-- Golden Ball match: a gold chip beside the score pill (Match attribute Golden)
	local golden = frame(gui, UDim2.fromOffset(0, math.max(26, ts("Tag") + 10)), UDim2.new(0.5, S.Size.X / 2 + 10, 0, S.Top + (S.Size.Y - math.max(26, ts("Tag") + 10)) / 2), nil, WHITE, 0)
	golden.Name = "GoldenChip"
	golden.AutomaticSize = Enum.AutomaticSize.X
	corner(golden)
	padding(golden, 12, 12)
	stroke(golden, WHITE, 2, 0.2)
	gradient(golden, H.GoldenChip.Fill[1], H.GoldenChip.Fill[2])
	local goldenText = label(golden, H.GoldenChip.Text, BOLD, ts("Tag"), H.GoldenChip.TextColor)
	goldenText.AutomaticSize = Enum.AutomaticSize.X
	goldenText.Size = UDim2.fromScale(0, 1)
	goldenText.ZIndex = 2
	local function refreshGolden()
		local on = match:GetAttribute("Golden") == true
		if on and not golden.Visible then
			TextFx.pop(goldenText, 1.3)
		end
		golden.Visible = on
	end
	golden.Visible = false
	match:GetAttributeChangedSignal("Golden"):Connect(refreshGolden)
	refreshGolden()
	for _, attr in { "Kind", "Difficulty", "TeamSize" } do
		match:GetAttributeChangedSignal(attr):Connect(function()
			refreshMode()
			refreshScore()
		end)
	end
	task.spawn(function()
		local ducksFolder = Workspace:WaitForChild("Arena"):WaitForChild("Ducks")
		local function changed()
			-- (deferred: a new duck's attributes arrive with it, but give them the frame)
			task.defer(function()
				refreshMode()
				refreshScore()
				refreshYou()
			end)
		end
		ducksFolder.ChildAdded:Connect(changed)
		ducksFolder.ChildRemoved:Connect(changed)
		changed()
	end)
	refreshMode()
	refreshYou()
	match:GetAttributeChangedSignal("Overtime"):Connect(function()
		if match:GetAttribute("Overtime") == true then
			showBanner(banner, "OVERTIME!", "NEXT GOAL WINS", H.OrangePill, "", 2.5)
		end
	end)
	refreshScore()

	-- countdown and GO!
	-- each number punches in; GO! turns gold and gets a shine
	local function setCountdown(text: string)
		if text == countdown.Text then
			return
		end
		countdown.Text = text
		if text == "" then
			return
		end
		if text == "GO!" then
			countdownFx:setColors(H.GoFill[1], H.GoFill[2])
			TextFx.pop(countdown, 1.3)
			TextFx.shine(countdown, 0.5)
		else
			countdownFx:setColors(H.CountdownFill[1], H.CountdownFill[2])
			TextFx.pop(countdown)
		end
	end
	-- "YOU" over your duck for a few seconds at each kickoff
	local youMarker: BillboardGui? = nil
	local youToken = 0
	local function clearYouMarker()
		youToken += 1
		local m = youMarker
		youMarker = nil
		if m then
			m:Destroy()
		end
	end
	local function showYouMarker()
		clearYouMarker()
		local token = youToken
		task.spawn(function()
			-- the duck may spawn with the kickoff: give it a moment
			local root = DuckControl.Root
			local waited = 0
			while not root and waited < 2 do
				waited += task.wait(0.1)
				root = DuckControl.Root
			end
			if token ~= youToken or not root then
				return
			end
			refreshYou()
			local Y = H.YouMarker
			local bb = Instance.new("BillboardGui")
			bb.Name = "YouMarker"
			bb.Adornee = root
			bb.Size = UDim2.fromOffset(120, 70)
			bb.StudsOffset = Vector3.new(0, Y.Offset, 0)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.ResetOnSpawn = false
			local l = label(bb, Y.Text .. "\n▼", LOGO, Y.TextSize, Y.Color)
			l.Size = UDim2.fromScale(1, 1)
			l.TextColor3 = Y.Color
			local st = Instance.new("UIStroke")
			st.Color = Y.Stroke
			st.Thickness = 3
			st.Parent = l
			bb.Parent = player:FindFirstChildOfClass("PlayerGui")
			youMarker = bb
			-- a gentle bob
			TweenService:Create(bb, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
				StudsOffset = Vector3.new(0, Y.Offset + 1.2, 0),
			}):Play()
			task.delay(Y.Seconds, function()
				if token == youToken then
					clearYouMarker()
				end
			end)
		end)
	end

	local lastState = match:GetAttribute("State")
	local function refreshCountdown()
		local n = num(match:GetAttribute("Countdown"))
		if n > 0 then
			setCountdown(tostring(n))
		end
	end
	match:GetAttributeChangedSignal("Countdown"):Connect(refreshCountdown)
	match:GetAttributeChangedSignal("State"):Connect(function()
		local s = match:GetAttribute("State")
		if s == "Countdown" and lastState ~= "Countdown" then
			showYouMarker()
		elseif s ~= "Countdown" and s ~= "Playing" then
			clearYouMarker()
		end
		if s == "Playing" and lastState == "Countdown" then
			setCountdown("GO!")
			task.delay(0.8, function()
				if countdown.Text == "GO!" then
					setCountdown("")
				end
			end)
		elseif s ~= "Countdown" then
			setCountdown("")
		end
		lastState = s
	end)
	refreshCountdown()

	-- events
	Net.get(Net.ToClient.Feed).OnClientEvent:Connect(function(name: string, team: string, kind: string, detail: string, points: number)
		pushFeed(name, team, kind, detail, points)
	end)
	local flashToken = 0
	-- a celebration cutscene follows this goal (the server announces it just before Goal): the banner
	-- is short and the cutscene's wipe covers the cut
	local cutDelay: number? = nil
	Net.get(Net.ToClient.Cutscene).OnClientEvent:Connect(function(...: any)
		local delay = select(7, ...)
		cutDelay = if type(delay) == "number" then math.clamp(delay, 0, 5) else Config.Match.GoalBanner
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(team: string, scorer: string, assist: string, speed: number)
		local cut = cutDelay or Config.Match.GoalCelebration
		local cutscene = cutDelay ~= nil
		cutDelay = nil
		local info = Config.Teams[team]
		-- the shot feed already names the scorer and assist, so the sub line is only for your own
		-- moment (or an own goal, which the feed doesn't list)
		-- "you" is the duck whose OwnerUserId is ours, not whoever shares our display name; when
		-- another duck has the same name, our own Goals / Assists count going up decides
		refreshYou()
		local duck = DuckControl.Duck
		local goals = if duck then num(duck:GetAttribute("Goals")) else 0
		local assists = if duck then num(duck:GetAttribute("Assists")) else 0
		local scoredUp, assistedUp = goals > myGoals, assists > myAssists
		myGoals, myAssists = goals, assists
		local function isMe(name: string, countedUp: boolean): boolean
			if name == "" or not duck then
				return false
			end
			local mine, others = false, 0
			local folder = duck.Parent
			for _, d in (if folder then folder:GetChildren() else { duck }) :: { Instance } do
				local dn = d:GetAttribute("DisplayName")
				if (if type(dn) == "string" then dn else d.Name) == name then
					if d:GetAttribute("OwnerUserId") == player.UserId then
						mine = true
					else
						others += 1
					end
				end
			end
			return mine and (others == 0 or countedUp)
		end
		local sub = ""
		if isMe(scorer, scoredUp) then
			sub = string.format(H.YourGoalSub, speed)
		elseif isMe(assist, assistedUp) then
			sub = H.YourAssistSub
		elseif scorer == "Own goal" then
			sub = "OWN GOAL!"
		end
		local pillText = (if info then info.Name else team) .. " SCORES"
		if myTeam then
			pillText = if myTeam == team then H.YourTeamScored else H.TheyScored
		end
		-- the goal line holds until the white flash (or the replay's wipe) covers the cut
		local lead = math.max(0, cut - H.FlashLead)
		local pillColors = if team == "Red" then H.RedPill else H.BluePill
		local overtime = match:GetAttribute("Overtime") == true
		local line = if overtime then H.GoalLineOvertime else nextGoalLine()
		showBanner(banner, line, pillText, pillColors, sub, lead + 1)
		dressGoalBanner(banner, pillColors[2], pillColors[1])
		flashToken += 1
		local token = flashToken
		-- with the replay's chevron wipe on, the wipe covers the cut (ReplayOverlay): no white flash,
		-- the banner just goes under the wipe
		local R = Config.Replay
		if R.Wipe.Enabled and (cutscene or (R.Enabled and Config.Match.ReplayTime > 0)) then
			task.delay(cut, function()
				if token == flashToken then
					hideBanner(banner)
				end
			end)
			return
		end
		task.delay(lead, function()
			if token ~= flashToken then
				return
			end
			-- 0.15 s up to white, hold 0.25 s, 0.4 s back out
			local up = TweenService:Create(flash, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0 })
			up:Play()
			up.Completed:Wait()
			if token ~= flashToken then
				return
			end
			hideBanner(banner)
			TweenService:Create(flash, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.25), { BackgroundTransparency = 1 })
				:Play()
		end)
	end)
	local resultTitle = ""
	local resultSub = ""
	Net.get(Net.ToClient.MatchEnd).OnClientEvent:Connect(function(winner: string, mvp: string)
		if winner == "Draw" then
			resultTitle = "DRAW!"
		else
			local info = Config.Teams[winner]
			resultTitle = (if info then info.Name else winner) .. " WINS!"
		end
		resultSub = if mvp ~= "" then "MVP: " .. mvp else ""
	end)

	-- goal replay: everything but the logo makes way for the REPLAY chip and the skip pill
	local replayOn = false
	local clipOn = false -- Play of the Game on the results screen: the whole match HUD steps aside
	local skipCallback: (() -> ())? = nil
	local waitToken = 0
	local function setClutter(visible: boolean)
		pill.Root.Visible = visible
		pill.Chip.Visible = visible
		golden.Visible = visible and match:GetAttribute("Golden") == true
		feedList.Visible = visible
		feedHint.Visible = visible
		-- the dial and JUMP disc follow replayOn in the per-frame update
	end
	skipTap = function()
		local fn = skipCallback
		if replayOn and fn then
			fn()
		end
	end
	replayUi.Skip.Activated:Connect(skipTap)
	UserInputService.LastInputTypeChanged:Connect(function()
		if replayOn then
			refreshSkipKey(replayUi)
		end
	end)
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		if st ~= "Replay" then
			waitToken += 1
			replayUi.Wait.Visible = false
		end
		-- the Results screen covers the match: the feed and its hint step aside
		if not replayOn and not clipOn then
			feedList.Visible = st ~= "Results"
			feedHint.Visible = st ~= "Results"
		end
	end)
	for _, attr in { "SkipVotes", "SkipNeeded" } do
		match:GetAttributeChangedSignal(attr):Connect(function()
			if replayOn then
				refreshSkipKey(replayUi)
			end
		end)
	end
	function Hud.setSkipVoted(voted: boolean)
		skipVoted = voted
		if replayOn then
			refreshSkipKey(replayUi)
		end
	end
	function Hud.showSkip(noun: string, onSkip: () -> ())
		skipNoun = noun
		skipVoted = false
		replayOn = true
		skipCallback = onSkip
		waitToken += 1
		hideBanner(banner)
		setClutter(false)
		refreshSkipKey(replayUi)
		replayUi.Skip.Visible = true
		replayUi.Wait.Visible = false
	end
	function Hud.showReplay(onSkip: () -> ())
		Hud.showSkip("replay", onSkip)
	end
	-- Play of the Game (Replay clip mode): no REPLAY skip pill (the results screen has its own SKIP),
	-- no score pill, feed, boost dial or touch buttons
	function Hud.setClip(on: boolean)
		clipOn = on
		if on then
			hideBanner(banner)
			setClutter(false)
		elseif not replayOn then
			setClutter(true)
			local st = match:GetAttribute("State")
			feedList.Visible = st ~= "Results"
			feedHint.Visible = st ~= "Results"
		end
	end
	-- waiting: this player is done but the others are still watching (shown after a short delay, so
	-- a solo player who skips never sees it flash up)
	function Hud.hideReplay(waiting: boolean)
		replayOn = false
		skipCallback = nil
		setClutter(true)
		replayUi.Skip.Visible = false
		replayUi.Wait.Visible = false
		waitToken += 1
		local token = waitToken
		if waiting then
			task.delay(0.6, function()
				if token == waitToken and match:GetAttribute("State") == "Replay" then
					replayUi.Wait.Visible = true
				end
			end)
		end
	end

	-- per-frame: boost dial, board visibility
	local boardTimer = 0
	local shown = 0
	local lastNumber = -1
	local lastPaint: Color3? = nil
	local lastDuck: Model? = nil
	RunService.RenderStepped:Connect(function(dt: number)
		local duck = DuckControl.Duck
		dial.Root.Visible = duck ~= nil and not replayOn and not clipOn
		if duck ~= lastDuck then
			lastDuck = duck
			refreshYou()
		end
		local buttons = duck ~= nil and not replayOn and not clipOn
		if jump and dive and camToggle then
			jump.Visible = buttons
			dive.Visible = buttons
			camToggle.Visible = buttons
		end
		if duck then
			local boost = math.clamp(num(duck:GetAttribute("Boost")), 0, 100)
			-- the server sends Boost in steps of 5: glide between them (ring and number) so it never looks steppy
			shown += (boost - shown) * math.min(1, dt * H.BoostSmoothing)
			if math.abs(boost - shown) < 0.05 then
				shown = boost
			end
			local rounded = if boost >= 100 then 100 else math.floor(shown + 0.5)
			if rounded ~= lastNumber then
				lastNumber = rounded
				dial.Number.Text = tostring(rounded)
				if (rounded >= 100) ~= dial.Full then
					setDialFull(dial, rounded >= 100)
				end
			end
			setArc(dial.Arc, shown / 100)
			local boosting = DuckControl.State.Boosting
			local paint = if boosting then H.BoostActive elseif dial.Full then H.BoostFullRing else H.BoostCharge
			if paint ~= lastPaint then
				lastPaint = paint
				dial.Arc.Paint(paint)
			end
			-- at 0 only the disc shows
			dial.Track.Visible = shown > 0.5
		end

		-- the Results screen (Results.luau) replaced the board's results title flow: the board shows on
		-- demand only (Tab / Select / tap), titled with the result while the match is over
		local results = match:GetAttribute("State") == "Results"
		local show = Input.Scoreboard
		board.Root.Visible = show
		if show then
			boardTimer -= dt
			if boardTimer <= 0 then
				boardTimer = 0.5
				board.Title.Text = if results and resultTitle ~= "" then resultTitle else "SCOREBOARD"
				board.Sub.Text = if results then resultSub else ""
				fillBoard(board)
			end
		else
			boardTimer = 0
		end
	end)
end

return Hud
