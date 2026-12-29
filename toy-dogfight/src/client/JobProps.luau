--!strict
-- The six team jobs as you see them (docs/MISSIONS.md section 6), drawn from MatchState.Job and the server's clock alone, so late
-- joiners see the same: bomber, plans over the bases, jam jar and its pilot, pool with boats, toaster (its flying toast is Effects'), firework.
-- Part of the controller Things, which owns this and calls step once a frame.
--   JobProps.targets: { Target }                the ones to shoot (201 bomber, 202 toaster, 203 jar, 211-217 boats); where they are: TargetRules.at
--   JobProps.live(n): boolean, .side(n): number   there to be shot now; whose it is (0 nobody's)
--   JobProps.velocity(n), .pose(n), .model(n)
--   JobProps.gone(n)                            it has been popped: stays away until the next job
--   JobProps.carrying(slot)                     flies the plan, the pilot or the firework
--   JobProps.goals(team, slot): { Vector3 }     where this pilot could fly now to help: fetch it, or bring it home
-- Tells Effects at the end, if it wants to know: jobEnd(kind, winner, from, to?). `to` = the base it changes, nil = nothing happens to one
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Collide = require(Shared.Collide)
local Layout = require(Shared.Layout)
local Missions = require(Shared.Config.Missions)
local Paints = require(Shared.Paints)
local PickupModel = require(Shared.PickupModel)
local TargetRules = require(Shared.TargetRules)
local TrainPath = require(Shared.TrainPath)
local ToyModel = require(Shared.ToyModel)
local Types = require(Shared.Types)

local R = Missions.JobRules
local FIRST = TargetRules.BOMBER -- then the toaster, then the jar
local BOATS = TargetRules.BOAT -- boat i is number 210 + i; the last one is the duck in the middle
local SCALE: { [string]: number } = { bomber = 1, toaster = 1.35, jar = 3.5, boat = 1, paperboat = 1.4, duck = 1.4, pool = 1, plan = 1, pilot = 1, firework = 2 }
local CARRIED = 0.75 -- of that size, so it does not hide what is ahead
local HANG = 7 -- studs under the plane
local HOP = 0.45
local WATER = 5.2 -- of the pool, over the floor
local OVER = 16 -- studs above a fort's roof: where to bring things
local WHITE = Color3.fromRGB(255, 246, 224)

type Prop = { model: Model, kind: string, scale: number, cf: CFrame, bornAt: number, seen: boolean, glow: Instance?, lamp: PointLight? }

local JobProps = {}
JobProps.targets = {} :: { Types.Target }

local ctx: { [string]: any } = {}
local match: Instance
local home: Folder
local job: Instance?
local byNumber: { [number]: Types.Target } = {}
local props: { [string]: Prop } = {}
local popped: { [number]: boolean } = {}
local running = "" -- which job the props belong to
local kind, state = "", ""
local owner = 0
local elapsed = 0
local clock = 0
local detail = true
local shelf: { [string]: number } = {} -- height of what the toasters stand on
local last: { [string]: Vector3 } = {} -- where the pieces were, for the moment it ends

Layout.onChange(function()
	table.clear(byNumber)
	table.clear(JobProps.targets)
	table.clear(shelf)
	table.clear(last)
	for _, target in TargetRules.list do
		if target.group == "job" then
			byNumber[target.n] = target
			table.insert(JobProps.targets, target)
		end
	end
end)

local function attribute(name: string): any
	return if job then job:GetAttribute(name) else nil
end

local function number(name: string): number
	local value = attribute(name)
	return if type(value) == "number" then value else 0
end

local function kindOf(n: number): string
	return if n > BOATS then "boats" elseif n == FIRST then "bomber" elseif n == FIRST + 1 then "toaster" else "jar"
end

local function spotOf(team: number): Types.BaseSpot
	return TargetRules.spot(math.clamp(team, 1, 2))
end

local function broken(n: number): boolean
	if popped[n] or (n < BOATS and attribute("Share") == 0) then
		return true
	end
	local all = match:FindFirstChild("Targets")
	local target = byNumber[n]
	return all ~= nil and target ~= nil and all:GetAttribute(target.id) == 0
end

function JobProps.live(n: number): boolean
	return state == "on" and kindOf(n) == kind and not broken(n)
end

function JobProps.side(n: number): number
	return if n <= FIRST + 1 then owner else 0
end

function JobProps.gone(n: number)
	popped[n] = true
end

function JobProps.carrying(slot: number): boolean
	return slot > 0 and state == "on" and (number("Carrier1") == slot or number("Carrier2") == slot)
end

-- Where things are ------------------------------------------------------------------------------------------------

local function placeOf(n: number, time: number): CFrame?
	if n == FIRST then
		return TargetRules.bomber(spotOf(owner).room, time)
	elseif n == FIRST + 1 then
		local spot = spotOf(owner)
		local front = spotOf(3 - owner).cf.Position - spot.toaster
		return CFrame.lookAt(spot.toaster, spot.toaster + Vector3.new(front.X, 0, front.Z))
	elseif n == FIRST + 2 then
		return CFrame.new(Layout.Jobs.hook)
	end
	local at = TargetRules.boat(n - BOATS, time)
	local way = TargetRules.boat(n - BOATS, time + 0.1) - at
	way = Vector3.new(way.X, 0, way.Z)
	return if way.Magnitude > 1e-3 then CFrame.lookAt(at, at + way) else CFrame.new(at)
end

function JobProps.pose(n: number): CFrame?
	return placeOf(n, elapsed)
end

function JobProps.velocity(n: number): Vector3
	local a, b = placeOf(n, elapsed), placeOf(n, elapsed + 0.1)
	return if a and b then (b.Position - a.Position) * 10 else Vector3.zero
end

-- Props -----------------------------------------------------------------------------------------------------------------

local function build(name: string, team: number, scale: number): Model
	if name == "firework" then
		return PickupModel.build("firework", { scale = scale, detail = detail })
	end
	return ToyModel.build(name, { team = team, scale = scale, detail = detail })
end

local function shine(p: Prop, team: number)
	local color = if team == 0 then WHITE else Paints.Team[team]
	local lamp = p.lamp
	if not lamp then
		local new = Instance.new("PointLight")
		new.Range, new.Brightness, new.Shadows = 22, 1.6, false
		new.Parent = p.model.PrimaryPart
		p.lamp = new
		lamp = new
		if detail then
			local glow = Instance.new("Highlight")
			glow.FillTransparency, glow.OutlineTransparency = 0.75, 0
			glow.DepthMode = Enum.HighlightDepthMode.Occluded
			glow.Parent = p.model
			p.glow = glow
		end
	end
	(lamp :: PointLight).Color = color
	local glow: any = p.glow
	if glow then
		glow.FillColor, glow.OutlineColor = color, color
	end
end

local function drop(key: string)
	local p = props[key]
	if p then
		props[key] = nil
		p.model:Destroy()
	end
end

-- `cf` is its middle. It hops in the first time
local function show(key: string, name: string, team: number, cf: CFrame, scale: number, hops: boolean): Prop
	local old = props[key]
	local bornAt = if old then -math.huge else clock -- picked up or let go: no second hop
	if old and (old.kind ~= name or old.scale ~= scale) then
		drop(key)
		old = nil
	end
	local p: Prop
	if old then
		p = old
	else
		local model = build(name, team, scale)
		model.Name = "Job_" .. key
		model.Parent = home
		local new: Prop = { model = model, kind = name, scale = scale, cf = cf, bornAt = bornAt, seen = true, glow = nil, lamp = nil }
		props[key] = new
		p = new
	end
	p.seen, p.cf = true, cf
	last[key] = cf.Position
	local hop = if hops then math.max(0, 1 - (clock - p.bornAt) / HOP) else 0
	local info = ToyModel.Kinds[name]
	local at = cf + Vector3.new(0, 12 * hop * hop, 0)
	ToyModel.place(p.model, if info then at * CFrame.new(-info.center * scale) else at)
	return p
end

local function standOn(at: Vector3, name: string, scale: number): Vector3 -- with its feet on whatever is below
	local key = `{at.X}|{at.Z}`
	local floor = shelf[key]
	if not floor then
		local hit = Collide.cast(at, Vector3.new(0, -20, 0), 0)
		local new = if hit then hit.Y else at.Y - ToyModel.Kinds[name].size.Y * scale / 2
		shelf[key] = new
		floor = new
	end
	return Vector3.new(at.X, floor + ToyModel.Kinds[name].size.Y * scale / 2, at.Z)
end

local function float(at: Vector3): CFrame
	return CFrame.new(at + Vector3.new(0, math.sin(clock * 2) * 1.2, 0)) * CFrame.Angles(0, clock * 0.9, 0)
end

-- Something to carry: under its carrier, hanging where it was dropped, or in its own place
local function carry(key: string, name: string, grab: number, side: number, rest: Vector3?, dt: number)
	local slot = number("Carrier" .. grab)
	local plane: CFrame? = if slot > 0 then ctx.RemotePlanes.pose(slot) else nil
	if plane then
		local flat = Vector3.new(plane.LookVector.X, 0, plane.LookVector.Z)
		local want = plane.Position - Vector3.new(0, HANG, 0)
		local before = props[key]
		-- it swings behind a little; far away it was somewhere else a moment ago
		if before and (before.cf.Position - want).Magnitude < 40 then
			want = before.cf.Position:Lerp(want, 1 - math.exp(-14 * dt))
			want = Vector3.new(want.X, math.min(want.Y, plane.Position.Y - HANG * 0.7), want.Z)
		end
		local cf = CFrame.lookAt(want, want + (if flat.Magnitude > 0.05 then flat else Vector3.zAxis))
		shine(show(key, name, side, cf, SCALE[name] * CARRIED, false), (slot + 1) % 2 + 1)
		return
	end
	local at = attribute("At" .. grab)
	local spot: Vector3? = if typeof(at) == "Vector3" then at else rest
	if spot then
		shine(show(key, name, side, float(spot), SCALE[name], true), 0)
	end
end

local function boats()
	local pool = Layout.Jobs.pool
	show("pool", "pool", 0, CFrame.new(pool + Vector3.new(0, ToyModel.Kinds.pool.center.Y, 0)), SCALE.pool, true)
	local water = pool.Y + WATER
	for i = 1, R.boats do
		local n = BOATS + i
		local cf = placeOf(n, elapsed)
		if cf and not broken(n) then
			local name = if i == R.boats then "duck" elseif i % 2 == 0 then "paperboat" else "boat"
			local rock = CFrame.Angles(math.sin(clock * 2 + i) * 0.06, 0, math.cos(clock * 1.7 + i) * 0.08)
			local up = water - (if name == "duck" then 1.5 else 0) + ToyModel.Kinds[name].center.Y * SCALE[name] - cf.Position.Y
			show("boat" .. i, name, 0, (cf + Vector3.new(0, up, 0)) * rock, SCALE[name], true)
		end
	end
end

local function toaster()
	local cf = placeOf(FIRST + 1, elapsed)
	if cf and not broken(FIRST + 1) then
		local at = standOn(cf.Position, "toaster", SCALE.toaster)
		-- it shivers before each slice
		local due = (elapsed - R.firstToast) % R.toastEvery
		local shake = if state == "on" and elapsed < R.firstToast + R.toastEvery * (R.slices - 1) and due > R.toastEvery - 0.6 then math.sin(clock * 70) * 0.07 else 0
		show("toaster", "toaster", owner, (cf.Rotation + at) * CFrame.Angles(0, 0, shake), SCALE.toaster, true)
	end
	-- the slices in the air are Effects'
end

local function draw(dt: number)
	if kind == "bomber" then
		local cf = placeOf(FIRST, elapsed)
		if cf and not broken(FIRST) then
			local p = show("bomber", "bomber", owner, cf, SCALE.bomber, true)
			ToyModel.turn(p.model, "Propeller", clock * 14 % (2 * math.pi))
			ToyModel.turn(p.model, "Key", clock * 4 % (2 * math.pi))
		end
	elseif kind == "plan" then
		for grab = 1, 2 do -- grab 1 is Red's: it takes Blue's plan
			carry("plan" .. grab, "plan", grab, 3 - grab, spotOf(3 - grab).plan, dt)
		end
	elseif kind == "jar" then
		if broken(FIRST + 2) then
			carry("pilot", "pilot", 1, 0, Layout.Jobs.hook, dt)
		else
			local sway = CFrame.Angles(math.sin(clock * 1.3) * 0.08, clock * 0.5, math.cos(clock * 1.1) * 0.08)
			show("jar", "jar", 0, CFrame.new(Layout.Jobs.hook) * sway, SCALE.jar, true)
		end
	elseif kind == "boats" then
		boats()
	elseif kind == "toaster" then
		toaster()
	elseif kind == "train" then -- the train brings it: RemotePlanes draws it until somebody has it
		carry("firework1", "firework", 1, 0, nil, dt)
	end
end

function JobProps.step(dt: number)
	clock += dt
	job = match:FindFirstChild("Job")
	local now, starts = attribute("Kind"), number("StartsAt")
	kind = if type(now) == "string" then now else ""
	state = if kind ~= "" then tostring(attribute("State")) else ""
	owner = number("Owner")
	elapsed = math.max(0, workspace:GetServerTimeNow() - starts)
	local id = `{kind}|{starts}`
	if id ~= running then
		running = id
		table.clear(popped)
		for key in props do
			drop(key)
		end
	end
	for _, p in props do
		p.seen = false
	end
	if state == "coming" or state == "on" then
		draw(dt)
	end
	for key, p in props do
		if not p.seen then
			drop(key)
		end
	end
end

function JobProps.model(n: number): Model?
	local p = props[if n > BOATS then "boat" .. n - BOATS else kindOf(n)]
	return if p then p.model else nil
end

-- Flying it ------------------------------------------------------------------------------------------------------------------

local goals: { Vector3 } = {}
function JobProps.goals(team: number, slot: number): { Vector3 }
	table.clear(goals)
	if state ~= "on" or team == 0 then
		return goals
	end
	if JobProps.carrying(slot) then
		-- home with it; the firework goes to them
		local spot = spotOf(if kind == "train" then 3 - team else team)
		table.insert(goals, spot.cf.Position + Vector3.new(0, spot.half.Y + OVER, 0))
		return goals
	end
	local function hanging(grab: number): Vector3?
		local at = attribute("At" .. grab)
		return if number("Carrier" .. grab) == 0 and typeof(at) == "Vector3" then at else nil
	end
	if kind == "plan" then
		local theirs = if number("Carrier" .. team) == 0 then hanging(team) or spotOf(3 - team).plan else nil
		if theirs then
			table.insert(goals, theirs)
		end
		local ours = hanging(3 - team)
		if ours and (ours - spotOf(team).plan).Magnitude > 5 then -- they dropped our plan: a touch sends it back
			table.insert(goals, ours)
		end
	elseif kind == "jar" and broken(FIRST + 2) and number("Carrier1") == 0 then
		table.insert(goals, hanging(1) or Layout.Jobs.hook)
	elseif kind == "train" then
		local at = hanging(1)
		local train = match:FindFirstChild("Train")
		if not at and train and train:GetAttribute("HasPrize") == true and train:GetAttribute("Active") == true then
			at = TrainPath.prize(workspace:GetServerTimeNow() - (train:GetAttribute("StartedAt") :: number) + 0.5) -- it rides on: a little ahead
		end
		if at then
			table.insert(goals, at)
		end
	end
	return goals
end

-- News -------------------------------------------------------------------------------------------------------------------------

function JobProps.news(data: any)
	if data.state == "end" and type(data.kind) == "string" then
		local winner = if type(data.winner) == "number" then data.winner else 0
		local def = Missions.Jobs[data.kind]
		local key = if data.kind == "plan" then "plan" .. math.max(1, winner)
			elseif data.kind == "train" then "firework1"
			elseif data.kind == "jar" then (if last.pilot then "pilot" else "jar")
			elseif data.kind == "boats" then "pool"
			else data.kind
		local from: Vector3 = if typeof(data.pos) == "Vector3" then data.pos else last[key] or Layout.Jobs.hook
		local to: Vector3? = nil
		if def and winner ~= 0 and data.kind ~= "toaster" and not (def.shape == "attack" and winner ~= data.owner) then -- toast did its harm slice by slice
			to = spotOf(if def.repairs then winner else 3 - winner).cf.Position
		end
		local tell: ((string, number, Vector3, Vector3?) -> ())? = ctx.Effects.jobEnd
		if tell then
			tell(data.kind, winner, from, to)
		end
		table.clear(last)
	elseif data.state == "taken" then
		if data.slot == ctx.Pilot.slot then
			ctx.Haptics.pulse("medium")
		end
	elseif data.state == "coming" then
		table.clear(last)
	end
end

function JobProps.quality(fine: boolean)
	if fine ~= detail then
		detail = fine
		for key in props do
			drop(key)
		end
	end
end

function JobProps.init(context: { [string]: any }, state_: Instance, folder: Folder)
	ctx, match, home = context, state_, folder
end

function JobProps.stats(): number
	local n = 0
	for _ in props do
		n += 1
	end
	return n
end

return JobProps
