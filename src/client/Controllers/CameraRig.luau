--!strict
-- High-angle follow camera like the trailer: ~38 degrees down, player centred in the lower half.
-- Right-drag / one-finger drag / Q-E turn it, wheel zooms.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraRig = {}

local PITCH = math.rad(38)
local MIN_DIST, MAX_DIST = 18, 60
local FOV = 70

local yaw = 0
local dist = 30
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
			yaw -= input.Delta.X * 0.006
		elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			dist = math.clamp(dist - input.Position.Z * 3, MIN_DIST, MAX_DIST)
		elseif input == touchId then
			yaw -= input.Delta.X * 0.008
		end
	end)

	RunService:BindToRenderStep("AxeCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			yaw += 2.2 * dt
		elseif UserInputService:IsKeyDown(Enum.KeyCode.E) then
			yaw -= 2.2 * dt
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = FOV
		local target = root.Position + Vector3.new(0, 1.5, 0)
		local prev = smoothedFocus or target
		local focus = prev:Lerp(target, math.clamp(dt * 14, 0, 1))
		smoothedFocus = focus
		local flat = math.cos(PITCH) * dist
		local offset = Vector3.new(-math.sin(yaw) * flat, math.sin(PITCH) * dist, -math.cos(yaw) * flat)
		camera.CFrame = CFrame.lookAt(focus + offset, focus)
	end)
end

return CameraRig
