--!strict
-- Vibration: a light tap when you hit, a firmer one when you are hit, a strong one when a plane goes down.
--   Haptics.pulse("light" | "medium" | "strong")     nothing on a device without it, or with vibration off in settings
-- Phones and newer gamepads take a HapticEffect; where that is missing the gamepad's motors are driven directly.
local HapticService = game:GetService("HapticService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Flight).Haptics

local TYPES: { [string]: string } = { light = "UIClick", medium = "GameplayCollision", strong = "GameplayExplosion" }
local RANK: { [string]: number } = { light = 1, medium = 2, strong = 3 }

local Haptics = {}

local ctx: { [string]: any } = {}
local effects: { [string]: any } = {}
local last: { [string]: number } = {}
local rank, busyUntil = 0, 0 -- of what is running: a light tap never cuts a strong one short
local serial = 0

local function motors(small: number, large: number)
	local service, pad = HapticService :: any, Enum.UserInputType.Gamepad1
	service:SetMotor(pad, Enum.VibrationMotor.Small, small)
	service:SetMotor(pad, Enum.VibrationMotor.Large, large)
end

function Haptics.pulse(kind: string)
	local def = (Config :: any)[kind]
	local now = os.clock()
	if not RANK[kind] or ctx.Settings.get("vibration") == false or ctx.Input.kind() == "mouse" then
		return
	end
	if now - (last[kind] or -1) < Config.gap or (now < busyUntil and RANK[kind] < rank) then
		return
	end
	last[kind], rank, busyUntil = now, RANK[kind], now + def.seconds
	serial += 1
	local mine = serial
	local effect = effects[kind]
	if effect then
		if pcall(function()
			effect:Play()
		end) then
			return
		end
		effects[kind] = nil :: any -- not on this device: the motors, from now on
	end
	if ctx.Input.kind() == "gamepad" and pcall(motors, def.small, def.large) then
		task.delay(def.seconds, function()
			if serial == mine then
				pcall(motors, 0, 0)
			end
		end)
	end
end

function Haptics.init(context: { [string]: any })
	ctx = context
	for kind, name in TYPES do
		local ok, effect = pcall(function(): any
			local e: any = (Instance.new :: any)("HapticEffect")
			e.Type = (Enum :: any).HapticEffectType[name]
			e.Name = "Haptic_" .. kind
			e.Parent = workspace
			return e
		end)
		if ok then
			effects[kind] = effect
		end
	end
end

function Haptics.start(_: any) end

return Haptics
