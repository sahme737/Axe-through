--!strict
-- What you see while flying. Two layers: "Marks" sits on the world (reticle, names, arrows), "Hud" inside the safe area
-- (score, rooms, health). It reads MatchState and the drawn planes; it never decides anything.
--   Hud.lockTarget(): number?     the slot a held bottle rocket has locked, for Shots to send with `Special`
--   Hud.hit(slot, damage, total, streak)   your shot has landed: the mark and the running total. Called by Shots
--   Hud.visible(on)               Home and Results hide it
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Flight = require(Shared.Config.Flight)
local Layout = require(Shared.Layout)
local Match = require(Shared.Config.Match)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)
local TrainPath = require(Shared.TrainPath)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C, H = Ui.Color, Ui.Hud
local V2 = Vector2.new
local new, group, text = UiKit.new, UiKit.group, UiKit.text
local Hud = {}

local ctx: any
local hud: UiKit.Screen
local marks: UiKit.Screen
local shown = false

-- Score plate ---------------------------------------------------------------------------------------------

local scoreLabels: { any } = {}
local clockLabel: any
local clockPlate: any
local clockPaint: any
type RoomChip = { box: any, fill: any, paint: any, mark: any, name: any, edge: any, gold: any, lock: any, wait: any, x: number, owner: number, progress: number, tab: string }
local rooms: { [string]: RoomChip } = {}
local status: { holder: any, label: any, stripe: any }
local surprise: { box: any, paint: any, edge: any, name: any, line: any, number: any, drain: any, kind: string }
local count: { box: any, letters: UiKit.Prize, plea: any, last: number }

-- the ring you just flew was locked
local blocked: { box: any, wait: any, room: string, born: number }

local GOLD_INK = Color3.fromRGB(52, 30, 6)

local function buildScore(root: any)
	local top = group({ Name = "Score", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(372, 112) }, root)
	for team = 1, 2 do
		local colors = Ui.Team[team]
		local left = team == 1
		local plate = group({ Position = UDim2.fromOffset(if left then 0 else 238, 4), Size = UDim2.fromOffset(134, 44) }, top)
		UiKit.shadow(plate, 9, 0.6)
		local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, plate)
		UiKit.corner(body, 9)
		UiKit.gradient(body, colors.main, colors.down)
		UiKit.stroke(body, colors.up, 1.25, 0.35)
		UiKit.mark(team, 17, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(if left then 0 else 1, if left then 20 else -20, 0.5, 0) }, body)
		scoreLabels[team] = text("0", { Position = UDim2.fromOffset(if left then 32 else 26, 0), Size = UDim2.new(1, -58, 1, 0) }, body, "number", 30, C.light, "Center")
	end
	local clock = UiKit.plate({ AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(112, 52), ZIndex = 3 }, top, 10, 0, 0.8)
	clockPlate = clock.holder
	clockPaint = clock.body:FindFirstChildOfClass("UIGradient")
	clockLabel = text("4:00", { Size = UDim2.new(1, 0, 1, -2) }, clock.body, "number", 34, C.light, "Center")

	for i, id in Ui.Rooms do
		local box = new("Frame", {
			Position = UDim2.fromOffset((i - 1) * 126, 60),
			Size = UDim2.fromOffset(120, 28),
			BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.3,
			ClipsDescendants = true,
		}, top)
		UiKit.corner(box, 7)
		local edge = UiKit.stroke(box, C.navyLine, 1.25, 0.2)
		local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, box)
		UiKit.corner(fill, 7)
		local paint = UiKit.gradient(fill, C.dark, C.dark)
		local mark = UiKit.mark(0, 11, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), ZIndex = 3 }, box)
		local name = text(Ui.RoomNames[id], { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -28, 1, -1), ZIndex = 3 }, box, "body", 14, C.light, "Center")
		UiKit.outline(name, 1.25, C.ink, 0.45)
		-- the golden room: three times the points
		local gold = new("Frame", { AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 30, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 4 }, box)
		UiKit.gradient(gold, C.brassUp, C.brass)
		text("x3", { Size = UDim2.fromScale(1, 0.96) }, gold, "display", 18, GOLD_INK, "Center")
		-- just turned: nobody can take it back for a few seconds
		local lock = new("Frame", { Name = "Locked", AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 39, 1, 0), BackgroundColor3 = C.navy, Visible = false, ZIndex = 4 }, box)
		UiKit.padlock(16, C.light, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 5, 0.5, 0) }, lock)
		local wait = text("", { Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -19, 0.96, 0) }, lock, "display", 18, C.light, "Center")
		rooms[id] = { x = (i - 1) * 126, tab = "", lock = lock, wait = wait, gold = gold, box = box, fill = fill, paint = paint, mark = mark, name = name, edge = edge, owner = -1, progress = 9 }
	end

	local tag = UiKit.plate({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(330, 32), Visible = false }, top, 7, 0.12, 0)
	status = {
		holder = tag.holder,
		stripe = new("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = C.brass }, tag.body),
		label = text("", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -20, 1, 0) }, tag.body, "body", 15, C.light, "Center"),
	}

	-- the House Surprise: counted in, then counted out
	local box = group({ Name = "Surprise", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Size = UDim2.fromOffset(300, 46), Visible = false }, top)
	UiKit.shadow(box, 10, 0.7)
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true }, box)
	UiKit.corner(body, 10)
	local paint = UiKit.gradient(body, C.brassUp, C.brass)
	local edge = UiKit.stroke(body, C.light, 1.5, 0.15)
	local disc = new("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 52, 1, 0), BackgroundColor3 = C.navy }, body)
	UiKit.corner(disc, 10)
	surprise = {
		box = box,
		paint = paint,
		edge = edge,
		number = text("", { Size = UDim2.new(1, 0, 1, -2) }, disc, "display", 32, C.light, "Center"),
		name = text("", { Position = UDim2.fromOffset(62, 3), Size = UDim2.new(1, -70, 0, 24) }, body, "display", 21, GOLD_INK),
		line = text("", { Position = UDim2.fromOffset(62, 24), Size = UDim2.new(1, -70, 0, 17) }, body, "body", 14, GOLD_INK),
		drain = new("Frame", { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 52, 1, 0), Size = UDim2.new(1, -52, 0, 4), BackgroundColor3 = C.navy, BackgroundTransparency = 0.25 }, body),
		kind = "",
	}

	-- the last ten seconds
	local ten = group({ Name = "Count", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 94), Size = UDim2.fromOffset(300, 100), Visible = false }, root)
	local plea = UiKit.plate({ Name = "Plea", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 74), Size = UDim2.fromOffset(212, 28), Visible = false }, ten, 7, 0.08, 0)
	text("LIGHT ONE MORE ROOM", { Size = UDim2.new(1, 0, 1, -1) }, plea.body, "head", 18, C.brassUp, "Center")
	count = { box = ten, letters = UiKit.prize("", 64, { Size = UDim2.new(1, 0, 0, 76) }, ten), plea = plea.holder, last = -1 }
end

-- Seconds since scoring began, or nil outside it
function Hud.played(): number?
	local phase, ends = UiKit.get("Phase"), UiKit.get("EndsAt")
	if not ends then
		return nil
	end
	local left = ends - UiKit.now()
	if phase == "Playing" then
		return Match.Phases.playing - left
	elseif phase == "Finale" then
		return Match.Phases.playing + Match.Phases.finale - left
	end
	return nil
end

-- The train's firework is still there to take, and the seconds until its glass dome pops: 0 = open
function Hud.prize(now: number): (boolean, number)
	local train = UiKit.state and UiKit.state:FindFirstChild("Train")
	if not train or not train:GetAttribute("Active") or not train:GetAttribute("HasPrize") then
		return false, 0
	end
	return true, math.max((train:GetAttribute("OpensAt") or 0) - now, 0)
end

local EVENT_TEXT: { [string]: string } = { steam = "KETTLE STEAM", fan = "CEILING FAN", door = "FRONT DOOR" }

-- One quiet line under the rooms: the most useful thing right now
local function statusText(): (string?, Color3)
	local phase, now = UiKit.get("Phase"), UiKit.now()
	if phase == "Warmup" then
		return `Match starts in {math.max(1, math.ceil((UiKit.get("EndsAt") or now) - now))}`, C.brass
	end
	local t = Hud.played()
	if not t then
		return nil, C.brass
	end
	for _, at in Match.Train.runs do
		local wait = at - t
		if wait > 0 and wait <= Match.Train.warning then
			return `Train in {math.ceil(wait)}. Race it for the firework`, C.brassUp
		end
	end
	local mySlot = UiKit.slot(UiKit.mySlot())
	if mySlot and mySlot:GetAttribute("Alive") and mySlot:GetAttribute("Special") == "firework" then
		return "Burst it in a room to take the room", C.brassUp
	end
	local prize, opens = Hud.prize(now)
	if prize then
		return if opens > 0 then `Firework opens in {math.ceil(opens)}. Get to the train` else "Take the firework off the train", C.brassUp
	end
	for name, event: any in RoomRules.events() :: any do
		local wait = if t < event.first then event.first - t else event.every - (t - event.first) % event.every
		if wait <= event.warning then
			return `{Ui.RoomNames[event.room]}: {string.lower(EVENT_TEXT[name] or name)} in {math.ceil(wait)}`, C.warn
		end
	end
	local underdog = UiKit.get("Underdog") or 0
	if underdog ~= 0 then
		local mine = underdog == UiKit.teamOf(UiKit.mySlot())
		return if mine then "Underdog: your rooms score double" else `{Ui.Team[underdog].name} is the underdog: double room points`, UiKit.teamColors(underdog).main
	end
	if phase == "Finale" then
		return "Rooms score double", C.brassUp
	end
	local team = UiKit.teamOf(UiKit.mySlot())
	if t < Ui.Hud.goalTime and team ~= 0 then
		return `Shoot {Ui.Team[3 - team].name}, light rooms. Top score wins`, C.brassUp
	end
	return nil, C.brass
end

-- The last ten seconds, big and in the middle, and what would still turn it round
local function updateCount(left: number, on: boolean)
	local whole = math.ceil(left)
	local show = on and whole <= 10 and whole > 0 and not ctx.Feed.busy()
	count.box.Visible = show
	if not show then
		count.last = -1
		return
	end
	if whole ~= count.last then
		count.last = whole
		local late = whole <= 3
		count.letters.set(tostring(whole), if late then Color3.fromRGB(255, 196, 160) else C.brassUp, if late then Ui.Team[1].main else C.brass, if hud.height < 600 then 56 else 68)
		UiKit.pop(count.letters.gui, 1.45)
	end
	local mine = UiKit.teamOf(UiKit.mySlot())
	local red, blue = UiKit.get("RedScore") or 0, UiKit.get("BlueScore") or 0
	local behind = if mine == 1 then blue - red elseif mine == 2 then red - blue else 0
	local all = true
	for id in rooms do
		all = all and UiKit.room(id) == mine
	end
	count.plea.Visible = behind > 0 and behind < H.closeGap and not all
	count.plea.Position = UDim2.new(0.5, 0, 0, if hud.height < 600 then 62 else 78)
end

-- Counted in for five seconds, then what is left of it. Everything from the clock.
local function updateSurprise(now: number): boolean
	local kind = UiKit.get("Surprise") or ""
	local def = Ui.Surprises[kind]
	local at, ends = UiKit.get("SurpriseAt") or 0, UiKit.get("SurpriseEnds") or 0
	local coming = at - now
	local on = def ~= nil and at > 0 and Hud.played() ~= nil and coming <= Match.Surprises.warning and now < ends
	surprise.box.Visible = on and not ctx.Feed.busy()
	if not def or not on then
		surprise.kind = ""
		return false
	end
	if surprise.kind ~= kind then
		surprise.kind = kind
		surprise.paint.Color = ColorSequence.new(def.up, def.down)
		surprise.name.Text = def.name
	end
	local number = tostring(math.ceil(if coming > 0 then coming else ends - now))
	if surprise.number.Text ~= number then
		surprise.number.Text = number
		if coming > 0 then
			UiKit.pop(surprise.box, 1.12)
		end
	end
	local gold = Ui.RoomNames[UiKit.get("GoldenRoom") or ""]
	surprise.line.Text = if coming > 0 then "Get ready" elseif gold then `{gold} scores triple` else def.line
	surprise.drain.Visible = coming <= 0
	surprise.drain.Size = UDim2.new(math.clamp((ends - now) / math.max(ends - at, 1), 0, 1), -52, 0, 4)
	return true
end

local lastTick = -1
local function updateScore(now: number)
	for team = 1, 2 do
		local value = tostring(UiKit.get(if team == 1 then "RedScore" else "BlueScore") or 0)
		if scoreLabels[team].Text ~= value then
			scoreLabels[team].Text = value
		end
	end
	local phase = UiKit.get("Phase")
	local left = (UiKit.get("EndsAt") or now) - now
	local clock = UiKit.clock(left)
	if clockLabel.Text ~= clock then
		clockLabel.Text = clock
	end
	local gold = phase == "Finale"
	clockLabel.TextColor3 = if gold then Color3.fromRGB(56, 32, 6) else C.light
	clockPaint.Color = if gold then ColorSequence.new(C.brassUp, C.brass) else ColorSequence.new(C.navyUp, C.navy)
	local whole = math.ceil(left)
	if gold and whole ~= lastTick and whole <= 10 and whole > 0 then
		UiKit.pop(clockPlate, 1.12)
	end
	lastTick = whole
	updateCount(left, gold)
	local golden = UiKit.get("GoldenRoom") or ""

	for id, chip in rooms do
		local owner, progress, locked = UiKit.room(id)
		if owner ~= chip.owner then
			if chip.owner >= 0 and owner ~= 0 then
				UiKit.pop(chip.box, 1.2)
			end
			chip.owner = owner
			UiKit.setMark(chip.mark, owner)
		end
		if progress ~= chip.progress then
			chip.progress = progress
			local side = if progress < 0 then 1 elseif progress > 0 then 2 else 0
			local colors = UiKit.teamColors(side)
			chip.paint.Color = ColorSequence.new(colors.main, colors.down)
			chip.fill.AnchorPoint = V2(if side == 2 then 1 else 0, 0)
			chip.fill.Position = UDim2.fromScale(if side == 2 then 1 else 0, 0)
			UiKit.tween(chip.fill, 0.3, { Size = UDim2.fromScale(math.clamp(math.abs(progress), 0, 1), 1) })
		end
		local gilded = golden == id
		-- one tab at its right end: the padlock while it is locked, else the triple score
		local tab = if locked > 0 then "lock" elseif gilded then "gold" else ""
		if chip.tab ~= tab then
			if tab == "gold" and chip.tab == "" then
				UiKit.pop(chip.box, 1.3)
			end
			chip.tab = tab
			chip.gold.Visible = tab == "gold"
			chip.lock.Visible = tab == "lock"
			chip.name.Size = UDim2.new(1, if tab == "lock" then -65 elseif tab == "gold" then -54 else -28, 1, -1)
			chip.name.Text = if tab == "" then Ui.RoomNames[id] else Ui.RoomShort[id]
		end
		if tab == "lock" then
			chip.wait.Text = tostring(math.ceil(locked))
		end
		chip.edge.Color = if gilded then C.brassUp else UiKit.teamColors(owner).up
		chip.edge.Transparency = if gilded then 0 else 0.4
		chip.edge.Thickness = if gilded then 2.5 else 1.25
	end

	local line, color = statusText()
	-- one thing at a time under the score
	local special = updateSurprise(now)
	status.holder.Visible = line ~= nil and not special and not count.box.Visible and not ctx.Feed.busy()
	if line and status.label.Text ~= line then
		status.label.Text = line
		status.stripe.BackgroundColor3 = color
	end
end

-- Own plane ---------------------------------------------------------------------------------------------------

local healthBar: UiKit.Bar
local boostBar: UiKit.Bar
local healthLabel: any
local lost: any -- what the last hits took, running out
local shownShare = 1
local gauge: any
local specialBox: any
local speedBox: { box: any, bar: any, notch: any, number: any, key: any }
local specialView: UiKit.View?
local specialName: any
local specialKey: any
local pips: { any } = {}
local shownSpecial = "none"
local glow: { any } = {}
local down: { card: any, dealt: any, by: any, mark: any, time: any, from: any, ring: any }

local function buildOwn(root: any)
	gauge = group({ Name = "Gauges", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(280, 44) }, root)
	local plate = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, gauge, 10, 0.3, 0.5)
	healthLabel = text("100", { Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(48, 43) }, plate.body, "number", 26, C.light, "Center")
	healthBar = UiKit.bar({ Position = UDim2.fromOffset(60, 9), Size = UDim2.new(1, -72, 0, 13) }, plate.body, C.goodUp, C.good)
	lost = new("Frame", { Name = "Lost", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 236, 214), ZIndex = 0 }, healthBar.gui)
	UiKit.corner(lost)
	boostBar = UiKit.bar({ Position = UDim2.fromOffset(60, 28), Size = UDim2.new(1, -72, 0, 7) }, plate.body, C.brassUp, C.brass)

	-- keyboard and gamepad only; on touch it lives on the button
	specialBox = group({ Name = "Special", AnchorPoint = V2(0, 1), Position = UDim2.new(0.5, 152, 1, -18), Size = UDim2.fromOffset(176, 58) }, root)
	local box = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, specialBox, 10, 0.3, 0.5)
	local view = UiKit.view({ Name = "Model", Position = UDim2.fromOffset(4, 1), Size = UDim2.fromOffset(56, 56) }, nil, { yaw = 215, tilt = 16, margin = 1.04 }, box.body)
	specialView = view
	specialName = text("", { Position = UDim2.fromOffset(64, 5), Size = UDim2.new(1, -96, 0, 26) }, box.body, "head", 18)
	specialKey = UiKit.key("F", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.fromOffset(24, 24) }, box.body)
	local row = group({ Position = UDim2.fromOffset(64, 36), Size = UDim2.new(1, -70, 0, 12) }, box.body)
	UiKit.list(row, true, 5)
	for i = 1, 6 do
		local pip = new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(12, 10), BackgroundColor3 = C.brass, Visible = false }, row)
		UiKit.corner(pip, 3)
		pips[i] = pip
	end

	-- how fast you fly, and where the lever stands: on touch the lever is on screen already
	local left = group({ Name = "Speed", AnchorPoint = V2(1, 1), Position = UDim2.new(0.5, -152, 1, -18), Size = UDim2.fromOffset(176, 58) }, root)
	local plate2 = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, left, 10, 0.3, 0.5)
	text("SPEED", { Position = UDim2.fromOffset(12, 5), Size = UDim2.fromOffset(60, 26) }, plate2.body, "head", 18)
	local track = UiKit.bar({ Position = UDim2.fromOffset(12, 37), Size = UDim2.new(1, -24, 0, 10) }, plate2.body, C.brassUp, C.brass)
	local notch = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 20), BackgroundColor3 = C.light, ZIndex = 6 }, new("Frame", { Name = "Notches", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 37), Size = UDim2.new(1, -24, 0, 10) }, plate2.body))
	UiKit.corner(notch, 3)
	UiKit.stroke(notch, C.ink, 1.25, 0.3)
	speedBox = {
		box = left,
		bar = track,
		notch = notch,
		number = text("", { Position = UDim2.fromOffset(70, 5), Size = UDim2.fromOffset(34, 26) }, plate2.body, "number", 20, C.brassUp, "Center"),
		key = UiKit.key("W  S", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.fromOffset(62, 24) }, plate2.body),
	}

	down = {} :: any
	local card = UiKit.plate({ Name = "Down", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -78), Size = UDim2.fromOffset(400, 104), Visible = false }, root, 12, 0.08, 1)
	down.card = card.holder
	UiKit.stripes({ Position = UDim2.fromOffset(16, 16), Size = UDim2.new(0, 14, 1, -32) }, card.body, true)
	text("SHOT DOWN BY", { Position = UDim2.fromOffset(46, 12), Size = UDim2.fromOffset(220, 20) }, card.body, "body", Ui.Text.tiny, C.mute)
	down.mark = UiKit.mark(1, 18, { Position = UDim2.fromOffset(47, 41) }, card.body)
	down.by = text("", { Position = UDim2.fromOffset(74, 32), Size = UDim2.fromOffset(222, 36), TextTruncate = Enum.TextTruncate.AtEnd }, card.body, "display", 28)
	down.dealt = text("", { Position = UDim2.fromOffset(46, 68), Size = UDim2.fromOffset(250, 22) }, card.body, "body", 16, C.brassUp)
	down.from = text("", { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 46, 1, -11), Size = UDim2.fromOffset(250, 22) }, card.body, "body", 15, C.mute)
	local dial = new("Frame", { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(74, 74), BackgroundColor3 = Color3.new(1, 1, 1) }, card.body)
	UiKit.corner(dial)
	UiKit.gradient(dial, C.brassUp, C.brass)
	UiKit.stroke(dial, C.brassDown, 3)
	down.ring = dial
	down.time = text("3", { Size = UDim2.new(1, 0, 1, -3) }, dial, "display", 44, C.paperInk, "Center")
end

local function buildGlow(root: any)
	-- soft red edges when badly hurt: steady, never flashing
	for i, spec in { { 0, 0, 0.12, 1, 0 }, { 0.88, 0, 0.12, 1, 180 }, { 0, 0, 1, 0.12, 90 }, { 0, 0.86, 1, 0.14, 270 } } do
		local edge = new("Frame", {
			Name = "Hurt",
			Position = UDim2.fromScale(spec[1], spec[2]),
			Size = UDim2.fromScale(spec[3], spec[4]),
			BackgroundColor3 = Ui.Team[1].main,
			Visible = false,
			ZIndex = -5,
		}, root)
		UiKit.fade(edge, 0.55, 1, spec[5] :: number)
		glow[i] = edge
	end
end

local downAt: Vector3? = nil

local function launchRoom(team: number): string
	local owners: { [string]: number } = {}
	for _, room in Layout.Rooms do
		owners[room.id] = (UiKit.room(room.id))
	end
	return RoomRules.launchRoom(team, downAt, owners, UiKit.get(if team == 1 then "RedHome" else "BlueHome") or "")
end

local function updateOwn(now: number)
	local n = UiKit.mySlot()
	local slot = UiKit.slot(n)
	local pilot = ctx.Pilot
	local alive = slot ~= nil and slot:GetAttribute("Alive") == true
	gauge.Visible = alive
	local touch = UiKit.device() == "touch"
	specialBox.Visible = alive and not touch
	speedBox.box.Visible = alive and not touch
	local hurt = false
	if slot and alive then
		local health, most = slot:GetAttribute("Health") or 0, slot:GetAttribute("MaxHealth") or 100
		local share = health / math.max(most, 1)
		hurt = share < Combat.HitFeedback.lowHealth
		local label = tostring(math.ceil(health))
		if healthLabel.Text ~= label then
			local fresh = healthLabel.Text == ""
			healthLabel.Text = label
			if share < shownShare and not fresh then
				healthBar.set(share, true)
				UiKit.tween(lost, Ui.Time.drain, { Size = UDim2.fromScale(share, 1) }, "Quad", "In")
				UiKit.pop(gauge, 1.12)
			else
				healthBar.set(share, fresh)
				UiKit.tween(lost, 0.01, { Size = UDim2.fromScale(share, 1) })
			end
			shownShare = share
			healthBar.color(if hurt then Color3.fromRGB(255, 146, 116) else C.goodUp, if hurt then Ui.Team[1].main else C.good)
			healthLabel.TextColor3 = if hurt then Color3.fromRGB(255, 160, 140) else C.light
		end
		if pilot.state then
			boostBar.set(pilot.state.boost, true)
			boostBar.color(if pilot.state.boosting then C.light else C.brassUp, C.brass)
			if not touch then
				local stats, H = pilot.stats(), Flight.Handling
				local slow, fast = stats.speed * H.slow, stats.boostSpeed
				local lever = ctx.Input.throttle()
				local want = stats.speed * (if lever < 0 then 1 + lever * (1 - H.slow) else 1 + lever * (H.fast - 1))
				speedBox.bar.set(math.clamp((pilot.state.speed - slow * 0.75) / (fast - slow * 0.75), 0, 1), true)
				speedBox.notch.Position = UDim2.fromScale(math.clamp((want - slow * 0.75) / (fast - slow * 0.75), 0, 1), 0.5)
				speedBox.number.Text = tostring(math.floor(pilot.state.speed + 0.5))
				speedBox.key.Label.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).speed
			end
		end
	end
	for _, edge in glow do
		edge.Visible = hurt
	end

	if slot and not touch then
		local special, ammo = slot:GetAttribute("Special") or "", slot:GetAttribute("SpecialAmmo") or 0
		if special ~= shownSpecial then
			shownSpecial = special
			local def = Ui.Special[special]
			specialName.Text = if def then def.short else "LOADING"
			specialName.TextColor3 = if def then C.light else C.mute
			if specialView then
				specialView.set(if def then UiKit.pickup(special) else nil)
			end
			if def then
				UiKit.pop(specialBox, 1.12)
			end
		end
		for i, pip in pips do
			pip.Visible = i <= ammo
		end
		specialKey.Visible = special ~= ""
		specialKey.Label.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).special
	end

	local waiting = slot ~= nil and not alive and (slot:GetAttribute("RespawnAt") or 0) > now and UiKit.get("Phase") ~= "Results"
	down.card.Visible = waiting
	if slot and waiting then
		local left = math.ceil(slot:GetAttribute("RespawnAt") - now)
		if down.time.Text ~= tostring(left) then
			down.time.Text = tostring(left)
			UiKit.pop(down.ring, 1.1)
		end
		local room = launchRoom(slot:GetAttribute("Team") or 1)
		down.from.Text = `Launching from: {Ui.RoomNames[room] or room}`
	end
end

-- Marks on the world ---------------------------------------------------------------------------------------------

local reticle: any
local reticleRing: any
local hitMark: any
local hitUntil, downUntil = 0, 0
local lead: any
local bracket: any
local lockLabel: any
local target: { box: any, name: any, bar: UiKit.Bar }
type NameTag = { box: any, mark: any, label: any, bot: any, wing: any, slot: number }
local names: { NameTag } = {}
type Pointer = { box: any, plate: any, arrow: any, mark: any, lock: any, label: any, color: Color3? }
local pointers: { [string]: Pointer } = {}
type Arc = { box: any, bars: { any }, from: Vector3, born: number }
local arcs: { Arc } = {}
-- one running total for each plane you are hitting
type Tally = { label: any, slot: number, pos: Vector3, born: number }
local tallies: { Tally } = {}
local lockSlot, lockSince, lockSeen = 0, 0, 0

local function buildMarks(root: any)
	reticle = group({ Name = "Reticle", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(46, 46) }, root)
	local ring = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, reticle)
	UiKit.corner(ring)
	reticleRing = UiKit.stroke(ring, C.light, 2, 0.15)
	local dot = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = C.light }, reticle)
	UiKit.corner(dot)
	UiKit.stroke(dot, C.ink, 1, 0.4)
	hitMark = group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(46, 46), Visible = false }, reticle)
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local bar = new("Frame", {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * 21, 0.5, math.sin(a) * 21),
			Size = UDim2.fromOffset(15, 4),
			Rotation = 45 + i * 90,
			BackgroundColor3 = C.light,
		}, hitMark)
		UiKit.corner(bar)
		UiKit.stroke(bar, C.ink, 1, 0.4)
	end

	lead = group({ Name = "Lead", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(18, 18), Visible = false }, root)
	local core = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = C.brassUp }, lead)
	UiKit.corner(core, 2)
	UiKit.stroke(core, C.ink, 2, 0.2)

	bracket = group({ Name = "Lock", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(74, 74), Visible = false }, root)
	for i = 0, 3 do
		local corner = group({ Size = UDim2.fromScale(1, 1), Rotation = i * 90 }, bracket)
		new("Frame", { Size = UDim2.fromOffset(20, 4), BackgroundColor3 = C.warn }, corner)
		new("Frame", { Size = UDim2.fromOffset(4, 20), BackgroundColor3 = C.warn }, corner)
	end

	lockLabel = text("LOCKED", { Name = "LockLabel", AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(150, 22), Visible = false }, root, "display", 19, C.brassUp, "Center")
	UiKit.outline(lockLabel, 2)

	local box = group({ Name = "Target", AnchorPoint = V2(0.5, 1), Size = UDim2.fromOffset(120, 30), Visible = false }, root)
	target = {
		box = box,
		name = text("", { Size = UDim2.new(1, 0, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, box, "body", 15, C.light, "Center"),
		bar = UiKit.bar({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(74, 7) }, box, C.goodUp, C.good),
	}
	UiKit.outline(target.name)

	for i = 1, 11 do
		local tag = group({ Name = "Name", AnchorPoint = V2(0.5, 1), Size = UDim2.fromOffset(220, 20), Visible = false, ZIndex = -2 }, root)
		UiKit.list(tag, true, 5, "Center", "Center")
		local mark = UiKit.mark(1, 11, { LayoutOrder = 1 }, tag)
		local label = text("", { LayoutOrder = 2, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X }, tag, "body", 14)
		UiKit.outline(label)
		-- bots are always labelled: we never pretend one is a person
		local bot = new("Frame", { LayoutOrder = 3, Size = UDim2.fromOffset(32, 18), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25 }, tag)
		UiKit.corner(bot, 4)
		text("BOT", { Size = UDim2.fromScale(1, 1) }, bot, "head", 14, C.mute, "Center")
		local wing = new("Frame", { LayoutOrder = 0, Size = UDim2.fromOffset(44, 18), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false }, tag)
		UiKit.corner(wing, 5)
		UiKit.gradient(wing, C.brassUp, C.brass)
		UiKit.stroke(wing, C.ink, 1.25, 0.4)
		text("WING", { Size = UDim2.new(1, 0, 1, -1) }, wing, "head", 14, GOLD_INK, "Center")
		names[i] = { box = tag, mark = mark, label = label, bot = bot, wing = wing, slot = 0 }
	end

	for i = 1, 4 do
		local arc = group({ Name = "Hit", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300), Visible = false }, root)
		local bars: { any } = {}
		for k = -3, 3 do
			local a = math.rad(k * 7 - 90)
			local bar = new("Frame", {
				AnchorPoint = V2(0.5, 0.5),
				Position = UDim2.new(0.5, math.cos(a) * 146, 0.5, math.sin(a) * 146),
				Size = UDim2.fromOffset(20, 13 - math.abs(k) * 3),
				Rotation = k * 7,
				BackgroundColor3 = Ui.Team[1].up,
			}, arc)
			UiKit.corner(bar, 3)
			table.insert(bars, bar)
		end
		arcs[i] = { box = arc, bars = bars, from = Vector3.zero, born = -9 }
	end
	for i = 1, 4 do
		local label = text("", { Name = "Damage", AnchorPoint = V2(0, 0.5), Size = UDim2.fromOffset(90, 40), Visible = false }, root, "display", 24, C.light)
		UiKit.outline(label, 2.5, C.ink, 0.1)
		tallies[i] = { label = label, slot = 0, pos = Vector3.zero, born = -9 }
	end
end

local function pointer(key: string): Pointer
	local found = pointers[key]
	if found then
		return found
	end
	local box = group({ Name = "Pointer", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(96, 60), Visible = false }, marks.root)
	local plate = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = C.ink, BackgroundTransparency = 0.35 }, box)
	UiKit.corner(plate)
	local mark = UiKit.mark(0, 16, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, plate)
	local lock = UiKit.padlock(19, C.light, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Visible = false }, plate)
	local arrow = group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(62, 62) }, box)
	UiKit.chevron(20, C.light, { Name = "Head", AnchorPoint = V2(1, 0.5), Position = UDim2.fromScale(1, 0.5) }, arrow)
	local label = text("", { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 20), Size = UDim2.fromOffset(142, 18) }, box, "body", 14, C.light, "Center")
	UiKit.outline(label)
	local made: Pointer = { box = box, plate = plate, arrow = arrow, mark = mark, lock = lock, label = label }
	pointers[key] = made
	return made
end

local used: { [string]: boolean } = {}
local cam: CFrame, fov: number, size: Vector2, scale: number = CFrame.new(), 70, V2(1280, 720), 1

-- Points at a world position: a tag on it when it is on screen, an arrow at the edge when not
-- `locked`: a padlock in place of the team's shape
local function point(key: string, at: Vector3, team: number, label: string, color: Color3, onlyOff: boolean?, locked: boolean?)
	local x, y, front = UiKit.project(cam, fov, size, at)
	local w, h = size.X, size.Y
	local inset = H.arrowInset * scale
	local on = front and x > inset and x < w - inset and y > inset and y < h - inset
	if on and onlyOff then
		return
	end
	local p = pointer(key)
	used[key] = true
	p.box.Visible = true
	if not on then
		-- behind the camera everything is mirrored, and "behind" always points down
		local dx: number = if front then x - w / 2 else w / 2 - x
		local dy: number = if front then y - h / 2 else math.abs(y - h / 2)
		if math.abs(dx) < 1 and math.abs(dy) < 1 then
			dy = 1
		end
		-- keep out of the score at the top and off the thumbs at the bottom
		local touch = UiKit.device() == "touch"
		local hx, hTop = w / 2 - inset, h / 2 - math.max(inset, 150 * scale)
		local hBottom = math.max(h / 2 - (if touch then 250 * scale else inset * 1.6), 8)
		local k = math.min(hx / math.max(math.abs(dx), 0.01), (if dy < 0 then hTop else hBottom) / math.max(math.abs(dy), 0.01))
		x, y = w / 2 + dx * k, h / 2 + dy * k - (if touch then 24 * scale else 0)
		p.arrow.Rotation = math.deg(math.atan2(dy, dx))
	end
	p.arrow.Visible = not on
	p.box.Position = UDim2.fromOffset(x / scale, y / scale)
	p.label.Text = label
	p.lock.Visible = locked == true
	p.mark.Visible = not locked
	if p.color ~= color then
		p.color = color
		UiKit.paintChevron(p.arrow.Head, color)
	end
	if p.mark:GetAttribute("Team") ~= team then
		p.mark:SetAttribute("Team", team)
		UiKit.setMark(p.mark, team)
	end
end

local function meters(studs: number): string
	return `{math.max(1, math.floor(studs / 40 + 0.5))} m`
end

local function pointAll(me: Vector3, myTeam: number, now: number)
	table.clear(used)
	-- the two nearest switches that are not fully ours
	local found: { { id: string, d: number, at: Vector3, owner: number, locked: number } } = {}
	local golden = UiKit.get("GoldenRoom") or ""
	for _, switch in Layout.Switches do
		local owner, progress, locked = UiKit.room(switch.room)
		if switch.room == golden then
			local d = (switch.cf.Position - me).Magnitude
			point("gold", switch.cf.Position, owner, `{string.upper(Ui.RoomNames[golden])} x3  {if locked > 0 then tostring(math.ceil(locked)) else meters(d)}`, C.brassUp, d < 60, locked > 0)
			local p = pointers.gold
			if p then
				p.plate.BackgroundColor3, p.plate.BackgroundTransparency = C.brass, 0
				p.label.TextColor3 = C.brassUp
			end
		elseif owner ~= myTeam or math.abs(progress) < 1 then
			table.insert(found, { id = switch.room, d = (switch.cf.Position - me).Magnitude, at = switch.cf.Position, owner = owner, locked = locked })
		end
	end
	table.sort(found, function(a: any, b: any)
		if (a.locked > 0) ~= (b.locked > 0) then
			return b.locked > 0 -- one you can take comes first
		end
		return a.d < b.d
	end)
	for i = 1, math.min(2, #found) do
		local f = found[i]
		local far = if f.locked > 0 then tostring(math.ceil(f.locked)) else meters(f.d)
		point("switch" .. i, f.at, f.owner, `{Ui.RoomNames[f.id]} {far}`, UiKit.teamColors(f.owner).up, f.d < 90, f.locked > 0)
	end

	local mine = UiKit.slot(UiKit.mySlot())
	local foe: number?, foeAt, foeNear = nil, Vector3.zero, 160
	for n = 1, 12 do
		local slot = UiKit.slot(n)
		if slot and slot ~= mine and slot:GetAttribute("Alive") then
			local cf = ctx.RemotePlanes.pose(n)
			if cf then
				local team = slot:GetAttribute("Team") or 0
				local d = (cf.Position - me).Magnitude
				if slot:GetAttribute("Special") == "firework" then
					point("prize", cf.Position, team, "FIREWORK", C.brassUp)
				elseif UiKit.isMate(n) then
					point("mate" .. n, cf.Position, team, tostring(slot:GetAttribute("Name")), C.brassUp, true)
				elseif team ~= myTeam and d < foeNear and not slot:GetAttribute("Protected") then
					foe, foeAt, foeNear = n, cf.Position, d
				end
			end
		end
	end
	if foe and mine and mine:GetAttribute("Alive") then
		point("foe", foeAt, 3 - myTeam, "", UiKit.teamColors(3 - myTeam).up, true)
	end

	local prize, opens = Hud.prize(now)
	if prize then
		local at = TrainPath.prize(now - (UiKit.state.Train:GetAttribute("StartedAt") or now))
		local open = opens <= 0
		point("train", at, 0, if open then "TAKE THE FIREWORK" else `OPENS IN {math.ceil(opens)}`, C.brassUp, false, not open)
		local p = pointers.train
		if p and p.box:GetAttribute("Open") ~= open then
			p.box:SetAttribute("Open", open)
			p.plate.BackgroundColor3, p.plate.BackgroundTransparency = if open then C.brass else C.ink, if open then 0 else 0.35
			p.label.TextColor3 = C.brassUp
			if open then
				UiKit.pop(p.box, 1.5)
			end
		end
	end
	for key, p in pointers do
		if not used[key] then
			p.box.Visible = false
		end
	end
end

local function updateMarks(now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	cam, fov, size, scale = camera.CFrame, camera.FieldOfView, UiKit.viewport(), marks.scale
	local n = UiKit.mySlot()
	local slot = UiKit.slot(n)
	local mine = if n and slot and slot:GetAttribute("Alive") then ctx.RemotePlanes.pose(n) else nil
	local myTeam = UiKit.teamOf(n)
	local contrast = ctx.Settings.get("HighContrast")

	reticle.Visible = mine ~= nil
	local best: number?, bestDot, bestLead = nil, math.cos(math.rad(H.leadCone)), Vector3.zero
	if mine then
		local ahead = mine.Position + mine.LookVector * (ctx.CameraRig.targetDistance() :: number)
		local x, y, front = UiKit.project(cam, fov, size, ahead)
		reticle.Visible = front
		reticle.Position = UDim2.fromOffset(x / scale, y / scale)
	end
	local shot = Combat.Weapons[Combat.Primary].speed

	local tag = 1
	local eye = cam.Position
	for i = 1, 12 do
		local other = UiKit.slot(i)
		if i ~= n and other and other:GetAttribute("Alive") then
			local cf, speed = ctx.RemotePlanes.pose(i)
			if cf then
				local team = other:GetAttribute("Team") or 0
				local from = if mine then mine.Position else eye
				local d = (cf.Position - from).Magnitude
				local friend = team == myTeam
				local x, y, front = UiKit.project(cam, fov, size, cf.Position + Vector3.new(0, 4.5, 0))
				local mate = friend and UiKit.isMate(i)
				local near = mate or d < (if friend then H.friendRange else H.markRange)
				local seen = front and near and x > 0 and x < size.X and y > 0 and y < size.Y
				if seen and not friend then
					seen = ctx.RemotePlanes.sees(i)
				end
				if mine and seen and not friend and d < H.leadRange and not other:GetAttribute("Protected") then
					local at = cf.Position + cf.LookVector * (speed or 0) * (d / shot)
					local dot = mine.LookVector:Dot((at - mine.Position).Unit)
					if dot > bestDot then
						best, bestDot, bestLead = i, dot, at
					end
				end
				local t = names[tag]
				if seen and t then
					tag += 1
					t.box.Visible = true
					t.box.Position = UDim2.fromOffset(x / scale, y / scale)
					if t.slot ~= i or t.box:GetAttribute("Team") ~= team or t.box:GetAttribute("Contrast") ~= contrast then
						t.slot = i
						t.box:SetAttribute("Team", team)
						t.box:SetAttribute("Contrast", contrast)
						UiKit.setMark(t.mark, team)
						t.label.TextColor3 = if contrast then UiKit.teamColors(team).up else UiKit.teamColors(team).up:Lerp(Color3.new(1, 1, 1), 0.55)
						t.label.TextSize = if contrast then 18 else 14
						t.mark.Size = if contrast then UDim2.fromOffset(16, 16) else UDim2.fromOffset(11, 11)
					end
					local name, bot = UiKit.nameOf(i)
					t.label.Text = name
					t.bot.Visible = bot
					t.wing.Visible = mate
				end
			end
		end
	end
	for i = tag, #names do
		names[i].box.Visible = false
	end

	lead.Visible = best ~= nil
	target.box.Visible = best ~= nil
	local onTarget = false
	if best and mine then
		local x, y = UiKit.project(cam, fov, size, bestLead)
		lead.Position = UDim2.fromOffset(x / scale, y / scale)
		onTarget = bestDot > math.cos(math.rad(3))
		local other = UiKit.slot(best)
		local cf = ctx.RemotePlanes.pose(best)
		local px, py = UiKit.project(cam, fov, size, cf.Position)
		-- the name is already over the plane: only the health goes under it
		target.box.Position = UDim2.fromOffset(px / scale, py / scale + 62)
		target.name.Text = ""
		if other then
			target.bar.set((other:GetAttribute("Health") or 0) / math.max(other:GetAttribute("MaxHealth") or 100, 1), true)
		end
	end
	reticleRing.Color = if onTarget then C.brassUp else C.light
	reticleRing.Thickness = if onTarget or contrast then 3.5 else 2

	-- rocket lock: hold the enemy inside the cone
	local L = Combat.Lock
	local wants = slot ~= nil and slot:GetAttribute("Special") == "rocket"
	if wants and best and bestDot > math.cos(math.rad(L.cone)) then
		if lockSlot ~= best then
			lockSlot, lockSince = best, now
		end
		lockSeen = now
	elseif not wants or now - lockSeen > L.keep then
		lockSlot = 0
	end
	local held: number = ctx.Lock.slot
	if held ~= 0 then -- the LOCK button: it holds whoever it was pressed on, and a missile knows them already
		lockSlot, lockSince, lockSeen = held, math.min(ctx.Lock.since, now), now
	end
	bracket.Visible = lockSlot ~= 0
	local ready: number = if mine then ctx.Lock.ready() else 0
	lockLabel.Visible = false
	if held ~= 0 or ready ~= 0 then
		local cf = ctx.RemotePlanes.pose(if held ~= 0 then held else ready)
		if cf then
			local x, y, front = UiKit.project(cam, fov, size, cf.Position)
			lockLabel.Visible = front
			lockLabel.Position = UDim2.fromOffset(x / scale, y / scale + 68)
			lockLabel.Text = if held ~= 0 then "LOCKED" elseif UiKit.device() == "touch" then "LOCK" else `[{(if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).lock}] LOCK`
			lockLabel.TextColor3 = if held ~= 0 then C.brassUp else C.light
		end
	end
	if held ~= 0 and ctx.Lock.waiting then -- the missile goes as soon as the nose is near them
		lockLabel.Visible = true
		lockLabel.Position = UDim2.new(0.5, 0, 0.5, 40)
		lockLabel.Text = "TURN TO THEM"
	end
	for _, side in bracket:GetChildren() do
		for _, bar in side:GetChildren() do
			(bar :: any).BackgroundColor3 = if held ~= 0 then C.brassUp else C.warn
		end
	end
	if lockSlot ~= 0 then
		local cf = ctx.RemotePlanes.pose(lockSlot)
		if cf then
			local x, y, front = UiKit.project(cam, fov, size, cf.Position)
			local k = math.clamp((now - lockSince) / L.time, 0, 1)
			bracket.Visible = front
			bracket.Position = UDim2.fromOffset(x / scale, y / scale)
			bracket.Size = UDim2.fromOffset(120 - 50 * k, 120 - 50 * k)
			bracket.Rotation = 45 * (1 - k)
		else
			lockSlot = 0
		end
	end

	-- your hits: white, and gold and bigger for a plane that went down
	local won = now < downUntil
	hitMark.Visible = won or now < hitUntil
	hitMark.Size = if won then UDim2.fromOffset(74, 74) else UDim2.fromOffset(46, 46)
	for _, bar in hitMark:GetChildren() do
		if bar:IsA("Frame") then
			local a = math.rad(bar.Rotation)
			local out = if won then 34 else 21
			bar.Position = UDim2.new(0.5, math.cos(a) * out, 0.5, math.sin(a) * out)
			bar.Size = if won then UDim2.fromOffset(24, 6) else UDim2.fromOffset(15, 4)
			bar.BackgroundColor3 = if won then C.brassUp else C.light
		end
	end

	for _, arc in arcs do
		local age = now - arc.born
		local live = age < Ui.Time.hitArc
		arc.box.Visible = live
		if live then
			local rel = cam:PointToObjectSpace(arc.from)
			arc.box.Rotation = math.deg(math.atan2(rel.X, -rel.Z))
			for _, bar in arc.bars do
				bar.BackgroundTransparency = age / Ui.Time.hitArc
			end
		end
	end
	for _, tally in tallies do
		local age = now - tally.born
		local live = age < Flight.HitMark.reset
		tally.label.Visible = live
		if live then
			local cf = ctx.RemotePlanes.pose(tally.slot)
			tally.pos = if cf then cf.Position else tally.pos
			local x, y, front = UiKit.project(cam, fov, size, tally.pos)
			tally.label.Visible = front
			tally.label.Position = UDim2.fromOffset(x / scale + 34, y / scale + 6)
			tally.label.TextTransparency = math.max(0, age - 0.7) / 0.3
			tally.label.UIStroke.Transparency = 0.1 + 0.9 * tally.label.TextTransparency
		end
	end

	pointAll(if mine then mine.Position else eye, myTeam, now)
end

-- Your shot has landed: a white cross on the aim, and one number per plane that grows while you stay on it
function Hud.hit(slot: number, _damage: number, total: number, streak: number)
	local now = UiKit.now()
	hitUntil = now + Combat.HitFeedback.markerTime
	if now >= downUntil then
		UiKit.pop(hitMark, 1.35)
	end
	if not Combat.HitFeedback.numbers then
		return
	end
	local mine = tallies[1]
	for _, tally in tallies do
		if tally.slot == slot then
			mine = tally
			break
		elseif tally.born < mine.born then
			mine = tally
		end
	end
	mine.slot, mine.born = slot, now
	local heat = math.clamp((streak - 1) / 7, 0, 1)
	mine.label.Text = tostring(math.floor(total + 0.5))
	mine.label.TextSize = 23 + 11 * heat
	mine.label.TextColor3 = if heat < 0.5 then C.light:Lerp(C.brassUp, heat * 2) else C.brassUp:Lerp(C.warn, heat * 2 - 1)
	UiKit.pop(mine.label, 1.3 + 0.2 * heat)
end

function Hud.lockTarget(): number?
	return if lockSlot ~= 0 and UiKit.now() - lockSince >= Combat.Lock.time then lockSlot else nil
end

-- Rocket on your tail --------------------------------------------------------------------------------------------

local warning: { box: any, arrow: any, key: any }
local rockets: { [any]: { by: number, born: number } } = {}

local function buildWarning(root: any)
	-- under the aim, where nothing else ever sits: the lines above it can wait, this cannot
	local box = group({ Name = "Rocket", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 58), Size = UDim2.fromOffset(250, 50), Visible = false }, root)
	UiKit.shadow(box, 10, 0.7)
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, box)
	UiKit.corner(body, 10)
	UiKit.gradient(body, Color3.fromRGB(255, 150, 70), Color3.fromRGB(216, 66, 40))
	UiKit.stroke(body, Color3.fromRGB(255, 220, 180), 1.5, 0.2)
	local arrow = group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0, 28, 0.5, 0), Size = UDim2.fromOffset(30, 30) }, body)
	UiKit.chevron(30, C.light, {}, arrow)
	text("ROCKET! ROLL", { Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -120, 1, -2) }, body, "display", 25, C.light)
	local key = UiKit.key("Q  E", { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(54, 28) }, body)
	warning = { box = box, arrow = arrow, key = key }
end

-- LOCKED 5: you flew a ring that is not open yet. A shake of the head, no more
local BLOCKED_TIME = 1.1
local function buildBlocked(root: any)
	local plate = UiKit.plate({ Name = "Blocked", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 62), Size = UDim2.fromOffset(136, 38), Visible = false }, root, 9, 0.08, 0.6)
	UiKit.padlock(20, C.brassUp, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0) }, plate.body)
	blocked = {
		box = plate.holder,
		wait = text("", { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -46, 1, -2) }, plate.body, "display", 21, C.light, "Center"),
		room = "",
		born = -9,
	}
end

local function updateBlocked(now: number)
	local age = now - blocked.born
	local _, _, locked = UiKit.room(blocked.room)
	local chip = rooms[blocked.room]
	local on = age < BLOCKED_TIME and locked > 0
	-- three quick swings that die out, on the plate and on its chip
	local swing = if on and not ctx.Settings.get("ReduceShake") then math.sin(age * 44) * 7 * math.max(0, 1 - age / 0.42) else 0
	if chip then
		chip.box.Position = UDim2.fromOffset(chip.x + swing, 60)
	end
	blocked.box.Visible = on and not warning.box.Visible
	if on then
		blocked.wait.Text = `LOCKED {math.ceil(locked)}`
		blocked.box.Position = UDim2.new(0.5, swing, 0.5, 62)
	end
end

function Hud.rocketComing(): boolean
	return next(rockets) ~= nil
end

local function updateWarning(now: number)
	local side = 0
	for id, rocket in rockets do
		if now - rocket.born > 3.3 then
			rockets[id] = nil
		else
			local cf = ctx.RemotePlanes.pose(rocket.by)
			if cf then
				side = cam:PointToObjectSpace(cf.Position).X
			end
		end
	end
	local on = next(rockets) ~= nil and ctx.Pilot.alive()
	warning.box.Visible = on
	if on then
		warning.arrow.Rotation = if side < 0 then 180 else 0
		local touch = UiKit.device() == "touch"
		warning.key.Visible = not touch
		warning.key.Label.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).roll
	end
end

-- Parts earned: "+4", small, beside the gauges -----------------------------------------------------------------------

local gains: any
local gainOrder = 0
local function gain(amount: number)
	gainOrder += 1
	local box = group({ LayoutOrder = -gainOrder, Size = UDim2.fromOffset(90, 26) }, gains)
	local price = UiKit.price("+" .. math.floor(amount), 22, C.brassUp, { Size = UDim2.fromScale(1, 1) }, box, "End")
	UiKit.outline(price.Label, 2, C.ink, 0.1)
	UiKit.pop(box, 1.3)
	task.delay(1.8, function()
		box:Destroy()
	end)
end

-- Events --------------------------------------------------------------------------------------------------------------

local function onGame(kind: string, data: any)
	if type(data) ~= "table" or data.late then
		return -- late: replayed for someone who just joined
	end
	local me = UiKit.mySlot()
	local now = UiKit.now()
	if kind == "Hit" and me then
		if data.slot == me and data.by and data.by ~= me and data.by ~= 0 then
			local cf = ctx.RemotePlanes.pose(data.by)
			local oldest = arcs[1]
			for _, arc in arcs do
				if arc.born < oldest.born then
					oldest = arc
				end
			end
			oldest.from = if cf then cf.Position else (data.pos or Vector3.zero)
			oldest.born = now
		end
	elseif kind == "Down" and data.slot == me and me then
		downAt = data.pos
		table.clear(rockets)
		local name = UiKit.nameOf(data.by)
		down.by.Text = if name ~= "" and data.by ~= me then name else "The furniture"
		UiKit.setMark(down.mark, UiKit.teamOf(data.by))
		local dealt = math.floor((data.dealt or 0) + 0.5)
		down.dealt.Text = if dealt > 0 then `You took {dealt} off them` else ""
		down.card.Size = UDim2.fromOffset(400, if dealt > 0 then 126 else 104)
	elseif kind == "Down" and data.by == me and me then
		downUntil = now + 0.45
		hitMark.Visible = true
		UiKit.pop(hitMark, 1.6)
	elseif kind == "Shot" and data.weapon == "rocket" and data.target == me and me and data.id ~= nil then
		rockets[data.id] = { by = data.slot, born = now }
	elseif kind == "Blocked" and data.slot == me and rooms[data.room] then
		if blocked.room ~= data.room and rooms[blocked.room] then
			local old = rooms[blocked.room]
			old.box.Position = UDim2.fromOffset(old.x, 60)
		end
		blocked.room, blocked.born = data.room, now
	elseif kind == "ShotEnd" and data.id ~= nil then
		rockets[data.id] = nil
	elseif kind == "Reward" and type(data.amount) == "number" and data.amount > 0 and shown then
		gain(data.amount)
	end
end

function Hud.visible(on: boolean)
	if shown == on then
		return
	end
	shown = on
	hud.show(on)
	marks.show(on)
	if on then
		-- drawn at its own size again after every change of screen
		shownSpecial = "none"
		healthLabel.Text = ""
	end
end

function Hud.isVisible(): boolean
	return shown
end

function Hud.init(context: any)
	ctx = context
	UiKit.start(context)
	marks = UiKit.screen("Marks", 4, true)
	hud = UiKit.screen("Hud", 6)
	buildGlow(marks.root)
	buildMarks(marks.root)
	buildScore(hud.root)
	buildOwn(hud.root)
	buildWarning(hud.root)
	buildBlocked(hud.root)
	gains = group({ Name = "Gains", AnchorPoint = V2(1, 1), Position = UDim2.new(0.5, -152, 1, -20), Size = UDim2.fromOffset(100, 90) }, hud.root)
	UiKit.list(gains, false, 2, "End", "End")
	-- pause, top right: out of the way of both thumbs
	UiKit.button({
		text = "MENU",
		kind = "navy",
		size = 18,
		lip = 3,
		onClick = function()
			ctx.Settings.open()
		end,
		props = { Name = "Menu", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(82, Ui.Touch) },
	}, hud.root)
	hud.show(false)
	marks.show(false)
end

function Hud.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(onGame)
	-- after the camera has moved, so marks never trail behind the planes
	RunService:BindToRenderStep("Hud", 210, function()
		if not shown then
			return
		end
		local now = UiKit.now()
		updateScore(now)
		updateOwn(now)
		updateMarks(now)
		updateWarning(now)
		updateBlocked(now)
	end)
	ctx.Settings.onChange("HighContrast", function()
		for _, chip in rooms do
			chip.owner, chip.progress = -1, 9
		end
		for _, p in pointers do
			p.mark:SetAttribute("Team", nil)
		end
	end)
end

return Hud
