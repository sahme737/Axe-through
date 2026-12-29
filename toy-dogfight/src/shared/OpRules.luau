--!strict
-- Where the things of an operation are, the same on server and clients (docs/OPS.md 5). Everything here is a function of the server's clock:
-- nothing streams positions. Who may hit them and who won: server/Services/Ops.
--   OpRules.current(): the Operation flown on this map, nil in the house
--   OpRules.targets(): its Targets, numbered from 301 in the order of the config; group "op", kind = the config's target id ("light", "cannon"...),
--     id = kind .. index when there are several ("light2"), else the kind. TargetRules puts them into its own list
--   OpRules.info(n) -> { def = Ops.Target, index = 1.., step = 1.. } of target n
--   OpRules.grow(level, mercy): how much bigger than drawn its targets are to be hit: Target.easy on Easy, x the attribute Mercy. Server and clients
--   OpRules.health(def, level): of one target before Levels.health and People.health
--   OpRules.at(target, time): boats sail their loop, parts of the boss ride on it, the rest stands
--   OpRules.boss(time) -> CFrame of the boss, nose = LookVector, origin on the floor or the water. nil on a map without a moving one
--   OpRules.move: how it walks now. The client sets it with OpRules.read(MatchState.Op's attribute `Move`); TargetRules.follow does that for you
--   OpRules.Parts[boss part name] = its middle in the boss's frame. Models are drawn round these points, not the other way
--   OpRules.weapon(id) -> WeaponDef of the thing an attack throws ("soap", "sponge", "bubbles", "bones", "springs"), nil = not one of those
local Layout = require(script.Parent.Layout)
local Ops = require(script.Parent.Config.Ops)
local Types = require(script.Parent.Types)

export type Move = {
	d: number, -- studs along the loop at `at`
	v: number, -- studs a second; negative = the other way round
	at: number, -- server time
	turn: boolean, -- it turns round on the spot first, for TURN seconds
}
export type Info = { def: Ops.Target, index: number, step: number }

local OpRules = {}
OpRules.FIRST = 300 -- first free number of the block
OpRules.TURN = 1.4
OpRules.move = { d = 0, v = 0, at = 0, turn = false } :: Move
OpRules.Parts = {
	-- The Soggy Biscuit: 36 long, bow towards LookVector, origin on the water
	Cannon1 = Vector3.new(0, 14, -17),
	Cannon2 = Vector3.new(-8, 15, 0),
	Cannon3 = Vector3.new(8, 15, 12),
	Mast = Vector3.new(0, 36, 2),
	Hull = Vector3.new(0, 9, 0),
	-- Rexy: origin on the floor under the hips
	Collar = Vector3.new(0, 38, -20),
	Head = Vector3.new(0, 46, -34), -- bites and burps bones
} :: { [string]: Vector3 }

local infos: { [number]: Info } = {}
local list: { Types.Target } = {}
local current: Ops.Operation? = nil

type Loop = { points: { Vector3 }, sums: { number }, length: number }
local bossLoop: Loop? = nil
local boatLoop: Loop? = nil

local function loop(points: { Vector3 }?): Loop?
	if not points or #points < 3 then
		return nil
	end
	local sums, length = { 0 }, 0
	for i, p in points do
		length += (points[i % #points + 1] - p).Magnitude
		sums[i + 1] = length
	end
	return { points = points, sums = sums, length = length }
end

local function along(w: Loop, d: number): Vector3
	d %= w.length
	local i = 1
	while i < #w.points and w.sums[i + 1] <= d do
		i += 1
	end
	local a, b = w.points[i], w.points[i % #w.points + 1]
	return a:Lerp(b, math.clamp((d - w.sums[i]) / math.max(w.sums[i + 1] - w.sums[i], 1e-6), 0, 1))
end

local CORNER = 10 -- studs it looks behind and ahead: rounds the corners
local function frame(w: Loop, d: number): CFrame
	local a, b = along(w, d - CORNER), along(w, d + CORNER)
	local at = along(w, d):Lerp((a + b) / 2, 0.5)
	local way = b - a
	return CFrame.lookAt(at, at + (if way.Magnitude > 0.1 then way else Vector3.zAxis))
end

function OpRules.current(): Ops.Operation?
	return current
end

function OpRules.targets(): { Types.Target }
	return list
end

function OpRules.info(n: number): Info?
	return infos[n]
end

function OpRules.length(): number -- of the boss's loop
	local w = bossLoop
	return if w then w.length else 0
end

-- Where on its loop the boss is at `time`, and whether it has begun to walk
function OpRules.along(time: number): number
	local m = OpRules.move
	return m.d + m.v * math.max(0, time - m.at - (if m.turn then OpRules.TURN else 0))
end

-- The point of the loop nearest to `pos`: studs from its start
function OpRules.nearest(pos: Vector3): number
	local w = bossLoop
	if not w then
		return 0
	end
	local best, bestD = 0, math.huge
	for i = 0, math.floor(w.length / 6) do
		local d = (along(w, i * 6) - pos).Magnitude
		if d < bestD then
			best, bestD = i * 6, d
		end
	end
	return best
end

function OpRules.boss(time: number): CFrame?
	local w = bossLoop
	if not w then
		return nil
	end
	local m = OpRules.move
	local at = frame(w, OpRules.along(time))
	local back = if m.v < 0 then math.pi else 0
	if m.turn then
		local u = math.clamp((time - m.at) / OpRules.TURN, 0, 1)
		back += math.pi * (1 - u * u * (3 - 2 * u))
	end
	return if back ~= 0 then at * CFrame.Angles(0, back, 0) else at
end

function OpRules.write(): string
	local m = OpRules.move
	return string.format("%.2f %.2f %.3f %d", m.d, m.v, m.at, if m.turn then 1 else 0)
end

function OpRules.read(text: any)
	local d, v, at, turn = nil :: string?, nil :: string?, nil :: string?, nil :: string?
	if type(text) == "string" then
		d, v, at, turn = string.match(text, "^(%S+) (%S+) (%S+) (%S+)$")
	end
	OpRules.move = { d = tonumber(d or "") or 0, v = tonumber(v or "") or 0, at = tonumber(at or "") or 0, turn = turn == "1" }
end

function OpRules.at(target: Types.Target, time: number): Vector3
	local info = infos[target.n]
	if info then
		local part = info.def.part
		if part then
			local at = OpRules.boss(time)
			local offset = OpRules.Parts[if info.def.count > 1 then part .. info.index else part]
			return if at and offset then at * offset else target.position
		elseif info.def.speed and boatLoop then
			return along(boatLoop, time * info.def.speed + (info.index - 1) * boatLoop.length / info.def.count)
		end
	end
	return target.position
end

-- The mouth: bones and bites come from here
function OpRules.mouth(time: number): Vector3?
	local at = OpRules.boss(time)
	return if at then at * OpRules.Parts.Head else nil
end

local weapons: { [string]: Types.WeaponDef } = {}
function OpRules.weapon(id: string): Types.WeaponDef?
	return weapons[id]
end
local function throws(a: Ops.Attack?)
	if a and a.speed > 0 and a.kind ~= "stomp" and not weapons[a.id] then
		weapons[a.id] = {
			id = a.id,
			name = a.id,
			kind = "gun",
			damage = a.damage,
			speed = a.speed,
			life = a.range * 1.25 / a.speed,
			radius = a.radius,
			rate = 1,
			ammo = 0,
			count = 1,
			spread = 0,
			splash = 0,
			gravity = 0,
			homing = 0,
			arm = 0,
		}
	end
end
for _, op in Ops.Operations do
	for _, step in op.steps do
		for _, target in step.targets do
			throws(target.shoots)
		end
		for _, phase in if step.boss then step.boss.phases else {} do
			for _, attack in phase.attacks do
				throws(attack)
			end
		end
	end
end

local function roomOf(p: Vector3): string
	local best, near = "", math.huge
	for _, r in Layout.Rooms do
		local gap = Vector3.new(math.max(r.min.X - p.X, p.X - r.max.X, 0), 0, math.max(r.min.Z - p.Z, p.Z - r.max.Z, 0)).Magnitude
		if gap < near then
			best, near = r.id, gap
		end
	end
	return best
end

Layout.onChange(function()
	table.clear(infos)
	table.clear(list)
	OpRules.read(nil)
	current = nil
	for _, op in Ops.Operations do
		if op.map == Layout.map then
			current = op
		end
	end
	bossLoop = loop(if Layout.Boss then Layout.Boss.path else nil)
	local op = current
	if not op then
		boatLoop = nil
		return
	end
	boatLoop = loop(Layout.Op.boats)
	local n = OpRules.FIRST
	for s, step in op.steps do
		for _, def in step.targets do
			for i = 1, def.count do
				n += 1
				local places = if def.at then Layout.Op[def.at] else nil
				local first = if Layout.Boss then Layout.Boss.path[1] else Vector3.zero
				local position: Vector3 = if places and places[i] then places[i] else first
				infos[n] = { def = def, index = i, step = s }
				table.insert(list, {
					n = n,
					id = if def.count > 1 then def.id .. i else def.id,
					group = "op",
					kind = def.id,
					room = roomOf(position),
					position = position,
					radius = def.radius,
				} :: Types.Target)
			end
		end
	end
end)

function OpRules.grow(level: number, mercy: number)
	for _, target in list do
		local def = infos[target.n].def
		local easy = if level == 1 then def.easy else nil
		target.grow = mercy * (if easy then easy.radius / def.radius else 1)
	end
end

function OpRules.health(def: Ops.Target, level: number): number
	return if level == 1 and def.easy then def.easy.health else def.health
end

return OpRules
