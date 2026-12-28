--!strict
-- Rules of rooms, the match clock and the changing house. Pure, so server, HUD and effects always agree.
--   RoomRules.clock(phase, endsAt, now) -> seconds since play began (0..300), or -1 when not playing
--   RoomRules.events(timetable?) -> this match's { steam, fan, door }: times, sizes, strengths
--   RoomRules.event(kind, t, timetable?) -> on, strength 0..1, warning, seconds until it changes
--   RoomRules.wind(position, t, timetable?) -> studs/s to add to a plane; the client passes it to Flight.step
--   Leave `timetable` out in the game: it is then the one of this match, MatchState.Timetable. Tests pass their own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config.Match)
local Layout = require(script.Parent.Layout)
local Types = require(script.Parent.Types)

export type RoomState = { progress: number, owner: number, quiet: number, lock: number } -- quiet: seconds since the last pass; lock: seconds the other team still has to wait
export type PassResult = { moved: boolean, captured: boolean, darkened: boolean, blocked: boolean }

local RoomRules = {}
local EPS = 1e-6

function RoomRules.sign(team: number): number -- Red pulls to -1, Blue to +1
	return if team == 1 then -1 elseif team == 2 then 1 else 0
end

function RoomRules.new(owner: number): RoomState
	return { progress = RoomRules.sign(owner), owner = owner, quiet = 0, lock = 0 }
end

function RoomRules.pass(r: RoomState, team: number, underdog: boolean): PassResult
	local s = RoomRules.sign(team)
	local before = r.progress
	local step = Config.Capture.step * (if underdog then Config.Comeback.step else 1)
	local after = math.clamp(before + s * step, -1, 1)
	local result = { moved = math.abs(after - before) > EPS, captured = false, darkened = false, blocked = false }
	if r.lock > 0 and r.owner ~= team then
		result.moved = false
		result.blocked = true
		return result
	end
	if not result.moved then
		return result
	end
	r.progress = after
	r.quiet = 0
	if s * after >= 1 - EPS then
		result.captured = r.owner ~= team
		if result.captured then
			r.lock = Config.Capture.lock
		end
		r.owner = team
	elseif r.owner ~= 0 and r.owner ~= team and s * after >= -EPS then
		r.owner = 0
		result.darkened = true
	end
	return result
end

function RoomRules.drift(r: RoomState, dt: number)
	r.quiet += dt
	r.lock = math.max(0, r.lock - dt)
	if r.quiet < Config.Capture.driftDelay then
		return
	end
	local home = RoomRules.sign(r.owner)
	local d = home - r.progress
	local step = Config.Capture.driftRate * dt
	r.progress = if math.abs(d) <= step then home else r.progress + math.sign(d) * step
end

-- Did a plane's path go through this disc, from either side?
function RoomRules.through(from: Vector3, to: Vector3, cf: CFrame, radius: number): boolean
	local centre, axis = cf.Position, cf.LookVector
	local a, b = (from - centre):Dot(axis), (to - centre):Dot(axis)
	if (a > 0) == (b > 0) or a == b then
		return false
	end
	local at = from + (to - from) * (a / (a - b))
	return (at - centre).Magnitude <= radius
end

function RoomRules.crossed(from: Vector3, to: Vector3, switch: Types.Switch): boolean
	return RoomRules.through(from, to, switch.cf, switch.radius + Config.Capture.ringForgive)
end

-- Red's and Blue's room this match
function RoomRules.homes(matchId: number): (string, string)
	local n = matchId - 1
	local pair = Config.Homes[n % #Config.Homes + 1]
	if n // #Config.Homes % 2 == 1 then
		return pair[2], pair[1]
	end
	return pair[1], pair[2]
end

-- Who starts with the third room: the team facing the Hallway, 0 when nobody lives there
function RoomRules.third(redHome: string, blueHome: string): number
	return if redHome == "Hallway" then 2 elseif blueHome == "Hallway" then 1 else 0
end

-- What this match brings. `seed` differs per server. Neither ever comes twice running, and over 27 matches every surprise meets
-- every timetable and every pair of homes.
function RoomRules.variety(matchId: number, seed: number): (string, number) -- surprise, timetable
	local order, tables = Config.Surprises.order, #Config.RoomEvents
	local n = matchId + seed
	return order[(n + n // #order) % #order + 1], (n + n // (#order * tables)) % tables + 1
end

-- The room that turns gold: a dark one, or one the trailing team holds; with neither, any. Points decide who trails, then rooms.
function RoomRules.goldenRoom(owners: { [string]: number }, red: number, blue: number, roll: number): string
	local held = { 0, 0 }
	for _, owner in owners do
		if owner ~= 0 then
			held[owner] += 1
		end
	end
	local behind = if red ~= blue then (if red < blue then 1 else 2) elseif held[1] ~= held[2] then (if held[1] < held[2] then 1 else 2) else 0
	local fair: { string }, all: { string } = {}, {}
	for _, room in Layout.Rooms do
		local owner = owners[room.id] or 0
		table.insert(all, room.id)
		if owner == 0 or owner == behind then
			table.insert(fair, room.id)
		end
	end
	local list = if #fair > 0 then fair else all
	return list[math.clamp(math.ceil(roll * #list), 1, #list)]
end

function RoomRules.underdog(behind: number, already: boolean): boolean
	return behind >= (if already then Config.Comeback.clearGap + EPS else Config.Comeback.gap)
end

function RoomRules.clock(phase: string, endsAt: number, now: number): number
	local P = Config.Phases
	if phase == "Playing" then
		return math.clamp(P.playing - (endsAt - now), 0, P.playing)
	elseif phase == "Finale" then
		return P.playing + math.clamp(P.finale - (endsAt - now), 0, P.finale)
	end
	return -1
end

local RAMP = 0.7 -- seconds to blow up and die down

local matchState: Instance? = nil

function RoomRules.events(timetable: number?)
	local n = timetable
	if not n then
		local state = matchState or ReplicatedStorage:FindFirstChild("MatchState")
		matchState = state
		n = if state then state:GetAttribute("Timetable") :: number? else nil
	end
	return Config.RoomEvents[n or 1] or Config.RoomEvents[1]
end

function RoomRules.event(kind: string, t: number, timetable: number?): (boolean, number, boolean, number)
	local e = (RoomRules.events(timetable) :: any)[kind]
	if not e or t < 0 then
		return false, 0, false, 0
	end
	if t < e.first then
		return false, 0, e.first - t <= e.warning, e.first - t
	end
	local into = (t - e.first) % e.every
	if into < e.length then
		return true, math.clamp(math.min(into, e.length - into) / RAMP, 0, 1), false, e.length - into
	end
	return false, 0, e.every - into <= e.warning, e.every - into
end

local places: { [string]: Vector3 } = {}
local halls: { min: Vector3, max: Vector3, dir: Vector3 } = { min = Vector3.zero, max = Vector3.zero, dir = Vector3.zAxis }
for _, e in Layout.Events do
	places[e.kind] = e.position
	if e.kind == "door" then
		halls = { min = e.min, max = e.max, dir = Vector3.new(e.push.X, 0, e.push.Z).Unit }
	end
end
RoomRules.EventPlace = places

local function rim(distance: number, radius: number): number -- full inside, soft over the last third
	return math.clamp((radius - distance) / (radius / 3), 0, 1)
end

function RoomRules.wind(p: Vector3, t: number, timetable: number?): (Vector3, string?)
	if t < 0 then
		return Vector3.zero, nil
	end
	local E = RoomRules.events(timetable)
	if p.X < -62 then
		local on, power = RoomRules.event("steam", t, timetable)
		local at = places.steam
		if on and at and p.Y > at.Y - 6 and p.Y < E.steam.height then
			local d = math.sqrt((p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2)
			if d < E.steam.radius then
				return Vector3.new(0, E.steam.lift * power * rim(d, E.steam.radius) * math.clamp((E.steam.height - p.Y) / 12, 0, 1), 0), "steam"
			end
		end
	elseif p.X > 62 then
		local on, power = RoomRules.event("fan", t, timetable)
		local at = places.fan
		if on and at and p.Y < at.Y + 4 and p.Y > at.Y - E.fan.height then
			local x, z = p.X - at.X, p.Z - at.Z
			local d = math.sqrt(x * x + z * z)
			if d < E.fan.radius then
				local k = power * rim(d, E.fan.radius)
				local swirl = E.fan.swirl * k * math.min(1, d / 12) / math.max(d, 1) -- calm in the very middle
				local air = Vector3.new(-z * swirl, -E.fan.down * k, x * swirl)
				return air, "fan"
			end
		end
	else
		local on, power = RoomRules.event("door", t, timetable)
		if on and p.Z > halls.min.Z and p.Z < halls.max.Z and p.Y < halls.max.Y then
			local fade = math.clamp((halls.max.Z - p.Z) / 20, 0, 1)
			local push: number = E.door.gust * power * fade
			return Vector3.new(halls.dir.X * push, 0, halls.dir.Z * push), "door"
		end
	end
	return Vector3.zero, nil
end

-- Touching the turning blades of the ceiling fan
function RoomRules.blades(p: Vector3, t: number, radius: number, timetable: number?): boolean
	local at = places.fan
	local E = RoomRules.events(timetable).fan
	if not at or math.abs(p.Y - at.Y) > E.bladeHeight / 2 + radius then
		return false
	end
	local on = RoomRules.event("fan", t, timetable)
	return on and (p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2 < (E.bladeRadius + radius) ^ 2
end

function RoomRules.roomAt(p: Vector3): string? -- doorways belong to the nearer room
	local best, bestD = nil :: string?, 6
	for _, r in Layout.Rooms do
		local d = RoomRules.distance(r, p)
		if d <= bestD and (d < bestD or not best) then
			best, bestD = r.id, d
		end
	end
	return best
end

function RoomRules.distance(r: Types.Room, p: Vector3): number -- studs to the room's box, 0 inside
	local c = Vector3.new(math.clamp(p.X, r.min.X, r.max.X), math.clamp(p.Y, r.min.Y, r.max.Y), math.clamp(p.Z, r.min.Z, r.max.Z))
	return (p - c).Magnitude
end

-- Which room a team launches from: the nearest it lights, else home.
function RoomRules.launchRoom(team: number, from: Vector3?, owners: { [string]: number }, home: string): string
	local best, bestD = home, math.huge
	local at = from
	if not at then
		return home
	end
	for _, r in Layout.Rooms do
		if owners[r.id] == team then
			local d = RoomRules.distance(r, at)
			if d < bestD then
				best, bestD = r.id, d
			end
		end
	end
	return best
end

-- A launch shelf in `room` with no enemy near; `used` scores how recently each was taken (higher = avoid).
-- `beside`: a friend just launched from there, so take the free shelf closest to it.
function RoomRules.shelf(room: string, enemies: { Vector3 }, roll: number, used: { [number]: number }?, beside: Vector3?): number
	local clear: { number } = {}
	local far, farD = 1, -math.huge
	for i, s in Layout.Shelves do
		if s.room == room then
			local near = math.huge
			for _, e in enemies do
				near = math.min(near, (e - s.cf.Position).Magnitude)
			end
			local busy = if used then used[i] or 0 else 0
			if near >= Config.Respawn.enemyClear and busy <= 0 then
				table.insert(clear, i)
			end
			local score = math.min(near, 1000) - busy * 40
			if score > farD then
				far, farD = i, score
			end
		end
	end
	if beside and #clear > 0 then
		local at = beside
		table.sort(clear, function(a, b)
			return (Layout.Shelves[a].cf.Position - at).Magnitude < (Layout.Shelves[b].cf.Position - at).Magnitude
		end)
		return clear[1]
	end
	if #clear > 0 then
		return clear[math.clamp(math.ceil(roll * #clear), 1, #clear)]
	end
	return far
end

return RoomRules
