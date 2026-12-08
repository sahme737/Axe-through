--!strict
-- Shows plant state replicated as attributes by the server:
--   Alive = false  -> hide the plant locally (no reparenting over the network)
--   Hp (0..1)      -> small green health bar above a damaged plant
--   Golden = true  -> tint the plant gold, add sparkles and a floating star
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PlantView = {}

local bars: { [Model]: Frame } = {}

-- Local-only changes: the server never writes Transparency/CastShadow on plants.
local shadowOrig: { [BasePart]: boolean } = {}

local function setVisible(model: Model, visible: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Body" then -- Body is the invisible collider
			local orig = shadowOrig[d]
			if orig == nil then
				orig = d.CastShadow
				shadowOrig[d] = orig
			end
			d.Transparency = if visible then 0 else 1
			d.CastShadow = visible and orig
		end
	end
end

local function removeBar(model: Model)
	local fill = bars[model]
	if fill then
		bars[model] = nil
		local gui = fill:FindFirstAncestorOfClass("BillboardGui")
		if gui then
			gui:Destroy()
		end
	end
end

local function showBar(model: Model, fraction: number)
	local fill = bars[model]
	if not fill then
		-- adorn the upright collider box: StudsOffsetWorldSpace follows the adornee's
		-- rotation, and several plants' visual parts are rotated cylinders
		local body = model.PrimaryPart
		if not body then
			return
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "Hp"
		gui.Size = UDim2.new(3.4, 0, 0.42, 0)
		gui.StudsOffsetWorldSpace = Vector3.new(0, Config.World.HpBarHeight - body.Size.Y / 2, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 90
		gui.Adornee = body
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.BackgroundColor3 = Color3.new(0, 0, 0)
		back.BorderSizePixel = 0
		back.Parent = gui
		local f = Instance.new("Frame")
		f.Position = UDim2.fromScale(0.04, 0.15)
		f.BackgroundColor3 = Config.Palette.UiBarGreen
		f.BorderSizePixel = 0
		f.Parent = back
		gui.Parent = body
		bars[model] = f
		fill = f
	end
	(fill :: Frame).Size = UDim2.fromScale(0.92 * math.clamp(fraction, 0, 1), 0.7)
end

-- Golden plants: local tint + sparkles + star. Original colours are kept to restore.
local colorOrig: { [BasePart]: Color3 } = {}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function setGolden(model: Model, golden: boolean)
	local gold = Config.Golden.Color
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Body" then
			if golden then
				if colorOrig[d] == nil then
					colorOrig[d] = d.Color
				end
				d.Color = (colorOrig[d] :: Color3):Lerp(gold, Config.Golden.Tint)
			else
				local orig = colorOrig[d]
				if orig then
					d.Color = orig
					colorOrig[d] = nil
				end
			end
		end
	end
	local body = model.PrimaryPart
	if not body then
		return
	end
	local fx = body:FindFirstChild("GoldenFx")
	if golden and not fx then
		local folder = Instance.new("Folder")
		folder.Name = "GoldenFx"
		-- emit from an attachment at plant height (the Body collider is 12 studs tall)
		local attach = Instance.new("Attachment")
		attach.Name = "GoldenSparkle"
		attach.Position = Vector3.new(0, -body.Size.Y / 2 + 2, 0)
		attach.Parent = body
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = SPARKLE
		emitter.Rate = 6
		emitter.Lifetime = NumberRange.new(0.6, 1.1)
		emitter.Speed = NumberRange.new(1, 3)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), gold)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		emitter.Parent = attach
		local star = Instance.new("BillboardGui")
		star.Name = "GoldenStar"
		star.Size = UDim2.fromScale(2.4, 2.4)
		star.StudsOffset = Vector3.new(0, Config.World.HpBarHeight - body.Size.Y / 2 + 1.6, 0)
		star.LightInfluence = 0
		star.MaxDistance = 120
		star.Adornee = body
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = "⭐"
		label.TextScaled = true
		label.Parent = star
		star.Parent = folder
		folder.Parent = body
	elseif not golden and fx then
		fx:Destroy()
		local emitter = body:FindFirstChild("GoldenSparkle")
		if emitter then
			emitter:Destroy()
		end
	end
end

local function watch(model: Model)
	local function refreshAlive()
		local alive = model:GetAttribute("Alive") ~= false
		setVisible(model, alive)
		if not alive then
			removeBar(model)
		end
	end
	local function refreshHp()
		local hp = model:GetAttribute("Hp")
		if type(hp) == "number" and hp < 1 and model:GetAttribute("Alive") ~= false then
			showBar(model, hp)
		else
			removeBar(model)
		end
	end
	local function refreshGolden()
		setGolden(model, model:GetAttribute("Golden") == true and model:GetAttribute("Alive") ~= false)
	end
	model:GetAttributeChangedSignal("Alive"):Connect(refreshAlive)
	model:GetAttributeChangedSignal("Hp"):Connect(refreshHp)
	model:GetAttributeChangedSignal("Golden"):Connect(refreshGolden)
	model:GetAttributeChangedSignal("Alive"):Connect(refreshGolden)
	refreshGolden()
	if model:GetAttribute("Alive") == false then
		refreshAlive()
	end
	refreshHp()
end

function PlantView.start()
	task.spawn(function()
		local plants = workspace:WaitForChild("Plants")
		plants.DescendantAdded:Connect(function(d)
			if d:IsA("Model") and d.Name == "Plant" then
				watch(d)
			end
		end)
		for _, d in plants:GetDescendants() do
			if d:IsA("Model") and d.Name == "Plant" then
				watch(d)
			end
		end
	end)
end

return PlantView
