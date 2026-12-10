--!strict
-- The stadium's living bits, built and animated locally (no network cost):
-- * the crowd: one transparent strip per seating section per row, every row of both tiers all the
--   way round, textured with packed shaded duck fans. The lower tier picks crowd_row_a/b.png at
--   random per strip (Config.Textures.CrowdRowA/B), rows from Config.Stadium.CrowdFarFromRow up use
--   the denser crowd_far.png (CrowdFar); each strip starts at a random U offset. Strips are taller
--   than the apparent rise between rows, so the ducks overlap the row behind. Empty ids fall back:
--   B -> A, far -> the near set, and with neither A nor B the old crowd_row.png (CrowdRow) at its own
--   tiling. With no crowd texture at all, tier 1 gets individual duck fans and tier 2 plain
--   crowd-coloured bands. Everyone jumps when someone scores.
-- * the roof flags wave; the goal spark, glitter and suction-water emitters orbit the funnel axis
--   (spiralling into the throat) and the sparkle texture on the funnel's inner skin flows inward.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))
local Net = require(Shared:WaitForChild("Net"))

local A = Config.Arena
local S = Config.Stadium

local Crowd = {}

local parts: { BasePart } = {}
local homes: { CFrame } = {}
local phases: { number } = {}
local cheerUntil = 0

local flags: { BasePart } = {}
local flagHinges: { CFrame } = {}
local flagPhases: { number } = {}
local flagMoved: { CFrame } = {}
type Swirl = { Att: Attachment, Radius: number, Depth: number, Phase: number, Spin: number, AimDepth: number, Lean: number }
local swirls: { Swirl } = {}
local sparkleSheets: { Texture } = {}
local sparkleSpeeds: { number } = {}

local function numAttr(inst: Instance, name: string, default: number): number
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function pickColour(rng: Random): Color3
	local colours = Config.Colors.Crowd
	local total = 0
	for i = 1, #colours do
		total += S.CrowdMix[i] or 0
	end
	local x = rng:NextNumber() * total
	for i, c in colours do
		x -= S.CrowdMix[i] or 0
		if x <= 0 then
			return c
		end
	end
	return colours[1]
end

local function add(p: BasePart, rng: Random)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	table.insert(parts, p)
	table.insert(homes, p.CFrame)
	table.insert(phases, rng:NextNumber(0, math.pi * 2))
end

local function block(folder: Folder, name: string, size: Vector3, cf: CFrame, colour: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

type Skin = { Id: string, TileU: number }

-- The crowd textures in use: the near set (lower tier) and the far set (upper tier).
local function crowdSkins(): ({ Skin }, { Skin })
	local near: { Skin } = {}
	for _, key in { "CrowdRowA", "CrowdRowB" } do
		local id = Config.texture(key, "")
		if id ~= "" then
			table.insert(near, { Id = id, TileU = S.CrowdStudsPerTileU })
		end
	end
	if #near == 0 then
		local legacy = Config.texture("CrowdRow", "")
		if legacy ~= "" then
			table.insert(near, { Id = legacy, TileU = S.CrowdLegacyStudsPerTileU })
		end
	end
	local farId = Config.texture("CrowdFar", "")
	local far: { Skin } = if farId ~= "" then { { Id = farId, TileU = S.CrowdStudsPerTileU } } else near
	if #near == 0 then
		near = far
	end
	return near, far
end

local function buildCrowd()
	local folder = Instance.new("Folder")
	folder.Name = "Crowd"
	local rng = Random.new(7)
	local nearSkins, farSkins = crowdSkins()
	local useStrips = #nearSkins > 0
	local useDuckMesh = MeshKit.has("CrowdDuck")
	local spacing = if UserInputService.TouchEnabled then S.FanSpacingTouch else S.FanSpacing
	local h = S.CrowdStripHeight
	local sections = Geo.sections()
	for r = 0, 2 * A.StandRows - 1 do
		local off, y = Geo.standRow(r)
		local rowOffset = off + A.StandRowDepth * 0.55
		local tier1 = r < A.StandRows
		for _, sec in sections do
			local e0 = Geo.edge(sec.Piece, sec.F0)
			local e1 = Geo.edge(sec.Piece, sec.F1)
			local p0 = Geo.at(e0, rowOffset, y)
			local p1 = Geo.at(e1, rowOffset, y)
			local len = (p1 - p0).Magnitude
			local dir = (p1 - p0).Unit
			local n = Vector3.new(dir.Z, 0, -dir.X)
			if n:Dot(e0.Normal + e1.Normal) < 0 then
				n = -n
			end
			local mid = (p0 + p1) / 2
			if useStrips then
				local skins = if r >= S.CrowdFarFromRow then farSkins else nearSkins
				local skin = skins[rng:NextInteger(1, #skins)]
				local c = mid + Vector3.new(0, h / 2, 0)
				local strip = block(folder, "CrowdStrip", Vector3.new(len, h, 0.1), CFrame.lookAt(c, c - n), Color3.new(1, 1, 1))
				strip.Transparency = 1
				local t = Instance.new("Texture")
				t.Name = "Fans"
				t.Texture = skin.Id
				t.Face = Enum.NormalId.Front
				t.StudsPerTileU = skin.TileU
				t.StudsPerTileV = h
				t.OffsetStudsU = rng:NextNumber(0, skin.TileU)
				t.Parent = strip
				add(strip, rng)
			elseif tier1 then
				-- fallback: one little duck per seat-ish, front tier only
				local count = math.max(1, math.floor(len / spacing))
				for i = 0, count - 1 do
					if rng:NextNumber() > 0.1 then
						local pos = p0 + dir * ((i + 0.5 + rng:NextNumber(-0.15, 0.15)) * len / count)
						local colour = pickColour(rng)
						local fan: Part
						if useDuckMesh then
							local origin = CFrame.lookAt(pos + Vector3.new(0, 1, 0), pos + Vector3.new(0, 1, 0) - n)
							fan = MeshKit.piece("CrowdDuck", origin, colour)
							fan.Reflectance = 0
							fan.Parent = folder
						else
							fan = block(folder, "Fan", Vector3.new(1.5, 1.9, 1.5), CFrame.lookAt(pos + Vector3.new(0, 1, 0), pos + Vector3.new(0, 1, 0) - n), colour)
							local mesh = Instance.new("SpecialMesh")
							mesh.MeshType = Enum.MeshType.Sphere
							mesh.Parent = fan
						end
						add(fan, rng)
					end
				end
			else
				-- fallback: a plain crowd-coloured band per section on tier 2
				local c = mid + Vector3.new(0, 0.9, 0)
				add(block(folder, "CrowdBand", Vector3.new(len, 1.8, 1.4), CFrame.lookAt(c, c - n), pickColour(rng)), rng)
			end
		end
	end
	folder.Parent = Workspace
end

local function findAnimated(arena: Instance)
	local stadium = arena:FindFirstChild("Stadium")
	local flagFolder = stadium and stadium:FindFirstChild("Flags")
	if flagFolder then
		for _, f in flagFolder:GetChildren() do
			local hinge = f:GetAttribute("Hinge")
			if f:IsA("BasePart") and typeof(hinge) == "CFrame" then
				table.insert(flags, f)
				table.insert(flagHinges, hinge)
				local phase = f:GetAttribute("Phase")
				table.insert(flagPhases, if typeof(phase) == "number" then phase else 0)
			end
		end
	end
	local goals = arena:FindFirstChild("Goals")
	if goals then
		local touch = UserInputService.TouchEnabled
		for _, d in goals:GetDescendants() do
			if touch and d:IsA("ParticleEmitter") then
				-- phones and tablets: fewer goal particles; every other glitter ring is switched off
				local parent = d.Parent
				local ring = if parent then parent:GetAttribute("Glitter") else nil
				if typeof(ring) == "number" and ring % 2 == 1 then
					d.Enabled = false
				else
					d.Rate *= Config.Goal.TouchParticleScale
				end
			end
			if d:IsA("Attachment") and d.Name == "SparkSwirl" then
				table.insert(swirls, {
					Att = d,
					Radius = numAttr(d, "Radius", 8),
					Depth = numAttr(d, "Depth", 0),
					Phase = numAttr(d, "Phase", 0),
					Spin = numAttr(d, "Spin", 1),
					AimDepth = numAttr(d, "AimDepth", Config.Goal.Depth * 0.8),
					Lean = numAttr(d, "Lean", 0.6),
				})
			elseif d:IsA("Texture") and d.Name == "Sparkle" then
				table.insert(sparkleSheets, d)
				table.insert(sparkleSpeeds, numAttr(d, "Scroll", 0))
			end
		end
	end
end

function Crowd.cheer(seconds: number)
	cheerUntil = os.clock() + seconds
end

function Crowd.start()
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		buildCrowd()
		findAnimated(arena)
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		Crowd.cheer(3)
	end)
	local settled = true
	local moved: { CFrame } = {}
	local spin = math.rad(Config.Goal.SparkSpin)
	local flagHalf = S.FlagSize.X / 2
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		if now < cheerUntil then
			settled = false
			for i, home in homes do
				local hop = math.abs(math.sin(now * 9 + phases[i])) * S.CrowdBounce
				moved[i] = home + Vector3.new(0, hop, 0)
			end
			Workspace:BulkMoveTo(parts, moved, Enum.BulkMoveMode.FireCFrameChanged)
		elseif not settled then
			settled = true
			Workspace:BulkMoveTo(parts, homes, Enum.BulkMoveMode.FireCFrameChanged)
		end
		-- flags flap about their pole
		if #flags > 0 then
			for i, hinge in flagHinges do
				local a = math.sin(now * 1.7 + flagPhases[i]) * S.FlagWave + math.sin(now * 4.3 + flagPhases[i] * 2) * S.FlagWave * 0.25
				flagMoved[i] = hinge * CFrame.Angles(0, a, 0) * CFrame.new(flagHalf, 0, 0)
			end
			Workspace:BulkMoveTo(flags, flagMoved, Enum.BulkMoveMode.FireCFrameChanged)
		end
		-- goal sparks: the emitters orbit the funnel axis, aiming deeper in and leaning along the
		-- orbit, so sparks, glitter and sucked-in water spiral down toward the throat
		for _, sw in swirls do
			local a = sw.Phase + now * spin * sw.Spin
			local c, sn = math.cos(a), math.sin(a)
			local pos = Vector3.new(sw.Radius * c, sw.Radius * sn, -sw.Depth)
			local tangent = Vector3.new(-sn, c, 0) * (sw.Radius * sw.Lean)
			sw.Att.CFrame = CFrame.lookAt(pos, Vector3.new(0, 0, -sw.AimDepth) + tangent)
		end
		-- the sparkle sheets on the inner skin flow inward
		for i, t in sparkleSheets do
			t.OffsetStudsV = (t.OffsetStudsV + sparkleSpeeds[i] * dt) % 30
		end
	end)
end

return Crowd
