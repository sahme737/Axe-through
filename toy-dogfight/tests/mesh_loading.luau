--!nocheck
-- How the uploaded meshes come in (MeshKit.loadServer, Config/MeshOrder), with faked asset calls: 20 at a time, half a second each.
-- What the first map needs comes first, nobody waits for one that failed, a picked mission moves its map up, and what was built
-- before its meshes is built again or stays whole. Also: a plane that falls apart has its pieces where the plane has them.
local H = require("../tools/harness")
local kit = require("../tools/harness/soft")
local Uploads = require("./lib/uploads")
local Op = require("./lib/op")

local PLANES = { "sprout", "dart", "bumble", "loop", "comet", "mallard", "talon", "manta", "grizzly", "arrow", "saucer" }
local MAPS = { "House", "ToyStore", "Bathroom", "Museum" }

-- 1. Split against build -----------------------------------------------------------------------------------------------------
local function parts(model, into)
	local out = into or {}
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d ~= model.PrimaryPart and not string.find(d.Name, "^Flame") then -- (flames grow and shrink)
			table.insert(out, d)
		end
	end
	return out
end
local function world(state)
	local h = H.new({ side = "client", quiet = true })
	if state ~= "none" then
		kit(h, nil, if state == "all" then "all" else nil)
	end
	if state ~= "none" and state ~= "soft" then
		local Data, home = h.require("Shared/Config/Models"), h.game:GetService("ReplicatedStorage").ToyMeshes
		for _, id in PLANES do
			local lost = state ~= "partial" -- partial: one mesh of every plane did not come
			for key, info in Data.Meshes do
				if info.set == id and not lost then
					lost = true
				elseif info.set == id and not home:FindFirstChild(key) then
					Data.Ids[key] = "rbxassetid://1"
					local part = h.env.Instance.new("MeshPart")
					part.Name = key
					if info.skin then
						h.env.Instance.new("SurfaceAppearance").Parent = part
					end
					part.Parent = home
				end
			end
		end
	end
	return h, h.require("Shared/PlaneModel"), h.require("Shared/MeshKit")
end
local LOOK = { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = 1 }
local _, plain = world("none")
local moved = 0
for _, state in { "none", "soft", "partial", "all" } do
	local _, PM, MeshKit = world(state)
	local sculpted = 0
	for _, id in PLANES do
		for _, scale in { 1, 0.5 } do
			local at = {} -- where the whole plane has its parts; a baked jet falls apart as the one from parts
			local jet = MeshKit.whole(id) and id ~= "saucer" and table.find(PLANES, id) > 6
			local from = parts((if jet then plain else PM).build(id, LOOK, { scale = scale }))
			for _, d in from do
				table.insert(
					at,
					{ p = d.CFrame.Position, size = d.Size, mesh = d:IsA("MeshPart"), name = d.Name, slot = d:GetAttribute("Slot") }
				)
			end
			for piece, model in PM.split(id, LOOK, { scale = scale }) do
				for _, d in parts(model) do
					local best = math.huge
					for _, one in at do
						if (one.size - d.Size).Magnitude < 1e-3 and (jet or one.mesh == d:IsA("MeshPart")) then
							best = math.min(best, (one.p - d.CFrame.Position).Magnitude)
						end
					end
					assert(best < 2e-3, `{state}: {id} {piece} {d.Name} stands {best} studs away from its place`)
					moved += 1
				end
			end
			sculpted += if MeshKit.whole(id) then 1 else 0
		end
	end
	assert(sculpted == if state == "all" then 2 * #PLANES else 0, `{state}: {sculpted} planes are whole`)
end
print(`split ok: {moved} pieces of {#PLANES} planes where the whole plane has them, with no, soft, some and all meshes`)

-- 2. The lists ---------------------------------------------------------------------------------------------------------------
do
	local h = H.new({ side = "server", quiet = true })
	local Order, Data = h.require("Shared/Config/MeshOrder"), h.require("Shared/Config/Models")
	for _, info in Data.Meshes do
		assert(Order.Rank[info.set], `{info.set} is not in Config/MeshOrder`)
	end
	for _, map in MAPS do -- what a map asks for is what the lists say, no more and no less
		local w = H.new({ side = "server", quiet = true })
		kit(w, function()
			return true
		end, "all")
		local MeshKit = w.require("Shared/MeshKit")
		local real, asked = MeshKit.meshesFor, {}
		w.require("Shared/Layout").use(map)
		MeshKit.meshesFor = function(set)
			asked[set] = true
			return real(set)
		end
		local whole_ = MeshKit.whole
		MeshKit.whole = function(set)
			MeshKit.meshesFor = real
			local yes = whole_(set)
			MeshKit.meshesFor = function(s)
				asked[s] = true
				return real(s)
			end
			return yes
		end
		w.require("Server/Services/HouseBuilder").build()
		local list = Order.map(map)
		for set in asked do
			assert(table.find(list, set), `{map} draws {set}, MeshOrder.Furniture does not say so`)
		end
		for _, set in list do
			assert(set == "soft" or set == "rounds" or asked[set], `{map} never draws {set}`)
		end
	end
end
print("lists ok: every set has its turn, every map names what it draws")

-- 3. The queue ---------------------------------------------------------------------------------------------------------------
local function load(options)
	local h = H.new({ side = "server", quiet = true })
	local log = { asked = {}, now = 0, most = 0 }
	options.every = true
	options.asked = function(key, try)
		log.now += 1
		log.most = math.max(log.most, log.now)
		table.insert(log.asked, { key = key, try = try, at = h.now })
	end
	options.answered = function()
		log.now -= 1
	end
	local Order, Data = h.require("Shared/Config/MeshOrder"), h.require("Shared/Config/Models")
	local began = h.now
	Uploads.load(h, options)
	return h, log, Order, Data, h.require("Shared/MeshKit"), h.game:GetService("ReplicatedStorage"):FindFirstChild("ToyMeshes"), began
end
do -- in order, never more than allowed at a time
	local h, log, Order, Data, MeshKit, home, began = load({ wait = 0.5 })
	local total = 0
	for _ in Data.Meshes do
		total += 1
	end
	assert(home:GetAttribute("Total") == total and home:GetAttribute("Loading") == total)
	assert(MeshKit.waiting(Order.map("House")) and MeshKit.waiting({ "rook" }))
	local first, ready = nil, 0
	MeshKit.onReady(function()
		ready += 1
	end)
	h.step(1 / 60, 60 * 20)
	first = log.asked
	assert(#first == total and log.most == Order.Parallel, `{#first} calls, {log.most} at a time`)
	for i = 2, #first do
		assert(
			Order.Rank[Data.Meshes[first[i - 1].key].set] <= Order.Rank[Data.Meshes[first[i].key].set],
			first[i].key .. " jumped the queue"
		)
	end
	assert(home:GetAttribute("Loading") == 0 and #home:GetChildren() == total)
	assert(MeshKit.waiting({ "rook" }) == nil and MeshKit.whole("rook"))
	print(`  {total} meshes in {string.format("%.1f", first[#first].at + 0.5 - began)} s, {log.most} at a time`)
end
do -- fails once: nobody waits, it comes later and the next build has it; fails always: given up, the count goes down
	local h, log, Order, _, MeshKit, home = load({
		wait = 0.5,
		only = function(key)
			return string.find(key, "^seats_") ~= nil or string.find(key, "^living_") ~= nil or string.find(key, "^soft_box") ~= nil
		end,
		fail = function(key, try)
			return string.find(key, "^seats_") ~= nil and try == 1 or string.find(key, "^living_piano") ~= nil
		end,
	})
	local total = home:GetAttribute("Total")
	local free = nil
	for _ = 1, 60 * 12 do
		h.step(1 / 60)
		if not free and not MeshKit.waiting(Order.map("House")) then
			free = h.now
			assert(not MeshKit.whole("seats") and home:GetAttribute("Loading") > 0, "the failed ones are not tried again")
		end
	end
	assert(free and free - log.asked[1].at < 2, "waits for one that failed")
	assert(MeshKit.whole("seats") and not MeshKit.whole("living"), "the second try")
	assert(home:GetAttribute("Loading") == 0 and home:GetAttribute("Total") == #home:GetChildren() and home:GetAttribute("Total") < total)
end
do -- calls that never answer: their places are given away, the rest arrives
	local h, log, Order, _, MeshKit, home = load({
		wait = function(key)
			return if string.find(key, "^soft_box") then 1e6 else 0.1
		end,
	})
	h.step(1 / 60, 60 * 5)
	assert(log.now == Order.Parallel and not MeshKit.whole("rook"), "more at a time than allowed")
	h.step(1 / 30, 30 * (2 * Order.Patience))
	assert(
		home:GetAttribute("Loading") == 0 and MeshKit.whole("rook") and not MeshKit.waiting({ "soft" }),
		"stuck behind calls that never answer"
	)
end
do -- a picked mission: its map before everything else that has not started
	local h, log, Order, Data, MeshKit = load({ wait = 0.5 })
	h.step(1 / 60, 30)
	local from = #log.asked
	MeshKit.prefer(Order.Bosses.Museum, 0)
	MeshKit.prefer(Order.map("Museum"), -1)
	local need, count = Order.map("Museum"), 0
	for _, info in Data.Meshes do
		count += if table.find(need, info.set) then 1 else 0
	end
	h.step(1 / 60, 60 * (math.ceil(count / Order.Parallel) * 0.5 + 1.5)) -- half a second for every load of them, and for the bosses
	assert(not MeshKit.waiting(need) and MeshKit.whole("bones") and MeshKit.whole("rexy") and MeshKit.waiting({ "keepsake" }))
	local seen = false
	for i = from + Order.Parallel + 1, #log.asked do
		local mine = table.find(need, Data.Meshes[log.asked[i].key].set) ~= nil
		assert(not (mine and seen), "something came between")
		seen = seen or not mine
	end
end
print("queue ok: order, 20 at a time, one failure, no answer, a picked mission")

-- 4. The whole server ----------------------------------------------------------------------------------------------------------
local function boot(options, mode)
	local h = H.new({ side = "server", quiet = true })
	options.boot, options.every = true, true
	Uploads.load(h, options)
	local began, warned = h.now, 0
	h.env.warn = function()
		warned += 1
	end
	h.bootServer(mode)
	local state = h.game:GetService("ReplicatedStorage").MatchState
	for _ = 1, 60 * 40 do
		if state:GetAttribute("Ready") then
			break
		end
		h.step(1 / 60)
	end
	assert(state:GetAttribute("Ready") and #h.errors == 0, h.errors[1] or "the server never got ready")
	return h, h.now - began
end
local function casts(h)
	local n = 0
	for _, d in h.workspace:FindFirstChild("House"):GetDescendants() do
		n += if d:IsA("BasePart") and d.Name == "Cast" then 1 else 0
	end
	return n
end
do
	local h, took = boot({ wait = 0.5 })
	local n = #h.require("Shared/Config/Casts").Maps.House
	assert(took <= 5, `ready only after {took} s`)
	assert(casts(h) == n, `the house has {casts(h)} of {n} casts`)
	print(string.format("  server ready after %.1f s with half a second per mesh, the house complete", took))
	local again, tookBad = boot({
		wait = 0.5,
		fail = function(key)
			return string.find(key, "^kitchen_") ~= nil
		end,
	})
	assert(tookBad <= 5 and casts(again) == 0, `a set that fails: {tookBad} s, {casts(again)} casts over missing furniture`)
	local late, tookLate = boot({ wait = 30 })
	local limit = late.require("Shared/Config/MeshOrder").Start
	assert(tookLate <= limit + 0.3, `slow Roblox: {tookLate} s`)
	print(string.format("  a set fails: %.1f s; no answers at all: %.1f s", tookBad, tookLate))
end
do -- a mission picked while everything still loads: its map stands with all its meshes, or after a short wait with what is there
	for _, wait in { 0.5, 30 } do
		local t = Op.new(5, function(h)
			Uploads.load(h, { wait = wait, every = true, boot = true })
		end)
		local h, state = t.h, t.g.state
		while not state:GetAttribute("Ready") do
			h.step(1 / 60)
		end
		local Order, Config = h.require("Shared/Config/MeshOrder"), h.require("Shared/Config/Ops")
		local ann = t.person("Ann", 101)
		t.run(0.5)
		t.start(ann, "bigbones", 1)
		local from = h.now
		while state:GetAttribute("Map") ~= Config.Operations.bigbones.map do
			h.step(1 / 60)
			assert(h.now - from < Order.Mission + 0.3, "the mission waits for meshes")
		end
		if wait < 1 then
			assert(casts(h) == #h.require("Shared/Config/Casts").Maps.Museum, `the museum has {casts(h)} casts`)
			print(string.format("  a mission picked at once: its map %.1f s later, complete", h.now - from))
		end
		assert(#h.errors == 0, h.errors[1])
	end
end
print("server ok")

-- 5. The block tower keeps its handle -------------------------------------------------------------------------------------------
for _, sets in { "none", "soft", "all" } do
	local h = H.new({ side = "server", quiet = true })
	if sets ~= "none" then
		kit(h, nil, if sets == "all" then "all" else nil)
	end
	h.require("Shared/Layout").use("ToyStore")
	local house = h.require("Server/Services/HouseBuilder").build()
	local tower = house:FindFirstChild("BlockTower", true)
	local blocks = 0
	for _, m in { tower, table.unpack(tower:GetChildren()) } do
		if m:IsA("Model") then
			blocks += 1
			assert(m.PrimaryPart and m.PrimaryPart:IsDescendantOf(house), `{sets}: {m.Name} lost its PrimaryPart`)
		end
	end
	assert(blocks == 23, blocks)
end
print("block tower ok")

-- 6. A train whose meshes come late ------------------------------------------------------------------------------------------------
do
	local h = H.new({ side = "server", quiet = true })
	h.require("Shared/Net")
	h.side = "client"
	h.localPlayer = h.addPlayer("Ann", 101)
	kit(h, function()
		return false
	end):SetAttribute("Loading", 1)
	local new = h.env.Instance.new
	local state = new("Folder")
	state.Name = "MatchState"
	local slots, train = new("Folder"), new("Folder")
	slots.Name, train.Name, slots.Parent, train.Parent = "Slots", "Train", state, state
	state.Parent = h.game:GetService("ReplicatedStorage")
	local R = h.require("Client/Controllers/RemotePlanes")
	local smoke = {}
	local ctx = {
		Quality = {
			level = function()
				return "High"
			end,
			onChange = function() end,
		},
		Pilot = { cframe = function() end },
		Ambience = {
			train = function(engine)
				table.insert(smoke, engine or false)
			end,
		},
	}
	R.init(ctx)
	R.start(ctx)
	h.step(1 / 30, 60)
	local planes = h.workspace:FindFirstChild("Planes")
	local function meshes()
		local n, cars = 0, 0
		for _, name in { "engine", "coach1", "coach2", "prize" } do
			for _, m in planes:GetChildren() do
				if m.Name == name then
					cars += 1
					for _, d in m:GetDescendants() do
						n += if d:IsA("MeshPart") then 1 else 0
					end
				end
			end
		end
		assert(cars == 4, cars .. " cars")
		return n
	end
	assert(meshes() == 0)
	train:SetAttribute("HasPrize", false)
	train:SetAttribute("StartedAt", h.env.workspace:GetServerTimeNow())
	train:SetAttribute("Active", true)
	h.step(1 / 30, 30)
	assert(#smoke == 1 and smoke[1] == planes:FindFirstChild("engine"))
	kit(h, function()
		return false
	end, { "train", "pickups" })
	h.step(1 / 30, 60)
	assert(meshes() == 0 and #smoke == 1, "changed while it runs")
	train:SetAttribute("Active", false)
	h.step(1 / 30, 60)
	local n = meshes()
	assert(n >= 5 and smoke[2] == false, `parked, still from parts: {n} meshes`)
	local engine = planes:FindFirstChild("engine")
	h.step(1 / 30, 60)
	assert(planes:FindFirstChild("engine") == engine, "built again and again")
	train:SetAttribute("StartedAt", h.env.workspace:GetServerTimeNow())
	train:SetAttribute("Active", true)
	h.step(1 / 30, 30)
	assert(smoke[3] == engine)
	for _, d in planes:FindFirstChild("prize"):FindFirstChild("Firework"):GetDescendants() do
		assert(not d:IsA("BasePart") or d.Transparency == 1, "the new wagon shows a prize that is gone")
	end
	assert(#h.errors == 0, h.errors[1])
end
print("late train ok")

-- 7. The house built before its meshes came ----------------------------------------------------------------------------------------
local Game = require("./lib/game")
local function late(mode) -- every mesh takes so long that the first house has none
	local slow = 3.5
	local g = Game.new({
		mode = mode,
		quiet = true,
		seed = 3,
		before = function(h)
			Uploads.load(h, {
				every = true,
				boot = true,
				wait = function()
					return slow
				end,
			})
		end,
	})
	local h = g.h
	while not g.state:GetAttribute("Ready") do
		h.step(1 / 60)
	end
	local names = {}
	for _, d in h.workspace.House:GetDescendants() do
		if d:GetAttribute("Sculpted") then
			names[d.Name] = true
		end
	end
	assert(casts(h) == 0, "the first house was to be a plain one")
	slow = 0.05
	return g, h, h.workspace.House, #h.require("Shared/Config/Casts").Maps.House
end
local function here(h, player, map)
	h.fire(player, "Here", map)
end
local function pass(g, seconds, until_, person)
	for _ = 1, seconds * 30 do
		g.h.step(1 / 30)
		g.drain(person and person.hear)
		if person then
			person.step(1 / 30)
		end
		if until_ and until_() then
			return true
		end
	end
	return until_ == nil
end
do -- in the hangar: not while the map loads on a client or a film plays there; then once, and never again
	local g, h, first, n = late("Hangar")
	local HouseBuilder = h.require("Server/Services/HouseBuilder")
	local ann, ben = h.addPlayer("Ann", 101), h.addPlayer("Ben", 102)
	here(h, ann, "film")
	pass(g, 30)
	assert(HouseBuilder.stale() and h.workspace.House == first, "built under somebody who is still loading, or in a film")
	here(h, ben, "House")
	pass(g, 3)
	assert(h.workspace.House == first, "built in the middle of a film")
	here(h, ann, "House")
	pass(g, 2)
	local second = h.workspace.House
	assert(second ~= first and casts(h) == n and not HouseBuilder.stale(), "the house keeps its plain parts")
	assert(g.state:GetAttribute("MapReady") == true and g.state:GetAttribute("MapParts") == second:GetAttribute("Parts"))
	assert(g.state:GetAttribute("Phase") == "Hangar")
	pass(g, 10)
	assert(h.workspace.House == second, "built again and again")
	g.healthy()
end
do -- robots among themselves: a new match in the new house
	local g, h, first, n = late("Battle")
	local id = g.state:GetAttribute("MatchId")
	assert(pass(g, 30, function()
		return h.workspace.House ~= first
	end))
	assert(casts(h) == n and g.state:GetAttribute("Phase") == "Warmup" and g.state:GetAttribute("MatchId") == id + 1)
	pass(g, 20)
	g.healthy()
end
do -- somebody flies a battle: only behind the results, also when they press FLY AGAIN at once
	local g, h, first, n = late("Battle")
	local Match, Planes = g.ctx.Match, g.ctx.Planes
	local pilot = Game.pilot(g, "Ann", 101, 0.03)
	local ann = pilot.player
	pilot.send("Play")
	pass(g, 1, nil, pilot)
	assert(g.ctx.Slots.humans() == 1, "nobody sits")
	local C = h.require("Shared/Config/Match")
	local changed, over, again = nil, nil, nil
	pass(g, 700, function()
		local phase, now = Match.phase, h.now
		here(h, ann, "House")
		if h.workspace.House ~= first and not changed then
			changed = now
			assert(phase == "Results", "the house changed during " .. phase)
			assert(now - over >= 5, "seen: the hangar does not cover it yet")
			for _, p in Planes.list do
				assert(not p.alive, "somebody flies in it")
			end
			assert(Match.endsAt - h.env.workspace:GetServerTimeNow() >= 3, "the next match begins before a client can have it")
		end
		if phase == "Results" and not over then
			over = now
		elseif over and not again and now - over >= 3 then
			again = true
			h.fire(ann, "Again")
		end
		return over and phase ~= "Results"
	end, pilot)
	assert(changed and casts(h) == n, "never changed")
	assert(h.now - over <= C.Phases.results and Match.phase == "Warmup", "the results took longer")
	pass(g, 2, nil, pilot)
	local flying = 0
	for _, p in Planes.list do
		flying += if p.alive then 1 else 0
	end
	assert(flying == 12, flying .. " planes in the next match")
	print(
		string.format(
			"  a late house: changed %.1f s into the results, the next match %.1f s after that",
			changed - over,
			h.now - 2 - changed
		)
	)
	g.healthy()
end
print("late house ok")

-- 8. The hangar behind the menu -----------------------------------------------------------------------------------------------------
local Env = require("../tools/ui/env")
do
	local h = Env.new({ size = { 1280, 720 } })
	local gate = { hangar = false, plane = false, rest = false }
	local Order = h.require("Shared/Config/MeshOrder")
	local mine = nil
	Uploads.load(h, {
		every = true,
		wait = function(key)
			local set = string.split(key, "_")[1]
			local hangar = table.find({ "soft", "workshop", "stand" }, set) ~= nil
			while not gate[if hangar then "hangar" elseif set == mine or set == tostring(mine) .. "Menu" then "plane" else "rest"] do
				h.env.task.wait(0.1)
			end
			return 0
		end,
		boot = true,
	})
	Order.Parallel = 1000 -- (a gate must not keep the others waiting here)
	local MeshKit = h.require("Shared/MeshKit")
	MeshKit.loadServer()
	h.bootClient()
	h.push()
	h.step(1 / 60, 60)
	mine = h.require("Client/UiKit").myLook(1)
	local Set, Home = h.require("Client/HangarSet"), h.require("Client/Controllers/Home")
	assert(Set.shown() and Home.isOpen())
	local home = h.workspace:FindFirstChild("HangarSet")
	local function meshes(model)
		local n = 0
		for _, d in model:GetChildren() do
			n += if d:IsA("MeshPart") and not string.find(d.Name, "^soft") then 1 else 0
		end
		return n
	end
	local function plane()
		local found = nil
		for _, m in home:GetChildren() do
			if m.Name == mine then
				assert(not found, "two planes at once")
				found = m
			end
		end
		return assert(found, "no plane for a moment")
	end
	local shop, first = home:FindFirstChild("Workshop"), plane()
	assert(meshes(shop) == 0)
	-- every frame has a bench and a plane, and the camera goes on as it was
	local function watch(seconds)
		local last = h.camera.CFrame
		for _ = 1, seconds * 60 do
			h.step(1 / 60)
			assert(#home:GetChildren() > 0 and home:FindFirstChild("Workshop"), "no bench for a moment")
			plane()
			assert(
				(h.camera.CFrame.Position - last.Position).Magnitude < 0.05 and h.camera.CFrame.LookVector:Dot(last.LookVector) > 0.9999,
				"the camera jumps"
			)
			last = h.camera.CFrame
		end
	end
	watch(1)
	gate.hangar = true
	watch(1)
	local folder = h.game:GetService("ReplicatedStorage").ToyMeshes
	assert(folder:GetAttribute("Loading") > 0, "everything is there already")
	-- (the harness does not say what comes into a folder)
	local function told()
		for _, d in folder:GetDescendants() do
			H.sigFor(folder, "DescendantAdded"):Fire(d)
		end
	end
	told()
	watch(0.5)
	local better = home:FindFirstChild("Workshop")
	assert(better ~= shop and meshes(better) >= 21, "the hangar waits for more than its own meshes")
	assert(plane() == first, "the plane was drawn again for nothing")
	local at = first.PrimaryPart.CFrame
	gate.plane = true
	h.step(1 / 60, 15)
	told()
	watch(0.5)
	assert(plane() ~= first and MeshKit.whole(mine), "the plane waits for more than its own meshes")
	assert((plane().PrimaryPart.CFrame.Position - at.Position).Magnitude < 1, "it flies in")
	assert(home:FindFirstChild("Workshop") == better, "the hangar twice")
	-- the rest comes while the menu is shut: nothing is drawn there, no error
	assert(#h.errors == 0, h.errors[1])
end
do -- they come while you fly: the bench changes when the menu opens again
	local h = Env.new({ size = { 1280, 720 } })
	Uploads.load(h, { every = true, wait = 0.05 })
	local Set = h.require("Client/HangarSet")
	Set.show(true)
	h.step(1 / 60, 1)
	Set.show(false)
	local folder = h.game:GetService("ReplicatedStorage").ToyMeshes
	h.step(1 / 60, 60 * 5)
	H.sigFor(folder, "AttributeChanged"):Fire("Loading")
	h.step(1 / 60, 5)
	Set.shot("winner", true)
	Set.show(true)
	local old = h.workspace.HangarSet.Workshop
	Set.show(false)
	Set.shot("home", true)
	Set.show(true)
	assert(h.workspace.HangarSet.Workshop ~= old, "still plain")
	assert(#h.errors == 0, h.errors[1])
end
print("late hangar ok")
