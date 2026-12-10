--!strict
-- Reads keyboard, mouse, gamepad and touch into one input state.
-- PC: WASD move, Space jump/dodge, Shift or left mouse boost, Q or Ctrl dive, F ball cam,
--     right mouse drag to look around (free cam), Tab scoreboard.
-- Gamepad: left stick move, A jump, RT or B boost, LT or X dive, Y ball cam, right stick look,
--     Select scoreboard.
-- Touch: thumbstick on the left half, BOOST / JUMP / DIVE / CAM buttons on the right.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Input = {}

Input.Move = Vector2.zero -- x = right, y = forward
Input.Boost = false
Input.Dive = false
Input.JumpQueued = false
Input.BallCam = true
Input.Scoreboard = false
Input.LookDelta = Vector2.zero -- accumulated camera look (pixels), consumed by the camera
Input.Touch = false

local keys: { [Enum.KeyCode]: boolean } = {}
local mouseBoost = false
local padMove = Vector2.zero
local padLook = Vector2.zero
local padBoost = false
local padDive = false
local touchMove = Vector2.zero
local touchBoost = false
local touchDive = false
local looking = false

local listeners: { () -> () } = {}

function Input.onBallCamChanged(fn: () -> ())
	table.insert(listeners, fn)
end

local function toggleBallCam()
	Input.BallCam = not Input.BallCam
	for _, fn in listeners do
		fn()
	end
end

local function down(k: Enum.KeyCode): boolean
	return keys[k] == true
end

local function refresh()
	local x, y = 0, 0
	if down(Enum.KeyCode.W) or down(Enum.KeyCode.Up) then
		y += 1
	end
	if down(Enum.KeyCode.S) or down(Enum.KeyCode.Down) then
		y -= 1
	end
	if down(Enum.KeyCode.D) or down(Enum.KeyCode.Right) then
		x += 1
	end
	if down(Enum.KeyCode.A) or down(Enum.KeyCode.Left) then
		x -= 1
	end
	local kb = Vector2.new(x, y)
	if kb.Magnitude > 1 then
		kb = kb.Unit
	end
	local move = kb
	if padMove.Magnitude > move.Magnitude then
		move = padMove
	end
	if touchMove.Magnitude > move.Magnitude then
		move = touchMove
	end
	Input.Move = move
	Input.Boost = down(Enum.KeyCode.LeftShift) or down(Enum.KeyCode.RightShift) or mouseBoost or padBoost or touchBoost
	Input.Dive = down(Enum.KeyCode.Q) or down(Enum.KeyCode.LeftControl) or padDive or touchDive
end

local function deadzone(v: Vector2): Vector2
	if v.Magnitude < 0.18 then
		return Vector2.zero
	end
	return v.Unit * math.min(1, (v.Magnitude - 0.18) / 0.82)
end

----------------------------------------------------------------------------------------------------
-- Touch controls
----------------------------------------------------------------------------------------------------

local function makeButton(parent: Instance, name: string, text: string, size: number, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = UDim2.fromOffset(size, size)
	b.Position = pos
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.15
	b.AutoButtonColor = false
	b.Font = Enum.Font.GothamBlack
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextSize = math.floor(size * 0.24)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Transparency = 0.3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	b.Parent = parent
	return b
end

local function holdButton(b: TextButton, set: (boolean) -> ())
	b.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch then
			set(true)
			b.BackgroundTransparency = 0
			refresh()
		end
	end)
	b.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch then
			set(false)
			b.BackgroundTransparency = 0.15
			refresh()
		end
	end)
end

local function buildTouch()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchControls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	-- buttons, laid out around the bottom-right corner
	local boost = makeButton(gui, "Boost", "BOOST", 120, UDim2.new(1, -95, 1, -110), Color3.fromRGB(255, 120, 30))
	local jump = makeButton(gui, "Jump", "JUMP", 96, UDim2.new(1, -220, 1, -70), Color3.fromRGB(60, 150, 255))
	local dive = makeButton(gui, "Dive", "DIVE", 84, UDim2.new(1, -205, 1, -185), Color3.fromRGB(30, 170, 170))
	local cam = makeButton(gui, "Cam", "CAM", 60, UDim2.new(1, -60, 1, -235), Color3.fromRGB(60, 64, 90))
	holdButton(boost, function(on)
		touchBoost = on
	end)
	holdButton(dive, function(on)
		touchDive = on
	end)
	jump.InputBegan:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Touch then
			Input.JumpQueued = true
		end
	end)
	cam.Activated:Connect(toggleBallCam)

	-- floating thumbstick on the left half
	local base = Instance.new("Frame")
	base.Name = "Stick"
	base.AnchorPoint = Vector2.new(0.5, 0.5)
	base.Size = UDim2.fromOffset(150, 150)
	base.BackgroundColor3 = Color3.fromRGB(20, 24, 40)
	base.BackgroundTransparency = 0.55
	base.Visible = false
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = base
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(64, 64)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BackgroundTransparency = 0.2
	local kc = Instance.new("UICorner")
	kc.CornerRadius = UDim.new(1, 0)
	kc.Parent = knob
	knob.Parent = base
	base.Parent = gui

	local stickTouch: InputObject? = nil
	local stickOrigin = Vector2.zero
	local lookTouch: InputObject? = nil
	local lookLast = Vector2.zero

	UserInputService.TouchStarted:Connect(function(io: InputObject, processed: boolean)
		if processed then
			return
		end
		local p = Vector2.new(io.Position.X, io.Position.Y)
		local view = workspace.CurrentCamera.ViewportSize
		if p.X < view.X * 0.45 and not stickTouch then
			stickTouch = io
			stickOrigin = p
			base.Position = UDim2.fromOffset(p.X, p.Y)
			base.Visible = true
		elseif not lookTouch then
			lookTouch = io
			lookLast = p
		end
	end)
	UserInputService.TouchMoved:Connect(function(io: InputObject)
		local p = Vector2.new(io.Position.X, io.Position.Y)
		if io == stickTouch then
			local d = p - stickOrigin
			local r = 60
			local clamped = if d.Magnitude > r then d.Unit * r else d
			knob.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
			touchMove = Vector2.new(clamped.X / r, -clamped.Y / r)
			refresh()
		elseif io == lookTouch then
			Input.LookDelta += (p - lookLast)
			lookLast = p
		end
	end)
	UserInputService.TouchEnded:Connect(function(io: InputObject)
		if io == stickTouch then
			stickTouch = nil
			touchMove = Vector2.zero
			base.Visible = false
			knob.Position = UDim2.fromScale(0.5, 0.5)
			refresh()
		elseif io == lookTouch then
			lookTouch = nil
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

----------------------------------------------------------------------------------------------------

function Input.start()
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if io.UserInputType == Enum.UserInputType.Keyboard then
			if processed then
				return
			end
			keys[io.KeyCode] = true
			if io.KeyCode == Enum.KeyCode.Space then
				Input.JumpQueued = true
			elseif io.KeyCode == Enum.KeyCode.F then
				toggleBallCam()
			elseif io.KeyCode == Enum.KeyCode.Tab then
				Input.Scoreboard = true
			end
			refresh()
		elseif io.UserInputType == Enum.UserInputType.MouseButton1 then
			if not processed then
				mouseBoost = true
				refresh()
			end
		elseif io.UserInputType == Enum.UserInputType.MouseButton2 then
			looking = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif io.UserInputType == Enum.UserInputType.Gamepad1 then
			local k = io.KeyCode
			if k == Enum.KeyCode.ButtonA then
				Input.JumpQueued = true
			elseif k == Enum.KeyCode.ButtonB then
				padBoost = true
			elseif k == Enum.KeyCode.ButtonX then
				padDive = true
			elseif k == Enum.KeyCode.ButtonY then
				toggleBallCam()
			elseif k == Enum.KeyCode.ButtonSelect then
				Input.Scoreboard = not Input.Scoreboard
			end
			refresh()
		end
	end)
	UserInputService.InputEnded:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.Keyboard then
			keys[io.KeyCode] = nil
			if io.KeyCode == Enum.KeyCode.Tab then
				Input.Scoreboard = false
			end
			refresh()
		elseif io.UserInputType == Enum.UserInputType.MouseButton1 then
			mouseBoost = false
			refresh()
		elseif io.UserInputType == Enum.UserInputType.MouseButton2 then
			looking = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif io.UserInputType == Enum.UserInputType.Gamepad1 then
			local k = io.KeyCode
			if k == Enum.KeyCode.ButtonB then
				padBoost = false
			elseif k == Enum.KeyCode.ButtonX then
				padDive = false
			end
			refresh()
		end
	end)
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if io.UserInputType == Enum.UserInputType.MouseMovement then
			if looking then
				Input.LookDelta += Vector2.new(io.Delta.X, io.Delta.Y)
			end
		elseif io.UserInputType == Enum.UserInputType.Gamepad1 then
			if io.KeyCode == Enum.KeyCode.Thumbstick1 then
				padMove = deadzone(Vector2.new(io.Position.X, io.Position.Y))
			elseif io.KeyCode == Enum.KeyCode.Thumbstick2 then
				padLook = deadzone(Vector2.new(io.Position.X, -io.Position.Y))
			elseif io.KeyCode == Enum.KeyCode.ButtonR2 then
				padBoost = io.Position.Z > 0.3
			elseif io.KeyCode == Enum.KeyCode.ButtonL2 then
				padDive = io.Position.Z > 0.3
			end
			refresh()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(keys)
		mouseBoost, padBoost, padDive, touchBoost, touchDive = false, false, false, false, false
		refresh()
	end)

	Input.Touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if UserInputService.TouchEnabled then
		buildTouch()
	end
end

-- Gamepad right stick feeds the camera every frame.
function Input.padLook(): Vector2
	return padLook
end

function Input.consumeJump(): boolean
	local j = Input.JumpQueued
	Input.JumpQueued = false
	return j
end

function Input.consumeLook(): Vector2
	local d = Input.LookDelta
	Input.LookDelta = Vector2.zero
	return d
end

return Input
