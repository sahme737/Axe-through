--!strict
-- One moving moment per room (docs/LOOK.md 3): the giant cat at the kitchen window, the bear in the hall coat, the television, socks on
-- the line, sun shafts with dust. Decoration: no hits, no pushes, nothing sent.
--
-- WHAT THE MODELS PROMISE. A moving group is a Model of anchored parts whose pivot is its HINGE. Missing ones are skipped.
--   Shared/CatModel.build()     Model, pivot under the belly, facing -Z; "Head" (pivot at the neck) with "PupilL", "PupilR" inside
--                               (attribute Slide = studs), "LidL", "LidR" (Shut = radians); "Paw" (attribute Tap = CFrame about its hinge, optional); "Tail" optional
--   House ... "CoatBear"        "Boot", "Hat", "Eyes", optional "FlapL", "FlapR"; pivot faces -Z into the hall; at rest = shut
--   House ... "Screen"          SurfaceGui "Picture", empty: client/Cartoon fills it
--   House ... "WashingLine"     Models "Cloth", pivot at the peg
--   House ... "PopcornBowl"     a part "Rim": six loose ones hop out of it when a fort is hit
--   House ... "Snail"           pivot under it, facing -Z: crosses the terrace along world -X, once a match
--   Moments.stats(): for tests
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Fx = require(Shared.Config.Effects)
local Layout = require(Shared.Layout)
local M = require(Shared.Config.Moments)
local MatchConfig = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Cartoon = require(script.Parent.Parent.Cartoon)
local Stage = require(script.Parent.Parent.Stage)
local SunBeams = require(script.Parent.Parent.SunBeams)

local TAU = math.pi * 2
local BULK = Enum.BulkMoveMode.FireCFrameChanged

-- A group that turns about its hinge. `turn` is what is added to its rest, in its own axes
type Limb = { parts: { BasePart }, offsets: { CFrame }, goals: { CFrame }, rest: CFrame, turn: CFrame, inner: { Limb } }

local Moments = {}
local ctx: any = nil
local clock, owed = 0, 0
local eye = Vector3.zero
local folder: Folder? = nil
local planes: { Vector3 } = {}
local bats, peeks = 0, 0
local atHome = false -- the house stands: only there are the cat and the sun shafts

local function level(): string
	return if ctx.Quality then ctx.Quality.level() else "Medium"
end
local function ease(now: number, goal: number, rate: number, dt: number): number
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end
local function swell(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Limbs ---------------------------------------------------------------------------------------------------------------------

local function limb(model: Model, under: CFrame, names: { string }?): Limb
	local pivot = model:GetPivot()
	local out: Limb = { parts = {}, offsets = {}, goals = {}, rest = under:ToObjectSpace(pivot), turn = CFrame.identity, inner = {} }
	local skip: { [Instance]: boolean } = {}
	local inner: { Limb } = out.inner
	for _, name in names or {} do
		local child = model:FindFirstChild(name)
		if child and child:IsA("Model") then
			skip[child] = true
			inner[#inner + 1] = limb(child, pivot)
		end
	end
	local function take(from: Instance)
		for _, d in from:GetChildren() do
			if not skip[d] then
				if d:IsA("BasePart") then
					table.insert(out.parts, d)
					table.insert(out.offsets, (pivot:ToObjectSpace(d.CFrame)))
					table.insert(out.goals, d.CFrame)
				end
				take(d)
			end
		end
	end
	take(model :: Instance)
	return out
end

local function pose(l: Limb, under: CFrame)
	local at = under * l.rest * l.turn
	for i, offset in l.offsets do
		l.goals[i] = at * offset
	end
	if #l.parts > 0 then
		workspace:BulkMoveTo(l.parts, l.goals, BULK)
	end
	for _, child in l.inner do
		pose(child, at)
	end
end

local function named(model: Instance, name: string, under: CFrame, inner: { string }?): Limb?
	local d = model:FindFirstChild(name)
	return if d and d:IsA("Model") then limb(d, under, inner) else nil
end

-- The cat at the kitchen window -----------------------------------------------------------------------------------------

type Cat = {
	at: CFrame,
	head: Limb?,
	slides: { number },
	shut: number, -- radians a lid turns
	paw: Limb?,
	tap: CFrame,
	tail: Limb?,
	yaw: number,
	pitch: number,
	ex: number,
	ey: number,
	batAt: number,
	pads: { Part },
	padX: number,
	printAt: number,
}
local cat: Cat? = nil
local catModel: Model? = nil

local function buildCat()
	local module = Shared:FindFirstChild("CatModel")
	if not module then
		return
	end
	local C = M.Cat
	local model: Model = (require :: any)(module).build()
	model:PivotTo(C.at)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		end
	end
	catModel = model -- in the world while the house is
	local slides = {}
	local head = model:FindFirstChild("Head")
	local pupils: { string } = {}
	for _, name in { "PupilL", "PupilR" } do
		local p = head and head:FindFirstChild(name)
		if p and p:IsA("Model") then
			table.insert(pupils, name)
			local s = p:GetAttribute("Slide")
			table.insert(slides, if type(s) == "number" then s else C.slide)
		end
	end
	local shut = 0
	for _, name in { "LidL", "LidR" } do
		local lid = head and head:FindFirstChild(name)
		if lid and lid:IsA("Model") then
			table.insert(pupils, name)
			local a = lid:GetAttribute("Shut")
			shut = if type(a) == "number" then a else 0
		end
	end
	local paw = model:FindFirstChild("Paw")
	local tap = paw and paw:GetAttribute("Tap")
	local pads: { Part } = {}
	-- a print on the glass: one big pad and four toes
	for i = 1, 5 do
		local p = Instance.new("Part")
		p.Name = "PawPrint"
		p.Shape = Enum.PartType.Cylinder
		local r = C.print.size * (if i == 1 then 1.5 else 0.72)
		p.Size = Vector3.new(0.05, r, r)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = C.print.color
		p.Transparency = 1
		p.Parent = folder
		pads[i] = p
	end
	local at = model:GetPivot()
	-- he stretches: the pad ends on the pane wherever he sits. A test pose finds how much is missing
	local arm = named(model, "Paw", at)
	local lay = if typeof(tap) == "CFrame" then tap else CFrame.Angles(math.rad(C.bat.turn), 0, 0)
	if arm then
		local hinge, tip = at * arm.rest, math.huge
		for i, offset in arm.offsets do
			local cf, half = hinge * lay * offset, arm.parts[i].Size / 2
			local x, y, z = cf.RightVector.Z * half.X, cf.UpVector.Z * half.Y, cf.LookVector.Z * half.Z
			tip = math.min(tip, cf.Position.Z - math.sqrt(x * x + y * y + z * z))
		end
		if tip < math.huge then
			lay = CFrame.new(0, 0, math.clamp(C.glass - tip, -7, 3)) * lay
		end
	end
	cat = {
		at = at,
		head = named(model, "Head", at, pupils),
		slides = slides,
		shut = shut,
		paw = arm,
		tap = lay,
		tail = named(model, "Tail", at),
		yaw = 0,
		pitch = 0,
		ex = 0,
		ey = 0,
		batAt = -math.huge,
		pads = pads,
		padX = 0,
		printAt = -math.huge,
	}
end

local function leavePrint(c: Cat, x: number, y: number)
	local P = M.Cat.print
	c.printAt = clock
	for i, p in c.pads do
		local a = math.rad(-54 + (i - 2) * 36)
		local dx = if i == 1 then 0 else math.sin(a) * P.size * 1.35
		local dy = if i == 1 then 0 else math.cos(a) * P.size * 1.35
		p.CFrame = CFrame.new(x + dx, y + dy, M.Cat.glass) * CFrame.Angles(0, math.pi / 2, 0)
	end
end

local function stepCat(c: Cat, dt: number)
	local C = M.Cat
	local head = c.head
	local from = if head then c.at * head.rest else c.at
	local near: Vector3? = nil
	local best = C.sees
	for _, p in planes do
		local d = (p - from.Position).Magnitude
		if d < best then
			near, best = p, d
		end
	end
	-- nobody there: it looks slowly about
	local yaw, pitch = math.sin(clock * 0.37) * 20, math.sin(clock * 0.23) * 6
	if near then
		local to = c.at:VectorToObjectSpace(near - from.Position)
		yaw = math.deg(math.atan2(-to.X, -to.Z))
		pitch = math.deg(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)))
	end
	local headYaw, headPitch = math.clamp(yaw, -C.yaw, C.yaw), math.clamp(pitch, -C.pitch, C.pitch)
	c.yaw = ease(c.yaw, headYaw, C.follow, dt)
	c.pitch = ease(c.pitch, headPitch, C.follow, dt)
	-- the eyes run ahead by as much as the head still has to turn
	c.ex = ease(c.ex, math.clamp((yaw - c.yaw) / 25, -1, 1), C.eyes, dt)
	c.ey = ease(c.ey, math.clamp((pitch - c.pitch) / 25, -1, 1), C.eyes, dt)
	if head then
		head.turn = CFrame.Angles(0, math.rad(c.yaw), 0)
			* CFrame.Angles(math.rad(c.pitch), 0, 0)
			* CFrame.Angles(0, 0, math.sin(clock * 0.8) * 0.03)
		for i, pupil in head.inner do
			local s = c.slides[i]
			if s then
				pupil.turn = CFrame.new(-c.ex * s, c.ey * s, 0)
			else -- the lids come after the pupils
				pupil.turn = CFrame.Angles(if clock % C.blink.every < C.blink.shut then c.shut else 0, 0, 0)
			end
		end
		pose(head, c.at)
	end
	if c.tail then
		c.tail.turn = CFrame.Angles(0, math.rad(C.tail.degrees) * math.sin(clock * TAU / C.tail.seconds), 0)
		pose(c.tail, c.at)
	end
	local paw = c.paw
	if not paw then
		return
	end
	local B = C.bat
	if near and clock - c.batAt > C.again then
		local pane = Vector3.new(from.X, from.Y, C.glass)
		if (near - pane).Magnitude < C.near then
			c.batAt = clock
			bats += 1
		end
	end
	local t = clock - c.batAt
	local total = B.up + B.hold + B.down
	if t < total + 0.1 then
		local k = if t < B.up then (t / B.up) ^ 2 elseif t < B.up + B.hold then 1 else 1 - swell((t - B.up - B.hold) / B.down)
		paw.turn = CFrame.new():Lerp(c.tap, k)
		pose(paw, c.at)
		if t >= B.up and c.printAt < c.batAt then
			-- the print is where the end of the paw is: the part furthest from its hinge
			local hinge, tip, far = (c.at * paw.rest).Position, nil :: Vector3?, -1
			for _, goal in paw.goals do
				local d = (goal.Position - hinge).Magnitude
				if d > far then
					tip, far = goal.Position, d
				end
			end
			local at = tip or hinge
			leavePrint(c, at.X, at.Y)
		end
	end
	local age = (clock - c.printAt) / C.print.seconds
	local clear = if age < 1 then C.print.clear + (1 - C.print.clear) * age else 1
	if c.pads[1].Transparency ~= clear then
		for _, p in c.pads do
			p.Transparency = clear
		end
	end
end

-- The bear in the coat ----------------------------------------------------------------------------------------------------

type Bear = {
	at: CFrame,
	boot: Limb?,
	hat: Limb?,
	eyes: Limb?,
	left: Limb?,
	right: Limb?,
	clear: { { part: BasePart, own: number } },
	state: string, -- rest, tap, peek
	since: number,
	restAt: number,
	open: number,
	shown: number,
}
local bear: Bear? = nil

local function drawBear(b: Bear)
	local B = M.Bear
	local k = swell(b.open)
	if b.eyes then
		b.eyes.turn = CFrame.new(0, 0, B.back * (1 - k))
		pose(b.eyes, b.at)
	end
	for _, e in b.clear do
		e.part.Transparency = 1 - (1 - e.own) * math.clamp(k * 2, 0, 1)
	end
	if b.hat then
		b.hat.turn = CFrame.new(0, B.hat.up * k, 0) * CFrame.Angles(math.rad(B.hat.tip) * k, 0, 0)
		pose(b.hat, b.at)
	end
	if b.left then
		b.left.turn = CFrame.Angles(0, math.rad(B.flap) * k, 0)
		pose(b.left, b.at)
	end
	if b.right then
		b.right.turn = CFrame.Angles(0, -math.rad(B.flap) * k, 0)
		pose(b.right, b.at)
	end
	b.shown = b.open
end

local function buildBear(model: Model)
	local at = model:GetPivot()
	local clear = {}
	local eyes = model:FindFirstChild("Eyes")
	for _, d in if eyes then eyes:GetDescendants() else {} do
		if d:IsA("BasePart") then
			table.insert(clear, { part = d, own = d.Transparency })
		end
	end
	local made: Bear = {
		at = at,
		boot = named(model, "Boot", at),
		hat = named(model, "Hat", at),
		eyes = named(model, "Eyes", at),
		left = named(model, "FlapL", at),
		right = named(model, "FlapR", at),
		clear = clear,
		state = "rest",
		since = 0,
		restAt = -math.huge,
		open = 0,
		shown = -1,
	}
	bear = made
	drawBear(made)
end

local function stepBear(b: Bear, dt: number)
	local B = M.Bear
	local slot = ctx.Pilot and ctx.Pilot.slot
	local mine = slot and ctx.RemotePlanes.pose(slot)
	b.since += dt
	if b.state == "rest" then
		local off = if mine then (mine.Position - b.at.Position) * Vector3.new(1, 0, 1) else nil
		if off and clock - b.restAt > B.again and off.Magnitude < B.near then
			b.state, b.since = "tap", 0
		end
	elseif b.state == "tap" then
		local over = b.since >= B.taps * B.tap
		if b.boot then
			b.boot.turn = if over
				then CFrame.identity
				else CFrame.Angles(math.rad(B.lift) * math.abs(math.sin(b.since / B.tap * math.pi)), 0, 0)
			pose(b.boot, b.at)
		end
		if over then
			b.state, b.since = "peek", 0
			peeks += 1
		end
	else
		local camera = workspace.CurrentCamera
		local to = b.at.Position - eye
		local caught = camera ~= nil and to.Magnitude > 1 and camera.CFrame.LookVector:Dot(to.Unit) > math.cos(math.rad(B.look))
		if b.since > B.most or (b.since > B.least and caught) then
			b.state, b.restAt = "rest", clock
		end
	end
	b.open = if b.state == "peek" then math.min(1, b.open + dt / B.peek) else math.max(0, b.open - dt / B.shut)
	if b.open ~= b.shown then
		drawBear(b)
	end
end

-- Socks on the line ---------------------------------------------------------------------------------------------------------

type Cloth = { limb: Limb, at: Vector3, phase: number }
local cloths: { Cloth } = {}

local function stepCloth()
	local W = M.Cloth
	-- the wind comes and goes; all lean the same way, each in its own time
	local gust = 0.55 + 0.3 * math.sin(clock * TAU / W.gust) + 0.15 * math.sin(clock * TAU / (W.gust * 0.37))
	for _, c in cloths do
		local a = clock * TAU / W.seconds + c.phase
		local swing = gust * (0.6 + 0.4 * math.sin(a))
		c.limb.turn =
			CFrame.Angles(math.rad(W.swing) * swing, math.rad(W.twist) * gust * math.sin(a * 0.7), math.rad(W.twist) * 0.5 * math.cos(a))
		pose(c.limb, CFrame.identity)
	end
end

-- Popcorn ------------------------------------------------------------------------------------------------------------------------

type Kernel = { part: Part, at: Vector3, speed: Vector3, turn: CFrame, age: number }
local kernels: { Kernel } = {}
local bowl: Vector3? = nil
local popAt = -math.huge
local pops = 0
local PARK = CFrame.new(0, 3100, 0)
local rng = Random.new(5)

local function buildPopcorn(model: Instance)
	local rim = model:FindFirstChild("Rim", true)
	if not rim or not rim:IsA("BasePart") then
		return
	end
	bowl = rim.CFrame.Position
	local P = M.Popcorn
	for i = 1, P.count do
		local p = Instance.new("Part")
		p.Name = "Popcorn"
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * P.size
		p.Color = P.colors[i % #P.colors + 1]
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.CFrame = PARK
		p.Parent = folder
		kernels[i] = { part = p, at = Vector3.zero, speed = Vector3.zero, turn = CFrame.identity, age = math.huge }
	end
end

local function popCorn()
	local from = bowl
	if not from or clock - popAt < M.Popcorn.again or (from - eye).Magnitude > (Fx.Ambience.range :: any)[level()] then
		return
	end
	popAt = clock
	pops += 1
	local P = M.Popcorn
	for i, k in kernels do
		local a = i / #kernels * TAU + rng:NextNumber()
		local out = rng:NextNumber(P.out[1], P.out[2])
		k.at, k.age = from, -i * 0.05 -- one after the other: pop, pop, pop
		k.speed = Vector3.new(math.cos(a) * out, rng:NextNumber(P.up[1], P.up[2]), math.sin(a) * out)
	end
end

local function stepPopcorn(dt: number)
	local P = M.Popcorn
	for _, k in kernels do
		if k.age == math.huge then
			continue
		end
		k.age += dt
		if k.age < 0 then
			continue
		elseif k.age > P.lies + 0.4 then
			k.age = math.huge
			k.part.CFrame = PARK
			continue
		end
		local floor = P.size * 0.5 + 0.6 -- the rug
		if k.speed.Magnitude > 0 then
			k.speed -= Vector3.yAxis * P.gravity * dt
			k.at += k.speed * dt
			if k.at.Y < floor and k.speed.Y < 0 then
				k.at = Vector3.new(k.at.X, floor, k.at.Z)
				k.speed = Vector3.new(k.speed.X * 0.6, -k.speed.Y * P.bounce, k.speed.Z * 0.6)
				if k.speed.Y < 4 then
					k.speed = Vector3.zero
				end
			end
			k.turn = CFrame.Angles(dt * 9, dt * 5, 0) * k.turn
		end
		k.part.Size = Vector3.one * P.size * math.clamp((P.lies + 0.4 - k.age) / 0.4, 0.05, 1)
		k.part.CFrame = k.turn + k.at
	end
end

-- The snail ----------------------------------------------------------------------------------------------------------------------

local snail: Limb? = nil
local function stepSnail(s: Limb)
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local ends = state and state:GetAttribute("EndsAt")
	local phase = state and state:GetAttribute("Phase")
	local share = 0
	if phase == "Results" then
		share = 1
	elseif type(ends) == "number" and phase ~= "Warmup" then
		local P = MatchConfig.Phases
		local left = ends - workspace:GetServerTimeNow() + (if phase == "Playing" then P.finale else 0)
		share = 1 - math.clamp(left / (P.playing + P.finale), 0, 1)
	end
	-- it goes in little pushes
	local push = math.sin(clock * TAU / M.Snail.seconds)
	local at = s.rest.Position - Vector3.xAxis * (share * M.Snail.travel + push * M.Snail.stretch * 6)
	s.turn = s.rest:Inverse() * (CFrame.new(at) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(push * M.Snail.stretch, 0, 0))
	pose(s, CFrame.identity)
end

-- Television ------------------------------------------------------------------------------------------------------------------

local tv: { at: Vector3, cartoon: Cartoon.Cartoon }? = nil
local stages: { [string]: number } = {}
local shares: { [string]: number } = {}

local function readForts()
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	for _, name in { "RedBase", "BlueBase" } do
		local share = state and state:GetAttribute(name)
		if type(share) == "number" then
			local stage = 0
			for i, limit in Missions.Base.stages do
				stage = if share <= limit then i else stage
			end
			local was = shares[name]
			shares[name] = share
			if was and share < was then
				popCorn()
			end
			local before = stages[name]
			stages[name] = stage
			local set = tv
			if before and stage > before and set then
				set.cartoon.hide()
			end
		end
	end
end

-- Finding them, running them -----------------------------------------------------------------------------------------

local function addHouse(d: Instance)
	if d:IsA("Model") and d.Name == "CoatBear" and not bear then
		buildBear(d)
	elseif d:IsA("Model") and d.Name == "PopcornBowl" and not bowl then
		buildPopcorn(d)
	elseif d:IsA("Model") and d.Name == "Snail" and not snail then
		snail = limb(d, CFrame.identity)
	elseif d:IsA("SurfaceGui") and d.Name == "Picture" and not tv then
		local screen = d.Parent
		if screen and screen:IsA("BasePart") and screen.Name == "Screen" then
			tv = { at = screen.CFrame.Position, cartoon = Cartoon.new(d) }
		end
	elseif d:IsA("Model") and d.Name == "Cloth" and d:FindFirstAncestor("WashingLine") then
		table.insert(cloths, { limb = limb(d, CFrame.identity), at = d:GetPivot().Position, phase = #cloths * 1.7 })
	end
end

local readIn = 0
local function step(dt: number)
	dt = math.min(dt, 0.1)
	clock += dt
	local now = level()
	local low = now == "Low"
	if low then
		owed += dt
		if owed < 1 / M.lowRate then
			return
		end
		dt, owed = owed, 0
	end
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	local range = (Fx.Ambience.range :: any)[now] :: number
	readIn -= dt
	if readIn <= 0 then
		readIn = 0.1
		table.clear(planes)
		for slot = 1, 12 do
			local cf = ctx.RemotePlanes.pose(slot)
			if cf then
				table.insert(planes, cf.Position)
			end
		end
		readForts()
	end
	if cat and atHome and (cat.at.Position - eye).Magnitude < range then
		stepCat(cat, dt)
	end
	if bear and ((bear.at.Position - eye).Magnitude < range or bear.open > 0) then
		stepBear(bear, dt)
	end
	if tv then
		if low then
			tv.cartoon.still()
		elseif (tv.at - eye).Magnitude < range then
			tv.cartoon.step(dt)
		end
	end
	if not low and cloths[1] and (cloths[1].at - eye).Magnitude < range then
		stepCloth()
	end
	stepPopcorn(dt)
	if not low and snail and (snail.rest.Position - eye).Magnitude < range then
		stepSnail(snail)
	end
	SunBeams.step(dt, eye, range, not low and atHome, (Fx.Ambience.scale :: any)[now] :: number, planes)
end

function Moments.stats(): { [string]: any }
	return {
		cat = cat ~= nil,
		yaw = if cat then cat.yaw else 0,
		bats = bats,
		bear = if bear then bear.state else "",
		peeks = peeks,
		cloths = #cloths,
		tv = tv ~= nil,
		pops = pops,
		sun = SunBeams.stats().on,
	}
end

function Moments.init(c: any)
	ctx = c
end

function Moments.start(c: any)
	ctx = c
	local f = Instance.new("Folder")
	f.Name = "Moments"
	f.Parent = workspace
	folder = f
	buildCat()
	SunBeams.start(f, Fx.Textures)
	local function show(on: boolean)
		atHome = on
		if catModel then
			catModel.Parent = if on then folder else nil
		end
	end
	show(Layout.map == "House")
	Stage.follow(addHouse, function()
		bear, bowl, snail, tv = nil, nil, nil, nil
		table.clear(cloths)
		for _, k in kernels do
			k.part:Destroy()
		end
		table.clear(kernels)
		show(false)
	end)
	Stage.onHouse(function()
		show(Layout.map == "House")
	end)
	RunService.RenderStepped:Connect(step)
end

return Moments
