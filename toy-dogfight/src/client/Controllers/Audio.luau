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
-- Audio.hit(streak)                          your shot landed, as its tracer arrives; streak 1, 2, 3... climbs in pitch
-- Audio.threat(id, distance)                 optional: real distance of a rocket chasing you, for the warning beeps
-- The beeps follow Controllers/Threat (.missile, .rollNow) when it is there; without it the rockets seen here are guessed at
-- Audio.music(name?)                         nil = silence. Follows the match by itself; a call holds until the next change
-- Audio.film(name?, atOnce?)                 a cutscene's track ("FilmAttack"; a name that is none: silence): stays until film(nil), whatever the
--                                            match does. atOnce: at full volume from its first beat
-- Audio.hush()                               a film is skipped: what was played with { film = true } fades out now
-- Audio.setVolume(bus, 0..1)                 "Master", "Music", "Sfx" (all but music), or one bus from Config
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Layout = require(ReplicatedStorage.Shared.Layout)
local Missions = require(ReplicatedStorage.Shared.Config.Missions)
local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

export type Options = { volume: number?, pitch: number?, priority: number?, film: boolean? }
type Voice = {
	mount: Attachment,
	sound: Sound,
	id: string, -- the asset it has loaded
	name: string, -- "" = free
	bus: string,
	loop: boolean,
	priority: number,
	startedAt: number,
	endsAt: number,
	fade: number, -- seconds, at the end
	volume: number,
	film: boolean?,
}
type Loop = {
	name: string,
	def: Sounds.SoundDef,
	id: string,
	borrowed: number, -- pitch, when the id is another slot's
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

local CUT = 0.18 -- seconds a sound takes to fade when its time is up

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

-- The approved id to play: the slot's own, else the one it borrows. "" = silent.
local function source(def: Sounds.SoundDef): (string, number)
	if def.id ~= "" then
		return def.id, 1
	end
	local other = def.like and Sounds.List[def.like]
	if other then
		return other.id, def.likePitch or 1
	end
	return "", 1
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
	local voice: Voice = {
		mount = mount,
		sound = sound,
		id = "",
		name = "",
		bus = "",
		loop = false,
		priority = 0,
		startedAt = 0,
		endsAt = 0,
		fade = CUT,
		volume = 0,
	}
	table.insert(voices, voice)
	return voice
end

local function begin(
	voice: Voice,
	name: string,
	def: Sounds.SoundDef,
	id: string,
	position: Vector3?,
	volume: number,
	pitch: number,
	loop: boolean
)
	local sound = voice.sound
	voice.name = name
	voice.bus = def.bus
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
	if voice.id ~= id then
		voice.id = id
		sound.SoundId = id
	end
	sound.SoundGroup = group(def.bus)
	sound.Looped = loop
	sound.Volume = volume
	voice.volume = volume
	sound.PlaybackSpeed = pitch
	local lender = if def.id == "" and def.like then Sounds.List[def.like] else def
	local part = if loop then lender.loop else nil
	sound.PlaybackRegionsEnabled = part ~= nil
	if part then
		sound.PlaybackRegion = NumberRange.new(part[1], part[2])
		sound.LoopRegion = NumberRange.new(part[1], part[2])
	end
	sound.TimePosition = if part then part[1] else def.from or 0
	sound:Play()
end

local function weaker(a: Voice, b: Voice?): boolean
	return b == nil or a.priority < b.priority or (a.priority == b.priority and a.startedAt < b.startedAt)
end

local function oneShot(name: string, position: Vector3?, opts: Options?): boolean
	local def = definition(name)
	if not def then
		return false
	end
	local id, borrowed = source(def)
	if id == "" then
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
	local onBus, busWeakest = 0, nil :: Voice?
	for _, voice in voices do
		if voice.name ~= "" and not voice.loop then
			playing += 1
			if voice.name == name then
				same += 1
				if not sameOldest or voice.startedAt < sameOldest.startedAt then
					sameOldest = voice
				end
			end
			if weaker(voice, weakest) then
				weakest = voice
			end
			if voice.bus == def.bus then
				onBus += 1
				if weaker(voice, busWeakest) then
					busWeakest = voice
				end
			end
		end
	end
	local voice: Voice?
	if same >= def.voices then
		voice = sameOldest
	elseif onBus >= (Sounds.BusVoices[def.bus] or math.huge) then
		voice = if busWeakest and busWeakest.priority <= priority then busWeakest else nil
	elseif playing >= Sounds.ShotVoices then
		voice = if weakest and weakest.priority <= priority then weakest else nil
	else
		voice = freeVoice(id)
	end
	if not voice then
		return false
	end
	if voice.name ~= "" then
		release(voice)
	end

	local pitch = random:NextNumber(def.pitchMin, def.pitchMax) * ((opts and opts.pitch) or 1) * borrowed
	pitch = math.clamp(pitch, 0.25, 3)
	local length = def.length / pitch
	voice.priority = priority
	local crowd = (Sounds.Crowd[def.bus] or 1) ^ onBus
	voice.endsAt = clock + length + 0.1
	voice.fade = def.fade or CUT
	voice.film = opts ~= nil and opts.film == true
	begin(voice, name, def, id, position, def.volume * ((opts and opts.volume) or 1) * crowd, pitch, false)
	lastPlayed[name] = clock
	if def.duck then
		duckEnds[def.duck] = math.max(duckEnds[def.duck] or 0, clock + (Sounds.DuckHold[def.duck] or length))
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
	if not def then
		return nil
	end
	local id, borrowed = source(def)
	if id == "" then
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
			id = id,
			borrowed = borrowed,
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
			local voice = freeVoice(loop.id)
			if voice then
				held += 1
				loop.voice = voice
				loop.level = 0
				begin(voice, loop.name, loop.def, loop.id, loop.position, 0, loop.pitch * loop.borrowed, true)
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
				voice.sound.PlaybackSpeed = math.clamp(loop.pitch * loop.borrowed, 0.25, 3)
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
local OWN, BOOST, IDLE = "engine-own", "engine-boost", "engine-idle"
local jets: { [number]: boolean } = {} -- slots that fly one

local function findJets()
	local slots = state and state:FindFirstChild("Slots")
	for _, slot in if slots then slots:GetChildren() else {} do
		local n = tonumber(slot.Name)
		if n then
			jets[n] = Sounds.Jets[tostring(slot:GetAttribute("PlaneId"))] == true
		end
	end
end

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
		local jet = jets[slot]
		refresh(OWN, if jet then "JetCruise" else "EngineOwn", nil, span(tune.ownVolume, speed), ownPitch)
		if jet and speed < Sounds.JetIdleUnder then
			refresh(IDLE, "JetIdle", nil, 1 - speed / Sounds.JetIdleUnder, 1)
		else
			Audio.stopLoop(IDLE)
		end
		if boosting then
			refresh(BOOST, if jet then "JetBurner" else "EngineBoost", nil, 1, 1)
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
	local loop = refresh(key, if jets[slot] then "JetOther" else "EngineOther", position, span(tune.otherVolume, speed), 1)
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
		Audio.stopLoop(IDLE)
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
local asked: string? = nil -- the one that was asked for; its `next` ones may be playing by now
local waited = 0 -- seconds the playing one has not loaded
local place = 0 -- where it was at the last look: it loops, so a jump back is its end too
local turns: { [string]: string } = {} -- asked for -> whose turn it is when it is asked for again

local function start(name: string?)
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
	track, waited, place = name, 0, 0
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
	next.sound.TimePosition = 0
	next.volume = tracks[name].volume
	next.level = 0
	next.goal = 1
	next.sound:Play()
end

function Audio.music(name: string?)
	if name == nil or name ~= asked or track == nil then
		local tracks: { [string]: Sounds.MusicDef } = Sounds.Music
		local after = if track then tracks[track].next else nil
		if asked and after and tracks[after] then
			turns[asked] = after
		end
		asked = name
		start(if name then turns[name] or name else nil)
	end
end

-- Tracks that take turns: the next one fades in as this one ends, or when this one never loads
local function takeTurns(dt: number)
	local tracks: { [string]: Sounds.MusicDef } = Sounds.Music
	local after = if track then tracks[track].next else nil
	local d = decks[deck]
	if not after or not d or tracks[after] == nil or tracks[after].id == "" then
		return
	end
	local length = d.sound.TimeLength
	waited = if length > 0 then 0 else waited + dt
	local now = d.sound.TimePosition
	if waited > Sounds.MusicWait or (length > 0 and (now >= length - Sounds.MusicFade or now < place)) then
		start(after)
	else
		place = now
	end
end

local filming = false
local autoTrack: string? = nil

function Audio.film(name: string?, atOnce: boolean?)
	filming = name ~= nil
	if name then
		Audio.music(name)
		if atOnce and track then
			local d = decks[deck]
			d.level, d.sound.Volume = 1, d.volume
		end
	else
		autoTrack = nil -- back to what the match wants, at the next look
	end
end

function Audio.hush()
	for _, voice in voices do
		if voice.name ~= "" and not voice.loop and voice.film then
			voice.endsAt, voice.fade = math.min(voice.endsAt, clock + CUT), CUT
		end
	end
end

local function updateMusic(dt: number)
	takeTurns(dt)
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
local threat: any = nil -- Controllers/Threat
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

-- One tick for every hit, also when several land in one frame
local ticks: { number } = {} -- pitches still to be heard
local tickAt = -math.huge
local function updateTicks()
	if #ticks > 0 and clock >= tickAt then
		tickAt = clock + Sounds.Hit.gap
		oneShot("HitMark", nil, { pitch = table.remove(ticks, 1) })
	end
end

function Audio.hit(streak: number?)
	local steps = if finite(streak) then math.clamp((streak :: number) - 1, 0, Sounds.Hit.steps) else 0
	table.insert(ticks, 1 + Sounds.Hit.step * steps)
	if #ticks > Sounds.Hit.wait then
		table.remove(ticks, 1) -- never late: the oldest is given up
	end
	updateTicks()
end

function Audio.threat(id: any, distance: number)
	local rocket = threats[id]
	if rocket and finite(distance) then
		rocket.distance = distance
		rocket.reportedAt = clock
	end
end

local function updateWarning()
	local tune = Sounds.Warning
	local nearest = math.huge
	for id, rocket in threats do
		if clock - rocket.since > tune.timeout then
			threats[id] = nil
		else
			nearest = math.min(nearest, math.max(0, rocket.distance - (clock - rocket.reportedAt) * tune.speed))
		end
	end
	local rollNow = false
	if threat then -- what follows you, by its own account: also silent the moment you have shaken it
		nearest = if finite(threat.missile) then threat.missile else math.huge
		rollNow = threat.rollNow == true
	end
	if nearest == math.huge or not mySlot then
		return
	end
	local close = if rollNow then 1 else 1 - math.clamp(nearest / tune.far, 0, 1)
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

-- Moments wait a breath: after your kill sting, and so that only the best of several is heard.
local bestMoment = 0 -- rank, 0 = none waiting
local momentName, momentAt, momentPitch = "", 0, 1

local function moment(name: string, rank: number, pitch: number)
	if bestMoment == 0 then
		momentAt = clock + Sounds.MomentGather
	end
	if rank > bestMoment then
		bestMoment, momentName, momentPitch = rank, name, pitch
	end
end

-- Batteries: a bundle is a little run of notes, higher the fuller the bar.
local notes, noteAt, notePitch, noteStep = 0, 0, 1, 0

local function batteries(from: number, to: number)
	local per = Missions.Batteries.perPower
	local function pitch(into: number): number
		return 1 + (Sounds.Battery.top - 1) * into / per
	end
	local last = (to - 1) % per + 1 -- where the bar ends up, 1 to 10
	local count = math.clamp(to - from, 1, last) -- past a POWER step only the new bar's part: the sting says the rest
	notes = math.min(count, Sounds.Battery.notes)
	noteAt = clock
	noteStep = if notes > 1 then (pitch(last) - pitch(last - count + 1)) / (notes - 1) else 0
	notePitch = pitch(last) - noteStep * (notes - 1)
end

local fanfare, fanfareAt = "", math.huge
local levelUpAt = math.huge
local resultsAt = -math.huge

-- Cues of a mission's big moments, each at its time
local cues: { { at: number, name: string, pitch: number } } = {}

local function cue(row: { any })
	table.insert(cues, { at = clock + row[1], name = row[2], pitch = row[3] })
end

local function updateWaiting()
	updateTicks()
	for i = #cues, 1, -1 do
		local c = cues[i]
		if clock >= c.at then
			table.remove(cues, i)
			oneShot(c.name, nil, { pitch = c.pitch })
		end
	end
	if bestMoment > 0 and clock >= momentAt and clock >= (lastPlayed.Takedown or -math.huge) + Sounds.MomentAfterKill then
		bestMoment = 0
		oneShot(momentName, nil, { pitch = momentPitch })
	end
	if notes > 0 and clock >= noteAt then
		oneShot("Battery", nil, { pitch = notePitch })
		notes -= 1
		noteAt = clock + Sounds.Battery.gap
		notePitch += noteStep
	end
	if clock >= fanfareAt then
		fanfareAt = math.huge
		oneShot(fanfare, nil, nil)
	end
	if clock >= levelUpAt then
		levelUpAt = math.huge
		oneShot("LevelUp", nil, nil)
	end
end

local on: { [string]: (data: any) -> () } = {}

function on.Shot(data)
	local weapon = weaponOf(data.weapon)
	local own = mySlot ~= nil and data.slot == mySlot
	if own then
		if not predicts and not data.late then
			oneShot(weapon.own, nil, nil)
		end
	elseif not data.late then -- late: it was there when we joined. Only remember how it ends
		near(weapon.fire, data.origin)
	end
	if data.id ~= nil and weapon.boom ~= "" then
		shots[data.id] = { weapon = weapon, at = clock }
	end
	if own or data.late or not mySlot or typeof(data.origin) ~= "Vector3" then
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
		and data.slot > 0 -- 0 is a toy's cork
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
		oneShot(if data.weapon == "cork" then "CorkHit" else "HitTaken", nil, nil)
	end -- your own hits: Shots calls Audio.hit when the tracer lands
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

-- What a target number is. TargetRules knows; without it the number's range still tells a base, a toy and a thing apart.
local rules: any = nil
local function kindOf(n: any): string
	if type(n) ~= "number" then
		return ""
	end
	local target = rules and rules.byNumber and rules.byNumber[n]
	if target then
		return tostring(target.kind)
	end
	return if n >= 211 then "boat" elseif n > 200 then "bomber" elseif n > 110 and n < 140 then "tank" else ""
end

-- Your shots landing on things. The hit tick itself comes from Audio.hit; this is what it is made of.
function on.TargetHit(data)
	if data.n == 101 or data.n == 102 then
		local soft = state and state:GetAttribute("Pillows") == data.n - 100
		near(if soft then "PillowHit" else "BaseHit", data.pos)
	elseif data.shut == true then
		return -- the ping comes with its bullet (Things.ping)
	elseif type(data.n) == "number" and (data.n < 140 or data.n > 200) then -- smashables only have their crash
		near("ToyHit", data.pos)
	end
end

function on.TargetDown(data)
	if data.n == 101 or data.n == 102 or typeof(data.pos) ~= "Vector3" then
		return -- BaseDown says it
	end
	local row = Sounds.Smash[kindOf(data.n)] or Sounds.SmashOther
	local own = mySlot ~= nil and data.by == mySlot
	local def = Sounds.List[row[1]]
	oneShot(row[1], data.pos, {
		pitch = row[2],
		volume = if own then Sounds.OwnBreak.volume else 1,
		priority = def.priority + (if own then Sounds.OwnBreak.priority else 0),
	})
end

function on.BaseDown(_data)
	oneShot("KnockOut", nil, nil) -- everybody hears it, wherever they are
end

function on.PowerUp(data)
	if mySlot and data.slot == mySlot and finite(data.power) then
		notes = 0
		if data.power >= Missions.Batteries.maxPower then
			oneShot("PowerMax", nil, nil)
		else
			oneShot("PowerUp", nil, { pitch = 1 + Sounds.PowerStep * math.max(0, data.power - 2) })
		end
	end
end

function on.Job(data)
	if not mySlot then
		return
	end
	if data.state == "coming" then
		oneShot(if data.kind == "train" then "TrainWhistle" else "JobComing", nil, nil)
	elseif data.state == "end" then
		local winner = data.winner
		oneShot(if winner == teamOf(mySlot) then "JobWon" elseif winner == 1 or winner == 2 then "JobLost" else "JobNobody", nil, nil)
	end
end

local goldSpots: { [any]: boolean } = {}
Layout.onChange(function()
	table.clear(goldSpots)
	for _, spot in Layout.Pickups :: { any } do
		goldSpots[spot.id] = spot.bonus and true or nil
	end
end)

function on.Pickup(data)
	if mySlot and data.slot == mySlot then
		if data.id ~= nil and goldSpots[data.id] then
			oneShot("PickupGold", nil, nil)
			return
		end
		local kind = if type(data.kind) == "string" then string.lower(data.kind) else ""
		local repair = string.find(kind, "glue", 1, true) or string.find(kind, "repair", 1, true)
		oneShot(if repair then "PickupRepair" else "PickupWeapon", nil, nil)
	end
end

function on.DropTaken(data)
	if mine and mySlot and data.slot == mySlot then
		local full = Missions.Batteries.perPower * (Missions.Batteries.maxPower - 1)
		if (tonumber(mine:GetAttribute("Batteries")) or 0) >= full then -- nothing left to fill; poll() plays all the others
			oneShot("Battery", nil, { pitch = Sounds.Battery.top })
		end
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

-- The end beat starts here, before the cards. After a knock-out the crash goes first.
function on.Results(data)
	resultsAt = clock + (if data.ko then Sounds.KoBeat - Sounds.EndBeat else 0)
	if mySlot then
		local won = data.winner == teamOf(mySlot)
		fanfare = if won then "Win" elseif data.winner == 1 or data.winner == 2 then "Lose" else "Draw"
		fanfareAt = clock + (if data.ko then Sounds.KoFanfare else 0)
	end
end

local function reward()
	local R = Sounds.Reward
	oneShot(R.sound, nil, { pitch = R.pitch, volume = R.volume })
end

function on.Moment(data)
	if not mySlot or (data.slot ~= mySlot and not (data.kind == "wingmates" and data.other == mySlot)) then
		return
	end
	if data.kind == "slipped" then
		reward()
	end
	for rank, m in Sounds.Moments do
		if m.kind == data.kind then
			if m.sound ~= "" then
				moment(m.sound, rank, 1)
			end
			return
		end
	end
	moment(Sounds.Moments[1].sound, 1, 1)
end

-- Missions. Mission.luau sounds the new sentence, OpProps the attacks and Results the ending
function on.Op(data)
	local what = data.state
	if what == "brief" then
		table.clear(cues)
	elseif not mySlot then
		return
	elseif what == "stepDone" then
		oneShot("StepDone", nil, nil)
		for _, row in Sounds.Payoffs[data.payoff] or {} do
			cue(row)
		end
	elseif what == "boss" then
		oneShot("BossWarning", nil, nil)
		local cry = state and Sounds.BossCry[tostring(state:GetAttribute("Map"))]
		if cry then
			cue(cry)
		end
	elseif what == "item" then
		if data.what == "brought" then
			moment("MomentMedal", 1, 1)
		elseif data.what == "taken" and data.slot == mySlot then
			oneShot("PickupGold", nil, nil)
		end
	elseif what == "triple" then
		moment("MomentTriple", #Sounds.Moments - 2, 1)
	elseif what == "golden" then
		oneShot("SecretFound", nil, nil) -- one finds it, all have it
	elseif what == "overtime" then
		oneShot("FinaleStart", nil, nil)
	end
end

function on.OpResults(_data) -- over: nothing of the mission rings into the ending
	table.clear(cues)
	table.clear(threats)
end

function on.Streak(data)
	if mySlot and data.slot == mySlot then
		local count = if finite(data.count) then data.count else 0
		moment("Streak", #Sounds.Moments - 1.5, 1 + 0.02 * math.clamp(count - 2, 0, 6)) -- only a house storm outranks it
	end
end

function on.Secret(data)
	if mySlot and (data.slot == nil or data.slot == mySlot) then
		local all = finite(data.count) and data.count == data.total
		oneShot("SecretFound", nil, { pitch = if all then 1.12 else 1 })
	end
end

function on.Notice(_data)
	if mySlot then
		oneShot("Notice", nil, nil)
	end
end

function on.Bounce(data)
	if mySlot and data.slot == mySlot then
		if clock - (lastPlayed.CrashOwn or -math.huge) > 0.5 then -- the crash already said it
			oneShot("BounceOwn", nil, nil)
		end
	else
		near("Bounce", data.pos)
	end
end

-- Things read from MatchState, ten times a second --------------------------------------------------

local phase: string? = nil
local lastSecond = 0
local lowHealth = false
local level: number? = nil

-- Bases, read from the bars. The first look at a match is silent, so late joiners hear only what is new.
local bars: { number? } = {}
local hitAt: { number? } = {}
local pillows: number? = nil

local function baseSpot(team: number): Vector3?
	local home = state and state:GetAttribute(if team == 1 then "RedHome" else "BlueHome")
	for _, spot in (Layout :: any).Bases or {} do
		if spot.room == home then
			return spot.cf.Position
		end
	end
	return nil
end

local function stageOf(share: number): number
	local stage = 0
	for i, limit in Missions.Base.stages do
		if share <= limit then
			stage = i
		end
	end
	return stage
end

local function pollBases(match: Instance, live: boolean)
	local slot = mySlot
	if not live or not slot then
		table.clear(bars)
		table.clear(hitAt)
		pillows = nil
		return
	end
	local us = teamOf(slot)
	for team, name in { "RedBase", "BlueBase" } do
		local share: any = match:GetAttribute(name)
		if finite(share) then
			local before = bars[team]
			bars[team] = share
			local stage = stageOf(share)
			if before and share > 0 and stage > stageOf(before) then
				oneShot("BaseStage", baseSpot(team), { pitch = Sounds.StagePitch[stage] })
				if stage == #Missions.Base.stages then
					oneShot(if team == us then "BreakingOurs" else "BreakingTheirs", nil, nil)
				end
			end
		end
	end
	local struck: any = match:GetAttribute("BaseHitAt" .. us)
	if finite(struck) then
		local before = hitAt[us]
		if before and struck > before then
			oneShot("BaseAlarm", nil, nil) -- its cooldown keeps it to one every so often
		end
		hitAt[us] = struck
	end
	local soft = tonumber(match:GetAttribute("Pillows")) or 0
	if pillows ~= nil and soft ~= pillows and soft > 0 then
		oneShot("PillowsUp", nil, nil)
	end
	pillows = soft
end

local held: number? = nil -- your batteries at the last look
local quietUntil = 0
local function pollBatteries(me: Instance, live: boolean)
	local now = tonumber(me:GetAttribute("Batteries"))
	if now and held and now > held and live and clock >= quietUntil then
		batteries(held :: number, now :: number)
	end
	held = now
end

local domeAt = 0 -- the opening still to come
local function pollDome(match: Instance)
	local train = match:FindFirstChild("Train")
	local value = train and train:GetAttribute("OpensAt")
	local at = if finite(value) then value :: number else 0
	local now = workspace:GetServerTimeNow()
	if at > now then
		domeAt = at
	elseif domeAt > 0 then
		if at == domeAt then -- 0 means the train left or the match ended first
			oneShot("DomePop", nil, nil)
		end
		domeAt = 0
	end
end

-- Your own plane's roll, empty tank and hard crash, read from the pilot's flight state each frame.
local pilot: any = nil
local rollBefore, boostBefore, stunBefore = 0, 1, 0
local planes: any = nil
local brakeBefore = false
local function watchPilot()
	local flight = pilot and pilot.state
	if not flight or not mySlot then
		rollBefore, boostBefore, stunBefore = 0, 1, 0
		return
	end
	if flight.rollTime > rollBefore + 0.01 then
		oneShot("Roll", nil, nil)
	end
	if flight.stun > stunBefore + 0.01 then
		oneShot("CrashOwn", nil, nil)
	end
	if flight.boost <= 0.01 and boostBefore > 0.01 then
		oneShot("BoostEmpty", nil, nil)
	end
	local asks: ((number) -> boolean)? = planes and planes.braking
	local braking = if asks then asks(mySlot :: number) else false
	if braking and not brakeBefore then
		oneShot(Sounds.Brake.sound, nil, { pitch = Sounds.Brake.pitch })
	end
	rollBefore, boostBefore, stunBefore, brakeBefore = flight.rollTime, flight.boost, flight.stun, braking
end

local function wantedTrack(match: Instance, now: string?): string
	if not mySlot then
		return "Menu"
	end
	local wanted = Sounds.PhaseMusic[now or ""] or "Match"
	if wanted == "Match" then
		local op = match:FindFirstChild("Op")
		if match:GetAttribute("Mode") == "Op" and op and (tonumber(op:GetAttribute("Phase")) or 0) > 0 then
			return "Boss"
		end
		return Sounds.MapMusic[tostring(match:GetAttribute("Map"))] or wanted
	end
	return wanted
end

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
	findJets()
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
		quietUntil = clock + 1 -- the start of a match hands out batteries too
		lastSecond = 0
		if now == "Results" or now == "Warmup" then
			table.clear(threats)
		end
	end

	if mySlot then
		pollDome(match)
	else
		held = nil
		domeAt = 0
	end
	local live = now == "Playing" or now == "Finale"
	pollBases(match, live)
	if mine then
		pollBatteries(mine, live)
	end

	local wanted = wantedTrack(match, now)
	if not filming and wanted ~= autoTrack then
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
			oneShot(if second <= Sounds.CountdownHot and now == "Finale" then "CountdownLast" else "Countdown", nil, nil)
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
		if voice.name ~= "" and not voice.loop then
			local left = voice.endsAt - clock
			if left <= 0 then
				release(voice)
			elseif left < voice.fade then -- a recording that goes on is faded, not chopped
				voice.sound.Volume = voice.volume * left / voice.fade
			end
		end
	end
	if clock >= nextPoll then
		nextPoll = clock + 0.1
		poll()
		rankLoops()
	end
	watchPilot()
	updateWaiting()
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

function Audio.start(ctx: any)
	pilot = ctx.Pilot
	threat = ctx.Threat
	if threat then
		threat.on("overshot", function() -- "slipped" comes as a Moment
			if mySlot then
				reward()
				for rank, m in Sounds.Moments do
					if m.kind == "slipped" then
						moment(m.sound, rank, 1.08)
					end
				end
			end
		end)
	end
	planes = ctx.RemotePlanes
	local module = ReplicatedStorage.Shared:FindFirstChild("TargetRules")
	rules = module and (require :: any)(module)
	clock = os.clock()
	state = ReplicatedStorage:WaitForChild("MatchState")
	SoundService.DopplerScale = 0 -- engine() does its own, gentler one
	findSlot()

	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local handler = on[kind]
		-- late = replayed for someone who just joined: old news makes no sound
		if handler and type(data) == "table" and (not data.late or kind == "Shot") then
			handler(data)
		end
	end)
	Net.event("Profile").OnClientEvent:Connect(function(view: any)
		if type(view) == "table" and finite(view.level) then
			if level and view.level > level then
				levelUpAt = math.max(clock, resultsAt + Sounds.EndBeat)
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
