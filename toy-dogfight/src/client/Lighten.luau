--!strict
-- What of the map this device need not draw. Parts are only made see-through here (LocalTransparencyModifier): nothing moves, nothing
-- stops being solid. Three rules, numbers in Config.Effects.Quality.lighten:
--   1. at every level: what stands in another room and cannot be seen through any opening (Layout.Openings). No picture changes
--   2. by level: loose dressing (never solid, smashable, glowing or part of the mission) that is only a few pixels large from here
--   3. on Low: no models tagged "Fine", no rings on the water, no light shafts, less steam, no Glass material (Roblox copies the whole picture for it), small
--      dressing without Roblox's materials (what is alike is drawn in one go), and simple shapes for the trees behind the windows
-- Lamps follow rule 1 as well, with the reach of their light, and on lower levels the distance.
--   Lighten.set(house)          this map, or nil
--   Lighten.look(eye, level, all?)   what is needed from here comes at once, what is not goes a slice each call; all, a jump, another room: at once. pause() shows everything again (a film)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Layout)
local L = require(Shared.Config.Effects).Quality.lighten
local Types = require(Shared.Types)

local Lighten = {}

type Group = {
	room: number,
	at: Vector3,
	radius: number,
	size: number,
	loose: boolean,
	fine: boolean,
	parts: { BasePart },
	hidden: boolean,
	since: number,
}
type Lamp = { light: Light, at: Vector3, range: number, room: number, off: boolean }
-- From the eye through an opening: four planes, or none if we are in the opening itself
type Way = { n: { Vector3 }, wide: boolean }
type Chain = { Way }

local groups: { Group } = {}
local lamps: { Lamp } = {}
local glass: { [BasePart]: Enum.Material } = {} -- and small dressing: plain on Low
local trees: { BasePart } = {}
local standIns: Folder? = nil
local effects: { any } = {} -- Beam and ParticleEmitter of the map
local rates: { [ParticleEmitter]: number } = {}
local chains: { { Chain } } = {} -- by room; an empty chain: we are in it
local ground: Vector3 = Vector3.zero
local fresh = true -- nothing looked at yet
local here = 0 -- the room we are in; 0: in none
local turn = 0
local level = ""
local clock = 0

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
	table.clear(lamps)
	table.clear(glass)
	table.clear(trees)
	if standIns then
		standIns:Destroy()
		standIns = nil
	end
	table.clear(effects)
	table.clear(rates)
	level = ""
	fresh = true
	if not house then
		return
	end
	local byKey: { [string]: Group } = {}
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
				table.insert(effects, d)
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
						local key = `{room} {p.X // L.cell} {p.Y // L.cell} {p.Z // L.cell} {step} {fine or d.Name == "Ripple"}`
						local group = byKey[key]
						if not group then
							group = {
								room = room,
								at = p,
								radius = 0,
								size = 0,
								loose = small,
								fine = small and (fine or d.Name == "Ripple"),
								parts = {},
								hidden = false,
								since = 0,
							}
							byKey[key] = group
							table.insert(groups, group)
						end
						table.insert(group.parts, d)
						group.size = math.max(group.size, size)
						group.radius = math.max(group.radius, (p - group.at).Magnitude + reach.Magnitude)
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
end

-- What can be seen from here ---------------------------------------------------------------------------------------------------------

local function way(eye: Vector3, open: Types.Opening): Way
	local h = open.size / 2
	local flat = if open.size.X <= open.size.Y and open.size.X <= open.size.Z
		then Vector3.xAxis
		elseif open.size.Z <= open.size.Y then Vector3.zAxis
		else Vector3.yAxis
	local to = open.position - eye
	local depth = to:Dot(flat)
	if math.abs(depth) < L.margin then
		return { n = {}, wide = true }
	end
	local side = if flat == Vector3.xAxis then Vector3.zAxis else Vector3.xAxis
	local up = if flat == Vector3.yAxis then Vector3.zAxis else Vector3.yAxis
	local a, b = side * (h:Dot(side) + L.margin), up * (h:Dot(up) + L.margin)
	local n = {}
	for _, edge in { { a, b }, { -a, b }, { b, a }, { -b, a } } do
		local normal = (to + edge[1]):Cross(edge[2])
		if normal.Magnitude < 1e-3 then
			return { n = {}, wide = true }
		end
		normal = normal.Unit
		table.insert(n, if normal:Dot(edge[1]) > 0 then -normal else normal) -- inwards
	end
	table.insert(n, flat * math.sign(depth)) -- not behind us
	return { n = n, wide = false }
end

local function through(w: Way, eye: Vector3, at: Vector3, radius: number): boolean
	if w.wide then
		return true
	end
	local d = at - eye
	for _, n in w.n do
		if d:Dot(n) < -radius then
			return false
		end
	end
	return true
end

local function survey(eye: Vector3)
	for i in Layout.Rooms do
		chains[i] = chains[i] or {}
		table.clear(chains[i])
	end
	for i = #Layout.Rooms + 1, #chains do
		chains[i] = nil
	end
	ground = eye
	here = roomOf(eye, Vector3.zero)
	if here == 0 then
		return
	end
	local ids: { [string]: number } = {}
	for i, room in Layout.Rooms do
		ids[room.id] = i
	end
	local seen: { [number]: boolean } = {}
	local function go(room: number, chain: Chain)
		seen[room] = true
		table.insert(chains[room], chain)
		for _, open in Layout.Openings do
			local a, b = ids[open.rooms[1]], ids[open.rooms[2]]
			local other = if a == room then b elseif b == room then a else nil
			if other and not seen[other] then
				local ok = true
				for _, w in chain do
					ok = ok and through(w, eye, open.position, open.size.Magnitude / 2 + L.margin)
				end
				if ok then
					local longer = table.clone(chain)
					table.insert(longer, way(eye, open))
					go(other, longer)
				end
			end
		end
		seen[room] = nil
	end
	go(here, {})
end

local function visible(room: number, at: Vector3, radius: number): boolean
	if here == 0 or room == 0 then
		return true
	end
	for _, chain in chains[room] or {} do
		local ok = true
		for _, w in chain do
			if not through(w, ground, at, radius) then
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

-- Showing and hiding -------------------------------------------------------------------------------------------------------------------

local function show(group: Group, on: boolean)
	group.hidden = not on
	for _, part in group.parts do
		part.LocalTransparencyModifier = if on then 0 else 1
	end
end

local function wanted(group: Group): boolean
	if group.fine and level == "Low" then
		return false
	elseif not visible(group.room, group.at, group.radius) then
		return false
	end
	local least = if group.loose then (L.least :: any)[level] else 0
	if least <= 0 then
		return true
	end
	local far = math.max((group.at - ground).Magnitude - group.radius * 0.3, 1)
	return group.size / far >= (if group.hidden then least * 1.15 else least)
end

local function lampOn(lamp: Lamp): boolean
	local far = (lamp.at - ground).Magnitude
	local most: number = (if here == 0 or lamp.room == here or lamp.room == 0 then L.lampFar else L.lampThrough :: any)[level]
	if far > (if lamp.off then most * 0.92 else most) then
		return false
	elseif visible(lamp.room, lamp.at, lamp.range) then
		return true
	end
	-- its light goes through walls: does it reach the room we are in?
	local room = Layout.Rooms[math.max(here, 1)]
	local near = lamp.at:Max(room.min):Min(room.max)
	return (near - lamp.at).Magnitude < lamp.range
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
		if e:IsA("Beam") and (e.Name == "SunShaft" or e.Name == "MoonShaft") then
			e.Enabled = not low
		elseif e:IsA("ParticleEmitter") and e.Name == "Steam" then
			rates[e] = rates[e] or e.Rate
			e.Rate = rates[e] * (if low then 0.4 else 1)
		end
	end
end

function Lighten.look(eye: Vector3, now: string, all: boolean?)
	clock += 1
	if now ~= level then
		dress(now)
	end
	local room = here
	local jumped = fresh or (eye - ground).Magnitude > L.jump
	fresh = false
	survey(eye)
	local whole = all or jumped or here ~= room
	local slices = if whole then 1 else L.slices
	turn = (turn + 1) % slices
	for i, group in groups do
		-- what comes into view comes at once; what leaves it waits a little: the way back must not flicker
		if group.hidden then
			if wanted(group) then
				show(group, true)
				group.since = clock
			end
		elseif i % slices == turn and (whole or clock - group.since > L.rest) and not wanted(group) then
			show(group, false)
		end
	end
	for _, lamp in lamps do
		local on = lampOn(lamp)
		if on == lamp.off then
			lamp.off = not on
			lamp.light.Enabled = on
		end
	end
end

function Lighten.pause()
	for _, group in groups do
		if group.hidden then
			show(group, true)
		end
	end
	for _, lamp in lamps do
		if lamp.off then
			lamp.off = false
			lamp.light.Enabled = true
		end
	end
end

-- For tests and tools/harness/weigh.luau
function Lighten.visible(part: BasePart): boolean
	return visible(roomOf(part.CFrame.Position, reachOf(part)), part.CFrame.Position, reachOf(part).Magnitude)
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
