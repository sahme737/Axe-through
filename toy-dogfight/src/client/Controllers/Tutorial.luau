--!strict
-- Flight school: the aim of the game and five short lines inside the real first match, then single hints the first time something matters.
--   Tutorial.cover(on)     the line steps aside while something you did is on screen (Feed)
-- It never pauses or blocks the game. SKIP is always there. Finishing and skipping both send TutorialDone, once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Net = require(Shared.Net)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local STEPS = Ui.Tutorial.steps
local Tutorial = {}

local ctx: any
local screen: UiKit.Screen
local card: { box: any, number: any, disc: any, words: any, skip: UiKit.Button, bar: UiKit.Bar }
local step = 0 -- 0 = not running
local stepTime = 0
local effort = 0 -- seconds of doing the thing
local finished = false
local hintUntil = 0
local hinted: { [string]: boolean } = {}
local clock = 0
local placed, covered = false, false
local taken = 0 -- hits from other planes

local POINT: { [string]: string } = { steer = "stick", fire = "fire", lock = "lock", speed = "lever", special = "special" }

local function words(entry: any): string
	return entry[UiKit.device()] or entry.mouse
end

local function place(on: boolean)
	placed = on
	card.box.Visible = on and not covered
	ctx.Feed.lower(on)
end

local function show(n: number)
	step, stepTime, effort = n, 0, 0
	local def = STEPS[n]
	card.number.Text = tostring(n)
	card.words.Text = if def.id == "steer" and ctx.Settings.get("InvertY") == false then Ui.Tutorial.steerPlain else words(def)
	card.skip.gui.Visible = true
	card.bar.gui.Visible = true
	card.bar.set((n - 1) / #STEPS, true)
	place(true)
	UiKit.pop(card.box, 1.08)
	UiKit.sound("Notice")
	ctx.TouchControls.point(POINT[def.id])
end

local function finish(skipped: boolean)
	if finished then
		return
	end
	finished = true
	step = 0
	ctx.TouchControls.point(nil)
	if skipped then
		place(false)
	else
		card.number.Text = tostring(#STEPS)
		card.words.Text = Ui.Tutorial.done
		card.skip.gui.Visible = false
		card.bar.set(1)
		hintUntil = clock + 2.5
	end
	task.spawn(function()
		-- keeps trying: the 40 parts and "never again" both hang on it
		for _ = 1, 5 do
			if UiKit.action("TutorialDone", nil, true).ok then
				return
			end
			task.wait(4)
		end
	end)
end

local function advance()
	UiKit.sound("UiGoalDone")
	if step >= #STEPS then
		finish(false)
	else
		show(step + 1)
	end
end

function Tutorial.cover(on: boolean)
	covered = on
	card.box.Visible = placed and not covered
end

function Tutorial.running(): boolean
	return step > 0
end

-- One line, once ever per player
function Tutorial.hint(id: string)
	local view = UiKit.profile
	local key = "Hint" .. string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
	if hinted[id] or step > 0 or not view or not Ui.Hints[id] or clock < hintUntil then
		return
	end
	hinted[id] = true
	if view.settings[key] then
		return
	end
	task.spawn(UiKit.action, "SetSetting", { key = key, value = true }, true)
	card.number.Text = "!"
	card.words.Text = words(Ui.Hints[id])
	card.skip.gui.Visible = false
	card.bar.gui.Visible = false
	place(true)
	UiKit.pop(card.box, 1.08)
	hintUntil = clock + 4
end

local function onGame(kind: string, data: any)
	local me = UiKit.mySlot()
	if type(data) ~= "table" or not me or data.late then
		return
	end
	local id = if step > 0 then STEPS[step].id else ""
	local done = (id == "fire" and kind == "Hit" and data.by == me and data.slot ~= me)
		or (id == "ring" and kind == "Reward" and (data.reason == "pass" or data.reason == "capture"))
		or (id == "special" and kind == "Shot" and data.slot == me and data.weapon ~= Combat.Primary)
	if done then
		effort = 9
	end
	if kind == "Shot" and data.weapon == "rocket" and data.target == me then
		Tutorial.hint("rocket")
	elseif kind == "Down" and data.slot == me then
		-- the one plane that wins every turning fight
		local by = UiKit.slot(data.by)
		Tutorial.hint(if by and data.by ~= me and by:GetAttribute("PlaneId") == "loop" then "loop" else "down")
	elseif kind == "Hit" and data.slot == me and data.by and data.by ~= 0 and data.by ~= me then
		taken += 1
		if taken >= 3 then
			Tutorial.hint("roll")
		end
	elseif kind == "Hit" and data.slot == me and (data.by == nil or data.by == 0 or data.by == me) then
		Tutorial.hint("crash")
	elseif kind == "Blocked" and data.slot == me then
		Tutorial.hint("locked")
	end
end

local function update(dt: number)
	clock += dt
	local view = UiKit.profile
	local on = ctx.Hud.isVisible()
	if screen.gui.Enabled ~= on then
		screen.show(on)
	end
	if not on or not view then
		return
	end
	if step == 0 then
		if placed and clock > hintUntil then
			place(false)
		end
		-- wait for the real save: a returning player must never see this twice
		if not finished and not view.tutorialDone and view.status ~= "loading" and ctx.Pilot.alive() then
			show(1)
		elseif view.tutorialDone then
			finished = true
		end
		local slot = UiKit.slot(UiKit.mySlot())
		if slot and slot:GetAttribute("Alive") and finished then
			local health, most = slot:GetAttribute("Health") or 100, slot:GetAttribute("MaxHealth") or 100
			if health / math.max(most, 1) < Combat.HitFeedback.lowHealth then
				Tutorial.hint("glue")
			end
		end
		return
	end
	if not ctx.Pilot.alive() then
		return
	end
	stepTime += dt
	local input = ctx.Input.read()
	local id = STEPS[step].id
	local need = if id == "goal" then Ui.Tutorial.readTime else 0.8
	local trying = id == "goal" or (id == "steer" and input.steer.Magnitude > 0.35) or (id == "speed" and math.abs(ctx.Input.throttle()) > 0.3) or (id == "lock" and ctx.Lock.slot ~= 0)
	if trying then
		effort += dt
	end
	if effort >= need or stepTime > Ui.Tutorial.stepTime then
		advance()
	end
end

function Tutorial.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Tutorial", 8)
	local sheet = UiKit.card({ Name = "Card", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), Size = UDim2.fromOffset(500, 68), Visible = false }, screen.root, 12, 1)
	local disc = UiKit.new("Frame", { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(42, 42), BackgroundColor3 = Color3.new(1, 1, 1) }, sheet.body)
	UiKit.corner(disc)
	UiKit.gradient(disc, C.brassUp, C.brass)
	UiKit.stroke(disc, C.brassDown, 2)
	card = {
		box = sheet.holder,
		disc = disc,
		number = UiKit.text("1", { Size = UDim2.new(1, 0, 1, -2) }, disc, "display", 25, C.paperInk, "Center"),
		words = UiKit.text("", { Position = UDim2.fromOffset(66, 2), Size = UDim2.new(1, -158, 1, -10), TextWrapped = true }, sheet.body, "body", 18, C.paperInk),
		skip = UiKit.button({
			text = "SKIP",
			kind = "navy",
			size = 18,
			onClick = function()
				finish(true)
			end,
			props = { Name = "Skip", AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(78, 62) },
		}, sheet.body),
		bar = UiKit.bar({ AnchorPoint = V2(0, 1), Position = UDim2.new(0, 66, 1, -7), Size = UDim2.new(1, -160, 0, 5) }, sheet.body, C.brassUp, C.brass, true),
	}
	screen.show(false)
end

function Tutorial.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(onGame)
	RunService.RenderStepped:Connect(update)
end

return Tutorial
