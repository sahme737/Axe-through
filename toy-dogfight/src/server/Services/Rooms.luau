--!strict
-- The three light switches: passes, contests, whose light is on. Rules: Shared/RoomRules.
--   Rooms.owners[id], Rooms.state[id], Rooms.contested[id], Rooms.take(id, n, team) (the big firework), Rooms.near(position, range), Rooms.reset(redHome, blueHome)
-- Rooms/<id> attributes: Owner, Progress, Contested (planes of both teams near the ring), LockedUntil (server time, 0 = open).
-- `Blocked` {slot, room} to a person who flew the ring of a locked room.
-- Calls out: Match.live(), Match.phase, Match.underdog, Match.award(...), Match.teamScore(team, points), Goals.count(n, "pass"|"capture"),
--   Slots.add(slot, "Captures", 1), Moments.capture(n, room)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Config = require(Shared.Config.Match)
local Economy = require(Shared.Economy)
local Layout = require(Shared.Layout)
local RoomRules = require(Shared.RoomRules)
local Types = require(Shared.Types)

local Rooms = {}
Rooms.owners = {} :: { [string]: number }
Rooms.state = {} :: { [string]: RoomRules.RoomState }
Rooms.contested = {} :: { [string]: boolean }
Rooms.switch = {} :: { [string]: Types.Switch }

local ctx: { [string]: any } = {}
local folders: { [string]: Folder } = {}
local passedAt: { number } = {} -- slot -> time of its last pass
local passers: { [string]: { [number]: number } } = {} -- room -> slot -> time of a pass that moved it
local checkAt = 0
local events: { [string]: boolean } = {}

local function publish(id: string)
	local r, folder = Rooms.state[id], folders[id]
	Rooms.owners[id] = r.owner
	local progress = math.round(r.progress * 100) / 100
	if folder:GetAttribute("Progress") ~= progress then
		folder:SetAttribute("Progress", progress)
	end
	if folder:GetAttribute("Owner") ~= r.owner then
		folder:SetAttribute("Owner", r.owner)
	end
	if r.lock <= 0 and folder:GetAttribute("LockedUntil") ~= 0 then
		folder:SetAttribute("LockedUntil", 0)
	end
end

function Rooms.reset(redHome: string, blueHome: string)
	local third = RoomRules.third(redHome, blueHome)
	for id in Rooms.state do
		Rooms.state[id] = RoomRules.new(if id == redHome then 1 elseif id == blueHome then 2 else third)
		Rooms.contested[id] = false
		folders[id]:SetAttribute("Contested", false)
		passers[id] = {}
		publish(id)
	end
	table.clear(passedAt)
end

-- The nearest switch within range of a point
function Rooms.near(position: Vector3, range: number): string?
	for id, switch in Rooms.switch do
		if (switch.cf.Position - position).Magnitude <= range then
			return id
		end
	end
	return nil
end

local function locked(id: string)
	folders[id]:SetAttribute("LockedUntil", workspace:GetServerTimeNow() + Rooms.state[id].lock)
end

local function score(team: number)
	ctx.Match.teamScore(team, Config.Score.capture * (if ctx.Match.underdog == team then Config.Comeback.captureScale else 1))
end

local function captured(id: string, team: number, n: number, now: number)
	local slots = { n }
	locked(id)
	for who, at in passers[id] do
		if who ~= n and now - at <= Config.Capture.driftDelay and ctx.Planes.list[who].team == team then
			table.insert(slots, who)
		end
	end
	passers[id] = {}
	score(team)
	ctx.Slots.add(ctx.Slots.list[n], "Captures", 1)
	local parts, xp = Economy.action("capture")
	ctx.Match.award(n, "capture", parts, xp, Config.PlayerScore.capture)
	ctx.Goals.count(n, "capture")
	Broadcast.all("Capture", { room = id, team = team, slots = slots })
	ctx.Slots.list[n].losses = 0
	ctx.Moments.capture(n, id)
end

local function pass(id: string, n: number, team: number, now: number)
	passedAt[n] = now
	local result = RoomRules.pass(Rooms.state[id], team, ctx.Match.underdog == team)
	local player = ctx.Slots.player(n)
	if result.blocked and player then
		Broadcast.to(player, "Blocked", { slot = n, room = id })
	end
	if not result.moved then
		return
	end
	ctx.Planes.unprotect(n) -- fresh off the shelf: it counts, and it ends the safe start
	publish(id)
	passers[id][n] = now
	local parts, xp = Economy.action("pass")
	ctx.Match.award(n, "pass", parts, xp, Config.PlayerScore.pass)
	ctx.Goals.count(n, "pass")
	if result.captured then
		captured(id, team, n, now)
	elseif result.darkened then
		Broadcast.all("Capture", { room = id, team = 0, slots = { n } })
	end
end

-- The big firework: the room it bursts in is yours, whoever held it and however locked it was
function Rooms.take(id: string, n: number, team: number)
	if not ctx.Match.live() or Rooms.owners[id] == team then
		return
	end
	local r = RoomRules.new(team)
	r.lock = Config.Capture.fireworkLock
	Rooms.state[id] = r
	publish(id)
	if n > 0 then
		captured(id, team, n, workspace:GetServerTimeNow())
	else -- its pilot has left: the room still counts for the team
		passers[id] = {}
		locked(id)
		score(team)
		Broadcast.all("Capture", { room = id, team = team, slots = {} })
	end
end

local function contests()
	local guard = Config.Capture.guardRange
	for id, switch in Rooms.switch do
		local at = switch.cf.Position
		local red, blue = false, false
		for _, p in ctx.Planes.list do
			if p.alive and p.protectedUntil <= 0 and (p.state.position - at).Magnitude <= guard then
				if p.team == 1 then
					red = true
				else
					blue = true
				end
			end
		end
		local contested = red and blue
		if Rooms.contested[id] ~= contested then
			Rooms.contested[id] = contested
			folders[id]:SetAttribute("Contested", contested)
		end
	end
end

local function cues(clock: number)
	for _, e in Layout.Events do
		local on = RoomRules.event(e.kind, clock)
		if on ~= (events[e.kind] or false) then
			events[e.kind] = on
			Broadcast.all("RoomEvent", { room = e.room, kind = e.kind, on = on })
		end
	end
end

function Rooms.step(dt: number, now: number)
	if now >= checkAt then
		checkAt = now + 0.1
		contests()
		cues(ctx.Match.clock())
	end
	if not ctx.Match.live() then
		return
	end
	for _, p in ctx.Planes.list do
		if p.alive and (p.protectedUntil <= 0 or Config.Capture.protectedCanCapture) and now - (passedAt[p.n] or -10) >= Config.Capture.passCooldown then
			local to = p.state.position
			for id, switch in Rooms.switch do
				if math.abs(to.X - switch.cf.Position.X) < 30 and RoomRules.crossed(p.prev, to, switch) then
					pass(id, p.n, p.team, now)
					break
				end
			end
		end
	end
	for id, r in Rooms.state do
		RoomRules.drift(r, dt)
		publish(id)
	end
end

function Rooms.start(_: any)
	Broadcast.onReady(function(player: Player)
		for _, e in Layout.Events do
			if events[e.kind] then
				Broadcast.to(player, "RoomEvent", { room = e.room, kind = e.kind, on = true, late = true })
			end
		end
	end)
end

function Rooms.init(context: { [string]: any })
	ctx = context
	local root = Instance.new("Folder")
	root.Name = "Rooms"
	for _, switch in Layout.Switches do
		Rooms.switch[switch.room] = switch
	end
	for _, room in Layout.Rooms do
		local folder = Instance.new("Folder")
		folder.Name = room.id
		folder.Parent = root
		folders[room.id] = folder
		Rooms.state[room.id] = RoomRules.new(0)
	end
	local red, blue = RoomRules.homes(1)
	Rooms.reset(red, blue)
	root.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

return Rooms
