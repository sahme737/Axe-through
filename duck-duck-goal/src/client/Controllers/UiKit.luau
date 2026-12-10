--!strict
-- Small UI helpers shared by the home screen and the tutorial: rounded cards, strokes, gradients,
-- bubbly buttons with a press bounce, and a 1280x720 UIScale like the HUD's.
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TextFx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TextFx"))
local Input = require(script.Parent:WaitForChild("Input"))

local UiKit = {}

UiKit.WHITE = Color3.new(1, 1, 1)
UiKit.BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
UiKit.HEAVY = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
UiKit.MEDIUM = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
UiKit.LOGO = Font.fromEnum(Enum.Font.FredokaOne)

-- The shared text style (TextFx presets Title / Display / Label / Small: gradient fill, outline,
-- soft drop shadow). Keeps the label's own font unless the override says otherwise.
function UiKit.fx(label: TextLabel, preset: string, overrides: TextFx.Overrides?)
	local o: TextFx.Overrides = overrides or {}
	if o.font == nil and o.keepFont == nil then
		o.keepFont = true
	end
	TextFx.apply(label, preset, o)
end

function UiKit.corner(parent: Instance, radius: UDim?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0, 16)
	c.Parent = parent
	return c
end

function UiKit.stroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = if parent:IsA("TextLabel") or parent:IsA("TextButton")
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UiKit.borderStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = UiKit.stroke(parent, color, thickness, transparency)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return s
end

function UiKit.gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

function UiKit.frame(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2?, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundColor3 = color or UiKit.WHITE
	f.BackgroundTransparency = transparency or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

function UiKit.label(parent: Instance, text: string, font: Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextWrapped = true
	l.Size = UDim2.fromScale(1, 1)
	l.Parent = parent
	return l
end

-- A text that shrinks to fit its box, never above `size`.
function UiKit.fit(l: TextLabel | TextButton, size: number)
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.MinTextSize = math.min(size, Config.Hud.MinTextSize)
	c.Parent = l
end

-- The "Duckball" logo: one word on one line, "DUCK" in cream-orange and "BALL!" in green-teal,
-- thick dark plum outline with a mint glow (text placeholder until a logo image exists).
function UiKit.logo(parent: Instance, scale: number): Frame
	local holder = UiKit.frame(parent, UDim2.fromOffset(330 * scale, 190 * scale), UDim2.new(), nil, nil, 1)
	holder.Name = "Logo"
	local row = UiKit.frame(holder, UDim2.new(1, 0, 0, 96 * scale), UDim2.fromOffset(0, 40 * scale), nil, nil, 1)
	row.Name = "Row"
	row.Rotation = -5
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	local function word(text: string, order: number, size: number, top: Color3, bottom: Color3, outline: number)
		local mint = Color3.fromRGB(120, 240, 200)
		local box = UiKit.frame(row, UDim2.fromScale(0, 1), UDim2.new(), nil, nil, 1)
		box.AutomaticSize = Enum.AutomaticSize.X
		box.LayoutOrder = order
		local glow = UiKit.label(box, text, UiKit.LOGO, size * scale, mint)
		glow.TextWrapped = false
		glow.AutomaticSize = Enum.AutomaticSize.X
		glow.Size = UDim2.fromScale(0, 1)
		UiKit.stroke(glow, mint, (outline + 4) * scale, 0.35)
		local l = UiKit.label(box, text, UiKit.LOGO, size * scale, UiKit.WHITE)
		l.TextWrapped = false
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.ZIndex = 2
		UiKit.stroke(l, Color3.fromRGB(52, 26, 66), outline * scale)
		UiKit.gradient(l, top, bottom)
	end
	-- one line: shrink the letters until both words (and their outlines) fit inside the holder, so the
	-- logo never runs into what sits to its right (the level strip on the home screen)
	local size = 58
	local outline = 7
	local room = holder.Size.X.Offset - 2 * (outline + 4) * scale - 12 * scale -- (the tilt needs a little slack)
	local wide = TextService:GetTextSize("DUCKBALL!", size * scale, Enum.Font.FredokaOne, Vector2.new(10000, 1000)).X
	if wide > room and wide > 0 then
		size = math.floor(size * room / wide)
	end
	word("DUCK", 1, size, Color3.fromRGB(255, 236, 178), Color3.fromRGB(255, 150, 54), outline)
	word("BALL!", 2, size, Color3.fromRGB(176, 255, 120), Color3.fromRGB(36, 206, 186), outline)
	return holder
end

export type Button = {
	Root: TextButton,
	Title: TextLabel,
	Gradient: UIGradient,
	Scale: UIScale,
	SetColors: (Button, { Color3 }) -> (),
}

-- A bubbly button: gradient fill, white rim, dark text, a bounce on hover and press.
function UiKit.button(parent: Instance, text: string, size: UDim2, pos: UDim2, colors: { Color3 }, textSize: number): Button
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = ""
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = UiKit.WHITE
	b.BorderSizePixel = 0
	b.Parent = parent
	UiKit.corner(b, UDim.new(0.5, 0))
	local grad = UiKit.gradient(b, colors[1], colors[2] or colors[1])
	UiKit.borderStroke(b, UiKit.WHITE, 3, 0.1)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	local title = UiKit.label(b, text, UiKit.HEAVY, textSize, Config.Home.Navy)
	title.Size = UDim2.new(1, -24, 1, -6)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	UiKit.fit(title, textSize)
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.05 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, info, { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(scale, info, { Scale = 1.05 }):Play()
	end)
	local button: Button = {
		Root = b,
		Title = title,
		Gradient = grad,
		Scale = scale,
		SetColors = function(self: Button, c: { Color3 })
			self.Gradient.Color = ColorSequence.new(c[1], c[2] or c[1])
		end,
	}
	return button
end

export type Chunky = {
	Holder: Frame, -- position and size this one
	Root: TextButton, -- the face: connect Activated here
	Title: TextLabel,
	Sub: TextLabel?,
	Gradient: UIGradient,
	Base: Frame,
	SetColors: (Chunky, { Color3 }) -> (),
}

export type ChunkyOptions = {
	Icon: string?, -- an emoji on the left
	Sub: string?, -- a smaller line under the title
	Shine: boolean?, -- a glint sweeps across now and then (primary buttons)
	Depth: number?, -- how far the face sits above its base (px)
	Radius: UDim?,
	Font: Font?,
}

local function darken(c: Color3, f: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), f)
end
UiKit.darken = darken

-- A ring that grows and fades from the middle of a button when it's pressed.
function UiKit.ripple(face: GuiObject, color: Color3?)
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.3, 0.3)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 8
	ring.Parent = face
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = ring
	UiKit.corner(ring, UDim.new(0.5, 0))
	local s = UiKit.borderStroke(ring, color or UiKit.WHITE, 6, 0.1)
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = UDim2.fromScale(1.6, 1.6) }):Play()
	TweenService:Create(s, info, { Transparency = 1, Thickness = 1 }):Play()
	task.delay(0.5, function()
		ring:Destroy()
	end)
end

-- A glint that sweeps across a rounded button every few seconds.
function UiKit.shine(face: GuiObject, radius: UDim)
	local glint = Instance.new("Frame")
	glint.Name = "Shine"
	glint.Size = UDim2.fromScale(1, 1)
	glint.BackgroundColor3 = UiKit.WHITE
	glint.BackgroundTransparency = 0
	glint.BorderSizePixel = 0
	glint.ZIndex = 4
	glint.Parent = face
	UiKit.corner(glint, radius)
	local g = Instance.new("UIGradient")
	g.Rotation = 20
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Offset = Vector2.new(-1, 0)
	g.Parent = glint
	task.spawn(function()
		while glint.Parent do
			-- only sweep while it can be seen
			local group = face:FindFirstAncestorWhichIsA("CanvasGroup")
			local gui = face:FindFirstAncestorWhichIsA("LayerCollector")
			if face.Visible and (group == nil or group.Visible) and (gui == nil or gui.Enabled) then
				g.Offset = Vector2.new(-1, 0)
				TweenService:Create(g, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Offset = Vector2.new(1, 0) }):Play()
			end
			task.wait(3.2)
		end
	end)
end

-- A chunky "keycap" button for the home menus: a darker base under a glossy gradient face that
-- lifts on hover, sinks into the base on press, and rings on click. White title with a dark rim.
function UiKit.chunky(parent: Instance, text: string, size: UDim2, colors: { Color3 }, textSize: number, opts: ChunkyOptions?): Chunky
	local o: ChunkyOptions = opts or {}
	local depth = o.Depth or 7
	local radius = o.Radius or UDim.new(0, 22)
	local holder = Instance.new("Frame")
	holder.Name = text
	holder.BackgroundTransparency = 1
	holder.Size = size
	holder.Parent = parent
	local base = UiKit.frame(holder, UDim2.new(1, 0, 1, -depth), UDim2.fromOffset(0, depth), nil, darken(colors[2] or colors[1], 0.35))
	base.Name = "Base"
	UiKit.corner(base, radius)
	-- soft shadow under everything
	local shadow = UiKit.frame(holder, UDim2.new(1, 8, 1, -depth + 6), UDim2.fromOffset(-4, depth + 4), nil, Color3.new(0, 0, 0), 0.7)
	shadow.ZIndex = 0
	UiKit.corner(shadow, radius)
	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.AutoButtonColor = false
	face.Text = ""
	face.Size = UDim2.new(1, 0, 1, -depth)
	face.Position = UDim2.new()
	face.BackgroundColor3 = UiKit.WHITE
	face.BorderSizePixel = 0
	face.ZIndex = 2
	face.Selectable = true
	face.Parent = holder
	UiKit.corner(face, radius)
	local grad = UiKit.gradient(face, colors[1], colors[2] or colors[1])
	UiKit.borderStroke(face, UiKit.WHITE, 3, 0.05)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	-- gloss on the top half
	local gloss = UiKit.frame(face, UDim2.new(1, -10, 0.48, 0), UDim2.fromOffset(5, 4), nil, UiKit.WHITE, 0)
	gloss.ZIndex = 3
	UiKit.corner(gloss, radius)
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new(0.55, 1)
	gg.Parent = gloss
	if o.Shine then
		UiKit.shine(face, radius)
	end
	local textLeft = 16
	if o.Icon then
		local icon = UiKit.label(face, o.Icon, UiKit.BOLD, textSize * 1.25, UiKit.WHITE)
		icon.TextWrapped = false
		icon.Size = UDim2.new(0, textSize * 1.7, 1, 0)
		icon.Position = UDim2.fromOffset(14, 0)
		icon.ZIndex = 5
		textLeft = 14 + textSize * 1.7
	end
	local outline = darken(colors[2] or colors[1], 0.5)
	local title = UiKit.label(face, text, o.Font or UiKit.LOGO, textSize, UiKit.WHITE)
	title.ZIndex = 5
	title.TextWrapped = false
	title.Size = UDim2.new(1, -(textLeft + 16), if o.Sub then 0.58 else 1, 0)
	title.Position = UDim2.fromOffset(textLeft, 0)
	title.TextXAlignment = if o.Icon then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	if o.Sub then
		title.TextYAlignment = Enum.TextYAlignment.Bottom
	end
	UiKit.fit(title, textSize)
	UiKit.fx(title, "Title", {
		top = UiKit.WHITE,
		bottom = (colors[1]):Lerp(UiKit.WHITE, 0.55),
		stroke = outline,
		thickness = math.max(2, textSize / 14),
		shadowColor = darken(colors[2] or colors[1], 0.65),
		shadowOffset = Vector2.new(0, math.max(2, textSize / 18)),
	})
	local sub: TextLabel? = nil
	if o.Sub then
		local sl = UiKit.label(face, o.Sub, UiKit.BOLD, math.max(Config.Hud.MinTextSize + 2, textSize * 0.42), UiKit.WHITE)
		sl.ZIndex = 5
		sl.TextTransparency = 0.05
		sl.Size = UDim2.new(1, -(textLeft + 16), 0.36, 0)
		sl.Position = UDim2.new(0, textLeft, 0.58, 0)
		sl.TextXAlignment = title.TextXAlignment
		sl.TextYAlignment = Enum.TextYAlignment.Top
		UiKit.fx(sl, "Label", { stroke = outline, shadowColor = darken(colors[2] or colors[1], 0.65) })
		sub = sl
	end

	local fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local springy = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local hovering = false
	local function rest()
		TweenService:Create(face, springy, { Position = UDim2.fromOffset(0, if hovering then -3 else 0) }):Play()
		TweenService:Create(scale, springy, { Scale = if hovering then 1.04 else 1 }):Play()
	end
	local function hover(on: boolean)
		hovering = on
		rest()
	end
	face.MouseEnter:Connect(function()
		hover(true)
	end)
	face.MouseLeave:Connect(function()
		hover(false)
	end)
	face.SelectionGained:Connect(function()
		hover(true)
	end)
	face.SelectionLost:Connect(function()
		hover(false)
	end)
	face.MouseButton1Down:Connect(function()
		TweenService:Create(face, fast, { Position = UDim2.fromOffset(0, depth - 1) }):Play()
		TweenService:Create(scale, fast, { Scale = 0.98 }):Play()
	end)
	face.MouseButton1Up:Connect(rest)
	face.Activated:Connect(function()
		UiKit.ripple(face)
		rest()
	end)

	local c: Chunky = {
		Holder = holder,
		Root = face,
		Title = title,
		Sub = sub,
		Gradient = grad,
		Base = base,
		SetColors = function(self: Chunky, cs: { Color3 })
			self.Gradient.Color = ColorSequence.new(cs[1], cs[2] or cs[1])
			self.Base.BackgroundColor3 = darken(cs[2] or cs[1], 0.35)
		end,
	}
	return c
end

-- Pop something in: grow from small with a little overshoot.
function UiKit.popIn(scale: UIScale)
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- A 1280x720 layout scaled to the screen (floor 0.65; on touch Config.Hud.TouchScaleMin, via Input).
function UiKit.autoScale(gui: ScreenGui): UIScale
	local s = Instance.new("UIScale")
	s.Parent = gui
	local function rescale()
		local v = gui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		s.Scale = Input.uiScale(v, 0.65)
	end
	rescale()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	return s
end

-- A full-screen holder for a layout drawn at 1280x720 and scaled to the screen: lay children out
-- relative to it (scale positions reach the real screen edges).
function UiKit.stage(gui: ScreenGui): Frame
	local scale = UiKit.autoScale(gui)
	local stage = UiKit.frame(gui, UDim2.fromOffset(1280, 720), UDim2.new(), nil, nil, 1)
	stage.Name = "Stage"
	-- keep the stage the screen's shape (in layout pixels), so edge-anchored items reach the edges
	local function fitStage()
		local v = gui.AbsoluteSize
		local sc = math.max(scale.Scale, 0.01)
		stage.Size = UDim2.fromOffset(v.X / sc, v.Y / sc)
	end
	fitStage()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitStage)
	scale:GetPropertyChangedSignal("Scale"):Connect(fitStage)
	return stage
end

return UiKit
