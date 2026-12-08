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

function CameraRig.start()
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera

	UserInputService.InputBegan:Connect(function(input, processed)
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
		if processed then
			return
		end
		if state == Enum.UserInputState.Begin then
			pinchStart = dist
		elseif scale > 0 then
			dist = math.clamp(pinchStart / scale, C.MinDistance, C.MaxDistance)
		end
	end)

	RunService:BindToRenderStep("AxeCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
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
		camera.FieldOfView = C.Fov
		local target = root.Position + Vector3.new(0, 1.5, 0)
		local prev = smoothedFocus or target
		local focus = prev:Lerp(target, math.clamp(dt * C.FollowSmoothing, 0, 1))
		smoothedFocus = focus
		local flat = math.cos(PITCH) * dist
		local offset = Vector3.new(-math.sin(yaw) * flat, math.sin(PITCH) * dist, -math.cos(yaw) * flat)
		camera.CFrame = CFrame.lookAt(focus + offset, focus)
	end)
end

return CameraRig
