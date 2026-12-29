--!strict
-- Goals: the welcome present (the same after a day or a year), at most three goals, and later medals and house secrets.
--   Goals.open(tab?) / Goals.close() / Goals.waiting(): number of things ready to take
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local HouseMap = require(Shared.Maps.House)
local Net = require(Shared.Net)
local Rules = require(Shared.Config.Goals)
local Types = require(Shared.Types)
local Ui = require(Shared.Config.Ui)
local Bold = require(script.Parent.Parent.Bold)
local Icons = require(script.Parent.Parent.Icons)
local Progress = require(script.Parent.Parent.Progress)
local UiKit = require(script.Parent.Parent.UiKit)

local V2, off = Vector2.new, UDim2.fromOffset
local Goals = {}

local ctx: any
local screen: UiKit.Screen
local opened, small, busy = false, false, false
local tab = "today"
local tabs: { [string]: Bold.Button } = {}
local list: any
local gift: { box: any, button: Bold.Button, view: any }
local wasDone: { [string]: boolean }? = nil

local function secretsOpen(): boolean
	local view = UiKit.profile
	return view ~= nil and view.level >= Ui.SecretsLevel and Progress.flown() >= Ui.MoreFrom
end

function Goals.waiting(): number
	local view = UiKit.profile
	if not view then
		return 0
	end
	local n = if view.dailyReady then 1 else 0
	for _, goal in view.goals do
		if not goal.claimed and goal.progress >= goal.target then
			n += 1
		end
	end
	return n
end

local function ask(name: string, data: any?)
	if busy then
		return
	end
	busy = true
	local answer = UiKit.action(name, data)
	busy = false
	if answer.ok then
		UiKit.sound("UiClaim")
		UiKit.confetti(screen.root, 26)
	end
end

local function pay(amount: number, size: number, at: UDim2, parent: any)
	local wide = Bold.width(tostring(amount), size)
	local box = UiKit.group({ Name = "Pay", AnchorPoint = V2(1, 0.5), Position = at, Size = off(size * 1.2 + 6 + wide, size * 1.2) }, parent)
	Bold.coin(math.floor(size * 1.2), {}, box)
	Bold.words(UiKit.comma(amount), size, { Position = off(size * 1.2 + 6, 0), Size = off(wide + 16, size * 1.2) }, box, Bold.white, "Left", 0)
end

local ROW = 88
local function plate(order: number, words: string): (Bold.Slab, number)
	local wide = list.Size.X.Offset - 10
	local slab = Bold.slab({ Name = "Row" .. order, Position = off(0, (order - 1) * (ROW + 10)), Size = off(wide, ROW) }, list, if order % 2 == 1 then Bold.night else Bold.nightUp, 18)
	Bold.words(words, math.min(26, (wide - 230) / (#words * 0.45)), { Name = "Text", Position = off(6, 10), Size = UDim2.new(1, -170, 0, 32) }, slab.face, Bold.white, "Left", 0)
	return slab, wide
end

local function row(order: number, words: string, progress: number, target: number, reward: number, claimed: boolean, id: string?)
	local done = progress >= target
	local slab, wide = plate(order, words)
	local groove = UiKit.new("Frame", { Position = off(6, 60), Size = off(wide - 330, 8), BackgroundColor3 = Bold.white, BackgroundTransparency = 0.75 }, slab.face)
	UiKit.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(progress / math.max(target, 1), 0, 1), 1), BackgroundColor3 = Bold.fill }, groove)
	Bold.words(`{UiKit.comma(math.min(progress, target))}/{UiKit.comma(target)}`, 22, { Position = off(wide - 314, 50), Size = off(110, 26) }, slab.face, Bold.white, "Left", 0)
	if claimed then
		Bold.words("DONE", 34, { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = off(120, 40) }, slab.face, Bold.win, "Right", 0)
	elseif done and id then
		local button = Bold.button({
			text = "",
			kind = "go",
			lip = 5,
			onClick = function()
				ask("ClaimGoal", { id = id })
			end,
			props = { Name = "Claim", AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, 2, 0.5, -3), Size = off(146, Ui.Touch), ZIndex = 5 },
		}, slab.face)
		Bold.coin(40, { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), ZIndex = 5 }, button.face)
		Bold.words("+" .. reward, 32, { Position = off(60, 0), Size = UDim2.new(1, -60, 1, 0), ZIndex = 5 }, button.face, Bold.onGo, "Left", 0)
	else
		pay(reward, 30, UDim2.new(1, -4, 0.5, 0), slab.face)
	end
end

local function secret(order: number, line: Types.SecretLine, found: boolean)
	local slab = plate(order, if found then line.name else "???")
	Bold.words(line.hint, 19, { Position = off(6, 42), Size = UDim2.new(1, -150, 0, 42), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, slab.face, Bold.soft, "Left", 0)
	if found then
		Bold.words("FOUND", 30, { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = off(130, 40) }, slab.face, Bold.win, "Right", 0)
	else
		pay(Rules.Secrets.parts, 30, UDim2.new(1, -4, 0.5, 0), slab.face)
	end
end

local function draw()
	local view = UiKit.profile
	if not opened or not view then
		return
	end
	local more = Progress.flown() >= Ui.MoreFrom -- medals and secrets wait until the main thing is known
	tabs.medals.gui.Visible = more
	tabs.secrets.gui.Visible = secretsOpen()
	if (tab == "secrets" and not secretsOpen()) or (tab == "medals" and not more) then
		tab = "today"
	end
	tabs.today.gui.Visible = more
	for name, button in tabs do
		button.set(nil, if name == tab then "paper" else "dark")
	end
	list:ClearAllChildren()
	list.CanvasPosition = Vector2.zero
	local n = 0
	if tab == "secrets" then
		for i, line in HouseMap.Secrets :: { Types.SecretLine } do
			secret(i, line, view.secrets ~= nil and view.secrets[line.id] == true)
			n = i
		end
	elseif tab == "medals" then
		for i, medal in Rules.Medals do
			row(i, medal.text, view.stats[medal.event] or 0, medal.target, medal.reward, (view.medals :: any)[medal.id] == true, nil)
			n = i
		end
	else
		for _, goal in view.goals do
			if n < 3 then
				n += 1
				row(n, goal.text, goal.progress, goal.target, goal.reward, goal.claimed, goal.id)
			end
		end
	end
	list.CanvasSize = UDim2.fromScale(0, n * (ROW + 10) / list.Size.Y.Offset)
	gift.button.set(if view.dailyReady then "OPEN" else "OPENED", if view.dailyReady then "go" else "off", view.dailyReady)
	gift.button.label.TextSize = if view.dailyReady then 44 else 34
end

local function build(phone: boolean)
	local root = screen.root
	small = phone
	local shade = UiKit.new("Frame", { Name = "Shade", Position = off(-160, -160), Size = UDim2.new(1, 320, 1, 320), BackgroundColor3 = Bold.ink, Active = true, ZIndex = 0 }, root)
	UiKit.fade(shade, 0.06, 0.2, 20)
	local wide = math.min(screen.width - 40, 1160)
	local tall = math.min(screen.height - 24, 620)
	local page = UiKit.group({ Name = "Page", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(wide, tall), ZIndex = 2 }, root)
	Bold.words("GOALS", 74, { Position = off(if small then 170 else 0, -6), Size = off(300, 74) }, page)
	Bold.button({
		text = "BACK",
		kind = "dark",
		size = 25,
		lip = 4,
		lean = 10,
		sound = "UiClose",
		onClick = function()
			Goals.close()
		end,
		props = { Name = "Back", AnchorPoint = V2(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = off(118, Ui.Touch) },
	}, page)
	-- the present
	local left = 270
	local box = Bold.slab({ Name = "Gift", Position = off(0, 92), Size = off(left, tall - 104) }, page, Bold.night, 26)
	local high = tall - 104 - 150
	local view = Icons.view("gift", { Name = "Present", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = off(200, high), ZIndex = 4 }, box.face, 200 / high)
	local sum = UiKit.group({ AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -92), Size = off(130, 50), ZIndex = 5 }, box.face)
	Bold.coin(50, {}, sum)
	Bold.words(tostring(Rules.Gift), 48, { Position = off(56, 0), Size = off(90, 50) }, sum, Bold.white, "Left", 0)
	local button = Bold.button({
		text = "OPEN",
		kind = "go",
		size = 44,
		onClick = function()
			ask("ClaimDaily")
		end,
		props = { Name = "Open", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = off(left - 34, 66), ZIndex = 5 },
	}, box.face)
	gift = { box = box.gui, button = button, view = view }
	for i, spec in { { "today", "GOALS" }, { "medals", "MEDALS" }, { "secrets", "SECRETS" } } do
		tabs[spec[1]] = Bold.button({
			text = spec[2],
			kind = "dark",
			size = 24,
			lip = 4,
			lean = 10,
			onClick = function()
				tab = spec[1]
				draw()
			end,
			props = { Name = "Tab" .. spec[1], Position = off((if small then 380 else 320) + (i - 1) * 124, 2), Size = off(120, Ui.Touch) },
		}, page)
	end
	list = UiKit.new("ScrollingFrame", {
		Name = "List",
		Position = off(left + 14, 92),
		Size = off(wide - left - 14, tall - 96),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Bold.paper,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, page)
end

function Goals.isOpen(): boolean
	return opened
end

function Goals.open(start: string?)
	if opened then
		return
	end
	opened = true
	tab = start or "today"
	screen.show(true)
	draw()
	UiKit.sound("UiOpen")
	UiKit.open("Goals", Goals.close, gift.button.gui)
end

function Goals.close()
	if not opened then
		return
	end
	opened = false
	screen.show(false)
	UiKit.closed("Goals")
	ctx.Home.refocus()
end

function Goals.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Goals", 30)
	screen.fit(build, function()
		if opened then
			draw()
			UiKit.focus(gift.button.gui)
		end
	end)
	screen.show(false)
	UiKit.onProfile(function(view)
		-- say so the moment a goal is finished, even in the middle of a match
		local before = wasDone
		local done: { [string]: boolean } = {}
		for _, goal in view.goals do
			if goal.progress >= goal.target then
				done[goal.id] = true
				if before and not before[goal.id] and not goal.claimed then
					UiKit.sound("UiGoalDone")
					UiKit.toast("Goal done: " .. goal.text)
				end
			end
		end
		wasDone = done
		draw()
	end)
	Net.event("Game").OnClientEvent:Connect(function(kind: any)
		if (kind == "Results" or kind == "OpResults") and opened then
			draw()
		end
	end)
end

return Goals
