--!strict
-- The fight on screen, and only one warning at a time: a missile first, then an enemy behind you, then "SLOW DOWN!" beside the
-- plane you hold. Also the ring that closes round you as a missile comes, the air brake filling up again, and "POP!".
-- It reads Threat, Lock and Pilot and decides nothing.
--   Warnings.build(ctx, marks, hud)      once, from Hud
--   Warnings.update(view)                every frame, from Hud, after the camera
--   Warnings.pop(position)               you took somebody down there
--   Warnings.showing: string             "missile" | "behind" | "slow" | ""
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Config.Flight)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.UiKit)

local C, F = Ui.Color, Ui.Fight
local V2 = Vector2.new
local new, group, text = UiKit.new, UiKit.group, UiKit.text

-- spot: a world point in pixels of the safe area; size: of the safe area
export type View = { spot: (Vector3) -> (number, number, boolean), size: Vector2, scale: number, mine: CFrame?, now: number }

local Warnings = {}
Warnings.showing = ""

local ctx: any
local card: { box: any, body: any, paint: any, edge: any, arrow: any, words: any, key: any, brake: any, brakeFill: any, look: string }
local lone: { box: any, fill: any }
local ring: { box: any, line: any, mark: any, markLine: any }
local slow: { box: any, words: any }
local pulse: { box: any, line: any }
local boom: { box: any, letters: UiKit.Prize, scale: any, at: Vector3, born: number }
local side = 1
local still = false -- ReduceShake

-- The brake: two arrows down on glass, or the keys, and a bar that fills while it cools down
local function brakeChip(parent: any, props: { [string]: any }): (any, any)
	props.BackgroundColor3 = C.ink
	props.BackgroundTransparency = 0.25
	local chip = new("Frame", props, parent)
	UiKit.corner(chip, 8)
	UiKit.stroke(chip, C.cream, 1.5, 0.4)
	local arrows = group({ Name = "Down", AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -3), Size = UDim2.fromOffset(20, 30) }, chip)
	for i = 0, 1 do
		UiKit.chevron(18, C.cream, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, i * 11 - 5), Rotation = 90 }, arrows)
	end
	text("", { Name = "Keys", Position = UDim2.fromOffset(0, -3), Size = UDim2.fromScale(1, 1), Visible = false }, chip, "head", 17, C.cream, "Center")
	local track = new("Frame", { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -12, 0, 4), BackgroundColor3 = C.navyLine }, chip)
	UiKit.corner(track)
	local fill = new("Frame", { Name = "Ready", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.brassUp }, track)
	UiKit.corner(fill)
	return chip, fill
end

function Warnings.build(context: any, marks: any, hud: any)
	ctx = context
	-- under your plane, above the gauges: neither the aim nor the plane is ever covered
	local box = group({ Name = "Alert", AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(240, 50), Visible = false }, hud)
	UiKit.shadow(box, 10, 0.7)
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, box)
	UiKit.corner(body, 10)
	local paint = UiKit.gradient(body, F.hot[1], F.hot[2])
	local edge = UiKit.stroke(body, F.hot[3], 2, 0.1)
	local arrow = group({ Name = "Side", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(32, 32) }, body)
	UiKit.chevron(32, C.light, {}, arrow)
	local words = text("", { Name = "Words", Size = UDim2.fromScale(1, 1) }, body, "display", 25, C.light, "Center")
	UiKit.outline(words, 2, C.ink, 0.45)
	local key = UiKit.key("Q  E", { AnchorPoint = V2(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(62, 28) }, body)
	local chip, fill = brakeChip(body, { Name = "Brake", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(44, 38) })
	card = { box = box, body = body, paint = paint, edge = edge, arrow = arrow, words = words, key = key, brake = chip, brakeFill = fill, look = "" }

	local alone, loneFill = brakeChip(hud, { Name = "BrakeCooling", AnchorPoint = V2(0.5, 0), Size = UDim2.fromOffset(46, 40), Visible = false })
	lone = { box = alone, fill = loneFill }

	local function circle(name: string, wide: number, color: Color3): (any, any)
		local gui = new("Frame", { Name = name, AnchorPoint = V2(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = -1 }, marks)
		UiKit.corner(gui)
		return gui, UiKit.stroke(gui, color, wide, 0)
	end
	local mark, markLine = circle("MissileNear", 2.5, C.light)
	local closing, line = circle("MissileRing", 6, F.hot[1])
	ring = { box = closing, line = line, mark = mark, markLine = markLine }

	local pill = new("Frame", { Name = "SlowDown", AnchorPoint = V2(0, 0.5), Size = UDim2.fromOffset(136, 32), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 4 }, marks)
	UiKit.corner(pill, 8)
	UiKit.gradient(pill, C.brassUp, C.brass)
	UiKit.stroke(pill, C.ink, 2, 0.3)
	slow = { box = pill, words = text(F.slow, { Size = UDim2.new(1, 0, 1, -1) }, pill, "display", 22, C.paperInk, "Center") }

	local r = Ui.RollButton
	local round = new("Frame", { Name = "RollNow", AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(1, -r.x, 1, -r.y), Size = UDim2.fromOffset(r.w, r.h), BackgroundTransparency = 1, Visible = false }, hud)
	UiKit.corner(round, 20)
	pulse = { box = round, line = UiKit.stroke(round, C.brassUp, 6, 0) }

	local pop = group({ Name = "Pop", AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(260, 90), Visible = false, ZIndex = 5 }, marks)
	boom = { box = pop, letters = UiKit.prize(F.pop, 66, { Size = UDim2.fromScale(1, 1) }, pop, C.brassUp, Ui.Team[1].main), scale = new("UIScale", {}, pop), at = Vector3.zero, born = -9 }
end

function Warnings.pop(position: Vector3)
	boom.at, boom.born = position, UiKit.now() + F.popAfter
end

-- The middle of the top of something `width` wide that stands under the plane. On a small phone the lever is on its left and
-- LOCK on its right
local function under(view: View, width: number): UDim2
	local x = 0
	local w = view.size.X / view.scale
	if UiKit.device() == "touch" then
		local lock = Ui.TouchButtons.lock
		x = math.min(0, w / 2 - lock.x - lock.size / 2 - 8 - width / 2)
	end
	return UDim2.new(0.5, x, F.under, 0)
end

-- 0 when the brake is ready, else the share of the wait that is left
local function cooling(): number
	return math.clamp(ctx.Input.brakeCooldown() / Flight.AirBrake.cooldown, 0, 1)
end

local function drawBrake(chip: any, fill: any, wait: number)
	local device = UiKit.device()
	chip.Down.Visible = device == "touch"
	chip.Keys.Visible = device ~= "touch"
	chip.Keys.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).brake
	chip.BackgroundTransparency = if wait > 0 then 0.55 else 0.25
	fill.Size = UDim2.fromScale(1 - wait, 1)
	fill.BackgroundColor3 = if wait > 0 then C.mute else C.brassUp
end

local function drawCard(view: View, kind: string, rollNow: boolean, losing: number)
	local touch = UiKit.device() == "touch"
	local missile = kind == "missile"
	local state = ctx.Pilot.state
	local canRoll = (not touch or UiKit.canRoll()) and ((state and state.rollCooldown) or 0) <= 0
	local words = if not missile then F.behind elseif not rollNow then F.missile elseif canRoll then F.roll else F.turn
	local wait = cooling()
	local look = `{words}{UiKit.device()}{side}`
	if look ~= card.look then
		if card.words.Text ~= words or not card.box.Visible then
			UiKit.pop(card.box, if words == F.roll then 1.3 else 1.14)
		end
		card.look = look
		card.words.Text = words
		card.words.TextSize = if words == F.roll then 34 else 25
		local keyed = missile and not touch and words ~= F.turn
		card.box.Size = UDim2.fromOffset(if missile and not keyed then 168 elseif touch then 206 else 236, 46)
		card.key.Visible = keyed
		card.key.Label.Text = (if UiKit.isPad() then Ui.Keys.gamepad else Ui.Keys.mouse).roll
		card.arrow.Visible, card.brake.Visible = not missile, not missile
		-- the arrow stands on the side they are on, the brake on the other
		card.arrow.Position = if side < 0 then UDim2.new(0, 22, 0.5, 0) else UDim2.new(1, -22, 0.5, 0)
		card.arrow.Rotation = if side < 0 then 180 else 0
		card.brake.Position = if side < 0 then UDim2.new(1, -28, 0.5, 0) else UDim2.new(0, 28, 0.5, 0)
		card.words.Position = if missile then UDim2.fromOffset(if keyed then 6 else 0, 0) else UDim2.fromOffset(if side < 0 then 38 else 52, 0)
		card.words.Size = if missile then UDim2.new(1, if keyed then -78 else 0, 1, -2) else UDim2.new(1, -90, 1, -2)
	end
	card.box.Position = under(view, card.box.Size.X.Offset)
	-- the colour runs out of it while their lock lets go
	local fade = if missile then 0 else math.clamp(losing, 0, 1)
	local up, low = F.hot[1]:Lerp(F.grey[1], fade), F.hot[2]:Lerp(F.grey[2], fade)
	if missile and rollNow then
		up, low = C.warn, Ui.Team[1].main
	end
	card.paint.Color = ColorSequence.new(up, low)
	card.edge.Color = F.hot[3]:Lerp(F.grey[1], fade)
	if not missile then
		-- offered only while braking would really make them fly past
		card.brake.Visible = ctx.Threat.brakeNow or wait > 0
		drawBrake(card.brake, card.brakeFill, wait)
		-- without the brake the words stand in the middle of what is left
		local chip = if card.brake.Visible then 52 else 10
		card.words.Position = UDim2.fromOffset(if side < 0 then 38 else chip, 0)
		card.words.Size = UDim2.new(1, -38 - chip, 1, -2)
	end
end

local function drawRing(view: View, missile: number?, rollNow: boolean)
	local mine = view.mine
	ring.box.Visible = missile ~= nil and mine ~= nil
	ring.mark.Visible = ring.box.Visible
	if not missile or not mine then
		return
	end
	local x, y = view.spot(mine.Position)
	local at = UDim2.fromOffset(x / view.scale, y / view.scale)
	local near = Flight.Roll.shake
	-- it meets the thin ring at the moment a roll helps, and closes on you after that
	local k = missile / near
	local wide = if k > 1 then F.ringNear + (F.ringFar - F.ringNear) * math.min((k - 1) / 2, 1) else F.ringNear * (0.45 + 0.55 * k)
	ring.box.Position, ring.mark.Position = at, at
	ring.box.Size, ring.mark.Size = UDim2.fromOffset(wide, wide), UDim2.fromOffset(F.ringNear, F.ringNear)
	ring.line.Color = if rollNow then C.warn else F.hot[1]
	ring.line.Thickness = if rollNow then 8 else 5
	ring.markLine.Transparency = if rollNow then 0 else 0.35
	ring.markLine.Color = if rollNow then C.brassUp else C.light
end

local function drawSlow(view: View): boolean
	local at = if ctx.Threat.slowDown and ctx.Lock.slot ~= 0 then UiKit.pose(ctx.Lock.slot) else nil
	slow.box.Visible = at ~= nil
	if not at then
		return false
	end
	local x, y, front = view.spot(at)
	local wide, tall = view.size.X / view.scale, view.size.Y / view.scale
	x, y = x / view.scale, y / view.scale
	local touch = UiKit.device() == "touch"
	local low = if touch then tall / 2 + 40 else tall - 170
	if front and x > 60 and x < wide - 60 and y > 130 and y < low then
		-- beside it, towards the middle of the screen
		x += if x > wide * 0.55 then -196 else 60
		if math.abs(y - tall / 2) < 50 and x < wide / 2 + 34 and x > wide / 2 - 170 then
			y = tall / 2 - 52 -- not over the aim
		end
	else -- out of view: under the aim
		x, y = wide / 2 + under(view, 136).X.Offset - 68, tall * F.under + 20
	end
	slow.box.Position = UDim2.fromOffset(x, y)
	return true
end

local function drawPop(view: View)
	local age = view.now - boom.born
	local on = age >= 0 and age < F.popTime
	boom.box.Visible = on
	if not on then
		return
	end
	local wide, tall = view.size.X / view.scale, view.size.Y / view.scale
	local x, y, front = view.spot(boom.at)
	x, y = x / view.scale, y / view.scale
	-- never on your own plane, which is under the aim, nor near the thumbs or the bars; beside the burst when there is no room above
	local right = wide - (if UiKit.device() == "touch" then Ui.Hud.thumbs.X else 0) - 90
	local top, low = 140, tall / 2 - 46
	if not front or x < 0 or x > wide or y < 0 or y > tall then
		x, y = wide / 2, top
	elseif y - F.popUp >= top then
		y -= F.popUp
	else
		x += if x + 150 <= right then 150 else -150
	end
	x, y = math.clamp(x, 110, math.max(right, 110)), math.clamp(y, top, low)
	boom.box.Position = UDim2.fromOffset(x, y - 26 * age / F.popTime)
	-- lands big, sits, and is gone
	local grow = math.min(age / 0.12, 1)
	local leave = math.clamp((age - F.popTime + 0.15) / 0.15, 0, 1)
	boom.scale.Scale = (if still then 1 else 1.5 - 0.5 * grow) * (1 - leave)
	boom.box.Rotation = if still then 0 else -5
end

function Warnings.update(view: View)
	still = ctx.Settings.get("ReduceShake") == true
	local T = ctx.Threat
	local up = view.mine ~= nil and ctx.Pilot.alive()
	local missile: number?, behind: number? = if up then T.missile else nil, if up then T.behind else nil
	local rollNow = missile ~= nil and T.rollNow
	local flying = ctx.Pilot.state
	if flying and (flying.rollTime or 0) > 0 then
		missile, rollNow, behind = nil, false, nil -- you are answering it: say nothing until the roll is over
	end
	local kind = if missile then "missile" elseif behind then "behind" else ""
	if behind and view.mine then
		local at = UiKit.pose(behind)
		local x = if at then view.mine:PointToObjectSpace(at).X else 0
		if math.abs(x) > 3 then -- right behind you: it stays on the side it was
			side = if x < 0 then -1 else 1
		end
	end
	if kind ~= "" then
		drawCard(view, kind, rollNow, T.losing or 0)
	else
		card.look = ""
	end
	card.box.Visible = kind ~= ""
	drawRing(view, missile, rollNow)
	slow.box.Visible = false
	if kind == "" and up and drawSlow(view) then
		kind = "slow"
	end
	Warnings.showing = kind

	-- after a braking turn nobody is behind you any more: only the brake filling up again
	local wait = if up then cooling() else 0
	lone.box.Visible = kind == "" and wait > 0
	if lone.box.Visible then
		lone.box.Position = under(view, 46)
		drawBrake(lone.box, lone.fill, wait)
	end

	pulse.box.Visible = rollNow and UiKit.device() == "touch" and UiKit.canRoll() and ((ctx.Pilot.state and ctx.Pilot.state.rollCooldown) or 0) <= 0
	if pulse.box.Visible then
		local k = if still then 0.3 else (view.now * 2.4) % 1
		local r = Ui.RollButton
		pulse.box.Size = UDim2.fromOffset(r.w + 4 + 26 * k, r.h + 4 + 26 * k)
		pulse.line.Transparency = k * 0.8
	end
	drawPop(view)
end

return Warnings
