--!strict
-- Drives the local player's duck. The server gives us network ownership of its collision sphere,
-- so we run DuckPhysics here every physics step for instant, lag-free control.
-- Wave 2 (docs/SPEC_WAVE2.md section 12, 4): this client also spots its own duck touching the ball
-- and claims it (BallTouch, checked by Ball.luau) with an instant local push on the ball; blends the
-- aim toward the ball on an air boost (Config.Duck.AirAssist); claims bonks when boosting into an
-- opponent (Bonk, checked by Services/Bonk.luau); and spins our duck out when it is bonked.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local DuckPhysics = require(Shared:WaitForChild("DuckPhysics"))
local BallPhysics = require(Shared:WaitForChild("BallPhysics"))
local BallFx = require(script.Parent:WaitForChild("BallFx"))
local Input = require(script.Parent:WaitForChild("Input"))
local Audio = require(script.Parent:WaitForChild("Audio"))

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
local touchRemote: RemoteEvent
local bonkRemote: RemoteEvent
local ducksFolder: Instance? = nil

local B = Config.Ball
local CH = B.ClientHit
local AA = Config.Duck.AirAssist
local K = Config.Bonk
local DR = Config.Duck.Radius
local UP = Vector3.yAxis
local AA_COS = math.cos(math.rad(AA.Cone))
local AA_MAX_PITCH = math.rad(AA.MaxPitch)
local BONK_CLAIM_GAP = 0.3 -- seconds between our bonk claims (the server allows 4 a second)

local lastClaim = 0 -- last ball touch we claimed
local ballNear = false -- in touch range last step
local lastBonkClaim = 0
local lastBonk = 0 -- the server confirmed our last bonk then
local spinUntil = 0 -- our duck is spinning out (bonked) until then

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

local function ballRoot(): BasePart?
	local arena = Workspace:FindFirstChild("Arena")
	local ball = arena and arena:FindFirstChild("Ball")
	local root = ball and ball:FindFirstChild("Root")
	return if root and root:IsA("BasePart") then root else nil
end

-- Air-boost aim assist: bend the camera aim toward where the ball will be
local function assistAim(root: BasePart, aim: Vector3): Vector3
	local ball = ballRoot()
	if not ball or aim.Magnitude < 0.1 then
		return aim
	end
	local predicted = ball.Position + ball.AssemblyLinearVelocity * AA.Lead
	local to = predicted - root.Position
	if to.Magnitude > AA.Range or to.Magnitude < 1 then
		return aim
	end
	local a = aim.Unit
	local want = to.Unit
	if a:Dot(want) < AA_COS then
		return aim
	end
	local out = a:Lerp(want, AA.Strength)
	if out.Magnitude < 1e-3 then
		return aim
	end
	out = out.Unit
	-- never pitch up past MaxPitch
	local h = Vector3.new(out.X, 0, out.Z)
	local pitch = math.atan2(out.Y, h.Magnitude)
	if pitch > AA_MAX_PITCH and h.Magnitude > 1e-3 then
		h = h.Unit
		out = h * math.cos(AA_MAX_PITCH) + UP * math.sin(AA_MAX_PITCH)
	end
	return out
end

-- Are we simulating the ball (Config.Ball.Ownership)? The server sets the Owner attribute as it
-- hands us the ball's network ownership.
local ATTR = BallPhysics.Attr
local ballSim = BallPhysics.newSim()
local suctionOff: { [number]: number } = { [-1] = 0, [1] = 0 }

local function ownedBall(): BasePart?
	local ball = ballRoot()
	if not ball or ball.Anchored then
		return nil
	end
	local model = ball.Parent
	if not model or model:GetAttribute(ATTR.Owner) ~= player.UserId then
		return nil
	end
	return ball
end

-- While we hold the ball we run its forces (buoyancy, drag, suction, strips), every physics step
local function stepBall()
	local ball = ownedBall()
	if not ball then
		return
	end
	local model = ball.Parent :: Instance
	local force = ball:FindFirstChildOfClass("VectorForce")
	if not force then
		return
	end
	local scale = model:GetAttribute(ATTR.SuctionScale)
	for _, sign in { -1, 1 } do
		local off = model:GetAttribute(ATTR.SuctionOff[sign])
		suctionOff[sign] = if type(off) == "number" then off else 0
	end
	BallPhysics.step(ball, force, ballSim, if type(scale) == "number" then scale else 1, suctionOff)
end

-- A touch on the ball we hold that the server detected (a bot, another player, our own duck
-- blocking a shot): the server sends the contact and we run the same kick on the ball as it is now
local function onBallKick(normal: unknown, duckVel: unknown)
	local ball = ownedBall()
	if not ball or typeof(normal) ~= "Vector3" or typeof(duckVel) ~= "Vector3" then
		return
	end
	local n = normal :: Vector3
	if n.Magnitude < 0.5 then
		return
	end
	local after, hit, carried = BallPhysics.kick(ball.AssemblyLinearVelocity, n.Unit, duckVel :: Vector3)
	if hit or carried then
		ball.AssemblyLinearVelocity = after
	end
end

-- Our duck touching the ball. When we hold the ball (ownedBall) the kick or dribble carry is applied
-- here, this very step, and reported to the server for credit. Otherwise it is a claim: the server
-- checks it and applies the kick (its answer reaches us a moment later).
local function detectTouch(model: Model, root: BasePart, now: number)
	if not CH.Enabled then
		return
	end
	local ball = ballRoot()
	if not ball or ball.Anchored then
		ballNear = false
		return
	end
	local offset = ball.Position - root.Position
	local near = offset.Magnitude < B.Radius + DR + B.TouchRange
	local wasNear = ballNear
	ballNear = near
	if not near or now - lastClaim <= B.HitCooldown then
		return
	end
	local n = if offset.Magnitude > 1e-3 then offset.Unit else UP
	local duckVel = root.AssemblyLinearVelocity
	local before = ball.AssemblyLinearVelocity
	local rel = math.min((duckVel - before):Dot(n), B.MaxHitSpeed)
	local nf = Vector3.new(n.X, 0, n.Z)
	local toward = if nf.Magnitude > 0.5 then Vector3.new(duckVel.X, 0, duckVel.Z):Dot(nf.Unit) else 0
	-- only real hits, carries and new contacts (not resting against it)
	if rel <= B.HitMinSpeed and toward <= B.DribbleMinSpeed and wasNear then
		return
	end
	-- the server only accepts a duck moving into the ball; other contacts are left to its own detection
	if duckVel:Dot(n) <= 0 then
		return
	end
	lastClaim = now
	if ownedBall() == ball then
		local after, hit, carried, power = BallPhysics.kick(before, n, duckVel)
		if hit or carried then
			ball.AssemblyLinearVelocity = after
		end
		touchRemote:FireServer(ball.Position, duckVel, root.Position, before)
		if hit then
			BallFx.fire(ball.Position - n * B.Radius, after.Magnitude, power, model)
		end
		return
	end
	touchRemote:FireServer(ball.Position, duckVel, root.Position)
	if CH.LocalResponse and rel > B.HitMinSpeed then
		local after = before + n * (rel * B.HitMultiplier) + UP * (rel * B.HitLift)
		if after.Magnitude > B.MaxSpeed then
			after = after.Unit * B.MaxSpeed
		end
		ball.AssemblyLinearVelocity = after
	end
end

-- Bonk claim: boosting into an opponent at MinSpeed closing speed (the server checks it all again)
local function detectBonk(model: Model, root: BasePart, now: number)
	local folder = ducksFolder
	if not K.Enabled or not folder or now - lastBonkClaim < BONK_CLAIM_GAP or now - lastBonk < K.AttackerCooldown then
		return
	end
	local myTeam = model:GetAttribute("Team")
	local myVel = root.AssemblyLinearVelocity
	local reach = DR * 2 + K.ClaimRange
	for _, other in folder:GetChildren() do
		if other ~= model and other:IsA("Model") then
			local team = other:GetAttribute("Team")
			if team ~= nil and team ~= myTeam and other:GetAttribute("Frozen") ~= true and other:GetAttribute("BonkImmune") ~= true then
				local oroot = other.PrimaryPart
				if oroot then
					local offset = oroot.Position - root.Position
					if offset.Magnitude <= reach and offset.Magnitude > 1e-3 then
						local closing = (myVel - oroot.AssemblyLinearVelocity):Dot(offset.Unit)
						if closing >= K.MinSpeed then
							lastBonkClaim = now
							bonkRemote:FireServer(other)
							return
						end
					end
				end
			end
		end
	end
end

-- Bonked (everyone gets it): if it's our duck, take the knock and spin out
local function onBonked(victim: unknown, attacker: unknown, dir: unknown)
	local model = DuckControl.Duck
	local root = DuckControl.Root
	if model and attacker == model then
		lastBonk = os.clock()
	end
	if not model or not root or victim ~= model or typeof(dir) ~= "Vector3" then
		return
	end
	local d = Vector3.new((dir :: Vector3).X, 0, (dir :: Vector3).Z)
	d = if d.Magnitude > 1e-3 then d.Unit else Vector3.zero
	spinUntil = os.clock() + K.SpinTime
	if not root.Anchored then
		root.AssemblyLinearVelocity += d * K.Knock + UP * K.KnockUp
	end
end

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
		Audio.setLoop("Boost", false)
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
	input.JumpBuffer = Config.Duck.JumpBuffer
	input.JumpCoyote = Config.Duck.JumpCoyote
	local now = os.clock()
	local spinning = now < spinUntil
	if spinning then
		-- bonked: a little steering, no boost (Config.Bonk)
		input.Move *= K.ControlDuring
		input.Boost = false
	end
	-- air-boost aim assist: last step we were flying (not in water, not on anything)
	local st = DuckControl.State
	if AA.Enabled and input.Boost and st.Submerged <= 0.02 and not st.Grounded then
		input.Aim = assistAim(r.Root, input.Aim)
	end

	local boostLeft = model:GetAttribute("Boost")
	local available = type(boostLeft) == "number" and boostLeft > 0

	if frozen then
		DuckControl.State.JumpWant = 0 -- a remembered jump press doesn't fire while frozen
		DuckPhysics.step(r, DuckControl.State, idle, false, dt)
		ballNear = false
	else
		DuckPhysics.step(r, DuckControl.State, input, available, dt)
		if DuckControl.State.Jumped then
			Audio.play("Jump")
		end
		if spinning then
			local t = 1 - (spinUntil - now) / K.SpinTime
			r.Align.CFrame = CFrame.Angles(0, t * K.SpinTurns * 2 * math.pi, 0) * r.Align.CFrame
		end
		detectTouch(model, r.Root, now)
		if input.Boost and available then
			detectBonk(model, r.Root, now)
		end
	end

	local wantBoost = input.Boost and not frozen
	Audio.setLoop("Boost", wantBoost and available)
	if wantBoost ~= sentBoost then
		sentBoost = wantBoost
		boostRemote:FireServer(wantBoost)
	end
end

function DuckControl.start()
	boostRemote = Net.get(Net.ToServer.SetBoost)
	touchRemote = Net.get(Net.Meta.BallTouch)
	bonkRemote = Net.get(Net.Meta.Bonk)
	Net.get(Net.Meta.Bonked).OnClientEvent:Connect(onBonked)
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local folder = arena:WaitForChild("Ducks")
		ducksFolder = folder
		watch(folder)
	end)
	Net.get(Net.Meta.BallKick).OnClientEvent:Connect(onBallKick)
	RunService.PreSimulation:Connect(stepBall)
	RunService.PreSimulation:Connect(step)
end

return DuckControl
