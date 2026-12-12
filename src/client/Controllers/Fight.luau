--!strict
-- Fight pack, client side (docs/PLAN_FIGHT.md): the THROW button (also F on a
-- keyboard, X on a gamepad), everyone's thrown axes (drawn by AxeOrbit), and the
-- "STAGGER!" / "WEAK SPOT" feedback. The server picks targets and deals all damage.
-- Punchy boss fights (docs/PLAN_BOSS.md): the roar into a new phase, GIANT axes from
-- power orbs, and the big finish (K.O., loot fountain, time and grade card).
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local AxeOrbit = require(script.Parent.AxeOrbit)
local Intro = require(script.Parent.Intro)
local CameraRig = require(script.Parent.CameraRig)

local Fight = {}

local P = Config.Palette
local T = Config.Fight.Throw
local player = Players.LocalPlayer
local ACTION = "AxeThrow"
local DESIGN_SIZE = 104 -- desktop button, design px (x the HUD's UIScale)

local gui: ScreenGui
local button: TextButton
local shade: Frame
local countdown: TextLabel
local keyHint: TextLabel
local glow: UIStroke
local lastSent = -math.huge
local hinted = false
local monsterNear = false

local function readyAt(): number
	local at = player:GetAttribute("ThrowReady")
	return if type(at) == "number" then at else 0
end

local function inLane(): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and (hrp :: BasePart).Position.Z >= Config.World.ReturnLineZ
end

local function throw()
	local now = os.clock()
	if not gui.Enabled or now - lastSent < 0.25 or workspace:GetServerTimeNow() < readyAt() - 0.1 then
		return
	end
	lastSent = now
	Net.get(Net.ToServer.Throw):FireServer()
end

----------------------------------------------------------------------
-- Button: next to the jump button on touch screens (never over it), bottom-right
-- on a computer
----------------------------------------------------------------------
local function jumpButton(): GuiObject?
	local touch = player:FindFirstChildOfClass("PlayerGui")
	local tg = touch and touch:FindFirstChild("TouchGui")
	local frame = tg and tg:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	return if jump and jump:IsA("GuiObject") and jump.Visible then jump else nil
end

local placedByJump = false
local function place()
	local jump = jumpButton()
	if not jump and UserInputService.TouchEnabled then
		-- touch screen, jump button hidden or not built yet: keep the last spot next to
		-- it, or a safe one well clear of where it sits (never the bottom-right corner)
		if not placedByJump then
			button.Size = UDim2.fromOffset(72, 72)
			button.AnchorPoint = Vector2.new(0.5, 0.5)
			button.Position = UDim2.new(1, -190, 1, -175)
			keyHint.Visible = false
			local label = button:FindFirstChild("Label")
			if label and label:IsA("TextLabel") then
				label.Visible = false
			end
		end
		return
	end
	if jump then
		placedByJump = true
		local size = math.max(jump.AbsoluteSize.X, 64)
		local centre = jump.AbsolutePosition + jump.AbsoluteSize / 2
		button.Size = UDim2.fromOffset(size, size)
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		-- up and to the left of the jump button, a thumb's reach away
		button.Position = UDim2.fromOffset(centre.X - size * 1.15, centre.Y - size * 0.85)
		keyHint.Visible = false
		-- small buttons show the axe only (the label would be under the 22 px minimum)
		local label = button:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Visible = size >= 90
		end
	else
		local root = Hud.root()
		local scale = root and root:FindFirstChildOfClass("UIScale")
		local s = if scale then scale.Scale else 1
		local size = DESIGN_SIZE * s
		button.Size = UDim2.fromOffset(size, size)
		button.AnchorPoint = Vector2.new(1, 1)
		button.Position = UDim2.new(1, -28 * s, 1, -36 * s)
		keyHint.Visible = UserInputService.KeyboardEnabled
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ThrowGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	button = Instance.new("TextButton")
	button.Name = "Throw"
	button.Text = ""
	button.AutoButtonColor = true
	button.BackgroundColor3 = Color3.new(1, 1, 1)
	button.Parent = gui
	Ui.corner(button, 999)
	glow = Ui.stroke(button, 3, P.UiStroke, true) :: any
	Ui.gradient(button, Color3.fromRGB(255, 160, 60), Color3.fromRGB(230, 70, 40), 90)
	Ui.icon(button, "Axe", UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.19, 0.06), 2)
	local label = Ui.text(button, { Text = "THROW", Size = UDim2.fromScale(0.9, 0.3), Position = UDim2.fromScale(0.05, 0.64), Stroke = 2, ZIndex = 3 })
	label.Name = "Label"
	shade = Instance.new("Frame")
	shade.Name = "Cooldown"
	shade.AnchorPoint = Vector2.new(0, 0)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.ZIndex = 4
	shade.Parent = button
	Ui.corner(shade, 999)
	countdown = Ui.text(button, { Text = "", Size = UDim2.fromScale(0.6, 0.5), Position = UDim2.fromScale(0.2, 0.25), Stroke = 2.5, ZIndex = 5 })
	keyHint = Ui.text(button, { Text = "F", Size = UDim2.fromScale(0.3, 0.3), Position = UDim2.fromScale(0.72, -0.06), Stroke = 2, ZIndex = 5,
		Color = P.UiYellow })
	button.Activated:Connect(throw)

	ContextActionService:BindAction(ACTION, function(_name: string, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin and gui.Enabled then
			throw()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonX)
end

-- is a monster in throwing range? (the server decides for real; this only lights the button)
local function scanMonsters()
	local folder = workspace:FindFirstChild("Monsters")
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	monsterNear = false
	if not folder or not hrp then
		return
	end
	local pos = (hrp :: BasePart).Position
	for _, m in folder:GetChildren() do
		if m:IsA("BasePart") and m:GetAttribute("Alive") == true then
			local d = Vector3.new(m.Position.X - pos.X, 0, m.Position.Z - pos.Z).Magnitude
			if d <= T.Range then
				monsterNear = true
				return
			end
		end
	end
end

local function update()
	local show = inLane() and not Intro.isPlaying()
	if gui.Enabled ~= show then
		gui.Enabled = show
	end
	if not show then
		return
	end
	local left = readyAt() - workspace:GetServerTimeNow()
	if left > 0 then
		shade.Size = UDim2.fromScale(1, math.clamp(left / T.Cooldown, 0, 1))
		countdown.Text = tostring(math.ceil(left))
		glow.Color = P.UiStroke
		glow.Thickness = 3
	else
		shade.Size = UDim2.fromScale(1, 0)
		countdown.Text = ""
		-- ready with a monster in range: pulse yellow
		if monsterNear then
			glow.Color = P.UiYellow
			glow.Thickness = 3 + (math.sin(os.clock() * 8) + 1) * 2
			if not hinted then
				hinted = true
				Hud.banner(if UserInputService.TouchEnabled then "Tap THROW to fling your axes!" else "Press F to THROW your axes!", P.UiYellow, 32)
			end
		else
			glow.Color = P.UiStroke
			glow.Thickness = 3
		end
	end
end

----------------------------------------------------------------------
-- The finish: a beaten boss freezes for a beat (K.O.!), loot sprays out, then a card
-- shows the fight time and its grade
----------------------------------------------------------------------
local GRADE_COLORS: { [string]: Color3 } = {
	S = Color3.fromRGB(255, 205, 40),
	A = Color3.fromRGB(110, 230, 90),
	B = Color3.fromRGB(90, 180, 255),
	C = Color3.fromRGB(200, 200, 210),
}
local ORB_COLOR = Color3.fromRGB(90, 230, 255)
local finishToken = 0

local function fadeOut(frame: GuiObject, seconds: number)
	local info = TweenInfo.new(seconds)
	TweenService:Create(frame, info, { BackgroundTransparency = 1 }):Play()
	for _, d in frame:GetDescendants() do
		if d:IsA("TextLabel") then
			TweenService:Create(d, info, { TextTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then
			TweenService:Create(d, info, { ImageTransparency = 1 }):Play()
		end
	end
end

local function finishCard(name: string, grade: string, seconds: number, wins: number, bonus: number, helpers: number)
	finishToken += 1
	local token = finishToken
	local root = Hud.root()
	if not root then
		return
	end
	local old = root:FindFirstChild("BossFinish")
	if old then
		old:Destroy()
	end
	local color = GRADE_COLORS[grade] or GRADE_COLORS.C
	local card = Instance.new("Frame")
	card.Name = "BossFinish"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.new(0.5, 0, 0.5, 118) -- under the banners, between the thumb buttons
	card.Size = UDim2.fromOffset(380, 230)
	card.BackgroundColor3 = P.UiPanelDark
	card.BackgroundTransparency = 0.15
	card.ZIndex = 20
	card.Parent = root
	Ui.corner(card, 18)
	Ui.stroke(card, 4, color, true)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	Ui.text(card, { Text = "BOSS DEFEATED!", Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 10), Color = P.UiYellow,
		Stroke = 3, TextSize = 34, ZIndex = 21 })
	local nameLine = Ui.text(card, { Text = name, Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 50), Stroke = 2, TextSize = 22, ZIndex = 21 })
	nameLine.TextTruncate = Enum.TextTruncate.AtEnd
	-- the grade letter stamps in on the left
	local letter = Ui.text(card, { Text = grade, Size = UDim2.fromOffset(120, 120), Position = UDim2.fromOffset(20, 86), Color = color,
		Stroke = 4, TextSize = 110, ZIndex = 22 })
	local stamp = Instance.new("UIScale")
	stamp.Scale = 3
	stamp.Parent = letter
	letter.TextTransparency = 1
	local secs = math.max(0, math.floor(seconds + 0.5))
	local lines = string.format("⏱ %d:%02d", secs // 60, secs % 60)
	Ui.text(card, { Text = lines, Size = UDim2.fromOffset(210, 36), Position = UDim2.fromOffset(150, 92), Stroke = 2.5, TextSize = 30,
		Align = Enum.TextXAlignment.Left, ZIndex = 21 })
	Ui.text(card, { Text = "+" .. Formulas.short(wins) .. " Wins", Size = UDim2.fromOffset(210, 32), Position = UDim2.fromOffset(150, 130),
		Color = P.UiYellow, Stroke = 2.5, TextSize = 26, Align = Enum.TextXAlignment.Left, ZIndex = 21 })
	local extra = if bonus > 0 then "Speed bonus +" .. Formulas.short(bonus) elseif helpers > 1 then "Team of " .. helpers .. "!" else "Faster = bigger bonus!"
	Ui.text(card, { Text = extra, Size = UDim2.fromOffset(220, 30), Position = UDim2.fromOffset(150, 166), Stroke = 2, TextSize = 22,
		Align = Enum.TextXAlignment.Left, ZIndex = 21 })
	Ui.pop(scale)
	task.delay(0.45, function()
		if token ~= finishToken or not letter.Parent then
			return
		end
		letter.TextTransparency = 0
		TweenService:Create(stamp, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		CameraRig.shake(if grade == "S" then 0.6 else 0.35, 0.25)
		Audio.play("GradeS")
		if grade == "S" then
			Effects.shockwave(color, 34, 0.5)
		end
	end)
	task.delay(4.2, function()
		if token ~= finishToken or not card.Parent then
			return
		end
		fadeOut(card, 0.5)
		task.delay(0.55, function()
			card:Destroy()
		end)
	end)
end

local function bigFinish(name: string, pos: Vector3, grade: string, seconds: number, wins: number, bonus: number, helpers: number)
	-- the last hit: everything holds for a beat
	AxeOrbit.hitPause(0.45)
	Effects.slowMo(0.2, 1.2)
	CameraRig.punch(10)
	CameraRig.shake(0.9, 0.4)
	Audio.play("BossFinish")
	Hud.banner("K.O.!", P.UiYellow, 64)
	-- loot fountain: gold bursts climbing out of where it fell, then fireworks
	for i = 1, 6 do
		task.delay(0.12 * i, function()
			local up = pos + Vector3.new((math.random() - 0.5) * 6, 1 + i * 1.2, (math.random() - 0.5) * 6)
			Effects.burst(up, P.UiYellow, Color3.fromRGB(255, 255, 200), 8)
			Effects.sparkle(up, P.UiYellow, 14)
		end)
	end
	task.delay(0.35, function()
		Effects.fireworks(pos)
	end)
	task.delay(0.7, function()
		finishCard(name, grade, seconds, wins, bonus, helpers)
		Audio.play("MonsterBeaten")
	end)
end

function Fight.start()
	build()
	place()
	task.spawn(function()
		while true do
			place()
			scanMonsters()
			task.wait(0.25)
		end
	end)
	RunService.RenderStepped:Connect(update)

	Net.get(Net.ToClient.Thrown).OnClientEvent:Connect(function(thrower: Player, to: Vector3, fly: number, atMonster: boolean)
		if typeof(thrower) ~= "Instance" or not thrower:IsA("Player") or typeof(to) ~= "Vector3" or type(fly) ~= "number" then
			return
		end
		AxeOrbit.throw(thrower, to, fly)
		if thrower == player then
			Audio.play("Throw")
			task.delay(fly, function()
				if atMonster then
					Effects.burst(to, Color3.new(1, 1, 1), P.UiYellow, 8)
				end
			end)
			task.delay(fly * 2, function()
				Audio.play("Catch")
			end)
		end
	end)

	Net.get(Net.ToClient.Monster).OnClientEvent:Connect(function(kind: string, ...: any)
		local args = { ... }
		if kind == "stagger" then
			local name, pos, wins = args[1], args[2], args[3]
			if type(name) == "string" and typeof(pos) == "Vector3" then
				Hud.banner("STAGGER! " .. name .. " is down!", P.UiYellow, 40, "Hit its back for x3! Grab the blue orbs!", true)
				CameraRig.shake(0.4, 0.25)
				Audio.play("Stagger")
				Effects.sparkle(pos, P.UiYellow, 30)
				if type(wins) == "number" and wins > 0 then
					Effects.number(pos, "+" .. Formulas.short(wins), P.UiYellow, nil, true)
				end
			end
		elseif kind == "weak" then
			local pos, mult = args[1], args[2]
			if typeof(pos) == "Vector3" and type(mult) == "number" then
				Effects.number(pos, "WEAK SPOT x" .. mult .. "!", Color3.fromRGB(255, 120, 60), "💥 ", true)
				Audio.play("WeakHit")
			end
		elseif kind == "phase" then
			local name, phase, pos, phases = args[1], args[2], args[3], args[4]
			if type(name) == "string" and type(phase) == "number" and typeof(pos) == "Vector3" then
				local final = type(phases) == "number" and phase >= phases
				if final then
					Hud.banner("FINAL PHASE!", Color3.fromRGB(255, 90, 200), 48, name .. " is ENRAGED! Watch the ground!", true)
				else
					Hud.banner("PHASE " .. phase .. "!", Color3.fromRGB(255, 110, 80), 48, name .. " is angry! Thorn balls incoming!", true)
				end
				CameraRig.shake(0.8, 0.5)
				CameraRig.punch(6)
				Effects.burst(pos, Color3.fromRGB(255, 80, 60), Color3.new(1, 1, 1), 18)
				Audio.play("Roar")
			end
		elseif kind == "orb" then
			local pos, seconds = args[1], args[2]
			if typeof(pos) == "Vector3" and type(seconds) == "number" then
				Hud.banner("GIANT AXES!", ORB_COLOR, 44, "x" .. Config.Fight.Orb.DamageMult .. " damage for " .. seconds .. " s", true)
				Effects.shockwave(ORB_COLOR, 22, 0.4)
				Effects.sparkle(pos, ORB_COLOR, 24)
				CameraRig.punch(5)
				Audio.play("Orb")
			end
		elseif kind == "defeated" then
			local name, boss, wins, _xp, helpers, pos, grade, seconds, bonus = args[1], args[2], args[3], args[4], args[5], args[6],
				args[7], args[8], args[9]
			if boss == true and type(name) == "string" and type(wins) == "number" and typeof(pos) == "Vector3" then
				bigFinish(name, pos, if type(grade) == "string" then grade else "C", if type(seconds) == "number" then seconds else 0, wins,
					if type(bonus) == "number" then bonus else 0, if type(helpers) == "number" then helpers else 1)
			end
		end
	end)
end

return Fight
