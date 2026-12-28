--!nocheck
-- Position buffers: what goes in comes out, small, and rubbish is refused.
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local V, CF = h.env.Vector3, h.env.CFrame
local S = h.require("Shared/Snapshot")
local Flight = h.require("Shared/Flight")
local random = h.env.Random.new(9)

local function turned(a, b) -- degrees between two orientations
	return math.deg(math.max(math.acos(math.clamp(a.LookVector:Dot(b.LookVector), -1, 1)), math.acos(math.clamp(a.UpVector:Dot(b.UpVector), -1, 1))))
end
local states, poses = {}, {}
for n = 1, 12 do
	local s = Flight.new(CF.new(random:NextNumber(-344, 384), random:NextNumber(0, 120), random:NextNumber(-150, 150)), random:NextNumber(30, 140))
	s.yaw, s.pitch, s.bank = random:NextNumber(-3.14, 3.14), random:NextNumber(-1.1, 1.1), random:NextNumber(-1, 1)
	if n % 3 == 0 then
		s.rollTime, s.rollDir = random:NextNumber(0.05, 0.5), if n % 2 == 0 then 1 else -1
	end
	s.boosting = n % 2 == 0
	states[n] = s
	poses[n] = { slot = n, position = s.position, yaw = s.yaw, pitch = s.pitch, lean = Flight.lean(s), speed = s.speed, boosting = s.boosting, rolling = s.rollTime > 0, firing = n % 4 == 0, braking = n % 3 == 0 }

	local own = S.unpackOwn(S.packOwn(s, 1767000000.123, { crash = 61.2, active = false, firing = true, braking = true }))
	assert(own and own.time == 1767000000.123 and own.crash == 62 and own.active == false and own.firing and own.braking, "own")
	assert((own.position - s.position).Magnitude < 0.02 and math.abs(own.speed - s.speed) <= 0.5, "own position")
	assert(turned(S.cframe(own), Flight.cframe(s)) < 0.1, "own rotation")
end
local b = S.packAll(1767000001.5, poses)
assert(buffer.len(b) <= 900, "budget")
local time, list = S.unpackAll(b)
assert(time == 1767000001.5 and #list == 12, "all")
for i, p in list do
	local q = poses[i]
	assert(p.slot == q.slot and p.boosting == q.boosting and p.rolling == q.rolling and p.firing == q.firing and p.braking == q.braking, "flags")
	assert((p.position - q.position).Magnitude < 0.02 and turned(S.cframe(p), S.cframe(q)) < 0.1, "pose")
end
-- the short way round between two headings either side of south
local a, c = table.clone(list[1]), table.clone(list[1])
a.yaw, c.yaw, a.lean, c.lean, a.pitch, c.pitch = math.rad(175), math.rad(-175), 0, 0, 0, 0
assert(turned(S.lerp(a, c, 0.5), CF.new(a.position) * CF.Angles(0, math.pi, 0)) < 0.1, "short way")

for _, bad in { 5, "x", buffer.create(0), buffer.create(23), buffer.create(25), {}, true } do
	assert(S.unpackOwn(bad) == nil and S.unpackAll(bad) == nil, "rubbish refused")
end
assert(S.unpackOwn(nil) == nil)
local nan = S.packOwn(states[1], 0 / 0)
assert(S.unpackOwn(nan) == nil and S.unpackOwn(S.packOwn(states[1], math.huge)) == nil, "time must be a number")
print(`snapshot ok: {S.OWN_SIZE} bytes up, {buffer.len(b)} bytes down for 12 planes`)
