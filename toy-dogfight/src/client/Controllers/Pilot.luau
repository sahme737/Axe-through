--!strict
-- Your own plane. Flown here at a fixed 120 steps a second with the server's own flight code, drawn in between steps,
-- told to the server 20 times a second. The server still has the last word: `Correct` puts the plane where it says.
--   Pilot.state: Flight.State?   nil while down or in the menu
--   Pilot.slot: number?, Pilot.team(): number, Pilot.alive(): boolean
--   Pilot.cframe(): CFrame?      as drawn this frame, lean and rolls included
--   Pilot.stats(): PlaneStats, Pilot.clock(): seconds since play began, -1 = not playing
--   Pilot.downBy: number?        who shot you down, while you wait
--   Pilot.over(): boolean        the match has ended and the controls are off; the side that smashed a base flies on
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Flight)
local Flight = require(Shared.Flight)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)
local Snapshot = require(Shared.Snapshot)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

local PELLET = Combat.Weapons[Combat.Primary].speed

local STEP = 1 / 120
local MAX_LAG = 0.25 -- seconds caught up after a hitch; the rest is dropped
local NEAR = 40 -- studs: a correction closer than this is blended, further is a jump
local PARKED: Types.FlightInput = { steer = Vector2.zero, boost = false, roll = 0, brake = false }
local DODGE = 0.3 -- seconds a dodge goes on after the way ahead is clear
local MAX_PITCH = math.rad(Config.Handling.maxPitch)
local LOOK = 0.08 -- seconds between looks ahead
local RETHINK = 0.2 -- seconds between looks for a better side
local WAYS = { Vector2.new(0, 1), Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, -1) }
local GRACE = 1 -- seconds the slot's `Alive` may disagree with what events said

local Pilot = {}
Pilot.state = nil :: Flight.State?
Pilot.slot = nil :: number?
Pilot.downBy = nil :: number?

local ctx: { [string]: any } = {}
local match: Instance
local slots: Instance? = nil
local sendState: UnreliableRemoteEvent
local folder: Instance? = nil -- MatchState.Slots.<mine>
local left = 0 -- time not simulated yet
local before = { position = Vector3.zero, yaw = 0, pitch = 0, lean = 0 }
local nudge = Vector3.zero -- what is left of a small correction
local drawn: CFrame? = nil
local sinceSend, sinceLook = 0, 0
local crash = 0
local changedAt = 0
local clock = 0
local info: Snapshot.Info = { firing = false, crash = 0, active = false }

function Pilot.alive(): boolean
	return Pilot.state ~= nil
end

function Pilot.team(): number
	local n = Pilot.slot
	return if n then (n + 1) % 2 + 1 else 0
end

function Pilot.cframe(): CFrame?
	return drawn
end

function Pilot.stats(): Types.PlaneStats
	local id = folder and folder:GetAttribute("PlaneId")
	return Config.Planes[if type(id) == "string" then id else ""] or Config.Planes[Config.DefaultPlane]
end

function Pilot.clock(): number
	local phase, ends = match:GetAttribute("Phase"), match:GetAttribute("EndsAt")
	if type(phase) ~= "string" or type(ends) ~= "number" then
		return -1
	end
	return RoomRules.clock(phase, ends, workspace:GetServerTimeNow())
end

local koBy = 0 -- the team that smashed a base this match
function Pilot.over(): boolean
	return match:GetAttribute("Phase") == "Results" and not (koBy ~= 0 and koBy == Pilot.team())
end

local function remember(s: Flight.State)
	before.position, before.yaw, before.pitch, before.lean = s.position, s.yaw, s.pitch, Flight.lean(s)
end

local function mix(a: number, b: number, t: number): number
	return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * t
end

local function draw(s: Flight.State)
	local t = math.clamp(left / STEP, 0, 1)
	drawn = CFrame.new(before.position:Lerp(s.position, t) + nudge)
		* CFrame.fromEulerAnglesYXZ(mix(before.pitch, s.pitch, t), mix(before.yaw, s.yaw, t), -mix(before.lean, Flight.lean(s), t))
end

local function ground() -- no plane to fly
	Pilot.state = nil
	drawn = nil
	crash = 0
	nudge = Vector3.zero
end

local function findSlot()
	local me = Players.LocalPlayer.UserId
	local now = folder
	if not now or now:GetAttribute("UserId") ~= me then
		now = nil
		slots = slots or match:FindFirstChild("Slots")
		if slots then
			for _, f in slots:GetChildren() do
				if f:GetAttribute("UserId") == me then
					now = f
					break
				end
			end
		end
	end
	if now == folder then
		return
	end
	local had = folder ~= nil
	folder = now
	Pilot.slot = if now then tonumber(now.Name) else nil
	if not now and had then -- back to the home screen, or a robot took over
		ground()
		Pilot.downBy = nil
		ctx.CameraRig.mode("menu")
	end
end

local function correct(cf: any, speed: any)
	if typeof(cf) ~= "CFrame" or type(speed) ~= "number" then
		return
	end
	findSlot()
	local old, was = Pilot.state, drawn
	local s = Flight.new(cf, speed)
	local jump = not old or not was or (was.Position - cf.Position).Magnitude > NEAR
	if old then
		s.boost, s.rollCooldown = old.boost, old.rollCooldown
		s.ice, s.iceShare, s.iceRest = old.ice, old.iceShare, old.iceRest
	end
	nudge = if jump or not was then Vector3.zero else was.Position - cf.Position
	Pilot.state = s
	Pilot.downBy = nil
	left, crash = 0, 0
	sinceSend = math.huge -- tell the server at once that we are flying again
	changedAt = clock
	remember(s)
	draw(s)
	if jump then
		ctx.Input.park()
		ctx.CameraRig.mode("fly")
		ctx.CameraRig.snap()
	end
end

local ON: { [string]: (any) -> () } = {}

function ON.Spawn(data)
	findSlot()
	local s = Pilot.state
	if s and data.slot == Pilot.slot then
		s.boost, s.rollCooldown = 1, 0
		changedAt = clock
		if not ctx.Input.away() then
			ctx.Input.park()
		end
	end
end

function ON.Down(data)
	local me = Pilot.slot
	if not me then
		return
	elseif data.slot ~= me then
		if data.by == me then -- yours: felt before it is read
			ctx.CameraRig.punch(Config.Camera.punch.degrees, Config.Camera.punch.seconds)
			ctx.Haptics.pulse("strong")
		end
		return
	end
	ctx.Haptics.pulse("strong")
	local at = drawn
	ground()
	changedAt = clock
	Pilot.downBy = if type(data.by) == "number" and data.by ~= 0 and data.by ~= data.slot then data.by else nil
	local pos = if at then at.Position elseif typeof(data.pos) == "Vector3" then data.pos else nil
	ctx.CameraRig.mode("watch", Pilot.downBy, pos)
end

-- The end beat: three seconds on the best pilot, before the cards
-- A base came down: its own side watches it go, the others may fly on through the mess
function ON.BaseDown(data)
	if type(data.team) ~= "number" or not Pilot.slot then
		return
	end
	koBy = 3 - data.team
	if data.team == Pilot.team() then
		local at = TargetRules.byNumber[TargetRules.BASE + data.team].position
		ctx.CameraRig.mode("watch", nil, at)
	end
end

function ON.Phase(data)
	if data.phase ~= "Results" then
		koBy = 0
	end
end

function ON.Results(data)
	if koBy == 0 and data.ko ~= true and Pilot.slot and type(data.mvp) == "number" and data.mvp > 0 then
		ctx.CameraRig.mode("watch", data.mvp)
	end
end

-- A ram throws you; you fly the plane, so you apply it
function ON.Hit(data)
	local s = Pilot.state
	if s and data.slot == Pilot.slot then
		ctx.Haptics.pulse("medium")
	end
	if s and data.slot == Pilot.slot and data.weapon == "ram" and typeof(data.pos) == "Vector3" then
		local away = s.position - data.pos
		Flight.push(s, (if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis) * Combat.Crash.ramKnock)
	end
end

local function look(dt: number) -- what the attributes say, a few times a second
	sinceLook += dt
	if sinceLook < 0.2 then
		return
	end
	sinceLook = 0
	findSlot()
	if folder and Pilot.state and folder:GetAttribute("Alive") == false and clock - changedAt > GRACE then
		ground() -- the `Down` message never came
		ctx.CameraRig.mode("watch")
	end
end

local function send(s: Flight.State, dt: number)
	sinceSend += dt
	local gap = 1 / Config.Net.sendRate
	if sinceSend < gap then
		return
	end
	sinceSend = if sinceSend > gap * 2 then 0 else sinceSend - gap
	info.firing = ctx.Input.firing() or ctx.Input.auto()
	info.crash = crash
	info.active = ctx.Input.takeActive()
	info.braking = ctx.Input.braking()
	crash = 0
	sendState:FireServer(Snapshot.packOwn(s, workspace:GetServerTimeNow(), info))
end

local function on(key: string): boolean
	return not ctx.Settings or ctx.Settings.get(key) ~= false
end

-- What you are nearly pointing at: an enemy's lead point, a job thing, a toy, something to smash or their base. Chosen a few
-- times a second, followed every frame. With the trigger held, planes come first. It stops leaning before you are on top of it.
local EXTRA: { [string]: number } = { carrier = -6, plane = 0, job = 0, op = 0, goal = 0, toy = 3, smash = 5, base = 8 } -- degrees it counts as further off the nose
local STOP: { [string]: number } = { carrier = 8, plane = 8, job = 8, op = 14, goal = 3, toy = 22, smash = 2, base = 40 } -- studs
local GOAL = 320 -- studs
local GOING = -1
local WAY_CONE = 40 -- degrees
local wanted = 0 -- target number, 0 = nothing, GOING = to `goal`
local goal = Vector3.zero
local sinceChoice = 0
local function lineUp(s: Flight.State, dt: number, firing: boolean): Vector3?
	local L = Config.LineUp
	local planes = ctx.Shots.targets()
	sinceChoice += dt
	if sinceChoice >= 0.12 then
		sinceChoice = 0
		wanted = 0
		local look, best = Flight.look(s), math.huge
		local function consider(t: any, group: string)
			local far = (t.position - s.position).Magnitude
			if far <= L.range and far > STOP[group] then
				local angle = Ballistics.angle(look, Ballistics.lead(s.position, t.position, t.velocity, PELLET) - s.position)
				local score = angle + EXTRA[group]
				if angle < L.cone and score < best and not Collide.blocked(s.position, t.position) then
					best, wanted = score, t.slot
				end
			end
		end
		for _, t in planes do
			consider(t, if ctx.Things.carrying(t.slot) then "carrier" else "plane")
		end
		if not (firing and wanted ~= 0) then
			for _, t in ctx.Things.targets() do
				consider(t, t.group)
			end
			local bringing = if Pilot.slot and ctx.Things.carrying(Pilot.slot) then 6 else 0
			for _, at in ctx.Things.goals() do -- the plan, the pilot, or the way home with them
				local to = at - s.position
				local angle = Ballistics.angle(look, to)
				if to.Magnitude > STOP.goal and to.Magnitude < GOAL and angle < L.cone and angle - bringing < best and not Collide.blocked(s.position, at) then
					best, wanted, goal = angle - bringing, GOING, at
				end
			end
		end
	end
	if wanted == 0 then
		-- nothing near: the way to their base, through the doorway instead of into its frame
		local on = if Pilot.team() ~= 0 then ctx.Things.way(TargetRules.BASE + 3 - Pilot.team()) else nil
		if on and Ballistics.angle(Flight.look(s), on - s.position) < WAY_CONE and (on - s.position).Magnitude > STOP.base + 15 then
			return on
		end
		return nil
	elseif wanted == GOING then
		return if (goal - s.position).Magnitude > STOP.goal then goal else nil
	end
	local now: any = if wanted > MatchConfig.Seats then ctx.Things.aim(wanted) else nil
	for _, t in planes do
		if t.slot == wanted then
			now = t
		end
	end
	if not now or (now.position - s.position).Magnitude <= STOP[now.group or "plane"] then
		return nil
	end
	return Ballistics.lead(s.position, now.position, now.velocity, PELLET)
end

-- Hands off the stick (only holding FIRE, or watching something): the plane pulls up or turns away in time by itself.
-- It waits as long as the turn allows, so there is time to shoot; steering yourself always wins.
local HANDS_OFF = 0.3 -- stick below this
local way: Vector2? = nil -- which way it is dodging
local wayFor = 0
local SOON = 1 -- seconds
local sinceWay = 0
local PATH = 1.6 -- seconds looked ahead along a turn
local function heading(yaw: number, pitch: number): Vector3
	return Vector3.new(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
end

-- Seconds of free flight when it goes that way after `wait`, up to PATH + 1
local function room(s: Flight.State, stats: Types.PlaneStats, try: Vector2, wait: number): number
	local at, yaw, pitch = s.position, s.yaw, s.pitch
	local time = 0
	while time < PATH - 0.01 do
		local turning = math.clamp(time + 0.2 - wait, 0, 0.2)
		yaw -= try.X * math.rad(stats.turn) * turning
		pitch = math.clamp(pitch + try.Y * math.rad(stats.pitch) * turning, -MAX_PITCH, MAX_PITCH)
		local way = heading(yaw, pitch) * s.speed
		local hit = Collide.cast(at, way * 0.2, stats.radius + 1)
		if hit then
			return time + (hit - at).Magnitude / s.speed
		end
		at += way * 0.2
		time += 0.2
	end
	local ahead = heading(yaw, pitch) * s.speed
	local hit = Collide.cast(at, ahead, stats.radius)
	return PATH + (if hit then (hit - at).Magnitude / s.speed else 1)
end

local function choose(s: Flight.State, stats: Types.PlaneStats, wait: number): (Vector2, number)
	local best, free, score = WAYS[1], 0, -1
	for _, try in WAYS do
		local got = room(s, stats, try, wait)
		local points = got + (if way == try then 0.35 elseif try.Y > 0 then 0.1 elseif try.Y < 0 then -0.1 else 0)
		if points > score then
			best, free, score = try, got, points
		end
	end
	return best, free
end

local function dodge(s: Flight.State, wish: Types.FlightInput, stats: Types.PlaneStats, stick: Vector2, dt: number): Types.FlightInput
	wayFor -= dt
	local hands = stick.Magnitude > HANDS_OFF
	sinceWay += dt
	if sinceWay >= (if way then RETHINK else LOOK) then
		sinceWay = 0
		-- only when something is ahead: could it still turn away a moment later? If not, now
		if hands then
			-- they are turning: does that turn end in a wall within a second? Then lend a hand, more the softer they steer
			local where = wish.steer
			if room(s, stats, where, 0) < SOON then
				way = choose(s, stats, 0)
				wayFor = DODGE
			end
		elseif Collide.cast(s.position, Flight.look(s) * s.speed * PATH, stats.radius + 1) then
			local _, later = choose(s, stats, 0.3)
			if later < PATH then
				way = choose(s, stats, 0.1)
				wayFor = DODGE
			end
		end
	end
	if wayFor <= 0 then
		way = nil
	end
	local go = way
	if not go then
		return wish
	end
	local out = table.clone(wish)
	if hands then
		local mine = math.clamp(stick.Magnitude, 0, 1)
		local mix = wish.steer * (0.4 + 0.4 * mine) + go * (1 - 0.45 * mine)
		out.steer = Vector2.new(math.clamp(mix.X, -1, 1), math.clamp(mix.Y, -1, 1))
		return out
	end
	out.steer = go
	out.boost = false
	return out
end

local function step(dt: number)
	clock += dt
	look(dt)
	local input = ctx.Input
	input.poll(dt)
	local s = Pilot.state
	if not s then
		ctx.Lock.step(nil, dt)
		return
	end
	if folder and folder:GetAttribute("Parked") == true then
		left = 0 -- in the hangar in warmup: it waits on its shelf until the server launches it
		ctx.Lock.step(nil, dt)
		return
	end
	local stats = Pilot.stats()
	local wish: Types.FlightInput = input.read()
	local over = Pilot.over() -- hands off: it flies on by itself while you watch the winner
	if over then
		wish = PARKED
	end
	local help = over
		or input.away() -- flying on by itself behind a menu or a chat message
		or on("WallHelp")
	ctx.Lock.step(if over then nil else s, dt)
	local held = ctx.Lock.target()
	if held and not input.away() then
		wish = Flight.guide(s, wish, stats, Ballistics.lead(s.position, held.position, held.velocity, PELLET), ctx.Lock.steer())
	elseif not over and not input.away() and on("LineUp") then
		local at = lineUp(s, dt, input.firing())
		if at then
			wish = Flight.guide(s, wish, stats, at)
		end
	end
	if help then
		wish = Flight.assist(s, wish, stats, Collide.cast)
	end
	if on("WallHelp") or input.away() then
		wish = dodge(s, wish, stats, input.read().steer, dt)
	end
	if wish.boost and Pilot.slot and not Missions.JobRules.carrierBoost and ctx.Things.carrying(Pilot.slot) then
		wish = table.clone(wish) -- hands full
		wish.boost = false
	end
	local rolling = s.rollTime > 0

	left = math.min(left + dt, MAX_LAG)
	while left >= STEP do
		left -= STEP
		remember(s)
		local contact = Flight.step(s, wish, stats, STEP, Collide.cast)
		if contact then
			crash = math.max(crash, contact.speed)
		end
	end
	if s.rollTime > 0 and not rolling then
		input.rolled()
	end
	nudge *= math.exp(-3 * dt / Config.Net.smoothCorrect)
	draw(s)
	send(s, dt)
end

function Pilot.init(context: { [string]: any })
	ctx = context
	match = ReplicatedStorage:WaitForChild("MatchState")
	sendState = Net.unreliable("State")
end

function Pilot.start(_: any)
	findSlot()
	Net.event("Correct").OnClientEvent:Connect(correct)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local fn = ON[kind]
		if fn and type(data) == "table" then
			fn(data)
		end
	end)
	-- before the other planes, the camera and the shots
	RunService:BindToRenderStep("Pilot", Enum.RenderPriority.Camera.Value - 6, step)
end

return Pilot
