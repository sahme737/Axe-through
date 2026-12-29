--!nocheck
-- The three operations from the hangar to the results, flown by a person through the remotes only: steps, carrying, bosses, warned attacks, stars, coins, the next one.
local process = require("@lune/process")
local Op = require("./lib/op")

local only = process.args[1]
for _, id in { "toystorm", "rubberduck", "bigbones" } do
	if only and only ~= id then
		continue
	end
	local t = Op.new(5)
	local h, ctx, state = t.h, t.ctx, t.g.state
	local Config = h.require("Shared/Config/Ops")
	local def = Config.Operations[id]
	assert(state:GetAttribute("Mode") == "Hangar" and state:GetAttribute("Phase") == "Hangar" and state:GetAttribute("Map") == "House", "starts in the hangar, in the house")
	local ann = t.person("Ann", 101)
	t.run(1)
	assert(ann.slot() == nil, "nobody is seated in the hangar")
	local matchId, coins = state:GetAttribute("MatchId"), ctx.Profile.get(ann.player).parts
	t.start(ann, id, 1)
	assert(state:GetAttribute("Mode") == "Op" and state:GetAttribute("Phase") == "Briefing" and state:GetAttribute("MatchId") ~= matchId, "briefing")
	assert(state:GetAttribute("Map") == "House", "the news before the map")
	t.wait("fly", 20, 1)
	assert(state:GetAttribute("Map") == def.map and state:GetAttribute("Phase") == "Playing", "on its own map")
	assert(ann.slot() == 1 and t.slot(ann).attrs.Active and ctx.Slots.list[3].attrs.Active and ctx.Slots.list[5].attrs.Active and not ctx.Slots.list[7].attrs.Active, "one person and two wingmen")
	assert(t.op("Lives") == nil and t.op("Steps") == 3 and t.op("Text") == def.steps[1].text)
	local pilots, count = 0, ctx.Goals.count
	ctx.Goals.count = function(n, event, ...)
		pilots += if event == "pilot" and n == 1 then 1 else 0
		return count(n, event, ...)
	end
	-- one mission, with what must hold at every moment
	local calm, worst = 0, 1
	local ends = nil
	local over = t.run(330, function()
		local s = t.op("State")
		if s == "payoff" or s == "finisher" then
			calm = if calm == 0 then h.now else calm
			assert(not t.shotAt or t.shotAt <= calm + 0.05, "a shot while nobody may shoot")
			ends = ends or t.op("EndsAt")
		else
			calm = 0
		end
		local p = ctx.Planes.list[1]
		if p.alive then
			worst = math.min(worst, p.health / p.stats.health)
		end
		assert(t.op("EndsAt") == nil or s == "over" or t.op("EndsAt") > ann.serverTime() - 0.1, "the clock is over")
		return t.results[ann.player] ~= nil
	end)
	assert(pilots == (if id == "rubberduck" then 3 else 0), pilots .. " pilots for the medal")
	assert(over, "never ended: step " .. tostring(t.op("Step")))
	local r = t.results[ann.player]
	assert(r.success and r.reason == "win", "lost: " .. r.reason)
	assert(state:GetAttribute("Phase") == "Results" and t.op("State") == "over")
	-- the steps in order, each with its payoff
	local steps, done = t.all("step"), t.all("stepDone")
	assert(#steps == 3 and #done == 3, "three steps")
	for i, step in def.steps do
		assert(steps[i].step == i and steps[i].text == step.text and done[i].payoff == step.payoff)
		assert(done[i].t > steps[i].t)
	end
	-- everything broke once, and never to a robot
	local seen, total = {}, 0
	for _, step in def.steps do
		for _, target in step.targets do
			total += target.count
		end
	end
	for _, b in t.broken do
		assert(not seen[b.n], "broke twice")
		seen[b.n] = true
		assert(b.by == 0 or b.by == 1, "a robot took the last hit")
	end
	assert(#t.broken == total, `{#t.broken} of {total} targets broken`)
	-- the boss: its phases one after the other
	local phases = t.all("boss")
	assert(#phases == #def.steps[3].boss.phases)
	for i, p in phases do
		assert(p.phase == i)
	end
	-- attacks: each warned, and none during a payoff
	local attacks = t.all("attack")
	assert(#attacks > 0, "nothing ever attacked")
	for _, a in attacks do
		assert(a.at - a.start >= 0.8, a.id .. " came too fast")
		assert(math.abs(a.start - (h.epoch + a.t)) < 0.2, "the warning came late")
	end
	-- lines: apart, and never on top of a new sentence
	local lines = t.all("line")
	assert(#lines >= 3, "the General is quiet")
	for i = 2, #lines do
		assert(lines[i].t - lines[i - 1].t >= Config.Rules.linesGap - 0.1, "he talks all the time")
	end
	-- pay, stars, rows
	assert(r.stars >= 1 and r.stars <= 3 and r.got.done == true and r.got.quick == true and type(r.got.third) == "boolean" and r.closeness == 1 and r.mvp == 1, `stars {r.stars} got {r.got.done} close {r.closeness} mvp {r.mvp}`)
	local paid = ctx.Profile.get(ann.player).parts - coins
	assert(paid >= Config.Pay.win[1] * 0.85, "paid " .. paid)
	assert(#r.rows == 3 and r.rows[1].slot == 1 and not r.rows[1].bot and r.rows[2].bot and r.rows[1].targets > 0)
	assert(r.titles["1"] and r.titles["3"] == nil, "compliments are for people")
	local carried = 0
	for i, step in def.steps do
		carried += if step.carry then step.count else 0
	end
	assert(r.rows[1].brought == carried, "brought " .. r.rows[1].brought)
	-- nothing starts by itself; one press and it goes at once when alone
	matchId = state:GetAttribute("MatchId")
	t.run(20)
	assert(state:GetAttribute("Phase") == "Results" and state:GetAttribute("MatchId") == matchId, "something started by itself")
	t.start(ann, r.nextId, r.nextLevel)
	assert(state:GetAttribute("Phase") == "Briefing" and state:GetAttribute("MatchId") ~= matchId)
	t.wait("fly", 20)
	assert(state:GetAttribute("Map") == Config.Operations[r.nextId].map)
	t.run(3)
	t.healthy()
	print(string.format("%s: won in %.0f s, stars %d, %d coins, %d shots, %d attacks, %d planes lost, lowest health %.0f%%, up to %d enemy planes", id, r.seconds, r.stars, paid, ann.fired, #attacks, r.rows[1].deaths, worst * 100, t.most))
end
print("ops: ok")
