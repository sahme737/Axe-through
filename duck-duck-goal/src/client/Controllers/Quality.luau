--!strict
-- Graphics quality tier for this device: Low (1), Medium (2) or High (3), from the lowest of the
-- player's saved Roblox graphics level (Automatic counts as High), a short frame-time probe once
-- the arena is in, and Config.Quality.TouchMax on touch-only devices. Effects read their budget from
-- Quality.get() (a row of Config.Quality.Tiers) instead of checking TouchEnabled themselves, and
-- can listen for changes with Quality.changed(fn).
-- Also the one place that says whether the home menu is up (InMatch == false, or MenuStage shown),
-- so world loops can idle there.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Q = Config.Quality

local Quality = {}

local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local savedCap = 3
local probeCap = 3
local level = 3
local listeners: { (Config.QualityTier) -> () } = {}
local menuShown = false

local function gameSettings(): any
	local ok, s = pcall(function(): any
		return UserSettings():GetService("UserGameSettings")
	end)
	return if ok then s else nil
end

local function readSaved(): number
	local s = gameSettings()
	if not s then
		return 3
	end
	local ok, v = pcall(function(): any
		return s.SavedQualityLevel
	end)
	if not ok or typeof(v) ~= "EnumItem" then
		return 3
	end
	local n = (v :: EnumItem).Value
	if n <= 0 then
		return 3 -- Automatic: let the probe decide
	elseif n <= Q.SavedLowMax then
		return 1
	elseif n <= Q.SavedMediumMax then
		return 2
	end
	return 3
end

local function recompute()
	local new = math.min(savedCap, probeCap, if touchOnly then Q.TouchMax else 3)
	new = math.clamp(new, 1, #Q.Tiers)
	if new == level then
		return
	end
	level = new
	local tier = Q.Tiers[level]
	for _, fn in listeners do
		task.spawn(fn, tier)
	end
end

-- The current tier's budget (a row of Config.Quality.Tiers).
function Quality.get(): Config.QualityTier
	return Q.Tiers[level]
end

-- 1 = Low, 2 = Medium, 3 = High.
function Quality.level(): number
	return level
end

-- Particle count/rate multiplier for the current tier.
function Quality.scale(): number
	return Q.Tiers[level].Particles
end

-- Calls fn(tier) whenever the tier changes.
function Quality.changed(fn: (Config.QualityTier) -> ())
	table.insert(listeners, fn)
end

-- True while the home menu owns the screen: the server marks us out of a match (InMatch == false)
-- or the menu stage is showing. nil InMatch (builds without the menu) counts as in a match.
function Quality.inMenu(): boolean
	return menuShown or Players.LocalPlayer:GetAttribute("InMatch") == false
end

-- MenuStage reports itself here (it can't be required from the world controllers without a cycle).
function Quality.setMenuShown(shown: boolean)
	menuShown = shown
end

local function probe()
	Workspace:WaitForChild("Arena")
	task.wait(Q.ProbeDelay)
	-- don't judge the device by the menu stage: wait until we're in the arena
	while Quality.inMenu() do
		task.wait(1)
	end
	local frames, total = 0, 0
	local start = os.clock()
	local conn = RunService.RenderStepped:Connect(function(dt: number)
		frames += 1
		total += dt
	end)
	while os.clock() - start < Q.ProbeSeconds do
		task.wait(0.25)
	end
	conn:Disconnect()
	if frames < 5 then
		return
	end
	local avg = total / frames
	probeCap = if avg > Q.LowFrameTime then 1 elseif avg > Q.MediumFrameTime then 2 else 3
	recompute()
end

-- Runs at require time so every controller sees the same tier from its first frame.
savedCap = readSaved()
level = 0
recompute()
do
	local s = gameSettings()
	if s then
		pcall(function()
			s:GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
				savedCap = readSaved()
				recompute()
			end)
		end)
	end
end
task.spawn(probe)

return Quality
