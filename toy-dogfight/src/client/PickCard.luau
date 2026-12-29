--!strict
-- Level choices: two looks side by side, live in 3D, and one of them is yours.
--   PickCard.open()             from the LOOKS page, never in flight
--   PickCard.waiting(): number  choices left to make
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local Ui = require(Shared.Config.Ui)
local Bold = require(script.Parent.Bold)
local UiKit = require(script.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local PickCard = {}

local KIND: { [string]: string } = { Paint = "Paint", Decal = "Sticker", Trail = "Trail", Burst = "Burst", Propeller = "Propeller" }

type Offer = { item: Kits.Cosmetic, holder: any, fade: any, step: (number) -> (), button: UiKit.Button }
local screen: UiKit.Screen?
local link: RBXScriptConnection?
local offers: { Offer } = {}
local later: UiKit.Button
local busy = false
local serial = 0

local function find(id: string): Kits.Cosmetic?
	for _, item in Kits.Cosmetics do
		if item.id == id then
			return item
		end
	end
	return nil
end

function PickCard.waiting(): number
	local view = UiKit.profile
	return if view and view.pickOffer and #view.pickOffer > 0 then view.picks else 0
end

function PickCard.isOpen(): boolean
	return screen ~= nil
end

function PickCard.close()
	local s = screen
	if not s then
		return
	end
	screen = nil
	serial += 1
	if link then
		link:Disconnect()
		link = nil
	end
	table.clear(offers)
	s.gui:Destroy()
	UiKit.closed("Pick")
	UiKit.ctx.Home.refocus()
end

local build: (UiKit.Screen) -> ()

local function choose(mine: Offer)
	if busy then
		return
	end
	busy = true
	local at = serial
	local answer = UiKit.action("PickLook", { id = mine.item.id })
	busy = false
	local s = screen
	if not s or at ~= serial or not answer.ok then
		return
	end
	UiKit.sound("LevelPick")
	for _, offer in offers do
		if offer == mine then
			offer.fade.BackgroundTransparency = 1
			UiKit.pop(offer.holder, 1.1)
			local stamp = UiKit.stamp("YOURS", 34, C.goodUp, { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -14, 0, 16), ZIndex = 8 }, offer.holder, true)
			UiKit.pop(stamp, 1.9)
			offer.button.set("WEAR IT", "good", true)
		else
			UiKit.tween(offer.fade, 0.3, { BackgroundTransparency = 0.3 })
			offer.button.set(nil, nil, false)
			offer.button.gui.Visible = false
		end
	end
	UiKit.confetti(s.root, 34)
	later.set(if (answer.picks or 0) > 0 then "NEXT CHOICE" else "DONE", if (answer.picks or 0) > 0 then "brass" else "navy")
	mine.item = table.clone(mine.item)
	mine.item.price = 0 -- from here on the button wears it
end

local function press(offer: Offer)
	if offer.item.price > 0 then
		choose(offer)
	elseif not busy then
		busy = true
		local answer = UiKit.action("Equip", { slot = offer.item.slot, id = offer.item.id })
		busy = false
		if answer.ok and screen then
			UiKit.sound("UiEquip")
			offer.button.set("WEARING IT", "navy", false)
		end
	end
end

build = function(s: UiKit.Screen)
	local view = UiKit.profile
	local root = s.root
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	table.clear(offers)
	UiKit.backdrop(root, 0.03)
	local tall = s.height >= 600
	local both = view and view.pickOffer and #view.pickOffer > 1
	UiKit.text(`PILOT LEVEL {if view then view.level else 1}`, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, if tall then 24 else 8), Size = UDim2.fromOffset(300, 24) }, root, "head", 18, C.mute, "Center")
	Bold.words(if both then "PICK ONE, KEEP IT" else "A LOOK FOR YOU", if tall then 52 else 40, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, if tall then 46 else 28), Size = UDim2.fromOffset(700, if tall then 64 else 50) }, root, Bold.white, "Center", nil, "title")
	local top = if tall then 126 else 86
	local high = math.min(s.height - top - 100, 440)
	local wide = math.min((s.width - 76) / 2, 480)
	local ids = (view and view.pickOffer) or {}
	for i, id in ids do
		local item = find(id)
		if item then
			local holder = UiKit.group({
				Name = "Choice" .. i,
				AnchorPoint = V2(0.5, 0),
				Position = UDim2.new(0.5, if #ids == 1 then 0 else (i * 2 - 3) * (wide / 2 + 10), 0, top),
				Size = UDim2.fromOffset(wide, high),
			}, root)
			UiKit.shadow(holder, 14, 1)
			UiKit.mat(holder)
			local stage = UiKit.view({ Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -82), ZIndex = 2 }, nil, { spin = true, fov = 24, margin = 1, aspect = (wide - 16) / math.max(high - 82, 60) }, holder)
			local foot = UiKit.new("Frame", { AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 78), BackgroundColor3 = C.ink, BackgroundTransparency = 0.3, ZIndex = 3 }, holder)
			UiKit.corner(foot, 14)
			UiKit.text(item.name, { Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -186, 0, 34), TextTruncate = Enum.TextTruncate.AtEnd }, foot, "display", 27)
			UiKit.text(KIND[item.slot], { Position = UDim2.fromOffset(18, 44), Size = UDim2.fromOffset(84, 22) }, foot, "body", 15, C.mute)
			UiKit.price(UiKit.comma(item.price), 17, C.brassUp, { Position = UDim2.fromOffset(98, 44), Size = UDim2.fromOffset(90, 22) }, foot, "Start")
			local fade = UiKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 1, ZIndex = 6 }, holder)
			UiKit.corner(fade, 14)
			local offer: Offer
			local button = UiKit.button({
				text = "PICK",
				kind = "brass",
				size = 26,
				onClick = function()
					press(offer)
				end,
				props = { Name = "Pick" .. i, AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(146, 62) },
			}, foot)
			offer = { item = item, holder = holder, fade = fade, step = UiKit.ctx.ShopUi.dress(stage, item), button = button }
			table.insert(offers, offer)
			UiKit.pop(holder, 0.8, 0.4)
		end
	end
	later = UiKit.button({
		text = "LATER",
		kind = "navy",
		size = 20,
		onClick = function()
			if PickCard.waiting() > 0 and later.label.Text == "NEXT CHOICE" and screen then
				build(screen)
			else
				PickCard.close()
			end
		end,
		props = { Name = "Later", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + high + 20), Size = UDim2.fromOffset(180, Ui.Touch) },
	}, root)
	UiKit.focus(if offers[1] then offers[1].button.gui else later.gui)
end

function PickCard.open()
	if screen or PickCard.waiting() == 0 or UiKit.ctx.Hud.isVisible() then
		return
	end
	local s = UiKit.screen("Pick", 60)
	screen = s
	UiKit.sound("UiOpen")
	UiKit.open("Pick", PickCard.close)
	s.fit(function()
		build(s)
	end, function()
		if PickCard.waiting() == 0 then
			PickCard.close() -- the choice was made: nothing left to show
		end
	end)
	local clock = 0
	link = RunService.RenderStepped:Connect(function(dt: number)
		clock += dt
		for _, offer in offers do
			offer.step(clock)
		end
	end)
end

return PickCard
