--!strict
-- The first flight: two prompts of three words while Toy Raid runs (Ops.FirstFlight), then MISSILE at its beat and BOOST with step 2:
-- the button and its words come together (UiKit.give). Then one hint each, the first time a team job, LOCK, MISSILE, BOOST,
-- batteries, ROLL (a missile comes) and the air brake (somebody behind you) are any use. It never pauses or blocks the game. When it is over it sends TutorialDone, once.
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
local Bold = require(script.Parent.Parent.Bold)
local UiKit = require(script.Parent.Parent.UiKit)

local V2 = Vector2.new
local STEPS = Ui.Tutorial.steps
local TOP = 118
local Tutorial = {}

local ctx: any
local screen: UiKit.Screen
local card: { box: any, slab: Bold.Slab, words: any }
local step = 0 -- 0 = not running
local stepTime = 0
local effort = 0 -- seconds of doing the thing
local finished = false
local hintUntil = 0
local hinted: { [string]: boolean } = {}
local clock = 0
local placed, covered = false, false
local aside = 0 -- how far the line stands right of the middle, for the General's sake
local upSince: number? = nil
local gifts: { string } = {} -- buttons on their way, one at a time
local opStep, opStepAt = 0, 0
local bundles: { { at: Vector3, born: number } } = {} -- batteries that popped up lately

local POINT: { [string]: string } = { steer = "stick", fire = "fire", lock = "lock", missile = "special", boost = "boost", roll = "roll" }

local function words(entry: any): string
	return entry[UiKit.device()] or entry.mouse
end

local written: any = nil -- what the line says, for every kind of hands
local function write(entry: any)
	written = entry
	local text = if type(entry) == "string" then entry else words(entry)
	card.words.Text = text
	card.slab.gui.Size = UDim2.fromOffset(Bold.width(text, 34, "button") + 64, 60)
end

local function place(on: boolean)
	placed = on
	aside = 0
	card.box.Position = UDim2.new(0.5, 0, 0, TOP)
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
	write(def)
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
	if step > 0 or clock >= hintUntil then -- not over a prompt that has just come
		ctx.TouchControls.point(nil)
		place(false)
		hintUntil = clock + 3 -- a breath before the first hint
	end
	step = 0
	ctx.Hud.guide = nil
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

local function keyOf(id: string): string
	return "Hint" .. string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2)
end

-- One line, once ever per player
local NEEDS: { [string]: string } = { lock = "lock", missile = "special", boost = "boost" } -- no words about a button that is not there yet
function Tutorial.hint(id: string)
	local view = UiKit.profile
	local key = keyOf(id)
	if hinted[id] or step > 0 or not view or not Ui.Hints[id] or clock < hintUntil or (NEEDS[id] and not UiKit.has(NEEDS[id])) then
		return
	end
	hinted[id] = true
	if view.settings[key] then
		return
	end
	task.spawn(UiKit.action, "SetSetting", { key = key, value = true }, true)
	write(Ui.Hints[id])
	place(true)
	UiKit.pop(card.box, 1.08)
	hintUntil = clock + Ui.HintTime
	ctx.TouchControls.point(POINT[id])
end

-- The very first flight is Toy Raid with its own beats: the server says when
local BEAT_WORDS: { [string]: any } = { steer = STEPS[1], fire = STEPS[2] }

local function directed(): boolean
	local op = UiKit.get("Mode") == "Op" and UiKit.state:FindFirstChild("Op")
	return op and op:GetAttribute("First") == true
end

-- The button, what to do with it and a ring round it, all at once. That was its lesson: never again as a hint
local function gift(id: string)
	UiKit.give(NEEDS[id])
	hinted[id] = true
	task.spawn(UiKit.action, "SetSetting", { key = keyOf(id), value = true }, true)
	write(Ui.Hints[id])
	place(true)
	UiKit.pop(card.box, 1.08)
	UiKit.sound("Notice")
	hintUntil = clock + Ui.Tutorial.beat
	ctx.TouchControls.point(POINT[id])
	if id == "missile" then
		task.delay(Ui.Tutorial.beat, finish)
	end
end

local function promise(id: string)
	if not hinted[id] and not table.find(gifts, id) then
		table.insert(gifts, id)
	end
end

local function handOut()
	local T = Ui.Tutorial
	if directed() then
		local n = UiKit.state.Op:GetAttribute("Step") or 1
		if n ~= opStep then
			opStep, opStepAt = n, clock
		end
		if n >= T.boostStep and clock - opStepAt >= T.boostAfter then
			promise("boost")
		end
		if n >= T.missileStep then
			promise("missile")
		end
	end
	if gifts[1] and clock >= hintUntil and ctx.Pilot.alive() then
		gift(table.remove(gifts, 1) :: string)
	end
end

-- A prompt that comes under the film waits for the gauges
local waitingBeat: any = nil
local function beat(data: any)
	if data.id == "missile" or data.id == "boost" then
		promise(data.id)
		return
	end
	local text = if BEAT_WORDS[data.id] then BEAT_WORDS[data.id] else data.text
	if text ~= nil and text ~= "" then
		write(text)
		place(true)
		UiKit.pop(card.box, 1.08)
		UiKit.sound("Notice")
		hintUntil = clock + Ui.Tutorial.beat
		ctx.TouchControls.point(POINT[data.id])
	end
end

local function onGame(kind: string, data: any)
	local me = UiKit.mySlot()
	if type(data) ~= "table" or not me then
		return
	end
	if kind == "Op" and data.state == "beat" and directed() then
		if ctx.Hud.isVisible() then
			beat(data)
		else
			waitingBeat = data
		end
		return
	elseif kind == "OpResults" and not finished and UiKit.profile and not UiKit.profile.tutorialDone then
		finish()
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
		or (id == "fire" and kind == "TargetHit" and data.by == me)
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
	if waitingBeat then
		local data = waitingBeat
		waitingBeat = nil
		if directed() then
			beat(data)
		end
	end
	handOut()
	if placed then
		-- it stays there until it goes: no back and forth
		local over = ctx.Mission.edge() + 10 - (screen.width - card.slab.gui.Size.X.Offset) / 2
		if over > aside then
			aside = over
			card.box.Position = UDim2.new(0.5, aside, 0, TOP)
		end
	end
	if step == 0 then
		if placed and clock > hintUntil then
			place(false)
			ctx.TouchControls.point(nil)
		end
		-- wait for the real save: a returning player must never see this twice
		if not finished and not directed() and not view.tutorialDone and view.status ~= "loading" and ctx.Pilot.alive() then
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
	local limit = (STEPS[step] :: any).time
	if effort >= Ui.Tutorial.steer or stepTime > limit then
		advance()
	end
end

function Tutorial.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Tutorial", 8)
	local box = UiKit.group({ Name = "Card", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, TOP), Size = UDim2.fromOffset(500, 66), Visible = false }, screen.root)
	local slab = Bold.slab({ Name = "Prompt", AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(400, 60) }, box, Bold.ink, 13, 0.15)
	card = { box = box, slab = slab, words = Bold.words("", 34, { Name = "Words", Size = UDim2.fromScale(1, 1) }, slab.face, Bold.white, "Center", 0, "button") }
	screen.show(false)
end

function Tutorial.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(onGame)
	RunService.RenderStepped:Connect(update)
	ctx.Input.onKind(function()
		if placed and type(written) == "table" then
			write(written)
		end
	end)
end

return Tutorial
