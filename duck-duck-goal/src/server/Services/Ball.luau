--!strict
-- The beach ball: server-owned physics (buoyancy, drag, goal suction, speed cap), punchy hits,
-- touch history, goal detection and resets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local BallModel = require(Shared:WaitForChild("BallModel"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))

local B = Config.Ball
local BS = Config.Arena.BoostStrips
local UP = Vector3.yAxis

local Ball = {}

Ball.Model = nil :: Model?
Ball.Root = nil :: Part?
Ball.Live = false -- false while frozen for kickoff or a goal
Ball.SuctionScale = 1 -- goal suction multiplier (the tutorial turns it up)

-- set by Match
Ball.OnTouch = nil :: ((duck: Ducks.Duck, ballVelBefore: Vector3, ballVelAfter: Vector3) -> ())?
Ball.OnCarry = nil :: ((duck: Ducks.Duck) -> ())?
Ball.OnGoal = nil :: ((goalSign: number) -> ())?
-- set by Feel (head dribble): every dribble carry, alongside OnCarry (which Match owns)
Ball.OnDribble = nil :: ((duck: Ducks.Duck) -> ())?

local CH = B.ClientHit

local force: VectorForce
local lastHit: { [Ducks.Duck]: number } = {}
local inRange: { [Ducks.Duck]: boolean } = {}
local lastPos: Vector3? = nil
local stillSince = 0
-- boost strips: after the ball leaves a strip it ignores strips for a moment, so a ball knocked
-- off one isn't re-caught straight away
local stripOffUntil = 0
local wasOnStrip = false
local hitRemote: RemoteEvent
-- client-detected hits (Config.Ball.ClientHit)
local claimAt: { [Ducks.Duck]: number } = {} -- last accepted client claim (server detection skips the duck for a moment)
local claimCount: { [Player]: number } = {}
-- suction grace: goal sign -> its suction is off until then (Config.Goal.SuctionGrace)
local suctionOffUntil: { [number]: number } = { [-1] = 0, [1] = 0 }
local swallowing = 0 -- bumped to end a goal swallow (Ball.swallow)
local function setCollide(on: boolean)
	local root = Ball.Root
	if root then
		root.CanCollide = on
	end
end


local function spawnPosition(): Vector3
	return Config.Arena.Origin + Vector3.new(0, B.SpawnHeight, 0)
end

function Ball.create(parent: Instance)
	local model, root = BallModel.build(1)
	root.CollisionGroup = Config.CollisionGroups.Bodies
	root.Anchored = true
	local att = Instance.new("Attachment")
	att.Parent = root
	force = Instance.new("VectorForce")
	force.Attachment0 = att
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = root
	model.Parent = parent
	model:PivotTo(CFrame.new(spawnPosition()))
	Ball.Model = model
	Ball.Root = root
	Ducks.BallRoot = root
	Ducks.excludeFromRays(model)
end

-- Freeze the ball over the centre spot, ready for kickoff.
function Ball.reset(panelSet: number?)
	local root = Ball.Root
	local model = Ball.Model
	if not root or not model then
		return
	end
	Ball.Live = false
	swallowing += 1 -- ends a swallow still running
	stripOffUntil = 0
	wasOnStrip = false
	setCollide(true)
	root.Anchored = true
	model:PivotTo(CFrame.new(spawnPosition()))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	force.Force = Vector3.zero
	if panelSet then
		local colors = Config.Colors.BallPanels[panelSet]
		if colors then
			-- stripes (part ball) and gores (mesh ball) carry their colour slot as PanelIndex
			for _, p in model:GetChildren() do
				local i = p:GetAttribute("PanelIndex")
				if p:IsA("BasePart") and type(i) == "number" and colors[i] then
					p.Color = colors[i]
				end
			end
		end
	end
	table.clear(lastHit)
	table.clear(inRange)
	table.clear(claimAt)
	suctionOffUntil[-1], suctionOffUntil[1] = 0, 0
	lastPos = nil
	stillSince = os.clock()
end

-- Freeze the ball at a position (the tutorial sets it up; Ball.release() lets it go).
function Ball.moveTo(pos: Vector3)
	Ball.reset()
	local model = Ball.Model
	if model then
		model:PivotTo(CFrame.new(pos))
	end
end

function Ball.release()
	local root = Ball.Root
	if not root then
		return
	end
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	Ball.Live = true
end

-- Goal: the funnel swallows the ball. It stays a physics body (server-owned, collisions off,
-- gravity cancelled) and is steered with velocity along a Hermite curve from where it scored to
-- just past the throat: it leaves at its real speed along the funnel axis and eases to rest, never
-- leaving the cone. Steering by velocity keeps the normal physics smoothing on clients (and in the
-- replay's recording); at the end it is anchored out of sight.
function Ball.swallow(sign: number)
	local root = Ball.Root
	if not root then
		return
	end
	Ball.Live = false
	swallowing += 1
	local token = swallowing
	local G = Config.Goal
	local cf = Geo.goalFrame(sign)
	local axis = cf.LookVector
	local p0 = root.Position
	local p1 = cf.Position + axis * (G.Depth + G.SwallowExtra)
	local T = G.SwallowTime
	-- start tangent: the incoming speed along the funnel axis only, capped
	local along = math.clamp(root.AssemblyLinearVelocity:Dot(axis), 0, G.SwallowMaxEntry)
	local m0 = axis * (along * T)
	local lp0 = cf:PointToObjectSpace(p0)
	local radial0 = Vector2.new(lp0.X, lp0.Y).Magnitude
	local function curve(t: number): Vector3
		local t2, t3 = t * t, t * t * t
		local p = p0 * (2 * t3 - 3 * t2 + 1) + m0 * (t3 - 2 * t2 + t) + p1 * (-2 * t3 + 3 * t2)
		-- keep the ball inside the funnel at every depth
		local lp = cf:PointToObjectSpace(p)
		local depth = -lp.Z
		if depth > 0 then
			local maxR = math.max(0, Geo.goalRadiusAt(math.min(depth, G.Depth)) - B.Radius)
			-- ease the clamp in, so a ball scored off-axis isn't jerked inward on the first frame
			local ease = math.clamp(t / 0.2, 0, 1)
			maxR = math.max(maxR, radial0 * (1 - ease * ease * (3 - 2 * ease)))
			local radial = Vector2.new(lp.X, lp.Y)
			if radial.Magnitude > maxR then
				radial = if radial.Magnitude > 0 then radial.Unit * maxR else radial
				p = cf:PointToWorldSpace(Vector3.new(radial.X, radial.Y, lp.Z))
			end
		end
		return p
	end
	setCollide(false)
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	force.Force = Vector3.yAxis * (root.AssemblyMass * workspace.Gravity)
	local spinAxis = axis:Cross(Vector3.yAxis)
	spinAxis = if spinAxis.Magnitude > 0.01 then spinAxis.Unit else Vector3.xAxis
	root.AssemblyAngularVelocity = spinAxis * (G.SwallowSpin / T)
	local t0 = os.clock()
	task.spawn(function()
		while token == swallowing and not Ball.Live and root.Parent do
			local dt = RunService.Heartbeat:Wait()
			if token ~= swallowing or Ball.Live then
				return
			end
			local t = (os.clock() - t0) / T
			if t >= 1 then
				break
			end
			local h = math.max(dt, 1 / 60) / T
			local target = curve(math.min(1, t + h))
			-- velocity that lands on the next curve point, with a pull back onto the curve
			root.AssemblyLinearVelocity = (target - root.Position) / math.max(dt, 1 / 60)
		end
		if token == swallowing and not Ball.Live and root.Parent then
			force.Force = Vector3.zero
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.Anchored = true
			local model = root.Parent :: Model
			local offset = root.CFrame:ToObjectSpace(model:GetPivot())
			model:PivotTo((root.CFrame - root.Position + p1) * offset)
		end
	end)
end

-- Hold the ball where it is (goal celebration).
function Ball.hold()
	local root = Ball.Root
	if not root then
		return
	end
	swallowing += 1 -- stops a swallow in progress
	setCollide(true)
	Ball.Live = false
	root.Anchored = true
	force.Force = Vector3.zero
end

-- Simple ballistic look-ahead (gravity and air drag, no water): does this flight reach the goal?
function Ball.headingInto(sign: number, pos: Vector3, vel: Vector3, seconds: number): boolean
	local g = Config.Gravity
	local target = Geo.goalTarget(sign)
	local dt = 1 / 30
	local p, v = pos, vel
	local t = 0
	while t < seconds do
		v -= UP * g * dt
		v *= (1 - B.AirDrag * dt)
		p += v * dt
		if p.Y < Geo.WaterY + B.Radius * 0.4 and v.Y < 0 then
			-- skims along the water: keep it on the surface
			p = Vector3.new(p.X, Geo.WaterY + B.Radius * 0.4, p.Z)
			v = Vector3.new(v.X * 0.96, 0, v.Z * 0.96)
		end
		if (p - target).Magnitude < Config.Goal.MouthRadius then
			return true
		end
		if Geo.signedDistance(p) > Geo.WallOffset then
			return false
		end
		t += dt
	end
	return false
end

local function physics(root: Part)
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
	local clock = os.clock()
	for _, sign in { -1, 1 } do
		local pull = if clock >= suctionOffUntil[sign] then Geo.goalSuction(sign, pos) else nil
		if pull then
			f += pull * (mass * Ball.SuctionScale)
		end
	end
	-- boost strips race the ball down the wall into the pool, like the ducks (Config.Arena.BoostStrips)
	local now = os.clock()
	local strip = if now >= stripOffUntil then Geo.boostStripAt(pos, r) else nil
	if wasOnStrip and not strip then
		stripOffUntil = now + BS.BallCooldown
	end
	wasOnStrip = strip ~= nil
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

-- One contact between a duck and the ball: the punchy kick, the dribble carry, touch credit.
-- n is the contact normal (duck -> ball); duckVel the duck's velocity (from its owner's client for
-- players, so it's capped). Server detection and accepted client claims both come through here.
local function applyTouch(root: Part, duck: Ducks.Duck, n: Vector3, duckVel: Vector3, wasNear: boolean, now: number)
	lastHit[duck] = now
	local bpos = root.Position
	local before = root.AssemblyLinearVelocity
	local rel = math.min((duckVel - before):Dot(n), B.MaxHitSpeed)
	local hit = rel > B.HitMinSpeed
	-- dribble: roll the ball ahead of the duck rather than letting it stall against it
	-- (sideways contacts only: a duck rising under the ball doesn't shove it sideways)
	local carried = false
	local nf = Vector3.new(n.X, 0, n.Z)
	if not hit and nf.Magnitude > 0.5 then
		nf = nf.Unit
		local toward = math.min(Vector3.new(duckVel.X, 0, duckVel.Z):Dot(nf), B.MaxHitSpeed)
		local ahead = before:Dot(nf)
		local want = toward * B.DribbleCarry
		if toward > B.DribbleMinSpeed and ahead < want then
			local after = before + nf * (want - ahead)
			if after.Magnitude > B.MaxSpeed then
				after = after.Unit * B.MaxSpeed
			end
			root.AssemblyLinearVelocity = after
			carried = true
		end
	end
	if hit then
		local after = before + n * (rel * B.HitMultiplier) + UP * (rel * B.HitLift)
		if after.Magnitude > B.MaxSpeed then
			after = after.Unit * B.MaxSpeed
		end
		root.AssemblyLinearVelocity = after
		hitRemote:FireAllClients(bpos - n * B.Radius, after.Magnitude, rel, duck.Model)
	end
	-- suction grace: a defender touching the ball near its own goal mouth (a clearance)
	local ownSign = Config.Teams[duck.Team].Sign
	if (bpos - Geo.goalFrame(ownSign).Position).Magnitude <= Config.Goal.SuctionGraceRadius then
		suctionOffUntil[ownSign] = now + Config.Goal.SuctionGrace
	end
	if hit or carried or not wasNear then
		duck.Touches += 1 -- activity (AFK guard on rewards)
	end
	-- only real hits and new contacts count as touches (no points for resting on it)
	local cb = Ball.OnTouch
	if cb and (hit or not wasNear) then
		cb(duck, before, root.AssemblyLinearVelocity)
	elseif carried then
		-- a dribble keeps the duck as the last toucher (goal credit) without farming points
		local carry = Ball.OnCarry
		if carry then
			carry(duck)
		end
	end
	if carried then
		local dribble = Ball.OnDribble
		if dribble then
			dribble(duck)
		end
	end
end

local function touches(root: Part)
	local now = os.clock()
	local bpos = root.Position
	local reach = B.Radius + Config.Duck.Radius + B.TouchRange
	for _, duck in Ducks.List do
		if not duck.Frozen then
			local dpos = duck.Root.Position
			local offset = bpos - dpos
			local near = offset.Magnitude < reach
			local wasNear = inRange[duck] == true
			inRange[duck] = near or nil
			-- a player whose client just claimed this touch: its own claim already kicked the ball
			local claimed = now - (claimAt[duck] or -math.huge) < CH.DedupeWindow
			if near and not claimed and now - (lastHit[duck] or 0) > B.HitCooldown then
				local n = if offset.Magnitude > 1e-3 then offset.Unit else UP
				applyTouch(root, duck, n, duck.Root.AssemblyLinearVelocity, wasNear, now)
			end
		end
	end
end

-- A player's client says its duck touched the ball (Config.Ball.ClientHit). Checked against the
-- server's own positions and speeds; a good claim gets the normal kick at once.
local function onClaim(player: Player, clientBallPos: unknown, duckVel: unknown)
	if not CH.Enabled then
		return
	end
	if typeof(clientBallPos) ~= "Vector3" or typeof(duckVel) ~= "Vector3" then
		return
	end
	local ballPos = clientBallPos :: Vector3
	local vel = duckVel :: Vector3
	-- NaN / inf guard
	if ballPos ~= ballPos or vel ~= vel or vel.Magnitude == math.huge or ballPos.Magnitude > 1e5 then
		return
	end
	local count = (claimCount[player] or 0) + 1
	claimCount[player] = count
	if count > CH.MaxPerSecond then
		return
	end
	local root = Ball.Root
	if not root or not Ball.Live or root.Anchored then
		return
	end
	local duck = Ducks.forPlayer(player)
	if not duck or duck.Frozen or duck.Rescuing or duck.Root.Anchored then
		return
	end
	local now = os.clock()
	if now - (lastHit[duck] or 0) <= B.HitCooldown then
		return
	end
	local bpos = root.Position
	local dpos = duck.Root.Position
	local gap = (bpos - dpos).Magnitude - B.Radius - Config.Duck.Radius
	if gap > CH.MaxLagDistance then
		return
	end
	if (ballPos - bpos).Magnitude > CH.MaxBallOffset then
		return
	end
	local claimed = vel.Magnitude
	if claimed > CH.MaxClaimSpeed then
		return
	end
	local seen = duck.Root.AssemblyLinearVelocity.Magnitude
	if math.abs(claimed - seen) > CH.SpeedTolerance then
		return
	end
	-- contact normal: where the client saw the ball, from where the duck is now (the duck's position
	-- arrives with the same lag as the claim), falling back to the server's view
	local offset = ballPos - dpos
	if offset.Magnitude < 1e-3 then
		offset = bpos - dpos
	end
	local n = if offset.Magnitude > 1e-3 then offset.Unit else UP
	local wasNear = inRange[duck] == true
	inRange[duck] = true
	claimAt[duck] = now
	Ducks.exempt(duck, Config.Duck.AntiCheat.ClientHitGrace)
	applyTouch(root, duck, n, vel, wasNear, now)
end

local function onHeartbeat()
	local root = Ball.Root
	if not root or not Ball.Live or root.Anchored then
		return
	end
	physics(root)
	touches(root)
	local pos = root.Position
	local prev = lastPos or pos
	lastPos = pos
	local midway = (prev + pos) / 2
	for _, sign in { -1, 1 } do
		-- also test halfway from last frame so a very fast shot can't skip the scoring zone
		if Geo.isInGoal(sign, pos) or Geo.isInGoal(sign, midway) then
			local cb = Ball.OnGoal
			if cb then
				cb(sign)
			end
			return
		end
	end
	-- stuck somewhere (or parked on a ledge): drop it at the centre again
	local now = os.clock()
	-- a ball floating in the pool is always reachable, so only count time spent still out of the
	-- water (on the deck, on a goal's lip, wedged against the glass)
	local floating = Geo.signedDistance(pos) < 0 and pos.Y < Geo.WaterY + B.Radius * 1.2
	if root.AssemblyLinearVelocity.Magnitude > 2 or floating then
		stillSince = now
	end
	if Geo.isOutOfBounds(pos, Config.Match.OutOfBoundsMargin) or now - stillSince > B.StuckTime then
		Ball.reset()
		Ball.release()
	end
end

function Ball.start()
	hitRemote = Net.get(Net.ToClient.BallHit)
	-- forget a duck's hit timer and contact flag once it's gone
	table.insert(Ducks.OnRemoved, function(duck: Ducks.Duck)
		lastHit[duck] = nil
		inRange[duck] = nil
		claimAt[duck] = nil
	end)
	Net.get(Net.Meta.BallTouch).OnServerEvent:Connect(onClaim)
	task.spawn(function()
		while true do
			task.wait(1)
			table.clear(claimCount)
		end
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
end

return Ball
