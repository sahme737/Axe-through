--!nocheck
-- client/Lighten: what is left out can not be seen, or is small dressing; nothing solid, smashable, glowing or of the mission goes for
-- its size; everything comes back; and the quality that chooses (Controllers/Quality) steps by measured frames.
local H = require("../tools/harness")
local kit = require("../tools/harness/soft")

local function build(map)
	local h = H.new({ side = "server", quiet = true })
	kit(h, nil, "furniture")
	h.require("Shared/Layout").use(map)
	local root = h.require("Server/Services/HouseBuilder").build()
	h.require("Shared/Net")
	h.side = "client"
	local Lighten = h.require("Client/Lighten")
	Lighten.leave(h.require("Client/OpProps").names())
	return h, root, Lighten, h.require("Shared/Layout")
end
local function gone(part)
	local ok, much = pcall(function()
		return part.LocalTransparencyModifier
	end)
	return ok and much == 1
end
-- does the line from a to b hit one of these boxes?
local function blocked(walls, a, b)
	for _, w in walls do
		local p, q = w.cf:PointToObjectSpace(a), w.cf:PointToObjectSpace(b)
		local d, lo, hi = q - p, 0, 1
		for _, axis in { "X", "Y", "Z" } do
			local half = w.size[axis] / 2
			if math.abs(d[axis]) < 1e-6 then
				if math.abs(p[axis]) > half then
					lo = 2
				end
			else
				local t0, t1 = (-half - p[axis]) / d[axis], (half - p[axis]) / d[axis]
				lo, hi = math.max(lo, math.min(t0, t1)), math.min(hi, math.max(t0, t1))
			end
		end
		if lo < hi then
			return true
		end
	end
	return false
end

for _, map in { "House", "ToyStore", "Bathroom", "Museum" } do
	local h, root, Lighten, Layout = build(map)
	local V = h.env.Vector3.new
	Lighten.set(root)
	local parts, walls, smash = {}, {}, {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency < 1 then
				table.insert(parts, d)
			end
			if d.CanQuery and d.Transparency < 0.02 and (d:IsA("MeshPart") or (d:IsA("Part") and d.Shape.Name == "Block")) then
				table.insert(walls, { cf = d.CFrame, size = d.Size })
			end
			local a = d.Parent
			while a ~= root do
				if a:GetAttribute("Smash") then
					smash[d] = true
				end
				a = a.Parent
			end
		end
	end
	local before = {}
	for _, d in parts do
		before[d] = { d.CFrame, d.CanQuery, d.Transparency, d.Material }
	end

	-- High: from many places in the air, whatever is left out is behind walls
	local rng = h.env.Random.new(7)
	local rays, most = 0, 0
	for _, room in Layout.Rooms do
		for _ = 1, 6 do
			local eye = V(
				rng:NextNumber(room.min.X + 12, room.max.X - 12),
				rng:NextNumber(room.min.Y + 25, room.max.Y - 15),
				rng:NextNumber(room.min.Z + 12, room.max.Z - 12)
			)
			Lighten.look(eye, "High", true)
			most = math.max(most, Lighten.stats().hidden)
			for _, d in parts do
				if gone(d) and rng:NextNumber() < 0.25 then
					rays += 1
					assert(blocked(walls, eye, d.CFrame.Position), `{map}: {d.Parent.Name}/{d.Name} is left out and can be seen from {eye}`)
				end
			end
		end
	end
	assert(rays > 100, map .. ": nothing is ever left out")

	-- through every opening and back at full boost, 30 and 15 frames a second: nothing in sight is ever missing
	local Every = h.require("Shared/Config/Effects").Quality.lighten.every
	local fast = 0
	for _, plane in h.require("Shared/Config/Flight").Planes or h.require("Shared/Config/Flight") do
		fast = math.max(fast, type(plane) == "table" and plane.boostSpeed or 0)
	end
	assert(fast >= 68)
	local flown = 0
	for k, open in Layout.Openings do
		local flat = if open.size.X <= open.size.Z then V(1, 0, 0) else V(0, 0, 1)
		local side = if open.size.X <= open.size.Z then V(0, 0, 1) else V(1, 0, 0)
		for _, way in { 1, -1 } do
			local fps = if k % 2 == 0 then 30 else 15
			local heading = (flat * way + side * 0.35 * way).Unit
			local wait = 0
			Lighten.look(open.position - heading * 60, "High", true)
			for frame = 0, 120 / fast * fps do
				local eye = open.position + heading * (frame / fps * fast - 60)
				-- the picture is drawn after the camera moved and before the next look is due
				wait -= 1 / fps
				if wait <= 0 then
					wait = Every
					Lighten.look(eye, "High")
				end
				for _, d in parts do
					if gone(d) and rng:NextNumber() < 0.04 then
						flown += 1
						assert(blocked(walls, eye, d.CFrame.Position), `{map}, {open.id}: {d.Parent.Name}/{d.Name} pops in`)
					end
				end
			end
		end
	end
	-- another camera: what is in sight there comes with the first look, what is not goes with it
	local far = Layout.Spectate[1].cf.Position
	Lighten.look(far, "High")
	local first = Lighten.stats().hidden
	Lighten.look(far, "High", true)
	assert(math.abs(first - Lighten.stats().hidden) == 0, "a jump takes more than one look")

	-- Low: what goes because it is small
	local view = Layout.Spectate[1].cf.Position
	Lighten.look(view, "Low", true)
	local small = 0
	for _, d in parts do
		if gone(d) and Lighten.visible(d) and d.Name ~= "crown" and d.Name ~= "hedge" then
			small += 1
			assert(
				not d.CanQuery and not smash[d] and d.Material.Name ~= "Neon" and d:GetAttribute("Holds") == nil,
				`{map}: {d.Parent.Name}/{d.Name} must stay`
			)
		end
	end
	assert(small > 5, map .. ": Low takes nothing away")
	for _, d in root:GetDescendants() do -- it crawls away from where it was counted
		assert(not (d:IsA("BasePart") and d:FindFirstAncestor("Snail") and gone(d)), "the snail is gone")
	end
	for part in smash do
		assert(not gone(part), "a thing to smash is gone")
	end
	if map == "House" then
		local trees = h.workspace:FindFirstChild("StandIns")
		assert(trees and #trees:GetChildren() > 10, "no simple trees")
	end

	-- what comes into view is there with the next look, all of it
	local there = Layout.Spectate[#Layout.Spectate].cf.Position
	Lighten.look(there, "High")
	for _, d in parts do
		assert(not gone(d) or not Lighten.visible(d), `{map}: {d.Name} is missing`)
	end

	Lighten.pause()
	for _, d in parts do
		local b = before[d]
		assert(
			not gone(d) and d.CFrame == b[1] and d.CanQuery == b[2] and d.Transparency == b[3] and d.Material == b[4],
			`{map}: {d.Name} is not as it was`
		)
	end
	assert(not h.workspace:FindFirstChild("StandIns"), "both kinds of tree")
	Lighten.look(view, "Low", true)
	Lighten.set(nil)
	assert(Lighten.stats().groups == 0 and not h.workspace:FindFirstChild("StandIns"), "the old map is remembered")
	print(`{map}: {rays} lines of sight, {flown} at full boost, up to {most} of {#parts} parts behind walls`)
end

-- Quality by measured frames -----------------------------------------------------------------------------------------------------------
do
	local function boot(touch)
		local h = H.new({ side = "server", touch = touch, quiet = true })
		h.require("Shared/Net")
		h.side = "client"
		h.services.UserInputService.MouseEnabled = not touch
		local ctx = { Settings = {
			get = function(key)
				return if key == "Quality" then "Auto" else false
			end,
		} }
		local Q = h.require("Client/Controllers/Quality")
		Q.init(ctx)
		Q.start(ctx)
		return h, Q
	end
	local h, Q = boot(true)
	assert(Q.level() == "Medium")
	-- a phone that is faster the less it draws
	local function play(seconds, speed)
		local low = 0
		for _ = 1, seconds do
			local fps = speed[Q.level()]
			h.step(1 / fps, fps)
			low += if Q.level() == "Low" then 1 else 0
		end
		return low
	end
	local slow = { High = 25, Medium = 35, Low = 50 }
	local low = play(40, slow)
	assert(low >= 26 and Q.level() == "Low", `35 frames a second is slow for a phone: {low} of 40 s on Low`)
	assert(play(60, slow) == 60, "it was worth it")
	h, Q = boot(true) -- held at 30 to save power: Low would only look worse
	local worst = 0
	h.step(1 / 60, 60 * 5)
	for _ = 1, 60 do
		h.step(1 / 30, 30)
		worst += if Q.level() == "Low" then 1 else 0
	end
	assert(Q.level() == "Medium" and worst > 0 and worst < 20, `{worst} s on Low for nothing`)
	h.step(1 / 18, 18 * 10)
	assert(Q.level() == "Low", "but slower than that is slow")
	h, Q = boot(true) -- ten minutes of it: a look now and then, further and further apart
	h.step(1 / 60, 60 * 5)
	local steps = 0
	Q.onChange(function(now)
		steps += if now == "Low" then 1 else 0
	end)
	low = play(600, { High = 30, Medium = 30, Low = 30 })
	assert(steps >= 2 and steps <= 5 and low < 60, `{steps} steps down, {low} of 600 s on Low at a limit of 30`)
	-- a heavy fight just after the step down is no limit
	for _, fight in { 26, 30, 36 } do
		h, Q = boot(true)
		h.step(1 / 60, 60 * 5)
		local fast = { High = 28, Medium = 36, Low = 50 }
		while Q.level() ~= "Low" do
			play(1, fast)
		end
		low = play(9, { High = fight, Medium = fight, Low = fight }) + play(171, fast)
		assert(low >= 170, `a fight at {fight}: only {low} of 180 s on Low`)
	end
	-- it was held at 30, and is not any more: forgotten after a minute, and at once after a film
	for _, film in { false, true } do
		h, Q = boot(true)
		h.step(1 / 60, 60 * 5)
		play(20, { High = 30, Medium = 30, Low = 30 })
		assert(Q.level() == "Medium")
		if film then
			local Stage = h.require("Client/Stage")
			Stage.film(true)
			play(4, { High = 40, Medium = 40, Low = 40 })
			Stage.film(false)
		end
		low = play(90, { High = 25, Medium = 36, Low = 50 })
		assert(low >= if film then 80 else 25, `{low} of 90 s on Low`)
	end
end
print("lighten ok")
