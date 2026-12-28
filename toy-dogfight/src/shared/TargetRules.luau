--!strict
-- Things that are not planes but can be shot: bases, toys, smashables, later job things. Pure and the same on both sides (docs/MISSIONS.md 11).
--   TargetRules.list, .byNumber[n]: 101 Red base, 102 Blue base, 110+i Layout.Toys, 140+i Layout.Smash
--   Bases swap rooms every match, so 101 and 102 MOVE: TargetRules.follow(matchState) once at start-up keeps them right on RedHome.
--     (Or TargetRules.homes(redHome) by hand.) Read `target.position` when you need it, never copy it for the next match.
--   TargetRules.team(target, redHome) -> 0 nobody's, 1, 2      TargetRules.at(target, serverTime) -> its centre; lanes run there and back
--   TargetRules.aim(target, serverTime) -> the point to shoot at, for LOCK, missiles and robots
--   TargetRules.sweep(target, from, to, radius, time) -> 0..1 along the way, nil = missed. A box when `half` is set, else a ball
--   TargetRules.distance(target, point, time) -> studs to its surface, 0 inside
--   TargetRules.sees(target, from, time) -> nothing in the way; its own solid parts (forts, big props) do not count
--   TargetRules.power(batteries) -> POWER 1..5, batteries into the next step (a full bar at the top)
--   TargetRules.baseHealth(seats) -> the sum of Base.seat over twelve "person" | "rookie" | "regular" | "sharp", before tuning
--   TargetRules.spot(team) -> that team's Layout.Bases entry now
--   Stage 2: TargetRules.bomber, .boat, .slice return nil until then
local Ballistics = require(script.Parent.Ballistics)
local Collide = require(script.Parent.Collide)
local Config = require(script.Parent.Config.Missions)
local Layout = require(script.Parent.Layout)
local Types = require(script.Parent.Types)

type Target = Types.Target

local TargetRules = {}
TargetRules.list = {} :: { Target }
TargetRules.byNumber = {} :: { [number]: Target }
TargetRules.BASE, TargetRules.TOY, TargetRules.SMASH, TargetRules.JOB = 100, 110, 140, 200 -- first free number of each block

TargetRules.SKIN = 2 -- studs: a shot that ends on a wall this close to a thing has hit the thing

local Bases = Layout.Bases
local bases: { Target } = {}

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
end

for team = 1, 2 do
	local target: Target = {
		n = 0,
		id = if team == 1 then "RedBase" else "BlueBase",
		group = "base",
		kind = "base",
		room = "",
		position = Vector3.zero,
		radius = 0,
	}
	bases[team] = target
	add(target, TargetRules.BASE + team)
end
TargetRules.homes(Bases[1].room)
for i, target in Layout.Toys do
	add(target, TargetRules.TOY + i)
end
for i, target in Layout.Smash do
	add(target, TargetRules.SMASH + i)
end

function TargetRules.team(target: Target, redHome: string): number
	if target.group == "smash" or target.group == "job" then
		return 0
	elseif target.group == "toy" and not Config.Toys[target.kind].guard then
		return 0
	end
	return if target.room == redHome then 1 else 2
end

function TargetRules.at(target: Target, time: number): Vector3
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
	return Ballistics.sweep(from, to, at, at, radius + target.radius)
end

function TargetRules.distance(target: Target, point: Vector3, time: number): number
	local d = point - TargetRules.at(target, time)
	local half = target.half
	if half then
		return Vector3.new(math.max(math.abs(d.X) - half.X, 0), math.max(math.abs(d.Y) - half.Y, 0), math.max(math.abs(d.Z) - half.Z, 0)).Magnitude
	end
	return math.max(0, d.Magnitude - target.radius)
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
	local sum = 0
	for _, kind in seats do
		sum += Config.Base.seat[kind]
	end
	return sum
end

-- Jobs: stage 2
function TargetRules.bomber(_ownerHome: string, _elapsed: number): CFrame?
	return nil
end

function TargetRules.boat(_i: number, _elapsed: number): Vector3?
	return nil
end

function TargetRules.slice(_ownerHome: string, _k: number, _elapsed: number): Vector3?
	return nil
end

return TargetRules
