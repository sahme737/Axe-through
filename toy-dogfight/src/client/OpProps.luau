--!strict
-- A mission as you see it (docs/OPS.md 5 and 6), drawn from MatchState.Op, MatchState.Targets and the server's clock alone, so late joiners see
-- the same: its targets, what is carried, the boss, Mother Duck, and the warnings before every attack.
-- Part of the controller Things, as JobProps is. The data: header of server/Services/Ops. Where things are: Shared/OpRules. How the stars look: OpModels.
--   OpProps.on()                                   a mission is flown on this map
--   OpProps.live(n), .pose(n), .velocity(n)       a target of the mission (301...): there to be shot now; where it is
--   OpProps.model(n)                               what Things.model gives: only targets that are not part of the map or the boss
--   OpProps.shut(n), .ping(n, pos)                its armour is closed: hits do next to nothing; your shot on it: a ping, a grey spark, now and then a word
--   OpProps.gone(n)                                the news that it broke, before the attribute says so
--   OpProps.carrying(slot)                         flies a key, a pilot or the egg
--   OpProps.goals(slot): { Vector3 }               where this pilot could fly now to help
--   OpProps.goal(): Vector3?                       where the arrow points
--   OpProps.news(data)                             Game event `Op`
--   OpProps.house(house), OpProps.leave()          the map came, the map goes
--   OpProps.stats()                                for tests
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Collide = require(Shared.Collide)
local GeneralModel = require(Shared.GeneralModel)
local Layout = require(Shared.Layout)
local OpRules = require(Shared.OpRules)
local Ops = require(Shared.Config.Ops)
local TargetRules = require(Shared.TargetRules)
local Twist = require(Shared.Twist)
local BigMoments = require(script.Parent.BigMoments)
local OpModels = require(script.Parent.OpModels)
local UiKit = require(script.Parent.UiKit)

local V3, cfn, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local pi = math.pi

local CARRIED = 3 -- things to carry in one step at most
local STRING = 8 -- studs from one to the next
local HOP = 0.5
local COMES = 3 -- seconds the key takes to float down, or the galleon to come up
local SINKS = 6
local TOPPLE = 1.1
local WAKES = 1.5 -- the last lamp is out, the eyes are open, and he is up for the roar
local DANGER, HOT, ANGRY = rgb(255, 176, 40), rgb(255, 255, 255), rgb(255, 64, 56)
local CREAM, GOLD, SMOKE = rgb(255, 246, 226), rgb(255, 214, 92), rgb(74, 72, 76)
local SEGMENTS = 160 -- parts of all rings together
local MOST = 12 -- attacks at once
local PARK = cfn(0, 4600, 0)
local LONG_AGO = 60

type Piece = {
	model: Model,
	parts: { BasePart },
	clear: { number },
	at: { CFrame },
	middle: CFrame,
	foot: Vector3,
	falls: Vector3?, -- a searchlight: which way
	head: { [BasePart]: CFrame }?, -- turns with its part Head
	lamp: BasePart?,
	state: string, -- "up" | "falling" | "hit" | "landed" | "gone"
}
type Prop = { rig: OpModels.Rig, kind: string, seen: boolean, bornAt: number }
type Load = { at: Vector3?, string: BasePart?, outAt: number }
type Attack = {
	kind: string,
	n: number,
	start: number,
	at: number,
	pos: Vector3?,
	slot: number,
	radius: number,
	range: number,
	speed: number,
	high: number,
	low: number,
	done: boolean,
	ball: Part?,
	beep: number,
}

local OpProps = {}

local ctx: { [string]: any } = {}
local match: Instance
local home: Folder
local op: Instance? = nil
local clock, now = 0, 0
local detail = true
local on = false
local running = ""
local step, joined = 0, 0 -- the step now, the step when we came
local eye = Vector3.zero
local downAt: { [number]: number } = {} -- target -> our clock when it broke
local wasLive: { [number]: boolean } = {}
local pieces: { [number]: Piece } = {}
local props: { [string]: Prop } = {}
local loads: { Load } = {}
local attacks: { Attack } = {}
local segments: { Part } = {}
local used = 0
local disc: Part? = nil
local discUsed = false
type General = {
	place: Vector3?,
	feet: Vector3,
	yaw: number,
	mood: string,
	length: number,
	spoke: number,
	hurt: number,
	leaves: number?,
	beaten: boolean,
	way: Vector3,
	far: number,
	gone: boolean,
}
local general: General = {
	place = nil,
	feet = Vector3.zero,
	yaw = 0,
	mood = "",
	length = 0,
	spoke = -math.huge,
	hurt = -math.huge,
	leaves = nil,
	beaten = false,
	way = Vector3.xAxis,
	far = 40,
	gone = false,
}
local bossAt: number? = nil -- when he made his entrance
local sinksAt: number? = nil
local ranFrom: CFrame? = nil -- where Rexy was when the last collar broke
local hatAt = -math.huge
local ajar: { [number]: number } = {} -- part of a boss with armour -> how far it is open, 0..1
local opened: { [number]: boolean } = {}
local told: { sign: Part, at: number, pings: number }? = nil
local held = 0 -- how far the guarding is, 0..1, smooth
local blocker: Part? = nil -- where the shutter was: it lifts while you guard it, but nobody flies under it yet
type Block = { piece: Piece, home: CFrame, cf: CFrame, velocity: Vector3, spin: Vector3, off: { CFrame } }
local blocks: { Block } = {}
local burstAt: number? = nil -- the block tower
local hatch: Piece? = nil
type Tv = { face: any, words: any, bars: any, box: any, text: string, at: number }
local tv: Tv? = nil

-- MatchState.Op -----------------------------------------------------------------------------------------------------------

local function attribute(name: string): any
	return if op then op:GetAttribute(name) else nil
end

local function number(name: string): number
	local value = attribute(name)
	return if type(value) == "number" then value else 0
end

local function health(id: string): number?
	local all = match:FindFirstChild("Targets")
	local value = all and all:GetAttribute(id)
	return if type(value) == "number" then value else nil
end

local function carrier(i: number): number
	return number("Carrier" .. i)
end

local function hangs(i: number): Vector3?
	local at = attribute("Place" .. i)
	return if carrier(i) == 0 and typeof(at) == "Vector3" then at else nil
end

local function stepDef(): Ops.Step?
	local operation = OpRules.current()
	return if operation then operation.steps[step] else nil
end

local function targetOf(kind: string): number?
	for _, target in OpRules.targets() do
		if target.kind == kind then
			return target.n
		end
	end
	return nil
end

local function first(key: string): Vector3?
	local list: any = (Layout.Op :: any)[key]
	return if list then list[1] else nil
end

-- Asking ------------------------------------------------------------------------------------------------------------------

function OpProps.on(): boolean
	return on
end

function OpProps.goal(): Vector3?
	local at = attribute("At")
	return if on and typeof(at) == "Vector3" then at else nil
end

function OpProps.live(n: number): boolean
	local target = TargetRules.byNumber[n]
	return on and target ~= nil and OpRules.info(n) ~= nil and downAt[n] == nil and (health(target.id) or 0) > 0
end

-- What opens and shuts. MatchState.Op.Open says it for the phase; nil = nothing does, so what can be hit is open
local ARMOUR: { [string]: boolean } = { gate = true, core = true, mast = true, hull = true, collar1 = true, collar2 = true, collar3 = true }
function OpProps.shut(n: number): boolean
	local info = OpRules.info(n)
	return info ~= nil and ARMOUR[info.def.id] == true and info.step == step and attribute("Open") == false and OpProps.live(n)
end

local function placeOf(n: number, time: number): CFrame?
	local target = TargetRules.byNumber[n]
	local info = OpRules.info(n)
	if not target or not info then
		return nil
	end
	local at = OpRules.at(target, time)
	if info.def.part then
		local boss = OpRules.boss(time)
		return if boss then boss.Rotation + at else cfn(at)
	elseif info.def.speed then
		local way = OpRules.at(target, time + 0.3) - at
		return if way.Magnitude > 0.05 then CFrame.lookAt(at, at + way) else cfn(at)
	end
	return cfn(at)
end

function OpProps.pose(n: number): CFrame?
	return placeOf(n, now)
end

function OpProps.velocity(n: number): Vector3
	local a, b = placeOf(n, now), placeOf(n, now + 0.1)
	return if a and b then (b.Position - a.Position) * 10 else Vector3.zero
end

function OpProps.model(n: number): Model?
	local p = props["target" .. n]
	return if p then p.rig.root().Parent :: any else nil
end

function OpProps.gone(n: number)
	if not downAt[n] then
		downAt[n], general.hurt = clock, clock
	end
end

function OpProps.carrying(slot: number): boolean
	if on and slot > 0 then
		for i = 1, CARRIED do
			if carrier(i) == slot then
				return true
			end
		end
	end
	return false
end

local goals: { Vector3 } = {}
function OpProps.goals(slot: number): { Vector3 }
	table.clear(goals)
	local def = if on then stepDef() else nil
	local carry = def and def.carry
	if not carry then
		return goals
	end
	local loaded = OpProps.carrying(slot)
	local to = first(carry.to)
	if loaded and to then
		table.insert(goals, to)
	end
	if not loaded or carry.many then
		for i = 1, CARRIED do
			local at = hangs(i)
			if at then
				table.insert(goals, at)
			end
		end
	end
	return goals
end

local function remove(key: string)
	local p = props[key]
	if p then
		props[key] = nil
		p.rig.remove()
	end
end

local function show(key: string, kind: string, cf: CFrame, look: OpModels.Look)
	local p: Prop? = props[key]
	if p and p.kind ~= kind then
		remove(key)
		p = nil
	end
	local q: Prop = p or { rig = OpModels.build(kind, detail), kind = kind, seen = true, bornAt = clock }
	props[key] = q
	q.seen = true
	local hop = if string.sub(key, 1, 6) == "target" then math.max(0, 1 - (clock - q.bornAt) / HOP) else 0
	q.rig.pose(cf + V3(0, 10 * hop * hop, 0), look)
end

-- Things of the map: they topple or go, and stand again on the next try ------------------------------------------------

local function dress(p: Piece, state: string)
	if p.state == state then
		return
	end
	local shown, lit = state ~= "gone", state == "up"
	if lit or not shown then
		for i, part in p.parts do
			part.Transparency = if shown then p.clear[i] else 1
			if lit then
				part.CFrame = p.at[i]
			end
		end
	end
	p.state = state
	for _, d in p.model:GetDescendants() do
		if d:IsA("Light") then
			d.Enabled = lit
		elseif d:IsA("SurfaceGui") then
			d.Enabled = shown
		end
	end
end

local function topple(p: Piece, way: Vector3, since: number)
	if p.state == "landed" then
		return
	end
	-- like a tree: slow at first, one bounce at the end
	local rest = since - TOPPLE
	local bounce = if rest > 0 then math.abs(math.sin(rest * 11)) * math.exp(-rest * 6) * 0.12 else 0
	local angle = if rest > 1 then math.rad(86) else math.rad(86) * math.min(since / TOPPLE, 1) ^ 2.4 - bounce
	local foot = cfn(p.foot)
	local turn = foot * CFrame.fromAxisAngle(Vector3.new(0, 1, 0):Cross(way), angle) * foot:Inverse()
	for i, part in p.parts do
		part.CFrame = turn * p.at[i]
	end
	if p.state == "up" then
		dress(p, "falling")
	end
	if rest > 1 then
		p.state = "landed"
	elseif rest > 0 and p.state == "falling" then
		p.state = "hit"
		ctx.Effects.emit("puff", p.foot + way * 24, nil, CREAM, 10, true)
		ctx.Effects.kick(0.25 * math.clamp(1 - (p.foot - eye).Magnitude / 180, 0, 1))
	end
end

-- Searchlight 2 goes over the edge, up in a small hop, and head first through the hatch of the claw machine. There it stays
local PLUNGE = 1.7
local function plunge(p: Piece, into: Vector3, since: number)
	if p.state == "landed" then
		return
	end
	local u = math.min(since / PLUNGE, 1)
	local go = u ^ 1.6
	local rest = math.max(since - PLUNGE, 0)
	local rattle = math.sin(rest * 24) * math.exp(-rest * 5) * 0.06
	local foot = V3(p.foot.X + (into.X - p.foot.X) * go, p.foot.Y + 88 * u * (1 - u) - 16 * u * u, p.foot.Z + (into.Z - p.foot.Z) * go)
	local turn = cfn(foot) * CFrame.Angles(math.rad(165) * u ^ 1.2 + rattle, 0, 0) * cfn(-p.foot)
	for i, part in p.parts do
		part.CFrame = turn * p.at[i]
	end
	if p.state == "up" then
		dress(p, "falling")
	end
	if rest > 1 then
		p.state = "landed"
	elseif rest > 0 and p.state == "falling" then
		p.state = "hit"
		ctx.Effects.emit("puff", into, nil, CREAM, 12, true)
		ctx.Effects.chips("bricks", into, { rgb(255, 92, 92), GOLD, rgb(82, 170, 255) }, 14, { speed = 1, important = true })
		ctx.Effects.kick(0.3 * math.clamp(1 - (into - eye).Magnitude / 180, 0, 1))
		ctx.Audio.at("SmashCardboard", into)
	end
end

-- The big change at the end of a step: `u` runs 0..1 over its payoff, and stays 1. Late joiners see the end
type Change = { step: number, time: number, pieces: { [string]: Piece }, was: number }
local changes: { [string]: Change } = {}
local doneAt: { [number]: number } = {} -- step -> our clock when it was won
local CHANGES: { [string]: { string } } = { -- payoff -> models of the map
	sign = { "ShopSign" },
	shutter = { "Shutter" },
	ballpit = { "FortShell", "PitNet" },
	crane = { "Crane" },
	wake = { "HallLamp" },
	gooddog = { "TailPillar", "HallLamp" },
	drain = {},
}

-- Names of the models this file and the server move or light: client/Lighten leaves those alone
function OpProps.names(): { string }
	local out = { "BlockTower", "ShopTv", "ClawRoof", "Snail" } -- (Snail: Moments, along the whole terrace)
	for _, names in CHANGES do
		for _, name in names do
			table.insert(out, name)
		end
	end
	for _, op in Ops.Operations :: any do
		for _, step in op.steps do
			for _, target in step.targets or {} do
				table.insert(out, target.model)
			end
		end
	end
	return out
end

local function gather(model: Model, at: Vector3): Piece
	local p: Piece =
		{ model = model, parts = {}, clear = {}, at = {}, middle = cfn(at), foot = at, falls = nil, head = nil, lamp = nil, state = "up" }
	local low = math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(p.parts, d)
			table.insert(p.clear, d.Transparency)
			table.insert(p.at, d.CFrame)
			low = math.min(low, d.CFrame.Position.Y - d.Size.Y / 2)
		end
	end
	p.foot = V3(at.X, low, at.Z)
	return p
end

local function move(p: Piece, by: CFrame | Vector3, only: ((BasePart) -> boolean)?)
	for i, part in p.parts do
		if not only or only(part) then
			part.CFrame = if typeof(by) == "Vector3" then p.at[i] + by else by * p.at[i]
		end
	end
end

-- The block tower: whoever flies through it sends it all over the shop floor ----------------------------------------------

local BLOCKS_LIE, FALL = 3.2, 70

local function findTower(house: Instance)
	table.clear(blocks)
	local tower = house:FindFirstChild("BlockTower", true)
	for _, model in if tower then tower:GetChildren() else {} do
		if model:IsA("Model") then
			local p = gather(model, Vector3.zero)
			local core: BasePart = model.PrimaryPart or p.parts[1]
			if core then
				local off: { CFrame } = {}
				for i, cf in p.at do
					off[i] = core.CFrame:Inverse() * cf
				end
				p.middle = core.CFrame
				table.insert(
					blocks,
					{ piece = p, home = core.CFrame, cf = core.CFrame, velocity = Vector3.zero, spin = Vector3.zero, off = off }
				)
			end
		end
	end
end

local function burst(at: Vector3, way: Vector3)
	if burstAt or #blocks == 0 then
		return
	end
	burstAt = clock
	local random = Random.new()
	for _, b in blocks do
		local out = b.home.Position - at
		out -= way * out:Dot(way) -- away from the line of flight, so that none of them ends in the camera
		local close = math.clamp(1.3 - out.Magnitude / 60, 0.3, 1.3)
		local side = if out.Magnitude > 2 then out.Unit else way:Cross(Vector3.yAxis) * (if random:NextNumber() < 0.5 then -1 else 1)
		b.cf = b.home
		b.velocity = (side * random:NextNumber(26, 40) + way * random:NextNumber(4, 16)) * close
			+ V3(0, random:NextNumber(6, 22) * close, 0)
		b.spin = V3(random:NextNumber(-7, 7), random:NextNumber(-7, 7), random:NextNumber(-7, 7)) * close
	end
	ctx.Effects.chips(
		"bricks",
		at,
		{ rgb(255, 92, 92), rgb(82, 170, 255), rgb(255, 214, 70), rgb(110, 214, 120) },
		24,
		{ speed = 1.2, important = true }
	)
	ctx.Effects.emit("puff", at, nil, CREAM, 12, true)
	ctx.Effects.kick(0.35 * math.clamp(1 - (at - eye).Magnitude / 120, 0, 1))
	ctx.Audio.at("SmashCardboard", at)
end

local function drawTower(dt: number)
	local middle = first("tower")
	if #blocks == 0 or not middle then
		return
	end
	if not burstAt then
		if joined > 1 then
			burstAt = clock - LONG_AGO
		else
			for slot = 1, 12 do
				local cf: CFrame? = if slot == ctx.Pilot.slot then ctx.Pilot.cframe() else ctx.RemotePlanes.pose(slot)
				local d = if cf then cf.Position - middle else nil
				if cf and d and math.abs(d.X) < 17 and math.abs(d.Z) < 9 and d.Y > -46 and d.Y < 36 then
					burst(cf.Position, cf.LookVector)
					break
				end
			end
		end
	end
	local since = if burstAt then clock - burstAt else -1
	if since < 0 or (blocks[1].piece.state == "gone" and since > BLOCKS_LIE) then
		return
	end
	local small = math.min(dt, 0.05)
	for _, b in blocks do
		if since > BLOCKS_LIE then
			dress(b.piece, "gone")
			continue
		end
		if b.velocity.Magnitude < 1 and b.cf.Position.Y < 6 then
			continue -- it lies
		end
		b.velocity -= V3(0, FALL * small, 0)
		local pos = b.cf.Position + b.velocity * small
		if pos.Y < 4.8 then
			pos = V3(pos.X, 4.8, pos.Z)
			local up = if b.velocity.Y < -14 then -b.velocity.Y * 0.35 else 0
			b.velocity, b.spin = V3(b.velocity.X * 0.6, up, b.velocity.Z * 0.6), b.spin * 0.5
			if up == 0 and b.velocity.Magnitude < 4 then
				b.velocity = Vector3.zero
			end
		end
		local turn = b.spin * small
		b.cf = cfn(pos) * CFrame.Angles(turn.X, turn.Y, turn.Z) * b.cf.Rotation
		for i, part in b.piece.parts do
			part.CFrame = b.cf * b.off[i]
		end
	end
end

-- The shop television: colour bars, until General Rook has something to say ---------------------------------------------

local SPEAKS = 6
local BARS =
	{ rgb(214, 206, 190), rgb(226, 190, 84), rgb(96, 186, 190), rgb(104, 168, 96), rgb(172, 98, 160), rgb(196, 78, 66), rgb(66, 88, 156) }

local function findTv(house: Instance)
	tv = nil
	local model = house:FindFirstChild("ShopTv", true)
	local gui = model and model:FindFirstChild("CrumbsShow", true)
	if not gui then
		return
	end
	gui:ClearAllChildren()
	local bars = UiKit.new("Frame", { Name = "Bars", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(24, 28, 40) }, gui)
	for i, color in BARS do
		UiKit.new(
			"Frame",
			{ Size = UDim2.new(1 / #BARS, 1, 0.74, 0), Position = UDim2.fromScale((i - 1) / #BARS, 0), BackgroundColor3 = color },
			bars
		)
	end
	UiKit.text(
		"STAND BY FOR ORDERS",
		{ Size = UDim2.fromScale(0.94, 0.2), Position = UDim2.fromScale(0.03, 0.77), TextScaled = true },
		bars,
		"display",
		80,
		CREAM,
		"Center"
	)
	local show = UiKit.new(
		"Frame",
		{ Name = "General", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(74, 26, 34), ClipsDescendants = true, Visible = false },
		gui
	)
	local view = UiKit.view(
		{ Name = "Face", Size = UDim2.fromOffset(816, 440) },
		GeneralModel.build({ bust = true }),
		{ yaw = 188, tilt = 2, margin = 0.86, fov = 20, center = V3(0, 0.8, 0) },
		show
	)
	local strip = UiKit.new(
		"Frame",
		{ Size = UDim2.new(1, 0, 0, 150), Position = UDim2.new(0, 0, 1, -150), BackgroundColor3 = rgb(18, 20, 30) },
		show
	)
	local words = UiKit.text(
		"",
		{ Name = "Words", Size = UDim2.new(1, -40, 1, -16), Position = UDim2.fromOffset(20, 8), TextScaled = true, TextWrapped = true },
		strip,
		"display",
		60,
		CREAM,
		"Center"
	)
	tv = { face = view.frame, words = words, bars = bars, box = show, text = "", at = -math.huge }
end

local function drawTv()
	local t = tv
	if not t then
		return
	end
	local since = clock - t.at
	local speaks = since < SPEAKS
	if t.box.Visible ~= speaks then
		t.box.Visible, t.bars.Visible = speaks, not speaks
	end
	if speaks and (eye - (first("tv") or eye)).Magnitude < 320 then
		local loud = if since < math.min(#t.text / 16, 4) then 1 else 0 -- his whole face shakes when he talks
		t.face.Position = UDim2.fromOffset(math.sin(since * 23) * 5 * loud, 10 - math.abs(math.sin(since * 15)) * 14 * loud)
		t.face.Rotation = math.sin(since * 9) * 2 * loud
	end
end

-- Searchlight 2 comes down through the roof of the claw machine: the hatch swings in on its far edge
local function drawHatch()
	local p = hatch
	if not p then
		return
	end
	local n: number? = nil
	for _, target in OpRules.targets() do
		local info = OpRules.info(target.n)
		if target.kind == "light" and info and info.index == 2 then
			n = target.n
		end
	end
	local broke = if n then downAt[n] else nil
	if not broke then
		dress(p, "up")
		return
	end
	local since = clock - broke - PLUNGE * 0.62
	if since <= 0 or p.state == "landed" then
		return
	end
	p.state = if since > 3 then "landed" else "falling"
	local swing = math.rad(82) * (1 - math.exp(-since * 3) * math.cos(since * 9))
	local hinge = p.middle * cfn(0, 0, 17.5)
	move(p, hinge * CFrame.Angles(-math.min(swing, math.rad(100)), 0, 0) * hinge:Inverse())
end

local function findChanges(house: Instance)
	table.clear(changes)
	local operation = OpRules.current()
	for k, def in if operation then operation.steps else {} do
		local names = CHANGES[def.payoff]
		if names then
			local c: Change = { step = k, time = def.payoffTime, pieces = {}, was = 0 }
			for _, name in names do
				for i = 0, if name == "HallLamp" then 12 else 0 do
					local full = if i == 0 then name else name .. i
					local model = house:FindFirstChild(full, true)
					if model and model:IsA("Model") then
						local main = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
						if main then
							c.pieces[full] = gather(model, main.CFrame.Position)
						end
					end
				end
			end
			changes[def.payoff] = c
		end
	end
end

local function light(p: Piece, share: number)
	for _, part in p.parts do
		if part.Material == Enum.Material.Neon then
			part.LocalTransparencyModifier = 0.75 * (1 - share)
		end
	end
	for _, d in p.model:GetDescendants() do
		if d:IsA("Light") then
			d.Enabled = share > 0.5
		end
	end
end

local CHANGE: { [string]: (Change, number) -> () } = {
	sign = function(c, u) -- letter after letter, each stutters first, as old neon does. The W never works
		local p = c.pieces.ShopSign
		for _, letter in if p then p.model:GetChildren() else {} do
			local lit, index = letter:GetAttribute("Lit"), letter:GetAttribute("Letter")
			if typeof(lit) == "Color3" and type(index) == "number" then
				local mine = math.clamp(u * 2.2 - index / 14, 0, 1)
				local shines = mine >= 0.8 or (mine > 0 and math.sin(mine * 60 + index) > 0.2)
				for _, tube in letter:GetDescendants() do
					if tube:IsA("BasePart") and tube.Name == "Tube" then
						tube.Material = if shines then Enum.Material.Neon else Enum.Material.SmoothPlastic
						tube.Color = if shines then lit else rgb(150, 136, 140)
					end
				end
			end
		end
		if p then
			for _, d in p.model:GetDescendants() do
				if d:IsA("Light") then
					d.Enabled = u > 0.6
				end
			end
		end
	end,
	shutter = function(c, u)
		local p, rise = c.pieces.Shutter, first("rise")
		if p and rise then
			local rattle = if u > 0 and u < 1 then math.sin(clock * 47) * 0.25 else 0
			local from = 0.2 * (if u > 0 then 1 else held) -- the key turns, and it creeps up while it is guarded
			if held > 0 and u == 0 then
				rattle = math.sin(clock * 41) * 0.12
			end
			move(p, rise * (from + (1 - from) * u * u * (3 - 2 * u)) + V3(rattle, 0, 0))
		end
	end,
	ballpit = function(c, u)
		local shell, net = c.pieces.FortShell, c.pieces.PitNet
		if shell then
			BigMoments.fort(shell.parts, shell.at, shell.clear, u * c.time)
		end
		if net then
			dress(net, if u * c.time > 1.3 then "gone" else "up")
		end
		local pour: any = (Layout.Op :: any).pour
		if pour then
			BigMoments.pour(pour, u * c.time, detail, first("crumbs"))
		end
	end,
	drain = function(c, u)
		local plug = first("plug")
		if plug then
			BigMoments.drain(plug, u * c.time, detail)
		end
	end,
	crane = function(c, u)
		local p, basket = c.pieces.Crane, first("crane")
		if p and basket then
			local up = V3(0, 16 * u * u * (3 - 2 * u), 0)
			move(p, up, function(part)
				return part.Name == "Hook"
					or (part.Parent ~= nil and part.Parent.Name == "Basket")
					or (part.Parent ~= nil and part.Parent.Parent ~= nil and part.Parent.Parent.Name == "Basket")
			end)
			if u > 0 then
				show("brought", "egg", cfn(basket + up + V3(0, 0.5, 0)), { clock = clock })
			end
		end
	end,
	wake = function(c, u) -- the lamps go out one by one, up to the one over his head. Then the eyes
		local seconds = u * c.time
		for name, p in c.pieces do
			light(p, BigMoments.lamp(tonumber(string.match(name, "%d+")) or 1, 12, seconds))
		end
		BigMoments.night(if u < 1 then seconds else nil)
		BigMoments.roar(OpRules.mouth(now) or first("sleep") or eye, seconds)
	end,
	gooddog = function(c, u)
		local p = c.pieces.TailPillar
		if u > 0 then
			BigMoments.sits(first("sit") or eye, u * c.time)
			for name, lamp in c.pieces do -- and the lamps come on again
				local i = tonumber(string.match(name, "%d+"))
				if i then
					light(lamp, BigMoments.relight(i, 12, u * c.time))
				end
			end
		end
		if p then
			local since = u * c.time - 2.8 -- first he sits, then he wags
			if since > 0 then
				topple(p, Vector3.xAxis * (if p.foot.X < 0 then -1 else 1), since)
			else
				dress(p, "up")
			end
		end
	end,
}

local heldWas = 0
local function drawHold(dt: number)
	heldWas = held
	local guards = attribute("ShareKind") == "hold"
	if guards then
		local share = math.clamp(number("Share"), 0, 1)
		held = if held == 0 and share > 0.1 then share else math.max(held + (share - held) * (1 - math.exp(-3 * dt)), 0.001)
	elseif not doneAt[step] then
		held = 0
	end
	local def, c = stepDef(), changes.shutter
	local closed = guards and def ~= nil and def.payoff == "shutter" and not doneAt[step]
	local sealed: Piece? = if closed and c then c.pieces.Shutter else nil
	if sealed and not blocker then
		local low: Vector3, high: Vector3 = Vector3.one * 1e6, Vector3.one * -1e6
		for i, part in sealed.parts do
			local at: CFrame = sealed.at[i]
			local size = at:VectorToWorldSpace(part.Size):Abs() / 2
			low, high = low:Min(at.Position - size) :: Vector3, high:Max(at.Position + size) :: Vector3
		end
		local b = Instance.new("Part")
		b.Name, b.Anchored, b.Transparency, b.CastShadow, b.CanTouch = "Sealed", true, 1, false, false
		b.Size, b.CFrame = high - low, cfn((low + high) / 2)
		b.Parent = sealed.model.Parent
		blocker = b
	elseif blocker and not sealed then
		blocker:Destroy()
		blocker = nil
	end
	-- the egg waits in its basket
	local basket = first("crane")
	if guards and basket and def and def.payoff == "crane" then
		show("brought", "egg", cfn(basket + V3(0, 0.5, 0)) * CFrame.Angles(0, 0, math.sin(clock * 5) * 0.03), { clock = clock })
	end
end

local function drawChanges()
	for name, c in changes do
		local at = doneAt[c.step]
		local u = if at then math.clamp((clock - at) / c.time, 0, if name == "drain" then math.huge else 1) else 0 -- the hat goes on bobbing
		local lifts = name == "shutter" and held ~= heldWas
		if u ~= c.was or lifts or (u > 0 and u < 1) or (name == "crane" and u > 0) or (name == "drain" and u > 0) then
			CHANGE[name](c, u)
			c.was = u
		end
	end
end

function OpProps.house(house: Instance)
	table.clear(pieces)
	findChanges(house)
	findTower(house)
	findTv(house)
	local lid = house:FindFirstChild("ClawRoof", true)
	local main = if lid and lid:IsA("Model") then lid.PrimaryPart else nil
	hatch = if lid and lid:IsA("Model") and main then gather(lid, main.CFrame.Position) else nil
	burstAt = nil
	for name, c in changes do -- as it is before the step is won
		CHANGE[name](c, 0)
	end
	for _, target in OpRules.targets() do
		local info = OpRules.info(target.n) :: OpRules.Info
		local name = info.def.model
		local model = if name then house:FindFirstChild(if info.def.count > 1 then name .. info.index else name, true) else nil
		if not model or not model:IsA("Model") then
			continue
		end
		local lamp, head = model:FindFirstChild("Lamp", true), model:FindFirstChild("Head", true)
		local p = gather(model, target.position)
		p.lamp = if lamp and lamp:IsA("BasePart") then lamp else nil
		if head and head:IsA("BasePart") then
			local turns: { [BasePart]: CFrame } = { [head] = CFrame.identity }
			for _, d in head:GetDescendants() do
				if d:IsA("BasePart") then
					turns[d] = head.CFrame:ToObjectSpace(d.CFrame)
				end
			end
			p.head, p.middle = turns, head.CFrame
			-- the second one falls into the claw machine, the others along the shelf they stand on
			p.falls = if info.index == 2 then Vector3.zAxis else Vector3.xAxis * (if info.index == 1 then -1 else 1)
		end
		pieces[target.n] = p
	end
end

function OpProps.leave()
	table.clear(pieces)
	table.clear(changes)
	table.clear(blocks)
	BigMoments.clear()
	tv, hatch, burstAt = nil, nil, nil
end

local function neon(shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	p.Material, p.Anchored, p.CastShadow = Enum.Material.Neon, true, false
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CFrame = PARK
	p.Parent = home
	return p
end

-- Shut or open: plates over a cold thing, or apart over a hot one ----------------------------------------------------------

local WORDS, WORD_TIME, WORD_REST = "CRACK IT!", 1.5, 7

function OpProps.ping(n: number, position: Vector3)
	ctx.Effects.emit("spark", position, nil, rgb(186, 188, 194), 5, true)
	ctx.Audio.at("ShutHit", position)
	local w = told
	if not w then
		local sign = neon()
		sign.Name, sign.Transparency = "ShutSign", 1
		local gui = UiKit.new("BillboardGui", { Name = "Words", Size = UDim2.fromOffset(300, 44), AlwaysOnTop = true, LightInfluence = 0, Enabled = false }, sign)
		local label = UiKit.text(WORDS, { Size = UDim2.fromScale(1, 1) }, gui, "display", 28, CREAM, "Center")
		label.TextStrokeColor3, label.TextStrokeTransparency = rgb(20, 20, 24), 0.2
		w = { sign = sign, at = -math.huge, pings = 0 }
		told = w
	end
	local t = w :: { sign: Part, at: number, pings: number }
	t.pings += 1
	if t.pings >= 3 and clock - t.at > WORD_REST then
		t.pings, t.at = 0, clock
	end
	local target, info = placeOf(n, now), OpRules.info(n)
	if target and info then
		t.sign.CFrame = cfn(target.Position + V3(0, info.def.radius + 3, 0))
	end
end

local function drawArmour(dt: number)
	for _, target in OpRules.targets() do
		local n, info = target.n, OpRules.info(target.n) :: OpRules.Info
		if not ARMOUR[info.def.id] then
			continue
		end
		local open = OpProps.live(n) and info.step == step and attribute("Open") ~= false
		if opened[n] == nil then
			opened[n], ajar[n] = open, if open then 1 else 0
		elseif opened[n] ~= open and not downAt[n] then
			opened[n] = open
			local cf = placeOf(n, now)
			if cf then
				ctx.Audio.at("Clank", cf.Position, { pitch = if open then 1.12 else 0.9 })
				ctx.Effects.emit("puff", cf.Position, nil, if open then rgb(255, 214, 170) else rgb(150, 148, 146), if open then 12 else 5, true)
			end
		end
		local to = if open or downAt[n] then 1 else 0
		local was = ajar[n]
		-- it springs open, and slams
		ajar[n] = if to > was then math.min(to, was + dt / 0.35) else math.max(to, was - dt / 0.16)
		local id = info.def.id
		if (id == "gate" or id == "core") and step >= 2 and not downAt[n] then
			local p = pieces[n]
			show(id, id .. "Armour", cfn(target.position + (if id == "gate" then V3(0, 4, 5.6) else Vector3.zero)), { clock = clock, ajar = ajar[n] })
			if p and id == "core" then -- its heart is part of the map
				local heart = p.model.PrimaryPart
				if heart then
					heart.Material = if ajar[n] > 0.3 then Enum.Material.Neon else Enum.Material.Metal
					heart.Color = rgb(44, 28, 22):Lerp(rgb(255, 150, 72), ajar[n])
					for _, d in heart:GetDescendants() do
						if d:IsA("Light") then
							d.Enabled = ajar[n] > 0.3
						end
					end
				end
			end
		end
	end
	local w = told
	if w then
		local gui = w.sign:FindFirstChild("Words")
		if gui then
			(gui :: any).Enabled = clock - w.at < WORD_TIME
		end
	end
end

local function openness(part: string): number -- of this part of the boss, 0 = shut
	for _, target in OpRules.targets() do
		local info = OpRules.info(target.n)
		if info and info.def.part == part and OpProps.live(target.n) then
			return ajar[target.n] or 0
		end
	end
	return 0
end

local function drawPiece(n: number, p: Piece)
	local broke = downAt[n]
	if broke then
		local lid = hatch
		if lid and p.falls == Vector3.zAxis then
			plunge(p, lid.middle.Position, clock - broke)
		elseif p.falls then
			topple(p, p.falls, clock - broke)
		else
			dress(p, "gone")
		end
		return
	end
	dress(p, "up")
	if (p.middle.Position - eye).Magnitude > 320 then
		return
	end
	local head, lamp = p.head, p.lamp
	if head then
		local at = p.middle * CFrame.Angles(0, math.sin(clock * 0.7 + n) * 0.55, 0) -- looking for you
		for part, off in head do
			part.CFrame = at * off
		end
	end
	if lamp then
		lamp.Color = if OpProps.live(n) and math.sin(clock * 9 + n) > 0 then rgb(255, 220, 170) else rgb(255, 60, 44)
	end
end

-- Warnings: every attack shows where and when --------------------------------------------------------------------------

local function ring(at: CFrame, radius: number, thick: number, color: Color3, count: number, clear: number?) -- flat in the frame's XZ
	local long = math.max(2 * pi * radius / count * 0.62, 0.2)
	for i = 1, count do
		if used >= SEGMENTS then
			return
		end
		used += 1
		local p = segments[used]
		if not p then
			p = neon()
			segments[used] = p
		end
		p.Size, p.Color, p.Transparency = V3(thick, thick, long), color, clear or 0
		p.CFrame = at * CFrame.Angles(0, i / count * 2 * pi, 0) * cfn(radius, 0, 0)
	end
end

local function beam(cf: CFrame, size: Vector3, color: Color3, clear: number)
	if used < SEGMENTS then
		used += 1
		local p = segments[used] or neon()
		segments[used] = p
		p.Size, p.Color, p.Transparency, p.CFrame = size, color, clear, cf
	end
end

-- The reach of Rexy's tail: everything beside and behind him (his +Z), between two heights. `turn` 0 = straight behind
local function arc(at: CFrame, y: number, radius: number, wide: number, thick: number, color: Color3, count: number, clear: number)
	local long = 2 * wide * radius / count * 0.7
	for i = 1, count do
		beam(at * CFrame.Angles(0, wide * (2 * (i - 0.5) / count - 1), 0) * cfn(0, y, radius), V3(long, thick, thick), color, clear)
	end
end

local WHIP = 0.34 -- seconds the blow takes
local function drawSweep(a: Attack, left: number, u: number, color: Color3)
	local at = OpRules.boss(now)
	if not at or left < -WHIP * 1.6 then
		return
	end
	local wide = math.acos(math.clamp(-a.radius / a.range, -1, 1))
	local middle = (a.low + a.high) / 2
	if left > 0 then
		arc(at, a.low, a.range, wide, 1.1, color, 22, 0)
		arc(at, a.high, a.range, wide, 1.1, color, 22, 0)
		arc(at, middle, a.range * (0.35 + 0.65 * (u * 1.6 % 1)), wide, 0.7, HOT, 16, 0.45)
		for i = -3, 3 do -- a fence round it, and rails back to him
			local turn = at * CFrame.Angles(0, wide * i / 3, 0)
			beam(turn * cfn(0, middle, a.range), V3(0.8, a.high - a.low, 0.8), color, 0.15)
			beam(turn * cfn(0, middle, a.range * 0.6), V3(0.7, 0.7, a.range * 0.7), color, 0.5)
		end
	else -- here it comes
		local k = -left / WHIP
		for i = 0, 11 do
			local late = k - i * 0.045
			if late > 0 and late < 1 then
				local turn = at * CFrame.Angles(0, wide * (late * 2 - 1), 0)
				for row = -2, 2 do -- streaks of air
					beam(turn * cfn(0, middle + row * 8, a.range * (0.68 - math.abs(row) * 0.05)), V3(3, 0.5, a.range * 0.55), CREAM, 0.5 + i * 0.04)
				end
			end
		end
	end
end

local function facing(at: Vector3, to: Vector3): CFrame -- a ring there looks at `to`
	local d = to - at
	return if d.Magnitude < 0.1 or math.abs(d.Unit.Y) > 0.99 then cfn(at) else CFrame.lookAt(at, to) * CFrame.Angles(pi / 2, 0, 0)
end

local function sourceOf(a: Attack): Vector3
	local at = if a.n > 0 then placeOf(a.n, now) else nil
	return if at then at.Position else OpRules.mouth(now) or a.pos or eye
end

local function lands(a: Attack, from: Vector3, me: Vector3)
	if a.kind == "stomp" then
		local at = a.pos or from
		ctx.Effects.kick(0.7 * math.clamp(1 - (at - me).Magnitude / 200, 0, 1))
		ctx.Effects.emit("puff", at + V3(0, 3, 0), nil, rgb(236, 220, 190), 14, true)
		ctx.Audio.at("Stomp", at)
	elseif a.kind == "sweep" then
		local at = a.pos or from
		ctx.Effects.kick(0.5 * math.clamp(1 - (at - me).Magnitude / 160, 0, 1))
		ctx.Audio.at("TailSweep", at + V3(0, 29, 0))
	elseif a.kind == "bite" then
		ctx.Effects.kick(0.3 * math.clamp(1 - (from - me).Magnitude / 80, 0, 1))
		ctx.Audio.at("Bite", from)
	else
		ctx.Effects.pop(from, a.radius + 2, CREAM, 0.15)
		ctx.Effects.emit("puff", from, nil, CREAM, 6)
	end
end

local function unmark(a: Attack)
	if a.ball then
		a.ball:Destroy()
		a.ball = nil
	end
end

local function drawAttack(a: Attack, dt: number): boolean -- true: still something to see
	local left = a.at - now
	if left > 0 and a.n > 0 and downAt[a.n] then
		return false -- it broke before it could
	end
	local u = math.clamp((now - a.start) / math.max(a.at - a.start, 0.1), 0, 1)
	local color = if left < 0.3 and math.floor(now * 16) % 2 == 0 then HOT elseif u > 0.5 then ANGRY else DANGER
	local from = sourceOf(a)
	local mine: CFrame? = ctx.Pilot.cframe()
	local me = if mine then mine.Position else eye
	local pos = a.pos or from
	if left > 0 then
		local near = if a.kind == "aimed"
			then (a.slot == ctx.Pilot.slot or (pos - me).Magnitude < a.radius + 30)
			else (pos - me).Magnitude < math.max(a.range, a.radius) + 30
		a.beep -= dt
		if a.beep <= 0 and near then -- quicker and quicker
			a.beep = math.max(0.1, left * 0.32)
			ctx.Audio.at("RocketWarning", from, { pitch = 0.8 + u * 0.4 })
		end
		local ball = a.ball
		if ball and a.kind ~= "stomp" and a.kind ~= "sweep" then -- it swells where the shot will come from
			ball.Size, ball.Color, ball.CFrame = Vector3.one * ((a.radius * 0.4 + 1.5) * (0.3 + u * 0.9)), color, cfn(from)
		end
	elseif not a.done then
		a.done = true
		unmark(a)
		lands(a, from, me)
	end
	if a.kind == "sweep" then
		drawSweep(a, left, u, color)
	elseif a.kind == "stomp" then
		if left > 0 then
			local p = disc or neon(Enum.PartType.Cylinder)
			disc, discUsed = p, true
			p.Size, p.Color, p.Transparency = V3(0.5, a.range * 2, a.range * 2), color, 0.74 - 0.2 * u
			p.CFrame = cfn(pos + V3(0, 0.6, 0)) * CFrame.Angles(0, 0, pi / 2)
			ring(cfn(pos + V3(0, 1, 0)), a.range, 1.4, color, 32)
			ring(cfn(pos + V3(0, 1.2, 0)), math.max(a.range * u, 2), 1, HOT, 20)
		else
			local out = -left * a.speed -- the wave itself: as high as it hurts
			if out < a.range then
				for i = 1, 2 do
					ring(
						cfn(pos + V3(0, a.high * (i - 0.5) / 2, 0)),
						math.max(out, 2),
						a.high * 0.3,
						rgb(255, 226, 150),
						26,
						0.25 + 0.5 * out / a.range
					)
				end
			end
		end
	elseif left > 0 then
		if a.kind == "ring" then
			ring(cfn(from), 7 + 9 * u, 1, color, 20)
			ring(cfn(from), 7 + 9 * (u * 2 % 1), 0.5, HOT, 16, 0.3)
		elseif a.kind == "bite" then -- the jaws shut here: be somewhere else
			ring(facing(pos, eye), a.radius * (1.6 - 0.6 * u), 1.4, color, 20)
			ring(cfn(pos), a.radius * (1.6 - 0.6 * u), 1, color, 20)
		elseif a.pos then
			ring(facing(pos, eye), a.radius + 1 + 9 * (1 - u), 0.8, color, 14)
		end
	end
	return left > -2
end

local function doing(kind: string): number? -- how far this attack of the boss is, 0..1; above 1: seconds since, plus one
	for _, a in attacks do
		if a.kind == kind and a.n == 0 then
			return if now < a.at then math.max((now - a.start) / math.max(a.at - a.start, 0.1), 0) else 1 + now - a.at
		end
	end
	return nil
end

-- The stars ---------------------------------------------------------------------------------------------------------------

local function letGo(l: Load)
	if l.string then
		l.string:Destroy()
		l.string = nil
	end
end

local function tie(l: Load, a: Vector3, b: Vector3)
	local s: BasePart = l.string or neon()
	if not l.string then
		s.Material, s.Color = Enum.Material.SmoothPlastic, CREAM
		l.string = s
	end
	local d = b - a
	s.Size = V3(0.22, 0.22, math.max(d.Magnitude, 0.1))
	s.CFrame = if d.Magnitude > 0.05 then CFrame.lookAt(a, b) + d / 2 else cfn(a)
end

-- What is brought: on a string behind and below its plane, one after the other, or hanging in the air
local function drawLoads(kind: string, dt: number)
	local ends: { [number]: Vector3 } = {} -- slot -> the end of its string
	for i, l in loads do
		local slot = carrier(i)
		local plane: CFrame? = if slot > 0 then ctx.RemotePlanes.pose(slot) else nil
		if plane then
			local from = ends[slot] or plane * V3(0, -2, 3)
			local rest = from - (plane.LookVector * 0.55 + V3(0, 0.85, 0)).Unit * STRING
			local at = l.at
			-- it trails: a little late, and never further away than the string is long
			local to = if at and (at - from).Magnitude < 60 then at:Lerp(rest, 1 - math.exp(-6 * dt)) else rest
			local d = to - from
			if d.Magnitude > STRING then
				to = from + d.Unit * STRING
			end
			local flat = V3(plane.LookVector.X, 0, plane.LookVector.Z)
			local cf = CFrame.lookAt(to, to + (if flat.Magnitude > 0.05 then flat else Vector3.zAxis))
			show(
				"load" .. i,
				kind .. "Small",
				cf * CFrame.Angles(math.sin(clock * 3 + i) * 0.15, 0, math.sin(clock * 2.3 + i) * 0.2),
				{ clock = clock }
			)
			tie(l, from, to + V3(0, 2, 0))
			l.at, ends[slot] = to, to
			continue
		end
		letGo(l)
		local at = hangs(i)
		l.at = at
		if at then
			local spot = at + V3(0, math.sin(clock * 2 + i) * 1.2, 0)
			local high = if kind == "key" then math.clamp(1 - (clock - l.outAt) / COMES, 0, 1) else 0
			if high > 0 then -- down it comes, under a parachute
				spot += V3(math.sin(clock * 2.2) * 3 * high, 55 * high, 0)
				show("chute", "chute", cfn(spot + V3(0, 8, 0)) * CFrame.Angles(0, 0, math.sin(clock * 2.2) * 0.14), { clock = clock })
			end
			show("load" .. i, kind, cfn(spot) * CFrame.Angles(0, clock * 1.1, 0), { clock = clock })
			ring(facing(spot, eye), 9 + math.sin(clock * 4) * 0.8, 0.5, GOLD, 14, 0.2)
		end
	end
end

local function drawGalleon()
	local boss = OpRules.boss(now)
	local came = bossAt
	if not boss or not came then
		return
	end
	local down: { [string]: number } = {}
	for _, target in OpRules.targets() do
		local info = OpRules.info(target.n) :: OpRules.Info
		local part = info.def.part
		if part and downAt[target.n] then
			down[if info.def.count > 1 then part .. info.index else part] = clock - downAt[target.n]
		end
	end
	local out = math.clamp((clock - came) / COMES, 0, 1)
	boss += V3(0, -60 * (1 - out) ^ 2, 0)
	local plug, sinks = first("plug"), sinksAt
	if sinks and plug then -- round and round, and down
		local u = (clock - sinks) / SINKS
		if u >= 1 then
			return
		end
		local flat = V3(boss.X - plug.X, 0, boss.Z - plug.Z)
		local a = math.atan2(flat.Z, flat.X) + u * u * 24
		local r = flat.Magnitude * (1 - u)
		boss = cfn(plug + V3(math.cos(a) * r, -60 * u ^ 3, math.sin(a) * r)) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -0.4 * u)
	elseif down.Hull then
		boss *= CFrame.Angles(0.1, 0, 0.3 * math.min(down.Hull, 1)) -- soggy
	end
	show("boss", "galleon", boss, { clock = clock, down = down, ajar = openness(if down.Mast then "Hull" else "Mast") })
end

local RUNS, SITS = 1.7, 0.5 -- seconds: back to his place in the hall, and down
local function drawRexy()
	local boss, came = OpRules.boss(now), bossAt
	local last = targetOf("collar3")
	local broke = if last then downAt[last] else nil
	local sleep, sit = first("sleep"), first("sit")
	if not came and sleep then
		boss = CFrame.lookAt(sleep, (sit or sleep) + V3(0, 0, 0.1))
	end
	if not boss then
		return
	end
	local along, down = OpRules.along(now), 0
	local won = if broke then doneAt[3] else nil
	if won and sit and sleep then -- off he goes, in a hurry, and sits where everybody can see him
		local from: CFrame = ranFrom or (boss :: CFrame)
		ranFrom = from
		local u = math.clamp((clock - won) / RUNS, 0, 1)
		local home, way = CFrame.lookAt(sit, V3(sleep.X, sit.Y, sleep.Z)), sit - from.Position
		local far = way.Magnitude
		local heading = if far > 4 then CFrame.lookAt(from.Position, from.Position + way) else home
		local turn = if u < 0.25 then from.Rotation:Lerp(heading.Rotation, u * 4) else heading.Rotation:Lerp(home.Rotation, math.clamp((u - 0.7) / 0.3, 0, 1))
		boss = cfn(from.Position + way * (u * u * (3 - 2 * u))) * turn
		along += if u < 1 then math.min(far, 120) * u else 0
		down = math.clamp((clock - won - RUNS) / SITS, 0, 1) ^ 2
	end
	local sweep = doing("sweep")
	local bite, stomp, bones = doing("bite"), doing("stomp"), doing("aimed")
	local wide = 0
	if bite then
		wide = if bite < 1 then bite else math.max(0, 1 - (bite - 1) * 12)
	elseif bones and bones < 1.4 then
		wide = 0.7 * math.min(bones, 1)
	elseif came and clock - came > 0.4 and clock - came < 2.2 then -- the roar
		wide = math.min((clock - came - 0.4) * 5, 1, (came + 2.2 - clock) * 3)
	end
	show("boss", "rexy", boss :: CFrame, {
		clock = clock,
		wag = if won then down elseif broke then 1 else 0,
		along = along,
		sit = down,
		ajar = openness("Collar"),
		sweep = sweep or 0,
		bite = wide,
		stomp = if stomp then (if stomp < 1 then stomp else math.max(0, 1 - (stomp - 1) * 9)) else 0,
		asleep = if won then 0 elseif broke then 0.35 * math.min(clock - broke, 1) elseif came then math.clamp(1 - (clock - came) / WAKES, 0, 1) else 1,
	})
	BigMoments.eyes(if came then math.clamp((clock - came) * 8, 0, 1) else 0, down)
end

local function drawStars()
	if Layout.map == "Bathroom" then
		local seat, look = first("duckSeat"), first("duckLook")
		if seat then
			local to = if look then V3(look.X, seat.Y, look.Z) else seat + Vector3.zAxis
			show(
				"duck",
				"motherduck",
				CFrame.lookAt(seat, to),
				{
					clock = clock,
					open = math.clamp(1.5 - math.abs(clock - hatAt - 1.2), 0, 1),
					work = if attribute("ShareKind") == "hold" then math.min(held * 8, 1) else 0,
				}
			)
		end
		drawGalleon()
	elseif Layout.map == "Museum" then
		drawRexy()
	end
	for _, target in OpRules.targets() do
		local info = OpRules.info(target.n)
		if info and OpModels.has(info.def.id) and OpProps.live(target.n) then
			local cf = placeOf(target.n, now)
			if cf then
				show("target" .. target.n, info.def.id, cf, { clock = clock })
			end
		end
	end
	-- the egg waits under its glass
	local glass, egg = targetOf("glass"), first("egg")
	if glass and egg and step == 1 and not downAt[glass] then
		show("egg", "egg", cfn(egg) * CFrame.Angles(0, clock * 0.6, 0), { clock = clock })
	end
end

-- General Rook in person: he stands at Op.Crumbs, watches whoever is nearest, and goes when the mission is over ----

local ACTS: { [string]: string } = { cross = "fist", proud = "point", shocked = "shock", scared = "fear", relieved = "ease" }
local GESTURES, HURTS = 4.5, 1.3
local LEAVES = 2.8 -- seconds, all of it
local TURNS, WALK = 0.6, 6 -- seconds to turn round, then studs a second
local GLANCE = { 0.9, 1.75 } -- when it was his fortress, his ship or his dinosaur: once over his shoulder
local WAYS = { V3(1, 0, 0), V3(-1, 0, 0), V3(0.7, 0, 0.7), V3(-0.7, 0, 0.7), V3(0.7, 0, -0.7), V3(-0.7, 0, -0.7), V3(0, 0, -1) }

-- Won or lost, he does not hurry: he turns round and walks off, his hands behind his back
local function leave(beaten: boolean)
	local g = general
	if g.leaves or not g.place then
		return
	end
	g.leaves, g.beaten, g.far = clock, beaten, 0
	for _, way in WAYS do -- where the floor goes on longest
		local wall = Collide.cast(g.feet + V3(0, 9, 0), way * 24, 1)
		local room = if wall then (wall - g.feet - V3(0, 9, 0)).Magnitude - 4 else 20
		local far = 0
		while far + 2 <= room and Collide.cast(g.feet + way * (far + 2) + V3(0, 3, 0), V3(0, -6, 0), 0) do
			far += 2
		end
		if far > g.far then
			g.way, g.far = way, far
		end
	end
end

local function drawGeneral(dt: number)
	local place, g = attribute("Crumbs"), general
	if typeof(place) ~= "Vector3" then
		return
	end
	if g.place ~= place then
		if g.place and step > joined then
			ctx.Effects.emit("puff", g.feet + V3(0, 6, 0), nil, CREAM, 8)
		end
		local floor = Collide.cast(place, V3(0, -16, 0), 0)
		g.place, g.feet = place, if floor then floor else place - V3(0, 7, 0)
		g.leaves, g.gone = nil, false
	end
	local beatenAt = doneAt[number("Steps")]
	if (beatenAt or attribute("State") == "over") and not g.leaves then
		leave(beatenAt ~= nil)
		if beatenAt and clock - beatenAt > 4 then
			g.gone = true
		end
	end
	if g.gone then
		return
	end
	local away = (g.feet - eye).Magnitude
	local near, far = if detail then 380 else 170, if detail then 440 else 210
	if away > far then
		return
	end
	local fade = math.clamp((away - near) / (far - near), 0, 1)
	local leaves = g.leaves
	if leaves then
		local since = clock - leaves
		if since >= LEAVES then
			g.gone = true
			return
		end
		local fort = first("crumbsFort")
		local out = if fort and fort == place then 1.4 else 2.2 -- the fort comes down under him: there the dust takes him sooner
		if since >= out - 0.15 and since - dt < out - 0.15 then
			ctx.Effects.emit("puff", g.feet + g.way * math.min(WALK * (out - TURNS), g.far) + V3(0, 6, 0), nil, SMOKE, 22, true, 2)
		end
		local along = math.min(WALK * math.max(since - TURNS, 0), g.far)
		local turn = (math.atan2(-g.way.X, -g.way.Z) - g.yaw + pi) % (2 * pi) - pi
		local u = math.clamp(since / TURNS, 0, 1)
		local glance = if g.beaten then math.clamp((since - GLANCE[1]) / (GLANCE[2] - GLANCE[1]), 0, 1) else 0
		local side = if g.way:Cross(Vector3.yAxis):Dot(eye - g.feet) > 0 then 1 else -1 -- over the shoulder you are at
		show("general", "general", cfn(g.feet + g.way * along) * CFrame.Angles(0, g.yaw + turn * u * u * (3 - 2 * u), 0), {
			clock = clock,
			act = "leave",
			along = along,
			back = math.sin(glance * pi) * side,
			fade = math.max(fade, math.clamp((since - out) / 0.5, 0, 1)),
			dt = dt,
		})
		return
	end
	local nearest, best = nil :: Vector3?, 260
	for slot = 1, 12 do
		local seat = match:FindFirstChild("Slots") and (match :: any).Slots:FindFirstChild(tostring(slot))
		local user = if seat then seat:GetAttribute("UserId") else 0
		if type(user) == "number" and user > 0 then
			local cf: CFrame? = if slot == ctx.Pilot.slot then ctx.Pilot.cframe() else ctx.RemotePlanes.pose(slot)
			local d = if cf then (cf.Position - g.feet).Magnitude else math.huge
			if cf and d < best then
				nearest, best = cf.Position, d
			end
		end
	end
	local to = (nearest or first("start") or eye) - g.feet
	local turn = (math.atan2(-to.X, -to.Z) - g.yaw + pi) % (2 * pi) - pi
	g.yaw += turn * (1 - math.exp(-3 * dt))
	local spoken, hurt = clock - g.spoke, math.clamp(1 - (clock - g.hurt) / HURTS, 0, 1)
	show("general", "general", cfn(g.feet) * CFrame.Angles(0, g.yaw, 0), {
		clock = clock,
		act = if hurt > 0 then "shock" elseif spoken < GESTURES then ACTS[g.mood] or "stand" else "stand",
		talk = if spoken < math.min(g.length / 16, 4) then math.max(0, math.sin(spoken * 15)) else 0,
		shake = hurt,
		fade = fade,
		dt = dt,
	})
end

-- A chunk that flies off when a boss has had enough for one opening -----------------------------------------------------------

type Chunk = { part: Part, from: Vector3, velocity: Vector3, spin: Vector3, size: Vector3, at: number }
local CHUNKS, CHUNK_TIME, CHUNK_FALL = 3, 1.5, 70
local LOOKS: { [string]: { Color3 } } = { -- by the id of what it breaks off
	gate = { rgb(196, 152, 98), rgb(222, 184, 132) }, -- cardboard
	core = { rgb(92, 84, 84), rgb(255, 150, 72) }, -- metal and glow
	mast = { rgb(112, 76, 50), rgb(96, 94, 92) }, -- wood and iron
	hull = { rgb(112, 76, 50), rgb(96, 94, 92) },
	collar = { rgb(240, 228, 200), GOLD }, -- bone and brass
	light = { rgb(196, 60, 48), rgb(240, 236, 226) }, -- toy towers
	turret = { rgb(196, 60, 48), rgb(222, 184, 132) },
	boat = { rgb(70, 150, 214), rgb(255, 246, 226) },
	cannon = { rgb(120, 92, 70), GOLD },
	alarm = { rgb(214, 62, 48), rgb(240, 236, 226) },
}
local chunks: { Chunk } = {}

local function solid(name: string, shape: Enum.PartType?): Part
	local p = neon(shape)
	p.Name, p.Material = name, Enum.Material.SmoothPlastic
	return p
end

local function drawChunks()
	for _, c in chunks do
		local t = clock - c.at
		if t < CHUNK_TIME then
			local left = math.min((CHUNK_TIME - t) * 4, 1) -- gone before it could lie about
			c.part.Size = c.size * math.max(left, 0.05)
			c.part.CFrame = cfn(c.from + c.velocity * t - V3(0, CHUNK_FALL / 2 * t * t, 0)) * CFrame.Angles(c.spin.X * t, c.spin.Y * t, c.spin.Z * t)
		elseif c.at > 0 then
			c.at, c.part.CFrame = -math.huge, PARK
		end
	end
end

-- Golden toys: a little golden bear, that glints when you are near ------------------------------------------------------------

type Bear = { balls: { Part }, at: Vector3?, glint: number }
local GOLDEN, GOLDEN_FAR, GOLDEN_NEAR = { "Golden", "Golden2", "Golden3" }, 260, 90
local BEAR = { -- where a ball sits, and how wide it is
	{ V3(0, -0.6, 0), 3.6 },
	{ V3(0, 1.9, 0), 2.8 },
	{ V3(-1.1, 3.1, 0), 1.2 },
	{ V3(1.1, 3.1, 0), 1.2 },
	{ V3(0, 1.6, -1.2), 1.1 },
}
local bears: { Bear } = {}

local function drawGolden(dt: number)
	for i, key in GOLDEN do
		local place = if on then attribute(key) else nil
		local at: Vector3? = if typeof(place) == "Vector3" and (place - eye).Magnitude < GOLDEN_FAR then place else nil
		local bear: Bear? = bears[i]
		if at and not bear then
			local new: Bear = { balls = {}, at = nil, glint = 0 }
			for k in BEAR do
				local ball = solid("GoldenToy", Enum.PartType.Ball)
				ball.Material, ball.Color, ball.Reflectance = Enum.Material.Metal, GOLD, 0.25
				ball.Size = Vector3.one * (BEAR[k][2] :: number)
				new.balls[k] = ball
			end
			bears[i], bear = new, new
		end
		if at and bear then
			local cf = cfn(at + V3(0, math.sin(clock * 2 + i) * 0.6, 0)) * CFrame.Angles(0, clock * 1.4, 0)
			for k, ball in bear.balls do
				ball.CFrame = cf * cfn(BEAR[k][1] :: Vector3)
			end
			bear.glint -= dt
			if bear.glint <= 0 and (at - eye).Magnitude < GOLDEN_NEAR then
				bear.glint = 0.8
				ctx.Effects.emit("glitter", at, nil, GOLD, 5)
			end
		elseif bear and bear.at then
			for _, ball in bear.balls do
				ball.CFrame = PARK
			end
		end
		if bear then
			bear.at = at
		end
	end
end

-- Twists: what the server's planes do, seen here --------------------------------------------------------------------------------

-- Slot -> its model as we made it small, and where its propellers then sit: RemotePlanes turns them round where they were
type Small = { model: Model, hubs: { { joint: Motor6D, at: Vector3 } } }
local small: { [number]: Small } = {}

local function drawSizes(twist: string?)
	if Twist.size(twist, 2) == 1 and next(small) == nil then
		return
	end
	local slots = match:FindFirstChild("Slots")
	for slot = 1, 12 do
		local seat = slots and slots:FindFirstChild(tostring(slot))
		local size = if seat then Twist.size(twist, seat:GetAttribute("Team") :: any) else 1
		local model: Model? = ctx.RemotePlanes.model(slot)
		local s: Small? = small[slot]
		if s and s.model ~= model then -- it was built anew
			small[slot], s = nil :: any, nil
		end
		if size ~= 1 and model and not s then
			model:ScaleTo(size)
			local new: Small = { model = model, hubs = {} }
			for _, d in if model.PrimaryPart then model.PrimaryPart:GetChildren() else {} do
				if d:IsA("Motor6D") and d:GetAttribute("Spin") then
					table.insert(new.hubs, { joint = d, at = d.C0.Position })
				end
			end
			small[slot], s = new, new
		elseif size == 1 and s then
			s.model:ScaleTo(1)
			small[slot], s = nil :: any, nil
		end
		for _, hub in if s then s.hubs else {} do
			hub.joint.C0 = hub.joint.C0.Rotation + hub.at
		end
	end
end

-- Targets are hit in a wider ring on Easy, and when nobody has hit anything for a while; the server counts the same
local helped: { any } = {}
local function drawMercy()
	local more = if on then number("Mercy") else 0
	more = math.clamp(more, 1, 2)
	if on then
		OpRules.grow(number("Level"), more)
	end
	for _, aim in helped do
		aim.grow = nil
	end
	table.clear(helped)
	if more > 1 then
		for _, target in OpRules.targets() do
			local aim = ctx.Things.aim(target.n)
			if aim then
				aim.grow = more
				table.insert(helped, aim)
			end
		end
	end
end

local function drawTwist()
	local twist = if on then attribute("Twist") else nil
	drawSizes(twist)
	local state = ctx.Pilot.state
	if twist == "turbo" and state then
		state.boost = 1 -- as the server counts it
	end
end

-- Once a frame ------------------------------------------------------------------------------------------------------------

local function reset()
	table.clear(downAt)
	table.clear(wasLive)
	for _, a in attacks do
		unmark(a)
	end
	table.clear(attacks)
	for key in table.clone(props) do
		remove(key)
	end
	for i = 1, CARRIED do
		local l = loads[i]
		if l then
			letGo(l)
		end
		loads[i] = { at = nil, string = nil, outAt = -math.huge }
	end
	for _, p in pieces do
		dress(p, "up")
	end
	for _, b in blocks do
		if burstAt then
			b.piece.state = "gone" -- also when it was still in the air
		end
		dress(b.piece, "up")
	end
	general.place, general.leaves, general.gone = nil, nil, false
	general.spoke, general.hurt = -math.huge, -math.huge
	if hatch then
		dress(hatch, "up")
	end
	if tv then
		tv.at = -math.huge
	end
	burstAt = nil
	table.clear(ajar)
	table.clear(opened)
	held = 0
	if blocker then
		blocker:Destroy()
		blocker = nil
	end
	if told then
		told.at, told.pings = -math.huge, 0
	end
	for _, c in chunks do
		c.at, c.part.CFrame = -math.huge, PARK
	end
	BigMoments.clear()
	table.clear(doneAt)
	step, joined, bossAt, sinksAt, hatAt, ranFrom = 0, 0, nil, nil, -math.huge, nil
end

local function follow()
	local latest = math.max(1, number("Step"))
	if step == 0 then
		joined = latest
	end
	if latest ~= step then
		step = latest
		if step == 3 and not bossAt then
			bossAt = if joined == 3 then clock - LONG_AGO else clock
		end
	end
	for k = 1, step - 1 do
		doneAt[k] = doneAt[k] or clock - LONG_AGO
	end
	for _, target in OpRules.targets() do
		local n = target.n
		local share = health(target.id)
		local broke = downAt[n]
		if share and share > 0 then
			wasLive[n] = true
			if broke and clock - broke > 1.5 then -- the news beats the attribute, but not for long
				downAt[n] = nil :: any
			end
		elseif not broke and (share == 0 or (OpRules.info(n) :: OpRules.Info).step < step) then
			downAt[n] = if wasLive[n] then clock else clock - LONG_AGO -- broken before we came
			if wasLive[n] then
				general.hurt = clock
			end
		end
	end
end

function OpProps.step(dt: number)
	clock += dt
	now = workspace:GetServerTimeNow()
	op = match:FindFirstChild("Op")
	local camera = workspace.CurrentCamera
	if camera then
		eye = camera.CFrame.Position
	end
	local name = attribute("Id")
	local operation = OpRules.current()
	on = operation ~= nil and operation.id == name and match:GetAttribute("Mode") == "Op"
	local id = if on then `{name}|{match:GetAttribute("MatchId")}` else ""
	if id ~= running then
		running = id
		reset()
	end
	used, discUsed = 0, false
	for _, p in props do
		p.seen = false
	end
	if on then
		follow()
		drawArmour(dt)
		drawStars()
		drawHold(dt)
		drawGeneral(dt)
		drawChanges()
		drawTower(dt)
		drawTv()
		drawHatch()
		local item = attribute("Item")
		if type(item) == "string" and OpModels.has(item) then
			drawLoads(item, dt)
		else
			for _, l in loads do
				letGo(l)
			end
		end
		for n, p in pieces do
			drawPiece(n, p)
		end
		for i = #attacks, 1, -1 do
			if not drawAttack(attacks[i], dt) then
				unmark(attacks[i])
				table.remove(attacks, i)
			end
		end
	end
	drawChunks()
	drawGolden(dt)
	drawTwist()
	drawMercy()
	for key, p in table.clone(props) do
		if not p.seen then
			remove(key)
		end
	end
	for i = used + 1, #segments do
		segments[i].CFrame = PARK
	end
	if disc and not discUsed then
		disc.CFrame = PARK
	end
end

-- News --------------------------------------------------------------------------------------------------------------------

local function positive(v: any, other: number): number
	return if type(v) == "number" and v > 0 and v < 1e4 then v else other
end

local ON: { [string]: (any) -> () } = {}

function ON.attack(data)
	if type(data.at) ~= "number" or type(data.kind) ~= "string" or data.at < workspace:GetServerTimeNow() - 0.5 or #attacks >= MOST then
		return
	end
	table.insert(attacks, {
		kind = data.kind,
		n = if type(data.n) == "number" then data.n else 0,
		start = if type(data.start) == "number" then data.start else data.at - 1,
		at = data.at,
		pos = if typeof(data.pos) == "Vector3" then data.pos else nil,
		slot = if type(data.slot) == "number" then data.slot else 0,
		radius = positive(data.radius, 4),
		range = positive(data.range, 40),
		speed = positive(data.speed, 45),
		high = positive(data.high, 18),
		low = positive(data.low, 0),
		done = false,
		ball = neon(Enum.PartType.Ball),
		beep = 0,
	})
end

function ON.item(data)
	local l = if type(data.i) == "number" then loads[data.i] else nil
	if data.what == "out" and l then
		l.outAt = clock
	elseif data.what == "brought" then
		hatAt = clock
		if typeof(data.pos) == "Vector3" then
			ctx.Effects.emit("glitter", data.pos, nil, GOLD, 18, true)
			ctx.Effects.chips("stars", data.pos, { GOLD, HOT }, 12, { speed = 0.8 })
		end
	elseif data.what == "taken" and data.slot == ctx.Pilot.slot then
		ctx.Haptics.pulse("medium")
	end
end

local function spare(): number -- a free one, or the one that flew off longest ago
	local best = 1
	for i = 1, CHUNKS do
		if not chunks[i] then
			return i
		elseif chunks[i].at < chunks[best].at then
			best = i
		end
	end
	return best
end

function ON.chunk(data)
	local info = if type(data.n) == "number" then OpRules.info(data.n) else nil
	local pos: Vector3? = if typeof(data.pos) == "Vector3" then data.pos else nil
	if not info or not pos then
		return
	end
	local look = LOOKS[string.gsub(info.def.id, "%d+$", "")] or LOOKS.gate
	local small = data.small == true -- half its health is gone: a bit of it
	local turn = clock * 2.4 % (2 * pi) -- another way every time
	for i = 1, if detail and not small then CHUNKS else 1 do
		local k = if small then spare() else i
		local c = chunks[k] or { part = solid("Chunk"), from = pos, velocity = pos, spin = pos, size = pos, at = 0 }
		chunks[k] = c
		local way = turn + i * 2.1
		c.from, c.at = pos, clock
		c.velocity = V3(math.cos(way) * 26, if i == 1 then 44 else 32, math.sin(way) * 26)
		c.spin = V3(5 + i, 3, 4 - i * 2)
		c.size = if small then V3(3.6, 2.6, 1.6) elseif i == 1 then V3(9, 6, 3) else V3(4.5, 3, 2)
		c.part.Color = look[(i - 1) % #look + 1]
	end
	ctx.Effects.emit("puff", pos, nil, look[1], if small then 5 else 14, true)
	ctx.Effects.chips("bricks", pos, look, if small then 6 else 14, { important = true })
	ctx.Audio.at("Clank", pos, { pitch = 0.7 })
	local mine: CFrame? = ctx.Pilot.cframe()
	if mine and not small then
		ctx.Effects.kick(0.5 * math.clamp(1 - (pos - mine.Position).Magnitude / 200, 0, 1))
	end
	general.hurt = clock
end

function ON.golden(data)
	if typeof(data.pos) == "Vector3" then
		ctx.Effects.emit("glitter", data.pos, nil, GOLD, 18, true)
		ctx.Effects.chips("stars", data.pos, { GOLD, HOT }, 12, { speed = 0.8 })
	end
end

function ON.stepDone(data)
	if type(data.step) == "number" then
		doneAt[data.step], general.hurt = clock, clock
	end
	if data.payoff == "galleon" then
		bossAt = clock -- it makes its entrance while everybody watches
	elseif data.payoff == "wake" then
		bossAt = clock + 2.9 -- not before the last lamp is out
	elseif data.payoff == "drain" then
		sinksAt = sinksAt or clock
	end
end

function ON.beat(data)
	if data.id == "tower" and typeof(data.pos) == "Vector3" then
		burst(data.pos, -Vector3.zAxis) -- they start at the front window
	end
end

function ON.line(data)
	if type(data.text) ~= "string" then
		return
	end
	general.mood, general.length, general.spoke = tostring(data.mood), #data.text, clock
	if tv then
		tv.text, tv.at = data.text, clock
		tv.words.Text = data.text
	end
end

function OpProps.news(data: any)
	local fn = if on and type(data.state) == "string" then ON[data.state] else nil
	if fn then
		fn(data)
	end
end

function OpProps.quality(fine: boolean)
	if fine ~= detail then
		detail = fine
		for key in table.clone(props) do
			remove(key)
		end
	end
end

function OpProps.init(context: { [string]: any }, state: Instance, folder: Folder)
	ctx, match, home = context, state, folder
	BigMoments.init(context, folder)
	reset()
end

function OpProps.stats(): { [string]: number }
	local shown, strings = 0, 0
	for _ in props do
		shown += 1
	end
	for _, l in loads do
		strings += if l.string then 1 else 0
	end
	return { props = shown, strings = strings, attacks = #attacks, segments = #segments, rings = used }
end

return OpProps
