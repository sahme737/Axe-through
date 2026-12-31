--!nocheck
-- Mission after mission, round all the maps: nothing piles up on the server, and the loop costs no more in the last than in the first.
local Op = require("./lib/op")
local t = Op.new(9)
local h, ctx = t.h, t.ctx
local ann = t.person("Ann", 101)
t.run(0.5)
local function size()
	local n = 0
	for _, d in h.workspace:GetDescendants() do
		n += if d:FindFirstAncestor("House") then 0 else 1
	end
	return n
end
local first
for round = 1, 3 do
	for _, id in { "toystorm", "rubberduck", "bigbones" } do
		t.start(ann, id, 1)
		t.wait("fly", 25, 1)
		t.run(6)
		local ops, seen = 0, {}
		for _, e in ctx.Targets.list do
			assert(not seen[e.target.n], "a target is there twice")
			seen[e.target.n] = true
			ops += if e.target.group == "op" then 1 else 0
		end
		local flying = 0
		for _, p in ctx.Planes.list do
			flying += if p.alive then 1 else 0
		end
		assert(flying <= 5, flying .. " fly in a mission")
		local houses = 0
		for _, c in h.workspace:GetChildren() do
			houses += if c.Name == "House" then 1 else 0
		end
		assert(houses == 1, houses .. " maps stand")
		assert(#ctx.Ops.active.pending < 10 and #ctx.Weapons.live < 60)
		table.clear(t.log)
		table.clear(t.hits)
		table.clear(t.broken)
	end
	collectgarbage("count")
	local now = { things = size(), targets = #ctx.Targets.list }
	first = first or now
	assert(now.things <= first.things + 5, `{now.things} things in the world, {first.things} after the first round`)
	assert(now.targets <= first.targets, `{now.targets} targets, {first.targets} at first`)
	print(`  round {round}: {now.things} things outside the map, {now.targets} targets`)
end
t.healthy()
print("op_leaks: ok")
