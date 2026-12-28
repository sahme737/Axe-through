--!strict
-- After the match. First the winner's colors, both forts as they stand and the moment of the match (a fallen base gets the longer beat), then the cards: your best numbers,
-- your title, what you earned, and the next kit piece, which snaps on right here.
-- The next match starts by itself; this page closes when it does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local Match = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local PlaneModel = require(Shared.PlaneModel)
local Ui = require(Shared.Config.Ui)
local Avatars = require(script.Parent.Parent.Avatars)
local UiKit = require(script.Parent.Parent.UiKit)
local PickCard = require(script.Parent.Parent.PickCard)

local C = Ui.Color
local V2 = Vector2.new
local Results = {}

local ctx: any
local screen: UiKit.Screen
local opened = false
local ready = false
local serial = 0 -- one result
local turning = 0 -- pages turning by themselves
local clock = 0
local built: { Instance } = {} -- made fresh for every match
local cancels: { () -> () } = {}
type FortTag = { fort: UiKit.Fort, label: any }
local star: { box: any, view: UiKit.View, head: any, name: any, line: any, mark: any, plane: Model? }
local starReady: ((number) -> ())? = nil -- the best pilot's avatar is still loading
local banner: { body: any, paint: any, edge: any, title: any, sub: any, [number]: FortTag }
local tabs: { [string]: UiKit.Button } = {}
local haul: any
local table_: any
local next_: { box: any, view: UiKit.View, title: any, line: any, bar: UiKit.Bar, button: UiKit.Button }
local again: UiKit.Button
local shownKit = ""
local beat: any = nil -- the first three seconds
local records: { any } = {} -- sent just before the results
local bench: UiKit.View -- the kit, on the mat where the best pilot stood
local snapping = false
local testing: string? = nil -- a test flight just earned
local badge: { box: any, title: any, line: any, bar: any }
local extra: UiKit.Button
local mateName: string? = nil
local alone, mayInvite = false, false -- nobody you know is in this match, and Roblox lets you invite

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

local function countUp(label: any, to: number, delay: number, prefix: string, suffix: string?)
	local tail = suffix or ""
	label.Text = prefix .. "0" .. tail
	local mine = serial
	task.delay(delay, function()
		if mine ~= serial or not opened then
			return
		end
		local last = 0
		table.insert(cancels, UiKit.count(0, to, if to > 20 then Ui.Time.count else Ui.Time.count / 2, function(n)
			local whole = math.floor(n + 0.5)
			label.Text = prefix .. UiKit.comma(whole) .. tail
			if whole ~= last and whole % 4 == 0 then
				UiKit.sound("UiCount")
			end
			last = whole
		end))
	end)
end

-- What this pilot did, best thing first: a personal best beats any other number
local function beaten(key: string): number?
	for _, record in records do
		if key ~= "" and record.key == key then
			return record.old or 0
		end
	end
	return nil
end

local function numbers(row: any?): { any }
	local out: { any } = {}
	for i, def in Ui.Stats do
		local value = (row and row[def.key]) or 0
		value = math.floor(value + 0.5)
		local rank = value * def.weight + (if value > 0 and beaten(def.record) then 1e5 else 0) - i * 0.001
		local label, headline = def.label, def.headline
		if value == 1 then -- "1 thing smashed"
			label, headline = (string.gsub(label, "^(%a+)s", "%1")), (string.gsub(headline, "^(%a+)S", "%1"))
		end
		table.insert(out, { label = label, headline = headline, record = def.record, suffix = def.suffix or "", value = value, rank = rank })
	end
	table.sort(out, function(a: any, b: any)
		return a.rank > b.rank
	end)
	return out
end

-- Your haul ----------------------------------------------------------------------------------------------------

local function drawHaul(row: any?, rewards: any?)
	local page = made(UiKit.group({ Size = UDim2.fromScale(1, 1) }, haul))
	-- four numbers, your best one first and biggest; personal bests get their stamp one after another
	local stats = numbers(row)
	local list4 = { stats[1], stats[2], stats[3], stats[4] }
	if beaten("score") then
		list4[4] = { label = "points", record = "score", suffix = "", value = row and row.score or 0 }
	end
	local stamps = 0
	for i, stat in list4 do
		local best = i == 1 and stat.value > 0
		local old = beaten(stat.record)
		local plate = UiKit.plate({ Position = UDim2.new((i - 1) / 4, 0, 0, 0), Size = UDim2.new(0.25, -8, 0, 74) }, page, 9, 0.05, 0)
		if best or old then
			plate.body:FindFirstChildOfClass("UIStroke").Color = C.brassUp
			plate.body:FindFirstChildOfClass("UIStroke").Transparency = 0
		end
		local align = if old then "Left" else "Center"
		local number = UiKit.text("0", { Position = UDim2.fromOffset(if old then 14 else 0, 4), Size = UDim2.new(1, 0, 0, 42) }, plate.body, "number", 36, if best or old then C.brassUp else C.light, align)
		countUp(number, stat.value, 0.1 + i * 0.12, "", stat.suffix)
		UiKit.text(if old and old > 0 then `{stat.label}, was {UiKit.comma(math.floor(old + 0.5))}{stat.suffix}` else stat.label, { Position = UDim2.fromOffset(if old then 14 else 0, 45), Size = UDim2.new(1, if old then -14 else 0, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, plate.body, "body", 14, C.mute, align)
		if old then
			stamps += 1
			local mine = serial
			task.delay(0.55 + stamps * 0.38, function()
				if mine == serial and opened then
					local stamp = UiKit.stamp("NEW BEST", 15, C.brassUp, { AnchorPoint = V2(1, 0), Position = UDim2.new(1, if screen.width < 1100 then 2 else -5, 0, if screen.width < 1100 then -13 else 9), ZIndex = 6 }, plate.holder, true)
					UiKit.pop(stamp, 2.1, 0.28)
					UiKit.sound("NewBest")
				end
			end)
		end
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

local COLUMNS: { { any } } = { { "Points", "score", 58 }, { "Base", "base", 52, "%" }, { "Helps", "assists", 48 }, { "Down", "kills", 46 } }

local function drawTable(rows: { any }, me: number?)
	-- a phone has no room for helps and whole names
	local columns = table.clone(COLUMNS)
	if screen.width < 1100 then
		table.remove(columns, 3)
	end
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
		for _, column in columns do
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
				UiKit.text(tostring(row.name), { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -(x + (if row.bot then 36 else 46)), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd }, box, if mine then "strong" else "body", 15, C.paperInk)
				local seat = UiKit.slot(row.slot)
				local rank = if row.bot or not seat then 0 else seat:GetAttribute("Mastery") or 0
				if rank > 0 then
					UiKit.rank(rank, { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -x, 0.5, 0), Size = UDim2.fromOffset(36, 11) }, box, true)
				end
				if row.bot then
					UiKit.text("BOT", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -x + 2, 0, 0), Size = UDim2.new(0, 30, 1, 0) }, box, "head", 14, C.paperMute)
				end
				local at = 5
				for _, column in columns do
					UiKit.text(UiKit.comma(math.floor((row[column[2]] or 0) + 0.5)) .. (column[4] or ""), { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -at, 0, 0), Size = UDim2.new(0, column[3], 1, 0) }, box, "number", 18, C.paperInk, "Right")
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
	if not opened or not view or snapping then
		return
	end
	local picks = PickCard.waiting()
	local invite = alone and mayInvite and (view.stats.match or 0) >= 2 -- not in anybody's first match
	extra.gui.Visible = picks > 0 or mateName ~= nil or invite
	if picks > 0 then
		extra.set("PICK A LOOK", "brass", true)
	elseif mateName and (extra.label.Text == "" or extra.label.Text == "PICK A LOOK") then
		extra.set("TEAM UP", "good", true)
	elseif invite and mateName == nil then
		extra.set("INVITE", "navy", true)
	end
	badge.box.Size = UDim2.new(1, -(260 + (if extra.gui.Visible then 130 else 0)) - 8, 0, 61)
	if testing then
		local ready = UiKit.flyingPlane() == testing
		next_.title.Text = `Try the {Kits.Planes[testing].name} for free`
		next_.line.Text = if ready then "You fly it in the next match" else "Half built is good enough for one flight"
		next_.bar.set(UiKit.pieces(testing) / #Kits.PieceOrder)
		next_.button.set(if ready then "READY" else "TEST FLIGHT", if ready then "good" else "brass", not ready)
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
	next_.button.set(if can then "SNAP IT ON" else "WORKBENCH", if can then "brass" else "navy", true)
	local key = id .. have
	if shownKit ~= key then
		shownKit = key
		local _, look = UiKit.myLook()
		next_.view.set(PlaneModel.split(id, look)[info.name])
	end
end

-- The best pilot makes room on the mat, and the piece flies into place
local function snapOn()
	local id, have = UiKit.nextKit()
	if not id or snapping then
		return
	end
	snapping = true
	turning += 1 -- the page stays where they are looking
	local mine = serial
	next_.button.set("SNAPPING ON", nil, false)
	local answer = UiKit.action("BuildPiece", { planeId = id })
	if mine ~= serial then
		return
	elseif not answer.ok then
		snapping = false
		drawNext()
		return
	end
	star.view.frame.Visible, bench.frame.Visible = false, true
	star.mark.Visible = false
	star.name.Position = UDim2.new(0, 16, 1, -28)
	star.head.Text = "ON YOUR BENCH"
	star.name.Text = string.upper(Kits.Planes[id].name)
	star.line.Text = `{have} of {#Kits.PieceOrder} built`
	bench.set(ctx.Workbench.kitModels(id, have) :: any)
	bench.aim(180, 6)
	ctx.Workbench.fit(bench.world, id, have + 1, function()
		if mine ~= serial or not opened then
			return
		end
		snapping = false
		UiKit.sound("PieceSnap")
		UiKit.pop(star.box, 1.06)
		UiKit.confetti(star.box, 12)
		star.line.Text = `{have + 1} of {#Kits.PieceOrder} built`
		testing = if answer.testFlight and have + 1 == Kits.TestFlight.pieces then id else nil
		drawNext()
		if answer.finished or have + 1 >= #Kits.PieceOrder then
			task.wait(0.4)
			if mine == serial and opened then
				ctx.Workbench.celebrate(id)
			end
		end
	end)
end

local function pressNext()
	local view = UiKit.profile
	local id, have = UiKit.nextKit()
	if snapping or not view then
		return
	elseif testing then
		ctx.Workbench.fly(testing)
		drawNext()
	elseif not id then
		ctx.ShopUi.open()
	elseif view.parts >= UiKit.piecePrice(id, have + 1) then
		snapOn()
	else
		ctx.Workbench.open()
	end
end

-- One press: the same squad from now on. Without that on the server, a code to read out.
local function teamUp()
	if PickCard.waiting() > 0 then
		PickCard.open()
		return
	elseif not mateName then
		UiKit.invite()
		return
	end
	local answer = UiKit.action("TeamUp", nil, true)
	if answer.ok then
		extra.set("TEAMED UP", "navy", false)
		return
	end
	answer = UiKit.action("SquadCreate")
	if answer.ok and answer.code then
		extra.set("CODE " .. answer.code, "navy", true)
		UiKit.toast(`Tell {mateName or "your friend"} to join squad {answer.code}`)
	end
end

-- Page ------------------------------------------------------------------------------------------------------------------

-- A fort with what is left of it on a plate at its foot
local function fortWith(team: number, parent: any, wide: number, tall: number, letter: number): FortTag
	local fort = UiKit.fort(team, { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(wide, tall), ZIndex = 5 }, parent, { yaw = if team == 1 then 205 else 155, tilt = 12, margin = 1, fov = 18, ambient = Color3.fromRGB(186, 188, 200) })
	local colors = Ui.Team[team]
	local tag = UiKit.new("Frame", { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, letter * 0.3), Size = UDim2.fromOffset(letter * 3.1, letter * 1.35), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, parent)
	UiKit.corner(tag, 7)
	UiKit.gradient(tag, colors.main, colors.down)
	UiKit.stroke(tag, colors.up, 1.25, 0.2)
	return { fort = fort, label = UiKit.text("", { Size = UDim2.new(1, 0, 1, -1) }, tag, "number", letter, C.light, "Center") }
end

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
	-- each fort as it was at the end, on a corner of the lid
	for team = 1, 2 do
		local chip = UiKit.new("Frame", { Name = "Fort" .. team, AnchorPoint = V2(team - 1, 0.5), Position = UDim2.new(team - 1, if team == 1 then 9 else -9, 0.5, 0), Size = UDim2.fromOffset(112, 70), BackgroundColor3 = C.ink, BackgroundTransparency = 0.2 }, lid)
		UiKit.corner(chip, 9)
		banner[team] = fortWith(team, chip, 100, 66, 21)
	end

	-- best pilot
	local left = UiKit.group({ Position = UDim2.fromOffset(0, 100), Size = UDim2.new(0, 262, 1, -188) }, page)
	UiKit.mat(left)
	local head = UiKit.text("BEST PILOT", { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 26), ZIndex = 3 }, left, "head", 18, C.brassUp)
	bench = UiKit.view({ Position = UDim2.fromOffset(4, 30), Size = UDim2.new(1, -8, 1, -92), ZIndex = 2, Visible = false }, nil, { yaw = 180, tilt = 6, fov = 22, margin = 1, aspect = 1, ambient = Color3.fromRGB(168, 172, 190) }, left)
	star = {
		box = left,
		head = head,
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
				turning += 1 -- they chose: stop turning pages
				show(spec[1])
			end,
			props = { Position = UDim2.fromOffset((i - 1) * 130, 0), Size = UDim2.fromOffset(122, 61) },
		}, right)
	end
	-- your title, or what you and a friend did together
	local chip = UiKit.plate({ Name = "Title", Position = UDim2.fromOffset(260, 0), Size = UDim2.new(1, -268, 0, 61) }, right, 10, 0.05, 0)
	badge = {
		box = chip.holder,
		bar = UiKit.stripes({ Position = UDim2.fromOffset(10, 13), Size = UDim2.new(0, 10, 1, -26) }, chip.body, true),
		title = UiKit.text("", { Position = UDim2.fromOffset(29, 6), Size = UDim2.new(1, -34, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd }, chip.body, "display", 22, C.brassUp),
		line = UiKit.text("", { Position = UDim2.fromOffset(29, 33), Size = UDim2.new(1, -34, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, chip.body, "body", 14, C.light),
	}
	extra = UiKit.button({
		text = "",
		kind = "good",
		size = 19,
		lip = 3,
		onClick = teamUp,
		props = { Name = "Extra", AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(122, 61), Visible = false },
	}, right)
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
			onClick = pressNext,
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
			if not ready then
				ready = true
				Net.event("Again"):FireServer()
			end
		end,
		props = { Name = "Again", AnchorPoint = V2(1, 0), Position = UDim2.new(1, 0, 0, 4), Size = UDim2.fromOffset(220, 68) },
	}, foot)
	screen.onLayout(function(s)
		local shape = 254 / math.max(80, math.min(s.height - 20, 640) - 188 - 92)
		star.view.shape(shape)
		bench.shape(shape)
	end)
	screen.show(false)
end

function Results.isOpen(): boolean
	return opened
end

-- The end beat: the winner's colors over the house, then the moment of the match
local function endBeat(data: any, time: number)
	local winner = data.winner or 0
	local colors = UiKit.teamColors(winner)
	local up = if winner == 0 then C.brassUp else colors.up:Lerp(Color3.new(1, 1, 1), 0.35)
	local low = if winner == 0 then C.brass else colors.main
	local over = UiKit.screen("Beat", 21, true)
	beat = over
	local root = over.root
	local tall = over.height >= 600
	-- a cinema frame slides in, with the winning color along its edges
	for i = 0, 1 do
		local band = UiKit.new("Frame", { AnchorPoint = V2(0, i), Position = UDim2.fromScale(0, i), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.ink, ZIndex = 2 }, root)
		UiKit.new("Frame", { AnchorPoint = V2(0, 1 - i), Position = UDim2.fromScale(0, 1 - i), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = low }, band)
		UiKit.tween(band, 0.35, { Size = UDim2.new(1, 0, 0, if tall then 78 else 44) })
	end
	local wash = UiKit.new("Frame", { Size = UDim2.fromScale(1, 0.56), BackgroundColor3 = low:Lerp(C.ink, 0.55) }, root)
	UiKit.fade(wash, 0.12, 1, 90)
	local size = if tall then 124 else 88
	local y = if tall then 104 else 54
	local title = UiKit.prize(if winner == 0 then "IT'S A DRAW" elseif data.ko then "BASE SMASHED!" else `{string.upper(colors.name)} WINS`, size, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.new(1, 0, 0, size * 1.2), ZIndex = 4 }, root, up, low)
	UiKit.pop(title.gui, 2.2, 0.45)
	-- both forts as they stand now
	local high = if tall then 150 else 96
	for team = 1, 2 do
		local spot = UiKit.group({ Name = "Fort" .. team, AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, (if team == 1 then -1 else 1) * high * 0.98, 0, y + size * 1.2), Size = UDim2.fromOffset(high * 1.5, high), ZIndex = 4 }, root)
		local left = (if team == 1 then data.red else data.blue) or 0
		local tag = fortWith(team, spot, high * 1.5, high, if tall then 30 else 23)
		tag.fort.share(left / 100)
		tag.label.Text = `{math.floor(left + 0.5)}%`
	end
	UiKit.confetti(root, 60, if winner == 0 then nil else { colors.main, colors.up, C.cream })

	task.delay(math.min(Ui.Time.beatMoment, time * 0.4), function()
		if beat ~= over then
			return
		end
		local moment = data.moment
		local def = moment and Ui.Moments[moment.kind]
		local hero = if def then moment.slot else data.mvp
		local name = UiKit.nameOf(hero)
		if name == "" then
			return
		end
		local wide = math.clamp(#name * 16 + (if def then #def.text * 15 else 0) + 110, 380, 640)
		local plate = UiKit.plate({ AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, if tall then -104 else -62), Size = UDim2.fromOffset(wide, 86), ZIndex = 4 }, root, 12, 0.04, 1)
		plate.body:FindFirstChildOfClass("UIStroke").Color = C.brass
		UiKit.text(if def then "MOMENT OF THE MATCH" else "BEST PILOT", { Position = UDim2.fromOffset(0, 9), Size = UDim2.new(1, 0, 0, 22) }, plate.body, "head", 17, C.mute, "Center")
		local words = UiKit.group({ Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 48) }, plate.body)
		UiKit.list(words, true, 12, "Center", "Center")
		UiKit.mark(UiKit.teamOf(hero), 20, { LayoutOrder = 1 }, words)
		UiKit.text(name, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 46), AutomaticSize = Enum.AutomaticSize.X }, words, "display", 32, C.light)
		if def then
			UiKit.text(def.text, { LayoutOrder = 3, Size = UDim2.fromOffset(0, 46), AutomaticSize = Enum.AutomaticSize.X }, words, "display", 32, C.brassUp)
		end
		UiKit.pop(plate.holder, 1.3, 0.3)
	end)
end

local function stopBeat()
	if beat then
		beat.gui:Destroy()
		beat = nil
	end
end

-- A friend here you could team up with, and what you and a friend did together
local function company(rows: { any }, me: number?, mine: any): string?
	local view = UiKit.profile
	local friends: { string } = if view and type(view.friends) == "table" then view.friends else {}
	mateName = friends[1]
	local best: any = nil
	for _, row in rows do
		if mine and not row.bot and row.slot ~= me and UiKit.isMate(row.slot) and (not best or row.kills > best.kills) then
			best = row
		end
	end
	alone = mateName == nil and best == nil
	if not best then
		return nil
	end
	local downs = (mine.kills or 0) + (best.kills or 0)
	local word = if downs == 1 then "down" else "downs"
	-- on a phone the number must not be what gets cut off
	return if screen.width < 1100 then `{downs} {word} with {best.name}` else `You and {best.name}: {downs} {word}`
end

local function cards(data: any)
	local me = UiKit.mySlot()
	local myTeam = UiKit.teamOf(me)
	local winner = data.winner or 0
	local colors = UiKit.teamColors(winner)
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

	-- whoever lost reads their own best number first; the score stands beside it
	local best = numbers(mine)[1]
	local how = if data.ko then "smashed the base" else "stood stronger"
	local ink = C.light
	if winner == 0 then
		banner.paint.Color, banner.edge.Color = ColorSequence.new(C.navyUp, C.navy), C.navyLine
		banner.title.Text, banner.sub.Text = "IT'S A DRAW", "Both bases still stand. Both teams win parts"
	elseif winner == myTeam then
		banner.paint.Color, banner.edge.Color = ColorSequence.new(colors.main, colors.down), colors.up
		banner.title.Text, banner.sub.Text = if data.ko then "YOU SMASHED IT!" else `{string.upper(colors.name)} WINS`, if data.ko then `{Ui.Team[3 - winner].name}'s base is in pieces` else "Your base stood stronger. Well flown!"
	else
		banner.paint.Color, banner.edge.Color = ColorSequence.new(C.brassUp, C.brass), Color3.fromRGB(255, 244, 212)
		ink = Color3.fromRGB(52, 30, 6)
		banner.title.Text = if best.value > 0 then `{UiKit.comma(best.value)}{best.suffix} {best.headline}` else "GOOD FLYING"
		local new = best.value > 0 and beaten(best.record) ~= nil
		banner.sub.Text = if new then `Your best ever. {colors.name} {how}` else `{colors.name} {how}. Next one is yours`
	end
	banner.title.TextColor3, banner.sub.TextColor3 = ink, ink
	for team = 1, 2 do
		local left = (if team == 1 then data.red else data.blue) or 0
		banner[team].fort.share(left / 100)
		countUp(banner[team].label, left, 0.2, "", "%")
	end

	star.view.frame.Visible, bench.frame.Visible = true, false
	star.mark.Visible = true
	star.head.Text = "BEST PILOT"
	star.name.Position = UDim2.new(0, 40, 1, -28)
	if top then
		local id, look = UiKit.lookOf(top.slot)
		if id == "" then
			id = top.plane or "sprout"
		end
		look.team = top.team
		local who: number? = if top.bot then nil else top.userId
		starReady = nil
		local function pose()
			local plane = Avatars.build(id, look, who)
			star.plane = plane
			star.view.set({ plane, UiKit.stand(-1.4) } :: any)
		end
		pose()
		if who and not Avatars.ready(who) then
			starReady = function(loaded: number)
				if loaded == who then
					starReady = nil
					pose()
				end
			end
		end
		star.name.Text = tostring(top.name)
		star.line.Text = `{UiKit.comma(top.score or 0)} points, {top.kills or 0} down, {math.floor((top.base or 0) + 0.5)}% base`
		UiKit.setMark(star.mark, top.team)
	end
	local together = company(rows, me, mine)
	local titles: any = data.titles
	local title: string = (titles and me and (titles[me] or titles[tostring(me)])) or Match.TitleFallback
	badge.title.Text = string.upper(title)
	badge.line.Text = together or Ui.Titles[title] or ""
	extra.set("", nil, true)
	drawHaul(mine, data.rewards)
	drawTable(rows, me)
	show("haul")
	again.set("FLY AGAIN", "brass", true)
	screen.show(true)
	drawNext()
	UiKit.pop(banner.body, 1.12)
	UiKit.pop(badge.box, 1.3, 0.5)
	if winner ~= 0 and winner == myTeam then
		UiKit.confetti(screen.root, 30)
	end
	UiKit.focus(again.gui)
	mayInvite = false
	if alone then
		local result = serial
		task.spawn(function()
			local can = UiKit.canInvite()
			if result == serial and opened then
				mayInvite = can
				drawNext()
			end
		end)
	end

	-- turn the page once, then back, unless they pick a tab
	turning += 1
	local turn = turning
	task.delay(Ui.Time.results[1], function()
		if turn == turning and opened then
			show("all")
			task.wait(Ui.Time.results[2])
			if turn == turning and opened then
				show("haul")
			end
		end
	end)
end

function Results.open(data: any)
	Results.close()
	opened, ready, snapping, testing = true, false, false, nil
	serial += 1
	UiKit.open("Results", function() end) -- B does nothing here: it closes by itself, and HOME is on screen
	-- a knock-out has a longer beat, and the phase is that much longer: the cards always get the same time
	-- the beat ends for everyone at the same moment; whoever came late goes straight to the cards
	local length: number = if data.ko then Missions.Match.koBeat else Missions.Match.endBeat
	local left = (UiKit.get("EndsAt") or 0) - UiKit.now() - (Match.Phases.results - Match.Phases.endBeat)
	if left < 0.5 then
		cards(data)
		return
	end
	local time = math.min(left, length)
	endBeat(data, time)
	local mine = serial
	task.delay(time, function()
		if mine == serial and opened then
			stopBeat()
			cards(data)
		end
	end)
end

function Results.close()
	if not opened then
		return
	end
	opened = false
	serial += 1
	turning += 1
	stopBeat()
	screen.show(false)
	sweep()
	star.view.set(nil)
	bench.set(nil)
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
	Avatars.onReady(function(id: number)
		if starReady then
			starReady(id)
		end
	end)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Record" and type(data) == "table" and type(data.list) == "table" then
			records = data.list
		elseif kind == "Results" and type(data) == "table" and ctx.Home.flying() then
			ctx.Home.matchOver()
			if data.mvp then
				ctx.CameraRig.mode("watch", data.mvp)
			end
			Results.open(data)
		end
	end)
	local function phase()
		if UiKit.get("Phase") == "Results" then
			return
		end
		records = {}
		if opened then
			ctx.Workbench.stopParty()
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
		local need = UiKit.get("AgainNeed") or 1
		local count = math.min(math.max(UiKit.get("AgainCount") or 0, 1), need)
		local words = if not ready then `FLY AGAIN  {left}` elseif need > 1 and count < need then `READY {count} OF {need}` else `READY, {left}`
		if again.label.Text ~= words then
			again.set(words, if ready then "good" else "brass")
		end
	end)
end

return Results
