--!nocheck
-- Audio: silent and harmless with no ids; with fake ids voices are capped, key cues win, and nothing leaks.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")

local plays, stops = 0, 0
local log = {} -- what played, for part 5
local idOf
roblox.implementMethod("Sound", "Play", function(self)
	plays += 1
	table.insert(log, { name = (string.gsub(idOf(self), "rbxassetid://test%-", "")), pitch = self.PlaybackSpeed })
end)
roblox.implementMethod("Sound", "Stop", function()
	stops += 1
end)

function idOf(sound) -- lune errors on a SoundId nobody set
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

local function boot(fake, tweak, more)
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
	if not fake then
		for _, def in Sounds.List do
			assert(def.id == "" or string.match(def.id, "^rbxassetid://%d+$"), "a broken id")
			local lender = def.like and Sounds.List[def.like]
			assert(not def.like or (lender and Sounds.Picks[def.like]), "borrows from a slot that has no sound: " .. tostring(def.like))
			assert(def.length > 0 or def.id ~= "" or lender.length == 0, "a loop needs a loop to borrow")
		end
		for _, def in Sounds.List do
			def.id = ""
		end
		for name, def in Sounds.Music do
			local own = string.match(def.id, "^rbxassetid://%d+$")
			assert(own or (def.id == "" and Sounds.Music[def.fallback].id ~= ""), "a broken music id " .. name)
		end
		for _, def in Sounds.Music do
			def.id = ""
		end
		for name, part in Sounds.LoopParts do
			assert(part[1] < part[2] and part[2] <= Sounds.Picks[name][2], "loop " .. name)
		end
	else
		for name, def in Sounds.List do
			def.id = "rbxassetid://test-" .. name
		end
		for name, def in Sounds.Music do
			def.id = "rbxassetid://test-music-" .. name
		end
	end
	h.require("Shared/Layout").Pickups[1].bonus = true
	if tweak then
		tweak(Sounds)
	end
	local Audio = h.require("Client/Controllers/Audio")
	local pilot = { state = nil }
	local ctx = { Pilot = pilot }
	for k, v in more or {} do
		ctx[k] = v
	end
	Audio.start(ctx)
	return h, Audio, Sounds, state, slots, pilot
end

local function game(h, kind, data)
	h.receive("Game", kind, data)
end

-- Everything that can happen, over and over
local function chaos(h, Audio, Sounds, state, slots, seconds, check)
	local V = h.env.Vector3
	local id = 0
	local weapons = { "Pellet", "BottleRocket", "RubberBand", "MarbleBomb", "pickle", "Firework", "sponge" }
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
			for _, n in { 101, 102, 111, 115, 141, 150, 167, 201, 203, 212, 999 } do
				game(h, "TargetHit", { n = n, damage = 7, pos = p, shot = 1 })
				game(h, "TargetDown", { n = n, by = slot, how = "shot", pos = p })
			end
			game(h, "BaseDown", { team = 1, by = slot, how = "shot" })
			game(h, "PowerUp", { slot = 1, power = 1 + slot % 5 })
			for _, s in { "coming", "start", "taken", "dropped", "back", "slice", "end" } do
				game(h, "Job", { kind = slot % 2 == 0 and "train" or "jar", state = s, winner = slot % 3 })
			end
			for _, payoff in { "drain", "ballpit", "wake" } do
				game(h, "Op", { state = "stepDone", step = 1, payoff = payoff, time = 8 })
			end
			game(h, "Op", { state = "boss", phase = 1 })
			game(h, "Op", { state = "item", what = "brought", i = 1 })
			game(h, "Op", { state = "golden", slot = slot })
			state:SetAttribute("RedBase", 1 - (frame % 100) / 100)
			state:SetAttribute("BlueBase", 1 - (frame % 80) / 80)
			state:SetAttribute("Pillows", slot % 3)
			state:SetAttribute("BaseHitAt1", h.now)
			slots["1"]:SetAttribute("Batteries", frame % 41)
			game(h, "Pickup", { slot = 1, id = "a", kind = slot % 2 == 0 and "Glue" or "BottleRocket" })
			game(h, "Drop", { id = 1, pos = p, batteries = 3 })
			game(h, "DropTaken", { id = 1, slot = 1 })
			for _, s in { "coming", "start", "taken", "gone" } do
				game(h, "Train", { state = s })
			end
			game(h, "Phase", { phase = "Playing", endsAt = 0 })
			game(h, "Results", { winner = slot % 3, rows = {} })
			game(h, "Reward", { reason = "x", amount = 1 })
			game(h, "Streak", { slot = 1, count = slot })
			game(h, "Notice", { text = "x" })
			for _, m in { "double", "triple", "storm", "payback", "ender", "slipped", "thread", "last", "wingmates", "Hat trick" } do
				game(h, "Moment", { kind = m, slot = 1, other = 2 })
			end
			game(h, "Moment", {})
			game(h, "Secret", { slot = 1, id = "duct", count = 2, total = 6 })
			game(h, "Record", { list = {} })
			game(h, "Nonsense", {})
			game(h, "Shot", nil)
			for _, kind in
				{
					"Shot",
					"ShotEnd",
					"Hit",
					"Down",
					"Results",
					"Bounce",
					"Streak",
					"TargetHit",
					"TargetDown",
					"PowerUp",
					"Job",
					"DropTaken",
				}
			do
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
		Audio.hit(frame % 12)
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
		assert(Sounds.Buses[def.bus] and Sounds.Ranges[def.range], name .. " bus or range")
		assert(def.duck == nil or Sounds.Ducks[def.duck], name .. " duck")
		assert(def.like == nil or (Sounds.Picks[def.like] and Sounds.Picks[def.like][1] > 0), name .. " like")
		assert(def.pitchMin <= def.pitchMax and def.voices >= 1, name .. " numbers")
	end
	for _, w in Sounds.Weapons do
		assert(Sounds.List[w.fire] and Sounds.List[w.own] and (w.boom == "" or Sounds.List[w.boom]), "weapon " .. w.key)
	end
	for _, m in Sounds.Moments do
		assert(m.sound == "" or Sounds.List[m.sound], "moment " .. m.kind)
	end
	for kind, row in Sounds.Smash do
		assert(Sounds.List[row[1]] and row[2] > 0.5 and row[2] < 1.5, "smash " .. kind)
	end
	local kinds =
		"cereal plates teapot cookies duck popcorn vase parcels hats ball fruitbowl crate can umbrella lamp books chess blocks teddy cushion clock gramophone globe candles plant tank gun blimp"
	for kind in string.gmatch(kinds, "%a+") do
		assert(Sounds.Smash[kind], "no sound for " .. kind)
	end
	local Layout = h.require("Shared/Layout")
	for _, list in { Layout.Smash or {}, Layout.Toys or {} } do
		for _, target in list do
			assert(Sounds.Smash[target.kind], "no sound for the layout's " .. target.kind)
		end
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
	assert(count(h.game, "SoundGroup") == 7 and count(h.workspace, "Attachment") <= cap, "leaked instances")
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
	assert(own.PlaybackSpeed > slow * 2 and playing("EngineBoost"), "engine pitch")
	Audio.stopEngine(1)
	h.step(1 / 30, 30)
	assert(Audio.stats().loops == 0, "engines kept running")
	Audio.setVolume("Sfx", 0)
	h.step(1 / 30, 30)
	assert(volume("Engines") == 0 and volume("Key") == 0 and music.Volume > 0.3, "sfx slider")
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
	-- the menu's tracks take turns: near the end of one the next fades in; one that never loads gives its turn away
	local first = playing("music-Menu")
	first.TimeLength, first.TimePosition = 133, 100
	h.step(1 / 30, 30)
	assert(playing("music-Menu2") == nil or playing("music-Menu2").Volume == 0, "changed too early")
	first.TimePosition = 132.5
	h.step(1 / 30, 60)
	local second = playing("music-Menu2")
	assert(second and second.Volume > 0 and first.Volume == 0, "the second menu track")
	second.TimeLength = 0
	h.step(1 / 30, 30 * 14)
	assert(playing("music-Menu3") and playing("music-Menu3").Volume > 0, "stuck on a track that never loads")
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

-- 5. Polish pass: hits climb, the kill sting owns its moment, one Moment at a time, late news is silent
do
	log = {}
	local function heard(name)
		local n, pitch = 0, nil
		for _, e in log do
			if e.name == name then
				n += 1
				pitch = e.pitch
			end
		end
		return n, pitch
	end
	local function close(a, b)
		return a and math.abs(a - b) < 0.005
	end
	local h, Audio, Sounds, state, slots, pilot = boot(true)
	local V = h.env.Vector3
	local service = h.game:GetService("SoundService")
	h.step(1 / 30, 30)
	log = {}

	-- the raw event is silent for your own hits; Audio.hit climbs 3% a step for 8 steps
	game(h, "Hit", { slot = 2, by = 1, damage = 7, pos = V.zero, weapon = "pellet", id = 1 })
	assert(heard("HitMark") == 0, "own hit played from the raw event")
	for streak, want in { [1] = 1, [2] = 1.03, [9] = 1.24, [30] = 1.24 } do
		h.step(1 / 30, 3)
		Audio.hit(streak)
		local _, pitch = heard("HitMark")
		assert(close(pitch, want), "hit pitch at " .. streak)
	end
	Audio.hit(nil)
	Audio.hit(0 / 0)

	-- somebody else's down has no sting; yours has, and ducks the rest for 0.2 s
	game(h, "Down", { slot = 2, by = 4, pos = V.zero })
	h.step(1 / 30, 45)
	assert(heard("Takedown") == 0 and heard("PlaneBurst") == 1, "others' down")
	log = {}
	game(h, "Down", { slot = 2, by = 1, pos = V.zero })
	game(h, "Moment", { kind = "payback", slot = 1, other = 2 })
	game(h, "Moment", { kind = "triple", slot = 1 })
	game(h, "Moment", { kind = "thread", slot = 1 })
	game(h, "Moment", { kind = "storm", slot = 3 })
	assert(heard("Takedown") == 1, "kill sting")
	h.step(1 / 30, 5)
	assert(service:FindFirstChild("World").Volume < Sounds.Buses.World * 0.4, "kill did not duck the fight")
	assert(service:FindFirstChild("Key").Volume == Sounds.Buses.Key, "the kill sting ducked itself")
	assert(heard("MomentTriple") == 0, "moment on top of the kill sting")
	h.step(1 / 30, 25)
	assert(service:FindFirstChild("World").Volume > Sounds.Buses.World * 0.95, "kill duck held too long")
	assert(heard("MomentTriple") == 1 and heard("MomentPayback") == 0 and heard("MomentStorm") == 0, "best own moment only")
	game(h, "Moment", { kind = "wingmates", slot = 3, other = 1 })
	h.step(1 / 30, 10)
	assert(heard("MomentWingmates") == 1, "wingmates counts for both")

	-- a gold pickup has its own sound
	local spots = h.require("Shared/Layout").Pickups
	local plain
	for _, spot in spots do
		plain = plain or (not spot.bonus and spot)
	end
	game(h, "Pickup", { slot = 1, id = spots[1].id, kind = "rocket" })
	assert(heard("PickupGold") == 1 and heard("PickupWeapon") == 0, "gold pickup")
	game(h, "Pickup", { slot = 1, id = plain.id, kind = "rocket" })
	assert(heard("PickupGold") == 1 and heard("PickupWeapon") == 1, "plain pickup")

	-- late news
	log = {}
	game(h, "Spawn", { slot = 1, late = true })
	game(h, "TargetDown", { n = 141, by = 1, pos = V.zero, late = true })
	game(h, "Train", { state = "coming", late = true })
	game(h, "Shot", { slot = 2, weapon = "marble", origin = V.zero, dir = V.xAxis, id = "t", late = true })
	assert(#log == 0, "late event made a sound")
	game(h, "ShotEnd", { id = "t", pos = V.zero, hit = 3 })
	assert(heard("MarbleBoom") == 1, "late marble is forgotten")

	-- the dome over the train's prize
	log = {}
	local train = h.env.Instance.new("Folder")
	train.Name = "Train"
	train:SetAttribute("OpensAt", 0)
	train.Parent = state
	h.step(1 / 30, 10)
	train:SetAttribute("OpensAt", h.epoch + h.now + 2)
	h.step(1 / 30, 45)
	assert(heard("DomePop") == 0, "dome early")
	h.step(1 / 30, 60)
	assert(heard("DomePop") == 1, "dome pop")
	train:SetAttribute("OpensAt", h.epoch + h.now + 2)
	h.step(1 / 30, 10)
	train:SetAttribute("OpensAt", 0)
	h.step(1 / 30, 90)
	assert(heard("DomePop") == 1, "dome of a train that left")

	-- the pilot's own state
	log = {}
	pilot.state = { rollTime = 0, boost = 0.5, stun = 0 }
	h.step(1 / 30)
	pilot.state.rollTime, pilot.state.boost, pilot.state.stun = 0.5, 0, 0.6
	h.step(1 / 30)
	pilot.state.rollTime, pilot.state.stun = 0.4, 0.5
	h.step(1 / 30, 20)
	assert(heard("Roll") == 1 and heard("BoostEmpty") == 1 and heard("CrashOwn") == 1, "pilot cues")

	-- five things break at once: a crash, not a roar, and yours is the one you hear
	h.step(1 / 30, 60)
	log = {}
	for i = 1, 5 do
		game(h, "TargetDown", { n = 110 + i, by = 2, how = "splash", pos = V.new(i, 0, 0) })
		game(h, "TargetDown", { n = 210 + i, by = 2, how = "splash", pos = V.new(i, 0, 0) })
		Audio.at("SmashSqueak", V.new(i, 0, 0))
		Audio.at("SmashCrockery", V.new(i, 0, 0))
		h.step(1 / 30, 3)
		assert(Audio.stats().shots <= Sounds.BusVoices.Smash, "too many crashes at once")
	end
	assert(#log >= 6, "crashes missing")
	h.step(1 / 30, 60)
	log = {}
	game(h, "TargetDown", { n = 212, by = 1, how = "ram", pos = V.zero })
	local _, pitch = heard("ToyPop")
	assert(pitch and pitch > 1.2, "a boat pops higher than a tank")
	game(h, "TargetDown", { n = 101, by = 1, how = "shot", pos = V.zero })
	assert(#log == 1, "a base has its own event")

	-- what your shots land on
	log = {}
	state:SetAttribute("Pillows", 0)
	game(h, "TargetHit", { n = 102, damage = 7, pos = V.zero, shot = 1 })
	state:SetAttribute("Pillows", 2)
	game(h, "TargetHit", { n = 102, damage = 7, pos = V.zero, shot = 2 })
	game(h, "TargetHit", { n = 111, damage = 7, pos = V.zero, shot = 3 })
	game(h, "TargetHit", { n = 145, damage = 7, pos = V.zero, shot = 4 })
	assert(heard("BaseHit") == 1 and heard("PillowHit") == 1 and heard("ToyHit") == 1 and #log == 3, "target hits")
	game(h, "Hit", { slot = 1, by = 0, damage = 5, pos = V.zero, weapon = "cork" })
	assert(heard("CorkHit") == 1 and heard("HitTaken") == 0, "cork")
	game(h, "Shot", { slot = 0, weapon = "cork", from = 111, origin = V.new(0, 0, 50), dir = -V.zAxis, id = 5000 })
	assert(heard("Cork") == 1 and heard("Whiz") == 0, "cork shot")

	-- bases: the first look is silent, each stage once, the last one is called, repairs are silent
	h.step(1 / 30, 60)
	log = {}
	state:SetAttribute("Pillows", 0)
	state:SetAttribute("RedBase", 0.9)
	state:SetAttribute("BlueBase", 0.6)
	state:SetAttribute("BaseHitAt1", 10)
	h.step(1 / 30, 30)
	assert(#log == 0, "first look at the bars made a sound")
	state:SetAttribute("RedBase", 0.7)
	state:SetAttribute("BaseHitAt1", 11)
	h.step(1 / 30, 30)
	assert(heard("BaseStage") == 1 and heard("BaseAlarm") == 1 and heard("BreakingOurs") == 0, "first stage")
	state:SetAttribute("BaseHitAt1", 12)
	state:SetAttribute("RedBase", 0.72)
	state:SetAttribute("BlueBase", 0.2)
	h.step(1 / 30, 30)
	assert(heard("BaseStage") == 2 and heard("BreakingTheirs") == 1 and heard("BaseAlarm") == 1, "their base is breaking")
	state:SetAttribute("RedBase", 0.24)
	state:SetAttribute("Pillows", 1)
	h.step(1 / 30, 30)
	assert(heard("BreakingOurs") == 1 and heard("PillowsUp") == 1, "ours, and pillows")
	state:SetAttribute("Pillows", 0)
	h.step(1 / 30, 10)
	assert(heard("PillowsUp") == 1, "pillows going away")

	-- batteries climb with the bar; POWER UP is the end of the climb
	slots["1"]:SetAttribute("Batteries", 0)
	h.step(1 / 30, 10)
	log = {}
	slots["1"]:SetAttribute("Batteries", 1)
	h.step(1 / 30, 15)
	local n1, low = heard("Battery")
	slots["1"]:SetAttribute("Batteries", 9)
	h.step(1 / 30, 30)
	local n2, high = heard("Battery")
	assert(n1 == 1 and n2 == 5 and high > low + 0.4, "battery climb")
	for i = 3, #log do
		assert(log[i].pitch > log[i - 1].pitch, "battery run goes up")
	end
	slots["1"]:SetAttribute("Batteries", 4) -- shot down
	h.step(1 / 30, 15)
	assert(heard("Battery") == 5, "losing batteries")
	game(h, "PowerUp", { slot = 2, power = 2 })
	game(h, "PowerUp", { slot = 1, power = 2 })
	h.step(1 / 30, 30)
	game(h, "PowerUp", { slot = 1, power = 3 })
	assert(heard("PowerUp") == 2 and select(2, heard("PowerUp")) > 1.05, "power up")
	h.step(1 / 30, 30)
	game(h, "PowerUp", { slot = 1, power = 5 })
	assert(heard("PowerMax") == 1, "power 5")
	slots["1"]:SetAttribute("Batteries", 40)
	h.step(1 / 30, 30)
	local top = heard("Battery")
	game(h, "DropTaken", { id = 3, slot = 1 })
	assert(heard("Battery") == top + 1, "bundle on a full bar")

	-- jobs
	log = {}
	game(h, "Job", { kind = "jar", state = "coming" })
	game(h, "Job", { kind = "jar", state = "end", winner = 1 })
	game(h, "Job", { kind = "jar", state = "end", winner = 2 })
	game(h, "Job", { kind = "jar", state = "end", winner = 0 })
	assert(heard("JobComing") == 1 and heard("JobWon") == 1 and heard("JobLost") == 1 and heard("JobNobody") == 1, "jobs")

	-- last ten seconds, then the end beat; a level gained rings after it
	log = {}
	h.receive("Profile", { level = 3 })
	state:SetAttribute("EndsAt", h.epoch + h.now + 12)
	state:SetAttribute("Phase", "Finale")
	h.step(1 / 30, 30 * 12)
	assert(heard("Countdown") == 7 and heard("CountdownLast") == 3, "count")
	state:SetAttribute("Phase", "Results")
	game(h, "Results", { winner = 1 })
	h.receive("Profile", { level = 4 })
	h.step(1 / 30, 60)
	assert(heard("Win") == 1 and heard("LevelUp") == 0, "end beat")
	h.step(1 / 30, 60)
	assert(heard("LevelUp") == 1, "level up after the beat")
	log = {}
	game(h, "BaseDown", { team = 2, by = 1, how = "shot" })
	game(h, "Moment", { kind = "ko", slot = 1 })
	game(h, "Results", { winner = 1, ko = true })
	h.step(1 / 30, 30)
	assert(heard("KnockOut") == 1 and heard("Win") == 0, "the crash goes first")
	h.step(1 / 30, 30)
	assert(heard("Win") == 1 and #log == 2, "then the fanfare")
	game(h, "Secret", { slot = 1, id = "duct", count = 1, total = 6 })
	assert(heard("SecretFound") == 1, "secret")
	assert(#h.errors == 0, h.errors[1])

	-- borrowed sounds: one approved Moment covers the family, each higher than the last
	local h2, _, Sounds2 = boot(false, function(c)
		c.List.MomentMedal.id = "rbxassetid://test-one"
	end)
	h2.step(1 / 30, 5)
	local last = 0
	for _, m in Sounds2.Moments do
		if m.sound == "" then
			continue
		end
		log = {}
		game(h2, "Moment", { kind = m.kind, slot = 1 })
		h2.step(1 / 30, 40)
		local n, pitch = heard("one")
		assert(n == 1 and pitch > last, "moment family " .. m.kind)
		last = pitch
	end
end

-- 6. FIGHT.md: a tick for every hit, a missile that beeps faster as it comes, the brake, and a whoosh for getting away
do
	local said, braking = {}, false
	local Threat = {
		missile = nil,
		rollNow = false,
		on = function(kind, fn)
			said[kind] = fn
		end,
	}
	local h, Audio, Sounds, _, _, pilot = boot(true, nil, {
		Threat = Threat,
		RemotePlanes = {
			braking = function()
				return braking
			end,
		},
	})
	local function heard(name)
		local n, pitches = 0, {}
		for _, e in log do
			if e.name == name then
				n += 1
				table.insert(pitches, e.pitch)
			end
		end
		return n, pitches
	end
	h.step(1 / 60, 30)
	log = {}
	-- three in one frame are three ticks, each higher, within a sixth of a second
	for i = 1, 3 do
		Audio.hit(i)
	end
	h.step(1 / 60, 10)
	local n, up = heard("HitMark")
	assert(n == 3 and up[1] < up[2] and up[2] < up[3], `ticks: {n}`)
	log = {}
	for i = 1, 20 do
		Audio.hit(i)
		h.step(1 / 60, 7)
	end
	assert(heard("HitMark") == 20, "a tick was lost in a steady stream")

	-- the beeps are Threat's to give
	local function beeps(studs, now)
		h.step(1 / 60, 60)
		Threat.missile, Threat.rollNow = studs, now == true
		log = {}
		h.step(1 / 60, 120)
		return (heard("RocketWarning"))
	end
	h.receive("Game", "Shot", { slot = 2, weapon = "rocket", origin = h.env.Vector3.zero, dir = h.env.Vector3.xAxis, id = "r", target = 1 })
	assert(beeps(nil) == 0, "beeps without a missile")
	local far, mid, near, roll = beeps(200), beeps(110), beeps(20), beeps(55, true)
	assert(far >= 3 and mid > far and near > mid and roll >= near, `beeps in 2 s: {far} {mid} {near} {roll}`)
	assert(beeps(nil) == 0, "still beeping after it was shaken")

	log = {}
	h.receive("Game", "Moment", { kind = "slipped", slot = 1 })
	h.step(1 / 60, 60)
	assert(heard("BoostStart") == 1 and heard("MomentSlipped") == 1, "slipped")
	log = {}
	said.overshot(2)
	h.step(1 / 60, 60)
	assert(heard("BoostStart") == 1 and heard("MomentSlipped") == 1, "overshot")
	log = {}
	h.receive("Game", "Moment", { kind = "slipped", slot = 3 })
	h.step(1 / 60, 60)
	assert(#log == 0, "somebody else got away")

	pilot.state = { rollTime = 0, boost = 0.5, stun = 0 }
	h.step(1 / 60)
	braking = true
	h.step(1 / 60, 40)
	assert(heard("BoostEmpty") == 1, "one puff for the brake")
	assert(#h.errors == 0, h.errors[1])
end

-- 7. Missions: jets, the big moments, the music of a map, its boss and a film
do
	local h, Audio, Sounds, state, slots = boot(true)
	local function heard(name)
		local n = 0
		for _, e in log do
			n += if e.name == name then 1 else 0
		end
		return n
	end
	for _, w in Sounds.Weapons do
		for _, name in { w.fire, w.own, w.boom } do
			assert(name == "" or Sounds.List[name], "weapon sound " .. name)
		end
	end
	for payoff, rows in Sounds.Payoffs do
		for _, row in rows do
			assert(Sounds.List[row[2]], "payoff " .. payoff)
		end
	end
	for _, op in h.require("Shared/Config/Ops").Operations do
		for _, step in op.steps do
			assert(Sounds.Payoffs[step.payoff] or step.payoff == "sign", "no sound for " .. step.payoff)
		end
	end
	local op = h.env.Instance.new("Folder")
	op.Name = "Op"
	op:SetAttribute("Phase", 0)
	op.Parent = state
	state:SetAttribute("Mode", "Op")
	state:SetAttribute("Map", "Museum")
	log = {}
	h.step(1 / 30, 10)
	assert(heard("music-Museum") == 1, "museum music")
	log = {}
	game(h, "Op", { state = "stepDone", step = 2, id = "egg", payoff = "wake", time = 6 })
	h.step(1 / 30, 60)
	assert(heard("StepDone") == 1 and heard("BossRoar") == 0, "step done")
	h.step(1 / 30, 75)
	assert(heard("BossRoar") == 1, "he wakes")
	op:SetAttribute("Phase", 1)
	log = {}
	game(h, "Op", { state = "boss", phase = 1, id = "stomp", name = "Rexy", text = "" })
	h.step(1 / 30, 60)
	assert(heard("BossWarning") == 1 and heard("BossRoar") == 1 and heard("music-Boss") == 1, "boss")
	log = {}
	Audio.film("FilmAttack")
	state:SetAttribute("Phase", "Briefing")
	op:SetAttribute("Phase", 0)
	h.step(1 / 30, 30)
	assert(heard("music-FilmAttack") == 1 and heard("music-Museum") == 0, "the match cut into the film")
	Audio.film(nil)
	h.step(1 / 30, 10)
	assert(heard("music-Museum") == 1, "after the film")
	log = {}
	game(h, "Op", { state = "stepDone", step = 3, payoff = "drain", time = 8 })
	game(h, "OpResults", { success = true })
	h.step(1 / 30, 200)
	assert(heard("DrainGlug") == 0, "glugs in the ending")

	local V = h.env.Vector3
	slots["1"]:SetAttribute("PlaneId", "talon")
	slots["2"]:SetAttribute("PlaneId", "manta")
	h.step(1 / 30, 10)
	log = {}
	for _ = 1, 30 do
		Audio.engine(1, V.zero, 0.1, true)
		Audio.engine(2, V.new(30, 0, 0), 0.5, false)
		Audio.engine(3, V.new(40, 0, 0), 0.5, false)
		h.step(1 / 30)
	end
	assert(heard("JetCruise") == 1 and heard("JetIdle") == 1 and heard("JetBurner") == 1 and heard("JetOther") == 1, "jets")
	assert(heard("EngineOther") == 1 and heard("EngineOwn") == 0, "and the others")
	assert(#h.errors == 0, h.errors[1])

	-- a loop with no id of its own borrows one, with its steady part and pitch
	local h2, Audio2, _, _, slots2 = boot(false, function(c)
		c.List.EngineBoost.id = "rbxassetid://test-dryer"
	end)
	slots2["1"]:SetAttribute("PlaneId", "arrow")
	h2.step(1 / 30, 10)
	log = {}
	for _ = 1, 10 do
		Audio2.engine(1, h2.env.Vector3.zero, 1, false)
		h2.step(1 / 30)
	end
	assert(heard("dryer") == 1 and #h2.errors == 0, h2.errors[1] or "borrowed loop")
end
print("audio ok")
