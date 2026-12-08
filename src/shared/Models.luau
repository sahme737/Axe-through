--!strict
-- Models for the world. When the milestone 3 meshes are loaded (Meshes.luau,
-- ids in Config.Meshes) each builder uses them; otherwise it falls back to the
-- original primitive-Part look, so the place always works.
local Config = require(script.Parent.Config)
local Meshes = require(script.Parent.Meshes)

local Models = {}

local CYL_UP = CFrame.Angles(0, 0, math.pi / 2) -- Cylinder axis X -> Y
local MATERIAL = Enum.Material.SmoothPlastic

type PartProps = {
	Name: string?,
	Shape: Enum.PartType?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Collide: boolean?,
	Shadow: boolean?,
	Wedge: boolean?,
}

local function makePart(props: PartProps, parent: Instance): BasePart
	local p: BasePart
	if props.Wedge then
		p = Instance.new("WedgePart")
	else
		local part = Instance.new("Part")
		part.Shape = props.Shape or Enum.PartType.Block
		p = part
	end
	p.Name = props.Name or "Part"
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or MATERIAL
	p.Anchored = true
	p.CanCollide = props.Collide == true
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = props.Shadow ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
Models.makePart = makePart

local function shade(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end
Models.shade = shade

----------------------------------------------------------------------
-- Axe: pivot at the head. Handle points down local -Z (toward the player
-- when posed with CFrame.lookAt(head, playerCentre)). Double blade along +/-X.
----------------------------------------------------------------------
local AXE_PIECES = { "AxeBlade", "AxeEdge", "AxeHandle", "AxeMetal" }
local AXE_HEAD_Y = 5.4 -- MeshData: blade centre height of the mesh axe

function Models.buildAxe(def: Config.AxeDef, scale: number?): Model
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = def.Name
	local o = CFrame.identity
	local bladeMat = if def.Glow then Enum.Material.Neon else MATERIAL

	if Meshes.has(AXE_PIECES) then
		-- mesh axe stands along +Y with the head at AXE_HEAD_Y; turn it so the
		-- head sits at the pivot and the handle runs down local -Z
		local ms = s * Config.MeshScale.Axe
		local origin = o * CFrame.new(0, 0, -AXE_HEAD_Y * ms) * CFrame.Angles(math.pi / 2, 0, 0)
		local core = Meshes.piece("AxeBlade", origin, ms, def.Blade, model, bladeMat)
		if core then
			core.Name = "Core"
		end
		Meshes.piece("AxeEdge", origin, ms, def.Edge, model, bladeMat)
		Meshes.piece("AxeHandle", origin, ms, def.Handle, model)
		Meshes.piece("AxeMetal", origin, ms, shade(def.Blade, 0.55):Lerp(Color3.fromRGB(140, 144, 152), 0.6), model)
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				d.CastShadow = d.Name == "Core"
			end
		end
		model.WorldPivot = o
		return model
	end

	makePart({ Name = "Handle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.8, 0.34, 0.34) * s,
		CFrame = o * CFrame.new(0, 0, -2.0 * s) * CFrame.Angles(0, math.pi / 2, 0), Color = def.Handle, Shadow = false }, model)
	makePart({ Name = "Pommel", Shape = Enum.PartType.Ball, Size = Vector3.new(0.55, 0.55, 0.55) * s,
		CFrame = o * CFrame.new(0, 0, -3.95 * s), Color = def.Blade, Shadow = false }, model)
	makePart({ Name = "Core", Size = Vector3.new(0.7, 0.5, 0.9) * s, CFrame = o, Color = shade(def.Blade, 0.75) }, model)
	makePart({ Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6) * s,
		CFrame = o * CFrame.new(0, 0, 0.55 * s), Color = def.Edge, Shadow = false }, model)

	for _, side in { -1, 1 } do
		-- blade body (flat, thin in Y)
		makePart({ Name = "Blade", Size = Vector3.new(1.1, 0.22, 1.3) * s,
			CFrame = o * CFrame.new(side * 0.85 * s, 0, 0), Color = def.Blade }, model)
		-- rounded outer edge: a flat disc
		makePart({ Name = "Edge", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2.3, 2.3) * s,
			CFrame = o * CFrame.new(side * 1.45 * s, 0, 0) * CYL_UP, Color = def.Blade, Material = bladeMat }, model)
		-- bright bevel along the cutting edge
		makePart({ Name = "Bevel", Size = Vector3.new(0.3, 0.26, 1.7) * s,
			CFrame = o * CFrame.new(side * 2.5 * s, 0, 0), Color = def.Edge, Material = bladeMat, Shadow = false }, model)
	end
	model.WorldPivot = o
	return model
end

----------------------------------------------------------------------
-- Plants. Each builder returns its main visual part ("Core"); buildPlant then
-- adds an invisible box "Body" (the PrimaryPart and the only collider). The
-- box is wider than the gaps and taller than a jump, so a living plant always
-- blocks the player, whatever the zone's art looks like.
----------------------------------------------------------------------
type Builder = (model: Model, cf: CFrame, t: Config.ZoneTheme, rng: Random) -> BasePart

local function spikes(model: Model, centre: CFrame, radius: number, count: number, color: Color3, rng: Random)
	for i = 1, count do
		local yaw = (i / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local pitch = rng:NextNumber(-0.2, 0.9)
		local dir = Vector3.new(math.cos(yaw) * math.cos(pitch), math.sin(pitch), math.sin(yaw) * math.cos(pitch))
		local pos = centre.Position + dir * radius
		makePart({ Size = Vector3.new(0.45, 0.45, 0.9), CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, 0, math.pi / 4),
			Color = color, Shadow = false }, model)
	end
end

local builders: { [string]: Builder } = {}

builders.bush = function(model, cf, t, rng)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 3.2, CFrame = cf * CFrame.new(0, 1.5, 0),
		Color = t.Main, Collide = true }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, CFrame = cf * CFrame.new(0.8, 2.5, 0.3),
		Color = shade(t.Main, 1.12) }, model)
	spikes(model, cf * CFrame.new(0, 1.7, 0), 1.6, 5, t.Accent, rng)
	return body
end

builders.tree = function(model, cf, t, rng)
	makePart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.4, 0.7, 0.7), CFrame = cf * CFrame.new(0, 1.2, 0) * CYL_UP,
		Color = Config.Palette.TreeTrunk }, model)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 3.4, CFrame = cf * CFrame.new(0, 3.1, 0),
		Color = t.Main, Collide = true }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, CFrame = cf * CFrame.new(-0.9, 3.9, 0.4),
		Color = shade(t.Main, 1.1) }, model)
	spikes(model, cf * CFrame.new(0, 3.2, 0), 1.7, 5, t.Accent, rng)
	return body
end

local function bladeClump(model: Model, cf: CFrame, t: Config.ZoneTheme, rng: Random, count: number, width: number, height: number)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 2.6, 2.6),
		CFrame = cf * CFrame.new(0, 0.4, 0) * CYL_UP, Color = shade(t.Main, 0.7), Collide = true }, model)
	for i = 1, count do
		local yaw = (i / count) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local tilt = rng:NextNumber(0.15, 0.45)
		local h = height * rng:NextNumber(0.8, 1.2)
		local base = cf * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -0.5) * CFrame.Angles(-tilt, 0, 0)
		makePart({ Wedge = true, Size = Vector3.new(0.2, h, width), CFrame = base * CFrame.new(0, h / 2, 0),
			Color = if i % 2 == 0 then t.Accent else t.Main, Shadow = i % 2 == 0 }, model)
	end
	return body
end

builders.grass = function(model, cf, t, rng)
	return bladeClump(model, cf, t, rng, 7, 1.0, 3.4)
end

builders.reed = function(model, cf, t, rng)
	return bladeClump(model, cf, t, rng, 9, 0.5, 4.2)
end

builders.cactus = function(model, cf, t, rng)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.0, 1.9, 1.9),
		CFrame = cf * CFrame.new(0, 1.5, 0) * CYL_UP, Color = t.Main, Collide = true }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.9, CFrame = cf * CFrame.new(0, 3.0, 0), Color = t.Main }, model)
	-- side pad
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = cf * CFrame.new(1.1, 2.0, 0.2),
		Color = shade(t.Main, 1.1) }, model)
	for _ = 1, 3 do
		local a = rng:NextNumber(0, math.pi * 2)
		makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6,
			CFrame = cf * CFrame.new(math.cos(a) * 0.7, 3.6 + rng:NextNumber(-0.2, 0.2), math.sin(a) * 0.7), Color = t.Accent, Shadow = false }, model)
	end
	return body
end

builders.bulb = function(model, cf, t, rng)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 2.8, CFrame = cf * CFrame.new(0, 1.3, 0),
		Color = t.Main, Collide = true }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.3, CFrame = cf * CFrame.new(0, 2.6, 0), Color = shade(t.Main, 1.06) }, model)
	for i = 1, 3 do
		local a = i * 2.1 + rng:NextNumber(-0.3, 0.3)
		makePart({ Wedge = true, Size = Vector3.new(0.18, 1.8, 0.5),
			CFrame = cf * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(-0.35, 0, 0), Color = t.Accent, Shadow = false }, model)
	end
	return body
end

builders.crystal = function(model, cf, t, rng)
	local body = makePart({ Name = "Body", Size = Vector3.new(1.5, 3.4, 1.5), CFrame = cf * CFrame.new(0, 1.6, 0) * CFrame.Angles(0.1, rng:NextNumber(0, 3), 0.12),
		Color = t.Main, Collide = true }, model)
	makePart({ Size = Vector3.new(0.9, 0.9, 0.9), CFrame = body.CFrame * CFrame.new(0, 1.9, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4),
		Color = t.Accent, Material = Enum.Material.Neon, Shadow = false }, model)
	for _, side in { -1, 1 } do
		local c = cf * CFrame.new(side * 0.9, 1.0, rng:NextNumber(-0.5, 0.5)) * CFrame.Angles(0, 0, side * -0.5)
		makePart({ Size = Vector3.new(0.8, 2.0, 0.8), CFrame = c, Color = shade(t.Main, 1.25) }, model)
		makePart({ Size = Vector3.new(0.5, 0.5, 0.5), CFrame = c * CFrame.new(0, 1.15, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4),
			Color = t.Accent, Material = Enum.Material.Neon, Shadow = false }, model)
	end
	return body
end

builders.pod = function(model, cf, t, rng)
	makePart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 0.5, 0.5), CFrame = cf * CFrame.new(0, 0.6, 0) * CYL_UP,
		Color = shade(t.Main, 0.8) }, model)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 2.7, CFrame = cf * CFrame.new(0, 2.0, 0),
		Color = t.Main, Collide = true }, model)
	spikes(model, cf * CFrame.new(0, 2.2, 0), 1.35, 5, Color3.fromRGB(250, 250, 250), rng)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = cf * CFrame.new(0, 2.2, -1.1), Color = t.Accent, Shadow = false }, model)
	return body
end

builders.shroom = function(model, cf, t, rng)
	makePart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 1.0, 1.0), CFrame = cf * CFrame.new(0, 0.8, 0) * CYL_UP,
		Color = Color3.fromRGB(245, 232, 210) }, model)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * 3.0, CFrame = cf * CFrame.new(0, 2.0, 0),
		Color = t.Main, Collide = true }, model)
	spikes(model, cf * CFrame.new(0, 2.2, 0), 1.45, 5, t.Accent, rng)
	return body
end

builders.coral = function(model, cf, t, rng)
	local body = makePart({ Name = "Body", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.0, 2.4, 2.4),
		CFrame = cf * CFrame.new(0, 0.5, 0) * CYL_UP, Color = shade(t.Main, 0.85), Collide = true }, model)
	for i = 1, 5 do
		local yaw = i * 1.256 + rng:NextNumber(-0.2, 0.2)
		local tilt = rng:NextNumber(0.25, 0.6)
		local len = rng:NextNumber(2.2, 3.4)
		local base = cf * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-tilt, 0, 0)
		makePart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 0.45, 0.45), CFrame = base * CFrame.new(0, len / 2, 0) * CYL_UP,
			Color = t.Main, Shadow = i % 2 == 0 }, model)
		makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, CFrame = base * CFrame.new(0, len, 0), Color = t.Accent, Shadow = false }, model)
	end
	return body
end

-- mesh pieces per plant style; colour = function of the zone theme
type PieceColor = (t: Config.ZoneTheme) -> Color3
local PLANT_MESHES: { [string]: { { Name: string, Color: PieceColor } } } = {
	bush = { { Name = "ThornBody", Color = function(t) return t.Main end }, { Name = "ThornSpikes", Color = function(t) return t.Accent end } },
	tree = { { Name = "BlossomCanopy", Color = function(t) return t.Main end },
		{ Name = "BlossomTrunk", Color = function(_t) return Config.Palette.TreeTrunk end } },
	grass = { { Name = "WheatLeaves", Color = function(t) return t.Main end }, { Name = "WheatBase", Color = function(t) return shade(t.Main, 0.6) end } },
	cactus = { { Name = "CactusBody", Color = function(t) return t.Main end }, { Name = "CactusFlowers", Color = function(t) return t.Accent end } },
	bulb = { { Name = "OnionBody", Color = function(t) return t.Main end }, { Name = "OnionLeaves", Color = function(t) return t.Accent end } },
	reed = { { Name = "ReedBlades", Color = function(t) return t.Main end }, { Name = "ReedHeads", Color = function(t) return shade(t.Main, 0.55) end } },
	crystal = { { Name = "CrystalBody", Color = function(t) return t.Main end }, { Name = "CrystalTips", Color = function(t) return t.Accent end } },
	pod = { { Name = "PodBody", Color = function(t) return t.Main end }, { Name = "PodStalk", Color = function(t) return shade(t.Main, 1.08) end },
		{ Name = "PodBands", Color = function(t) return shade(t.Main, 0.7) end }, { Name = "PodSpikes", Color = function(_t) return Color3.fromRGB(244, 240, 232) end },
		{ Name = "PodSpots", Color = function(t) return t.Accent end } },
	shroom = { { Name = "ShroomCap", Color = function(t) return t.Main end }, { Name = "ShroomStem", Color = function(t) return t.Accent end },
		{ Name = "ShroomSpots", Color = function(t) return t.Accent end } },
	coral = { { Name = "CoralBranches", Color = function(t) return t.Main end }, { Name = "CoralTips", Color = function(t) return t.Accent end } },
}

local function meshPlant(model: Model, cf: CFrame, t: Config.ZoneTheme, rng: Random): BasePart?
	local pieces = PLANT_MESHES[t.Style]
	if not pieces then
		return nil
	end
	local names = {}
	for _, p in pieces do
		table.insert(names, p.Name)
	end
	if not Meshes.has(names) then
		return nil
	end
	local scale = Config.MeshScale.Plant * rng:NextNumber(0.9, 1.1)
	local mat = if t.Style == "crystal" then Enum.Material.Neon else nil
	local core: BasePart? = nil
	for i, p in pieces do
		local part = Meshes.piece(p.Name, cf, scale, p.Color(t), model, if i == 2 then mat else nil)
		if part and i == 1 then
			core = part
		elseif part then
			part.CastShadow = false -- one shadow caster per plant keeps phones fast
		end
	end
	return core
end

function Models.buildPlant(theme: Config.ZoneTheme, cf: CFrame, rng: Random): Model
	local model = Instance.new("Model")
	model.Name = "Plant"
	local builder = builders[theme.Style] or builders.bush
	local core = meshPlant(model, cf, theme, rng) or builder(model, cf, theme, rng)
	core.Name = "Core"
	core.CanCollide = false
	local size = Config.World.PlantCollider
	local body = makePart({ Name = "Body", Size = size, CFrame = CFrame.new(cf.Position) * CFrame.new(0, size.Y / 2, 0),
		Color = theme.Main, Collide = true, Shadow = false }, model)
	body.Transparency = 1
	model.PrimaryPart = body
	return model
end

----------------------------------------------------------------------
-- Scenery helpers used by the world builder.
----------------------------------------------------------------------
function Models.buildTree(cf: CFrame, leaf: Color3, scale: number, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Tree"
	local s = scale
	if Meshes.has({ "TreeTrunk", "TreeCanopyTiered", "TreeCanopyRound" }) then
		local ms = s * Config.MeshScale.Tree
		local round = (math.floor(cf.Position.X * 0.37 + cf.Position.Z * 0.61) % 3) == 0
		local trunk = Meshes.piece("TreeTrunk", cf, ms, Config.Palette.TreeTrunk, model)
		if trunk then
			trunk.CanCollide = true
		end
		Meshes.piece(if round then "TreeCanopyRound" else "TreeCanopyTiered", cf, ms, leaf, model)
		model.Parent = parent
		return model
	end
	makePart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(6 * s, 1.6 * s, 1.6 * s), CFrame = cf * CFrame.new(0, 3 * s, 0) * CYL_UP,
		Color = Config.Palette.TreeTrunk, Collide = true }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 7 * s, CFrame = cf * CFrame.new(0, 8 * s, 0), Color = leaf }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 5 * s, CFrame = cf * CFrame.new(2.4 * s, 9.6 * s, 1 * s), Color = shade(leaf, 1.12) }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 5 * s, CFrame = cf * CFrame.new(-2.2 * s, 7.4 * s, -1.4 * s), Color = shade(leaf, 0.88) }, model)
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4 * s, CFrame = cf * CFrame.new(0.4 * s, 11 * s, -0.6 * s), Color = shade(leaf, 1.05) }, model)
	model.Parent = parent
	return model
end

function Models.buildFlower(cf: CFrame, color: Color3, parent: Instance)
	if Meshes.has({ "FlowerStem", "FlowerPetals", "FlowerCentre" }) then
		local colors: { [string]: Color3 } =
			{ FlowerStem = Config.Palette.TreeLeafDark, FlowerPetals = color, FlowerCentre = Color3.fromRGB(255, 220, 90) }
		for name, c in colors do
			local part = Meshes.piece(name, cf, 1.3, c, parent)
			if part then
				part.CastShadow = false
			end
		end
		return
	end
	local h = 1.6
	makePart({ Size = Vector3.new(0.15, h, 0.15), CFrame = cf * CFrame.new(0, h / 2, 0), Color = Config.Palette.TreeLeafDark, Shadow = false }, parent)
	for i = 1, 4 do
		local a = i * math.pi / 2
		makePart({ Size = Vector3.new(0.5, 0.12, 0.5), CFrame = cf * CFrame.new(math.cos(a) * 0.3, h, math.sin(a) * 0.3) * CFrame.Angles(0, a, 0),
			Color = color, Shadow = false }, parent)
	end
	makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35, CFrame = cf * CFrame.new(0, h + 0.08, 0),
		Color = Color3.fromRGB(255, 230, 110), Shadow = false }, parent)
end

function Models.buildTuft(cf: CFrame, color: Color3, parent: Instance)
	local tuft = Meshes.piece("GrassTuft", cf, 1.1, color, parent)
	if tuft then
		tuft.CastShadow = false
		return
	end
	for i = 1, 3 do
		local a = i * 2.1
		makePart({ Wedge = true, Size = Vector3.new(0.12, 1.2, 0.4), CFrame = cf * CFrame.Angles(0, a, 0) * CFrame.Angles(-0.25, 0, 0) * CFrame.new(0, 0.6, 0),
			Color = color, Shadow = false }, parent)
	end
end

return Models
