--!strict
-- The loud half of the look, for the menu, briefings and endings: black glass, thin lines, one colour that
-- says "press me", real coins. Colours, fonts and shapes: Config/Theme. UiKit has the quieter parts used while you fly.
--   Bold.slab(props, parent, color, room?)          a plate, black glass with a hairline and one cut corner; children go in .face
--   Bold.words(text, size, props, parent, color?)   big ones are titles, small ones the clean font. Bold.name: thin technical letters
--   Bold.fit(text, most, wide, font?)               the size at which it fits
--   Bold.icon(name, size, props, parent)            line pictures: "hangar" "missile" "friends" "battle" "gear" "lock"
--   Bold.button(opts, parent)                       opts: text, size, font, kind "go"|"dark"|"good"|"paper" (chosen)|"off", onClick, props
--   Bold.coin(size, props, parent)                  a real coin
--   Bold.purse(props, parent)                       your coins, counting along
--   Bold.star(size, on, props, parent)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshKit = require(ReplicatedStorage.Shared.MeshKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UiKit = require(script.Parent.UiKit)

local off = UDim2.fromOffset
local new = UiKit.new

local Bold: any = {}

-- Bold.ink .night .nightUp .paper .go .good .hot .white .soft .win ...: the menu colours of Config/Theme
for name, color in Theme.Menu :: any do
	(Bold :: any)[name] = color
end
local L, Shape = Theme.Letters, Theme.Shape

local function font(name: string): Font
	local f = Theme.Font[name]
	return Font.new(f[1], f[2], f[3] or Enum.FontStyle.Normal)
end
Bold.Heavy, Bold.Firm = font("title"), font("button")

-- Plates ------------------------------------------------------------------------------------------------------------
-- One frame, or, with a corner cut off, bands: each strip has its square ends replaced by a diagonal half

local G = Theme.Glass

function Bold.half(parent: any, corner: string, c: number): any
	local right, low = string.sub(corner, 2) == "r", string.sub(corner, 1, 1) == "b"
	local piece = new("Frame", { Name = "Cut", AnchorPoint = Vector2.new(if right then 1 else 0, if low then 1 else 0), Position = UDim2.fromScale(if right then 1 else 0, if low then 1 else 0), Size = off(c, c) }, parent)
	local first = if right then 0 else 1 -- the half towards the middle of the plate stays
	new("UIGradient", {
		Rotation = if corner == "tl" or corner == "br" then 45 else -45,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, first),
			NumberSequenceKeypoint.new(0.49, first),
			NumberSequenceKeypoint.new(0.51, 1 - first),
			NumberSequenceKeypoint.new(1, 1 - first),
		}),
	}, piece)
	return piece
end

export type Shape = { paint: (face: Color3, down: Color3?, clear: number?) -> (), line: (color: Color3?, clear: number?) -> () }

-- cuts: "" | "tr" | "tl br" ...; fills `gui`, `tall` high in offset
function Bold.shape(gui: any, tall: number, cuts: string, c: number): Shape
	local tl, tr, bl, br = string.find(cuts, "tl") ~= nil, string.find(cuts, "tr") ~= nil, string.find(cuts, "bl") ~= nil, string.find(cuts, "br") ~= nil
	local top, low = if tl or tr then c else 0, if bl or br then c else 0
	local bands: { { any } } = {} -- frame, where its middle is, from, to
	local function band(name: string, y: number, h: number, left: boolean, right: boolean)
		local cut = (if left then c else 0) + (if right then c else 0)
		local foot = name == "Foot" -- the body takes whatever height is left, should the plate grow
		local piece = new("Frame", { Name = name, Position = UDim2.new(0, if left then c else 0, if foot then 1 else 0, if foot then -h else y), Size = UDim2.new(1, -cut, if name == "Body" then 1 else 0, if name == "Body" then -top - low else h) }, gui)
		table.insert(bands, { piece, y / tall, (y + h) / tall })
	end
	if top > 0 then
		band("Head", 0, top, tl, tr)
	end
	band("Body", top, tall - top - low, false, false)
	if low > 0 then
		band("Foot", tall - low, low, bl, br)
	end
	local halves: { [string]: any } = {}
	for corner: string, on: boolean in { tl = tl, tr = tr, bl = bl, br = br } :: { [string]: boolean } do
		if on then
			halves[corner] = Bold.half(gui, corner, c)
		end
	end
	local lines: { any } = {}
	local function edge(position: UDim2, size: UDim2, turn: number?)
		table.insert(lines, new("Frame", { Name = "Line", AnchorPoint = if turn then Vector2.new(0.5, 0.5) else Vector2.zero, Position = position, Size = size, Rotation = turn or 0, ZIndex = 2, Visible = false }, gui))
	end
	edge(off(if tl then c else 0, 0), UDim2.new(1, -(if tl then c else 0) - (if tr then c else 0), 0, 1))
	edge(UDim2.new(0, if bl then c else 0, 1, -1), UDim2.new(1, -(if bl then c else 0) - (if br then c else 0), 0, 1))
	edge(off(0, if tl then c else 0), UDim2.new(0, 1, 1, -(if tl then c else 0) - (if bl then c else 0)))
	edge(UDim2.new(1, -1, 0, if tr then c else 0), UDim2.new(0, 1, 1, -(if tr then c else 0) - (if br then c else 0)))
	local long = c * math.sqrt(2)
	for corner: string, on: boolean in { tl = tl, tr = tr, bl = bl, br = br } :: { [string]: boolean } do
		if on then
			local right, under = corner == "tr" or corner == "br", corner == "bl" or corner == "br"
			edge(UDim2.new(if right then 1 else 0, if right then -c / 2 else c / 2, if under then 1 else 0, if under then -c / 2 else c / 2), off(long, 1), if corner == "tr" or corner == "bl" then 45 else -45)
		end
	end
	return {
		paint = function(face: Color3, down: Color3?, clear: number?)
			for _, spec in bands do
				local piece, from, to = spec[1], spec[2], spec[3]
				piece.BackgroundTransparency = clear or 0
				local old = piece:FindFirstChildOfClass("UIGradient")
				if old then
					old:Destroy()
				end
				if down then
					piece.BackgroundColor3 = Color3.new(1, 1, 1)
					new("UIGradient", { Rotation = 90, Color = ColorSequence.new(face:Lerp(down, from), face:Lerp(down, to)) }, piece)
				else
					piece.BackgroundColor3 = face
				end
			end
			for corner, piece in halves do
				local at = if string.sub(corner, 1, 1) == "t" then c / tall / 2 else 1 - c / tall / 2
				piece.BackgroundColor3 = if down then face:Lerp(down, at) else face
				piece.BackgroundTransparency = clear or 0
			end
		end,
		line = function(color: Color3?, clear: number?)
			for _, piece in lines do
				piece.Visible = color ~= nil
				if color then
					piece.BackgroundColor3, piece.BackgroundTransparency = color, clear or 0
				end
			end
		end,
	}
end

local function cutOf(tall: number): number
	return if tall < G.cutFrom then 0 else math.min(math.floor(tall * G.cut), G.cutMost)
end

export type Slab = { gui: any, face: any, color: (Color3) -> () }

-- `props.Size` needs its height in offset. Dark colours of the menu become glass with a hairline, others stay solid.
-- `room`: how far words stand in from the sides (a share of it, Shape.inset)
function Bold.slab(props: { [string]: any }, parent: Instance?, color: Color3, room: number?, clear: number?): Slab
	local tall = props.Size.Y.Offset
	local k = math.floor((room or tall * 0.22) * Shape.inset)
	local gui = UiKit.group(props, parent)
	local c = cutOf(tall)
	local shape = Bold.shape(gui, tall, if c > 0 then "tr" else "", c)
	local function paint(face: Color3)
		if face == Theme.Menu.ink or face == Theme.Menu.night or face == Theme.Menu.nightUp then
			local up = face == Theme.Menu.nightUp
			shape.paint(if up then Theme.Menu.night else Theme.Menu.ink, nil, clear or G.clear)
			shape.line(G.line, if up then G.lineUp else G.lineClear)
		else
			shape.paint(face, nil, clear or 0)
			shape.line(nil)
		end
	end
	paint(color)
	local face = UiKit.group({ Name = "Face", Position = off(k, 0), Size = UDim2.new(1, -k * 2, 1, 0), ZIndex = 3 }, gui)
	return { gui = gui, face = face, color = paint }
end

-- Letters ----------------------------------------------------------------------------------------------------------

local BIG, WIDE = L.size :: { [string]: number }, L.wide :: { [string]: number }
local FONTS: { [string]: Font } = { title = font("title"), button = font("button"), name = font("name") }

local function kindOf(size: number): string
	return if size >= L.title then "title" else "button"
end

-- `font`: "title" | "button" | "name"; nothing: by size
function Bold.words(text: string, size: number, props: { [string]: any }, parent: Instance?, color: Color3?, align: string?, edge: number?, face: string?): any
	local kind = face or kindOf(size)
	props.Text = text
	props.FontFace = FONTS[kind]
	props.TextSize = size * BIG[kind]
	props.TextColor3 = color or Bold.white
	props.TextXAlignment = (Enum.TextXAlignment :: any)[align or "Left"]
	if props.Size == nil then
		props.Size = UDim2.new(1, 0, 0, size)
	end
	local label = new("TextLabel", props, parent)
	if edge ~= 0 and L.edge > 0 and kind ~= "name" then
		new("UIStroke", { Color = Bold.ink, Thickness = math.min((edge or math.max(1.5, size * 0.07)) * L.edge, 2), Transparency = L.edgeClear }, label)
	end
	return label
end

-- Names of planes and missiles: thin, wide, technical
function Bold.name(text: string, size: number, props: { [string]: any }, parent: Instance?, color: Color3?, align: string?): any
	return Bold.words(text, size, props, parent, color, align, nil, "name")
end

-- About how wide a word is
function Bold.width(text: string, size: number, face: string?): number
	local kind = face or kindOf(size)
	return #text * size * BIG[kind] * WIDE[kind] + size * 0.2
end

-- The size at which a word fits
function Bold.fit(text: string, most: number, wide: number, face: string?): number
	local size = most
	while size > 12 and Bold.width(text, size, face) > wide do
		size -= 1
	end
	return size
end

-- Line pictures ------------------------------------------------------------------------------------------------------
-- Drawn from thin frames, -1..1 both ways: HANGAR, MISSILES, FRIENDS, BATTLE, the gear, a lock, a play triangle

type Path = { { number } }
local function arc(x: number, y: number, r: number, from: number, to: number, n: number): Path
	local out: Path = {}
	for i = 0, n do
		local a = math.rad(from + (to - from) * i / n)
		table.insert(out, { x + r * math.cos(a), y + r * math.sin(a) })
	end
	return out
end
local function turned(path: Path): Path -- 45 degrees
	local out: Path = {}
	for _, p in path do
		table.insert(out, { (p[1] - p[2]) * 0.7071, (p[1] + p[2]) * 0.7071 })
	end
	return out
end
local GEAR: Path = {}
for i = 0, 32 do
	local a, r = math.rad(i * 11.25 - 5.6), if i % 4 < 2 then 0.98 else 0.72
	table.insert(GEAR, { r * math.cos(a), r * math.sin(a) })
end
local PATHS: { [string]: { Path } } = {
	hangar = {
		arc(0, 0.1, 0.95, 180, 360, 12),
		{ { -0.95, 0.1 }, { -0.95, 0.8 } },
		{ { 0.95, 0.1 }, { 0.95, 0.8 } },
		{ { -1.15, 0.8 }, { 1.15, 0.8 } },
		{ { 0, -0.42 }, { 0.09, 0 }, { 0.55, 0.32 }, { 0.55, 0.42 }, { 0.09, 0.32 }, { 0.06, 0.55 }, { -0.06, 0.55 }, { -0.09, 0.32 }, { -0.55, 0.42 }, { -0.55, 0.32 }, { -0.09, 0 }, { 0, -0.42 } },
	},
	missile = {
		turned({ { 0, -1.2 }, { 0.2, -0.8 }, { 0.2, 0.7 }, { -0.2, 0.7 }, { -0.2, -0.8 }, { 0, -1.2 } }),
		turned({ { 0.2, 0.15 }, { 0.6, 0.7 }, { 0.6, 1 }, { 0.2, 0.7 } }),
		turned({ { -0.2, 0.15 }, { -0.6, 0.7 }, { -0.6, 1 }, { -0.2, 0.7 } }),
		turned({ { -0.2, -0.62 }, { 0.2, -0.62 } }),
		turned({ { 0, 0.9 }, { 0, 1.25 } }),
	},
	friends = {
		arc(-0.32, -0.42, 0.36, 0, 360, 14),
		{ { -1.05, 0.8 }, { -1, 0.35 }, { -0.7, 0.12 }, { 0.06, 0.12 }, { 0.36, 0.35 }, { 0.41, 0.8 }, { -1.05, 0.8 } },
		arc(0.52, -0.34, 0.3, -130, 110, 10),
		{ { 0.45, 0.14 }, { 0.78, 0.14 }, { 1.02, 0.34 }, { 1.07, 0.8 }, { 0.62, 0.8 } },
	},
	battle = {
		arc(0, 0, 0.78, 0, 360, 24),
		{ { 0.5, 0 }, { 1.12, 0 } },
		{ { -0.5, 0 }, { -1.12, 0 } },
		{ { 0, 0.5 }, { 0, 1.12 } },
		{ { 0, -0.5 }, { 0, -1.12 } },
	},
	gear = { arc(0, 0, 0.34, 0, 360, 12), GEAR },
	lock = { { { -0.6, -0.1 }, { 0.6, -0.1 }, { 0.6, 0.8 }, { -0.6, 0.8 }, { -0.6, -0.1 } }, arc(0, -0.1, 0.4, 180, 360, 8) },
}

-- `size`: from the middle to the edge, in offset; `thick`: of the lines
function Bold.icon(name: string, size: number, props: { [string]: any }, parent: Instance?, color: Color3?, thick: number?): any
	local w = thick or math.max(1.5, size * 0.09)
	props.Size = props.Size or off(size * 2.4, size * 2.4)
	local picture = Theme.Picture.icon[name] or ""
	if picture ~= "" then
		props.Image, props.ImageColor3, props.ScaleType = picture, color or Theme.Menu.white, Enum.ScaleType.Fit
		return UiKit.new("ImageLabel", props, parent)
	end
	local box = UiKit.group(props, parent)
	for _, path in PATHS[name] do
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local x, y = (b[1] - a[1]) * size, (b[2] - a[2]) * size
			new("Frame", {
				Name = "Stroke",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, (a[1] + b[1]) / 2 * size, 0.5, (a[2] + b[2]) / 2 * size),
				Size = off(math.sqrt(x * x + y * y) + w * 0.7, w),
				Rotation = math.deg(math.atan2(y, x)),
				BackgroundColor3 = color or Bold.white,
			}, box)
		end
	end
	if name == "battle" then
		UiKit.corner(new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(size * 0.2, size * 0.2), BackgroundColor3 = Bold.go }, box))
	end
	return box
end

-- A filled triangle that points right, `size` wide
function Bold.triangle(size: number, props: { [string]: any }, parent: Instance?, color: Color3): any
	local h = math.floor(size * 0.62)
	props.Size = off(size, h * 2)
	local box = UiKit.group(props, parent)
	for i = 0, 1 do
		local piece = new("Frame", { Position = off(0, i * h), Size = off(size, h), BackgroundColor3 = color }, box)
		new("UIGradient", {
			Rotation = (if i == 0 then -1 else 1) * math.deg(math.atan2(size, h)),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.49, 0), NumberSequenceKeypoint.new(0.51, 1), NumberSequenceKeypoint.new(1, 1) }),
		}, piece)
	end
	return box
end

-- Buttons -----------------------------------------------------------------------------------------------------------

local KINDS: { [string]: any } = Theme.MenuButton

export type Button = { gui: any, face: any, label: any, set: (text: string?, kind: string?, enabled: boolean?) -> (), enabled: () -> boolean }

function Bold.button(opts: any, parent: Instance?): Button
	local props = opts.props or {}
	props.Text, props.AutoButtonColor = "", false
	local hit = new("TextButton", props, parent)
	local tall = props.Size.Y.Offset
	local size = opts.size or 30
	local top = UiKit.group({ Name = "Top", Size = UDim2.new(1, 0, 0, tall), ZIndex = 2 }, hit)
	local face = UiKit.group({ Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, top)
	local label = Bold.words(opts.text or "", size, { Name = "Label", Size = UDim2.fromScale(1, 1), ZIndex = 4 }, face, nil, "Center", 0, opts.font or "button")
	local c = math.min(math.floor(tall * 0.156), G.cutMost)
	local on, kind = true, opts.kind or "dark"
	local drawn, body = "", nil :: any
	local function dress()
		local name = if on then kind else "off"
		local k = KINDS[name]
		label.TextColor3 = k.text
		if drawn == name then
			return
		end
		drawn = name
		if body then
			body:Destroy()
		end
		body = UiKit.group({ Name = "Plate", Size = UDim2.fromScale(1, 1), ZIndex = 1 }, top)
		local shape = Bold.shape(body, tall, if k.cut == "both" then "tl br" elseif k.cut == "one" then "br" else "", c)
		shape.paint(k.face, k.down, if k.glass then G.clear else 0)
		if k.glass then
			shape.line(G.line, G.lineClear)
		end
		if k.up then -- light along the upper edge, shade along the lower, and the grain of brushed metal
			local thick = math.max(1, math.floor(tall * 0.016 + 0.5))
			local cut = if k.cut == "both" then c else 0
			new("Frame", { Name = "Shine", Position = off(cut, 0), Size = UDim2.new(1, -cut, 0, thick), BackgroundColor3 = k.up, ZIndex = 3 }, body)
			new("Frame", { Name = "Under", Position = off(0, tall - thick), Size = UDim2.new(1, -c, 0, thick), BackgroundColor3 = k.lip, BackgroundTransparency = 0.2, ZIndex = 3 }, body)
			for i = 1, if k.cut == "both" then math.floor(tall / 7) else 0 do
				local y = i * 7 - 3 + (i * 5) % 4
				if y < tall - 3 then
					local from, long = ((i * 37) % 50) / 100, 0.3 + ((i * 53) % 30) / 100
					local x0, x1 = if y < c then c else 0, if y > tall - c then -c else 0
					local grain = new("Frame", { Name = "Grain", Position = UDim2.new(from, x0, 0, y), Size = UDim2.new(math.min(long, 1 - from), x1 - x0, 0, 1), BackgroundColor3 = if i % 2 == 0 then k.up else k.lip, ZIndex = 2 }, body)
					new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.82), NumberSequenceKeypoint.new(1, 1) }) }, grain)
				end
			end
		end
		if k.under then
			new("Frame", { Name = "Under", Position = off(0, tall - 4), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = k.under, ZIndex = 3 }, body)
		end
	end
	dress()
	local function sink(down: boolean)
		UiKit.tween(top, 0.07, { Position = off(0, if down then 3 else 0) }, "Quad")
	end
	local function pressed(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	hit.MouseEnter:Connect(function()
		if on then
			UiKit.sound("UiHover")
			UiKit.pop(top, 1.02, 0.2)
		end
	end)
	hit.MouseLeave:Connect(function()
		sink(false)
	end)
	hit.InputBegan:Connect(function(input: InputObject)
		if on and pressed(input) then
			sink(true)
		end
	end)
	hit.InputEnded:Connect(function(input: InputObject)
		if pressed(input) then
			sink(false)
		end
	end)
	hit.Activated:Connect(function()
		if not on then
			UiKit.sound("UiError")
			return
		end
		UiKit.sound(opts.sound or "UiTap")
		if opts.onClick then
			(opts.onClick :: any)()
		end
	end)
	UiKit.ring(hit, 0)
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

-- Coins and stars -----------------------------------------------------------------------------------------------------

function Bold.coin(size: number, props: { [string]: any }, parent: Instance?): any
	props.Size = off(size, size)
	return UiKit.view(props, UiKit.coin(), { yaw = 24, tilt = 8, margin = 1, fov = 20, ambient = Theme.View.bright }, parent)
end

-- A label that shows your coins and counts along
function Bold.counting(label: any, onChange: (() -> ())?)
	local shown: number? = nil
	local stop: (() -> ())? = nil
	UiKit.onProfile(function(view: any): boolean?
		if label.Parent == nil then
			return true -- its screen was built anew
		end
		local to = view.parts
		if stop then
			stop()
			stop = nil
		end
		if shown == nil or shown == to then
			label.Text = UiKit.comma(to)
		else
			if onChange then
				onChange()
			end
			stop = UiKit.count(shown, to, 0.8, function(v)
				label.Text = UiKit.comma(math.floor(v + 0.5))
			end)
		end
		shown = to
		return nil
	end)
end

function Bold.purse(props: { [string]: any }, parent: Instance?): any
	props.Size = off(164, 46)
	local slab = Bold.slab(props, parent, Bold.ink, 0)
	Bold.coin(30, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), ZIndex = 5 }, slab.gui)
	Bold.counting(Bold.words("", 30, { Position = off(54, 0), Size = UDim2.new(1, -58, 1, 0) }, slab.face, Bold.white, "Left", 0), function()
		UiKit.pop(slab.gui, 1.08)
	end)
	return slab.gui
end

function Bold.starModel(on: boolean): Model
	local T = Theme.Star
	local l = MeshKit.list("star")
	for i = 0, 4 do
		local a = math.rad(90 + i * 72)
		local tip = Vector3.new(math.cos(a), math.sin(a), 0) * 5
		for _, s in { -1, 1 } do
			local b = a + s * math.rad(36)
			local notch = Vector3.new(math.cos(b), math.sin(b), 0) * 2.3
			if on then -- two right triangles make each half point
				local dir = tip.Unit
				local foot = dir * notch:Dot(dir)
				MeshKit.tri(l, if s < 0 then "Up" else "Low", foot, tip, notch, 0.4)
				MeshKit.tri(l, if s < 0 then "Up" else "Low", foot, Vector3.zero, notch, 0.4)
			else -- only its line: an empty place that wants a star
				MeshKit.rod(l, "Rim", tip, notch, 0.34)
			end
		end
	end
	local neon = Enum.Material.Neon
	return MeshKit.build("Star", l.specs, { Up = { color = T.on, material = neon }, Low = { color = T.onDown, material = neon }, Rim = { color = T.rim, material = neon } })
end

function Bold.star(size: number, on: boolean, props: { [string]: any }, parent: Instance?): any
	props.Size = off(size, size)
	return UiKit.view(props, Bold.starModel(on), { yaw = 180, tilt = 0, margin = 1, fov = 20, ambient = Theme.View.bright }, parent)
end

return Bold
