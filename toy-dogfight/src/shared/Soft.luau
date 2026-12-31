--!strict
-- The soft kit: rounded meshes in place of Roblox's sharp Block, Cylinder and Wedge (docs/SMOOTH.md, layer 1).
--   Soft.make(shape, size, scale?, material?) -> a MeshPart of that size, or nil: use the plain part
--   Soft.folder(root)               -> swaps every part under root that gains by it; call it once, when all of it is built
--   Soft.swap(part, scale?)         -> the soft one in its place with everything it had, or the part itself
--   Soft.joints(boxes)              -> which boxes lie flush against each other and must stay sharp, or a groove would show
-- Stretching a rounded box stretches its corners, so there is one mesh per class of proportions: for x, y and z one letter, the
-- share of that side which is round. Shapes: tools/blender/soft/kit.py. Ids: assets/ids.json (soft_*). Without them all stays plain.
-- Opt out: attribute Sharp = true on a part or on any folder or model above it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent.Config.Models)
local Round = require(script.Parent.Round)
local Rounds = require(script.Parent.Config.Rounds)

local Soft = {}

export type Shape = "Block" | "Cyl" | "Wedge" | "Ball"
export type Box = { cf: CFrame, size: Vector3, color: Color3, material: Enum.Material }
type Class = { key: string, x: number, y: number, z: number, fine: boolean?, small: boolean? } -- round shares

-- How big a part has to be in studs: its longest side, its middle side, its thinnest side
Soft.Room = { long = 1.2, mid = 0.5, thin = 0.12 } -- seen from a flying plane
Soft.Model = { long = 0.4, mid = 0.16, thin = 0.06 } -- planes, targets, the workshop
Soft.Film = { long = 0.1, mid = 0.05, thin = 0.015 } -- film sets, the lens stands close
export type Scale = { long: number, mid: number, thin: number }

local BOX: { [string]: number } = { S = 0.012, M = 0.045, L = 0.2 }
local BAR, PLATE = 0.28, 0.4 -- L of a box that is round along two sides (a bar), or one (a board: its whole edge is a curve)
local DRUM: { [string]: number } = { M = 0.045, L = 0.17 }
local WEDGE: { [string]: number } = { S = 0.02, M = 0.04, L = 0.1 }
-- The widest curve in studs. A fifth of a parcel would make it a loaf of bread: what is folded, sawn, cut or laid keeps straight sides
-- and a narrow edge at any size, what is moulded or stuffed may be rounder. Material not known: straight once it is big.
local ROUND, STRAIGHT_CAP, CRISP = 1.1, 0.5, 0.05 -- CRISP: share of the thinnest side
local CUT: { [Enum.Material]: number } = {
	[Enum.Material.Cardboard] = CRISP,
	[Enum.Material.Brick] = CRISP,
	[Enum.Material.Concrete] = CRISP,
	[Enum.Material.Slate] = CRISP,
	[Enum.Material.Wood] = 1,
	[Enum.Material.WoodPlanks] = 1,
	[Enum.Material.Metal] = 1,
	[Enum.Material.DiamondPlate] = 1,
	[Enum.Material.CorrodedMetal] = 1,
}
local FLAT = 0.25 -- thinner than this share of its middle side: a tile, a board
local WALL_LONG, WALL_WIDE = 60, 22 -- walls, floors, ceilings: their edges meet others
local BIG = 14 -- a drum wider than this gets the finer mesh, and so does any in a film
local SMALL = 2.5 -- a drum thinner and shorter than this: twelve sides are round enough
local BALL: { [string]: number } = { S = 2, M = 8 } -- up to this long; larger balls stay Roblox's own
local NEAR = 0.76 -- models are looked at in the workshop too: there only much smaller ones are coarse
local ROOMY = 2.15 -- a ball in a room may be this much larger than BALL before it gets the finer mesh
local ROD = 6 -- longer than this many diameters: nobody sees the ends
local TOUCH, FLUSH = 0.06, 0.04
local CLAD, CORE = 4, 3 -- so many boards nailed on over the edges of a box this thick: behind them round corners would leave holes

local KIT: { [string]: { Class } } = { Block = {}, Cyl = {}, Wedge = {}, Ball = {} }
for key, info in Data.Meshes do
	if info.set == "soft" then
		local a, b, c = string.sub(info.slot, 1, 1), string.sub(info.slot, 2, 2), string.sub(info.slot, 3, 3)
		if info.piece == "box" then
			local _, n = string.gsub(info.slot, "L", "")
			local l = if n == 1 then PLATE elseif n == 2 then BAR else BOX.L
			local function share(letter: string): number
				return if letter == "L" then l else BOX[letter]
			end
			table.insert(KIT.Block, { key = key, x = share(a), y = share(b), z = share(c) })
		elseif info.piece == "drum" then
			table.insert(KIT.Cyl, { key = key, x = BOX[a], y = DRUM[b], z = DRUM[b], fine = c == "F", small = c == "S" })
		elseif info.piece == "round" then
			continue -- Config/Rounds
		elseif info.piece == "ball" then
			table.insert(KIT.Ball, { key = key, x = BALL[a], y = 0, z = 0 })
		else
			table.insert(KIT.Wedge, { key = key, x = BOX[a], y = WEDGE[b], z = WEDGE[c] })
		end
	end
end
for _, list in KIT do
	table.sort(list, function(p: Class, q: Class): boolean
		return p.key < q.key
	end)
end

-- Classes --------------------------------------------------------------------------------------------------------------------

local function order(size: Vector3): (number, number, number) -- thin, middle, long
	local thin, long = math.min(size.X, size.Y, size.Z), math.max(size.X, size.Y, size.Z)
	return thin, size.X + size.Y + size.Z - thin - long, long
end

local function off(share: number, side: number, want: number, thin: number): number
	local e = math.log(share * side / want)
	if side <= thin * 1.01 then
		return math.abs(e) * 1.2
	end
	return if e > 0 then math.max(e - 0.8, 0) else -e -- a wider curve along a wide side still looks right
end

-- The mesh for a part of this shape and size, or nil when the plain one is better. Does not look whether the mesh is there.
function Soft.class(shape: Shape, size: Vector3, scale: Scale?, material: Enum.Material?): string?
	local s: Scale = scale or Soft.Model
	local thin, mid, long = order(size)
	local bead = shape == "Ball" and s == Soft.Room -- the coarse ball is lighter than Roblox's own, so small ones gain most
	if not bead and (long < s.long or mid < s.mid or thin < s.thin) then
		return nil
	end
	if shape == "Ball" then
		local near = if s == Soft.Room then ROOMY else NEAR
		local pick: string?, reach = nil, math.huge
		for _, c in KIT.Ball do
			if s ~= Soft.Film and long <= c.x * near and c.x < reach then
				pick, reach = c.key, c.x
			end
		end
		return pick
	end
	local want: number
	if shape == "Cyl" then
		if size.X > size.Y * ROD then
			return nil
		end
		want = math.min(0.2 * size.X, 0.12 * size.Y, 1.1)
	elseif shape == "Wedge" then
		want = math.min(0.2 * size.X, 0.08 * math.min(size.Y, size.Z), 1.1)
	else
		if long > WALL_LONG and mid > WALL_WIDE then
			return nil
		end
		-- a cube gets a fifth, a bar a quarter, a board all it has: only then does its edge catch light from across a room
		local cut = if material then CUT[material] else 1
		local cap = if cut then STRAIGHT_CAP else ROUND
		want = math.min((if mid > thin * 2.5 then 0.38 elseif long > mid * 2.5 then 0.27 else 0.2) * thin, (cut or 1) * thin, cap)
	end
	local best: string?, least = nil, math.huge
	local fine = shape == "Cyl" and (s == Soft.Film or size.Y > BIG)
	local small = if shape == "Cyl" then s ~= Soft.Film and long < SMALL * (if s == Soft.Room then 1 else NEAR) else false
	for _, c in KIT[shape] do
		if (c.fine and not fine) or (c.small or false) ~= small then
			continue
		end
		local e = math.max(off(c.x, size.X, want, thin), off(c.y, size.Y, want, thin), off(c.z, size.Z, want, thin))
		if e < least or (c.fine and e <= least) then
			best, least = c.key, e
		end
	end
	return best
end

-- Meshes ---------------------------------------------------------------------------------------------------------------------

local home: Instance? = nil
local function template(key: string): MeshPart?
	home = home or ReplicatedStorage:FindFirstChild("ToyMeshes")
	local found = if home then home:FindFirstChild(key) else nil
	return if found and found:IsA("MeshPart") then found else nil
end

function Soft.make(shape: Shape, size: Vector3, scale: Scale?, material: Enum.Material?): MeshPart?
	local key = Soft.class(shape, size, scale, material)
	local from = if key then template(key) else nil
	if not from then
		return nil
	end
	local part = from:Clone()
	part.Name, part.Size = "Part", size
	return part
end

-- Parts that are there already ---------------------------------------------------------------------------------------------------

function Soft.shapeOf(part: BasePart): Shape?
	if part:IsA("WedgePart") then
		return "Wedge"
	elseif part:IsA("Part") then
		local mesh = part:FindFirstChildWhichIsA("DataModelMesh")
		if mesh then -- an egg
			return if mesh:IsA("SpecialMesh")
					and mesh.MeshType == Enum.MeshType.Sphere
					and mesh.Scale == Vector3.one
					and mesh.Offset == Vector3.zero
				then "Ball"
				else nil
		end
		return if part.Shape == Enum.PartType.Block
			then "Block"
			elseif part.Shape == Enum.PartType.Cylinder then "Cyl"
			elseif part.Shape == Enum.PartType.Ball then "Ball"
			else nil
	end
	return nil
end

local function plainOnly(part: BasePart, shape: Shape): boolean
	if part.Transparency > 0.97 or (part.CanQuery and shape ~= "Block") or part:GetAttribute("Sharp") then
		return true -- unseen; or what planes hit has to stay exactly as it is, and a mesh is solid as a box
	end
	if part.Material == Enum.Material.Neon and shape ~= "Ball" then
		return true -- light has no edges
	end
	for _, child in part:GetChildren() do
		if child:IsA("FaceInstance") or child:IsA("SurfaceGui") or child:IsA("JointInstance") then
			return true -- a picture on one side
		end
	end
	return false
end

local function replace(part: BasePart, shape: Shape, scale: Scale): BasePart
	local new = Soft.make(shape, part.Size, scale, part.Material)
	if not new then
		return part
	end
	new.Name, new.CFrame, new.Color, new.Material, new.MaterialVariant =
		part.Name, part.CFrame, part.Color, part.Material, part.MaterialVariant
	new.Transparency, new.Reflectance, new.CastShadow = part.Transparency, part.Reflectance, part.CastShadow
	new.Anchored, new.Massless, new.CanCollide, new.CanTouch, new.CanQuery =
		part.Anchored, part.Massless, part.CanCollide, part.CanTouch, part.CanQuery
	for name, value in part:GetAttributes() do
		new:SetAttribute(name, value)
	end
	for _, tag in part:GetTags() do
		new:AddTag(tag)
	end
	for _, child in part:GetChildren() do
		if not child:IsA("DataModelMesh") then
			child.Parent = new
		end
	end
	local parent = part.Parent
	new.Parent = parent
	local above: Instance? = parent
	while above do -- a part can also hold a model further up: the block tower by its first block
		if above:IsA("Model") and above.PrimaryPart == part then
			above.PrimaryPart = new
		end
		above = above.Parent
	end
	part:Destroy()
	return new
end

function Soft.swap(part: BasePart, scale: Scale?): BasePart
	local shape = Soft.shapeOf(part)
	if not shape or plainOnly(part, shape) then
		return part
	end
	return replace(part, shape, scale or Soft.Model)
end

-- Joints: two boxes that touch and whose sides run on in one plane. Rounded, a groove would cut through what should be one wall,
-- one board, one floor. Blocks of different colours that are not flat (toy bricks) may have their groove. The same for the core of a
-- crate or cabinet: boards all over it hide its edges.

local CURVE, CURVED, STRAIGHT = 0.12, math.cos(math.rad(42)), math.cos(math.rad(1)) -- how near the ends of two segments lie, how far one is turned

local function cell(x: number, y: number, z: number): number
	return (x * 4096 + y) * 4096 + z
end

type Side = { box: number, axis: number, sign: number, at: number }

function Soft.joints(boxes: { Box }): { [number]: boolean }
	local out: { [number]: boolean } = {}
	local bins: { [number]: { Side } } = {}
	local axes: { { Vector3 } } = {}
	local half: { { number } } = {}
	for i, b in boxes do
		local s = b.size / 2
		axes[i], half[i] = { b.cf.XVector, b.cf.YVector, b.cf.ZVector }, { s.X, s.Y, s.Z }
		for a = 1, 3 do
			local n = axes[i][a]
			local flip = if math.abs(n.X) > 0.01 then n.X < 0 elseif math.abs(n.Y) > 0.01 then n.Y < 0 else n.Z < 0
			if flip then
				n = -n
			end
			local dir = (math.round(n.X * 30) * 100 + math.round(n.Y * 30) + 50) * 100 + math.round(n.Z * 30) + 50
			local mid = n:Dot(b.cf.Position)
			for sign = -1, 1, 2 do
				local at = mid + sign * half[i][a]
				local key = dir * 100000 + math.floor(at * 10)
				local list = bins[key]
				if not list then
					list = {}
					bins[key] = list
				end
				table.insert(list, { box = i, axis = a, sign = sign, at = at })
			end
		end
	end

	local function flat(i: number): boolean
		local thin, mid = order(boxes[i].size)
		return thin < mid * FLAT
	end
	local clad: { [number]: number } = {}
	local function cover(i: number, over: boolean)
		if over then
			clad[i] = (clad[i] or 0) + 1
			if clad[i] >= CLAD and math.min(half[i][1], half[i][2], half[i][3]) > CORE / 2 then
				out[i] = true
			end
		end
	end
	local function meets(p: Side, q: Side)
		local i, j = p.box, q.box
		if (out[i] and out[j]) or i == j or math.abs(p.at - q.at) > TOUCH then
			return
		end
		local a, b = boxes[i], boxes[j]
		local d = b.cf.Position - a.cf.Position
		local level, overA, overB = false, false, false
		for t = 1, 3 do
			if t ~= p.axis then
				local dir = axes[i][t]
				local across = 0 -- half of b along this side of a: only when they are square to each other
				for k = 1, 3 do
					local c = math.abs(axes[j][k]:Dot(dir))
					if c > 0.999 then
						across = half[j][k]
					end
				end
				local gap, h = d:Dot(dir), half[i][t]
				if across == 0 or math.abs(gap) > h + across - TOUCH then
					return
				end
				overA = overA or math.abs(gap) + across > h - FLUSH -- b reaches the edge of a
				overB = overB or math.abs(gap) + h > across - FLUSH
				level = level or math.abs(gap + across - h) < FLUSH or math.abs(gap - across + h) < FLUSH
			end
		end
		cover(i, overA and flat(j))
		cover(j, overB and flat(i))
		if level and ((a.material == b.material and a.color == b.color) or (flat(i) and flat(j))) then
			out[i], out[j] = true, true
		end
	end
	for key, list in bins do
		local after = bins[key + 1]
		for n, p in list do
			for m = n + 1, #list do
				if list[m].sign ~= p.sign then
					meets(p, list[m])
				end
			end
			if after then
				for _, q in after do
					if q.sign ~= p.sign then
						meets(p, q)
					end
				end
			end
		end
	end

	-- Staves of a ring, segments of a curve: the same box again, a little turned, end to end
	local ends: { [number]: { Side } } = {}
	local function spot(side: Side): Vector3
		return boxes[side.box].cf.Position + axes[side.box][side.axis] * side.at
	end
	local function bend(o: Side, i: number, p: Vector3, n: Vector3, reach: number): boolean
		local b, c = boxes[i], boxes[o.box]
		if o.box == i or (out[i] and out[o.box]) or c.color ~= b.color or (c.size - b.size).Magnitude > 0.05 * b.size.Magnitude then
			return false
		end
		local turn = -n:Dot(axes[o.box][o.axis] * o.sign)
		return turn > CURVED and turn < STRAIGHT and (spot(o) - p).Magnitude < reach
	end
	for i, b in boxes do
		for a = 1, 3 do
			for sign = -1, 1, 2 do
				local side: Side = { box = i, axis = a, sign = sign, at = sign * half[i][a] }
				local p, n = spot(side), axes[i][a] * sign
				local reach = math.clamp((b.size.X + b.size.Y + b.size.Z - 2 * half[i][a]) * CURVE, 0.05, 1)
				local lo, hi = (p - Vector3.one * reach) / 2, (p + Vector3.one * reach) / 2
				for x = math.floor(lo.X), math.floor(hi.X) do
					for y = math.floor(lo.Y), math.floor(hi.Y) do
						for z = math.floor(lo.Z), math.floor(hi.Z) do
							for _, o in ends[cell(x, y, z)] or {} do
								if o.axis == a and bend(o, i, p, n, reach) then
									out[i], out[o.box] = true, true
								end
							end
						end
					end
				end
				local at = cell(math.floor(p.X / 2), math.floor(p.Y / 2), math.floor(p.Z / 2))
				local list = ends[at] or {}
				ends[at] = list
				table.insert(list, side)
			end
		end
	end
	return out
end

Soft.trace = nil :: ((BasePart, Round.Group) -> ())? -- tools listen here: every ring, hose and shade that is still drawn from parts

-- One of the round meshes by name, whole: what a builder asks for that cannot be drawn from parts. nil: not uploaded yet
function Soft.piece(slot: string): MeshPart?
	local from = template("soft_round_" .. slot)
	return if from then from:Clone() else nil
end

local function roundMesh(group: Round.Group): (MeshPart?, CFrame, Vector3)
	local wish = Round.describe(group)
	local best: MeshPart?, least, info = nil, 1, nil :: any
	if wish then
		for slot, one in Rounds do
			if one.kind == wish.kind then
				local off = Round.off(one.kind, wish.sig, one.sig)
				local mesh = if off < least then template("soft_round_" .. slot) else nil
				if mesh then
					best, least, info = mesh, off, one
				end
			end
		end
	end
	if not best or not wish then
		return nil, CFrame.identity, Vector3.zero
	end
	return best:Clone(), wish.cf * CFrame.new(info.center * wish.unit), info.size * wish.unit
end

-- Rings, hoses and shades that still are straight pieces: one smooth mesh instead. What planes hit stays, unseen.
local function rounds(root: Instance): number
	local parts: { BasePart }, items: { Round.Item } = {}, {}
	local function walk(at: Instance)
		if at:GetAttribute("Sharp") then
			return
		end
		if at:IsA("Part") then
			local shape = Soft.shapeOf(at)
			if (shape == "Cyl" or shape == "Ball") and at.Transparency < 0.97 then
				table.insert(parts, at)
				table.insert(items, { cf = at.CFrame, size = at.Size, color = at.Color, material = at.Material, ball = shape == "Ball" })
			end
		else
			for _, child in at:GetChildren() do
				walk(child)
			end
		end
	end
	walk(root)
	local n = 0
	for _, group in Round.find(items) do
		local first = parts[group.parts[1]]
		local busy = false
		for _, i in group.parts do
			local p = parts[i]
			local model = p.Parent
			busy = busy
				or model ~= first.Parent
				or p.Transparency ~= first.Transparency
				or #p:GetChildren() > 0
				or (model and model:IsA("Model") and model.PrimaryPart == p)
		end
		if busy then
			continue
		end
		local trace = Soft.trace
		if trace then
			trace(first, group)
		end
		local mesh, cf, size = roundMesh(group)
		if not mesh then
			continue
		end
		n += 1
		mesh.Name, mesh.CFrame, mesh.Size = first.Name, cf, size
		mesh.Color, mesh.Material, mesh.Reflectance, mesh.Transparency = first.Color, first.Material, first.Reflectance, first.Transparency
		mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.Massless = true, false, false, false, true
		for name, value in first:GetAttributes() do
			mesh:SetAttribute(name, value)
		end
		local shadow = false
		local parent = first.Parent
		for _, i in group.parts do
			local p = parts[i]
			shadow = shadow or p.CastShadow
			if p.CanQuery then
				p.Transparency, p.Reflectance, p.CastShadow = 1, 0, false
				p.Material, p.Name = Enum.Material.SmoothPlastic, "Solid"
				mesh:SetAttribute("Holds", true) -- planes hit what it stands for: client/Lighten leaves it
			else
				p:Destroy()
			end
		end
		mesh.CastShadow = shadow
		mesh.Parent = parent
	end
	return n
end

-- Everything under root at once. Returns how many parts it changed. Nobody may hold on to the old parts.
function Soft.folder(root: Instance, scale: Scale?): number
	if not template("soft_box_LLL") then
		return 0
	end
	local s: Scale = scale or Soft.Room
	local n = rounds(root)
	local parts: { BasePart }, shapes: { Shape }, boxes: { Box }, slot: { number } = {}, {}, {}, {}
	local function walk(at: Instance)
		if at:GetAttribute("Sharp") then
			return
		end
		if at:IsA("BasePart") then
			local shape = Soft.shapeOf(at)
			if shape and not plainOnly(at, shape) then
				table.insert(parts, at)
				table.insert(shapes, shape)
				if shape == "Block" then
					table.insert(boxes, { cf = at.CFrame, size = at.Size, color = at.Color, material = at.Material })
					slot[#parts] = #boxes
				end
			end
		else
			for _, child in at:GetChildren() do
				walk(child)
			end
		end
	end
	walk(root)
	local stay = Soft.joints(boxes)
	for i, part in parts do
		if not (slot[i] and stay[slot[i]]) and replace(part, shapes[i], s) ~= part then
			n += 1
		end
	end
	return n
end

return Soft
