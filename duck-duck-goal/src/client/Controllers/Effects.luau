--!strict
-- Visual effects, all local: team rings under ducks, name tags, the ball's landing circle,
-- the underwater look and the goal flash on the chevron banners (graphics spec 3, 5.3, 11), plus
-- outlines (Highlight, no fill) so ducks and the ball read against the busy stadium on a phone:
-- team colour on each duck, white on the ball (Config.Effects.Outline). The outlines live in
-- LocalFx, so the goal replay (which takes LocalFx out of the world) doesn't copy them.
-- Water splashes live in Water.luau; foam and blob shadows in WaterSurface.luau.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local player = Players.LocalPlayer
local E = Config.Effects

local Effects = {}

local fxFolder: Folder

local function hasTexture(name: string): boolean
	local id = Config.Textures[name]
	return id ~= nil and string.match(id, "%d+") ~= nil
end

----------------------------------------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------------------------------------

local function anchorPart(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.Parent = fxFolder
	return p
end

local function surfaceGui(part: Part, brightness: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.AlwaysOnTop = false -- splashes cover it
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.Parent = part
	return gui
end

local function round(gui: GuiObject)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = gui
end

local function circleFrame(parent: Instance, scale: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(scale, scale)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	round(f)
	return f
end

local function stroke(parent: Instance, color: Color3, thickness: number, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency
	s.Parent = parent
end

-- Team ring (11.1): a thin glowing ring with a white-hot core and a faint fill.
local function teamRing(color: Color3): Part
	local p = anchorPart("TeamRing", Vector3.new(E.RingSize, 0.1, E.RingSize))
	local gui = surfaceGui(p, E.RingBrightness)
	if hasTexture("RingGlow") then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = Config.texture("RingGlow", "")
		img.ImageColor3 = color
		img.Parent = gui
	else
		-- fallback: soft halo, coloured ring, pale core, faint fill
		local halo = circleFrame(gui, 0.86)
		stroke(halo, color, 26, 0.8)
		local ring = circleFrame(gui, 0.86)
		stroke(ring, color, 9, 0.1)
		local core = circleFrame(gui, 0.86)
		stroke(core, color:Lerp(Color3.new(1, 1, 1), 0.7), 3, 0)
		local fill = circleFrame(gui, 0.86)
		fill.BackgroundColor3 = color
		fill.BackgroundTransparency = 0.88
	end
	return p
end

-- Ball landing circle (11.2): about 12 thick rounded white dashes, turning slowly.
local function landingCircle(): Part
	local p = anchorPart("LandingCircle", Vector3.new(E.LandingSize, 0.1, E.LandingSize))
	local gui = surfaceGui(p, 1.5)
	if hasTexture("LandingDashes") then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = Config.texture("LandingDashes", "")
		img.ImageTransparency = E.LandingTransparency
		img.Parent = gui
	else
		local count = 12
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			local dash = Instance.new("Frame")
			dash.AnchorPoint = Vector2.new(0.5, 0.5)
			dash.Size = UDim2.fromScale(0.15, 0.045)
			dash.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.44, 0.5 + math.sin(a) * 0.44)
			dash.Rotation = math.deg(a) + 90
			dash.BackgroundColor3 = Color3.new(1, 1, 1)
			dash.BackgroundTransparency = E.LandingTransparency
			dash.BorderSizePixel = 0
			dash.Parent = gui
			round(dash)
		end
	end
	return p
end

----------------------------------------------------------------------------------------------------
-- per-duck visuals
----------------------------------------------------------------------------------------------------

-- Name tag (11.3): a small navy pill, team outline and dot, pointer underneath. Sized in pixels
-- each frame (shrinks with distance, capped so near tags stay small) and faded while it overlaps
-- the ball on screen. Tags stay AlwaysOnTop so names read through splashes and the goals, as in
-- the trailer; the overlap fade is what keeps the ball visible (a 3D tag would still cover the
-- ball whenever its duck is in front of it).
-- Wave 2 chips (Config.Effects.Chips) sit between the dot and the name: "Lv 12" in the owner's
-- equipped tag style (EquipTag -> Config.Progression.TagStyles), BOT on every bot in every mode;
-- after the name a crown for the server champ (Crown) and the ranked tier icon in Ranked matches.
type TagParts = {
	Gui: BillboardGui,
	BaseAspect: number,
	ChipFrames: { Frame },
	ChipTexts: { TextLabel },
	Conns: { RBXScriptConnection },
	Pill: Frame,
	Stroke: UIStroke,
	Dot: Frame,
	Name: TextLabel,
	NameStroke: UIStroke,
	Pointer: Frame,
	Aspect: number, -- pill width / pill height
	Px: number, -- pill height last set, in pixels
	Fade: number, -- 0 = normal, 1 = overlapping the ball
	Shown: number, -- fade last written to the properties
}

type Tracked = {
	Model: Model,
	Root: BasePart,
	Outline: Highlight?,
	Ring: Part,
	RingGui: SurfaceGui?,
	RingOn: boolean,
	Tag: TagParts?,
}
local tracked: { [Model]: Tracked } = {}

local function teamOf(model: Model): string?
	local team = model:GetAttribute("Team")
	return if type(team) == "string" then team else nil
end

local buildChips: (TagParts, Model, Frame) -> ()
local PILL_SHARE = 0.77 -- the pill's share of the billboard height; the pointer takes the rest

local function makeTag(model: Model, root: BasePart): TagParts
	local T = E.Tag
	local team = teamOf(model)
	local dots = T.DotColors :: { [string]: Color3 }
	local dotColor = if team and dots[team] then dots[team] else Color3.new(1, 1, 1)
	local dn = model:GetAttribute("DisplayName")
	local text = if type(dn) == "string" then dn else model.Name
	local letters = utf8.len(text) or #text
	local aspect = math.min(T.AspectBase + letters * T.AspectPerChar, T.AspectMax)

	local bb = Instance.new("BillboardGui")
	bb.Name = "Tag"
	bb.Adornee = root
	bb.Size = UDim2.fromOffset(math.round(T.MinPx * aspect), math.round(T.MinPx / PILL_SHARE))
	bb.SizeOffset = Vector2.new(0, 0.5) -- bottom edge (the pointer tip) on the anchor point
	bb.StudsOffset = Vector3.new(0, T.Offset, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = E.TagMaxDistance
	bb.LightInfluence = 0

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.fromScale(1, PILL_SHARE)
	pill.BackgroundColor3 = T.Background
	pill.BackgroundTransparency = T.BackgroundTransparency
	pill.BorderSizePixel = 0
	pill.ZIndex = 2
	pill.Parent = bb
	round(pill)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = dotColor
	s.Thickness = T.StrokeThickness
	s.Transparency = T.StrokeTransparency
	s.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 0)
	pad.PaddingRight = UDim.new(0.07, 0) -- fraction of the pill's width
	pad.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = pill

	-- dot in a square cell as tall as the pill, so it sits in the round end like the trailer's
	local cell = Instance.new("Frame")
	cell.Name = "DotCell"
	cell.LayoutOrder = 1
	cell.Size = UDim2.fromScale(1, 1)
	cell.SizeConstraint = Enum.SizeConstraint.RelativeYY
	cell.BackgroundTransparency = 1
	cell.Parent = pill
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.55, 0.5)
	dot.Size = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = dotColor
	dot.BorderSizePixel = 0
	dot.ZIndex = 3
	dot.Parent = cell
	round(dot)

	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.LayoutOrder = 3
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(0, 0.58)
	name.Text = text
	name.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold)
	name.TextScaled = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = Color3.new(1, 1, 1)
	name.ZIndex = 3
	name.Parent = pill
	-- VIP pass owners get a gold name (Shop sets the duck's Vip attribute)
	local function paintVip()
		name.TextColor3 = if model:GetAttribute("Vip") == true then Config.Shop.Vip.TagColor else Color3.new(1, 1, 1)
	end
	paintVip()
	model:GetAttributeChangedSignal("Vip"):Connect(paintVip)
	local flex = Instance.new("UIFlexItem")
	flex.FlexMode = Enum.UIFlexMode.Fill
	flex.Parent = name
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = T.TextMin
	limit.MaxTextSize = T.TextMax
	limit.Parent = name
	-- the HUD's type system (TextFx Small): soft fill and a thin navy outline; no shadow copy, the
	-- pill's row layout would place it as another item
	local nameStroke = TextFx.apply(name, "Small", { thickness = T.TextStrokeThickness, shadow = false }).Stroke

	-- pointer: a team-coloured square turned 45 degrees, its top half hidden behind the pill
	local pointer = Instance.new("Frame")
	pointer.Name = "Pointer"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.fromScale(0.5, PILL_SHARE)
	pointer.Size = UDim2.fromScale(0.3, 0.3)
	pointer.SizeConstraint = Enum.SizeConstraint.RelativeYY
	pointer.Rotation = 45
	pointer.BackgroundColor3 = dotColor
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 1
	pointer.Parent = bb

	bb.Parent = player:WaitForChild("PlayerGui")
	local tag: TagParts = {
		Gui = bb,
		BaseAspect = aspect,
		ChipFrames = {},
		ChipTexts = {},
		Conns = {},
		Pill = pill,
		Stroke = s,
		Dot = dot,
		Name = name,
		NameStroke = nameStroke,
		Pointer = pointer,
		Aspect = aspect,
		Px = T.MinPx,
		Fade = 0,
		Shown = 0,
	}
	buildChips(tag, model, pill)
	return tag
end


local CH = E.Chips

local function tagStyle(id: unknown): (Color3?, Color3?, Color3?)
	local P = (Config :: any).Progression
	local styles = if type(P) == "table" and type(P.TagStyles) == "table" then P.TagStyles else nil
	if styles and type(id) == "string" then
		local st = styles[id] or styles["Tag" .. id]
		if type(st) == "table" and typeof(st.Top) == "Color3" and typeof(st.Bottom) == "Color3" then
			return st.Top, st.Bottom, if typeof(st.Stroke) == "Color3" then st.Stroke else CH.BotStroke
		end
	end
	return nil, nil, nil
end

-- one chip: a rounded dark cell with text (Lv / BOT) or a bare icon cell (crown, tier)
local function chip(pill: Frame, order: number, icon: boolean): (Frame, TextLabel, UIGradient?)
	local f = Instance.new("Frame")
	f.Name = "Chip"
	f.LayoutOrder = order
	f.SizeConstraint = Enum.SizeConstraint.RelativeYY
	f.Size = UDim2.fromScale(0.9, 0.9)
	f.BackgroundColor3 = CH.ChipFill
	f.BackgroundTransparency = if icon then 1 else 0.15
	f.BorderSizePixel = 0
	f.ZIndex = 3
	f.Visible = false
	f.Parent = pill
	round(f)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(0.86, 0.78)
	l.TextScaled = true
	l.FontFace = Font.fromName("BuilderSans", Enum.FontWeight.Heavy)
	l.TextColor3 = Color3.new(1, 1, 1)
	l.ZIndex = 4
	l.Text = ""
	l.Parent = f
	local g: UIGradient? = nil
	if not icon then
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Parent = l
		g = grad
	end
	return f, l, g
end

buildChips = function(tag: TagParts, model: Model, pill: Frame)
	local T = E.Tag
	local lvFrame, lvText, lvGrad = chip(pill, 2, false)
	local crownFrame, crownText = chip(pill, 4, true)
	local tierFrame, tierText = chip(pill, 5, true)
	crownText.Text = CH.CrownIcon
	tag.ChipFrames = { lvFrame, crownFrame, tierFrame }
	tag.ChipTexts = { lvText, crownText, tierText }
	local isBot = model:GetAttribute("IsBot") == true
	local uid = model:GetAttribute("OwnerUserId")
	local owner = if type(uid) == "number" and uid > 0 then Players:GetPlayerByUserId(uid) else nil
	local match = ReplicatedStorage:FindFirstChild("Match")
	local function refresh()
		local extra = 0
		local letters = 0
		-- level or BOT
		local text = ""
		if isBot then
			text = CH.BotText
			if lvGrad then
				lvGrad.Color = ColorSequence.new(CH.BotTop, CH.BotBottom)
			end
		elseif owner then
			local level = owner:GetAttribute("Level")
			if type(level) == "number" and level >= 1 then
				text = string.format(CH.LevelFormat, math.floor(level))
				local top, bottom = tagStyle(owner:GetAttribute("EquipTag"))
				if lvGrad then
					lvGrad.Color = ColorSequence.new(top or Color3.new(1, 1, 1), bottom or Color3.fromRGB(220, 228, 246))
				end
			end
		end
		lvText.Text = text
		lvFrame.Visible = text ~= ""
		if text ~= "" then
			local n = utf8.len(text) or #text
			lvFrame.Size = UDim2.fromScale(0.42 + n * 0.36, 0.78)
			extra += CH.AspectPerChip
			letters += n
		end
		-- crown (server champ)
		local crown = owner ~= nil and owner:GetAttribute("Crown") == true
		crownFrame.Visible = crown
		if crown then
			extra += CH.AspectPerChip + 0.3
		end
		-- ranked tier icon (Ranked matches only)
		local icon = ""
		if owner and match and match:GetAttribute("Kind") == "Ranked" then
			local tier = owner:GetAttribute("RankTier")
			if type(tier) == "string" then
				icon = CH.TierIcons[tier] or ""
			end
		end
		tierText.Text = icon
		tierFrame.Visible = icon ~= ""
		if icon ~= "" then
			extra += CH.AspectPerChip + 0.3
		end
		tag.Aspect = math.min(tag.BaseAspect + extra + letters * T.AspectPerChar * 0.8, T.AspectMax + 3)
		tag.Px = -1 -- resize on the next frame
	end
	refresh()
	if owner then
		for _, attr in { "Level", "EquipTag", "Crown", "RankTier" } do
			table.insert(tag.Conns, owner:GetAttributeChangedSignal(attr):Connect(refresh))
		end
	end
	if match then
		table.insert(tag.Conns, match:GetAttributeChangedSignal("Kind"):Connect(refresh))
	end
end

-- a = 0 normal, 1 invisible: each part keeps its own resting transparency
local function setTagFade(tag: TagParts, a: number)
	local T = E.Tag
	tag.Shown = a
	tag.Pill.BackgroundTransparency = 1 - (1 - T.BackgroundTransparency) * (1 - a)
	tag.Stroke.Transparency = 1 - (1 - T.StrokeTransparency) * (1 - a)
	tag.Dot.BackgroundTransparency = a
	tag.Name.TextTransparency = a
	-- a UIStroke does not follow TextTransparency, so the outline fades with the name
	tag.NameStroke.Transparency = 1 - (1 - Config.TextFx.Presets.Small.StrokeTransparency) * (1 - a)
	tag.Pointer.BackgroundTransparency = a
	for i, f in tag.ChipFrames do
		if i == 1 then
			f.BackgroundTransparency = 1 - 0.85 * (1 - a)
		end
		tag.ChipTexts[i].TextTransparency = a
	end
end

local tagBall: BasePart? = nil
local tagClock = os.clock()

-- Per frame: size each tag from its distance and fade the ones over the ball. Writes properties
-- only when they change; no tables or closures are made here.
local function updateTags(cam: Camera)
	local T = E.Tag
	local now = os.clock()
	local dt = math.min(now - tagClock, 0.1)
	tagClock = now

	local ball = tagBall
	if not ball or not ball.Parent then
		ball = nil
		local arena = Workspace:FindFirstChild("Arena")
		local model = arena and arena:FindFirstChild("Ball")
		local root = model and model:FindFirstChild("Root")
		if root and root:IsA("BasePart") then
			ball = root
		end
		tagBall = ball
	end

	local view = cam.ViewportSize
	local focal = view.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2))
	local screen = math.max(view.Y / 720, T.MinScreenScale)
	local minPx, maxPx = T.MinPx * screen, T.MaxPx * screen
	local camCF = cam.CFrame
	local camPos = camCF.Position
	local look = camCF.LookVector
	local lift = camCF.UpVector * T.Offset -- StudsOffset is in camera space

	local bx, by, br = 0, 0, -1
	if ball then
		local bp, onScreen = cam:WorldToViewportPoint(ball.Position)
		if onScreen or bp.Z > 0 then
			bx, by = bp.X, bp.Y
			br = Config.Ball.Radius * focal / math.max(bp.Z, 0.1) * T.BallPadding
		end
	end

	for _, t in tracked do
		local tag = t.Tag
		if not tag then
			continue
		end
		local anchor = t.Root.Position + lift
		local depth = (anchor - camPos):Dot(look)
		if depth <= 0.5 then
			continue
		end
		local px = math.clamp(T.HeightStuds * focal / depth, minPx, maxPx)
		local rounded = math.round(px)
		if rounded ~= tag.Px then
			tag.Px = rounded
			tag.Gui.Size = UDim2.fromOffset(math.round(rounded * tag.Aspect), math.round(rounded / PILL_SHARE))
		end

		local target = 0
		if br > 0 then
			local p = cam:WorldToViewportPoint(anchor)
			local halfW = rounded * tag.Aspect / 2
			local cx = math.clamp(bx, p.X - halfW, p.X + halfW)
			local cy = math.clamp(by, p.Y - rounded / PILL_SHARE, p.Y)
			local dx, dy = cx - bx, cy - by
			if dx * dx + dy * dy < br * br then
				target = 1
			end
		end
		local fade = tag.Fade + (target - tag.Fade) * math.min(1, dt * T.FadeSpeed)
		if math.abs(target - fade) < 0.01 then
			fade = target
		end
		tag.Fade = fade
		local a = fade * T.OverlapFade
		if math.abs(a - tag.Shown) > 0.015 or (fade == target and a ~= tag.Shown) then
			setTagFade(tag, a)
		end
	end
end

-- An outline (no fill) round `adornee`, seen only where nothing is in front of it.
local function outline(adornee: Instance, color: Color3, transparency: number): Highlight
	local h = Instance.new("Highlight")
	h.Name = "Outline"
	h.Adornee = adornee
	h.FillTransparency = 1
	h.OutlineColor = color
	h.OutlineTransparency = transparency
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = fxFolder
	return h
end

-- Outlines by graphics tier (Config.Effects.Outline.OthersMinTier): below that tier only our own duck
-- and the ball keep theirs (a Highlight is a full-screen pass each; a weak phone can't afford seven).
local function refreshOutlines()
	local others = Quality.level() >= E.Outline.OthersMinTier
	for model, t in tracked do
		if t.Outline then
			t.Outline.Enabled = others or model:GetAttribute("OwnerUserId") == player.UserId
		end
	end
	-- sun rays are a full-screen pass too: off on Low
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Enabled = Quality.level() > 1
	end
end

local function untrack(model: Model)
	local t = tracked[model]
	if t then
		tracked[model] = nil
		t.Ring:Destroy()
		local tag = t.Tag
		if tag then
			for _, c in tag.Conns do
				c:Disconnect()
			end
			tag.Gui:Destroy()
		end
		if t.Outline then
			t.Outline:Destroy()
		end
	end
end

local function track(model: Model)
	if tracked[model] then
		return
	end
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or not model.Parent or tracked[model] then
		return
	end
	local team = teamOf(model)
	local rings = E.RingColors :: { [string]: Color3 }
	local color = if team and rings[team] then rings[team] else Color3.new(1, 1, 1)
	local ring = teamRing(color)
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	local tag = if mine then nil else makeTag(model, root)

	local O = E.Outline
	local outlines = O.DuckColors :: { [string]: Color3 }
	tracked[model] = {
		Model = model,
		Root = root,
		Outline = if O.Ducks then outline(model, if team and outlines[team] then outlines[team] else Color3.new(1, 1, 1), O.DuckTransparency) else nil,
		Ring = ring,
		RingGui = ring:FindFirstChildOfClass("SurfaceGui"),
		RingOn = true,
		Tag = tag,
	}
	model.Destroying:Connect(function()
		untrack(model)
	end)
	refreshOutlines()
end

----------------------------------------------------------------------------------------------------
-- underwater look: terrain water draws the teal fog; a tint lifts it to the trailer's light teal,
-- with a touch of blur and drifting specks round the camera
----------------------------------------------------------------------------------------------------

local underwaterCC: ColorCorrectionEffect
local underwaterBlur: BlurEffect?
local wasUnder = false
-- drifting specks and bubbles around the camera while under water (follows the camera)
local motePart: Part
local motes: ParticleEmitter

local function buildUnderwater()
	local U = E.Underwater
	local M = U.Motes
	motePart = anchorPart("UnderwaterMotes", M.Box)
	motes = Instance.new("ParticleEmitter")
	motes.Texture = Config.texture("Bubble", "rbxasset://textures/particles/sparkles_main.dds")
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Size = NumberSequence.new(M.Size.Min, M.Size.Max)
	motes.Lifetime = M.Lifetime
	motes.Speed = NumberRange.new(M.Rise * 0.6, M.Rise * 1.4)
	motes.SpreadAngle = Vector2.new(25, 25)
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, M.Transparency),
		NumberSequenceKeypoint.new(0.8, M.Transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.LightEmission = 0.2
	motes.LightInfluence = 0.6
	motes.Rate = M.Rate * Quality.scale()
	Quality.changed(function(tier)
		motes.Rate = M.Rate * tier.Particles
		refreshOutlines()
	end)
	refreshOutlines()
	motes.Enabled = false
	motes.Parent = motePart

	underwaterCC = Instance.new("ColorCorrectionEffect")
	underwaterCC.Name = "Underwater"
	underwaterCC.TintColor = U.Tint
	underwaterCC.Saturation = U.Saturation
	underwaterCC.Contrast = U.Contrast
	underwaterCC.Brightness = U.Brightness
	underwaterCC.Enabled = false
	underwaterCC.Parent = Lighting
	if U.Blur > 0 then
		local blur = Instance.new("BlurEffect")
		blur.Name = "UnderwaterBlur"
		blur.Size = U.Blur
		blur.Enabled = false
		blur.Parent = Lighting
		underwaterBlur = blur
	end
end

----------------------------------------------------------------------------------------------------
-- goal: chevron banner panels flash white (5.3)
----------------------------------------------------------------------------------------------------

type PanelBase = { Color: Color3, Tex: Decal?, TexTransparency: number }
local panelBase: { [BasePart]: PanelBase } = {}
local flashGen = 0

local function baseOf(part: BasePart): PanelBase
	local b = panelBase[part]
	if not b then
		local tex = part:FindFirstChild(E.ChevronFlash.TextureName)
		local decal = if tex and tex:IsA("Decal") then tex else nil -- Texture is a Decal too
		b = { Color = part.Color, Tex = decal, TexTransparency = if decal then decal.Transparency else 0 }
		panelBase[part] = b
	end
	return b
end

local function flashChevrons()
	local C = E.ChevronFlash
	local parts = CollectionService:GetTagged(C.Tag)
	if #parts == 0 then
		return
	end
	flashGen += 1
	local gen = flashGen
	local white = Color3.new(1, 1, 1)
	local inInfo = TweenInfo.new(C.In, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, inst in parts do
		if inst:IsA("BasePart") then
			local b = baseOf(inst)
			TweenService:Create(inst, inInfo, { Color = b.Color:Lerp(white, C.Whiten) }):Play()
			local tex = b.Tex
			if tex then
				TweenService:Create(tex, inInfo, { Transparency = 0 }):Play()
			end
		end
	end
	task.delay(C.In + C.Hold, function()
		if gen ~= flashGen then
			return -- a newer goal restarted the flash
		end
		local outInfo = TweenInfo.new(C.Out, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		for part, b in panelBase do
			if part.Parent then
				TweenService:Create(part, outInfo, { Color = b.Color }):Play()
				local tex = b.Tex
				if tex and tex.Parent then
					TweenService:Create(tex, outInfo, { Transparency = b.TexTransparency }):Play()
				end
			end
		end
	end)
end

----------------------------------------------------------------------------------------------------

function Effects.start()
	-- wave 2 VFX controllers (P3) start here so the client entry point stays untouched
	for _, name in { "ComicWords", "Expressions", "Moods" } do
		local mod = script.Parent:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			-- each in its own thread: a start that waits on the arena or Match never holds up the rest
			task.spawn(function()
				local ok, err = pcall(function()
					local m = (require :: any)(mod)
					if type(m) == "table" and type(m.start) == "function" then
						m.start()
					end
				end)
				if not ok then
					warn("[Effects] " .. name .. ".start failed:", err)
				end
			end)
		end
	end
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "LocalFx"
	fxFolder.Parent = Workspace
	buildUnderwater()
	local landing = landingCircle()
	local landingGui = landing:FindFirstChildOfClass("SurfaceGui")
	local landingOn = true

	CollectionService:GetInstanceRemovedSignal(E.ChevronFlash.Tag):Connect(function(inst)
		if inst:IsA("BasePart") then
			panelBase[inst] = nil
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		flashChevrons()
	end)

	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local ducks = arena:WaitForChild("Ducks")
		for _, m in ducks:GetChildren() do
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end
		ducks.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end)
	end)

	local ballOutline: Highlight? = nil
	RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		-- ducks that left the world without Destroying firing on this client (a removed model only
		-- gets Parent = nil here): drop their ring, tag and outline so nothing builds up per match
		for model in tracked do
			if not model:IsDescendantOf(Workspace) then
				untrack(model)
			end
		end
		-- underwater
		local camPos = cam.CFrame.Position
		local under = camPos.Y < Geo.WaterY - 0.2 and Geo.signedDistance(camPos) < 0
		if under ~= wasUnder then
			wasUnder = under
			underwaterCC.Enabled = under
			Audio.setLoop("Underwater", under)
			local blur = underwaterBlur
			if blur then
				blur.Enabled = under
			end
			motes.Enabled = under
			if not under then
				motes:Clear()
			end
		end
		if under then
			-- keep the specks round the view, but never above the surface
			local p = camPos + cam.CFrame.LookVector * E.Underwater.Motes.Ahead
			local top = Geo.WaterY - E.Underwater.Motes.Box.Y / 2 - 0.5
			motePart.CFrame = CFrame.new(p.X, math.min(p.Y, top), p.Z)
		end

		if Quality.inMenu() then
			return -- the home menu's camera is far away: rings, tags and the landing circle can wait
		end

		-- ducks
		for _, t in tracked do
			local pos = t.Root.Position
			local inPool = Geo.signedDistance(pos) < 0
			local surfaceY = if inPool then math.max(Geo.WaterY, Geo.groundY(pos)) else Geo.groundY(pos)
			t.Ring.CFrame = CFrame.new(pos.X, surfaceY + 0.16, pos.Z)
			local on = pos.Y - surfaceY < 40
			local ringGui = t.RingGui
			if ringGui and on ~= t.RingOn then
				t.RingOn = on
				ringGui.Enabled = on
			end
		end
		updateTags(cam)

		-- ball landing circle
		local show = false
		local arena = Workspace:FindFirstChild("Arena")
		local ball = arena and arena:FindFirstChild("Ball")
		local root = ball and ball:FindFirstChild("Root")
		-- the ball's white outline follows the current ball model
		local O = E.Outline
		if O.Ball and ball and ball:IsA("Model") then
			local h = ballOutline
			if not h or h.Adornee ~= ball or not h.Parent then
				if h then
					h:Destroy()
				end
				ballOutline = outline(ball, O.BallColor, O.BallTransparency)
			end
		end
		if root and root:IsA("BasePart") then
			local pos = root.Position
			local vel = root.AssemblyLinearVelocity
			local r = Config.Ball.Radius
			-- where will it come down? solve for reaching the water (or ground) height
			local g = Workspace.Gravity
			local surface = math.max(Geo.WaterY, Geo.groundY(pos))
			local h = pos.Y - r - surface
			if h > 3 then
				local t = (vel.Y + math.sqrt(math.max(0, vel.Y * vel.Y + 2 * g * h))) / g
				local p = pos + Vector3.new(vel.X, 0, vel.Z) * t
				p = Geo.clampInside(p, 0) -- past the glass groundY is the ceiling; keep the circle on the play area
				local landPos = Vector3.new(p.X, math.max(Geo.WaterY, Geo.groundY(p)), p.Z)
				landing.CFrame = CFrame.new(landPos + Vector3.new(0, 0.18, 0)) * CFrame.Angles(0, os.clock() * E.LandingSpin, 0)
				show = true
			end
		end
		if landingGui and show ~= landingOn then
			landingOn = show
			landingGui.Enabled = show
		end
	end)
end

return Effects
