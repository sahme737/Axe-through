--!nocheck
-- Whole robot matches on the real server, to see how long a base lasts. Slow, so not part of check.sh.
--   lune run tools/matches.luau [matches] [seed] [tier]      more arguments try numbers without touching Config: seat.regular=600 downShare=0.004 botShare=0.8
local process = require("@lune/process")
local Game = require("../tests/lib/game")
local rounds, seed, tierId = tonumber(process.args[1]) or 2, tonumber(process.args[2]) or 1, process.args[3] or "regular"
local g = Game.new({ seed = seed })
local h, ctx = g.h, g.ctx
local Slots, Match, Bases = ctx.Slots, ctx.Match, ctx.Bases
local tier = h.require("Shared/Config/Match").BotTiers[tierId]
local M = h.require("Shared/Config/Missions")
for i = 4, #process.args do
	local path, value = process.args[i]:match("^([%w%.]+)=([%d%.]+)$")
	local at, keys = if path == "botShare" then M.Batteries else M.Base, string.split(path, ".")
	for k = 1, #keys - 1 do
		at = at[keys[k]]
	end
	at[keys[#keys]] = tonumber(value)
end
Slots.retier = function()
	for _, s in Slots.list do
		s.tier = tier
	end
end
Slots.retier()
local jobs = {}
local cost = { direct = 0, down = 0, toy = 0 }
local lose, plane, chip = Bases.hit, Bases.plane, Bases.chip
Bases.hit = function(team, ...)
	local took = lose(team, ...)
	cost.direct += took / Bases.full
	return took
end
Bases.plane = function(team, ...)
	local before = Bases.share(team)
	plane(team, ...)
	cost.down += before - Bases.share(team)
end
Bases.chip = function(team, ...)
	local before = Bases.share(team)
	chip(team, ...)
	cost.toy += before - Bases.share(team)
end
local count, clock, pillow, half, power150 = {}, 0, 0, 0, 0
local started = os.clock()
while Match.id <= rounds do
	h.step(1 / 30)
	if Match.live() then
		clock = Match.clock()
		pillow += if Bases.pillows ~= 0 then 1 / 30 else 0
		if math.abs(clock - 150) < 0.02 then
			power150 = 0
			for _, s in Slots.list do
				power150 += s.attrs.Power / 12
			end
		end
		if math.abs(clock - 135) < 0.02 then
			half = Bases.share(1) - Bases.share(2)
		end
	end
	g.drain(function(kind, d)
		if kind == "Job" then
			if d.state == "end" then
				table.insert(jobs, string.format("%s:%s(%d)", d.kind, if d.winner == 0 then "nobody" elseif d.owner == 0 then "won" elseif d.winner == d.owner then "owner" else "stopped", #d.helpers))
			end
			kind = "Job " .. d.state
		end
		if kind == "TargetDown" then
			kind = if d.n > 140 then "smash" else "toy"
		elseif kind == "Shot" and d.weapon == "cork" then
			kind = "cork"
		elseif kind == "Hit" then
			kind = "hit " .. d.weapon
		elseif kind == "DropTaken" then
			kind = if d.slot == 0 then "faded" else "taken"
		end
		count[kind] = (count[kind] or 0) + 1
		if kind == "Results" or (kind == "Phase" and d.phase == "Results") then
			local power = {}
			for _, s in Slots.list do
				table.insert(power, s.attrs.Power)
			end
			print(string.format("match %s %.0f red %.3f blue %.3f half %.3f direct %.2f down %.2f toy %.2f pillows %.0f scale %.2f downs %d toys %d smash %d corks %d corkhits %d bumps %d batteries %d of %d power %s",
				if math.min(Bases.share(1), Bases.share(2)) <= 0 then "KO" else "time", clock, Bases.share(1), Bases.share(2), half, cost.direct, cost.down, cost.toy, pillow, Bases.scale,
				count.Down or 0, count.toy or 0, count.smash or 0, count.cork or 0, count["hit cork"] or 0, count.Bounce or 0, count.taken or 0, count.Drop or 0, table.concat(power, "")))
			print(string.format("  POWER at 2:30 %.2f, jobs ", power150) .. table.concat(jobs, " "), "taken", count["Job taken"] or 0, "dropped", count["Job dropped"] or 0)
			jobs = {}
			count, pillow = {}, 0
			cost.direct, cost.down, cost.toy = 0, 0, 0
		end
	end)
end
g.healthy()
print(string.format("%.0f s, %d freed, %d escaped", os.clock() - started, ctx.Bots.freed, ctx.Planes.escaped))
