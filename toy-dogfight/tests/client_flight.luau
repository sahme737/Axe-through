--!nocheck
-- Client flying: Haptics, Input, Pilot, CameraRig, RemotePlanes, Shots with stub siblings and a fake server.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")

roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	assert(#parts == #cfs, "bulk move sizes")
	for i, p in parts do
		assert(p.Anchored and not p.Parent:IsA("Model"), "only lone parts are moved in bulk")
		p.CFrame = cfs[i]
	end
end)

local ORDER = { "Haptics", "Input", "CameraRig", "Lock", "Pilot", "RemotePlanes", "Things", "Shots" }

local function boot(options)
	options = options or {}
	local h = H.new({ side = "server", quiet = true })
	h.require("Shared/Net")
	h.side = "client"
	h.localPlayer = h.addPlayer("Ann", 101)
	local I, V, CF = h.env.Instance, h.env.Vector3, h.env.CFrame
	local uis = h.services.UserInputService
	uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
	local mouse = { at = h.env.Vector2.new(640, 360) }
	uis.GetMouseLocation = function()
		return mouse.at
	end
	h.camera.ViewportSize = h.env.Vector2.new(1280, 720)
	h.services.GuiService.SelectedObject = false -- the stub would answer with a function
	h.services.TextChatService = h.services.TextChatService or {
		FindFirstChildOfClass = function() end,
	}

	local house = I.new("Folder")
	house.Name = "House"
	local function wall(size, at)
		local p = I.new("Part")
		p.Size, p.CFrame, p.CanQuery, p.Parent = size, CF.new(at), true, house
	end
	wall(V.new(800, 4, 320), V.new(20, -2, 0))
	wall(V.new(800, 4, 320), V.new(20, 122, 0))
	wall(V.new(4, 120, 320), V.new(-346, 60, 0))
	wall(V.new(4, 120, 320), V.new(386, 60, 0))
	wall(V.new(800, 120, 4), V.new(20, 60, -152))
	wall(V.new(800, 120, 4), V.new(20, 60, 152))
	house.Parent = h.workspace

	local state = I.new("Folder")
	state.Name = "MatchState"
	state:SetAttribute("Phase", "Playing")
	state:SetAttribute("EndsAt", h.epoch + 239)
	local function folder(name, parent, attrs)
		local f = I.new("Folder")
		f.Name = name
		for k, v in attrs or {} do
			f:SetAttribute(k, v)
		end
		f.Parent = parent
		return f
	end
	local slots, pickups = folder("Slots", state), folder("Pickups", state)
	local PLANES = { "sprout", "dart", "bumble", "loop", "comet", "mallard" }
	for i = 1, 12 do
		folder(tostring(i), slots, { UserId = 0, Team = 2 - i % 2, PlaneId = PLANES[(i - 1) % 6 + 1], Alive = false, Special = "", SpecialAmmo = 0, Protected = false,
			Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard" })
	end
	local Layout = h.require("Shared/Layout")
	for _, spot in Layout.Pickups do
		folder(spot.id, pickups, { Kind = spot.kinds[1], Available = true })
	end
	local broken = {} -- open air: nothing to shoot but planes. tests/things.luau is about the rest
	for _, target in h.require("Shared/TargetRules").list do
		broken[target.id] = 0
	end
	folder("Targets", state, broken)
	state:SetAttribute("RedBase", 0)
	state:SetAttribute("BlueBase", 0)
	local trainState = folder("Train", state, { Active = false, StartedAt = 0, HasPrize = false })
	state.Parent = h.game:GetService("ReplicatedStorage")

	local t = { h = h, V = V, CF = CF, state = state, slots = slots, pickups = pickups, train = trainState, mouse = mouse, uis = uis, Layout = Layout }
	t.settings = { WallHelp = true, InvertY = false, Sensitivity = 0.5 }
	t.level = options.level or "Medium"
	t.hits, t.effectHits = {}, 0
	t.impacts, t.muzzles, t.dressed, t.trainCalls, t.shake = {}, 0, 0, {}, 1
	local function stub(over)
		return setmetatable(over, { __index = function()
			return function() end
		end })
	end
	local ctx = {
		Quality = { level = function()
			return t.level
		end, shake = function()
			return t.shake
		end, onChange = function(fn)
			t.levelChanged = fn
		end },
		Settings = stub({ get = function(k)
			return t.settings[k]
		end, isOpen = function()
			return t.settingsOpen == true
		end, open = function()
			t.settingsOpen = true
		end }),
		Audio = stub({ shot = function()
			t.audioShots = (t.audioShots or 0) + 1
		end, hit = function(streak)
			t.pitch = streak
		end, threat = function(id)
			t.threat = id
		end }),
		Ambience = { train = function(engine)
			table.insert(t.trainCalls, engine or false)
		end },
		Hud = { lockTarget = function()
			return t.lock
		end, hit = function(slot, damage, total, streak)
			table.insert(t.hits, { slot = slot, damage = damage, total = total, streak = streak, at = h.now, live = t.ctx.Shots.stats().live })
		end },
		Effects = stub({ hit = function(data)
			t.effectHits += 1
			assert(data.slot and data.weapon)
		end, muzzle = function()
			t.muzzles += 1
		end, impact = function(weapon, pos, normal, team, hit)
			assert(pos.X == pos.X, "NaN impact")
			table.insert(t.impacts, { weapon = weapon, pos = pos, normal = normal, team = team, hit = hit })
		end, dress = function(_, _, _, on)
			t.dressed += if on then 1 else -1
		end }),
	}
	t.ctx = ctx
	for _, name in ORDER do
		ctx[name] = h.require("Client/Controllers/" .. name)
	end
	for _, name in ORDER do
		ctx[name].init(ctx)
	end
	for _, name in ORDER do
		ctx[name].start(ctx)
	end
	t.Snapshot = h.require("Shared/Snapshot")
	t.UiKit = h.require("Client/UiKit")
	function t.slot(n)
		return slots:FindFirstChild(tostring(n))
	end
	function t.spawn(n, cf, speed)
		t.slot(n):SetAttribute("Alive", true)
		if t.slot(n):GetAttribute("UserId") == 101 then
			h.receive("Correct", cf, speed or 77)
		end
		h.receive("Game", "Spawn", { slot = n, cf = cf })
	end
	function t.down(n, by)
		t.slot(n):SetAttribute("Alive", false)
		h.receive("Game", "Down", { slot = n, by = by, weapon = "pellet", pos = V.new(0, 50, 0), vel = V.zero })
	end
	function t.sent(name)
		local list = {}
		for _, m in h.sent do
			if m.name == name then
				table.insert(list, m)
			end
		end
		return list
	end
	function t.ok()
		assert(#h.errors == 0, h.errors[1])
	end
	return t
end

local function circle(t, n, time, r, speed)
	local a = time * speed / r + n
	return {
		slot = n,
		position = t.V.new(-200 + math.cos(a) * r, 60 + math.sin(time) * 6, math.sin(a) * r),
		yaw = -a - math.pi,
		pitch = 0,
		lean = 0.4,
		speed = speed,
		boosting = false,
		rolling = false,
		firing = false,
	}
end

-- 1. Others fly smoothly through delay, jitter, disorder and lost packets
do
	local t = boot()
	local h, R = t.h, t.ctx.RemotePlanes
	h.step(1 / 60, 40)
	assert(R.stats().planes == 12, "all planes built")
	for n = 1, 12 do
		assert(R.pose(n) == nil and R.model(n).PrimaryPart.CFrame.Position.Y > 1000, "a plane that is down shows")
	end
	for n = 2, 12 do
		t.spawn(n, t.CF.new(-200, 60, 0))
	end
	local rng = h.env.Random.new(5)
	local nextSend, seen, worst, slowest, fastest = 0, {}, 0, 1e9, 0
	local shadows = { near = 0, far = 0, most = 0 }
	for frame = 1, 60 * 12 do
		if h.now >= nextSend then
			nextSend += 0.05
			local poses, sentAt = {}, h.epoch + h.now
			for n = 2, 12 do
				table.insert(poses, circle(t, n, h.now, 45, 64))
			end
			if rng:NextNumber() > 0.06 then
				local b = t.Snapshot.packAll(sentAt, poses)
				h.env.task.delay(0.06 + rng:NextNumber() * 0.05, function()
					h.receive("Snapshot", b)
				end)
			end
		end
		h.step(1 / 60)
		if frame > 90 then
			for n = 2, 12 do
				local cf = R.pose(n)
				local moved = seen[n] and (cf.Position - seen[n]).Magnitude * 60
				if moved then
					slowest, fastest = math.min(slowest, moved), math.max(fastest, moved)
				end
				seen[n] = cf.Position
				local truth = circle(t, n, R.time() - h.epoch, 45, 64).position
				worst = math.max(worst, (truth - cf.Position).Magnitude)
				if frame == 91 then
					for _, d in R.model(n):GetDescendants() do
						assert(not d:IsA("BasePart") or d.Anchored == (d == R.model(n).PrimaryPart), "one anchored root, the rest welded")
					end
				end
				assert((R.model(n).PrimaryPart.CFrame.Position - cf.Position).Magnitude < 1e-3, "model is where pose says")
			end
			if frame % 30 == 0 then -- shadows: big parts only, near the camera or your own
				local reach = h.require("Shared/Config/Effects").Quality.planeShadow
				for n = 1, 12 do
					local cf, casting, all = R.pose(n), 0, 0
					for _, d in R.model(n):GetDescendants() do
						if d:IsA("BasePart") then
							all += 1
							casting += if d.CastShadow then 1 else 0
						end
					end
					local far = if cf then (cf.Position - h.camera.CFrame.Position).Magnitude else 1e9
					shadows.most = math.max(shadows.most, casting / all)
					if n == t.ctx.Pilot.slot and cf or far < reach - 5 then
						assert(casting >= 3, `plane {n} throws no shadow at {far}`)
						shadows.near += 1
					elseif cf and far > reach * 1.1 + 5 then
						assert(casting == 0, `plane {n} throws a shadow at {far}`)
						shadows.far += 1
					end
				end
			end
		end
	end
	t.ok()
	assert(shadows.near > 0 and shadows.far > 0 and shadows.most < 0.5, `shadows: {shadows.near} near, {shadows.far} far, {shadows.most} of the parts`)
	assert(slowest > 64 * 0.6 and fastest < 64 * 1.45, `jerky: {slowest} .. {fastest} studs/s`)
	assert(worst < 3, `off by {worst}`)
	print(`others: {slowest} .. {fastest} studs/s drawn for 64 flown, at most {worst} studs off`)
	local behind = h.epoch + h.now - R.time()
	assert(behind > 0.15 and behind < 0.3, `drawn {behind} s behind`)
	-- the stream stops: a little further, then still
	h.step(1 / 60, 60)
	local a = R.pose(3).Position
	h.step(1 / 60, 30)
	assert((R.pose(3).Position - a).Magnitude < 0.05, "should hold still")
	-- down: gone the next frame, and a late snapshot does not bring it back
	t.down(3, 2)
	assert(R.pose(3), "pose is needed by the burst")
	h.step(1 / 60)
	h.receive("Snapshot", t.Snapshot.packAll(h.epoch + h.now, { circle(t, 3, h.now, 45, 64) }))
	h.step(1 / 60, 60)
	assert(R.pose(3) == nil and R.model(3).PrimaryPart.CFrame.Position.Y > 1000, "still there")
	h.receive("Snapshot", "junk")
	h.receive("Snapshot", h.env.buffer.create(3))
	h.step(1 / 60)
	t.ok()
end

-- 2. Your own plane: launch, steer, send, correct, down, back, leave
local function pilot(fps)
	local t = boot()
	local h, ctx = t.h, t.ctx
	h.step(1 / fps, fps)
	assert(ctx.CameraRig.mode() == "menu" and not ctx.Pilot.alive(), "starts in the menu")
	t.slot(1):SetAttribute("UserId", 101)
	ctx.CameraRig.mode("fly")
	t.spawn(1, t.CF.lookAt(t.V.new(-300, 60, 0), t.V.new(0, 60, 0)))
	h.step(1 / fps, fps)
	t.ok()
	return t
end
local ends = {}
for _, fps in { 24, 60, 144 } do
	local t = pilot(fps)
	local h, ctx = t.h, t.ctx
	assert(ctx.Pilot.slot == 1 and ctx.Pilot.alive() and ctx.Pilot.team() == 1, "flying")
	table.insert(ends, ctx.Pilot.cframe().Position)
	local back = ctx.Pilot.cframe():PointToObjectSpace(h.camera.CFrame.Position)
	assert(back.Z > 8 and back.Y > 1 and math.abs(back.X) < 0.5, "camera sits behind and above")
	local before = #t.sent("State")
	h.step(1 / fps, fps * 2)
	local rate = (#t.sent("State") - before) / 2
	assert(rate >= 19 and rate <= 20.5, `sends {rate}/s at {fps} fps`)
end
assert((ends[1] - ends[2]).Magnitude < 1.5 and (ends[3] - ends[2]).Magnitude < 1.5, "same flight at any frame rate")

do
	local t = pilot(60)
	local h, ctx = t.h, t.ctx
	local P, In = ctx.Pilot, ctx.Input
	-- touch stick right turns right, and the camera never jumps
	h.uisTouch = true
	t.uis.InputBegan:Fire({ UserInputType = h.env.Enum.UserInputType.Touch, KeyCode = h.env.Enum.KeyCode.Unknown }, false)
	assert(In.kind() == "touch")
	local yaw = P.state.yaw
	local last, jerk = h.camera.CFrame, 0
	for _ = 1, 50 do
		In.setTouch(h.env.Vector2.new(1, 0), false, false, false, 0)
		h.step(1 / 60)
		jerk = math.max(jerk, (h.camera.CFrame.Position - last.Position).Magnitude)
		last = h.camera.CFrame
	end
	assert(P.state.yaw < yaw - 0.8, "turns right")
	assert(jerk < 4.5, `camera jumped {jerk}`)
	-- one roll call is enough
	In.setTouch(h.env.Vector2.zero, false, false, false, 1)
	In.setTouch(h.env.Vector2.zero, false, false, false, 0)
	h.step(1 / 60, 2)
	assert(P.state.rollTime > 0 and P.state.rollDir == 1, "rolls")
	h.step(1 / 60, 120)

	-- a small correction is blended
	local at = P.cframe()
	h.receive("Correct", at * t.CF.new(8, 0, 0), 64)
	h.step(1 / 60)
	assert((P.cframe().Position - at.Position).Magnitude < 4, "small correction must slide")
	h.step(1 / 60, 30)
	assert((P.cframe().Position - P.state.position).Magnitude < 1.5, "and end where the server says")
	-- thrown by a ram
	h.receive("Game", "Hit", { slot = 1, by = 2, damage = 22, pos = P.state.position - t.V.new(0, 3, 0), weapon = "ram" })
	assert(P.state.knock.Y > 30, "ram throws")
	h.receive("Correct", "x", nil)
	h.receive("Correct", t.CF.new(0, 0, 0), "fast")

	-- hard wall: reported once to the server
	local wallX = -300
	h.receive("Correct", t.CF.lookAt(t.V.new(wallX, 60, 0), t.V.new(-400, 60, 0)), 90)
	local n0 = #t.sent("State")
	h.step(1 / 60, 90)
	local crash = 0
	local sent = t.sent("State")
	for i = n0 + 1, #sent do
		crash = math.max(crash, t.Snapshot.unpackOwn(sent[i].args[1]).crash)
	end
	assert(crash > 10, "crash speed is reported")
	assert(P.state.position.X > -344, "stays inside")

	-- down: watch the killer, then fly again
	t.spawn(2, t.CF.new(-200, 60, 40))
	h.receive("Snapshot", t.Snapshot.packAll(h.epoch + h.now, { circle(t, 2, 0, 45, 64) }))
	h.step(1 / 60, 5)
	t.down(1, 2)
	h.step(1 / 60, 150)
	assert(not P.alive() and P.downBy == 2 and ctx.CameraRig.mode() == "watch", "watching")
	local killer = ctx.RemotePlanes.pose(2).Position
	local view = h.camera.CFrame
	assert(view.LookVector:Dot((killer - view.Position).Unit) > 0.95, "looks at the killer")
	assert(ctx.RemotePlanes.pose(1) == nil)
	t.spawn(1, t.CF.new(-300, 60, 0))
	h.step(1 / 60, 10)
	assert(P.alive() and P.state.boost == 1 and ctx.CameraRig.mode() == "fly", "back")

	-- the Down message is lost: the attribute still ends it
	t.slot(1):SetAttribute("Alive", false)
	h.step(1 / 60, 100)
	assert(not P.alive(), "a plane the server has downed must not fly on")
	t.spawn(1, t.CF.new(-300, 60, 0))
	h.step(1 / 60, 10)

	-- reduced shake
	local still = h.camera.CFrame
	t.shake = 0
	ctx.CameraRig.kick(1)
	t.shake = 1
	-- the seat goes to a bot
	t.slot(1):SetAttribute("UserId", 0)
	h.step(1 / 60, 20)
	assert(P.slot == nil and not P.alive() and ctx.CameraRig.mode() == "menu", "back in the menu")
	h.step(1 / 60, 60 * 30)
	t.ok()
end

-- 3. Mouse, keys and pad
do
	local t = pilot(60)
	local h, ctx, E, V2 = t.h, t.ctx, t.h.env.Enum, t.h.env.Vector2
	local In = ctx.Input
	local function key(code, on)
		local kind = if string.find(code.Name, "Button%a") or string.find(code.Name, "Thumb") then E.UserInputType.Gamepad1 else E.UserInputType.Keyboard
		t.uis[if on then "InputBegan" else "InputEnded"]:Fire({ KeyCode = code, UserInputType = kind }, false)
	end
	local function click(on, used)
		t.uis[if on then "InputBegan" else "InputEnded"]:Fire({ KeyCode = E.KeyCode.Unknown, UserInputType = E.UserInputType.MouseButton1 }, used or false)
	end
	t.mouse.at = V2.new(1000, 360) -- resting far right after pressing FLY
	In.park()
	h.step(1 / 60, 30)
	assert(In.read().steer.Magnitude == 0, "a resting cursor must not steer")
	t.mouse.at = V2.new(1000, 340)
	h.step(1 / 60, 40)
	assert(In.read().steer.X > 0.95, "a moved one does")
	t.mouse.at = V2.new(645, 355)
	h.step(1 / 60)
	assert(In.read().steer.Magnitude == 0, "dead zone")
	t.mouse.at = V2.new(640, 40)
	h.step(1 / 60)
	assert(In.read().steer.Y > 0.9, "up is up")
	t.settings.InvertY = true
	h.step(1 / 60)
	assert(In.read().steer.Y < -0.9, "inverted")
	-- Syed: pulling down climbs, unless you switch it off
	t.settings.InvertY = nil
	t.mouse.at = V2.new(640, 680)
	h.step(1 / 60, 5)
	assert(In.read().steer.Y > 0.9, "pull back to climb is the default")
	for _, entry in h.require("Shared/Config/Ui").Settings do
		assert(entry.key ~= "InvertY" or entry.default == true, "the switch must show it")
	end
	t.mouse.at = V2.new(640, 40)
	h.step(1 / 60, 5)
	t.settings.InvertY = false
	-- keys win, and the cursor stays out of it afterwards
	key(E.KeyCode.A, true)
	h.step(1 / 60, 20)
	assert(In.read().steer.X == -1, "A turns left")
	key(E.KeyCode.A, false)
	h.step(1 / 60, 20)
	assert(In.read().steer.Magnitude == 0, "keys let go")
	key(E.KeyCode.LeftShift, true)
	key(E.KeyCode.Space, true)
	h.step(1 / 60, 3)
	assert(In.read().boost and In.firing(), "keys alone can fly and fight")
	t.uis.WindowFocusReleased:Fire()
	h.step(1 / 60)
	assert(not In.read().boost and not In.firing(), "nothing sticks when the window loses focus")
	t.uis.WindowFocused:Fire()
	key(E.KeyCode.LeftShift, false)
	key(E.KeyCode.Space, false)
	click(true, true)
	h.step(1 / 60)
	assert(not In.firing(), "a click on a button does not fire")
	click(true)
	h.step(1 / 60)
	assert(In.firing())
	-- a menu opens while everything is held
	t.UiKit.open("Test", function() end)
	h.step(1 / 60)
	assert(not In.firing() and In.read().steer.Magnitude == 0, "menus stop input")
	t.UiKit.closed("Test")
	h.step(1 / 60)
	assert(not In.firing(), "and nothing is still held after")
	t.uis.InputChanged:Fire({ KeyCode = E.KeyCode.Thumbstick1, Position = t.V.new(0, 1, 0), UserInputType = E.UserInputType.Gamepad1 })
	h.step(1 / 60)
	assert(In.kind() == "gamepad" and In.read().steer.Y == 1, "pad climbs")
	-- typing in Roblox's chat, or its own menu: nothing flies, nothing fires, nothing is held afterwards
	local chat = { IsFocused = false }
	h.services.TextChatService.FindFirstChildOfClass = function()
		return chat
	end
	local gui = h.services.GuiService
	gui.SelectedObject = false -- the kit cleared it to nil, which the stub answers with a function
	for name, set in { chat = function(on)
		chat.IsFocused = on
	end, menu = function(on)
		gui.MenuIsOpen = on
	end } do
		key(E.KeyCode.Up, true)
		key(E.KeyCode.Space, true)
		h.step(1 / 60, 15)
		assert(In.firing() and In.read().steer.Y == 1, name .. ": flies before")
		set(true)
		h.step(1 / 60)
		assert(not In.firing() and In.read().steer.Magnitude == 0, name .. " lets go")
		for _, code in { "Up", "W", "A", "Space", "F", "Q", "M", "LeftShift" } do
			key(E.KeyCode[code], true)
		end
		h.step(1 / 60, 10)
		assert(not In.firing() and In.read().steer.Magnitude == 0 and In.read().roll == 0 and not In.read().boost, name .. ": letters fly the plane")
		assert(not In.specialWaiting() and not t.settingsOpen, name .. ": letters press buttons")
		set(false)
		h.step(1 / 60, 10)
		assert(not In.firing() and In.read().steer.Magnitude == 0, name .. ": something stuck")
	end
	t.uis.InputBegan:Fire({ UserInputType = E.UserInputType.Touch, KeyCode = E.KeyCode.Unknown }, false)
	chat.IsFocused = true
	key(E.KeyCode.W, true)
	assert(In.kind() == "touch", "a phone's keyboard does not make it a computer")
	chat.IsFocused = false
	h.step(1 / 60)
	key(E.KeyCode.ButtonSelect, true)
	assert(t.settingsOpen, "pad reaches the menu")
	t.ok()
end

-- 4. Shots of every kind: at once, matched with the server, ended once, pooled, capped
local WEAPONS = { "pellet", "rocket", "band", "marble", "tack", "firework" }
do
	local t = pilot(60)
	local h, ctx, V = t.h, t.ctx, t.V
	local In, S = ctx.Input, ctx.Shots
	local id = 0
	local echo = {} -- the fake server answers 90 ms later
	local seenSent = #h.sent
	h.onStep = function()
		for i = seenSent + 1, #h.sent do
			local m = h.sent[i]
			if m.name == "Fire" or m.name == "Special" then
				local weapon = if m.name == "Fire" then "pellet" else t.slot(1):GetAttribute("Special")
				local origin, dir = m.args[1], m.args[2]
				id += 10
				local mine = id
				if weapon ~= "" then
					table.insert(echo, weapon)
					h.env.task.delay(0.09, function()
						h.receive("Game", "Shot", { slot = 1, weapon = weapon, origin = origin, dir = dir, id = mine, vel = 64 })
					end)
				end
			end
		end
		seenSent = #h.sent
	end
	local touch = h.env.Vector2.zero
	In.setTouch(touch, true, false, false, 0)
	h.step(1 / 60)
	assert(#t.sent("Fire") == 1 and S.stats().live == 1 and t.muzzles == 1 and t.audioShots == 1, "the first pellet leaves on the first frame")
	local time = t.sent("Fire")[1].args[3]
	assert(math.abs(time - (h.epoch + h.now)) < 0.5, "stamped")
	h.step(1 / 60, 119)
	local shots = #t.sent("Fire")
	assert(shots >= 15 and shots <= 17, `8 a second, not {shots / 2}`)
	assert(t.muzzles == shots, "the echo is not drawn twice")
	In.setTouch(touch, false, false, false, 0)
	h.step(1 / 60, 60)
	assert(S.stats().live == 0 and S.stats().pending == 0 and S.stats().ids == 0, "all over")

	-- straight at an enemy: aim help, ends on the plane
	h.receive("Correct", t.CF.lookAt(V.new(-300, 60, 0), V.new(0, 60, 0)), 64)
	t.spawn(2, t.CF.new(-190, 60, 2))
	for _ = 1, 6 do
		h.receive("Snapshot", t.Snapshot.packAll(h.epoch + h.now, { { slot = 2, position = V.new(-190, 60, 2), yaw = 0, pitch = 0, lean = 0, speed = 0, boosting = false, rolling = false, firing = false } }))
		h.step(1 / 60, 3)
	end
	table.clear(t.impacts)
	local fired = #t.sent("Fire")
	In.setTouch(touch, true, false, false, 0)
	h.step(1 / 60, 30)
	In.setTouch(touch, false, false, false, 0)
	h.step(1 / 60, 30)
	assert(#t.impacts >= 2 and t.impacts[1].hit and (t.impacts[1].pos - V.new(-190, 60, 2)).Magnitude < 8, "pellets end on the plane")
	local aimed = t.sent("Fire")[fired + 1].args[2]
	assert(aimed.Z > 0, "help bends towards the enemy")
	t.down(2, 1)

	-- each special: one press, one shot; the empty hand fires nothing
	In.setTouch(touch, false, false, true, 0)
	h.step(1 / 60, 5)
	assert(#t.sent("Special") == 0, "nothing to fire")
	for _, weapon in { "rocket", "band", "marble", "tack", "firework" } do
		In.setTouch(touch, false, false, false, 0)
		h.step(1 / 60, 90)
		h.receive("Correct", t.CF.lookAt(V.new(-300, 60, 0), V.new(0, 60, 0)), 64)
		t.slot(1):SetAttribute("Special", weapon)
		t.slot(1):SetAttribute("SpecialAmmo", 1)
		local before, live = #t.sent("Special"), S.stats().live
		In.setTouch(touch, false, false, true, 0)
		h.step(1 / 60, 12)
		assert(#t.sent("Special") == before + 1, weapon .. " fires once per press")
		assert(S.stats().live == live + (if weapon == "band" then 6 else 1), weapon .. " is drawn")
		assert(S.stats().ids == S.stats().live, weapon .. " is matched")
		t.slot(1):SetAttribute("Special", "")
		t.slot(1):SetAttribute("SpecialAmmo", 0)
		if weapon == "firework" then
			In.setTouch(touch, false, false, false, 0)
			h.step(1 / 60)
			In.setTouch(touch, false, false, true, 0)
			h.step(1 / 60, 2)
			assert(#t.sent("Special") == before + 2, "a second press bursts it")
			table.clear(t.impacts)
			h.receive("Game", "ShotEnd", { id = id - 10 + (id % 10), pos = V.new(-250, 60, 0), hit = false })
			h.receive("Game", "ShotEnd", { id = id, pos = V.new(-250, 60, 0), hit = false })
			assert(#t.impacts == 1 and t.impacts[1].weapon == "firework", "bursts once")
		end
	end
	h.step(1 / 60, 60 * 20)
	assert(S.stats().live == 0, "even tacks run out")
	assert(t.dressed == 0, "every dressing taken off")
	h.onStep = nil
	t.ok()

	-- a wild fight: caps hold, pools stop growing
	local rng = h.env.Random.new(9)
	local Combat = h.require("Shared/Config/Combat")
	local function fight(seconds)
		local top = 0
		for frame = 1, seconds * 30 do
			for slot = 2, 12 do
				if frame % 4 == slot % 4 then
					id += 10
					local weapon = if rng:NextNumber() < 0.8 then "pellet" else WEAPONS[rng:NextInteger(2, 6)]
					local way = rng:NextUnitVector()
					h.receive("Game", "Shot", { slot = slot, weapon = weapon, origin = V.new(rng:NextInteger(-300, 0), 60, rng:NextInteger(-90, 90)), dir = way, id = id, vel = 64, target = if weapon == "rocket" then 1 else nil })
					local mine = id
					if weapon ~= "pellet" or rng:NextNumber() < 0.4 then
						h.env.task.delay(rng:NextNumber() * 0.6, function()
							h.receive("Game", "ShotEnd", { id = mine, pos = V.new(-100, 50, 0), normal = if rng:NextNumber() < 0.5 then V.yAxis else nil, hit = if rng:NextNumber() < 0.5 then 1 else false })
						end)
					end
				end
			end
			h.step(1 / 30)
			top = math.max(top, S.stats().live)
			assert(S.stats().live <= 111 and S.stats().ids <= S.stats().live, "over the cap")
			assert(S.stats().live + S.stats().idle == S.stats().made, "lost a projectile")
		end
		return top
	end
	fight(12)
	local count = #h.workspace:GetDescendants()
	local top = fight(12)
	assert(top > 30, "the test never got busy")
	assert(#h.workspace:GetDescendants() <= count * 1.05, "pools keep growing")
	assert(t.threat, "a rocket on your tail is reported")
	for _, junk in { {}, { weapon = "x" }, { weapon = "pellet", slot = 2, id = 1, origin = V.zero, dir = V.zero }, { weapon = "pellet", slot = 2, id = "a", origin = 1, dir = V.zero } } do
		h.receive("Game", "Shot", junk)
		h.receive("Game", "ShotEnd", junk)
		h.receive("Game", "Down", junk)
		h.receive("Game", "Spawn", junk)
	end
	h.receive("Game", "Shot", nil)
	h.receive("Game", "Phase", { phase = "Warmup" })
	assert(S.stats().live == 0, "a new match starts clean")
	h.step(1 / 60, 5)
	t.ok()
end

-- 4b. Your hits wait for the tracer, never long; news of a plane going down never waits
do
	local t = pilot(60)
	local h, ctx, V = t.h, t.ctx, t.V
	local In, S, none = ctx.Input, ctx.Shots, h.env.Vector2.zero
	local id = 0
	local function fire()
		In.setTouch(none, true, false, false, 0)
		h.step(1 / 60)
		In.setTouch(none, false, false, false, 0)
		local sent = t.sent("Fire")
		local m = sent[#sent]
		id += 1
		h.receive("Game", "Shot", { slot = 1, weapon = "pellet", origin = m.args[1], dir = m.args[2], id = id })
		return m.args[1], m.args[2]
	end
	local function hit(data)
		data.slot, data.by, data.damage, data.weapon, data.pos = data.slot or 2, data.by or 1, data.damage or 7, data.weapon or "pellet", V.new(-200, 60, 0)
		h.receive("Game", "Hit", data)
	end
	-- the server's end point is 0.1 s of flight away: the mark comes with the tracer
	local function shootAt(seconds)
		local origin, dir = fire()
		local speed = h.require("Shared/Config/Combat").Weapons.pellet.speed
		h.receive("Game", "ShotEnd", { id = id, pos = origin + dir * speed * seconds, hit = 2 })
		local at = h.now
		hit({ id = id })
		return at
	end
	local at = shootAt(0.1)
	assert(#t.hits == 0, "waits for the tracer")
	h.step(1 / 60, 30)
	assert(#t.hits == 1 and t.effectHits == 1 and t.hits[1].live == 0, "one mark, once the tracer is gone")
	assert(t.hits[1].at - at > 0.05 and t.hits[1].at - at < 0.13, `came after {t.hits[1].at - at} s`)
	-- far away still: a fifth of a second at most, at any frame rate; the total runs on
	for i, fps in { 60, 30, 20 } do
		local from = shootAt(0.7)
		h.step(1 / fps, fps // 2)
		local got = t.hits[1 + i]
		assert(got and got.at - from <= 0.2 + 1e-6 and got.at - from > 0.12, `held {got and got.at - from} s at {fps} fps`)
		assert(got.total == 7 * (i + 1) and got.streak == i + 1 and t.pitch == i + 1, "one running total")
	end
	-- an unknown or missing id, or a ram, shows at once
	hit({ id = 9999 })
	hit({ weapon = "ram", damage = 20 })
	assert(#t.hits == 6 and t.hits[6].total == 55, "at once")
	h.step(1 / 60, 76)
	hit({})
	assert(t.hits[7].total == 7 and t.hits[7].streak == 1, "1.2 s of quiet starts a new count")
	hit({ slot = 4 })
	assert(t.hits[8].total == 7, "each target has its own")
	-- down: the last hit first, in the same breath, and the view tightens for a quarter of a second
	shootAt(0.7)
	assert(#t.hits == 8)
	h.step(1 / 60, 30)
	shootAt(0.7)
	local wide, calls = h.camera.FieldOfView, {}
	local pulse = ctx.Haptics.pulse
	ctx.Haptics.pulse = function(kind)
		table.insert(calls, kind)
	end
	t.down(2, 1)
	assert(#t.hits == 10, "a hit is not held past the down")
	h.step(1 / 60, 3)
	local tight = h.camera.FieldOfView
	assert(wide - tight > 3.5 and wide - tight <= 5.1, `punched {wide - tight} degrees`)
	h.step(1 / 60, 14)
	assert(math.abs(h.camera.FieldOfView - wide) < 0.6, "and back")
	hit({ by = 2, slot = 1 })
	assert(#t.hits == 10, "being hit is not your hit")
	assert(table.find(calls, "strong") and table.find(calls, "light") and calls[#calls] == "medium", "each has its own tap")
	ctx.Haptics.pulse = pulse
	t.shake = 0
	ctx.CameraRig.punch(5, 0.25)
	h.step(1 / 60, 3)
	assert(math.abs(h.camera.FieldOfView - wide) < 0.6, "no punch with less camera shake")
	h.receive("Game", "Hit", { slot = 2, by = 1 })

	-- vibration: only where hands hold the thing, only when wanted, motors always let go
	local motor = {}
	h.services.HapticService.SetMotor = function(_, _, which, power)
		motor[which.Name] = power
	end
	local kind = "gamepad"
	local realKind = In.kind
	In.kind = function()
		return kind
	end
	h.step(1 / 60, 60)
	t.settings.vibration = false
	ctx.Haptics.pulse("strong")
	assert(next(motor) == nil, "switched off")
	t.settings.vibration = true
	ctx.Haptics.pulse("strong")
	assert(motor.Large == 1, "a strong pulse")
	h.step(1 / 60, 60)
	assert((motor.Large or 0) == 0 and (motor.Small or 0) == 0, "motors stop")
	In.kind = realKind

	-- joining late: old tacks lie there, silently, with the life they have left
	local muzzles = t.muzzles
	local tack = h.require("Shared/Config/Combat").Weapons.tack
	h.receive("Game", "Shot", { slot = 3, team = 1, weapon = "tack", origin = V.new(-100, 40, 0), dir = V.zAxis, id = 500, age = tack.life - 2, late = true })
	assert(S.stats().live == 1 and t.muzzles == muzzles, "there, without a launch")
	h.receive("Game", "Phase", { phase = "Warmup", late = true })
	assert(S.stats().live == 1, "being told the phase does not sweep them away")
	h.step(1 / 60, 60)
	assert(S.stats().live == 1)
	h.step(1 / 60, 60 * 3)
	assert(S.stats().live == 0, "gone when its time is up")
	t.ok()
end

-- 4b2. A missile homing on you: how far, and what shakes it. The air brake stops the propeller
do
	local t = pilot(60)
	local h, ctx, V = t.h, t.ctx, t.V
	local S, R = ctx.Shots, ctx.RemotePlanes
	local id = 7000
	local real = R.rolling
	local roll = false
	R.rolling = function(n)
		return n == 1 and roll
	end
	-- `after` frames from its launch a roll starts and goes on; is it still following `wait` frames later?
	local function try(behind, after, wait)
		id += 1
		roll = after == 0
		local me = ctx.Pilot.cframe()
		h.receive("Game", "Shot", { slot = 2, weapon = "rocket", origin = me.Position - me.LookVector * behind, dir = me.LookVector, id = id, target = 1 })
		h.step(1 / 60, math.max(after, 1))
		local far = S.homing(1)
		roll = true
		h.step(1 / 60, wait)
		local now = S.homing(1)
		h.receive("Game", "ShotEnd", { id = id, pos = me.Position })
		h.step(1 / 60, 30)
		return far, now
	end
	local function home()
		h.receive("Correct", t.CF.lookAt(V.new(-200, 60, 0), V.new(0, 60, 0)), 64)
		h.step(1 / 60, 5)
	end
	home()
	assert(S.homing(1) == nil and S.homing(2) == nil, "nothing flies")
	local far, now = try(100, 3, 3)
	assert(far and far > 70 and far < 110, `homing at {far}`)
	assert(now, "a roll 100 studs away shakes nothing")
	home()
	far, now = try(45, 3, 3)
	assert(far and far < 60 and not now, "a roll that starts near shakes it")
	home()
	far, now = try(45, 0, 3)
	assert(far and now, "a roll that was going already does not")
	-- out of sight: 0.3 s is forgiven, more is not
	home()
	roll = false
	local Collide = h.require("Shared/Collide")
	local blocked = Collide.blocked
	Collide.blocked = function()
		return true
	end
	id += 1
	local me = ctx.Pilot.cframe()
	h.receive("Game", "Shot", { slot = 2, weapon = "rocket", origin = me.Position - me.LookVector * 110, dir = me.LookVector, id = id, target = 1 })
	h.step(1 / 60, 15)
	assert(S.homing(1), "forgiven")
	h.step(1 / 60, 25)
	assert(S.homing(1) == nil, "out of sight for too long")
	Collide.blocked, R.rolling = blocked, real
	h.receive("Game", "ShotEnd", { id = id, pos = me.Position })

	local read, out = ctx.Input.read, { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = true }
	assert(not R.braking(1) and not R.braking(2))
	ctx.Input.read = function()
		return out
	end
	h.step(1 / 60, 10)
	assert(R.braking(1) and not R.braking(2), "your own brake")
	ctx.Input.read = read
	h.step(1 / 60, 3)
	assert(not R.braking(1), "let go")
	t.ok()
end

-- 4b2b. The loadout and the new planes: how each missile flies, what it leaves behind, ice, guns, fire and doors
do
	local t = pilot(60)
	local h, ctx, V = t.h, t.ctx, t.V
	local S, R = ctx.Shots, ctx.RemotePlanes
	local Missiles, Combat, Flight = h.require("Client/Missiles"), h.require("Shared/Config/Combat"), h.require("Shared/Flight")
	local id = 9000
	local function home()
		h.receive("Correct", t.CF.lookAt(V.new(-300, 60, 0), V.new(0, 60, 0)), 64)
		h.step(1 / 60, 3)
	end
	local function send(weapon, slot, more)
		id += 1
		local data = { slot = slot, weapon = weapon, origin = V.new(-200, 60, 40), dir = V.new(1, 0, 0), id = id, vel = Combat.Weapons[weapon].speed }
		for k, v in more or {} do
			data[k] = v
		end
		h.receive("Game", "Shot", data)
		return id
	end
	for _, weapon in { "duck", "swarm", "lolly", "party", "pickle", "pudding" } do
		assert(S.homes(weapon) == (weapon ~= "party" and weapon ~= "pudding"), weapon .. " homes")
		local model = Missiles.build(weapon)
		local size = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				size = math.max(size, (d.CFrame.Position - model.PrimaryPart.CFrame.Position).Magnitude + d.Size.Magnitude / 2)
			end
		end
		assert(size > 0.5 and size < 7, `{weapon} reaches {size} studs`)
		model:Destroy()
	end
	assert(not S.homes("") and not S.homes(nil) and not S.homes("pellet"))

	-- from somebody else: seen, homing where it should, ended once
	for _, weapon in { "duck", "lolly", "pickle", "swarm" } do
		home()
		local count = Combat.Weapons[weapon].count or 1
		local live, first = S.stats().live, id + 1
		send(weapon, 2, { target = 1 }) -- one event for the whole swarm, its numbers follow on
		id += count - 1
		h.step(1 / 60, 6)
		assert(S.stats().live == live + count and S.homing(1), weapon .. " flies at you")
		for n = first, id do
			h.receive("Game", "ShotEnd", { id = n, pos = V.new(-150, 60, 0), normal = V.yAxis, hit = false })
		end
		h.step(1 / 60, 2)
		assert(S.stats().live == live, weapon .. " ends")
		t.ok()
	end
	assert(Missiles.stats().ducks == 1, "one tiny duck sits where the duck missile went off")
	h.step(1 / 60, 60 * 8)
	assert(Missiles.stats().ducks == 0, "and leaves")

	-- the party bomb throws six small ones, which are only for the eye
	table.clear(t.impacts)
	local party = send("party", 2)
	h.step(1 / 60, 5)
	local before = S.stats().live
	h.receive("Game", "ShotEnd", { id = party, pos = V.new(-150, 40, 0), hit = false })
	h.step(1 / 60, 1)
	assert(S.stats().live == before - 1 + Combat.Weapons.party.split, `poppers: {S.stats().live - before + 1}`)
	h.step(1 / 60, 90)
	assert(S.stats().live == 0, "and they burst")

	-- the pudding falls and opens Night Manta's doors
	t.slot(4):SetAttribute("PlaneId", "manta")
	home()
	t.spawn(4, t.CF.new(h.camera.CFrame.Position + V.new(50, 0, 8))) -- moving parts are only drawn near you
	h.step(1 / 60, 30)
	assert(R.model(4):GetAttribute("Jet"), "a jet")
	local function ajar() -- radians the bay doors stand open
		local most, count = 0, 0
		for _, j in R.model(4).PrimaryPart:GetDescendants() do
			if j:IsA("JointInstance") and string.find(j.Name, "Door") then
				count += 1
				most = math.max(most, select(2, j.C0:ToAxisAngle()))
			end
		end
		assert(count >= 2, "Night Manta has bay doors")
		return most
	end
	assert(ajar() < 0.01, "shut")
	local pudding = send("pudding", 4)
	h.step(1 / 60, 20)
	assert(ajar() > 0.8, "the doors open for a pudding")
	h.receive("Game", "ShotEnd", { id = pudding, pos = V.new(-180, 1, 40), normal = V.yAxis, hit = false })
	h.step(1 / 60, 90)
	assert(S.stats().live == 0)
	assert(ajar() < 0.01, "and shut again")
	t.ok()

	-- ice: your own plane slows by its share, thaws, and has a rest before it can freeze again
	home()
	local function pace()
		return ctx.Pilot.state.speed
	end
	h.step(1 / 60, 90)
	local whole, share = pace(), Combat.Weapons.lolly.slow
	h.receive("Game", "Hit", { slot = 1, by = 2, damage = 20, pos = V.new(-200, 60, 0), weapon = "lolly", health = 80, slow = share })
	h.step(1 / 60, 2)
	assert(Missiles.stats().ice == 1, "ice on the plane")
	home()
	h.step(1 / 60, 100)
	assert(pace() < whole * 0.75, `iced at {pace()} of {whole}`)
	home()
	h.step(1 / 60, 150)
	assert(Missiles.stats().ice == 0 and pace() > whole * 0.9, `thawed at {pace()} of {whole}`)
	local s = { ice = 0, iceRest = 1 }
	assert(not Flight.freeze(s, 0.4), "a rest between two freezes")
	t.ok()

	-- a match that ends takes the ducks and the ice with it
	Missiles.sit(V.new(-100, 10, 0))
	Missiles.freeze(1, 0.4)
	h.receive("Game", "Phase", { phase = "Warmup" })
	h.step(1 / 60, 2)
	assert(Missiles.stats().ducks == 0 and Missiles.stats().ice == 0, "a clean start")

	-- Grizzly's gun has its own rhythm
	home()
	t.slot(1):SetAttribute("PlaneId", "grizzly")
	t.slot(1):SetAttribute("Alive", false)
	h.step(1 / 60, 5)
	t.spawn(1, t.CF.lookAt(V.new(-300, 60, 0), V.new(0, 60, 0)))
	h.step(1 / 60, 30)
	local rate = Combat.Weapons.pellet.rate * h.require("Shared/Config/Flight").Planes.grizzly.gunRate
	local fired = #t.sent("Fire")
	ctx.Input.setTouch(h.env.Vector2.zero, true, false, false, 0)
	h.step(1 / 60, 120)
	ctx.Input.setTouch(h.env.Vector2.zero, false, false, false, 0)
	fired = #t.sent("Fire") - fired
	assert(math.abs(fired - rate * 2) <= 1.1, `Grizzly fired {fired} in 2 s, not {rate * 2}`)
	t.ok()
end

-- 4b3. The view: 21 on a phone and 24 elsewhere; what you aim at never hides behind your own plane; boost and brake are felt
do
	for _, device in { "computer", "phone" } do
		local t = pilot(60)
		local h, ctx, V, CF = t.h, t.ctx, t.V, t.CF
		local Cam = h.require("Shared/Config/Flight").Camera
		ctx.Quality.device = function()
			return device
		end
		local out = if device == "phone" then Cam.phone else Cam.distance
		local real, input = ctx.Input.read, { steer = h.env.Vector2.zero, boost = false, roll = 0, brake = false }
		ctx.Input.read = function()
			return input
		end
		h.receive("Correct", CF.lookAt(V.new(-250, 60, 0), V.new(0, 60, 0)), 40)
		h.step(1 / 60, 90)
		-- in degrees above the middle of the screen
		local function up(p)
			local v = h.camera.CFrame:PointToObjectSpace(p)
			return math.deg(math.atan2(v.Y, -v.Z))
		end
		local function framed(what)
			local cf = ctx.Pilot.cframe()
			local top = -90
			-- the tail fin is the highest thing: nearest to you and in the middle
			for _, d in ctx.RemotePlanes.model(1):GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.9 then
					local at = if d.Anchored then d.CFrame else nil
					if at then
						top = math.max(top, up(at.Position))
					end
				end
			end
			top = math.max(top, up((cf * CF.new(0, 3, 4)).Position))
			local near, far = up((cf * CF.new(0, 0, -30)).Position), up((cf * CF.new(0, 0, -120)).Position)
			assert(near - top > 0.8 and far - top > 3, `{device}, {what}: aim {near} and {far}, plane up to {top}`)
			return top, near, far
		end
		local function back()
			return ctx.Pilot.cframe():PointToObjectSpace(h.camera.CFrame.Position)
		end
		local top, near, far = framed("cruise")
		assert(math.abs(back().Magnitude - math.sqrt(out * out + 49)) < 0.8, `{device}: {back().Magnitude} studs back`)
		print(`{device}: fin at {math.round(top * 10) / 10}, aim circle at {math.round(near * 10) / 10} (30 studs) to {math.round(far * 10) / 10} (120), degrees from the middle`)
		local calm, still = h.camera.FieldOfView, back().Z
		input.boost = true
		h.step(1 / 60, 45)
		framed("boost")
		assert(h.camera.FieldOfView > calm + 6 and back().Z > still + 1, `boost: view {h.camera.FieldOfView}, {back().Z} back`)
		input.boost = false
		h.receive("Correct", CF.lookAt(V.new(-250, 60, 0), V.new(0, 60, 0)), 40)
		h.step(1 / 60, 90)
		input.brake = true
		h.step(1 / 60, 40)
		framed("brake")
		assert(h.camera.FieldOfView < calm - 6 and back().Z < still - 4, `brake: view {h.camera.FieldOfView}, {back().Z} back`)
		-- let go: distance and view come back together, softly, in about half a second
		local FOV, DIST, held = h.camera.FieldOfView, back().Z, {}
		input.brake = false
		local lastFov, lastBack, jump = FOV, DIST, 0
		for i = 1, 60 do
			h.step(1 / 60, 1)
			local v, z = h.camera.FieldOfView, back().Z
			jump = math.max(jump, math.abs(v - lastFov), math.abs(z - lastBack))
			lastFov, lastBack = v, z
			held[i] = { v, z }
		end
		local allFov, allBack = held[60][1] - FOV, held[60][2] - DIST
		for i = 6, 36, 6 do
			local a, b = (held[i][1] - FOV) / allFov, (held[i][2] - DIST) / allBack
			assert(math.abs(a - b) < 0.16, `brake let go, frame {i}: view {a}, distance {b}`)
		end
		assert((held[30][1] - FOV) / allFov > 0.85 and (held[8][1] - FOV) / allFov < 0.5 and jump < 0.9, `{(held[30][1] - FOV) / allFov} {(held[8][1] - FOV) / allFov} jump {jump}`)
		-- things that float about never fill the view
		local eye, nose = h.camera.CFrame.Position, ctx.Pilot.cframe().Position
		local clear = ctx.CameraRig.clear
		assert(clear(eye + h.camera.CFrame.LookVector * 8) == 0 and clear(eye:Lerp(nose, 0.6)) == 0, "in front of the lens")
		assert(clear(nose + ctx.Pilot.cframe().LookVector * 40) == 1, "ahead of you it is whole")
		local lens, tall = h.camera.CFrame, math.tan(math.rad(h.camera.FieldOfView) / 2)
		assert(clear((lens * CF.new(0, tall * 28, -30)).Position) < 0.3, "cut off by the edge, close by")
		assert(clear((lens * CF.new(0, tall * 76, -80)).Position) == 1, "far off, the edge does not matter")
		-- less camera shake: neither throws the view about
		t.shake = 0
		h.step(1 / 60, 90)
		assert(math.abs(back().Z - still) < 1.2 and h.camera.FieldOfView > calm - 2, "the view was thrown with less shake")
		t.shake = 1
		ctx.Input.read = real
		t.ok()
	end
end

-- 4c. Crisp: the stick at every plane and frame rate, the ROLL button, the aim circle, the end of a match
do
	local t = pilot(60)
	local h, ctx, V, V2 = t.h, t.ctx, t.V, t.h.env.Vector2
	local Flight, Config = h.require("Shared/Flight"), h.require("Shared/Config/Flight")
	local function stick(x)
		return { steer = V2.new(x, 0), boost = false, roll = 0, brake = false }
	end
	for id, stats in Config.Planes do
		local ends = {}
		for _, dt in { 1 / 30, 1 / 60, 1 / 120 } do
			local s, rate = Flight.new(t.CF.new(0, 60, 0), stats.speed), 0
			for _ = 1, math.round(0.2 / dt) do
				local yaw = s.yaw
				Flight.step(s, stick(1), stats, dt)
				rate = (yaw - s.yaw) / dt
			end
			assert(rate >= 0.9 * math.rad(stats.turn), `{id}: {math.deg(rate)} deg/s after 0.2 s`)
			for _ = 1, 60 do
				Flight.step(s, stick(1), stats, dt)
			end
			local at = s.yaw
			for _ = 1, math.round(1 / dt) do
				Flight.step(s, stick(0), stats, dt)
			end
			local drift = math.deg((at - s.yaw + math.pi) % (2 * math.pi) - math.pi)
			assert(drift < 6 and drift > 1, `{id} drifts {drift} degrees at dt {dt}`)
			-- half a second right, half a second left
			local z = Flight.new(t.CF.new(0, 60, 0), stats.speed)
			for i = 1, math.round(1 / dt) do
				Flight.step(z, stick(if i * dt <= 0.5 + 1e-6 then 1 else -1), stats, dt)
			end
			table.insert(ends, z.position)
		end
		assert((ends[1] - ends[2]).Magnitude < 1.5 and (ends[3] - ends[2]).Magnitude < 1, `{id}: 30 and 60 fps fly apart`)
	end
	-- a key let go stops as fast as a stick
	local E = h.env.Enum
	local D = { KeyCode = E.KeyCode.D, UserInputType = E.UserInputType.Keyboard }
	t.uis.InputBegan:Fire(D, false)
	h.step(1 / 60, 30)
	t.uis.InputEnded:Fire(D, false)
	local yaw = ctx.Pilot.state.yaw
	h.step(1 / 60, 40)
	assert(math.abs(math.deg(ctx.Pilot.state.yaw - yaw)) < 6, `keys drift {math.deg(ctx.Pilot.state.yaw - yaw)}`)

	-- ROLL: towards the stick, else by the half that was pressed
	t.uis.InputBegan:Fire({ UserInputType = E.UserInputType.Touch, KeyCode = E.KeyCode.Unknown }, false)
	for _, case in { { 0, -1, -1 }, { 0, 1, 1 }, { 1, -1, 1 }, { -1, 1, -1 }, { 0.1, -1, -1 } } do
		ctx.Pilot.state.rollCooldown, ctx.Pilot.state.rollTime = 0, 0
		ctx.Input.setTouch(V2.new(case[1], 0), false, false, false, 0)
		h.step(1 / 60, 2)
		ctx.Input.roll(case[2])
		h.step(1 / 60, 2)
		assert(ctx.Pilot.state.rollTime > 0 and ctx.Pilot.state.rollDir == case[3], `stick {case[1]}, half {case[2]}`)
	end
	ctx.Input.setTouch(V2.zero, false, false, false, 0)

	-- the aim circle: 120 studs with nobody there, else at the one you chase, 30 at the least
	local function put(n, ahead)
		local pose = ctx.Pilot.cframe()
		local at = pose.Position + pose.LookVector * ahead
		h.receive("Snapshot", t.Snapshot.packAll(h.epoch + h.now, { { slot = n, position = at, yaw = ctx.Pilot.state.yaw, pitch = 0, lean = 0, speed = 64, boosting = false, rolling = false, firing = false } }))
	end
	h.receive("Correct", t.CF.lookAt(V.new(-320, 60, 0), V.new(0, 60, 0)), 64)
	h.step(1 / 60, 60)
	assert(math.abs(ctx.CameraRig.targetDistance() - 120) < 1 and ctx.CameraRig.target() == nil)
	t.spawn(2, t.CF.new(-200, 60, 0))
	t.spawn(3, t.CF.new(-200, 60, 0))
	for _, ahead in { 70, 12 } do
		h.receive("Correct", t.CF.lookAt(V.new(-320, 60, 0), V.new(0, 60, 0)), 64)
		for _ = 1, 40 do
			put(2, ahead + 13) -- drawn 0.2 s in the past
			put(3, 20)
			h.step(1 / 60, 3)
		end
		local d = ctx.CameraRig.targetDistance()
		assert(ctx.CameraRig.target() == 2 and math.abs(d - math.max(30, ahead)) < 9, `circle at {d} for a plane {ahead} ahead`)
	end

	-- the match ends: hands off, eyes on the best pilot, and a later call without a name does not take them away
	h.receive("Correct", t.CF.lookAt(V.new(-320, 60, 0), V.new(0, 60, 0)), 64)
	t.state:SetAttribute("Phase", "Results")
	h.receive("Game", "Results", { winner = 1, mvp = 2 })
	ctx.CameraRig.mode("watch")
	yaw = ctx.Pilot.state.yaw
	local shots = #t.sent("Fire")
	ctx.Input.setTouch(V2.new(1, 0), true, true, true, 0)
	h.step(1 / 60, 90)
	assert(math.abs(ctx.Pilot.state.yaw - yaw) < 0.1 and not ctx.Pilot.state.boosting and #t.sent("Fire") == shots, "controls are parked")
	local view = h.camera.CFrame
	assert(view.LookVector:Dot((ctx.RemotePlanes.pose(2).Position - view.Position).Unit) > 0.9, "looks at the best pilot")
	t.state:SetAttribute("Phase", "Warmup")
	t.spawn(1, t.CF.new(-300, 60, 0))
	h.step(1 / 60, 10)
	t.ok()
end

-- 5. Train, pickups, new looks, quality; thirty lives leave nothing behind
do
	local t = pilot(60)
	local h, ctx = t.h, t.ctx
	local R = ctx.RemotePlanes
	h.step(1 / 60, 60)
	assert(R.stats().pickups == #t.Layout.Pickups, "a model per spot")
	t.train:SetAttribute("Active", true)
	t.train:SetAttribute("HasPrize", true)
	t.train:SetAttribute("StartedAt", h.epoch + h.now)
	h.step(1 / 60, 60)
	assert(#t.trainCalls == 1 and t.trainCalls[1], "the engine is handed over")
	local engine = t.trainCalls[1].PrimaryPart
	local at = engine.CFrame.Position
	assert(at.Y > 28 and at.Y < 36, "on the rails")
	h.step(1 / 60, 60)
	assert(math.abs((engine.CFrame.Position - at).Magnitude - 30) < 6, "at train speed")
	t.train:SetAttribute("HasPrize", false)
	h.step(1 / 60)
	t.train:SetAttribute("Active", false)
	h.step(1 / 60)
	assert(t.trainCalls[2] == false and engine.CFrame.Position.Y > 1000, "and leaves")

	-- the gold ones stay on the shortcuts, however the models are passed round
	local function gold()
		local want, here = 0, 0
		for _, spot in t.Layout.Pickups do
			want += if spot.bonus then 1 else 0
		end
		for _, m in h.workspace:GetDescendants() do
			if m:IsA("Model") and m:GetAttribute("Bonus") ~= nil and m.PrimaryPart and m.PrimaryPart.CFrame.Position.Y < 200 then
				local spot = nil
				for _, s in t.Layout.Pickups do
					if (s.position - m.PrimaryPart.CFrame.Position).Magnitude < 5 then
						spot = s
					end
				end
				if spot then
					assert(m:GetAttribute("Bonus") == (spot.bonus == true), spot.id .. " wears the wrong colour")
					here += if spot.bonus then 1 else 0
				end
			end
		end
		return want, here
	end
	local want, here = gold()
	assert(want == 5 and here == 5, `{here} of {want} gold pickups`)

	local planes = { "sprout", "dart", "bumble", "loop", "comet", "mallard" }
	local count
	for life = 1, 30 do
		for _, spot in t.Layout.Pickups do
			local f = t.pickups:FindFirstChild(spot.id)
			f:SetAttribute("Available", life % 3 ~= 0)
			f:SetAttribute("Kind", spot.kinds[life % #spot.kinds + 1])
		end
		t.slot(4):SetAttribute("PlaneId", planes[life % 6 + 1])
		if life == 28 then
			t.level = "Low"
			t.levelChanged("Low")
		elseif life == 29 then
			t.level = "Medium"
			t.levelChanged("Medium")
		end
		t.slot(4):SetAttribute("Mastery", life % 6)
		t.slot(4):SetAttribute("Explorer", life % 2 == 0)
		t.down(1, 4)
		h.step(1 / 30, 30)
		t.spawn(1, t.CF.new(-300, 60, 0))
		t.spawn(4, t.CF.new(-200, 60, 0))
		h.step(1 / 30, 30)
		if life % 3 ~= 0 then
			want, here = gold()
			assert(here == want, "gold pickups after a swap")
		end
		if life == 6 then
			count = #h.workspace:GetDescendants()
		elseif life == 24 then
			assert(#h.workspace:GetDescendants() <= count * 1.02, "instances leak")
		end
	end
	assert(R.stats().planes == 12)
	assert(R.model(4):GetAttribute("PlaneId") == t.slot(4):GetAttribute("PlaneId"), "wears the new plane")
	t.ok()
end

-- 6. Against the real server, the real house and 70 ms each way: a simple pilot fights for a minute
do
	local h = H.new({ side = "server", quiet = true })
	h.bootServer()
	h.side = "client"
	local me = h.addPlayer("Ann", 101)
	h.localPlayer = me
	local uis, V2 = h.services.UserInputService, h.env.Vector2
	uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
	h.services.GuiService.SelectedObject = false
	h.camera.ViewportSize = V2.new(1280, 720)
	local function stub(over)
		return setmetatable(over or {}, { __index = function()
			return function() end
		end })
	end
	local ctx = {
		Quality = stub({ level = function()
			return "Medium"
		end, shake = function()
			return 1
		end }),
		Settings = stub({ get = function(k)
			return ({ WallHelp = true, InvertY = false, Sensitivity = 0.5 })[k]
		end }),
		Audio = stub(),
		Ambience = stub(),
		Hud = stub(),
		Effects = stub(),
	}
	for _, name in ORDER do
		ctx[name] = h.require("Client/Controllers/" .. name)
	end
	for _, step in { "init", "start" } do
		for _, name in ORDER do
			ctx[name][step](ctx)
		end
	end
	local done, launches, corrects, hits = #h.sent, 0, 0, 0
	h.onStep = function()
		for i = done + 1, #h.sent do
			local m = h.sent[i]
			if m.to == "server" then
				h.env.task.delay(0.07, function()
					h.fire(me, m.name, table.unpack(m.args, 1, m.args.n))
				end)
			elseif m.to == "all" or m.to == me then
				local kind, data = m.args[1], m.args[2]
				corrects += if m.name == "Correct" then 1 else 0
				if m.name == "Game" and kind == "Spawn" and data.slot == ctx.Pilot.slot then
					launches += 1
				elseif m.name == "Game" and kind == "Hit" and data.by == ctx.Pilot.slot then
					hits += 1
				end
				h.env.task.delay(0.07, function()
					h.receive(m.name, table.unpack(m.args, 1, m.args.n))
				end)
			end
		end
		done = #h.sent
	end
	h.require("Shared/Net").event("Ready"):FireServer()
	h.step(1 / 60, 60)
	h.require("Shared/Net").event("Play"):FireServer()
	uis.InputBegan:Fire({ UserInputType = h.env.Enum.UserInputType.Touch, KeyCode = h.env.Enum.KeyCode.Unknown }, false)
	local Planes, Weapons, Collide = h.require("Server/Services/Planes"), h.require("Server/Services/Weapons"), h.require("Shared/Collide")
	local P, R = ctx.Pilot, ctx.RemotePlanes
	local flown, pop, lastD, lastState = 0, 0, nil, nil
	for frame = 1, 60 * 60 do
		local cf = P.cframe()
		local steer, fire = V2.zero, false
		if cf then
			local best, near = nil, 1e9
			for n = 1, 12 do
				local c = R.pose(n)
				if n % 2 ~= P.slot % 2 and c and R.sees(n) and (c.Position - cf.Position).Magnitude < near then
					best, near = c, (c.Position - cf.Position).Magnitude
				end
			end
			if best then
				local level = h.env.CFrame.lookAt(cf.Position, cf.Position + cf.LookVector)
				local rel = level:PointToObjectSpace(best.Position + best.LookVector * 40 * near / 320).Unit
				steer = V2.new(math.clamp(rel.X * 4, -1, 1), math.clamp(rel.Y * 4, -1, 1))
				fire = rel.Z < -0.985 and near < 170
			end
		end
		ctx.Input.setTouch(steer, fire, frame % 300 < 60, frame % 90 < 5, 0)
		h.step(1 / 60)
		cf = P.cframe()
		if cf and ctx.CameraRig.mode() == "fly" then
			flown += 1
			local eye = h.camera.CFrame.Position
			assert(not Collide.blocked(eye, cf.Position), "a wall between camera and plane")
			local d = (eye - cf.Position).Magnitude
			if lastD and P.state == lastState then
				pop = math.max(pop, math.abs(d - lastD))
			end
			lastD, lastState = d, P.state
		else
			lastD = nil
		end
	end
	assert(#h.errors == 0, h.errors[1])
	assert(flown > 60 * 25, "hardly flew")
	assert(corrects <= launches + 2, `the server corrected an honest pilot {corrects - launches} times`) -- the seat's first launch is told before we know our slot
	assert(Planes.rejected < 25 and Weapons.refused < 5, `refused: {Planes.rejected} moves, {Weapons.refused} shots`)
	assert(hits > 0, "a simple pilot never hit anything")
	assert(pop < 4.5, `the camera popped {pop} studs in a frame`)
	print(`fight: {flown // 60} s flown, {hits} hits, {Planes.rejected} moves and {Weapons.refused} shots refused, worst camera step {pop}`)
end
print("client flight ok")
