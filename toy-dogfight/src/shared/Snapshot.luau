--!strict
-- Plane positions as small buffers. 14 bytes a plane: twelve planes are 177 bytes.
--   packOwn(state, time, info?)  client -> server. time = workspace:GetServerTimeNow().
--       info.crash = contact.speed of the hardest Flight contact since the last packet (0 or nil: none)
--       info.braking = the air brake is out (Input.braking()); only for show
--       info.active = the pilot gave any input since the last packet (nil counts as yes)
--   unpackOwn(buffer) -> Own? (nil: malformed)
--   packAll(time, poses) / unpackAll(buffer) -> time?, poses      server -> every client
--   cframe(pose), lerp(a, b, t) -> CFrame: drawing between two snapshots, lean and rolls take the short way
local Flight = require(script.Parent.Flight)
local Types = require(script.Parent.Types)

export type Pose = {
	slot: number,
	position: Vector3,
	yaw: number,
	pitch: number,
	lean: number, -- bank and barrel roll together
	speed: number,
	boosting: boolean,
	rolling: boolean,
	firing: boolean,
	braking: boolean?, -- the air brake is out (nil when packing: no)
}
export type Own = Pose & { time: number, crash: number, active: boolean }
export type Info = { firing: boolean?, braking: boolean?, crash: number?, active: boolean? }

local Snapshot = {}

local SPACE = 80 -- steps per stud: 0.0125 studs, +/- 409 studs
local TAU = 2 * math.pi
local STRIDE = 14
Snapshot.OWN_SIZE = 8 + STRIDE + 2
Snapshot.HEAD = 9
Snapshot.STRIDE = STRIDE

local function i16(n: number): number
	return math.clamp(math.round(n), -32768, 32767)
end

local function writePose(b: buffer, at: number, slot: number, p: Vector3, yaw: number, pitch: number, lean: number, speed: number, flags: number)
	buffer.writeu8(b, at, slot % 16 + flags * 16)
	buffer.writei16(b, at + 1, i16(p.X * SPACE))
	buffer.writei16(b, at + 3, i16(p.Y * SPACE))
	buffer.writei16(b, at + 5, i16(p.Z * SPACE))
	buffer.writeu16(b, at + 7, math.round(yaw % TAU / TAU * 65536) % 65536)
	buffer.writei16(b, at + 9, i16(pitch / math.pi * 32767))
	buffer.writeu16(b, at + 11, math.round(lean % TAU / TAU * 65536) % 65536)
	buffer.writeu8(b, at + 13, math.clamp(math.round(speed), 0, 255))
end

local function angle(n: number): number -- 0..65535 to -pi..pi
	local a = n / 65536 * TAU
	return if a > math.pi then a - TAU else a
end

local function readPose(b: buffer, at: number): Pose
	local head = buffer.readu8(b, at)
	local flags = head // 16
	return {
		slot = head % 16,
		position = Vector3.new(buffer.readi16(b, at + 1) / SPACE, buffer.readi16(b, at + 3) / SPACE, buffer.readi16(b, at + 5) / SPACE),
		yaw = angle(buffer.readu16(b, at + 7)),
		pitch = buffer.readi16(b, at + 9) / 32767 * math.pi,
		lean = angle(buffer.readu16(b, at + 11)),
		speed = buffer.readu8(b, at + 13),
		boosting = flags % 2 == 1,
		rolling = flags // 2 % 2 == 1,
		firing = flags // 4 % 2 == 1,
		braking = flags // 8 % 2 == 1,
	}
end

local function flagsOf(boosting: boolean, rolling: boolean, firing: boolean, braking: boolean): number
	return (if boosting then 1 else 0) + (if rolling then 2 else 0) + (if firing then 4 else 0) + (if braking then 8 else 0)
end

function Snapshot.packOwn(state: Types.FlightState, time: number, info: Info?): buffer
	local b = buffer.create(Snapshot.OWN_SIZE)
	local i: Info = info or {}
	buffer.writef64(b, 0, time)
	writePose(b, 8, 0, state.position, state.yaw, state.pitch, Flight.lean(state), state.speed, flagsOf(state.boosting, state.rollTime > 0, i.firing == true, i.braking == true))
	buffer.writeu8(b, 8 + STRIDE, math.clamp(math.ceil(i.crash or 0), 0, 255))
	buffer.writeu8(b, 9 + STRIDE, if i.active == false then 0 else 1)
	return b
end

function Snapshot.unpackOwn(b: any): Own?
	if type(b) ~= "buffer" or buffer.len(b) ~= Snapshot.OWN_SIZE then
		return nil
	end
	local time = buffer.readf64(b, 0)
	if time ~= time or math.abs(time) == math.huge then
		return nil
	end
	local own = readPose(b, 8) :: any
	own.time = time
	own.crash = buffer.readu8(b, 8 + STRIDE)
	own.active = buffer.readu8(b, 9 + STRIDE) ~= 0
	return own
end

function Snapshot.packAll(time: number, poses: { Pose }): buffer
	local b = buffer.create(Snapshot.HEAD + #poses * STRIDE)
	buffer.writef64(b, 0, time)
	buffer.writeu8(b, 8, #poses)
	for i, p in poses do
		writePose(b, Snapshot.HEAD + (i - 1) * STRIDE, p.slot, p.position, p.yaw, p.pitch, p.lean, p.speed, flagsOf(p.boosting, p.rolling, p.firing, p.braking == true))
	end
	return b
end

function Snapshot.unpackAll(b: any): (number?, { Pose })
	if type(b) ~= "buffer" or buffer.len(b) < Snapshot.HEAD then
		return nil, {}
	end
	local count = buffer.readu8(b, 8)
	if buffer.len(b) ~= Snapshot.HEAD + count * STRIDE then
		return nil, {}
	end
	local list: { Pose } = table.create(count) :: any
	for i = 1, count do
		list[i] = readPose(b, Snapshot.HEAD + (i - 1) * STRIDE)
	end
	return buffer.readf64(b, 0), list
end

function Snapshot.cframe(p: Pose): CFrame
	return CFrame.new(p.position) * CFrame.fromEulerAnglesYXZ(p.pitch, p.yaw, -p.lean)
end

local function mix(a: number, b: number, t: number): number
	return a + ((b - a + math.pi) % TAU - math.pi) * t
end

-- t may pass 1 a little to run ahead of the newest snapshot (Config.Flight.Net.extrapolateMax)
function Snapshot.lerp(a: Pose, b: Pose, t: number): CFrame
	return CFrame.new(a.position + (b.position - a.position) * t) * CFrame.fromEulerAnglesYXZ(mix(a.pitch, b.pitch, t), mix(a.yaw, b.yaw, t), -mix(a.lean, b.lean, t))
end

return Snapshot
