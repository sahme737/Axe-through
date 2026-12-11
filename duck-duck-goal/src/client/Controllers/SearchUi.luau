--!strict
-- The "Finding players" panel of a matchmade online match (Config.Online): while the Match State is
-- "Searching" it counts down to SearchEnds and shows how many of the match's ducks are people
-- (a dot per spot, blue and red, filled for each person). When the wait ends it says whether bots
-- jumped in or the match is full of people, then gets out of the way of the 3-2-1.
-- Shows server state only: Match attributes State, SearchEnds, TeamSize; duck models' IsBot/Team.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local O = Config.Online
local WHITE = UiKit.WHITE
local TEAM_COLOR = {
	Blue = Color3.fromRGB(70, 150, 255),
	Red = Color3.fromRGB(255, 84, 84),
}

local SearchUi = {}

local player = Players.LocalPlayer

local function peopleOn(): { [string]: number }
	local out: { [string]: number } = { Blue = 0, Red = 0 }
	local arena = Workspace:FindFirstChild("Arena")
	local ducks = arena and arena:FindFirstChild("Ducks")
	if ducks then
		for _, m in ducks:GetChildren() do
			local team = m:GetAttribute("Team")
			if m:GetAttribute("IsBot") == false and (team == "Blue" or team == "Red") then
				out[team :: string] += 1
			end
		end
	end
	return out
end

function SearchUi.start()
	local match = ReplicatedStorage:WaitForChild("Match") :: Configuration
	local gui = Instance.new("ScreenGui")
	gui.Name = "SearchUi"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 6
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local stage = UiKit.stage(gui)

	local panel = UiKit.frame(stage, UDim2.fromOffset(500, 210), UDim2.new(0.5, 0, 0, 70), Vector2.new(0.5, 0), Color3.fromRGB(10, 40, 80), 0.25)
	UiKit.corner(panel, UDim.new(0, 28))
	UiKit.borderStroke(panel, WHITE, 3, 0.2)
	local pop = Instance.new("UIScale")
	pop.Parent = panel
	local title = UiKit.label(panel, O.Text.Searching, UiKit.LOGO, 40, WHITE)
	title.TextWrapped = false
	title.Size = UDim2.new(1, -24, 0, 48)
	title.Position = UDim2.fromOffset(12, 14)
	UiKit.fit(title, 40)
	UiKit.fx(title, "Title", { thickness = 3 })
	local line = UiKit.label(panel, "", UiKit.BOLD, 22, Color3.fromRGB(210, 232, 255))
	line.Size = UDim2.new(1, -24, 0, 28)
	line.Position = UDim2.fromOffset(12, 64)
	UiKit.fx(line, "Label")
	-- one dot per spot: blue on the left, red on the right
	local dots = UiKit.frame(panel, UDim2.new(1, -40, 0, 40), UDim2.fromOffset(20, 100), nil, nil, 1)
	local count = UiKit.label(panel, "", UiKit.LOGO, 44, Color3.fromRGB(255, 214, 70))
	count.TextWrapped = false
	count.Size = UDim2.fromOffset(80, 50)
	count.Position = UDim2.new(0.5, -40, 0, 148)
	UiKit.fx(count, "Title", { thickness = 3 })
	local bar = UiKit.frame(panel, UDim2.new(1, -60, 0, 8), UDim2.new(0, 30, 1, -14), nil, WHITE, 0.75)
	UiKit.corner(bar, UDim.new(0.5, 0))
	local fill = UiKit.frame(bar, UDim2.fromScale(1, 1), UDim2.new(), nil, Color3.fromRGB(255, 200, 60))
	UiKit.corner(fill, UDim.new(0.5, 0))

	local dotList: { Frame } = {}
	local builtFor = 0
	local function buildDots(size: number)
		if builtFor == size then
			return
		end
		builtFor = size
		for _, d in dotList do
			d:Destroy()
		end
		table.clear(dotList)
		local gap = 46
		local vsGap = 40
		local total = size * 2 * gap + vsGap
		local x0 = (460 - total) / 2
		for i = 1, size * 2 do
			local team = if i <= size then "Blue" else "Red"
			local x = x0 + (i - 1) * gap + (if i > size then vsGap else 0)
			local dot = UiKit.frame(dots, UDim2.fromOffset(34, 34), UDim2.fromOffset(x, 3), nil, TEAM_COLOR[team], 0.7)
			UiKit.corner(dot, UDim.new(0.5, 0))
			UiKit.borderStroke(dot, WHITE, 2, 0.3)
			dot:SetAttribute("Team", team)
			table.insert(dotList, dot)
		end
	end

	local function teamSize(): number
		local n = match:GetAttribute("TeamSize")
		return if type(n) == "number" and n >= 1 then n else Config.Match.TeamSize
	end

	local function paint()
		local size = teamSize()
		buildDots(size)
		local people = peopleOn()
		local blueShown, redShown = 0, 0
		for _, dot in dotList do
			local team = dot:GetAttribute("Team")
			local filled = false
			if team == "Blue" then
				blueShown += 1
				filled = blueShown <= people.Blue
			else
				redShown += 1
				filled = redShown <= people.Red
			end
			dot.BackgroundTransparency = if filled then 0 else 0.7
		end
		local here = people.Blue + people.Red
		line.Text = string.format(O.Text.Here, size, size, here, size * 2)
		local ends = match:GetAttribute("SearchEnds")
		local left = if type(ends) == "number" then math.max(0, ends - Workspace:GetServerTimeNow()) else 0
		count.Text = tostring(math.ceil(left))
		fill.Size = UDim2.fromScale(math.clamp(left / math.max(O.SearchTime, 0.1), 0, 1), 1)
	end

	local conn: RBXScriptConnection? = nil
	local token = 0
	local wasSearching = false
	local function refresh()
		local st = match:GetAttribute("State")
		local mine = player:GetAttribute("InMatch") == true
		token += 1
		if st == "Searching" and mine then
			wasSearching = true
			title.Text = O.Text.Searching
			panel.Size = UDim2.fromOffset(500, 210)
			line.Visible = true
			count.Visible = true
			bar.Visible = true
			dots.Visible = true
			if not gui.Enabled then
				gui.Enabled = true
				UiKit.popIn(pop)
			elseif pop.Scale < 1 then
				pop.Scale = 1 -- (a fade cut short by a new search)
			end
			if not conn then
				local acc = 0
				conn = RunService.RenderStepped:Connect(function(dt: number)
					acc += dt
					if acc >= 0.1 then
						acc = 0
						paint()
					end
				end)
			end
			paint()
			return
		end
		local c = conn
		conn = nil
		if c then
			c:Disconnect()
		end
		if wasSearching and mine and st == "Countdown" then
			-- the wait is over: say who's playing, then fade away during the 3-2-1
			wasSearching = false
			local people = peopleOn()
			local full = people.Blue + people.Red >= teamSize() * 2
			title.Text = if full then O.Text.Found else O.Text.BotsJoin
			UiKit.fit(title, 40)
			count.Visible = false
			bar.Visible = false
			line.Visible = false
			dots.Visible = false
			-- just the title strip, so the big 3-2-1 never overlaps the panel
			panel.Size = UDim2.fromOffset(500, 76)
			paint()
			local mineToken = token
			task.delay(1.6, function()
				if token == mineToken then
					TweenService:Create(pop, TweenInfo.new(0.25), { Scale = 0.01 }):Play()
					task.delay(0.26, function()
						if token == mineToken then
							gui.Enabled = false
							pop.Scale = 1
						end
					end)
				end
			end)
			return
		end
		wasSearching = false
		gui.Enabled = false
	end
	match:GetAttributeChangedSignal("State"):Connect(refresh)
	player:GetAttributeChangedSignal("InMatch"):Connect(refresh)
	refresh()
end

return SearchUi
