--!strict
-- Builds the stadium (see ArenaGeometry for the cross-section): a tiled pool basin with a vertical
-- edge, grey coping and a chrome rail; the sandy deck; the glass quarter pipe and dome (near
-- invisible, with a cable net and glowing ribs); the funnel goals standing on the deck; the stand
-- front wall, two tiers of seats with chevron strips, the roof edge and flags; floodlight and
-- chevron light towers; and the hazy mountains and low-poly city outside. All anchored parts, built
-- once at server start. The crowd is added by each client (Crowd controller) so it can cheer without
-- network traffic; the client also waves the flags and swirls the goal sparks.
local CollectionService = game:GetService("CollectionService")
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
local S = Config.Stadium

local ArenaBuilder = {}

local WALL_PHYS = PhysicalProperties.new(1, 0.3, 0.5, 1, 1)
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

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

local function folderIn(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- A thin block covering the quad a-b (bottom edge) / c-d (top edge). `outward` says which side the
-- thickness goes. Local +Z points to `outward`, so the Front face (-Z) faces the other way.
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
	local padW = math.min(width * 0.04, 0.5)
	local padH = math.min(height * 0.04, 0.5)
	return part(parent, name, Vector3.new(width + padW, height + padH, thickness), cf, color, material)
end

-- CFrame at the middle of a-b looking toward b (safe for vertical segments).
local function along(a: Vector3, b: Vector3): CFrame
	local dir = b - a
	local upHint = if math.abs(dir.Unit.Y) > 0.99 then Vector3.xAxis else UP
	return CFrame.lookAt((a + b) / 2, b, upHint)
end

-- A cylinder from a to b.
local function tube(parent: Instance, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, material: Enum.Material?): Part
	local len = (b - a).Magnitude
	local p = part(parent, name, Vector3.new(len, diameter, diameter), along(a, b) * CFrame.Angles(0, math.rad(90), 0), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A thin box from a to b (thin in the plane's normal direction).
local function bar(parent: Instance, name: string, a: Vector3, b: Vector3, width: number, depth: number, color: Color3, material: Enum.Material?): Part
	return part(parent, name, Vector3.new(depth, width, (b - a).Magnitude), along(a, b), color, material)
end

local function texture(p: BasePart, name: string, id: string, face: Enum.NormalId, u: number, v: number, color: Color3, transparency: number): Texture
	local t = Instance.new("Texture")
	t.Name = name
	t.Texture = id
	t.Face = face
	t.StudsPerTileU = u
	t.StudsPerTileV = v
	t.Color3 = color
	t.Transparency = transparency
	t.Parent = p
	return t
end

local function segNormal(e0: Geo.Edge, e1: Geo.Edge): Vector3
	return (e0.Normal + e1.Normal).Unit
end

----------------------------------------------------------------------------------------------------
-- Pool basin, coping, rail, deck
----------------------------------------------------------------------------------------------------

local function buildPool(folder: Folder)
	local o = A.Origin
	local floor = part(
		folder,
		"Floor",
		Vector3.new(A.HalfLength * 2 + 20, 4, A.HalfWidth * 2 + 20),
		CFrame.new(o + Vector3.new(0, -A.FloorDepth - 2, 0)),
		C.PoolTile
	)
	floor.CustomPhysicalProperties = WALL_PHYS
	local tileId = Config.texture("PoolTile", "")
	if tileId ~= "" then
		texture(floor, "Tiles", tileId, Enum.NormalId.Top, A.TileSize * 2, A.TileSize * 2, WHITE, 0)
	else
		-- grout lines make the floor read as tiles (the deck slab hides the bits outside the corners)
		local grout = folderIn(folder, "Grout")
		local hx, hz = A.HalfLength, A.HalfWidth
		local x = -math.floor(hx / A.TileSize) * A.TileSize
		while x <= hx do
			decor(part(grout, "Line", Vector3.new(0.25, 0.05, hz * 2), CFrame.new(o + Vector3.new(x, -A.FloorDepth + 0.02, 0)), C.PoolGrout))
			x += A.TileSize
		end
		local z = -math.floor(hz / A.TileSize) * A.TileSize
		while z <= hz do
			decor(part(grout, "Line", Vector3.new(hx * 2, 0.05, 0.25), CFrame.new(o + Vector3.new(0, -A.FloorDepth + 0.02, z)), C.PoolGrout))
			z += A.TileSize
		end
	end
	decor(part(folder, "Centre", Vector3.new(1.2, 0.06, A.HalfWidth * 2 - 8), CFrame.new(o + Vector3.new(0, -A.FloorDepth + 0.03, 0)), C.WaterDeep))

	local walls = folderIn(folder, "Walls")
	local edge = folderIn(folder, "EdgeRamp")
	local deck = folderIn(folder, "Deck")
	local rail = folderIn(folder, "Rail")
	local ring = Geo.ring(A.CornerSegments)
	local W = Geo.WaterY
	local deckY = Geo.DeckY
	local rampBottom = W - A.EdgeRampDepth
	for i, e0 in ring do
		local e1 = ring[i % #ring + 1]
		local out = segNormal(e0, e1)
		-- vertical tiled pool wall, floor to lip
		local wall = quad(walls, "PoolWall", Geo.at(e0, 0, Geo.FloorY - 1), Geo.at(e1, 0, Geo.FloorY - 1), Geo.at(e0, 0, deckY - 0.6), Geo.at(e1, 0, deckY - 0.6), 2, out, C.PoolTile)
		if wall then
			wall.CustomPhysicalProperties = WALL_PHYS
		end
		-- invisible climb-out ramp under the lip: a swimming duck drives straight up onto the deck
		local ramp = quad(
			edge,
			"ClimbOut",
			Geo.at(e0, -A.EdgeRampWidth, rampBottom),
			Geo.at(e1, -A.EdgeRampWidth, rampBottom),
			Geo.at(e0, 0, deckY - 0.1),
			Geo.at(e1, 0, deckY - 0.1),
			1,
			(out * 0.6 - UP).Unit,
			C.PoolTile
		)
		if ramp then
			ramp.Transparency = 1
			ramp.CastShadow = false
			ramp.CustomPhysicalProperties = PhysicalProperties.new(1, 0.1, 0, 1, 1)
		end
		-- invisible skirt from the ramp's pool-side edge to the floor, so nothing gets wedged under the ramp
		local skirt = quad(
			edge,
			"ClimbOutSkirt",
			Geo.at(e0, -A.EdgeRampWidth, Geo.FloorY - 1),
			Geo.at(e1, -A.EdgeRampWidth, Geo.FloorY - 1),
			Geo.at(e0, -A.EdgeRampWidth, rampBottom),
			Geo.at(e1, -A.EdgeRampWidth, rampBottom),
			1,
			out,
			C.PoolTile
		)
		if skirt then
			skirt.Transparency = 1
			skirt.CastShadow = false
		end
		-- grey coping strip round the lip (its inner face is the band just above the water)
		local coping = quad(walls, "Coping", Geo.at(e0, -0.05, deckY + 0.02), Geo.at(e1, -0.05, deckY + 0.02), Geo.at(e0, A.CopingWidth, deckY + 0.02), Geo.at(e1, A.CopingWidth, deckY + 0.02), 1.4, -UP, C.Coping)
		if coping then
			coping.CustomPhysicalProperties = WALL_PHYS
		end
		-- chrome rail (visual only: ducks and the ball pass through so they can climb out)
		local r = tube(rail, "Rail", Geo.at(e0, A.RailOffset, W + A.RailHeight), Geo.at(e1, A.RailOffset, W + A.RailHeight), A.RailRadius * 2, C.Rail, Enum.Material.Metal)
		r.Size += Vector3.new(0.3, 0, 0)
		r.Reflectance = 0.25
		decor(r)
		-- sandy deck from the coping to the stand front wall (runs on under the glass)
		local slab = quad(deck, "Deck", Geo.at(e0, A.CopingWidth, deckY), Geo.at(e1, A.CopingWidth, deckY), Geo.at(e0, Geo.StandOffset, deckY), Geo.at(e1, Geo.StandOffset, deckY), 2, -UP, C.Deck)
		if slab then
			slab.CustomPhysicalProperties = WALL_PHYS
		end
		-- darker groove where the glass starts, so the foot of the ramp reads
		local trim = quad(deck, "GlassFoot", Geo.at(e0, Geo.GlassOffset - 0.6, deckY + 0.03), Geo.at(e1, Geo.GlassOffset - 0.6, deckY + 0.03), Geo.at(e0, Geo.GlassOffset + 0.4, deckY + 0.03), Geo.at(e1, Geo.GlassOffset + 0.4, deckY + 0.03), 0.1, -UP, C.DeckTrim)
		if trim then
			decor(trim)
		end
	end
end

-- The water you see is Roblox terrain water filling exactly the pool basin up to Geo.WaterY. Ducks
-- and the ball are in the "Bodies" collision group, which doesn't collide with terrain, so terrain
-- water puts no forces on them: our own buoyancy in DuckPhysics / Ball still decides everything.
-- Edge voxels whose centre is just outside the outline are filled too (up to a quarter voxel), so
-- the water meets the wall with no gap; that sliver is hidden inside the wall and under the coping.
local function fillWater()
	local Wc = Config.Water
	local terrain = Workspace.Terrain
	terrain.WaterColor = Wc.Color
	terrain.WaterTransparency = Wc.TerrainTransparency
	terrain.WaterReflectance = Wc.TerrainReflectance
	terrain.WaterWaveSize = Wc.WaveSize
	terrain.WaterWaveSpeed = Wc.WaveSpeed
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
				local wet = Geo.signedDistance(c) < res * 0.25 and topGap < res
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

----------------------------------------------------------------------------------------------------
-- Glass quarter pipe + dome (collision), with the cable net
----------------------------------------------------------------------------------------------------

-- u values along the shell profile (see Geo.shell)
local function shellSteps(): { number }
	local us = {}
	for j = 0, A.RampSteps do
		table.insert(us, j / A.RampSteps)
	end
	table.insert(us, 2)
	for j = 1, A.DomeSteps do
		table.insert(us, 2 + j / A.DomeSteps)
	end
	return us
end

local function buildGlass(folder: Folder)
	local glass = folderIn(folder, "Glass")
	local bounds = folderIn(folder, "Bounds")
	local netId = Config.texture("NetGrid", "")
	local ring = Geo.ring(A.CornerSegments)
	local us = shellSteps()
	for i, e0 in ring do
		local e1 = ring[i % #ring + 1]
		local out = segNormal(e0, e1)
		for j = 1, #us - 1 do
			local u0, u1 = us[j], us[j + 1]
			local o0, y0 = Geo.shell(u0)
			local o1, y1 = Geo.shell(u1)
			local um = (u0 + u1) / 2
			-- direction away from the play area at this point of the profile
			local away: Vector3
			if um <= 1 then
				local th = um * math.pi / 2
				away = out * math.sin(th) - UP * math.cos(th)
			elseif um <= 2 then
				away = out
			else
				local phi = (um - 2) * math.pi / 2
				away = out * math.cos(phi) + UP * math.sin(phi)
			end
			local p = quad(glass, if um <= 1 then "Ramp" else "Dome", Geo.at(e0, o0, y0), Geo.at(e1, o0, y0), Geo.at(e0, o1, y1), Geo.at(e1, o1, y1), 2, away.Unit, C.Glass)
			if p then
				p.CustomPhysicalProperties = WALL_PHYS
				p.CastShadow = false
				p.Reflectance = if um <= 1 then S.GlassReflectance else 0
				p.Transparency = if um <= 1 then S.GlassTransparency else 1
				if netId ~= "" then
					texture(p, "Net", netId, Enum.NormalId.Front, S.NetStudsPerTile, S.NetStudsPerTile, C.Net, S.NetTransparency)
				end
			end
		end
	end
	-- the net as a few cable rings until net_grid.png is uploaded
	if netId == "" then
		local cables = folderIn(folder, "NetCables")
		for k = 1, S.NetFallbackRings do
			local u = 0.35 + (k - 1) * (2.6 / math.max(1, S.NetFallbackRings - 1))
			local off, y = Geo.shell(u)
			for i, e0 in ring do
				local e1 = ring[i % #ring + 1]
				local c = tube(cables, "Cable", Geo.at(e0, off - 0.3, y), Geo.at(e1, off - 0.3, y), S.NetCableSize, C.Net)
				c.Size += Vector3.new(0.2, 0, 0)
				c.CastShadow = false
				decor(c)
			end
		end
	end
	local lid = part(bounds, "Lid", Vector3.new(A.HalfLength * 2 + 140, 4, A.HalfWidth * 2 + 140), CFrame.new(A.Origin.X, Geo.CeilingY + 2, A.Origin.Z), WHITE)
	lid.Transparency = 1
	lid.CanQuery = false
	lid.CastShadow = false
	lid.CustomPhysicalProperties = WALL_PHYS
end

-- Glowing ribs: a white-hot core and a wide translucent halo, from the foot of the glass to the apex.
local function buildRibs(folder: Folder)
	local dome = folderIn(folder, "Dome")
	local total = 0
	for piece = 1, 8 do
		total += Geo.pieceLength(piece, 0)
	end
	local goalT = Geo.pieceLength(1, 0) / 2 / total -- middle of the +X end
	local apex = A.Origin + Vector3.new(0, A.CeilingHeight + S.RibApexRise, 0)
	local us = { 0, 0.25, 0.5, 0.75, 1, 2, 2.2, 2.4, 2.6, 2.8, 3 }
	for k = 0, S.Ribs - 1 do
		local e = Geo.outline(goalT + (k + 0.5) / S.Ribs)
		local pts = {}
		for _, u in us do
			local off, y = Geo.shell(u)
			table.insert(pts, Geo.at(e, off - 0.4, y))
		end
		local top = pts[#pts]
		table.insert(pts, top:Lerp(apex, 0.5))
		table.insert(pts, apex)
		for s = 1, #pts - 1 do
			local a, b = pts[s], pts[s + 1]
			local core = tube(dome, "Rib", a, b, S.RibSize, C.Rib, Enum.Material.Neon)
			core.Size += Vector3.new(S.RibSize * 0.5, 0, 0)
			core.CastShadow = false
			decor(core)
			local halo = tube(dome, "RibHalo", a, b, S.RibHaloSize, C.RibHalo, Enum.Material.Neon)
			halo.Size += Vector3.new(S.RibSize * 0.5, 0, 0)
			halo.Transparency = S.RibHaloTransparency
			halo.CastShadow = false
			decor(halo)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Goals
----------------------------------------------------------------------------------------------------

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
			shell.Reflectance = G.ShellReflectance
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
				skin.Transparency = if b % 2 == 0 then G.InnerTransparency else 0.25
			end
		end
		-- rim: a fat tube around the mouth
		local a, bp = ring(p0, 0, 0.6), ring(p1, 0, 0.6)
		local rim = tube(goal, "Rim", a, bp, 2.2, outerColor)
		rim.Size += Vector3.new(0.6, 0, 0)
		rim.CustomPhysicalProperties = WALL_PHYS
		rim.Reflectance = G.ShellReflectance
		if useMesh then
			rim.Transparency = 1
			rim.CastShadow = false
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
		piece("GoalShell", outerColor).Reflectance = G.ShellReflectance
		piece("GoalRim", outerColor).Reflectance = G.ShellReflectance
		local inner = piece("GoalInner", innerColor, Enum.Material.Neon)
		inner.CastShadow = false
		inner.Transparency = G.InnerTransparency
		piece("GoalRings", innerColor:Lerp(Color3.new(1, 1, 0.8), 0.35), Enum.Material.Neon).CastShadow = false
		piece("GoalBack", innerColor, Enum.Material.Neon)
	end

	-- open wire cage behind the throat: hoops narrowing to a point, joined by struts
	local cage = folderIn(goal, "Cage")
	local hoopSegs = 12
	local function cagePoint(phi: number, f: number): Vector3
		local d = depth + 0.4 + f * G.CageDepth
		local r = (G.ThroatRadius + 0.3) * (1 - 0.7 * f)
		return mouth + look * d + (right * math.cos(phi) + up * math.sin(phi)) * r
	end
	for h = 0, G.CageHoops - 1 do
		local f = h / G.CageHoops
		for k = 0, hoopSegs - 1 do
			local a = cagePoint(k / hoopSegs * math.pi * 2, f)
			local b = cagePoint((k + 1) / hoopSegs * math.pi * 2, f)
			local t = tube(cage, "Hoop", a, b, G.CageTube, C.GoalCage, Enum.Material.Metal)
			t.Size += Vector3.new(G.CageTube, 0, 0)
			decor(t)
		end
	end
	for k = 0, G.CageStruts - 1 do
		local phi = k / G.CageStruts * math.pi * 2
		local t = tube(cage, "Strut", cagePoint(phi, 0), cagePoint(phi, 1), G.CageTube, C.GoalCage, Enum.Material.Metal)
		decor(t)
	end

	-- glow and sparks swirling into the funnel: two emitters on attachments the client spins round
	-- the axis (Crowd controller). LookVector of the emitter part points into the funnel.
	local emitterPart = part(goal, "Emitter", Vector3.one, CFrame.lookAt(mouth + look * 1.5, mouth + look * 3), innerColor)
	emitterPart.Transparency = 1
	decor(emitterPart)
	local light = Instance.new("PointLight")
	light.Color = innerColor
	light.Range = 32
	light.Brightness = 2.5
	light.Shadows = false
	light.Parent = emitterPart
	local hot = if isRed then Color3.fromRGB(255, 210, 90) else Color3.fromRGB(190, 230, 255)
	local deep = if isRed then Color3.fromRGB(255, 90, 26) else innerColor
	for k = 0, 1 do
		local att = Instance.new("Attachment")
		att.Name = "SparkSwirl"
		local r = G.MouthRadius * 0.7
		local a = k * math.pi
		local pos = Vector3.new(r * math.cos(a), r * math.sin(a), 0)
		att.CFrame = CFrame.lookAt(pos, Vector3.new(0, 0, -depth * 0.8))
		att:SetAttribute("Radius", r)
		att:SetAttribute("Phase", a)
		att.Parent = emitterPart
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(hot, deep)
		sparks.LightEmission = 1
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.05) })
		sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) })
		sparks.Rate = G.SparkRate / 2
		sparks.Lifetime = NumberRange.new(1.2, 2)
		sparks.Speed = NumberRange.new(5, 9)
		sparks.SpreadAngle = Vector2.new(25, 25)
		sparks.RotSpeed = NumberRange.new(-90, 90)
		sparks.EmissionDirection = Enum.NormalId.Front
		sparks.Parent = att
	end

	-- base disc on the deck under the funnel, and struts up to the shell
	local under = mouth + look * (depth * 0.55)
	local baseCentre = Vector3.new(under.X, Geo.DeckY + 0.5, under.Z)
	local base = part(goal, "Base", Vector3.new(1, G.BaseRadius * 2, G.BaseRadius * 2), CFrame.new(baseCentre) * CFrame.Angles(0, 0, math.rad(90)), C.GoalBase)
	base.Shape = Enum.PartType.Cylinder
	base.CustomPhysicalProperties = WALL_PHYS
	for _, d in { depth * 0.25, depth * 0.85 } do
		for _, side in { -1, 1 } do
			local phi = -math.pi / 2 + side * math.rad(40)
			local top = ring(phi, d, 0.6)
			if top.Y > Geo.DeckY + 1.5 then
				local toward = Vector3.new(baseCentre.X - top.X, 0, baseCentre.Z - top.Z)
				local foot = Vector3.new(top.X, Geo.DeckY + 1, top.Z) + toward * 0.35
				local strut = tube(goal, "Strut", foot, top, 0.5, C.GoalCage, Enum.Material.Metal)
				decor(strut)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Stands, chevron strips, roof and flags
----------------------------------------------------------------------------------------------------

local chevronIndex = 0

-- One row of chevron panels along the ring at `offset`, bottom at y.
local function chevronRow(folder: Folder, offset: number, y: number)
	local id = Config.texture("ChevronOverlay", "")
	local h = S.ChevronHeight
	local slot = S.ChevronLength + S.ChevronPost
	for piece = 1, 8 do
		local count = math.max(1, math.floor(Geo.pieceLength(piece, offset) / slot + 0.5))
		for k = 0, count - 1 do
			local e0 = Geo.edge(piece, k / count)
			local e1 = Geo.edge(piece, (k + 1) / count)
			local p0 = Geo.at(e0, offset, y + h / 2)
			local p1 = Geo.at(e1, offset, y + h / 2)
			local span = p1 - p0
			local len = span.Magnitude
			local dir = span.Unit
			local n = Vector3.new(dir.Z, 0, -dir.X)
			if n:Dot(e0.Normal + e1.Normal) < 0 then
				n = -n
			end
			-- post at the start of the slot
			local post = part(folder, "ChevronPost", Vector3.new(S.ChevronPost, h + 0.6, 0.7), CFrame.lookAt(p0 - n * 0.35, p0 - n * 2), C.ChevronPost)
			decor(post)
			-- the panel itself: matte, its Front face toward the pool
			chevronIndex += 1
			local colour = C.Chevron[(chevronIndex - 1) % #C.Chevron + 1]
			local centre = (p0 + p1) / 2 + dir * (S.ChevronPost / 2) - n * 0.25
			local panel = part(folder, "ChevronPanel", Vector3.new(len - S.ChevronPost, h, 0.4), CFrame.lookAt(centre, centre - n), colour)
			panel.Reflectance = 0
			panel.CastShadow = false
			decor(panel)
			texture(panel, "Chevrons", id, Enum.NormalId.Front, S.ChevronStudsPerTileU, h, WHITE, S.ChevronTextureTransparency)
			CollectionService:AddTag(panel, "ChevronPanel")
		end
	end
end

local function buildStands(folder: Folder)
	local stands = folderIn(folder, "Stands")
	local chevrons = folderIn(folder, "Chevrons")
	local ring = Geo.ring(A.StandCornerSegments)
	local deckY = Geo.DeckY
	local wallTop = Geo.FrontWallTopY
	local walkOffset, walkY = Geo.walkway()
	local topOffset, topY = Geo.standTop()
	local roofY = topY + S.RoofHeight
	local groundY = Geo.FloorY - 2
	local function ringQuad(name: string, o0: number, y0: number, o1: number, y1: number, thickness: number, outward: Vector3?, color: Color3, i: number): Part?
		local e0, e1 = ring[i], ring[i % #ring + 1]
		local out = outward or segNormal(e0, e1)
		local p = quad(stands, name, Geo.at(e0, o0, y0), Geo.at(e1, o0, y0), Geo.at(e0, o1, y1), Geo.at(e1, o1, y1), thickness, out, color)
		if p then
			decor(p)
		end
		return p
	end
	for i = 1, #ring do
		-- low front wall behind the glass (the lower chevron strip runs along its top)
		ringQuad("FrontWall", Geo.StandOffset, deckY - 0.5, Geo.StandOffset, wallTop, A.FrontWallThickness, nil, C.FrontWall, i)
		-- seat rows, two tiers
		for r = 0, 2 * A.StandRows - 1 do
			local off, y = Geo.standRow(r)
			local riser = if r == A.StandRows then A.WalkwayRise else A.StandRowRise
			local colour = if r % 2 == 0 then C.Tread else C.Tread:Lerp(C.Riser, 0.35)
			ringQuad("Row", off, y, off + A.StandRowDepth, y, riser + 0.2, -UP, colour, i)
		end
		-- walkway between the tiers
		ringQuad("Walkway", walkOffset, walkY, walkOffset + A.WalkwayWidth + 0.2, walkY, A.StandRowRise + 0.2, -UP, C.Aisle, i)
		-- back wall, roof canopy and its coloured front lip
		ringQuad("Back", topOffset, groundY, topOffset, roofY + 1, 3, nil, C.Wall, i)
		ringQuad("Roof", topOffset - S.RoofDepth, roofY, topOffset + 1.5, roofY, 1.2, UP, C.Roof, i)
		local lip = ringQuad("RoofLip", topOffset - S.RoofDepth, roofY - 1.8, topOffset - S.RoofDepth, roofY + 1.2, 0.6, nil, C.Chevron[(i - 1) % #C.Chevron + 1], i)
		if lip then
			lip.CastShadow = false
		end
	end
	-- chevron strips: along the top of the front wall, and on the riser behind the walkway
	chevronIndex = 0
	chevronRow(chevrons, Geo.StandOffset - 0.05, wallTop - S.ChevronHeight - 0.4)
	chevronRow(chevrons, walkOffset + A.WalkwayWidth - 0.05, walkY + (A.WalkwayRise - S.ChevronHeight) / 2)

	-- flags on poles round the roof edge (the client waves them)
	local flags = folderIn(folder, "Flags")
	local pole = S.FlagPoleHeight
	for k = 0, S.Flags - 1 do
		local e = Geo.outline((k + 0.5) / S.Flags)
		local base = Geo.at(e, topOffset - 2, roofY + 0.6)
		local top = base + UP * pole
		decor(tube(flags, "FlagPole", base, top, 0.3, WHITE, Enum.Material.Metal))
		local tangent = Vector3.new(-e.Normal.Z, 0, e.Normal.X)
		local hinge = CFrame.fromMatrix(top - UP * (S.FlagSize.Y / 2 + 0.2), tangent, UP)
		local flag = part(flags, "Flag", Vector3.new(S.FlagSize.X, S.FlagSize.Y, 0.12), hinge * CFrame.new(S.FlagSize.X / 2, 0, 0), C.Flags[k % #C.Flags + 1])
		flag.CastShadow = false
		decor(flag)
		flag:SetAttribute("Hinge", hinge)
		flag:SetAttribute("Phase", k * 0.9)
	end
end

----------------------------------------------------------------------------------------------------
-- Towers: floodlights on white lattice trusses, chevron light panels, the jumbotron
----------------------------------------------------------------------------------------------------

local function buildTowers(folder: Folder)
	local towers = folderIn(folder, "Towers")
	local groundY = Geo.FloorY - 2
	local useMesh = MeshKit.has("FloodlightHead", "FloodlightLamps")
	local centre = A.Origin + Vector3.new(0, 8, 0)
	for piece = 2, 8, 2 do
		local e = Geo.edge(piece, 0.5)
		local base = Geo.at(e, S.FloodlightOffset, groundY)
		local headPos = Vector3.new(base.X, A.Origin.Y + S.FloodlightHeight, base.Z)
		local topY = headPos.Y - 5
		-- lattice truss: four poles and zig-zag braces on each face
		local half = 2
		local tangent = Vector3.new(-e.Normal.Z, 0, e.Normal.X)
		local corners = {
			e.Normal * half + tangent * half,
			e.Normal * half - tangent * half,
			-e.Normal * half - tangent * half,
			-e.Normal * half + tangent * half,
		}
		for _, c in corners do
			decor(tube(towers, "TrussPole", base + c, Vector3.new(base.X, topY, base.Z) + c, 0.6, C.Floodlight, Enum.Material.Metal))
		end
		local levels = math.max(1, math.floor((topY - groundY) / 12))
		local step = (topY - groundY) / levels
		for l = 0, levels - 1 do
			local y0, y1 = groundY + l * step, groundY + (l + 1) * step
			for f = 1, 4 do
				local c0, c1 = corners[f], corners[f % 4 + 1]
				if l % 2 == 1 then
					c0, c1 = c1, c0
				end
				local a = Vector3.new(base.X, y0, base.Z) + c0
				local b = Vector3.new(base.X, y1, base.Z) + c1
				decor(tube(towers, "TrussBrace", a, b, 0.3, C.Floodlight, Enum.Material.Metal))
			end
		end
		local cf = CFrame.lookAt(headPos, centre)
		if useMesh then
			local head = MeshKit.piece("FloodlightHead", cf, C.Floodlight, Enum.Material.Metal)
			head.Anchored = true
			head.Parent = towers
			local lamps = MeshKit.piece("FloodlightLamps", cf, WHITE, Enum.Material.Neon)
			lamps.Anchored = true
			lamps.CastShadow = false
			lamps.Parent = towers
		else
			decor(part(towers, "FloodlightFrame", Vector3.new(16, 9, 1.5), cf * CFrame.new(0, 0, 0.8), C.Floodlight, Enum.Material.Metal))
			local lamps = part(towers, "FloodlightLamps", Vector3.new(14.5, 7.9, 0.5), cf, WHITE, Enum.Material.Neon)
			lamps.CastShadow = false
			decor(lamps)
		end
	end

	-- chevron light towers behind each end: stacked downward V outlines in glowing cyan
	local H, Wd = S.ChevronTowerHeight, S.ChevronTowerWidth
	for _, sign in { -1, 1 } do
		for _, z in { -S.ChevronTowerZ, S.ChevronTowerZ } do
			local x = sign * (A.HalfLength + S.ChevronTowerOffset)
			local mid = A.Origin + Vector3.new(x, S.ChevronTowerBaseY + H / 2, z)
			local cf = CFrame.lookAt(mid, Vector3.new(A.Origin.X, mid.Y, z))
			decor(part(towers, "ChevronTowerPole", Vector3.new(2, S.ChevronTowerBaseY - groundY + 2, 2), CFrame.new(x, (groundY + S.ChevronTowerBaseY) / 2, z), C.Floodlight, Enum.Material.Metal))
			local back = part(towers, "ChevronTowerBacking", Vector3.new(Wd, H, 0.5), cf, C.LightTowerBacking)
			back.Transparency = 0.6
			back.CastShadow = false
			decor(back)
			local vs = 6
			local arm = Wd / 2 * 0.85
			local drop = arm * math.tan(math.rad(40))
			for k = 0, vs - 1 do
				local yb = -H / 2 + 2 + k * (H - drop - 3) / (vs - 1)
				local tip = cf * Vector3.new(0, yb, -0.5)
				for _, sx in { -1, 1 } do
					local tipEnd = cf * Vector3.new(sx * arm, yb + drop, -0.5)
					local b = bar(towers, "ChevronTowerBar", tip, tipEnd, 0.9, 0.3, C.LightTowerGlow, Enum.Material.Neon)
					b.Size += Vector3.new(0, 0, 0.6)
					b.CastShadow = false
					decor(b)
				end
			end
		end
	end

	-- jumbotron over the stands on the +Z side (Match writes the score into Jumbotron.Screen.Score)
	local topOffset, topY = Geo.standTop()
	local size = S.Jumbotron
	local screenPos = A.Origin + Vector3.new(0, topY + S.RoofHeight + size.Y / 2 + 6, A.HalfWidth + topOffset - 6)
	local frame = part(towers, "JumbotronFrame", Vector3.new(size.X + 4, size.Y + 4, 3), CFrame.lookAt(screenPos, screenPos - Vector3.zAxis), Color3.fromRGB(40, 44, 56))
	decor(frame)
	local screen = part(towers, "Jumbotron", Vector3.new(size.X, size.Y, 0.5), frame.CFrame * CFrame.new(0, 0, -1.6), Color3.fromRGB(10, 14, 30))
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
	label.TextColor3 = WHITE
	label.RichText = true
	label.Text = "DUCK DUCK GOAL!"
	label.Parent = gui
	local legH = screenPos.Y - size.Y / 2 - (topY + S.RoofHeight)
	decor(part(towers, "JumbotronLeg", Vector3.new(3, legH + 2, 3), CFrame.new(screenPos - Vector3.new(0, size.Y / 2 + legH / 2, -1)), Color3.fromRGB(200, 202, 210), Enum.Material.Metal))
end

----------------------------------------------------------------------------------------------------
-- Outside: desert floor, olive hills, hazy mountains, low-poly city
----------------------------------------------------------------------------------------------------

-- A triangular ridge (two wedges back to back): length along local X, base width d, height h.
local function ridge(parent: Instance, name: string, cf: CFrame, length: number, d: number, h: number, c1: Color3, c2: Color3, material: Enum.Material)
	local a = Instance.new("WedgePart")
	a.Name = name
	a.Anchored = true
	a.Size = Vector3.new(length, h, d / 2)
	a.CFrame = cf * CFrame.new(0, h / 2, -d / 4)
	a.Color = c1
	a.Material = material
	a.Parent = parent
	decor(a)
	local b = a:Clone()
	b.CFrame = cf * CFrame.new(0, h / 2, d / 4) * CFrame.Angles(0, math.pi, 0)
	b.Color = c2
	b.Parent = parent
end

local function buildScenery(folder: Folder)
	local o = A.Origin
	local groundY = Geo.FloorY - 2
	local ground = part(folder, "Desert", Vector3.new(2048, 6, 2048), CFrame.new(o.X, groundY - 3, o.Z), C.Sand, Enum.Material.Sand)
	decor(ground)
	ground.CanCollide = true
	local rng = Random.new(42)
	local function spot(dist: NumberRange, t: number): (Vector3, Vector3)
		local e = Geo.outline(t)
		return Geo.at(e, rng:NextNumber(dist.Min, dist.Max), groundY), e.Normal
	end
	-- near jagged mountains, warm hazy brown
	local mountains = folderIn(folder, "Mountains")
	for i = 1, S.Mountains do
		local pos, n = spot(S.MountainDistance, i / S.Mountains + rng:NextNumber(-0.02, 0.02))
		local h = rng:NextNumber(S.MountainHeight.Min, S.MountainHeight.Max)
		local yaw = math.atan2(n.X, n.Z)
		local peaks = rng:NextInteger(3, 4)
		for p = 1, peaks do
			local scale = if p == 1 then 1 else rng:NextNumber(0.45, 0.8)
			local ph = h * scale
			local cf = CFrame.new(pos + Vector3.new(rng:NextNumber(-60, 60), 0, rng:NextNumber(-60, 60))) * CFrame.Angles(0, yaw + rng:NextNumber(-0.6, 0.6), 0)
			local lit = if p % 2 == 0 then C.Mountain else C.Mountain:Lerp(Color3.fromRGB(200, 192, 185), 0.25)
			ridge(mountains, "Mountain", cf, ph * rng:NextNumber(0.9, 1.6), ph * rng:NextNumber(1.3, 1.8), ph, lit, C.MountainDark, Enum.Material.Rock)
		end
	end
	-- rolling olive-tan hills in front of them
	local hills = folderIn(folder, "Hills")
	for i = 1, S.Hills do
		local pos, n = spot(S.HillDistance, (i + 0.5) / S.Hills + rng:NextNumber(-0.02, 0.02))
		local h = rng:NextNumber(35, 70)
		local yaw = math.atan2(n.X, n.Z) + math.pi / 2 + rng:NextNumber(-0.3, 0.3)
		ridge(hills, "Hill", CFrame.new(pos) * CFrame.Angles(0, yaw, 0), rng:NextNumber(140, 220), h * rng:NextNumber(3, 4), h, C.Hill, C.HillDark, Enum.Material.SmoothPlastic)
	end
	-- low-poly beige city blocks between the stadium and the hills
	local city = folderIn(folder, "City")
	for i = 1, S.CityTowers do
		local pos, n = spot(S.CityDistance, (i + rng:NextNumber(-0.3, 0.3)) / S.CityTowers)
		local h = rng:NextNumber(S.CityHeight.Min, S.CityHeight.Max)
		local w, d = rng:NextNumber(12, 26), rng:NextNumber(12, 26)
		local cf = CFrame.new(pos + UP * (h / 2)) * CFrame.Angles(0, math.atan2(n.X, n.Z) + rng:NextNumber(-0.4, 0.4), 0)
		local colour = C.City[rng:NextInteger(1, #C.City)]
		decor(part(city, "Tower", Vector3.new(w, h, d), cf, colour))
		decor(part(city, "TowerCap", Vector3.new(w * 0.6, 3, d * 0.6), cf * CFrame.new(0, h / 2 + 1.5, 0), colour:Lerp(Color3.new(0, 0, 0), 0.12)))
	end
end

local function sky()
	local terrain = Workspace.Terrain
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Color = WHITE
		clouds.Parent = terrain
	end
end

function ArenaBuilder.build(): Folder
	Workspace.Gravity = Config.Gravity
	local arena = Instance.new("Folder")
	arena.Name = "Arena"
	local pool = folderIn(arena, "Pool") -- everything the camera collides with lives here
	local goals = folderIn(arena, "Goals")
	local stadium = folderIn(arena, "Stadium")
	local scenery = folderIn(arena, "Scenery")
	folderIn(arena, "Ducks")

	buildPool(pool)
	buildGlass(pool)
	buildGoal(goals, -1)
	buildGoal(goals, 1)
	buildStands(stadium)
	buildRibs(stadium)
	buildTowers(stadium)
	buildScenery(scenery)
	sky()
	setupCollisionGroups()
	local count = 0
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = Config.CollisionGroups.Arena
			count += 1
		end
	end
	arena:SetAttribute("PartCount", count)
	fillWater()
	arena.Parent = Workspace
	return arena
end

return ArenaBuilder
