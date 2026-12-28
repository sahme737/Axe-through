--!strict
-- What you see while flying. Two layers: "Marks" sits on the world (reticle, names, arrows), "Hud" inside the safe area
-- (score, rooms, health). It reads MatchState and the drawn planes; it never decides anything.
--   Hud.lockTarget(): number?     the slot a held bottle rocket has locked, for Shots to send with `Special`
--   Hud.visible(on)               Home and Results hide it
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Layout = require(Shared.Layout)
local Match = require(Shared.Config.Match)
local Net = require(Shared.Net)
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
local TrainPath: any = nil

-- Score plate ---------------------------------------------------------------------------------------------

local scoreLabels: { any } = {}
local clockLabel: any
local clockPlate: any
local clockPaint: any
type RoomChip = { box: any, fill: any, paint: any, mark: any, name: any, edge: any, owner: number, progress: number }
local rooms: { [string]: RoomChip } = {}
local status: { holder: any, label: any, stripe: any }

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
		rooms[id] = { box = box, fill = fill, paint = paint, mark = mark, name = name, edge = edge, owner = -1, progress = 9 }
	end

	local tag = UiKit.plate({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(330, 32), Visible = false }, top, 7, 0.12, 0)
	status = {
		holder = tag.holder,
		stripe = new("Frame", { Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = C.brass }, tag.body),
		label = text("", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -20, 1, 0) }, tag.body, "body", 15, C.light, "Center"),
	}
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

local EVENT_TEXT: { [string]: string } = { steam = "KETTLE STEAM", fan = "CEILING FAN", door = "FRONT DOOR" }
local underdog = 0

-- One quiet line under the rooms: the most useful thing right now
local function statusText(): (string?, Color3?)
	local phase, now = UiKit.get("Phase"), UiKit.now()
	if phase == "Warmup" then
		return `Match starts in {math.max(1, math.ceil((UiKit.get("EndsAt") or now) - now))}`, C.brass
	end
	local t = Hud.played()
	if not t then
		return nil
	end
	for _, at in Match.Train.runs do
		local wait = at - t
		if wait > 0 and wait <= Match.Train.warning then
			return `Train in {math.ceil(wait)}. First plane wins the firework`, C.brassUp
		end
	end
	for name, event in Match.RoomEvents :: any do
		local wait = if t < event.first then event.first - t else event.every - (t - event.first) % event.every
		if wait <= event.warning then
			return `{Ui.RoomNames[event.room]}: {string.lower(EVENT_TEXT[name] or name)} in {math.ceil(wait)}`, C.warn
		end
	end
	if underdog ~= 0 then
		local mine = underdog == UiKit.teamOf(UiKit.mySlot())
		return if mine then "Underdog: one pass turns a room" else `{Ui.Team[underdog].name} is the underdog`, UiKit.teamColors(underdog).main
	end
	if phase == "Finale" then
		return "Rooms score double", C.brassUp
	end
	return nil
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

	local red, blue = UiKit.get("RedScore") or 0, UiKit.get("BlueScore") or 0
	local gap = math.abs(red - blue)
	local behind = if red < blue then 1 else 2
	if gap >= Match.Comeback.gap then
		underdog = behind
	elseif gap <= Match.Comeback.clearGap or underdog ~= behind then
		underdog = 0
	end

	local folder = UiKit.state and UiKit.state:FindFirstChild("Rooms")
	for id, chip in rooms do
		local data = folder and folder:FindFirstChild(id)
		if data then
			local owner = data:GetAttribute("Owner") or 0
			local progress = data:GetAttribute("Progress") or 0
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
			local contested = data:GetAttribute("Contested") == true
			chip.edge.Color = if contested then C.brassUp else UiKit.teamColors(owner).up
			chip.edge.Transparency = if contested then 0.25 + 0.25 * math.sin(now * 5) else 0.4
			chip.edge.Thickness = if contested then 2.5 else 1.25
		end
	end

	local line, color = statusText()
	status.holder.Visible = line ~= nil
	if line and status.label.Text ~= line then
		status.label.Text = line
		status.stripe.BackgroundColor3 = color or C.brass
	end
end

-- Own plane ---------------------------------------------------------------------------------------------------

local healthBar: UiKit.Bar
local boostBar: UiKit.Bar
local healthLabel: any
local gauge: any
local specialBox: any
local specialView: UiKit.View?
local specialName: any
local specialKey: any
local pips: { any } = {}
local shownSpecial = "none"
local glow: { any } = {}
local down: { card: any, by: any, mark: any, time: any, from: any, ring: any }

local function buildOwn(root: any)
	gauge = group({ Name = "Gauges", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(280, 44) }, root)
	local plate = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, gauge, 10, 0.3, 0.5)
	healthLabel = text("100", { Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(48, 43) }, plate.body, "number", 26, C.light, "Center")
	healthBar = UiKit.bar({ Position = UDim2.fromOffset(60, 9), Size = UDim2.new(1, -72, 0, 13) }, plate.body, C.goodUp, C.good)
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

	down = {} :: any
	local card = UiKit.plate({ Name = "Down", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -78), Size = UDim2.fromOffset(400, 104), Visible = false }, root, 12, 0.08, 1)
	down.card = card.holder
	UiKit.stripes({ Position = UDim2.fromOffset(16, 16), Size = UDim2.new(0, 14, 1, -32) }, card.body, true)
	text("SHOT DOWN BY", { Position = UDim2.fromOffset(46, 12), Size = UDim2.fromOffset(220, 20) }, card.body, "body", Ui.Text.tiny, C.mute)
	down.mark = UiKit.mark(1, 18, { Position = UDim2.fromOffset(47, 41) }, card.body)
	down.by = text("", { Position = UDim2.fromOffset(74, 32), Size = UDim2.fromOffset(222, 36), TextTruncate = Enum.TextTruncate.AtEnd }, card.body, "display", 28)
	down.from = text("", { Position = UDim2.fromOffset(46, 70), Size = UDim2.fromOffset(250, 22) }, card.body, "body", 15, C.brassUp)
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
		UiKit.fade(edge, 0.55, 1, spec[5])
		glow[i] = edge
	end
end

local downAt: Vector3? = nil

local function launchRoom(team: number): string
	local folder = UiKit.state and UiKit.state:FindFirstChild("Rooms")
	local best: string?, near = nil, math.huge
	for _, room in Layout.Rooms do
		local data = folder and folder:FindFirstChild(room.id)
		if data and data:GetAttribute("Owner") == team then
			local d = if downAt then ((room.min + room.max) / 2 - downAt).Magnitude else 0
			if d < near then
				best, near = room.id, d
			end
		end
	end
	return best or UiKit.get(if team == 1 then "RedHome" else "BlueHome") or ""
end

local function updateOwn(now: number)
	local n = UiKit.mySlot()
	local slot = UiKit.slot(n)
	local pilot = ctx.Pilot
	local alive = slot ~= nil and slot:GetAttribute("Alive") == true
	gauge.Visible = alive
	local touch = UiKit.device() == "touch"
	specialBox.Visible = alive and not touch
	local hurt = false
	if slot and alive then
		local health, most = slot:GetAttribute("Health") or 0, slot:GetAttribute("MaxHealth") or 100
		local share = health / math.max(most, 1)
		hurt = share < Combat.HitFeedback.lowHealth
		local label = tostring(math.ceil(health))
		if healthLabel.Text ~= label then
			healthLabel.Text = label
			healthBar.set(share)
			healthBar.color(if hurt then Color3.fromRGB(255, 146, 116) else C.goodUp, if hurt then Ui.Team[1].main else C.good)
			healthLabel.TextColor3 = if hurt then Color3.fromRGB(255, 160, 140) else C.light
		end
		if pilot.state then
			boostBar.set(pilot.state.boost, true)
			boostBar.color(if pilot.state.boosting then C.light else C.brassUp, C.brass)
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
			specialName.Text = if def then def.short else "NO PICKUP"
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
		specialKey.Label.Text = Ui.Keys[if UiKit.isPad() then "gamepad" else "mouse"].special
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
local hitUntil = 0
local lead: any
local bracket: any
local target: { box: any, name: any, bar: UiKit.Bar }
type NameTag = { box: any, mark: any, label: any, bot: any, slot: number }
local names: { NameTag } = {}
type Pointer = { box: any, arrow: any, mark: any, label: any, color: Color3? }
local pointers: { [string]: Pointer } = {}
type Arc = { box: any, bars: { any }, from: Vector3, born: number }
local arcs: { Arc } = {}
local numbers: { { label: any, pos: Vector3, born: number, drift: number } } = {}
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

	local box = group({ Name = "Target", AnchorPoint = V2(0.5, 1), Size = UDim2.fromOffset(120, 30), Visible = false }, root)
	target = {
		box = box,
		name = text("", { Size = UDim2.new(1, 0, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, box, "body", 15, C.light, "Center"),
		bar = UiKit.bar({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(74, 7) }, box, C.goodUp, C.good),
	}
	UiKit.outline(target.name)

	for i = 1, 11 do
		local tag = group({ Name = "Name", AnchorPoint = V2(0.5, 1), Size = UDim2.fromOffset(150, 20), Visible = false, ZIndex = -2 }, root)
		UiKit.list(tag, true, 5, "Center", "Center")
		local mark = UiKit.mark(1, 11, { LayoutOrder = 1 }, tag)
		local label = text("", { LayoutOrder = 2, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X }, tag, "body", 14)
		UiKit.outline(label)
		-- bots are always labelled: we never pretend one is a person
		local bot = new("Frame", { LayoutOrder = 3, Size = UDim2.fromOffset(30, 15), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25 }, tag)
		UiKit.corner(bot, 4)
		text("BOT", { Size = UDim2.fromScale(1, 1) }, bot, "head", 11, C.mute, "Center")
		names[i] = { box = tag, mark = mark, label = label, bot = bot, slot = 0 }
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
	for i = 1, 8 do
		local label = text("", { Name = "Damage", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(60, 24), Visible = false }, root, "number", 20, C.brassUp, "Center")
		UiKit.outline(label, 2)
		numbers[i] = { label = label, pos = Vector3.zero, born = -9, drift = 0 }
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
	local arrow = group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(62, 62) }, box)
	UiKit.chevron(20, C.light, { Name = "Head", AnchorPoint = V2(1, 0.5), Position = UDim2.fromScale(1, 0.5) }, arrow)
	local label = text("", { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 20), Size = UDim2.fromOffset(110, 18) }, box, "body", 14, C.light, "Center")
	UiKit.outline(label)
	local made: Pointer = { box = box, arrow = arrow, mark = mark, label = label }
	pointers[key] = made
	return made
end

local used: { [string]: boolean } = {}
local cam, fov, size, scale = CFrame.new(), 70, V2(1280, 720), 1

-- Points at a world position: a tag on it when it is on screen, an arrow at the edge when not
local function point(key: string, at: Vector3, team: number, label: string, color: Color3, onlyOff: boolean?)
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
		local dx, dy = x - w / 2, y - h / 2
		if not front then
			dx, dy = -dx, math.abs(dy)
		end
		if math.abs(dx) < 1 and math.abs(dy) < 1 then
			dy = 1
		end
		-- keep out of the score at the top and off the thumbs at the bottom
		local touch = UiKit.device() == "touch"
		local hx, hTop = w / 2 - inset, h / 2 - math.max(inset, 150 * scale)
		local hBottom = h / 2 - (if touch then 250 * scale else inset * 1.6)
		local k = math.min(hx / math.max(math.abs(dx), 0.01), (if dy < 0 then hTop else hBottom) / math.max(math.abs(dy), 0.01))
		x, y = w / 2 + dx * k, h / 2 + dy * k
		p.arrow.Rotation = math.deg(math.atan2(dy, dx))
	end
	p.arrow.Visible = not on
	p.box.Position = UDim2.fromOffset(x / scale, y / scale)
	p.label.Text = label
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
	local folder = UiKit.state and UiKit.state:FindFirstChild("Rooms")
	local found: { { id: string, d: number, at: Vector3, owner: number } } = {}
	for _, switch in Layout.Switches do
		local data = folder and folder:FindFirstChild(switch.room)
		local owner = (data and data:GetAttribute("Owner")) or 0
		local progress = (data and data:GetAttribute("Progress")) or 0
		if owner ~= myTeam or math.abs(progress) < 1 then
			table.insert(found, { id = switch.room, d = (switch.cf.Position - me).Magnitude, at = switch.cf.Position, owner = owner })
		end
	end
	table.sort(found, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(2, #found) do
		local f = found[i]
		point("switch" .. i, f.at, f.owner, `{Ui.RoomNames[f.id]} {meters(f.d)}`, UiKit.teamColors(f.owner).up)
	end

	local mySquad = 0
	local mine = UiKit.slot(UiKit.mySlot())
	if mine then
		mySquad = mine:GetAttribute("Squad") or 0
	end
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
				elseif team == myTeam and mySquad ~= 0 and slot:GetAttribute("Squad") == mySquad then
					point("mate" .. n, cf.Position, team, tostring(slot:GetAttribute("Name")), UiKit.teamColors(team).up, true)
				elseif team ~= myTeam and d < foeNear and not slot:GetAttribute("Protected") then
					foe, foeAt, foeNear = n, cf.Position, d
				end
			end
		end
	end
	if foe then
		point("foe", foeAt, 3 - myTeam, "", UiKit.teamColors(3 - myTeam).up, true)
	end

	local train = UiKit.state and UiKit.state:FindFirstChild("Train")
	if train and TrainPath and train:GetAttribute("Active") and train:GetAttribute("HasPrize") then
		local ok, sample = pcall(TrainPath.sample, now - (train:GetAttribute("StartedAt") or now))
		if ok and sample and sample.prize then
			local at = if typeof(sample.prize) == "CFrame" then sample.prize.Position else sample.prize
			point("train", at, 0, `TRAIN {meters((at - me).Magnitude)}`, C.brassUp)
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
		local ahead = mine.Position + mine.LookVector * H.aimDistance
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
				local near = d < (if friend then H.friendRange else H.markRange)
				local seen = front and near and x > 0 and x < size.X and y > 0 and y < size.Y
				if seen and not friend and ctx.RemotePlanes.sees then
					seen = ctx.RemotePlanes.sees(i) ~= false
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
	bracket.Visible = lockSlot ~= 0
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

	hitMark.Visible = now < hitUntil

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
	for _, number in numbers do
		local age = now - number.born
		local live = age < 0.7
		number.label.Visible = live
		if live then
			local x, y, front = UiKit.project(cam, fov, size, number.pos)
			number.label.Visible = front
			number.label.Position = UDim2.fromOffset(x / scale + number.drift, y / scale - 26 - age * 46)
			number.label.TextTransparency = math.max(0, age - 0.4) / 0.3
		end
	end

	pointAll(if mine then mine.Position else eye, myTeam, now)
end

function Hud.lockTarget(): number?
	return if lockSlot ~= 0 and UiKit.now() - lockSince >= Combat.Lock.time then lockSlot else nil
end

-- Rocket on your tail --------------------------------------------------------------------------------------------

local warning: { box: any, arrow: any, key: any }
local rockets: { [any]: { by: number, born: number } } = {}

local function buildWarning(root: any)
	local box = group({ Name = "Rocket", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.27, 0), Size = UDim2.fromOffset(250, 50), Visible = false }, root)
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
		warning.key.Label.Text = Ui.Keys[if UiKit.isPad() then "gamepad" else "mouse"].roll
	end
end

-- Parts earned: "+4", small, beside the gauges -----------------------------------------------------------------------

local gains: any
local gainOrder = 0
local function gain(amount: number)
	gainOrder += 1
	local box = group({ LayoutOrder = -gainOrder, Size = UDim2.fromOffset(90, 26) }, gains)
	local _, _ = UiKit.price("+" .. math.floor(amount), 20, C.brassUp, { Size = UDim2.fromScale(1, 1) }, box, "End")
	UiKit.pop(box, 1.3)
	task.delay(1.8, function()
		box:Destroy()
	end)
end

-- Events --------------------------------------------------------------------------------------------------------------

local function onGame(kind: string, data: any)
	if type(data) ~= "table" then
		return
	end
	local me = UiKit.mySlot()
	local now = UiKit.now()
	if kind == "Hit" and me then
		if data.by == me and data.slot ~= me then
			hitUntil = now + Combat.HitFeedback.markerTime
			UiKit.pop(hitMark, 1.35)
			if Combat.HitFeedback.numbers and data.pos and (data.damage or 0) > 0 then
				local oldest = numbers[1]
				for _, number in numbers do
					if number.born < oldest.born then
						oldest = number
					end
				end
				oldest.born, oldest.pos = now, data.pos
				oldest.drift = (math.floor(now * 37) % 5 - 2) * 13
				oldest.label.Text = tostring(math.floor(data.damage + 0.5))
			end
		elseif data.slot == me and data.by and data.by ~= me and data.by ~= 0 then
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
	elseif kind == "Shot" and data.weapon == "rocket" and data.target == me and me then
		rockets[data.id] = { by = data.slot, born = now }
	elseif kind == "ShotEnd" then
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
		props = { Name = "Menu", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(82, Ui.Touch), Selectable = false },
	}, hud.root)
	local module = Shared:FindFirstChild("TrainPath")
	TrainPath = module and (require :: any)(module)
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
