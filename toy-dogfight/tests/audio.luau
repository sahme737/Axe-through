--!nocheck
-- Audio: silent and harmless with no ids; with fake ids voices are capped, key cues win, and nothing leaks.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")

local plays, stops = 0, 0
roblox.implementMethod("Sound", "Play", function()
	plays += 1
end)
roblox.implementMethod("Sound", "Stop", function()
	stops += 1
end)

local function idOf(sound) -- lune errors on a SoundId nobody set
	local ok, id = pcall(function()
		return sound.SoundId
	end)
	return ok and id or ""
end

local function count(root, class)
	local n = 0
	for _, d in root:GetDescendants() do
		if d.ClassName == class then
			n += 1
		end
	end
	return n
end

local function boot(fake, tweak)
	-- the client waits for remotes the server makes
	local h = H.new({ side = "server", quiet = true, studio = true })
	h.require("Shared/Net")
	h.side = "client"
	h.localPlayer = h.addPlayer("Ann", 101)
	h.services.Players = h.services.Players or { LocalPlayer = h.localPlayer } -- lune's own Players.LocalPlayer is always nil
	local I = h.env.Instance
	local state = I.new("Folder")
	state.Name = "MatchState"
	state:SetAttribute("Phase", "Playing")
	state:SetAttribute("EndsAt", h.epoch + 1000)
	local slots = I.new("Folder")
	slots.Name = "Slots"
	slots.Parent = state
	for i = 1, 12 do
		local s = I.new("Folder")
		s.Name = tostring(i)
		s:SetAttribute("UserId", if i == 1 then 101 else 0)
		s:SetAttribute("Health", 100)
		s:SetAttribute("MaxHealth", 100)
		s.Parent = slots
	end
	state.Parent = h.game:GetService("ReplicatedStorage")
	local Sounds = h.require("Shared/Config/Sounds")
	if fake then
		for name, def in Sounds.List do
			def.id = "rbxassetid://test-" .. name
		end
		for name, def in Sounds.Music do
			def.id = "rbxassetid://test-music-" .. name
		end
	end
	if tweak then
		tweak(Sounds)
	end
	local Audio = h.require("Client/Controllers/Audio")
	Audio.start({})
	return h, Audio, Sounds, state, slots
end

local function game(h, kind, data)
	h.receive("Game", kind, data)
end

-- Everything that can happen, over and over
local function chaos(h, Audio, Sounds, state, slots, seconds, check)
	local V = h.env.Vector3
	local id = 0
	local weapons = { "Pellet", "BottleRocket", "RubberBand", "MarbleBomb", "ThumbtackMine", "Firework", "Unknown" }
	for frame = 1, seconds * 30 do
		h.camera.CFrame = h.env.CFrame.new(math.sin(frame / 30) * 100, 40, 0)
		for slot = 1, 12 do
			local p = V.new(math.sin(frame / 20 + slot) * 200, 40, math.cos(frame / 17 + slot) * 200)
			Audio.engine(slot, p, (frame % 60) / 60, frame % 90 < 30)
			id += 1
			local target = nil
			if slot % 2 == 0 and frame % 30 == 0 then
				target = 1
			end
			game(
				h,
				"Shot",
				{ slot = slot, weapon = weapons[(frame + slot) % 7 + 1], origin = p, dir = (V.zero - p).Unit, id = id, target = target }
			)
			game(h, "ShotEnd", { id = id - 30, pos = p, normal = V.yAxis, hit = frame % 2 == 0 and slot or nil })
			game(h, "Hit", { slot = slot, by = 1 + slot % 12, damage = 5, pos = p, weapon = "Pellet" })
			game(h, "Bounce", { slot = slot, pos = p })
		end
		if frame % 20 == 0 then
			local p = V.new(10, 10, 10)
			local slot = 1 + (frame // 20) % 12
			game(h, "Down", { slot = slot, by = 1 + slot % 12, weapon = "Pellet", pos = p, vel = p, assist = 1 })
			game(h, "Spawn", { slot = slot })
			game(h, "Capture", { room = "Kitchen", team = 1 + slot % 2, slots = { 1 } })
			game(h, "Pickup", { slot = 1, id = "a", kind = slot % 2 == 0 and "Glue" or "BottleRocket" })
			game(h, "Drop", { id = 1, pos = p, parts = 3 })
			game(h, "DropTaken", { id = 1, slot = 1 })
			for _, s in { "coming", "start", "taken", "gone" } do
				game(h, "Train", { state = s })
			end
			for _, r in { "Kitchen", "Hallway", "Living" } do
				game(h, "RoomEvent", { room = r, kind = ({ "steam", "fan", "door", "x" })[1 + frame // 20 % 4], on = slot % 2 == 0 })
			end
			game(h, "Phase", { phase = "Playing", endsAt = 0 })
			game(h, "Results", { winner = slot % 3, rows = {} })
			game(h, "Reward", { reason = "x", amount = 1 })
			game(h, "Streak", { slot = 1, count = slot })
			game(h, "Notice", { text = "x" })
			game(h, "Nonsense", {})
			game(h, "Shot", nil)
			for _, kind in { "Shot", "ShotEnd", "Hit", "Down", "Capture", "Results", "Bounce", "Streak", "RoomEvent" } do
				game(h, kind, {})
			end
			h.receive("Profile", { level = frame })
			slots["1"]:SetAttribute("Health", slot % 2 == 0 and 20 or 100)
			local phases = { "Warmup", "Playing", "Finale", "Results" }
			state:SetAttribute("Phase", phases[1 + slot % 4])
			state:SetAttribute("EndsAt", h.epoch + h.now + 3)
		end
		for name in Sounds.List do
			if frame % 10 == 0 then
				Audio.play(name)
				Audio.at(name, V.new(5, 5, 5), { volume = 0.5, pitch = 1.1 })
			end
		end
		Audio.loop("train", "TrainLoop", V.new(frame, 0, 0))
		Audio.shot("Pellet")
		h.step(1 / 30)
		if check then
			check()
		end
	end
end

-- 1. No ids: no error, no warning, no Sound, no Play
do
	local h, Audio, Sounds, state, slots = boot(false)
	for name, def in Sounds.List do
		assert(def.id == "", name .. " has an id that Syed has not approved")
		assert(Sounds.Buses[def.bus] and Sounds.Ranges[def.range], name .. " bus or range")
		assert(def.duck == nil or Sounds.Ducks[def.duck], name .. " duck")
		assert(def.pitchMin <= def.pitchMax and def.voices >= 1, name .. " numbers")
	end
	for name, def in Sounds.Music do
		assert(def.id == "", name .. " music has an id that Syed has not approved")
	end
	for _, w in Sounds.Weapons do
		assert(Sounds.List[w.fire] and Sounds.List[w.own] and (w.boom == "" or Sounds.List[w.boom]), "weapon " .. w.key)
	end
	chaos(h, Audio, Sounds, state, slots, 8)
	for _, name in { "Menu", "Match", "Finale", "Results", "Nope" } do
		Audio.music(name)
	end
	Audio.music(nil)
	Audio.setVolume("Music", 0.5)
	Audio.setVolume("Nope", 0.5)
	Audio.stopEngine(1)
	h.step(1 / 30, 30)
	assert(#h.errors == 0, h.errors[1])
	assert(not h.warnings, "warned: " .. tostring(h.warnings and h.warnings[1]))
	assert(plays == 0 and count(h.game, "Sound") == 0, "silent game made sounds")
	local s = Audio.stats()
	assert(s.pool == 0 and s.shots == 0 and s.loops == 0, "silent game used voices")
end

-- 2. Fake ids: caps hold every frame, then everything returns to rest
do
	local h, Audio, Sounds, state, slots = boot(true)
	local topShots, topLoops = 0, 0
	local cap = Sounds.ShotVoices + Sounds.LoopVoices
	chaos(h, Audio, Sounds, state, slots, 20, function()
		local s = Audio.stats()
		topShots, topLoops = math.max(topShots, s.shots), math.max(topLoops, s.loops)
		assert(s.shots <= Sounds.ShotVoices and s.loops <= Sounds.LoopVoices and s.pool <= cap, "over the cap")
	end)
	assert(#h.errors == 0, h.errors[1])
	assert(topShots == Sounds.ShotVoices and topLoops == Sounds.LoopVoices, "the test never reached the caps")
	assert(count(h.game, "Sound") <= cap + 2, "leaked sounds")
	assert(count(h.game, "SoundGroup") == 5 and count(h.workspace, "Attachment") <= cap, "leaked instances")
	state:SetAttribute("Phase", "Playing")
	h.step(1 / 30, 30 * 65)
	local s = Audio.stats()
	assert(s.shots == 0 and s.loops == 0 and s.tracked == 0 and s.threats == 0, "something kept playing")
end

-- 3. The mix does its job
do
	local h, Audio, Sounds, state, slots = boot(true)
	local V = h.env.Vector3
	local service = h.game:GetService("SoundService")
	local function volume(bus)
		return service:FindFirstChild(bus).Volume
	end
	local function playing(name)
		for _, d in h.game:GetDescendants() do
			if d.ClassName == "Sound" and idOf(d) == "rbxassetid://test-" .. name then
				return d
			end
		end
		return nil
	end
	h.step(1 / 30, 60)
	local music = service:FindFirstChild("Music")
	assert(math.abs(music.Volume - Sounds.Buses.Music) < 0.01, "music bus at rest")

	-- key cue beats a full house of small sounds, and ducks
	for i = 1, 60 do
		game(h, "ShotEnd", { id = i, pos = V.new(i % 5, 0, 0), normal = V.yAxis })
		Audio.play("UiCount")
		h.step(1 / 30)
	end
	game(h, "Shot", { slot = 2, weapon = "BottleRocket", origin = V.new(0, 0, 200), dir = -V.zAxis, id = "r", target = 1 })
	assert(Audio.stats().threats == 1, "rocket not seen")
	h.step(1 / 30, 4)
	local warning = playing("RocketWarning")
	assert(warning and warning.Parent.Name == "Audio2D", "no rocket warning")
	assert(music.Volume < Sounds.Buses.Music * 0.6, "music did not duck")
	local before = plays
	Audio.threat("r", 10)
	h.step(1 / 30, 15)
	assert(plays - before >= 3, "warning does not speed up when close")
	game(h, "ShotEnd", { id = "r", pos = V.zero, hit = nil })
	assert(Audio.stats().threats == 0 and playing("RocketBoom"), "rocket end")
	before = plays
	h.step(1 / 30, 60)
	assert(plays == before, "warning went on after the rocket")
	assert(math.abs(music.Volume - Sounds.Buses.Music) < 0.01, "duck never released")

	-- a rocket at someone else is not my warning; far sounds are not started
	game(h, "Shot", { slot = 4, weapon = "BottleRocket", origin = V.zero, dir = V.xAxis, id = "q", target = 3 })
	assert(Audio.stats().threats == 0, "warned about another's rocket")
	assert(not Audio.at("Gun", V.new(5000, 0, 0)) and not Audio.at("Gun", V.new(0 / 0, 0, 0)), "far or NaN sound started")

	-- a room event is heard from its room
	local room = h.require("Shared/Layout").Rooms[1]
	h.camera.CFrame = h.env.CFrame.new((room.min + room.max) / 2)
	h.step(1 / 30)
	game(h, "RoomEvent", { room = room.id, kind = "steam", on = true })
	assert(playing("KettleOn").Parent.ClassName == "Attachment", "room event")
	h.camera.CFrame = h.env.CFrame.new()

	-- pitch follows speed, own engine is 2D, volumes follow the settings
	for _ = 1, 40 do
		Audio.engine(1, V.zero, 0, false)
		Audio.engine(2, V.new(50, 0, 0), 0.5, false)
		h.step(1 / 30)
	end
	local own = playing("EngineOwn")
	local slow = own.PlaybackSpeed
	assert(own.Parent.Name == "Audio2D" and playing("EngineOther").Parent.ClassName == "Attachment", "engine placement")
	for _ = 1, 40 do
		Audio.engine(1, V.zero, 1, true)
		h.step(1 / 30)
	end
	assert(own.PlaybackSpeed > slow * 1.4 and playing("EngineBoost"), "engine pitch")
	Audio.stopEngine(1)
	h.step(1 / 30, 30)
	assert(Audio.stats().loops == 0, "engines kept running")
	Audio.setVolume("Sfx", 0)
	h.step(1 / 30, 30)
	assert(volume("Engines") == 0 and volume("Alerts") == 0 and music.Volume > 0.3, "sfx slider")
	Audio.setVolume("Sfx", 1)

	-- own shots play once: at the trigger, not again on the server's echo
	Audio.shot("Pellet")
	h.step(1 / 30, 3)
	before = plays
	game(h, "Shot", { slot = 1, weapon = "Pellet", origin = V.zero, dir = V.xAxis, id = 900 })
	assert(plays == before, "own shot doubled")

	-- music follows the match and the way back to the menu
	state:SetAttribute("Phase", "Finale")
	h.step(1 / 30, 60)
	assert(playing("music-Finale").Volume > 0 and playing("FinaleStart"), "finale")
	slots["1"]:SetAttribute("UserId", 0)
	h.step(1 / 30, 60)
	assert(playing("music-Menu").Volume > 0 and playing("music-Finale").Volume == 0, "menu music")
	assert(#h.errors == 0, h.errors[1])
end

-- 4. With only some tracks approved, the fallback covers the finale
do
	local h, _, _, state = boot(false, function(Sounds)
		Sounds.Music.Match.id = "rbxassetid://test-one"
	end)
	h.step(1 / 30, 60)
	local before = plays
	state:SetAttribute("Phase", "Finale")
	h.step(1 / 30, 60)
	assert(plays == before and #h.errors == 0, "track restarted for the finale")
end
print("audio ok")
