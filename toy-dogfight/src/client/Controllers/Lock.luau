--!strict
-- The LOCK button. In range of an enemy in front of you it holds on to them (planes first, but also toys, their base and job
-- things: Config.Missions.Controls): your shots and missiles go for them and the nose
-- leans after them, until you press it again, lose sight of them, they barrel roll, or one of you goes down. You still fly and pull the trigger.
-- MISSILE with nobody locked takes the best one in front first, so it flies as a locked missile.
--   Lock.slot: number            who is locked, 0 = nobody. 1-12 a plane, above that a target number (TargetRules)
--   Lock.since: number           server time it began
--   Lock.ready(): number         who the button would lock now, 0 = nobody in range
--   Lock.press()                 lock; again: the next enemy in front, or let go once you have been through them all
--   Lock.target(): Target?       the locked enemy, as Shots.targets() has them
--   Lock.sight(): Target?        the same for bullets: they swing across a plane, less the nearer the nose is (LockOn.sway)
--   Lock.near(): boolean         in range, in sight and close to the nose: the AutoFire setting may shoot
--   Lock.steer(): number         how hard the nose leans after them. Not at all while they have the air brake out and you
--                                come in fast: slow down with them, or you fly past
--   Lock.clear(): boolean        near enough to the nose for a missile to home
-- Pilot calls Lock.step(state, dt) once a frame, before it steers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Flight = require(Shared.Flight)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)
local UiKit = require(script.Parent.Parent.UiKit)

local L = Combat.LockOn
local Brake = require(Shared.Config.Flight).AirBrake
local C = Missions.Controls
local PELLET = Combat.Weapons[Combat.Primary].speed
local LOOK = 0.1 -- seconds between looks for somebody to lock

local Lock = {}
Lock.slot = 0
Lock.since = 0
Lock.waiting = false -- a missile is held until the nose comes round (set by Shots)

local ctx: { [string]: any } = {}
local found = 0
local sinceLook = 0
local lost = 0 -- 0 to 1: how far it has slipped. A wall in the way is quicker (wallTime) than range or angle (keepTime)
local viewed, viewedAt, viewing = 0, 0, 0 -- seconds the locked plane has been in view the way the server counts it, last seen, which slot
local flying: Types.FlightState? = nil
local clock = 0
local sight: Ballistics.Target = { position = Vector3.zero, velocity = Vector3.zero }
local tried: { [number]: boolean } = {} -- held during this run of presses
local pressedAt = 0

local function choose(s: Types.FlightState, except: { [number]: boolean }?): number
	local look = Flight.look(s)
	local best, score = 0, math.huge
	local function consider(t: any, group: string)
		local d = t.position - s.position
		local far = d.Magnitude
		if not (except and except[t.slot]) and far <= L.range and far > math.max(1, C.lockLetGo[group] or 0) then
			local angle = Ballistics.angle(look, d)
			local shut = group == "op" and ctx.Things.shut(t.slot)
			local points = far + angle * 2.5 + C.lockRank[group] + (if shut then C.lockShut else 0) -- near beats dead ahead, but not by much
			if angle <= L.cone and points < score and not Collide.blocked(s.position, t.position) then
				best, score = t.slot, points
			end
		end
	end
	for _, t in ctx.Shots.targets() do
		if not ctx.RemotePlanes.rolling(t.slot) then
			consider(t, if ctx.Things.carrying(t.slot) then "job" else "plane")
		end
	end
	for _, t in ctx.Things.targets() do
		if C.lockRank[t.group] then -- never smashables
			consider(t, t.group)
		end
	end
	return best
end

-- How far a LOCK has slipped after `dt` more seconds like this: 0 = holds, 1 = lets go. Threat asks the same for the enemy's
function Lock.slip(from: number, dt: number, position: Vector3, look: Vector3, target: Vector3): number
	local d = target - position
	if d.Magnitude > L.range * L.keepRange or Ballistics.angle(look, d) > L.keepCone then
		return math.min(1, from + dt / L.keepTime)
	elseif Collide.blocked(position, target) then
		return math.min(1, from + dt / L.wallTime)
	end
	return 0
end

function Lock.release()
	Lock.slot, lost = 0, 0
end

function Lock.ready(): number
	return if Lock.slot == 0 then found else 0
end

function Lock.target(): Ballistics.Target?
	if Lock.slot > MatchConfig.Seats then
		return ctx.Things.aim(Lock.slot)
	elseif Lock.slot ~= 0 then
		for _, t in ctx.Shots.targets() do
			if t.slot == Lock.slot then
				return t
			end
		end
	end
	return nil
end

local function shaken(): boolean -- they have the air brake out and you come in too fast
	local s = flying
	if s and Lock.slot <= MatchConfig.Seats and ctx.RemotePlanes.braking(Lock.slot) then
		local cf: CFrame?, speed: number = ctx.RemotePlanes.pose(Lock.slot)
		return cf ~= nil and s.speed > speed + Brake.matched
	end
	return false
end

function Lock.sight(): Ballistics.Target?
	local s, t = flying, Lock.target()
	if not s or not t or Lock.slot > MatchConfig.Seats then
		return t
	end
	local look, d = Flight.look(s), t.position - s.position
	local lead = Ballistics.lead(s.position, t.position, t.velocity, PELLET) - s.position
	local near = if shaken() then 1 else math.clamp(Ballistics.angle(look, lead) / L.swayNose, L.swayLeast, 1)
	local reach = math.tan(math.rad(L.sway * near)) * math.min(d.Magnitude, L.swayRange)
	local phase = clock * 2 * math.pi / L.swayTime
	local side = look:Cross(Vector3.yAxis)
	side = if side.Magnitude < 0.01 then Vector3.xAxis else side.Unit
	sight.position = t.position + side * (reach * math.sin(phase)) + Vector3.yAxis * (reach * 0.3 * math.sin(phase * 1.7))
	sight.velocity, sight.radius, sight.slot = t.velocity, t.radius, t.slot
	return sight
end

function Lock.clear(): boolean
	local s, t = flying, Lock.target()
	if not s or not t or not Ballistics.lockable(s.position, Flight.look(s), t.position, L.missileSlack) then
		return false
	end
	-- the server wants to have seen you on them for a moment, or the missile would fly straight
	if Lock.slot <= MatchConfig.Seats and (viewing ~= Lock.slot or viewed < Combat.Lock.time * 0.6 + 0.2) then
		return false
	end
	-- the server looks at the middle of a thing, not at its near side
	local thing = if Lock.slot > MatchConfig.Seats then TargetRules.byNumber[Lock.slot] else nil
	return thing == nil or TargetRules.sees(thing, s.position, workspace:GetServerTimeNow())
end

function Lock.steer(): number
	return if shaken() then Brake.lockSteer else L.steer
end

function Lock.near(): boolean
	local s, t = flying, Lock.target()
	if not s or not t or lost > 0 or (t.position - s.position).Magnitude > C.autoFireRange then
		return false
	end
	local lead = Ballistics.lead(s.position, t.position, t.velocity, PELLET) - s.position
	return Ballistics.angle(Flight.look(s), lead) <= C.autoFireCone
end

local function take(n: number)
	Lock.slot, Lock.since, lost = n, UiKit.now(), 0
	UiKit.sound("Notice")
	ctx.Haptics.pulse("light")
end

function Lock.press()
	local s = flying
	if not s then
		return
	end
	local now = UiKit.now()
	if Lock.slot == 0 or now - pressedAt > L.cycle then
		table.clear(tried)
	end
	pressedAt = now
	if Lock.slot ~= 0 then
		tried[Lock.slot] = true
	end
	local next = choose(s, tried)
	if next == 0 then
		UiKit.sound("UiClose")
		Lock.release()
		return
	end
	take(next)
end

local function holding(): boolean -- a missile to send
	local slot = UiKit.slot(ctx.Pilot.slot)
	return slot ~= nil and ctx.Shots.homes(slot:GetAttribute("Special")) and (tonumber(slot:GetAttribute("SpecialAmmo")) or 0) > 0
end

function Lock.step(s: Types.FlightState?, dt: number)
	flying = s
	if not s then
		found = 0
		Lock.release()
		return
	end
	if ctx.Input.takeLock() then
		Lock.press()
	end
	if Lock.slot == 0 and ctx.Input.specialWaiting() and holding() then
		local best = choose(s)
		if best ~= 0 then
			take(best) -- Shots keeps the missile until the nose is round (LockOn.missileWait)
		end
	end
	if Lock.slot ~= 0 and ctx.RemotePlanes.rolling(Lock.slot) then
		Lock.release() -- a barrel roll shakes it off
	end
	if Lock.slot > MatchConfig.Seats then -- too close to a toy or a base: you fly on, not into it
		local t: any = Lock.target()
		if not t or (t.position - s.position).Magnitude < (C.lockLetGo[t.group] or 0) then
			Lock.release()
		end
	end
	clock += dt
	sinceLook += dt
	if sinceLook < LOOK then
		return
	end
	local gone = sinceLook
	sinceLook = 0
	found = if Lock.slot == 0 then choose(s) else 0
	if Lock.slot == 0 then
		return
	end
	local t = Lock.target()
	if not t then -- down, or fresh off a shelf
		Lock.release()
		return
	end
	local now = workspace:GetServerTimeNow()
	if viewing ~= Lock.slot or now - viewedAt > Combat.Lock.keep then
		viewing, viewed, viewedAt = Lock.slot, 0, now
	end
	if Ballistics.lockable(s.position, Flight.look(s), t.position, L.serverWatch) then
		viewed, viewedAt = viewed + gone, now
	end
	lost = Lock.slip(lost, gone, s.position, Flight.look(s), t.position)
	if lost >= 1 then
		Lock.release()
	end
end

function Lock.init(context: { [string]: any })
	ctx = context
end

function Lock.start(_: any) end

return Lock
