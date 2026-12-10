--!strict
-- Builds the stadium: tiled pool, quarter-pipe walls, water, funnel goals, stands, glass-dome ribs,
-- floodlights, jumbotron and the desert outside. All anchored parts, built once at server start.
-- The crowd is added by each client (Crowd controller) so it can cheer without network traffic.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))

local A = Config.Arena
local G = Config.Goal
local C = Config.Colors

local ArenaBuilder = {}

local WALL_PHYS = PhysicalProperties.new(1, 0.3, 0.5, 1, 1)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function decor(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- A thin block covering the quad a-b (bottom edge) / c-d (top edge). `outward` says which side the
-- thickness goes (away from the play area).
local function quad(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	thickness: number,
	outward: Vector3,
	color: Color3,
	material: Enum.Material?
): Part?
	local right = ((b - a) + (d - c)) / 2
	local up = ((c - a) + (d - b)) / 2
	-- use the longer edge so tapering pieces (funnel panels, corners) leave no slits
	local width = math.max((b - a).Magnitude, (d - c).Magnitude)
	local height = up.Magnitude
	if width < 0.05 or height < 0.05 then
		return nil
	end
	local rx = right.Unit
	local n = rx:Cross(up).Unit
	if n:Dot(outward) < 0 then
		n = -n
	end
	local uy = n:Cross(rx).Unit
	local centre = (a + b + c + d) / 4 + n * (thickness / 2)
	local cf = CFrame.fromMatrix(centre, rx, uy, n)
	-- size: X along the edge, Y along the profile, Z the thickness (local +Z points to `outward`)
	return part(parent, name, Vector3.new(width * 1.04, height * 1.04, thickness), cf, color, material)
end

----------------------------------------------------------------------------------------------------

local function buildPool(folder: Folder)
	local o = A.Origin
	-- floor (oversized; the walls hide its corners)
	local floor = part(
		folder,
		"Floor",
		Vector3.new(A.HalfLength * 2 + 20, 4, A.HalfWidth * 2 + 20),
		CFrame.new(o + Vector3.new(0, -A.FloorDepth - 2, 0)),
		C.PoolTile
	)
	floor.CustomPhysicalProperties = WALL_PHYS

	-- grout lines make the floor read as tiles
	local grout = Instance.new("Folder")
	grout.Name = "Grout"
	grout.Parent = folder
	local inner = A.RampRadius
	local hx, hz = A.HalfLength - inner + 6, A.HalfWidth - inner + 6
	local x = -math.floor(hx / A.TileSize) * A.TileSize
	while x <= hx do
		local line = part(
			grout,
			"Line",
			Vector3.new(0.25, 0.05, hz * 2),
			CFrame.new(o + Vector3.new(x, -A.FloorDepth + 0.02, 0)),
			C.PoolGrout
		)
		decor(line)
		x += A.TileSize
	end
	local z = -math.floor(hz / A.TileSize) * A.TileSize
	while z <= hz do
		local line = part(
			grout,
			"Line",
			Vector3.new(hx * 2, 0.05, 0.25),
			CFrame.new(o + Vector3.new(0, -A.FloorDepth + 0.02, z)),
			C.PoolGrout
		)
		decor(line)
		z += A.TileSize
	end
	-- centre line and circle in darker tiles
	local mid = part(grout, "Centre", Vector3.new(1.2, 0.06, hz * 2), CFrame.new(o + Vector3.new(0, -A.FloorDepth + 0.03, 0)), C.WaterDeep)
	decor(mid)

end

-- The water you see is Roblox terrain water (real reflections, waves, refraction and the
-- underwater look) filling the pool outline up to Geo.WaterY. Ducks and the ball are in the
-- "Bodies" collision group, which doesn't collide with terrain, so terrain water puts no forces on
-- them: our own buoyancy in DuckPhysics / Ball still decides everything.
local function fillWater()
	local W = Config.Water
	local terrain = Workspace.Terrain
	terrain.WaterColor = W.Color
	terrain.WaterTransparency = W.TerrainTransparency
	terrain.WaterReflectance = W.TerrainReflectance
	terrain.WaterWaveSize = W.WaveSize
	terrain.WaterWaveSpeed = W.WaveSpeed
	local res = 4
	local o = A.Origin
	local lo = Vector3.new(o.X - A.HalfLength - res, Geo.WaterY - A.FloorDepth - res, o.Z - A.HalfWidth - res)
	local hi = Vector3.new(o.X + A.HalfLength + res, Geo.WaterY, o.Z + A.HalfWidth + res)
	local region = Region3.new(lo, hi):ExpandToGrid(res)
	local size = region.Size / res
	local nx, ny, nz = math.round(size.X), math.round(size.Y), math.round(size.Z)
	local min = region.CFrame.Position - region.Size / 2
	local materials, occupancy = {}, {}
	for x = 1, nx do
		materials[x], occupancy[x] = {}, {}
		for y = 1, ny do
			materials[x][y], occupancy[x][y] = {}, {}
			local cy = min.Y + (y - 0.5) * res
			for z = 1, nz do
				local c = Vector3.new(min.X + (x - 0.5) * res, Geo.WaterY - 0.5, min.Z + (z - 0.5) * res)
				-- top of the column sits exactly at the water height
				local topGap = (cy + res / 2) - Geo.WaterY
				local wet = Geo.signedDistance(c) < 0 and topGap < res
				materials[x][y][z] = if wet then Enum.Material.Water else Enum.Material.Air
				occupancy[x][y][z] = if wet then math.clamp(1 - topGap / res, 0, 1) else 0
			end
		end
	end
	terrain:WriteVoxels(region, res, materials, occupancy)
end

local function setupCollisionGroups()
	local G2 = Config.CollisionGroups
	for _, name in { G2.Arena, G2.Bodies } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(G2.Bodies, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(G2.Bodies, G2.Arena, true)
	PhysicsService:CollisionGroupSetCollidable(G2.Bodies, G2.Bodies, true)
end

local function buildWalls(folder: Folder)
	local n = A.PerimeterSegments
	local steps = A.RampSteps
	local o = A.Origin
	local collision = Instance.new("Folder")
	collision.Name = "Walls"
	collision.Parent = folder
	local banners = Instance.new("Folder")
	banners.Name = "Banners"
	banners.Parent = folder
	local bounds = Instance.new("Folder")
	bounds.Name = "Bounds"
	bounds.Parent = folder

	local function at(e: Geo.Edge, theta: number): Vector3
		local inset, h = Geo.profile(theta)
		return e.Point - e.Normal * inset + Vector3.new(0, h, 0)
	end

	for i = 0, n - 1 do
		local e0 = Geo.outline(i / n)
		local e1 = Geo.outline((i + 1) / n)
		local outward = (e0.Normal + e1.Normal).Unit
		-- quarter pipe
		for j = 0, steps - 1 do
			local t0 = (j / steps) * math.pi / 2
			local t1 = ((j + 1) / steps) * math.pi / 2
			local a, b, c, d = at(e0, t0), at(e1, t0), at(e0, t1), at(e1, t1)
			local centre = (a + b + c + d) / 4
			if not Geo.insideFunnel(centre, 2.5) then
				-- the thickness goes down/out, away from the pool
				local away = (outward - Vector3.yAxis * math.cos((t0 + t1) / 2)).Unit
				local underwater = centre.Y < Geo.WaterY - 0.5
				local color = if underwater then C.PoolTile elseif j % 2 == 0 then C.Ramp else C.RampDark
				local p = quad(collision, "Ramp", a, b, c, d, 2.5, away, color)
				if p then
					p.CustomPhysicalProperties = WALL_PHYS
				end
			end
		end
		-- vertical wall from the top of the quarter pipe to the rim
		local base0 = e0.Point + Vector3.new(0, Geo.WallBaseY - o.Y, 0)
		local base1 = e1.Point + Vector3.new(0, Geo.WallBaseY - o.Y, 0)
		local top0 = e0.Point + Vector3.new(0, Geo.WallTopY - o.Y, 0)
		local top1 = e1.Point + Vector3.new(0, Geo.WallTopY - o.Y, 0)
		local wallCentre = (base0 + top1) / 2
		if not Geo.insideFunnel(wallCentre, 2.5) then
			local w = quad(collision, "Wall", base0, base1, top0, top1, 3, outward, C.Wall)
			if w then
				w.CustomPhysicalProperties = WALL_PHYS
			end
		end
		-- rim cap
		local rim = quad(
			collision,
			"Rim",
			top0,
			top1,
			top0 + e0.Normal * 4,
			top1 + e1.Normal * 4,
			1.2,
			Vector3.yAxis,
			C.Rim
		)
		if rim then
			rim.CustomPhysicalProperties = WALL_PHYS
		end
		-- chevron banner strip near the top of the wall, facing the pool
		local bh0 = Geo.WallTopY - 7
		local bh1 = Geo.WallTopY - 2.5
		local b0 = e0.Point - e0.Normal * 0.2 + Vector3.new(0, bh0 - o.Y, 0)
		local b1 = e1.Point - e1.Normal * 0.2 + Vector3.new(0, bh0 - o.Y, 0)
		local b2 = e0.Point - e0.Normal * 0.2 + Vector3.new(0, bh1 - o.Y, 0)
		local b3 = e1.Point - e1.Normal * 0.2 + Vector3.new(0, bh1 - o.Y, 0)
		local bannerColor = C.Banner[(i // 3) % #C.Banner + 1]
		local banner = quad(banners, "Banner", b0, b1, b2, b3, 0.3, -outward, bannerColor)
		if banner then
			decor(banner)
			banner.Material = Enum.Material.Neon
			banner.Color = bannerColor:Lerp(Color3.new(1, 1, 1), 0.05)
			-- the thickness went toward the pool, so the banner's local +Z (its Back face) faces the pool
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Back
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 12
			gui.LightInfluence = 0
			gui.Parent = banner
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.GothamBlack
			label.Text = string.rep("❯", 6)
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextTransparency = 0.15
			label.Parent = gui
		end
		-- invisible containment above the rim so the ball stays in
		local inv = quad(
			bounds,
			"Bound",
			top0,
			top1,
			e0.Point + Vector3.new(0, A.CeilingHeight, 0),
			e1.Point + Vector3.new(0, A.CeilingHeight, 0),
			4,
			outward,
			Color3.new(1, 1, 1)
		)
		if inv then
			inv.Transparency = 1
			inv.CanQuery = false
			inv.CastShadow = false
			inv.CustomPhysicalProperties = WALL_PHYS
		end
	end
	local lid = part(
		bounds,
		"Lid",
		Vector3.new(A.HalfLength * 2 + 20, 4, A.HalfWidth * 2 + 20),
		CFrame.new(o + Vector3.new(0, A.CeilingHeight + 2, 0)),
		Color3.new(1, 1, 1)
	)
	lid.Transparency = 1
	lid.CanQuery = false
	lid.CastShadow = false
end

local function buildGoal(folder: Folder, sign: number)
	local isRed = sign > 0
	local outerColor = if isRed then C.GoalOuter else C.GoalRimBlue
	local innerColor = if isRed then C.GoalInnerRed else C.GoalInnerBlue
	local goal = Instance.new("Model")
	goal.Name = if isRed then "RedGoal" else "BlueGoal"
	goal.Parent = folder

	local cf = Geo.goalFrame(sign)
	-- smooth mesh funnel once imported; collision stays part-built (hidden)
	local useMesh = MeshKit.has("GoalShell", "GoalRim", "GoalInner", "GoalRings", "GoalBack")
	local look, right, up = cf.LookVector, cf.RightVector, cf.UpVector
	local mouth, depth = cf.Position, G.Depth
	local n = G.Segments
	local function ring(phi: number, d: number, radiusOffset: number): Vector3
		local r = Geo.goalRadiusAt(d) + radiusOffset
		return mouth + look * d + (right * math.cos(phi) + up * math.sin(phi)) * r
	end
	for k = 0, n - 1 do
		local p0 = (k / n) * math.pi * 2
		local p1 = ((k + 1) / n) * math.pi * 2
		local mid = (p0 + p1) / 2
		local radialOut = right * math.cos(mid) + up * math.sin(mid)
		-- collision shell (thickness outward)
		local shell = quad(goal, "Shell", ring(p0, 0, 0), ring(p1, 0, 0), ring(p0, depth, 0), ring(p1, depth, 0), 1, radialOut, outerColor)
		if shell then
			shell.CustomPhysicalProperties = WALL_PHYS
			if useMesh then
				shell.Transparency = 1
				shell.CastShadow = false
			end
		end
		-- glowing inner skin with ring bands (visual only)
		local bands = if useMesh then 0 else 4
		for b = 0, bands - 1 do
			local d0, d1 = depth * b / bands, depth * (b + 1) / bands
			local skin = quad(goal, "Glow", ring(p0, d0, -0.15), ring(p1, d0, -0.15), ring(p0, d1, -0.15), ring(p1, d1, -0.15), 0.12, -radialOut, innerColor, Enum.Material.Neon)
			if skin then
				decor(skin)
				skin.CastShadow = false
				skin.Color = innerColor:Lerp(Color3.new(0, 0, 0), b * 0.12)
				skin.Transparency = if b % 2 == 0 then 0 else 0.15
			end
		end
		-- rim: a fat tube around the mouth
		local a, bp = ring(p0, 0, 0.6), ring(p1, 0, 0.6)
		local len = (bp - a).Magnitude
		local tube = part(goal, "Rim", Vector3.new(len + 0.6, 2.2, 2.2), CFrame.lookAt((a + bp) / 2, bp) * CFrame.Angles(0, math.rad(90), 0), outerColor)
		tube.Shape = Enum.PartType.Cylinder
		tube.CustomPhysicalProperties = WALL_PHYS
		if useMesh then
			tube.Transparency = 1
			tube.CastShadow = false
		end
	end
	-- back cap
	local capR = G.ThroatRadius + 0.6
	local cap = part(
		goal,
		"Back",
		Vector3.new(1.2, capR * 2, capR * 2),
		CFrame.lookAt(mouth + look * (depth + 0.6), mouth + look * (depth + 2)) * CFrame.Angles(0, math.rad(90), 0),
		innerColor,
		Enum.Material.Neon
	)
	cap.Shape = Enum.PartType.Cylinder
	-- soak up the ball so a hard shot doesn't bounce straight back out
	cap.CustomPhysicalProperties = PhysicalProperties.new(1, 0.6, 0, 1, 100)
	if useMesh then
		cap.Transparency = 1
		local function piece(name: string, color: Color3, material: Enum.Material?): Part
			local p = MeshKit.piece(name, cf, color, material)
			p.Anchored = true
			p.Parent = goal
			return p
		end
		piece("GoalShell", outerColor)
		piece("GoalRim", outerColor).Reflectance = 0.1
		piece("GoalInner", innerColor, Enum.Material.Neon).CastShadow = false
		piece("GoalRings", innerColor:Lerp(Color3.new(1, 1, 0.8), 0.35), Enum.Material.Neon).CastShadow = false
		piece("GoalBack", innerColor, Enum.Material.Neon)
	end

	-- glow and sparkles swirling out of the funnel
	local emitterPart = part(goal, "Emitter", Vector3.one, CFrame.lookAt(mouth + look * (depth - 1), mouth), innerColor)
	emitterPart.Transparency = 1
	decor(emitterPart)
	local light = Instance.new("PointLight")
	light.Color = innerColor
	light.Range = 32
	light.Brightness = 2.5
	light.Shadows = false
	light.Parent = emitterPart
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(innerColor:Lerp(Color3.new(1, 1, 0.6), 0.4), innerColor)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sparks.Rate = 45
	sparks.Lifetime = NumberRange.new(1, 1.8)
	sparks.Speed = NumberRange.new(5, 10)
	sparks.SpreadAngle = Vector2.new(35, 35)
	sparks.RotSpeed = NumberRange.new(-90, 90)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Parent = emitterPart

	-- two struts down to the ramp
	for _, side in { -1, 1 } do
		local top = mouth + look * (depth * 0.6) + right * side * (G.MouthRadius * 0.6) - up * (G.MouthRadius * 0.4)
		local bottom = Vector3.new(top.X, Geo.groundY(top) - 1, top.Z)
		local len = top.Y - bottom.Y
		if len > 1 then
			local strut = part(goal, "Strut", Vector3.new(1.2, len, 1.2), CFrame.new((top + bottom) / 2), Color3.fromRGB(230, 230, 236), Enum.Material.Metal)
			decor(strut)
		end
	end
end

local function buildStands(folder: Folder)
	local stands = Instance.new("Folder")
	stands.Name = "Stands"
	stands.Parent = folder
	local n = A.PerimeterSegments // 2
	local o = A.Origin
	for row = 0, A.StandRows - 1 do
		local off0 = 4 + row * A.StandRowDepth
		local off1 = off0 + A.StandRowDepth
		local y = Geo.WallTopY + 1 + row * A.StandRowRise
		local color = if row % 2 == 0 then C.Stands else C.Stands:Lerp(Color3.new(0, 0, 0), 0.06)
		for i = 0, n - 1 do
			local e0 = Geo.outline(i / n)
			local e1 = Geo.outline((i + 1) / n)
			local h = Vector3.new(0, y - o.Y, 0)
			local a = e0.Point + e0.Normal * off0 + h
			local b = e1.Point + e1.Normal * off0 + h
			local c = e0.Point + e0.Normal * off1 + h
			local d = e1.Point + e1.Normal * off1 + h
			local tread = quad(stands, "Row", a, b, c, d, A.StandRowRise + 0.2, -Vector3.yAxis, color)
			if tread then
				decor(tread)
				tread.CanCollide = true
			end
		end
	end
	-- back wall and a coloured canopy lip at the top
	local topY = Geo.WallTopY + 1 + A.StandRows * A.StandRowRise
	local backOff = 4 + A.StandRows * A.StandRowDepth
	for i = 0, n - 1 do
		local e0 = Geo.outline(i / n)
		local e1 = Geo.outline((i + 1) / n)
		local lowH = Vector3.new(0, Geo.FloorY - 2 - o.Y, 0)
		local highH = Vector3.new(0, topY + 6 - o.Y, 0)
		local a = e0.Point + e0.Normal * backOff + lowH
		local b = e1.Point + e1.Normal * backOff + lowH
		local c = e0.Point + e0.Normal * backOff + highH
		local d = e1.Point + e1.Normal * backOff + highH
		local back = quad(stands, "Back", a, b, c, d, 3, (e0.Normal + e1.Normal).Unit, C.Wall)
		if back then
			decor(back)
		end
		local lip = quad(
			stands,
			"Lip",
			c - (e0.Normal * 6),
			d - (e1.Normal * 6),
			c,
			d,
			1.5,
			Vector3.yAxis,
			C.Banner[(i // 2) % #C.Banner + 1]
		)
		if lip then
			decor(lip)
		end
	end
end

local function buildDome(folder: Folder)
	local dome = Instance.new("Folder")
	dome.Name = "Dome"
	dome.Parent = folder
	local o = A.Origin
	local apex = o + Vector3.new(0, A.CeilingHeight - 6, 0)
	local ribs = 18
	local segs = 14
	local function ribPoint(e: Geo.Edge, t: number): Vector3
		local p0 = e.Point + Vector3.new(0, Geo.WallTopY - o.Y + 2, 0)
		local p1 = e.Point + Vector3.new(0, A.CeilingHeight - 10, 0)
		local u = 1 - t
		return p0 * (u * u) + p1 * (2 * u * t) + apex * (t * t)
	end
	for i = 0, ribs - 1 do
		local e = Geo.outline((i + 0.5) / ribs)
		for s = 0, segs - 1 do
			-- stop short of the apex so the ribs don't pile up
			local t0, t1 = (s / segs) * 0.92, ((s + 1) / segs) * 0.92
			local a, b = ribPoint(e, t0), ribPoint(e, t1)
			local rib = part(dome, "Rib", Vector3.new(0.7, 0.7, (b - a).Magnitude + 0.3), CFrame.lookAt((a + b) / 2, b), C.Rib, Enum.Material.Neon)
			decor(rib)
			rib.CastShadow = false
			rib.Transparency = 0.1
		end
	end
	-- two latitude rings
	for _, t in { 0.3, 0.62 } do
		local count = 72
		for i = 0, count - 1 do
			local a = ribPoint(Geo.outline(i / count), t)
			local b = ribPoint(Geo.outline((i + 1) / count), t)
			local ringPart = part(dome, "Ring", Vector3.new(0.45, 0.45, (b - a).Magnitude + 0.2), CFrame.lookAt((a + b) / 2, b), C.Net)
			decor(ringPart)
			ringPart.CastShadow = false
		end
	end
end

local function buildLightsAndScreen(folder: Folder)
	local o = A.Origin
	local corners = { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) }
	local standsBack = 4 + A.StandRows * A.StandRowDepth
	for _, c in corners do
		local base = o + Vector3.new(c.X * (A.HalfLength + standsBack - 10), 0, c.Z * (A.HalfWidth + standsBack - 10))
		local height = A.CeilingHeight + 10
		local pole = part(folder, "LightPole", Vector3.new(2.5, height, 2.5), CFrame.new(base + Vector3.new(0, height / 2, 0)), Color3.fromRGB(220, 222, 228), Enum.Material.Metal)
		decor(pole)
		local headPos = base + Vector3.new(0, height + 4, 0)
		local head = part(folder, "LightHead", Vector3.new(16, 9, 2), CFrame.lookAt(headPos, o + Vector3.new(0, 10, 0)), Color3.fromRGB(250, 250, 240), Enum.Material.Neon)
		decor(head)
		head.CastShadow = false
	end

	-- jumbotron over the stands on the +Z side
	local screenPos = o + Vector3.new(0, Geo.WallTopY + A.StandRows * A.StandRowRise + 22, A.HalfWidth + standsBack - 4)
	local frame = part(folder, "JumbotronFrame", Vector3.new(58, 26, 3), CFrame.lookAt(screenPos, screenPos - Vector3.zAxis), Color3.fromRGB(40, 44, 56))
	decor(frame)
	local screen = part(folder, "Jumbotron", Vector3.new(54, 22, 0.5), frame.CFrame * CFrame.new(0, 0, -1.6), Color3.fromRGB(10, 14, 30), Enum.Material.SmoothPlastic)
	decor(screen)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Screen"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 14
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.Parent = screen
	local label = Instance.new("TextLabel")
	label.Name = "Score"
	label.BackgroundColor3 = Color3.fromRGB(16, 22, 48)
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.RichText = true
	label.Text = "DUCK DUCK GOAL!"
	label.Parent = gui
	local leg = part(folder, "JumbotronLeg", Vector3.new(3, 30, 3), CFrame.new(screenPos - Vector3.new(0, 26, -1)), Color3.fromRGB(200, 202, 210), Enum.Material.Metal)
	decor(leg)
end

local function buildDesert(folder: Folder)
	local o = A.Origin
	local ground = part(folder, "Desert", Vector3.new(2048, 6, 2048), CFrame.new(o + Vector3.new(0, Geo.FloorY - 5, 0)), C.Sand, Enum.Material.Sand)
	decor(ground)
	ground.CanCollide = true
	local rng = Random.new(42)
	local mesas = 16
	for i = 1, mesas do
		local ang = (i / mesas) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local dist = rng:NextNumber(520, 900)
		local centre = o + Vector3.new(math.cos(ang) * dist, Geo.FloorY - 2, math.sin(ang) * dist)
		local w = rng:NextNumber(90, 200)
		local h = rng:NextNumber(60, 190)
		local layers = rng:NextInteger(2, 4)
		local y = centre.Y
		for l = 1, layers do
			local lh = h / layers
			local shrink = 1 - (l - 1) * 0.18
			local color = if l % 2 == 0 then C.Rock else C.RockDark
			local block = part(
				folder,
				"Mesa",
				Vector3.new(w * shrink, lh, w * shrink * rng:NextNumber(0.5, 0.9)),
				CFrame.new(centre.X, y + lh / 2, centre.Z) * CFrame.Angles(0, ang + rng:NextNumber(-0.4, 0.4), 0),
				color,
				Enum.Material.Sandstone
			)
			decor(block)
			y += lh
		end
	end
end

local function sky()
	local terrain = Workspace.Terrain
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Color = Color3.fromRGB(255, 255, 255)
		clouds.Parent = terrain
	end
end

function ArenaBuilder.build(): Folder
	Workspace.Gravity = Config.Gravity
	local arena = Instance.new("Folder")
	arena.Name = "Arena"
	local pool = Instance.new("Folder")
	pool.Name = "Pool"
	pool.Parent = arena
	local goals = Instance.new("Folder")
	goals.Name = "Goals"
	goals.Parent = arena
	local stadium = Instance.new("Folder")
	stadium.Name = "Stadium"
	stadium.Parent = arena
	local scenery = Instance.new("Folder")
	scenery.Name = "Scenery"
	scenery.Parent = arena
	local ducks = Instance.new("Folder")
	ducks.Name = "Ducks"
	ducks.Parent = arena

	buildPool(pool)
	buildWalls(pool)
	buildGoal(goals, -1)
	buildGoal(goals, 1)
	buildStands(stadium)
	buildDome(stadium)
	buildLightsAndScreen(stadium)
	buildDesert(scenery)
	sky()
	setupCollisionGroups()
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = Config.CollisionGroups.Arena
		end
	end
	fillWater()
	arena.Parent = Workspace
	return arena
end

return ArenaBuilder
