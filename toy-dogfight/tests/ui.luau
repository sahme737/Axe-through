--!nocheck
-- Every screen of the real client: opens, closes, follows the profile and the match, on a desk and under two thumbs.
local Env = require("../tools/ui/env")
local H = require("../tools/harness")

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

local PAGES = { { "WORKBENCH", "Workbench", "Workbench" }, { "PAINT SHOP", "ShopUi", "Looks" }, { "GOALS", "Goals", "Goals" }, { "Settings", "Settings", "Settings" } }

local lastGui
for _, set in { { 1280, 720, false }, { 844, 390, true }, { 667, 375, true }, { 1180, 820, true } } do
	local at = `{set[1]}x{set[2]}`
	local h = boot({ size = { set[1], set[2] }, touch = set[3] })
	clean(h, at .. " boot")
	assert(shown(h, "Home") and not shown(h, "Hud"), at .. " starts at home")
	assert(h.gui:GetAttribute("UiReady") == true, "loading screen can go")

	-- every page opens from its door, covers home, and closes again; twice round must leave nothing behind
	local function round()
		for _, page in PAGES do
			h.click(h.find("Home", page[1]))
			h.step(1 / 60, 40)
			assert(h.C(page[2]).isOpen() and shown(h, page[3]), at .. " open " .. page[2])
			assert(not shown(h, "Home"), "home rests behind a full page")
			h.click(h.find(page[3], "Close"))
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
	h.click(h.find("Home", "PAINT SHOP"))
	local sets = h.find("Looks", "Sets")
	assert(selling or sets == nil or sets.Visible == false, "nothing without an id is for sale")
	-- try on is free, wearing asks the server
	h.click(h.find("Looks", "p_sky"))
	h.step(1 / 60, 5)
	assert(asked(h, "Equip") == 0 and asked(h, "BuyCosmetic") == 0, "trying on asks nothing")
	h.C("ShopUi").close()

	-- a piece snaps on, once per press
	h.click(h.find("Home", "WORKBENCH"))
	h.step(1 / 60, 5)
	h.answer = function(name)
		if name == "BuildPiece" then
			h.view.kits = { dart = 8, bumble = h.view.kits.bumble + 1 }
			h.push()
		end
	end
	local build = h.find("Workbench", "Build")
	h.click(build)
	h.click(build)
	h.step(1 / 60, 120)
	assert(asked(h, "BuildPiece") == 1, "one press, one piece")
	-- leaving in the middle of a snap is fine, and so is the last piece
	h.click(build)
	h.step(1 / 60, 4)
	h.C("Workbench").close()
	h.step(1 / 60, 120)
	h.view.kits = { dart = 8, bumble = 7 }
	h.push()
	h.C("Workbench").open("bumble")
	h.click(build)
	h.step(1 / 60, 140)
	assert(shown(h, "KitComplete"), "a finished kit is a moment")
	key(h, "Backspace")
	h.step(1 / 60, 10)
	assert(h.gui:FindFirstChild("KitComplete") == nil, "and goes away")
	h.C("Workbench").close()
	-- a refusal puts the button back
	h.answer = function(name)
		return name == "BuildPiece" and { ok = false, error = "Not enough parts" } or nil
	end
	h.view.kits = { dart = 8, bumble = 3 }
	h.push()
	h.C("Workbench").open("bumble")
	h.click(build)
	h.step(1 / 60, 10)
	h.answer = nil
	local n = asked(h, "BuildPiece")
	h.click(build)
	assert(asked(h, "BuildPiece") == n + 1, "can try again after a refusal")
	h.step(1 / 60, 120)
	h.C("Workbench").close()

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
	assert(noted, "a temporary profile says so")
	clean(h, "profile")
end
print("ui: workbench, shop, settings follow the server")

-- Play, fight, results, next match
local function results(h)
	h.state:SetAttribute("Phase", "Results")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 18)
	local rows = {}
	for i = 1, 12 do
		table.insert(rows, { slot = i, name = "P" .. i, bot = i ~= 1, team = i % 2 == 1 and 1 or 2, plane = "dart", kills = 13 - i, deaths = 3, assists = 1, captures = 1, score = 1650 - i * 110 })
	end
	h.receive("Game", "Results", { winner = 1, red = 612, blue = 548, rows = rows, mvp = 1, rewards = {
		rows = { { reason = "actions", parts = 58, xp = 120 }, { reason = "level", parts = 25, xp = 0 } },
		parts = 83, xp = 120, levelBefore = 6, levelAfter = 7, before = { into = 400, need = 490 }, after = { into = 165, need = 552 },
	} })
end
local function sent(h, name)
	local n = 0
	for _, s in h.sent do
		n += s.name == name and 1 or 0
	end
	return n
end

do
	local h = boot({ profile = Env.profile({ stats = { match = 5 } }) })
	h.click(h.find("Home", "Fly"))
	assert(sent(h, "Play") == 1 and shown(h, "Hud") and not shown(h, "Home"), "one press and you fly")
	h.sit()
	h.step(1 / 60, 30)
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
		game("Train", { state = "coming" })
		game("Train", { state = "taken", slot = 1 })
		game("Capture", { room = "Hallway", team = 1, slots = { 1 } })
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
		results(h)
		h.step(1 / 60, 400)
		assert(h.C("Results").isOpen() and not shown(h, "Hud"), "results")
		h.click(h.find("Results", "Again"))
		h.state:SetAttribute("MatchId", match + 1)
		h.state:SetAttribute("Phase", "Playing")
		h.state:SetAttribute("EndsAt", h.epoch + h.now + 300)
		h.step(1 / 60, 420)
		assert(not h.C("Results").isOpen() and shown(h, "Hud"), "the next match starts by itself")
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
	h.click(h.find("Home", "Fly"))
	h.step(1 / 60, 20)
	h.slot(1):SetAttribute("UserId", 0)
	h.step(1 / 60, 120)
	assert(shown(h, "Home"), "no seat, no empty sky")
	clean(h, "leaving")
end
print("ui: three matches in a row, nothing left behind")

-- After the very first match: the workbench, once, and FLY AGAIN from there
do
	local h = boot({ profile = Env.profile({ stats = { match = 1 }, kits = {} }) })
	h.click(h.find("Home", "Fly"))
	h.sit()
	h.step(1 / 60, 10)
	results(h)
	h.step(1 / 60, 200)
	h.state:SetAttribute("Phase", "Playing")
	h.state:SetAttribute("MatchId", 2)
	h.step(1 / 60, 60)
	assert(h.C("Workbench").isOpen(), "first match ends at the workbench")
	h.click(h.find("Workbench", "Close"))
	h.step(1 / 60, 10)
	assert(not h.C("Workbench").isOpen() and shown(h, "Hud"), "and flies on")
	clean(h, "first match")
end

-- Flight school
do
	local h = boot({ touch = true, size = { 844, 390 }, profile = Env.profile({ tutorialDone = false, status = "loading" }) })
	h.click(h.find("Home", "Fly"))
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
	h.step(0.25, 40)
	assert(asked(h, "TutorialDone") == 0, "takes its time")
	h.step(0.25, 280)
	assert(not T.running() and asked(h, "TutorialDone") == 1, "ends by itself")
	h.push({ tutorialDone = true })
	h.step(1 / 60, 200)
	assert(not T.running() and not h.find("Tutorial", "Card").Visible, "never twice")
	clean(h, "tutorial")

	h = boot({ profile = Env.profile({ tutorialDone = false }) })
	h.click(h.find("Home", "Fly"))
	h.sit()
	h.C("Pilot").alive = function()
		return true
	end
	h.step(1 / 60, 10)
	T = h.C("Tutorial")
	assert(T.running())
	h.click(h.find("Tutorial", "Skip"))
	h.click(h.find("Tutorial", "Skip"))
	h.step(1 / 60, 30)
	assert(not T.running() and asked(h, "TutorialDone") == 1, "skip is final")
	clean(h, "skip")
end
print("ui: first match and flight school")

-- Roblox's own screens: score list and health never, chat only in flight and out of the way
for _, touch in { false, true } do
	local h = boot({ touch = touch, size = touch and { 844, 390 } or nil, coreFails = 7 })
	h.step(1 / 60, 90)
	for _, kind in { "PlayerList", "Backpack", "Health", "EmotesMenu", "Chat" } do
		assert(h.core[kind] == false, kind .. " is off, however late Roblox is ready")
	end
	local gs = h.services.GuiService
	assert(h.chatWindow.Enabled == false and gs.AutoSelectGuiEnabled == true)
	gs.SelectedObject = h.find("Home", "Fly")
	h.click(h.find("Home", "Fly"))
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

-- Thumbs
for _, size in { { 667, 375 }, { 844, 390 }, { 1180, 820 } } do
	local at = `{size[1]}x{size[2]}`
	local h = boot({ touch = true, size = size })
	h.click(h.find("Home", "Fly"))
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
	h.step(1 / 60, 2)
	assert(last[4], at .. " special")
	h.touch(3, "End", spots.special.x, spots.special.y)
	-- a flick on the right rolls once, a slow drag does not
	h.touch(4, "Begin", size[1] * 0.7, size[2] * 0.4)
	h.touch(4, "Change", size[1] * 0.7 - 110, size[2] * 0.4)
	h.touch(4, "End", size[1] * 0.7 - 110, size[2] * 0.4)
	h.step(1 / 60, 5)
	assert(rolls == -1, `{at} one flick, one roll: {rolls}`)
	-- a menu takes the thumbs off
	h.touch(5, "Begin", spots.fire.x, spots.fire.y)
	h.step(1 / 60, 2)
	h.C("Settings").open()
	h.step(1 / 60, 2)
	assert(not last[2] and not shown(h, "Touch"), at .. " menu lets go of everything")
	h.C("Settings").close()
	clean(h, at .. " touch")
end
print("ui ok")
