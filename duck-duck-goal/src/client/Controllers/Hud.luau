--!strict
-- HUD: logo, score pill and clock, boost dial, shot feed, countdown, DUNCK banner, goal flash,
-- scoreboard and results. Reads match state from ReplicatedStorage.Match attributes and stats from
-- duck models. Layout is in 1280x720 pixels (graphics spec 12); a UIScale fits it to the screen.
-- Colours and the trailer's text sizes live in Config.Hud.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Input = require(script.Parent:WaitForChild("Input"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))

local H = Config.Hud
local player = Players.LocalPlayer
local NAVY = H.Navy
local WHITE = Color3.new(1, 1, 1)

local BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local MEDIUM = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
local DISPLAY = Font.fromName("Montserrat", Enum.FontWeight.Bold)
local LOGO = Font.fromEnum(Enum.Font.FredokaOne)

local Hud = {}

local gui: ScreenGui
local match: Configuration

-- text size: the trailer's size, but never under the project's minimum
local function ts(name: string): number
	return math.max(H.TextSizes[name] or 15, H.MinTextSize)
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

-- flat yellow display text with the trailer's mauve drop shadow (no outline); returns the front
-- label and its shadow so both can be changed together
type Display = { Front: TextLabel, Shadow: TextLabel }

local function fitText(l: TextLabel, size: number)
	-- shrink long words (OVERTIME!) to fit, never grow past the set size
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.floor(size)
	c.Parent = l
end

local function displayText(parent: Instance, text: string, size: number, height: number, y: number): Display
	local shadow = label(parent, text, DISPLAY, size, H.DunckShadow)
	fitText(shadow, size)
	shadow.TextTransparency = 0.3
	shadow.Size = UDim2.new(1, 0, 0, height)
	shadow.Position = UDim2.fromOffset(-2, y + 6)
	shadow.ZIndex = 1
	local front = label(parent, text, DISPLAY, size, H.Dunck)
	fitText(front, size)
	front.Size = UDim2.new(1, 0, 0, height)
	front.Position = UDim2.fromOffset(0, y)
	front.ZIndex = 2
	return { Front = front, Shadow = shadow }
end

local function setDisplay(d: Display, text: string)
	d.Front.Text = text
	d.Shadow.Text = text
end

----------------------------------------------------------------------------------------------------
-- Pieces
----------------------------------------------------------------------------------------------------

local function buildLogo()
	-- placeholder until Syed's logo PNG arrives; sits below the Roblox menu buttons
	local holder = frame(gui, UDim2.fromOffset(230, 96), UDim2.fromOffset(18, 60), nil, nil, 1)
	local top = label(holder, "Duck Duck", LOGO, 30, Color3.fromRGB(255, 196, 60))
	top.Size = UDim2.new(1, 0, 0, 32)
	top.TextXAlignment = Enum.TextXAlignment.Left
	top.Position = UDim2.fromOffset(18, 0)
	top.Rotation = -4
	stroke(top, Color3.fromRGB(70, 30, 60), 3)
	local goal = label(holder, "GOAL!", LOGO, 64, WHITE)
	goal.Size = UDim2.new(1, 0, 0, 62)
	goal.Position = UDim2.fromOffset(0, 28)
	goal.TextXAlignment = Enum.TextXAlignment.Left
	goal.Rotation = -4
	stroke(goal, Color3.fromRGB(40, 30, 70), 4)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(150, 255, 120), Color3.fromRGB(40, 210, 190))
	grad.Rotation = 90
	grad.Parent = goal
end

type ScorePill = { Blue: TextLabel, Red: TextLabel, Clock: TextLabel, Tag: TextLabel }

local function buildScorePill(): ScorePill
	-- trailer: 262x48 at y 16, centred; 35 px score boxes inset 9; labels centred 67 px in
	local pill = frame(gui, UDim2.fromOffset(262, 48), UDim2.new(0.5, 0, 0, 16), Vector2.new(0.5, 0), NAVY, H.NavyTransparency)
	corner(pill)
	stroke(pill, WHITE, 1, 0.85)
	local function box(x: number, colors: { Color3 }): TextLabel
		local b = frame(pill, UDim2.fromOffset(35, 35), UDim2.new(x, if x == 0 then 9 else -9, 0.5, 0), Vector2.new(x, 0.5), WHITE)
		corner(b, UDim.new(0, 8))
		gradient(b, colors[1], colors[2])
		local l = label(b, "0", BOLD, ts("ScoreNumber"), WHITE)
		l.Size = UDim2.fromScale(1, 1)
		return l
	end
	local blue = box(0, H.BlueBox)
	local red = box(1, H.RedBox)
	local bl = label(pill, "BLUE", BOLD, ts("TeamLabel"), WHITE)
	bl.Size = UDim2.new(0, 60, 1, 0)
	bl.AnchorPoint = Vector2.new(0.5, 0)
	bl.Position = UDim2.fromOffset(67, 0)
	local rl = label(pill, "RED", BOLD, ts("TeamLabel"), WHITE)
	rl.Size = UDim2.new(0, 60, 1, 0)
	rl.AnchorPoint = Vector2.new(0.5, 0)
	rl.Position = UDim2.new(1, -67, 0, 0)
	local clock = label(pill, "3:00", BOLD, ts("Clock"), WHITE)
	clock.Size = UDim2.new(0, 90, 1, 0)
	clock.AnchorPoint = Vector2.new(0.5, 0)
	clock.Position = UDim2.fromScale(0.5, 0)

	-- "LOCAL MATCH"-style chip: trailer 91x17 at y 71; grows to fit the minimum text size
	local textSize = ts("Tag")
	local chip = frame(gui, UDim2.fromOffset(0, math.max(17, textSize + 7)), UDim2.new(0.5, 0, 0, 71), Vector2.new(0.5, 0), H.Chip, 0.08)
	chip.AutomaticSize = Enum.AutomaticSize.X
	corner(chip)
	padding(chip, 12, 12)
	local minSize = Instance.new("UISizeConstraint")
	minSize.MinSize = Vector2.new(91, 0)
	minSize.Parent = chip
	local tag = label(chip, "3V3 MATCH", BOLD, textSize, WHITE)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromScale(0, 1)
	return { Blue = blue, Red = red, Clock = clock, Tag = tag }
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

type Dial = { Root: Frame, Track: GuiObject, Arc: Arc, Number: TextLabel, Word: TextLabel }

local function buildDial(): Dial
	-- trailer: 102 across, centre (1191, 636); disc 84; ring 8 thick
	local size = 102
	local root = frame(gui, UDim2.fromOffset(size, size), UDim2.new(1, -89, 1, -84), Vector2.new(0.5, 0.5), nil, 1)
	if Input.Touch then
		-- keep the bottom-right clear for the touch buttons: dial goes top-right
		root.AnchorPoint = Vector2.new(1, 0)
		root.Position = UDim2.new(1, -20, 0, 20)
	end
	local track = frame(root, UDim2.fromScale(1, 1), UDim2.new(), nil, nil, 1)
	ringShape(track, WHITE, 0.85)
	local arc = buildArc(root, H.BoostCharge)

	-- disc: radial gradient faked with soft concentric layers, lighter in the middle
	local disc = frame(root, UDim2.fromOffset(84, 84), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), H.BoostDisc[2])
	corner(disc)
	for _, s in { 0.86, 0.68, 0.48 } do
		local layer = frame(disc, UDim2.fromScale(s, s), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), H.BoostDisc[1], 0.62)
		corner(layer)
	end
	local n = label(disc, "0", BOLD, ts("BoostNumber"), WHITE)
	n.AnchorPoint = Vector2.new(0.5, 0.5)
	n.Size = UDim2.new(1, 0, 0, ts("BoostNumber") + 4)
	n.Position = UDim2.fromScale(0.5, 0.44)
	n.ZIndex = 2
	local word = label(disc, "BOOST", BOLD, ts("BoostWord"), Color3.fromRGB(225, 232, 255))
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Size = UDim2.new(1, 0, 0, ts("BoostWord") + 2)
	word.Position = UDim2.fromScale(0.5, 0.7)
	word.ZIndex = 2
	return { Root = root, Track = track, Arc = arc, Number = n, Word = word }
end

local feedList: Frame
local FEED_ROW = math.max(18, ts("Feed") + 8)

local function buildFeed()
	-- trailer: rows left-aligned at x 65 above the scoreboard hint (x 65-184, y 654-682)
	feedList = frame(gui, UDim2.fromOffset(520, 5 * (FEED_ROW + 4)), UDim2.new(0, 65, 1, -78), Vector2.new(0, 1), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = feedList

	local keyW = math.max(35, ts("HintKey") * 2.4 + 4)
	local textW = math.ceil(ts("Hint") * 4.9)
	local hint = frame(gui, UDim2.fromOffset(4 + keyW + 9 + textW + 10, 28), UDim2.new(0, 65, 1, -38), Vector2.new(0, 1), NAVY, H.NavyTransparency)
	corner(hint, UDim.new(0, 10))
	local key = frame(hint, UDim2.fromOffset(keyW, 21), UDim2.new(0, 4, 0.5, 0), Vector2.new(0, 0.5), NAVY, 1)
	corner(key, UDim.new(0, 5))
	stroke(key, WHITE, 1, 0.3)
	local k = label(key, if Input.Touch then "TAP" else "TAB", BOLD, ts("HintKey"), WHITE)
	k.Size = UDim2.fromScale(1, 1)
	local t = label(hint, "Scoreboard", MEDIUM, ts("Hint"), WHITE)
	t.Size = UDim2.new(0, textW + 6, 1, 0)
	t.Position = UDim2.fromOffset(4 + keyW + 9, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	if Input.Touch then
		local button = Instance.new("TextButton")
		button.BackgroundTransparency = 1
		button.Text = ""
		button.Size = UDim2.fromScale(1, 1)
		button.Parent = hint
		button.Activated:Connect(function()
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
	local function text(t: string, font: Font, size: number, color: Color3, order: number)
		local l = label(row, t, font, size, color)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromOffset(0, FEED_ROW)
		l.LayoutOrder = order
	end
	text(name, BOLD, ts("Feed"), WHITE, 2)
	text(string.upper(kind), BOLD, ts("FeedSmall"), H.FeedKind, 3)
	if detail ~= "" then
		text(detail, MEDIUM, ts("FeedSmall"), H.FeedDetail, 4)
	end
	local badge = frame(row, UDim2.fromOffset(0, FEED_ROW - 6), UDim2.new(), nil, H.Badge)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.LayoutOrder = 5
	corner(badge)
	padding(badge, 7, 7)
	local bl = label(badge, "+" .. points, BOLD, ts("FeedSmall"), NAVY)
	bl.AutomaticSize = Enum.AutomaticSize.X
	bl.Size = UDim2.fromOffset(0, FEED_ROW - 6)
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

type Banner = { Root: Frame, Scale: UIScale, Big: Display, Pill: Frame, PillGradient: UIGradient, PillText: TextLabel, Sub: TextLabel }

local function buildBanner(): Banner
	-- trailer: DUNCK! text block centred at y ~275, "BLUE SCORES" pill 193x37 at y 365-403
	local root = frame(gui, UDim2.fromOffset(760, 260), UDim2.new(0.5, 0, 0, 330), Vector2.new(0.5, 0.5), nil, 1)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local big = displayText(root, "DUNCK!", ts("Dunck"), 150, 0)
	local pill = frame(root, UDim2.fromOffset(0, 37), UDim2.new(0.5, 0, 0, 165), Vector2.new(0.5, 0), WHITE)
	pill.AutomaticSize = Enum.AutomaticSize.X
	corner(pill, UDim.new(0, 18))
	padding(pill, 30, 30)
	local minSize = Instance.new("UISizeConstraint")
	minSize.MinSize = Vector2.new(193, 37)
	minSize.Parent = pill
	local pg = gradient(pill, H.BluePill[1], H.BluePill[2])
	local pt = label(pill, "BLUE SCORES", BOLD, ts("ScoresPill"), WHITE)
	pt.AutomaticSize = Enum.AutomaticSize.X
	pt.Size = UDim2.fromScale(0, 1)
	local sub = label(root, "", BOLD, ts("Sub"), WHITE)
	sub.Size = UDim2.new(1, 0, 0, 24)
	sub.Position = UDim2.fromOffset(0, 212)
	stroke(sub, NAVY, 1.5, 0.3)
	return { Root = root, Scale = scale, Big = big, Pill = pill, PillGradient = pg, PillText = pt, Sub = sub }
end

local bannerToken = 0
local function showBanner(b: Banner, big: string, pillText: string?, pillColors: { Color3 }?, sub: string, seconds: number)
	bannerToken += 1
	local token = bannerToken
	setDisplay(b.Big, big)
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
-- Scoreboard / results
----------------------------------------------------------------------------------------------------

type Board = { Root: Frame, Title: TextLabel, Sub: TextLabel, Rows: Frame }

local COLUMNS = { { "Points", "PTS" }, { "Goals", "G" }, { "Assists", "A" }, { "Saves", "SV" }, { "Shots", "SH" } }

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
	local title = label(root, "SCOREBOARD", DISPLAY, 36, H.Dunck)
	title.Size = UDim2.new(1, 0, 0, 52)
	title.Position = UDim2.fromOffset(0, 10)
	local sub = label(root, "", BOLD, 16, H.FeedKind)
	sub.Size = UDim2.new(1, 0, 0, 22)
	sub.Position = UDim2.fromOffset(0, 60)
	local rows = frame(root, UDim2.new(1, -40, 1, -100), UDim2.fromOffset(20, 90), nil, nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = rows
	return { Root = root, Title = title, Sub = sub, Rows = rows }
end

local function boardRow(parent: Frame, order: number, colors: { Color3 }, transparency: number, cells: { string }, bold: boolean, highlight: boolean)
	local row = frame(parent, UDim2.new(1, 0, 0, 30), UDim2.new(), nil, WHITE, transparency)
	row.LayoutOrder = order
	corner(row, UDim.new(0, 8))
	gradient(row, colors[1], colors[2])
	if highlight then
		stroke(row, H.Dunck, 2)
	end
	local nameCell = label(row, cells[1], BOLD, 16, WHITE)
	nameCell.Size = UDim2.new(0.45, -10, 1, 0)
	nameCell.Position = UDim2.fromOffset(12, 0)
	nameCell.TextXAlignment = Enum.TextXAlignment.Left
	nameCell.TextTruncate = Enum.TextTruncate.AtEnd
	for i = 2, #cells do
		local c = label(row, cells[i], if bold then BOLD else MEDIUM, 17, WHITE)
		c.Size = UDim2.new(0.11, 0, 1, 0)
		c.Position = UDim2.new(0.45 + (i - 2) * 0.11, 0, 0, 0)
	end
end

local function fillBoard(board: Board)
	for _, child in board.Rows:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local arena = Workspace:FindFirstChild("Arena")
	local ducksFolder = arena and arena:FindFirstChild("Ducks")
	if not ducksFolder then
		return
	end
	local order = 0
	for _, team in { "Blue", "Red" } do
		local info = Config.Teams[team]
		local colors = if team == "Red" then H.RedBox else H.BlueBox
		order += 1
		local header = { info.Name }
		for _, col in COLUMNS do
			table.insert(header, col[2])
		end
		boardRow(board.Rows, order, colors, 0, header, true, false)
		local list = {}
		for _, d in ducksFolder:GetChildren() do
			if d:IsA("Model") and d:GetAttribute("Team") == team then
				table.insert(list, d)
			end
		end
		table.sort(list, function(a, b)
			return num(a:GetAttribute("Points")) > num(b:GetAttribute("Points"))
		end)
		for _, d in list do
			order += 1
			local name = d:GetAttribute("DisplayName")
			local cells = { (if type(name) == "string" then name else d.Name) .. (if d:GetAttribute("IsBot") then "  (bot)" else "") }
			for _, col in COLUMNS do
				table.insert(cells, tostring(num(d:GetAttribute(col[1]))))
			end
			boardRow(board.Rows, order, colors, 0.6, cells, false, d:GetAttribute("OwnerUserId") == player.UserId)
		end
	end
end

----------------------------------------------------------------------------------------------------

function Hud.start()
	match = ReplicatedStorage:WaitForChild("Match") :: Configuration
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	local function rescale()
		local v = Workspace.CurrentCamera.ViewportSize
		uiScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.65, 1.4)
	end
	rescale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

	buildLogo()
	local pill = buildScorePill()
	local dial = buildDial()
	buildFeed()
	local banner = buildBanner()
	local board = buildBoard()
	local countdownRoot = frame(gui, UDim2.fromOffset(400, 170), UDim2.fromScale(0.5, 0.4), Vector2.new(0.5, 0.5), nil, 1)
	local countdown = displayText(countdownRoot, "", ts("Countdown"), 160, 0)
	gui.Parent = player:WaitForChild("PlayerGui")

	-- full-screen white flash at the goal cut (spec 2.8); its own unscaled gui above everything
	local flashGui = Instance.new("ScreenGui")
	flashGui.Name = "HudFlash"
	flashGui.ResetOnSpawn = false
	flashGui.IgnoreGuiInset = true
	flashGui.DisplayOrder = 20
	local flash = frame(flashGui, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE, 1)
	flash.Active = false
	flashGui.Parent = gui.Parent

	-- score, clock, tag
	local function refreshScore()
		pill.Blue.Text = tostring(num(match:GetAttribute("ScoreBlue")))
		pill.Red.Text = tostring(num(match:GetAttribute("ScoreRed")))
		local secs = num(match:GetAttribute("Clock"))
		local ot = match:GetAttribute("Overtime") == true
		pill.Clock.Text = string.format("%s%d:%02d", if ot then "+" else "", secs // 60, secs % 60)
		pill.Tag.Text = if ot then "OVERTIME" else "3V3 MATCH"
	end
	for _, attr in { "ScoreBlue", "ScoreRed", "Clock", "Overtime" } do
		match:GetAttributeChangedSignal(attr):Connect(refreshScore)
	end
	match:GetAttributeChangedSignal("Overtime"):Connect(function()
		if match:GetAttribute("Overtime") == true then
			showBanner(banner, "OVERTIME!", "NEXT GOAL WINS", H.OrangePill, "", 2.5)
		end
	end)
	refreshScore()

	-- countdown and GO!
	local lastState = match:GetAttribute("State")
	local function refreshCountdown()
		local n = num(match:GetAttribute("Countdown"))
		if n > 0 then
			setDisplay(countdown, tostring(n))
		end
	end
	match:GetAttributeChangedSignal("Countdown"):Connect(refreshCountdown)
	match:GetAttributeChangedSignal("State"):Connect(function()
		local s = match:GetAttribute("State")
		if s == "Playing" and lastState == "Countdown" then
			setDisplay(countdown, "GO!")
			task.delay(0.8, function()
				if countdown.Front.Text == "GO!" then
					setDisplay(countdown, "")
				end
			end)
		elseif s ~= "Countdown" then
			setDisplay(countdown, "")
		end
		lastState = s
	end)
	refreshCountdown()

	-- events
	Net.get(Net.ToClient.Feed).OnClientEvent:Connect(function(name: string, team: string, kind: string, detail: string, points: number)
		pushFeed(name, team, kind, detail, points)
	end)
	local flashToken = 0
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(team: string, scorer: string, assist: string, speed: number)
		local info = Config.Teams[team]
		local sub = string.format("%s  ·  %d km/h", scorer, speed)
		if assist ~= "" then
			sub ..= "   (assist: " .. assist .. ")"
		end
		-- DUNCK holds until the white flash covers the kickoff cut
		local lead = math.max(0, Config.Match.GoalCelebration - H.FlashLead)
		showBanner(
			banner,
			"DUNCK!",
			(if info then info.Name else team) .. " SCORES",
			if team == "Red" then H.RedPill else H.BluePill,
			sub,
			lead + 1
		)
		flashToken += 1
		local token = flashToken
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

	-- per-frame: boost dial, board visibility
	local boardTimer = 0
	local shown = 0
	local lastNumber = -1
	RunService.RenderStepped:Connect(function(dt: number)
		local duck = DuckControl.Duck
		dial.Root.Visible = duck ~= nil
		if duck then
			local boost = math.clamp(num(duck:GetAttribute("Boost")), 0, 100)
			shown += (boost - shown) * math.min(1, dt * 14)
			if math.abs(boost - shown) < 0.05 then
				shown = boost
			end
			local rounded = math.floor(boost + 0.5)
			if rounded ~= lastNumber then
				lastNumber = rounded
				dial.Number.Text = tostring(rounded)
				dial.Word.Text = if rounded >= 100 then "FULL" else "BOOST"
			end
			setArc(dial.Arc, shown / 100)
			dial.Arc.Paint(if DuckControl.State.Boosting then H.BoostActive else H.BoostCharge)
			-- at 0 only the disc shows
			dial.Track.Visible = shown > 0.5
		end

		local results = match:GetAttribute("State") == "Results"
		local show = Input.Scoreboard or results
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
