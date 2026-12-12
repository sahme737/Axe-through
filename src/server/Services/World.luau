--!strict
-- Builds the whole map from code: hub, axe shop, the zone lane and every plant.
-- Also owns the plant registry and a spatial grid the chop loop queries.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Meshes = require(Shared.Meshes)
local MeshData = require(Shared.MeshData)

local P = Config.Palette
local W = Config.World
local makePart = Models.makePart

export type Plant = {
	Model: Model,
	Body: BasePart,
	Pos: Vector3,
	Zone: number,
	Hp: number,
	MaxHp: number,
	Alive: boolean,
	HpSentAt: number,
	Golden: boolean,
}

local World = {}
World.Plants = {} :: { Plant }
World.ShopPads = {} :: { [BasePart]: number }
World.ZonePlants = {} :: { { Plant } }
World.ZoneAlive = {} :: { number } -- plants standing in each zone (field clears)
-- Players in a launch pad flight, until os.clock() (Travel.luau). Chop skips them.
World.Flying = {} :: { [Player]: number }

local CELL = Config.Server.GridCell
local grid: { [number]: { Plant } } = {}

local function cellKey(cx: number, cz: number): number
	return (cx + 4096) * 8192 + (cz + 4096)
end

local function addToGrid(plant: Plant)
	local key = cellKey(math.floor(plant.Pos.X / CELL), math.floor(plant.Pos.Z / CELL))
	local bucket = grid[key]
	if not bucket then
		bucket = {}
		grid[key] = bucket
	end
	table.insert(bucket, plant)
end

-- Calls fn for every plant whose centre is within `radius` (XZ) of pos.
function World.query(pos: Vector3, radius: number, fn: (Plant, number) -> ())
	local minX = math.floor((pos.X - radius) / CELL)
	local maxX = math.floor((pos.X + radius) / CELL)
	local minZ = math.floor((pos.Z - radius) / CELL)
	local maxZ = math.floor((pos.Z + radius) / CELL)
	local r2 = radius * radius
	for cx = minX, maxX do
		for cz = minZ, maxZ do
			local bucket = grid[cellKey(cx, cz)]
			if bucket then
				for _, plant in bucket do
					local dx = plant.Pos.X - pos.X
					local dz = plant.Pos.Z - pos.Z
					local d2 = dx * dx + dz * dz
					if d2 <= r2 then
						fn(plant, math.sqrt(d2))
					end
				end
			end
		end
	end
end

function World.zoneStartZ(zone: number): number
	return W.LaneStartZ + (zone - 1) * (W.ZoneLength + W.GateLength)
end

-- The plant-free den near a boss zone's far end, where its gate boss stands.
function World.denCenter(zone: number): Vector3
	return Vector3.new(0, 0, World.zoneStartZ(zone) + W.ZoneLength - Config.Monsters.BossDenFromEnd)
end

-- Middle of the gate strip after a zone (where a boss gate wall stands).
function World.gateZ(zone: number): number
	return World.zoneStartZ(zone) + W.ZoneLength + W.GateLength / 2
end

-- 0 = hub / gate strip, otherwise the zone index under this Z.
function World.zoneAt(z: number): number
	if z < W.LaneStartZ then
		return 0
	end
	local span = W.ZoneLength + W.GateLength
	local k = math.floor((z - W.LaneStartZ) / span) + 1
	local within = (z - W.LaneStartZ) - (k - 1) * span
	if k > Config.Zones.Count or within > W.ZoneLength then
		return 0
	end
	return k
end

-- Server-side teleports (Bonked, boss gate pushback) record where the server put the
-- player. Chop's next movement check measures from there instead of the old spot, so
-- the teleport isn't counted as cheating and the check is never switched off.
World.MovedTo = {} :: { [Player]: Vector3 }
function World.markMoved(player: Player, destination: Vector3)
	World.MovedTo[player] = destination
end

function World.isInHub(pos: Vector3): boolean
	return pos.Z < W.ReturnLineZ
end

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local rng = Random.new(1337)

local function lerpColor(a: Color3, b: Color3): Color3
	return a:Lerp(b, rng:NextNumber())
end

-- Mesh version of the wall: bevelled stone blocks over dark grout, topped by a
-- row of rounded hedge segments (the trailer's hub wall). Colliders stay boxes.
local WALL_MESHES = { "WallBlock", "HedgeSegment" }
local function meshWall(parent: Instance, base: CFrame, length: number, rows: number, hedge: boolean)
	local blockScale, blockL, blockH, depth = 1.2, 3.7, 1.62, 1.8
	makePart({ Name = "Grout", Size = Vector3.new(depth - 0.2, rows * blockH, length), CFrame = base * CFrame.new(0, rows * blockH / 2, -length / 2),
		Color = Models.shade(P.Stone, 0.55), Collide = true }, parent)
	local turn = CFrame.Angles(0, math.pi / 2, 0) -- block's long axis (X) along the wall
	for r = 0, rows - 1 do
		local z = -(if r % 2 == 0 then blockL / 2 else blockL)
		while z > -length + blockL * 0.3 do
			local block = Meshes.piece("WallBlock", base * CFrame.new(0, r * blockH + blockH / 2, z) * turn, blockScale,
				lerpColor(P.Stone, P.StoneLight), parent)
			if block then
				block.CastShadow = r == rows - 1
			end
			z -= blockL
		end
	end
	if hedge then
		local top = rows * blockH
		local box = makePart({ Name = "Hedge", Size = Vector3.new(depth + 1.2, 2.2, length), CFrame = base * CFrame.new(0, top + 1.1, -length / 2),
			Color = P.Hedge, Collide = true }, parent)
		box.Transparency = 1
		local step = 4.4
		local z = -step / 2
		while z > -length - 0.5 do
			local segCf = base * CFrame.new(rng:NextNumber(-0.1, 0.1), top - 0.05, math.max(z, -length + 2)) * turn
			local segScale = 1.3 * rng:NextNumber(0.95, 1.05)
			local leafColor = Models.shade(P.Hedge, rng:NextNumber(0.92, 1.08))
			Meshes.piece("HedgeSegment", segCf, segScale, leafColor, parent)
			local hi = Meshes.piece("HedgeSegmentB", segCf, segScale, Models.shade(leafColor, 1.15), parent)
			if hi then
				hi.CastShadow = false
			end
			z -= step
		end
	end
end

-- Stone brick wall from a to b (on the XZ plane), with a hedge on top.
local function brickWall(parent: Instance, a: Vector3, b: Vector3, rows: number, hedge: boolean)
	local length = (b - a).Magnitude
	local base = CFrame.lookAt(a, b) -- -Z along the wall
	if Meshes.has(WALL_MESHES) then
		meshWall(parent, base, length, rows, hedge)
		return
	end
	local brickL, brickH, depth = 4, 1.6, 1.8
	makePart({ Name = "Grout", Size = Vector3.new(depth - 0.3, rows * brickH, length), CFrame = base * CFrame.new(0, rows * brickH / 2, -length / 2),
		Color = Models.shade(P.Stone, 0.7), Collide = true }, parent)
	for r = 0, rows - 1 do
		local offset = if r % 2 == 0 then 0 else brickL / 2
		local z = -offset
		while z > -length - brickL do
			local z0 = math.max(z - brickL, -length)
			local z1 = math.min(z, 0)
			local len = z1 - z0
			if len > 0.4 then
				makePart({ Name = "Brick", Size = Vector3.new(depth, brickH - 0.18, len - 0.18),
					CFrame = base * CFrame.new(0, r * brickH + brickH / 2, (z0 + z1) / 2), Color = lerpColor(P.Stone, P.StoneLight),
					Shadow = r == rows - 1 }, parent)
			end
			z -= brickL
		end
	end
	if hedge then
		local top = rows * brickH
		makePart({ Name = "Hedge", Size = Vector3.new(depth + 1.2, 2.2, length), CFrame = base * CFrame.new(0, top + 1.1, -length / 2),
			Color = P.Hedge, Collide = true }, parent)
		-- rounded bumps so the hedge reads as foliage, not a box
		local n = math.floor(length / 5)
		for i = 0, n do
			local pz = -length * (i / math.max(n, 1))
			makePart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3.2, CFrame = base * CFrame.new(rng:NextNumber(-0.3, 0.3), top + 2.0, pz),
				Color = Models.shade(P.Hedge, rng:NextNumber(0.95, 1.12)), Shadow = false }, parent)
		end
	end
end

-- Cream cobblestone tiles laid over a grout base.
local COBBLES = { "Cobble1", "Cobble2", "Cobble3" }
local paved: { { X: NumberRange, Y: NumberRange } } = {}
local function tilePath(parent: Instance, minX: number, maxX: number, minZ: number, maxZ: number)
	local tile = 3.6
	local gap = 0.35
	makePart({ Name = "PathBase", Size = Vector3.new(maxX - minX, 0.2, maxZ - minZ),
		CFrame = CFrame.new((minX + maxX) / 2, 0.1, (minZ + maxZ) / 2), Color = P.PathGrout, Collide = true }, parent)
	if Meshes.has(COBBLES) then
		-- rounded, irregular stones in offset rows, like the trailer's hub paths;
		-- skip spots an earlier path already paved so overlapping paths don't z-fight
		local cw, cd = 2.35, 1.9
		local row = 0
		local z = minZ + cd / 2
		while z < maxZ - cd * 0.3 do
			local x = minX + cw / 2 + (if row % 2 == 0 then 0 else cw / 2)
			while x < maxX - cw * 0.3 do
				local covered = false
				for _, r in paved do
					if x > r.X.Min and x < r.X.Max and z > r.Y.Min and z < r.Y.Max then
						covered = true
						break
					end
				end
				if not covered then
					-- origin just above the base so feet (on PathBase, top 0.2) only sink a little
					local stone = Meshes.piece(COBBLES[rng:NextInteger(1, 3)],
						CFrame.new(x + rng:NextNumber(-0.1, 0.1), 0.05, z + rng:NextNumber(-0.08, 0.08)) * CFrame.Angles(0, rng:NextNumber(-0.15, 0.15), 0),
						rng:NextNumber(0.97, 1.06), lerpColor(P.Path, Models.shade(P.Path, 0.9)), parent)
					if stone then
						stone.CastShadow = false
					end
				end
				x += cw
			end
			z += cd
			row += 1
		end
		table.insert(paved, { X = NumberRange.new(minX, maxX), Y = NumberRange.new(minZ, maxZ) })
		return
	end
	local x = minX
	local row = 0
	while x < maxX - 0.5 do
		local z = minZ + (if row % 2 == 0 then 0 else tile / 2)
		if row % 2 == 1 then
			makePart({ Name = "Tile", Size = Vector3.new(tile - gap, 0.3, tile / 2 - gap),
				CFrame = CFrame.new(x + tile / 2, 0.25, minZ + tile / 4), Color = lerpColor(P.Path, Models.shade(P.Path, 0.94)), Shadow = false }, parent)
		end
		while z < maxZ - 0.5 do
			local zl = math.min(tile, maxZ - z)
			makePart({ Name = "Tile", Size = Vector3.new(math.min(tile, maxX - x) - gap, 0.3, zl - gap),
				CFrame = CFrame.new(x + math.min(tile, maxX - x) / 2, 0.25 + rng:NextNumber(0, 0.04), z + zl / 2),
				Color = lerpColor(P.Path, Models.shade(P.Path, 0.93)), Shadow = false }, parent)
			z += tile
		end
		x += tile
		row += 1
	end
end

local function sign(parent: Instance, pos: Vector3, title: string, hpText: string)
	-- a fixed overhead sign facing the player walking up the lane (a billboard
	-- turned with the camera and filled a phone screen when passing under it)
	local anchor = makePart({ Name = "ZoneSign", Size = Vector3.new(26, 11, 0.2), CFrame = CFrame.new(pos), Color = P.Stone }, parent)
	anchor.Transparency = 1
	CollectionService:AddTag(anchor, "ZoneSign") -- the client fades it out up close (Effects.luau)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ZoneLabel"
	gui.Face = Enum.NormalId.Front -- -Z, toward the hub
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.Parent = anchor

	local function label(text: string, y: number, h: number, color: Color3)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, h)
		t.Position = UDim2.fromScale(0, y)
		t.Font = Config.Ui.Font
		t.Text = text
		t.TextScaled = true
		t.TextColor3 = color
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = P.UiStroke
		stroke.Parent = t
		t.Parent = gui
	end
	label(title, 0, 0.22, P.UiText)
	label(hpText, 0.22, 0.48, P.HpRed)
	label("⇓⇓⇓", 0.68, 0.3, P.UiText)
end

-- A launch pad: a glowing plate with a light column and a floating label. Purely a
-- marker; Travel.luau decides who is standing on it from positions (Formulas.homePadPos,
-- Config.Launch.HubPadPosition), so nothing here can be touched or moved to cheat.
-- kind "Home" flies to the hub; "Out" (the hub's pad) flies to the player's best zone,
-- and each client writes its own zone on that label (Travel controller).
local function launchPad(parent: Instance, pos: Vector3, size: Vector3, color: Color3, kind: string, text: string)
	local model = Instance.new("Model")
	model.Name = "LaunchPad" .. kind
	local base = makePart({ Name = "Base", Size = Vector3.new(size.X, size.Y, size.Z), CFrame = CFrame.new(pos.X, size.Y / 2 + 0.02, pos.Z),
		Color = Models.shade(color, 0.45), Collide = false, Shadow = false }, model)
	local glow = makePart({ Name = "Glow", Size = Vector3.new(size.X - 0.9, 0.12, size.Z - 0.9), CFrame = CFrame.new(pos.X, size.Y + 0.06, pos.Z),
		Color = color, Material = Enum.Material.Neon, Shadow = false }, model)
	-- chevrons pointing the way you will fly (home pads: back to the hub, -Z)
	local dir = if kind == "Home" then -1 else 1
	for i = -1, 1 do
		local chevron = makePart({ Name = "Chevron", Size = Vector3.new(math.min(size.X * 0.5, 4), 0.14, 0.45),
			CFrame = CFrame.new(pos.X, size.Y + 0.14, pos.Z + i * math.min(size.Z * 0.28, 1.6) * dir), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, Shadow = false }, model)
		chevron.Transparency = 0.15 + (i + 1) * 0.25
	end
	-- a soft light column so the pad can be found from across a zone
	local column = makePart({ Name = "Column", Shape = Enum.PartType.Cylinder, Size = Vector3.new(26, math.min(size.X, size.Z) * 0.8, math.min(size.X, size.Z) * 0.8),
		CFrame = CFrame.new(pos.X, 13, pos.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = color, Material = Enum.Material.Neon, Shadow = false }, model)
	column.Transparency = 0.82
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(1, 1.6)
	sparks.Rate = 10
	sparks.Speed = NumberRange.new(6, 9)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(8, 8)
	sparks.LightEmission = 0.8
	sparks.Parent = glow
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromScale(11, 3.2)
	gui.StudsOffset = Vector3.new(0, 7.5, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.Adornee = base
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Config.Ui.Font
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = P.UiStroke
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = base
	model.PrimaryPart = base
	model:SetAttribute("Kind", kind)
	CollectionService:AddTag(model, "LaunchPad")
	model.Parent = parent
end

----------------------------------------------------------------------
-- Build
----------------------------------------------------------------------
local function buildGround(map: Folder)
	makePart({ Name = "Outer", Size = Vector3.new(900, 4, 1800), CFrame = CFrame.new(0, -2.2, 500), Color = P.GrassDark, Collide = true }, map)
	makePart({ Name = "HubGround", Size = Vector3.new(W.HubSize.X, 1, W.HubSize.Y), CFrame = CFrame.new(0, -0.5, 0), Color = P.Grass, Collide = true }, map)
end

-- Distant rolling hills and a far tree line, so the horizon fades into haze
-- like the trailer instead of ending at a hard grass edge. Non-colliding.
local function buildHorizon(map: Folder)
	local rng = Random.new(4242) -- own seed: changing the horizon must not reshuffle the hub or plants
	local far = Instance.new("Folder")
	far.Name = "Horizon"
	far.Parent = map
	local laneEnd = World.zoneStartZ(Config.Zones.Count) + W.ZoneLength
	local function hill(x: number, z: number, w: number, h: number, color: Color3)
		local part = makePart({ Name = "Hill", Size = Vector3.new(w, h, w * rng:NextNumber(0.7, 1.1)),
			CFrame = CFrame.new(x, -h * 0.25, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color = color, Shadow = false }, far)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	local z = -140
	while z < laneEnd + 200 do
		for _, sx in { -1, 1 } do
			hill(sx * rng:NextNumber(150, 260), z + rng:NextNumber(-20, 20), rng:NextNumber(90, 170), rng:NextNumber(26, 60),
				P.GrassDark:Lerp(Models.shade(P.GrassDark, 0.85), rng:NextNumber()))
		end
		z += 70
	end
	-- a far tree line between the lane and the hills
	z = -100
	while z < laneEnd + 100 do
		for _, sx in { -1, 1 } do
			local x = sx * rng:NextNumber(85, 130)
			local leaf = if rng:NextNumber() < 0.12 then P.PurpleLeaf else P.TreeLeaf:Lerp(P.TreeLeafDark, rng:NextNumber())
			local tree = Models.buildTree(CFrame.new(x, 0, z + rng:NextNumber(-6, 6)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), leaf,
				rng:NextNumber(1.4, 2.2), far)
			for _, d in tree:GetDescendants() do
				if d:IsA("BasePart") then -- unreachable scenery: no physics, no far shadows
					d.CanCollide = false
					d.CastShadow = false
				end
			end
		end
		z += 18
	end
end

-- True when a lawn decoration at (x, z) would stand in the greenhouse.
local function inGreenhouse(x: number, z: number): boolean
	local C = Config.Pals
	local r = C.ArcRadius + 9
	local dx, dz = x - (C.Center.X - 3), z - C.Center.Z
	return dx * dx + dz * dz < r * r
end

local function buildHub(map: Folder)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = map
	local hx, hz = W.HubSize.X / 2, W.HubSize.Y / 2
	local opening = W.ZoneWidth / 2

	-- walls: south (behind the shop), west, east, north with the lane opening
	brickWall(hub, Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz), 3, true)
	brickWall(hub, Vector3.new(-hx, 0, -hz), Vector3.new(-hx, 0, hz), 3, true)
	brickWall(hub, Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz), 3, true)
	brickWall(hub, Vector3.new(-hx, 0, hz), Vector3.new(-opening - 1.5, 0, hz), 3, true)
	brickWall(hub, Vector3.new(opening + 1.5, 0, hz), Vector3.new(hx, 0, hz), 3, true)
	-- stone gate pillars with ball tops framing the lane (mesh only)
	if Meshes.has({ "Pillar", "PillarBall" }) then
		for _, sx in { -1, 1 } do
			local cf = CFrame.new(sx * (opening + 2.2), 0, hz)
			local pillar = Meshes.piece("Pillar", cf, 1.25, P.StoneLight, hub)
			if pillar then
				pillar.CanCollide = true
			end
			Meshes.piece("PillarBall", cf, 1.25, P.Path, hub)
		end
	end

	-- paths: spawn to lane, and the shop walkway
	tilePath(hub, -8, 8, -34, W.LaneStartZ)
	tilePath(hub, -hx + 4, hx - 4, -36, -28)

	-- spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(W.SpawnPosition)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Parent = hub
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end

	-- the pad that flies you out to your best zone
	launchPad(hub, Config.Launch.HubPadPosition, Config.Launch.HubPadSize, Config.Launch.OutColor, "Out", "🚀 ZONE 1")

	-- flowers and grass tufts on the lawn (kept off the paths)
	local deco = Instance.new("Folder")
	deco.Name = "Decor"
	deco.Parent = hub
	local placed = 0
	while placed < 70 do
		local x = rng:NextNumber(-hx + 4, hx - 4)
		local z = rng:NextNumber(-24, hz - 4)
		if math.abs(x) > 10 and not inGreenhouse(x, z) then
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			if placed % 3 == 0 then
				Models.buildFlower(cf, P.Flower, deco)
			else
				Models.buildTuft(cf, Models.shade(P.Grass, 0.8), deco)
			end
			placed += 1
		end
	end

	-- a few rocks on the lawn (mesh only, own rng)
	local hrng = Random.new(777)
	for _ = 1, Config.Scatter.HubRocks do
		local x = hrng:NextNumber(-hx + 5, hx - 5)
		local z = hrng:NextNumber(-20, hz - 6)
		if math.abs(x) > 11 and not inGreenhouse(x, z) then
			if not Models.buildRock(CFrame.new(x, 0, z) * CFrame.Angles(0, hrng:NextNumber(0, 6.28), 0), hrng:NextNumber(0.7, 1.6), P.StoneLight, deco) then
				break
			end
		end
	end

	-- trees around the outside of the hub
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	trees.Parent = map
	for i = 1, 46 do
		local side = i % 3
		local x, z
		if side == 0 then
			x, z = rng:NextNumber(-hx - 30, hx + 30), rng:NextNumber(-hz - 28, -hz - 8)
		elseif side == 1 then
			x, z = rng:NextNumber(-hx - 30, -hx - 8), rng:NextNumber(-hz, hz + 20)
		else
			x, z = rng:NextNumber(hx + 8, hx + 30), rng:NextNumber(-hz, hz + 20)
		end
		local leaf = if rng:NextNumber() < 0.15 then P.PurpleLeaf else lerpColor(P.TreeLeaf, P.TreeLeafDark)
		Models.buildTree(CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), leaf, rng:NextNumber(0.9, 1.4), trees)
	end
end

-- Plant Pals greenhouse on the west lawn (Config.Pals): a paved floor, a glass back wall
-- with an awning, and the pots. Like the launch pads, the pots are only markers: Pals.luau
-- decides who stands at one from positions, and every client draws its own seedlings in
-- them (PalView), so two players can use the same pot at once.
local function buildGreenhouse(map: Folder)
	local C = Config.Pals
	local house = Instance.new("Folder")
	house.Name = "Greenhouse"
	house.Parent = map
	local c = C.Center
	local back = c.X - C.ArcRadius - 6 -- X of the glass wall, behind the pots
	local span = C.ArcRadius + 3 -- span the wall's length along Z
	local WHITE = Color3.fromRGB(245, 245, 240)
	local GLASS = Color3.fromRGB(190, 235, 255)
	local POT = Color3.fromRGB(200, 108, 66)
	local SOIL = Color3.fromRGB(92, 62, 44)

	-- paved floor
	makePart({ Name = "Floor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, (C.ArcRadius + 5) * 2, (C.ArcRadius + 5) * 2),
		CFrame = CFrame.new(c.X - 3, 0.1, c.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = P.Path, Shadow = false }, house)
	makePart({ Name = "FloorRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16, (C.ArcRadius + 6) * 2, (C.ArcRadius + 6) * 2),
		CFrame = CFrame.new(c.X - 3, 0.08, c.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = P.PathGrout, Shadow = false }, house)

	-- glass back wall: white posts, a top rail and one pane
	local wallH = 8
	for i = 0, 4 do
		makePart({ Name = "Post", Size = Vector3.new(0.6, wallH, 0.6), CFrame = CFrame.new(back, wallH / 2, c.Z - span + i * span / 2), Color = WHITE, Collide = true }, house)
	end
	makePart({ Name = "Rail", Size = Vector3.new(0.7, 0.6, span * 2 + 0.6), CFrame = CFrame.new(back, wallH, c.Z), Color = WHITE }, house)
	makePart({ Name = "Sill", Size = Vector3.new(0.9, 1, span * 2 + 0.6), CFrame = CFrame.new(back, 0.5, c.Z), Color = WHITE, Collide = true }, house)
	local pane = makePart({ Name = "Glass", Size = Vector3.new(0.25, wallH - 1, span * 2), CFrame = CFrame.new(back, wallH / 2 + 0.5, c.Z), Color = GLASS,
		Material = Enum.Material.Glass, Collide = true, Shadow = false }, house)
	pane.Transparency = 0.55
	-- awning: a glass pane tilted up and forward from the top rail, with a white front beam
	local reach, rise = 4.6, 2.6
	local awning = makePart({ Name = "Awning", Size = Vector3.new(0.25, math.sqrt(reach * reach + rise * rise), span * 2),
		CFrame = CFrame.new(back + reach / 2, wallH + rise / 2, c.Z) * CFrame.Angles(0, 0, -math.atan2(reach, rise)), Color = GLASS,
		Material = Enum.Material.Glass, Shadow = false }, house)
	awning.Transparency = 0.6
	makePart({ Name = "AwningBeam", Size = Vector3.new(0.5, 0.5, span * 2 + 0.6), CFrame = CFrame.new(back + reach, wallH + rise, c.Z), Color = WHITE }, house)

	-- the sign over the wall, facing the path (+X)
	local board = makePart({ Name = "Sign", Size = Vector3.new(0.5, 3.4, 15), CFrame = CFrame.new(back + reach + 0.3, wallH + rise + 1.9, c.Z), Color = Color3.fromRGB(88, 170, 96) }, house)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right -- +X
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	gui.Parent = board
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 1)
	title.Font = Config.Ui.Font
	title.Text = "🌱 PLANT PALS"
	title.TextScaled = true
	title.TextColor3 = P.UiText
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = P.UiStroke
	stroke.Parent = title
	title.Parent = gui

	-- the pots: terracotta tub, rim and soil; the client grows things on the soil
	for slot = 1, Formulas.palPotCount() do
		local at = Formulas.palPotPos(slot)
		local pot = Instance.new("Model")
		pot.Name = "PalPot" .. slot
		local r, h = C.PotRadius, C.PotHeight
		local tub = makePart({ Name = "Tub", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, r * 2, r * 2),
			CFrame = CFrame.new(at.X, h / 2, at.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = POT, Collide = true }, pot)
		makePart({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, r * 2 + 0.5, r * 2 + 0.5),
			CFrame = CFrame.new(at.X, h - 0.1, at.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = Models.shade(POT, 1.12), Collide = true }, pot)
		makePart({ Name = "Soil", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, r * 2 - 0.3, r * 2 - 0.3),
			CFrame = CFrame.new(at.X, h + 0.12, at.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = SOIL, Shadow = false }, pot)
		-- a ring on the floor showing where to stand
		local ring = makePart({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, C.StepRadius * 2, C.StepRadius * 2),
			CFrame = CFrame.new(at.X, 0.24, at.Z) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(150, 230, 120), Shadow = false }, pot)
		ring.Transparency = 0.55
		pot.PrimaryPart = tub
		pot:SetAttribute("Slot", slot)
		CollectionService:AddTag(pot, "PalPot")
		pot.Parent = house
	end
end

local function buildShop(map: Folder)
	local shop = Instance.new("Folder")
	shop.Name = "AxeShop"
	shop.Parent = map
	local count = #Config.Axes
	local spacing = 9.5
	local startX = -(count - 1) * spacing / 2
	local hz = W.HubSize.Y / 2
	for i, def in Config.Axes do
		-- cheapest on the left as seen from the hub with the starting camera (looking +Z), so X decreases with i
		local x = -(startX + (i - 1) * spacing)
		local pz = -hz + 5
		-- display post: stepped stone base + short column (mesh), or the old stump
		local post = Meshes.piece("ShopPost", CFrame.new(x, 0, pz), 1, P.Pedestal, shop)
		local topY = 2.5
		if post then
			post.CanCollide = true
			topY = MeshData.ShopPost.Size.Y
		else
			makePart({ Name = "Pedestal", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 2.6, 2.6),
				CFrame = CFrame.new(x, 1.1, pz) * CFrame.Angles(0, 0, math.pi / 2), Color = P.Pedestal, Collide = true }, shop)
			makePart({ Name = "PedestalTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3.0, 3.0),
				CFrame = CFrame.new(x, 2.3, pz) * CFrame.Angles(0, 0, math.pi / 2), Color = Models.shade(P.Pedestal, 0.92), Collide = true }, shop)
		end
		-- display axe standing on its handle (head height = post top + handle length)
		local axe = Models.buildAxe(def, 1.15)
		local handle = if Meshes.has(Models.AXE_PIECES) then 5.4 * Config.MeshScale.Axe * 1.15 else 4.9
		local headY = topY + handle
		axe:PivotTo(CFrame.new(x, headY, pz) * CFrame.Angles(-math.pi / 2, 0, 0))
		axe.Name = "Display"
		axe:SetAttribute("AxeIndex", i)
		axe.Parent = shop
		-- the pad you step on to buy / equip (client tints it per player)
		local pad = makePart({ Name = "Pad", Size = Vector3.new(spacing - 1.4, 0.3, 6.5),
			CFrame = CFrame.new(x, 0.2, pz + 7.5), Color = P.PadLocked }, shop)
		pad.CanTouch = true
		pad:SetAttribute("AxeIndex", i)
		World.ShopPads[pad] = i
	end
end

local function buildLane(map: Folder, plantsFolder: Folder)
	local lane = Instance.new("Folder")
	lane.Name = "Lane"
	lane.Parent = map
	local half = W.ZoneWidth / 2
	local span = W.ZoneLength + W.GateLength
	local laneEnd = World.zoneStartZ(Config.Zones.Count) + W.ZoneLength

	-- entrance strip from the hub wall to zone 1
	tilePath(lane, -half, half, W.HubSize.Y / 2, W.LaneStartZ)

	for k = 1, Config.Zones.Count do
		local theme = Formulas.zoneTheme(k)
		local z0 = World.zoneStartZ(k)
		local zFolder = Instance.new("Folder")
		zFolder.Name = string.format("Zone%02d", k)
		zFolder.Parent = lane

		makePart({ Name = "Ground", Size = Vector3.new(W.ZoneWidth, 1, W.ZoneLength), CFrame = CFrame.new(0, -0.48, z0 + W.ZoneLength / 2),
			Color = theme.Ground, Collide = true }, zFolder)
		-- borders: low coloured kerbs (lime in the trailer's endless zones)
		for _, sx in { -1, 1 } do
			makePart({ Name = "Border", Size = Vector3.new(3, W.BorderHeight, span), CFrame = CFrame.new(sx * (half + 1.5), W.BorderHeight / 2, z0 + span / 2 - W.GateLength),
				Color = theme.Border, Collide = true }, zFolder)
		end
		-- gate strip after this zone
		if k < Config.Zones.Count then
			tilePath(zFolder, -half, half, z0 + W.ZoneLength, z0 + span)
		end
		sign(zFolder, Vector3.new(0, 14, z0 - 1), Formulas.zoneName(k), Formulas.short(Formulas.zoneHp(k)) .. " HP")

		-- boss gate: a glowing wall across the gate strip after a boss zone. Solid for
		-- everyone on the server; each client opens it locally once that player has beaten
		-- the boss (MonsterView), and the server pushes back anyone past a closed gate.
		if Formulas.isBossZone(k) and k < Config.Zones.Count then
			local h = Config.Monsters.GateWallHeight
			local wall = makePart({ Name = "BossGate", Size = Vector3.new(W.ZoneWidth, h, 1.2), CFrame = CFrame.new(0, h / 2, World.gateZ(k)),
				Color = theme.Border, Material = Enum.Material.ForceField, Collide = true, Shadow = false }, zFolder)
			wall.Transparency = 0.3
			wall:SetAttribute("Zone", k)
			CollectionService:AddTag(wall, "BossGate")
		end

		-- HOME launch pad in the gate strip after this zone (Travel.luau flies you to the hub)
		if k < Config.Zones.Count then
			launchPad(zFolder, Formulas.homePadPos(k), Config.Launch.PadSize, Config.Launch.HomeColor, "Home", "🏠 HOME")
		end

		-- trees outside the lane, tinted toward the zone theme
		for i = 0, math.floor(span / 14) do
			for _, sx in { -1, 1 } do
				local x = sx * (half + rng:NextNumber(10, 36))
				local z = z0 - W.GateLength + i * 14 + rng:NextNumber(-4, 4)
				local leaf = if rng:NextNumber() < 0.5 then theme.Main else lerpColor(P.TreeLeaf, P.TreeLeafDark)
				Models.buildTree(CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), leaf, rng:NextNumber(0.9, 1.5), zFolder)
			end
		end

		-- ground detail between the plants (own rng so the plant layout never shifts)
		do
			local srng = Random.new(9000 + k)
			local S = Config.Scatter
			local half = W.ZoneWidth / 2 - 1
			for _ = 1, S.TuftsPerZone do
				local cf = CFrame.new(srng:NextNumber(-half, half), 0, z0 + srng:NextNumber(1, W.ZoneLength - 1)) * CFrame.Angles(0, srng:NextNumber(0, 6.28), 0)
				if not Models.buildZoneTuft(cf, srng:NextNumber(0.8, 1.3), Models.shade(theme.Ground, 1.35):Lerp(P.GrassDark, 0.35), zFolder) then
					break
				end
			end
			for _ = 1, S.RocksPerZone do
				local cf = CFrame.new(srng:NextNumber(-half, half), 0, z0 + srng:NextNumber(1, W.ZoneLength - 1)) * CFrame.Angles(0, srng:NextNumber(0, 6.28), 0)
				if not Models.buildRock(cf, srng:NextNumber(0.6, 1.4), Models.shade(theme.Ground, 0.8):Lerp(P.Stone, 0.5), zFolder) then
					break
				end
			end
		end

		-- plant field
		local zonePlants: { Plant } = {}
		World.ZonePlants[k] = zonePlants
		World.ZoneAlive[k] = 0
		local pFolder = Instance.new("Folder")
		pFolder.Name = zFolder.Name
		pFolder.Parent = plantsFolder
		local maxHp = Formulas.zoneHp(k)
		local cols = math.floor(W.ZoneWidth / W.PlantSpacing)
		local rows = math.floor(W.ZoneLength / W.PlantSpacing)
		local x0 = -cols * W.PlantSpacing / 2 + W.PlantSpacing / 2
		for r = 0, rows - 1 do
			for c = 0, cols - 1 do
				local pos = Vector3.new(
					x0 + c * W.PlantSpacing + rng:NextNumber(-W.PlantJitter, W.PlantJitter),
					0,
					z0 + W.PlantSpacing / 2 + r * W.PlantSpacing + rng:NextNumber(-W.PlantJitter, W.PlantJitter)
				)
				-- boss zones keep a clearing near the far end for the boss (World.denCenter)
				if Formulas.isBossZone(k) and (Vector3.new(pos.X, 0, pos.Z) - World.denCenter(k)).Magnitude < Config.Monsters.DenRadius then
					continue
				end
				local model = Models.buildPlant(theme, CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng)
				model:SetAttribute("Zone", k)
				model:SetAttribute("Alive", true)
				model.Parent = pFolder
				local plant: Plant = {
					Model = model,
					Body = model.PrimaryPart :: BasePart,
					Pos = pos,
					Zone = k,
					Hp = maxHp,
					MaxHp = maxHp,
					Alive = true,
					HpSentAt = 0,
					Golden = false,
				}
				table.insert(World.Plants, plant)
				table.insert(zonePlants, plant)
				World.ZoneAlive[k] += 1
				addToGrid(plant)
			end
		end
	end

	-- end wall and invisible side barriers so nobody walks off the lane
	brickWall(lane, Vector3.new(-half - 3, 0, laneEnd + 1), Vector3.new(half + 3, 0, laneEnd + 1), 3, true)
	for _, sx in { -1, 1 } do
		local wall = makePart({ Name = "Barrier", Size = Vector3.new(2, 60, laneEnd - W.HubSize.Y / 2 + 4),
			CFrame = CFrame.new(sx * (half + 1.5), 30, (W.HubSize.Y / 2 + laneEnd) / 2), Color = P.Stone, Collide = true }, lane)
		wall.Transparency = 1
	end
end

----------------------------------------------------------------------
-- Plant life cycle
-- Plants stay parented forever. State goes to clients as attributes on the
-- model ("Alive", "Hp" as a 0..1 fraction); clients hide dead plants and draw
-- HP bars locally (PlantView.luau). Only the Body's CanCollide changes here,
-- because collision has to be decided by the server.
----------------------------------------------------------------------
function World.showDamage(plant: Plant)
	local now = os.clock()
	if now - plant.HpSentAt < Config.Server.HpReplicateInterval then
		return
	end
	plant.HpSentAt = now
	local f = math.clamp(plant.Hp / plant.MaxHp, 0, 1)
	plant.Model:SetAttribute("Hp", math.floor(f * 100 + 0.5) / 100)
end

----------------------------------------------------------------------
-- Golden plants: a few random plants per zone are worth far more. The client
-- tints and sparkles any plant with the "Golden" attribute. When one breaks,
-- another alive plant in the same zone turns golden, so the count stays even.
----------------------------------------------------------------------
local goldenTarget = Config.Golden.PerZone
local goldenCount: { [number]: number } = {}
local goldRng = Random.new()

local function setGolden(plant: Plant, golden: boolean)
	if plant.Golden == golden then
		return
	end
	plant.Golden = golden
	goldenCount[plant.Zone] = (goldenCount[plant.Zone] or 0) + (if golden then 1 else -1)
	plant.Model:SetAttribute("Golden", if golden then true else nil)
end

local function refillGolden(zone: number)
	local list = World.ZonePlants[zone]
	if not list or #list == 0 then
		return
	end
	local tries = 0
	while (goldenCount[zone] or 0) < goldenTarget and tries < 200 do
		tries += 1
		local plant = list[goldRng:NextInteger(1, #list)]
		if plant.Alive and not plant.Golden then
			setGolden(plant, true)
		end
	end
	-- too many (the target went down after a rush): drop the extras
	if (goldenCount[zone] or 0) > goldenTarget then
		for _, plant in list do
			if (goldenCount[zone] or 0) <= goldenTarget then
				break
			end
			if plant.Golden then
				setGolden(plant, false)
			end
		end
	end
end

-- Golden plants per zone (Rush raises it while a race is live).
function World.setGoldenTarget(n: number)
	goldenTarget = math.max(0, math.floor(n))
	for zone in World.ZonePlants do
		refillGolden(zone)
	end
end

function World.kill(plant: Plant)
	plant.Alive = false
	World.ZoneAlive[plant.Zone] -= 1
	plant.Body.CanCollide = false
	plant.Model:SetAttribute("Alive", false)
	plant.Model:SetAttribute("Hp", nil)
	if plant.Golden then
		setGolden(plant, false)
		refillGolden(plant.Zone) -- after Alive = false, so this plant isn't picked again
	end
	task.delay(W.RespawnTime, function()
		World.respawn(plant)
	end)
end

function World.respawn(plant: Plant)
	-- wait until nobody is standing on the spot
	local clear = Config.Server.RespawnClearRadius
	local blocked = false
	for _ = 1, 30 do
		blocked = false
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local d = Vector3.new(root.Position.X - plant.Pos.X, 0, root.Position.Z - plant.Pos.Z).Magnitude
				if d < clear then
					blocked = true
					break
				end
			end
		end
		if not blocked then
			break
		end
		task.wait(3)
	end
	if blocked then
		-- never force a solid box onto someone (it would trap or fling them); try again later
		task.delay(W.RespawnTime, World.respawn, plant)
		return
	end
	plant.Hp = plant.MaxHp
	plant.Alive = true
	World.ZoneAlive[plant.Zone] += 1
	plant.HpSentAt = 0
	plant.Body.CanCollide = true
	plant.Model:SetAttribute("Alive", true)
	-- a zone that ran short (every plant was dead when gold had to move) tops up here
	if (goldenCount[plant.Zone] or 0) < goldenTarget then
		refillGolden(plant.Zone)
	end
end

function World.build()
	local map = Instance.new("Folder")
	map.Name = "Map"
	local plantsFolder = Instance.new("Folder")
	plantsFolder.Name = "Plants"

	buildGround(map)
	buildHorizon(map)
	buildHub(map)
	buildShop(map)
	buildGreenhouse(map)
	buildLane(map, plantsFolder)

	map.Parent = workspace
	plantsFolder.Parent = workspace
	World.setGoldenTarget(Config.Golden.PerZone)
end

return World
