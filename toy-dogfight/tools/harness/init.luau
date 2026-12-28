--!nocheck
-- Runs the real game source headlessly in lune, with real CFrame/Vector3/Instance types and a virtual clock.
--
--   local H = require("../tools/harness")
--   local h = H.new({ side = "server" })          -- "server" | "client" | "shared"
--   local Flight = h.require("Shared/Flight")      -- or "Server/Services/Match", "Client/Controllers/Pilot"
--   h.bootServer()                                 -- runs src/server/init.server.luau for real
--   h.step(1/60, 600)                              -- advance virtual time: scheduler, Heartbeat, Stepped, RenderStepped
--   local p = h.addPlayer("Ann", 101)              -- fires PlayerAdded; h.fire(p, "Play") sends a remote as p
--   h.sent                                         -- list of {name, to = player|"all", args} the server sent
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local H = {}
local current -- the live harness; method hooks are global in lune, so one at a time

local function signal()
	local s = { list = {} }
	function s:Connect(fn)
		local c = { Connected = true, fn = fn }
		function c:Disconnect()
			c.Connected = false
			local i = table.find(s.list, c)
			if i then
				table.remove(s.list, i)
			end
		end
		c.disconnect = c.Disconnect
		table.insert(s.list, c)
		return c
	end
	function s:Once(fn)
		local c
		c = s:Connect(function(...)
			c:Disconnect()
			fn(...)
		end)
		return c
	end
	function s:Wait()
		local co = coroutine.running()
		s:Once(function(...)
			current.resume(co, ...)
		end)
		return coroutine.yield()
	end
	s.ConnectParallel = s.Connect
	function s:Fire(...)
		for _, c in table.clone(s.list) do
			if c.Connected then
				current.spawn(c.fn, ...)
			end
		end
	end
	return s
end
H.signal = signal

-- Per-instance signal store
local store = setmetatable({}, { __mode = "k" })
local ids = {} -- lune userdata are not identity-stable as keys; key by a hidden attribute
local nextId = 0
local function keyOf(inst)
	local ok, id = pcall(function()
		return inst:GetAttribute("__hid")
	end)
	if ok and id then
		return id
	end
	nextId += 1
	inst:SetAttribute("__hid", nextId)
	return nextId
end
local function sigFor(inst, name)
	local k = keyOf(inst)
	ids[k] = ids[k] or {}
	ids[k][name] = ids[k][name] or signal()
	return ids[k][name]
end
H.sigFor = sigFor

local hooked = false
local function hook()
	if hooked then
		return
	end
	hooked = true
	local function prop(class, name, get, set)
		local ok, err = pcall(roblox.implementProperty, class, name, get, set)
		if not ok then
			print("harness: property", class, name, err)
		end
	end
	local function method(class, name, fn)
		local ok, err = pcall(roblox.implementMethod, class, name, fn)
		if not ok then
			print("harness: method", class, name, err)
		end
	end
	local function sig(class, name)
		prop(class, name, function(self)
			return sigFor(self, name)
		end)
	end
	for _, n in { "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving", "Destroying", "AncestryChanged", "Changed", "AttributeChanged" } do
		sig("Instance", n)
	end
	method("Instance", "GetAttributeChangedSignal", function(self, name)
		return sigFor(self, "attr:" .. name)
	end)
	method("Instance", "GetPropertyChangedSignal", function(self, name)
		return sigFor(self, "prop:" .. name)
	end)
	method("Instance", "WaitForChild", function(self, name)
		local found = self:FindFirstChild(name)
		assert(found, "WaitForChild would hang: " .. self.Name .. "." .. name)
		return found
	end)
	method("Instance", "GetDebugId", function(self)
		return tostring(keyOf(self))
	end)
	for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
		sig(class, "OnServerEvent")
		sig(class, "OnClientEvent")
		method(class, "FireClient", function(self, player, ...)
			table.insert(current.sent, { name = self.Name, to = player, args = table.pack(...) })
		end)
		method(class, "FireAllClients", function(self, ...)
			table.insert(current.sent, { name = self.Name, to = "all", args = table.pack(...) })
		end)
		method(class, "FireServer", function(self, ...)
			table.insert(current.sent, { name = self.Name, to = "server", args = table.pack(...) })
		end)
	end
	local fns = {}
	prop("RemoteFunction", "OnServerInvoke", function(self)
		return fns[keyOf(self)]
	end, function(self, fn)
		fns[keyOf(self)] = fn
	end)
	method("RemoteFunction", "InvokeServer", function(self, ...)
		return current.onInvoke and current.onInvoke(self.Name, ...) or nil
	end)
	H._invoke = function(remote, player, ...)
		return fns[keyOf(remote)](player, ...)
	end
	sig("Players", "PlayerAdded")
	sig("Players", "PlayerRemoving")
	prop("Players", "LocalPlayer", function()
		return current.localPlayer
	end)
	method("Players", "GetPlayers", function()
		return table.clone(current.players)
	end)
	method("Players", "GetPlayerByUserId", function(_, id)
		for _, p in current.players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end)
	for _, n in { "Heartbeat", "Stepped", "RenderStepped", "PreRender", "PreSimulation", "PostSimulation", "PreAnimation" } do
		sig("RunService", n)
	end
	method("RunService", "IsServer", function()
		return current.side ~= "client"
	end)
	method("RunService", "IsClient", function()
		return current.side == "client"
	end)
	method("RunService", "IsStudio", function()
		return current.studio
	end)
	method("RunService", "IsRunning", function()
		return true
	end)
	method("RunService", "BindToRenderStep", function(_, name, priority, fn)
		current.renderSteps[name] = { priority = priority, fn = fn }
	end)
	method("RunService", "UnbindFromRenderStep", function(_, name)
		current.renderSteps[name] = nil
	end)
	method("Workspace", "GetServerTimeNow", function()
		return current.epoch + current.now
	end)
	prop("Workspace", "CurrentCamera", function()
		return current.camera
	end)
	method("WorldRoot", "Raycast", function(_, origin, delta, params)
		return current.cast(origin, delta, 0, params)
	end)
	method("WorldRoot", "Spherecast", function(_, origin, radius, delta, params)
		return current.cast(origin, delta, radius, params)
	end)
	method("DataModel", "BindToClose", function(_, fn)
		table.insert(current.closers, fn)
	end)
end

-- Ray (or fat ray) against every CanQuery part under the filter roots. Boxes only: balls and
-- cylinders use their box, close enough for tests. A spherecast grows the box by the radius.
local function boxHit(cf, half, origin, delta)
	local o = cf:PointToObjectSpace(origin)
	local d = cf:VectorToObjectSpace(delta)
	local t0, t1, axis, sign = 0, 1, nil, 0
	for _, a in { "X", "Y", "Z" } do
		local oo, dd, h = o[a], d[a], half[a]
		if math.abs(dd) < 1e-9 then
			if math.abs(oo) > h then
				return nil
			end
		else
			local n, f = (-h - oo) / dd, (h - oo) / dd
			local s = -1
			if n > f then
				n, f = f, n
				s = 1
			end
			if n > t0 then
				t0, axis, sign = n, a, s
			end
			t1 = math.min(t1, f)
			if t0 > t1 then
				return nil
			end
		end
	end
	if not axis then
		return nil -- started inside, like Roblox: ignored
	end
	local n = Vector3.new(axis == "X" and sign or 0, axis == "Y" and sign or 0, axis == "Z" and sign or 0)
	return t0, cf:VectorToWorldSpace(n)
end

function H.new(options)
	options = options or {}
	hook()
	local h = {
		side = options.side or "server",
		studio = options.studio or false,
		now = 0,
		epoch = 1000000,
		sent = {},
		players = {},
		renderSteps = {},
		closers = {},
		errors = {},
		datastores = {},
	}
	current = h

	-- scheduler ------------------------------------------------------------
	local waiting = {}
	local function report(co, ok, err)
		if not ok then
			local msg = tostring(err) .. "\n" .. debug.traceback(co)
			table.insert(h.errors, msg)
			if not options.quiet then
				print("ERROR in game thread: " .. msg)
			end
		end
	end
	function h.resume(co, ...)
		if coroutine.status(co) == "suspended" then
			report(co, coroutine.resume(co, ...))
		end
	end
	function h.spawn(fn, ...)
		local co = type(fn) == "thread" and fn or coroutine.create(fn)
		h.resume(co, ...)
		return co
	end
	local seq = 0
	local function at(t, co, ...)
		seq += 1
		table.insert(waiting, { t = t, seq = seq, co = co, args = table.pack(...), from = h.now })
	end
	local task = {}
	task.spawn = h.spawn
	function task.defer(fn, ...)
		local co = type(fn) == "thread" and fn or coroutine.create(fn)
		at(h.now, co, ...)
		return co
	end
	function task.delay(t, fn, ...)
		local co = type(fn) == "thread" and fn or coroutine.create(fn)
		at(h.now + (t or 0), co, ...)
		return co
	end
	function task.wait(t)
		local start = h.now
		at(h.now + math.max(t or 0, 1 / 240), coroutine.running())
		coroutine.yield()
		return h.now - start
	end
	function task.cancel(co)
		for i = #waiting, 1, -1 do
			if waiting[i].co == co then
				table.remove(waiting, i)
			end
		end
		if coroutine.status(co) == "suspended" then
			pcall(coroutine.close, co)
		end
	end
	function task.synchronize() end
	function task.desynchronize() end
	local function runDue()
		while true do
			local best
			for i, w in waiting do
				if w.t <= h.now + 1e-9 and (not best or w.t < waiting[best].t or (w.t == waiting[best].t and w.seq < waiting[best].seq)) then
					best = i
				end
			end
			if not best then
				return
			end
			local w = table.remove(waiting, best)
			h.resume(w.co, table.unpack(w.args, 1, w.args.n))
		end
	end

	-- tree -----------------------------------------------------------------
	local game = Instance.new("DataModel")
	h.game = game
	local function service(name)
		return game:GetService(name)
	end
	local workspace = service("Workspace")
	h.workspace = workspace
	h.camera = Instance.new("Camera")
	h.camera.Name = "Camera"
	h.camera.Parent = workspace
	local sources = {}
	local function mount(dir, name, parent, asModule)
		local children, init = {}, nil
		for _, entry in fs.readDir(dir) do
			if entry == "init.luau" then
				init = { "ModuleScript", entry }
			elseif entry == "init.server.luau" then
				init = { "Script", entry }
			elseif entry == "init.client.luau" then
				init = { "LocalScript", entry }
			else
				table.insert(children, entry)
			end
		end
		local node = Instance.new(init and init[1] or "Folder")
		node.Name = name
		node.Parent = parent
		if init then
			sources[keyOf(node)] = { path = dir .. "/" .. init[2] }
		end
		for _, entry in children do
			local path = dir .. "/" .. entry
			if fs.isDir(path) then
				mount(path, entry, node)
			elseif string.sub(entry, -5) == ".luau" then
				local base = string.gsub(entry, "%.luau$", "")
				local class = "ModuleScript"
				if string.find(base, "%.client$") then
					class, base = "LocalScript", string.gsub(base, "%.client$", "")
				elseif string.find(base, "%.server$") then
					class, base = "Script", string.gsub(base, "%.server$", "")
				end
				local m = Instance.new(class)
				m.Name = base
				m.Parent = node
				sources[keyOf(m)] = { path = path }
			end
		end
		return node
	end
	local root = options.src or "src"
	local shared = mount(root .. "/shared", "Shared", service("ReplicatedStorage"))
	local server = mount(root .. "/server", "Server", service("ServerScriptService"))
	local client = mount(root .. "/client", "Client", service("ReplicatedFirst"))
	h.nodes = { Shared = shared, Server = server, Client = client }

	-- fake services lune has no behaviour for ---------------------------------
	local function memoryStore(name)
		h.datastores[name] = h.datastores[name] or {}
		local data = h.datastores[name]
		local s = {}
		local function guard()
			if h.failStores then
				error("DataStore down (test)")
			end
		end
		function s:GetAsync(key)
			guard()
			return data[key]
		end
		function s:SetAsync(key, value)
			guard()
			data[key] = value
		end
		function s:UpdateAsync(key, fn)
			guard()
			local new = fn(data[key])
			if new ~= nil then
				data[key] = new
			end
			return new
		end
		function s:RemoveAsync(key)
			guard()
			data[key] = nil
		end
		function s:IncrementAsync(key, n)
			guard()
			data[key] = (data[key] or 0) + (n or 1)
			return data[key]
		end
		return s
	end
	-- A permissive stub: any method returns nil, any signal is a real signal.
	local function stub(name, overrides)
		local signals = {}
		return setmetatable(overrides or {}, {
			__index = function(_, k)
				if type(k) == "string" and (string.find(k, "Changed$") or string.find(k, "Began$") or string.find(k, "Ended$") or string.find(k, "Finished$") or string.find(k, "Connected$") or string.find(k, "Disconnected$") or string.find(k, "Pan$") or string.find(k, "Tap$") or string.find(k, "InWorld$")) then
					signals[k] = signals[k] or signal()
					return signals[k]
				end
				return function() end
			end,
			__tostring = function()
				return name
			end,
		})
	end
	h.stub = stub
	h.services = {
		DataStoreService = {
			GetDataStore = function(_, name)
				return memoryStore(name)
			end,
			GetOrderedDataStore = function(_, name)
				return memoryStore(name)
			end,
			GetRequestBudgetForRequestType = function()
				return 100
			end,
		},
		HttpService = {
			GenerateGUID = function()
				seq += 1
				return "guid-" .. seq
			end,
			JSONEncode = function(_, v)
				return require("@lune/serde").encode("json", v)
			end,
			JSONDecode = function(_, v)
				return require("@lune/serde").decode("json", v)
			end,
		},
		MarketplaceService = stub("MarketplaceService", {
			UserOwnsGamePassAsync = function()
				return false
			end,
		}),
		AnalyticsService = stub("AnalyticsService"),
		BadgeService = stub("BadgeService", { UserHasBadgeAsync = function() return false end }),
		TweenService = stub("TweenService", {
			Create = function(_, inst, _, goal)
				local done = signal()
				return { Completed = done, Play = function()
					for k, v in goal do
						inst[k] = v
					end
					done:Fire()
				end, Cancel = function() end, Destroy = function() end }
			end,
		}),
		Debris = { AddItem = function(_, inst, t)
			task.delay(t or 10, function()
				inst:Destroy()
			end)
		end },
		UserInputService = stub("UserInputService", { TouchEnabled = options.touch or false, KeyboardEnabled = true, MouseEnabled = true, GamepadEnabled = false,
			IsKeyDown = function() return false end, GetMouseLocation = function() return roblox.Vector2.new(640, 360) end,
			GetMouseDelta = function() return roblox.Vector2.zero end, IsMouseButtonPressed = function() return false end, GetGamepadState = function() return {} end, GetConnectedGamepads = function() return {} end }),
		ContextActionService = stub("ContextActionService"),
		GuiService = stub("GuiService", { GetGuiInset = function() return roblox.Vector2.zero, roblox.Vector2.zero end, IsTenFootInterface = function() return false end }),
		ContentProvider = stub("ContentProvider"),
		PolicyService = stub("PolicyService", { GetPolicyInfoForPlayerAsync = function() return { ArePaidRandomItemsRestricted = false, AllowedExternalLinkReferences = {} } end }),
		SocialService = stub("SocialService"),
		TextService = stub("TextService"),
		HapticService = stub("HapticService"),
		TeleportService = stub("TeleportService"),
	}
	local proxyGame = setmetatable({
		GetService = function(_, name)
			return h.services[name] or service(name)
		end,
		BindToClose = function(_, fn)
			table.insert(h.closers, fn)
		end,
		IsLoaded = function() return true end,
		Loaded = signal(),
		JobId = "test-job",
		PlaceId = 0,
		PrivateServerId = "",
		PrivateServerOwnerId = 0,
	}, {
		__index = function(_, k)
			local v = game[k]
			return v
		end,
	})

	-- collision --------------------------------------------------------------
	local cache
	function h.dirtyWorld()
		cache = nil
	end
	local function parts(root)
		if cache and cache.root == root then
			return cache.grid, cache.list
		end
		local list = {}
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and d.CanQuery then
				local cf, half = d.CFrame, d.Size / 2
				local r, u, l = cf.RightVector * half.X, cf.UpVector * half.Y, cf.LookVector * half.Z
				local e = Vector3.new(math.abs(r.X) + math.abs(u.X) + math.abs(l.X), math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y), math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z))
				table.insert(list, { cf = cf, half = half, lo = cf.Position - e, hi = cf.Position + e, inst = d })
			end
		end
		cache = { root = root, list = list }
		return nil, list
	end
	function h.cast(origin, delta, radius, params)
		local target = workspace:FindFirstChild("House")
		if params and params.FilterDescendantsInstances and params.FilterType and params.FilterType.Name == "Include" then
			target = params.FilterDescendantsInstances[1]
		end
		if not target then
			return nil
		end
		local _, list = parts(target)
		local a, b = origin, origin + delta
		local lx, hx = math.min(a.X, b.X) - radius, math.max(a.X, b.X) + radius
		local ly, hy = math.min(a.Y, b.Y) - radius, math.max(a.Y, b.Y) + radius
		local lz, hz = math.min(a.Z, b.Z) - radius, math.max(a.Z, b.Z) + radius
		local bestT, bestN, bestP
		local grow = Vector3.new(radius, radius, radius)
		for _, p in list do
			local lo, hi = p.lo, p.hi
			if lo.X <= hx and hi.X >= lx and lo.Y <= hy and hi.Y >= ly and lo.Z <= hz and hi.Z >= lz then
				local t, n = boxHit(p.cf, p.half + grow, origin, delta)
				if t and (not bestT or t < bestT) then
					bestT, bestN, bestP = t, n, p.inst
				end
			end
		end
		if not bestT then
			return nil
		end
		return { Position = origin + delta * bestT - bestN * radius, Normal = bestN, Instance = bestP, Distance = delta.Magnitude * bestT, Material = bestP.Material }
	end

	-- environment --------------------------------------------------------------
	local loaded = {}
	local env
	local attrHooked = setmetatable({}, { __mode = "k" })
	local function load(inst)
		local k = keyOf(inst)
		if loaded[k] then
			assert(loaded[k].done, "circular require of " .. sources[k].path)
			return loaded[k].value
		end
		local src = assert(sources[k], "no source for " .. inst:GetFullName())
		loaded[k] = {}
		local moduleEnv = setmetatable({ script = inst }, { __index = env })
		local bytecode = luau.compile(fs.readFile(src.path), { optimizationLevel = 1, debugLevel = 2 })
		local fn = luau.load(bytecode, { debugName = src.path, environment = moduleEnv, injectGlobals = false })
		loaded[k].value = fn()
		loaded[k].done = true
		return loaded[k].value
	end
	h.load = load
	env = {
		game = proxyGame, workspace = workspace, task = task, require = load,
		wait = task.wait, spawn = task.spawn, delay = task.delay,
		print = options.quiet and function() end or print, warn = function(...)
			h.warnings = h.warnings or {}
			table.insert(h.warnings, table.concat({ ... }, " "))
			if not options.quiet then
				print("WARN", ...)
			end
		end,
		time = function() return h.now end, tick = function() return h.epoch + h.now end, elapsedTime = function() return h.now end,
		os = setmetatable({ clock = function() return h.now end, time = function(t) return t and os.time(t) or math.floor(h.epoch + h.now) end }, { __index = os }),
		typeof = roblox.typeof or typeof, shared = {}, _G = {},
		assert = assert, error = error, pcall = pcall, xpcall = xpcall, select = select, tonumber = tonumber, tostring = tostring, type = type,
		pairs = pairs, ipairs = ipairs, next = next, unpack = unpack, rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen,
		setmetatable = setmetatable, getmetatable = getmetatable, newproxy = newproxy,
		math = math, string = string, table = table, coroutine = coroutine, utf8 = utf8, bit32 = bit32, buffer = buffer, debug = debug, vector = vector,
		TweenInfo = { new = function(...) return { ... } end },
		RaycastParams = { new = function() return { FilterDescendantsInstances = {}, AddToFilter = function() end } end },
		OverlapParams = { new = function() return { FilterDescendantsInstances = {} } end },
		Random = { new = function(seed)
			local state = (seed or 12345) % 2147483647
			if state <= 0 then state = 1 end
			local function nxt()
				state = (state * 48271) % 2147483647
				return state / 2147483647
			end
			local r = {}
			function r:NextNumber(a, b) local v = nxt() return a and a + (b - a) * v or v end
			function r:NextInteger(a, b) return math.min(b, math.floor(a + (b - a + 1) * nxt())) end
			function r:NextUnitVector() local v = Vector3.new(nxt() - 0.5, nxt() - 0.5, nxt() - 0.5) return v.Magnitude > 0.001 and v.Unit or Vector3.yAxis end
			function r:Shuffle(t) for i = #t, 2, -1 do local j = r:NextInteger(1, i) t[i], t[j] = t[j], t[i] end end
			function r:Clone() return env.Random.new(state) end
			return r
		end },
	}
	for k, v in roblox do
		if type(v) == "table" or typeof(v) == "Enums" then
			env[k] = v
		end
	end
	env.Enum = roblox.Enum
	h.env = env

	-- "Shared/Flight", "Server/Services/Match", "Client/Controllers/Hud"
	function h.require(path)
		local node
		for part in string.gmatch(path, "[^/]+") do
			node = node and assert(node:FindFirstChild(part), "no " .. path) or h.nodes[part]
		end
		return load(node)
	end

	-- attribute-changed signals: diffed each frame -----------------------------
	local watched = {}
	local function pumpAttributes()
		for k, sigs in ids do
			local inst = h.watch and h.watch[k]
			if inst then
				local old, new = watched[k] or {}, inst:GetAttributes()
				watched[k] = new
				for name, v in new do
					if old[name] ~= v and name ~= "__hid" then
						if sigs["attr:" .. name] then sigs["attr:" .. name]:Fire() end
						if sigs.AttributeChanged then sigs.AttributeChanged:Fire(name) end
					end
				end
			end
		end
	end
	function h.track(rootInst) -- make attribute signals work under rootInst
		h.watch = h.watch or {}
		for _, d in rootInst:GetDescendants() do
			h.watch[keyOf(d)] = d
			watched[keyOf(d)] = d:GetAttributes()
		end
		h.watch[keyOf(rootInst)] = rootInst
		watched[keyOf(rootInst)] = rootInst:GetAttributes()
	end

	function h.step(dt, count)
		local rs = service("RunService")
		for _ = 1, count or 1 do
			h.now += dt
			runDue()
			pumpAttributes()
			sigFor(rs, "PreSimulation"):Fire(dt)
			sigFor(rs, "Stepped"):Fire(h.now, dt)
			if h.side == "client" then
				local list = {}
				for _, r in h.renderSteps do
					table.insert(list, r)
				end
				table.sort(list, function(a, b) return a.priority < b.priority end)
				for _, r in list do
					h.spawn(r.fn, dt)
				end
				sigFor(rs, "RenderStepped"):Fire(dt)
				sigFor(rs, "PreRender"):Fire(dt)
			end
			sigFor(rs, "Heartbeat"):Fire(dt)
			sigFor(rs, "PostSimulation"):Fire(dt)
			if h.onStep then
				h.onStep(dt)
			end
		end
	end

	function h.bootServer()
		h.spawn(function()
			load(server)
		end)
		assert(#h.errors == 0, "server failed to start:\n" .. (h.errors[1] or ""))
	end
	function h.bootClient()
		h.spawn(function()
			load(client)
		end)
		assert(#h.errors == 0, "client failed to start:\n" .. (h.errors[1] or ""))
	end

	local Players = service("Players")
	function h.addPlayer(name, userId)
		local p = setmetatable({
			Name = name, DisplayName = name, UserId = userId, Parent = Players, ClassName = "Player", MembershipType = roblox.Enum.MembershipType.None,
			AccountAge = 100, LocaleId = "en-us", attrs = {}, sigs = {},
		}, { __index = {
			Kick = function(self, m) self.kicked = m or true h.removePlayer(self) end,
			GetAttribute = function(self, k) return self.attrs[k] end,
			SetAttribute = function(self, k, v) self.attrs[k] = v end,
			GetAttributeChangedSignal = function(self, k) self.sigs[k] = self.sigs[k] or signal() return self.sigs[k] end,
			IsA = function(_, c) return c == "Player" or c == "Instance" end,
			IsFriendsWith = function() return false end, IsFriendsWithAsync = function() return false end, IsInGroup = function() return false end, IsInGroupAsync = function() return false end,
			GetJoinData = function() return {} end, GetNetworkPing = function() return 0.05 end,
			FindFirstChild = function() return nil end, GetFullName = function(self) return "Players." .. self.Name end,
			WaitForChild = function(self, k) self.gui = self.gui or (function() local f = Instance.new("Folder") f.Name = k f.Parent = service("StarterGui") return f end)() return self.gui end,
			GetMouse = function() return { X = 640, Y = 360 } end,
		} })
		table.insert(h.players, p)
		sigFor(Players, "PlayerAdded"):Fire(p)
		return p
	end
	function h.removePlayer(p)
		sigFor(Players, "PlayerRemoving"):Fire(p)
		local i = table.find(h.players, p)
		if i then
			table.remove(h.players, i)
		end
		p.Parent = nil
	end
	local function remote(name)
		return service("ReplicatedStorage"):FindFirstChild("Remotes"):FindFirstChild(name)
	end
	function h.fire(player, name, ...) -- a client sends to the server
		sigFor(remote(name), "OnServerEvent"):Fire(player, ...)
	end
	function h.receive(name, ...) -- the server sends to this client
		sigFor(remote(name), "OnClientEvent"):Fire(...)
	end
	function h.invoke(player, name, ...)
		local result
		local args = table.pack(...)
		h.spawn(function()
			result = table.pack(H._invoke(remote(name), player, table.unpack(args, 1, args.n)))
		end)
		return result and table.unpack(result, 1, result.n)
	end
	return h
end

return H
