--!strict
-- What the pilot wants, whatever they hold. Mouse: the cursor is the stick (never locked, so every button stays
-- clickable). Pulling any of them back climbs, unless the player switches InvertY off. Keys alone work too. Gamepad and touch (fed by TouchControls).
--   Input.kind(): "touch" | "mouse" | "gamepad"      the last thing used; a touch screen nobody pressed a key on is "touch".
--                                                     The one source for buttons and hint texts (UiKit.device): never ask KeyboardEnabled
--   Input.onKind(fn)                                  fn() when that changes, for words that are already on screen
--   Input.poll(dt)                                    once a frame, by Pilot; everyone else reads
--   Input.read(): FlightInput                         same table every time, do not keep it. `roll` stays set until it starts
--   Input.firing(): boolean                           trigger held
--   Input.auto(): boolean                             "Shoot when locked" pulls it now (setting AutoFire; until it is set: phones only)
--   Input.takeSpecial(): boolean                      true once per press; Input.takeLock() the same for LOCK
--   Input.setThrottle(-1..1), Input.throttle()        the speed lever, which stays where it is left
--   Input.setTouch(steer, fire, boost, special, roll) steer -1..1, up is +1; `special` held, `roll` for one call
--   Input.roll(half)                                  the ROLL button: towards the stick, else by which half was pressed, -1 or 1
--   Input.airBrake(): boolean                       throw the brakes out for a moment (Flight.AirBrake); false = still cooling down
--   Input.braking(), Input.brakeCooldown()            out now; seconds until the next one
--   Input.stick(): Vector2                            the shaped stick, for a cursor line on screen
--   Input.park()                                      ignore where the cursor rests until it moves (launch, menu closed)
--   Input.away(): boolean                             hands are elsewhere: our menu, Roblox's menu, chat, another window
--   Input.takeActive(): boolean                       did a hand do anything since the last call
-- Mouse and keys: left button or Space fires, Shift boosts, F special, Q/E roll, right button or R locks on, W/S or the
-- wheel set the speed, S twice or C is the air brake, A/D and the arrows steer, M menu. Gamepad: left stick, RT fire, LT lock, A boost, B air brake,
-- X special, bumpers roll, right stick or d-pad up and down for speed, Back menu.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local FlightConfig = require(ReplicatedStorage.Shared.Config.Flight)
local Controls = require(ReplicatedStorage.Shared.Config.Missions).Controls
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(script.Parent.Parent.UiKit)

local Config = FlightConfig.Input
local Brake = FlightConfig.AirBrake

local Input = {}

local KEEP = 0.3 -- seconds a roll or special press waits for its moment
local KEY_ON = 14 -- 1/s: how fast a key becomes full stick; short taps stay small. Letting go is at once: Flight eases it
local LEAN = 0.25 -- stick this far over decides which way the ROLL button rolls
local WAKE = 10 -- px the cursor must move before it steers again
local BLEND = 0.35 -- seconds until a woken cursor has full say
local K, T = Enum.KeyCode, Enum.UserInputType

local ACTIONS: { [string]: string } = { -- by KeyCode name
	W = "faster",
	Up = "up",
	S = "slower",
	Down = "down",
	A = "left",
	Left = "left",
	D = "right",
	Right = "right",
	Space = "fire",
	LeftShift = "boost",
	RightShift = "boost",
	C = "airBrake",
	R = "lock",
	F = "special",
	Q = "rollLeft",
	E = "rollRight",
	M = "menu",
	ButtonR2 = "fire",
	ButtonA = "boost",
	ButtonL2 = "lock",
	ButtonB = "airBrake",
	DPadUp = "faster",
	DPadDown = "slower",
	ButtonX = "special",
	ButtonL1 = "rollLeft",
	ButtonR1 = "rollRight",
	ButtonSelect = "menu",
}

local ctx: { [string]: any } = {}
local kind = "mouse"
local pressed = false -- `kind` comes from a press, not from what the device has
local typedAt = -math.huge -- when a text box last let go of the keyboard
local kindFns: { () -> () } = {}
local held: { [string]: string } = {}
local mouseFire = false
local throttle = 0 -- -1..1, stays where you leave it
local padThrottle = 0
local lockAge = math.huge
local touch = { steer = Vector2.zero, fire = false, boost = false, special = false }
local pad = Vector2.zero
local keys = Vector2.zero
local mouseLive, liveFor = false, 0
local parkedAt: Vector2? = nil
local lastMouse = Vector2.zero
local rollWish, rollAge = 0, 0
local specialAge = math.huge
local brakeAge = math.huge -- seconds since the air brake
local slowAt, slowFrom = -math.huge, 0 -- the last tap on S, and the lever before it
local active = false
local stopped = false -- Input.away(), last time we looked
local focused = true
local out: Types.FlightInput = { steer = Vector2.zero, boost = false, roll = 0, brake = false }
local fire = false

function Input.kind(): "touch" | "mouse" | "gamepad"
	return kind :: any
end

function Input.onKind(fn: () -> ())
	table.insert(kindFns, fn)
end

local function take(new: string)
	if new ~= kind then
		kind = new
		for _, fn in kindFns do
			fn()
		end
	end
end

local function kindOf(t: Enum.UserInputType): string?
	if t == T.Touch then
		return "touch"
	elseif t == T.Gamepad1 or t == T.Gamepad2 or t == T.Gamepad3 or t == T.Gamepad4 then
		return "gamepad"
	elseif t == T.Keyboard or t == T.MouseButton1 or t == T.MouseButton2 then
		return "mouse"
	end
	return nil
end

function Input.park()
	mouseLive = false
	parkedAt = nil
end

local function letGo()
	table.clear(held)
	mouseFire, padThrottle, lockAge = false, 0, math.huge
	pad, keys = Vector2.zero, Vector2.zero
	rollWish, specialAge = 0, math.huge
	slowAt = -math.huge
	Input.park()
end

local function roll(way: number)
	rollWish, rollAge = way, 0
end

function Input.setTouch(steer: Vector2, firing: boolean, boost: boolean, special: boolean, way: number)
	touch.steer = steer
	touch.fire, touch.boost = firing, boost
	if special and not touch.special then
		specialAge = 0
	end
	touch.special = special
	if way ~= 0 then
		roll(way)
	end
	if firing or boost or special or way ~= 0 or steer ~= Vector2.zero then
		active = true
	end
end

function Input.roll(half: number)
	local x = out.steer.X
	active = true
	roll(if math.abs(x) >= LEAN then math.sign(x) elseif half < 0 then -1 else 1)
end

function Input.airBrake(): boolean
	active = true
	if brakeAge < Brake.cooldown or stopped or not ctx.Pilot.alive() then
		return false
	end
	brakeAge = 0
	return true
end

function Input.braking(): boolean
	return brakeAge < Brake.time and not stopped
end

function Input.brakeCooldown(): number
	return math.max(0, Brake.cooldown - brakeAge)
end

local function menuOpen(): boolean
	return UiKit.top() ~= nil
end
Input.menuOpen = menuOpen

-- Typing in one of our boxes, or in Roblox's chat, which GetFocusedTextBox() does not report
local chatBar: any = nil
local function typing(): boolean
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	chatBar = chatBar or TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return chatBar ~= nil and chatBar.IsFocused == true
end

function Input.away(): boolean
	return menuOpen() or not focused or GuiService.MenuIsOpen == true or typing()
end

-- Buttons ------------------------------------------------------------------------------------------------

local function began(input: InputObject, used: boolean)
	active = true
	if typing() then
		return -- letters for a message; a phone's keyboard must not turn it into a computer either
	end
	local from = kindOf(input.UserInputType)
	if from == "mouse" and UserInputService.TouchEnabled then
		-- a phone may send keys nobody pressed on a keyboard (back, the Return that ended a message)
		local isKey = input.UserInputType == T.Keyboard
		if (isKey and (not ACTIONS[input.KeyCode.Name] or os.clock() - typedAt < 0.5)) or (not isKey and not UserInputService.MouseEnabled) then
			from = nil
		end
	end
	if from then
		pressed = true
		take(from)
	end
	if input.UserInputType == T.MouseButton1 or input.UserInputType == T.MouseButton2 then
		if used or Input.away() then
			return -- the click was for a button on screen
		end
		if input.UserInputType == T.MouseButton1 then
			mouseFire = true
		else
			lockAge = 0
		end
		return
	end
	-- `used` is not trusted for keys: Roblox's own walking and camera scripts claim arrows, A and sticks
	local action = ACTIONS[input.KeyCode.Name]
	if not action or GuiService.MenuIsOpen == true then
		return
	end
	if action == "menu" then
		if ctx.Settings.isOpen() then
			ctx.Settings.close()
		elseif not menuOpen() and ctx.Pilot.slot then
			ctx.Settings.open()
		end
		return
	end
	if Input.away() or GuiService.SelectedObject then
		return
	end
	held[input.KeyCode.Name] = action
	if action == "special" then
		specialAge = 0
	elseif action == "lock" then
		lockAge = 0
	elseif action == "rollLeft" then
		roll(-1)
	elseif action == "rollRight" then
		roll(1)
	elseif action == "airBrake" then
		Input.airBrake()
	elseif action == "slower" then
		local now = os.clock()
		if now - slowAt <= Config.brakeTap then
			held[input.KeyCode.Name] = nil -- the second tap is the brake, not the lever, and takes back what the first one did
			slowAt = -math.huge
			Input.setThrottle(slowFrom)
			Input.airBrake()
		else
			slowAt, slowFrom = now, throttle
		end
	end
end

local function ended(input: InputObject)
	if input.UserInputType == T.MouseButton1 then
		mouseFire = false
	else
		held[input.KeyCode.Name] = nil
	end
end

local function changed(input: InputObject, used: boolean)
	if input.UserInputType == T.MouseWheel then
		if not used and not Input.away() then
			Input.setThrottle(throttle + math.clamp(input.Position.Z, -1, 1) * Config.throttleWheel * 2)
			active = true
		end
		return
	elseif input.KeyCode == K.Thumbstick2 then
		padThrottle = if math.abs(input.Position.Y) > 0.35 then input.Position.Y else 0
		if padThrottle ~= 0 then
			pressed = true
			take("gamepad")
			active = true
		end
		return
	end
	if input.KeyCode == K.Thumbstick1 then
		pad = Vector2.new(input.Position.X, input.Position.Y)
		if pad.Magnitude > 0.3 then
			pressed = true
			take("gamepad")
			active = true
		end
	end
end

-- Shaping --------------------------------------------------------------------------------------------------

-- Dead zone, then a curve that always still reaches full stick at the rim
local function shape(v: Vector2, dead: number, gain: number): Vector2
	local m = v.Magnitude
	if m <= dead or m ~= m then
		return Vector2.zero
	end
	local k = math.min(1, (m - dead) / (1 - dead))
	return v / m * k ^ (Config.stickCurve / gain)
end

local function setting(key: string, default: any): any
	local value = ctx.Settings.get(key)
	return if value == nil then default else value
end

local function towards(from: number, to: number, dt: number): number
	if to == 0 or to * from < 0 then
		from = 0
	end
	return from + math.clamp(to - from, -KEY_ON * dt, KEY_ON * dt)
end

local function is(action: string): boolean
	for _, a in held do
		if a == action then
			return true
		end
	end
	return false
end

local function readMouse(dt: number, gain: number): Vector2
	local camera = workspace.CurrentCamera
	if not camera then
		return Vector2.zero
	end
	local at = UserInputService:GetMouseLocation()
	if (at - lastMouse).Magnitude > 2 then
		active = true
		lastMouse = at
	end
	if not mouseLive then
		local parked = parkedAt or at
		parkedAt = parked
		if (at - parked).Magnitude < WAKE then
			return Vector2.zero
		end
		mouseLive, liveFor = true, 0
	end
	liveFor += dt
	local size = camera.ViewportSize
	local off = Vector2.new(at.X - size.X / 2, size.Y / 2 - at.Y) / math.max(size.Y, 1)
	local full = Config.mouseFull / gain
	return shape(off / full, Config.mouseDeadzone / full, 1) * math.min(1, liveFor / BLEND)
end

function Input.poll(dt: number)
	local stop = Input.away()
	if stop ~= stopped then
		stopped = stop
		letGo()
	end
	rollAge += dt
	specialAge += dt
	lockAge += dt
	brakeAge += dt
	if rollAge > KEEP then
		rollWish = 0
	end
	if stop then
		out.steer, out.boost, out.brake, out.roll = Vector2.zero, false, false, 0
		fire = false
		return
	end
	local gain = 0.6 + 0.8 * math.clamp(tonumber(setting("Sensitivity", 0.5)) or 0.5, 0, 1)

	local wantX = (if is("right") then 1 else 0) - (if is("left") then 1 else 0)
	local wantY = (if is("up") then 1 else 0) - (if is("down") then 1 else 0)
	keys = Vector2.new(towards(keys.X, wantX, dt), towards(keys.Y, wantY, dt))
	if next(held) ~= nil or mouseFire then
		active = true
	end

	local steer: Vector2
	if keys ~= Vector2.zero then
		steer = if keys.Magnitude > 1 then keys.Unit else keys
		Input.park() -- a cursor left lying about must not pull the plane round afterwards
	elseif kind == "touch" then
		steer = shape(touch.steer, Config.stickDeadzone, gain)
	elseif kind == "gamepad" then
		steer = shape(pad, Config.stickDeadzone, gain)
	else
		steer = readMouse(dt, gain)
	end
	if setting("InvertY", Config.invertY) then
		steer = Vector2.new(steer.X, -steer.Y)
	end
	out.steer = steer
	out.brake = Input.braking()
	out.boost = (touch.boost or is("boost")) and not out.brake
	local push = (if is("faster") then 1 else 0) - (if is("slower") then 1 else 0) + padThrottle
	if push ~= 0 then
		Input.setThrottle(throttle + math.clamp(push, -1, 1) * Config.throttleRate * 2 * dt)
	end
	out.throttle = throttle
	out.roll = rollWish
	fire = touch.fire or mouseFire or is("fire")
end

function Input.read(): Types.FlightInput
	return out
end

function Input.stick(): Vector2
	return out.steer
end

function Input.firing(): boolean
	return fire
end

function Input.auto(): boolean
	if stopped or ctx.Lock.slot == 0 then
		return false
	end
	local on = ctx.Settings.get("AutoFire")
	if type(on) ~= "boolean" then
		on = Controls.autoFire[kind]
	end
	return on and ctx.Lock.near()
end

function Input.rolled() -- the roll has begun
	rollWish = 0
	out.roll = 0
end

function Input.specialWaiting(): boolean
	return specialAge <= KEEP and not stopped
end

function Input.takeSpecial(): boolean
	local yes = Input.specialWaiting()
	specialAge = math.huge
	return yes
end

-- The throttle: -1 slowest, 0 cruise, 1 fastest.
function Input.setThrottle(value: number)
	throttle = math.clamp(value, -1, 1)
end

function Input.throttle(): number
	return throttle
end

function Input.lock() -- the LOCK button on a phone
	lockAge = 0
	active = true
end

function Input.takeLock(): boolean
	local yes = lockAge <= KEEP and not stopped
	lockAge = math.huge
	return yes
end

function Input.takeActive(): boolean
	local was = active
	active = false
	return was
end

-- What is in your hands before the first press. That a keyboard is there says nothing: tablets have one lying about, and Studio's
-- phone sees the one of the computer. So a touch screen means thumbs until a key, a mouse button or a gamepad says otherwise
local function hands()
	pressed = false
	local last = kindOf(UserInputService:GetLastInputType())
	if last == "gamepad" and UserInputService.GamepadEnabled then
		take("gamepad")
	elseif UserInputService.TouchEnabled then
		take("touch")
	else
		take(if UserInputService.GamepadEnabled and not UserInputService.MouseEnabled then "gamepad" else "mouse")
	end
end

-- The device has changed without a press: only then is what was pressed forgotten, and only if that is gone
local function changedDevice()
	local gone = (kind == "touch" and not UserInputService.TouchEnabled)
		or (kind == "gamepad" and not UserInputService.GamepadEnabled)
		or (kind == "mouse" and not UserInputService.MouseEnabled and not UserInputService.KeyboardEnabled)
	if not pressed or gone then
		hands()
	end
end

function Input.init(context: { [string]: any })
	ctx = context
	hands()
end

function Input.start(_: any)
	UserInputService.InputBegan:Connect(began)
	UserInputService.InputEnded:Connect(ended)
	UserInputService.InputChanged:Connect(changed)
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
	end)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(hands) -- no real device does this: Studio became another one
	for _, name in { "MouseEnabled", "KeyboardEnabled", "GamepadEnabled" } do
		UserInputService:GetPropertyChangedSignal(name):Connect(changedDevice)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		-- Touch: nothing else is there any more. The other two may only mean that something was plugged in; a press will tell
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch and UserInputService.TouchEnabled then
			hands()
		end
	end)
	UserInputService.TextBoxFocusReleased:Connect(function()
		typedAt = os.clock()
	end)
	UserInputService.GamepadDisconnected:Connect(function()
		letGo()
		if kind == "gamepad" then
			hands()
		end
	end)
	-- nobody walks here: switch off Roblox's thumbstick and walking keys if they are present
	task.spawn(function()
		for _ = 1, 20 do
			local scripts = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerScripts")
			local module = scripts and scripts:FindFirstChild("PlayerModule")
			if module then
				pcall(function()
					(require :: any)(module):GetControls():Disable()
				end)
				return
			end
			task.wait(0.5)
		end
	end)
end

return Input
