--!strict
-- Round things drawn from straight pieces: finds them, so that one smooth mesh can take their place (Soft.folder, when a map is built) and
-- so that they are baked smooth (tools/harness/dump_cast.luau). The builders go on drawing hoops, pipes and lampshades from cylinders.
--   Round.find(items) -> groups
--     "tube": cylinders of one colour, end to end, each a little turned: a ring, a rim, a hose. path: its corners, loop: it closes
--     "turn": cylinders of one colour on one axis, each a little wider or narrower than the last: a shade, a vase, a dome.
--             path: its axis, foot and top; shape: { radius, height } from the foot up
-- A step that is meant (a pole on its foot, a stand of two plates) stays a step.
--     "band": boxes of one size and colour, end to end, each a little turned: a rim of planks, a flat ring. shape: { side, up } of its
--             section, up = the direction the pieces turn about. Only where it is baked; in the game such boxes stay sharp (Soft.joints)
--   Round.describe(group) -> the mesh it wants (Config/Rounds has them by these numbers) and where that goes; nil: too odd for one
local Round = {}

export type Item = { cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, ball: boolean, box: boolean? }
export type Group = {
	kind: "tube" | "turn" | "band",
	parts: { number },
	path: { Vector3 },
	loop: boolean,
	radius: number, -- of the tube
	shape: { { number } },
	up: Vector3?,
}
export type Wish = { kind: string, sig: { number }, cf: CFrame, unit: Vector3 } -- unit: how many studs one unit of the mesh is, on its axes

local NEAR = 0.85 -- two ends meet when they are nearer than this many diameters
local BEND, ELBOW = math.cos(math.rad(62)), math.cos(math.rad(115)) -- the most one piece turns to the next; the same with a ball in the joint
local EVEN = 1.14 -- pieces of one tube are as thick as each other
local SLOPE = 2.05 -- a step wider than so many of its heights is meant

type End = { item: number, at: Vector3, out: Vector3 }

local function key(x: number, y: number, z: number): number
	return (x * 8192 + y) * 8192 + z
end

local function same(a: Item, b: Item): boolean
	return a.material == b.material
		and math.abs(a.color.R - b.color.R) + math.abs(a.color.G - b.color.G) + math.abs(a.color.B - b.color.B) < 0.004
end

local function tubes(items: { Item }, used: { [number]: boolean }, out: { Group })
	local cells: { [number]: { End } }, balls: { [number]: { number } } = {}, {}
	local ends: { { End } } = {}
	local cell = 4
	local function put(map: any, at: Vector3, value: any)
		local k = key(math.floor(at.X / cell), math.floor(at.Y / cell), math.floor(at.Z / cell))
		map[k] = map[k] or {}
		table.insert(map[k], value)
	end
	for i, item in items do
		if item.box then
			continue
		elseif item.ball then
			put(balls, item.cf.Position, i)
		elseif not used[i] then
			local d = item.cf.XVector * item.size.X / 2
			local pair = {
				{ item = i, at = item.cf.Position - d, out = -item.cf.XVector },
				{ item = i, at = item.cf.Position + d, out = item.cf.XVector },
			}
			ends[i] = pair
			put(cells, pair[1].at, pair[1])
			put(cells, pair[2].at, pair[2])
		end
	end
	local function around(map: any, at: Vector3, reach: number, look: (any) -> ())
		for x = math.floor((at.X - reach) / cell), math.floor((at.X + reach) / cell) do
			for y = math.floor((at.Y - reach) / cell), math.floor((at.Y + reach) / cell) do
				for z = math.floor((at.Z - reach) / cell), math.floor((at.Z + reach) / cell) do
					for _, value in map[key(x, y, z)] or {} do
						look(value)
					end
				end
			end
		end
	end
	local function ballAt(at: Vector3, item: Item): number?
		local r, found = item.size.Y / 2, nil :: number?
		around(balls, at, r * 0.7, function(i: number)
			local ball = items[i]
			if same(ball, item) and (ball.cf.Position - at).Magnitude < r * 0.7 and ball.size.X < r * 2.7 and ball.size.X > r * 1.6 then
				found = i
			end
		end)
		return found
	end
	-- every end looks for the one end that goes on from it; both have to choose each other
	local function follow(e: End): End?
		local item = items[e.item]
		local best: End?, least, rivals = nil, math.huge, 0
		local reach = math.min(item.size.Y * NEAR, 6)
		around(cells, e.at, reach, function(o: End)
			local other = items[o.item]
			local gap = (o.at - e.at).Magnitude
			if
				o.item == e.item
				or gap > reach
				or not same(item, other)
				or math.max(item.size.Y / other.size.Y, other.size.Y / item.size.Y) > EVEN
			then
				return
			end
			local turn = -o.out:Dot(e.out)
			if turn < ELBOW or (turn < BEND and not ballAt(e.at, item)) then
				return
			end
			rivals += if gap < item.size.Y * 0.3 then 1 else 0
			if gap < least then
				best, least = o, gap
			end
		end)
		return if rivals > 1 then nil else best -- a star or a grid
	end
	local link: { [End]: End } = {}
	for _, pair in ends do
		for _, e in pair do
			local o = follow(e)
			if o and follow(o) == e then
				link[e] = o
			end
		end
	end
	local function other(e: End): End
		local pair = ends[e.item]
		return if pair[1] == e then pair[2] else pair[1]
	end
	for i, pair in ends do
		if used[i] then
			continue
		end
		local start, loop = pair[1], false
		while link[start] do -- back to where it begins
			start = other(link[start])
			if start == pair[1] then
				loop = true
				break
			end
		end
		local parts: { number }, path: { Vector3 }, bends = {}, { start.at }, 0
		local at, thick = start, 0
		while true do
			table.insert(parts, at.item)
			thick += items[at.item].size.Y
			local tail = other(at)
			local next = link[tail]
			if not next or (loop and next == start) then
				if loop then
					path[1] = (tail.at + start.at) / 2
				else
					table.insert(path, tail.at)
				end
				break
			end
			if -next.out:Dot(tail.out) < 0.9995 then
				bends += 1
			end
			table.insert(path, (tail.at + next.at) / 2)
			at = next
		end
		if #parts < 2 or bends < (if #parts == 2 then 1 else 1) then
			continue
		end
		local radius = thick / #parts / 2
		local group: Group = { kind = "tube", parts = parts, path = path, loop = loop, radius = radius, shape = {} }
		for _, p in table.clone(parts) do
			used[p] = true
		end
		for _, p in path do
			local ball = ballAt(p, items[parts[1]])
			if ball and not used[ball] then
				used[ball] = true
				table.insert(parts, ball)
			end
		end
		table.insert(out, group)
	end
end

local BANDS = 4 -- fewer planks are a corner, not a curve
local function bands(items: { Item }, used: { [number]: boolean }, out: { Group })
	type Tip = { item: number, axis: number, at: Vector3, out: Vector3 }
	local cells: { [number]: { Tip } } = {}
	local tips: { [number]: { { Tip } } } = {}
	local cell = 4
	for i, item in items do
		if not item.box then
			continue
		end
		local size = { item.size.X, item.size.Y, item.size.Z }
		tips[i] = {}
		for a, d in { item.cf.XVector, item.cf.YVector, item.cf.ZVector } do
			local pair = {}
			for _, sign in { -1, 1 } do
				local tip: Tip = { item = i, axis = a, at = item.cf.Position + d * sign * size[a] / 2, out = d * sign }
				local k = key(math.floor(tip.at.X / cell), math.floor(tip.at.Y / cell), math.floor(tip.at.Z / cell))
				cells[k] = cells[k] or {}
				table.insert(cells[k], tip)
				table.insert(pair, tip)
			end
			tips[i][a] = pair
		end
	end
	local function follow(e: Tip): Tip?
		local item = items[e.item]
		local best: Tip?, least = nil, math.huge
		local reach = math.clamp(item.size.Magnitude * 0.08, 0.1, 1.4)
		for x = math.floor((e.at.X - reach) / cell), math.floor((e.at.X + reach) / cell) do
			for y = math.floor((e.at.Y - reach) / cell), math.floor((e.at.Y + reach) / cell) do
				for z = math.floor((e.at.Z - reach) / cell), math.floor((e.at.Z + reach) / cell) do
					for _, o in cells[key(x, y, z)] or {} do
						local other = items[o.item]
						local gap = (o.at - e.at).Magnitude
						local turn = -o.out:Dot(e.out)
						if
							o.item ~= e.item
							and gap < math.min(reach, least)
							and o.axis == e.axis
							and same(item, other)
							and (item.size - other.size).Magnitude < 0.03 * item.size.Magnitude
							and turn > 0.7
							and turn < 0.9998
						then
							best, least = o, gap
						end
					end
				end
			end
		end
		return best
	end
	for i, axes in tips do
		for a = 1, 3 do
			if used[i] then
				break
			end
			local function run(from: Tip): ({ Tip }, boolean)
				local list: { Tip }, at = {}, from
				while true do
					local next = follow(at)
					if not next or follow(next) ~= at or used[next.item] then
						return list, false
					end
					if next.item == i then
						return list, true
					end
					table.insert(list, next)
					at = tips[next.item][a][if tips[next.item][a][1] == next then 2 else 1]
					if #list > 200 then
						return list, false
					end
				end
			end
			local ahead, loop = run(axes[a][2])
			local back: { Tip } = {}
			if not loop then
				back = run(axes[a][1])
			end
			if #ahead + #back + 1 < BANDS then
				continue
			end
			local parts: { number } = {}
			for n = #back, 1, -1 do
				table.insert(parts, back[n].item)
			end
			table.insert(parts, i)
			for _, tip in ahead do
				table.insert(parts, tip.item)
			end
			local path: { Vector3 } = {}
			local function ends(n: number): (Vector3, Vector3)
				local pair = tips[parts[n]][a]
				local near = items[parts[if n > 1 then n - 1 else 2]].cf.Position
				local first = (pair[1].at - near).Magnitude < (pair[2].at - near).Magnitude
				if n == 1 then
					first = not first
				end
				return pair[if first then 1 else 2].at, pair[if first then 2 else 1].at
			end
			for n = 1, #parts do
				local head = ends(n)
				if n > 1 then
					local _, tail = ends(n - 1)
					table.insert(path, (head + tail) / 2)
				elseif loop then
					local _, tail = ends(#parts)
					table.insert(path, (head + tail) / 2)
				else
					table.insert(path, head)
				end
			end
			if not loop then
				local _, tail = ends(#parts)
				table.insert(path, tail)
			end
			local one, two = items[parts[1]], items[parts[2]]
			local size = { one.size.X, one.size.Y, one.size.Z }
			local dirs = { one.cf.XVector, one.cf.YVector, one.cf.ZVector }
			local turned = { two.cf.XVector, two.cf.YVector, two.cf.ZVector }
			local b, c = a % 3 + 1, (a + 1) % 3 + 1
			local up = if dirs[b]:Dot(turned[b]) > dirs[c]:Dot(turned[c]) then b else c
			if dirs[up]:Dot(turned[up]) < 0.999 then
				continue -- twisted
			end
			for _, p in parts do
				used[p] = true
			end
			table.insert(out, {
				kind = "band" :: "band",
				parts = parts,
				path = path,
				loop = loop,
				radius = 0,
				shape = { { size[if up == b then c else b], size[up] } },
				up = dirs[up],
			})
		end
	end
end

local function turns(items: { Item }, used: { [number]: boolean }, out: { Group })
	type Ring = { i: number, lo: number, hi: number }
	local lines: { [string]: { Ring } } = {}
	for i, item in items do
		if item.ball or item.box or used[i] then
			continue
		end
		local d = item.cf.XVector
		if d.Y < -0.001 or (math.abs(d.Y) <= 0.001 and (d.X < -0.001 or (math.abs(d.X) <= 0.001 and d.Z < 0))) then
			d = -d
		end
		local mid = item.cf.Position:Dot(d)
		local foot = item.cf.Position - d * mid
		local name = `{math.round(d.X * 100)},{math.round(d.Y * 100)},{math.round(d.Z * 100)}|{math.round(foot.X * 8)},{math.round(
			foot.Y * 8
		)},{math.round(foot.Z * 8)}`
		lines[name] = lines[name] or {}
		table.insert(lines[name], { i = i, lo = mid - item.size.X / 2, hi = mid + item.size.X / 2 })
	end
	for _, line in lines do
		if #line < 3 then
			continue
		end
		table.sort(line, function(a: Ring, b: Ring): boolean
			return if a.lo == b.lo then a.i < b.i else a.lo < b.lo
		end)
		local taken: { [number]: boolean } = {}
		for n, first in line do
			if taken[n] then
				continue
			end
			local run = { first }
			local at = { n }
			local last = first
			for m = n + 1, #line do
				local q = line[m]
				local a, b = items[last.i], items[q.i]
				local gap = q.lo - last.hi
				if gap > 0.08 then
					break
				end
				local step = math.abs(a.size.Y - b.size.Y) / 2
				if
					not taken[m]
					and gap > -0.3 * math.min(a.size.X, b.size.X)
					and same(a, b)
					and step > 1e-3
					and step <= SLOPE * math.min(a.size.X, b.size.X)
				then
					table.insert(run, q)
					table.insert(at, m)
					last = q
				end
			end
			if #run < 3 then
				continue
			end
			local parts, shape = {}, {}
			for k, q in run do
				taken[at[k]], used[q.i] = true, true
				table.insert(parts, q.i)
				local top = if run[k + 1] then run[k + 1].lo else q.hi
				table.insert(shape, { items[q.i].size.Y / 2, top - q.lo })
			end
			local item = items[first.i]
			local d = item.cf.XVector
			if d.Y < -0.001 or (math.abs(d.Y) <= 0.001 and (d.X < -0.001 or (math.abs(d.X) <= 0.001 and d.Z < 0))) then
				d = -d
			end
			local foot = item.cf.Position - d * item.size.X / 2
			table.insert(out, {
				kind = "turn" :: "turn",
				parts = parts,
				path = { foot, foot + d * (run[#run].hi - run[1].lo) },
				loop = false,
				radius = 0,
				shape = shape,
			})
		end
	end
end

function Round.find(items: { Item }): { Group }
	local out: { Group }, used: { [number]: boolean } = {}, {}
	turns(items, used, out)
	tubes(items, used, out)
	bands(items, used, out)
	return out
end

-- Which mesh -----------------------------------------------------------------------------------------------------------------

local LEVELS = 12 -- a turned shape is known by its width at so many heights
local LONG = 40 -- corners of a path, at most

local function turned(shape: { { number } }): { number }
	local tall, wide = 0, 0
	for _, ring in shape do
		tall += ring[2]
		wide = math.max(wide, ring[1])
	end
	local out: { number }, n, foot = {}, 1, 0
	for i = 0, LEVELS - 1 do -- between the middles of the rings
		local y = (i + 0.5) / LEVELS * tall
		while n < #shape and y > foot + shape[n][2] / 2 + 1e-9 do
			if n + 1 <= #shape and y > foot + shape[n][2] + shape[n + 1][2] / 2 then
				foot += shape[n][2]
				n += 1
			else
				break
			end
		end
		local mid = foot + shape[n][2] / 2
		local next = shape[math.min(n + 1, #shape)]
		local reach = shape[n][2] / 2 + next[2] / 2
		local t = if n < #shape then math.clamp((y - mid) / reach, 0, 1) else 0
		table.insert(out, (shape[n][1] + (next[1] - shape[n][1]) * t) / wide)
	end
	return out
end

function Round.describe(group: Group): Wish?
	local path = group.path
	if group.kind == "turn" then
		local axis = path[2] - path[1]
		local wide = 0
		for _, ring in group.shape do
			wide = math.max(wide, ring[1])
		end
		local y = axis.Unit
		local x = (if math.abs(y.X) < 0.9 then Vector3.xAxis else Vector3.zAxis):Cross(y).Unit
		return {
			kind = "turn",
			sig = turned(group.shape),
			cf = CFrame.fromMatrix(path[1], x, y, x:Cross(y)),
			unit = Vector3.new(wide, axis.Magnitude, wide),
		}
	elseif group.kind ~= "tube" or #path < 3 or #path > LONG then
		return nil
	end
	-- part of a circle? the middles of its pieces lie on it
	local mids: { Vector3 } = {}
	for i = 1, if group.loop then #path else #path - 1 do
		table.insert(mids, (path[i] + path[i % #path + 1]) / 2)
	end
	if #mids >= 4 then
		local a, b, c = mids[1], mids[1 + #mids // 3], mids[1 + 2 * #mids // 3]
		local u, w = b - a, c - a
		local n = u:Cross(w)
		if n.Magnitude > 1e-3 then
			local mid = a + (n:Cross(u) * w:Dot(w) + w:Cross(n) * u:Dot(u)) / (2 * n:Dot(n))
			local r = (a - mid).Magnitude
			local axis = n.Unit
			local round = true
			for _, p in mids do
				round = round and math.abs((p - mid).Magnitude - r) < 0.03 * r and math.abs((p - mid):Dot(axis)) < 0.03 * r
			end
			if round then
				local from = if group.loop then a - mid else path[1] - mid
				local x = (from - axis * from:Dot(axis)).Unit
				local z = x:Cross(axis)
				local angle = math.pi * 2
				if not group.loop then
					local to = path[#path] - mid
					angle = math.atan2(-to:Dot(z), to:Dot(x)) % (math.pi * 2) -- from x towards y with the axis up
				end
				return {
					kind = "arc",
					sig = { angle / (math.pi * 2), group.radius / r },
					cf = CFrame.fromMatrix(mid, x, axis, z),
					unit = Vector3.one * r,
				}
			end
		end
	end
	local lo, hi = path[1], path[1]
	for _, p in path do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local size = hi - lo
	local long = math.max(size.X, size.Y, size.Z)
	local sig = { group.radius / long }
	for _, p in path do
		local q = (p - (lo + hi) / 2) / long
		table.insert(sig, q.X)
		table.insert(sig, q.Y)
		table.insert(sig, q.Z)
	end
	return { kind = if group.loop then "loop" else "line", sig = sig, cf = CFrame.new((lo + hi) / 2), unit = Vector3.one * long }
end

-- How far this wish is from what a mesh was made for: 1 is as much as nobody sees
function Round.off(kind: string, want: { number }, sig: { number }): number
	if #want ~= #sig then
		return math.huge
	end
	local worst = 0
	if kind == "arc" then
		if (want[1] == 1) ~= (sig[1] == 1) then
			return math.huge
		end
		return math.max(math.abs(want[1] - sig[1]) / (if sig[2] < 0.05 then 0.06 else 0.02), math.abs(math.log(want[2] / sig[2])) / (if sig[2] < 0.05 then 0.3 else 0.16))
	end
	for i, v in want do
		worst = math.max(worst, if kind ~= "turn" and i == 1 then math.abs(math.log(v / sig[1])) / 0.16 else math.abs(v - sig[i]) / (if kind == "turn" then 0.1 else 0.06))
	end
	return worst
end

return Round
