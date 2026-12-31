--!strict
-- What an operation shows while you fly (docs/OPS.md 5 and 8): one sentence and its count, the time, spare planes,
-- the health of the boss or of what you guard, General Crumbs when he has something to say, and four calls to friends.
-- It reads MatchState.Op and listens to `Op`; it decides nothing. The arrow is drawn by Hud, which asks Mission.goal().
--   Mission.on(): boolean                    an operation is flown
--   Mission.goal(): Vector3?, icon           where the arrow points
--   Mission.call(slot): string?              what this pilot just called ("HELP!"), for the name over the plane
--   Mission.say(text, mood)                  a line of General Crumbs
--   Mission.edge(): number                   how far his corner reaches in from the left up where the hints are: 0 = not in their way
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Ops = require(Shared.Config.Ops)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)
local Bold = require(script.Parent.Parent.Bold)
local Icons = require(script.Parent.Parent.Icons)
local Posters = require(script.Parent.Parent.Posters)
local UiKit = require(script.Parent.Parent.UiKit)

local V2, V3, off = Vector2.new, Vector3.new, UDim2.fromOffset
local M = Ui.Mission
local Mission = {}

local ctx: any
local screen: UiKit.Screen
local small = false
local top: any
local step: { gui: any, words: any, count: any, key: string }
local time: { gui: any, words: any, slab: Bold.Slab, last: number }
local spare: { gui: any, words: any }
local boss: { gui: any, name: any, fill: any, lost: any, open: any, share: number, look: string }
local general: { gui: any, slab: any, words: any, till: number }
local waitingLine: { text: string, at: number }? = nil
local calls: { button: any, wheel: any, open: boolean, next: number, heard: { [number]: { text: string, till: number } }, list: any, picks: { any }, rims: { any }, hint: any, at: number, till: number }
local said = "" -- the sentence that was announced
local out = false -- no spare plane left: you watch
local freshAt = -9 -- a new step: his lines wait
local clock = 0

local function folder(): any
	return UiKit.state and UiKit.state:FindFirstChild("Op")
end

function Mission.on(): boolean
	return UiKit.get("Mode") == "Op"
end

local function current(): (any, any)
	local f = folder()
	local op = f and Ops.Operations[f:GetAttribute("Id") or ""]
	return f, op and op.steps[f:GetAttribute("Step") or 1]
end

function Mission.goal(): (Vector3?, string)
	local f, def = current()
	local at = f and f:GetAttribute("At")
	return if typeof(at) == "Vector3" then at else nil, if def then Icons.step(def.id) else "nice"
end

function Mission.call(slot: number): string?
	local heard = calls.heard[slot]
	return if heard and heard.till > clock then heard.text else nil
end

-- The General ------------------------------------------------------------------------------------------------------------

function Mission.say(text: string, _mood: string?)
	if clock - freshAt < M.quiet then -- never over a new sentence
		waitingLine = { text = text, at = freshAt + M.quiet }
		return
	end
	waitingLine = nil
	general.words.Text = text
	local size = if small then 21 else 27
	local wide = math.min(math.max(Bold.width(text, size), 130) + 44, if small then 236 else 380)
	local rows = math.ceil((Bold.width(text, size) + 20) / (wide - 30))
	general.slab.gui.Size = off(wide, math.max(rows, 1) * size * 1.12 + 38)
	general.gui.Visible = true
	general.till = clock + M.line
	UiKit.pop(general.gui, 1.25, 0.3)
end

-- On a phone he speaks from the top left, beside the hints: they move over (Tutorial)
function Mission.edge(): number
	if not small or not general.gui.Visible then
		return 0
	end
	return general.gui.Position.X.Offset + general.gui.Size.X.Offset + general.slab.gui.Position.X.Offset + general.slab.gui.Size.X.Offset
end

-- Four calls -------------------------------------------------------------------------------------------------------------

local function mark() -- which one the gamepad would say
	for i, slab in calls.picks do
		slab.color(if i == calls.at then Bold.nightUp else Bold.night)
		calls.rims[i].Visible = i == calls.at
	end
end

local function showWheel(on: boolean)
	calls.open = on
	calls.wheel.Visible = on
	calls.at, calls.till, calls.hint.Visible = 0, math.huge, false
	mark()
	if on then
		UiKit.pop(calls.wheel, 0.7, 0.2)
	end
end

local function heard(slot: number, id: string)
	for _, call in M.calls do
		if call.id == id then
			calls.heard[slot] = { text = call.text, till = clock + M.callTime }
			local name = UiKit.nameOf(slot)
			calls.list:ClearAllChildren()
			local mine = slot == UiKit.mySlot()
			local words = if mine then call.text else `{name}: {call.text}`
			local slab = Bold.slab({ Name = "Heard", Position = off(0, 0), Size = off(Bold.width(words, 22) + 40, 44) }, calls.list, if mine then Bold.nightUp else Bold.night, 9)
			Bold.words(words, 22, { Position = off(8, 0), Size = UDim2.new(1, -8, 1, 0) }, slab.face, Bold.white, "Left", 0)
			UiKit.pop(slab.gui, 1.3, 0.25)
			UiKit.sound("Notice")
			task.delay(M.callTime, function()
				if slab.gui.Parent then
					slab.gui:Destroy()
				end
			end)
			return
		end
	end
end

local function call(id: string)
	showWheel(false)
	if clock < calls.next then
		return
	end
	calls.next = clock + M.callRest
	local me = UiKit.mySlot()
	if me then
		heard(me, id)
	end
	task.spawn(UiKit.action, "Call", { id = id }, true)
end

-- Building ---------------------------------------------------------------------------------------------------------------

local function build(phone: boolean)
	small = phone
	local root = screen.root
	local wide, tall = if small then 400 else 520, if small then 56 else 64
	local side = if small then 84 else 104
	wide = math.min(wide, screen.width - 2 * (102 + Ui.Touch + 8) - side * 2 + 12) -- clear of the calls button on a tablet
	top = UiKit.group({ Name = "Top", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = off(wide + side * 2 - 12, 110) }, root)
	local plate = Bold.slab({ Name = "Step", Position = off(side - 6, 0), Size = off(wide, tall), ZIndex = 3 }, top, Bold.night, 16, 0.06)
	step = {
		gui = plate.gui,
		words = Bold.words("", 26, { Name = "Text", Position = off(10, 0), Size = UDim2.new(1, -86, 1, 0) }, plate.face, Bold.white, "Center", 0),
		count = Bold.words("", if small then 30 else 36, { Name = "Count", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 66, 1, 0) }, plate.face, Bold.go, "Right", 0),
		key = "",
	}
	local clockSlab = Bold.slab({ Name = "Time", Position = off(0, 5), Size = off(side, tall - 10), ZIndex = 2 }, top, Bold.ink, 14, 0.12)
	time = { gui = clockSlab.gui, slab = clockSlab, words = Bold.words("", if small then 26 else 32, { Size = UDim2.new(1, -6, 1, 0) }, clockSlab.face, Bold.white, "Center", 0), last = -1 }
	local spareSlab = Bold.slab({ Name = "Spare", AnchorPoint = V2(1, 0), Position = UDim2.new(1, 0, 0, 5), Size = off(side, tall - 10), ZIndex = 2 }, top, Bold.ink, 14, 0.12)
	Icons.view("plane", { Position = off(4, 2), Size = off(side * 0.44, tall - 14), ZIndex = 4 }, spareSlab.face, side * 0.44 / (tall - 14))
	spare = { gui = spareSlab.gui, words = Bold.words("", if small then 26 else 32, { AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.45, 0, 1, 0) }, spareSlab.face, Bold.white, "Center", 0) }

	-- the boss, or what you guard
	local barWide = if small then 400 else 560
	local gui = UiKit.group({ Name = "Boss", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, tall + 8), Size = off(barWide, 30), Visible = false }, top)
	local back = Bold.slab({ Size = off(barWide, 26) }, gui, Bold.ink, 7, 0.1)
	local lost = UiKit.new("Frame", { Name = "Lost", Position = off(-2, 5), Size = UDim2.new(1, 4, 0, 16), BackgroundColor3 = Bold.white }, back.face)
	local fill = UiKit.new("Frame", { Name = "Fill", Position = off(-2, 5), Size = UDim2.new(1, 4, 0, 16), BackgroundColor3 = Bold.hot, ZIndex = 2 }, back.face)
	UiKit.new("Frame", { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Bold.white, BackgroundTransparency = 0.65 }, fill)
	boss = { gui = gui, name = Bold.words("", 20, { Position = off(6, 0), Size = UDim2.new(1, 0, 0, 26), ZIndex = 5 }, back.face, Bold.white, "Left", 2.5), fill = fill, lost = lost, share = -1, look = "",
		open = Bold.words("", 20, { Name = "Open", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = off(90, 26), ZIndex = 5 }, back.face, Bold.white, "Right", 2.5) }

	-- his corner: the left edge above the thumb on a phone, bottom left with a mouse
	local portrait = Theme.Picture.general
	local face = if small then 80 else 116
	local high = face
	local corner = UiKit.group({ Name = "General", AnchorPoint = V2(0, if small then 0 else 1), Position = if small then UDim2.new(0, 10, 0, 106) else UDim2.new(0, 24, 1, -120), Size = off(face, high), Visible = false }, root)
	local shape = Bold.shape(UiKit.group({ Name = "Plate", Size = UDim2.fromScale(1, 1) }, corner), high, "", 0)
	shape.paint(Bold.ink, nil, 0.15)
	shape.line(Theme.Glass.line, Theme.Glass.lineUp)
	if portrait == "" then
		UiKit.view({ Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, Posters.crumbs(), { yaw = 196, tilt = 2, margin = 0.4, fov = 20, aspect = 1, center = V3(0, 4.4, 0) }, corner)
	else
		UiKit.new("ImageLabel", { Name = "Face", Size = UDim2.fromScale(1, 1), Image = portrait, ScaleType = Enum.ScaleType.Crop, ZIndex = 3 }, corner)
	end
	local bubble = Bold.slab({ Name = "Says", AnchorPoint = V2(0, 0.5), Position = UDim2.new(1, 6, 0.5, 0), Size = off(300, 60), ZIndex = 2 }, corner, Bold.ink, 11, 0.15)
	Bold.words(M.speaker, 15, { Name = "Who", Position = off(6, 7), Size = UDim2.new(1, -6, 0, 16) }, bubble.face, Bold.go, "Left", 0)
	general = { gui = corner, slab = bubble, till = 0, words = Bold.words("", if small then 21 else 27, { Name = "Line", Position = off(6, 22), Size = UDim2.new(1, -8, 1, -28), TextWrapped = true }, bubble.face, Bold.white, "Left", 0) }

	-- calls: one small button beside MENU, four words under it
	local button = UiKit.new("TextButton", { Name = "Calls", Text = "", AutoButtonColor = false, AnchorPoint = V2(1, 0), Position = UDim2.new(1, -102, 0, 10), Size = off(Ui.Touch, Ui.Touch), ZIndex = 8 }, root)
	Bold.slab({ Position = off(0, 5), Size = off(Ui.Touch, 50) }, button, Bold.ink, 9)
	for i = 0, 2 do
		UiKit.corner(UiKit.new("Frame", { Position = off(17 + i * 11, 26), Size = off(8, 8), BackgroundColor3 = Bold.white, ZIndex = 4 }, button))
	end
	UiKit.ring(button, 6)
	local wheel = UiKit.group({ Name = "Wheel", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 80), Size = off(2 * 152, 2 * 68), Visible = false, ZIndex = 9 }, root)
	local picks: { any }, rims: { any } = {}, {}
	local hint = Bold.words(M.callPad, 20, { Name = "Hint", Position = off(0, 2 * 68), Size = off(300, 26), Visible = false }, wheel, Bold.white, "Center", 2)
	for i, def in M.calls do
		local pick = UiKit.new("TextButton", { Name = def.id, Text = "", AutoButtonColor = false, Position = off((i - 1) % 2 * 152, (i - 1) // 2 * 68), Size = off(148, Ui.Touch) }, wheel)
		local slab = Bold.slab({ Size = off(148, Ui.Touch) }, pick, Bold.night, 10)
		Bold.words(def.text, 23, { Size = UDim2.fromScale(1, 1), ZIndex = 5 }, slab.face, Bold.white, "Center", 1.5)
		UiKit.ring(pick, 4)
		picks[i], rims[i] = slab, UiKit.new("Frame", { Name = "Rim", AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Bold.go, Visible = false, ZIndex = 6 }, pick)
		pick.Activated:Connect(function()
			call(def.id)
		end)
	end
	button.Activated:Connect(function()
		showWheel(not calls.open)
	end)
	local list = UiKit.group({ Name = "Heard", Position = if small then off(12, 196) else off(24, 130), Size = off(420, 50) }, root)
	calls = { button = button, wheel = wheel, open = false, next = if calls then calls.next else 0, heard = if calls then calls.heard else {}, list = list, picks = picks, rims = rims, hint = hint, at = 0, till = math.huge }
end

-- What the number beside the sentence counts. The server counts a whole step; a boss's sentence speaks of one phase, so there
-- only that phase's targets count: three turrets, and nothing for the one gate behind them
local function tally(f: any, def: any): (number, number)
	local have, need = f:GetAttribute("Have") or 0, f:GetAttribute("Need") or 0
	if not def.boss then
		return have, need
	end
	local now = def.boss.phases[f:GetAttribute("Phase") or 0]
	if not now then
		return 0, 0
	end
	local before, here = 0, 0
	for _, target in def.targets or {} do
		if target.id == now.targets then
			here = target.count
			break
		end
		before += target.count
	end
	return math.clamp(have - before, 0, here), here
end

local function update(dt: number)
	clock += dt
	local on = ctx.Hud.isVisible() and Mission.on()
	if screen.gui.Enabled ~= on then
		screen.show(on)
		if not on then
			general.gui.Visible = false
			showWheel(false)
		end
	end
	if not on then
		return
	end
	local f, def = current()
	top.Visible = f ~= nil and def ~= nil
	if not f or not def then
		return
	end
	local text = f:GetAttribute("Text") or def.text
	local key = `{f:GetAttribute("Id")} {f:GetAttribute("Step")} {text}`
	if key ~= step.key then
		step.key = key
		step.words.Text = text
		step.words.TextSize = math.min(if small then 25 else 32, (step.gui.Size.X.Offset - 120) / (math.max(#text, 1) * 0.47))
	end
	if key ~= said then
		local whole = string.match(said, "^%S+ %S+")
		said = key
		if whole ~= string.match(key, "^%S+ %S+") then
			UiKit.sound("Notice")
		end
		UiKit.pop(step.gui, 1.4, 0.45)
		freshAt = clock
		general.gui.Visible = false
	end
	local have, need = tally(f, def)
	local count = if need > 1 then `{have}/{need}` else ""
	if step.count.Text ~= count then
		step.count.Text = count
		UiKit.pop(step.count, 1.6, 0.3)
	end
	local left = math.max(0, math.ceil((f:GetAttribute("EndsAt") or 0) - UiKit.now()))
	if left ~= time.last then
		time.last = left
		time.words.Text = UiKit.clock(left)
		time.slab.color(if left <= M.hurry then Bold.hot else Bold.ink)
		if left <= 10 and left > 0 then
			UiKit.pop(time.gui, 1.15, 0.25)
		end
	end
	local lives = f:GetAttribute("Lives")
	spare.gui.Visible = type(lives) == "number" and lives >= 0 -- Easy has as many as you like
	if spare.gui.Visible and spare.words.Text ~= tostring(lives) then
		spare.words.Text = tostring(lives)
		UiKit.pop(spare.gui, 1.3, 0.3)
	end
	local slot = UiKit.slot(UiKit.mySlot())
	local gone = slot ~= nil and slot:GetAttribute("Out") == true
	if gone and not out then
		ctx.Feed.banner(M.out, "", 0, 9)
	end
	out = gone
	local kind = f:GetAttribute("ShareKind") or ""
	boss.gui.Visible = kind ~= ""
	if kind ~= "" then
		local share = math.clamp(f:GetAttribute("Share") or 1, 0, 1)
		if share ~= boss.share then
			boss.fill.Size = UDim2.new(share, 4 * share, 0, 16)
			if boss.share > share then
				UiKit.tween(boss.lost, 0.5, { Size = boss.fill.Size }, "Quad", "In")
			else
				boss.lost.Size = boss.fill.Size
			end
			boss.share = share
		end
		-- green: yours to keep. Red: hit it. Grey: shut, wait. It changes every few seconds, so the bar says it, never a banner
		local open = if kind == "boss" then f:GetAttribute("Open") else nil
		local look = `{kind} {open}`
		if look ~= boss.look then
			boss.look = look
			boss.fill.BackgroundColor3 = if kind ~= "boss" then Bold.good elseif open == false then M.shutColor else Bold.hot
			boss.open.Text = if open == nil then "" elseif open then M.open else M.shut
			if open then
				UiKit.pop(boss.gui, 1.1, 0.25)
			end
		end
		local name = string.upper(tostring(f:GetAttribute("Boss") or ""))
		if boss.name.Text ~= name then
			boss.name.Text = name
		end
	end
	if clock > calls.till then
		showWheel(false)
	end
	if waitingLine and clock >= waitingLine.at then
		Mission.say(waitingLine.text)
	end
	if general.gui.Visible and clock > general.till then
		general.gui.Visible = false
	end
end

-- A gamepad: D-pad left opens the calls and goes to the next one, right says it. Nothing said: it goes away by itself
local function pad(button: string)
	if button == "DPadRight" and calls.open and calls.at > 0 then
		call(M.calls[calls.at].id)
		return
	end
	if not calls.open then
		showWheel(true)
	end
	calls.at = calls.at % #M.calls + 1
	calls.till = clock + M.callOpen
	calls.hint.Visible = true
	mark()
end

local KEYS = { One = 1, Two = 2, Three = 3, Four = 4 }

function Mission.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Mission", 6)
	screen.fit(build)
	screen.show(false)
end

function Mission.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if type(data) ~= "table" or data.late then
			return
		elseif kind == "Call" and data.slot and data.slot ~= UiKit.mySlot() then
			heard(data.slot, tostring(data.id))
		elseif kind == "Op" and screen.gui.Enabled then
			if data.state == "line" and type(data.text) == "string" then
				Mission.say(data.text, data.mood)
			elseif data.state == "stepDone" then
				local f = folder()
				local n = data.step or (f and f:GetAttribute("Step")) or 1
				if n < (f and f:GetAttribute("Steps") or 3) then
					ctx.Feed.banner(`STEP {n} DONE!`, "", 0, 9)
				end
			elseif data.state == "hold" then
				ctx.Feed.banner(M.hold, "", 0, 9)
			elseif data.state == "boss" then
				ctx.Feed.banner(string.upper(tostring(data.name or data.text or (folder() and folder():GetAttribute("Boss")) or "BOSS")) .. "!", "", 0, 9)
			elseif data.state == "golden" then
				ctx.Feed.banner(`GOLDEN TOY! +{Ops.Golden.coins}`, "", 0, 8)
			elseif data.state == "help" or data.state == "overtime" or data.state == "triple" then
				ctx.Feed.banner(string.upper(data.text or (if data.state == "triple" then Ops.Rules.triple.text elseif data.state == "help" then Ops.Help.text else Ops.Overtime.text)), "", 0, 8)
			end
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, taken: boolean)
		local n = KEYS[input.KeyCode.Name :: any]
		if n and not taken and screen.gui.Enabled and UiKit.top() == nil then
			call(M.calls[n].id)
		elseif (input.KeyCode.Name == "DPadLeft" or input.KeyCode.Name == "DPadRight") and screen.gui.Enabled and UiKit.top() == nil then
			pad(input.KeyCode.Name)
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Mission
