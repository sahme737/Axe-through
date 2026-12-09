--!strict
-- Plays the sounds named in Config.Sounds. Missing ids are silently skipped,
-- so the game runs before any audio is chosen. Chop sounds are rate-limited.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Audio = {}

local templates: { [string]: Sound } = {}
local chopWindowStart = 0
local chopsInWindow = 0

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
	local music = makeSound(tracks[1], Config.Music.Volume, folder)
	music.Name = "Music"
	if #tracks == 1 then
		music.Looped = true
		music:Play()
		return
	end
	local index = 1
	local token = 0
	local function playCurrent()
		token += 1
		local mine = token
		music.SoundId = tracks[index]
		music.TimePosition = 0
		music:Play()
		task.delay(8, function()
			-- never loaded: move on so the playlist doesn't stall
			if token == mine and not music.IsLoaded then
				index = index % #tracks + 1
				playCurrent()
			end
		end)
	end
	music.Ended:Connect(function()
		index = index % #tracks + 1
		playCurrent()
	end)
	playCurrent()
end

return Audio
