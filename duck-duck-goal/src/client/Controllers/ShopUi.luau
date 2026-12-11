--!strict
-- Shop screens: the Bread counter (top-right, also the SHOP button), the shop panel (tabs for hats,
-- colours, boost trails, dunk explosions, Bread bundles and VIP, with a turning preview duck), the
-- post-match reward card with the free chest reveal, and short toasts. Shows Player attributes the
-- server sets (Bread, Owned, Equip*, Vip, DataWarning) and sends buy/equip requests; the server
-- checks everything. Layout is in 1280x720 pixels with a UIScale, like the HUD.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CURRENCY: string = (Config.Shop :: any).CurrencyName or "Splash Coins"
local CURRENCY_ICON: string = (Config.Shop :: any).CurrencyIcon or "💧"
local Catalog = require(Shared:WaitForChild("Catalog"))
local Net = require(Shared:WaitForChild("Net"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Celebrations = require(script.Parent:WaitForChild("Celebrations"))
local GoalCutscene = require(script.Parent:WaitForChild("GoalCutscene"))
local Input = require(script.Parent:WaitForChild("Input"))

local S = Config.Shop
local H = Config.Hud
local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local NAVY = H.Navy
local GOLD = H.Dunck
local GREEN = Color3.fromRGB(70, 200, 110)
local BLUE = Color3.fromRGB(70, 140, 245)
local GREY = Color3.fromRGB(120, 126, 150)

local BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local HEAVY = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
local MEDIUM = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
local LOGO = Font.fromEnum(Enum.Font.FredokaOne)

local TABS = {
	{ Key = "Hat", Label = "HATS" },
	{ Key = "Color", Label = "COLOURS" },
	{ Key = "Trail", Label = "TRAILS" },
	{ Key = "Dunk", Label = "DUNKS" },
	{ Key = "Celebration", Label = "CELEBRATE" }, -- goal celebration cutscenes (GoalCutscene)
	{ Key = "Bread", Label = (Config.Shop :: any).CurrencyShort or "COINS" },
	{ Key = "Vip", Label = "VIP" },
}

local TOUCH = Input.Touch -- the one shared touch check
-- touch screens: Input.uiScale raises the UIScale floor (Config.Hud.TouchScaleMin) so text stays readable

local ShopUi = {}

local gui: ScreenGui
local uiScale: UIScale
local buyRemote: RemoteEvent
local equipRemote: RemoteEvent

----------------------------------------------------------------------------------------------------
-- Small builders
----------------------------------------------------------------------------------------------------

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function frame(parent: Instance, size: UDim2, pos: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color or NAVY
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
	l.TextSize = math.max(size, H.MinTextSize)
	l.TextColor3 = color
	l.Size = UDim2.fromScale(1, 1)
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Text = text
	b.FontFace = HEAVY
	b.TextSize = 20
	b.TextColor3 = WHITE
	b.Parent = parent
	corner(b, 12)
	return b
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

local function num(v: unknown): number
	return if type(v) == "number" then v else 0
end

local function owned(): { [string]: boolean }
	return Catalog.parseOwned(player:GetAttribute("Owned"))
end

-- Robux purchases wait until the player's saved data has loaded and can be saved, so a bundle is
-- never charged into a profile that can't keep it.
-- Robux prices come from Roblox, not from Config: regional pricing charges some players a different
-- amount than the number typed here. `apply` runs at once with the cached or fallback price, and
-- again when the live one arrives.
local livePrices: { [string]: number } = {}
local function livePrice(id: number, infoType: Enum.InfoType, fallback: number, apply: (number) -> ())
	local key = infoType.Name .. tostring(id)
	apply(livePrices[key] or fallback)
	if livePrices[key] ~= nil or id <= 0 then
		return
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, infoType)
		end)
		local price = if ok and type(info) == "table" then (info :: any).PriceInRobux else nil
		if type(price) == "number" and price > 0 then
			livePrices[key] = price
			apply(price)
		end
	end)
end

local function robuxReady(): boolean
	local w = player:GetAttribute("DataWarning")
	return player:GetAttribute("DataReady") == true and not (type(w) == "string" and w ~= "")
end

local function isVip(): boolean
	return player:GetAttribute("Vip") == true
end

local function equipped(kind: string): string
	local v = player:GetAttribute("Equip" .. kind)
	return if type(v) == "string" then v else S.Defaults[kind]
end

local function pop(target: GuiObject)
	local s = target:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = target
	s.Scale = 1.15
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

----------------------------------------------------------------------------------------------------
-- Toasts
----------------------------------------------------------------------------------------------------

local toast: TextLabel
local toastToken = 0

local rewardShowing: () -> boolean = function()
	return false
end

local function showToast(text: string, good: boolean)
	if TOUCH and rewardShowing() then
		-- on touch the reward card sits where toasts go: show it once the card closes
		task.spawn(function()
			while rewardShowing() do
				task.wait(0.25)
			end
			showToast(text, good)
		end)
		return
	end
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.BackgroundColor3 = if good then GREEN else Color3.fromRGB(220, 80, 90)
	toast.Visible = true
	pop(toast)
	task.delay(2.5, function()
		if token == toastToken then
			toast.Visible = false
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Bread counter (top-right; it opens the shop)
----------------------------------------------------------------------------------------------------

local counter: TextButton
local counterText: TextLabel
local shownBread = -1

local function refreshCounter()
	local bread = num(player:GetAttribute("Bread"))
	counterText.Text = if player:GetAttribute("DataReady") == true then CURRENCY_ICON .. " " .. fmt(bread) else CURRENCY_ICON .. " ..."
	if shownBread >= 0 and bread > shownBread then
		pop(counter)
	end
	shownBread = bread
end

----------------------------------------------------------------------------------------------------
-- Shop panel
----------------------------------------------------------------------------------------------------

local panel: Frame
local panelBread: TextLabel
local grid: ScrollingFrame
local tabButtons: { [string]: TextButton } = {}
local currentTab = "Hat"
local selected: Catalog.Item? = nil
local previewName: TextLabel
local previewInfo: TextLabel
local actionButton: TextButton
local tryButton: TextButton
local viewport: ViewportFrame
local world: WorldModel
local previewModel: Model? = nil
local previewKey = ""
local previewCam: Camera
local spinAngle = 0
local tabsFrame: Frame
local tabGrid: UIGridLayout
local leftColumn: Frame

-- The duck in the preview wears what's equipped, with the selected hat or colour swapped in.
local function refreshPreview()
	local hat = equipped("Hat")
	local color = equipped("Color")
	local item = selected
	if item and item.Kind == "Hat" then
		hat = item.Id
	elseif item and item.Kind == "Color" then
		color = item.Id
	end
	local key = hat .. "/" .. color
	if key == previewKey and previewModel then
		return
	end
	previewKey = key
	local old = previewModel
	if old then
		old:Destroy()
	end
	local colorItem = Catalog.get(color) or Catalog.get(S.Defaults.Color)
	local model = Instance.new("Model")
	model.Name = "PreviewDuck"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.Transparency = 1
	root.Size = Vector3.one * 3
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local finish: DuckModel.Finish? = nil
	if colorItem and (colorItem.Material or colorItem.Reflectance) then
		finish = { Material = colorItem.Material, Reflectance = colorItem.Reflectance }
	end
	DuckModel.build(model, root, if colorItem and colorItem.Color then colorItem.Color else WHITE, hat, finish)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model.Parent = world
	previewModel = model
end

local function cardState(item: Catalog.Item): (string, Color3)
	local mine = owned()
	if equipped(item.Kind) == item.Id then
		return "EQUIPPED", GREEN
	end
	if item.Vip then
		return if isVip() then "EQUIP" else "VIP", if isVip() then BLUE else GOLD
	end
	-- earned ducks and tags (wave 2) are never sold: locked until the milestone grants them
	if (item :: any).Earned == true and not mine[item.Id] then
		return "🔒 EARN", GREY
	end
	if Catalog.canUse(item, mine, isVip()) then
		return "EQUIP", BLUE
	end
	return CURRENCY_ICON .. " " .. fmt(item.Price), Color3.fromRGB(240, 150, 50)
end

local function refreshAction()
	local item = selected
	tryButton.Visible = false
	if not item then
		previewName.Text = ""
		previewInfo.Text = ""
		actionButton.Visible = false
		return
	end
	previewName.Text = item.Icon .. "  " .. item.Name
	previewInfo.Text = item.Blurb
		or (if item.Kind == "Hat" then "A hat for your duck" elseif item.Kind == "Color" then "A new look for your duck" else "")
	local text, color = cardState(item)
	if text == "EQUIPPED" then
		text = "EQUIPPED ✓"
	elseif text == "VIP" then
		text = "GET VIP"
	elseif text ~= "EQUIP" and text ~= "🔒 EARN" then
		text = "BUY  " .. text
	end
	actionButton.Text = text
	actionButton.BackgroundColor3 = color
	actionButton.Visible = true
	tryButton.Visible = (item.Kind == "Dunk" and item.Price > 0) or item.Kind == "Celebration"
end

local refreshGrid: () -> ()

local function selectItem(item: Catalog.Item)
	selected = item
	refreshAction()
	refreshPreview()
	refreshGrid()
end

local function itemCard(item: Catalog.Item, order: number)
	local card = Instance.new("TextButton")
	card.Name = item.Id
	card.LayoutOrder = order
	card.Text = ""
	card.AutoButtonColor = true
	card.BackgroundColor3 = Color3.fromRGB(64, 72, 116)
	card.BorderSizePixel = 0
	card.Parent = grid
	corner(card, 14)
	local isSelected = selected ~= nil and selected.Id == item.Id
	stroke(card, if isSelected then GOLD else WHITE, if isSelected then 3 else 1, if isSelected then 0 else 0.8)
	local swatch = frame(card, UDim2.new(1, -16, 0, 64), UDim2.fromOffset(8, 8), item.Color or Color3.fromRGB(90, 100, 150))
	corner(swatch, 10)
	if item.Material == Enum.Material.Neon then
		stroke(swatch, item.Color or WHITE, 3, 0.2)
	end
	local icon = label(swatch, item.Icon, BOLD, 40, WHITE)
	icon.TextScaled = true
	local name = label(card, item.Name, BOLD, 16, WHITE)
	name.Size = UDim2.new(1, -8, 0, 22)
	name.Position = UDim2.fromOffset(4, 76)
	name.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = H.MinTextSize
	limit.MaxTextSize = 18
	limit.Parent = name
	local text, color = cardState(item)
	local tag = frame(card, UDim2.new(1, -16, 0, 28), UDim2.new(0, 8, 1, -34), color)
	corner(tag, 8)
	label(tag, text, HEAVY, 16, WHITE)
	card.Activated:Connect(function()
		selectItem(item)
	end)
end

local function bundleCard(bundle: { ProductId: number, Robux: number, Bread: number, Name: string, Items: { string }? }, order: number)
	local card = Instance.new("TextButton")
	card.LayoutOrder = order
	card.Text = ""
	card.BackgroundColor3 = Color3.fromRGB(64, 72, 116)
	card.BorderSizePixel = 0
	card.Parent = grid
	corner(card, 14)
	stroke(card, GOLD, 1.5, 0.4)
	-- (the Starter Pack shows what's inside: its items' icons, and their names instead of the pack name)
	local packIcons, packNames = "", {}
	for _, id in bundle.Items or {} do
		local it = Catalog.get(id)
		if it then
			packIcons ..= it.Icon
			table.insert(packNames, it.Name)
		end
	end
	local icon = label(card, if packIcons ~= "" then packIcons else string.rep(CURRENCY_ICON, math.min(math.max(order, 1), 4)), BOLD, 30, WHITE)
	icon.Size = UDim2.new(1, 0, 0, 44)
	icon.Position = UDim2.fromOffset(0, 8)
	icon.TextScaled = true
	local amount = label(card, fmt(bundle.Bread), HEAVY, 22, GOLD)
	amount.Size = UDim2.new(1, 0, 0, 26)
	amount.Position = UDim2.fromOffset(0, 54)
	local name = label(card, if #packNames > 0 then table.concat(packNames, " + ") else bundle.Name, MEDIUM, 16, WHITE)
	name.TextScaled = #packNames > 0
	name.Size = UDim2.new(1, 0, 0, 20)
	name.Position = UDim2.fromOffset(0, 80)
	local exists = bundle.ProductId > 0
	local ready = exists and robuxReady()
	local tag = frame(card, UDim2.new(1, -16, 0, 28), UDim2.new(0, 8, 1, -34), if ready then GREEN else GREY)
	corner(tag, 8)
	local priceLabel = label(tag, if exists then "Loading..." else "Coming soon", HEAVY, 16, WHITE)
	if ready then
		livePrice(bundle.ProductId, Enum.InfoType.Product, bundle.Robux, function(price: number)
			if priceLabel.Parent then
				priceLabel.Text = "R$ " .. tostring(price)
			end
		end)
	end
	card.Activated:Connect(function()
		if ready and robuxReady() then
			MarketplaceService:PromptProductPurchase(player, bundle.ProductId)
		elseif exists then
			showToast("Your saved items aren't loaded yet. Try again in a moment.", false)
		else
			showToast("Coin bundles are coming soon!", false)
		end
	end)
end

local function vipCard()
	local card = frame(grid, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(64, 72, 116))
	card.LayoutOrder = 1
	corner(card, 16)
	stroke(card, GOLD, 2.5)
	local title = label(card, "👑 VIP DUCK", LOGO, 34, GOLD)
	title.Size = UDim2.new(1, 0, 0, 50)
	title.Position = UDim2.fromOffset(0, 12)
	local perks = label(
		card,
		"🏆  The VIP Gold duck colour\n✨  A gold name tag over your duck\n💧  1.5x Splash Coins from every match",
		BOLD,
		20,
		WHITE
	)
	perks.Size = UDim2.new(1, -40, 0, 120)
	perks.Position = UDim2.fromOffset(20, 72)
	perks.TextXAlignment = Enum.TextXAlignment.Left
	perks.LineHeight = 1.3
	local note = label(card, "Looks and coins only: VIP never makes your duck faster or stronger.", MEDIUM, 16, H.FeedKind)
	note.Size = UDim2.new(1, -40, 0, 40)
	note.Position = UDim2.fromOffset(20, 196)
	note.TextWrapped = true
	local passId = S.Vip.PassId
	local text = if isVip() then "YOU'RE VIP ✓" elseif passId > 0 then "GET VIP" else "Coming soon"
	local b = button(card, text, UDim2.new(1, -40, 0, 54), UDim2.new(0, 20, 1, -70), if isVip() then GREEN elseif passId > 0 then GOLD else GREY)
	if not isVip() and passId > 0 then
		livePrice(passId, Enum.InfoType.GamePass, S.Vip.Price, function(price: number)
			if b.Parent then
				b.Text = "GET VIP   R$ " .. tostring(price)
			end
		end)
	end
	b.TextColor3 = if isVip() or passId <= 0 then WHITE else NAVY
	b.Activated:Connect(function()
		if not isVip() and passId > 0 then
			if not robuxReady() then
				showToast("Your saved items aren't loaded yet. Try again in a moment.", false)
				return
			end
			MarketplaceService:PromptGamePassPurchase(player, passId)
		end
	end)
end

refreshGrid = function()
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local layout = grid:FindFirstChildOfClass("UIGridLayout")
	if layout then
		layout.CellSize = if currentTab == "Vip" then UDim2.new(1, -12, 0, 330) else UDim2.fromOffset(112, 140)
	end
	if currentTab == "Bread" then
		-- the Starter Pack first, until every item in it is owned (hidden while it has no product id)
		local pack = S.StarterPack
		if pack.ProductId > 0 then
			local have = Catalog.parseOwned(player:GetAttribute("Owned"))
			local missing = false
			for _, id in pack.Items do
				if not have[id] then
					missing = true
				end
			end
			if missing then
				bundleCard(pack, 0)
			end
		end
		for i, b in S.Bundles do
			bundleCard(b, i)
		end
	elseif currentTab == "Vip" then
		vipCard()
	else
		for i, item in Catalog.ofKind(currentTab) do
			if not item.Vip or currentTab == "Color" then
				itemCard(item, i)
			end
		end
	end
	for key, b in tabButtons do
		b.BackgroundColor3 = if key == currentTab then GOLD else Color3.fromRGB(64, 72, 116)
		b.TextColor3 = if key == currentTab then NAVY else WHITE
	end
end

local function setTab(key: string)
	currentTab = key
	grid.CanvasPosition = Vector2.zero
	if key ~= "Bread" and key ~= "Vip" then
		local current = Catalog.get(equipped(key))
		if current then
			selected = current
		end
	else
		selected = nil
	end
	refreshAction()
	refreshPreview()
	refreshGrid()
end

local function openShop(open: boolean)
	panel.Visible = open
	if open then
		panelBread.Text = CURRENCY_ICON .. " " .. fmt(num(player:GetAttribute("Bread")))
		setTab(currentTab)
		pop(panel)
	end
end

local function onAction()
	local item = selected
	if not item then
		return
	end
	local text = cardState(item)
	if text == "EQUIPPED" then
		return
	elseif text == "VIP" then
		setTab("Vip")
	elseif text == "EQUIP" then
		equipRemote:FireServer(item.Id)
	elseif text == "🔒 EARN" then
		local milestone = (item :: any).Milestone
		showToast(if type(milestone) == "string" then "Earn it: " .. milestone else "Earn it by playing! See DUCKS on the home screen.", false)
	else
		if num(player:GetAttribute("Bread")) < item.Price then
			showToast(string.format("You need %s more %s. Play matches or visit the %s tab.", fmt(item.Price - num(player:GetAttribute("Bread"))), CURRENCY, (Config.Shop :: any).CurrencyShort or "COINS"), false)
			return
		end
		buyRemote:FireServer(item.Id)
	end
end

-- shows a dunk explosion in front of the camera so a player can see it before buying
local function tryDunk()
	local item = selected
	if item and item.Kind == "Celebration" then
		-- the whole cutscene on a stand-in duck in your colours (home screen only: in a match it
		-- would take the camera and fight the goal replay)
		if player:GetAttribute("InMatch") ~= false then
			showToast("Try celebrations from the home screen. You'll see yours when you score!", false)
			return
		end
		openShop(false)
		GoalCutscene.preview(item.Id)
		return
	end
	if not item or item.Kind ~= "Dunk" then
		return
	end
	openShop(false)
	local cam = Workspace.CurrentCamera.CFrame
	local flat = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local mouth = cam.Position + flat.Unit * 70 + Vector3.new(0, -8, 0)
	Celebrations.play(item.Id, mouth, -flat.Unit)
end

local function buildPanel()
	panel = frame(gui, UDim2.fromOffset(800, 470), UDim2.fromScale(0.5, 0.48), NAVY, 0.04)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	if TOUCH then
		-- left of the BOOST and JUMP buttons
		panel.AnchorPoint = Vector2.new(0, 0.5)
		panel.Position = UDim2.new(0, 16, 0.5, 0)
	end
	panel.Visible = false
	panel.ZIndex = 20
	panel.Active = true
	corner(panel, 20)
	stroke(panel, WHITE, 1.5, 0.7)

	local title = label(panel, "DUCK SHOP", LOGO, 34, GOLD)
	title.Size = UDim2.fromOffset(260, 50)
	title.Position = UDim2.fromOffset(20, 10)
	title.TextXAlignment = Enum.TextXAlignment.Left
	panelBread = label(panel, "", HEAVY, 24, WHITE)
	panelBread.Size = UDim2.fromOffset(200, 50)
	panelBread.Position = UDim2.new(1, -270, 0, 10)
	panelBread.TextXAlignment = Enum.TextXAlignment.Right
	local close = button(panel, "✕", UDim2.fromOffset(48, 48), UDim2.new(1, -60, 0, 12), Color3.fromRGB(220, 80, 90))
	close.TextSize = 24
	close.Activated:Connect(function()
		openShop(false)
	end)

	-- tabs
	local tabs = frame(panel, UDim2.new(1, -310, 0, 40), UDim2.fromOffset(290, 66), nil, 1)
	tabsFrame = tabs
	tabGrid = Instance.new("UIGridLayout")
	tabGrid.CellSize = UDim2.new(1 / #TABS, -5, 0, 40)
	tabGrid.CellPadding = UDim2.fromOffset(6, 6)
	tabGrid.SortOrder = Enum.SortOrder.LayoutOrder
	tabGrid.Parent = tabs
	for i, t in TABS do
		local b = button(tabs, t.Label, UDim2.fromOffset(77, 40), UDim2.new(), Color3.fromRGB(64, 72, 116))
		b.LayoutOrder = i
		b.TextSize = 16
		b.Activated:Connect(function()
			setTab(t.Key)
		end)
		tabButtons[t.Key] = b
	end

	-- grid
	grid = Instance.new("ScrollingFrame")
	grid.Size = UDim2.new(1, -310, 1, -126)
	grid.Position = UDim2.fromOffset(290, 114)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 8
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = panel
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(112, 140)
	gl.CellPadding = UDim2.fromOffset(10, 10)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = grid
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.Parent = grid

	-- preview: a turning duck
	local left = frame(panel, UDim2.new(0, 250, 1, -80), UDim2.fromOffset(20, 66), Color3.fromRGB(34, 40, 70))
	leftColumn = left
	corner(left, 16)
	viewport = Instance.new("ViewportFrame")
	viewport.Size = UDim2.new(1, 0, 0, 210)
	viewport.BackgroundColor3 = Color3.fromRGB(90, 190, 230)
	viewport.BorderSizePixel = 0
	viewport.Ambient = Color3.fromRGB(170, 170, 180)
	viewport.LightColor = Color3.fromRGB(255, 250, 235)
	viewport.LightDirection = Vector3.new(-0.5, -1, -0.6)
	viewport.Parent = left
	corner(viewport, 16)
	local sky = Instance.new("UIGradient")
	sky.Color = ColorSequence.new(Color3.fromRGB(150, 220, 255), Color3.fromRGB(40, 150, 200))
	sky.Rotation = 90
	sky.Parent = viewport
	world = Instance.new("WorldModel")
	world.Parent = viewport
	previewCam = Instance.new("Camera")
	previewCam.FieldOfView = 40
	previewCam.Parent = viewport
	viewport.CurrentCamera = previewCam

	previewName = label(left, "", HEAVY, 22, WHITE)
	previewName.Size = UDim2.new(1, -16, 0, 30)
	previewName.Position = UDim2.fromOffset(8, 216)
	previewName.TextScaled = true
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 24
	nameLimit.MinTextSize = H.MinTextSize
	nameLimit.Parent = previewName
	previewInfo = label(left, "", MEDIUM, 16, H.FeedKind)
	previewInfo.Size = UDim2.new(1, -16, 0, 44)
	previewInfo.Position = UDim2.fromOffset(8, 246)
	previewInfo.TextWrapped = true
	tryButton = button(left, "▶ TRY IT", UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 1, -100), Color3.fromRGB(150, 90, 230))
	tryButton.TextSize = 18
	tryButton.Visible = false
	tryButton.Activated:Connect(tryDunk)
	actionButton = button(left, "", UDim2.new(1, -24, 0, 48), UDim2.new(0, 12, 1, -58), GREEN)
	actionButton.Activated:Connect(onAction)
end

-- Lays the panel out for its size: a narrower preview column and two rows of tabs on small
-- screens, and a shorter preview duck (info line hidden) when the panel is short.
local function layoutPanel(width: number, height: number)
	panel.Size = UDim2.fromOffset(width, height)
	local leftW = if width < 760 then 200 else 250
	local gridX = 20 + leftW + 20
	local tabsW = width - gridX - 20
	local cols = if tabsW >= 560 then #TABS else 4
	local rows = math.ceil(#TABS / cols)
	local tabsH = rows * 40 + (rows - 1) * 6
	tabGrid.CellSize = UDim2.new(1 / cols, -5, 0, 40)
	tabsFrame.Position = UDim2.fromOffset(gridX, 66)
	tabsFrame.Size = UDim2.new(1, -(gridX + 20), 0, tabsH)
	grid.Position = UDim2.fromOffset(gridX, 66 + tabsH + 8)
	grid.Size = UDim2.new(1, -(gridX + 20), 1, -(66 + tabsH + 8 + 12))
	leftColumn.Size = UDim2.new(0, leftW, 1, -80)
	local colH = height - 80
	local vp = math.clamp(colH - 180, 110, 210)
	viewport.Size = UDim2.new(1, 0, 0, vp)
	previewName.Position = UDim2.fromOffset(8, vp + 6)
	previewInfo.Position = UDim2.fromOffset(8, vp + 36)
	-- the info line needs room above the TRY IT button (bottom - 100)
	previewInfo.Visible = colH - 100 >= vp + 36 + 44
end

----------------------------------------------------------------------------------------------------
-- Reward card and free chest
----------------------------------------------------------------------------------------------------

local rewardCard: Frame
local rewardLines: TextLabel
local rewardTotal: TextLabel
local chestIcon: TextLabel
local chestText: TextLabel
local rewardToken = 0

local function buildRewardCard()
	rewardCard = frame(gui, UDim2.fromOffset(300, 300), UDim2.new(1, -16, 0.5, -10), NAVY, 0.06)
	rewardCard.AnchorPoint = Vector2.new(1, 0.5)
	if TOUCH then
		-- right of the touch scoreboard and above the BOOST and JUMP buttons
		rewardCard.AnchorPoint = Vector2.new(0, 0)
		rewardCard.Position = UDim2.fromOffset(660, 110)
	end
	rewardCard.Visible = false
	rewardCard.ZIndex = 12
	corner(rewardCard, 18)
	stroke(rewardCard, GOLD, 2)
	local title = label(rewardCard, "MATCH REWARDS", LOGO, 26, GOLD)
	title.Size = UDim2.new(1, 0, 0, 40)
	title.Position = UDim2.fromOffset(0, 8)
	rewardLines = label(rewardCard, "", MEDIUM, 16, WHITE)
	rewardLines.Size = UDim2.new(1, -40, 0, 100)
	rewardLines.Position = UDim2.fromOffset(20, 48)
	rewardLines.TextXAlignment = Enum.TextXAlignment.Left
	rewardLines.TextYAlignment = Enum.TextYAlignment.Top
	rewardLines.RichText = true
	rewardTotal = label(rewardCard, "", HEAVY, 28, GOLD)
	rewardTotal.Size = UDim2.new(1, 0, 0, 34)
	rewardTotal.Position = UDim2.fromOffset(0, 150)
	local chestBox = frame(rewardCard, UDim2.new(1, -32, 0, 100), UDim2.fromOffset(16, 190), Color3.fromRGB(64, 72, 116))
	corner(chestBox, 14)
	chestIcon = label(chestBox, "🎁", BOLD, 48, WHITE)
	chestIcon.Size = UDim2.fromOffset(80, 80)
	chestIcon.Position = UDim2.fromOffset(8, 10)
	chestIcon.TextScaled = true
	chestText = label(chestBox, "", BOLD, 18, WHITE)
	chestText.Size = UDim2.new(1, -100, 1, -10)
	chestText.Position = UDim2.fromOffset(92, 5)
	chestText.TextWrapped = true
	chestText.TextXAlignment = Enum.TextXAlignment.Left
end

-- The results screen (Results.luau) shows the reward and chest inside itself: while its sink says yes,
-- the card here stays hidden.
local rewardSink: ((unknown) -> boolean)? = nil
function ShopUi.setRewardSink(fn: ((unknown) -> boolean)?)
	rewardSink = fn
end

local function showReward(data: unknown)
	if type(data) ~= "table" then
		return
	end
	local sink = rewardSink
	if sink and sink(data) then
		return
	end
	local d = data :: { [string]: any }
	rewardToken += 1
	local token = rewardToken
	local lines = {}
	if type(d.Lines) == "table" then
		for _, line in d.Lines do
			if type(line) == "table" and type(line[1]) == "string" and type(line[2]) == "number" then
				table.insert(lines, string.format('%s  <font color="#FDC952"><b>+%d</b></font>', line[1], line[2]))
			end
		end
	end
	rewardLines.Text = table.concat(lines, "\n")
	rewardTotal.Text = "+" .. fmt(num(d.Total)) .. " " .. CURRENCY_ICON
	chestIcon.Text = "🎁"
	chestText.Text = "FREE CHEST!\nOpening..."
	rewardCard.Visible = true
	pop(rewardCard)
	-- shake the chest, then reveal
	task.spawn(function()
		local rot = 0
		local start = os.clock()
		while os.clock() - start < 1.4 and token == rewardToken do
			rot = math.sin((os.clock() - start) * 30) * 14 * (os.clock() - start)
			chestIcon.Rotation = rot
			RunService.RenderStepped:Wait()
		end
		chestIcon.Rotation = 0
		if token ~= rewardToken then
			return
		end
		local chest = d.Chest
		if type(chest) == "table" and chest.Kind == "Item" then
			local item = Catalog.get(chest.Id)
			if item then
				chestIcon.Text = item.Icon
				chestText.Text = "NEW " .. string.upper(item.Kind == "Color" and "colour" or item.Kind) .. "!\n" .. item.Name
			end
		elseif type(chest) == "table" then
			chestIcon.Text = CURRENCY_ICON
			chestText.Text = "FREE CHEST\n+" .. fmt(num(chest.Bread)) .. " " .. CURRENCY
		end
		Audio.play("ChestOpen")
		pop(chestIcon)
		task.wait(6)
		if token == rewardToken then
			rewardCard.Visible = false
		end
	end)
end

----------------------------------------------------------------------------------------------------

-- A short toast from elsewhere (ProgressUi, Results).
function ShopUi.toast(text: string, good: boolean?)
	if toast then
		showToast(text, good ~= false)
	end
end

-- Open the shop from elsewhere (the home screen's CUSTOMIZE button).
function ShopUi.open()
	if panel then
		openShop(true)
	end
end

function ShopUi.start()
	buyRemote = Net.get(Net.ToServer.ShopBuy)
	equipRemote = Net.get(Net.ToServer.ShopEquip)

	gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 7
	uiScale = Instance.new("UIScale")
	uiScale.Parent = gui

	-- Bread counter / SHOP button (top-right, clear of the score pill and the touch buttons)
	counter = button(gui, "", UDim2.fromOffset(210, 52), UDim2.new(1, -16, 0, 16), NAVY)
	counter.AnchorPoint = Vector2.new(1, 0)
	counter.BackgroundTransparency = 0.12
	stroke(counter, GOLD, 2)
	counterText = label(counter, CURRENCY_ICON .. " 0", HEAVY, 22, WHITE)
	counterText.Size = UDim2.new(1, -86, 1, 0)
	counterText.Position = UDim2.fromOffset(10, 0)
	counterText.TextXAlignment = Enum.TextXAlignment.Left
	local shopTag = frame(counter, UDim2.fromOffset(72, 36), UDim2.new(1, -80, 0.5, -18), GOLD)
	corner(shopTag, 10)
	label(shopTag, "SHOP", HEAVY, 18, NAVY)
	counter.Activated:Connect(function()
		openShop(not panel.Visible)
	end)

	toast = label(gui, "", BOLD, 18, WHITE)
	toast.AnchorPoint = Vector2.new(1, 0)
	toast.Size = UDim2.fromOffset(380, 44)
	toast.Position = UDim2.new(1, -16, 0, 76)
	toast.BackgroundTransparency = 0.05
	toast.TextWrapped = true
	toast.Visible = false
	toast.ZIndex = 30
	corner(toast, 12)

	buildPanel()
	buildRewardCard()
	rewardShowing = function()
		return rewardCard.Visible
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local function rescale()
		local v = gui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		local scale = Input.uiScale(v, H.ScaleMin)
		uiScale.Scale = scale
		-- keep the panel on screen (with room for the touch buttons below it) on short screens
		local virtualH = v.Y / scale
		local width = 800
		if TOUCH then
			-- the touch buttons live in the HUD's gui, which scales by its own UIScale: stay left of
			-- the JUMP disc (its left edge is 320 HUD px from the right) in real pixels
			local hudScale = math.clamp(math.min(v.X / 1280, v.Y / 720), H.ScaleMin, H.ScaleMax)
			width = math.clamp(math.floor((v.X - 320 * hudScale - 12) / scale - 16), 560, 800)
			-- reward card: below the toast, its bottom above the touch button cluster (DIVE, cam, BOOST)
			local bottom = (v.Y - H.Touch.ClusterTop * hudScale) / scale
			rewardCard.Position = UDim2.fromOffset(660, math.clamp(bottom - 300 - 8, 60, 110))
		end
		layoutPanel(width, math.clamp(virtualH - 60, 330, 470))
	end
	rescale()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

	local function onData()
		refreshCounter()
		if panel.Visible then
			panelBread.Text = CURRENCY_ICON .. " " .. fmt(num(player:GetAttribute("Bread")))
			refreshAction()
			refreshPreview()
			refreshGrid()
		end
	end
	for _, attr in { "Bread", "Owned", "Vip", "EquipHat", "EquipColor", "EquipTrail", "EquipDunk", "EquipCelebration", "DataReady", "DataWarning" } do
		player:GetAttributeChangedSignal(attr):Connect(onData)
	end
	refreshCounter()
	-- the goal moment and replay belong to the REPLAY badge (top right): the counter steps aside
	task.spawn(function()
		local match = ReplicatedStorage:WaitForChild("Match")
		local function refreshCounterVisible()
			local st = match:GetAttribute("State")
			counter.Visible = not ((st == "Replay" or st == "Goal") and player:GetAttribute("InMatch") == true)
		end
		match:GetAttributeChangedSignal("State"):Connect(refreshCounterVisible)
		player:GetAttributeChangedSignal("InMatch"):Connect(refreshCounterVisible)
		refreshCounterVisible()
	end)
	local function warnData()
		local w = player:GetAttribute("DataWarning")
		if type(w) == "string" and w ~= "" then
			showToast(w, false)
		end
	end
	player:GetAttributeChangedSignal("DataWarning"):Connect(warnData)
	warnData()

	Net.get(Net.ToClient.ShopResult).OnClientEvent:Connect(function(ok: unknown, message: unknown)
		if type(message) == "string" then
			showToast(message, ok == true)
		end
		if ok == true then
			Audio.play("Purchase")
		end
	end)
	Net.get(Net.ToClient.Reward).OnClientEvent:Connect(showReward)

	-- B toggles the shop on a keyboard
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.B then
			openShop(not panel.Visible)
		end
	end)

	-- turn the preview duck
	RunService.RenderStepped:Connect(function(dt: number)
		if not panel.Visible then
			return
		end
		spinAngle += dt * 0.8
		local model = previewModel
		if model and model.PrimaryPart then
			model:PivotTo(CFrame.Angles(0, spinAngle, 0))
		end
		previewCam.CFrame = CFrame.lookAt(Vector3.new(0, 2.6, -11), Vector3.new(0, 1.2, 0))
	end)
end

return ShopUi
