--!strict
-- Your own plane. Flown here at a fixed 120 steps a second with the server's own flight code, drawn in between steps,
-- told to the server 20 times a second. The server still has the last word: `Correct` puts the plane where it says.
--   Pilot.state: Flight.State?   nil while down or in the menu
--   Pilot.slot: number?, Pilot.team(): number, Pilot.alive(): boolean
--   Pilot.cframe(): CFrame?      as drawn this frame, lean and rolls included
--   Pilot.stats(): PlaneStats, Pilot.clock(): seconds since play began, -1 = not playing
--   Pilot.downBy: number?        who shot you down, while you wait
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Flight)
local Flight = require(Shared.Flight)
local Layout = require(Shared.Layout)
local Net = require(Shared.Net)
local RoomRules = require(Shared.RoomRules)
local Snapshot = require(Shared.Snapshot)
local Types = require(Shared.Types)
local UiKit = require(script.Parent.Parent.UiKit)

local PELLET = Combat.Weapons[Combat.Primary].speed

local STEP = 1 / 120
local MAX_LAG = 0.25 -- seconds caught up after a hitch; the rest is dropped
local NEAR = 40 -- studs: a correction closer than this is blended, further is a jump
local PARKED: Types.FlightInput = { steer = Vector2.zero, boost = false, roll = 0, brake = false }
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
function ON.Results(data)
	if Pilot.slot and type(data.mvp) == "number" and data.mvp > 0 then
		ctx.CameraRig.mode("watch", data.mvp)
	end
end

-- A ram or the fan blades throw you; you fly the plane, so you apply it
function ON.Hit(data)
	local s = Pilot.state
	if s and data.slot == Pilot.slot then
		ctx.Haptics.pulse("medium")
	end
	if s and data.slot == Pilot.slot and (data.weapon == "ram" or data.weapon == "fan") and typeof(data.pos) == "Vector3" then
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
	info.firing = ctx.Input.firing()
	info.crash = crash
	info.active = ctx.Input.takeActive()
	crash = 0
	sendState:FireServer(Snapshot.packOwn(s, workspace:GetServerTimeNow(), info))
end

local function on(key: string): boolean
	return not ctx.Settings or ctx.Settings.get(key) ~= false
end

-- What you are nearly pointing at: an enemy's lead point, or a ring worth flying through. Chosen a few times a second,
-- followed every frame. With the trigger held, planes come first.
local wanted: { slot: number, ring: Vector3? }? = nil
local sinceChoice = 0
local function lineUp(s: Flight.State, dt: number, firing: boolean): Vector3?
	local L = Config.LineUp
	local targets = ctx.Shots.targets()
	sinceChoice += dt
	if sinceChoice >= 0.12 then
		sinceChoice = 0
		wanted = nil
		local look, best = Flight.look(s), L.cone
		for _, t in targets do
			local far = (t.position - s.position).Magnitude
			if far <= L.range and far > 8 then
				local angle = Ballistics.angle(look, Ballistics.lead(s.position, t.position, t.velocity, PELLET) - s.position)
				if angle < best and not Collide.blocked(s.position, t.position) then
					best, wanted = angle, { slot = t.slot }
				end
			end
		end
		if not (firing and wanted) and Pilot.clock() >= 0 then -- before the start rings count for nothing
			for _, switch in Layout.Switches do
				local to = switch.cf.Position - s.position
				local owner, _, locked = UiKit.room(switch.room)
				if to.Magnitude <= L.ringRange and to.Magnitude > switch.radius and owner ~= Pilot.team() and locked <= 0 then
					local angle = Ballistics.angle(look, to)
					local through = math.abs(to.Unit:Dot(switch.cf.LookVector)) -- edge on there is nothing to fly through
					if angle < best and through > 0.45 and not Collide.blocked(s.position, switch.cf.Position) then
						best, wanted = angle, { slot = 0, ring = switch.cf.Position }
					end
				end
			end
		end
	end
	local now = wanted
	if not now then
		return nil
	elseif now.ring then
		return if (now.ring - s.position):Dot(Flight.look(s)) > 6 then now.ring else nil
	end
	for _, t in targets do
		if t.slot == now.slot then
			return Ballistics.lead(s.position, t.position, t.velocity, PELLET)
		end
	end
	return nil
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
		left = 0 -- at the workbench in warmup: it waits on its shelf until the server launches it
		ctx.Lock.step(nil, dt)
		return
	end
	local stats = Pilot.stats()
	local wish: Types.FlightInput = input.read()
	local over = match:GetAttribute("Phase") == "Results" -- hands off: it flies on by itself while you watch the winner
	if over then
		wish = PARKED
	end
	local help = over
		or input.away() -- flying on by itself behind a menu or a chat message
		or on("WallHelp")
	ctx.Lock.step(if over then nil else s, dt)
	local held = ctx.Lock.target()
	if held and not input.away() then
		wish = Flight.guide(s, wish, stats, Ballistics.lead(s.position, held.position, held.velocity, PELLET), Combat.LockOn.steer)
	elseif not over and not input.away() and on("LineUp") then
		local goal = lineUp(s, dt, input.firing())
		if goal then
			wish = Flight.guide(s, wish, stats, goal)
		end
	end
	if help then
		wish = Flight.assist(s, wish, stats, Collide.cast)
	end
	local wind = RoomRules.wind(s.position, Pilot.clock())
	local rolling = s.rollTime > 0

	left = math.min(left + dt, MAX_LAG)
	while left >= STEP do
		left -= STEP
		remember(s)
		local contact = Flight.step(s, wish, stats, STEP, Collide.cast, wind)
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
