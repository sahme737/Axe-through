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

-- What a lamp shows for a colour: its own light, part of the way to it
local function lampWant(t, lamp, color)
	local mix = if color == t.Fx.Colors.golden then 0.75 else t.Fx.Capture.lampMix[if color == t.Fx.Colors.lit[2] then 2 else 1]
	return lamp:GetAttribute("TestBase"):Lerp(color, mix)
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
	Lighting.Ambient = h.env.Color3.new(0.8, 0.77, 0.73)
	Lighting.Brightness = 3
	Lighting.GlobalShadows = true
	Lighting.OutdoorAmbient = h.env.Color3.new(0.5, 0.52, 0.56)
	Lighting.ClockTime = 11
	h.camera.CFrame = CF.new(-150, 60, 40)
	h.camera.ViewportSize, h.camera.FieldOfView = h.env.Vector2.new(844, 390), 72
	if options.house then
		h.require("Server/Services/HouseBuilder").build().Parent = h.workspace
		for _, d in h.workspace:GetDescendants() do
			if d:IsA("Light") then
				d:SetAttribute("TestBase", d.Color)
			end
		end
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
	h.track(state)

	local PlaneModel = h.require("Shared/PlaneModel")
	local models = {}
	local world = I.new("Folder")
	world.Name = "Planes"
	world.Parent = h.workspace
	local t = {
		things = {},
		brakes = {},
		hidden = {},
		threat = {},
		poses = {},
		speeds = {},
		kicks = 0,
		settings = { Quality = "Auto", ReduceShake = false },
	}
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
			punch = function(degrees, seconds)
				assert(degrees > 0 and degrees < 15 and seconds < 1, "punch")
				t.punches = (t.punches or 0) + 1
			end,
		},
		Threat = {
			on = function(kind, fn)
				t.threat[kind] = fn
			end,
		},
		Things = {
			model = function(n)
				return t.things[n]
			end,
		},
		RemotePlanes = {
			pose = function(i)
				return t.poses[i], t.speeds[i] or 40
			end,
			sees = function(i)
				return not t.hidden[i]
			end,
			braking = function(i)
				return t.brakes[i] == true
			end,
			boosting = function(i)
				return (t.speeds[i] or 40) > 55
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
	t.list = h.require("Shared/TargetRules").list
	t.by = h.require("Shared/TargetRules").byNumber
	t.V, t.CF = V, CF
	t.effects = h.workspace:FindFirstChild("Effects")
	t.ambience = h.workspace:FindFirstChild("Ambience")
	return t
end

local function game(t, kind, data)
	t.h.receive("Game", kind, data)
end

local WEAPONS = { "pellet", "rocket", "band", "marble", "cork", "firework", "nonsense" }

local function chaos(t, seconds, check)
	local V, CF, Effects = t.V, t.CF, t.ctx.Effects
	local dressed = t.h.env.Instance.new("Part")
	local smashed = 0
	dressed.Parent = t.world
	for frame = 1, seconds * 30 do
		local now = frame / 30
		t.h.camera.CFrame = CF.new(-150 + math.sin(now) * 60, 60, 40)
		for i = 1, 12 do
			local a = now * 1.5 + i
			t.poses[i] = CF.new(-180 + math.cos(a) * 70, 50, math.sin(a) * 60)
				* CF.Angles(0, -a, if frame % 60 < 16 then frame * 0.4 else 0)
			t.speeds[i] = if frame % 50 < 20 then 64 else 38
			t.brakes[i] = (frame + i * 7) % 70 < 25
			local weapon = WEAPONS[(frame + i) % 7 + 1]
			local p = t.poses[i].Position
			Effects.muzzle(i, weapon, p, t.poses[i].LookVector)
			Effects.hit(i, p, weapon)
			Effects.impact(weapon, p, if frame % 2 == 0 then V.yAxis else nil, i % 3, if frame % 3 == 0 then i else nil)
			Effects.dress(dressed, weapon, i % 2 + 1, frame % 4 ~= 0)
			game(t, "Hit", { slot = i, by = frame % 12 + 1, damage = 30, pos = p, weapon = weapon })
			game(t, "Bounce", { slot = i, pos = p })
			local thing = t.list[(frame + i) % #t.list + 1]
			Effects.thingHit(thing.n, thing.position, if frame % 9 == 0 then 45 else 7, i % 2 == 0)
			local s = t.slots:FindFirstChild(tostring(i))
			s:SetAttribute("Health", if frame % 90 < 45 then 20 else 100)
			s:SetAttribute("Protected", (frame + i * 5) % 80 < 30)
			s:SetAttribute("Special", if frame % 40 < 10 then "firework" else "")
		end
		if frame % 7 == 0 then
			local i = (frame // 7) % 12 + 1
			local p = t.poses[i].Position
			game(t, "Down", { slot = i, by = i % 12 + 1, pos = p, vel = V.new(60, 0, 10) })
			game(t, "Drop", { id = frame, pos = p, batteries = 4 })
			game(t, "DropTaken", { id = frame - 35, slot = i, batteries = 4 })
			game(t, "Spawn", { slot = i % 12 + 1, cf = t.poses[i] })
			game(t, "PowerUp", { slot = i, power = frame % 4 + 2 })
			for _ = 1, 2 do
				smashed += 1
				local target = t.list[smashed % #t.list + 1]
				local how = ({ "shot", "splash", "ram" })[smashed % 3 + 1]
				Effects.thingDown(target.n, target, CF.new(target.position), i, how)
			end
			Effects.baseStage(i % 2 + 1, frame % 5)
			t.state:SetAttribute("Pillows", frame % 3)
			t.state:SetAttribute("RedHome", if frame % 2 == 0 then "Kitchen" else "Living")
			game(t, "Pickup", { slot = i, id = "K1", kind = "rocket" })
			game(t, "Train", { state = "taken", slot = i })
			game(t, "Streak", { slot = i, count = 3 })
			game(t, "Results", { winner = i % 3, late = i % 5 == 0 })
			local moment = ({ "double", "triple", "storm", "payback", "ender", "slipped", "thread", "last", "wingmates", "junk" })[i % 10 + 1]
			local jobs = { "bomber", "plan", "jar", "boats", "toaster", "train", "junk" }
			local states = { "coming", "start", "taken", "dropped", "back", "slice", "end", "end", "junk" }
			game(t, "Job", {
				kind = jobs[(frame // 7) % 7 + 1],
				state = states[frame % 9 + 1],
				owner = frame % 3,
				winner = i % 3,
				slot = i,
				pos = p,
			})
			game(t, "Moment", { slot = i, kind = moment, other = i % 12 + 1, count = 3 })
			game(t, "Secret", { slot = i, id = "x", count = i % 7, total = 6 })
			t.state:SetAttribute("Phase", ({ "Warmup", "Playing", "Finale", "Results" })[i % 4 + 1])
			t.dressSlot(i, frame)
			t.build(i)
			-- junk
			for _, kind in
				{
					"Hit",
					"Down",
					"Spawn",
					"PowerUp",
					"BaseDown",
					"Job",
					"Pickup",
					"Drop",
					"DropTaken",
					"Train",
					"Bounce",
					"Streak",
					"Results",
					"Phase",
					"Moment",
					"Secret",
					"Nope",
				}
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
			Effects.thingDown(999, nil, CF.new(), nil, nil)
			Effects.thingHit(999, p, 5)
			Effects.thingHit(141, V.new(0 / 0, 0, 0), 5)
			Effects.baseStage(7, 1)
			Effects.powerUp(99, 3)
			Effects.jobEnd("junk", 9, V.new(0 / 0, 0, 0), nil)
			Effects.jobEnd(nil, nil)
			Effects.powerUp(1, 0 / 0)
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
	t.state:SetAttribute("Pillows", 0)
	for i = 1, 12 do
		local s = t.slots:FindFirstChild(tostring(i))
		s:SetAttribute("Health", 100)
		s:SetAttribute("Protected", false)
		s:SetAttribute("Special", "")
		t.dressSlot(i, 0)
		t.build(i)
		t.speeds[i], t.brakes[i] = 38, nil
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
	local top = { chips = 0, bursts = 0, splats = 0, drops = 0, shows = 0 }
	emitted = 0
	chaos(t, 12, function()
		local s = t.ctx.Effects.stats()
		assert(s.chips <= t.Fx.Caps.chips[level] and s.chipParts == t.Fx.Caps.chips[level], "chips " .. s.chips .. "/" .. s.chipParts)
		assert(s.pops <= t.Fx.Caps.pops[level] and s.splats <= t.Fx.Caps.splats[level] and s.halos <= 40, "caps")
		-- your own fall and your own shoot-downs always show, on top of the cap
		assert(s.bursts <= 12, "bursts")
		assert(s.shows <= t.Fx.Things.shows[level] + 8, "shows " .. s.shows)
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
	assert(
		s.chips == 0
			and s.pops == 0
			and s.splats == 0
			and s.bursts == 0
			and s.drops == 0
			and s.ribbons == 0
			and s.later == 0
			and s.shows == 0,
		"something never ended"
	)
	assert(
		count(t.effects) == base and count(t.h.workspace) == baseWorld,
		`leaked: {base} -> {count(t.effects)}, world {baseWorld} -> {count(t.h.workspace)}`
	)
	noErrors(t, level .. " rest")
	print(`effects {level}: {base} pooled instances, peak {top.chips} chips {top.splats} splats {top.bursts} bursts {top.shows} shows`)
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
	t.h.step(1 / 60, 60 * 18) -- past the first seconds, where a level comes back as soon as it runs well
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

-- 3a. A film has its own light: ours waits for its end, and only real stutter lowers the level, never to Low
do
	local t = boot({})
	local Q = t.ctx.Quality
	local light = t.h.game:GetService("Lighting")
	local Stage = t.h.require("Client/Stage")
	t.h.step(1 / 60, 60 * 30)
	assert(Q.level() == "High")
	Stage.film(true)
	light.Brightness, light.ExposureCompensation, light.ClockTime = 1.25, 0.75, 3
	local function own(where)
		assert(
			light.Brightness == 1.25 and light.ExposureCompensation == 0.75 and light.ClockTime == 3,
			where .. ": the film's light was touched"
		)
	end
	t.h.step(1 / 40, 40 * 20)
	assert(Q.level() == "High", "40 fps is enough for a film")
	t.h.step(1 / 20, 20 * 40)
	assert(Q.level() == "Medium", "20 fps: one level, not two, is " .. Q.level())
	own("one level down")
	Q.relight()
	t.h.step(1 / 20, 5)
	own("relight")
	Stage.film(false)
	t.h.step(1 / 60, 2)
	assert(light.Brightness ~= 1.25 and light.ExposureCompensation ~= 0.75 and light.ClockTime ~= 3, "the light of the map comes back")
	noErrors(t, "film")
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
	-- a bundle of batteries glows, rises from what broke, and its bits fly to whoever takes it
	game(t, "Drop", { id = 7, pos = V.new(-150, 40, 0), batteries = 3, floor = 20 })
	t.h.step(1 / 30, 2)
	local halo = named("Halo", true)[1]
	assert(halo and halo.CFrame.Position.Y < 36, "the glow should come up from below")
	t.h.step(1 / 30, 60)
	assert(E.stats().drops == 1 and math.abs(halo.CFrame.Position.Y - 40) < 1.5, "glow")
	quiet()
	game(t, "DropTaken", { id = 7, slot = 1, batteries = 3 })
	assert(E.stats().drops == 0 and E.stats().chips > 3 and #named("Halo", true) == 0, "bundle taken")
	quiet()
	-- never collected: it leaves by itself
	game(t, "Drop", { id = 8, pos = V.new(-150, 40, 0), batteries = 3 })
	t.h.step(1 / 30, 30 * 15)
	assert(E.stats().drops == 0, "glow stayed for ever")

	-- a miss leaves team paint on the surface, a hit leaves none
	E.impact("pellet", V.new(-150, 0, 10), V.yAxis, 2)
	local paint = named("Splat", true)
	assert(#paint == 3 and paint[1].CFrame.Position.Y < 0.2, "splat")
	assert(math.abs(paint[1].Color.R - t.Fx.Splat.paint[2].R) < 0.01, "splat colour")
	local blue = t.h.require("Shared/Paints").Team[2]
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
	t.speeds[1] = 38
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
			t.speeds[1] = 64
			t.h.step(1 / 30, 3)
			t.speeds[1] = 38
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

-- 5. The polish pass: your own hits, moments, late news
do
	local t = boot({})
	local E, V = t.ctx.Effects, t.V
	t.settings.Quality = "High"
	calm(t, 6)
	for i = 1, 12 do
		t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
	end
	t.state:SetAttribute("Phase", "Warmup")
	t.h.step(1 / 30, 150)
	local spot = t.poses[2].Position
	local function marks()
		local white, line = 0, 0
		for _, d in t.effects:GetChildren() do
			if d.Name == "Mark" and d.Enabled then
				if d.FillTransparency < 0.5 then
					white += 1
				else
					line += 1
				end
			end
		end
		return white, line
	end
	-- the event alone shows nothing for the shooter; the call shows it once
	game(t, "Hit", { slot = 2, by = 1, damage = 7, pos = spot, weapon = "pellet" })
	assert(E.stats().chips == 0 and E.stats().pops == 0, "own hit drawn from the raw event")
	game(t, "Hit", { slot = 2, by = 1, damage = 22, pos = spot, weapon = "ram" })
	assert(E.stats().chips == 0 and E.stats().pops == 0, "own ram drawn twice")
	E.hit(2, spot, "pellet")
	assert(E.stats().chips > 0 and E.stats().pops == 1, "own hit not drawn")
	E.hit({ slot = 2, pos = spot, weapon = "pellet" })
	assert(E.stats().pops == 2, "own hit as a table")
	-- the white flash: 0.08 s, at most three a second when it is large on screen, none with reduced shake
	t.h.camera.CFrame = t.CF.new(spot + V.new(0, 3, 15))
	local flashes, was, longest, run = 0, false, 0, 0
	for _ = 1, 180 do
		E.hit(2, spot, "pellet")
		t.h.step(1 / 60)
		local on = marks() > 0
		flashes += if on and not was then 1 else 0
		run = if on then run + 1 else 0
		longest = math.max(longest, run)
		was = on
	end
	assert(flashes >= 8 and flashes <= 9 and longest <= 5, `white flashes in 3 s: {flashes}, frames {longest}`)
	t.settings.ReduceShake = true
	t.h.step(1 / 30, 30)
	t.kicks = 0
	for _ = 1, 60 do
		E.hit(2, spot, "pellet")
		game(t, "Hit", { slot = 1, by = 2, damage = 30, pos = spot, weapon = "pellet" })
		t.h.step(1 / 60)
		assert(marks() == 0, "flashed with reduced shake")
	end
	assert(t.kicks == 0, "kicked with reduced shake")
	t.h.camera.CFrame = t.CF.new(-150, 60, 40)
	t.settings.ReduceShake = false
	t.h.step(1 / 30, 60)

	-- late news leaves no burst, and an old bundle is up in its place already
	game(t, "Down", { slot = 3, by = 1, pos = spot, vel = V.zero, late = true })
	game(t, "Moment", { slot = 1, kind = "storm", late = true })
	game(t, "Drop", { id = 1, pos = V.new(-150, 60, 0), batteries = 3, floor = 14, age = 3, late = true })
	game(t, "Drop", { id = 2, pos = V.new(-150, 60, 0), batteries = 3, floor = 14, age = 99, late = true })
	t.h.step(1 / 30)
	local s = E.stats()
	assert(s.bursts == 0 and s.chips == 0 and s.drops == 1, "late events burst")
	for _, d in t.effects:GetChildren() do
		if d.Name == "Halo" then
			assert(math.abs(d.CFrame.Position.Y - 60) < 1.5, "late bundle height")
		end
	end
	game(t, "DropTaken", { id = 1, slot = 0 })

	-- your own shoot-down is the bigger one
	local function chipsOf(by)
		t.h.step(1 / 30, 150)
		t.slots:FindFirstChild("4"):SetAttribute("Alive", true)
		t.h.step(1 / 30, 30)
		game(t, "Down", { slot = 4, by = by, pos = spot, vel = V.zero })
		return E.stats().chips
	end
	local theirs = chipsOf(5)
	assert(chipsOf(1) > theirs * 1.4, "own shoot-down looks like any other")

	for _, kind in { "triple", "storm", "payback" } do
		t.h.step(1 / 30, 150)
		assert(E.stats().chips == 0, "still flying")
		game(t, "Moment", { slot = 1, kind = kind, other = 4 })
		t.h.step(1 / 30, 3)
		assert(E.stats().chips > 5, kind .. " shows nothing")
	end
	t.h.step(1 / 30, 150)
	game(t, "Secret", { slot = 1, id = "a", count = 2, total = 6 })
	assert(E.stats().chips >= 20, "secret shows nothing")

	-- one ribbon for two messages; three seconds; gone at once if one goes down
	local function beams()
		local n = 0
		for _, d in t.effects:GetDescendants() do
			n += if d.ClassName == "Beam" and d.Enabled then 1 else 0
		end
		return n
	end
	game(t, "Moment", { slot = 1, other = 5, kind = "wingmates" })
	game(t, "Moment", { slot = 5, other = 1, kind = "wingmates" })
	t.h.step(1 / 30, 80)
	assert(beams() == 1 and E.stats().ribbons == 1, "ribbon")
	t.h.step(1 / 30, 15)
	assert(beams() == 0 and E.stats().ribbons == 0, "ribbon stayed")
	game(t, "Moment", { slot = 1, other = 5, kind = "wingmates" })
	t.h.step(1 / 30, 5)
	t.slots:FindFirstChild("5"):SetAttribute("Alive", false)
	t.h.step(1 / 30, 5)
	assert(beams() == 0, "ribbon to nobody")

	-- boost: lines once, one kick
	t.h.step(1 / 30, 150)
	t.kicks = 0
	t.speeds[1] = 64
	t.h.step(1 / 30, 4)
	assert(E.stats().chips > 0 and t.kicks == 1, "boost start")
	t.h.step(1 / 30, 30)
	assert(E.stats().chips == 0 and t.kicks == 1, "speed lines went on")
	noErrors(t, "polish")
end

-- 6. Lamps burn in the colour of who lives there; nobody's hall burns in its own; swapping homes and back leaves no trace
do
	local t = boot({ house = true })
	local house = t.h.workspace:FindFirstChild("House")
	local function lamps()
		local list = {}
		for i, d in house:GetDescendants() do
			if d:IsA("Light") or d:GetAttribute("RoomLight") then
				list[i] = { d:GetAttribute("RoomLight") or "", d.Color, d:IsA("Light") and d.Brightness }
			end
		end
		return list
	end
	local plain = lamps()
	local red, blue = t.Fx.Colors.lit[1], t.Fx.Colors.lit[2]
	local function check(home, other)
		t.state:SetAttribute("RedHome", home)
		t.h.step(1 / 30, 60)
		local seen = 0
		for i, now in lamps() do
			local c = now[2]
			assert(now[3] == plain[i][3], "brightness changed")
			if now[1] == home then
				assert(c.R > c.B, "red home")
				seen += 1
			elseif now[1] == other then
				assert(c.B > c.R, "blue home")
				seen += 1
			else
				assert(c == plain[i][2], "a lamp that belongs to nobody was painted")
			end
		end
		assert(seen > 10, "no lamps found")
	end
	assert(red.R > red.B and blue.B > blue.R)
	check("Kitchen", "Living")
	check("Living", "Kitchen")
	-- the kettle and the fan go on by themselves, and the lid gets back on its pot
	local lid, fan = house:FindFirstChild("KettleLid", true), house:FindFirstChild("FanBlades", true)
	if lid and fan then
		local part = if lid:IsA("BasePart") then lid else lid:FindFirstChildWhichIsA("BasePart")
		local blade = fan:FindFirstChildWhichIsA("BasePart")
		local rest, angle, moved = part.CFrame, blade.CFrame, false
		t.h.camera.CFrame = t.CF.new(-200, 60, 0)
		for _ = 1, 30 * 26 do
			t.h.step(1 / 30)
			moved = moved or (part.CFrame.Position - rest.Position).Magnitude > 0.2
		end
		assert(moved, "the kettle never boils")
		t.h.step(1 / 30, 30 * 6)
		assert((part.CFrame.Position - rest.Position).Magnitude < 1e-3, "lid left askew")
		t.h.camera.CFrame = t.CF.new(0, 60, 0)
		t.h.step(1 / 30, 10)
		assert(
			(blade.CFrame.YVector - angle.YVector).Magnitude + (blade.CFrame.ZVector - angle.ZVector).Magnitude > 0.01,
			"fan stands still"
		)
	end
	noErrors(t, "homes")
end

-- 7. Every joke, alone, at every level: it starts at once, moves, stays in sight, ends, and puts everything back
do
	for _, level in { "Low", "Medium", "High" } do
		local t = boot({ house = level == "Medium" })
		local E, V, CF = t.ctx.Effects, t.V, t.CF
		t.settings.Quality = level
		for i = 1, 12 do
			t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
		end
		t.state:SetAttribute("RedHome", "Kitchen")
		t.h.step(1 / 30, 60)
		local ToyModel = t.h.require("Shared/ToyModel")
		local done = {}
		for _, target in t.list do
			if target.group ~= "base" and not done[target.kind] then
				done[target.kind] = true
				t.h.camera.CFrame = CF.new(target.position + V.new(0, 20, 60), target.position)
				t.h.step(1 / 30, 5)
				t.poses[1] = CF.new(target.position + V.new(0, 5, 40), target.position)
				local kicks = t.kicks
				E.thingDown(target.n, target, CF.new(target.position), 1, "shot")
				local s = E.stats()
				assert(s.pops > 0, target.kind .. ": no answer in the first frame")
				local known = ToyModel.Kinds[target.kind] ~= nil
				assert(s.shows == (known and 1 or 0), target.kind .. ": shows " .. s.shows)
				local most, frames, high, from = 0, 0, 0, {}
				repeat
					t.h.step(1 / 30)
					frames += 1
					most = math.max(most, E.stats().chips)
					for _, m in t.effects:GetChildren() do
						if m.ClassName == "Model" and m:GetAttribute("Piece") and not m:GetAttribute("Slot") then
							local p = m.PrimaryPart.CFrame.Position
							assert(p == p and p.Magnitude < 3000, target.kind .. ": a piece got lost")
							local id = m:GetDebugId()
							from[id] = from[id] or p
							high = math.max(high, (p - from[id]).Magnitude)
						end
					end
				until E.stats().shows == 0 or frames > 200
				assert(frames <= (if target.kind == "blimp" then 185 else 130), `{target.kind}: goes on for {frames / 30} s`)
				assert(not known or frames >= 40, `{target.kind}: over too soon`)
				assert(not known or high > 3, target.kind .. ": nothing flew")
				assert(most >= 2, `{level} {target.kind}: no bits, {most}`)
				assert(t.kicks == kicks, target.kind .. " shakes the camera")
				t.h.step(1 / 30, 150)
				assert(E.stats().chips == 0 and E.stats().pops == 0, target.kind .. " never ends")
				noErrors(t, target.kind)
			end
		end
	end
end

-- 8. Forts: stages, pillows and the knock-out
do
	local t = boot({ house = true })
	local E, V, CF = t.ctx.Effects, t.V, t.CF
	t.settings.Quality = "Medium"
	for i = 1, 12 do
		t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
	end
	t.state:SetAttribute("RedHome", "Kitchen")
	t.h.camera.CFrame = CF.new(V.new(-205, 70, 110), V.new(-205, 40, 14))
	t.h.step(1 / 30, 60)
	local function feathers()
		local n = 0
		for _, d in t.effects:GetChildren() do
			if d.Name == "Chip" and d.CFrame.Position.Y < 1000 and d.Size.Z > d.Size.X * 2 and d.Color.R > 0.9 and d.Color.B > 0.9 then
				n += 1
			end
		end
		return n
	end
	for stage = 1, 3 do
		t.kicks = 0
		E.baseStage(1, stage)
		assert(E.stats().chips > 8 and t.kicks == 1, "stage " .. stage)
		t.h.step(1 / 30, 120)
	end
	-- hits: a stream is thinned out, a missile shows more; feathers only with pillows
	E.thingHit(101, V.new(-205, 45, 26), 7)
	t.h.step(1 / 30)
	assert(E.stats().chips > 0 and feathers() == 0, "hit")
	t.h.step(1 / 30, 120)
	t.state:SetAttribute("Pillows", 1)
	t.h.step(1 / 30, 6)
	assert(feathers() >= 10, "pillows up")
	t.h.step(1 / 30, 180)
	E.thingHit(101, V.new(-205, 45, 26), 45)
	t.h.step(1 / 30)
	assert(feathers() >= 3, `pillows take a missile: {feathers()} of {E.stats().chips}`)
	t.h.step(1 / 30, 180)
	E.thingHit(102, V.new(-205, 45, 26), 45)
	t.h.step(1 / 30)
	assert(feathers() == 0, "the other fort has none")
	t.state:SetAttribute("Pillows", 0)
	t.h.step(1 / 30, 180)

	-- five seconds; told twice, shown once; the sky is full, the caps hold, and then it is all gone
	for round, team in { 1, 2 } do
		if team == 2 then
			t.h.camera.CFrame = CF.new(V.new(224, 70, -60), V.new(224, 40, 27))
			t.h.step(1 / 30, 300)
		end
		t.kicks, t.punches = 0, 0
		t.state:SetAttribute("Phase", "Results")
		game(t, "BaseDown", { team = team, by = 1, how = "shot" })
		E.thingDown(100 + team, t.by[100 + team], CF.new(t.by[100 + team].position), 1, "shot")
		game(t, "Results", { winner = 3 - team, ko = true })
		assert(E.stats().shows == 1, "knock-out shown " .. E.stats().shows .. " times")
		local most, snow, last, shows = 0, 0, 0, 0
		for frame = 1, 30 * 12 do
			t.h.step(1 / 30)
			local s = E.stats()
			most, snow, shows = math.max(most, s.chips), math.max(snow, feathers()), math.max(shows, s.shows)
			assert(s.chips <= t.Fx.Caps.chips.Medium, "caps")
			if s.shows > 0 then
				last = frame / 30
			end
			if frame == 27 then
				assert(s.chips == 0, "nothing flies before the bang")
			end
		end
		assert(most > 90 and last > 4.6 and last < 5.8, `knock-out: {most} chips, {last} s`)
		assert(shows >= 3, "nobody came out of the tin")
		assert((team == 2) == (snow > 40), `feathers belong in the living room: {snow}`)
		assert(t.kicks >= 1 and t.kicks <= 4 and t.punches == 1, `camera: {t.kicks} kicks, {t.punches} punches`)
		assert(E.stats().chips == 0 and E.stats().later == 0, "the mess stays")
		t.state:SetAttribute("Phase", "Playing")
		noErrors(t, "knock-out " .. round)
	end
	-- reduced shake: the same mess, no camera
	t.settings.ReduceShake = true
	t.h.step(1 / 30, 60)
	t.kicks = 0
	game(t, "BaseDown", { team = 2, by = 1 })
	t.h.step(1 / 30, 60)
	assert(t.kicks == 0 and E.stats().chips > 30, "reduced shake")
	noErrors(t, "calm knock-out")
end

-- 9. POWER UP: once for two messages, bigger at 5; corks: stars on a plane, dust on a wall, no paint
do
	local t = boot({})
	t.settings.Quality = "High" -- the test steps at 30 fps: left alone it would go down
	local E, V = t.ctx.Effects, t.V
	for i = 1, 12 do
		t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
	end
	t.h.step(1 / 30, 60)
	local function peak(power, both)
		local most = 0
		t.kicks = 0
		game(t, "PowerUp", { slot = 1, power = power })
		if both then
			E.powerUp(1, power)
		end
		for _ = 1, 40 do
			t.h.step(1 / 30)
			most = math.max(most, E.stats().chips)
		end
		assert(t.kicks == 1, "power up kicks " .. t.kicks)
		t.h.step(1 / 30, 120)
		assert(E.stats().chips == 0, "power up never ends")
		return most
	end
	local two = peak(2, true)
	assert(two >= 8 and peak(5) > two * 1.5, "POWER 5 must be the big one")
	E.muzzle(0, "cork", V.new(-150, 40, 0), V.new(0, 1, 0))
	E.impact("cork", V.new(-150, 40, 0), nil, 1, 1)
	assert(E.stats().chips >= 3 and E.stats().splats == 0, "cork on a plane")
	E.impact("cork", V.new(-150, 40, 0), V.yAxis, 1)
	assert(E.stats().splats == 0, "a cork leaves no paint")
	noErrors(t, "power")
end

-- 10. Team jobs: every ending on a real fort, which is put back exactly; toast by the clock; the glow; a knock-out in the middle of it
do
	for _, level in { "Low", "Medium", "High" } do
		local t = boot({})
		local h, E, V, CF = t.h, t.ctx.Effects, t.V, t.CF
		t.settings.Quality = level
		for i = 1, 12 do
			t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
			t.poses[i] = CF.new(20 + i * 3, 60, 20)
		end
		t.state:SetAttribute("RedHome", "Kitchen")
		local Rules, ToyModel = h.require("Shared/TargetRules"), h.require("Shared/ToyModel")
		local scale = h.require("Shared/Config/Missions").Base.scale
		local job = h.env.Instance.new("Folder")
		job.Name = "Job"
		job.Parent = t.state
		local function set(values)
			for k, v in values do
				job:SetAttribute(k, v)
			end
		end
		set({ Kind = "", State = "", Owner = 0, StartsAt = 0, EndsAt = 0, Carrier1 = 0, Carrier2 = 0 })
		h.step(1 / 30, 60)
		local rest = {}
		local function snapshot(team)
			local list, root = {}, t.things[100 + team].PrimaryPart
			for _, j in root:GetChildren() do
				if j:IsA("JointInstance") then
					table.insert(list, { j, j.C0 })
				end
			end
			return { root = root, cf = root.CFrame, list = list }
		end
		local function moved(team)
			local n = 0
			for _, x in rest[team].list do
				n += if (x[1].C0.Position - x[2].Position).Magnitude > 1e-3 then 1 else 0
			end
			return n + if (rest[team].root.CFrame.Position - rest[team].cf.Position).Magnitude > 1e-3 then 1 else 0
		end
		for team = 1, 2 do
			local spot = Rules.spot(team)
			local fort = ToyModel.build("base", { team = team, scale = scale, detail = level ~= "Low" })
			fort.Parent = t.world
			ToyModel.stage(fort, team)
			ToyModel.place(fort, spot.cf * CF.new(0, -spot.half.Y, 0))
			t.things[100 + team] = fort
			rest[team] = snapshot(team)
		end
		local function quiet(where)
			h.step(1 / 30, 200)
			local s = E.stats()
			assert(s.shows == 0 and s.chips == 0 and s.later == 0 and s.glows == 0 and s.gives == 0, `{level} {where}: something stays`)
			assert(moved(1) == 0 and moved(2) == 0, `{level} {where}: the fort is not put back`)
			noErrors(t, where)
		end
		for i, kind in { "bomber", "plan", "jar", "boats", "toaster", "train" } do
			for winner = 1, 2 do
				local hurt = if kind == "jar" then winner else 3 - winner
				local base = Rules.spot(hurt).cf.Position
				h.camera.CFrame = CF.new(base + V.new(20, 40, if base.Z > 20 then -70 else 80), base)
				h.step(1 / 30, 3)
				t.kicks = 0
				game(t, "Job", { kind = kind, state = "end", owner = winner, winner = winner })
				if winner == 2 then
					E.jobEnd(kind, winner, V.new(0, 60, 0), base) -- somebody else says so too
				end
				local most, gave, wrong, last = 0, 0, 0, 0
				for frame = 1, 200 do
					h.step(1 / 30)
					local s = E.stats()
					assert(s.chips <= t.Fx.Caps.chips[level], "caps")
					most, gave, wrong = math.max(most, s.chips), math.max(gave, moved(hurt)), math.max(wrong, moved(3 - hurt))
					if s.shows > 0 or s.gives > 0 then
						last = frame / 30
					end
				end
				assert(gave > (if level == "Low" then 0 else 20) and wrong == 0, `{level} {kind}: fort moves {gave}, the other {wrong}`)
				assert(most > (if level == "Low" then 6 else 12) and last > 1 and last < 5.5, `{level} {kind}: {most} chips, {last} s`)
				assert(t.kicks <= 1, kind .. " shakes too much")
				quiet(kind .. i)
			end
		end
		-- stopped, or nobody: no blow for any fort
		for _, winner in { 0, 1 } do
			game(t, "Job", { kind = "bomber", state = "end", owner = 2, winner = winner, pos = V.new(0, 60, 0) })
			for _ = 1, 60 do
				h.step(1 / 30)
				assert(moved(1) == 0 and moved(2) == 0, "nothing hit this fort")
			end
			quiet("no blow")
		end

		h.camera.CFrame = CF.new(V.new(200, 70, -50), Rules.spot(2).cf.Position)
		-- toast: one in the air every five seconds, seen by late joiners, none that never jumped out; gone with the job
		local now = h.workspace:GetServerTimeNow()
		set({ Kind = "toaster", State = "on", Owner = 1, StartsAt = now - 8, EndsAt = now + 34 })
		h.step(1 / 30, 6)
		assert(E.stats().shows == 1, "late to the first slice")
		h.step(1 / 30, 75)
		assert(E.stats().shows == 0, "a slice past its landing")
		game(t, "Job", { kind = "toaster", state = "slice", owner = 1, pos = Rules.spot(2).cf.Position })
		h.step(1 / 30, 2)
		assert(moved(2) > 0 and moved(1) == 0 and E.stats().chips > 0, "splat")
		h.step(1 / 30, 55) -- 12.6 s: the second one has just left
		assert(E.stats().shows >= 1, "second slice")
		set({ Kind = "", State = "" }) -- knocked out: no "end"
		h.step(1 / 30, 20)
		assert(E.stats().shows == 0, "toast from no toaster")
		now = h.workspace:GetServerTimeNow()
		set({ Kind = "toaster", State = "on", StartsAt = now - 10.5, EndsAt = now + 0.5 }) -- stopped: only the first will land
		h.step(1 / 30, 75)
		assert(E.stats().shows == 0, "a stopped toaster throws")
		set({ Kind = "", State = "" })
		quiet("toast")

		-- the glow: from state alone, on the carrier, on what hangs there, and off without a word
		h.camera.CFrame = CF.new(V.new(20, 60, 90), V.new(20, 60, 20))
		local function glowAt(p)
			for _, d in t.effects:GetChildren() do
				if d.Name == "JobGlow" and (d.CFrame.Position - p).Magnitude < 0.5 then
					return d
				end
			end
			return nil
		end
		set({ Kind = "plan", State = "on", Owner = 0, Carrier1 = 1, Carrier2 = 4 })
		h.step(1 / 30, 15)
		local own, other = glowAt(t.poses[1].Position), glowAt(t.poses[4].Position)
		assert(own and other and own.Transparency > other.Transparency, "both carriers glow, your own softly")
		assert(E.stats().chips > 0, "a carrier leaves stars")
		game(t, "Job", { kind = "plan", state = "dropped", slot = 1, pos = V.new(10, 50, 10) })
		set({ Carrier1 = 0, At1 = V.new(10, 50, 10) })
		h.step(1 / 30, 6)
		assert(glowAt(V.new(10, 50, 10)) and not glowAt(t.poses[1].Position), "it hangs there")
		set({ Kind = "", State = "" })
		h.step(1 / 30, 6)
		assert(E.stats().glows == 0, "glows for nothing")
		quiet("glow")

		-- the fort falls while the marble is on it
		game(t, "Job", { kind = "bomber", state = "end", owner = 2, winner = 2, pos = V.new(-205, 90, 14) })
		h.step(1 / 30, 38)
		assert(moved(1) > 0, "squashed")
		game(t, "BaseDown", { team = 1, by = 2 })
		assert(moved(1) == 0, "a fallen fort is handed back at once")
		h.step(1 / 30, 200)
		quiet("knock-out")

		-- the server's own things: they know their colour, and the seventh boat is a duck
		for _, n in { 201, 202, 203, 211, 217 } do
			local kind = if n == 217 then "duck" else t.by[n].kind
			local body = ToyModel.build(kind, { team = 2 })
			ToyModel.place(body, CF.new(0, 30, 0))
			body.Parent = t.world
			t.things[n] = body
			E.thingDown(n, t.by[n], CF.new(0, 30, 0), 1, "shot")
			assert(E.stats().shows == 1, kind)
			local found = false
			for _, m in t.effects:GetChildren() do
				if m.ClassName == "Model" and m:GetAttribute("Kind") == (if kind == "jar" then "jamjar" else kind) then
					found = true
				end
			end
			assert(found, kind .. ": wrong pieces")
			t.things[n] = nil
			body:Destroy()
			quiet(kind)
		end
	end
end
-- 11. FIGHT.md: a hit that counts is one flash and one chip on whatever it struck; being hit, smoke, the air brake, getting away
do
	for _, level in { "Low", "Medium", "High" } do
		local t = boot({})
		local h, E, V, CF = t.h, t.ctx.Effects, t.V, t.CF
		t.settings.Quality = level
		calm(t, 6)
		t.state:SetAttribute("Phase", "Warmup")
		for i = 1, 12 do
			t.slots:FindFirstChild(tostring(i)):SetAttribute("Trail", "t_air")
		end
		h.step(1 / 30, 150)
		local ToyModel = h.require("Shared/ToyModel")
		for _, n in { 102, 117 } do
			local target = t.by[n]
			t.things[n] = ToyModel.build(target.kind, { team = 2 })
			t.things[n].Parent = t.world
		end
		local function marks()
			local n, on = 0, nil
			for _, d in t.effects:GetChildren() do
				if d.Name == "Mark" and d.Enabled and d.FillTransparency < 0.5 then
					n += 1
					on = d.Adornee
				end
			end
			return n, on
		end
		local function flashes(run)
			h.step(1 / 60, 150)
			local before = E.stats().flashes
			assert(E.stats().chips == 0 and marks() == 0, "not quiet")
			run()
			return E.stats().flashes - before, E.stats().chips
		end
		local spot = t.poses[2].Position
		h.camera.CFrame = CF.new(spot + V.new(0, 10, 45))
		-- plane, toy, fort
		local plane = function()
			E.hit({ slot = 2, pos = spot, weapon = "pellet" })
		end
		local n, chips = flashes(plane)
		assert(n == 1 and chips == 1, `{level}: a plane: {n} flashes, {chips} chips`)
		h.step(1 / 60)
		local on, who = marks()
		assert(on == 1 and who == t.models[2], "the plane is not white")
		h.step(1 / 60, 5)
		assert(marks() == 0, "white for more than 0.08 s")
		for _, k in { 117, 102 } do
			local target = t.by[k]
			h.camera.CFrame = CF.new(target.position + V.new(0, 10, 60))
			n, chips = flashes(function()
				E.thingHit(k, target.position, 10, true)
			end)
			on, who = marks()
			assert(
				n == 1 and chips == 1 and on == 1 and who == t.things[k],
				`{level}: {target.kind}: {n} flashes, {chips} chips, {on} white`
			)
			h.step(1 / 60, 7)
			assert(marks() == 0, "a thing stayed white")
			-- somebody else's: no flash
			n = flashes(function()
				E.thingHit(k, target.position, 10)
			end)
			assert(n == 0 and marks() == 0, "another's hit flashed")
		end
		-- nothing flashes that the server has not counted
		h.camera.CFrame = CF.new(spot + V.new(0, 10, 45))
		n = flashes(function()
			E.muzzle(1, "pellet", spot, V.zAxis)
			E.impact("pellet", spot, nil, 1, 2)
			game(t, "Hit", { slot = 2, by = 1, damage = 10, pos = spot, weapon = "pellet" })
			game(t, "Hit", { slot = 2, by = 3, damage = 10, pos = spot, weapon = "pellet" })
			h.step(1 / 60)
			assert(marks() == 0, "flashed without a hit of yours")
		end)
		assert(n == 0)
		-- eight pellets a second on a small target: each one shows
		n = flashes(function()
			for _ = 1, 8 do
				plane()
				h.step(1 / 60, 8)
				assert(marks() == 0, "flashes run together")
			end
		end)
		assert(n == 8, `{level}: {n} of 8`)
		-- a fort is large: three a second
		h.camera.CFrame = CF.new(t.by[102].position + V.new(0, 10, 60))
		n = flashes(function()
			for _ = 1, 60 do
				E.thingHit(102, t.by[102].position, 10, true)
				h.step(1 / 60)
			end
		end)
		assert(n >= 3 and n <= 4, `{level}: a fort flashed {n} times in a second`)
		-- less flashing: a pop and the chip, no white
		t.settings.ReduceShake = true
		h.step(1 / 60, 40)
		h.camera.CFrame = CF.new(spot + V.new(0, 10, 45))
		n, chips = flashes(plane)
		assert(n == 0 and chips == 1 and E.stats().pops == 1, "less flashing")
		n = flashes(function()
			E.thingHit(117, t.by[117].position, 10, true)
		end)
		assert(n == 0 and marks() == 0, "a toy flashed")
		t.settings.ReduceShake = false
		h.step(1 / 60, 40)

		-- you are hit: white, a kick, a puff and bits of your own plane; also by a cork
		local at = t.poses[1].Position
		h.camera.CFrame = CF.new(at + V.new(0, 5, 18))
		for _, by in { 2, 0 } do
			h.step(1 / 60, 150)
			t.kicks = 0
			game(t, "Hit", { slot = 1, by = by, damage = 10, pos = at, weapon = "pellet" })
			local s = E.stats()
			assert(s.chips >= 1 and s.pops == 1 and t.kicks == 1, "being hit is not obvious")
			h.step(1 / 60)
			on, who = marks()
			assert(on == 1 and who == t.models[1], "you do not flash")
		end

		-- smoke from half, thicker near the end, gone when repaired
		local slot = t.slots:FindFirstChild("1")
		local function smoke(health)
			slot:SetAttribute("Health", health)
			h.step(1 / 30, 8)
			local best = 0
			for _, d in t.models[1]:GetDescendants() do
				if d.ClassName == "ParticleEmitter" and d.Texture == t.Fx.Textures.puff and d.Enabled then
					best = math.max(best, d.Rate)
				end
			end
			return best
		end
		local none, half, bad = smoke(55), smoke(45), smoke(15)
		assert(none == 0 and half > 0 and bad > half * 1.8 and smoke(100) == 0, `{level}: smoke {none} {half} {bad}`)

		-- the air brake: flaps up, never more than the pool, and away again
		local function flaps()
			local count_ = 0
			for _, d in t.effects:GetChildren() do
				count_ += if d.Name == "Flap" and d.CFrame.Position.Y < 1000 then 1 else 0
			end
			return count_
		end
		local size = count(t.effects)
		t.brakes[1] = true
		h.step(1 / 60, 20)
		assert(flaps() == 2, `{level}: {flaps()} flaps`)
		for i = 1, 12 do
			t.brakes[i] = true
		end
		h.step(1 / 60, 20)
		assert(flaps() == 2 * t.Fx.Brake.pairs, "the pool of flaps")
		t.brakes = {}
		h.step(1 / 60, 30)
		assert(flaps() == 0, "flaps stayed out")
		t.brakes[1] = true
		h.step(1 / 60, 5)
		slot:SetAttribute("Alive", false)
		h.step(1 / 30, 6)
		assert(flaps() == 0, "flaps of a plane that is down")
		slot:SetAttribute("Alive", true)
		t.brakes = {}
		h.step(1 / 60, 150)
		assert(count(t.effects) == size, "the brake made something")

		-- you got away: stars run into your own plane
		for _, tell in
			{
				function()
					game(t, "Moment", { slot = 1, kind = "slipped" })
				end,
				function()
					t.threat.overshot(2)
				end,
			}
		do
			tell()
			h.step(1 / 60, 15)
			assert(E.stats().chips >= 6, "no stars")
			h.step(1 / 60, 150)
			assert(E.stats().chips == 0, "stars stayed")
		end
		noErrors(t, "fight")
	end
end

-- 12. A plane going down (docs/LOOK.md 4): flash and light, a ring, cotton, pieces with a wake; pooled; less flash
do
	for _, level in { "Low", "Medium", "High" } do
		local t = boot({})
		local h, E, V, CF, B = t.h, t.ctx.Effects, t.V, t.CF, t.Fx.Burst
		t.settings.Quality = level
		calm(t, 6)
		t.state:SetAttribute("Phase", "Warmup")
		h.step(1 / 60, 240)
		local size, at = count(t.effects), V.new(-150, 60, 0)
		h.camera.CFrame = CF.new(at + V.new(0, 5, 40), at)
		local function down(by)
			t.slots:FindFirstChild("2"):SetAttribute("Alive", true)
			h.step(1 / 60, 40)
			t.poses[2] = CF.new(at)
			game(t, "Down", { slot = 2, by = by, pos = at, vel = V.new(40, 0, 0) })
			t.slots:FindFirstChild("2"):SetAttribute("Alive", false)
			return E.stats()
		end
		local function ringNow()
			local wide, n, color = 0, 0, nil
			for _, d in t.effects:GetDescendants() do
				if d.Name == "Ring" and d.Enabled then
					n += 1
					color = d.Color.Keypoints[1].Value
					wide = math.max(wide, (d.Attachment0.CFrame.Position - d.Attachment1.CFrame.Position).Magnitude)
				end
			end
			return n / 2, wide, color
		end
		local lamps = t.Fx.Caps.lights[level]
		local s = down(4)
		noErrors(t, "down")
		assert(
			s.pops == 1 and s.rings == 1 and s.bursts == 1 and s.lights == math.min(1, lamps),
			`{level}: {s.pops} pops {s.rings} rings {s.lights} lights`
		)
		assert(s.wakes == (if level == "Low" then 0 else 8), `{level}: {s.wakes} wakes`)
		h.step(1 / 60, 1)
		local n, first = ringNow()
		assert(n == 1 and first >= 3.9 and first < 10, `ring starts {first} wide`)
		-- the cotton comes 0.05 s later
		local cloud, from = 0, emitted
		h.step(1 / 60, 1)
		local early = emitted - from
		h.step(1 / 60, 4)
		cloud = emitted - from
		assert(early == 0 and cloud == (if level == "Low" then 6 else 14), `{level}: {early}, then {cloud} puffs`)
		h.step(1 / 60, 10)
		local _, last, color = ringNow()
		assert(last > 18 and last <= 26 and math.abs(color.R - t.Fx.Colors.cream.R) < 0.01, `ring ends {last} wide`)
		h.step(1 / 60, 42)
		s = E.stats()
		assert(ringNow() == 0 and s.rings == 0 and s.pops == 0, "the ring stayed")
		h.step(1 / 60, 15)
		assert(E.stats().wakes == 0, "wakes stayed")
		h.step(1 / 60, 150)
		assert(E.stats().bursts == 0, "pieces stayed")
		-- yours: two rings, gold
		s = down(1)
		assert(s.rings == 2, "your own has a second ring")
		h.step(1 / 60, 9)
		n, _, color = ringNow()
		assert(n == 2 and math.abs(color.B - t.Fx.Colors.gold.B) < 0.01, `{n} gold rings`)
		h.step(1 / 60, 180)
		-- from across the room it covers as much of the screen: 12% of its width, a fifth of a second after the hit
		h.camera.CFrame = CF.new(at + V.new(0, 5, 90), at)
		h.camera.ViewportSize, h.camera.FieldOfView = h.env.Vector2.new(844, 390), 72
		h.step(1 / 60, 3)
		down(4)
		h.step(1 / 60, 12)
		local wide = 0
		for _, d in t.effects:GetChildren() do
			if d.Name == "Pop" and d.CFrame.Position.Y < 1000 then
				wide = math.max(wide, d.Size.X)
				assert(d.Transparency < 0.6, "gone before it was seen")
			end
		end
		local screen = 2 * 90 * math.tan(math.rad(36)) * 844 / 390
		assert(wide / screen > 0.1 and wide / screen < 0.15, `{level}: the flash covers {wide / screen}`)
		local _, far = ringNow()
		assert(far > wide, `the ring ({far}) is hidden in the flash ({wide})`)
		h.step(1 / 60, 240)
		h.camera.CFrame = CF.new(at + V.new(0, 5, 40), at)
		-- a second time costs nothing, also many at once
		for i = 3, 12 do
			t.slots:FindFirstChild(tostring(i)):SetAttribute("Alive", true)
			game(t, "Down", { slot = i, by = 1, pos = at + V.new(i, 0, 0), vel = V.zero })
		end
		assert(E.stats().rings <= B.ring.pool, "more rings than the pool")
		h.step(1 / 60, 240)
		assert(E.stats().wakes == 0 and E.stats().rings == 0)
		assert(count(t.effects) <= size, `{level}: {count(t.effects) - size} instances more`)
		-- less flash: ring and cotton, no ball, no light
		t.settings.ReduceShake = true
		h.step(1 / 60, 40)
		s = down(1)
		assert(s.pops == 0 and s.lights == 0 and s.rings == 2 and s.bursts == 1, "less flash")
		from = emitted
		h.step(1 / 60, 6)
		assert(emitted > from, "no cotton with less flash")
		noErrors(t, "down")
	end
end

-- 13. LOOK.md 2 and 12: who wears a line, the lamp and lines on your own plane, dust off a table, cloth and flames as you pass
do
	for _, level in { "Low", "High" } do
		local t = boot({})
		local h, E, V, CF, I = t.h, t.ctx.Effects, t.V, t.CF, t.h.env.Instance
		t.settings.Quality = level
		calm(t, 6)
		t.state:SetAttribute("Phase", "Warmup")
		t.poses[1] = CF.new(0, 60, 0)
		for i = 2, 12 do
			t.poses[i] = CF.new(i * 20, 60, 0)
		end
		h.camera.CFrame = CF.new(0, 65, 24)
		h.step(1 / 30, 60)
		local function lines()
			local list = {}
			for _, d in t.effects:GetChildren() do
				if d.Name == "Mark" and d.Enabled and d.OutlineTransparency < 0.99 then
					assert(d.FillTransparency == 1, "a filled outline")
					for n, m in t.models do
						if d.Adornee == m then
							table.insert(list, n)
						end
					end
				end
			end
			table.sort(list)
			return table.concat(list, " ")
		end
		assert(lines() == (if level == "Low" then "" else "2 4 6 8"), `{level}: lines round {lines()}`)
		-- faint, whole from 60 to 140 studs, none on a plane close by
		if level == "High" then
			local function line(n)
				for _, d in t.effects:GetChildren() do
					if d.Name == "Mark" and d.Adornee == t.models[n] and d.Enabled then
						return d.OutlineTransparency
					end
				end
				return 1
			end
			local O = t.Fx.Outline
			assert(
				O.clear > 0.55 and math.abs(line(4) - O.clear) < 0.01 and line(2) > O.clear + 0.1 and line(8) > O.clear,
				`{line(2)} {line(4)} {line(8)}`
			)
			t.poses[2] = CF.new(15, 60, 0)
			h.step(1 / 30, 6)
			assert(line(2) == 1, "a line close up")
			t.poses[2] = CF.new(40, 60, 0)
			h.step(1 / 30, 6)
		end
		t.hidden[4] = true
		h.step(1 / 30, 6)
		assert(lines() == (if level == "Low" then "" else "2 6 8 10"), `{level}: behind a wall: {lines()}`)
		t.slots:FindFirstChild("1"):SetAttribute("Alive", false)
		h.step(1 / 30, 6)
		assert(lines() == "", "lines while you are down")
		t.slots:FindFirstChild("1"):SetAttribute("Alive", true)
		h.step(1 / 30, 6)

		local function own(name)
			local lamp, tips = 0, 0
			for _, d in t.models[name]:GetDescendants() do
				lamp += if d.Name == "OwnLamp" and not d.Shadows then 1 else 0
				tips += if d.Name == "Fxtips" and d.Enabled then 1 else 0
			end
			return lamp, tips
		end
		t.speeds[1] = 20
		h.step(1 / 30, 3)
		local lamp, tips = own(1)
		assert(lamp == 0 and tips == 0, `{level}: {lamp} lamps, {tips} tip lines`)
		t.speeds[1] = 54
		h.step(1 / 30, 3)
		lamp, tips = own(1)
		assert(tips == 2, "no lines off the tips")
		assert(own(2) == 0, "a lamp on somebody else")

		-- braking is felt once, not all the time
		t.kicks = 0
		t.brakes[1] = true
		h.step(1 / 30, 20)
		assert(t.kicks == 1, `{t.kicks} kicks for one brake`)
		t.brakes[1] = nil

		-- dust: only low over something
		t.speeds[1] = 40
		h.step(1 / 30, 60)
		emitted = 0
		h.step(1 / 30, 30)
		assert(emitted == 0, "dust in the air")
		t.poses[1] = CF.new(-150, 3.5, 0)
		h.camera.CFrame = CF.new(-150, 10, 24)
		h.step(1 / 30, 30)
		assert(emitted > 5 and emitted < 60, `{emitted} dust`)

		-- a curtain, a flame, a plant; and a solid thing that must not move
		local house = h.workspace:FindFirstChild("House")
		local function thing(parent, name, class, at, size)
			local p = I.new("Part")
			p.Name, p.Size, p.CFrame, p.CanQuery = name, size, CF.new(at), class == "solid"
			p.Parent = parent
			return p
		end
		local ledge, plant = I.new("Model"), I.new("Model")
		ledge.Name, plant.Name = "WindowLedge", "Plant"
		local fold = thing(ledge, "Drape", "", V.new(50, 60, 100), V.new(3, 60, 3))
		local solid = thing(ledge, "Part", "solid", V.new(50, 20, 100), V.new(10, 10, 10))
		local flame = thing(house, "Flame", "", V.new(60, 60, 100), V.new(2, 5, 2))
		local leaf = thing(plant, "Part", "", V.new(45, 60, 104), V.new(4, 6, 4))
		ledge.Parent, plant.Parent = house, house
		local Shiver = h.require("Client/Shiver")
		for _, d in { ledge, fold, solid, flame, plant, leaf } do
			Shiver.add(d)
		end
		assert(Shiver.stats().items >= 3)
		local rest = { [fold] = fold.CFrame, [flame] = flame.CFrame, [leaf] = leaf.CFrame, [solid] = solid.CFrame }
		h.camera.CFrame = CF.new(50, 60, 60)
		t.poses[1] = CF.new(200, 60, 100)
		h.step(1 / 30, 10)
		for p, cf in rest do
			assert(p.CFrame == cf, "it trembles before you are there")
		end
		t.poses[1] = CF.new(52, 60, 95)
		h.step(1 / 60, 9)
		for p, cf in rest do
			assert((p.CFrame ~= cf) == (level ~= "Low" and p ~= solid), `{level}: {p.Name}`)
		end
		t.poses[1] = CF.new(200, 60, 100)
		h.step(1 / 60, 120)
		for p, cf in rest do
			assert(p.CFrame == cf, "it did not come back to its place")
		end
		assert(Shiver.stats().moving == 0)
		noErrors(t, "speed")
	end
end

-- 14. Light (LOOK.md 1): Low looks as it always did, the others as the place file says, and changing back and forth leaves nothing behind
do
	local t = boot({})
	local Lighting = t.h.game:GetService("Lighting")
	local C = t.h.env.Color3.new
	-- the light of the real place file; Quality has read another one, so start it again
	local place = require("@lune/serde").decode("json", require("@lune/fs").readFile("default.project.json")).tree.Lighting
	local sun = place["$properties"]
	for _, key in { "Brightness", "ExposureCompensation", "EnvironmentDiffuseScale" } do
		Lighting[key] = sun[key]
	end
	local rays = t.h.env.Instance.new("SunRaysEffect")
	rays.Name = "HouseRays"
	rays.Enabled = false
	rays.Parent = Lighting
	local function thing(class, name, keys)
		local d = Lighting:FindFirstChild(name) or t.h.env.Instance.new(class)
		d.Name = name
		for _, key in keys do
			d[key] = place[name]["$properties"][key]
		end
		d.Parent = Lighting
		return d
	end
	local air = thing("Atmosphere", "Atmosphere", { "Density", "Haze" })
	local grade = thing("ColorCorrectionEffect", "HouseGrade", { "Contrast", "Saturation" })
	local bloom = thing("BloomEffect", "HouseBloom", { "Intensity", "Threshold" })
	t.ctx.Quality.init(t.ctx)
	for _, level in { "Low", "High", "Medium", "Low", "High" } do
		t.settings.Quality = level
		t.h.step(1 / 30, 200)
		local low = level == "Low"
		local ambient, outdoor =
			if low then C(0.8, 0.77, 0.73) else C(table.unpack(sun.Ambient)),
			if low then C(0.5, 0.52, 0.56) else C(table.unpack(sun.OutdoorAmbient))
		local function same(a, b)
			return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.02
		end
		assert(math.abs(Lighting.Brightness - (if low then 1.8 else sun.Brightness)) < 1e-3, `{level}: brightness {Lighting.Brightness}`)
		assert(
			math.abs(Lighting.ExposureCompensation - (if low then 0 else sun.ExposureCompensation)) < 1e-3,
			`{level}: exposure {Lighting.ExposureCompensation}`
		)
		assert(
			math.abs(Lighting.EnvironmentDiffuseScale - (if low then 0.35 else sun.EnvironmentDiffuseScale)) < 1e-3,
			`{level}: sky {Lighting.EnvironmentDiffuseScale}`
		)
		assert(
			same(Lighting.Ambient, ambient) and same(Lighting.OutdoorAmbient, outdoor),
			`{level}: ambient {Lighting.Ambient}, {Lighting.OutdoorAmbient}`
		)
		assert(rays.Enabled == (level == "High"), level .. ": sun rays")
		-- Low keeps the old fog, grade and glow
		for i, pair in
			{
				{ air.Density, 0.28, place.Atmosphere["$properties"].Density },
				{ air.Haze, 1.4, place.Atmosphere["$properties"].Haze },
				{ grade.Contrast, 0.08, place.HouseGrade["$properties"].Contrast },
				{ grade.Saturation, 0.08, place.HouseGrade["$properties"].Saturation },
				{ bloom.Intensity, 0.35, place.HouseBloom["$properties"].Intensity },
				{ bloom.Threshold, 1.4, place.HouseBloom["$properties"].Threshold },
			}
		do
			assert(math.abs(pair[1] - (if low then pair[2] else pair[3])) < 1e-3, `{level}: air {i} is {pair[1]}`)
		end
	end
	noErrors(t, "light")
end
print("effects ok")
