--!strict
-- Things that are not planes but can be shot: bases, toys, smashables, job things. Pure and the same on both sides (docs/MISSIONS.md 11).
--   TargetRules.list, .byNumber[n]: 101 Red base, 102 Blue base, 110+i Layout.Toys, 140+i Layout.Smash,
--     201 bomber, 202 toaster, 203 jar, 211-216 boats and 217 the duck (kind "boat" too). Job things are always in the list; they are
--     there to be hit while MatchState.Job.State is "on" and their attribute in MatchState.Targets is above 0
--     301+ the things of an operation (group "op", see Shared/OpRules): there to be hit while their attribute in MatchState.Targets is above 0
--   All of it is numbered anew when the map changes (Layout.use): `list` and `byNumber` stay the same tables.
--   Bases swap rooms every match, so 101 and 102 MOVE: TargetRules.follow(matchState) once at start-up keeps them right on RedHome.
--     (Or TargetRules.homes(redHome) by hand.) Read `target.position` when you need it, never copy it for the next match.
--   TargetRules.team(target, redHome) -> 0 nobody's, 1, 2      TargetRules.at(target, serverTime) -> its centre; lanes run there and back
--   TargetRules.aim(target, serverTime) -> the point to shoot at, for LOCK, missiles and robots
--   TargetRules.sweep(target, from, to, radius, time) -> 0..1 along the way, nil = missed. A box when `half` is set, else a ball
--   TargetRules.distance(target, point, time) -> studs to its surface, 0 inside
--   TargetRules.sees(target, from, time) -> nothing in the way; its own solid parts (forts, big props) do not count
--   TargetRules.power(batteries) -> POWER 1..5, batteries into the next step (a full bar at the top)
--   TargetRules.baseHealth(seats) -> the sum of Base.seat (people together: person x count ^ Base.crowd) over twelve "person" | "rookie" | "regular" | "sharp", before tuning
--   TargetRules.spot(team) -> that team's Layout.Bases entry now
--   TargetRules.job(owner, startsAt): the job now, for team, at and all that build on it; `follow` reads it from MatchState.Job
--   TargetRules.bomber(ownerHome, elapsed) -> CFrame, nose forward; `elapsed` = seconds since the job's StartsAt, winding up included
--   TargetRules.boat(i, elapsed), i 1..7      TargetRules.slice(ownerHome, k, elapsed) -> where slice k is, nil = not in the air
--     (a stopped toaster: slice k flies only if TargetRules.toast(k) + JobRules.toastFlight <= EndsAt - StartsAt)
--   TargetRules.toast(k) -> seconds after StartsAt that slice k jumps out
local Ballistics = require(script.Parent.Ballistics)
local Collide = require(script.Parent.Collide)
local Config = require(script.Parent.Config.Missions)
local House = require(script.Parent.Maps.House)
local Layout = require(script.Parent.Layout)
local OpRules = require(script.Parent.OpRules)
local Types = require(script.Parent.Types)

type Target = Types.Target

local TargetRules = {}
TargetRules.list = {} :: { Target }
TargetRules.byNumber = {} :: { [number]: Target }
TargetRules.BASE, TargetRules.TOY, TargetRules.SMASH, TargetRules.JOB = 100, 110, 140, 200 -- first free number of each block

TargetRules.SKIN = 2 -- studs: a shot that ends on a wall this close to a thing has hit the thing

local Bases = House.Bases
local bases: { Target } = {}

local R = Config.JobRules
local job = { owner = 0, startsAt = 0 }

local function add(target: Target, n: number)
	target.n = n
	table.insert(TargetRules.list, target)
	TargetRules.byNumber[n] = target
end

function TargetRules.spot(team: number): Types.BaseSpot
	local room = bases[team].room
	return if Bases[1].room == room then Bases[1] else Bases[2]
end

-- `half` in the world's directions: forts stand square to the walls
local function sizeOf(spot: Types.BaseSpot): Vector3
	local x, z = spot.cf.RightVector, spot.cf.LookVector
	local h = spot.half
	return Vector3.new(math.abs(x.X) * h.X + math.abs(z.X) * h.Z, h.Y, math.abs(x.Z) * h.X + math.abs(z.Z) * h.Z)
end

local function place(target: Target, spot: Types.BaseSpot)
	local half = sizeOf(spot)
	target.room, target.position, target.half, target.radius = spot.room, spot.cf.Position, half, half.X
end

function TargetRules.homes(redHome: string)
	local first = if Bases[1].room == redHome then 1 else 2
	place(bases[1], Bases[first])
	place(bases[2], Bases[3 - first])
end

function TargetRules.follow(state: Instance)
	local function read()
		local home = state:GetAttribute("RedHome")
		if type(home) == "string" and home ~= "" then
			TargetRules.homes(home)
		end
	end
	state:GetAttributeChangedSignal("RedHome"):Connect(read)
	read()
	local function watch(folder: Instance)
		if folder.Name == "Op" then
			folder:GetAttributeChangedSignal("Move"):Connect(function()
				OpRules.read(folder:GetAttribute("Move"))
			end)
			OpRules.read(folder:GetAttribute("Move"))
			return
		end
		if folder.Name ~= "Job" then
			return
		end
		local function news()
			local owner, startsAt = folder:GetAttribute("Owner"), folder:GetAttribute("StartsAt")
			TargetRules.job(if type(owner) == "number" then owner else 0, if type(startsAt) == "number" then startsAt else 0)
		end
		folder:GetAttributeChangedSignal("Owner"):Connect(news)
		folder:GetAttributeChangedSignal("StartsAt"):Connect(news)
		news()
	end
	state.ChildAdded:Connect(watch)
	for _, child in state:GetChildren() do
		watch(child)
	end
end

local function jobThing(n: number, id: string, kind: string, radius: number, at: Vector3)
	add({ n = n, id = id, group = "job", kind = kind, room = "Hallway", position = at, radius = radius }, n)
end
TargetRules.BOMBER, TargetRules.TOASTER, TargetRules.JAR, TargetRules.BOAT = 201, 202, 203, 210

for team = 1, 2 do
	bases[team] = {
		n = TargetRules.BASE + team,
		id = if team == 1 then "RedBase" else "BlueBase",
		group = "base",
		kind = "base",
		room = "",
		position = Vector3.zero,
		radius = 0,
	}
end

-- The numbers of this map. The bases and the job things are only there on a map for Battle; `byNumber` still knows the bases
-- elsewhere (where the house has them), so nobody trips over an old message.
local function number()
	table.clear(TargetRules.list)
	table.clear(TargetRules.byNumber)
	local battle = #Layout.Bases == 2
	Bases = if battle then Layout.Bases else House.Bases
	TargetRules.homes(Bases[1].room)
	for team, target in bases do
		if battle then
			add(target, TargetRules.BASE + team)
		else
			TargetRules.byNumber[target.n] = target
		end
	end
	for i, target in Layout.Toys do
		add(target, TargetRules.TOY + i)
	end
	for i, target in Layout.Smash do
		add(target, TargetRules.SMASH + i)
	end
	for _, target in OpRules.targets() do
		add(target, target.n)
	end
	if battle then
		jobThing(TargetRules.BOMBER, "Bomber", "bomber", 10, Layout.Jobs.route[5])
		jobThing(TargetRules.TOASTER, "Toaster", "toaster", 7, Bases[1].toaster)
		jobThing(TargetRules.JAR, "Jar", "jar", 14, Layout.Jobs.hook)
		for i = 1, R.boats do
			jobThing(TargetRules.BOAT + i, "Boat" .. i, "boat", R.boatRadius, Layout.Jobs.pool)
		end
	end
end

function TargetRules.job(owner: number, startsAt: number)
	job.owner, job.startsAt = owner, startsAt
end

function TargetRules.team(target: Target, redHome: string): number
	if target.group == "job" then
		return if target.kind == "bomber" or target.kind == "toaster" then job.owner else 0
	elseif target.group == "op" then
		return 2
	elseif target.group == "smash" then
		return 0
	elseif target.group == "toy" and not Config.Toys[target.kind].guard then
		return 0
	end
	return if target.room == redHome then 1 else 2
end

function TargetRules.at(target: Target, time: number): Vector3
	if target.group == "op" then
		return OpRules.at(target, time)
	end
	if target.group == "job" then
		if target.kind == "boat" then
			return TargetRules.boat(target.n - TargetRules.BOAT, time - job.startsAt)
		elseif job.owner == 0 or target.kind == "jar" then
			return target.position
		end
		return if target.kind == "bomber" then TargetRules.bomber(bases[job.owner].room, time - job.startsAt).Position else TargetRules.spot(job.owner).toaster
	end
	local to = target.to
	if not to then
		return target.position
	end
	local way = to - target.position
	local length = way.Magnitude
	local toy = Config.Toys[target.kind]
	if length < 1e-3 or not toy or toy.speed <= 0 then
		return target.position
	end
	local d = time * toy.speed % (2 * length)
	return target.position + way * ((if d > length then 2 * length - d else d) / length)
end

-- Where to point at it: its middle, or the towers of a fort, which show over the sofa's back
function TargetRules.aim(target: Target, time: number): Vector3
	local at = TargetRules.at(target, time)
	return if target.half then at + Vector3.new(0, target.half.Y * 0.6, 0) else at
end

-- Which way a lane toy is driving now, unit length; nil = it stands
function TargetRules.heading(target: Target, time: number): Vector3?
	local to, toy = target.to, Config.Toys[target.kind]
	if not to or not toy or toy.speed <= 0 then
		return nil
	end
	local way = to - target.position
	local length = way.Magnitude
	if length < 1e-3 then
		return nil
	end
	return way / (if time * toy.speed % (2 * length) > length then -length else length)
end

local function boxSweep(centre: Vector3, half: Vector3, from: Vector3, to: Vector3): number?
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local p: number, d: number = (from :: any)[axis] - (centre :: any)[axis], (to :: any)[axis] - (from :: any)[axis]
		local h: number = (half :: any)[axis]
		if math.abs(d) < 1e-9 then
			if math.abs(p) > h then
				return nil
			end
		else
			local a, b = (-h - p) / d, (h - p) / d
			enter = math.max(enter, math.min(a, b))
			leave = math.min(leave, math.max(a, b))
			if enter > leave then
				return nil
			end
		end
	end
	return enter
end

function TargetRules.sweep(target: Target, from: Vector3, to: Vector3, radius: number, time: number): number?
	local at = TargetRules.at(target, time)
	if target.half then
		return boxSweep(at, target.half + Vector3.new(radius, radius, radius), from, to)
	end
	return Ballistics.sweep(from, to, at, at, radius + target.radius * (target.grow or 1))
end

function TargetRules.distance(target: Target, point: Vector3, time: number): number
	local d = point - TargetRules.at(target, time)
	local half = target.half
	if half then
		return Vector3.new(math.max(math.abs(d.X) - half.X, 0), math.max(math.abs(d.Y) - half.Y, 0), math.max(math.abs(d.Z) - half.Z, 0)).Magnitude
	end
	return math.max(0, d.Magnitude - target.radius * (target.grow or 1))
end

function TargetRules.sees(target: Target, from: Vector3, time: number): boolean
	local at = TargetRules.at(target, time)
	local half = target.half
	for i = 1, if half then 2 else 1 do -- a fort's towers show over the sofa's back
		local point = if i == 2 and half then at + Vector3.new(0, half.Y, 0) else at
		local wall = Collide.cast(from, point - from, 0)
		if wall == nil or TargetRules.distance(target, wall, time) <= TargetRules.SKIN then
			return true
		end
	end
	return false
end

function TargetRules.power(batteries: number): (number, number)
	local B = Config.Batteries
	local level = math.clamp(batteries // B.perPower + 1, 1, B.maxPower)
	return level, math.min(batteries - (level - 1) * B.perPower, B.perPower) + (if level == B.maxPower then B.perPower else 0)
end

function TargetRules.baseHealth(seats: { string }): number
	local sum, people = 0, 0
	for _, kind in seats do
		if kind == "person" then
			people += 1
		else
			sum += Config.Base.seat[kind]
		end
	end
	return sum + Config.Base.seat.person * people ^ Config.Base.crowd
end

-- Jobs -------------------------------------------------------------------------------------------------------------------------

type Way = { points: { Vector3 }, sums: { number }, length: number }

local function way(points: { Vector3 }): Way
	local sums, length = {}, 0
	for i, p in points do
		length += if i > 1 then (p - points[i - 1]).Magnitude else 0
		sums[i] = length
	end
	return { points = points, sums = sums, length = length }
end

local function along(w: Way, d: number): (Vector3, Vector3) -- where, and which way
	local i = 2
	while i < #w.points and w.sums[i] < d do
		i += 1
	end
	local a, b = w.points[i - 1], w.points[i]
	local span = w.sums[i] - w.sums[i - 1]
	return a:Lerp(b, math.clamp((d - w.sums[i - 1]) / span, 0, 1)), (b - a) / span
end

local flights: { [string]: Way } = {}
local toast: { [string]: Way } = {}
do -- only the house has jobs
	local route = Layout.Jobs.route
	local there, back = {}, {}
	for i = 2, #route do
		there[i - 1] = route[i]
		back[i - 1] = route[#route - i + 1]
	end
	flights.Kitchen, flights.Living = way(there), way(back)
	-- through the openings, never through a wall
	local hatch = Vector3.new(-62, 64, -50)
	local up = Vector3.new(0, 14, 0)
	local kitchen, living = Bases[1], Bases[2]
	toast.Kitchen = way({ kitchen.toaster, Vector3.new(-90, 64, -70), hatch, Vector3.new(62, 66, -14), living.cf.Position + up })
	toast.Living = way({ living.toaster, Vector3.new(70, 78, -90), Vector3.new(50, 78, -90), hatch, kitchen.cf.Position + up })
end

function TargetRules.bomber(ownerHome: string, elapsed: number): CFrame
	local w = flights[ownerHome]
	local share = math.clamp((elapsed - R.wind) / R.bomberTime, 0, 1)
	local at = along(w, share * w.length)
	-- looks from a little behind to a little ahead: rounds the corners
	local a, da = along(w, math.max(0, share * w.length - 8))
	local b = along(w, math.min(w.length, share * w.length + 8))
	local dir = if (b - a).Magnitude > 1 then b - a else da
	return CFrame.lookAt(at, at + dir)
end

function TargetRules.boat(i: number, elapsed: number): Vector3
	local middle = Layout.Jobs.pool + Vector3.new(0, 6, 0)
	if i >= R.boats then
		return middle -- the duck
	end
	local a = (i / (R.boats - 1)) * 2 * math.pi + math.max(0, elapsed) * R.boatSpeed / 17
	return middle + Vector3.new(math.cos(a) * 17, 0, math.sin(a) * 17)
end

function TargetRules.toast(k: number): number
	return R.firstToast + (k - 1) * R.toastEvery
end

function TargetRules.slice(ownerHome: string, k: number, elapsed: number): Vector3?
	local share = (elapsed - TargetRules.toast(k)) / R.toastFlight
	if k < 1 or k > R.slices or share < 0 or share > 1 then
		return nil
	end
	local w = toast[ownerHome]
	return (along(w, share * w.length))
end

Layout.onChange(number)

return TargetRules
