--!strict
-- Plant Pals on the client (docs/PLAN_PALS.md): the seedlings in the greenhouse pots, the
-- hatch reveal, the pal that follows every player, and the Pal Book.
-- Display only. The server (Pals.luau) owns seeds, pots and pals and publishes them as
-- the "Seeds", "Pots", "Pals" and "EquippedPal" attributes plus the Pal remote.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local MonsterModels = require(Shared.MonsterModels)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local CameraRig = require(script.Parent.CameraRig)

local PalView = {}

local C = Config.Pals
local P = Config.Palette
local player = Players.LocalPlayer

local GREEN = Color3.fromRGB(150, 235, 120)
local LEAF = Color3.fromRGB(96, 190, 84)
local GOLD = Color3.fromRGB(255, 205, 60)
local UNKNOWN = Color3.fromRGB(44, 46, 66)
local DRAW_DISTANCE = 240

local folder: Folder

----------------------------------------------------------------------
-- Reading the attributes
----------------------------------------------------------------------
type Pot = { Species: number, Royal: boolean, ReadyAt: number, Grow: number }

-- "species:royal:readyAt:grow;..." (PlayerData.sync)
local function readPots(): { Pot }
	local out: { Pot } = {}
	local raw = player:GetAttribute("Pots")
	if type(raw) == "string" then
		for piece in string.gmatch(raw, "[^;]+") do
			local a, b, c, d = string.match(piece, "^(%d+):(%d+):(%d+):(%d+)$")
			table.insert(out, { Species = tonumber(a) or 0, Royal = b == "1", ReadyAt = tonumber(c) or 0, Grow = tonumber(d) or 0 })
		end
	end
	return out
end

-- "3_2:1;..." -> { ["3_2"] = 1 }
local function readPals(owner: Player): ({ [string]: number }, number)
	local out: { [string]: number } = {}
	local entries = 0
	local raw = owner:GetAttribute("Pals")
	if type(raw) == "string" then
		for key, count in string.gmatch(raw, "([%d_]+):(%d+)") do
			if Formulas.palParse(key) ~= nil then
				out[key] = tonumber(count) or 1
				entries += 1
			end
		end
	end
	return out, entries
end

local function seedCount(): number
	local raw = player:GetAttribute("Seeds")
	local n = 0
	if type(raw) == "string" then
		for _ in string.gmatch(raw, "%d+") do
			n += 1
		end
	end
	return n
end

local function equippedKey(owner: Player): string
	local raw = owner:GetAttribute("EquippedPal")
	return if type(raw) == "string" and Formulas.palParse(raw) ~= nil then raw else ""
end

local function myRoot(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

----------------------------------------------------------------------
-- The pal model: the zone's monster, small and friendly, dressed by rarity
----------------------------------------------------------------------
local function lerpColor(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

-- known = false builds the dark "not found yet" shape for the Pal Book.
local function buildPal(species: number, rarity: number, origin: CFrame, known: boolean): (Model, number)
	local def = Config.Monsters.Roster[species] or Config.Monsters.Roster[1]
	local theme = Config.ZoneThemes[species] or Config.ZoneThemes[1]
	local r = C.Rarities[rarity] or C.Rarities[1]
	local model, height = MonsterModels.build(def.Model, theme, r.Scale, false, origin, false)
	model.Name = "Pal"
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			-- pals are friends: no angry brows, no teeth
			if d.Name == "Brows" or d.Name == "Teeth" then
				d:Destroy()
			elseif not known then
				d.Color = UNKNOWN
				d.Material = Enum.Material.SmoothPlastic
			elseif rarity == 2 and d.Name == "Accent" then
				d.Color = lerpColor(d.Color, r.Color, 0.6)
			elseif rarity == 3 then
				if d.Name == "Body" then
					d.Color = lerpColor(d.Color, r.Color, 0.45)
				elseif d.Name == "Accent" then
					d.Color = r.Color
					d.Material = Enum.Material.Neon
				end
			elseif rarity >= 4 then
				if d.Name == "Body" then
					d.Color = GOLD
					d.Reflectance = 0.25
				elseif d.Name == "Accent" then
					-- amber, not white: on some species the accent is the biggest piece
					d.Color = Color3.fromRGB(255, 150, 30)
					d.Reflectance = 0.15
				end
			end
		end
	end
	return model, height
end

-- Sparkles for the rarer pals in the world (they don't draw inside the Pal Book).
local function addSparkles(model: Model, rarity: number)
	if rarity < 2 then
		return
	end
	local body = model:FindFirstChild("Body")
	if not body or not body:IsA("BasePart") then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), C.Rarities[rarity].Color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Rate = ({ 0, 3, 7, 12 })[math.clamp(rarity, 1, 4)]
	e.Speed = NumberRange.new(1, 2.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = 0.8
	e.Parent = body
end

----------------------------------------------------------------------
-- Greenhouse pots: a seedling that grows with the timer, and a label
----------------------------------------------------------------------
type PotView = {
	Slot: number,
	Top: Vector3, -- centre of the soil
	Label: TextLabel,
	Stem: BasePart,
	LeafA: BasePart,
	LeafB: BasePart,
	Bud: BasePart,
	Crown: BasePart,
	Species: number, -- what is drawn now (0 = nothing)
	Royal: boolean,
	Growth: number, -- 0..1
	Ready: boolean,
	WasGrowing: boolean, -- seen growing this session, so "ready" is news
	Reveal: number, -- species being revealed (the bud shakes), 0 = none
}

local potViews: { [number]: PotView } = {}
local readyAnnounced = false

local function potPart(name: string, shape: Enum.PartType, color: Color3): BasePart
	local part = Models.makePart({ Name = name, Shape = shape, Size = Vector3.one, CFrame = CFrame.new(0, -50, 0), Color = color, Shadow = false }, folder)
	part.Transparency = 1
	return part
end

local function addPot(model: Instance)
	local slot = model:GetAttribute("Slot")
	if type(slot) ~= "number" or potViews[slot] then
		return
	end
	local at = Formulas.palPotPos(slot)
	local top = Vector3.new(at.X, C.PotHeight + 0.22, at.Z)
	local anchor = potPart("Anchor", Enum.PartType.Block, Color3.new(1, 1, 1))
	anchor.CFrame = CFrame.new(top)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PotLabel"
	gui.Size = UDim2.fromScale(6, 1.7) -- narrower than the gap between pots, and every other one sits higher
	gui.StudsOffset = Vector3.new(0, if slot % 2 == 0 then 6.6 else 4.9, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Ui.text(gui, { Text = "", Size = UDim2.fromScale(1, 1), Stroke = 3 })
	potViews[slot] = {
		Slot = slot,
		Top = top,
		Label = label,
		Stem = potPart("Stem", Enum.PartType.Cylinder, LEAF),
		LeafA = potPart("Leaf", Enum.PartType.Ball, LEAF),
		LeafB = potPart("Leaf", Enum.PartType.Ball, LEAF),
		Bud = potPart("Bud", Enum.PartType.Ball, LEAF),
		Crown = potPart("Crown", Enum.PartType.Cylinder, GOLD),
		Species = 0,
		Royal = false,
		Growth = 0,
		Ready = false,
		WasGrowing = false,
		Reveal = 0,
	}
end

-- Places the seedling's parts for growth g (0..1); `wiggle` rocks the bud (radians).
local function poseSeedling(v: PotView, species: number, royal: boolean, g: number, wiggle: number)
	local show = species > 0
	for _, part in { v.Stem, v.LeafA, v.LeafB, v.Bud } do
		part.Transparency = if show then 0 else 1
	end
	v.Crown.Transparency = if show and royal then 0 else 1
	if not show then
		return
	end
	local theme = Config.ZoneThemes[species] or Config.ZoneThemes[1]
	local stemH = 0.4 + 1.5 * g
	local bud = 0.55 + 1.25 * g
	local base = CFrame.new(v.Top)
	v.Stem.Size = Vector3.new(stemH, 0.28, 0.28)
	v.Stem.CFrame = base * CFrame.new(0, stemH / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	v.LeafA.Size = Vector3.new(0.9, 0.22, 0.5) * (0.6 + 0.6 * g)
	v.LeafA.CFrame = base * CFrame.new(0.45, stemH * 0.45, 0) * CFrame.Angles(0, 0, 0.5)
	v.LeafB.Size = v.LeafA.Size
	v.LeafB.CFrame = base * CFrame.new(-0.45, stemH * 0.6, 0) * CFrame.Angles(0, 0, -0.5)
	local budCf = base * CFrame.new(0, stemH, 0) * CFrame.Angles(0, 0, wiggle) * CFrame.new(0, bud / 2 - 0.1, 0)
	v.Bud.Size = Vector3.one * bud
	v.Bud.Color = if royal then lerpColor(theme.Main, GOLD, 0.35) else theme.Main
	v.Bud.CFrame = budCf
	v.Crown.Size = Vector3.new(0.3, bud * 0.6, bud * 0.6)
	v.Crown.CFrame = budCf * CFrame.new(0, bud / 2 + 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2)
end

-- Rebuilds every pot's label and growth from the attributes (4 times a second).
local function refreshPots(): (boolean, boolean)
	local pots = readPots()
	local _, entries = readPals(player)
	local open = Formulas.palPotsOpen(entries)
	local seeds = seedCount()
	local now = workspace:GetServerTimeNow()
	local anyReady, canPlant = false, false
	for slot, pot in pots do
		if slot <= open then
			if pot.Species > 0 then
				anyReady = anyReady or pot.ReadyAt <= now
			elseif seeds > 0 then
				canPlant = true
			end
		end
	end
	for slot, v in potViews do
		local pot = pots[slot]
		local label = v.Label
		v.Royal = v.Reveal == 0 and pot ~= nil and pot.Royal and slot <= open
		if v.Reveal > 0 then
			v.Species, v.Growth, v.Ready = v.Reveal, 1, true
			label.Text = "✨ ✨ ✨"
			label.TextColor3 = GOLD
		elseif slot > open then
			v.Species, v.Ready = 0, false
			label.Text = string.format("🔒 %d pals", C.PotEntries[slot] or 0)
			label.TextColor3 = Color3.fromRGB(200, 200, 210)
		elseif pot and pot.Species > 0 then
			local left = pot.ReadyAt - now
			v.Species = pot.Species
			v.Growth = if pot.Grow > 0 then math.clamp(1 - left / pot.Grow, 0, 1) else 1
			local wasReady = v.Ready
			v.Ready = left <= 0
			if v.Ready then
				label.Text = "🎉 READY!"
				label.TextColor3 = GOLD
				if not wasReady and v.WasGrowing then
					-- finished while we were playing
					Audio.play("PalReady")
					local root = myRoot()
					if root and (root.Position - v.Top).Magnitude > 30 then
						Hud.banner("🌱 A pal is ready at home!", GREEN, 38)
					end
				end
			else
				v.WasGrowing = true
				label.Text = (if pot.Royal then "👑 " else "🌱 ") .. Formulas.clock(left)
				label.TextColor3 = if pot.Royal then GOLD else P.UiText
			end
		else
			v.Species, v.Ready, v.WasGrowing = 0, false, false
			if seeds > 0 then
				label.Text = "🌱 Plant here"
				label.TextColor3 = GREEN
			else
				label.Text = "Empty"
				label.TextColor3 = Color3.fromRGB(200, 200, 210)
			end
		end
	end
	return anyReady, canPlant
end

local function animatePots(now: number)
	for slot, v in potViews do
		if v.Species == 0 and v.Bud.Transparency == 1 then
			continue -- empty and already hidden
		end
		local royal = v.Royal
		local wiggle = 0
		if v.Reveal > 0 then
			wiggle = math.sin(now * 38) * 0.32 -- about to pop
		elseif v.Ready then
			wiggle = math.sin(now * 9) * 0.16
		elseif v.Species > 0 then
			wiggle = math.sin(now * 1.6 + slot) * 0.05
		end
		poseSeedling(v, v.Species, royal, v.Growth, wiggle)
	end
end

----------------------------------------------------------------------
-- Hatch reveal: the bud shakes, pops, and the pal jumps out
----------------------------------------------------------------------
local function reveal(slot: number, species: number, rarity: number, isNew: boolean, dupWins: number, entries: number, potOpened: boolean)
	local v = potViews[slot]
	local r = C.Rarities[rarity] or C.Rarities[1]
	local theme = Config.ZoneThemes[species] or Config.ZoneThemes[1]
	local total = Formulas.palSpeciesCount() * #C.Rarities
	local top = if v then v.Top else Formulas.palPotPos(slot) + Vector3.new(0, C.PotHeight, 0)
	if v then
		v.Reveal = species
		task.wait(0.8)
		v.Reveal = 0
		refreshPots()
	end
	-- pop!
	Effects.burst(top + Vector3.new(0, 1, 0), r.Color, theme.Main, 36)
	Effects.sparkle(top + Vector3.new(0, 2, 0), r.Color, 40 + rarity * 15)
	Audio.play(if rarity >= C.PityRarity then "HatchRare" else "Hatch")
	local name = string.upper(Formulas.palName(species, rarity))
	local sub = if isNew
		then string.format("📖 Pal Book %d/%d   ✨ XP +%d%%", entries, total, math.floor(entries * C.BookXpBonus * 100 + 0.5))
		else "You have this one: +" .. Formulas.short(dupWins) .. " Wins"
	Hud.banner((if isNew then "NEW! " else "") .. name .. "!", r.Color, 52, sub, true)
	if potOpened then
		Hud.banner("🪴 New pot unlocked!", GREEN, 40)
	end
	if rarity >= C.PityRarity then
		Effects.fireworks(top)
		if Effects.ShowShake then
			CameraRig.punch(Config.Juice.FovPunch)
			CameraRig.shake(Config.Juice.ShakeMega, 0.3)
		end
	end

	-- the pal itself: grows out of the pot, hops twice, then walks off to follow you
	local root = myRoot()
	local toward = if root then Vector3.new(root.Position.X, top.Y, root.Position.Z) else top + Vector3.xAxis
	if (toward - top).Magnitude < 0.5 then
		toward = top + Vector3.xAxis
	end
	local base = CFrame.lookAt(top, toward)
	local model = buildPal(species, rarity, base, true)
	addSparkles(model, rarity)
	model.Parent = folder
	local start = os.clock()
	while true do
		local t = os.clock() - start
		if t > 2.2 or not model.Parent then
			break
		end
		local grow = math.clamp(t / 0.3, 0.15, 1)
		local hop = math.abs(math.sin(math.max(t - 0.3, 0) * 6)) * 1.4 * math.clamp(1.6 - t, 0, 1)
		model:ScaleTo(grow)
		model:PivotTo(base * CFrame.new(0, hop, 0) * CFrame.Angles(0, if t < 0.9 then t * 7 else 0.9 * 7, 0))
		RunService.Heartbeat:Wait()
	end
	Effects.sparkle(top + Vector3.new(0, 1.5, 0), r.Color, 20)
	model:Destroy()
end

----------------------------------------------------------------------
-- The buddy: one pal trots after every player who has one
----------------------------------------------------------------------
type Follower = { Model: Model, Key: string, Pos: Vector3, Face: Vector3, Phase: number, Moving: number, Ground: number }

local followers: { [Player]: Follower } = {}

local function dropFollower(owner: Player)
	local f = followers[owner]
	if f then
		f.Model:Destroy()
		followers[owner] = nil
	end
end

local function updateFollowers(dt: number, now: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for _, owner in Players:GetPlayers() do
		local key = equippedKey(owner)
		local char = owner.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if key == "" or not root or not humanoid or humanoid.Health <= 0 or (root.Position - camPos).Magnitude > DRAW_DISTANCE then
			dropFollower(owner)
			continue
		end
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
		local right = Vector3.new(-flat.Z, 0, flat.X)
		-- the pal stays on the ground while its owner jumps or flies: the floor height is
		-- only read while the owner stands on something (R6 has no HipHeight: use the legs)
		local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		local known = followers[owner]
		local ground = if grounded or not known then root.Position.Y - legs - root.Size.Y / 2 else known.Ground
		local target = Vector3.new(root.Position.X, ground, root.Position.Z) - flat * C.FollowBehind + right * C.FollowSide

		local f = followers[owner]
		if not f or f.Key ~= key then
			dropFollower(owner)
			local species, rarity = Formulas.palParse(key)
			if not species or not rarity then
				continue
			end
			local model = buildPal(species, rarity, CFrame.new(target), true)
			addSparkles(model, rarity)
			model.Parent = folder
			local made: Follower = { Model = model, Key = key, Pos = target, Face = flat, Phase = 0, Moving = 0, Ground = ground }
			followers[owner] = made
			f = made
		end
		f.Ground = ground
		if (target - f.Pos).Magnitude > C.TeleportDistance then
			f.Pos = target
		end
		local old = f.Pos
		f.Pos = old:Lerp(target, 1 - math.exp(-C.FollowSpeed * dt))
		local step = Vector3.new(f.Pos.X - old.X, 0, f.Pos.Z - old.Z)
		local speed = step.Magnitude / math.max(dt, 1e-3)
		f.Moving += ((if speed > 1.5 then 1 else 0) - f.Moving) * math.min(1, dt * 8)
		local wantFace = if speed > 1.5 then step.Unit else flat
		local face = f.Face:Lerp(wantFace, math.min(1, dt * 10))
		f.Face = if face.Magnitude > 1e-3 then face.Unit else flat
		f.Phase += dt * C.HopsPerSecond * math.pi
		local hop = math.abs(math.sin(f.Phase)) * C.HopHeight * f.Moving + (math.sin(now * 3) * 0.05 + 0.05) * (1 - f.Moving)
		local at = f.Pos + Vector3.new(0, hop, 0)
		f.Model:PivotTo(CFrame.lookAt(at, at + f.Face) * CFrame.Angles(-0.16 * f.Moving, 0, 0))
	end
	for owner in followers do
		if owner.Parent == nil then
			dropFollower(owner)
		end
	end
end

----------------------------------------------------------------------
-- Pal Book: every species in every rarity; tap one you own to make it your buddy
----------------------------------------------------------------------
type Cell = { Button: TextButton, View: ViewportFrame, Name: TextLabel, Count: TextLabel, Stroke: UIStroke, Key: string, Species: number, Rarity: number, Shown: string }

local CELL_W, CELL_H, GAP = 148, 112, 6
local ROW_H = 26 + CELL_H + 10

local function buildBook(): (Frame, () -> ())
	local species = Formulas.palSpeciesCount()
	local rarities = #C.Rarities
	local total = species * rarities
	local panel, body = Hud.panel("Pal Book", "📖", "Hatch seeds to fill it. Tap a pal to make it your buddy.", Vector2.new(660, 560))
	local status = Ui.text(body, { Text = "", Size = UDim2.new(1, -14, 0, 26), Position = UDim2.fromOffset(4, 0), Color = GOLD, Stroke = 2, ZIndex = 12 })
	local buddy = Ui.text(body, { Text = "", Size = UDim2.new(1, -14, 0, 24), Position = UDim2.fromOffset(4, 28), Stroke = 2, ZIndex = 12 })
	local bag = Ui.text(body, { Text = "", Size = UDim2.new(1, -14, 0, 24), Position = UDim2.fromOffset(4, 54), Color = GREEN, Stroke = 2, ZIndex = 12 })
	local cells: { Cell } = {}
	local top = 84
	local hintUntil = 0
	local refreshRef: () -> () = function() end

	for s = 1, species do
		local def = Config.Monsters.Roster[s]
		local theme = Config.ZoneThemes[s] or Config.ZoneThemes[1]
		local y = top + (s - 1) * ROW_H
		Ui.text(body, { Text = string.format("%s  ·  %s", def.Name, theme.Name), Size = UDim2.new(1, -14, 0, 24), Position = UDim2.fromOffset(4, y),
			Align = Enum.TextXAlignment.Left, Color = lerpColor(theme.Main, Color3.new(1, 1, 1), 0.45), Stroke = 2, ZIndex = 12 })
		for r = 1, rarities do
			local btn = Instance.new("TextButton")
			btn.Text = ""
			btn.AutoButtonColor = true
			btn.Position = UDim2.fromOffset(4 + (r - 1) * (CELL_W + GAP), y + 26)
			btn.Size = UDim2.fromOffset(CELL_W, CELL_H)
			btn.BackgroundColor3 = P.UiCard
			btn.ZIndex = 12
			btn.Parent = body
			Ui.corner(btn, 8)
			local stroke = Ui.stroke(btn, 2, C.Rarities[r].Color, true)
			local view = Instance.new("ViewportFrame")
			view.BackgroundTransparency = 1
			view.Size = UDim2.new(1, -8, 0, CELL_H - 34)
			view.Position = UDim2.fromOffset(4, 4)
			view.Ambient = Color3.fromRGB(190, 190, 190)
			view.LightColor = Color3.new(1, 1, 1)
			view.LightDirection = Vector3.new(-0.4, -1, 0.6)
			view.ZIndex = 13
			view.Parent = btn
			local name = Ui.text(btn, { Text = "???", Size = UDim2.new(1, -8, 0, 24), Position = UDim2.new(0, 4, 1, -28), Color = C.Rarities[r].Color, Stroke = 2, ZIndex = 14 })
			local count = Ui.text(btn, { Text = "", Size = UDim2.fromOffset(52, 22), Position = UDim2.new(1, -56, 0, 4), Align = Enum.TextXAlignment.Right, Stroke = 2, ZIndex = 14 })
			local cell: Cell = { Button = btn, View = view, Name = name, Count = count, Stroke = stroke, Key = Formulas.palKey(s, r), Species = s, Rarity = r, Shown = "" }
			table.insert(cells, cell)
			btn.Activated:Connect(function()
				Audio.play("Click")
				local owned = readPals(player)
				if owned[cell.Key] then
					-- tapping your buddy again sends it home
					Net.get(Net.ToServer.EquipPal):FireServer(if equippedKey(player) == cell.Key then "" else cell.Key)
				else
					-- banners sit behind an open panel, so the hint goes in the book itself
					hintUntil = os.clock() + 2.5
					status.Text = string.format("Not found yet! Hatch %s seeds to find it", def.Name)
					task.delay(2.6, function()
						if os.clock() >= hintUntil then
							refreshRef()
						end
					end)
				end
			end)
		end
	end
	-- a fixed canvas: automatic sizing can come up short under the HUD's UIScale
	if body:IsA("ScrollingFrame") then
		body.AutomaticCanvasSize = Enum.AutomaticSize.None
		body.CanvasSize = UDim2.fromOffset(0, top + species * ROW_H + 6)
	end

	local function draw(cell: Cell, known: boolean)
		local shown = if known then "known" else "unknown"
		if cell.Shown == shown then
			return
		end
		cell.Shown = shown
		cell.View:ClearAllChildren()
		local model, height = buildPal(cell.Species, cell.Rarity, CFrame.new(), known)
		model.Parent = cell.View
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		local mid = Vector3.new(0, height * 0.5, 0)
		cam.CFrame = CFrame.lookAt(mid + Vector3.new(height * 0.9, height * 0.35, -height * 2.5), mid)
		cam.Parent = cell.View
		cell.View.CurrentCamera = cam
	end

	local function refresh()
		local owned, entries = readPals(player)
		local equipped = equippedKey(player)
		if os.clock() >= hintUntil then
			status.Text = string.format("📖 %d/%d pals   ✨ XP +%d%%", entries, total, math.floor(entries * C.BookXpBonus * 100 + 0.5))
		end
		local species2, rarity2 = Formulas.palParse(equipped)
		if species2 and rarity2 then
			buddy.Text = string.format("🐾 Buddy: %s  (Wins +%d%%)", Formulas.palName(species2, rarity2), math.floor(C.Rarities[rarity2].WinsBonus * 100 + 0.5))
			buddy.TextColor3 = C.Rarities[rarity2].Color
		else
			buddy.Text = "🐾 No buddy yet: hatch a seed in the greenhouse"
			buddy.TextColor3 = P.UiText
		end
		bag.Text = string.format("🌱 Seeds %d/%d   🪴 Pots %d/%d", seedCount(), C.SeedBag, Formulas.palPotsOpen(entries), Formulas.palPotCount())
		-- the models are only built while the book is open (40 small viewports)
		if not panel.Visible then
			return
		end
		for _, cell in cells do
			local count = owned[cell.Key]
			cell.Name.Text = if count then C.Rarities[cell.Rarity].Name else "???"
			cell.Count.Text = if count and count > 1 then "x" .. count else ""
			local isBuddy = equipped == cell.Key
			cell.Stroke.Thickness = if isBuddy then 5 else 2
			cell.Stroke.Color = if isBuddy then GREEN else C.Rarities[cell.Rarity].Color
			cell.Button.BackgroundColor3 = if isBuddy then Color3.fromRGB(60, 110, 70) else P.UiCard
		end
	end
	refreshRef = refresh
	-- the little models are built a row at a time while the book is open, so opening
	-- it never stalls a phone; after that only a changed entry is rebuilt
	local building = false
	local function buildModels()
		if building then
			return
		end
		building = true
		for i, cell in cells do
			if not panel.Visible then
				break
			end
			local before = cell.Shown
			draw(cell, readPals(player)[cell.Key] ~= nil)
			if cell.Shown ~= before and i % #C.Rarities == 0 then
				task.wait()
			end
		end
		building = false
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		refresh()
		if panel.Visible then
			task.spawn(buildModels)
		end
	end)
	player:GetAttributeChangedSignal("Pals"):Connect(function()
		if panel.Visible then
			task.spawn(buildModels)
		end
	end)
	return panel, refresh
end

----------------------------------------------------------------------
-- Start
----------------------------------------------------------------------
function PalView.start()
	folder = Instance.new("Folder")
	folder.Name = "PalsLocal"
	folder.Parent = workspace

	for _, pot in CollectionService:GetTagged("PalPot") do
		addPot(pot)
	end
	CollectionService:GetInstanceAddedSignal("PalPot"):Connect(addPot)

	local panel, refreshBook = buildBook()
	local btn, dot = Hud.leftButton("Pals", "Pals", Color3.fromRGB(170, 240, 120), Color3.fromRGB(60, 170, 70))
	btn.Activated:Connect(function()
		Hud.toggle(panel)
	end)
	for _, name in { "Pals", "EquippedPal", "Seeds", "Pots" } do
		player:GetAttributeChangedSignal(name):Connect(refreshBook)
	end
	refreshBook()

	-- labels, growth and the "something to do at home" dot
	task.spawn(function()
		while true do
			local anyReady, canPlant = refreshPots()
			dot.Visible = anyReady or canPlant
			if not readyAnnounced then
				-- once, on joining: a pal that finished growing while you were away
				readyAnnounced = true
				if anyReady then
					task.delay(4, function()
						Hud.banner("🌱 A pal is ready in the greenhouse!", GREEN, 38)
					end)
				end
			end
			task.wait(0.25)
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		animatePots(now)
		updateFollowers(dt, now)
	end)
	Players.PlayerRemoving:Connect(dropFollower)

	Net.get(Net.ToClient.Pal).OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any, e: any, f: any, g: any)
		if kind == "seed" then
			local species = if type(a) == "number" then a else 1
			local royal = b == true
			local def = Config.Monsters.Roster[species] or Config.Monsters.Roster[1]
			Audio.play("Seed")
			if typeof(c) == "Vector3" then
				Effects.number(c, if royal then "Royal seed!" else "Seed!", if royal then GOLD else GREEN, if royal then "👑 " else "🌱 ", true)
				Effects.sparkle(c, GREEN, 18)
			end
			if d == true then
				Hud.banner("🌱 You found a seed!", GREEN, 46, "Plant it in the greenhouse at home", true)
			elseif royal then
				Hud.banner("👑 Royal " .. def.Name .. " seed!", GOLD, 42, "Rare or better. Plant it at home")
			end
		elseif kind == "full" then
			Hud.banner("🌱 Seed bag full!", GREEN, 38, "Plant some in the greenhouse at home")
		elseif kind == "planted" then
			Audio.play("Plant")
			local v = potViews[if type(a) == "number" then a else 0]
			if v then
				v.WasGrowing = true
				Effects.sparkle(v.Top + Vector3.new(0, 0.5, 0), GREEN, 24)
			end
			refreshPots()
		elseif kind == "hatched" then
			if type(a) == "number" and type(b) == "number" and type(c) == "number" then
				task.spawn(reveal, a, b, c, d == true, if type(e) == "number" then e else 0, if type(f) == "number" then f else 0, g == true)
			end
		end
	end)
end

return PalView
