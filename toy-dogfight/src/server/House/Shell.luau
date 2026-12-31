--!strict
-- Floors, ceilings, walls, windows, door trims, beams and the air duct.
local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local L = Kit.L
local M = Enum.Material

local Shell = {}

-- Window holes, in world x (south walls) and y. Used by the walls here and by the garden light.
Shell.KitchenWindow = { -322, 36, -98, 108 }
Shell.LandingWindow = { -24, 60, 24, 112 }
Shell.LivingWindows = { { 104, 38, 212, 108 }, { 236, 38, 344, 108 } }

local OUT = {
	north = Vector3.zAxis,
	south = -Vector3.zAxis,
	west = Vector3.xAxis,
	east = -Vector3.xAxis,
}

-- Big black-framed window in wall-local space: glass, thick posts, thin glazing bars, latches, sill.
local function window(k: Kit, x0: number, y0: number, x1: number, y1: number, bays: number, cols: number, rows: number, sill: number)
	local g = k:group("Window")
	local black = Kit.paint(L.black, rgb(66, 70, 66))
	g:span(x0, y0, -2.4, x1, y1, -2, L.glass, { q = true, shadow = false, name = "Glass" })
	local f = 3
	g:span(x0, y0, -4, x0 + f, y1, 0.8, black)
	g:span(x1 - f, y0, -4, x1, y1, 0.8, black)
	g:span(x0, y1 - f, -4, x1, y1, 0.8, black)
	g:span(x0, y0, -4, x1, y0 + f, 0.8, black)
	local w = (x1 - x0) / bays
	local split = y0 + (y1 - y0) * 0.62
	for i = 1, bays - 1 do
		local x = x0 + i * w
		g:span(x - 1.6, y0, -3.8, x + 1.6, y1, 0.6, black)
	end
	g:span(x0, split - 1.3, -3.6, x1, split + 1.3, 0.3, black, { shadow = false })
	for b = 0, bays - 1 do
		for c = 1, cols - 1 do
			local x = x0 + b * w + c * w / cols
			g:span(x - 0.45, y0, -3, x + 0.45, y1, -1.2, black, { shadow = false }) -- only the posts draw stripes on the floor
		end
		-- latch
		local x = x0 + (b + 0.5) * w
		g:span(x - 1.5, split - 0.6, 0.3, x + 1.5, split + 0.6, 0.9, L.brass)
		g:rod(v3(x, split, 0.9), v3(x + 1.7, split, 1.4), 0.35, L.brass)
	end
	for r = 1, rows - 1 do
		local y = y0 + r * (y1 - y0) / rows
		if math.abs(y - split) > 3 then
			g:span(x0, y - 0.45, -3, x1, y + 0.45, -1.2, black, { shadow = false })
		end
	end
	-- casing and sill
	local white = L.white
	g:span(x0 - 4, y0 - 1, 0, x0, y1, 1.4, white)
	g:span(x1, y0 - 1, 0, x1 + 4, y1, 1.4, white)
	g:span(x0 - 5, y1, 0, x1 + 5, y1 + 4, 1.8, white)
	g:span(x0 - 6, y1 + 4, 0, x1 + 6, y1 + 5, 2.8, white)
	g:span(x0 - 6, y0 - 2, -2, x1 + 6, y0, sill, L.marble, { q = true, shadow = false }) -- the wall below does the shading; this would only narrow the sun
	g:span(x0 - 5, y0 - 3, 0, x1 + 5, y0 - 2, sill - 1.5, white)
end

-- Moulded trim along a wall, broken at the given gaps {from, to}
local function run(_: Kit, x0: number, x1: number, gaps: { { number } }, draw: (number, number) -> ())
	local x = x0
	table.sort(gaps, function(a: { number }, b: { number })
		return a[1] < b[1]
	end)
	for _, g in gaps do
		if g[1] > x + 0.1 then
			draw(x, g[1])
		end
		x = math.max(x, g[2])
	end
	if x1 > x + 0.1 then
		draw(x, x1)
	end
end
Shell.run = run

local function skirting(k: Kit, x0: number, x1: number, gaps: { { number } }, look: Look)
	run(k, x0, x1, gaps, function(a, b)
		k:span(a, 0, 0, b, 5.4, 1.2, look, { shadow = false })
		k:span(a, 5.4, 0, b, 6.4, 0.7, look, { shadow = false })
	end)
end
local function cornice(k: Kit, x0: number, x1: number, y: number, look: Look)
	k:span(x0, y - 1.6, 0, x1, y, 5, look, { shadow = false })
	k:span(x0, y - 3.4, 0, x1, y - 1.6, 3.2, look, { shadow = false })
	k:span(x0, y - 5, 0, x1, y - 3.4, 1.4, look, { shadow = false })
end

-- Door casing around a hole {x0, y0, x1, y1} in wall-local space
local function casing(k: Kit, h: { number }, look: Look, w: number, sill: boolean)
	k:span(h[1] - w, if sill then h[2] else 0, 0, h[1], h[4], 1.3, look)
	k:span(h[3], if sill then h[2] else 0, 0, h[3] + w, h[4], 1.3, look)
	k:span(h[1] - w + 0.8, if sill then h[2] else 0, 1.3, h[1] - w + 2, h[4], 1.8, look, { shadow = false })
	k:span(h[3] + w - 2, if sill then h[2] else 0, 1.3, h[3] + w - 0.8, h[4], 1.8, look, { shadow = false })
	k:span(h[1] - w, h[4], 0, h[3] + w, h[4] + w, 1.5, look)
	k:span(h[1] - w - 1, h[4] + w, 0, h[3] + w + 1, h[4] + w + 1.2, 2.6, look)
	if sill then
		k:span(h[1] - w - 1, h[2] - 1.4, 0, h[3] + w + 1, h[2], 3.4, look)
	end
end

local function openingHoles(room: string, along: (Vector3) -> number): { { number } }
	local list: { { number } } = {}
	for _, o in Layout.Openings do
		if table.find(o.rooms, room) then
			local c = along(o.position)
			table.insert(list, { c - o.size.Z / 2, o.position.Y - o.size.Y / 2, c + o.size.Z / 2, o.position.Y + o.size.Y / 2 })
		end
	end
	return list
end

local function ductTrim(k: Kit, h: { number })
	-- brass-screwed vent frame with its grille hanging open
	local f = L.duct
	k:span(h[1] - 2, h[2] - 2, 0, h[1], h[4] + 1.4, 1, f)
	k:span(h[3], h[2] - 2, 0, h[3] + 2, h[4] + 1.4, 1, f)
	k:span(h[1] - 2, h[4], 0, h[3] + 2, h[4] + 1.4, 1, f)
	k:span(h[1] - 2, h[2] - 2, 0, h[3] + 2, h[2], 1, f)
	local g = k:group("Grille", CFrame.new((h[1] + h[3]) / 2, h[2] - 2, 1) * CFrame.Angles(math.rad(168), 0, 0))
	local w = (h[3] - h[1]) / 2
	g:span(-w, 0, 0, -w + 1.4, 20, 0.8, f)
	g:span(w - 1.4, 0, 0, w, 20, 0.8, f)
	g:span(-w, 18.6, 0, w, 20, 0.8, f)
	g:span(-w, 0, 0, w, 1.4, 0.8, f)
	for i = 1, 7 do
		g:box(v3(w * 2 - 2, 1.5, 0.3), CFrame.new(0, 1 + i * 2.3, 0.4) * CFrame.Angles(math.rad(35), 0, 0), f, { shadow = false })
	end
end

function Shell.build(root: Kit)
	local k = root:group("Shell")
	local rooms = Layout.Rooms
	local kit, living = rooms[1], rooms[3]

	-- solid ground and ceilings (each a single query box; the pretty surfaces sit on top)
	k:span(-350, -4, -156, 390, -0.4, 156, Kit.paint(L.slate, rgb(60, 56, 52)), { q = true, name = "Ground" })

	-- KITCHEN ------------------------------------------------------------------------------------
	do
		local g = root:group("KitchenShell")
		-- checkered marble
		g:span(kit.min.X, -0.4, kit.min.Z, kit.max.X + 4, 0, kit.max.Z, L.marbleTile, { q = true })
		local nx, nz = 20, 14
		local sx, sz = 280 / nx, 200 / nz
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				if (i + j) % 2 == 0 then
					g:span(
						-344 + i * sx,
						0,
						-100 + j * sz,
						-344 + (i + 1) * sx,
						0.08,
						-100 + (j + 1) * sz,
						Kit.shade(L.marbleBlack, 0.9 + (i * 7 + j * 3) % 5 * 0.06),
						{ shadow = false }
					)
				end
			end
		end
		g:span(-348, 120, -104, -62, 124, 104, L.ceiling, { q = true, name = "Ceiling" })
		-- oak beams
		for i = 0, 4 do
			local x = -316 + i * 56
			g:span(x - 3.4, 114.4, -100, x + 3.4, 120, 100, L.beam, { q = true })
		end
		g:span(-344, 115.4, -3, -64, 120, 3, Kit.shade(L.beam, 0.92), { q = true })
		local n = g:at(Kit.wallFrame(v3(0, 0, -100), OUT.north))
		n:wall(-348, -62, 0, 120, -4, 0, {}, L.putty)
		local w = g:at(Kit.wallFrame(v3(-344, 0, 0), OUT.west))
		w:wall(-104, 104, 0, 120, -4, 0, {}, L.putty)
		local s = g:at(Kit.wallFrame(v3(0, 0, 100), OUT.south))
		local kw = Shell.KitchenWindow
		s:wall(-kit.max.X - 2, 348, 0, 120, -4, 0, { { -kw[3], kw[2], -kw[1], kw[4] } }, L.putty)
		window(s, -kw[3], kw[2], -kw[1], kw[4], 4, 3, 4, 11)
		-- dark tongue-and-groove under the window
		s:span(64, 0, 0, 344, 33, 1, L.bottle)
		for i = 0, 22 do
			s:span(67 + i * 12.4, 6, 1, 67.8 + i * 12.4, 31, 1.5, Kit.shade(L.bottle, 1.25), { shadow = false })
		end
		s:span(64, 0, 1, 344, 6, 2.2, L.bottle)
		s:span(64, 31, 1, 344, 33, 2, L.bottle)
		local e = g:at(Kit.wallFrame(v3(-64, 0, 0), OUT.east))
		local holes = openingHoles("Kitchen", function(p)
			return p.Z
		end)
		e:wall(-104, 104, 0, 120, -2, 0, holes, L.putty)
		casing(e, holes[1], L.sage, 5, false)
		casing(e, holes[2], L.sage, 4, true)
		ductTrim(e, holes[3])
		skirting(e, -100, 100, { { holes[1][1] - 5, holes[1][3] + 5 } }, L.bottle)
		-- who is how tall, in pencil on the door frame. The low one is the cat.
		local chart = e:group("HeightChart", v3(holes[1][3] + 1, 0, 1.3)):fine()
		local pencil: Look = { c = rgb(206, 200, 180), m = M.SmoothPlastic }
		for i, m in { { 11, 1.2 }, { 31, 2.2 }, { 36.4, 1.8 }, { 38.8, 2.4 }, { 45, 2 } } do
			chart:span(0, m[1], 0, m[2], m[1] + 0.22, 0.1, pencil, { shadow = false })
			chart:box(
				v3(1 + i % 2 * 0.5, 0.2, 0.1),
				CFrame.new(1.2, m[1] + 1, 0.05) * CFrame.Angles(0, 0, 0.12 - i % 3 * 0.1),
				if i == 4 then L.red else pencil,
				{ shadow = false }
			)
		end
		for _, side in { { n, -344, -64 }, { w, -100, 100 }, { s, 64, 344 }, { e, -100, -62 }, { e, -36, 100 } } do
			cornice(side[1] :: Kit, side[2] :: number, side[3] :: number, 120, L.cream)
		end
	end

	-- HALLWAY ------------------------------------------------------------------------------------
	do
		local g = root:group("HallShell")
		local stone: Look = { c = rgb(224, 212, 186), m = M.Limestone, r = 0.05 }
		g:span(-60, -0.4, -150, 64, 0, 150, Kit.shade(stone, 0.7), { q = true })
		for i = 0, 5 do
			for j = 0, 14 do
				g:span(
					-60 + i * 20 + 0.2,
					0,
					-150 + j * 20 + 0.2,
					-40 + i * 20 - 0.2,
					0.1,
					-130 + j * 20 - 0.2,
					Kit.shade(stone, 0.94 + ((i * 5 + j * 3) % 4) * 0.035),
					{ shadow = false }
				)
				if i > 0 and j > 0 and math.abs(i - 3) >= 1 then
					g:box(
						v3(5.4, 0.2, 5.4),
						CFrame.new(-60 + i * 20, 0.06, -150 + j * 20) * CFrame.Angles(0, math.pi / 4, 0),
						L.marbleBlack,
						{ shadow = false }
					)
				end
			end
		end
		-- ceiling, with the stairwell going up through it
		g:span(-64, 120, -154, 30, 124, 154, L.ceiling, { q = true, name = "Ceiling" })
		g:span(30, 120, -154, 64, 124, 58, L.ceiling, { q = true, name = "Ceiling" })
		g:span(30, 120, 98, 64, 124, 154, L.ceiling, { q = true, name = "Ceiling" })
		g:span(
			30,
			120,
			58,
			60,
			121,
			98,
			{ c = rgb(20, 20, 20), m = M.SmoothPlastic, t = 1 },
			{ q = true, name = "StairwellStop", shadow = false }
		)
		g:span(28, 124, 56, 30, 160, 100, L.ochre)
		g:span(60, 124, 56, 62, 160, 100, L.ochre)
		g:span(28, 124, 56, 62, 160, 58, L.ochre)
		g:span(28, 124, 98, 62, 160, 100, L.ochre)
		g:span(28, 160, 56, 62, 162, 100, L.ceiling)

		local wainscot = L.white
		local west = g:at(Kit.wallFrame(v3(-60, 0, 0), OUT.west))
		-- every opening touches the hall: keep the ones on this side
		local function side(sign: number): { { number } }
			local out: { { number } } = {}
			for _, h in
				openingHoles("Hallway", function(p)
					return if p.X * sign > 0 then p.Z * sign else 1000
				end)
			do
				if h[1] < 900 then
					table.insert(out, h)
				end
			end
			return out
		end
		local wh, eh = side(-1), side(1)
		west:wall(-154, 154, 0, 120, -2, 0, wh, L.ochre)
		casing(west, wh[1], L.white, 5, false)
		casing(west, wh[2], L.white, 4, true)
		local east = g:at(Kit.wallFrame(v3(60, 0, 0), OUT.east))
		east:wall(-154, 154, 0, 120, -2, 0, eh, L.ochre)
		casing(east, eh[1], L.white, 6, false)
		casing(east, eh[2], L.white, 4, true)
		-- the arch: corner brackets round off the top
		for _, s in { -1, 1 } do
			for i = 0, 5 do
				local r = 14
				local cx, cy = s * (34 - r), 92 - r
				local function rim(a: number): (number, number)
					return cx + s * r * math.sin(math.rad(a)), cy + r * math.cos(math.rad(a))
				end
				local z0, y0 = rim(i * 15)
				local z1, y1 = rim(i * 15 + 15)
				if y0 < 91.9 then
					g:span(60, y0, z0, 64, 92, z1, L.white, { shadow = false })
				end
				local turn = if s < 0 then CFrame.Angles(math.pi, 0, 0) else CFrame.Angles(0, 0, math.pi) -- hangs from above, thick end outside
				g:wedge(v3(4, y0 - y1, math.abs(z1 - z0)), CFrame.new(62, (y0 + y1) / 2, (z0 + z1) / 2) * turn, L.white, { shadow = false })
			end
		end
		local north = g:at(Kit.wallFrame(v3(0, 0, -150), OUT.north))
		north:wall(-64, 64, 0, 120, -4, 0, { { -23, 0, 23, 108 } }, L.ochre)
		local south = g:at(Kit.wallFrame(v3(0, 0, 150), OUT.south))
		local lw = Shell.LandingWindow
		south:wall(-64, 64, 0, 120, -4, 0, { { -lw[3], lw[2], -lw[1], lw[4] } }, L.ochre)

		-- wall panelling: raised frames under a dado rail
		local function panels(k2: Kit, x0: number, x1: number, gaps: { { number } })
			run(k2, x0, x1, gaps, function(a, b)
				k2:span(a, 0, 0, b, 33, 0.6, wainscot, { shadow = false })
				k2:span(a, 33, 0, b, 34.4, 2, wainscot, { shadow = false })
				k2:span(a, 32, 0, b, 33, 1.2, wainscot, { shadow = false })
				local n2 = math.max(1, math.round((b - a) / 19))
				local w2 = (b - a) / n2
				if w2 > 9 then
					for i = 0, n2 - 1 do
						local l, r = a + i * w2 + 2.6, a + (i + 1) * w2 - 2.6
						k2:span(l, 9.4, 0.6, r, 10.4, 1.2, wainscot, { shadow = false })
						k2:span(l, 27.6, 0.6, r, 28.6, 1.2, wainscot, { shadow = false })
						k2:span(l, 10.4, 0.6, l + 1, 27.6, 1.2, wainscot, { shadow = false })
						k2:span(r - 1, 10.4, 0.6, r, 27.6, 1.2, wainscot, { shadow = false })
					end
				end
			end)
			skirting(k2, x0, x1, gaps, wainscot)
		end
		panels(west, -150, 150, { { -150, -62 }, { wh[1][1] - 5, wh[1][3] + 5 } })
		panels(east, -150, 150, { { eh[1][1] - 6, eh[1][3] + 6 } })
		panels(north, -60, 60, { { -28, 28 } })
		panels(south, -60, 60, {})
		-- scuffs where boots, scooters and one tray went past, and a hand that had been in the jam
		local scuff: Look = { c = rgb(150, 138, 120), m = M.SmoothPlastic }
		for _, s in
			{
				{ west, 1, 13.6, 4.6, 0.06 },
				{ west, 4.4, 14.9, 2.6, 0.02 },
				{ west, 14, 21.8, 1.8, -0.5 },
				{ west, -8, 7.6, 3.6, 0.1 },
				{ east, -50, 15.2, 5.6, -0.05 },
				{ east, -63, 13.4, 2.4, 0.2 },
				{ east, 45, 18.6, 3.2, 0.12 },
				{ east, 49, 7.8, 2.2, -0.2 },
			} :: { { any } }
		do
			local wallK: Kit = s[1]
			wallK:box(v3(s[4], 0.32, 0.08), CFrame.new(s[2], s[3], 0.64) * CFrame.Angles(0, 0, s[5]), scuff, { shadow = false })
		end
		local hand = east:group("JamHand", CFrame.new(-47, 23.4, 0.62) * CFrame.Angles(0, 0, -0.3)):fine()
		local jam: Look = { c = rgb(172, 52, 62), m = M.SmoothPlastic }
		hand:egg(v3(1.7, 1.8, 0.16), Vector3.zero, jam, { shadow = false })
		for i = 0, 3 do
			hand:egg(v3(0.5, 1.3, 0.14), CFrame.Angles(0, 0, 0.55 - i * 0.34) * CFrame.new(0, 1.5, 0), jam, { shadow = false })
		end
		cornice(west, -150, 150, 120, L.white)
		cornice(east, -150, 58, 120, L.white)
		cornice(east, 98, 150, 120, L.white)
		cornice(north, -60, 60, 120, L.white)
		cornice(south, -60, 60, 120, L.white)

		-- stained-glass window over the landing
		local sg = south:group("StainedGlass")
		local x0, y0, x1, y1 = -lw[3], lw[2], -lw[1], lw[4]
		sg:span(x0, y0, -2.6, x1, y1, -2.2, L.glass, { q = true, shadow = false, name = "Glass" })
		local lead = L.iron
		local tones = { rgb(214, 172, 74), rgb(92, 146, 126), rgb(178, 74, 58), rgb(98, 136, 172) }
		local cw, ch = (x1 - x0) / 6, (y1 - y0) / 6
		for i = 0, 5 do
			for j = 0, 5 do
				local edge = i == 0 or i == 5 or j == 0 or j == 5
				local cx, cy = x0 + (i + 0.5) * cw, y0 + (j + 0.5) * ch
				if edge then
					sg:box(v3(cw, ch, 0.3), v3(cx, cy, -1.9), { c = tones[(i + j) % 4 + 1], m = M.Glass, t = 0.35 }, { shadow = false })
				elseif (i + j) % 2 == 0 then
					sg:box(
						v3(cw * 0.5, ch * 0.5, 0.3),
						CFrame.new(cx, cy, -1.9) * CFrame.Angles(0, 0, math.pi / 4),
						{ c = tones[(i * 2 + j) % 4 + 1], m = M.Glass, t = 0.3 },
						{ shadow = false }
					)
				end
			end
		end
		for i = 0, 6 do
			local t = if i == 0 or i == 6 then 1.3 elseif i % 2 == 0 then 0.7 else 0.35
			sg:span(x0 + i * cw - t, y0, -3, x0 + i * cw + t, y1, -1.2, lead, { shadow = false })
			sg:span(x0, y0 + i * ch - t, -3, x1, y0 + i * ch + t, -1.2, lead, { shadow = false })
		end
		sg:span(x0 - 4, y0, 0, x0, y1, 1.4, L.white)
		sg:span(x1, y0, 0, x1 + 4, y1, 1.4, L.white)
		sg:span(x0 - 5, y1, 0, x1 + 5, y1 + 3.6, 1.8, L.white)
		sg:span(x0 - 6, y0 - 2, -2, x1 + 6, y0, 4, L.white)

		-- the air duct
		local d = Layout.Duct
		local du = root:group("AirDuct")
		local a, b, dm, dx = d.min, d.max, d.dropMin, d.dropMax
		du:span(a.X, a.Y - 1, a.Z - 1, dm.X, a.Y, b.Z + 1, L.ductCopper, { q = true })
		du:span(dx.X, a.Y - 1, a.Z - 1, b.X, a.Y, b.Z + 1, L.ductCopper, { q = true })
		du:span(a.X, b.Y, a.Z - 1, b.X, b.Y + 1, b.Z + 1, L.ductCopper, { q = true })
		du:span(a.X, a.Y, a.Z - 1, b.X, b.Y, a.Z, L.ductCopper, { q = true })
		du:span(a.X, a.Y, b.Z, b.X, b.Y, b.Z + 1, L.ductCopper, { q = true })
		-- sheet copper: a folded seam every 12 studs, a rivet here and there, brass only at the ends
		local fold = Kit.shade(L.ductCopper, 0.72)
		for i = 0, 11 do
			local x = -59 + i * 118 / 11
			local ends = i == 0 or i == 11
			local look, w = if ends then L.brass else fold, if ends then 0.9 else 0.35
			if x < dm.X or x > dx.X then
				du:span(x - w, a.Y - 1.7, a.Z - 1.6, x + w, a.Y - 1, b.Z + 1.6, look, { shadow = false })
			end
			for _, z in { a.Z - 1.6, b.Z + 1 } do
				du:span(x - w, a.Y - 1.7, z, x + w, b.Y + 1.4, z + 0.6, look, { shadow = false })
			end
			if i % 2 == 1 then
				du:ball(v3(x + 1.6, a.Y + 1.4, b.Z + 1), 0.4, L.copper)
				du:ball(v3(x + 1.6, b.Y - 1.6, b.Z + 1), 0.4, L.copper)
			end
		end
		-- its long life: a patch, a hatch, a green stain below every leak, and an arrow for the sweep
		local face = du:at(CFrame.new(0, 0, b.Z + 1)) -- the side you see from the stairs
		face:box(
			v3(8.6, 7, 0.4),
			CFrame.new(-29.4, 107, 0.1) * CFrame.Angles(0.03, 0.02, 0.09),
			Kit.shade(L.duct, 0.86),
			{ shadow = false }
		)
		for _, c in { { -33, 104.4 }, { -26, 103.8 }, { -32.6, 110.2 }, { -25.6, 109.6 } } do
			face:ball(v3(c[1], c[2], 0.4), 0.35, L.iron)
		end
		face:egg(v3(10.4, 13, 0.9), v3(39, 105.6, 0.1), Kit.shade(L.ductCopper, 1.14), { shadow = false })
		face:hoop(CFrame.new(39, 105.6, 0.5), 2.2, 0.5, 8, L.brass)
		local green: Look = { c = rgb(104, 142, 122), m = M.SmoothPlastic, t = 0.35 }
		for _, s in { { -52, 97.4, 5, 5 }, { -50.4, 100.4, 2, 9 }, { 17.4, 97, 4, 4.4 }, { 27.4, 98, 1.4, 7 }, { 50.6, 98, 3, 7 } } do
			face:egg(v3(s[3], s[4], 0.24), v3(s[1], s[2], 0.02), green, { shadow = false })
		end
		local stencil: Look = { c = rgb(226, 206, 160), m = M.SmoothPlastic }
		face:span(-10, 106.6, 0, 6, 108, 0.1, stencil, { shadow = false })
		for _, s in { -1, 1 } do
			face:box(v3(6, 1.4, 0.12), CFrame.new(5, 107.3 + s * 1.7, 0.05) * CFrame.Angles(0, 0, -s * 0.72), stencil, { shadow = false })
		end
		-- brass ribs and little lamps inside, so it reads as a way through
		for _, x in { -48, -32, 32, 48 } do
			du:span(x - 0.7, a.Y, a.Z, x + 0.7, a.Y + 0.4, b.Z, L.brass, { shadow = false })
			du:span(x - 0.7, b.Y - 0.6, a.Z, x + 0.7, b.Y, b.Z, L.brass, { shadow = false })
			du:span(x - 0.7, a.Y, a.Z, x + 0.7, b.Y, a.Z + 0.6, L.brass, { shadow = false })
			du:span(x - 0.7, a.Y, b.Z - 0.6, x + 0.7, b.Y, b.Z, L.brass, { shadow = false })
		end
		for _, x in { -40, 40 } do
			du:lamp(du:ball(v3(x, b.Y - 0.8, -49), 1.1, L.bulb), 40, 1)
		end
		-- lip and hanging panel at the missing floor piece
		for _, x in { dm.X - 0.6, dx.X } do
			du:span(x, a.Y - 2, a.Z - 1, x + 0.6, a.Y - 1, b.Z + 1, L.brass)
		end
		du:box(v3(0.6, 20, 21), CFrame.new(dx.X + 3, a.Y - 11, -49) * CFrame.Angles(0, 0, math.rad(12)), L.ductCopper)
	end

	-- LIVING ROOM ----------------------------------------------------------------------------------
	do
		local g = root:group("LivingShell")
		g:span(living.min.X, -0.4, living.min.Z, living.max.X, 0, living.max.Z, Kit.shade(L.oakDark, 0.8), { q = true })
		local rng = k.rng
		for j = 0, 19 do
			local x = 64
			local z = -120 + j * 12
			while x < 384 do
				local len = math.min(rng:NextNumber(60, 130), 384 - x)
				if 384 - x - len < 20 then
					len = 384 - x
				end
				g:span(x + 0.1, 0, z + 0.1, x + len - 0.1, 0.1, z + 11.9, Kit.shade(L.oak, rng:NextNumber(0.74, 0.98)), { shadow = false })
				x += len
			end
		end
		g:span(62, 120, -124, 388, 124, 124, L.ceiling, { q = true, name = "Ceiling" })
		-- plaster panels on the ceiling
		for _, p in { { 74, -110, 374, 110 }, { 84, -100, 364, 100 } } do
			local t = 1.4
			g:span(p[1], 119, p[2], p[3], 120, p[2] + t, L.white, { shadow = false })
			g:span(p[1], 119, p[4] - t, p[3], 120, p[4], L.white, { shadow = false })
			g:span(p[1], 119, p[2], p[1] + t, 120, p[4], L.white, { shadow = false })
			g:span(p[3] - t, 119, p[2], p[3], 120, p[4], L.white, { shadow = false })
		end
		-- shallow coffers
		for _, x in { 171, 277 } do
			g:span(x - 3, 118.2, -100, x + 3, 120, 100, L.white)
			g:span(x - 1.6, 117.8, -100, x + 1.6, 118.2, 100, L.white, { shadow = false })
		end
		for _, z in { -52, 52 } do
			g:span(84, 118.3, z - 3, 364, 120, z + 3, L.white)
			g:span(84, 117.9, z - 1.6, 364, 118.3, z + 1.6, L.white, { shadow = false })
		end
		local n = g:at(Kit.wallFrame(v3(0, 0, -120), OUT.north))
		n:wall(62, 388, 0, 120, -4, 0, {}, L.forest)
		local e = g:at(Kit.wallFrame(v3(384, 0, 0), OUT.east))
		e:wall(-124, 124, 0, 120, -4, 0, {}, L.forest)
		local s = g:at(Kit.wallFrame(v3(0, 0, 120), OUT.south))
		local holes = {}
		for _, w in Shell.LivingWindows do
			table.insert(holes, { -w[3], w[2], -w[1], w[4] })
		end
		s:wall(-388, -62, 0, 120, -4, 0, holes, L.forest)
		for _, h in holes do
			window(s, h[1], h[2], h[3], h[4], 2, 3, 4, 2.4)
		end
		local w = g:at(Kit.wallFrame(v3(64, 0, 0), OUT.west))
		local wh = openingHoles("Living", function(p)
			return -p.Z
		end)
		w:wall(-124, 124, 0, 120, -2, 0, wh, L.forest)
		casing(w, wh[1], L.white, 6, false)
		casing(w, wh[2], L.white, 4, true)
		ductTrim(w, wh[3])
		-- panelling to dado height in deeper green
		local function dado(k2: Kit, a: number, b: number, gaps: { { number } })
			run(k2, a, b, gaps, function(x0, x1)
				k2:span(x0, 6, 0, x1, 34, 0.5, L.forestTrim, { shadow = false })
				k2:span(x0, 34, 0, x1, 35.4, 1.8, L.forestTrim, { shadow = false })
				local n2 = math.max(1, math.round((x1 - x0) / 24))
				local w2 = (x1 - x0) / n2
				for i = 0, n2 - 1 do
					local l, r = x0 + i * w2 + 3, x0 + (i + 1) * w2 - 3
					k2:span(l, 10, 0.5, r, 30, 0.9, Kit.shade(L.forestTrim, 1.18), { shadow = false })
					k2:span(l + 1.4, 11.4, 0.9, r - 1.4, 28.6, 1, L.forestTrim, { shadow = false })
				end
			end)
			skirting(k2, a, b, gaps, L.forestTrim)
		end
		dado(n, 154, 294, {})
		dado(e, -120, 120, { { -40, 40 }, { -120, -104 } })
		dado(w, -120, 120, { { wh[1][1] - 6, wh[1][3] + 6 } })
		dado(s, -384, -64, { { -350, -116 } })
		for _, side in { { n, 64, 384 }, { s, -384, -64 }, { e, -120, -40 }, { e, 40, 120 }, { w, -120, 38 }, { w, 60, 120 } } do
			cornice(side[1] :: Kit, side[2] :: number, side[3] :: number, 120, L.white)
		end
	end
end

return Shell
