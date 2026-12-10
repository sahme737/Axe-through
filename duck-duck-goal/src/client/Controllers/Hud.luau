--!strict
-- HUD: logo, score pill and clock, boost dial, shot feed, countdown, DUNCK banner, scoreboard and
-- results. Reads match state from ReplicatedStorage.Match attributes and stats from duck models.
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

local player = Players.LocalPlayer
local NAVY = Color3.fromRGB(22, 28, 52)
local WHITE = Color3.new(1, 1, 1)
local BOOST_ORANGE = Color3.fromRGB(255, 140, 30)
local SEGMENTS = 40

local Hud = {}

local gui: ScreenGui
local match: Configuration

local function corner(parent: Instance, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(1, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

local function label(parent: Instance, text: string, font: Enum.Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = font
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

local function num(v: unknown): number
	return if type(v) == "number" then v else 0
end

----------------------------------------------------------------------------------------------------
-- Pieces
----------------------------------------------------------------------------------------------------

local function buildLogo()
	-- below the Roblox menu buttons
	local holder = frame(gui, UDim2.fromOffset(230, 96), UDim2.fromOffset(18, 60), nil, nil, 1)
	local top = label(holder, "Duck Duck", Enum.Font.FredokaOne, 30, Color3.fromRGB(255, 196, 60))
	top.Size = UDim2.new(1, 0, 0, 32)
	top.TextXAlignment = Enum.TextXAlignment.Left
	top.Position = UDim2.fromOffset(18, 0)
	top.Rotation = -4
	stroke(top, Color3.fromRGB(70, 30, 60), 3)
	local goal = label(holder, "GOAL!", Enum.Font.FredokaOne, 64, WHITE)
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
	local pill = frame(gui, UDim2.fromOffset(330, 54), UDim2.new(0.5, 0, 0, 12), Vector2.new(0.5, 0), NAVY, 0.12)
	corner(pill)
	stroke(pill, WHITE, 1.5, 0.75)
	local function box(x: number, color: Color3): TextLabel
		local b = frame(pill, UDim2.fromOffset(46, 42), UDim2.new(x, if x == 0 then 6 else -6, 0.5, 0), Vector2.new(x, 0.5), color)
		corner(b, UDim.new(0, 10))
		local l = label(b, "0", Enum.Font.GothamBlack, 28, WHITE)
		l.Size = UDim2.fromScale(1, 1)
		return l
	end
	local blue = box(0, Config.Teams.Blue.Color)
	local red = box(1, Config.Teams.Red.Color)
	local bl = label(pill, "BLUE", Enum.Font.GothamBold, 16, WHITE)
	bl.Size = UDim2.fromOffset(60, 54)
	bl.Position = UDim2.fromOffset(58, 0)
	local rl = label(pill, "RED", Enum.Font.GothamBold, 16, WHITE)
	rl.Size = UDim2.fromOffset(60, 54)
	rl.AnchorPoint = Vector2.new(1, 0)
	rl.Position = UDim2.new(1, -58, 0, 0)
	local clock = label(pill, "3:00", Enum.Font.GothamBlack, 32, WHITE)
	clock.Size = UDim2.fromOffset(110, 54)
	clock.AnchorPoint = Vector2.new(0.5, 0)
	clock.Position = UDim2.fromScale(0.5, 0)

	local tagFrame = frame(gui, UDim2.fromOffset(140, 26), UDim2.new(0.5, 0, 0, 70), Vector2.new(0.5, 0), NAVY, 0.25)
	corner(tagFrame)
	local tag = label(tagFrame, "3V3 MATCH", Enum.Font.GothamBold, 16, WHITE)
	tag.Size = UDim2.fromScale(1, 1)
	return { Blue = blue, Red = red, Clock = clock, Tag = tag }
end

type Dial = { Root: Frame, Number: TextLabel, Segments: { Frame } }

local function buildDial(): Dial
	local size = 124
	local root = frame(gui, UDim2.fromOffset(size, size), UDim2.new(1, -24, 1, -24), Vector2.new(1, 1), NAVY, 1)
	if Input.Touch then
		-- keep the bottom-right clear for the touch buttons: dial goes top-right
		root.AnchorPoint = Vector2.new(1, 0)
		root.Position = UDim2.new(1, -20, 0, 20)
	end
	local inner = frame(root, UDim2.fromScale(0.74, 0.74), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Color3.fromRGB(24, 60, 150))
	corner(inner)
	stroke(inner, WHITE, 2, 0.6)
	local n = label(inner, "0", Enum.Font.GothamBlack, 36, WHITE)
	n.Size = UDim2.new(1, 0, 0.6, 0)
	n.Position = UDim2.fromScale(0, 0.12)
	local word = label(inner, "BOOST", Enum.Font.GothamBold, 16, WHITE)
	word.Size = UDim2.new(1, 0, 0.2, 0)
	word.Position = UDim2.fromScale(0, 0.66)
	local segs = {}
	local radius = size / 2 - 7
	for i = 1, SEGMENTS do
		local a = (i - 0.5) / SEGMENTS * math.pi * 2
		local s = frame(
			root,
			UDim2.fromOffset(7, 13),
			UDim2.new(0.5, math.sin(a) * radius, 0.5, -math.cos(a) * radius),
			Vector2.new(0.5, 0.5),
			BOOST_ORANGE
		)
		s.Rotation = math.deg(a)
		corner(s, UDim.new(0, 3))
		table.insert(segs, s)
	end
	return { Root = root, Number = n, Segments = segs }
end

local feedList: Frame

local function buildFeed()
	feedList = frame(gui, UDim2.fromOffset(460, 220), UDim2.new(0, 16, 1, -64), Vector2.new(0, 1), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = feedList

	local hint = frame(gui, UDim2.fromOffset(170, 30), UDim2.new(0, 16, 1, -22), Vector2.new(0, 1), NAVY, 0.3)
	corner(hint, UDim.new(0, 8))
	local key = frame(hint, UDim2.fromOffset(44, 22), UDim2.fromOffset(4, 4), nil, NAVY, 0)
	corner(key, UDim.new(0, 5))
	stroke(key, WHITE, 1.5, 0.3)
	local k = label(key, if Input.Touch then "TAP" else "TAB", Enum.Font.GothamBold, 16, WHITE)
	k.Size = UDim2.fromScale(1, 1)
	local t = label(hint, "Scoreboard", Enum.Font.GothamMedium, 15, WHITE)
	t.Size = UDim2.new(1, -56, 1, 0)
	t.Position = UDim2.fromOffset(54, 0)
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
	local row = frame(feedList, UDim2.fromOffset(0, 30), UDim2.new(), nil, NAVY, 0.25)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.LayoutOrder = feedOrder
	corner(row)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local teamInfo = Config.Teams[team]
	local dot = frame(row, UDim2.fromOffset(10, 10), UDim2.new(), nil, if teamInfo then teamInfo.Color else WHITE)
	dot.LayoutOrder = 1
	corner(dot)
	local function text(t: string, font: Enum.Font, size: number, color: Color3, order: number)
		local l = label(row, t, font, size, color)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromOffset(0, 30)
		l.LayoutOrder = order
	end
	text(name, Enum.Font.GothamBold, 16, WHITE, 2)
	text(kind, Enum.Font.GothamBlack, 16, Color3.fromRGB(255, 220, 120), 3)
	if detail ~= "" then
		text(detail, Enum.Font.GothamMedium, 16, Color3.fromRGB(200, 206, 230), 4)
	end
	local badge = frame(row, UDim2.fromOffset(0, 20), UDim2.new(), nil, Color3.fromRGB(255, 200, 40))
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.LayoutOrder = 5
	corner(badge)
	local bp = Instance.new("UIPadding")
	bp.PaddingLeft = UDim.new(0, 7)
	bp.PaddingRight = UDim.new(0, 7)
	bp.Parent = badge
	local bl = label(badge, "+" .. points, Enum.Font.GothamBlack, 16, NAVY)
	bl.AutomaticSize = Enum.AutomaticSize.X
	bl.Size = UDim2.fromOffset(0, 20)

	-- keep the last five
	local rows = {}
	for _, child in feedList:GetChildren() do
		if child:IsA("Frame") then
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
	task.delay(6, function()
		if row.Parent then
			TweenService:Create(row, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			for _, d in row:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
				elseif d:IsA("Frame") then
					TweenService:Create(d, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
				end
			end
			task.wait(0.45)
			row:Destroy()
		end
	end)
end

type Banner = { Root: Frame, Scale: UIScale, Big: TextLabel, Pill: Frame, PillText: TextLabel, Sub: TextLabel }

local function buildBanner(): Banner
	local root = frame(gui, UDim2.fromOffset(700, 260), UDim2.fromScale(0.5, 0.32), Vector2.new(0.5, 0.5), nil, 1)
	root.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local big = label(root, "DUNCK!", Enum.Font.FredokaOne, 130, WHITE)
	big.Size = UDim2.new(1, 0, 0, 140)
	stroke(big, Color3.fromRGB(90, 40, 10), 6)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 236, 80), Color3.fromRGB(255, 130, 30))
	grad.Rotation = 90
	grad.Parent = big
	local pill = frame(root, UDim2.fromOffset(200, 34), UDim2.new(0.5, 0, 0, 142), Vector2.new(0.5, 0), Config.Teams.Blue.Color)
	corner(pill)
	stroke(pill, WHITE, 2, 0.2)
	local pt = label(pill, "BLUE SCORES", Enum.Font.GothamBlack, 18, WHITE)
	pt.Size = UDim2.fromScale(1, 1)
	local sub = label(root, "", Enum.Font.GothamBold, 22, WHITE)
	sub.Size = UDim2.new(1, 0, 0, 30)
	sub.Position = UDim2.fromOffset(0, 186)
	stroke(sub, NAVY, 2, 0.2)
	return { Root = root, Scale = scale, Big = big, Pill = pill, PillText = pt, Sub = sub }
end

local bannerToken = 0
local function showBanner(b: Banner, big: string, pillText: string?, pillColor: Color3?, sub: string, seconds: number)
	bannerToken += 1
	local token = bannerToken
	b.Big.Text = big
	b.Pill.Visible = pillText ~= nil
	if pillText then
		b.PillText.Text = pillText
		b.Pill.BackgroundColor3 = pillColor or NAVY
	end
	b.Sub.Text = sub
	b.Root.Visible = true
	b.Scale.Scale = 0.2
	TweenService:Create(b.Scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
	stroke(root, WHITE, 2, 0.7)
	local title = label(root, "SCOREBOARD", Enum.Font.FredokaOne, 40, WHITE)
	title.Size = UDim2.new(1, 0, 0, 52)
	title.Position = UDim2.fromOffset(0, 10)
	local sub = label(root, "", Enum.Font.GothamBold, 16, Color3.fromRGB(255, 220, 120))
	sub.Size = UDim2.new(1, 0, 0, 22)
	sub.Position = UDim2.fromOffset(0, 60)
	local rows = frame(root, UDim2.new(1, -40, 1, -100), UDim2.fromOffset(20, 90), nil, nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = rows
	return { Root = root, Title = title, Sub = sub, Rows = rows }
end

local function boardRow(parent: Frame, order: number, color: Color3, transparency: number, cells: { string }, bold: boolean, highlight: boolean)
	local row = frame(parent, UDim2.new(1, 0, 0, 30), UDim2.new(), nil, color, transparency)
	row.LayoutOrder = order
	corner(row, UDim.new(0, 8))
	if highlight then
		stroke(row, Color3.fromRGB(255, 220, 120), 2)
	end
	local nameCell = label(row, cells[1], if bold then Enum.Font.GothamBlack else Enum.Font.GothamBold, 16, WHITE)
	nameCell.Size = UDim2.new(0.45, -10, 1, 0)
	nameCell.Position = UDim2.fromOffset(12, 0)
	nameCell.TextXAlignment = Enum.TextXAlignment.Left
	nameCell.TextTruncate = Enum.TextTruncate.AtEnd
	for i = 2, #cells do
		local c = label(row, cells[i], if bold then Enum.Font.GothamBlack else Enum.Font.GothamMedium, 17, WHITE)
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
		order += 1
		local header = { info.Name }
		for _, col in COLUMNS do
			table.insert(header, col[2])
		end
		boardRow(board.Rows, order, info.Dark, 0, header, true, false)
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
			boardRow(board.Rows, order, info.Color, 0.55, cells, false, d:GetAttribute("OwnerUserId") == player.UserId)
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
	local countdown = label(gui, "", Enum.Font.FredokaOne, 140, WHITE)
	countdown.AnchorPoint = Vector2.new(0.5, 0.5)
	countdown.Position = UDim2.fromScale(0.5, 0.4)
	countdown.Size = UDim2.fromOffset(400, 160)
	stroke(countdown, NAVY, 6)
	gui.Parent = player:WaitForChild("PlayerGui")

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
			showBanner(banner, "OVERTIME!", "NEXT GOAL WINS", Color3.fromRGB(255, 120, 30), "", 2.5)
		end
	end)
	refreshScore()

	-- countdown and GO!
	local lastState = match:GetAttribute("State")
	local function refreshCountdown()
		local n = num(match:GetAttribute("Countdown"))
		if n > 0 then
			countdown.Text = tostring(n)
			countdown.TextTransparency = 0
		end
	end
	match:GetAttributeChangedSignal("Countdown"):Connect(refreshCountdown)
	match:GetAttributeChangedSignal("State"):Connect(function()
		local s = match:GetAttribute("State")
		if s == "Playing" and lastState == "Countdown" then
			countdown.Text = "GO!"
			task.delay(0.8, function()
				if countdown.Text == "GO!" then
					countdown.Text = ""
				end
			end)
		elseif s ~= "Countdown" then
			countdown.Text = ""
		end
		lastState = s
	end)
	refreshCountdown()

	-- events
	Net.get(Net.ToClient.Feed).OnClientEvent:Connect(function(name: string, team: string, kind: string, detail: string, points: number)
		pushFeed(name, team, kind, detail, points)
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(team: string, scorer: string, assist: string, speed: number)
		local info = Config.Teams[team]
		local sub = string.format("%s  ·  %d km/h", scorer, speed)
		if assist ~= "" then
			sub ..= "   (assist: " .. assist .. ")"
		end
		showBanner(banner, "DUNCK!", (if info then info.Name else team) .. " SCORES", if info then info.Color else nil, sub, 3.4)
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
	RunService.RenderStepped:Connect(function(dt: number)
		local duck = DuckControl.Duck
		local boost = if duck then num(duck:GetAttribute("Boost")) else 0
		dial.Number.Text = tostring(boost)
		local lit = math.floor(boost / 100 * SEGMENTS + 0.5)
		for i, seg in dial.Segments do
			seg.BackgroundTransparency = if i <= lit then 0 else 0.78
		end
		dial.Root.Visible = duck ~= nil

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
