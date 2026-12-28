--!strict
-- Skill callouts: `Moment` {slot, kind, other?, count?, parts?, room?} to everyone. What they need and pay: Config.Match.Moments.
--   Moments.down(by, n, ended): `by` shot down `n`, who was on a streak of `ended`    Moments.capture(n, room)
--   Moments.slipped(n, by): a roll shook off a rocket    Moments.reset()    Moments.forget(n): somebody else sits there now
--   Moments.best -> {slot, kind, other?, count?}: the moment of the match    Moments.count[n] -> how many this match
-- Calls out: Match.award(n, "moment", parts, 0, score), Match.clock(), Match.live(), Slots.mates(a, b), Planes.list[n].damage,
--   Analytics.moment(player, kind), Goals.onMedal(fn)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Match)

local KINDS, RULES = Config.Moments, Config.MomentRules
local PLAY = Config.Phases.playing + Config.Phases.finale

export type Best = { slot: number, kind: string, other: number?, count: number? }

local Moments = {}
Moments.best = nil :: Best?
Moments.count = {} :: { [number]: number }

local ctx: { [string]: any } = {}
local bestRank = 0
local chain: { [number]: { count: number, at: number } } = {}
local grudge: { [number]: { by: number, at: number } } = {} -- slot -> who last shot it down

local function now(): number
	return workspace:GetServerTimeNow()
end

local function tell(slot: number, kind: string, other: number?, count: number?, room: string?, alsoPaid: number?)
	local rule = KINDS[kind]
	ctx.Match.award(slot, "moment", rule.parts, 0, rule.score)
	Moments.count[slot] = (Moments.count[slot] or 0) + 1
	local player = ctx.Slots.player(slot)
	if player then
		ctx.Analytics.moment(player, kind)
	end
	local rank = rule.rank + (if ctx.Slots.isBot(slot) then 0 else RULES.personBonus) + (if count then count * 0.01 else 0)
	if rank > bestRank then
		bestRank = rank
		Moments.best = { slot = slot, kind = kind, other = other, count = count }
	end
	local parts = rule.parts + (alsoPaid or 0)
	Broadcast.all("Moment", { kind = kind, slot = slot, other = other, count = count, parts = if parts > 0 then parts else nil, room = room })
end

function Moments.down(by: number, n: number, ended: number)
	if not ctx.Match.live() then
		return
	end
	local time = now()
	grudge[n] = { by = by, at = time }
	local mine = grudge[by]
	if mine and mine.by == n and time - mine.at <= RULES.payback then
		grudge[by] = nil
		tell(by, "payback", n)
	end
	local c = chain[by]
	if not c or time - c.at > RULES.chain then
		c = { count = 0, at = time }
		chain[by] = c
	end
	c.count += 1
	c.at = time
	if c.count >= 2 then
		tell(by, if c.count >= KINDS.storm.count :: number then "storm" elseif c.count == KINDS.triple.count then "triple" else "double", n, c.count)
	end
	if ended >= Config.StreakEnder.from then
		tell(by, "ender", n, ended, nil, Config.StreakEnder.parts)
	end
	local killer = ctx.Planes.list[by]
	if killer.alive and killer.health < killer.stats.health * RULES.thread then
		tell(by, "thread", n)
	end
	for who, d in ctx.Planes.list[n].damage do
		if who ~= by and time - d.at <= Combat.Assist.window and ctx.Slots.mates(by, who) then
			ctx.Match.award(who, "moment", KINDS.wingmates.parts, 0, KINDS.wingmates.score)
			ctx.Analytics.moment(ctx.Slots.player(who), "wingmates")
			tell(by, "wingmates", who)
			break -- one ribbon at a time
		end
	end
end

function Moments.capture(n: number, room: string)
	if ctx.Match.live() and PLAY - ctx.Match.clock() <= RULES.last then
		tell(n, "last", nil, nil, room)
	end
end

function Moments.slipped(n: number, by: number)
	if ctx.Match.live() then
		tell(n, "slipped", if by ~= 0 then by else nil)
	end
end

function Moments.forget(n: number)
	chain[n], grudge[n], Moments.count[n] = nil, nil, nil
	for who, g in grudge do
		if g.by == n then
			grudge[who] = nil
		end
	end
	local best = Moments.best
	if best and (best.slot == n or best.other == n) then -- the name on it would be somebody else's
		Moments.best = nil
		bestRank = 0
	end
end

function Moments.reset()
	table.clear(chain)
	table.clear(grudge)
	table.clear(Moments.count)
	Moments.best = nil
	bestRank = 0
end

function Moments.init(context: { [string]: any })
	ctx = context
end

-- Called by Match: medals are callouts too. Their kind is the medal's id; Goals has paid already.
function Moments.start(_: any)
	ctx.Goals.onMedal(function(player: Player, medal: any)
		local slot = ctx.Slots.of(player)
		if slot then
			Broadcast.all("Moment", { kind = medal.id, slot = slot, parts = medal.reward })
		end
	end)
end

return Moments
