--!strict
-- Duck movement, shared by the local player's duck (simulated on its owner's client) and bots
-- (simulated on the server). Each frame it sets one world-space VectorForce and the target of an
-- AlignOrientation. The engine applies gravity; everything else (buoyancy, drag, swimming, boost,
-- dive) is in this force. Jumps and dodges change the velocity directly.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))

local D = Config.Duck
local UP = Vector3.yAxis

local DuckPhysics = {}

export type Input = {
	Move: Vector3, -- world-space horizontal direction, length 0..1
	Aim: Vector3, -- unit vector the camera (or bot) is aiming along
	Boost: boolean,
	JumpPressed: boolean, -- true for one step when jump goes down
	Dive: boolean,
}

export type State = {
	Facing: Vector3,
	AirTime: number,
	DodgeUsed: boolean,
	-- last step's results, for effects and bots
	Submerged: number,
	Grounded: boolean,
	Boosting: boolean,
	Underwater: boolean,
	Jumped: boolean,
	Dodged: boolean,
}

export type Rig = {
	Root: BasePart,
	Force: VectorForce,
	Align: AlignOrientation,
	Ray: RaycastParams,
}

function DuckPhysics.newState(facing: Vector3): State
	return {
		Facing = facing,
		AirTime = 0,
		DodgeUsed = false,
		Submerged = 0,
		Grounded = false,
		Boosting = false,
		Underwater = false,
		Jumped = false,
		Dodged = false,
	}
end

function DuckPhysics.emptyInput(): Input
	return { Move = Vector3.zero, Aim = -Vector3.zAxis, Boost = false, JumpPressed = false, Dive = false }
end

-- Adds the constraints a duck root needs. Safe to call on the server once per duck.
function DuckPhysics.rig(root: BasePart): (VectorForce, AlignOrientation)
	local att = Instance.new("Attachment")
	att.Name = "Centre"
	att.Parent = root

	local force = Instance.new("VectorForce")
	force.Name = "Drive"
	force.Attachment0 = att
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = root

	local align = Instance.new("AlignOrientation")
	align.Name = "Upright"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.RigidityEnabled = false
	align.MaxTorque = 1e7
	align.Responsiveness = 90
	align.CFrame = CFrame.identity
	align.Parent = root
	return force, align
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function turnToward(from: Vector3, to: Vector3, maxAngle: number): Vector3
	local dot = math.clamp(from:Dot(to), -1, 1)
	local angle = math.acos(dot)
	if angle <= maxAngle or angle < 1e-4 then
		return to
	end
	-- rotate about Y by the signed amount
	local sign = if from:Cross(to).Y >= 0 then 1 else -1
	local step = CFrame.fromAxisAngle(UP, sign * maxAngle)
	local out = flat(step:VectorToWorldSpace(from))
	return if out.Magnitude > 1e-4 then out.Unit else to
end

-- One physics step. boostAvailable says whether the meter has anything left.
function DuckPhysics.step(rig: Rig, state: State, input: Input, boostAvailable: boolean, dt: number)
	local root = rig.Root
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local mass = root.AssemblyMass
	local g = workspace.Gravity
	local r = D.Radius

	-- how much of us is under water (only inside the pool outline)
	local s = 0
	if Geo.signedDistance(pos) < 0 then
		s = math.clamp((Geo.WaterY - (pos.Y - r)) / (2 * r), 0, 1)
	end
	local inWater = s > 0.02
	local depth = Geo.WaterY - pos.Y

	-- standing on a ramp, deck or the floor
	local groundHit = workspace:Raycast(pos, Vector3.new(0, -D.GroundProbe, 0), rig.Ray)
	local grounded = groundHit ~= nil and not (s > 0.6)
	local groundNormal = if groundHit then groundHit.Normal else UP

	local force = Vector3.zero
	local vH = flat(vel)

	-- buoyancy (equilibrium at FloatFraction) and drag
	local buoyAccel = 0
	if inWater then
		buoyAccel = math.min(g * s / D.FloatFraction, g * 2.6)
		force += UP * mass * buoyAccel
		local k = math.min(1, s * 2.5)
		force -= vH * (mass * D.WaterDragH * k)
		force -= UP * (mass * D.WaterDragV * k * vel.Y)
	end
	force -= vel * (mass * D.AirDrag)

	-- steering
	local move = flat(input.Move)
	if move.Magnitude > 1 then
		move = move.Unit
	end
	if move.Magnitude > 0.1 then
		state.Facing = turnToward(state.Facing, move.Unit, D.TurnRate * dt)
	end
	local airborne = not inWater and not grounded
	local diving = input.Dive and inWater
	local underwater = depth > r * 0.6

	local boosting = input.Boost and boostAvailable
	if boosting and (airborne or underwater) then
		local aimFlat = flat(input.Aim)
		if aimFlat.Magnitude > 0.1 then
			state.Facing = turnToward(state.Facing, aimFlat.Unit, D.TurnRate * 1.5 * dt)
		end
	end

	if inWater or grounded then
		local target = if inWater then D.SwimSpeed else D.GroundSpeed
		if diving and underwater then
			target = D.UnderwaterSpeed
		end
		local desired = move * target
		local accel = (desired - vH) * D.SwimAccel
		if boosting then
			-- don't brake against the boost; only steer sideways
			local side = accel - state.Facing * accel:Dot(state.Facing)
			accel = side
		end
		if accel.Magnitude > D.SwimMaxAccel then
			accel = accel.Unit * D.SwimMaxAccel
		end
		if grounded and not inWater then
			accel -= groundNormal * accel:Dot(groundNormal)
		end
		force += accel * mass
	else
		local along = vH:Dot(move)
		if along < D.SwimSpeed then
			force += move * (D.AirControl * mass)
		end
	end

	-- boost: along the facing on the surface, along the aim in the air or under water
	if boosting then
		local dir = state.Facing
		if airborne or underwater then
			dir = if input.Aim.Magnitude > 0.1 then input.Aim.Unit else state.Facing
		elseif grounded and not inWater then
			dir = dir - groundNormal * dir:Dot(groundNormal)
			dir = if dir.Magnitude > 1e-3 then dir.Unit else state.Facing
		end
		if vel:Dot(dir) < D.BoostTopSpeed then
			force += dir * (D.BoostAccel * mass)
		end
	end

	-- dive: push down until MaxDiveDepth, then hold (cancel buoyancy and gravity)
	if diving then
		local scale = math.clamp((D.MaxDiveDepth - depth) / 1.5, 0, 1)
		force -= UP * mass * (D.DiveAccel * scale + (1 - scale) * math.max(0, buoyAccel - g))
	end

	-- jump and air dodge
	state.Jumped = false
	state.Dodged = false
	if input.JumpPressed then
		if (inWater and s < 0.85 and not diving) or grounded then
			local n = if grounded and not inWater then groundNormal else UP
			local v = vel - n * math.min(0, vel:Dot(n))
			root.AssemblyLinearVelocity = v + n * D.JumpSpeed
			vel = root.AssemblyLinearVelocity
			state.Jumped = true
			state.AirTime = 0
		elseif airborne and not state.DodgeUsed and state.AirTime < D.DodgeWindow then
			local dir = if move.Magnitude > 0.1 then move.Unit else state.Facing
			root.AssemblyLinearVelocity = vel + dir * D.DodgeSpeed + UP * D.DodgeLift
			vel = root.AssemblyLinearVelocity
			state.DodgeUsed = true
			state.Dodged = true
		end
	end

	if inWater or grounded then
		if not state.Jumped then
			state.AirTime = 0
			state.DodgeUsed = false
		end
	else
		state.AirTime += dt
	end

	if vel.Magnitude > D.MaxSpeed then
		root.AssemblyLinearVelocity = vel.Unit * D.MaxSpeed
	end

	-- orientation: face the heading, tip the nose with vertical speed while airborne
	local pitch = 0
	if airborne then
		pitch = math.clamp(vel.Y / 90, -0.5, 0.5)
	elseif boosting then
		pitch = 0.12
	end
	rig.Align.CFrame = CFrame.lookAt(Vector3.zero, state.Facing) * CFrame.Angles(pitch, 0, 0)
	rig.Force.Force = force

	state.Submerged = s
	state.Grounded = grounded
	state.Boosting = boosting
	state.Underwater = underwater
end

-- Clear forces (used when a duck is frozen for kickoff).
function DuckPhysics.idle(rig: Rig)
	rig.Force.Force = Vector3.zero
end

return DuckPhysics
