--!strict
-- Third-person camera. Ball cam (default) sits behind the duck on the line from the ball and keeps
-- the ball in view (framing per graphics spec 13: Config.Camera); free cam orbits with the mouse (right drag), right stick or a touch drag.
-- On a deep dive the camera follows the duck under the surface (Config.Camera.Underwater*).
-- Another controller (the goal replay) can take the camera with suspend() and give it back with
-- resume(); while suspended this rig leaves the camera alone.
-- The tutorial can point ball cam at something else (a hoop) with setFocus(pos), and back with
-- setFocus(nil).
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
local under = 0 -- 0 = normal framing, 1 = underwater framing
local suspended = false
local focus: Vector3? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function ballPosition(): Vector3?
	if focus then
		return focus
	end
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
	if suspended then
		return
	end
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
		if dir.Magnitude > 1e-3 then
			dir = dir.Unit
		else
			dir = flat(cam.CFrame.LookVector)
			dir = if dir.Magnitude > 1e-3 then dir.Unit else -Vector3.zAxis
		end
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
		local dist = CC.Distance + (CC.UnderwaterDistance - CC.Distance) * under
		desiredCam = target - rot.LookVector * dist + UP * (CC.Height * 0.4)
		desiredLook = target
	end

	-- deep dive: blend to a closer chase view under the surface, looking along the dive instead of
	-- up at the ball (trailer 2.3 s)
	local depth = Geo.WaterY - duckPos.Y
	local inPool = Geo.signedDistance(duckPos) < 0
	local wantUnder = if inPool
		then math.clamp((depth - CC.UnderwaterStart) / (CC.UnderwaterFull - CC.UnderwaterStart), 0, 1)
		else 0
	under += (wantUnder - under) * math.min(1, dt * CC.UnderwaterBlendSpeed)
	if under > 0.01 and (Input.BallCam and ball and (ball - duckPos).Magnitude > 4) then
		local back = flat(duckPos - desiredCam)
		back = if back.Magnitude > 1e-3 then back.Unit else flat(cam.CFrame.LookVector)
		back = if back.Magnitude > 1e-3 then back.Unit else -Vector3.zAxis
		local uwCam = duckPos - back * CC.UnderwaterDistance + UP * CC.UnderwaterHeight
		local uwLook = duckPos + back * CC.UnderwaterLookAhead + UP * CC.UnderwaterLookHeight
		desiredCam = desiredCam:Lerp(uwCam, under)
		desiredLook = desiredLook:Lerp(uwLook, under)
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
	-- under the climb-out ramp's depth only the real floor counts, so the underwater camera can sit
	-- near the wall without popping above the water
	local deep = desiredCam.Y < Geo.WaterY - Config.Arena.EdgeRampDepth
	local minY = (if deep then Geo.floorY(desiredCam) else Geo.groundY(desiredCam)) + 1.5
	if Geo.signedDistance(desiredCam) < Geo.GlassWallOffset and desiredCam.Y < minY then
		desiredCam = Vector3.new(desiredCam.X, minY, desiredCam.Z)
	end
	-- never rest right at the waterline (the view would flicker between above and below): stay on
	-- the duck's side of the surface
	local band = CC.WaterlineBand
	if Geo.signedDistance(desiredCam) < 0 and math.abs(desiredCam.Y - Geo.WaterY) < band then
		local side = if under > 0.5 then -band else band
		desiredCam = Vector3.new(desiredCam.X, math.max(Geo.WaterY + side, minY), desiredCam.Z)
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

-- Hand the camera to someone else (it stays Scriptable); the rig stops writing to it.
function CameraRig.suspend()
	suspended = true
end

-- Take the camera back. The next frame snaps straight to the normal framing (the hand-back is a cut)
-- and the field of view returns to normal.
function CameraRig.resume()
	if not suspended then
		return
	end
	suspended = false
	camPos, lookPos = nil, nil
	fov = CC.FieldOfView
	local cam = Workspace.CurrentCamera
	cam.FieldOfView = fov
end

-- Ball cam frames this point instead of the ball (nil = the ball again). Ignored while suspended.
function CameraRig.setFocus(pos: Vector3?)
	focus = pos
end

function CameraRig.isSuspended(): boolean
	return suspended
end

function CameraRig.start()
	RunService:BindToRenderStep("DuckCamera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraRig
