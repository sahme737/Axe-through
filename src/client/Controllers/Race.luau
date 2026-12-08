--!strict
-- Side-by-side competition UI:
--   * Live server board (right side, under Daily/Store): top players on this server
--     by plants chopped since joining, plus your own place. During a Golden Rush it
--     ranks the race instead. Tap the header to fold it away.
--   * Golden Rush countdown (top centre) and the results podium.
-- Reads only replicated state: Player attributes ServerChops / RushScore, workspace
-- attributes RushState / RushAt, and the Rush remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local Hud = require(script.Parent.Hud)

local P = Config.Palette
local GOLD = Config.Golden.Color
local player = Players.LocalPlayer

local Race = {}

local MEDALS = { "🥇", "🥈", "🥉" }
local ROW_H = 26

local function rushState(): string
	local v = workspace:GetAttribute("RushState")
	return if type(v) == "string" then v else "idle"
end

local function secondsLeft(): number
	local v = workspace:GetAttribute("RushAt")
	return if type(v) == "number" then math.max(0, v - workspace:GetServerTimeNow()) else 0
end

local function clock(seconds: number): string
	local s = math.ceil(seconds)
	return string.format("%d:%02d", s // 60, s % 60)
end

local function score(p: Player, attrName: string): number
	local v = p:GetAttribute(attrName)
	return if type(v) == "number" then v else 0
end

----------------------------------------------------------------------
-- Server board
----------------------------------------------------------------------
type Row = { Frame: Frame, Name: TextLabel, Score: TextLabel }

local function makeRow(parent: Frame, y: number): Row
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.BackgroundColor3 = P.UiBlue
	frame.Size = UDim2.new(1, -12, 0, ROW_H - 2)
	frame.Position = UDim2.fromOffset(6, y)
	frame.Parent = parent
	Ui.corner(frame, 6)
	local name = Ui.text(frame, { Text = "", Size = UDim2.new(1, -70, 1, 0), Position = UDim2.fromOffset(4, 0), Align = Enum.TextXAlignment.Left,
		TextSize = 22, Stroke = 2 })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local sc = Ui.text(frame, { Text = "", Size = UDim2.new(0, 64, 1, 0), Position = UDim2.new(1, -66, 0, 0), Align = Enum.TextXAlignment.Right,
		TextSize = 22, Stroke = 2, Color = P.UiYellow })
	return { Frame = frame, Name = name, Score = sc }
end

local function buildBoard(root: Frame)
	local rows = Config.ServerBoard.Rows
	local width = 250
	local headerH = 44 -- tap target to fold the board
	local footerH = 26
	local fullH = headerH + (rows + 1) * ROW_H + footerH + 6

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -12, 0, 258) -- under the Daily (64) and Store (164) buttons; ends ~438, clear of the jump button
	panel.Size = UDim2.fromOffset(width, fullH)
	panel.BackgroundColor3 = P.UiPanelDark
	panel.BackgroundTransparency = 0.25
	panel.ClipsDescendants = true
	panel.Parent = root
	Ui.corner(panel, 10)
	Ui.stroke(panel, 2.5, P.UiStroke, true)

	local header = Instance.new("TextButton")
	header.BackgroundTransparency = 1
	header.Text = ""
	header.Size = UDim2.new(1, 0, 0, headerH)
	header.Parent = panel
	local title = Ui.text(header, { Text = "🏁 This Server", Size = UDim2.new(1, -36, 1, -10), Position = UDim2.fromOffset(10, 5), Align = Enum.TextXAlignment.Left,
		TextSize = 24, Stroke = 2.5 })
	local fold = Ui.text(header, { Text = "▾", Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -32, 0, 8), TextSize = 24, Stroke = 2 })

	local list: { Row } = {}
	for i = 1, rows do
		list[i] = makeRow(panel, headerH + (i - 1) * ROW_H)
	end
	local mine = makeRow(panel, headerH + rows * ROW_H)
	mine.Frame.BackgroundTransparency = 0.45
	local footer = Ui.text(panel, { Text = "", Size = UDim2.new(1, -16, 0, footerH - 4), Position = UDim2.fromOffset(8, headerH + (rows + 1) * ROW_H + 2),
		TextSize = 22, Stroke = 2, Color = GOLD })

	local folded = false
	header.Activated:Connect(function()
		folded = not folded
		fold.Text = if folded then "▸" else "▾"
		TweenService:Create(panel, TweenInfo.new(0.2), { Size = UDim2.fromOffset(width, if folded then headerH else fullH) }):Play()
		Audio.play("Click")
	end)

	local function refresh()
		local state = rushState()
		local isLive = state == "live"
		local attrName = if isLive then "RushScore" else "ServerChops"
		title.Text = if isLive then "⭐ Golden Rush" else "🏁 This Server"
		title.TextColor3 = if isLive then GOLD else P.UiText

		local players = Players:GetPlayers()
		table.sort(players, function(a, b)
			local sa, sb = score(a, attrName), score(b, attrName)
			if sa ~= sb then
				return sa > sb
			end
			return a.UserId < b.UserId
		end)
		local myPlace = table.find(players, player) or 0
		for i, row in list do
			local p = players[i]
			if p then
				row.Frame.Visible = true
				row.Name.Text = (MEDALS[i] or ("#" .. i)) .. " " .. p.DisplayName
				row.Score.Text = Formulas.short(score(p, attrName))
				local isMe = p == player
				row.Frame.BackgroundTransparency = if isMe then 0.45 else 1
				row.Name.TextColor3 = if isMe then P.UiNextAxe else P.UiText
			else
				row.Frame.Visible = false
			end
		end
		mine.Frame.Visible = myPlace > rows
		if myPlace > rows then
			mine.Name.Text = "#" .. myPlace .. " You"
			mine.Name.TextColor3 = P.UiNextAxe
			mine.Score.Text = Formulas.short(score(player, attrName))
		end

		local left = secondsLeft()
		if state == "live" then
			footer.Text = "Ends in " .. clock(left)
		elseif state == "soon" then
			footer.Text = "Golden Rush in " .. clock(left) .. "!"
		else
			footer.Text = "Next ⭐ Golden Rush " .. clock(left)
		end
	end

	task.spawn(function()
		while true do
			pcall(refresh)
			task.wait(Config.ServerBoard.RefreshSeconds)
		end
	end)
end

----------------------------------------------------------------------
-- Golden Rush countdown (top centre, above the banner stack)
----------------------------------------------------------------------
local function buildCountdown(root: Frame)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 8)
	holder.Size = UDim2.fromOffset(440, 84)
	holder.Visible = false
	holder.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local title = Ui.text(holder, { Text = "", Size = UDim2.new(1, 0, 0, 50), Color = GOLD, Stroke = 3.5 })
	local sub = Ui.text(holder, { Text = "", Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 52), Stroke = 2.5 })

	task.spawn(function()
		local beat = 0
		while true do
			local state = rushState()
			local left = secondsLeft()
			if state == "soon" then
				holder.Visible = true
				title.Text = "⭐ Golden Rush in " .. clock(left)
				sub.Text = "Get out to the plants!"
			elseif state == "live" then
				holder.Visible = true
				title.Text = "⭐ GOLDEN RUSH " .. clock(left)
				sub.Text = "Chop the most golden plants! You: " .. score(player, "RushScore")
				-- a little pulse every second in the last 10 s
				if left <= 10 and os.clock() - beat >= 1 then
					beat = os.clock()
					scale.Scale = 1.12
					TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
			else
				holder.Visible = false
			end
			task.wait(0.25)
		end
	end)
end

----------------------------------------------------------------------
-- Results podium
----------------------------------------------------------------------
local resultsToken = 0

local function showResults(root: Frame, top: { any }, place: number, prize: number)
	resultsToken += 1
	local token = resultsToken
	local old = root:FindFirstChild("RushResults")
	if old then
		old:Destroy()
	end
	local panel = Instance.new("Frame")
	panel.Name = "RushResults"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(480, 300)
	panel.BackgroundColor3 = P.UiPanel
	panel.ZIndex = 20
	panel.Parent = root
	Ui.corner(panel, 14)
	Ui.stroke(panel, 3, P.UiStroke, true)
	Ui.gradient(panel, P.UiPanel, P.UiPanelDark, 90)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	Ui.text(panel, { Text = "⭐ GOLDEN RUSH RESULTS", Size = UDim2.new(1, -96, 0, 44), Position = UDim2.fromOffset(16, 12), Color = GOLD, ZIndex = 21 })

	local close = Ui.button(panel, "X", P.UiRed, UDim2.fromOffset(64, 64), UDim2.new(1, -72, 0, 8))
	close.ZIndex = 22
	close.Activated:Connect(function()
		panel:Destroy()
	end)

	if #top == 0 then
		Ui.text(panel, { Text = "Nobody found a golden plant!", Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, 110), ZIndex = 21 })
	end
	for i, entry in top do
		if i > 3 or type(entry) ~= "table" then
			break
		end
		local name = tostring(entry.Name)
		local sc = tonumber(entry.Score) or 0
		local y = 80 + (i - 1) * 46
		Ui.text(panel, { Text = MEDALS[i] .. " " .. name, Size = UDim2.new(1, -150, 0, 38), Position = UDim2.fromOffset(24, y), Align = Enum.TextXAlignment.Left,
			ZIndex = 21 })
		Ui.text(panel, { Text = "⭐ " .. sc, Size = UDim2.fromOffset(110, 38), Position = UDim2.new(1, -130, 0, y), Align = Enum.TextXAlignment.Right,
			Color = GOLD, ZIndex = 21 })
	end

	local line: string
	local color = P.UiText
	if place >= 1 and place <= 3 then
		line = string.format("You came %s!  +%s Wins", if place == 1 then "1st" elseif place == 2 then "2nd" else "3rd", Formulas.short(prize))
		color = P.UiNextAxe
	elseif place > 3 then
		line = if #Players:GetPlayers() < Config.Rush.MinPlayersForPodium
			then string.format("+%s Wins for joining in! Race friends for bigger prizes", Formulas.short(prize))
			else string.format("You came #%d!  +%s Wins for joining in", place, Formulas.short(prize))
		color = P.UiYellow
	else
		line = "Chop golden plants next time for a prize!"
	end
	Ui.text(panel, { Text = line, Size = UDim2.new(1, -40, 0, 36), Position = UDim2.new(0, 20, 1, -56), Color = color, ZIndex = 21 })
	Ui.pop(scale)

	Audio.play("RushEnd")
	if place >= 1 and place <= 3 then
		Effects.levelUp()
	end
	task.delay(8, function()
		if token == resultsToken and panel.Parent then
			panel:Destroy()
		end
	end)
end

----------------------------------------------------------------------
function Race.start()
	local root = Hud.root()
	buildBoard(root)
	buildCountdown(root)

	Net.get(Net.ToClient.Rush).OnClientEvent:Connect(function(phase: string, a: any, b: any, c: any)
		if phase == "warn" then
			Hud.banner("Golden Rush soon!", GOLD, 46, "Get ready")
		elseif phase == "start" then
			Hud.banner("GOLDEN RUSH!", GOLD, 58, "Chop golden plants ⭐")
			Audio.play("RushStart")
		elseif phase == "end" then
			showResults(root, if type(a) == "table" then a else {}, if type(b) == "number" then b else 0, if type(c) == "number" then c else 0)
		end
	end)
end

return Race
