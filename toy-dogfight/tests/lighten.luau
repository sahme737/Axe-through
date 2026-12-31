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
	h.require("Shared/Config/Effects").Quality.lighten.least.Medium = 0 -- only what stands behind walls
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
			if
				d.CanQuery
				and (d.Transparency < 0.02 or d.Name == "Solid" and d.Material.Name ~= "Glass")
				and (d:IsA("MeshPart") or (d:IsA("Part") and d.Shape.Name == "Block"))
			then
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

	-- Medium, without the rule for small things: from many places in the air, whatever is left out is behind walls
	local rng = h.env.Random.new(7)
	local rays, most = 0, 0
	for _, room in Layout.Rooms do
		for _ = 1, 6 do
			local eye = V(
				rng:NextNumber(room.min.X + 12, room.max.X - 12),
				rng:NextNumber(room.min.Y + 25, room.max.Y - 15),
				rng:NextNumber(room.min.Z + 12, room.max.Z - 12)
			)
			Lighten.look(eye, "Medium", true)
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

	-- through every opening and back at full boost, 60, 30 and 15 frames a second: nothing in sight is ever missing, and at 60 no frame
	-- has much to switch: the next room is there before you are at its door
	local fast = 0
	for _, plane in h.require("Shared/Config/Flight").Planes or h.require("Shared/Config/Flight") do
		fast = math.max(fast, type(plane) == "table" and plane.boostSpeed or 0)
	end
	assert(fast >= 68)
	local flown, busiest = 0, 0
	local was = {}
	local function switched()
		local n = 0
		for _, d in parts do
			local now = gone(d)
			n += if was[d] ~= now then 1 else 0
			was[d] = now
		end
		return n
	end
	for k, open in Layout.Openings do
		local flat = if open.size.X <= open.size.Z then V(1, 0, 0) else V(0, 0, 1)
		local side = if open.size.X <= open.size.Z then V(0, 0, 1) else V(1, 0, 0)
		for _, way in { 1, -1 } do
			local fps = if way == 1 then 60 elseif k % 2 == 0 then 30 else 15
			local heading = (flat * way + side * 0.35 * way).Unit
			Lighten.look(open.position - heading * 60, "Medium", true)
			switched()
			for frame = 0, 120 / fast * fps do
				local eye = open.position + heading * (frame / fps * fast - 60)
				h.now += 1 / fps
				Lighten.look(eye, "Medium")
				if fps == 60 and frame > 0 then
					busiest = math.max(busiest, switched())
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
	assert(busiest <= 60, `{map}: {busiest} parts are switched in one frame`)
	-- another camera: what is in sight there comes with the first look; what is not goes in the next four
	for _, view in Layout.Spectate do
		local far = view.cf.Position
		Lighten.look(far, "Medium")
		for _, d in parts do
			assert(not gone(d) or not Lighten.visible(d, far), `{map}: {d.Name} is missing after a jump`)
		end
		for _ = 1, 60 * 4 do
			h.now += 1 / 60
			Lighten.look(far, "Medium")
		end
		local first = Lighten.stats().hidden
		Lighten.look(far, "Medium", true)
		assert(first == Lighten.stats().hidden, "four seconds later there is still something to do")
	end

	-- Low: what goes because it is small
	local view = Layout.Spectate[1].cf.Position
	Lighten.look(view, "Low", true)
	local small = 0
	for _, d in parts do
		if gone(d) and Lighten.visible(d, view) and d.Name ~= "crown" and d.Name ~= "hedge" then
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

	-- High draws everything, whatever another level left out
	Lighten.look(view, "Low", true)
	Lighten.look(view, "High")
	assert(Lighten.stats().hidden == 0 and Lighten.stats().off == 0, "High misses something")

	-- what comes into view is there with the next look, all of it
	local there = Layout.Spectate[#Layout.Spectate].cf.Position
	Lighten.look(there, "Medium")
	for _, d in parts do
		assert(not gone(d) or not Lighten.visible(d, there), `{map}: {d.Name} is missing`)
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
	print(
		`{map}: {rays} lines of sight, {flown} at full boost, at most {busiest} parts switched in a frame, up to {most} of {#parts} parts behind walls`
	)
end

-- The camera jumps to another room (respawn, somebody else's plane, the end of a film): the room is there in the same frame ---------------
do
	local h, root, Lighten, Layout = build("House")
	h.workspace.CurrentCamera = h.camera
	root.Parent = h.workspace
	local Stage = h.require("Client/Stage")
	Stage.house = function()
		return root
	end
	local Q = h.require("Client/Controllers/Quality")
	local ctx = { Settings = {
		get = function(key)
			return if key == "Quality" then "Medium" else false
		end,
	} }
	Q.init(ctx)
	local arrive
	Stage.onHouse = function(fn)
		arrive = fn
	end
	Q.start(ctx)
	arrive(root)
	local to = h.env.CFrame.new(0, 60, 0)
	h.game:GetService("RunService"):BindToRenderStep("SomeFilm", 2000, function() -- whoever moves it last: Enum.RenderPriority.Last
		h.camera.CFrame = to
	end)
	local parts = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, d)
		end
	end
	local most = 0
	for _ = 1, 2 do
		for _, room in Layout.Rooms do
			local eye = (room.min + room.max) / 2
			to = h.env.CFrame.new(eye)
			h.step(1 / 60)
			for _, d in parts do
				assert(not gone(d) or not Lighten.visible(d, eye), `{d.Name} is missing in the first picture of {room.id}`)
			end
			h.step(1 / 60, 60 * 4)
			most = math.max(most, Lighten.stats().hidden)
		end
	end
	assert(most > 50, "nothing goes")
	-- to and fro between two rooms, faster than half a second: nothing is switched to and fro
	h.step(1 / 60, 60 * 4)
	local a, b = Layout.Rooms[1], Layout.Rooms[3]
	local flips, was = 0, {}
	for turn = 1, 12 do
		local room = if turn % 2 == 0 then a else b
		to = h.env.CFrame.new((room.min + room.max) / 2)
		for _ = 1, 20 do
			h.step(1 / 60)
			if turn > 2 then
				for _, d in parts do
					flips += if was[d] ~= nil and was[d] ~= gone(d) then 1 else 0
					was[d] = gone(d)
				end
			end
		end
	end
	assert(flips == 0, `{flips} parts are switched while the camera goes to and fro`)
	-- Studio's switch: all is there while it is on
	h.step(1 / 60, 60 * 4)
	local studio = h.studio
	for _, inside in { false, true } do
		h.studio = inside
		h.workspace:SetAttribute("NoLighten", true)
		h.step(1 / 60, 60)
		assert((Lighten.stats().hidden == 0) == inside, "NoLighten is for Studio, and shows all there")
		h.workspace:SetAttribute("NoLighten", nil)
		h.step(1 / 60, 60 * 4)
		assert(Lighten.stats().hidden > 50, "off, and nothing goes")
	end
	h.studio = studio
	Stage.film(true)
	h.step(1 / 60)
	assert(Lighten.stats().hidden == 0, "a film misses something")
	Stage.film(false)
	-- light in the air: one sheet, none on Low; fainter while we fly through it, back afterwards
	local SoftLight = h.require("Shared/SoftLight")
	local V = h.env.Vector3.new
	local from = h.env.Instance.new("Part")
	from.CFrame = h.env.CFrame.new(to.Position + V(0, 0, 60))
	from.Parent = root
	local ends = {}
	for i, y in { 40, -40 } do
		ends[i] = h.env.Instance.new("Attachment")
		ends[i].CFrame = h.env.CFrame.new(0, y, 0)
		ends[i].Parent = from
	end
	local ray = SoftLight.beam(from, ends[1], ends[2], { name = "Shaft", color = h.env.Color3.new(1, 1, 1), near = 10, far = 20, most = 0.3 })
	assert(#ray == 1 and ray[1].Texture ~= "", "a shaft with a hard edge")
	local keys = ray[1].Transparency.Keypoints
	assert(keys[1].Value == 1 and keys[#keys].Value == 1, "a shaft ends in a cut")
	Lighten.set(root)
	for level, many in { High = 1, Medium = 1, Low = 0 } do
		Lighten.look(to.Position, level)
		local n = 0
		for _, beam in from:GetChildren() do
			n += if beam.ClassName == "Beam" and beam.Enabled then 1 else 0
		end
		assert(n == many, `{n} sheets on {level}`)
	end
	local last = 1
	Lighten.look(to.Position, "High")
	assert(ray[1].Brightness == 1, "faint from afar")
	for z = 0, 120, 2 do
		Lighten.look(to.Position + V(0, 0, z), "High")
		local now = if ray[1].Enabled then ray[1].Brightness else 0
		assert(math.abs(now - last) < 0.35, "a shaft jumps")
		assert(z ~= 60 or now == 0, "we see the shaft from its edge")
		last = now
	end
	assert(last == 1, "it stays faint")
	-- with the distance: no step
	for away = 10, 300 do
		local now = SoftLight.fade(ray[1], from.CFrame.Position + V(away, 0, 0), 260)
		assert(away < 40 or now <= last + 0.001 and last - now < 0.02, `a step at {away}`)
		last = now
	end
	assert(last == 0, "still there")
	assert(#h.errors == 0, h.errors[1])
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
-- Sheets of light: each fills a big part of the picture once more
for _, map in { "House", "ToyStore", "Bathroom", "Museum" } do
	local levels, cut, where = require("../tools/harness/layers").map(H, map, 5)
	assert(cut < 0.008, `{map}: a hard line of {cut} between {where}`)
	for level, w in levels do
		assert(w.most <= 4, `{map}, {level}: {w.most} sheets over each other, seen from {w.from}`)
	end
end
print("lighten ok")
