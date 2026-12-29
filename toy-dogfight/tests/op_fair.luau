--!nocheck
-- What people try, on purpose or by accident: restarting for the golden toy, losing for coins, coming late, coming back for a new plane,
-- pressing first on somebody else's results, a slow save, another server that cannot be reached.
local process = require("@lune/process")
local serde = require("@lune/serde")
local Op = require("./lib/op")
local only = process.args[1]
local function case(name, fn)
	if not only or only == name then
		fn()
		print("  " .. name .. ": ok")
	end
end
local IDLE = { idle = true }
local function coins(t, me)
	return t.ctx.Profile.get(me.player).parts
end
local function veteran(t, me)
	local d = t.ctx.Profile.get(me.player)
	d.stats.op, d.stats.match = 9, 1
	d.ops.toystorm = { stars = { 3, 3, 3 }, best = { 100, 100, 100 }, fails = { 0, 0, 0 }, step = { 0, 0, 0 } }
end
local function paidFor(result, reason)
	for _, row in result.rewards.rows do
		if row.reason == reason then
			return row.parts
		end
	end
	return 0
end
local function over(t, me, success) -- the mission ends now
	local m = t.ctx.Ops.active
	m.limit, m.overtime = m.seconds, not success
	t.results[me.player] = nil
	if success then
		m.step, m.state, m.since = 3, "payoff", -1e9
	end
	assert(t.run(5, function()
		return t.results[me.player] ~= nil
	end), "never ended")
	return t.results[me.player]
end
local function work(t, me, n)
	for _ = 1, n do
		t.ctx.Ops.count(me.slot(), "smash")
	end
end
local function crash(t, n, amount)
	local p = t.ctx.Planes.list[n]
	p.protectedUntil = 0
	t.ctx.Planes.hurt(n, 0, amount, "crash", p.state.position)
end

case("golden", function()
	local t = Op.new(5)
	local ctx = t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(1)
	veteran(t, ann)
	local from = coins(t, ann)
	local function find()
		t.start(ann, "toystorm", 1)
		t.wait("fly", 25, 1)
		ctx.Ops.active.twist = nil -- Gold Rush is below
		ctx.Ops.active.golden = { ctx.Planes.list[1].state.position }
		t.run(0.1)
		assert(ctx.Ops.active.goldenFound and t.op("Golden") == nil)
	end
	for _ = 1, 3 do
		find()
		t.run(1.2)
	end
	assert(coins(t, ann) == from, "paid for finding it and restarting")
	assert(over(t, ann).rewards.parts == 0, "paid without doing anything")
	t.run(1.2)
	find()
	work(t, ann, 5)
	local quick = over(t, ann)
	assert(quick.rewards.parts < 25, "an instant fail with the golden toy pays " .. quick.rewards.parts)
	t.run(1.2)
	find()
	work(t, ann, 5)
	local won = over(t, ann, true)
	assert(paidFor(won, "golden") == 50, "the golden toy pays " .. paidFor(won, "golden") .. " with a win")
	assert(coins(t, ann) - from >= quick.rewards.parts + won.rewards.parts)
	t.healthy()
end)

-- Gold Rush: three toys, 20 each, only at the end, by the same rules as the one toy
case("rush", function()
	local t = Op.new(5)
	local ctx = t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(1)
	veteran(t, ann)
	local function find(toys)
		repeat
			t.start(ann, "toystorm", 1)
			t.wait("fly", 25, 1)
			t.run(1.2)
		until t.op("Twist") == "gold"
		assert(t.op("Golden") and t.op("Golden2") and t.op("Golden3") and t.op("Golden") ~= t.op("Golden2") and t.op("Golden2") ~= t.op("Golden3"))
		for i = 1, toys do
			ctx.Ops.active.golden[i] = ctx.Planes.list[1].state.position
			t.run(0.1)
		end
		assert((t.op("Golden") == nil) == (toys >= 1) and (t.op("Golden2") == nil) == (toys >= 2) and t.op("Golden3") ~= nil)
	end
	local from = coins(t, ann)
	find(2)
	assert(coins(t, ann) == from, "paid at once")
	assert(over(t, ann).rewards.parts == 0, "paid without doing anything")
	find(2)
	work(t, ann, 5)
	assert(paidFor(over(t, ann), "golden") <= 5, "an instant fail pays for the toys")
	find(1)
	work(t, ann, 5)
	assert(paidFor(over(t, ann, true), "golden") == 20)
	find(2)
	work(t, ann, 5)
	ctx.Ops.active.golden[3] = ctx.Planes.list[1].state.position
	t.run(0.1)
	local r = over(t, ann, true)
	assert(paidFor(r, "golden") == 60 and r.twist == "gold", "all three: " .. paidFor(r, "golden"))
	t.healthy()
end)

-- Mercy lets robots finish what somebody has begun: one shot and then hands off does not win a mission
case("lean", function()
	local t = Op.new(5)
	local ctx = t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(1)
	veteran(t, ann)
	local from = coins(t, ann)
	t.start(ann, "toystorm", 1)
	t.wait("fly", 25, 1)
	for n, e in ctx.Targets.byNumber do
		if e.target.id == "light1" then
			ctx.Targets.hurt(n, 1, 1, "pellet", ctx.Planes.list[1].state.position)
		end
	end
	local furthest = 1
	t.run(420, function()
		ann.send("Here", "ToyStore") -- a hand on the phone, so the seat stays
		furthest = math.max(furthest, t.op("Step") or 1)
		return t.results[ann.player] ~= nil or ctx.Ops.active == nil
	end)
	local r = t.results[ann.player]
	assert(furthest <= 2 and not (r and r.success), "robots won it: step " .. furthest)
	print("    one hit, then nothing: step " .. furthest .. ", " .. (if r then paidFor(r, "op") else 0) .. " coins for the mission, " .. coins(t, ann) - from .. " in all")
	assert(not r or paidFor(r, "op") < t.h.require("Shared/Config/Ops").Pay.win[1] * 0.6, "it pays like a mission")
	t.healthy()
end)

case("late", function()
	local t = Op.new(5)
	local ctx = t.ctx
	local ann, ben, cat = t.person("Ann", 101, IDLE), t.person("Ben", 102, IDLE), t.person("Cat", 103, IDLE)
	t.run(1)
	t.start(ann, "toystorm", 1)
	t.wait("fly", 25, 1)
	t.run(12)
	work(t, ann, 30)
	ctx.Ops.active.goldenFound = true
	assert(t.ask(ben, "JoinMode"))
	assert(t.ask(cat, "JoinMode"))
	t.run(2)
	work(t, ben, 3) -- a little
	work(t, cat, 15) -- a good part of it, in the same time
	local a = over(t, ann, true)
	local b, c = t.results[ben.player], t.results[cat.player]
	assert(a.success and a.stars == 3 and a.rewards.parts > 100, a.stars)
	assert(b.success and b.stars == 1 and b.got.done and not b.got.quick and b.rewards.parts == 0, `late, little work: {b.stars} stars, {b.rewards.parts} coins`)
	assert(ctx.Profile.get(ben.player).ops.toystorm.stars[1] == 1, "the story does not go on for the late one")
	assert(c.stars == 3 and c.rewards.parts > 100, "late, but did half as much as the best")
	t.healthy()
end)

case("lose", function() -- crashing on purpose against playing
	local t = Op.new(5)
	local h, ctx = t.h, t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(1)
	veteran(t, ann)
	local paid, at0 = 0, h.now -- by the missions; medals and goals come once
	for _ = 1, 3 do
		t.results[ann.player] = nil
		t.start(ann, "toystorm", 3)
		t.wait("fly", 25, 1)
		work(t, ann, 3)
		local at = 0
		assert(t.run(200, function()
			if ctx.Planes.list[1].alive and h.now >= at then
				at = h.now + 1.2
				crash(t, 1, 35)
			end
			return t.results[ann.player] ~= nil
		end))
		assert(t.results[ann.player].reason == "planes")
		paid += t.results[ann.player].rewards.parts
	end
	local rate = paid / (h.now - at0) * 60
	print(`    losing on purpose: {math.floor(rate)} coins a minute`)
	assert(rate < 55, "losing on purpose pays " .. rate .. " a minute")
	t.start(ann, "toystorm", 3)
	t.wait("fly", 25, 1)
	work(t, ann, 3)
	assert(not t.run(121, function()
		return t.op("State") ~= "fly"
	end), "over early")
	local honest = over(t, ann)
	assert(honest.rewards.parts >= 100, "two minutes of trying pay only " .. honest.rewards.parts)
	t.healthy()
end)

case("spare", function()
	local t = Op.new(5)
	local h, ctx = t.h, t.ctx
	local ann, ben = t.person("Ann", 101, IDLE), t.person("Ben", 102, IDLE)
	t.run(1)
	t.start(ann, "toystorm", 2)
	t.ask(ben, "JoinMode")
	t.wait("fly", 25, 1)
	local function back()
		h.fire(ben.player, "Leave")
		t.run(1.2)
		t.ask(ben, "JoinMode")
		t.run(3)
	end
	local seat = ctx.Slots.list[3]
	back()
	assert(seat.attrs.Spare == 4, "leaving with a whole plane costs nothing")
	local planes = 0
	while ctx.Planes.list[3].alive and planes < 9 do
		planes += 1
		crash(t, 3, 20)
		back()
	end
	assert(planes == 5 and seat.attrs.Out, `{planes} planes on Hard, Out {seat.attrs.Out}`)
	t.healthy()
end)

case("results", function()
	local t = Op.new(5)
	local h, state = t.h, t.g.state
	local ann, ben, dan = t.person("Ann", 101, IDLE), t.person("Ben", 102, IDLE), t.person("Dan", 104, IDLE)
	t.run(1)
	t.start(ann, "toystorm", 1)
	t.wait("fly", 25, 1)
	over(t, ann)
	local id = state:GetAttribute("MatchId")
	local function changed()
		return state:GetAttribute("MatchId") ~= id
	end
	assert(t.ask(dan, "StartOp", { id = "rubberduck", level = 3 }))
	assert(not t.run(10, changed), "a stranger chose the next mission")
	assert(dan.slot() == 3, "he waits in a seat")
	assert(t.ask(ann, "StartOp", { id = "bigbones", level = 1 }))
	t.run(1)
	assert(t.op("Id") == "bigbones" and ann.slot() == 1 and dan.slot(), "they go together, where Ann says")
	-- the crew leaves: who waits flies what he asked for
	t.wait("fly", 25, 1)
	t.gone(dan)
	t.run(1)
	over(t, ann)
	assert(t.ask(ben, "StartOp", { id = "rubberduck", level = 1 }))
	t.run(2)
	h.fire(ann.player, "Leave")
	t.run(2)
	assert(state:GetAttribute("Mode") == "Op" and t.op("Id") == "rubberduck" and ben.slot() == 1, `left alone with {t.op("Id")}`)
	-- the same with JOIN: the mission of the others
	t.wait("fly", 25, 1)
	over(t, ben)
	assert(t.ask(ann, "JoinMode"))
	t.run(1)
	t.gone(ben)
	t.run(2)
	assert(t.op("Id") == "rubberduck" and ann.slot() == 1 and t.op("State") ~= "over", "JOIN led nowhere")
	t.wait("fly", 25, 1)
	-- a crew that does nothing does not hold anybody up for ever
	over(t, ann)
	local eve = t.person("Eve", 105, IDLE)
	t.run(1)
	id = state:GetAttribute("MatchId")
	assert(t.ask(eve, "StartOp", { id = "toystorm", level = 1 }))
	assert(not t.run(18, changed))
	assert(t.run(12, changed), "waits for ever")
	-- the fourth: waits for a seat, and gets one
	local fay, gus = t.person("Fay", 106, IDLE), t.person("Gus", 107, IDLE)
	t.run(1.2)
	for _, me in { ann, fay, gus } do
		t.ask(me, "JoinMode")
	end
	assert(eve.slot() and ann.slot() and fay.slot() and not gus.slot())
	t.wait("fly", 25, 1)
	over(t, eve)
	assert(t.ask(eve, "StartOp", { id = "toystorm", level = 1 }))
	t.run(8)
	assert(t.op("State") ~= "over" and eve.slot() == 1 and gus.slot(), "forgotten in the queue")
	t.healthy()
end)

case("joinidle", function() -- JOIN on somebody who is away at the results
	local t = Op.new(5)
	local h, state = t.h, t.g.state
	local ann, ben = t.person("Ann", 101, IDLE), t.person("Ben", 102, IDLE)
	t.run(1)
	t.start(ann, "bigbones", 1)
	t.wait("fly", 25, 1)
	over(t, ann)
	local id, from = state:GetAttribute("MatchId"), h.now
	assert(t.ask(ben, "JoinMode"))
	assert(t.run(40, function()
		return state:GetAttribute("MatchId") ~= id
	end), "waits for ever")
	assert(h.now - from > 19 and h.now - from < 28, "after " .. h.now - from)
	assert(t.op("Id") == "toystorm" and t.op("Level") == 1 and ben.slot() == 1 and ann.slot() == nil, "the next mission in Ben's list")
	t.healthy()
end)

case("card", function() -- nobody takes off under the briefing, and nobody holds the others up
	local t = Op.new(5)
	local h, ctx = t.h, t.ctx
	local ann, ben = t.person("Ann", 101, { idle = true, late = 1e9 }), t.person("Ben", 102, { idle = true, late = 1e9 })
	t.run(1)
	local function up(n)
		return function()
			return t.op("State") == "fly" and ctx.Planes.list[n].alive
		end
	end
	t.start(ann, "toystorm", 1)
	ann.send("Here", "film")
	for round = 1, 2 do -- the second time the map is there already
		assert(not t.run(5.5, up(1)), "took off under the card, round " .. round)
		ann.send("Here", "ToyStore")
		assert(t.run(0.5, up(1)), "still waits, round " .. round)
		if round == 1 then
			t.run(4)
			t.start(ann, "toystorm", 1)
			ann.send("Here", "film")
		end
	end
	-- a late one reads the card too
	assert(t.ask(ben, "StartOp", { id = "toystorm", level = 1 }))
	ben.send("Here", "ToyStore")
	t.run(0.3)
	ben.send("Here", "film")
	assert(not t.run(3, up(3)), "a late one took off under the card")
	ben.send("Here", "ToyStore")
	assert(t.run(0.5, up(3)))
	-- two: one never closes it
	over(t, ann)
	for _, me in { ann, ben } do
		assert(t.ask(me, "StartOp", { id = "toystorm", level = 1 }))
	end
	t.run(0.2)
	ann.send("Here", "film")
	ben.send("Here", "film")
	t.run(1)
	ann.send("Here", "ToyStore")
	local from = h.now
	assert(t.run(12, up(1)), "stalled")
	assert(h.now - from > 5 and h.now - from < 8.5, "after " .. h.now - from)
	assert(not ctx.Planes.list[3].alive and not t.run(3, up(3)), "his plane waits for him")
	ben.send("Here", "ToyStore")
	assert(t.run(0.5, up(3)))
	t.healthy()
end)

case("try", function()
	local t = Op.new(5)
	local ctx = t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(1)
	local own = ctx.Profile.flyingPlane(ann.player)
	assert(own ~= "talon" and t.ask(ann, "TryPlane", { planeId = "talon" }))
	local function flying()
		return ctx.Slots.list[1].attrs.PlaneId
	end
	t.start(ann, "toystorm", 1)
	t.wait("fly", 25, 1)
	for _ = 1, 4 do -- all of the mission, after every crash
		t.run(14)
		assert(flying() == "talon", "taken away in the middle: " .. flying())
		crash(t, 1, 1e4)
		t.run(6)
	end
	assert(flying() == "talon")
	over(t, ann)
	t.run(1)
	t.start(ann, "toystorm", 1)
	t.wait("fly", 25, 1)
	assert(flying() == own, "a second mission in " .. flying())
	assert(not t.ask(ann, "TryPlane", { planeId = "talon" }), "twice a day")
	t.healthy()
end)

case("ice", function() -- a client that flies on at full speed gets nowhere with it
	local t = Op.new(5)
	local h, ctx = t.h, t.ctx
	local V, Snapshot = h.env.Vector3, h.require("Shared/Snapshot")
	local ann = t.person("Ann", 101, { idle = true, latency = 0.15 })
	t.run(1)
	t.ask(ann, "StartBattle")
	assert(t.run(60, function()
		return ctx.Match.phase == "Playing"
	end))
	t.run(6)
	local n = ann.slot()
	local p = ctx.Planes.list[n]
	local function ice()
		p.protectedUntil, p.health = 0, 1e4
		assert(ctx.Planes.hurt(n, n % 2 + 1, 1, "lolly", p.state.position, nil, 0.4))
	end
	-- the real client over a slow line: never refused
	for _ = 1, 3 do
		local before = ctx.Planes.rejected
		ice()
		t.run(6)
		assert(p.alive and ctx.Planes.rejected == before, `{ctx.Planes.rejected - before} updates of an honest client refused`)
	end
	ann.silent = true
	local Collide = h.require("Shared/Collide")
	local UP = V.new(0, 20, 0)
	for _, nav in h.require("Shared/Layout").Nav do -- room above and below
		if not Collide.blocked(nav.position - UP, nav.position + UP) then
			p.base, p.state.position = nav.position, nav.position
			break
		end
	end
	-- up and down on the spot, told to the server directly: only the way flown matters
	local function fly(seconds, speed, slowAfter)
		p.reserve, p.health = 1e6, 1e4
		local wrong, from, i, way = ctx.Planes.rejected, h.now, 0, 0
		local s = table.clone(p.state)
		while h.now - from < seconds do
			i += 1
			s.speed = if slowAfter and h.now - from > slowAfter then speed * 0.6 else speed
			s.position = p.base + V.new(0, s.speed / 20 * (if i // 4 % 2 == 0 then 1 else -1), 0)
			local base = p.base
			h.fire(ann.player, "State", Snapshot.packOwn(s, h.epoch + h.now, { crash = 0 }))
			way += (p.base - base).Magnitude
			t.run(1 / 20)
		end
		return ctx.Planes.rejected - wrong, way
	end
	local fast = p.stats.speed * h.require("Shared/Config/Flight").Handling.fast
	fly(0.5, fast)
	assert(fly(2, fast) == 0, "full speed is allowed")
	ice()
	local honest = fly(2.4, fast, 0.35)
	assert(honest == 0, `{honest} updates of an honest client refused`)
	fly(6, fast)
	ice()
	fly(0.4, fast)
	local cheat, way = fly(2.1, fast)
	local got = way / (fast * 2.1)
	print(`    ignoring the ice: {cheat} updates refused, {math.floor(got * 100)}% of the way`)
	assert(cheat >= 3 and got < 0.85, "ice can be ignored")
	assert(#h.errors == 0, h.errors[1])
end)

case("still", function() -- nobody touches anything: a locked screen, a long film
	local t = Op.new(5)
	local h, ctx = t.h, t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(1)
	local from
	local function until_(what, seconds)
		t.notes = {}
		assert(t.run(seconds, what), "never")
		return h.now - from
	end
	local function said(text)
		return function()
			return t.notes[1] and string.find(t.notes[1].text, text) ~= nil
		end
	end
	local function away()
		return ctx.Match.mode == "Hangar"
	end
	for _, locked in { true, false } do -- no word from their client at all; or it says: no input
		t.start(ann, "toystorm", 1)
		t.wait("fly", 25, 1)
		ann.silent, ann.inactive, from = locked, true, h.now
		local warned = until_(said("Still there"), 80)
		assert(warned > 73 and warned < 78, "warned after " .. warned)
		local left = until_(away, 20)
		assert(left > 89 and left < 93 and said("Tap PLAY")(), "left after " .. left)
		assert(ann.slot() == nil)
		t.run(1)
	end
	-- moving after the warning keeps the seat
	t.start(ann, "toystorm", 1)
	t.wait("fly", 25, 1)
	from = h.now
	until_(said("Still there"), 80)
	ann.inactive = false
	t.run(2)
	ann.inactive = true
	assert(not t.run(60, away), "gone although she moved")
	h.fire(ann.player, "Leave")
	t.run(1.2)
	-- a film that lasts and lasts
	ann.options.late = 1e9
	t.start(ann, "rubberduck", 1)
	t.run(0.5)
	ann.send("Here", "film")
	t.wait("fly", 60, 1)
	assert(not t.run(120, away), "taken away from a film")
	t.healthy()
end)

-- Other servers and slow saves -----------------------------------------------------------------------------------------------
local function save(lock)
	local won = { toystorm = { stars = { 3, 1, 0 }, best = { 100, 200, 0 }, fails = { 0, 0, 0 }, step = { 0, 0, 0 } } }
	return serde.encode("json", { v = 4, lock = lock, data = { parts = 500, xp = 3000, ops = won, stats = { op = 4 } } })
end
local function world(o)
	local sent, cloud, list = {}, {}, {}
	local t = Op.new(5, function(h)
		local P = h.require("Shared/Config/Places")
		P.Ops, P.Battle = 11, 22
		h.env.game.PlaceId = o.place or 0
		h.services.TeleportService = {
			TeleportInitFailed = {
				Connect = function(_, fn)
					table.insert(list, fn)
				end,
			},
			TeleportAsync = function(_, place, players, options)
				table.insert(sent, { place = place, who = players[1].Name, data = options.data })
				assert(not o.fail, "teleport down")
			end,
		}
		local I = h.env.Instance
		h.env.Instance = setmetatable({
			new = function(class, ...)
				if class ~= "TeleportOptions" then
					return I.new(class, ...)
				end
				return {
					SetTeleportData = function(self, data)
						self.data = data
					end,
				}
			end,
		}, { __index = I })
		h.services.DataStoreService = {
			GetDataStore = function()
				return {
					UpdateAsync = function(_, key, fn)
						h.env.task.wait(0.2)
						local new = fn(cloud[key] and serde.decode("json", cloud[key]))
						if new ~= nil then
							cloud[key] = serde.encode("json", new)
						end
						return new
					end,
				}
			end,
		}
	end, o.mode)
	t.sent, t.cloud = sent, cloud
	function t.refuse(me, result)
		for _, fn in list do
			t.h.spawn(fn, me.player, result or "Failure", "no servers", 22)
		end
	end
	function t.held(sure) -- another server still has their save
		cloud.u_101 = save({ id = "old/1", at = t.h.epoch + t.h.now + (sure and 1e6 or 0) })
	end
	return t
end

case("arrive", function() -- the wish waits for the save
	for _, comes in { true, false } do
		local t = world({ place = 11 })
		local h, ctx = t.h, t.ctx
		t.held(true)
		local ann = t.person("Ann", 101, IDLE)
		rawset(ann.player, "GetJoinData", function()
			return { TeleportData = { what = "StartOp", id = "rubberduck", level = 1 } }
		end)
		t.run(0.3)
		h.fire(ann.player, "Ready")
		assert(ctx.Profile.status(ann.player) == "loading" and ctx.Match.mode == "Hangar")
		t.run(1)
		if comes then
			t.cloud.u_101 = save(nil)
		end
		t.run(14)
		local said = t.travel[1]
		if comes then
			assert(ctx.Match.mode == "Op" and t.op("Id") == "rubberduck" and ann.slot() == 1, "the wish was lost: " .. ctx.Match.mode)
			assert(said.kind == "Arrived")
		else -- never comes: she is told
			assert(ctx.Profile.status(ann.player) == "temporary" and ctx.Match.mode == "Hangar")
			assert(said and said.kind == "Travel" and said.away == false and #said.text > 5, "silence")
		end
		assert(#h.errors == 0, h.errors[1])
	end
end)

case("play", function() -- PLAY before the save is there
	for _, how in { "Play", "StartOp" } do
		local t = world({})
		t.held(true)
		local ann = t.person("Ann", 101, IDLE)
		t.run(0.3)
		if how == "Play" then
			t.h.fire(ann.player, "Play")
		else
			t.ask(ann, "StartOp", { id = "toystorm", level = 1 })
		end
		t.run(1)
		assert(t.ctx.Match.mode == "Hangar")
		t.cloud.u_101 = save(nil)
		t.run(6)
		assert(t.ctx.Match.mode == "Op" and ann.slot() == 1, "nothing came of it")
		assert(t.op("First") == false, "a veteran gets the first flight")
		assert(t.op("Id") == (if how == "Play" then "rubberduck" else "toystorm"), t.op("Id"))
	end
	local t = world({}) -- somebody new still gets it
	local ann = t.person("Ann", 101, IDLE)
	t.h.fire(ann.player, "Play")
	t.run(2)
	assert(t.op("Id") == "toystorm" and t.op("First") == true)
	t = world({}) -- and a save that cannot be read is no reason for the lesson
	t.held(true)
	ann = t.person("Ann", 101, IDLE)
	t.h.fire(ann.player, "Play")
	t.run(14)
	assert(t.ctx.Profile.status(ann.player) == "temporary" and t.op("Id") == "toystorm" and t.op("First") == false)
end)

case("twice", function() -- the first flight that starts by itself, and a press on PLAY: one mission
	for _, second in { "StartOp", "Play" } do
		local t = Op.new(5)
		local h, state = t.h, t.g.state
		local ann = t.person("Ann", 101, { idle = true, late = 0 })
		ann.send("Here", "ToyStore")
		t.run(1)
		local before = state:GetAttribute("MatchId") or 0
		local wish = { id = "toystorm", level = 1 }
		assert(t.ask(ann, "StartOp", wish))
		assert(t.run(2.5, function()
			return state:GetAttribute("Phase") == "Playing"
		end), "the first flight should be up already")
		for _ = 1, 2 do
			if second == "StartOp" then
				assert(t.ask(ann, "StartOp", wish), "the second press is fine too")
			else
				h.fire(ann.player, "Play")
			end
			t.run(0.2)
		end
		assert(state:GetAttribute("MatchId") == before + 1 and #t.all("brief") == 1, `{state:GetAttribute("MatchId") - before} starts`)
		t.run(4)
		assert(t.ask(ann, "StartOp", wish)) -- later it is a wish to begin again
		assert(state:GetAttribute("MatchId") == before + 2)
		t.healthy()
	end
end)

case("battle", function() -- a Battle server whose journeys fail
	local t = world({ place = 22, fail = true, mode = "Battle" })
	local h, ctx = t.h, t.ctx
	local ann = t.person("Ann", 101, IDLE)
	t.run(2)
	assert(ctx.Match.mode == "Battle")
	assert(t.ask(ann, "StartOp", { id = "toystorm", level = 1 }))
	t.run(3)
	assert(ctx.Match.mode == "Op" and #t.sent == 1, "flies it here instead")
	t.gone(ann)
	t.run(3)
	assert(ctx.Match.mode == "Battle", "a Battle server became " .. ctx.Match.mode)
	local ben = t.person("Ben", 102, IDLE)
	t.run(2)
	assert(t.ask(ben, "StartBattle"))
	assert(ben.slot() and #t.sent == 1, "sent away from a Battle server")
	t.gone(ben)
	local cat = t.person("Cat", 103, IDLE) -- and by asking: from the mission straight back
	t.run(3)
	assert(t.ask(cat, "StartOp", { id = "toystorm", level = 1 }))
	t.run(3)
	assert(t.ask(cat, "StartBattle"))
	t.run(1)
	assert(ctx.Match.mode == "Battle" and cat.slot() and #t.sent == 2)
	assert(#h.errors == 0, h.errors[1])
end)

case("travel", function() -- Roblox says no after the call
	local t = world({ place = 11 })
	local h = t.h
	local ann = t.person("Ann", 101, IDLE)
	t.run(2)
	h.fire(ann.player, "Ready")
	t.refuse(ann) -- out of nowhere: nothing
	local ok, _, r = t.ask(ann, "StartBattle")
	assert(ok and r.away and #t.sent == 1)
	assert(t.ask(ann, "StartBattle") and #t.sent == 1, "one journey at a time")
	t.refuse(ann, h.env.Enum.TeleportResult.IsTeleporting)
	t.run(3)
	assert(#t.sent == 1 and #t.travel == 0)
	t.refuse(ann)
	t.run(3)
	assert(#t.sent == 2 and t.sent[2].place == 22 and t.sent[2].data.what == "StartBattle", "not tried again")
	assert(t.travel[1].away == true)
	t.refuse(ann)
	t.run(5)
	assert(#t.sent == 2 and #t.travel == 2 and t.travel[2].away == false and t.travel[2].text, "a clear word, once")
	assert(t.ask(ann, "StartBattle") and #t.sent == 3, "she can ask again")
	t.refuse(ann)
	t.gone(ann)
	t.run(5)
	assert(#t.sent == 3 and #h.errors == 0, h.errors[1])
end)
print("op_fair: ok")
