--!nocheck
-- The loading page (src/first, client/Fetch): it goes when the hangar or the first film is really there, never before,
-- and never later than Config.Ui.Loading says. Meshes and preloading are faked: fast, slow, and never.
local H = require("../tools/harness")
local Env = require("../tools/ui/env")
local Uploads = require("./lib/uploads")

-- wait: seconds for one mesh to come to the server; fetch: seconds for one PreloadAsync on this device; queue: things on their way
local function boot(o)
	local h = Env.new({ size = { 844, 390 }, touch = true, profile = o.profile })
	h.queue, h.lists = 0, {}
	function h.C(name)
		return h.require("Client/Controllers/" .. name)
	end
	h.services.ContentProvider = setmetatable({
		PreloadAsync = function(_, list, fn)
			table.insert(h.lists, list)
			for _, d in list do
				assert(d.ClassName ~= "SurfaceAppearance", "Roblox does nothing for a SurfaceAppearance")
			end
			h.env.task.wait(o.fetch)
			for i in if fn then list else {} do
				fn("rbxassetid://" .. i, h.env.Enum.AssetFetchStatus and h.env.Enum.AssetFetchStatus.Failure) -- one that failed counts too
			end
		end,
	}, {
		__index = function(_, key)
			return key == "RequestQueueSize" and h.queue or nil
		end,
	})
	Uploads.load(h, { every = true, wait = o.wait, boot = true })
	h.require("Shared/Config/MeshOrder").Parallel = 1000
	h.loading()
	h.spawn(h.require("Shared/MeshKit").loadServer)
	h.bootClient()
	h.push()
	-- until the page is told to go: the bar only rises, the page stands
	local last, steps = 0, 0
	function h.page(most)
		while not h.gui:GetAttribute("UiReady") do
			h.step(1 / 60)
			steps += 1
			local at = h.gui:GetAttribute("UiProgress")
			assert(at >= last and at <= 1, "the bar goes back")
			last = at
			assert(h.gui:FindFirstChild("Loading"), "the page left too early")
			assert(steps / 60 <= most, `the page still stands after {most} s`)
			if o.each then
				o.each(h, steps / 60)
			end
			if steps % 30 == 0 then -- (the harness does not say what comes into a folder)
				local folder = h.game:GetService("ReplicatedStorage"):FindFirstChild("ToyMeshes")
				for _, d in folder and folder:GetChildren() or {} do
					H.sigFor(folder, "DescendantAdded"):Fire(d)
				end
			end
		end
		return steps / 60
	end
	return h
end
local function clean(h)
	assert(#h.errors == 0, h.errors[1])
end
local function gone(h)
	assert(not h.workspace:FindFirstChild("Warm"), "things hang before the lens")
	h.step(1 / 60, 90)
	assert(not h.gui:FindFirstChild("Loading"), "the page stands")
end
local function menu(h)
	local Set = h.require("Client/HangarSet")
	return Set.shown() and h.C("Home").isOpen() and Set.model() ~= nil
end
-- seconds the camera has been where it is now with the lamps and the light of that place, up to 10 studs of drift; call it every frame
local function watchLight(h)
	local at, since, light = nil, 0, nil
	return function()
		local now = h.camera.CFrame.Position
		local lighting = h.game:GetService("Lighting")
		local set = h.workspace:FindFirstChild("HangarSet")
		local film = lighting:FindFirstChild("FilmGrade") ~= nil
		local lamps = film
		if not film then
			lamps = set ~= nil and set:FindFirstChild("BenchLight", true) ~= nil and set:FindFirstChild("BenchLight", true).Enabled
			lamps = lamps and lighting.ClockTime == 0 and lighting.Brightness == 0
		end
		if not at or not lamps or film ~= light or (now - at).Magnitude > 10 then
			at, since, light = now, h.now, film
		end
		return h.now - since, film
	end
end
-- a skin counts as seen once, and there is one thing for each
local function rack(h)
	local n, names = 0, {}
	local folder = h.workspace:FindFirstChild("Warm")
	for _, d in folder and folder:GetChildren() or {} do
		assert(not names[d.Name], "twice the same picture")
		assert(d:FindFirstChildOfClass("SurfaceAppearance") and not d.CanCollide and not d.CanQuery)
		names[d.Name] = true
		n += 1
	end
	return n
end

-- 1. Everything quick --------------------------------------------------------------------------------------------------------
do
	local most, tips, lit, stood = 0, {}, nil, 0
	local h = boot({
		wait = 0.5,
		fetch = 0.3,
		each = function(h, t)
			lit = lit or watchLight(h)
			stood = lit()
			if t > 0.05 then
				assert((h.camera.CFrame.Position - h.env.Vector3.new(0, 6000, 0)).Magnitude < 80, "the camera is not in the hangar yet")
			end
			most = math.max(most, rack(h))
			tips[h.gui:GetAttribute("UiTip")] = true
		end,
	})
	local Loading = h.require("Shared/Config/Ui").Loading
	assert(Loading.light >= 5 and Loading.longest + Loading.late <= 12)
	local took = h.page(Loading.light + 1)
	assert(stood >= Loading.light - 0.1, `the page goes when the lamps have been on for only {stood} s`)
	assert(menu(h) and h.require("Client/HangarSet").settled(), "a plain hangar behind the page")
	assert(most >= 5, `only {most} pictures were before the lens`)
	assert(#h.lists > 0 and next(tips), "nothing fetched, or no tip")
	gone(h)
	clean(h)
	print(string.format("quick: %.1f s, %d pictures drawn behind the page", took, most))
end

-- 2. A slow phone: the page waits for the fetching, and for pictures still on their way, then goes at once --------------------
do
	local tips, lit = {}, 0
	local h = boot({
		wait = 2,
		fetch = 2.5,
		each = function(h, t)
			h.queue = if t < 5.5 then 7 else 0
			tips[h.gui:GetAttribute("UiTip")] = true
			lit = h.gui:GetAttribute("UiProgress")
		end,
	})
	local took = h.page(9)
	assert(took > 5.5, `gone after {took} s: pictures are still on their way`)
	local n = 0
	for _ in tips do
		n += 1
	end
	assert(n >= 2, "always the same tip")
	assert(menu(h))
	gone(h)
	clean(h)
	print(string.format("slow: %.1f s, %d tips", took, n))
end

-- 3. Never ------------------------------------------------------------------------------------------------------------------------
for name, o in
	{
		["no mesh ever comes"] = { wait = 1e6, fetch = 0.1 },
		["fetching never ends"] = { wait = 0.2, fetch = 1e6 },
		["no profile ever comes"] = { wait = 0.2, fetch = 0.1, profile = Env.profile({ status = "loading" }) },
	}
do
	local h = boot(o)
	local limit = h.require("Shared/Config/Ui").Loading.longest
	local took = h.page(limit + 0.2)
	assert(took > limit - 0.2, `{name}: gone after {took} s`)
	assert(menu(h), name .. ": no menu")
	gone(h)
	clean(h)
	print(string.format("%s: %.1f s", name, took))
end
do -- the queue is never empty: sounds are in it too
	local h = boot({
		wait = 0.2,
		fetch = 0.2,
		each = function(h)
			h.queue = 40
		end,
	})
	local took = h.page(7)
	gone(h)
	clean(h)
	print(string.format("queue never empty: %.1f s", took))
end

-- 4. The very first time: the film, not the menu ------------------------------------------------------------------------------------
local function first(o)
	o.profile = Env.profile({ tutorialDone = false, stats = {}, seen = {}, ops = {}, opsWon = 0, opStars = 0 })
	return boot(o)
end
for name, o in
	{
		quick = { wait = 0.5, fetch = 0.3, least = 5, most = 11.2 },
		slow = { wait = 1.5, fetch = 2, least = 3.5, most = 12.2 },
		["never"] = { wait = 1e6, fetch = 1e6, least = 6, most = 12.2 },
	}
do
	local lit, stood, film = nil, 0, false
	o.each = function(h)
		lit = lit or watchLight(h)
		stood, film = lit()
	end
	local h = first(o)
	local took = h.page(o.most)
	-- at its first picture, in its own light, before anybody sees it
	assert(film and stood >= if name == "quick" then 4.9 else 3, `{name}: the film's place has had light for {stood} s`)
	assert(took >= o.least, `{name}: gone after {took} s`)
	assert(h.C("Cutscene").playing(), name .. ": no film behind the page")
	if name == "quick" then
		local Kit, Order = h.require("Shared/MeshKit"), h.require("Shared/Config/MeshOrder")
		for _, set in Order.Opening do
			assert(Kit.ready({ set }) and #Kit.templates({ set }) > 0, set .. " never comes: the page would wait for nothing")
		end
	end
	local seat = h.camera.CFrame.Position
	-- its clock stands until the page has faded
	local Loading = h.require("Shared/Config/Ui").Loading
	assert(Loading.fade >= 0.5, "the film begins under the page")
	h.step(1 / 60, 20)
	assert((h.camera.CFrame.Position - seat).Magnitude < 0.5, name .. ": the camera moves under the page")
	gone(h)
	h.step(1 / 60, 60 * 4)
	local film = h.gui.Cutscene
	assert(film.Enabled and not h.gui.CutsceneCover.Cover.Visible, name .. ": the curtain stays shut")
	clean(h)
	print(string.format("first flight, %s: %.1f s", name, took))
end

-- They saw the opening and left before their first flight: straight to the film of the first mission, and the page waits for that
for name, o in
	{
		["as it should be"] = { wait = 0.5, fetch = 0.3 },
		["nothing comes"] = { wait = 1e6, fetch = 1e6 },
		["the server says no"] = { wait = 0.5, fetch = 0.3, no = true },
	}
do
	o.profile = Env.profile({ tutorialDone = false, stats = {}, seen = { opening = true }, ops = {}, opsWon = 0, opStars = 0 })
	local lit, stood, film = nil, 0, false
	o.each = function(h)
		h.answer = function(what)
			return if what == "StartOp" and o.no then { ok = false, error = "no" } else nil
		end
		lit = lit or watchLight(h)
		stood, film = lit()
	end
	local h = boot(o)
	local took = h.page(11.2)
	if o.no then
		assert(took >= 5 and took < 8 and stood >= 4.9 and h.C("Home").isOpen() and not h.C("Cutscene").playing(), name)
	else
		assert(film and stood >= if name == "nothing comes" then 3 else 4.9, `{name}: the film's place has had light for {stood} s`)
		assert(h.C("Cutscene").playing() and h.C("Home").flying(), name)
	end
	gone(h)
	clean(h)
	print(string.format("opening seen before, %s: %.1f s", name, took))
end

-- A fault in the hangar behind the page keeps nobody from the game
do
	local h = Env.new({ size = { 844, 390 }, touch = true })
	Uploads.load(h, { every = true, wait = 0.1, boot = true })
	local Set = h.require("Client/HangarSet")
	local real, broke = Set.show, false
	Set.show = function(on, early)
		if early then
			broke = true
			error("broken")
		end
		return real(on, early)
	end
	h.loading()
	h.bootClient()
	h.push()
	h.step(1 / 60, 60 * 12)
	assert(broke and h.gui:GetAttribute("UiReady") and h.require("Client/Controllers/Home").isOpen(), "stuck")
	gone(h)
	clean(h)
end

-- 5. Somebody whose seat is waiting is not kept -----------------------------------------------------------------------------------------
do
	local told = false
	local h = boot({
		wait = 1e6,
		fetch = 1e6,
		each = function(h, t)
			if t > 1 and not told then
				told = true
				h.sit(true)
				h.receive("Game", "Arrived", {})
			end
		end,
	})
	local took = h.page(1.5)
	gone(h)
	clean(h)
	print(string.format("arrived with a seat: %.1f s", took))
end

-- 6. The name: letters until the picture LOGO has really come, in the same place, so nothing moves ---------------------------------------
for name, o in
	{
		["no id"] = { there = true },
		["it fails"] = { id = "rbxassetid://1", there = false },
		["it comes"] = { id = "rbxassetid://1", there = true, picture = true },
	}
do
	for _, size in { { 1280, 720 }, { 844, 390 }, { 568, 320 }, { 390, 844 } } do
		local h = Env.new({ size = size, touch = true })
		h.pictures(o.there)
		h.gui:SetAttribute("UiReady", nil)
		h.loading(o.id or "")
		h.step(1 / 60, 40)
		local page = h.gui.Loading
		local title = page:FindFirstChild("Title", true)
		local letters = {}
		for _, d in title:GetChildren() do
			if d:IsA("TextLabel") then
				table.insert(letters, d.Text)
				assert((d.TextTransparency == 1) == (o.picture == true), name .. ": letters and picture at once, or neither")
			end
		end
		assert(table.concat(letters, " ") == "POCKET AIR FORCE")
		assert((title.Logo.ImageTransparency == 0) == (o.picture == true), name)
		assert(title.Logo.Size == h.env.UDim2.fromScale(1, 1), "the picture has the place of the letters")
		local box, scale = title.Parent, title.Parent:FindFirstChildOfClass("UIScale").Scale
		assert(box.Size.X.Offset * scale <= size[1] and box.Size.Y.Offset * scale <= size[2], `{name}: too big for {size[1]}x{size[2]}`)
		clean(h)
	end
end
-- 7. A server that takes long: the page stands with bar and tips, and its seconds begin when there is a world ------------------------------
do
	local h = Env.new({ size = { 844, 390 }, touch = true })
	Uploads.load(h, { every = true, wait = 1e6, boot = true })
	h.track(h.state)
	h.state:SetAttribute("Ready", nil)
	h.loading()
	h.spawn(h.require("Shared/MeshKit").loadServer)
	h.bootClient()
	h.step(1 / 60, 60 * 13)
	assert(h.gui:FindFirstChild("Loading") and not h.gui:GetAttribute("UiReady"), "the page left to an empty world")
	assert(h.gui:GetAttribute("UiTip") and h.gui:GetAttribute("UiProgress") > 0, "nothing on the page")
	-- meanwhile Roblox lights the hangar: the camera and the lamps are there; the light of the air still is the map's
	assert(h.require("Client/HangarSet").stood() > 12 and h.camera.CFrame.Position.Y > 5900, "the light waits for the server")
	h.state:SetAttribute("Ready", true)
	h.push()
	h.step(1 / 60, 60 * 9)
	assert(not h.gui:GetAttribute("UiReady"), "its seconds began before the world was there")
	h.step(1 / 60, 60 * 3)
	assert(h.gui:GetAttribute("UiReady") and h.require("Client/Controllers/Home").isOpen())
	gone(h)
	clean(h)
end
do -- it never comes: the page's own 25 seconds
	local h = Env.new({ size = { 844, 390 }, touch = true })
	Uploads.load(h, { every = true, wait = 0.1, boot = true })
	h.track(h.state)
	h.state:SetAttribute("Ready", nil)
	h.loading()
	h.spawn(h.require("Shared/MeshKit").loadServer)
	h.bootClient()
	h.step(1 / 60, 60 * 24)
	assert(h.gui:FindFirstChild("Loading"))
	h.step(1 / 60, 60 * 2)
	gone(h) -- and nothing hangs before the lens
	clean(h)
end

-- 8. Who this is comes after the page: a new player still sees the film first, unless something has begun ---------------------------------------
for _, case in { "menu", "shop", "flying", "veteran" } do
	local h = Env.new({ size = { 844, 390 }, touch = true, profile = Env.profile({ status = "loading" }) })
	local function C(name)
		return h.require("Client/Controllers/" .. name)
	end
	h.loading()
	h.bootClient()
	h.push()
	h.step(1 / 60, 60 * 12)
	assert(h.gui:GetAttribute("UiReady") and C("Home").isOpen() and not C("Cutscene").playing())
	if case == "shop" then
		C("Hangar").open("planes")
	elseif case == "flying" then
		C("Home").play()
		h.step(1 / 60, 10)
		assert(C("Home").flying())
	end
	local film = false
	local opening = C("Cutscene").opening
	C("Cutscene").opening = function(...)
		film = true
		return opening(...)
	end
	h.push(
		if case == "veteran"
			then { status = "ready" }
			else { status = "ready", tutorialDone = false, stats = {}, seen = {}, ops = {}, opsWon = 0, opStars = 0 }
	)
	h.step(1 / 60, 60)
	assert(film == (case == "menu"), case .. ": film " .. tostring(film))
	if case == "shop" then
		h.click(h.find("Hangar", "Back"))
		h.step(1 / 60, 60)
		assert(film, "never the film")
	end
	clean(h)
end
print("loading ok")
