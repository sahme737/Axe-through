--!strict
-- Drives the local player's duck. The server gives us network ownership of its collision sphere,
-- so we run DuckPhysics here every physics step for instant, lag-free control.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local DuckPhysics = require(Shared:WaitForChild("DuckPhysics"))
local Input = require(script.Parent:WaitForChild("Input"))

local player = Players.LocalPlayer

local DuckControl = {}

DuckControl.Duck = nil :: Model?
DuckControl.Root = nil :: BasePart?
DuckControl.State = DuckPhysics.newState(-Vector3.zAxis)
DuckControl.Aim = -Vector3.zAxis -- set by the camera every frame

local rig: DuckPhysics.Rig? = nil
local input = DuckPhysics.emptyInput()
local idle = DuckPhysics.emptyInput()
local sentBoost = false
local boostRemote: RemoteEvent

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function attach(model: Model)
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") then
		return
	end
	local force = root:WaitForChild("Drive", 10)
	local align = root:WaitForChild("Upright", 10)
	if not force or not force:IsA("VectorForce") or not align or not align:IsA("AlignOrientation") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local exclude: { Instance } = {}
	local arena = Workspace:FindFirstChild("Arena")
	if arena then
		local ducks = arena:FindFirstChild("Ducks")
		local water = arena:FindFirstChild("Water", true)
		local ball = arena:FindFirstChild("Ball")
		for _, inst in { ducks, water, ball } do
			if inst then
				table.insert(exclude, inst)
			end
		end
	end
	params.FilterDescendantsInstances = exclude
	rig = { Root = root, Force = force, Align = align, Ray = params }
	DuckControl.Duck = model
	DuckControl.Root = root
	local look = root.CFrame.LookVector
	local f = flat(look)
	DuckControl.State = DuckPhysics.newState(if f.Magnitude > 0.01 then f.Unit else -Vector3.zAxis)
	model.Destroying:Connect(function()
		if DuckControl.Duck == model then
			DuckControl.Duck = nil
			DuckControl.Root = nil
			rig = nil
			-- the next duck starts with boost off on the server: send it again when held
			sentBoost = false
		end
	end)
end

local function watch(folder: Instance)
	local function check(child: Instance)
		if child:IsA("Model") and child:GetAttribute("OwnerUserId") == player.UserId then
			task.spawn(attach, child)
		end
	end
	for _, child in folder:GetChildren() do
		check(child)
	end
	folder.ChildAdded:Connect(check)
end

local wasAnchored = true

local function step(dt: number)
	local r = rig
	local model = DuckControl.Duck
	if model and not model.Parent then
		-- gone without Destroying reaching us (it isn't guaranteed on the client)
		DuckControl.Duck = nil
		DuckControl.Root = nil
		rig = nil
		sentBoost = false
		r, model = nil, nil
	end
	if not r or not model or r.Root.Anchored then
		Input.consumeJump()
		wasAnchored = true
		return
	end
	if wasAnchored then
		-- just released for kickoff: start fresh from where the server placed us
		wasAnchored = false
		local f = flat(r.Root.CFrame.LookVector)
		DuckControl.State = DuckPhysics.newState(if f.Magnitude > 0.01 then f.Unit else -Vector3.zAxis)
	end
	local frozen = model:GetAttribute("Frozen") == true
	local cam = Workspace.CurrentCamera
	local forward = flat(cam.CFrame.LookVector)
	forward = if forward.Magnitude > 1e-3 then forward.Unit else -Vector3.zAxis
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local mv = Input.Move
	input.Move = right * mv.X + forward * mv.Y
	input.Aim = DuckControl.Aim
	input.Boost = Input.Boost
	input.Dive = Input.Dive
	input.JumpPressed = Input.consumeJump()

	local boostLeft = model:GetAttribute("Boost")
	local available = type(boostLeft) == "number" and boostLeft > 0

	if frozen then
		DuckPhysics.step(r, DuckControl.State, idle, false, dt)
	else
		DuckPhysics.step(r, DuckControl.State, input, available, dt)
	end

	local wantBoost = input.Boost and not frozen
	if wantBoost ~= sentBoost then
		sentBoost = wantBoost
		boostRemote:FireServer(wantBoost)
	end
end

function DuckControl.start()
	boostRemote = Net.get(Net.ToServer.SetBoost)
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		watch(arena:WaitForChild("Ducks"))
	end)
	RunService.PreSimulation:Connect(step)
end

return DuckControl
