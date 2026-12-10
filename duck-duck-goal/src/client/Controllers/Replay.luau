--!strict
-- Goal replay (trailer 28-40 s). A recorder samples every duck and the ball into a fixed ring
-- buffer (Config.Replay.SampleRate, BufferSeconds). On a goal it keeps recording for `After`
-- seconds, then holds the buffer. At the white flash (Config.Match.GoalCelebration after the Goal
-- event, the same moment Hud's flash peaks) it plays the last moments back on local clones, with
-- the live models hidden, from three camera shots: a low wide tracking shot, a close chase behind
-- the ball and a shot from beside the goal looking out at the incoming ball, slowing to `SlowMo` as
-- the ball enters the funnel. Skipping (SPACE / ENTER / A / the pill) or reaching the end tells the
-- server this player is done; the server's Replay phase ends when every player is. Everything
-- local (clones, hidden models, name tags, team rings, the camera) is put back on every exit path.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Water = require(script.Parent:WaitForChild("Water"))
local WaterSurface = require(script.Parent:WaitForChild("WaterSurface"))

local R = Config.Replay
local S = R.Shots
local UP = Vector3.yAxis
local N = math.max(2, math.ceil(R.SampleRate * R.BufferSeconds)) -- ring size (frames)
local STEP = 1 / R.SampleRate
local RENDER_NAME = "DuckReplay"

local Replay = {}

----------------------------------------------------------------------------------------------------
-- Recorder: one shared ring of sample times and, per tracked model, a ring of root CFrames.
-- Sample k (0-based, counting every sample ever taken) lives in slot k % N + 1.
----------------------------------------------------------------------------------------------------

type Track = {
	Model: Model,
	Root: BasePart,
	IsBall: boolean,
	Frames: { CFrame }, -- preallocated, N long
	Dead: boolean,
	Clone: Model?,
	CloneRoot: BasePart?,
	LastY: number, -- playback: last shown height, for splashes
	Pose: CFrame, -- playback: root CFrame this frame
}

local tracks: { Track } = {}
local times: { number } = table.create(N, 0)
local written = 0 -- samples taken so far
local sampleClock = 0
local freezeAt: number? = nil -- stop recording at this time (After seconds past the goal)
local frozen = false

local function slot(k: number): number
	return k % N + 1
end

local function addTrack(model: Model, isBall: boolean)
	for _, t in tracks do
		if t.Model == model then
			return
		end
	end
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or not model.Parent then
		return
	end
	for _, t in tracks do
		if t.Model == model then
			return
		end
	end
	local track: Track = {
		Model = model,
		Root = root,
		IsBall = isBall,
		-- older samples (before it appeared) show it where it is now
		Frames = table.create(N, root.CFrame),
		Dead = false,
		Clone = nil,
		CloneRoot = nil,
		LastY = 0,
		Pose = CFrame.identity,
	}
	table.insert(tracks, track)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			track.Dead = true
		end
	end)
end

local playing = false

local function sample(now: number)
	local s = slot(written)
	times[s] = now
	for _, t in tracks do
		if not t.Dead then
			t.Frames[s] = t.Root.CFrame
		end
	end
	written += 1
end

local function prune()
	-- drop models that left; only between replays, so indices stay put while one plays
	for i = #tracks, 1, -1 do
		if tracks[i].Dead then
			table.remove(tracks, i)
		end
	end
end

local function onHeartbeat()
	if frozen or playing then
		return
	end
	local now = os.clock()
	local stop = freezeAt
	if stop and now >= stop then
		sample(now)
		frozen = true
		return
	end
	if now - sampleClock >= STEP then
		-- keep the cadence without drifting, but never try to catch up a long hitch
		sampleClock = if now - sampleClock > STEP * 3 then now else sampleClock + STEP
		sample(now)
	end
end

----------------------------------------------------------------------------------------------------
-- Playback state
----------------------------------------------------------------------------------------------------

local skipRemote: RemoteEvent
local goalToken = 0
local goalPos = Vector3.zero
local goalSign = 1
local goalTime = 0 -- recorder clock when the Goal event arrived

local t0, t1 = 0, 0 -- recorded window
local tGoal = 0 -- the ball enters the funnel (recorded clock)
local recT = 0
local cursor = 0 -- sample index with times <= recT
local firstK, lastK = 0, 0
local holdLeft = 0
local holding = false

-- shots (recorded clock): [t0, cutClose) wide, [cutClose, cutGoal) close chase, [cutGoal, end] goal
local cutClose, cutGoal = 0, 0
local shot = 0
local camPos = Vector3.zero
local lookPos = Vector3.zero
local fov = 60
local goalSide = 1
local ballPos = Vector3.zero
local lastBallPos = Vector3.zero
local ballVel = Vector3.zero -- smoothed, recorded studs per second

-- reused every frame by BulkMoveTo
local moveTracks: { Track } = {}
local moveParts: { BasePart } = {} -- every clone part...
local moveOffsets: { CFrame } = {} -- ...its offset from its clone's root...
local moveOwners: { Track } = {} -- ...and whose it is
local moveFrames: { CFrame } = {}

-- things hidden or moved for the replay, put back by restore()
local hiddenParts: { [BasePart]: number } = {}
local hiddenTags: { BillboardGui } = {}
local fxFolder: Instance? = nil
local cloneFolder: Folder? = nil

local function smooth01(x: number): number
	local c = math.clamp(x, 0, 1)
	return c * c * (3 - 2 * c)
end

-- playback speed at a recorded time: 1, easing to SlowMo round the goal
local function speedAt(t: number): number
	local s0 = tGoal - R.SlowMoSeconds
	local s1 = tGoal + R.SlowMoAfter
	local ramp = math.max(R.SlowMoRamp, 1e-3)
	if t <= s0 - ramp or t >= s1 + ramp then
		return 1
	elseif t < s0 then
		return 1 + (R.SlowMo - 1) * smooth01((t - (s0 - ramp)) / ramp)
	elseif t <= s1 then
		return R.SlowMo
	end
	return R.SlowMo + (1 - R.SlowMo) * smooth01((t - s1) / ramp)
end

-- real seconds to play recorded [a, b]
local function wallTime(a: number, b: number): number
	local total = 0
	local t = a
	local h = 1 / 120
	while t < b do
		local d = math.min(h, b - t)
		total += d / math.max(speedAt(t + d * 0.5), 0.05)
		t += d
	end
	return total
end

local function hidePart(p: Instance)
	if p:IsA("BasePart") and hiddenParts[p] == nil then
		hiddenParts[p] = p.LocalTransparencyModifier
		p.LocalTransparencyModifier = 1
	end
end

local function hideModel(model: Instance)
	hidePart(model)
	for _, d in model:GetDescendants() do
		hidePart(d)
	end
end

-- a display copy: no physics, no scripts, no effects or labels; every part anchored and moved
-- with its offset from the root (no reliance on welds)
local function makeClone(t: Track, parent: Folder): (Model?, BasePart?)
	local model = t.Model
	local was = model.Archivable
	model.Archivable = true
	local ok, copy = pcall(function()
		return model:Clone()
	end)
	model.Archivable = was
	if not ok or not copy then
		return nil, nil
	end
	local clone = copy :: Model
	for _, d in clone:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("Attachment")
			or d:IsA("Constraint")
			or d:IsA("WeldConstraint")
			or d:IsA("NoCollisionConstraint")
			or d:IsA("JointInstance")
			or d:IsA("ParticleEmitter")
			or d:IsA("Trail")
			or d:IsA("Beam")
			or d:IsA("Sound")
			or d:IsA("LayerCollector")
		then
			if d.Parent then
				d:Destroy()
			end
		end
	end
	local root = clone:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		clone:Destroy()
		return nil, nil
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
		end
	end
	clone.Name = model.Name .. "_Replay"
	clone.Parent = parent
	return clone, root
end

----------------------------------------------------------------------------------------------------
-- Camera
----------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else fallback
end

-- keep a camera point inside the stadium, above the water in the pool and off the sand wall
local function keepInside(p: Vector3): Vector3
	local q = Geo.clampInside(p, 2)
	local minY = if Geo.signedDistance(q) < 0 then Geo.WaterY + 1.5 else Geo.groundY(q) + 1.5
	return Vector3.new(q.X, math.max(q.Y, minY), q.Z)
end

local function shotAt(t: number): number
	if t >= cutGoal then
		return 3
	elseif t >= cutClose then
		return 2
	end
	return 1
end

local function updateCamera(dt: number)
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local want = shotAt(recT)
	local cut = want ~= shot
	shot = want
	local toGoal = unitOr(flat(goalPos - ballPos), Vector3.new(goalSign, 0, 0))
	local travel = unitOr(flat(ballVel), toGoal)
	local desiredCam: Vector3
	local desiredLook: Vector3
	local smooth: number
	local wantFov: number
	if shot == 1 then
		-- low wide tracking shot, beside the ball on the pool-centre side
		local W = S.Wide
		local side = Vector3.new(-toGoal.Z, 0, toGoal.X)
		if side:Dot(flat(Config.Arena.Origin - ballPos)) < 0 then
			side = -side
		end
		local p = ballPos + side * W.Side - toGoal * W.Back
		desiredCam = keepInside(Vector3.new(p.X, Geo.WaterY + W.Height, p.Z))
		desiredLook = ballPos + toGoal * W.Lead
		smooth, wantFov = W.Smooth, W.Fov
	elseif shot == 2 then
		-- close chase behind the ball
		local C = S.Close
		local side = Vector3.new(-travel.Z, 0, travel.X)
		desiredCam = keepInside(ballPos - travel * C.Back + UP * C.Up + side * C.Side)
		desiredLook = ballPos + travel * 4
		smooth, wantFov = C.Smooth, C.Fov
	else
		-- beside the goal, low over the water, looking out at the ball with the funnel in frame
		local G = S.Goal
		local mouth = Geo.goalTarget(goalSign)
		local inward = Vector3.new(-goalSign, 0, 0)
		local span = math.max(t1 - cutGoal, 1e-3)
		local push = smooth01((recT - cutGoal) / span) * G.PushIn
		local p = mouth + inward * (G.Out + 2 * G.PushIn - push) + Vector3.new(0, 0, goalSide * (G.Side - push))
		desiredCam = keepInside(Vector3.new(p.X, Geo.WaterY + G.Height, p.Z))
		desiredLook = ballPos:Lerp(mouth, G.FunnelBias)
		smooth, wantFov = G.Smooth, G.Fov
	end
	if cut then
		camPos, lookPos, fov = desiredCam, desiredLook, wantFov
	else
		local a = 1 - math.exp(-smooth * dt)
		camPos = camPos:Lerp(desiredCam, a)
		lookPos = lookPos:Lerp(desiredLook, math.min(1, a * 1.6))
		fov += (wantFov - fov) * math.min(1, dt * 4)
	end
	if (lookPos - camPos).Magnitude > 1e-2 then
		cam.CFrame = CFrame.lookAt(camPos, lookPos)
	end
	cam.FieldOfView = fov
end

----------------------------------------------------------------------------------------------------
-- Playback
----------------------------------------------------------------------------------------------------

local function restore()
	RunService:UnbindFromRenderStep(RENDER_NAME)
	for p, v in hiddenParts do
		p.LocalTransparencyModifier = v
	end
	table.clear(hiddenParts)
	for _, tag in hiddenTags do
		tag.Enabled = true
	end
	table.clear(hiddenTags)
	WaterSurface.clearStandIns()
	local fx = fxFolder
	if fx and fx.Parent == nil then
		fx.Parent = Workspace
	end
	fxFolder = nil
	local folder = cloneFolder
	if folder then
		folder:Destroy()
	end
	cloneFolder = nil
	for _, t in tracks do
		t.Clone = nil
		t.CloneRoot = nil
	end
	table.clear(moveTracks)
	table.clear(moveParts)
	table.clear(moveOffsets)
	table.clear(moveOwners)
	table.clear(moveFrames)
	CameraRig.resume()
end

-- end the local replay; `vote` tells the server this player is done with it
local function stop(vote: boolean)
	if not playing then
		return
	end
	playing = false
	restore()
	Hud.hideReplay(vote)
	if vote then
		skipRemote:FireServer()
	end
	-- start recording the next play
	frozen = false
	freezeAt = nil
	sampleClock = os.clock()
	prune()
end

function Replay.skip()
	stop(true)
end

local function pose(recDt: number)
	-- advance the cursor so times[cursor] <= recT < times[cursor + 1]
	while cursor < lastK and times[slot(cursor + 1)] <= recT do
		cursor += 1
	end
	local k0 = cursor
	local k1 = math.min(cursor + 1, lastK)
	local ta, tb = times[slot(k0)], times[slot(k1)]
	local alpha = if tb > ta then math.clamp((recT - ta) / (tb - ta), 0, 1) else 0
	local s0, s1 = slot(k0), slot(k1)
	for _, t in moveTracks do
		local cf = t.Frames[s0]:Lerp(t.Frames[s1], alpha)
		t.Pose = cf
		local y = cf.Position.Y
		if t.IsBall then
			ballPos = cf.Position
		end
		-- a splash where a body drops through the surface fast
		if recDt > 1e-4 then
			local vy = (y - t.LastY) / recDt
			local r = if t.IsBall then Config.Ball.Radius else Config.Duck.Radius
			if t.LastY > Geo.WaterY + r * 0.3 and y <= Geo.WaterY + r * 0.3 and -vy > R.SplashSpeed then
				local pos = cf.Position
				if Geo.signedDistance(pos) < 0 then
					Water.splash(pos, math.clamp(-vy / 30, 0.3, 3), t.IsBall)
				end
			end
		end
		t.LastY = y
	end
	for i, owner in moveOwners do
		moveFrames[i] = owner.Pose * moveOffsets[i]
	end
	Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	if recDt > 1e-4 then
		local v = (ballPos - lastBallPos) / recDt
		ballVel = ballVel:Lerp(v, math.min(1, recDt * 6))
	end
	lastBallPos = ballPos
end

local function render(dt: number)
	if not playing then
		return
	end
	local before = recT
	if holding then
		holdLeft -= dt
		if holdLeft <= 0 then
			stop(true)
			return
		end
	else
		recT = math.min(t1, recT + dt * speedAt(recT))
		if recT >= t1 then
			holding = true
			holdLeft = R.Hold
		end
	end
	pose(recT - before)
	updateCamera(dt)
end

-- earliest recorded moment the ball is at the goal position (the replicated ball reaches it a touch
-- before or after the Goal event); falls back to the event time
local function findGoalTime(ball: Track?): number
	local fallback = math.min(goalTime, times[slot(lastK)])
	if not ball then
		return fallback
	end
	local near = Config.Ball.Radius * 0.8
	for k = firstK, lastK do
		local s = slot(k)
		if times[s] >= goalTime - 1.5 and (ball.Frames[s].Position - goalPos).Magnitude < near then
			return times[s]
		end
	end
	return fallback
end

local function start()
	if playing or not R.Enabled or Config.Match.ReplayTime <= 0 then
		return
	end
	local state = (ReplicatedStorage:FindFirstChild("Match") :: Instance?)
	local st = state and state:GetAttribute("State")
	if st ~= "Goal" and st ~= "Replay" then
		return
	end
	if written < 2 then
		skipRemote:FireServer()
		return
	end
	-- whatever was not caught by the freeze (a late event) is still in the buffer
	frozen = true
	firstK = math.max(0, written - N)
	lastK = written - 1
	local ball: Track? = nil
	for _, t in tracks do
		if t.IsBall and not t.Dead then
			ball = t
		end
	end
	tGoal = findGoalTime(ball)
	local first, last = times[slot(firstK)], times[slot(lastK)]
	t1 = math.min(tGoal + R.After, last)
	t0 = math.max(tGoal - R.Before, first)
	if t1 - t0 < R.MinSeconds or not ball then
		frozen = false
		freezeAt = nil
		skipRemote:FireServer()
		return
	end
	-- fit the server's Replay phase: trim the start (played at full speed) if needed
	local budget = Config.Match.ReplayTime - R.EndSlack - R.Hold
	local excess = wallTime(t0, t1) - budget
	if excess > 0 then
		local latest = tGoal - R.SlowMoSeconds - R.SlowMoRamp - 0.5
		t0 = math.min(t0 + excess, math.max(t0, latest))
	end

	-- shots
	cutGoal = math.max(t0, tGoal - R.SlowMoSeconds - S.Goal.Lead)
	local lead = cutGoal - t0
	cutClose = if lead >= S.ThreeShotMin then t0 + lead * 0.5 else cutGoal
	shot = 0

	-- clones, then hide the live models, their name tags and team rings
	playing = true
	holding = false
	recT = t0
	cursor = firstK
	local folder = Instance.new("Folder")
	folder.Name = "GoalReplay"
	folder.Parent = Workspace
	cloneFolder = folder
	for _, t in tracks do
		if not t.Dead then
			local clone, root = makeClone(t, folder)
			if clone and root then
				t.Clone, t.CloneRoot = clone, root
				WaterSurface.setStandIn(t.Root, root) -- blob shadow follows the replayed body
				table.insert(moveTracks, t)
				local base = root.CFrame:Inverse()
				for _, d in clone:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(moveParts, d)
						table.insert(moveOffsets, base * d.CFrame)
						table.insert(moveOwners, t)
						table.insert(moveFrames, d.CFrame)
					end
				end
			end
			hideModel(t.Model)
		end
	end
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if gui then
		for _, child in gui:GetChildren() do
			if child:IsA("BillboardGui") and child.Enabled then
				local adornee = child.Adornee
				for _, t in tracks do
					if adornee and adornee:IsDescendantOf(t.Model) then
						child.Enabled = false
						table.insert(hiddenTags, child)
						break
					end
				end
			end
		end
	end
	local fx = Workspace:FindFirstChild("LocalFx") -- Effects: team rings and the landing circle
	if fx then
		fxFolder = fx
		fx.Parent = nil
	end

	-- start pose and camera
	while cursor < lastK and times[slot(cursor + 1)] <= recT do
		cursor += 1
	end
	local s = slot(cursor)
	for _, t in moveTracks do
		t.LastY = t.Frames[s].Position.Y
	end
	ballPos = (ball :: Track).Frames[s].Position
	lastBallPos = ballPos
	ballVel = Vector3.zero
	-- the goal camera sits on the side away from where the ball comes in, so it crosses the frame
	local mouth = Geo.goalTarget(goalSign)
	local kGoal = cursor
	while kGoal < lastK and times[slot(kGoal)] < cutGoal do
		kGoal += 1
	end
	goalSide = if (ball :: Track).Frames[slot(kGoal)].Position.Z > mouth.Z then -1 else 1

	CameraRig.suspend()
	Hud.showReplay(Replay.skip)
	pose(0)
	updateCamera(0)
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, render)
end

local function onGoal(_team: string, _scorer: string, _assist: string, _speed: number, pos: Vector3)
	-- people on the home screen (no duck) keep their menu; the server doesn't wait for them
	if Players.LocalPlayer:GetAttribute("InMatch") == false then
		return
	end
	stop(false)
	goalToken += 1
	local token = goalToken
	goalPos = if typeof(pos) == "Vector3" then pos else Vector3.zero
	goalSign = if goalPos.X < 0 then -1 else 1
	goalTime = os.clock()
	freezeAt = goalTime + R.After
	-- the Hud's white flash peaks GoalCelebration after the event: that is the cut into the replay
	task.delay(Config.Match.GoalCelebration, function()
		if token == goalToken then
			start()
		end
	end)
end

function Replay.start()
	skipRemote = Net.get(Net.ToServer.SkipReplay)
	RunService.Heartbeat:Connect(onHeartbeat)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(onGoal)

	local match = ReplicatedStorage:WaitForChild("Match")
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		if st ~= "Goal" and st ~= "Replay" then
			-- the server moved on (kickoff, results): cut out now and record again
			goalToken += 1
			stop(false)
			if frozen or freezeAt then
				frozen = false
				freezeAt = nil
				sampleClock = os.clock()
				prune()
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if not playing then
			return
		end
		local k = io.KeyCode
		if io.UserInputType == Enum.UserInputType.Keyboard then
			if not processed and (k == Enum.KeyCode.Space or k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter) then
				Replay.skip()
			end
		elseif k == Enum.KeyCode.ButtonA then
			Replay.skip()
		end
	end)

	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local ducks = arena:WaitForChild("Ducks")
		for _, m in ducks:GetChildren() do
			if m:IsA("Model") then
				task.spawn(addTrack, m, false)
			end
		end
		ducks.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				if playing then
					hideModel(m) -- joined mid-replay: keep it out of the shot until the replay ends
					task.spawn(function()
						-- park its blob shadow on a part of the clone folder that never moves
						local r = m:WaitForChild("Root", 5)
						local folder = cloneFolder
						if playing and folder and r and r:IsA("BasePart") then
							local park = Instance.new("Part")
							park.Anchored, park.CanCollide, park.CanQuery, park.CanTouch = true, false, false, false
							park.Transparency = 1
							park.CFrame = CFrame.new(0, -1000, 0)
							park.Parent = folder
							WaterSurface.setStandIn(r, park)
						end
					end)
				end
				task.spawn(addTrack, m, false)
			end
		end)
		-- a name tag made mid-replay (a bot filling a leaver's spot) stays hidden until the replay ends
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		playerGui.ChildAdded:Connect(function(child)
			if not playing or not child:IsA("BillboardGui") then
				return
			end
			task.defer(function()
				local adornee = child.Adornee
				if playing and child.Enabled and adornee and adornee:IsDescendantOf(ducks) then
					child.Enabled = false
					table.insert(hiddenTags, child)
				end
			end)
		end)
		local ball = arena:FindFirstChild("Ball")
		if ball and ball:IsA("Model") then
			task.spawn(addTrack, ball, true)
		end
		arena.ChildAdded:Connect(function(m)
			if m.Name == "Ball" and m:IsA("Model") then
				task.spawn(addTrack, m, true)
			end
		end)
	end)
end

return Replay
