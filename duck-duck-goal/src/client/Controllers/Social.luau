--!strict
-- Quack, emotes and quick-chat (numbers and lists in Config.Social).
-- * Two small, see-through round buttons at the left screen edge, middle height: QUACK and a chat
--   bubble that folds out a panel of emotes and fixed phrases. Nothing near the touch controls.
--   On touch they sit side by side in the upper left (under MENU, out of the thumbstick's start
--   area), every button at least Config.Hud.TapMin across, and the gui uses the touch UIScale floor.
-- * PC: E quacks, G opens the panel, then 1-5 emotes and 6-0 phrases. Gamepad: d-pad up quacks,
--   d-pad left opens the panel (the first button gets gamepad selection).
-- * The server checks every request (Services/Social) and tells everyone; we animate that duck and
--   show a speech bubble over it. Emote animations are local and visual only: the duck's visual parts
--   are unwelded and posed relative to its collision sphere, then welded back exactly as they were.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Input = require(script.Parent:WaitForChild("Input"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local S = Config.Social
local H = Config.Hud
local player = Players.LocalPlayer
local FONT = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
local FUN = Font.fromEnum(Enum.Font.FredokaOne)
local WHITE = Color3.new(1, 1, 1)

local Social = {}

local match: Configuration
local emoteRemote: RemoteEvent
local chatRemote: RemoteEvent

----------------------------------------------------------------------------------------------------
-- Emote animation
----------------------------------------------------------------------------------------------------

type Piece = { Part: BasePart, Weld: WeldConstraint, Rel: CFrame }
type Playing = { Model: Model, Root: BasePart, Pieces: { Piece }, Id: string, Start: number, Time: number, Amp: number }
local playing: { [Model]: Playing } = {}

local TAU = math.pi * 2

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

-- offset of the duck's visuals from its collision sphere at time t (0..1) of an emote
local function pose(id: string, t: number, amp: number): CFrame
	local hopArc = math.sin(math.pi * t)
	if id == "Quack" then
		local tilt = math.sin(t * TAU) * 0.35 * (1 - t)
		return CFrame.new(0, 0.4 * hopArc, 0) * CFrame.Angles(tilt, 0, 0)
	elseif id == "Spin" then
		return CFrame.new(0, 1.5 * hopArc, 0) * CFrame.Angles(0, TAU * ease(t), 0)
	elseif id == "Flip" then
		return CFrame.new(0, 3 * hopArc, 0) * CFrame.Angles(TAU * ease(t), 0, 0)
	elseif id == "Dance" then
		local w = math.sin(t * 4 * TAU)
		return CFrame.new(0, 0.5 * math.abs(w), 0) * CFrame.Angles(0, 0, 0.35 * w)
	elseif id == "Hearts" then
		return CFrame.new(0, 0.6 * math.abs(math.sin(t * 3 * math.pi)), 0) * CFrame.Angles(0, 0.25 * math.sin(t * TAU), 0)
	elseif id == "Party" then
		return CFrame.new(0, 2 * math.abs(math.sin(t * TAU)), 0)
	elseif id == "Recoil" then
		-- head snaps back on contact and settles (Recoil strength is set per hit)
		-- the duck faces -Z, so a positive X turn tips the head up and back; snaps in over the
		-- first ~6% and eases out
		local a = amp * math.min(1, t * 16) * (1 - t) * (1 - t)
		return CFrame.new(0, 0.2 * a, 0) * CFrame.Angles(a, 0, 0)
	end
	return CFrame.identity
end

local function restore(p: Playing)
	playing[p.Model] = nil
	local rootCf = p.Root.CFrame
	-- back exactly where the weld had it, unanchored and welded again in the same step (so the
	-- anchored part never joins the duck's assembly)
	for _, piece in p.Pieces do
		local part = piece.Part
		if part.Parent then
			part.CFrame = rootCf * piece.Rel
			part.Anchored = false
			piece.Weld.Enabled = true
		end
	end
end

function Social.stopAll()
	for _, p in playing do
		restore(p)
	end
end

local function animate(model: Model, id: string, time: number, amp: number?)
	local root = model:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return
	end
	local old = playing[model]
	if old then
		restore(old)
	end
	local pieces: { Piece } = {}
	local inv = root.CFrame:Inverse()
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") and d.Enabled then
			local part: BasePart? = nil
			if d.Part0 == root and d.Part1 and d.Part1 ~= root then
				part = d.Part1
			elseif d.Part1 == root and d.Part0 and d.Part0 ~= root then
				part = d.Part0
			end
			if part and part:IsA("BasePart") and part.Massless and not part.CanCollide then
				table.insert(pieces, { Part = part, Weld = d, Rel = inv * part.CFrame })
			end
		end
	end
	if #pieces == 0 then
		return
	end
	for _, piece in pieces do
		piece.Weld.Enabled = false
		piece.Part.Anchored = true
	end
	playing[model] = { Model = model, Root = root, Pieces = pieces, Id = id, Start = os.clock(), Time = time, Amp = amp or 0 }
end

-- a quick head-back recoil when a duck hits the ball (from Juice); never interrupts an emote and
-- never starts during the goal celebration (the replay clones ducks then)
function Social.recoil(model: Model, angle: number, time: number)
	local cur = playing[model]
	if (cur and cur.Id ~= "Recoil") or match == nil or match:GetAttribute("State") ~= "Playing" then
		return
	end
	animate(model, "Recoil", time, angle)
end

local function stepAnimations()
	if next(playing) == nil then
		return
	end
	local now = os.clock()
	for model, p in playing do
		local t = (now - p.Start) / p.Time
		if t >= 1 or not model.Parent or not p.Root.Parent then
			restore(p)
		else
			local base = p.Root.CFrame * pose(p.Id, t, p.Amp)
			for _, piece in p.Pieces do
				piece.Part.CFrame = base * piece.Rel
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Bubbles and floating icons over a duck (under Workspace.LocalFx, hidden by the goal replay)
----------------------------------------------------------------------------------------------------

local bubbles: { [Model]: BillboardGui } = {}

local function fxFolder(): Instance
	return Workspace:FindFirstChild("LocalFx") or Workspace
end

local function teamColor(model: Model): Color3
	return if model:GetAttribute("Team") == "Red" then H.RedDot else H.BlueDot
end

local function bubble(model: Model, text: string, seconds: number)
	local root = model:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return
	end
	local old = bubbles[model]
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "SpeechBubble"
	bb.Adornee = root
	bb.Size = UDim2.fromOffset(170, 44)
	bb.StudsOffset = Vector3.new(0, S.BubbleOffset, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = S.BubbleMaxDistance
	local pill = Instance.new("TextLabel")
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromOffset(0, 36)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = WHITE
	pill.Text = text
	pill.TextColor3 = H.Navy
	pill.FontFace = FUN
	pill.TextSize = S.BubbleTextSize
	pill.Parent = bb
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = pill
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = pill
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = teamColor(model)
	st.Thickness = 3
	st.Parent = pill
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = pill
	bb.Parent = fxFolder()
	bubbles[model] = bb
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(seconds, function()
		if bubbles[model] ~= bb then
			return
		end
		bubbles[model] = nil
		local info = TweenInfo.new(0.25)
		TweenService:Create(pill, info, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		TweenService:Create(st, info, { Transparency = 1 }):Play()
		task.delay(0.3, function()
			bb:Destroy()
		end)
	end)
end

-- a few icons float up from the duck (hearts, confetti, music notes)
local function floaters(model: Model, icon: string, count: number)
	local root = model:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return
	end
	for i = 1, count do
		task.delay((i - 1) * 0.15, function()
			if not root.Parent then
				return
			end
			local bb = Instance.new("BillboardGui")
			bb.Adornee = root
			bb.Size = UDim2.fromOffset(36, 36)
			bb.StudsOffset = Vector3.new(math.random(-15, 15) / 10, 2.5, 0)
			bb.AlwaysOnTop = true
			bb.LightInfluence = 0
			bb.MaxDistance = S.BubbleMaxDistance
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.Text = icon
			l.TextScaled = true
			l.Parent = bb
			bb.Parent = fxFolder()
			local rise = TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(bb, rise, { StudsOffset = bb.StudsOffset + Vector3.new(0, 4, 0) }):Play()
			TweenService:Create(l, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.6), { TextTransparency = 1 }):Play()
			task.delay(1.05, function()
				bb:Destroy()
			end)
		end)
	end
end

local emoteById: { [string]: { Id: string, Icon: string, Name: string, Time: number } } = {}
for _, e in S.Emotes do
	emoteById[e.Id] = e
end

local goalAt = -math.huge

-- how long an emote may animate: during the goal celebration it must finish before the replay
-- clones the ducks (0 = don't animate, just show the bubble/icons)
local function animTime(want: number): number
	if match:GetAttribute("State") ~= "Goal" then
		return want
	end
	local left = goalAt + Config.Match.GoalCelebration - 0.15 - os.clock()
	return if left < 0.3 then 0 else math.min(want, left)
end

local function onEmotePlayed(model: Model, id: string)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or type(id) ~= "string" then
		return
	end
	if match:GetAttribute("State") == "Replay" then
		return
	end
	local root = model:FindFirstChild("Root")
	if id == "Quack" then
		local qt = animTime(S.QuackTime)
		if qt > 0 then
			animate(model, "Quack", qt)
		end
		bubble(model, "QUACK!", 1.1)
		if root and root:IsA("BasePart") then
			Audio.playAt("Quack", root.Position)
		end
		return
	end
	local e = emoteById[id]
	if not e then
		return
	end
	local et = animTime(e.Time)
	if et > 0 then
		animate(model, id, et)
	end
	if id == "Hearts" then
		floaters(model, e.Icon, 5)
	elseif id == "Party" then
		floaters(model, e.Icon, 4)
	elseif id == "Dance" then
		floaters(model, "🎵", 4)
	end
	if root and root:IsA("BasePart") then
		Audio.playAt("Emote", root.Position)
	end
end

local function onChatShown(model: Model, index: number)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or type(index) ~= "number" then
		return
	end
	local text = S.Phrases[index]
	if text and match:GetAttribute("State") ~= "Replay" then
		bubble(model, text, S.BubbleTime)
	end
end

----------------------------------------------------------------------------------------------------
-- Buttons and the fold-out panel
----------------------------------------------------------------------------------------------------

local gui: ScreenGui
local column: Frame
local panel: Frame
local quackButton: TextButton
local chatButton: TextButton
local firstPanelButton: GuiObject? = nil
local panelOpenedAt = 0
local lastQuack = -math.huge
local lastEmote = -math.huge
local lastChat = -math.huge

local function textSize(): number
	return math.max(S.TextSize, if Input.Touch then H.TouchMinTextSize else H.MinTextSize)
end

local function round(parent: Instance, radius: UDim?)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(1, 0)
	c.Parent = parent
end

local function setPanel(open: boolean)
	panel.Visible = open
	if open then
		panelOpenedAt = os.clock()
		if UserInputService.GamepadEnabled and firstPanelButton then
			GuiService.SelectedObject = firstPanelButton
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
end

local function flashButton(b: GuiObject)
	local scale = b:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 0.85
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

function Social.quack()
	local now = os.clock()
	if now - lastQuack < S.QuackCooldown or not DuckControl.Duck then
		return
	end
	lastQuack = now
	flashButton(quackButton)
	emoteRemote:FireServer("Quack")
end

function Social.emote(id: string)
	local now = os.clock()
	if now - lastEmote < S.EmoteCooldown or not DuckControl.Duck then
		return
	end
	lastEmote = now
	emoteRemote:FireServer(id)
	setPanel(false)
end

function Social.say(index: number)
	local now = os.clock()
	if now - lastChat < S.ChatCooldown or not DuckControl.Duck then
		return
	end
	lastChat = now
	chatRemote:FireServer(index)
	setPanel(false)
end

local BUTTON = if Input.Touch then math.max(S.ButtonSize, H.TapMin) else S.ButtonSize

local function roundButton(parent: Instance, icon: string, key: string?, at: Vector2): TextButton
	local size = BUTTON
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Size = UDim2.fromOffset(size, size)
	b.Position = UDim2.fromOffset(at.X, at.Y)
	b.BackgroundColor3 = H.Navy
	b.BackgroundTransparency = 0.45
	b.Text = icon
	b.TextSize = math.floor(size * 0.5)
	b.TextColor3 = WHITE
	b.Selectable = true
	b.Parent = parent
	round(b)
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = WHITE
	st.Transparency = 0.6
	st.Thickness = 1.5
	st.Parent = b
	local sc = Instance.new("UIScale")
	sc.Parent = b
	if key and not Input.Touch then
		local k = Instance.new("TextLabel")
		k.AnchorPoint = Vector2.new(1, 1)
		k.Position = UDim2.new(1, 4, 1, 4)
		k.Size = UDim2.fromOffset(22, 22)
		k.BackgroundColor3 = WHITE
		k.Text = key
		k.TextColor3 = H.Navy
		k.FontFace = FONT
		k.TextSize = 15
		k.Parent = b
		round(k, UDim.new(0, 6))
	end
	return b
end

local function buildUi()
	gui = Instance.new("ScreenGui")
	gui.Name = "Social"
	gui.ResetOnSpawn = false
	-- over the HUD (5) so the open panel isn't covered by the shot feed; the panel stays on the left,
	-- nowhere near the HUD's touch buttons (bottom-right)
	gui.DisplayOrder = 6
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui

	local size = BUTTON
	local gap = 10
	local touch = Input.Touch
	column = Instance.new("Frame")
	column.Name = "Buttons"
	column.BackgroundTransparency = 1
	if touch then
		-- side by side under the MENU button, upper half of the screen
		column.AnchorPoint = Vector2.zero
		column.Position = UDim2.fromOffset(S.EdgeX, S.TouchTop)
		column.Size = UDim2.fromOffset(size * 2 + gap, size)
	else
		column.AnchorPoint = Vector2.new(0, 0.5)
		column.Position = UDim2.new(0, S.EdgeX, S.CenterY, 0)
		column.Size = UDim2.fromOffset(size, size * 2 + gap)
	end
	column.Parent = gui
	quackButton = roundButton(column, "🦆", "E", Vector2.zero)
	quackButton.Name = "Quack"
	chatButton = roundButton(column, "💬", "G", if touch then Vector2.new(size + gap, 0) else Vector2.new(0, size + gap))
	chatButton.Name = "Chat"
	quackButton.Activated:Connect(Social.quack)
	chatButton.Activated:Connect(function()
		setPanel(not panel.Visible)
	end)

	-- the panel: emotes in a row, phrases below
	local ts = textSize()
	local cell = if touch then math.max(S.EmoteCell, H.TapMin) else S.EmoteCell
	local pad = 10
	local phraseH = math.max(34, ts + 14, if touch then H.TapMin else 0)
	-- touch: phrases in two columns so the taller rows still fit a phone's height
	local cols = if touch then 2 else 1
	local rows = math.ceil(#S.Phrases / cols)
	local width = pad * 2 + #S.Emotes * cell + (#S.Emotes - 1) * 6
	local colW = (width - pad * 2 - (cols - 1) * 6) / cols
	local height = pad * 2 + cell + 8 + rows * (phraseH + 6) - 6
	panel = Instance.new("Frame")
	panel.Name = "Panel"
	if touch then
		-- to the right of the buttons, top-aligned with them
		panel.AnchorPoint = Vector2.zero
		panel.Position = UDim2.fromOffset(S.EdgeX + size * 2 + gap + 12, S.TouchTop)
	else
		panel.AnchorPoint = Vector2.new(0, 0.5)
		panel.Position = UDim2.new(0, S.EdgeX + size + 12, S.CenterY, 0)
	end
	panel.Size = UDim2.fromOffset(width, height)
	panel.BackgroundColor3 = H.Navy
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Active = true -- taps on the panel don't reach the thumbstick
	panel.Parent = gui
	round(panel, UDim.new(0, 16))

	for i, e in S.Emotes do
		local b = Instance.new("TextButton")
		b.Name = e.Id
		b.AutoButtonColor = true
		b.Size = UDim2.fromOffset(cell, cell)
		b.Position = UDim2.fromOffset(pad + (i - 1) * (cell + 6), pad)
		b.BackgroundColor3 = Color3.fromRGB(70, 78, 120)
		b.Text = e.Icon
		b.TextSize = math.floor(cell * 0.52)
		b.Selectable = true
		b.Parent = panel
		round(b, UDim.new(0, 12))
		if i == 1 then
			firstPanelButton = b
		end
		if not Input.Touch then
			local k = Instance.new("TextLabel")
			k.BackgroundTransparency = 1
			k.AnchorPoint = Vector2.new(1, 1)
			k.Position = UDim2.new(1, -3, 1, 0)
			k.Size = UDim2.fromOffset(16, 16)
			k.Text = tostring(i)
			k.TextColor3 = WHITE
			k.TextTransparency = 0.2
			k.FontFace = FONT
			k.TextSize = 15
			k.Parent = b
		end
		local id = e.Id
		b.Activated:Connect(function()
			Social.emote(id)
		end)
	end
	for i, phrase in S.Phrases do
		local b = Instance.new("TextButton")
		b.Name = "Phrase" .. i
		b.AutoButtonColor = true
		local col = (i - 1) % cols
		local r = (i - 1) // cols
		b.Size = UDim2.fromOffset(colW, phraseH)
		b.Position = UDim2.fromOffset(pad + col * (colW + 6), pad + cell + 8 + r * (phraseH + 6))
		b.BackgroundColor3 = WHITE
		b.Text = if Input.Touch then phrase else string.format("%s   <font transparency=\"0.5\">%d</font>", phrase, (#S.Emotes + i) % 10)
		b.RichText = true
		b.TextColor3 = H.Navy
		b.FontFace = FONT
		b.TextSize = ts
		b.Selectable = true
		b.Parent = panel
		round(b)
		b.Activated:Connect(function()
			Social.say(i)
		end)
	end

	gui.Parent = player:WaitForChild("PlayerGui")
	local function rescale()
		local v = gui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		uiScale.Scale = Input.uiScale(v, H.ScaleMin)
	end
	rescale()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
end

-- shown only while we have a duck in a live match (not on the home screen, not in the replay)
local function shouldShow(): boolean
	local st = match:GetAttribute("State")
	return DuckControl.Duck ~= nil
		and player:GetAttribute("InMatch") ~= false
		and st ~= "Replay"
		and st ~= "Waiting"
		and st ~= "Tutorial"
end

local NUMBER_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
}

local function onInput(io: InputObject, processed: boolean)
	if processed or not gui.Enabled then
		return
	end
	local k = io.KeyCode
	if io.UserInputType == Enum.UserInputType.Keyboard then
		if k == Enum.KeyCode.E then
			Social.quack()
		elseif k == Enum.KeyCode.G then
			setPanel(not panel.Visible)
		elseif panel.Visible and NUMBER_KEYS[k] then
			local n = NUMBER_KEYS[k]
			if n <= #S.Emotes then
				Social.emote(S.Emotes[n].Id)
			elseif n - #S.Emotes <= #S.Phrases then
				Social.say(n - #S.Emotes)
			end
		end
	elseif io.UserInputType == Enum.UserInputType.Gamepad1 then
		if k == Enum.KeyCode.DPadUp then
			Social.quack()
		elseif k == Enum.KeyCode.DPadLeft then
			setPanel(not panel.Visible)
		end
	end
end

function Social.start()
	match = ReplicatedStorage:WaitForChild("Match") :: Configuration
	emoteRemote = Net.get(Net.Feel.Emote)
	chatRemote = Net.get(Net.Feel.QuickChat)
	buildUi()

	Net.get(Net.Feel.EmotePlayed).OnClientEvent:Connect(onEmotePlayed)
	Net.get(Net.Feel.ChatShown).OnClientEvent:Connect(onChatShown)
	UserInputService.InputBegan:Connect(onInput)
	-- pose every rendered frame so the visuals follow the duck smoothly
	RunService.RenderStepped:Connect(stepAnimations)

	-- the goal replay clones the ducks GoalCelebration after the goal: put every duck back together first
	local goalToken = 0
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		goalAt = os.clock()
		goalToken += 1
		local token = goalToken
		task.delay(math.max(0, Config.Match.GoalCelebration - 0.1), function()
			if token == goalToken then
				Social.stopAll()
			end
		end)
	end)
	match:GetAttributeChangedSignal("State"):Connect(function()
		if match:GetAttribute("State") == "Replay" then
			Social.stopAll()
			for model, bb in bubbles do
				bb:Destroy()
				bubbles[model] = nil
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.25)
			local show = shouldShow()
			if gui.Enabled ~= show then
				gui.Enabled = show
				if not show then
					setPanel(false)
				end
			end
			if panel.Visible and os.clock() - panelOpenedAt > S.PanelAutoClose then
				setPanel(false)
			end
		end
	end)
end

return Social
