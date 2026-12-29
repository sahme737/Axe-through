--!strict
-- Small helpers for writing a map file (Shared/Maps/<Id>.luau). See docs/OPS.md 6 and 7.
local Types = require(script.Parent.Parent.Types)

local Tools = {}

-- Same as CFrame.lookAt; written out because the headless test runtime gets lookAt wrong.
function Tools.face(from: Vector3, toward: Vector3): CFrame
	local forward = toward.Unit
	local right = forward:Cross(Vector3.yAxis).Unit
	return CFrame.fromMatrix(from, right, right:Cross(forward), -forward)
end

-- `at` is the point the camera looks at.
function Tools.view(room: string, from: Vector3, at: Vector3, fov: number): Types.View
	return { room = room, cf = Tools.face(from, at - from), fov = fov }
end

-- `n` is filled in by TargetRules. Ids are unique in the whole map and safe as attribute names.
function Tools.target(
	group: "toy" | "smash",
	room: string,
	name: string,
	kind: string,
	radius: number,
	at: Vector3,
	to: Vector3?
): Types.Target
	return { n = 0, id = room .. "_" .. name, group = group, kind = kind, room = room, position = at, to = to, radius = radius }
end
-- kind "gun" (radius 6) or "tank" (radius 7, `to` = other end of its lane)
function Tools.toy(room: string, name: string, kind: string, radius: number, at: Vector3, to: Vector3?): Types.Target
	return Tools.target("toy", room, name, kind, radius, at, to)
end
function Tools.smash(room: string, kind: string, at: Vector3, radius: number?): Types.Target
	return Tools.target("smash", room, kind, kind, radius or 7, at)
end

-- points: key, x, y, z, room, tight?. links: { from, to, to, ... }, each clear for a sphere of radius 6.
function Tools.nav(points: { { any } }, links: { { string } }): ({ Types.NavPoint }, { [string]: number })
	local nav: { Types.NavPoint } = {}
	local ids: { [string]: number } = {}
	for i, p in points do
		assert(not ids[p[1]], "nav point twice: " .. p[1])
		ids[p[1]] = i
		nav[i] = { id = i, position = Vector3.new(p[2], p[3], p[4]), room = p[5], links = {}, tight = p[6] == true }
	end
	for _, row in links do
		local a = assert(ids[row[1]], row[1])
		for i = 2, #row do
			local b = assert(ids[row[i]], row[i])
			if not table.find(nav[a].links, b) then
				table.insert(nav[a].links, b)
				table.insert(nav[b].links, a)
			end
		end
	end
	return nav, ids
end

return Tools
