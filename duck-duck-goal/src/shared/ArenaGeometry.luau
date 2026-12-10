--!strict
-- Shape of the pool, shared by the server (collision, rules, bots) and clients (camera, effects).
-- The pool outline is a rounded rectangle on the XZ plane. Its wall curves down into the floor
-- as a quarter pipe (radius Config.Arena.RampRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local A = Config.Arena
local G = Config.Goal

local Geo = {}

Geo.WaterY = A.Origin.Y
Geo.FloorY = A.Origin.Y - A.FloorDepth
Geo.WallBaseY = A.Origin.Y - A.FloorDepth + A.RampRadius -- where the quarter pipe turns vertical
Geo.WallTopY = A.Origin.Y + A.WallTop

export type Edge = { Point: Vector3, Normal: Vector3 } -- point on the outline (at water height), outward normal

-- Point on the outline at fraction t (0..1) of the way round, with its outward normal.
function Geo.outline(t: number): Edge
	local hl, hw, rc = A.HalfLength, A.HalfWidth, A.CornerRadius
	local sx, sz = hl - rc, hw - rc
	local arc = math.pi * rc / 2
	local pieces = { 2 * sz, arc, 2 * sx, arc, 2 * sz, arc, 2 * sx, arc }
	local total = 0
	for _, len in pieces do
		total += len
	end
	local d = (t % 1) * total
	local i = 1
	while i < #pieces and d > pieces[i] do
		d -= pieces[i]
		i += 1
	end
	local f = math.clamp(d / pieces[i], 0, 1)
	local x, z, nx, nz
	if i == 1 then
		x, z, nx, nz = hl, -sz + f * 2 * sz, 1, 0
	elseif i == 3 then
		x, z, nx, nz = sx - f * 2 * sx, hw, 0, 1
	elseif i == 5 then
		x, z, nx, nz = -hl, sz - f * 2 * sz, -1, 0
	elseif i == 7 then
		x, z, nx, nz = -sx + f * 2 * sx, -hw, 0, -1
	else
		-- corners: i = 2, 4, 6, 8 sweep 0-90, 90-180, 180-270, 270-360 degrees
		local corner = (i - 2) / 2
		local phi = (corner + f) * math.pi / 2
		local cx = if corner == 0 or corner == 3 then sx else -sx
		local cz = if corner == 0 or corner == 1 then sz else -sz
		nx, nz = math.cos(phi), math.sin(phi)
		x, z = cx + rc * nx, cz + rc * nz
	end
	return {
		Point = A.Origin + Vector3.new(x, 0, z),
		Normal = Vector3.new(nx, 0, nz),
	}
end

-- Quarter-pipe profile: for angle theta (0 = floor, pi/2 = vertical) returns
-- (inset from the wall, height relative to the water surface).
function Geo.profile(theta: number): (number, number)
	local q = A.RampRadius
	return q * (1 - math.sin(theta)), -A.FloorDepth + q * (1 - math.cos(theta))
end

-- Signed distance on XZ to the outline (negative inside the pool).
function Geo.signedDistance(pos: Vector3): number
	local p = pos - A.Origin
	local rc = A.CornerRadius
	local qx = math.abs(p.X) - (A.HalfLength - rc)
	local qz = math.abs(p.Z) - (A.HalfWidth - rc)
	local ox, oz = math.max(qx, 0), math.max(qz, 0)
	return math.sqrt(ox * ox + oz * oz) + math.min(math.max(qx, qz), 0) - rc
end

-- Height of the solid surface (floor or ramp) under a point, relative to the world.
function Geo.groundY(pos: Vector3): number
	local inset = -Geo.signedDistance(pos)
	local q = A.RampRadius
	if inset >= q then
		return Geo.FloorY
	elseif inset <= 0 then
		return Geo.WallTopY
	end
	local s = 1 - inset / q
	local c = math.sqrt(math.max(0, 1 - s * s))
	return Geo.FloorY + q * (1 - c)
end

-- Keep a point inside the playable floor area (used by bots for targets).
function Geo.clampInside(pos: Vector3, margin: number): Vector3
	local d = Geo.signedDistance(pos)
	if d <= -margin then
		return pos
	end
	-- pull straight toward the centre until we're margin inside the rounded outline
	local o = Vector3.new(A.Origin.X, pos.Y, A.Origin.Z)
	local lo, hi = 0, 1 -- fraction of the way from the centre to pos
	for _ = 1, 16 do
		local mid = (lo + hi) / 2
		if Geo.signedDistance(o:Lerp(pos, mid)) <= -margin then
			lo = mid
		else
			hi = mid
		end
	end
	return o:Lerp(pos, lo)
end

function Geo.isOutOfBounds(pos: Vector3, margin: number): boolean
	if Geo.signedDistance(pos) > margin then
		return true
	end
	return pos.Y < Geo.FloorY - margin or pos.Y > A.Origin.Y + A.CeilingHeight + margin
end

----------------------------------------------------------------------------------------------------
-- Goals. Sign -1 is the Blue goal (negative X end), +1 is the Red goal.
----------------------------------------------------------------------------------------------------

-- CFrame at the centre of the funnel mouth. LookVector points into the funnel.
function Geo.goalFrame(sign: number): CFrame
	local tilt = math.rad(G.Tilt)
	local centre = A.Origin + Vector3.new(sign * (A.HalfLength - G.InsetFromWall), G.MouthHeight, 0)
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

return Geo
