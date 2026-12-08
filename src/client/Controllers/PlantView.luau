--!strict
-- Shows plant state replicated as attributes by the server:
--   Alive = false  -> hide the plant locally (no reparenting over the network)
--   Hp (0..1)      -> small green health bar above a damaged plant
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
	model:GetAttributeChangedSignal("Alive"):Connect(refreshAlive)
	model:GetAttributeChangedSignal("Hp"):Connect(refreshHp)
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
