--!strict
-- What the match is spent collecting: batteries, and the POWER they give. Rules: docs/MISSIONS.md section 5.
--   Batteries.drop(count, pos, team?): a bundle; `team` = whose wreck it is      Batteries.give(slot, count)      Batteries.lost(slot, pos)
--   Batteries.power(slot) 1..5      Batteries.seated(slot): somebody new sits there      Batteries.reset()      Batteries.drops
-- Slots/<n>: Batteries (0 to 40), Power (1 to 5).   `PowerUp` {slot, power}
-- `Drop` {id, pos, batteries, floor, team}: hangs at `pos` (= `floor`), having jumped there. `DropTaken` {id, slot}: slot 0 = it faded away.
-- Calls out: Planes.heal(n, amount), Match.live(), Goals.count(n, "battery"|"power5"|"drop"), Analytics.step(player, "battery"), Profile.get
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)

local B = Missions.Batteries
local FULL = B.perPower * (B.maxPower - 1)
local BOT_FULL = B.perPower * (B.botMax - 1)

export type Bundle = { id: number, pos: Vector3, count: number, born: number, team: number }

local Batteries = {}
Batteries.drops = {} :: { Bundle }

local ctx: { [string]: any } = {}
local half: { number } = table.create(Config.Seats, 0) -- robots: what the rounding still owes
local nextDrop = 0
local turn = 0
local last: { Vector3 } = {}
local lives: { number } = {}

function Batteries.power(n: number): number
	return ctx.Slots.list[n].attrs.Power
end

local function set(n: number, count: number): boolean -- true: one POWER up
	local slot = ctx.Slots.list[n]
	local before = slot.attrs.Power or 1
	local power = TargetRules.power(count)
	ctx.Slots.set(slot, "Batteries", count)
	ctx.Slots.set(slot, "Power", power)
	return power > before
end

function Batteries.give(n: number, count: number)
	local slot = ctx.Slots.list[n]
	local most = FULL
	if ctx.Slots.isBot(n) then
		half[n] += count * B.botShare
		count = math.floor(half[n] + 1e-6)
		half[n] -= count
		most = math.max(BOT_FULL, slot.attrs.Batteries) -- a person who left may have had more
	end
	if count <= 0 then
		return
	end
	local up = set(n, math.min(most, slot.attrs.Batteries + count))
	ctx.Goals.count(n, "battery", count)
	if slot.player then
		ctx.Analytics.step(slot.player, "battery")
	end
	if up then
		Broadcast.all("PowerUp", { slot = n, power = slot.attrs.Power })
		if slot.attrs.Power == B.maxPower then
			ctx.Goals.count(n, "power5")
		end
	end
end

function Batteries.drop(count: number, pos: Vector3, team: number?)
	if not ctx.Match.live() or count <= 0 then
		return
	end
	if #Batteries.drops >= B.maxInWorld then
		local old = table.remove(Batteries.drops, 1) :: Bundle
		Broadcast.all("DropTaken", { id = old.id, slot = 0 })
	end
	-- a wreck's own height is where its hunter is flying
	local rise = math.max(if team then 0 else B.pop, B.floor - pos.Y)
	local roof = Collide.cast(pos, Vector3.new(0, rise + 4, 0), 0)
	if roof then
		rise = math.max(0, roof.Y - 4 - pos.Y)
	end
	local at = pos + Vector3.new(0, rise, 0)
	nextDrop += 1
	table.insert(Batteries.drops, { id = nextDrop, pos = at, count = count, born = workspace:GetServerTimeNow(), team = team or 0 })
	Broadcast.all("Drop", { id = nextDrop, pos = at, batteries = count, floor = at.Y, team = team or 0 })
end

-- Shot down: some of the bar being filled goes, never a step; the wreck is worth more the stronger its pilot was
function Batteries.lost(n: number, pos: Vector3)
	if not ctx.Match.live() then
		return
	end
	local slot = ctx.Slots.list[n]
	local have, power = slot.attrs.Batteries, slot.attrs.Power
	set(n, have - math.min(B.lose, have - (power - 1) * B.perPower))
	Batteries.drop(B.wreck + power, pos, slot.team)
end

-- A late pilot goes on with what the robot had; somebody's very first match starts with a half-full bar
function Batteries.seated(n: number)
	local slot = ctx.Slots.list[n]
	half[n] = 0
	local data = if slot.player then ctx.Profile.get(slot.player) else nil
	if data and ((data.stats and data.stats.match) or 0) < 1 and slot.attrs.Batteries < B.firstMatch then
		set(n, B.firstMatch)
	end
end

function Batteries.reset()
	for _, d in Batteries.drops do
		Broadcast.all("DropTaken", { id = d.id, slot = 0 })
	end
	table.clear(Batteries.drops)
	for n = 1, Config.Seats do
		set(n, 0)
		Batteries.seated(n)
	end
end

function Batteries.step(_dt: number, now: number)
	for i = #Batteries.drops, 1, -1 do
		local d = Batteries.drops[i]
		if now - d.born >= B.life then
			table.remove(Batteries.drops, i)
			Broadcast.all("DropTaken", { id = d.id, slot = 0 })
		end
	end
	-- a third of the planes each step, along the whole way since their last turn
	turn = (turn + 1) % 3
	for n = 1 + turn, Config.Seats, 3 do
		local p = ctx.Planes.list[n]
		if not p.alive then
			continue
		end
		local to = p.state.position
		local from = if lives[n] == p.life then last[n] else to
		last[n], lives[n] = to, p.life
		for i = #Batteries.drops, 1, -1 do
			local d = Batteries.drops[i]
			if (d.team ~= p.team or now - d.born >= B.ownerDelay) and Ballistics.sweep(d.pos, d.pos, from, to, B.radius + p.stats.radius) then
				table.remove(Batteries.drops, i)
				Broadcast.all("DropTaken", { id = d.id, slot = n })
				Batteries.give(n, d.count)
				if d.team ~= 0 then
					ctx.Planes.heal(n, Combat.Drop.heal)
					ctx.Goals.count(n, "drop")
				end
			end
		end
	end
end

function Batteries.start(_: any)
	Broadcast.onReady(function(player: Player)
		for _, d in Batteries.drops do
			local age = workspace:GetServerTimeNow() - d.born
			Broadcast.to(player, "Drop", { id = d.id, pos = d.pos, batteries = d.count, floor = d.pos.Y, team = d.team, age = age, late = true })
		end
	end)
end

function Batteries.init(context: { [string]: any })
	ctx = context
	for n = 1, Config.Seats do
		set(n, 0)
	end
end

return Batteries
