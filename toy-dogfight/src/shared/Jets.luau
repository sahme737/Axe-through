--!strict
-- The five fancy planes: Talon-7, Night Manta, Grizzly, Dark Arrow and The Saucer. Same 8 pieces, marks, seat and part
-- budget as the six in PlaneModel, which calls Jets.add once. Die-cast metal
-- models for grown-up eyes: thin wings, hard edges, crisp team panels. Inspired by famous machines, never copies of one.
--
-- What moves (see PlaneModel.animate): "Flame<n>" and "FlameCore<n>" grow with speed, "Propeller" and "Propeller2" are the
-- fans in the intakes (or the Saucer's ring of lights), "GunSpin" the Grizzly's nose gun, "DoorL" and "DoorR" the
-- Manta's bomb doors.
--
-- Two extra levels of finish, never counted in the 70 parts: group "fine" (panel lines, stencil numbers, vents, probes) with
-- build option { fine = true }, for the shop window, the menu and your own plane; group "gear" (landing gear) with { gear = true }.
local MeshKit = require(script.Parent.MeshKit)

type List = MeshKit.List

local Jets = {}

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local v3 = Vector3.new
local rad = math.rad
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local SIDES = { -1, 1 }

Jets.Ids = { "talon", "manta", "grizzly", "arrow", "saucer" }
Jets.Labels = {
	talon = { wheels = "Missiles", engine = "Twin jets", propeller = "Intake fans", tail = "Twin tails" },
	manta = { wheels = "Bomb bay", engine = "Quiet jets", propeller = "Intake fans", tail = "Sawtooth" },
	grizzly = { engine = "Gun and jets", propeller = "Jet fans", wheels = "Bombs", tail = "Twin tails" },
	arrow = { wheels = "Landing skids", engine = "Giant jets", propeller = "Intake fans", tail = "Fins" },
	saucer = {
		wheels = "Feet",
		engine = "Hover glow",
		propeller = "Ring of lights",
		tail = "Tail fins",
		wingL = "Left ray",
		wingR = "Right ray",
	},
} :: { [string]: { [string]: string } }

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- Shapes --------------------------------------------------------------------------------------------

-- Any triangle: two wedges, split below its widest corner.
local function facet(list: List, slot: string, a: Vector3, b: Vector3, c: Vector3, thick: number)
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if bc >= ab and bc >= ca then
		a, b, c = b, c, a
	elseif ca >= ab and ca >= bc then
		a, b, c = c, a, b
	end
	local d = (b - a).Unit
	local foot = a + d * (c - a):Dot(d)
	tri(list, slot, foot, a, c, thick)
	tri(list, slot, foot, b, c, thick)
end

-- One stretch of wing between two distances out: z0 and z1 are its (leading, trailing) edges, y0 and y1 its heights.
local function panel(
	list: List,
	slot: string,
	side: number,
	x0: number,
	z0: Vector2,
	y0: number,
	x1: number,
	z1: Vector2,
	y1: number,
	thick: number
)
	local function p(f: number, z: number): Vector3
		return v3(side * (x0 + (x1 - x0) * f), y0 + (y1 - y0) * f, z)
	end
	local front, back = math.max(z0.X, z1.X), math.min(z0.Y, z1.Y)
	if back - front < 0.1 then -- very swept: no straight middle
		facet(list, slot, p(0, z0.X), p(0, z0.Y), p(1, z1.X), thick)
		facet(list, slot, p(0, z0.Y), p(1, z1.X), p(1, z1.Y), thick)
		return
	end
	local a, b = p(0, 0), p(1, 0)
	block(list, slot, v3((b - a).Magnitude, thick, back - front), MeshKit.frame((a + b) / 2 + Z * (front + back) / 2, (b - a) * side, Y))
	if z0.X < z1.X then
		tri(list, slot, p(0, z1.X), p(1, z1.X), p(0, z0.X), thick)
	elseif z0.X > z1.X then
		tri(list, slot, p(1, z0.X), p(0, z0.X), p(1, z1.X), thick)
	end
	if z0.Y > z1.Y then
		tri(list, slot, p(0, z1.Y), p(1, z1.Y), p(0, z0.Y), thick)
	elseif z0.Y < z1.Y then
		tri(list, slot, p(1, z0.Y), p(0, z0.Y), p(1, z1.Y), thick)
	end
end

-- Stencil numbers from bars, 5 by 7 like a scoreboard. `cf`: X to the reader's right, Y up, Z out of the surface.
local SEGMENTS = { -- x, y, wide, tall; middle of each bar
	a = { 0, 0.5, 0.5, 0.14 },
	b = { 0.25, 0.25, 0.14, 0.5 },
	c = { 0.25, -0.25, 0.14, 0.5 },
	d = { 0, -0.5, 0.5, 0.14 },
	e = { -0.25, -0.25, 0.14, 0.5 },
	f = { -0.25, 0.25, 0.14, 0.5 },
	g = { 0, 0, 0.5, 0.14 },
} :: { [string]: { number } }
local DIGITS = {
	["0"] = "abcdef",
	["1"] = "bc",
	["2"] = "abged",
	["3"] = "abgcd",
	["4"] = "fgbc",
	["5"] = "afgcd",
	["7"] = "abc",
	["8"] = "abcdefg",
} :: { [string]: string }
local function stencil(list: List, slot: string, text: string, cf: CFrame, tall: number)
	for i = 1, #text do
		local x = (i - (#text + 1) / 2) * 0.78
		for bar in string.gmatch(DIGITS[string.sub(text, i, i)] or "", "%a") do
			local q = SEGMENTS[bar]
			block(list, slot, v3(q[3] * tall, q[4] * tall, 0.05), cf * CFrame.new((x + q[1]) * tall, q[2] * tall, -0.012))
		end
	end
end

-- A panel line: a hair of shadow from a to b.
local function line(list: List, a: Vector3, b: Vector3, wide: number?, slot: string?)
	block(list, slot or "Line", v3((b - a).Magnitude, 0.03, wide or 0.035), MeshKit.frame((a + b) / 2, b - a) * CFrame.new(0, -0.012, 0))
end

function Jets.add(BUILDERS: { [string]: (number) -> any }, kit: any)
	local new = kit.new

	local function group(list: List, name: string, fn: () -> ())
		list.detail, list.group = true, name
		fn()
		list.detail, list.group = false, nil
	end
	local function spare(list: List, fn: () -> ())
		list.detail = true
		fn()
		list.detail = false
	end

	-- goes only when a plane wears everything at once
	local function late(list: List, fn: () -> ())
		group(list, "late", fn)
	end
	local function fine(list: List, fn: () -> ())
		group(list, "fine", fn)
	end

	-- A glowing nozzle. `long` is the flame at full speed; PlaneModel.animate sets the rest.
	local function flame(p: any, n: number, from: Vector3, wide: Vector2, long: number, dir: Vector3?)
		local list = p.lists.engine
		local d = dir or Z
		p.flames = p.flames or {}
		for i, name in { "Flame" .. n, "FlameCore" .. n } do
			local w, l = wide * (if i == 1 then 1 else 0.56), long * (if i == 1 then 1 else 0.62)
			local size = if math.abs(d.Z) > 0.5 then v3(w.X, w.Y, l) else v3(w.X, l, w.Y)
			local spec = ball(list, if i == 1 then "FlameA" else "FlameB", size, CFrame.new(from), name)
			spec.keep = true
			p.flames[name] = { from = from, dir = d, size = size }
		end
	end

	-- A round nozzle: steel collar, burnt petals, dark throat.
	local function nozzle(p: any, n: number, where: Vector3, size: number, long: number)
		local e = p.lists.engine
		drum(e, "Steel", where, Z, size, 0.36)
		late(e, function()
			drum(e, "Burnt", where + Z * 0.38, Z, size * 0.88, 0.5)
		end)
		late(e, function()
			drum(e, "Dark", where + Z * 0.62, Z, size * 0.7, 0.06)
		end)
		fine(e, function() -- petals
			for i = 0, 3 do
				block(e, "Line", v3(size * 0.89, 0.03, 0.44), CFrame.new(where + Z * 0.4) * CFrame.Angles(0, 0, rad(i * 45 + 22)))
			end
		end)
		flame(p, n, where + Z * 0.5, Vector2.new(size * 0.6, size * 0.6), long * 1.2)
	end

	-- A fan deep in an intake; the propeller you own colours it.
	local function fan(p: any, n: number, where: Vector3, size: number)
		local list = p.lists.propeller
		local hub = if n == 1 then "Propeller" else "Propeller" .. n
		list.spin, list.bought = hub, true
		drum(list, "PropA", where, Z, size * 0.34, 0.16, hub)
		for k = 0, 1 do
			local function blade()
				block(list, "PropB", v3(size * 0.96, size * 0.13, 0.05), CFrame.new(where) * CFrame.Angles(0, 0, rad(k * 90 + 20)))
			end
			if k == 0 then
				blade()
			else
				spare(list, blade)
			end
		end
		list.bought = nil
		fine(list, function()
			for k = 0, 1 do
				block(list, "PropB", v3(size * 0.96, size * 0.13, 0.05), CFrame.new(where) * CFrame.Angles(0, 0, rad(k * 90 + 65)))
			end
		end)
		list.spin = nil
	end

	-- Red has one broad stripe, Blue two thin ones, on every plane in the game.
	local function stripes(p: any, draw: (offset: number, width: number) -> ())
		if p.team == 2 then
			draw(-0.17, 0.16)
			draw(0.17, 0.16)
		else
			draw(0, 0.36)
		end
	end

	-- An air-to-air missile on its rail.
	local function dart(list: List, where: Vector3, s: number)
		rod(list, "Shell", where - Z * 0.95 * s, where + Z * 0.95 * s, 0.2 * s)
		late(list, function()
			ball(list, "Dark", v3(0.2, 0.2, 0.7) * s, CFrame.new(where - Z * 0.95 * s))
		end)
		spare(list, function()
			for _, turn in { 45, -45 } do
				block(list, "Shell", v3(0.66, 0.04, 0.34) * s, CFrame.new(where + Z * 0.76 * s) * CFrame.Angles(0, 0, rad(turn)))
			end
		end)
		fine(list, function()
			for _, turn in { 45, -45 } do
				block(list, "Shell", v3(0.5, 0.04, 0.2) * s, CFrame.new(where - Z * 0.5 * s) * CFrame.Angles(0, 0, rad(turn)))
			end
			drum(list, "Team", where - Z * 0.2 * s, Z, 0.21 * s, 0.12 * s)
		end)
	end

	-- A slim leg with a wheel, for planes that stand in the shop.
	local function leg(p: any, from: Vector3, foot: Vector3, size: number, wide: number)
		local w = p.lists.wheels
		group(w, "gear", function()
			rod(w, "Shell", from, foot:Lerp(from, 0.35), 0.13)
			rod(w, "Steel", foot, from, 0.08)
			drum(w, "Rubber", foot, X, size, wide)
			drum(w, "Shell", foot, X, size * 0.56, wide + 0.04)
			drum(w, "Dark", foot, X, size * 0.16, wide + 0.08)
			block(w, "Paint", v3(0.03, 0.42, 0.8), CFrame.new(from:Lerp(foot, 0.3) + X * (if from.X < 0 then 0.22 else -0.22)))
		end)
	end

	-- A pilot in a helmet and dark visor on an ejection seat, and a smoked canopy with a frame.
	local function ace(p: any, y: number, z: number, s: number)
		local c = p.lists.cockpit
		p.seat, p.seatSize, p.peg = v3(0, y - 0.34 * s, z), s, #c.specs + 1
		ball(c, "Helmet", v3(0.62, 0.66, 0.7) * s, at(0, y, z))
		late(c, function()
			ball(c, "Skin", v3(0.42, 0.4, 0.4) * s, at(0, y - 0.2 * s, z - 0.12 * s))
		end)
		late(c, function()
			ball(c, "Dark", v3(0.58, 0.36, 0.56) * s, at(0, y - 0.02 * s, z - 0.13 * s))
		end)
		spare(c, function()
			block(c, "Dark", v3(0.7, 1.0, 0.16) * s, at(0, y - 0.16 * s, z + 0.42 * s) * CFrame.Angles(rad(-12), 0, 0)) -- seat
		end)
	end
	local function canopy(p: any, size: Vector3, center: Vector3, bow: number?)
		local c = p.lists.cockpit
		c.keep = true
		ball(c, "Canopy", size, CFrame.new(center))
		c.keep = false
		spare(c, function() -- the frame: a spine along the top and a bow behind the pilot
			ball(c, "Frame", v3(0.06, size.Y + 0.03, size.Z + 0.03), CFrame.new(center))
		end)
		spare(c, function()
			local z = bow or 0.14
			local k = math.sqrt(1 - (z * 2) ^ 2)
			ball(c, "Frame", v3(size.X * k + 0.05, size.Y * k + 0.05, 0.1), CFrame.new(center + Z * size.Z * z))
		end)
	end

	local function wingMarks(p: any, tip: Vector3, muzzle: Vector3, chord: number, thick: number)
		for _, side in SIDES do
			local piece = if side < 0 then "wingL" else "wingR"
			local flip = v3(side, 1, 1)
			p.marks[if side < 0 then "WingL" else "WingR"] = tip * flip
			p.marks[if side < 0 then "MuzzleL" else "MuzzleR"] = muzzle * flip
			table.insert(p.tips, { piece = piece, cf = CFrame.new(tip * flip), chord = chord, thick = thick })
		end
	end
	local function spot(p: any, where: Vector3, size: number, lift: number, thick: number)
		for _, side in SIDES do
			local c = where * v3(side, 1, 1)
			table.insert(p.spots, {
				piece = if side < 0 then "wingL" else "wingR",
				cf = CFrame.new(c),
				under = CFrame.new(c - Y * thick) * CFrame.Angles(0, 0, math.pi),
				size = size,
				lift = lift,
			})
		end
	end

	-- Talon-7: the one on the poster. A needle nose, two open intakes like a shark's gills, two tall tails, two fires.
	function BUILDERS.talon(team: number): any
		local p = new(team)
		local f, e, t, w, c = p.lists.fuselage, p.lists.engine, p.lists.tail, p.lists.wheels, p.lists.cockpit
		ball(f, "Paint", v3(1.0, 1.02, 8.4), at(0, -0.04, -1.5))
		ball(f, "Dark", v3(0.65, 0.66, 2.0), at(0, -0.04, -4.72)) -- radome
		spare(f, function()
			ball(f, "Trim", v3(0.62, 0.5, 2.7), at(0, 0.2, -3.45)) -- anti-glare
		end)
		block(f, "Paint", v3(1.5, 0.62, 4.9), at(0, 0.02, 1.55))
		late(f, function()
			ball(f, "Paint", v3(0.92, 0.9, 6.4), at(0, 0.32, 1.2))
		end)
		ball(f, "Team", v3(0.44, 0.95, 5.9), at(0, 0.32, 1.35))
		p.hull = { size = v3(1.0, 1.02, 8.4), center = v3(0, -0.04, -1.5) }
		p.back = { size = v3(0.42, 0.88, 6.2), center = v3(0, 0.32, 1.25) }
		p.shell = p.hull
		p.seam = -1.5
		p.nose = { center = v3(0, -0.04, -4.1), radius = 0.4, back = -3.8 }
		fine(f, function()
			rod(f, "Steel", v3(0, -0.04, -5.7), v3(0, -0.04, -6.5), 0.06)
			drum(f, "Team", v3(0, -0.04, -3.68), Z, 0.89, 0.14)
			for i = 0, 2 do -- vents
				block(f, "Line", v3(1.0, 0.03, 0.09), at(0, 0.335, 2.75 + i * 0.22))
			end
			for _, side in SIDES do
				stencil(f, "Stencil", "07", at(side * 0.475, 0.05, -2.95) * CFrame.Angles(0, side * rad(98), 0), 0.34)
				block(f, "Line", v3(0.03, 0.34, 0.03), at(side * 0.48, 0, -2.4))
				block(f, "Steel", v3(0.05, 0.03, 0.4), at(side * 0.44, -0.2, -3.35))
			end
			block(f, "Trim", v3(0.05, 0.34, 0.34), at(0, 0.88, 1.2) * CFrame.Angles(rad(30), 0, 0))
		end)
		for i, side in SIDES do
			local x = side * 0.92
			-- a real open duct: roof, cheek, floor, darkness and a fan
			block(e, "Paint", v3(0.78, 1.0, 3.2), at(x, -0.04, 0.5))
			block(e, "Paint", v3(0.8, 0.07, 1.3), at(x, 0.43, -1.7))
			late(e, function()
				block(e, "Paint", v3(0.07, 0.94, 0.62), at(side * 1.275, -0.04, -1.4))
			end)
			late(e, function()
				tri(e, "Paint", v3(side * 1.275, 0.42, -1.7), v3(side * 1.275, 0.42, -2.32), v3(side * 1.275, -0.5, -1.7), 0.07)
			end)
			late(e, function()
				block(e, "Paint", v3(0.78, 0.07, 0.62), at(x, -0.505, -1.4))
			end)
			late(e, function()
				local a, b = v3(side * 1.275, 0.44, -2.36), v3(side * 1.275, -0.53, -1.7)
				block(e, "Team", v3((b - a).Magnitude, 0.1, 0.1), MeshKit.frame((a + b) / 2, b - a)) -- lip
			end)
			late(e, function()
				block(e, "Dark", v3(0.68, 0.88, 0.1), at(x, -0.04, -1.12))
			end)
			fan(p, i, v3(x, -0.04, -1.24), 0.8)
			rod(e, "Paint", v3(side * 0.7, 0, 1.6), v3(side * 0.7, 0, 3.6), 1.02)
			nozzle(p, i, v3(side * 0.7, 0, 3.72), 0.98, 3.2)
			fine(e, function()
				line(e, v3(side * 1.32, -0.5, -0.4), v3(side * 1.32, 0.4, -0.4))
				line(e, v3(side * 1.32, -0.5, 1.0), v3(side * 1.32, 0.4, 1.0))
				line(e, v3(side * 1.32, -0.18, -1.0), v3(side * 1.32, -0.18, 2.0))
			end)
			-- wings: grey shoulder, team colour outside, clipped tips
			local list = p.lists[if side < 0 then "wingL" else "wingR"]
			late(list, function()
				tri(list, "Trim", v3(side * 0.45, 0.4, -0.75), v3(side * 0.45, 0.4, -2.45), v3(side * 1.3, 0.4, -0.75), 0.1)
			end) -- strake
			panel(list, "Paint", side, 1.25, Vector2.new(-0.8, 2.6), 0.32, 2.5, Vector2.new(0.35, 2.55), 0.29, 0.17)
			panel(list, "Team", side, 2.5, Vector2.new(0.35, 2.55), 0.29, 4.2, Vector2.new(1.85, 2.55), 0.24, 0.13)
			stripes(p, function(o, wide)
				local x1 = 2.86 + o
				local lead = 0.35 + (x1 - 2.5) * 0.88 + 0.2
				block(list, "Stripe", v3(wide, 0.17, 2.5 - lead), at(side * x1, 0.28, (2.5 + lead) / 2))
			end)
			late(list, function()
				rod(list, "Dark", v3(side * 4.24, 0.24, 1.3), v3(side * 4.24, 0.24, 2.8), 0.12) -- tip rail
			end)
			rod(list, "Brass", v3(side * 1.62, 0.3, 0.2), v3(side * 1.62, 0.3, -0.95), 0.13)
			fine(list, function()
				line(list, v3(side * 1.4, 0.41, 1.95), v3(side * 4.1, 0.31, 1.98))
				line(list, v3(side * 1.42, 0.405, 0.5), v3(side * 2.5, 0.38, 0.5))
				line(list, v3(side * 3.35, 0.335, 1.25), v3(side * 3.35, 0.335, 2.5))
				stencil(list, "Stencil", "07", at(side * 1.9, 0.395, 1.2) * CFrame.Angles(rad(-90), 0, 0), 0.5)
				ball(list, if side < 0 then "NavL" else "NavR", v3(0.12, 0.12, 0.22), at(side * 4.24, 0.24, 1.25)).keep = true
			end)
			-- tails, leaning out from their booms
			late(t, function()
				block(t, "Paint", v3(0.32, 0.3, 2.9), at(side * 1.18, 0.2, 3.0))
			end)
			local lean = CFrame.new(side * 1.2, 0.3, 0) * CFrame.Angles(0, 0, side * rad(-10))
			tri(t, "Team", lean * v3(0, 0, 3.6), lean * v3(0, 0, 2.05), lean * v3(0, 2.5, 3.6), 0.12)
			block(t, "Team", v3(0.12, 2.5, 0.72), lean * at(0, 1.25, 3.95))
			late(t, function()
				block(t, "Trim", v3(0.17, 0.3, 0.98), lean * at(0, 2.5, 3.92))
			end)
			stripes(p, function(o, wide)
				block(t, "Stripe", v3(0.16, wide * 0.8, 0.98), lean * at(0, 2.02 + o * 0.8, 3.84))
			end)
			fine(t, function()
				for _, face in SIDES do
					stencil(t, "Stencil", "07", lean * at(face * 0.06, 1.15, 3.72) * CFrame.Angles(0, face * rad(90), 0), 0.5)
				end
				line(t, lean * v3(0.065, 0.1, 4.05), lean * v3(0.065, 1.7, 4.05))
				line(t, lean * v3(-0.065, 0.1, 4.05), lean * v3(-0.065, 1.7, 4.05))
			end)
			tri(t, "Team", v3(side * 1.3, 0.12, 4.3), v3(side * 1.3, 0.12, 3.2), v3(side * 2.75, 0.12, 4.3), 0.1)
			block(t, "Team", v3(1.45, 0.1, 0.5), at(side * 2.02, 0.12, 4.52))
			spare(w, function()
				block(w, "Trim", v3(0.07, 0.36, 1.2), at(side * 2.5, 0.06, 1.35))
			end)
			dart(w, v3(side * 2.5, -0.2, 1.1), 1.05)
			leg(p, v3(side * 0.95, -0.45, 0.95), v3(side * 1.12, -1.18, 1.0), 0.6, 0.22)
		end
		leg(p, v3(0, -0.4, -2.9), v3(0, -1.24, -2.95), 0.48, 0.18)
		wingMarks(p, v3(4.25, 0.24, 2.1), v3(1.62, 0.3, -1.0), 0.7, 0.24)
		spot(p, v3(3.3, 0.33, 1.32), 0.9, 0.05, 0.14)
		block(c, "Dark", v3(0.5, 0.16, 1.5), at(0, 0.4, -2.0))
		ace(p, 0.68, -2.15, 0.7)
		canopy(p, v3(0.86, 1.14, 3.0), v3(0, 0.36, -2.1))
		p.marks.Tail = v3(0, 0.05, 4.2)
		p.marks.Special = v3(0, -0.6, 0)
		p.plate = Vector2.new(0.05, -0.55)
		p.dial = v3(0, 1.0, 0.1)
		return p
	end

	-- Night Manta: one great black wing with a sawtooth back edge. Quiet, flat, and full of pudding.
	function BUILDERS.manta(team: number): any
		local p = new(team)
		local f, e, t, w, c = p.lists.fuselage, p.lists.engine, p.lists.tail, p.lists.wheels, p.lists.cockpit
		ball(f, "Stealth", v3(2.5, 1.4, 5.4), at(0, 0.12, -0.2)) -- the crew hump, blended into the wing
		ball(f, "Paint", v3(3.0, 0.9, 4.6), at(0, -0.12, -0.2)) -- belly
		ball(f, "Stealth", v3(5.8, 0.72, 3.6), at(0, 0.06, 0.1))
		p.hull = { size = v3(3.4, 1.5, 5.6), center = v3(0, 0.12, -0.1) }
		p.back = { size = v3(0.8, 1.32, 5.0), center = v3(0, 0.12, 0) }
		p.shell = { size = v3(3.0, 0.9, 4.6), center = v3(0, -0.12, -0.2) }
		p.seam = 0.2
		p.nose = { center = v3(0, 0, -2.3), radius = 0.4, back = -2.0 }
		fine(f, function()
			line(f, v3(-1.0, 0.72, 0.55), v3(1.0, 0.72, 0.55))
			for i = 0, 2 do
				block(f, "Line", v3(0.6, 0.03, 0.07), at(0, 0.62 - i * 0.05, 1.95 + i * 0.16) * CFrame.Angles(rad(18), 0, 0))
			end
		end)
		for i, side in SIDES do
			local list = p.lists[if side < 0 then "wingL" else "wingR"]
			local function q(x: number, z: number, lift: number?): Vector3
				return v3(side * x, 0.02 + x * 0.035 + (lift or 0), z)
			end
			local root, tip = q(0.2, -2.95), q(5.9, 1.62)
			tri(list, "Stealth", q(0.2, 1.62), root, tip, 0.24)
			rod(list, "Team", root, tip, 0.2) -- the edge you know it by
			facet(list, "Team", q(5.9, 1.55), q(6.35, 2.6), q(4.7, 1.62), 0.2) -- wing tip, swept back
			-- a team panel follows the edge out to the tip
			local a, b = q(3.0, -0.53, 0.115), q(5.55, 1.51, 0.115)
			block(list, "Team", v3((b - a).Magnitude, 0.06, 0.62), MeshKit.frame((a + b) / 2 + v3(-side * 0.21, 0, 0.27), (b - a) * side))
			stripes(p, function(o, wide)
				local x = 3.35 + o
				local lead = -2.95 + (x - 0.2) * 0.802 + 0.2
				block(list, "Stripe", v3(wide, 0.05, 1.55 - lead), at(side * x, 0.02 + x * 0.035 + 0.135, (1.55 + lead) / 2))
			end)
			rod(list, "Brass", q(1.95, -0.6), q(1.95, -1.75), 0.13)
			fine(list, function()
				line(list, q(2.4, -0.9, 0.2), q(2.4, 1.5, 0.15))
				line(list, q(4.3, 0.75, 0.13), q(4.3, 1.55, 0.13))
				line(list, q(1.0, 1.52, 0.2), q(5.4, 1.52, 0.13))
				stencil(list, "Stencil", "02", CFrame.new(q(2.6, 1.05, 0.14)) * CFrame.Angles(rad(-90), 0, 0), 0.42)
				ball(list, if side < 0 then "NavL" else "NavR", v3(0.14, 0.12, 0.2), CFrame.new(q(5.95, 1.62)))
			end)
			-- sawtooth: tooth, notch, tooth, each with a bright team edge
			facet(t, "Team", q(4.7, 1.58), q(2.0, 1.58), q(3.35, 2.75), 0.2)
			tri(t, "Team", q(0, 1.58), q(2.0, 1.58), q(0, 3.3), 0.24)
			fine(t, function()
				line(t, q(3.35, 1.7, 0.11), q(3.35, 2.6, 0.11))
				line(t, q(2.3, 1.72, 0.11), q(4.4, 1.72, 0.11))
			end)
			-- the uploaded hull has its team colour in front only: a slim band along the teeth, for whoever is behind or below
			t.keep, t.group = true, "baked"
			for _, edge in
				{
					{ v3(1.95, 0.05, 2.14), v3(2.96, 0.09, 2.82) },
					{ v3(3.04, 0.09, 2.82), v3(4.36, 0.12, 1.9) },
					{ v3(4.48, 0.12, 1.92), v3(5.3, 0.15, 2.5) },
				}
			do
				local from, to = edge[1] * v3(side, 1, 1), edge[2] * v3(side, 1, 1)
				block(
					t,
					"Team",
					v3((to - from).Magnitude + 0.16, 0.15, 0.19),
					MeshKit.frame((from + to) / 2 - Z * 0.09, (to - from) * side)
				)
			end
			t.keep, t.group = false, nil
			-- engine humps, sawtooth intakes on top, flat exhausts
			local x = side * 1.45
			ball(e, "Stealth", v3(1.3, 0.8, 3.6), at(x, 0.36, 0.15))
			block(e, "Dark", v3(0.86, 0.34, 0.5), at(x, 0.56, -1.02))
			block(e, "Stealth", v3(0.98, 0.1, 0.8), at(x, 0.76, -0.86) * CFrame.Angles(rad(-6), 0, 0))
			late(e, function()
				for _, k in SIDES do -- two teeth on the lip
					facet(e, "Trim", v3(x + k * 0.48, 0.75, -1.2), v3(x, 0.75, -1.2), v3(x + k * 0.24, 0.72, -1.5), 0.07)
				end
			end)
			fan(p, i, v3(x, 0.56, -1.3), 0.32)
			block(e, "Burnt", v3(0.9, 0.16, 1.0), at(x, 0.47, 1.45) * CFrame.Angles(rad(12), 0, 0))
			spare(e, function()
				block(e, "Line", v3(0.74, 0.12, 0.1), at(x, 0.37, 1.93))
			end)
			flame(p, i, v3(x, 0.38, 1.9), Vector2.new(0.76, 0.16), 2.0)
			-- the doors; behind them the rack
			w.keep = true -- the uploaded hull has no belly doors
			local d = block(w, "Paint", v3(0.7, 0.06, 2.3), at(side * 0.36, -0.57, -0.3), if side < 0 then "DoorL" else "DoorR")
			d.spin = d.name
			p.hinges[d.name :: string] = { at = v3(side * 0.71, -0.55, -0.3), axis = Z * side, range = rad(100) }
			late(w, function()
				rod(w, "Shell", v3(side * 0.3, -0.4, -1.1), v3(side * 0.3, -0.4, 0.4), 0.34)
			end)
			w.keep = false
			fine(w, function()
				drum(w, "Team", v3(side * 0.3, -0.4, -0.7), Z, 0.36, 0.14)
			end)
			leg(p, v3(side * 1.55, -0.1, 0.5), v3(side * 1.6, -1.1, 0.55), 0.55, 0.24)
		end
		leg(p, v3(0, -0.3, -1.75), v3(0, -1.14, -1.8), 0.46, 0.2)
		w.keep = true
		block(w, "Dark", v3(1.4, 0.14, 2.4), at(0, -0.46, -0.3))
		w.keep = false
		wingMarks(p, v3(6.0, 0.22, 1.9), v3(1.95, 0.09, -1.8), 0.8, 0.24)
		spot(p, v3(2.7, 0.22, 0.4), 0.95, 0.08, 0.3)
		-- a wide band of dark glass
		block(c, "Dark", v3(0.7, 0.16, 0.9), at(0, 0.62, -1.3))
		ace(p, 0.8, -1.3, 0.62)
		canopy(p, v3(1.5, 1.2, 2.5), v3(0, 0.44, -1.35), 0.3)
		spare(c, function()
			for _, side in SIDES do
				ball(c, "Frame", v3(0.06, 1.12, 2.3), at(side * 0.36, 0.44, -1.35))
			end
		end)
		p.marks.Tail = v3(0, 0.05, 3.2)
		p.marks.Special = v3(0, -0.7, -0.3)
		p.plate = Vector2.new(0.1, 0.9)
		p.dial = v3(0, 1.2, 0.2)
		return p
	end

	-- Grizzly: a gun with a plane built round it. Slab wings, two drums of thunder, scratched teeth on the nose.
	function BUILDERS.grizzly(team: number): any
		local p = new(team)
		local f, e, t, w, c = p.lists.fuselage, p.lists.engine, p.lists.tail, p.lists.wheels, p.lists.cockpit
		ball(f, "Paint", v3(1.36, 1.5, 6.6), at(0, 0, -1.0)) -- nose
		block(f, "Paint", v3(1.16, 1.16, 3.4), at(0, 0, -0.2))
		ball(f, "Paint", v3(1.2, 1.16, 8.4), at(0, 0.1, 0.9))
		block(f, "Team", v3(0.9, 0.24, 2.5), at(0, 0.58, 1.95)) -- back panel
		p.hull = { size = v3(1.36, 1.5, 6.6), center = v3(0, 0, -1.0) }
		p.back = { size = v3(0.6, 1.2, 6.4), center = v3(0, 0.2, 1.3) }
		p.shell = p.hull
		p.seam = 0.3
		p.nose = { center = v3(0, 0, -3.2), radius = 0.56, back = -2.9 }
		-- old war paint: a jaw line, sharp teeth and a mean little eye, painted flat on the metal
		for _, side in SIDES do
			late(f, function()
				ball(f, "Dark", v3(0.14, 0.5, 1.7), at(side * 0.56, -0.2, -2.55) * CFrame.Angles(rad(9), side * rad(13), side * rad(8)))
			end)
			late(f, function()
				ball(
					f,
					"Shell",
					v3(0.1, 0.2, 0.44),
					at(side * 0.535, 0.24, -2.75) * CFrame.Angles(rad(-20), side * rad(16), side * rad(-14))
				)
			end)
			for k = 0, 2 do
				local z = -3.02 + k * 0.46
				local x = 0.5 + k * 0.075
				local function tooth()
					tri(
						f,
						"Shell",
						v3(side * x, 0.02 - k * 0.05, z),
						v3(side * (x + 0.05), 0.02 - k * 0.05, z + 0.34),
						v3(side * (x + 0.03), -0.36 - k * 0.03, z),
						0.12
					)
				end
				if k == 1 then
					late(f, tooth)
				else
					fine(f, tooth)
				end
			end
			fine(f, function()
				line(f, v3(side * 0.6, 0.35, -1.5), v3(side * 0.6, 0.35, 1.4))
				line(f, v3(side * 0.6, -0.4, -0.3), v3(side * 0.6, 0.35, -0.3))
				stencil(f, "Stencil", "08", at(side * 0.61, 0, 0.7) * CFrame.Angles(0, side * rad(90), 0), 0.5)
			end)
		end
		-- the gun
		drum(e, "Steel", v3(0, -0.12, -4.05), Z, 0.7, 0.6)
		e.spin = "GunSpin"
		drum(e, "Dark", v3(0, -0.12, -4.42), Z, 0.6, 0.3, "GunSpin")
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			local d = v3(math.sin(a) * 0.19, -0.12 + math.cos(a) * 0.19, 0)
			late(e, function()
				rod(e, "Gun", d - Z * 4.4, d - Z * 5.7, 0.14)
			end)
		end
		late(e, function()
			drum(e, "Steel", v3(0, -0.12, -5.35), Z, 0.56, 0.1)
		end)
		e.spin = nil
		for i, side in SIDES do
			local list = p.lists[if side < 0 then "wingL" else "wingR"]
			panel(list, "Paint", side, 0.5, Vector2.new(-1.0, 1.15), -0.42, 2.0, Vector2.new(-1.0, 1.15), -0.42, 0.26)
			panel(list, "Team", side, 2.0, Vector2.new(-1.0, 1.15), -0.42, 4.6, Vector2.new(-0.55, 0.95), -0.18, 0.2)
			late(list, function() -- turned-down tip
				block(list, "Team", v3(0.12, 0.5, 1.45), at(side * 4.62, -0.32, 0.2) * CFrame.Angles(0, 0, side * rad(20)))
			end)
			stripes(p, function(o, wide)
				block(list, "Stripe", v3(wide, 0.24, 1.76), at(side * (3.5 + o), -0.28, 0.17) * CFrame.Angles(0, 0, side * rad(5.3)))
			end)
			rod(list, "Brass", v3(side * 1.25, -0.42, -0.6), v3(side * 1.25, -0.42, -1.9), 0.15)
			fine(list, function()
				line(list, v3(side * 0.7, -0.285, 0.75), v3(side * 2.0, -0.285, 0.75))
				line(list, v3(side * 2.1, -0.305, 0.75), v3(side * 4.5, -0.085, 0.65))
				line(list, v3(side * 2.0, -0.285, -0.95), v3(side * 2.0, -0.285, 1.1), 0.05)
				stencil(
					list,
					"Stencil",
					"08",
					at(side * 2.62, -0.25, 0.2) * CFrame.Angles(0, 0, side * rad(5.3)) * CFrame.Angles(rad(-90), 0, 0),
					0.5
				)
				ball(list, if side < 0 then "NavL" else "NavR", v3(0.12, 0.12, 0.24), at(side * 4.66, -0.16, -0.5)).keep = true
			end)
			-- engines
			local x, y = side * 1.18, 1.16
			block(e, "Paint", v3(0.5, 0.16, 1.5), at(side * 0.72, 0.78, 1.75) * CFrame.Angles(0, 0, side * rad(38)))
			rod(e, "Paint", v3(x, y, 0.65), v3(x, y, 2.6), 1.16)
			drum(e, "Team", v3(x, y, 1.15), Z, 1.2, 0.42)
			drum(e, "Steel", v3(x, y, 0.6), Z, 1.24, 0.2)
			late(e, function()
				drum(e, "Dark", v3(x, y, 0.5), Z, 1.04, 0.06)
			end)
			fan(p, i, v3(x, y, 0.42), 1.02)
			nozzle(p, i, v3(x, y, 2.76), 0.98, 1.8)
			-- barn door tails
			block(t, "Team", v3(0.13, 1.5, 1.15), at(side * 2.05, 0.95, 4.35))
			tri(t, "Team", v3(side * 2.05, 0.2, 3.78), v3(side * 2.05, 0.2, 3.35), v3(side * 2.05, 1.7, 3.78), 0.13)
			stripes(p, function(o, wide)
				block(t, "Stripe", v3(0.17, wide * 0.8, 1.17), at(side * 2.05, 1.28 + o * 0.8, 4.35))
			end)
			fine(t, function()
				stencil(t, "Stencil", "08", at(side * 2.125, 0.65, 4.35) * CFrame.Angles(0, side * rad(90), 0), 0.42)
				line(t, v3(side * 0.3, 0.41, 4.55), v3(side * 1.9, 0.41, 4.55))
			end)
			-- bombs on racks
			spare(w, function()
				block(w, "Trim", v3(0.08, 0.3, 0.9), at(side * 2.5, -0.62, 0.05))
			end)
			ball(w, "Trim", v3(0.42, 0.42, 1.7), at(side * 2.5, -0.92, 0))
			late(w, function()
				drum(w, "Team", v3(side * 2.5, -0.92, -0.3), Z, 0.42, 0.12)
			end)
			spare(w, function()
				block(w, "Trim", v3(0.56, 0.05, 0.36), at(side * 2.5, -0.92, 0.72) * CFrame.Angles(0, 0, rad(45)))
				block(w, "Trim", v3(0.56, 0.05, 0.36), at(side * 2.5, -0.92, 0.72) * CFrame.Angles(0, 0, rad(-45)))
			end)
			leg(p, v3(side * 1.55, -0.5, 0.25), v3(side * 1.55, -1.36, 0.3), 0.7, 0.28)
		end
		leg(p, v3(0.18, -0.6, -2.0), v3(0.18, -1.46, -2.05), 0.5, 0.2)
		block(t, "Team", v3(4.1, 0.14, 1.2), at(0, 0.32, 4.3))
		wingMarks(p, v3(4.65, -0.2, 0.2), v3(1.25, -0.42, -1.95), 0.9, 0.3)
		spot(p, v3(2.75, -0.24, 0.1), 1.0, 0.05, 0.24)
		block(c, "Dark", v3(0.56, 0.16, 1.2), at(0, 0.7, -1.6))
		ace(p, 1.02, -1.65, 0.76)
		canopy(p, v3(0.98, 1.3, 2.5), v3(0, 0.66, -1.6))
		p.marks.Tail = v3(0, 0.1, 5.0)
		p.marks.Special = v3(0, -0.9, -0.2)
		p.plate = Vector2.new(-0.1, 0.0)
		p.dial = v3(0, 1.2, 0.2)
		return p
	end

	-- Dark Arrow: longer than the sofa cushion, two engines the size of a plane, and a nose that arrives a second earlier.
	function BUILDERS.arrow(team: number): any
		local p = new(team)
		local f, e, t, w, c = p.lists.fuselage, p.lists.engine, p.lists.tail, p.lists.wheels, p.lists.cockpit
		ball(f, "Stealth", v3(0.98, 0.98, 12.4), at(0, 0.06, -1.6))
		ball(f, "Paint", v3(0.86, 0.7, 9), at(0, -0.14, -1.9)) -- belly
		ball(f, "Team", v3(0.36, 0.72, 6.4), at(0, 0.24, 1.6)) -- spine
		p.hull = { size = v3(0.98, 0.98, 12.4), center = v3(0, 0.06, -1.6) }
		p.back = { size = v3(0.36, 0.7, 6.4), center = v3(0, 0.22, 1.5) }
		p.shell = p.hull
		p.seam = -1.6
		p.nose = { center = v3(0, 0.06, -6.0), radius = 0.33, back = -5.6 }
		fine(f, function()
			rod(f, "Steel", v3(0, 0.06, -7.7), v3(0, 0.06, -8.5), 0.06)
			for i = 0, 2 do
				drum(f, "Line", v3(0, 0.06, -5.2 + i * 3.3), Z, 0.98 * math.sqrt(1 - ((-3.6 + i * 3.3) / 6.2) ^ 2) + 0.02, 0.04)
			end
			for i = 0, 3 do
				block(f, "Line", v3(0.3, 0.03, 0.08), at(0, 0.61, 1.5 + i * 0.2))
			end
		end)
		for i, side in SIDES do
			local list = p.lists[if side < 0 then "wingL" else "wingR"]
			-- the sharp shoulders: one long blade from the nose to the wing
			tri(f, "Stealth", v3(0, 0, 0.2), v3(0, 0, -7.6), v3(side * 1.25, 0, 0.2), 0.12)
			late(f, function()
				local a, b = v3(side * 0.12, 0, -7.0), v3(side * 1.27, 0, 0.2)
				block(f, "Team", v3((b - a).Magnitude, 0.09, 0.09), MeshKit.frame((a + b) / 2, b - a))
			end)
			panel(list, "Stealth", side, 0.4, Vector2.new(0.2, 4.3), 0.02, 3.4, Vector2.new(2.3, 4.3), 0.04, 0.16)
			tri(list, "Team", v3(side * 3.4, 0.04, 4.3), v3(side * 3.4, 0.04, 2.3), v3(side * 4.75, 0.05, 4.3), 0.14)
			block(list, "Team", v3(4.0, 0.2, 0.7), at(side * 2.5, 0.04, 4.1))
			block(list, "Team", v3(3.3, 0.18, 0.22), MeshKit.frame(v3(side * 1.95, 0.03, 1.38), v3(side * 3.0, 0, 2.1) * side))
			stripes(p, function(o, wide)
				local x = 3.75 + o * 0.7
				block(
					list,
					"Stripe",
					v3(wide * 0.75, 0.2, 4.36 - (2.3 + (x - 3.2) * 1.48)),
					at(side * x, 0.05, (4.36 + 2.3 + (x - 3.2) * 1.48) / 2)
				)
			end)
			rod(list, "Brass", v3(side * 0.85, 0.02, -0.6), v3(side * 0.85, 0.02, -2.2), 0.12)
			fine(list, function()
				line(list, v3(side * 0.6, 0.12, 3.6), v3(side * 1.4, 0.12, 3.6))
				line(list, v3(side * 0.95, 0.1, 0.8), v3(side * 0.95, 0.1, 3.7))
				ball(list, if side < 0 then "NavL" else "NavR", v3(0.12, 0.12, 0.24), at(side * 4.7, 0.05, 4.25)).keep = true
			end)
			-- the giants
			local x = side * 2.05
			rod(e, "Stealth", v3(x, 0.06, -0.7), v3(x, 0.06, 4.2), 1.2)
			drum(e, "Steel", v3(x, 0.06, -0.75), Z, 1.24, 0.16)
			drum(e, "Team", v3(x, 0.06, 0.05), Z, 1.24, 0.5)
			drum(e, "Dark", v3(x, 0.06, -0.86), Z, 1.06, 0.08)
			fan(p, i, v3(x, 0.06, -0.94), 1.04)
			late(e, function()
				ball(e, "Steel", v3(0.62, 0.62, 3.0), at(x, 0.06, -1.0)) -- spike
			end)
			drum(e, "Team", v3(x, 0.06, 3.7), Z, 1.24, 1.0)
			nozzle(p, i, v3(x, 0.06, 4.35), 1.12, 4.4)
			fine(e, function()
				for k = 0, 2 do
					drum(e, "Line", v3(x, 0.06, 0.9 + k * 0.85), Z, 1.22, 0.035)
				end
			end)
			-- fins on the engines, leaning in
			local lean = CFrame.new(x, 0.5, 0) * CFrame.Angles(0, 0, side * rad(14))
			tri(t, "Team", lean * v3(0, 0, 3.5), lean * v3(0, 0, 2.1), lean * v3(0, 1.75, 3.5), 0.12)
			block(t, "Team", v3(0.12, 1.75, 0.8), lean * at(0, 0.87, 3.9))
			stripes(p, function(o, wide)
				block(t, "Stripe", v3(0.16, wide * 0.8, 0.96), lean * at(0, 1.36 + o * 0.75, 3.84))
			end)
			fine(t, function()
				stencil(t, "Stencil", "04", lean * at(side * 0.06, 0.6, 3.8) * CFrame.Angles(0, side * rad(90), 0), 0.46)
			end)
			leg(p, v3(side * 1.2, -0.05, 1.7), v3(side * 1.25, -1.1, 1.75), 0.52, 0.32)
		end
		-- a camera pod under the belly
		ball(w, "Trim", v3(0.44, 0.44, 2.6), at(0, -0.5, -0.4))
		late(w, function()
			ball(w, "Canopy", v3(0.36, 0.36, 0.5), at(0, -0.54, -1.5))
		end)
		leg(p, v3(0, -0.3, -4.2), v3(0, -1.12, -4.25), 0.46, 0.24)
		wingMarks(p, v3(4.6, 0.05, 4.1), v3(0.85, 0.02, -2.25), 0.6, 0.22)
		spot(p, v3(1.14, 0.1, 2.6), 0.56, 0.05, 0.2)
		block(c, "Dark", v3(0.44, 0.16, 1.4), at(0, 0.44, -3.6))
		ace(p, 0.7, -3.6, 0.62)
		canopy(p, v3(0.72, 0.84, 3.0), v3(0, 0.46, -3.6))
		p.marks.Tail = v3(0, 0.05, 4.6)
		p.marks.Special = v3(0, -0.7, -0.4)
		p.plate = Vector2.new(0.05, -1.4)
		p.dial = v3(0, 1.0, -1.3)
		return p
	end

	-- The Saucer: brushed steel from an old cinema poster, smoked dome, a ring of lamps that chase each other. Never sold.
	function BUILDERS.saucer(team: number): any
		local p = new(team)
		local f, e, t, w, c = p.lists.fuselage, p.lists.engine, p.lists.tail, p.lists.wheels, p.lists.cockpit
		ball(f, "Paint", v3(8.0, 1.5, 8.0), at(0, 0.1, 0))
		drum(f, "Steel", v3(0, 0.62, 0), Y, 4.3, 0.5)
		drum(f, "Team", v3(0, 0.72, 0), Y, 3.7, 0.52)
		drum(f, "Trim", v3(0, 0.82, 0), Y, 3.1, 0.5)
		p.hull = { size = v3(2.6, 1.5, 8.0), center = v3(0, 0.1, 0) }
		p.back = { size = v3(0.8, 1.42, 8.0), center = v3(0, 0.12, 0) }
		p.shell = { size = v3(8, 1.5, 8), center = v3(0, 0.1, 0) }
		p.seam = 0
		p.plain = true -- bands round the nose make no sense on a disc
		p.nose = { center = v3(0, 0.05, -3.8), radius = 0.3, back = -3.5 }
		drum(f, "Team", v3(0, 0.36, 0), Y, 6.5, 0.6) -- a crisp step round the dish
		drum(f, "Steel", v3(0, 0.34, 0), Y, 6.62, 0.5)
		drum(f, "Team", v3(0, 0.0, 0), Y, 7.86, 0.72)
		fine(f, function()
			for i = 0, 5 do
				local d = v3(math.sin(rad(i * 60)), 0, math.cos(rad(i * 60)))
				line(f, v3(0, 0.56, 0) + d * 3.25, v3(0, 0.38, 0) + d * 3.75)
			end
			for i = 0, 11 do
				local d = v3(math.sin(rad(i * 30 + 15)), 0, math.cos(rad(i * 30 + 15)))
				ball(f, "Dark", v3(0.13, 0.13, 0.13), CFrame.new(v3(0, 0.88, 0) + d * 2.0))
			end
			stencil(f, "Dark", "03", CFrame.new(0, 0.7, 2.68) * CFrame.Angles(rad(-90), 0, 0), 0.5)
		end)
		-- the ring of lights
		local ring = p.lists.propeller
		ring.spin, ring.axis = "Propeller", Y
		drum(ring, "Steel", v3(0, 0.08, 0), Y, 8.35, 0.2, "Propeller")
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			local s = ball(
				ring,
				if i % 2 == 0 then "LightA" else "LightB",
				v3(0.3, 0.3, 0.3),
				at(math.sin(a) * 4.14, 0.08, math.cos(a) * 4.14),
				"Light" .. i
			)
			if i % 5 > 2 then
				s.detail = true
			end
		end
		ring.spin, ring.axis = nil, nil
		-- hover drive
		drum(e, "Steel", v3(0, -0.66, 0), Y, 3.6, 0.3)
		drum(e, "Burnt", v3(0, -0.84, 0), Y, 2.8, 0.26)
		spare(e, function()
			drum(e, "Dark", v3(0, -0.96, 0), Y, 2.3, 0.06)
		end)
		flame(p, 1, v3(0, -1.0, 0), Vector2.new(2.1, 2.1), 1.5, -Y)
		for _, side in SIDES do
			local list = p.lists[if side < 0 then "wingL" else "wingR"]
			-- ray cannons in slim pods
			block(list, "Trim", v3(1.2, 0.22, 0.9), at(side * 3.9, 0.16, 0.3))
			rod(list, "Team", v3(side * 4.55, 0.16, -0.7), v3(side * 4.55, 0.16, 1.4), 0.56)
			ball(list, "Team", v3(0.56, 0.56, 1.3), at(side * 4.55, 0.16, 1.4))
			rod(list, "Brass", v3(side * 4.55, 0.16, -0.7), v3(side * 4.55, 0.16, -2.1), 0.2)
			for k = 0, 1 do
				drum(list, "Steel", v3(side * 4.55, 0.16, -1.1 - k * 0.42), Z, 0.44 - k * 0.1, 0.07)
			end
			list.keep = true -- not in the meshes: one lamp, and one stripe or two
			spare(list, function()
				ball(list, "Lamp", v3(0.2, 0.2, 0.3), at(side * 4.55, 0.16, -2.15))
			end)
			stripes(p, function(o, wide)
				drum(list, "Stripe", v3(side * 4.55, 0.16, 0.5 + o), Z, 0.64, wide)
			end)
			list.keep = false
			-- tail fins, so you see which way it goes
			tri(t, "Team", v3(side * 1.7, 0.4, 3.7), v3(side * 1.5, 0.45, 1.9), v3(side * 2.2, 2.1, 4.1), 0.12)
			tri(t, "Team", v3(side * 1.7, 0.4, 3.7), v3(side * 1.78, 0.4, 4.3), v3(side * 2.2, 2.1, 4.1), 0.12)
			spare(t, function()
				rod(t, "Trim", v3(side * 2.2, 2.1, 3.7), v3(side * 2.2, 2.1, 4.5), 0.14)
			end)
			-- landing legs
			late(w, function()
				rod(w, "Steel", v3(side * 1.9, -0.5, -1.2), v3(side * 2.4, -1.3, -1.5), 0.12)
			end)
			drum(w, "Trim", v3(side * 2.42, -1.34, -1.52), Y, 0.6, 0.1)
		end
		late(w, function()
			rod(w, "Steel", v3(0, -0.5, 2.1), v3(0, -1.3, 2.6), 0.12)
		end)
		drum(w, "Trim", v3(0, -1.34, 2.63), Y, 0.6, 0.1)
		block(t, "Trim", v3(1.2, 0.2, 0.5), at(0, 0.2, 3.95)) -- vent between the fins
		wingMarks(p, v3(4.85, 0.16, 0.8), v3(4.55, 0.16, -2.2), 0.7, 0.4)
		spot(p, v3(2.42, 0.72, 1.28), 0.9, 0.08, 1.2)
		drum(c, "Dark", v3(0, 1.06, 0), Y, 2.5, 0.1)
		ace(p, 1.6, 0, 1.0)
		c.keep = true
		ball(c, "Canopy", v3(2.7, 2.5, 2.7), at(0, 1.02, 0))
		c.keep = false
		spare(c, function()
			for _, k in SIDES do
				ball(c, "Frame", v3(2.74, 2.54, 0.07), at(0, 1.02, 0) * CFrame.Angles(0, k * rad(45), 0))
			end
		end)
		p.marks.Tail = v3(0, 0.3, 4.2)
		p.marks.Special = v3(0, -1.1, 0)
		p.plate = Vector2.new(0.2, 1.6)
		p.dial = v3(0, 1.4, 1.9)
		return p
	end
end

return Jets
