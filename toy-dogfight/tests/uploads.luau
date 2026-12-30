--!nocheck
-- Uploaded meshes with made-up ids, before the real ones exist: tools/paste_ids.py writes all of them, some, none; then the
-- game with everything loaded, nothing, half, or a piece that fails. A real jet is whole or not there at all.
local H = require("../tools/harness")
local Uploads = require("./lib/uploads")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

-- 1. The script, in a copy of the project ------------------------------------------------------------------------------
local dir = "build/ids_test"
if fs.isDir(dir) then
	fs.removeDir(dir)
end
for _, d in { "build", dir, dir .. "/assets", dir .. "/src", dir .. "/src/shared", dir .. "/src/shared/Config", dir .. "/src/first" } do
	if not fs.isDir(d) then
		fs.writeDir(d)
	end
end
local MODELS, THEME, FIRST = "src/shared/Config/Models.luau", "src/shared/Config/Theme.luau", "src/first/Loading.client.luau"
for _, f in { MODELS, THEME, FIRST, "assets/ids.json" } do
	fs.writeFile(`{dir}/{f}`, fs.readFile(f))
end
if fs.isDir("src/shared/Skins") then -- the real ids are in
	fs.copy("src/shared/Skins", dir .. "/src/shared/Skins")
end
local function paste(...)
	local r = process.exec("python3", { "tools/paste_ids.py", "--root", dir, ... })
	return r.ok, r.stdout .. r.stderr
end
local function read(f)
	return fs.readFile(`{dir}/{f}`)
end
local ok, said = paste("--check")
assert(ok, "ids.json and the game differ, run python3 tools/paste_ids.py:\n" .. said)

local ids = serde.decode("json", fs.readFile("assets/ids.json"))
for pattern in string.gmatch(fs.readFile("tools/studio/print_ids.luau"), 'match%(part%.Name, "([^"]+)"%)') do -- it finds all our names in Studio
	for _, set in ids.meshes do
		for key in set do
			local name = if string.sub(pattern, 2, 2) == "(" then key .. ".001" else key
			assert(string.match(name, pattern) == key, `print_ids.luau does not see {name}`)
		end
	end
end
local function names(change)
	local lines, n = {}, 0
	local function put(name)
		n += 1
		if change(name, n) then
			table.insert(lines, `{name} = {900000 + n}`)
		end
	end
	for _, set in ids.meshes do
		for key in set do
			put(key)
		end
	end
	for set, maps in ids.textures do
		for map in maps do
			put(`{set}_{map}`)
		end
	end
	for name in ids.pictures do
		put(name)
	end
	fs.writeFile(dir .. "/out.txt", "Studio says:\n" .. table.concat(lines, "\n") .. "\n")
	return n
end
local function blank()
	local clean = serde.decode("json", fs.readFile("assets/ids.json"))
	local function wipe(t)
		for k, v in t do
			if type(v) == "table" then
				wipe(v)
			else
				t[k] = ""
			end
		end
	end
	wipe(clean)
	fs.writeFile(dir .. "/assets/ids.json", serde.encode("json", clean))
	assert(paste())
end
blank()
local none = read(MODELS) .. read(THEME) .. read(FIRST)
assert(not fs.isDir(dir .. "/src/shared/Skins"), "empty ids make files")
local all = names(function()
	return true
end)
ok, said = paste("--from", dir .. "/out.txt")
assert(ok and string.find(said, all .. " ids read"), said)
local plan = serde.decode("json", fs.readFile("assets/skins.json")) -- which maps a skin has
local skins, maps = 0, 0
for _, f in fs.readDir(dir .. "/src/shared/Skins") do
	local s = serde.decode("json", read("src/shared/Skins/" .. f))
	assert(
		s.className == "SurfaceAppearance"
			and s.properties.AlphaMode == "Overlay"
			and string.find(s.properties.ColorMap, "^rbxassetid://9%d+$"),
		f
	)
	local flat = string.find(f, "^workshop_") ~= nil
	local letters = (plan[string.split(f, ".")[1]] or { maps = "CNRM" }).maps
	for letter, map in { N = "NormalMap", R = "RoughnessMap", M = "MetalnessMap" } do
		assert((s.properties[map] ~= nil) == (not flat and string.find(letters, letter) ~= nil), f .. ": " .. map)
	end
	for name in s.properties do
		maps += if string.sub(name, -3) == "Map" and not flat then 1 else 0
	end
	skins += 1
end
local sets = 5 -- and the flat ones of the workshop
for _ in serde.decode("json", read("assets/ids.json")).textures do
	sets += 1
end
assert(skins == sets, skins .. " skins")
local _, filled = string.gsub(read(MODELS), '_%w+ = "rbxassetid://9%d+",', "")
local _, pictures = string.gsub(read(THEME), '= "rbxassetid://9%d+"', "")
assert(filled + pictures + maps + 4 == all, `{filled} meshes, {pictures} pictures of {all}`) -- the window is in both, four flat ones only as skins
local logo = string.match(read(FIRST), 'local LOGO = "(rbxassetid://9%d+)"') -- the loading page runs before Theme is there
assert(logo and string.find(read(THEME), `\n\t\tlogo = "{logo}"`, 1, true), "the loading page has another logo")
assert(string.find(read(THEME), '\n\t\tletters = "rbxassetid://9'), "the menu has no logo")
assert(paste("--check"), "not up to date after writing")
-- a second look at the slots changes nothing, and the game still loads
blank()
assert(read(MODELS) .. read(THEME) .. read(FIRST) == none and not fs.isDir(dir .. "/src/shared/Skins"), "taking the ids out again leaves something")
-- rubbish is refused
for _, bad in { "talon_wingL_Team = 900001\ntalon_wingR_Team = 900001" } do
	fs.writeFile(dir .. "/out.txt", bad)
	assert(not paste("--from", dir .. "/out.txt"), "the same id twice")
end
-- a jet and its menu twin of the same shape: Roblox gives both one id
fs.writeFile(dir .. "/out.txt", "manta_wingL_Stealth = 900001\nmantaMenu_wingL_Stealth = 900001")
assert(paste("--from", dir .. "/out.txt"), "twins with one id")
fs.removeDir(dir)
print(`paste_ids ok: {all} ids, {skins} SurfaceAppearances`)

-- 2. The game ----------------------------------------------------------------------------------------------------------
local JETS = { "talon", "manta", "arrow", "grizzly" }
local function look(paint, rider, hat)
	return {
		paint = paint or "p_classic",
		decal = "d_star",
		propeller = "",
		trail = "",
		burst = "",
		team = 1,
		mastery = 5,
		rider = rider,
		hat = hat,
	}
end
local function slotIn(m, slot)
	for _, p in m:GetDescendants() do
		if p:GetAttribute("Slot") == slot then
			return true
		end
	end
	return false
end
local function count(m)
	local meshes, parts = 0, 0
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= m.PrimaryPart then
			if p.ClassName == "MeshPart" then
				meshes += 1
				if p:GetAttribute("Slot") ~= "Canopy" then
					assert(p:FindFirstChildOfClass("SurfaceAppearance"), p.Name .. " has no pictures")
					assert(p.Transparency == 0 and p.Reflectance == 0, p.Name .. ": shine over its pictures")
				end
			else
				parts += 1
			end
			local joints = 0
			for _, d in m:GetDescendants() do
				if d:IsA("JointInstance") and d.Part1 == p then
					joints += 1
				end
			end
			assert(joints == 1, `{m.Name} {p.Name}: {joints} joints`)
		end
	end
	return meshes, parts
end
local function need(Data, set, slot)
	local n = 0
	for _, info in Data.Meshes do
		n += if info.set == set and info.slot ~= slot then 1 else 0
	end
	return n
end
local function start(options)
	local h = H.new({ side = "server" })
	Uploads.load(h, options)
	return h, h.require("Shared/PlaneModel"), h.require("Shared/Config/Models")
end

do -- all
	local h, PM, Data = start()
	for _, id in JETS do
		for _, show in { false, true } do
			for _, gear in { false, true } do
				for _, paint in { "p_classic", "p_glass", "p_gold", "p_picnic" } do
					local m = PM.build(id, look(paint, false, "h_cone"), { show = show, gear = gear, fine = true })
					local meshes = count(m)
					local set = if show then id .. "Menu" else id
					assert(meshes == need(Data, set, if gear then nil else "Rubber"), `{set}: {meshes} meshes`)
					assert(m:FindFirstChild("Hat"), set .. ": lost its hat")
					local hull = m:FindFirstChild("fuselage_Paint") or m:FindFirstChild("fuselage_Stealth")
					local team = m:FindFirstChild("wingL_Team")
					local own = PM.build(id, look()):FindFirstChild(hull.Name).Color
					assert(
						(hull.Color == own) == (paint == "p_classic") and team.Color == h.require("Shared/Paints").Team[1],
						set .. ": colours"
					)
					-- what moves
					PM.animate(m, 0.3, 1, true, 1)
					assert(
						m:FindFirstChild("Flame1") and m:FindFirstChild("FlameCore2") and (id == "manta" or slotIn(m, "NavL")),
						set .. ": fire or lamps"
					)
					assert(id == "manta" or m:FindFirstChild("Propeller"), set .. ": fans")
					local root = m.PrimaryPart
					if id == "grizzly" then
						local gun = root:FindFirstChild("GunSpin")
						local before = gun.C0
						PM.animate(m, 0.4, 1, true, 0)
						assert(gun.C0 ~= before and gun.Part1.ClassName == "MeshPart", "the gun does not turn")
					elseif id == "manta" then
						local closed = root:FindFirstChild("DoorL").C0
						PM.animate(m, 0.4, 1, false, 0)
						assert(root:FindFirstChild("DoorL").C0 ~= closed, "the doors do not move")
						assert(math.abs(m:FindFirstChild("Flame1"):GetAttribute("From").Y - 0.12) < 1e-4, "fire beside the exhaust")
					end
				end
			end
		end
		-- somebody sits in it: the cockpit from parts, for them; the Manta under a smoked bubble
		local m = PM.build(id, look(nil, true), { show = true })
		assert(m.PrimaryPart:FindFirstChild("Seat"), id .. ": seat")
		assert(id == "manta" or not m:FindFirstChild("cockpit_Dark"), id .. ": a peg pilot in the seat of a player")
		-- far away: the light set
		assert(
			count(PM.build(id, look(), { show = true, detail = false })) == need(Data, id, "Rubber"),
			id .. ": the fine set on low quality"
		)
	end
	assert(
		count(PM.build("sprout", look())) == need(Data, "sprout", "") and count(PM.build("saucer", look())) == need(Data, "saucer", ""),
		"a mesh without an id"
	)
	assert(#h.errors == 0, h.errors[1])
end

do -- none
	local h, PM = start({
		only = function()
			return false
		end,
	})
	for _, id in JETS do
		assert(count(PM.build(id, look(), { show = true })) == 0, id)
	end
	assert(#h.game:GetService("ReplicatedStorage").ToyMeshes:GetChildren() == 0)
	assert(#h.errors == 0, h.errors[1])
end

-- 20 at a time: until the last one is in. The harness does not notice attributes that change
local function arrived(h)
	local home = h.game:GetService("ReplicatedStorage").ToyMeshes
	for _ = 1, 100 do
		if home:GetAttribute("Loading") > 0 then
			h.step(1 / 60, 60)
		end
	end
	assert(home:GetAttribute("Loading") == 0, "still loading")
	H.sigFor(home, "AttributeChanged"):Fire("Loading")
	h.step(1 / 60, 2)
end

local function half(what, options, menu, fly)
	local h, PM, Data = start(options)
	local want = { [true] = menu, [false] = fly }
	for show, set in want do
		local n = count(PM.build("talon", look(), { show = show }))
		assert(n == if set == "" then 0 else need(Data, set, "Rubber"), `{what}: {n} meshes, show {show}`)
	end
	assert(#h.errors == 0, h.errors[1])
end
half("one key empty", {
	only = function(key)
		return key ~= "talonMenu_tail_Team"
	end,
}, "talon", "talon")
half("one fails", {
	fail = function(key)
		return key == "talon_wingL_Paint"
	end,
}, "talonMenu", "")
half("only the flight set", {
	only = function(key)
		return string.find(key, "^talon_") ~= nil
	end,
}, "talon", "talon")
half("no pictures", {
	skins = function(name)
		return name ~= "talon"
	end,
}, "", "")

do -- they arrive while you are in the menu
	local h, PM, Data = start({ wait = 2 })
	local MeshKit = h.require("Shared/MeshKit")
	local came = 0
	MeshKit.onReady(function()
		came += 1
	end)
	assert(count(PM.build("talon", look(), { show = true })) == 0 and not MeshKit.whole("talonMenu"))
	arrived(h)
	assert(
		came == 1 and MeshKit.whole("talonMenu") and count(PM.build("talon", look(), { show = true })) == need(Data, "talonMenu", "Rubber"),
		"late meshes"
	)
end

do -- "all loaded" reaches a player before the last meshes and pictures do
	local h, _, Data = start()
	local MeshKit = h.require("Shared/MeshKit")
	local home = h.game:GetService("ReplicatedStorage").ToyMeshes
	assert(home:GetAttribute("Loading") == 0 and home:GetAttribute("Total") == #home:GetChildren(), "count")
	local late, bare = home:FindFirstChild("talonMenu_tail_Team"), home:FindFirstChild("manta_wingL_Team")
	local picture = bare:FindFirstChildOfClass("SurfaceAppearance")
	late.Parent, picture.Parent = nil, nil
	local came = 0
	MeshKit.onReady(function()
		came += 1
	end)
	assert(not MeshKit.whole("talonMenu") and not MeshKit.whole("manta") and MeshKit.whole("arrow"), "whole too early")
	late.Parent = home
	H.sigFor(home, "DescendantAdded"):Fire(late) -- the harness does not
	h.step(1 / 60, 2)
	assert(came == 0 and MeshKit.whole("talonMenu") and not MeshKit.whole("manta"), "one is still bare")
	picture.Parent = bare
	H.sigFor(home, "DescendantAdded"):Fire(picture)
	h.step(1 / 60, 2)
	assert(came == 1 and MeshKit.whole("manta"), `the last picture came: {came}`)
	assert(need(Data, "manta", nil) > 0)
end
print("uploaded jets ok: all, none, half, late")

-- 3. The bench behind the menu -------------------------------------------------------------------------------------------
local Env = require("../tools/ui/env")
local function bench(options)
	local h = Env.new({ size = { 1280, 720 } })
	h.require("Shared/Config/Theme").Picture.window = if options.only then "" else "rbxassetid://123456"
	Uploads.load(h, options)
	local Set, PM = h.require("Client/HangarSet"), h.require("Shared/PlaneModel")
	Set.plane(PM.build("talon", look(), { show = true }), "a")
	Set.next(PM.build("manta", look(), { show = true }), "b")
	Set.show(true)
	h.step(1 / 60, 5)
	return h, Set
end
local function inSet(h)
	local n, stands = 0, 0
	local set = h.workspace:FindFirstChild("HangarSet")
	for _, p in set:FindFirstChild("Workshop"):GetChildren() do
		n += if p.ClassName == "MeshPart" then 1 else 0
	end
	for _, m in set:GetDescendants() do
		stands += if m.Name == "Stand" and m:FindFirstChild("stand_Baked") then 1 else 0
	end
	return n, stands, set
end
local h, Set = bench({})
local n, stands, set = inSet(h)
assert(n == 21 and stands == 2 and set:FindFirstChild("Night", true) and slotIn(set, "Bulb"), `{n} things, {stands} stands`)
Set.show(false)
h = bench({
	only = function()
		return false
	end,
})
n, stands, set = inSet(h)
assert(n == 0 and stands == 0 and not set:FindFirstChild("Night", true), "meshes without ids")
h = bench({ wait = 1 })
assert(inSet(h) == 0)
arrived(h)
n, stands = inSet(h)
assert(n == 21 and stands >= 1, `late: {n} things, {stands} stands`)
h = bench({
	fail = function(key)
		return key == "workshop_window_Frame" or key == "stand_stand_Baked"
	end,
})
n, stands = inSet(h)
assert(n == 19 and stands == 0, `half: {n} things, {stands} stands`)
assert(#h.errors == 0, h.errors[1])
print("bench ok: all, none, half, late")
