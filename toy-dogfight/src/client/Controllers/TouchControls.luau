--!strict
-- Thumbs. Left: a stick that appears where the thumb lands. Right: fire, boost, special, nothing else.
-- ROLL is always there: towards the stick, or towards the half you press. A flick anywhere on the right rolls too.
-- Sliding from FIRE onto BOOST (or back) holds both with one thumb.
-- Every frame: ctx.Input.setTouch(steer, fire, boost, special, roll). `special` is true while held; `roll` is -1 or 1
-- for exactly one call per flick.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Config.Flight)
local Net = require(Shared.Net)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local TouchControls = {}

type Touch = { from: Vector2, at: number, stick: boolean, held: { [string]: boolean }, flicked: boolean, roll: number }

local ctx: any
local screen: UiKit.Screen
local enabled = false
local touches: { [InputObject]: Touch } = {}
local stick: { base: any, knob: any, zone: any }
local buttons: { [string]: { gui: any, scale: any, disc: any } } = {}
local boostFill: any
local specialView: UiKit.View
local specialEmpty: any
local pips: { any } = {}
local rollButton: { box: any, face: any, paint: any, fill: any, label: any, arrows: { any }, edge: any, look: string }
local litUntil = 0 -- someone is shooting at you
local steer = Vector2.zero
local roll = 0
local lastSpecial = "none"

local function disc(name: string, spec: any, up: Color3, low: Color3): any
	local gui = UiKit.group({
		Name = name,
		AnchorPoint = V2(0.5, 0.5),
		Position = UDim2.new(1, -spec.x, 1, -spec.y),
		Size = UDim2.fromOffset(spec.size, spec.size),
	}, screen.root)
	local scale = UiKit.new("UIScale", {}, gui)
	UiKit.shadow(gui, spec.size / 2, 0.8)
	local rim = UiKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45 }, gui)
	UiKit.corner(rim)
	UiKit.stroke(rim, C.cream, 2, 0.45)
	local face = UiKit.canvas({
		AnchorPoint = V2(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -14, 1, -14),
		GroupTransparency = 0.12,
	}, gui, up, low)
	-- a moulded button: a shine on the upper half and a thin inner lip
	local shine = UiKit.new("Frame", { Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4 }, face)
	UiKit.fade(shine, 0.66, 0.96, 90)
	local lip = UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -12, 1, -12), BackgroundTransparency = 1, ZIndex = 4 }, face)
	UiKit.corner(lip)
	UiKit.stroke(lip, C.cream, 1.5, 0.65)
	buttons[name] = { gui = gui, scale = scale, disc = face }
	return face
end

local function build()
	screen = UiKit.screen("Touch", 5)
	local root = screen.root
	local spec = Ui.Stick
	local zone = UiKit.group({ Name = "Zone", Size = UDim2.fromScale(spec.zone, 1) }, root)
	local base = UiKit.new("Frame", {
		Name = "Stick",
		AnchorPoint = V2(0.5, 0.5),
		Position = UDim2.new(0, spec.home.X, 1, -spec.home.Y),
		Size = UDim2.fromOffset(spec.size, spec.size),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.62,
	}, root)
	UiKit.corner(base)
	UiKit.stroke(base, C.cream, 2.5, 0.4)
	for i = 0, 3 do
		local a = math.rad(i * 90)
		UiKit.chevron(16, C.cream, {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * spec.size * 0.4, 0.5, math.sin(a) * spec.size * 0.4),
			Rotation = i * 90,
		}, base)
	end
	local knob = UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(spec.knob, spec.knob), BackgroundColor3 = Color3.new(1, 1, 1) }, base)
	UiKit.corner(knob)
	UiKit.gradient(knob, C.cream, C.creamDown, 70)
	UiKit.stroke(knob, C.brass, 3, 0.1)
	stick = { base = base, knob = knob, zone = zone }

	local fire = disc("fire", Ui.TouchButtons.fire, Ui.Team[1].main, Ui.Team[1].down)
	UiKit.text("FIRE", { Size = UDim2.fromScale(1, 0.98) }, fire, "display", 36, C.light, "Center").ZIndex = 5
	local boost = disc("boost", Ui.TouchButtons.boost, C.navyUp, C.navy)
	boostFill = UiKit.new("Frame", { AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, boost)
	UiKit.gradient(boostFill, C.brassUp, C.brass)
	UiKit.outline(UiKit.text("BOOST", { Size = UDim2.fromScale(1, 0.98), ZIndex = 5 }, boost, "display", 23, C.light, "Center"), 2, C.ink, 0.25)
	local special = disc("special", Ui.TouchButtons.special, C.navyUp, C.navy)
	specialView = UiKit.view({ Name = "Model", Position = UDim2.fromOffset(9, 4), Size = UDim2.fromOffset(64, 60) }, nil, { yaw = 215, tilt = 16 }, special)
	specialEmpty = UiKit.text("EMPTY", { Size = UDim2.fromScale(1, 0.98) }, special, "head", 17, C.mute, "Center")
	local row = UiKit.group({ AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -9), Size = UDim2.new(1, 0, 0, 9) }, special)
	UiKit.list(row, true, 4, "Center", "Center")
	for i = 1, 6 do
		pips[i] = UiKit.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(9, 9), BackgroundColor3 = C.brassUp, Visible = false }, row)
		UiKit.corner(pips[i])
	end

	local r = Ui.RollButton
	local box = UiKit.group({ Name = "Roll", AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(1, -r.x, 1, -r.y), Size = UDim2.fromOffset(r.w, r.h) }, root)
	UiKit.shadow(box, 16, 0.8)
	local rim = UiKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45 }, box)
	UiKit.corner(rim, 16)
	local edge = UiKit.stroke(rim, C.cream, 2, 0.45)
	local face, paint = UiKit.canvas({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -10, 1, -10), GroupTransparency = 0.12 }, box, C.navyUp, C.navy, 12)
	local shine = UiKit.new("Frame", { Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4 }, face)
	UiKit.fade(shine, 0.7, 0.96, 90)
	rollButton = {
		box = box,
		face = face,
		paint = paint,
		edge = edge,
		-- fills up again while it cools down
		fill = UiKit.new("Frame", { AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = C.brassUp, ZIndex = 5 }, face),
		label = UiKit.text("ROLL", { Size = UDim2.new(1, 0, 1, -2), ZIndex = 5 }, face, "display", 27, C.light, "Center"),
		arrows = {
			UiKit.chevron(21, C.cream, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0, 21, 0.5, 0), Rotation = 180, ZIndex = 5 }, face),
			UiKit.chevron(21, C.cream, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(1, -21, 0.5, 0), ZIndex = 5 }, face),
		},
		look = "",
	}
	screen.show(false)
end

local function over(gui: any, p: Vector2, grow: number): boolean
	local at, size = gui.AbsolutePosition, gui.AbsoluteSize
	local middle = at + size / 2
	return (p - middle).Magnitude <= size.X / 2 * grow
end

local function within(gui: any, p: Vector2): boolean
	local at, size = gui.AbsolutePosition, gui.AbsoluteSize
	return p.X >= at.X and p.Y >= at.Y and p.X <= at.X + size.X and p.Y <= at.Y + size.Y
end

-- The button under a finger, forgiving at the edges: the nearest one wins
local function buttonAt(p: Vector2): string?
	local best: string?, near = nil, 1.25
	for name, b in buttons do
		local size = b.gui.AbsoluteSize
		local d = (p - b.gui.AbsolutePosition - size / 2).Magnitude / (size.X / 2)
		if d < near then
			best, near = name, d
		end
	end
	return best
end

local function placeStick(at: Vector2?, knob: Vector2)
	local spec = Ui.Stick
	if at then
		local origin = stick.zone.AbsolutePosition
		local p = (at - origin) / screen.scale
		stick.base.Position = UDim2.fromOffset(p.X, p.Y)
	else
		stick.base.Position = UDim2.new(0, spec.home.X, 1, -spec.home.Y)
	end
	local reach = (spec.size - spec.knob) / 2
	stick.knob.Position = UDim2.new(0.5, knob.X * reach, 0.5, -knob.Y * reach)
	stick.base.BackgroundTransparency = if at then 0.5 else 0.72
end

local function press(name: string, on: boolean)
	local b = buttons[name]
	b.disc.GroupTransparency = if on then 0 else 0.12
	UiKit.tween(b.scale, 0.08, { Scale = if on then 0.93 else 1 }, "Quad")
end

local function began(input: InputObject, used: boolean)
	if not enabled or used or input.UserInputType ~= Enum.UserInputType.Touch or UiKit.top() then
		return
	end
	local p = V2(input.Position.X, input.Position.Y)
	local touch: Touch = { from = p, at = os.clock(), stick = false, held = {}, flicked = false, roll = 0 }
	local rolls = rollButton.box
	if rolls.Visible and within(rolls, p) then
		ctx.Input.roll(if p.X < rolls.AbsolutePosition.X + rolls.AbsoluteSize.X / 2 then -1 else 1) -- it prefers the stick's side
		UiKit.pop(rolls, 0.9)
		touch.flicked = true
	elseif within(stick.zone, p) then
		for _, other in touches do
			if other.stick then
				return
			end
		end
		touch.stick = true
		placeStick(p, Vector2.zero)
	else
		local name = buttonAt(p)
		if name then
			touch.held[name] = true
			press(name, true)
		end
	end
	touches[input] = touch
end

local function moved(input: InputObject)
	local touch = touches[input]
	if not touch then
		return
	end
	local p = V2(input.Position.X, input.Position.Y)
	if touch.stick then
		local reach = Flight.Input.stickRadius * math.max(screen.scale, 0.75)
		local d = (p - touch.from) / reach
		if d.Magnitude > 1 then
			-- the ring follows a thumb that wanders, so full stick is always one short push away
			touch.from = p - d.Unit * reach
			d = d.Unit
		end
		steer = V2(d.X, -d.Y)
		placeStick(touch.from, steer)
		return
	end
	local I = Flight.Input
	local dx = p.X - touch.from.X
	if not touch.flicked and os.clock() - touch.at <= I.rollSwipeTime and math.abs(dx) >= I.rollSwipe * math.max(screen.scale, 0.7) and math.abs(dx) > math.abs(p.Y - touch.from.Y) then
		touch.flicked = true
		roll = if dx < 0 then -1 else 1
		return
	end
	-- fire and boost can share one thumb
	if touch.held.fire or touch.held.boost then
		local on = buttonAt(p)
		if (on == "fire" or on == "boost") and not touch.held[on] and over(buttons[on].gui, p, 1) then
			touch.held[on] = true
			press(on, true)
		end
	end
end

local function ended(input: InputObject)
	local touch = touches[input]
	if not touch then
		return
	end
	touches[input] = nil
	if touch.stick then
		steer = Vector2.zero
		placeStick(nil, steer)
	end
	for name in touch.held do
		press(name, false)
	end
end

local function held(name: string): boolean
	for _, touch in touches do
		if touch.held[name] then
			return true
		end
	end
	return false
end

local function letGo()
	for input in table.clone(touches) do
		ended(input)
	end
	roll = 0
end

-- Dark when it is just there, brass when you need it, faded while it cools down
local function drawRoll(up: boolean)
	local b = rollButton
	b.box.Visible = up
	local state = ctx.Pilot.state
	local cooling: number = (state and state.rollCooldown) or 0
	b.fill.Visible = cooling > 0
	if cooling > 0 then
		b.fill.Size = UDim2.new(1 - math.clamp(cooling / Flight.Roll.cooldown, 0, 1), 0, 0, 5)
	end
	local lit = os.clock() < litUntil or ctx.Hud.rocketComing()
	local look = if cooling > 0 then "cool" elseif lit then "lit" else "ready"
	if look == b.look then
		return
	end
	b.look = look
	local hot = look == "lit"
	b.paint.Color = if hot then ColorSequence.new(C.brassUp, C.brass) else ColorSequence.new(C.navyUp, C.navy)
	b.label.TextColor3 = if hot then C.paperInk else C.light
	b.edge.Color, b.edge.Transparency = if hot then C.brassUp else C.cream, if hot then 0 else 0.45
	b.edge.Thickness = if hot then 4 else 2
	b.face.GroupTransparency = if look == "cool" then 0.55 else if hot then 0 else 0.12
	for _, arrow in b.arrows do
		UiKit.paintChevron(arrow, if hot then C.paperInk else C.cream)
	end
	if hot then
		UiKit.pop(b.box, 1.16)
	end
end

local function draw()
	local slot = UiKit.slot(UiKit.mySlot())
	local state = ctx.Pilot.state
	if state then
		boostFill.Size = UDim2.fromScale(1, math.clamp(state.boost, 0, 1))
	end
	-- nothing to press while you wait for the next launch
	local up = ctx.Pilot.alive()
	stick.base.Visible = up
	for _, b in buttons do
		b.gui.Visible = up
	end
	drawRoll(up)
	if slot then
		local special = slot:GetAttribute("Special") or ""
		local ammo = slot:GetAttribute("SpecialAmmo") or 0
		if special ~= lastSpecial then
			lastSpecial = special
			local def = Ui.Special[special]
			local model = if def then UiKit.pickup(special) else nil
			specialView.set(model)
			specialEmpty.Text = if model then "" elseif def then def.short else "EMPTY"
			specialEmpty.TextColor3 = if def then C.light else C.mute
			if def then
				buttons.special.scale.Scale = 1.2
				UiKit.tween(buttons.special.scale, 0.35, { Scale = 1 }, "Back")
			end
		end
		for i, pip in pips do
			pip.Visible = i <= ammo
		end
	end
end

-- For the tutorial: a soft ring around one control, nil to clear
local ring: any
function TouchControls.point(name: string?)
	if ring then
		ring:Destroy()
		ring = nil
	end
	local at = if name == "stick" then stick.base elseif name and buttons[name] then buttons[name].gui else nil
	if at and enabled then
		ring = UiKit.new("Frame", { Name = "Ring", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 18, 1, 18), BackgroundTransparency = 1 }, at)
		UiKit.corner(ring)
		UiKit.stroke(ring, C.brassUp, 5)
	end
end

function TouchControls.init(context: any)
	ctx = context
	UiKit.start(context)
	build()
end

function TouchControls.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Hit" and type(data) == "table" and data.slot == UiKit.mySlot() and data.by ~= data.slot and data.by and data.by ~= 0 then
			litUntil = os.clock() + Ui.Time.hitLit
		end
	end)
	UserInputService.InputBegan:Connect(began)
	UserInputService.InputChanged:Connect(moved)
	UserInputService.InputEnded:Connect(ended)
	RunService.RenderStepped:Connect(function()
		local on = (ctx.Hud.isVisible() :: boolean) and UiKit.device() == "touch" and UiKit.top() == nil
		if on ~= enabled then
			enabled = on
			screen.show(on)
			lastSpecial = "none"
			if not on then
				letGo()
				ctx.Input.setTouch(Vector2.zero, false, false, false, 0)
			end
		end
		if not enabled then
			return
		end
		if ring then
			local grow = 18 + 8 * math.sin(os.clock() * 5)
			ring.Size = UDim2.new(1, grow, 1, grow)
		end
		draw()
		local r = roll
		roll = 0
		ctx.Input.setTouch(steer, held("fire"), held("boost"), held("special"), r)
	end)
end

return TouchControls
