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
}

local views: { [BasePart]: View } = {}
local stageHidden = false -- the intro trailer is playing (MonsterView.setStageHidden)
local updateRing: (View, number, number) -> ()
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
			for _, disc in { v.Ring, v.RingFill } do
				if disc then
					disc.Transparency = 1
				end
			end
		end
	end
	local function refreshHp()
		local hp = root:GetAttribute("Hp")
		local f = if type(hp) == "number" then math.clamp(hp, 0, 1) else 1
		v.Fill.Size = UDim2.fromScale(f, 1)
		if f < v.LastHp - 1e-4 then
			v.HitAt = os.clock()
		end
		v.LastHp = f
	end
	local function refreshAttack()
		local at = root:GetAttribute("AttackAt")
		if type(at) == "number" then
			v.AttackAt = at
		else
			if v.AttackAt > 0 and v.Boss and v.Alive then
				v.SlamAt = os.clock() -- the stomp just landed
				local cam = workspace.CurrentCamera
				if cam and (cam.CFrame.Position - v.Cf.Position).Magnitude < 90 then
					Audio.play("Stomp")
				end
			end
			v.AttackAt = 0
		end
	end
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

local function flatDisc(name: string, color: Color3): BasePart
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
		for _, disc in { v.Ring, v.RingFill } do
			if disc then
				disc.Transparency = 1
			end
		end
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
	local wobble = if sinceHit < 0.35 then math.sin(sinceHit * 40) * 0.18 * (1 - sinceHit / 0.35) else 0
	-- rise out of the ground when (re)spawning
	local rise = (1 - v.Pop) * -v.Height

	-- attack wind-up: minions lean back with a "!", bosses rear up then slam
	local windup = 0
	local lean = 0
	local untilHit = if v.AttackAt > 0 then v.AttackAt - workspace:GetServerTimeNow() else -1
	if untilHit > 0 then
		local total = if v.Boss then Config.Combat.BossWindup else Config.Combat.MinionWindup
		local k = 1 - math.clamp(untilHit / total, 0, 1)
		if v.Boss then
			windup = math.sin(k * math.pi * 0.5) * 1.6 * v.Scale
		else
			lean = -0.35 * k
		end
	end
	v.Alert.Visible = untilHit > 0 and not v.Boss
	if v.Boss then
		updateRing(v, untilHit, now)
	end

	v.Model:PivotTo(v.Cf * CFrame.new(0, hop + idle + rise + windup, 0) * CFrame.Angles(wobble + lean, 0, waddle))

	-- flash toward white just after a hit (only touch colours when the state changes)
	local flashing = sinceHit < 0.12
	if flashing ~= v.Flashing then
		v.Flashing = flashing
		for part, color in v.Colors do
			part.Color = if flashing then color:Lerp(Color3.new(1, 1, 1), 0.55) else color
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
	bossName = Ui.text(bossBar, { Text = "", Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 4), Color = P.UiYellow, Stroke = 2.5, TextSize = 24 })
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
	local helpers = v.Root:GetAttribute("Helpers")
	local share = player:GetAttribute("BossShare")
	local info = "👥 " .. tostring(if type(helpers) == "number" then helpers else 0)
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
			for _, disc in { v.Ring, v.RingFill } do
				if disc then
					disc.Transparency = 1
				end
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
			if type(name) == "string" and type(wins) == "number" then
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
