--!strict
-- Shape of the stadium, shared by the server (collision, rules, bots) and clients (camera, effects).
--
-- Cross-section from the middle of the pool outward (heights relative to the world):
--   pool floor (FloorY, FloorDepth below the water) -> the tiled wall curves up out of the floor
--   (BowlRadius) and runs vertical up to the lip (LipY, just above the water) -> right there a solid
--   sand quarter pipe (WallRadius, grey coping band at its foot, chrome rail over the waterline)
--   rises to vertical, goes straight up WallHeight more to WallTopY, which is the top of the stand
--   front wall (chevron strip) -> the glass carries on vertically (GlassWallHeight) and then curves
--   inward as the dome up to the ceiling. There is no flat deck.
-- Behind the wall: two tiers of seats with a walkway, the roof edge.
-- An invisible climb-out ramp sits under the lip (EdgeRampWidth x EdgeRampDepth) so a swimming
-- duck drives straight onto the wall; an invisible skirt under it slopes down to the pool wall so
-- nothing gets wedged underneath.
--
-- Every ring is the same rounded rectangle (the pool outline) grown outward by an offset:
-- point = edge.Point + edge.Normal * offset. Negative offsets are inside the pool.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local A = Config.Arena
local G = Config.Goal
local BS = A.BoostStrips

local Geo = {}

Geo.WaterY = A.Origin.Y
Geo.FloorY = A.Origin.Y - A.FloorDepth
Geo.LipY = A.Origin.Y + A.LipHeight -- pool edge: coping and the foot of the curved wall
Geo.DeckY = Geo.LipY -- old name, kept for callers
Geo.WallOffset = A.WallRadius -- pool edge -> vertical face of the sand wall (and the glass above)
Geo.GlassWallOffset = Geo.WallOffset
Geo.WallTopY = Geo.LipY + A.WallRadius + A.WallHeight -- top of the sand wall = stand front wall top
Geo.GlassTopY = Geo.WallTopY + A.GlassWallHeight -- the dome starts curving in here
Geo.CeilingY = A.Origin.Y + A.CeilingHeight
Geo.StandOffset = Geo.WallOffset -- front face of the stand front wall (the sand wall's vertical part)
Geo.FrontWallTopY = Geo.WallTopY
Geo.BowlTopY = Geo.FloorY + A.BowlRadius -- underwater, the wall starts curving into the floor here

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
-- Wall profile. u runs 0..4: 0-1 the sand quarter pipe (pool edge to vertical), 1-2 the vertical
-- sand wall, 2-3 the vertical glass, 3-4 the dome curving inward to the ceiling. Returns (offset from
-- the pool edge, world height).
----------------------------------------------------------------------------------------------------
local WALL_CY = Geo.LipY + A.WallRadius -- centre height of the quarter pipe's circle (at offset 0)

function Geo.shell(u: number): (number, number)
	local R = A.WallRadius
	if u <= 1 then
		local th = math.max(u, 0) * math.pi / 2
		return R * math.sin(th), Geo.LipY + R * (1 - math.cos(th))
	elseif u <= 2 then
		return R, WALL_CY + (u - 1) * A.WallHeight
	elseif u <= 3 then
		return R, Geo.WallTopY + (u - 2) * A.GlassWallHeight
	end
	local phi = math.min(u - 3, 1) * math.pi / 2
	return R - A.DomeInset * (1 - math.cos(phi)), Geo.GlassTopY + (Geo.CeilingY - Geo.GlassTopY) * math.sin(phi)
end

-- Underwater bowl profile, v 0..1 from the bottom of the vertical pool wall (offset 0, BowlTopY) to
-- the floor (offset -BowlRadius, FloorY).
function Geo.bowl(v: number): (number, number)
	local rb = A.BowlRadius
	local th = math.clamp(v, 0, 1) * math.pi / 2
	return -rb * (1 - math.cos(th)), Geo.BowlTopY - rb * math.sin(th)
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

-- Signed distance on XZ to the edge of the open playing area. With no deck that is the pool edge:
-- beyond it is the curved wall, which is ridden but not a place to stand.
function Geo.playDistance(pos: Vector3): number
	return Geo.signedDistance(pos)
end

-- Height of the curved sand wall's surface at an offset outward from the pool edge (0..WallRadius).
local function wallY(d: number): number
	local R = A.WallRadius
	local x = math.clamp(d, 0, R)
	return WALL_CY - math.sqrt(R * R - x * x)
end

-- Height of the solid surface under a point: the pool floor (curving up into the walls), the
-- climb-out ramp under the lip, or the curved sand wall. Beyond the vertical wall it returns the
-- ceiling.
function Geo.groundY(pos: Vector3): number
	local d = Geo.signedDistance(pos)
	if d < 0 then
		local inset = -d
		local y = Geo.FloorY
		local rb = A.BowlRadius
		if inset < rb then
			local k = rb - inset
			y = Geo.BowlTopY - math.sqrt(rb * rb - k * k)
		end
		if inset < A.EdgeRampWidth then
			local bottom = Geo.WaterY - A.EdgeRampDepth
			y = math.max(y, Geo.LipY - (inset / A.EdgeRampWidth) * (Geo.LipY - bottom))
		end
		return y
	end
	if d < A.WallRadius then
		return wallY(d)
	end
	return Geo.CeilingY
end

-- Height of the pool floor under a point, following the bowl curve but ignoring the invisible
-- climb-out ramp (which only covers the top EdgeRampDepth studs). Meant for points in the basin;
-- at or past the pool edge it returns the top of the bowl curve.
function Geo.floorY(pos: Vector3): number
	local d = Geo.signedDistance(pos)
	local rb = A.BowlRadius
	local inset = -d
	if inset >= rb then
		return Geo.FloorY
	end
	local k = rb - math.max(inset, 0)
	return Geo.BowlTopY - math.sqrt(math.max(rb * rb - k * k, 0))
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

-- Keep a point on the open playing area (the water), `margin` in from the pool edge. Used by bots
-- for targets and by effects for markers.
function Geo.clampInside(pos: Vector3, margin: number): Vector3
	return pullInside(pos, margin, Geo.playDistance)
end

-- Keep a point inside the water basin, `margin` in from the pool edge.
function Geo.clampInPool(pos: Vector3, margin: number): Vector3
	return pullInside(pos, margin, Geo.signedDistance)
end

-- Behind the wall or glass, inside the curved wall, below the pool floor or over the ceiling.
function Geo.isOutOfBounds(pos: Vector3, margin: number): boolean
	local d = Geo.signedDistance(pos)
	if d > Geo.WallOffset + margin then
		return true
	end
	if pos.Y > Geo.CeilingY + margin then
		return true
	end
	if d < 0 then
		return pos.Y < Geo.FloorY - margin
	end
	if d < A.WallRadius then
		return pos.Y < wallY(d) - margin
	end
	return pos.Y < Geo.WallTopY - margin -- behind the vertical sand wall
end

-- Gap (studs) between a point and the curved sand wall / vertical wall above it, measured toward the
-- wall (wave 2: the server uses it to tell a wall-riding duck from one hovering in the air). Points
-- over the water measure flat to the foot of the wall. Above the glass it still measures to the vertical
-- face, so a duck riding the dome's inward curve reads further off than it is.
function Geo.wallGap(pos: Vector3): number
	local d = Geo.signedDistance(pos)
	if d < 0 then
		return -d -- over the water: flat distance to the foot of the wall
	end
	local R = A.WallRadius
	if pos.Y >= WALL_CY then
		return R - d
	end
	local dy = WALL_CY - pos.Y
	return R - math.sqrt(d * d + dy * dy)
end

-- Sunk into the curved wall or slipped behind it (outside the basin, below the surface).
function Geo.isBuried(pos: Vector3, depth: number): boolean
	return Geo.signedDistance(pos) > 0.5 and pos.Y < Geo.groundY(pos) - depth
end

----------------------------------------------------------------------------------------------------
-- Goals. Sign -1 is the Blue goal (negative X end), +1 is the Red goal. Each funnel hangs on the
-- curved wall at its end: the lower lip leans out over the water, the mouth faces inward and up
-- (Tilt), the throat rests on the slope. Invisible walls close the space under it.
----------------------------------------------------------------------------------------------------

local goalFrames: { [number]: CFrame } = {}
for _, sign in { -1, 1 } do
	local tilt = math.rad(G.Tilt)
	local centre = A.Origin + Vector3.new(sign * (A.HalfLength + G.EdgeOffset), G.MouthHeight, 0)
	-- the mouth faces inward (-sign on X) and up; the funnel goes the other way
	local facing = Vector3.new(-sign * math.cos(tilt), math.sin(tilt), 0)
	goalFrames[sign] = CFrame.lookAt(centre, centre - facing)
end

-- How far into the pool (from the pool edge) the lowest point of the funnel's lip reaches.
Geo.GoalLipInset = G.MouthRadius * math.sin(math.rad(G.Tilt)) - G.EdgeOffset

-- CFrame at the centre of the funnel mouth. LookVector points into the funnel.
function Geo.goalFrame(sign: number): CFrame
	return goalFrames[if sign < 0 then -1 else 1]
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

-- True when pos (XZ only) is over the closed-off space under either funnel, grown by margin. Bots
-- keep their targets out of it.
function Geo.underGoal(pos: Vector3, margin: number): boolean
	local p = pos - A.Origin
	if math.abs(p.Z) > G.MouthRadius + margin then
		return false
	end
	return math.abs(p.X) - A.HalfLength > -Geo.GoalLipInset - margin
end

-- True when pos is in the closed-off space behind a funnel's throat (under the plate from the back
-- cap to the wall, between the side walls): only the sealed box, so ducks riding the wall beside a
-- goal or sliding off the plate are never caught. Ducks found there are rescued.
function Geo.behindThroat(pos: Vector3): boolean
	for _, sign in { -1, 1 } do
		local lp = Geo.goalFrame(sign):PointToObjectSpace(pos)
		local depth = -lp.Z
		if depth > G.Depth and depth < G.Depth + 5 and math.abs(lp.X) < G.ThroatRadius + 1 and lp.Y < G.ThroatRadius - 1 then
			return true
		end
	end
	return false
end

-- Centre of the funnel mouth: where shots aim and keepers guard.
function Geo.goalTarget(sign: number): Vector3
	return Geo.goalFrame(sign).Position
end

-- Centre of the throat (the far end of the funnel), where suction pulls.
function Geo.goalThroat(sign: number): Vector3
	local cf = Geo.goalFrame(sign)
	return cf.Position + cf.LookVector * G.Depth
end

local SUCTION_COS = math.cos(math.rad(G.SuctionCone))

-- Suction of a goal on a ball centred at pos: an acceleration (studs/s^2) toward the mouth, then
-- the throat, or nil when the ball is out of reach. In front of the mouth it only reaches a cone
-- round the funnel axis (measured from the throat, a little wider than the lip) and fades to 0 at
-- SuctionRadius from the mouth centre; inside the funnel it pulls at full strength.
function Geo.goalSuction(sign: number, pos: Vector3): Vector3?
	local cf = Geo.goalFrame(sign)
	local mouth = cf.Position
	local lp = cf:PointToObjectSpace(pos)
	local depth = -lp.Z
	if depth >= 0 and depth <= G.Depth + 2 and Vector2.new(lp.X, lp.Y).Magnitude <= Geo.goalRadiusAt(depth) + 1 then
		local toThroat = Geo.goalThroat(sign) - pos
		return if toThroat.Magnitude > 0.5 then toThroat.Unit * G.SuctionAccel else nil
	end
	local toMouth = mouth - pos
	local dist = toMouth.Magnitude
	if dist > G.SuctionRadius then
		return nil
	end
	local fade = 1 - dist / G.SuctionRadius
	local fromThroat = pos - Geo.goalThroat(sign)
	if depth >= 0 or fromThroat.Unit:Dot(-cf.LookVector) < SUCTION_COS then
		-- outside the cone: a ball tucked under the lip (well below the mouth, on the pool side)
		-- is pushed out into the pool and up so the cone can take it; anything else is left alone
		local flatOut = Vector3.new(-cf.LookVector.X, 0, -cf.LookVector.Z)
		if flatOut.Magnitude < 0.01 or pos.Y >= mouth.Y - G.MouthRadius * 0.5 then
			return nil
		end
		flatOut = flatOut.Unit
		if (pos - mouth):Dot(flatOut) < -G.MouthRadius * 0.3 then
			return nil
		end
		return flatOut * (G.SuctionAccel * fade) + Vector3.yAxis * (G.SuctionLift * fade)
	end
	local pull = toMouth.Unit * (G.SuctionAccel * fade)
	if pos.Y < mouth.Y then
		pull += Vector3.yAxis * (G.SuctionLift * fade)
	end
	return pull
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

----------------------------------------------------------------------------------------------------
-- Boost strips: glowing chevron strips running up the curved wall (Config.Arena.BoostStrips).
----------------------------------------------------------------------------------------------------
export type Strip = { Point: Vector3, Normal: Vector3, Tangent: Vector3 }

local strips: { Strip } = {}
for _, spot in BS.Spots do
	local e = Geo.edge(spot.Piece, spot.F)
	table.insert(strips, { Point = e.Point, Normal = e.Normal, Tangent = Vector3.new(-e.Normal.Z, 0, e.Normal.X) })
end

-- Where the strips are: the point on the pool outline at the foot of each, its outward normal and
-- the tangent along the outline.
function Geo.boostStrips(): { Strip }
	return strips
end

local UP = Vector3.yAxis
local STRIP_HALF = BS.Width / 2 + 0.5
local STRIP_LOW = Geo.WaterY - 3
local STRIP_HIGH = Geo.WallTopY + 1

-- The push direction (unit, along the surface, pointing DOWN the strip and out into the pool, like
-- the chevrons) when pos (a duck's centre) is on a strip, else nil. Syed: a strip races you back
-- into the pool, it doesn't launch you up the wall. Runs every physics step per duck, so
-- it rejects on height first and then does a few dot products per strip.
-- `extra` widens the catch for a body whose centre sits that far off the wall (the ball's radius)
function Geo.boostStripAt(pos: Vector3, extra: number?): Vector3?
	local e = extra or 0
	local y = pos.Y
	if y < STRIP_LOW - e or y > STRIP_HIGH + e then
		return nil
	end
	local R = A.WallRadius
	for _, s in strips do
		local rx, rz = pos.X - s.Point.X, pos.Z - s.Point.Z
		local a = rx * s.Normal.X + rz * s.Normal.Z -- outward from the pool edge
		if a >= -BS.Reach - e and a <= R then
			local lat = rx * s.Tangent.X + rz * s.Tangent.Z
			if math.abs(lat) <= STRIP_HALF then
				if a <= 0 then
					-- in the water in front of the strip: no push, so ducks can still reach the wall
					return nil
				elseif y >= WALL_CY then
					-- vertical part of the wall: straight down
					if a > R - 4 - e then
						return -UP
					end
				else
					local dy = WALL_CY - y -- the quarter pipe is a circle centred at (0, WALL_CY)
					local dist = math.sqrt(a * a + dy * dy)
					if dist > R - 4 - e and dist > 1e-3 then
						-- tangent down the circle at this angle, curving out over the water at the foot
						return -(s.Normal * (dy / dist) + UP * (a / dist)).Unit
					end
				end
			end
		end
	end
	return nil
end

return Geo
