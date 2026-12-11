--!strict
-- Plays the sounds in Config.Sounds and Config.Music. Only ids Syed has previewed and approved
-- go in (docs/SOUNDS.md); an empty slot stays silent. A slot with an Ids list plays a random
-- variant; the music tracks take turns, one per match.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local BallFx = require(script.Parent:WaitForChild("BallFx"))

local Audio = {}

type Entry = Config.SoundEntry

local sounds: { [string]: { Sound } } = {} -- each slot's variants (one Sound per id)

local function assetId(id: string): string
	return if string.find(id, "rbxassetid://", 1, true) then id else "rbxassetid://" .. id
end

-- every id of a slot: its Ids list when set, otherwise its single Id ("" = silent)
local function idsOf(entry: Entry): { string }
	local list = entry.Ids
	if list and #list > 0 then
		return list
	end
	return if entry.Id ~= "" then { entry.Id } else {}
end

local function make(name: string, id: string, volume: number, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = assetId(id)
	s.Volume = volume
	s.Looped = looped
	s.Parent = SoundService
	return s
end

local LOOPED: { [string]: boolean } = { Boost = true, CrowdLoop = true, Underwater = true }

-- plays the slot (a random variant when it has several)
function Audio.play(name: string)
	local list = sounds[name]
	if list and #list > 0 then
		list[math.random(1, #list)]:Play()
	end
end

-- a looped slot (Boost, Underwater, CrowdLoop) on or off; calling it again in the same state does nothing
function Audio.setLoop(name: string, on: boolean)
	local list = sounds[name]
	local s = if list then list[1] else nil
	if not s then
		return
	end
	if on and not s.IsPlaying then
		s:Play()
	elseif not on and s.IsPlaying then
		s:Stop()
	end
end

-- 3D one-shot at a world position (a random variant when the slot has several)
function Audio.playAt(name: string, pos: Vector3)
	local entry = Config.Sounds[name]
	if not entry then
		return
	end
	local ids = idsOf(entry)
	if #ids == 0 then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(pos)
	local s = Instance.new("Sound")
	s.SoundId = assetId(ids[math.random(1, #ids)])
	s.Volume = entry.Volume
	s.RollOffMaxDistance = 400
	s.Parent = holder
	holder.Parent = Workspace
	s:Play()
	-- gone when the clip ends (long clips like fireworks aren't cut off), or after 15 s at most
	s.Ended:Once(function()
		holder:Destroy()
	end)
	task.delay(15, function()
		holder:Destroy()
	end)
end

function Audio.start()
	for name, entry in Config.Sounds do
		local list = {}
		for _, id in idsOf(entry) do
			table.insert(list, make(name, id, entry.Volume, LOOPED[name] == true))
		end
		if #list > 0 then
			sounds[name] = list
		end
	end
	-- music: the tracks take turns, the next one starting with each new match on this server
	local tracks: { Sound } = {}
	for _, id in idsOf(Config.Music) do
		table.insert(tracks, make("Music", id, Config.Music.Volume, true))
	end
	-- a random first track: each mode's match runs on its own server, so a fresh start would always
	-- open on the same song
	local track = math.random(1, math.max(1, #tracks))
	if tracks[track] then
		tracks[track]:Play()
	end
	local function nextTrack()
		if #tracks < 2 then
			return
		end
		tracks[track]:Stop()
		track = track % #tracks + 1
		tracks[track].TimePosition = 0
		tracks[track]:Play()
	end
	Audio.setLoop("CrowdLoop", true)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		Audio.play("Goal")
		Audio.play("CrowdCheer")
	end)
	BallFx.connect(function(pos: Vector3, speed: number, power: number?)
		-- hard sound by how hard it was hit (power), so nudging a fast ball while dribbling stays soft
		local hard = if type(power) == "number" then power >= 50 or speed >= 100 else speed > 70
		Audio.playAt(if hard then "BallHitHard" else "BallHit", pos)
		Audio.playAt("Squeak", pos) -- the rubber-duck squeak on every hit (silent until an id is picked)
	end)
	local match = ReplicatedStorage:WaitForChild("Match")
	-- the countdown clip is one "3, 2, 1, GO!": played once as the count starts
	local lastCount = 0
	match:GetAttributeChangedSignal("Countdown"):Connect(function()
		local n = match:GetAttribute("Countdown")
		local c = if type(n) == "number" then n else 0
		if c > 0 and lastCount <= 0 then
			Audio.play("Countdown")
		end
		lastCount = c
	end)
	-- last-10-seconds tick while the clock runs in normal time
	local lastTick = -1
	match:GetAttributeChangedSignal("Clock"):Connect(function()
		local c = match:GetAttribute("Clock")
		if type(c) == "number" and match:GetAttribute("State") == "Playing" and not match:GetAttribute("Overtime") then
			local whole = math.ceil(c)
			if whole >= 1 and whole <= 10 and whole ~= lastTick then
				lastTick = whole
				Audio.play("Tick")
			end
		end
	end)
	local lastState: unknown = match:GetAttribute("State")
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		local prev = lastState
		lastState = st
		if st == "Countdown" and prev == "Results" then
			nextTrack() -- a new match on this server
		end
		if st == "Results" then
			Audio.play("Buzzer")
		end
		if st == "Playing" or st == "Results" then
			-- stadium horn on GO and at full time; the whistle stands in until a horn is approved
			Audio.play(if Config.Sounds.Horn.Id ~= "" then "Horn" else "Whistle")
		end
	end)
end

return Audio
