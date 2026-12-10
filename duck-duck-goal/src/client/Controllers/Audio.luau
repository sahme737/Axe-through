--!strict
-- Plays the sounds in Config.Sounds. Every id is empty until Syed previews and approves it, so
-- this stays silent until then (see docs/SOUNDS.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))

local Audio = {}

local sounds: { [string]: Sound } = {}

local function make(name: string, id: string, volume: number, looped: boolean): Sound?
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = if string.find(id, "rbxassetid://", 1, true) then id else "rbxassetid://" .. id
	s.Volume = volume
	s.Looped = looped
	s.Parent = SoundService
	return s
end

local LOOPED = { Boost = true, CrowdLoop = true, Underwater = true }

function Audio.play(name: string)
	local s = sounds[name]
	if s then
		s:Play()
	end
end

-- 3D one-shot at a world position
function Audio.playAt(name: string, pos: Vector3)
	local entry = (Config.Sounds :: any)[name]
	if not entry or entry.Id == "" then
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
	s.SoundId = if string.find(entry.Id, "rbxassetid://", 1, true) then entry.Id else "rbxassetid://" .. entry.Id
	s.Volume = entry.Volume
	s.RollOffMaxDistance = 400
	s.Parent = holder
	holder.Parent = Workspace
	s:Play()
	task.delay(6, function()
		holder:Destroy()
	end)
end

function Audio.start()
	for name, entry in Config.Sounds do
		local s = make(name, entry.Id, entry.Volume, LOOPED[name] == true)
		if s then
			sounds[name] = s
		end
	end
	local music = make("Music", Config.Music.Id, Config.Music.Volume, true)
	if music then
		music:Play()
	end
	local crowd = sounds.CrowdLoop
	if crowd then
		crowd:Play()
	end
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		Audio.play("Goal")
		Audio.play("CrowdCheer")
	end)
	Net.get(Net.ToClient.BallHit).OnClientEvent:Connect(function(pos: Vector3, speed: number, power: number?)
		-- hard sound by how hard it was hit (power), so nudging a fast ball while dribbling stays soft
		local hard = if type(power) == "number" then power >= 50 or speed >= 100 else speed > 70
		Audio.playAt(if hard then "BallHitHard" else "BallHit", pos)
		Audio.playAt("Squeak", pos) -- the rubber-duck squeak on every hit (silent until an id is picked)
	end)
	local match = ReplicatedStorage:WaitForChild("Match")
	match:GetAttributeChangedSignal("Countdown"):Connect(function()
		local n = match:GetAttribute("Countdown")
		if type(n) == "number" and n > 0 then
			Audio.play("Countdown")
		end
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
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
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
