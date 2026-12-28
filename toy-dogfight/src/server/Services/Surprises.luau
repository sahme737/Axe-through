--!strict
-- What makes this match different: the surprise at 2:00 and the timetable of steam, fan and door. Which ones: RoomRules.variety.
--   Surprises.play(startedAt), Surprises.reset(), Surprises.active() -> "" | "blackout" | "golden" | "rockets" while it is on
--   Surprises.scale(room) -> what a second in that room is worth now, Surprises.launched(n): a plane has just taken off
-- MatchState: Surprise, SurpriseAt, SurpriseEnds (all three stay until the next warmup), GoldenRoom, Timetable.
-- No events: everything is on the attributes, for late joiners too.
-- Calls out: Pickups.rockets(on), Weapons.give(n, "rocket"), Rooms.owners, Match.score(team)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Match)
local RoomRules = require(Shared.RoomRules)

local RULES = Config.Surprises
local LENGTH: { [string]: number } = { blackout = RULES.blackout.length, golden = RULES.golden.length, rockets = RULES.rockets.length }

local Surprises = {}
Surprises.kind = "" -- this match's
Surprises.room = "" -- golden now

local ctx: { [string]: any } = {}
local state: Instance
local random = Random.new()
local seed = random:NextInteger(0, 8) -- so not every new server starts with the same one
local startsAt, endsAt = math.huge, math.huge
local running = false

function Surprises.active(): string
	return if running then Surprises.kind else ""
end

function Surprises.scale(room: string): number
	return if running and room == Surprises.room then RULES.golden.scale else 1
end

local function setRoom(room: string)
	Surprises.room = room
	state:SetAttribute("GoldenRoom", room)
end

local function stop()
	if running then
		running = false
		if Surprises.kind == "rockets" then
			ctx.Pickups.rockets(false)
		end
	end
	setRoom("")
end

function Surprises.reset()
	stop()
	Surprises.kind = ""
	startsAt, endsAt = math.huge, math.huge
	state:SetAttribute("Surprise", "")
	state:SetAttribute("SurpriseAt", 0)
	state:SetAttribute("SurpriseEnds", 0)
end

-- Before the phase turns to Playing, so nobody ever flies by the last match's timetable
function Surprises.play(startedAt: number)
	local kind, timetable = RoomRules.variety(ctx.Match.id, seed)
	Surprises.kind = kind
	startsAt = startedAt + RULES.at
	endsAt = startsAt + LENGTH[kind]
	state:SetAttribute("Timetable", timetable)
	state:SetAttribute("SurpriseAt", startsAt)
	state:SetAttribute("SurpriseEnds", endsAt)
	state:SetAttribute("Surprise", kind)
end

function Surprises.launched(n: number)
	if running and Surprises.kind == "rockets" then
		ctx.Weapons.give(n, "rocket")
	end
end

function Surprises.step(_dt: number, now: number)
	if running then
		if now >= endsAt then
			stop()
		end
	elseif now >= startsAt and now < endsAt and ctx.Match.live() then
		running = true
		if Surprises.kind == "golden" then
			setRoom(RoomRules.goldenRoom(ctx.Rooms.owners, ctx.Match.score(1), ctx.Match.score(2), random:NextNumber()))
		elseif Surprises.kind == "rockets" then
			ctx.Pickups.rockets(true)
		end
	end
end

function Surprises.init(context: { [string]: any })
	ctx = context
	state = ReplicatedStorage:WaitForChild("MatchState")
	state:SetAttribute("Timetable", 1)
	Surprises.reset()
end

return Surprises
