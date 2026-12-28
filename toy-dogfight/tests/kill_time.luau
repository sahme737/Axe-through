--!nocheck
-- Time to kill on the real server when every pellet hits, against the table in docs/DESIGN.md section 4 (within 10%).
local Game = require("./lib/game")
local WANT = { dart = { 11, 1.25 }, loop = { 11, 1.25 }, sprout = { 15, 1.75 }, comet = { 15, 1.75 }, mallard = { 16, 1.9 }, bumble = { 20, 2.4 } }
local g = Game.new({ seed = 1 })
local h, ctx = g.h, g.ctx
local V3 = h.env.Vector3
local Planes, Slots = ctx.Planes, ctx.Slots
local gun = h.require("Shared/Config/Combat").Weapons.pellet
local shelf = h.require("Shared/Layout").Shelves[1].cf
local none = { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = false }
ctx.Bots.input = function()
	return none
end
ctx.Pickups.step, ctx.Toys.step, ctx.Batteries.step = function() end, function() end, function() end
ctx.Match.endsAt = math.huge -- or a new match starts in the middle
local aim = shelf.LookVector
local function hold(n, at) -- both hang still, 40 studs apart, nose on tail
	local s = Planes.list[n].state
	s.position, s.speed, s.yaw, s.pitch = at, 0, math.atan2(-aim.X, -aim.Z), 0
end
for id, want in WANT do
	Slots.set(Slots.list[1], "PlaneId", "sprout")
	Slots.set(Slots.list[2], "PlaneId", id)
	ctx.Weapons.clear()
	for _, p in Planes.list do
		p.alive, p.respawnAt = false, math.huge
	end
	Planes.spawn(1)
	Planes.spawn(2)
	Planes.unprotect(1)
	Planes.unprotect(2)
	g.drain()
	local hits, first, last = 0, nil, nil
	local from, shootAt = h.now, h.now
	while not last and h.now - from < 6 do
		hold(1, shelf.Position)
		hold(2, shelf.Position + aim * 40)
		h.step(1 / 60)
		if Planes.list[2].alive and h.now >= shootAt then -- the trigger held down, as the client does it
			shootAt += 1 / gun.rate
			ctx.Weapons.fire(1, shelf.Position + aim * 4, V3.new(aim.X, aim.Y, aim.Z), nil)
		end
		g.drain(function(kind, d)
			if kind == "Hit" and d.slot == 2 and d.weapon == "pellet" then
				hits += 1
				first = first or h.now
			elseif kind == "Down" and d.slot == 2 then
				last = h.now
			end
		end)
	end
	assert(last, id .. " never went down, hits " .. hits)
	local took = last - first
	print(`  {id}: {hits} pellets, {math.round(took * 100) / 100} s (design {want[1]}, {want[2]} s)`)
	assert(hits == want[1] and math.abs(took - want[2]) <= want[2] * 0.1, id .. " is off the design")
end
g.healthy()
print("time to kill OK")
