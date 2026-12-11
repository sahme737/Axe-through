--!strict
-- Reads keyboard, mouse, gamepad and touch into one input state.
-- PC: WASD move, Space jump/dodge, Shift or left mouse boost, Q or Ctrl dive, F ball cam,
--     right mouse drag to look around (free cam), Tab scoreboard.
-- Gamepad: left stick move, A jump, RT or B boost, LT or X dive, Y ball cam, right stick look,
--     Select scoreboard.
-- Touch: thumbstick on the left (Config.Hud.StickZone of the width), buttons bottom-right: the HUD's
--     boost dial is the BOOST button (hold), a JUMP disc sits beside it, a DIVE disc above them (hold
--     to dive, let go to burst out) and a small ball-cam toggle. The HUD draws them and hands them to
--     bindBoostButton / bindJumpButton / bindDiveButton; this module owns what they do. Swiping down
--     and holding anywhere else on the right half dives too. With ball cam off, dragging on the right
--     half looks around.
-- Input.Touch is THE touch check for every client module, and Input.uiScale the shared 1280x720
-- UIScale with the touch floor (Config.Hud.TouchScaleMin).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local Input = {}

Input.Move = Vector2.zero -- x = right, y = forward
Input.Boost = false
Input.Dive = false
Input.JumpQueued = false
Input.BallCam = true
Input.Scoreboard = false
Input.LookDelta = Vector2.zero -- accumulated camera look (pixels), consumed by the camera
-- set at load, so modules that read it while loading get the right answer
Input.Touch = UserInputService.TouchEnabled

-- The UIScale for a 1280x720 layout on a screen of `size`: fit, clamped to [floor, ScaleMax], with the
-- floor raised to Config.Hud.TouchScaleMin on touch screens (so text and buttons stay thumb-sized).
function Input.uiScale(size: Vector2, floor: number?): number
	local f = floor or Config.Hud.ScaleMin
	if Input.Touch then
		f = math.max(f, Config.Hud.TouchScaleMin)
	end
	return math.clamp(math.min(size.X / 1280, size.Y / 720), f, Config.Hud.ScaleMax)
end

-- The smallest touch target, in layout px, for a gui drawn at `scale`.
function Input.tapPx(scale: number): number
	return Config.Hud.TapPoints / math.max(scale, 0.05)
end

local keys: { [Enum.KeyCode]: boolean } = {}
local mouseBoost = false
local padMove = Vector2.zero
local padLook = Vector2.zero
local padBoost = false
local padDive = false
local touchMove = Vector2.zero
local touchBoost = false
local touchDive = false -- swipe-down gesture
local buttonDive = false -- the DIVE button
local looking = false
-- clears every touch (set by buildTouch); used when the app loses focus or a touch is cancelled
local resetTouch: () -> () = function() end
-- touch buttons' releases (set by bindBoostButton / bindJumpButton)
local releaseBoost: () -> () = function() end
local releaseJump: () -> () = function() end
local releaseDive: () -> () = function() end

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
Input.toggleBallCam = toggleBallCam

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
	Input.Dive = down(Enum.KeyCode.Q) or down(Enum.KeyCode.LeftControl) or padDive or touchDive or buttonDive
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

-- Slide to jump (Config.Hud.SlideJump): the thumb holding BOOST can slide onto JUMP without letting
-- go; boost stays held and each entry onto the JUMP disc queues one jump (so boost + jump and the
-- air dash work with two thumbs: one on the stick, one on the buttons).
local boostTouch: InputObject? = nil
local boostOverJump = false
local jumpButton: GuiButton? = nil

local function slideJump(io: InputObject)
	local jb = jumpButton
	if io ~= boostTouch or not jb or not Config.Hud.SlideJump or not jb.Visible then
		return
	end
	-- a touch position is measured from under the top inset, like a gui that doesn't ignore it
	local p = Vector2.new(io.Position.X, io.Position.Y)
	local screen = jb:FindFirstAncestorOfClass("ScreenGui")
	if screen and screen.IgnoreGuiInset then
		p += GuiService:GetGuiInset()
	end
	local pos, size = jb.AbsolutePosition, jb.AbsoluteSize
	local over = p.X >= pos.X and p.X <= pos.X + size.X and p.Y >= pos.Y and p.Y <= pos.Y + size.Y
	if over and not boostOverJump then
		Input.JumpQueued = true
	end
	boostOverJump = over
end

-- Held while the finger that pressed it stays down, even if it slides off the button.
-- `pressed` gets the visual state; `set` the input state. Returns a function that releases it.
local function holdButton(b: GuiButton, set: (boolean, InputObject?) -> (), pressed: (boolean) -> ()): () -> ()
	local holding: InputObject? = nil
	local function release()
		if holding == nil then
			return
		end
		holding = nil
		set(false, nil)
		pressed(false)
		refresh()
	end
	b.InputBegan:Connect(function(io: InputObject)
		-- a touch the OS cancelled (notification shade, system gesture) may never fire TouchEnded
		local held = holding
		if held and (held.UserInputState == Enum.UserInputState.End or held.UserInputState == Enum.UserInputState.Cancel) then
			release()
		end
		if io.UserInputType == Enum.UserInputType.Touch and holding == nil then
			holding = io
			set(true, io)
			pressed(true)
			refresh()
		end
	end)
	UserInputService.TouchEnded:Connect(function(io: InputObject)
		if io == holding then
			release()
		end
	end)
	b.InputEnded:Connect(function(io: InputObject)
		if io == holding and (io.UserInputState == Enum.UserInputState.End or io.UserInputState == Enum.UserInputState.Cancel) then
			release()
		end
	end)
	return release
end

-- The HUD's boost dial: holding it boosts.
function Input.bindBoostButton(b: GuiButton, pressed: (boolean) -> ())
	releaseBoost()
	releaseBoost = holdButton(b, function(on: boolean, io: InputObject?)
		touchBoost = on
		boostTouch = if on then io else nil
		boostOverJump = false
	end, pressed)
end

-- The HUD's JUMP disc: each press queues a jump (a second press in the air dodges).
function Input.bindJumpButton(b: GuiButton, pressed: (boolean) -> ())
	releaseJump()
	jumpButton = b
	releaseJump = holdButton(b, function(on: boolean, _io: InputObject?)
		if on then
			Input.JumpQueued = true
		end
	end, pressed)
end

-- The HUD's DIVE disc: held = diving, let go = burst out.
function Input.bindDiveButton(b: GuiButton, pressed: (boolean) -> ())
	releaseDive()
	releaseDive = holdButton(b, function(on: boolean, _io: InputObject?)
		buttonDive = on
	end, pressed)
end

local function buildTouch()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchControls"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	-- the BOOST and JUMP buttons are part of the HUD (Hud.luau), bottom-right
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
	local lookStart = Vector2.zero

	local function endStick()
		stickTouch = nil
		touchMove = Vector2.zero
		base.Visible = false
		knob.Position = UDim2.fromScale(0.5, 0.5)
		refresh()
	end
	local function endLook()
		lookTouch = nil
		if touchDive then
			touchDive = false
			refresh()
		end
	end
	local function ended(io: InputObject?): boolean
		return io ~= nil and (io.UserInputState == Enum.UserInputState.End or io.UserInputState == Enum.UserInputState.Cancel)
	end
	resetTouch = function()
		endStick()
		endLook()
		releaseBoost()
		releaseJump()
		releaseDive()
	end

	UserInputService.TouchStarted:Connect(function(io: InputObject, processed: boolean)
		-- drop touches the OS cancelled without a TouchEnded
		if ended(stickTouch) then
			endStick()
		end
		if ended(lookTouch) then
			endLook()
		end
		if processed then
			return
		end
		local p = Vector2.new(io.Position.X, io.Position.Y)
		local view = workspace.CurrentCamera.ViewportSize
		if p.X < view.X * Config.Hud.StickZone then
			if not stickTouch then
				stickTouch = io
				stickOrigin = p
				base.Position = UDim2.fromOffset(p.X, p.Y)
				base.Visible = true
			end
		elseif not lookTouch then
			lookTouch = io
			lookLast = p
			lookStart = p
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
		elseif io == boostTouch then
			slideJump(io)
		elseif io == lookTouch then
			-- a quick downward swipe starts a dive that lasts while the finger stays down. Only in
			-- ball cam (unless SwipeDiveFreeCam): in free cam the same drag looks down, and the
			-- DIVE button is there.
			local d = p - lookStart
			local swipeOk = Input.BallCam or Config.Hud.SwipeDiveFreeCam
			if swipeOk and not touchDive and d.Y > 45 and d.Y > math.abs(d.X) * 1.3 then
				touchDive = true
				refresh()
			end
			if not touchDive and not Input.BallCam then
				Input.LookDelta += (p - lookLast)
			end
			lookLast = p
		end
	end)
	UserInputService.TouchEnded:Connect(function(io: InputObject)
		if io == stickTouch then
			endStick()
		elseif io == lookTouch then
			endLook()
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

----------------------------------------------------------------------------------------------------

-- What kind of device this is, for analytics only (the server checks it against its own list):
-- a ten-foot interface is a console, a touch screen with a short side of at least
-- Config.Hud.TabletMinShortSide pixels is a tablet, a smaller one a phone, anything else a PC.
local function deviceKind(): string
	local tenFoot = false
	pcall(function()
		tenFoot = GuiService:IsTenFootInterface()
	end)
	if tenFoot then
		return "Console"
	end
	if UserInputService.TouchEnabled then
		local cam = Workspace.CurrentCamera
		local size = if cam then cam.ViewportSize else Vector2.zero
		return if math.min(size.X, size.Y) >= Config.Hud.TabletMinShortSide then "Tablet" else "Phone"
	end
	return "PC"
end

local infoSent = false
-- Once per join (the server also ignores repeats).
local function sendClientInfo()
	if infoSent then
		return
	end
	infoSent = true
	-- give the camera a moment to report the real screen size
	local cam = Workspace.CurrentCamera
	local waited = 0
	while (not cam or cam.ViewportSize.X <= 1) and waited < 5 do
		task.wait(0.25)
		waited += 0.25
		cam = Workspace.CurrentCamera
	end
	pcall(function()
		Net.get(Net.Meta.ClientInfo):FireServer(deviceKind())
	end)
end

function Input.start()
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if io.UserInputType == Enum.UserInputType.Keyboard then
			if io.KeyCode == Enum.KeyCode.Tab then
				Input.Scoreboard = true
				return
			end
			if processed then
				return
			end
			keys[io.KeyCode] = true
			if io.KeyCode == Enum.KeyCode.Space then
				Input.JumpQueued = true
			elseif io.KeyCode == Enum.KeyCode.F then
				toggleBallCam()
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
		mouseBoost, padBoost, padDive, touchBoost, touchDive, buttonDive = false, false, false, false, false, false
		resetTouch()
		refresh()
	end)

	Input.Touch = UserInputService.TouchEnabled
	if UserInputService.TouchEnabled then
		buildTouch()
	end
	task.spawn(sendClientInfo)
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
