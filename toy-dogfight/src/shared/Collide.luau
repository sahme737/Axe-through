--!strict
-- Continuous collision against the house. Same code on client and server.
--   Collide.cast(from, delta, radius) -> centre of the sphere where it first touches, surface normal. nil = clear.
--   Collide.blocked(a, b)             -> a wall or furniture stands between two points.
local Collide = {}

export type Cast = (from: Vector3, delta: Vector3, radius: number) -> (Vector3?, Vector3?)

local BACK = 0.15
local params: RaycastParams? = nil
local solid: Instance? = nil -- the map `params` is for

-- The map changes: what was solid is gone.
function Collide.forget()
	params, solid = nil, nil
end

local function filter(): RaycastParams?
	if params and solid and solid.Parent then
		return params
	end
	local house = workspace:FindFirstChild("House")
	if not house then
		return nil -- nothing built yet: nothing to hit
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = { house }
	params, solid = p, house
	return p
end

function Collide.cast(from: Vector3, delta: Vector3, radius: number): (Vector3?, Vector3?)
	local p = filter()
	local length = delta.Magnitude
	if not p or length < 1e-5 then
		return nil, nil
	end
	local dir = delta / length
	if radius > 0 then
		-- start a hair behind: a ball exactly touching a surface would otherwise not see it
		local hit = workspace:Spherecast(from - dir * BACK, radius, dir * (length + BACK), p)
		if hit then
			return from + dir * math.max(0, hit.Distance - BACK), hit.Normal
		end
		-- Roblox spherecasts ignore anything the ball already touches. A ray from the centre still sees it,
		-- so a plane pressed into a surface can never pass through.
		local ray = workspace:Raycast(from, dir * (length + radius * 0.5), p)
		if ray then
			return from + dir * math.max(0, ray.Distance - radius), ray.Normal
		end
		return nil, nil
	end
	local ray = workspace:Raycast(from, delta, p)
	if ray then
		return ray.Position, ray.Normal
	end
	return nil, nil
end

function Collide.blocked(a: Vector3, b: Vector3): boolean
	local p = filter()
	if not p or (b - a).Magnitude < 1e-3 then
		return false
	end
	return workspace:Raycast(a, b - a, p) ~= nil
end

return Collide
