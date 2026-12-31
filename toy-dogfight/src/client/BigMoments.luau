--!strict
-- The three moments people film (docs/OPS.md 8, gaming review 10). Everything is worked out from the seconds since the step was won: nothing is
-- simulated, so whoever joins late sees the end of it. Part of OpProps, which calls it; the sounds are in Sounds.Payoffs.
--   BigMoments.fort(parts, home, s)    the fort comes down in stages: left tower, right tower, and the keep at half speed. Its boxes stay lying
--   BigMoments.pour(way, s, fine, post?)           the net bursts: balls down the aisle, General Rook watches from his post, turns away and is gone
--   BigMoments.drain(plug, s)          the whirlpool; silence; one glug; his hat
--   BigMoments.lamp(i, count, s): number   0..1: the lamps of the hall go out one by one, the nearest to him last
--   BigMoments.relight(i, count, s): number   and come on again when he is a good dog
--   BigMoments.night(s?)               how dark the picture is meanwhile, nil = not at all
--   BigMoments.eyes(open, tame)        0..1 the eyes of the sleeping one; tame: gold, not red
--   BigMoments.clear()                 everything away
local Lighting = game:GetService("Lighting")

local GeneralModel = require(game:GetService("ReplicatedStorage").Shared.GeneralModel)
local OpModels = require(script.Parent.OpModels)
local Soft = require(game:GetService("ReplicatedStorage").Shared.Soft)
local Rounds = require(game:GetService("ReplicatedStorage").Shared.Config.Rounds)

local V3, cfn, angles, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local PARK = cfn(0, 4700, 0)
local TAU = math.pi * 2

local SLOW = { at = 1.3, last = 1, rate = 0.5 } -- half speed while the keep falls and the net bursts
local G = 34
local FALLS: { [string]: number } = { left = 0.25, right = 0.8, keep = 1.35 } -- when each part of the fort goes
local BALLS = { 170, 52 } -- fine, plain
local WIDE = 7.6 -- of a ball
local COLORS = { rgb(236, 92, 82), rgb(240, 186, 66), rgb(104, 196, 150), rgb(88, 160, 226), rgb(160, 124, 212), rgb(244, 232, 206) }
local GONE = 6 -- the ship is down
local GLUG = 7
local HAT = 5 -- times the size of his own

local BigMoments = {}

local ctx: { [string]: any } = {}
local home: Instance? = nil
local heap: { Part } = {}
local watcher: { rig: OpModels.Rig, at: number }? = nil
local pool: { foam: { Part }, dark: { Part }, bubble: Part, hat: { { part: BasePart, off: CFrame } } }? = nil
local grade: ColorCorrectionEffect? = nil
local coals: { BasePart } = {}
local skull: Instance? = nil
local last: { [string]: number } = {} -- what was already heard and felt

local function smooth(u: number): number
	local k = math.clamp(u, 0, 1)
	return k * k * (3 - 2 * k)
end

-- Once, when s passes `at`; never for somebody who comes later
local function cue(name: string, s: number, at: number): boolean
	local before = last[name] or 0
	last[name] = s
	return before < at and s >= at and s - at < 0.5
end

local function near(at: Vector3, reach: number): number
	local camera = workspace.CurrentCamera
	return if camera then math.clamp(1 - (camera.CFrame.Position - at).Magnitude / reach, 0, 1) else 0
end

local function part(shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape, p.Size, p.Color, p.Material = shape, size, color, material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.CFrame = PARK
	p.Parent = home
	return p
end

local function show(s: number): number -- the time things move by: half speed for a second
	local over = math.clamp(s - SLOW.at, 0, SLOW.last)
	return s - over * (1 - SLOW.rate)
end

-- A number between 0 and 1 that is always the same for the same i
local function dice(i: number, salt: number): number
	local v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453
	return v - math.floor(v)
end

-- Toy Raid ------------------------------------------------------------------------------------------------------------------

function BigMoments.fort(parts: { BasePart }, at: { CFrame }, clear: { number }, s: number)
	local low: number, high: number = math.huge, -math.huge
	local left: number, right: number = 1e6, -1e6
	for _, cf in at do
		local p = cf.Position
		low = math.min(low, p.Y) :: number
		high = math.max(high, p.Y) :: number
		left = math.min(left, p.X) :: number
		right = math.max(right, p.X) :: number
	end
	local middle, half, tall = (left + right) / 2, math.max((right - left) / 2, 1), math.max(high - low, 1)
	local w: number = show(s)
	for i, one in parts do
		local from = at[i]
		local p = from.Position
		local side: number = (p.X - middle) / half
		local first: number = if side < -0.36 then FALLS.left elseif side > 0.36 then FALLS.right else FALLS.keep
		local t = w - first - (1 - (p.Y - low) / tall) * 0.45 -- the top goes first
		one.Transparency = clear[i]
		if s <= 0 then
			one.CFrame = from
		elseif t <= 0 then -- it knows
			local shake = 0.35 * smooth(s / 0.3)
			one.CFrame = from + V3(math.sin(s * 61 + i) * shake, 0, math.cos(s * 53 + i * 2) * shake)
		else
			local size = one.Size
			local rest = low - 3 + math.min(size.X, size.Y, size.Z) / 2 + dice(i, 1) * 5
			local up = 4 + dice(i, 2) * 14
			local down = math.max(p.Y - rest, 0)
			local lands = (up + math.sqrt(up * up + 4 * G * down)) / (2 * G)
			local k = math.min(t, lands)
			local after = t - lands
			local hop = if after > 0 and after < 0.45 then math.sin(after / 0.45 * math.pi) * 2.2 * dice(i, 3) else 0
			local out = V3(side * 16 + (dice(i, 4) - 0.5) * 14, 0, dice(i, 5) * 34) * (k / math.max(lands, 0.1)) -- towards you
			local turn = k / math.max(lands, 0.1)
			one.CFrame = cfn(p.X + out.X, p.Y + up * k - G * k * k + hop, p.Z + out.Z)
				* angles((dice(i, 6) - 0.35) * 1.9 * turn, (dice(i, 7) - 0.5) * 2 * turn, (dice(i, 8) - 0.5) * 1.6 * turn)
				* from.Rotation
		end
	end
	local foot = V3(middle, low + 4, if #at > 0 then at[1].Position.Z else 0)
	for name, x in { left = -0.7, right = 0.7, keep = 0 } :: { [string]: number } do
		local when = FALLS[name] + 1.1
		if cue("fort" .. name, w, when) then
			local spot = foot + V3(x * half, 0, 14)
			ctx.Effects.emit("puff", spot, nil, rgb(226, 206, 172), if name == "keep" then 26 else 16, true, 2)
			ctx.Effects.chips(
				"bricks",
				spot + V3(0, 8, 0),
				{ rgb(196, 150, 96), rgb(214, 78, 66), rgb(238, 190, 74) },
				16,
				{ dir = Vector3.yAxis, spread = 0.7, important = true }
			)
			ctx.Effects.kick((if name == "keep" then 0.55 else 0.3) * near(spot, 420))
		end
	end
end

local lengths: { number } = {}
local path: { Vector3 }? = nil
local long = 0
local function along(way: { Vector3 }, d: number): (Vector3, Vector3) -- place and direction, flat
	if path ~= way then
		path, long = way, 0
		table.clear(lengths)
		for i = 2, #way do
			lengths[i] = (way[i] - way[i - 1]).Magnitude
			long += lengths[i]
		end
	end
	local left = math.max(d, 0)
	for i = 2, #way do
		if left <= lengths[i] or i == #way then
			local a, b = way[i - 1], way[i]
			local flat = V3(b.X - a.X, 0, b.Z - a.Z)
			return a:Lerp(b, math.min(left / lengths[i], 1)), if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		end
		left -= lengths[i]
	end
	return way[1], Vector3.zAxis
end

-- `post`: where the General stands meanwhile (as Layout.Op.crumbs, 7 over the floor)
function BigMoments.pour(way: { Vector3 }, s: number, fine: boolean, post: Vector3?)
	if s <= 0 then
		for _, ball in heap do
			ball:Destroy()
		end
		table.clear(heap)
		if watcher then
			watcher.rig.remove()
			watcher = nil
		end
		return
	end
	along(way, 0)
	local count = if fine then BALLS[1] else BALLS[2]
	for i = #heap + 1, count do
		heap[i] = part(Enum.PartType.Ball, Vector3.one * WIDE * (0.8 + dice(i, 9) * 0.45), COLORS[i % #COLORS + 1])
	end
	local w = show(s)
	local places: { CFrame } = {}
	for i = 1, count do
		-- the first ones out run furthest
		local rank = (i - 0.5) / count
		local start = SLOW.at + 0.05 + rank * 2.1 + dice(i, 10) * 0.3
		local goal = long * (0.98 - rank * 0.68 + (dice(i, 11) - 0.5) * 0.06)
		local time = 1.1 + goal / long * 2.1
		local u = (w - start) / time
		if u <= 0 then
			places[i] = PARK
			continue
		end
		local k = math.min(u, 1)
		local go = 1 - (1 - k) ^ 2.2
		local p, dir = along(way, goal * go)
		local width = (dice(i, 12) - 0.5) * 2 * (6 + 17 * math.min(go * 2, 1))
		local size = heap[i].Size.X
		local layer = if i % 5 == 0 then size * 0.72 else 0 -- some lie on others
		local floor = size / 2 + layer
		local bounce = math.abs(math.sin(k * (5 + i % 4) * math.pi)) * 9 * (1 - k) ^ 1.6
		local x = p + dir:Cross(Vector3.yAxis) * width
		places[i] = cfn(x.X, math.max(p.Y - 3, 0) * (1 - smooth(go * 1.4)) + floor + bounce, x.Z) * angles(-go * goal / size * 2, i, 0)
	end
	for i = count + 1, #heap do
		places[i] = PARK
	end
	workspace:BulkMoveTo(heap :: any, places, Enum.BulkMoveMode.FireCFrameChanged)
	if cue("net", s, SLOW.at) then
		ctx.CameraRig.punch(-9, 1.1) -- the world holds its breath
		ctx.Effects.emit("puff", way[1], nil, rgb(255, 246, 226), 18, true, 2)
		ctx.Effects.kick(0.35 * near(way[1], 400))
	end

	-- the General stands on the edge while it all thunders past under him. Then he turns away, and the smoke has him
	local comes, turns, ends = SLOW.at + 1.1, SLOW.at + 3, SLOW.at + 4.4
	if not post or w <= comes or w >= ends then
		if watcher then
			watcher.rig.remove()
			watcher = nil
		end
		return
	end
	local new = watcher or { rig = OpModels.build("general", fine), at = s }
	watcher = new
	local feet = post - V3(0, 7, 0)
	local lead = along(way, long * math.clamp((w - SLOW.at) / 3.4, 0, 1)) -- the first of them
	local yaw = math.atan2(feet.X - lead.X, feet.Z - lead.Z)
	local middle = along(way, long * 0.45) - feet
	local off = V3(-middle.X, 0, -middle.Z).Unit
	local round = (math.atan2(-off.X, -off.Z) - yaw + math.pi) % TAU - math.pi
	local gone = 4.5 * math.max(w - turns - 0.55, 0)
	new.rig.pose(cfn(feet + off * gone) * angles(0, yaw + round * smooth((w - turns) / 0.65), 0), {
		clock = s,
		act = if w > turns then "leave" else "stand",
		along = gone,
		fade = 1 - math.min(smooth((w - comes) / 0.35), 1 - smooth((w - ends + 0.45) / 0.45)),
		dt = math.clamp(s - new.at, 0, 0.1),
	})
	new.at = s
	if cue("rookIn", s, comes + 0.5) or cue("rookOut", s, ends) then
		ctx.Effects.emit("puff", feet + off * gone + V3(0, 6, 0), nil, rgb(74, 72, 76), 20, true, 2)
	end
end

-- Rubber Duck -----------------------------------------------------------------------------------------------------------------

local FOAM, ARMS = { 110, 40 }, 5
function BigMoments.drain(plug: Vector3, s: number, fine: boolean)
	if s <= 0 then
		local q = pool
		if q then
			for _, list in { q.foam, q.dark } do
				for _, p in list do
					p:Destroy()
				end
			end
			for _, h in q.hat do
				h.part:Destroy()
			end
			q.bubble:Destroy()
			pool = nil
		end
		return
	end
	local count = if fine then FOAM[1] else FOAM[2]
	local q = pool
	if not q then
		local foam, dark = {}, {}
		for i = 1, count do
			foam[i] = part(Enum.PartType.Block, Vector3.one, rgb(226, 246, 248))
			foam[i].Transparency = 0.2 + 0.35 * dice(i, 11)
		end
		for i = 1, 4 do
			dark[i] = part(Enum.PartType.Cylinder, Vector3.one, rgb(20, 116, 130):Lerp(rgb(2, 22, 40), i / 4))
			dark[i].Transparency = 0.5 - i * 0.12
		end
		local whirl = Soft.piece("whirl") -- a real one, curls and all: then only the darkest disc stays, its eye
		if whirl then
			whirl.Anchored, whirl.CanCollide, whirl.CanTouch, whirl.CanQuery, whirl.CastShadow = true, false, false, false, false
			whirl.Color, whirl.Material, whirl.Reflectance, whirl.Transparency = rgb(58, 158, 168), Enum.Material.SmoothPlastic, 0.12, 0.25
			whirl.CFrame, whirl.Parent = PARK, home
			for i = 1, 3 do
				dark[i]:Destroy()
				dark[i] = nil
			end
			dark[1] = whirl :: any
			local white = Soft.piece("foam") -- and the white on those curls, instead of streaks from blocks
			if white then
				white.Anchored, white.CanCollide, white.CanTouch, white.CanQuery, white.CastShadow = true, false, false, false, false
				white.Color, white.Material, white.Transparency = rgb(226, 246, 248), Enum.Material.SmoothPlastic, 0.25
				white.CFrame, white.Parent = PARK, home
				dark[2] = white :: any
				for i = 1, count do
					foam[i]:Destroy()
				end
				foam = {}
			end
		end
		local hat = {} -- off the General's own head
		for _, spec in GeneralModel.specs("head") do
			if spec.cf.Position.Y > 1.3 and spec.slot ~= "TinDark" then
				local paint = GeneralModel.Paint[spec.slot]
				local one: any = if spec.shape == "Wedge"
					then Instance.new("WedgePart")
					else part(
						if spec.shape == "Cyl" then Enum.PartType.Cylinder else Enum.PartType.Block,
						Vector3.one,
						paint.color,
						paint.material
					)
				if spec.shape == "Wedge" then
					one.Anchored, one.CanCollide, one.CanTouch, one.CanQuery = true, false, false, false
					one.Color, one.Material = paint.color, paint.material or Enum.Material.SmoothPlastic
					one.Parent = home
				end
				if spec.shape == "Ball" then -- a part of shape Ball is always round, whatever its size
					local mesh = Instance.new("SpecialMesh")
					mesh.MeshType = Enum.MeshType.Sphere
					mesh.Parent = one
				end
				one.Size = spec.size * HAT
				table.insert(hat, { part = one, off = cfn(spec.cf.Position * HAT - V3(0, 1.3 * HAT, 0)) * spec.cf.Rotation })
			end
		end
		q = { foam = foam, dark = dark, bubble = part(Enum.PartType.Ball, Vector3.one, rgb(206, 240, 246), Enum.Material.Glass), hat = hat }
		pool = q
	end
	local p = q :: any
	local grow = smooth(s / 2.2) * (1 - smooth((s - GONE) / 0.7)) -- wider and wider, and then it closes
	local spin = s * 1.4 + s * s * 0.55
	local steps = #p.foam // ARMS
	local function spot(arm: number, k: number): Vector3
		local r = 6 + 44 * k * grow -- the bath is 54 wide from the plug
		local a = arm / ARMS * TAU + dice(arm + 1, 7) * 0.5 - k * (3.4 + dice(arm + 1, 5)) + spin * 1.3
		return V3(plug.X + math.cos(a) * r, plug.Y + 0.72, plug.Z + math.sin(a) * r)
	end
	for i, foam in p.foam do
		local arm, n = (i - 1) % ARMS, (i - 1) // ARMS
		if grow <= 0.01 or n >= steps or dice(i, 13) < 0.12 then -- a gap here and there
			foam.CFrame = PARK
			continue
		end
		local a, b = spot(arm, n / steps), spot(arm, (n + 1) / steps)
		local k = (n + 0.5) / steps
		foam.Size = V3((0.25 + 1.1 * math.sin(k * math.pi) * (0.6 + 0.4 * dice(i, 3))) * grow, 0.1, (b - a).Magnitude * 1.06)
		foam.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	for i, disc in p.dark do
		local r = (46 - i * 9) * grow * (1 + math.sin(s * 3 + i) * 0.05)
		if r > 0.5 and disc:IsA("MeshPart") then -- the water, and its foam a little above
			local shape, wide = if i == 1 then Rounds.whirl else Rounds.foam, V3(45, 4.4, 45) * grow
			disc.Size = shape.size * wide
			disc.CFrame = cfn(plug + V3(0, 0.5 + (i - 1) * 0.04, 0)) * angles(0, -spin * 1.3, 0) * cfn(shape.center * wide)
		elseif r > 0.5 then
			disc.Size = V3(0.1, r * 2, r * 2)
			disc.CFrame = cfn(plug + V3(math.cos(spin) * i * 0.7, 0.1 + i * 0.12, math.sin(spin) * i * 0.7)) * angles(0, 0, math.pi / 2)
		else
			disc.CFrame = PARK
		end
	end
	if s < GONE then
		local pull = smooth(s / GONE) * near(plug, 240) -- it pulls at everybody, and nobody goes in: only the picture leans
		ctx.Effects.kick(0.1 * pull)
		ctx.CameraRig.sway(math.sin(s * 1.9) * 5 * pull)
	end
	-- nothing. Nothing. One glug
	local rise = math.clamp((s - GLUG + 0.55) / 0.55, 0, 1)
	if s > GLUG - 0.55 and s < GLUG then
		p.bubble.Size, p.bubble.Transparency = Vector3.one * (1 + 15 * rise), 0.35
		p.bubble.CFrame = cfn(plug + V3(0, 1 + rise * 3, 0))
	else
		p.bubble.CFrame = PARK
	end
	if cue("glug", s, GLUG) then
		ctx.Audio.at("DrainGlug", plug)
		ctx.Effects.pop(plug + V3(0, 4, 0), 14, rgb(222, 246, 250), 0.2, true)
		ctx.Effects.emit("puff", plug + V3(0, 3, 0), Vector3.yAxis, rgb(240, 252, 255), 14, true)
	end
	local t = s - GLUG
	for _, h in p.hat do
		if t < 0 then
			h.part.CFrame = PARK
		else
			local hop = math.max(0, 20 * t - 34 * t * t)
			local calm = math.min(t / 2, 1)
			h.part.CFrame = cfn(plug + V3(0, -1.4 + hop + math.sin(t * 2.2) * 0.5 * calm, 0))
				* angles(math.sin(t * 1.7) * 0.14, t * 0.7, math.sin(t * 2.1) * 0.12 + 0.1)
				* h.off
		end
	end
end

-- Big Bones -------------------------------------------------------------------------------------------------------------------

local OUT = { from = 0.3, last = 3 } -- the lamps, before the eyes

function BigMoments.lamp(i: number, count: number, s: number): number
	local mine = OUT.from + (i - 1) / math.max(count - 1, 1) * (OUT.last - OUT.from)
	if s < mine then
		return 1
	elseif s < mine + 0.22 then
		return if math.sin(s * 90) > 0 then 1 else 0 -- a last try
	end
	return 0
end

function BigMoments.relight(i: number, count: number, s: number): number
	local mine = 4.6 + (count - i) / math.max(count - 1, 1) * 1.8
	return if s > mine + 0.2 or (s > mine and math.sin(s * 90) > 0) then 1 else 0
end

function BigMoments.night(s: number?)
	local k = if s and s > 0 then smooth(s / 3) * (1 - smooth((s - 4.4) / 1.4)) else 0
	if k <= 0 then
		if grade then
			grade:Destroy()
			grade = nil
		end
		return
	end
	local g: ColorCorrectionEffect = grade or Instance.new("ColorCorrectionEffect")
	if not grade then
		g.Name = "WakeNight"
		g.Parent = Lighting
		grade = g
	end
	g.Brightness, g.Contrast, g.Saturation = -0.06 * k, 0.2 * k, -0.3 * k
	g.TintColor = Color3.new(1, 1, 1):Lerp(rgb(92, 112, 190), k) -- marble is pale: the lamps alone would not make it dark
end

function BigMoments.eyes(open: number, tame: number)
	local models = workspace:FindFirstChild("OpModels")
	local head = models and models:FindFirstChild("RexyHead")
	if not head then
		return
	end
	if head ~= skull then
		skull = head
		table.clear(coals)
		for _, d in head:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Eye" then
				table.insert(coals, d)
			end
		end
	end
	for _, coal in coals do
		coal.Material = if open > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		coal.Color = rgb(24, 16, 14):Lerp(rgb(255, 92, 32):Lerp(rgb(255, 214, 110), tame), open)
	end
end

-- The roar shakes you: s since the first lamp
function BigMoments.roar(at: Vector3, s: number)
	if s > 3.8 and s < 5.4 then
		ctx.Effects.kick(0.6 * (1 - (s - 3.8) / 1.6) * near(at, 420))
	end
	if cue("roar", s, 3.8) then
		ctx.Effects.emit("puff", at, nil, rgb(214, 206, 190), 22, true, 2) -- sixty million years of dust
		ctx.CameraRig.punch(6, 0.9)
	end
end

function BigMoments.sits(at: Vector3, s: number)
	if cue("sits", s, 2.15) then
		ctx.Effects.emit("puff", at + V3(0, 4, 0), nil, rgb(226, 214, 190), 20, true, 2)
		ctx.Effects.kick(0.3 * near(at, 300))
	end
	if cue("good", s, 4) then
		ctx.Effects.chips(
			"stars",
			at + V3(0, 62, 0),
			{ rgb(255, 214, 92), rgb(255, 246, 226) },
			18,
			{ dir = Vector3.yAxis, spread = 0.8, important = true }
		)
	end
end

function BigMoments.clear()
	table.clear(last)
	BigMoments.pour({ Vector3.zero, Vector3.zAxis }, 0, true)
	BigMoments.drain(Vector3.zero, 0, true)
	BigMoments.night(nil)
	path = nil
	skull = nil
	table.clear(coals)
end

function BigMoments.init(context: { [string]: any }, folder: Instance)
	ctx, home = context, folder
end

return BigMoments
