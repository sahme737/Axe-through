--!strict
-- Paints and small things that several rooms of the museum share. Drawn with the house's pen (House/Kit).
local Kit = require(script.Parent.Parent.Parent.House.Kit)
export type Kit = Kit.Kit
export type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material
local L = Kit.L

local Bits = {}

local function flat(r: number, g: number, b: number, shine: number?): Look
	return { c = rgb(r, g, b), m = M.SmoothPlastic, r = shine }
end
Bits.flat = flat
Bits.FLAT = { shadow = false } :: Kit.Opts
Bits.SOLID = { q = true } :: Kit.Opts
Bits.QUIET = { q = true, shadow = false } :: Kit.Opts
Bits.CLEAR = { c = rgb(255, 255, 255), m = M.SmoothPlastic, t = 1 } :: Look

-- The museum's paints: stone, dark green, brass and deep blue. Red and blue as strong colours belong to the planes.
-- Mid-dark on purpose, never near black: Studio draws dark paints much darker than Blender (docs/LOOK.md 2.1).
Bits.P = {
	stone = { c = rgb(140, 134, 126), m = M.Limestone },
	stoneLight = { c = rgb(172, 166, 154), m = M.Limestone },
	stoneDark = { c = rgb(102, 98, 94), m = M.Limestone },
	marble = { c = rgb(190, 188, 182), m = M.Marble, r = 0.1 }, -- statues and shafts
	marbleGreen = { c = rgb(54, 84, 74), m = M.Marble, r = 0.12 }, -- dado, bands, bases
	band = { c = rgb(62, 90, 80), m = M.Marble, r = 0.08 },
	floor = { c = rgb(160, 158, 152), m = M.Marble, r = 0.16 }, -- polished: lamps and moon shine back
	floorDark = { c = rgb(70, 76, 82), m = M.Marble, r = 0.16 },
	floorGreen = { c = rgb(50, 80, 70), m = M.Marble, r = 0.16 },
	bronze = { c = rgb(118, 88, 54), m = M.Metal, r = 0.14 },
	iron = { c = rgb(66, 68, 74), m = M.Metal, r = 0.08 },
	bone = { c = rgb(204, 188, 156), m = M.Limestone },
	boneSmooth = { c = rgb(204, 188, 156), m = M.SmoothPlastic, r = 0.02 }, -- the same bone, for egg shapes
	boneDark = { c = rgb(154, 134, 102), m = M.SmoothPlastic },
	rope = { c = rgb(122, 34, 42), m = M.SmoothPlastic },
	card = { c = rgb(208, 200, 180), m = M.SmoothPlastic },
	board = { c = rgb(44, 58, 54), m = M.SmoothPlastic }, -- name boards, gold letters
	ink = { c = rgb(42, 38, 40), m = M.SmoothPlastic },
	case = { c = rgb(92, 60, 44), m = M.Wood, r = 0.08 },
	velvet = { c = rgb(44, 72, 66), m = M.SmoothPlastic },
	hanging = { c = rgb(46, 76, 66), m = M.SmoothPlastic }, -- dark green cloth
	space = { c = rgb(54, 64, 96), m = M.Plaster },
	spaceDark = { c = rgb(38, 46, 76), m = M.Plaster },
	moonrock = { c = rgb(136, 136, 140), m = M.Slate },
	sand = { c = rgb(176, 148, 106), m = M.Sand },
	sandstone = { c = rgb(186, 154, 112), m = M.Sandstone },
	sandstoneDark = { c = rgb(128, 102, 74), m = M.Sandstone },
	lapis = { c = rgb(46, 74, 112), m = M.SmoothPlastic, r = 0.08 },
	tomb = { c = rgb(104, 108, 100), m = M.Plaster },
	gold = { c = rgb(206, 160, 78), m = M.Metal, r = 0.22 },
	brass = { c = rgb(186, 144, 74), m = M.Metal, r = 0.2 },
	glass = { c = rgb(206, 224, 236), m = M.SmoothPlastic, t = 0.9 },
	lampGlow = { c = rgb(255, 204, 132), m = M.Neon },
} :: { [string]: Look }
local P = Bits.P

-- A wall across x from x0 to x1 with rectangular holes { z0, y0, z1, y1 }.
function Bits.wallX(
	k: Kit,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	y0: number,
	y1: number,
	holes: { { number } },
	look: Look,
	opts: Kit.Opts?
)
	local f = k:at(CFrame.fromMatrix(v3((x0 + x1) / 2, 0, 0), Vector3.zAxis, Vector3.yAxis))
	f:wall(z0, z1, y0, y1, -(x1 - x0) / 2, (x1 - x0) / 2, holes, look, opts)
end

-- Pens for the inside of each wall: local x to the right as you look at it, y up, z into the room.
function Bits.facing(k: Kit, origin: Vector3, out: Vector3): Kit
	return k:at(Kit.wallFrame(origin, out))
end

-- Board with words on its +z side. Never glows.
function Bits.sign(k: Kit, at: CFrame | Vector3, w: number, h: number, text: string, board: Look?, ink: Color3?, font: Enum.Font?)
	local part = k:box(v3(w, h, 0.3), at, board or P.card, Bits.FLAT)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 1
	gui.MaxDistance = 260
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.88)
	label.Position = UDim2.fromScale(0.04, 0.06)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.Garamond
	label.TextColor3 = ink or P.ink.c
	label.Parent = gui
	gui.Parent = part
end

-- Little brass-framed card on a leaning post, 5 high.
function Bits.plaque(k: Kit, at: CFrame, w: number, text: string)
	local g = k:group("Plaque", at)
	g:rod(v3(0, 0, 0), v3(0, 6, 0), 0.4, P.brass)
	g:cyl(v3(0, 0, 0), 1.7, 0.5, P.brass)
	local top = CFrame.new(0, 6.8, 0.2) * CFrame.Angles(-0.55, 0, 0)
	g:box(v3(w + 0.8, 4.4, 0.4), top * CFrame.new(0, 0, -0.2), P.brass, Bits.FLAT)
	Bits.sign(g, top * CFrame.new(0, 0, 0.12), w, 3.7, text)
end

-- Name board: gold letters on dark green, thin brass frame.
function Bits.board(k: Kit, at: CFrame | Vector3, w: number, h: number, text: string)
	local cf = if typeof(at) == "Vector3" then CFrame.new(at) else at :: CFrame
	k:box(v3(w + 1, h + 1, 0.4), cf * CFrame.new(0, 0, -0.2), P.brass, Bits.FLAT)
	Bits.sign(k, cf * CFrame.new(0, 0, 0.1), w, h, text, P.board, rgb(232, 200, 128), Enum.Font.Bodoni)
end

-- Gallery spotlight: a small black can on the ceiling or a rail, aimed at `to`. bright pool, dark round it.
function Bits.spot(k: Kit, at: Vector3, to: Vector3, bright: number, angle: number?, color: Color3?)
	local aim = Kit.along(at, to)
	local d = (to - at).Unit
	k:rod(at, at + d * 3, 1, P.iron, Bits.FLAT)
	local top = if k.room == "Egypt" then 112 elseif k.room == "Planets" then 120 else 127
	if top - at.Y > 6 then -- it hangs from the ceiling on a thin pipe
		k:rod(at, v3(at.X, top, at.Z), 0.22, P.iron, Bits.FLAT)
	end
	k:rod(at + d * 2.8, at + d * 3.1, 0.8, P.lampGlow, Bits.FLAT)
	local eye = k:box(v3(0.4, 0.4, 0.4), aim.Rotation + at + d * 3.4, Bits.CLEAR, { shadow = false, name = "Spot" })
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = angle or 60
	light.Range = 60
	light.Brightness = bright * 1.7
	light.Color = color or rgb(255, 214, 158)
	light.Shadows = false
	light:SetAttribute("RoomLight", k.room)
	light.Parent = eye
end

-- A long bone with knobbly ends.
function Bits.bone(k: Kit, a: Vector3, b: Vector3, r: number, look: Look?, opts: Kit.Opts?)
	local l = look or P.boneSmooth
	local d = (b - a).Unit
	local side = if math.abs(d.Y) > 0.9 then Vector3.xAxis else Vector3.new(0, 1, 0):Cross(d).Unit
	k:rod(a, b, r, l, opts)
	for i, e in { a, b } do
		for _, s in { -1, 1 } do
			k:ball(e + side * s * r * 0.75, r * (if i == 1 then 1.35 else 1.25), l, Bits.FLAT)
		end
	end
end

-- Wall or ceiling glass lantern: lamp model number n of the hall.
function Bits.lantern(k: Kit, name: string, at: Vector3, s: number, bright: number, color: Color3?): Kit
	local g = k:group(name, at)
	g:cyl(v3(0, -3.4 * s, 0), 1.6 * s, 0.6 * s, P.brass)
	g:cyl(v3(0, 2.6 * s, 0), 2.6 * s, 0.5 * s, P.brass)
	g:cyl(v3(0, 3.1 * s, 0), 1.6 * s, 0.9 * s, P.brass)
	g:ball(v3(0, 4.6 * s, 0), 0.6 * s, P.brass)
	local glow = g:egg(v3(2, 3.4, 2) * s, v3(0, -0.6 * s, 0), P.lampGlow)
	g:cyl(v3(0, -2.8 * s, 0), 2 * s, 5.4 * s, P.glass, Bits.FLAT)
	glow.Name = "Glow"
	for i = 0, 3 do
		local a = i * math.pi / 2 + 0.78
		local d = v3(math.cos(a), 0, math.sin(a))
		g:rod(d * 1.6 * s + v3(0, -3 * s, 0), d * 2.4 * s + v3(0, 2.8 * s, 0), 0.22 * s, P.brass, Bits.FLAT)
	end
	g:lamp(glow, 52, bright * 1.9, color or rgb(255, 196, 124))
	return g
end

-- Glass case: a wooden cabinet, thin brass corners, a glass box. Calls fill(pen) with the pen on the velvet inside. Solid.
function Bits.case(k: Kit, name: string, at: CFrame, w: number, h: number, d: number, base: number, label: string, fill: (Kit) -> ())
	local g = k:group(name, at)
	g:span(-w / 2 - 0.8, 0, -d / 2 - 0.8, w / 2 + 0.8, 1.4, d / 2 + 0.8, Kit.shade(P.case, 0.8), Bits.FLAT)
	g:span(-w / 2, 1.4, -d / 2, w / 2, base, d / 2, P.case, Bits.SOLID)
	g:span(-w / 2 - 0.6, base, -d / 2 - 0.6, w / 2 + 0.6, base + 0.8, d / 2 + 0.6, P.brass, Bits.FLAT)
	g:span(-w / 2 + 0.5, base + 0.8, -d / 2 + 0.5, w / 2 - 0.5, base + 1, d / 2 - 0.5, P.velvet, Bits.FLAT)
	local n = math.max(1, math.round(w / 9))
	for i = 1, n do
		local x = -w / 2 + w * (i - 0.5) / n
		g:span(x - w / n / 2 + 0.9, 2.6, d / 2, x + w / n / 2 - 0.9, base - 4, d / 2 + 0.3, Kit.shade(P.case, 1.12), Bits.FLAT)
	end
	Bits.board(g, v3(0, base - 2.2, d / 2 + 0.3), math.min(w - 4, 12), 1.9, label)
	local top = base + 0.8 + h
	g:span(-w / 2, base + 0.8, -d / 2, w / 2, top, d / 2, P.glass, { q = true, shadow = false, name = "CaseGlass" })
	for _, x in { -w / 2, w / 2 } do
		for _, z in { -d / 2, d / 2 } do
			g:span(x - 0.3, base, z - 0.3, x + 0.3, top, z + 0.3, P.brass, Bits.FLAT)
		end
		g:span(x - 0.35, top - 0.3, -d / 2, x + 0.35, top + 0.35, d / 2, P.brass, Bits.FLAT)
	end
	for _, z in { -d / 2, d / 2 } do
		g:span(-w / 2, top - 0.3, z - 0.35, w / 2, top + 0.35, z + 0.35, P.brass, Bits.FLAT)
	end
	local strip = g:span(-w / 2 + 1, top - 0.5, -0.4, w / 2 - 1, top - 0.2, 0.4, P.lampGlow, Bits.FLAT)
	g:lamp(strip, 26, 1.1)
	fill(g:at(v3(0, base + 1, 0)))
end

-- Rounded head for a rectangular doorway in the pen's XY plane (z0 to z1): solid corner blocks and a ring of cut stones.
function Bits.arch(
	k: Kit,
	x: number,
	w: number,
	top: number,
	z0: number,
	z1: number,
	look: Look,
	trim: Look,
	rise: number?,
	trimmed: boolean?
)
	local r = w / 2
	local up = rise or r * 0.6 -- height of the curve
	local n = 5
	for _, s in { -1, 1 } do
		for i = 1, n do
			local a, b = (i - 1) / n, i / n -- from the side to the middle
			local xo, xi = r * (1 - a * 0.9), r * (1 - b * 0.9)
			local xm = (xo + xi) / 2
			local y = top - up + up * math.sqrt(math.max(0, 1 - (xm / r) ^ 2))
			k:span(x + s * xi, y, z0, x + s * xo, top + 0.05, z1, look, { q = true, shadow = false })
		end
	end
	if trimmed == false then
		return
	end
	local count = 13
	for i = 0, count - 1 do
		local a = math.pi * (i + 0.5) / count
		local px, py = math.cos(a) * r, top - up + math.sin(a) * up
		local nx, ny = math.cos(a) * up, math.sin(a) * r
		local turn = math.atan2(ny, nx) - math.pi / 2
		local len = math.sqrt((r * math.sin(a)) ^ 2 + (up * math.cos(a)) ^ 2) * math.pi / count + 0.8
		k:box(
			v3(len * 1.05, 4.4 + (if i == 6 then 2 else 0), z1 - z0 + 1.6),
			CFrame.new(x + px * 1.03, py + 1.4, (z0 + z1) / 2) * CFrame.Angles(0, 0, turn),
			if i % 2 == 0 then trim else look,
			Bits.FLAT
		)
	end
end

-- Banded column, standing on `at`: a marble shaft with green bands, carved capital.
function Bits.column(k: Kit, at: Vector3, r: number, h: number, bands: number)
	local g = k:group("Column", at)
	g:box(v3(r * 3, 2.4, r * 3), v3(0, 1.2, 0), P.stoneDark, Bits.FLAT)
	g:cyl(v3(0, 2.4, 0), r * 1.3, 1.6, P.stoneLight, Bits.FLAT)
	local y0, y1 = 4, h - 6
	g:cyl(v3(0, y0, 0), r, y1 - y0, P.marble, Bits.SOLID)
	for i = 0, 5 do -- fluting
		local a = i * math.pi / 3
		g:rod(v3(math.cos(a) * r, y0 + 1, math.sin(a) * r), v3(math.cos(a) * r, y1, math.sin(a) * r), r * 0.16, P.stoneLight, Bits.FLAT)
	end
	for _ = 1, math.min(bands, 1) do
		local y = y0 + 3
		g:cyl(v3(0, y - 1.5, 0), r + 0.14, 3, P.band, Bits.FLAT)
	end
	g:cyl(v3(0, y1, 0), r * 1.18, 1, P.gold, Bits.FLAT)
	g:cyl(v3(0, y1 + 1, 0), r * 1.35, 3, P.stoneLight, Bits.FLAT)
	g:cyl(v3(0, y1 + 3, 0), r * 1.5, 1, P.stone, Bits.FLAT)
	g:box(v3(r * 3.1, 2, r * 3.1), v3(0, h - 1, 0), P.stoneDark, Bits.FLAT)
	g:sculpt("halls", "column", nil, { size = v3(r / 3.6, h / 55, r / 3.6) })
end

-- Rail along x from x0 to x1 at floor height y, posts and turned balusters, z = its middle.
function Bits.balustrade(k: Kit, a: Vector3, b: Vector3, gap: number)
	local d = b - a
	local n = math.max(1, math.round(d.Magnitude / gap))
	local up = Vector3.yAxis
	local from = k:mark()
	k:bar(a + up * 9.4, b + up * 9.4, 2.4, 1.2, L.mahogany, Bits.QUIET)
	k:bar(a + up * 0.8, b + up * 0.8, 2.2, 1.6, P.stoneLight, Bits.FLAT)
	for i = 0, n do
		local p = a + d * i / n
		if i % 6 == 0 or i == n then
			k:box(v3(2.8, 10.4, 2.8), p + up * 5.2, P.stoneLight, Bits.FLAT)
			k:box(v3(3.6, 0.9, 3.6), p + up * 10.8, P.stone, Bits.FLAT)
		else
			k:cyl(p + up * 1.4, 0.55, 7.6, P.stoneLight, Bits.FLAT)
			k:egg(v3(2, 3.4, 2), p + up * 3.6, P.stoneLight, Bits.FLAT)
		end
	end
	-- meshes of about 30, a post at the start of each; the last post stays
	local lengths = math.max(1, math.round(d.Magnitude / 30))
	local meshed: BasePart? = nil
	for i = 0, lengths - 1 do
		local at = CFrame.fromMatrix(a + d * i / lengths, d.Unit, up)
		meshed = k:sculpt("halls", "rail", at, { from = from, size = v3(d.Magnitude / lengths / 30, 1, 1) })
	end
	if meshed then
		k:box(v3(2.8, 10.4, 2.8), b + up * 5.2, P.stoneLight, Bits.FLAT)
		k:box(v3(3.6, 0.9, 3.6), b + up * 10.8, P.stone, Bits.FLAT)
	end
end

-- Rope from post to post; it sags.
function Bits.ropes(k: Kit, points: { Vector3 }, closed: boolean)
	local n = #points
	for i, p in points do
		k:cyl(p, 1.5, 0.5, P.brass)
		k:rod(p, p + v3(0, 8, 0), 0.38, P.brass, Bits.FLAT)
		k:ball(p + v3(0, 8.4, 0), 0.8, P.brass)
		if i < n or closed then
			local q = points[i % n + 1]
			local a, b = p + v3(0, 7.4, 0), q + v3(0, 7.4, 0)
			local m1, m2 = a:Lerp(b, 0.28) - v3(0, 1.9, 0), a:Lerp(b, 0.72) - v3(0, 1.9, 0)
			k:rod(a, m1, 0.42, P.rope, Bits.FLAT)
			k:rod(m1, m2, 0.42, P.rope, Bits.FLAT)
			k:rod(m2, b, 0.42, P.rope, Bits.FLAT)
		end
	end
end

function Bits.star(k: Kit, at: CFrame, r: number, look: Look)
	for i = 0, 4 do
		k:box(v3(r * 0.42, r, 0.24), at * CFrame.Angles(0, 0, i * math.pi * 0.4) * CFrame.new(0, r * 0.5, 0), look, Bits.FLAT)
	end
end

return Bits
