--!strict
-- The menu: your plane in the hangar, the next mission as a film poster, and one button that starts it. Also the one place
-- that knows whether you are at home, flying or looking at results.
--   Home.play(mode?)       straight into the mission on the poster, or "Battle"
--   Home.leave()           back home; a bot takes the seat
--   Home.flying()          true from play() until leave() (results included)
--   Home.blocking()        a menu is open: Input should not steer or shoot
--   Home.isOpen() / Home.refocus() / Home.matchOver() / Home.nextMatch()
--   Home.choose(id)        which poster is in front
--   Home.again(id, level)  from the end screen: asks for the next mission, with the same squad
--   Home.firstFlight()     this person has never flown: no menu, no briefing
--   Home.hideButtons()     only the hangar, for filming, until the next touch
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local MeshKit = require(Shared.MeshKit)
local MeshOrder = require(Shared.Config.MeshOrder)
local Net = require(Shared.Net)
local Ops = require(Shared.Config.Ops)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local Shop = require(Shared.Config.Shop)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)
local Avatars = require(script.Parent.Parent.Avatars)
local Bold = require(script.Parent.Parent.Bold)
local Fetch = require(script.Parent.Parent.Fetch)
local HangarSet = require(script.Parent.Parent.HangarSet)
local PickCard = require(script.Parent.Parent.PickCard)
local Posters = require(script.Parent.Parent.Posters)
local Progress = require(script.Parent.Parent.Progress)
local UiKit = require(script.Parent.Parent.UiKit)

local V2, off = Vector2.new, UDim2.fromOffset
local Home = {}

local ctx: any
local screen: UiKit.Screen
local open = false
local flying = false
local seatBy = 0 -- no seat by then: back home
local asking = false
local AWAY = 40 -- seconds to wait for a seat on another server, or until the squad has chosen its next mission
local seated = false
local seatLost: number? = nil
local notice: { text: string, at: number }? = nil -- the last thing the server said to us alone
local clock = 0
local small = false -- a phone: less room everywhere

type Card = {
	id: string,
	box: any,
	poster: Posters.Poster,
	stars: any,
	starKey: string,
	dark: boolean?,
	big: any,
	little: any,
	lock: any,
	rim: any,
	front: boolean?,
}
local cards: { [string]: Card } = {}
local ORDER: { string } = table.clone(Ops.Order)
table.insert(ORDER, "battle")
local front = Ops.Order[1]
local chosen = false -- you picked a poster yourself: the menu no longer turns to the next mission
local level = 1
local fan: any
local frontWide, sideWide, sideTall, fanTall = 0, 0, 0, 0
local go: Bold.Button
local goShift = 0
local filming = false -- buttons away until the next touch
local join: { box: any, face: any, of: number }
local chips: { box: any, list: { Bold.Button } }
local tag: { box: any, name: any, price: any, bar: any, lead: any }
local plate: { name: any, line: any } -- which plane it is
local news: any -- a corner of orange: something to do in the hangar
local stars: { box: any, label: any }
local corner: any -- the other doors
local ready: { box: any, view: UiKit.View, name: any, price: any, id: string? } -- a plane there are coins for already
local saving: any
local squad: { screen: UiKit.Screen, open: boolean, code: any, list: any, head: any, make: Bold.Button, leave: Bold.Button }

-- Posters ------------------------------------------------------------------------------------------------------------

local function draw() end -- set below
local function goText(): (string, string, boolean)
	if asking then
		return "READY!", "good", true -- the server may take a moment
	elseif front == "battle" then
		return "PLAY", "go", true
	elseif not Progress.open(front, 1) then
		return "LOCKED", "off", false
	end
	return "PLAY", "go", true
end

-- The one you chose stands tall on the right, the three others beside it
local GAP = 10
local function spread(now: boolean?)
	local row = 0
	for _, id in ORDER do
		local card = cards[id]
		local on = id == front
		local place, size
		if on then
			place, size = off(sideWide + GAP, 0), off(frontWide, fanTall)
		else
			place, size = off(0, row * (sideTall + GAP)), off(sideWide, sideTall)
			row += 1
		end
		card.box.ZIndex = if on then 5 else 4
		card.big.Visible, card.little.Visible = on, not on
		card.rim.Visible = on
		if card.front ~= on then
			card.front = on
			card.poster.view.ImageColor3 = if on then Color3.new(1, 1, 1) else Bold.seat
			card.starKey = ""
		end
		if now then
			card.box.Position, card.box.Size = place, size
		else
			UiKit.tween(card.box, 0.28, { Position = place, Size = size }, "Quad")
		end
	end
end

function Home.choose(id: string, byHand: boolean?)
	if not cards[id] then
		return
	end
	if id ~= front then
		front = id
		UiKit.sound("UiTap")
		spread()
		level = Progress.level(id)
	end
	chosen = chosen or byHand == true
	draw()
end

local function turnPage(by: number)
	local at = table.find(ORDER, front) :: number
	Home.choose(ORDER[(at - 1 + by) % #ORDER + 1], true)
end

local function makeCard(id: string): Card
	local battle = id == "battle"
	local hit = UiKit.new("TextButton", { Name = "Poster_" .. id, Text = "", AutoButtonColor = false, Size = off(frontWide, fanTall) }, fan)
	local poster = Posters.new(id, { Name = "Art", Size = UDim2.fromScale(1, 1) }, hit)
	local inner = poster.inner
	-- large: OPERATION and its name on one line; beside it: one word under the other, on a flat one (a phone) side by side
	local whole = table.concat(poster.title, " ")
	local letter = Bold.fit(whole, fanTall * 0.16, frontWide - 24, "title")
	local big = UiKit.group({
		Name = "Title",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, 0, 1, -10),
		Size = UDim2.new(1, 0, 0, letter * 1.3 + 20),
		ZIndex = 4,
	}, inner)
	Bold.name(
		if battle then "RED OR BLUE" else "OPERATION",
		if small then 20 else 21,
		{ Size = UDim2.new(1, 0, 0, 22) },
		big,
		Bold.white,
		"Center"
	)
	Bold.words(
		whole,
		letter,
		{ AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, letter * 1.2) },
		big,
		Bold.white,
		"Center",
		nil,
		"title"
	)
	local flat = sideTall < 110
	local lines = if flat then { whole } else poster.title
	local side = if flat then Bold.fit(whole, 27, sideWide - 12, "title") else math.floor(math.min(33, sideTall * 0.23))
	local little = UiKit.group({
		Name = "Little",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, 0, 1, if flat then -5 else -8),
		Size = UDim2.new(1, 0, 0, side * #lines),
		ZIndex = 4,
	}, inner)
	for i, word in lines do
		Bold.words(
			word,
			side,
			{ Position = off(0, (i - 1) * side), Size = UDim2.new(1, 0, 0, side) },
			little,
			Bold.white,
			"Center",
			nil,
			"title"
		)
	end
	local row = UiKit.group({ Name = "Stars", Position = off(12, 10), Size = off(110, 28), ZIndex = 5 }, inner)
	local lock = UiKit.group({
		Name = "Lock",
		AnchorPoint = V2(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 28),
		Size = UDim2.new(1, 0, 0, 52),
		ZIndex = 6,
		Visible = false,
	}, inner)
	local rim = UiKit.group({ Name = "Rim", Position = off(-5, -5), Size = UDim2.new(1, 10, 1, 10), ZIndex = 7 }, hit)
	UiKit.stroke(rim, Bold.go, 2, 0)
	hit.Activated:Connect(function()
		if id == front then
			if battle or Progress.open(id, 1) then
				Home.play()
			end
		else
			Home.choose(id, true)
		end
	end)
	UiKit.ring(hit, 0)
	return { id = id, box = hit, poster = poster, stars = row, starKey = "", dark = nil, big = big, little = little, lock = lock, rim = rim }
end

local function drawCard(card: Card)
	local id = card.id
	local battle = id == "battle"
	local dark = not battle and not Progress.open(id, 1)
	if card.dark ~= dark then
		if card.dark ~= nil or dark then
			card.poster.set(dark)
		end
		card.dark = dark
		card.lock:ClearAllChildren()
		card.lock.Visible = dark
		if dark then
			local need = Ops.Operations[id].needs
			local slab = Bold.slab(
				{ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 52) },
				card.lock,
				Bold.ink,
				0
			)
			Bold.icon("lock", 9, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2) }, slab.face, Bold.soft)
			local text = if need then "WIN " .. string.upper(Ops.Operations[need.op].name) else "SOON"
			Bold.words(
				text,
				Bold.fit(text, 18, sideWide - 4),
				{ Position = off(0, 26), Size = UDim2.new(1, 0, 0, 22) },
				slab.face,
				Bold.white,
				"Center",
				0
			)
		end
	end
	local have = if battle then 0 else Progress.stars(id, if id == front then level else Progress.level(id))
	local key = `{have}{dark}{id == front}`
	if card.starKey ~= key and not battle then
		card.starKey = key
		card.stars:ClearAllChildren()
		card.stars.Visible = not dark
		local size = if id == front then (if small then 28 else 32) else (if small then 22 else 24)
		card.stars.AnchorPoint = if id == front then V2(0, 0) else V2(0.5, 0)
		card.stars.Position = if id == front then off(12, 10) else UDim2.new(0.5, 0, 0, 8)
		card.stars.Size = off(size * 3.6, size)
		for i = 1, 3 do
			Bold.star(size, i <= have, { Position = off((i - 1) * size * 1.3, 0) }, card.stars)
		end
	end
end

-- The plane -----------------------------------------------------------------------------------------------------------

-- Are the uploaded meshes of this plane here and fetched? The first time they are not, the menu draws it again as soon as they are
local fetched: { [string]: boolean } = {}
local standing: { string } = {} -- the planes in the menu
local drawPlane: () -> ()
local function meshes(id: string): boolean
	if fetched[id] == nil then
		local sets = { "soft", if MeshKit.known(id .. "Menu") then id .. "Menu" else id, "stand" }
		if Fetch.left() > 0 then
			Fetch.warm(sets)
		end
		fetched[id] = MeshKit.ready(sets)
		MeshKit.onReady(function()
			task.spawn(function()
				MeshKit.preload(sets)
				fetched[id] = true
				if open then
					drawPlane()
				end
			end)
		end, sets)
	end
	return fetched[id]
end

function drawPlane()
	if ctx.Hangar.isOpen() then -- something else stands there now
		return
	end
	local id, look = UiKit.myLook(Paints.Squad)
	local me = Players.LocalPlayer.UserId
	local key = `{id}{look.mastery}{look.paint}{look.decal}{look.propeller}{Avatars.ready(me)}|`
	local inPlace = HangarSet.key() == key .. "false"
	key ..= tostring(meshes(id))
	if key ~= HangarSet.key() then
		look.rider = not MeshKit.whole(id .. "Menu") -- an empty cockpit: you stand beside it. The uploaded jets have smoked glass
		HangarSet.plane(PlaneModel.build(id, look, { fine = true, show = true, scale = HangarSet.fit(id) }), key, inPlace)
	end
	HangarSet.crew({ { who = me, kind = 1, at = "owner" } })
	local text = string.upper(if Kits.Planes[id] then Kits.Planes[id].name else id)
	plate.name.Text = text
	plate.line.Size = off(Bold.width(text, plate.name.TextSize / 0.72, "name"), 2)
	local want = Progress.nextPlane()
	standing = if want then { id, want } else { id }
	if want then
		HangarSet.next(
			PlaneModel.build(
				want,
				{ paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = Paints.Squad } :: any,
				{ detail = not small, fine = not small, show = true, scale = HangarSet.fit(want) * 0.9 }
			),
			`{want}{meshes(want)}`
		)
	else
		HangarSet.next(nil, "")
	end
end

-- Somebody here is flying already
local function drawJoin()
	local mode, who, count, user = Progress.playing()
	join.box.gui.Visible = who ~= nil
	chips.box.Visible = who == nil and front ~= "battle"
	if who then
		join.box.set(if mode == "Battle" then `JOIN {string.upper(who)}: BATTLE` else `JOIN {string.upper(who)}  {count}/3`)
		join.box.label.TextSize = Bold.fit(join.box.label.Text, if small then 24 else 28, join.box.gui.Size.X.Offset * 0.76)
		if join.of ~= user then
			join.of = user
			join.face.Image = `rbxthumb://type=AvatarHeadShot&id={user}&w=150&h=150`
		end
	end
end

local function drawAll()
	local view: any = UiKit.profile
	if not open or not view then
		return
	end
	if not chosen then
		local id = Progress.next()
		if id ~= front then
			front = id
			spread(true)
		end
		level = Progress.level(front)
	end
	drawPlane()
	for _, card in cards do
		drawCard(card)
	end
	local text, kind, on = goText()
	go.set(text, kind, on)
	go.gui.Mark.Visible = on
	go.label.Position = off(if on then goShift else 0, 0)
	for i, chip in chips.list do
		local can = Progress.open(front, i)
		chip.set(nil, if i == level then "paper" else "dark", can)
		chip.gui.Lock.Visible = not can
	end
	stars.label.Text = `{Progress.allStars()}`
	saving.Visible = view.status == "temporary"
	local want, price = Progress.nextPlane()
	tag.box.Visible = want ~= nil
	if want then
		tag.name.Text = string.upper(Kits.Planes[want].name)
		tag.price.Text = UiKit.comma(price)
		tag.bar.Size = UDim2.fromScale(math.clamp(view.parts / math.max(price, 1), 0.03, 1), 1)
	end
	news.Visible = PickCard.waiting() > 0 or (want ~= nil and view.parts >= price)
	local can, cost = Progress.canGet()
	ready.box.Visible = can ~= nil
	if can and can ~= ready.id then
		ready.id = can
		ready.view.set(
			PlaneModel.build(
				can,
				{ paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = Paints.Squad } :: any,
				{ detail = false }
			)
		)
		ready.name.Text = string.upper(Kits.Planes[can].name)
		ready.name.TextSize = Bold.fit(ready.name.Text, if small then 20 else 23, ready.box.Size.X.Offset - 8)
		ready.price.Text = UiKit.comma(cost)
	end
	drawJoin()
end
draw = drawAll

-- Friends ----------------------------------------------------------------------------------------------------------------

local function drawSquad()
	local view = UiKit.profile
	if not view or not squad.open then
		return
	end
	local mine = view.squad
	squad.code.Text = if mine then mine.code else "-----"
	squad.make.gui.Visible = mine == nil
	squad.leave.gui.Visible = mine ~= nil
	squad.list:ClearAllChildren()
	local names: { any } = if mine then mine.members else (view.friends :: any) or {}
	squad.head.Text = if mine then "YOUR SQUAD" elseif #names > 0 then "FRIENDS HERE" else "SAY THIS CODE OUT LOUD"
	for i = 1, math.min(#names, Shop.Squad.size) do
		local slab = Bold.slab({ Position = off((i - 1) % 2 * 190, (i - 1) // 2 * 46), Size = off(184, 40) }, squad.list, Bold.nightUp, 8)
		local name = tostring(names[i])
		Bold.words(name, math.min(21, 150 / (#name * 0.5)), { Size = UDim2.fromScale(1, 1) }, slab.face, Bold.white, "Center", 0)
	end
end

local function closeSquad()
	squad.open = false
	squad.screen.show(false)
	UiKit.closed("Squad")
	Home.refocus()
end

local function openSquad()
	squad.open = true
	squad.screen.show(true)
	drawSquad()
	UiKit.sound("UiOpen")
	UiKit.open("Squad", closeSquad, if squad.make.gui.Visible then squad.make.gui else squad.leave.gui)
end

local function buildSquad()
	local s = UiKit.screen("Squad", 40)
	local shade = UiKit.new("Frame", {
		Name = "Shade",
		Position = off(-160, -160),
		Size = UDim2.new(1, 320, 1, 320),
		BackgroundColor3 = Bold.ink,
		BackgroundTransparency = 0.12,
		Active = true,
		ZIndex = 0,
	}, s.root)
	UiKit.fade(shade, 0.06, 0.2, 20)
	local page = UiKit.group(
		{ Name = "Page", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(860, 440), ZIndex = 2 },
		s.root
	)
	Bold.words("FRIENDS", 74, { Position = off(0, -6), Size = off(400, 74) }, page)
	Bold.words("+10% coins together", 25, { Position = off(4, 64), Size = off(400, 28) }, page, Bold.soft, "Left", 2)
	Bold.button({
		text = "BACK",
		kind = "dark",
		size = 25,
		lip = 4,
		lean = 10,
		sound = "UiClose",
		onClick = closeSquad,
		props = { Name = "Back", AnchorPoint = V2(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = off(118, Ui.Touch) },
	}, page)
	-- left: your code, and who is with you
	local ticket = Bold.slab({ Name = "Ticket", Position = off(0, 112), Size = off(410, 236) }, page, Bold.night, 24)
	local head = Bold.words("", 22, { Position = off(0, 10), Size = UDim2.new(1, 0, 0, 26) }, ticket.face, Bold.soft, "Center", 0)
	local code =
		Bold.words("", 84, { Name = "Code", Position = off(0, 38), Size = UDim2.new(1, 0, 0, 88) }, ticket.face, Bold.white, "Center", 0)
	local list = UiKit.group({ Name = "Names", Position = off(-8, 134), Size = off(380, 92) }, ticket.face)
	local busy = false
	local function ask(name: string, data: any?): any
		if busy then
			return nil
		end
		busy = true
		local answer = UiKit.action(name, data)
		busy = false
		drawSquad()
		return answer
	end
	local make = Bold.button({
		text = "START A SQUAD",
		kind = "good",
		size = 32,
		onClick = function()
			ask("SquadCreate")
		end,
		props = { Name = "Make", Position = off(0, 366), Size = off(400, 66) },
	}, page)
	local leave = Bold.button({
		text = "LEAVE",
		kind = "dark",
		size = 28,
		onClick = function()
			ask("SquadLeave")
		end,
		props = { Name = "Leave", Position = off(0, 366), Size = off(200, 66), Visible = false },
	}, page)
	-- right: a friend's code, or call one over
	Bold.words("Got a code?", 30, { Position = off(450, 116), Size = off(380, 34) }, page, Bold.white, "Left", 2)
	local field = Bold.slab({ Name = "Field", Position = off(440, 158), Size = off(256, 72) }, page, Bold.paper, 14)
	local typed = UiKit.new("TextBox", {
		Name = "Typed",
		Size = UDim2.fromScale(1, 1),
		Text = "",
		PlaceholderText = "CODE",
		PlaceholderColor3 = Bold.empty,
		ClearTextOnFocus = false,
		FontFace = Bold.Heavy,
		TextSize = 44,
		TextColor3 = Bold.ink,
	}, field.face)
	Bold.button({
		text = "JOIN",
		kind = "good",
		size = 34,
		onClick = function()
			local answer = ask("SquadJoin", { code = string.upper((string.gsub(typed.Text, "%s", ""))) })
			if answer and answer.ok then
				typed.Text = ""
			end
		end,
		props = { Name = "JoinCode", Position = off(704, 158), Size = off(156, 72) },
	}, page)
	Bold.button({
		text = "INVITE A FRIEND",
		kind = "go",
		size = 40,
		onClick = function()
			UiKit.invite()
		end,
		props = { Name = "Invite", Position = off(440, 330), Size = off(420, 102) },
	}, page)
	Bold.words("They land right in your squad!", 22, { Position = off(452, 294), Size = off(400, 26) }, page, Bold.white, "Left", 2)
	s.show(false)
	squad = { screen = s, open = false, code = code, list = list, head = head, make = make, leave = leave }
end

-- Building it -----------------------------------------------------------------------------------------------------------

-- One of the doors: black glass, a line picture, its name
local function door(i: number, text: string, icon: string, wide: number, tall: number, onClick: () -> ()): any
	local hit = UiKit.new(
		"TextButton",
		{ Name = text, Text = "", AutoButtonColor = false, Position = off((i - 1) * (wide + 7), 0), Size = off(wide, tall) },
		corner
	)
	local shape = Bold.shape(UiKit.group({ Name = "Plate", Size = UDim2.fromScale(1, 1) }, hit), tall, "", 0)
	local function dress(up: boolean)
		shape.paint(Bold.ink, nil, if up then Theme.Glass.clear * 0.5 else Theme.Glass.clear)
		shape.line(Theme.Glass.line, if up then Theme.Glass.lineUp else Theme.Glass.lineClear)
	end
	dress(false)
	if icon ~= "" then
		Bold.icon(
			icon,
			tall * 0.2,
			{ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.37), ZIndex = 3 },
			hit,
			Bold.white,
			math.max(1.6, tall * 0.021)
		)
	end
	Bold.words(text, if small then 20 else 23, {
		Name = "Label",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, 0, 1, -tall * 0.05),
		Size = UDim2.new(1, 0, 0, tall * 0.3),
		ZIndex = 3,
	}, hit, Bold.white, "Center", 0)
	hit.MouseEnter:Connect(function()
		UiKit.sound("UiHover")
		dress(true)
	end)
	hit.MouseLeave:Connect(function()
		dress(false)
	end)
	hit.Activated:Connect(function()
		UiKit.sound("UiTap")
		onClick()
	end)
	UiKit.ring(hit, 0)
	return hit
end

-- The name of the game, under Roblox's own buttons and clear of every plane's tail (tests/ui.luau). The picture takes over from
-- the letters in the same place once it has loaded
local brand: any -- its box
local lettered = false -- it was here before: a menu built anew shows it at once
local function title(margin: number, root: any)
	local wide = if small
		then math.clamp(166 + (screen.width - 1024) * 0.64, 158, 232)
		else math.min(205 + math.max((1280 - screen.width) * 0.22, (screen.width - 1280) * 0.15), 190 + math.max(screen.width - 965, 0) * 0.9, 255) -- (4:3: the next plane's plate is close)
	local tall = wide * 438 / 1024
	local box = UiKit.group(
		{ Name = "Title", Position = off(margin, math.max(Ui.TopBar / screen.scale, 58)), Size = off(wide, tall), ZIndex = 6 },
		root
	)
	brand = box
	local words = {}
	for i, text in Ui.Title do
		local size = math.floor(tall * (if i == 1 then 0.4 else 0.56))
		words[i] = Bold.words(
			text,
			Bold.fit(text, size, wide, "title"),
			{ Position = UDim2.fromScale(0, if i == 1 then 0 else 0.42), Size = UDim2.fromScale(1, if i == 1 then 0.42 else 0.58) },
			box,
			if i == 1 then Theme.Picture.cream else Theme.Picture.orange,
			"Left",
			0,
			"title"
		)
		UiKit.new("UIStroke", { Color = Bold.ink, Thickness = if small then 1.5 else 2.5 }, words[i]) -- the bright lamp is behind it
	end
	local picture = Theme.Picture.letters
	if picture == "" then
		return
	end
	local image = UiKit.new("ImageLabel", {
		Name = "Letters",
		Image = picture,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 2,
	}, box)
	local function swap()
		image.Visible = lettered
		for _, word in words do
			word.Visible = not lettered
		end
	end
	swap()
	if not lettered then
		task.spawn(function()
			ContentProvider:PreloadAsync({ image }, function(_, status: Enum.AssetFetchStatus)
				lettered = lettered or status == Enum.AssetFetchStatus.Success
			end)
			swap()
		end)
	end
end

local swipe: Vector3? = nil
local function build(phone: boolean)
	local root = screen.root
	small = phone
	-- the hangar is the picture; only behind the letters it darkens
	local floor = UiKit.new("Frame", {
		Name = "Shade",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, -160, 1, 160),
		Size = UDim2.new(1, 320, 0, 160 + (if small then 150 else 200)),
		BackgroundColor3 = Bold.ink,
		ZIndex = 0,
	}, root)
	UiKit.fade(floor, 1, 0.1, 90)

	local tap = UiKit.new("TextButton", {
		Name = "Tap",
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromScale(0.14, 0.16),
		Size = UDim2.new(0.46, 0, 0.6, 0),
		Selectable = false,
	}, root)
	tap.Activated:Connect(function()
		HangarSet.tap()
		UiKit.sound("PlaneStart")
	end)

	-- the right side: posters, the levels, then the one big button; as wide as each other
	local margin, foot = if small then 22 else 46, if small then 18 else 40
	title(margin, root)
	local wide = if small then 350 else 404
	local playTall, chipTall = if small then 86 else 110, if small then Ui.Touch else 48
	local head = if small then 62 else 84
	fanTall = math.min(screen.height - foot - playTall - 12 - chipTall - 14 - head, if small then 330 else 420)
	frontWide = math.floor(math.min(wide * 0.665, fanTall * 0.72))
	sideWide = wide - frontWide - GAP
	sideTall = math.floor((fanTall - GAP * (#ORDER - 2)) / (#ORDER - 1))
	fan = UiKit.group({
		Name = "Fan",
		AnchorPoint = V2(1, 1),
		Position = UDim2.new(1, -margin, 1, -(foot + playTall + 12 + chipTall + 14)),
		Size = off(wide, fanTall),
		ZIndex = 3,
	}, root)
	for _, id in ORDER do
		cards[id] = makeCard(id)
	end
	spread(true)
	fan.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			swipe = input.Position
		end
	end)

	local letter = if small then 58 else 70
	go = Bold.button({
		text = "PLAY",
		kind = "go",
		font = "name",
		size = letter,
		sound = "UiPlay",
		onClick = function()
			Home.play()
		end,
		props = {
			Name = "Play",
			AnchorPoint = V2(1, 1),
			Position = UDim2.new(1, -margin, 1, -foot),
			Size = off(wide, playTall),
			ZIndex = 12,
		},
	}, root)
	goShift = letter * 0.42
	Bold.triangle(letter * 0.44, {
		Name = "Mark",
		AnchorPoint = V2(0.5, 0.5),
		Position = UDim2.new(0.5, goShift - Bold.width("PLAY", letter, "name") / 2 - letter * 0.52, 0.5, 0),
		ZIndex = 5,
	}, go.gui, Bold.onGo)

	-- Easy, Hard, Legend
	local row = UiKit.group({
		Name = "Levels",
		AnchorPoint = V2(1, 1),
		Position = UDim2.new(1, -margin, 1, -(foot + playTall + 12)),
		Size = off(wide, chipTall),
		ZIndex = 14,
		Visible = false,
	}, root)
	chips = { box = row, list = {} }
	for i, def in Ops.Levels do
		local chip = Bold.button({
			text = string.upper(def.name),
			kind = "dark",
			size = if small then 23 else 25,
			onClick = function()
				level = i
				draw()
			end,
			props = { Name = "Level" .. i, Position = UDim2.fromScale((i - 1) / 3, 0), Size = UDim2.new(1 / 3, 0, 0, chipTall) },
		}, row)
		Bold.icon(
			"lock",
			8,
			{ Name = "Lock", AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, -3), ZIndex = 5, Visible = false },
			chip.gui,
			Bold.soft
		)
		chips.list[i] = chip
	end
	local joiner = Bold.button({
		text = "JOIN",
		kind = "good",
		size = if small then 24 else 28,
		onClick = function()
			Home.play("Join")
		end,
		props = {
			Name = "Join",
			AnchorPoint = V2(1, 1),
			Position = UDim2.new(1, -margin, 1, -(foot + playTall + 12)),
			Size = off(wide, chipTall),
			ZIndex = 14,
			Visible = false,
		},
	}, root)
	-- whose plane it is: their own face
	local photo = UiKit.new("ImageLabel", {
		Name = "Friend",
		AnchorPoint = V2(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = off(chipTall - 8, chipTall - 8),
		BackgroundColor3 = Bold.seat,
		ZIndex = 8,
	}, joiner.gui)
	join = { box = joiner, face = photo, of = 0 }

	-- top right: stars, coins, the gear, on one plate
	local bank = UiKit.group({
		Name = "Bank",
		AnchorPoint = V2(1, 0),
		Position = UDim2.new(1, -margin, 0, if small then 4 else 26),
		Size = off(330, 50),
		ZIndex = 9,
	}, root)
	local shape = Bold.shape(UiKit.group({ Name = "Plate", Size = UDim2.fromScale(1, 1) }, bank), 50, "tr bl", 11)
	shape.paint(Bold.ink, nil, Theme.Glass.clear)
	shape.line(Theme.Glass.line, Theme.Glass.lineClear)
	for _, x in { 100, 268 } do
		UiKit.new("Frame", {
			Name = "Rule",
			Position = off(x, 11),
			Size = off(1, 28),
			BackgroundColor3 = Theme.Glass.line,
			BackgroundTransparency = 0.65,
			ZIndex = 2,
		}, bank)
	end
	local starHit = UiKit.new(
		"TextButton",
		{ Name = "AllStars", Text = "", AutoButtonColor = false, Position = off(0, -4), Size = off(100, Ui.Touch), ZIndex = 9 },
		bank
	)
	Bold.star(30, true, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), ZIndex = 5 }, starHit)
	stars = {
		box = starHit,
		label = Bold.words("0", 32, { Position = off(54, 0), Size = UDim2.new(1, -54, 1, 0) }, starHit, Bold.white, "Left", 0),
	}
	starHit.Activated:Connect(function()
		UiKit.sound("UiTap")
		ctx.Goals.open()
	end)
	UiKit.ring(starHit, 0)
	Bold.coin(32, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 114, 0.5, 0), ZIndex = 5 }, bank)
	Bold.counting(
		Bold.words(
			"",
			32,
			{ Name = "Coins", Position = off(154, 0), Size = UDim2.new(0, 112, 1, 0), ZIndex = 5 },
			bank,
			Bold.white,
			"Left",
			0
		)
	)
	local gear = UiKit.new(
		"TextButton",
		{ Name = "Settings", Text = "", AutoButtonColor = false, Position = off(269, -4), Size = off(61, Ui.Touch), ZIndex = 9 },
		bank
	)
	Bold.icon("gear", 14, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, gear, Bold.soft, 2)
	UiKit.ring(gear, 0)
	gear.Activated:Connect(function()
		UiKit.sound("UiTap")
		ctx.Settings.open()
	end)

	-- what you could fly next: a plate above that plane, and a line down to it
	local tagWide, tagTall = if small then 190 else 250, if small then 62 else 112
	local label = UiKit.new(
		"TextButton",
		{ Name = "NextPlane", Text = "", AutoButtonColor = false, AnchorPoint = V2(0.5, 0), Size = off(tagWide, tagTall), ZIndex = 4 },
		root
	)
	local card = Bold.shape(UiKit.group({ Name = "Plate", Size = UDim2.fromScale(1, 1) }, label), tagTall, "tr bl", 10)
	card.paint(Bold.ink, nil, Theme.Glass.clear * 0.8)
	card.line(Theme.Glass.line, Theme.Glass.lineClear)
	local lead =
		UiKit.new("Frame", { Name = "Lead", Position = UDim2.fromScale(0.5, 1), Size = off(1, 24), BackgroundColor3 = Bold.white }, label)
	local spot = UiKit.new(
		"Frame",
		{ Name = "Spot", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = off(6, 6), BackgroundColor3 = Bold.go },
		lead
	)
	UiKit.corner(spot)
	local halo = UiKit.group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(13, 13) }, spot)
	UiKit.corner(halo)
	UiKit.stroke(halo, Bold.go, 1.5, 0)
	local info = UiKit.group({ Name = "Info", Position = off(13, 0), Size = UDim2.new(1, -26, 1, 0), ZIndex = 3 }, label)
	-- a phone has room for two lines: NEXT and the price share the first
	Bold.words(
		"NEXT",
		if small then 20 else 22,
		{ Position = off(0, if small then 6 else 8), Size = off(100, 22) },
		info,
		Bold.go,
		"Left",
		0
	)
	local second = if small then 5 else 74
	local price = Bold.words("", if small then 21 else 26, {
		AnchorPoint = V2(if small then 1 else 0, 0),
		Position = if small then UDim2.new(1, 0, 0, second) else off(32, second),
		Size = off(if small then 62 else 80, if small then 24 else 30),
	}, info, Bold.white, if small then "Right" else "Left", 0)
	Bold.coin(
		if small then 20 else 26,
		{ AnchorPoint = V2(if small then 1 else 0, 0), Position = if small then UDim2.new(1, -66, 0, second + 2) else off(0, 76) },
		info
	)
	local name = Bold.name(
		"",
		if small then 21 else 27,
		{ Position = off(0, if small then 29 else 32), Size = UDim2.new(1, 0, 0, if small then 22 else 28) },
		info
	)
	if not small then
		UiKit.new("Frame", {
			Name = "Rule",
			Position = off(0, 67),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Bold.white,
			BackgroundTransparency = 0.2,
		}, info)
	end
	local groove = UiKit.new("Frame", {
		Position = if small then off(0, 53) else off(112, 88),
		Size = UDim2.new(1, if small then 0 else -112, 0, if small then 3 else 4),
		BackgroundColor3 = Bold.white,
		BackgroundTransparency = 0.72,
	}, info)
	tag = {
		box = label,
		name = name,
		price = price,
		bar = UiKit.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Bold.fill }, groove),
		lead = lead,
	}
	label.Activated:Connect(function()
		UiKit.sound("UiTap")
		ctx.Hangar.open("planes", (Progress.nextPlane()))
	end)

	-- bottom left: which plane this is, three doors, and a plane you can have already
	local doorWide, doorTall = if small then 112 else 118, if small then 80 else 94
	corner = UiKit.group({
		Name = "Doors",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, margin, 1, -foot),
		Size = off(doorWide * 4 + 21, doorTall),
		ZIndex = 6,
	}, root)
	local size = if small then 31 else 40
	local mine = UiKit.group({
		Name = "Mine",
		AnchorPoint = V2(0, 1),
		Position = UDim2.new(0, margin, 1, -(foot + doorTall + 14)),
		Size = off(420, size * 1.1 + 6),
		ZIndex = 6,
	}, root)
	plate = {
		name = Bold.name("", size, { Name = "Plane", Size = UDim2.new(1, 0, 1, -6) }, mine),
		line = UiKit.new(
			"Frame",
			{ Name = "Line", AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = off(200, 2), BackgroundColor3 = Bold.go },
			mine
		),
	}
	local hangar = door(1, "HANGAR", "hangar", doorWide, doorTall, function()
		ctx.Hangar.open("planes")
	end)
	news = UiKit.group(
		{ Name = "News", AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = off(18, 18), Visible = false, ZIndex = 5 },
		hangar
	)
	Bold.half(news, "bl", 18).BackgroundColor3 = Bold.go
	door(2, "MISSILES", "missile", doorWide, doorTall, function()
		ctx.Hangar.open("missiles")
	end)
	door(3, "FRIENDS", "friends", doorWide, doorTall, openSquad)
	local plane = door(4, "Ready", "", doorWide, doorTall, function()
		ctx.Hangar.open("planes", ready.id)
	end)
	local coin = if small then 15 else 18
	Bold.coin(coin, { Position = off(8, 7), ZIndex = 5 }, plane)
	ready = {
		box = plane,
		view = UiKit.view({
			Name = "Model",
			Position = off(if small then 24 else 22, if small then 8 else 10),
			Size = off(doorWide - (if small then 28 else 24), math.floor(doorTall * 0.62)),
			ZIndex = 3,
		}, nil, { yaw = 218, tilt = 16, margin = 1 }, plane),
		name = plane:FindFirstChild("Label"),
		price = Bold.words(
			"",
			if small then 17 else 20,
			{ Name = "Price", Position = off(coin + 12, 5), Size = off(60, coin + 4), ZIndex = 5 },
			plane,
			Bold.white,
			"Left",
			0
		),
		id = nil,
	}
	plane.Visible = false
	saving =
		Bold.words("Saving is slow. Fly on!", 18, { Position = off(Ui.TopLeft, 12), Size = off(300, 24), Visible = false }, root, Bold.want)
end

function Home.hideButtons()
	filming = open
end

function Home.isOpen(): boolean
	return open
end

function Home.flying(): boolean
	return flying
end

function Home.blocking(): boolean
	return open or UiKit.top() ~= nil
end

function Home.refocus()
	if open and UiKit.top() == "Home" then
		draw()
		UiKit.focus(go.gui)
	elseif ctx.Results.isOpen() and UiKit.top() == "Results" then
		UiKit.focus(nil)
	end
end

-- The gauges are there while you fly, not under a film or a briefing
local flightOn = false
local function gauges(on: boolean)
	flightOn = on
	local up = on and not ctx.Briefing.busy()
	if ctx.Hud.isVisible() ~= up then
		ctx.Hud.visible(up)
		ctx.Feed.visible(up)
	end
end

local function showHome()
	local covered = UiKit.top() ~= nil and UiKit.top() ~= "Home"
	open, chosen = true, false
	screen.show(true)
	gauges(false)
	ctx.CameraRig.mode("menu")
	HangarSet.shot("home", true)
	HangarSet.frame(0)
	HangarSet.show(true)
	draw()
	UiKit.open("Home", function() end, go.gui, covered)
end

local function showFlight()
	open = false
	screen.show(false)
	HangarSet.show(false)
	UiKit.closed("Home")
	UiKit.focus(nil)
	ctx.CameraRig.mode("fly")
	gauges(true)
end

-- `mode`: "Join" goes where somebody flies already; nothing: what the poster in front says
function Home.play(mode: string?)
	if flying then
		return
	end
	local id, at = front, level -- as chosen now: another poster may be in front when the answer comes
	local what, data = "StartOp", { id = id, level = at } :: any
	if mode == "Join" then
		what, data = "JoinMode", nil
	elseif front == "battle" then
		what, data = "StartBattle", nil
	end
	if asking then
		return
	end
	asking = true
	draw()
	task.spawn(function()
		local answer = UiKit.action(what, data) -- says why not, if not
		asking = false
		draw()
		if not answer.ok or flying then
			return
		end
		flying, seated, seatLost = true, false, nil
		-- another place takes longer than a seat here
		seatBy = clock + (if answer.away or answer.waiting then AWAY else 12)
		if not answer.away and not answer.waiting then
			Net.event("Play"):FireServer()
		end
		showFlight()
		if answer.waiting then
			UiKit.toast(Ui.Mission.waiting)
		elseif what == "StartOp" and not answer.away then
			ctx.Briefing.launch(id, at)
		end
	end)
end

-- From the end screen: true once the server has taken it. The mission starts for the whole squad at once ("brief")
function Home.again(id: string, nextLevel: number): boolean
	if not flying then
		return false
	end
	local answer = UiKit.action("StartOp", { id = id, level = nextLevel })
	if answer.ok then
		front, level = id, nextLevel
	end
	return answer.ok == true
end

-- Nobody who has never flown sees a menu, a briefing or a choice
function Home.firstFlight(): boolean
	local view: any = UiKit.profile
	return view ~= nil and view.status ~= "loading" and not view.tutorialDone and Progress.flown() == 0
end

function Home.leave()
	if flying then
		flying = false
		Net.event("Leave"):FireServer()
	end
	ctx.Results.close()
	showHome()
end

function Home.matchOver()
	ctx.Settings.close()
	gauges(false)
	ctx.CameraRig.mode("watch")
end

-- The next match has begun and the results have closed
function Home.nextMatch()
	if flying then
		showFlight()
	end
end

function Home.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Home", 10)
	screen.fit(build, function()
		Home.refocus()
		draw()
	end)
	UserInputService.InputBegan:Connect(function()
		filming = false
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if swipe and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			local dx = input.Position.X - swipe.X
			swipe = nil
			if open and UiKit.top() == "Home" and math.abs(dx) > 40 then
				turnPage(if dx < 0 then 1 else -1)
			end
		end
	end)
	buildSquad()
	UiKit.onProfile(function()
		draw()
		drawSquad()
	end)
end

-- News about a journey between our servers
local function onGame(kind: any, data: any)
	if type(data) ~= "table" then
		return
	elseif kind == "Notice" then
		if type(data.text) == "string" then
			notice = { text = data.text, at = clock }
		end
	elseif kind == "Travel" then
		if data.away == true then
			seatBy = clock + AWAY
		elseif flying and not seated then
			Home.leave()
		end
		if type(data.text) == "string" then
			UiKit.toast(data.text)
		end
	elseif kind == "Arrived" and not flying then
		-- they pressed PLAY on another server and are seated here already: no menu
		flying, seated, seatLost, seatBy = true, false, nil, clock + 12
		showFlight()
		local folder = UiKit.state and UiKit.state:FindFirstChild("Op")
		local id = folder and folder:GetAttribute("Id")
		if data.mode == "Op" and type(id) == "string" then
			ctx.Briefing.launch(id, (folder :: Instance):GetAttribute("Level") or 1)
		end
	end
end

-- The very first time: the opening film, then straight into the first mission
local function beginStory()
	front, level = Ops.FirstFlight.op, Ops.FirstFlight.level
	if ctx.Cutscene then
		ctx.Cutscene.opening(Home.play) -- in this house: the map changes when it is over
	else
		Home.play()
	end
end

function Home.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(onGame)
	pcall(function()
		(Players.LocalPlayer:WaitForChild("PlayerGui") :: any).ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
	showHome()
	drawPlane()
	Avatars.onReady(function(id: number)
		if open and id == Players.LocalPlayer.UserId then
			drawPlane()
		end
	end)
	task.spawn(function()
		local me = Players.LocalPlayer.UserId
		-- the loading page stays until we know whether this is somebody's first flight, and what they will see is all there
		Fetch.hold(function()
			local view = UiKit.profile
			return flying or (view ~= nil and view.status ~= "loading")
		end, 0.1, 0.25)
		local late = UiKit.profile == nil or (UiKit.profile :: any).status == "loading"
		if Home.firstFlight() and not flying then
			if ctx.Cutscene then -- the opening, or if they saw that before, the film of the first mission: made of the same
				Fetch.warm(MeshOrder.Opening)
				Fetch.hold(
					function()
						return MeshKit.ready(MeshOrder.Opening) and not Avatars.pending(me)
					end,
					0.25,
					0.6,
					function()
						return MeshKit.share(MeshOrder.Opening)
					end,
					Ui.Loading.film
				)
			end
			beginStory()
			-- without the opening the server is asked first; then the film takes the page away itself, when its place has light
			Fetch.hold(function()
				return not asking and (not flying or ctx.Briefing.isOpen())
			end, 0.6, 0.6)
		end
		if Fetch.left() > 0 and not flying then -- the menu
			Fetch.hold(
				function()
					local here = #standing > 0 and HangarSet.settled() and not Avatars.pending(me)
					for _, id in standing do
						here = here and fetched[id] == true
					end
					return here or flying
				end,
				0.25,
				0.6,
				function()
					return MeshKit.share({ "soft", "workshop", "stand" })
				end
			)
			local set = HangarSet.model()
			if set and not flying then
				Fetch.cover(set, Fetch.left())
			end
			Fetch.light(HangarSet.stood, function()
				return flying
			end)
		end
		Fetch.done()
		-- the news who this is came after the page: still the film first, if they have begun nothing yet and look at the bare menu
		while late and not flying do
			if Home.firstFlight() then
				if open and not asking and UiKit.top() == "Home" and not (ctx.Cutscene and ctx.Cutscene.playing()) then
					beginStory()
					late = false
				end
			elseif UiKit.profile and (UiKit.profile :: any).status ~= "loading" then
				late = false
			end
			task.wait(0.1)
		end
	end)
	local joinAt = 0
	RunService.RenderStepped:Connect(function(dt)
		clock += dt
		gauges(flightOn)
		UiKit.flight(ctx.Hud.isVisible() and UiKit.top() == nil)
		if HangarSet.jet() then
			ctx.Audio.loop("hangar", "JetIdle")
		end
		local top = UiKit.top()
		local seen = open and top == "Home" and not filming
		if screen.gui.Enabled ~= seen then
			screen.show(seen)
		end
		if seen then
			-- the plate hangs above the plane it means, clear of it and of the posters; a line leads down
			local x, y = HangarSet.within(screen, HangarSet.spot("next"))
			local size = tag.box.Size
			local most = screen.width - (if small then 22 + 350 else 46 + 404) - 14 - size.X.Offset / 2
			local at, high = math.min(x, most), if small then 6 else 26
			tag.box.Position = off(at, high)
			-- never away from its plate, where the screen is too narrow for the plane to show beside the posters
			tag.lead.Position = UDim2.new(0.5, math.clamp(x - at, -size.X.Offset / 2 + 14, size.X.Offset / 2 - 14), 1, 0)
			tag.lead.Size = off(1, math.max(y - high - size.Y.Offset, 10))
			-- a phone held upright has no room for both: the name of the game gives way
			local nameAt, nameSize = brand.Position, brand.Size
			brand.Visible = nameAt.X.Offset + nameSize.X.Offset + 8 < at - size.X.Offset / 2
				or nameAt.Y.Offset > math.max(high + size.Y.Offset, y) + 8
			HangarSet.room(
				screen,
				screen.width - (if small then 22 + 350 else 46 + 404),
				if brand.Visible
					then { right = nameAt.X.Offset + nameSize.X.Offset, top = nameAt.Y.Offset, free = at - size.X.Offset / 2 }
					else nil
			)
			if clock - joinAt > 0.5 then
				joinAt = clock
				drawJoin()
			end
		end
		if not flying then
			return
		end
		-- the server can take the seat away (idle too long, server full): go home and say why
		if UiKit.mySlot() then
			seated, seatLost = true, nil
		elseif seated then
			seatLost = seatLost or clock
			if clock - (seatLost :: number) > 1 then
				Home.leave()
				-- in the server's words, and long enough to read after looking away
				UiKit.toast(if notice and clock - notice.at < 4 then notice.text else Ui.SeatKept, 6)
			end
		elseif clock > seatBy then
			Home.leave()
			UiKit.toast("No free seat right now. Try again in a moment")
		end
	end)
end

return Home
