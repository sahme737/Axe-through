--!nocheck
-- The real server in the harness: house, 12 seats, everything. Bots only until a test seats people.
local H = require("../../tools/harness")
local Game = {}

function Game.new(options)
	local h = H.new({ side = "server", quiet = options and options.quiet, seed = options and options.seed })
	local g = { h = h, ctx = {}, count = {}, games = {} }
	if options and options.before then
		options.before(h)
	end
	h.bootServer(options and options.mode)
	for _, name in { "Slots", "Planes", "Weapons", "Pickups", "Rooms", "Train", "Match", "Bots", "Profile", "Goals", "Social", "Kits", "Shop", "Moments", "Secrets", "Targets", "Bases", "Toys", "Batteries", "Jobs", "Ops" } do
		g.ctx[name] = h.require("Server/Services/" .. name)
	end
	g.state = h.game:GetService("ReplicatedStorage").MatchState
	-- keep only what the test wants of the outgoing messages, or five minutes of them fill the memory
	function g.drain(fn)
		for _, m in h.sent do
			local kind = m.name == "Game" and m.args[1] or m.name
			g.count[kind] = (g.count[kind] or 0) + 1
			if fn then
				fn(kind, m.name == "Game" and m.args[2] or m.args[1], m)
			end
		end
		table.clear(h.sent)
	end
	function g.healthy()
		assert(#h.errors == 0, "error in a game thread: " .. tostring(h.errors[1]))
		assert(g.ctx.Match.faults == 0, "faults in the server loop: " .. tostring((h.warnings or {})[1]))
	end
	return g
end

-- A person: flies their own plane with the client's own code, over a line with `latency` seconds each way.
--   me.steer(state, dt) -> FlightInput decides; me.fire(origin, dir, time) shoots; me.view() -> what is on their screen
function Game.pilot(g, name, id, latency)
	local h, ctx = g.h, g.ctx
	local env = h.env
	local Flight, Snapshot, Collide = h.require("Shared/Flight"), h.require("Shared/Snapshot"), h.require("Shared/Collide")
	local RoomRules, Config = h.require("Shared/RoomRules"), h.require("Shared/Config/Flight")
	local me = { latency = latency or 0, snaps = {}, sendAt = 0, corrections = 0, crash = 0, out = {}, inbox = {} }
	me.player = h.addPlayer(name, id)
	local none = { steer = env.Vector2.zero, boost = false, roll = 0, brake = false }
	function me.steer()
		return none
	end
	function me.slot()
		return ctx.Slots.of(me.player)
	end
	local function up(...)
		table.insert(me.out, { at = h.now + me.latency, args = table.pack(...) })
	end
	me.send = up
	function me.serverTime()
		return h.epoch + h.now
	end
	function me.renderTime() -- the moment of the picture on screen
		return me.serverTime() - me.latency - Config.Net.interpolation
	end
	function me.see(n) -- position and velocity as drawn
		local t = me.renderTime()
		for i = #me.snaps, 2, -1 do
			local a, b = me.snaps[i - 1], me.snaps[i]
			if a.time <= t and t <= b.time and a[n] and b[n] then
				local u = (t - a.time) / (b.time - a.time)
				return a[n].position + (b[n].position - a[n].position) * u, Flight.direction(b[n].yaw, b[n].pitch) * b[n].speed
			end
		end
		return nil
	end
	function me.hear(kind, data, m) -- pass every message of g.drain here
		if m.to == "all" or m.to == me.player then
			table.insert(me.inbox, { at = h.now + me.latency, kind = kind, data = data, args = m.args })
		end
	end
	function me.step(dt)
		while me.inbox[1] and me.inbox[1].at <= h.now do
			local m = table.remove(me.inbox, 1)
			if m.kind == "Snapshot" then
				local time, list = Snapshot.unpackAll(m.data)
				local snap = { time = time }
				for _, p in list do
					snap[p.slot] = p
				end
				table.insert(me.snaps, snap)
				if #me.snaps > 20 then
					table.remove(me.snaps, 1)
				end
			elseif m.kind == "Correct" then
				me.state = Flight.new(m.args[1], m.args[2])
				me.corrections += 1
			elseif m.kind == "Down" and m.data.slot == me.slot() then
				me.state = nil
			elseif m.kind == "Hit" and me.state and m.data.slot == me.slot() and m.data.weapon == "ram" then
				Flight.push(me.state, (me.state.position - m.data.pos).Unit * 32)
			end
			if m.kind == "Hit" and me.state and m.data.slot == me.slot() and m.data.slow then
				Flight.freeze(me.state, m.data.slow)
			end
			if me.onMessage then
				me.onMessage(m)
			end
		end
		local s, n = me.state, me.slot()
		if s and n then
			local stats = ctx.Planes.list[n].stats
			local c = Flight.step(s, me.steer(s, dt), stats, dt, Collide.cast, nil)
			if c then
				me.crash = math.max(me.crash, c.speed)
			end
			if h.now >= me.sendAt and not me.silent then
				me.sendAt = math.max(me.sendAt + 1 / Config.Net.sendRate, h.now)
				if not (me.loss and me.random:NextNumber() < me.loss) then
					up("State", Snapshot.packOwn(s, me.serverTime(), { crash = me.crash, active = not me.inactive }))
					me.crash = 0
				end
			end
		end
		while me.out[1] and me.out[1].at <= h.now do
			local m = table.remove(me.out, 1)
			if me.player.Parent then
				h.fire(me.player, table.unpack(m.args, 1, m.args.n))
			end
		end
	end
	me.random = env.Random.new(id)
	return me
end

return Game
