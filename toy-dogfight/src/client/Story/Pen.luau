--!strict
-- Draws the small film sets of the cutscenes: anchored parts, nothing solid, real materials. Everything that moves is a Group: a list
-- of parts that is put somewhere as a whole, so that a scene can be drawn for any moment (Controllers/Cutscene).
--   local pen = Pen.new(parent, origin)         pen.at(cf) the same in another local space
--   pen.block / ball / rod / drum / tri (look, ...)  -> the part
--   local g, pen = Pen.group(parent)            drawn round the origin; g.place(cf); g.show(on)
--   local g = Pen.wrap(model)                   a finished model (a plane, a toy) as a Group
local Sculpt = require(game:GetService("ReplicatedStorage").Shared.Sculpt)
local Soft = require(game:GetService("ReplicatedStorage").Shared.Soft)

local M = Enum.Material
local v3, rgb = Vector3.new, Color3.fromRGB

export type Look = { c: Color3, m: Enum.Material?, r: number?, t: number?, sharp: boolean? } -- sharp: no rounded mesh (pieces that must meet exactly)
export type Group = {
	model: Instance,
	parts: { BasePart },
	at: { CFrame },
	cf: CFrame,
	place: (CFrame) -> (),
	show: (boolean) -> (),
}
export type Pen = {
	cf: CFrame,
	at: (CFrame | Vector3) -> Pen,
	block: (Look, Vector3, CFrame | Vector3) -> BasePart,
	ball: (Look, Vector3, CFrame | Vector3) -> BasePart,
	rod: (Look, Vector3, Vector3, number) -> BasePart,
	drum: (Look, Vector3, Vector3, number, number) -> BasePart, -- middle, axis, diameter, length
	wedge: (Look, Vector3, CFrame | Vector3) -> BasePart,
	tri: (Look, Vector3, Vector3, Vector3, number) -> BasePart, -- right angle first
	keep: (BasePart, CFrame) -> (),
	sculpt: (string, string, (CFrame | Vector3)?) -> BasePart?, -- a finished mesh (Shared/Sculpt); nil: not here, draw the parts
}

local Pen = {}
-- No set is ever built in one frame: a thread that is named here gets a rest after so many parts. Films.build says how many
Pen.pace = setmetatable({}, { __mode = "k" }) :: any -- thread -> { parts a frame, parts since the last rest }
function Pen.rest(parts: number)
	local pace = Pen.pace[coroutine.running()]
	if pace then
		pace[2] += parts
		if pace[2] >= pace[1] then
			pace[2] = 0
			task.wait()
		end
	end
end

-- Real things in evening light: deep colours, little plastic
Pen.L = {
	oak = { c = rgb(150, 98, 58), m = M.Wood, r = 0.05 },
	walnut = { c = rgb(98, 60, 40), m = M.Wood, r = 0.08 },
	mahogany = { c = rgb(112, 52, 36), m = M.Wood, r = 0.1 },
	ebony = { c = rgb(44, 34, 32), m = M.Wood, r = 0.08 },
	pine = { c = rgb(196, 150, 98), m = M.Wood, r = 0.02 },
	leather = { c = rgb(118, 62, 38), m = M.Leather, r = 0.05 },
	leatherDark = { c = rgb(74, 42, 30), m = M.Leather, r = 0.03 },
	brass = { c = rgb(214, 164, 74), m = M.Metal, r = 0.3 },
	brassDark = { c = rgb(142, 100, 44), m = M.Metal, r = 0.18 },
	steel = { c = rgb(182, 186, 190), m = M.Metal, r = 0.35 },
	iron = { c = rgb(52, 50, 52), m = M.Metal, r = 0.08 },
	china = { c = rgb(238, 230, 212), r = 0.16 },
	chinaBlue = { c = rgb(44, 72, 138), r = 0.14 },
	tea = { c = rgb(92, 42, 18), r = 0.03 },
	teaDrop = { c = rgb(172, 88, 30), r = 0.25, t = 0.12 },
	glass = { c = rgb(214, 232, 236), m = M.Glass, r = 0.1, t = 0.78 },
	pane = { c = rgb(214, 232, 236), t = 0.92 },
	water = { c = rgb(96, 168, 184), r = 0.12, t = 0.68 },
	paper = { c = rgb(232, 218, 186) },
	ink = { c = rgb(34, 28, 32), r = 0.04 },
	black = { c = rgb(24, 22, 26), r = 0.12 },
	white = { c = rgb(236, 230, 216), r = 0.03 },
	ivory = { c = rgb(236, 224, 194), r = 0.1 },
	soot = { c = rgb(30, 26, 26) },
	brick = { c = rgb(122, 62, 46), m = M.Brick },
	marble = { c = rgb(206, 198, 186), m = M.Marble, r = 0.14 },
	marbleDark = { c = rgb(66, 58, 58), m = M.Marble, r = 0.16 },
	ember = { c = rgb(255, 104, 30), m = M.Neon },
	flame = { c = rgb(255, 176, 74), m = M.Neon, t = 0.15 },
	lit = { c = rgb(255, 206, 128), m = M.Neon },
	gold = { c = rgb(246, 186, 60), m = M.Metal, r = 0.42 },
	cloth = { c = rgb(168, 96, 52) },
	red = { c = rgb(176, 34, 32), r = 0.08 },
	redDark = { c = rgb(112, 22, 28), r = 0.03 },
	blue = { c = rgb(38, 66, 130), r = 0.06 },
	navy = { c = rgb(26, 30, 48), r = 0.02 },
	leaf = { c = rgb(58, 92, 48), m = M.Grass },
	skin = { c = rgb(222, 168, 124), r = 0.02 },
	fleece = { c = rgb(224, 208, 176) },
	khaki = { c = rgb(118, 100, 70) },
	boot = { c = rgb(46, 32, 28), m = M.Leather, r = 0.08 },
	cork = { c = rgb(186, 136, 88), m = M.Cardboard },
} :: { [string]: Look }

local function frame(position: Vector3, x: Vector3): CFrame
	local dir = x.Unit
	local up = if math.abs(dir.Y) > 0.999 then Vector3.zAxis else Vector3.yAxis
	local z = dir:Cross(up).Unit
	return CFrame.fromMatrix(position, dir, z:Cross(dir), z)
end
Pen.frame = frame

local function dress(part: BasePart, look: Look)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = true, false, false, false, true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Color = look.c
	part.Material = look.m or M.SmoothPlastic
	part.Reflectance = look.r or 0
	part.Transparency = look.t or 0
	part.CastShadow = (look.t or 0) < 0.3 and look.m ~= M.Neon
end

local function make(parent: Instance, origin: CFrame, note: ((BasePart, CFrame) -> ())?): Pen
	local pen = { cf = origin } :: any
	local function put(plain: BasePart, look: Look, size: Vector3, cf: CFrame | Vector3): BasePart
		Pen.rest(1)
		local shape = if look.sharp or (look.t or 0) > 0.97 then nil else Soft.shapeOf(plain)
		local part: BasePart = if shape then Soft.make(shape, size, Soft.Film) or plain else plain
		part.Size = v3(math.max(size.X, 0.02), math.max(size.Y, 0.02), math.max(size.Z, 0.02))
		dress(part, look)
		local at = origin * (if typeof(cf) == "Vector3" then CFrame.new(cf) else cf :: CFrame)
		part.CFrame = at
		part.Parent = parent
		if note then
			note(part, at)
		end
		return part
	end
	function pen.at(cf: CFrame | Vector3): Pen
		return make(parent, origin * (if typeof(cf) == "Vector3" then CFrame.new(cf) else cf :: CFrame), note)
	end
	function pen.block(look: Look, size: Vector3, cf: CFrame | Vector3): BasePart
		return put(Instance.new("Part"), look, size, cf)
	end
	function pen.ball(look: Look, size: Vector3, cf: CFrame | Vector3): BasePart
		local part = Instance.new("Part")
		if math.abs(size.X - size.Y) + math.abs(size.Y - size.Z) < 1e-3 then
			part.Shape = Enum.PartType.Ball
		else
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		return put(part, look, size, cf)
	end
	function pen.rod(look: Look, a: Vector3, b: Vector3, wide: number): BasePart
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		return put(part, look, v3((b - a).Magnitude, wide, wide), frame((a + b) / 2, b - a))
	end
	function pen.drum(look: Look, at: Vector3, axis: Vector3, wide: number, long: number): BasePart
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		return put(part, look, v3(long, wide, wide), frame(at, axis))
	end
	function pen.tri(look: Look, c: Vector3, a: Vector3, b: Vector3, thick: number): BasePart
		local z = (c - a).Unit
		local up = b - c
		local y = (up - z * up:Dot(z)).Unit
		return put(
			Instance.new("WedgePart"),
			look,
			v3(thick, up.Magnitude, (a - c).Magnitude),
			CFrame.fromMatrix((a + b) / 2, y:Cross(z), y, z)
		)
	end
	function pen.wedge(look: Look, size: Vector3, cf: CFrame | Vector3): BasePart
		return put(Instance.new("WedgePart"), look, size, cf)
	end
	function pen.sculpt(set: string, piece: string, cf: (CFrame | Vector3)?): BasePart?
		local at = if typeof(cf) == "Vector3" then CFrame.new(cf) else (cf or CFrame.identity) :: CFrame
		local part = Sculpt.make(set, piece, origin * at)
		if part then
			part.Parent = parent
			if note then
				note(part, part.CFrame)
			end
		end
		return part
	end
	function pen.keep(part: BasePart, cf: CFrame)
		if note then
			note(part, cf)
		end
	end
	return pen
end

function Pen.new(parent: Instance, origin: CFrame): Pen
	return make(parent, origin, nil)
end

local FAR = CFrame.new(0, -900, 0) -- hidden: far below, no part is ever taken out while a scene runs

local function group(model: Instance, parts: { BasePart }, at: { CFrame }): Group
	local g = { model = model, parts = parts, at = at, cf = CFrame.identity } :: any
	local cfs: { CFrame } = table.create(#parts, CFrame.identity)
	local put: CFrame? = nil
	function g.place(cf: CFrame)
		if put == cf then
			return
		end
		put, g.cf = cf, cf
		for i, own in at do
			cfs[i] = cf * own
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	function g.show(on: boolean)
		if not on then
			g.place(Pen.origin * FAR)
		end
	end
	return g
end

-- What lies on a surface and has no edge: soot, the ripples of a drink, the blur of a propeller. Pen.sheet makes a drawing board of one face of a
-- part (the part itself stays unseen), Pen.spot a flat round spot on it, Pen.soft one that fades out to its rim. Places and sizes: shares of the board
function Pen.sheet(part: BasePart, face: Enum.NormalId, lit: number?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sheet"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(400, 400)
	gui.LightInfluence = lit or 1
	gui.Parent = part
	return gui
end
function Pen.spot(on: Instance, x: number, y: number, wide: number, color: Color3, clear: number): Frame
	local spot = Instance.new("Frame")
	spot.AnchorPoint = Vector2.new(0.5, 0.5)
	spot.Position, spot.Size = UDim2.fromScale(x, y), UDim2.fromScale(wide, wide)
	spot.BackgroundColor3, spot.BackgroundTransparency, spot.BorderSizePixel = color, clear, 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = spot
	spot.Parent = on
	return spot
end
function Pen.soft(on: Instance, x: number, y: number, wide: number, color: Color3, clear: number, count: number?, flat: number?) -- flat: 2, or more: fades only near the rim
	local n = count or 8
	local under = 1 -- how much still shows through all that is there
	for i = n, 1, -1 do -- from the rim to the middle
		local edge = (i - 0.5) / n
		local want = 1 - (1 - clear) * (1 - edge ^ (flat or 2)) ^ 2
		Pen.spot(on, x, y, wide * i / n, color, math.min(want / under, 1))
		under = want
	end
end

Pen.origin = CFrame.identity -- where the sets stand

function Pen.group(parent: Instance, name: string?): (Group, Pen)
	local model = Instance.new("Model")
	model.Name = name or "Prop"
	model.Parent = parent
	local parts: { BasePart }, at: { CFrame } = {}, {}
	return group(model, parts, at), make(model, CFrame.identity, function(part, cf)
		table.insert(parts, part)
		table.insert(at, cf)
	end)
end

-- Models from MeshKit: one anchored part with the rest welded to it. Only that one is moved
function Pen.wrap(model: Model, parent: Instance): Group
	model.Parent = parent
	return group(model, { model.PrimaryPart :: BasePart }, { CFrame.identity })
end

return Pen
