--!strict
-- Tiny helpers for the chunky outlined-text UI style.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local P = Config.Palette

local Ui = {}

function Ui.corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

function Ui.stroke(parent: Instance, thickness: number?, color: Color3?, border: boolean?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or Config.Ui.StrokeThickness
	s.Color = color or P.UiStroke
	s.LineJoinMode = Enum.LineJoinMode.Round
	if border then
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	s.Parent = parent
	return s
end

function Ui.gradient(parent: Instance, a: Color3, b: Color3, rotation: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rotation or 90
	g.Parent = parent
	return g
end

export type TextProps = {
	Text: string,
	Size: UDim2,
	Position: UDim2?,
	Anchor: Vector2?,
	Color: Color3?,
	TextSize: number?,
	Align: Enum.TextXAlignment?,
	Stroke: number?,
	Name: string?,
	ZIndex: number?,
}

function Ui.text(parent: Instance, props: TextProps): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = props.Name or "Text"
	t.BackgroundTransparency = 1
	t.Size = props.Size
	t.Position = props.Position or UDim2.new()
	t.AnchorPoint = props.Anchor or Vector2.zero
	t.Font = Config.Ui.Font
	t.Text = props.Text
	t.TextColor3 = props.Color or P.UiText
	t.TextXAlignment = props.Align or Enum.TextXAlignment.Center
	if props.TextSize then
		t.TextSize = props.TextSize
	else
		t.TextScaled = true
	end
	t.ZIndex = props.ZIndex or 1
	Ui.stroke(t, props.Stroke or Config.Ui.StrokeThickness)
	t.Parent = parent
	return t
end

-- A HUD icon by its Config.Icons name: the uploaded 3D picture when its id is set,
-- otherwise the emoji. Returns the label so callers can place and tween it.
function Ui.icon(parent: Instance, name: string, size: UDim2, position: UDim2?, zindex: number?): GuiObject
	local id = Config.Icons[name]
	if id and id ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Icon"
		image.BackgroundTransparency = 1
		image.Image = id
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = size
		image.Position = position or UDim2.new()
		image.ZIndex = zindex or 1
		image.Parent = parent
		return image
	end
	local text = Instance.new("TextLabel")
	text.Name = "Icon"
	text.BackgroundTransparency = 1
	text.Font = Config.Ui.Font
	text.Text = Config.IconEmoji[name] or name
	text.TextScaled = true
	text.TextColor3 = P.UiText
	text.Size = size
	text.Position = position or UDim2.new()
	text.ZIndex = zindex or 1
	text.Parent = parent
	return text
end

function Ui.button(parent: Instance, text: string, color: Color3, size: UDim2, position: UDim2?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Size = size
	b.Position = position or UDim2.new()
	b.Font = Config.Ui.Font
	b.Text = text
	b.TextScaled = true
	b.TextColor3 = P.UiText
	Ui.corner(b, 8)
	Ui.stroke(b, 2.5, P.UiStroke, true)
	local ts = Ui.stroke(b, 2, P.UiStroke)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	Ui.gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.14, 0)
	pad.PaddingBottom = UDim.new(0.14, 0)
	pad.Parent = b
	b.Parent = parent
	return b
end

function Ui.pop(scale: UIScale)
	scale.Scale = 0.4
	TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

return Ui
