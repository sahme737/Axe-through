--!nocheck
-- Every screen of the real client: opens, closes, follows the profile and the match, on a desk and under two thumbs.
local Env = require("../tools/ui/env")
local H = require("../tools/harness")
local Vector2 = require("@lune/roblox").Vector2

local function boot(opts)
	local h = Env.new(opts)
	h.bootClient()
	h.track(h.state)
	h.push()
	h.step(1 / 60, 30)
	h.Kit = h.require("Client/UiKit")
	h.C = function(name)
		return h.require("Client/Controllers/" .. name)
	end
	return h
end
local function clean(h, where)
	assert(#h.errors == 0, where .. ": " .. tostring(h.errors[1]))
end
local function screens(h)
	local n = 0
	for _, g in h.gui:GetChildren() do
		n += #g:GetDescendants() + 1
	end
	return n
end
local function shown(h, name)
	local g = h.gui:FindFirstChild(name)
	return g ~= nil and g.Enabled
end
local function asked(h, name)
	local n, last = 0, nil
	for _, a in h.asked do
		if a.name == name then
			n, last = n + 1, a.data
		end
	end
	return n, last
end
local function key(h, code, up)
	local uis = h.services.UserInputService
	local input = { KeyCode = h.env.Enum.KeyCode[code], UserInputType = h.env.Enum.UserInputType.Keyboard, Position = h.env.Vector3.zero }
	uis.InputBegan:Fire(input, false)
	uis.InputEnded:Fire(input, false)
end

-- from the menu into a battle, or into a mission
local function fly(h, id)
	h.C("Home").choose(id or "battle", true)
	h.state:SetAttribute("Mode", if id then "Op" else "Battle")
	h.click(h.find("Home", "Play"))
end

-- the films have their own tests: over with them
local function skipFilms(h)
	for _ = 1, 600 do -- its set may still be going up
		if h.C("Cutscene").playing() then
			break
		end
		h.step(1 / 60, 1)
	end
	for i = 1, 60 do
		if i > 3 and not h.C("Cutscene").playing() then
			break
		end
		h.spawn(h.C("Cutscene").skip) -- the next set may take a moment
		h.step(1 / 60, 3)
	end
end

local PAGES = { { "HANGAR", "Hangar", "Hangar", "Back" }, { "MISSILES", "Hangar", "Hangar", "Back" }, { "AllStars", "Goals", "Goals", "Back" }, { "Settings", "Settings", "Settings", "Close" } }

local lastGui
for _, set in { { 1280, 720, false }, { 844, 390, true }, { 667, 375, true }, { 1180, 820, true } } do
	local at = `{set[1]}x{set[2]}`
	local h = boot({ size = { set[1], set[2] }, touch = set[3] })
	clean(h, at .. " boot")
	assert(shown(h, "Home") and not shown(h, "Hud"), at .. " starts at home")
	h.step(1 / 60, 60 * (h.require("Shared/Config/Ui").Loading.light + 0.5)) -- nothing to load, but Roblox needs that long to light the hangar
	assert(h.gui:GetAttribute("UiReady") == true, "loading screen can go")

	-- every page opens from its door, covers home, and closes again; twice round must leave nothing behind
	local function round()
		for _, page in PAGES do
			h.click(h.find("Home", page[1]))
			h.step(1 / 60, 40)
			assert(h.C(page[2]).isOpen() and shown(h, page[3]), at .. " open " .. page[2])
			assert(not shown(h, "Home"), "home rests behind a full page")
			h.click(h.find(page[3], page[4]))
			h.step(1 / 60, 40)
			assert(not h.C(page[2]).isOpen() and not shown(h, page[3]) and shown(h, "Home"), at .. " close " .. page[2])
		end
		h.push()
		h.step(1 / 60, 60)
	end
	round()
	local before = screens(h)
	round()
	round()
	assert(screens(h) == before, `{at} screens grew from {before} to {screens(h)}`)
	-- B or Backspace is always the way out
	for _, page in PAGES do
		h.click(h.find("Home", page[1]))
		h.step(1 / 60, 3)
		key(h, page[2] == "Goals" and "ButtonB" or "Backspace")
		h.step(1 / 60, 3)
		assert(not h.C(page[2]).isOpen(), at .. " back out of " .. page[2])
	end
	clean(h, at .. " pages")
	lastGui = h.gui
end
-- A UIGradient on a CanvasGroup tints everything inside it
for _, g in lastGui:GetDescendants() do
	assert(g.ClassName ~= "CanvasGroup" or not g:FindFirstChildOfClass("UIGradient"), "gradient on a CanvasGroup: " .. g:GetFullName())
end
print("ui: pages open and close, nothing left behind")

-- The profile reaches the screens; ids of 0 are never sold
do
	local h = boot({})
	h.push({ parts = 12345 })
	h.step(1 / 60, 90)
	local found = false
	for _, d in h.gui.Home:GetDescendants() do
		found = found or (d.ClassName == "TextLabel" and d.Text == "12,345")
	end
	assert(found, "parts on the home screen")
	local Shop = h.require("Shared/Config/Shop")
	local selling = false
	for _, group in Shop do
		if type(group) == "table" then
			for _, item in group do
				selling = selling or (type(item) == "table" and type(item.id) == "number" and item.id ~= 0)
			end
		end
	end
	h.C("Hangar").open("looks")
	h.step(1 / 60, 5)
	assert(selling or #h.C("ShopUi").sets() == 0, "nothing without an id is for sale")
	h.click(h.find("Hangar", "p_sky"))
	h.step(1 / 60, 60)
	assert(asked(h, "BuyCosmetic") == 0, "looking buys nothing")
	h.C("Hangar").close()

	-- a plane: look at it, buy it with one press, fly it
	local Hangar = h.C("Hangar")
	h.push({ parts = 9000 })
	Hangar.open("planes", "loop")
	h.step(1 / 60, 40)
	assert(asked(h, "BuyPlane") == 0 and asked(h, "Equip") == 1, "only the sky is worn")
	h.answer = function(name, data)
		if name == "BuyPlane" then
			h.view.owned[data.id] = true
			h.push({ parts = h.view.parts - 1100 })
			return { ok = true, id = data.id }
		end
		return nil
	end
	local main = h.find("Hangar", "Main")
	h.click(main)
	h.click(main)
	h.step(1 / 60, 90)
	local bought, what = asked(h, "BuyPlane")
	assert(bought == 1 and what.id == "loop", "one press, one plane")
	local _, worn = asked(h, "Equip")
	assert(worn.slot == "Plane" and worn.id == "loop", "and you sit in it")
	assert(Hangar.isOpen(), "pressed twice: still here")
	-- too dear: no request, and a try costs nothing
	h.push({ parts = 10 })
	Hangar.close()
	Hangar.open("planes", "comet")
	h.step(1 / 60, 40)
	h.click(main)
	assert(asked(h, "BuyPlane") == 1, "not enough coins")
	assert(h.find("Hangar", "Try").Visible, "TRY ONE MISSION")
	h.push({ tried = { comet = true } })
	h.step(1 / 60, 2)
	h.click(h.find("Hangar", "Try"))
	assert(asked(h, "TryPlane") == 0, "one try a day")
	h.push({ tried = {} })
	h.step(1 / 60, 2)
	h.answer = function(name)
		return name == "TryPlane" and { ok = false, error = "Not now" } or nil
	end
	h.click(h.find("Hangar", "Try"))
	assert(asked(h, "TryPlane") == 1)
	-- a refusal puts the button back
	h.answer = function(name)
		return name == "BuyMissile" and { ok = false, error = "Not now" } or nil
	end
	h.push({ parts = 9000 })
	Hangar.close()
	Hangar.open("missiles", "swarm")
	h.step(1 / 60, 40)
	h.click(main)
	h.step(1 / 60, 10)
	h.answer = nil
	h.click(main)
	h.step(1 / 60, 30)
	assert(asked(h, "BuyMissile") == 2, "can try again after a refusal")
	Hangar.close()

	-- settings are kept and sent once per change, not once per step
	local Settings = h.C("Settings")
	Settings.set("Music", 0.1)
	Settings.set("Music", 0.2)
	Settings.set("Music", 0.3)
	h.step(1 / 60, 90)
	local times, last = asked(h, "SetSetting")
	assert(times == 1 and last.key == "Music" and last.value == 0.3, "one save for a drag")
	assert(h.find("Home", "SaveNote") == nil or not h.find("Home", "SaveNote").Visible, "no warning when saving works")
	h.push({ status = "temporary" })
	h.step(1 / 60, 5)
	local noted = false
	for _, d in h.gui.Home:GetDescendants() do
		noted = noted or (d.ClassName == "TextLabel" and d.Visible and string.find(string.lower(d.Text), "sav") ~= nil)
	end
	clean(h, "saving")
	assert(noted, "a temporary profile says so")
	clean(h, "profile")
end
print("ui: hangar, missiles, settings follow the server")

local function sent(h, name)
	local n = 0
	for _, s in h.sent do
		n += s.name == name and 1 or 0
	end
	return n
end

-- Team jobs: what each side reads, who has it, pips, both ends, one hint
do
	local h = boot({ profile = Env.profile({ settings = { HintLock = true, HintMissile = true, HintBoost = true, HintBattery = true, HintRoll = true } }) })
	fly(h)
	h.sit()
	h.step(1 / 60, 400)
	local Missions, Ui = h.require("Shared/Config/Missions"), h.require("Shared/Config/Ui")
	local job = h.state.Job
	local function set(values)
		for key, value in { Kind = "", State = "on", Owner = 0, Share = 1, Carrier1 = 0, Carrier2 = 0, Red = 0, Blue = 0, EndsAt = h.epoch + h.now + 40 } do
			job:SetAttribute(key, values[key] == nil and value or values[key])
		end
		h.step(1 / 60, 3)
	end
	local function says(text)
		for _, item in h.find("Hud", "JobLine"):GetDescendants() do
			if item:IsA("TextLabel") and item.Text == text then
				return true
			end
		end
		return false
	end
	local function lit()
		local n = 0
		for _, pip in h.find("Hud", "Pips"):GetChildren() do
			n += pip:IsA("Frame") and pip.BackgroundColor3 ~= Ui.Color.ink and 1 or 0
		end
		return n
	end
	set({ Kind = "bomber", Owner = 1 })
	h.C("Pilot").alive = function()
		return true
	end
	h.C("Pilot").state = { boost = 1, boosting = false, position = h.env.Vector3.new(0, 50, 0), rollTime = 0, rollCooldown = 0, speed = 64, bank = 0, stun = 0 }
	h.renderSteps.Pilot = nil
	h.step(1 / 60, 500)
	local _, hint = asked(h, "SetSetting")
	assert(hint and hint.key == "HintJob", "the first job has its hint")
	assert(says(Missions.Jobs.bomber.ours) and h.find("Hud", "JobLine").Visible, "ours")
	set({ Kind = "bomber", Owner = 2 })
	assert(says(Missions.Jobs.bomber.theirs), "theirs")
	set({ Kind = "toaster", Owner = 2, Blue = 3 })
	assert(h.find("Hud", "Pips").Visible and lit() == 3, "three slices")
	set({ Kind = "boats", Red = 2, Blue = 1 })
	assert(lit() == 3, "two boats and one")
	set({ Kind = "plan", Carrier1 = 1 })
	assert(says(Ui.Job.home) and not h.find("Hud", "Pips").Visible, "home with the plan")
	set({ Kind = "train", Carrier1 = 1 })
	assert(says(Ui.Job.throw), "the firework goes to them")
	set({ Kind = "plan", Carrier2 = 2 })
	assert(says(Ui.Job.thief), "a thief")
	set({ Kind = "jar", Carrier1 = 7 })
	assert(says(Ui.Job.guard), "a friend has it")
	-- the marker stands in the doorway on the way there, and on the goal itself once that is in sight
	local cf = h.env.CFrame.new(150, 60, 34) * h.env.CFrame.Angles(0, math.rad(90), 0)
	h.C("RemotePlanes").pose = function(n)
		return n == 1 and cf or nil, 60
	end
	h.C("CameraRig").mode = function() end
	h.renderSteps.CameraRig, h.renderSteps.Camera = nil, nil
	local door = h.require("Shared/Layout").Openings[1].position
	h.C("Things").way = function()
		return door
	end
	local function gate()
		h.camera.CFrame = cf
		h.step(1 / 60, 1)
		return h.find("Hud", "Gate") or h.gui:FindFirstChild("Gate", true)
	end
	set({ Kind = "plan", Carrier1 = 1 })
	assert(gate().Visible, "through this door")
	h.C("Things").way = nil
	assert(not gate().Visible, "straight there")
	set({}) -- a knock-out ends it without a word
	assert(not h.find("Hud", "JobLine").Visible, "gone without news")
	local function reads(event, text)
		h.step(1 / 60, 600)
		h.receive("Game", "Job", event)
		h.step(1 / 60, 3)
		for _, item in h.gui:GetDescendants() do
			if item:IsA("TextLabel") and item.Text == text then
				return true
			end
		end
		return false
	end
	assert(reads({ kind = "plan", state = "end", owner = 0, winner = 1, helpers = { 1 } }, Missions.Jobs.plan.won), "won")
	assert(reads({ kind = "plan", state = "end", owner = 0, winner = 2 }, Missions.Jobs.plan.lost), "lost")
	assert(reads({ kind = "bomber", state = "end", owner = 2, winner = 1 }, Missions.Jobs.bomber.lost), "we popped their bomber")
	assert(reads({ kind = "bomber", state = "end", owner = 2, winner = 2 }, Missions.Jobs.bomber.won), "their bomber got through")
end
print("ui: team jobs read right for both sides")

-- A fight: one warning at a time, the rest of the screen steps aside, and one lesson each
do
	local h = boot({ touch = true, size = { 667, 375 }, profile = Env.profile({ settings = { HintLock = true, HintMissile = true, HintBoost = true, HintBattery = true, HintJob = true } }) })
	fly(h)
	h.sit()
	local V, CF = h.env.Vector3.new, h.env.CFrame
	h.C("Pilot").alive = function()
		return true
	end
	local at = { [1] = CF.new(0, 50, 0), [2] = CF.new(20, 55, -90), [6] = CF.new(30, 50, 60), [7] = CF.new(-20, 55, -90) }
	h.C("RemotePlanes").pose = function(n)
		return at[n], 40
	end
	h.C("RemotePlanes").sees = function()
		return true
	end
	h.C("CameraRig").mode = function() end
	local Ui, T = h.require("Shared/Config/Ui"), h.C("Threat")
	local Flight = h.require("Shared/Config/Flight")
	local fields = {}
	h.renderSteps.Pilot, h.renderSteps.Threat = nil, nil
	h.env.game:GetService("RunService"):BindToRenderStep("Pretend", 209, function()
		h.camera.CFrame = CF.new(0, 57, 24)
		h.C("Pilot").state = { boost = 1, boosting = false, position = V(0, 50, 0), rollTime = 0, rollCooldown = fields.cooling or 0, speed = 64, bank = 0, stun = 0 }
		T.behind, T.missile, T.rollNow, T.fighting, T.losing, T.slowDown = fields.behind, fields.missile, fields.rollNow or false, fields.fighting or false, 0, fields.slowDown or false
	end)
	local function now(values, frames)
		fields = values
		h.step(1 / 60, frames or 2)
	end
	local function up(name)
		local gui = h.gui:FindFirstChild(name, true)
		return gui ~= nil and gui.Visible
	end
	local function words()
		return h.gui:FindFirstChild("Alert", true):FindFirstChild("Words", true).Text
	end
	h.state.Job:SetAttribute("Kind", "bomber")
	h.state.Job:SetAttribute("State", "on")
	h.state.Job:SetAttribute("Owner", 1)
	h.state.Job:SetAttribute("EndsAt", h.epoch + h.now + 60)
	now({}, 500)
	assert(up("JobLine") and not up("Alert"), "quiet")
	now({ behind = 6, fighting = true, slowDown = true })
	assert(up("Alert") and words() == Ui.Fight.behind and not up("SlowDown"), "behind you")
	local _, hint = asked(h, "SetSetting")
	assert(hint.key == "HintBrake", "the brake, the first time it helps")
	now({ behind = 6, missile = 120, fighting = true })
	assert(words() == Ui.Fight.missile and up("MissileRing") and not up("RollNow"), "a missile first")
	h.measure()
	local far = h.gui:FindFirstChild("MissileRing", true).Size.X.Offset
	now({ missile = 30, rollNow = true, fighting = true })
	assert(words() == Ui.Fight.roll and up("RollNow") and h.gui:FindFirstChild("MissileRing", true).Size.X.Offset < far, "now")
	now({ missile = 30, rollNow = true, cooling = Flight.Roll.cooldown, fighting = true })
	assert(words() == Ui.Fight.turn and not up("RollNow"), "no roll left")
	-- under the plane, clear of every control
	h.measure()
	local p, s = Env.rect(h.gui:FindFirstChild("Alert", true))
	for _, name in { "Stick", "Lever", "Roll", "fire", "boost", "special", "lock" } do
		local q, r = Env.rect(h.find("Touch", name))
		assert(p.X >= q.X + r.X or q.X >= p.X + s.X or p.Y >= q.Y + r.Y or q.Y >= p.Y + s.Y, "the warning is on " .. name)
	end
	now({ fighting = true }, 20)
	assert(not up("JobLine") and not up("Alert") and not up("MissileRing"), "only the fight")
	local tags = 0
	for _, gui in h.gui.Marks.Root:GetChildren() do
		tags += gui.Name == "Name" and gui.Visible and 1 or 0
	end
	assert(tags == 0, "nobody else's name")
	h.C("Hud").hit(2, 10, 30, 3)
	now({ fighting = true })
	assert(up("Target"), "their health while you hit them")
	h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet", pos = V(20, 55, -90) })
	now({ fighting = true }, 24)
	assert(h.gui.Marks.Root:FindFirstChild("Pop").Visible, "POP!")
	now({}, 400)
	assert(up("JobLine") and not h.gui.Marks.Root:FindFirstChild("Pop").Visible, "and everything is back")
	now({ missile = 100, fighting = true }, 3)
	_, hint = asked(h, "SetSetting")
	assert(hint.key == "HintRoll", "ROLL, the first time it helps")
	clean(h, "fight")
end
print("ui: a fight, one warning at a time")

-- A phone with a notch: the camera fills the whole glass, ViewportSize and the buttons stop at the safe area. Markers belong on
-- the things in the picture, edge arrows inside the safe area.
do
	local spots = {}
	for _, notched in { false, true } do
		local h = boot({ touch = true, size = notched and { 750, 381 } or Env.NOTCH.glass, notch = notched and Env.NOTCH or nil })
		fly(h)
		h.sit()
		local V, CF = h.env.Vector3.new, h.env.CFrame
		h.C("Pilot").alive = function()
			return true
		end
		local at = { [1] = CF.new(0, 50, 0), [2] = CF.new(38, 62, -100), [4] = CF.new(-120, 50, 30) }
		h.C("RemotePlanes").pose = function(n)
			return at[n], 40
		end
		h.C("RemotePlanes").sees = function()
			return true
		end
		h.C("CameraRig").mode = function() end
		h.renderSteps.Pilot, h.renderSteps.Threat = nil, nil
		local eye = CF.lookAt(V(0, 57, 24), V(0, 50, -30))
		h.env.game:GetService("RunService"):BindToRenderStep("Pretend", 209, function()
			h.camera.CFrame, h.camera.FieldOfView = eye, 72
			h.C("Pilot").state = { boost = 1, boosting = false, position = V(0, 50, 0), rollTime = 0, rollCooldown = 0, speed = 64, bank = 0, stun = 0 }
			h.C("Lock").slot = 2
			h.C("Threat").missile = 100
		end)
		h.step(1 / 60, 90)
		local glass = Vector2.new(Env.NOTCH.glass[1], Env.NOTCH.glass[2])
		local corner = notched and h.corner or Vector2.zero
		local function middle(name)
			for _, gui in h.gui.Marks.Root:GetChildren() do
				if gui.Name == name and gui.Visible then
					local p, s = Env.rect(gui)
					return p + s / 2 - corner
				end
			end
			error("not on screen: " .. name)
		end
		for name, thing in { Lock = at[2], MissileRing = at[1] } do
			local x, y = h.Kit.project(eye, 72, glass, thing.Position)
			local found = middle(name)
			assert((found - Vector2.new(x, y)).Magnitude < 1, `{name} is at {found}, the plane at {x}, {y}`)
			spots[name] = spots[name] or found
			assert((spots[name] - found).Magnitude < 1, name .. " moved with the notch")
		end
		-- edges and thumbs: whichever way you look
		local own, room = Env.rect(h.gui.Hud)
		for turn = 0, 350, 10 do
			eye = CF.new(0, 57, 24) * CF.Angles(math.rad(turn % 60 - 30), math.rad(turn), 0)
			h.step(1 / 60, 2)
			for _, gui in h.gui.Marks.Root:GetChildren() do
				if gui.Name == "Pointer" and gui.Visible then
					local p, s = Env.rect(gui)
					local c = p + s / 2 - own
					assert(c.X > 25 and c.Y > 25 and c.X < room.X - 25 and c.Y < room.Y - 25, `an arrow at {c} of {room}, turned {turn}`)
				end
			end
		end
		local p, s = Env.rect(h.gui:FindFirstChild("Alert", true))
		for _, name in { "Stick", "Lever", "Roll", "fire", "boost", "special", "lock" } do
			local q, r = Env.rect(h.find("Touch", name))
			assert(p.X >= q.X + r.X or q.X >= p.X + s.X or p.Y >= q.Y + r.Y or q.Y >= p.Y + s.Y, "the warning is on " .. name)
		end
		-- a roll has begun: quiet until it is over
		h.env.game:GetService("RunService"):BindToRenderStep("Pretend", 209, function()
			h.C("Pilot").state = { boost = 1, boosting = false, position = V(0, 50, 0), rollTime = 0.3, rollCooldown = 2, speed = 64, bank = 0, stun = 0 }
			h.C("Threat").missile = 40
			h.C("Threat").rollNow = true
		end)
		h.step(1 / 60, 3)
		assert(not h.gui:FindFirstChild("Alert", true).Visible, "TURN HARD! in the middle of a roll")
		-- somebody goes down: the burst alone, then the news
		h.C("Hud").hit(2, 10, 60, 6)
		h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet", pos = at[2].Position })
		h.receive("Game", "Moment", { kind = "double", slot = 1, parts = 2 })
		h.C("Hud").hit(2, 10, 70, 7)
		h.step(1 / 60, 12)
		for _, gui in h.gui.Marks.Root:GetChildren() do
			assert(gui.Name ~= "Damage" or not gui.Visible, "a number on the burst")
		end
		assert(not h.C("Feed").busy(), "news on the burst")
		h.receive("Game", "Reward", { reason = "down", amount = 4 })
		h.receive("Game", "Reward", { reason = "moment", amount = 2 })
		h.C("Threat").missile = nil
		h.env.game:GetService("RunService"):BindToRenderStep("Pretend", 209, function()
			h.C("Pilot").state = { boost = 1, boosting = false, position = V(0, 50, 0), rollTime = 0, rollCooldown = 0, speed = 64, bank = 0, stun = 0 }
			h.C("Threat").missile, h.C("Threat").rollNow, h.C("Threat").fighting = h.pretendMissile, false, true
		end)
		h.step(1 / 60, 50)
		local call, plate = h.find("Feed", "Callout"), h.find("Feed", "Banner")
		assert(h.C("Feed").busy() and call.Visible and not plate.Visible, "then one line")
		local folded = false
		for _, d in call:GetDescendants() do
			folded = folded or (d:IsA("TextLabel") and d.Text == "+6")
		end
		assert(folded, "with all it earned")
		assert(#h.gui.Hud.Root.Gains:GetChildren() == 1, "and no +4 beside it") -- its list
		h.pretendMissile = 90
		h.step(1 / 60, 4)
		assert(not call.Visible and not plate.Visible and h.gui:FindFirstChild("Alert", true).Visible, "a missile silences the news")
		h.pretendMissile = nil
		h.step(1 / 60, 30)
		assert(call.Visible, "and what was hardly read comes back")
		clean(h, "notch")
	end
end
print("ui: a notch moves no marker")

-- The news in a fight: one at a time, nothing important lost, nothing for longer than two seconds
do
	local h = boot({ profile = Env.profile({ stats = { match = 5 }, tutorialDone = true, settings = {} }) })
	fly(h)
	h.sit()
	h.step(1 / 60, 400)
	local Feed, Threat, state = h.C("Feed"), h.C("Threat"), h.state
	local missile, fighting = nil, true
	h.env.game:GetService("RunService"):BindToRenderStep("Pretend", 209, function()
		Threat.missile, Threat.behind, Threat.rollNow, Threat.fighting = missile, nil, false, fighting
	end)
	h.C("Pilot").alive = function()
		return true
	end
	h.C("RemotePlanes").pose = function(n)
		return h.env.CFrame.new(n * 3, 50, -40), 60
	end
	state:SetAttribute("Phase", "Playing")
	local boxes = { h.find("Feed", "Banner"), h.find("Feed", "Callout") }
	local function up(words: string): boolean
		for _, box in boxes do
			for _, d in box:GetDescendants() do
				if box.Visible and d:IsA("TextLabel") and string.find(d.Text, words, 1, true) then
					return true
				end
			end
		end
		return false
	end
	-- seconds each of them is on screen in the next `time`
	local function read(time: number, ...: string): ...number
		local list, sums = { ... }, {}
		for _ = 1, time * 60 do
			h.step(1 / 60, 1)
			assert(not (boxes[1].Visible and boxes[2].Visible), "one at a time")
			for i, words in list do
				sums[i] = (sums[i] or 0) + (if up(words) then 1 / 60 else 0)
			end
		end
		return table.unpack(sums)
	end
	local gold = h.env.Color3.new(1, 1, 0)
	local function medal(rank: number?, title: string?)
		Feed.mine({ title = title or "MEDAL WON", short = "Medal won", rank = rank or 65, size = 2, parts = 1 })
	end
	h.step(1 / 60, 30)

	-- a job win and your medal in the same instant, either way round
	Feed.banner("BOMBER POPPED!", "", 1, 8, gold, gold, 2)
	medal()
	local win, own = read(6, "BOMBER POPPED!", "MEDAL WON")
	assert(win > 1 and own > 1, "win first")
	medal()
	Feed.banner("BOMBER POPPED!", "", 1, 8, gold, gold, 2)
	win, own = read(6, "BOMBER POPPED!", "MEDAL WON")
	assert(win > 1 and own > 1, "medal first")

	-- calls come through between your own lines, however many of those there are
	state:SetAttribute("Phase", "Finale")
	medal(20)
	Feed.banner("LAST MINUTE", "", 0, 6, nil, nil, nil, function()
		return state:GetAttribute("Phase") == "Finale"
	end)
	local sum = 0
	for i = 1, 12 do
		medal(20 + i)
		sum += read(0.5, "LAST MINUTE")
	end
	assert(sum > 0.8, "never between your lines")
	read(8, "")
	-- and wait behind a long warning for as long as they are true
	for _, true_ in { true, false } do
		missile = 90
		h.step(1 / 60, 3)
		Feed.banner("PILLOWS UP!", "", 1, 7, nil, nil, nil, function()
			return true_
		end)
		assert(read(12, "PILLOWS UP!") == 0, "a missile silences the news")
		missile = nil
		assert((read(4, "PILLOWS UP!") > 1) == true_, "lost, or old news")
	end

	-- hardly read when a missile comes: again. Read: not again
	for _, frames in { 6, 40, 70 } do
		for _, mine in { true, false } do
			if mine then
				medal()
			else
				Feed.banner("LAST SLICE!", "", 1, 9)
			end
			local words = if mine then "MEDAL WON" else "LAST SLICE!"
			assert(read(frames / 60, words) > 0)
			missile = 90
			h.step(1 / 60, 30)
			assert(not Feed.busy() and not up(words))
			missile = nil
			assert((read(5, words) > 1) == (frames < 48), `{words} after {frames} frames`)
		end
	end

	-- a full queue drops the least important
	missile = 90
	h.step(1 / 60, 3)
	Feed.banner("LAST MINUTE", "", 0, 6)
	for _ = 1, 5 do
		Feed.banner("ASSIST", "", 0, 1)
	end
	missile = nil
	assert(read(5, "LAST MINUTE") > 1, "pushed out by assists")

	-- a callout is gone in two seconds, whatever joins it, and nothing that came is lost
	medal(80, "TRIPLE DOWN")
	local longest, still = 0, 0
	for i = 1, 40 do
		if i % 4 == 0 and i < 24 then
			Feed.mine({ title = "TANK POPPED", short = "Tank popped", rank = 15, size = 0, parts = 0 })
		end
		for _ = 1, 6 do
			h.step(1 / 60, 1)
			still = if up("TRIPLE DOWN") then still + 1 / 60 else 0
			longest = math.max(longest, still)
		end
	end
	assert(longest > 1.4 and longest <= 2.02, `TRIPLE DOWN for {longest} s`)
	read(4, "")

	-- while a plane bursts the tutorial line is gone
	local Tutorial = h.C("Tutorial")
	local card = h.find("Tutorial", "Card")
	fighting = false
	h.step(1 / 60, 300)
	Tutorial.hint("battery")
	h.step(1 / 60, 3)
	assert(card.Visible, "a hint")
	h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet", pos = h.env.Vector3.new(6, 50, -40) })
	h.step(1 / 60, 1)
	for _ = 1, 50 do
		h.step(1 / 60, 1)
		assert(not card.Visible, "a hint over the burst")
	end
	clean(h, "news")
end
print("ui: news in a fight, nothing lost")

-- Paint in the shop is the paint, not what a side makes of it: the tiles and the big plane
do
	local h = boot({ profile = Env.profile({ parts = 9000 }) })
	local PlaneModel = h.require("Shared/PlaneModel")
	local build, sides = PlaneModel.build, {}
	PlaneModel.build = function(id, look, ...)
		if look.paint ~= "" and look.paint ~= "p_classic" then
			sides[look.team] = (sides[look.team] or 0) + 1
		end
		return build(id, look, ...)
	end
	h.C("Hangar").open("looks")
	h.step(1 / 60, 60)
	assert((sides[-1] or 0) > 3 and not sides[1] and not sides[2] and not sides[0], "paint shifted to a side")
end

-- On a phone your first takedown still takes the place of the tutorial line
do
	local h = boot({ touch = true, size = { 667, 375 }, profile = Env.profile({ tutorialDone = false }) })
	fly(h)
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.step(1 / 60, 20)
	assert(h.find("Tutorial", "Card").Visible)
	h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet" })
	h.step(1 / 60, 62)
	assert(h.find("Feed", "Banner").Visible and not h.find("Tutorial", "Card").Visible, "your takedown on a phone")
	-- the next one is not kept behind news that is itself waiting for the tutorial line
	h.step(1 / 60, 200)
	h.C("Feed").banner("WAITS FOR THE TUTORIAL", "", 1, 6)
	h.step(1 / 60, 30)
	assert(h.find("Tutorial", "Card").Visible)
	h.receive("Game", "Down", { slot = 4, by = 1, weapon = "pellet" })
	h.step(1 / 60, 75)
	assert(h.find("Feed", "Banner").Visible and not h.find("Tutorial", "Card").Visible, "the second one waited behind news")
end

-- News is up and then a hint comes: the news steps down below it
do
	local h = boot({ size = { 1280, 720 }, profile = Env.profile({ tutorialDone = true, settings = {} }) })
	fly(h)
	h.sit()
	h.step(1 / 60, 120)
	h.C("Feed").banner("THE KEEP!", "", 0, 9)
	h.step(1 / 60, 10)
	local banner = h.find("Feed", "Banner")
	assert(banner.Visible)
	h.C("Tutorial").hint("battery")
	h.step(1 / 60, 5)
	local card = h.find("Tutorial", "Card")
	assert(card.Visible and banner.Visible)
	assert(banner.Position.Y.Offset >= card.Position.Y.Offset + 60, "a hint and a banner on one spot")
end

-- On a phone the General speaks beside the hints: they make room, and still land on no button
for _, size in { { 568, 320 }, { 667, 375 }, { 844, 390 }, { 750, 381, true }, { 932, 430 } } do
	for _, id in { "brake", "roll", "missile" } do
		local h = boot({ touch = true, size = { size[1], size[2] }, notch = size[3] and Env.NOTCH or nil, profile = Env.profile({ tutorialDone = true, settings = {} }) })
		h.state:SetAttribute("Mode", "Op")
		h.state:SetAttribute("Map", h.require("Shared/Config/Ops").Operations.toystorm.map)
		h.state:SetAttribute("Phase", "Playing")
		for k, value in { Id = "toystorm", Level = 1, Step = 1, Steps = 3, State = "fly", Text = "Smash the 3 searchlights", Have = 0, Need = 3, Lives = 3, EndsAt = h.epoch + h.now + 200, ShareKind = "" } do
			h.state.Op:SetAttribute(k, value)
		end
		h.sit()
		h.receive("Game", "Arrived", { mode = "Op" })
		skipFilms(h)
		h.state:SetAttribute("MapReady", true)
		h.step(1 / 60, 400)
		assert(shown(h, "Hud") and shown(h, "Mission"))
		h.C("Tutorial").hint(id)
		h.C("Mission").say("Stop breaking my alphabetical shelf!", "cross")
		h.step(1 / 60, 40)
		h.measure()
		local hint, room = Env.rect(h.find("Tutorial", "Prompt"))
		assert(h.find("Tutorial", "Card").Visible and h.find("Mission", "General").Visible)
		for name, thing in { General = h.find("Mission", "General"), Says = h.find("Mission", "Says"), special = h.find("Touch", "special"), fire = h.find("Touch", "fire"), boost = h.find("Touch", "boost"), lock = h.find("Touch", "lock"), Roll = h.find("Touch", "Roll"), Calls = h.find("Mission", "Calls") } do
			local q, r = Env.rect(thing)
			assert(hint.X >= q.X + r.X or q.X >= hint.X + room.X or hint.Y >= q.Y + r.Y or q.Y >= hint.Y + room.Y, `{size[1]}: the hint {id} is on {name}`)
		end
		local edge, wide = Env.rect(h.gui.Tutorial)
		assert(hint.X + room.X <= edge.X + wide.X, size[1] .. ": the hint leaves the screen")
	end
end

-- Play, fight, results, next match
local function results(h)
	h.state:SetAttribute("Phase", "Results")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 23)
	local rows = {}
	for i = 1, 12 do
		table.insert(rows, { slot = i, name = "P" .. i, bot = i ~= 1, team = i % 2 == 1 and 1 or 2, plane = "dart", kills = 13 - i, deaths = 3, assists = 1, base = 3.4, smashed = 1, toys = 1, jobs = 0, score = 1650 - i * 110 })
	end
	h.receive("Game", "Results", { winner = 1, red = 61, blue = 0, ko = true, rows = rows, mvp = 1, rewards = {
		rows = { { reason = "actions", parts = 58, xp = 120 }, { reason = "level", parts = 25, xp = 0 } },
		parts = 83, xp = 120, levelBefore = 6, levelAfter = 7, before = { into = 400, need = 490 }, after = { into = 165, need = 552 },
	} })
end

do
	local h = boot({ profile = Env.profile({ stats = { match = 5 } }) })
	fly(h)
	assert(sent(h, "Play") == 1 and shown(h, "Hud") and not shown(h, "Home"), "one press and you fly")
	h.sit()
	h.step(1 / 60, 30)
	-- the red edges: thin, only under 30% health, always see-through
	h.C("Pilot").alive = function()
		return true
	end
	for _, step in { { 45, false }, { 31, false }, { 29, true }, { 60, false } } do
		h.slot(1):SetAttribute("Health", step[1])
		h.step(1 / 60, 3)
		local red = h.find("Marks", "Hurt")
		assert(red.Visible == step[2], `red edge at {step[1]}`)
		assert(math.min(red.Size.X.Scale, red.Size.Y.Scale) <= 0.06, "a thin edge")
	end
	h.slot(1):SetAttribute("Health", 100)
	local base
	for match = 1, 3 do
		local function game(kind, data)
			h.receive("Game", kind, data)
			h.step(1 / 60, 3)
		end
		local pos = h.env.Vector3.new(0, 50, 0)
		game("Phase", { phase = "Playing" })
		game("Hit", { slot = 2, by = 1, damage = 7, pos = pos })
		game("Hit", { slot = 1, by = 2, damage = 7, pos = pos })
		game("Shot", { slot = 2, weapon = "rocket", target = 1, id = 5 })
		game("ShotEnd", { id = 5 })
		game("Down", { slot = 4, by = 1, weapon = "pellet", pos = pos })
		game("Down", { slot = 1, by = 1, weapon = "", pos = pos })
		game("Streak", { slot = 1, count = 3 })
		game("Reward", { reason = "down", amount = 4 })
		game("TargetHit", { n = 102, damage = 14, pos = pos, shot = 3 })
		game("TargetDown", { n = 115, by = 1, how = "shot", pos = pos })
		game("TargetDown", { n = 141, by = 0, how = "ram", pos = pos })
		game("Drop", { id = 1, pos = pos, batteries = 3 })
		h.C("Hud").hit(102, 14, 28, 2)
		-- the bases: what is left, a flash, pillows
		h.state:SetAttribute("BlueBase", 0.5)
		h.state:SetAttribute("BaseHitAt2", h.epoch + h.now)
		h.state:SetAttribute("Pillows", 2)
		h.step(1 / 60, 30)
		local blue = h.find("Hud", "BlueBase")
		assert(math.abs(blue:FindFirstChild("Fill", true).Size.X.Scale - 0.5) < 0.01, "half a base")
		assert(blue:FindFirstChild("Pillows", true).Visible and not h.find("Hud", "RedBase"):FindFirstChild("Pillows", true).Visible, "pillows on their side")
		h.state:SetAttribute("Pillows", 0)
		h.state:SetAttribute("BlueBase", 1)
		-- ten batteries, one POWER
		h.slot(1):SetAttribute("Batteries", 13)
		h.slot(1):SetAttribute("Power", 2)
		game("PowerUp", { slot = 1, power = 2 })
		local function lit()
			local n = 0
			for i = 1, 10 do
				n += h.find("Hud", "Battery" .. i).Cap.BackgroundColor3 == h.require("Shared/Config/Ui").Color.brass and 1 or 0
			end
			return n
		end
		assert(lit() == 3, "three batteries lit: " .. lit())
		h.slot(1):SetAttribute("Batteries", 40)
		h.slot(1):SetAttribute("Power", 5)
		h.step(1 / 60, 3)
		assert(lit() == 10, "full at the top")
		h.slot(1):SetAttribute("Batteries", 0)
		h.slot(1):SetAttribute("Power", 1)
		-- no job, no line; then one of each, whatever is missing
		h.step(1 / 60, 260) -- the fight is over
		assert(not h.find("Hud", "JobLine").Visible, "quiet without a job")
		for kind in h.require("Shared/Config/Missions").Jobs do
			local job = h.state.Job
			for key, value in { Kind = kind, State = "coming", Owner = 2, StartsAt = h.epoch + h.now + 2, EndsAt = h.epoch + h.now + 40 } do
				job:SetAttribute(key, value)
			end
			game("Job", { kind = kind, state = "coming", owner = 2 })
			job:SetAttribute("State", "on")
			job:SetAttribute("Carrier1", 1)
			game("Job", { kind = kind, state = "taken", owner = 2, slot = 1 })
			for _ = 1, 12 do -- it waits its turn behind the news
				if h.C("Feed").busy() then
					h.step(1 / 60, 60)
				end
			end
			assert(h.find("Hud", "JobLine").Visible, "the job line: " .. kind)
			job:SetAttribute("Carrier1", 0)
			game("Job", { kind = kind, state = "end", owner = 2, winner = 1 })
			job:SetAttribute("Kind", "")
			h.step(1 / 60, 3)
			assert(not h.find("Hud", "JobLine").Visible, "and quiet again")
		end
		for _, special in { "rocket", "band", "marble", "firework", "" } do
			h.slot(1):SetAttribute("Special", special)
			h.slot(1):SetAttribute("SpecialAmmo", 2)
			h.step(1 / 60, 3)
		end
		h.slot(1):SetAttribute("Alive", false)
		h.slot(1):SetAttribute("RespawnAt", h.epoch + h.now + 2)
		h.step(1 / 60, 60)
		assert(h.find("Hud", "Down").Visible, "respawn countdown")
		h.slot(1):SetAttribute("Alive", true)
		h.state:SetAttribute("Phase", "Finale")
		game("Phase", { phase = "Finale" })
		h.C("Settings").set("HighContrast", match % 2 == 1)
		-- the menu in flight: same key opens and shuts it
		key(h, "M")
		h.step(1 / 60, 5)
		assert(h.C("Settings").isOpen(), "M opens the menu")
		key(h, "M")
		h.step(1 / 60, 5)
		assert(not h.C("Settings").isOpen(), "M shuts it")
		game("BaseDown", { team = 2, by = 1, how = "shot" })
		results(h)
		h.step(1 / 60, 400)
		assert(h.C("Results").isOpen() and not shown(h, "Hud"), "results")
		h.step(1 / 60, 1200)
		assert(h.C("Results").isOpen() and sent(h, "Again") == match - 1, "nothing starts by itself")
		h.click(h.find("Results", "Next"))
		h.click(h.find("Results", "Next"))
		assert(sent(h, "Again") == match, "FLY AGAIN once")
		h.state:SetAttribute("MatchId", match + 1)
		h.state:SetAttribute("Phase", "Playing")
		h.state:SetAttribute("EndsAt", h.epoch + h.now + 300)
		h.step(1 / 60, 420)
		assert(not h.C("Results").isOpen() and shown(h, "Hud"), "and off into the next")
		clean(h, "match " .. match)
		local n = screens(h)
		if match == 1 then
			base = n
		else
			assert(n <= base + 40, `screens grew from {base} to {n} in match {match}`)
		end
	end
	-- leaving
	h.C("Settings").open()
	h.C("Settings").close()
	h.C("Home").leave()
	h.step(1 / 60, 10)
	assert(sent(h, "Leave") == 1 and shown(h, "Home") and not shown(h, "Hud"), "leave")
	-- a lost seat brings you home
	fly(h)
	h.step(1 / 60, 20)
	h.slot(1):SetAttribute("UserId", 0)
	h.step(1 / 60, 120)
	assert(shown(h, "Home"), "no seat, no empty sky")
	clean(h, "leaving")
end
print("ui: three matches in a row, nothing left behind")

-- Polish pass: moments, marks, the finish, building on the card, the kept seat, choices
do
	local h = boot({ profile = Env.profile({ stats = { match = 5 }, tutorialDone = false }) })
	fly(h)
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.step(1 / 60, 20)
	local card, call, plate = h.find("Tutorial", "Card"), h.find("Feed", "Callout"), h.find("Feed", "Banner")
	assert(card.Visible, "the tutorial line is on")
	local function game(kind, data, frames)
		h.receive("Game", kind, data)
		h.step(1 / 60, frames or 2)
	end
	game("Down", { slot = 2, by = 1, weapon = "pellet" }, 60)
	assert(plate.Visible and not card.Visible, "your own kill takes the line's place")
	game("Moment", { kind = "payback", slot = 1, parts = 2 })
	game("Moment", { kind = "double", slot = 1, parts = 2 })
	local function says(root, words)
		for _, d in root:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Visible and string.find(d.Text, words, 1, true) then
				return true
			end
		end
		return false
	end
	assert(call.Visible and not plate.Visible, "one place, one thing")
	assert(says(call, "PAYBACK") and says(call, "Double down") and says(call, "+4"), "merged, best one first, parts added up")
	h.step(1 / 60, 240)
	assert(not call.Visible and card.Visible, "and the line comes back")
	h.C("Tutorial").cover(false)
	game("Down", { slot = 4, by = 1, weapon = "pellet", late = true })
	game("Moment", { kind = "storm", slot = 1, parts = 8, late = true })
	assert(not call.Visible and not plate.Visible, "old news is no news")
	game("Moment", { kind = "storm", slot = 3, parts = 8 })
	assert(not call.Visible, "other people's moments stay in the feed")
	game("Moment", { kind = "firstDown", slot = 1 })
	game("Moment", { kind = "nonsense", slot = 1 })
	game("Secret", { slot = 1, id = "sofa", count = 2, total = 6 })
	assert(says(call, "SECRET FOUND 2/6"))
	h.step(1 / 60, 240)

	h.C("RemotePlanes").pose = function(n)
		return h.env.CFrame.new(n * 3, 50, -40), 60
	end
	for i = 1, 9 do
		h.C("Hud").hit(2, 7, i * 7, i)
		h.step(1 / 60, 3)
	end
	local shownTotals = 0
	for _, d in h.gui.Marks:GetDescendants() do
		if d.Name == "Damage" and d.Text ~= "" then
			shownTotals += 1
			assert(d.Text == "63")
		end
	end
	assert(shownTotals == 1, "one running total for one plane")

	-- said once: a base in its last quarter, and pillows
	local state = h.state
	h.step(1 / 60, 240)
	h.C("Tutorial").cover(false)
	h.step(1 / 60, 1400)
	assert(not h.C("Tutorial").running())
	state:SetAttribute("BlueBase", 0.24)
	h.step(1 / 60, 4)
	assert(plate.Visible and says(plate, "THEIR BASE IS BREAKING!"), "their last quarter")
	h.step(1 / 60, 240)
	state:SetAttribute("BlueBase", 0.2)
	h.step(1 / 60, 4)
	assert(not plate.Visible, "once")
	state:SetAttribute("RedBase", 0.25)
	state:SetAttribute("Pillows", 1)
	h.step(1 / 60, 4)
	assert(says(plate, "OUR BASE IS BREAKING!"), "the more urgent one first")
	h.step(1 / 60, 110)
	assert(says(plate, "PILLOWS UP!"), "then the other")
	h.step(1 / 60, 120)
	game("BaseDown", { team = 2, by = 1, how = "shot" })
	assert(call.Visible and says(call, "BASE SMASHED!") and says(call, "SkyBiscuit"), "who did it")
	clean(h, "moments")

	h = boot({ profile = Env.profile({ stats = { match = 5 }, parts = 900 }) })
	fly(h)
	h.sit()
	h.step(1 / 60, 20)
	h.state:SetAttribute("Phase", "Finale")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 6)
	h.step(1 / 60, 5)
	assert(h.find("Hud", "Count").Visible and h.find("Hud", "Double").Visible, "the last ten seconds, hits x2")

	local played = {}
	local Audio = h.C("Audio")
	local realPlay = Audio.play
	Audio.play = function(name, ...)
		played[name] = (played[name] or 0) + 1
		return realPlay(name, ...)
	end
	local function finish(record)
		h.state:SetAttribute("Phase", "Results")
		h.state:SetAttribute("EndsAt", h.epoch + h.now + 21)
		h.state:SetAttribute("AgainNeed", 3)
		if record then
			h.receive("Game", "Record", { list = record })
		end
		local rows = {}
		for i = 1, 12 do
			table.insert(rows, { slot = i, name = "P" .. i, bot = i ~= 1, team = i % 2 == 1 and 1 or 2, plane = "dart", kills = 5, deaths = 3, assists = 1, base = 3.4, smashed = 1, toys = 1, jobs = 0, score = 800, damage = 300, parts = 20 })
		end
		h.receive("Game", "Results", { winner = 2, red = 40, blue = 45, ko = false, rows = rows, mvp = 2, titles = { "Ace" }, moment = { slot = 2, kind = "storm" } })
	end
	finish()
	h.step(1 / 60, 60)
	assert(shown(h, "Results") and not h.find("Results", "Next").Visible, "how it ended comes first, without buttons")
	assert(says(h.gui.Results, "SO CLOSE!"))
	h.click(h.find("Results", "Skip"))
	h.step(1 / 60, 90)
	assert(says(h.gui.Results, "40%") and says(h.gui.Results, "45%"), "both forts")
	h.click(h.find("Results", "Skip"))
	h.step(1 / 60, 60)
	assert(says(h.gui.Results, "YOUR BEST MOMENT") and h.find("Results", "Next").Visible)
	h.C("Home").leave()
	h.step(1 / 60, 5)
	assert(sent(h, "Leave") == 1 and not shown(h, "Results") and shown(h, "Home") and h.Kit.top() == "Home")
	clean(h, "finish")

	-- inviting: only when Roblox allows it, with the squad's code along
	h.answer = function(name)
		return name == "InviteData" and { ok = true, data = "squad:KRBTM", code = "KRBTM" } or nil
	end
	h.Kit.invite()
	assert(#h.invites == 1 and h.invites[1] == "squad:KRBTM", "launch data")
	h.mayInvite = false
	h.Kit.invite()
	assert(#h.invites == 1, "not allowed: no window")

	-- a choice of looks
	h.answer = nil
	h.push({ picks = 2, pickOffer = { "p_sky", "t_sunset" } })
	h.C("Hangar").open("looks")
	h.step(1 / 60, 30)
	assert(shown(h, "Pick"))
	h.answer = function(name)
		if name == "PickLook" then
			h.push({ picks = 1, pickOffer = { "b_confetti" } })
			return { ok = true, picks = 1 }
		end
		return nil
	end
	h.click(h.find("Pick", "Pick2"))
	h.click(h.find("Pick", "Pick1"))
	h.step(1 / 60, 30)
	local picks, which = asked(h, "PickLook")
	assert(picks == 1 and which.id == "t_sunset" and played.LevelPick == 1, "one choice, one look")
	h.click(h.find("Pick", "Later"))
	h.step(1 / 60, 10)
	assert(h.find("Pick", "Pick1") and not h.find("Pick", "Pick2"), "a single look left to offer")
	key(h, "Backspace")
	h.step(1 / 60, 5)
	assert(not shown(h, "Pick") and h.C("Hangar").isOpen())
	h.C("Hangar").close()
	h.step(1 / 60, 5)
	assert(shown(h, "Home"))
	h.C("Goals").open("secrets")
	h.step(1 / 60, 5)
	assert(says(h.gui.Goals, "FOUND") and says(h.gui.Goals, "Cupboard Run") and not says(h.gui.Goals, "Duct Dash"), "names only once found")
	h.C("Goals").close()
	clean(h, "choices")
end
print("ui: moments, surprises, finish, kept seat, choices")

-- Flight school
do
	local h = boot({ touch = true, size = { 844, 390 }, profile = Env.profile({ tutorialDone = false, status = "loading" }) })
	fly(h)
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	local T = h.C("Tutorial")
	h.step(1 / 60, 60)
	assert(not T.running(), "never before the save is in")
	h.push({ status = "ready" })
	h.step(1 / 60, 10)
	assert(T.running(), "starts in the first match")
	local words = h.find("Tutorial", "Card")
	local function line(text)
		for _, d in words:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text == text then
				return true
			end
		end
		return false
	end
	assert(line("Drag to steer"))
	local read = h.C("Input").read
	h.C("RemotePlanes").pose = function()
		return h.env.CFrame.new(-200, 50, 0), 60
	end
	h.C("Input").read = function()
		return { steer = h.env.Vector2.new(1, 0), fire = false, boost = false, roll = 0 }
	end
	h.step(1 / 60, 65)
	h.C("Input").read = read
	assert(line("Hold FIRE!") and type(h.C("Hud").guide) == "number", "a second of steering is enough; the marker is on something that breaks")
	h.receive("Game", "TargetDown", { n = h.C("Hud").guide, by = 2, how = "shot", pos = h.env.Vector3.zero })
	h.step(1 / 60, 3)
	assert(line("Hold FIRE!"), "somebody else's cereal")
	h.receive("Game", "TargetDown", { n = h.C("Hud").guide, by = 1, how = "shot", pos = h.env.Vector3.zero })
	h.step(1 / 60, 3)
	h.step(1 / 60, 10)
	assert(not T.running() and asked(h, "TutorialDone") == 1, "two prompts, then it is over")
	h.push({ tutorialDone = true })
	h.step(1 / 60, 200)
	assert(not T.running() and not h.find("Tutorial", "Card").Visible, "never twice")
	-- then a hint the first time something is of use, once
	h.push({ settings = {}, level = 1 })
	h.C("Lock").ready = function()
		return 2
	end
	T.hint("lock")
	assert(line("Tap LOCK!"))
	h.step(1 / 60, 300)
	T.hint("lock")
	assert(not h.find("Tutorial", "Card").Visible or not line("Tap LOCK!"), "once")
	clean(h, "tutorial")

	-- nobody touches anything: under twenty seconds, then it is over
	h = boot({ touch = true, size = { 844, 390 }, profile = Env.profile({ tutorialDone = false }) })
	fly(h)
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.step(0.1, 260)
	assert(not h.C("Tutorial").running() and asked(h, "TutorialDone") == 1, "ends by itself")
	clean(h, "tutorial alone")

end
print("ui: flight school")

-- A whole mission: the poster, the card, the sentence, the boss, his lines, a call, both endings
for _, size in { { 1280, 720, false }, { 667, 375, true } } do
	local h = boot({ size = { size[1], size[2] }, touch = size[3], profile = Env.profile({ parts = 700 }) })
	local Ops, Ui = h.require("Shared/Config/Ops"), h.require("Shared/Config/Ui")
	local state, f = h.state, h.state.Op
	local function says(root, words)
		for _, d in root:GetDescendants() do
			if d:IsA("TextLabel") and string.find(d.Text, words, 1, true) then
				return true
			end
		end
		return false
	end
	local function brief(id, match)
		state:SetAttribute("Mode", "Op")
		state:SetAttribute("Map", Ops.Operations[id].map)
		state:SetAttribute("MapReady", false)
		state:SetAttribute("Phase", "Briefing")
		state:SetAttribute("MatchId", match)
		for key, value in { Id = id, Level = 1, Step = 1, Steps = 3, State = "brief", Text = Ops.Operations[id].steps[1].text, Have = 0, Need = 3, EndsAt = h.epoch + h.now + 200, ShareKind = "" } do
			f:SetAttribute(key, value)
		end
		h.receive("Game", "Op", { state = "brief", id = id, level = 1 })
	end
	-- a refusal keeps you home
	h.C("Home").choose("toystorm", true)
	h.answer = function(name)
		return name == "StartOp" and { ok = false, error = "Busy" } or nil
	end
	h.click(h.find("Home", "Play"))
	h.step(1 / 60, 5)
	assert(not h.C("Home").flying() and shown(h, "Home"), "refused: still home")
	h.answer = function(name)
		if name == "StartOp" then
			h.sit()
			brief("toystorm", state:GetAttribute("MatchId") + 1)
		end
		return nil
	end
	h.click(h.find("Home", "Play"))
	local _, what = asked(h, "StartOp")
	assert(what.id == "toystorm" and what.level == 2, "the first level not won yet")
	h.step(1 / 60, 3)
	assert(not h.C("Briefing").isOpen(), "the story first")
	skipFilms(h)
	h.step(1 / 60, 30)
	assert(h.C("Briefing").isOpen() and says(h.gui.Briefing, "MIDNIGHT") and not shown(h, "Hud") and not shown(h, "Mission"), "the card, and no gauges under it")
	for _, step in Ops.Operations.toystorm.steps do
		assert(says(h.gui.Briefing, step.text), "three steps")
	end
	h.step(1 / 60, 400)
	assert(h.C("Briefing").isOpen(), "as long as the map is coming")
	local Stage = h.require("Client/Stage")
	local function heard() -- what the server knows: "film" = the plane waits
		local said = nil
		for _, m in h.sent do
			said = if m.name == "Here" then m.args[1] else said
		end
		return said
	end
	assert(heard() == "film", "the plane would take off under the card: " .. tostring(heard()))
	local held = 0
	local card = Stage.card
	Stage.card = function(on)
		assert(on or not h.C("Briefing").isOpen(), "let go while the card stands")
		held += if on then 0 else 1
		card(on)
	end
	state:SetAttribute("MapReady", true)
	h.step(1 / 60, 60)
	assert(not h.C("Briefing").isOpen() and not shown(h, "Briefing"), "and not a moment longer")
	Stage.card = card
	assert(held == 1, "the server never hears that the card has closed")
	state:SetAttribute("Phase", "Playing")
	f:SetAttribute("State", "fly")
	h.step(1 / 60, 30)
	assert(shown(h, "Mission") and says(h.gui.Mission, Ops.Operations.toystorm.steps[1].text) and says(h.gui.Mission, "0/3"))
	assert(not h.find("Hud", "RedBase").Visible or not h.find("Hud", "RedBase").Parent.Visible, "no forts in a mission")
	assert(not h.find("Mission", "Spare").Visible, "endless planes are not counted")
	f:SetAttribute("Lives", 4)
	f:SetAttribute("ShareKind", "boss")
	f:SetAttribute("Boss", "The Black Tide")
	f:SetAttribute("Share", 0.4)
	h.step(1 / 60, 40)
	assert(h.find("Mission", "Spare").Visible and h.find("Mission", "Boss").Visible and says(h.gui.Mission, "THE BLACK TIDE"))
	-- it opens and shuts: the bar says it. What you guard is green and fills
	local bar, Mine = h.find("Mission", "Boss"), h.require("Shared/Config/Ui").Mission
	f:SetAttribute("Open", false)
	h.step(1 / 60, 2)
	assert(says(bar, Mine.shut) and h.find("Mission", "Fill").BackgroundColor3 == Mine.shutColor)
	f:SetAttribute("Open", true)
	h.step(1 / 60, 2)
	assert(says(bar, Mine.open) and h.find("Mission", "Fill").BackgroundColor3 ~= Mine.shutColor)
	f:SetAttribute("Open", nil)
	f:SetAttribute("ShareKind", "hold")
	h.step(1 / 60, 2)
	assert(not says(bar, Mine.open) and h.find("Mission", "Fill").BackgroundColor3 == h.require("Shared/Config/Theme").Menu.good, "guarding")
	f:SetAttribute("ShareKind", "boss")
	h.receive("Game", "Op", { state = "line", text = "You sank my ship. Now it's personal.", mood = "cross" })
	h.step(1 / 60, 160)
	assert(h.find("Mission", "General").Visible and says(h.gui.Mission, "You sank my ship. Now it's personal."), "his line")
	h.step(1 / 60, 240)
	assert(not h.find("Mission", "General").Visible)
	h.click(h.find("Mission", "Calls"))
	h.click(h.find("Mission", "help"))
	h.click(h.find("Mission", "Calls"))
	h.click(h.find("Mission", "nice"))
	h.step(1 / 60, 3)
	local n, call = asked(h, "Call")
	assert(n == 1 and call.id == "help", "one call at a time")
	h.receive("Game", "Call", { slot = 7, id = "follow" })
	assert(h.C("Mission").call(7) == "FOLLOW ME!")
	if size[3] then -- nothing of it under a thumb
		h.measure()
		for _, name in { "Top", "Calls", "Wheel", "General" } do
			local p, s = Env.rect(h.find("Mission", name))
			for _, thumb in { "Stick", "fire", "boost", "special", "lock", "Roll" } do
				local q, r = Env.rect(h.find("Touch", thumb))
				assert(p.X >= q.X + r.X or q.X >= p.X + s.X or p.Y >= q.Y + r.Y or q.Y >= p.Y + s.Y, `{name} is on {thumb}`)
			end
		end
	end
	-- lost by a little, again, won
	local function over(win, extra)
		state:SetAttribute("Phase", "Results")
		local rows = {}
		for i, slot in { 1, 7 } do
			table.insert(rows, { slot = slot, userId = 100 + i, name = slot == 1 and "SkyBiscuit" or "Mia_Flies", bot = false, team = 1, plane = "dart", kills = 2, score = 100 })
		end
		local data = { id = "toystorm", level = 1, success = win, reason = win and "win" or "planes", seconds = 150, stars = win and 2 or 0, got = { done = win, quick = win, third = false }, wasStars = 0, best = 150, rows = rows, mvp = 7,
			titles = { ["1"] = "Rocket dodger", ["7"] = "Great helper" }, closeness = 0.9, bossLeft = not win and 0.12 or nil, rewards = { parts = 90, rows = {} }, unlocks = {}, nextId = win and "toystorm" or "toystorm", nextLevel = 1 }
		for key, value in extra or {} do
			data[key] = value
		end
		h.receive("Game", "OpResults", data)
	end
	h.push({ stats = { op = 6 } })
	over(false, { unlocks = { { kind = "afford", id = "loop", price = 1100, what = "plane" } } })
	h.step(1 / 60, 60)
	assert(says(h.gui.Results, "MISSION FAILED") and says(h.gui.Results, "had 12% left!"))
	h.step(1 / 60, 1500)
	assert(h.C("Results").isOpen() and asked(h, "StartOp") == 2, "nothing starts by itself")
	assert(not says(h.gui.Results, "YOU CAN BUY"), "nothing is sold after a defeat")
	h.click(h.find("Results", "Next"))
	h.click(h.find("Results", "Next"))
	skipFilms(h)
	assert(asked(h, "StartOp") == 3 and not h.C("Results").isOpen() and h.C("Briefing").isOpen(), "again in one press")
	state:SetAttribute("MapReady", true)
	h.step(1 / 60, 400)
	assert(shown(h, "Mission") and not h.C("Results").isOpen())
	for n = 301, 302 do -- the MVP's reason counts what they broke
		h.receive("Game", "TargetDown", { n = n, by = 7, how = "shot", pos = h.env.Vector3.zero })
	end
	over(true, { unlocks = { { kind = "op", id = "toystorm" } } })
	h.step(1 / 60, 30)
	assert(says(h.gui.Results, "MISSION COMPLETE!"))
	local most = 0
	local seen = {}
	local calm, flashed = size[3], false -- the phone asked for less shaking and flashing
	h.C("Settings").set("ReduceShake", calm)
	h.step(1 / 60, 40)
	for _ = 1, 60 do
		h.step(1 / 60, 15)
		flashed = flashed or h.gui.Results:FindFirstChild("Flash", true) ~= nil
		local count = 0
		for _, d in h.gui.Results:GetDescendants() do
			if d:IsA("TextLabel") and d.Text ~= "" then
				local up, on = d, true
				while up and up ~= h.gui.Results do
					on = on and (not up:IsA("GuiObject") or up.Visible)
					up = up.Parent
				end
				if on then
					seen[d.Text] = true
					for _ in string.gmatch(d.Text, "%S+") do
						count += 1
					end
				end
			end
		end
		most = math.max(most, count)
	end
	assert(most <= 25, `{most} words at once`)
	assert(flashed ~= calm, "a white flash only for those who can take it")
	assert(seen["MVP"] and seen["MIA_FLIES"] and seen["Broke 2 searchlights"] and seen["SKYBISCUIT"] and seen["Rocket dodger"] and seen["NEW MISSION!"] and seen["NEXT MISSION"], "every beat came")
	h.C("Home").leave()
	h.step(1 / 60, 10)
	assert(shown(h, "Home") and not shown(h, "Mission") and not shown(h, "Results"))
	clean(h, "mission")
end
print("ui: a mission from poster to end")

-- Between our servers, and coming in late
do
	local h = boot({ profile = Env.profile({ parts = 700 }) })
	local Ui = h.require("Shared/Config/Ui")
	local function says(gui, words)
		for _, d in (h.gui:FindFirstChild(gui) or h.gui):GetDescendants() do
			if d:IsA("TextLabel") and d.Text == words then
				return true
			end
		end
		return false
	end
	h.answer = function(name)
		return name == "StartOp" and { ok = true, mode = "Op", away = true } or nil
	end
	h.C("Home").choose("toystorm", true)
	h.click(h.find("Home", "Play"))
	h.step(1 / 60, 60 * 20)
	assert(h.C("Home").flying(), "a journey takes longer than a seat")
	h.receive("Game", "Travel", { away = true, text = "Trying again!" })
	h.step(1 / 60, 60 * 30)
	assert(h.C("Home").flying())
	h.receive("Game", "Travel", { away = false, text = "Not right now." })
	h.step(1 / 60, 3)
	assert(not h.C("Home").flying() and shown(h, "Home") and says("Toast", "Not right now."), "back to the menu, and why")
	-- came from another server: seated already, no menu
	h.state:SetAttribute("Mode", "Op")
	h.state.Op:SetAttribute("Id", "toystorm")
	h.state.Op:SetAttribute("Level", 1)
	h.sit()
	h.receive("Game", "Arrived", { mode = "Op" })
	h.step(1 / 60, 3)
	assert(h.C("Home").flying() and not shown(h, "Home"), "straight to the mission")
	skipFilms(h)
	h.state:SetAttribute("Map", h.require("Shared/Config/Ops").Operations.toystorm.map)
	h.state:SetAttribute("MapReady", true)
	h.state:SetAttribute("Phase", "Playing")
	h.state.Op:SetAttribute("State", "fly")
	h.step(1 / 60, 400)
	assert(shown(h, "Mission"))
	h.receive("Game", "OpResults", {
		id = "toystorm", level = 1, success = true, reason = "win", seconds = 150, stars = 1, got = { done = true, quick = false, third = false }, wasStars = 0, newStars = 1, best = 150, mvp = 1,
		rows = { { slot = 1, userId = 101, name = "SkyBiscuit", bot = false, team = 1, plane = "dart", kills = 0, score = 1 } }, titles = {}, closeness = 1, rewards = { parts = 0, rows = {} }, unlocks = {}, nextId = "toystorm", nextLevel = 1,
	})
	local line, coins = false, false
	for _ = 1, 60 do
		h.step(1 / 60, 15)
		line, coins = line or says("Results", Ui.Mission.late), coins or says("Results", Ui.Mission.noCoins)
	end
	assert(line and coins, "kind words for somebody who came late")
	-- away for too long: the server's own words can still be read on the menu
	h.receive("Game", "Notice", { text = "Your seat was kept free." })
	h.slot(1):SetAttribute("UserId", 0)
	h.step(1 / 60, 60 * 5)
	assert(shown(h, "Home") and says("Toast", "Your seat was kept free."), "why you are back here")
	h.step(1 / 60, 60 * 5)
	assert(not says("Toast", "Your seat was kept free."))
	clean(h, "travel")
end
print("ui: between servers")

-- The workshop's light is the menu's; what it leaves behind is the light of the map we are in
do
	local h = boot({ profile = Env.profile({ parts = 700 }) })
	local Layout, Set = h.require("Shared/Layout"), h.require("Client/HangarSet")
	local L = h.game:GetService("Lighting")
	h.step(1 / 60, 3)
	local menu = { L.Brightness, L.ClockTime, L.Ambient }
	assert(Set.shown() and L.Brightness == 0 and L.ClockTime == 0)
	Layout.use("Museum")
	L.Brightness, L.ClockTime, L.Ambient = 3, 5, h.env.Color3.new(1, 1, 1) -- the server's new map
	h.step(1 / 60, 2)
	assert(L.Brightness == menu[1] and L.ClockTime == menu[2] and L.Ambient == menu[3], "no museum light on the bench")
	Set.show(false)
	local mood = Layout.Mood
	assert(math.abs(L.ClockTime - mood.clock) < 0.01 and L.Brightness > 0 and L.Ambient ~= menu[3], "not the light of the map we left")
	assert(math.abs(L.ExposureCompensation - mood.exposure) < 0.3)
	Layout.use("House")
	clean(h, "light")
end
print("ui: the workshop gives the map its light back")

-- Another mission meanwhile: its card, not the old one; and what PLAY asked for is what is shown
do
	local h = boot({ profile = Env.profile({ parts = 700, nextOp = "toystorm" }) })
	local function says(gui, words)
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") and string.find(d.Text, words, 1, true) then
				return true
			end
		end
		return false
	end
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("MapReady", false)
	h.C("Home").choose("toystorm", true)
	h.answer = function(name)
		if name == "StartOp" then
			h.sit()
			h.C("Home").choose("rubberduck", true) -- turned the page while the server was thinking
		end
		return nil
	end
	h.click(h.find("Home", "Play"))
	h.step(1 / 60, 3)
	skipFilms(h)
	h.step(1 / 60, 10)
	assert(h.C("Briefing").isOpen() and says(h.gui.Briefing, "MIDNIGHT"), "the mission that was asked for")
	h.receive("Game", "Op", { state = "brief", id = "bigbones", level = 1 })
	h.step(1 / 60, 3)
	assert(not says(h.gui.Briefing, "MIDNIGHT"), "the old card is gone")
	skipFilms(h)
	h.step(1 / 60, 10)
	assert(h.C("Briefing").isOpen() and says(h.gui.Briefing, "BONEYARD"), "the card of the new one")
	clean(h, "another card")
end
print("ui: the right briefing card")

-- Calls with a gamepad; the calls button is clear of the top row on every size
for _, size in { { 1024, 768, true }, { 1180, 820, true }, { 1280, 720, false }, { 568, 320, true } } do
	local h = boot({ size = { size[1], size[2] }, touch = size[3], profile = Env.profile({ parts = 700, tutorialDone = true }) })
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("Map", h.require("Shared/Config/Ops").Operations.toystorm.map)
	h.state:SetAttribute("Phase", "Playing")
	for k, value in { Id = "toystorm", Level = 1, Step = 1, Steps = 3, State = "fly", Text = "Smash the 3 searchlights", Have = 0, Need = 3, Lives = 3, EndsAt = h.epoch + h.now + 200, ShareKind = "" } do
		h.state.Op:SetAttribute(k, value)
	end
	h.sit()
	h.receive("Game", "Arrived", { mode = "Op" })
	skipFilms(h)
	h.state:SetAttribute("MapReady", true)
	h.step(1 / 60, 400)
	assert(shown(h, "Mission"))
	h.measure()
	local p, s = Env.rect(h.find("Mission", "Spare"))
	local q = Env.rect(h.find("Mission", "Calls"))
	assert(p.X + s.X <= q.X, `spare planes under the calls button at {size[1]}`)
	key(h, "DPadLeft")
	assert(h.find("Mission", "Wheel").Visible and asked(h, "Call") == 0)
	key(h, "DPadLeft")
	key(h, "DPadLeft")
	key(h, "DPadRight")
	h.step(1 / 60, 2)
	local n, call = asked(h, "Call")
	assert(n == 1 and call.id == "nice" and not h.find("Mission", "Wheel").Visible, "the third call")
	key(h, "DPadLeft")
	h.step(1 / 60, 60 * 4)
	assert(not h.find("Mission", "Wheel").Visible and asked(h, "Call") == 1, "nothing said")
	clean(h, "calls")
end
print("ui: calls on a gamepad")

-- What to save for: the jets first; what there are coins for already stands small beside the doors. Battle is a poster
do
	local own = { sprout = true, dart = true, rocket = true, p_classic = true }
	local h = boot({ profile = Env.profile({ parts = 740, owned = own }) })
	local Progress = h.require("Client/Progress")
	local id, price = Progress.nextPlane()
	assert(id == "talon" and price == 1000 and Progress.canGet() == "bumble")
	assert(h.find("Home", "Ready").Visible and h.find("Home", "Ready").Label.Text == "BUMBLE")
	h.click(h.find("Home", "Ready"))
	h.step(1 / 60, 20)
	assert(h.C("Hangar").isOpen())
	h.C("Hangar").close()
	for _, step in { { "talon", "manta" }, { "manta", "arrow" }, { "arrow", "bumble" } } do
		own[step[1]] = true
		h.push({ owned = own })
		h.step(1 / 60, 2)
		assert(Progress.nextPlane() == step[2], "after " .. step[1])
	end
	assert(Progress.canGet() == nil and not h.find("Home", "Ready").Visible, "it is the big one now")
	h.push({ parts = 100 })
	assert(Progress.canGet() == nil)
	-- four posters on every screen, none on another
	for _, size in { { 1280, 720 }, { 1180, 820 }, { 844, 390 }, { 667, 375 }, { 568, 320 } } do
		h = boot({ size = size, touch = size[1] < 1200, profile = Env.profile({ parts = 740, owned = { sprout = true, dart = true } }) })
		for _, name in { "toystorm", "battle" } do
			h.C("Home").choose(name, true)
			h.step(1 / 60, 40)
			h.measure()
			local boxes = {}
			for _, poster in { "toystorm", "rubberduck", "bigbones", "battle" } do
				local gui = h.find("Home", "Poster_" .. poster)
				local p, s = Env.rect(gui)
				assert(gui.Visible and s.X >= 44 and s.Y >= 40 and p.X >= 0 and p.X + s.X <= size[1], `{poster} at {size[1]}`)
				for other, b in boxes do
					assert(p.X >= b[1] + b[3] or b[1] >= p.X + s.X or p.Y >= b[2] + b[4] or b[2] >= p.Y + s.Y, `{poster} on {other} at {size[1]}`)
				end
				boxes[poster] = { p.X, p.Y, s.X, s.Y }
			end
		end
		assert(not h.find("Home", "BATTLE"), "no small icon any more")
		clean(h, "four posters")
	end
end
-- words inside their plates, with the slanted corners to spare
for _, size in { { 1280, 720 }, { 1180, 820 }, { 844, 390 }, { 568, 320 } } do
	local h = boot({ size = size, touch = size[1] < 1200, profile = Env.profile({ parts = 9000 }) })
	h.C("Hangar").open("planes", "loop")
	h.step(1 / 60, 20)
	local gui = h.find("Hangar", "Try")
	local label = gui.Top.Face.Label
	local need = h.require("Client/Bold").width(label.Text, label.TextSize / 1.12, "button")
	assert(gui.Visible and need <= gui.Size.X.Offset - 24, `{label.Text} needs {need} of {gui.Size.X.Offset} at {size[1]}`)
	print(string.format("  %s at %d: %.0f of %d units", label.Text, size[1], need, gui.Size.X.Offset))
end
print("ui: what to save for, four posters")

-- After Deep Water the free try of the jet; after all three the battle, once
do
	local view = { parts = 500, tried = {}, stats = { op = 3 }, ops = { toystorm = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 }, rubberduck = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 } } }
	local function ending(change, id, win, refuse)
		local all = table.clone(view)
		all.settings = {}
		for key, value in change do
			all[key] = value
		end
		local h = boot({ profile = Env.profile(all) })
		h.sit()
		h.state:SetAttribute("Mode", "Op")
		h.receive("Game", "Arrived", { mode = "Battle" })
		h.answer = function(name)
			return refuse and name == "TryPlane" and { ok = false, error = "Not now" } or nil
		end
		h.step(1 / 60, 10)
		h.receive("Game", "OpResults", { id = id, level = 1, success = win ~= false, reason = "done", seconds = 100, stars = 2, got = { done = true }, wasStars = 0, best = 100, closeness = 0.5, mvp = 1, titles = {}, unlocks = {}, nextId = "bigbones", nextLevel = 1,
			rows = { { slot = 1, userId = 101, name = "SkyBiscuit", bot = false, team = 1, plane = "dart", kills = 2, score = 100 } }, rewards = { parts = 90, rows = {} } })
		return h
	end
	local function offer(h)
		return h.find("Results", "Offer").Visible
	end
	local h = ending({}, "rubberduck")
	h.step(1 / 60, 240)
	assert(not offer(h), "after the people")
	h.step(1 / 60, 360)
	assert(offer(h) and h.find("Results", "Next").Visible)
	assert(string.find(h.find("Results", "Offer").Top.Face.Label.Text, "TALON%-7 NEXT, FREE"))
	h.measure()
	local p, s = Env.rect(h.find("Results", "Offer"))
	local q = Env.rect(h.find("Results", "Next"))
	assert(p.Y + s.Y <= q.Y, "clear of the big button")
	h.click(h.find("Results", "Offer"))
	h.click(h.find("Results", "Offer"))
	h.step(1 / 60, 5)
	local n, what = asked(h, "TryPlane")
	assert(n == 1 and what.planeId == "talon" and asked(h, "StartOp") == 1 and not offer(h), "one tap: the jet and the next mission")
	clean(h, "offer")
	-- refused: still on the page, the big button works
	h = ending({}, "rubberduck", true, true)
	h.step(1 / 60, 600)
	h.click(h.find("Results", "Offer"))
	h.step(1 / 60, 5)
	assert(not offer(h) and asked(h, "StartOp") == 0)
	h.click(h.find("Results", "Next"))
	assert(asked(h, "StartOp") == 1)
	-- not theirs to try
	for name, case in {
		owned = { { owned = { talon = true, sprout = true, dart = true } }, "rubberduck" },
		tried = { { tried = { talon = true } }, "rubberduck" },
		other = { {}, "toystorm" },
		lost = { {}, "rubberduck", false },
	} do
		h = ending(case[1], case[2], case[3])
		for _ = 1, 28 do
			h.step(1 / 60, 30)
			assert(not offer(h), name)
		end
		assert(not h.find("Results", "Battle"), "two of three")
	end
	local all = table.clone(view.ops)
	all.bigbones = all.toystorm
	h = ending({ ops = all }, "bigbones")
	h.step(1 / 60, 800)
	assert(h.find("Results", "Battle"), "a battle, now that the missions are won")
	local _, saved = asked(h, "SetSetting")
	assert(saved.key == "SawBattle" and saved.value == true)
	h.click(h.find("Results", "ShowBattle"))
	h.step(1 / 60, 30)
	assert(shown(h, "Home") or h.C("Cutscene").playing())
	clean(h, "battle poster")
	h = ending({ ops = all, settings = { SawBattle = true } }, "bigbones")
	h.step(1 / 60, 800)
	assert(not h.find("Results", "Battle"), "once")
end
print("ui: the jet to try, the battle once")

-- The twist of a mission on its card, whatever the server knows of it
do
	local h = boot({ profile = Env.profile({ parts = 700, seen = { rubberduck = true } }) })
	local Ops, Ui = h.require("Shared/Config/Ops"), h.require("Shared/Config/Ui")
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("MapReady", false)
	h.sit()
	h.C("Home").choose("rubberduck", true)
	h.click(h.find("Home", "Play"))
	h.step(1 / 60, 3)
	skipFilms(h)
	h.step(1 / 60, 10)
	local function twist()
		local box = h.find("Briefing", "Twist")
		return box and box:FindFirstChild("Name").Text, box and box:FindFirstChild("Line").Text
	end
	assert(h.C("Briefing").isOpen() and twist() == nil)
	local real = Ops.Twists
	for _, all in { real or { { id = "a", name = "TURBO", text = "Fast!" } }, { a = { name = "TURBO", line = "Fast!" } } } do
		Ops.Twists = all
		local id, def = next(all)
		id = def.id or id
		h.state.Op:SetAttribute("Twist", id)
		h.step(1 / 60, 2)
		local name, line = twist()
		assert(name == string.upper(def.name) and line == (def.line or def.text))
		h.state.Op:SetAttribute("Twist", "")
		h.step(1 / 60, 2)
		assert(twist() == nil)
	end
	Ops.Twists = nil
	h.state.Op:SetAttribute("Twist", "a")
	h.step(1 / 60, 2)
	assert(twist() == nil, "no words for it")
	Ops.Twists = { a = { name = "x" } }
	h.state.Op:SetAttribute("Twist", "nobody")
	h.step(1 / 60, 2)
	assert(twist() == nil)
	Ops.Twists = real
	clean(h, "twist")
end
print("ui: the twist on the card")

-- Nobody who never flew sees a menu
do
	local h = boot({ profile = Env.profile({ tutorialDone = false, stats = {}, ops = {}, opsWon = 0, opStars = 0, nextOp = "toystorm" }) })
	for _ = 1, 60 * 12 do -- the loading page, while the place of the film gets its light
		if h.gui:GetAttribute("UiReady") then
			break
		end
		h.step(1 / 60)
	end
	skipFilms(h)
	h.step(1 / 60, 200)
	skipFilms(h)
	h.step(1 / 60, 30)
	local n, what = asked(h, "StartOp")
	assert(n == 1 and what.id == "toystorm" and what.level == 1 and not shown(h, "Home"), "straight into the first flight")
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("Map", "ToyStore")
	h.state.Op:SetAttribute("Id", "toystorm")
	h.state.Op:SetAttribute("First", true)
	h.step(1 / 60, 60)
	assert(not h.C("Briefing").isOpen(), "no briefing")
	h.step(1 / 60, 120)
	assert(not h.C("Tutorial").running() and not h.find("Tutorial", "Card").Visible, "the server says when")
	h.receive("Game", "Op", { state = "beat", id = "steer", text = "Drag to steer" })
	h.step(1 / 60, 3)
	assert(not shown(h, "Hud") and not h.find("Tutorial", "Card").Visible, "no prompt under the film")
	skipFilms(h)
	for _ = 1, 1500 do -- no map comes here: the trail gives up waiting by itself
		if shown(h, "Hud") then
			break
		end
		h.step(1 / 60, 1)
	end
	h.step(1 / 60, 2)
	assert(h.find("Tutorial", "Card").Visible)
	h.step(1 / 60, 300)
	assert(not h.find("Tutorial", "Card").Visible)
	h.receive("Game", "Op", { state = "beat", id = "tower", text = "" })
	h.step(1 / 60, 3)
	assert(not h.find("Tutorial", "Card").Visible, "a beat without words")
	h.receive("Game", "Op", { state = "beat", id = "missile", text = "Tap MISSILE!" })
	h.step(1 / 60, 300)
	assert(asked(h, "TutorialDone") == 1, "and never again")
	clean(h, "first flight")
end
print("ui: the first flight has no menu")

-- Roblox's own screens: score list and health never, chat only in flight and out of the way
for _, touch in { false, true } do
	local h = boot({ touch = touch, size = touch and { 844, 390 } or nil, coreFails = 7 })
	h.step(1 / 60, 90)
	for _, kind in { "PlayerList", "Backpack", "Health", "EmotesMenu", "Chat" } do
		assert(h.core[kind] == false, kind .. " is off, however late Roblox is ready")
	end
	local gs = h.services.GuiService
	assert(h.chatWindow.Enabled == false and gs.AutoSelectGuiEnabled == true)
	gs.SelectedObject = h.find("Home", "Play")
	fly(h)
	h.sit()
	h.step(1 / 60, 5)
	assert(h.core.Chat == true and h.chatWindow.Enabled and h.chatWindow.WidthScale < 0.8, "chat in flight, small")
	assert((h.coreSet.ChatActive == false) == touch, "folded away on phones only")
	assert(gs.AutoSelectGuiEnabled == false and rawget(gs, "SelectedObject") == nil, "no button steals the gamepad in flight")
	h.C("Settings").open()
	h.step(1 / 60, 5)
	assert(h.core.Chat == false and gs.AutoSelectGuiEnabled == true, "not over the menu")
	-- typing: Backspace deletes a letter and nothing else
	h.chatBar.IsFocused = true
	key(h, "Backspace")
	assert(h.C("Settings").isOpen(), "Backspace belongs to the chat")
	h.chatBar.IsFocused = false
	key(h, "Backspace")
	assert(not h.C("Settings").isOpen())
	clean(h, "core gui")
end

-- The loading screen: up until the client is ready, then gone
do
	local h = Env.new({})
	h.loading()
	h.step(1 / 60, 120)
	local gui = h.gui:FindFirstChild("Loading")
	assert(gui and gui.ZIndexBehavior.Name == "Sibling")
	for _, g in gui:GetDescendants() do
		assert(g.ClassName ~= "CanvasGroup" or not g:FindFirstChildOfClass("UIGradient"), "loading tint")
	end
	h.gui:SetAttribute("UiReady", true)
	h.step(1 / 60, 90)
	assert(h.gui:FindFirstChild("Loading") == nil, "loading goes away")
	h.gui:SetAttribute("UiReady", nil)
	h.loading()
	h.step(1 / 10, 270)
	assert(h.gui:FindFirstChild("Loading") == nil, "and never stays for ever")
	clean(h, "loading")
end
print("ui: chat, core screens, loading")

-- Every line in flight is six words at most, and nothing is left of the game this was
do
	local h = boot({})
	local Ui, Missions, Ops = h.require("Shared/Config/Ui"), h.require("Shared/Config/Missions"), h.require("Shared/Config/Ops")
	local function short(text)
		local n = 0
		for word in string.gmatch(text, "%S+") do
			n += string.find(word, "%w") and 1 or 0
		end
		assert(n <= 6, `too long to read in a fight: {text}`)
	end
	local lines = { Missions.Goal }
	for _, step in Ui.Tutorial.steps do
		for _, way in { "touch", "mouse", "gamepad" } do
			table.insert(lines, step[way])
		end
	end
	for id, hint in Missions.Hints do
		assert(Ui.Hints[id].touch == hint, "one set of words: " .. id)
		for _, text in Ui.Hints[id] do
			table.insert(lines, text)
		end
	end
	for _, job in Missions.Jobs do
		for _, text in { job.ours, job.theirs or job.ours, job.won, job.lost } do
			table.insert(lines, text)
		end
	end
	for _, moment in Ui.Moments do
		table.insert(lines, moment.text)
	end
	for _, text in Ui.Job do
		if type(text) == "string" then
			table.insert(lines, text)
		end
	end
	for _, text in lines do
		short(text)
	end
	for _, id in Ops.Order do
		for _, step in Ops.Operations[id].steps do
			short(step.text)
		end
	end
	for _, call in Ui.Mission.calls do
		short(call.text)
	end
	local OLD = { "kit", "kits", "workbench", "fuselage", "ring", "rings", "room", "rooms", "light", "lights", "switch", "underdog", "locked room", "golden", "blackout" }
	local function look(value, where)
		if type(value) == "table" then
			for key, inner in value do
				if key ~= "kind" and key ~= "id" then
					look(inner, `{where}.{key}`)
				end
			end
		elseif type(value) == "string" then
			for word in string.gmatch(string.lower(value), "%a+") do
				assert(not table.find(OLD, word), `an old word at {where}: {value}`)
			end
		end
	end
	for _, key in { "Tutorial", "Hints", "Tips", "Titles", "Stats", "Reward", "Moments", "Special" } do
		look(Ui[key], key)
	end
	-- "Shoot when locked" goes with what is in your hands until they choose
	assert(h.C("Settings").get("AutoFire") == false, "mouse: off")
	h.C("Settings").open()
	h.click(h.find("Settings", "AutoFire"))
	h.C("Settings").close()
	h.step(1 / 60, 70)
	local _, last = asked(h, "SetSetting")
	assert(h.C("Settings").get("AutoFire") == true and last.key == "AutoFire" and last.value == true)
	assert(boot({ touch = true, size = { 844, 390 } }).C("Settings").get("AutoFire") == true, "phone: on")
	-- secrets come later
	h.push({ level = 3 })
	h.C("Goals").open("secrets")
	h.step(1 / 60, 3)
	assert(not h.find("Goals", "Tabsecrets").Visible, "not before level 4")
	h.push({ level = 4 })
	h.step(1 / 60, 3)
	assert(h.find("Goals", "Tabsecrets").Visible)
	clean(h, "words")
end
print("ui: words, settings, secrets")

-- Thumbs
for _, size in { { 667, 375 }, { 844, 390 }, { 1180, 820 } } do
	local at = `{size[1]}x{size[2]}`
	local h = boot({ touch = true, size = size })
	fly(h)
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.step(1 / 60, 10)
	h.measure()
	local last, rolls = nil, 0
	local Input = h.C("Input")
	local real = Input.setTouch
	Input.setTouch = function(...)
		last = { ... }
		rolls += last[5]
		real(...)
	end
	assert(shown(h, "Touch"), at .. " touch controls")
	local spots = {}
	for _, name in { "Stick", "fire", "boost", "special" } do
		local gui = h.find("Touch", name)
		local p, s = Env.rect(gui)
		assert(s.X >= 44, `{at} {name} is {s.X} wide`)
		assert(p.X >= 0 and p.Y >= 0 and p.X + s.X <= size[1] and p.Y + s.Y <= size[2], at .. " on screen: " .. name)
		spots[name] = { x = p.X + s.X / 2, y = p.Y + s.Y / 2, r = s.X / 2 }
	end
	for a, one in spots do
		for b, two in spots do
			assert(a == b or math.sqrt((one.x - two.x) ^ 2 + (one.y - two.y) ^ 2) >= one.r + two.r - 0.5, `{at} {a} covers {b}`)
		end
	end
	local function box(screen, name)
		local p, s = Env.rect(h.find(screen, name))
		return p.X, p.Y, p.X + s.X, p.Y + s.Y
	end
	local gx0, gy0, gx1 = box("Hud", "Gauges")
	for name, s in spots do
		assert(s.x + s.r <= gx0 or s.x - s.r >= gx1 or s.y + s.r <= gy0, `{at} {name} covers the health`)
	end

	-- ROLL comes after the first finished match: big enough, and clear of every other button
	local rx0, ry0, rx1, ry1 = box("Touch", "Roll")
	h.push({ level = 1, stats = {} })
	h.step(1 / 60, 2)
	assert(not h.find("Touch", "Roll").Visible, "one button less for a beginner")
	h.push({ level = 1, stats = { match = 1 } })
	h.step(1 / 60, 2)
	assert(h.find("Touch", "Roll").Visible and rx1 - rx0 >= 44 and ry1 - ry0 >= 44 and rx1 <= size[1], at .. " roll button")
	for name, s in spots do
		local dx, dy = math.max(rx0 - s.x, 0, s.x - rx1), math.max(ry0 - s.y, 0, s.y - ry1)
		assert(dx * dx + dy * dy > s.r * s.r, `{at} ROLL touches {name}`)
	end
	local pressed
	local realRoll = Input.roll
	Input.roll = function(half)
		pressed = half
	end
	h.touch(9, "Begin", rx0 + 8, (ry0 + ry1) / 2)
	h.touch(9, "End", rx0 + 8, (ry0 + ry1) / 2)
	assert(pressed == -1, at .. " left half")
	h.touch(9, "Begin", rx1 - 8, (ry0 + ry1) / 2)
	h.touch(9, "End", rx1 - 8, (ry0 + ry1) / 2)
	assert(pressed == 1, at .. " right half")
	Input.roll = realRoll

	-- the stick lands under the thumb, and full push is full steer
	h.touch(1, "Begin", 120, size[2] - 100)
	h.touch(1, "Change", 420, size[2] - 100)
	h.step(1 / 60, 2)
	assert(last[1].X > 0.98 and math.abs(last[1].Y) < 0.05, at .. " steer")
	-- fire with the other thumb, slide on to boost: both
	h.touch(2, "Begin", spots.fire.x, spots.fire.y)
	h.step(1 / 60, 30)
	assert(last[2] and not last[3], at .. " fire")
	h.touch(2, "Change", spots.boost.x, spots.boost.y)
	h.step(1 / 60, 2)
	assert(last[2] and last[3], at .. " fire and boost with one thumb")
	h.touch(2, "End", spots.boost.x, spots.boost.y)
	h.touch(1, "End", 420, size[2] - 100)
	h.step(1 / 60, 2)
	assert(last[1].Magnitude == 0 and not last[2] and not last[3], at .. " let go")
	h.touch(3, "Begin", spots.special.x, spots.special.y)
	h.step(1 / 60, 8)
	assert(last[4], at .. " special")
	h.touch(3, "End", spots.special.x, spots.special.y)
	-- a flick on the right rolls once, a slow drag does not
	h.touch(4, "Begin", size[1] * 0.7, size[2] * 0.4)
	h.touch(4, "Change", size[1] * 0.7 - 110, size[2] * 0.4)
	h.touch(4, "End", size[1] * 0.7 - 110, size[2] * 0.4)
	h.step(1 / 60, 5)
	assert(rolls == -1, `{at} one flick, one roll: {rolls}`)
	-- a flick down is the air brake wherever it starts, and nothing else happens; a flick sideways never brakes
	local braked, touched = 0, nil
	local realBrake, realLock = Input.airBrake, Input.lock
	Input.airBrake = function()
		braked += 1
		return true
	end
	Input.lock = function()
		touched = "lock"
	end
	Input.roll = function()
		touched = "roll button"
	end
	do
		local p, s = Env.rect(h.find("Touch", "lock"))
		spots.lock = { x = p.X + s.X / 2, y = p.Y + s.Y / 2, r = s.X / 2 }
		spots.roll = { x = (rx0 + rx1) / 2, y = (ry0 + ry1) / 2 }
		spots.empty = { x = size[1] * 0.75, y = size[2] * 0.3 }
		spots.low = { x = spots.fire.x, y = spots.fire.y + spots.fire.r * 0.6 } -- nearly no room left below
	end
	Input.setThrottle(0.4)
	local long = if size[1] > 1000 then 130 else 80 -- px, a flick
	for name, s in spots do
		if name ~= "Stick" then
			for _, way in { "down", "side" } do
				braked, touched, rolls = 0, nil, 0
				h.touch(6, "Begin", s.x, s.y)
				for i = 1, 6 do
					h.step(1 / 60)
					local far = i * i / 36 * long -- starts slowly, as thumbs do
					local x, y = s.x - far * (if way == "down" then 0.3 else 1), s.y + far * (if way == "down" then 1 else 0.5)
					h.touch(6, "Change", x, math.min(y, size[2] - 1))
					assert(way == "side" or not (last[2] or last[3] or last[4]), `{at} {name}: a flick down pressed something`)
				end
				h.touch(6, "End", s.x - long * (if way == "down" then 0.3 else 1), math.min(s.y + long * (if way == "down" then 1 else 0.5), size[2] - 1))
				h.step(1 / 60, 20)
				if way == "down" then
					assert(braked == 1 and rolls == 0 and not touched, `{at} {name} down: brakes {braked} rolls {rolls} {touched}`)
				else
					assert(braked == 0, `{at} {name} side: brakes {braked}`)
					assert(name == "lock" or rolls == -1 or touched == "roll button", `{at} {name} side: no roll`)
				end
				assert(math.abs(Input.throttle() - 0.4) < 1e-6, "the lever stays")
			end
		end
	end
	Input.setThrottle(0)
	-- a thumb already holding FIRE may flick down too; a resting one never does; a tap still fires
	h.touch(6, "Begin", spots.fire.x, spots.fire.y - 8)
	h.step(1 / 60, 40)
	assert(last[2])
	braked = 0
	h.touch(6, "Change", spots.fire.x + 3, spots.fire.y)
	h.step(1 / 60, 20)
	assert(last[2] and braked == 0)
	h.touch(6, "Change", spots.fire.x, math.min(spots.fire.y + 60, size[2] - 1))
	h.step(1 / 60, 3)
	assert(braked == 1 and last[2], at .. " brake from a held FIRE, and the guns go on")
	h.touch(6, "End", spots.fire.x, spots.fire.y + 48)
	h.step(1 / 60, 2)
	assert(not last[2], at .. " and stop with the thumb gone")
	h.touch(6, "Begin", spots.fire.x, spots.fire.y)
	h.touch(6, "End", spots.fire.x + 2, spots.fire.y + 3)
	h.step(1 / 60)
	assert(last[2], at .. " a tap fires")
	h.step(1 / 60)
	assert(not last[2])
	Input.airBrake, Input.lock, Input.roll = realBrake, realLock, realRoll
	-- a menu takes the thumbs off
	h.touch(5, "Begin", spots.fire.x, spots.fire.y)
	h.step(1 / 60, 8)
	h.C("Settings").open()
	h.step(1 / 60, 2)
	assert(not last[2] and not shown(h, "Touch"), at .. " menu lets go of everything")
	h.C("Settings").close()
	clean(h, at .. " touch")
end

-- The size is asked again whenever it changes: a phone that still said 1280x720 while the menu was built gets the phone's layout,
-- the same to the pixel as one that said so from the start, and a window pulled back gets the computer's
do
	local PLACES = { "Home/Fan", "Home/Bank", "Home/Play", "Home/Levels", "Home/Doors", "Hangar/Main", "Hangar/Strip", "Hangar/Words", "Results/Next", "Results/Home", "Goals/Page", "Goals/Gift", "Mission/Top", "Mission/General", "Mission/Calls" }
	local function places(h)
		h.measure()
		local list = {}
		for _, path in PLACES do
			local s, name = string.match(path, "(%a+)/(%a+)")
			local p, size = Env.rect(h.find(s, name))
			list[path] = { p.X, p.Y, size.X, size.Y }
		end
		return list
	end
	local function same(a, b, where)
		for path, box in a do
			for i, value in box do
				assert(math.abs(value - b[path][i]) < 0.6, `{where} {path}: {table.concat(box, ", ")} but {table.concat(b[path], ", ")}`)
			end
		end
	end
	local desk, phone = places(boot({})), places(boot({ size = { 844, 390 } }))
	local h = boot({})
	local function to(w, tall)
		h.resize(w, tall)
		h.step(1 / 60, 30)
		h.push()
		h.step(1 / 60, 60)
	end
	-- the menu, turned to another poster
	h.C("Home").choose("battle", true)
	to(844, 390)
	same(phone, places(h), "to a phone:")
	h.measure()
	local bank, bankSize = Env.rect(h.find("Home", "Bank"))
	local fan = Env.rect(h.find("Home", "Fan"))
	assert(fan.Y >= bank.Y + bankSize.Y - 1, "the posters begin under the coins")
	assert(h.find("Home", "Poster_battle").Rim.Visible, "the chosen poster stays in front")
	local count = screens(h)
	to(1280, 720)
	same(desk, places(h), "and back:")
	to(1100, 700)
	to(844, 390)
	assert(math.abs(screens(h) - count) <= 2, `built anew, nothing left behind: {count} and {screens(h)}`)
	-- several sizes in a row: built once, for the last
	local first = h.find("Home", "Fan")
	for _, w in { 900, 1000, 1100 } do
		h.resize(w, 700)
		h.step(1 / 60, 2)
		assert(h.find("Home", "Fan") == first, "waits for the size to settle")
	end
	to(1280, 720)
	-- an open page stays open, with what was chosen
	h.C("Hangar").open("planes", "talon")
	h.step(1 / 60, 40)
	to(844, 390)
	assert(h.C("Hangar").isOpen() and shown(h, "Hangar") and h.find("Hangar", "talon").Edge.Visible, "the hangar as it was")
	h.click(h.find("Hangar", "Back"))
	h.step(1 / 60, 10)
	h.C("Goals").open()
	h.step(1 / 60, 5)
	to(1280, 720)
	assert(h.find("Goals", "Row1") ~= nil, "the goals are still there")
	h.C("Goals").close()
	clean(h, "sizes")
end

-- The end screen under two thumbs: NEXT MISSION covers no words, whatever size it had before
for _, size in { { 844, 390 }, { 667, 375 }, { 568, 320 }, { 1180, 820 }, { 1280, 720 } } do
	local h = boot({ size = if size[1] == 844 then { 1280, 720 } else size, touch = size[1] < 1200 })
	fly(h, "toystorm")
	h.sit()
	h.step(1 / 60, 20)
	h.C("Results").open({ id = "toystorm", level = 2, success = true, reason = "done", seconds = 201, stars = 2, got = { done = true, quick = true, third = false }, mvp = 1, rows = { { slot = 1, name = "SkyBiscuit", bot = false, plane = "dart", down = 3, damage = 200, score = 900 } }, titles = {}, rewards = { parts = 80, xp = 100, rows = {} } }, true)
	h.step(1 / 60, 120)
	if size[1] == 844 then
		h.resize(844, 390) -- in the middle of the stars
	end
	h.step(1 / 60, 100)
	h.measure()
	local next = h.find("Results", "Next")
	local at, wide = Env.rect(next)
	local n = 0
	for _, d in h.find("Results", "Page"):GetDescendants() do
		if d.ClassName == "TextLabel" and d.Visible and d.Text ~= "" and d.TextTransparency < 1 then
			n += 1
			local p, s = Env.rect(d)
			assert(p.X + s.X <= at.X or p.Y + s.Y <= at.Y, `{size[1]}x{size[2]}: NEXT MISSION over "{d.Text}"`)
		end
	end
	assert(next.Visible and n >= 3, `{size[1]}: words under the stars: {n}`)
	clean(h, "stars " .. size[1])
end

-- A boss counts what its sentence names: three turrets, then no number for the one gate
do
	local h = boot({})
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("Map", h.require("Shared/Config/Ops").Operations.toystorm.map)
	h.state:SetAttribute("Phase", "Playing")
	h.sit()
	h.receive("Game", "Arrived", { mode = "Op" })
	h.state:SetAttribute("MapReady", true)
	h.step(1 / 60, 60)
	assert(shown(h, "Mission"), "in a mission")
	for id, op in h.require("Shared/Config/Ops").Operations do
		for n, step in op.steps do
			local before = 0
			for k, phase in if step.boss then step.boss.phases else {} do
				local here
				for _, target in step.targets do
					here = if target.id == phase.targets then target.count else here
				end
				for have = 0, here do
					for key, value in { Id = id, Level = 1, Step = n, Steps = #op.steps, State = "fly", Text = phase.text, Have = before + have, Need = step.count, Phase = k, EndsAt = h.epoch + h.now + 200, ShareKind = "boss" } do
						h.state.Op:SetAttribute(key, value)
					end
					h.step(1 / 60, 3)
					local want = if here > 1 then `{have}/{here}` else ""
					assert(h.find("Mission", "Count").Text == want, `{id} "{phase.text}": {h.find("Mission", "Count").Text}, not {want}`)
				end
				local said = string.match(phase.text, "%d+")
				assert(said == nil or tonumber(said) == here, `"{phase.text}" but there are {here}`)
				before += here
			end
		end
	end
	assert(h.find("Mission", "Step").Visible, "the sentence is on screen")
	clean(h, "tally")
end

-- What is in your hands is followed while you fly, and buttons, key plates and hint words all come from it. A keyboard that is only
-- there (a tablet's, or the computer's behind Studio's phone) counts for nothing until a key is pressed
do
	local HANDS = {
		{ "touch only", "touch", { TouchEnabled = true, MouseEnabled = false, KeyboardEnabled = false } },
		{ "touch, a keyboard there", "touch", { TouchEnabled = true, MouseEnabled = false, KeyboardEnabled = true, last = "Keyboard" } },
		{ "touch, keyboard and mouse there", "touch", { TouchEnabled = true, MouseEnabled = true, KeyboardEnabled = true, prefers = "KeyboardAndMouse" } },
		{ "a computer", "mouse", { TouchEnabled = false, MouseEnabled = true, KeyboardEnabled = true } },
		{ "a console", "gamepad", { TouchEnabled = false, MouseEnabled = false, KeyboardEnabled = false, GamepadEnabled = true } },
		{ "a phone in a gamepad", "gamepad", { TouchEnabled = true, MouseEnabled = false, KeyboardEnabled = false, GamepadEnabled = true, last = "Gamepad1" } },
	}
	for _, case in HANDS do
		local name, first, has = case[1], case[2], case[3]
		local h = Env.new({ size = { 1280, 720 }, touch = has.TouchEnabled })
		local uis, E = h.services.UserInputService, h.env.Enum
		uis.PreferredInput = if has.prefers then E.PreferredInput[has.prefers] else nil
		for _, key in { "TouchEnabled", "MouseEnabled", "KeyboardEnabled", "GamepadEnabled" } do
			uis[key] = has[key] == true
		end
		uis.GetLastInputType = function()
			return E.UserInputType[has.last or "None"]
		end
		h.bootClient()
		h.track(h.state)
		h.push()
		h.step(1 / 60, 30)
		h.Kit = h.require("Client/UiKit")
		h.C = function(n)
			return h.require("Client/Controllers/" .. n)
		end
		h.push({ settings = {} })
		fly(h)
		h.sit()
		h.step(1 / 60, 30)
		h.C("Pilot").alive = function()
			return true
		end
		h.C("Input").away = function()
			return false
		end
		local Ui = h.require("Shared/Config/Ui")
		local Tutorial = h.C("Tutorial")
		local function look(kind, where)
			where = `{name}, {where}`
			h.step(1 / 60, 3)
			assert(h.Kit.device() == kind, where .. ": " .. h.Kit.device())
			assert(shown(h, "Touch") == (kind == "touch"), where .. ": thumbs' buttons")
			assert(h.find("Hud", "Special").Visible == (kind ~= "touch") and h.find("Hud", "Speed").Visible == (kind ~= "touch"), where .. ": key plates")
			local card = h.find("Tutorial", "Card")
			local hint = h.find("Tutorial", "Words").Text
			assert(card.Visible and hint == Ui.Hints.brake[kind], `{where}: "{hint}"`)
		end
		local function press(code, type)
			local input = { KeyCode = E.KeyCode[code], UserInputType = E.UserInputType[type], Position = h.env.Vector3.zero }
			uis.InputBegan:Fire(input, false)
			uis.InputEnded:Fire(input, false)
		end
		local function tell(key, value)
			uis[key] = value
			uis:GetPropertyChangedSignal(key):Fire()
		end
		h.step(1 / 60, 600) -- whatever the start of a match has to say
		Tutorial.hint("brake")
		look(first, "nothing pressed yet")
		-- a keyboard is plugged in, or Roblox prefers one: nobody has pressed anything
		if first == "touch" then
			tell("KeyboardEnabled", true)
			tell("PreferredInput", E.PreferredInput.KeyboardAndMouse)
			look("touch", "a keyboard plugged in")
			press("Escape", "Keyboard")
			look("touch", "the back button")
			uis.TextBoxFocusReleased:Fire()
			press("Space", "Keyboard")
			look("touch", "the end of a message")
			h.step(1 / 60, 40)
		end
		-- the same line changes its words with every device that is used
		press("W", "Keyboard")
		look("mouse", "a key")
		if has.TouchEnabled then
			h.touch(3, "Begin", 200, 400)
			h.touch(3, "End", 200, 400)
			look("touch", "a thumb")
		end
		tell("GamepadEnabled", true)
		press("ButtonA", "Gamepad1")
		look("gamepad", "a gamepad")
		uis.GetLastInputType = function()
			return E.UserInputType.None
		end
		tell("GamepadEnabled", false)
		uis.GamepadDisconnected:Fire(E.UserInputType.Gamepad1)
		look(if has.TouchEnabled then "touch" else "mouse", "the gamepad is gone")
		if has.TouchEnabled then
			press("W", "Keyboard")
			look("mouse", "a key again")
			tell("KeyboardEnabled", false)
			tell("MouseEnabled", false)
			look("touch", "the keyboard is gone")
		end
		clean(h, name)
	end
end

-- The workshop: lamps that burn nothing white (Studio, build c2be598), and room for the name and for his hand
for _, size in { { 1280, 720 }, { 1280, 800 }, { 1720, 720 }, { 1180, 820 }, { 844, 390 }, { 667, 375 }, { 568, 320 } } do
	local h = boot({ size = size, touch = size[1] < 1200, profile = Env.profile({ flying = "sprout" }) })
	h.step(1 / 60, 60)
	local at = `{size[1]}x{size[2]}`
	local set = h.workspace:FindFirstChild("HangarSet")
	for name, most in { FrontLight = 1, RightLight = 1, BenchLight = 2.3 } do
		assert(set:FindFirstChild(name, true).Brightness <= most, name .. " burns")
	end
	h.measure()
	local cam = h.camera
	local tall = math.tan(math.rad(cam.FieldOfView / 2))
	local function on(p) -- pixels
		local q = cam.CFrame:PointToObjectSpace(p)
		return size[1] / 2 + q.X / (-q.Z * tall) * size[2] / 2, size[2] / 2 - q.Y / (-q.Z * tall) * size[2] / 2
	end
	local posters = Env.rect(h.find("Home", "Fan"))
	local plate = h.find("Home", "Mine")
	local name = Env.rect(plate)
	local nameWide = plate.Line.Size.X.Offset * h.Kit.scaleFor(cam.ViewportSize)
	local right, low = 0, 0
	local crew = h.workspace:FindFirstChild("Crew", true)
	assert(crew and #crew:GetDescendants() > 5, "he stands there")
	for _, part in crew:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			right = math.max(right, (on(part.CFrame.Position)))
		end
	end
	assert(right > size[1] * 0.3 and right < posters.X - size[2] * 0.02, `{at}: his hand at {right}, the posters at {posters.X}`)
	for _, model in set:GetChildren() do
		if model:IsA("Model") and model.Name ~= "Workshop" and model.Name ~= "Stand" then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 1 then
					for _, x in { -0.5, 0.5 } do
						for _, z in { -0.5, 0.5 } do
							local px, py = on((part.CFrame * h.env.CFrame.new(part.Size.X * x, 0, part.Size.Z * z)).Position)
							if px < name.X + nameWide + 8 then
								low = math.max(low, py)
							end
						end
					end
				end
			end
		end
	end
	-- the name of the game: off Roblox's buttons, the plane, the next one's plate, the coins, the posters and him
	local title, titleSize = Env.rect(h.find("Home", "Title"))
	local tagAt = Env.rect(h.find("Home", "NextPlane"))
	assert(title.Y >= h.require("Shared/Config/Ui").TopBar - 0.5, at .. ": under Roblox's buttons")
	assert(title.X + titleSize.X < math.min(tagAt.X, posters.X) - 8 and title.Y + titleSize.Y < name.Y, at .. ": the name of the game is in the way")
	assert(h.find("Home", "Title").Size.X.Offset * h.Kit.scaleFor(cam.ViewportSize) >= 90, at .. ": too small to read")
	assert(low < name.Y, `{at}: the wing comes down to {low}, the name begins at {name.Y}`)
	clean(h, at .. " workshop")
end
-- Held upright: the name of the game gives way to the next plane's plate
for _, size in { { 390, 844 }, { 375, 667 }, { 820, 1180 }, { 844, 390 }, { 1280, 720 }, { 1024, 768 }, { 932, 430 } } do
	local h = boot({ size = size, touch = true })
	h.step(1 / 60, 30)
	h.measure()
	local title, tag = h.find("Home", "Title"), h.find("Home", "NextPlane")
	local at, wide = Env.rect(title)
	local tagAt, tagWide = Env.rect(tag)
	local touches = at.X + wide.X > tagAt.X and tagAt.X + tagWide.X > at.X and at.Y < tagAt.Y + tagWide.Y and tagAt.Y < at.Y + wide.Y
	assert(not (touches and title.Visible), `{size[1]}x{size[2]}: the name lies on the plate`)
	assert(title.Visible or size[1] < size[2], `{size[1]}x{size[2]}: no name`)
	clean(h, "upright")
end
-- The name in the menu: letters until the picture is there, in the same place; then the picture, also when the menu is built anew
for _, case in { { id = "", there = true }, { id = "rbxassetid://2", there = false }, { id = "rbxassetid://2", there = true } } do
	local h = Env.new({})
	h.pictures(case.there)
	h.require("Shared/Config/Theme").Picture.letters = case.id
	h.bootClient()
	h.push()
	h.step(1 / 60, 30)
	for _ = 1, 2 do
		local box = h.find("Home", "Title")
		local image = box:FindFirstChild("Letters")
		local picture = case.id ~= "" and case.there
		assert((image ~= nil and image.Visible) == picture, "the picture shows only when it is there")
		for _, label in box:GetChildren() do
			if label:IsA("TextLabel") then
				assert(label.Visible == not picture and (label.Text == "POCKET" or label.Text == "AIR FORCE"))
			end
		end
		h.resize(844, 390)
		h.step(1 / 60, 60)
	end
	clean(h, "title")
end

-- ... and it touches no plane, on any screen
do
	local function solve(world) -- welds are solved by the engine only
		local where, joints = {}, {}
		for _, d in world:GetDescendants() do
			if d:IsA("JointInstance") and d.Part0 and d.Part1 then
				table.insert(joints, d)
			elseif d:IsA("BasePart") and d.Anchored then
				where[d:GetDebugId()] = d.CFrame
			end
		end
		for _ = 1, 4 do
			for _, j in joints do
				local from = where[j.Part0:GetDebugId()]
				if from then
					where[j.Part1:GetDebugId()] = from * j.C0 * j.C1:Inverse()
				end
			end
		end
		return where
	end
	for _, size in { { 1280, 720 }, { 1180, 820 }, { 844, 390 }, { 750, 381 }, { 667, 375 }, { 568, 320 } } do
		for _, id in { "talon", "comet", "saucer", "dart" } do -- of all eleven these come closest
			local notch = if size[1] == 750 then Env.NOTCH else nil
			local h = boot({ size = size, notch = notch, touch = true, profile = Env.profile({ flying = id, owned = { [id] = true, rocket = true, p_classic = true }, equipped = { Plane = id, Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard", Missile = "rocket", Hat = "" } }) })
			h.step(1 / 60, 120)
			h.measure()
			local set = h.workspace:FindFirstChild("HangarSet")
			local where, cam = solve(set), h.camera
			local glass = h.glass or cam.ViewportSize
			local f = glass.Y / 2 / math.tan(math.rad(cam.FieldOfView / 2))
			local scale = h.Kit.scaleFor(cam.ViewportSize)
			local title = h.find("Home", "Title")
			local x, y = title.Position.X.Offset * scale, title.Position.Y.Offset * scale
			local wide, tall = title.Size.X.Offset * scale, title.Size.Y.Offset * scale
			local parts = 0
			for _, model in set:GetChildren() do
				for _, d in if model:IsA("Model") and model.Name ~= "Workshop" and model.Name ~= "Stand" and model.Name ~= "Crew" then model:GetDescendants() else {} do
					local at = d:IsA("BasePart") and d.Transparency < 0.98 and where[d:GetDebugId()]
					for i = 0, if at then 26 else -1 do -- its middle, the middles of its faces and edges
						local a, b, c = i % 3 - 1, i // 3 % 3 - 1, i // 9 - 1
						if math.abs(a) + math.abs(b) + math.abs(c) < 3 then
							parts += 1
							local q = cam.CFrame:PointToObjectSpace((at * h.env.CFrame.new(d.Size.X / 2 * a, d.Size.Y / 2 * b, d.Size.Z / 2 * c)).Position)
							local px, py = glass.X / 2 - q.X / q.Z * f - (if notch then notch.at[1] else 0), glass.Y / 2 + q.Y / q.Z * f - (if notch then notch.at[2] else 0)
							local over = math.min(px - x, x + wide - px, py - y, y + tall - py)
							assert(over < 4, `{size[1]}x{size[2]}: the name of the game lies {math.round(over)} px over {id}`)
						end
					end
				end
			end
			assert(parts > 100, "a plane stands there")
		end
	end
end
print("ui ok")
