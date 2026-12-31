--!strict
-- What of the map this device need not draw, on Low and Medium (on High it draws all). Parts are only made see-through here (LocalTransparencyModifier): nothing moves, nothing
-- stops being solid. Three rules, numbers in Config.Effects.Quality.lighten:
--   1. what stands in another room and cannot be seen through any opening (Layout.Openings). No picture changes
--   2. by level: loose dressing (never solid, smashable, glowing or part of the mission) that is only a few pixels large from here
--   3. on Low: no models tagged "Fine", no rings on the water, no light shafts, less steam, no Glass material (Roblox copies the whole picture for it), small
--      dressing without Roblox's materials (what is alike is drawn in one go), and simple shapes for the trees behind the windows
-- Lamps follow rule 1 as well, with the reach of their light, and on lower levels the distance.
-- What is needed from here is worked out once for every cell of space (L.eye studs) and level, for the whole cell, and kept. Every frame only
-- asks which cell the lens is in. On a new one, all that can be seen from anywhere in it is shown at once, before the picture is drawn;
-- what could be seen from up to L.ahead studs further comes a few parts a frame (the next room, before you are at its door); what is
-- needed from neither goes a few parts a frame.
--   Lighten.set(house)          this map, or nil
--   Lighten.look(eye, level, all?)   every frame, after the camera has moved. all: nothing is left for later frames
--   Lighten.pause()             shows everything again (a film)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Layout)
local SoftLight = require(Shared.SoftLight)
local L = require(Shared.Config.Effects).Quality.lighten

local Lighten = {}

type Spot = { n: number, room: number, at: Vector3, size: Vector3, lo: Vector3, hi: Vector3, area: any, first: number, last: number } -- what lies together in a room: groups first to last. area: a Spot too, a bigger one
type Group = { spot: Spot, size: number, loose: boolean, fine: boolean, parts: { BasePart }, hidden: boolean, since: number? } -- since: needless from then on
type Lamp = { light: Light, at: Vector3, range: number, room: number, off: boolean }
-- An edge of an opening, and the plane from the middle of the cell through it. n: points inwards; along: the edge; wide: how much
-- further the plane can reach for a box, by its half size and for any eye of the cell
type Edge = { at: Vector3, n: Vector3, along: Vector3, wide: Vector3 }
-- Through an opening, from anywhere in a box; without edges: we may be in the opening itself
type Way = { edges: { Edge }, at: Vector3, out: Vector3 }
type Chain = { Way }

local groups: { Group } = {}
local spots: { Spot } = {}
local lamps: { Lamp } = {}
local glass: { [BasePart]: Enum.Material } = {} -- and small dressing: plain on Low
local trees: { BasePart } = {}
local standIns: Folder? = nil
local effects: { any } = {} -- Beam and ParticleEmitter of the map
local shafts: { Beam } = {} -- light in the air: SoftLight.beam
local rates: { [ParticleEmitter]: number } = {}
local level = ""
-- For groups, then lamps: 2 needed from this cell or from near it, 1 not quite big enough to come, but not small enough to go, 0 not needed
local cells: { [number]: buffer } = {}
local kept = 0
local ahead: any = nil -- a cell on our way, being worked out
local was = Vector3.zero
local stride = 0
local cell = 0 / 0 -- the one we are in
local need: buffer? = nil
local again = math.huge -- something is needless, but not for long enough: look again then
local cursor = 0 -- how far the slow part of the work is; past the end: done

-- (Without a cast, or Luau does not know them for its own and calls them slowly.) The arithmetic that runs thousands of times uses Luau's own vectors: in the game a Vector3 is one, in the tests it is not
local dot: any = vector.dot
local cross: any = vector.cross
local abs: any = vector.abs
local far: any = vector.magnitude
local function own(v: Vector3): Vector3
	return (vector :: any).create(v.X, v.Y, v.Z)
end
local ONE = own(Vector3.one)

local function roomOf(p: Vector3, reach: Vector3): number -- 0: in none of them completely
	for i, room in Layout.Rooms do
		local lo, hi = room.min, room.max
		if
			p.X - reach.X >= lo.X - 0.5
			and p.X + reach.X <= hi.X + 0.5
			and p.Y - reach.Y >= lo.Y - 2
			and p.Y + reach.Y <= hi.Y + 0.5
			and p.Z - reach.Z >= lo.Z - 0.5
			and p.Z + reach.Z <= hi.Z + 0.5
		then
			return i
		end
	end
	return 0
end

local function reachOf(part: BasePart): Vector3
	local cf, h = part.CFrame, part.Size / 2
	local x, y, z = cf.XVector * h.X, cf.YVector * h.Y, cf.ZVector * h.Z
	return Vector3.new(
		math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
		math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	)
end

-- The openings of this map. a, b: from the middle to its edges
type Door = { at: Vector3, size: Vector3, flat: Vector3, side: Vector3, up: Vector3, a: Vector3, b: Vector3, one: number, other: number }
local doors: { Door } = {}

local function readDoors()
	table.clear(doors)
	local ids: { [string]: number } = {}
	for i, room in Layout.Rooms do
		ids[room.id] = i
	end
	for _, open in Layout.Openings do
		local size = open.size / 2
		local flat = if size.X <= size.Y and size.X <= size.Z
			then Vector3.xAxis
			elseif size.Z <= size.Y then Vector3.zAxis
			else Vector3.yAxis
		local side = if flat == Vector3.xAxis then Vector3.zAxis else Vector3.xAxis
		local up = if flat == Vector3.yAxis then Vector3.zAxis else Vector3.yAxis
		local one, other = ids[open.rooms[1]], ids[open.rooms[2]]
		if one and other then
			table.insert(doors, {
				at = own(open.position),
				size = own(size + Vector3.one * L.margin),
				flat = own(flat),
				side = own(side),
				up = own(up),
				a = own(side * (size:Dot(side) + L.margin)),
				b = own(up * (size:Dot(up) + L.margin)),
				one = one,
				other = other,
			})
		end
	end
end

-- Reading the map ---------------------------------------------------------------------------------------------------------------

-- Models others move, break or light: Lighten.leave says their names (without a number at the end)
local theirs: { [string]: boolean } = {}
function Lighten.leave(names: { string })
	for _, name in names do
		theirs[name] = true
	end
end

function Lighten.set(house: Instance?)
	table.clear(groups)
	table.clear(spots)
	table.clear(lamps)
	table.clear(glass)
	table.clear(trees)
	if standIns then
		standIns:Destroy()
		standIns = nil
	end
	table.clear(effects)
	table.clear(shafts)
	table.clear(rates)
	level = ""
	table.clear(cells)
	kept, cell, need, ahead = 0, 0 / 0, nil, nil
	if not house then
		return
	end
	readDoors()
	local byKey: { [string]: Group } = {}
	local places: { [string]: Spot } = {}
	local many = 0
	local function spotOf(room: number, p: Vector3, reach: Vector3, size: number, area: Spot?): Spot
		local key = `{room} {p.X // size} {p.Y // size} {p.Z // size} {size}`
		local spot = places[key]
		if not spot then
			many += 1
			spot = { n = many, room = room, at = p, size = reach, lo = p - reach, hi = p + reach, area = area, first = 0, last = 0 }
			places[key] = spot
		end
		spot.lo, spot.hi = spot.lo:Min(p - reach), spot.hi:Max(p + reach)
		return spot
	end
	local function walk(at: Instance, loose: boolean, fine: boolean, free: boolean)
		for _, d in at:GetChildren() do
			if d:IsA("Light") then
				local holder = d.Parent
				if free and holder and holder:IsA("BasePart") then
					table.insert(lamps, {
						light = d,
						at = holder.CFrame.Position,
						range = (d :: any).Range,
						room = roomOf(holder.CFrame.Position, Vector3.zero),
						off = false,
					})
				end
			elseif d:IsA("Beam") or d:IsA("ParticleEmitter") then
				if d:IsA("Beam") and (d.Name == "SunShaft" or d.Name == "MoonShaft" or d.Name == "Shaft") then
					table.insert(shafts, d)
				else
					table.insert(effects, d)
				end
			elseif d:IsA("BasePart") then
				if d.Material == Enum.Material.Glass and d.Transparency < 1 then
					glass[d] = d.Material
				end
				if (L.standIns :: any)[d.Name] and d:GetAttribute("Sculpted") then
					table.insert(trees, d)
				elseif free and d.Anchored and d.Transparency < 1 then
					local reach = reachOf(d)
					local p = d.CFrame.Position
					local room = roomOf(p, reach)
					local size = math.max(d.Size.X, d.Size.Y, d.Size.Z)
					-- "Cast" and what is sculpted stands for solid boxes nobody sees
					local small = loose
						and not d.CanQuery
						and d.Material ~= Enum.Material.Neon
						and d.Name ~= "Cast"
						and not d:GetAttribute("Sculpted")
						and not d:GetAttribute("Holds")
						and (size <= L.largest or d.Name == "Ripple")
					if small and size <= L.plain and d:IsA("BasePart") and not d:FindFirstChildOfClass("SurfaceAppearance") then
						glass[d] = d.Material
					end
					if room > 0 or small then
						local step = if small then math.ceil(math.log(math.max(size, 0.5), 1.6)) else 99
						local spot = spotOf(room, p, reach, L.cell, spotOf(room, p, reach, L.area))
						local key = `{spot.n} {step} {fine or d.Name == "Ripple"}`
						local group = byKey[key]
						if not group then
							group = {
								spot = spot,
								size = 0,
								loose = small,
								fine = small and (fine or d.Name == "Ripple"),
								parts = {},
								hidden = false,
								since = nil :: number?,
							}
							byKey[key] = group
							table.insert(groups, group)
						end
						table.insert(group.parts, d)
						group.size = math.max(group.size, size)
					end
				end
				walk(d, loose, fine, free)
			else
				local name = string.gsub(d.Name, "%d+$", "")
				local mine = free and d:GetAttribute("Smash") == nil and not theirs[name] and not (d:IsA("Model") and d.PrimaryPart ~= nil)
				walk(d, loose and d.Name ~= "Operation", fine or d:HasTag("Fine"), mine)
			end
		end
	end
	walk(house, true, false, true)
	for _, spot in places do
		spot.at = own((spot.lo + spot.hi) / 2)
		spot.size = own((spot.hi - spot.lo) / 2)
	end
	table.sort(groups, function(a: Group, b: Group): boolean
		return if a.spot.area == b.spot.area then a.spot.n < b.spot.n else a.spot.area.n < b.spot.area.n
	end)
	for i, group in groups do
		if group.spot.first == 0 then
			group.spot.first = i
			table.insert(spots, group.spot)
		end
		group.spot.last = i
	end
end

-- What can be seen from a box -------------------------------------------------------------------------------------------------------------

-- Everything here holds for every eye of a cube (middle c, half size h: own() both), not only for the middle
local function way(c: Vector3, h: Vector3, door: Door): Way
	local to = door.at - c
	local depth = dot(to, door.flat)
	if math.abs(depth) <= h.X + 1 then
		return { edges = {}, at = c, out = c * 0 }
	end
	local edges: { Edge } = {}
	local function edge(off: Vector3, along: Vector3)
		local n = cross(to + off, along)
		if dot(n, off) > 0 then
			n, along = n * -1, along * -1
		end
		table.insert(edges, { at = door.at + off, n = n, along = along, wide = abs(n) + (ONE - abs(along)) * h.X })
	end
	edge(door.a, door.up)
	edge(door.a * -1, door.up)
	edge(door.b, door.side)
	edge(door.b * -1, door.side)
	return { edges = edges, at = door.at, out = door.flat * math.sign(depth) }
end

-- any of the box at `at`, half size `size`; all of them own()
local function through(w: Way, h: Vector3, at: Vector3, size: Vector3): boolean
	if dot(at - w.at, w.out) < -dot(abs(w.out), size) then
		return false -- on our side of the wall
	end
	for _, e in w.edges do
		local d = at - e.at
		-- d . n is linear in the eye: from the middle, plus the most it grows within the box
		if dot(d, e.n) + dot(abs(cross(e.along, d)), h) < -dot(e.wide, size) then
			return false
		end
	end
	return true
end

-- By room, the ways to look into it: an empty chain for the rooms of `from`
local function survey(c: Vector3, h: Vector3, from: { [number]: boolean }): { { Chain } }
	local chains: { { Chain } } = {}
	for i in Layout.Rooms do
		chains[i] = {}
	end
	local seen: { [number]: boolean } = {}
	local function go(room: number, chain: Chain, long: number)
		seen[room] = true
		table.insert(chains[room], chain)
		for _, door in doors do
			local other = if door.one == room then door.other elseif door.other == room then door.one else nil
			if other and not seen[other] and not from[other] then
				local ok = true
				for i = 1, long do
					ok = ok and through(chain[i], h, door.at, door.size)
				end
				if ok then
					local longer: Chain = table.move(chain, 1, long, 1, {} :: Chain)
					longer[long + 1] = way(c, h, door)
					go(other, longer, long + 1)
				end
			end
		end
		seen[room] = nil
	end
	for room in from do
		go(room, {}, 0)
	end
	for i, list in chains do -- we may stand in the openings to it: no more to ask
		for _, chain in list do
			local wide = true
			for _, w in chain do
				wide = wide and #w.edges == 0
			end
			if wide then
				chains[i] = { {} }
				break
			end
		end
	end
	return chains
end

local function visible(chains: { { Chain } }, h: Vector3, at: Vector3, size: Vector3, room: number): boolean
	for _, chain in chains[room] or {} do
		local ok = true
		for _, w in chain do
			if not through(w, h, at, size) then
				ok = false
				break
			end
		end
		if ok then
			return true
		end
	end
	return false
end

-- The rooms an eye of this cell can be in, if one of them is in `room`. In a doorway: both its rooms. nil: anywhere
local function rooms(room: number, c: Vector3, h: Vector3): { [number]: boolean }?
	if room > 0 then
		return { [room] = true }
	end
	local out: { [number]: boolean } = {}
	for _, door in doors do
		local apart = abs(door.at - c) - door.size - h
		if math.max(apart.X, apart.Y, apart.Z) < 1 then
			out[door.one], out[door.other] = true, true
		end
	end
	return if next(out) then out else nil
end

local function middle(eye: Vector3): Vector3
	local e = L.eye
	return own(Vector3.new((eye.X // e + 0.5) * e, (eye.Y // e + 0.5) * e, (eye.Z // e + 0.5) * e))
end
local HALF, WIDER = ONE * (L.eye / 2), ONE * (L.eye / 2 + L.ahead)
local SLACK = far(HALF)

-- i: the next spot, then the next lamp. from: the rooms an eye can be in; nil: anywhere, and all is needed
type Job = { key: number, c: Vector3, from: { [number]: boolean }?, soon: { { Chain } }, out: buffer, i: number, area: Spot?, hid: boolean }

local function begin(key: number, room: number, c: Vector3): Job
	local from = rooms(room, c, HALF)
	return {
		key = key,
		c = c,
		from = from,
		soon = if from then survey(c, WIDER, from) else {},
		out = buffer.create(#groups + #lamps),
		i = 1,
		area = nil,
		hid = false,
	}
end

local function lampNeed(job: Job, lamp: Lamp): number
	local from = job.from
	local inside = not from or from[lamp.room] or lamp.room == 0
	local most: number = (if inside then L.lampFar else L.lampThrough :: any)[level]
	local away = far(own(lamp.at) - job.c) - SLACK
	if away > most then
		return 0
	elseif not inside and from and not visible(job.soon, WIDER, own(lamp.at), ONE * lamp.range, lamp.room) then
		-- its light goes through walls: does it reach a room we may be in?
		local reaches = false
		for one in from do
			local box = Layout.Rooms[one]
			reaches = reaches or (lamp.at:Max(box.min):Min(box.max) - lamp.at).Magnitude < lamp.range
		end
		if not reaches then
			return 0
		end
	end
	return if away > most * 0.92 then 1 else 2
end

-- A cell is worked out so many spots at a time. true: done
local function go(job: Job, count: number): boolean
	local n, out = #spots, job.out
	local least: number = (L.least :: any)[level]
	local low = level == "Low"
	for i = job.i, math.min(job.i + count - 1, n + #lamps) do
		job.i = i + 1
		if i > n then
			buffer.writeu8(out, #groups + i - n - 1, lampNeed(job, lamps[i - n]))
			continue
		end
		local spot = spots[i]
		local seen = 2
		if spot.room > 0 and job.from then
			local area = spot.area
			if area ~= job.area then -- they lie next to each other in the list
				job.area = area
				job.hid = not visible(job.soon, WIDER, area.at, area.size, area.room)
			end
			if job.hid or not visible(job.soon, WIDER, spot.at, spot.size, spot.room) then
				continue -- all 0
			end
		end
		local away = if least > 0 then math.max(far(spot.at - job.c) - SLACK - far(spot.size) * 0.3, 1) else 0
		for k = spot.first, spot.last do
			local group = groups[k]
			local share = if least > 0 and group.loose then group.size / away else 1
			buffer.writeu8(out, k - 1, if (group.fine and low) or share < least * 0.87 then 0 elseif share < least then 1 else seen)
		end
	end
	return job.i > n + #lamps
end

-- Showing and hiding -------------------------------------------------------------------------------------------------------------------

local function show(group: Group, on: boolean)
	group.hidden, group.since = not on, nil
	for _, part in group.parts do
		part.LocalTransparencyModifier = if on then 0 else 1
	end
end
local function light(lamp: Lamp, on: boolean)
	lamp.off = not on
	lamp.light.Enabled = on
end

local function plant(on: boolean)
	if standIns then
		standIns:Destroy()
		standIns = nil
	end
	local home = ReplicatedStorage:FindFirstChild("ToyMeshes")
	local folder = Instance.new("Folder")
	folder.Name = "StandIns"
	local all = on
	for _, tree in trees do
		local template = home and home:FindFirstChild((L.standIns :: any)[tree.Name])
		if on and template and template:IsA("BasePart") then
			local simple = template:Clone()
			simple.Name, simple.Size, simple.CFrame = tree.Name, tree.Size * 0.94, tree.CFrame
			simple.Color, simple.Material = L.leaf, Enum.Material.SmoothPlastic
			simple.Anchored, simple.CanCollide, simple.CanTouch, simple.CanQuery, simple.CastShadow = true, false, false, false, false
			simple.Parent = folder
		else
			all = false
		end
	end
	for _, tree in trees do
		tree.LocalTransparencyModifier = if all then 1 else 0
	end
	if all and #trees > 0 then
		folder.Parent = workspace
		standIns = folder
	else
		folder:Destroy()
	end
end

local function dress(now: string)
	local was = level
	level = now
	local low = now == "Low"
	if low or was == "Low" then
		plant(low)
	end
	for part, material in glass do
		part.Material = if low then Enum.Material.SmoothPlastic else material
	end
	for _, e in effects do
		if e:IsA("ParticleEmitter") and e.Name == "Steam" then
			rates[e] = rates[e] or e.Rate
			e.Rate = rates[e] * (if low then 0.4 else 1)
		end
	end
end

-- Light in the air gets fainter while we fly through it. Without an eye: as it is meant to be (a film)
local function shine(eye: Vector3?)
	local on = (L.shafts :: any)[level] == true
	for _, beam in shafts do
		local show = on
		if eye then
			show = on and SoftLight.fade(beam, eye) > 0.01
		elseif beam.Brightness ~= 1 then
			beam.Brightness = 1
		end
		if beam.Enabled ~= show then
			beam.Enabled = show
		end
	end
end

local function cellOf(eye: Vector3): (number, number)
	local e, room = L.eye, roomOf(eye, Vector3.zero)
	return (((eye.X // e + 512) * 1024 + eye.Y // e + 512) * 1024 + eye.Z // e + 512) * 16 + room, room
end

local function keep(job: Job)
	if kept >= L.kept then
		table.clear(cells)
		kept = 0
	end
	cells[job.key] = job.out
	kept += 1
	if ahead == job then
		ahead = nil
	end
end

function Lighten.look(eye: Vector3, now: string, all: boolean?)
	if now ~= level then
		dress(now)
		table.clear(cells)
		kept, cell, ahead = 0, 0 / 0, nil
		if now == "High" then
			Lighten.pause()
		end
	end
	shine(eye)
	if now == "High" or #groups == 0 then
		return
	end
	local key, room = cellOf(eye)
	if key ~= key then
		return -- no place at all
	elseif key ~= cell then
		local data = cells[key]
		if not data then
			local job: Job = if ahead and ahead.key == key then ahead else begin(key, room, middle(eye))
			go(job, math.huge)
			keep(job)
			data = job.out
		end
		cell, need, cursor = key, data, 1
		-- what has not come yet and can be seen from this very cell
		local c = middle(eye)
		local near: any, asked: Spot?, seen = nil, nil, false
		for i, group in groups do
			local much = buffer.readu8(data, i - 1)
			if not group.hidden then
				group.since = if much == 0 then group.since or os.clock() else nil
			elseif much == 2 then
				if not near then
					local from = rooms(room, c, HALF)
					near = if from then survey(c, HALF, from) else {}
					near.all = from == nil
				end
				local spot = group.spot
				if spot ~= asked then
					asked = spot
					seen = near.all or spot.room == 0 or visible(near, HALF, spot.at, spot.size, spot.room)
				end
				if seen then
					show(group, true)
				end
			end
		end
		for i, lamp in lamps do
			if lamp.off and buffer.readu8(data, #groups + i - 1) == 2 then
				light(lamp, true)
			end
		end
	end
	local data = need
	local rest = if all then 0 else L.rest
	if cursor > #groups + #lamps and (os.clock() >= again or all) then
		cursor = 1
	end
	if cursor == 1 then
		again = math.huge
	end
	local left = if all then math.huge else L.budget
	local n = #groups
	while data and cursor <= n + #lamps and left > 0 do
		local much = buffer.readu8(data, cursor - 1)
		if cursor > n then
			local lamp = lamps[cursor - n]
			if much ~= 1 and lamp.off == (much == 2) then
				light(lamp, much == 2)
				left -= L.lamp
			end
		else
			local group = groups[cursor]
			local due = (group.since or os.clock()) + rest
			if much == 0 and not group.hidden and os.clock() < due then
				again = math.min(again, due)
			elseif much ~= 1 and group.hidden == (much == 2) then
				show(group, much == 2)
				left -= #group.parts
			end
		end
		cursor += 1
	end
	-- the cell we are flying into, a little each frame
	if ahead then
		if go(ahead, L.spots) then
			keep(ahead)
		end
	else
		local way = eye - was
		if way.Magnitude > 0.05 and way.Magnitude < L.eye then
			stride = stride % 3 + 1
			local there = eye + way.Unit * (L.eye * stride / 2)
			local next, nextRoom = cellOf(there)
			if not cells[next] then
				ahead = begin(next, nextRoom, middle(there))
			end
		end
	end
	was = eye
end

function Lighten.pause()
	shine(nil)
	for _, group in groups do
		if group.hidden then
			show(group, true)
		end
	end
	for _, lamp in lamps do
		if lamp.off then
			light(lamp, true)
		end
	end
	cell = 0 / 0
end

-- For tests and tools/harness/weigh.luau
function Lighten.visible(part: BasePart, eye: Vector3): boolean
	local c = own(eye)
	local from = rooms(roomOf(eye, Vector3.zero), c, ONE)
	local reach = reachOf(part)
	local at = roomOf(part.CFrame.Position, reach)
	return at == 0 or not from or visible(survey(c, ONE * 0, from), ONE * 0, own(part.CFrame.Position), own(reach), at)
end
function Lighten.stats(): { groups: number, parts: number, hidden: number, lamps: number, off: number }
	local parts, hidden, off = 0, 0, 0
	for _, g in groups do
		parts += #g.parts
		hidden += if g.hidden then #g.parts else 0
	end
	for _, l in lamps do
		off += if l.off then 1 else 0
	end
	return { groups = #groups, parts = parts, hidden = hidden, lamps = #lamps, off = off }
end

return Lighten
