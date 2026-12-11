--!strict
-- The goal whirlpool (Config.Goal.Whirlpool; Syed's pick, option B "Heavy whirlpool"). Local only.
-- Per goal, by graphics tier:
--   High    water body + foam arms + lip foam collar + dark throat (4 spinning MeshParts), spray
--   Medium  water body + foam arms + throat (3 MeshParts, one of them alpha blended), less spray
--   Low     one opaque shell with body, foam and lip foam baked into its map, no spray
-- The shells are thin MeshParts (tools/meshgen/goalwater.py) fitted just inside the collision cone,
-- so nothing reaches past the lip or through the funnel. They wear spiral maps on a planar UV that
-- looks down the funnel axis and they only ever TURN about that axis: a turning spiral reads as water
-- running into the throat. The body and the throat are opaque (AlphaMode Overlay over the part
-- colour: the lighter team colour is the water), so at most two alpha-blended shells overlap.
-- One Heartbeat connection turns every shell of both goals; it allocates nothing but CFrames.
--
-- Crowd owns the "is this goal near or in view" gate and calls setOn; the whirlpool stands still
-- (and its spray stops) for a goal that is off, and in the home menu. A goal scored in a funnel
-- makes its whirlpool race for a moment and its spray burst.
--
-- Until the four meshes and the looks are uploaded (MeshKit.whirlpool) nothing here is built and the
-- old goal FX stay; once they are, the server and Crowd build none of the old water dressing. If
-- the meshes are slow to load (a phone on a bad connection) the goals wait with their plain inner
-- skin and the water is built as soon as a later try gets them (Whirlpool.RetryEvery).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local MeshKit = require(Shared:WaitForChild("MeshKit"))
local Net = require(Shared:WaitForChild("Net"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local G = Config.Goal
local W = G.Whirlpool
local TAU = math.pi * 2
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"

local GoalWater = {}

type Layer = {
	Part: BasePart,
	Offset: CFrame, -- the part's CFrame in the goal frame at angle 0 (bounds centre and importer yaw)
	Rate: number, -- radians per second about the funnel axis
	Angle: number,
}
type Spray = { Att: Attachment, Emitter: ParticleEmitter, Phase: number }
export type Handle = {
	Goal: Instance,
	Sign: number, -- 1 = red goal, -1 = blue goal
	Frame: CFrame, -- Geo.goalFrame: mouth centre, LookVector into the funnel (local +Z out of it)
	Folder: Folder,
	Layers: { Layer },
	Sprays: { Spray },
	On: boolean,
	SurgeAt: number, -- os.clock() of the last goal scored here
	Gone: RBXScriptConnection?,
}

local handles: { Handle } = {}
local wired = false
local retrying = false
local retryRounds = 0 -- background reloads tried this session (capped at W.RetryRounds)
local stepConn: RBXScriptConnection? = nil
local root: Folder? = nil

local function tierNow(): Config.WhirlpoolTier
	return W.Tiers[math.clamp(Quality.level(), 1, #W.Tiers)]
end

local function clearLayers(h: Handle)
	for _, layer in h.Layers do
		layer.Part:Destroy()
	end
	table.clear(h.Layers)
end

local function applySpray(h: Handle)
	local rate = tierNow().SprayRate
	for _, s in h.Sprays do
		-- no spray over a goal whose whirlpool shells are not built (meshes missing or still loading)
		local on = h.On and rate > 0 and #h.Layers > 0
		s.Emitter.Rate = rate
		if s.Emitter.Enabled ~= on then
			s.Emitter.Enabled = on
			if not on then
				s.Emitter:Clear()
			end
		end
	end
end

-- The shells for the current tier (the old ones go first).
local function buildLayers(h: Handle)
	clearLayers(h)
	local inner = if h.Sign > 0 then Config.Colors.GoalInnerRed else Config.Colors.GoalInnerBlue
	local water = inner:Lerp(Color3.new(1, 1, 1), W.BodyBlend)
	local dark = inner:Lerp(Color3.new(0, 0, 0), W.ThroatDarken)
	for _, key in tierNow().Layers do
		local def = W.Layers[key]
		if not def or not MeshKit.ready(def.Mesh) then
			continue
		end
		local part = MeshKit.piece(def.Mesh, h.Frame, if def.Paint == "Throat" then dark else water)
		part.Name = "GoalWater" .. key
		part.Anchored = true
		part.CastShadow = false
		part.Reflectance = 0
		if def.Look ~= "" then
			MeshKit.wear(part, def.Look)
		end
		if def.Paint == "Foam" then
			local look = part:FindFirstChildOfClass("SurfaceAppearance")
			if look then
				look.Color = if h.Sign > 0 then W.FoamRed else W.FoamBlue
			end
		end
		local layer: Layer = {
			Part = part,
			Offset = h.Frame:ToObjectSpace(part.CFrame),
			Rate = def.Turns * TAU * W.Direction,
			Angle = 0,
		}
		part.Parent = h.Folder
		table.insert(h.Layers, layer)
	end
	applySpray(h)
end

-- The spray emitters (made once; the tier only sets their rate).
local function buildSpray(h: Handle)
	local anchor = Instance.new("Part")
	anchor.Name = "SprayAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = h.Frame
	anchor.Parent = h.Folder
	local texture = Config.texture("DropletStreak", SPARKLES)
	local n = math.max(0, W.SprayEmitters)
	for i = 1, n do
		local att = Instance.new("Attachment")
		att.Name = "Spray"
		att.Parent = anchor
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Spray"
		pe.Texture = texture
		pe.Color = ColorSequence.new(W.SprayColor[1], W.SprayColor[2])
		pe.LightEmission = 0.3
		pe.LightInfluence = 0
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, W.SpraySize[1]), NumberSequenceKeypoint.new(1, W.SpraySize[2]) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(W.SprayLife[1], W.SprayLife[2])
		pe.Speed = NumberRange.new(W.SpraySpeed[1], W.SpraySpeed[2])
		pe.SpreadAngle = Vector2.new(W.SpraySpread, W.SpraySpread)
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel
		pe.EmissionDirection = Enum.NormalId.Front
		pe.Rate = 0
		pe.Enabled = false
		pe.Parent = att
		table.insert(h.Sprays, { Att = att, Emitter = pe, Phase = (i - 1) / n * TAU })
	end
end

local sprayRadius = Geo.goalRadiusAt(W.SprayDepth) * W.SprayRadius
local sprayAim = Vector3.new(0, 0, -G.Depth * W.SprayAimDepth)

local function step(dt: number)
	-- the home menu owns the screen: the whirlpools wait
	if Quality.inMenu() then
		return
	end
	local now = os.clock()
	local spraying = tierNow().SprayRate > 0 -- no spray at this tier: skip the orbit maths
	for _, h in handles do
		if not h.On then
			continue
		end
		local boost = 1
		local since = now - h.SurgeAt
		if since < W.SurgeTime then
			boost += (W.SurgeBoost - 1) * (1 - since / W.SurgeTime)
		end
		local frame = h.Frame
		for _, layer in h.Layers do
			local a = (layer.Angle + layer.Rate * dt * boost) % TAU
			layer.Angle = a
			layer.Part.CFrame = frame * CFrame.Angles(0, 0, a) * layer.Offset
		end
		if not spraying then
			continue
		end
		-- the spray emitters orbit just inside the mouth, aiming deeper in and along the orbit
		for _, s in h.Sprays do
			local a = s.Phase + now * W.SprayOrbit * TAU * W.Direction
			local c, sn = math.cos(a), math.sin(a)
			local pos = Vector3.new(sprayRadius * c, sprayRadius * sn, -W.SprayDepth)
			local lean = Vector3.new(-sn, c, 0) * (sprayRadius * W.SprayLean * W.Direction)
			s.Att.CFrame = CFrame.lookAt(pos, sprayAim + lean)
		end
	end
end

local function detach(h: Handle)
	local i = table.find(handles, h)
	if i then
		table.remove(handles, i)
	end
	local gone = h.Gone
	if gone then
		gone:Disconnect()
		h.Gone = nil
	end
	table.clear(h.Layers)
	table.clear(h.Sprays)
	h.Folder:Destroy()
	if #handles == 0 then
		local c = stepConn
		if c then
			c:Disconnect()
			stepConn = nil
		end
	end
end

-- A goal was scored at `pos`: the nearest whirlpool races and its spray bursts.
local function onGoal(pos: unknown)
	if typeof(pos) ~= "Vector3" then
		return
	end
	local best: Handle? = nil
	local bestDist = math.huge
	for _, h in handles do
		local d = (h.Frame.Position - pos).Magnitude
		if d < bestDist then
			best, bestDist = h, d
		end
	end
	if not best or bestDist > G.SuctionRadius * 2 then
		return
	end
	best.SurgeAt = os.clock()
	local burst = tierNow().Burst
	if best.On and burst > 0 then
		for _, s in best.Sprays do
			s.Emitter:Emit(burst)
		end
	end
end

local function wire()
	if wired then
		return
	end
	wired = true
	Quality.changed(function()
		for _, h in handles do
			buildLayers(h)
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(_team: unknown, _scorer: unknown, _assist: unknown, _speed: unknown, pos: unknown)
		onGoal(pos)
	end)
end

-- The client's Workspace folder that holds every whirlpool.
local function holderFolder(): Folder
	local holder = root
	if holder and holder.Parent then
		return holder
	end
	local made = Instance.new("Folder")
	made.Name = "GoalWater"
	made.Parent = Workspace
	root = made
	return made
end

local function meshesReady(): boolean
	return MeshKit.ready(table.unpack(W.Meshes))
end

-- The meshes were not in when a goal was attached: keep trying in the background (RetryEvery
-- seconds, doubling up to RetryMax) while any goal is waiting, then build every goal's shells.
-- A failed first load is never remembered as "no whirlpool this session"; only after W.RetryRounds
-- reloads in total does it stop trying (the goals then keep no whirlpool and no spray).
local function retryLater()
	if retrying or retryRounds >= W.RetryRounds then
		return
	end
	retrying = true
	task.spawn(function()
		local wait = W.RetryEvery
		while #handles > 0 and not meshesReady() and retryRounds < W.RetryRounds do
			retryRounds += 1
			task.wait(wait)
			wait = math.min(wait * 2, W.RetryMax)
			MeshKit.preload(W.Meshes, 8) -- pieces that failed are tried again; ones still loading are left alone
		end
		retrying = false
		-- build whatever did arrive (buildLayers skips a mesh that is still missing)
		for _, h in handles do
			buildLayers(h)
		end
	end)
end

-- Loads the whirlpool MeshParts (yields a few seconds at most; call it before attach). True when
-- they are in. False is not final: attach still makes the goal's handle and retryLater fills it.
function GoalWater.prepare(): boolean
	if not MeshKit.whirlpool() then
		return false
	end
	if not meshesReady() then
		MeshKit.preload(W.Meshes, 8)
	end
	return meshesReady()
end

-- Builds the whirlpool for one goal model (sign 1 = red, -1 = blue) once the arena has replicated.
-- nil when the whirlpool isn't uploaded. If its meshes have not loaded yet the handle is still made
-- (spray only) and the shells are built when a retry gets them. It is removed by itself when the
-- goal leaves the world (an arena rebuild); attach again for the new goal.
function GoalWater.attach(goal: Instance, sign: number): Handle?
	if not MeshKit.whirlpool() then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = goal.Name
	folder.Parent = holderFolder()
	local h: Handle = {
		Goal = goal,
		Sign = sign,
		Frame = Geo.goalFrame(sign),
		Folder = folder,
		Layers = {},
		Sprays = {},
		On = false,
		SurgeAt = -math.huge,
		Gone = nil,
	}
	buildSpray(h)
	buildLayers(h)
	table.insert(handles, h)
	h.Gone = goal.AncestryChanged:Connect(function()
		if not goal:IsDescendantOf(Workspace) then
			detach(h)
		end
	end)
	wire()
	if not stepConn then
		stepConn = RunService.Heartbeat:Connect(step)
	end
	if not meshesReady() then
		warn("GoalWater: the whirlpool meshes are not loaded yet; trying again in the background")
		retryLater()
	end
	return h
end

-- Crowd's gate: a goal near the camera or in view turns (and sprays); otherwise it stands still.
function GoalWater.setOn(h: Handle, on: boolean)
	if h.On ~= on then
		h.On = on
		applySpray(h)
	end
end

-- Removes every whirlpool and the Heartbeat connection.
function GoalWater.clear()
	for i = #handles, 1, -1 do
		detach(handles[i])
	end
end

return GoalWater
