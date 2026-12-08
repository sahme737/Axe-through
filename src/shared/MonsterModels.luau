--!strict
-- Builds a plant monster's look (client-side only; the server just moves an
-- invisible box). Uses the generated monster meshes when their ids are set in
-- Config.MonsterMeshes, otherwise a cute part-built stand-in.
--
-- Every model has the pivot at its ground centre, faces -Z, and names its pieces
-- Body, Accent, Eyes, Pupils, Mouth, Brows, Teeth (some have no Teeth) and Crown on
-- bosses, so MonsterView can
-- blink, flash and hide them.
local Config = require(script.Parent.Config)
local Meshes = require(script.Parent.Meshes)
local MonsterMeshData = require(script.Parent.MonsterMeshData)
local Models = require(script.Parent.Models)

local MonsterModels = {}

local WHITE = Color3.fromRGB(255, 255, 255)
local DARK = Color3.fromRGB(30, 22, 34)
local GOLD = Color3.fromRGB(255, 205, 60)
local TEETH = Color3.fromRGB(245, 238, 215)

-- Where the crown sits on each mesh monster (scale 1), and how big it is there
-- (from MonsterMeshData's header, written by gen_monsters.py).
local CROWN_BASE: { [string]: number } = {
	Wheatling = 3.85, Prickles = 3.1, Sniffles = 3.4, CattailKid = 3.85, Gemmy = 2.85,
	PeaPod = 3.75, Bouncy = 4.15, Chilly = 3.2, Bramble = 3.55, Lilac = 4.4,
}
local CROWN_SIZE: { [string]: number } = { Bouncy = 1.4 } -- wide cap: a bigger crown

local function suffixes(name: string): { string }
	return { name .. "Body", name .. "Accent", name .. "Eyes", name .. "Pupils", name .. "Mouth" }
end

-- Height of the top of a mesh monster at scale 1 (for the crown and name tag).
local function meshTop(name: string): number
	local body = MonsterMeshData[name .. "Body"]
	local accent = MonsterMeshData[name .. "Accent"]
	local top = 0
	for _, d in { body, accent } do
		if d then
			top = math.max(top, d.Center.Y + d.Size.Y / 2)
		end
	end
	return if top > 0 then top else 5
end

local function partMonster(model: Model, origin: CFrame, s: number, main: Color3, accent: Color3): number
	local makePart = Models.makePart
	local function ball(name: string, size: Vector3, offset: Vector3, color: Color3)
		makePart({ Name = name, Shape = Enum.PartType.Ball, Size = size * s, CFrame = origin * CFrame.new(offset * s), Color = color }, model)
	end
	ball("Body", Vector3.new(3.6, 3.6, 3.6), Vector3.new(0, 2.3, 0), main)
	ball("Body", Vector3.new(1.1, 1.1, 1.3), Vector3.new(-0.9, 0.45, -0.2), Models.shade(main, 0.8))
	ball("Body", Vector3.new(1.1, 1.1, 1.3), Vector3.new(0.9, 0.45, -0.2), Models.shade(main, 0.8))
	ball("Accent", Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 4.25, 0), accent)
	ball("Accent", Vector3.new(0.9, 0.9, 0.9), Vector3.new(-1.75, 2.4, 0), accent)
	ball("Accent", Vector3.new(0.9, 0.9, 0.9), Vector3.new(1.75, 2.4, 0), accent)
	ball("Eyes", Vector3.new(1.05, 1.15, 0.6), Vector3.new(-0.62, 2.85, -1.5), WHITE)
	ball("Eyes", Vector3.new(1.05, 1.15, 0.6), Vector3.new(0.62, 2.85, -1.5), WHITE)
	ball("Pupils", Vector3.new(0.5, 0.55, 0.3), Vector3.new(-0.6, 2.8, -1.78), DARK)
	ball("Pupils", Vector3.new(0.5, 0.55, 0.3), Vector3.new(0.6, 2.8, -1.78), DARK)
	-- angry brows slanting down toward the middle
	for _, side in { -1, 1 } do
		makePart({ Name = "Brows", Size = Vector3.new(1.1, 0.26, 0.3) * s,
			CFrame = origin * CFrame.new(Vector3.new(0.6 * side, 3.55, -1.62) * s) * CFrame.Angles(0, 0, 0.45 * side), Color = DARK }, model)
	end
	makePart({ Name = "Mouth", Size = Vector3.new(0.9, 0.28, 0.3) * s, CFrame = origin * CFrame.new(Vector3.new(0, 1.95, -1.68) * s), Color = DARK }, model)
	return 5 * s
end

local function crown(model: Model, origin: CFrame, s: number, top: number, size: number)
	local at = origin * CFrame.new(0, top - 0.1 * s, 0)
	if Meshes.piece("MonsterCrown", at, s * size, GOLD, model) then
		local c = model:FindFirstChild("MonsterCrown")
		if c then
			c.Name = "Crown"
		end
		return
	end
	local makePart = Models.makePart
	makePart({ Name = "Crown", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.8, 1.8) * s,
		CFrame = at * CFrame.new(0, 0.25 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = GOLD }, model)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		makePart({ Name = "Crown", Size = Vector3.new(0.35, 0.7, 0.35) * s,
			CFrame = at * CFrame.new(math.cos(a) * 0.75 * s, 0.75 * s, math.sin(a) * 0.75 * s), Color = GOLD }, model)
	end
end

-- Returns the model (pivot at `origin`) and its height in studs.
-- glow: late-zone monsters get glowing pupils (Config.Monsters.GlowEyesFromZone).
function MonsterModels.build(name: string, theme: Config.ZoneTheme, scale: number, boss: boolean, origin: CFrame, glow: boolean?): (Model, number)
	local model = Instance.new("Model")
	model.Name = name
	local top: number
	if Meshes.has(suffixes(name)) then
		local function piece(suffix: string, color: Color3)
			local part = Meshes.piece(name .. suffix, origin, scale, color, model)
			if part then
				part.Name = suffix
			end
		end
		piece("Body", theme.Main)
		piece("Accent", theme.Accent)
		piece("Eyes", WHITE)
		piece("Pupils", DARK)
		piece("Mouth", DARK)
		-- optional menace pieces (mean tiers): angry brows and chunky teeth
		piece("Brows", DARK)
		piece("Teeth", TEETH)
		top = meshTop(name) * scale
		if boss and CROWN_BASE[name] then
			crown(model, origin, scale, CROWN_BASE[name] * scale + 0.1 * scale, CROWN_SIZE[name] or 1)
			top = math.max(top, (CROWN_BASE[name] + 1.2 * (CROWN_SIZE[name] or 1)) * scale)
			boss = false -- crown placed
		end
	else
		top = partMonster(model, origin, scale, theme.Main, theme.Accent)
	end
	if boss then
		crown(model, origin, scale * 0.9, top, 1)
		top += 1.2 * scale
	end
	if glow then
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and d.Name == "Pupils" then
				d.Color = Config.Monsters.GlowEyeColor
				d.Material = Enum.Material.Neon
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	model.WorldPivot = origin
	return model, top
end

return MonsterModels
