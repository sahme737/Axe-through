--!strict
-- The beach ball's forces and kick maths, shared by the server and by the client that holds the
-- ball's network ownership (Config.Ball.Ownership): whoever simulates the ball runs the same code,
-- so a player near the ball pushes and hits it with no round trip to the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))

local B = Config.Ball
local BS = Config.Arena.BoostStrips
local UP = Vector3.yAxis

local BallPhysics = {}

-- boost-strip memory of whoever is simulating the ball
export type Sim = {
	StripOffUntil: number, -- os.clock() until which strips are ignored (just left one)
	WasOnStrip: boolean,
}

function BallPhysics.newSim(): Sim
	return { StripOffUntil = 0, WasOnStrip = false }
end

-- Model attributes the server keeps for the simulating client:
--   Owner (number): UserId of the player simulating the ball, 0 = the server
--   SuctionScale (number): goal suction multiplier (the tutorial turns it up)
--   SuctionOffNeg / SuctionOffPos (number): server time (GetServerTimeNow) until which the goal
--     with sign -1 / +1 has its suction switched off (Config.Goal.SuctionGrace)
BallPhysics.Attr = {
	Owner = "Owner",
	SuctionScale = "SuctionScale",
	SuctionOff = { [-1] = "SuctionOffNeg", [1] = "SuctionOffPos" },
}

-- One step of the ball's forces: buoyancy, drag, goal suction, boost strips, speed cap.
-- suctionOff[sign] is the server time until which that goal's suction is off.
function BallPhysics.step(root: BasePart, force: VectorForce, sim: Sim, suctionScale: number, suctionOff: { [number]: number })
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local mass = root.AssemblyMass
	local g = workspace.Gravity
	local r = B.Radius
	local f = Vector3.zero
	if Geo.signedDistance(pos) < 0 then
		local s = math.clamp((Geo.WaterY - (pos.Y - r)) / (2 * r), 0, 1)
		if s > 0 then
			f += UP * mass * math.min(g * s / B.FloatFraction, g * 3)
			local k = math.min(1, s * 2.5)
			f -= Vector3.new(vel.X, 0, vel.Z) * (mass * B.WaterDragH * k)
			f -= UP * (mass * B.WaterDragV * k * vel.Y)
		end
	end
	f -= vel * (mass * B.AirDrag)
	-- the goals suck water in at the throat, and a ball near a mouth with it (Geo.goalSuction:
	-- only in a cone in front of the mouth, fading out by Config.Goal.SuctionRadius)
	local serverNow = workspace:GetServerTimeNow()
	for _, sign in { -1, 1 } do
		local pull = if serverNow >= (suctionOff[sign] or 0) then Geo.goalSuction(sign, pos) else nil
		if pull then
			f += pull * (mass * suctionScale)
		end
	end
	-- boost strips race the ball down the wall into the pool, like the ducks (Config.Arena.BoostStrips)
	local now = os.clock()
	local strip = if now >= sim.StripOffUntil then Geo.boostStripAt(pos, r) else nil
	if sim.WasOnStrip and not strip then
		sim.StripOffUntil = now + BS.BallCooldown
	end
	sim.WasOnStrip = strip ~= nil
	if strip then
		if vel:Dot(strip) < BS.BallSpeed then
			f += strip * (BS.BallAccel * mass)
		end
	end
	force.Force = f
	if vel.Magnitude > B.MaxSpeed then
		root.AssemblyLinearVelocity = vel.Unit * B.MaxSpeed
	end
end

-- One contact between a duck and the ball. `before` is the ball's velocity, n the contact normal
-- (duck -> ball), duckVel the duck's velocity. Returns the ball's velocity after it, whether it was
-- a real hit (closing speed over HitMinSpeed), whether it was a dribble carry, and the closing speed
-- used (capped at MaxHitSpeed).
function BallPhysics.kick(before: Vector3, n: Vector3, duckVel: Vector3): (Vector3, boolean, boolean, number)
	local rel = math.min((duckVel - before):Dot(n), B.MaxHitSpeed)
	if rel > B.HitMinSpeed then
		local after = before + n * (rel * B.HitMultiplier) + UP * (rel * B.HitLift)
		if after.Magnitude > B.MaxSpeed then
			after = after.Unit * B.MaxSpeed
		end
		return after, true, false, rel
	end
	-- dribble: roll the ball ahead of the duck rather than letting it stall against it
	-- (sideways contacts only: a duck rising under the ball doesn't shove it sideways)
	local nf = Vector3.new(n.X, 0, n.Z)
	if nf.Magnitude > 0.5 then
		nf = nf.Unit
		local toward = math.min(Vector3.new(duckVel.X, 0, duckVel.Z):Dot(nf), B.MaxHitSpeed)
		local ahead = before:Dot(nf)
		local want = toward * B.DribbleCarry
		if toward > B.DribbleMinSpeed and ahead < want then
			local after = before + nf * (want - ahead)
			if after.Magnitude > B.MaxSpeed then
				after = after.Unit * B.MaxSpeed
			end
			return after, false, true, rel
		end
	end
	return before, false, false, rel
end

return BallPhysics
