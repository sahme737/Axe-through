--!strict
-- The two forts: one bar each, pillows for the side that is behind, and the knock-out. Rules: docs/MISSIONS.md section 3.
--   Bases.start(seats): twelve "person" | "rookie" | "regular" | "sharp"       Bases.grow(seats): a person joined       Bases.reset()       Bases.share(team) 1..0
--   Bases.hit(team, by, amount, weapon) -> health it really cost (direct hits; POWER is already in `amount`)
--   Bases.chip(team, share, by, why): a toy, a job       Bases.plane(team, by): one of its planes went down       Bases.mend(team, share)
--   Bases.underFire(team)       Bases.guarded(team, pos): near its own base       Bases.forget(n): somebody else sits there now
--   Bases.tune(knockout, clock): how strong the next match's bases are
-- MatchState: RedBase, BlueBase (1..0), RedScore, BlueScore (whole percent), Pillows (team or 0), BaseHitAt1/2 (server time of the last direct hit).
-- Calls out: Match.finish(winner, by, how), Match.award/phase/live, Slots.humans(), Targets.show, Goals.count, Analytics.step
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Economy = require(Shared.Economy)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)

local B, P = Missions.Base, Missions.Pillows
local EVERY = 0.25 -- seconds between writes of the bars
local BAR = { "RedBase", "BlueBase" }
local SCORE = { "RedScore", "BlueScore" }
local HIT = { "BaseHitAt1", "BaseHitAt2" }

local Bases = {}
Bases.full = 1
Bases.scale = 1 -- this server's own, from match to match
Bases.pillows = 0

local ctx: { [string]: any } = {}
local state: Instance
local share = { 1, 1 }
local hitAt = { -math.huge, -math.huge }
local shown: { [string]: any } = {}
local percent: { [number]: number } = {} -- slot -> percent of a base it has knocked off, not yet a whole one
local writeAt = 0
local over = true

local function set(key: string, value: any)
	if shown[key] ~= value then
		shown[key] = value
		state:SetAttribute(key, value)
	end
end

local function publish()
	for team = 1, 2 do
		set(BAR[team], math.ceil(share[team] * 1000 - 1e-6) / 1000)
		set(SCORE[team], math.ceil(share[team] * 100 - 1e-6))
		set(HIT[team], math.max(0, hitAt[team]))
		ctx.Targets.show(TargetRules.BASE + team, share[team])
	end
	set("Pillows", Bases.pillows)
end

function Bases.share(team: number): number
	return share[team]
end

function Bases.underFire(team: number): boolean
	return workspace:GetServerTimeNow() - hitAt[team] < B.underFire
end

function Bases.guarded(team: number, pos: Vector3): boolean
	return (TargetRules.spot(team).cf.Position - pos).Magnitude <= B.guardRange
end

local function pillows()
	local gap = share[1] - share[2]
	local behind, by = if gap < 0 then 1 else 2, math.abs(gap)
	if Bases.pillows ~= 0 and (behind ~= Bases.pillows or by <= P.off + 1e-9) then
		Bases.pillows = 0
	end
	if Bases.pillows == 0 and by >= P.on - 1e-9 then
		Bases.pillows = behind
	end
end

local function lose(team: number, amount: number, by: number, how: string): number -- all in shares of a base
	if over or not ctx.Match.live() then
		return 0
	end
	local took = math.min(share[team], amount)
	share[team] -= took
	if share[team] <= 1e-9 then
		share[team] = 0
		over = true
		publish()
		ctx.Match.finish(3 - team, by, how)
	end
	return took
end

function Bases.hit(team: number, by: number, amount: number, weapon: string): number
	if over or not ctx.Match.live() then
		return 0
	end
	local w = Combat.Weapons[weapon]
	amount *= if w and w.kind ~= "gun" and w.kind ~= "spread" then B.special else B.gun
	if ctx.Match.phase == "Finale" then
		amount *= B.finaleScale
	end
	if Bases.pillows == team then
		amount *= P.scale
	end
	hitAt[team] = workspace:GetServerTimeNow()
	local took = lose(team, amount / Bases.full, by, weapon)
	if by ~= 0 and took > 0 then
		local slot = ctx.Slots.list[by]
		local all = (percent[by] or 0) + took * 100
		local whole = math.floor(all + 1e-6)
		percent[by] = all - whole
		slot.tally.base += took * 100
		ctx.Slots.set(slot, "BaseDamage", math.round(slot.tally.base * 10) / 10)
		if whole > 0 then
			local parts, xp = Economy.action("basePercent")
			ctx.Match.award(by, "basePercent", parts * whole, xp * whole, Missions.Score.basePercent * whole)
			ctx.Goals.count(by, "basePercent", whole)
		end
		if slot.player then
			ctx.Analytics.step(slot.player, "baseHit")
		end
	end
	return took * Bases.full
end

function Bases.chip(team: number, amount: number, by: number, why: string)
	lose(team, amount, by, why)
end

function Bases.plane(team: number, by: number)
	lose(team, math.max(B.downLeast, B.downShare - B.downPerPerson * ctx.Slots.humans()), by, "down")
end

function Bases.mend(team: number, amount: number)
	if not over and ctx.Match.live() then
		share[team] = math.min(1, share[team] + amount)
	end
end

function Bases.forget(n: number)
	percent[n] = nil
end

function Bases.tune(knockout: boolean, clock: number)
	local T = B.tune
	if knockout then
		if clock < T.earlyKo then
			Bases.scale *= T.up
		end
	elseif math.min(share[1], share[2]) > T.leftOver then
		Bases.scale *= T.down
	end
	Bases.scale = math.clamp(Bases.scale, T.min, T.max)
end

function Bases.reset()
	share[1], share[2] = 1, 1
	hitAt[1], hitAt[2] = -math.huge, -math.huge
	Bases.pillows = 0
	over = true
	table.clear(percent)
	publish()
end

function Bases.start(seats: { string })
	Bases.reset()
	Bases.full = TargetRules.baseHealth(seats) * Bases.scale
	over = false
end

-- Somebody took a robot's seat: both bases get as strong as this crew needs, the bars stay where they are. Never weaker again.
function Bases.grow(seats: { string })
	if not over then
		Bases.full = math.max(Bases.full, TargetRules.baseHealth(seats) * Bases.scale)
	end
end

function Bases.step(_dt: number, now: number)
	if not over then
		pillows()
	end
	if now >= writeAt then
		writeAt = now + EVERY
		publish()
	end
end

function Bases.init(context: { [string]: any })
	ctx = context
	state = ReplicatedStorage:WaitForChild("MatchState")
end

return Bases
