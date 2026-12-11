--!strict
-- Builds the stadium (see ArenaGeometry for the cross-section): a deep tiled pool whose walls curve
-- into the floor, with light-blue lane stripes; right at the pool edge a solid sand quarter pipe
-- (grey coping, chrome rail over the waterline) rising to the stand front wall with its chevron
-- strip; the glass and dome above it (near invisible, cable net, glowing ribs that run down the
-- sand wall into the pool); four glowing chevron boost strips up the wall at the corners; the
-- funnel goals hanging on the wall at the ends, full of swirling sparks; two tiers of seats, the
-- roof edge and flags; floodlight and chevron light towers; and the hazy mountains and low-poly
-- city outside. All anchored parts, built once at server start. The crowd is added by each client
-- (Crowd controller) so it can cheer without network traffic; the client also waves the flags and
-- swirls the goal sparks.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Workspace = game:GetService("Workspace")
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))
local Net = require(Shared:WaitForChild("Net"))
local StadiumLook = require(Shared:WaitForChild("StadiumLook"))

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

-- Marks a decoration the client hides below a graphics tier (Quality: 1 Low, 2 Medium, 3 High).
local function minQuality(inst: Instance, level: number)
	inst:SetAttribute("MinQuality", level)
end

local function segNormal(e0: Geo.Edge, e1: Geo.Edge): Vector3
	return (e0.Normal + e1.Normal).Unit
end

-- A thin bar from a to b lying flat on a surface with the given normal (width across, thin along
-- the normal). Safe for any direction, including straight up.
local function flatBar(parent: Instance, name: string, a: Vector3, b: Vector3, width: number, thin: number, normal: Vector3, color: Color3, material: Enum.Material?): Part?
	local span = b - a
	if span.Magnitude < 0.05 then
		return nil
	end
	local up = span.Unit
	local right = up:Cross(normal)
	if right.Magnitude < 1e-3 then
		return nil
	end
	right = right.Unit
	local cf = CFrame.fromMatrix((a + b) / 2, right, up)
	return part(parent, name, Vector3.new(width, span.Magnitude, thin), cf, color, material)
end

-- Outline position (0..1 of the way round, by pool-outline arc length) of an outline piece/fraction.
local function outlineT(piece: number, f: number): number
	local total, before = 0, 0
	for p = 1, 8 do
		local len = Geo.pieceLength(p, 0)
		if p < piece then
			before += len
		end
		total += len
	end
	return (before + f * Geo.pieceLength(piece, 0)) / total
end

----------------------------------------------------------------------------------------------------
-- Pool basin: tiled floor with lane stripes, walls curving into the floor, invisible climb-out
-- ramp and skirt, chrome rail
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
		texture(floor, "Tiles", tileId, Enum.NormalId.Top, A.TileSize * 2, A.TileSize * 2, C.PoolTileTint, 0)
	else
		-- grout lines make the floor read as tiles (the bowl hides the bits outside the corners)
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
	-- light-blue lane stripes along X with T ends, and the centre line across
	local stripes = folderIn(folder, "Stripes")
	local floorY = Geo.FloorY + 0.04
	local spacing = 2 * (A.HalfWidth - 24) / (A.FloorStripes + 1)
	local len = 2 * (A.HalfLength - A.FloorStripeInset)
	for k = 1, A.FloorStripes do
		local z = o.Z - (A.HalfWidth - 24) + k * spacing
		local s = part(stripes, "Lane", Vector3.new(len, 0.06, A.FloorStripeWidth), CFrame.new(o.X, floorY, z), C.PoolStripe)
		decor(s)
		s.CastShadow = false
		for _, side in { -1, 1 } do
			local t = part(stripes, "LaneEnd", Vector3.new(A.FloorStripeWidth, 0.06, 6), CFrame.new(o.X + side * len / 2, floorY, z), C.PoolStripe)
			decor(t)
			t.CastShadow = false
		end
	end
	local centre = part(stripes, "Centre", Vector3.new(A.FloorStripeWidth, 0.06, A.HalfWidth * 2 - 30), CFrame.new(o.X, floorY, o.Z), C.PoolStripe)
	decor(centre)
	centre.CastShadow = false

	local walls = folderIn(folder, "Walls")
	local edge = folderIn(folder, "EdgeRamp")
	local rail = folderIn(folder, "Rail")
	local ring = Geo.ring(A.CornerSegments)
	local W = Geo.WaterY
	local lipY = Geo.LipY
	local rampBottom = W - A.EdgeRampDepth
	for i, e0 in ring do
		local e1 = ring[i % #ring + 1]
		local out = segNormal(e0, e1)
		-- vertical tiled pool wall, from where the bowl curve ends up to just under the coping
		local wall = quad(walls, "PoolWall", Geo.at(e0, 0, Geo.BowlTopY - 0.3), Geo.at(e1, 0, Geo.BowlTopY - 0.3), Geo.at(e0, 0, lipY - 0.6), Geo.at(e1, 0, lipY - 0.6), 2, out, C.PoolTile)
		if wall then
			wall.CustomPhysicalProperties = WALL_PHYS
			if tileId ~= "" then
				texture(wall, "Tiles", tileId, Enum.NormalId.Front, A.TileSize * 2, A.TileSize * 2, C.PoolTileTint, 0)
			end
		end
		-- underwater the wall curves smoothly into the floor (a bowl, nothing to wedge in)
		for j = 1, A.BowlSteps do
			local v0, v1 = (j - 1) / A.BowlSteps, j / A.BowlSteps
			local o0, y0 = Geo.bowl(v0)
			local o1, y1 = Geo.bowl(v1)
			local th = (v0 + v1) / 2 * math.pi / 2
			local away = (out * math.cos(th) - UP * math.sin(th)).Unit
			local b = quad(walls, "PoolBowl", Geo.at(e0, o0, y0), Geo.at(e1, o0, y0), Geo.at(e0, o1, y1), Geo.at(e1, o1, y1), 2, away, C.PoolTile)
			if b then
				b.CustomPhysicalProperties = WALL_PHYS
				if tileId ~= "" then
					-- deep under the water: the first detail to go on Low
					minQuality(texture(b, "Tiles", tileId, Enum.NormalId.Front, A.TileSize * 2, A.TileSize * 2, C.PoolTileTint, 0), 2)
				end
			end
		end
		-- invisible climb-out ramp under the lip: a swimming duck drives straight onto the wall
		local ramp = quad(
			edge,
			"ClimbOut",
			Geo.at(e0, -A.EdgeRampWidth, rampBottom),
			Geo.at(e1, -A.EdgeRampWidth, rampBottom),
			Geo.at(e0, 0, lipY - 0.1),
			Geo.at(e1, 0, lipY - 0.1),
			1,
			(out * 0.6 - UP).Unit,
			C.PoolTile
		)
		if ramp then
			ramp.Transparency = 1
			ramp.CastShadow = false
			ramp.CustomPhysicalProperties = PhysicalProperties.new(1, 0.1, 0, 1, 1)
		end
		-- invisible skirt from the ramp's pool-side edge sloping down to the wall, so nothing gets
		-- wedged under the ramp (a buoyant duck under it just slides inward and up off its edge)
		local skirt = quad(
			edge,
			"ClimbOutSkirt",
			Geo.at(e0, -A.EdgeRampWidth, rampBottom),
			Geo.at(e1, -A.EdgeRampWidth, rampBottom),
			Geo.at(e0, 0, rampBottom - A.SkirtDrop),
			Geo.at(e1, 0, rampBottom - A.SkirtDrop),
			1,
			(out + UP).Unit,
			C.PoolTile
		)
		if skirt then
			skirt.Transparency = 1
			skirt.CastShadow = false
		end
		-- chrome rail over the waterline (visual only: ducks and the ball pass through to climb out)
		local r = tube(rail, "Rail", Geo.at(e0, A.RailOffset, W + A.RailHeight), Geo.at(e1, A.RailOffset, W + A.RailHeight), A.RailRadius * 2, C.Rail, Enum.Material.Metal)
		r.Size += Vector3.new(0.3, 0, 0)
		r.Reflectance = 0.25
		decor(r)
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
-- The solid sand quarter pipe (grey coping band at its foot), the vertical glass and the dome
-- (collision), with the panel grid and cable net
----------------------------------------------------------------------------------------------------

local COPING_U = math.asin(math.min(A.CopingWidth / A.WallRadius, 1)) / (math.pi / 2)

-- u values along the wall profile (see Geo.shell): coping, quarter pipe, sand wall, glass, dome
local function shellSteps(): { number }
	local us = { 0, COPING_U }
	for j = 1, A.WallSteps do
		table.insert(us, COPING_U + (1 - COPING_U) * j / A.WallSteps)
	end
	table.insert(us, 2)
	table.insert(us, 3)
	for j = 1, A.DomeSteps do
		table.insert(us, 3 + j / A.DomeSteps)
	end
	return us
end

-- Direction away from the play area at a point of the profile.
local function profileAway(out: Vector3, u: number): Vector3
	if u <= 1 then
		local th = u * math.pi / 2
		return (out * math.sin(th) - UP * math.cos(th)).Unit
	elseif u <= 3 then
		return out
	end
	local phi = (u - 3) * math.pi / 2
	return (out * math.cos(phi) + UP * math.sin(phi)).Unit
end

local function buildWall(folder: Folder)
	local wallFolder = folderIn(folder, "Wall")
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
			if j == 1 then
				o0 = -0.3 -- the coping rounds over the top of the pool wall
			end
			local um = (u0 + u1) / 2
			local sand = um <= 2
			local name = if j == 1 then "Coping" elseif sand then "SandWall" elseif um <= 3 then "Glass" else "Dome"
			local colour = if j == 1 then C.Coping elseif sand then C.SandWall else C.Glass
			local p = quad(if sand then wallFolder else glass, name, Geo.at(e0, o0, y0), Geo.at(e1, o0, y0), Geo.at(e0, o1, y1), Geo.at(e1, o1, y1), if j == 1 then 1 else 2, profileAway(out, um), colour)
			if p then
				p.CustomPhysicalProperties = WALL_PHYS
				if sand then
					p.Reflectance = S.WallReflectance
					if j > 1 and netId ~= "" then
						-- faint panel grid on the sand (the trailer's wall reads as big tiles)
						minQuality(texture(p, "Panels", netId, Enum.NormalId.Front, S.WallGridStudsPerTile, S.WallGridStudsPerTile, C.SandWallGrid, S.WallGridTransparency), S.WallGridMinQuality)
					end
				else
					p.CastShadow = false
					p.Reflectance = if um <= 3 then S.GlassReflectance else 0
					p.Transparency = if um <= 3 then S.GlassTransparency else 1
					-- (the net texture rides a coarser visual shell, buildNet, not these panels)
				end
			end
		end
	end
	-- the net: textured on a coarse visual shell (far fewer Texture instances than one per collision
	-- panel), or a few cable rings until net_grid.png is uploaded
	if netId ~= "" then
		local net = folderIn(folder, "Net")
		local netRing = Geo.ring(S.NetCornerSegments)
		local netUs = { 2, 3 }
		for k = 1, S.NetDomeSteps do
			table.insert(netUs, 3 + k / S.NetDomeSteps)
		end
		for i, e0 in netRing do
			local e1 = netRing[i % #netRing + 1]
			local out = segNormal(e0, e1)
			for j = 1, #netUs - 1 do
				local u0, u1 = netUs[j], netUs[j + 1]
				local o0, y0 = Geo.shell(u0)
				local o1, y1 = Geo.shell(u1)
				local away = profileAway(out, (u0 + u1) / 2)
				local p = quad(net, "NetPanel", Geo.at(e0, o0, y0) - away * 0.6, Geo.at(e1, o0, y0) - away * 0.6, Geo.at(e0, o1, y1) - away * 0.6, Geo.at(e1, o1, y1) - away * 0.6, 0.1, away, C.Net)
				if p then
					p.Transparency = 1
					p.CastShadow = false
					decor(p)
					minQuality(p, S.NetMinQuality)
					texture(p, "Net", netId, Enum.NormalId.Front, S.NetStudsPerTile, S.NetStudsPerTile, C.Net, S.NetTransparency)
				end
			end
		end
	else
		local cables = folderIn(folder, "NetCables")
		for k = 1, S.NetFallbackRings do
			local u = 2.2 + (k - 1) * (1.6 / math.max(1, S.NetFallbackRings - 1))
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

-- Glowing ribs. Over the glass and dome: a white-hot tube with a wide translucent halo up to the
-- apex. On the sand wall: a flat glowing strip lying on the surface, which carries on down the
-- pool wall, round the bowl and a little way across the floor. A rib that would run into a boost
-- strip moves to the strip's edge, so each strip is flanked by a rib like in the trailer.
local function buildRibs(folder: Folder)
	local dome = folderIn(folder, "Dome")
	local strips = folderIn(folder, "RibStrips")
	local total = 0
	for piece = 1, 8 do
		total += Geo.pieceLength(piece, 0)
	end
	local goalT = Geo.pieceLength(1, 0) / 2 / total -- middle of the +X end
	local stripTs = {}
	for _, spot in A.BoostStrips.Spots do
		table.insert(stripTs, outlineT(spot.Piece, spot.F))
	end
	local keepOut = (A.BoostStrips.Width / 2 + 1.5) / total
	local apex = A.Origin + Vector3.new(0, A.CeilingHeight + S.RibApexRise, 0)
	local domeUs = { 2, 3, 3.2, 3.4, 3.6, 3.8, 4 }
	local sandUs = { 0, 0.25, 0.5, 0.75, 1, 2 }
	for k = 0, S.Ribs - 1 do
		local t = (goalT + (k + 0.5) / S.Ribs) % 1
		for _, st in stripTs do
			local diff = (t - st + 0.5) % 1 - 0.5
			if math.abs(diff) < keepOut then
				t = st + (if diff >= 0 then keepOut else -keepOut)
			end
		end
		local e = Geo.outline(t)
		-- glass and dome: tube core + halo
		local pts = {}
		for _, u in domeUs do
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
			minQuality(halo, S.RibHaloMinQuality)
		end
		-- sand wall: flat strips on the surface
		local function strip(a: Vector3, b: Vector3, normal: Vector3)
			-- dimmed so the ducks and the ball stay the brightest things on the wall
			local p = flatBar(strips, "RibStrip", a, b, S.RibStripWidth, 0.15, normal, C.Rib:Lerp(Color3.new(0, 0, 0), S.RibStripDim), Enum.Material.Neon)
			if p then
				p.Size += Vector3.new(0, 0.3, 0)
				p.CastShadow = false
				decor(p)
			end
		end
		for s = 1, #sandUs - 1 do
			local u0, u1 = sandUs[s], sandUs[s + 1]
			local o0, y0 = Geo.shell(u0)
			local o1, y1 = Geo.shell(u1)
			local away = profileAway(e.Normal, (u0 + u1) / 2)
			strip(Geo.at(e, o0, y0) - away * 0.1, Geo.at(e, o1, y1) - away * 0.1, away)
		end
		-- down the pool wall (under the coping), round the bowl and onto the floor
		local inW = -0.1
		local wallTop = Geo.at(e, inW, Geo.LipY - 1)
		local bowlTop = Geo.at(e, inW, Geo.BowlTopY)
		strip(wallTop, bowlTop, e.Normal)
		local prev = bowlTop
		for _, v in { 0.5, 1 } do
			local bo, by = Geo.bowl(v)
			local th = v * math.pi / 2
			local p = Geo.at(e, bo, by) - (e.Normal * math.cos(th) - UP * math.sin(th)) * 0.1
			strip(prev, p, (e.Normal * math.cos(th * 0.75) - UP * math.sin(th * 0.75)).Unit)
			prev = p
		end
		strip(prev, Geo.at(e, -A.BowlRadius - S.RibFloorReach, Geo.FloorY + 0.1), -UP)
	end
end

-- Boost strips: a dark blue band up the sand wall and on up the glass, covered in glowing chevrons
-- ("V V V", as in the trailer). Visual only; the push is Geo.boostStripAt + DuckPhysics.
local DOME_ARC = 0.25 * math.pi * (A.DomeInset + (Geo.CeilingY - Geo.GlassTopY)) -- rough quarter ellipse

-- (offset, height, outward normal) of the wall profile at arc length s from the pool edge.
local function profileAtArc(s: number, out: Vector3): (number, number, Vector3)
	local R = A.WallRadius
	local q = R * math.pi / 2
	local u: number
	if s <= q then
		u = s / q
	elseif s <= q + A.WallHeight then
		u = 1 + (s - q) / A.WallHeight
	elseif s <= q + A.WallHeight + A.GlassWallHeight then
		u = 2 + (s - q - A.WallHeight) / A.GlassWallHeight
	else
		u = 3 + math.min((s - q - A.WallHeight - A.GlassWallHeight) / DOME_ARC, 1)
	end
	local o, y = Geo.shell(u)
	return o, y, profileAway(out, u)
end

local function buildBoostStrips(folder: Folder)
	local BS = A.BoostStrips
	local f = folderIn(folder, "BoostStrips")
	local hw = BS.Width / 2
	local sandArc = A.WallRadius * math.pi / 2 + A.WallHeight
	local spacing = sandArc / BS.Chevrons
	local arm = hw * 0.82
	local rise = arm * math.tan(math.rad(S.BoostChevronAngle))
	local dir = if BS.PointDown then 1 else -1 -- arms rise from the tip ("V") or fall ("^")
	for _, s in Geo.boostStrips() do
		local e: Geo.Edge = { Point = s.Point, Normal = s.Normal }
		local T = s.Tangent
		-- backing band
		for _, span in { { 0, 0.5 }, { 0.5, 1 }, { 1, 2 }, { 2, 3 }, { 3, 3.15 } } do
			local o0, y0 = Geo.shell(span[1])
			local o1, y1 = Geo.shell(span[2])
			local away = profileAway(e.Normal, (span[1] + span[2]) / 2)
			local p0 = Geo.at(e, o0, y0) - away * 0.12
			local p1 = Geo.at(e, o1, y1) - away * 0.12
			local b = quad(f, "BoostBacking", p0 - T * hw, p0 + T * hw, p1 - T * hw, p1 + T * hw, 0.1, away, C.BoostBacking)
			if b then
				b.Transparency = if span[1] >= 2 then 0.6 else S.BoostBackingTransparency
				b.CastShadow = false
				decor(b)
			end
		end
		-- chevrons, evenly up the sand wall and on up the glass
		for k = 0, BS.Chevrons + BS.GlassChevrons - 1 do
			local arcTip = (k + 0.5) * spacing - dir * rise / 2
			local arcEnd = arcTip + dir * rise
			local ot, yt, nt = profileAtArc(math.max(arcTip, 0.3), e.Normal)
			local oe, ye, ne = profileAtArc(math.max(arcEnd, 0.3), e.Normal)
			local tip = Geo.at(e, ot, yt) - nt * 0.25
			for _, side in { -1, 1 } do
				local tipEnd = Geo.at(e, oe, ye) - ne * 0.25 + T * (side * arm)
				local n = ((nt + ne) / 2).Unit
				local bar = flatBar(f, "BoostChevron", tip, tipEnd, S.BoostChevronBar, 0.2, n, C.BoostChevron, Enum.Material.Neon)
				if bar then
					bar.Size += Vector3.new(0, S.BoostChevronBar * 0.6, 0)
					bar.CastShadow = false
					decor(bar)
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Goals
----------------------------------------------------------------------------------------------------

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"

-- A spark emitter on an attachment the client orbits round the funnel axis (Crowd controller):
-- Radius/Depth place it (depth 0 = the mouth plane, negative = in front), Phase/Spin set the orbit,
-- AimDepth/Lean set where it aims (deeper in, leaning along the orbit so particles spiral).
local function swirl(parent: BasePart, radius: number, depth: number, phase: number, spin: number, aimDepth: number, lean: number): Attachment
	local att = Instance.new("Attachment")
	att.Name = "SparkSwirl"
	local pos = Vector3.new(radius * math.cos(phase), radius * math.sin(phase), -depth)
	att.CFrame = CFrame.lookAt(pos, Vector3.new(0, 0, -aimDepth))
	att:SetAttribute("Radius", radius)
	att:SetAttribute("Depth", depth)
	att:SetAttribute("Phase", phase)
	att:SetAttribute("Spin", spin)
	att:SetAttribute("AimDepth", aimDepth)
	att:SetAttribute("Lean", lean)
	att.Parent = parent
	return att
end

local function emitter(att: Attachment, tex: string, c0: Color3, c1: Color3, size0: number, size1: number, rate: number, life: NumberRange, speed: NumberRange, spread: number, emission: number): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = tex
	pe.Color = ColorSequence.new(c0, c1)
	pe.LightEmission = emission
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size0), NumberSequenceKeypoint.new(1, size1) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.75, 0.25), NumberSequenceKeypoint.new(1, 1) })
	pe.Rate = rate
	pe.Lifetime = life
	pe.Speed = speed
	pe.SpreadAngle = Vector2.new(spread, spread)
	pe.RotSpeed = NumberRange.new(-180, 180)
	pe.Rotation = NumberRange.new(0, 360)
	pe.EmissionDirection = Enum.NormalId.Front
	pe.Enabled = false -- the client (Crowd) switches a goal's emitters on while it's in view
	pe:SetAttribute("BaseRate", rate)
	pe.Parent = att
	return pe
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
	local useMesh = MeshKit.has(table.unpack(MeshKit.GoalFunnel))
	-- goal whirlpool (Config.Goal.Whirlpool, client GoalWater) once its assets are uploaded: the
	-- client lines the funnel with spinning water shells, so the old water dressing below (ring
	-- bands, sparkle and foam sheets, spark / glitter / suction emitters) is not built at all.
	-- MeshKit.whirlpool is the one predicate the server and the clients share (it includes the
	-- funnel meshes above, so whirl implies useMesh)
	local whirl = MeshKit.whirlpool()
	local W = G.Whirlpool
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
		-- collision shell (thickness outward); ducks can ride over it and the rim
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
		local function piece(name: string, color: Color3, material: Enum.Material?): BasePart
			local p = MeshKit.piece(name, cf, color, material)
			p.Anchored = true
			p.Parent = goal
			return p
		end
		-- With the whirlpool on, the funnel meshes (modelled for a mouth radius of W.FunnelMeshRadius)
		-- are stretched across the funnel axis by k so the visible funnel matches the collision cone
		-- the water shells are fitted to. A piece's local Z is the funnel axis (MeshKit.piece).
		local function fit(p: BasePart, k: number): BasePart
			if whirl then
				local stretch = Vector3.new(k, k, 1)
				local mesh = p:FindFirstChildOfClass("SpecialMesh")
				if mesh then
					mesh.Scale *= stretch
				end
				p.Size *= stretch
			end
			return p
		end
		local k = G.MouthRadius / W.FunnelMeshRadius
		fit(piece("GoalShell", outerColor), k).Reflectance = G.ShellReflectance
		fit(piece("GoalRim", outerColor), k).Reflectance = G.ShellReflectance
		-- (whirlpool: the inner skin sits just outside the cone, hidden behind the opaque water body)
		local inner = fit(piece("GoalInner", innerColor:Lerp(Color3.new(1, 1, 1), G.InnerLighten), Enum.Material.Neon), W.InnerFit)
		inner.CastShadow = false
		inner.Transparency = if whirl then 0 else G.InnerTransparency
		if whirl then
			-- a dark, matte back behind the throat (the Low tier has no throat piece of its own)
			local back = fit(piece("GoalBack", innerColor:Lerp(Color3.new(0, 0, 0), W.ThroatDarken)), k)
			back.Reflectance = 0
		else
			piece("GoalRings", innerColor:Lerp(Color3.new(1, 1, 0.8), 0.35), Enum.Material.Neon).CastShadow = false
			piece("GoalBack", innerColor, Enum.Material.Neon)
		end
	end

	-- invisible walls closing the space under the funnel (the lower lip hangs over the water), so no
	-- duck or ball gets wedged between the funnel and the curved wall: vertical strips hanging from
	-- the lower lip all the way down into the bowl (dives reach the floor), and a wall down each side
	-- under the funnel's widest line
	local blockers = folderIn(goal, "Blockers")
	local function seal(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3)
		local q = quad(blockers, "Blocker", a, b, c, d, 1, outward, outerColor)
		if q then
			q.Transparency = 1
			q.CastShadow = false
			q.CustomPhysicalProperties = WALL_PHYS
		end
	end
	local bottomY = Geo.FloorY - 1
	local function hang(p0: Vector3, p1: Vector3, outward: Vector3)
		seal(Vector3.new(p0.X, bottomY, p0.Z), Vector3.new(p1.X, bottomY, p1.Z), p0, p1, outward)
	end
	local inward = Vector3.new(sign, 0, 0) -- toward the space under the funnel
	local lipSegs = 8
	for k = 0, lipSegs - 1 do
		local a0 = math.pi + (k / lipSegs) * math.pi
		local a1 = math.pi + ((k + 1) / lipSegs) * math.pi
		hang(ring(a0, 0, 1.2), ring(a1, 0, 1.2), inward)
	end
	local sideSegs = 4
	for _, side in { 0, math.pi } do
		local outward = -right * math.cos(side) -- the far side is toward the funnel
		for k = 0, sideSegs - 1 do
			local d0, d1 = depth * k / sideSegs, depth * (k + 1) / sideSegs
			hang(ring(side, d0, 1), ring(side, d1, 1), outward)
		end
	end

	-- behind the throat: a plate from the back cap's upper edge carrying the shell's top line on down
	-- to the curved wall, ridged along the middle so a ball or duck landing on it rolls off sideways,
	-- and walls down each side, so nothing gets behind the cap into the wedge against the wall
	local capTop = mouth + look * (depth + 1.2) + up * capR
	local reach = 0
	while reach < 14 do
		local p = capTop + look * reach
		if p.Y < Geo.groundY(p) then
			break
		end
		reach += 0.25
	end
	local wallEnd = capTop + look * (reach + 1)
	local w = G.ThroatRadius + 1
	for _, side in { -1, 1 } do
		local eaveK = capTop + right * (side * w) - UP * 1.2
		local eaveW = wallEnd + right * (side * w) - UP * 1.2
		seal(capTop, eaveK, wallEnd, eaveW, -UP)
		-- side wall from the throat's widest line up to the plate's eave, down into the wall
		local eq = mouth + look * depth + right * (side * w)
		local function down(p: Vector3): Vector3
			return Vector3.new(p.X, math.min(p.Y, Geo.groundY(p)) - 3, p.Z)
		end
		seal(down(eq), down(eaveK), eq, eaveK, right * side)
		seal(down(eaveK), down(eaveW), eaveK, eaveW, right * side)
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

	-- orange base ring draped over the curved wall under the funnel, with struts up to the shell
	local under = mouth + look * (depth * 0.7)
	local baseSegs = 14
	local function baseAt(a: number): Vector3
		local p = Vector3.new(under.X + sign * math.sin(a) * G.BaseRadius, 0, under.Z + math.cos(a) * G.BaseRadius)
		return Vector3.new(p.X, Geo.groundY(p) + 0.45, p.Z)
	end
	for k = 0, baseSegs - 1 do
		local t = tube(goal, "BaseRing", baseAt(k / baseSegs * math.pi * 2), baseAt((k + 1) / baseSegs * math.pi * 2), 1.1, C.GoalBase)
		t.Size += Vector3.new(0.5, 0, 0)
		decor(t)
	end
	for _, phi in { -math.pi / 2 - 0.7, -math.pi / 2 + 0.7, -math.pi / 2 } do
		for _, d in { depth * 0.3, depth * 0.8 } do
			local top = ring(phi, d, 0.8)
			local foot = Vector3.new(top.X, Geo.groundY(top) + 0.2, top.Z)
			if top.Y - foot.Y > 1 then
				decor(tube(goal, "Strut", foot, top, 0.45, C.GoalCage, Enum.Material.Metal))
			end
		end
	end

	-- sparkles: a scrolling glitter texture on the inner skin (the client scrolls it inward) ...
	local hot = if isRed then Color3.fromRGB(255, 214, 110) else Color3.fromRGB(200, 236, 255)
	local deep = if isRed then Color3.fromRGB(255, 96, 24) else innerColor
	local white = Color3.fromRGB(255, 250, 235)
	local ss = if whirl then 0 else G.SparkleSegments -- (whirlpool: no sparkle / foam sheets)
	for k = 0, ss - 1 do
		local p0 = (k / ss) * math.pi * 2
		local p1 = ((k + 1) / ss) * math.pi * 2
		local mid = (p0 + p1) / 2
		local radialOut = right * math.cos(mid) + up * math.sin(mid)
		local sheet = quad(goal, "SparkleSheet", ring(p0, 0.5, -0.35), ring(p1, 0.5, -0.35), ring(p0, depth, -0.35), ring(p1, depth, -0.35), 0.05, radialOut, innerColor)
		if sheet then
			sheet.Transparency = 1
			sheet.CastShadow = false
			decor(sheet)
			local t = texture(sheet, "Sparkle", SPARKLES, Enum.NormalId.Front, 3, 3, hot, 0.1)
			t:SetAttribute("Scroll", G.SparkleScroll)
			local foamId = Config.texture("GoalFoam", "")
			if foamId ~= "" then
				-- lighter foam streaks pulled inward over the orange (the client scrolls them)
				local foam = texture(sheet, "Foam", foamId, Enum.NormalId.Front, 8, 8, white, G.FoamTransparency)
				foam:SetAttribute("Scroll", G.FoamScroll)
			end
		end
	end
	-- ... and emitters the client orbits round the axis, so sparks spiral down into the throat
	local emitterPart = part(goal, "Emitter", Vector3.one, CFrame.lookAt(mouth, mouth + look), innerColor)
	emitterPart.Transparency = 1
	decor(emitterPart)
	local light = Instance.new("PointLight")
	light.Color = innerColor
	light.Name = "GoalLight"
	light.Range = G.LightRange
	light.Brightness = G.LightBrightness
	light.Shadows = false
	light.Parent = emitterPart
	if whirl then
		-- the client's GoalWater builds its own modest spray; none of the old emitters exist
		return
	end
	-- streams: bright sparks from just inside the rim, spiralling to the throat
	for k = 0, G.SparkStreams - 1 do
		local phase = k / G.SparkStreams * math.pi * 2
		local att = swirl(emitterPart, G.MouthRadius * 0.82, 0.8, phase, 1, depth * 0.95, 0.6)
		att:SetAttribute("Stream", k)
		emitter(att, SPARKLES, hot, deep, 0.32, 0.06, G.SparkRate, NumberRange.new(1, 1.6), NumberRange.new(8, 12), 14, 1)
	end
	-- glitter: rings of emitters hugging the inner surface at different depths, orbiting at
	-- different speeds, leaving short-lived twinkles that read as glittering rings
	for k = 0, G.GlitterRings - 1 do
		local d = 1.5 + k * (depth - 3) / math.max(1, G.GlitterRings - 1)
		local r = Geo.goalRadiusAt(d) - 0.7
		local spin = (0.7 + 0.25 * k) * (if k % 2 == 0 then 1 else 1.3)
		local att = swirl(emitterPart, r, d, k * 2.4, spin, d + 3, 1.4)
		att:SetAttribute("Glitter", k)
		local pe = emitter(att, SPARKLES, white, hot, 0.22, 0, G.GlitterRate, NumberRange.new(0.5, 0.9), NumberRange.new(1, 3), 60, 1)
		pe.Drag = 2
	end
	-- suction: water streaks swirling down from just inside the lip
	local droplet = Config.texture("DropletStreak", SPARKLES)
	for k = 0, 2 do
		local phase = k / 3 * math.pi * 2 + 0.5
		-- inside the mouth (Syed: the water must run strictly inside the goal)
		local att = swirl(emitterPart, G.MouthRadius * 0.7, 1.5, phase, 0.8, depth * 0.7, 0.5)
		att:SetAttribute("Suction", k)
		local pe = emitter(att, droplet, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 230, 245), G.WaterSize[1], G.WaterSize[2], G.WaterRate, NumberRange.new(0.8, 1.0), NumberRange.new(11, 15), 12, 0.3)
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) })
	end
end

----------------------------------------------------------------------------------------------------
-- Stands, chevron strips, roof and flags
----------------------------------------------------------------------------------------------------

local chevronIndex = 0

-- One row of chevron panels along the ring at `offset`, bottom at y.
local function chevronRow(folder: Folder, offset: number, y: number, detail: number)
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
			local tex = texture(panel, "Chevrons", id, Enum.NormalId.Front, S.ChevronStudsPerTileU, h, WHITE, S.ChevronTextureTransparency)
			if detail > 1 then
				minQuality(tex, detail)
			end
			CollectionService:AddTag(panel, "ChevronPanel")
		end
	end
end

local function buildStands(folder: Folder)
	local stands = folderIn(folder, "Stands")
	local chevrons = folderIn(folder, "Chevrons")
	local ring = Geo.ring(A.StandCornerSegments)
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
		-- (the front wall is the vertical top of the sand wall, built with it)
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
	chevronRow(chevrons, Geo.StandOffset - 0.05, wallTop - S.ChevronHeight - 0.4, 1)
	chevronRow(chevrons, walkOffset + A.WalkwayWidth - 0.05, walkY + (A.WalkwayRise - S.ChevronHeight) / 2, S.UpperChevronMinQuality)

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
	label.Text = "DUCKBALL"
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

----------------------------------------------------------------------------------------------------
-- Stadium looks (Config.Looks, Shared/StadiumLook). The arena is always built in the default look
-- from Config.Colors; another look repaints the parts listed in PAINT below, swaps a few materials
-- and adds the "LookExtras" folder (wall seams, wall cap, roof overhang). Nothing here runs while
-- the default look is selected at startup.
----------------------------------------------------------------------------------------------------

-- "ParentName/PartName" -> Config.Colors key. Rows are sorted into Tread / TreadAlt by their colour.
local PAINT: { [string]: string } = {
	["Wall/SandWall"] = "SandWall",
	["Wall/Coping"] = "Coping",
	["Glass/Glass"] = "Glass",
	["Pool/Floor"] = "PoolTile",
	["Walls/PoolWall"] = "PoolTile",
	["Walls/PoolBowl"] = "PoolTile",
	["Stripes/Lane"] = "PoolStripe",
	["Stripes/LaneEnd"] = "PoolStripe",
	["Stripes/Centre"] = "PoolStripe",
	["Stands/Row"] = "Tread",
	["Stands/Walkway"] = "Aisle",
	["Stands/Back"] = "Wall",
	["Stands/Roof"] = "Roof",
	["Dome/Rib"] = "Rib",
	["Dome/RibHalo"] = "RibHalo",
	["RibStrips/RibStrip"] = "RibStrip",
	["Scenery/Desert"] = "Sand",
}
-- Texture name -> Config.Colors key (its Color3)
local PAINT_TEXTURES: { [string]: string } = {
	Tiles = "PoolTileTint",
	Panels = "SandWallGrid",
}
local TREAD_ALT = 0.35 -- every other seat row is the tread colour blended this far to the riser colour (buildStands)

type Painted = { Part: BasePart, Key: string, Material: Enum.Material }
type PaintedTexture = { Texture: Texture, Key: string, Id: string, Studs: number }
local paintedParts: { Painted }? = nil
local paintedTextures: { PaintedTexture } = {}

local function colourGap(a: Color3, b: Color3): number
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)
end

-- Lists the parts and textures a look repaints, once, while they still wear the default look.
local function indexPaint(arena: Instance): { Painted }
	local list: { Painted } = {}
	local treadAlt = C.Tread:Lerp(C.Riser, TREAD_ALT)
	for _, d in arena:GetDescendants() do
		local parent = d.Parent
		if d:IsA("BasePart") and parent then
			local key = PAINT[parent.Name .. "/" .. d.Name]
			if key == "Tread" and colourGap(d.Color, treadAlt) < colourGap(d.Color, C.Tread) then
				key = "TreadAlt"
			end
			if key then
				table.insert(list, { Part = d, Key = key, Material = d.Material })
			end
		elseif d:IsA("Texture") then
			local key = PAINT_TEXTURES[d.Name]
			if key then
				table.insert(paintedTextures, { Texture = d, Key = key, Id = d.Texture, Studs = d.StudsPerTileU })
			end
		end
	end
	return list
end

local function lookColour(look: Config.Look, key: string): Color3
	if key == "TreadAlt" then
		return StadiumLook.color(look, "Tread"):Lerp(StadiumLook.color(look, "Riser"), TREAD_ALT)
	elseif key == "RibStrip" then
		-- as built: the rib colour dimmed (buildRibs), unless the look names its own
		return look.Colors.RibStrip or C.Rib:Lerp(Color3.new(0, 0, 0), S.RibStripDim)
	end
	return StadiumLook.color(look, key)
end

-- The extra parts of a look: seams on the sand wall, a cap along its top with a soft dark line
-- under the chevron strip, and the roof canopy extended inward. Visual only.
local function buildLookExtras(arena: Instance, look: Config.Look)
	local stadium = arena:FindFirstChild("Stadium")
	if not stadium then
		return
	end
	local old = stadium:FindFirstChild("LookExtras")
	if old then
		old:Destroy()
	end
	if not (look.Seams or look.WallCap or look.Overhang > 0) then
		return
	end
	local X = Config.LookExtras
	local extras = Instance.new("Folder")
	extras.Name = "LookExtras"
	local ring = Geo.ring(A.CornerSegments)

	if look.Seams then
		local seams = folderIn(extras, "WallSeams")
		local colour = StadiumLook.color(look, "WallSeam", C.SandWallGrid)
		local function seam(a: Vector3, b: Vector3, normal: Vector3, level: number)
			local p = flatBar(seams, "WallSeam", a, b, X.SeamWidth, X.SeamThin, normal, colour)
			if p then
				p.Size += Vector3.new(0, 0.2, 0)
				p.Transparency = X.SeamTransparency
				minQuality(p, level)
			end
		end
		local function stepU(j: number): number
			return COPING_U + (1 - COPING_U) * j / A.WallSteps
		end
		-- rings round the wall, on the fold lines between its curved steps
		for _, j in X.SeamRingSteps do
			local u = stepU(math.clamp(j, 1, A.WallSteps))
			local o, y = Geo.shell(u)
			for i, e0 in ring do
				local e1 = ring[i % #ring + 1]
				seam(Geo.at(e0, o, y), Geo.at(e1, o, y), profileAway(segNormal(e0, e1), u), X.SeamRingMinQuality)
			end
		end
		-- up-and-down seams: anywhere on the flat straight sides, on segment lines round the corners
		local lines: { Geo.Edge } = {}
		for piece = 1, 8 do
			if piece % 2 == 1 then
				local n = math.max(1, math.floor(Geo.pieceLength(piece, 0) / X.SeamStraightSpacing + 0.5))
				for k = 0, n - 1 do
					table.insert(lines, Geo.edge(piece, k / n))
				end
			else
				local keepOut = A.BoostStrips.Width / 2 + 1
				for k = 0, A.CornerSegments - 1, math.max(1, X.SeamCornerEvery) do
					local f = k / A.CornerSegments
					local clear = true
					for _, spot in A.BoostStrips.Spots do
						if spot.Piece == piece and math.abs(f - spot.F) * Geo.pieceLength(piece, 0) < keepOut then
							clear = false
						end
					end
					if clear then
						table.insert(lines, Geo.edge(piece, f))
					end
				end
			end
		end
		for _, e in lines do
			for j = 1, A.WallSteps do
				local u0, u1 = stepU(j - 1), stepU(j)
				local o0, y0 = Geo.shell(u0)
				local o1, y1 = Geo.shell(u1)
				seam(Geo.at(e, o0, y0), Geo.at(e, o1, y1), profileAway(e.Normal, (u0 + u1) / 2), X.SeamUpMinQuality)
			end
		end
	end

	if look.WallCap then
		local trim = folderIn(extras, "WallTrim")
		local capColour = StadiumLook.color(look, "WallCap", C.Roof)
		local off = Geo.WallOffset
		local capY = Geo.WallTopY - 0.1
		local shadeTop = Geo.WallTopY - S.ChevronHeight - 0.4
		for i, e0 in ring do
			local e1 = ring[i % #ring + 1]
			local inward = -segNormal(e0, e1)
			local cap = quad(trim, "WallCap", Geo.at(e0, off, capY), Geo.at(e1, off, capY), Geo.at(e0, off, capY + X.CapHeight), Geo.at(e1, off, capY + X.CapHeight), X.CapProud, inward, capColour)
			if cap then
				minQuality(cap, 2)
			end
			local shade = quad(trim, "ShadeLine", Geo.at(e0, off, shadeTop - X.ShadeLineHeight), Geo.at(e1, off, shadeTop - X.ShadeLineHeight), Geo.at(e0, off, shadeTop), Geo.at(e1, off, shadeTop), 0.06, inward, X.ShadeLineColor)
			if shade then
				shade.Transparency = X.ShadeLineTransparency
				minQuality(shade, 2)
			end
		end
	end

	local shadowCasters: { [BasePart]: boolean } = {}
	if look.Overhang > 0 then
		local roof = folderIn(extras, "Overhang")
		local colour = StadiumLook.color(look, "Overhang", C.Roof:Lerp(Color3.new(0, 0, 0), 0.3))
		local topOffset, topY = Geo.standTop()
		local roofY = topY + S.RoofHeight
		local back = topOffset - S.RoofDepth
		local front = back - look.Overhang
		local standRing = Geo.ring(A.StandCornerSegments, 8)
		for i, e0 in standRing do
			local e1 = standRing[i % #standRing + 1]
			local out = segNormal(e0, e1)
			local mid = (e0.Point + e1.Point) / 2
			-- leave the jumbotron (over the +Z stand) in view from the pool
			local screen = out.Z > 0.9 and math.abs(mid.X - A.Origin.X) < X.OverhangScreenGap
			if not screen then
				local slab = quad(roof, "Overhang", Geo.at(e0, front, roofY), Geo.at(e1, front, roofY), Geo.at(e0, back + 0.2, roofY), Geo.at(e1, back + 0.2, roofY), X.OverhangThickness, UP, colour)
				if slab then
					shadowCasters[slab] = true
				end
				quad(roof, "OverhangLip", Geo.at(e0, front, roofY + X.OverhangThickness - X.OverhangLipHeight), Geo.at(e1, front, roofY + X.OverhangThickness - X.OverhangLipHeight), Geo.at(e0, front, roofY + X.OverhangThickness), Geo.at(e1, front, roofY + X.OverhangThickness), 0.6, out, colour:Lerp(Color3.new(0, 0, 0), 0.25))
			end
		end
	end

	for _, d in extras:GetDescendants() do
		if d:IsA("BasePart") then
			decor(d)
			d.CastShadow = shadowCasters[d] == true
			d.CollisionGroup = Config.CollisionGroups.Arena
		end
	end
	extras.Parent = stadium
end

-- Clients wait for this many arena parts before dressing the goals (Crowd): keep it true whenever
-- a look adds or removes parts.
local function countParts(arena: Instance)
	local count = 0
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
		end
	end
	arena:SetAttribute("PartCount", count)
end

-- The mountain ring mesh (Config.Meshes.Ids.MountainRing, tools/blender/env/mountains.py) in place
-- of the wedge mountains and hills, for looks that ask for it and once the mesh is uploaded. The
-- mesh loads in the background; the wedges stay until it is in, and come back if a look without
-- it is switched to.
local mountainRing: MeshPart? = nil
local mountainLoading = false
local wedgeHomes: { [Instance]: Instance } = {}

local function showWedges(scenery: Instance, shown: boolean)
	if shown then
		for folder, parent in wedgeHomes do
			folder.Parent = parent
		end
		table.clear(wedgeHomes)
	else
		for _, name in { "Mountains", "Hills" } do
			local folder = scenery:FindFirstChild(name)
			if folder then
				wedgeHomes[folder] = scenery
				folder.Parent = nil
			end
		end
	end
end

local function applyMountains(arena: Instance, look: Config.Look)
	local scenery = arena:FindFirstChild("Scenery")
	local id = string.match(Config.Meshes.Ids.MountainRing or "", "%d+")
	if not scenery then
		return
	end
	local want = look.MountainMesh and id ~= nil
	local ring = mountainRing
	if ring then
		ring.Parent = if want then scenery else nil
		showWedges(scenery, not want)
		return
	end
	if not want or mountainLoading then
		return
	end
	mountainLoading = true
	task.spawn(function()
		local ok, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. (id :: string)), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
		end)
		mountainLoading = false
		if not ok or typeof(result) ~= "Instance" then
			warn("ArenaBuilder: mountain ring mesh failed to load: " .. tostring(result))
			return
		end
		local mp = result :: MeshPart
		local size = mp.MeshSize * S.MountainRingScale * Vector3.new(1, S.MountainRingHeight, 1)
		local map = Config.texture("MountainRing", "")
		mp.Name = "MountainRing"
		mp.Anchored = true
		mp.Size = size
		-- the mesh sits on y = 0 and a MeshPart pivots at its bounds centre: stand it on the desert floor
		mp.CFrame = CFrame.new(A.Origin.X, Geo.FloorY - 2 + size.Y / 2, A.Origin.Z)
		mp.TextureID = map
		mp.Color = if map ~= "" then S.MountainRingColor else S.MountainRingFallbackColor
		mp.Material = Enum.Material.SmoothPlastic
		mp.CastShadow = false
		mp.CollisionGroup = Config.CollisionGroups.Arena
		decor(mp)
		mountainRing = mp
		-- the look may have changed while the mesh was loading
		if StadiumLook.get().MountainMesh then
			mp.Parent = scenery
			showWedges(scenery, false)
			countParts(arena)
		end
	end)
end

-- True when the named MaterialVariant exists in MaterialService with a colour map. A script cannot
-- set a variant's maps (Rojo builds them from default.project.json), so Config.Textures.SandstoneColor
-- can be filled while the variant is still empty; an empty variant would draw the wall untextured.
-- If the map cannot be read here, the answer is false (plain wall) and a warning says so once.
local variantChecked: { [string]: boolean } = {}
local function variantReady(name: string): boolean
	local known = variantChecked[name]
	if known ~= nil then
		return known
	end
	local variant = MaterialService:FindFirstChild(name)
	local ready = false
	if variant and variant:IsA("MaterialVariant") then
		local ok, map = pcall(function(): string
			return variant.ColorMap
		end)
		if ok then
			ready = map ~= ""
		else
			warn("ArenaBuilder: cannot read MaterialVariant " .. name .. ".ColorMap; the wall keeps its plain material")
		end
	end
	variantChecked[name] = ready
	return ready
end

-- Colours, materials and extra parts of a look (no lighting or water).
local function paintLook(arena: Instance, look: Config.Look)
	local list: { Painted } = paintedParts or indexPaint(arena)
	paintedParts = list
	for _, item in list do
		local p = item.Part
		p.Color = lookColour(look, item.Key)
		p.Material = look.Materials[item.Key] or item.Material
		if item.Key == "SandWall" then
			p.Reflectance = look.WallReflectance
			-- the PBR sandstone (MaterialService.Sandstone, built by Rojo) once its maps are uploaded
			-- (Config.Textures.SandstoneColor filled AND the variant's own maps pasted into
			-- default.project.json: with either missing the wall keeps its plain material)
			p.MaterialVariant = if look.WallVariant ~= "" and Config.texture("SandstoneColor", "") ~= "" and variantReady(look.WallVariant) then look.WallVariant else ""
		elseif item.Key == "Glass" then
			p.Transparency = look.GlassTransparency
			p.Reflectance = look.GlassReflectance
		elseif item.Key == "RibHalo" then
			p.Transparency = look.RibHaloTransparency
		end
	end
	local poolTile = if look.PoolTileTexture ~= "" then Config.texture(look.PoolTileTexture, "") else ""
	for _, item in paintedTextures do
		local tex = item.Texture
		tex.Color3 = lookColour(look, item.Key)
		if item.Key == "SandWallGrid" then
			tex.Transparency = look.WallGridTransparency
		elseif item.Key == "PoolTileTint" then
			-- the look's own floor texture (already the right colour, so no tint), else the built one
			if poolTile ~= "" then
				tex.Texture = poolTile
				tex.StudsPerTileU, tex.StudsPerTileV = look.PoolTileStuds, look.PoolTileStuds
				tex.Color3 = Color3.new(1, 1, 1)
			else
				tex.Texture = item.Id
				tex.StudsPerTileU, tex.StudsPerTileV = item.Studs, item.Studs
			end
		end
	end
	buildLookExtras(arena, look)
	applyMountains(arena, look)
end

-- Puts a whole look on the built arena: colours, materials, extras, terrain water, clouds and
-- Lighting (server side, so it replicates). Used at startup for a non-default Config.Look and by
-- the Studio-only live switch (Workspace attribute "Look").
function ArenaBuilder.applyLook(arena: Folder, look: Config.Look)
	paintLook(arena, look)
	countParts(arena)
	StadiumLook.applyWater(look)
	StadiumLook.applyLighting(look)
end

-- Studio only: the Workspace attribute "Look" switches looks live. A client that changes it in
-- its own view asks over the SetLook remote; live servers ignore that remote.
local function watchLook(arena: Folder)
	-- live servers never connect the handler: the remote exists there but nothing listens
	if not RunService:IsStudio() then
		return
	end
	Net.get(Net.Meta.SetLook).OnServerEvent:Connect(function(_player: Player, name: unknown)
		if StadiumLook.valid(name) then
			Workspace:SetAttribute(StadiumLook.Attribute, name :: string)
		end
	end)
	Workspace:SetAttribute(StadiumLook.Attribute, StadiumLook.name()) -- shows up in the Properties panel
	StadiumLook.changed(function()
		ArenaBuilder.applyLook(arena, StadiumLook.get())
	end)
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
	buildWall(pool)
	buildBoostStrips(stadium)
	buildGoal(goals, -1)
	buildGoal(goals, 1)
	buildStands(stadium)
	buildRibs(stadium)
	buildTowers(stadium)
	buildScenery(scenery)
	sky()
	setupCollisionGroups()
	-- shadows: only the roof canopy (it shades the top rows) casts among the stands, towers and
	-- scenery; hundreds of seat rows and walls casting cost a lot on phones for no visible gain
	for _, f in { stadium, scenery } do
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Roof" then
				d.CastShadow = false
			end
		end
	end
	local count = 0
	for _, d in arena:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = Config.CollisionGroups.Arena
			count += 1
		end
	end
	arena:SetAttribute("PartCount", count)
	fillWater()
	-- a non-default look (Config.Look, or the Studio attribute) goes on before the arena replicates
	if not StadiumLook.isDefault() then
		ArenaBuilder.applyLook(arena, StadiumLook.get())
	end
	arena.Parent = Workspace
	watchLook(arena)
	return arena
end

return ArenaBuilder
