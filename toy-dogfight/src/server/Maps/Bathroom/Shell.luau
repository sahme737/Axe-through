--!strict
-- Floors, water, walls, windows and ceilings of the three rooms.
local Server = script.Parent.Parent.Parent
local Map = require(game:GetService("ReplicatedStorage").Shared.Maps.Bathroom)
local Kit = require(Server.House.Kit)
local P = require(script.Parent.Pieces)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local M = Enum.Material
local L, C = P.L, P.C
local FINE, HULL = P.FINE, P.HULL
local WATER = Map.Water
local paintBlack: Look = Kit.paint(L.black, rgb(72, 78, 78))

local Shell = {}

-- { middle x, half width, sill, spring }. The three arched windows of the bathroom.
Shell.Windows = { { -105, 44, 40, 92 }, { 5, 44, 40, 92 }, { 115, 44, 40, 92 } }
Shell.Roof = { -125, 15, -25, 105 } -- roof light over the bath: x0, z0, x1, z1

-- What is left of a wall strip when the holes { x0, y0, x1, y1 } are taken out.
local function free(x0: number, x1: number, y0: number, y1: number, holes: { { number } }): { { number } }
	local cuts = { x0, x1 }
	for _, h in holes do
		if h[2] < y1 and h[4] > y0 then
			for _, x in { h[1], h[3] } do
				if x > x0 and x < x1 then
					table.insert(cuts, x)
				end
			end
		end
	end
	table.sort(cuts)
	local out: { { number } } = {}
	local start, last = x0, ""
	local lastRows: { { number } } = {}
	local function flush(to: number)
		for _, r in lastRows do
			if to - start > 1 and r[2] - r[1] > 1 then
				table.insert(out, { start, to, r[1], r[2] })
			end
		end
	end
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		if b - a < 0.01 then
			continue
		end
		local rows: { { number } } = {}
		local y = y0
		local over: { { number } } = {}
		for _, h in holes do
			if h[1] < (a + b) / 2 and h[3] > (a + b) / 2 and h[2] < y1 and h[4] > y0 then
				table.insert(over, h)
			end
		end
		table.sort(over, function(p: { number }, q: { number })
			return p[2] < q[2]
		end)
		for _, h in over do
			if h[2] > y then
				table.insert(rows, { y, h[2] })
			end
			y = math.max(y, h[4])
		end
		if y < y1 then
			table.insert(rows, { y, y1 })
		end
		local key = ""
		for _, r in rows do
			key ..= r[1] .. ":" .. r[2] .. ";"
		end
		if key ~= last then
			flush(a)
			start, last, lastRows = a, key, rows
		end
	end
	flush(x1)
	return out
end
Shell.free = free

-- Tiles to y = 84, a wave border, a rail. `k` is a wall frame.
local function dress(k: Kit, x0: number, x1: number, holes: { { number } })
	for _, r in free(x0, x1, 0, WATER, holes) do
		k:span(r[1], r[3], 0, r[2], r[4], 0.5, C.seaDeep, FINE)
	end
	for _, r in free(x0, x1, WATER, 84, holes) do
		P.tiles(k, r[1], r[2], r[3], r[4], 12.8, 10.7, C.sea, Kit.shade(C.sea, 0.72), 0.13)
	end
	for _, r in free(x0, x1, WATER - 3, WATER + 1.6, holes) do -- the tide mark
		k:span(r[1], r[3], 0.4, r[2], r[4], 0.8, C.seaDark, FINE)
	end
	for _, r in free(x0, x1, 84, 96, holes) do
		k:span(r[1], r[3], 0, r[2], r[4], 0.6, C.navy, FINE)
		if r[3] == 84 then
			k:span(r[1], 83, 0, r[2], 84.6, 1.5, C.trim, FINE)
		end
		if r[4] == 96 then
			k:span(r[1], 95.4, 0, r[2], 97.4, 2.2, C.trim, FINE)
			k:span(r[1], 97.4, 0, r[2], 98.4, 1.2, C.trim, FINE)
		end
		if r[4] - r[3] > 11 then -- a brass line and lozenges
			local n = math.max(1, math.floor((r[2] - r[1]) / 17))
			local w = (r[2] - r[1]) / n
			for i = 0, n - 1 do
				local x, s = r[1] + (i + 0.5) * w, if i % 3 == 2 then 0.75 else 1
				k:box(v3(4 * s, 4 * s, 0.5), CFrame.new(x, 90, 0.7) * CFrame.Angles(0, 0, math.pi / 4), C.brassDark, FINE)
				k:span(x - w / 2, 86, 0.5, x + w / 2, 86.6, 0.9, C.brassDark, FINE)
			end
		end
	end
end

local function holesFor(room: string, wallX: number, along: number): { { number } }
	local list: { { number } } = {}
	for _, o in Map.Openings do
		if table.find(o.rooms, room) and math.abs(o.position.X - wallX) < 5 then
			local z = o.position.Z * along
			table.insert(list, { z - o.size.Z / 2, o.position.Y - o.size.Y / 2, z + o.size.Z / 2, o.position.Y + o.size.Y / 2 })
		end
	end
	return list
end

local function casing(k: Kit, h: { number }, look: Look, w: number, floor: number, head: boolean?)
	for _, s in { { h[1] - w, h[1] }, { h[3], h[3] + w } } do
		k:span(s[1], floor, 0, s[2], h[4], 1.8, look, { shadow = false })
		k:span(s[1] + w * 0.28, floor + 7, 1.8, s[2] - w * 0.28, h[4] - 3, 2.4, look, FINE)
		k:span(s[1] - 0.6, floor, 0, s[2] + 0.6, floor + 6, 2.8, look, FINE)
	end
	k:span(h[1] - w, h[4], 0, h[3] + w, h[4] + w, 2, look, { shadow = false })
	k:span(h[1] - w - 1.4, h[4] + w, 0, h[3] + w + 1.4, h[4] + w + 1.6, 3.6, look, FINE)
	if head then -- a shell over the door
		local cx, cy = (h[1] + h[3]) / 2, h[4] + w + 1.6
		for i = -3, 3 do
			k:egg(v3(3.4, 11 - math.abs(i) * 1.5, 1.6), CFrame.new(cx, cy, 1.2) * CFrame.Angles(0, 0, -i * 0.42) * CFrame.new(0, 4.6, 0), look, FINE)
		end
		k:ball(v3(cx, cy + 0.8, 1.8), 1.9, C.brass, FINE)
	end
end

-- A round window frame in a square hole; its corners are closed by blocks that sit inside the wall.
local function porthole(k: Kit, h: { number }, thick: number)
	local cx, cy, r = (h[1] + h[3]) / 2, (h[2] + h[4]) / 2, (h[3] - h[1]) / 2
	for i = 0, 3 do
		k:box(v3(17, 9, thick - 0.3), CFrame.new(cx, cy, -thick / 2) * CFrame.Angles(0, 0, rad(45 + i * 90)) * CFrame.new(0, r + 4.2, 0), C.trim, FINE)
	end
	for _, z in { 0.6, -thick - 0.6 } do
		k:hoop(CFrame.new(cx, cy, z), r + 2, 4.6, 20, C.brass, FINE)
		for i = 0, 9 do
			local a = i * math.pi / 5
			k:ball(v3(cx + math.cos(a) * (r + 2), cy + math.sin(a) * (r + 2), z + (if z > 0 then 2.2 else -2.2)), 0.8, C.brassDark, FINE)
		end
	end
end

-- Arched window, wall-local. The pane is one rectangle whose corners disappear in the wall.
local function arch(k: Kit, w: { number }, sillDepth: number)
	local cx, r, y0, y1 = -w[1], w[2], w[3], w[4]
	local g = k:group("ArchWindow", v3(cx, 0, 0))
	local black = paintBlack
	local low = y0 + (y1 - y0) * 0.36
	-- planes hit the whole of it; seen is only the lowest row: behind the frosted panes clear glass costs a screenful and shows nothing
	g:span(-r - 2, y0 - 1, -2.5, r + 2, y1 + r + 2, -2.1, { c = L.glass.c, m = L.glass.m, t = 1 }, { q = true, shadow = false, name = "Solid" })
	g:span(-r - 2, y0 - 1, -2.5, r + 2, low, -2.1, L.glass, { shadow = false, name = "Glass" })
	-- frosted panes with the dawn behind them; only the lowest row is clear
	for i, c in { rgb(226, 158, 92), rgb(232, 180, 118), rgb(222, 186, 138), rgb(196, 180, 154), rgb(166, 168, 160) } do -- gold low down, grey morning above
		local h = (y1 + r + 1 - low) / 5
		g:span(-r - 1, low + (i - 1) * h, -2.05, r + 1, low + i * h, -1.95, { c = c, m = M.Neon, t = 0.4 }, { shadow = false, name = "Frost" })
	end
	-- frame
	g:span(-r, y0, -4, -r + 2.4, y1, 0.4, black)
	g:span(r - 2.4, y0, -4, r, y1, 0.4, black)
	g:span(-r, y0, -4, r, y0 + 2.6, 0.4, black)
	g:hoop(CFrame.new(0, y1, -1.8), r - 1, 2.8, 12, black, nil, -90, 90)
	g:span(-r, y1 - 1.2, -3.6, r, y1 + 1.2, 0.2, black)
	for _, x in { -r / 3, r / 3 } do
		g:span(x - 1, y0, -3.6, x + 1, y1, 0.2, black)
	end
	for _, x in { -r * 0.66, 0, r * 0.66 } do
		g:span(x - 0.4, y0, -3, x + 0.4, y1, -1.2, black, FINE)
	end
	for _, y in { y0 + (y1 - y0) * 0.36, y0 + (y1 - y0) * 0.69 } do
		g:span(-r, y - 0.4, -3, r, y + 0.4, -1.2, black, FINE)
	end
	g:hoop(CFrame.new(0, y1, -2), r * 0.42, 1.2, 8, black, FINE, -90, 90)
	for i = 1, 5 do
		local a = rad(i * 30)
		g:bar(v3(math.cos(a), math.sin(a), 0) * r * 0.42 + v3(0, y1, -2), v3(math.cos(a), math.sin(a), 0) * (r - 1) + v3(0, y1, -2), 0.9, 1.4, black, FINE)
	end
	-- a rising sun of coloured glass in the fan light
	local sun: { Look } = {
		{ c = rgb(214, 140, 62), m = M.SmoothPlastic, t = 0.35 },
		{ c = rgb(150, 70, 46), m = M.SmoothPlastic, t = 0.4 },
	}
	for i = 1, 3 do
		local a = rad(i * 60 - 30)
		g:box(v3(r * 0.36, r * 0.32, 0.3), CFrame.new(0, y1, -3) * CFrame.Angles(0, 0, a - math.pi / 2) * CFrame.new(0, r * 0.19, 0), sun[i % 2 + 1], FINE)
	end
	-- casing and sill
	local trim = C.trim
	g:span(-r - 4.6, y0 - 2, 0, -r, y1, 1.6, trim, { shadow = false })
	g:span(r, y0 - 2, 0, r + 4.6, y1, 1.6, trim, { shadow = false })
	g:hoop(CFrame.new(0, y1, 0.2), r + 2.2, 5, 16, trim, FINE, -90, 90)
	g:box(v3(7, 9, 4), CFrame.new(0, y1 + r + 3, 1.6), trim, FINE)
	g:span(-r - 9, y0 - 2, -2, r + 9, y0, sillDepth, L.marble, { q = true, shadow = false })
	g:span(-r - 7, y0 - 3.4, 0, r + 7, y0 - 2, sillDepth - 2, trim, FINE)
end

local function windowWall(k: Kit, x0: number, x1: number, top: number)
	local low: { { number } } = {}
	for _, w in Shell.Windows do
		table.insert(low, { -w[1] - w[2], w[3], -w[1] + w[2], w[4] })
	end
	local spring, r = Shell.Windows[1][4], Shell.Windows[1][2]
	k:wall(x0, x1, 0, spring, -4, 0, low, C.apricot)
	local x = x0
	for i = #Shell.Windows, 1, -1 do
		local cx = -Shell.Windows[i][1]
		k:span(x, spring, -4, cx - r, spring + r, 0, C.apricot, { q = true })
		x = cx + r
		-- the arch in steps; the moulding hides them
		local n = 16
		for s = 0, n - 1 do
			local a, b = -r + s * 2 * r / n, -r + (s + 1) * 2 * r / n
			local inner = math.min(math.abs(a), math.abs(b))
			local y = math.sqrt(math.max(r * r - inner * inner, 0))
			if r - y > 0.05 then
				k:span(cx + a, spring + y, -4, cx + b, spring + r, 0, C.apricot, { q = true, shadow = false })
			end
		end
	end
	k:span(x, spring, -4, x1, spring + r, 0, C.apricot, { q = true })
	k:span(x0, spring + r, -4, x1, top, 0, C.apricot, { q = true })
end

-- A compass rose in the marble floor, seen through the water.
local function compass(k: Kit, x: number, z: number, r: number)
	local g = k:group("CompassMosaic", CFrame.new(x, 0.1, z) * CFrame.Angles(0, 0.35, 0))
	g:cyl(Vector3.zero, r, 0.1, C.sand, FINE)
	for _, w in { { r, 1.8 }, { r * 0.72, 0.8 } } do
		g:hoop(CFrame.new(0, 0.16, 0) * CFrame.Angles(math.pi / 2, 0, 0), w[1], w[2], 28, C.navy, FINE)
	end
	for i = 0, 7 do
		local long = if i % 2 == 0 then r * 0.94 else r * 0.62
		for _, s in { -1, 1 } do -- each point half dark, half light
			local cf = CFrame.new(0, 0.2 + (if i % 2 == 0 then 0.1 else 0), 0) * CFrame.Angles(0, i * math.pi / 4, 0)
			for j = 0, 3 do
				local w = (4 - j) * r * 0.035
				g:box(v3(w, 0.12, long / 4 + 0.1), cf * CFrame.new(s * w / 2, 0, -(j + 0.5) * long / 4), if s > 0 then C.navy else C.coral, FINE)
			end
		end
	end
	g:cyl(v3(0, 0.3, 0), r * 0.12, 0.2, C.brass, FINE)
end

local function bathroom(root: Kit)
	local k = root:group("BathroomShell")
	-- floor: cream slabs with navy lozenges
	k:span(-204, -4, -169, 354, 0, 169, C.floor, { q = true, shadow = false, name = "Ground" })
	for i = 1, 15 do
		local x = -200 + i * 25.6
		k:span(x - 0.35, 0, -165, x + 0.35, 0.06, 165, C.floorLine, FINE)
	end
	for j = 1, 12 do
		local z = -165 + j * 25.4
		k:span(-200, 0, z - 0.35, 210, 0.06, z + 0.35, C.floorLine, FINE)
	end
	for i = 1, 15 do
		for j = 1, 12 do
			local x, z = -200 + i * 25.6, -165 + j * 25.4
			local hidden = x > -40 and x < 144 and z > -4 and z < 84
			if not hidden and (Vector2.new(x - 34, z + 78)).Magnitude > 42 then
				k:box(v3(6, 0.2, 6), CFrame.new(x, 0.05, z) * CFrame.Angles(0, math.pi / 4, 0), if (i * 5 + j * 3) % 11 == 0 then C.coralDark else C.navy, FINE)
			end
		end
	end
	compass(k, 34, -78, 40)

	-- walls. South (windows): local x = -x. West: local x = -z. East: local x = z. North: local x = x.
	local s = k:at(Kit.wallFrame(v3(0, 0, 165), -Vector3.zAxis))
	windowWall(s, -214, 204, 160)
	local wh: { { number } } = {}
	for _, w in Shell.Windows do
		table.insert(wh, { -w[1] - w[2] - 4.6, w[3] - 3.4, -w[1] + w[2] + 4.6, 200 })
	end
	dress(s, -210, 200, wh)
	for _, w in Shell.Windows do
		arch(s, w, 13)
	end
	local n = k:at(Kit.wallFrame(v3(0, 0, -165), Vector3.zAxis))
	n:wall(-204, 354, 0, 160, -4, 0, {}, C.apricot)
	dress(n, -200, 210, {})
	local west = k:at(Kit.wallFrame(v3(-200, 0, 0), Vector3.xAxis))
	local wo = holesFor("Bathroom", -202, -1)
	west:wall(-169, 169, 0, 160, -4, 0, wo, C.apricot)
	dress(west, -165, 165, wo)
	casing(west, wo[1], C.trim, 6, WATER, false)
	porthole(west, wo[2], 4)
	casing(west, wo[3], C.trim, 4, wo[3][2] - 4, false)
	local e = k:at(Kit.wallFrame(v3(210, 0, 0), -Vector3.xAxis))
	local eo = holesFor("Bathroom", 212, 1)
	e:wall(-169, 169, 0, 160, -4, 0, eo, C.apricot)
	dress(e, -165, 165, eo)
	casing(e, eo[1], C.trim, 6, 0, true)
	-- the hole behind the waterfall was never on any plan: broken tiles, bare bricks
	local hole = eo[2]
	for i = 0, 21 do
		local t = i / 22 * 4
		local side, f = math.floor(t), t % 1
		local w, h = hole[3] - hole[1], hole[4] - hole[2]
		local x = if side == 0 then hole[1] + f * w elseif side == 1 then hole[3] elseif side == 2 then hole[3] - f * w else hole[1]
		local y = if side == 0 then hole[2] elseif side == 1 then hole[2] + f * h elseif side == 2 then hole[4] else hole[4] - f * h
		local brick = i % 3 ~= 0
		e:box(
			v3(8, 4.2, if brick then 5.2 else 1.6),
			CFrame.new(x, y, if brick then -2 else 0.8) * CFrame.Angles(0, 0, if brick then k.rng:NextNumber(-0.12, 0.12) else k.rng:NextNumber(-0.7, 0.7)),
			if brick then Kit.shade(L.brick, k.rng:NextNumber(0.85, 1.2)) else C.sea,
			FINE
		)
	end
	-- the louvre: a brass frame, its slats folded up under the top
	local lo = eo[3]
	casing(e, lo, C.brass, 2.6, lo[2] - 2.6, false)
	e:span(lo[1] - 2.6, lo[2] - 2.6, 0, lo[3] + 2.6, lo[2], 2, C.brass, FINE)
	for i = 0, 3 do
		e:box(v3(41, 0.5, 5), CFrame.new((lo[1] + lo[3]) / 2, lo[4] - 0.6 - i * 0.8, -2), C.brassDark, FINE)
	end

	-- a few painted fish among the tiles. One of them has had enough and swims the other way
	local fish = {
		{ n, -178, 45 },
		{ n, -152, 66 },
		{ n, 92, 66 },
		{ n, 143, 34 },
		{ west, 24, 66 },
		{ west, 60, 45 },
		{ west, 78, 34 },
		{ west, -156, 45 },
		{ e, 4, 45 },
		{ e, 30, 66 },
		{ e, 55, 34 },
		{ e, 80, 56 },
		{ e, -86, 66 },
		{ s, -188, 56 },
		{ s, 62, 66 },
		{ s, 190, 45 },
	}
	local bodies, fins = { C.towelBlue, C.navy, C.towelBlue, C.seaDark }, { C.navy, C.towelBlue, C.seaDark, C.navy }
	for i, f in fish do
		local wall = f[1] :: any
		wall:span(f[2] :: number - 5.8, f[3] :: number - 4.8, 0.4, f[2] :: number + 5.8, f[3] :: number + 4.8, 0.95, C.porcelain, FINE)
		P.fish(wall, f[2] :: number, f[3] :: number, 1.1, 1.05, bodies[i % 4 + 1], fins[i % 4 + 1], i == 11)
	end

	-- ceiling: boards, ribs, a cove along both long walls, and the roof light over the harbour
	local rx0, rz0, rx1, rz1 = Shell.Roof[1], Shell.Roof[2], Shell.Roof[3], Shell.Roof[4]
	k:span(-204, 160, -169, rx0, 164, 169, C.ceiling, { q = true, name = "Ceiling" })
	k:span(rx1, 160, -169, 214, 164, 169, C.ceiling, { q = true, name = "Ceiling" })
	k:span(rx0, 160, -169, rx1, 164, rz0, C.ceiling, { q = true, name = "Ceiling" })
	k:span(rx0, 160, rz1, rx1, 164, 169, C.ceiling, { q = true, name = "Ceiling" })
	for _, z in { -1, 1 } do
		k:box(v3(410, 1.6, 27), CFrame.new(5, 151.4, z * 156.4) * CFrame.Angles(z * rad(45), 0, 0), Kit.shade(C.ceiling, 0.94), HULL)
		k:span(-200, 141, z * 163, 210, 143, z * 165, C.trim, FINE)
		k:span(-200, 158.6, z * 145, 210, 160, z * 148, C.trim, FINE)
	end
	for i, x in { -162, 14, 62, 118, 172 } do
		k:span(x - 2.4, 156.6, -146, x + 2.4, 160, 146, C.trim, FINE)
		for _, z in { -1, 1 } do
			k:box(v3(4.8, 3, 26), CFrame.new(x, 150.4, z * 155.4) * CFrame.Angles(z * rad(45), 0, 0), C.trim, FINE)
		end
		if i == 3 then
			k:cyl(v3(x, 154.6, -70), 9, 2, C.trim, FINE)
		end
	end
	-- plaster panels between the ribs, and the brown stain every old ceiling has
	for _, x in { -94, -38, 38, 90, 145, 191 } do
		local w = if x == 38 or x == 90 then 20 elseif x < 0 then 24 else 22
		local z0 = if x < 0 then -132 else -136
		local z1 = if x < 0 then 4 else 136
		for _, side in { -1, 1 } do
			k:span(x + side * w - 0.5, 159.3, z0, x + side * w + 0.5, 160, z1, C.trim, FINE)
			local z = if side < 0 then z0 else z1
			k:span(x - w, 159.3, z - 0.5, x + w, 160, z + 0.5, C.trim, FINE)
		end
	end
	for i, d in { { 12, 30, 15 }, { 22, 38, 10 }, { 6, 44, 9 }, { -150, -30, 13 } } do
		k:cyl(v3(d[1], 159.86 - i * 0.02, d[2]), d[3], 0.3, Kit.shade(C.ceiling, 0.9 - i % 2 * 0.05), FINE)
	end
	local rl = k:group("RoofLight")
	rl:span(rx0, 171, rz0, rx1, 171.4, rz1, L.glass, { q = true, shadow = false, name = "Glass" })
	for _, b in { { rx0 - 3, rz0 - 3, rx1 + 3, rz0 + 0.3 }, { rx0 - 3, rz1 - 0.3, rx1 + 3, rz1 + 3 }, { rx0 - 3, rz0, rx0 + 0.3, rz1 }, { rx1 - 0.3, rz0, rx1 + 3, rz1 } } do
		rl:span(b[1], 157, b[2], b[3], 174, b[4], C.trim, { q = true, shadow = false })
	end
	for i = 1, 3 do
		local x = rx0 + (rx1 - rx0) * i / 4
		rl:span(x - 1, 168.6, rz0, x + 1, 171, rz1, C.trim)
	end
	for i = 1, 3 do
		local z = rz0 + (rz1 - rz0) * i / 4
		rl:span(rx0, 169, z - 0.8, rx1, 171, z + 0.8, C.trim)
	end
end

local function water(root: Kit)
	local g = root:group("FloodWater")
	local main = g:span(-200, WATER - 0.4, -165, 210, WATER, 165, C.flood, { shadow = false, name = "Water" })
	g:span(209, WATER - 0.2, -66, 215, WATER + 0.1, -14, C.flood, { shadow = false, name = "Water" })
	g:span(214, WATER - 0.4, -165, 350, WATER, 140, C.flood, { shadow = false, name = "Water" })
	g:span(-200, WATER - 6, -169, 354, WATER - 0.2, 169, C.clear, { q = true, shadow = false, name = "WaterSolid" });
	(g.parent :: Model).PrimaryPart = main :: BasePart
	-- light playing on the bottom
	local net: Look = { c = rgb(250, 248, 226), m = M.SmoothPlastic }
	local rng = root.rng
	local b = root:group("Caustics"):fine()
	for _ = 1, 46 do
		local x, z = rng:NextNumber(-190, 200), rng:NextNumber(-116, 156)
		if x > -60 and x < 160 and z > -20 and z < 96 then
			continue
		end
		local r = rng:NextNumber(4, 9)
		b:hoop(CFrame.new(x, 0.3, z) * CFrame.Angles(math.pi / 2, 0, rng:NextNumber(0, 6)), r, 0.36, 5, net, FINE, 0, rng:NextNumber(110, 250))
	end
end

local function dressing(root: Kit)
	local k = root:group("DressingShell")
	k:span(-356, 0, -159, -201, 19.6, 154, L.oakDark, { q = true, shadow = false, name = "Step" })
	-- boards
	local board: Look = { c = rgb(112, 76, 50), m = M.Wood, r = 0.09 }
	for i = 0, 18 do
		local z0 = -155 + i * 16.05
		k:span(-352, 19.4, z0, -204, 20, z0 + 15.85, Kit.shade(board, 0.9 + (i * 7 % 5) * 0.05), { q = true, shadow = false })
		k:span(-352 + (i * 53 % 120) + 10, 20, z0, -352 + (i * 53 % 120) + 10.3, 20.05, z0 + 15.85, L.oakDark, FINE)
	end
	k:span(-206, 18, 10, -196, 20.8, 74, L.marble, { q = true, shadow = false }) -- the step down into the bath
	k:span(-200, 0, 12, -192, 12, 72, L.marble, FINE)
	k:span(-356, 135, -159, -204, 139, 154, L.ceiling, { q = true, name = "Ceiling" })
	local paper: Look = { c = rgb(66, 84, 78), m = M.Plaster }
	local stripe = Kit.shade(paper, 1.09)
	local panel = Kit.paint(L.walnut, rgb(96, 62, 42))
	local function side(w: Kit, x0: number, x1: number, holes: { { number } }, solid: boolean, inner: number?)
		if solid then -- `inner`: the end that meets the bathroom wall stops there
			w:wall(x0 - (if inner == -1 then 0 else 4), x1 + (if inner == 1 then 0 else 4), 0, 139, -4, 0, holes, paper)
		else
			for _, r in free(x0, x1, 20, 135, holes) do
				w:span(r[1], r[3], 0, r[2], r[4], 0.4, paper, FINE)
			end
		end
		local n = math.floor((x1 - x0) / 17)
		for i = 0, n do -- broad stripes in the paper
			local x = x0 + 5 + i * (x1 - x0) / (n + 1)
			for _, r in free(x, x + 7, 62, 126, holes) do
				if r[2] - r[1] > 6.9 then
					w:span(r[1], r[3], 0.3, r[2], r[4], 0.55, stripe, FINE)
				end
			end
		end
		for _, r in free(x0, x1, 20, 60, holes) do
			w:span(r[1], r[3], 0, r[2], r[4], 0.8, panel, FINE)
			w:span(r[1], 60, 0, r[2], 62.4, 2.4, panel, FINE)
			w:span(r[1], 20, 0, r[2], 26, 1.6, C.walnutDark, FINE)
			local m = math.max(1, math.round((r[2] - r[1]) / 24))
			local pw = (r[2] - r[1]) / m
			if r[4] - r[3] > 30 and pw > 12 then
				for i = 0, m - 1 do
					w:span(r[1] + i * pw + 3, 30, 0.7, r[1] + (i + 1) * pw - 3, 56, 1, Kit.shade(panel, 0.82), FINE)
					w:span(r[1] + i * pw + 5, 32, 0.9, r[1] + (i + 1) * pw - 5, 54, 1.7, Kit.shade(panel, 1.04 - i % 2 * 0.07), FINE)
				end
			end
		end
		for _, r in free(x0, x1, 126, 135, holes) do
			w:span(r[1], 126, 0, r[2], 127.4, 1.6, L.brass, FINE)
			w:span(r[1], 131, 0, r[2], 135, 4, C.trim, FINE)
			w:span(r[1], 128.6, 0, r[2], 131, 2, C.trim, FINE)
		end
	end
	local e = k:at(Kit.wallFrame(v3(-204, 0, 0), -Vector3.xAxis))
	local eo = holesFor("Dressing", -202, 1)
	side(e, -155, 150, eo, false)
	casing(e, eo[1], C.trim, 6, 20, true)
	side(k:at(Kit.wallFrame(v3(-352, 0, 0), Vector3.xAxis)), -150, 155, {}, true)
	side(k:at(Kit.wallFrame(v3(0, 0, -155), Vector3.zAxis)), -352, -204, {}, true, 1)
	-- south wall with one window
	local s = k:at(Kit.wallFrame(v3(0, 0, 150), -Vector3.zAxis))
	local win = { 250, 66, 312, 122 }
	side(s, 204, 352, { win }, true, -1)
	s:span(win[1], win[2], -2.5, win[3], win[4], -2.1, L.glass, { q = true, shadow = false, name = "Glass" })
	casing(s, win, C.trim, 5, win[2], false)
	s:span(win[1] - 7, win[2] - 2, 0, win[3] + 7, win[2], 7, C.trim, { q = true, shadow = false })
	for i = 1, 2 do
		local x = win[1] + i * 62 / 3
		s:span(x - 0.7, win[2], -3, x + 0.7, win[4], -1, C.trim, FINE)
	end
	s:span(win[1], 93, -3.4, win[3], 95.4, 0, C.trim, FINE)
	-- coffered ceiling
	for _, x in { -314, -242 } do
		k:span(x - 2, 131, -151, x + 2, 135, 146, C.trim, FINE)
	end
	for _, z in { -96, -34, 28, 90 } do
		k:span(-352, 131.4, z - 2, -204, 135, z + 2, C.trim, FINE)
	end
end

local function airing(root: Kit)
	local k = root:group("AiringShell")
	local board, dark = Kit.paint(C.pine, rgb(146, 110, 74)), Kit.paint(C.pineDark, rgb(100, 72, 48))
	k:span(214, 145, -169, 354, 149, 144, L.ceiling, { q = true, name = "Ceiling" })
	local function boards(w: Kit, x0: number, x1: number, holes: { { number } }, solid: boolean, inner: number?)
		if solid then
			w:wall(x0 - 4, x1 + (if inner == 1 then 0 else 4), 0, 149, -4, 0, holes, board)
		else
			for _, r in free(x0, x1, 0, 145, holes) do
				w:span(r[1], r[3], 0, r[2], r[4], 0.4, board, FINE)
			end
		end
		local n = math.round((x1 - x0) / 11)
		for i = 1, n - 1 do
			local x = x0 + i * (x1 - x0) / n
			for _, r in free(x - 0.6, x + 0.6, 0, 145, holes) do
				w:span(x - 0.3, r[3], 0.35, x + 0.3, r[4], 0.6, dark, FINE)
			end
		end
		for _, r in free(x0, x1, 0, WATER + 2.4, holes) do -- wet wood is darker
			w:span(r[1], r[3], 0.3, r[2], r[4], 0.7, Kit.shade(dark, 0.72), FINE)
		end
		for _, r in free(x0, x1, 139, 145, holes) do
			w:span(r[1], 139, 0, r[2], 145, 2.4, dark, FINE)
		end
	end
	local w = k:at(Kit.wallFrame(v3(214, 0, 0), Vector3.xAxis))
	local wo = holesFor("Airing", 212, -1)
	boards(w, -140, 165, wo, false)
	casing(w, wo[1], dark, 5, 0, false)
	casing(w, wo[3], dark, 3, wo[3][2], false)
	boards(k:at(Kit.wallFrame(v3(350, 0, 0), -Vector3.xAxis)), -165, 140, {}, true)
	boards(k:at(Kit.wallFrame(v3(0, 0, 140), -Vector3.zAxis)), -350, -214, {}, true, 1)
	boards(k:at(Kit.wallFrame(v3(0, 0, -165), Vector3.zAxis)), 214, 350, {}, false)
	for _, z in { -128, -76, -18, 34, 92 } do
		k:span(214, 138, z - 3, 350, 145, z + 3, dark, { q = true, shadow = false })
	end
end

function Shell.build(root: Kit)
	bathroom(root)
	water(root)
	dressing(root)
	airing(root)
end

Shell.casing = casing

return Shell
