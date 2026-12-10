--!strict
-- The home screen and everything around it (docs/TUTORIAL_HOME_PLAN.md):
--   * home: logo, Play vs bots / Co-op / Play online cards, How to play, Invite friends; over the
--     stadium fly-over (CameraRig's overview while we have no duck)
--   * the bots panel (Easy / Medium / Hard) and the co-op panel (squad, people here, Roblox invites)
--   * the first-join welcome card that starts the tutorial
--   * squad invite cards, toasts, the loading card through teleports
--   * the in-match Menu button (Back to home, How to play)
-- Shows server state only (Player attributes Ready, TutorialDone, InMatch, SquadHost, Difficulty;
-- ReplicatedStorage.Session Kind) and sends requests on the Lobby remote; the server decides.
local GuiService = game:GetService("GuiService")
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
local LoadingCard = require(ReplicatedFirst:WaitForChild("Boot"):WaitForChild("LoadingCard"))

local HC = Config.Home
local SC = Config.Session
local WHITE = UiKit.WHITE
local NAVY = HC.Navy
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local Home = {}

-- filled in by the builders below
Home._openBots = nil :: (() -> ())?
Home._openCoop = nil :: (() -> ())?
Home._showWelcome = nil :: (() -> ())?
Home._showInvite = nil :: ((number, string) -> ())?
Home._toggleMenu = nil :: ((boolean) -> ())?

local lobby: RemoteEvent
local session: Configuration
local tutorialInfo: Configuration? = nil
local gui: ScreenGui
local stage: Frame
local homeRoot: Frame
local overlayGui: ScreenGui
local overlayStage: Frame
local toastList: Frame
local menuButton: TextButton
local menuCard: Frame
local botsPanel: Frame
local coopPanel: Frame
local welcomeCard: Frame
local onlineCount: TextLabel
local selected = SC.DefaultDifficulty
local welcomeShown = false
local welcomeToken = 0
local loading: ScreenGui? = nil
local refreshCoop: () -> () = function() end
local refreshChips: { () -> () } = {}

local function send(action: string, arg: unknown?)
	Audio.play("UiClick")
	lobby:FireServer(action, arg)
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
}

local function showLoading(kind: string)
	local current = loading
	if current and current.Parent then
		return
	end
	local card = LoadingCard.build(MESSAGES[kind] or "Getting the pool ready")
	card.Parent = playerGui
	LoadingCard.animate(card)
	loading = card
	-- the same card stays up while the next server loads
	pcall(function()
		TeleportService:SetTeleportGui(LoadingCard.build(MESSAGES[kind] or "Getting the pool ready"))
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
-- Difficulty chips
----------------------------------------------------------------------------------------------------

local function chipRow(parent: Instance, y: number, width: number, height: number, showBlurb: boolean): Frame
	local row = UiKit.frame(parent, UDim2.new(1, -60, 0, height), UDim2.new(0.5, 0, 0, y), Vector2.new(0.5, 0), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 16)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	for i, name in Config.Difficulty.Order do
		local color = (HC.Chip :: any)[name] :: Color3
		local chip = Instance.new("TextButton")
		chip.Name = name
		chip.LayoutOrder = i
		chip.AutoButtonColor = false
		chip.Text = ""
		chip.Size = UDim2.fromOffset(width, height)
		chip.BackgroundColor3 = WHITE
		chip.BorderSizePixel = 0
		chip.Parent = row
		UiKit.corner(chip, UDim.new(0, 18))
		local rim = UiKit.borderStroke(chip, color, 3)
		local band = UiKit.frame(chip, UDim2.new(1, 0, 0, if showBlurb then 46 else height), UDim2.new(), nil, color)
		UiKit.corner(band, UDim.new(0, 18))
		UiKit.gradient(band, color:Lerp(WHITE, 0.25), color)
		local title = UiKit.label(band, string.upper(name), UiKit.HEAVY, 28, WHITE)
		UiKit.stroke(title, color:Lerp(Color3.new(), 0.45), 2)
		if showBlurb then
			-- square off the band's bottom corners
			UiKit.frame(band, UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -18), nil, color).ZIndex = 0
			local blurb = UiKit.label(chip, (Config.Difficulty.Blurb :: any)[name] or "", UiKit.MEDIUM, 19, HC.SubText)
			blurb.Size = UDim2.new(1, -20, 1, -54)
			blurb.Position = UDim2.fromOffset(10, 50)
		end
		local check = UiKit.label(chip, "✓", UiKit.HEAVY, 26, WHITE)
		check.Size = UDim2.fromOffset(36, 36)
		check.AnchorPoint = Vector2.new(1, 0)
		check.Position = UDim2.new(1, -4, 0, 4)
		check.ZIndex = 3
		local scale = Instance.new("UIScale")
		scale.Parent = chip
		local function paint()
			local on = selected == name
			rim.Thickness = if on then 5 else 2
			rim.Color = if on then NAVY else color
			check.Visible = on
			TweenService:Create(scale, TweenInfo.new(0.15), { Scale = if on then 1.06 else 1 }):Play()
		end
		table.insert(refreshChips, paint)
		paint()
		chip.Activated:Connect(function()
			selected = name
			Audio.play("UiClick")
			for _, f in refreshChips do
				f()
			end
		end)
	end
	return row
end

----------------------------------------------------------------------------------------------------
-- Panels
----------------------------------------------------------------------------------------------------

local function modal(name: string, size: Vector2): (Frame, Frame, UIScale)
	local shade = UiKit.frame(stage, UDim2.fromScale(1, 1), UDim2.new(), nil, NAVY, 0.35)
	shade.Name = name
	shade.Visible = false
	shade.Active = true
	shade.ZIndex = 10
	local card = UiKit.frame(shade, UDim2.fromOffset(size.X, size.Y), UDim2.fromScale(0.5, 0.52), Vector2.new(0.5, 0.5), HC.Card)
	UiKit.corner(card, UDim.new(0, 28))
	UiKit.borderStroke(card, WHITE, 4)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	return shade, card, scale
end

local function panelHeader(card: Frame, emoji: string, title: string, sub: string, colors: { Color3 }, onBack: () -> ())
	local band = UiKit.frame(card, UDim2.new(1, 0, 0, 104), UDim2.new(), nil, colors[1])
	UiKit.corner(band, UDim.new(0, 28))
	UiKit.gradient(band, colors[1], colors[2])
	UiKit.frame(band, UDim2.new(1, 0, 0, 28), UDim2.new(0, 0, 1, -28), nil, colors[2])
	local t = UiKit.label(band, emoji .. "  " .. title, UiKit.LOGO, 46, WHITE)
	t.Size = UDim2.new(1, -40, 0, 58)
	t.Position = UDim2.fromOffset(20, 8)
	UiKit.stroke(t, NAVY, 3)
	local s = UiKit.label(band, sub, UiKit.BOLD, 21, WHITE)
	s.Size = UDim2.new(1, -40, 0, 30)
	s.Position = UDim2.fromOffset(20, 64)
	local back = Instance.new("TextButton")
	back.Text = "‹ Back"
	back.FontFace = UiKit.HEAVY
	back.TextSize = 22
	back.TextColor3 = NAVY
	back.BackgroundColor3 = WHITE
	back.BackgroundTransparency = 0.1
	back.Size = UDim2.fromOffset(104, 40)
	back.Position = UDim2.fromOffset(14, 14)
	back.ZIndex = 5
	back.Parent = band
	UiKit.corner(back, UDim.new(0.5, 0))
	back.Activated:Connect(onBack)
end

local function openPanel(shade: Frame, scale: UIScale, focus: GuiObject?)
	botsPanel.Visible = false
	coopPanel.Visible = false
	shade.Visible = true
	UiKit.popIn(scale)
	if focus and lastInputIsGamepad() then
		GuiService.SelectedObject = focus
	end
end

local function closePanels()
	botsPanel.Visible = false
	coopPanel.Visible = false
	GuiService.SelectedObject = nil
end

local function buildBotsPanel()
	local shade, card, scale = modal("BotsPanel", Vector2.new(700, 440))
	botsPanel = shade
	panelHeader(card, "🤖", "PLAY VS BOTS", "You and two bot teammates against three bot ducks.", HC.Bots, closePanels)
	local pick = UiKit.label(card, "Pick a difficulty", UiKit.HEAVY, 26, HC.CardText)
	pick.Size = UDim2.new(1, 0, 0, 34)
	pick.Position = UDim2.fromOffset(0, 120)
	chipRow(card, 166, 196, 130, true)
	local play = UiKit.button(card, "PLAY!", UDim2.fromOffset(300, 74), UDim2.new(0.5, 0, 1, -28), HC.Bots, 38)
	play.Root.AnchorPoint = Vector2.new(0.5, 1)
	play.Root.Activated:Connect(function()
		closePanels()
		send("PlayBots", selected)
	end)
	Home._openBots = function()
		openPanel(shade, scale, play.Root)
	end
end

local function buildCoopPanel()
	local shade, card, scale = modal("CoopPanel", Vector2.new(760, 620))
	coopPanel = shade
	panelHeader(card, "👥", "CO-OP", "Team up with up to two people against the bots.", HC.Coop, closePanels)

	local squadTitle = UiKit.label(card, "Your squad", UiKit.HEAVY, 24, HC.CardText)
	squadTitle.TextXAlignment = Enum.TextXAlignment.Left
	squadTitle.Size = UDim2.new(1, -60, 0, 30)
	squadTitle.Position = UDim2.fromOffset(30, 116)
	local squadRow = UiKit.frame(card, UDim2.new(1, -60, 0, 64), UDim2.fromOffset(30, 148), nil, nil, 1)
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.Padding = UDim.new(0, 12)
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Parent = squadRow

	local hereTitle = UiKit.label(card, "People on this server", UiKit.HEAVY, 24, HC.CardText)
	hereTitle.TextXAlignment = Enum.TextXAlignment.Left
	hereTitle.Size = UDim2.new(0.6, 0, 0, 30)
	hereTitle.Position = UDim2.fromOffset(30, 224)
	local friends = UiKit.button(card, "💌 Invite Roblox friends", UDim2.fromOffset(270, 44), UDim2.new(1, -30, 0, 216), HC.Neutral, 20)
	friends.Root.AnchorPoint = Vector2.new(1, 0)
	friends.Root.Activated:Connect(function()
		Home.inviteFriends()
	end)
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -60, 0, 140)
	list.Position = UDim2.fromOffset(30, 266)
	list.BackgroundColor3 = Color3.fromRGB(240, 246, 255)
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = card
	UiKit.corner(list, UDim.new(0, 14))
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 6)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = list
	local lp = Instance.new("UIPadding")
	lp.PaddingTop = UDim.new(0, 8)
	lp.PaddingLeft = UDim.new(0, 8)
	lp.PaddingRight = UDim.new(0, 14)
	lp.Parent = list

	chipRow(card, 420, 160, 54, false)

	local start = UiKit.button(card, "START CO-OP!", UDim2.fromOffset(320, 70), UDim2.new(0.5, 0, 1, -26), HC.Coop, 34)
	start.Root.AnchorPoint = Vector2.new(0.5, 1)
	start.Root.Activated:Connect(function()
		closePanels()
		send("StartCoop", selected)
	end)
	local waiting = UiKit.label(card, "", UiKit.BOLD, 22, HC.SubText)
	waiting.Size = UDim2.new(1, -60, 0, 30)
	waiting.Position = UDim2.new(0, 30, 1, -92)
	local leave = UiKit.button(card, "Leave squad", UDim2.fromOffset(200, 50), UDim2.new(0.5, 0, 1, -28), HC.Neutral, 22)
	leave.Root.AnchorPoint = Vector2.new(0.5, 1)
	leave.Root.Activated:Connect(function()
		send("SquadLeave", nil)
	end)

	local function slot(order: number, who: Player?)
		local f = UiKit.frame(squadRow, UDim2.fromOffset(218, 64), UDim2.new(), nil, if who then Color3.fromRGB(226, 250, 236) else Color3.fromRGB(240, 244, 250))
		f.LayoutOrder = order
		UiKit.corner(f, UDim.new(0, 16))
		UiKit.borderStroke(f, if who then HC.Coop[2] else Color3.fromRGB(200, 210, 228), 2)
		if who then
			local img = avatar(f, who.UserId, 48)
			img.Position = UDim2.fromOffset(8, 8)
			local n = UiKit.label(f, who.DisplayName, UiKit.BOLD, 20, HC.CardText)
			n.TextXAlignment = Enum.TextXAlignment.Left
			n.Size = UDim2.new(1, -72, 1, 0)
			n.Position = UDim2.fromOffset(64, 0)
			UiKit.fit(n, 20)
		else
			UiKit.label(f, "Empty: a bot plays", UiKit.MEDIUM, 18, HC.SubText)
		end
	end

	refreshCoop = function()
		coopToken += 1
		local token = coopToken
		for _, c in squadRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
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
		for i = 1, SC.SquadMax do
			slot(i, mine[i])
		end
		local amLeader = leaderId == player.UserId
		local others = 0
		for _, p in Players:GetPlayers() do
			if p ~= player and not table.find(mine, p) then
				others += 1
				local row = UiKit.frame(list, UDim2.new(1, 0, 0, 52), UDim2.new(), nil, WHITE)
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
						if ok and yes then
							friendCache[uid] = true
							if token == coopToken and coopPanel.Visible then
								refreshCoop()
							end
						end
					end)
				end
				local n = UiKit.label(row, p.DisplayName .. (if isFriend then "  ⭐ friend" else ""), UiKit.BOLD, 20, HC.CardText)
				n.TextXAlignment = Enum.TextXAlignment.Left
				n.Size = UDim2.new(1, -200, 1, 0)
				n.Position = UDim2.fromOffset(56, 0)
				row.LayoutOrder = if isFriend then 0 else 1
				local busy = type(p:GetAttribute("SquadHost")) == "number" and p:GetAttribute("SquadHost") ~= 0
				if amLeader and #mine < SC.SquadMax and not busy then
					local inv = UiKit.button(row, "Invite", UDim2.fromOffset(110, 40), UDim2.new(1, -8, 0.5, 0), HC.Coop, 20)
					inv.Root.AnchorPoint = Vector2.new(1, 0.5)
					local uid = p.UserId
					inv.Root.Activated:Connect(function()
						send("SquadInvite", uid)
						inv.Title.Text = "Sent!"
					end)
				elseif busy then
					local tag = UiKit.label(row, "In a squad", UiKit.MEDIUM, 18, HC.SubText)
					tag.Size = UDim2.new(0, 120, 1, 0)
					tag.Position = UDim2.new(1, -128, 0, 0)
				end
			end
		end
		if others == 0 then
			local none = UiKit.label(list, "Nobody else is here yet. Invite your Roblox friends!", UiKit.MEDIUM, 20, HC.SubText)
			none.Size = UDim2.new(1, 0, 0, 110)
		end
		start.Root.Visible = amLeader
		leave.Root.Visible = not amLeader
		waiting.Visible = not amLeader
		if not amLeader then
			local leader = Players:GetPlayerByUserId(leaderId)
			waiting.Text = "Waiting for " .. (if leader then leader.DisplayName else "the leader") .. " to start"
		end
		start.Title.Text = if #mine > 1 then "START CO-OP!" else "START (JUST ME)"
	end

	Home._openCoop = function()
		refreshCoop()
		openPanel(shade, scale, start.Root)
	end
end

----------------------------------------------------------------------------------------------------
-- Home
----------------------------------------------------------------------------------------------------

local function modeCard(parent: Instance, order: number, emoji: string, title: string, sub: string, colors: { Color3 }): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Name = title
	b.LayoutOrder = order
	b.AutoButtonColor = false
	b.Text = ""
	b.Size = UDim2.fromOffset(600, 148)
	b.BackgroundColor3 = HC.Card
	b.BorderSizePixel = 0
	b.Parent = parent
	UiKit.corner(b, UDim.new(0, 26))
	UiKit.borderStroke(b, WHITE, 4)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local icon = UiKit.frame(b, UDim2.fromOffset(112, 112), UDim2.fromOffset(18, 18), nil, colors[1])
	UiKit.corner(icon, UDim.new(0, 24))
	UiKit.gradient(icon, colors[1], colors[2])
	local e = UiKit.label(icon, emoji, UiKit.BOLD, 62, WHITE)
	e.TextWrapped = false
	local t = UiKit.label(b, title, UiKit.LOGO, 44, HC.CardText)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Size = UDim2.new(1, -220, 0, 56)
	t.Position = UDim2.fromOffset(150, 22)
	UiKit.fit(t, 44)
	local s = UiKit.label(b, sub, UiKit.MEDIUM, 22, HC.SubText)
	s.TextXAlignment = Enum.TextXAlignment.Left
	s.TextYAlignment = Enum.TextYAlignment.Top
	s.Size = UDim2.new(1, -220, 0, 56)
	s.Position = UDim2.fromOffset(150, 80)
	local arrow = UiKit.label(b, "›", UiKit.HEAVY, 72, colors[2])
	arrow.Size = UDim2.fromOffset(60, 148)
	arrow.Position = UDim2.new(1, -66, 0, -6)
	local info = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.03 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.97 }):Play()
	end)
	b.SelectionGained:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.03 }):Play()
	end)
	b.SelectionLost:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	return b, s
end

local function smallButton(parent: Instance, text: string, order: number): UiKit.Button
	local b = UiKit.button(parent, text, UDim2.fromOffset(220, 52), UDim2.new(), HC.Neutral, 22)
	b.Root.LayoutOrder = order
	return b
end

local firstCard: TextButton? = nil

local function buildHome()
	homeRoot = UiKit.frame(stage, UDim2.fromScale(1, 1), UDim2.new(), nil, HC.Background, 0)
	homeRoot.Name = "HomeRoot"
	homeRoot.Visible = false
	local shade = Instance.new("UIGradient")
	shade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.45, 0.55),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	shade.Parent = homeRoot

	-- left: logo, greeting, small buttons
	local left = UiKit.frame(homeRoot, UDim2.fromOffset(500, 560), UDim2.new(0, 64, 0.5, 10), Vector2.new(0, 0.5), nil, 1)
	local logo = UiKit.logo(left, 1.25)
	logo.Position = UDim2.fromOffset(-6, 0)
	TweenService:Create(logo, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Position = UDim2.fromOffset(-6, -8),
	}):Play()
	local tag = UiKit.label(left, "Rubber ducks. A giant beach ball. 3v3 in a stadium pool!", UiKit.BOLD, 26, WHITE)
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Size = UDim2.new(1, 0, 0, 70)
	tag.Position = UDim2.fromOffset(4, 250)
	UiKit.stroke(tag, NAVY, 2, 0.3)

	local hello = UiKit.frame(left, UDim2.fromOffset(0, 60), UDim2.fromOffset(4, 336), nil, WHITE, 0.15)
	hello.AutomaticSize = Enum.AutomaticSize.X
	UiKit.corner(hello, UDim.new(0.5, 0))
	local hp = Instance.new("UIPadding")
	hp.PaddingLeft = UDim.new(0, 8)
	hp.PaddingRight = UDim.new(0, 22)
	hp.Parent = hello
	local hl = Instance.new("UIListLayout")
	hl.FillDirection = Enum.FillDirection.Horizontal
	hl.VerticalAlignment = Enum.VerticalAlignment.Center
	hl.Padding = UDim.new(0, 12)
	hl.Parent = hello
	avatar(hello, player.UserId, 46)
	local hi = UiKit.label(hello, "Hi, " .. player.DisplayName .. "!", UiKit.HEAVY, 24, HC.CardText)
	hi.AutomaticSize = Enum.AutomaticSize.X
	hi.Size = UDim2.fromOffset(0, 46)
	hi.TextWrapped = false

	local row = UiKit.frame(left, UDim2.new(1, 0, 0, 56), UDim2.fromOffset(4, 430), nil, nil, 1)
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 14)
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row
	local how = smallButton(row, "📖 How to play", 1)
	how.Root.Activated:Connect(function()
		send("Tutorial", nil)
	end)
	local inv = smallButton(row, "💌 Invite friends", 2)
	inv.Root.Activated:Connect(function()
		Home.inviteFriends()
	end)

	-- right: the three ways to play
	local right = UiKit.frame(homeRoot, UDim2.fromOffset(600, 500), UDim2.new(1, -64, 0.5, 10), Vector2.new(1, 0.5), nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 22)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = right
	local bots = modeCard(right, 1, "🤖", "PLAY VS BOTS", "Easy, Medium or Hard. Great for practice!", HC.Bots)
	bots.Activated:Connect(function()
		Audio.play("UiClick")
		local open = Home._openBots
		if open then
			open()
		end
	end)
	firstCard = bots
	local coop = modeCard(right, 2, "👥", "CO-OP", "You and your friends against the bots.", HC.Coop)
	coop.Activated:Connect(function()
		Audio.play("UiClick")
		local open = Home._openCoop
		if open then
			open()
		end
	end)
	local online, sub = modeCard(right, 3, "🌍", "PLAY ONLINE", "Real players. Bots fill the empty spots.", HC.Online)
	onlineCount = sub
	online.Activated:Connect(function()
		send("PlayOnline", nil)
	end)
	for _, c in { bots, coop, online } do
		local s = c:FindFirstChildOfClass("UIScale")
		if s then
			UiKit.popIn(s)
		end
	end
end

local function refreshOnlineCount()
	if not onlineCount then
		return
	end
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMatch") == true then
			n += 1
		end
	end
	onlineCount.Text = if n == 0
		then "Real players. Bots fill the empty spots."
		elseif n == 1 then "1 person playing here now. Bots fill the rest."
		else string.format("%d people playing here now. Bots fill the rest.", n)
end

----------------------------------------------------------------------------------------------------
-- Welcome card (first join)
----------------------------------------------------------------------------------------------------

local function buildWelcome()
	local shade, card, scale = modal("Welcome", Vector2.new(680, 430))
	welcomeCard = shade
	shade.ZIndex = 20
	local band = UiKit.frame(card, UDim2.new(1, 0, 0, 150), UDim2.new(), nil, HC.Online[1])
	UiKit.corner(band, UDim.new(0, 28))
	UiKit.gradient(band, Color3.fromRGB(130, 210, 255), Color3.fromRGB(40, 190, 200))
	UiKit.frame(band, UDim2.new(1, 0, 0, 28), UDim2.new(0, 0, 1, -28), nil, Color3.fromRGB(40, 190, 200))
	local duck = UiKit.label(band, "🦆", UiKit.BOLD, 96, WHITE)
	duck.TextWrapped = false
	TweenService:Create(duck, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Rotation = 10,
	}):Play()
	local t = UiKit.label(card, "Welcome to Duck Duck Goal!", UiKit.LOGO, 46, HC.CardText)
	t.Size = UDim2.new(1, -40, 0, 56)
	t.Position = UDim2.fromOffset(20, 162)
	UiKit.fit(t, 46)
	local s = UiKit.label(card, "Let's learn to play. It only takes a minute!", UiKit.BOLD, 26, HC.SubText)
	s.Size = UDim2.new(1, -40, 0, 36)
	s.Position = UDim2.fromOffset(20, 220)
	local go = UiKit.button(card, "LET'S GO!", UDim2.fromOffset(320, 76), UDim2.new(0.5, 0, 0, 268), HC.Coop, 38)
	go.Root.AnchorPoint = Vector2.new(0.5, 0)
	local count = UiKit.label(card, "", UiKit.MEDIUM, 19, HC.SubText)
	count.Size = UDim2.new(1, 0, 0, 24)
	count.Position = UDim2.fromOffset(0, 350)
	local skip = Instance.new("TextButton")
	skip.Text = "Skip the tutorial"
	skip.FontFace = UiKit.BOLD
	skip.TextSize = 19
	skip.TextColor3 = HC.SubText
	skip.BackgroundTransparency = 1
	skip.Size = UDim2.fromOffset(220, 30)
	skip.AnchorPoint = Vector2.new(0.5, 1)
	skip.Position = UDim2.new(0.5, 0, 1, -10)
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
		local open = Home._openCoop
		if open and homeRoot.Visible then
			open()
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

	menuCard = UiKit.frame(overlayStage, UDim2.fromOffset(300, 236), UDim2.fromOffset(24, 254), nil, WHITE)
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
	homeRoot.Visible = showHome
	if not showHome or player:GetAttribute("TutorialDone") == true then
		-- (a profile that loaded late can mark the tutorial done while the welcome card counts down)
		welcomeToken += 1
		welcomeCard.Visible = false
	end
	if not showHome then
		closePanels()
		welcomeToken += 1
		welcomeCard.Visible = false
	end
	-- the match HUD and touch buttons only while we have a duck
	setGuiEnabled("Hud", inMatch)
	setGuiEnabled("TouchControls", inMatch)
	local tutorial = tutorialMine()
	menuButton.Visible = inMatch and not tutorial
	if not menuButton.Visible then
		menuCard.Visible = false
	end
	if showHome then
		refreshOnlineCount()
		if coopPanel.Visible then
			refreshCoop()
		end
		if not welcomeShown and player:GetAttribute("TutorialDone") == false then
			welcomeShown = true
			local show = Home._showWelcome
			if show then
				show()
			end
		elseif not botsPanel.Visible and not coopPanel.Visible and not welcomeCard.Visible and lastInputIsGamepad() then
			GuiService.SelectedObject = firstCard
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
		options.PromptMessage = "Come play Duck Duck Goal with me!"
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
		closePanels()
		showLoading(a)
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
	local saved = player:GetAttribute("Difficulty")
	if type(saved) == "string" and (Config.Difficulty :: any)[saved] then
		selected = saved
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "Home"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6 -- under the shop (7), so the SHOP button and panel open over home
	stage = UiKit.stage(gui)
	buildHome()
	buildBotsPanel()
	buildCoopPanel()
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
	local function watchPlayer(p: Player)
		p:GetAttributeChangedSignal("InMatch"):Connect(refresh)
		p:GetAttributeChangedSignal("SquadHost"):Connect(refresh)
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
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if processed then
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
end

return Home
