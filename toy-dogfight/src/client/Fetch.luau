--!strict
-- Shapes and pictures this device needs before it shows something: the hangar at the start, a film, the map of the next mission.
--   Fetch.begin()                 first thing of the client: bar and tips on the loading page, the hangar's sets are fetched
--   Fetch.start()                 the server is ready: from here the page has its seconds
--   Fetch.left(): number          seconds the loading page may still stay; below 0 once it is gone
--   Fetch.hold(test, from, to, share?, spare?)   yields while the page is up until test() or `spare` seconds before its end; the bar goes on
--   Fetch.warm(sets), Fetch.cool()   fetch these sets as they come and hang one thing of every picture before the lens. Only behind something
--                                 that covers the whole glass! cool() takes them away
--   Fetch.shapes(sets)            only the shapes: needs no cover
--   Fetch.cover(model, seconds, shut?)   the same for a set that is built already: yields until all of it is here. shut() runs first if there is
--                                 anything to wait for: draw the curtain
--   Fetch.light(stood, stop?)     yields while the page is up until stood(), the seconds the camera has been where the page opens, are enough for
--                                 Roblox to have lit that place, or stop()
--   Fetch.done(): boolean         the loading page may go. true: it stood until now, and needs a moment to fade
-- ContentProvider:PreloadAsync does nothing for a SurfaceAppearance, and scripts cannot read which pictures it has (Roblox's documentation,
-- 2026-12). Roblox fetches those when they are drawn for the first time: hence the things before the lens, behind the page.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local MeshKit = require(Shared.MeshKit)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)

local L = Ui.Loading
local Fetch = {}
export type Job = { count: number, came: number, over: boolean }

local began: number? = nil
local up = false -- the loading page stands
local bar = 0

local function tell(key: string, value: any)
	Players.LocalPlayer:WaitForChild("PlayerGui"):SetAttribute(key, value)
end

local function progress(share: number) -- never back
	if share > bar then
		bar = share
		tell("UiProgress", bar)
	end
end

function Fetch.left(): number
	if not up then
		return -1
	end
	return if began then began + L.longest - os.clock() else L.longest
end

function Fetch.hold(test: () -> boolean, from: number, to: number, share: (() -> number)?, spare: number?)
	progress(from)
	while Fetch.left() > (spare or 0) and not test() do
		if share then
			progress(from + (to - from) * math.clamp(share(), 0, 1))
		end
		task.wait()
	end
	progress(to)
end

-- Shapes, and pictures that are not a SurfaceAppearance's -----------------------------------------------------------------------

local function has(d: Instance): boolean
	return d:IsA("MeshPart") or d:IsA("Decal") or d:IsA("Clothing") or d:IsA("ShirtGraphic") or d:IsA("FileMesh") or d:IsA("ImageLabel")
end

local asked: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function ask(things: { Instance }): Job
	local list: { Instance } = {}
	for _, d in things do
		if has(d) and not asked[d] then
			asked[d] = true
			table.insert(list, d)
		end
	end
	local job: Job = { count = #list, came = 0, over = #list == 0 }
	if #list > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(list, function() -- loaded or failed: either way there is nothing more to wait for
					job.came += 1
				end)
			end)
			job.over = true
		end)
	end
	return job
end

function Fetch.shapes(sets: { string }): Job
	return ask(MeshKit.templates(sets) :: any)
end

-- Before the lens ----------------------------------------------------------------------------------------------------------------

local rack: Folder? = nil
local hung: { BasePart } = {}
local seen: { [string]: boolean } = {} -- pictures that were before the lens once
local wanted: { string } = {}
local link: RBXScriptConnection? = nil
local lookAt = 0

local function place()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local far = 5
	local tall = math.tan(math.rad(camera.FieldOfView / 2)) * far
	local wide = tall * camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local columns = math.max(math.ceil(math.sqrt(#hung * 1.8)), 1) -- side by side: what hides behind another is not drawn
	local rows = math.ceil(#hung / columns)
	for i, part in hung do
		local column, row = (i - 1) % columns, (i - 1) // columns
		part.CFrame = camera.CFrame
			* CFrame.new(wide * 0.9 * ((column * 2 + 1) / columns - 1), tall * 0.9 * (1 - (row * 2 + 1) / rows), -far)
	end
end

local function hang(parts: { MeshPart }): number -- one for every picture that was not there before
	local n = 0
	for _, part in parts do
		local skin = part:FindFirstChildOfClass("SurfaceAppearance")
		if skin and not seen[skin.Name] then
			seen[skin.Name] = true
			n += 1
			if not rack then
				local new = Instance.new("Folder")
				new.Name = "Warm"
				new.Parent = workspace
				rack = new
			end
			local copy = part:Clone()
			copy:ClearAllChildren()
			skin:Clone().Parent = copy
			copy.Name, copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow =
				skin.Name, true, false, false, false, false
			copy.Transparency, copy.LocalTransparencyModifier = 0, 0
			copy.Size = part.Size * (0.6 / math.max(part.Size.X, part.Size.Y, part.Size.Z, 0.01))
			copy.Parent = rack
			table.insert(hung, copy)
		end
	end
	return n
end

local function keep() -- they stay before the lens, and more come as the server gets them
	if link then
		return
	end
	link = RunService.RenderStepped:Connect(function()
		if up and Players.LocalPlayer:WaitForChild("PlayerGui"):GetAttribute("UiGone") then -- the page did not wait for us (its own 25 s)
			Fetch.done()
			return
		end
		place()
		if #wanted > 0 and os.clock() >= lookAt then
			lookAt = os.clock() + L.look
			local parts = MeshKit.templates(wanted)
			ask(parts :: any)
			hang(parts)
		end
	end)
end

function Fetch.warm(sets: { string })
	for _, set in sets do
		if not table.find(wanted, set) then
			table.insert(wanted, set)
			lookAt = 0
		end
	end
	keep()
end

function Fetch.cool()
	if link then
		link:Disconnect()
		link = nil
	end
	if rack then
		rack:Destroy()
		rack = nil
	end
	table.clear(hung)
	table.clear(wanted)
end

-- Nothing on its way for a moment. Not a measure of how much is left, only of whether anything is
local function calm(): () -> boolean
	local since: number? = nil
	return function(): boolean
		local open: any = ContentProvider.RequestQueueSize
		if type(open) == "number" and open > 0 then
			since = nil
			return false
		end
		local from = since or os.clock()
		since = from
		return os.clock() - from >= L.calm
	end
end

function Fetch.cover(model: Instance, seconds: number, shut: (() -> ())?)
	local parts: { MeshPart } = {}
	local all = model:GetDescendants()
	for _, d in all do
		if d:IsA("MeshPart") then
			table.insert(parts, d)
		end
	end
	local paged = up
	local by = os.clock() + seconds
	if hang(parts) == 0 and not paged then
		return -- all of it was on screen before
	end
	if shut then
		shut()
	end
	keep()
	local job = ask(all)
	if job.over and #hung == 0 then
		return -- nothing in it that loads
	end
	local quiet = calm()
	local most = if paged then L.pictures else seconds
	local settle: number? = nil
	while os.clock() < by do
		if job.over then
			settle = settle or os.clock() + most -- the sounds are fetched too: that queue may never be empty
			if quiet() or os.clock() >= settle then
				break
			end
		end
		if paged then
			progress(0.6 + 0.35 * math.clamp(job.came / math.max(job.count, 1), 0, 1))
		end
		task.wait()
	end
	if not paged then
		Fetch.cool()
	end
end

function Fetch.light(stood: () -> number, stop: (() -> boolean)?)
	if not up then
		return
	end
	Fetch.cool() -- all of it has been before the lens: now the place itself is drawn
	Fetch.hold(
		function()
			return stood() >= L.light or (stop ~= nil and stop())
		end,
		0.95,
		1,
		function()
			return stood() / L.light
		end
	)
end

-- The loading page -----------------------------------------------------------------------------------------------------------------

function Fetch.begin()
	up = true
	progress(0.05)
	local pictures = Theme.Picture.poster
	tell("UiPicture", pictures.toystorm or "")
	task.spawn(function()
		local n = math.random(1, #Ui.Tips)
		while up do
			tell("UiTip", Ui.Tips[n])
			n = n % #Ui.Tips + 1
			task.wait(L.tip)
		end
	end)
	Fetch.warm({ "workshop", "stand" })
end

function Fetch.start()
	began = os.clock()
	task.delay(L.longest + L.late, function() -- whatever hangs or breaks
		Fetch.done()
	end)
end

function Fetch.done(): boolean
	if not up then
		return false
	end
	up = false
	progress(1)
	Fetch.cool()
	tell("UiReady", true)
	return true
end

return Fetch
