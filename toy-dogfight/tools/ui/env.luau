--!nocheck
-- A client on the harness, complete enough to run every screen: gui signals, sizes, a match, a profile and a server that
-- answers Action. Used by tests/ui.luau and tools/ui/shoot.luau.
local H = require("../harness")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2, UDim2 = roblox.Vector2, roblox.UDim2

local Env = {}
local viewport = Vector2.new(1280, 720)
local notch -- { glass, at: where the safe area begins on it, safeAt: AbsolutePosition of a gui in the safe area }
Env.NOTCH = { glass = { 874, 401 }, at = { 62, 20 } } -- with size = { 750, 381 }: an iPhone lying on its side

local function prop(class, name, get, set)
	pcall(roblox.implementProperty, class, name, get, set)
end
local function sig(class, name)
	prop(class, name, function(self)
		return H.sigFor(self, name)
	end)
end
for _, name in { "MouseEnter", "MouseLeave", "InputBegan", "InputEnded", "InputChanged" } do
	sig("GuiObject", name)
end
sig("GuiButton", "Activated")
sig("TextBox", "FocusLost")

pcall(roblox.implementMethod, "Model", "PivotTo", function(self, cf)
	local main = self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart", true)
	if not main then
		return
	end
	local by = cf * main.CFrame:Inverse()
	for _, part in self:GetDescendants() do
		if part:IsA("BasePart") then
			part.CFrame = by * part.CFrame
		end
	end
end)

pcall(roblox.implementMethod, "PVInstance", "GetPivot", function(self)
	local main = self:IsA("BasePart") and self or self.PrimaryPart or self:FindFirstChildWhichIsA("BasePart", true)
	return main and main.CFrame or roblox.CFrame.new()
end)

for class, names in { WorldRoot = { "BulkMoveTo" }, ParticleEmitter = { "Emit", "Clear" }, Trail = { "Clear" }, Sound = { "Play", "Stop" } } do
	for _, name in names do
		pcall(roblox.implementMethod, class, name, function(self, n)
			if name == "Emit" and Env.puffs then -- for the pictures (shoot.luau)
				table.insert(Env.puffs, { e = self, n = n, cf = self.Parent.CFrame, at = Env.seconds() })
			end
		end)
	end
end

-- Enough layout for touch tests: position, size, anchor and scale. No lists.
local function rect(inst)
	if inst.ClassName == "ScreenGui" then
		if notch then
			-- as measured in Studio: the corner of the safe area is (0, -58), the glass goes on to the left, above and below it
			return if inst.ScreenInsets.Name == "None" then -notch.at + notch.safeAt else notch.safeAt, if inst.ScreenInsets.Name == "None" then notch.glass else viewport
		end
		return Vector2.zero, viewport
	end
	local scale, node = 1, inst
	while node and node.ClassName ~= "ScreenGui" do
		local s = node:FindFirstChildOfClass("UIScale")
		if s then
			scale *= s.Scale
		end
		node = node.Parent
	end
	if not inst.Parent or not (inst.Parent:IsA("GuiObject") or inst.Parent.ClassName == "ScreenGui") then
		return Vector2.zero, Vector2.zero
	end
	local at, size = rect(inst.Parent)
	local own = inst:FindFirstChildOfClass("UIScale")
	local up = scale / (own and own.Scale or 1)
	local w = (size.X * inst.Size.X.Scale) * (own and own.Scale or 1) + inst.Size.X.Offset * scale
	local h = (size.Y * inst.Size.Y.Scale) * (own and own.Scale or 1) + inst.Size.Y.Offset * scale
	local x = at.X + size.X * inst.Position.X.Scale + inst.Position.X.Offset * up - inst.AnchorPoint.X * w
	local y = at.Y + size.Y * inst.Position.Y.Scale + inst.Position.Y.Offset * up - inst.AnchorPoint.Y * h
	return Vector2.new(x, y), Vector2.new(w, h)
end
Env.rect = rect
-- lune keeps these as plain values nobody has set, so the harness sets them itself
local function measure(inst)
	for _, d in inst:GetDescendants() do
		if d:IsA("GuiObject") then
			d.AbsolutePosition, d.AbsoluteSize = rect(d)
		end
	end
end

function Env.profile(change)
	local view = {
		parts = 286, xp = 900, level = 7, owned = { sprout = true, dart = true, bumble = true, rocket = true, duck = true },
		equipped = { Plane = "dart", Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard", Missile = "rocket", Hat = "" },
		goals = {
			{ id = "e_smash", text = "Smash 25 things", progress = 25, target = 25, reward = 40, claimed = false },
			{ id = "m_base", text = "Pop 20 enemy toys", progress = 13, target = 20, reward = 60, claimed = false },
			{ id = "h_win", text = "Win 2 missions", progress = 2, target = 2, reward = 90, claimed = true },
		},
		goalsResetAt = 1000000 + 18600, dailyReady = true, dailyParts = 60,
		settings = { HintLock = true, HintMissile = true, HintBoost = true, HintBattery = true, HintRoll = true, HintJob = true, HintBrake = true },
		stats = { match = 11, op = 11, down = 64, smash = 210, toy = 22, win = 6, dodge = 4 },
		tutorialDone = true, vip = false, status = "ready", levelInto = 320, levelNeed = 552, stars = 0,
		medals = { firstDown = true }, friends = { "Mia_Flies" },
		records = { downs = 9, base = 12, score = 1310, damage = 610 }, mastery = { dart = 2, sprout = 1 }, masteryPoints = { dart = 210, sprout = 64 },
		secrets = { cupboard = true, tv = true }, flying = "dart", picks = 0,
		ops = { toystorm = { stars = 2, best = 171, level = 1, byLevel = { 2, 0, 0 }, fails = 0 } }, nextOp = "rubberduck", nextLevel = 1, opsWon = 2, opStars = 2,
	}
	for _, item in { "p_classic", "d_none", "d_star", "t_air", "b_bricks", "r_standard", "p_sky" } do
		view.owned[item] = true
	end
	for key, value in change or {} do
		view[key] = value
	end
	return view
end

local NAMES = { "SkyBiscuit", "Pickles", "Marmalade", "Noodle", "Rusty", "Teaspoon", "Mia_Flies", "Captain Crumb", "Buttons", "Zip", "Domino", "Waffles" }

-- opts: touch, size = {w, h}, quiet, profile, state(fn)
function Env.new(opts)
	opts = opts or {}
	viewport = Vector2.new(opts.size and opts.size[1] or 1280, opts.size and opts.size[2] or 720)
	notch = opts.notch and { glass = Vector2.new(table.unpack(opts.notch.glass)), at = Vector2.new(table.unpack(opts.notch.at)), safeAt = Vector2.new(0, -58) }
	-- the client waits for remotes the server makes
	local h = H.new({ side = "server", quiet = opts.quiet ~= false, touch = opts.touch, studio = true })
	h.require("Shared/Net")
	h.side = "client"
	h.epoch = 1000000
	h.localPlayer = h.addPlayer("SkyBiscuit", 101)
	h.localPlayer.WaitForChild = nil
	h.services.Players = setmetatable({ LocalPlayer = h.localPlayer, PlayerAdded = H.signal(), PlayerRemoving = H.signal(), GetPlayers = function()
		return { h.localPlayer }
	end }, {})
	local I = h.env.Instance
	h.env.Instance = {
		new = function(class, parent)
			local inst = I.new(class)
			if inst:IsA("GuiObject") or class == "ScreenGui" then
				inst.AbsolutePosition, inst.AbsoluteSize = Vector2.zero, class == "ScreenGui" and viewport or Vector2.zero
			end
			inst.Parent = parent
			return inst
		end,
		fromExisting = I.fromExisting,
	}
	-- lune's two-value sequences repeat the first value
	for kind, key in { ColorSequence = "ColorSequenceKeypoint", NumberSequence = "NumberSequenceKeypoint" } do
		local real, point = roblox[kind], roblox[key]
		h.env[kind] = { new = function(a, b)
			if type(a) == "table" then
				return real.new(a)
			end
			return real.new({ point.new(0, a), point.new(1, b == nil and a or b) })
		end }
	end
	h.camera.ViewportSize = viewport
	-- the engine tells every ScreenGui its place once it is on screen
	h.fit = function()
		for _, screen in h.gui:GetChildren() do
			if screen.ClassName == "ScreenGui" then
				screen.AbsolutePosition, screen.AbsoluteSize = rect(screen)
				H.sigFor(screen, "prop:AbsoluteSize"):Fire()
				H.sigFor(screen, "prop:AbsolutePosition"):Fire()
			end
		end
	end
	-- another size, as when a phone reports its real one late or a window is pulled
	h.resize = function(w, tall)
		viewport = Vector2.new(w, tall)
		h.camera.ViewportSize = viewport
		h.fit()
	end
	if notch then
		h.glass, h.corner = notch.glass, notch.safeAt - notch.at
		local bootClient = h.bootClient
		h.bootClient = function()
			bootClient()
			h.fit()
		end
	end
	h.measure = function()
		measure(h.gui)
	end
	local gui = I.new("Folder")
	gui.Name = "PlayerGui"
	gui.Parent = h.game:GetService("StarterGui")
	h.gui = gui
	h.localPlayer.gui = gui
	local uis = h.services.UserInputService
	uis.GetFocusedTextBox = function() end
	for _, name in { "WindowFocusReleased", "WindowFocused", "TextBoxFocused", "TextBoxFocusReleased" } do
		uis[name] = H.signal()
	end
	if opts.touch then
		uis.PreferredInput = h.env.Enum.PreferredInput and h.env.Enum.PreferredInput.Touch
		uis.MouseEnabled, uis.KeyboardEnabled = false, false
	end

	-- Roblox's own screens. `coreFails` calls fail first, as they do while the client is still starting.
	h.core, h.coreSet, h.coreFails = {}, {}, opts.coreFails or 0
	local function try(list, key, value)
		if h.coreFails > 0 then
			h.coreFails -= 1
			error(tostring(key) .. " has not been registered by the CoreScripts")
		end
		list[key] = value
	end
	h.services.StarterGui = {
		SetCoreGuiEnabled = function(_, kind, on)
			try(h.core, kind.Name, on)
		end,
		SetCore = function(_, key, value)
			try(h.coreSet, key, value)
		end,
	}
	h.chatWindow, h.chatBar = { Enabled = true }, { IsFocused = false }
	local make = h.env.Instance.new
	h.env.Instance = {
		new = function(class, ...)
			local made = make(class, ...)
			if class == "Attachment" then
				made.WorldPosition = h.env.Vector3.zero -- solved by the engine; nothing here looks at it
			end
			return made
		end,
	}
	h.invites, h.mayInvite = {}, opts.mayInvite ~= false
	h.services.SocialService = {
		CanSendGameInviteAsync = function()
			return h.mayInvite
		end,
		PromptGameInvite = function(_, _, options)
			table.insert(h.invites, options.LaunchData)
		end,
	}
	h.services.TextChatService = {
		FindFirstChildOfClass = function(_, class)
			return class == "ChatWindowConfiguration" and h.chatWindow or class == "ChatInputBarConfiguration" and h.chatBar or nil
		end,
		FindFirstChild = function() end,
	}

	local Lighting = h.game:GetService("Lighting")
	Lighting.Ambient, Lighting.OutdoorAmbient = h.env.Color3.new(0.42, 0.43, 0.47), h.env.Color3.new(0.5, 0.52, 0.56)
	Lighting.Brightness, Lighting.ClockTime, Lighting.GlobalShadows = 2.4, 11, true

	local state = I.new("Folder")
	state.Name = "MatchState"
	h.state = state
	for key, value in { Ready = true, Phase = "Playing", EndsAt = h.epoch + 137, RedBase = 0.82, BlueBase = 0.64, Pillows = 0, BaseHitAt1 = 0, BaseHitAt2 = 0, RedScore = 82, BlueScore = 64, MatchId = 1, RedHome = "Kitchen", BlueHome = "Living", Mode = "Hangar", Map = "House", MapReady = true, Timetable = 1, AgainCount = 0, AgainNeed = 1 } do
		state:SetAttribute(key, value)
	end
	local slots = I.new("Folder")
	slots.Name = "Slots"
	slots.Parent = state
	local planes = { "dart", "sprout", "bumble", "loop", "comet", "mallard" }
	for i = 1, 12 do
		local s = I.new("Folder")
		s.Name = tostring(i)
		for key, value in {
			Name = NAMES[i], UserId = i == 7 and 102 or 0, Team = i % 2 == 1 and 1 or 2, PlaneId = planes[(i - 1) % 6 + 1], Paint = "p_classic", Decal = "d_none",
			Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard", Squad = 0, Alive = true, Health = 100, MaxHealth = 100, Kills = 0, Deaths = 0,
			Assists = 0, Score = 0, Batteries = 0, Power = 1, Toys = 0, Smashed = 0, BaseDamage = 0, Jobs = 0, Special = "", SpecialAmmo = 0, Protected = false, RespawnAt = 0, Vip = false, Mastery = i == 1 and 3 or 0, Explorer = false,
		} do
			s:SetAttribute(key, value)
		end
		s.Parent = slots
	end
	local rooms = I.new("Folder")
	rooms.Name = "Rooms"
	rooms.Parent = state
	for id, owner in { Kitchen = 1, Hallway = 0, Living = 2 } do
		local r = I.new("Folder")
		r.Name = id
		r:SetAttribute("Owner", owner)
		r:SetAttribute("Progress", owner == 1 and -1 or owner == 2 and 1 or 0)
		r:SetAttribute("LockedUntil", 0)
		r.Parent = rooms
	end
	for name, values in { Targets = {}, Op = {}, Job = { Kind = "", State = "", Owner = 0, StartsAt = 0, EndsAt = 0, Share = 1, Carrier1 = 0, Carrier2 = 0, Red = 0, Blue = 0 } } do
		local folder = I.new("Folder")
		folder.Name = name
		for key, value in values do
			folder:SetAttribute(key, value)
		end
		folder.Parent = state
	end
	local pickups = I.new("Folder")
	pickups.Name = "Pickups"
	pickups.Parent = state
	for _, spot in h.require("Shared/Layout").Pickups do
		local p = I.new("Folder")
		p.Name = spot.id
		p:SetAttribute("Kind", spot.kinds[1])
		p:SetAttribute("Available", true)
		p:SetAttribute("RespawnAt", 0)
		p.Parent = pickups
	end
	local train = I.new("Folder")
	train.Name = "Train"
	train:SetAttribute("Active", false)
	train:SetAttribute("HasPrize", false)
	train:SetAttribute("OpensAt", 0)
	train:SetAttribute("StartedAt", 0)
	train.Parent = state
	state.Parent = h.game:GetService("ReplicatedStorage")
	local house = I.new("Folder")
	house.Name = "House"
	house.Parent = h.workspace

	h.view = opts.profile or Env.profile()
	h.asked = {}
	function h.push(change)
		for key, value in change or {} do
			h.view[key] = value
		end
		h.receive("Profile", table.clone(h.view))
	end
	h.onInvoke = function(_, name, data)
		table.insert(h.asked, { name = name, data = data })
		if h.answer then
			local a = h.answer(name, data)
			if a then
				return a
			end
		end
		if name == "GetProfile" then
			return { ok = true, profile = h.view }
		end
		return { ok = true }
	end
	-- every PreloadAsync answers at once: Success or Failure
	function h.pictures(there)
		h.services.ContentProvider = h.stub("ContentProvider", {
			PreloadAsync = function(_, list, fn)
				for i in if fn then list else {} do
					fn("rbxassetid://" .. i, h.env.Enum.AssetFetchStatus[if there then "Success" else "Failure"])
				end
			end,
		})
	end
	-- src/first is not mounted by the harness. `logo`: as if tools/paste_ids.py had written this id into it
	function h.loading(logo)
		local text = fs.readFile("src/first/Loading.client.luau")
		if logo then
			local n
			text, n = string.gsub(text, 'local LOGO = "[^"]*"', `local LOGO = "{logo}"`)
			assert(n == 1)
		end
		h.services.ReplicatedFirst = { RemoveDefaultLoadingScreen = function() end }
		local fn = luau.load(luau.compile(text), { debugName = "Loading", environment = h.env, injectGlobals = false })
		h.spawn(fn)
	end
	function h.slot(n)
		return slots:FindFirstChild(tostring(n))
	end
	-- takes seat 1
	function h.sit(alive)
		local s = h.slot(1)
		s:SetAttribute("UserId", 101)
		s:SetAttribute("Alive", alive ~= false)
	end
	function h.click(button)
		H.sigFor(button, "Activated"):Fire()
	end
	-- the first visible thing called `name` on a screen
	function h.find(screenName, name)
		local s = gui:FindFirstChild(screenName)
		return s and s:FindFirstChild(name, true)
	end
	function h.touch(id, phase, x, y)
		h.fingers = h.fingers or {}
		local input = h.fingers[id] or { UserInputType = h.env.Enum.UserInputType.Touch, KeyCode = h.env.Enum.KeyCode.Unknown }
		h.fingers[id] = input
		input.Position = h.env.Vector3.new(x, y, 0)
		input.UserInputState = h.env.Enum.UserInputState[phase]
		local name = phase == "Begin" and "InputBegan" or phase == "Change" and "InputChanged" or "InputEnded"
		uis[name]:Fire(input, false)
		if phase == "End" then
			h.fingers[id] = nil
		end
	end
	return h
end

return Env
