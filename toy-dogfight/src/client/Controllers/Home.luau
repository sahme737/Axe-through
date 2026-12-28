--!strict
-- The home screen, and the one place that knows whether you are at home, flying or looking at results.
--   Home.play()            one press: straight into the match
--   Home.leave()           back home; a bot takes the seat
--   Home.flying()          true from play() until leave() (results included)
--   Home.blocking()        a menu is open: Input should not steer or shoot
--   Home.benched()         a page is open while the next match warms up: the seat is kept until it scores
--   Home.isOpen() / Home.refocus() / Home.matchOver() / Home.nextMatch()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local Missions = require(Shared.Config.Missions)
local MeshKit = require(Shared.MeshKit)
local Net = require(Shared.Net)
local PlaneModel = require(Shared.PlaneModel)
local Shop = require(Shared.Config.Shop)
local Ui = require(Shared.Config.Ui)
local Avatars = require(script.Parent.Parent.Avatars)
local UiKit = require(script.Parent.Parent.UiKit)
local PickCard = require(script.Parent.Parent.PickCard)

local C = Ui.Color
local V2, V3 = Vector2.new, Vector3.new
local Home = {}

local ctx: any
local screen: UiKit.Screen
local open = false
local flying = false
local flyingSince = 0
local seated = false
local seatLost: number? = nil
local benched = false
local busySent, busyAt = false, 0 -- what the server last heard about you being at the workbench
local benchShown = false -- the once-only trip to the workbench after the first match
local clock = 0
local fly: UiKit.Button
local stage: UiKit.View
local plane: Model? = nil
local shownPlane = ""
local planeName: any
local planeRole: any
local level: { label: any, bar: UiKit.Bar }
local nextUp: { view: UiKit.View, title: any, line: any, bar: UiKit.Bar, shown: string }
local badge: { box: any, label: any }
local goalLine: any
type Offer = { box: any, view: UiKit.View, top: any, title: any, line: any, button: UiKit.Button, shown: string, act: string }
local offer: Offer
local asking = false
local squadLine: any
local saving: any
local squad: { screen: UiKit.Screen, open: boolean, code: any, list: any, make: UiKit.Button, leave: UiKit.Button, typed: any }

-- Small models for the four doors ------------------------------------------------------------------------------

local function cup(): Model
	local list = MeshKit.list("cup")
	local up = Vector3.yAxis
	MeshKit.drum(list, "Wood", V3(0, 0.25, 0), up, 2.1, 0.5)
	MeshKit.drum(list, "Brass", V3(0, 0.6, 0), up, 1.5, 0.2)
	MeshKit.rod(list, "Brass", V3(0, 0.6, 0), V3(0, 1.5, 0), 0.42)
	MeshKit.ball(list, "Brass", V3(2.3, 2.3, 2.3), CFrame.new(0, 2.4, 0))
	MeshKit.drum(list, "Brass", V3(0, 2.75, 0), up, 2.32, 0.9)
	MeshKit.drum(list, "Brass", V3(0, 3.25, 0), up, 2.6, 0.2)
	MeshKit.drum(list, "Dark", V3(0, 3.36, 0), up, 2.1, 0.06)
	for _, s in { -1, 1 } do
		MeshKit.rod(list, "Brass", V3(s * 1.1, 3, 0), V3(s * 1.75, 2.9, 0), 0.22)
		MeshKit.rod(list, "Brass", V3(s * 1.75, 2.9, 0), V3(s * 1.7, 2.2, 0), 0.22)
		MeshKit.rod(list, "Brass", V3(s * 1.7, 2.2, 0), V3(s * 0.9, 1.75, 0), 0.22)
	end
	return MeshKit.build("Cup", list.specs, { Wood = MeshKit.finish(Color3.fromRGB(84, 46, 30), 0.1) })
end

local function pot(): Model
	local list = MeshKit.list("pot")
	local up = Vector3.yAxis
	for i, spec in { { -1.25, 0.2, "Red" }, { 1.2, 0, "Blue" }, { 0, -1.5, "Yellow" } } do
		local x, z, slot = spec[1] :: number, spec[2] :: number, spec[3] :: string
		MeshKit.drum(list, "Steel", V3(x, 0.9, z), up, 2.1, 1.8)
		MeshKit.drum(list, slot, V3(x, 0.9, z), up, 2.14, 1.0)
		MeshKit.drum(list, "Steel", V3(x, 1.84, z), up, 2.24, 0.14)
		MeshKit.drum(list, slot, V3(x, 1.9, z), up, 1.86, 0.1)
		if i == 3 then
			MeshKit.rod(list, "Wood", V3(x - 0.1, 1.6, z), V3(x + 0.9, 4.2, z + 0.5), 0.3)
			MeshKit.rod(list, "Steel", V3(x - 0.02, 1.8, z), V3(x + 0.26, 2.5, z + 0.12), 0.42)
		end
	end
	return MeshKit.build("Pots", list.specs, {
		Red = MeshKit.finish(Ui.Team[1].main, 0.14),
		Blue = MeshKit.finish(Ui.Team[2].main, 0.14),
		Yellow = MeshKit.finish(C.brassUp, 0.14),
	})
end

local function pair(): { Model }
	local out = {}
	for i, team in { 1, 1 } do
		local m = PlaneModel.build(if i == 1 then "sprout" else "dart", { paint = "", decal = "", trail = "", burst = "", propeller = "", team = team }, { detail = false })
		local at = if i == 1 then CFrame.new(-4.2, 0, 2.5) else CFrame.new(4.4, 1.6, -3)
		UiKit.place(m, at)
		table.insert(out, m)
	end
	return out
end

-- Squad ------------------------------------------------------------------------------------------------------------

local function drawSquad()
	local view = UiKit.profile
	if not view then
		return
	end
	local mine = view.squad
	squadLine.Text = if mine then `{#mine.members} flying` else "With friends"
	if not squad.open then
		return
	end
	squad.code.Text = if mine then mine.code else "-----"
	squad.make.gui.Visible = mine == nil
	squad.leave.gui.Visible = mine ~= nil
	local lines: { string } = {}
	if mine then
		for _, member in mine.members do
			table.insert(lines, tostring(member))
		end
	elseif type(view.friends) == "table" and #view.friends > 0 then
		table.insert(lines, "Friends in this house: " .. table.concat(view.friends :: any, ", "))
	else
		table.insert(lines, "Start a squad and read the code out, or type a friend's.")
	end
	squad.list.Text = table.concat(lines, if mine then "\n" else " ")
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
	UiKit.backdrop(s.root, 0.3)
	local card = UiKit.card({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(660, 372) }, s.root, 14, 1.4)
	local body = card.body
	UiKit.stripes({ Position = UDim2.fromOffset(22, 20), Size = UDim2.fromOffset(16, 42) }, body, true)
	UiKit.text("SQUAD", { Position = UDim2.fromOffset(50, 14), Size = UDim2.fromOffset(200, 38) }, body, "display", 34, C.paperInk)
	UiKit.text(`Up to {Shop.Squad.size}, always on the same team`, { Position = UDim2.fromOffset(50, 48), Size = UDim2.fromOffset(360, 20) }, body, "body", 15, C.paperMute)
	UiKit.button({
		text = "CLOSE",
		kind = "navy",
		size = 19,
		sound = "UiClose",
		onClick = closeSquad,
		props = { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -16, 0, 14), Size = UDim2.fromOffset(104, Ui.Touch) },
	}, body)
	UiKit.rule({ Position = UDim2.fromOffset(22, 88), Size = UDim2.new(1, -44, 0, 2) }, body, C.paperInk, 0.1)
	UiKit.text("Your code", { Position = UDim2.fromOffset(22, 98), Size = UDim2.fromOffset(200, 24) }, body, "body", 16, C.paperMute)
	local ticket = UiKit.new("Frame", { Position = UDim2.fromOffset(22, 126), Size = UDim2.fromOffset(290, 78), BackgroundColor3 = Color3.new(1, 1, 1) }, body)
	UiKit.corner(ticket, 10)
	UiKit.gradient(ticket, C.navyUp, C.navy)
	local code = UiKit.text("", { Size = UDim2.new(1, 0, 1, -3) }, ticket, "display", 52, C.brassUp, "Center")
	local list = UiKit.text("", { Position = UDim2.fromOffset(22, 212), Size = UDim2.fromOffset(290, 84), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, body, "body", 16, C.paperInk)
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
	local make = UiKit.button({
		text = "START A SQUAD",
		kind = "brass",
		size = 22,
		onClick = function()
			ask("SquadCreate")
		end,
		props = { Position = UDim2.fromOffset(22, 296), Size = UDim2.fromOffset(290, Ui.Touch) },
	}, body)
	local leave = UiKit.button({
		text = "LEAVE SQUAD",
		kind = "card",
		size = 22,
		onClick = function()
			ask("SquadLeave")
		end,
		props = { Position = UDim2.fromOffset(22, 296), Size = UDim2.fromOffset(290, Ui.Touch), Visible = false },
	}, body)
	UiKit.text("Join with a code", { Position = UDim2.fromOffset(346, 98), Size = UDim2.fromOffset(280, 24) }, body, "body", 16, C.paperMute)
	local field = UiKit.new("Frame", { Position = UDim2.fromOffset(346, 126), Size = UDim2.fromOffset(180, Ui.Touch), BackgroundColor3 = Color3.fromRGB(255, 253, 246) }, body)
	UiKit.corner(field, 9)
	UiKit.stroke(field, C.paperMute, 1.5, 0.4)
	local typed = UiKit.new("TextBox", {
		Size = UDim2.fromScale(1, 1),
		Text = "",
		PlaceholderText = "CODE",
		PlaceholderColor3 = C.paperMute,
		ClearTextOnFocus = false,
		FontFace = UiKit.font("head"),
		TextSize = 28,
		TextColor3 = C.paperInk,
	}, field)
	UiKit.button({
		text = "JOIN",
		kind = "brass",
		size = 22,
		onClick = function()
			local answer = ask("SquadJoin", { code = string.upper((string.gsub(typed.Text, "%s", ""))) })
			if answer and answer.ok then
				typed.Text = ""
			end
		end,
		props = { Position = UDim2.fromOffset(536, 126), Size = UDim2.fromOffset(102, Ui.Touch) },
	}, body)
	UiKit.text("Codes work only in the same house. An invite brings a friend here, straight into your squad. Together you both earn 10% more parts.", { Position = UDim2.fromOffset(346, 212), Size = UDim2.fromOffset(292, 80), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, body, "body", 16, C.paperInk)
	UiKit.button({
		text = "INVITE FRIENDS",
		kind = "navy",
		size = 22,
		onClick = function()
			UiKit.invite()
		end,
		props = { Position = UDim2.fromOffset(346, 296), Size = UDim2.fromOffset(292, Ui.Touch) },
	}, body)
	s.show(false)
	squad = { screen = s, open = false, code = code, list = list, make = make, leave = leave, typed = typed }
end

-- Home --------------------------------------------------------------------------------------------------------------

local function drawPlane()
	local id, look = UiKit.myLook(if flying then nil else 1)
	local key = `{id}{look.mastery}{look.paint}{look.decal}{look.propeller}{look.team}{Avatars.ready(Players.LocalPlayer.UserId)}`
	if key ~= shownPlane then
		shownPlane = key
		local model = Avatars.build(id, look, Players.LocalPlayer.UserId)
		plane = model
		stage.set({ model, UiKit.stand(-1.4) } :: any)
		planeName.Text = string.upper(Kits.Planes[id].name)
		planeRole.Text = Kits.Planes[id].good
	end
end

-- One card under your level, for the best reason to press FLY today: a choice to make, a free plane, or tomorrow's
local function drawOffer(view: any, played: boolean)
	local id = view.loaner
	local tomorrow = view.tomorrow
	local picks = PickCard.waiting()
	local top, title, line, button, show, act = "", "", "", "", "", ""
	if not played or view.status ~= "ready" then
		offer.box.Visible = false -- nothing nags a first-timer
		return
	elseif picks > 0 then
		top, title, button, show, act = "LEVEL CHOICE", "A LOOK, FREE", "PICK", (view.pickOffer or {})[1] or "", "pick"
		line = if picks > 1 then `{picks} choices waiting` else "Pick one of two"
	elseif id and view.loanerLeft > 0 then
		local name = Kits.Planes[id].name
		local on = UiKit.flyingPlane() == id
		top, title, show = "TODAY", `FLY {string.upper(name)} FREE`, id
		line = if on then "On your stand now" elseif view.loanerLeft == 1 then "1 match left" else `{view.loanerLeft} matches left`
		button, act = if on then "" else "TRY", "try"
	elseif id and view.owned[id] and UiKit.nextKit() == nil then
		top, title, line, show = "TODAY", `{string.upper(Kits.Planes[id].name)} DAY`, "Double mastery today", id
	elseif tomorrow and Kits.Planes[tomorrow] and not view.owned[tomorrow] then
		top, title, line, show = "TOMORROW", `FLY {string.upper(Kits.Planes[tomorrow].name)} FREE`, "Three matches on us", tomorrow
	end
	offer.box.Visible = title ~= ""
	offer.top.Text, offer.title.Text, offer.line.Text = top, title, line
	offer.button.gui.Visible = button ~= ""
	offer.button.set(button)
	local room = if button == "" then -128 else -206
	offer.title.Size, offer.line.Size = UDim2.new(1, room, 0, 32), UDim2.new(1, room, 0, 22)
	offer.act = act
	if offer.shown ~= show then
		offer.shown = show
		local kit = Kits.Planes[show]
		if kit then
			local _, look = UiKit.myLook(1)
			look.mastery = 0
			offer.view.set(PlaneModel.build(show, look, { detail = false }))
			offer.view.aim(215, 22)
		else
			for _, item in Kits.Cosmetics do
				if item.id == show then
					ctx.ShopUi.dress(offer.view, item)
				end
			end
		end
	end
end

local function takeOffer()
	if offer.act == "pick" then
		PickCard.open()
	elseif offer.act == "try" and not asking then
		asking = true
		ctx.Workbench.fly(offer.shown)
		asking = false
	end
end

local function draw()
	local view = UiKit.profile
	if not open or not view then
		return
	end
	drawPlane()
	level.label.Text = if view.stars > 0 then `PILOT LEVEL {view.level}, ACE {view.stars}` else `PILOT LEVEL {view.level}`
	level.bar.set(UiKit.levelShare(view))
	saving.Visible = view.status == "temporary"

	local id, have = UiKit.nextKit()
	if id then
		local piece = PlaneModel.pieces(id)[have + 1]
		local price = UiKit.piecePrice(id, have + 1)
		nextUp.title.Text = `{Kits.Planes[id].name}: {piece.label}`
		nextUp.line.Text = if view.parts >= price then "Ready to snap on" else `{UiKit.comma(view.parts)} of {UiKit.comma(price)} parts`
		nextUp.bar.set(view.parts / math.max(price, 1))
		local key = id .. have
		if nextUp.shown ~= key then
			nextUp.shown = key
			local _, look = UiKit.myLook(1)
			nextUp.view.set(PlaneModel.split(id, look)[piece.name])
		end
	else
		nextUp.title.Text = "All six kits built"
		nextUp.line.Text = "Now make them yours"
		nextUp.bar.set(1)
	end

	-- nothing nags a first-timer: goals and gifts start after the first match
	local played = (view.stats.match or 0) >= 1
	local waiting = if played then ctx.Goals.waiting() else 0
	drawOffer(view, played)
	badge.box.Visible = waiting > 0
	badge.label.Text = tostring(waiting)
	goalLine.Text = if played and view.dailyReady then "Gift ready" elseif waiting > 0 then "Claim parts" else "Earn parts"
	drawSquad()
end

local function door(text: string, x: number, y: number, model: any, view: any, onClick: () -> ()): (any, any)
	local button = UiKit.button({
		text = "",
		kind = "navy",
		radius = 12,
		onClick = onClick,
		props = { Name = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(140, 116) },
	}, nil)
	view.aspect = 124 / 66
	UiKit.view({ Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 64), ZIndex = 3 }, model, view, button.face)
	UiKit.text(text, { Position = UDim2.fromOffset(0, 67), Size = UDim2.new(1, 0, 0, 24), ZIndex = 3 }, button.face, "head", 19, C.light, "Center")
	local line = UiKit.text("", { Position = UDim2.fromOffset(0, 89), Size = UDim2.new(1, 0, 0, 18), ZIndex = 3 }, button.face, "body", 14, C.mute, "Center")
	return button.gui, line
end

local function build()
	screen = UiKit.screen("Home", 10)
	local root = screen.root
	-- the live house shows through; only the edges darken, so words stay readable
	local left = UiKit.new("Frame", { Name = "Shade", Position = UDim2.fromOffset(-160, -160), Size = UDim2.new(0.55, 160, 1, 320), BackgroundColor3 = C.ink }, root)
	UiKit.fade(left, 0.12, 1, 0)
	local rightShade = UiKit.new("Frame", { Name = "Shade", AnchorPoint = V2(1, 0), Position = UDim2.new(1, 160, 0, -160), Size = UDim2.new(0.42, 160, 1, 320), BackgroundColor3 = C.ink }, root)
	UiKit.fade(rightShade, 1, 0.25, 0)

	UiKit.stripes({ Position = UDim2.fromOffset(28, 72), Size = UDim2.fromOffset(22, 94) }, root, true)
	local a = UiKit.text(Ui.Title[1], { Position = UDim2.fromOffset(64, 62), Size = UDim2.fromOffset(300, 48) }, root, "display", 42, C.cream)
	local b = UiKit.text(Ui.Title[2], { Position = UDim2.fromOffset(64, 103), Size = UDim2.fromOffset(330, 70) }, root, "display", 62, C.brassUp)
	for _, label in { a, b } do
		UiKit.outline(label, 2, C.ink, 0.5)
	end

	-- pilot level
	level = {
		label = UiKit.text("", { Position = UDim2.fromOffset(30, 184), Size = UDim2.fromOffset(280, 24) }, root, "head", 18, C.light),
		bar = UiKit.bar({ Position = UDim2.fromOffset(30, 212), Size = UDim2.fromOffset(250, 11) }, root, Color3.fromRGB(140, 190, 255), Ui.Team[2].main),
	}
	saving = UiKit.text("Your save is taking a while. Fly on, we keep trying.", { Position = UDim2.fromOffset(30, 230), Size = UDim2.fromOffset(280, 42), TextWrapped = true, Visible = false }, root, "body", 14, C.warn)

	local ticket = UiKit.plate({ Name = "Offer", Position = UDim2.fromOffset(28, 240), Size = UDim2.fromOffset(330, 100), Visible = false }, root, 12, 0.04, 0.8)
	ticket.body:FindFirstChildOfClass("UIStroke").Color = C.brass
	UiKit.new("Frame", { Size = UDim2.new(0, 6, 1, -24), Position = UDim2.fromOffset(0, 12), BackgroundColor3 = C.brass }, ticket.body)
	offer = {
		box = ticket.holder,
		view = UiKit.view({ Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(96, 84) }, nil, { yaw = 215, tilt = 22, margin = 1 }, ticket.body),
		top = UiKit.text("", { Position = UDim2.fromOffset(116, 12), Size = UDim2.fromOffset(120, 18) }, ticket.body, "strong", 14, C.brassUp),
		title = UiKit.text("", { Position = UDim2.fromOffset(116, 30), Size = UDim2.new(1, -206, 0, 32) }, ticket.body, "display", 24, C.light),
		line = UiKit.text("", { Position = UDim2.fromOffset(116, 63), Size = UDim2.new(1, -206, 0, 22) }, ticket.body, "body", 14, C.mute),
		button = UiKit.button({
			text = "",
			kind = "brass",
			size = 23,
			onClick = takeOffer,
			props = { Name = "Offer", AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(78, 66) },
		}, ticket.body),
		shown = "",
		act = "",
	}

	-- what the next parts buy: an open kit box
	local card = UiKit.card({ AnchorPoint = V2(0, 1), Position = UDim2.new(0, 28, 1, -24), Size = UDim2.fromOffset(330, 118) }, root, 12, 1)
	local hit = UiKit.new("TextButton", { Name = "NextPiece", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, card.holder)
	UiKit.ring(hit, 12)
	hit.Activated:Connect(function()
		UiKit.sound("UiTap")
		ctx.Workbench.open()
	end)
	local tray = UiKit.new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(110, 98), BackgroundColor3 = Color3.new(1, 1, 1) }, card.body)
	UiKit.corner(tray, 8)
	UiKit.gradient(tray, Color3.fromRGB(44, 74, 116), C.navy)
	nextUp = {
		view = UiKit.view({ Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(98, 86) }, nil, { yaw = 215, tilt = 26, margin = 1.08 }, tray),
		title = UiKit.text("", { Position = UDim2.fromOffset(132, 30), Size = UDim2.new(1, -142, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd }, card.body, "head", 21, C.paperInk),
		line = UiKit.text("", { Position = UDim2.fromOffset(132, 57), Size = UDim2.new(1, -142, 0, 22) }, card.body, "body", 15, C.paperInk),
		bar = UiKit.bar({ Position = UDim2.fromOffset(132, 86), Size = UDim2.new(1, -150, 0, 13) }, card.body, C.brassUp, C.brass, true),
		shown = "",
	}
	UiKit.text("NEXT PIECE", { Position = UDim2.fromOffset(132, 10), Size = UDim2.new(1, -142, 0, 20) }, card.body, "strong", 14, C.paperMute)

	-- your plane on its stand
	stage = UiKit.view({ Name = "Plane", AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0.5, 10, 0.47, 0), Size = UDim2.new(0.42, 0, 0.62, 0), ZIndex = 2 }, nil, { spin = true, tilt = 13, margin = 1, aspect = 1.2, fov = 22 }, root)
	planeName = UiKit.text("", { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 10, 1, -58), Size = UDim2.fromOffset(260, 40), ZIndex = 3 }, root, "display", 32, C.light, "Center")
	planeRole = UiKit.text("", { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 10, 1, -36), Size = UDim2.fromOffset(280, 22), ZIndex = 3 }, root, "body", 15, C.light, "Center")
	UiKit.outline(planeName, 2)
	UiKit.outline(planeRole, 1.5)

	-- top right
	UiKit.partsPill({ AnchorPoint = V2(1, 0), Position = UDim2.new(1, -150, 0, 17) }, root)
	UiKit.button({
		text = "SETTINGS",
		kind = "navy",
		size = 19,
		onClick = function()
			ctx.Settings.open()
		end,
		props = { Name = "Settings", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -24, 0, 10), Size = UDim2.fromOffset(116, Ui.Touch) },
	}, root)

	-- four doors and the big button
	local side = UiKit.group({ AnchorPoint = V2(1, 1), Position = UDim2.new(1, -24, 1, -24), Size = UDim2.fromOffset(290, 364) }, root)
	local bench, benchLine = door("WORKBENCH", 0, 0, PlaneModel.sprue("dart", 0, { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 1 }), { yaw = 196, tilt = 8, margin = 1 }, function()
		ctx.Workbench.open()
	end)
	benchLine.Text = "Build planes"
	bench.Parent = side
	local looks, looksLine = door("PAINT SHOP", 150, 0, pot(), { yaw = 20, tilt = 26, margin = 1.02 }, function()
		ctx.ShopUi.open()
	end)
	looksLine.Text = "New looks"
	looks.Parent = side
	local goals, line = door("GOALS", 0, 126, cup(), { yaw = 16, tilt = 12, margin = 1 }, function()
		ctx.Goals.open()
	end)
	goalLine = line
	goals.Parent = side
	local dot = UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Ui.Team[1].main, ZIndex = 6, Visible = false }, goals)
	UiKit.corner(dot)
	UiKit.stroke(dot, C.cream, 2.5)
	badge = { box = dot, label = UiKit.text("1", { Size = UDim2.fromScale(1, 0.96) }, dot, "head", 19, C.light, "Center") }
	local mates, matesLine = door("SQUAD", 150, 126, pair(), { yaw = 200, tilt = 24, margin = 1 }, openSquad)
	squadLine = matesLine
	mates.Parent = side

	fly = UiKit.button({
		text = "FLY",
		kind = "brass",
		size = 60,
		font = "display",
		radius = 16,
		lip = 7,
		sound = "UiPlay",
		onClick = function()
			Home.play()
		end,
		props = { Name = "Fly", Position = UDim2.fromOffset(0, 256), Size = UDim2.fromOffset(290, 108) },
	}, side)
	-- the whole game in three words, on the button that starts it
	fly.label.Position = UDim2.fromOffset(0, -11)
	UiKit.text(Missions.Goal, { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 0, 1, -9), Size = UDim2.new(1, 0, 0, 24), ZIndex = 4 }, fly.face, "strong", 18, C.paperInk, "Center")
	-- a gloss across the top of the switch
	local gloss = UiKit.new("Frame", { Position = UDim2.fromOffset(8, 5), Size = UDim2.new(1, -16, 0.36, 0), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2 }, fly.face)
	UiKit.corner(gloss, 11)
	UiKit.fade(gloss, 0.55, 0.95, 90)

	screen.onLayout(function(s)
		stage.shape((s.width * 0.42) / (s.height * 0.62))
	end)
end

function Home.isOpen(): boolean
	return open
end

function Home.flying(): boolean
	return flying
end

function Home.benched(): boolean
	return benched
end

function Home.blocking(): boolean
	return open or UiKit.top() ~= nil
end

function Home.refocus()
	if open and UiKit.top() == "Home" then
		draw()
		UiKit.focus(fly.gui)
	elseif ctx.Results.isOpen() and UiKit.top() == "Results" then
		UiKit.focus(nil)
	end
end

local function showHome()
	local covered = UiKit.top() ~= nil and UiKit.top() ~= "Home"
	open = true
	screen.show(true)
	ctx.Hud.visible(false)
	ctx.Feed.visible(false)
	ctx.CameraRig.mode("menu")
	draw()
	UiKit.open("Home", function() end, fly.gui, covered)
	local fade = screen.root.Shade
	fade.BackgroundTransparency = 1
	UiKit.tween(fade, 0.4, { BackgroundTransparency = 0 })
end

local function showFlight()
	open, benched = false, false
	screen.show(false)
	UiKit.closed("Home")
	UiKit.focus(nil)
	ctx.CameraRig.mode("fly")
	ctx.Hud.visible(true)
	ctx.Feed.visible(true)
end

function Home.play()
	if flying then
		return
	end
	flying, seated, seatLost = true, false, nil
	flyingSince = clock
	Net.event("Play"):FireServer()
	showFlight()
end

function Home.leave()
	benched = false
	if flying then
		flying, busySent = false, false
		Net.event("Leave"):FireServer()
	end
	ctx.Results.close()
	showHome()
end

function Home.matchOver()
	ctx.Settings.close()
	ctx.Hud.visible(false)
	ctx.Feed.visible(false)
	ctx.CameraRig.mode("watch")
end

-- The next match has begun and the results have closed
function Home.nextMatch()
	if not flying then
		return
	end
	local view = UiKit.profile
	local first = view ~= nil and (view.stats.match or 0) == 1 and not benchShown
	local busy = ctx.Workbench.isOpen() or ctx.ShopUi.isOpen() or PickCard.isOpen()
	if not first and not busy then
		showFlight()
		return
	end
	-- still building: the seat is kept while the match warms up, and closing the page flies
	benched = true
	showHome()
	if first and not busy then
		-- once, after the very first match: two kits to choose from, one piece already paid for
		benchShown = true
		ctx.Workbench.open("dart", true)
	else
		ctx.Workbench.after()
		UiKit.focus(nil)
	end
end

function Home.init(context: any)
	ctx = context
	UiKit.start(context)
	build()
	buildSquad()
	UiKit.onProfile(draw)
end

function Home.start(_context: any)
	pcall(function()
		(Players.LocalPlayer:WaitForChild("PlayerGui") :: any).ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	end)
	showHome()
	drawPlane()
	Avatars.onReady(function(id: number)
		if id == Players.LocalPlayer.UserId then
			drawPlane()
		end
	end)
	Players.LocalPlayer:WaitForChild("PlayerGui"):SetAttribute("UiReady", true)
	RunService.RenderStepped:Connect(function(dt)
		clock += dt
		UiKit.flight(ctx.Hud.isVisible() and UiKit.top() == nil)
		-- a full page covers it: no need to draw the plane behind
		local top = UiKit.top()
		local seen = open and (top == "Home" or top == "Squad")
		if screen.gui.Enabled ~= seen then
			screen.show(seen)
		end
		if seen then
			stage.aim(212 + clock * Ui.Time.turn, 13)
			if plane then
				PlaneModel.spin(plane, clock * 9)
			end
		end
		if not flying then
			return
		end
		-- the seat waits while you build, and the warmup with it
		local building = benched or (ctx.Results.isOpen() and (ctx.Workbench.isOpen() or ctx.ShopUi.isOpen() or PickCard.isOpen()))
		if building ~= busySent and UiKit.mySlot() and clock - busyAt > 0.6 then
			busySent, busyAt = building, clock
			Net.event("Busy"):FireServer(building)
		end
		if benched then
			if UiKit.get("Phase") ~= "Warmup" then
				Home.leave()
				UiKit.toast("A bot has your seat for now. FLY gets you back in")
				return
			elseif top == "Home" then
				showFlight()
			end
		end
		-- the server can take the seat away (idle too long, server full): go home and say why
		if UiKit.mySlot() then
			seated, seatLost = true, nil
		elseif seated then
			seatLost = seatLost or clock
			if clock - (seatLost :: number) > 1 then
				Home.leave()
				UiKit.toast("You were away, so a bot took your seat")
			end
		elseif clock - flyingSince > 8 then
			Home.leave()
			UiKit.toast("No free seat right now. Try again in a moment")
		end
	end)
end

return Home
