--!strict
-- Fight pack, client side (docs/PLAN_FIGHT.md): the THROW button (also F on a
-- keyboard, X on a gamepad), everyone's thrown axes (drawn by AxeOrbit), and the
-- "STAGGER!" / "WEAK SPOT" feedback. The server picks targets and deals all damage.
local ContextActionService = game:GetService("ContextActionService")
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
				Hud.banner("STAGGER! " .. name .. " is down!", P.UiYellow, 40, "Hit its back for x3!")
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
		end
	end)
end

return Fight
