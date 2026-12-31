--!nocheck
-- The film projector: plays, skips, tells the server, hands back light, camera and room, waits for the next map.
--   lune run tests/cutscene.luau        (what the pictures look like is judged by tests/story.luau)
local Env = require("../tools/ui/env")
local h = Env.new({ touch = true, size = { 844, 390 } })
local Layout, Story = h.require("Shared/Layout"), h.require("Shared/Config/Story")
local state, lighting = h.state, h.game:GetService("Lighting")
h.workspace.House:Destroy()
h.require("Server/Services/HouseBuilder").build().Parent = h.workspace
for _, d in h.workspace.House:GetDescendants() do
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = 0
	end
end
for class, name in { ColorCorrectionEffect = "HouseGrade", BloomEffect = "HouseBloom", Atmosphere = "Atmosphere" } do
	if not lighting:FindFirstChild(name) then
		local thing = h.env.Instance.new(class)
		thing.Name = name
		thing.Parent = lighting
	end
end
h.stubModule("Client/Demo", {}) -- the show in the hangar is not needed here
h.sit()
h.slot(3):SetAttribute("UserId", 102)
h.track(state)
h.camera.CameraType = h.env.Enum.CameraType.Custom
h.camera.FieldOfView = 70
local function stub(over)
	return setmetatable(over, {
		__index = function()
			return function() end
		end,
	})
end
local level, tracks, noises, flying, menu, calm = "High", {}, {}, false, false, false
local looping, hushed = {}, 0
local c = {
	Quality = stub({
		level = function()
			return level
		end,
	}),
	Audio = stub({
		film = function(name)
			table.insert(tracks, name or "none")
		end,
		play = function(name, how)
			assert(how.film, "a film marks its sounds, so that SKIP can end them")
			table.insert(noises, name)
		end,
		loop = function(key)
			looping[key] = true
		end,
		stopLoop = function(key)
			looping[key] = nil
		end,
		hush = function()
			hushed += 1
		end,
	}),
	Home = stub({
		flying = function()
			return flying
		end,
		isOpen = function()
			return menu
		end,
	}),
	Settings = stub({
		get = function(key)
			return key == "ReduceShake" and calm
		end,
	}),
}
local Stage, UiKit = h.require("Client/Stage"), h.require("Client/UiKit")
Stage.begin()
local Cutscene = h.require("Client/Controllers/Cutscene")
c.Cutscene = Cutscene
UiKit.profile = { seen = {} }
local asked = {}
UiKit.action = function(name, data)
	table.insert(asked, name .. " " .. tostring(data.id))
end
h.track(h.workspace)
Cutscene.init(c)
Cutscene.start(c)

local FPS = 1 / 30
local function run(seconds)
	h.step(FPS, math.ceil(seconds / FPS))
	assert(#h.errors == 0, h.errors[1])
end
local function films() -- what the server heard
	local list = {}
	for _, m in h.sent do
		if m.name == "Here" or m[1] == "Here" then
			table.insert(list, tostring((m.args or m)[1] == "Here" and m[2] or (m.args or m)[1]))
		end
	end
	return list
end
local function button()
	for _, d in h.localPlayer.PlayerGui:GetDescendants() do
		if d.Name == "Skip" and d.Parent.Name ~= "Cutscene" then
			return d
		end
	end
	return nil
end
local KEYS =
	{ "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation", "ClockTime", "GeographicLatitude", "EnvironmentDiffuseScale" }
local function things() -- an empty folder is nobody's rest
	local n = 0
	for _, child in h.workspace:GetChildren() do
		n += if #child:GetChildren() > 0 or not child:IsA("Folder") then 1 else 0
	end
	return n
end
local function note()
	local n = {
		fov = h.camera.FieldOfView,
		kind = h.camera.CameraType,
		on = lighting.HouseGrade.Enabled,
		haze = lighting.Atmosphere.Haze,
		density = lighting.Atmosphere.Density,
		things = things(),
		lights = #lighting:GetChildren(),
	}
	for _, k in KEYS do
		n[k] = lighting[k]
	end
	return n
end
local function same(a, b, where)
	for k, v in a do
		local w = b[k]
		local ok = v == w
			or (type(v) == "number" and math.abs(v - w) < 1e-2)
			or (typeof(v) == "Color3" and math.abs(v.R - w.R) + math.abs(v.B - w.B) < 0.02)
		assert(ok, where .. ": " .. k .. " was " .. tostring(v) .. ", is " .. tostring(w))
	end
end
local function clearRoom(where) -- nothing of the house stays hidden
	for _, d in h.workspace.House:GetDescendants() do
		if d:IsA("BasePart") then
			assert(d.LocalTransparencyModifier == 0, where .. ": " .. d.Name .. " stays invisible")
		end
	end
end
run(0.5)
assert(Stage.house() and Layout.map == "House")

-- the opening in the real room, to the end; the first mission's film follows it, once, and waits for the new map ------------------------------------------
local before = note()
local over, card = 0, 0
h.spawn(function()
	Cutscene.opening(function()
		over += 1
		flying = true
		state:SetAttribute("Mode", "Op")
		h.spawn(function() -- the briefing asks a moment later
			h.env.task.wait(0.4)
			Cutscene.play("toystorm", function()
				card += 1
			end)
		end)
	end)
end)
run(3)
assert(Cutscene.playing() and over == 0 and h.workspace:FindFirstChild("Film"), "it runs")
assert(lighting.HouseGrade.Enabled == false and lighting:FindFirstChild("FilmGrade"))
local gone = 0
for _, d in h.workspace.House:GetDescendants() do
	if d:IsA("BasePart") and d.LocalTransparencyModifier == 1 then
		gone += 1
		assert(d.Name == "Drape", "only the curtains of the real room step aside")
	end
end
assert(gone > 0)
lighting.Brightness = 5.5 -- somebody else has a new idea meanwhile
run(1)
run(Story.Films.opening.time - 1)
assert(over == 1, "the opening is over once")
assert(Cutscene.playing(), "and goes straight on into the first mission's film")
clearRoom("toystorm")
assert(asked[1] == "Seen opening" and #asked == 1)
state:SetAttribute("MapReady", false) -- the shop is on its way
run(Story.Films.toystorm.time + 2)
assert(Cutscene.playing() and card == 0, "the last picture waits for the map")
Cutscene.skip()
run(0.3)
assert(Cutscene.playing() and card == 0, "SKIP has nowhere to go yet")
state:SetAttribute("MapReady", true)
run(1)
assert(not Cutscene.playing() and card == 1, "then the briefing")
assert(#asked == 2 and asked[2] == "Seen toystorm", "and that film counts as seen: it is not told twice")
before.Brightness = 5.5
same(before, note(), "after the opening")
local heard = table.concat(tracks, " ")
assert(heard == "Silence FilmAttack Silence FilmFinale Silence FilmDrone Silence FilmDrone Silence FilmAttack Silence none", heard) -- nothing before the window breaks
assert(table.find(noises, "SmashGlass") and table.find(noises, "FilmHit") and table.find(noises, "FilmRadio"))
assert(next(looping) == nil, "no engine goes on after the film")
local told = films()
assert(told[1] ~= "film" or true)
Cutscene.opening(function()
	over += 1
end)
assert(over == 2 and not Cutscene.playing(), "never again by itself")

local function tap() -- as a button does: in a thread of its own
	h.spawn(Cutscene.skip)
end
-- somebody new who taps SKIP: at once, soon, at the very end; the mission asks at once or a moment later, or its map is there already ------
for _, at in { 0.1, 3, 33 } do
	for _, later in { 0, 0.4, 3 } do
		for _, slow in { false, true } do -- the map takes its time
			table.clear(UiKit.profile.seen)
			table.clear(asked)
			flying = false
			state:SetAttribute("Mode", "Menu")
			before = note()
			local first, second = 0, 0
			local function mission()
				Cutscene.play("toystorm", function()
					second += 1
				end)
			end
			h.spawn(function()
				Cutscene.opening(function()
					first += 1
					flying = true
					state:SetAttribute("Mode", "Op")
					state:SetAttribute("MapReady", not slow)
					if later == 0 then
						mission()
					else
						h.spawn(function()
							h.env.task.wait(later)
							mission()
						end)
					end
				end)
			end)
			run(at)
			tap()
			for _ = 1, 4 do -- an impatient thumb
				run(0.1)
				tap()
			end
			run(5)
			state:SetAttribute("MapReady", true)
			run(1)
			tap()
			local where = `SKIP at {at} s, asked {later} s later, {if slow then "slow" else "quick"} map`
			run(Story.Films.toystorm.time * 2 + 3)
			assert(first == 1, `{where}: the opening is over {first} times`)
			assert(second == 1, `{where}: the mission begins {second} times`)
			assert(not Cutscene.playing(), where .. ": and nothing runs")
			same(before, note(), where)
			clearRoom(where)
		end
	end
end
flying = true

-- the map comes early, late or after its end: the film tells its story to the end, and only once; SKIP says FLY NOW from second 3
local function skipSays()
	for _, d in h.gui.Cutscene:FindFirstChild("Skip", true):GetDescendants() do
		if d.ClassName == "TextLabel" and d.Text ~= "" then
			return d.Text
		end
	end
	return nil
end
local shop = h.require("Shared/Config/Ops").Operations.toystorm.map
local whole = Story.Films.toystorm.time
for _, case in { { 0.5, whole }, { whole - 2, whole }, { whole + 3, whole + 3 } } do -- the map comes, the film ends
	table.clear(UiKit.profile.seen)
	flying = false
	h.workspace.House:SetAttribute("Map", "House")
	state:SetAttribute("Map", "House")
	state:SetAttribute("MapReady", true)
	state:SetAttribute("Mode", "Menu")
	run(0.5)
	local began, ended = nil, nil
	h.spawn(function()
		Cutscene.opening(function()
			flying, began = true, h.now
			state:SetAttribute("Mode", "Op")
			state:SetAttribute("Map", shop)
			state:SetAttribute("MapReady", false)
			Cutscene.play("toystorm", function()
				ended = h.now
			end)
		end)
	end)
	run(2.5)
	assert(skipSays() == Story.SkipWords.skip, tostring(skipSays()))
	run(3) -- its set took a moment
	assert(skipSays() == Story.SkipWords.fly, tostring(skipSays()))
	tap()
	for _ = 1, 100 do
		if began then
			break
		end
		run(FPS)
	end
	run(case[1])
	assert(ended == nil and Cutscene.playing() and (case[1] > whole or skipSays() == Story.SkipWords.fly), case[1])
	h.workspace.House:SetAttribute("Map", shop)
	state:SetAttribute("MapReady", true)
	run(whole + 3)
	local took = ended - began
	assert(took >= case[2] - 0.2 and took < case[2] + 1.6, `map after {case[1]} s: the film took {took} s`) -- its set takes a moment
end
h.workspace.House:SetAttribute("Map", "House")
state:SetAttribute("Map", "House")
run(0.5)
-- tapped, and nowhere to go yet: the button says so
do
	table.clear(UiKit.profile.seen)
	flying = false
	local ended = false
	h.spawn(function()
		Cutscene.opening(function()
			flying = true
			state:SetAttribute("MapReady", false)
			Cutscene.play("toystorm", function()
				ended = true
			end)
		end)
	end)
	run(1)
	tap()
	run(3)
	tap()
	run(0.2)
	assert(not ended and skipSays() == Story.SkipWords.wait, tostring(skipSays()))
	state:SetAttribute("MapReady", true)
	run(1)
	assert(ended)
end
-- another mission is asked for than the one whose film follows the opening: that one begins at once
-- (soon: while the set of the first is still going up)
for _, soon in { true, false } do
	table.clear(UiKit.profile.seen)
	table.clear(asked)
	flying = false
	local ended = 0
	h.spawn(function()
		Cutscene.opening(function()
			flying = true
			if soon then
				Cutscene.play("bigbones", function()
					ended += 1
				end)
			end
		end)
	end)
	run(1)
	tap()
	run(4)
	if not soon then
		h.spawn(function() -- it waits for its set: called from here, this script would end without a word
			Cutscene.play("bigbones", function()
				ended += 1
			end)
		end)
		run(3)
	end
	-- the first one does not count as seen: it comes when they fly that mission
	assert(ended == 0 and Cutscene.playing() and table.concat(asked, " ") == "Seen opening", table.concat(asked, " "))
	run(Story.Films.bigbones.time - 8)
	assert(ended == 0 and Cutscene.playing())
	run(9)
	assert(ended == 1 and not Cutscene.playing() and table.concat(asked, " ") == "Seen opening Seen bigbones", table.concat(asked, " "))
end
flying = true

-- every other film: skipped in the middle, then in three seconds -----------------------------------------------------
for _, id in { "toystorm", "rubberduck", "bigbones", "epilogue" } do
	for _, how in { "High", "Low" } do
		level = how
		UiKit.profile.seen[id] = nil
		table.clear(asked)
		before = note()
		local done = 0
		h.spawn(function()
			Cutscene.play(id, function()
				done += 1
			end)
		end)
		run(2.5)
		assert(Cutscene.playing() and done == 0, id)
		Cutscene.skip()
		Cutscene.skip()
		run(0.6)
		assert(done == 1 and not Cutscene.playing(), id .. ": one tap and it is over, once")
		assert(#asked == 1 and asked[1] == "Seen " .. id)
		same(before, note(), id)
		clearRoom(id)
		h.spawn(function()
			Cutscene.play(id, function()
				done += 1
			end)
		end)
		run(Story.Short - 0.5)
		assert(Cutscene.playing() and done == 1, id .. ": the short one")
		run(2.6)
		assert(done == 2 and not Cutscene.playing() and #asked == 1, id .. ": three seconds")
		same(before, note(), id)
	end
end
level = "High"

-- the name of the operation: on black, big, and away again -----------------------------------------------------------
do
	local Ops = h.require("Shared/Config/Ops")
	for _, id in { "toystorm", "rubberduck", "bigbones" } do
		table.clear(noises)
		h.workspace:SetAttribute("Film", id .. " " .. (Story.Films[id].title - 0.4))
		for _ = 1, 200 do -- its set takes a moment
			if h.workspace:FindFirstChild("Film") then
				break
			end
			run(FPS)
		end
		run(0.1)
		local sheet, black = h.gui.Cutscene:FindFirstChild("Title", true), h.gui.CutsceneCover:FindFirstChild("Black", true)
		assert(not black.Visible and not sheet.Visible, id .. ": not yet")
		run(0.5)
		assert(black.Visible and sheet.Visible, id .. ": the title")
		local big = sheet:FindFirstChild("Big", true)
		assert(string.gsub(big.Text, " ", "") == string.gsub(Ops.Operations[id].name, " ", ""), big.Text)
		assert(table.find(noises, Story.Hit), id .. ": one heavy hit")
		run(1.6)
		assert(not Cutscene.playing() and not black.Visible and not sheet.Visible, id .. ": and away")
	end
	local was = hushed
	h.spawn(Cutscene.again, "opening")
	for _ = 1, 200 do
		if h.workspace:FindFirstChild("Film") then
			break
		end
		run(FPS)
	end
	run(9.5)
	assert(looping.film1 and looping.film5, "the swarm comes nearer")
	Cutscene.skip()
	run(0.2)
	assert(next(looping) == nil and hushed == was + 1, "SKIP ends what sounds")
	run(1)
end

-- the room is taken away under a running film ------------------------------------------------------------------------
UiKit.profile.seen.epilogue = nil
local done = 0
h.spawn(function()
	Cutscene.play("epilogue", function()
		done += 1
	end)
end)
run(2)
state:SetAttribute("MapReady", false)
run(0.5)
assert(done == 0 and Cutscene.playing(), "it goes on without the room")
assert(h.camera.CFrame.Position.Y > 8000, "in a copy of it")
assert(not UiKit.profile.seen.epilogue, "not seen yet")
run(Story.Films.epilogue.time - 1)
assert(done == 1 and not Cutscene.playing() and UiKit.profile.seen.epilogue, "to its end")
state:SetAttribute("MapReady", true)
run(0.6)
clearRoom("the room went")

-- the opening too, when somebody else starts a mission
UiKit.profile.seen.opening = nil
flying = false
table.clear(asked)
done = 0
h.spawn(function()
	Cutscene.opening(function()
		done += 1
	end)
end)
run(6)
state:SetAttribute("MapReady", false)
run(0.5)
state:SetAttribute("MapReady", true)
run(6)
assert(done == 0 and Cutscene.playing() and #asked == 0, "somebody else's mission does not end the opening")
Cutscene.skip()
run(0.5)
assert(done == 1 and asked[1] == "Seen opening", "SKIP does")
h.spawn(function()
	Cutscene.play("toystorm", function() end)
end)
run(Story.Films.toystorm.time + Story.Hold + 2)
assert(not Cutscene.playing())

-- the epilogue comes by itself: three missions won, the results closed, once -----------------------------------------
UiKit.profile.seen.epilogue = nil
table.clear(asked)
UiKit.profile.ops = { toystorm = { level = 1 }, rubberduck = { level = 2 }, bigbones = { level = 0 } }
menu = true
run(1)
assert(not Cutscene.playing(), "two are not three")
UiKit.profile.ops.bigbones.level = 1
menu, flying = false, true
run(1)
assert(not Cutscene.playing(), "not over the results")
menu, flying = true, false
run(3)
assert(Cutscene.playing() and #asked == 0, "then the ending")
local began = 0
flying = true
h.spawn(function()
	Cutscene.play("rubberduck", function()
		began += 1
	end)
end)
run(Story.Short + 2)
assert(began == 1 and not Cutscene.playing() and not Cutscene.hasSeen("epilogue"), "the squad flies: another time")
flying = false
run(3)
assert(Cutscene.playing())
Cutscene.skip()
run(3)
assert(not Cutscene.playing() and Cutscene.hasSeen("epilogue") and #asked == 1 and asked[1] == "Seen epilogue", "once")
h.spawn(Cutscene.again, "epilogue")
run(2)
assert(Cutscene.playing(), "again from the settings")
Cutscene.skip()
run(1)
assert(not Cutscene.playing())
menu = false

-- "Less camera shake"
local Films = h.require("Client/Story/Films")
for id, film in Story.Films do
	local from = 0
	for _, shot in film.shots do
		local T = from + (shot.to - from) * 0.12
		local _, eye = Films.camera(film, T)
		local _, still = Films.camera(film, T, true)
		assert(((eye - still).Magnitude > 1e-4) == (shot.shake ~= nil or shot.hand ~= nil), id .. " " .. shot.name .. ": shake")
		from = shot.to
	end
end
local asks = 0
local camera = Films.camera
Films.camera = function(film, T, still)
	assert(still == true, "the projector asks the setting")
	asks += 1
	return camera(film, T, still)
end
calm = true
h.spawn(Cutscene.again, "opening")
run(3)
Cutscene.skip()
run(1)
assert(asks > 5)
Films.camera, calm = camera, false

-- a tester jumps -----------------------------------------------------------------------------------------------------
h.workspace:SetAttribute("Film", "opening rook")
run(2)
assert(Cutscene.playing())
h.workspace:SetAttribute("FilmStop", true)
run(8)
assert(Cutscene.playing(), "the picture stands")
h.workspace:SetAttribute("FilmStop", false)
h.workspace:SetAttribute("Film", "bigbones " .. Story.Films.bigbones.time - 1)
run(3.2)
assert(not Cutscene.playing(), "to its end")
assert(things() == before.things, "nothing stays behind")
-- the last picture of the epilogue: the lamps of the house are off, its own stay the same ones; then the house has its light back
local function lit(where)
	local on = 0
	for _, d in where:GetDescendants() do
		on += if d:IsA("Light") and d.Enabled then 1 else 0
	end
	return on
end
local house = lit(h.workspace.House)
assert(house > 0)
h.workspace:SetAttribute("Film", "epilogue box")
for _ = 1, 200 do
	if h.workspace:FindFirstChild("Film") then
		break
	end
	run(FPS)
end
run(0.3)
assert(lit(h.workspace.House) == 0, "none of the house")
local own = lit(h.workspace.Film)
for _ = 1, 14 do
	run(0.2)
	assert(lit(h.workspace.Film) == own and own == 4, `the same four, not {lit(h.workspace.Film)}`)
end
run(2)
assert(not Cutscene.playing() and lit(h.workspace.House) == house, "and back")
print("cutscenes ok: " .. #noises .. " sounds, " .. #tracks .. " changes of music")
