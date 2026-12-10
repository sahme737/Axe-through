--!strict
-- Third-person camera. Ball cam (default) sits behind the duck on the line from the ball and keeps
-- the ball in view (framing per graphics spec 13: Config.Camera); free cam orbits with the mouse (right drag), right stick or a touch drag.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Input = require(script.Parent:WaitForChild("Input"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))

local CC = Config.Camera
local UP = Vector3.yAxis

local CameraRig = {}

local yaw = 0
local pitch = math.rad(-12)
local camPos: Vector3? = nil
local lookPos: Vector3? = nil
local fov = CC.FieldOfView
local poolSet = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function ballPosition(): Vector3?
	local arena = Workspace:FindFirstChild("Arena")
	local ball = arena and arena:FindFirstChild("Ball")
	local root = ball and ball:FindFirstChild("Root")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function overview(cam: Camera, dt: number)
	-- slow orbit over the stadium while we wait for our duck
	yaw += dt * 0.08
	local o = Config.Arena.Origin
	local pos = o + Vector3.new(math.cos(yaw) * 210, 110, math.sin(yaw) * 160)
	cam.CFrame = CFrame.lookAt(pos, o + Vector3.new(0, 5, 0))
end

local function update(dt: number)
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local root = DuckControl.Root
	if not root then
		overview(cam, dt)
		return
	end

	local look = Input.consumeLook() * CC.MouseSensitivity + Input.padLook() * (dt * 3.2)
	if look.Magnitude > 0 then
		yaw -= look.X
		pitch = math.clamp(pitch - look.Y, math.rad(-70), math.rad(40))
	end

	local duckPos = root.Position
	local target = duckPos + UP * CC.LookHeight
	local desiredCam: Vector3
	local desiredLook: Vector3
	local ball = ballPosition()
	if Input.BallCam and ball and (ball - duckPos).Magnitude > 4 then
		local toBall = ball - duckPos
		local dir = flat(toBall)
		dir = if dir.Magnitude > 1e-3 then dir.Unit else flat(cam.CFrame.LookVector).Unit
		desiredCam = duckPos - dir * CC.Distance + UP * CC.Height
		local reach = toBall * 0.35
		if reach.Magnitude > 40 then
			reach = reach.Unit * 40
		end
		-- aim a little above eye height so the view is near level, like the trailer: horizon at
		-- about half height, our duck in the lower third
		desiredLook = duckPos + UP * CC.BallCamAim + reach
		-- keep free-cam angles in step so switching modes doesn't jump
		yaw = math.atan2(-dir.X, -dir.Z)
	else
		local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
		desiredCam = target - rot.LookVector * CC.Distance + UP * (CC.Height * 0.4)
		desiredLook = target
	end

	-- keep the camera inside the stadium and off the floor
	if not poolSet then
		local arena = Workspace:FindFirstChild("Arena")
		local pool = arena and arena:FindFirstChild("Pool")
		if pool then
			rayParams.FilterDescendantsInstances = { pool }
			poolSet = true
		end
	end
	if poolSet then
		local dir = desiredCam - target
		local hit = Workspace:Raycast(target, dir, rayParams)
		if hit then
			desiredCam = hit.Position - dir.Unit * 1.5
		end
	end
	local minY = Geo.groundY(desiredCam) + 1.5
	if Geo.signedDistance(desiredCam) < Geo.GlassWallOffset and desiredCam.Y < minY then
		desiredCam = Vector3.new(desiredCam.X, minY, desiredCam.Z)
	end

	local alpha = 1 - math.exp(-CC.Smooth * dt)
	local cp = camPos or desiredCam
	local lp = lookPos or desiredLook
	cp = cp:Lerp(desiredCam, alpha)
	lp = lp:Lerp(desiredLook, math.min(1, alpha * 1.4))
	camPos, lookPos = cp, lp
	cam.CFrame = CFrame.lookAt(cp, lp)

	local boosting = DuckControl.State.Boosting
	local wantFov = CC.FieldOfView + (if boosting then CC.BoostFovKick else 0)
	fov += (wantFov - fov) * math.min(1, dt * 6)
	cam.FieldOfView = fov

	DuckControl.Aim = cam.CFrame.LookVector
end

function CameraRig.start()
	RunService:BindToRenderStep("DuckCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraRig
