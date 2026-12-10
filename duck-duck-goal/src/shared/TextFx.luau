--!strict
-- TextFx: one polished type system for every TextLabel (in-match HUD, replay dressing, menus).
--
--   local h = TextFx.apply(label, "Title", { top = ..., bottom = ..., stroke = ... })
--   h:setColors(top, bottom?, stroke?)   -- e.g. team colours, overtime gold
--   h:destroy()                          -- removes what apply added (also automatic when the label is destroyed)
--   TextFx.get(label) -> Handle?
--   TextFx.shine(label, duration?)       -- one-shot glossy sweep across the letters
--   TextFx.pop(label, scale?)            -- quick scale punch (UIScale)
--
-- A preset (Config.TextFx.Presets: Title, Display, Label, Small) sets the font, a vertical UIGradient
-- fill, a navy Contextual UIStroke (Contextual strokes are not tinted by the gradient; Border ones
-- would be) and a soft drop shadow: a dark copy of the label, one ZIndex below, offset down. The
-- copy follows the label's text, size, position, anchor, rotation, font, alignment, wrapping,
-- scaling, visibility and transparency, and mirrors its UITextSizeConstraint, UISizeConstraint,
-- UIScale and UIPadding children (so TextScaled labels and pops line up). It works inside a
-- CanvasGroup. No shadow when the parent has a UIListLayout / UIGridLayout (the copy would join the
-- layout): wrap the label in a Frame if it needs one. After apply, TextColor3 is a tint multiplied
-- into the fill (white = the fill as set), so colour tweens on TextColor3 still work.
-- Static text does no per-frame work: the copy is kept in sync by property-changed signals.
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("Config"))

local C = Config.TextFx
local WHITE = Color3.new(1, 1, 1)

type Preset = {
	Font: Font,
	Top: Color3,
	Bottom: Color3,
	Stroke: Color3,
	StrokeThickness: number,
	StrokeTransparency: number,
	Shadow: boolean,
	ShadowColor: Color3,
	ShadowOffset: Vector2,
	ShadowTransparency: number,
}

export type Overrides = {
	top: Color3?,
	bottom: Color3?,
	stroke: Color3?,
	thickness: number?, -- outline thickness; 0 = no outline
	strokeTransparency: number?,
	font: Font?, -- instead of the preset's font
	keepFont: boolean?, -- leave the label's font alone
	shadow: boolean?, -- false: no drop shadow
	shadowColor: Color3?,
	shadowOffset: Vector2?,
	shadowTransparency: number?,
	shadowStroke: Color3?, -- outline colour of the shadow copy (default: the shadow colour)
}

export type Handle = {
	Label: TextLabel,
	Gradient: UIGradient,
	Stroke: UIStroke,
	Shadow: TextLabel?,
	setColors: (self: Handle, top: Color3, bottom: Color3?, stroke: Color3?) -> (),
	destroy: (self: Handle) -> (),
}

local presets = C.Presets :: { [string]: Preset }

local TextFx = {}

local registry: { [TextLabel]: Handle } = setmetatable({}, { __mode = "k" }) :: any

-- copied straight onto the shadow whenever they change on the label
local COPY: { [string]: boolean } = {
	Text = true,
	Size = true,
	AnchorPoint = true,
	Rotation = true,
	TextScaled = true,
	TextSize = true,
	FontFace = true,
	TextXAlignment = true,
	TextYAlignment = true,
	TextWrapped = true,
	TextTruncate = true,
	RichText = true,
	LineHeight = true,
	AutomaticSize = true,
	SizeConstraint = true,
	MaxVisibleGraphemes = true,
	Visible = true,
}

-- layout and sizing children mirrored onto the shadow
local MIRROR: { [string]: boolean } = {
	UITextSizeConstraint = true,
	UISizeConstraint = true,
	UIScale = true,
	UIPadding = true,
}

local function hasLayout(parent: Instance?): boolean
	return parent ~= nil and parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
end

function TextFx.get(label: TextLabel): Handle?
	return registry[label]
end

function TextFx.apply(label: TextLabel, presetName: string, overrides: Overrides?): Handle
	local old = registry[label]
	if old then
		old:destroy()
	end
	local p = presets[presetName]
	if not p then
		warn("TextFx: no preset " .. presetName .. ", using Label")
		p = presets.Label
	end
	local o: Overrides = overrides or {}

	if o.font then
		label.FontFace = o.font
	elseif not o.keepFont then
		label.FontFace = p.Font
	end
	label.TextColor3 = WHITE
	-- a TextLabel's own stroke property would double the outline
	label.TextStrokeTransparency = 1

	-- fill
	local gradient = label:FindFirstChildOfClass("UIGradient")
	local ownGradient = gradient == nil
	local g: UIGradient = gradient or Instance.new("UIGradient")
	g.Rotation = 90
	g.Offset = Vector2.zero
	g.Transparency = NumberSequence.new(0)
	g.Color = ColorSequence.new(o.top or p.Top, o.bottom or o.top or p.Bottom)
	g.Parent = label

	-- outline
	local existing = label:FindFirstChildOfClass("UIStroke")
	local ownStroke = existing == nil
	local s: UIStroke = existing or Instance.new("UIStroke")
	local thickness = o.thickness or p.StrokeThickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Color = o.stroke or p.Stroke
	s.Thickness = math.max(thickness, 0)
	s.Transparency = o.strokeTransparency or p.StrokeTransparency
	s.Enabled = thickness > 0
	s.Parent = label

	local connections: { RBXScriptConnection } = {}
	local cleanups: { () -> () } = {}
	local shadow: TextLabel? = nil
	local wantShadow = if o.shadow == nil then p.Shadow else o.shadow
	if wantShadow then
		local offset = o.shadowOffset or p.ShadowOffset
		local alpha = 1 - (o.shadowTransparency or p.ShadowTransparency) -- shadow opacity
		local sh = Instance.new("TextLabel")
		sh.Name = label.Name .. "_Shadow"
		sh.BackgroundTransparency = 1
		sh.Active = false
		sh.TextColor3 = o.shadowColor or p.ShadowColor
		sh.TextStrokeTransparency = 1
		for prop in COPY do
			(sh :: any)[prop] = (label :: any)[prop]
		end
		local shStroke = Instance.new("UIStroke")
		shStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		shStroke.LineJoinMode = Enum.LineJoinMode.Round
		shStroke.Color = o.shadowStroke or o.shadowColor or p.ShadowColor
		shStroke.Thickness = s.Thickness
		shStroke.Enabled = s.Enabled
		shStroke.Parent = sh

		local function syncTransparency()
			local t = 1 - (1 - label.TextTransparency) * alpha
			sh.TextTransparency = t
			shStroke.Transparency = 1 - (1 - label.TextTransparency) * (1 - s.Transparency) * alpha
		end
		local function syncPosition()
			sh.Position = label.Position + UDim2.fromOffset(offset.X, offset.Y)
		end
		local function syncZ()
			sh.ZIndex = label.ZIndex - 1
		end
		local function syncParent()
			local parent = label.Parent
			sh.Parent = if parent and not hasLayout(parent) then parent else nil
		end
		syncTransparency()
		syncPosition()
		syncZ()

		-- mirrored children (constraints, scale, padding)
		local mirrors: { [Instance]: Instance } = {}
		local mirrorConns: { [Instance]: RBXScriptConnection } = {}
		local function addMirror(child: Instance)
			if not MIRROR[child.ClassName] or mirrors[child] then
				return
			end
			local copy = child:Clone()
			copy.Parent = sh
			mirrors[child] = copy
			mirrorConns[child] = child.Changed:Connect(function(prop: string)
				if prop ~= "Parent" and prop ~= "Name" then
					pcall(function()
						(copy :: any)[prop] = (child :: any)[prop]
					end)
				end
			end)
		end
		local function removeMirror(child: Instance)
			local copy = mirrors[child]
			if copy then
				copy:Destroy()
				mirrors[child] = nil
			end
			local conn = mirrorConns[child]
			if conn then
				conn:Disconnect()
				mirrorConns[child] = nil
			end
		end
		for _, child in label:GetChildren() do
			addMirror(child)
		end
		table.insert(connections, label.ChildAdded:Connect(addMirror))
		table.insert(connections, label.ChildRemoved:Connect(removeMirror))
		table.insert(cleanups, function()
			for _, conn in mirrorConns do
				conn:Disconnect()
			end
			table.clear(mirrorConns)
		end)

		table.insert(
			connections,
			label.Changed:Connect(function(prop: string)
				if COPY[prop] then
					(sh :: any)[prop] = (label :: any)[prop]
				elseif prop == "Position" then
					syncPosition()
				elseif prop == "TextTransparency" then
					syncTransparency()
				elseif prop == "ZIndex" then
					syncZ()
				end
			end)
		)
		table.insert(
			connections,
			label.AncestryChanged:Connect(function(child: Instance)
				if child == label then
					syncParent()
				end
			end)
		)
		table.insert(
			connections,
			s.Changed:Connect(function(prop: string)
				if prop == "Thickness" then
					shStroke.Thickness = s.Thickness
				elseif prop == "Enabled" then
					shStroke.Enabled = s.Enabled
				elseif prop == "Transparency" then
					syncTransparency()
				end
			end)
		)
		syncParent()
		shadow = sh
	end

	local handle: Handle
	local dead = false
	handle = {
		Label = label,
		Gradient = g,
		Stroke = s,
		Shadow = shadow,
		setColors = function(_: Handle, top: Color3, bottom: Color3?, strokeColor: Color3?)
			g.Color = ColorSequence.new(top, bottom or top)
			if strokeColor then
				s.Color = strokeColor
			end
		end,
		destroy = function(_: Handle)
			if dead then
				return
			end
			dead = true
			for _, conn in connections do
				conn:Disconnect()
			end
			table.clear(connections)
			for _, fn in cleanups do
				fn()
			end
			table.clear(cleanups)
			if shadow then
				shadow:Destroy()
			end
			if ownGradient then
				g:Destroy()
			end
			if ownStroke then
				s:Destroy()
			end
			if registry[label] == handle then
				registry[label] = nil
			end
		end,
	}
	table.insert(
		connections,
		label.Destroying:Connect(function()
			handle:destroy()
		end)
	)
	registry[label] = handle
	return handle
end

-- a bright band in the middle of an otherwise clear gradient; slide it with Offset -1 -> 1
local function band(): NumberSequence
	local w = math.clamp(C.ShineWidth, 0.01, 0.45)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5 - w, 1),
		NumberSequenceKeypoint.new(0.5, C.ShinePeak),
		NumberSequenceKeypoint.new(0.5 + w, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- One glossy sweep: a white copy of the label, as its child (children draw above their parent),
-- masked by its own gradient to a slanted band that slides across once, then removed.
function TextFx.shine(label: TextLabel, duration: number?)
	local old = label:FindFirstChild("TextFxShine")
	if old then
		old:Destroy()
	end
	local s = Instance.new("TextLabel")
	s.Name = "TextFxShine"
	s.BackgroundTransparency = 1
	s.Active = false
	s.Size = UDim2.fromScale(1, 1)
	s.TextColor3 = WHITE
	s.TextStrokeTransparency = 1
	for prop in COPY do
		if prop ~= "Size" and prop ~= "AnchorPoint" and prop ~= "Rotation" and prop ~= "AutomaticSize" and prop ~= "SizeConstraint" then
			(s :: any)[prop] = (label :: any)[prop]
		end
	end
	s.Visible = true
	s.TextTransparency = label.TextTransparency
	s.ZIndex = label.ZIndex
	for _, child in label:GetChildren() do
		if child:IsA("UITextSizeConstraint") then
			child:Clone().Parent = s
		end
	end
	local g = Instance.new("UIGradient")
	g.Rotation = C.ShineRotation
	g.Transparency = band()
	g.Offset = Vector2.new(-1, 0)
	g.Parent = s
	s.Parent = label
	local textConn = label:GetPropertyChangedSignal("Text"):Connect(function()
		s.Text = label.Text
	end)
	local tween = TweenService:Create(g, TweenInfo.new(duration or C.ShineTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, C.ShineDelay), {
		Offset = Vector2.new(1, 0),
	})
	tween.Completed:Once(function()
		textConn:Disconnect()
		s:Destroy()
	end)
	s.Destroying:Once(function()
		textConn:Disconnect()
	end)
	tween:Play()
end

-- A quick scale punch through the label's UIScale (made if missing; the shadow mirrors it).
function TextFx.pop(label: TextLabel, scale: number?)
	local ui = label:FindFirstChildOfClass("UIScale")
	if not ui then
		local made = Instance.new("UIScale")
		made.Parent = label
		ui = made
	end
	local target = ui :: UIScale
	target.Scale = 1
	local up = TweenService:Create(target, TweenInfo.new(C.PopUpTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = scale or C.PopScale })
	up.Completed:Once(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed and target.Parent then
			TweenService:Create(target, TweenInfo.new(C.PopDownTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	up:Play()
end

return TextFx
