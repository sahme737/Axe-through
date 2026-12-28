--!nocheck
-- The real server in the harness: house, 12 seats, everything. Bots only until a test seats people.
local H = require("../../tools/harness")
local Game = {}

function Game.new(options)
	local h = H.new({ side = "server", quiet = options and options.quiet, seed = options and options.seed })
	local g = { h = h, ctx = {}, count = {}, games = {} }
	h.bootServer()
	for _, name in { "Slots", "Planes", "Weapons", "Pickups", "Rooms", "Train", "Match", "Bots", "Profile", "Goals", "Social", "Kits", "Shop" } do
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

return Game
