--!strict
-- Duck movement, shared by the local player's duck (simulated on its owner's client) and bots
-- (simulated on the server). Each frame it sets one world-space VectorForce and the target of an
-- AlignOrientation. The engine applies gravity; everything else (buoyancy, drag, swimming, boost,
-- dive, boost strips) is in this force. Jumps, dodges and the deep-dive burst change the velocity
-- directly.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))

local D = Config.Duck
local UP = Vector3.yAxis

-- Boost strips on the curved walls (Config.Arena.BoostStrips, owned by the arena).
local STRIP_SPEED: number = Config.Arena.BoostStrips.Speed
local STRIP_ACCEL: number = Config.Arena.BoostStrips.Accel

-- wall riding (Config.Duck.Wall)
local W = D.Wall
local STICK_COS = math.cos(math.rad(W.StickFrom)) -- surfaces steeper than this get the stick force
local MAX_COS = math.cos(math.rad(W.MaxAngle)) -- and nothing past MaxAngle holds the duck

local JUMP_REARM = 0.15 -- seconds after a jump before another jump (not a dash) can start
local COYOTE_AFTER_JUMP = 0.6 -- no coyote jump this soon after a real one

local DuckPhysics = {}

export type Input = {
	Move: Vector3, -- world-space horizontal direction, length 0..1
	Aim: Vector3, -- unit vector the camera (or bot) is aiming along
	Boost: boolean,
	JumpPressed: boolean, -- true for one step when jump goes down
	Dive: boolean,
	Leap: number?, -- 0..1 share of Config.Duck.JumpForward on a water jump (nil = 1); bots aim with it
	JumpBuffer: number?, -- seconds a jump press that can't jump yet is remembered (nil = 0; Config.Duck.JumpBuffer)
	JumpCoyote: number?, -- seconds after leaving the water or ground without jumping that a jump still works (nil = 0)
}

export type State = {
	Facing: Vector3,
	AirTime: number,
	DodgeUsed: boolean,
	JumpWant: number, -- seconds a remembered jump press has left (Input.JumpBuffer)
	JumpAge: number, -- seconds since the last jump or dive burst
	-- last step's results, for effects and bots
	Submerged: number,
	Grounded: boolean,
	Boosting: boolean,
	Underwater: boolean,
	Jumped: boolean,
	Dodged: boolean,
	-- deep dive
	Diving: boolean, -- Dive held in the water this step
	DiveDepth: number, -- deepest point (studs below the surface) since the duck last surfaced
	Surging: boolean, -- let go of a deep dive: shooting up toward the surface
	BurstDone: boolean, -- this surge has already burst out
	Burst: boolean, -- true for one step when the duck bursts out of the water
	OnStrip: boolean, -- riding a boost strip
	-- wall riding (Config.Duck.Wall)
	SurfaceNormal: Vector3, -- normal of the last surface stood on (the probe runs along it)
	WallSlow: number, -- seconds below Wall.MinSpeed while on a steep surface
	OnWall: boolean, -- held on a steep surface this step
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
		JumpWant = 0,
		JumpAge = 10,
		Submerged = 0,
		Grounded = false,
		Boosting = false,
		Underwater = false,
		Jumped = false,
		Dodged = false,
		Diving = false,
		DiveDepth = 0,
		Surging = false,
		BurstDone = false,
		Burst = false,
		OnStrip = false,
		SurfaceNormal = UP,
		WallSlow = 0,
		OnWall = false,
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

-- adds `amount` along flat `dir` to flat velocity `h`, never leaving it faster than `cap`
-- (or its own speed, if that was already faster)
local function pushFlat(h: Vector3, dir: Vector3, amount: number, cap: number): Vector3
	local out = h + dir * amount
	local limit = math.max(cap, h.Magnitude)
	if out.Magnitude > limit then
		out = out.Unit * limit
	end
	return out
end

-- Deepest the duck's centre may dive at this spot: just above the pool floor (or the climb-out
-- ramp under the lip), so a held dive reaches the tiles like the trailer.
local function maxDiveDepth(pos: Vector3): number
	-- the real floor (bowl included); the invisible climb-out ramp only covers the top few studs
	return math.max(0, Geo.WaterY - Geo.floorY(pos) - D.DiveFloorMargin)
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
	-- wall riding: after a steep surface, the probe runs along its normal instead of straight down,
	-- so the duck can follow the quarter pipe up onto the vertical wall. Fast enough (Wall.MinSpeed,
	-- with DetachTime of slack) it sticks; too slow and it lets go and falls.
	local onWall = false
	if W.Enabled and not inWater then
		local n0 = state.SurfaceNormal
		local fromProbe = false
		local hit = groundHit
		if n0.Y < STICK_COS then
			local probe = workspace:Raycast(pos, -n0 * W.Probe, rig.Ray)
			if probe then
				hit = probe
				fromProbe = true
			end
		end
		if hit and hit.Normal.Y < STICK_COS then
			if vel.Magnitude >= W.MinSpeed then
				state.WallSlow = 0
			else
				state.WallSlow += dt
			end
			if hit.Normal.Y >= MAX_COS and state.WallSlow < W.DetachTime then
				groundHit = hit
				onWall = true
			elseif fromProbe then
				groundHit = nil -- too slow (or too far over): let go of the wall
			end
		else
			state.WallSlow = 0
		end
	else
		state.WallSlow = 0
	end
	local grounded = groundHit ~= nil and not (s > 0.6)
	local groundNormal = if groundHit then groundHit.Normal else UP
	state.SurfaceNormal = if grounded then groundNormal else UP

	-- boost strip under us (a speed pad up the curved wall)
	local stripDir: Vector3? = if STRIP_ACCEL > 0 then Geo.boostStripAt(pos) else nil

	local force = Vector3.zero
	local vH = flat(vel)

	local diving = input.Dive and inWater
	local underwater = depth > r * 0.6

	-- deep dive bookkeeping: remember how deep we got; letting go of a deep dive starts a surge
	if underwater then
		state.DiveDepth = math.max(state.DiveDepth, depth)
	elseif not state.Surging then
		state.DiveDepth = 0
	end
	if state.Diving and not input.Dive and inWater and state.DiveDepth >= D.BurstMinDepth then
		state.Surging = true
		state.BurstDone = false
	end
	if state.Surging and (not inWater or diving) then
		state.Surging = false
	end
	local surging = state.Surging
	state.Burst = false

	-- buoyancy (equilibrium at FloatFraction) and drag
	local buoyAccel = 0
	if inWater then
		buoyAccel = math.min(g * s / D.FloatFraction, g * 2.6)
		force += UP * mass * buoyAccel
		local k = math.min(1, s * 2.5)
		force -= vH * (mass * D.WaterDragH * k)
		-- light drag on the plunge and the rise; normal drag stops the plunge quickly on release
		local dragV = if diving or (surging and vel.Y > 0) then D.DiveDragV else D.WaterDragV
		force -= UP * (mass * dragV * k * vel.Y)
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

	local boosting = input.Boost and boostAvailable
	if boosting and (airborne or underwater) then
		local aimFlat = flat(input.Aim)
		if aimFlat.Magnitude > 0.1 then
			state.Facing = turnToward(state.Facing, aimFlat.Unit, D.TurnRate * 1.5 * dt)
		end
	end

	if inWater or grounded then
		local target = if inWater then D.SwimSpeed else D.GroundSpeed
		if (diving or surging) and underwater then
			target = D.UnderwaterSpeed
		end
		local desired = move * target
		local accel = (desired - vH) * D.SwimAccel
		if boosting then
			-- don't brake against the boost; only steer sideways
			local side = accel - state.Facing * accel:Dot(state.Facing)
			accel = side
		end
		if stripDir then
			-- don't brake against the strip either
			local sd = flat(stripDir)
			if sd.Magnitude > 1e-3 then
				sd = sd.Unit
				accel -= sd * accel:Dot(sd)
			end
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
			if dir.Magnitude < 0.3 and onWall then
				-- facing into the wall: boost along the way we're riding instead
				local along = vel - groundNormal * vel:Dot(groundNormal)
				dir = if along.Magnitude > 1 then along else dir
			end
			dir = if dir.Magnitude > 1e-3 then dir.Unit else state.Facing
		end
		if vel:Dot(dir) < D.BoostTopSpeed then
			force += dir * (D.BoostAccel * mass)
		end
	end

	-- boost strip: a speed pad that races the duck down the wall into the pool toward Config.Arena.BoostStrips.Speed
	if stripDir then
		if vel:Dot(stripDir) < STRIP_SPEED then
			force += stripDir * (STRIP_ACCEL * mass)
		end
	end

	-- wall riding: hold the duck against a steep surface while it's fast enough
	if onWall then
		force -= groundNormal * (W.StickAccel * mass)
	end

	-- dive: plunge hard, then brake into a hold just above the floor
	if diving then
		-- sink speed that can still stop at the deepest point braking at DiveBrakeDecel; far from the
		-- floor it is huge, so the clamp gives the full DiveAccel plunge
		local remaining = maxDiveDepth(pos) - depth
		local wantVy
		if remaining >= 0 then
			wantVy = -math.min(math.sqrt(2 * D.DiveBrakeDecel * remaining), remaining * 8)
		else
			wantVy = -remaining * 4 -- a touch too deep (shallower floor ahead): drift back up
		end
		local hold = math.max(0, buoyAccel - g) -- net upward pull of buoyancy over gravity, cancelled
		local a = (wantVy - vel.Y) * 12 - hold
		force += UP * mass * math.clamp(a, -D.DiveAccel, D.DiveAccel)
	end

	-- surge: let go of a deep dive and the duck rockets up, bursting out with a jump
	if surging then
		if vel.Y < D.BurstSpeed then
			force += UP * mass * D.SurfaceAccel
		end
		if not state.BurstDone and depth < r * 0.3 and vel.Y > 0 then
			state.BurstDone = true
			state.Burst = true
			local span = math.max(1e-3, maxDiveDepth(pos) - D.BurstMinDepth)
			local f = math.clamp((state.DiveDepth - D.BurstMinDepth) / span, 0, 1)
			local share = D.BurstMinFraction + (1 - D.BurstMinFraction) * f
			local speed = D.BurstSpeed * share
			-- the deeper the dive, the higher and further the leap: up, plus forward along the stick
			-- (or the facing), so it arcs out of the water instead of popping straight up
			local dir = if move.Magnitude > 0.1 then move.Unit else state.Facing
			local h = pushFlat(flat(vel), dir, D.BurstForward * share, D.BurstMaxFlat)
			root.AssemblyLinearVelocity = Vector3.new(h.X, math.max(vel.Y, speed), h.Z)
			vel = root.AssemblyLinearVelocity
			state.AirTime = 0
			state.DodgeUsed = false
			state.JumpAge = 0
		end
	end

	-- jump and air dodge
	state.Jumped = false
	state.Dodged = false
	-- a fresh press, or one remembered from the last JumpBuffer seconds (it only ever jumps: a
	-- remembered press never turns into an air dash)
	local fresh = input.JumpPressed
	if fresh then
		state.JumpWant = input.JumpBuffer or 0
	elseif state.JumpWant > 0 then
		state.JumpWant -= dt
	end
	local wantJump = fresh or state.JumpWant > 0
	state.JumpAge += dt
	-- (a duck is still touching the water for a few frames after a jump: a second press then is the
	-- air dash, not a second jump stacked on the first)
	local justJumped = state.JumpAge < JUMP_REARM
	if wantJump then
		-- (not during a dive surge: the burst is its jump, and a remembered press must not stack on it)
		local canJump = ((inWater and s < 0.85 and not diving and not surging) or grounded) and not justJumped
		-- coyote time: just left the water or the ground without jumping
		local coyote = not canJump
			and airborne
			and state.JumpAge > COYOTE_AFTER_JUMP
			and state.AirTime < (input.JumpCoyote or 0)
		if canJump or coyote then
			state.JumpWant = 0
			local fromGround = grounded and not inWater
			local n = if fromGround then groundNormal else UP
			local v = vel - n * math.min(0, vel:Dot(n))
			if fromGround and onWall then
				-- wall jump: off along the normal, plus a full jump up
				root.AssemblyLinearVelocity = v + n * (D.JumpSpeed * W.JumpNormal) + UP * D.JumpSpeed
				state.SurfaceNormal = UP
			else
				if not fromGround then
					-- leap forward out of the water too: along the stick, or the way the duck faces
					local dir = if move.Magnitude > 0.1 then move.Unit else state.Facing
					local h = pushFlat(flat(v), dir, D.JumpForward * (input.Leap or 1), D.JumpMaxFlat)
					v = Vector3.new(h.X, v.Y, h.Z)
				end
				root.AssemblyLinearVelocity = v + n * D.JumpSpeed
			end
			vel = root.AssemblyLinearVelocity
			state.Jumped = true
			state.AirTime = 0
			state.JumpAge = 0
		elseif fresh and (airborne or justJumped) and not state.DodgeUsed and state.AirTime < D.DodgeWindow then
			state.JumpWant = 0
			local dir = if move.Magnitude > 0.1 then move.Unit else state.Facing
			root.AssemblyLinearVelocity = vel + dir * D.DodgeSpeed + UP * D.DodgeLift
			vel = root.AssemblyLinearVelocity
			state.DodgeUsed = true
			state.Dodged = true
		end
	end

	if inWater or grounded then
		if not state.Jumped and not justJumped then
			state.AirTime = 0
			state.DodgeUsed = false
		end
	else
		state.AirTime += dt
	end

	if vel.Magnitude > D.MaxSpeed then
		root.AssemblyLinearVelocity = vel.Unit * D.MaxSpeed
	end

	-- orientation: face the heading; tip the nose with vertical speed in the air and under water
	-- (nose-down on a plunge, nose-up on the surge)
	local pitch = 0
	if airborne then
		pitch = math.clamp(vel.Y / 90, -0.5, 0.5)
	elseif underwater or diving or surging then
		pitch = math.clamp(vel.Y / 55, -D.DivePitch, D.DivePitch)
		if diving and depth < r * 2 then
			pitch = math.min(pitch, -D.DivePitch * 0.6) -- tip in as the dive starts
		end
	elseif boosting then
		pitch = 0.12
	end
	rig.Align.CFrame = CFrame.lookAt(Vector3.zero, state.Facing) * CFrame.Angles(pitch, 0, 0)
	rig.Force.Force = force

	state.Submerged = s
	state.Grounded = grounded
	state.Boosting = boosting
	state.Underwater = underwater
	state.Diving = diving
	state.OnStrip = stripDir ~= nil
	state.OnWall = onWall
end

-- Clear forces (used when a duck is frozen for kickoff).
function DuckPhysics.idle(rig: Rig)
	rig.Force.Force = Vector3.zero
end

return DuckPhysics
