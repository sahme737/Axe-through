--!strict
-- Cutscene time for the goal celebrations (Config.Cutscene.Moves): slow-motion windows stretch it.
-- Shared so the server's phase length matches what every client plays.
local CutsceneTime = {}

local function num(v: any, fallback: number): number
	return if type(v) == "number" then v else fallback
end

-- playback speed at cutscene time t (1 = real time)
function CutsceneTime.speedAt(move: any, t: number): number
	local speed = 1
	local list = move.SlowMo
	if type(list) ~= "table" then
		return 1
	end
	for _, w in list do
		local width = num(w.Width, 0.5)
		local d = math.abs(t - num(w.At, 0))
		if d < width then
			local k = 0.5 * (1 + math.cos(math.pi * d / width))
			speed = math.min(speed, 1 - (1 - math.max(0.05, num(w.Speed, 0.35))) * k)
		end
	end
	return speed
end

-- real seconds the whole move takes to play
function CutsceneTime.realLength(move: any): number
	local length = num(move.Length, 5)
	local ct, real = 0, 0
	local dt = 1 / 60
	while ct < length and real < length * 4 do
		ct += dt * CutsceneTime.speedAt(move, ct)
		real += dt
	end
	return real
end

return CutsceneTime
