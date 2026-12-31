--!strict
-- Marmalade, the giant cat on the kitchen window ledge. Client only, for show: nothing in the game hits him.
--
--   CatModel.build(): Model      anchored parts, front (face) = -Z, standing on y = 0. About 34 wide, 48 high.
-- The model's pivot is under his belly on the ledge. The parts that move are models of their own, and each one's pivot
-- (WorldPivot) is its hinge: turn it with model:PivotTo(home * CFrame.Angles(...)).
--   Head     at the neck. Inside it PupilL and PupilR, at the middle of each eye: slide them in the head's X and Y by
--            up to their attribute "Slide" (studs).
--   Paw      at the shoulder. At rest it stands on the ledge. Attribute "Tap" (CFrame): the turn about the hinge that lays
--            the pad on the glass.
--   Tail     at its root, wrapped round his side; swing it a few degrees about Y.
--   LidL, LidR   inside Head, at the eye's middle: turn by up to 60 degrees about X (attribute "Shut") to blink.
local CatModel = {}

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad

local FUR = rgb(238, 140, 50)
local DARK = rgb(178, 80, 30) -- tabby stripes
local PALE = rgb(250, 232, 204) -- bib, muzzle, toes
local PINK = rgb(232, 142, 136)
local INK = rgb(46, 40, 42)
local IRIS = rgb(172, 206, 96)
local COLLAR = rgb(70, 132, 134)
local GOLD = rgb(240, 186, 74)

local function group(parent: Instance, name: string, pivot: CFrame): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent;
	(m :: any).WorldPivot = pivot
	return m
end

local function dress(p: BasePart, parent: Instance, size: Vector3, cf: CFrame, color: Color3, shine: number?)
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = shine or 0
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
end

local function egg(m: Instance, size: Vector3, cf: CFrame, color: Color3, shine: number?): BasePart
	local p = Instance.new("Part")
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	dress(p, m, size, cf, color, shine)
	return p
end

-- Midway between a and b, X along the way there
local function along(a: Vector3, b: Vector3): CFrame
	local x = (b - a).Unit
	local z = x:Cross(if math.abs(x.Y) > 0.98 then Vector3.zAxis else Vector3.yAxis).Unit
	return CFrame.fromMatrix((a + b) / 2, x, z:Cross(x), z)
end

local function rod(m: Instance, a: Vector3, b: Vector3, thick: number, color: Color3, shine: number?)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	dress(p, m, v3((b - a).Magnitude, thick, thick), along(a, b), color, shine)
end

-- A flat triangle: right angle at c
local function tri(m: Instance, c: Vector3, a: Vector3, b: Vector3, thick: number, color: Color3)
	local ca, cb = a - c, b - c
	local z = -ca.Unit
	local y = (cb - z * cb:Dot(z)).Unit
	dress(Instance.new("WedgePart"), m, v3(thick, cb.Magnitude, ca.Magnitude), CFrame.fromMatrix((a + b) / 2, y:Cross(z), y, z), color)
end

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(rad(rx or 0), rad(ry or 0), rad(rz or 0))
end

-- A stripe that hugs an egg: the same egg a hair bigger, cut thin
local function band(m: Instance, size: Vector3, cf: CFrame, f: number, wide: number)
	local r = math.sqrt(1 - f * f)
	egg(m, v3(size.X * r + 0.7, wide * 2.6, size.Z * r + 0.7), cf * CFrame.new(0, f * size.Y / 2, 0), DARK)
end

local function body(m: Model)
	-- a big soft pear: haunches, chest leaning forward, shoulders
	local rump, rumpAt = v3(26, 23, 24), at(0, 11, 4.5)
	egg(m, rump, rumpAt, FUR)
	local chest, chestAt = v3(18.5, 31, 16.5), at(0, 18, 0, -9)
	egg(m, chest, chestAt, FUR)
	egg(m, v3(17, 11, 13), at(0, 26.4, -1), FUR)
	for _, f in { -0.1, 0.24, 0.52 } do
		band(m, rump, rumpAt, f, 1.7)
	end
	-- bib: three overlapping tufts, the last one pointed
	egg(m, v3(12, 17, 5), at(0, 21, -7.4, -9), PALE)
	egg(m, v3(8, 13, 4), at(-1.4, 14.4, -7.6, -5, 0, 8), PALE)
	egg(m, v3(6, 12, 4), at(1.8, 12.4, -7.2, -4, 0, -10), PALE)
	for _, s in { -1, 1 } do
		local thigh, thighAt = v3(11, 17, 18), at(s * 10.6, 8, 2.4, 0, s * -10, s * -6)
		egg(m, thigh, thighAt, FUR)
		band(m, thigh, thighAt, 0.1, 1.5)
		band(m, thigh, thighAt, 0.5, 1.4)
		egg(m, v3(6.8, 5, 11.4), at(s * 10.4, 2.4, -7.6, 0, s * -10), PALE) -- hind paw
		for t = -1, 1 do
			egg(m, v3(2.5, 3, 3.4), at(s * 10.8 + t * 2, 2, -12.4 + math.abs(t) * 0.7), PALE)
		end
	end
	-- collar, bell, and a name tag shaped like a plane's wing
	rod(m, v3(0, 27.2, -1.4), v3(0, 29.6, -2), 14.6, COLLAR)
	local bell = Instance.new("Part")
	bell.Shape = Enum.PartType.Ball
	dress(bell, m, Vector3.one * 3.6, at(0, 25.6, -9.4), GOLD, 0.2)
	rod(m, v3(-1.2, 25, -11.2), v3(1.2, 25, -11.2), 0.5, INK)
end

-- One front leg from the shoulder down; both the still one and the one that taps
local function leg(m: Instance, x: number)
	local s = math.sign(x)
	egg(m, v3(8, 14, 9), at(x, 19, -4.4, -6, 0, s * 5), FUR)
	egg(m, v3(6.2, 20, 7), at(x * 0.93, 10.6, -7, -4), FUR)
	egg(m, v3(7.2, 3.6, 7.9), at(x * 0.95, 13, -6.9, -4), DARK)
	egg(m, v3(7, 3.2, 7.7), at(x * 0.93, 9, -7.2, -4), DARK)
	egg(m, v3(6.6, 8, 7), at(x * 0.93, 4.6, -7.6), PALE) -- sock
	egg(m, v3(7.6, 5, 8.6), at(x * 0.93, 2.4, -9.4), PALE)
	for t = -1, 1 do
		egg(m, v3(2.8, 3.4, 3.4), at(x * 0.93 + t * 2.2, 2, -13 + math.abs(t) * 0.8), PALE)
	end
end

local function head(m: Model)
	local skull, skullAt = v3(24, 19, 19), at(0, 37.4, -3.6)
	egg(m, skull, skullAt, FUR)
	for _, s in { -1, 1 } do
		egg(m, v3(11, 9.6, 10), at(s * 6.6, 34, -7), FUR) -- cheeks
		-- cheek ruff: three points sweeping back
		for i, r in { { 11.6, 33.4, 7.4, 8 }, { 11.2, 30.8, 6.4, 24 }, { 9, 28.8, 5.6, 44 } } do
			egg(m, v3(r[3], 3, 3.4), at(s * r[1], r[2], -5.4 + i * 0.3, 0, s * 16, -s * r[4]), if i == 3 then PALE else FUR)
		end
		egg(m, v3(6.4, 5.4, 5.4), at(s * 2.5, 32.4, -13), PALE) -- whisker pads
		for i = 0, 1 do
			egg(m, v3(0.6, 0.6, 0.5), at(s * (3.2 + i * 1.3), 32.6 - i * 0.8, -15.5 + i * 0.5), DARK)
		end
		for i = 0, 2 do
			local a = v3(s * 4.2, 32.8 - i * 0.9, -14.8)
			local mid = a + v3(s * 8, 1.6 - i * 1.5, 1.6)
			rod(m, a, mid, 0.26, PALE)
			rod(m, mid, mid + v3(s * 7, 0.2 - i * 1.6, 2.8), 0.18, PALE)
		end
		-- smile: a curl either side of the nose line
		rod(m, v3(0, 31.8, -15.6), v3(s * 1.7, 30.6, -15.4), 0.5, INK)
		rod(m, v3(s * 1.7, 30.6, -15.4), v3(s * 3.4, 31.2, -14.9), 0.45, INK)
		egg(m, v3(4.6, 1.6, 2), at(s * 5.6, 44.2, -9.4, 30, s * -8, s * -6), PALE) -- brow spots
		-- ears: wide at the root, cupped forward, pink inside
		local root, outer, tip = v3(s * 2, 44.6, -4.4), v3(s * 13, 38.8, -3), v3(s * 11.4, 54, -5)
		local base = outer - root
		local foot = root + base * ((tip - root):Dot(base) / base:Dot(base))
		tri(m, foot, root, tip, 2.6, FUR)
		tri(m, foot, outer, tip, 2.6, FUR)
		egg(m, v3(7.4, 12, 3.6), at(s * 8.7, 44.6, -3.2, 0, 0, s * -17), FUR) -- the soft back of it
		local mid = (root + outer + tip) / 3
		local function inner(p: Vector3): Vector3
			return mid + (p - mid) * 0.62 + v3(s * 0.1, 0.2, -1.2)
		end
		tri(m, inner(foot), inner(root), inner(tip), 1, PINK)
		tri(m, inner(foot), inner(outer), inner(tip), 1, PINK)
		egg(m, v3(1.6, 6, 1.4), at(s * 4.6, 44.8, -6.6, 10, 0, s * -20), PALE) -- ear tuft
	end
	-- forehead: the tabby M
	for _, r in { { 0, 45.4, -9.2, 0 }, { -3.2, 45, -8.8, 14 }, { 3.2, 45, -8.8, -14 } } do
		egg(m, v3(1.5, 5.4, 2.4), at(r[1], r[2], r[3], 40, 0, r[4]), DARK)
	end
	for _, s in { -1, 1 } do
		egg(m, v3(4, 1.8, 7), at(s * 10.3, 37.6, -5.6, 0, s * 12, s * -8), DARK)
	end
	egg(m, v3(5, 7, 6), at(0, 36.6, -11.4, -14), FUR) -- bridge of the nose
	egg(m, v3(3.3, 2.1, 2), at(0, 34, -15.6), PINK, 0.04)
	rod(m, v3(0, 33.2, -15.9), v3(0, 31.8, -15.6), 0.5, INK)
	egg(m, v3(6, 3.4, 4.6), at(0, 29.6, -12), PALE) -- chin
	egg(m, v3(2.4, 3.6, 1), at(0.5, 29.6, -14.9, 10), PINK) -- the tip of a forgotten tongue

	for _, s in { -1, 1 } do
		local side = if s < 0 then "L" else "R"
		local eye = at(s * 5.4, 38.6, -10.8, 6, s * -14)
		egg(m, v3(7.6, 7.8, 5), eye, INK) -- rim
		egg(m, v3(6.8, 7, 5.6), eye, IRIS, 0.06)
		local pupil = group(m, "Pupil" .. side, eye)
		pupil:SetAttribute("Slide", 1.1)
		egg(pupil, v3(3.1, 4.8, 1.6), eye * CFrame.new(0, 0, -2.45), INK, 0.1)
		egg(pupil, v3(1.6, 1.8, 0.8), eye * CFrame.new(-0.7, 1.2, -3.1), Color3.new(1, 1, 1))
		egg(pupil, v3(0.8, 0.8, 0.6), eye * CFrame.new(0.7, -1.2, -3.1), Color3.new(1, 1, 1))
		-- the upper lid rests on the eye: curious, never startled
		local lid = group(m, "Lid" .. side, eye)
		lid:SetAttribute("Shut", rad(-60))
		egg(lid, v3(8.2, 4.6, 6.4), eye * CFrame.Angles(rad(10), 0, rad(s * -4)) * CFrame.new(0, 3.3, 0.2), FUR)
	end
end

local function tail(m: Model)
	local points = { v3(4, 4, 15), v3(13, 3.6, 13), v3(18.5, 3.4, 6), v3(19, 3.4, -2), v3(16.6, 3.6, -9), v3(11.4, 4.6, -14) }
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local thick = 6.8 - i * 0.25
		egg(m, v3((b - a).Magnitude + thick * 0.8, thick, thick), along(a, b), if i == 5 then PALE else FUR)
		if i < 5 then
			egg(m, v3(3.4, thick + 0.7, thick + 0.7), along(a, b), DARK)
		end
	end
end

function CatModel.build(): Model
	local cat = Instance.new("Model")
	cat.Name = "Cat";
	(cat :: any).WorldPivot = CFrame.identity
	body(cat)
	leg(cat, -5.4)
	local paw = group(cat, "Paw", CFrame.new(5.4, 24, -3))
	paw:SetAttribute("Tap", CFrame.Angles(rad(140), 0, 0))
	leg(paw, 5.4)
	head(group(cat, "Head", CFrame.new(0, 29, -1)))
	tail(group(cat, "Tail", CFrame.new(4, 4, 15)))
	return cat
end

return CatModel
