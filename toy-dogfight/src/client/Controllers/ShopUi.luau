--!strict
-- The paint shop: paints, stickers, trails, bursts and propellers, tried on your own plane before you pay in parts.
-- Sets and VIP for Robux have their own tab, which exists only when an id in Config/Shop is filled in.
--   ShopUi.open(slot?) / ShopUi.close()
--   ShopUi.dress(view, item): fn(clock)     the item on your own plane in any view; call the function every frame
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local PlaneModel = require(Shared.PlaneModel)
local Store = require(Shared.Config.Shop)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2, V3 = Vector2.new, Vector3.new
local ShopUi = {}

local SLOTS = {
	{ slot = "Paint", label = "PAINT" },
	{ slot = "Decal", label = "STICKERS" },
	{ slot = "Trail", label = "TRAILS" },
	{ slot = "Burst", label = "BURSTS" },
	{ slot = "Propeller", label = "PROPS" },
}
local FIELD: { [string]: string } = { Paint = "paint", Decal = "decal", Trail = "trail", Burst = "burst", Propeller = "propeller" }

local ctx: any
local screen: UiKit.Screen
local header: UiKit.Header
local opened, busy = false, false
local slot = "Paint"
local chosen: Kits.Cosmetic
local tabs: { [string]: UiKit.Button } = {}
local grid: any
type Tile = { item: Kits.Cosmetic, edge: any, state: any, price: any }
local tiles: { Tile } = {}
local builtFor = ""
local stage: UiKit.View
local name: any
local note: any
local priceBox: any
local setPrice: (string, Color3?) -> ()
local button: UiKit.Button
type Bit = { part: any, dir: Vector3, spin: Vector3, at: number }
local animate: ((number) -> ())? = nil
local clock = 0

local items: { [string]: { Kits.Cosmetic } } = {}
for _, item in Kits.Cosmetics do
	items[item.slot] = items[item.slot] or {}
	table.insert(items[item.slot], item)
end
for _, list in items do
	table.sort(list, function(a: Kits.Cosmetic, b: Kits.Cosmetic)
		return a.order < b.order
	end)
end

local function selling(): boolean
	for _, item in Store.Passes do
		if item.id ~= 0 then
			return true
		end
	end
	return false
end

local function lookWith(item: Kits.Cosmetic): (string, any)
	local id, look = UiKit.myLook()
	local worn: any = look
	worn[FIELD[item.slot]] = item.id
	if item.slot == "Paint" then
		worn.team = -1 -- Paints.Shop: the colour you buy; on a team's plane it may shift (Paints.forTeam)
	end
	return id, worn
end

-- Trails and bursts in 3D ------------------------------------------------------------------------------------

local function colorAt(colors: { Color3 }, t: number): Color3
	local x = math.clamp(t, 0, 0.999) * (#colors - 1)
	local i = math.floor(x) + 1
	return colors[i]:Lerp(colors[math.min(i + 1, #colors)], x - math.floor(x))
end

local function shaped(shape: string, size: Vector3, color: Color3, glow: number?): any
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size = size
	part.Shape = if shape == "ball" then Enum.PartType.Ball else Enum.PartType.Block
	part.Color = color
	part.Material = if (glow or 0) > 0.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	return part
end

-- Beads of trail behind a plane at the origin, nose -Z. `length` in studs.
local function trailBits(item: Kits.Cosmetic, length: number, count: number): { Bit }
	local out: { Bit } = {}
	local style, width = item.style or "ribbon", item.width or 0.8
	local colors = item.colors or { C.light }
	local sides = if style == "twin" then { -3.6, 3.6 } else { 0 }
	for _, x in sides do
		for i = 1, count do
			local t = (i - 1) / count
			if style == "dash" and i % 3 == 0 then
				continue
			end
			local thick = width * (1 - t * 0.75)
			local part = if style == "dots"
				then shaped("ball", V3(1, 1, 1) * thick * (0.6 + (i * 7 % 5) * 0.12), colorAt(colors, t), item.glow)
				else shaped("block", V3(thick, thick * 0.35, length / count * 1.15), colorAt(colors, t), item.glow)
			part.Transparency = t * 0.8
			table.insert(out, { part = part, dir = V3(x, 0, 4.6 + t * length), spin = V3(), at = t })
		end
	end
	return out
end

local function placeTrail(list: { Bit }, time: number)
	for _, bit in list do
		local wave = math.sin(time * 4 - bit.at * 5) * bit.at * 0.9
		bit.part.CFrame = CFrame.new(bit.dir + V3(wave * 0.6, wave, 0))
	end
end

local function burstBits(item: Kits.Cosmetic, count: number): { Bit }
	local out: { Bit } = {}
	local colors = item.colors or { C.light }
	local style = item.style or "bricks"
	for i = 1, count do
		local color = colors[(i - 1) % #colors + 1]
		-- even directions over a ball
		local y = 1 - 2 * (i - 0.5) / count
		local r = math.sqrt(1 - y * y)
		local a = i * 2.39996
		local dir = V3(math.cos(a) * r, y, math.sin(a) * r)
		local k = 0.75 + (i * 13 % 7) * 0.09
		local part
		if style == "bubbles" then
			part = shaped("ball", V3(1.1, 1.1, 1.1) * k, color)
			part.Transparency = 0.35
			part.Reflectance = 0.2
		elseif style == "paint" then
			part = shaped("ball", V3(1.2, 1.2, 1.2) * k, color)
		elseif style == "confetti" or style == "leaves" then
			part = shaped("block", V3(0.95, 0.08, 0.6) * k, color)
		elseif style == "stars" or style == "sparks" then
			part = shaped("block", if style == "stars" then V3(0.7, 0.7, 0.7) * k else V3(0.18, 0.18, 1.5) * k, color, 1)
		else
			part = shaped("block", V3(1.1, 0.7, 0.7) * k, color)
			part.Reflectance = 0.08
		end
		table.insert(out, { part = part, dir = dir * (0.75 + (i * 5 % 4) * 0.12), spin = V3(i * 1.7, i * 2.3, i * 0.9), at = i / count })
	end
	return out
end

local function placeBurst(list: { Bit }, t: number)
	local out = 7 * (1 - (1 - t) ^ 3)
	for _, bit in list do
		local turn = bit.spin * (1 + t)
		local cf = CFrame.new(bit.dir * out - V3(0, t * t * 2.2, 0))
		bit.part.CFrame = if bit.part.Size.Z > 1.2 and bit.part.Size.X < 0.3 then CFrame.lookAt(cf.Position, cf.Position + bit.dir) else cf * CFrame.Angles(turn.X, turn.Y, turn.Z)
	end
end

local function partsOf(list: { Bit }): { Instance }
	local out: { Instance } = {}
	for _, bit in list do
		table.insert(out, bit.part)
	end
	return out
end

-- What a tile shows: the thing itself, small
local function sample(item: Kits.Cosmetic): (any, any)
	if item.slot == "Trail" then
		local list = trailBits(item, 9, 9)
		placeTrail(list, 0.6)
		return partsOf(list), { yaw = 62, tilt = 28, margin = 1.1 }
	elseif item.slot == "Burst" then
		local list = burstBits(item, 18)
		placeBurst(list, 0.32)
		return partsOf(list), { yaw = 200, tilt = 14, margin = 1 }
	elseif item.slot == "Propeller" then
		return PlaneModel.split("sprout", { paint = "", decal = "", trail = "", burst = "", propeller = item.id, team = 1 }).propeller, { yaw = 200, tilt = 10, margin = 1.02 }
	elseif item.slot == "Decal" then
		local id = UiKit.myLook()
		return PlaneModel.build(id, { paint = "p_classic", decal = item.id, trail = "", burst = "", propeller = "", team = 1 }), { yaw = 214, tilt = 42, margin = 1 }
	end
	local id = UiKit.myLook()
	return PlaneModel.build(id, { paint = item.id, decal = "", trail = "", burst = "", propeller = "", team = -1 }, { detail = false }), { yaw = 214, tilt = 34, margin = 1 }
end

-- Preview -------------------------------------------------------------------------------------------------------

function ShopUi.dress(view: UiKit.View, item: Kits.Cosmetic): (number) -> ()
	local id, look = lookWith(item)
	if item.slot == "Burst" then
		local bits = burstBits(item, 34)
		placeBurst(bits, 0.7)
		view.set(partsOf(bits) :: any)
		view.aim(205, 10)
		return function(t: number)
			placeBurst(bits, math.min(t % 2.2 / 1.7, 1))
		end
	end
	local model = PlaneModel.build(id, look)
	if item.slot == "Trail" then
		local bits = trailBits(item, 13, 20)
		placeTrail(bits, 0)
		local all = partsOf(bits)
		table.insert(all, model)
		view.set(all :: any)
		view.aim(48, 24)
		return function(t: number)
			placeTrail(bits, t)
			PlaneModel.spin(model, t * 24, true)
		end
	end
	view.set({ model, UiKit.stand(-1.4) } :: any)
	local prop = item.slot == "Propeller"
	local function step(t: number)
		view.aim(210 + t * Ui.Time.turn, 18)
		PlaneModel.spin(model, t * (if prop then 3 else 24), not prop)
	end
	step(clock)
	return step
end

local function dressStage()
	animate = ShopUi.dress(stage, chosen)
end

local function owns(item: Kits.Cosmetic): boolean
	local view = UiKit.profile
	return item.price == 0 or (view ~= nil and view.owned[item.id] == true)
end

local function draw()
	local view = UiKit.profile
	if not opened or not view or busy then
		return
	end
	local worn: any = view.equipped
	for key, tab in tabs do
		tab.set(nil, if key == slot then "brass" else "navy")
	end
	for _, tile in tiles do
		local item = tile.item
		local own, on = owns(item), worn[slot] == item.id
		tile.edge.Color = if item == chosen then C.brassUp else C.navyLine
		tile.edge.Thickness = if item == chosen then 3 else 1.25
		tile.price.Visible = not own and not item.earn and view.level >= item.level
		tile.state.Text = if on then "ON" elseif own then "YOURS" elseif item.earn then (if view.level >= Ui.SecretsLevel then "SECRETS" else `LEVEL {Ui.SecretsLevel}`) elseif view.level < item.level then `LEVEL {item.level}` else ""
		tile.state.TextColor3 = if on then C.brassUp elseif own then C.goodUp else C.mute
	end
	name.Text = chosen.name
	local own = owns(chosen)
	priceBox.Visible = not own and not chosen.earn
	if own then
		local on = worn[slot] == chosen.id
		note.Text = "Yours"
		button.set(if on then "WEARING IT" else "PUT IT ON", if on then "navy" else "brass", not on)
	elseif chosen.earn then
		note.Text = chosen.earn :: string -- never for sale
		local open = view.level >= Ui.SecretsLevel
		button.set(if open then "SEE THE HINTS" else `LEVEL {Ui.SecretsLevel}`, "navy", open)
	elseif view.level < chosen.level then
		note.Text = `Reach pilot level {chosen.level}. You are level {view.level}`
		setPrice(UiKit.comma(chosen.price), C.light)
		button.set(`LEVEL {chosen.level}`, "brass", false)
	else
		local short = chosen.price - view.parts
		note.Text = if short > 0 then `{UiKit.comma(short)} more parts to go` else "Try it on for free, right here"
		setPrice(UiKit.comma(chosen.price), if short > 0 then Color3.fromRGB(255, 150, 130) else C.brassUp)
		button.set(if short > 0 then "KEEP FLYING" else "BUY AND WEAR", "brass", short <= 0)
	end
end

local function choose(item: Kits.Cosmetic)
	chosen = item
	dressStage()
	draw()
end

local function fillGrid()
	local key = slot .. (UiKit.myLook())
	if builtFor == key then
		return
	end
	builtFor = key
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	grid.CanvasPosition = Vector2.zero
	table.clear(tiles)
	for i, item in items[slot] do
		local hit = UiKit.new("TextButton", { Name = item.id, Text = "", AutoButtonColor = false, LayoutOrder = i }, grid)
		local plate = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, hit, 10, 0, 0)
		local model, opts = sample(item)
		opts.aspect = 1.55
		UiKit.view({ Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -46) }, model, opts, plate.body)
		UiKit.text(item.name, { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 8, 1, -23), Size = UDim2.new(1, -16, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, plate.body, "body", 14, C.light, "Center")
		local price = UiKit.price(UiKit.comma(item.price), 16, C.brassUp, { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 20) }, plate.body)
		local state = UiKit.text("", { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 20) }, plate.body, "head", 15, C.mute, "Center")
		UiKit.ring(hit, 10)
		hit.Activated:Connect(function()
			if not busy then
				UiKit.sound("UiTap")
				choose(item)
			end
		end)
		table.insert(tiles, { item = item, edge = plate.body:FindFirstChildOfClass("UIStroke"), state = state, price = price })
	end
end

local cells: any
local function shape()
	local wide = math.min(screen.width - 40, 1360) - 492 - 16
	local across = math.max(2, math.floor((wide + 9) / (if slot == "Sets" then 210 else 138)))
	cells.CellSize = UDim2.fromOffset(math.floor((wide + 9) / across - 9), if slot == "Sets" then 242 else 128)
end

-- Every look by name, and which of them you have already: nobody pays twice without knowing
local function sets()
	builtFor = "sets"
	table.clear(tiles)
	for _, child in grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local byId: { [string]: Kits.Cosmetic } = {}
	local vip: { string } = {}
	for _, group in items do
		for _, item in group do
			byId[item.id] = item
			if item.vip then
				table.insert(vip, item.id)
			end
		end
	end
	table.sort(vip)
	local list: { any } = {}
	for _, item in Store.Passes do
		table.insert(list, item)
	end
	table.sort(list, function(a: any, b: any)
		return a.order < b.order
	end)
	for i, item in list do
		if item.id ~= 0 then
			local plate = UiKit.plate({ LayoutOrder = i }, grid, 10, 0, 0)
			UiKit.text(item.name, { Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 24) }, plate.body, "head", 18, C.brassUp, "Center")
			local pass = item == Store.Passes.vip
			local grants: { string } = if pass then vip else item.grants
			local have = 0
			for n, id in grants do
				local look = byId[id]
				if look then
					local own = owns(look)
					have += if own then 1 else 0
					local y = 30 + (n - 1) * 20
					UiKit.text(look.name, { Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -66, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, plate.body, "body", 14, if own then C.mute else C.light)
					if own then
						UiKit.text("YOURS", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -10, 0, y), Size = UDim2.fromOffset(50, 20) }, plate.body, "head", 14, C.goodUp, "Right")
					end
				end
			end
			local all = if pass then UiKit.profile ~= nil and (UiKit.profile :: any).vip == true else have == #grants
			if pass then
				UiKit.text("Plus a VIP name mark", { Position = UDim2.fromOffset(10, 32 + #grants * 20), Size = UDim2.new(1, -20, 0, 18) }, plate.body, "body", 14, C.mute)
			end
			-- Roblox's own window shows the price before anything is bought
			local see = UiKit.button({
				text = "SEE PRICE",
				kind = "good",
				size = 17,
				lip = 3,
				onClick = function()
					UiKit.action("Prompt", { product = item.key })
				end,
				props = { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 8, 1, -6), Size = UDim2.new(1, -16, 0, Ui.Touch) },
			}, plate.body)
			if all then
				see.set(if pass then "YOU ARE VIP" else "ALL YOURS", "navy", false)
			end
		end
	end
end

local function toSlot(next: string)
	slot = next
	shape()
	if next == "Sets" then
		sets()
		for key, tab in tabs do
			tab.set(nil, if key == "Sets" then "brass" else "navy")
		end
		return
	end
	fillGrid()
	local worn: any = UiKit.profile and UiKit.profile.equipped or Kits.Defaults
	local pick = items[next][1]
	for _, item in items[next] do
		if item.id == worn[next] then
			pick = item
		end
	end
	choose(pick)
end

local function press()
	if busy then
		return
	end
	local item = chosen
	if item.earn and not owns(item) then
		ShopUi.close()
		ctx.Goals.open("secrets")
		return
	end
	busy = true
	if not owns(item) then
		local answer = UiKit.action("BuyCosmetic", { id = item.id })
		if not answer.ok then
			busy = false
			draw()
			return
		end
		UiKit.sound("UiBuy")
		UiKit.confetti(screen.root, 34)
	end
	local answer = UiKit.action("Equip", { slot = item.slot, id = item.id })
	busy = false
	if answer.ok then
		UiKit.sound("UiEquip")
		UiKit.pop(name, 1.2)
	end
	draw()
end

local function build()
	screen = UiKit.screen("Looks", 30)
	UiKit.backdrop(screen.root, 0.04)
	header = UiKit.header(screen.root, "PAINT SHOP", "Looks only. Every plane flies the same.", function()
		ShopUi.close()
	end)
	UiKit.button({
		text = "KITS",
		kind = "navy",
		size = 20,
		onClick = function()
			ShopUi.close()
			ctx.Workbench.open()
		end,
		props = { Name = "Kits", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -290, 0, 8), Size = UDim2.fromOffset(110, Ui.Touch) },
	}, header.gui)
	local page = UiKit.group({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.new(1, -40, 1, -104) }, screen.root)
	UiKit.new("UISizeConstraint", { MaxSize = V2(1360, 760) }, page)
	for i, spec in SLOTS do
		tabs[spec.slot] = UiKit.button({
			text = spec.label,
			size = 19,
			onClick = function()
				if not busy then
					toSlot(spec.slot)
				end
			end,
			props = { Name = spec.slot, Position = UDim2.fromOffset(0, (i - 1) * 70), Size = UDim2.fromOffset(122, Ui.Touch) },
		}, page)
	end
	if selling() then
		tabs.Sets = UiKit.button({
			text = "SETS",
			size = 19,
			onClick = function()
				if not busy then
					toSlot("Sets")
				end
			end,
			props = { Name = "Sets", Position = UDim2.fromOffset(0, #SLOTS * 70), Size = UDim2.fromOffset(122, Ui.Touch) },
		}, page)
	end
	grid = UiKit.new("ScrollingFrame", {
		Position = UDim2.fromOffset(134, 0),
		Size = UDim2.new(1, -492, 1, 0),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.brass,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, page)
	UiKit.pad(grid, 4, 4)
	cells = UiKit.new("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder, CellPadding = UDim2.fromOffset(9, 9) }, grid)

	local side = UiKit.group({ AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 346, 1, 0) }, page)
	UiKit.mat(side)
	name = UiKit.text("", { Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 36), ZIndex = 3 }, side, "display", 28)
	note = UiKit.text("", { Position = UDim2.fromOffset(18, 44), Size = UDim2.new(1, -36, 0, 22), ZIndex = 3 }, side, "body", 15, C.mute)
	stage = UiKit.view({ Position = UDim2.fromOffset(6, 66), Size = UDim2.new(1, -12, 1, -190), ZIndex = 2 }, nil, { spin = true, fov = 24, margin = 1.02, aspect = 1.4 }, side)
	priceBox, setPrice = UiKit.price("", 27, C.brassUp, { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -84), Size = UDim2.new(1, 0, 0, 36), ZIndex = 3 }, side)
	button = UiKit.button({
		text = "",
		kind = "brass",
		size = 25,
		onClick = press,
		props = { Name = "Wear", AnchorPoint = V2(0, 1), Position = UDim2.new(0, 16, 1, -14), Size = UDim2.new(1, -32, 0, 64), ZIndex = 3 },
	}, side)
	screen.onLayout(function(s)
		shape()
		stage.shape(334 / math.max(100, math.min(s.height - 104, 760) - 190))
	end)
	screen.show(false)
end

function ShopUi.isOpen(): boolean
	return opened
end

function ShopUi.open(start: string?)
	if opened then
		return
	end
	opened = true
	screen.show(true)
	toSlot(start or "Paint")
	UiKit.sound("UiOpen")
	UiKit.open("Looks", ShopUi.close, button.gui)
end

function ShopUi.close()
	if not opened then
		return
	end
	opened = false
	screen.show(false)
	stage.set(nil)
	animate = nil
	UiKit.closed("Looks")
	ctx.Home.refocus()
end

function ShopUi.init(context: any)
	ctx = context
	UiKit.start(context)
	chosen = items.Paint[1]
	build()
	UiKit.onProfile(function()
		draw()
		if opened and slot == "Sets" then
			sets()
		end
	end)
end

function ShopUi.start(_context: any)
	RunService.RenderStepped:Connect(function(dt)
		if not opened then
			return
		end
		clock += dt
		-- the next match is waiting: closing this page flies
		local out = if ctx.Home.benched() then "FLY AGAIN" else "BACK"
		if header.close.label.Text ~= out then
			header.close.set(out, if out == "BACK" then "navy" else "brass")
		end
		if animate then
			animate(clock)
		end
	end)
end

return ShopUi
