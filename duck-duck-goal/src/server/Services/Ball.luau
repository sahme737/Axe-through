--!strict
-- The beach ball: server-owned physics (buoyancy, drag, goal suction, speed cap), punchy hits,
-- touch history, goal detection and resets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local BallModel = require(Shared:WaitForChild("BallModel"))
local BallPhysics = require(Shared:WaitForChild("BallPhysics"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))

local B = Config.Ball
local OW = B.Ownership
local ATTR = BallPhysics.Attr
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
-- off one isn't re-caught straight away (BallPhysics keeps that memory)
local sim = BallPhysics.newSim()
local hitRemote: RemoteEvent
local kickRemote: RemoteEvent
-- Network ownership (Config.Ball.Ownership): the player simulating the ball, nil = the server.
-- That player's client runs BallPhysics and its own duck's touches on the ball directly; the server
-- keeps the rules (touch credit, goals) and watches what the ball does (watchOwned).
local owner: Player? = nil
local ownerSince = 0
local nextOwnerCheck = 0
local ownBarred: { [Player]: number } = {} -- os.clock() until which this player can't hold the ball
local watchPos: Vector3? = nil -- the owned ball's position at watchAt (teleport check, every OW.JumpWindow)
local watchAt = 0
local watchSample: { At: number, Speed: number, NearDuck: boolean, OnStrip: boolean }? = nil
local overSpeed = 0 -- consecutive frames the owned ball was over the speed cap
local ownStrikes: { [Player]: number } = {} -- failed checks; each one doubles the next penalty
-- client-detected hits (Config.Ball.ClientHit)
local claimAt: { [Ducks.Duck]: number } = {} -- last accepted client claim (server detection skips the duck for a moment)
local claimCount: { [Player]: number } = {}
local hardHits: { [Player]: { Tokens: number, At: number } } = {} -- hard-hit token buckets (Config.Ball.ClientHit)
-- suction grace: goal sign -> its suction is off until then (server time; Config.Goal.SuctionGrace)
local suctionOffUntil: { [number]: number } = { [-1] = 0, [1] = 0 }
local sentScale = -1
local suctionGrace = true -- off only for Studio trailer capture (Ball.setSuctionGrace)
local swallowing = 0 -- bumped to end a goal swallow (Ball.swallow)
local function setCollide(on: boolean)
	local root = Ball.Root
	if root then
		root.CanCollide = on
	end
end

local function setSuctionOff(sign: number, untilServerTime: number)
	suctionOffUntil[sign] = untilServerTime
	local model = Ball.Model
	if model then
		model:SetAttribute(ATTR.SuctionOff[sign], untilServerTime)
	end
end

-- Hands the ball's simulation to a player's client, or back to the server (nil).
local function setOwner(player: Player?)
	local root = Ball.Root
	local model = Ball.Model
	if not root or not model then
		return
	end
	if player ~= nil and (root.Anchored or not Ball.Live) then
		player = nil
	end
	if owner == player then
		return
	end
	owner = player
	ownerSince = os.clock()
	watchPos = nil
	watchSample = nil
	overSpeed = 0
	model:SetAttribute(ATTR.Owner, if player then player.UserId else 0)
	if not root.Anchored then
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
end


-- Ball heat 0..1 (model attribute Heat, drawn by Water's comet): 1 after a hit at heatSpeed() or
-- faster, cooling over Config.BallHeat.DecayTime (CoolRate times faster under CoolSpeed).
local heat = 0
local function heatSpeed(): number
	local H = (Config :: any).BallHeat
	local v = if type(H) == "table" then H.Speed else nil
	return if type(v) == "number" then v else Config.Juice.ScreamerSpeed
end
local function setHeat(v: number)
	heat = v
	local model = Ball.Model
	if model then
		-- written in 0.05 steps so a cooling ball sends ~20 updates, not one a frame
		local step = math.floor(v * 20 + 0.5) / 20
		if model:GetAttribute("Heat") ~= step then
			model:SetAttribute("Heat", step)
		end
	end
end
local function coolHeat(dt: number, speed: number)
	if heat <= 0 then
		return
	end
	local H = (Config :: any).BallHeat
	local decay = if type(H) == "table" and type(H.DecayTime) == "number" then H.DecayTime else 3
	local coolSpeed = if type(H) == "table" and type(H.CoolSpeed) == "number" then H.CoolSpeed else 50
	local coolRate = if type(H) == "table" and type(H.CoolRate) == "number" then H.CoolRate else 4
	local rate = dt / math.max(decay, 0.05)
	if speed < coolSpeed then
		rate *= coolRate
	end
	setHeat(math.max(0, heat - rate))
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
	model:SetAttribute(ATTR.Owner, 0)
	model:SetAttribute(ATTR.SuctionScale, Ball.SuctionScale)
	model:SetAttribute(ATTR.SuctionOff[-1], 0)
	model:SetAttribute(ATTR.SuctionOff[1], 0)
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
	setOwner(nil)
	swallowing += 1 -- ends a swallow still running
	sim.StripOffUntil = 0
	sim.WasOnStrip = false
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
	setHeat(0)
	setSuctionOff(-1, 0)
	setSuctionOff(1, 0)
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
	setOwner(nil)
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	Ball.Live = true
	nextOwnerCheck = 0 -- hand it to a player on the next frame (Config.Ball.Ownership)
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
	setOwner(nil)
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
	setOwner(nil)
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
	BallPhysics.step(root, force, sim, Ball.SuctionScale, suctionOffUntil)
end

-- One contact between a duck and the ball: the punchy kick, the dribble carry, touch credit.
-- n is the contact normal (duck -> ball); duckVel the duck's velocity (from its owner's client for
-- players, so it's capped). Server detection and accepted client claims both come through here.
-- Returns true for a real hit (relative speed over HitMinSpeed), false for a carry or a tap.
-- `claimedBefore` is the ball's velocity just before the touch as the ball's owner saw it (only on
-- that owner's own claims: its client has already kicked the ball, so nothing is applied here).
local function applyTouch(
	root: Part,
	duck: Ducks.Duck,
	n: Vector3,
	duckVel: Vector3,
	wasNear: boolean,
	now: number,
	claimedBefore: Vector3?
): boolean
	lastHit[duck] = now
	local bpos = root.Position
	local before = claimedBefore or root.AssemblyLinearVelocity
	local after, hit, carried, rel = BallPhysics.kick(before, n, duckVel)
	local holder = owner
	local own = holder ~= nil and duck.Player == holder -- the owner's own duck: its client moves the ball
	if hit or carried then
		if holder == nil then
			root.AssemblyLinearVelocity = after
		elseif not (own and claimedBefore ~= nil) then
			-- a touch the ball's owner hasn't applied itself (a bot, another player, or the owner's
			-- own duck blocking a shot without swimming at it): its client runs the same kick on the
			-- ball as it stands there, so a late or repeated message can't stack
			kickRemote:FireClient(holder, n, duckVel)
		end
	end
	if hit then
		local at = bpos - n * B.Radius
		if own and claimedBefore ~= nil and holder then
			-- the owner's client already drew its own hit (BallFx)
			for _, p in Players:GetPlayers() do
				if p ~= holder then
					hitRemote:FireClient(p, at, after.Magnitude, rel, duck.Model)
				end
			end
		else
			hitRemote:FireAllClients(at, after.Magnitude, rel, duck.Model)
		end
		-- heat comet (Config.BallHeat): a screamer lights the ball up
		if after.Magnitude >= heatSpeed() then
			setHeat(1)
		end
	end
	-- suction grace: a defender HITTING the ball away from its own goal mouth (a clearance). Resting
	-- against the ball or carrying it doesn't count, or a keeper leaning on it would switch the
	-- suction off for good.
	local ownSign = Config.Teams[duck.Team].Sign
	local mouth = Geo.goalFrame(ownSign).Position
	if suctionGrace and hit and n:Dot(bpos - mouth) > 0 and (bpos - mouth).Magnitude <= Config.Goal.SuctionGraceRadius then
		setSuctionOff(ownSign, workspace:GetServerTimeNow() + Config.Goal.SuctionGrace)
	end
	if hit or carried or not wasNear then
		duck.Touches += 1 -- activity (AFK guard on rewards)
	end
	-- only real hits and new contacts count as touches (no points for resting on it)
	local cb = Ball.OnTouch
	if cb and (hit or not wasNear) then
		cb(duck, before, after)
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
	return hit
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
			local n = if offset.Magnitude > 1e-3 then offset.Unit else UP
			-- the ball's owner: its own client detects and applies the touches its duck swims into
			-- (and claims them); a contact it is not moving into is still ours to detect
			if owner ~= nil and duck.Player == owner and duck.Root.AssemblyLinearVelocity:Dot(n) > 0 then
				claimed = true
			end
			if near and not claimed and now - (lastHit[duck] or 0) > B.HitCooldown then
				applyTouch(root, duck, n, duck.Root.AssemblyLinearVelocity, wasNear, now)
			end
		end
	end
end

-- A player's client says its duck touched the ball (Config.Ball.ClientHit), sending where it saw
-- the ball and its own duck and the duck's velocity. Checked against the server's own positions and
-- speeds (and the contact direction); a good claim gets the normal kick at once.
local function finite(v: Vector3): boolean
	return v == v and v.Magnitude < 1e5
end

local function onClaim(player: Player, clientBallPos: unknown, duckVel: unknown, clientDuckPos: unknown, clientBefore: unknown)
	if not CH.Enabled then
		return
	end
	if typeof(clientBallPos) ~= "Vector3" or typeof(duckVel) ~= "Vector3" or typeof(clientDuckPos) ~= "Vector3" then
		return
	end
	local ballPos = clientBallPos :: Vector3
	local vel = duckVel :: Vector3
	local cduck = clientDuckPos :: Vector3
	-- NaN / inf guard
	if not finite(ballPos) or not finite(vel) or not finite(cduck) then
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
	-- (the owner's client keeps the cooldown itself and has already moved the ball: allow for jitter
	-- between two of its claims rather than drop the second one's credit)
	local cooldown = if player == owner then B.HitCooldown * 0.5 else B.HitCooldown
	if now - (lastHit[duck] or 0) <= cooldown then
		return
	end
	local bpos = root.Position
	local dpos = duck.Root.Position
	local serverOffset = bpos - dpos
	local gap = serverOffset.Magnitude - B.Radius - Config.Duck.Radius
	if gap > CH.MaxLagDistance then
		return
	end
	if (ballPos - bpos).Magnitude > CH.MaxBallOffset then
		return
	end
	-- the claimed duck position: near the server's duck, and really touching the claimed ball
	if (cduck - dpos).Magnitude > CH.MaxLagDistance then
		return
	end
	local offset = ballPos - cduck
	if offset.Magnitude > B.Radius + Config.Duck.Radius + B.TouchRange + CH.ContactSlack then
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
	-- contact normal from the client's own pair (same moment), which must roughly agree with the
	-- server's view, and the duck must be moving into the ball along it
	local n = if offset.Magnitude > 1e-3 then offset.Unit else UP
	if serverOffset.Magnitude > 1e-3 and n:Dot(serverOffset.Unit) < CH.MinDirectionDot then
		return
	end
	if vel:Dot(n) <= 0 then
		return
	end
	-- the ball's owner reports the ball's velocity just before its hit (the server's copy may already
	-- show the result); anyone else's claim is judged against the server's copy
	local before: Vector3? = nil
	if player == owner and typeof(clientBefore) == "Vector3" and finite(clientBefore :: Vector3) then
		local cb = clientBefore :: Vector3
		before = if cb.Magnitude > B.MaxSpeed then cb.Unit * B.MaxSpeed else cb
	end
	-- hard hits are rationed (token bucket): a stream of forged claims can't cannon the ball
	if (vel - (before or root.AssemblyLinearVelocity)):Dot(n) >= CH.HardHit then
		local bucket = hardHits[player]
		if not bucket then
			bucket = { Tokens = CH.HardBurst, At = now }
			hardHits[player] = bucket
		end
		bucket.Tokens = math.min(CH.HardBurst, bucket.Tokens + (now - bucket.At) * CH.HardPerSecond)
		bucket.At = now
		if bucket.Tokens < 1 then
			return
		end
		bucket.Tokens -= 1
	end
	local wasNear = inRange[duck] == true
	inRange[duck] = true
	claimAt[duck] = now
	-- the knock-back from a real hit is a legit speed change: only then keep the anti-cheat off
	if applyTouch(root, duck, n, vel, wasNear, now, before) then
		Ducks.exempt(duck, Config.Duck.AntiCheat.ClientHitGrace)
	end
end

----------------------------------------------------------------------------------------------------
-- Network ownership (Config.Ball.Ownership)
----------------------------------------------------------------------------------------------------

-- Who should simulate the ball: with one player in the match, that player (their own touches are
-- then always instant); with several, the nearest one inside Radius, kept until someone else is
-- clearly nearer (Margin, after MinHold) or the holder is past Release. nil = the server.
local function pickOwner(root: Part, now: number): Player?
	if not OW.Enabled then
		return nil
	end
	local bpos = root.Position
	local humans = 0
	local best: Player? = nil
	local bestDist = math.huge
	local holderDist = math.huge
	for _, duck in Ducks.List do
		local p = duck.Player
		if p then
			humans += 1
			local ok = p.Parent ~= nil
				and not duck.Rescuing
				and not duck.Root.Anchored
				and now >= (ownBarred[p] or 0)
				and p:GetNetworkPing() <= OW.MaxPing
			if ok then
				local d = (duck.Root.Position - bpos).Magnitude
				if p == owner then
					holderDist = d
				end
				if d < bestDist then
					best, bestDist = p, d
				end
			end
		end
	end
	if not best then
		return nil
	end
	if humans == 1 and OW.SoloAlways then
		return best
	end
	if owner ~= nil and holderDist < math.huge then
		-- keep the holder unless it has drifted off or someone is clearly nearer
		local steal = best ~= owner and now - ownerSince >= OW.MinHold and bestDist + OW.Margin < holderDist
		if holderDist <= OW.Release and not steal then
			return owner
		end
	end
	return if bestDist <= OW.Radius then best else nil
end

-- The owner's client moved the ball in a way the game can't: the server takes the ball back and
-- that player can't hold it for OW.Penalty seconds (they keep playing; only their hits go through
-- the server again).
local function revoke(root: Part, player: Player, restore: Vector3?)
	local strikes = (ownStrikes[player] or 0) + 1
	ownStrikes[player] = strikes
	ownBarred[player] = os.clock() + math.min(OW.Penalty * 2 ^ (strikes - 1), OW.PenaltyMax)
	setOwner(nil)
	if restore then
		root.CFrame = CFrame.new(restore)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		lastPos = restore
	elseif root.AssemblyLinearVelocity.Magnitude > B.MaxSpeed then
		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity.Unit * B.MaxSpeed
	end
end

-- Sanity checks on a ball a client is simulating: speed cap, no teleports, and no speed out of
-- nowhere (a big speed gain with no duck near the ball, off the strips and away from the goals).
local function watchOwned(root: Part, holder: Player, now: number)
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	if now - ownerSince < OW.SettleTime then
		watchPos = nil
		watchSample = nil
		return -- the handover itself can show a small jump
	end
	-- (a few frames in a row: one sample can spike on a collision before the owner's cap runs)
	if vel.Magnitude > B.MaxSpeed * OW.SpeedSlack then
		overSpeed += 1
		if overSpeed >= OW.SpeedFrames then
			overSpeed = 0
			revoke(root, holder, nil)
			return
		end
	else
		overSpeed = 0
	end
	-- (measured over a window, not per frame: a client's updates arrive in bursts)
	local prev = watchPos
	if not prev then
		watchPos, watchAt = pos, now
	elseif now - watchAt >= OW.JumpWindow then
		local limit = B.MaxSpeed * OW.JumpFactor * (now - watchAt) + OW.JumpSlack
		watchPos, watchAt = pos, now
		if (pos - prev).Magnitude > limit then
			revoke(root, holder, prev)
			return
		end
	end
	local sample = watchSample
	if not sample or now - sample.At >= OW.GainWindow then
		local near = false
		local reach = B.Radius + Config.Duck.Radius + OW.GainReach
		for _, duck in Ducks.List do
			if (duck.Root.Position - pos).Magnitude < reach then
				near = true
				break
			end
		end
		-- total speed, with room for what gravity and buoyancy can add in the time between samples
		local speed = vel.Magnitude
		local onStrip = Geo.boostStripAt(pos, B.Radius) ~= nil
		local room = if sample then OW.GainLimit + OW.GainPerSecond * (now - sample.At) else 0
		if sample and not near and not sample.NearDuck and speed - sample.Speed > room then
			local excused = onStrip or sample.OnStrip
			for _, sign in { -1, 1 } do
				if (pos - Geo.goalFrame(sign).Position).Magnitude <= Config.Goal.SuctionRadius + B.Radius then
					excused = true
				end
			end
			if not excused then
				revoke(root, holder, nil)
				return
			end
		end
		watchSample = { At = now, Speed = speed, NearDuck = near, OnStrip = onStrip }
	end
end

local function onHeartbeat(dt: number)
	local root = Ball.Root
	if root then
		coolHeat(dt, if root.Anchored then 0 else root.AssemblyLinearVelocity.Magnitude)
	end
	local model = Ball.Model
	if model and sentScale ~= Ball.SuctionScale then
		sentScale = Ball.SuctionScale
		model:SetAttribute(ATTR.SuctionScale, sentScale)
	end
	if not root or not Ball.Live or root.Anchored then
		return
	end
	local clock = os.clock()
	if clock >= nextOwnerCheck then
		nextOwnerCheck = clock + OW.Check
		setOwner(pickOwner(root, clock))
	end
	local holder = owner
	if holder == nil then
		physics(root)
	elseif holder.Parent == nil then
		setOwner(nil)
	else
		watchOwned(root, holder, clock)
	end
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
	kickRemote = Net.get(Net.Meta.BallKick)
	-- forget a duck's hit timer and contact flag once it's gone
	table.insert(Ducks.OnRemoved, function(duck: Ducks.Duck)
		lastHit[duck] = nil
		inRange[duck] = nil
		claimAt[duck] = nil
	end)
	Net.get(Net.Meta.BallTouch).OnServerEvent:Connect(onClaim)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		hardHits[player] = nil
		claimCount[player] = nil
		ownBarred[player] = nil
		ownStrikes[player] = nil
		if owner == player then
			setOwner(nil)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			table.clear(claimCount)
		end
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Studio trailer capture (Services/Trailer): false = a clearance doesn't switch the goal's pull off
function Ball.setSuctionGrace(on: boolean)
	suctionGrace = on
end

return Ball
