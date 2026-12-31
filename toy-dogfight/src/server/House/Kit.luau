--!strict
-- Building tools for the house: a "pen" that draws anchored parts in its own local space.
-- Everything is decoration (planes fly through it) unless it is drawn with q = true.
export type Look = { c: Color3, m: Enum.Material, r: number?, t: number? }
export type Opts = {
	q: boolean?, -- blocks planes and shots
	shadow: boolean?, -- default: only parts longer than 7 studs
	name: string?,
	c: Color3?, -- recolour the look
	light: boolean?, -- tint with the room's owner (attribute RoomLight)
}

local Sculpt = require(game:GetService("ReplicatedStorage").Shared.Sculpt)

local v3 = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material

local Kit = {}
Kit.__index = Kit

export type Kit = typeof(setmetatable({} :: { parent: Instance, cf: CFrame, room: string, rng: Random }, Kit))

Kit.L = {
	-- paint and plaster
	sage = { c = rgb(126, 152, 142), m = M.Wood },
	sageDark = { c = rgb(86, 108, 100), m = M.Wood },
	sageIn = { c = rgb(98, 122, 114), m = M.Wood },
	bottle = { c = rgb(68, 96, 86), m = M.Wood },
	cream = { c = rgb(222, 212, 190), m = M.SmoothPlastic },
	white = { c = rgb(224, 219, 206), m = M.SmoothPlastic },
	putty = { c = rgb(178, 167, 146), m = M.Plaster },
	ceiling = { c = rgb(206, 198, 182), m = M.Plaster },
	ochre = { c = rgb(198, 164, 112), m = M.Plaster },
	forest = { c = rgb(104, 132, 112), m = M.Plaster },
	base = { c = rgb(78, 108, 98), m = M.Wood }, -- kitchen base units, two tones with sage above
	forestTrim = { c = rgb(80, 106, 92), m = M.Wood },
	outside = { c = rgb(150, 108, 84), m = M.Brick },
	-- wood
	oak = { c = rgb(168, 116, 70), m = M.Wood, r = 0.04 },
	oakLight = { c = rgb(205, 160, 106), m = M.Wood, r = 0.03 },
	oakDark = { c = rgb(118, 78, 50), m = M.Wood, r = 0.03 },
	walnut = { c = rgb(126, 84, 58), m = M.Wood, r = 0.08 },
	mahogany = { c = rgb(140, 72, 48), m = M.Wood, r = 0.1 },
	beam = { c = rgb(116, 82, 58), m = M.Wood },
	-- metal
	copper = { c = rgb(206, 118, 82), m = M.Metal, r = 0.28 },
	copperDark = { c = rgb(158, 78, 50), m = M.Metal, r = 0.15 },
	brass = { c = rgb(222, 178, 84), m = M.Metal, r = 0.25 },
	steel = { c = rgb(186, 192, 196), m = M.Metal, r = 0.25 },
	iron = { c = rgb(66, 64, 62), m = M.Metal, r = 0.06 },
	galv = { c = rgb(166, 172, 174), m = M.DiamondPlate, r = 0.1 },
	ductCopper = { c = rgb(168, 104, 74), m = M.Metal, r = 0.14 },
	duct = { c = rgb(172, 178, 180), m = M.Metal, r = 0.18 },
	enamel = { c = rgb(56, 60, 62), m = M.SmoothPlastic, r = 0.16 },
	black = { c = rgb(42, 41, 43), m = M.SmoothPlastic, r = 0.08 },
	-- stone and clay
	marble = { c = rgb(212, 208, 200), m = M.Marble, r = 0.12 },
	marbleBlack = { c = rgb(98, 88, 78), m = M.Marble, r = 0.14 },
	marbleTile = { c = rgb(216, 204, 180), m = M.Marble, r = 0.12 },
	slate = { c = rgb(98, 96, 96), m = M.Slate },
	brick = { c = rgb(150, 82, 62), m = M.Brick },
	soot = { c = rgb(96, 74, 62), m = M.Brick },
	tile = { c = rgb(220, 216, 204), m = M.SmoothPlastic, r = 0.14 },
	grout = { c = rgb(176, 172, 162), m = M.Concrete },
	china = { c = rgb(226, 222, 212), m = M.SmoothPlastic, r = 0.14 },
	chinaBlue = { c = rgb(58, 88, 158), m = M.SmoothPlastic, r = 0.1 },
	terracotta = { c = rgb(182, 96, 62), m = M.Concrete },
	soil = { c = rgb(84, 62, 46), m = M.Ground },
	-- soft things
	leather = { c = rgb(158, 88, 48), m = M.Leather, r = 0.05 },
	leatherDark = { c = rgb(136, 78, 48), m = M.Leather },
	-- cloth: never Roblox's Fabric, which draws light colours nearly black with lines like planks (seen in Studio)
	velvet = { c = rgb(92, 136, 118), m = M.SmoothPlastic },
	mustard = { c = rgb(214, 160, 54), m = M.SmoothPlastic },
	linen = { c = rgb(214, 205, 186), m = M.SmoothPlastic },
	check = { c = rgb(84, 116, 164), m = M.SmoothPlastic },
	curtain = { c = rgb(196, 170, 118), m = M.SmoothPlastic },
	plum = { c = rgb(102, 72, 80), m = M.Carpet },
	navy = { c = rgb(60, 78, 114), m = M.Carpet },
	ochreWool = { c = rgb(182, 140, 78), m = M.Carpet },
	wool = { c = rgb(228, 212, 176), m = M.Carpet },
	-- plants, glass, light
	leaf = { c = rgb(74, 132, 62), m = M.SmoothPlastic },
	leafDark = { c = rgb(46, 98, 56), m = M.SmoothPlastic },
	glass = { c = rgb(206, 224, 230), m = M.SmoothPlastic, t = 0.9 }, -- window panes: Roblox's Glass hides everything see-through behind it (rainbow, sun shafts)
	glassJar = { c = rgb(206, 224, 226), m = M.Glass, t = 0.6, r = 0.08 },
	warm = { c = rgb(255, 214, 150), m = M.Neon },
	bulb = { c = rgb(255, 236, 200), m = M.Neon },
	ember = { c = rgb(255, 120, 40), m = M.Neon },
	shade = { c = rgb(250, 228, 184), m = M.Neon },
	-- toys
	red = { c = rgb(206, 52, 44), m = M.SmoothPlastic, r = 0.06 },
	blue = { c = rgb(52, 104, 190), m = M.SmoothPlastic, r = 0.06 },
	yellow = { c = rgb(244, 196, 62), m = M.SmoothPlastic, r = 0.06 },
	green = { c = rgb(78, 156, 82), m = M.SmoothPlastic, r = 0.06 },
} :: { [string]: Look }

function Kit.new(parent: Instance, room: string): Kit
	return setmetatable({ parent = parent, cf = CFrame.identity, room = room, rng = Random.new(#room * 977 + 11) }, Kit)
end

-- A child model, optionally with its own local space.
function Kit.group(self: Kit, name: string, at: (CFrame | Vector3)?): Kit
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = self.parent
	local cf = self.cf
	if typeof(at) == "Vector3" then
		cf *= CFrame.new(at)
	elseif at then
		cf *= at :: CFrame
	end
	return setmetatable({ parent = model :: Instance, cf = cf, room = self.room, rng = self.rng }, Kit)
end

-- This model is the household thing `id` of Layout.Smash: clients hide it while it is broken.
function Kit.smash(self: Kit, id: string): Kit
	self.parent:SetAttribute("Smash", id)
	return self
end

-- Pure dressing: the client may take this model out of the world on low graphics. Never solid things.
function Kit.fine(self: Kit): Kit
	self.parent:AddTag("Fine")
	return self
end

-- The same model, another local space.
function Kit.at(self: Kit, at: CFrame | Vector3): Kit
	local offset = if typeof(at) == "Vector3" then CFrame.new(at) else at :: CFrame
	return setmetatable({ parent = self.parent, cf = self.cf * offset, room = self.room, rng = self.rng }, Kit)
end

-- Local space for a wall: +z comes out of the wall into the room, +y up, +x to the right when you face the wall's back.
function Kit.wallFrame(origin: Vector3, out: Vector3): CFrame
	return CFrame.fromMatrix(origin, Vector3.new(0, 1, 0):Cross(out), Vector3.yAxis, out)
end

local function finish(self: Kit, part: BasePart, size: Vector3, cf: CFrame, look: Look, opts: Opts?): BasePart
	local o: Opts = opts or {}
	part.Size = size
	part.CFrame = self.cf * cf
	part.Color = o.c or look.c
	part.Material = look.m
	part.Reflectance = look.r or 0
	part.Transparency = look.t or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = o.q == true
	local shadow = o.shadow
	if shadow == nil then
		shadow = math.max(size.X, size.Y, size.Z) > 7 and look.m ~= M.Neon and look.m ~= M.Glass
	end
	part.CastShadow = shadow :: boolean
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Name = o.name or "Part"
	if o.light then
		part:SetAttribute("RoomLight", self.room)
	end
	part.Parent = self.parent
	return part
end

local function toCF(at: CFrame | Vector3): CFrame
	return if typeof(at) == "Vector3" then CFrame.new(at) else at :: CFrame
end

function Kit.box(self: Kit, size: Vector3, at: CFrame | Vector3, look: Look, opts: Opts?): BasePart
	return finish(self, Instance.new("Part"), size, toCF(at), look, opts)
end

-- Box from corner to corner.
function Kit.span(self: Kit, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, look: Look, opts: Opts?): BasePart
	local a, b = v3(math.min(x0, x1), math.min(y0, y1), math.min(z0, z1)), v3(math.max(x0, x1), math.max(y0, y1), math.max(z0, z1))
	return finish(self, Instance.new("Part"), b - a, CFrame.new((a + b) / 2), look, opts)
end

-- The finished mesh of this thing, where it is loaded, instead of the parts drawn so far (Shared/Sculpt). at: where its origin is here.
function Kit.mark(self: Kit): number
	return Sculpt.mark(self.parent)
end
function Kit.sculpt(self: Kit, set: string, piece: string, at: (CFrame | Vector3)?, opts: Sculpt.Opts?): BasePart?
	local own = if at then toCF(at :: CFrame) else CFrame.identity
	return Sculpt.over(self.parent, set, piece, self.cf * own, opts)
end
-- Takes the parts since `from` away, but not what planes hit: for things whose mesh is put somewhere else
function Kit.strip(self: Kit, from: number, keep: { string }?)
	Sculpt.strip(self.parent, from, keep)
end

-- Upright cylinder standing on `base`.
function Kit.cyl(self: Kit, base: Vector3, radius: number, height: number, look: Look, opts: Opts?): BasePart
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	return finish(
		self,
		part,
		v3(height, radius * 2, radius * 2),
		CFrame.new(base + v3(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		look,
		opts
	)
end

-- Midway between a and b, looking at b. (CFrame.lookAt, written out: the headless test runtime gets lookAt wrong.)
function Kit.along(a: Vector3, b: Vector3): CFrame
	local forward = (b - a).Unit
	local up = if math.abs(forward.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local right = forward:Cross(up).Unit
	return CFrame.fromMatrix((a + b) / 2, right, right:Cross(forward), -forward)
end
local along = Kit.along

-- Round bar from a to b.
function Kit.rod(self: Kit, a: Vector3, b: Vector3, radius: number, look: Look, opts: Opts?): BasePart
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	return finish(self, part, v3((b - a).Magnitude, radius * 2, radius * 2), along(a, b) * CFrame.Angles(0, math.pi / 2, 0), look, opts)
end

-- Square bar from a to b, `w` wide and `h` high.
function Kit.bar(self: Kit, a: Vector3, b: Vector3, w: number, h: number, look: Look, opts: Opts?): BasePart
	return finish(self, Instance.new("Part"), v3(w, h, (b - a).Magnitude), along(a, b), look, opts)
end

function Kit.ball(self: Kit, at: Vector3, radius: number, look: Look, opts: Opts?): BasePart
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	return finish(self, part, Vector3.one * radius * 2, CFrame.new(at), look, opts)
end

local PLAIN: { [Enum.Material]: boolean } = { [M.Neon] = true, [M.Glass] = true, [M.SmoothPlastic] = true, [M.LeafyGrass] = true }
-- Egg shape: any size on each axis.
function Kit.egg(self: Kit, size: Vector3, at: CFrame | Vector3, look: Look, opts: Opts?): BasePart
	local part = finish(self, Instance.new("Part"), size, toCF(at), look, opts)
	if not PLAIN[look.m] then
		part.Material = M.SmoothPlastic -- cloth, wood or sand stretched over a sphere mesh looks like carved wood
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Wedge: slope rises towards +z of its frame.
function Kit.wedge(self: Kit, size: Vector3, at: CFrame | Vector3, look: Look, opts: Opts?): BasePart
	return finish(self, Instance.new("WedgePart"), size, toCF(at), look, opts)
end

-- Turned shape: a stack of cylinders. profile = { {radius, height}, ... } from the bottom up.
function Kit.lathe(self: Kit, base: Vector3, profile: { { number } }, look: Look, opts: Opts?)
	local y = 0
	for _, p in profile do
		self:cyl(base + v3(0, y, 0), p[1], p[2], look, opts)
		y += p[2]
	end
end

-- A light that hangs below its bulb and does not reach the ceiling: a home's team colour up there looks like a stain.
function Kit.poolLamp(self: Kit, at: Vector3, range: number, brightness: number, color: Color3?): PointLight
	local clear: Look = { c = rgb(255, 236, 206), m = M.SmoothPlastic, t = 1 }
	return self:lamp(self:box(v3(0.4, 0.4, 0.4), at, clear, { shadow = false, name = "LampPool" }), range, brightness, color)
end

-- Hoop of straight pieces around `at` (ring lies in the frame's XY plane).
function Kit.hoop(
	self: Kit,
	at: CFrame | Vector3,
	radius: number,
	thick: number,
	count: number,
	look: Look,
	opts: Opts?,
	from: number?,
	to: number?
)
	local cf = toCF(at)
	local a0, a1 = math.rad(from or 0), math.rad(to or 360)
	local step = (a1 - a0) / count
	local length = 2 * radius * math.tan(step / 2) + thick * 0.35
	for i = 1, count do
		local a = a0 + step * (i - 0.5)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		finish(self, part, v3(length, thick, thick), cf * CFrame.Angles(0, 0, a) * CFrame.new(0, radius, 0), look, opts)
	end
end

function Kit.shade(look: Look, k: number): Look
	local c = look.c
	local function f(x: number): number
		return math.clamp(x * k, 0, 1)
	end
	return { c = Color3.new(f(c.R), f(c.G), f(c.B)), m = look.m, r = look.r, t = look.t }
end
function Kit.paint(look: Look, c: Color3): Look
	return { c = c, m = look.m, r = look.r, t = look.t }
end

-- Lights. Room lights carry RoomLight so a capture can tint them.
function Kit.lamp(self: Kit, part: BasePart, range: number, brightness: number, color: Color3?, shadows: boolean?): PointLight
	local light = Instance.new("PointLight")
	light.Range = math.min(range, 60)
	light.Brightness = brightness
	light.Color = color or rgb(255, 214, 160)
	light.Shadows = shadows == true
	if self.room ~= "None" then
		light:SetAttribute("RoomLight", self.room)
	end
	light.Parent = part
	return light
end
-- A flat wall in the frame's XY plane from z0 to z1 with rectangular holes {x0, y0, x1, y1}.
function Kit.wall(
	self: Kit,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	holes: { { number } },
	look: Look,
	opts: Opts?
)
	local cuts = { x0, x1 }
	for _, h in holes do
		table.insert(cuts, h[1])
		table.insert(cuts, h[3])
	end
	table.sort(cuts)
	local o: Opts = opts or { q = true }
	-- strips with the same gaps are merged so seams never show
	local lastKey, startX = "", x0
	local lastGaps: { { number } } = {}
	local function flush(toX: number)
		if toX - startX < 0.01 then
			return
		end
		local y = y0
		for _, g in lastGaps do
			if g[1] - y > 0.01 then
				self:span(startX, y, z0, toX, g[1], z1, look, o)
			end
			y = g[2]
		end
		if y1 - y > 0.01 then
			self:span(startX, y, z0, toX, y1, z1, look, o)
		end
	end
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		if b - a > 0.01 then
			local mid = (a + b) / 2
			local gaps: { { number } } = {}
			for _, h in holes do
				if h[1] < mid and h[3] > mid then
					table.insert(gaps, { h[2], h[4] })
				end
			end
			table.sort(gaps, function(p: { number }, q: { number })
				return p[1] < q[1]
			end)
			local key = ""
			for _, g in gaps do
				key ..= g[1] .. ":" .. g[2] .. ";"
			end
			if key ~= lastKey then
				flush(a)
				startX, lastKey, lastGaps = a, key, gaps
			end
		end
	end
	flush(x1)
end

return Kit
