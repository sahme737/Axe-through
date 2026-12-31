--!strict
-- What you see while flying. Two layers: "Marks" sits on the world (reticle, names, arrows), "Hud" inside the safe area
-- (bases, clock, team job, POWER, health). It reads MatchState and the drawn planes; it never decides anything.
--   Hud.lockTarget(): number?     the slot a held bottle rocket has locked, for Shots to send with `Special`
--   Hud.hit(slot, damage, total, streak)   your shot has landed: the mark and the running total. Called by Shots
--   Hud.guide: number?            a target the big marker points at instead of their base (the first flight)
--   Hud.visible(on)               Home and Results hide it
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Flight = require(Shared.Config.Flight)
local Layout = require(Shared.Layout)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local TargetRules = require(Shared.TargetRules)
local TrainPath = require(Shared.TrainPath)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)
local Icons = require(script.Parent.Parent.Icons)
local UiKit = require(script.Parent.Parent.UiKit)
local Warnings = require(script.Parent.Parent.Warnings)

local C, H = Ui.Color, Ui.Hud
local V2 = Vector2.new
local new, group, text = UiKit.new, UiKit.group, UiKit.text
local Hud = {}
Hud.guide = nil :: number?

local ctx: any
local hud: UiKit.Screen
local marks: UiKit.Screen
local shown = false

-- In a fight only the fight is on screen: job line, base marker and other names leave, and come back softly after it
local calm = 1 -- 0 = fighting
local calmAt = 0
local foughtAt = -9 -- a plane hit or taken down by you, or you hit by one
local fighting = false
function Hud.fighting(): boolean
	return fighting and shown
end
local function updateCalm(now: number)
	local dt = math.clamp(now - calmAt, 0, 0.1)
	calmAt = now
	fighting = (ctx.Threat.fighting == true or now - foughtAt < Combat.Threat.quiet) and ctx.Pilot.alive()
	calm = math.clamp(calm + (if fighting then -dt / Ui.Fight.hide else dt / Ui.Fight.back), 0, 1)
end
-- Shrinks something by `share`, without the bounce of UiKit.pop
local function shrink(gui: any, share: number)
	local s = gui:FindFirstChild("Calm") or new("UIScale", { Name = "Calm" }, gui)
	s.Scale = share
end

-- The two bases -------------------------------------------------------------------------------------------

type BaseBar = {
	box: any,
	plate: any,
	bar: UiKit.Bar,
	lost: any,
	flash: any,
	edge: any,
	name: any,
	fort: UiKit.Fort,
	pillow: any,
	share: number,
	hitAt: number,
	flashAt: number,
	mine: boolean?,
}
local bases: { BaseBar } = {}
local clockLabel: any
local clockPlate: any
local clockPaint: any
local double: any -- "HITS x2" in the last minute
local task_: { holder: any, label: any, stripe: any, bar: UiKit.Bar, number: any, row: any, pips: { any }, key: string }
local count: { box: any, letters: UiKit.Prize, last: number }

local GOLD_INK = C.onBrass
local PILLOW = C.lost
local BAR_W, FORT_W, CLOCK_W = 214, 74, 100
local BAR_AT = 52 -- the bar starts where the fort ends: its last quarter must not hide behind it

local function buildBase(top: any, team: number)
	local left = team == 1
	local colors = Ui.Team[team]
	local box = group({
		Name = if left then "RedBase" else "BlueBase",
		AnchorPoint = V2(if left then 1 else 0, 0),
		Position = UDim2.new(0.5, (if left then -1 else 1) * (CLOCK_W / 2 - 6), 0, 0),
		Size = UDim2.fromOffset(BAR_W, 64),
	}, top)
	local holder = group({ Position = UDim2.fromOffset(0, 13), Size = UDim2.new(1, 0, 0, 34) }, box)
	UiKit.shadow(holder, 9, 0.7)
	local plate = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, holder)
	UiKit.corner(plate, 9)
	UiKit.gradient(plate, C.navyUp, C.navy)
	local edge = UiKit.stroke(plate, colors.up, 1.5, 0.3)
	-- the fort stands at the far end, the bar runs from it to the clock: what is left of the fort is what is left of the bar
	local bar = UiKit.bar({ Name = "Share", Position = UDim2.fromOffset(if left then BAR_AT else 12, 6), Size = UDim2.new(1, -BAR_AT - 12, 1, -12) }, plate, colors.up, colors.main)
	bar.gui.ClipsDescendants = true
	local fill = bar.gui:FindFirstChild("Fill")
	fill.AnchorPoint, fill.Position = V2(if left then 0 else 1, 0), UDim2.fromScale(if left then 0 else 1, 0)
	local lost = new("Frame", { Name = "Lost", AnchorPoint = fill.AnchorPoint, Position = fill.Position, Size = UDim2.fromScale(1, 1), BackgroundColor3 = PILLOW, ZIndex = 0 }, bar.gui)
	UiKit.corner(lost)
	for _, at in Missions.Base.stages do
		new("Frame", { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(if left then at else 1 - at, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 3 }, bar.gui)
	end
	local flash = new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 4 }, bar.gui)
	UiKit.corner(flash)
	local name = text("", { Position = UDim2.fromOffset(if left then BAR_AT + 10 else 12, 0), Size = UDim2.new(1, -BAR_AT - 22, 1, -2), ZIndex = 5 }, plate, "head", 17, C.light, if left then "Left" else "Right")
	UiKit.outline(name, 1.75, C.ink, 0.25)
	local fort = UiKit.fort(team, {
		Name = "Fort",
		AnchorPoint = V2(0.5, 0.5),
		Position = UDim2.new(if left then 0 else 1, (if left then 1 else -1) * (FORT_W / 2 - 18), 0, 27),
		Size = UDim2.fromOffset(FORT_W, 62),
		ZIndex = 6,
	}, box, { yaw = if left then 205 else 155, tilt = 12, margin = 1.02, fov = 18, ambient = Theme.View.marker })
	local pillow = UiKit.plate({ Name = "Pillows", AnchorPoint = V2(if left then 1 else 0, 0), Position = UDim2.new(if left then 1 else 0, if left then -12 else 12, 0, 50), Size = UDim2.fromOffset(104, 24), Visible = false }, box, 7, 0.08, 0)
	UiKit.view({ Position = UDim2.fromOffset(4, 1), Size = UDim2.fromOffset(28, 22) }, UiKit.toy("cushion"), { yaw = 205, tilt = 24, margin = 1 }, pillow.body)
	text("PILLOWS", { Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -40, 1, -1) }, pillow.body, "head", 15, PILLOW, "Center")
	bases[team] = {
		box = box,
		plate = holder,
		bar = bar,
		lost = lost,
		flash = flash,
		edge = edge,
		name = name,
		fort = fort,
		pillow = pillow.holder,
		share = -1,
		hitAt = 0,
		flashAt = -9,
	}
end

local score: any -- the two bases and the clock: not in a mission
local function buildScore(root: any)
	local top = group({ Name = "Score", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(CLOCK_W + 2 * BAR_W, 112) }, root)
	score = top
	buildBase(top, 1)
	buildBase(top, 2)
	local clock = UiKit.plate({ Name = "Clock", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(CLOCK_W, 54), ZIndex = 8 }, top, 11, 0, 0.8)
	clockPlate = clock.holder
	clockPaint = clock.body:FindFirstChildOfClass("UIGradient")
	clockLabel = text("4:30", { Size = UDim2.new(1, 0, 1, -2) }, clock.body, "number", 34, C.light, "Center")
	double = new("Frame", { Name = "Double", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54), Size = UDim2.fromOffset(78, 22), BackgroundColor3 = C.navy, Visible = false, ZIndex = 9 }, top)
	UiKit.corner(double, 7)
	UiKit.stroke(double, C.brass, 1.5, 0.1)
	text("HITS x2", { Size = UDim2.new(1, 0, 1, -1) }, double, "head", 16, C.brassUp, "Center")

	-- one line under the bars: the team job, or how long until the start
	local tag = UiKit.plate({ Name = "JobLine", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80), Size = UDim2.fromOffset(330, 36), Visible = false, ZIndex = -3 }, top, 9, 0.06, 0.5)
	local bar = UiKit.bar({ AnchorPoint = V2(0, 1), Position = UDim2.new(0, 14, 1, -4), Size = UDim2.new(1, -28, 0, 4) }, tag.body, C.brassUp, C.brass)
	task_ = {
		holder = tag.holder,
		stripe = new("Frame", { Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = C.brass }, tag.body),
		label = text("", { Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -68, 1, -3) }, tag.body, "head", 19, C.light, "Center"),
		number = text("", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 44, 1, -3) }, tag.body, "number", 21, C.brassUp, "Right"),
		bar = bar,
		row = group({ Name = "Pips", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -58, 0, 0), Size = UDim2.new(0, 122, 1, -3), Visible = false }, tag.body),
		pips = {},
		key = "",
	}
	for i = 1, Ui.Job.pips do
		local pip = new("Frame", { AnchorPoint = V2(0, 0.5), Size = UDim2.fromOffset(11, 13), BackgroundColor3 = C.ink }, task_.row)
		UiKit.corner(pip, 3)
		UiKit.stroke(pip, C.light, 1, 0.7)
		task_.pips[i] = pip
	end

	-- the last ten seconds
	local ten = group({ Name = "Count", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 88), Size = UDim2.fromOffset(300, 80), Visible = false }, root)
	count = { box = ten, letters = UiKit.prize("", 64, { Size = UDim2.new(1, 0, 0, 76) }, ten), last = -1 }
end

-- Team jobs. All of it is quiet while MatchState.Job says there is none.

local function carrier(job: any, team: number): number
	return job:GetAttribute("Carrier" .. team) or 0
end

-- Something you hold, and whether it goes to them instead of home
local function carrying(): (boolean, boolean)
	local job, def = UiKit.job()
	local me = UiKit.mySlot()
	local held = job ~= nil and def.shape == "carry" and me ~= nil and (carrier(job, 1) == me or carrier(job, 2) == me)
	return held, held and job:GetAttribute("Kind") == "train"
end

-- Who has it: a friend first, then one of them; 0 when nobody does
local function holder(job: any, team: number): number
	local one, two = carrier(job, 1), carrier(job, 2)
	if one ~= 0 and UiKit.teamOf(one) == team then
		return one
	elseif two ~= 0 and UiKit.teamOf(two) == team then
		return two
	end
	return if one ~= 0 then one else two
end

-- The line under the bars, its number and how full its bar is
local function taskText(now: number): (string?, string, number?, Color3)
	if UiKit.get("Phase") == "Warmup" then
		return "Get ready", tostring(math.max(1, math.ceil((UiKit.get("EndsAt") or now) - now))), nil, C.brass
	end
	local job, def = UiKit.job()
	if not job then
		return nil, "", nil, C.brass
	end
	local team = UiKit.teamOf(UiKit.mySlot())
	local owner = job:GetAttribute("Owner") or 0
	local ours = owner == 0 or owner == team or not def.theirs
	local line = if ours then def.ours else def.theirs
	local color = if owner == 0 then C.brass else UiKit.teamColors(owner).main
	if def.shape == "carry" then
		local kind, by = job:GetAttribute("Kind"), holder(job, team)
		local mine, throw = carrying()
		if mine then
			line = if throw then Ui.Job.throw else Ui.Job.home
		elseif by ~= 0 then
			local friend = UiKit.teamOf(by) == team
			line = if friend then Ui.Job.guard elseif kind == "plan" then Ui.Job.thief else Ui.Job.stop
			color = UiKit.teamColors(UiKit.teamOf(by)).main
		elseif kind == "jar" and job:GetAttribute("At1") then
			line = Ui.Job.pilot
		end
	end
	if job:GetAttribute("State") == "coming" then
		return line, tostring(math.max(1, math.ceil((job:GetAttribute("StartsAt") or now) - now))), nil, color
	end
	return line, tostring(math.max(0, math.ceil((job:GetAttribute("EndsAt") or now) - now))), if def.health then job:GetAttribute("Share") else nil, color
end

-- Boats: four each, yours on the left. Toaster: the slices that have landed. Nothing for the other jobs
local function updatePips()
	local job = UiKit.job()
	local kind = job and job:GetAttribute("Kind")
	local on = job ~= nil and job:GetAttribute("State") == "on" and (kind == "boats" or kind == "toaster")
	task_.row.Visible = on
	-- the words sit left of the pips, else in the middle
	task_.label.Size = UDim2.new(1, if on then -200 else -68, 1, -3)
	if not on then
		task_.key = ""
		return
	end
	local team = UiKit.teamOf(UiKit.mySlot())
	local left = if kind == "toaster" then job:GetAttribute("Owner") elseif team == 2 then 2 else 1
	local score = { job:GetAttribute("Red") or 0, job:GetAttribute("Blue") or 0 }
	local key = `{kind}{left}{score[1]}:{score[2]}`
	if key == task_.key then
		return
	end
	local fresh = task_.key == ""
	task_.key = key
	local half = Ui.Job.pips // 2
	for i, pip in task_.pips do
		local side = if kind == "boats" and i > half then 3 - left else left
		local lit = (if kind == "boats" then (i - 1) % half + 1 else i) <= (score[side] or 0)
		local color = if not lit then C.ink elseif kind == "toaster" then Ui.Job.slice else UiKit.teamColors(side).up
		if lit and not fresh and pip.BackgroundColor3 ~= color then
			UiKit.pop(pip, 1.9)
		end
		pip.BackgroundColor3 = color
		pip.Position = UDim2.new(0, (i - 1) * 14 + (if kind == "boats" and i > half then 10 else 0), 0.5, 0)
	end
end

-- The last ten seconds, big and in the middle
local function updateCount(left: number, on: boolean)
	local whole = math.ceil(left)
	local show = on and whole <= 10 and whole > 0 and not ctx.Feed.busy()
	count.box.Visible = show
	if not show then
		count.last = -1
		return
	end
	if whole ~= count.last then
		count.last = whole
		local late = whole <= 3
		count.letters.set(tostring(whole), if late then C.late else C.brassUp, if late then Ui.Team[1].main else C.brass, if hud.height < 600 then 56 else 68)
		UiKit.pop(count.letters.gui, 1.45)
	end
end

local function updateBase(team: number, now: number)
	local b = bases[team]
	local share = UiKit.base(team)
	local slot = UiKit.mySlot()
	local mine = UiKit.teamOf(slot) == team
	local name = if slot == nil then "BASE" elseif mine then "OUR BASE" else "THEIR BASE"
	b.mine = mine
	if b.name.Text ~= name then
		b.name.Text = name
	end
	if share ~= b.share then
		local first = b.share < 0
		b.bar.set(share, true)
		if share < b.share and not first then
			UiKit.tween(b.lost, Ui.Time.drain, { Size = UDim2.fromScale(share, 1) }, "Quad", "In")
		else
			UiKit.tween(b.lost, 0.01, { Size = UDim2.fromScale(share, 1) })
		end
		b.share = share
		b.fort.share(share)
	end
	-- hit: a white flash along the bar and a knock on the fort
	local hitAt = UiKit.get("BaseHitAt" .. team) or 0
	if hitAt ~= b.hitAt then
		local fresh = b.hitAt ~= 0 or now - hitAt < 1
		b.hitAt = hitAt
		if fresh and hitAt > 0 then
			b.flashAt = now
			UiKit.pop(b.fort.gui, 1.16)
		end
	end
	local age = now - b.flashAt
	b.flash.BackgroundTransparency = if age < H.flash then 0.25 + 0.75 * age / H.flash else 1
	local swing = if age < H.flash and not ctx.Settings.get("ReduceShake") then math.sin(age * 60) * 3 * (1 - age / H.flash) else 0
	b.plate.Position = UDim2.fromOffset(swing, 13)

	local soft = UiKit.get("Pillows") == team
	if soft ~= b.pillow.Visible then
		b.pillow.Visible = soft
		if soft then
			UiKit.pop(b.pillow, 1.4)
		end
	end
	local breaking = share <= H.breaking
	local colors = UiKit.teamColors(team)
	b.edge.Color = if breaking then C.warn elseif soft then PILLOW else colors.up
	b.edge.Thickness = if breaking then 3 + math.sin(now * 5) elseif soft then 3 else 1.5
	b.edge.Transparency = if breaking or soft then 0 else 0.3
end

local lastTick = -1
local function updateScore(now: number)
	local battle = not ctx.Mission.on()
	score.Visible = battle
	if not battle then
		count.box.Visible = false
		return
	end
	updateBase(1, now)
	updateBase(2, now)
	local phase = UiKit.get("Phase")
	local left = (UiKit.get("EndsAt") or now) - now
	local clock = UiKit.clock(left)
	if clockLabel.Text ~= clock then
		clockLabel.Text = clock
	end
	local last = phase == "Finale"
	clockLabel.TextColor3 = if last then C.onBrass else C.light
	clockPaint.Color = if last then ColorSequence.new(C.brassUp, C.brass) else ColorSequence.new(C.navyUp, C.navy)
	if last ~= double.Visible then
		double.Visible = last
		UiKit.pop(double, 1.5)
	end
	local whole = math.ceil(left)
	if last and whole ~= lastTick and whole <= 10 and whole > 0 then
		UiKit.pop(clockPlate, 1.12)
	end
	lastTick = whole
	updateCount(left, last)

	local line, number, share, color = taskText(now)
	-- one thing at a time under the bars
	task_.holder.Visible = line ~= nil and calm > 0.02 and not count.box.Visible and not ctx.Feed.busy()
	task_.holder.Position = UDim2.new(0.5, 0, 0, 40 + 40 * calm) -- slides away behind the bars
	if line then
		if task_.label.Text ~= line then
			task_.label.Text = line
			UiKit.pop(task_.holder, 1.12)
		end
		task_.number.Text = number
		task_.stripe.BackgroundColor3 = color
		task_.bar.gui.Visible = share ~= nil
		task_.bar.set(share or 0, true)
		updatePips()
	end
end

-- Own plane ---------------------------------------------------------------------------------------------------

local healthBar: UiKit.Bar
local boostBar: UiKit.Bar
local healthLabel: any
local lost: any -- what the last hits took, running out
local shownShare = 1
local gauge: any
local power: { tile: any, number: any, cells: { { gui: any, paint: any } }, level: number, into: number }
local specialBox: any
local speedBox: { box: any, bar: any, notch: any, key: any }
local specialView: UiKit.View?
local specialName: any
local specialKey: any
local pips: { any } = {}
local shownSpecial = "none"
local glow: { any } = {}
local down: { card: any, dealt: any, by: any, mark: any, time: any, ring: any }
local GAUGE_W = 268

local function buildOwn(root: any)
	gauge = group({ Name = "Gauges", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(GAUGE_W, 64) }, root)
	local plate = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, gauge, 11, 0.14, 0.6)
	-- POWER: a brass switch plate with the number on it
	local tile = group({ Name = "Power", Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(58, 52) }, plate.body)
	local face = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, tile)
	UiKit.corner(face, 8)
	UiKit.gradient(face, C.brassUp, C.brass)
	UiKit.stroke(face, C.brassDown, 1.5, 0.1)
	text("POWER", { Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 17) }, face, "head", 14, GOLD_INK, "Center")
	local number = text("1", { Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 38) }, face, "display", 34, GOLD_INK, "Center")

	local wide = GAUGE_W - 72 - 10
	healthBar = UiKit.bar({ Name = "Health", Position = UDim2.fromOffset(72, 7), Size = UDim2.fromOffset(wide, 21) }, plate.body, C.goodUp, C.good)
	lost = new("Frame", { Name = "Lost", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.lost, ZIndex = 0 }, healthBar.gui)
	UiKit.corner(lost)
	healthLabel = text("100", { Size = UDim2.new(1, 0, 1, -1), ZIndex = 5 }, healthBar.gui, "number", 18, C.light, "Center")
	UiKit.outline(healthLabel, 1.75, C.ink, 0.2)
	-- ten batteries to the next POWER, each with its little cap
	local per = Missions.Batteries.perPower
	local cells: { { gui: any, paint: any } } = {}
	local step = wide / per
	for i = 1, per do
		local cell = new("Frame", { Name = "Battery" .. i, Position = UDim2.fromOffset(72 + (i - 1) * step, 34), Size = UDim2.fromOffset(step - 5, 12), BackgroundColor3 = Color3.new(1, 1, 1) }, plate.body)
		UiKit.corner(cell, 3)
		UiKit.stroke(cell, C.navyLine, 1, 0.35)
		local cap = new("Frame", { Name = "Cap", AnchorPoint = V2(0, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(2, 6), BackgroundColor3 = C.navyLine }, cell)
		cells[i] = { gui = cell, paint = UiKit.gradient(cell, C.ink, C.ink) }
		cap:SetAttribute("Battery", i)
	end
	power = { tile = tile, number = number, cells = cells, level = 0, into = -1 }
	boostBar = UiKit.bar({ Name = "Boost", Position = UDim2.fromOffset(72, 51), Size = UDim2.fromOffset(wide, 7) }, plate.body, C.light, C.mute)

	-- keyboard and gamepad only; on touch it lives on the button
	local beside = GAUGE_W / 2 + 10
	specialBox = group({ Name = "Special", AnchorPoint = V2(0, 1), Position = UDim2.new(0.5, beside, 1, -8), Size = UDim2.fromOffset(176, 64) }, root)
	local box = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, specialBox, 11, 0.14, 0.6)
	local view = UiKit.view({ Name = "Model", Position = UDim2.fromOffset(4, 3), Size = UDim2.fromOffset(58, 58) }, nil, { yaw = 215, tilt = 16, margin = 1.04 }, box.body)
	specialView = view
	specialName = text("", { Position = UDim2.fromOffset(64, 7), Size = UDim2.new(1, -96, 0, 26) }, box.body, "head", 18)
	specialKey = UiKit.key("F", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -8, 0, 9), Size = UDim2.fromOffset(24, 24) }, box.body)
	local row = group({ Position = UDim2.fromOffset(64, 40), Size = UDim2.new(1, -70, 0, 12) }, box.body)
	UiKit.list(row, true, 5)
	for i = 1, 6 do
		local pip = new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(12, 10), BackgroundColor3 = C.brass, Visible = false }, row)
		UiKit.corner(pip, 3)
		pips[i] = pip
	end

	-- how fast you fly, and where the lever stands: on touch the lever is on screen already
	local left = group({ Name = "Speed", AnchorPoint = V2(1, 1), Position = UDim2.new(0.5, -beside, 1, -8), Size = UDim2.fromOffset(176, 64) }, root)
	local plate2 = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, left, 11, 0.14, 0.6)
	text("SPEED", { Position = UDim2.fromOffset(12, 7), Size = UDim2.fromOffset(60, 26) }, plate2.body, "head", 18)
	local track = UiKit.bar({ Position = UDim2.fromOffset(12, 41), Size = UDim2.new(1, -24, 0, 10) }, plate2.body, C.brassUp, C.brass)
	local notch = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 20), BackgroundColor3 = C.light, ZIndex = 6 }, new("Frame", { Name = "Notches", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 41), Size = UDim2.new(1, -24, 0, 10) }, plate2.body))
	UiKit.corner(notch, 3)
	UiKit.stroke(notch, C.ink, 1.25, 0.3)
	speedBox = {
		box = left,
		bar = track,
		notch = notch,
		key = UiKit.key("W  S", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -8, 0, 9), Size = UDim2.fromOffset(62, 24) }, plate2.body),
	}

	down = {} :: any
	local card = UiKit.plate({ Name = "Down", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -82), Size = UDim2.fromOffset(400, 98), Visible = false }, root, 12, 0.08, 1)
	down.card = card.holder
	UiKit.stripes({ Position = UDim2.fromOffset(16, 16), Size = UDim2.new(0, 14, 1, -32) }, card.body, true)
	text("SHOT DOWN BY", { Position = UDim2.fromOffset(46, 10), Size = UDim2.fromOffset(220, 20) }, card.body, "body", Ui.Text.tiny, C.mute)
	down.mark = UiKit.mark(1, 18, { Position = UDim2.fromOffset(47, 38) }, card.body)
	down.by = text("", { Position = UDim2.fromOffset(74, 29), Size = UDim2.fromOffset(222, 36), TextTruncate = Enum.TextTruncate.AtEnd }, card.body, "display", 28)
	down.dealt = text("", { Position = UDim2.fromOffset(46, 66), Size = UDim2.fromOffset(250, 22) }, card.body, "body", 16, C.brassUp)
	local dial = new("Frame", { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(74, 74), BackgroundColor3 = Color3.new(1, 1, 1) }, card.body)
	UiKit.corner(dial)
	UiKit.gradient(dial, C.brassUp, C.brass)
	UiKit.stroke(dial, C.brassDown, 3)
	down.ring = dial
	down.time = text("3", { Size = UDim2.new(1, 0, 1, -3) }, dial, "display", 44, C.paperInk, "Center")
end

local function buildGlow(root: any)
	-- thin red edges when badly hurt: they breathe slowly, never flash
	local w = Ui.Hud.hurt.edge
	for i, spec in { { 0, 0, w, 1, 0 }, { 1 - w, 0, w, 1, 180 }, { 0, 0, 1, w, 90 }, { 0, 1 - w, 1, w, 270 } } do
		local edge = new("Frame", {
			Name = "Hurt",
			Position = UDim2.fromScale(spec[1], spec[2]),
			Size = UDim2.fromScale(spec[3], spec[4]),
			BackgroundColor3 = Ui.Team[1].main,
			Visible = false,
			ZIndex = -5,
		}, root)
		UiKit.fade(edge, Ui.Hud.hurt.clear, 1, spec[5] :: number)
		glow[i] = edge
	end
end

local function updatePower(slot: any)
	local level, into = TargetRules.power(slot:GetAttribute("Batteries") or 0)
	level = slot:GetAttribute("Power") or level
	if level == power.level and into == power.into then
		return
	end
	local rose = power.level > 0 and level > power.level
	local more = into > power.into and power.into >= 0
	power.number.Text = tostring(level)
	for i, cell in power.cells do
		local lit = i <= into
		cell.paint.Color = if lit then ColorSequence.new(C.brassUp, C.brass) else ColorSequence.new(C.cellUp, C.cellDown)
		cell.gui.Cap.BackgroundColor3 = if lit then C.brass else C.navyLine
		if lit and more and i > power.into and not rose then
			UiKit.pop(cell.gui, 1.5)
		end
	end
	power.level, power.into = level, into
	if rose then
		UiKit.pop(power.tile, 1.55)
	end
end

local function updateOwn(now: number)
	local n = UiKit.mySlot()
	local slot = UiKit.slot(n)
	local pilot = ctx.Pilot
	local alive = slot ~= nil and slot:GetAttribute("Alive") == true
	gauge.Visible = alive
	local touch = UiKit.device() == "touch"
	gauge.Position = UDim2.new(0.5, 0, 1, if touch then -3 else -8) -- LOCK hangs just over its corner on a small phone
	specialBox.Visible = alive and not touch and UiKit.has("special")
	speedBox.box.Visible = alive and not touch and UiKit.has("speed")
	boostBar.gui.Visible = UiKit.has("boost")
	local hurt = false
	if slot and alive then
		local health, most = slot:GetAttribute("Health") or 0, slot:GetAttribute("MaxHealth") or 100
		local share = health / math.max(most, 1)
		hurt = share < Ui.Hud.hurt.share
		local label = tostring(math.ceil(health))
		if healthLabel.Text ~= label then
			local fresh = healthLabel.Text == ""
			healthLabel.Text = label
			if share < shownShare and not fresh then
				healthBar.set(share, true)
				UiKit.tween(lost, Ui.Time.drain, { Size = UDim2.fromScale(share, 1) }, "Quad", "In")
				UiKit.pop(gauge, 1.12)
			else
				healthBar.set(share, fresh)
				UiKit.tween(lost, 0.01, { Size = UDim2.fromScale(share, 1) })
			end
			shownShare = share
			healthBar.color(if hurt then C.hurtUp else C.goodUp, if hurt then Ui.Team[1].main else C.good)
			healthLabel.TextColor3 = if hurt then C.hurtText else C.light
		end
		updatePower(slot)
		if pilot.state then
			local heavy = carrying() and not Missions.JobRules.carrierBoost -- your arms are full: no boost
			boostBar.set(if heavy then 0 else pilot.state.boost, true)
			if not touch then
				local stats, H = pilot.stats(), Flight.Handling
				local slow, fast = stats.speed * H.slow, stats.boostSpeed
				local lever = ctx.Input.throttle()
				local want = stats.speed * (if lever < 0 then 1 + lever * (1 - H.slow) else 1 + lever * (H.fast - 1))
				speedBox.bar.set(math.clamp((pilot.state.speed - slow * 0.75) / (fast - slow * 0.75), 0, 1), true)
				speedBox.notch.Position = UDim2.fromScale(math.clamp((want - slow * 0.75) / (fast - slow * 0.75), 0, 1), 0.5)
				speedBox.key.Label.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).speed
			end
		end
	end
	local breath = Ui.Hud.hurt.breath * (0.5 + 0.5 * math.sin(now * 2 * math.pi / Ui.Hud.hurt.seconds))
	for _, edge in glow do
		edge.Visible = hurt
		edge.BackgroundTransparency = breath
	end

	if slot and not touch then
		local special, ammo = slot:GetAttribute("Special") or "", slot:GetAttribute("SpecialAmmo") or 0
		if special ~= shownSpecial then
			shownSpecial = special
			local def = Ui.Special[special]
			specialName.Text = if def then def.short else "LOADING"
			specialName.TextColor3 = if def then C.light else C.mute
			if specialView then
				specialView.set(if def then UiKit.pickup(special) else nil)
			end
			if def then
				UiKit.pop(specialBox, 1.12)
			end
		end
		for i, pip in pips do
			pip.Visible = i <= ammo
		end
		specialKey.Visible = special ~= ""
		specialKey.Label.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).special
	end

	local waiting = slot ~= nil and not alive and (slot:GetAttribute("RespawnAt") or 0) > now and UiKit.get("Phase") ~= "Results"
	down.card.Visible = waiting
	if slot and waiting then
		local left = math.ceil(slot:GetAttribute("RespawnAt") - now)
		if down.time.Text ~= tostring(left) then
			down.time.Text = tostring(left)
			UiKit.pop(down.ring, 1.1)
		end
	end
end

-- Marks on the world ---------------------------------------------------------------------------------------------

local reticle: any
local reticleRing: any
local hitMark: any
local hitUntil, downUntil = 0, 0
local gone: { [number]: number } = {} -- slot -> when it went down
local hitSlot, hitAt = 0, -9 -- who you are hitting, and since when not any more
local lead: any
local bracket: any
local lockLabel: any
local target: { box: any, name: any, bar: UiKit.Bar }
type NameTag = { box: any, mark: any, label: any, bot: any, wing: any, slot: number }
local names: { NameTag } = {}
type Pointer = { box: any, plate: any, arrow: any, mark: any, label: any, fort: UiKit.Fort?, color: Color3? }
local pointers: { [string]: Pointer } = {}
type Arc = { box: any, bars: { any }, from: Vector3, born: number }
local arcs: { Arc } = {}
-- one running total for each plane you are hitting
type Tally = { label: any, slot: number, pos: Vector3, born: number }
local tallies: { Tally } = {}
local lockSlot, lockSince, lockSeen = 0, 0, 0

local function buildMarks(root: any)
	reticle = group({ Name = "Reticle", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(46, 46) }, root)
	local ring = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, reticle)
	UiKit.corner(ring)
	reticleRing = UiKit.stroke(ring, C.light, 2, 0.15)
	local dot = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = C.light }, reticle)
	UiKit.corner(dot)
	UiKit.stroke(dot, C.ink, 1, 0.4)
	hitMark = group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(46, 46), Visible = false }, reticle)
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local bar = new("Frame", {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * 21, 0.5, math.sin(a) * 21),
			Size = UDim2.fromOffset(15, 4),
			Rotation = 45 + i * 90,
			BackgroundColor3 = C.light,
		}, hitMark)
		UiKit.corner(bar)
		UiKit.stroke(bar, C.ink, 1, 0.4)
	end

	lead = group({ Name = "Lead", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(18, 18), Visible = false }, root)
	local core = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = C.brassUp }, lead)
	UiKit.corner(core, 2)
	UiKit.stroke(core, C.ink, 2, 0.2)

	bracket = group({ Name = "Lock", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(74, 74), Visible = false }, root)
	for i = 0, 3 do
		local corner = group({ Size = UDim2.fromScale(1, 1), Rotation = i * 90 }, bracket)
		new("Frame", { Size = UDim2.fromOffset(20, 4), BackgroundColor3 = C.warn }, corner)
		new("Frame", { Size = UDim2.fromOffset(4, 20), BackgroundColor3 = C.warn }, corner)
	end

	lockLabel = text("LOCKED", { Name = "LockLabel", AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(150, 22), Visible = false }, root, "display", 19, C.brassUp, "Center")
	UiKit.outline(lockLabel, 2)

	local box = group({ Name = "Target", AnchorPoint = V2(0.5, 1), Size = UDim2.fromOffset(120, 30), Visible = false }, root)
	target = {
		box = box,
		name = text("", { Size = UDim2.new(1, 0, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd }, box, "body", 15, C.light, "Center"),
		bar = UiKit.bar({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(92, 11) }, box, C.goodUp, C.good),
	}
	UiKit.outline(target.name)

	for i = 1, 11 do
		local tag = group({ Name = "Name", AnchorPoint = V2(0.5, 1), Size = UDim2.fromOffset(220, 20), Visible = false, ZIndex = -2 }, root)
		UiKit.list(tag, true, 5, "Center", "Center")
		local mark = UiKit.mark(1, 11, { LayoutOrder = 1 }, tag)
		local label = text("", { LayoutOrder = 2, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X }, tag, "body", 14)
		UiKit.outline(label)
		-- bots are always labelled: we never pretend one is a person
		local bot = new("Frame", { LayoutOrder = 3, Size = UDim2.fromOffset(32, 18), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25 }, tag)
		UiKit.corner(bot, 4)
		text("BOT", { Size = UDim2.fromScale(1, 1) }, bot, "head", 14, C.mute, "Center")
		local wing = new("Frame", { LayoutOrder = 0, Size = UDim2.fromOffset(44, 18), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false }, tag)
		UiKit.corner(wing, 5)
		UiKit.gradient(wing, C.brassUp, C.brass)
		UiKit.stroke(wing, C.ink, 1.25, 0.4)
		text("WING", { Size = UDim2.new(1, 0, 1, -1) }, wing, "head", 14, GOLD_INK, "Center")
		names[i] = { box = tag, mark = mark, label = label, bot = bot, wing = wing, slot = 0 }
	end

	for i = 1, 4 do
		local arc = group({ Name = "Hit", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300), Visible = false }, root)
		local bars: { any } = {}
		for k = -3, 3 do
			local a = math.rad(k * 7 - 90)
			local bar = new("Frame", {
				AnchorPoint = V2(0.5, 0.5),
				Position = UDim2.new(0.5, math.cos(a) * 146, 0.5, math.sin(a) * 146),
				Size = UDim2.fromOffset(20, 13 - math.abs(k) * 3),
				Rotation = k * 7,
				BackgroundColor3 = Ui.Team[1].up,
			}, arc)
			UiKit.corner(bar, 3)
			table.insert(bars, bar)
		end
		arcs[i] = { box = arc, bars = bars, from = Vector3.zero, born = -9 }
	end
	for i = 1, 4 do
		local label = text("", { Name = "Damage", AnchorPoint = V2(0, 0.5), Size = UDim2.fromOffset(90, 40), Visible = false }, root, "display", 24, C.light)
		UiKit.outline(label, 2.5, C.ink, 0.1)
		tallies[i] = { label = label, slot = 0, pos = Vector3.zero, born = -9 }
	end
end

local function pointer(key: string): Pointer
	local found = pointers[key]
	if found then
		return found
	end
	local box = group({ Name = "Pointer", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(96, 60), Visible = false }, marks.root)
	local plate = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = C.ink, BackgroundTransparency = 0.35 }, box)
	UiKit.corner(plate)
	local mark = UiKit.mark(0, 16, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, plate)
	local arrow = group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(62, 62) }, box)
	UiKit.chevron(20, C.light, { Name = "Head", AnchorPoint = V2(1, 0.5), Position = UDim2.fromScale(1, 0.5) }, arrow)
	local label = text("", { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 20), Size = UDim2.fromOffset(142, 18) }, box, "body", 14, C.light, "Center")
	UiKit.outline(label)
	local made: Pointer = { box = box, plate = plate, arrow = arrow, mark = mark, label = label }
	pointers[key] = made
	return made
end

-- The one marker: a brass-rimmed disc with the real thing in it, twice the size of any other
local BIG = "goal"
local big: { icon: string, view: UiKit.View, edge: any }
-- In a doorway the disc stands on top of a brass frame, and frames run into the opening: fly through here
local gate: { box: any, rings: { { gui: any, line: any } }, color: Color3? }
local through = 0 -- half the frame's height in units while the marker stands in a doorway
local function bigPointer()
	local p = pointer(BIG)
	p.box.ZIndex = 3
	p.plate.Size = UDim2.fromOffset(58, 58)
	p.plate.BackgroundTransparency = 0.08
	p.plate.BackgroundColor3 = C.navy
	local edge = UiKit.stroke(p.plate, C.brass, 3, 0)
	p.arrow.Size = UDim2.fromOffset(104, 104)
	p.arrow.Head.Size = UDim2.fromOffset(26, 26)
	p.label.Position = UDim2.new(0.5, 0, 0.5, 32)
	p.label.Size = UDim2.fromOffset(142, 22)
	p.label.TextSize = 19
	p.label.FontFace = UiKit.font("head")
	local frame = group({ Name = "Gate", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(60, 80), Visible = false, ZIndex = 2 }, marks.root)
	gate = { box = frame, rings = {}, color = nil }
	for i = 1, 3 do
		local ring = new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, frame)
		UiKit.corner(ring, 10)
		gate.rings[i] = { gui = ring, line = UiKit.stroke(ring, C.brassUp, if i == 1 then 5 else 3, 0) }
	end
	big = { icon = "", edge = edge, view = UiKit.view({ Name = "Icon", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(52, 48) }, nil, { yaw = 205, tilt = 14, margin = 1, fov = 20, ambient = Theme.View.marker }, p.plate) }
end

local MODEL: { [string]: string } = { jar = "jamjar", boats = "duck" }
local function setIcon(icon: string)
	if big.icon == icon then
		return
	end
	big.icon = icon
	local kind, team = string.match(icon, "^(%a+)(%d)$")
	local model: any = if kind == nil then Icons.plain(Icons.model(icon)) elseif kind == "train" then UiKit.pickup("firework") else UiKit.toy(MODEL[kind :: string] or kind :: string, { team = tonumber(team), detail = false })
	big.view.set(model)
	local mark = pointers[BIG].mark
	mark.Visible = model == nil
end

local used: { [string]: boolean } = {}
-- Where a world point lands, in pixels from the corner of the safe area: marks.root begins there
local function spot(from: CFrame, wide: number, at: Vector3): (number, number, boolean)
	local x, y, front = UiKit.project(from, wide, marks.glass, at)
	return x - marks.inset.X, y - marks.inset.Y, front
end

-- `size`: the safe area in pixels. Everything that keeps off edges and thumbs measures from it
local cam: CFrame, fov: number, size: Vector2, scale: number = CFrame.new(), 70, V2(1280, 720), 1

-- Points at a world position: a tag on it when it is on screen, an arrow at the edge when not
local function point(key: string, at: Vector3, team: number, label: string, color: Color3, onlyOff: boolean?)
	local x, y, front = spot(cam, fov, at)
	local w, h = size.X, size.Y
	local inset = H.arrowInset * scale
	local on = front and x > inset and x < w - inset and y > inset and y < h - inset
	if on and onlyOff then
		return
	end
	local p = pointer(key)
	used[key] = true
	p.box.Visible = true
	if not on then
		-- left stays left behind the camera too (UiKit.project keeps the side), and "behind" always points down
		local dx: number = x - w / 2
		local dy: number = if front then y - h / 2 else math.abs(y - h / 2)
		if math.abs(dx) < 1 and math.abs(dy) < 1 then
			dy = 1
		end
		-- keep out of the bars at the top and off the thumbs at the bottom
		local touch = UiKit.device() == "touch"
		local hx, hTop = w / 2 - inset, h / 2 - math.max(inset, (if key == BIG then 200 else 150) * scale)
		local hBottom = math.max(h / 2 - (if touch then 250 * scale else inset * 1.9), 8)
		local k = math.min(hx / math.max(math.abs(dx), 0.01), (if dy < 0 then hTop else hBottom) / math.max(math.abs(dy), 0.01))
		x, y = w / 2 + dx * k, h / 2 + dy * k - (if touch then 24 * scale else 0)
		if math.abs(dx) > math.abs(dy) * 0.5 then -- off to a side: at that side, not in front of the aim
			x = if dx < 0 then inset else w - inset
		end
		if touch then -- beside ROLL and above the thumbs, never under them
			x, y = math.min(x, w - H.thumbs.X * scale), math.min(y, h - H.thumbs.Y * scale)
		end
		p.arrow.Rotation = math.deg(math.atan2(dy, dx))
	end
	local left: number, top: number = x :: number, y :: number
	local above = false
	if on and key == BIG then -- a pin that stands above the thing, so the aim stays free
		if through > 0 and top - (58 + through) * scale < 190 * scale then -- a doorway high up: beside its frame
			left += (gate.box.Size.X.Offset / 2 + 48) * scale * (if left > w * 0.6 then -1 else 1)
		elseif through == 0 and top < H.pinTop * scale then -- no room under the news: beside it, on the side away from the thumbs
			local side = if left > w * 0.6 then -1 else 1
			left += 96 * scale * side
			top = math.max(top, 190 * scale)
			p.arrow.Rotation = if side > 0 then 180 else 0
		else
			top -= (58 + through) * scale
			p.arrow.Rotation = 90
			above = true
		end
	end
	if UiKit.device() == "touch" then -- never on the stick, the lever or the buttons
		if on and key == BIG then
			left = math.min(left, w - H.thumbs.X * scale)
		end
		if left < H.thumbLeft * scale or left > w - H.thumbs.X * scale then
			top = math.min(top, h - H.thumbs.Y * scale)
		end
	end
	if key == BIG then
		p.label.Position = UDim2.new(0.5, 0, 0.5, if above then -56 else 32)
	end
	p.arrow.Visible = not on or (key == BIG and through == 0) -- the frame says it better
	p.box.Position = UDim2.fromOffset(left / scale, top / scale)
	p.label.Text = label
	if p.color ~= color then
		p.color = color
		UiKit.paintChevron(p.arrow.Head, color)
	end
	if key ~= BIG and p.mark:GetAttribute("Team") ~= team then
		p.mark:SetAttribute("Team", team)
		UiKit.setMark(p.mark, team)
	end
end

local function meters(studs: number): string
	return `{math.max(1, math.floor(studs / 40 + 0.5))} m`
end

-- Where to go first, and whether that is an opening ahead (when you are in it: a spot behind it). nil when the goal is in
-- sight. `n`: the goal's target number
local function doorway(n: number?, at: Vector3): (Vector3?, boolean)
	local ask = ctx.Things and ctx.Things.way
	local way: any = if ask and n then ask(n) else nil
	if typeof(way) == "CFrame" then
		way = way.Position
	end
	if typeof(way) ~= "Vector3" or (way - at).Magnitude < 40 then
		return nil, false
	end
	for _, door in Layout.Openings do
		local off = way - door.position
		if math.abs(off.X) <= door.size.X / 2 + 12 and math.abs(off.Y) <= door.size.Y / 2 + 12 and math.abs(off.Z) <= door.size.Z / 2 + 12 then
			return way, true
		end
	end
	return way, false
end

local function drawGate(at: Vector3, color: Color3)
	local x, y, front = spot(cam, fov, at)
	local inset = H.arrowInset * scale
	if not front or x < inset or x > size.X - inset or y < inset or y > size.Y - inset then
		return -- the arrow at the edge says it
	end
	local depth = math.max((at - cam.Position):Dot(cam.LookVector), 1)
	local unit = marks.glass.Y / (2 * depth * math.tan(math.rad(fov / 2))) / scale -- units on screen per stud there
	local wide = math.clamp(H.gate.X * unit, H.gateSmall, H.gateLarge)
	local tall = wide * H.gate.Y / H.gate.X
	through = tall / 2 - 18
	gate.box.Visible = true
	gate.box.Position = UDim2.fromOffset(x / scale, y / scale)
	gate.box.Size = UDim2.fromOffset(wide, tall)
	local calm = ctx.Settings.get("ReduceShake")
	for i, ring in gate.rings do
		-- the outer frame stands still; the others shrink into the doorway one after the other
		local k = if i == 1 then 0 elseif calm then (i - 1) / 3 else (UiKit.now() * 0.9 + i / 2) % 1
		ring.gui.Size = UDim2.fromScale(1 - k * 0.75, 1 - k * 0.75)
		ring.line.Transparency = if i == 1 then 0.05 else 0.15 + k * 0.7
		if gate.color ~= color then
			ring.line.Color = color
		end
	end
	gate.color = color
end

local function bigPoint(icon: string, at: Vector3, me: Vector3, word: string, color: Color3, n: number?)
	setIcon(icon)
	big.edge.Color = color
	local door, open = doorway(n, at)
	if door then
		if open then
			drawGate(door, color)
		end
		point(BIG, door, 0, Ui.Through, color)
		return
	end
	local far = meters((at - me).Magnitude)
	point(BIG, at, 0, if word == "" then far else `{word}  {far}`, color)
end

-- Where the job wants you, and what to do there. nil: nowhere yet
local function jobPlace(job: any, def: any, me: Vector3, team: number): (Vector3?, string, number?)
	local kind, owner = job:GetAttribute("Kind"), job:GetAttribute("Owner") or 0
	local on = job:GetAttribute("State") == "on"
	if def.shape == "attack" then
		if on and job:GetAttribute("Share") == 0 then
			return nil, "", nil -- it is gone; only the last slices are still in the air
		end
		local at = UiKit.pose(if kind == "bomber" then 201 else 202)
		return at or (if kind == "toaster" then TargetRules.spot(owner).toaster else UiKit.baseTop(owner)), if owner == team then "GUARD" elseif kind == "toaster" then "STOP" else "POP", if kind == "bomber" then 201 else 202
	elseif def.shape == "race" then
		local best: Vector3?, near, which = nil, math.huge, nil
		for n = 211, 217 do
			local up = not on or not ctx.Things or ctx.Things.up(n)
			local at = if up then UiKit.pose(n) else nil
			if at and (at - me).Magnitude < near then
				best, near, which = at, (at - me).Magnitude, n
			end
		end
		return best, "POP", which
	end
	local by = holder(job, team)
	local held = if by ~= 0 then UiKit.pose(by) else nil
	if held then
		return held, if UiKit.teamOf(by) == team then "GUARD" else "STOP", by
	end
	local hangs = job:GetAttribute("At" .. team) or job:GetAttribute("At1") or job:GetAttribute("At2")
	local home = TargetRules.spot(3 - team).plan
	if hangs then
		-- where it hangs from the start there is a target to find the way to; where it was dropped there is none
		local goal = if kind == "plan" and (hangs - home).Magnitude < 5 then 103 - team elseif kind == "jar" and (hangs - Layout.Jobs.hook).Magnitude < 5 then 203 else nil
		return hangs, "GRAB", goal
	elseif kind == "plan" then
		return home, "GRAB", 103 - team
	elseif kind == "train" then
		local train = UiKit.state:FindFirstChild("Train")
		if not on then
			return TrainPath.prize(0), "GRAB", nil -- where it comes out of the wall
		elseif not train or not train:GetAttribute("Active") or not train:GetAttribute("HasPrize") then
			return nil, "", nil -- somebody has fired it
		end
		return TrainPath.prize(math.max(0, UiKit.now() - (train:GetAttribute("StartedAt") or 0))), "GRAB", nil
	end
	return UiKit.pose(203), "SMASH", 203
end

local function pointAll(me: Vector3, myTeam: number, _now: number)
	table.clear(used)
	through = 0
	gate.box.Visible = false
	local mySlot = UiKit.mySlot()
	local mine = UiKit.slot(mySlot)
	local alive = mine ~= nil and mine:GetAttribute("Alive") == true

	-- one marker: the first thing to shoot in your first flight, else the job, else their base
	local guided = Hud.guide and UiKit.pose(Hud.guide)
	local job, def = UiKit.job()
	local stays = guided ~= nil -- in a fight the marker leaves, unless you carry something home or it is your first target
	if alive and ctx.Mission.on() then
		-- a mission: the server says where; the thing itself is on the marker
		local goal, icon = ctx.Mission.goal()
		if goal then
			stays = true
			if (goal - me).Magnitude > H.goalNear then
				bigPoint(icon, goal, me, "", C.brassUp, ctx.Things.GOAL)
			end
		end
	elseif alive and myTeam ~= 0 and UiKit.get("Phase") ~= "Results" then
		local at: Vector3?, word = nil, ""
		if guided then
			local target = TargetRules.byNumber[Hud.guide :: number]
			bigPoint((if target then target.kind else "duck") .. "0", guided + Vector3.new(0, 9, 0), me, "SHOOT", C.brassUp, Hud.guide)
		elseif job then
			local held, throw = carrying()
			if held then
				stays = true
				local to = if throw then 3 - myTeam else myTeam
				bigPoint("base" .. to, UiKit.baseTop(to), me, if throw then "FIRE" else "HOME", C.brassUp, 100 + to)
			else
				local goal
				at, word, goal = jobPlace(job, def, me, myTeam)
				if at then
					local kind = job:GetAttribute("Kind")
					if kind == "jar" and word ~= "SMASH" then
						kind = "pilot"
					end
					bigPoint(kind .. (job:GetAttribute("Owner") or 0), at, me, word, C.brassUp, goal)
				end
			end
		end
		if not used[BIG] then
			local top = UiKit.baseTop(3 - myTeam)
			if (top - me).Magnitude > H.goalHide and ctx.Lock.slot ~= 103 - myTeam then
				bigPoint("base" .. (3 - myTeam), top, me, "", UiKit.teamColors(3 - myTeam).up, 103 - myTeam)
			end
		end
	end

	if used[BIG] then
		local share = if stays then 1 else calm
		if share <= 0.02 then
			used[BIG] = nil
			gate.box.Visible = false
		else
			-- in a mission it pulses when nothing has happened for a while
			local lost = ctx.Mission.on() and UiKit.state:FindFirstChild("Op") and (UiKit.state.Op:GetAttribute("Help") or 0) > 0
			shrink(pointers[BIG].box, if lost then share * (1.15 + 0.2 * math.sin(UiKit.now() * 6)) else share)
		end
	end

	local foe: number?, foeAt, foeNear = nil, Vector3.zero, 160
	for n = 1, 12 do
		local slot = UiKit.slot(n)
		if slot and slot ~= mine and slot:GetAttribute("Alive") then
			local cf = ctx.RemotePlanes.pose(n)
			if cf then
				local team = slot:GetAttribute("Team") or 0
				local d = (cf.Position - me).Magnitude
				local word = ctx.Mission.call(n)
				if word then
					point("mate" .. n, cf.Position, team, word, C.brassUp)
				elseif UiKit.isMate(n) and calm > 0.5 then
					point("mate" .. n, cf.Position, team, tostring(slot:GetAttribute("Name")), C.brassUp, true)
				elseif team ~= myTeam and d < foeNear and not slot:GetAttribute("Protected") then
					foe, foeAt, foeNear = n, cf.Position, d
				end
			end
		end
	end
	if foe and alive and foe ~= ctx.Threat.behind then -- BEHIND YOU! has its own arrow
		point("foe", foeAt, 3 - myTeam, "", UiKit.teamColors(3 - myTeam).up, true)
	end
	for key, p in pointers do
		if not used[key] then
			p.box.Visible = false
		end
	end
end

-- "They had to buy a new one": the little fort of the side that lost something flies up to its bar
local function chip(team: number, from: Vector3)
	local b = bases[team]
	if not b or not shown then
		return
	end
	local camera = workspace.CurrentCamera
	local s = marks.scale
	local view = V2(marks.width, marks.height) * s
	local x, y, front = spot(camera.CFrame, camera.FieldOfView, from)
	if not front or x < 0 or y < 0 or x > view.X or y > view.Y then
		x, y = view.X / 2, view.Y / 2
	end
	local goal = b.bar.gui.AbsolutePosition + b.bar.gui.AbsoluteSize / 2 - marks.root.AbsolutePosition
	local colors = UiKit.teamColors(team)
	local box = group({ Name = "Chip", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromOffset(x / s, y / s), Size = UDim2.fromOffset(58, 32), ZIndex = 6 }, marks.root)
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, box)
	UiKit.corner(body, 16)
	UiKit.gradient(body, colors.main, colors.down)
	UiKit.stroke(body, C.light, 1.5, 0.15)
	new("Frame", { AnchorPoint = V2(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), Size = UDim2.fromOffset(13, 4), BackgroundColor3 = C.light }, body)
	-- a fort in three strokes: at this size a model would be a smudge
	for i, tower in { { 27, 10, 8, 14 }, { 34, 15, 9, 9 }, { 42, 10, 8, 14 } } do
		new("Frame", { Name = "Tower" .. i, Position = UDim2.fromOffset(tower[1], tower[2]), Size = UDim2.fromOffset(tower[3], tower[4]), BackgroundColor3 = C.light }, body)
	end
	UiKit.pop(box, 1.5)
	task.delay(0.18, function()
		UiKit.tween(box, H.fly, { Position = UDim2.fromOffset(goal.X / s, goal.Y / s) }, "Quad", "In")
		task.wait(H.fly)
		box:Destroy()
		UiKit.pop(b.plate, 1.1)
	end)
end

local function updateMarks(now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	cam, fov, size, scale = camera.CFrame, camera.FieldOfView, V2(marks.width, marks.height) * marks.scale, marks.scale
	local n = UiKit.mySlot()
	local slot = UiKit.slot(n)
	local mine = if n and slot and slot:GetAttribute("Alive") then ctx.RemotePlanes.pose(n) else nil
	local myTeam = UiKit.teamOf(n)
	local contrast = ctx.Settings.get("HighContrast")

	reticle.Visible = mine ~= nil
	local best: number?, bestDot, bestLead = nil, math.cos(math.rad(H.leadCone)), Vector3.zero
	if mine then
		local ahead = mine.Position + mine.LookVector * (ctx.CameraRig.targetDistance() :: number)
		local x, y, front = spot(cam, fov, ahead)
		reticle.Visible = front
		reticle.Position = UDim2.fromOffset(x / scale, y / scale)
	end
	local shot = Combat.Weapons[Combat.Primary].speed

	local tag = 1
	local eye = cam.Position
	-- the lock bracket closes round one plane: its name stands on top of the bracket, not in it
	local framed = if ctx.Lock.slot ~= 0 then ctx.Lock.slot else lockSlot
	local reach = 0
	if framed ~= 0 then
		local k = math.clamp((now - lockSince) / Combat.Lock.time, 0, 1)
		local turn = math.rad(45 * (1 - k))
		reach = (60 - 25 * k) * (math.cos(turn) + math.sin(turn)) + 5
	end
	for i = 1, 12 do
		local other = UiKit.slot(i)
		if i ~= n and other and other:GetAttribute("Alive") then
			local cf, speed = ctx.RemotePlanes.pose(i)
			if cf then
				local team = other:GetAttribute("Team") or 0
				local from = if mine then mine.Position else eye
				local d = (cf.Position - from).Magnitude
				local friend = team == myTeam
				local x, y, front = spot(cam, fov, cf.Position + Vector3.new(0, 4.5, 0))
				local mate = friend and UiKit.isMate(i)
				local near = mate or d < (if friend then H.friendRange else H.markRange)
				local seen = front and near and x > 0 and x < size.X and y > 0 and y < size.Y
				if seen and not friend then
					seen = ctx.RemotePlanes.sees(i)
				end
				if mine and seen and not friend and d < H.leadRange and not other:GetAttribute("Protected") then
					local at = cf.Position + cf.LookVector * (speed or 0) * (d / shot)
					local dot = mine.LookVector:Dot((at - mine.Position).Unit)
					if dot > bestDot then
						best, bestDot, bestLead = i, dot, at
					end
				end
				local t = names[tag]
				-- in a fight: whoever is in it with you
				local part = i == framed or i == ctx.Threat.behind or (i == hitSlot and now - hitAt < Ui.Fight.hits)
				if not part and calm <= 0.02 then
					seen = false
				end
				if seen and t then
					shrink(t.box, if part then 1 else calm)
					tag += 1
					t.box.Visible = true
					local high = y / scale
					if i == framed then
						local _, middle = spot(cam, fov, cf.Position)
						high = math.min(high, middle / scale - reach)
					end
					t.box.Position = UDim2.fromOffset(x / scale, high)
					if t.slot ~= i or t.box:GetAttribute("Team") ~= team or t.box:GetAttribute("Contrast") ~= contrast then
						t.slot = i
						t.box:SetAttribute("Team", team)
						t.box:SetAttribute("Contrast", contrast)
						UiKit.setMark(t.mark, team)
						t.label.TextColor3 = if contrast then UiKit.teamColors(team).up else UiKit.teamColors(team).up:Lerp(Color3.new(1, 1, 1), 0.55)
						t.label.TextSize = if contrast then 18 else 14
						t.mark.Size = if contrast then UDim2.fromOffset(16, 16) else UDim2.fromOffset(11, 11)
					end
					local name, bot = UiKit.nameOf(i)
					t.label.Text = name
					t.bot.Visible = bot
					t.wing.Visible = mate
				end
			end
		end
	end
	for i = tag, #names do
		names[i].box.Visible = false
	end

	lead.Visible = best ~= nil
	local onTarget = false
	if best and mine then
		local x, y = spot(cam, fov, bestLead)
		lead.Position = UDim2.fromOffset(x / scale, y / scale)
		onTarget = bestDot > math.cos(math.rad(3))
	end
	-- their health, under the plane you are hitting, else under the one you hold
	local foe = if now - hitAt < Ui.Fight.hits then hitSlot elseif ctx.Lock.slot <= 12 then ctx.Lock.slot else 0
	local other = if foe ~= 0 then UiKit.slot(foe) else nil
	local body = if other and mine and other:GetAttribute("Alive") then ctx.RemotePlanes.pose(foe) else nil
	target.box.Visible = false
	if other and body then
		local x, y, front = spot(cam, fov, body.Position)
		target.box.Visible = front
		target.box.Position = UDim2.fromOffset(x / scale, y / scale + 62)
		target.name.Text = ""
		local share = (other:GetAttribute("Health") or 0) / math.max(other:GetAttribute("MaxHealth") or 100, 1)
		target.bar.set(share, true)
		target.bar.color(if share < 0.3 then C.warn elseif share < 0.6 then C.brassUp else C.goodUp, if share < 0.3 then Ui.Team[1].main elseif share < 0.6 then C.brass else C.good)
	end
	reticleRing.Color = if onTarget then C.brassUp else C.light
	reticleRing.Thickness = if onTarget or contrast then 3.5 else 2

	-- rocket lock: hold the enemy inside the cone
	local L = Combat.Lock
	local wants = slot ~= nil and ctx.Shots.homes(slot:GetAttribute("Special"))
	if wants and best and bestDot > math.cos(math.rad(L.cone)) then
		if lockSlot ~= best then
			lockSlot, lockSince = best, now
		end
		lockSeen = now
	elseif not wants or now - lockSeen > L.keep then
		lockSlot = 0
	end
	local held: number = ctx.Lock.slot
	if held ~= 0 then -- the LOCK button: it holds whoever it was pressed on, and a missile knows them already
		lockSlot, lockSince, lockSeen = held, math.min(ctx.Lock.since, now), now
	end
	bracket.Visible = lockSlot ~= 0
	local ready: number = if mine and UiKit.has("lock") then ctx.Lock.ready() else 0
	lockLabel.Visible = false
	if held ~= 0 or ready ~= 0 then
		local at = UiKit.pose(if held ~= 0 then held else ready)
		if at then
			local x, y, front = spot(cam, fov, at)
			lockLabel.Visible = front
			lockLabel.Position = UDim2.fromOffset(x / scale, y / scale + 68)
			lockLabel.Text = if held ~= 0 then "LOCKED" elseif UiKit.device() == "touch" then "LOCK" else `[{(if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).lock}] LOCK`
			lockLabel.TextColor3 = if held ~= 0 then C.brassUp else C.light
		end
	end
	if held ~= 0 and ctx.Lock.waiting then -- the missile goes as soon as the nose is near them
		lockLabel.Visible = true
		lockLabel.Position = UDim2.new(0.5, 0, 0.5, 40)
		lockLabel.Text = "TURN TO THEM"
	end
	for _, side in bracket:GetChildren() do
		for _, bar in side:GetChildren() do
			(bar :: any).BackgroundColor3 = if held ~= 0 then C.brassUp else C.warn
		end
	end
	if lockSlot ~= 0 then
		local at = UiKit.pose(lockSlot)
		if at then
			local x, y, front = spot(cam, fov, at)
			local k = math.clamp((now - lockSince) / L.time, 0, 1)
			bracket.Visible = front
			bracket.Position = UDim2.fromOffset(x / scale, y / scale)
			bracket.Size = UDim2.fromOffset(120 - 50 * k, 120 - 50 * k)
			bracket.Rotation = 45 * (1 - k)
		else
			lockSlot = 0
		end
	end

	-- your hits: white, and gold and bigger for a plane that went down
	local won = now < downUntil
	hitMark.Visible = won or now < hitUntil
	hitMark.Size = if won then UDim2.fromOffset(74, 74) else UDim2.fromOffset(46, 46)
	for _, bar in hitMark:GetChildren() do
		if bar:IsA("Frame") then
			local a = math.rad(bar.Rotation)
			local out = if won then 34 else 21
			bar.Position = UDim2.new(0.5, math.cos(a) * out, 0.5, math.sin(a) * out)
			bar.Size = if won then UDim2.fromOffset(24, 6) else UDim2.fromOffset(15, 4)
			bar.BackgroundColor3 = if won then C.brassUp else C.light
		end
	end

	for _, arc in arcs do
		local age = now - arc.born
		local live = age < Ui.Time.hitArc
		arc.box.Visible = live
		if live then
			local rel = cam:PointToObjectSpace(arc.from)
			arc.box.Rotation = math.deg(math.atan2(rel.X, -rel.Z))
			for _, bar in arc.bars do
				bar.BackgroundTransparency = age / Ui.Time.hitArc
			end
		end
	end
	for _, tally in tallies do
		local age = now - tally.born
		local live = age < Flight.HitMark.reset
		tally.label.Visible = live
		if live then
			tally.pos = UiKit.pose(tally.slot) or tally.pos
			local x, y, front = spot(cam, fov, tally.pos)
			tally.label.Visible = front
			tally.label.Position = UDim2.fromOffset(x / scale + 34, y / scale + 6)
			tally.label.TextTransparency = math.max(0, age - 0.7) / 0.3
			tally.label.UIStroke.Transparency = 0.1 + 0.9 * tally.label.TextTransparency
		end
	end

	pointAll(if mine then mine.Position else eye, myTeam, now)
	Warnings.update({ spot = function(at: Vector3)
		return spot(cam, fov, at)
	end, size = size, scale = scale, mine = mine, now = now })
end

-- Your shot has landed: a white cross on the aim, and one number per plane that grows while you stay on it
function Hud.hit(slot: number, _damage: number, total: number, streak: number)
	local now = UiKit.now()
	if now - (gone[slot] or -9) < 1 then
		return -- it is a burst by now: nothing over that
	end
	hitSlot, hitAt, foughtAt = slot, now, now
	hitUntil = now + Combat.HitFeedback.markerTime
	if now >= downUntil then
		UiKit.pop(hitMark, 1.35)
	end
	if not Combat.HitFeedback.numbers then
		return
	end
	local mine = tallies[1]
	for _, tally in tallies do
		if tally.slot == slot then
			mine = tally
			break
		elseif tally.born < mine.born then
			mine = tally
		end
	end
	mine.slot, mine.born = slot, now
	local heat = math.clamp((streak - 1) / 7, 0, 1)
	mine.label.Text = tostring(math.floor(total + 0.5))
	mine.label.TextSize = 23 + 11 * heat
	mine.label.TextColor3 = if heat < 0.5 then C.light:Lerp(C.brassUp, heat * 2) else C.brassUp:Lerp(C.warn, heat * 2 - 1)
	UiKit.pop(mine.label, 1.3 + 0.2 * heat)
end

function Hud.lockTarget(): number?
	return if lockSlot ~= 0 and UiKit.now() - lockSince >= Combat.Lock.time then lockSlot else nil
end

-- A missile is after you: TouchControls lights ROLL
function Hud.rocketComing(): boolean
	return ctx.Threat.missile ~= nil
end

-- Parts earned: "+4", small, beside the gauges -----------------------------------------------------------------------

local gains: any
local gainOrder = 0
function Hud.gain(amount: number)
	gainOrder += 1
	local box = group({ LayoutOrder = -gainOrder, Size = UDim2.fromOffset(90, 26) }, gains)
	local price = UiKit.price("+" .. math.floor(amount), 22, C.brassUp, { Size = UDim2.fromScale(1, 1) }, box, "End")
	UiKit.outline(price.Label, 2, C.ink, 0.1)
	UiKit.pop(box, 1.3)
	task.delay(1.8, function()
		box:Destroy()
	end)
end

-- Events --------------------------------------------------------------------------------------------------------------

local function onGame(kind: string, data: any)
	if type(data) ~= "table" or data.late then
		return -- late: replayed for someone who just joined
	end
	local me = UiKit.mySlot()
	local now = UiKit.now()
	if kind == "Down" and data.slot then
		gone[data.slot] = now
		for _, tally in tallies do
			if tally.slot == data.slot then
				tally.born = -9
			end
		end
	end
	if kind == "Down" and typeof(data.pos) == "Vector3" and (data.slot == me or data.by == me or data.assist == me) and me then
		if data.by == me then
			-- the flying fort would be one thing too many over your burst: their base bar knocks instead
			local b = bases[UiKit.teamOf(data.slot)]
			if b then
				task.delay(Ui.Time.burst, UiKit.pop, b.plate, 1.14)
			end
		else
			chip(UiKit.teamOf(data.slot), data.pos)
		end
	end
	if kind == "Hit" and me then
		if data.slot == me and data.by and data.by ~= me and data.by ~= 0 then
			foughtAt = now
			local cf = ctx.RemotePlanes.pose(data.by)
			local oldest = arcs[1]
			for _, arc in arcs do
				if arc.born < oldest.born then
					oldest = arc
				end
			end
			oldest.from = if cf then cf.Position else (data.pos or Vector3.zero)
			oldest.born = now
		end
	elseif kind == "Down" and data.slot == me and me then
		local name = UiKit.nameOf(data.by)
		down.by.Text = if name ~= "" and data.by ~= me then name else "The furniture"
		UiKit.setMark(down.mark, UiKit.teamOf(data.by))
		local dealt = math.floor((data.dealt or 0) + 0.5)
		down.dealt.Text = if dealt > 0 then `You took {dealt} off them` else ""
	elseif kind == "TargetDown" and data.by == me and me then
		local toy = TargetRules.byNumber[data.n]
		if toy and toy.group == "toy" and typeof(data.pos) == "Vector3" then
			local team = TargetRules.team(toy, UiKit.get("RedHome") or "")
			if team ~= 0 then
				chip(team, data.pos)
			end
		end
	elseif kind == "Down" and data.by == me and me then
		if typeof(data.pos) == "Vector3" then
			Warnings.pop(data.pos)
		end
		downUntil, foughtAt = now + 0.45, now
		hitMark.Visible = true
		UiKit.pop(hitMark, 1.6)
	elseif kind == "Reward" and type(data.amount) == "number" and data.amount > 0 and shown and not ctx.Feed.reward(tostring(data.reason), data.amount) then
		Hud.gain(data.amount)
	end
end

function Hud.visible(on: boolean)
	if shown == on then
		return
	end
	shown = on
	hud.show(on)
	marks.show(on)
	if on then
		-- drawn at its own size again after every change of screen
		shownSpecial = "none"
		healthLabel.Text = ""
	end
end

function Hud.isVisible(): boolean
	return shown
end

function Hud.init(context: any)
	ctx = context
	UiKit.start(context)
	hud = UiKit.screen("Hud", 6)
	marks = UiKit.screen("Marks", 4, true, hud)
	buildGlow(marks.gui)
	buildMarks(marks.root)
	bigPointer()
	buildScore(hud.root)
	buildOwn(hud.root)
	Warnings.build(ctx, marks.root, hud.root)
	gains = group({ Name = "Gains", AnchorPoint = V2(1, 1), Position = UDim2.new(0.5, 0, 1, -78), Size = UDim2.fromOffset(100, 60) }, hud.root)
	UiKit.list(gains, false, 2, "End", "Center")
	-- pause, top right: out of the way of both thumbs
	UiKit.button({
		text = "MENU",
		kind = "navy",
		size = 18,
		lip = 3,
		onClick = function()
			ctx.Settings.open()
		end,
		props = { Name = "Menu", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(82, Ui.Touch) },
	}, hud.root)
	hud.show(false)
	marks.show(false)
end

function Hud.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(onGame)
	-- after the camera has moved, so marks never trail behind the planes
	RunService:BindToRenderStep("Hud", 210, function()
		if not shown then
			return
		end
		local now = UiKit.now()
		updateCalm(now)
		updateScore(now)
		updateOwn(now)
		updateMarks(now)
	end)
	ctx.Settings.onChange("HighContrast", function()
		for _, p in pointers do
			p.mark:SetAttribute("Team", nil)
		end
	end)
end

return Hud
