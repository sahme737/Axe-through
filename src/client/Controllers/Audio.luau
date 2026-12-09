--!strict
-- Plays the sounds named in Config.Sounds. Missing ids are silently skipped,
-- so the game runs before any audio is chosen. Chop sounds are rate-limited.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Audio = {}

local templates: { [string]: Sound } = {}
local chopWindowStart = 0
local chopsInWindow = 0
local music: Sound? = nil -- the playlist Sound
local introMusic: Sound? = nil -- the intro trailer's track (Config.Music.Intro)
local ducked = false
local musicTween: Tween? = nil
local introTween: Tween? = nil

local function makeSound(id: string, volume: number, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.Parent = parent
	return s
end

-- pitchMult (optional) scales the random pitch, e.g. the chop rising with the combo.
function Audio.play(name: string, pitchMult: number?)
	local def = Config.Sounds[name]
	local template = templates[name]
	if not def or not template then
		return
	end
	if name == "Chop" then
		local now = os.clock()
		if now - chopWindowStart >= 1 then
			chopWindowStart = now
			chopsInWindow = 0
		end
		if chopsInWindow >= Config.MaxChopSoundsPerSecond then
			return
		end
		chopsInWindow += 1
	end
	local s = template:Clone()
	s.PlaybackSpeed = (def.PitchMin + math.random() * (def.PitchMax - def.PitchMin)) * (pitchMult or 1)
	s.Parent = SoundService
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	-- Ended never fires if the asset fails to load, so clean up regardless
	task.delay(math.max(s.TimeLength, 3) + 1, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

function Audio.start()
	local folder = Instance.new("Folder")
	folder.Name = "AxeSounds"
	folder.Parent = SoundService
	for name, def in Config.Sounds do
		if def.Id ~= "" then
			templates[name] = makeSound(def.Id, def.Volume, folder)
		end
	end
	Audio.startMusic(folder)
	-- the intro's track is preloaded now so a cold phone join has it ready when the trailer starts
	local intro = Config.Music.Intro
	if intro.Id ~= "" then
		local s = makeSound(intro.Id, intro.Volume, folder)
		s.Name = "IntroMusic"
		introMusic = s
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync({ s })
			end)
		end)
	end
end

local function fadeTo(s: Sound, volume: number, seconds: number, old: Tween?): Tween?
	if old then
		old:Cancel()
	end
	if seconds <= 0 then
		s.Volume = volume
		return nil
	end
	local tw = TweenService:Create(s, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = volume })
	tw:Play()
	return tw
end

-- Hold (on = true) or bring back (false) the playlist. It keeps playing silently while
-- held, so it fades back in on the song it reached.
function Audio.duckMusic(on: boolean, fadeSeconds: number?)
	ducked = on
	local m = music
	if m then
		musicTween = fadeTo(m, if on then 0 else Config.Music.Volume, fadeSeconds or 0.5, musicTween)
	end
end

-- Starts the intro's track from the top. Returns false when there is none.
function Audio.playIntroMusic(): boolean
	local s = introMusic
	if not s then
		return false
	end
	if introTween then
		introTween:Cancel()
		introTween = nil
	end
	s.Volume = Config.Music.Intro.Volume
	s.TimePosition = 0
	s:Play()
	return true
end

-- Moves the intro's track to `seconds` (the trailer clock, when the audio started late).
function Audio.seekIntroMusic(seconds: number)
	local s = introMusic
	if s and s.IsPlaying then
		s.TimePosition = math.max(seconds, 0)
	end
end

-- Fades the intro's track out and stops it.
function Audio.stopIntroMusic(fadeSeconds: number)
	local s = introMusic
	if not s then
		return
	end
	local tw = fadeTo(s, 0, fadeSeconds, introTween)
	introTween = tw
	if tw then
		tw.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then
				s:Stop()
			end
		end)
	else
		s:Stop()
	end
end

-- True once the intro's track has loaded (or there is none, so nothing to wait for).
function Audio.introMusicLoaded(): boolean
	local s = introMusic
	return s == nil or s.IsLoaded
end

-- Seconds into the intro's track while it plays, else nil (the trailer syncs its clock to it).
function Audio.introMusicTime(): number?
	local s = introMusic
	if s == nil or not s.IsPlaying then
		return nil
	end
	return s.TimePosition
end

-- Plays Config.Music.Tracks in order and wraps around; a single track loops.
-- A track that fails to load is skipped after a few seconds.
function Audio.startMusic(folder: Instance)
	local tracks: { string } = {}
	for _, id in Config.Music.Tracks do
		if id ~= "" then
			table.insert(tracks, id)
		end
	end
	if #tracks == 0 then
		return
	end
	local m = makeSound(tracks[1], if ducked then 0 else Config.Music.Volume, folder)
	m.Name = "Music"
	music = m
	if #tracks == 1 then
		m.Looped = true
		m:Play()
		return
	end
	local index = 1
	local token = 0
	local function playCurrent()
		token += 1
		local mine = token
		m.SoundId = tracks[index]
		m.TimePosition = 0
		m:Play()
		task.delay(8, function()
			-- never loaded: move on so the playlist doesn't stall
			if token == mine and not m.IsLoaded then
				index = index % #tracks + 1
				playCurrent()
			end
		end)
	end
	m.Ended:Connect(function()
		index = index % #tracks + 1
		playCurrent()
	end)
	playCurrent()
end

return Audio
