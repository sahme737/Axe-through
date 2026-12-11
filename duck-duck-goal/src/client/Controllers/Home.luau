--!strict
-- The home screen and everything around it (docs/TUTORIAL_HOME_PLAN.md):
--   * a flow of screens over a 3D showroom (MenuStage): Main (logo, your duck on a podium, one big
--     PLAY, How to play, Invite, Customize) -> Modes (Vs bots / Co-op / Online / Ranked signs) -> Bots
--     (pick a difficulty and a match size, the rival ducks rise on the podiums), Online (pick 1v1,
--     2v2 or 3v3, FIND MATCH) or Co-op (your squad on the podiums, people here, Roblox invites).
--     Screens slide in while the camera glides to each one's shot.
--   * the first-join welcome card that starts the tutorial
--   * squad invite cards, toasts, the loading card through teleports
--   * the in-match Menu button (Back to home, How to play)
-- Shows server state only (Player attributes Ready, TutorialDone, InMatch, SquadHost, Difficulty;
-- ReplicatedStorage.Session Kind) and sends requests on the Lobby remote; the server decides.
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local MenuStage = require(script.Parent:WaitForChild("MenuStage"))
local ShopUi = require(script.Parent:WaitForChild("ShopUi"))
local Input = require(script.Parent:WaitForChild("Input"))
local ProgressUi = require(script.Parent:WaitForChild("ProgressUi"))
local Results = require(script.Parent:WaitForChild("Results"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local LoadingCard = require(ReplicatedFirst:WaitForChild("Boot"):WaitForChild("LoadingCard"))

local HC = Config.Home
local SC = Config.Session
local WHITE = UiKit.WHITE
local NAVY = HC.Navy
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local Home = {}

-- filled in by the builders below
Home._showWelcome = nil :: (() -> ())?
Home._showInvite = nil :: ((number, string) -> ())?
Home._toggleMenu = nil :: ((boolean) -> ())?

local lobby: RemoteEvent
local session: Configuration
local matchInfo: Configuration? = nil
local tutorialInfo: Configuration? = nil
local gui: ScreenGui
local stage: Frame
local homeRoot: Frame
local backdrop: ScreenGui
local overlayGui: ScreenGui
local overlayStage: Frame
local toastList: Frame
local menuButton: TextButton
local menuCard: Frame
local welcomeCard: Frame
local selected = SC.DefaultDifficulty
local selectedSize = Config.Match.TeamSize -- 1v1 / 2v2 / 3v3 for Vs bots and Online (this visit)
local welcomeShown = false
local welcomeToken = 0
local loading: ScreenGui? = nil
local refreshCoop: () -> () = function() end
local refreshChips: { () -> () } = {}

local function send(action: string, arg: unknown?, extra: unknown?)
	Audio.play("UiClick")
	lobby:FireServer(action, arg, extra)
end

-- "1 VS 1" (spaced: the logo font runs "1V1" together)
local function sizeText(n: number): string
	return string.format("%d VS %d", n, n)
end

local function attrBool(inst: Instance, name: string): boolean
	return inst:GetAttribute(name) == true
end

local function lastInputIsGamepad(): boolean
	local t = UserInputService:GetLastInputType()
	return t.Name:sub(1, 7) == "Gamepad"
end

----------------------------------------------------------------------------------------------------
-- Avatars
----------------------------------------------------------------------------------------------------

local thumbs: { [number]: string } = {}
local friendCache: { [number]: boolean } = {}
local coopToken = 0
local sentTo: { [number]: boolean } = {} -- squad invites sent this visit to the co-op screen

local function avatar(parent: Instance, userId: number, size: number): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromOffset(size, size)
	img.BackgroundColor3 = Color3.fromRGB(220, 232, 250)
	img.BorderSizePixel = 0
	img.Parent = parent
	UiKit.corner(img, UDim.new(0.5, 0))
	local cached = thumbs[userId]
	if cached then
		img.Image = cached
	elseif userId > 0 then
		task.spawn(function()
			local ok, url = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok and type(url) == "string" then
				thumbs[userId] = url
				img.Image = url
			end
		end)
	end
	return img
end

----------------------------------------------------------------------------------------------------
-- Toasts, loading card
----------------------------------------------------------------------------------------------------

local function toast(text: string)
	if not toastList then
		return
	end
	local pill = UiKit.frame(toastList, UDim2.fromOffset(0, 46), UDim2.new(), nil, HC.Toast, 0.08)
	pill.AutomaticSize = Enum.AutomaticSize.X
	UiKit.corner(pill, UDim.new(0.5, 0))
	UiKit.borderStroke(pill, WHITE, 2, 0.4)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 22)
	pad.PaddingRight = UDim.new(0, 22)
	pad.Parent = pill
	local l = UiKit.label(pill, text, UiKit.BOLD, 22, WHITE)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromScale(0, 1)
	l.TextWrapped = false
	UiKit.fx(l, "Label")
	local s = Instance.new("UIScale")
	s.Parent = pill
	UiKit.popIn(s)
	task.delay(3.2, function()
		local info = TweenInfo.new(0.3)
		TweenService:Create(pill, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, info, { TextTransparency = 1 }):Play()
		task.wait(0.32)
		pill:Destroy()
	end)
end
Home.toast = toast

local MESSAGES = {
	Tutorial = "Filling the pool for your lesson",
	Bots = "Getting the bot ducks ready",
	Online = "Heading back home",
	OnlineMatch = "Finding players",
	Ranked = "Lining up your ranked match",
}

local function showLoading(kind: string, line: string?)
	local current = loading
	if current and current.Parent then
		return
	end
	-- a server-sent line wins (Ranked: "You + 2 BOTS vs 3 BOTS")
	local message = if line and line ~= "" then line else (MESSAGES[kind] or "Getting the pool ready")
	local card = LoadingCard.build(message)
	card.Parent = playerGui
	LoadingCard.animate(card)
	loading = card
	-- the same card stays up while the next server loads
	pcall(function()
		TeleportService:SetTeleportGui(LoadingCard.build(message))
	end)
end

local function hideLoading()
	local card = loading
	loading = nil
	if card and card.Parent then
		LoadingCard.fade(card)
	end
end

----------------------------------------------------------------------------------------------------
-- Screens: Main -> Modes -> Bots / Co-op. Each one is a CanvasGroup that slides and fades in while
-- the 3D stage's camera glides to that screen's shot.
----------------------------------------------------------------------------------------------------

type Screen = {
	Name: string,
	Group: CanvasGroup,
	Shot: string,
	Back: string?,
	Enter: (() -> ())?,
	Focus: GuiObject?,
}

local screens: { [string]: Screen } = {}
local current: string? = nil
local screenToken = 0
local onlineLabels: { TextLabel } = {} -- the Online card's line
local pillLabels: { TextLabel } = {} -- the Main screen's live pill
local stageForScreen: () -> () = function() end
local backdropLeft: Frame? = nil

local SLIDE = 70
local PINK = { Color3.fromRGB(255, 130, 200), Color3.fromRGB(232, 72, 158) }
local SLATE = { Color3.fromRGB(150, 170, 214), Color3.fromRGB(96, 116, 170) }
local BACK = { Color3.fromRGB(84, 110, 190), Color3.fromRGB(44, 62, 130) }

local function newScreen(name: string, shot: string, back: string?): Screen
	local g = Instance.new("CanvasGroup")
	g.Name = name
	g.BackgroundTransparency = 1
	g.Size = UDim2.fromScale(1, 1)
	g.Visible = false
	g.ZIndex = 2
	g.Parent = homeRoot
	local s: Screen = { Name = name, Group = g, Shot = shot, Back = back, Enter = nil, Focus = nil }
	screens[name] = s
	return s
end

local function focusFor(s: Screen)
	if s.Focus and lastInputIsGamepad() then
		GuiService.SelectedObject = s.Focus
	end
end

local function goTo(name: string, dir: number, instant: boolean?)
	local s = screens[name]
	if not s or current == name then
		return
	end
	local oldName = current
	current = name
	screenToken += 1
	local token = screenToken
	local t = if instant then 0 else HC.Transition
	if oldName then
		local old = screens[oldName]
		if old then
			TweenService:Create(old.Group, TweenInfo.new(t * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				GroupTransparency = 1,
				Position = UDim2.fromOffset(-SLIDE * dir, 0),
			}):Play()
			task.delay(t * 0.6, function()
				if current ~= oldName then
					old.Group.Visible = false
				end
			end)
		end
	end
	if not instant then
		Audio.play("UiSwoosh")
	end
	s.Group.Visible = true
	s.Group.GroupTransparency = 1
	s.Group.Position = UDim2.fromOffset(SLIDE * dir, 0)
	TweenService:Create(s.Group, TweenInfo.new(t, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		GroupTransparency = 0,
		Position = UDim2.new(),
	}):Play()
	MenuStage.setShot(s.Shot)
	stageForScreen()
	local enter = s.Enter
	if enter then
		enter()
	end
	task.delay(t, function()
		if token == screenToken then
			focusFor(s)
		end
	end)
end

local function goBack()
	local s = if current then screens[current] else nil
	if s and s.Back then
		Audio.play("UiClick")
		goTo(s.Back, -1)
	end
end

-- Back button and a big title across the top of a sub screen.
local function header(s: Screen, title: string, sub: string): TextLabel
	local back = UiKit.chunky(s.Group, "BACK", UDim2.fromOffset(150, 66), BACK, 26, { Icon = "‹", Depth = 6 })
	back.Holder.Position = UDim2.fromOffset(40, 30)
	back.Root.Activated:Connect(goBack)
	local t = UiKit.label(s.Group, title, UiKit.LOGO, 58, WHITE)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextWrapped = false
	t.Size = UDim2.fromOffset(760, 64)
	t.Position = UDim2.fromOffset(212, 22)
	UiKit.fx(t, "Title", { thickness = 4 })
	local st = UiKit.label(s.Group, sub, UiKit.BOLD, 22, WHITE)
	st.TextXAlignment = Enum.TextXAlignment.Left
	st.Size = UDim2.fromOffset(760, 30)
	st.Position = UDim2.fromOffset(214, 86)
	UiKit.fx(st, "Label")
	return st
end

local function onlineCount(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMatch") == true then
			n += 1
		end
	end
	return n
end

local function refreshOnlineCount()
	local n = onlineCount()
	local text = if n == 0
		then string.format("Real players. Bots after %d seconds if nobody's on.", Config.Online.SearchTime)
		elseif n == 1 then "1 person playing here now"
		else string.format("%d people playing here now", n)
	for _, l in onlineLabels do
		l.Text = text
	end
	local pill = "Online"
	for _, l in pillLabels do
		l.Text = pill
	end
end

----------------------------------------------------------------------------------------------------
-- Difficulty pickers (the Bots screen's big rows and the Co-op screen's pills share `selected`)
----------------------------------------------------------------------------------------------------

local function pickDifficulty(name: string)
	if selected == name then
		return
	end
	selected = name
	Audio.play("UiClick")
	for _, f in refreshChips do
		f()
	end
	stageForScreen()
end

local function stars(n: number): string
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

local function difficultyRow(parent: Instance, name: string, y: number): TextButton
	local color = (HC.Chip :: any)[name] :: Color3
	local holder = UiKit.frame(parent, UDim2.fromOffset(470, 100), UDim2.fromOffset(0, y), nil, nil, 1)
	local row = Instance.new("TextButton")
	row.Name = name
	row.AutoButtonColor = false
	row.Text = ""
	row.Size = UDim2.fromScale(1, 1)
	row.BackgroundColor3 = WHITE
	row.BorderSizePixel = 0
	row.Parent = holder
	UiKit.corner(row, UDim.new(0, 24))
	local grad = UiKit.gradient(row, HC.Glass, HC.Glass)
	local rim = UiKit.borderStroke(row, WHITE, 2, 0.6)
	local scale = Instance.new("UIScale")
	scale.Parent = row
	local badge = UiKit.frame(row, UDim2.fromOffset(76, 76), UDim2.fromOffset(12, 12), nil, WHITE, 0.1)
	UiKit.corner(badge, UDim.new(0.5, 0))
	local icon = UiKit.label(badge, HC.Icons[name] or "🦆", UiKit.BOLD, 44, WHITE)
	icon.TextWrapped = false
	local title = UiKit.label(row, string.upper(name), UiKit.LOGO, 38, WHITE)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = false
	title.Size = UDim2.fromOffset(200, 46)
	title.Position = UDim2.fromOffset(104, 10)
	UiKit.fx(title, "Title", { thickness = 3, shadowOffset = Vector2.new(0, 3) })
	local titleFx = TextFx.get(title)
	local st = UiKit.label(row, stars(HC.Stars[name] or 1), UiKit.HEAVY, 28, Color3.fromRGB(255, 220, 70))
	st.TextXAlignment = Enum.TextXAlignment.Left
	st.TextWrapped = false
	st.Size = UDim2.fromOffset(120, 40)
	st.Position = UDim2.fromOffset(306, 12)
	UiKit.fx(st, "Label", { top = Color3.fromRGB(255, 240, 140), bottom = Color3.fromRGB(255, 190, 40), thickness = 2 })
	local blurb = UiKit.label(row, (Config.Difficulty.Blurb :: any)[name] or "", UiKit.BOLD, 20, WHITE)
	blurb.TextXAlignment = Enum.TextXAlignment.Left
	blurb.Size = UDim2.new(1, -130, 0, 30)
	blurb.Position = UDim2.fromOffset(106, 58)
	UiKit.fx(blurb, "Label")
	local check = UiKit.frame(row, UDim2.fromOffset(40, 40), UDim2.new(1, -14, 0.5, 0), Vector2.new(1, 0.5), WHITE)
	UiKit.corner(check, UDim.new(0.5, 0))
	local tick = UiKit.label(check, "✓", UiKit.HEAVY, 28, color:Lerp(Color3.new(), 0.3))
	tick.TextWrapped = false
	local fast = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local hovering = false
	local function paint()
		local on = selected == name
		grad.Color = if on then ColorSequence.new(color:Lerp(WHITE, 0.2), color:Lerp(Color3.new(), 0.12)) else ColorSequence.new(HC.Glass)
		row.BackgroundTransparency = if on then 0 else HC.GlassTransparency
		rim.Thickness = if on then 4 else 2
		rim.Transparency = if on then 0 else 0.6
		if titleFx then
			titleFx:setColors(WHITE, if on then WHITE:Lerp(color, 0.35) else Color3.fromRGB(255, 214, 120), if on then color:Lerp(Color3.new(), 0.5) else NAVY)
		end
		check.Visible = on
		TweenService:Create(row, fast, { Position = UDim2.fromOffset(if on then 18 else 0, 0) }):Play()
		TweenService:Create(scale, fast, { Scale = if on or hovering then 1.03 else 1 }):Play()
	end
	table.insert(refreshChips, paint)
	paint()
	local function hover(on: boolean)
		hovering = on
		paint()
	end
	row.MouseEnter:Connect(function()
		hover(true)
	end)
	row.MouseLeave:Connect(function()
		hover(false)
	end)
	row.SelectionGained:Connect(function()
		hover(true)
	end)
	row.SelectionLost:Connect(function()
		hover(false)
	end)
	row.Activated:Connect(function()
		UiKit.ripple(row)
		pickDifficulty(name)
	end)
	return row
end

local function difficultyPills(parent: Instance, y: number): { TextButton }
	local out: { TextButton } = {}
	for i, name in Config.Difficulty.Order do
		local color = (HC.Chip :: any)[name] :: Color3
		local pill = Instance.new("TextButton")
		pill.Name = name
		pill.AutoButtonColor = false
		pill.Text = ""
		pill.Size = UDim2.fromOffset(128, 52)
		pill.Position = UDim2.fromOffset(24 + (i - 1) * 138, y)
		pill.BackgroundColor3 = color
		pill.BorderSizePixel = 0
		pill.Parent = parent
		UiKit.corner(pill, UDim.new(0.5, 0))
		UiKit.gradient(pill, color:Lerp(WHITE, 0.2), color:Lerp(Color3.new(), 0.1))
		local rim = UiKit.borderStroke(pill, WHITE, 3)
		local l = UiKit.label(pill, (HC.Icons[name] or "") .. " " .. string.upper(name), UiKit.HEAVY, 22, WHITE)
		l.TextWrapped = false
		UiKit.fit(l, 22)
		UiKit.fx(l, "Label", { stroke = color:Lerp(Color3.new(), 0.5), thickness = 2, shadow = false })
		local scale = Instance.new("UIScale")
		scale.Parent = pill
		local function paint()
			local on = selected == name
			pill.BackgroundTransparency = if on then 0 else 0.55
			rim.Transparency = if on then 0 else 1
			l.TextTransparency = if on then 0 else 0.25
			TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = if on then 1.06 else 1 }):Play()
		end
		table.insert(refreshChips, paint)
		paint()
		pill.Activated:Connect(function()
			UiKit.ripple(pill)
			pickDifficulty(name)
		end)
		table.insert(out, pill)
	end
	return out
end

-- Match size pickers: the Online screen's big rows and the Bots screen's pills share `selectedSize`
local function pickSize(n: number)
	if selectedSize == n then
		return
	end
	selectedSize = n
	Audio.play("UiClick")
	for _, f in refreshChips do
		f()
	end
	stageForScreen()
end

local SIZE_INFO: { [number]: { Name: string, Blurb: string } } = {
	[1] = { Name = "DUEL", Blurb = "Just you vs one rival" },
	[2] = { Name = "DUO", Blurb = "You + 1 vs 2" },
	[3] = { Name = "SQUAD", Blurb = "Full teams, classic Duckball" },
}

local function sizeRow(parent: Instance, n: number, y: number): TextButton
	local color = HC.Online[2]
	local holder = UiKit.frame(parent, UDim2.fromOffset(470, 100), UDim2.fromOffset(0, y), nil, nil, 1)
	local row = Instance.new("TextButton")
	row.Name = "Size" .. n
	row.AutoButtonColor = false
	row.Text = ""
	row.Size = UDim2.fromScale(1, 1)
	row.BackgroundColor3 = WHITE
	row.BorderSizePixel = 0
	row.Parent = holder
	UiKit.corner(row, UDim.new(0, 24))
	local grad = UiKit.gradient(row, HC.Glass, HC.Glass)
	local rim = UiKit.borderStroke(row, WHITE, 2, 0.6)
	local scale = Instance.new("UIScale")
	scale.Parent = row
	-- "1 VS 1": two big digits with a small VS between them (never touching)
	local big = UiKit.frame(row, UDim2.fromOffset(170, 76), UDim2.fromOffset(16, 12), nil, nil, 1)
	local function digit(x: number): TextLabel
		local d = UiKit.label(big, tostring(n), UiKit.LOGO, 52, WHITE)
		d.TextWrapped = false
		d.Size = UDim2.fromOffset(44, 76)
		d.Position = UDim2.fromOffset(x, 0)
		UiKit.fx(d, "Title", { thickness = 3, shadowOffset = Vector2.new(0, 3) })
		return d
	end
	digit(0)
	local vs = UiKit.label(big, "VS", UiKit.HEAVY, 24, WHITE)
	vs.TextWrapped = false
	vs.Size = UDim2.fromOffset(50, 76)
	vs.Position = UDim2.fromOffset(52, 2)
	UiKit.fx(vs, "Label", { thickness = 2 })
	digit(110)
	local title = UiKit.label(row, SIZE_INFO[n].Name, UiKit.LOGO, 30, WHITE)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = false
	title.Size = UDim2.fromOffset(220, 38)
	title.Position = UDim2.fromOffset(196, 14)
	UiKit.fx(title, "Title", { thickness = 3, shadowOffset = Vector2.new(0, 3) })
	local blurb = UiKit.label(row, SIZE_INFO[n].Blurb, UiKit.BOLD, 20, WHITE)
	blurb.TextXAlignment = Enum.TextXAlignment.Left
	blurb.Size = UDim2.fromOffset(220, 30)
	blurb.Position = UDim2.fromOffset(198, 56)
	UiKit.fit(blurb, 20)
	UiKit.fx(blurb, "Label")
	local check = UiKit.frame(row, UDim2.fromOffset(40, 40), UDim2.new(1, -14, 0.5, 0), Vector2.new(1, 0.5), WHITE)
	UiKit.corner(check, UDim.new(0.5, 0))
	local tick = UiKit.label(check, "✓", UiKit.HEAVY, 28, color:Lerp(Color3.new(), 0.3))
	tick.TextWrapped = false
	local fast = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local hovering = false
	local function paint()
		local on = selectedSize == n
		grad.Color = if on then ColorSequence.new(HC.Online[1], HC.Online[2]) else ColorSequence.new(HC.Glass)
		row.BackgroundTransparency = if on then 0 else HC.GlassTransparency
		rim.Thickness = if on then 4 else 2
		rim.Transparency = if on then 0 else 0.6
		check.Visible = on
		TweenService:Create(row, fast, { Position = UDim2.fromOffset(if on then 18 else 0, 0) }):Play()
		TweenService:Create(scale, fast, { Scale = if on or hovering then 1.03 else 1 }):Play()
	end
	table.insert(refreshChips, paint)
	paint()
	local function hover(on: boolean)
		hovering = on
		paint()
	end
	row.MouseEnter:Connect(function()
		hover(true)
	end)
	row.MouseLeave:Connect(function()
		hover(false)
	end)
	row.SelectionGained:Connect(function()
		hover(true)
	end)
	row.SelectionLost:Connect(function()
		hover(false)
	end)
	row.Activated:Connect(function()
		UiKit.ripple(row)
		pickSize(n)
	end)
	return row
end

local function sizePills(parent: Instance, x: number, y: number): { TextButton }
	local out: { TextButton } = {}
	local color = HC.Online[2]
	for i, n in Config.Match.Sizes do
		local pill = Instance.new("TextButton")
		pill.Name = "Size" .. n
		pill.AutoButtonColor = false
		pill.Text = ""
		pill.Size = UDim2.fromOffset(140, 52)
		pill.Position = UDim2.fromOffset(x + (i - 1) * 150, y)
		pill.BackgroundColor3 = color
		pill.BorderSizePixel = 0
		pill.Parent = parent
		UiKit.corner(pill, UDim.new(0.5, 0))
		UiKit.gradient(pill, HC.Online[1], HC.Online[2])
		local rim = UiKit.borderStroke(pill, WHITE, 3)
		local l = UiKit.label(pill, sizeText(n), UiKit.HEAVY, 24, WHITE)
		l.TextWrapped = false
		UiKit.fit(l, 24)
		UiKit.fx(l, "Label", { stroke = color:Lerp(Color3.new(), 0.5), thickness = 2, shadow = false })
		local scale = Instance.new("UIScale")
		scale.Parent = pill
		local function paint()
			local on = selectedSize == n
			-- (unpicked pills stay readable over the bright stage)
			pill.BackgroundTransparency = if on then 0 else 0.3
			rim.Transparency = if on then 0 else 0.7
			l.TextTransparency = 0
			TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = if on then 1.06 else 1 }):Play()
		end
		table.insert(refreshChips, paint)
		paint()
		pill.Activated:Connect(function()
			UiKit.ripple(pill)
			pickSize(n)
		end)
		table.insert(out, pill)
	end
	return out
end

----------------------------------------------------------------------------------------------------
-- Main screen: logo, your duck on the podium, one big PLAY
----------------------------------------------------------------------------------------------------

local function onlinePill(parent: Instance, pos: UDim2, anchor: Vector2): Frame
	local pill = UiKit.frame(parent, UDim2.fromOffset(0, 40), pos, anchor, HC.Glass, HC.GlassTransparency)
	pill.AutomaticSize = Enum.AutomaticSize.X
	UiKit.corner(pill, UDim.new(0.5, 0))
	UiKit.borderStroke(pill, WHITE, 2, 0.6)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = pill
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 10)
	list.Parent = pill
	local dot = UiKit.frame(pill, UDim2.fromOffset(14, 14), UDim2.new(), nil, Color3.fromRGB(90, 240, 120))
	UiKit.corner(dot, UDim.new(0.5, 0))
	TweenService:Create(dot, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		BackgroundTransparency = 0.6,
	}):Play()
	local l = UiKit.label(pill, "", UiKit.BOLD, 20, WHITE)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, 40)
	l.TextWrapped = false
	table.insert(pillLabels, l)
	return pill
end

-- Shrink a group to fit short screens (phones): never below `floor`.
local function fitHeight(scale: UIScale, need: number, floor: number)
	local function fit()
		scale.Scale = math.clamp(stage.Size.Y.Offset / need, floor, 1)
	end
	fit()
	stage:GetPropertyChangedSignal("Size"):Connect(fit)
end

local function buildMain()
	local s = newScreen("Main", "Main", nil)
	local g = s.Group

	local logo = UiKit.logo(g, 1.05)
	logo.Position = UDim2.fromOffset(34, 12)
	local logoScale = Instance.new("UIScale")
	logoScale.Parent = logo
	fitHeight(logoScale, 660, 0.78)
	TweenService:Create(logo, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Position = UDim2.fromOffset(34, 4),
	}):Play()
	-- level bar, QUESTS / STREAK / DUCKS / BOARD, Golden Ball and champ chips (ProgressUi)
	ProgressUi.mountHome(g, stage)

	-- bottom-left stack: the one big action, two smaller ones above it, the live count on top.
	-- (your name is on the plate over your duck)
	local stack = UiKit.frame(g, UDim2.fromOffset(540, 300), UDim2.new(0, 44, 1, -36), Vector2.new(0, 1), nil, 1)
	local stackScale = Instance.new("UIScale")
	stackScale.Parent = stack
	fitHeight(stackScale, 720, 0.74)

	local play = UiKit.chunky(stack, "PLAY", UDim2.fromOffset(540, 136), HC.Gold, 80, {
		Sub = "VS BOTS  ·  CO-OP  ·  ONLINE",
		Shine = true,
		Depth = 10,
		Radius = UDim.new(0, 30),
	})
	play.Holder.AnchorPoint = Vector2.new(0, 1)
	play.Holder.Position = UDim2.fromScale(0, 1)
	play.Root.Activated:Connect(function()
		Audio.play("UiClick")
		goTo("Modes", 1)
	end)
	-- a slow "breathing" pulse so the eye lands on it
	local pulse = Instance.new("UIScale")
	pulse.Parent = play.Root
	TweenService:Create(pulse, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.025 }):Play()
	s.Focus = play.Root

	local how = UiKit.chunky(stack, "HOW TO PLAY", UDim2.fromOffset(262, 72), HC.Online, 24, { Icon = "📖", Depth = 7 })
	how.Holder.AnchorPoint = Vector2.new(0, 1)
	how.Holder.Position = UDim2.new(0, 0, 1, -156)
	how.Root.Activated:Connect(function()
		send("Tutorial", nil)
	end)
	local inv = UiKit.chunky(stack, "INVITE", UDim2.fromOffset(262, 72), PINK, 24, { Icon = "💌", Depth = 7 })
	inv.Holder.AnchorPoint = Vector2.new(0, 1)
	inv.Holder.Position = UDim2.new(0, 278, 1, -156)
	inv.Root.Activated:Connect(function()
		Home.inviteFriends()
	end)
	onlinePill(stack, UDim2.new(0, 4, 1, -244), Vector2.new(0, 1))

	-- under your duck: dress it up in the shop
	local dress = UiKit.chunky(g, "CUSTOMIZE", UDim2.fromOffset(250, 70), HC.Coop, 26, { Icon = "🎨", Depth = 7 })
	dress.Holder.AnchorPoint = Vector2.new(0.5, 1)
	local dressScale = Instance.new("UIScale")
	dressScale.Parent = dress.Holder
	fitHeight(dressScale, 720, 0.8)
	-- under the duck, but never closer than 40 px to PLAY on narrow screens
	local function placeDress(): UDim2
		local w = stage.Size.X.Offset
		local playRight = 44 + 540 * math.clamp(stage.Size.Y.Offset / 720, 0.74, 1) -- (same as the stack's fit)
		return UDim2.new(0, math.max(w * 0.66, playRight + 40 + 125), 1, -36)
	end
	dress.Holder.Position = placeDress()
	dress.Root.Activated:Connect(function()
		Audio.play("UiClick")
		ShopUi.open()
	end)

	local buttons = { play.Holder, how.Holder, inv.Holder, dress.Holder }
	local homes = {}
	for i, b in buttons do
		homes[i] = b.Position
	end
	stage:GetPropertyChangedSignal("Size"):Connect(function()
		homes[4] = placeDress()
		if current == "Main" then
			dress.Holder.Position = homes[4]
		end
	end)
	s.Enter = function()
		homes[4] = placeDress()
		-- buttons spring up from below, one after another
		for i, b in buttons do
			local home = homes[i]
			b.Position = home + UDim2.fromOffset(0, 120)
			TweenService:Create(b, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.05 * i), {
				Position = home,
			}):Play()
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Modes screen: four signs standing in the 3D pool. Each card is drawn on its sign (MenuStage), a
-- 3D prop pops out of the card's picture, and an invisible button sits over each sign on screen so
-- mouse, touch and gamepad selection all work like ordinary buttons.
----------------------------------------------------------------------------------------------------

type CardInfo = {
	Key: string,
	Prop: string, -- MenuStage prop: Bots, Coop, Online, Ranked
	Title: string,
	Sub: string,
	Badge: string,
	Colors: { Color3 },
	Soon: boolean?, -- not out yet: a COMING SOON ribbon and a lock instead of the arrow
}

local CARD_COUNT = 4
local signHits: { { Key: string, Hit: TextButton } } = {}

-- Lay out one card on its sign and make its on-screen button. Returns the button and the sub line.
local function modeCard(parent: Instance, index: number, info: CardInfo, onPick: () -> ()): (TextButton, TextLabel)
	local canvas = MenuStage.addSign(info.Key, index, CARD_COUNT, info.Colors, info.Prop)
	local face = UiKit.frame(canvas, UDim2.fromScale(1, 1), UDim2.new(), nil, WHITE)
	face.Name = "Face"
	-- the picture: a gradient with soft circles (the 3D prop floats in front of it)
	local art = UiKit.frame(face, UDim2.new(1, 0, 0, 236), UDim2.new(), nil, WHITE)
	art.ClipsDescendants = true
	UiKit.gradient(art, info.Colors[1], info.Colors[2])
	for _, c in { { 190, 0.82, 0.7 }, { 110, 0.12, 0.86 }, { 60, 0.18, 0.3 }, { 240, 0.5, 0.55 } } do
		local circle = UiKit.frame(art, UDim2.fromOffset(c[1], c[1]), UDim2.fromScale(c[2], c[3]), Vector2.new(0.5, 0.5), WHITE, if c[1] > 200 then 0.9 else 0.84)
		UiKit.corner(circle, UDim.new(0.5, 0))
	end
	-- (the tag sits at the bottom of the picture, under the prop, so the prop never hides it)
	local badge = UiKit.frame(art, UDim2.fromOffset(0, 34), UDim2.new(0.5, 0, 1, -8), Vector2.new(0.5, 1), WHITE, 0.05)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.ZIndex = 5
	UiKit.corner(badge, UDim.new(0.5, 0))
	local bp = Instance.new("UIPadding")
	bp.PaddingLeft = UDim.new(0, 14)
	bp.PaddingRight = UDim.new(0, 14)
	bp.Parent = badge
	local bl = UiKit.label(badge, info.Badge, UiKit.HEAVY, 22, UiKit.darken(info.Colors[2], 0.3)) -- (in a sized pill: no shadow)
	bl.AutomaticSize = Enum.AutomaticSize.X
	bl.Size = UDim2.fromScale(0, 1)
	bl.TextWrapped = false
	bl.ZIndex = 6
	badge.Size = UDim2.fromOffset(0, 38)
	-- a coloured band between the picture and the text
	local band = UiKit.frame(face, UDim2.new(1, 0, 0, 8), UDim2.fromOffset(0, 236), nil, info.Colors[2])
	band.ZIndex = 2

	local title = UiKit.label(face, info.Title, UiKit.LOGO, 42, HC.CardText)
	title.TextWrapped = false
	title.Size = UDim2.new(1, -36, 0, 50)
	title.Position = UDim2.fromOffset(18, 250)
	title.ZIndex = 3
	UiKit.fit(title, 42)
	UiKit.fx(title, "Display", {
		top = info.Colors[2]:Lerp(HC.CardText, 0.55),
		bottom = HC.CardText,
		thickness = 0,
		shadowColor = info.Colors[2],
		shadowTransparency = 0.75,
		shadowOffset = Vector2.new(0, 3),
	})
	-- (big text: on a tablet the whole sign shows at about 0.7 of its layout size)
	local sub = UiKit.label(face, info.Sub, UiKit.BOLD, 24, HC.SubText)
	sub.TextYAlignment = Enum.TextYAlignment.Top
	sub.Size = UDim2.new(1, -32, 0, 112)
	sub.Position = UDim2.fromOffset(16, 300)
	sub.ZIndex = 3
	if info.Soon then
		local ribbon = UiKit.frame(art, UDim2.new(1.6, 0, 0, 40), UDim2.fromScale(0.5, 0.86), Vector2.new(0.5, 0.5), Color3.fromRGB(255, 214, 60))
		ribbon.Rotation = -10
		ribbon.ZIndex = 7
		UiKit.gradient(ribbon, Color3.fromRGB(255, 232, 110), Color3.fromRGB(255, 170, 40))
		local rl = UiKit.label(ribbon, "COMING SOON", UiKit.LOGO, 26, WHITE)
		rl.TextWrapped = false
		rl.ZIndex = 8
		UiKit.fx(rl, "Title", { stroke = Color3.fromRGB(140, 70, 10), thickness = 2.5, shadowOffset = Vector2.new(0, 2) })
	end

	-- the on-screen button over the sign (placed every frame by placeSignHits)
	local hit = Instance.new("TextButton")
	hit.Name = info.Key .. "Sign"
	hit.AutoButtonColor = false
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromOffset(10, 10)
	hit.Visible = false
	hit.ZIndex = 3
	hit.Parent = parent
	local key = info.Key
	hit.MouseEnter:Connect(function()
		MenuStage.hoverSign(key, true)
	end)
	hit.MouseLeave:Connect(function()
		MenuStage.hoverSign(key, false)
	end)
	hit.SelectionGained:Connect(function()
		MenuStage.hoverSign(key, true)
	end)
	hit.SelectionLost:Connect(function()
		MenuStage.hoverSign(key, false)
	end)
	hit.MouseButton1Down:Connect(function()
		MenuStage.pressSign(key, true)
	end)
	hit.MouseButton1Up:Connect(function()
		MenuStage.pressSign(key, false)
	end)
	hit.Activated:Connect(function()
		MenuStage.pressSign(key, false)
		onPick()
	end)
	table.insert(signHits, { Key = key, Hit = hit })
	return hit, sub
end

-- Keep each sign's button over its sign (they move with the camera's glide and lean).
local modesSub: TextLabel? = nil -- the Modes title's lower line: the signs keep below it
local mainCover: GuiObject? = nil -- Main's level strip: the duck's head keeps below it

local function placeSignHits()
	local g = screens.Modes and screens.Modes.Group
	if not g then
		return
	end
	local onModes = current == "Modes"
	-- tell the stage how much of the top is covered: the Modes title, or Main's level/quests panel
	local cover: GuiObject? = nil
	if onModes then
		cover = modesSub
	elseif current == "Main" and screens.Main then
		if not mainCover or not mainCover.Parent then
			-- the level strip (not its whole transparent box), looked up once
			local strip = screens.Main.Group:FindFirstChild("MetaStrip", true)
			mainCover = if strip and strip:IsA("GuiObject") then strip else nil
		end
		cover = mainCover
	end
	local view = Workspace.CurrentCamera.ViewportSize
	if cover and view.Y > 0 and view.X > 0 then
		local bottom = cover.AbsolutePosition.Y + cover.AbsoluteSize.Y + GuiService:GetGuiInset().Y + 8
		if onModes then
			MenuStage.setTopInset(bottom / view.Y)
		else
			-- Main's panel only covers the duck when it reaches over it (phones): pass its sides too
			local x = cover.AbsolutePosition.X
			MenuStage.setTopInset(bottom / view.Y, x / view.X, (x + cover.AbsoluteSize.X) / view.X)
		end
	else
		MenuStage.setTopInset(0)
	end
	local layout = stage.Size.X.Offset
	local factor = if layout > 0 then stage.AbsoluteSize.X / layout else 1
	for _, h in signHits do
		local at: Vector2?, size: Vector2? = nil, nil
		if onModes then
			at, size = MenuStage.signRect(h.Key)
		end
		if at and size and factor > 0 then
			local local0 = (at - g.AbsolutePosition) / factor
			local pos = UDim2.fromOffset(math.floor(local0.X + 0.5), math.floor(local0.Y + 0.5))
			local sz = UDim2.fromOffset(math.floor(size.X / factor + 0.5), math.floor(size.Y / factor + 0.5))
			if h.Hit.Position ~= pos then
				h.Hit.Position = pos
			end
			if h.Hit.Size ~= sz then
				h.Hit.Size = sz
			end
			h.Hit.Visible = true
		else
			h.Hit.Visible = false
		end
	end
end

local function buildModes()
	local s = newScreen("Modes", "Modes", "Main")
	modesSub = header(s, "CHOOSE A MODE", "How do you want to play?")
	local g = s.Group
	local bots = modeCard(g, 1, {
		Key = "Bots",
		Prop = "Bots",
		Title = "VS BOTS",
		Sub = "1v1, 2v2 or 3v3. Easy, Medium or Hard.",
		Badge = "SOLO",
		Colors = HC.Bots,
	}, function()
		Audio.play("UiClick")
		goTo("Bots", 1)
	end)
	modeCard(g, 2, {
		Key = "Coop",
		Prop = "Coop",
		Title = "CO-OP",
		Sub = "Team up with friends against the bots.",
		Badge = "UP TO 3 FRIENDS",
		Colors = HC.Coop,
	}, function()
		Audio.play("UiClick")
		goTo("Coop", 1)
	end)
	local _, onlineSub = modeCard(g, 3, {
		Key = "Online",
		Prop = "Online",
		Title = "ONLINE",
		Sub = string.format("Real players. Bots after %d seconds if nobody's on.", Config.Online.SearchTime),
		Badge = "1V1 · 2V2 · 3V3",
		Colors = HC.Online,
	}, function()
		Audio.play("UiClick")
		goTo("Online", 1)
	end)
	table.insert(onlineLabels, onlineSub)
	-- RANKED (unlocked at a level; you or your squad vs bots set by your tier, every bot labelled)
	local function rankedUnlock(): number
		local Rk = (Config :: any).Ranked
		if type(Rk) == "table" and type(Rk.UnlockLevel) == "number" then
			return Rk.UnlockLevel
		end
		local sl = (SC :: any).RankedUnlockLevel
		return if type(sl) == "number" then sl else HC.Ranked.UnlockLevel
	end
	local function rankedOpen(): boolean
		local lv = player:GetAttribute("Level")
		return type(lv) == "number" and lv >= rankedUnlock()
	end
	local compHit: TextButton
	local compSub: TextLabel
	compHit, compSub = modeCard(g, 4, {
		Key = "Ranked",
		Prop = "Ranked",
		Title = "RANKED",
		Sub = "Climb from Puddle to Legend!",
		Badge = "RANKED",
		Colors = HC.Ranked.Colors,
		Soon = false,
	}, function()
		if rankedOpen() then
			send("PlayRanked", nil)
			return
		end
		Audio.play("UiClick")
		toast(string.format("Ranked unlocks at Level %d. Keep playing!", rankedUnlock()))
		MenuStage.nudgeSign("Ranked") -- a little "locked" wiggle
	end)
	local function refreshRanked()
		if rankedOpen() then
			local tier = player:GetAttribute("RankTier")
			local pts = player:GetAttribute("RankPoints")
			if type(tier) == "string" then
				compSub.Text = string.format("%s %s · %d pts. You + bots vs bots.", HC.Ranked.Icons[tier] or "🏆", tier, if type(pts) == "number" then pts else 0)
			else
				compSub.Text = "You + bots vs bots. Climb from Puddle to Legend!"
			end
		else
			compSub.Text = string.format("🔒 Unlocks at Level %d", rankedUnlock())
		end
	end
	compHit.Name = "RankedFace"
	for _, a in { "Level", "RankTier", "RankPoints" } do
		player:GetAttributeChangedSignal(a):Connect(refreshRanked)
	end
	refreshRanked()
	s.Focus = bots
	MenuStage.onAfterRender(placeSignHits)
end

----------------------------------------------------------------------------------------------------
-- Bots screen: pick a difficulty (the rival ducks rise on the podiums), then START
----------------------------------------------------------------------------------------------------

local startBotsSub: TextLabel? = nil

local function buildBots()
	local s = newScreen("Bots", "Difficulty", "Modes")
	local headerSub = header(s, "VS BOTS", "")
	local function paintHeader()
		local mates = selectedSize - 1
		headerSub.Text = if mates == 0
			then "Just you against 1 rival duck."
			else string.format("You and %d bot teammate%s against %d rival ducks.", mates, if mates == 1 then "" else "s", selectedSize)
	end
	table.insert(refreshChips, paintHeader)
	paintHeader()
	-- the left column shrinks to fit short screens
	local COL_H = 584
	local col = UiKit.frame(s.Group, UDim2.fromOffset(520, COL_H), UDim2.fromOffset(40, 128), nil, nil, 1)
	local colScale = Instance.new("UIScale")
	colScale.Parent = col
	local function fitCol()
		colScale.Scale = math.clamp((stage.Size.Y.Offset - 128 - 28) / COL_H, 0.6, 1)
	end
	fitCol()
	stage:GetPropertyChangedSignal("Size"):Connect(fitCol)
	local pick = UiKit.label(col, "PICK A DIFFICULTY", UiKit.HEAVY, 20, WHITE)
	pick.TextXAlignment = Enum.TextXAlignment.Left
	pick.TextTransparency = 0.15
	pick.Size = UDim2.fromOffset(400, 26)
	pick.Position = UDim2.fromOffset(6, 0)
	UiKit.fx(pick, "Small")
	local rows: { TextButton } = {}
	for i, name in Config.Difficulty.Order do
		table.insert(rows, difficultyRow(col, name, 34 + (i - 1) * 112))
	end
	-- match size: three pills under the difficulties
	local sizeY = 34 + 3 * 112
	sizePills(col, 0, sizeY)
	local start = UiKit.chunky(col, "START", UDim2.fromOffset(470, 124), HC.Gold, 64, {
		Sub = "",
		Shine = true,
		Depth = 10,
		Radius = UDim.new(0, 30),
	})
	start.Holder.Position = UDim2.fromOffset(0, sizeY + 52 + 22)
	start.Root.Activated:Connect(function()
		send("PlayBots", selected, selectedSize)
	end)
	startBotsSub = start.Sub
	local function paintSub()
		local sub = startBotsSub
		if sub then
			sub.Text = sizeText(selectedSize) .. " · " .. string.upper(selected) .. " BOTS"
		end
	end
	table.insert(refreshChips, paintSub)
	paintSub()
	s.Focus = rows[table.find(Config.Difficulty.Order, selected) or 2]
	s.Enter = function()
		for i, r in rows do
			local holder = r.Parent :: Frame
			local home = UDim2.fromOffset(0, 34 + (i - 1) * 112)
			holder.Position = home - UDim2.fromOffset(560, 0)
			TweenService:Create(holder, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.06 * i), {
				Position = home,
			}):Play()
		end
		s.Focus = rows[table.find(Config.Difficulty.Order, selected) or 2]
	end
end

----------------------------------------------------------------------------------------------------
-- Online screen: pick 1v1, 2v2 or 3v3 (the rival podiums show the size), then FIND MATCH. The server
-- looks for live players; bots fill the empty spots after Config.Online.SearchTime seconds.
----------------------------------------------------------------------------------------------------

local function buildOnline()
	local s = newScreen("Online", "Difficulty", "Modes")
	header(s, "ONLINE", "Pick a match size. Real players, live.")
	local COL_H = 34 + 3 * 112 + 12 + 124 + 56
	local col = UiKit.frame(s.Group, UDim2.fromOffset(520, COL_H), UDim2.fromOffset(40, 128), nil, nil, 1)
	local colScale = Instance.new("UIScale")
	colScale.Parent = col
	local function fitCol()
		colScale.Scale = math.clamp((stage.Size.Y.Offset - 128 - 28) / COL_H, 0.6, 1)
	end
	fitCol()
	stage:GetPropertyChangedSignal("Size"):Connect(fitCol)
	local pick = UiKit.label(col, "PICK A MATCH SIZE", UiKit.HEAVY, 20, WHITE)
	pick.TextXAlignment = Enum.TextXAlignment.Left
	pick.TextTransparency = 0.15
	pick.Size = UDim2.fromOffset(400, 26)
	pick.Position = UDim2.fromOffset(6, 0)
	UiKit.fx(pick, "Small")
	local rows: { TextButton } = {}
	for i, n in Config.Match.Sizes do
		table.insert(rows, sizeRow(col, n, 34 + (i - 1) * 112))
	end
	local find = UiKit.chunky(col, "FIND MATCH", UDim2.fromOffset(470, 124), HC.Gold, 58, {
		Sub = "",
		Shine = true,
		Depth = 10,
		Radius = UDim.new(0, 30),
	})
	find.Holder.Position = UDim2.fromOffset(0, 34 + 3 * 112 + 12)
	find.Root.Activated:Connect(function()
		send("PlayOnline", selectedSize)
	end)
	local findSub = find.Sub
	local function paintSub()
		if findSub then
			findSub.Text = string.format("%s · BOTS AFTER %d SECONDS", sizeText(selectedSize), Config.Online.SearchTime)
		end
	end
	table.insert(refreshChips, paintSub)
	paintSub()
	local note = UiKit.label(col, "Real players first. Bots fill any empty spots.", UiKit.BOLD, 20, WHITE)
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.Size = UDim2.fromOffset(470, 28)
	note.Position = UDim2.fromOffset(6, 34 + 3 * 112 + 12 + 124 + 20)
	UiKit.fx(note, "Label")
	local function sizeIndex(): number
		return table.find(Config.Match.Sizes, selectedSize) or #rows
	end
	s.Focus = rows[sizeIndex()]
	s.Enter = function()
		for i, r in rows do
			local holder = r.Parent :: Frame
			local home = UDim2.fromOffset(0, 34 + (i - 1) * 112)
			holder.Position = home - UDim2.fromOffset(560, 0)
			TweenService:Create(holder, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.06 * i), {
				Position = home,
			}):Play()
		end
		s.Focus = rows[sizeIndex()]
	end
end

----------------------------------------------------------------------------------------------------
-- Co-op screen: your squad on the podiums, a panel to invite people and start
----------------------------------------------------------------------------------------------------

local squadLooks: { MenuStage.Look? } = {}

local function botLook(): MenuStage.Look
	return { Color = HC.Stage.BotColor, Hat = "None", Finish = nil, Name = "BOT" }
end

local function buildCoop()
	local s = newScreen("Coop", "Squad", "Modes")
	header(s, "CO-OP", "Team up with up to 2 friends against the bots.")
	local panel = UiKit.frame(s.Group, UDim2.fromOffset(460, 540), UDim2.new(1, -40, 0, 136), Vector2.new(1, 0), HC.Glass, HC.GlassTransparency)
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	local function fitPanel()
		panelScale.Scale = math.clamp((stage.Size.Y.Offset - 136 - 20) / 540, 0.6, 1)
	end
	fitPanel()
	stage:GetPropertyChangedSignal("Size"):Connect(fitPanel)
	UiKit.corner(panel, UDim.new(0, 28))
	UiKit.borderStroke(panel, WHITE, 2, 0.55)

	local squadTitle = UiKit.label(panel, "YOUR SQUAD", UiKit.LOGO, 32, WHITE)
	squadTitle.TextXAlignment = Enum.TextXAlignment.Left
	squadTitle.Size = UDim2.new(1, -48, 0, 40)
	squadTitle.Position = UDim2.fromOffset(24, 14)
	UiKit.fx(squadTitle, "Title", { thickness = 3 })
	local squadCount = UiKit.label(panel, "", UiKit.HEAVY, 22, WHITE)
	squadCount.TextXAlignment = Enum.TextXAlignment.Right
	squadCount.Size = UDim2.fromOffset(160, 40)
	squadCount.Position = UDim2.new(1, -184, 0, 14)
	UiKit.fx(squadCount, "Display")

	local hereTitle = UiKit.label(panel, "PEOPLE HERE", UiKit.HEAVY, 22, WHITE)
	hereTitle.TextXAlignment = Enum.TextXAlignment.Left
	hereTitle.TextTransparency = 0.2
	hereTitle.Size = UDim2.new(1, -48, 0, 22)
	hereTitle.Position = UDim2.fromOffset(26, 60)
	UiKit.fx(hereTitle, "Small")
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -48, 0, 150)
	list.Position = UDim2.fromOffset(24, 86)
	list.BackgroundColor3 = Color3.new()
	list.BackgroundTransparency = 0.75
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = WHITE
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	UiKit.corner(list, UDim.new(0, 16))
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 6)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = list
	local lp = Instance.new("UIPadding")
	lp.PaddingTop = UDim.new(0, 8)
	lp.PaddingBottom = UDim.new(0, 8)
	lp.PaddingLeft = UDim.new(0, 8)
	lp.PaddingRight = UDim.new(0, 12)
	lp.Parent = list

	local friends = UiKit.chunky(panel, "INVITE ROBLOX FRIENDS", UDim2.new(1, -48, 0, 62), PINK, 22, { Icon = "💌", Depth = 6 })
	friends.Holder.Position = UDim2.fromOffset(24, 250)
	friends.Root.Activated:Connect(function()
		Home.inviteFriends()
	end)

	local diffTitle = UiKit.label(panel, "DIFFICULTY", UiKit.HEAVY, 22, WHITE)
	diffTitle.TextXAlignment = Enum.TextXAlignment.Left
	diffTitle.TextTransparency = 0.2
	diffTitle.Size = UDim2.new(1, -48, 0, 22)
	diffTitle.Position = UDim2.fromOffset(26, 326)
	UiKit.fx(diffTitle, "Small")
	local pills = difficultyPills(panel, 352)

	local start = UiKit.chunky(panel, "START CO-OP", UDim2.new(1, -48, 0, 100), HC.Coop, 44, { Sub = "", Shine = true, Depth = 9 })
	start.Holder.AnchorPoint = Vector2.new(0, 1)
	start.Holder.Position = UDim2.new(0, 24, 1, -20)
	start.Root.Activated:Connect(function()
		send("StartCoop", selected)
	end)
	local function paintSub()
		local sub = start.Sub
		if sub then
			sub.Text = "VS " .. string.upper(selected) .. " BOTS"
		end
	end
	table.insert(refreshChips, paintSub)
	paintSub()
	local waiting = UiKit.label(panel, "", UiKit.BOLD, 20, WHITE)
	waiting.Size = UDim2.new(1, -48, 0, 40)
	waiting.Position = UDim2.new(0, 24, 1, -128)
	UiKit.fx(waiting, "Label")
	local leave = UiKit.chunky(panel, "LEAVE SQUAD", UDim2.new(1, -48, 0, 70), SLATE, 26, { Depth = 6 })
	leave.Holder.AnchorPoint = Vector2.new(0, 1)
	leave.Holder.Position = UDim2.new(0, 24, 1, -24)
	leave.Root.Activated:Connect(function()
		send("SquadLeave", nil)
	end)

	refreshCoop = function()
		coopToken += 1
		local token = coopToken
		for _, c in list:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local hostId = player:GetAttribute("SquadHost")
		local leaderId = if type(hostId) == "number" and hostId ~= 0 then hostId else player.UserId
		local mine: { Player } = {}
		for _, p in Players:GetPlayers() do
			local h = p:GetAttribute("SquadHost")
			if p.UserId == leaderId or (type(h) == "number" and h == leaderId and h ~= 0) then
				table.insert(mine, p)
			end
		end
		table.sort(mine, function(a, b)
			return (a.UserId == leaderId and 0 or 1) < (b.UserId == leaderId and 0 or 1)
		end)
		-- the squad on the podiums: leader in the middle, empty spots are bots
		squadLooks = {}
		for i = 1, SC.SquadMax do
			local p = mine[i]
			squadLooks[i] = if p then MenuStage.lookFor(p) else botLook()
		end
		squadCount.Text = string.format("%d / %d", #mine, SC.SquadMax)
		local amLeader = leaderId == player.UserId
		local others = 0
		for _, p in Players:GetPlayers() do
			if p ~= player and not table.find(mine, p) then
				others += 1
				local row = UiKit.frame(list, UDim2.new(1, 0, 0, 52), UDim2.new(), nil, WHITE, 0.88)
				UiKit.corner(row, UDim.new(0, 12))
				local img = avatar(row, p.UserId, 40)
				img.Position = UDim2.fromOffset(6, 6)
				-- friendship is a web call: cached, looked up in the background, then a redraw
				local cachedFriend = friendCache[p.UserId]
				local isFriend = cachedFriend == true
				if cachedFriend == nil then
					friendCache[p.UserId] = false
					local uid = p.UserId
					task.spawn(function()
						local ok, yes = pcall(function()
							return player:IsFriendsWith(uid)
						end)
						if not ok then
							friendCache[uid] = nil -- ask again next time
						elseif yes then
							friendCache[uid] = true
							if token == coopToken and current == "Coop" then
								refreshCoop()
							end
						end
					end)
				end
				local n = UiKit.label(row, p.DisplayName .. (if isFriend then "  ⭐" else ""), UiKit.BOLD, 20, WHITE)
				n.TextXAlignment = Enum.TextXAlignment.Left
				n.Size = UDim2.new(1, -180, 1, 0)
				n.Position = UDim2.fromOffset(56, 0)
				UiKit.fit(n, 20)
				row.LayoutOrder = if isFriend then 0 else 1
				local busy = type(p:GetAttribute("SquadHost")) == "number" and p:GetAttribute("SquadHost") ~= 0
				if amLeader and #mine < SC.SquadMax and not busy then
					local uid = p.UserId
					local inv = UiKit.button(row, if sentTo[uid] then "Sent!" else "Invite", UDim2.fromOffset(110, 40), UDim2.new(1, -6, 0.5, 0), HC.Coop, 20)
					inv.Root.AnchorPoint = Vector2.new(1, 0.5)
					inv.Root.Activated:Connect(function()
						send("SquadInvite", uid)
						sentTo[uid] = true
						inv.Title.Text = "Sent!"
					end)
				elseif busy then
					local tag = UiKit.label(row, "In a squad", UiKit.BOLD, 21, WHITE)
					tag.TextTransparency = 0.3
					tag.Size = UDim2.new(0, 110, 1, 0)
					tag.Position = UDim2.new(1, -116, 0, 0)
				end
			end
		end
		if others == 0 then
			local none = UiKit.label(list, "Nobody else is here yet. Invite your Roblox friends!", UiKit.BOLD, 21, WHITE)
			none.TextTransparency = 0.2
			none.Size = UDim2.new(1, 0, 0, 120)
		end
		start.Holder.Visible = amLeader
		leave.Holder.Visible = not amLeader
		waiting.Visible = not amLeader
		-- only the leader picks the difficulty
		for _, pill in pills do
			pill.Visible = amLeader
		end
		diffTitle.Visible = amLeader
		if not amLeader then
			local leader = Players:GetPlayerByUserId(leaderId)
			waiting.Text = "Waiting for " .. (if leader then leader.DisplayName else "the leader") .. " to start"
		end
		start.Title.Text = if #mine > 1 then "START CO-OP" else "START (JUST ME)"
		if current == "Coop" then
			stageForScreen()
		end
	end
	s.Focus = start.Root
	s.Enter = function()
		table.clear(sentTo)
		refreshCoop()
		panel.Position = UDim2.new(1, 480, 0, 136)
		TweenService:Create(panel, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(1, -40, 0, 136),
		}):Play()
		local amLeader = start.Holder.Visible
		s.Focus = if amLeader then start.Root else leave.Root
	end
end

-- Put the right ducks on the podiums for the screen we're on.
stageForScreen = function()
	if not MenuStage.isShown() then
		return
	end
	local function rivals(mystery: boolean?): { MenuStage.Look? }
		local out: { MenuStage.Look? } = {}
		for i, r in HC.Rivals[selected] or HC.Rivals.Medium do
			-- (Online: the rivals are whoever turns up, so they go unnamed)
			out[i] = MenuStage.look(r.Color, r.Hat, if mystery then "?" else r.Name)
		end
		return out
	end
	local screen = current
	MenuStage.setSignsUp(screen == "Modes")
	local left = backdropLeft
	if left then
		-- (the Modes signs fill the whole width: no dark left edge over them)
		TweenService:Create(left, TweenInfo.new(0.4), { BackgroundTransparency = if screen == "Modes" then 1 else 0 }):Play()
	end
	if screen == "Modes" then
		MenuStage.clearPodiums()
	elseif screen == "Bots" then
		MenuStage.setLineup(rivals(), "", selectedSize)
	elseif screen == "Online" then
		MenuStage.setLineup(rivals(true), "?", selectedSize)
	elseif screen == "Coop" then
		if #squadLooks == 0 then
			refreshCoop()
		end
		MenuStage.setLineup(squadLooks, "BOT")
	else
		MenuStage.setHero(MenuStage.lookFor(player))
	end
end

local function hideScreens()
	screenToken += 1
	current = nil
	for _, s in screens do
		s.Group.Visible = false
	end
end

local function buildHome()
	homeRoot = UiKit.frame(stage, UDim2.fromScale(1, 1), UDim2.new(), nil, NAVY, 1)
	homeRoot.Name = "HomeRoot"
	homeRoot.Visible = false
	-- soft dark edges (left and bottom) so white text reads over the bright stage. They live in their
	-- own full-screen gui (no safe-area insets), so they fade out to the real screen edges.
	backdrop = Instance.new("ScreenGui")
	backdrop.Name = "HomeBackdrop"
	backdrop.ResetOnSpawn = false
	backdrop.ScreenInsets = Enum.ScreenInsets.None
	backdrop.DisplayOrder = 5
	backdrop.Enabled = false
	local left = UiKit.frame(backdrop, UDim2.fromScale(0.55, 1), UDim2.new(), nil, NAVY, 0)
	backdropLeft = left
	local lg = Instance.new("UIGradient")
	lg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.5, 0.82),
		NumberSequenceKeypoint.new(1, 1),
	})
	lg.Parent = left
	local bottom = UiKit.frame(backdrop, UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 1), Vector2.new(0, 1), NAVY, 0)
	local bg = Instance.new("UIGradient")
	bg.Rotation = -90
	bg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	bg.Parent = bottom
	backdrop.Parent = playerGui
	buildMain()
	buildModes()
	buildBots()
	buildOnline()
	buildCoop()
end

----------------------------------------------------------------------------------------------------
-- Welcome card (first join)
----------------------------------------------------------------------------------------------------

local function buildWelcome()
	local shade = UiKit.frame(homeRoot, UDim2.fromScale(1, 1), UDim2.new(), nil, NAVY, 0.4)
	shade.Name = "Welcome"
	shade.Visible = false
	shade.Active = true
	shade.ZIndex = 20
	welcomeCard = shade
	local card = UiKit.frame(shade, UDim2.fromOffset(680, 440), UDim2.fromScale(0.5, 0.52), Vector2.new(0.5, 0.5), HC.Card)
	card.ZIndex = 20
	UiKit.corner(card, UDim.new(0, 30))
	UiKit.borderStroke(card, WHITE, 5)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local band = UiKit.frame(card, UDim2.new(1, 0, 0, 150), UDim2.new(), nil, WHITE)
	band.ZIndex = 20
	UiKit.corner(band, UDim.new(0, 30))
	UiKit.gradient(band, Color3.fromRGB(130, 210, 255), Color3.fromRGB(40, 190, 200))
	local sq = UiKit.frame(band, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 1, -30), nil, Color3.fromRGB(40, 190, 200))
	sq.ZIndex = 20
	local duck = UiKit.label(band, "🦆", UiKit.BOLD, 96, WHITE)
	duck.TextWrapped = false
	duck.ZIndex = 21
	TweenService:Create(duck, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Rotation = 10,
	}):Play()
	local t = UiKit.label(card, "Welcome to Duckball!", UiKit.LOGO, 46, HC.CardText)
	t.Size = UDim2.new(1, -40, 0, 56)
	t.Position = UDim2.fromOffset(20, 162)
	t.ZIndex = 20
	UiKit.fit(t, 46)
	UiKit.fx(t, "Display", { top = Color3.fromRGB(40, 110, 200), bottom = HC.CardText, thickness = 0, shadowTransparency = 0.8, shadowOffset = Vector2.new(0, 3) })
	local s = UiKit.label(card, "Let's learn to play. It only takes a minute!", UiKit.BOLD, 26, HC.SubText)
	s.Size = UDim2.new(1, -40, 0, 36)
	s.Position = UDim2.fromOffset(20, 220)
	s.ZIndex = 20
	local go = UiKit.chunky(card, "LET'S GO!", UDim2.fromOffset(340, 86), HC.Gold, 44, { Shine = true, Depth = 8 })
	go.Holder.AnchorPoint = Vector2.new(0.5, 0)
	go.Holder.Position = UDim2.new(0.5, 0, 0, 266)
	go.Holder.ZIndex = 20
	local count = UiKit.label(card, "", UiKit.MEDIUM, 19, HC.SubText)
	count.Size = UDim2.new(1, 0, 0, 24)
	count.Position = UDim2.fromOffset(0, 360)
	count.ZIndex = 20
	local skip = Instance.new("TextButton")
	skip.Text = "Skip the tutorial"
	skip.FontFace = UiKit.BOLD
	skip.TextSize = 19
	skip.TextColor3 = HC.SubText
	skip.BackgroundTransparency = 1
	skip.Size = UDim2.fromOffset(300, 48) -- a 44 pt tap target at the phone scale floor (was 220 x 30)
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.new(0.5, 0, 1, -2)
	skip.ZIndex = 20
	skip.Parent = card

	local function close()
		welcomeToken += 1
		shade.Visible = false
	end
	go.Root.Activated:Connect(function()
		close()
		send("Tutorial", nil)
	end)
	skip.Activated:Connect(function()
		close()
		send("SkipTutorial", nil)
	end)
	Home._showWelcome = function()
		welcomeToken += 1
		local token = welcomeToken
		shade.Visible = true
		UiKit.popIn(scale)
		if lastInputIsGamepad() then
			GuiService.SelectedObject = go.Root
		end
		task.spawn(function()
			for n = SC.WelcomeAutoStart, 1, -1 do
				if token ~= welcomeToken then
					return
				end
				count.Text = string.format("Starting by itself in %d...", n)
				task.wait(1)
			end
			if token == welcomeToken and shade.Visible then
				close()
				send("Tutorial", nil)
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- Squad invite card
----------------------------------------------------------------------------------------------------

local inviteCard: Frame
local inviteText: TextLabel
local inviteLeader = 0
local inviteToken = 0

local function buildInvite()
	inviteCard = UiKit.frame(overlayStage, UDim2.fromOffset(560, 150), UDim2.new(0.5, 0, 0, 120), Vector2.new(0.5, 0), WHITE)
	inviteCard.Visible = false
	UiKit.corner(inviteCard, UDim.new(0, 22))
	UiKit.borderStroke(inviteCard, HC.Coop[2], 4)
	local s = Instance.new("UIScale")
	s.Parent = inviteCard
	inviteText = UiKit.label(inviteCard, "", UiKit.HEAVY, 24, HC.CardText)
	inviteText.Size = UDim2.new(1, -40, 0, 66)
	inviteText.Position = UDim2.fromOffset(20, 8)
	local join = UiKit.button(inviteCard, "Join squad", UDim2.fromOffset(220, 54), UDim2.new(0.5, -10, 1, -14), HC.Coop, 24)
	join.Root.AnchorPoint = Vector2.new(1, 1)
	local no = UiKit.button(inviteCard, "No thanks", UDim2.fromOffset(200, 54), UDim2.new(0.5, 10, 1, -14), HC.Neutral, 22)
	no.Root.AnchorPoint = Vector2.new(0, 1)
	join.Root.Activated:Connect(function()
		inviteCard.Visible = false
		send("SquadAccept", inviteLeader)
		if homeRoot.Visible then
			goTo("Coop", 1)
		end
	end)
	no.Root.Activated:Connect(function()
		inviteCard.Visible = false
		send("SquadDecline", inviteLeader)
	end)
	Home._showInvite = function(leaderId: number, name: string)
		inviteToken += 1
		local token = inviteToken
		inviteLeader = leaderId
		inviteText.Text = name .. " invited you to their co-op squad!"
		inviteCard.Visible = true
		UiKit.popIn(s)
		Audio.play("UiInvite")
		task.delay(SC.InviteExpiry, function()
			if token == inviteToken then
				inviteCard.Visible = false
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- In-match menu
----------------------------------------------------------------------------------------------------

local function buildMenu()
	menuButton = Instance.new("TextButton")
	menuButton.Name = "MenuButton"
	menuButton.Text = "☰  MENU"
	menuButton.FontFace = UiKit.HEAVY
	menuButton.TextSize = 20
	menuButton.TextColor3 = NAVY
	menuButton.BackgroundColor3 = WHITE
	menuButton.BackgroundTransparency = 0.08
	menuButton.Size = UDim2.fromOffset(132, 44)
	menuButton.Position = UDim2.fromOffset(24, 200)
	menuButton.Visible = false
	menuButton.Parent = overlayStage
	UiKit.corner(menuButton, UDim.new(0.5, 0))
	UiKit.borderStroke(menuButton, NAVY, 2, 0.5)
	local cardTop = 254
	if Input.Touch then
		-- a thumb-sized button in the upper left, clear of the thumbstick's start area
		local tap = Config.Hud.TapMin
		menuButton.Size = UDim2.fromOffset(math.max(150, tap), tap)
		menuButton.Position = UDim2.fromOffset(24, Config.Social.TouchTop - tap - 14)
		cardTop = Config.Social.TouchTop - 4
		-- the Quack / Chat buttons live in their own gui with its own scale and insets: keep MENU
		-- just above them on screen, whatever the device (they used to overlap on tablets)
		local home = menuButton.Position
		task.spawn(function()
			while menuButton.Parent do
				task.wait(0.5)
				if menuButton.Visible then
					local social = playerGui:FindFirstChild("Social")
					local col = if social then social:FindFirstChild("Buttons") else nil
					local layout = overlayStage.Size.X.Offset
					local factor = if layout > 0 then overlayStage.AbsoluteSize.X / layout else 1
					if col and col:IsA("GuiObject") and factor > 0 then
						local top = (col.AbsolutePosition.Y - overlayStage.AbsolutePosition.Y) / factor
						local y = math.floor(math.min(home.Y.Offset, top - menuButton.Size.Y.Offset - 12))
						if menuButton.Position.Y.Offset ~= y then
							menuButton.Position = UDim2.fromOffset(home.X.Offset, math.max(8, y))
						end
					end
				end
			end
		end)
	end

	menuCard = UiKit.frame(overlayStage, UDim2.fromOffset(300, 236), UDim2.fromOffset(24, cardTop), nil, WHITE)
	menuCard.Visible = false
	UiKit.corner(menuCard, UDim.new(0, 20))
	UiKit.borderStroke(menuCard, NAVY, 2, 0.4)
	local scale = Instance.new("UIScale")
	scale.Parent = menuCard
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 12)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = menuCard
	local resume = UiKit.button(menuCard, "Resume", UDim2.fromOffset(250, 54), UDim2.new(), HC.Coop, 24)
	resume.Root.LayoutOrder = 1
	local home = UiKit.button(menuCard, "🏠 Back to home", UDim2.fromOffset(250, 54), UDim2.new(), HC.Online, 24)
	home.Root.LayoutOrder = 2
	local how = UiKit.button(menuCard, "📖 How to play", UDim2.fromOffset(250, 54), UDim2.new(), HC.Neutral, 24)
	how.Root.LayoutOrder = 3

	local function toggle(on: boolean)
		menuCard.Visible = on
		if on then
			UiKit.popIn(scale)
			if lastInputIsGamepad() then
				GuiService.SelectedObject = resume.Root
			end
		else
			GuiService.SelectedObject = nil
		end
	end
	Home._toggleMenu = toggle
	menuButton.Activated:Connect(function()
		Audio.play("UiClick")
		toggle(not menuCard.Visible)
	end)
	resume.Root.Activated:Connect(function()
		toggle(false)
	end)
	home.Root.Activated:Connect(function()
		toggle(false)
		send("Home", nil)
	end)
	how.Root.Activated:Connect(function()
		toggle(false)
		send("Tutorial", nil)
	end)
end

----------------------------------------------------------------------------------------------------
-- Visibility
----------------------------------------------------------------------------------------------------

local function setGuiEnabled(name: string, on: boolean)
	local g = playerGui:FindFirstChild(name)
	if g and g:IsA("ScreenGui") then
		g.Enabled = on
	end
end

local function tutorialMine(): boolean
	local t = tutorialInfo
	return t ~= nil and t:GetAttribute("Active") == true and t:GetAttribute("Player") == player.UserId
end

local function refresh()
	local ready = attrBool(player, "Ready")
	local inMatch = attrBool(player, "InMatch")
	local kind = session:GetAttribute("Kind")
	-- a Studio server that switched mode in place still shows home to anyone without a duck
	local reservedServer = session:GetAttribute("Reserved") == true
	local showHome = ready
		and (kind == "Online" or (not reservedServer and kind ~= "Tutorial"))
		and not inMatch
		and loading == nil
	local wasShown = homeRoot.Visible
	homeRoot.Visible = showHome
	backdrop.Enabled = showHome
	if showHome and not wasShown then
		MenuStage.show()
		goTo("Main", 1, true)
	elseif not showHome and wasShown then
		hideScreens()
		MenuStage.hide()
	end
	if not showHome or player:GetAttribute("TutorialDone") == true then
		-- (a profile that loaded late can mark the tutorial done while the welcome card counts down)
		welcomeToken += 1
		welcomeCard.Visible = false
	end
	if not showHome then
		GuiService.SelectedObject = nil
		welcomeToken += 1
		welcomeCard.Visible = false
	end
	-- the match HUD and touch buttons only while we have a duck
	setGuiEnabled("Hud", inMatch)
	setGuiEnabled("TouchControls", inMatch)
	local tutorial = tutorialMine()
	-- the goal moment and replay keep the screen clear (the REPLAY badge, the skip pill)
	local st = matchInfo and matchInfo:GetAttribute("State")
	menuButton.Visible = inMatch and not tutorial and st ~= "Replay" and st ~= "Goal"
	if not menuButton.Visible then
		menuCard.Visible = false
	end
	if showHome then
		refreshOnlineCount()
		if current == "Coop" then
			refreshCoop()
		end
		if not welcomeShown and player:GetAttribute("TutorialDone") == false then
			welcomeShown = true
			local show = Home._showWelcome
			if show then
				show()
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Roblox friend invites
----------------------------------------------------------------------------------------------------

function Home.inviteFriends()
	Audio.play("UiClick")
	task.spawn(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if not ok or not can then
			toast("Invites aren't available here right now")
			return
		end
		local options = Instance.new("ExperienceInviteOptions")
		options.PromptMessage = "Come play Duckball with me!"
		local host = player:GetAttribute("SquadHost")
		if host == 0 or host == player.UserId then
			-- friends who join from this invite get offered our squad
			options.LaunchData = "squad:" .. tostring(player.UserId)
		end
		local shown = pcall(function()
			SocialService:PromptGameInvite(player, options)
		end)
		if not shown then
			toast("Couldn't open the invite window")
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Start
----------------------------------------------------------------------------------------------------

local function onNotice(kind: unknown, a: unknown, b: unknown)
	if kind == "Toast" and type(a) == "string" then
		toast(a)
	elseif kind == "SquadInvite" and type(a) == "number" and type(b) == "string" then
		local show = Home._showInvite
		if show then
			show(a, b)
		end
	elseif kind == "Teleport" and type(a) == "string" then
		-- Ranked sends a who-plays-whom line, an online match its size; others send the difficulty key
		showLoading(a, if (a == "Ranked" or a == "OnlineMatch") and type(b) == "string" then b else nil)
		refresh()
	elseif kind == "TeleportFailed" then
		hideLoading()
		refresh()
	elseif kind == "Arrived" and type(a) == "string" then
		-- a Studio server switched mode in place: a short card hides the jump
		showLoading(a)
		task.delay(1.2, function()
			hideLoading()
			refresh()
		end)
	end
end

function Home.start()
	lobby = Net.get(Net.ToServer.Lobby)
	session = ReplicatedStorage:WaitForChild("Session") :: Configuration
	task.spawn(function()
		local m = ReplicatedStorage:WaitForChild("Match", 30)
		if m and m:IsA("Configuration") then
			matchInfo = m
			m:GetAttributeChangedSignal("State"):Connect(function()
				local st = m:GetAttribute("State")
				-- only Goal / Replay edges change the MENU button
				if st == "Goal" or st == "Replay" or menuButton.Visible == false then
					refresh()
				end
			end)
		end
	end)
	local saved = player:GetAttribute("Difficulty")
	if type(saved) == "string" and (Config.Difficulty :: any)[saved] then
		selected = saved
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "Home"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- below Roblox's top-bar buttons
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6 -- under the shop (7), so the SHOP button and panel open over home
	stage = UiKit.stage(gui)
	buildHome()
	buildWelcome()
	gui.Parent = playerGui

	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "HomeOverlay"
	overlayGui.ResetOnSpawn = false
	overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	overlayGui.DisplayOrder = 8 -- toasts and invites over the shop too
	overlayStage = UiKit.stage(overlayGui)
	toastList = UiKit.frame(overlayStage, UDim2.new(1, 0, 0, 200), UDim2.new(0.5, 0, 0, 280), Vector2.new(0.5, 0), nil, 1)
	local tl = Instance.new("UIListLayout")
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tl.Padding = UDim.new(0, 8)
	tl.Parent = toastList
	buildInvite()
	buildMenu()
	overlayGui.Parent = playerGui

	Net.get(Net.ToClient.Notice).OnClientEvent:Connect(onNotice)
	for _, name in { "Ready", "InMatch", "TutorialDone", "SquadHost" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	player:GetAttributeChangedSignal("Difficulty"):Connect(function()
		local d = player:GetAttribute("Difficulty")
		if type(d) == "string" and (Config.Difficulty :: any)[d] then
			selected = d
			for _, f in refreshChips do
				f()
			end
		end
	end)
	session:GetAttributeChangedSignal("Kind"):Connect(refresh)
	-- your own hat and colour show on the podium (and in the co-op lineup) as you equip them
	MenuStage.watchEquips(function()
		if current == "Coop" then
			refreshCoop()
		else
			stageForScreen()
		end
	end)
	local function watchPlayer(p: Player)
		p:GetAttributeChangedSignal("InMatch"):Connect(refresh)
		p:GetAttributeChangedSignal("SquadHost"):Connect(refresh)
		-- a squadmate changing hats shows on their podium
		for _, name in { "EquipHat", "EquipColor" } do
			p:GetAttributeChangedSignal(name):Connect(function()
				if current == "Coop" then
					refreshCoop()
				end
			end)
		end
	end
	for _, p in Players:GetPlayers() do
		if p ~= player then
			watchPlayer(p)
		end
	end
	Players.PlayerAdded:Connect(function(p)
		watchPlayer(p)
		refresh()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	task.spawn(function()
		local t = ReplicatedStorage:WaitForChild("Tutorial", 30)
		if t and t:IsA("Configuration") then
			tutorialInfo = t
			t:GetAttributeChangedSignal("Active"):Connect(refresh)
			refresh()
		end
	end)
	UserInputService.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
			MenuStage.releaseSigns()
		end
	end)
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		local sel = GuiService.SelectedObject
		local onHome = sel ~= nil and sel:IsDescendantOf(homeRoot)
		if processed and not (onHome and io.KeyCode == Enum.KeyCode.ButtonB) then
			return
		end
		if table.find(HC.BackKeys, io.KeyCode) and homeRoot.Visible and not welcomeCard.Visible then
			goBack()
			return
		end
		-- tap or click your duck on the home screen: it hops, spins and quacks
		local tap = io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch
		if tap and not processed and current == "Main" and homeRoot.Visible and not welcomeCard.Visible then
			if MenuStage.poke(Vector2.new(io.Position.X, io.Position.Y)) then
				Audio.play("Quack")
			end
			return
		end
		if (io.KeyCode == HC.MenuKey or io.KeyCode == Enum.KeyCode.ButtonStart) and menuButton.Visible then
			local toggle = Home._toggleMenu
			if toggle then
				toggle(not menuCard.Visible)
			end
		end
	end)
	refresh()
	-- wave 2 screens: meta panels and cards, then the results screen
	task.spawn(function()
		ProgressUi.start()
		Results.start()
	end)
end

return Home
