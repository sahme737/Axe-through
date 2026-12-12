--!strict
-- HUD, pop-up banners, Trails / Aura / Rebirth menus and the axe-shop pad labels.
-- Layout is designed at 1280x720 (the trailer's resolution) and scaled with UIScale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local CameraRig = require(script.Parent.CameraRig)
local AxeOrbit = require(script.Parent.AxeOrbit)
local J = Config.Juice

local P = Config.Palette
local player = Players.LocalPlayer

local Hud = {}

local screen: ScreenGui
local refreshers: { () -> () } = {}

local function attr(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function ownedSet(name: string): { [number]: boolean }
	local set = {}
	local raw = player:GetAttribute(name)
	if type(raw) == "string" then
		for piece in string.gmatch(raw, "%d+") do
			set[tonumber(piece) :: number] = true
		end
	end
	return set
end

local function refreshAll()
	for _, fn in refreshers do
		fn()
	end
end

----------------------------------------------------------------------
-- Banners (centre stack): "Speed x1.4!", "Return +3 Wins", "Bought Frost Axe!"
----------------------------------------------------------------------
local bannerStack: Frame

local function banner(text: string, color: Color3, height: number, sub: string?, keep: boolean?)
	-- keep the middle of the screen readable: drop the oldest when too many stack up.
	-- A `keep` banner (a rare headline like FIELD CLEARED) is never the one dropped.
	local live: { Instance } = {}
	local kept = 0
	for _, child in bannerStack:GetChildren() do
		if child:IsA("Frame") then
			if child:GetAttribute("Keep") then
				kept += 1
			else
				table.insert(live, child)
			end
		end
	end
	for i = 1, #live + kept - (Config.Ui.MaxBanners - 1) do
		if live[i] then
			live[i]:Destroy()
		end
	end
	local holder = Instance.new("Frame")
	if keep then
		holder:SetAttribute("Keep", true)
	end
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, height + (if sub then 22 else 0))
	holder.Parent = bannerStack
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	if sub then
		Ui.text(holder, { Text = sub, Size = UDim2.new(1, 0, 0, 22), Color = P.UiText, Stroke = 2.5 })
	end
	local label = Ui.text(holder, { Text = text, Size = UDim2.new(1, 0, 0, height), Position = UDim2.fromOffset(0, if sub then 20 else 0), Color = color })
	Ui.pop(scale)
	task.delay(1.6, function()
		local fade = TweenService:Create(label, TweenInfo.new(0.35), { TextTransparency = 1 })
		fade:Play()
		for _, d in holder:GetDescendants() do
			if d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			elseif d:IsA("TextLabel") and d ~= label then
				TweenService:Create(d, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			end
		end
		fade.Completed:Wait()
		holder:Destroy()
	end)
end

-- Shared with the other HUD controllers (Juice, Race).
function Hud.banner(text: string, color: Color3, height: number, sub: string?, keep: boolean?)
	banner(text, color, height, sub, keep)
end

local rootFrame: Frame? = nil
function Hud.root(): Frame
	return rootFrame :: Frame
end

----------------------------------------------------------------------
-- Level-up splash
----------------------------------------------------------------------
local levelSplash: Frame
local levelScale: UIScale
local levelLine: TextLabel
local axeLine: TextLabel
local axePill: Frame
local splashToken = 0

local function buildLevelSplash(root: Frame)
	levelSplash = Instance.new("Frame")
	levelSplash.BackgroundTransparency = 1
	levelSplash.AnchorPoint = Vector2.new(0.5, 0)
	levelSplash.Position = UDim2.new(0.5, 0, 0, 128)
	levelSplash.Size = UDim2.fromOffset(520, 200)
	levelSplash.Visible = false
	levelSplash.Parent = root
	levelScale = Instance.new("UIScale")
	levelScale.Parent = levelSplash
	Ui.text(levelSplash, { Text = "LEVEL UP!", Size = UDim2.new(1, 0, 0, 78), Color = P.UiYellow, Stroke = 4 })
	levelLine = Ui.text(levelSplash, { Text = "", Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 84) })
	levelLine.RichText = true
	axePill = Instance.new("Frame")
	axePill.AnchorPoint = Vector2.new(0.5, 0)
	axePill.Position = UDim2.new(0.5, 0, 0, 140)
	axePill.Size = UDim2.fromOffset(240, 36)
	axePill.BackgroundColor3 = P.UiGreen
	axePill.Parent = levelSplash
	Ui.corner(axePill, 18)
	Ui.stroke(axePill, 2.5, P.UiStroke, true)
	axeLine = Ui.text(axePill, { Text = "", Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.1), Stroke = 2 })
end

local function showLevelUp(oldLevel: number, newLevel: number, axesGained: number, total: number)
	splashToken += 1
	local token = splashToken
	levelLine.Text = string.format('Level <font color="#B4B4B4">%d</font> <font color="#7CFF5A">▸ %d</font>', oldLevel, newLevel)
	axePill.Visible = axesGained > 0
	axeLine.Text = string.format("🪓 +%d Axe! Total: %d", axesGained, total)
	levelSplash.Visible = true
	Ui.pop(levelScale)
	Effects.levelUp()
	Audio.play("LevelUp")
	task.delay(2.2, function()
		if token == splashToken then
			levelSplash.Visible = false
		end
	end)
end

----------------------------------------------------------------------
-- Menus
----------------------------------------------------------------------
local openMenu: Frame? = nil

local function closeMenus()
	if openMenu then
		openMenu.Visible = false
		openMenu = nil
	end
end

local function makePanel(root: Frame, title: string, icon: string, subtitle: string, size: Vector2): (Frame, Frame)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.47)
	panel.Size = UDim2.fromOffset(size.X, size.Y)
	panel.BackgroundColor3 = P.UiPanel
	panel.Visible = false
	panel.ZIndex = 10
	panel.Parent = root
	Ui.corner(panel, 12)
	Ui.stroke(panel, 3, P.UiStroke, true)
	Ui.gradient(panel, P.UiPanel, P.UiPanelDark, 90)
	Ui.text(panel, { Text = icon .. " " .. title, Size = UDim2.fromOffset(300, 38), Position = UDim2.fromOffset(16, 8), Align = Enum.TextXAlignment.Left, ZIndex = 11 })
	Ui.text(panel, { Text = subtitle, Size = UDim2.new(1, -32, 0, 24), Position = UDim2.fromOffset(16, 46), Align = Enum.TextXAlignment.Left, Stroke = 1.5, ZIndex = 11 })
	local close = Ui.button(panel, "X", P.UiRed, UDim2.fromOffset(64, 64), UDim2.new(1, -46, 0, -18)) -- ~32 px on phones
	close.ZIndex = 12
	close.Activated:Connect(closeMenus)

	local body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 78)
	body.Size = UDim2.new(1, -24, 1, -90)
	body.ScrollBarThickness = 6
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ZIndex = 11
	body.Parent = panel
	return panel, body
end

local function toggleMenu(menu: Frame)
	Audio.play("Click")
	if openMenu == menu then
		closeMenus()
		return
	end
	closeMenus()
	menu.Visible = true
	openMenu = menu
	local s = menu:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = menu
	Ui.pop(s :: UIScale)
end

-- Shared with the other HUD controllers (Goals): a menu panel in the house style, and
-- the one-menu-at-a-time toggle.
function Hud.panel(title: string, icon: string, subtitle: string, size: Vector2): (Frame, Frame)
	return makePanel(Hud.root(), title, icon, subtitle, size)
end

function Hud.toggle(menu: Frame)
	toggleMenu(menu)
end

local function buildBoostMenu(root: Frame, kind: string, list: { Config.BoostDef }, icon: string, effectText: string): Frame
	local panel, body = makePanel(root, kind .. "s", icon, kind .. "s boost your " .. effectText .. ". Buy them with Wins.", Vector2.new(540, math.min(420, 96 + math.ceil(#list / 3) * 140)))
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(162, 132)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = body
	local buyRemote = Net.get(if kind == "Trail" then Net.ToServer.BuyTrail else Net.ToServer.BuyAura)
	local equipRemote = Net.get(if kind == "Trail" then Net.ToServer.EquipTrail else Net.ToServer.EquipAura)
	local ownedAttr = "Owned" .. kind .. "s"
	local equippedAttr = "Equipped" .. kind

	for i, def in list do
		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.BackgroundColor3 = P.UiCard
		card.ZIndex = 12
		card.Parent = body
		Ui.corner(card, 8)
		local cardStroke = Ui.stroke(card, 2, Config.RarityColors[def.Rarity] or P.UiText, true)
		local bar = Instance.new("Frame")
		bar.Position = UDim2.fromOffset(8, 6)
		bar.Size = UDim2.new(1, -16, 0, 12)
		bar.BackgroundColor3 = Color3.new(1, 1, 1)
		bar.ZIndex = 13
		bar.Parent = card
		Ui.corner(bar, 6)
		Ui.gradient(bar, def.ColorA, def.ColorB, 0)
		Ui.text(card, { Text = def.Name, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 20), ZIndex = 13, Stroke = 2 })
		Ui.text(card, { Text = def.Rarity, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 45), ZIndex = 13, Stroke = 1.5,
			Color = Config.RarityColors[def.Rarity] })
		Ui.text(card, { Text = Formulas.mult(def.Mult) .. " " .. effectText, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 67), ZIndex = 13, Stroke = 1.5,
			Color = P.UiYellow })
		local btn = Ui.button(card, "", P.UiBlue, UDim2.new(1, -16, 0, 32), UDim2.new(0, 8, 1, -38))
		btn.ZIndex = 13

		btn.Activated:Connect(function()
			local owned = ownedSet(ownedAttr)
			if owned[i] then
				local equipped = attr(equippedAttr, 0)
				equipRemote:FireServer(if equipped == i then 0 else i)
			else
				buyRemote:FireServer(i)
			end
		end)

		table.insert(refreshers, function()
			local owned = ownedSet(ownedAttr)
			local equipped = attr(equippedAttr, 0)
			if equipped == i then
				btn.Text = "Equipped"
				btn.BackgroundColor3 = P.UiGreen
				cardStroke.Thickness = 3
			elseif owned[i] then
				btn.Text = "Equip"
				btn.BackgroundColor3 = P.UiBlue
				cardStroke.Thickness = 2
			else
				btn.Text = "🏆 " .. Formulas.short(def.Cost)
				btn.BackgroundColor3 = if attr("Wins", 0) >= def.Cost then P.UiBlue else P.UiGray
				cardStroke.Thickness = 2
			end
		end)
	end
	return panel
end

local function buildRebirthMenu(root: Frame): Frame
	local panel, body = makePanel(root, "Rebirth", "🔄", "Go back to Level 1 for a permanent Axe Power boost.", Vector2.new(460, 320))
	body.ScrollingEnabled = false
	local multLine = Ui.text(body, { Text = "", Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 10), Color = P.UiRebirth, ZIndex = 12 })
	multLine.RichText = true
	local need = Ui.text(body, { Text = "", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 76), ZIndex = 12, Stroke = 2 })
	Ui.text(body, { Text = "Keeps your Wins, axes, trails and auras.", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 104),
		ZIndex = 12, Stroke = 1.5 })
	local btn = Ui.button(body, "Rebirth!", P.UiGreen, UDim2.new(0.7, 0, 0, 48), UDim2.new(0.15, 0, 0, 140))
	btn.ZIndex = 12
	-- two taps so a stray tap on a phone can't reset your run
	local armedUntil = 0
	btn.Activated:Connect(function()
		local lvl = attr("Level", 1)
		if lvl < Formulas.rebirthLevel(attr("Rebirths", 0)) then
			Net.get(Net.ToServer.Rebirth):FireServer() -- server replies with the requirement
			return
		end
		if os.clock() < armedUntil then
			armedUntil = 0
			btn.Text = "Rebirth!"
			Net.get(Net.ToServer.Rebirth):FireServer()
		else
			armedUntil = os.clock() + 3
			btn.Text = "Tap again to confirm"
			task.delay(3, function()
				if os.clock() >= armedUntil then
					btn.Text = "Rebirth!"
				end
			end)
		end
	end)
	table.insert(refreshers, function()
		local reb = attr("Rebirths", 0)
		local lvl = attr("Level", 1)
		local req = Formulas.rebirthLevel(reb)
		multLine.Text = string.format("%s  ▸  <b>%s</b>", Formulas.mult(Formulas.rebirthMult(reb)), Formulas.mult(Formulas.rebirthMult(reb + 1)))
		need.Text = string.format("Requires Level %d  (you are Level %d)", req, lvl)
		btn.BackgroundColor3 = if lvl >= req then P.UiGreen else P.UiGray
	end)
	return panel
end

----------------------------------------------------------------------
-- Daily reward and Robux store
----------------------------------------------------------------------
local function dailyReady(): boolean
	local readyAt = attr("DailyReadyAt", 0)
	return readyAt == 0 or workspace:GetServerTimeNow() >= readyAt
end

local function formatWait(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%dh %02dm", seconds // 3600, (seconds % 3600) // 60)
end

local function buildDailyMenu(root: Frame): Frame
	local panel, body = makePanel(root, "Daily Reward", "🎁", "Come back every day. Day 7 is the big one!", Vector2.new(560, 330))
	body.ScrollingEnabled = false
	local rewards = Config.Daily.Rewards
	local tiles: { Frame } = {}
	local tileW = 70
	for day = 1, #rewards do
		local tile = Instance.new("Frame")
		tile.Size = UDim2.fromOffset(tileW - 6, 96)
		tile.Position = UDim2.fromOffset((day - 1) * tileW + 6, 6)
		tile.BackgroundColor3 = P.UiCard
		tile.ZIndex = 12
		tile.Parent = body
		Ui.corner(tile, 8)
		Ui.stroke(tile, 2, P.UiStroke, true)
		Ui.text(tile, { Text = "Day " .. day, Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 4), ZIndex = 13, Stroke = 2 })
		Ui.text(tile, { Text = if day == #rewards then "🏆🏆" else "🏆", Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 30), ZIndex = 13, Stroke = 0 })
		local amount = Ui.text(tile, { Text = "", Name = "Amount", Size = UDim2.new(1, -4, 0, 24), Position = UDim2.fromOffset(2, 66), ZIndex = 13, Stroke = 2, Color = P.UiYellow })
		amount.Name = "Amount"
		table.insert(tiles, tile)
	end
	local status = Ui.text(body, { Text = "", Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 112), ZIndex = 12, Stroke = 2 })
	local btn = Ui.button(body, "Claim!", P.UiGreen, UDim2.new(0.6, 0, 0, 50), UDim2.new(0.2, 0, 0, 152))
	btn.ZIndex = 12
	btn.Activated:Connect(function()
		if dailyReady() then
			Net.get(Net.ToServer.ClaimDaily):FireServer()
		end
	end)
	local function refresh()
		local nextDay = attr("DailyDay", 1)
		local perPlant = Formulas.zoneWins(attr("BestZone", 1))
		for day, tile in tiles do
			local amountLabel = tile:FindFirstChild("Amount") :: TextLabel?
			if amountLabel then
				amountLabel.Text = Formulas.short(rewards[day] * perPlant)
			end
			tile.BackgroundColor3 = if day == nextDay then P.UiGreen elseif day < nextDay then P.UiGray else P.UiCard
		end
		if dailyReady() then
			status.Text = "Day " .. nextDay .. " reward is ready!"
			btn.Text = "Claim!"
			btn.BackgroundColor3 = P.UiGreen
		else
			status.Text = "Next reward in " .. formatWait(attr("DailyReadyAt", 0) - workspace:GetServerTimeNow())
			btn.Text = "Come back later"
			btn.BackgroundColor3 = P.UiGray
		end
	end
	table.insert(refreshers, refresh)
	task.spawn(function()
		while true do
			task.wait(30)
			if panel.Visible then
				refresh()
			end
		end
	end)
	return panel
end

-- Kind: "Pass" | "Product" | "Skin" (a cosmetic pass; Skin = its index in Config.AxeSkins)
type StoreItem = { Id: number, Name: string, Text: string, Kind: string, Attr: string?, Skin: number? }

local function storeItems(): { StoreItem }
	local Pa, Pr = Config.Passes, Config.Products
	local items: { StoreItem } = {
		{ Id = Pr.Boost15.Id, Name = Pr.Boost15.Name, Text = Pr.Boost15.Text, Kind = "Product" },
		{ Id = Pa.DoubleWins.Id, Name = Pa.DoubleWins.Name, Text = Pa.DoubleWins.Text, Kind = "Pass", Attr = "HasDoubleWins" },
		{ Id = Pa.ExtraAxe.Id, Name = Pa.ExtraAxe.Name, Text = Pa.ExtraAxe.Text, Kind = "Pass", Attr = "HasExtraAxe" },
		{ Id = Pa.AutoCollect.Id, Name = Pa.AutoCollect.Name, Text = Pa.AutoCollect.Text, Kind = "Pass", Attr = "HasAutoCollect" },
		{ Id = Pa.TurboSpin.Id, Name = Pa.TurboSpin.Name, Text = Pa.TurboSpin.Text, Kind = "Pass", Attr = "HasTurboSpin" },
		{ Id = Pa.Vip.Id, Name = Pa.Vip.Name, Text = Pa.Vip.Text, Kind = "Pass", Attr = "HasVip" },
		{ Id = Pa.FastWalk.Id, Name = Pa.FastWalk.Name, Text = Pa.FastWalk.Text, Kind = "Pass", Attr = "HasFastWalk" },
		{ Id = Pr.WinsPack.Id, Name = Pr.WinsPack.Name, Text = Pr.WinsPack.Text, Kind = "Product" },
		{ Id = Pr.WinsPackBig.Id, Name = Pr.WinsPackBig.Name, Text = Pr.WinsPackBig.Text, Kind = "Product" },
		{ Id = Pr.WinsPackHuge.Id, Name = Pr.WinsPackHuge.Name, Text = Pr.WinsPackHuge.Text, Kind = "Product" },
		{ Id = Pr.Boost5.Id, Name = Pr.Boost5.Name, Text = Pr.Boost5.Text, Kind = "Product" },
	}
	for i, skin in Config.AxeSkins do
		table.insert(items, { Id = skin.PassId, Name = skin.Name .. " Axes", Text = "A " .. skin.Name .. " look for your axes. Looks only, same Power.", Kind = "Skin", Skin = i })
	end
	return items
end

local function storeEnabled(): boolean
	for _, item in storeItems() do
		if item.Id ~= 0 then
			return true
		end
	end
	return false
end

local function skinOwned(index: number): boolean
	return ownedSet("OwnedSkins")[index] == true
end

local function buildStoreMenu(root: Frame): Frame
	local panel, body = makePanel(root, "Store", "💎", "Support the game and go faster.", Vector2.new(540, 420))
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(162, 220)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = body
	-- optional rewarded ad (Roblox only offers it to eligible players; otherwise it stays hidden)
	if Config.Ads.Enabled and Config.Products.Boost5.Id ~= 0 then
		-- a grid cell like the other cards, so its text wraps big enough for phones
		local adBtn = Ui.button(body, "📺 " .. Config.Ads.Text, P.UiBlue, UDim2.new(1, -8, 0, 48))
		adBtn.TextWrapped = true
		adBtn.LayoutOrder = 0
		adBtn.ZIndex = 13
		adBtn.Visible = false
		local function checkAd()
			task.spawn(function()
				local ok, result = pcall(function()
					return game:GetService("AdService"):GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
				end)
				local ready = attr("AdReadyAt", 0) <= workspace:GetServerTimeNow()
				adBtn.Visible = ready and ok and type(result) == "table" and result.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
			end)
		end
		panel:GetPropertyChangedSignal("Visible"):Connect(function()
			if panel.Visible then
				checkAd()
			end
		end)
		adBtn.Activated:Connect(function()
			adBtn.Visible = false
			Net.get(Net.ToServer.RequestAd):FireServer()
		end)
	end
	local items = storeItems()
	for i, item in items do
		if item.Id == 0 then
			continue
		end
		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.BackgroundColor3 = P.UiCard
		card.ZIndex = 12
		card.Parent = body
		Ui.corner(card, 8)
		Ui.stroke(card, 2, P.UiYellow, true)
		Ui.text(card, { Text = item.Name, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 8), ZIndex = 13, Color = P.UiYellow })
		local desc = Ui.text(card, { Text = item.Text, Size = UDim2.new(1, -12, 0, 110), Position = UDim2.fromOffset(6, 44), ZIndex = 13, Stroke = 1.5 })
		desc.TextWrapped = true
		local btn = Ui.button(card, "...", P.UiGreen, UDim2.new(1, -16, 0, 40), UDim2.new(0, 8, 1, -48))
		btn.ZIndex = 13
		local price = "Buy"
		task.spawn(function()
			local infoType = if item.Kind == "Product" then Enum.InfoType.Product else Enum.InfoType.GamePass
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(item.Id, infoType)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				price = "R$ " .. info.PriceInRobux
			end
			refreshAll() -- every card's refresher picks the price up
		end)
		btn.Activated:Connect(function()
			if item.Kind == "Skin" then
				local index = item.Skin :: number
				if skinOwned(index) then
					-- tap again to take it off
					Net.get(Net.ToServer.EquipSkin):FireServer(if attr("EquippedSkin", 0) == index then 0 else index)
				else
					MarketplaceService:PromptGamePassPurchase(player, item.Id)
				end
			elseif item.Kind == "Pass" then
				if item.Attr and player:GetAttribute(item.Attr) == true then
					return
				end
				MarketplaceService:PromptGamePassPurchase(player, item.Id)
			else
				MarketplaceService:PromptProductPurchase(player, item.Id)
			end
		end)
		if item.Kind == "Skin" then
			local index = item.Skin :: number
			table.insert(refreshers, function()
				if skinOwned(index) then
					local on = attr("EquippedSkin", 0) == index
					btn.Text = if on then "Equipped" else "Equip"
					btn.BackgroundColor3 = if on then P.UiGray else P.UiBlue
				else
					btn.Text = price
					btn.BackgroundColor3 = P.UiGreen
				end
			end)
		elseif item.Attr then
			local attrName = item.Attr :: string
			table.insert(refreshers, function()
				if player:GetAttribute(attrName) == true then
					btn.Text = "Owned"
					btn.BackgroundColor3 = P.UiGray
				else
					btn.Text = price
					btn.BackgroundColor3 = P.UiGreen
				end
			end)
		else
			table.insert(refreshers, function()
				btn.Text = price
			end)
		end
	end
	return panel
end

----------------------------------------------------------------------
-- Left-side menu buttons with red "!" dots
----------------------------------------------------------------------
local function sideButton(root: Frame, y: number, icon: string, label: string, a: Color3, b: Color3, right: boolean?): (TextButton, Frame)
	local btn = Instance.new("TextButton")
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.Size = UDim2.fromOffset(88, 88) -- >= 44 px at UIScale 0.5
	if right then
		btn.AnchorPoint = Vector2.new(1, 0)
		btn.Position = UDim2.new(1, -12, 0, y)
	else
		btn.Position = UDim2.fromOffset(12, y)
	end
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.Parent = root
	Ui.corner(btn, 10)
	Ui.stroke(btn, 3, P.UiStroke, true)
	Ui.gradient(btn, a, b, 90)
	local ic = Instance.new("TextLabel")
	ic.BackgroundTransparency = 1
	ic.Size = UDim2.new(1, 0, 0.6, 0)
	ic.Position = UDim2.fromScale(0, 0.04)
	ic.Text = icon
	ic.TextScaled = true
	ic.Font = Config.Ui.Font
	ic.Parent = btn
	Ui.text(btn, { Text = label, Size = UDim2.new(1, 4, 0.32, 0), Position = UDim2.new(0, -2, 0.64, 0), Stroke = 2 })
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(24, 24)
	dot.Position = UDim2.new(1, -14, 0, -8)
	dot.BackgroundColor3 = P.UiRed
	dot.Visible = false
	dot.Parent = btn
	Ui.corner(dot, 12)
	Ui.stroke(dot, 2, Color3.new(1, 1, 1), true)
	Ui.text(dot, { Text = "!", Size = UDim2.fromScale(1, 1), Stroke = 1.5 })
	return btn, dot
end

-- The fourth slot of the left-hand column (under Rebirth, Trails, Aura; it ends at 476,
-- above the thumbstick), for a button another controller adds (PalView). The right-hand
-- column is full: Daily, Store, then the This Server board.
function Hud.leftButton(icon: string, label: string, a: Color3, b: Color3): (TextButton, Frame)
	return sideButton(Hud.root(), 388, icon, label, a, b)
end

local function anyAffordable(list: { Config.BoostDef }, ownedAttr: string): boolean
	local wins = attr("Wins", 0)
	local owned = ownedSet(ownedAttr)
	for i, def in list do
		if not owned[i] and wins >= def.Cost then
			return true
		end
	end
	return false
end

----------------------------------------------------------------------
-- Axe shop pad labels + tint (per player, so done locally)
----------------------------------------------------------------------
local function setupPads()
	task.spawn(function()
		local map = workspace:WaitForChild("Map")
		local shop = map:WaitForChild("AxeShop")
		local displays: { [number]: Model } = {}
		local pads: { [number]: BasePart } = {}
		local function scan()
			for _, child in shop:GetChildren() do
				local idx = child:GetAttribute("AxeIndex")
				if type(idx) == "number" then
					if child:IsA("BasePart") then
						pads[idx] = child
					elseif child:IsA("Model") then
						displays[idx] = child
					end
				end
			end
		end
		scan()
		local function complete(): boolean
			for i = 1, #Config.Axes do
				local d = displays[i]
				if pads[i] == nil or d == nil or d:FindFirstChildWhichIsA("BasePart") == nil then
					return false
				end
			end
			return true
		end
		while not complete() do
			task.wait(0.5)
			scan()
		end
		for i, def in Config.Axes do
			local pad = pads[i]
			local display = displays[i]
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.new(7, 0, 2.7, 0) -- studs, so it shrinks with the screen and fits the 9.5-stud pad spacing
			-- StudsOffsetWorldSpace follows the adornee's rotation, and the axe handle is
			-- tipped over, so lift the label in camera space (screen up) instead
			gui.StudsOffset = Vector3.new(0, 4.5, 0)
			gui.AlwaysOnTop = true -- the hedge behind the shop would hide it
			gui.LightInfluence = 0
			gui.MaxDistance = 70 -- AlwaysOnTop, so keep it from showing from the lane
			gui.Adornee = display.PrimaryPart or display:FindFirstChildWhichIsA("BasePart")
			gui.ResetOnSpawn = false
			gui.Parent = player:WaitForChild("PlayerGui")
			Ui.text(gui, { Text = Formulas.short(def.Power) .. " Power", Size = UDim2.new(1, 0, 0.5, 0) })
			local status = Ui.text(gui, { Text = "", Size = UDim2.new(1, 0, 0.45, 0), Position = UDim2.fromScale(0, 0.52) })
			table.insert(refreshers, function()
				local owned = ownedSet("OwnedAxes")
				local equipped = attr("EquippedAxe", 1)
				if equipped == i then
					status.Text = "EQUIPPED"
					status.TextColor3 = P.UiNextAxe
					pad.Color = P.PadEquipped
					pad.Material = Enum.Material.SmoothPlastic
				elseif owned[i] then
					status.Text = "OWNED"
					status.TextColor3 = P.UiYellow
					pad.Color = P.PadOwned
					pad.Material = Enum.Material.SmoothPlastic
				else
					status.Text = Formulas.short(def.Cost) .. " Wins"
					status.TextColor3 = P.UiYellow
					pad.Color = P.PadLocked
					pad.Material = Enum.Material.SmoothPlastic
				end
			end)
		end
		refreshAll()
	end)
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
function Hud.start()
	screen = Instance.new("ScreenGui")
	screen.Name = "AxeHud"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = false -- keep the HUD clear of Roblox's top-bar buttons
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = player:WaitForChild("PlayerGui")

	-- design-space root scaled to the viewport
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(1280, 720)
	root.Parent = screen
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = root
	local function rescale()
		local vp = screen.AbsoluteSize
		if vp.X < 1 or vp.Y < 1 then
			return
		end
		local s = math.min(vp.X / 1280, vp.Y / 720)
		uiScale.Scale = math.clamp(s, Config.Ui.MinScale, 2)
		root.Size = UDim2.fromOffset(vp.X / uiScale.Scale, vp.Y / uiScale.Scale)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	rescale()
	rootFrame = root

	-- top-left Wins
	Ui.text(root, { Text = "🏆", Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(12, 10), Stroke = 0 })
	local winsLabel = Ui.text(root, { Text = "0", Size = UDim2.fromOffset(220, 44), Position = UDim2.fromOffset(70, 14), Align = Enum.TextXAlignment.Left })
	local winsTween = Instance.new("NumberValue")
	local shownWins = 0
	local winsTick: Tween? = nil
	winsTween.Changed:Connect(function(v: number)
		winsLabel.Text = Formulas.short(v)
	end)

	-- trophies fly from the player up into the Wins counter when Wins are banked
	local function flyCoins()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local camera = workspace.CurrentCamera
		if not hrp or not camera then
			return
		end
		local sp, onScreen = camera:WorldToScreenPoint(hrp.Position)
		if not onScreen then
			return
		end
		local s = uiScale.Scale
		local from = (Vector2.new(sp.X, sp.Y) - root.AbsolutePosition) / s
		for i = 1, J.FlyingCoins do
			task.delay((i - 1) * 0.04, function()
				local coin = Ui.text(root, { Text = "🏆", Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(from.X - 18, from.Y - 18), Stroke = 0, ZIndex = 30 })
				local jitter = Vector2.new((math.random() - 0.5) * 120, (math.random() - 0.5) * 80)
				local mid = from + jitter
				local t1 = TweenService:Create(coin, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(mid.X - 18, mid.Y - 18) })
				t1:Play()
				t1.Completed:Wait()
				local t2 = TweenService:Create(coin, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(20, 18), Size = UDim2.fromOffset(26, 26) })
				t2:Play()
				t2.Completed:Wait()
				coin:Destroy()
			end)
		end
	end
	local pendingLabel = Ui.text(root, { Text = "", Size = UDim2.fromOffset(440, 26), Position = UDim2.fromOffset(72, 58), Align = Enum.TextXAlignment.Left,
		Color = P.UiYellow, Stroke = 2 })

	-- settings gear: toggles floating numbers
	local gear = Instance.new("TextButton")
	gear.BackgroundTransparency = 1
	gear.Text = "⚙"
	gear.TextScaled = true
	gear.Font = Config.Ui.Font
	gear.TextColor3 = Color3.fromRGB(220, 230, 255)
	gear.AnchorPoint = Vector2.new(1, 0)
	gear.Position = UDim2.new(1, -12, 0, 10)
	gear.Size = UDim2.fromOffset(46, 46)
	gear.Parent = root
	-- tap cycles: numbers + shake -> numbers only -> nothing -> back (shake off helps
	-- players who get motion-sick)
	gear.Activated:Connect(function()
		if Effects.ShowNumbers and Effects.ShowShake then
			Effects.ShowShake = false
		elseif Effects.ShowNumbers then
			Effects.ShowNumbers = false
		else
			Effects.ShowNumbers = true
			Effects.ShowShake = true
		end
		banner(string.format("Numbers %s · Shake %s", if Effects.ShowNumbers then "ON" else "OFF", if Effects.ShowShake then "ON" else "OFF"), P.UiText, 30)
	end)

	-- left buttons
	local rebirthBtn, rebirthDot = sideButton(root, 88, "🔄", "Rebirth", Color3.fromRGB(120, 200, 255), Color3.fromRGB(40, 110, 230))
	local trailsBtn, trailsDot = sideButton(root, 188, "💨", "Trails", Color3.fromRGB(190, 120, 255), Color3.fromRGB(100, 60, 220))
	local auraBtn, auraDot = sideButton(root, 288, "✨", "Aura", Color3.fromRGB(255, 210, 80), Color3.fromRGB(240, 140, 30))

	local trailsMenu = buildBoostMenu(root, "Trail", Config.Trails, "💨", "Axe Power")
	local auraMenu = buildBoostMenu(root, "Aura", Config.Auras, "✨", "XP")
	local rebirthMenu = buildRebirthMenu(root)
	trailsBtn.Activated:Connect(function()
		toggleMenu(trailsMenu)
	end)
	auraBtn.Activated:Connect(function()
		toggleMenu(auraMenu)
	end)
	rebirthBtn.Activated:Connect(function()
		toggleMenu(rebirthMenu)
	end)

	-- right side, under the gear: Daily reward and (only when ids are set) the Robux store
	local dailyBtn, dailyDot = sideButton(root, 64, "🎁", "Daily", Color3.fromRGB(120, 255, 160), Color3.fromRGB(30, 170, 90), true)
	local dailyMenu = buildDailyMenu(root)
	dailyBtn.Activated:Connect(function()
		toggleMenu(dailyMenu)
	end)
	table.insert(refreshers, function()
		dailyDot.Visible = dailyReady()
	end)
	task.spawn(function()
		while true do
			task.wait(30)
			dailyDot.Visible = dailyReady()
		end
	end)
	if storeEnabled() then
		local storeBtn = sideButton(root, 164, "💎", "Store", Color3.fromRGB(255, 160, 220), Color3.fromRGB(220, 60, 160), true)
		local storeMenu = buildStoreMenu(root)
		storeBtn.Activated:Connect(function()
			toggleMenu(storeMenu)
		end)
	end
	task.delay(Config.Daily.AutoOpenDelay, function()
		if dailyReady() and openMenu == nil then
			toggleMenu(dailyMenu)
		end
	end)

	-- banner stack
	bannerStack = Instance.new("Frame")
	bannerStack.BackgroundTransparency = 1
	bannerStack.AnchorPoint = Vector2.new(0.5, 0)
	bannerStack.Position = UDim2.new(0.5, 0, 0, 104)
	bannerStack.Size = UDim2.fromOffset(560, 260)
	bannerStack.Parent = root
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 2)
	list.Parent = bannerStack

	buildLevelSplash(root)

	-- bottom bar
	local bottom = Instance.new("Frame")
	bottom.BackgroundTransparency = 1
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -12)
	bottom.Size = UDim2.fromOffset(700, 110)
	bottom.Parent = root

	local speedLabel = Ui.text(bottom, { Text = "", Size = UDim2.fromOffset(200, 24), Position = UDim2.new(0.5, -100, 0, 0), Color = P.UiText, Stroke = 2.5 })
	local nextAxe = Ui.text(bottom, { Text = "", Size = UDim2.fromOffset(250, 26), Position = UDim2.fromOffset(0, 32), Align = Enum.TextXAlignment.Left, Stroke = 2.5 })
	nextAxe.RichText = true
	local totalAxe = Ui.text(bottom, { Text = "", Size = UDim2.fromOffset(240, 28), Position = UDim2.new(0.5, -120, 0, 30), Stroke = 2.5 })
	local rebirthLabel = Ui.text(bottom, { Text = "", Size = UDim2.fromOffset(210, 26), Position = UDim2.new(1, -210, 0, 32), Align = Enum.TextXAlignment.Right,
		Color = P.UiRebirth, Stroke = 2.5 })

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.Size = UDim2.new(1, 0, 0, 42)
	bar.BackgroundColor3 = P.UiBarBack
	bar.Parent = bottom
	Ui.corner(bar, 6)
	Ui.stroke(bar, 3, P.UiStroke, true)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	Ui.corner(fill, 6)
	Ui.gradient(fill, Color3.fromRGB(130, 245, 90), Color3.fromRGB(60, 190, 40), 90)
	local levelText = Ui.text(bar, { Text = "Level 1", Size = UDim2.new(0.5, -14, 0.78, 0), Position = UDim2.new(0, 14, 0.11, 0), Align = Enum.TextXAlignment.Left, ZIndex = 2 })
	local xpText = Ui.text(bar, { Text = "0/50", Size = UDim2.new(0.5, -14, 0.78, 0), Position = UDim2.new(0.5, 0, 0.11, 0), Align = Enum.TextXAlignment.Right, ZIndex = 2 })

	table.insert(refreshers, function()
		local level = attr("Level", 1)
		local xp = attr("Xp", 0)
		local need = Formulas.xpToNext(level)
		local wins = attr("Wins", 0)
		local pending = attr("PendingWins", 0)
		local speed = attr("SpeedMult", 1)
		local reb = attr("Rebirths", 0)
		-- the Wins counter ticks up instead of jumping
		if wins ~= shownWins then
			if winsTick then
				winsTick:Cancel()
				winsTick = nil
			end
			if wins > shownWins and shownWins > 0 then
				local t = TweenService:Create(winsTween, TweenInfo.new(J.CounterTickTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = wins })
				winsTick = t
				t:Play()
			else
				winsTween.Value = wins
				winsLabel.Text = Formulas.short(wins)
			end
			shownWins = wins
		end
		-- one line under the Wins counter that always says what to do next
		local owned = ownedSet("OwnedAxes")
		local nextAxeDef: Config.AxeDef? = nil
		for i, def in Config.Axes do
			if not owned[i] then
				nextAxeDef = def
				break
			end
		end
		if nextAxeDef and wins + pending >= nextAxeDef.Cost then
			pendingLabel.Text = "🪓 " .. nextAxeDef.Name .. " ready! Go home"
			pendingLabel.TextColor3 = P.UiNextAxe
		elseif pending > 0 then
			pendingLabel.Text = "+" .. Formulas.short(pending) .. " Wins: return to claim"
			pendingLabel.TextColor3 = P.UiYellow
		elseif nextAxeDef then
			pendingLabel.Text = string.format("Next: %s 🏆 %s/%s", nextAxeDef.Name, Formulas.short(wins), Formulas.short(nextAxeDef.Cost))
			pendingLabel.TextColor3 = P.UiText
		else
			pendingLabel.Text = ""
		end
		-- the Golden Rush countdown shares this row: stay clear of it while it shows
		local rush = workspace:GetAttribute("RushState")
		pendingLabel.Size = UDim2.fromOffset(if rush == "soon" or rush == "live" then 336 else 440, 26)
		levelText.Text = "Level " .. level
		xpText.Text = Formulas.short(xp) .. "/" .. Formulas.short(need)
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(xp / need, 0, 1), 1) }):Play()
		speedLabel.Text = if speed > 1 then "Speed " .. Formulas.mult(speed) else ""
		totalAxe.Text = "Total Axe: " .. attr("AxeCount", 1)
		local nextLvl = Formulas.nextAxeLevel(level)
		nextAxe.Text = if nextLvl then string.format('Next Axe: <font color="#8CFF5A">Level %d</font>', nextLvl) else "All axes unlocked!"
		rebirthLabel.Text = "Rebirth: " .. Formulas.mult(Formulas.rebirthMult(reb))
		trailsDot.Visible = anyAffordable(Config.Trails, "OwnedTrails")
		auraDot.Visible = anyAffordable(Config.Auras, "OwnedAuras")
		rebirthDot.Visible = level >= Formulas.rebirthLevel(reb)
	end)

	setupPads()

	-- react to state changes
	local watched = { "Level", "Xp", "Wins", "PendingWins", "SpeedMult", "Rebirths", "AxeCount", "EquippedAxe", "EquippedTrail", "EquippedAura",
		"OwnedAxes", "OwnedTrails", "OwnedAuras", "BestZone", "DailyReadyAt", "DailyDay", "HasDoubleWins", "HasAutoCollect",
		"HasExtraAxe", "HasVip", "HasFastWalk", "HasTurboSpin", "OwnedSkins", "EquippedSkin", "BoostEnds" }
	local queued = false
	for _, name in watched do
		player:GetAttributeChangedSignal(name):Connect(function()
			if not queued then
				queued = true
				task.defer(function()
					queued = false
					refreshAll()
				end)
			end
		end)
	end
	workspace:GetAttributeChangedSignal("RushState"):Connect(refreshAll)
	refreshAll()

	-- server events
	Net.get(Net.ToClient.Toast).OnClientEvent:Connect(function(text: string, kind: string)
		if kind == "auto" then
			banner(text, P.UiYellow, 26) -- small: Auto-Collect fires every few seconds
			return
		end
		local color = if kind == "bad" then Color3.fromRGB(255, 110, 110) elseif kind == "rebirth" then P.UiRebirth else P.UiNextAxe
		banner(text, color, 36)
		if kind == "rebirth" then
			Audio.play("Rebirth")
			-- wait for the teleport home to arrive, so the effects play where we are
			task.delay(0.3, function()
				Effects.levelUp()
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hrp then
					Effects.fireworks(hrp.Position)
				end
				if Effects.ShowShake then
					CameraRig.shake(J.ShakeRebirth, 0.5)
				end
			end)
		elseif kind == "bad" then
			Audio.play("Error")
		else
			Audio.play("Buy")
		end
	end)
	Net.get(Net.ToClient.Banked).OnClientEvent:Connect(function(amount: number)
		banner("+" .. Formulas.short(amount) .. " Wins", P.UiYellow, 46, "Return")
		Audio.play("Bank")
		flyCoins()
	end)
	Net.get(Net.ToClient.SpeedUp).OnClientEvent:Connect(function(mult: number)
		banner("Speed " .. Formulas.mult(mult) .. "!", P.UiYellow, 40)
		Audio.play("SpeedUp")
	end)
	Net.get(Net.ToClient.LevelUp).OnClientEvent:Connect(showLevelUp)
	Net.get(Net.ToClient.DailyClaimed).OnClientEvent:Connect(function(day: number, amount: number)
		banner("+" .. Formulas.short(amount) .. " Wins", P.UiYellow, 46, "Day " .. day .. " reward")
		Audio.play("Reward")
		Effects.levelUp()
		closeMenus()
	end)
	local lastMega = 0
	local lastShake = 0
	local lastWave = 0
	local lastOverkill = -math.huge
	Net.get(Net.ToClient.Chopped).OnClientEvent:Connect(function(batch: { number })
		local crit, golden, overkill = Effects.onChopped(batch)
		if overkill then
			-- the shockwave that flattens weak plants past the ring
			local now = os.clock()
			if now - lastWave >= 0.3 then
				lastWave = now
				local axes = attr("AxeCount", 1)
				Effects.shockwave(P.FootGlow, (Formulas.orbitRadius(axes) + Config.Orbit.HitPadding + Config.Overkill.ExtraRadius) * 2)
			end
			if now - lastOverkill >= Config.Overkill.BannerCooldown then
				lastOverkill = now
				banner("OVERKILL!", Color3.fromRGB(120, 230, 255), 50, "Too strong for this zone")
				Audio.play("Overkill")
			end
		end
		-- the chop sound climbs in pitch as the combo grows
		local combo = attr("Combo", 0)
		Audio.play("Chop", 1 + J.ComboPitchMax * math.clamp(combo / J.ComboPitchAt, 0, 1))
		local kills = #batch // 6
		if kills >= J.MegaChopKills and os.clock() - lastMega >= J.MegaCooldown then
			lastMega = os.clock()
			banner("MEGA CHOP!", Color3.fromRGB(255, 120, 60), 54, kills .. " at once")
			Effects.slowMo(J.MegaSlowMo, J.MegaSlowTime)
			if Effects.ShowShake then
				CameraRig.punch(J.FovPunch)
				CameraRig.shake(J.ShakeMega, J.ShakeTime * 1.5)
			end
		elseif Effects.ShowShake and (golden or crit) and os.clock() - lastShake >= J.ShakeCooldown then
			lastShake = os.clock()
			CameraRig.shake(if golden then J.ShakeGolden else J.ShakeCrit, J.ShakeTime)
		end
		if crit then
			AxeOrbit.hitPause(J.HitPause)
		end
		if golden then
			Audio.play("Gem")
		elseif crit then
			Audio.play("Crit")
		end
	end)
end

return Hud
