--!strict
-- What lies on the terrain-water surface, all local (graphics spec 1.4 and 1.6):
--  * foam islands: a few thin invisible parts just above the water carrying the FoamPatches
--    texture on top (seen from above) and bottom (seen from under water), drifting slowly.
--    Skipped until Config.Textures.FoamPatches has an id (no built-in texture looks right). Kept
--    light over the open water (big tile, mostly transparent); a denser patch lies in front of
--    each goal, where the suction churns the water (wakes add their own foam particles).
--  * fake blob shadows under each duck and the ball, because terrain water doesn't show
--    part shadows: a soft dark ellipse that fades with height, pushed away from the sun. The ball's
--    is longer and darker (Config.Water.BallShadow, clip3).
-- Both read ArenaGeometry at runtime, so they follow changes to the pool shape. Both idle while the
-- home menu is up (Quality.inMenu).
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local F = Config.Water.Foam
local SH = Config.Effects.Shadow
local BSH = Config.Water.BallShadow

local WaterSurface = {}

local folder: Folder

local function flatPart(name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	return p
end

----------------------------------------------------------------------------------------------------
-- foam islands
----------------------------------------------------------------------------------------------------
-- The pool is covered by a stack of horizontal strips, each centred on X = 0 and as wide as the
-- pool allows at both of its edges (the pool is convex and symmetric, so checking the strip's
-- four corners is enough). The texture must line up across strips whichever pool edge Roblox
-- starts the tiling from: that holds when every strip's centre sits on a multiple of Tile / 2,
-- so the Z edges are picked from the family +-a + k * Tile.

type FoamLayer = { Tex: Texture, Tile: number, U0: number, V0: number, Dir: number }
local foamLayers: { FoamLayer } = {}
local foamU, foamV = 0, 0

local function wetAt(x: number, z: number): boolean
	local p = Config.Arena.Origin + Vector3.new(x, 0, z)
	return Geo.signedDistance(p) < -F.Margin and Geo.groundY(p) < Geo.WaterY - 0.05
end

-- largest t in [0, limit] where ok(t) holds, assuming ok(0) and monotone
local function reach(ok: (number) -> boolean, limit: number): number
	if not ok(0) then
		return 0
	end
	local lo, hi = 0, limit
	for _ = 1, 24 do
		local mid = (lo + hi) / 2
		if ok(mid) then
			lo = mid
		else
			hi = mid
		end
	end
	return lo
end

-- Z edges in [-L, L] taken from +-a + k * T, with L itself one of them.
local function stripEdges(L: number, T: number): { number }
	local a = L % T
	if a > T / 2 then
		a = T - a
	end
	local out: { number } = {}
	local k = -math.ceil(L / T) - 1
	while k * T - a <= L + 1e-3 do
		for _, v in { k * T - a, k * T + a } do
			if v >= -L - 1e-3 and v <= L + 1e-3 then
				local dup = false
				for _, o in out do
					if math.abs(o - v) < 1e-3 then
						dup = true
					end
				end
				if not dup then
					table.insert(out, v)
				end
			end
		end
		k += 1
	end
	table.sort(out)
	return out
end

local function addTexture(part: Part, face: Enum.NormalId, tile: number, transparency: number, x0: number, z0: number, dir: number)
	local t = Instance.new("Texture")
	t.Name = "Foam"
	t.Texture = Config.texture("FoamPatches", "")
	t.Face = face
	t.StudsPerTileU = tile
	t.StudsPerTileV = tile
	t.Color3 = F.Color
	t.Transparency = transparency
	t.Parent = part
	table.insert(foamLayers, { Tex = t, Tile = tile, U0 = x0, V0 = z0, Dir = dir })
end

local function buildFoam()
	if Config.texture("FoamPatches", "") == "" then
		return
	end
	local Lx = reach(function(x)
		return wetAt(x, 0)
	end, 2000)
	local Lz = reach(function(z)
		return wetAt(0, z)
	end, 2000)
	if Lx < 4 or Lz < 4 then
		return
	end
	local edges = stripEdges(Lz, F.Tile)
	local y = Geo.WaterY + F.Lift
	local o = Config.Arena.Origin
	for i = 1, #edges - 1 do
		local z0, z1 = edges[i], edges[i + 1]
		if z1 - z0 < 0.5 then
			continue
		end
		local h = reach(function(x)
			return wetAt(x, z0) and wetAt(x, z1) and wetAt(-x, z0) and wetAt(-x, z1)
		end, Lx)
		if h < 2 then
			continue
		end
		local part = flatPart(
			"FoamStrip",
			Vector3.new(2 * h, 0.2, z1 - z0),
			CFrame.new(o.X, y, o.Z + (z0 + z1) / 2)
		)
		addTexture(part, Enum.NormalId.Top, F.Tile, F.TopTransparency, -h, z0, 1)
		addTexture(part, Enum.NormalId.Bottom, F.Tile, F.BottomTransparency, -h, z0, 1)
		if F.SparseTransparency < 1 then
			addTexture(part, Enum.NormalId.Top, F.SparseTile, F.SparseTransparency, -h, z0, -1)
		end
	end
	-- denser churned foam in front of each goal mouth
	local P = F.GoalPatch
	if P.Transparency < 1 then
		for _, sign in { -1, 1 } do
			local cx = sign * (Config.Arena.HalfLength - P.Inset - P.Size.X / 2)
			local hx, hz = P.Size.X / 2, P.Size.Y / 2
			if wetAt(cx - hx, -hz) and wetAt(cx + hx, hz) and wetAt(cx - hx, hz) and wetAt(cx + hx, -hz) then
				local patch = flatPart("GoalFoam", Vector3.new(P.Size.X, 0.2, P.Size.Y), CFrame.new(o.X + cx, y + 0.02, o.Z))
				addTexture(patch, Enum.NormalId.Top, P.Tile, P.Transparency, cx - hx, -hz, -1)
			end
		end
	end
end

local function driftFoam(dt: number)
	if #foamLayers == 0 then
		return
	end
	foamU += dt * F.Drift.X
	foamV += dt * F.Drift.Y
	for _, l in foamLayers do
		-- start each strip's tiling where the pool-wide pattern would be at its corner
		l.Tex.OffsetStudsU = (l.U0 + foamU * l.Dir) % l.Tile
		l.Tex.OffsetStudsV = (l.V0 + foamV * l.Dir) % l.Tile
	end
end

----------------------------------------------------------------------------------------------------
-- blob shadows
----------------------------------------------------------------------------------------------------

local RINGS = 4 -- nested circles give the soft edge

type Shadow = {
	Root: BasePart,
	Radius: number,
	Far: number, -- shadow transparency FadeHeight studs up
	Part: Part,
	Gui: SurfaceGui,
	Circles: { Frame },
	Alpha: number, -- last written per-circle transparency
	Shown: boolean,
}
local shadows: { [BasePart]: Shadow } = {}

local function newShadow(root: BasePart, r: number, isBall: boolean): Shadow
	local d = 2 * r * (if isBall then BSH.SizeScale else SH.SizeScale)
	local stretch = if isBall then BSH.Stretch else SH.Stretch
	local part = flatPart("BlobShadow", Vector3.new(d * stretch, 0.05, d), CFrame.new(root.Position))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(128, 128)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Enabled = false
	gui.Parent = part
	local circles: { Frame } = {}
	for i = 1, RINGS do
		local s = 1 - (i - 1) * 0.18
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.5, 0.5)
		c.Size = UDim2.fromScale(s, s)
		c.BackgroundColor3 = SH.Color
		c.BackgroundTransparency = 1
		c.BorderSizePixel = 0
		c.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = c
		table.insert(circles, c)
	end
	return {
		Root = root,
		Radius = r,
		Far = if isBall then BSH.TransparencyFar else SH.TransparencyFar,
		Part = part,
		Gui = gui,
		Circles = circles,
		Alpha = -1,
		Shown = false,
	}
end

local function dropShadow(root: BasePart)
	local s = shadows[root]
	if s then
		shadows[root] = nil
		s.Part:Destroy()
	end
end

local function addShadow(model: Model, isBall: boolean)
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or shadows[root] or not model.Parent then
		return
	end
	shadows[root] = newShadow(root, if isBall then Config.Ball.Radius else Config.Duck.Radius, isBall)
	model.Destroying:Connect(function()
		dropShadow(root)
	end)
end

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
-- live root -> display part whose position the shadow follows instead (the goal replay's clones)
local standIns: { [BasePart]: BasePart } = {}

function WaterSurface.setStandIn(root: BasePart, standIn: BasePart?)
	standIns[root] = standIn
end

function WaterSurface.clearStandIns()
	table.clear(standIns)
end

local function updateShadows()
	table.clear(moveParts)
	table.clear(moveFrames)
	local sun = Lighting:GetSunDirection()
	local away = Vector3.new(-sun.X, 0, -sun.Z)
	away = if away.Magnitude > 0.05 then away.Unit else Vector3.xAxis
	for root, s in shadows do
		if not root:IsDescendantOf(Workspace) then
			dropShadow(root)
			continue
		end
		local stand = standIns[root]
		local pos = if stand and stand.Parent then stand.Position else root.Position
		local height = math.max(0, pos.Y - s.Radius - Geo.WaterY)
		local overWater = Geo.signedDistance(pos) < 0 and Geo.groundY(pos) < Geo.WaterY
		local show = overWater and pos.Y > Geo.WaterY - s.Radius and height < SH.HideHeight
		if show ~= s.Shown then
			s.Shown = show
			s.Gui.Enabled = show
		end
		if not show then
			continue
		end
		-- overall darkness by height, split over the nested circles
		local f = math.clamp(height / SH.FadeHeight, 0, 1)
		local total = 1 - (SH.TransparencyNear + (s.Far - SH.TransparencyNear) * f)
		local per = 1 - (1 - total) ^ (1 / RINGS)
		local alpha = math.floor((1 - per) * 50 + 0.5) / 50
		if alpha ~= s.Alpha then
			s.Alpha = alpha
			for _, c in s.Circles do
				c.BackgroundTransparency = alpha
			end
		end
		local centre = Vector3.new(pos.X, Geo.WaterY + SH.Lift, pos.Z) + away * (height * SH.Offset)
		table.insert(moveParts, s.Part)
		table.insert(moveFrames, CFrame.fromMatrix(centre, away, Vector3.yAxis))
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

----------------------------------------------------------------------------------------------------

function WaterSurface.start()
	folder = Instance.new("Folder")
	folder.Name = "WaterSurfaceFx"
	folder.Parent = Workspace
	buildFoam()

	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local ducks = arena:WaitForChild("Ducks")
		for _, m in ducks:GetChildren() do
			if m:IsA("Model") then
				task.spawn(addShadow, m, false)
			end
		end
		ducks.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				task.spawn(addShadow, m, false)
			end
		end)
		local ball = arena:FindFirstChild("Ball")
		if ball and ball:IsA("Model") then
			task.spawn(addShadow, ball, true)
		end
		arena.ChildAdded:Connect(function(m)
			if m.Name == "Ball" and m:IsA("Model") then
				task.spawn(addShadow, m, true)
			end
		end)
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		if Quality.inMenu() then
			return -- the menu camera is far away; foam and shadows pick up where they left off
		end
		driftFoam(dt)
		updateShadows()
	end)
end

return WaterSurface
