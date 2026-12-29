--!nocheck
-- What happens when it does not go well: standing by, overtime, help, trying again, spare planes on Hard, dropping what you carry, warned attacks, the chase, ice, robots.
local process = require("@lune/process")
local Op = require("./lib/op")
local only = process.args[1]
local function case(name, fn)
	if not only or only == name then
		fn()
		print("  " .. name .. ": ok")
	end
end
local function close(a, b, by, what)
	assert(math.abs(a - b) <= by, `{what}: {a}, wanted {b}`)
end

-- A phone on the table: Easy never fails from lost planes, help comes at 20 and 40 s, overtime once, then the end. No coins
case("idle", function()
	local t = Op.new(4)
	local h, ctx = t.h, t.ctx
	local Config = h.require("Shared/Config/Ops")
	local ann = t.person("Ann", 101, { idle = true })
	t.run(0.5)
	local coins = ctx.Profile.get(ann.player).parts
	t.start(ann, "rubberduck", 1)
	t.wait("fly", 20, 1)
	local from = h.now
	assert(t.run(360, function()
		return t.results[ann.player] ~= nil
	end), "never ended")
	local r = t.results[ann.player]
	assert(not r.success and r.reason == "time" and r.stars == 0 and r.bossLeft == nil)
	local def = Config.Operations.rubberduck
	close(r.seconds, def.time[1] + Config.Overtime.seconds, 1, "time and overtime")
	local help = t.all("help")
	assert(help[1].level == 1 and help[2].level == 2, "help in two steps")
	close(help[1].t - from, Config.Help.arrow, 1, "the arrow")
	close(help[2].t - from, Config.Help.weaken, 1, "weaker")
	assert(#t.all("overtime") == 1, "overtime once")
	assert(ctx.Profile.get(ann.player).parts - coins <= Config.Pay.firstEver, "paid for nothing: " .. ctx.Profile.get(ann.player).parts - coins)
	assert(#t.broken == 0 and r.closeness < 0.01, "robots won it alone: " .. #t.broken .. " " .. r.closeness)
	local damage = 0
	for _, e in ctx.Targets.list do
		if e.target.group == "op" then
			damage += e.full - e.health
		end
	end
	assert(damage > 0, "wingmen and help did nothing")
	-- again: 30 s more after a fail. Standing by for a whole mission is not one
	for _, extra in { 0, Config.Help.retryTime, Config.Help.retryTime } do
		t.results[ann.player] = nil
		t.start(ann, "rubberduck", 1)
		t.wait("fly", 20)
		close(ctx.Ops.active.limit, def.time[1] + extra, 0.1, "more time after a fail")
		assert(t.op("Step") == 1)
		for _ = 1, 3 do
			ctx.Ops.count(1, "smash")
		end
		ctx.Ops.active.limit = 5
		ctx.Ops.active.overtime = true
		t.run(8, function()
			return t.results[ann.player] ~= nil
		end)
	end
	local fails, reached = ctx.Profile.opHelp(ann.player, "rubberduck", 1)
	assert(fails == 3 and reached == 1, `fails {fails} reached {reached}`)
	t.healthy()
end)

-- Starting at a later step: what is behind is open and broken, the clock is new
case("retry", function()
	local t = Op.new(4)
	local ctx = t.ctx
	local ann = t.person("Ann", 101)
	t.run(0.5)
	ctx.Profile.opHelp = function()
		return 2, 3
	end
	t.start(ann, "toystorm", 1)
	t.wait("fly", 20, 3)
	assert(t.op("Phase") == 1 and t.op("ShareKind") == "boss" and t.op("Item") == "")
	assert(t.g.state.Targets:GetAttribute("light1") == nil or t.g.state.Targets:GetAttribute("light1") == 0)
	assert(t.run(200, function()
		return t.results[ann.player] ~= nil
	end) and t.results[ann.player].success, "cannot be won from step 3")
	assert(t.results[ann.player].closeness == 1)
	t.healthy()
end)

-- Hard: 4 spare planes each, then you watch; everybody out = failed. The boss's rest is said
case("planes", function()
	local t = Op.new(6)
	local ctx = t.ctx
	local ann = t.person("Ann", 101)
	t.run(0.5)
	t.start(ann, "bigbones", 2)
	t.wait("fly", 20, 1)
	assert(t.op("Lives") == 4 and t.slot(ann).attrs.Spare == 4)
	for i = 1, 5 do
		assert(t.run(8, function()
			return ctx.Planes.list[1].alive
		end), "did not fly again")
		t.run(3)
		if ctx.Planes.list[1].alive then
			ctx.Planes.list[1].protectedUntil = 0
			ctx.Planes.hurt(1, 0, 1000, "bite", ctx.Planes.list[1].state.position)
		end
		t.run(0.5)
		if i < 5 then
			assert(t.slot(ann).attrs.Spare == 4 - i and not t.slot(ann).attrs.Out, `spare {t.slot(ann).attrs.Spare} after {i}`)
		end
	end
	t.run(1)
	local r = t.results[ann.player]
	assert(r and not r.success and r.reason == "planes" and r.stars == 0, "should be over")
	assert(t.slot(ann).attrs.Out)
	t.healthy()
end)

-- Carrying: a downed plane drops it where it fell, low enough; it hangs 15 s and is home again. A pilot of the squad can bring it
case("carry", function()
	local t = Op.new(8)
	local h, ctx = t.h, t.ctx
	local L = h.require("Shared/Layout")
	local ann = t.person("Ann", 101, { reach = 100 })
	t.run(0.5)
	t.start(ann, "toystorm", 1)
	t.wait("fly", 20, 2)
	assert(t.op("Item") == "key" and t.op("Items") == 1 and t.op("Place1") == L.Op.key[1] and t.op("Carrier1") == 0)
	assert(t.run(40, function()
		return t.op("Carrier1") == 1
	end), "never took the key")
	assert(t.op("Place1") == nil and (t.op("At") - L.Op.lock[1]).Magnitude < 2 or t.run(0.5) and (t.op("At") - L.Op.lock[1]).Magnitude < 2, "the arrow goes to the lock")
	assert(ctx.Ops.carries(1) and ctx.Ops.carrier() == 1)
	local p = ctx.Planes.list[1]
	p.protectedUntil = 0
	ctx.Planes.hurt(1, 0, 1000, "bite", p.state.position)
	t.run(0.2)
	local drop = t.last("item")
	assert(drop.what == "dropped" and drop.slot == 1 and t.op("Carrier1") == 0, "not dropped")
	local at = t.op("Place1")
	local floor = h.require("Shared/Collide").cast(at, h.env.Vector3.new(0, -200, 0), 0)
	assert(floor and at.Y - floor.Y <= 31, "too high to reach")
	ann.options.idle = true
	assert(t.run(16, function()
		return t.op("Place1") == L.Op.key[1]
	end), "not back")
	close(h.now - drop.t, 15, 0.3, "back home after")
	assert(t.last("item").what == "back")
	ann.options.idle = false
	assert(t.run(60, function()
		return t.op("State") == "payoff"
	end), "never brought")
	assert(t.last("item").what == "brought" and t.op("Carrier1") == nil and t.op("Place1") == nil)
	t.healthy()
end)

-- Attacks can be flown out of, hurt the one who flies straight on, and on Easy never finish a plane
case("attacks", function()
	for _, id in { "toystorm", "rubberduck", "bigbones" } do
		local t = Op.new(4)
		local h, ctx = t.h, t.ctx
		local Config = h.require("Shared/Config/Ops")
		local ann = t.person("Ann", 101)
		t.run(0.5)
		ctx.Profile.opHelp = function()
			return 2, 3
		end
		t.start(ann, id, 1)
		t.wait("fly", 20, 3)
		ann.hold = true -- keeps flying at it and never shoots: takes everything there is
		if id == "bigbones" then -- the stomp only reaches low planes: on to the bones and the bite
			for n = 306, 307 do
				ctx.Targets.wear(n, 0, math.huge)
				ctx.Targets.hurt(n, 1, 50, "pellet", ctx.Planes.list[1].state.position)
				t.run(1)
			end
			assert(t.op("Phase") == 3, "phase " .. t.op("Phase"))
		end
		local low = 1
		local by = {}
		t.run(75, function()
			local p = ctx.Planes.list[1]
			for _, q in ctx.Planes.list do -- only the boss
				if q.team == 2 and q.alive then
					ctx.Planes.away(q.n)
				end
			end
			if p.alive then
				low = math.min(low, p.health / p.stats.health)
			end
			return false
		end)
		local own = 0
		for _, hit in t.hits do
			if hit.slot == 1 and hit.by == 0 then
				own += 1
				by[hit.weapon] = (by[hit.weapon] or 0) + 1
			end
		end
		local attacks = #t.all("attack")
		assert(attacks >= 5, id .. ": hardly any attacks: " .. attacks)
		assert(low >= Config.Rules.leastHealth[1] - 1e-6 or #t.downs > 0, "below the least")
		for _, d in t.downs do
			assert(d.slot ~= 1 or d.weapon == "crash" or d.weapon == "wall", "an attack finished a plane on Easy: " .. tostring(d.weapon))
		end
		local names = {}
		for name, n in by do
			table.insert(names, `{name} {n}`)
		end
		print(string.format("    %s: %d attacks, %d hits on one who does not dodge (%s), lowest health %.0f%%", id, attacks, own, table.concat(names, ", "), low * 100))
		assert(own > 0, id .. ": nothing ever hits")
		t.healthy()
	end
end)

-- Rexy goes after whoever hit him, 8 s, then leaves them alone; ice slows him; both ends work his place out alike
case("rexy", function()
	local t = Op.new(4)
	local h, ctx = t.h, t.ctx
	local OpRules = h.require("Shared/OpRules")
	local ann = t.person("Ann", 101)
	t.run(0.5)
	ctx.Profile.opHelp = function()
		return 2, 3
	end
	t.start(ann, "bigbones", 1)
	t.wait("fly", 20, 3)
	t.run(1.5)
	local last, lastAt, fastest = nil, nil, 0
	local from, len
	local moves, chased = 0, 0
	local shown = t.op("Move")
	t.run(60, function()
		local cf = OpRules.boss(ann.serverTime())
		if last then
			fastest = math.max(fastest, (cf.Position - last.Position).Magnitude / (h.now - lastAt))
		end
		last, lastAt = cf, h.now
		if t.op("Move") ~= shown then
			shown = t.op("Move")
			moves += 1
		end
		local m = ctx.Ops.active
		if m.chase ~= 0 then
			from = from or h.now
			chased = math.max(chased, h.now - from)
		else
			from = nil
		end
		return t.op("State") ~= "fly"
	end)
	assert(fastest < 40, "Rexy jumps: " .. fastest)
	assert(chased > 0.5 and chased <= 8.6, "chase of " .. chased)
	assert(moves < 60, "too chatty: " .. moves)
	print(string.format("    chased up to %.1f s, %d changes of course, top speed %.0f", chased, moves, fastest))
	t.healthy()
end)

-- Bosses take turns: shut, a hit is told and still takes a little; open, no attack begins; one opening never takes more than its share;
-- it always opens again; everything that is not the phase's target takes the whole hit; nothing of it is left after the end
case("turns", function()
	local t = Op.new(4)
	local h, ctx = t.h, t.ctx
	local Config = h.require("Shared/Config/Ops")
	local ann, ben = t.person("Ann", 101, { idle = true }), t.person("Ben", 102, { idle = true })
	local told = {}
	ann.onMessage = function(m)
		if m.kind == "TargetHit" then
			table.insert(told, m.data)
		end
	end
	t.run(0.5)
	ctx.Profile.opHelp = function()
		return 2, 3
	end
	t.start(ann, "toystorm", 1)
	t.wait("fly", 20, 3)
	ctx.Ops.robotHit = function() -- this is about people
		return 0
	end
	local at = ctx.Planes.list[1].state.position
	assert(t.op("Phase") == 1 and t.op("Open") == nil and t.op("OpenAt") == nil, "turrets are always open")
	local function hit(id, amount)
		local n = 0
		for _, target in h.require("Shared/TargetRules").list do
			n = if target.id == id then target.n else n
		end
		local e = ctx.Targets.byNumber[n]
		local before = e.health
		ctx.Targets.hurt(n, 1, amount, "pellet", at)
		t.run(0.3)
		return before - e.health, e
	end
	assert(math.abs(hit("turret1", 10) - 10) < 0.01, "a turret takes the whole hit")
	assert(#told == 1 and told[1].shut == nil)
	for i = 1, 3 do
		hit("turret" .. i, 5000)
	end
	t.run(0.3)
	assert(t.op("Phase") == 2 and t.op("Open") == false, "the gate starts shut")
	local due = t.op("OpenAt") - ann.serverTime()
	assert(due > 3 and due <= 5, "opens in " .. due)
	table.clear(told)
	assert(math.abs(hit("gate", 20) - 20 * Config.Rules.shutTakes) < 0.01, "shut takes a little")
	assert(#told == 1 and told[1].shut == true and told[1].damage > 0, "nobody said it is shut")
	-- somebody who joins now sees how it stands
	assert(t.ask(ben, "JoinMode"))
	assert(t.g.state.Op:GetAttribute("Open") == false and t.g.state.Op:GetAttribute("OpenAt") ~= nil)
	assert(t.run(5.5, function()
		return t.op("Open") == true
	end), "never opened")
	table.clear(told)
	assert(math.abs(hit("gate", 20) - 20) < 0.01 and told[1].shut == nil, "open takes all")
	-- left alone it opens and shuts for ever, never long shut
	local flips, shutFor, was, attacks = 0, 0, true, #t.all("attack")
	t.run(45, function()
		local open = t.op("Open")
		flips += if open ~= was then 1 else 0
		was = open
		shutFor = if open then 0 else shutFor + 1 / 60
		assert(shutFor < 5.3, "shut for too long")
		if #t.all("attack") > attacks then
			attacks = #t.all("attack")
			assert(not open, "an attack began while it was open")
		end
		return false
	end)
	assert(flips >= 5, "only " .. flips .. " turns")
	-- the core: one opening costs it 45%, whatever hits it
	assert(t.run(6, function()
		return t.op("Open") == true
	end))
	hit("gate", 5000)
	t.run(0.3)
	assert(t.op("Phase") == 3 and t.op("Open") == false)
	assert(t.run(6, function()
		return t.op("Open") == true
	end))
	local e = select(2, hit("core", 1))
	local full = e.full
	hit("core", full * 0.6)
	assert(e.alive and e.health >= full * (1 - 0.45 - 0.06), `one opening took it to {e.health / full}`)
	assert(t.op("Open") == false, "it should have snapped shut")
	-- half the squad leaves: the share is of the health it has now
	t.gone(ben)
	t.run(6, function()
		return t.op("Open") == true
	end)
	assert(math.abs(ctx.Ops.active.budget - e.full * 0.45) < 1, "budget")
	-- the end in the middle of a turn: nothing stays
	ctx.Ops.active.limit, ctx.Ops.active.overtime = 1, true
	t.run(1)
	assert(t.results[ann.player] and t.op("Open") == nil and t.op("OpenAt") == nil and t.op("State") == "over")
	t.healthy()
end)

-- Guarding: a bar for everybody, also for who joins late; planes shot down make it quicker; everybody gone ends it
case("hold", function()
	local t = Op.new(4)
	local h, ctx = t.h, t.ctx
	local rule = h.require("Shared/Config/Ops").Operations.bigbones.steps[1].hold
	local ann, ben = t.person("Ann", 101), t.person("Ben", 102, { idle = true })
	t.run(0.5)
	t.start(ann, "bigbones", 1)
	assert(t.run(90, function()
		return t.op("ShareKind") == "hold"
	end), "never came to the crane")
	local from = h.now
	assert(t.last("hold").seconds == rule.time and t.op("State") == "fly" and t.op("Boss") == rule.name and t.op("Text") == rule.text)
	t.run(3)
	assert(t.ask(ben, "JoinMode"))
	t.run(1)
	assert(t.op("ShareKind") == "hold" and t.op("Share") > 0.1 and t.op("Share") < 0.9 and (t.op("At") - h.require("Shared/Layout").Op.crane[1]).Magnitude < 2)
	local before = t.op("Share")
	for _, p in ctx.Planes.list do -- one of theirs
		if p.team == 2 and p.alive then
			p.protectedUntil = 0
			ctx.Planes.hurt(p.n, 1, 1000, "pellet", p.state.position)
			break
		end
	end
	t.run(0.1)
	assert(t.op("Share") >= before + rule.quicker / rule.time - 0.03, "a plane down did not count")
	assert(t.run(rule.time, function()
		return t.op("State") == "payoff"
	end) and h.now - from <= rule.time + 0.5, "guarding went on")
	t.wait("fly", 10, 2)
	assert(t.op("ShareKind") == "" and t.op("Open") == nil)
	t.gone(ben)
	-- again, and all leave in the middle
	t.start(ann, "bigbones", 1)
	assert(t.run(90, function()
		return t.op("ShareKind") == "hold"
	end))
	t.gone(ann)
	t.run(2)
	assert(t.g.state:GetAttribute("Mode") == "Hangar" and t.op("ShareKind") == "" and ctx.Ops.active == nil, "still guarding")
	t.healthy()
end)
print("op_rules: ok")
