--!strict
-- Shape of the stadium, shared by the server (collision, rules, bots) and clients (camera, effects).
--
-- Cross-section from the middle of the pool outward (heights relative to the world):
--   pool floor (FloorY) -> vertical pool wall up to the lip (DeckY, 1 stud above the water) ->
--   flat sandy deck (DeckWidth studs) -> a glass quarter pipe (GlassRadius) that turns vertical,
--   rises GlassWallHeight more and then curves inward as the dome up to the ceiling.
-- Behind the glass: a low stand front wall, two tiers of seats with a walkway, the roof edge.
-- An invisible climb-out ramp sits under the lip (EdgeRampWidth x EdgeRampDepth) so a swimming
-- duck can drive straight out onto the deck.
--
-- Every ring is the same rounded rectangle (the pool outline) grown outward by an offset:
-- point = edge.Point + edge.Normal * offset.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local A = Config.Arena
local G = Config.Goal

local Geo = {}

Geo.WaterY = A.Origin.Y
Geo.FloorY = A.Origin.Y - A.FloorDepth
Geo.DeckY = A.Origin.Y + A.LipHeight
Geo.GlassOffset = A.DeckWidth -- pool edge -> foot of the glass quarter pipe
Geo.GlassWallOffset = A.DeckWidth + A.GlassRadius -- pool edge -> vertical glass
Geo.GlassTopY = Geo.DeckY + A.GlassRadius + A.GlassWallHeight -- the dome starts curving in here
Geo.CeilingY = A.Origin.Y + A.CeilingHeight
Geo.StandOffset = Geo.GlassWallOffset + A.FrontWallGap -- front face of the stand front wall
Geo.FrontWallTopY = Geo.DeckY + A.FrontWallHeight

export type Edge = { Point: Vector3, Normal: Vector3 } -- point on the pool outline (water height), outward normal

local SX = A.HalfLength - A.CornerRadius
local SZ = A.HalfWidth - A.CornerRadius

----------------------------------------------------------------------------------------------------
-- Outline. Pieces in order: 1 +X side, 2 corner, 3 +Z side, 4 corner, 5 -X side, 6 corner,
-- 7 -Z side, 8 corner. Odd pieces are straight, even ones are quarter circles.
----------------------------------------------------------------------------------------------------

-- Point on piece `piece` at fraction f (0..1) along it, with its outward normal.
function Geo.edge(piece: number, f: number): Edge
	local x, z, nx, nz
	if piece == 1 then
		x, z, nx, nz = A.HalfLength, -SZ + f * 2 * SZ, 1, 0
	elseif piece == 3 then
		x, z, nx, nz = SX - f * 2 * SX, A.HalfWidth, 0, 1
	elseif piece == 5 then
		x, z, nx, nz = -A.HalfLength, SZ - f * 2 * SZ, -1, 0
	elseif piece == 7 then
		x, z, nx, nz = -SX + f * 2 * SX, -A.HalfWidth, 0, -1
	else
		local corner = (piece - 2) / 2 -- 0..3, sweeping 0-90, 90-180, 180-270, 270-360 degrees
		local phi = (corner + f) * math.pi / 2
		local cx = if corner == 0 or corner == 3 then SX else -SX
		local cz = if corner == 0 or corner == 1 then SZ else -SZ
		nx, nz = math.cos(phi), math.sin(phi)
		x, z = cx + A.CornerRadius * nx, cz + A.CornerRadius * nz
	end
	return { Point = A.Origin + Vector3.new(x, 0, z), Normal = Vector3.new(nx, 0, nz) }
end

-- Length of a piece on the ring grown by `offset`.
function Geo.pieceLength(piece: number, offset: number): number
	if piece == 1 or piece == 5 then
		return 2 * SZ
	elseif piece == 3 or piece == 7 then
		return 2 * SX
	end
	return (A.CornerRadius + offset) * math.pi / 2
end

-- Samples round the outline: each straight in `straightSegs` pieces, each corner in `cornerSegs`.
-- Returns the start of every segment; segment i runs from list[i] to list[i % #list + 1].
function Geo.ring(cornerSegs: number, straightSegs: number?): { Edge }
	local list = {}
	local ss = straightSegs or 1
	for piece = 1, 8 do
		local n = if piece % 2 == 1 then ss else cornerSegs
		for k = 0, n - 1 do
			table.insert(list, Geo.edge(piece, k / n))
		end
	end
	return list
end

-- Point on the outline at fraction t (0..1) of the way round, by pool-outline arc length.
function Geo.outline(t: number): Edge
	local total = 0
	for piece = 1, 8 do
		total += Geo.pieceLength(piece, 0)
	end
	local d = (t % 1) * total
	local piece = 1
	while piece < 8 and d > Geo.pieceLength(piece, 0) do
		d -= Geo.pieceLength(piece, 0)
		piece += 1
	end
	return Geo.edge(piece, math.clamp(d / Geo.pieceLength(piece, 0), 0, 1))
end

-- Point on the ring grown by `offset`, at world height y.
function Geo.at(e: Edge, offset: number, y: number): Vector3
	local p = e.Point + e.Normal * offset
	return Vector3.new(p.X, y, p.Z)
end

----------------------------------------------------------------------------------------------------
-- Glass shell profile. u runs 0..3: 0-1 the quarter pipe (deck to vertical), 1-2 the vertical glass,
-- 2-3 the dome curving inward to the ceiling. Returns (offset from the pool edge, world height).
----------------------------------------------------------------------------------------------------
function Geo.shell(u: number): (number, number)
	local R = A.GlassRadius
	if u <= 1 then
		local th = math.max(u, 0) * math.pi / 2
		return A.DeckWidth + R * math.sin(th), Geo.DeckY + R * (1 - math.cos(th))
	elseif u <= 2 then
		return Geo.GlassWallOffset, Geo.DeckY + R + (u - 1) * A.GlassWallHeight
	end
	local phi = math.min(u - 2, 1) * math.pi / 2
	return Geo.GlassWallOffset - A.DomeInset * (1 - math.cos(phi)), Geo.GlassTopY + (Geo.CeilingY - Geo.GlassTopY) * math.sin(phi)
end

----------------------------------------------------------------------------------------------------
-- Distances
----------------------------------------------------------------------------------------------------

-- Signed distance on XZ to the pool outline (negative inside the water basin). Buoyancy, splashes
-- and the terrain water all use this, so "in the pool" means exactly the basin.
function Geo.signedDistance(pos: Vector3): number
	local p = pos - A.Origin
	local rc = A.CornerRadius
	local qx = math.abs(p.X) - SX
	local qz = math.abs(p.Z) - SZ
	local ox, oz = math.max(qx, 0), math.max(qz, 0)
	return math.sqrt(ox * ox + oz * oz) + math.min(math.max(qx, qz), 0) - rc
end

-- Signed distance on XZ to the foot of the glass (negative on the water or the flat deck).
function Geo.playDistance(pos: Vector3): number
	return Geo.signedDistance(pos) - A.DeckWidth
end

-- Height of the solid surface under a point: pool floor, the climb-out ramp under the lip, the
-- deck, or the glass quarter pipe. Beyond the vertical glass it returns the ceiling.
function Geo.groundY(pos: Vector3): number
	local d = Geo.signedDistance(pos)
	if d < 0 then
		local inset = -d
		if inset < A.EdgeRampWidth then
			local bottom = Geo.WaterY - A.EdgeRampDepth
			return math.max(Geo.FloorY, Geo.DeckY - (inset / A.EdgeRampWidth) * (Geo.DeckY - bottom))
		end
		return Geo.FloorY
	end
	local x = d - A.DeckWidth
	if x <= 0 then
		return Geo.DeckY
	end
	local R = A.GlassRadius
	if x < R then
		return Geo.DeckY + R - math.sqrt(R * R - x * x)
	end
	return Geo.CeilingY
end

-- Pull a point toward the centre until it is `margin` inside the given distance field.
local function pullInside(pos: Vector3, margin: number, field: (Vector3) -> number): Vector3
	if field(pos) <= -margin then
		return pos
	end
	local o = Vector3.new(A.Origin.X, pos.Y, A.Origin.Z)
	local lo, hi = 0, 1 -- fraction of the way from the centre to pos
	for _ = 1, 16 do
		local mid = (lo + hi) / 2
		if field(o:Lerp(pos, mid)) <= -margin then
			lo = mid
		else
			hi = mid
		end
	end
	return o:Lerp(pos, lo)
end

-- Keep a point on the playable flat area (water + deck), `margin` in from the foot of the glass.
-- Used by bots for targets.
function Geo.clampInside(pos: Vector3, margin: number): Vector3
	return pullInside(pos, margin, Geo.playDistance)
end

-- Keep a point inside the water basin, `margin` in from the pool edge.
function Geo.clampInPool(pos: Vector3, margin: number): Vector3
	return pullInside(pos, margin, Geo.signedDistance)
end

-- Outside the glass, under the deck, below the pool floor or over the ceiling.
function Geo.isOutOfBounds(pos: Vector3, margin: number): boolean
	local d = Geo.signedDistance(pos)
	if d > Geo.GlassWallOffset + margin then
		return true
	end
	if pos.Y > Geo.CeilingY + margin then
		return true
	end
	if d < 0 then
		return pos.Y < Geo.FloorY - margin
	end
	return pos.Y < Geo.DeckY - margin
end

-- Sunk into the deck or slipped behind the glass (outside the basin, below the surface).
function Geo.isBuried(pos: Vector3, depth: number): boolean
	return Geo.signedDistance(pos) > 0.5 and pos.Y < Geo.groundY(pos) - depth
end

----------------------------------------------------------------------------------------------------
-- Goals. Sign -1 is the Blue goal (negative X end), +1 is the Red goal. They stand on the deck at
-- the two ends, mouth leaning back over the water.
----------------------------------------------------------------------------------------------------

-- CFrame at the centre of the funnel mouth. LookVector points into the funnel.
function Geo.goalFrame(sign: number): CFrame
	local tilt = math.rad(G.Tilt)
	local centre = A.Origin + Vector3.new(sign * (A.HalfLength + G.EdgeOffset), G.MouthHeight, 0)
	-- the mouth faces inward (-sign on X) and up; the funnel goes the other way
	local facing = Vector3.new(-sign * math.cos(tilt), math.sin(tilt), 0)
	return CFrame.lookAt(centre, centre - facing)
end

-- Radius of the funnel at a depth along its axis.
function Geo.goalRadiusAt(depth: number): number
	local f = math.clamp(depth / G.Depth, 0, 1)
	return G.MouthRadius + (G.ThroatRadius - G.MouthRadius) * f
end

-- True when a ball centred at pos is deep enough in the funnel to count.
function Geo.isInGoal(sign: number, pos: Vector3): boolean
	local lp = Geo.goalFrame(sign):PointToObjectSpace(pos)
	local depth = -lp.Z
	if depth < G.ScoreDepth or depth > G.Depth + 4 then
		return false
	end
	return Vector2.new(lp.X, lp.Y).Magnitude < G.ScoreRadius
end

-- True when pos is inside either funnel's cone (grown by margin).
function Geo.insideFunnel(pos: Vector3, margin: number): boolean
	for _, sign in { -1, 1 } do
		local lp = Geo.goalFrame(sign):PointToObjectSpace(pos)
		local depth = -lp.Z
		if depth > -margin and depth < G.Depth + margin then
			local radial = Vector2.new(lp.X, lp.Y).Magnitude
			if radial < Geo.goalRadiusAt(depth) + margin then
				return true
			end
		end
	end
	return false
end

-- Centre of the funnel mouth: where shots aim and keepers guard.
function Geo.goalTarget(sign: number): Vector3
	return Geo.goalFrame(sign).Position
end

----------------------------------------------------------------------------------------------------
-- Stands. Row r runs 0 .. 2 * StandRows - 1 (the first StandRows are tier 1). Returns the offset of
-- the row's front edge from the pool edge and the height of its tread.
----------------------------------------------------------------------------------------------------
function Geo.standRow(r: number): (number, number)
	local n = A.StandRows
	local start = Geo.StandOffset + A.FrontWallThickness
	if r < n then
		return start + r * A.StandRowDepth, Geo.FrontWallTopY + r * A.StandRowRise
	end
	local k = r - n
	local walkOffset, walkY = Geo.walkway()
	return walkOffset + A.WalkwayWidth + k * A.StandRowDepth, walkY + A.WalkwayRise + k * A.StandRowRise
end

-- Front edge offset and floor height of the walkway between the tiers.
function Geo.walkway(): (number, number)
	local n = A.StandRows
	local start = Geo.StandOffset + A.FrontWallThickness
	return start + n * A.StandRowDepth, Geo.FrontWallTopY + n * A.StandRowRise
end

-- Offset of the back of the top row and the height of its tread.
function Geo.standTop(): (number, number)
	local o, y = Geo.standRow(2 * A.StandRows - 1)
	return o + A.StandRowDepth, y
end

export type Section = { Piece: number, F0: number, F1: number }

-- Seating sections (between stair aisles), the same for every row so the aisles line up.
-- F0/F1 are fractions along the piece (for corners: of the quarter turn).
function Geo.sections(): { Section }
	local list = {}
	local topOffset = Geo.standTop()
	local midOffset = (Geo.StandOffset + topOffset) / 2
	for piece = 1, 8 do
		local len = Geo.pieceLength(piece, midOffset)
		local count = math.max(1, math.round(len / A.SectionLength))
		local gap = (A.AisleWidth / len) / 2
		for k = 0, count - 1 do
			table.insert(list, { Piece = piece, F0 = k / count + gap, F1 = (k + 1) / count - gap })
		end
	end
	return list
end

return Geo
