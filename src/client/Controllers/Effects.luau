--!strict
-- Local VFX: chunk debris and sparkles when plants break, floating "+239K" numbers,
-- and the level-up shockwave. Everything is pooled.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Meshes = require(Shared.Meshes)
local Ui = require(script.Parent.Ui)

local Effects = {}
Effects.ShowNumbers = true
Effects.ShowShake = true -- camera shake / FOV punch (gear button)

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local PARK = CFrame.new(0, -1000, 0)

local folder: Folder
local sparkEmitter: ParticleEmitter
local sparkPart: BasePart

type Chunk = { Part: BasePart, Vel: Vector3, Spin: Vector3, Age: number, Life: number, Size: number, Active: boolean, Rot: CFrame }
local chunks: { Chunk } = {}
local nextChunk = 1
local MAX_CHUNKS = 220

local floating = 0

local function setupPools()
	folder = Instance.new("Folder")
	folder.Name = "LocalFx"
	folder.Parent = workspace
	for _ = 1, MAX_CHUNKS do
		-- faceted mesh shard when the meshes are loaded, else a cube
		local p: BasePart = Meshes.piece("Shard", PARK, 1, Color3.new(1, 1, 1), folder)
			or Models.makePart({ Name = "Chunk", Size = Vector3.one * 0.6, CFrame = PARK, Color = Color3.new(1, 1, 1), Shadow = false }, folder)
		p.Name = "Chunk"
		p.CastShadow = false
		table.insert(chunks, { Part = p, Vel = Vector3.zero, Spin = Vector3.zero, Age = 0, Life = 0, Size = 0.6, Active = false, Rot = CFrame.identity })
	end
	sparkPart = Models.makePart({ Name = "Spark", Size = Vector3.one * 0.2, CFrame = PARK, Color = Color3.new(1, 1, 1), Shadow = false }, folder)
	sparkPart.Transparency = 1
	sparkEmitter = Instance.new("ParticleEmitter")
	sparkEmitter.Texture = SPARKLE
	sparkEmitter.Enabled = false
	sparkEmitter.LightEmission = 1
	sparkEmitter.LightInfluence = 0
	sparkEmitter.Brightness = 3
	sparkEmitter.Lifetime = NumberRange.new(0.25, 0.5)
	sparkEmitter.Speed = NumberRange.new(8, 18)
	sparkEmitter.SpreadAngle = Vector2.new(180, 180)
	sparkEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
	sparkEmitter.Transparency = NumberSequence.new(0, 1)
	sparkEmitter.Drag = 6
	sparkEmitter.Parent = sparkPart
end

function Effects.burst(pos: Vector3, colorA: Color3, colorB: Color3, count: number)
	for i = 1, count do
		local c = chunks[nextChunk]
		nextChunk = nextChunk % MAX_CHUNKS + 1
		c.Active = true
		c.Age = 0
		c.Life = 0.55 + math.random() * 0.35
		c.Size = 0.8 + math.random() * 0.7 -- chunky debris like the trailer
		c.Vel = Vector3.new((math.random() - 0.5) * 26, 14 + math.random() * 14, (math.random() - 0.5) * 26)
		c.Spin = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
		c.Rot = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		c.Part.Color = if i % 2 == 0 then colorA else colorB
		c.Part.Size = Vector3.one * c.Size
		c.Part.CFrame = CFrame.new(pos) * c.Rot
	end
end

function Effects.sparkle(pos: Vector3, color: Color3, count: number)
	sparkPart.CFrame = CFrame.new(pos)
	sparkEmitter.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	sparkEmitter:Emit(count)
end

function Effects.number(pos: Vector3, text: string, color: Color3?, prefix: string?, big: boolean?)
	if not Effects.ShowNumbers or floating >= Config.Ui.MaxFloatingNumbers then
		return
	end
	floating += 1
	local anchor = Models.makePart({ Name = "Num", Size = Vector3.one * 0.2, CFrame = CFrame.new(pos), Color = Color3.new(1, 1, 1), Shadow = false }, folder)
	anchor.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = if big then UDim2.fromOffset(320, 76) else UDim2.fromOffset(250, 58)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.StudsOffsetWorldSpace = Vector3.new(math.random() * 2 - 1, 3, 0)
	gui.Parent = anchor
	local label = Ui.text(gui, { Text = (prefix or "🪓 ") .. text, Size = UDim2.fromScale(1, 1), Stroke = 2.5, Color = color })
	local tweenInfo = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, tweenInfo, { StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 3.5, 0) }):Play()
	local fade = TweenService:Create(label, TweenInfo.new(0.35, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.55), { TextTransparency = 1 })
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(0.35, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.55), { Transparency = 1 }):Play()
	end
	fade:Play()
	fade.Completed:Once(function()
		anchor:Destroy()
		floating -= 1
	end)
end

function Effects.levelUp()
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	local ring = Models.makePart({ Name = "Shockwave", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2, 2),
		CFrame = CFrame.new(feet) * CFrame.Angles(0, 0, math.pi / 2), Color = Config.Palette.UiYellow,
		Material = Enum.Material.Neon, Shadow = false }, folder)
	ring.Transparency = 0.2
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(0.2, 34, 34), Transparency = 1 }):Play()
	task.delay(0.65, function()
		ring:Destroy()
	end)
	Effects.sparkle(root.Position, Config.Palette.UiYellow, 45)
end

-- A flat ring racing outward from the player's feet (overkill shockwave, field clear).
function Effects.shockwave(color: Color3, diameter: number, seconds: number?)
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	local ring = Models.makePart({ Name = "Shockwave", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 4, 4),
		CFrame = CFrame.new(feet) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Shadow = false }, folder)
	ring.Transparency = 0.45
	local life = seconds or 0.35
	TweenService:Create(ring, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, diameter, diameter), Transparency = 1 }):Play()
	task.delay(life + 0.05, function()
		ring:Destroy()
	end)
end

-- Mega-chop slow motion: debris moves at `scale` speed for a moment.
local slowScale = 1
local slowUntil = 0
function Effects.slowMo(scale: number, seconds: number)
	slowScale = scale
	slowUntil = os.clock() + seconds
end

-- Rebirth fireworks: coloured bursts popping above the player over about a second.
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 90, 120),
	Color3.fromRGB(255, 220, 70),
	Color3.fromRGB(110, 230, 255),
	Color3.fromRGB(150, 255, 110),
	Color3.fromRGB(210, 130, 255),
}
function Effects.fireworks(centre: Vector3)
	for i = 1, 7 do
		task.delay((i - 1) * 0.16, function()
			local pos = centre + Vector3.new((math.random() - 0.5) * 18, 9 + math.random() * 7, (math.random() - 0.5) * 18)
			local color = FIREWORK_COLORS[(i - 1) % #FIREWORK_COLORS + 1]
			Effects.sparkle(pos, color, 50)
			Effects.burst(pos, color, Color3.new(1, 1, 1), 10)
		end)
	end
end

local function update(dt: number)
	if slowUntil > os.clock() then
		dt *= slowScale
	end
	for _, c in chunks do
		if c.Active then
			c.Age += dt
			if c.Age >= c.Life then
				c.Active = false
				c.Part.CFrame = PARK
			else
				c.Vel += Vector3.new(0, -70 * dt, 0)
				c.Rot = c.Rot * CFrame.Angles(c.Spin.X * dt, c.Spin.Y * dt, c.Spin.Z * dt)
				local pos = c.Part.Position + c.Vel * dt
				local k = 1 - math.max(0, (c.Age / c.Life) - 0.6) / 0.4
				c.Part.Size = Vector3.one * math.max(c.Size * k, 0.05)
				c.Part.CFrame = CFrame.new(pos) * c.Rot
			end
		end
	end
end

-- Server batch: { x, y, z, zone, xp, flags, ... }; flags: 1 = crit, 2 = golden, 4 = overkill.
-- Returns whether the batch had a crit, a golden plant and an overkill (shockwave) break.
local CRIT_COLOR = Color3.fromRGB(255, 120, 40)
function Effects.onChopped(batch: { number }): (boolean, boolean, boolean)
	local axeIndex = Players.LocalPlayer:GetAttribute("EquippedAxe")
	local axe = Config.Axes[if type(axeIndex) == "number" then axeIndex else 1] or Config.Axes[1]
	local gold = Config.Golden.Color
	local shown = 0
	local anyCrit, anyGolden, anyOverkill = false, false, false
	for i = 1, #batch - 5, 6 do
		local pos = Vector3.new(batch[i], batch[i + 1], batch[i + 2])
		local theme = Formulas.zoneTheme(batch[i + 3])
		local flags = batch[i + 5]
		local crit = flags % 2 == 1
		local golden = (flags // 2) % 2 == 1
		local overkill = flags >= 4
		anyOverkill = anyOverkill or overkill
		anyCrit = anyCrit or crit
		anyGolden = anyGolden or golden
		if golden then
			Effects.burst(pos, gold, Color3.new(1, 1, 1), 14)
			Effects.sparkle(pos, gold, 24)
			Effects.number(pos, "+" .. Formulas.short(batch[i + 4]), gold, "⭐ ", true) -- shown even past the per-batch cap (still obeys Numbers OFF)
		elseif crit and not overkill then
			Effects.burst(pos, theme.Main, CRIT_COLOR, 11)
			Effects.sparkle(pos, CRIT_COLOR, 8)
			if shown < 4 then
				Effects.number(pos, "CRIT! +" .. Formulas.short(batch[i + 4]), CRIT_COLOR, "💥 ", true)
				shown += 1
			end
		elseif overkill then
			-- dozens can break in one tick: fewer chunks each, flung higher, numbers kept rare
			Effects.burst(pos + Vector3.new(0, 1.5, 0), theme.Main, theme.Accent, 4)
			if shown < 2 then
				Effects.number(pos, "+" .. Formulas.short(batch[i + 4]))
				shown += 1
			end
		else
			Effects.burst(pos, theme.Main, theme.Accent, 7)
			Effects.sparkle(pos, axe.Edge, 4)
			if shown < 4 then
				Effects.number(pos, "+" .. Formulas.short(batch[i + 4]))
				shown += 1
			end
		end
	end
	return anyCrit, anyGolden, anyOverkill
end

-- soft glow disc under the player's feet (the trailer's blue/green ring)
local glow: BasePart? = nil
local function updateGlow()
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local g = glow
	if not g then
		return
	end
	if root then
		local t = os.clock()
		local d = Config.Ui.FootGlowSize * (1 + 0.06 * math.sin(t * 4))
		g.Size = Vector3.new(0.1, d, d)
		g.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.9, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	else
		g.CFrame = PARK
	end
end

-- zone signs are big world signs: fade them out as the camera nears them so
-- one never covers the screen (or the phone buttons) while walking under it
local function updateSigns()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local near, far = Config.Ui.ZoneSignFadeNear, Config.Ui.ZoneSignFadeFar
	for _, anchor in CollectionService:GetTagged("ZoneSign") do
		local gui = anchor:FindFirstChildOfClass("SurfaceGui")
		if anchor:IsA("BasePart") and gui then
			local dist = (anchor.Position - cam.CFrame.Position).Magnitude
			local hidden = math.clamp((far - dist) / (far - near), 0, 1)
			gui.Enabled = hidden < 1
			for _, child in gui:GetChildren() do
				if child:IsA("TextLabel") then
					child.TextTransparency = hidden
					local stroke = child:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Transparency = hidden
					end
				end
			end
		end
	end
end

function Effects.start()
	setupPools()
	local g = Models.makePart({ Name = "FootGlow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 6, 6), CFrame = PARK,
		Color = Config.Palette.FootGlow, Material = Enum.Material.Neon, Shadow = false }, folder)
	g.Transparency = 0.55
	glow = g
	RunService.RenderStepped:Connect(function(dt: number)
		update(dt)
		updateGlow()
	end)
	task.spawn(function()
		while true do
			updateSigns()
			task.wait(0.1)
		end
	end)
end

return Effects
