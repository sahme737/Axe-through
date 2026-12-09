--!strict
-- High-angle follow camera like the trailer: ~38 degrees down, player centred in the lower half.
-- Right-drag / one-finger drag / Q-E turn it, wheel zooms.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Camera

local CameraRig = {}

local PITCH = math.rad(C.PitchDegrees)

local yaw = 0
local dist = C.StartDistance
local pinchStart = dist
local rotating = false
local touchId: InputObject? = nil
local smoothedFocus: Vector3? = nil

-- Game-feel hooks (Juice): a short random shake and a field-of-view punch.
local shakeAmp = 0
local shakeUntil = 0
local shakeTime = 0.2
local fovKick = 0

function CameraRig.shake(amount: number, seconds: number)
	local now = os.clock()
	if now > shakeUntil or amount > shakeAmp then
		shakeAmp = amount
		shakeTime = seconds
	end
	shakeUntil = math.max(shakeUntil, now + seconds)
end

function CameraRig.punch(degrees: number)
	fovKick = math.max(fovKick, degrees)
end

-- The intro trailer owns the camera while it plays. Resuming starts the follow from
-- the character again (no glide from a stale focus).
local suspended = false
function CameraRig.setSuspended(on: boolean)
	suspended = on
	smoothedFocus = nil
	shakeUntil = 0
	fovKick = 0
end

-- The view this rig shows for a character root at rest (the intro's last frame).
function CameraRig.pose(rootPosition: Vector3): CFrame
	local focus = rootPosition + Vector3.new(0, 1.5, 0)
	local flat = math.cos(PITCH) * dist
	local offset = Vector3.new(-math.sin(yaw) * flat, math.sin(PITCH) * dist, -math.cos(yaw) * flat)
	return CFrame.lookAt(focus + offset, focus)
end

function CameraRig.start()
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera

	UserInputService.InputBegan:Connect(function(input, processed)
		if suspended then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			rotating = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch and not processed and touchId == nil then
			touchId = input
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			rotating = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input == touchId then
			touchId = nil
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if suspended then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and rotating then
			yaw -= input.Delta.X * C.MouseSensitivity
		elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			dist = math.clamp(dist - input.Position.Z * 3, C.MinDistance, C.MaxDistance)
		elseif input == touchId then
			yaw -= input.Delta.X * C.TouchSensitivity
		end
	end)

	-- two-finger pinch zoom on phones
	UserInputService.TouchPinch:Connect(function(_positions, scale, _velocity, state, processed)
		if processed or suspended then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinchStart = dist
		elseif scale > 0 then
			dist = math.clamp(pinchStart / scale, C.MinDistance, C.MaxDistance)
		end
	end)

	RunService:BindToRenderStep("AxeCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if suspended then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			yaw += C.KeyTurnSpeed * dt
		elseif UserInputService:IsKeyDown(Enum.KeyCode.E) then
			yaw -= C.KeyTurnSpeed * dt
		end
		camera.CameraType = Enum.CameraType.Scriptable
		fovKick = math.max(0, fovKick - dt * 30)
		camera.FieldOfView = C.Fov + fovKick
		local target = root.Position + Vector3.new(0, 1.5, 0)
		local prev = smoothedFocus or target
		local focus = prev:Lerp(target, math.clamp(dt * C.FollowSmoothing, 0, 1))
		smoothedFocus = focus
		local flat = math.cos(PITCH) * dist
		local offset = Vector3.new(-math.sin(yaw) * flat, math.sin(PITCH) * dist, -math.cos(yaw) * flat)
		local cf = CFrame.lookAt(focus + offset, focus)
		local left = shakeUntil - os.clock()
		if left > 0 then
			local a = shakeAmp * math.clamp(left / shakeTime, 0, 1)
			cf = cf * CFrame.new((math.random() - 0.5) * 2 * a, (math.random() - 0.5) * 2 * a, 0)
		end
		camera.CFrame = cf
	end)
end

return CameraRig
