--!strict
-- How a team job ends: one joke each, played at the fort it happens to (docs/MISSIONS.md 6). Numbers: Config/Effects.Jobs.
-- Effects owns this, as it owns Reactions, whose stage and pieces it borrows; nobody else calls it.
--   Payoffs.start(reach)  .step(dt)
--   Payoffs.finish(kind, winner, owner, from, to)   winner 0 = time is up; owner: whose bomber or toaster it was
--   Payoffs.toast(owner, elapsed, last)  .splat(team)   slices of toast: in the air, and landing
--   Payoffs.clear()                                 the job is gone, with or without an end
--   Payoffs.stats()                                 for tests
--
-- A fort that GIVES is the real one that Things draws, not a copy: its welds are pushed down and let go again. While that
-- lasts this file owns them, and always hands them back as they were, also when the fort is knocked out underneath.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fx = require(Shared.Config.Effects)
local Layout = require(Shared.Layout)
local MeshKit = require(Shared.MeshKit)
local Missions = require(Shared.Config.Missions)
local Reactions = require(script.Parent.Reactions)
local TargetRules = require(Shared.TargetRules)
local ToyModel = require(Shared.ToyModel)

local J = Fx.Jobs
local T = Fx.Things
local S = Reactions.Stage
local v3 = Vector3.new
local TAU = math.pi * 2
local UP = Vector3.yAxis
local WHITE = Fx.Colors.white
local SCALE = Missions.Base.scale
local rng = Random.new()

local Payoffs = {}

local fx: Reactions.Reach
local ready = false
local clock = 0

-- Props --------------------------------------------------------------------------------------------------------------------------------

local rgb = Color3.fromRGB
local function eyes(l: MeshKit.List, y: number, z: number, gap: number, size: number)
	for _, side in { -1, 1 } do
		MeshKit.ball(l, "White", v3(size, size * 1.15, size * 0.5), CFrame.new(side * gap, y, z))
		MeshKit.ball(l, "Ink", v3(size * 0.5, size * 0.6, size * 0.3), CFrame.new(side * gap * 0.92, y - size * 0.1, z - size * 0.2))
	end
end
S.prop("hugeMarble", { -- one stud across per unit: built at scale = its width
	center = Vector3.zero,
	radius = 0.5,
	finishes = {
		Glass = { color = rgb(120, 212, 246), reflect = 0.18, clear = 0.45 },
		A = { color = rgb(255, 132, 36) },
		B = { color = rgb(255, 208, 56) },
		C = { color = rgb(138, 84, 214) },
		White = { color = rgb(255, 255, 255) },
		Ink = { color = rgb(38, 32, 40) },
	},
	build = function(l)
		MeshKit.ball(l, "A", v3(0.3, 0.86, 0.6), CFrame.Angles(0.3, 0.5, 0.5))
		MeshKit.ball(l, "B", v3(0.6, 0.84, 0.28), CFrame.Angles(0.2, 1, -0.6))
		MeshKit.ball(l, "C", v3(0.28, 0.84, 0.52), CFrame.Angles(1.1, 0.2, 0.9))
		MeshKit.ball(l, "Glass", Vector3.one, CFrame.identity)
		eyes(l, 0.14, -0.47, 0.15, 0.24)
	end,
})
S.prop("looseBrick", {
	center = Vector3.zero,
	radius = 2,
	finishes = {
		Brick = { color = rgb(222, 86, 70), reflect = 0.08 },
		Edge = { color = rgb(255, 214, 150) },
		White = { color = rgb(255, 255, 255) },
		Ink = { color = rgb(38, 32, 40) },
	},
	build = function(l)
		MeshKit.block(l, "Brick", v3(5.4, 3.2, 3.4), CFrame.identity)
		MeshKit.block(l, "Edge", v3(5.6, 0.4, 3.6), CFrame.new(0, -1.5, 0))
		eyes(l, 0.3, -1.75, 0.95, 1.3)
	end,
})

S.prop("butterPat", {
	center = Vector3.zero,
	radius = 5,
	finishes = {
		Butter = { color = rgb(255, 222, 84), reflect = 0.12 },
		Paper = { color = rgb(255, 250, 232) },
		White = { color = rgb(255, 255, 255) },
		Ink = { color = rgb(38, 32, 40) },
	},
	build = function(l)
		MeshKit.block(l, "Butter", v3(11, 5, 7.6), CFrame.identity)
		MeshKit.block(l, "Paper", v3(11.4, 1.6, 8), CFrame.new(0, -1.8, 0)) -- still in half its wrapper
		eyes(l, 0.7, -3.9, 1.7, 2)
	end,
})

-- The fort gives -----------------------------------------------------------------------------------------------------------------------

type Weld = { joint: JointInstance, rest: CFrame }
type Give = {
	model: Model,
	root: BasePart,
	rest: CFrame,
	stage: any,
	welds: { Weld },
	kind: string,
	t: number,
	left: number,
	side: number,
	half: number,
}
local gives: { [number]: Give } = {}

local function readWelds(g: Give)
	table.clear(g.welds)
	g.stage = g.model:GetAttribute("Stage")
	for _, joint in g.root:GetChildren() do
		if joint:IsA("JointInstance") then
			table.insert(g.welds, { joint = joint, rest = joint.C0 })
		end
	end
end

local function straighten(team: number)
	local g = gives[team]
	if not g then
		return
	end
	gives[team] = nil
	if g.model:GetAttribute("Stage") == g.stage then -- a new stage has set them all by itself
		for _, w in g.welds do
			w.joint.C0 = w.rest
		end
	end
	g.root.CFrame = g.rest
end

local function give(team: number, kind: string)
	local model = fx.model(TargetRules.BASE + team)
	local root = model and model.PrimaryPart
	if not model or not root or not model.Parent then
		return
	end
	straighten(team) -- so what is read below is the fort at rest
	local g: Give = {
		model = model,
		root = root,
		rest = root.CFrame,
		stage = nil,
		welds = {},
		kind = kind,
		t = 0,
		left = 0,
		side = if rng:NextNumber() < 0.5 then -1 else 1,
		half = ToyModel.Kinds.base.size.X * SCALE / 2,
	}
	if fx.level() ~= "Low" then
		readWelds(g)
	end
	gives[team] = g
end

local function stepGive(team: number, g: Give, dt: number)
	local G = J.give[g.kind]
	g.t += dt
	if g.model.Parent == nil or g.model.PrimaryPart ~= g.root or g.t >= G.quick + G.hold + G.back then
		straighten(team)
		return
	end
	g.left -= dt
	if g.left > 0 then
		return
	end
	g.left = 1 / fx.pick(J.fps) - 1e-3
	local k
	if g.t < G.quick then
		k = S.out(g.t / G.quick)
	elseif g.t < G.quick + G.hold then
		k = 1 + math.sin((g.t - G.quick) * 30) * 0.03
	else
		local since = (g.t - G.quick - G.hold) / G.back
		k = math.exp(-since * 5) * math.cos(since * G.back * G.rate) * (1 - since) -- boing
	end
	if #g.welds == 0 then
		-- weak phones: the whole thing dips and tips, one write
		g.root.CFrame = g.rest * CFrame.new(0, -k * G.down * 5, 0) * CFrame.Angles(0, 0, k * G.lean * 0.4 * g.side)
		return
	end
	if g.model:GetAttribute("Stage") ~= g.stage then
		readWelds(g)
	end
	for _, w in g.welds do
		local p = w.rest.Position
		local sink = G.down + G.lean * g.side * p.X / g.half
		w.joint.C0 = CFrame.new(0, -math.max(p.Y, 0) * sink * k, 0) * w.rest
	end
end

-- Cues of a payoff do not hang on its props: with no pieces to spare the fort still gets its blow
local later: { { at: number, run: () -> () } } = {}
local function after(seconds: number, run: () -> ())
	table.insert(later, { at = clock + seconds, run = run })
end

-- Tricks -------------------------------------------------------------------------------------------------------------------------------------

local function lidOf(base: CFrame): Vector3 -- the top of the tin
	return (base * CFrame.new(v3(0, 25, 4) * SCALE)).Position
end

local function bang(team: number, at: Vector3, bricks: number, dust: number)
	fx.pop(at, T.hit.pop, Fx.Colors.cream, 0.18, true)
	fx.emit("puff", at, nil, T.dust, dust, true)
	fx.chips(
		"bricks",
		at,
		{ fx.teamColor(team), T.colors.wood[1], Fx.Colors.cream },
		bricks,
		{ dir = UP, spread = 0.75, area = v3(16, 3, 12), important = true }
	)
	if S.near(at, T.shakeRange) then
		fx.kick(J.kick)
	end
end

local function cheer(at: Vector3, count: number)
	fx.chips("stars", at, { Fx.Colors.gold, WHITE }, count, { dir = UP, spread = 0.7, important = true })
	fx.emit("glitter", at, UP, Fx.Colors.gold, count, true)
end

local ALWAYS: { always: boolean?, mine: boolean?, push: Vector3? } = { always = true, mine = true }

-- `team`: whose fort it happens to. `base`: that fort, origin on its underside, -Z to the room
type Play = (winner: number, owner: number, from: Vector3?, team: number, base: CFrame) -> ()
local PLAY: { [string]: Play } = {}

-- The marble hangs under the bomber, sees what is below, looks at you. The fort is a pancake; then the pancake is a trampoline.
function PLAY.bomber(_, owner, from, team, base)
	local B, G = J.bomber, J.give.splat
	local top = lidOf(base)
	local start = from or top + UP * B.up
	local rest = top + UP * B.radius
	local hit = B.oh + B.fall
	local s = S.begin("hugeMarble", CFrame.new(start), 0, B.radius * 2, ALWAYS)
	if s then
		s.drive = function(t: number)
			local at
			if t < B.oh then
				at = start - UP * 2 * S.out(t / B.oh)
			elseif t < hit then
				local k = S.between(t, B.oh, hit)
				local way = start:Lerp(rest, k)
				at = v3(way.X, start.Y - 2 + (rest.Y - start.Y + 2) * k * k, way.Z)
			else
				at = rest - UP * (top.Y - base.Position.Y) * G.down * S.out((t - hit) / G.quick)
			end
			-- down at the fort, then a look at you
			s.frame = S.facing(at) * CFrame.Angles(if t < B.oh then -0.8 * math.sin(t / B.oh * math.pi) else 0, 0, 0)
		end
		S.cue(s, hit + G.quick + G.hold, function()
			-- and off over the edge, very pleased
			local a = s.set.actors[1]
			S.throw(a, base.LookVector * 27 + UP * 42, 5, base.RightVector)
			a.tall, a.bounce = B.radius, 0.6
		end)
		s.ends = B.ends
	end
	-- the bomber, so much lighter, shoots up
	local plane = S.begin("bomber", CFrame.lookAt(start + UP * 12, start + UP * 12 + S.flat(base.Position - start)), owner, 1, ALWAYS)
	if plane then
		S.hide(S.find(plane, "load"))
		plane.drive = function(t: number)
			local k = S.out(S.between(t, B.oh, B.oh + 0.5))
			plane.frame = plane.cf * CFrame.new(0, B.rise * k, 0) * CFrame.Angles(0.5 * k * (1 - k) * 4, 0, math.sin(t * 16) * 0.2 * k)
		end
		plane.ends = B.oh + 1.3
	end
	after(hit, function()
		give(team, "splat")
		bang(team, top, B.bricks, 14)
		cheer(top, 10)
	end)
	after(hit + G.quick + G.hold, function()
		fx.chips("biscuits", top, T.colors.biscuits, 12, { dir = UP, spread = 0.3, important = true })
	end)
end

-- One brick, in three small tugs. It hangs there and wonders. Tink. Nothing happens. Then everything does.
function PLAY.plan(_, _, _, team, base)
	local P = J.plan
	local wall = base * CFrame.new(v3(-7, 9, -13) * SCALE)
	local home = lidOf(S.fort(3 - team)) -- there they are, home with it
	cheer(home, 14)
	fx.chips("pages", home, { rgb(74, 128, 214), WHITE }, 8, { dir = UP, spread = 0.6, important = true })
	for i, t in P.tugs do
		after(t, function()
			give(team, "tug")
			fx.emit("puff", (wall * CFrame.new(0, 0, -1 - i)).Position, wall.LookVector, T.dust, 3, true)
		end)
	end
	local s = S.begin("looseBrick", wall, team, P.scale, ALWAYS)
	if s then
		s.drive = function(t: number)
			local far = 0
			for i, at in P.tugs do
				far += P.out * i / 6 * S.out(S.between(t, at, at + 0.09))
			end
			local hang = wall * CFrame.new(0, 0, -far)
			if t < P.look then
				s.frame = hang * CFrame.Angles(0, 0, math.sin(t * 50) * 0.05)
			else
				-- turns to you: "me?"
				local k = S.out(S.between(t, P.look, P.look + 0.2))
				s.frame = hang:Lerp(S.facing(hang.Position), k) * CFrame.Angles(0, 0, 0.3 * k)
			end
		end
		S.cue(s, P.drop, function()
			S.throw(s.set.actors[1], base.LookVector * 7, 4, base.RightVector)
		end)
		s.ends = P.ends
	end
	after(P.sag, function()
		give(team, "sag")
		bang(team, lidOf(base), P.bricks, 16)
		fx.chips("biscuits", lidOf(base), T.colors.biscuits, 10, { dir = UP, spread = 0.4, important = true })
	end)
end

-- He lands with jam on him, runs round the fort with the glue, faster and faster, and up it goes again. Then he takes a bow.
function PLAY.jar(_, _, from, team, base)
	local P = J.jar
	local top = lidOf(base)
	local start = if from and (from - top).Magnitude < 90 then from else top + UP * 24 + base.LookVector * 16
	local size = P.scale
	local round = v3(21, 0, 16) -- just outside the walls, in the fort's own directions
	local function track(a: number, high: number): CFrame
		local here = v3(math.sin(a) * round.X, 6 * size + high, -math.cos(a) * round.Z)
		local ahead = v3(math.sin(a + 0.1) * round.X, here.Y, -math.cos(a + 0.1) * round.Z)
		return base * CFrame.lookAt(here, ahead)
	end
	local s = S.begin("pilot", CFrame.new(start), 0, size, ALWAYS)
	local bowAt = P.land + P.run
	if s then
		local touch = track(0, 0)
		s.drive = function(t: number, dt: number)
			if t < P.land then
				local k = S.out(t / P.land)
				s.frame = S.facing(start:Lerp(touch.Position, k)) * CFrame.Angles(0, 0, math.sin(t * 9) * 0.3 * (1 - k))
			elseif t < bowAt then
				local k = S.between(t, P.land, bowAt)
				local a = k ^ 1.6 * P.laps * TAU
				s.frame = track(a, math.abs(math.sin(t * 17)) * 2.5) * CFrame.Angles(-0.35, 0, math.sin(t * 17) * 0.25)
				if S.every(s, "jam", 0.12, dt) then
					fx.chips("drops", s.frame.Position, T.colors.jam, 1, { dir = UP, spread = 0.6, speed = 0.4, important = true })
				end
			else
				-- hop, onto the lid; two bows
				local k = S.between(t, bowAt, bowAt + 0.3)
				local feet = top + UP * 6 * size
				local at = track(P.laps * TAU, 0).Position:Lerp(feet, k) + UP * math.sin(k * math.pi) * 9
				local bow = math.max(0, math.sin(S.between(t, bowAt + P.bow * 0.6, bowAt + P.bow * 0.6 + 1.2) * TAU * 1.5))
				s.frame = S.facing(at) * CFrame.new(0, -5 * size, 0) * CFrame.Angles(-bow * 0.8, 0, 0) * CFrame.new(0, 5 * size, 0)
			end
		end
		S.cue(s, P.land, function()
			local hanky = S.find(s, "hanky")
			S.throw(hanky, UP * 24 + base.RightVector * 12, 2, UP)
			if hanky then
				hanky.gravity, hanky.drag, hanky.flutter = 14, 1.6, 9
			end
		end)
		s.ends = P.ends
	end
	after(P.land, function()
		fx.chips("drops", (base * CFrame.new(0, 3, -round.Z)).Position, T.colors.jam, 9, { dir = UP, spread = 0.5, important = true })
	end)
	for i = 1, P.beats do
		-- where he has just been, something is glued on: tap
		local k = (i / (P.beats + 0.5)) ^ 0.7
		after(P.land + P.run * k, function()
			local a = k ^ 1.6 * P.laps * TAU
			local at = (base * CFrame.new(math.sin(a) * 12, 5 + i * 1.8, -math.cos(a) * 9)).Position
			give(team, "tug")
			fx.pop(at, 3.4, WHITE, 0.14, true)
			fx.chips("bricks", at, { fx.teamColor(team), Fx.Colors.cream }, 3, { dir = UP, spread = 0.6, important = true })
		end)
	end
	after(bowAt + 0.3, function()
		give(team, "proud")
		cheer(top, 18)
	end)
end

-- The pool spins itself out of the hall, turns up over the fort, and tips. It sits on the tin like a hat. Then the duck.
function PLAY.boats(_, _, from, team, base)
	local P = J.boats
	local top = lidOf(base)
	local hall = from or Layout.Jobs.pool
	local over = top + UP * P.high
	local s = S.begin("pool", CFrame.new(hall), 0, 1, ALWAYS)
	local side = base.RightVector * (if rng:NextNumber() < 0.5 then -1 else 1)
	if s then
		s.drive = function(t: number)
			if t < P.spin then
				local k = S.into(t / P.spin)
				s.frame = CFrame.new(hall + UP * 26 * k) * CFrame.Angles(0.2 * k, k * 12, 0)
			elseif t < P.arrive then
				s.frame = CFrame.new(0, -400, 0) -- between two rooms: it will not go through the door
			elseif t < P.hat then
				local sway = math.sin((t - P.arrive) * 15) * 0.1 * (1 - S.between(t, P.arrive, P.tip))
				local turn = S.into(S.between(t, P.tip, P.over)) * math.pi
				local fall = S.into(S.between(t, P.over, P.hat))
				s.frame = CFrame.new(over:Lerp(top + UP * 6, fall)) * CFrame.fromAxisAngle(base.LookVector, turn + sway)
			else
				local since = t - P.hat
				local slide = S.into(S.between(t, P.slide, P.ends))
				s.frame = CFrame.new(top + UP * 6 + side * slide * 30 - UP * slide * 14)
					* CFrame.fromAxisAngle(base.LookVector, math.pi + math.sin(since * 13) * 0.12 * math.exp(-since * 3))
			end
		end
		S.cue(s, P.over - 0.1, function()
			-- all of it at once, still round
			local water = S.find(s, "water")
			S.throw(water, UP * -30, 0)
			if water then
				water.bounce, water.gravity, water.turn = 0, 120, CFrame.identity
			end
		end)
		S.cue(s, P.over + P.splash, function()
			S.hide(S.find(s, "water"))
		end)
		s.ends = P.ends
	end
	after(P.spin, function()
		fx.emit("puff", hall + UP * 26, nil, WHITE, 14, true)
		fx.chips("drops", hall + UP * 20, T.colors.water, 12, { spread = 1, important = true })
	end)
	after(P.arrive, function()
		fx.emit("puff", over, nil, WHITE, 10, true)
	end)
	local steps = 8
	for i = 0, steps - 1 do
		after(P.over - 0.1 + i * P.pour / steps, function()
			fx.chips(
				"splash",
				over,
				T.colors.water,
				P.drops,
				{ dir = -UP, spread = 0.12, area = v3(34, 4, 28), life = 0.9, important = true }
			)
		end)
	end
	after(P.over + P.splash, function()
		for i = 0, 7 do -- a crown of water
			local a = i / 8 * TAU
			fx.chips("splash", top, T.colors.water, 3, { dir = v3(math.cos(a), 0.9, math.sin(a)).Unit, spread = 0.15, important = true })
		end
		give(team, "soak")
		bang(team, top, 8, 4)
		for _ = 1, 6 do -- puddles, where the fort's book ends
			local a = rng:NextNumber() * TAU
			fx.splat((base * CFrame.new(math.sin(a) * 20, 0.1, math.cos(a) * 14)).Position, UP, T.colors.water[1], rng:NextNumber(3, 6))
		end
	end)
	after(P.hat, function()
		fx.chips("drops", top, T.colors.water, 14, { dir = UP, spread = 0.9, important = true })
		local duck = S.begin("duck", CFrame.new(over + UP * 30), 0, 1.1, ALWAYS)
		if duck then
			local seat = top + UP * 6
			duck.drive = function(t: number)
				local k = S.between(t, 0, 0.55)
				local bounce = math.abs(math.sin((t - 0.55) * 8)) * 6 * math.exp(-(t - 0.55) * 3)
				local at = if t < 0.55 then (over + UP * 30):Lerp(seat, k * k) else seat + UP * bounce
				local slide = S.into(S.between(P.hat + t, P.slide, P.ends))
				duck.frame = S.facing(at + side * slide * 30 - UP * slide * 14)
			end
			duck.ends = P.ends - P.hat
		end
	end)
end

-- Eight slices were not enough: a whole pat of butter. It sits, it melts a little, it slides off the front.
function PLAY.toaster(_, _, _, team, base)
	local P = J.toaster
	local top = lidOf(base)
	local s = S.begin("butterPat", CFrame.new(top + UP * P.high), 0, 1, ALWAYS)
	if s then
		s.drive = function(t: number, dt: number)
			local at, tilt
			if t < P.fall then
				local k = t / P.fall
				at, tilt = top + UP * (2.5 + P.high * (1 - k * k)), k * TAU
			else
				local since = t - P.fall
				local k = S.into(S.between(t, P.fall + P.sit, P.fall + P.sit + P.slide))
				local dip = J.give.soak.down * 16 * math.exp(-since * 2) -- it goes down with the lid
				at = top + UP * (2.5 - dip - 13 * k * k) + base.LookVector * 15 * k
				tilt = -math.sin(since * 20) * 0.12 * math.exp(-since * 4) - k * 1.1
				if since > 0.3 and S.every(s, "melt", 0.14, dt) then
					fx.chips(
						"drops",
						at + base.LookVector * 5,
						T.colors.butter,
						1,
						{ dir = base.LookVector, spread = 0.4, speed = 0.3, important = true }
					)
				end
			end
			s.frame = CFrame.new(at) * base.Rotation * CFrame.Angles(tilt, 0, 0)
		end
		s.ends = P.ends
	end
	after(P.fall, function()
		give(team, "soak")
		bang(team, top, 6, 6)
		fx.chips("drops", top, T.colors.butter, 16, { dir = UP, spread = 0.9, important = true })
		fx.chips("biscuits", top, T.colors.crumbs, 14, { dir = UP, spread = 0.6, important = true })
	end)
	after(P.fall + P.sit + P.slide, function()
		fx.splat((base * CFrame.new(0, 0.1, -14)).Position, UP, T.colors.butter[1], 7)
	end)
end

-- Fireworks that can spell
function PLAY.train(_, _, _, team, base)
	local P = J.train
	local middle = lidOf(base) + UP * P.up
	local face = S.facing(middle)
	local dots: { Vector3 } = {}
	for i, letter in P.word do
		for k = 1, #letter do
			if string.sub(letter, k, k) == "1" then
				local x = (i - 1) * 4 + (k - 1) % 3 - (#P.word * 4 - 2) / 2
				local y = 2 - (k - 1) // 3
				-- the face looks along -Z at you, so its right hand is your left
				table.insert(dots, (face * CFrame.new(-x * P.dot, y * P.dot, 0)).Position)
			end
		end
	end
	local whole = P.write + P.hold
	for i, at in dots do
		local t = i / #dots * P.write
		local color = Fx.BlastColors[i % #Fx.BlastColors + 1]
		after(t, function()
			-- every dot goes out together, whenever it was written: chips live 0.75 to 1.15 of what they are given
			fx.chips("dots", at, { color }, 1, { life = (whole - t) / 0.95, important = true })
			if i % 6 == 0 then
				fx.pop(at, 3, WHITE, 0.1)
			end
		end)
		if i % 2 == 0 then
			after(whole, function()
				fx.chips("sparks", at, { color }, 1, { dir = -UP, spread = 0.5, important = true })
			end)
		end
	end
	after(0.05, function()
		give(team, "splat")
		bang(team, lidOf(base), 16, 12)
	end)
end

-- Toast on its way ------------------------------------------------------------------------------------------------------------------------------

local flown: { [number]: boolean } = {} -- which slices of this toaster have been sent off
local toasts: { Reactions.Show } = {}

-- It sticks to the tin, butter side in, of course. Then the butter lets go, then the toast.
local function splat(team: number)
	local P = J.slice
	local base = S.fort(team)
	local a = rng:NextNumber(-0.9, 0.9)
	local out = v3(math.sin(a), 0, -math.cos(a))
	local mark = base * CFrame.new((v3(0, rng:NextNumber(9, 16), 4) + out * 10) * SCALE)
	local dir = base:VectorToWorldSpace(out)
	fx.pop(mark.Position, 5, Fx.Colors.cream, 0.14, true)
	fx.chips("biscuits", mark.Position, T.colors.crumbs, P.crumbs, { dir = (dir + UP).Unit, spread = 0.6, important = true })
	fx.chips("drops", mark.Position, T.colors.butter, 5, { dir = (dir + UP * 0.5).Unit, spread = 0.6, speed = 0.7, important = true })
	fx.splat((base * CFrame.new(out * 16 + UP * 0.1)).Position, UP, T.colors.butter[1], P.butter)
	give(team, "nod")
	local s = S.begin("slice", mark, 0, P.scale, { always = false, mine = true })
	if s then
		-- upright, its back to the room
		local stuck = CFrame.lookAt(mark.Position, mark.Position + UP, dir)
		s.drive = function(t: number)
			s.frame = stuck
				* CFrame.new(0, 0, S.into(S.between(t, 0.2, P.stick)) * 3)
				* CFrame.Angles(0, math.sin(t * 40) * 0.2 * math.exp(-t * 9), 0)
		end
		S.cue(s, P.stick * 0.6, function()
			S.throw(S.find(s, "butter"), dir * 5, 3)
		end)
		S.cue(s, P.stick, function()
			S.throw(S.find(s, "bread"), dir * 9 + UP * 5, 5)
		end)
		s.ends = P.stick + 1.1
	end
end

-- Called often while a toaster is at work. Slices follow the server's clock, so whoever joins late sees them where they are.
-- `last`: seconds after the start at which the job ends; a slice that would land later never jumped out
function Payoffs.toast(owner: number, elapsed: number, last: number)
	if not ready or (owner ~= 1 and owner ~= 2) or S.fallen() then
		return
	end
	local P, R = J.slice, Missions.JobRules
	local home = TargetRules.spot(owner).room
	for k = 1, R.slices do
		local since = elapsed - TargetRules.toast(k)
		if flown[k] or since < 0 then
			continue
		end
		flown[k] = true
		if since > R.toastFlight * 0.8 or elapsed - since + R.toastFlight > last + 0.5 then
			continue
		end
		local from = TargetRules.slice(home, k, elapsed)
		if not from then
			continue
		end
		if since < 0.5 then
			fx.pop(from, 4, Fx.Colors.cream, 0.14, true)
			fx.emit("puff", from, UP, Fx.Colors.cream, 6, true)
			fx.chips("biscuits", from, T.colors.crumbs, 5, { dir = UP, spread = 0.3, important = true })
		end
		local s = S.begin("slice", CFrame.new(from), 0, P.scale, ALWAYS)
		if s then
			local way = Vector3.zAxis
			local was = from
			s.drive = function(t: number, dt: number)
				local at = TargetRules.slice(home, k, elapsed + t)
				if not at then
					for _, a in s.set.actors do
						S.hide(a) -- the `slice` event does the landing
					end
					return
				end
				if (at - was).Magnitude > 0.2 then
					way = S.flat(at - was)
				end
				was = at
				s.frame = CFrame.lookAt(at, at + way) * CFrame.Angles(-t * 9, 0, math.sin(t * 5) * 0.3)
				if S.every(s, "crumb", 0.16, dt) then
					fx.chips("biscuits", at, T.colors.crumbs, 1, { speed = 0.15, life = 0.8 })
				end
			end
			s.ends = R.toastFlight - since + 0.1
			table.insert(toasts, s)
		end
	end
end

-- One has landed on the fort of `team`
function Payoffs.splat(team: number)
	if ready and (team == 1 or team == 2) and not S.fallen() then
		splat(team)
	end
end

-- No job any more, or another one: nothing of it stays in the air
function Payoffs.clear()
	table.clear(flown)
	for _, s in toasts do
		s.ends = math.min(s.ends, s.t)
	end
	table.clear(toasts)
end

-- Hooks -------------------------------------------------------------------------------------------------------------------------------------------

function Payoffs.finish(kind: string, winner: number, owner: number, from: Vector3?, to: Vector3?)
	if not ready or S.fallen() then
		return -- a fort is going to pieces: nothing beats that
	end
	local def = (Missions.Jobs :: any)[kind]
	if not def then
		return
	end
	if winner ~= 1 and winner ~= 2 then
		-- nobody: it sighs and goes
		if from then
			fx.emit("puff", from, nil, Fx.Colors.cream, 14, true)
			fx.chips("confetti", from, { Fx.Colors.cream }, 5, { dir = UP, spread = 0.4, speed = 0.4, important = true })
		end
		return
	end
	if def.shape == "attack" and winner ~= owner then
		if from then
			cheer(from, J.late.stars) -- the thing itself has just gone to pieces, that was the joke
		end
		return
	end
	local team = if def.repairs then winner else 3 - winner
	if to then
		local here, there = S.fort(team).Position, S.fort(3 - team).Position
		if (to - there).Magnitude < (to - here).Magnitude then
			team = 3 - team -- the caller knows better
		end
	end
	local play = PLAY[kind]
	if play then
		play(winner, owner, from, team, S.fort(team))
	end
end

function Payoffs.stats(): { [string]: number }
	return { gives = (if gives[1] then 1 else 0) + (if gives[2] then 1 else 0), later = #later }
end

function Payoffs.step(dt: number)
	clock += dt
	for i = #later, 1, -1 do
		local l = later[i]
		if l and l.at <= clock then
			table.remove(later, i)
			l.run()
		end
	end
	for team = 1, 2 do
		local g = gives[team]
		if g then
			stepGive(team, g, dt)
		end
	end
end

function Payoffs.start(reach: Reactions.Reach)
	fx = reach
	ready = true
	S.onKnockOut(function()
		table.clear(later)
		Payoffs.clear()
		straighten(1)
		straighten(2)
	end)
end

return Payoffs
