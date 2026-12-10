--!strict
-- Small UI helpers shared by the home screen and the tutorial: rounded cards, strokes, gradients,
-- bubbly buttons with a press bounce, and a 1280x720 UIScale like the HUD's.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local UiKit = {}

UiKit.WHITE = Color3.new(1, 1, 1)
UiKit.BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)
UiKit.HEAVY = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
UiKit.MEDIUM = Font.fromName("BuilderSans", Enum.FontWeight.Medium)
UiKit.LOGO = Font.fromEnum(Enum.Font.FredokaOne)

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

-- The logo in the trailer's colours (text placeholder until a logo image exists).
function UiKit.logo(parent: Instance, scale: number): Frame
	local holder = UiKit.frame(parent, UDim2.fromOffset(330 * scale, 190 * scale), UDim2.new(), nil, nil, 1)
	holder.Name = "Logo"
	local function word(text: string, size: number, h: number, y: number, x: number, top: Color3, bottom: Color3, outline: number)
		local mint = Color3.fromRGB(120, 240, 200)
		local glow = UiKit.label(holder, text, UiKit.LOGO, size * scale, mint)
		glow.Size = UDim2.new(1, 0, 0, h * scale)
		glow.Position = UDim2.fromOffset(x * scale, y * scale)
		glow.TextXAlignment = Enum.TextXAlignment.Left
		glow.TextWrapped = false
		glow.Rotation = -5
		UiKit.stroke(glow, mint, (outline + 4) * scale, 0.35)
		local l = UiKit.label(holder, text, UiKit.LOGO, size * scale, UiKit.WHITE)
		l.Size = UDim2.new(1, 0, 0, h * scale)
		l.Position = UDim2.fromOffset(x * scale, y * scale)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextWrapped = false
		l.Rotation = -5
		l.ZIndex = 2
		UiKit.stroke(l, Color3.fromRGB(52, 26, 66), outline * scale)
		UiKit.gradient(l, top, bottom)
	end
	word("Duck Duck", 56, 62, 8, 34, Color3.fromRGB(255, 236, 178), Color3.fromRGB(255, 150, 54), 5)
	word("GOAL!", 112, 116, 58, 8, Color3.fromRGB(176, 255, 120), Color3.fromRGB(36, 206, 186), 7)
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

-- Pop something in: grow from small with a little overshoot.
function UiKit.popIn(scale: UIScale)
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- A 1280x720 layout scaled to the screen (clamped like the HUD).
function UiKit.autoScale(gui: ScreenGui): UIScale
	local s = Instance.new("UIScale")
	s.Parent = gui
	local function rescale()
		local v = gui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		s.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.65, Config.Hud.ScaleMax)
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
