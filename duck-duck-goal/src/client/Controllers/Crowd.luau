--!strict
-- The stadium's living bits, built and animated locally (no network cost):
-- * the crowd: transparent strips round both tiers, textured with packed shaded duck fans. Each
--   strip covers one seating section (Quality CrowdSectionLength) and CrowdRowsPerStrip rows, the
--   fans tiled up it one row per tile, so a few hundred textures draw the whole crowd. The lower tier picks crowd_row_a/b.png at
--   random per strip (Config.Textures.CrowdRowA/B), rows from Config.Stadium.CrowdFarFromRow up use
--   the denser crowd_far.png (CrowdFar); each strip starts at a random U offset. Strips are taller
--   than the apparent rise between rows, so the ducks overlap the row behind. Empty ids fall back:
--   B -> A, far -> the near set, and with neither A nor B the old crowd_row.png (CrowdRow) at its own
--   tiling. With no crowd texture at all, tier 1 gets individual duck fans and tier 2 plain
--   crowd-coloured bands. Everyone jumps when someone scores.
-- * the roof flags wave; the goal spark, glitter and suction-water emitters orbit the funnel axis
--   (spiralling into the throat) and the sparkle texture on the funnel's inner skin flows inward.
--   A goal's emitters only run while it's near or in front of the camera and the home menu is
--   down; how many run and how fast comes from the graphics tier (Quality).
--   Once the goal whirlpool is uploaded (MeshKit.whirlpool, Config.Goal.Whirlpool) none of that old
--   goal water is built: the GoalWater controller lines each funnel with spinning water shells
--   instead, and this controller only passes it the same near-or-in-view gate.
-- * arena detail by tier: server parts and textures with a MinQuality attribute above the tier's
--   ArenaDetail are taken out of the world locally (and put back if the tier goes up).
-- * replay camera flashes (Config.CameraFlash, driven by Replay): small white starbursts with a
--   lens glint pop on random seats in the replay camera's view, a steady Rate plus bursts at the
--   touch and the dunk (less on Low). A pool of MaxVisible billboards made once; tiny sprites only,
--   never full screen and never lights.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))
local Net = require(Shared:WaitForChild("Net"))
local StadiumLook = require(Shared:WaitForChild("StadiumLook"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local GoalWater = require(script.Parent:WaitForChild("GoalWater"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Players = game:GetService("Players")

local A = Config.Arena
local S = Config.Stadium

local Crowd = {}

local parts: { BasePart } = {}
local homes: { CFrame } = {}
local phases: { number } = {}
local rows: { number } = {} -- seat row (0 = front) of each crowd part
local cheerParts: { BasePart } = {} -- the parts that jump at the current tier
local cheerHomes: { CFrame } = {}
local cheerPhases: { number } = {}
local cheerUntil = 0
local crowdFolder: Folder? = nil

local flags: { BasePart } = {}
local flagHinges: { CFrame } = {}
local flagPhases: { number } = {}
local flagMoved: { CFrame } = {}
type Swirl = { Att: Attachment, Radius: number, Depth: number, Phase: number, Spin: number, AimDepth: number, Lean: number }
local sparkleSheets: { Texture } = {}
local sparkleSpeeds: { number } = {}

-- per goal: its emitters, orbiting attachments and glow light, switched as a group
type GoalFx = {
	Mouth: BasePart,
	Swirls: { Swirl },
	Emitters: { { Emitter: ParticleEmitter, Kind: string, Index: number, Base: number } },
	Light: PointLight?,
	On: boolean,
	Frame: CFrame, -- Geo.goalFrame: mouth centre, LookVector into the funnel
	Rings: { BasePart }, -- the inward-flowing water rings (client only)
	RingMeshes: { SpecialMesh? },
	Beams: { Beam }, -- the inflow water streams (client only)
	Water: GoalWater.Handle?, -- the whirlpool that replaces all of the above once uploaded
}
local goalFx: { GoalFx } = {}

-- Inflow water: Beams of scrolling foam-water that pour over the lip and spiral down to the throat,
-- plus a sheet pulled up off the pool surface into the lower lip (Config.Goal.Inflow).
local function buildInflow(goal: Instance, g: GoalFx, sign: number)
	local I = Config.Goal.Inflow
	local tex = Config.texture("GoalFoam", "")
	if tex == "" then
		return
	end
	local G = Config.Goal
	local f = g.Frame
	local anchor = Instance.new("Part")
	anchor.Name = "InflowAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = f
	anchor.Parent = goal
	local transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, I.Transparency),
		NumberSequenceKeypoint.new(0.8, I.Transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	local body = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, I.BodyTransparency),
		NumberSequenceKeypoint.new(0.85, I.BodyTransparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	local function stream(p0: Vector3, p1: Vector3, w0: number, w1: number)
		local a0 = Instance.new("Attachment")
		a0.Position = p0
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.Position = p1
		a1.Parent = anchor
		-- the water body: an untextured ribbon (solid colour), a little wider than the foam
		local w = Instance.new("Beam")
		w.Name = "InflowBody"
		w.Attachment0 = a0
		w.Attachment1 = a1
		w.Width0 = w0 * 1.15
		w.Width1 = w1 * 1.15
		w.FaceCamera = true
		w.Segments = 1
		w.Color = ColorSequence.new(I.BodyColor)
		w.Transparency = body
		w.LightEmission = 0.1
		w.LightInfluence = 0.8
		w.Enabled = false
		w.Parent = anchor
		table.insert(g.Beams, w)
		local b = Instance.new("Beam")
		b.Name = "Inflow"
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Texture = tex
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = I.TileLength
		b.TextureSpeed = I.Speed
		b.Width0 = w0
		b.Width1 = w1
		b.FaceCamera = true
		b.Segments = 1
		b.Color = ColorSequence.new(I.Color)
		b.Transparency = transparency
		b.LightEmission = I.LightEmission
		b.LightInfluence = 0.6
		b.Enabled = false
		b.Parent = anchor
		table.insert(g.Beams, b)
	end
	-- down the inside: a cone's straight lines from the lip to the throat, twisted a little
	-- a FaceCamera ribbon reaches half its width either side of its line, so the lines sit that far
	-- in from the skin: the streams stay strictly inside the funnel from every angle
	local nIn = math.max(1, I.Inner)
	local startDepth = 0.8
	local rIn = Geo.goalRadiusAt(startDepth) - I.InnerWidth[1] * 1.15 / 2 - 0.4 -- 1.15: the water body is wider
	local rOut = math.max(0.5, Geo.goalRadiusAt(G.Depth * 0.95) - I.InnerWidth[2] * 1.15 / 2 - 0.4)
	for i = 1, nIn do
		local a = (i - 1) / nIn * math.pi * 2
		local b = a + I.Spiral
		stream(
			Vector3.new(math.cos(a) * rIn, math.sin(a) * rIn, -startDepth),
			Vector3.new(math.cos(b) * rOut, math.sin(b) * rOut, -G.Depth * 0.95),
			I.InnerWidth[1],
			I.InnerWidth[2]
		)
	end
	-- up off the pool: start on the water in front of the goal, end just inside the lower lip
	local waterY = f.Position.Y - G.MouthHeight + 0.35
	local inward = Vector3.new(-sign, 0, 0)
	local nOut = I.Outer
	local rng = Random.new(sign > 0 and 7 or 11)
	local lipWorld = f:PointToWorldSpace(Vector3.new(0, -G.MouthRadius, 0))
	for i = 1, nOut do
		local t = if nOut == 1 then 0.5 else (i - 1) / (nOut - 1)
		local side = (t - 0.5) * I.OuterSpread
		local reach = I.OuterReach[1] + (I.OuterReach[2] - I.OuterReach[1]) * rng:NextNumber()
		-- RightVector is local +X, so the start and the end angle agree on both goals
		local onLip = lipWorld + f.RightVector * side
		local startWorld = Vector3.new(onLip.X, waterY, onLip.Z) + inward * reach
		local ang = math.rad(270) + (t - 0.5) * math.rad(100)
		-- end just above and in front of the lip, so the sheet rises over it; the inner streams
		-- carry the water on down
		local endLocal = Vector3.new(math.cos(ang) * (G.MouthRadius - 1.5), math.sin(ang) * (G.MouthRadius - 1.5), 0.5)
		stream(f:PointToObjectSpace(startWorld), endLocal, I.OuterWidth[1], I.OuterWidth[2])
	end
end

-- server detail hidden at the current tier: instance -> its parent
local hidden: { [Instance]: Instance } = {}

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

local function add(p: BasePart, rng: Random, row: number)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	table.insert(parts, p)
	table.insert(homes, p.CFrame)
	table.insert(phases, rng:NextNumber(0, math.pi * 2))
	table.insert(rows, row)
end

-- the crowd parts that cheer at this tier (CrowdCheerRows from the front)
local function pickCheerers()
	table.clear(cheerParts)
	table.clear(cheerHomes)
	table.clear(cheerPhases)
	local limit = Quality.get().CrowdCheerRows
	for i, p in parts do
		if rows[i] < limit then
			table.insert(cheerParts, p)
			table.insert(cheerHomes, homes[i])
			table.insert(cheerPhases, phases[i])
		end
	end
end

-- Seating sections of about `length` studs along each outline piece, with aisle gaps (like
-- Geo.sections, which uses Config.Arena.SectionLength).
local function sectionsOf(length: number): { Geo.Section }
	local list: { Geo.Section } = {}
	local topOffset = Geo.standTop()
	local midOffset = (Geo.StandOffset + topOffset) / 2
	for piece = 1, 8 do
		local len = Geo.pieceLength(piece, midOffset)
		local count = math.max(1, math.round(len / length))
		local gap = (A.AisleWidth / len) / 2
		for k = 0, count - 1 do
			table.insert(list, { Piece = piece, F0 = k / count + gap, F1 = (k + 1) / count - gap })
		end
	end
	return list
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
	-- the rendered strips (Config.Textures.CrowdDucks*) for looks that ask for them, once uploaded
	local set = if StadiumLook.get().NewCrowd and Config.texture("CrowdDucksA", "") ~= "" then "CrowdDucks" else "CrowdRow"
	if set == "CrowdDucks" then
		local far: { Skin } = {}
		for _, key in { "CrowdDucksA", "CrowdDucksB" } do
			local id = Config.texture(key, "")
			if id ~= "" then
				table.insert(near, { Id = id, TileU = S.CrowdStudsPerTileU })
			end
		end
		local farId = Config.texture("CrowdDucksFar", "")
		if farId ~= "" then
			table.insert(far, { Id = farId, TileU = S.CrowdStudsPerTileU })
		end
		return near, if #far > 0 then far else near
	end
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
	local old = crowdFolder
	if old then
		old:Destroy()
	end
	table.clear(parts)
	table.clear(homes)
	table.clear(phases)
	table.clear(rows)
	local folder = Instance.new("Folder")
	folder.Name = "Crowd"
	crowdFolder = folder
	local tier = Quality.get()
	local rng = Random.new(7)
	local nearSkins, farSkins = crowdSkins()
	local look = StadiumLook.get()
	local newCrowd = look.NewCrowd and Config.texture("CrowdDucksA", "") ~= ""
	local function teamSkinOf(key: string): Skin?
		local id = if newCrowd then Config.texture(key, "") else ""
		return if id ~= "" then { Id = id, TileU = S.CrowdStudsPerTileU } else nil
	end
	local redSkin, blueSkin = teamSkinOf("CrowdDucksRed"), teamSkinOf("CrowdDucksBlue")
	local useStrips = #nearSkins > 0
	local useDuckMesh = MeshKit.has("CrowdDuck")
	local spacing = if Quality.level() < 3 then S.FanSpacingTouch else S.FanSpacing
	local h = S.CrowdStripHeight
	local sections: { Geo.Section } = if useStrips then sectionsOf(tier.CrowdSectionLength) else Geo.sections()
	local per = if useStrips then math.max(1, tier.CrowdRowsPerStrip) else 1
	local r = 0
	while r < 2 * A.StandRows do
		local off, y = Geo.standRow(r)
		local rowOffset = off + A.StandRowDepth * 0.55
		local tier1 = r < A.StandRows
		-- rows this strip covers: never across the walkway between the tiers
		local tierEnd = if tier1 then A.StandRows else 2 * A.StandRows
		local span = math.min(per, tierEnd - r)
		-- one row: the strip's own height; several: a row rise per tile, so each tiled row of fans
		-- sits at its real row's height (just in front of it)
		local tileV = if span == 1 then h else A.StandRowRise
		local stripH = if span == 1 then h else span * A.StandRowRise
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
				-- lower-tier sections toward an end wear that end's team colours (new strips only)
				local endShare = (mid.X - A.Origin.X) / A.HalfLength
				local teamSkin = if r >= S.CrowdFarFromRow then nil elseif endShare > S.CrowdTeamFrom then redSkin elseif endShare < -S.CrowdTeamFrom then blueSkin else nil
				if teamSkin and rng:NextNumber() < S.CrowdTeamShare then
					skin = teamSkin
				end
				local c = mid + Vector3.new(0, stripH / 2, 0)
				local strip = block(folder, "CrowdStrip", Vector3.new(len, stripH, 0.1), CFrame.lookAt(c, c - n), Color3.new(1, 1, 1))
				strip.Transparency = 1
				local tileU = skin.TileU * tileV / h -- keep the fans' shape
				local t = Instance.new("Texture")
				t.Name = "Fans"
				t.Texture = skin.Id
				t.Face = Enum.NormalId.Front
				t.StudsPerTileU = tileU
				t.StudsPerTileV = tileV
				t.OffsetStudsU = rng:NextNumber(0, tileU)
				-- the look's tint, deepening toward the top rows (shade under the roof); white in the old look
				t.Color3 = look.CrowdTint:Lerp(look.CrowdTintBack, r / math.max(1, 2 * A.StandRows - 1))
				t.Parent = strip
				add(strip, rng, r)
			elseif tier1 then
				-- fallback: one little duck per seat-ish, front tier only
				local count = math.max(1, math.floor(len / spacing))
				for i = 0, count - 1 do
					if rng:NextNumber() > 0.1 then
						local pos = p0 + dir * ((i + 0.5 + rng:NextNumber(-0.15, 0.15)) * len / count)
						local colour = pickColour(rng)
						local fan: BasePart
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
						add(fan, rng, r)
					end
				end
			else
				-- fallback: a plain crowd-coloured band per section on tier 2
				local c = mid + Vector3.new(0, 0.9, 0)
				add(block(folder, "CrowdBand", Vector3.new(len, 1.8, 1.4), CFrame.lookAt(c, c - n), pickColour(rng)), rng, r)
			end
		end
		r += span
	end
	pickCheerers()
	folder.Parent = Workspace
end

-- Drops hidden entries whose home is gone (the server destroyed those parts, e.g. the old look's
-- wall seams on a live look switch), so the table does not keep dead instances alive.
local function pruneHidden()
	for inst, parent in hidden do
		-- still at home when its parent is in the world, or is itself something we hold hidden
		-- whose own home is (a tagged part inside a tagged folder)
		local home: Instance? = parent
		local alive = false
		while home do
			if home:IsDescendantOf(Workspace) then
				alive = true
				break
			end
			home = hidden[home]
		end
		if not alive then
			hidden[inst] = nil
			inst:Destroy()
		end
	end
end

-- Hide (or bring back) server detail by its MinQuality attribute.
local function applyArenaDetail(arena: Instance)
	local detail = Quality.get().ArenaDetail
	for inst, parent in hidden do
		local need = inst:GetAttribute("MinQuality")
		if typeof(need) ~= "number" or need <= detail then
			if parent.Parent then
				inst.Parent = parent
			end
			hidden[inst] = nil
		end
	end
	for _, d in arena:GetDescendants() do
		local need = d:GetAttribute("MinQuality")
		if typeof(need) == "number" and need > detail and d.Parent then
			hidden[d] = d.Parent :: Instance
			d.Parent = nil
		end
	end
end

-- Which of a goal's emitters run at this tier, and how fast.
local function keep(index: number, wanted: number, total: number): boolean
	-- spread `wanted` of `total` evenly: 2 of 8 keeps 0 and 4
	return wanted >= total or (index * wanted) % total < wanted
end

local function applyGoalTier(g: GoalFx)
	local tier = Quality.get()
	local G = Config.Goal
	for _, e in g.Emitters do
		local on = g.On
		if e.Kind == "Glitter" then
			on = on and keep(e.Index, tier.GlitterRings, G.GlitterRings)
		elseif e.Kind == "Stream" then
			on = on and keep(e.Index, tier.SparkStreams, G.SparkStreams)
		elseif e.Kind == "Suction" then
			on = on and keep(e.Index, tier.SuctionStreams, 3)
		end
		e.Emitter.Rate = math.max(1, e.Base * tier.GoalRate)
		if e.Emitter.Enabled ~= on then
			e.Emitter.Enabled = on
			if not on then
				e.Emitter:Clear()
			end
		end
	end
	local light = g.Light
	if light then
		light.Enabled = g.On and tier.GoalLight
	end
	local water = g.Water
	if water then
		GoalWater.setOn(water, g.On)
	end
	-- inflow streams: a share of them by tier, evenly spread, none while the goal is off
	local share = Config.Goal.Inflow.TierShare[Quality.level()] or 1
	-- beams come in pairs (water body + foam): keep or drop a pair together
	local total = math.max(1, #g.Beams // 2)
	local wanted = math.max(1, math.floor(total * share + 0.5))
	for i, b in g.Beams do
		local on = g.On and keep((i - 1) // 2, wanted, total)
		if b.Enabled ~= on then
			b.Enabled = on
		end
	end
end

-- Goals near the camera or in front of it run their emitters; none run in the home menu.
local function updateGoalGates()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local Q = Config.Quality
	local menu = Quality.inMenu()
	local camCF = cam.CFrame
	for _, g in goalFx do
		local on = false
		if not menu and g.Mouth.Parent then
			local to = g.Mouth.Position - camCF.Position
			local d = to.Magnitude
			on = d < Q.GoalNear or (d < Q.GoalViewDistance and camCF.LookVector:Dot(to / d) > Q.GoalViewCone)
		end
		if on ~= g.On then
			g.On = on
			applyGoalTier(g)
		end
	end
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
	-- whirlpool uploaded: the server built no old goal water, and neither do we (even if its meshes
	-- then fail to load here: the 110 streams must never come back on a phone)
	local whirl = MeshKit.whirlpool()
	if goals then
		for _, goal in goals:GetChildren() do
			local mouth = goal:FindFirstChild("Emitter")
			if not mouth or not mouth:IsA("BasePart") then
				continue
			end
			local sign = if goal.Name == "RedGoal" then 1 else -1
			local g: GoalFx = {
				Mouth = mouth,
				Swirls = {},
				Emitters = {},
				Light = nil,
				On = false,
				Frame = Geo.goalFrame(sign),
				Rings = {},
				RingMeshes = {},
				Beams = {},
				Water = if whirl then GoalWater.attach(goal, sign) else nil,
			}
			if not whirl then
				buildInflow(goal, g, sign)
			end
			-- water rings that slide down the funnel into the throat, like a wave pulling inward
			local W = Config.Goal.Waves
			if not whirl and W.Count > 0 and MeshKit.has("GoalWaveRing") then
				local hot = if sign > 0 then W.ColorRed else W.ColorBlue
				for i = 1, W.Count do
					local ring = MeshKit.piece("GoalWaveRing", g.Frame, hot, Enum.Material.Neon)
					ring.Name = "WaveRing"
					ring.Anchored = true
					ring.CastShadow = false
					ring.Transparency = 1
					ring.Parent = goal
					table.insert(g.Rings, ring)
					g.RingMeshes[i] = ring:FindFirstChildOfClass("SpecialMesh")
				end
			end
			for _, d in mouth:GetDescendants() do
				if d:IsA("PointLight") then
					g.Light = d
				elseif d:IsA("ParticleEmitter") then
					local att = d.Parent
					local kind, index = "Other", 0
					if att then
						for _, k in { "Glitter", "Stream", "Suction" } do
							local v = att:GetAttribute(k)
							if typeof(v) == "number" then
								kind, index = k, v
							end
						end
					end
					table.insert(g.Emitters, { Emitter = d, Kind = kind, Index = index, Base = numAttr(d, "BaseRate", d.Rate) })
				elseif d:IsA("Attachment") and d.Name == "SparkSwirl" then
					table.insert(g.Swirls, {
						Att = d,
						Radius = numAttr(d, "Radius", 8),
						Depth = numAttr(d, "Depth", 0),
						Phase = numAttr(d, "Phase", 0),
						Spin = numAttr(d, "Spin", 1),
						AimDepth = numAttr(d, "AimDepth", Config.Goal.Depth * 0.8),
						Lean = numAttr(d, "Lean", 0.6),
					})
				end
			end
			applyGoalTier(g)
			table.insert(goalFx, g)
		end
		for _, d in goals:GetDescendants() do
			if d:IsA("Texture") and (d.Name == "Sparkle" or d.Name == "Foam") then
				table.insert(sparkleSheets, d)
				table.insert(sparkleSpeeds, numAttr(d, "Scroll", 0))
			end
		end
	end
end


----------------------------------------------------------------------------------------------------
-- Replay camera flashes
----------------------------------------------------------------------------------------------------

type Flash = { Att: Attachment, Gui: BillboardGui, Star: ImageLabel, Glint: ImageLabel, Start: number, Busy: boolean }
local CF = Config.CameraFlash
local flashPool: { Flash } = {}
local flashOn = false
local flashAcc = 0
local burstLeft = 0
local burstRate = 0
local lastFlashSound = -math.huge
local flashConn: RBXScriptConnection? = nil
local flashRng = Random.new()
local STAR = "rbxasset://textures/particles/sparkles_main.dds"

local function buildFlashes()
	if #flashPool > 0 then
		return
	end
	local holder = Instance.new("Part")
	holder.Name = "CameraFlashes"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.identity
	holder.Parent = Workspace
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for i = 1, CF.MaxVisible do
		local att = Instance.new("Attachment")
		att.Name = "Flash" .. i
		att.Parent = holder
		local bb = Instance.new("BillboardGui")
		bb.Name = "CameraFlash"
		bb.Adornee = att
		bb.LightInfluence = 0
		bb.AlwaysOnTop = false
		bb.ResetOnSpawn = false
		bb.Enabled = false
		bb.Size = UDim2.fromOffset(60, 60)
		local star = Instance.new("ImageLabel")
		star.BackgroundTransparency = 1
		star.Image = STAR
		star.ImageColor3 = CF.Color
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.fromScale(0.5, 0.5)
		star.Size = UDim2.fromScale(0.6, 0.6)
		star.Parent = bb
		local glint = Instance.new("ImageLabel")
		glint.BackgroundTransparency = 1
		glint.Image = STAR
		glint.ImageColor3 = CF.GlintColor
		glint.AnchorPoint = Vector2.new(0.5, 0.5)
		glint.Position = UDim2.fromScale(0.5, 0.5)
		glint.Size = UDim2.fromScale(1, 0.18)
		glint.Rotation = 0
		glint.Parent = bb
		bb.Parent = gui
		table.insert(flashPool, { Att = att, Gui = bb, Star = star, Glint = glint, Start = 0, Busy = false })
	end
end

-- a random seat in the camera's view, or nil
local function seatInView(cam: Camera): Vector3?
	if #parts == 0 then
		return nil
	end
	local view = cam.ViewportSize
	for _ = 1, CF.Tries do
		local i = flashRng:NextInteger(1, #parts)
		local size = parts[i].Size
		local offset = Vector3.new(flashRng:NextNumber(-0.45, 0.45) * size.X, flashRng:NextNumber(-0.3, 0.45) * size.Y, -0.6)
		local world = homes[i] * offset -- the seat strip at rest
		local v, onScreen = cam:WorldToViewportPoint(world)
		if onScreen and v.Z > 5 and v.X > view.X * 0.04 and v.X < view.X * 0.96 and v.Y > view.Y * 0.08 and v.Y < view.Y * 0.92 then
			return world
		end
	end
	return nil
end

local function popFlash(cam: Camera, now: number): boolean
	local free: Flash? = nil
	for _, f in flashPool do
		if not f.Busy then
			free = f
			break
		end
	end
	if not free then
		return false
	end
	local at = seatInView(cam)
	if not at then
		return false
	end
	free.Busy = true
	free.Start = now
	free.Att.WorldPosition = at
	local px = math.floor(cam.ViewportSize.Y * CF.ScreenSize)
	free.Gui.Size = UDim2.fromOffset(px, px)
	free.Glint.Rotation = flashRng:NextNumber(-20, 20)
	free.Gui.Enabled = true
	return true
end

local function stepFlashes(dt: number)
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	local busy = false
	for _, f in flashPool do
		if not f.Busy then
			continue
		end
		local age = now - f.Start
		if age >= CF.Life then
			f.Busy = false
			f.Gui.Enabled = false
			continue
		end
		busy = true
		local k = age / CF.Life
		local grow = math.min(1, age / 0.04)
		f.Star.Size = UDim2.fromScale(0.6 * grow, 0.6 * grow)
		f.Star.ImageTransparency = k * k
		f.Glint.ImageTransparency = if age < CF.Glint then age / CF.Glint * 0.6 else 1
	end
	if flashOn and cam then
		local low = Quality.level() <= 1
		flashAcc += dt * (if low then CF.RateLow else CF.Rate)
		if burstLeft > 0 then
			local n = math.min(burstLeft, burstRate * dt)
			flashAcc += n
			burstLeft -= n
		end
		while flashAcc >= 1 do
			flashAcc -= 1
			if popFlash(cam, now) then
				busy = true
			end
		end
	end
	if not flashOn and not busy then
		local c = flashConn
		if c then
			c:Disconnect()
		end
		flashConn = nil
	end
end

-- Replay started: flashes pop at a steady rate until flashStop.
function Crowd.flashStart()
	if not CF.Enabled then
		return
	end
	buildFlashes()
	flashOn = true
	flashAcc = 0
	burstLeft = 0
	if not flashConn then
		flashConn = RunService.RenderStepped:Connect(stepFlashes)
	end
end

-- A burst of flashes over BurstTime (the touch, the dunk).
function Crowd.flashBurst()
	if not flashOn then
		return
	end
	local n = if Quality.level() <= 1 then CF.BurstLow else CF.Burst
	burstLeft = n
	burstRate = n / math.max(CF.BurstTime, 0.05)
	local now = os.clock()
	if now - lastFlashSound >= CF.SoundGap then
		lastFlashSound = now
		Audio.play("CameraFlash")
	end
end

-- Replay over: no new flashes (the ones showing fade out).
function Crowd.flashStop()
	flashOn = false
	burstLeft = 0
end

function Crowd.cheer(seconds: number)
	cheerUntil = os.clock() + seconds
end

function Crowd.start()
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		buildCrowd()
		-- the arena replicates over several frames: wait until every part the server built
		-- (its PartCount attribute) has arrived, so the goals, flags and swirls exist before we
		-- dress them (without this the goal water and sparks could silently never be built)
		local want = arena:GetAttribute("PartCount")
		if typeof(want) == "number" then
			local t0 = os.clock()
			while os.clock() - t0 < 20 do
				local have = 0
				for _, d in arena:GetDescendants() do
					if d:IsA("BasePart") then
						have += 1
					end
				end
				if have >= want then
					break
				end
				task.wait(0.25)
			end
		end
		-- the goal whirlpool's MeshParts (a short wait, only once they are uploaded)
		GoalWater.prepare()
		findAnimated(arena)
		-- the arena streams in over the first seconds: sweep once everything has loaded, and hide
		-- any tagged detail that arrives after that as it comes
		if not game:IsLoaded() then
			game.Loaded:Wait()
		end
		applyArenaDetail(arena)
		arena.DescendantAdded:Connect(function(d: Instance)
			local need = d:GetAttribute("MinQuality")
			if typeof(need) ~= "number" then
				return
			end
			-- not while it is still being parented (reparenting inside DescendantAdded warns)
			task.defer(function()
				if need > Quality.get().ArenaDetail and d.Parent and d:IsDescendantOf(arena) and not hidden[d] then
					hidden[d] = d.Parent :: Instance
					d.Parent = nil
				end
			end)
		end)
		Quality.changed(function()
			buildCrowd()
			applyArenaDetail(arena)
			for _, g in goalFx do
				applyGoalTier(g)
			end
		end)
		-- Studio only: the stadium look was switched; rebuild the crowd in its strips and tint
		StadiumLook.changed(function()
			buildCrowd()
			-- the server destroys the old look's extra parts (wall seams and so on): forget the ones
			-- we were holding hidden, now and again once the server's repaint has arrived
			pruneHidden()
			task.delay(1, pruneHidden)
		end)
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function()
		Crowd.cheer(3)
	end)
	local settled = true
	local moved: { CFrame } = {}
	local spin = math.rad(Config.Goal.SparkSpin)
	local flagHalf = S.FlagSize.X / 2
	local nextGate = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		if now >= nextGate then
			nextGate = now + Config.Quality.GoalCheckEvery
			updateGoalGates()
		end
		-- the home menu owns the screen: the stadium waits (crowd at rest, flags and sparks still)
		if Quality.inMenu() then
			if not settled then
				settled = true
				Workspace:BulkMoveTo(parts, homes, Enum.BulkMoveMode.FireCFrameChanged)
			end
			return
		end
		if now < cheerUntil and #cheerParts > 0 then
			settled = false
			table.clear(moved)
			for i, home in cheerHomes do
				local hop = math.abs(math.sin(now * 9 + cheerPhases[i])) * S.CrowdBounce
				moved[i] = home + Vector3.new(0, hop, 0)
			end
			Workspace:BulkMoveTo(cheerParts, moved, Enum.BulkMoveMode.FireCFrameChanged)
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
		-- orbit, so sparks, glitter and sucked-in water spiral down toward the throat (goals in view)
		for _, g in goalFx do
			if not g.On then
				continue
			end
			for _, sw in g.Swirls do
				local a = sw.Phase + now * spin * sw.Spin
				local c, sn = math.cos(a), math.sin(a)
				local pos = Vector3.new(sw.Radius * c, sw.Radius * sn, -sw.Depth)
				local tangent = Vector3.new(-sn, c, 0) * (sw.Radius * sw.Lean)
				sw.Att.CFrame = CFrame.lookAt(pos, Vector3.new(0, 0, -sw.AimDepth) + tangent)
			end
		end
		-- water rings flow inward: each slides from the lip to the throat, shrinking with the funnel,
		-- fading in at the lip and out at the throat, with a slight wobble
		local W = Config.Goal.Waves
		for _, g in goalFx do
			local n = #g.Rings
			if n == 0 then
				continue
			end
			if not g.On then
				if g.Rings[1].Transparency < 1 then
					for _, ring in g.Rings do
						ring.Transparency = 1
					end
				end
				continue
			end
			local f = g.Frame
			local depth = Config.Goal.Depth * W.Reach
			for i, ring in g.Rings do
				local u = (now * W.Speed / depth + (i - 1) / n) % 1
				local d = u * depth
				local r = Geo.goalRadiusAt(d) - W.Inset
				local wob = math.sin(now * 2.3 + i * 1.7) * W.Wobble
				ring.CFrame = f * CFrame.new(0, 0, -d) * CFrame.Angles(wob, wob * 0.6, now * W.Spin + i)
				local mesh = g.RingMeshes[i]
				if mesh then
					mesh.Scale = Vector3.new(r, r, 1)
				else
					ring.Size = Vector3.new(2 * r, 2 * r, ring.Size.Z)
				end
				ring.Transparency = W.MinTransparency + (1 - W.MinTransparency) * (1 - math.sin(math.pi * u) ^ 0.6)
			end
		end
		-- the sparkle sheets on the inner skin flow inward
		for i, t in sparkleSheets do
			if t.Parent then
				t.OffsetStudsV = (t.OffsetStudsV + sparkleSpeeds[i] * dt) % t.StudsPerTileV
			end
		end
	end)
end

return Crowd
