--!nocheck
-- Straight off the shelf through a ring that is not yours: it counts, and the safe start is over. Your own ring: still safe.
local Game = require("./lib/game")
local g = Game.new({ seed = 1 })
local h, ctx = g.h, g.ctx
local Planes, Rooms = ctx.Planes, ctx.Rooms
ctx.Bots.input = function()
	return { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = false }
end
local i = 0
while not ctx.Match.live() and i < 3000 do
	i += 1
	h.step(1 / 60)
end
assert(ctx.Match.live(), "never started")
local function fly(n, room) -- launched just in front of the ring
	Planes.spawn(n)
	local p, cf = Planes.list[n], Rooms.switch[room].cf
	assert(Planes.protected(n), "starts safe")
	p.state.position = cf.Position - cf.LookVector * 12
	p.state.yaw, p.state.pitch = math.atan2(-cf.LookVector.X, -cf.LookVector.Z), 0
	p.prev = p.state.position
	h.step(1 / 60, 40)
	return p
end
local tried = { mine = false, theirs = false }
for room, owner in table.clone(Rooms.owners) do
	Rooms.state[room].lock = 0
	if owner == 1 and not tried.mine then
		tried.mine = true
		fly(1, room)
		assert(Planes.protected(1) and Rooms.owners[room] == 1, "your own ring keeps you safe")
	elseif owner == 2 and not tried.theirs then
		tried.theirs = true
		fly(3, room)
		assert(Rooms.owners[room] == 0, "the pass must count")
		assert(not Planes.protected(3), "and end the protection")
	end
end
assert(tried.mine and tried.theirs, "both cases")
g.healthy()
print("fresh pass OK")
