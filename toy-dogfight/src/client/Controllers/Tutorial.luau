--!strict
-- The first flight: three lines of three words, twenty seconds. Then one hint each, the first time a team job, LOCK, MISSILE, BOOST,
-- batteries, ROLL (a missile comes) and the air brake (somebody behind you) are any use. It never pauses or blocks the game. Done or skipped, both send TutorialDone, once.
--   Tutorial.cover(on)     the line steps aside while something you did is on screen (Feed)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local TargetRules = require(Shared.TargetRules)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local STEPS = Ui.Tutorial.steps
local Tutorial = {}

local ctx: any
local screen: UiKit.Screen
local card: { box: any, words: any, skip: UiKit.Button, bar: UiKit.Bar }
local step = 0 -- 0 = not running
local stepTime = 0
local effort = 0 -- seconds of doing the thing
local finished = false
local hintUntil = 0
local hinted: { [string]: boolean } = {}
local clock = 0
local placed, covered = false, false
local upSince: number? = nil
local bundles: { { at: Vector3, born: number } } = {} -- batteries that popped up lately

local POINT: { [string]: string } = { steer = "stick", fire = "fire", lock = "lock", missile = "special", boost = "boost", roll = "roll" }

local function words(entry: any): string
	return entry[UiKit.device()] or entry.mouse
end

local function place(on: boolean)
	placed = on
	card.box.Visible = on and not covered
	ctx.Feed.lower(on)
end

-- The nearest thing ahead that breaks: the first target of your life is a cereal box
local function easy(): number?
	local n = UiKit.mySlot()
	local cf = n and ctx.RemotePlanes.pose(n)
	if not cf then
		return nil
	end
	local from: Vector3 = cf.Position
	local best: number?, score = nil, math.huge
	for _, target in TargetRules.list do
		if target.group == "smash" and (not ctx.Things or ctx.Things.up(target.n)) then
			local d = target.position - from
			local behind = d:Dot(cf.LookVector) < d.Magnitude * 0.5
			local points = d.Magnitude * (if behind then 4 else 1)
			if points < score then
				best, score = target.n, points
			end
		end
	end
	return best
end

local function show(n: number)
	step, stepTime, effort = n, 0, 0
	local def = STEPS[n]
	card.words.Text = words(def)
	card.skip.gui.Visible = true
	card.bar.gui.Visible = true
	card.bar.set((n - 1) / #STEPS, true)
	place(true)
	UiKit.pop(card.box, 1.08)
	UiKit.sound("Notice")
	ctx.TouchControls.point(POINT[def.id])
	ctx.Hud.guide = if def.id == "fire" then easy() else nil
end

local function finish()
	if finished then
		return
	end
	finished = true
	step = 0
	ctx.TouchControls.point(nil)
	ctx.Hud.guide = nil
	place(false)
	hintUntil = clock + 3 -- a breath before the first hint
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
		finish()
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
	card.words.Text = words(Ui.Hints[id])
	card.skip.gui.Visible = false
	card.bar.gui.Visible = false
	place(true)
	UiKit.pop(card.box, 1.08)
	hintUntil = clock + Ui.HintTime
	ctx.TouchControls.point(POINT[id])
end

local function onGame(kind: string, data: any)
	local me = UiKit.mySlot()
	if type(data) ~= "table" or not me then
		return
	end
	if kind == "Drop" and typeof(data.pos) == "Vector3" and (data.batteries or 0) > 0 then
		table.insert(bundles, { at = data.pos, born = clock })
		if #bundles > 6 then
			table.remove(bundles, 1)
		end
		return
	elseif step == 0 or data.late then
		return
	end
	local id = STEPS[step].id
	if
		(id == "fire" and kind == "TargetDown" and data.by == me)
		or (id == "fire" and kind == "Down" and data.by == me)
		or (id == "base" and kind == "TargetHit" and data.n == 100 + 3 - UiKit.teamOf(me))
	then
		effort = 9
	end
end

local function inHallway(at: Vector3): boolean
	for _, room in Layout.Rooms do
		if room.id == Missions.Launch.front then
			return at.X >= room.min.X and at.X <= room.max.X and at.Z >= room.min.Z and at.Z <= room.max.Z
		end
	end
	return false
end

-- One at a time, and only when it is of use this very second
local function hints(slot: any)
	local state = ctx.Pilot.state
	if clock < hintUntil or not state then
		return
	end
	local held, ready = ctx.Lock.slot, ctx.Lock.ready()
	local job = UiKit.job()
	local threat = ctx.Threat
	if threat.missile then
		-- the answer to what is on screen comes before everything else
		if UiKit.device() ~= "touch" or UiKit.canRoll() then
			Tutorial.hint("roll")
		end
	elseif threat.behind then
		Tutorial.hint("brake")
	elseif threat.fighting then
		-- no lesson about something else in a fight, but how to win it
		if held ~= 0 and (slot:GetAttribute("SpecialAmmo") or 0) > 0 then
			Tutorial.hint("missile")
		elseif ready ~= 0 and ready <= MatchConfig.Seats then
			Tutorial.hint("lock")
		end
	elseif job and job:GetAttribute("State") == "on" and not hinted.job then
		if not ctx.Feed.busy() then -- after the news that names it
			Tutorial.hint("job")
		end
	elseif held ~= 0 and (slot:GetAttribute("SpecialAmmo") or 0) > 0 then
		Tutorial.hint("missile")
	elseif ready ~= 0 and ready <= MatchConfig.Seats then
		Tutorial.hint("lock")
	elseif upSince and clock - upSince < 3 and inHallway(state.position) then
		Tutorial.hint("boost")
	else
		for _, bundle in bundles do
			if clock - bundle.born < Missions.Batteries.life - 3 and (bundle.at - state.position).Magnitude < Ui.BatteryNear then
				Tutorial.hint("battery")
				return
			end
		end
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
			ctx.TouchControls.point(nil)
		end
		-- wait for the real save: a returning player must never see this twice
		if not finished and not view.tutorialDone and view.status ~= "loading" and ctx.Pilot.alive() then
			show(1)
		elseif view.tutorialDone then
			finished = true
		end
		local slot = UiKit.slot(UiKit.mySlot())
		local up = slot ~= nil and slot:GetAttribute("Alive") == true
		upSince = if up then upSince or clock else nil
		if up and finished then
			hints(slot)
		end
		return
	end
	if not ctx.Pilot.alive() then
		return
	end
	stepTime += dt
	local id = STEPS[step].id
	if id == "steer" and ctx.Input.read().steer.Magnitude > 0.35 then
		effort += dt
	end
	local limit = Missions.Tutorial[step].time
	card.bar.set((step - 1 + math.clamp(if id == "steer" then effort / Ui.Tutorial.steer else stepTime / limit, 0, 1)) / #STEPS, true)
	if effort >= Ui.Tutorial.steer or stepTime > limit then
		advance()
	end
end

function Tutorial.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Tutorial", 8)
	local sheet = UiKit.card({ Name = "Card", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 88), Size = UDim2.fromOffset(420, 66), Visible = false }, screen.root, 12, 1)
	UiKit.stripes({ Position = UDim2.fromOffset(12, 12), Size = UDim2.new(0, 12, 1, -28) }, sheet.body, true)
	card = {
		box = sheet.holder,
		words = UiKit.text("", { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -128, 1, -10) }, sheet.body, "display", 29, C.paperInk),
		skip = UiKit.button({
			text = "SKIP",
			kind = "navy",
			size = 18,
			onClick = function()
				finish()
			end,
			props = { Name = "Skip", AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(78, 62) },
		}, sheet.body),
		bar = UiKit.bar({ AnchorPoint = V2(0, 1), Position = UDim2.new(0, 38, 1, -7), Size = UDim2.new(1, -132, 0, 6) }, sheet.body, C.brassUp, C.brass, true),
	}
	screen.show(false)
end

function Tutorial.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(onGame)
	RunService.RenderStepped:Connect(update)
end

return Tutorial
