--!strict
-- Spawns ducks for players and bots, owns their boost meters, kickoff placement, network ownership,
-- out-of-bounds rescue, activity counters (AFK guard) and the sanity checks on player-owned ducks
-- (speed, spikes, boost meter, height: Config.Duck.AntiCheat).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local DuckPhysics = require(Shared:WaitForChild("DuckPhysics"))

local D = Config.Duck

export type Duck = {
	Model: Model,
	Root: Part,
	Rig: DuckPhysics.Rig,
	State: DuckPhysics.State,
	Input: DuckPhysics.Input,
	Player: Player?,
	IsBot: boolean,
	Team: string,
	Name: string,
	Slot: number,
	Boost: number,
	Boosting: boolean,
	LastBoost: number,
	Frozen: boolean,
	SpeedStrikes: number,
	Rescuing: boolean,
	BoostToggles: number,
	LastPos: Vector3?,
	CheckTime: number,
	ObservedVel: Vector3?, -- velocity measured by the server from position over the last half-second window
	ExemptFast: number, -- seconds fast on exemptions alone, without the boost meter (decays)
	-- anti-cheat bookkeeping (Config.Duck.AntiCheat)
	OverTime: number, -- seconds over the sustained speed limit (decays)
	PrevSpeed: number, -- last frame's speed
	HitUntil: number, -- touching the ball or another duck until then (plus HitGrace)
	GraceUntil: number, -- boost-meter check exempt until then (strips, wall, landing)
	AirSince: number?, -- took off (or last boosted in the air) at; nil when not airborne
	ViolationTime: number, -- seconds fast while not using the boost meter
	BoostStrikes: { number }, -- times of recent boost-meter strikes
	HighTime: number, -- seconds too high without boost
	SpinUntil: number, -- bonked: spinning (no boost, little steering) until then (Services/Bonk)
	-- activity this match (AFK guard on rewards; Match resets them each match)
	Touches: number,
	Distance: number,
	ActivePos: Vector3?,
}

local Ducks = {}
Ducks.List = {} :: { Duck }
-- called with a duck just before it is destroyed (Ball and others drop their per-duck keys)
Ducks.OnRemoved = {} :: { (Duck) -> () }
-- the ball's root (Ball.create sets it): ducks touching it are exempt from some checks for a moment
Ducks.BallRoot = nil :: BasePart?

local AC = Config.Duck.AntiCheat
-- fastest legit speed (see Config.Duck.AntiCheat)
local FASTEST = math.min(
	D.MaxSpeed,
	math.max(D.BoostTopSpeed, Config.Arena.BoostStrips.Speed, D.BurstMaxFlat, D.JumpMaxFlat) + D.DodgeSpeed
)
local SPEED_LIMIT = FASTEST * AC.SpeedHeadroom
-- a duck this close to the wall surface counts as riding it (Config.Duck.Wall)
local WALL_REACH = D.Radius + D.Wall.Probe + AC.WallSlack
local SPIKE_SPEED = D.BoostTopSpeed * AC.SpikeFactor
local VICTIM_CLAMP = D.BoostTopSpeed * AC.VictimClampFactor
local BOOST_SPEED = D.SwimSpeed * AC.BoostSpeedFactor

local folder: Folder
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

function Ducks.init(arena: Folder)
	folder = arena:WaitForChild("Ducks") :: Folder
	local water = arena:FindFirstChild("Water", true)
	local exclude: { Instance } = { folder }
	if water then
		table.insert(exclude, water)
	end
	rayParams.FilterDescendantsInstances = exclude
end

-- the ball joins the ray exclusion once it exists
function Ducks.excludeFromRays(inst: Instance)
	local list = rayParams.FilterDescendantsInstances
	table.insert(list, inst)
	rayParams.FilterDescendantsInstances = list
end

-- ducks a side in this server's match (Match.configure sets it): picks the kickoff lineup
Ducks.TeamSize = Config.Match.TeamSize

function Ducks.kickoffFrame(team: string, slot: number): CFrame
	local spots = Config.Match.KickoffSpotsBySize[Ducks.TeamSize] or Config.Match.KickoffSpots
	local spot = spots[((slot - 1) % #spots) + 1]
	local sign = Config.Teams[team].Sign
	-- blue spots are written for the negative X side; red mirrors them
	local pos = Config.Arena.Origin + Vector3.new(spot.X * -sign, 0.6, spot.Z)
	return CFrame.lookAt(pos, Vector3.new(Config.Arena.Origin.X, pos.Y, Config.Arena.Origin.Z))
end

local function setOwner(duck: Duck)
	if duck.Root.Anchored then
		return
	end
	local ok = pcall(function()
		if duck.Player and duck.Player.Parent then
			duck.Root:SetNetworkOwner(duck.Player)
		else
			duck.Root:SetNetworkOwner(nil)
		end
	end)
	if not ok then
		warn("[Ducks] could not set network owner for", duck.Name)
	end
end

-- What a duck wears (Shop builds it from the player's equipped items). Looks only.
export type Look = {
	Color: Color3,
	ColorId: string,
	Finish: DuckModel.Finish?,
	Hat: string,
	Trail: string,
	Dunk: string,
	Celebration: string, -- goal celebration cutscene id (Config.Cutscene.Moves)
}

local function setLookAttributes(model: Model, look: Look)
	model:SetAttribute("Hat", look.Hat)
	model:SetAttribute("ColorId", look.ColorId)
	model:SetAttribute("Trail", look.Trail)
	model:SetAttribute("Dunk", look.Dunk)
	model:SetAttribute("Celebration", look.Celebration)
end

-- The name other players see in the feed and goal captions: bots are always labelled.
function Ducks.label(duck: Duck): string
	return if duck.IsBot then duck.Name .. " (bot)" else duck.Name
end

function Ducks.spawn(team: string, name: string, slot: number, player: Player?, look: Look): Duck
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Shape = Enum.PartType.Ball
	root.Size = Vector3.one * (D.Radius * 2)
	root.Transparency = 1
	root.CustomPhysicalProperties = PhysicalProperties.new(D.Density, D.Friction, D.Elasticity, 100, 1)
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CFrame = Ducks.kickoffFrame(team, slot)
	root.Anchored = true
	root.CollisionGroup = Config.CollisionGroups.Bodies
	root.Parent = model
	model.PrimaryPart = root

	DuckModel.build(model, root, look.Color, look.Hat, look.Finish)
	setLookAttributes(model, look)
	local force, align = DuckPhysics.rig(root)

	model:SetAttribute("DisplayName", name)
	model:SetAttribute("Team", team)
	model:SetAttribute("IsBot", player == nil)
	model:SetAttribute("OwnerUserId", if player then player.UserId else 0)
	model:SetAttribute("Boost", 33)
	model:SetAttribute("Boosting", false)
	model:SetAttribute("Frozen", true)
	for _, stat in { "Points", "Goals", "Assists", "Saves", "Shots" } do
		model:SetAttribute(stat, 0)
	end
	model.Parent = folder

	local look = root.CFrame.LookVector
	local duck: Duck = {
		Model = model,
		Root = root,
		Rig = { Root = root, Force = force, Align = align, Ray = rayParams },
		State = DuckPhysics.newState(Vector3.new(look.X, 0, look.Z).Unit),
		Input = DuckPhysics.emptyInput(),
		Player = player,
		IsBot = player == nil,
		Team = team,
		Name = name,
		Slot = slot,
		Boost = 33,
		Boosting = false,
		LastBoost = 0,
		Frozen = true,
		SpeedStrikes = 0,
		Rescuing = false,
		BoostToggles = 0,
		LastPos = nil,
		CheckTime = 0,
		ObservedVel = nil,
		ExemptFast = 0,
		OverTime = 0,
		PrevSpeed = 0,
		HitUntil = 0,
		GraceUntil = 0,
		AirSince = nil,
		ViolationTime = 0,
		BoostStrikes = {},
		HighTime = 0,
		SpinUntil = 0,
		Touches = 0,
		Distance = 0,
		ActivePos = nil,
	}
	align.CFrame = CFrame.lookAt(Vector3.zero, duck.State.Facing)
	table.insert(Ducks.List, duck)
	return duck
end

-- Rebuild a duck's looks (new hat or colour) without touching its physics.
function Ducks.restyle(duck: Duck, look: Look)
	if not duck.Model.Parent then
		return
	end
	DuckModel.clear(duck.Model, duck.Root)
	DuckModel.build(duck.Model, duck.Root, look.Color, look.Hat, look.Finish)
	setLookAttributes(duck.Model, look)
end

function Ducks.remove(duck: Duck)
	local i = table.find(Ducks.List, duck)
	if i then
		table.remove(Ducks.List, i)
	end
	for _, cb in Ducks.OnRemoved do
		local ok, err = pcall(cb, duck)
		if not ok then
			warn("[Ducks] OnRemoved hook failed:", err)
		end
	end
	duck.Model:Destroy()
end

-- Exempt a duck from the speed and boost-meter checks for `seconds` (as if it had just been knocked):
-- an accepted client ball touch, a bonk (Ball, Bonk).
function Ducks.exempt(duck: Duck, seconds: number)
	duck.HitUntil = math.max(duck.HitUntil, os.clock() + seconds)
end

-- Clears a duck's activity counters (Match calls it at the start of every match).
function Ducks.resetActivity(duck: Duck)
	duck.Touches = 0
	duck.Distance = 0
	duck.ActivePos = nil
end

function Ducks.forPlayer(player: Player): Duck?
	for _, duck in Ducks.List do
		if duck.Player == player then
			return duck
		end
	end
	return nil
end

-- Kickoff: anchor every duck on its spot. Unfreeze gives control back.
function Ducks.placeAll()
	for _, duck in Ducks.List do
		local cf = Ducks.kickoffFrame(duck.Team, duck.Slot)
		duck.Root.Anchored = true
		duck.Model:PivotTo(cf)
		duck.Root.AssemblyLinearVelocity = Vector3.zero
		duck.Root.AssemblyAngularVelocity = Vector3.zero
		local look = cf.LookVector
		duck.State = DuckPhysics.newState(Vector3.new(look.X, 0, look.Z).Unit)
		duck.Rig.Align.CFrame = CFrame.lookAt(Vector3.zero, duck.State.Facing)
		duck.Rig.Force.Force = Vector3.zero
		duck.Frozen = true
		duck.SpinUntil = 0
		duck.Model:SetAttribute("Frozen", true)
		duck.Boost = Config.Duck.KickoffBoost
		duck.Boosting = false
		duck.Model:SetAttribute("Boost", Config.Duck.KickoffBoost) -- Boost is shown in steps (BoostAttributeStep)
		duck.Model:SetAttribute("Boosting", false)
	end
end

function Ducks.unfreeze(duck: Duck)
	duck.Frozen = false
	duck.Model:SetAttribute("Frozen", false)
	duck.Root.Anchored = false
	setOwner(duck)
end

function Ducks.unfreezeAll()
	for _, duck in Ducks.List do
		Ducks.unfreeze(duck)
	end
end

function Ducks.freezeAll()
	for _, duck in Ducks.List do
		duck.Frozen = true
		duck.Boosting = false
		duck.Model:SetAttribute("Frozen", true)
	end
end

-- The server takes a player's duck for a moment (so a move or velocity change sticks), then hands
-- it back. `cf` moves it; `vel` sets its velocity.
local function takeOver(duck: Duck, cf: CFrame?, vel: Vector3, hold: number)
	if duck.Rescuing then
		return
	end
	duck.Rescuing = true
	pcall(function()
		duck.Root:SetNetworkOwner(nil)
	end)
	if cf then
		duck.Model:PivotTo(cf)
	end
	duck.Root.AssemblyLinearVelocity = vel
	duck.OverTime = 0
	duck.ViolationTime = 0
	duck.HighTime = 0
	duck.SpeedStrikes = 0
	duck.PrevSpeed = vel.Magnitude
	task.delay(hold, function()
		duck.Rescuing = false
		if duck.Model.Parent then
			setOwner(duck)
		end
	end)
end

-- Pull a duck back to its spot.
local function rescue(duck: Duck)
	takeOver(duck, Ducks.kickoffFrame(duck.Team, duck.Slot), Vector3.zero, 0.4)
end

-- Clamp a duck's velocity (a flung victim, or a strike on the boost meter). It keeps playing.
local function calm(duck: Duck, maxSpeed: number)
	local vel = duck.Root.AssemblyLinearVelocity
	if vel.Magnitude > maxSpeed then
		vel = vel.Unit * maxSpeed
	end
	if duck.Player then
		takeOver(duck, nil, vel, AC.CalmTime)
	else
		duck.Root.AssemblyLinearVelocity = vel -- bots are the server's already
	end
end

-- Is this duck touching the ball or another duck right now?
local function inContact(duck: Duck, pos: Vector3): boolean
	local ball = Ducks.BallRoot
	if ball and ball.Parent then
		local reach = Config.Ball.Radius + D.Radius + AC.ContactSlack
		if (ball.Position - pos).Magnitude < reach then
			return true
		end
	end
	local reach = D.Radius * 2 + AC.ContactSlack
	for _, other in Ducks.List do
		if other ~= duck and not other.Frozen and (other.Root.Position - pos).Magnitude < reach then
			return true
		end
	end
	return false
end

local function boostStrike(duck: Duck, now: number)
	local strikes = duck.BoostStrikes
	for i = #strikes, 1, -1 do
		if now - strikes[i] > AC.StrikeMemory then
			table.remove(strikes, i)
		end
	end
	table.insert(strikes, now)
	if #strikes >= AC.StrikesToRescue then
		table.clear(strikes)
		rescue(duck)
	else
		calm(duck, D.SwimSpeed)
	end
end

-- Sanity checks on a player-owned duck (its movement comes from its owner's client). Returns after
-- any rescue or calm.
local function checkPlayerDuck(duck: Duck, pos: Vector3, dt: number, now: number, using: boolean)
	local vel = duck.Root.AssemblyLinearVelocity
	local speed = vel.Magnitude
	local prev = duck.PrevSpeed
	duck.PrevSpeed = speed

	local touching = inContact(duck, pos)
	if touching then
		duck.HitUntil = now + AC.HitGrace
	end
	local hit = now < duck.HitUntil

	-- position jumps (measured over half-second windows, since client updates arrive in bunches)
	local last = duck.LastPos
	if not last then
		duck.LastPos = pos
		duck.CheckTime = now
		duck.ObservedVel = nil
	elseif now - duck.CheckTime >= 0.5 then
		-- (the velocity the client reports is its own word; where the duck actually went is not)
		duck.ObservedVel = (pos - last) / (now - duck.CheckTime)
		local jumped = (pos - last).Magnitude > D.MaxSpeed * AC.JumpFactor * (now - duck.CheckTime) + AC.JumpSlack
		duck.LastPos = pos
		duck.CheckTime = now
		if jumped then
			rescue(duck)
			return
		end
	end

	-- one-frame spike far over anything legit
	if speed > SPIKE_SPEED then
		-- (hit: touching now, or inside a granted knock window: a real ball hit or a bonk)
		if hit and prev <= SPEED_LIMIT then
			calm(duck, VICTIM_CLAMP) -- knocked by something: the victim keeps its place
		else
			rescue(duck)
		end
		return
	end

	-- sustained speed over the real top speed. The owner's client clamps to MaxSpeed every step, so
	-- even a knock from the ball or a duck shows over it for a frame at most.
	if speed > SPEED_LIMIT then
		duck.OverTime += dt
		if duck.OverTime > AC.OverLimitTime then
			rescue(duck)
			return
		end
	else
		duck.OverTime = math.max(0, duck.OverTime - dt)
	end
	duck.SpeedStrikes = if duck.OverTime > 0 then 1 else 0 -- Feel: no aerial credit while over

	-- where is it? standing on something, in the air, on the wall or a strip
	local grounded = workspace:Raycast(pos, Vector3.new(0, -D.GroundProbe, 0), rayParams) ~= nil
	local outOfPool = Geo.signedDistance(pos) >= 0
	-- riding the curved wall or the glass (wave 2 wall riding): the down ray misses on a steep
	-- wall, so count being against it as standing on something
	if outOfPool and not grounded and Geo.wallGap(pos) <= WALL_REACH then
		grounded = true
	end
	local airborne = not grounded and not outOfPool and pos.Y - D.Radius > Geo.WaterY + 0.3
	if outOfPool then
		duck.GraceUntil = math.max(duck.GraceUntil, now + AC.WallGrace)
	end
	if Geo.boostStripAt(pos, D.Radius + 2) then
		duck.GraceUntil = math.max(duck.GraceUntil, now + AC.StripGrace)
	end
	if airborne then
		if not duck.AirSince or using then
			duck.AirSince = now
		end
	elseif duck.AirSince then
		duck.AirSince = nil
		duck.GraceUntil = math.max(duck.GraceUntil, now + AC.LandGrace)
	end
	local airExempt = duck.AirSince ~= nil and now - (duck.AirSince :: number) < AC.AirMax

	-- boost meter: fast without the meter in use
	-- (the faster of the reported speed and the speed measured from where the duck went)
	local obs = duck.ObservedVel
	local h = Vector3.new(vel.X, 0, vel.Z).Magnitude
	if obs then
		h = math.max(h, Vector3.new(obs.X, 0, obs.Z).Magnitude)
	end
	local meterUsed = using or now - duck.LastBoost < AC.BoostTail
	-- exemptions are a budget: hopping, hugging the wall or nudging the ball can't keep the meter
	-- check off for good (ExemptBudget seconds of fast travel on exemptions alone, decaying)
	local free = hit or airExempt or now < duck.GraceUntil
	-- (air time isn't charged: a dive burst or a leap is fast for its whole flight by design, and
	-- AirMax already bounds each one; the budget is for the wall, strip, landing and contact graces)
	if free and not airExempt and not meterUsed and h > BOOST_SPEED then
		duck.ExemptFast = math.min(AC.ExemptBudget + 1, duck.ExemptFast + dt)
	else
		duck.ExemptFast = math.max(0, duck.ExemptFast - dt * AC.ExemptDecay)
	end
	local exempt = meterUsed or (free and (AC.ExemptBudget <= 0 or duck.ExemptFast < AC.ExemptBudget))
	if h > BOOST_SPEED and not exempt then
		duck.ViolationTime += dt
		if duck.ViolationTime > AC.BoostViolationTime then
			duck.ViolationTime = 0
			boostStrike(duck, now)
			return
		end
	else
		duck.ViolationTime = math.max(0, duck.ViolationTime - dt)
	end

	-- height: hovering high up with no boost and nothing under it
	local high = pos.Y - Geo.WaterY > AC.HeightLimit
	-- (not falling by either the reported or the measured vertical speed)
	local vy = if obs then math.max(vel.Y, obs.Y) else vel.Y
	if high and not grounded and not hit and vy > -2 and now - duck.LastBoost > AC.HeightBoostGrace then
		duck.HighTime += dt
		if duck.HighTime > AC.HeightTime then
			rescue(duck)
			return
		end
	else
		duck.HighTime = 0
	end
end

local function showBoost(duck: Duck)
	local step = D.BoostAttributeStep
	local b = duck.Boost
	local shown = if b <= 0 then 0 elseif b >= D.BoostMax then D.BoostMax else math.min(D.BoostMax, math.ceil(b / step) * step)
	if duck.Model:GetAttribute("Boost") ~= shown then
		duck.Model:SetAttribute("Boost", shown)
	end
end

local function onHeartbeat(dt: number)
	local now = os.clock()
	local margin = Config.Match.OutOfBoundsMargin
	for _, duck in Ducks.List do
		-- boost meter
		local using = duck.Boosting and not duck.Frozen and duck.Boost > 0 and now >= duck.SpinUntil
		if using then
			duck.Boost = math.max(0, duck.Boost - D.BoostDrain * dt)
			duck.LastBoost = now
		elseif now - duck.LastBoost > D.BoostRegenDelay then
			duck.Boost = math.min(D.BoostMax, duck.Boost + D.BoostRegen * dt)
		end
		showBoost(duck)
		if duck.Model:GetAttribute("Boosting") ~= using then
			duck.Model:SetAttribute("Boosting", using)
		end
		-- also on the player (wave 2 contract: Bonk claims, HUD)
		local owner = duck.Player
		if owner and owner:GetAttribute("Boosting") ~= using then
			owner:SetAttribute("Boosting", using)
		end

		if not duck.Frozen and not duck.Root.Anchored and not duck.Rescuing then
			local pos = duck.Root.Position
			-- activity (AFK guard): distance swum while unfrozen, ignoring rescues and big jumps
			local ap = duck.ActivePos
			if ap then
				local step = Vector3.new(pos.X - ap.X, 0, pos.Z - ap.Z).Magnitude
				if step < D.MaxSpeed * math.max(dt, 1 / 60) * 2 then
					duck.Distance += step
				end
			end
			duck.ActivePos = pos
			-- sunk into the curved wall or slipped behind it, or wedged behind a goal's throat
			local trapped = (Geo.isBuried(pos, D.Radius + 1) and not Geo.insideFunnel(pos, 1)) or Geo.behindThroat(pos)
			if Geo.isOutOfBounds(pos, margin) or trapped then
				rescue(duck)
			elseif duck.Player then
				checkPlayerDuck(duck, pos, dt, now, using)
			elseif duck.Root.AssemblyLinearVelocity.Magnitude > SPIKE_SPEED then
				-- a bot flung by someone: clamp it
				calm(duck, VICTIM_CLAMP)
			end
		else
			duck.LastPos = nil
			duck.ObservedVel = nil
			duck.ActivePos = nil
			duck.AirSince = nil
			duck.OverTime = 0
			duck.ViolationTime = 0
			duck.HighTime = 0
		end
	end
end

function Ducks.start()
	local setBoost = Net.get(Net.ToServer.SetBoost)
	setBoost.OnServerEvent:Connect(function(player: Player, on: unknown)
		if type(on) ~= "boolean" then
			return
		end
		local duck = Ducks.forPlayer(player)
		if not duck then
			return
		end
		-- rate limit: at most 20 toggles per second (turning boost off is always accepted)
		duck.BoostToggles += 1
		if on and duck.BoostToggles > 20 then
			return
		end
		duck.Boosting = on
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, duck in Ducks.List do
				duck.BoostToggles = 0
			end
		end
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
	Players.PlayerRemoving:Connect(function(player)
		local duck = Ducks.forPlayer(player)
		if duck then
			duck.Player = nil
			duck.Boosting = false
		end
	end)
	-- a duck going away leaves its player's Boosting attribute off
	table.insert(Ducks.OnRemoved, function(duck: Duck)
		local p = duck.Player
		if p and p.Parent then
			p:SetAttribute("Boosting", false)
		end
	end)
end

return Ducks
