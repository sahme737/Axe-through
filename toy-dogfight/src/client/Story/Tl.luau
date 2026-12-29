--!strict
-- Time for the cutscenes: everything is worked out from the clock of the scene, nothing remembers.
local Tl = {}

function Tl.smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- 0 before `a`, 1 after `b`
function Tl.span(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

function Tl.ease(t: number, a: number, b: number): number
	return Tl.smooth((t - a) / (b - a))
end

function Tl.mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- a little life in what stands still
function Tl.breath(t: number, seed: number): number
	return math.sin(t * 1.7 + seed) * 0.6 + math.sin(t * 2.9 + seed * 2.3) * 0.4
end

local ZERO: { [string]: any } = {}
local function between(a: any, b: any, k: number, none: any): any
	if typeof(a) == "Vector3" or typeof(b) == "Vector3" then
		local from: Vector3, to: Vector3 = a or Vector3.zero, b or Vector3.zero
		return from:Lerp(to, k)
	elseif type(a or b) == "number" then
		return Tl.mix(a or none, b or none, k)
	end
	return a or b
end
-- What a joint does when a pose does not name it
local REST: { [string]: number } = { drop = 0, elbowL = 12, elbowR = 12, kneeL = 0, kneeR = 0, swing = 0.45 }

-- Poses with their times, eased from one to the next: { {0, a}, {1.2, b} }. A pose is reached at its time, moving for up to `glide` s
function Tl.pose(t: number, keys: { { any } }, glide: number?): any
	local now, nextKey = keys[1], nil :: any
	for i, key in keys do
		if t >= key[1] - (glide or 0.5) then
			now, nextKey = keys[math.max(i - 1, 1)], key
		end
	end
	if not nextKey then
		return now[2]
	end
	local k = Tl.smooth((t - nextKey[1] + (glide or 0.5)) / (glide or 0.5))
	local a, b, out = now[2] or ZERO, nextKey[2] or ZERO, {}
	for name, value in a do
		out[name] = between(value, b[name], k, REST[name] or 0)
	end
	for name, value in b do
		if a[name] == nil then
			out[name] = between(nil, value, k, REST[name] or 0)
		end
	end
	return out
end

-- Something thrown: where it is `s` seconds later
function Tl.throw(from: Vector3, speed: Vector3, pull: number, s: number): Vector3
	return from + speed * s - Vector3.new(0, pull / 2 * s * s, 0)
end

return Tl
