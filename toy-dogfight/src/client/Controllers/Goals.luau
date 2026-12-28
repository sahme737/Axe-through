--!strict
-- Goals page: the seven-day sign-in gift, today's three goals, the week's four, lifetime medals and the house secrets.
--   Goals.open(tab?) / Goals.close() / Goals.waiting(): number of things ready to claim
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local Rules = require(Shared.Config.Goals)
local Types = require(Shared.Types)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local Goals = {}

local ctx: any
local screen: UiKit.Screen
local opened = false
local tab = "today"
local tabs: { [string]: UiKit.Button } = {}
local list: any
local resetLabel: any
local days: { { box: any, tick: any, label: any, stroke: any } } = {}
local gift: UiKit.Button
local streakLabel: any
local busy = false
local wasDone: { [string]: boolean }? = nil

local function secretsOpen(): boolean
	local view = UiKit.profile
	return view ~= nil and view.level >= Ui.SecretsLevel
end

local function weekly(goal: Types.GoalView): boolean
	return string.sub(goal.id, 1, 2) == "w_"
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

-- One line on a cream card: words, a bar, a price and a button or stamp
local function row(order: number, words: string, progress: number, target: number, reward: number, claimed: boolean, id: string?)
	local done = progress >= target
	local card = UiKit.card({ LayoutOrder = order, Size = UDim2.new(1, -12, 0, 88) }, list, 10, 0.6)
	UiKit.new("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(0, 6, 1, -24), BackgroundColor3 = if claimed then C.paperMute elseif done then C.good else C.brass }, card.body)
	UiKit.text(words, { Position = UDim2.fromOffset(20, 8), Size = UDim2.new(1, -170, 0, 40), TextWrapped = true }, card.body, "body", Ui.Text.body, C.paperInk)
	local bar = UiKit.bar({ Position = UDim2.fromOffset(20, 58), Size = UDim2.new(1, -280, 0, 14) }, card.body, if done then C.goodUp else C.brassUp, if done then C.good else C.brass, true)
	bar.set(progress / math.max(target, 1), true)
	UiKit.text(`{UiKit.comma(math.min(progress, target))} / {UiKit.comma(target)}`, { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -158, 0, 52), Size = UDim2.fromOffset(96, 26) }, card.body, "number", 18, C.paperInk, "Right")
	if claimed then
		local stamp = UiKit.group({ AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), Size = UDim2.fromOffset(104, 44), Rotation = -7 }, card.body)
		UiKit.corner(stamp, 6)
		UiKit.stroke(stamp, C.good, 3, 0.1)
		UiKit.text("DONE", { Size = UDim2.fromScale(1, 1) }, stamp, "display", 26, C.good, "Center")
	elseif done and id then
		local button = UiKit.button({
			text = "",
			kind = "good",
			onClick = function()
				ask("ClaimGoal", { id = id })
			end,
			props = { Name = "Claim", AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(126, Ui.Touch) },
		}, card.body)
		UiKit.price("+" .. reward, 24, Color3.fromRGB(8, 44, 20), { Size = UDim2.fromScale(1, 0.96), ZIndex = 4 }, button.face)
	else
		UiKit.price("+" .. reward, 22, C.paperInk, { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(126, 40) }, card.body)
	end
end

-- The shape of a stunt line: its gates as rings, pulled together until they fit a stamp
local function rings(line: Types.SecretLine, color: Color3, dot: Color3): { Instance }
	local out: { Instance } = {}
	local function part(cf: CFrame, size: Vector3, tint: Color3)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.CFrame, p.Size, p.Color = cf, size, tint
		p.Material = Enum.Material.SmoothPlastic
		table.insert(out, p)
	end
	local at, last = Vector3.zero, nil :: Vector3?
	for _, gate in line.gates do
		local spot = gate.cf.Position
		if last then
			local step = (spot - last).Unit * 8
			for k = 1, 4 do
				part(CFrame.new(at + step * (k / 5)), Vector3.one * 0.5, dot)
			end
			at += step
		end
		last = spot
		local face = CFrame.lookAt(at, at + gate.cf.LookVector)
		for i = 0, 15 do
			part(face * CFrame.Angles(0, 0, math.rad(i * 22.5)) * CFrame.new(0, 3, 0), Vector3.new(1.25, 0.62, 0.62), color)
		end
	end
	return out
end

local function secret(order: number, line: Types.SecretLine, found: boolean)
	local card = UiKit.card({ LayoutOrder = order, Size = UDim2.new(1, -12, 0, 100) }, list, 10, 0.6)
	local tile = UiKit.group({ Position = UDim2.fromOffset(10, 10), Size = UDim2.new(0, 118, 1, -20) }, card.body)
	UiKit.mat(tile)
	UiKit.view(
		{ Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(110, 72), ZIndex = 2 },
		rings(line, if found then C.brass else Color3.fromRGB(8, 15, 30), if found then C.cream else Color3.fromRGB(96, 124, 168)),
		{ yaw = 200, tilt = 22, margin = 1.1 },
		tile
	)
	UiKit.text(if found then line.name else "Not found yet", { Position = UDim2.fromOffset(142, 9), Size = UDim2.new(1, -270, 0, 26) }, card.body, "head", 20, if found then C.paperInk else C.paperMute)
	UiKit.text(line.hint, { Position = UDim2.fromOffset(142, 35), Size = UDim2.new(1, -262, 0, 56), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top }, card.body, "body", 14, C.paperInk)
	if found then
		UiKit.stamp("FOUND", 21, C.good, { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -20, 0.5, 0) }, card.body)
	else
		UiKit.price("+" .. Rules.Secrets.parts, 22, C.paperInk, { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(106, 40) }, card.body)
	end
end

local function note(words: string)
	UiKit.text(words, { Size = UDim2.new(1, -12, 0, 30) }, UiKit.group({ LayoutOrder = 99, Size = UDim2.new(1, -12, 0, 30) }, list), "body", Ui.Text.small, C.brassUp, "Center")
end

local function until_(at: number): string
	local left = math.max(0, at - UiKit.now())
	local h, m = math.floor(left / 3600), math.floor(left % 3600 / 60)
	if h >= 48 then
		return `New ones in {math.floor(h / 24)} days`
	end
	return if h > 0 then `New ones in {h} h {m} min` else `New ones in {m} min`
end

local function draw()
	local view = UiKit.profile
	if not opened or not view then
		return
	end
	for name, button in tabs do
		button.set(nil, if name == tab then "brass" else "navy")
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	list.CanvasPosition = Vector2.zero
	tabs.secrets.gui.Visible = secretsOpen()
	if tab == "secrets" and not secretsOpen() then
		tab = "today"
	end
	if tab == "secrets" then
		local lines: { Types.SecretLine } = (Layout :: any).Secrets or {}
		local found = 0
		for i, line in lines do
			local have = view.secrets ~= nil and view.secrets[line.id] == true
			found += if have then 1 else 0
			secret(i, line, have)
		end
		resetLabel.Text = `{found} of {#lines} found`
		note(if found == #lines then "All found: the House explorer sticker is yours" else "Find them all for the House explorer sticker")
	elseif tab == "medals" then
		resetLabel.Text = "Yours to keep"
		for i, medal in Rules.Medals do
			local have = view.stats[medal.event] or 0
			row(i, medal.text, have, medal.target, medal.reward, (view.medals :: any)[medal.id] == true, nil)
		end
	else
		local week = tab == "week"
		local open, count = 0, 0
		resetLabel.Text = until_(if week then view.weekResetAt else view.goalsResetAt)
		for i, goal in view.goals do
			if weekly(goal) == week then
				count += 1
				open += if goal.claimed then 0 else 1
				row(i, goal.text, goal.progress, goal.target, goal.reward, goal.claimed, goal.id)
			end
		end
		if not week and count > 0 then
			note(if open == 0 then `All three done: +{Rules.DailyAllBonus} parts` else `Claim all three for {Rules.DailyAllBonus} more parts`)
		end
	end

	-- sign-in gift: `dailyDay` is the day the gift is for, or was for if already taken; it wraps every seven
	local length = #Rules.Streak.parts
	local today = (math.max(view.dailyDay, 1) - 1) % length + 1
	local claimed = if view.dailyReady or view.dailyDay < 1 then today - 1 else today
	for i, day in days do
		local taken = i <= claimed
		local now = view.dailyReady and i == today
		day.tick.Visible = taken
		day.label.TextColor3 = if taken then C.paperMute else C.paperInk
		day.stroke.Color = if now then C.brass else C.paperLine
		day.stroke.Thickness = if now then 3 else 1.25
		day.box.BackgroundColor3 = if now then Color3.fromRGB(255, 246, 214) elseif taken then C.creamDown else Color3.fromRGB(255, 252, 243)
	end
	streakLabel.Text = if view.streak > 0 then `{view.streak} days so far` else "Come back any day"
	gift.set(if view.dailyReady then `CLAIM {view.dailyParts} PARTS` else "SEE YOU TOMORROW", if view.dailyReady then "brass" else nil, view.dailyReady)
end

local function build()
	screen = UiKit.screen("Goals", 30)
	local root = screen.root
	UiKit.backdrop(root, 0.06)
	UiKit.header(root, "GOALS", "Earn parts for your next kit", function()
		Goals.close()
	end)
	local page = UiKit.group({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.new(1, -40, 1, -106) }, root)
	UiKit.new("UISizeConstraint", { MaxSize = V2(1200, 620) }, page)

	local card = UiKit.card({ Size = UDim2.new(0, 296, 1, 0) }, page, 12)
	UiKit.new("UISizeConstraint", { MaxSize = V2(296, 470) }, card.holder)
	UiKit.text("SIGN-IN GIFT", { Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 34) }, card.body, "head", 24, C.paperInk)
	streakLabel = UiKit.text("", { Position = UDim2.fromOffset(18, 42), Size = UDim2.new(1, -36, 0, 22) }, card.body, "body", 15, C.paperMute)
	local grid = UiKit.group({ Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 1, -160) }, card.body)
	for i, parts in Rules.Streak.parts do
		local last = i == #Rules.Streak.parts
		local col, line = (i - 1) % 3, math.floor((i - 1) / 3)
		local box = UiKit.new("Frame", {
			Position = if last then UDim2.new(0, 3, 0.667, 3) else UDim2.new(col / 3, 3, line / 3, 3),
			Size = if last then UDim2.new(1, -6, 0.333, -6) else UDim2.new(0.333, -6, 0.333, -6),
		}, grid)
		UiKit.corner(box, 8)
		local stroke = UiKit.stroke(box, C.paperLine, 1.25)
		UiKit.text(`DAY {i}`, { Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 18) }, box, "body", 14, C.paperMute, "Center")
		local price = UiKit.price(tostring(parts), if last then 28 else 21, C.paperInk, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.new(1, 0, 1, -26) }, box)
		local tick = UiKit.group({ AnchorPoint = V2(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(18, 18) }, box)
		UiKit.new("Frame", { Position = UDim2.fromOffset(2, 9), Size = UDim2.fromOffset(8, 4), Rotation = 45, BackgroundColor3 = C.good }, tick)
		UiKit.new("Frame", { Position = UDim2.fromOffset(5, 7), Size = UDim2.fromOffset(14, 4), Rotation = -48, BackgroundColor3 = C.good }, tick)
		days[i] = { box = box, tick = tick, label = price.Label, stroke = stroke }
	end
	gift = UiKit.button({
		text = "",
		kind = "brass",
		size = 22,
		onClick = function()
			ask("ClaimDaily")
		end,
		props = { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 16, 1, -14), Size = UDim2.new(1, -32, 0, Ui.Touch) },
	}, card.body)

	local side = UiKit.group({ Position = UDim2.fromOffset(316, 0), Size = UDim2.new(1, -316, 1, 0) }, page)
	for i, spec in { { "today", "TODAY" }, { "week", "THIS WEEK" }, { "medals", "MEDALS" }, { "secrets", "SECRETS" } } do
		tabs[spec[1]] = UiKit.button({
			text = spec[2],
			size = 18,
			lip = 3,
			onClick = function()
				tab = spec[1]
				draw()
			end,
			props = { Name = "Tab" .. spec[1], Position = UDim2.fromOffset((i - 1) * 110, 0), Size = UDim2.fromOffset(103, 61) },
		}, side)
	end
	resetLabel = UiKit.text("", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(1, -460, 0, 61), TextWrapped = true }, side, "body", 15, C.mute, "Right")
	list = UiKit.new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 70),
		Size = UDim2.new(1, 0, 1, -70),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.brass,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, side)
	UiKit.pad(list, 4, 4)
	UiKit.list(list, false, 10)
	screen.show(false)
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
	UiKit.open("Goals", Goals.close, tabs.today.gui)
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
	build()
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
		if kind == "Results" and opened then
			draw()
		end
	end)
end

return Goals
