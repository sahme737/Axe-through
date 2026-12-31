--!strict
-- The jokes: what every toy and household thing does when it breaks, and how a whole fort comes apart.
-- Effects owns this and hands over its tools (`Reach`); nobody else calls it. Numbers: Config/Effects.Things and .Ko.
-- client/Payoffs (how the team jobs end) plays on the same stage: see `Reactions.Stage` at the bottom.
--
-- A SHOW is one breaking thing. Its real pieces (ToyModel.split) are ACTORS. An actor is
--   "with"  it moves as part of the whole: show.frame * actor.at        "fly"   it has been let go: gravity, bounces, floor
--   "coin"  it settles like a dropped coin or a saucepan lid             "gone"  not to be seen
-- Every joke has the same bones: a small wind-up, a hold, the snap, and one late beat after you think it is over.
-- Nothing here is a tween or a thread: one step per frame, and a show that is cut short leaves nothing behind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fx = require(Shared.Config.Effects)
local Layout = require(Shared.Layout)
local MeshKit = require(Shared.MeshKit)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)
local ToyModel = require(Shared.ToyModel)
local Types = require(Shared.Types)

local T = Fx.Things
local v3 = Vector3.new
local TAU = math.pi * 2
local UP = Vector3.yAxis
local WHITE = Fx.Colors.white
local DUST = T.dust
local rng = Random.new()

type Colors = { Color3 }
export type Reach = {
	chips: (style: string, position: Vector3, colors: Colors, count: number, options: any?) -> (),
	emit: (kind: string, position: Vector3, dir: Vector3?, color: Color3, count: number, important: boolean?) -> (),
	splat: (position: Vector3, normal: Vector3, color: Color3, size: number?) -> (),
	pop: (position: Vector3, radius: number, color: Color3, seconds: number, important: boolean?) -> (),
	kick: (amount: number) -> (),
	punch: (degrees: number, seconds: number) -> (),
	pick: (tier: any) -> any,
	level: () -> string,
	eye: () -> Vector3,
	view: () -> CFrame,
	me: () -> number?,
	plane: (slot: number) -> (CFrame?, number),
	model: (n: number) -> Model?, -- a thing's own model, still standing where it broke; nil for furniture
	wall: (from: Vector3, step: Vector3) -> (Vector3?, Vector3?), -- where a piece meets the house, and the normal
	teamColor: (team: number?) -> Color3,
	folder: () -> Instance,
	house: () -> Instance?,
}
export type Actor = {
	model: Model,
	root: BasePart,
	name: string,
	home: CFrame, -- where it sits on the whole toy
	at: CFrame, -- where it sits now, while it is "with" the rest
	mode: string,
	pos: Vector3,
	turn: CFrame,
	vel: Vector3,
	axis: Vector3,
	spin: number,
	gravity: number,
	drag: number,
	bounce: number,
	flutter: number,
	tall: number, -- half its height: how high its middle lies
	wide: number, -- half its width, for the coins
	age: number, -- since its mode changed
	hits: number,
	settle: boolean, -- ends like a coin instead of lying still
	ends: number,
	shown: boolean,
}
type Set = { key: string, detail: boolean, actors: { Actor }, busy: boolean }
export type Show = {
	kind: string,
	set: Set,
	cf: CFrame,
	frame: CFrame,
	t: number,
	ends: number,
	push: Vector3, -- the way the blow came, about 0 to 1 long
	mine: boolean,
	team: number,
	size: number, -- hit radius in studs: scales pops and throws
	drive: ((t: number, dt: number) -> ())?,
	cues: { { at: number, run: () -> () } },
	timers: { [string]: number },
}

local Reactions = {}

local fx: Reach
local ready = false
local state: Instance? = nil
local clock = 0
local sets: { Set } = {}
local shows: { Show } = {}
local wanted: { { kind: string, team: number, scale: number } } = {} -- built ahead, one at a time, when it is quiet
local waiting = 0

-- Pieces -------------------------------------------------------------------------------------------------------------------------

-- Props: things no toy box has, made here of MeshKit shapes. One piece each, middle at the origin
type Prop = { center: Vector3, radius: number, finishes: MeshKit.Finishes, build: (l: MeshKit.List) -> () }
local props: { [string]: Prop } = {}

local function infoOf(kind: string): { center: Vector3, radius: number }
	return props[kind] or ToyModel.Kinds[kind]
end

local function modelOf(kind: string): string?
	return if props[kind] or ToyModel.Kinds[kind] then kind else nil
end

local function piecesOf(kind: string, team: number, scale: number, detail: boolean): { Model }
	local prop = props[kind]
	if not prop then
		return ToyModel.split(kind, { team = team, scale = scale, detail = detail })
	end
	local list = MeshKit.list(kind)
	prop.build(list)
	local model = MeshKit.build(kind, list.specs, prop.finishes, { detail = detail, scale = scale, root = "Root" })
	model:SetAttribute("Piece", kind)
	return { model }
end

local function scaleOf(kind: string): number
	local toy = Missions.Toys[kind]
	return if kind == "base" then Missions.Base.scale elseif toy then toy.scale else 1
end

local function place(a: Actor, cf: CFrame)
	a.root.CFrame = cf
	if not a.shown then
		a.shown = true
		a.model.Parent = fx.folder()
	end
end

local function hide(a: Actor?)
	if not a then
		return
	end
	a.mode = "gone"
	if a.shown then
		a.shown = false
		a.model.Parent = nil
	end
end

local function keyOf(kind: string, team: number, scale: number): string
	return `{kind}|{team}|{scale}`
end

local function buildSet(kind: string, team: number, scale: number): Set
	local detail = fx.level() ~= "Low"
	local actors: { Actor } = {}
	for _, model in piecesOf(kind, team, scale, detail) do
		local root = model.PrimaryPart :: BasePart
		local low, wide = math.huge, 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
				local cf, h = d.CFrame, d.Size / 2
				local reach = math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z
				low = math.min(low, cf.Position.Y - reach)
				local across = math.abs(cf.XVector.X) * h.X + math.abs(cf.YVector.X) * h.Y + math.abs(cf.ZVector.X) * h.Z
				wide = math.max(wide, math.abs(cf.Position.X - root.CFrame.Position.X) + across)
			end
		end
		table.insert(actors, {
			model = model,
			root = root,
			name = tostring(model:GetAttribute("Piece")),
			home = root.CFrame,
			at = root.CFrame,
			mode = "gone",
			pos = Vector3.zero,
			turn = CFrame.identity,
			vel = Vector3.zero,
			axis = UP,
			spin = 0,
			gravity = T.gravity,
			drag = 0,
			bounce = T.bounce,
			flutter = 0,
			tall = math.clamp(root.CFrame.Position.Y - low, 0.2, 5),
			wide = wide,
			age = 0,
			hits = 0,
			settle = false,
			ends = math.huge,
			shown = false,
		})
	end
	local set = { key = keyOf(kind, team, scale), detail = detail, actors = actors, busy = false }
	table.insert(sets, set)
	return set
end

local function dropSet(i: number)
	for _, a in sets[i].actors do
		a.model:Destroy()
	end
	table.remove(sets, i)
end

local function take(kind: string, team: number, scale: number): Set?
	local key, detail = keyOf(kind, team, scale), fx.level() ~= "Low"
	for i = #sets, 1, -1 do
		local set = sets[i]
		if not set.busy and set.detail ~= detail then
			dropSet(i) -- built for another quality level
		end
	end
	local same = 0
	for _, set in sets do
		if set.key == key then
			if not set.busy then
				return set
			end
			same += 1
		end
	end
	if same >= T.copies then
		return nil
	end
	if #sets >= T.sets then
		for i, set in sets do
			if not set.busy then
				dropSet(i)
				break
			end
		end
		if #sets >= T.sets then
			return nil
		end
	end
	return buildSet(kind, team, scale)
end

-- Directing ------------------------------------------------------------------------------------------------------------------------

local function near(position: Vector3, range: number): boolean
	return (position - fx.eye()).Magnitude < range
end

local function begin(
	kind: string,
	cf: CFrame,
	team: number,
	scale: number,
	options: { mine: boolean?, push: Vector3?, always: boolean? }
): Show?
	if not options.always and (#shows >= fx.pick(T.shows) + (if options.mine then 1 else 0) or not near(cf.Position, fx.pick(T.range))) then
		return nil
	end
	local model = modelOf(kind)
	local set = if model then take(model, team, scale) else nil
	if not model or not set then
		return nil
	end
	set.busy = true
	for _, a in set.actors do
		a.mode, a.at, a.age, a.hits, a.settle = "with", a.home, 0, 0, false
		a.gravity, a.drag, a.bounce, a.flutter, a.ends = T.gravity, 0, T.bounce, 0, math.huge
		place(a, cf * a.home)
	end
	local show: Show = {
		kind = model,
		set = set,
		cf = cf,
		frame = cf,
		t = 0,
		ends = T.life,
		push = options.push or Vector3.zero,
		mine = options.mine == true,
		team = team,
		size = infoOf(model).radius * scale,
		drive = nil,
		cues = {},
		timers = {},
	}
	table.insert(shows, show)
	return show
end

local function cue(s: Show, at: number, run: () -> ())
	table.insert(s.cues, { at = at, run = run })
end

local function every(s: Show, name: string, gap: number, dt: number): boolean
	local left = (s.timers[name] or 0) - dt
	s.timers[name] = if left <= 0 then gap else left
	return left <= 0
end

local function find(s: Show, name: string): Actor?
	for _, a in s.set.actors do
		if a.name == name then
			return a
		end
	end
	return nil
end

local function named(s: Show, prefix: string): { Actor }
	local out: { Actor } = {}
	for _, a in s.set.actors do
		if string.sub(a.name, 1, #prefix) == prefix then
			table.insert(out, a)
		end
	end
	return out
end

local function spot(a: Actor): CFrame
	return a.root.CFrame
end

-- Lets one piece go
local function throw(a: Actor?, vel: Vector3, spin: number?, axis: Vector3?)
	if not a or a.mode == "gone" then
		return
	end
	local cf = spot(a)
	a.mode, a.pos, a.turn, a.vel, a.age, a.hits = "fly", cf.Position, cf.Rotation, vel, 0, 0
	a.spin = spin or T.spin * rng:NextNumber(0.5, 1.3)
	a.axis = if axis and axis.Magnitude > 0.01 then axis.Unit else rng:NextUnitVector()
end

-- Whatever still holds together flies apart from its middle
local function apart(s: Show, out: number, up: number)
	local middle = (s.frame * CFrame.new(infoOf(s.kind).center * 0.8)).Position
	for _, a in s.set.actors do
		if a.mode == "with" then
			local dir = spot(a).Position - middle
			dir = if dir.Magnitude > 0.2 then dir.Unit else rng:NextUnitVector()
			throw(
				a,
				(dir + rng:NextUnitVector() * 0.4) * out * rng:NextNumber(0.7, 1.2) + UP * up * rng:NextNumber(0.6, 1.2) + s.push * T.push,
				nil
			)
		end
	end
end

local function crumbs(s: Show, style: string, position: Vector3, colors: Colors, count: number, options: any?)
	local o = options or {}
	o.important = s.mine
	o.floor = { y = s.cf.Position.Y, x = s.cf.Position.X, z = s.cf.Position.Z, reach = T.table }
	fx.chips(style, position, colors, count, o)
end

local function middle(s: Show): Vector3
	return (s.frame * CFrame.new(infoOf(s.kind).center)).Position
end

local function out(t: number): number -- quick, then slower
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local function into(t: number): number -- slow, then quicker
	t = math.clamp(t, 0, 1)
	return t * t * t
end
local function between(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function flat(v: Vector3): Vector3
	local f = v3(v.X, 0, v.Z)
	if f.Magnitude > 0.05 then
		return f.Unit
	end
	local a = rng:NextNumber() * TAU
	return v3(math.cos(a), 0, math.sin(a))
end

-- Turns the show's face (-Z) to the camera, level: the pause in which the thing looks at you
local function facing(position: Vector3): CFrame
	local to = fx.eye() - position
	to = v3(to.X, 0, to.Z)
	return if to.Magnitude > 1 then CFrame.lookAt(position, position + to) else CFrame.new(position)
end

-- Left or right as the camera sees it. Whoever breaks a thing is flying straight at it, so jokes play across the picture
local function aside(): Vector3
	local right = fx.view().RightVector
	return flat(right) * (if rng:NextNumber() < 0.5 then -1 else 1)
end

-- The jokes ---------------------------------------------------------------------------------------------------------------------------

local PLAY: { [string]: (s: Show) -> () } = {}

-- The box jumps up spinning and shedding flakes, stops dead, looks at you ... and goes off.
function PLAY.cereal(s)
	local J = T.cereal
	local yaw = 0
	local top = v3(0, 12, 0)
	s.drive = function(t: number, dt: number)
		if t < J.crouch then
			s.frame = s.cf * CFrame.Angles(-0.4 * out(t / J.crouch), 0, 0)
		elseif t < J.stop then
			local k = between(t, J.crouch, J.stop)
			yaw = out(k) * TAU * J.turns
			s.frame = s.cf * CFrame.new(0, J.height * out(k), 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, 0.28 * (1 - k))
			if every(s, "shed", J.shed, dt) then
				local dir = s.frame:VectorToWorldSpace(v3(0.8, 0.7, 0))
				crumbs(s, "flakes", (s.frame * CFrame.new(top)).Position, T.colors.flakes, 3, { dir = dir, spread = 0.25, speed = 0.9 })
			end
		elseif t < J.bang then
			-- the look: face to face, swelling with a held breath
			local breath = math.sin(between(t, J.stop, J.bang) * math.pi * 0.5)
			s.frame = facing(s.cf.Position + UP * (J.height + breath * 0.8)) * CFrame.Angles(0.14 * breath, 0, 0)
		end
	end
	cue(s, J.bang, function()
		local at = middle(s)
		fx.pop(at, 7, Fx.Colors.cream, 0.16, s.mine)
		crumbs(s, "flakes", at, T.colors.flakes, J.flakes, { speed = 1.25, area = v3(5, 8, 2) })
		crumbs(s, "loops", at, T.colors.loops, J.loops, { speed = 1.1, area = v3(5, 8, 2) })
		-- the toy in the box, last of all
		crumbs(s, "stars", at, { Fx.Colors.gold }, 3, { dir = UP, spread = 0.2 })
		apart(s, 24, 18)
	end)
	s.ends = J.bang + 1.9
end

-- The stack sways wider and wider, hangs at an impossible angle, and lets go of one plate at a time. The last one rings.
function PLAY.plates(s)
	local J = T.plates
	local stack = named(s, "plate")
	local shards = named(s, "shards")
	for _, a in shards do
		hide(a)
	end
	local dir = aside() -- towards the side of the screen: a lean straight away from you is no lean at all
	local across = s.cf:VectorToObjectSpace(dir)
	local axis = UP:Cross(across)
	axis = if axis.Magnitude > 0.01 then axis.Unit else Vector3.xAxis
	s.drive = function(t: number)
		local sway = if t < J.hold
			then math.sin(t * J.rate) * between(t, 0, J.hold) * 0.75
			else 1 + math.sin(t * 40) * 0.03 * (1 - between(t, J.hold, J.go))
		if t >= J.hold then
			-- swings through to the far side and stays there
			sway *= out(between(t, J.hold, J.hold + 0.16))
		end
		for i, a in stack do
			if a.mode == "with" then
				local k = (i - 1) / (#stack - 1)
				a.at = CFrame.new(across * sway * J.lean * k ^ 1.5)
					* a.home
					* CFrame.fromAxisAngle(a.home:VectorToObjectSpace(axis), sway * 0.4 * k)
			end
		end
	end
	for i = #stack, 2, -1 do
		local n = #stack - i
		cue(s, J.go + n * J.gap, function()
			local a = stack[i]
			throw(a, dir * rng:NextNumber(15, 21) + UP * (5 + n), 9, a.root.CFrame.UpVector)
			a.bounce, a.settle = 0.35, true
			fx.emit("puff", spot(a).Position, dir, Fx.Colors.cream, 2, s.mine)
		end)
	end
	local crash = J.go + #stack * J.gap + 0.12
	cue(s, crash, function()
		for i, a in shards do
			a.mode = "with"
			throw(a, dir * 14 + UP * 26 + rng:NextUnitVector() * 8, 10)
			a.ends = crash + 0.9 + i * 0.1
		end
		crumbs(s, "shards", s.cf.Position + dir * 7 + UP * 2, T.colors.china, J.shards, { dir = UP, spread = 0.7 })
	end)
	-- the bottom plate stays behind, thinks about it, and rings
	cue(s, crash + 0.1, function()
		local a = stack[1]
		if a then
			a.mode, a.pos, a.turn, a.age = "coin", s.cf.Position, CFrame.identity, 0
		end
	end)
	s.ends = crash + 0.1 + T.coin + 0.35
end

-- One pop. Two. Then all of it. And when it is quiet: one more.
function PLAY.popcorn(s)
	local J = T.popcorn
	local corns = named(s, "corn")
	local function kernel()
		crumbs(s, "popcorn", (s.cf * CFrame.new(0, 6, 0)).Position, T.colors.popcorn, 1, { dir = UP, spread = 0.2 })
	end
	local jolt = 0
	for _, at in J.first do
		cue(s, at, function()
			jolt = 1
			kernel()
		end)
	end
	s.drive = function(t: number, dt: number)
		local shake = into(between(t, 0, J.go))
		jolt = math.max(0, jolt - dt * 7)
		if t < J.go then
			s.frame = s.cf * CFrame.new(0, jolt * 0.6, 0) * CFrame.Angles(math.sin(t * 47) * 0.1 * shake, 0, math.cos(t * 41) * 0.1 * shake)
		elseif t < J.stop then
			-- the bowl kicks back with every gush
			local beat = math.abs(math.sin((t - J.go) * J.beat))
			s.frame = s.cf * CFrame.new(0, beat * 2.2, 0) * CFrame.Angles(math.sin(t * 13) * 0.16, t * 2, math.cos(t * 11) * 0.16)
			if every(s, "gush", J.gap, dt) then
				local from = (s.frame * CFrame.new(0, 6, 0)).Position
				crumbs(
					s,
					"popcorn",
					from,
					T.colors.popcorn,
					J.gush,
					{ dir = s.frame.UpVector, spread = 0.26, speed = J.speed, area = v3(6, 1, 6) }
				)
			end
		elseif t < J.last then
			s.frame = s.cf * CFrame.new(0, 0, 0)
		else
			-- the late one turns the bowl right over
			local k = between(t, J.last, J.last + 0.55)
			s.frame = s.cf * CFrame.new(0, math.sin(k * math.pi) * 9 + k * 4, 0) * CFrame.Angles(out(k) * math.pi, 0, 0)
		end
	end
	cue(s, J.go, function()
		fx.pop((s.cf * CFrame.new(0, 7, 0)).Position, 6, Fx.Colors.cream, 0.16, s.mine)
		for i, a in corns do
			throw(a, UP * (34 + i * 7) + rng:NextUnitVector() * 11, 8)
		end
	end)
	cue(s, J.last, function()
		kernel()
		fx.emit("spark", (s.cf * CFrame.new(0, 7, 0)).Position, UP, Fx.Colors.cream, 6, s.mine)
	end)
	s.ends = J.last + 0.95
end

-- Pressed flat, then off like a cork. At the top it notices where it is.
function PLAY.duck(s)
	local J = T.duck
	local dir = aside()
	s.drive = function(t: number)
		if t < J.go then
			s.frame = s.cf * CFrame.new(0, -0.9 * out(t / J.go), 0) * CFrame.Angles(0.5 * out(t / J.go), 0, 0)
		elseif t < J.top then
			local k = between(t, J.go, J.top)
			s.frame = s.cf
				* CFrame.new(0, J.height * out(k), 0)
				* CFrame.Angles(0, out(k) * TAU * 3, 0)
				* CFrame.Angles(1.1 * (1 - k), 0, 0)
		elseif t < J.fall then
			-- treads air: left, right, down ... oh
			local k = between(t, J.top, J.fall)
			local turn = if k < 0.35 then 0.7 elseif k < 0.7 then -0.7 else 0
			s.frame = facing(s.cf.Position + UP * (J.height + math.sin(t * 34) * 0.25))
				* CFrame.Angles(if k > 0.7 then -0.5 else 0, turn, 0)
		else
			-- belly flop, two bounces, each with half a somersault more than needed
			local fallen = t - J.fall
			local first = J.drop
			if fallen < first then
				local k = fallen / first
				s.frame = s.cf * CFrame.new(0, J.height * (1 - k * k), 0) * CFrame.Angles(-0.5 - k * 0.6, 0, 0)
			else
				local k = fallen - first
				local span, high, n = J.hop, 8, 0
				while k > span and n < 3 do
					k -= span
					span *= 0.7
					high *= 0.35
					n += 1
				end
				local e = if n >= 3 then 0 else k / span
				s.frame = s.cf
					* CFrame.new(s.cf:VectorToObjectSpace(dir) * math.min(6, (fallen - first) * 7) + v3(0, math.sin(e * math.pi) * high, 0))
					* CFrame.Angles(if n == 0 then -TAU * e else 0, 0, math.sin(e * math.pi) * 0.4)
			end
		end
	end
	local function splash(count: number)
		crumbs(s, "drops", s.cf.Position + UP, T.colors.water, count, { dir = UP, spread = 0.45 })
	end
	cue(s, J.go, function()
		fx.pop(s.cf.Position + UP, 5, T.colors.water[2], 0.18, s.mine)
		fx.emit("puff", s.cf.Position, UP, Fx.Colors.cream, 6, s.mine)
		splash(J.drops)
	end)
	cue(s, J.fall + J.drop, function()
		splash(math.ceil(J.drops * 0.7))
	end)
	s.ends = J.fall + J.drop + J.hop * 2.2 + 0.5
end

-- Comes to the boil: the lid dances higher on the steam, floats ... and the pot sneezes.
function PLAY.teapot(s)
	local J = T.teapot
	local lid = find(s, "lid")
	s.drive = function(t: number, dt: number)
		local heat = between(t, 0, J.lift)
		if t < J.quiet then
			local shake = heat * heat
			s.frame = s.cf
				* CFrame.new(0, math.abs(math.sin(t * 31)) * 0.5 * shake, 0)
				* CFrame.Angles(math.sin(t * 43) * 0.09 * shake, 0, math.cos(t * 37) * 0.13 * shake)
			if every(s, "steam", 0.09, dt) then
				local mouth = s.frame * CFrame.new(5.9, 5.8, 0)
				fx.emit("puff", mouth.Position, s.frame:VectorToWorldSpace(v3(0.6, 0.8, 0)), WHITE, 2 + math.floor(heat * 3), s.mine)
			end
		elseif t < J.bang then
			-- quiet: it leans back for the sneeze
			local k = out(between(t, J.quiet + 0.1, J.bang))
			s.frame = s.cf * CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, 0.45 * k)
		end
		if lid and lid.mode == "with" then
			local up = if t < J.lift then math.abs(math.sin(t * 26)) * 1.2 * heat else 0
			if t >= J.lift and t < J.quiet then
				up = J.high * out(between(t, J.lift, J.lift + 0.3)) + math.sin(t * 19) * 0.6
			elseif t >= J.quiet then
				up = J.high * (1 - into(between(t, J.quiet, J.quiet + 0.2)))
			end
			lid.at = CFrame.new(0, up, 0) * lid.home * CFrame.Angles(math.sin(t * 21) * 0.05 * up, t * 3, math.cos(t * 17) * 0.05 * up)
		end
	end
	cue(s, J.bang, function()
		local at = middle(s)
		fx.pop(at, 7, WHITE, 0.18, s.mine)
		fx.emit("puff", at, nil, WHITE, 14, s.mine)
		crumbs(s, "drops", at, T.colors.tea, J.tea, { dir = UP, spread = 0.7 })
		throw(lid, UP * 52 + flat(s.push) * 7, 14, Vector3.xAxis)
		if lid then
			lid.settle = true
		end
		apart(s, 22, 14)
	end)
	s.ends = J.bang + 2.4
end

-- Dominoes. The last one thinks it has got away with it.
function PLAY.books(s)
	local J = T.books
	local row = named(s, "book")
	local plan: { { start: number, lie: number, foot: Vector3 } } = {}
	local scale = s.size / ToyModel.Kinds.books.radius
	for i, a in row do
		local h = a.home.Position
		local start = J.start + (i - 1) * J.gap + (if i == #row then J.late else 0)
		local foot = v3(h.X + 1.2 * scale, 0, h.Z)
		local lie = if i == #row then math.rad(90) else math.rad(J.lie)
		cue(s, start + J.fall, function()
			fx.emit("puff", (s.cf * CFrame.new(foot + v3(5 * scale, 0.5, 0))).Position, s.cf.RightVector, DUST, 4, s.mine)
			if i == #row then
				crumbs(
					s,
					"pages",
					(s.cf * CFrame.new(foot + v3(5 * scale, 1, 0))).Position,
					T.colors.pages,
					J.pages,
					{ dir = UP, spread = 0.5 }
				)
			end
		end)
		plan[i] = { start = start, lie = lie, foot = foot }
	end
	s.drive = function(t: number)
		for i, a in row do
			if a.mode == "with" then
				local start, lie, foot = plan[i].start, plan[i].lie, plan[i].foot
				local angle = lie * into(between(t, start, start + J.fall)) ^ 0.8
				if i == 1 and t < J.start then
					angle = -0.12 * math.sin(between(t, 0, J.start) * math.pi)
				elseif i == #row and t < start then
					-- rocks away, rocks back, stands still, is relieved
					local k = between(t, start - J.late, start)
					angle = math.sin(k * TAU * 1.5) * 0.2 * (1 - k)
				end
				a.at = CFrame.new(foot) * CFrame.Angles(0, 0, -angle) * CFrame.new(-foot) * a.home
			end
		end
	end
	s.ends = J.start + #row * J.gap + J.late + J.fall + 0.8
end

-- Whoompf. Then it snows. The button comes down when everybody has forgotten it.
function PLAY.cushion(s)
	local J = T.cushion
	s.drive = function(t: number)
		if t < J.go then
			-- sucks itself flat first
			s.frame = s.cf * CFrame.new(0, -0.7 * out(t / J.go), 0) * CFrame.Angles(math.sin(t * 60) * 0.03, 0, 0)
		end
	end
	cue(s, J.go, function()
		local at = middle(s) + UP
		fx.pop(at, 9, WHITE, 0.2, s.mine)
		crumbs(s, "feathers", at, T.colors.feathers, J.feathers, { dir = UP, spread = 0.75, area = v3(8, 2, 8) })
		for i, a in named(s, "cloth") do
			local side = s.cf.RightVector * (if i == 1 then -1 else 1)
			throw(a, side * 22 + UP * 24, 7, s.cf.LookVector)
			a.drag = 1.2
		end
		for _, a in named(s, "feathers") do
			throw(a, UP * rng:NextNumber(26, 40) + rng:NextUnitVector() * 16, 3)
			a.gravity, a.drag, a.flutter = 13, 1.9, 7
		end
		local button = find(s, "button")
		throw(button, UP * 76 + flat(s.push) * 5, 16, Vector3.xAxis)
		if button then
			button.settle = true
		end
	end)
	s.ends = J.go + 3.1
end

-- The bowl spins up like a roundabout and serves the fruit one by one; then it puts itself on like a hat.
function PLAY.fruitbowl(s)
	local J = T.fruitbowl
	local yaw = 0
	s.drive = function(t: number, dt: number)
		local speed = if t < J.first then into(t / J.first) * J.speed else J.speed
		if t < J.flip then
			yaw += speed * dt
			local lean = math.sin(t * 9) * 0.12 * between(t, 0, J.first)
			s.frame = s.cf * CFrame.Angles(0, yaw, 0) * CFrame.Angles(lean, 0, lean)
		else
			local k = between(t, J.flip, J.flip + 0.6)
			s.frame = s.cf * CFrame.new(0, math.sin(k * math.pi) * 13 + k * 4.2, 0) * CFrame.Angles(out(k) * math.pi, yaw * (1 - k), 0)
		end
	end
	for i, name in { "apple", "orange", "pear", "bananas", "grapes" } do
		cue(s, J.first + (i - 1) * J.gap, function()
			local a = find(s, name)
			if not a then
				return
			end
			local arm = spot(a).Position - s.frame.Position
			local away = flat(v3(arm.X, 0, arm.Z) + v3(arm.Z, 0, -arm.X))
			throw(a, away * rng:NextNumber(17, 24) + UP * rng:NextNumber(26, 36), 9)
			a.bounce = if name == "bananas" then 0.4 else 0.78
			fx.emit("spark", spot(a).Position, away, Fx.Colors.cream, 3, s.mine)
		end)
	end
	cue(s, J.flip, function()
		crumbs(s, "loops", middle(s), T.colors.fruit, 14, { dir = UP, spread = 0.5 }) -- a last handful of grapes
	end)
	cue(s, J.flip + 0.6, function()
		fx.emit("puff", s.cf.Position + UP, nil, DUST, 6, s.mine)
	end)
	s.ends = J.flip + 1.7
end

-- The shade hops off, turns round and sits down crooked. The bulb blinks once: did you see that? Then it faints.
function PLAY.lamp(s)
	local J = T.lamp
	local shade, bulb = find(s, "shade"), find(s, "bulb")
	s.drive = function(t: number)
		if shade and shade.mode == "with" then
			local k = between(t, 0.1, J.land)
			local crooked = math.rad(J.crooked) * out(k)
			shade.at = CFrame.new(math.sin(k * math.pi) * 1.5, math.sin(k * math.pi) * J.hop - k * 0.8, 0)
				* shade.home
				* CFrame.Angles(0, out(k) * TAU, crooked)
		end
		if bulb and bulb.mode == "with" then
			local off = t > J.land + 0.15 and t < J.land + 0.4 -- one blink, never a flicker
			bulb.at = if off then CFrame.new(0, -400, 0) else bulb.home
		end
		local k = into(between(t, J.faint, J.faint + 0.7))
		s.frame = s.cf * CFrame.Angles(0, 0, -math.pi / 2 * k)
	end
	cue(s, J.faint + 0.7, function()
		local at = if shade then spot(shade).Position else s.frame.Position
		fx.emit("puff", at, UP, DUST, 8, s.mine)
		crumbs(s, "shards", at, T.colors.china, 10, { dir = UP, spread = 0.7 })
		throw(shade, s.cf.RightVector * 16 + UP * 14, 5)
	end)
	s.ends = J.faint + 1.8
end

-- Rings itself mad, and out comes the spring.
function PLAY.alarm(s)
	local J = T.alarm
	s.drive = function(t: number)
		if t < J.go then
			local k = between(t, 0, J.go)
			s.frame = s.cf
				* CFrame.new(math.sin(t * 52) * 0.9 * k, math.abs(math.sin(t * 26)) * 1.6 * k, 0)
				* CFrame.Angles(0, 0, math.sin(t * 52) * 0.22 * k)
		else
			s.frame = s.cf
		end
		-- the face on its spring: out, back, out, back
		local since = t - J.go
		local far = if since > 0 then J.reach * math.exp(-since * 1.6) * math.abs(math.cos(since * 9)) + J.reach * 0.25 else 0
		for _, name in { "dial", "hands" } do
			local a = find(s, name)
			if a and a.mode == "with" then
				a.at = CFrame.new(0, math.sin(since * 7) * far * 0.12, -far * math.min(1, since * 12)) * a.home
			end
		end
	end
	cue(s, J.go, function()
		crumbs(s, "gears", middle(s), T.colors.brass, 8, { speed = 1.6, life = 1.2 })
		for i, name in { "bellL", "bellR", "hammer", "key" } do
			throw(find(s, name), UP * (24 + i * 6) + rng:NextUnitVector() * 12, 12)
		end
	end)
	s.ends = J.go + 2
end

-- The grandfather clock: a deep breath, the face goes out on its spring, the cuckoo comes to see what is the matter. Three times.
function PLAY.clock(s)
	local J = T.clock
	local bird, dial, pendulum = find(s, "cuckoo"), find(s, "dial"), find(s, "pendulum")
	s.drive = function(t: number)
		local shake = between(t, 0, J.go) * (if t < J.go then 1 else math.exp(-(t - J.go) * 4))
		s.frame = s.cf * CFrame.Angles(0, 0, math.sin(t * 44) * 0.02 * shake)
		if dial and dial.mode == "with" then
			local since = math.max(0, t - J.go)
			local far = if since > 0
				then J.reach * (0.45 + 0.55 * math.exp(-since * 1.8) * math.cos(since * 10)) * math.min(1, since * 14)
				else 0
			dial.at = CFrame.new(0, -far * 0.12 + math.sin(since * 8) * far * 0.08, -far) * dial.home * CFrame.Angles(0, 0, since * 3)
		end
		if bird and bird.mode == "with" then
			local up = 0
			for i = 0, 2 do
				local k = between(t, J.bird + i * J.call, J.bird + i * J.call + J.call * 0.8)
				up = math.max(up, math.sin(k * math.pi) * J.jump)
			end
			bird.at = CFrame.new(0, up, -up * 0.5) * bird.home
		end
		if pendulum and pendulum.mode == "with" then
			local top = pendulum.home.Position + v3(0, 22, 0)
			pendulum.at = CFrame.new(top)
				* CFrame.Angles(0, 0, math.sin(t * 24) * 0.3 * between(t, 0, J.go))
				* CFrame.new(-top)
				* pendulum.home
		end
	end
	cue(s, J.go, function()
		if dial then
			crumbs(s, "gears", spot(dial).Position, T.colors.brass, 10, { dir = s.cf.LookVector, spread = 0.5, speed = 1.7, life = 1.2 })
		end
	end)
	cue(s, J.bird + 3 * J.call, function()
		-- and off it flies, for good
		throw(bird, UP * 30 + s.cf.LookVector * 24, 4, UP)
		throw(dial, s.cf.LookVector * 26 + UP * 8, 9)
		if bird then
			bird.gravity = 18
		end
	end)
	s.ends = J.bird + 3 * J.call + 1.1
end

-- Round and round, much too fast; then the world leaves its stand and rolls off on business of its own
function PLAY.globe(s)
	local J = T.globe
	local world = find(s, "world")
	local yaw: number = 0
	s.drive = function(t: number, dt: number)
		yaw += into(t / J.go) * J.speed * dt
		if world and world.mode == "with" then
			world.at = CFrame.new(0, into(between(t, J.go * 0.6, J.go)) * 5, 0) * world.home * CFrame.Angles(0, yaw, 0)
		end
	end
	cue(s, J.go, function()
		if world then
			fx.emit("puff", spot(world).Position, nil, DUST, 8, s.mine)
			crumbs(s, "drops", spot(world).Position, T.colors.water, 16, { spread = 1 }) -- the seas come loose
			throw(world, flat(s.push) * 26 + UP * 34, 7)
			world.bounce = 0.7
		end
		for _, a in s.set.actors do
			if a ~= world and a.name ~= "foot" and a.name ~= "post" then
				throw(a, UP * 26 + rng:NextUnitVector() * 14, 8)
			end
		end
	end)
	s.ends = J.go + 2.2
end

-- Its key winds itself up, much too far. The key leaves. Then the tracks leave, separately.
function PLAY.tank(s)
	local J = T.tank
	local key, turret, barrel = find(s, "key"), find(s, "turret"), find(s, "barrel")
	s.drive = function(t: number)
		local k = between(t, 0, J.go)
		if t < J.go then
			s.frame = s.cf
				* CFrame.new(0, math.abs(math.sin(t * 33)) * 0.7 * k, 0)
				* CFrame.Angles(math.sin(t * 45) * 0.1 * k, 0, math.cos(t * 39) * 0.1 * k)
		end
		if key and key.mode == "with" then
			key.at = key.home * CFrame.Angles(0, 0, into(k) * TAU * 6)
		end
		-- the turret goes up on a spring and looks about
		if t >= J.go then
			local since = t - J.go
			local up = J.spring * (1 - math.exp(-since * 9) * math.cos(since * 22))
			for _, a in { turret, barrel } :: { Actor? } do
				if a and a.mode == "with" then
					a.at = CFrame.new(0, up, 0) * CFrame.Angles(0, math.sin(since * 7) * 0.9, math.sin(since * 16) * 0.12) * a.home
				end
			end
		end
	end
	cue(s, J.go, function()
		local at = middle(s)
		fx.pop(at, 6, Fx.Colors.cream, 0.16, s.mine)
		crumbs(s, "gears", at, T.colors.brass, 7, { speed = 1.8, dir = UP, spread = 0.6, life = 1.1 })
		throw(key, UP * J.key + s.cf.LookVector * -8, 22, s.cf.LookVector)
		if key then
			key.settle = true
		end
	end)
	cue(s, J.off, function()
		for i, name in { "trackL", "trackR" } do
			local a = find(s, name)
			-- one goes on as if nothing had happened, the other goes home
			throw(a, s.cf.LookVector * (if i == 1 then 30 else -24) + UP * 5, 0)
			if a then
				a.bounce, a.drag = 0.2, 0.4
			end
		end
		fx.emit("puff", s.cf.Position + UP, nil, DUST, 7, s.mine)
	end)
	cue(s, J.off + 0.75, function()
		apart(s, 13, 18)
	end)
	s.ends = J.off + 2.1
end

-- One last shot: the cork goes one way, the gun the other, and then it droops.
function PLAY.gun(s)
	local J = T.gun
	s.drive = function(t: number)
		local back = if t < 0.1 then -out(t / 0.1) * 0.15 else math.exp(-(t - 0.1) * 5) * J.recoil
		local droop = out(between(t, J.droop, J.droop + 0.25))
		local wag = math.sin((t - J.droop) * 15) * math.exp(-(t - J.droop) * 3.5) * 0.35
		for _, name in { "gun", "cradle" } do
			local a = find(s, name)
			if a and a.mode == "with" then
				local pivot = v3(0, a.home.Position.Y, 1.5)
				local dip = if name == "gun" and t >= J.droop then -(1.05 * droop + wag) else 0
				a.at = CFrame.new(0, 0, back) * CFrame.new(pivot) * CFrame.Angles(dip, 0, 0) * CFrame.new(-pivot) * a.home
			end
		end
	end
	cue(s, 0.1, function()
		local a = find(s, "cork")
		if a then
			local dir = (s.cf.LookVector + UP * 0.35).Unit
			fx.pop(spot(a).Position, 3.4, Fx.Colors.cream, 0.14, s.mine)
			fx.emit("puff", spot(a).Position, dir, Fx.Colors.cream, 7, s.mine)
			throw(a, dir * J.cork, 14)
			a.bounce = 0.72
		end
	end)
	cue(s, J.fall, function()
		apart(s, 12, 17)
		crumbs(s, "bricks", middle(s), { fx.teamColor(s.team), T.colors.wood[1] }, 8, { speed = 0.7 })
	end)
	s.ends = J.fall + 1.5
end

-- A slow leak, a short silence, and then round and round the room with a rude noise.
function PLAY.blimp(s)
	local J = T.blimp
	local room: { min: Vector3, max: Vector3 }? = nil
	for _, r in Layout.Rooms do
		local p = s.cf.Position
		if p.X >= r.min.X and p.X <= r.max.X and p.Z >= r.min.Z and p.Z <= r.max.Z then
			room = r
		end
	end
	local lo = if room then room.min + v3(1, 1, 1) * J.margin else s.cf.Position - v3(30, 20, 30)
	local hi = if room then room.max - v3(1, 1, 1) * J.margin else s.cf.Position + v3(30, 20, 30)
	local pos, dir = s.cf.Position, s.cf.LookVector
	s.drive = function(t: number, dt: number)
		if t < J.go then
			local k = between(t, 0, J.go)
			s.frame = s.cf * CFrame.Angles(0.35 * k, 0, math.sin(t * 38) * 0.08 * k)
			return
		elseif t >= J.flop then
			return
		end
		local k = between(t, J.go, J.flop)
		local since = t - J.go
		-- curls that get tighter as the air runs out; the room's middle pulls it off the walls
		local side = dir:Cross(UP)
		side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
		local curl = side * math.cos(since * 5.3) * (4 + k * 5) + UP * math.sin(since * 7.1) * (3 + k * 4)
		local mid = (lo + hi) / 2
		local half = (hi - lo) / 2
		local off = pos - mid
		local pull = -v3((off.X / math.max(half.X, 1)) ^ 3, (off.Y / math.max(half.Y, 1)) ^ 3, (off.Z / math.max(half.Z, 1)) ^ 3) * 14
		dir = (dir + (curl + pull) * dt).Unit
		pos += dir * J.speed * (1 - k * 0.45) * dt
		pos = v3(math.clamp(pos.X, lo.X, hi.X), math.clamp(pos.Y, lo.Y, hi.Y), math.clamp(pos.Z, lo.Z, hi.Z))
		local steady = if math.abs(dir.Y) > 0.97 then Vector3.xAxis else UP
		s.frame = CFrame.lookAt(pos, pos + dir, steady) * CFrame.Angles(0, 0, since * 9)
		if every(s, "raspberry", 0.05, dt) then
			fx.emit("puff", pos - dir * 9, -dir, Fx.Colors.cream, 3, true)
		end
	end
	cue(s, J.go, function()
		fx.pop(pos, 6, Fx.Colors.cream, 0.15, true)
		crumbs(s, "confetti", pos, T.colors.gifts, 14, { dir = -dir, spread = 0.4 }) -- the patch goes
	end)
	cue(s, J.flop, function()
		fx.emit("puff", pos, nil, Fx.Colors.cream, 10, true)
		for _, a in s.set.actors do
			throw(a, dir * 8 + rng:NextUnitVector() * 9 + UP * 7, 3)
			a.gravity, a.drag, a.flutter = 26, 1.4, 5
		end
	end)
	s.ends = J.flop + 2.6
end

-- Job things (docs/MISSIONS.md 6). How a job ends for a fort is in client/Payoffs ---------------------------------------------------------

-- The patch goes and the balloon leaves without them. The basket hangs there. The crew look down, look at you ... and drop.
function PLAY.bomber(s)
	local J = T.bomber
	local rise, wind = 0, 0
	s.drive = function(t: number, dt: number)
		if t < J.go then
			local k = between(t, 0, J.go)
			s.frame = s.cf * CFrame.Angles(math.sin(t * 40) * 0.06 * k, 0, math.sin(t * 33) * 0.12 * k)
			return
		end
		-- up and round, rudely, shrinking into the distance
		local since = t - J.go
		rise = J.high * out(since / 0.9)
		wind += dt * 9
		for _, name in { "balloon", "tail", "key" } do
			local a = find(s, name)
			if a and a.mode == "with" then
				a.at = CFrame.new(math.cos(wind) * 5 * between(since, 0, 0.4), rise, math.sin(wind) * 5 * between(since, 0, 0.4))
					* CFrame.Angles(0.9 * math.sin(since * 6), wind, 0)
					* a.home
			end
		end
		if t < J.balloon and every(s, "raspberry", 0.06, dt) then
			fx.emit("puff", (s.cf * CFrame.new(math.cos(wind) * 5, rise - 4, math.sin(wind) * 5)).Position, -UP, Fx.Colors.cream, 2, true)
		end
		-- the ones who stay: still, then a look down, then a look at you
		local look = if t < J.look then 0 elseif t < J.look + 0.3 then 0.55 else -0.15
		local crew = find(s, "crew")
		if crew and crew.mode == "with" then
			crew.at = CFrame.new(0, 0.5 * math.abs(math.sin(math.clamp((t - J.look) * 10, 0, math.pi))), 0)
				* CFrame.new(crew.home.Position)
				* CFrame.Angles(look, 0, 0)
				* CFrame.new(-crew.home.Position)
				* crew.home
		end
	end
	cue(s, J.go, function()
		s.frame = s.cf
		fx.pop((s.cf * CFrame.new(0, 3, 6)).Position, 6, Fx.Colors.cream, 0.15, true)
		crumbs(s, "confetti", (s.cf * CFrame.new(0, 3, 6)).Position, T.colors.gifts, 14, { dir = UP, spread = 0.5 })
	end)
	cue(s, J.balloon, function()
		for _, name in { "balloon", "tail", "key" } do
			local a = find(s, name)
			throw(a, rng:NextUnitVector() * 12, 4)
			if a then
				a.gravity, a.drag, a.flutter = 20, 1.6, 8
			end
		end
	end)
	cue(s, J.drop, function()
		for _, name in { "basket", "crew", "propeller" } do
			throw(find(s, name), UP * 2 + rng:NextUnitVector() * 3, 2.5)
		end
	end)
	-- the jam is the last to understand
	cue(s, J.drop + 0.28, function()
		local load = find(s, "load")
		throw(load, Vector3.zero, 1)
		if load then
			load.bounce = 0.1
		end
	end)
	s.ends = J.drop + 2.1
end

-- It strains, the lever goes mad. One toast leaves for the ceiling; the other peeps out, ducks, and is found standing there without a toaster.
function PLAY.toaster(s)
	local J = T.toaster
	local first, second, lever = find(s, "toast1"), find(s, "toast2"), find(s, "lever")
	s.drive = function(t: number, dt: number)
		local k = between(t, 0, J.go)
		if t < J.go then
			s.frame = s.cf * CFrame.new(0, math.abs(math.sin(t * 34)) * 0.6 * k, 0) * CFrame.Angles(0, 0, math.sin(t * 46) * 0.12 * k)
			if every(s, "smoke", 0.08, dt) then
				fx.emit("puff", (s.frame * CFrame.new(0, 8, 0)).Position, UP, Fx.Colors.cream, 2, true)
			end
		elseif t < J.bang then
			s.frame = s.cf
		end
		if lever and lever.mode == "with" then
			lever.at = CFrame.new(0, -math.abs(math.sin(t * 22)) * 2 * k, 0) * lever.home
		end
		if second and second.mode == "with" then
			-- in, up, left, right, in again
			local up = if t < J.go then -2.5 * k else -2.5 + 5 * math.sin(between(t, J.peep, J.duck) * math.pi)
			local turn = if t > J.peep then math.sin(between(t, J.peep + 0.1, J.duck - 0.05) * TAU) * 0.7 else 0
			if t >= J.bang then
				up, turn = 0, 0
			end
			local h = second.home.Position
			second.at = CFrame.new(h + UP * up) * CFrame.Angles(0, turn, 0) * CFrame.new(-h) * second.home
		end
	end
	cue(s, J.go, function()
		throw(first, UP * J.toast, 9, Vector3.xAxis)
		if first then
			first.settle = true
		end
		crumbs(s, "biscuits", (s.cf * CFrame.new(0, 8, 0)).Position, T.colors.crumbs, 10, { dir = UP, spread = 0.3 })
	end)
	cue(s, J.bang, function()
		local at = middle(s)
		fx.pop(at, 6, Fx.Colors.cream, 0.16, true)
		crumbs(s, "gears", at, T.colors.brass, 9, { dir = UP, spread = 0.6, speed = 1.5, life = 1.2 })
		for _, name in { "shellL", "shellR" } do
			local a = find(s, name)
			if a then
				throw(a, s.cf.RightVector * (if name == "shellL" then -22 else 22) + UP * 14, 5, s.cf.LookVector)
			end
		end
		throw(lever, UP * 38 + s.cf.RightVector * 16, 14)
		throw(find(s, "works"), UP * 24, 7)
	end)
	cue(s, J.faint, function()
		-- stiff as a board, flat on its face
		throw(second, s.cf.LookVector * 5, 2.6, s.cf.RightVector)
	end)
	s.ends = J.faint + 1.5
end

-- Up goes the bow, down goes the ship. The captain goes on standing on the water, very straight, until somebody tells him.
function PLAY.boat(s)
	local J = T.boat
	local last: Actor? = find(s, "captain") or find(s, "flag")
	s.drive = function(t: number, dt: number)
		local k = out(between(t, 0.05, J.stand))
		local sink = into(between(t, J.stand, J.under))
		s.frame = s.cf * CFrame.new(0, k * 3 - sink * J.deep, 0) * CFrame.Angles(k * 1.25, 0, 0) * CFrame.Angles(0, sink * 5, 0)
		if last and last.mode == "with" then
			-- not one bit of it: straight up, bobbing
			local h = last.home.Position
			local spot = s.cf * CFrame.new(h.X, 0.2 + math.sin(t * 7) * 0.4 + (h.Y - 3) * (1 - between(t, 0, 0.3)), h.Z)
			local down = into(between(t, J.oh, J.oh + 0.3)) * 9
			last.at = s.frame:Inverse() * (spot * CFrame.new(0, 2 - down, 0) * CFrame.Angles(0, if t > J.oh - 0.35 then 0.6 else 0, 0))
		end
		if t > J.stand and t < J.under + 0.3 and every(s, "blub", 0.09, dt) then
			crumbs(s, "bubbles", s.cf.Position + UP, T.colors.water, 1, { dir = UP, spread = 0.4, speed = 0.4 })
		end
	end
	cue(s, 0.05, function()
		crumbs(s, "drops", s.cf.Position, T.colors.water, 8, { dir = UP, spread = 0.5 })
	end)
	cue(s, J.under, function()
		for _, a in s.set.actors do
			if a ~= last then
				hide(a)
			end
		end
	end)
	cue(s, J.oh + 0.3, function()
		if last then
			hide(last)
		end
		crumbs(s, "drops", s.cf.Position, T.colors.water, 6, { dir = UP, spread = 0.15 })
	end)
	s.ends = J.oh + 0.5
end
PLAY.boats = PLAY.boat
PLAY.paperboat = PLAY.boat

-- Knock, knock. The lid goes for a spin, the glass goes, and the jam keeps the shape of the jar for a moment longer.
function PLAY.jamjar(s)
	local J = T.jar
	local jam, lid = find(s, "jam"), find(s, "lid")
	local pilot = find(s, "pilot")
	if pilot then
		hide(pilot) -- he is free: Things draws him from now on
	end
	s.drive = function(t: number)
		if t < J.go then
			s.frame = s.cf * CFrame.Angles(0, 0, math.sin(t * 60) * 0.12)
		elseif jam and jam.mode == "with" then
			local wobble = math.sin(t * 24) * 0.14
			jam.at = CFrame.Angles(wobble, 0, wobble) * jam.home
		end
	end
	cue(s, J.go, function()
		local at = middle(s)
		fx.pop(at, 6, WHITE, 0.16, true)
		crumbs(s, "glass", at, { T.colors.water[2], WHITE }, 14, { spread = 1 })
		crumbs(s, "drops", at, T.colors.jam, 14, { dir = UP, spread = 0.7 })
		throw(lid, UP * 46, 15, Vector3.xAxis)
		if lid then
			lid.settle = true
		end
		throw(find(s, "glassA"), rng:NextUnitVector() * 20 + UP * 10, 8)
		throw(find(s, "glassB"), rng:NextUnitVector() * 20 + UP * 10, 8)
	end)
	cue(s, J.plop, function()
		throw(jam, Vector3.zero, 0)
		if jam then
			jam.bounce = 0
		end
	end)
	s.ends = J.plop + 2.2
end
PLAY.jar = PLAY.jamjar

-- Everything without a joke of its own yet borrows one of these. Which one, and what falls out: Config Things.gags -------------------------

local GAG: { [string]: (s: Show) -> () } = {}

function GAG.burst(s)
	s.drive = function(t: number)
		if t < 0.1 then
			s.frame = s.cf * CFrame.new(0, -0.5 * out(t / 0.1), 0)
		end
	end
	cue(s, 0.1, function()
		apart(s, 24, 26)
	end)
	s.ends = 1.9
end

-- Up, a turn, a look, apart
function GAG.jump(s)
	s.drive = function(t: number)
		if t < 0.12 then
			s.frame = s.cf * CFrame.new(0, -0.6 * out(t / 0.12), 0)
		elseif t < 0.75 then
			local k = between(t, 0.12, 0.6)
			s.frame = s.cf * CFrame.new(0, 11 * out(k), 0) * CFrame.Angles(0, out(k) * TAU, 0)
		end
	end
	cue(s, 0.75, function()
		apart(s, 22, 14)
	end)
	s.ends = 2.3
end

-- A clean backward somersault, lands on its feet, takes a bow, and only then falls to bits
function GAG.flip(s)
	s.drive = function(t: number)
		local k = between(t, 0.14, 0.8)
		if t < 0.14 then
			s.frame = s.cf * CFrame.new(0, -0.8 * out(t / 0.14), 0)
		elseif k < 1 then
			local mid = ToyModel.Kinds[s.kind].center.Y
			s.frame = s.cf * CFrame.new(0, math.sin(k * math.pi) * 14 + mid, 0) * CFrame.Angles(k * TAU, 0, 0) * CFrame.new(0, -mid, 0)
		else
			s.frame = s.cf * CFrame.Angles(-0.7 * math.sin(between(t, 0.95, 1.35) * math.pi), 0, 0)
		end
	end
	cue(s, 1.45, function()
		apart(s, 16, 16)
	end)
	s.ends = 2.9
end

-- One after the other along the row, each knocking the next; the last one late
function GAG.topple(s)
	local row = table.clone(s.set.actors)
	table.sort(row, function(a: Actor, b: Actor)
		return a.home.Position.X < b.home.Position.X
	end)
	for i, a in row do
		cue(s, 0.12 + i * 0.1 + (if i == #row then 0.45 else 0), function()
			throw(a, s.cf.RightVector * 15 + UP * 6, 6, s.cf.LookVector)
			fx.emit("puff", spot(a).Position, nil, DUST, 2, s.mine)
		end)
	end
	s.ends = 1.2 + #row * 0.1 + 0.9
end

-- Round and round, faster than it was ever meant to, until it takes off
function GAG.spin(s)
	local yaw = 0
	s.drive = function(t: number, dt: number)
		yaw += into(t / 1.1) * 46 * dt
		s.frame = s.cf
			* CFrame.new(0, into(between(t, 0.6, 1.2)) * 9, 0)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(math.sin(t * 8) * 0.14 * between(t, 0, 1), 0, 0)
	end
	cue(s, 1.2, function()
		apart(s, 30, 10)
	end)
	s.ends = 2.7
end

-- Pings round the room off every wall it meets
function GAG.ping(s)
	for _, a in s.set.actors do
		throw(a, flat(s.push) * rng:NextNumber(52, 62) + UP * 30, 12)
		a.bounce = 0.9
	end
	s.ends = 3
end

-- Up it goes, opens, and rocks down like a leaf
function GAG.float(s)
	for i, a in s.set.actors do
		cue(s, (i - 1) * 0.09, function()
			throw(a, UP * rng:NextNumber(38, 52) + rng:NextUnitVector() * 13, 2.4, UP)
			a.gravity, a.drag, a.flutter = 20, 1.7, 9
		end)
	end
	s.ends = 3.1
end

-- Shaken, and somebody opened it: round and round on its own jet
function GAG.fizz(s)
	local yaw = 0
	s.drive = function(t: number, dt: number)
		if t < 0.35 then
			s.frame = s.cf * CFrame.Angles(math.sin(t * 60) * 0.2, 0, math.cos(t * 52) * 0.2)
		elseif t < 1.5 then
			yaw += 17 * dt
			local r = between(t, 0.35, 0.8) * 5
			s.frame = s.cf * CFrame.new(math.cos(yaw) * r, math.abs(math.sin(t * 9)) * 4, math.sin(yaw) * r) * CFrame.Angles(0, -yaw, 1)
			if every(s, "jet", 0.05, dt) then
				crumbs(s, "drops", s.frame.Position + UP * 2, T.colors.water, 2, { dir = s.frame.UpVector, spread = 0.15, speed = 1.2 })
			end
		end
	end
	cue(s, 1.5, function()
		apart(s, 12, 12)
	end)
	s.ends = 2.6
end

-- Plain bursts for what has no pieces on this device: still its own bits, still a pop ----------------------------------------------------------

local function bits(kind: string, at: Vector3, push: Vector3, team: number, share: number, mine: boolean)
	local G = T.gags[kind] or T.gags.other
	local colors = if G.colors == "team"
		then { fx.teamColor(team), Fx.Colors.brass, Fx.Colors.cream }
		else T.colors[G.colors] or T.colors.china
	fx.chips(G.style, at, colors, G.count * share, { dir = (UP + push * 0.5).Unit, spread = 0.7, important = mine })
end

-- Hooks --------------------------------------------------------------------------------------------------------------------------------------------

local function blow(cf: CFrame, by: number?, how: string?): Vector3
	local plane, speed = nil :: CFrame?, 0
	if by then
		plane, speed = fx.plane(by)
	end
	if how == "splash" then
		return UP * 0.6
	end
	if not plane then
		return Vector3.zero
	end
	if how == "ram" then
		return plane.LookVector * math.clamp(speed / 40, 0.5, 2) -- it goes where you were going
	end
	local way = cf.Position - plane.Position
	return if way.Magnitude > 1 then way.Unit * 0.7 else plane.LookVector * 0.7
end

-- Furniture (attribute Smash = the target's id) has no model of Things': where it stands and how tall it is, from its own parts
local stood: { [string]: { foot: Vector3, height: number } } = {}
local function furniture(id: string): { foot: Vector3, height: number }?
	local house = fx.house()
	if stood[id] or not house then
		return stood[id]
	end
	local corners: { Vector3 } = {}
	for _, group in house:GetDescendants() do
		if group:GetAttribute("Smash") == id then
			for _, d in group:GetDescendants() do
				if d:IsA("BasePart") then
					local cf, h = d.CFrame, d.Size / 2
					local x, y, z = cf.XVector * h.X, cf.YVector * h.Y, cf.ZVector * h.Z
					local reach = v3(
						math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
						math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
						math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
					)
					table.insert(corners, cf.Position - reach)
					table.insert(corners, cf.Position + reach)
				end
			end
		end
	end
	if #corners == 0 then
		return nil
	end
	local lo, hi = corners[1], corners[1]
	for _, p in corners do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	stood[id] = { foot = v3((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2), height = hi.Y - lo.Y }
	return stood[id]
end

-- `cf`: the middle of the thing, turned as it stood
function Reactions.down(n: number, target: Types.Target?, cf: CFrame, by: number?, how: string?)
	local known: Types.Target? = target or TargetRules.byNumber[n]
	if not ready or not known then
		return
	elseif known.group == "base" then
		Reactions.knockOut(n - TargetRules.BASE)
		return
	end
	local kind = known.kind
	local seat = if known.group == "smash" then furniture(known.id) else nil
	if kind == "lamp" and seat and seat.height > 40 then
		kind = "floorlamp"
	end
	local home = state and state:GetAttribute("RedHome")
	local team = if known.group == "smash" then 0 else TargetRules.team(known, if type(home) == "string" then home else "")
	local size = scaleOf(kind)
	local job = known.group == "job"
	local body = fx.model(n)
	if job and body then
		-- the server gives it to a side; the model that stands there knows which
		local side, big, what = body:GetAttribute("Team"), body:GetAttribute("Scale"), body:GetAttribute("Kind")
		team = if type(side) == "number" then side else team
		size = if type(big) == "number" then big else size
		kind = if type(what) == "string" and modelOf(what) then what else kind -- one of the boats is a duck
	elseif n == TargetRules.BOAT + Missions.JobRules.boats then
		kind = "duck"
	end
	local own = by ~= nil and by == fx.me()
	local push = blow(cf, by, how)
	local model = modelOf(kind)
	local at, stands = cf.Position, cf
	if model then
		local info = ToyModel.Kinds[model]
		local root = body and body.PrimaryPart
		if body and root and body.Parent then
			stands = root.CFrame -- exactly where it stood
		elseif seat then
			local whole = T.partly[kind]
			if whole then
				stands = cf.Rotation + v3(seat.foot.X, 0, seat.foot.Z) -- only its head breaks: the rest stands on the floor
			else
				size *= math.clamp(seat.height / info.size.Y, 0.6, 1.5)
				stands = cf.Rotation + seat.foot
			end
		else
			stands = cf * CFrame.new(-info.center * size)
		end
		at = (stands * CFrame.new(info.center * size)).Position
	end
	-- the answer to your shot comes in this frame; the joke may take its time
	fx.pop(at, math.clamp(known.radius * 0.7, 3, 9), if own then WHITE else Fx.Colors.cream, 0.13, own)
	fx.emit("spark", at, nil, Fx.Colors.cream, 7, own)
	local show = begin(kind, stands, team, size, { mine = own, push = push, always = job and kind ~= "boat" and kind ~= "duck" })
	if not show then
		bits(kind, at, push, team, 1, own)
		return
	end
	local partly = T.partly[kind]
	if partly then
		for _, a in show.set.actors do
			if not table.find(partly, a.name) then
				hide(a)
			end
		end
	end
	local play = if model then PLAY[if model == "floorlamp" then "lamp" else model] else nil
	if play then
		play(show)
	else
		local gag = T.gags[kind] or T.gags.other
		GAG[gag.play](show)
		cue(show, gag.at, function()
			bits(kind, middle(show), push, team, 1, own)
		end)
	end
end

local pillows = 0
local lastHit: { [number]: number } = {}

function Reactions.hit(n: number, position: Vector3, damage: number, own: boolean?)
	local target = TargetRules.byNumber[n]
	if not ready or not target then
		return
	end
	local big = damage >= T.hit.big
	if not big and clock - (lastHit[n] or -1) < T.hit.gap then
		return -- a stream of pellets is one spray, not a fog
	end
	lastHit[n] = clock
	local soft = target.group == "base" and pillows == n - TargetRules.BASE
	local home = state and state:GetAttribute("RedHome")
	local team = TargetRules.team(target, if type(home) == "string" then home else "")
	local back = fx.eye() - position
	back = if back.Magnitude > 1 then back.Unit else UP
	if soft then
		-- pillows: a dull puff and feathers, so nobody wonders why the bar moves slowly
		fx.emit("puff", position, back, WHITE, if big then 8 else 3)
		fx.chips(
			"feathers",
			position,
			T.colors.feathers,
			if big then T.hit.bigFeathers else 1,
			{ dir = (back + UP).Unit, spread = 0.6, speed = 0.7 }
		)
	else
		fx.emit("spark", position, back, Fx.Colors.cream, 3)
		if big or not own then -- yours has thrown its chip already
			bits(target.kind, position, back, team, if big then 0.8 else 0.08, false)
		end
	end
	if big then
		-- a missile: a ring of stars, as in a comic
		fx.pop(position, T.hit.pop, if soft then WHITE else Fx.Colors.gold, 0.18, true)
		if not soft then
			fx.chips("stars", position, { Fx.Colors.gold, WHITE }, T.hit.stars, { dir = back, spread = 0.8, speed = 0.8 })
		end
	end
end

-- How a fort gives under a blow comes from Payoffs; a knock-out puts an end to it
local letGo: (() -> ())? = nil

local function fort(team: number): CFrame
	local at = TargetRules.spot(team)
	return at.cf * CFrame.new(0, -at.half.Y, 0) -- models stand on their underside
end

-- Something goes at 75, 50 and 25 percent. The tin never runs out of biscuits.
function Reactions.stage(team: number, stage: number)
	local S = T.stage[stage]
	if not ready or not S or (team ~= 1 and team ~= 2) then
		return
	end
	local base = fort(team)
	local scale = Missions.Base.scale
	local function at(p: Vector3): Vector3
		return (base * CFrame.new(p * scale)).Position
	end
	for i, corner in S.crash do
		local p = at(corner)
		fx.pop(p, S.pop, Fx.Colors.cream, 0.18, true)
		fx.emit("puff", p, nil, DUST, 8, true)
		fx.chips(
			"bricks",
			p,
			{ fx.teamColor(team), T.colors.wood[1], Fx.Colors.cream },
			S.bricks,
			{ dir = UP, spread = 0.7, area = v3(5, 3, 5), important = i == 1 }
		)
	end
	fx.chips("biscuits", at(v3(0, 24, 4)), T.colors.biscuits, S.biscuits, { dir = UP, spread = 0.3, important = true })
	if near(base.Position, T.shakeRange) then
		fx.kick(S.kick)
	end
end

local function pillowsUp(team: number)
	local base = fort(team)
	local half = TargetRules.spot(team).half
	for i = 1, 6 do
		local a = i / 6 * TAU
		local side = v3(math.cos(a) * half.X, 3, math.sin(a) * half.Z)
		local p = (base * CFrame.new(side)).Position
		fx.pop(p, 5, WHITE, 0.25, i <= 2)
		fx.chips(
			"feathers",
			p,
			T.colors.feathers,
			4,
			{ dir = (UP + (p - base.Position).Unit * 0.6).Unit, spread = 0.5, important = i <= 2 }
		)
	end
	fx.emit("puff", base.Position + UP * 4, nil, WHITE, 12, true)
end

-- The knock-out -------------------------------------------------------------------------------------------------------------------------------------
-- 0.0 it shudders and everybody inside looks up     0.55 the whole fort hops and hangs in the air
-- 0.95 BOOM, from the top down                      1.1 to 4.2 far too much breakfast, or far too many feathers
-- 3.6 the lid comes down last and rings itself quiet

local koRain: { left: number, owed: number, at: Vector3, room: string }? = nil
local koAgain = 0

local function guest(kind: string, cf: CFrame, vel: Vector3)
	local s = begin(kind, cf, 0, 1, { always = true })
	if not s then
		return
	end
	-- the whole thing sails out, turning, and goes to pieces where it lands
	local pos, turn, axis = cf.Position, cf.Rotation, rng:NextUnitVector()
	local done = false
	s.drive = function(t: number, dt: number)
		if done then
			return
		end
		vel -= UP * T.gravity * 0.75 * dt
		local step = vel * dt
		local hit, _normal = fx.wall(pos, step)
		pos = hit or pos + step
		turn = CFrame.fromAxisAngle(axis, 6 * dt) * turn
		s.frame = turn + pos
		if hit or pos.Y < 3 or t > 2.6 then
			done = true
			s.ends = t + 1.3
			fx.pop(pos, 5, Fx.Colors.cream, 0.15, true)
			bits(kind, pos + UP * 2, Vector3.zero, 0, 0.7, true)
			apart(s, 20, 20)
		end
	end
	s.ends = 4
end

function Reactions.knockOut(team: number)
	if not ready or (team ~= 1 and team ~= 2) or clock < koAgain then
		return
	end
	koAgain = clock + 8 -- the event and Things may both tell us
	if letGo then
		letGo()
	end
	local K = Fx.Ko
	local base = fort(team)
	local room = TargetRules.spot(team).room
	local feast = K.rooms[room] or K.rooms.Kitchen
	local scale = Missions.Base.scale
	local top = (base * CFrame.new(v3(0, 21, 4) * scale)).Position
	local close = near(base.Position, T.shakeRange)
	-- the stage belongs to the fort: other jokes end now
	for _, s in shows do
		s.ends = math.min(s.ends, s.t + 0.2)
	end
	local s = begin("base", base, team, scale, { always = true, mine = true })
	if close then
		fx.kick(K.shudder)
	end
	local function boom()
		fx.pop(top, K.pop, Fx.Colors.cream, 0.32, true)
		fx.pop(top, K.pop * 0.55, WHITE, 0.2, true)
		fx.emit("puff", top, nil, DUST, 16, true)
		fx.emit("glitter", top, UP, Fx.Colors.gold, 24, true)
		fx.chips(
			"bricks",
			top - UP * 8,
			{ fx.teamColor(team), T.colors.wood[1], Fx.Colors.cream },
			K.bricks,
			{ area = v3(20, 12, 16), speed = 1.2, important = true }
		)
		local far = (base.Position - fx.eye()).Magnitude
		if far < T.shakeRange then
			fx.kick(1 - far / T.shakeRange * 0.6)
			fx.punch(K.punch, K.punchTime)
		end
		koRain = { left = K.rain, owed = 0, at = base.Position, room = room }
		for i = 1, fx.pick(K.guests) do
			local a = i / fx.pick(K.guests) * TAU + 0.6
			local aside = v3(math.cos(a), 0, math.sin(a))
			local kind = feast.guests[(i - 1) % #feast.guests + 1]
			guest(kind, CFrame.new(top + aside * 3), aside * rng:NextNumber(20, 30) + UP * rng:NextNumber(48, 66))
		end
	end
	if not s then
		boom()
		return
	end
	s.ends = K.length
	s.drive = function(t: number, dt: number)
		if t < K.hop then
			local k = between(t, 0, K.hop)
			s.frame = base
				* CFrame.new(math.sin(t * 50) * 0.35 * k, 0, math.cos(t * 43) * 0.35 * k)
				* CFrame.Angles(0, 0, math.sin(t * 37) * 0.025 * k)
		elseif t < K.boom then
			-- up, all together, and hang there: this is the pause
			local k = between(t, K.hop, K.boom)
			s.frame = base * CFrame.new(0, K.high * out(math.min(1, k * 1.6)), 0)
			for i, a in s.set.actors do
				if a.mode == "with" then
					local away = v3(a.home.Position.X, 0, a.home.Position.Z) * 0.22 * out(k)
					a.at = CFrame.new(away + UP * math.sin(i * 2.4) * 1.4 * out(k))
						* a.home
						* CFrame.Angles(math.sin(i) * 0.25 * k, 0, math.cos(i) * 0.25 * k)
				end
			end
		end
		if t > K.boom + 0.1 and t < K.boom + K.fountain and every(s, "fountain", K.gap, dt) then
			local from = (base * CFrame.new(rng:NextNumber(-5, 5), 14 * scale, 4 * scale + rng:NextNumber(-4, 4))).Position
			local what = feast.fountain[rng:NextInteger(1, #feast.fountain)]
			fx.chips(
				what,
				from,
				T.colors[Fx.Ko.paint[what] or what] or T.colors.china,
				feast.gush,
				{ dir = UP, spread = feast.spread, speed = feast.speed, life = feast.life, important = true }
			)
		end
	end
	local order = table.clone(s.set.actors)
	table.sort(order, function(a: Actor, b: Actor)
		return a.home.Position.Y > b.home.Position.Y
	end)
	cue(s, K.boom, boom)
	for i, a in order do
		cue(s, K.boom + (i - 1) * K.each, function()
			local away = flat(spot(a).Position - top)
			if a.name == "lid" then
				-- straight up out of sight, back when the room has gone quiet
				throw(a, UP * K.lid, 9, Vector3.xAxis)
				a.settle, a.bounce = true, 0.25
			elseif a.name == "flag" then
				throw(a, UP * K.lid * 0.8 + away * 6, 5)
			else
				throw(a, away * rng:NextNumber(16, 34) + UP * rng:NextNumber(18, 46), 6)
			end
			a.ends = K.length + 0.2 - i * 0.05
		end)
	end
end

local function stepRain(dt: number)
	local r = koRain
	if not r then
		return
	end
	r.left -= dt
	if r.left <= 0 then
		koRain = nil
		return
	end
	local K = Fx.Ko
	local feast = K.rooms[r.room] or K.rooms.Kitchen
	r.owed += dt * fx.pick(K.rainRate)
	local eye = fx.eye()
	local view = fx.view()
	local ahead = v3(view.LookVector.X, 0, view.LookVector.Z)
	ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Vector3.zAxis
	-- it rains on you if you are in that room, else over there
	local over = if near(r.at, K.rainRange) then eye + ahead * K.rainAhead else r.at
	while r.owed >= 1 do
		r.owed -= 1
		local at = over + v3(rng:NextNumber(-1, 1) * K.rainWide, rng:NextNumber(20, 34), rng:NextNumber(-1, 1) * K.rainWide)
		local what = feast.rain[rng:NextInteger(1, #feast.rain)]
		fx.chips(
			what,
			at,
			T.colors[K.paint[what] or what] or T.colors.china,
			1,
			{ dir = -UP, spread = 0.3, speed = 0.3, life = 2.6, important = true }
		)
	end
end

-- Running -------------------------------------------------------------------------------------------------------------------------------------------

local function stepActor(s: Show, a: Actor, dt: number)
	a.age += dt
	if s.t >= a.ends then
		fx.emit("puff", spot(a).Position, nil, Fx.Colors.cream, 2)
		hide(a)
	elseif a.mode == "with" then
		place(a, s.frame * a.at)
	elseif a.mode == "coin" then
		-- a dropped coin: the flatter it lies, the faster it rings; then, suddenly, silence
		local k = math.clamp(a.age / T.coin, 0, 1)
		local tilt = T.tilt * (1 - k) ^ 0.7
		a.spin += dt * (7 + 30 * k * k)
		local around = CFrame.Angles(0, a.spin, 0)
		local lift = a.tall + math.sin(tilt) * a.wide * 0.8
		place(
			a,
			CFrame.new(a.pos + UP * lift)
				* (if k < 1 then around * CFrame.Angles(tilt, 0, 0) * around:Inverse() else CFrame.identity)
				* a.turn
		)
	elseif a.mode == "fly" then
		a.vel = a.vel * math.max(0, 1 - a.drag * dt) - UP * a.gravity * dt
		local move = a.vel
		if a.flutter > 0 then
			move += v3(math.cos(a.age * 4 + a.spin), 0, math.sin(a.age * 3.1 + a.spin)) * a.flutter
		end
		local step = move * dt
		local hit, normal = fx.wall(a.pos, step)
		local floor = 0
		if not fx.pick(T.walls) then
			-- no rays on weak phones: the table is a round one
			local off = a.pos - s.cf.Position
			floor = if v3(off.X, 0, off.Z).Magnitude < T.table and a.pos.Y > s.cf.Position.Y - 1 then s.cf.Position.Y else 0
		end
		if hit and normal then
			a.pos = hit + normal * a.tall
		elseif a.pos.Y + step.Y < floor + a.tall then
			a.pos = v3(a.pos.X + step.X, floor + a.tall, a.pos.Z + step.Z)
			normal = UP
		else
			a.pos += step
		end
		if normal then
			local speed = a.vel:Dot(normal)
			if speed < 0 then
				a.vel = (a.vel - normal * speed) * T.slide - normal * speed * a.bounce
			end
			a.hits += 1
			if a.hits <= 2 and speed < -12 then
				fx.emit("puff", a.pos, normal, DUST, 2)
			end
			if normal.Y > 0.6 then
				if a.settle and a.vel.Y < 14 then
					a.mode, a.age, a.pos, a.turn = "coin", 0, a.pos - UP * a.tall, CFrame.identity
					place(a, CFrame.new(a.pos + UP * a.tall))
					return
				elseif a.vel.Magnitude < 6 then
					a.vel, a.spin, a.flutter, a.gravity = Vector3.zero, 0, 0, 0 -- lies where it lies
				end
			end
			a.spin *= 0.75
		end
		a.turn = CFrame.fromAxisAngle(a.axis, a.spin * dt) * a.turn
		place(a, a.turn + a.pos)
	end
end

local function finish(i: number)
	local s = shows[i]
	for _, a in s.set.actors do
		hide(a)
	end
	s.set.busy = false
	shows[i] = shows[#shows]
	shows[#shows] = nil
end

-- Builds pieces ahead of need, one toy at a time, while nothing is breaking
local function prebuild(dt: number)
	waiting -= dt
	if waiting > 0 or #wanted == 0 or #shows > 0 then
		return
	end
	waiting = T.prebuild
	local w = table.remove(wanted, 1) :: { kind: string, team: number, scale: number }
	if #sets < T.sets then
		for _, set in sets do
			if set.key == keyOf(w.kind, w.team, w.scale) then
				return
			end
		end
		buildSet(w.kind, w.team, w.scale)
	end
end

function Reactions.step(dt: number)
	clock += dt
	for i = #shows, 1, -1 do
		local s = shows[i]
		s.t += dt
		for k = 1, #s.cues do
			local c = s.cues[k]
			if c.at <= s.t then
				c.at = math.huge
				c.run()
			end
		end
		if s.drive then
			s.drive(s.t, dt)
		end
		for j, a in s.set.actors do
			if a.mode ~= "gone" then
				if a.ends == math.huge and s.t >= s.ends - #s.set.actors * T.poofGap then
					a.ends = s.ends - (#s.set.actors - j) * T.poofGap
				end
				stepActor(s, a, dt)
			end
		end
		if s.t >= s.ends + 0.3 then
			finish(i)
		end
	end
	stepRain(dt)
	prebuild(dt)
end

-- Ten times a second: pillows are state, so late joiners see no puff but know about them
local known = false
function Reactions.read(match: Instance?)
	state = match
	local now = match and match:GetAttribute("Pillows")
	local team = if type(now) == "number" then now else 0
	if team ~= pillows then
		pillows = team
		if known and (team == 1 or team == 2) then
			pillowsUp(team)
		end
	end
	known = true
end

-- For Payoffs: the same stage, pieces and tricks. `fallen`: a fort is going to pieces, everything else waits
Reactions.Stage = {
	begin = begin,
	cue = cue,
	every = every,
	find = find,
	spot = spot,
	throw = throw,
	hide = hide,
	apart = apart,
	crumbs = crumbs,
	fort = fort,
	facing = facing,
	flat = flat,
	near = near,
	out = out,
	into = into,
	between = between,
	prop = function(kind: string, prop: Prop)
		props[kind] = prop
	end,
	fallen = function(): boolean
		return clock < koAgain
	end,
	onKnockOut = function(run: () -> ())
		letGo = run
	end,
}

function Reactions.count(): number
	return #shows
end

-- For tests and for renders: every piece now to be seen
function Reactions.pieces(): { Model }
	local out_: { Model } = {}
	for _, s in shows do
		for _, a in s.set.actors do
			if a.shown then
				table.insert(out_, a.model)
			end
		end
	end
	return out_
end

function Reactions.start(reach: Reach)
	fx = reach
	ready = true
	local asked: { [string]: boolean } = {}
	local function want(kind: string, team: number)
		local model = modelOf(kind)
		local key = `{kind}{team}`
		if model and not asked[key] then
			asked[key] = true
			table.insert(wanted, { kind = model, team = team, scale = scaleOf(kind) })
		end
	end
	Layout.onChange(function()
		for _, target in TargetRules.list do
			if target.group == "smash" then
				want(target.kind, 0)
			elseif target.group == "toy" then
				if Missions.Toys[target.kind].guard then
					want(target.kind, 1)
					want(target.kind, 2)
				else
					want(target.kind, 0)
				end
			elseif target.group == "base" then
				want("base", 1)
				want("base", 2)
			end
		end
	end)
end

return Reactions
