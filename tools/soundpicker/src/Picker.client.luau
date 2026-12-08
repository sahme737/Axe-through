--!strict
-- Axe Through sound picker: press Play in Studio, click a numbered button to
-- hear an option, click "Pick" to choose it. "Show picks" lists your choices
-- as text to copy and paste back to Claude (also printed to Output).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

type Option = { Id: number, Name: string, Info: string? }
type Slot = { Slot: string, Hint: string, Options: { Option } }
local slots = require(ReplicatedStorage:WaitForChild("Candidates") :: ModuleScript) :: { Slot }

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "SoundPicker"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local DARK = Color3.fromRGB(30, 34, 44)
local ROW = Color3.fromRGB(44, 50, 64)
local BTN = Color3.fromRGB(70, 82, 104)
local PLAYING = Color3.fromRGB(255, 170, 40)
local PICKED = Color3.fromRGB(60, 190, 90)

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = DARK
bg.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 50)
title.Position = UDim2.fromOffset(10, 6)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 26
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "Axe Through sound picker: click a number to listen, then Pick"
title.Parent = bg

local list = Instance.new("ScrollingFrame")
list.Size = UDim2.new(1, -20, 1, -130)
list.Position = UDim2.fromOffset(10, 60)
list.BackgroundTransparency = 1
list.ScrollBarThickness = 12
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = bg
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local current: Sound? = nil
local currentBtn: TextButton? = nil
local currentColor = BTN
local picks: { [string]: Option } = {}

local function stop()
	if current then
		current:Stop()
		current:Destroy()
		current = nil
	end
	if currentBtn then
		currentBtn.BackgroundColor3 = currentColor
		currentBtn = nil
	end
end

local function play(opt: Option, btn: TextButton)
	local same = currentBtn == btn
	stop()
	if same then
		return -- second click stops it
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. tostring(opt.Id)
	s.Volume = 0.6
	s.Parent = SoundService
	s.Ended:Connect(function()
		if current == s then
			stop()
		end
	end)
	current = s
	currentBtn = btn
	currentColor = btn.BackgroundColor3
	btn.BackgroundColor3 = PLAYING
	s:Play()
end

local function button(parent: Instance, text: string, w: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w, 40)
	b.BackgroundColor3 = BTN
	b.Font = Enum.Font.GothamBold
	b.TextSize = 20
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = text
	b.AutoButtonColor = true
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = b
	b.Parent = parent
	return b
end

for i, slot in slots do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -16, 0, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundColor3 = ROW
	row.Parent = list
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.Parent = row
	local rl = Instance.new("UIListLayout")
	rl.Padding = UDim.new(0, 6)
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row

	local head = Instance.new("TextLabel")
	head.LayoutOrder = 0
	head.Size = UDim2.new(1, -10, 0, 30)
	head.BackgroundTransparency = 1
	head.Font = Enum.Font.GothamBold
	head.TextSize = 22
	head.TextColor3 = Color3.new(1, 1, 1)
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.RichText = true
	head.Text = string.format("%s  <font color=\"#aab4c8\" size=\"18\">%s</font>", slot.Slot, slot.Hint)
	head.Parent = row

	local status = Instance.new("TextLabel")
	status.LayoutOrder = 99
	status.Size = UDim2.new(1, -10, 0, 22)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.Gotham
	status.TextSize = 18
	status.TextColor3 = Color3.fromRGB(170, 230, 180)
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Text = "Not picked yet"
	status.Parent = row

	local pickBtns: { TextButton } = {}
	for n, opt in slot.Options do
		local line = Instance.new("Frame")
		line.LayoutOrder = n
		line.Size = UDim2.new(1, -10, 0, 40)
		line.BackgroundTransparency = 1
		line.Parent = row
		local ll = Instance.new("UIListLayout")
		ll.FillDirection = Enum.FillDirection.Horizontal
		ll.Padding = UDim.new(0, 8)
		ll.VerticalAlignment = Enum.VerticalAlignment.Center
		ll.Parent = line
		local p = button(line, "Play " .. n, 70)
		p.LayoutOrder = 1
		local k = button(line, "Pick", 70)
		k.LayoutOrder = 2
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -170, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 18
		lbl.TextColor3 = Color3.fromRGB(220, 226, 236)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.LayoutOrder = 3
		lbl.Text = opt.Name .. (if opt.Info then "  ·  " .. opt.Info else "")
		lbl.Parent = line
		table.insert(pickBtns, k)
		p.Activated:Connect(function()
			play(opt, p)
		end)
		k.Activated:Connect(function()
			if picks[slot.Slot] == opt then
				picks[slot.Slot] = nil
				k.BackgroundColor3 = BTN
				status.Text = "Not picked yet"
				return
			end
			for _, other in pickBtns do
				other.BackgroundColor3 = BTN
			end
			picks[slot.Slot] = opt
			k.BackgroundColor3 = PICKED
			status.Text = string.format("Picked #%d: %s", n, opt.Name)
		end)
	end
end

-- bottom bar
local stopAll = button(bg, "Stop sound", 180)
stopAll.Position = UDim2.new(0, 10, 1, -60)
stopAll.Activated:Connect(stop)

local show = button(bg, "Show picks", 180)
show.Position = UDim2.new(0, 200, 1, -60)
show.BackgroundColor3 = PICKED

local box = Instance.new("TextBox")
box.Visible = false
box.Size = UDim2.new(0.6, 0, 0.6, 0)
box.Position = UDim2.fromScale(0.2, 0.15)
box.BackgroundColor3 = Color3.fromRGB(250, 250, 250)
box.TextColor3 = Color3.new(0, 0, 0)
box.Font = Enum.Font.Code
box.TextSize = 18
box.ClearTextOnFocus = false
box.MultiLine = true
box.TextEditable = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.Parent = bg

show.Activated:Connect(function()
	if box.Visible then
		box.Visible = false
		show.Text = "Show picks"
		return
	end
	local lines = { "Copy all of this (Ctrl+A, Ctrl+C) and paste it to Claude:", "" }
	for _, slot in slots do
		local opt = picks[slot.Slot]
		table.insert(lines, string.format("%s %s", slot.Slot, if opt then tostring(opt.Id) else "(none)"))
	end
	box.Text = table.concat(lines, "\n")
	print(box.Text)
	box.Visible = true
	show.Text = "Hide picks"
end)
