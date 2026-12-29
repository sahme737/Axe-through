--!strict
-- Everything you can have, in the hangar itself: the plane you point at comes in to land, a missile shows what it does,
-- a paint is on your own plane. One strip of things, one big button.
--   Hangar.open(page?, what?)     page "planes" | "missiles" | "looks"; what: a plane or missile id, or a slot of looks
--   Hangar.close() / Hangar.isOpen()
-- Touching something you own puts it on. Something you do not own shows what it costs, and planes can be tried first.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Config.Flight)
local Kits = require(Shared.Config.Kits)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)
local Avatars = require(script.Parent.Parent.Avatars)
local Bold = require(script.Parent.Parent.Bold)
local Demo = require(script.Parent.Parent.Demo)
local HangarSet = require(script.Parent.Parent.HangarSet)
local PickCard = require(script.Parent.Parent.PickCard)
local UiKit = require(script.Parent.Parent.UiKit)

local V2, off = Vector2.new, UDim2.fromOffset
local Hangar = {}

-- What is on a card. `slot`: where it goes when you put it on
type Thing = { id: string, name: string, slot: string, price: number, stars: number?, level: number, earn: string?, item: any }
type Card = { thing: Thing, box: any, slab: Bold.Slab, foot: any, footKey: string, edge: any }

local PAGES = { { "planes", "PLANES" }, { "missiles", "MISSILES" }, { "looks", "LOOKS" } }
local SLOTS = { { "Paint", "PAINT" }, { "Decal", "STICKERS" }, { "Trail", "TRAILS" }, { "Burst", "BURSTS" }, { "Propeller", "PROPS" } }
if (PlaneModel :: any).hat then
	table.insert(SLOTS, { "Hat", "HATS" })
end

local ctx: any
local screen: UiKit.Screen
local opened, busy = false, false
local small = false
local clock = 0
local calm = 0
local page, slot = "planes", "Paint"
local chosen: Thing
local cards: { Card } = {}
local builtFor = ""
local strip: any
local cardWide, cardTall = 0, 0
local pages: { [string]: Bold.Button } = {}
local chips: { box: any, list: { [string]: Bold.Button } }
local words: { box: any, name: any, line: any, tag: any, tagSlab: Bold.Slab, good: any, weak: any }
local bars: { box: any, rows: { { any } } }
local main: Bold.Button
local mainFace: any -- a coin or a star and the number
local try: Bold.Button
local stage: UiKit.View
local animate: ((number) -> ())? = nil
local wish: { slot: string, id: string, at: number }? = nil -- what you just touched and own: put on a moment later

-- The numbers behind the three bars, from the slowest plane to the best one
local BARS = { { "FAST", "speed" }, { "TOUGH", "health" }, { "TURNS", "turn" } }
local STEPS = 8
local range: { [string]: { number } } = {}
for _, bar in BARS do
	local low, high = math.huge, -math.huge
	for _, plane: any in Flight.Planes do
		local value: number = plane[bar[2] :: string]
		low, high = math.min(low, value), math.max(high, value)
	end
	range[bar[2]] = { low, high }
end

local function owns(thing: Thing): boolean
	local view: any = UiKit.profile
	return thing.slot ~= "Set" and ((thing.price == 0 and thing.stars == nil and thing.earn == nil) or (view ~= nil and view.owned[thing.id] == true))
end

local function things(): { Thing }
	local list: { Thing } = {}
	local function from(source: { [string]: any }, where: string)
		for _, item in source do
			table.insert(list, { id = item.id, name = item.name, slot = where, price = item.price, stars = item.stars, level = 1, item = item })
		end
		table.sort(list, function(a: Thing, b: Thing)
			return a.item.order < b.item.order
		end)
	end
	if page == "planes" then
		from(Kits.Planes, "Plane")
	elseif page == "missiles" then
		from(Kits.Missiles, "Missile")
	elseif slot == "Sets" then
		for _, item in ctx.ShopUi.sets() do
			table.insert(list, { id = item.key, name = item.name, slot = "Set", price = 1, level = 1, item = item })
		end
	else
		for _, item in ctx.ShopUi.items[slot] or {} do
			table.insert(list, { id = item.id, name = item.name, slot = item.slot, price = item.price, stars = item.stars, level = item.level, earn = item.earn, item = item })
		end
	end
	return list
end

local function worn(thing: Thing): boolean
	local view: any = UiKit.profile
	if wish and wish.slot == thing.slot then
		return wish.id == thing.id
	end
	return view ~= nil and view.equipped[thing.slot] == thing.id
end

-- The stage -----------------------------------------------------------------------------------------------------------

local function show()
	local thing = chosen
	animate = nil
	local picture = thing.slot == "Trail" or thing.slot == "Burst"
	stage.frame.Visible = picture
	HangarSet.hide(picture or thing.slot == "Missile")
	HangarSet.demo(if thing.slot == "Missile" then thing.id else nil)
	HangarSet.shot(if thing.slot == "Missile" then "missile" elseif page == "looks" then "look" else "hangar")
	if picture then
		animate = ctx.ShopUi.dress(stage, thing.item)
	elseif thing.slot == "Plane" then
		local _, look = UiKit.myLook(Paints.Squad)
		look.mastery = UiKit.mastery(thing.id)
		local key = `hangar {thing.id}`
		if HangarSet.key() ~= key then
			UiKit.sound("PlaneStart")
		end
		HangarSet.plane(Avatars.build(thing.id, look, Players.LocalPlayer.UserId, { fine = true, show = true, scale = HangarSet.fit(thing.id) }), key)
	elseif thing.slot ~= "Missile" and thing.slot ~= "Set" then
		local id, look = ctx.ShopUi.wearing(thing.item)
		HangarSet.plane(Avatars.build(id, look, Players.LocalPlayer.UserId, { fine = true, show = true, scale = HangarSet.fit(id) }), `look {id} {thing.id}`)
	end
end

-- Words and buttons -----------------------------------------------------------------------------------------------------

local function setFace(kind: string?, text: string)
	mainFace:ClearAllChildren()
	mainFace.Visible = kind ~= nil
	main.label.Visible = kind == nil
	if not kind then
		main.set(text)
		return
	end
	local size = Bold.fit(text, if small then 36 else 44, main.gui.Size.X.Offset - (if small then 80 else 100), "button")
	local wide = Bold.width(text, size, "button")
	local pic = math.floor(size * 1.24)
	local left = UiKit.group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(pic + 8 + wide, pic) }, mainFace)
	if kind == "coin" then
		Bold.coin(pic, {}, left)
	else
		Bold.star(pic, true, {}, left)
	end
	Bold.words(text, size, { Position = off(pic + 8, 0), Size = off(wide + 20, pic) }, left, if main.enabled() then Bold.onGo else Bold.white, "Left", 0, "button")
end

local function drawBars()
	local on = chosen.slot == "Plane"
	bars.box.Visible = on
	if not on then
		return
	end
	local plane: any = Flight.Planes[chosen.id] or Flight.Planes.sprout
	for i, bar in BARS do
		local low, high = range[bar[2]][1], range[bar[2]][2]
		local n = math.floor(1.5 + (plane[bar[2]] - low) / (high - low) * (STEPS - 1))
		for k, piece in bars.rows[i] do
			piece.BackgroundColor3 = if k <= n then Bold.paper else Bold.white
			piece.BackgroundTransparency = if k <= n then 0 else 0.78
		end
	end
end

local function drawFoot(card: Card)
	local view: any = UiKit.profile
	local thing = card.thing
	local own, on = owns(thing), worn(thing)
	local key = if on then "on" elseif own then "own" elseif thing.stars then "stars" elseif thing.earn then "earn" elseif view and view.level < thing.level then "level" elseif thing.slot == "Set" then "set" else "price"
	card.edge.Visible = thing.id == chosen.id
	card.slab.color(if thing.id == chosen.id then Bold.nightUp else Bold.night)
	if key == card.footKey then
		return
	end
	card.footKey = key
	card.foot:ClearAllChildren()
	local size = if small then 19 else 22
	local text, color, pic = "", Bold.white, nil
	if key == "on" then
		text, color = "ON", Bold.go
	elseif key == "own" then
		text = "YOURS"
	elseif key == "stars" then
		text, pic = tostring(thing.stars), Bold.star
	elseif key == "earn" then
		text = "SECRET"
	elseif key == "level" then
		text = `LEVEL {thing.level}`
	elseif key == "set" then
		text = "SET"
	else
		text, pic = UiKit.comma(thing.price), Bold.coin
	end
	if pic then
		local wide = Bold.width(text, size)
		local row = UiKit.group({ AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = off(size + 6 + wide, size + 4) }, card.foot)
		if pic == Bold.star then
			Bold.star(size + 4, true, {}, row)
		else
			Bold.coin(size + 4, {}, row)
		end
		Bold.words(text, size, { Position = off(size + 7, 0), Size = off(wide + 14, size + 4) }, row, color, "Left", 0)
	else
		Bold.words(text, size, { Size = UDim2.new(1, 0, 0, size + 4) }, card.foot, color, "Center", 0)
	end
end

local function draw()
	local view: any = UiKit.profile
	if not opened or not view or not chosen then
		return
	end
	for key, button in pages do
		button.set(nil, if key == page then "paper" else "dark")
	end
	chips.box.Visible = page == "looks"
	for key, button in chips.list do
		button.set(nil, if key == slot then "paper" else "dark")
	end
	for _, card in cards do
		drawFoot(card)
	end
	local thing = chosen
	words.name.Text = string.upper(thing.name)
	local most = if small then 54 else 72
	local size = Bold.fit(words.name.Text, most, if small then 420 else 560, "name")
	words.name.TextSize = size * Theme.Letters.size.name
	words.line.Size = off(Bold.width(words.name.Text, size, "name"), 2)
	local tag = if thing.slot == "Plane" then thing.item.role else nil
	words.tagSlab.gui.Visible = tag ~= nil
	if tag then
		words.tag.Text = string.upper(tag)
		words.tagSlab.gui.Size = off(Bold.width(tag, 22) + 34, 30)
	end
	words.good.Text, words.weak.Text = "", ""
	if thing.slot == "Plane" then
		words.good.Text, words.weak.Text = "+ " .. thing.item.good, "- " .. thing.item.weak
	elseif thing.slot == "Missile" then
		words.good.Text = thing.item.text
	elseif thing.earn and not owns(thing) then
		words.good.Text = thing.earn
	elseif thing.slot == "Set" then
		words.good.Text = `{#(thing.item.grants or {})} looks in one`
	end
	words.good.Position = off(0, (if small then 54 else 74) + (if tag then 44 else 8))
	words.weak.Position = words.good.Position + off(0, 25)
	drawBars()
	-- the one big button
	local own = owns(thing)
	local short = thing.price - view.parts
	try.gui.Visible = thing.slot == "Plane" and not own and thing.stars == nil
	local gone = view.tried ~= nil and view.tried[thing.id] == true -- one go a day
	try.set(if gone then "TRIED TODAY" else "TRY ONE MISSION", if gone then "off" else "good", not gone)
	if own then
		main.set("FLY!", "go", true)
		setFace(nil, "FLY!")
	elseif thing.slot == "Set" then
		main.set(nil, "good", true)
		setFace(nil, "SEE PRICE")
	elseif thing.stars then
		main.set(nil, "off", false)
		setFace("star", `{view.opStars or 0} of {thing.stars}`)
	elseif thing.earn then
		main.set(nil, "paper", view.level >= Ui.SecretsLevel)
		setFace(nil, if view.level >= Ui.SecretsLevel then "HINTS" else `LEVEL {Ui.SecretsLevel}`)
	elseif view.level < thing.level then
		main.set(nil, "off", false)
		setFace(nil, `LEVEL {thing.level}`)
	elseif short > 0 then
		main.set(nil, "off", false)
		setFace("coin", `{UiKit.comma(short)} to go`)
	else
		main.set(nil, "go", true)
		setFace("coin", `BUY {UiKit.comma(thing.price)}`)
	end
	main.label.TextSize = if #main.label.Text > 5 then (if small then 38 else 46) else (if small then 62 else 78)
end

-- Doing things ------------------------------------------------------------------------------------------------------------

local function putOn(): boolean
	local w = wish
	if not w then
		return true
	end
	wish = nil
	local view: any = UiKit.profile
	if view and view.equipped[w.slot] == w.id and (w.slot ~= "Plane" or view.flying == w.id) then
		return true
	end
	local answer = UiKit.action("Equip", { slot = w.slot, id = w.id }, true)
	if answer.ok then
		UiKit.sound("UiEquip")
	end
	draw()
	return answer.ok
end

local function choose(thing: Thing, byHand: boolean?)
	chosen = thing
	if byHand and owns(thing) then
		wish = { slot = thing.slot, id = thing.id, at = clock }
	end
	show()
	draw()
	if byHand then
		UiKit.pop(words.name, 1.08, 0.25)
	end
	for i, card in cards do
		if card.thing.id == thing.id then
			local x = ((i - 0.5) * cardWide + 20) * screen.scale - strip.AbsoluteSize.X / 2
			UiKit.tween(strip, 0.3, { CanvasPosition = V2(math.max(x, 0), 0) })
		end
	end
end

local function fly()
	putOn()
	Hangar.close()
	ctx.Home.play()
end

local function press()
	if busy or clock < calm then
		return
	end
	local thing = chosen
	if owns(thing) then
		fly()
		return
	elseif thing.slot == "Set" then
		UiKit.action("Prompt", { product = thing.id })
		return
	elseif thing.earn then
		Hangar.close()
		ctx.Goals.open("secrets")
		return
	end
	busy = true
	local what = if thing.slot == "Plane" then "BuyPlane" elseif thing.slot == "Missile" then "BuyMissile" else "BuyCosmetic"
	local answer = UiKit.action(what, { id = thing.id })
	if answer.ok then
		calm = clock + 0.8 -- BUY pressed twice must not become FLY!
		UiKit.sound(if thing.slot == "Plane" then "KitDone" else "UiBuy")
		UiKit.confetti(screen.root, 40)
		HangarSet.tap()
		UiKit.action("Equip", { slot = thing.slot, id = thing.id }, true)
		UiKit.pop(words.name, 1.3, 0.4)
	end
	busy = false
	draw()
end

local function borrow()
	if busy then
		return
	end
	busy = true
	local answer = UiKit.action("TryPlane", { planeId = chosen.id })
	busy = false
	if answer.ok then
		wish = nil
		Hangar.close()
		ctx.Home.play()
	end
end

-- Building it -------------------------------------------------------------------------------------------------------------

local function picture(thing: Thing): (any, any)
	if thing.slot == "Plane" then
		return PlaneModel.build(thing.id, { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = Paints.Squad } :: any, { detail = false }), { yaw = 218, tilt = 18, margin = 0.98 }
	elseif thing.slot == "Missile" then
		return Demo.model(thing.id), { yaw = 232, tilt = 16, margin = 1.04 }
	elseif thing.slot == "Set" then
		for _, item in Kits.Cosmetics do
			if thing.item.grants and table.find(thing.item.grants, item.id) then
				return ctx.ShopUi.sample(item)
			end
		end
	end
	return ctx.ShopUi.sample(thing.item)
end

local function fill()
	local key = `{page} {if page == "looks" then slot else ""}`
	if builtFor == key then
		return
	end
	builtFor = key
	strip:ClearAllChildren()
	table.clear(cards)
	strip.CanvasPosition = Vector2.zero
	local list = things()
	local shelf = if small then 62 else 78
	for i, thing in list do
		local hit = UiKit.new("TextButton", { Name = thing.id, Text = "", AutoButtonColor = false, Position = off(20 + (i - 1) * cardWide, 0), Size = off(cardWide - 6, cardTall) }, strip)
		local edge = UiKit.new("Frame", { Name = "Edge", Position = off(2, cardTall - 4), Size = off(cardWide - 8, 3), BackgroundColor3 = Bold.go, Visible = false, ZIndex = 6 }, hit)
		local slab = Bold.slab({ Name = "Shelf", Position = off(2, cardTall - shelf - 1), Size = off(cardWide - 8, shelf) }, hit, Bold.night, 14)
		local model, look = picture(thing)
		look.aspect = (cardWide - 14) / (cardTall - shelf + 16)
		local view = UiKit.view({ Name = "Thing", Position = off(6, 0), Size = off(cardWide - 14, cardTall - shelf + 16), ZIndex = 4 }, model, look, hit)
		local letter = math.min(if small then 21 else 25, (cardWide - 30) / (#thing.name * 0.5))
		Bold.words(string.upper(thing.name), letter, { Name = "Label", Position = off(-12, shelf * 0.16 + 4), Size = UDim2.new(1, 24, 0, 24), ZIndex = 5 }, slab.face, Bold.white, "Center", 2)
		local foot = UiKit.group({ Name = "Foot", Position = off(0, shelf - (if small then 29 else 34)), Size = UDim2.new(1, 0, 0, 28), ZIndex = 5 }, slab.face)
		UiKit.ring(hit, 4)
		hit.MouseEnter:Connect(function()
			UiKit.sound("UiHover")
			UiKit.tween(view.frame, 0.18, { Position = off(6, -6) }, "Back")
		end)
		hit.MouseLeave:Connect(function()
			UiKit.tween(view.frame, 0.18, { Position = off(6, 0) })
		end)
		hit.Activated:Connect(function()
			if not busy then
				UiKit.sound("UiTap")
				choose(thing, true)
			end
		end)
		table.insert(cards, { thing = thing, box = hit, slab = slab, foot = foot, footKey = "", edge = edge })
	end
	-- in shares of the strip: offsets of a canvas do not follow UIScale everywhere
	strip.CanvasSize = UDim2.fromScale((#list * cardWide + 40) / screen.width, 0)
end

local function turn(next: string, what: string?)
	putOn()
	page = next
	if next == "looks" and PickCard.waiting() > 0 then
		task.defer(PickCard.open) -- a free look is waiting
	end
	if next == "looks" then
		slot = if what and (ctx.ShopUi.items[what] or what == "Sets") then what else slot
	end
	fill()
	local pick = cards[1] and cards[1].thing
	for _, card in cards do
		if card.thing.id == what or (worn(card.thing) and (what == nil or next == "looks")) then
			pick = card.thing
			if card.thing.id == what then
				break
			end
		end
	end
	if pick then
		choose(pick)
	end
end

local function build(phone: boolean)
	local root = screen.root
	small, builtFor = phone, ""
	cardWide, cardTall = if small then 146 else 186, if small then 122 else 164
	local floor = UiKit.new("Frame", { Name = "Shade", AnchorPoint = V2(0, 1), Position = UDim2.new(0, -160, 1, 160), Size = UDim2.new(1, 320, 0, 160 + cardTall + 90), BackgroundColor3 = Bold.ink, ZIndex = 0 }, root)
	UiKit.fade(floor, 1, 0.05, 90)
	local top = UiKit.new("Frame", { Name = "Top", Position = off(-160, -160), Size = UDim2.new(1, 320, 0, 280), BackgroundColor3 = Bold.ink, ZIndex = 0 }, root)
	UiKit.fade(top, 0.35, 1, 90)

	local side = UiKit.new("Frame", { Name = "Side", Position = off(-160, -160), Size = UDim2.new(0.4, 160, 1, 320), BackgroundColor3 = Bold.ink, ZIndex = 0 }, root)
	UiKit.fade(side, 0.25, 1, 0)

	-- a clear plate for looking at trails and bursts
	stage = UiKit.view({ Name = "Stage", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.55, 0, 0, 60), Size = UDim2.new(0.6, 0, 1, -cardTall - 80), Visible = false, ZIndex = 1 }, nil, { spin = true, fov = 24, margin = 1.3, aspect = 1.7 }, root)

	-- top: back, the three pages, coins
	Bold.button({
		text = "BACK",
		kind = "dark",
		size = 25,
		lip = 4,
		lean = 10,
		sound = "UiClose",
		onClick = function()
			Hangar.close()
		end,
		props = { Name = "Back", Position = off(Ui.TopLeft, 6), Size = off(100, Ui.Touch), ZIndex = 9 },
	}, root)
	local wide = if small then 134 else 160
	for i, def in PAGES do
		pages[def[1]] = Bold.button({
			text = def[2],
			kind = "dark",
			size = if small then 23 else 27,
			lip = 4,
			lean = 10,
			onClick = function()
				if not busy and page ~= def[1] then
					turn(def[1])
				end
			end,
			props = { Name = def[1], Position = off(Ui.TopLeft + 108 + (i - 1) * (wide - 5), 6), Size = off(wide - 10, Ui.Touch), ZIndex = 9 },
		}, root)
	end
	Bold.purse({ Name = "Coins", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -18, 0, 14), ZIndex = 9 }, root)

	-- left: what it is
	local size = if small then 54 else 74
	local box = UiKit.group({ Name = "Words", Position = off(if small then 24 else 40, if small then 82 else 104), Size = off(if small then 420 else 560, if small then 250 else 330), ZIndex = 5 }, root)
	local name = Bold.name("", size, { Name = "Name", Size = UDim2.new(1, 0, 0, size) }, box)
	local under = UiKit.new("Frame", { Name = "Line", Position = off(0, size - 4), Size = off(200, 2), BackgroundColor3 = Bold.go }, box)
	local tagSlab = Bold.slab({ Name = "Role", Position = off(0, size + 8), Size = off(120, 30) }, box, Bold.nightUp, 7)
	local tag = Bold.words("", 21, { Size = UDim2.fromScale(1, 1) }, tagSlab.face, Bold.white, "Center", 0)
	local good = Bold.words("", 21, { Name = "Good", Size = UDim2.new(1, 0, 0, 24) }, box, Bold.white, "Left", 2)
	local weak = Bold.words("", 21, { Name = "Weak", Size = UDim2.new(1, 0, 0, 24) }, box, Bold.soft, "Left", 2)
	words = { box = box, name = name, line = under, tag = tag, tagSlab = tagSlab, good = good, weak = weak }
	local rows: { { any } } = {}
	local barBox = UiKit.group({ Name = "Bars", Position = off(2, size + (if small then 98 else 108)), Size = off(320, 110) }, box)
	for i, bar in BARS do
		local line = UiKit.group({ Name = bar[1], Position = off(0, (i - 1) * (if small then 27 else 34)), Size = UDim2.new(1, 0, 0, 24) }, barBox)
		Bold.words(bar[1], if small then 20 else 23, { Size = off(84, 24) }, line, Bold.white, "Left", 2)
		rows[i] = {}
		for k = 1, STEPS do
			rows[i][k] = UiKit.new("Frame", { Position = off(84 + (k - 1) * 23, 9), Size = off(20, 6) }, line)
		end
	end
	bars = { box = barBox, rows = rows }

	-- the kinds of looks
	local chipWide = if small then 106 else 128
	local kinds = table.clone(SLOTS)
	if #ctx.ShopUi.sets() > 0 then
		table.insert(kinds, { "Sets", "SETS" })
	end
	local row = UiKit.group({ Name = "Kinds", AnchorPoint = V2(0, 1), Position = UDim2.new(0, if small then 18 else 32, 1, -cardTall - (if small then 24 else 34)), Size = off(#kinds * chipWide, Ui.Touch), ZIndex = 8 }, root)
	chips = { box = row, list = {} }
	for i, def in kinds do
		chips.list[def[1]] = Bold.button({
			text = def[2],
			kind = "dark",
			size = if small then 19 else 22,
			lip = 4,
			lean = 9,
			onClick = function()
				if not busy and slot ~= def[1] then
					turn("looks", def[1])
				end
			end,
			props = { Name = def[1], Position = off((i - 1) * (chipWide - 3), 0), Size = off(chipWide - 8, Ui.Touch) },
		}, row)
	end

	-- right: the button
	local goWide, goTall = if small then 250 else 330, if small then 78 else 100
	local low = -cardTall - (if small then 26 else 40)
	main = Bold.button({
		text = "FLY!",
		kind = "go",
		size = if small then 62 else 78,
		lean = if small then 17 else 22,
		onClick = press,
		props = { Name = "Main", AnchorPoint = V2(1, 1), Position = UDim2.new(1, if small then -24 else -40, 1, low), Size = off(goWide, goTall), ZIndex = 10 },
	}, root)
	mainFace = UiKit.group({ Name = "Price", Size = UDim2.fromScale(1, 1), ZIndex = 6 }, main.face)
	try = Bold.button({
		text = "TRY ONE MISSION",
		kind = "good",
		size = if small then 26 else 32,
		lean = 13,
		sound = "UiPlay",
		onClick = borrow,
		props = { Name = "Try", AnchorPoint = V2(1, 1), Position = UDim2.new(1, if small then -30 else -48, 1, low - goTall - 18), Size = off(goWide - 8, Ui.Touch), ZIndex = 10, Visible = false },
	}, root)

	strip = UiKit.new("ScrollingFrame", {
		Name = "Strip",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, 0, 1, if small then -8 else -16),
		Size = UDim2.new(1, 0, 0, cardTall),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ClipsDescendants = false,
		ZIndex = 6,
	}, root)
end

function Hangar.isOpen(): boolean
	return opened
end

function Hangar.open(next: string?, what: string?)
	if opened then
		return
	end
	opened = true
	screen.show(true)
	HangarSet.next(nil, "")
	HangarSet.crew({})
	HangarSet.frame(if small then 0.04 else 0.02)
	turn(next or "planes", what)
	UiKit.sound("UiOpen")
	UiKit.open("Hangar", Hangar.close, main.gui)
end

function Hangar.close()
	if not opened then
		return
	end
	putOn()
	opened = false
	animate = nil
	stage.set(nil)
	screen.show(false)
	HangarSet.demo(nil)
	HangarSet.hide(false)
	HangarSet.shot("home")
	HangarSet.frame(0)
	UiKit.closed("Hangar")
	ctx.Home.refocus()
end

function Hangar.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Hangar", 30)
	screen.fit(build, function()
		if opened then
			HangarSet.frame(if small then 0.04 else 0.02)
			fill()
			choose(chosen)
			UiKit.focus(main.gui)
		end
	end)
	screen.show(false)
	UiKit.onProfile(draw)
end

function Hangar.start(_context: any)
	RunService.RenderStepped:Connect(function(dt: number)
		if not opened then
			return
		end
		clock += dt
		if animate then
			animate(clock)
		end
		if wish and clock - wish.at > 0.35 and not busy then
			task.spawn(putOn)
		end
	end)
end

return Hangar
