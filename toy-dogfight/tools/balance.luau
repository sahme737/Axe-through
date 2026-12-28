--!nocheck
-- Plane balance on the real server, all bots on one tier. Slow, so not part of check.sh.
--   lune run tools/balance.luau duel [rounds] [seed] [tier]    guns only, one against one, every pair of planes from both seats
--   lune run tools/balance.luau match [matches] [seed] [tier]  full matches: plane, downs, deaths, deaths nobody scored
-- More arguments try other numbers without touching Config, for example: loop.damage=0.8 comet.turn=98
local process = require("@lune/process")
local Game = require("../tests/lib/game")
local mode, rounds, seed, tierId = process.args[1] or "duel", tonumber(process.args[2]) or 2, tonumber(process.args[3]) or 1, process.args[4] or "regular"
local LIMIT = 150 -- seconds; longer is a draw
local DT = 1 / 30

local g = Game.new({ seed = seed })
local h, ctx = g.h, g.ctx
local Planes, Slots, Match, Bots = ctx.Planes, ctx.Slots, ctx.Match, ctx.Bots
local tier = h.require("Shared/Config/Match").BotTiers[tierId]
local ids = h.require("Shared/Config/Match").BotPlanes
for i = 5, #process.args do -- try numbers without touching Config: loop.damage=0.8
	local id, key, value = process.args[i]:match("^(%w+)%.(%w+)=([%d%.]+)$")
	h.require("Shared/Config/Flight").Planes[id][key] = tonumber(value)
end
local function level()
	for _, s in Slots.list do
		s.tier = tier
	end
end
Slots.retier = level
level()

if mode == "match" then
	local down, died, crashed = {}, {}, {}
	local phase = ""
	while Match.id <= rounds do
		h.step(DT)
		if Match.phase == "Results" and phase ~= "Results" then
			print("score", Match.score(1), Match.score(2), Match.home(1), h.game:GetService("ReplicatedStorage").MatchState:GetAttribute("Surprise") or "-")
		end
		phase = Match.phase
		g.drain(function(kind, d)
			if kind == "Down" and (Match.phase == "Playing" or Match.phase == "Finale") then
				local id = Slots.list[d.slot].attrs.PlaneId
				died[id] = (died[id] or 0) + 1
				if d.by ~= 0 then
					local by = Slots.list[d.by].attrs.PlaneId
					down[by] = (down[by] or 0) + 1
				else
					crashed[id] = (crashed[id] or 0) + 1
				end
			end
		end)
	end
	for _, id in ids do
		print("match", id, down[id] or 0, died[id] or 0, crashed[id] or 0)
	end
	g.healthy()
	return
end

-- duels: everybody else is parked, no pickups, no train, no switches
while Match.phase ~= "Playing" do
	h.step(DT)
end
Match.endsAt = math.huge
local nothing = function() end
ctx.Pickups.step, ctx.Train.step, ctx.Rooms.step = nothing, nothing, nothing
Match.clock = function()
	return 0 -- no fan, no storm
end
local function duel(a, b)
	Slots.set(Slots.list[1], "PlaneId", a)
	Slots.set(Slots.list[2], "PlaneId", b)
	ctx.Weapons.clear()
	for _, p in Planes.list do
		p.alive, p.respawnAt, p.fell = false, math.huge, nil
	end
	Planes.spawn(1)
	Planes.spawn(2)
	g.drain()
	local from, winner, first = h.now, nil, nil
	while not winner and h.now - from < LIMIT do
		h.step(DT)
		for n = 1, 2 do
			Bots.brains[n].role, Bots.brains[n].room = "fight", ""
		end
		g.drain(function(kind, d)
			if kind == "Hit" and d.weapon == "pellet" then
				first = first or h.now
			elseif kind == "Down" then
				winner = winner or (if d.slot == 1 then 2 else 1)
				if d.by == 0 then
					winner = 0
				end
			end
		end)
	end
	return winner, h.now - from
end
for i = 1, #ids do
	for j = i, #ids do
		for r = 1, rounds do
			for flip = 0, 1 do
				local a, b = ids[i], ids[j]
				if flip == 1 then
					a, b = b, a
				end
				local w, t = duel(a, b)
				print("duel", a, b, if w == 1 then "first" elseif w == 2 then "second" elseif w == 0 then "crash" else "draw", string.format("%.1f", t))
			end
		end
	end
end
g.healthy()
