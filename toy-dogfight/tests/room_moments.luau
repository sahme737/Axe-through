--!nocheck
-- The moving moments of docs/LOOK.md 3 on stand-in models: they move about their hinges, come to rest exactly, make nothing per frame,
-- stay still on Low where the plan says so, and do without anything that is missing.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")
local emitted, moved = 0, 0
roblox.implementMethod("ParticleEmitter", "Emit", function(_, n)
	emitted += n
end)
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	moved += #parts
	for i, p in parts do
		local at = cfs[i].Position
		assert(at == at, "NaN")
		p.CFrame = cfs[i]
	end
end)
roblox.implementMethod("Model", "GetPivot", function(self)
	return self:GetAttribute("TestPivot") or self.WorldPivot
end)
roblox.implementMethod("Model", "PivotTo", function(self, to)
	local from = self:GetPivot()
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = to * from:ToObjectSpace(d.CFrame)
		elseif d:IsA("Model") then
			local moved_ = to * from:ToObjectSpace(d:GetPivot())
			if d:GetAttribute("TestPivot") then
				d:SetAttribute("TestPivot", moved_)
			else
				d.WorldPivot = moved_
			end
		end
	end
	if self:GetAttribute("TestPivot") then
		self:SetAttribute("TestPivot", to)
	else
		self.WorldPivot = to
	end
end)

local function boot(empty)
	local h = H.new({ side = "server", quiet = true })
	h.require("Shared/Net")
	h.side = "client"
	h.localPlayer = h.addPlayer("Ann", 101)
	local I, V, CF = h.env.Instance, h.env.Vector3, h.env.CFrame
	local storage = h.game:GetService("ReplicatedStorage")
	local state = I.new("Folder")
	state.Name = "MatchState"
	state:SetAttribute("RedBase", 1)
	state:SetAttribute("BlueBase", 1)
	state.Parent = storage
	local t = { h = h, V = V, CF = CF, state = state, level = "High", poses = {} }
	-- a model named so, hinge at `at`, with one block `off` from it
	local function group(parent, name, at, off)
		local m = I.new("Model")
		m.Name = name
		m:SetAttribute("TestPivot", at)
		local p = I.new("Part")
		p.Name = name .. "Part"
		p.Anchored = true
		p.CFrame = at * CF.new(off)
		p.Parent = m
		m.Parent = parent
		return m
	end
	t.group = group
	local house = I.new("Folder")
	house.Name = "House"
	house.Parent = h.workspace
	if not empty then
		local bear = group(house, "CoatBear", CF.new(-54, 0, 0) * CF.Angles(0, -math.pi / 2, 0), V.new(0, 40, 0))
		local at = bear:GetAttribute("TestPivot")
		group(bear, "Boot", at * CF.new(0, 0, 0), V.new(0, 1, -3))
		group(bear, "Hat", at * CF.new(0, 60, 1), V.new(0, 1, -2))
		group(bear, "Eyes", at * CF.new(0, 56, -3), V.zero)
		group(bear, "FlapL", at * CF.new(-5, 30, -3), V.new(2, 0, 0))
		group(bear, "FlapR", at * CF.new(5, 30, -3), V.new(-2, 0, 0))
		t.bear = bear
		local line = group(house, "WashingLine", CF.new(-100, 60, 200), V.zero)
		for i = 1, 8 do
			group(line, "Cloth", CF.new(-100 + i * 6, 60, 200), V.new(0, -5, 0))
		end
		t.line = line
		local bowl = group(house, "PopcornBowl", CF.new(247, 0, -45), V.new(0, 4, 0))
		bowl:FindFirstChildOfClass("Part").Name = "Rim"
		t.snail = group(house, "Snail", CF.new(300, -4, 124) * CF.Angles(0, 1.2, 0), V.new(0, 1, 0))
		local screen = I.new("Part")
		screen.Name = "Screen"
		screen.CFrame = CF.new(224, 47, -90)
		local gui = I.new("SurfaceGui")
		gui.Name = "Picture"
		gui.Parent = screen
		screen.Parent = house
		t.gui = gui
		local module = I.new("ModuleScript")
		module.Name = "CatModel"
		t.cat = nil
		t.catModule = {
			build = function()
				local cat = group(nil, "Cat", CF.new(), V.new(0, 12, 0))
				local head = group(cat, "Head", CF.new(0, 28, -2), V.new(0, 6, -4))
				for i, name in { "PupilL", "PupilR" } do
					group(head, name, CF.new(i * 4 - 6, 35, -12), V.zero):SetAttribute("Slide", 0.8)
				end
				group(cat, "Paw", CF.new(8, 18, -4), V.new(0, -12, 0))
				group(cat, "Tail", CF.new(0, 2, 10), V.new(0, 4, 6))
				t.cat = cat
				return cat
			end,
		}
		t.catScript = module
	end
	local ctx = {
		Quality = {
			level = function()
				return t.level
			end,
		},
		Pilot = { slot = 1 },
		RemotePlanes = {
			pose = function(n)
				return t.poses[n], 40
			end,
		},
	}
	return t, ctx
end

local function at(root, name)
	return root:FindFirstChild(name, true).CFrame.Position
end

local function start(t, ctx)
	t.moments = t.h.require("Client/Controllers/Moments")
	t.h.camera.CFrame = t.CF.new(-182, 60, 40)
	t.moments.init(ctx)
	t.moments.start(ctx)
	t.h.step(1 / 60, 30)
	assert(#t.h.errors == 0, t.h.errors[1])
end
local function count(t)
	return #t.h.workspace:GetDescendants()
end

-- 1. An empty house: nothing to do, nothing breaks
do
	local t, ctx = boot(true)
	start(t, ctx)
	t.poses[1] = t.CF.new(0, 60, 0)
	t.h.step(1 / 60, 120)
	assert(#t.h.errors == 0, t.h.errors[1])
	local s = t.moments.stats()
	assert(s.bear == "" and s.cloths == 0 and not s.tv)
end

-- 2. Coat, line, television, sun
do
	local t, ctx = boot(false)
	local h, V, CF = t.h, t.V, t.CF
	start(t, ctx)
	local S = t.moments.stats
	t.state:SetAttribute("Phase", "Warmup")
	assert(S().cloths == 8 and S().tv and S().bear == "rest", "not everything was found")
	local before = count(t)
	assert(t.bear:FindFirstChild("EyesPart", true).Transparency == 1, "the eyes show at rest")
	local rest = {}
	for _, d in t.bear:GetDescendants() do
		if d:IsA("BasePart") then
			rest[d.Name] = d.CFrame
		end
	end
	local head = t.CF.lookAt(V.new(0, 60, 40), V.new(0, 60, -100))
	h.camera.CFrame = head
	h.step(1 / 60, 60)
	assert(S().bear == "rest", "nobody is near")
	t.poses[1] = CF.new(-20, 45, 0)
	local lifted = 0
	local B = h.require("Shared/Config/Moments").Bear
	for _ = 1, math.floor((B.taps * B.tap - 0.1) * 60) do
		h.step(1 / 60)
		lifted = math.max(lifted, at(t.bear, "BootPart").Y - rest.BootPart.Position.Y)
	end
	assert(lifted > 0.6 and S().bear == "tap", `the boot lifts {lifted}`)
	h.step(1 / 60, 45)
	assert(S().bear == "peek" and S().peeks == 1, S().bear)
	assert(
		t.bear:FindFirstChild("EyesPart", true).Transparency < 0.01 and at(t.bear, "HatPart").Y > rest.HatPart.Position.Y + 1.5,
		"no peek"
	)
	h.step(1 / 60, 40)
	assert(S().bear == "peek")
	h.camera.CFrame = CF.lookAt(V.new(0, 45, 0), V.new(-54, 10, 0))
	h.step(1 / 60, 15)
	assert(S().bear == "rest", "it should hide when you look")
	for name, cf in rest do
		if name ~= "EyesPart" then
			assert((at(t.bear, name) - cf.Position).Magnitude < 1e-3, name .. " did not come back")
		end
	end
	assert(t.bear:FindFirstChild("EyesPart", true).Transparency == 1)
	h.step(1 / 60, 60 * 15)
	assert(S().peeks == 1, "again too soon")
	h.step(1 / 60, 60 * 8)
	assert(S().peeks == 2, "never again")

	-- the line: hangs from the peg, all blown to one side
	h.camera.CFrame = CF.new(-100, 60, 100)
	local side = 0
	for _ = 1, 120 do
		h.step(1 / 60)
		for i, c in t.line:GetChildren() do
			if c.Name == "Cloth" then
				local p = c:FindFirstChild("ClothPart").CFrame.Position
				local peg = c:GetAttribute("TestPivot").Position
				assert(math.abs((p - peg).Magnitude - 5) < 0.01, "a sock left its peg")
				side = math.max(side, math.abs(p.Z - peg.Z))
			end
		end
	end
	assert(side > 1 and side < 4, `socks swing {side}`)

	-- television: about 40 frames, 12 pictures a second, under the tub when a fort loses a stage, still on Low
	h.camera.CFrame = CF.new(224, 60, 0)
	local frames = 0
	for _, d in t.gui:GetDescendants() do
		frames += if d:IsA("Frame") then 1 else 0
	end
	assert(frames >= 20 and frames <= 42, `{frames} frames`)
	local boat, plane = t.gui:FindFirstChild("Boat", true), t.gui:FindFirstChild("Plane", true)
	local pictures, last = 0, plane.Position
	for _ = 1, 120 do
		h.step(1 / 60)
		pictures += if plane.Position ~= last then 1 else 0
		last = plane.Position
	end
	assert(pictures >= 22 and pictures <= 25, `{pictures} pictures in 2 s`)
	local puss = boat:FindFirstChild("Cat")
	assert(puss.Visible)
	t.state:SetAttribute("BlueBase", 0.7)
	h.step(1 / 60, 20)
	assert(not puss.Visible, "it is not scared")
	h.step(1 / 60, 60 * 3)
	assert(puss.Visible, "it never came out")
	t.state:SetAttribute("BlueBase", 1) -- a new match is no reason
	h.step(1 / 60, 20)
	assert(puss.Visible)

	-- popcorn: six hop out when a fort is hit, lie there, and go; not again at once
	local function loose()
		local n, high = 0, 0
		for _, d in h.workspace:GetDescendants() do
			if d.Name == "Popcorn" and d.CFrame.Position.Y < 1000 then
				n += 1
				high = math.max(high, d.CFrame.Position.Y)
				assert(d.CFrame.Position.Y > 0.5, "popcorn in the floor")
			end
		end
		return n, high
	end
	h.step(1 / 60, 60)
	local already = S().pops
	t.state:SetAttribute("RedBase", 0.98)
	h.step(1 / 60, 40)
	local n, high = loose()
	assert(S().pops == already + 1 and n == 6 and high > 6, `{n} popcorn, {high} high`)
	t.state:SetAttribute("RedBase", 0.97)
	h.step(1 / 60, 20)
	assert(S().pops == already + 1, "popped again at once")
	h.step(1 / 60, 60 * 6)
	assert(loose() == 0, "popcorn stayed")

	-- the snail: slow, along the terrace, and there at the end
	h.camera.CFrame = CF.new(260, 60, 60)
	local P = h.require("Shared/Config/Match").Phases
	t.state:SetAttribute("Phase", "Playing")
	t.state:SetAttribute("EndsAt", h.epoch + h.now + P.playing)
	h.step(1 / 60, 5)
	local from = at(t.snail, "SnailPart").X
	t.state:SetAttribute("EndsAt", h.epoch + h.now + P.playing / 2)
	h.step(1 / 60, 5)
	local half = at(t.snail, "SnailPart").X
	t.state:SetAttribute("Phase", "Results")
	h.step(1 / 60, 5)
	local to = at(t.snail, "SnailPart").X
	assert(math.abs(from - 300) < 2 and half < 270 and to < half and math.abs(to - 190) < 2, `snail {from} {half} {to}`)

	-- sun: only near, only High and Medium; dust swirls where a plane goes through
	local sun = t.h.require("Shared/Config/Moments").Sun
	assert(S().sun > 0, "no sun")
	local bay = sun.bays[4].at - sun.fallback.Unit * 30
	h.camera.CFrame = CF.new(bay)
	emitted = 0
	t.poses[1] = CF.new(bay)
	h.step(1 / 60, 60)
	assert(emitted > 10 and emitted < 60, `{emitted} motes`)
	assert(count(t) == before, "something was made on the way")
	t.level = "Low"
	h.step(1 / 60, 10)
	assert(S().sun == 0, "sun shafts on Low")
	moved = 0
	last = plane.Position
	h.step(1 / 60, 60)
	assert(plane.Position == last, "the television runs on Low")
	assert(#h.errors == 0, h.errors[1])
end

-- 3. The cat: looks at the nearest plane, bats the glass once in 8 s, leaves a print that fades
do
	local t, ctx = boot(false)
	local h, V, CF = t.h, t.V, t.CF
	local Moments = h.require("Shared/Config/Moments")
	local storage = h.game:GetService("ReplicatedStorage")
	-- a stand-in for the graphics owner's module, whether that is there yet or not
	local load = h.env.require
	h.env.require = function(inst)
		return if inst.Name == "CatModel" then t.catModule else load(inst)
	end
	if not storage.Shared:FindFirstChild("CatModel") then
		t.catScript.Parent = storage.Shared
	end
	start(t, ctx)
	local S = t.moments.stats
	assert(S().cat, "no cat")
	local rest = t.cat:FindFirstChild("PawPart", true).CFrame
	local before = count(t)
	t.poses[3] = CF.new(-120, 60, 40)
	h.step(1 / 60, 120)
	local right = S().yaw
	t.poses[3] = CF.new(-250, 60, 40)
	h.step(1 / 60, 120)
	local left = S().yaw
	assert(math.abs(right) > 25 and math.abs(left) > 25 and right * left < 0, `turns {right} and {left}`)
	-- its face points at the plane
	local face = at(t.cat, "HeadPart") - at(t.cat, "CatPart")
	assert(face.X < -1, "it looks the wrong way")
	assert(S().bats == 0, "too far to bat")
	t.poses[3] = CF.new(-182, 66, 86)
	h.step(1 / 60, 18)
	assert(S().bats == 1, "it should bat")
	local prints = {}
	for _, d in h.workspace:GetDescendants() do
		if d.Name == "PawPrint" then
			table.insert(prints, d)
		end
	end
	assert(#prints == 5 and prints[1].Transparency < 0.6 and math.abs(prints[1].CFrame.Position.Z - Moments.Cat.glass) < 0.1, "no print")
	h.step(1 / 60, 60 * 5)
	assert(prints[1].Transparency == 1, "the print stayed")
	assert(S().bats == 1, "too often")
	assert((t.cat:FindFirstChild("PawPart", true).CFrame.Position - rest.Position).Magnitude < 0.02, "the paw did not come down")
	h.step(1 / 60, 60 * 4)
	assert(S().bats == 2)
	assert(count(t) == before, "the cat made something")
	-- Low: fifteen times a second
	t.level = "Low"
	h.step(1 / 60, 30)
	moved = 0
	h.step(1 / 60, 60)
	assert(moved > 0 and moved <= 16 * 6, `{moved} parts moved in a second on Low`)
	assert(#h.errors == 0, h.errors[1])
end

-- 4. The real cat, on his ledge: outside the glass, pad on it when he bats
do
	local t, ctx = boot(true)
	local h, V, CF = t.h, t.V, t.CF
	local glass = h.require("Shared/Config/Moments").Cat.glass
	start(t, ctx)
	assert(t.moments.stats().cat, "no real cat")
	local cat = h.workspace:FindFirstChild("Moments"):FindFirstChildOfClass("Model")
	-- how near the pane something comes; nearly all of him is eggs and thin rods, and whiskers may tickle it
	local function front(root)
		local z = math.huge
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and math.min(d.Size.X, d.Size.Y, d.Size.Z) > 0.7 then
				local cf, half = d.CFrame, d.Size / 2
				local a, b, c = cf.RightVector.Z * half.X, cf.UpVector.Z * half.Y, cf.LookVector.Z * half.Z
				z = math.min(z, cf.Position.Z - math.sqrt(a * a + b * b + c * c))
			end
		end
		return z
	end
	local near = math.huge
	for i = 0, 11 do -- wherever he looks
		t.poses[2] = CF.new(-182 + (i - 6) * 25, 40 + (i % 4) * 20, 60)
		h.step(1 / 60, 40)
		near = math.min(near, front(cat))
	end
	print(`cat: nearest to the glass {near} (glass {glass}), bats {t.moments.stats().bats}`)
	assert(near > glass, "he comes through the glass")
	t.poses[2] = nil
	h.step(1 / 60, 60 * 10)
	t.poses[2] = CF.new(-182, 66, 86)
	local before = t.moments.stats().bats
	h.step(1 / 60, 18)
	assert(t.moments.stats().bats == before + 1)
	local tap = front(cat:FindFirstChild("Paw"))
	print(`cat: pad at {tap}`)
	assert(math.abs(tap - glass) < 0.6, "the pad is not on the glass")
	assert(#h.errors == 0, h.errors[1])
end
print("room moments ok")
