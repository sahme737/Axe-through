--!nocheck
-- Effects, Ambience, Quality: every event at every level, caps held each frame, nothing leaks, rooms and house react.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")

local emitted = 0
roblox.implementMethod("ParticleEmitter", "Emit", function(_, n)
	assert(n >= 1 and n == math.floor(n), "bad emit count")
	emitted += n
end)
roblox.implementMethod("Trail", "Clear", function() end)
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	assert(#parts == #cfs, "bulk move sizes")
	for i, p in parts do
		local at = cfs[i].Position
		assert(at == at, "NaN position")
		p.CFrame = cfs[i]
	end
end)
roblox.implementMethod("Model", "GetPivot", function(self)
	if self.PrimaryPart then
		return self.PrimaryPart.CFrame
	end
	local sum, n = roblox.Vector3.zero, 0
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") then
			sum += d.CFrame.Position
			n += 1
		end
	end
	return roblox.CFrame.new(sum / math.max(n, 1))
end)

roblox.implementProperty("Attachment", "WorldPosition", function(self)
	return (self.Parent.CFrame * self.CFrame).Position
end)

local function count(root)
	return #root:GetDescendants()
end

local ORDER = { "Quality", "Effects", "Ambience" }

local function boot(options)
	local h = H.new({ side = "server", quiet = true, touch = options.touch })
	h.require("Shared/Net")
	if options.touch then
		h.services.UserInputService.MouseEnabled = false
	end
	h.side = "client"
	h.localPlayer = h.addPlayer("Ann", 101)
	local I, V, CF = h.env.Instance, h.env.Vector3, h.env.CFrame
	local Lighting = h.game:GetService("Lighting")
	Lighting.Ambient = h.env.Color3.new(0.42, 0.43, 0.47)
	Lighting.Brightness = 2.4
	Lighting.GlobalShadows = true
	h.camera.CFrame = CF.new(-150, 60, 40)
	if options.house then
		h.require("Server/Services/HouseBuilder").build().Parent = h.workspace
	else
		local house = I.new("Folder")
		house.Name = "House"
		local floor = I.new("Part")
		floor.Size = V.new(800, 4, 400)
		floor.CFrame = CF.new(0, -2, 0)
		floor.CanQuery = true
		floor.Parent = house
		house.Parent = h.workspace
	end
	local Kits = h.require("Shared/Config/Kits")
	local bySlot = {}
	for _, c in Kits.Cosmetics do
		bySlot[c.slot] = bySlot[c.slot] or {}
		table.insert(bySlot[c.slot], c.id)
	end
	local state = I.new("Folder")
	state.Name = "MatchState"
	state:SetAttribute("Phase", "Playing")
	state:SetAttribute("EndsAt", h.epoch + 240)
	local slots, rooms = I.new("Folder"), I.new("Folder")
	slots.Name, rooms.Name = "Slots", "Rooms"
	slots.Parent, rooms.Parent = state, state
	local planes = { "sprout", "dart", "bumble", "loop", "comet", "mallard" }
	local function dressSlot(i, seed)
		local s = slots:FindFirstChild(tostring(i))
		s:SetAttribute("PlaneId", planes[(i + seed) % 6 + 1])
		for _, kind in { "Paint", "Decal", "Trail", "Burst", "Propeller" } do
			s:SetAttribute(kind, bySlot[kind][(i + seed) % #bySlot[kind] + 1])
		end
	end
	for i = 1, 12 do
		local s = I.new("Folder")
		s.Name = tostring(i)
		s.Parent = slots
		for k, v in
			{
				UserId = if i == 1 then 101 else 0,
				Team = 2 - i % 2,
				Alive = true,
				Health = 100,
				MaxHealth = 100,
				Special = "",
				Protected = false,
			}
		do
			s:SetAttribute(k, v)
		end
		dressSlot(i, 0)
	end
	for id, owner in { Kitchen = 1, Hallway = 0, Living = 2 } do
		local r = I.new("Folder")
		r.Name = id
		r:SetAttribute("Owner", owner)
		r:SetAttribute("Progress", if owner == 1 then -1 elseif owner == 2 then 1 else 0)
		r:SetAttribute("Contested", false)
		r.Parent = rooms
	end
	state.Parent = h.game:GetService("ReplicatedStorage")

	local PlaneModel = h.require("Shared/PlaneModel")
	local models = {}
	local world = I.new("Folder")
	world.Name = "Planes"
	world.Parent = h.workspace
	local t = { poses = {}, speeds = {}, kicks = 0, settings = { Quality = "Auto", ReduceShake = false } }
	local ctx = {
		Settings = {
			get = function(k)
				return t.settings[k]
			end,
		},
		Pilot = { slot = 1, state = nil },
		CameraRig = {
			kick = function(n)
				assert(n > 0 and n <= 1, "kick")
				t.kicks += 1
			end,
		},
		RemotePlanes = {
			pose = function(i)
				return t.poses[i], t.speeds[i] or 64
			end,
			model = function(i)
				return models[i]
			end,
		},
	}
	function t.build(i)
		if models[i] then
			models[i]:Destroy()
		end
		models[i] = PlaneModel.build(slots:FindFirstChild(tostring(i)):GetAttribute("PlaneId"), { team = 2 - i % 2 }, { detail = false })
		models[i].Parent = world
	end
	for i = 1, 12 do
		t.poses[i] = CF.new(-200 + i * 12, 50, 20)
		t.build(i)
	end
	for _, name in ORDER do
		ctx[name] = h.require("Client/Controllers/" .. name)
	end
	for _, name in ORDER do
		if ctx[name].init then
			ctx[name].init(ctx)
		end
	end
	for _, name in ORDER do
		ctx[name].start(ctx)
	end
	t.h, t.ctx, t.state, t.slots, t.rooms, t.models, t.world, t.dressSlot = h, ctx, state, slots, rooms, models, world, dressSlot
	t.Fx = h.require("Shared/Config/Effects")
	t.V, t.CF = V, CF
	t.effects = h.workspace:FindFirstChild("Effects")
	t.ambience = h.workspace:FindFirstChild("Ambience")
	return t
end

local function game(t, kind, data)
	t.h.receive("Game", kind, data)
end

local WEAPONS = { "pellet", "rocket", "band", "marble", "tack", "firework", "nonsense" }

local function chaos(t, seconds, check)
	local V, CF, Effects = t.V, t.CF, t.ctx.Effects
	local dressed = t.h.env.Instance.new("Part")
	dressed.Parent = t.world
	for frame = 1, seconds * 30 do
		local now = frame / 30
		t.h.camera.CFrame = CF.new(-150 + math.sin(now) * 60, 60, 40)
		for i = 1, 12 do
			local a = now * 1.5 + i
			t.poses[i] = CF.new(-180 + math.cos(a) * 70, 50, math.sin(a) * 60)
				* CF.Angles(0, -a, if frame % 60 < 16 then frame * 0.4 else 0)
			t.speeds[i] = if frame % 50 < 20 then 100 else 60
			local weapon = WEAPONS[(frame + i) % 7 + 1]
			local p = t.poses[i].Position
			Effects.muzzle(i, weapon, p, t.poses[i].LookVector)
			Effects.impact(weapon, p, if frame % 2 == 0 then V.yAxis else nil, i % 3, if frame % 3 == 0 then i else nil)
			Effects.dress(dressed, weapon, i % 2 + 1, frame % 4 ~= 0)
			game(t, "Hit", { slot = i, by = frame % 12 + 1, damage = 30, pos = p, weapon = weapon })
			game(t, "Bounce", { slot = i, pos = p })
			local s = t.slots:FindFirstChild(tostring(i))
			s:SetAttribute("Health", if frame % 90 < 45 then 20 else 100)
			s:SetAttribute("Protected", (frame + i * 5) % 80 < 30)
			s:SetAttribute("Special", if frame % 40 < 10 then "firework" else "")
		end
		if frame % 7 == 0 then
			local i = (frame // 7) % 12 + 1
			local p = t.poses[i].Position
			game(t, "Down", { slot = i, by = i % 12 + 1, pos = p, vel = V.new(60, 0, 10) })
			game(t, "Drop", { id = frame, pos = p, parts = 4 })
			game(t, "DropTaken", { id = frame - 35, slot = i })
			game(t, "Spawn", { slot = i % 12 + 1, cf = t.poses[i] })
			game(t, "Capture", { room = "Kitchen", team = i % 2 + 1, slots = { 1 } })
			game(t, "Pickup", { slot = i, id = "K1", kind = "rocket" })
			game(t, "Train", { state = "taken", slot = i })
			game(t, "Streak", { slot = i, count = 3 })
			game(t, "Results", { winner = i % 3 })
			local r = t.rooms:FindFirstChild("Kitchen")
			r:SetAttribute("Owner", i % 3)
			r:SetAttribute("Progress", (i % 5 - 2) / 2)
			r:SetAttribute("Contested", i % 2 == 0)
			t.state:SetAttribute("Phase", ({ "Warmup", "Playing", "Finale", "Results" })[i % 4 + 1])
			t.dressSlot(i, frame)
			t.build(i)
			-- junk
			for _, kind in
				{ "Hit", "Down", "Spawn", "Capture", "Pickup", "Drop", "DropTaken", "Train", "Bounce", "Streak", "Results", "Phase", "Nope" }
			do
				game(t, kind, {})
				game(t, kind, nil)
				game(
					t,
					kind,
					{ slot = 99, by = "x", pos = V.new(0 / 0, 0, 0), id = {}, room = 5, cf = 1, count = "a", damage = "z", team = 7 }
				)
			end
			Effects.impact("pellet", V.new(0 / 0, 0, 0), V.yAxis, 1)
			Effects.splat(p, V.zero, t.h.env.Color3.new())
		end
		t.h.step(1 / 30)
		if check then
			check()
		end
	end
	dressed:Destroy()
end

-- Everything back at rest: no fights, no planes in trouble
local function calm(t, seconds)
	t.state:SetAttribute("Phase", "Playing")
	t.state:SetAttribute("EndsAt", t.h.epoch + t.h.now + 239)
	for i = 1, 12 do
		local s = t.slots:FindFirstChild(tostring(i))
		s:SetAttribute("Health", 100)
		s:SetAttribute("Protected", false)
		s:SetAttribute("Special", "")
		t.dressSlot(i, 0)
		t.build(i)
		t.speeds[i] = 60
	end
	t.h.step(1 / 10, seconds * 10)
end

local function noErrors(t, where)
	assert(#t.h.errors == 0, where .. ": " .. tostring(t.h.errors[1]))
	assert(not t.h.warnings, where .. " warned: " .. tostring(t.h.warnings and t.h.warnings[1]))
end

-- 1. Spam at every level: caps hold on every frame; afterwards the world is exactly as big as before
for _, level in { "Low", "Medium", "High" } do
	local t = boot({})
	t.settings.Quality = level
	calm(t, 5)
	assert(t.ctx.Quality.level() == level, "manual level")
	-- after one busy spell every lazily made model exists; from then on nothing may grow
	chaos(t, 4)
	calm(t, 30)
	local base, baseWorld = count(t.effects), count(t.h.workspace)
	local top = { chips = 0, bursts = 0, splats = 0, drops = 0 }
	emitted = 0
	chaos(t, 12, function()
		local s = t.ctx.Effects.stats()
		assert(s.chips <= t.Fx.Caps.chips[level] and s.chipParts == t.Fx.Caps.chips[level], "chips " .. s.chips .. "/" .. s.chipParts)
		assert(s.pops <= t.Fx.Caps.pops[level] and s.splats <= t.Fx.Caps.splats[level] and s.dropModels <= 14, "caps")
		-- your own fall and your own shoot-downs always show, on top of the cap
		assert(s.bursts <= 12, "bursts")
		for k in top do
			top[k] = math.max(top[k], s[k])
		end
	end)
	noErrors(t, level)
	assert(
		emitted > 500
			and top.chips >= t.Fx.Caps.chips[level] * 0.9
			and top.splats == t.Fx.Caps.splats[level]
			and top.bursts >= 2
			and top.drops >= 3,
		"the spam did not fill the pools"
	)
	assert(t.kicks > 0, "no kicks")
	calm(t, 30)
	for i = 1, 12 do
		t.slots:FindFirstChild(tostring(i)):SetAttribute("Alive", false) -- bubble trails are chips too
	end
	t.h.step(1 / 30, 120)
	local s = t.ctx.Effects.stats()
	assert(s.chips == 0 and s.pops == 0 and s.splats == 0 and s.bursts == 0 and s.drops == 0, "something never ended")
	assert(
		count(t.effects) == base and count(t.h.workspace) == baseWorld,
		`leaked: {base} -> {count(t.effects)}, world {baseWorld} -> {count(t.h.workspace)}`
	)
	noErrors(t, level .. " rest")
	print(`effects {level}: {base} pooled instances, peak {top.chips} chips {top.splats} splats {top.bursts} bursts`)
end

-- 2. Changing level mid-fight shrinks and grows the pools
do
	local t = boot({})
	for _, level in { "High", "Low", "Medium", "Low", "High", "Low" } do
		t.settings.Quality = level
		chaos(t, 2)
	end
	calm(t, 30)
	assert(t.ctx.Effects.stats().chipParts == t.Fx.Caps.chips.Low, "pool did not shrink")
	noErrors(t, "switching")
end

-- 3. Quality: start by device, slow steps, no flicker, reduced shake
do
	local t = boot({ touch = true })
	local Q = t.ctx.Quality
	assert(Q.device() == "phone" and Q.level() == "Medium", "phones start on Medium")
	t.h.step(1 / 60, 60 * 9)
	t.h.step(0.2, 4) -- loading hitches
	assert(Q.level() == "Medium", "judged too early")
	local changes = 0
	Q.onChange(function()
		changes += 1
	end)
	t.h.step(1 / 20, 20 * 8)
	assert(Q.level() == "Low" and changes == 1, "20 fps must drop to Low")
	assert(t.h.game:GetService("Lighting").GlobalShadows == false, "Low keeps shadows")
	t.h.step(1 / 60, 60 * 60)
	assert(Q.level() == "Low", "went back up too soon")
	t.h.step(1 / 60, 60 * 60)
	assert(Q.level() == "Medium" or Q.level() == "High", "never recovered")
	-- a device that can only just manage: few changes in ten minutes
	changes = 0
	for _ = 1, 300 do
		t.h.step(if Q.level() == "Low" then 1 / 60 else 1 / 24, if Q.level() == "Low" then 120 else 48)
	end
	assert(changes <= 8, "flickers: " .. changes)
	t.settings.Quality = "High"
	t.h.step(1 / 20, 20 * 10)
	assert(Q.level() == "High", "a choice must win")
	t.settings.ReduceShake = true
	t.h.step(1 / 30, 30)
	t.kicks = 0
	game(t, "Bounce", { slot = 1, pos = t.poses[1].Position })
	t.ctx.Effects.blast("firework", t.h.camera.CFrame.Position, 1)
	assert(t.kicks == 0, "shook with reduced shake")
	assert(boot({}).ctx.Quality.level() == "High", "computers start on High")
	noErrors(t, "quality")
end

-- 3b. One thing at a time, in a quiet world
do
	local t = boot({})
	local E, V = t.ctx.Effects, t.V
	t.settings.Quality = "High"
	calm(t, 6)
	t.state:SetAttribute("Phase", "Warmup") -- no leaves from the front door
	local function named(name, live)
		local list = {}
		for _, d in t.effects:GetDescendants() do
			if d.Name == name and (not live or d.CFrame.Position.Y < 1000) then
				table.insert(list, d)
			end
		end
		return list
	end
	local function quiet()
		t.h.step(1 / 30, 150)
		assert(E.stats().chips == 0, `chips still flying: {E.stats().chips} at {t.h.now} {t.h.errors[1]}`)
	end
	-- the pickup's bits chase the plane and arrive
	for i = 1, 12 do
		t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
	end
	quiet()
	t.poses[1] = t.CF.new(-150, 40, -60)
	game(t, "Pickup", { slot = 1, id = "K1", kind = "rocket" })
	assert(E.stats().chips >= 5, "nothing collected")
	noErrors(t, "collect")
	quiet()
	noErrors(t, "collect")
	-- a wreck's parts hang there, sink, and fly to whoever takes them
	game(t, "Drop", { id = 7, pos = V.new(-150, 40, 0), parts = 4, floor = 20 })
	t.h.step(1 / 30, 150)
	assert(E.stats().drops == 1 and E.stats().chips == 0, "drop")
	local pile = named("parts")[1] or t.effects:FindFirstChildWhichIsA("Model")
	assert(pile and math.abs(pile.PrimaryPart.CFrame.Position.Y - 20) < 1, "drop should sink to its floor")
	game(t, "DropTaken", { id = 7, slot = 1 })
	assert(E.stats().drops == 0 and E.stats().chips > 0, "drop taken")
	quiet()
	-- never collected: it leaves by itself
	game(t, "Drop", { id = 8, pos = V.new(-150, 40, 0), parts = 4 })
	t.h.step(1 / 30, 30 * 15)
	assert(E.stats().drops == 0, "drop stayed for ever")

	-- a miss leaves team paint on the surface, a hit leaves none
	E.impact("pellet", V.new(-150, 0, 10), V.yAxis, 2)
	local paint = named("Splat", true)
	assert(#paint == 3 and paint[1].CFrame.Position.Y < 0.2, "splat")
	local blue = t.h.require("Shared/Paints").Team[2]
	assert(math.abs(paint[1].Color.B - blue.B) < 0.01, "splat colour")
	E.impact("pellet", V.new(-150, 30, 10), V.yAxis, 2, 5)
	assert(#named("Splat", true) == 3, "a hit left a splat in the air")

	-- every burst look, and the pieces land on the floor
	local Kits = t.h.require("Shared/Config/Kits")
	for _, c in Kits.Cosmetics do
		if c.slot == "Burst" then
			quiet()
			t.slots:FindFirstChild("3"):SetAttribute("Burst", c.id)
			t.slots:FindFirstChild("3"):SetAttribute("Alive", true)
			t.h.step(1 / 30, 60)
			local before = E.stats().chips
			game(t, "Down", { slot = 3, pos = V.new(-150, 12, 0), vel = V.new(40, 0, 0) })
			assert(E.stats().chips - before >= 14, c.id .. " shows nothing")
			local pieces = 0
			for _, m in t.effects:GetChildren() do
				if m.ClassName == "Model" and m:GetAttribute("Piece") then
					pieces += 1
				end
			end
			assert(pieces == 8, "a plane is 8 pieces, saw " .. pieces)
			t.h.step(1 / 30, 55)
			for _, m in t.effects:GetChildren() do
				if m.ClassName == "Model" and m:GetAttribute("Piece") then
					local y = m.PrimaryPart.CFrame.Position.Y
					assert(y > 0 and y < 14, "piece at height " .. y)
				end
			end
			t.slots:FindFirstChild("3"):SetAttribute("Alive", false)
			t.h.step(1 / 30, 40)
			assert(E.stats().bursts == 0, "pieces never left")
		end
	end
	-- every trail look switches on, and streaks come only with boost
	local function lit(class)
		local n = 0
		for _, d in t.models[1]:GetDescendants() do
			if d.ClassName == class and string.sub(d.Name, 1, 2) == "Fx" and d.Enabled then
				n += 1
			end
		end
		return n
	end
	t.speeds[1] = 60
	for _, c in Kits.Cosmetics do
		if c.slot == "Trail" then
			t.slots:FindFirstChild("1"):SetAttribute("Trail", c.id)
			local most, bubbles = 0, 0
			for _ = 1, 30 do
				t.h.step(1 / 30)
				most = math.max(most, lit("Trail") + lit("ParticleEmitter"))
				bubbles = math.max(bubbles, E.stats().chips)
			end
			assert(most > 0, c.id .. " shows nothing")
			local calmLit = most
			t.speeds[1] = 100
			t.h.step(1 / 30, 3)
			t.speeds[1] = 60
			assert(lit("ParticleEmitter") > 0 and lit("Trail") + lit("ParticleEmitter") > calmLit - 1, c.id .. " boost")
			t.h.step(1 / 30, 15)
		end
	end
	-- the winner's colour rains
	quiet()
	game(t, "Results", { winner = 2 })
	t.state:SetAttribute("Phase", "Results")
	t.h.step(1 / 30, 60)
	local mine = 0
	for _, d in named("Chip", true) do
		mine += if math.abs(d.Color.B - blue.B) < 0.01 and math.abs(d.Color.R - blue.R) < 0.01 then 1 else 0
	end
	assert(mine >= 8, "no confetti in the winner's colour")
	t.h.step(1 / 30, 30 * 14)
	assert(E.stats().chips <= 2, "confetti never ends")
	noErrors(t, "one by one")
end

-- 4. The real house: lamps, hoops and levers follow the owner; steam, fan and door follow the clock
do
	local t = boot({ house = true })
	local house = t.h.workspace:FindFirstChild("House")
	local Colors = t.Fx.Colors
	local function lamps(room)
		local list = {}
		for _, d in house:GetDescendants() do
			if d:GetAttribute("RoomLight") == room and d:IsA("Light") then
				table.insert(list, d)
			end
		end
		return list
	end
	local function near(a, b)
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.02
	end
	local function hoop(room)
		local lit, all = { 0, 0 }, 0
		for _, d in house:GetDescendants() do
			if d.Name == "HoopGlow" and d:GetAttribute("RoomLight") == room then
				all += 1
				for team = 1, 2 do
					if near(d.Color, Colors.lit[team]) then
						lit[team] += 1
					end
				end
			end
		end
		return lit, all
	end
	local function lever(room)
		return house:FindFirstChild("Switch_" .. room, true):FindFirstChild("SwitchLever")
	end
	t.h.step(1 / 30, 90)
	noErrors(t, "boot house")
	local kitchen, hall = lamps("Kitchen"), lamps("Hallway")
	assert(#kitchen > 0 and #hall > 0 and #lamps("Living") > 0, "no lamps found")
	local red = Colors.lit[1]:Lerp(Colors.white, 0.25)
	local blue = Colors.lit[2]:Lerp(Colors.white, 0.25)
	for _, l in kitchen do
		assert(near(l.Color, red), `kitchen starts red: {l:GetFullName()} {l.Color} not {red}`)
	end
	local lit, all = hoop("Kitchen")
	assert(lit[1] == all and all > 20, "kitchen hoop")
	assert(hoop("Hallway")[1] == 0, "hall hoop dark")
	local dark = hall[1].Brightness
	local before = lever("Hallway").CFrame

	-- half way: half a hoop, light still off
	local r = t.rooms:FindFirstChild("Hallway")
	r:SetAttribute("Progress", 0.5)
	t.h.step(1 / 30, 30)
	lit, all = hoop("Hallway")
	assert(lit[2] > all * 0.4 and lit[2] < all * 0.65, "half a hoop: " .. lit[2])
	r:SetAttribute("Progress", 1)
	r:SetAttribute("Owner", 2)
	game(t, "Capture", { room = "Hallway", team = 2, slots = { 2 } })
	t.h.step(1 / 30, 3)
	local far, close = 0, 0
	for _, l in hall do
		if near(l.Color, blue) then
			close += 1
		else
			far += 1
		end
	end
	assert(far > 0, "the colour should sweep, not jump")
	t.h.step(1 / 30, 120)
	for _, l in hall do
		assert(near(l.Color, blue), "hall lamp not blue")
	end
	assert(hall[1].Brightness > dark * 3, "lamp did not come on")
	assert((lever("Hallway").CFrame.LookVector - before.LookVector).Magnitude > 0.2, "lever did not flip")
	assert((lever("Hallway").CFrame.Position - before.Position).Magnitude < 0.01, "lever moved away")

	-- the room you are in takes its owner's colour
	t.h.camera.CFrame = t.CF.new(0, 60, 0)
	t.h.step(1 / 30, 120)
	local a = t.h.game:GetService("Lighting").Ambient
	assert(a.B > a.R, "hall air is not blue")
	r:SetAttribute("Owner", 0)
	r:SetAttribute("Progress", 0)
	t.h.step(1 / 30, 120)
	assert(hall[1].Brightness < dark * 1.05, "firework or pass leaves the room dark")

	-- events by the clock
	local rules = t.h.require("Shared/Config/Match").RoomEvents
	local function clockTo(at)
		t.state:SetAttribute("Phase", "Playing")
		t.state:SetAttribute("EndsAt", t.h.epoch + t.h.now + 240 - at)
	end
	local ghost = house:FindFirstChild("DoorGhost", true)
	assert(ghost and ghost.CanQuery, "nothing blocks the doorway while the door swings")
	local function air(name)
		for _, e in t.ambience:FindFirstChild(name):GetChildren() do
			local ok, on = pcall(function()
				return e.Enabled
			end)
			return ok and on
		end
	end
	local spots = { steam = { -150, 60, 40, "SteamColumn" }, fan = { 224, 60, 0, "FanAir" }, door = { 0, 60, -60, "DoorDraft" } }
	local moving = {
		steam = house:FindFirstChild("KettleLid", true):FindFirstChildWhichIsA("BasePart"),
		fan = house:FindFirstChild("FanBlades", true):FindFirstChild("Blade"),
		door = house:FindFirstChild("FrontDoor", true):FindFirstChild("Slab"),
	}
	for kind, spot in spots do
		local rule = rules[kind]
		t.h.camera.CFrame = t.CF.new(spot[1], spot[2], spot[3])
		clockTo(rule.first - rule.warning - 5)
		t.h.step(1 / 30, 120) -- whatever ran before settles
		local rest = moving[kind].CFrame
		assert(t.ctx.Ambience.event(kind) == "off" and not air(spot[4]), kind .. " early")
		t.h.step(1 / 30, 75) -- into the warning
		assert(t.ctx.Ambience.event(kind) == "cue" and not air(spot[4]), kind .. " cue")
		local function moved()
			local now = moving[kind].CFrame
			return (now.Position - rest.Position).Magnitude
				+ (now.LookVector - rest.LookVector).Magnitude
				+ (now.UpVector - rest.UpVector).Magnitude
		end
		local most = 0
		for _ = 1, 20 do
			t.h.step(1 / 30)
			most = math.max(most, moved())
		end
		assert(most > 0.02, kind .. " gives no sign before it starts")
		t.h.step(1 / 30, 75)
		local state, power = t.ctx.Ambience.event(kind)
		assert(state == "on" and power == 1 and air(spot[4]), kind .. " on")
		if kind == "door" then
			assert(moved() > 1 and moving.door.CFrame.Position.Z > rest.Position.Z + 10, "door must open inwards")
			assert(not moving.door.CanQuery, "door leaf blocks")
		elseif kind == "fan" then
			assert(math.abs(moving.fan.CFrame.Position.Y - rest.Position.Y) < 0.01, "fan blades must stay level")
		end
		t.h.step(1 / 30, math.ceil((rule.length + 8) * 30))
		assert(t.ctx.Ambience.event(kind) == "off" and not air(spot[4]), kind .. " never stopped")
		if kind ~= "fan" then
			assert(moved() < 0.05, kind .. " did not reset: " .. moved())
		end
	end

	-- train smoke
	local train = t.h.require("Shared/TrainModel").build()
	train.engine.Parent = t.world
	t.ctx.Ambience.train(train.engine)
	local mark = train.engine:FindFirstChild("Smoke", true)
	assert(#mark:GetChildren() == 1, "no smoke")
	t.ctx.Ambience.train(nil)
	assert(#mark:GetChildren() == 0, "smoke stayed")
	noErrors(t, "house")
end
print("effects ok")
