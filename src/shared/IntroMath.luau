--!strict
-- Pure helpers for the intro trailer (Controllers/Intro.luau): easing, the music's beat
-- grid, camera punch / shake / window envelopes and the caption card's pop animation.
-- No Roblox services, so these are easy to reason about and reuse.

local IntroMath = {}

function IntroMath.clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

function IntroMath.lerp(a: number, b: number, x: number): number
	return a + (b - a) * x
end

-- Progress of t through [from, to], 0..1.
function IntroMath.seg(t: number, from: number, to: number): number
	return IntroMath.clamp01((t - from) / math.max(to - from, 1e-6))
end

-- Sine in-out.
function IntroMath.ease(a: number): number
	return -(math.cos(math.pi * IntroMath.clamp01(a)) - 1) / 2
end

-- Cubic in-out: slow start and end, snappy middle.
function IntroMath.easeCubic(a: number): number
	local x = IntroMath.clamp01(a)
	if x < 0.5 then
		return 4 * x * x * x
	end
	local y = -2 * x + 2
	return 1 - y * y * y / 2
end

-- Fast start, soft landing (quick push-ins).
function IntroMath.easeOut(a: number): number
	local x = 1 - IntroMath.clamp01(a)
	return 1 - x * x * x
end

-- Overshoots 1 on the way (the cartoon "boing").
function IntroMath.backOut(a: number, overshoot: number?): number
	local c1 = overshoot or 1.70158
	local c3 = c1 + 1
	local x = IntroMath.clamp01(a) - 1
	return 1 + c3 * x * x * x + c1 * x * x
end

-- A short pulse: rises over the first 12%, then eases back down. 0 outside [at, at + seconds].
function IntroMath.pulse(t: number, at: number, seconds: number): number
	if t < at or t > at + seconds then
		return 0
	end
	local a = (t - at) / math.max(seconds, 1e-6)
	if a < 0.12 then
		return a / 0.12
	end
	local d = (1 - a) / 0.88
	return d * d
end

-- The music grid: beat n (n may be fractional) sits at firstBeat + n * 60 / bpm.
export type Music = { Bpm: number, BeatsPerBar: number, FirstBeat: number }

function IntroMath.onBeat(m: Music, beat: number): number
	return m.FirstBeat + beat * 60 / m.Bpm
end

-- Field of view at t: base plus every punch { beat, degrees, seconds }.
function IntroMath.fov(m: Music, base: number, punches: { { number } }, t: number): number
	local v = base
	for _, p in punches do
		v += p[2] * IntroMath.pulse(t, IntroMath.onBeat(m, p[1]), p[3])
	end
	return math.clamp(v, 30, 110)
end

-- The strongest shake { beat, seconds, radians } still ringing at t (0 when none).
function IntroMath.shake(m: Music, shakes: { { number } }, t: number): number
	local best = 0
	for _, s in shakes do
		local at = IntroMath.onBeat(m, s[1])
		if t >= at and t <= at + s[2] then
			local left = 1 - (t - at) / math.max(s[2], 1e-6)
			best = math.max(best, s[3] * left * left)
		end
	end
	return best
end

-- Envelope of windows { fromBeat, toBeat, strength }: fades in over 15%, holds, fades out over the last 35%.
function IntroMath.window(m: Music, windows: { { number } }, t: number): number
	local best = 0
	for _, w in windows do
		local from, to = IntroMath.onBeat(m, w[1]), IntroMath.onBeat(m, w[2])
		if t >= from and t <= to then
			local a = (t - from) / math.max(to - from, 1e-6)
			local env = math.min(a / 0.15, (1 - a) / 0.35, 1)
			best = math.max(best, w[3] * math.max(env, 0))
		end
	end
	return best
end

export type CardMotion = {
	popSeconds: number,
	slamFrom: number,
	spinDeg: number,
	swayDeg: number,
	swayHz: number,
	breathe: number,
}

-- A caption line `age` seconds after it popped: (scale, extra rotation in degrees). It slams in big and
-- spinning, overshoots into place, then sways and breathes a little.
function IntroMath.cardPose(age: number, m: CardMotion): (number, number)
	if age <= 0 then
		return 0, 0
	end
	local a = age / math.max(m.popSeconds, 1e-6)
	local b = IntroMath.backOut(a)
	local scale = IntroMath.lerp(m.slamFrom, 1, b)
	local rot = m.spinDeg * (1 - b)
	if a >= 1 then
		local since = age - m.popSeconds
		rot += math.sin(since * m.swayHz * math.pi * 2) * m.swayDeg
		scale *= 1 + math.sin(since * m.swayHz * math.pi * 4) * m.breathe
	end
	return scale, rot
end

-- Scale of a card leaving: 1 -> 0 over `seconds`, accelerating.
function IntroMath.cardOut(since: number, seconds: number): number
	local a = IntroMath.clamp01(since / math.max(seconds, 1e-6))
	return 1 - a * a
end

-- A point on a quadratic Bezier (a camera swoop that bows through `mid`).
function IntroMath.bezier(a: Vector3, mid: Vector3, b: Vector3, x: number): Vector3
	local u = 1 - x
	return a * (u * u) + mid * (2 * u * x) + b * (x * x)
end

return IntroMath
