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
local UP = Vector3.yAxis

local Ball = {}

Ball.Model = nil :: Model?
Ball.Root = nil :: Part?
Ball.Live = false -- false while frozen for kickoff or a goal
Ball.SuctionScale = 1 -- goal suction multiplier (the tutorial turns it up)

-- set by Match
Ball.OnTouch = nil :: ((duck: Ducks.Duck, ballVelBefore: Vector3, ballVelAfter: Vector3) -> ())?
Ball.OnGoal = nil :: ((goalSign: number) -> ())?

local force: VectorForce
local lastHit: { [Ducks.Duck]: number } = {}
local inRange: { [Ducks.Duck]: boolean } = {}
local lastPos: Vector3? = nil
local stillSince = 0
local hitRemote: RemoteEvent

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

-- Goal: the funnel swallows the ball. It is anchored and drawn smoothly down the funnel axis into
-- the throat (easing in, spinning), so every goal reads as the suction pulling it in.
local swallowing = 0
function Ball.swallow(sign: number)
	local root = Ball.Root
	if not root then
		return
	end
	Ball.Live = false
	force.Force = Vector3.zero
	local vel = root.AssemblyLinearVelocity
	root.Anchored = true
	swallowing += 1
	local token = swallowing
	local model = root.Parent :: Model
	local G = Config.Goal
	local cf = Geo.goalFrame(sign)
	local start = root.Position
	local finish = cf.Position + cf.LookVector * (G.Depth + G.SwallowExtra)
	local spinAxis = cf.LookVector:Cross(Vector3.yAxis)
	spinAxis = if spinAxis.Magnitude > 0.01 then spinAxis.Unit else Vector3.xAxis
	-- carry a little of the incoming velocity so it doesn't stop dead before being drawn in
	local carry = vel * math.min(0.15, G.SwallowTime * 0.2)
	local t0 = os.clock()
	local rot = root.CFrame - root.Position
	local pivotOffset = root.CFrame:ToObjectSpace(model:GetPivot())
	task.spawn(function()
		while token == swallowing and not Ball.Live and model.Parent do
			local t = math.clamp((os.clock() - t0) / G.SwallowTime, 0, 1)
			local e = t * t * (3 - 2 * t) -- smoothstep
			local p = start:Lerp(finish, e) + carry * math.sin(math.pi * t)
			local spin = CFrame.fromAxisAngle(spinAxis, G.SwallowSpin * e)
			model:PivotTo(CFrame.new(p) * spin * rot * pivotOffset)
			if t >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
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
	for _, sign in { -1, 1 } do
		local pull = Geo.goalSuction(sign, pos)
		if pull then
			f += pull * (mass * Ball.SuctionScale)
		end
	end
	force.Force = f
	if vel.Magnitude > B.MaxSpeed then
		root.AssemblyLinearVelocity = vel.Unit * B.MaxSpeed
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
			if near and now - (lastHit[duck] or 0) > B.HitCooldown then
				lastHit[duck] = now
				local n = if offset.Magnitude > 1e-3 then offset.Unit else UP
				local before = root.AssemblyLinearVelocity
				-- the duck's velocity comes from its owner's client, so cap what it can add
				local rel = math.min((duck.Root.AssemblyLinearVelocity - before):Dot(n), B.MaxHitSpeed)
				local hit = rel > B.HitMinSpeed
				if hit then
					local after = before + n * (rel * B.HitMultiplier) + UP * (rel * B.HitLift)
					if after.Magnitude > B.MaxSpeed then
						after = after.Unit * B.MaxSpeed
					end
					root.AssemblyLinearVelocity = after
					hitRemote:FireAllClients(bpos - n * B.Radius, after.Magnitude)
				end
				-- only real hits and new contacts count as touches (no points for resting on it)
				local cb = Ball.OnTouch
				if cb and (hit or not wasNear) then
					cb(duck, before, root.AssemblyLinearVelocity)
				end
			end
		end
	end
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
	RunService.Heartbeat:Connect(onHeartbeat)
end

return Ball
