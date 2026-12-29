--!strict
-- Rules of rooms, launches and the match clock. Pure, so server, HUD and effects always agree.
--   RoomRules.clock(phase, endsAt, now) -> seconds since play began, or -1 when not playing
--   RoomRules.homes(matchId) -> Red's and Blue's room      RoomRules.side(room) -> -1 or 1: its end of the Hallway
--   RoomRules.shelf(...) -> where to launch      RoomRules.roomAt(position)
--   RoomRules.events(timetable?), .event(kind, t, timetable?): when kettle, fan and front door do their show. Decoration only: nothing
--     pushes or hurts a plane any more, and RoomRules.wind is always zero.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config.Match)
local Layout = require(script.Parent.Layout)
local Types = require(script.Parent.Types)

local RoomRules = {}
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

-- Red's and Blue's room this match
function RoomRules.homes(matchId: number): (string, string)
	local n = matchId - 1
	local pair = Config.Homes[n % #Config.Homes + 1]
	if n // #Config.Homes % 2 == 1 then
		return pair[2], pair[1]
	end
	return pair[1], pair[2]
end

-- Which end of the Hallway a home is at, as the sign of x
function RoomRules.side(home: string): number
	for _, r in Layout.Rooms do
		if r.id == home then
			return math.sign(r.min.X + r.max.X)
		end
	end
	return 0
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
Layout.onChange(function()
	table.clear(places)
	for _, e in Layout.Events do
		places[e.kind] = e.position
	end
end)
RoomRules.EventPlace = places

function RoomRules.wind(_position: Vector3, _t: number, _timetable: number?): (Vector3, string?)
	return Vector3.zero, nil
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

-- A launch shelf in `room` with no enemy near; `used` scores how recently each was taken (higher = avoid).
-- `beside`: a friend just launched from there, so take the free shelf closest to it. `side`: only shelves at this end of the room
-- (sign of x) or in its middle.
function RoomRules.shelf(room: string, enemies: { Vector3 }, roll: number, used: { [number]: number }?, beside: Vector3?, side: number?): number
	local clear: { number } = {}
	local far, farD = 1, -math.huge
	for i, s in Layout.Shelves do
		if s.room == room and (not side or s.cf.Position.X * side >= 0) then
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
