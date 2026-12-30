--!strict
-- Small things used in more than one room. All drawn in the pen's local space, standing on y = 0 of the given point.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L

local Props = {}

-- Shaker door or drawer front in the XY plane; the face sits at z .. z + 1.2
-- Every front is painted by hand: a shade lighter or darker than its neighbour, never the same twice in a row.
local SHADES = { 0.93, 0.965, 1, 1.035, 1.07 }
local lastShade = 1
function Props.panel(k: Kit, x0: number, x1: number, y0: number, y1: number, z: number, paint: Look, rail: number?, q: boolean?)
	local r = rail or 3
	lastShade = (lastShade + k.rng:NextInteger(0, 3)) % #SHADES + 1
	local look = Kit.shade(paint, SHADES[lastShade] * if paint.c.G > 0.8 then 0.95 else 1)
	local dark = Kit.shade(look, 0.9)
	k:span(x0 + r - 0.2, y0 + r - 0.2, z, x1 - r + 0.2, y1 - r + 0.2, z + 0.5, dark, { shadow = false })
	k:span(x0, y0, z, x0 + r, y1, z + 1.2, look, { q = q, shadow = false })
	k:span(x1 - r, y0, z, x1, y1, z + 1.2, look, { q = q, shadow = false })
	k:span(x0 + r, y1 - r, z, x1 - r, y1, z + 1.2, look, { shadow = false })
	k:span(x0 + r, y0, z, x1 - r, y0 + r, z + 1.2, look, { shadow = false })
end

function Props.knob(k: Kit, x: number, y: number, z: number)
	k:rod(v3(x, y, z), v3(x, y, z + 0.8), 0.35, L.brass)
	k:ball(v3(x, y, z + 1.2), 0.75, L.brass)
end

-- Curved brass drawer pull
function Props.pull(k: Kit, x: number, y: number, z: number, w: number)
	k:rod(v3(x - w / 2, y, z), v3(x - w / 2, y, z + 1.4), 0.3, L.brass)
	k:rod(v3(x + w / 2, y, z), v3(x + w / 2, y, z + 1.4), 0.3, L.brass)
	k:rod(v3(x - w / 2 - 0.2, y, z + 1.4), v3(x + w / 2 + 0.2, y, z + 1.4), 0.38, L.brass)
end

-- Books standing in a row along x from x0 to x1, spines facing +z.
local SPINES = {
	rgb(152, 62, 56),
	rgb(74, 98, 140),
	rgb(82, 124, 98),
	rgb(188, 148, 84),
	rgb(128, 86, 60),
	rgb(222, 206, 172),
	rgb(168, 88, 48),
	rgb(108, 92, 126),
	rgb(96, 98, 102),
	rgb(150, 60, 50),
	rgb(104, 124, 96),
	rgb(200, 178, 130),
}
function Props.books(k: Kit, x0: number, x1: number, y: number, zBack: number, depth: number, height: number)
	local x = x0
	local rng = k.rng
	local from = k:mark()
	while x < x1 - 1.4 do
		local w = math.min(rng:NextNumber(1.7, 3.6), x1 - x)
		local h = height * rng:NextNumber(0.72, 0.97)
		local d = depth * rng:NextNumber(0.78, 0.95)
		local c = SPINES[rng:NextInteger(1, #SPINES)]
		local look: Look = { c = c, m = Enum.Material.Leather }
		if rng:NextNumber() < 0.07 and x < x1 - 7 then
			-- one leans on its neighbour
			k:box(
				v3(1.8, h * 0.94, d),
				CFrame.new(x + 2.6, y + h * 0.47 + 0.2, zBack + d / 2) * CFrame.Angles(0, 0, rad(12)),
				look,
				{ shadow = false }
			)
			x += 5.2
			continue
		end
		k:span(x, y, zBack, x + w - 0.12, y + h, zBack + d, look, { shadow = false })
		if rng:NextNumber() < 0.42 then
			local gilt = if rng:NextNumber() < 0.6 then L.brass else Kit.paint(L.cream, rgb(230, 218, 190))
			k:span(x + 0.15, y + h * 0.72, zBack + d, x + w - 0.27, y + h * 0.8, zBack + d + 0.12, gilt, { shadow = false })
		end
		x += w
	end
	local wide = x1 - x0
	local row, own = "row3", 13
	if wide > 17 then
		row, own = if math.floor(x0 + y) % 2 == 0 then "row1" else "row2", 24
	end
	k:sculpt("library", row, v3(x0, y, zBack), { from = from, size = v3(wide / own, height / 10.6, depth / 9.4) })
end

-- One encyclopaedia, bought by the metre: matching volumes, in up to three runs. One volume is always missing.
function Props.volumes(k: Kit, x0: number, x1: number, y: number, zBack: number, depth: number, height: number, c: Color3)
	local look: Look = { c = c, m = Enum.Material.Leather }
	local gap = x0 + (x1 - x0) * k.rng:NextNumber(0.3, 0.7)
	local from = k:mark()
	for i, r in { { x0, gap }, { gap + 2.6, x1 } } do
		local a, b, h = r[1], r[2], height - i * 0.3
		local z = zBack + depth
		k:span(a, y, zBack, b, y + h, z, Kit.shade(look, 1.04 - i * 0.05), { shadow = false })
		for _, f in { 0.2, 0.78 } do
			k:span(a, y + h * f, z, b, y + h * f + 0.5, z + 0.1, L.brass, { shadow = false })
		end
		local n = math.max(1, math.round((b - a) / 2.8))
		for j = 1, n - 1 do
			local x = a + (b - a) * j / n
			k:span(x - 0.16, y, z, x + 0.16, y + h + 0.05, z + 0.14, Kit.shade(look, 0.45), { shadow = false })
		end
	end
	k:sculpt(
		"library",
		if c.R > c.B * 1.5 then "oxblood" else "green",
		v3(x0, y, zBack),
		{ from = from, size = v3((x1 - x0) / 22.1, height / 10, depth / 8.6) }
	)
end

-- Lying stack of books; returns the height.
function Props.bookStack(k: Kit, at: Vector3, count: number, w: number, d: number, q: boolean?): number
	local y = 0
	local from = k:mark()
	for i = 1, count do
		local rng = k.rng
		local h = rng:NextNumber(1.8, 3.2)
		local cf = CFrame.new(at + v3(0, y + h / 2, 0)) * CFrame.Angles(0, rng:NextNumber(-0.18, 0.18), 0)
		local ww, dd = w * rng:NextNumber(0.86, 1), d * rng:NextNumber(0.86, 1)
		local cover: Look = { c = SPINES[(i * 5 + rng:NextInteger(0, 3)) % #SPINES + 1], m = Enum.Material.Leather }
		k:box(v3(ww, 0.45, dd), cf * CFrame.new(0, h / 2 - 0.22, 0), cover, { q = q, shadow = false })
		k:box(v3(ww, 0.45, dd), cf * CFrame.new(0, -h / 2 + 0.22, 0), cover, { shadow = false })
		k:box(v3(0.5, h, dd), cf * CFrame.new(-ww / 2 + 0.25, 0, 0), cover, { shadow = false })
		k:box(v3(ww - 0.9, h - 0.8, dd - 0.9), cf, L.cream, { shadow = false })
		y += h
	end
	local turned = CFrame.new(at) * CFrame.Angles(0, -math.pi / 2, 0) -- their backs to the front
	if count > 2 then
		k:sculpt("library", "pile3", turned, { from = from, size = v3(d / 11.6, y / 7.85, w / 15.4) })
	else
		k:sculpt("library", "pile2", turned, { from = from, size = v3(d / 8.5, y / 4.95, w / 10.3) })
	end
	return y
end

-- Copper saucepan with lid
function Props.pot(k: Kit, at: Vector3, r: number, h: number, q: boolean?)
	local g = k:group("CopperPot", at)
	g:cyl(v3(0, 0, 0), r, h, L.copper, { q = q })
	g:cyl(v3(0, h - 0.7, 0), r + 0.35, 0.7, L.copperDark)
	g:cyl(v3(0, h, 0), r * 0.96, 0.5, L.copper)
	g:cyl(v3(0, h + 0.5, 0), r * 0.62, 0.5, L.copper)
	g:cyl(v3(0, h + 1, 0), 0.45, 0.8, L.brass)
	g:ball(v3(0, h + 2, 0), 0.8, L.brass)
	for _, s in { -1, 1 } do
		g:rod(v3(s * r, h * 0.7, -1.6), v3(s * (r + 1.7), h * 0.74, -1.6), 0.32, L.brass)
		g:rod(v3(s * r, h * 0.7, 1.6), v3(s * (r + 1.7), h * 0.74, 1.6), 0.32, L.brass)
		g:rod(v3(s * (r + 1.7), h * 0.74, -1.9), v3(s * (r + 1.7), h * 0.74, 1.9), 0.4, L.brass)
	end
	g:sculpt("kitchen", "pot", nil, { size = v3(r / 5, h / 6, r / 5) })
end

-- Pan hanging flat against a wall: handle up, face towards +z. `at` is the hook.
function Props.hangingPan(k: Kit, at: Vector3, r: number, handle: number, tilt: number?)
	local g = k:group("CopperPan", CFrame.new(at) * CFrame.Angles(0, 0, rad(tilt or 0)))
	local y = -handle - r
	g:rod(v3(0, y, -0.2), v3(0, y, 1.9), r, L.copper)
	g:rod(v3(0, y, 1.9), v3(0, y, 2.3), r + 0.3, L.copperDark)
	g:rod(v3(0, y, 2.3), v3(0, y, 2.45), r - 0.7, L.copper)
	g:rod(v3(0, y, 2.45), v3(0, y, 2.55), r * 0.55, L.copperDark)
	g:bar(v3(0, y + r - 0.6, 1.6), v3(0, -1, 0.6), 1.3, 0.5, L.brass)
	g:hoop(v3(0, 0, 0.5), 1, 0.4, 6, L.brass)
	g:sculpt("kitchen", "pan", nil, { size = v3(r / 7.35, (handle + r) / 16, r / 7.35) })
end

-- The big kettle. Spout tip towards +x.
function Props.kettle(k: Kit, at: Vector3, s: number, q: boolean?): (Kit, Vector3)
	local g = k:group("Kettle", at)
	g:cyl(v3(0, 0, 0), 6.4 * s, 1 * s, L.copperDark)
	g:cyl(v3(0, 1 * s, 0), 7 * s, 2 * s, L.copper, { q = q })
	g:cyl(v3(0, 3 * s, 0), 7.3 * s, 6 * s, L.copper, { q = q })
	g:egg(v3(17, 13.4, 17) * s, v3(0, 6.6 * s, 0), L.copper)
	g:cyl(v3(0, 11.6 * s, 0), 3.6 * s, 0.9 * s, L.copperDark)
	local lid = g:group(if q then "KettleLid" else "Lid")
	lid:cyl(v3(0, 12.5 * s, 0), 3.1 * s, 0.7 * s, L.copper)
	lid:cyl(v3(0, 13.2 * s, 0), 0.7 * s, 1 * s, L.brass)
	lid:ball(v3(0, 14.8 * s, 0), 1.2 * s, L.black)
	-- spout
	local pts = { v3(6.6, 4.5, 0), v3(9.4, 6.4, 0), v3(11, 9.2, 0), v3(12.6, 12.2, 0) }
	local widths = { 2.2, 1.7, 1.3 }
	for i = 1, 3 do
		g:rod(pts[i] * s, pts[i + 1] * s, widths[i] * s, L.copper)
		g:ball(pts[i + 1] * s, widths[i] * s * 0.98, L.copper)
	end
	local tip = pts[4] * s + v3(0.7, 1.2, 0) * s
	g:rod(pts[4] * s, tip, 1.45 * s, L.copperDark)
	-- handle
	for _, x in { -5.2, 5.2 } do
		g:rod(v3(x, 9.6, 0) * s, v3(x * 1.06, 17, 0) * s, 0.5 * s, L.brass)
		g:ball(v3(x * 1.06, 17, 0) * s, 0.55 * s, L.brass)
		g:rod(v3(x * 1.06, 17, 0) * s, v3(x * 0.62, 20.4, 0) * s, 0.5 * s, L.brass)
	end
	g:rod(v3(-3.6, 20.5, 0) * s, v3(3.6, 20.5, 0) * s, 1.05 * s, L.black)
	return g, tip
end

-- Willow-pattern cup and saucer
function Props.teacup(k: Kit, at: Vector3, s: number, q: boolean?)
	local g = k:group("Teacup", at)
	g:lathe(Vector3.zero, { { 4 * s, 0.5 * s }, { 6.4 * s, 0.5 * s }, { 7.6 * s, 0.4 * s } }, L.china)
	g:cyl(v3(0, 1.4 * s, 0), 7.1 * s, 0.06, L.chinaBlue)
	g:cyl(v3(0, 1.42 * s, 0), 6.6 * s, 0.08, L.china)
	g:lathe(v3(0, 1.4 * s, 0), { { 2.4 * s, 0.8 * s }, { 3.6 * s, 1 * s }, { 4.5 * s, 1.4 * s } }, L.china, { q = q })
	g:cyl(v3(0, 4.6 * s, 0), 4.95 * s, 1.5 * s, L.chinaBlue)
	g:cyl(v3(0, 6.1 * s, 0), 5.1 * s, 0.8 * s, L.china)
	local tea: Look = { c = rgb(142, 74, 34), m = Enum.Material.SmoothPlastic, r = 0.12 }
	g:cyl(v3(0, 6.85 * s, 0), 4.7 * s, 0.1, tea, { name = "Tea" })
	g:box(
		v3(0.4, 0.4, 0.4),
		v3(0, 7.2 * s, 0),
		{ c = L.china.c, m = Enum.Material.SmoothPlastic, t = 1 },
		{ name = "CupSteam", shadow = false }
	)
	for i = 0, 7 do
		local a = i * math.pi / 4
		g:ball(v3(math.cos(a) * 4.75, 5.35, math.sin(a) * 4.75) * s, 0.55 * s, L.china)
	end
	g:hoop(CFrame.new(v3(5.4, 4.7, 0) * s), 1.7 * s, 0.6 * s, 8, L.china)
	g:sculpt("table", "cup", CFrame.Angles(0, math.pi, 0), { keep = { "Tea" }, size = v3(1.04, 1.07, 1.04) * s })
end

function Props.plates(k: Kit, at: Vector3, r: number, count: number)
	local from = k:mark()
	k:cyl(at, r * 0.6, count * 0.75, Kit.shade(L.china, 0.8))
	for i = 1, count do
		local y = (i - 1) * 0.75
		k:cyl(at + v3(0, y + 0.2, 0), r * (1 - i % 2 * 0.03), 0.5, if i == count then L.china else L.chinaBlue)
	end
	k:cyl(at + v3(0, count * 0.75 - 0.05, 0), r * 0.86, 0.06, L.chinaBlue)
	k:cyl(at + v3(0, count * 0.75 - 0.03, 0), r * 0.78, 0.08, L.china)
	k:sculpt("kitchen", "plates", at, { from = from, size = v3(r / 5, count / 5, r / 5) })
end

function Props.mug(k: Kit, at: Vector3, s: number, look: Look)
	local from = k:mark()
	k:cyl(at, 2.1 * s, 4.4 * s, look)
	k:cyl(at + v3(0, 4.3 * s, 0), 1.75 * s, 0.14, Kit.shade(look, 0.5))
	k:hoop(CFrame.new(at + v3(2.4 * s, 2.3 * s, 0)), 1.2 * s, 0.5 * s, 6, look, nil, -150, 0)
	if look == L.china then
		k:sculpt("kitchen", "mug", at, { from = from, size = Vector3.one * s })
	end
end

-- Storage jar, in china, copper or painted china
function Props.canister(k: Kit, at: Vector3, r: number, h: number, kind: string)
	local from = k:mark()
	local look = if kind == "copper" then L.copper else L.china
	k:cyl(at, r, h, look)
	k:cyl(at + v3(0, h, 0), r * 1.08, h * 0.12, look)
	k:ball(at + v3(0, h * 1.18, 0), r * 0.24, if kind == "copper" then L.brass else L.china)
	if kind == "blue" then
		k:cyl(at + v3(0, h * 0.12, 0), r * 1.01, h * 0.1, L.chinaBlue)
		k:cyl(at + v3(0, h * 0.8, 0), r * 1.01, h * 0.1, L.chinaBlue)
		k:egg(v3(r * 1.1, h * 0.42, 0.5), at + v3(0, h * 0.5, r * 0.94), L.chinaBlue)
	end
	if kind ~= "china" then
		k:sculpt("kitchen", if kind == "copper" then "cujar" else "bluejar", at, { from = from, size = v3(r / 3, h / 7.5, r / 3) })
	end
end

-- A leaf: long thin egg pointing away from `at`
local function leaf(k: Kit, from: Vector3, to: Vector3, width: number, look: Look)
	local cf = Kit.along(from, to)
	k:egg(v3(width, width * 0.16, (to - from).Magnitude), cf, look, { shadow = false })
end

-- Potted plant, standing on `at`. Every style is one character: "fern", "herb", "bush", "droop" (huge and tired),
-- "cactus" (in a party hat), "pencil" (a tomato that needs help), "snake" (blades), "lone" (one leaf, very proud),
-- "tulips", "palm".
function Props.plant(k: Kit, at: Vector3, s: number, style: string, pot: Look?)
	local g = k:group("Plant", at)
	local rng = k.rng
	local clay = pot or L.terracotta
	if style == "droop" or style == "palm" then -- a big belly
		g:lathe(Vector3.zero, { { 2.8 * s, 1 * s }, { 3.7 * s, 1.8 * s }, { 4 * s, 1.8 * s }, { 3.5 * s, 1.4 * s } }, clay)
	else
		g:lathe(Vector3.zero, { { 2.6 * s, 2.5 * s }, { 3.1 * s, 2.5 * s } }, clay)
		g:cyl(v3(0, 5 * s, 0), 3.8 * s, 1.2 * s, clay)
	end
	g:cyl(v3(0, 6 * s, 0), 3.3 * s, 0.3 * s, L.soil)
	local top = v3(0, 6.2 * s, 0)
	local function green(): Look
		return Kit.shade(if rng:NextNumber() < 0.5 then L.leaf else L.leafDark, rng:NextNumber(0.85, 1.25))
	end
	-- a leaf in two pieces, bent in the middle
	local function arch(a: number, out: number, lift: number, fall: number, width: number)
		local dir = v3(math.cos(a), 0, math.sin(a))
		local mid = top + dir * out * 0.5 + v3(0, lift, 0)
		local look = green()
		leaf(g, top, mid, width * 0.75, look)
		leaf(g, mid - dir * 0.6 * s, top + dir * out + v3(0, fall, 0), width, look)
	end
	if style == "fern" then
		for i = 1, 12 do
			local lift = rng:NextNumber(3.5, 8) * s
			arch(i * 2.4, rng:NextNumber(5, 8.5) * s, lift, lift * 0.5, 1.9 * s)
		end
	elseif style == "droop" then
		for i = 1, 9 do -- broad leaves: up, over, and down past the rim
			local a = i * 2.4
			local dir = v3(math.cos(a), 0, math.sin(a))
			local side = v3(-dir.Z, 0, dir.X) * rng:NextNumber(-1, 1)
			local out, up = rng:NextNumber(5.4, 8.4) * s, rng:NextNumber(5, 12) * s
			local p1 = top + dir * out * 0.35 + v3(0, up, 0)
			local p2 = top + dir * out * 0.85 + side * s + v3(0, up * 0.92, 0)
			local p3 = top + dir * (out * 1.25) + side * 1.6 * s + v3(0, up * 0.92 - rng:NextNumber(3.4, 6) * s, 0)
			local look = green()
			g:rod(top, p1, 0.3 * s, L.leafDark, { shadow = false })
			leaf(g, p1 - dir * 1.2 * s - v3(0, 0.6 * s, 0), p2 + dir * 1.1 * s, 5 * s, look)
			leaf(g, p2 - dir * 1.2 * s + v3(0, 0.5 * s, 0), p3, 4.4 * s, Kit.shade(look, 0.92))
		end
		g:egg(v3(4, 0.5, 2.4) * s, v3(8.4 * s, 0.3, 1.2 * s), Kit.paint(L.leaf, rgb(168, 142, 62)), { shadow = false }) -- one gave up
	elseif style == "palm" then
		g:rod(top, top + v3(1, 9, 0.4) * s, 0.8 * s, L.oakDark)
		g:rod(top + v3(1, 9, 0.4) * s, top + v3(0.6, 17, 0) * s, 0.6 * s, L.oakDark)
		top += v3(0.6, 17, 0) * s
		for i = 1, 10 do
			arch(i * 2.4, rng:NextNumber(9, 13) * s, rng:NextNumber(3, 7) * s, -rng:NextNumber(1, 6) * s, 2.6 * s)
		end
	elseif style == "snake" then
		for i = 1, 9 do
			local a = i * 2.4
			local dir = v3(math.cos(a), 0, math.sin(a))
			leaf(g, top + dir * 0.8 * s, top + dir * (1.6 + i % 3 * 0.7) * s + v3(0, 8 + i * 7 % 5 * 1.7, 0) * s, 1.9 * s, green())
		end
	elseif style == "herb" then
		for i = 1, 14 do
			local a = i * 2.4
			local dir = v3(math.cos(a), rng:NextNumber(0.9, 2.2), math.sin(a)).Unit
			leaf(g, top + dir * s, top + dir * rng:NextNumber(3.5, 5.5) * s, 1.7 * s, green())
		end
	elseif style == "tulips" then
		for i, c in { rgb(196, 92, 74), rgb(214, 160, 82), rgb(196, 92, 74) } do
			local a = i * 2.1
			local head = top + v3(math.cos(a) * 3, 9 - i * 1.4, math.sin(a) * 2) * s
			g:rod(top, head, 0.3 * s, L.leaf)
			g:egg(v3(2.4, 3.4, 2.4) * s, head + v3(0, 1.2 * s, 0), { c = c, m = Enum.Material.SmoothPlastic })
			leaf(g, top, top + v3(math.cos(a + 0.8) * 3.4, 6, math.sin(a + 0.8) * 3) * s, 1.8 * s, green())
		end
	elseif style == "lone" then
		g:rod(top, top + v3(0.6, 6, 0) * s, 0.35 * s, L.leaf)
		leaf(g, top + v3(0.4, 5.4, 0) * s, top + v3(-4.6, 9, 1.4) * s, 3.4 * s, green())
		g:box(v3(3, 1.6, 0.2) * s, CFrame.new(v3(1.6, 8.2, 2.4) * s) * CFrame.Angles(0, 0, 0.12), L.cream) -- its name plate
		g:rod(top + v3(1.6, -0.4, 2.3) * s, top + v3(1.7, 1.6, 2.3) * s, 0.14 * s, L.oakLight)
	elseif style == "cactus" then
		local skin: Look = { c = rgb(94, 132, 84), m = Enum.Material.SmoothPlastic }
		g:egg(v3(5.4, 11, 5.4) * s, top + v3(0, 4.6, 0) * s, skin)
		g:rod(top + v3(2, 4, 0) * s, top + v3(4.4, 4.6, 0) * s, 1.1 * s, skin)
		g:egg(v3(2.3, 5, 2.3) * s, top + v3(4.6, 6.4, 0) * s, skin)
		for i = 0, 6 do
			local a = i * 2.4
			local p = top + v3(math.cos(a) * 2.6, 2 + i * 0.95, math.sin(a) * 2.6) * s
			g:rod(p, p + v3(math.cos(a), 0.3, math.sin(a)) * 0.9 * s, 0.1 * s, L.cream, { shadow = false })
		end
		-- it is somebody's birthday
		local hat = g:at(CFrame.new(top + v3(0.4, 9.4, 0) * s) * CFrame.Angles(0, 0, -0.2))
		for i, look in { L.red, L.yellow, L.red, L.yellow } do
			hat:cyl(v3(0, (i - 1) * 1.1 * s, 0), (2.1 - i * 0.42) * s, 1.12 * s, look)
		end
		hat:ball(v3(0, 4.9 * s, 0), 0.7 * s, L.cream)
	elseif style == "pencil" then
		local tip = top + v3(1, 14, 0) * s
		g:rod(top + v3(1.6, -1, 0) * s, tip, 0.5 * s, L.yellow) -- the pencil
		g:rod(tip, tip + v3(0.02, 0.9, 0) * s, 0.55 * s, Kit.paint(L.red, rgb(206, 132, 128)))
		local bends =
			{ top, top + v3(0.4, 5, 0.6) * s, top + v3(1.6, 9, 0.2) * s, top + v3(-1.6, 12.6, 0.6) * s, top + v3(-4.4, 11, 0.8) * s }
		for i = 1, 4 do
			g:rod(bends[i], bends[i + 1], 0.3 * s, L.leaf)
			local side = if i % 2 == 0 then -1 else 1
			leaf(g, bends[i + 1], bends[i + 1] + v3(side * 3.4, 0.8, 1.6) * s, 2 * s, green())
			leaf(g, bends[i + 1], bends[i + 1] + v3(-side * 2.4, -0.6, -2) * s, 1.7 * s, green())
		end
		g:ball(bends[5] - v3(0, 1.8, 0) * s, 1.4 * s, { c = rgb(196, 70, 48), m = Enum.Material.SmoothPlastic, r = 0.08 })
		g:ball(bends[4] - v3(-1, 1.6, -1) * s, 1 * s, { c = rgb(160, 168, 74), m = Enum.Material.SmoothPlastic, r = 0.08 })
		g:hoop(CFrame.new(top + v3(1.4, 7.6, 0) * s) * CFrame.Angles(math.pi / 2, 0, 0), 0.7 * s, 0.25 * s, 5, L.red) -- string
	else
		for i = 1, 22 do
			local a = i * 2.4
			local up = rng:NextNumber(0, 1)
			local c = top + v3(math.cos(a) * (1 - up * 0.7) * 5, 2 + up * 8, math.sin(a) * (1 - up * 0.7) * 5) * s
			local dir = (c - (top + v3(0, 2 * s, 0))).Unit
			leaf(g, c - dir * 2 * s, c + (dir + v3(0, -0.35, 0)) * 2.4 * s, 3.1 * s, green())
		end
		for i = 1, 3 do
			local a = i * 2.1
			g:rod(top, top + v3(math.cos(a) * 2, 6, math.sin(a) * 2) * s, 0.22 * s, L.leafDark)
		end
	end
end

-- Ivy trailing down from `at`
function Props.trail(k: Kit, at: Vector3, length: number, count: number)
	local g = k:group("Ivy", at)
	local rng = k.rng
	for strand = 1, 3 do
		local x = (strand - 2) * 2.6
		local n = math.floor(count / 3)
		local len = length * (1.15 - strand * 0.2)
		g:rod(v3(x, 0, 0), v3(x + 1, -len, 0.6), 0.15, L.leafDark)
		for i = 1, n do
			local y = -len * i / n
			local side = if i % 2 == 0 then 1 else -1
			g:egg(
				v3(2.7, 0.4, 2.2),
				CFrame.new(x + side * 1.3 - y / len, y, 0.8) * CFrame.Angles(rad(rng:NextNumber(40, 80)), 0, rad(side * 35)),
				Kit.shade(L.leaf, rng:NextNumber(0.75, 1.2)),
				{ shadow = false }
			)
		end
	end
end

-- Jug of hydrangeas
function Props.flowers(k: Kit, at: Vector3, s: number, color: Color3, second: Color3)
	local g = k:group("Flowers", at)
	g:lathe(
		Vector3.zero,
		{ { 2.2 * s, 0.6 * s }, { 3 * s, 1.4 * s }, { 3.5 * s, 2.6 * s }, { 2.9 * s, 1.4 * s }, { 2.2 * s, 1.6 * s }, { 2.6 * s, 0.7 * s } },
		L.china
	)
	g:hoop(CFrame.new(v3(3.6, 4.8, 0) * s), 1.9 * s, 0.6 * s, 7, L.china, nil, -170, -10)
	local rng = k.rng
	for i = 1, 5 do
		local a = i * 1.257
		local c = v3(math.cos(a) * 3.6, 11 + (i % 2) * 2.4, math.sin(a) * 3.6) * s
		g:rod(v3(0, 7, 0) * s, c, 0.22 * s, L.leafDark)
		local look: Look = { c = if i % 2 == 0 then color else second, m = Enum.Material.SmoothPlastic }
		g:ball(c, 2.2 * s, look)
		for j = 1, 9 do
			local b, u = j * 2.4, 1 - (j / 9) * 1.5
			local ring = math.sqrt(math.max(0, 1 - u * u))
			g:ball(c + v3(math.cos(b) * ring, u, math.sin(b) * ring) * 2 * s, 0.85 * s, Kit.shade(look, rng:NextNumber(0.9, 1.18)))
		end
	end
	for i = 1, 6 do
		local a = i * 1.05
		leaf(g, v3(0, 7.4, 0) * s, v3(math.cos(a) * 6, 9, math.sin(a) * 6) * s, 2.8 * s, L.leafDark)
	end
end

-- Round clock on the wall plane z = 0
function Props.clock(k: Kit, x: number, y: number, r: number, rim: Look)
	local g = k:group("Clock", v3(x, y, 0))
	g:rod(v3(0, 0, 0), v3(0, 0, 1.8), r, rim)
	g:rod(v3(0, 0, 1.8), v3(0, 0, 2), r * 0.87, L.cream)
	for i = 0, 11 do
		local long = if i % 3 == 0 then 0.2 else 0.1
		g:box(
			v3(r * 0.05, r * long, 0.15),
			CFrame.Angles(0, 0, i * math.pi / 6) * CFrame.new(0, r * (0.8 - long / 2), 2.05),
			L.black,
			{ shadow = false }
		)
	end
	g:box(v3(r * 0.07, r * 0.5, 0.2), CFrame.Angles(0, 0, rad(-62)) * CFrame.new(0, r * 0.2, 2.2), L.black, { shadow = false })
	g:box(v3(r * 0.05, r * 0.72, 0.2), CFrame.Angles(0, 0, rad(-300)) * CFrame.new(0, r * 0.3, 2.4), L.black, { shadow = false })
	g:rod(v3(0, 0, 2), v3(0, 0, 2.7), r * 0.07, L.brass)
end

-- Folds of cloth hanging from y1 to y0 between x0 and x1 at depth z
function Props.drape(k: Kit, x0: number, x1: number, y0: number, y1: number, z: number, look: Look, folds: number)
	local w = (x1 - x0) / folds
	local from = k:mark()
	for i = 1, folds do
		local x = x0 + (i - 0.5) * w
		k:cyl(v3(x, y0, z + (i % 2) * w * 0.35), w * 0.62, y1 - y0, Kit.shade(look, if i % 2 == 0 then 0.86 else 1), { name = "Drape" }) -- client/Shiver stirs them
	end
	k:sculpt("cloth", "drape", v3((x0 + x1) / 2, y0, z + w * 0.2), {
		from = from,
		size = v3((x1 - x0) / 16, (y1 - y0) / 10, math.clamp((x1 - x0) / 16, 0.4, 1.2)),
		color = look.c,
		name = "Drape",
	})
end

-- Candlestick, light optional
function Props.candle(k: Kit, at: Vector3, s: number)
	k:cyl(at, 1.8 * s, 0.4 * s, L.brass)
	k:cyl(at, 0.5 * s, 6.2 * s, L.brass)
	for _, knob in { { 0.5, 2.9, 1 }, { 1.9, 1.7, 1.8 }, { 3.5, 2.1, 1 }, { 5, 1.4, 1.5 }, { 6.3, 2.5, 0.9 } } do -- turned: how high, how wide, how tall
		k:egg(v3(knob[2], knob[3], knob[2]) * s, at + v3(0, knob[1] * s, 0), L.brass)
	end
	k:cyl(at + v3(0, 6.6 * s, 0), 0.6 * s, 4 * s, L.cream)
	k:egg(v3(0.8, 1.8, 0.8) * s, at + v3(0, 11.4 * s, 0), L.warm)
end

-- Table lamp with a glowing shade
function Props.tableLamp(k: Kit, at: Vector3, s: number, base: Look, bright: number)
	local g = k:group("Lamp", at)
	g:lathe(
		Vector3.zero,
		{ { 2.6 * s, 0.7 * s }, { 1 * s, 0.8 * s }, { 2.2 * s, 1.4 * s }, { 2.9 * s, 2.6 * s }, { 2 * s, 1.4 * s }, { 0.8 * s, 2 * s } },
		base
	)
	local shade = Kit.shade(L.shade, 0.92)
	for i = 0, 4 do
		g:cyl(v3(0, (9 + i * 1.5) * s, 0), (5.4 - i * 0.55) * s, 1.52 * s, shade, { light = true })
	end
	g:cyl(v3(0, 8.8 * s, 0), 5.5 * s, 0.4 * s, L.brass)
	local glow = g:ball(v3(0, 11 * s, 0), 0.8 * s, L.bulb, { light = true })
	g:lamp(glow, 46, bright)
end

-- Wooden alphabet block
local BRIGHT = { L.red, L.blue, L.yellow, L.green }
function Props.toyBlock(k: Kit, at: CFrame, size: number, index: number, q: boolean?)
	local look = BRIGHT[index % #BRIGHT + 1]
	k:box(Vector3.one * size, at, L.oakLight, { q = q })
	local s = size * 0.76
	local t = size * 1.03
	k:box(v3(s, s, t), at, look, { shadow = false })
	k:box(v3(t, s, s), at, look, { shadow = false })
	k:box(v3(s * 0.5, s * 0.5, size * 1.05), at, L.oakLight, { shadow = false })
	k:box(v3(size * 1.05, s * 0.5, s * 0.5), at, L.oakLight, { shadow = false })
end

return Props
