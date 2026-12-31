--!nocheck
-- Several people: joining, leaving, the next mission, somebody without the map, and what a server says to wishes it cannot grant.
local process = require("@lune/process")
local Op = require("./lib/op")
local only = process.args[1]
local function case(name, fn)
	if not only or only == name then
		fn()
		print("  " .. name .. ": ok")
	end
end

case("squad", function()
	local t = Op.new(7)
	local h, ctx, state = t.h, t.ctx, t.g.state
	local ann, ben, cat = t.person("Ann", 101), t.person("Ben", 102, { latency = 0.12 }), t.person("Cat", 103)
	t.run(0.5)
	t.start(ann, "rubberduck", 1)
	t.wait("fly", 20, 1)
	t.run(5)
	-- health of what stands grows with the people, its share stays
	local e = ctx.Targets.list[1]
	for _, x in ctx.Targets.list do
		e = if x.target.group == "op" and x.alive then x else e
	end
	local full, share = e.full, e.health / e.full
	assert(t.ask(ben, "JoinMode"))
	assert(ben.slot() == 3, "Ben sits at " .. tostring(ben.slot()))
	assert(math.abs(e.full / full - 1.5) < 1e-6 and math.abs(e.health / e.full - share) < 1e-6, "health for two")
	assert(t.run(3, function()
		return ctx.Planes.list[3].alive
	end), "the late one does not fly")
	-- the same mission from the menu = joining; another one = no, with a reason
	local ok, why = t.ask(cat, "StartOp", { id = "bigbones", level = 1 })
	assert(not ok and string.find(why, "JOIN"), tostring(why))
	ok, why = t.ask(cat, "StartBattle")
	assert(not ok and string.find(why, "JOIN"), tostring(why))
	assert(state:GetAttribute("Mode") == "Op" and cat.slot() == nil)
	t.run(1.2)
	assert(t.ask(cat, "StartOp", { id = "rubberduck", level = 1 }))
	assert(cat.slot() == 5 and math.abs(e.full / full - 2) < 1e-6)
	local dee = t.person("Dee", 104)
	t.run(1)
	ok, why = t.ask(dee, "JoinMode")
	assert(not ok, "a fourth person sat down at " .. tostring(dee.slot()))
	-- one leaves in the middle, a wingman takes over the plane
	t.gone(cat)
	t.run(3)
	assert(dee.slot() == 5, "who waited gets the free seat")
	t.gone(dee)
	t.run(8)
	assert(ctx.Slots.list[5].player == nil and ctx.Slots.list[5].attrs.Active and ctx.Planes.list[5].alive, "no wingman for the empty seat")
	assert(t.run(240, function()
		return t.results[ann.player] and t.results[ben.player]
	end), "never ended")
	local a, b = t.results[ann.player], t.results[ben.player]
	assert(a.success and b.success and a.mvp == b.mvp and (a.mvp == 1 or a.mvp == 3), "one MVP, a person")
	assert(a.titles["1"] and a.titles["3"] and a.titles["1"] ~= a.titles["3"], "two different compliments")
	assert(a.rows[1].slot == a.mvp and not a.rows[1].bot and not a.rows[2].bot and a.rows[1].score >= a.rows[2].score)
	assert(a.rewards and b.rewards and a.rewards.parts > 0 and b.rewards.parts > 0)
	-- one presses: it says when; the other presses: it goes
	local id = state:GetAttribute("MatchId")
	assert(t.ask(ann, "StartOp", { id = "rubberduck", level = 1 }))
	t.run(0.5)
	assert(state:GetAttribute("AgainNeed") == 2 and state:GetAttribute("AgainCount") == 1 and state:GetAttribute("MatchId") == id, "should wait for Ben")
	t.run(1)
	assert(t.ask(ben, "StartOp", { id = "bigbones", level = 1 })) -- the first press decides which
	t.run(0.3)
	assert(state:GetAttribute("MatchId") ~= id and t.op("Id") == "rubberduck" and ann.slot() and ben.slot())
	t.wait("fly", 20, 1)
	-- and without Ben: he keeps his page and can come later
	ctx.Ops.active.limit, ctx.Ops.active.overtime = 1, true
	table.clear(t.results)
	assert(t.run(5, function()
		return t.results[ben.player] ~= nil
	end))
	id = state:GetAttribute("MatchId")
	t.run(1)
	local pressed = h.now
	assert(t.ask(ben, "StartOp", { id = "bigbones", level = 1 }))
	assert(t.run(8, function()
		return state:GetAttribute("MatchId") ~= id
	end), "never went on")
	assert(math.abs(h.now - pressed - 6) < 0.5, "after " .. h.now - pressed)
	assert(ben.slot() == 1 and ann.slot() == nil, "only who pressed")
	t.wait("fly", 20, 1)
	assert(t.op("Id") == "bigbones" and state:GetAttribute("Map") == "Museum")
	assert(t.ask(ann, "JoinMode"))
	t.run(4)
	assert(ann.slot() == 3 and ctx.Planes.list[3].alive)
	-- picture calls go to everybody, one at a time
	table.clear(t.calls)
	t.ask(ann, "Call", { id = "help" })
	for _ = 1, 20 do
		t.ask(ann, "Call", { id = "nice" })
	end
	t.ask(ann, "Call", { id = "rude words" })
	t.run(0.2)
	assert(#t.calls >= 1 and #t.calls <= 4 and t.calls[1].slot == 3 and t.calls[1].id == "help", #t.calls .. " calls")
	-- everybody leaves: the hangar again, nothing left behind
	t.gone(ann)
	t.gone(ben)
	t.run(2)
	assert(state:GetAttribute("Mode") == "Hangar" and state:GetAttribute("Phase") == "Hangar" and t.op("Id") == nil)
	for _, p in ctx.Planes.list do
		assert(not p.alive, "somebody still flies in the hangar")
	end
	for _, x in ctx.Targets.list do
		assert(x.target.group ~= "op" or not x.alive, "a target is left")
	end
	-- the last one starts a battle: exactly the old game
	dee = t.person("Dee", 105)
	t.run(1)
	assert(t.ask(dee, "StartBattle"))
	t.run(6)
	assert(state:GetAttribute("Mode") == "Battle" and state:GetAttribute("Map") == "House" and dee.slot() and ctx.Slots.list[12].attrs.Active)
	local flying = 0
	for _, p in ctx.Planes.list do
		flying += if p.alive then 1 else 0
	end
	assert(flying >= 10, "only " .. flying .. " fly")
	t.healthy()
end)

-- A slow phone: the mission waits for the map, not for ever; who comes late takes off then
case("late", function()
	local t = Op.new(7)
	local h, ctx = t.h, t.ctx
	local ann, ben = t.person("Ann", 101, { late = 60 }), t.person("Ben", 102)
	t.run(0.5)
	t.start(ann, "toystorm", 1)
	t.run(1)
	assert(t.op("State") == "brief")
	local from = h.now
	t.wait("fly", 20)
	assert(h.now - from > 8 and h.now - from < 13, "waited " .. h.now - from)
	-- a film: up to 45 s when everybody watches, not at all when somebody is ready
	t.gone(ann)
	t.run(2)
	ben.options.late = 100
	t.start(ben, "rubberduck", 1)
	t.run(0.5)
	ben.send("Here", "film")
	t.run(20)
	assert(t.op("State") == "brief", "did not wait for the film")
	ben.send("Here", "Bathroom")
	t.run(0.6)
	assert(t.op("State") == "fly", "still waits")
	-- nonsense
	for _, bad in { 5, "nowhere", {}, 0 / 0, string.rep("x", 1000) } do
		ben.send("Here", bad)
	end
	ben.send("Here")
	t.run(1)
	t.healthy()
end)

case("bad", function()
	local t = Op.new(7)
	local ctx, state = t.ctx, t.g.state
	local ann = t.person("Ann", 101)
	t.run(1)
	for _, args in { {}, { id = 5, level = 1 }, { id = "toystorm" }, { id = "toystorm", level = 0 }, { id = "toystorm", level = 4 }, { id = "toystorm", level = 1.5 }, { id = "toystorm", level = 0 / 0 }, { id = "toystorm", level = "1" }, { id = "House", level = 1 }, { id = { "toystorm" }, level = 1 } } do
		local ok, why = t.ask(ann, "StartOp", args)
		assert(not ok and why, "took nonsense")
		t.run(1.1)
	end
	local ok, why = t.ask(ann, "StartOp", { id = "bigbones", level = 1 })
	assert(not ok and why, "started a closed mission")
	assert(state:GetAttribute("Mode") == "Hangar" and ann.slot() == nil)
	t.run(1.1)
	assert(not t.ask(ann, "JoinMode"), "joined nobody")
	ann.send("Play") -- the menu sends this right after a refusal
	t.run(0.5)
	assert(state:GetAttribute("Mode") == "Hangar", "Play went on after a refusal")
	-- hammering the button starts one mission
	t.run(4)
	local id = state:GetAttribute("MatchId") or 0
	for _ = 1, 12 do
		t.ask(ann, "StartOp", { id = "toystorm", level = 1 })
	end
	assert(state:GetAttribute("MatchId") - id <= 4, "a restart for every press")
	t.wait("fly", 25, 1)
	t.healthy()
end)
print("op_squad: ok")
