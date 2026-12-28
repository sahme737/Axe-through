--!strict
-- After the match: who won, the best pilot, what you earned, and the next kit piece now within reach.
-- The next match starts by itself; this page closes when it does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local Net = require(Shared.Net)
local PlaneModel = require(Shared.PlaneModel)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local Results = {}

local ctx: any
local screen: UiKit.Screen
local opened = false
local ready = false
local serial = 0
local clock = 0
local built: { Instance } = {} -- made fresh for every match
local cancels: { () -> () } = {}
local star: { view: UiKit.View, name: any, line: any, mark: any, plane: Model? }
local banner: { body: any, paint: any, edge: any, title: any, sub: any, red: any, blue: any }
local tabs: { [string]: UiKit.Button } = {}
local haul: any
local table_: any
local next_: { box: any, view: UiKit.View, title: any, line: any, bar: UiKit.Bar, button: UiKit.Button }
local again: UiKit.Button
local shownKit = ""

local function sweep()
	for _, cancel in cancels do
		cancel()
	end
	table.clear(cancels)
	for _, inst in built do
		inst:Destroy()
	end
	table.clear(built)
end

local function made(inst: any): any
	table.insert(built, inst)
	return inst
end

local function show(tab: string)
	haul.Visible = tab == "haul"
	table_.Visible = tab == "all"
	tabs.haul.set(nil, if tab == "haul" then "brass" else "navy")
	tabs.all.set(nil, if tab == "all" then "brass" else "navy")
end

local function countUp(label: any, to: number, delay: number, prefix: string)
	label.Text = prefix .. "0"
	local mine = serial
	task.delay(delay, function()
		if mine ~= serial or not opened then
			return
		end
		local last = 0
		table.insert(cancels, UiKit.count(0, to, if to > 20 then Ui.Time.count else Ui.Time.count / 2, function(n)
			local whole = math.floor(n + 0.5)
			label.Text = prefix .. UiKit.comma(whole)
			if whole ~= last and whole % 4 == 0 then
				UiKit.sound("UiCount")
			end
			last = whole
		end))
	end)
end

-- Your haul ----------------------------------------------------------------------------------------------------

local function drawHaul(row: any?, rewards: any?)
	local page = made(UiKit.group({ Size = UDim2.fromScale(1, 1) }, haul))
	-- four numbers, your best one first and biggest
	local stats: { any } = {
		{ label = "shot down", value = row and row.kills or 0, weight = 100 },
		{ label = "rooms turned", value = row and row.captures or 0, weight = 120 },
		{ label = "assists", value = row and row.assists or 0, weight = 50 },
	}
	table.sort(stats, function(a: any, b: any)
		return a.value * a.weight > b.value * b.weight
	end)
	table.insert(stats, { label = "points", value = row and row.score or 0, weight = 0 })
	for i, stat in stats do
		local best = i == 1 and stat.value > 0
		local plate = UiKit.plate({ Position = UDim2.new((i - 1) / 4, 0, 0, 0), Size = UDim2.new(0.25, -8, 0, 74) }, page, 9, 0.05, 0)
		if best then
			plate.body:FindFirstChildOfClass("UIStroke").Color = C.brassUp
			plate.body:FindFirstChildOfClass("UIStroke").Transparency = 0
		end
		UiKit.text(UiKit.comma(stat.value), { Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 42) }, plate.body, "number", 36, if best then C.brassUp else C.light, "Center")
		UiKit.text(stat.label, { Position = UDim2.fromOffset(0, 45), Size = UDim2.new(1, 0, 0, 20) }, plate.body, "body", 14, C.mute, "Center")
	end

	local card = UiKit.card({ Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, -8, 1, -84) }, page, 10, 0.7)
	local list: { any } = if rewards and type(rewards.rows) == "table" then rewards.rows else {}
	local most = 4
	local sheet = UiKit.group({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -80) }, card.body)
	for i, reward in list do
		if i > most * 2 then
			break
		end
		local col, line = math.floor((i - 1) / most), (i - 1) % most
		local wide = #list > most
		local box = UiKit.group({
			Position = UDim2.new(if wide then col * 0.5 else 0, 18, line / most, 0),
			Size = UDim2.new(if wide then 0.5 else 1, -36, 1 / most, 0),
		}, sheet)
		UiKit.rule({ AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1) }, box, nil, 0.45)
		UiKit.text(Ui.Reward[reward.reason] or tostring(reward.reason), { Size = UDim2.new(1, -56, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd }, box, "body", 16, C.paperInk)
		local amount = UiKit.text("", { AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 60, 1, 0) }, box, "number", 20, C.paperInk, "Right")
		countUp(amount, reward.parts or 0, 0.4 + i * 0.22, "+")
	end
	if #list == 0 then
		UiKit.text("Play a full match to earn parts here", { Position = UDim2.fromOffset(18, 34), Size = UDim2.new(1, -36, 0, 40) }, card.body, "body", 18, C.paperMute, "Center")
	end
	local foot = UiKit.group({ AnchorPoint = V2(0, 1), Position = UDim2.new(0, 18, 1, -8), Size = UDim2.new(1, -36, 0, 62) }, card.body)
	UiKit.rule({ Size = UDim2.new(1, 0, 0, 2) }, foot, C.paperInk, 0.1)
	local total = (rewards and rewards.parts) or 0
	local wait = 0.7 + math.min(#list, 8) * 0.22
	UiKit.text("Parts earned", { Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(130, 48) }, foot, "body", 17, C.paperInk)
	local price = UiKit.price("+0", 38, C.paperInk, { Position = UDim2.fromOffset(124, 7), Size = UDim2.fromOffset(150, 50) }, foot, "Start")
	countUp(price.Label, total, wait, "+")
	-- pilot level
	local levels = UiKit.group({ Position = UDim2.fromOffset(292, 8), Size = UDim2.new(1, -292, 0, 48) }, foot)
	local before, afterLevel = rewards and rewards.before, rewards and rewards.after
	local up = rewards ~= nil and (rewards.levelAfter or 0) > (rewards.levelBefore or 0)
	local label = UiKit.text(`Pilot level {rewards and rewards.levelBefore or (UiKit.profile and UiKit.profile.level or 1)}`, { Size = UDim2.new(1, 0, 0, 26) }, levels, "body", 16, C.paperInk)
	local bar = UiKit.bar({ Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 13) }, levels, Color3.fromRGB(126, 176, 255), Ui.Team[2].main, true)
	if before and afterLevel then
		bar.set(before.into / math.max(before.need, 1), true)
		local mine = serial
		task.delay(wait, function()
			if mine ~= serial then
				return
			end
			bar.set(if up then 1 else afterLevel.into / math.max(afterLevel.need, 1))
			if up then
				task.wait(0.4)
				if mine == serial then
					bar.set(0, true)
					bar.set(afterLevel.into / math.max(afterLevel.need, 1))
					label.Text = `Level up! Pilot level {rewards.levelAfter}`
					label.TextColor3 = Ui.Team[2].down
					UiKit.pop(levels, 1.15)
				end
			end
		end)
	end
end

-- Everyone -------------------------------------------------------------------------------------------------------

local COLUMNS: { { any } } = { { "Points", "score", 58 }, { "Rooms", "captures", 50 }, { "Helps", "assists", 48 }, { "Down", "kills", 46 } }

local function drawTable(rows: { any }, me: number?)
	local page = made(UiKit.group({ Size = UDim2.fromScale(1, 1) }, table_))
	for team = 1, 2 do
		local colors = UiKit.teamColors(team)
		local card = UiKit.card({ Position = UDim2.new((team - 1) * 0.5, 0, 0, 0), Size = UDim2.new(0.5, -8, 1, 0) }, page, 10, 0.7)
		local head = UiKit.new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Color3.new(1, 1, 1) }, card.body)
		UiKit.corner(head, 10)
		UiKit.gradient(head, colors.main, colors.down)
		UiKit.mark(team, 14, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0) }, head)
		UiKit.text(string.upper(colors.name), { Position = UDim2.fromOffset(34, 0), Size = UDim2.new(0, 70, 1, -1) }, head, "head", 20)
		local x = 10
		for _, column in COLUMNS do
			UiKit.text(column[1], { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -x, 0, 0), Size = UDim2.new(0, column[3], 1, 0) }, head, "body", 14, C.light, "Right")
			x += column[3]
		end
		local line = 0
		for _, row in rows do
			if row.team == team and line < 6 then
				local mine = row.slot == me
				local box = UiKit.new("Frame", {
					Position = UDim2.new(0, 5, 0, 38 + line * 34),
					Size = UDim2.new(1, -10, 0, 32),
					BackgroundColor3 = if mine then C.brassUp else C.creamDown,
					BackgroundTransparency = if mine then 0 elseif line % 2 == 0 then 1 else 0.45,
				}, card.body)
				UiKit.corner(box, 6)
				UiKit.text(tostring(row.name), { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -(x + (if row.bot then 36 else 4)), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd }, box, if mine then "strong" else "body", 15, C.paperInk)
				if row.bot then
					UiKit.text("BOT", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -x + 2, 0, 0), Size = UDim2.new(0, 30, 1, 0) }, box, "head", 14, C.paperMute)
				end
				local at = 5
				for _, column in COLUMNS do
					UiKit.text(UiKit.comma(row[column[2]] or 0), { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -at, 0, 0), Size = UDim2.new(0, column[3], 1, 0) }, box, "number", 18, C.paperInk, "Right")
					at += column[3]
				end
				line += 1
			end
		end
	end
end

-- The kit you are building -------------------------------------------------------------------------------------------

local function drawNext()
	local view = UiKit.profile
	if not opened or not view then
		return
	end
	local id, have = UiKit.nextKit()
	if not id then
		next_.title.Text = "Every kit is built. Take a bow!"
		next_.line.Text = "The paint shop still has a few ideas"
		next_.bar.set(1)
		next_.button.set("PAINT SHOP", "brass", true)
		return
	end
	local info = PlaneModel.pieces(id)[have + 1]
	local price = UiKit.piecePrice(id, have + 1)
	local can = view.parts >= price
	next_.title.Text = `{Kits.Planes[id].name}: {info.label}`
	next_.line.Text = if can then `Ready to snap on. {have} of {#Kits.PieceOrder} built` else `{UiKit.comma(view.parts)} of {UiKit.comma(price)} parts`
	next_.bar.set(view.parts / math.max(price, 1))
	next_.button.set(if can then "BUILD IT" else "WORKBENCH", if can then "brass" else "navy", true)
	local key = id .. have
	if shownKit ~= key then
		shownKit = key
		local _, look = UiKit.myLook()
		next_.view.set(PlaneModel.split(id, look)[info.name])
	end
end

-- Page ------------------------------------------------------------------------------------------------------------------

local function build()
	screen = UiKit.screen("Results", 20)
	local root = screen.root
	UiKit.backdrop(root, 0.14)
	local page = UiKit.group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -32, 1, -20) }, root)
	UiKit.new("UISizeConstraint", { MaxSize = V2(1180, 640) }, page)

	-- the result, on the lid of the box
	local top = UiKit.group({ AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, -330, 0, 86) }, page)
	UiKit.new("UISizeConstraint", { MaxSize = V2(720, 86) }, top)
	UiKit.shadow(top, 12, 1)
	local lid = UiKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, top)
	UiKit.corner(lid, 12)
	local paint = UiKit.gradient(lid, C.brassUp, C.brass)
	local edge = UiKit.stroke(lid, C.light, 1.5, 0.3)
	banner = {
		body = top,
		paint = paint,
		edge = edge,
		title = UiKit.text("", { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(1, -230, 0, 58) }, lid, "display", 44, C.light, "Center"),
		sub = UiKit.text("", { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54), Size = UDim2.new(1, -230, 0, 22) }, lid, "body", 16, C.light, "Center"),
	} :: any
	for team = 1, 2 do
		local colors = Ui.Team[team]
		local chip = UiKit.new("Frame", { AnchorPoint = V2(team - 1, 0.5), Position = UDim2.new(team - 1, if team == 1 then 12 else -12, 0.5, 0), Size = UDim2.fromOffset(100, 58), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25 }, lid)
		UiKit.corner(chip, 8)
		UiKit.mark(team, 14, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) }, chip)
		local label = UiKit.text("0", { Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -30, 1, -2) }, chip, "number", 32, colors.up:Lerp(Color3.new(1, 1, 1), 0.6), "Center")
		if team == 1 then
			banner.red = label
		else
			banner.blue = label
		end
	end

	-- best pilot
	local left = UiKit.group({ Position = UDim2.fromOffset(0, 100), Size = UDim2.new(0, 262, 1, -188) }, page)
	UiKit.mat(left)
	UiKit.text("BEST PILOT", { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 26), ZIndex = 3 }, left, "head", 18, C.brassUp)
	star = {
		view = UiKit.view({ Position = UDim2.fromOffset(4, 30), Size = UDim2.new(1, -8, 1, -92), ZIndex = 2 }, nil, { spin = true, tilt = 14, margin = 1, aspect = 1.3 }, left),
		mark = UiKit.mark(1, 16, { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 16, 1, -38), ZIndex = 3 }, left),
		name = UiKit.text("", { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 40, 1, -28), Size = UDim2.new(1, -52, 0, 34), ZIndex = 3, TextTruncate = Enum.TextTruncate.AtEnd }, left, "display", 25),
		line = UiKit.text("", { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 16, 1, -8), Size = UDim2.new(1, -28, 0, 20), ZIndex = 3 }, left, "body", 14, C.mute),
	}

	local right = UiKit.group({ Position = UDim2.fromOffset(276, 100), Size = UDim2.new(1, -276, 1, -188) }, page)
	for i, spec in { { "haul", "YOUR HAUL" }, { "all", "EVERYONE" } } do
		tabs[spec[1]] = UiKit.button({
			text = spec[2],
			size = 18,
			lip = 3,
			onClick = function()
				serial += 1 -- they chose: stop turning pages
				show(spec[1])
			end,
			props = { Position = UDim2.fromOffset((i - 1) * 146, 0), Size = UDim2.fromOffset(138, 61) },
		}, right)
	end
	haul = UiKit.group({ Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 8, 1, -68) }, right)
	table_ = UiKit.group({ Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 8, 1, -68), Visible = false }, right)

	-- foot: the kit, home, and the next match
	local foot = UiKit.group({ AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 74) }, page)
	local kit = UiKit.plate({ Size = UDim2.new(1, -344, 1, 0) }, foot, 10, 0, 0.7)
	next_ = {
		box = kit.holder,
		view = UiKit.view({ Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(84, 64) }, nil, { yaw = 215, tilt = 26, margin = 1.1 }, kit.body),
		title = UiKit.text("", { Position = UDim2.fromOffset(98, 6), Size = UDim2.new(1, -244, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd }, kit.body, "head", 21),
		line = UiKit.text("", { Position = UDim2.fromOffset(98, 31), Size = UDim2.new(1, -244, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, kit.body, "body", 14, C.mute),
		bar = UiKit.bar({ Position = UDim2.fromOffset(98, 56), Size = UDim2.new(1, -250, 0, 9) }, kit.body, C.brassUp, C.brass),
		button = UiKit.button({
			text = "",
			size = 20,
			onClick = function()
				if UiKit.nextKit() then
					ctx.Workbench.open()
				else
					ctx.ShopUi.open()
				end
			end,
			props = { Name = "Kit", AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(130, 60) },
		}, kit.body),
	}
	UiKit.button({
		text = "HOME",
		kind = "navy",
		size = 20,
		onClick = function()
			ctx.Home.leave()
		end,
		props = { Name = "Home", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -230, 0, 4), Size = UDim2.fromOffset(100, 68) },
	}, foot)
	again = UiKit.button({
		text = "FLY AGAIN",
		kind = "brass",
		size = 27,
		font = "display",
		sound = "UiPlay",
		onClick = function()
			ready = true
		end,
		props = { Name = "Again", AnchorPoint = V2(1, 0), Position = UDim2.new(1, 0, 0, 4), Size = UDim2.fromOffset(220, 68) },
	}, foot)
	screen.onLayout(function(s)
		star.view.shape(254 / math.max(80, math.min(s.height - 20, 640) - 188 - 92))
	end)
	screen.show(false)
end

function Results.isOpen(): boolean
	return opened
end

function Results.open(data: any)
	Results.close()
	opened, ready = true, false
	serial += 1
	local me = UiKit.mySlot()
	local myTeam = UiKit.teamOf(me)
	local winner = data.winner or 0
	local colors = UiKit.teamColors(winner)
	banner.paint.Color = if winner == 0 then ColorSequence.new(C.navyUp, C.navy) else ColorSequence.new(colors.main, colors.down)
	banner.edge.Color = if winner == 0 then C.navyLine else colors.up
	banner.title.Text = if winner == 0 then "IT'S A DRAW" else `{string.upper(colors.name)} WINS`
	banner.sub.Text = if winner == 0 then "Nothing between you. Both teams win parts" elseif winner == myTeam then "Your team. Well flown!" else "So close. The next one is yours"
	countUp(banner.red, data.red or 0, 0.2, "")
	countUp(banner.blue, data.blue or 0, 0.2, "")

	local rows: { any } = if type(data.rows) == "table" then data.rows else {}
	local mine: any = nil
	local top: any = nil
	for _, row in rows do
		if row.slot == me then
			mine = row
		end
		if row.slot == data.mvp then
			top = row
		end
	end
	top = top or rows[1]
	if top then
		local id, look = UiKit.lookOf(top.slot)
		if id == "" then
			id = top.plane or "sprout"
		end
		look.team = top.team
		local plane = PlaneModel.build(id, look)
		star.plane = plane
		star.view.set({ plane, UiKit.stand(-1.4) } :: any)
		star.name.Text = tostring(top.name)
		star.line.Text = `{UiKit.comma(top.score or 0)} points, {top.kills or 0} down, {top.captures or 0} {if top.captures == 1 then "room" else "rooms"}`
		UiKit.setMark(star.mark, top.team)
	end
	drawHaul(mine, data.rewards)
	drawTable(rows, me)
	show("haul")
	again.set("FLY AGAIN", "brass", true)
	screen.show(true)
	drawNext()
	UiKit.pop(banner.body, 1.12)
	if winner ~= 0 and winner == myTeam then
		UiKit.confetti(screen.root, 44)
	end
	UiKit.open("Results", function() end, again.gui) -- B does nothing here: it closes by itself, and HOME is on screen

	-- turn the page once, then back, unless they pick a tab
	local turn = serial
	task.delay(Ui.Time.results[1], function()
		if turn == serial and opened then
			show("all")
			task.wait(Ui.Time.results[2])
			if turn == serial and opened then
				show("haul")
			end
		end
	end)
end

function Results.close()
	if not opened then
		return
	end
	opened = false
	serial += 1
	screen.show(false)
	sweep()
	star.view.set(nil)
	star.plane = nil
	UiKit.closed("Results")
end

function Results.init(context: any)
	ctx = context
	UiKit.start(context)
	build()
	UiKit.onProfile(drawNext)
end

function Results.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Results" and type(data) == "table" and ctx.Home.flying() then
			ctx.Home.matchOver()
			Results.open(data)
		end
	end)
	local function phase()
		if UiKit.get("Phase") ~= "Results" and opened then
			Results.close()
			ctx.Home.nextMatch()
		end
	end
	if UiKit.state then
		UiKit.state:GetAttributeChangedSignal("Phase"):Connect(phase)
	end
	RunService.RenderStepped:Connect(function(dt)
		if not opened then
			return
		end
		clock += dt
		star.view.aim(210 + clock * Ui.Time.turn, 14)
		if star.plane then
			PlaneModel.spin(star.plane, clock * 24, true)
		end
		local left = math.max(0, math.ceil((UiKit.get("EndsAt") or 0) - UiKit.now()))
		local words = if ready then `READY, {left}` else `FLY AGAIN  {left}`
		if again.label.Text ~= words then
			again.set(words, if ready then "good" else "brass")
		end
	end)
end

return Results
