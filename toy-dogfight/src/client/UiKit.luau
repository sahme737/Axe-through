--!strict
-- The look and the shared parts of every screen: a model-kit box and the workshop it is opened in.
-- Dark plates, off-white letters, one orange (Config/Theme), and real models in ViewportFrames instead of icons.
--
--   local screen = UiKit.screen("Home", 10)      screen.root is laid out in design units (see Config.Ui.Scale)
--   UiKit.new(class, props, parent)               every instance
--   UiKit.plate / card / button / bar / text      the pieces
--   UiKit.view(props, model, options)             a framed 3D model
--   UiKit.open(name, close, focus) / UiKit.closed(name)     so B and Backspace close the top screen
--   UiKit.action(name, data)                      asks the server, shows the error if it says no
--   UiKit.profile, UiKit.onProfile(fn)            the last profile the server sent
--   UiKit.state, UiKit.mySlot(), UiKit.slot(n)    the match, read only
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Demo = require(script.Parent.Demo)
local Kits = require(Shared.Config.Kits)
local MeshKit = require(Shared.MeshKit)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local PickupModel = require(Shared.PickupModel)
local TargetRules = require(Shared.TargetRules)
local ToyModel = require(Shared.ToyModel)
local Types = require(Shared.Types)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)

local C = Ui.Color
local V2, V3 = Vector2.new, Vector3.new
local UiKit = {}

UiKit.C = C
UiKit.ctx = {} :: any -- set by the first controller that starts

-- Instances -----------------------------------------------------------------------------------------

function UiKit.new(class: string, props: { [string]: any }?, parent: Instance?): any
	local inst = (Instance :: any).new(class)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
		if class ~= "Frame" and class ~= "CanvasGroup" and class ~= "ScrollingFrame" then
			inst.BackgroundTransparency = 1
		end
	end
	if props then
		for key, value in props do
			inst[key] = value
		end
	end
	inst.Parent = parent
	return inst
end
local new = UiKit.new

-- An invisible box to lay things out in
function UiKit.group(props: { [string]: any }, parent: Instance?): any
	props.BackgroundTransparency = 1
	return new("Frame", props, parent)
end

function UiKit.corner(parent: Instance, radius: number?): any
	return new("UICorner", { CornerRadius = if radius then UDim.new(0, radius * Theme.Shape.corner) else UDim.new(1, 0) }, parent)
end

function UiKit.stroke(parent: Instance, color: Color3, thickness: number?, clear: number?): any
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = clear or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

function UiKit.gradient(parent: Instance, a: Color3, b: Color3, rotation: number?): any
	return new("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rotation or 90 }, parent)
end

-- Fades a frame out along its gradient: 0 solid, 1 clear at each end
function UiKit.fade(parent: Instance, from: number, to: number, rotation: number?): any
	return new("UIGradient", { Transparency = NumberSequence.new(from, to), Rotation = rotation or 0 }, parent)
end

function UiKit.pad(parent: Instance, x: number, y: number?): any
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y or x),
		PaddingBottom = UDim.new(0, y or x),
	}, parent)
end

function UiKit.list(parent: Instance, horizontal: boolean?, gap: number?, align: string?, cross: string?): any
	local layout = new("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
	local a, c = align or "Start", cross or "Start"
	if horizontal then
		layout.HorizontalAlignment = (Enum.HorizontalAlignment :: any)[if a == "Start" then "Left" elseif a == "End" then "Right" else "Center"]
		layout.VerticalAlignment = (Enum.VerticalAlignment :: any)[if c == "Start" then "Top" elseif c == "End" then "Bottom" else "Center"]
	else
		layout.VerticalAlignment = (Enum.VerticalAlignment :: any)[if a == "Start" then "Top" elseif a == "End" then "Bottom" else "Center"]
		layout.HorizontalAlignment = (Enum.HorizontalAlignment :: any)[if c == "Start" then "Left" elseif c == "End" then "Right" else "Center"]
	end
	return layout
end

function UiKit.font(name: string): Font
	local f = Ui.Font[name] or Ui.Font.body
	return Font.new(f[1], f[2])
end

-- UiKit.text("Hello", {Size = ...}, parent, "display", 28, color, "Left")
function UiKit.text(text: string, props: { [string]: any }, parent: Instance?, font: string?, size: number?, color: Color3?, align: string?): any
	props.Text = text
	props.FontFace = UiKit.font(font or "body")
	props.TextSize = size or Ui.Text.body
	props.TextColor3 = color or C.light
	props.TextXAlignment = (Enum.TextXAlignment :: any)[align or "Left"]
	if props.TextYAlignment == nil then
		props.TextYAlignment = Enum.TextYAlignment.Center
	end
	return new("TextLabel", props, parent)
end

-- A dark edge that keeps text readable over the bright house
function UiKit.outline(label: Instance, thickness: number?, color: Color3?, clear: number?): any
	return new("UIStroke", { Color = color or C.ink, Thickness = thickness or 1.5, Transparency = clear or 0.35 }, label)
end

-- Motion ----------------------------------------------------------------------------------------------

local live: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

function UiKit.tween(inst: any, time: number, goal: { [string]: any }, style: string?, direction: string?): any
	local old = live[inst]
	if old then
		old:Cancel()
	end
	local info = TweenInfo.new(
		time,
		(Enum.EasingStyle :: any)[style or "Quint"],
		(Enum.EasingDirection :: any)[direction or "Out"]
	)
	local tween = TweenService:Create(inst, info, goal)
	live[inst] = tween
	tween:Play()
	return tween
end

-- A quick swell and back, for anything that just got better
function UiKit.pop(inst: any, size: number?, time: number?)
	local scale = inst:FindFirstChild("Pop") or new("UIScale", { Name = "Pop" }, inst)
	scale.Scale = size or 1.14
	UiKit.tween(scale, time or 0.35, { Scale = 1 }, "Back")
end

-- Runs fn(value) every frame until it reaches `to`. Returns a cancel function.
function UiKit.count(from: number, to: number, time: number, fn: (number) -> (), done: (() -> ())?): () -> ()
	local t = 0
	local link: RBXScriptConnection
	local function stop()
		link:Disconnect()
	end
	fn(from)
	link = RunService.RenderStepped:Connect(function(dt)
		t = math.min(t + dt / math.max(time, 0.01), 1)
		fn(from + (to - from) * (1 - (1 - t) ^ 3))
		if t >= 1 then
			stop()
			if done then
				done()
			end
		end
	end)
	return stop
end

-- Paper confetti in kit colours over a frame; cleans itself up
function UiKit.confetti(parent: Instance, count: number, only: { Color3 }?)
	local colors = only or { Ui.Team[1].main, Ui.Team[2].main, C.brassUp, C.cream, C.goodUp }
	for i = 1, count do
		local x = (i * 0.618) % 1
		local piece = new("Frame", {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.new(x, 0, -0.05 - (i % 7) * 0.05, 0),
			Size = UDim2.fromOffset(8 + i % 3 * 3, 12 + i % 4 * 3),
			Rotation = i * 47 % 360,
			BackgroundColor3 = colors[i % #colors + 1],
			ZIndex = 40,
		}, parent)
		local time = 1.8 + (i % 5) * 0.3
		UiKit.tween(piece, time, {
			Position = UDim2.new(x + ((i * 7) % 5 - 2) * 0.03, 0, 1.1, 0),
			Rotation = i * 47 % 360 + 540,
		}, "Sine", "In")
		task.delay(time + 0.1, function()
			piece:Destroy()
		end)
	end
end

-- Screens -----------------------------------------------------------------------------------------------

export type Screen = { gui: any, root: any, width: number, height: number, scale: number, glass: Vector2, inset: Vector2, onLayout: ((Screen) -> ()) -> (), fit: ((boolean) -> (), (() -> ())?) -> (), show: (boolean) -> () }

local function camera(): Camera?
	return workspace.CurrentCamera
end

function UiKit.viewport(): Vector2
	local cam = camera()
	return if cam then cam.ViewportSize else V2(1280, 720)
end

-- Design units to pixels for a screen this big
function UiKit.scaleFor(size: Vector2): number
	local s = Ui.Scale
	local scale = 1
	if size.Y < s.phoneHeight then
		scale = size.Y / s.phoneHeight
	elseif size.Y > s.deskHeight then
		scale = math.min(size.Y / s.deskHeight, s.max)
	end
	return math.max(math.min(scale, size.X / s.minWidth), 0.3)
end

-- `whole` screens cover notch and all (backgrounds, world markers); the others stay inside the safe area
-- `screen.fit(make, again)`: `make(small)` puts the pieces in, now and once more whenever the size they were laid out for changes
-- (a phone reports its real size late, a window is pulled); `again` then brings back what was open. Nothing in `make` may listen
-- to anything that outlives the pieces
-- `within`: a whole screen whose root lies exactly over the root of that other one. Its `glass` is the size a camera fills with
-- its picture, in pixels, and `inset` where the root begins on it: on a phone with a notch the two are not the same
function UiKit.screen(name: string, order: number, whole: boolean?, within: Screen?): Screen
	local player = Players.LocalPlayer
	local gui = new("ScreenGui", {
		Name = name,
		DisplayOrder = order,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	gui.ScreenInsets = if whole then Enum.ScreenInsets.None else Enum.ScreenInsets.DeviceSafeInsets
	gui.ClipToDeviceSafeArea = false
	local root = UiKit.group({ Name = "Root" }, gui)
	local scaler = new("UIScale", { Name = "Fit" }, root)
	gui.Parent = player:WaitForChild("PlayerGui")

	local listeners: { (Screen) -> () } = {}
	local screen: Screen
	local function layout()
		local size = gui.AbsoluteSize
		if size.X < 1 then
			size = UiKit.viewport()
		end
		screen.glass, screen.inset = size, Vector2.zero
		local other = within and within.gui
		if other and other.AbsoluteSize.X >= 1 then
			size, screen.inset = other.AbsoluteSize, other.AbsolutePosition - gui.AbsolutePosition
		end
		local scale = UiKit.scaleFor(size)
		scaler.Scale = scale
		if within then
			root.Position = UDim2.fromOffset(screen.inset.X, screen.inset.Y)
			root.Size = UDim2.fromOffset(size.X / scale, size.Y / scale)
		else
			root.Size = UDim2.fromScale(1 / scale, 1 / scale)
		end
		screen.scale, screen.width, screen.height = scale, size.X / scale, size.Y / scale
		for _, fn in listeners do
			fn(screen)
		end
	end
	screen = {
		gui = gui,
		root = root,
		width = 1280,
		height = 720,
		scale = 1,
		glass = V2(1280, 720),
		inset = Vector2.zero,
		onLayout = function(fn)
			table.insert(listeners, fn)
			fn(screen)
		end,
		fit = function(make: (boolean) -> (), again: (() -> ())?)
			local wide, tall, turn = 0, 0, 0
			local function run()
				wide, tall = screen.width, screen.height
				make(tall < Ui.Scale.small)
			end
			run()
			table.insert(listeners, function()
				turn += 1
				local mine = turn
				if math.abs(screen.width - wide) < 1 and math.abs(screen.height - tall) < 1 then
					return
				end
				task.delay(Ui.Scale.settle, function()
					if mine ~= turn or not gui.Parent then
						return
					end
					for _, child in root:GetChildren() do
						if child ~= scaler then
							child:Destroy()
						end
					end
					run()
					if again then
						again()
					end
				end)
			end)
		end,
		show = function(on)
			gui.Enabled = on
		end,
	}
	for _, from in { gui, if within then within.gui else nil } :: { any } do
		from:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
		if within then
			from:GetPropertyChangedSignal("AbsolutePosition"):Connect(layout)
		end
	end
	layout()
	return screen
end

-- A dark workshop backdrop that also covers the notch; `clear` lets the house show through
function UiKit.backdrop(root: Instance, clear: number): any
	local back = new("Frame", {
		Name = "Backdrop",
		Position = UDim2.fromOffset(-160, -160),
		Size = UDim2.new(1, 320, 1, 320),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = clear,
		Active = true,
		ZIndex = 0,
	}, root)
	UiKit.gradient(back, C.page, C.ink, 78)
	return back
end

-- Open screens, top last --------------------------------------------------------------------------------

type Open = { name: string, close: () -> () }
local stack: { Open } = {}

function UiKit.isPad(): boolean
	local input = UiKit.ctx.Input
	return input ~= nil and input.kind() == "gamepad"
end

function UiKit.device(): string
	local input = UiKit.ctx.Input
	if input then
		return input.kind()
	end
	return if UserInputService.TouchEnabled then "touch" else "mouse"
end

function UiKit.focus(button: any)
	GuiService.SelectedObject = if button and UiKit.isPad() then button else nil
end

-- Tells the kit a screen is open. `close` runs on B or Backspace while it is on top.
-- `under`: slides in below whatever is open already.
function UiKit.open(name: string, close: () -> (), focus: any?, under: boolean?)
	UiKit.closed(name)
	if under then
		table.insert(stack, 1, { name = name, close = close })
		return
	end
	table.insert(stack, { name = name, close = close })
	UiKit.focus(focus)
end

function UiKit.closed(name: string)
	for i = #stack, 1, -1 do
		if stack[i].name == name then
			table.remove(stack, i)
		end
	end
end

function UiKit.top(): string?
	local top = stack[#stack]
	return top and top.name
end

function UiKit.back()
	local top = stack[#stack]
	if top then
		top.close()
	end
end

-- Surfaces -----------------------------------------------------------------------------------------------

-- Three soft layers under a plate. No image needed.
function UiKit.shadow(parent: any, radius: number, depth: number?)
	local d = depth or 1
	for i = 1, 3 do
		local grow = i * 3 * d
		local layer = new("Frame", {
			Name = "Shadow",
			Position = UDim2.fromOffset(-grow, -grow + 5 * d),
			Size = UDim2.new(1, grow * 2, 1, grow * 2),
			BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.68 + i * 0.07,
			ZIndex = -1,
		}, parent)
		UiKit.corner(layer, radius + grow)
	end
end

type Surface = { holder: any, body: any }

local function surface(props: { [string]: any }, parent: Instance?, top: Color3, bottom: Color3, edge: Color3, edgeClear: number, radius: number?, shade: number?, clear: number?): Surface
	local holder = UiKit.group(props, parent)
	local r = radius or 10
	if shade ~= 0 then
		UiKit.shadow(holder, r, shade)
	end
	local body = new("Frame", {
		Name = "Body",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = clear or 0,
	}, holder)
	UiKit.corner(body, r)
	UiKit.gradient(body, top, bottom, 90)
	UiKit.stroke(body, edge, 1.25, edgeClear)
	return { holder = holder, body = body }
end

-- Navy plate. `clear` over the live game.
function UiKit.plate(props: { [string]: any }, parent: Instance?, radius: number?, clear: number?, shade: number?): Surface
	return surface(props, parent, C.navyUp, C.navy, C.navyLine, 0.35, radius, shade, clear)
end

-- Cream card stock
function UiKit.card(props: { [string]: any }, parent: Instance?, radius: number?, shade: number?): Surface
	return surface(props, parent, C.navy, C.ink, C.light, 0.8, radius, shade, 0)
end

-- A CanvasGroup painted with a gradient, for things that fade or clip as one. The paint is a frame behind the content: a
-- UIGradient on the CanvasGroup itself tints everything inside it. Returns the group and the gradient.
function UiKit.canvas(props: { [string]: any }, parent: Instance?, a: Color3, b: Color3, radius: number?): (any, any)
	props.BackgroundTransparency = 1
	local box = new("CanvasGroup", props, parent)
	UiKit.corner(box, radius)
	local paint = new("Frame", { Name = "Paint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = -5 }, box)
	UiKit.corner(paint, radius)
	return box, UiKit.gradient(paint, a, b)
end

-- Big moulded letters: a face with a gradient, a dark edge and a lip below, like the name on a trophy
export type Prize = { gui: any, set: (text: string, up: Color3?, down: Color3?, size: number?) -> (), width: () -> number }
function UiKit.prize(text: string, size: number, props: { [string]: any }, parent: Instance?, up: Color3?, down: Color3?, align: string?): Prize
	local box = UiKit.group(props, parent)
	local drop = UiKit.text(text, { Name = "Drop", Position = UDim2.fromOffset(0, size * 0.075), Size = UDim2.fromScale(1, 1) }, box, "display", size, C.ink, align or "Center")
	local rim = UiKit.outline(drop, size * 0.075, C.ink, 0)
	local face = UiKit.text(text, { Name = "Label", Size = UDim2.fromScale(1, 1), ZIndex = 2 }, box, "display", size, Color3.new(1, 1, 1), align or "Center")
	local edge = UiKit.outline(face, size * 0.045, C.brassDown, 0)
	local paint = new("UIGradient", { Rotation = 90 }, face)
	local shown = size
	local function dress(a: Color3, b: Color3)
		-- a hard break in the middle, the way light sits on polished metal
		paint.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, a:Lerp(Color3.new(1, 1, 1), 0.55)),
			ColorSequenceKeypoint.new(0.46, a),
			ColorSequenceKeypoint.new(0.54, b),
			ColorSequenceKeypoint.new(1, b:Lerp(a, 0.45)),
		})
		edge.Color = b:Lerp(C.ink, 0.62)
	end
	dress(up or C.brassUp, down or C.brass)
	return {
		gui = box,
		set = function(next: string, a: Color3?, b: Color3?, newSize: number?)
			drop.Text, face.Text = next, next
			if newSize then
				shown = newSize
				drop.TextSize, face.TextSize = newSize, newSize
				drop.Position = UDim2.fromOffset(0, newSize * 0.075)
				rim.Thickness, edge.Thickness = newSize * 0.075, newSize * 0.045
			end
			if a and b then
				dress(a, b)
			end
		end,
		width = function(): number
			return #face.Text * shown * 0.47
		end,
	}
end

-- A rubber stamp that slams down: NEW BEST, FOUND, YOURS
function UiKit.stamp(text: string, size: number, color: Color3, props: { [string]: any }, parent: Instance?, onNavy: boolean?): any
	props.Rotation = props.Rotation or -7
	props.Size = props.Size or UDim2.fromOffset(#text * size * 0.5 + size * 1.1, size * 1.5)
	local box = UiKit.group(props, parent)
	local plate = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = if onNavy then C.ink else C.cream, BackgroundTransparency = if onNavy then 0.1 else 0.15 }, box)
	UiKit.corner(plate, size * 0.25)
	UiKit.stroke(plate, color, math.max(2, size * 0.11), 0)
	UiKit.text(text, { Size = UDim2.fromScale(1, 0.97), ZIndex = 2 }, box, "display", size, color, "Center")
	return box
end

-- Mastery: five wing stripes, filled up to `rank`
function UiKit.rank(rank: number, props: { [string]: any }, parent: Instance?, onCard: boolean?): (any, (number) -> ())
	props.Size = props.Size or UDim2.fromOffset(58, 12)
	local box = UiKit.group(props, parent)
	local bars: { any } = {}
	for i = 1, 5 do
		local bar = new("Frame", { Position = UDim2.new((i - 1) / 5, 0, 0, 0), Size = UDim2.new(0.2, -3, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1) }, box)
		UiKit.corner(bar, 2)
		UiKit.gradient(bar, if onCard then C.brass else C.brassUp, if onCard then C.brassDown else C.brass)
		bars[i] = bar
	end
	local function set(n: number)
		for i, bar in bars do
			bar.UIGradient.Enabled = i <= n
			bar.BackgroundColor3 = if i <= n then Color3.new(1, 1, 1) elseif onCard then C.paperLine else C.navyLine
			bar.BackgroundTransparency = if i <= n then 0 else 0.45
		end
	end
	set(rank)
	return box, set
end

-- The three-band stripe printed on every box: red, cream, blue
function UiKit.stripes(props: { [string]: any }, parent: Instance?, vertical: boolean?): any
	local box = UiKit.group(props, parent)
	for i, color in { Ui.Team[1].main, C.cream, Ui.Team[2].main } do
		new("Frame", {
			BackgroundColor3 = color,
			Position = if vertical then UDim2.fromScale((i - 1) * 0.375, 0) else UDim2.fromScale(0, (i - 1) * 0.375),
			Size = if vertical then UDim2.fromScale(0.25, 1) else UDim2.fromScale(1, 0.25),
		}, box)
	end
	return box
end

-- The cutting mat things are built on: blue, with its printed grid
function UiKit.mat(parent: Instance): any
	local mat = new("Frame", { Name = "Mat", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true }, parent)
	UiKit.corner(mat, 14)
	UiKit.gradient(mat, C.mat, C.matDown, 100)
	UiKit.stroke(mat, C.navyLine, 1.5, 0.3)
	for i = 1, 11 do
		local clear = if i % 3 == 0 then 0.88 else 0.95
		new("Frame", { Position = UDim2.fromScale(i / 12, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.light, BackgroundTransparency = clear }, mat)
		new("Frame", { Position = UDim2.fromScale(0, i / 12), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.light, BackgroundTransparency = clear }, mat)
	end
	return mat
end

function UiKit.rule(props: { [string]: any }, parent: Instance?, color: Color3?, clear: number?): any
	props.BackgroundColor3 = color or C.paperLine
	props.BackgroundTransparency = clear or 0
	if props.Size == nil then
		props.Size = UDim2.new(1, 0, 0, 1)
	end
	return new("Frame", props, parent)
end

-- Red is a square mark, Blue a round one: never told apart by color alone
function UiKit.teamColors(team: number): any
	local settings = UiKit.ctx.Settings
	local set: any = if settings and settings.get("HighContrast") then Ui.TeamContrast else Ui.Team
	return set[team] or set[0]
end

function UiKit.mark(team: number, size: number, props: { [string]: any }, parent: Instance?): any
	local colors = UiKit.teamColors(team)
	props.Size = UDim2.fromOffset(size, size)
	props.BackgroundColor3 = Color3.new(1, 1, 1)
	local mark = new("Frame", props, parent)
	new("UICorner", { Name = "Round", CornerRadius = if team == 1 then UDim.new(0.18, 0) else UDim.new(1, 0) }, mark)
	UiKit.gradient(mark, colors.up, colors.main, 60).Name = "Paint"
	UiKit.stroke(mark, C.cream, math.max(1.5, size * 0.09))
	return mark
end

function UiKit.setMark(mark: any, team: number)
	local colors = UiKit.teamColors(team)
	mark.Round.CornerRadius = if team == 1 then UDim.new(0.18, 0) else UDim.new(1, 0)
	mark.Paint.Color = ColorSequence.new(colors.up, colors.main)
end

-- Progress bar: a milled groove with a glossy fill
export type Bar = { gui: any, set: (number, boolean?) -> (), color: (Color3, Color3) -> () }
function UiKit.bar(props: { [string]: any }, parent: Instance?, a: Color3, b: Color3, onCard: boolean?): Bar
	props.BackgroundColor3 = if onCard then C.grooveCard else C.groove
	props.BackgroundTransparency = if onCard then 0 else 0.2
	local groove = new("Frame", props, parent)
	UiKit.corner(groove)
	UiKit.stroke(groove, if onCard then C.grooveCardLine else C.navyLine, 1, 0.5)
	local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, groove)
	UiKit.corner(fill)
	local paint = UiKit.gradient(fill, a, b, 90)
	return {
		gui = groove,
		set = function(value: number, now: boolean?)
			local v = math.clamp(if value == value then value else 0, 0, 1)
			local size = UDim2.fromScale(v, 1)
			fill.Visible = v > 0.004
			if now then
				fill.Size = size
			else
				UiKit.tween(fill, Ui.Time.normal, { Size = size })
			end
		end,
		color = function(x: Color3, y: Color3)
			paint.Color = ColorSequence.new(x, y)
		end,
	}
end

-- Buttons -------------------------------------------------------------------------------------------------

local KINDS: { [string]: { up: Color3, down: Color3, lip: Color3, text: Color3, edge: Color3 } } = Theme.HudButton :: any

export type Button = {
	gui: any,
	face: any,
	label: any,
	set: (text: string?, kind: string?, enabled: boolean?) -> (),
	enabled: () -> boolean,
}

-- What gamepad selection looks like
function UiKit.ring(button: any, radius: number)
	local ring = new("Frame", { Name = "Ring", Position = UDim2.fromOffset(-5, -5), Size = UDim2.new(1, 10, 1, 10), BackgroundTransparency = 1 })
	UiKit.corner(ring, radius + 5)
	UiKit.stroke(ring, C.brassUp, 3)
	button.SelectionImageObject = ring
end

-- opts: text, kind, size (text), sound, radius, lip, onClick, props
function UiKit.button(opts: any, parent: Instance?): Button
	local props = opts.props or {}
	props.Text = ""
	props.AutoButtonColor = false
	local hit = new("TextButton", props, parent)
	local lip: number = opts.lip or 4
	local onClick: (() -> ())? = opts.onClick
	local radius = opts.radius or 9
	local base = new("Frame", { Name = "Lip", Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = C.ink }, hit)
	UiKit.corner(base, radius)
	local face = new("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -lip), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2 }, hit)
	UiKit.corner(face, radius)
	local paint = UiKit.gradient(face, C.brassUp, C.brass, 90)
	local edge = UiKit.stroke(face, C.light, 1.25, 0.3)
	local label = UiKit.text(opts.text or "", { Name = "Label", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, face, opts.font or "head", opts.size or 22, C.light, "Center")
	local on = true
	local kind = opts.kind or "navy"
	local function dress()
		local k = KINDS[if on then kind else "off"]
		paint.Color = ColorSequence.new(k.up, k.down)
		base.BackgroundColor3 = k.lip
		label.TextColor3 = k.text
		edge.Color = k.edge
	end
	dress()
	local function sink(down: boolean)
		UiKit.tween(face, 0.07, { Position = UDim2.fromOffset(0, if down then lip - 1 else 0) }, "Quad")
	end
	hit.MouseEnter:Connect(function()
		if on then
			UiKit.tween(edge, Ui.Time.fast, { Transparency = 0, Thickness = 2 })
			UiKit.sound("UiHover")
		end
	end)
	hit.MouseLeave:Connect(function()
		UiKit.tween(edge, Ui.Time.fast, { Transparency = 0.3, Thickness = 1.25 })
		sink(false)
	end)
	hit.InputBegan:Connect(function(input: InputObject)
		if on and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			sink(true)
		end
	end)
	hit.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sink(false)
		end
	end)
	hit.Activated:Connect(function()
		if not on then
			UiKit.sound("UiError")
			return
		end
		UiKit.sound(opts.sound or "UiTap")
		if onClick then
			onClick()
		end
	end)
	UiKit.ring(hit, radius)
	return {
		gui = hit,
		face = face,
		label = label,
		set = function(text: string?, newKind: string?, enabled: boolean?)
			if text then
				label.Text = text
			end
			kind = newKind or kind
			if enabled ~= nil then
				on = enabled
			end
			dress()
		end,
		enabled = function()
			return on
		end,
	}
end

-- A small key cap: "SHIFT", "RT"
function UiKit.key(text: string, props: { [string]: any }, parent: Instance?): any
	props.BackgroundColor3 = C.cream
	if props.Size == nil then
		props.Size = UDim2.fromOffset(16 + #text * 9, 24)
	end
	local cap = new("Frame", props, parent)
	UiKit.corner(cap, 5)
	UiKit.stroke(cap, C.ink, 1.5, 0.3)
	UiKit.text(text, { Name = "Label", Size = UDim2.fromScale(1, 1) }, cap, "head", 15, C.paperInk, "Center")
	return cap
end

-- Arrow head from two bars, pointing right. Turn the whole thing with Rotation.
function UiKit.chevron(size: number, color: Color3, props: { [string]: any }, parent: Instance?): any
	props.Size = UDim2.fromOffset(size, size)
	local box = UiKit.group(props, parent)
	for _, s in { -1, 1 } do
		local bar = new("Frame", {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5 + s * 0.2),
			Size = UDim2.fromScale(0.72, 0.2),
			Rotation = -s * 42,
			BackgroundColor3 = color,
		}, box)
		UiKit.corner(bar)
		UiKit.stroke(bar, C.ink, 1.25, 0.35)
	end
	return box
end

function UiKit.paintChevron(box: any, color: Color3)
	for _, bar in box:GetChildren() do
		if bar:IsA("Frame") then
			bar.BackgroundColor3 = color
		end
	end
end

-- Header strip for full-screen pages: title, parts, close. Leaves the top left to Roblox's own buttons.
export type Header = { gui: any, close: Button, extra: any }
function UiKit.header(root: Instance, title: string, sub: string, onClose: () -> ()): Header
	local strip = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 72), BackgroundTransparency = 1, ZIndex = 3 }, root)
	new("Frame", { Name = "Accent", Position = UDim2.fromOffset(Ui.TopLeft + 14, 16), Size = UDim2.fromOffset(3, 42), BackgroundColor3 = C.brass }, strip)
	UiKit.text(title, { Position = UDim2.fromOffset(Ui.TopLeft + 28, 9), Size = UDim2.fromOffset(330, 36) }, strip, "display", 32)
	UiKit.text(sub, { Position = UDim2.fromOffset(Ui.TopLeft + 29, 43), Size = UDim2.fromOffset(360, 18) }, strip, "body", Ui.Text.tiny, C.mute)
	local close = UiKit.button({
		text = "BACK",
		kind = "navy",
		size = 20,
		sound = "UiClose",
		onClick = onClose,
		props = { Name = "Close", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -16, 0, 8), Size = UDim2.fromOffset(104, Ui.Touch) },
	}, strip)
	UiKit.coinPill({ AnchorPoint = V2(1, 0), Position = UDim2.new(1, -134, 0, 14) }, strip)
	UiKit.rule({ Position = UDim2.new(0, -160, 0, 76), Size = UDim2.new(1, 320, 0, 1) }, strip, C.navyLine, 0.5)
	return { gui = strip, close = close, extra = strip }
end

-- 3D -------------------------------------------------------------------------------------------------------

export type View = {
	frame: any,
	world: any,
	camera: any,
	set: (any) -> (),
	shape: (number) -> (), -- new width / height
	aim: (number, number?) -> (), -- turn and tilt in degrees around the model
}

-- Moves a whole model. Never write CFrames part by part here: the parts are welded and would drag each other along.
function UiKit.place(model: Model, cf: CFrame)
	model:PivotTo(cf)
end

local function corners(root: Instance, fn: (Vector3) -> ())
	for _, part: any in root:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.98 then
			local half = part.Size / 2
			for i = 0, 7 do
				fn(part.CFrame * V3(
					if i % 2 == 0 then -half.X else half.X,
					if math.floor(i / 2) % 2 == 0 then -half.Y else half.Y,
					if i < 4 then -half.Z else half.Z
				))
			end
		end
	end
end

-- opts: yaw, tilt (degrees), fov, spin (fit every angle), aspect (width / height), margin, center
function UiKit.view(props: { [string]: any }, model: any, opts: any?, parent: Instance?): View
	local o = opts or {}
	props.Ambient = o.ambient or Theme.View.ambient
	props.LightColor = Theme.View.light
	local frame = new("ViewportFrame", props, parent)
	local world = new("WorldModel", {}, frame)
	local cam = new("Camera", { FieldOfView = o.fov or 24 }, frame)
	frame.CurrentCamera = cam
	local aspect = o.aspect or (if props.Size.Y.Offset > 0 and props.Size.X.Scale == 0 then props.Size.X.Offset / props.Size.Y.Offset else 1)
	local center, distance = V3(), 10
	local yaw, tilt = o.yaw or 215, o.tilt or 20

	local function look()
		local dir = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-tilt), 0, 0)
		cam.CFrame = CFrame.new(center) * dir * CFrame.new(0, 0, distance)
		frame.LightDirection = cam.CFrame:VectorToWorldSpace(V3(0.55, -1, -0.8))
	end
	local function fit()
		local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
		corners(world, function(p)
			lo, hi = lo:Min(p), hi:Max(p)
		end)
		if lo.X > hi.X then
			return
		end
		center = o.center or (lo + hi) / 2
		local tanY = math.tan(math.rad((o.fov or 24) / 2)) / (o.margin or 1.08)
		local tanX = tanY * aspect
		distance = 1
		for _, turn in if o.spin then { 0, 45, 90, 135, 180, 225, 270, 315 } else { yaw } do
			local basis = CFrame.new(center) * CFrame.Angles(0, math.rad(turn), 0) * CFrame.Angles(math.rad(-tilt), 0, 0)
			corners(world, function(p)
				local q = basis:PointToObjectSpace(p)
				distance = math.max(distance, q.Z + math.abs(q.X) / tanX, q.Z + math.abs(q.Y) / tanY)
			end)
		end
		look()
	end
	local view: View = {
		frame = frame,
		world = world,
		camera = cam,
		set = function(next: any)
			world:ClearAllChildren()
			if next then
				for _, m in if typeof(next) == "Instance" then { next } else next do
					m.Parent = world
				end
				fit()
			end
		end,
		shape = function(ratio: number)
			aspect = ratio
			fit()
		end,
		aim = function(newYaw: number, newTilt: number?)
			yaw, tilt = newYaw, newTilt or tilt
			look()
		end,
	}
	view.set(model)
	return view
end

-- What a knocked-out fort leaves: its own pieces in a heap
local function rubble(team: number): { Model }
	local pieces = ToyModel.split("base", { team = team, detail = false })
	for i, piece in pieces do
		local p, turn = (piece.PrimaryPart :: BasePart).CFrame.Position, i * 2.39996
		if p.Y < 4 then
			continue -- the book it all stood on lies where it lay
		end
		UiKit.place(piece, CFrame.new(p.X * 1.15 + math.cos(turn) * 5, p.Y * 0.22 + 4, p.Z * 1.15 + math.sin(turn) * 5) * CFrame.Angles(math.sin(turn * 3) * 1.1, turn, math.cos(turn * 2) * 1.1))
	end
	return pieces
end

-- A team's fort, the real model, looking as battered as its share of health says
export type Fort = { gui: any, view: View, share: (number) -> () }
function UiKit.fort(team: number, props: { [string]: any }, parent: Instance?, opts: any?): Fort
	local model = ToyModel.build("base", { team = team, detail = false })
	local view = UiKit.view(props, model, opts or { yaw = 205, tilt = 14, margin = 1, fov = 20 }, parent)
	local stage, fallen = 0, false
	return {
		gui = view.frame,
		view = view,
		share = function(share: number)
			if (share <= 0) ~= fallen then
				fallen = share <= 0
				model.Parent = nil
				view.set(if fallen then rubble(team) else model)
			end
			local now = 0
			for i, at in Missions.Base.stages do
				if share <= at then
					now = i
				end
			end
			if now ~= stage then
				stage = now
				ToyModel.stage(model, now)
			end
		end,
	}
end

-- Any toy as a little picture; nil for one that has no model yet
function UiKit.toy(kind: string, look: any?): Model?
	return if ToyModel.Kinds[kind] then ToyModel.build(kind, look or { detail = false }) else nil
end

local FINISH = {
	Gear = MeshKit.finish(C.brass, 0.2),
	Hub = MeshKit.finish(C.brassDown, 0.1),
	Red = MeshKit.finish(Ui.Team[1].main, 0.12),
	Blue = MeshKit.finish(Ui.Team[2].main, 0.12),
	Paper = MeshKit.finish(C.cream, 0.04),
	Navy = MeshKit.finish(C.navyUp, 0.1),
}

-- The currency: a real gold coin with a small plane struck on it
function UiKit.coin(): Model
	local l = MeshKit.list("coin")
	local z = Vector3.zAxis
	MeshKit.drum(l, "Edge", V3(), z, 5, 0.9)
	MeshKit.drum(l, "Gold", V3(), z, 4.1, 1)
	MeshKit.drum(l, "Edge", V3(), z, 3.6, 1.04)
	MeshKit.ball(l, "Gold", V3(0.7, 3, 1.3), CFrame.new())
	MeshKit.ball(l, "Gold", V3(3.1, 0.8, 1.3), CFrame.new(0, 0.3, 0))
	MeshKit.ball(l, "Gold", V3(1.4, 0.5, 1.3), CFrame.new(0, -1.1, 0))
	return MeshKit.build("Coin", l.specs, {
		Gold = { color = Theme.Coin.face, reflect = 0.1 },
		Edge = { color = Theme.Coin.edge, reflect = 0.1 },
	})
end

-- The settings gear
function UiKit.gear(): Model
	local list = MeshKit.list("gear")
	local z = Vector3.zAxis
	MeshKit.drum(list, "Paper", V3(), z, 3.6, 0.8)
	for i = 0, 7 do
		MeshKit.block(list, "Paper", V3(0.9, 0.9, 0.8), CFrame.Angles(0, 0, math.rad(i * 45)) * CFrame.new(0, 2, 0))
	end
	MeshKit.drum(list, "Dark", V3(), z, 1.6, 0.9)
	return MeshKit.build("Gear", list.specs, FINISH)
end

function UiKit.coinView(size: number, props: { [string]: any }, parent: Instance?): any
	props.Size = UDim2.fromOffset(size, size)
	return UiKit.view(props, UiKit.coin(), { yaw = 24, tilt = 8, fov = 20, aspect = 1, margin = 1, ambient = Theme.View.bright }, parent).frame
end

-- A turned wooden stand with a brass post, for a plane at the origin
function UiKit.stand(low: number): Model
	local list = MeshKit.list("stand")
	local up = Vector3.yAxis
	MeshKit.drum(list, "Wood", V3(0, low - 2.5, 0), up, 6.4, 0.42)
	MeshKit.drum(list, "Brass", V3(0, low - 2.22, 0), up, 5.7, 0.16)
	MeshKit.drum(list, "Wood", V3(0, low - 2.06, 0), up, 5.2, 0.3)
	MeshKit.drum(list, "Brass", V3(0, low - 1.8, 0), up, 1.5, 0.3)
	MeshKit.rod(list, "Brass", V3(0, low - 1.8, 0), V3(0, low + 0.5, 0), 0.34)
	return MeshKit.build("Stand", list.specs, { Wood = MeshKit.finish(C.wood, 0.12) })
end

-- The real pickup model for a weapon id, "glue" or "parts"
function UiKit.pickup(kind: string): Model
	if table.find(Combat.Loadout, kind) then -- the missile itself, as in the hangar
		return Demo.model(kind)
	end
	return PickupModel.build(kind)
end

-- "120" with a coin in front. Returns the holder and a function to change the text.
function UiKit.price(text: string, size: number, color: Color3, props: { [string]: any }, parent: Instance?, align: string?): (any, (string, Color3?) -> ())
	props.Size = props.Size or UDim2.fromOffset(size * 4, size * 1.3)
	local box = UiKit.group(props, parent)
	UiKit.list(box, true, size * 0.25, align or "Center", "Center")
	UiKit.coinView(math.floor(size * 1.25), { LayoutOrder = 1 }, box)
	local label = UiKit.text(text, { Name = "Label", LayoutOrder = 2, Size = UDim2.fromOffset(0, size * 1.3), AutomaticSize = Enum.AutomaticSize.X }, box, "number", size, color)
	return box, function(next: string, tint: Color3?)
		label.Text = next
		if tint then
			label.TextColor3 = tint
		end
	end
end

function UiKit.comma(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	return (string.gsub(out, "^(-?),", "%1"))
end

function UiKit.clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- Your coins, always live
function UiKit.coinPill(props: { [string]: any }, parent: Instance?): any
	props.Size = UDim2.fromOffset(136, 48)
	local pill = UiKit.plate(props, parent, 24, 0.1, 0)
	UiKit.coinView(38, { Position = UDim2.fromOffset(6, 5) }, pill.body)
	local label = UiKit.text("0", { Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, -58, 1, 0) }, pill.body, "number", 25, C.brassUp)
	local shown: number? = nil
	UiKit.onProfile(function(view)
		if shown and view.parts ~= shown and pill.holder.Parent then
			UiKit.count(shown, view.parts, 0.6, function(n)
				label.Text = UiKit.comma(n)
			end)
			if view.parts > shown then
				UiKit.pop(pill.body, 1.1)
			end
		else
			label.Text = UiKit.comma(view.parts)
		end
		shown = view.parts
	end)
	return pill.holder
end

-- Sound, server ---------------------------------------------------------------------------------------------

function UiKit.sound(name: string)
	local audio = UiKit.ctx.Audio
	if audio then
		audio.play(name)
	end
end

local profileFns: { (Types.ProfileView) -> () } = {}
UiKit.profile = nil :: Types.ProfileView?

-- Runs now if there is a profile, and again whenever it changes
-- `fn` may return true: it does not want to hear any more
function UiKit.onProfile(fn: (Types.ProfileView) -> ...any)
	table.insert(profileFns, fn)
	if UiKit.profile then
		fn(UiKit.profile)
	end
end

local function setProfile(view: any)
	if type(view) ~= "table" or type(view.parts) ~= "number" then
		return
	end
	UiKit.profile = view
	for _, fn in table.clone(profileFns) do
		if fn(view) == true then
			table.remove(profileFns, table.find(profileFns, fn))
		end
	end
end

local ERRORS: { [string]: string } = {
	parts = "Not enough coins yet",
	level = "Your pilot level is too low",
	busy = "One moment, then try again",
}

-- Yields. Always returns a table with `ok`.
function UiKit.action(name: string, data: any?, quiet: boolean?): any
	local ok, result = pcall(function()
		return Net.func("Action"):InvokeServer(name, data)
	end)
	local answer: any = if ok and type(result) == "table" then result else { ok = false, error = "No answer from the server. Try again." }
	if not answer.ok and not quiet then
		UiKit.sound("UiError")
		local err = tostring(answer.error or "That did not work")
		UiKit.toast(ERRORS[err] or err)
	end
	return answer
end

local toasts: Screen?
local toastSerial = 0
function UiKit.toast(text: string, time: number?)
	local screen: Screen = toasts or UiKit.screen("Toast", 90)
	toasts = screen
	toastSerial += 1
	local mine = toastSerial
	for _, old in screen.root:GetChildren() do
		if old:IsA("Frame") then
			old:Destroy()
		end
	end
	local plate = UiKit.plate({
		AnchorPoint = V2(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 20),
		Size = UDim2.fromOffset(math.clamp(80 + #text * 10, 220, 620), 52),
	}, screen.root, 10)
	UiKit.stripes({ Position = UDim2.fromOffset(14, 12), Size = UDim2.new(0, 11, 1, -24) }, plate.body, true)
	UiKit.text(text, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -50, 1, 0) }, plate.body, "body", Ui.Text.body)
	UiKit.tween(plate.holder, 0.3, { Position = UDim2.new(0.5, 0, 1, -28) }, "Back")
	task.delay(time or 2.6, function()
		if mine == toastSerial then
			plate.holder:Destroy()
		end
	end)
end

-- The match, read only ----------------------------------------------------------------------------------------

UiKit.state = nil :: any

function UiKit.now(): number
	return workspace:GetServerTimeNow()
end

function UiKit.get(name: string): any
	local s = UiKit.state
	return s and s:GetAttribute(name)
end

function UiKit.slot(n: number?): any
	local s = UiKit.state
	local slots = s and s:FindFirstChild("Slots")
	return if slots and n then slots:FindFirstChild(tostring(n)) else nil
end

-- Someone you came with: same squad, or a Roblox friend on your team
function UiKit.isMate(n: number?): boolean
	local mine, other = UiKit.slot(UiKit.mySlot()), UiKit.slot(n)
	if not mine or not other or mine == other or other:GetAttribute("UserId") == 0 or mine:GetAttribute("Team") ~= other:GetAttribute("Team") then
		return false
	end
	local squad = mine:GetAttribute("Squad") or 0
	if squad ~= 0 and other:GetAttribute("Squad") == squad then
		return true
	end
	local view = UiKit.profile
	return view ~= nil and type(view.friends) == "table" and table.find(view.friends, tostring(other:GetAttribute("Name"))) ~= nil
end

-- What is left of a team's base, 0 to 1
function UiKit.base(team: number): number
	return math.clamp(UiKit.get(if team == 1 then "RedBase" else "BlueBase") or 1, 0, 1)
end

-- The top middle of a team's fort: where its marker stands
function UiKit.baseTop(team: number): Vector3
	local spot = TargetRules.spot(team)
	return spot.cf.Position + V3(0, spot.half.Y + 5, 0)
end

-- Where anything with a number is now: planes 1 to 12, then bases, toys and job things (docs/MISSIONS.md 11)
function UiKit.pose(n: number): Vector3?
	if n <= 12 then
		local cf = UiKit.ctx.RemotePlanes.pose(n)
		return cf and cf.Position
	end
	local things = UiKit.ctx.Things
	local at: any = things and things.pose(n)
	if at then
		return if typeof(at) == "CFrame" then at.Position else at
	end
	local target = TargetRules.byNumber[n]
	return target and TargetRules.at(target, UiKit.now())
end

-- The team job, or nil: its folder (MatchState.Job) and its row in Missions.Jobs
function UiKit.job(): (any, any)
	local folder = UiKit.state and UiKit.state:FindFirstChild("Job")
	local kind = folder and folder:GetAttribute("Kind") or ""
	local def = (Missions.Jobs :: any)[kind]
	return if def then folder else nil, def
end

-- The ROLL button and its hint come after the first finished battle or the second mission; keys, bumpers and the flick always work
function UiKit.canRoll(): boolean
	local view: any = UiKit.profile
	local stats = view and view.stats or {}
	return (stats.match or 0) >= Ui.RollButton.matches or (stats.op or 0) >= Ui.RollButton.missions
end

-- Buttons come one by one to somebody who has never flown: first the stick and FIRE; "special" and "boost" when they are given
-- (Tutorial); "lock" and "speed" with the second mission. Whoever has played before has everything from the start.
local given: { [string]: boolean } = {}
local veteran: boolean? = nil
function UiKit.has(control: string): boolean
	local view: any = UiKit.profile
	if not view or view.status ~= "ready" then
		return true -- without the save nobody knows: rather too much than too little
	end
	local flown = view.stats and ((view.stats.op or 0) + (view.stats.match or 0)) or 0
	if veteran == nil then
		veteran = view.tutorialDone == true or flown > 0
	end
	if veteran or flown > 0 or given[control] or control == "fire" then
		return true
	elseif control == "lock" or control == "speed" then
		return UiKit.get("Mode") == "Battle" -- lessons are for missions; in a battle nobody waits
	end
	local op = UiKit.get("Mode") == "Op" and UiKit.state:FindFirstChild("Op")
	return not (op and op:GetAttribute("First") == true) -- flying along with friends: no lessons, so no waiting for them
end

function UiKit.give(control: string)
	given[control] = true
end

local seat: number? = nil
function UiKit.mySlot(): number?
	local me = Players.LocalPlayer.UserId
	local current = UiKit.slot(seat)
	if current and current:GetAttribute("UserId") == me then
		return seat
	end
	seat = nil
	for n = 1, 12 do
		local slot = UiKit.slot(n)
		if slot and slot:GetAttribute("UserId") == me then
			seat = n
			return n
		end
	end
	return nil
end

function UiKit.teamOf(slot: number?): number
	local s = UiKit.slot(slot)
	return (s and s:GetAttribute("Team")) or 0
end

function UiKit.nameOf(slot: number?): (string, boolean)
	local s = UiKit.slot(slot)
	if not s then
		return "", false
	end
	return tostring(s:GetAttribute("Name") or ""), s:GetAttribute("UserId") == 0
end

function UiKit.lookOf(slot: number?): (string, Types.Look)
	local s = UiKit.slot(slot)
	local function read(key: string): string
		return (s and s:GetAttribute(key)) or ""
	end
	return read("PlaneId"),
		{ paint = read("Paint"), decal = read("Decal"), trail = read("Trail"), burst = read("Burst"), propeller = read("Propeller"), hat = read("Hat"), team = UiKit.teamOf(slot), mastery = (s and s:GetAttribute("Mastery")) or 0 }
end

-- The plane at your next launch: your own, or the one you borrowed
function UiKit.flyingPlane(): string
	local view = UiKit.profile
	if not view then
		return Kits.Defaults.Plane
	end
	return if Kits.Planes[view.flying] then view.flying else view.equipped.Plane
end

function UiKit.mastery(planeId: string): number
	local view = UiKit.profile
	return (view and view.mastery and view.mastery[planeId]) or 0
end

-- What you wear, from the profile
function UiKit.myLook(team: number?): (string, Types.Look)
	local e: any = (UiKit.profile and UiKit.profile.equipped) or Kits.Defaults
	local id = UiKit.flyingPlane()
	return id, { mastery = UiKit.mastery(id), paint = e.Paint, decal = e.Decal, trail = e.Trail, burst = e.Burst, propeller = e.Propeller, hat = e.Hat, team = team or UiKit.myTeam() }
end

function UiKit.myTeam(): number
	local team = UiKit.teamOf(UiKit.mySlot())
	return if team == 0 then 1 else team
end

-- Levels ----------------------------------------------------------------------------------------------

-- 0..1 of the way through the current level
function UiKit.levelShare(view: Types.ProfileView): number
	return math.clamp(view.levelInto / math.max(view.levelNeed, 1), 0, 1)
end

-- Where a world point lands on a screen of `size` pixels: the whole glass, not camera.ViewportSize, which stops at the notch. Third value: is it in front of the camera?
function UiKit.project(cam: CFrame, fov: number, size: Vector2, point: Vector3): (number, number, boolean)
	local p = cam:PointToObjectSpace(point)
	local depth = math.max(math.abs(p.Z), 0.01)
	local k = size.Y / 2 / math.tan(math.rad(fov) / 2) / depth
	return size.X / 2 + p.X * k, size.Y / 2 - p.Y * k, p.Z < 0
end

local function typing(): boolean
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local bar: any = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return bar ~= nil and bar.IsFocused == true
end

-- Roblox's own screens ------------------------------------------------------------------------------------

-- They are not always there yet when we start, so keep asking for a while. `still` says whether it still matters.
local function core(fn: () -> (), still: () -> boolean)
	task.spawn(function()
		for _ = 1, 20 do
			if not still() or pcall(fn) then
				return
			end
			task.wait(0.5)
		end
	end)
end

local free: boolean? = nil -- flying with nothing open on top
local chatFor = "" -- the hands the chat was laid out for
-- Chat only shows in flight: small, top left, clear of the score. Phones start with it folded into its button.
-- In flight Roblox must not pick a button for a gamepad either, or the flight buttons stop working.
function UiKit.flight(on: boolean)
	if free == on and chatFor == UiKit.device() then
		return
	end
	free, chatFor = on, UiKit.device()
	GuiService.AutoSelectGuiEnabled = not on
	if on then
		GuiService.SelectedObject = nil
	end
	local touch = UiKit.device() == "touch"
	local window: any = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if window then
		local size = if touch then Ui.Chat.touch else Ui.Chat.desk
		window.HorizontalAlignment = Enum.HorizontalAlignment.Left
		window.VerticalAlignment = Enum.VerticalAlignment.Top
		window.WidthScale, window.HeightScale = size.X, size.Y
		window.Enabled = on
	end
	core(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, on)
		if on and touch then
			StarterGui:SetCore("ChatActive", false)
		end
	end, function()
		return free == on
	end)
end

-- Called by every controller's init; only the first call does anything
local ready = false
function UiKit.start(ctx: any)
	UiKit.ctx = ctx
	if ready then
		return
	end
	ready = true
	UiKit.state = ReplicatedStorage:WaitForChild("MatchState")
	TargetRules.follow(UiKit.state)
	-- the score, the results and the health bar are ours; there is nothing in the backpack
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
		core(function()
			StarterGui:SetCoreGuiEnabled(kind, false)
		end, function()
			return true
		end)
	end
	UiKit.flight(false)
	Net.event("Profile").OnClientEvent:Connect(setProfile)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB or (input.KeyCode == Enum.KeyCode.Backspace and not typing()) then
			UiKit.back()
		end
	end)
	task.spawn(function()
		-- the server may have sent the first profile before we were listening
		for _ = 1, 10 do
			if UiKit.profile then
				return
			end
			local answer = UiKit.action("GetProfile", nil, true)
			if answer.ok and not UiKit.profile then
				setProfile(answer.profile or answer)
			end
			task.wait(1)
		end
	end)
end

-- Roblox decides who may invite (age, parents, device). Yields
function UiKit.canInvite(): boolean
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(Players.LocalPlayer)
	end)
	return ok and can == true
end

-- Roblox's own invite window. The way into your squad travels with it as LaunchData, so a friend who taps it lands in your squad. Yields
local inviting = false
function UiKit.invite()
	if inviting then
		return
	end
	inviting = true
	if not UiKit.canInvite() then
		UiKit.toast("Roblox does not let you send invites right now")
	else
		local data = UiKit.action("InviteData", nil, true).data -- makes the squad first if there is none
		local ok = pcall(function()
			local options = Instance.new("ExperienceInviteOptions")
			if type(data) == "string" then
				options.LaunchData = data
			end
			SocialService:PromptGameInvite(Players.LocalPlayer, options)
		end)
		if not ok then
			UiKit.toast("The invite window did not open. Try again in a moment")
		end
	end
	inviting = false
end

return UiKit
