--!strict
-- All sound on this client: one pool of voices, the bus mix, ducking, engines, music, and the cues for `Game` events.
-- Slots and numbers: Shared/Config/Sounds. A slot whose id is "" returns at once and creates nothing.
--
-- Audio.play(name, opts?)                    2D
-- Audio.at(name, position, opts?)            3D, one-shot
-- Audio.loop(key, name, position?, opts?)    call every frame while it should sound; it fades out when you stop
-- Audio.stopLoop(key)
-- Audio.engine(slot, position, speed01, boosting) / Audio.stopEngine(slot)     every frame per plane
-- Audio.shot(weapon)                         your own trigger pull, at once; the server's echo is then ignored
-- Audio.threat(id, distance)                 optional: real distance of a rocket chasing you, for the warning beeps
-- Audio.music(name?)                         nil = silence. Follows the match by itself; a call holds until the next change
-- Audio.setVolume(bus, 0..1)                 "Master", "Music", "Sfx" (all but music), or one bus from Config
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Layout = require(ReplicatedStorage.Shared.Layout)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

export type Options = { volume: number?, pitch: number?, priority: number? }
type Voice = {
	mount: Attachment,
	sound: Sound,
	id: string, -- the asset it has loaded
	name: string, -- "" = free
	loop: boolean,
	priority: number,
	startedAt: number,
	endsAt: number,
}
type Loop = {
	name: string,
	def: Sounds.SoundDef,
	position: Vector3?,
	volume: number,
	pitch: number,
	at: number, -- last refresh
	level: number, -- fade, 0..1
	rank: number,
	wanted: boolean,
	voice: Voice?,
	distance: number, -- engines: for the fly-by
	closing: number,
}
type Deck = { sound: Sound, level: number, goal: number, volume: number }

local Audio = {}

local user: { [string]: number } = { Master = 1, Sfx = 1 }
for bus in Sounds.Buses do
	user[bus] = 1
end

local groups: { [string]: SoundGroup } = {}
local ducked: { [string]: number } = {}
local duckEnds: { [string]: number } = {}
local voices: { Voice } = {}
local loops: { [string]: Loop } = {}
local lastPlayed: { [string]: number } = {}
local warned: { [string]: boolean } = {}
local emitter: Part? = nil
local flat: Folder? = nil
local ear = Vector3.zero
local clock = 0
local random = Random.new()

-- Mix ---------------------------------------------------------------------------------------------

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end

local function group(bus: string): SoundGroup
	local found = groups[bus]
	if found then
		return found
	end
	local made = Instance.new("SoundGroup")
	made.Name = bus
	groups[bus] = made
	ducked[bus] = 1
	made.Volume = Sounds.Buses[bus] * user[bus] * user.Master * (if bus == "Music" then 1 else user.Sfx)
	made.Parent = SoundService
	return made
end

local function mix(dt: number)
	for bus, made in groups do
		local goal = 1
		for profile, ends in duckEnds do
			if clock < ends then
				goal = math.min(goal, Sounds.Ducks[profile][bus] or 1)
			end
		end
		local now = ducked[bus]
		if goal < now then
			now = math.max(goal, now - dt / Sounds.DuckAttack)
		else
			now = math.min(goal, now + dt / Sounds.DuckRelease)
		end
		ducked[bus] = now
		local volume = Sounds.Buses[bus] * user[bus] * user.Master * now * (if bus == "Music" then 1 else user.Sfx)
		if math.abs(made.Volume - volume) > 0.001 then
			made.Volume = volume
		end
	end
end

function Audio.setVolume(bus: string, volume: number)
	if user[bus] and finite(volume) then
		user[bus] = math.clamp(volume, 0, 1)
	end
end

-- Voices ------------------------------------------------------------------------------------------

local function definition(name: string): Sounds.SoundDef?
	local def = Sounds.List[name]
	if not def then
		if not warned[name] and RunService:IsStudio() then
			warn("Audio: no sound called " .. name)
		end
		warned[name] = true
		return nil
	end
	return def
end

local function release(voice: Voice)
	voice.sound:Stop()
	voice.name = ""
	voice.loop = false
end

-- A free voice, best one that already has this sound loaded; or a new one while the pool is small.
local function freeVoice(id: string): Voice?
	local found: Voice? = nil
	for _, voice in voices do
		if voice.name == "" then
			if voice.id == id then
				return voice
			end
			found = found or voice
		end
	end
	if found then
		return found
	end
	if #voices >= Sounds.ShotVoices + Sounds.LoopVoices then
		return nil
	end
	local part = emitter
	if not part then
		part = Instance.new("Part")
		part.Name = "AudioEmitter"
		part.Size = Vector3.one
		part.CFrame = CFrame.identity
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Parent = workspace
		emitter = part
		flat = Instance.new("Folder")
		flat.Name = "Audio2D"
		flat.Parent = SoundService
	end
	local mount = Instance.new("Attachment")
	mount.Parent = part
	local sound = Instance.new("Sound")
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Parent = mount
	local voice: Voice = { mount = mount, sound = sound, id = "", name = "", loop = false, priority = 0, startedAt = 0, endsAt = 0 }
	table.insert(voices, voice)
	return voice
end

local function begin(voice: Voice, name: string, def: Sounds.SoundDef, position: Vector3?, volume: number, pitch: number, loop: boolean)
	local sound = voice.sound
	voice.name = name
	voice.loop = loop
	voice.startedAt = clock
	local parent: Instance = if position then voice.mount else flat :: Folder
	if sound.Parent ~= parent then
		sound.Parent = parent
	end
	if position then
		voice.mount.Position = position -- the emitter part sits at the origin
		local range = Sounds.Ranges[def.range]
		sound.RollOffMinDistance = range.min
		sound.RollOffMaxDistance = range.max
	end
	if voice.id ~= def.id then
		voice.id = def.id
		sound.SoundId = def.id
	end
	sound.SoundGroup = group(def.bus)
	sound.Looped = loop
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound:Play()
end

local function oneShot(name: string, position: Vector3?, opts: Options?): boolean
	local def = definition(name)
	if not def or def.id == "" then
		return false
	end
	local last = lastPlayed[name]
	if last and clock - last < def.cooldown then
		return false
	end
	local priority = (opts and opts.priority) or def.priority
	if position then
		local far = (position - ear).Magnitude / Sounds.Ranges[def.range].max
		if not (far < 1) then -- also drops NaN
			return false
		end
		priority -= 10 * far
	end

	local playing, same, sameOldest, weakest = 0, 0, nil :: Voice?, nil :: Voice?
	for _, voice in voices do
		if voice.name ~= "" and not voice.loop then
			playing += 1
			if voice.name == name then
				same += 1
				if not sameOldest or voice.startedAt < sameOldest.startedAt then
					sameOldest = voice
				end
			end
			if
				not weakest
				or voice.priority < weakest.priority
				or (voice.priority == weakest.priority and voice.startedAt < weakest.startedAt)
			then
				weakest = voice
			end
		end
	end
	local voice: Voice?
	if same >= def.voices then
		voice = sameOldest
	elseif playing >= Sounds.ShotVoices then
		voice = if weakest and weakest.priority <= priority then weakest else nil
	else
		voice = freeVoice(def.id)
	end
	if not voice then
		return false
	end
	if voice.name ~= "" then
		release(voice)
	end

	local pitch = random:NextNumber(def.pitchMin, def.pitchMax) * ((opts and opts.pitch) or 1)
	pitch = math.clamp(pitch, 0.25, 3)
	local length = def.length / pitch
	voice.priority = priority
	voice.endsAt = clock + length + 0.1
	begin(voice, name, def, position, def.volume * ((opts and opts.volume) or 1), pitch, false)
	lastPlayed[name] = clock
	if def.duck then
		duckEnds[def.duck] = math.max(duckEnds[def.duck] or 0, clock + length)
	end
	return true
end

function Audio.play(name: string, opts: Options?): boolean
	return oneShot(name, nil, opts)
end

function Audio.at(name: string, position: Vector3, opts: Options?): boolean
	if typeof(position) ~= "Vector3" then
		return false
	end
	return oneShot(name, position, opts)
end

-- Loops: whoever wants one refreshes it each frame. Only the most important few get a voice. -------

local function refresh(key: string, name: string, position: Vector3?, volume: number, pitch: number): Loop?
	local def = definition(name)
	if not def or def.id == "" then
		return nil
	end
	local known: Loop? = loops[key]
	if known and known.name ~= name then
		if known.voice then
			release(known.voice)
		end
		known = nil
	end
	local loop: Loop
	if known then
		loop = known
	else
		loop = {
			name = name,
			def = def :: Sounds.SoundDef,
			position = position,
			volume = volume,
			pitch = pitch,
			at = clock,
			level = 0,
			rank = 0,
			wanted = false,
			voice = nil,
			distance = math.huge,
			closing = 0,
		} :: any
		loops[key] = loop
	end
	loop.position = position
	loop.volume = volume
	loop.pitch = pitch
	loop.at = clock
	return loop
end

function Audio.loop(key: string, name: string, position: Vector3?, opts: Options?)
	refresh(key, name, position, (opts and opts.volume) or 1, (opts and opts.pitch) or 1)
end

function Audio.stopLoop(key: string)
	local loop = loops[key]
	if loop then
		loop.at = -math.huge
	end
end

local ranked: { Loop } = {}
local function rankLoops()
	table.clear(ranked)
	for _, loop in loops do
		loop.wanted = false
		if clock - loop.at <= Sounds.LoopTimeout then
			local far = 0
			if loop.position then
				far = (loop.position - ear).Magnitude / Sounds.Ranges[loop.def.range].max
			end
			if far < 1 then
				loop.rank = loop.def.priority - 100 * far + (if loop.voice then 6 else 0) -- a playing loop keeps its place
				table.insert(ranked, loop)
			end
		end
	end
	table.sort(ranked, function(a: Loop, b: Loop)
		return a.rank > b.rank
	end)
	for i = 1, math.min(#ranked, Sounds.LoopVoices) do
		ranked[i].wanted = true
	end
end

local function updateLoops(dt: number)
	local held = 0
	for _, loop in loops do
		if loop.voice then
			held += 1
		end
	end
	for key, loop in loops do
		local fresh = clock - loop.at <= Sounds.LoopTimeout
		local wanted = fresh and loop.wanted
		if wanted and not loop.voice and held < Sounds.LoopVoices then
			local voice = freeVoice(loop.def.id)
			if voice then
				held += 1
				loop.voice = voice
				loop.level = 0
				begin(voice, loop.name, loop.def, loop.position, 0, loop.pitch, true)
			end
		end
		local voice = loop.voice
		if voice then
			local step = dt / Sounds.LoopFade
			loop.level = math.clamp(loop.level + (if wanted then step else -step), 0, 1)
			if loop.level <= 0 and not wanted then
				release(voice)
				loop.voice = nil
				held -= 1
			else
				if loop.position then
					voice.mount.Position = loop.position
				end
				voice.sound.Volume = loop.def.volume * loop.volume * loop.level
				voice.sound.PlaybackSpeed = math.clamp(loop.pitch, 0.25, 3)
			end
		end
		if not fresh and not loop.voice then
			loops[key] = nil
		end
	end
end

-- Who am I ----------------------------------------------------------------------------------------

local state: Instance? = nil
local mine: Instance? = nil
local mySlot: number? = nil
local lookAt = 0

local function findSlot()
	local player = Players.LocalPlayer
	local slots = state and state:FindFirstChild("Slots")
	if not player or not slots then
		mine, mySlot = nil, nil
		return
	end
	if mine and mine.Parent == slots and mine:GetAttribute("UserId") == player.UserId then
		return
	end
	mine, mySlot = nil, nil
	for _, slot in slots:GetChildren() do
		if slot:GetAttribute("UserId") == player.UserId then
			mine, mySlot = slot, tonumber(slot.Name)
			return
		end
	end
end

-- Engines -----------------------------------------------------------------------------------------

local engineKeys: { [number]: string } = {}
local ownPitch, ownSpeedAt = 0, 0
local ownBoosting = false
local OWN, BOOST = "engine-own", "engine-boost"

local function span(range: { number }, t: number): number
	return range[1] + (range[2] - range[1]) * t
end

function Audio.engine(slot: number, position: Vector3, speed01: number, boosting: boolean)
	local tune = Sounds.Engine
	local speed = if finite(speed01) then math.clamp(speed01, 0, 1) else 0
	if slot == mySlot then
		if boosting and not ownBoosting then
			oneShot("BoostStart", nil, nil)
		end
		ownBoosting = boosting
		local pitch = span(tune.ownPitch, speed) * (if boosting then tune.boostPitch else 1)
		local dt = clock - ownSpeedAt
		ownSpeedAt = clock
		ownPitch = if dt > 0.5 then pitch else ownPitch + (pitch - ownPitch) * math.min(1, dt * tune.response)
		refresh(OWN, "EngineOwn", nil, span(tune.ownVolume, speed), ownPitch)
		if boosting then
			refresh(BOOST, "EngineBoost", nil, 1, 1)
		else
			Audio.stopLoop(BOOST)
		end
		return
	end
	local key = engineKeys[slot]
	if not key then
		key = "engine" .. slot
		engineKeys[slot] = key
	end
	local old = loops[key]
	local dt = if old then clock - old.at else 0
	local loop = refresh(key, "EngineOther", position, span(tune.otherVolume, speed), 1)
	local distance = (position - ear).Magnitude
	if not loop then
		return
	end
	if dt > 0 and dt < 0.3 and loop.distance < math.huge then
		local before = loop.closing
		loop.closing += ((loop.distance - distance) / dt - before) * math.min(1, dt * 12)
		if before > 0 and loop.distance < distance and distance < tune.flyByDistance and before > tune.flyBySpeed then
			oneShot("FlyBy", position, nil)
			loop.closing = 0
		end
	elseif dt >= 0.3 then
		loop.closing = 0
	end
	if dt > 0 or loop.distance == math.huge then
		loop.distance = distance
	end
	local doppler = 1 + math.clamp(loop.closing / tune.dopplerSpeed, -tune.doppler, tune.doppler)
	loop.pitch = span(tune.otherPitch, speed) * (if boosting then tune.boostPitch else 1) * doppler
end

function Audio.stopEngine(slot: number)
	if slot == mySlot then
		Audio.stopLoop(OWN)
		Audio.stopLoop(BOOST)
		ownBoosting = false
	end
	local key = engineKeys[slot]
	if key then
		Audio.stopLoop(key)
	end
end

-- Music -------------------------------------------------------------------------------------------

local decks: { Deck } = {}
local deck = 1
local track: string? = nil -- the one really playing

function Audio.music(name: string?)
	local tracks: { [string]: Sounds.MusicDef } = Sounds.Music
	local seen = 0
	while name and (not tracks[name] or tracks[name].id == "") do
		name = if tracks[name] then tracks[name].fallback else nil
		seen += 1
		if seen > 4 then
			name = nil
		end
	end
	if name == track then
		return
	end
	track = name
	if decks[deck] then
		decks[deck].goal = 0
	end
	if not name then
		return
	end
	if #decks == 0 then
		for i = 1, 2 do
			local sound = Instance.new("Sound")
			sound.Name = "Music" .. i
			sound.Looped = true
			sound.Volume = 0
			sound.SoundGroup = group("Music")
			sound.Parent = SoundService
			decks[i] = { sound = sound, level = 0, goal = 0, volume = 0 }
		end
	end
	deck = 3 - deck
	local next = decks[deck]
	next.sound:Stop()
	next.sound.SoundId = tracks[name].id
	next.sound.Volume = 0
	next.volume = tracks[name].volume
	next.level = 0
	next.goal = 1
	next.sound:Play()
end

local function updateMusic(dt: number)
	for _, d in decks do
		if d.level ~= d.goal then
			local step = dt / Sounds.MusicFade
			d.level = if d.goal > d.level then math.min(d.goal, d.level + step) else math.max(d.goal, d.level - step)
			d.sound.Volume = d.volume * d.level
			if d.level == 0 and d.goal == 0 then
				d.sound:Stop()
			end
		end
	end
end

-- Weapons and the rocket warning ------------------------------------------------------------------

type Weapon = { key: string, fire: string, own: string, boom: string }
type Threat = { distance: number, since: number, reportedAt: number }
local weaponCache: { [string]: Weapon } = {}
local shots: { [any]: { weapon: Weapon, at: number } } = {} -- live shots that end with a bang
local threats: { [any]: Threat } = {}
local lastBeep = 0
local predicts = false -- the trigger code calls Audio.shot itself

local function weaponOf(id: any): Weapon
	local name = if type(id) == "string" then id else ""
	local found = weaponCache[name]
	if not found then
		local lower = string.lower(name)
		for _, weapon in Sounds.Weapons do
			if string.find(lower, weapon.key, 1, true) then
				found = weapon
				break
			end
		end
		weaponCache[name] = found
	end
	return found
end

function Audio.shot(weapon: string)
	predicts = true
	oneShot(weaponOf(weapon).own, nil, nil)
end

function Audio.threat(id: any, distance: number)
	local threat = threats[id]
	if threat and finite(distance) then
		threat.distance = distance
		threat.reportedAt = clock
	end
end

local function updateWarning()
	local tune = Sounds.Warning
	local nearest = math.huge
	for id, threat in threats do
		if clock - threat.since > tune.timeout then
			threats[id] = nil
		else
			nearest = math.min(nearest, math.max(0, threat.distance - (clock - threat.reportedAt) * tune.speed))
		end
	end
	if nearest == math.huge then
		return
	end
	local close = 1 - math.clamp(nearest / tune.far, 0, 1)
	if clock - lastBeep >= tune.slow + (tune.fast - tune.slow) * close then
		lastBeep = clock
		oneShot("RocketWarning", nil, { pitch = 1 + (tune.pitch - 1) * close })
	end
end

-- `Game` events -----------------------------------------------------------------------------------

local function near(name: string, position: any)
	if typeof(position) == "Vector3" then
		oneShot(name, position, nil)
	end
end

local function teamOf(slot: number): number
	return if slot % 2 == 1 then 1 else 2
end

local on: { [string]: (data: any) -> () } = {}

function on.Shot(data)
	local weapon = weaponOf(data.weapon)
	local own = mySlot ~= nil and data.slot == mySlot
	if own then
		if not predicts then
			oneShot(weapon.own, nil, nil)
		end
	else
		near(weapon.fire, data.origin)
	end
	if data.id ~= nil and weapon.boom ~= "" then
		shots[data.id] = { weapon = weapon, at = clock }
	end
	if own or not mySlot or typeof(data.origin) ~= "Vector3" then
		return
	end
	local away = (data.origin - ear).Magnitude
	if data.target == mySlot and data.id ~= nil then
		threats[data.id] = { distance = away, since = clock, reportedAt = clock }
	elseif
		weapon.boom == ""
		and typeof(data.dir) == "Vector3"
		and away < Sounds.Whiz.range
		and type(data.slot) == "number"
		and teamOf(data.slot) ~= teamOf(mySlot)
	then
		local along = (ear - data.origin):Dot(data.dir)
		local closest = data.origin + data.dir * along
		if along > 0 and (closest - ear).Magnitude < Sounds.Whiz.distance then
			oneShot("Whiz", closest, nil)
		end
	end
end

function on.ShotEnd(data)
	if data.id == nil then
		return
	end
	local shot = shots[data.id]
	shots[data.id] = nil
	threats[data.id] = nil
	if shot then
		near(shot.weapon.boom, data.pos)
	elseif data.hit == true or (type(data.hit) == "number" and data.hit > 0) then
		near("PlaneHit", data.pos)
	elseif typeof(data.normal) == "Vector3" then
		near("PelletHit", data.pos)
	end
end

function on.Hit(data)
	if not mySlot then
		return
	end
	if data.slot == mySlot then
		oneShot("HitTaken", nil, nil)
	elseif data.by == mySlot then
		oneShot("HitMark", nil, nil)
	end
end

function on.Down(data)
	near("PlaneBurst", data.pos)
	if not mySlot then
		return
	end
	if data.slot == mySlot then
		table.clear(threats)
		oneShot("DownOwn", nil, nil)
	elseif data.by == mySlot then
		oneShot("Takedown", nil, nil)
	elseif data.assist == mySlot or (type(data.assist) == "table" and table.find(data.assist, mySlot)) then
		oneShot("Assist", nil, nil)
	end
end

function on.Spawn(data)
	if mySlot and data.slot == mySlot then
		table.clear(threats)
		oneShot("Launch", nil, nil)
	end
end

function on.Capture(data)
	if mySlot and (data.team == 1 or data.team == 2) then
		oneShot(if data.team == teamOf(mySlot) then "CaptureOurs" else "CaptureTheirs", nil, nil)
	end
end

function on.Pickup(data)
	if mySlot and data.slot == mySlot then
		local kind = if type(data.kind) == "string" then string.lower(data.kind) else ""
		local repair = string.find(kind, "glue", 1, true) or string.find(kind, "repair", 1, true)
		oneShot(if repair then "PickupRepair" else "PickupWeapon", nil, nil)
	end
end

function on.DropTaken(data)
	if mySlot and data.slot == mySlot then
		oneShot("PartsGrab", nil, nil)
	end
end

function on.Train(data)
	if not mySlot then
		return
	end
	if data.state == "coming" then
		oneShot("TrainWhistle", nil, nil)
	elseif data.state == "taken" then
		oneShot("TrainPrize", nil, nil)
	end
end

-- Heard from the middle of its room, so events two rooms away stay out of the way.
function on.RoomEvent(data)
	local centre: Vector3? = nil
	for _, room in Layout.Rooms do
		if room.id == data.room then
			centre = (room.min + room.max) / 2
		end
	end
	near(if not data.on then "RoomEventOff" else Sounds.RoomEvents[data.kind] or "Notice", centre)
end

function on.Results(data)
	if mySlot then
		local won = data.winner == teamOf(mySlot)
		oneShot(if won then "Win" elseif data.winner == 1 or data.winner == 2 then "Lose" else "Draw", nil, nil)
	end
end

function on.Streak(data)
	if mySlot and data.slot == mySlot then
		local count = if finite(data.count) then data.count else 0
		oneShot("Streak", nil, { pitch = 1 + 0.05 * math.clamp(count - 2, 0, 6) })
	end
end

function on.Notice(_data)
	if mySlot then
		oneShot("Notice", nil, nil)
	end
end

function on.Bounce(data)
	if mySlot and data.slot == mySlot then
		oneShot("BounceOwn", nil, nil) -- its cooldown swallows this echo if the pilot already played it
	else
		near("Bounce", data.pos)
	end
end

-- Things read from MatchState, ten times a second --------------------------------------------------

local phase: string? = nil
local autoTrack: string? = nil
local lastSecond = 0
local lowHealth = false
local level: number? = nil

local function poll()
	if clock >= lookAt then
		lookAt = clock + 0.5
		for id, shot in shots do
			if clock - shot.at > 60 then
				shots[id] = nil
			end
		end
	end
	findSlot()
	local match = state
	if not match then
		return
	end
	local now = match:GetAttribute("Phase") :: string?
	if now ~= phase then
		if phase ~= nil and mySlot then -- no sting for the phase we joined in
			if now == "Playing" then
				oneShot("MatchStart", nil, nil)
			elseif now == "Finale" then
				oneShot("FinaleStart", nil, nil)
			end
		end
		phase = now
		lastSecond = 0
		if now == "Results" or now == "Warmup" then
			table.clear(threats)
		end
	end

	local wanted = if mySlot then Sounds.PhaseMusic[now or ""] or "Match" else "Menu"
	if wanted ~= autoTrack then
		autoTrack = wanted
		Audio.music(wanted)
	end
	local me = mine
	if not mySlot or not me then
		lowHealth = false
		if next(threats) ~= nil then
			table.clear(threats)
		end
		return
	end

	local ends = match:GetAttribute("EndsAt")
	local from = if now == "Finale" then Sounds.CountdownFinale elseif now == "Warmup" then Sounds.CountdownWarmup else 0
	if from > 0 and finite(ends) then
		local second = math.ceil((ends :: number) - workspace:GetServerTimeNow())
		if second ~= lastSecond and second >= 1 and second <= from then
			lastSecond = second
			oneShot("Countdown", nil, { pitch = if second <= 3 then 1.25 else 1 })
		end
	end

	local health, full = me:GetAttribute("Health"), me:GetAttribute("MaxHealth")
	if finite(health) and finite(full) then
		local low = (health :: number) > 0 and (health :: number) <= (full :: number) * Sounds.LowHealth
		if low and not lowHealth then
			oneShot("LowHealth", nil, nil)
		end
		lowHealth = low
	end
end

local nextPoll = 0
local function update(dt: number)
	clock = os.clock()
	local camera = workspace.CurrentCamera
	if camera then
		ear = camera.CFrame.Position
	end
	for _, voice in voices do
		if voice.name ~= "" and not voice.loop and clock >= voice.endsAt then
			release(voice)
		end
	end
	if clock >= nextPoll then
		nextPoll = clock + 0.1
		poll()
		rankLoops()
	end
	updateWarning()
	updateLoops(dt)
	updateMusic(dt)
	mix(dt)
end

-- For tests and the debug overlay.
function Audio.stats(): { shots: number, loops: number, pool: number, tracked: number, threats: number }
	local s = { shots = 0, loops = 0, pool = #voices, tracked = 0, threats = 0 }
	for _, voice in voices do
		if voice.loop then
			s.loops += 1
		elseif voice.name ~= "" then
			s.shots += 1
		end
	end
	for _ in loops do
		s.tracked += 1
	end
	for _ in shots do
		s.tracked += 1
	end
	for _ in threats do
		s.threats += 1
	end
	return s
end

function Audio.start(_ctx: any)
	clock = os.clock()
	state = ReplicatedStorage:WaitForChild("MatchState")
	SoundService.DopplerScale = 0 -- engine() does its own, gentler one
	findSlot()

	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local handler = on[kind]
		if handler and type(data) == "table" then
			handler(data)
		end
	end)
	Net.event("Profile").OnClientEvent:Connect(function(view: any)
		if type(view) == "table" and finite(view.level) then
			if level and view.level > level then
				oneShot("LevelUp", nil, nil)
			end
			level = view.level
		end
	end)
	RunService.Heartbeat:Connect(update)

	-- Load approved sounds early so the first shot is not late.
	local waiting: { Instance } = {}
	for _, def in Sounds.List do
		if def.id ~= "" then
			local sound = Instance.new("Sound")
			sound.SoundId = def.id
			table.insert(waiting, sound)
		end
	end
	if #waiting > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(waiting)
			end)
			for _, sound in waiting do
				sound:Destroy()
			end
		end)
	end
end

return Audio
