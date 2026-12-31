--!strict
-- Player settings and their page, which is also the pause screen during a match.
--   Settings.get(key)            key from Config.Ui.Settings
--   Settings.set(key, value)     applies now, saves to the profile a moment later
--   Settings.onChange(key, fn)   fn(value) now and on every change
--   Settings.open() / Settings.close()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Missions = require(ReplicatedStorage.Shared.Config.Missions)
local Ui = require(ReplicatedStorage.Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local Settings = {}

local ctx: any
local values: { [string]: any } = {}
local listeners: { [string]: { (any) -> () } } = {}
local touched: { [string]: boolean } = {} -- changed here since the last save: the server's copy must not undo it
local refresh: { [string]: (any) -> () } = {}
local screen: UiKit.Screen
local firstControl: any
local keysBox: any
local keyCaps: { [string]: any } = {}
local leaveButton: UiKit.Button
local hideButton: UiKit.Button
local storyButton: UiKit.Button
local endButton: UiKit.Button -- the last film, for who has seen it
local codeResult: any
local opened = false

for _, def in Ui.Settings do
	values[def.key] = def.default
	listeners[def.key] = {}
end

local chosen = false -- they have set "Shoot when locked" themselves
function Settings.get(key: string): any
	if key == "AutoFire" and not chosen then
		return Missions.Controls.autoFire[UiKit.device()] == true -- until then it goes with what is in your hands
	end
	return values[key]
end

function Settings.onChange(key: string, fn: (any) -> ())
	table.insert(listeners[key], fn)
	fn(values[key])
end

local function apply(key: string, value: any)
	if key == "AutoFire" then
		chosen = true
	end
	local same = values[key] == value
	values[key] = value
	if same and key ~= "AutoFire" then
		return
	end
	if refresh[key] then
		refresh[key](value)
	end
	for _, fn in listeners[key] do
		fn(value)
	end
end

function Settings.set(key: string, value: any)
	apply(key, value)
	if touched[key] then
		return
	end
	touched[key] = true
	-- one save for a whole slider drag
	task.delay(0.8, function()
		touched[key] = nil
		UiKit.action("SetSetting", { key = key, value = values[key] }, true)
	end)
end

-- Controls ------------------------------------------------------------------------------------------------

local function switch(row: any, key: string)
	local hit = UiKit.new("TextButton", { Name = key, Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1) }, row)
	local groove = UiKit.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(78, 38), BackgroundColor3 = C.good }, hit)
	UiKit.corner(groove)
	UiKit.stroke(groove, C.light, 1, 0.6)
	local word = UiKit.text("", { Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0) }, groove, "head", 16, C.light)
	local knob = UiKit.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.new(1, 1, 1) }, groove)
	UiKit.corner(knob)
	UiKit.gradient(knob, Color3.new(1, 1, 1), C.creamDown)
	UiKit.stroke(knob, C.light, 1, 0.6)
	refresh[key] = function(on)
		UiKit.tween(knob, Ui.Time.fast, { Position = if on then UDim2.new(1, -35, 0.5, 0) else UDim2.new(0, 3, 0.5, 0) })
		groove.BackgroundColor3 = if on then C.brass else C.navyUp
		word.Text = if on then "ON" else "OFF"
		word.TextXAlignment = if on then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	end
	hit.Activated:Connect(function()
		UiKit.sound("UiTap")
		Settings.set(key, not Settings.get(key))
	end)
	return hit
end

local function slider(row: any, key: string)
	local function step(text: string, delta: number, x: number)
		return UiKit.button({
			text = text,
			kind = "navy",
			size = 26,
			lip = 3,
			onClick = function()
				Settings.set(key, math.clamp(math.floor((values[key] + delta) * 10 + 0.5) / 10, 0, 1))
			end,
			props = { AnchorPoint = Vector2.new(x, 1), Position = UDim2.fromScale(x, 1), Size = UDim2.fromOffset(61, 61) },
		}, row)
	end
	local less = step("-", -0.1, 0)
	step("+", 0.1, 1)
	local hit = UiKit.new("TextButton", { Name = key, Text = "", Selectable = false, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, -148, 0, 61) }, row)
	local bar = UiKit.bar({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 14) }, hit, C.brassUp, C.brass, true)
	local knob = UiKit.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Color3.new(1, 1, 1) }, hit)
	UiKit.corner(knob)
	UiKit.gradient(knob, C.brassUp, C.brass)
	UiKit.stroke(knob, C.brassDown, 1.5)
	refresh[key] = function(v)
		bar.set(v, true)
		knob.Position = UDim2.fromScale(v, 0.5)
	end
	local drag: InputObject? = nil
	local function follow(input: InputObject)
		local size = hit.AbsoluteSize.X
		if size > 0 then
			local v = math.clamp((input.Position.X - hit.AbsolutePosition.X) / size, 0, 1)
			Settings.set(key, math.floor(v * 20 + 0.5) / 20)
		end
	end
	hit.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			drag = input
			follow(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseMovement) then
			follow(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then
			drag = nil
		end
	end)
	return less.gui
end

local function choice(row: any, key: string, options: { string })
	local box = UiKit.group({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -9, 1, 0), Size = UDim2.new(1, 18, 0, 61) }, row)
	local buttons: { [string]: UiKit.Button } = {}
	for i, option in options do
		buttons[option] = UiKit.button({
			text = if option == "Medium" then "MID" else string.upper(option),
			size = 17,
			lip = 3,
			onClick = function()
				Settings.set(key, option)
			end,
			props = { Position = UDim2.new((i - 1) / #options, 2, 0, 0), Size = UDim2.new(1 / #options, -4, 1, 0) },
		}, box)
	end
	refresh[key] = function(value)
		for option, button in buttons do
			button.set(nil, if option == value then "brass" else "navy")
		end
	end
	return buttons[options[1]].gui
end

-- Page -----------------------------------------------------------------------------------------------------

local ROW = { switch = 62, slider = 96, choice = 96 }

local function build()
	screen = UiKit.screen("Settings", 60)
	local root = screen.root
	UiKit.backdrop(root, 0.06)
	local header = UiKit.header(root, "SETTINGS", "Make it yours", function()
		Settings.close()
	end)
	leaveButton = UiKit.button({
		text = "LEAVE",
		kind = "red",
		size = 20,
		onClick = function()
			Settings.close()
			ctx.Home.leave()
		end,
		props = { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -286, 0, 8), Size = UDim2.fromOffset(156, Ui.Touch), Visible = false },
	}, header.gui)

	hideButton = UiKit.button({
		text = "HIDE BUTTONS",
		kind = "navy",
		size = 20,
		onClick = function()
			Settings.close()
			ctx.Home.hideButtons()
		end,
		props = { Name = "Hide", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -286, 0, 8), Size = UDim2.fromOffset(156, Ui.Touch), Visible = false },
	}, header.gui)

	local page = UiKit.group({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.new(1, -40, 1, -108) }, root)
	UiKit.new("UISizeConstraint", { MaxSize = Vector2.new(1200, 540) }, page)
	for i, name in { "Flying", "Comfort", "Sound" } do
		local card = UiKit.card({ Position = UDim2.new((i - 1) / 3, if i == 1 then 0 else 6 * (i - 1), 0, 0), Size = UDim2.new(1 / 3, -12, 1, 0) }, page, 12)
		UiKit.text(string.upper(name), { Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 34) }, card.body, "head", Ui.Text.big + 2, C.light)
		UiKit.rule({ Position = UDim2.fromOffset(18, 47), Size = UDim2.new(1, -36, 0, 2) }, card.body, C.light, 0.7)
		local y = 54
		for _, def in Ui.Settings do
			if def.group == name then
				local tall = (ROW :: any)[def.kind]
				local row = UiKit.group({ Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, tall) }, card.body)
				UiKit.text(def.label, { Size = if def.kind == "switch" then UDim2.new(1, -84, 1, 0) else UDim2.new(1, 0, 0, 32), TextWrapped = true }, row, "body", Ui.Text.body - 1, C.light)
				local control = if def.kind == "switch" then switch(row, def.key) elseif def.kind == "slider" then slider(row, def.key) else choice(row, def.key, def.options or {})
				firstControl = firstControl or control
				refresh[def.key](values[def.key])
				local gap = if name ~= "Sound" then 2 else 9 -- five rows and the keys, against a phone's height
				UiKit.rule({ Position = UDim2.fromOffset(18, y + tall + gap // 2), Size = UDim2.new(1, -36, 0, 1) }, card.body)
				y += tall + gap
			end
		end
		if name == "Flying" then
			keysBox = UiKit.group({ Position = UDim2.fromOffset(18, y + 6), Size = UDim2.new(1, -36, 0, 100) }, card.body)
			for n, what in { "fire", "lock", "special", "speed", "boost", "roll" } do
				local cell = UiKit.group({ Position = UDim2.new(((n - 1) % 2) / 2, 0, 0, math.floor((n - 1) / 2) * 34), Size = UDim2.new(0.5, -8, 0, 32) }, keysBox)
				UiKit.text(if what == "special" then "Missile" else string.upper(string.sub(what, 1, 1)) .. string.sub(what, 2), { Size = UDim2.new(1, -62, 1, 0) }, cell, "body", 16, C.mute)
				keyCaps[what] = UiKit.key("", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(62, 28) }, cell)
			end
		end
		if name == "Comfort" then
			storyButton = UiKit.button({
				text = "WATCH THE STORY",
				kind = "navy",
				size = 20,
				onClick = function()
					Settings.close()
					ctx.Cutscene.again("opening")
				end,
				props = { Name = "Story", Position = UDim2.fromOffset(18, y + 2), Size = UDim2.new(1, -36, 0, Ui.Touch), Visible = false },
			}, card.body)
			endButton = UiKit.button({
				text = "THE ENDING",
				kind = "navy",
				size = 20,
				onClick = function()
					Settings.close()
					ctx.Cutscene.again("epilogue")
				end,
				props = { Name = "Ending", Position = UDim2.new(0.5, 4, 0, y + 2), Size = UDim2.new(0.5, -22, 0, Ui.Touch), Visible = false },
			}, card.body)
		end
		if name == "Sound" then
			UiKit.text("Got a code?", { Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, 34) }, card.body, "body", Ui.Text.body - 1, C.light)
			local field = UiKit.new("Frame", { Position = UDim2.fromOffset(18, y + 35), Size = UDim2.new(1, -124, 0, 58), BackgroundColor3 = C.groove }, card.body)
			UiKit.corner(field, 8)
			UiKit.stroke(field, C.mute, 1.5, 0.4)
			local typed = UiKit.new("TextBox", {
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -20, 1, 0),
				Text = "",
				PlaceholderText = "Type it here",
				PlaceholderColor3 = C.mute,
				ClearTextOnFocus = false,
				FontFace = UiKit.font("body"),
				TextSize = Ui.Text.body,
				TextColor3 = C.light,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, field)
			local busy = false
			UiKit.button({
				text = "USE",
				kind = "brass",
				size = 20,
				onClick = function()
					local code = string.upper((string.gsub(typed.Text, "%s", "")))
					if busy or code == "" then
						return
					end
					busy = true
					local answer = UiKit.action("RedeemCode", { code = string.sub(code, 1, 40) }, true)
					busy = false
					codeResult.Text = if answer.ok then "Done! Check your coins." else tostring(answer.error or "That code does not work")
					codeResult.TextColor3 = if answer.ok then C.goodUp else C.hurtText
					UiKit.sound(if answer.ok then "UiClaim" else "UiError")
					if answer.ok then
						typed.Text = ""
					end
				end,
				props = { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, y + 34), Size = UDim2.fromOffset(80, 62) },
			}, card.body)
			codeResult = UiKit.text("", { Position = UDim2.fromOffset(18, y + 97), Size = UDim2.new(1, -36, 0, 24) }, card.body, "body", Ui.Text.tiny, C.mute)
		end
	end
	screen.show(false)
end

function Settings.isOpen(): boolean
	return opened
end

-- What the buttons do, for whatever is in your hands
local function drawKeys()
	local keys: any = (Ui.Keys :: any)[UiKit.device()]
	keysBox.Visible = keys ~= nil and screen.height > 630 -- no room for them on anything lower
	refresh.AutoFire(Settings.get("AutoFire"))
	for what, cap in keyCaps do
		cap.Label.Text = if keys then keys[what] else ""
	end
end

function Settings.open()
	if opened then
		return
	end
	opened = true
	leaveButton.gui.Visible = ctx.Home.flying()
	hideButton.gui.Visible = ctx.Home.isOpen()
	storyButton.gui.Visible = ctx.Home.isOpen() and ctx.Cutscene ~= nil
	local both = storyButton.gui.Visible and ctx.Cutscene.hasSeen("epilogue") == true
	endButton.gui.Visible = both
	storyButton.gui.Size = if both then UDim2.new(0.5, -22, 0, Ui.Touch) else UDim2.new(1, -36, 0, Ui.Touch)
	storyButton.label.Text = if both then "THE STORY" else "WATCH THE STORY"
	drawKeys()
	codeResult.Text = ""
	screen.show(true)
	UiKit.sound("UiOpen")
	UiKit.open("Settings", Settings.close, firstControl)
end

function Settings.close()
	if not opened then
		return
	end
	opened = false
	screen.show(false)
	UiKit.closed("Settings")
	ctx.Home.refocus()
end

function Settings.init(context: any)
	ctx = context
	UiKit.start(context)
	build()
	UiKit.onProfile(function(view)
		for key, value in view.settings do
			if values[key] ~= nil and not touched[key] and typeof(value) == typeof(values[key]) then
				apply(key, value)
			end
		end
	end)
end

function Settings.start(_context: any)
	ctx.Input.onKind(function()
		if opened then
			drawKeys()
		end
	end)
	for _, bus in { "Music", "Sfx" } do
		Settings.onChange(bus, function(value)
			ctx.Audio.setVolume(bus, value)
		end)
	end
end

return Settings
