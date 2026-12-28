--!strict
-- The LOCK button. In range of an enemy in front of you it holds on to them: your shots and missiles go for them and the nose
-- leans after them, until you press it again, lose sight of them, or one of you goes down. You still fly and pull the trigger.
--   Lock.slot: number            who is locked, 0 = nobody
--   Lock.since: number           server time it began
--   Lock.ready(): number         who the button would lock now, 0 = nobody in range
--   Lock.press()                 lock; again: the next enemy in front, or let go if there is none
--   Lock.target(): Target?       the locked enemy, as Shots.targets() has them
-- Pilot calls Lock.step(state, dt) once a frame, before it steers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Flight = require(Shared.Flight)
local Types = require(Shared.Types)
local UiKit = require(script.Parent.Parent.UiKit)

local L = Combat.LockOn
local LOOK = 0.1 -- seconds between looks for somebody to lock

local Lock = {}
Lock.slot = 0
Lock.since = 0

local ctx: { [string]: any } = {}
local found = 0
local sinceLook = 0
local lostFor = 0
local flying: Types.FlightState? = nil

local function choose(s: Types.FlightState, except: number): number
	local look = Flight.look(s)
	local best, score = 0, math.huge
	for _, t in ctx.Shots.targets() do
		local d = t.position - s.position
		local far = d.Magnitude
		if t.slot ~= except and far <= L.range and far > 1 then
			local angle = Ballistics.angle(look, d)
			local points = far + angle * 2.5 -- near beats dead ahead, but not by much
			if angle <= L.cone and points < score and not Collide.blocked(s.position, t.position) then
				best, score = t.slot, points
			end
		end
	end
	return best
end

function Lock.release()
	Lock.slot, lostFor = 0, 0
end

function Lock.ready(): number
	return if Lock.slot == 0 then found else 0
end

function Lock.target(): Ballistics.Target?
	if Lock.slot ~= 0 then
		for _, t in ctx.Shots.targets() do
			if t.slot == Lock.slot then
				return t
			end
		end
	end
	return nil
end

function Lock.press()
	local s = flying
	if not s then
		return
	end
	local next = choose(s, Lock.slot)
	if next == 0 then
		UiKit.sound("UiClose")
		Lock.release()
		return
	end
	Lock.slot, Lock.since, lostFor = next, UiKit.now(), 0
	UiKit.sound("Notice")
	ctx.Haptics.pulse("light")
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
	sinceLook += dt
	if sinceLook < LOOK then
		return
	end
	local gone = sinceLook
	sinceLook = 0
	found = if Lock.slot == 0 then choose(s, 0) else 0
	if Lock.slot == 0 then
		return
	end
	local t = Lock.target()
	if not t then -- down, or fresh off a shelf
		Lock.release()
		return
	end
	local d = t.position - s.position
	if d.Magnitude > L.range * L.keepRange or Ballistics.angle(Flight.look(s), d) > L.keepCone or Collide.blocked(s.position, t.position) then
		lostFor += gone
		if lostFor > L.keepTime then
			Lock.release()
		end
	else
		lostFor = 0
	end
end

function Lock.init(context: { [string]: any })
	ctx = context
end

function Lock.start(_: any) end

return Lock
