--!strict
-- The toy train's way round the house, by distance along Layout.Track. The same on client and server.
--   TrainPath.sample(ServerTimeNow - Train.StartedAt) -> CFrames at rail height for TrainModel.place: engine, coach1,
--       coach2, prize (the wagon carrying the firework), and `done` when the run is over
--   TrainPath.prize(elapsed) -> the point to fly through
local Config = require(script.Parent.Config.Match)
local Layout = require(script.Parent.Layout)

export type Sample = { engine: CFrame, coach1: CFrame, coach2: CFrame, prize: CFrame, done: boolean }

local TrainPath = {}

-- Studs each car rides behind the engine: the same numbers as TrainModel.Offsets
TrainPath.Offsets = { coach1 = 13.3, coach2 = 26.7, prize = 38.8 }
local LAST = TrainPath.Offsets.prize

local points: { Vector3 } = {}
local sums: { number } = {}
local total = 0
TrainPath.length = 0 -- 0 on a map without a train: do not ask for points there
TrainPath.duration = 0 -- seconds of one run
Layout.onChange(function()
	points, total = Layout.Track, 0
	table.clear(sums)
	for i, p in points do
		sums[i] = total
		local q = points[i % #points + 1]
		if i < #points or Layout.TrackClosed then
			total += (q - p).Magnitude
		end
	end
	TrainPath.length = total
	TrainPath.duration = math.max(0, total - LAST) / Config.Train.speed
end)

local function position(d: number): Vector3
	if #points == 0 then
		return Vector3.zero
	end
	d = if Layout.TrackClosed then d % total else math.clamp(d, 0, total - 1e-3)
	local lo, hi = 1, #points
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if sums[mid] <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = points[lo], points[lo % #points + 1]
	local span = b - a
	return a + span * ((d - sums[lo]) / math.max(span.Magnitude, 1e-6))
end

-- Rail-top height, looking along the way it drives. Faces the chord of a wagon, so it swings smoothly through bends.
function TrainPath.at(distance: number): CFrame
	local back, front = position(distance - 4), position(distance + 4)
	if (front - back).Magnitude < 1e-3 then
		front = back + Vector3.zAxis
	end
	local at = position(distance)
	return CFrame.lookAt(at, at + (front - back))
end

function TrainPath.prize(elapsed: number): Vector3
	return position(math.max(0, elapsed) * Config.Train.speed) + Vector3.new(0, Config.Train.prizeHeight, 0)
end

function TrainPath.sample(elapsed: number): Sample
	local d = LAST + math.max(0, elapsed) * Config.Train.speed -- starts with the whole train on the track
	return {
		engine = TrainPath.at(d),
		coach1 = TrainPath.at(d - TrainPath.Offsets.coach1),
		coach2 = TrainPath.at(d - TrainPath.Offsets.coach2),
		prize = TrainPath.at(d - LAST),
		done = elapsed >= TrainPath.duration,
	}
end

return TrainPath
