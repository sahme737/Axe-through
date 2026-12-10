--!strict
-- The Duckball logo, built from UI (no image upload needed): a striped beach-ball badge with
-- "DUCK" stacked over a big "BALL", chunky 3D lettering (a dark extruded edge under each word),
-- a thick outline and warm/cool gradients. Laid out on a 330 x 190 canvas and scaled to fit the
-- holder it's built into. Used by the home screen (UiKit.logo) and the match HUD.
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Logo = {}

Logo.Width = 330
Logo.Height = 190

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(46, 22, 70) -- outline and extrusion
local WHITE = Color3.new(1, 1, 1)

local function frame(parent: Instance, size: UDim2, pos: UDim2, color: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color or WHITE
	f.BackgroundTransparency = if transparency ~= nil then transparency else (if color then 0 else 1)
	f.Parent = parent
	return f
end

local function circle(parent: Instance, d: number, cx: number, cy: number, color: Color3, transparency: number?): Frame
	local f = frame(parent, UDim2.fromOffset(d, d), UDim2.fromOffset(cx - d / 2, cy - d / 2), color, transparency or 0)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	return f
end

-- a beach-ball stripe pattern as hard-stopped gradient bands
local function stripes(colors: { Color3 }): ColorSequence
	local keys = {}
	local n = #colors
	for i, c in colors do
		local a = (i - 1) / n
		local b = i / n
		table.insert(keys, ColorSequenceKeypoint.new(if i == 1 then 0 else a + 0.001, c))
		table.insert(keys, ColorSequenceKeypoint.new(b, c))
	end
	return ColorSequence.new(keys)
end

local function label(parent: Instance, text: string, size: number, pos: UDim2, frameSize: UDim2, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextWrapped = false
	l.Size = frameSize
	l.Position = pos
	l.Parent = parent
	return l
end

local function outline(l: TextLabel, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = l
end

-- One chunky word: a stack of dark copies underneath gives it depth, then the face on top.
local function word(parent: Instance, text: string, size: number, x: number, y: number, h: number, top: Color3, bottom: Color3, maxWidth: number)
	local w = TextService:GetTextSize(text, size, FONT, Vector2.new(10000, 1000)).X
	if w > maxWidth and w > 0 then
		size = math.floor(size * maxWidth / w)
	end
	local depth = math.max(3, math.floor(size / 14))
	for i = depth, 1, -1 do
		local e = label(parent, text, size, UDim2.fromOffset(x, y + i), UDim2.fromOffset(maxWidth + 20, h), INK)
		outline(e, 7)
		e.ZIndex = 1
	end
	local face = label(parent, text, size, UDim2.fromOffset(x, y), UDim2.fromOffset(maxWidth + 20, h), WHITE)
	face.ZIndex = 2
	outline(face, 7)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top:Lerp(WHITE, 0.35)),
		ColorSequenceKeypoint.new(0.45, top),
		ColorSequenceKeypoint.new(1, bottom),
	})
	g.Rotation = 90
	g.Parent = face
end

-- Build the logo into `holder`, scaled to its width. animate = spin the ball's stripes slowly.
function Logo.build(holder: GuiObject, scale: number, animate: boolean?): Frame
	local canvas = frame(holder, UDim2.fromOffset(Logo.Width, Logo.Height), UDim2.new())
	canvas.Name = "LogoCanvas"
	local sc = Instance.new("UIScale")
	sc.Scale = scale
	sc.Parent = canvas

	-- the beach-ball badge on the left
	local cx, cy, d = 80, 104, 138
	circle(canvas, d + 6, cx + 4, cy + 9, Color3.new(0, 0, 0), 0.72) -- drop shadow
	circle(canvas, d + 16, cx, cy, INK) -- outline
	local ball = circle(canvas, d, cx, cy, WHITE)
	local white = Instance.new("UIStroke")
	white.Color = WHITE
	white.Thickness = 4
	white.Parent = ball
	local g = Instance.new("UIGradient")
	g.Color = stripes({
		Color3.fromRGB(240, 56, 56),
		WHITE,
		Color3.fromRGB(46, 110, 240),
		Color3.fromRGB(255, 206, 40),
		WHITE,
		Color3.fromRGB(40, 196, 120),
	})
	g.Rotation = 20
	g.Parent = ball
	-- round shading so the flat disc reads as a ball
	local shade = circle(canvas, d, cx, cy, WHITE, 0)
	local sg = Instance.new("UIGradient")
	sg.Color = ColorSequence.new(WHITE, Color3.new(0, 0, 0))
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.45, 1),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	sg.Rotation = 55
	sg.Parent = shade
	circle(canvas, 20, cx, cy, WHITE) -- the cap where the panels meet
	local gloss = circle(canvas, 50, cx - 26, cy - 34, WHITE, 0.35)
	gloss.Size = UDim2.fromOffset(54, 26)
	gloss.Rotation = -32
	if animate then
		TweenService:Create(g, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 380 }):Play()
	end

	-- stacked lettering over the ball's right edge, tilted up a little
	local text = frame(canvas, UDim2.fromOffset(222, 184), UDim2.fromOffset(110, 2))
	text.Name = "Words"
	text.Rotation = -6
	text.ZIndex = 3
	word(text, "DUCK", 66, 12, 4, 74, Color3.fromRGB(255, 226, 120), Color3.fromRGB(255, 140, 40), 196)
	word(text, "BALL", 98, 0, 70, 104, Color3.fromRGB(150, 250, 255), Color3.fromRGB(30, 150, 240), 214)
	for _, d2 in text:GetDescendants() do
		if d2:IsA("GuiObject") then
			d2.ZIndex += 2 -- (above the ball)
		end
	end
	return canvas
end

return Logo
