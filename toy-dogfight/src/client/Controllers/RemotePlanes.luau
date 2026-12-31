--!strict
-- Puts everything that moves by itself on the screen: all twelve planes, the train and the pickups.
-- Others are drawn from snapshots a moment in the past (Config.Flight.Net.interpolation), so they move smoothly.
--   RemotePlanes.pose(slot): (CFrame?, speed)     as drawn, your own included; nil while down
--   RemotePlanes.model(slot): Model?
--   RemotePlanes.rider(slot): number?     whose mini avatar sits in it (a UserId); nil = the peg pilot
--   RemotePlanes.velocity(slot): Vector3, .boosting(slot), .rolling(slot), .braking(slot): boolean
--     braking: your own air brake; others only if their snapshot pose says `braking`
--   RemotePlanes.sees(slot): boolean              no wall between the camera and that plane (a few checks a second)
--   RemotePlanes.delay(): number                  seconds from the server showing you something to your answer arriving
--   RemotePlanes.time(): number                   server time of the picture on screen: what a shot is aimed at
--   RemotePlanes.stats(): counts, for tests
-- Not here: names and arrows (Hud), trails, bursts, wrecks, lamps and levers (Effects).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Flight)
local Fx = require(Shared.Config.Effects)
local Kits = require(Shared.Config.Kits)
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local MeshKit = require(Shared.MeshKit)
local Net = require(Shared.Net)
local PickupModel = require(Shared.PickupModel)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local Snapshot = require(Shared.Snapshot)
local TrainModel = require(Shared.TrainModel)
local TrainPath = require(Shared.TrainPath)
local Types = require(Shared.Types)
local Avatars = require(script.Parent.Parent.Avatars)

local N = Config.Net
local KEPT = 8 -- snapshots per plane
local TRUST = 0.5 -- seconds an event beats the slot's `Alive`
local SPIN_BRAKE = 0.8 -- radians/s with the air brake out: nearly stopped
local SPIN_SLOW, SPIN_FAST = 5, 40 -- radians/s of the propeller, from the slowest a plane flies to full boost
local BLUR_ON, BLUR_OFF = 0.4, 0.34 -- share of that range: above it a soft disc, below it you can count the blades
local SPIN_RANGE: { [string]: number } = { Low = 70, Medium = 150, High = 260 }
local PICKUP_RANGE: { [string]: number } = { Low = 110, Medium = 190, High = 320 } -- further away they hang still
local KEY = 2.5 -- radians a second, the wind-up key of POWER 5
local TELEPORT = 260 -- studs/s no plane can do: it was put there

type Hub = { joint: Motor6D, at: CFrame, axis: Vector3, key: boolean } -- key: the wind-up key of POWER 5, which turns lazily
type Plane = {
	n: number,
	folder: Instance?,
	model: Model?,
	hubs: { Hub },
	key: string, -- what the model shows
	want: string, -- what it should show
	big: { BasePart }, -- hull, wings and tail: only these throw a shadow, and only near you
	casts: boolean,
	whole: string, -- were the uploaded meshes of its kind there?
	planeId: string,
	look: Types.Look,
	down: boolean,
	toldAt: number, -- when an event last said up or down
	launch: CFrame?, -- where it appeared, until the first snapshot
	times: { number },
	poses: { Snapshot.Pose },
	cf: CFrame?,
	speed: number,
	velocity: Vector3,
	boosting: boolean,
	rolling: boolean,
	braking: boolean,
	firing: boolean,
	jet: boolean, -- fire instead of a propeller (PlaneModel.animate)
	power: number, -- of that fire
	bay: number, -- until then Night Manta's doors stay open
	doors: number, -- 0 shut, 1 open
	guessed: boolean, -- drawn past the newest snapshot
	ease: Vector3, -- what is left of the jump back from a guess
	angle: number,
	spin: number, -- of the propeller now, radians/s
	blur: boolean, -- propeller drawn as a disc
	parked: boolean,
	seen: boolean,
	rider: number?, -- whose avatar the model carries
	wantRider: number?,
}
type Spot = { info: Types.PickupSpot, folder: Instance?, kind: string, shown: string, model: Model?, phase: number, still: boolean }

local RemotePlanes = {}

local ctx: { [string]: any } = {}
local match: Instance
local home: Folder
local planes: { Plane } = {}
local spots: { Spot } = {}
local idle: { [string]: { Model } } = {} -- pickup models by kind, the gold ones apart
local pickupModels = 0
local detail = true
local clock = 0
local newest = -math.huge
local lag: number? = nil -- usual age of a snapshot when it arrives
local shownTime = 0
local turn = 0
local polled = math.huge
local eye = Vector3.zero

for n = 1, MatchConfig.Seats do
	planes[n] = {
		n = n,
		folder = nil,
		model = nil,
		hubs = {},
		key = "",
		want = "",
		big = {},
		casts = false,
		whole = "",
		planeId = "",
		look = { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 0 },
		down = true,
		toldAt = -10,
		launch = nil,
		times = {},
		poses = {},
		cf = nil,
		speed = 0,
		velocity = Vector3.zero,
		boosting = false,
		rolling = false,
		braking = false,
		firing = false,
		jet = false,
		power = 0.5,
		bay = 0,
		doors = 0,
		guessed = false,
		ease = Vector3.zero,
		angle = n,
		spin = SPIN_SLOW,
		blur = true,
		parked = true,
		seen = true,
		rider = nil,
		wantRider = nil,
	}
end

local function parking(n: number): CFrame
	return CFrame.new(n * 40, 4000, 0)
end

local function quality(): string
	local q: any = ctx.Quality
	return if q then q.level() else "Medium"
end

-- Asking ------------------------------------------------------------------------------------------------------

function RemotePlanes.pose(slot: number): (CFrame?, number)
	local p = planes[slot]
	if not p then
		return nil, 0
	end
	return p.cf, p.speed
end

function RemotePlanes.model(slot: number): Model?
	local p = planes[slot]
	return if p then p.model else nil
end

function RemotePlanes.rider(slot: number): number?
	local p = planes[slot]
	return if p then p.rider else nil
end

function RemotePlanes.velocity(slot: number): Vector3
	local p = planes[slot]
	return if p then p.velocity else Vector3.zero
end

function RemotePlanes.boosting(slot: number): boolean
	return planes[slot] ~= nil and planes[slot].boosting
end

function RemotePlanes.rolling(slot: number): boolean
	return planes[slot] ~= nil and planes[slot].rolling
end

function RemotePlanes.braking(slot: number): boolean
	return planes[slot] ~= nil and planes[slot].braking
end

function RemotePlanes.sees(slot: number): boolean
	return planes[slot] ~= nil and planes[slot].cf ~= nil and planes[slot].seen
end

-- Seconds between something happening on the server and your answer to it getting there
function RemotePlanes.delay(): number
	return 2 * (lag or 0)
end

function RemotePlanes.time(): number
	return if lag then shownTime else workspace:GetServerTimeNow()
end

-- Models, one built per frame at most ----------------------------------------------------------------------------

-- Your own plane is always near: panel lines and vents on it, on strong devices
local function finest(p: Plane): boolean
	return p.n == ctx.Pilot.slot and quality() == "High"
end

local LOOKS = { "Paint", "Decal", "Trail", "Burst", "Propeller" }
local KEYS = { "paint", "decal", "trail", "burst", "propeller" }

local function readLook(p: Plane)
	local f = p.folder
	if not f then
		return
	end
	local id = f:GetAttribute("PlaneId")
	p.planeId = if type(id) == "string" and Config.Planes[id] then id else Config.DefaultPlane
	local look: any = p.look
	for i, name in LOOKS do
		local value = f:GetAttribute(name)
		look[KEYS[i]] = if type(value) == "string" then value else (Kits.Defaults :: any)[name]
	end
	look.team = (p.n + 1) % 2 + 1
	if match:GetAttribute("Mode") == "Op" then -- a mission: the squad's own paint, and the General's
		look.team = if look.team == 1 then Paints.Squad else Paints.Crumbs
	end
	local rank = f:GetAttribute("Mastery")
	look.mastery = if type(rank) == "number" then math.clamp(rank, 0, 5) else 0
	if f:GetAttribute("Explorer") == true then
		look.decal = "explorer"
	end
	local power = f:GetAttribute("Power")
	look.toys = if type(power) == "number" and power > 1 then math.min(power, 5) else 0 -- nothing at POWER 1
	-- uploaded meshes that arrived late: taken over between two flights, never in the air
	if p.cf == nil or p.key == "" or p.whole == "" then
		p.whole = tostring(MeshKit.whole(p.planeId))
	end
	-- trail and burst are not part of the model
	p.want =
		`{p.planeId}|{p.whole}|{look.paint}|{look.decal}|{look.propeller}|{look.mastery}|{look.toys}|{look.team}|{detail}|{finest(p)}|{p.wantRider or 0}`
end

-- Who gets their avatar in the cockpit: you, then the lowest seats, as many as this device should draw
local function chooseRiders()
	local left: number = (Fx.Avatar.planes :: any)[quality()]
	local me = Players.LocalPlayer.UserId
	for pass = 1, 2 do
		for _, p in planes do
			local f = p.folder
			local id = if f then f:GetAttribute("UserId") else nil
			if pass == 1 then
				p.wantRider = nil
			end
			if type(id) == "number" and (id == me) == (pass == 1) and left > 0 and Avatars.ready(id) then
				p.wantRider = id
				left -= 1
			end
		end
	end
end

local CAST = { fuselage = true, wingL = true, wingR = true, tail = true }

-- Nothing of a plane throws a shadow but the big parts of these pieces, when shade() says so
local function bigParts(p: Plane, model: Model)
	table.clear(p.big)
	local most: { [string]: number } = {}
	for pass = 1, 2 do
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				local piece = d:GetAttribute("Piece") or string.match(d.Name, "^(%a+)_")
				if pass == 2 then
					local big = CAST[piece :: any] and d.CastShadow and d.Size.Magnitude >= most[piece :: any] * 0.6
					d.CastShadow = false
					if big then
						table.insert(p.big, d)
					end
				elseif CAST[piece :: any] and d.CastShadow then
					most[piece :: any] = math.max(most[piece :: any] or 0, d.Size.Magnitude)
				end
			end
		end
	end
	p.casts = false
end

local function shade(p: Plane, cf: CFrame)
	local reach = Fx.Quality.planeShadow
	local on = p.n == ctx.Pilot.slot or (cf.Position - eye).Magnitude < (if p.casts then reach * 1.1 else reach)
	if on ~= p.casts then
		p.casts = on
		for _, part in p.big do
			part.CastShadow = on
		end
	end
end

local function buildPlane(p: Plane)
	local old = p.model
	local model = Avatars.build(p.planeId, p.look, p.wantRider, { detail = detail, fine = finest(p) })
	PlaneModel.spin(model, 0, true) -- motion blur discs on
	p.blur = true
	bigParts(p, model)
	p.jet = model:GetAttribute("Jet") == true
	model.Name = "Plane" .. p.n
	local root = model.PrimaryPart :: BasePart
	table.clear(p.hubs)
	for _, d in root:GetChildren() do
		local axis = d:GetAttribute("Spin")
		if d:IsA("Motor6D") and axis then
			table.insert(
				p.hubs,
				{
					joint = d,
					at = CFrame.new(d.C0.Position),
					axis = if typeof(axis) == "Vector3" then axis else Vector3.zAxis,
					key = d.Name == "ToyKey",
				}
			)
		end
	end
	PlaneModel.place(model, p.cf or parking(p.n))
	p.model, p.key, p.parked, p.rider = model, p.want, p.cf == nil, p.wantRider
	model.Parent = home
	if old then
		old:Destroy()
	end
end

local train: TrainModel.Train? = nil
local trainShown = false
local trainPrize: boolean? = nil
local trainFolder: Instance? = nil
local trainMeshes = 0 -- how many of its uploaded pieces it was built with
local trainStale = false

local function parkTrain()
	local t = train
	if t then
		for i, name in TrainModel.Order do
			PickupModel.place((t :: any)[name], parking(20 + i))
		end
	end
end

local function meshesOfTrain(): number
	local n = if MeshKit.meshesFor("pickups").firework then 1 else 0 -- the prize on the wagon
	for _ in MeshKit.meshesFor("train") do
		n += 1
	end
	return n
end

local function buildTrain()
	local old = train
	if old then
		for _, name in TrainModel.Order do
			(old :: any)[name]:Destroy()
		end
	end
	trainMeshes, trainStale = meshesOfTrain(), false
	local t = TrainModel.build({ detail = detail })
	train, trainPrize = t, nil
	parkTrain()
	for _, name in TrainModel.Order do
		(t :: any)[name].Parent = home
	end
end

local function poolOf(kind: string, bonus: boolean): string
	return if bonus then kind .. "+" else kind
end

local function takePickup(kind: string, bonus: boolean): Model
	local list = idle[poolOf(kind, bonus)]
	if list and #list > 0 then
		return table.remove(list) :: Model
	end
	pickupModels += 1
	return PickupModel.build(kind, { detail = detail, bonus = bonus })
end

local function putBack(model: Model, kind: string, bonus: boolean)
	local pool = poolOf(kind, bonus)
	idle[pool] = idle[pool] or {}
	table.insert(idle[pool], model)
	PickupModel.place(model, parking(30))
end

local function buildOne()
	local mine = ctx.Pilot.slot
	if mine and planes[mine] and planes[mine].want ~= planes[mine].key then
		buildPlane(planes[mine])
		return
	end
	for _, p in planes do
		if p.want ~= p.key then
			buildPlane(p)
			return
		end
	end
	for _, spot in spots do
		if spot.kind ~= spot.shown then
			local old, bonus = spot.model, spot.info.bonus == true
			if old then
				putBack(old, spot.shown, bonus)
			end
			spot.model = nil
			if spot.kind ~= "" then
				local model = takePickup(spot.kind, bonus)
				PickupModel.place(model, CFrame.new(spot.info.position))
				if model.Parent ~= home then
					model.Parent = home
				end
				spot.model = model
			end
			spot.shown, spot.still = spot.kind, false
			return
		end
	end
	-- meshes that arrived late: taken over while it is parked out of sight, never on the rails
	if #Layout.Track > 0 and (not train or (trainStale and not trainShown)) then
		buildTrain()
	end
end

-- News ------------------------------------------------------------------------------------------------------------

local function forget(p: Plane)
	table.clear(p.times)
	table.clear(p.poses)
	p.guessed, p.ease = false, Vector3.zero
end

local function snapshot(data: any)
	local time, list = Snapshot.unpackAll(data)
	if not time or time <= newest then
		return -- broken, or overtaken on the way
	end
	newest = time
	local age = workspace:GetServerTimeNow() - time
	local was = lag
	if not was or math.abs(age - was) > 0.5 then
		lag = age
	else
		lag = was + (age - was) * (if age < was then 0.2 else 0.05)
	end
	for _, pose in list do
		local p = planes[pose.slot]
		if p then
			local n = #p.times
			if n > 0 then
				local gap = math.max(time - p.times[n], 0.05)
				if (pose.position - p.poses[n].position).Magnitude > TELEPORT * gap then
					forget(p)
				elseif n >= KEPT then
					table.remove(p.times, 1)
					table.remove(p.poses, 1)
				end
			end
			table.insert(p.times, time)
			table.insert(p.poses, pose)
		end
	end
end

local ON: { [string]: (any) -> () } = {}

function ON.Spawn(data)
	local p = planes[data.slot]
	if p then
		p.down, p.toldAt = false, clock
		forget(p)
		p.launch = if typeof(data.cf) == "CFrame" then data.cf else nil
	end
end

function ON.Down(data) -- the pose stays readable until the next frame, for the burst
	local p = planes[data.slot]
	if p then
		p.down, p.toldAt = true, clock
	end
end

function ON.Shot(data) -- a pudding falls out of the bay
	local p = planes[data.slot]
	if p and data.weapon == Combat.BombBay.weapon then
		p.bay = clock + 0.9
	end
end

-- Attributes, five times a second
local function poll()
	local slots, pickups = match:FindFirstChild("Slots"), match:FindFirstChild("Pickups")
	trainFolder = trainFolder or match:FindFirstChild("Train")
	trainStale = train ~= nil and trainMeshes ~= meshesOfTrain()
	chooseRiders()
	for n, p in planes do
		p.folder = p.folder or (slots and slots:FindFirstChild(tostring(n)))
		local f = p.folder
		if f then
			readLook(p)
			local alive = f:GetAttribute("Alive") == true
			if p.down == alive and clock - p.toldAt > TRUST then
				p.down = not alive
				forget(p)
				p.launch = nil
			end
		end
	end
	for _, spot in spots do
		if spot.folder and not spot.folder.Parent then
			spot.folder = nil
		end
		spot.folder = spot.folder or (pickups and pickups:FindFirstChild(spot.info.id))
		local f = spot.folder
		if f then
			local kind = f:GetAttribute("Kind")
			spot.kind = if f:GetAttribute("Available") == true and type(kind) == "string" then kind else ""
		end
	end
end

-- Drawing ----------------------------------------------------------------------------------------------------------

local function hide(p: Plane)
	p.cf, p.speed, p.velocity = nil, 0, Vector3.zero
	p.boosting, p.rolling, p.braking = false, false, false
	if not p.parked then
		p.parked = true
		if p.model then
			PlaneModel.place(p.model, parking(p.n))
		end
		if ctx.Audio then
			ctx.Audio.stopEngine(p.n)
		end
	end
end

-- Where the snapshots around `time` put it; sets speed and the rest
local function sample(p: Plane, time: number, dt: number): CFrame?
	local count = #p.times
	if count == 0 then
		return p.launch
	end
	if count == 1 or time <= p.times[1] then
		local only = p.poses[1]
		p.speed, p.velocity = only.speed, Vector3.zero
		return Snapshot.cframe(only)
	end
	local i = count - 1
	while i > 1 and p.times[i] > time do
		i -= 1
	end
	local a, b = p.poses[i], p.poses[i + 1]
	local gap = p.times[i + 1] - p.times[i]
	local t = (math.min(time, p.times[count] + N.extrapolateMax) - p.times[i]) / gap
	local cf = Snapshot.lerp(a, b, t)
	local share = math.clamp(t, 0, 1)
	p.speed = a.speed + (b.speed - a.speed) * share
	p.velocity = (b.position - a.position) / gap
	local near = if share > 0.5 then b else a
	p.boosting, p.rolling = near.boosting, near.rolling
	p.braking = (near :: any).braking == true
	p.firing = (near :: any).firing == true

	-- back from a guess: slide over instead of jumping
	local before = p.cf
	if p.guessed and before then
		local off = before.Position + p.velocity * dt - cf.Position
		p.ease = if off.Magnitude < 30 then off else Vector3.zero
	end
	p.ease *= math.exp(-10 * dt)
	p.guessed = time > p.times[count]
	return if p.ease.Magnitude > 0.01 then cf + p.ease else cf
end

-- A jet has no propeller: cruising is half the fire, boosting all of it. Grizzly's gun and Night Manta's doors move too.
local function drawJet(p: Plane, model: Model, stats: Types.PlaneStats, dt: number)
	local want = if p.braking
		then 0.05
		elseif p.speed <= stats.speed then 0.5 * p.speed / stats.speed
		else 0.5 + 0.5 * math.min(1, (p.speed - stats.speed) / (stats.boostSpeed - stats.speed))
	p.power += (want - p.power) * (1 - math.exp(-9 * dt))
	p.doors = math.clamp(p.doors + (if clock < p.bay then dt else -dt) * 6, 0, 1)
	PlaneModel.animate(model, clock, p.power, p.firing, p.doors)
end

local function drawPropeller(p: Plane, model: Model, stats: Types.PlaneStats, dt: number)
	local slow = stats.speed * Config.Handling.slow
	local share = math.clamp((p.speed - slow) / (stats.boostSpeed - slow), 0, 1)
	p.spin += ((if p.braking then SPIN_BRAKE else SPIN_SLOW + (SPIN_FAST - SPIN_SLOW) * share) - p.spin) * (1 - math.exp(-12 * dt))
	p.angle = (p.angle + p.spin * dt) % (2 * math.pi)
	local blur = not p.braking and share > (if p.blur then BLUR_OFF else BLUR_ON)
	if blur ~= p.blur then
		p.blur = blur
		PlaneModel.blur(model, blur)
	end
	for _, hub in p.hubs do
		hub.joint.C0 = hub.at * CFrame.fromAxisAngle(hub.axis, if hub.key then os.clock() * KEY % (2 * math.pi) else p.angle)
	end
end

local function drawPlane(p: Plane, dt: number, spinRange: number)
	local pilot = ctx.Pilot
	local cf: CFrame? = nil
	if pilot.slot == p.n then
		local s = pilot.state
		cf = pilot.cframe()
		if s and cf then
			p.speed = s.speed
			p.velocity = cf.LookVector * s.speed
			p.boosting, p.rolling = s.boosting, s.rollTime > 0
			local input: any = ctx.Input
			p.braking = input ~= nil and input.read().brake == true and not s.boosting
			p.firing = input ~= nil and (input.firing() or input.auto())
		end
	elseif not p.down then
		cf = sample(p, shownTime, dt)
	end
	if not cf then
		hide(p)
		return
	end
	p.cf = cf
	p.parked = false
	local model = p.model
	if model then
		PlaneModel.place(model, cf)
		shade(p, cf)
		if (cf.Position - eye).Magnitude < spinRange then
			local stats = Config.Planes[p.planeId] or Config.Planes[Config.DefaultPlane]
			if p.jet then
				drawJet(p, model, stats, dt)
			else
				drawPropeller(p, model, stats, dt)
			end
		end
	end
	local audio = ctx.Audio
	if audio then
		local slow = Config.Handling.minSpeed
		local top = (Config.Planes[p.planeId] or Config.Planes[Config.DefaultPlane]).boostSpeed
		audio.engine(p.n, cf.Position, math.clamp((p.speed - slow) / (top - slow), 0, 1), p.boosting)
	end
end

local function drawTrain()
	local f, t = trainFolder, train
	if not t then
		return
	end
	local started = if f and f:GetAttribute("Active") == true then f:GetAttribute("StartedAt") else nil
	local on = false
	if f and type(started) == "number" then
		local elapsed = workspace:GetServerTimeNow() - started
		local at = TrainPath.sample(elapsed)
		if not at.done then
			on = true
			for _, name in TrainModel.Order do
				PickupModel.place((t :: any)[name], (at :: any)[name])
			end
			if (at.engine.Position - eye).Magnitude < SPIN_RANGE.High then
				TrainModel.roll(t, elapsed * MatchConfig.Train.speed)
			end
			local prize = f:GetAttribute("HasPrize") == true
			if prize ~= trainPrize then
				trainPrize = prize
				TrainModel.setPrize(t, prize)
			end
			if ctx.Audio then
				ctx.Audio.loop("train", "TrainLoop", at.engine.Position)
			end
		end
	end
	if on ~= trainShown then
		trainShown = on
		if not on then
			parkTrain()
		end
		if ctx.Ambience and ctx.Ambience.train then
			ctx.Ambience.train(if on then t.engine else nil)
		end
	end
end

local function drawPickups()
	local range = PICKUP_RANGE[quality()]
	for _, spot in spots do
		local model = spot.model
		if model then
			local far = (spot.info.position - eye).Magnitude > range
			if not far or not spot.still then
				local t = clock + spot.phase
				PickupModel.place(
					model,
					CFrame.new(spot.info.position + Vector3.new(0, math.sin(t * 2.2) * 0.8, 0)) * CFrame.Angles(0, t * 1.4, 0)
				)
				spot.still = far
			end
		end
	end
end

local function step(dt: number)
	dt = math.min(dt, 0.25)
	clock += dt
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	polled += dt
	if polled >= 0.2 then
		polled = 0
		poll()
	end
	-- the picture's own clock: runs evenly and is nudged towards where it should be
	if lag then
		local goal = workspace:GetServerTimeNow() - lag - N.interpolation
		shownTime += dt
		local off = goal - shownTime
		shownTime = if math.abs(off) > 0.3 then goal else shownTime + off * math.min(1, dt * 2)
	end
	buildOne()
	local range = SPIN_RANGE[quality()]
	for _, p in planes do
		drawPlane(p, dt, range)
	end
	-- one line of sight per frame, round and round
	turn = turn % #planes + 1
	local p = planes[turn]
	if p.cf then
		p.seen = not Collide.blocked(eye, p.cf.Position)
	end
	drawTrain()
	drawPickups()
end

function RemotePlanes.stats(): { [string]: number }
	local models, shown, waiting = 0, 0, 0
	for _, p in planes do
		models += if p.model then 1 else 0
		shown += if p.cf then 1 else 0
	end
	for _, list in idle do
		waiting += #list
	end
	return { planes = models, shown = shown, pickups = pickupModels, idlePickups = waiting, lag = lag or 0 }
end

function RemotePlanes.init(context: { [string]: any })
	ctx = context
	match = ReplicatedStorage:WaitForChild("MatchState")
	home = Instance.new("Folder")
	home.Name = "Planes"
	home.Parent = workspace
	Layout.onChange(function()
		for _, spot in spots do
			if spot.model then
				putBack(spot.model, spot.shown, spot.info.bonus == true)
			end
		end
		table.clear(spots)
		for i, info in Layout.Pickups do
			spots[i] = { info = info, folder = nil, kind = "", shown = "", model = nil, phase = i * 1.7, still = false }
		end
	end)
end

function RemotePlanes.start(_: any)
	detail = quality() ~= "Low"
	ctx.Quality.onChange(function(level: string)
		detail = level ~= "Low" -- the next poll asks for new models, built one a frame
	end)
	Net.unreliable("Snapshot").OnClientEvent:Connect(snapshot)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local fn = ON[kind]
		if fn and type(data) == "table" and type(data.slot) == "number" then
			fn(data)
		end
	end)
	RunService:BindToRenderStep("RemotePlanes", Enum.RenderPriority.Camera.Value - 3, step)
end

return RemotePlanes
