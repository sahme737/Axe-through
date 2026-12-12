--!strict
-- Draws the plant monsters. The server moves one invisible box per monster
-- (workspace.Monsters) and sets attributes; here each one gets a local cute model
-- that follows the box smoothly, hops while walking, blinks, wobbles when hit,
-- poofs when beaten and pops back up when it returns. Also the name / HP / lock
-- tag over each monster, the boss bar, and the monster banners.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local MonsterModels = require(Shared.MonsterModels)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)

local MonsterView = {}

local P = Config.Palette
local player = Players.LocalPlayer
local DRAW_DISTANCE = 220
local ORB_COLOR = Color3.fromRGB(90, 230, 255) -- power orbs (punchy boss fights)

type View = {
	Root: BasePart,
	Model: Model,
	Height: number,
	Scale: number,
	Zone: number,
	Boss: boolean,
	Cf: CFrame, -- smoothed ground pivot
	LastPos: Vector3,
	Moving: number, -- 0..1, eased
	Phase: number,
	HitAt: number,
	BlinkAt: number,
	Pop: number, -- 0 = hidden, 1 = fully up
	Alive: boolean,
	Pupils: { BasePart },
	Parts: { BasePart },
	Colors: { [BasePart]: Color3 },
	Gui: BillboardGui,
	Fill: Frame,
	Lock: TextLabel,
	Alert: TextLabel,
	LastHp: number,
	AttackAt: number, -- server time the current attack lands, 0 = none
	Ring: BasePart?, -- boss stomp warning ring (outline)
	RingFill: BasePart?, -- grows until the stomp lands
	SlamAt: number, -- os.clock() of the last stomp, for the shockwave
	Flashing: boolean,
	-- fight pack (bosses)
	Attack: string, -- the attack being wound up: "Stomp" | "Charge" | "Thorns" | ""
	ChargeTo: Vector3?,
	ThornSpots: { Vector3 },
	ThornParts: { Part }, -- per spot: outline, fill, ball (3 parts each)
	Arrow: Part?, -- charge lane outline
	ArrowFill: Part?,
	Charging: boolean,
	StaggerUntil: number, -- server time
	DizzyUntil: number, -- server time
	Angry: boolean,
	Tinted: string, -- which colour state the parts show: "base" | "flash" | "angry"
	Stars: { Part },
	Weak: Part?,
	WeakGui: BillboardGui?,
	DebrisAt: number,
	Lean: number, -- eased tilt while down or dizzy
	-- punchy boss fights (docs/PLAN_BOSS.md)
	Enraged: boolean,
	Phase3: number, -- the boss's fight phase (1-3) from its "Phase" attribute
	RoarUntil: number, -- server time
	FightStart: number, -- server time of the first hit, 0 = no fight
	OrbSpots: { [number]: Vector3 },
	OrbParts: { [number]: { Part } }, -- per orb: glowing ball, ground ring
}

local views: { [BasePart]: View } = {}
local stageHidden = false -- the intro trailer is playing (MonsterView.setStageHidden)
local updateRing: (View, number, number) -> ()
local bossWindup: (View) -> number
local updateArrow: (View, number) -> ()
local updateThorns: (View, number) -> ()
local updateStars: (View, boolean, number) -> ()
local updateWeak: (View, boolean, number) -> ()
local updateOrbs: (View, number, boolean) -> ()
local clearOrbs: (View) -> ()
local modelsFolder: Folder

local function groundCf(root: BasePart): CFrame
	return root.CFrame * CFrame.new(0, -root.Size.Y / 2, 0)
end

local function setHidden(v: View, hidden: boolean)
	for _, part in v.Parts do
		part.Transparency = if hidden then 1 else 0
	end
end

local function refreshLock(v: View)
	local axe = player:GetAttribute("EquippedAxe")
	local level = player:GetAttribute("Level")
	local can = Formulas.canHurtMonster(v.Zone, if type(axe) == "number" then axe else 1, if type(level) == "number" then level else 1)
	v.Lock.Visible = not can
end

local function makeTag(v: View, name: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "MonsterTag"
	local w = if v.Boss then 9 else 5
	gui.Size = UDim2.new(w, 40, 2.2, 30)
	gui.StudsOffset = Vector3.new(0, v.Height - v.Root.Size.Y / 2 + 1.6, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = if v.Boss then 160 else 90
	gui.AlwaysOnTop = false
	gui.Adornee = v.Root
	local title = Ui.text(gui, { Text = (if v.Boss then "👑 " else "") .. name, Size = UDim2.fromScale(1, 0.4), Stroke = 2.5,
		Color = if v.Boss then P.UiYellow else P.UiText })
	title.TextScaled = true
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.1, 0.42)
	back.Size = UDim2.fromScale(0.8, 0.18)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BorderSizePixel = 0
	back.Parent = gui
	Ui.corner(back, 4)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = P.HpRed
	fill.BorderSizePixel = 0
	fill.Parent = back
	Ui.corner(fill, 4)
	local lock = Ui.text(gui, { Text = "🔒 " .. Formulas.monsterGateText(v.Zone), Size = UDim2.fromScale(1, 0.36), Position = UDim2.fromScale(0, 0.64),
		Stroke = 2, Color = Color3.fromRGB(255, 150, 150) })
	lock.TextScaled = true
	local alert = Ui.text(gui, { Text = "❗", Size = UDim2.fromScale(0.5, 0.9), Position = UDim2.fromScale(0.25, -0.95), Stroke = 0 })
	alert.TextScaled = true
	alert.Visible = false
	v.Alert = alert
	gui.Parent = v.Root
	v.Gui = gui
	v.Fill = fill
	v.Lock = lock
end

local function watch(root: BasePart)
	if views[root] then
		return
	end
	local zone = root:GetAttribute("Zone")
	local modelName = root:GetAttribute("Model")
	local scale = root:GetAttribute("Scale")
	if type(zone) ~= "number" or type(modelName) ~= "string" or type(scale) ~= "number" then
		return
	end
	local boss = root:GetAttribute("Boss") == true
	local cf = groundCf(root)
	local glow = zone >= Config.Monsters.GlowEyesFromZone
	local model, height = MonsterModels.build(modelName, Formulas.zoneTheme(zone), scale, boss, cf, glow)
	model.Parent = modelsFolder
	local v: View = {
		Root = root,
		Model = model,
		Height = height,
		Scale = scale,
		Zone = zone,
		Boss = boss,
		Cf = cf,
		LastPos = cf.Position,
		Moving = 0,
		Phase = math.random() * 10,
		HitAt = -10,
		BlinkAt = os.clock() + math.random() * 3,
		Pop = 0,
		Alive = false,
		Pupils = {},
		Parts = {},
		Colors = {},
		Gui = nil :: any,
		Fill = nil :: any,
		Lock = nil :: any,
		Alert = nil :: any,
		LastHp = 1,
		AttackAt = 0,
		Ring = nil,
		RingFill = nil,
		SlamAt = -10,
		Flashing = false,
		Attack = "",
		ChargeTo = nil,
		ThornSpots = {},
		ThornParts = {},
		Arrow = nil,
		ArrowFill = nil,
		Charging = false,
		StaggerUntil = 0,
		DizzyUntil = 0,
		Angry = false,
		Tinted = "base",
		Stars = {},
		Weak = nil,
		WeakGui = nil,
		DebrisAt = 0,
		Lean = 0,
		Enraged = false,
		Phase3 = 1,
		RoarUntil = 0,
		FightStart = 0,
		OrbSpots = {},
		OrbParts = {},
	}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(v.Parts, d)
			v.Colors[d] = d.Color
			if d.Name == "Pupils" then
				table.insert(v.Pupils, d)
			end
		end
	end
	local name = root:GetAttribute("DisplayName")
	makeTag(v, if type(name) == "string" then name else modelName)
	views[root] = v

	local function refreshAlive()
		local alive = root:GetAttribute("Alive") == true
		if alive == v.Alive then
			return
		end
		v.Alive = alive
		if alive then
			v.Cf = groundCf(root) -- rise where it respawned, no glide from where it fell
			v.LastPos = v.Cf.Position
		elseif root:GetAttribute("Slept") ~= true then
			-- poof: sparkly burst in the monster's colours, then hidden
			local theme = Formulas.zoneTheme(zone)
			local at = v.Cf.Position + Vector3.new(0, v.Height / 2, 0)
			Effects.burst(at, theme.Main, theme.Accent, if boss then 40 else 16)
			Effects.sparkle(at, P.UiYellow, if boss then 30 else 10)
		end
		v.Gui.Enabled = alive and not stageHidden
		if not alive then
			for _, disc in { v.Ring, v.RingFill, v.Arrow, v.ArrowFill, v.Weak } do
				if disc then
					disc.Transparency = 1
				end
			end
			for _, part in v.ThornParts do
				part.Transparency = 1
			end
			for _, part in v.Stars do
				part.Transparency = 1
			end
			if v.WeakGui then
				v.WeakGui.Enabled = false
			end
			updateOrbs(v, os.clock(), false)
		end
	end
	local function refreshHp()
		local hp = root:GetAttribute("Hp")
		local f = if type(hp) == "number" then math.clamp(hp, 0, 1) else 1
		v.Fill.Size = UDim2.fromScale(f, 1)
		if f < v.LastHp - 1e-4 then
			local now = os.clock()
			v.HitAt = now
			-- leaves and chunks fly off (throttled: hits land ten times a second)
			if v.Alive and now - v.DebrisAt > 0.18 then
				v.DebrisAt = now
				local theme = Formulas.zoneTheme(zone)
				local cam = workspace.CurrentCamera
				if cam and (cam.CFrame.Position - v.Cf.Position).Magnitude < 80 then
					Effects.burst(v.Cf.Position + Vector3.new(0, v.Height * 0.6, 0), theme.Main, theme.Accent, if boss then 5 else 3)
				end
			end
		end
		v.LastHp = f
	end
	local function refreshAttack()
		local at = root:GetAttribute("AttackAt")
		local kind = root:GetAttribute("Attack")
		if type(at) == "number" then
			v.AttackAt = at
			v.Attack = if type(kind) == "string" then kind else (if v.Boss then "Stomp" else "")
			local to = root:GetAttribute("ChargeTo")
			v.ChargeTo = if typeof(to) == "Vector3" then to else nil
			table.clear(v.ThornSpots)
			local thorns = root:GetAttribute("Thorns")
			if type(thorns) == "string" then
				for pair in string.gmatch(thorns, "[^;]+") do
					local x, z = string.match(pair, "^(-?[%d%.]+),(-?[%d%.]+)$")
					local nx, nz = tonumber(x), tonumber(z)
					if nx and nz then
						table.insert(v.ThornSpots, Vector3.new(nx, 0, nz))
					end
				end
			end
		else
			if v.AttackAt > 0 and v.Boss and v.Alive and workspace:GetServerTimeNow() >= v.StaggerUntil then
				local cam = workspace.CurrentCamera
				local near = cam ~= nil and (cam.CFrame.Position - v.Cf.Position).Magnitude < 90
				if v.Attack == "Thorns" then
					local theme = Formulas.zoneTheme(zone)
					for _, spot in v.ThornSpots do
						Effects.burst(Vector3.new(spot.X, v.Cf.Position.Y + 1, spot.Z), theme.Accent, theme.Main, 6)
					end
					if near then
						Audio.play("Thorns")
					end
				elseif v.Attack == "Charge" then
					if near then
						Audio.play("Charge")
					end
				else
					v.SlamAt = os.clock() -- the stomp just landed
					if near then
						Audio.play("Stomp")
					end
				end
			end
			v.AttackAt = 0
			v.Attack = ""
		end
	end
	local function refreshFight()
		local stag = root:GetAttribute("StaggerUntil")
		v.StaggerUntil = if type(stag) == "number" then stag else 0
		local dizzy = root:GetAttribute("DizzyUntil")
		v.DizzyUntil = if type(dizzy) == "number" then dizzy else 0
		v.Charging = root:GetAttribute("Charging") ~= nil
		v.Angry = root:GetAttribute("Angry") == true
		v.Enraged = root:GetAttribute("Enraged") == true
		local phase = root:GetAttribute("Phase")
		v.Phase3 = if type(phase) == "number" then phase else 1
		local roarUntil = root:GetAttribute("RoarUntil")
		v.RoarUntil = if type(roarUntil) == "number" then roarUntil else 0
		local fightStart = root:GetAttribute("FightStart")
		v.FightStart = if type(fightStart) == "number" then fightStart else 0
	end
	local function refreshOrbs()
		local seen: { [number]: boolean } = {}
		local attr = root:GetAttribute("Orbs")
		if type(attr) == "string" then
			for entry in string.gmatch(attr, "[^;]+") do
				local id, x, z = string.match(entry, "^(%d+),(-?[%d%.]+),(-?[%d%.]+)$")
				local nid, nx, nz = tonumber(id), tonumber(x), tonumber(z)
				if nid and nx and nz then
					seen[nid] = true
					v.OrbSpots[nid] = Vector3.new(nx, 0, nz)
				end
			end
		end
		for id, spot in v.OrbSpots do
			if not seen[id] then
				-- picked up or fizzled: a little pop where it was
				v.OrbSpots[id] = nil
				if v.Alive and not stageHidden then
					Effects.sparkle(Vector3.new(spot.X, v.Cf.Position.Y + 1.5, spot.Z), ORB_COLOR, 8)
				end
			end
		end
		for id, list in v.OrbParts do
			if not v.OrbSpots[id] then
				for _, part in list do
					part:Destroy()
				end
				v.OrbParts[id] = nil
			end
		end
	end
	root:GetAttributeChangedSignal("Orbs"):Connect(refreshOrbs)
	refreshOrbs() -- orbs already on the ground when this view is built
	for _, attrName in { "StaggerUntil", "DizzyUntil", "Charging", "Angry", "Enraged", "Phase", "RoarUntil", "FightStart" } do
		root:GetAttributeChangedSignal(attrName):Connect(refreshFight)
	end
	refreshFight()
	root:GetAttributeChangedSignal("AttackAt"):Connect(refreshAttack)
	root:GetAttributeChangedSignal("Alive"):Connect(refreshAlive)
	root:GetAttributeChangedSignal("Hp"):Connect(refreshHp)
	root.Destroying:Connect(function()
		views[root] = nil
		model:Destroy()
		if v.Ring then
			v.Ring:Destroy()
		end
		if v.RingFill then
			v.RingFill:Destroy()
		end
		for _, part in v.ThornParts do
			part:Destroy()
		end
		for _, part in v.Stars do
			part:Destroy()
		end
		for _, part in { v.Arrow, v.ArrowFill, v.Weak } do
			if part then
				part:Destroy()
			end
		end
		clearOrbs(v)
	end)
	v.Gui.Enabled = false
	setHidden(v, true)
	refreshHp()
	refreshAlive()
	refreshLock(v)
end

----------------------------------------------------------------------
-- Boss stomp warning: a red ring on the ground fills in until the stomp lands
-- ("jump!"), then a quick white shockwave.
----------------------------------------------------------------------
local RING_RED = Color3.fromRGB(255, 70, 70)

local function flatDisc(name: string, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 1
	part.Size = Vector3.new(0.15, 1, 1)
	part.Parent = modelsFolder
	return part
end

updateRing = function(v: View, untilHit: number, now: number)
	local ring = v.Ring
	local fill = v.RingFill
	if not ring or not fill then
		ring = flatDisc("StompRing", RING_RED)
		fill = flatDisc("StompFill", RING_RED)
		v.Ring = ring
		v.RingFill = fill
	end
	local r = math.min(Config.Combat.BossStompRadius * v.Scale, Config.Combat.BossStompRadiusMax)
	local flat = CFrame.new(v.Cf.Position + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local sinceSlam = now - v.SlamAt
	if untilHit > 0 then
		local k = 1 - math.clamp(untilHit / Config.Combat.BossWindup, 0, 1)
		ring.Color = RING_RED
		ring.Size = Vector3.new(0.12, r * 2, r * 2)
		ring.CFrame = flat
		ring.Transparency = 0.75
		fill.Color = RING_RED
		fill.Size = Vector3.new(0.16, r * 2 * k, r * 2 * k)
		fill.CFrame = flat
		fill.Transparency = 0.45
	elseif sinceSlam < 0.4 then
		local k = sinceSlam / 0.4
		ring.Transparency = 1
		fill.Color = Color3.new(1, 1, 1)
		fill.Size = Vector3.new(0.16, r * 2 * (0.6 + 0.6 * k), r * 2 * (0.6 + 0.6 * k))
		fill.CFrame = flat
		fill.Transparency = 0.3 + 0.7 * k
	else
		ring.Transparency = 1
		fill.Transparency = 1
	end
end

----------------------------------------------------------------------
-- Boss Brawl warnings: a red arrow for a charge, red circles where thorn balls
-- will land; dizzy stars and the glowing weak spot on the back
----------------------------------------------------------------------
local ANGRY_RED = Color3.fromRGB(255, 60, 50)
local ENRAGED_PURPLE = Color3.fromRGB(200, 40, 120)
local FB = Config.Fight.Boss

bossWindup = function(v: View): number
	local base = if v.Attack == "Charge" then FB.Charge.Windup elseif v.Attack == "Thorns" then FB.Thorns.Windup else Config.Combat.BossWindup
	return base * (if v.Enraged then FB.EnragedWindupMult elseif v.Angry then FB.AngryWindupMult else 1)
end

local function flatBox(name: string, color: Color3): Part
	local part = flatDisc(name, color)
	part.Shape = Enum.PartType.Block
	return part
end

updateArrow = function(v: View, untilHit: number)
	local to = v.ChargeTo
	if untilHit <= 0 or not to then
		for _, part in { v.Arrow, v.ArrowFill } do
			if part then
				part.Transparency = 1
			end
		end
		return
	end
	if not v.Arrow then
		v.Arrow = flatBox("ChargeLane", RING_RED)
	end
	if not v.ArrowFill then
		v.ArrowFill = flatBox("ChargeFill", RING_RED)
	end
	local lane = v.Arrow :: Part
	local fill = v.ArrowFill :: Part
	local from = Vector3.new(v.Cf.Position.X, v.Cf.Position.Y + 0.12, v.Cf.Position.Z)
	local target = Vector3.new(to.X, from.Y, to.Z)
	local length = (target - from).Magnitude
	if length < 0.5 then
		lane.Transparency = 1
		fill.Transparency = 1
		return
	end
	local k = 1 - math.clamp(untilHit / bossWindup(v), 0, 1)
	local dir = (target - from).Unit
	lane.Size = Vector3.new(FB.Charge.Width, 0.12, length)
	lane.CFrame = CFrame.lookAt(from + dir * (length / 2), target)
	lane.Transparency = 0.75
	local filled = math.max(length * k, 0.1)
	fill.Size = Vector3.new(FB.Charge.Width, 0.16, filled)
	fill.CFrame = CFrame.lookAt(from + dir * (filled / 2), target)
	fill.Transparency = 0.45
end

updateThorns = function(v: View, untilHit: number)
	local need = if untilHit > 0 then #v.ThornSpots else 0
	while #v.ThornParts < need * 3 do
		table.insert(v.ThornParts, flatDisc("ThornRing", RING_RED))
		table.insert(v.ThornParts, flatDisc("ThornFill", RING_RED))
		local ball = flatDisc("ThornBall", Formulas.zoneTheme(v.Zone).Accent)
		ball.Shape = Enum.PartType.Ball
		ball.Material = Enum.Material.SmoothPlastic
		table.insert(v.ThornParts, ball)
	end
	for i, part in v.ThornParts do
		if math.ceil(i / 3) > need then
			part.Transparency = 1
		end
	end
	if need == 0 then
		return
	end
	local total = bossWindup(v)
	local k = 1 - math.clamp(untilHit / total, 0, 1)
	local r = FB.Thorns.Radius
	local y = v.Cf.Position.Y
	for n, spot in v.ThornSpots do
		local ring, fill, ball = v.ThornParts[n * 3 - 2], v.ThornParts[n * 3 - 1], v.ThornParts[n * 3]
		local flat = CFrame.new(spot.X, y + 0.12, spot.Z) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Size = Vector3.new(0.12, r * 2, r * 2)
		ring.CFrame = flat
		ring.Transparency = 0.75
		fill.Size = Vector3.new(0.16, r * 2 * k, r * 2 * k)
		fill.CFrame = flat
		fill.Transparency = 0.45
		-- the ball drops in over the last half second
		local fall = math.clamp(untilHit / 0.5, 0, 1)
		if fall < 1 then
			ball.Size = Vector3.one * 2.2
			ball.CFrame = CFrame.new(spot.X, y + 1.1 + fall * fall * 26, spot.Z)
			ball.Transparency = 0
		else
			ball.Transparency = 1
		end
	end
end

updateStars = function(v: View, show: boolean, now: number)
	if not show then
		for _, star in v.Stars do
			star.Transparency = 1
		end
		return
	end
	while #v.Stars < 3 do
		local star = flatDisc("DizzyStar", P.UiYellow)
		star.Shape = Enum.PartType.Ball
		star.Size = Vector3.one * 0.9
		table.insert(v.Stars, star)
	end
	local top = v.Cf.Position + Vector3.new(0, v.Height + 1, 0)
	local radius = 1.2 + v.Scale * 0.6
	for i, star in v.Stars do
		local a = now * 4 + i * (math.pi * 2 / 3)
		star.CFrame = CFrame.new(top + Vector3.new(math.cos(a) * radius, math.sin(now * 6 + i) * 0.3, math.sin(a) * radius))
		star.Transparency = 0
	end
end

updateWeak = function(v: View, show: boolean, now: number)
	if not show then
		if v.Weak then
			v.Weak.Transparency = 1
		end
		if v.WeakGui then
			v.WeakGui.Enabled = false
		end
		return
	end
	if not v.Weak then
		local ball = flatDisc("WeakSpot", Color3.fromRGB(255, 230, 90))
		ball.Shape = Enum.PartType.Ball
		v.Weak = ball
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(200, 44)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.MaxDistance = 120
		gui.Adornee = ball
		Ui.text(gui, { Text = "💥 HIT ITS BACK!", Size = UDim2.fromScale(1, 1), Stroke = 2.5, Color = P.UiYellow })
		gui.Parent = ball
		v.WeakGui = gui
	end
	local spot = v.Weak :: Part
	local s = math.min(1.1 * v.Scale, 4)
	local pulse = 1 + math.sin(now * 10) * 0.15
	spot.Size = Vector3.one * s * pulse
	-- the model looks down -Z, so +Z is its back
	spot.CFrame = v.Cf * CFrame.new(0, v.Height * 0.5, 1.7 * v.Scale)
	spot.Transparency = 0.15
	if v.WeakGui then
		v.WeakGui.Enabled = not stageHidden
	end
end

-- Power orbs: glowing blue balls that bob over a ring on the ground. Run over one for
-- GIANT axes (the server checks the pickup).
updateOrbs = function(v: View, now: number, show: boolean)
	if not show then
		for _, list in v.OrbParts do
			for _, part in list do
				part.Transparency = 1
			end
		end
		return
	end
	local y = v.Cf.Position.Y
	local radius = Config.Fight.Orb.PickupRadius
	for id, spot in v.OrbSpots do
		local list = v.OrbParts[id]
		if not list then
			local ball = flatDisc("PowerOrb", ORB_COLOR)
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.one * 2.2
			local light = Instance.new("PointLight")
			light.Color = ORB_COLOR
			light.Range = 10
			light.Brightness = 2
			light.Parent = ball
			local ring = flatDisc("PowerOrbRing", ORB_COLOR)
			ring.Size = Vector3.new(0.12, radius * 2, radius * 2)
			list = { ball, ring }
			v.OrbParts[id] = list
			Effects.sparkle(Vector3.new(spot.X, y + 2, spot.Z), ORB_COLOR, 10)
		end
		local l = list :: { Part }
		local bob = math.sin(now * 4 + id) * 0.4
		local pulse = 1 + math.sin(now * 8 + id) * 0.12
		l[1].Size = Vector3.one * 2.2 * pulse
		l[1].CFrame = CFrame.new(spot.X, y + 2.2 + bob, spot.Z)
		l[1].Transparency = 0.1
		l[2].CFrame = CFrame.new(spot.X, y + 0.1, spot.Z) * CFrame.Angles(0, now * 2, math.pi / 2)
		l[2].Transparency = 0.55
	end
end

clearOrbs = function(v: View)
	for _, list in v.OrbParts do
		for _, part in list do
			part:Destroy()
		end
	end
	table.clear(v.OrbParts)
	table.clear(v.OrbSpots)
end

----------------------------------------------------------------------
-- Per-frame animation
----------------------------------------------------------------------
local function animate(v: View, now: number, dt: number, camPos: Vector3)
	-- pop in / out
	local targetPop = if v.Alive then 1 else 0
	if v.Pop ~= targetPop then
		local speed = if v.Alive then 2.5 else 5
		v.Pop = if v.Pop < targetPop then math.min(targetPop, v.Pop + dt * speed) else math.max(targetPop, v.Pop - dt * speed)
		setHidden(v, v.Pop <= 0)
	end
	if v.Pop <= 0 then
		return
	end
	local goal = groundCf(v.Root)
	if (goal.Position - camPos).Magnitude > DRAW_DISTANCE then
		v.Cf = goal
		for _, disc in { v.Ring, v.RingFill, v.Arrow, v.ArrowFill, v.Weak } do
			if disc then
				disc.Transparency = 1
			end
		end
		for _, part in v.ThornParts do
			part.Transparency = 1
		end
		for _, part in v.Stars do
			part.Transparency = 1
		end
		if v.WeakGui then
			v.WeakGui.Enabled = false
		end
		updateOrbs(v, now, false)
		return
	end
	-- follow the server box smoothly
	v.Cf = v.Cf:Lerp(goal, 1 - math.exp(-10 * dt))
	local moved = (v.Cf.Position - v.LastPos).Magnitude / math.max(dt, 1e-3)
	v.LastPos = v.Cf.Position
	local movingGoal = if moved > 1 then 1 else 0
	v.Moving += (movingGoal - v.Moving) * math.min(1, dt * 8)

	-- hop while walking, breathe while idle
	v.Phase += dt * (if v.Boss then 5 else 9)
	local hop = math.abs(math.sin(v.Phase)) * 0.55 * v.Scale * v.Moving
	local idle = math.sin(now * 2.2 + v.Phase * 0.1) * 0.08 * v.Scale * (1 - v.Moving)
	local waddle = math.sin(v.Phase) * 0.12 * v.Moving
	-- wobble back when hit
	local sinceHit = now - v.HitAt
	local wobble = if sinceHit < 0.35 then math.sin(sinceHit * 40) * (if v.Boss then 0.12 else 0.3) * (1 - sinceHit / 0.35) else 0
	-- rise out of the ground when (re)spawning
	local rise = (1 - v.Pop) * -v.Height

	-- attack wind-up: minions lean back with a "!"; bosses rear up (stomp), crouch and
	-- shake (charge) or puff up (thorns), with the warning drawn on the ground
	local serverNow = workspace:GetServerTimeNow()
	local windup = 0
	local lean = 0
	local shake = 0
	local untilHit = if v.AttackAt > 0 then v.AttackAt - serverNow else -1
	if untilHit > 0 then
		local total = if v.Boss then bossWindup(v) else Config.Combat.MinionWindup
		local k = 1 - math.clamp(untilHit / total, 0, 1)
		if v.Boss then
			if v.Attack == "Charge" then
				lean = 0.28 * k
				shake = math.sin(now * 60) * 0.06 * k
			elseif v.Attack == "Thorns" then
				windup = math.sin(k * math.pi * 0.5) * 0.8 * v.Scale
				shake = math.sin(now * 45) * 0.05 * k
			else
				windup = math.sin(k * math.pi * 0.5) * 1.6 * v.Scale
			end
		else
			lean = -0.35 * k
		end
	end
	v.Alert.Visible = untilHit > 0
	if untilHit > 0 and v.Boss then
		v.Alert.Text = if v.Attack == "Charge" then "MOVE!" elseif v.Attack == "Thorns" then "RUN!" else "JUMP!"
	elseif untilHit > 0 then
		v.Alert.Text = "❗"
	end
	if v.Boss then
		updateRing(v, if v.Attack == "Stomp" then untilHit else -1, now)
		updateArrow(v, if v.Attack == "Charge" then untilHit else -1)
		updateThorns(v, if v.Attack == "Thorns" then untilHit else -1)
	end

	-- down (stagger) or dizzy (after a charge): tipped over, stars, weak spot on the back
	local down = v.Boss and serverNow < v.StaggerUntil
	local dizzy = v.Boss and serverNow < v.DizzyUntil
	local tipGoal = if down then 0.55 elseif dizzy then 0.18 else 0
	v.Lean += (tipGoal - v.Lean) * math.min(1, dt * 7)
	local sway = if down or dizzy then math.sin(now * (if down then 3 else 6)) * (if down then 0.12 else 0.2) else 0
	-- roaring into a new phase: puffs up and shakes
	if v.Boss and serverNow < v.RoarUntil then
		local left = v.RoarUntil - serverNow
		local k = math.clamp(left / FB.RoarSeconds, 0, 1)
		windup += math.sin((1 - k) * math.pi) * 1.2 * v.Scale
		shake += math.sin(now * 70) * 0.08 * k
	end
	if v.Boss then
		updateOrbs(v, now, v.Alive and not stageHidden)
		updateStars(v, down or dizzy, now)
		updateWeak(v, down or dizzy, now)
		if v.Charging and now - v.DebrisAt > 0.1 then
			v.DebrisAt = now
			Effects.burst(v.Cf.Position + Vector3.new(0, 0.6, 0), Color3.fromRGB(200, 170, 120), Color3.fromRGB(150, 120, 80), 2)
		end
	end

	-- a hit squashes it down a little and knocks it back
	local dip = if sinceHit < 0.2 then -0.22 * v.Scale * (1 - sinceHit / 0.2) else 0
	local pivot = v.Cf * CFrame.new(0, hop + idle + rise + windup + dip, 0)
	v.Model:PivotTo(pivot * CFrame.Angles(wobble + lean - v.Lean * 0.4, shake, waddle + sway + v.Lean))

	-- flash toward white just after a hit; angry bosses glow red (only touch colours
	-- when the state changes)
	local flashing = sinceHit < 0.12
	v.Flashing = flashing
	local tint = if flashing then "flash" elseif v.Enraged then "enraged" elseif v.Angry then "angry" else "base"
	if tint ~= v.Tinted then
		v.Tinted = tint
		for part, color in v.Colors do
			part.Color = if tint == "flash"
				then color:Lerp(Color3.new(1, 1, 1), 0.55)
				elseif tint == "angry" then color:Lerp(ANGRY_RED, 0.4)
				elseif tint == "enraged" then color:Lerp(ENRAGED_PURPLE, 0.55)
				else color
		end
	end

	-- blink every few seconds
	if now >= v.BlinkAt then
		local hidden = now < v.BlinkAt + 0.13
		for _, pupil in v.Pupils do
			pupil.Transparency = if hidden then 1 else 0
		end
		if not hidden then
			v.BlinkAt = now + 2 + math.random() * 3
		end
	end
end

----------------------------------------------------------------------
-- Boss bar (top-left, under the Wins counter: clear of the race countdown,
-- the banners and the jump button)
----------------------------------------------------------------------
local bossBar: Frame
local bossName: TextLabel
local bossFill: Frame
local bossInfo: TextLabel
local bossTimer: TextLabel

local function buildBossBar()
	local root = Hud.root()
	bossBar = Instance.new("Frame")
	bossBar.Name = "BossBar"
	bossBar.BackgroundColor3 = P.UiPanelDark
	bossBar.BackgroundTransparency = 0.2
	bossBar.Position = UDim2.fromOffset(112, 256) -- under the health bar and its buddy tag (HealthView)
	bossBar.Size = UDim2.fromOffset(240, 118)
	bossBar.Visible = false
	bossBar.Parent = root
	Ui.corner(bossBar, 12)
	Ui.stroke(bossBar, 3, nil, true)
	bossName = Ui.text(bossBar, { Text = "", Size = UDim2.new(1, -86, 0, 30), Position = UDim2.fromOffset(8, 4), Color = P.UiYellow, Stroke = 2.5, TextSize = 24 })
	bossName.TextXAlignment = Enum.TextXAlignment.Left
	-- the fight clock (the finish grades it)
	bossTimer = Ui.text(bossBar, { Text = "", Size = UDim2.fromOffset(72, 30), Position = UDim2.new(1, -80, 0, 4), Stroke = 2, TextSize = 22 })
	bossTimer.TextXAlignment = Enum.TextXAlignment.Right
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(10, 38)
	back.Size = UDim2.new(1, -20, 0, 20)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BorderSizePixel = 0
	back.Parent = bossBar
	Ui.corner(back, 6)
	bossFill = Instance.new("Frame")
	bossFill.Size = UDim2.fromScale(1, 1)
	bossFill.BackgroundColor3 = P.HpRed
	bossFill.BorderSizePixel = 0
	bossFill.Parent = back
	Ui.corner(bossFill, 6)
	-- a white notch at each phase step (where it falls over)
	for _, at in Config.Fight.Stagger.At do
		local mark = Instance.new("Frame")
		mark.Name = "PhaseMark"
		mark.AnchorPoint = Vector2.new(0.5, 0)
		mark.Position = UDim2.fromScale(at, 0)
		mark.Size = UDim2.new(0, 3, 1, 0)
		mark.BackgroundColor3 = Color3.new(1, 1, 1)
		mark.BorderSizePixel = 0
		mark.ZIndex = 3
		mark.Parent = back
	end
	-- fixed 22 px text that wraps to a second line instead of shrinking (phones)
	bossInfo = Ui.text(bossBar, { Text = "", Size = UDim2.new(1, -16, 0, 52), Position = UDim2.fromOffset(8, 62), Stroke = 2, TextSize = 22 })
	bossInfo.TextWrapped = true
	bossInfo.TextYAlignment = Enum.TextYAlignment.Top
end

local function updateBossBar(myPos: Vector3?)
	local best: View? = nil
	local bestD = 46
	if myPos then
		for _, v in views do
			if v.Boss and v.Alive then
				local d = (Vector3.new(v.Cf.X, 0, v.Cf.Z) - Vector3.new(myPos.X, 0, myPos.Z)).Magnitude
				if d < bestD then
					bestD = d
					best = v
				end
			end
		end
	end
	if not best then
		bossBar.Visible = false
		return
	end
	local v = best :: View
	bossBar.Visible = true
	local name = v.Root:GetAttribute("DisplayName")
	bossName.Text = "👑 " .. (if type(name) == "string" then name else "Boss")
	bossFill.Size = UDim2.fromScale(v.LastHp, 1)
	bossFill.BackgroundColor3 = if v.Enraged then ENRAGED_PURPLE elseif v.Angry then ANGRY_RED else P.HpRed
	if v.FightStart > 0 then
		local secs = math.max(0, math.floor(workspace:GetServerTimeNow() - v.FightStart))
		bossTimer.Text = string.format("⏱%d:%02d", secs // 60, secs % 60)
	else
		bossTimer.Text = ""
	end
	local helpers = v.Root:GetAttribute("Helpers")
	local share = player:GetAttribute("BossShare")
	local phases = #Config.Fight.Stagger.At + 1
	local info = string.format("Phase %d/%d  👥 %d", v.Phase3, phases, if type(helpers) == "number" then helpers else 0)
	if type(share) == "number" and share > 0 then
		info ..= string.format("   ⚔ You %d%%", math.floor(share * 100 + 0.5))
	end
	if v.Lock.Visible then
		info = "🔒 " .. Formulas.monsterGateShort(v.Zone)
	end
	bossInfo.Text = info
end

----------------------------------------------------------------------
-- Boss gate walls: solid for everyone on the server; opened on this screen once
-- the local player has beaten that boss (the server checks it too).
----------------------------------------------------------------------
local gates: { BasePart } = {}

local function gatesOpen(): { [number]: boolean }
	local out = {}
	local raw = player:GetAttribute("BossGates")
	if type(raw) == "string" then
		for k in string.gmatch(raw, "%d+") do
			out[tonumber(k) :: number] = true
		end
	end
	return out
end

local function refreshGates()
	local open = gatesOpen()
	for _, wall in gates do
		local zone = wall:GetAttribute("Zone")
		local isOpen = type(zone) == "number" and open[zone] == true
		wall.CanCollide = not isOpen
		wall.Transparency = if isOpen then 1 else 0.3
		for _, gui in wall:GetChildren() do
			if gui:IsA("SurfaceGui") then
				gui.Enabled = not isOpen
			end
		end
	end
end

local function addGate(wall: Instance)
	if not wall:IsA("BasePart") or table.find(gates, wall) then
		return
	end
	table.insert(gates, wall)
	local zone = wall:GetAttribute("Zone")
	local bossName = if type(zone) == "number" then Formulas.monsterDef(zone).Boss else "the boss"
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = 0
		gui.MaxDistance = 140
		local label = Ui.text(gui, { Text = "👑 Beat " .. bossName .. "\nto open the gate!", Size = UDim2.fromScale(0.8, 0.3),
			Position = UDim2.fromScale(0.1, 0.45), Stroke = 4 })
		label.TextScaled = true
		gui.Parent = wall
	end
	refreshGates()
end

----------------------------------------------------------------------
-- The intro trailer films its own boss: the real monsters, their tags and stomp rings
-- are hidden while it plays, then pop back in.
function MonsterView.setStageHidden(on: boolean)
	if stageHidden == on then
		return
	end
	stageHidden = on
	for _, v in views do
		if on then
			setHidden(v, true)
			v.Gui.Enabled = false
			for _, disc in { v.Ring, v.RingFill, v.Arrow, v.ArrowFill, v.Weak } do
				if disc then
					disc.Transparency = 1
				end
			end
			for _, part in v.ThornParts do
				part.Transparency = 1
			end
			for _, part in v.Stars do
				part.Transparency = 1
			end
			if v.WeakGui then
				v.WeakGui.Enabled = false
			end
		else
			v.Pop = 0 -- animate() pops it back up
			v.Gui.Enabled = v.Alive
		end
	end
end

function MonsterView.start()
	modelsFolder = Instance.new("Folder")
	modelsFolder.Name = "MonsterModels"
	modelsFolder.Parent = workspace
	buildBossBar()

	task.spawn(function()
		local folder = workspace:WaitForChild("Monsters")
		folder.ChildAdded:Connect(function(child)
			if child:IsA("BasePart") then
				watch(child)
			end
		end)
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				watch(child)
			end
		end
	end)

	local function refreshLocks()
		for _, v in views do
			refreshLock(v)
		end
	end
	CollectionService:GetInstanceAddedSignal("BossGate"):Connect(addGate)
	for _, wall in CollectionService:GetTagged("BossGate") do
		addGate(wall)
	end
	player:GetAttributeChangedSignal("BossGates"):Connect(refreshGates)
	player:GetAttributeChangedSignal("EquippedAxe"):Connect(refreshLocks)
	player:GetAttributeChangedSignal("Level"):Connect(refreshLocks)

	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		if not stageHidden then
			for _, v in views do
				animate(v, now, dt, camPos)
			end
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		updateBossBar(if hrp then hrp.Position else nil)
	end)

	Net.get(Net.ToClient.Monster).OnClientEvent:Connect(function(kind: string, ...: any)
		local args = { ... }
		if kind == "woke" then
			local bossName, zoneName = args[1], args[2]
			if type(bossName) == "string" and type(zoneName) == "string" then
				Hud.banner("👑 " .. bossName .. " woke up!", P.UiRebirth, 40, "in " .. zoneName)
				Audio.play("BossWake")
			end
		elseif kind == "defeated" then
			local name, boss, wins, _xp, helpers, pos = args[1], args[2], args[3], args[4], args[5], args[6]
			-- a beaten boss gets the big finish instead (Fight.luau)
			if type(name) == "string" and type(wins) == "number" and boss ~= true then
				local sub = if type(helpers) == "number" and helpers > 1 then "Team of " .. helpers .. "!" else nil
				Hud.banner("Beat " .. name .. "! +" .. Formulas.short(wins) .. " Wins", P.UiYellow, if boss then 46 else 34, sub)
				Audio.play("MonsterBeaten")
				if typeof(pos) == "Vector3" then
					Effects.number(pos + Vector3.new(0, 2, 0), "+" .. Formulas.short(wins), P.UiYellow, nil, true)
				end
			end
		elseif kind == "gate" then
			local nextZone = args[2]
			Hud.banner("🎉 Gate open!", P.UiGreen, 48, if type(nextZone) == "string" then "On to " .. nextZone .. "!" else nil)
			Audio.play("Reward")
		elseif kind == "closed" then
			local bossName = args[1]
			if type(bossName) == "string" then
				Hud.banner("👑 Beat " .. bossName .. " to open the gate!", P.UiRebirth, 32)
			end
		elseif kind == "blocked" then
			local text = args[1]
			if type(text) == "string" then
				Hud.banner("🔒 " .. text, Color3.fromRGB(255, 150, 150), 30)
				Audio.play("Error")
			end
		end
	end)
end

return MonsterView
