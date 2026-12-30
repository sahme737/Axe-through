--!strict
-- Everything that can be shot and is not a plane, as you see it: the two bases, the wind-up toys, the household things that
-- smash, and the bundles of batteries that pop out of them. Where they are comes from TargetRules and the server's clock,
-- how they are from MatchState, so everybody sees the same and late joiners need nothing. The server decides every hit.
--   Things.targets(): { Aim }         what you can shoot now, for LOCK, aim help and line-up. One shared table, do not keep it.
--                                     `position` is the near side of the thing: aim there, and look for walls up to there
--   Things.aim(n): Aim?               the same for one number, nil when it is broken or on your side
--   Things.pose(n): CFrame?           its middle, turned as drawn; nil while broken
--   Things.model(n): Model?           its ToyModel; nil for furniture that stands in the house itself
--   Things.shut(n), .ping(n, pos)     a part of a boss behind closed armour; your shot on it
--   Things.up(n): boolean             Things.team(n): 0 nobody's, 1, 2
--   Things.near(from, dir, length, team): { Target }?    what a shot of that team could meet on its way
--   Things.carrying(slot): boolean    flying the plan, the pilot or the firework home
--   Things.goals(): { Vector3 }       where you could fly for the team job: to fetch it, or with it to where it belongs
--   Things.way(n): Vector3?           where to fly now to get to it: the next doorway, or the thing itself once it is in sight or in your room
--   Things.stats(): counts, for tests
-- Tells Effects (each only if it is there): thingDown(n, target, cf, by, how), baseStage(team, stage), powerUp(slot, power).
-- Effects draws the pieces and the reactions; what is broken just disappears here and hops back in later.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Collide = require(Shared.Collide)
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)
local TargetRules = require(Shared.TargetRules)
local ToyModel = require(Shared.ToyModel)
local Types = require(Shared.Types)
local JobProps = require(script.Parent.Parent.JobProps)
local Lighten = require(script.Parent.Parent.Lighten)
local OpProps = require(script.Parent.Parent.OpProps)
local Stage = require(script.Parent.Parent.Stage)

export type Aim = {
	position: Vector3,
	velocity: Vector3,
	slot: number, -- the target number
	radius: number,
	group: string,
	middle: Vector3,
}
type Thing = {
	n: number,
	target: Types.Target,
	kind: string, -- of its ToyModel
	scale: number,
	team: number,
	up: boolean,
	quarter: number, -- 1..4 of its health left
	downAt: number,
	zeroFor: number, -- seconds the attribute has said "broken" without a `TargetDown`
	hopAt: number, -- when it came back
	model: Model?,
	key: string,
	inside: boolean, -- the model is in the world
	placed: boolean,
	cf: CFrame, -- of the model
	yaw: number,
	stand: Vector3?, -- the solid below it; nil = it hangs or flies
	looked: boolean, -- searched for that solid
	turret: number, -- as turned now, from its own front
	barrel: number,
	foe: number, -- the plane it shot at last
	foeAt: number,
	stage: number,
	house: { BasePart }?, -- it is furniture: these parts
	clear: { number }?,
	lights: { Light }?,
	aim: Aim,
}
type Bundle = { units: { Model }, position: Vector3, floor: number, age: number, pop: number, count: number, to: number?, left: number, share: number? }

local RANGE: { [string]: number } = { Low = 170, Medium = 270, High = 420 } -- further away toys are not drawn; bases show at twice that
local UNITS: { [string]: number } = { Low = 1, Medium = 2, High = 4 } -- batteries drawn per bundle at most
local UNIT_CAP = 70
local BATTERY_SCALE = 1.1
local POLL = 0.2
local STILL = 2.8 -- seconds
local EDGE = 15 -- studs to keep from the frame of a doorway
local BEHIND = 30
local TRUST = 1 -- seconds `TargetDown` beats the attribute, which may arrive later
local REACH = 260 -- studs: nothing further is a target
local HOP = 0.45 -- seconds to land when it comes back
local REMEMBER = 3 -- seconds a toy keeps looking at the plane it shot at
local GRAB = 0.22 -- seconds a bundle takes to reach the plane that took it
local PLAIN = { Color3.fromRGB(255, 196, 92), Color3.fromRGB(122, 190, 232), Color3.fromRGB(238, 132, 120), Color3.fromRGB(150, 206, 130) }

local Things = {}
Things.GOAL = 0 -- Things.way(Things.GOAL): the way to where the arrow of a mission points

local ctx: { [string]: any } = {}
local match: Instance
local home: Folder
local things: { Thing } = {}
local byNumber: { [number]: Thing } = {}
local aims: { Aim } = {}
local bundles: { [string]: Bundle } = {}
local idle: { Model } = {}
local unitsMade = 0
local clock = 0
local polled = math.huge
local turn = 0
local eye = Vector3.zero
local detail = true
local stillUntil = 0
local redHome = ""
local built = 0

local function level(): string
	return ctx.Quality.level()
end

local function tell(name: string, ...: any)
	local fn: ((...any) -> ())? = ctx.Effects[name]
	if fn then
		fn(...)
	end
end

local function teamOf(slot: number): number
	return (slot + 1) % 2 + 1
end

local function slotFolder(slot: number): Instance?
	local slots = match:FindFirstChild("Slots")
	return slots and slots:FindFirstChild(tostring(slot))
end

-- Asking ------------------------------------------------------------------------------------------------------

local function middleOf(t: Thing): Vector3
	return TargetRules.at(t.target, workspace:GetServerTimeNow())
end

-- The side of it that faces `from`, a little out: the middle of a fort or a globe is inside something solid
local function nearSide(target: Types.Target, middle: Vector3, from: Vector3): Vector3
	local lift = if target.half then target.half.Y * 0.6 else 0 -- the towers of a fort: as TargetRules.aim
	middle += Vector3.new(0, lift, 0)
	local d = from - middle
	local far = d.Magnitude
	if far < 1 then
		return middle
	end
	local way = d / far
	local half = target.half
	local out = target.radius
	if half then
		out = math.min(half.X / math.max(math.abs(way.X), 1e-3), (if way.Y > 0 then half.Y - lift else half.Y + lift) / math.max(math.abs(way.Y), 1e-3), half.Z / math.max(math.abs(way.Z), 1e-3))
	end
	return middle + way * math.min(out + 0.5, far)
end

local function read(t: Thing, from: Vector3): Aim
	local a, now = t.aim, workspace:GetServerTimeNow()
	a.middle = TargetRules.at(t.target, now)
	a.position = nearSide(t.target, a.middle, from)
	if t.target.group == "job" then
		a.velocity = JobProps.velocity(t.n)
		return a
	elseif t.target.group == "op" then
		a.velocity = OpProps.velocity(t.n)
		return a
	end
	local way = TargetRules.heading(t.target, now)
	a.velocity = if way then way * Missions.Toys[t.target.kind].speed else Vector3.zero
	return a
end

local function open(t: Thing): boolean -- may you shoot it?
	return t.up and t.team ~= ctx.Pilot.team()
end

local function viewpoint(): Vector3
	local s = ctx.Pilot.state
	return if s then s.position else eye
end

function Things.targets(): { Aim }
	table.clear(aims)
	local from = viewpoint()
	for _, t in things do
		if open(t) and ((if t.target.group == "job" or t.target.group == "op" then middleOf(t) else t.target.position) - from).Magnitude < REACH + (if t.target.to then 180 else 0) then
			table.insert(aims, read(t, from))
		end
	end
	return aims
end

function Things.aim(n: number): Aim?
	local t = byNumber[n]
	return if t and open(t) then read(t, viewpoint()) else nil
end

function Things.pose(n: number): CFrame?
	local t = byNumber[n]
	if t and t.target.group == "job" then
		return if t.up then JobProps.pose(n) else nil
	elseif t and t.target.group == "op" then
		return if t.up then OpProps.pose(n) else nil
	end
	return if t and t.up then CFrame.Angles(0, t.yaw, 0) + middleOf(t) else nil
end

function Things.model(n: number): Model?
	local t = byNumber[n]
	return if t and t.target.group == "job" then JobProps.model(n) elseif t and t.target.group == "op" then OpProps.model(n) elseif t then t.model else nil
end

-- Part of a boss with its armour closed: hits do next to nothing
function Things.shut(n: number): boolean
	return OpProps.shut(n)
end

function Things.ping(n: number, position: Vector3)
	OpProps.ping(n, position)
end

function Things.up(n: number): boolean
	local t = byNumber[n]
	return t ~= nil and t.up
end

function Things.team(n: number): number
	local t = byNumber[n]
	return if t then t.team else 0
end

function Things.near(from: Vector3, dir: Vector3, length: number, team: number): { Types.Target }?
	local out: { Types.Target }? = nil
	for _, t in things do
		if t.up and t.team ~= team then
			local target = t.target
			local d = middleOf(t) - from
			local along = math.clamp(d:Dot(dir), 0, length)
			local half = target.half
			local size = if half then half.Magnitude else target.radius
			if (d - dir * along).Magnitude <= size + 15 then
				out = out or {}
				table.insert(out :: { Types.Target }, target)
			end
		end
	end
	return out
end

function Things.carrying(slot: number): boolean
	return JobProps.carrying(slot) or OpProps.carrying(slot)
end

function Things.goals(): { Vector3 }
	return if OpProps.on() then OpProps.goals(ctx.Pilot.slot or 0) else JobProps.goals(ctx.Pilot.team(), ctx.Pilot.slot or 0)
end

-- The way there --------------------------------------------------------------------------------------------------

-- From room to room through the big openings, by the fewest doors. The ducts are for people who look for them.
type Gate = { position: Vector3, slack: Vector3, axis: Vector3, along: Vector3 } -- axis = through the wall, along = across the hole
local gates: { [string]: { [string]: { Gate } } } = {} -- [room][next room]
local steps: { [string]: { [string]: string } } = {} -- [goal][room] = the room to go to next
local middles: { [string]: Vector3 } = {}
type Way = { room: string, gate: Gate?, side: number, seen: boolean, at: number }
local ways: { [number]: Way } = {}

local function roads()
	table.clear(gates)
	table.clear(steps)
	table.clear(middles)
	for _, room in Layout.Rooms do
		gates[room.id] = {}
		middles[room.id] = (room.min + room.max) / 2
	end
	for _, o in Layout.Openings do
		local x = o.size.X < o.size.Z -- its thin axis crosses the wall
		local wide = if x then o.size.Z else o.size.X
		local a, b = gates[o.rooms[1]], gates[o.rooms[2]]
		if wide >= 30 and a and b then
			local gate: Gate = {
				position = o.position,
				slack = Vector3.new(0, math.max(o.size.Y / 2 - EDGE, 0), math.max(wide / 2 - EDGE, 0)),
				axis = if x then Vector3.xAxis else Vector3.zAxis,
				along = if x then Vector3.zAxis else Vector3.xAxis,
			}
			a[o.rooms[2]] = a[o.rooms[2]] or {}
			b[o.rooms[1]] = b[o.rooms[1]] or {}
			table.insert(a[o.rooms[2]], gate)
			table.insert(b[o.rooms[1]], gate)
		end
	end
	for _, goal in Layout.Rooms do
		local to: { [string]: string } = {}
		local queue, at = { goal.id }, 1
		while queue[at] do
			local here = queue[at]
			at += 1
			for id in gates[here] do
				if id ~= goal.id and not to[id] then
					to[id] = here
					table.insert(queue, id)
				end
			end
		end
		steps[goal.id] = to
	end
end

-- The spot in the opening nearest to your line: no detour to its middle. Close to it, a spot behind it
local function through(gate: Gate, from: Vector3, side: number): Vector3
	local d = from - gate.position
	local spot = gate.position + Vector3.new(0, math.clamp(d.Y, -gate.slack.Y, gate.slack.Y), 0) + gate.along * math.clamp(d:Dot(gate.along), -gate.slack.Z, gate.slack.Z)
	return spot + gate.axis * (side * math.clamp(BEHIND - math.abs(d:Dot(gate.axis)), 0, BEHIND))
end

function Things.way(n: number): Vector3?
	local t = byNumber[n]
	local s = ctx.Pilot.state
	local arrow = if n == Things.GOAL then OpProps.goal() else nil
	if not s or not (arrow or (t and t.up)) then
		return nil
	end
	local from: Vector3 = s.position
	local middle: Vector3 = arrow or middleOf(t)
	local w: Way = ways[n] or { room = "", gate = nil, side = 0, seen = false, at = -math.huge }
	ways[n] = w
	if clock - w.at >= 0.2 then
		w.at = clock
		local here, there = RoomRules.roomAt(from), RoomRules.roomAt(middle)
		-- in a doorway it still belongs to the room it came from
		local room = here or w.room
		local goal = there or room
		local straight = (if t then nearSide(t.target, middle, from) else middle) - from
		local far = straight.Magnitude
		-- a glimpse from two rooms away does not count: you must be able to fly there
		w.seen = goal == room or (far < 260 and (far < 12 or Collide.cast(from, straight * (1 - 8 / far), 4) == nil))
		if room ~= w.room then
			w.room, w.gate = room, nil
		end
		local next = if goal ~= room and steps[goal] then steps[goal][room] else nil
		if next then
			local best: Gate? = nil
			local score = math.huge
			for _, gate in gates[room][next] do
				local points = (gate.position - from).Magnitude + (middle - gate.position).Magnitude
				points += if Collide.blocked(from, through(gate, from, 0)) then 60 else 0
				points -= if gate == w.gate then 50 else 0 -- stays with the one it named
				if points < score then
					best, score = gate, points
				end
			end
			w.gate = best
			w.side = if best then math.sign((middles[next] - best.position):Dot(best.axis)) else 0
		end
	end
	local gate = w.gate
	if w.seen or not gate then
		return middle
	end
	return through(gate, from, w.side)
end

-- Models, one built per frame at most ----------------------------------------------------------------------------

local function plain(kind: string, size: number): Model -- no model yet: an honest toy block
	local model = Instance.new("Model")
	model.Name = kind
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Size = Vector3.one * size
	p.Color = PLAIN[#kind % #PLAIN + 1]
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Parent = model
	model.PrimaryPart = p
	return model
end

local function make(kind: string, team: number, scale: number, size: number): (Model, Vector3, number)
	-- the model, its middle seen from its origin, and how far its feet are below that origin
	local info = ToyModel.Kinds[kind]
	if not info then
		return plain(kind, size), Vector3.zero, size / 2
	end
	local model = ToyModel.build(kind, { team = team, detail = detail, scale = scale })
	return model, info.center * scale, (info.size.Y / 2 - info.center.Y) * scale
end

local function findStand(t: Thing)
	t.looked = true
	local at = t.target.position
	local half = t.target.half
	if half then
		t.stand = at - Vector3.new(0, half.Y, 0)
	elseif t.target.kind ~= "blimp" then
		t.stand = Collide.cast(at, Vector3.new(0, -26, 0), 0)
	end
end

local function facing(t: Thing): number
	local target = t.target
	if target.group == "base" then
		local look = TargetRules.spot(t.team).cf.LookVector
		return math.atan2(-look.X, -look.Z)
	end
	local way = TargetRules.heading(target, workspace:GetServerTimeNow())
	if way then
		return math.atan2(-way.X, -way.Z)
	end
	for _, room in Layout.Rooms do -- its face to the middle of the room, not all quite straight
		if room.id == target.room then
			local d = (room.min + room.max) / 2 - target.position
			return math.atan2(-d.X, -d.Z) + math.rad((t.n * 37) % 41 - 20)
		end
	end
	return 0
end

local offsets: { [number]: { middle: Vector3, feet: number } } = {}

local function want(t: Thing): string
	return `{t.kind}|{t.team}|{detail}|{t.target.room}`
end

local function build(t: Thing)
	local old = t.model
	local model, middle, feet = make(t.kind, t.team, t.scale, t.target.radius * 1.2)
	model.Name = t.target.id
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and level() ~= "High" then
			d.CastShadow = false
		end
	end
	built += 1
	offsets[t.n] = { middle = middle, feet = feet }
	t.model, t.key, t.inside, t.placed = model, want(t), false, false
	t.yaw, t.turret, t.barrel = facing(t), 0, 0
	if t.target.group == "base" then
		ToyModel.stage(model, t.stage)
	end
	if old then
		old:Destroy()
	end
end

-- Furniture that is the thing itself: found by its attribute, hidden while broken
local function furnish(d: Instance)
	local id = d:GetAttribute("Smash")
	if type(id) ~= "string" then
		return
	end
	for _, t in things do
		if t.target.id == id then
			local list, clear, lights = t.house or {}, t.clear or {}, t.lights or {}
			local function take(x: Instance)
				if x:IsA("BasePart") and not table.find(list, x) then
					table.insert(list, x)
					table.insert(clear, x.Transparency)
				elseif x:IsA("Light") and not table.find(lights, x) then
					table.insert(lights, x)
				end
			end
			take(d)
			for _, x in d:GetDescendants() do
				take(x)
			end
			t.house, t.clear, t.lights = list, clear, lights
			if t.model then
				t.model:Destroy()
				t.model = nil
			end
		end
	end
end

local function show(t: Thing)
	local parts, clear = t.house, t.clear
	if parts and clear then
		for i, p in parts do
			p.Transparency = if t.up then clear[i] else 1
		end
		for _, light in t.lights or {} do
			light.Enabled = t.up
		end
	end
end

local function stageOf(share: number): number
	local stage = 0
	for i, at in Missions.Base.stages do
		if share <= at + 1e-6 then
			stage = i
		end
	end
	return stage
end

local function breaks(t: Thing, by: number, how: string, loud: boolean)
	if not t.up then
		return
	end
	local cf = Things.pose(t.n)
	t.up, t.downAt = false, clock
	show(t)
	if loud then
		tell("thingDown", t.n, t.target, cf, by, how)
	end
end

local function returns(t: Thing, loud: boolean)
	t.up, t.placed = true, false
	t.hopAt = if loud then clock else -math.huge
	show(t)
	if loud and t.target.group ~= "base" and (t.target.position - eye).Magnitude < RANGE[level()] then
		ctx.Effects.emit("puff", middleOf(t), nil, Color3.fromRGB(255, 246, 224), 6)
	end
end

local first = true
local function poll()
	local state = match:FindFirstChild("Targets")
	local now = match:GetAttribute("RedHome")
	if type(now) == "string" and now ~= redHome then
		redHome = now
		for _, t in things do
			t.looked, t.placed = false, false
		end
	end
	for _, t in things do
		local target = t.target
		if target.group == "job" then
			t.up, t.team = JobProps.live(t.n), JobProps.side(t.n)
			continue
		elseif target.group == "op" then
			t.up, t.team = OpProps.live(t.n), TargetRules.team(target, redHome)
			continue
		end
		t.team = if target.group == "base" then target.n - TargetRules.BASE else TargetRules.team(target, redHome)
		local up, quarter = true, 4
		if target.group == "base" then
			local share = match:GetAttribute(target.id)
			share = if type(share) == "number" then share else 1
			up = share > 0
			local stage = stageOf(share)
			if stage ~= t.stage and clock >= stillUntil then
				local worse = stage > t.stage
				t.stage = stage
				if t.model then
					ToyModel.stage(t.model, stage)
				end
				if worse and up and not first then
					tell("baseStage", t.team, stage)
				end
			end
		else
			local value = state and state:GetAttribute(target.id)
			if type(value) == "number" then
				up, quarter = value > 0, value
			end
		end
		t.quarter = quarter
		if up and not t.up and clock - t.downAt > TRUST then
			returns(t, not first)
		elseif not up and t.up then
			t.zeroFor += POLL
			if first or t.zeroFor > 0.5 then
				breaks(t, 0, "", false) -- the news of it was lost, or we have just joined
			end
		else
			t.zeroFor = 0
		end
	end
	first = false
end

-- News ------------------------------------------------------------------------------------------------------------

local ON: { [string]: (any) -> () } = {}

function ON.TargetDown(data)
	local t = byNumber[data.n]
	if t and t.target.group == "job" and t.up then
		local cf = Things.pose(t.n)
		t.up = false
		JobProps.gone(t.n)
		tell("thingDown", t.n, t.target, cf, data.by, data.how)
	elseif t and t.target.group == "op" then
		local cf = OpProps.pose(t.n)
		if t.up and cf then
			tell("thingDown", t.n, t.target, cf, data.by, data.how)
			ctx.Effects.blast(if t.target.radius > 10 then "pickle" else "party", cf.Position, 2) -- these are what you came for: a real bang
		end
		t.up = false
		OpProps.gone(t.n)
	elseif t then
		t.downAt = clock
		breaks(t, if type(data.by) == "number" then data.by else 0, if type(data.how) == "string" then data.how else "shot", true)
		t.downAt = clock
	end
end

function ON.BaseDown(data)
	local t = if type(data.team) == "number" then byNumber[TargetRules.BASE + data.team] else nil
	if t then
		breaks(t, if type(data.by) == "number" then data.by else 0, if type(data.how) == "string" then data.how else "shot", true)
	end
end

-- Effects shakes and mends the forts for a moment when a job ends: their models stay as they are meanwhile
function ON.Job(data)
	if data.state == "end" then
		stillUntil = clock + STILL
	end
	JobProps.news(data)
end

function ON.Op(data)
	OpProps.news(data)
end

function ON.PowerUp(data)
	if type(data.slot) == "number" and type(data.power) == "number" then
		tell("powerUp", data.slot, data.power)
	end
end

function ON.Shot(data) -- a cork: that toy looks at whoever it aimed for
	local t = if data.weapon == "cork" and type(data.from) == "number" then byNumber[data.from] else nil
	if not t or typeof(data.dir) ~= "Vector3" or data.dir.Magnitude < 0.5 then
		return
	end
	local from = middleOf(t)
	local best = 0.9
	for slot = 1, MatchConfig.Seats do
		local cf: CFrame? = ctx.RemotePlanes.pose(slot)
		if cf and teamOf(slot) ~= t.team then
			local d = cf.Position - from
			if d.Magnitude > 1 and d.Unit:Dot(data.dir) > best then
				best = d.Unit:Dot(data.dir)
				t.foe, t.foeAt = slot, clock
			end
		end
	end
end

-- Batteries ----------------------------------------------------------------------------------------------------------

local PARK = CFrame.new(0, 4400, 0)

local function release(id: string)
	local b = bundles[id]
	if b then
		bundles[id] = nil
		for _, m in b.units do
			ToyModel.place(m, PARK)
			table.insert(idle, m)
		end
	end
end

function ON.Drop(data)
	if type(data.batteries) ~= "number" or typeof(data.pos) ~= "Vector3" or data.id == nil then
		return
	end
	local id = tostring(data.id)
	release(id)
	local age = if type(data.age) == "number" then math.max(0, data.age) else 0
	local b: Bundle = { units = {}, position = data.pos, floor = if type(data.floor) == "number" then data.floor else data.pos.Y, age = age, pop = if type(data.team) == "number" and data.team ~= 0 then 0 else Missions.Batteries.pop, count = data.batteries, to = nil, left = GRAB }
	for _ = 1, math.min(math.max(1, data.batteries), UNITS[level()]) do
		local m = table.remove(idle)
		if not m and unitsMade < UNIT_CAP then
			unitsMade += 1
			local new = make("battery", 0, BATTERY_SCALE, 2.6)
			new.Name = "Battery"
			new.Parent = home
			m = new
		end
		if m then
			table.insert(b.units, m)
		end
	end
	bundles[id] = b
end

function ON.DropTaken(data)
	local id = tostring(data.id)
	local b = bundles[id]
	if b and type(data.slot) == "number" and data.slot > 0 and ctx.RemotePlanes.pose(data.slot) then
		b.to = data.slot
	else
		release(id)
	end
end

local function drawBundles(dt: number)
	local life = Missions.Batteries.life
	local mine: CFrame? = ctx.Pilot.cframe()
	for id, b in bundles do
		b.age += dt
		local at = b.position
		if b.to then
			b.left -= dt
			local cf: CFrame? = ctx.RemotePlanes.pose(b.to)
			if b.left <= 0 or not cf then
				release(id)
				continue
			end
			at = at:Lerp(cf.Position, 1 - math.max(0, b.left / GRAB) ^ 2)
		else
			if b.age > life + 1 then -- the server's word was lost
				release(id)
				continue
			end
			local rise = math.min(b.age / 0.35, 1)
			at -= Vector3.new(0, b.pop * (1 - rise) ^ 2, 0) -- up out of what broke
			at += Vector3.new(0, math.sin(b.age * 3) * 0.6, 0)
			if mine then -- leans towards you: come and get it
				local to = mine.Position - at
				local reach = Missions.Batteries.radius + 14
				if to.Magnitude < reach then
					at += to * 0.4 * (1 - to.Magnitude / reach)
				end
			end
		end
		local hidden = (at - eye).Magnitude > RANGE[level()] or (not b.to and b.age > life - 2.5 and math.floor(b.age * 6) % 2 == 1)
		local clear: ((Vector3) -> number)? = ctx.CameraRig.clear
		local share = if clear and not hidden then clear(at) else 1
		hidden = hidden or share <= 0.02
		if b.share ~= share and not hidden then -- never in front of the lens, or between it and your plane
			b.share = share
			for _, m in b.units do
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = 1 - share
					end
				end
			end
		end
		local ring = if #b.units > 1 then 2.4 else 0
		for i, m in b.units do
			local a = b.age * 2.4 + i / #b.units * 2 * math.pi
			ToyModel.place(m, if hidden then PARK else CFrame.new(at + Vector3.new(math.cos(a) * ring, 0, math.sin(a) * ring)) * CFrame.Angles(0.35, a, 0))
		end
	end
end

-- Drawing ----------------------------------------------------------------------------------------------------------

local function approach(from: number, to: number, most: number): number
	local d = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + math.clamp(d, -most, most)
end

local function foeOf(t: Thing, from: Vector3): Vector3?
	if t.foe ~= 0 and clock - t.foeAt < REMEMBER then
		local cf: CFrame? = ctx.RemotePlanes.pose(t.foe)
		if cf then
			return cf.Position
		end
	end
	local best: Vector3? = nil
	local near: number = Missions.Toys[t.target.kind].range or 0
	for slot = 1, MatchConfig.Seats do
		if teamOf(slot) ~= t.team then
			local cf: CFrame? = ctx.RemotePlanes.pose(slot)
			if cf and (cf.Position - from).Magnitude < near then
				local f = slotFolder(slot)
				if not (f and f:GetAttribute("Protected") == true) then
					best, near = cf.Position, (cf.Position - from).Magnitude
				end
			end
		end
	end
	return best
end

local function aimGun(t: Thing, model: Model, cf: CFrame, dt: number)
	local from = cf.Position + Vector3.new(0, 6, 0)
	local foe = foeOf(t, from)
	ToyModel.aim(model, foe ~= nil)
	local yaw: number, pitch: number = 0, 0
	if foe then
		local d = cf:VectorToObjectSpace(foe - from)
		yaw = math.atan2(-d.X, -d.Z)
		pitch = math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
	end
	local most = math.rad(Missions.Guards.turn) * dt
	local nextYaw = approach(t.turret, yaw, most)
	local nextPitch = approach(t.barrel, math.clamp(pitch, -0.2, 1.1), most)
	if math.abs(nextYaw - t.turret) > 1e-4 or math.abs(nextPitch - t.barrel) > 1e-4 then
		t.turret, t.barrel = nextYaw, nextPitch
		ToyModel.turn(model, "Turret", nextYaw)
		ToyModel.turn(model, "Barrel", nextPitch)
	end
end

local function drawThing(t: Thing, dt: number)
	local model, off = t.model, offsets[t.n]
	if not model or not off or not t.inside then
		return
	end
	local target = t.target
	local moves = target.to ~= nil
	local hop = 1 - (clock - t.hopAt) / HOP
	if moves then
		local way = TargetRules.heading(target, workspace:GetServerTimeNow())
		if way then
			t.yaw = approach(t.yaw, math.atan2(-way.X, -way.Z), 3 * dt)
		end
	end
	if moves or hop > 0 or not t.placed then
		t.placed = hop <= 0
		if not t.looked then
			findStand(t)
		end
		local at, turned = middleOf(t), CFrame.Angles(0, t.yaw, 0)
		local stand = t.stand
		local spot = if stand then Vector3.new(at.X, stand.Y + off.feet, at.Z) else at - turned:VectorToWorldSpace(off.middle)
		if hop > 0 then
			spot += Vector3.new(0, 9 * hop * hop, 0)
			turned *= CFrame.Angles(0, hop * 5, 0)
		elseif target.kind == "blimp" then
			spot += Vector3.new(0, math.sin(clock * 0.9) * 1.2, 0)
		end
		t.cf = turned + spot
		ToyModel.place(model, t.cf)
	end
	local toy = Missions.Toys[target.kind]
	if toy and toy.guard then
		aimGun(t, model, t.cf, dt)
	end
	if moves then
		ToyModel.turn(model, "Key", clock * 5 % (2 * math.pi))
		ToyModel.turn(model, "Propeller", clock * 9 % (2 * math.pi))
	end
end

-- In the world only while it is up and near enough; one look at a few of them per frame
local function cull(t: Thing)
	local model = t.model
	if not model then
		return
	end
	local range = RANGE[level()] * (if t.target.group == "base" then 2 else 1)
	local far = (middleOf(t) - eye).Magnitude
	local inside = t.up and far < range * (if t.inside then 1.1 else 1)
	if inside ~= t.inside then
		t.inside = inside
		t.placed = false
		model.Parent = if inside then home else nil
	end
end

local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	polled += dt
	if polled >= POLL then
		polled = 0
		poll()
	end
	JobProps.step(dt)
	OpProps.step(dt)
	local next: Thing?, near = nil, math.huge -- the nearest one that needs a model
	for _, t in things do
		if not t.house and t.target.group ~= "job" and t.target.group ~= "op" and t.key ~= want(t) and not (t.target.group == "base" and t.model and clock < stillUntil) then
			local far = (t.target.position - eye).Magnitude
			if far < near then
				next, near = t, far
			end
		end
	end
	if next then
		build(next)
		cull(next)
	end
	for _ = 1, if #things > 0 then 6 else 0 do
		turn = turn % #things + 1
		cull(things[turn])
	end
	for _, t in things do
		if not t.up and t.inside then
			cull(t) -- gone the frame it breaks
		end
		drawThing(t, dt)
	end
	drawBundles(dt)
end

function Things.stats(): { [string]: number }
	local up, inside, live = 0, 0, 0
	for _, t in things do
		up += if t.up then 1 else 0
		inside += if t.inside then 1 else 0
	end
	for _ in bundles do
		live += 1
	end
	return { things = #things, up = up, shown = inside, built = built, bundles = live, units = unitsMade, idle = #idle, jobs = JobProps.stats(), op = OpProps.stats().props }
end

-- Every thing of the map we are in, anew: a change of map
local function stock()
	for _, t in things do
		if t.model then
			t.model:Destroy()
		end
	end
	for id in bundles do
		release(id)
	end
	table.clear(things)
	table.clear(byNumber)
	table.clear(offsets)
	table.clear(ways)
	roads()
	turn, polled, redHome, first = 0, math.huge, "", true
	local all: { Types.Target } = {}
	for _, target in TargetRules.list do
		if target.group ~= "job" then
			table.insert(all, target)
		end
	end
	for _, target in JobProps.targets do
		table.insert(all, target)
	end
	for _, target in all do
		local toy = Missions.Toys[target.kind]
		local t: Thing = {
			n = target.n,
			target = target,
			kind = target.kind,
			scale = if target.group == "base" then Missions.Base.scale elseif toy then toy.scale else 1,
			team = 0,
			up = target.group ~= "job" and target.group ~= "op",
			quarter = 4,
			downAt = -math.huge,
			zeroFor = 0,
			hopAt = -math.huge,
			model = nil,
			key = "",
			inside = false,
			placed = false,
			cf = CFrame.new(target.position),
			yaw = 0,
			stand = nil,
			looked = false,
			turret = 0,
			barrel = 0,
			foe = 0,
			foeAt = -math.huge,
			stage = 0,
			house = nil,
			clear = nil,
			lights = nil,
			aim = { position = target.position, velocity = Vector3.zero, slot = target.n, radius = target.radius, group = target.group, middle = target.position },
		}
		table.insert(things, t)
		byNumber[target.n] = t
	end
end

local function watch(house: Instance)
	for _, t in things do
		t.looked, t.placed = false, false -- there is something to stand on now
		t.house, t.clear, t.lights = nil, nil, nil -- the same map may have been built once more
	end
	for _, d in house:GetDescendants() do
		furnish(d)
	end
	for _, t in things do
		show(t)
	end
	OpProps.house(house)
	house.DescendantAdded:Connect(function(d)
		-- a part may arrive after its model
		local at: Instance? = d
		while at and at ~= house do
			if at:GetAttribute("Smash") then
				furnish(at)
			end
			at = at.Parent
		end
	end)
end

function Things.init(context: { [string]: any })
	ctx = context
	match = ReplicatedStorage:WaitForChild("MatchState")
	TargetRules.follow(match)
	home = Instance.new("Folder")
	home.Name = "Things"
	home.Parent = workspace
	JobProps.init(ctx, match, home)
	OpProps.init(ctx, match, home)
	Lighten.leave(OpProps.names())
	Layout.onChange(stock)
	Stage.onHouse(watch)
	Stage.onGone(OpProps.leave)
end

function Things.start(_: any)
	detail = level() ~= "Low"
	JobProps.quality(detail)
	OpProps.quality(detail)
	ctx.Quality.onChange(function(now: string)
		detail = now ~= "Low"
		JobProps.quality(detail)
		OpProps.quality(detail)
	end)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local fn = ON[kind]
		if fn and type(data) == "table" then
			fn(data)
		end
	end)
	-- after the planes, before the camera
	RunService:BindToRenderStep("Things", Enum.RenderPriority.Camera.Value - 2, step)
end

return Things
