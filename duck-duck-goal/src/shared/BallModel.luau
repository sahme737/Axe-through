--!strict
-- The beach ball: a white sphere with three coloured stripes through the poles (flattened
-- ellipsoids that poke out of the sphere along great circles) and white pole caps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))

local BallModel = {}

-- the v3 pieces, for MeshKit.preload
BallModel.Meshes = { "Ball3PanelA", "Ball3PanelB", "Ball3PanelC", "Ball3PanelWhite", "Ball3Cap" }

local function weldTo(root: BasePart, p: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
end

-- Builds the ball. Returns the model and its collision root.
function BallModel.build(panelSet: number): (Model, Part)
	local r = Config.Ball.Radius
	local model = Instance.new("Model")
	model.Name = "Ball"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Shape = Enum.PartType.Ball
	root.Size = Vector3.one * (2 * r)
	root.Color = Color3.fromRGB(250, 250, 246)
	root.Material = Enum.Material.SmoothPlastic
	root.Reflectance = 0.08
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CustomPhysicalProperties =
		PhysicalProperties.new(Config.Ball.Density, Config.Ball.Friction, Config.Ball.Elasticity, 1, 1)
	root.Parent = model
	model.PrimaryPart = root

	local colors = Config.Colors.BallPanels[panelSet] or Config.Colors.BallPanels[1]
	if MeshKit.ready(table.unpack(BallModel.Meshes)) then
		-- v3 glossy vinyl: the same five pieces, UV-mapped and wearing the Ball3 PBR maps (seams,
		-- logo, shine) over their part colour
		root.Transparency = 1
		local white = Color3.fromRGB(250, 250, 246)
		for i, name in { "Ball3PanelA", "Ball3PanelB", "Ball3PanelC" } do
			local gore = MeshKit.welded(model, root, name, colors[i] or white)
			gore.Reflectance = 0
			gore:SetAttribute("PanelIndex", i)
		end
		MeshKit.welded(model, root, "Ball3PanelWhite", white).Reflectance = 0
		MeshKit.welded(model, root, "Ball3Cap", white).Reflectance = 0
		return model, root
	end
	if MeshKit.has("BallPanelA", "BallPanelB", "BallPanelC", "BallPanelWhite", "BallCap") then
		-- smooth gores: colour and white alternate around the ball; the root itself is hidden
		root.Transparency = 1
		local white = Color3.fromRGB(250, 250, 246)
		local names = { "BallPanelA", "BallPanelB", "BallPanelC" }
		for i, name in names do
			local gore = MeshKit.welded(model, root, name, colors[i] or white)
			gore.Reflectance = 0.08
			gore:SetAttribute("PanelIndex", i)
		end
		MeshKit.welded(model, root, "BallPanelWhite", white).Reflectance = 0.08
		MeshKit.welded(model, root, "BallCap", white)
		return model, root
	end
	for i, color in colors do
		local band = Instance.new("Part")
		band.Name = "Stripe" .. i
		band:SetAttribute("PanelIndex", i)
		band.Size = Vector3.new(2 * r * 1.07, 2 * r * 1.07, 2 * r * 0.55)
		band.Color = color
		band.Material = Enum.Material.SmoothPlastic
		band.Reflectance = 0.08
		band.CanCollide = false
		band.CanQuery = false
		band.CanTouch = false
		band.Massless = true
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = band
		-- each stripe is a great circle through the Y poles, 60 degrees apart
		band.CFrame = root.CFrame * CFrame.Angles(0, math.rad((i - 1) * 60), 0)
		weldTo(root, band)
		band.Parent = model
	end
	for _, y in { 1, -1 } do
		local cap = Instance.new("Part")
		cap.Name = "Cap"
		cap.Size = Vector3.new(r * 0.75, r * 0.3, r * 0.75)
		cap.Color = Color3.fromRGB(250, 250, 246)
		cap.Material = Enum.Material.SmoothPlastic
		cap.CanCollide = false
		cap.CanQuery = false
		cap.CanTouch = false
		cap.Massless = true
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = cap
		cap.CFrame = root.CFrame * CFrame.new(0, y * r * 0.96, 0)
		weldTo(root, cap)
		cap.Parent = model
	end
	return model, root
end

return BallModel
