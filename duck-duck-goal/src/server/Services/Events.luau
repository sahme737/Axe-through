--!strict
-- Timed events: the Golden Ball windows and the arena mood pick. The schedule is worked out from
-- os.time() in UTC only, so every server agrees (Config.GoldenBall):
--   every EveryHours hours on the hour for WindowMinutes, plus Golden Hour on the weekend.
-- Publishes Match attributes GoldenLive (bool), GoldenNext (unix time the next window starts, or
-- the current one's start while live) and GoldenEnd (unix time the current/next window ends), so the
-- Home chip can count down with workspace:GetServerTimeNow().
--
-- API:
--   Events.isGolden(t?) -> boolean        is unix time t (default now) inside a window?
--   Events.window(t?) -> (start, finish)  the window containing t, or the next one
--   Events.pickMood(golden) -> string     a weighted Day/Sunset/Night pick (golden forces Sunset)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local G = Config.GoldenBall
local HOUR = 3600
local DAY = 86400

local Events = {}

local rng = Random.new()

-- The regular window containing t, or the next one: (start, finish)
local function regular(t: number): (number, number)
	local period = G.EveryHours * HOUR
	local start = t - t % period
	local finish = start + G.WindowMinutes * 60
	if t >= finish then
		start += period
		finish = start + G.WindowMinutes * 60
	end
	return start, finish
end

-- The Golden Hour window containing t, or the next one within a week: (start, finish)
local function goldenHour(t: number): (number, number)
	local dayStart = t - t % DAY
	for d = 0, 7 do
		local day = dayStart + d * DAY
		local wday = (os.date("!*t", day) :: any).wday
		if table.find(G.GoldenHour.Days, wday) then
			local s = day + G.GoldenHour.StartHour * HOUR
			local f = day + G.GoldenHour.EndHour * HOUR
			if t < f then
				return s, f
			end
		end
	end
	return math.huge, math.huge
end

function Events.window(at: number?): (number, number)
	local t = at or os.time()
	local s1, f1 = regular(t)
	local s2, f2 = goldenHour(t)
	-- whichever is live or comes first; overlapping windows merge
	if s2 < s1 or (s2 <= t and t < f2) then
		if s1 <= f2 and f1 > f2 then
			return s2, f1
		end
		return s2, f2
	end
	if s2 <= f1 and f2 > f1 then
		return s1, f2
	end
	return s1, f1
end

function Events.isGolden(at: number?): boolean
	local t = at or os.time()
	local s, f = Events.window(t)
	return s <= t and t < f
end

function Events.pickMood(golden: boolean): string
	if golden then
		return G.GoldenMood
	end
	local total = 0
	for _, w in G.MoodWeights do
		total += w
	end
	local roll = rng:NextNumber() * total
	local last = "Day"
	-- fixed order so the pick doesn't depend on table iteration order
	for _, name in { "Day", "Sunset", "Night" } do
		local w = G.MoodWeights[name] or 0
		if w > 0 then
			last = name
			roll -= w
			if roll <= 0 then
				return name
			end
		end
	end
	return last
end

function Events.start()
	local state = ReplicatedStorage:WaitForChild("Match") :: Configuration
	task.spawn(function()
		while true do
			local now = os.time()
			local s, f = Events.window(now)
			state:SetAttribute("GoldenLive", s <= now and now < f)
			state:SetAttribute("GoldenNext", s)
			state:SetAttribute("GoldenEnd", f)
			task.wait(G.PublishEvery)
		end
	end)
end

return Events
