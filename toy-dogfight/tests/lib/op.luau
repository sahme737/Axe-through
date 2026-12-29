--!nocheck
-- What the mission tests share: a server that starts in the hangar, people, and a log of every "Op" message.
--   local t = Op.new(seed); t.person(name, id, options) -> an Ace; t.run(seconds, untilFn?) ; t.start(person, id, level) ; t.log ; t.last(state) ; t.op(key)
local Game, Ace = require("./game"), require("./ace")
local Op = {}

function Op.new(seed, before, mode) -- before(h): changes to the world before the server starts
	local g = Game.new({ seed = seed or 3, mode = mode or "Hangar", before = before })
	local t = { g = g, h = g.h, ctx = g.ctx, people = {}, log = {}, results = {}, hits = {}, downs = {}, broken = {}, shots = 0, travel = {}, most = 0, calls = {} }
	local h, ctx = g.h, g.ctx
	local levels = h.require("Shared/Config/Ops").Levels
	h.step(1 / 60, 30)
	function t.person(name, id, options)
		local me = Ace.new(g, name, id, options)
		table.insert(t.people, me)
		return me
	end
	function t.gone(me)
		table.remove(t.people, table.find(t.people, me))
		h.removePlayer(me.player)
	end
	function t.op(key)
		return g.state.Op:GetAttribute(key)
	end
	function t.ask(me, action, args)
		local r = h.invoke(me.player, "Action", action, args or {})
		return r and r.ok, r and r.error, r
	end
	function t.start(me, id, level)
		ctx.Profile.opOpen = function() -- what is open is checked in tests/op_saves
			return true
		end
		local ok, why = t.ask(me, "StartOp", { id = id, level = level or 1 })
		assert(ok, why)
	end
	function t.run(seconds, done)
		for _ = 1, math.ceil(seconds * 60) do
			h.step(1 / 60)
			g.drain(function(kind, data, m)
				if kind == "Op" then
					data.t = h.now
					table.insert(t.log, data)
				elseif kind == "OpResults" then
					t.results[m.to] = data
				elseif kind == "Hit" then
					data.t = h.now
					table.insert(t.hits, data)
				elseif kind == "Down" then
					data.t = h.now
					table.insert(t.downs, data)
				elseif kind == "TargetDown" and data.n > 300 then
					data.t = h.now
					table.insert(t.broken, data)
				elseif kind == "Shot" and data.slot ~= 0 then
					t.shots += 1
					t.shotAt = h.now
				elseif kind == "Travel" or kind == "Arrived" then
					data.kind, data.to = kind, m.to
					table.insert(t.travel, data)
				elseif kind == "Notice" and t.notes then
					table.insert(t.notes, data)
				elseif kind == "Call" then
					table.insert(t.calls, data)
				end
				for _, me in t.people do
					me.hear(kind, data, m)
				end
			end)
			for _, me in t.people do
				me.act(1 / 60)
			end
			local up, baits = 0, 0
			for _, p in ctx.Planes.list do
				if p.team == 2 and p.alive then
					if ctx.Bots.brains[p.n].role == "bait" then
						baits += 1
					else
						up += 1
					end
				end
			end
			t.most = math.max(t.most, up)
			if t.op("Level") and ctx.Match.mode == "Op" then
				assert(up <= levels[t.op("Level")].enemies * (if t.op("Twist") == "tiny" then 2 else 1), "too many enemy planes: " .. up)
				assert(baits <= 2 and up + baits <= 6, "too many planes in front: " .. baits)
			end
			if done and done() then
				return true
			end
		end
		return done == nil
	end
	function t.last(state)
		for i = #t.log, 1, -1 do
			if t.log[i].state == state then
				return t.log[i]
			end
		end
		return nil
	end
	function t.all(state)
		local out = {}
		for _, e in t.log do
			if e.state == state then
				table.insert(out, e)
			end
		end
		return out
	end
	function t.wait(state, seconds, step) -- until MatchState.Op says so
		assert(t.run(seconds, function()
			return t.op("State") == state and (step == nil or t.op("Step") == step)
		end), `never came to {state} {step or ""}: {t.op("State")} step {t.op("Step")} {t.op("Text")}`)
	end
	function t.slot(me)
		return ctx.Slots.list[me.slot()]
	end
	function t.healthy()
		g.healthy()
	end
	return t
end

return Op
