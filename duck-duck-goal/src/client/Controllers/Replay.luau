--!strict
-- Goal replay (trailer 23-37 s). A recorder samples every duck and the ball into a fixed ring
-- buffer (Config.Replay.SampleRate, BufferSeconds). On a goal it keeps recording until the ball has
-- been swallowed down the funnel (Config.Goal.SwallowTime + AfterSwallow), then holds the buffer.
-- GoalCelebration after the Goal event a chevron wipe (ReplayOverlay) covers the screen and the
-- replay starts under it: local clones play the last moments back with the live models hidden, from
-- up to five shots picked from the recording: a high crane over the build-up, a chase behind the
-- scorer at their last touch (found in the recording), a tracking shot of the flight from the outer
-- side, a goal-side shot looking across the pool with the funnel in frame, and a shot down the
-- funnel as the ball is swallowed. Slow motion ramps in on the shot and on the dunk; the camera has
-- easing, a field-of-view punch and handheld shake. The dunk flashes white, splashes and replays the
-- scorer's dunk explosion (Celebrations, when present). Letterbox bars, a REPLAY badge and a
-- lower-third card dress it, with a light colour grade (and depth of field off touch). Skipping
-- (SPACE / ENTER / A / the pill) or reaching the end wipes out and tells the server this player is
-- done; the server's Replay phase ends when every player is. Everything local (clones, hidden
-- models, name tags, team rings, effects, the overlay, the camera) is put back on every exit path.
-- Wave 2: paparazzi camera flashes pop in the stands through the replay, with bursts at the touch
-- and the dunk (Crowd, Config.CameraFlash). Every goal's recording is also kept, trimmed to
-- KeepSeconds (at most KeepGoals per match), so Results can play the Play of the Game through
-- Replay.playClip(goalId, onDone). A player with the AutoSkipReplay attribute (conceded twice in a
-- row) gets no replay, just a small "Next kickoff!" pill, and votes to skip at once.
local Lighting = game:GetService("Lighting")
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
local GoalCutscene = require(script.Parent:WaitForChild("GoalCutscene"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Input = require(script.Parent:WaitForChild("Input"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Overlay = require(script.Parent:WaitForChild("ReplayOverlay"))
local Water = require(script.Parent:WaitForChild("Water"))
local WaterSurface = require(script.Parent:WaitForChild("WaterSurface"))
local Crowd = require(script.Parent:WaitForChild("Crowd"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))

local R = Config.Replay
local S = R.Shots
local CAM = R.Camera
local W = R.Wipe
local UP = Vector3.yAxis
local N = math.max(2, math.ceil(R.SampleRate * R.BufferSeconds)) -- ring size (frames)
local STEP = 1 / R.SampleRate
local RENDER_NAME = "DuckReplay"

local Replay = {}

-- false only once the home menu marks the player out of a match ("InMatch" == false); nil on builds
-- without the menu counts as in a match
local function inMatch(): boolean
	return Players.LocalPlayer:GetAttribute("InMatch") ~= false
end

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
local deadCount = 0 -- tracks marked Dead since the last prune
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
		if not track.Dead and not model:IsDescendantOf(Workspace) then
			track.Dead = true
			deadCount += 1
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
	deadCount = 0
end

-- set further down: keeps the frozen goal recording as a clip
local onFrozen: () -> () = function() end

local function onHeartbeat()
	if frozen or playing then
		return
	end
	-- ducks that left mid-match (players leaving, bots swapped out): drop their tracks now, not only
	-- after the next goal (recording only, so no replay holds on to them)
	if deadCount > 0 then
		prune()
	end
	local now = os.clock()
	local stop = freezeAt
	if stop and now >= stop then
		sample(now)
		frozen = true
		onFrozen()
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

-- what the playback reads: the live ring buffer (a goal replay) or a kept clip (Play of the Game)
local pTimes: { number } = times
local pRing = true
local pTracks: { Track } = tracks
local clipMode = false
local clipDone: (() -> ())? = nil
local clipCelebrate: { any }? = nil -- the kept clip's dunk explosion (Celebrate arguments)

local function pslot(k: number): number
	return if pRing then k % N + 1 else k + 1
end

-- kept clips (Config.Replay.KeepGoals), newest last
type Clip = {
	GoalId: number,
	Times: { number },
	Tracks: { { Model: Model, IsBall: boolean, Frames: { CFrame } } },
	GoalTime: number,
	GoalPos: Vector3,
	GoalSign: number,
	Info: Overlay.CardInfo,
	Celebrate: { any }?,
}
local clips: { Clip } = {}
local pendingClipId: number? = nil -- goal id waiting for its recording to freeze
local pendingClipInfo: { Pos: Vector3, Sign: number, Time: number, Info: Overlay.CardInfo }? = nil
local lastCelebrate: { any }? = nil
local lastCelebrateAt = -math.huge
local goalToken = 0
local awaitToken = -1 -- a celebration cutscene plays first: start on the server's Replay phase for this goal
local skipVoted = false -- this player voted to skip; the replay plays on until a majority has
local playToken = 0
local goalPos = Vector3.zero
local goalSign = 1
local goalTime = 0 -- recorder clock when the Goal event arrived
local goalInfo: Overlay.CardInfo = { Team = "", Scorer = "", Assist = "", Speed = 0 }

local t0, t1 = 0, 0 -- recorded window
local tGoal = 0 -- the ball enters the funnel (recorded clock)
local tHit = -1 -- the scorer's last touch (recorded clock), -1 when not found
local hitTrack: Track? = nil
local useHitDip = false
local recT = 0
local realT = 0 -- real seconds since the replay started
local cursor = 0 -- sample index with times <= recT
local firstK, lastK = 0, 0
local holdLeft = 0
local holding = false
local exiting = false
local exitAt = 0
local dunkDone = false
local hitDone = false
local cardState = 0 -- 0 waiting, 1 shown, 2 gone

-- shots: kinds and their recorded start times (filled at start, in order)
local CRANE, CHASE, TRACK, GOAL, FUNNEL = 1, 2, 3, 4, 5
local shotKinds: { number } = {}
local shotStarts: { number } = {}
local shotI = 0
local shot = 0 -- kind on screen
local shotStart = 0
local cutGoal = 0

-- camera
local camPos = Vector3.zero
local lookPos = Vector3.zero
local fov = 60
local roll = 0
local punch = 0 -- field of view kick (degrees)
local shake = 0 -- extra shake (radians)
local shakeT = 0
local phases = { 0, 0, 0, 0 }
local goalSide = 1
local craneAngle = 0
local trackSign = 1
local chaseDir = Vector3.xAxis
local chaseSign = 1
local ballPos = Vector3.zero
local lastBallPos = Vector3.zero
local ballVel = Vector3.zero -- smoothed, recorded studs per second

-- reused every frame by BulkMoveTo
local moveTracks: { Track } = {}
local moveParts: { BasePart } = {} -- every clone part...
local moveOffsets: { CFrame } = {} -- ...its offset from its clone's root...
local moveOwners: { Track } = {} -- ...and whose it is
local moveFrames: { CFrame } = {}

-- things hidden, moved or made for the replay, put back by restore()
local hiddenParts: { [BasePart]: number } = {}
local hiddenTags: { BillboardGui } = {}
local fxFolder: Instance? = nil
local cloneFolder: Folder? = nil
local grade: ColorCorrectionEffect? = nil
local dof: DepthOfFieldEffect? = nil

local function smooth01(x: number): number
	local c = math.clamp(x, 0, 1)
	return c * c * (3 - 2 * c)
end

-- seconds of play recorded after the goal: enough to see the ball swallowed down the throat
local function afterGoal(): number
	return math.max(R.After, Config.Goal.SwallowTime + R.AfterSwallow)
end

-- one slow-motion dip: 1, easing to `slow` over [s0, s1], back to 1
local function dip(t: number, s0: number, s1: number, slow: number, ramp: number): number
	local r = math.max(ramp, 1e-3)
	if t <= s0 - r or t >= s1 + r then
		return 1
	elseif t < s0 then
		return 1 + (slow - 1) * smooth01((t - (s0 - r)) / r)
	elseif t <= s1 then
		return slow
	end
	return slow + (1 - slow) * smooth01((t - s1) / r)
end

-- playback speed at a recorded time: slow on the shot and on the dunk
local function speedAt(t: number): number
	local s = dip(t, tGoal - R.SlowMoSeconds, tGoal + R.SlowMoAfter, R.SlowMo, R.SlowMoRamp)
	if useHitDip then
		s = math.min(s, dip(t, tHit - R.HitSlowBefore, tHit + R.HitSlowAfter, R.HitSlowMo, R.HitSlowRamp))
	end
	return s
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
	DuckModel.neutralFace(clone) -- no mid-blink, squash or bonk face from the live duck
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

local MAX_Y = Geo.WaterY + 60
local TAN_PITCH = math.tan(math.rad(S.MaxPitch))

-- keep a camera point inside the stadium, above the water in the pool and off the sand wall
local function keepInside(p: Vector3): Vector3
	local q = Geo.clampInside(p, 3)
	local minY = if Geo.signedDistance(q) < 0 then Geo.WaterY + 1.5 else Geo.groundY(q) + 1.5
	return Vector3.new(q.X, math.clamp(q.Y, minY, math.max(minY, MAX_Y)), q.Z)
end

-- never look up or down more than MaxPitch
local function limitPitch(from: Vector3, to: Vector3): Vector3
	local d = to - from
	local h = math.sqrt(d.X * d.X + d.Z * d.Z)
	local maxDy = math.max(h, 1) * TAN_PITCH
	if math.abs(d.Y) > maxDy then
		return Vector3.new(to.X, from.Y + math.sign(d.Y) * maxDy, to.Z)
	end
	return to
end

local shownI = 0

local function updateCamera(dt: number)
	local cam = Workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	while shotI < #shotStarts and recT >= shotStarts[shotI + 1] do
		shotI += 1
	end
	local cut = shotI ~= shownI
	local toGoal = unitOr(flat(goalPos - ballPos), Vector3.new(goalSign, 0, 0))
	local travel = unitOr(flat(ballVel), toGoal)
	local centreDir = flat(Config.Arena.Origin - ballPos)
	if cut then
		shownI = shotI
		shot = shotKinds[shotI] or GOAL
		shotStart = shotStarts[shotI] or recT
		local side = Vector3.new(-travel.Z, 0, travel.X)
		if shot == CRANE then
			-- start behind the play (away from the goal), swung StartAngle round
			local back = -toGoal
			local a = math.rad(S.Crane.StartAngle)
			craneAngle = math.atan2(back.X * math.sin(a) + back.Z * math.cos(a), back.X * math.cos(a) - back.Z * math.sin(a))
		elseif shot == TRACK then
			-- from the outer side, so it looks across the pool rather than at the wall
			-- (the inner side when the ball runs along the wall and there is no room outside)
			trackSign = if side:Dot(centreDir) > 0 then -1 else 1
			if Geo.signedDistance(ballPos + side * trackSign * S.Track.Side) > -3 then
				trackSign = -trackSign
			end
		elseif shot == CHASE then
			chaseSign = if side:Dot(centreDir) > 0 then 1 else -1
		end
	end
	local desiredCam: Vector3
	local desiredLook: Vector3
	local smooth: number
	local wantFov: number
	local wantRoll = 0
	local chaser = hitTrack
	if shot == CRANE then
		-- high crane, slowly orbiting the ball
		local C = S.Crane
		local ang = craneAngle + math.rad(C.Orbit) * (recT - shotStart)
		desiredCam = keepInside(Vector3.new(ballPos.X + math.cos(ang) * C.Radius, Geo.WaterY + C.Height, ballPos.Z + math.sin(ang) * C.Radius))
		desiredLook = ballPos + travel * C.Lead
		smooth, wantFov = C.Smooth, C.Fov
	elseif shot == CHASE and chaser then
		-- behind the scorer, looking past it at the ball; holds its heading once the ball is hit
		local Ch = S.Chase
		local duck = chaser.Pose.Position
		if recT < tHit then
			chaseDir = unitOr(flat(ballPos - duck), chaseDir)
		end
		local side = Vector3.new(-chaseDir.Z, 0, chaseDir.X) * chaseSign
		local base = Vector3.new(duck.X, math.max(duck.Y, Geo.WaterY), duck.Z)
		desiredCam = keepInside(base - chaseDir * Ch.Back + UP * Ch.Up + side * Ch.Side)
		desiredLook = duck:Lerp(ballPos, Ch.BallBias)
		smooth, wantFov = Ch.Smooth, Ch.Fov
	elseif shot == TRACK or shot == CHASE then
		-- tracking beside the flying ball from the outer side, looking across the pool
		local T = S.Track
		local side = Vector3.new(-travel.Z, 0, travel.X) * trackSign
		local p = ballPos - travel * T.Back + side * T.Side
		desiredCam = keepInside(Vector3.new(p.X, Geo.WaterY + T.Height, p.Z))
		desiredLook = ballPos + travel * T.Lead
		smooth, wantFov = T.Smooth, T.Fov
	elseif shot == GOAL then
		-- beside the goal, raised, looking across the pool at the incoming ball, funnel in frame
		local G = S.Goal
		local mouth = Geo.goalTarget(goalSign)
		local inward = Vector3.new(-goalSign, 0, 0)
		local span = math.max(tGoal - shotStart, 1e-3)
		local push = smooth01((recT - shotStart) / span) * G.PushIn
		local p = mouth + inward * G.Out + Vector3.new(0, 0, goalSide * (G.Side - push))
		desiredCam = keepInside(Vector3.new(p.X, Geo.WaterY + G.Height, p.Z))
		desiredLook = ballPos:Lerp(mouth, G.FunnelBias)
		smooth, wantFov, wantRoll = G.Smooth, G.Fov, math.rad(G.Roll) * goalSide
	else
		-- in front of and above the mouth, along its axis, looking down the throat
		local F = S.Funnel
		local cf = Geo.goalFrame(goalSign)
		local throat = cf.Position + cf.LookVector * (Config.Goal.Depth * 0.6)
		desiredCam = keepInside(cf.Position - cf.LookVector * F.Dist + Vector3.new(0, 0, goalSide * F.Side))
		desiredLook = throat:Lerp(ballPos, F.BallBias)
		smooth, wantFov = F.Smooth, F.Fov
	end
	-- never inside or right against the ball: rise over it
	local minD = Config.Ball.Radius + 4
	if (desiredCam - ballPos).Magnitude < minD then
		desiredCam = Vector3.new(desiredCam.X, math.min(ballPos.Y + minD, MAX_Y), desiredCam.Z)
	end
	if cut then
		camPos, lookPos, fov, roll = desiredCam, desiredLook, wantFov, wantRoll
	else
		local a = 1 - math.exp(-smooth * dt)
		camPos = camPos:Lerp(desiredCam, a)
		lookPos = lookPos:Lerp(desiredLook, math.min(1, a * 1.6))
		fov += (wantFov - fov) * math.min(1, dt * 4)
		roll += (wantRoll - roll) * math.min(1, dt * 3)
	end
	-- handheld sway, impact shake and the field-of-view punch (real time)
	punch *= math.exp(-CAM.PunchDecay * dt)
	shake *= math.exp(-CAM.ShakeDecay * dt)
	shakeT += dt * CAM.ShakeSpeed
	local amp = math.rad(CAM.ShakeAngle)
	local pitch = amp * (0.6 * math.sin(shakeT * 1.9 + phases[1]) + 0.4 * math.sin(shakeT * 3.3 + phases[2]))
		+ shake * math.sin(shakeT * 31 + phases[3])
	local yaw = amp * (0.6 * math.sin(shakeT * 1.4 + phases[2]) + 0.4 * math.sin(shakeT * 2.7 + phases[4]))
		+ shake * math.sin(shakeT * 27 + phases[1])
	local look = limitPitch(camPos, lookPos)
	if (look - camPos).Magnitude > 1e-2 then
		cam.CFrame = CFrame.lookAt(camPos, look) * CFrame.Angles(pitch, yaw, roll)
	end
	cam.FieldOfView = math.clamp(fov + punch, 20, 100)
end

local function updateEffects()
	local g = grade
	if g then
		local a = math.clamp(realT / math.max(R.Grade.FadeTime, 1e-3), 0, 1)
		local deepest = math.min(R.SlowMo, if useHitDip then R.HitSlowMo else 1)
		local slow = math.clamp((1 - speedAt(recT)) / math.max(1 - deepest, 1e-3), 0, 1)
		g.Saturation = a * (R.Grade.Saturation + slow * R.Grade.SlowSaturation)
		g.Contrast = a * R.Grade.Contrast
		g.Brightness = a * R.Grade.Brightness
	end
	local d = dof
	if d then
		d.FocusDistance = math.clamp((ballPos - camPos).Magnitude, 0, 200)
	end
end

local function dofAllowed(): boolean
	if not R.Dof.Enabled or Input.Touch then
		return false
	end
	-- the shared quality tier (saved graphics level, frame probe, touch cap)
	return Quality.level() >= R.Dof.MinTier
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
	for _, t in pTracks do
		t.Clone = nil
		t.CloneRoot = nil
	end
	Crowd.flashStop()
	table.clear(moveTracks)
	table.clear(moveParts)
	table.clear(moveOffsets)
	table.clear(moveOwners)
	table.clear(moveFrames)
	table.clear(shotKinds)
	table.clear(shotStarts)
	hitTrack = nil
	local g = grade
	if g then
		g:Destroy()
	end
	grade = nil
	local d = dof
	if d then
		d:Destroy()
	end
	dof = nil
	Overlay.hide()
	CameraRig.resume()
end

-- end the local replay; `vote` tells the server this player is done with it
local function stop(vote: boolean)
	if not playing then
		return
	end
	playing = false
	exiting = false
	restore()
	if clipMode then
		-- Play of the Game: no vote, back to the ring buffer, tell the caller
		clipMode = false
		clipCelebrate = nil
		Hud.setClip(false)
		pTimes, pRing, pTracks = times, true, tracks
		local done = clipDone
		clipDone = nil
		if done then
			task.spawn(done)
		end
	else
		Hud.hideReplay(vote)
		if vote then
			skipRemote:FireServer()
		end
	end
	-- start recording the next play
	frozen = false
	freezeAt = nil
	sampleClock = os.clock()
	prune()
end

-- leave the replay (skip or the end of it): wipe out, cut back to the kickoff under the wipe
local function requestExit()
	if not playing or exiting then
		return
	end
	exiting = true
	exitAt = os.clock()
	if not W.Enabled then
		stop(true)
		return
	end
	local token = playToken
	Overlay.wipe(function()
		if playing and token == playToken then
			stop(true)
		end
	end)
end

-- Skip: a vote. Solo, or when this vote makes the majority (Config.Match.SkipShare, counted by the
-- server and published on the Match), leave at once under the wipe; otherwise the replay plays on,
-- the pill shows the count, and the server ends it for everyone once the majority is reached.
function Replay.skip()
	if not playing or exiting then
		return
	end
	if clipMode then
		-- a Play of the Game clip is this player's own: no vote
		requestExit()
		return
	end
	local match = ReplicatedStorage:FindFirstChild("Match")
	local yes = if match then match:GetAttribute("SkipVotes") else nil
	local need = if match then match:GetAttribute("SkipNeeded") else nil
	local y = if type(yes) == "number" then yes else 0
	local n = if type(need) == "number" then need else 1
	if skipVoted then
		return
	end
	if n <= 1 or y + 1 >= n then
		requestExit()
		return
	end
	skipVoted = true
	skipRemote:FireServer("Replay")
	Hud.setSkipVoted(true)
end

-- True while a replay or a Play of the Game clip is on screen (a skip ends it after its wipe).
function Replay.isPlaying(): boolean
	return playing
end

-- the scorer's dunk explosion, from the Celebrations controller when this build has it
local function celebrate()
	local mod = script.Parent:FindFirstChild("Celebrations")
	if not mod or not mod:IsA("ModuleScript") then
		return
	end
	local kept = if clipMode then clipCelebrate else nil
	if clipMode and not kept then
		return
	end
	local ok, err = pcall(function()
		local C = (require :: any)(mod)
		if type(C) ~= "table" then
			return
		end
		if kept then
			if type(C.play) == "function" then
				C.play(kept[1], kept[2], kept[3])
			end
		elseif type(C.replayLast) == "function" then
			C.replayLast()
		end
	end)
	if not ok then
		warn("[Replay] Celebrations.replayLast failed:", err)
	end
end

local function dunk()
	local D = R.Dunk
	Overlay.flash()
	punch += CAM.DunkPunch
	shake += math.rad(CAM.DunkShake)
	Water.splash(Geo.clampInPool(ballPos, 2), D.SplashPower, true)
	Crowd.flashBurst()
	celebrate()
end

local function pose(recDt: number)
	-- advance the cursor so pTimes[cursor] <= recT < pTimes[cursor + 1]
	while cursor < lastK and pTimes[pslot(cursor + 1)] <= recT do
		cursor += 1
	end
	local k0 = cursor
	local k1 = math.min(cursor + 1, lastK)
	local ta, tb = pTimes[pslot(k0)], pTimes[pslot(k1)]
	local alpha = if tb > ta then math.clamp((recT - ta) / (tb - ta), 0, 1) else 0
	local s0, s1 = pslot(k0), pslot(k1)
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
	if not inMatch() then
		-- back to the menu mid-replay: never fight its camera (it renders at Camera+10)
		stop(true)
		return
	end
	realT += dt
	local before = recT
	if holding then
		holdLeft -= dt
		if not exiting and holdLeft <= (if W.Enabled then W.In else 0) then
			requestExit()
			if not playing then
				return
			end
		end
	else
		recT = math.min(t1, recT + dt * speedAt(recT))
		if recT >= t1 then
			holding = true
			holdLeft = R.Hold
		end
	end
	-- failsafe: the wipe never covered
	if exiting and os.clock() - exitAt > W.In + W.Hold + 1 then
		stop(true)
		return
	end
	pose(recT - before)
	if not hitDone and tHit >= 0 and recT >= tHit then
		hitDone = true
		if before < tHit then
			punch += CAM.HitPunch
			shake += math.rad(CAM.HitShake)
			Crowd.flashBurst()
		end
	end
	if not dunkDone and recT >= tGoal then
		dunkDone = true
		if before < tGoal then
			dunk()
		end
	end
	if cardState == 0 and realT >= R.Card.Delay and not dunkDone then
		cardState = 1
		Overlay.showCard()
	elseif cardState == 1 and (dunkDone or realT >= R.Card.Delay + R.Card.Hold) then
		cardState = 2
		Overlay.hideCard()
	end
	updateCamera(dt)
	updateEffects()
end

-- first recorded sample at or after time t
local function sampleAt(t: number): number
	local k = firstK
	while k < lastK and pTimes[pslot(k)] < t do
		k += 1
	end
	return k
end

-- recorded ball velocity from sample k to k + 1
local function ballVelAt(ball: Track, k: number): Vector3
	if k < firstK or k >= lastK then
		return Vector3.zero
	end
	local sa, sb = pslot(k), pslot(k + 1)
	local dt = pTimes[sb] - pTimes[sa]
	if dt <= 1e-4 then
		return Vector3.zero
	end
	return (ball.Frames[sb].Position - ball.Frames[sa].Position) / dt
end

-- earliest recorded moment the ball is at the goal position (the replicated ball reaches it a touch
-- before or after the Goal event); falls back to the event time
local function findGoalTime(ball: Track?): number
	local fallback = math.min(goalTime, pTimes[pslot(lastK)])
	if not ball then
		return fallback
	end
	local near = Config.Ball.Radius * 0.8
	for k = firstK, lastK do
		local s = pslot(k)
		if pTimes[s] >= goalTime - 1.5 and (ball.Frames[s].Position - goalPos).Magnitude < near then
			return pTimes[s]
		end
	end
	return fallback
end

-- the scorer's last touch: the latest sample before the goal where the ball's velocity jumps with
-- the scorer (any duck for an own goal) in reach; else the scorer's closest approach
local function findLastTouch(ball: Track, scorer: Track?): (number, Track?)
	local LT = R.LastTouch
	local reach = Config.Ball.Radius + Config.Duck.Radius + Config.Ball.TouchRange + LT.Reach
	local kGoal = sampleAt(tGoal)
	local kMin = math.max(firstK + 1, sampleAt(math.max(t0, tGoal - LT.Window)))
	local fallbackT, fallbackTrack = -1, nil :: Track?
	local closeT, closeD = -1, math.huge
	for k = kGoal - 1, kMin, -1 do
		local s = pslot(k)
		local bp = ball.Frames[s].Position
		local scorerD = if scorer then (scorer.Frames[s].Position - bp).Magnitude else math.huge
		if scorerD < closeD then
			closeT, closeD = pTimes[s], scorerD
		end
		if (ballVelAt(ball, k) - ballVelAt(ball, k - 1)).Magnitude >= LT.Jump then
			if scorer then
				if scorerD <= reach then
					return pTimes[s], scorer
				end
			else
				local nearest: Track? = nil
				local nd = math.huge
				for _, t in moveTracks do
					if not t.IsBall then
						local d = (t.Frames[s].Position - bp).Magnitude
						if d < nd then
							nearest, nd = t, d
						end
					end
				end
				if nearest and nd <= reach and fallbackTrack == nil then
					fallbackT, fallbackTrack = pTimes[s], nearest
				end
			end
		end
	end
	if scorer and closeD <= reach * 1.3 then
		return closeT, scorer
	end
	return fallbackT, fallbackTrack
end

local function addShot(kind: number, at: number)
	table.insert(shotKinds, kind)
	table.insert(shotStarts, at)
end

-- crane over the build-up, chase at the shot, tracking the flight, goal side, down the funnel
local function planShots()
	local MIN = S.MinShot
	local funnelAt = math.max(t0, tGoal - S.Funnel.Lead)
	cutGoal = math.max(t0, math.min(funnelAt - MIN, tGoal - R.SlowMoSeconds - S.Goal.Lead))
	local chaser = hitTrack
	if chaser and tHit >= t0 and tHit < funnelAt - MIN * 0.5 then
		local chaseAt = math.max(t0, tHit - S.Chase.Lead)
		if chaseAt - t0 >= math.max(S.CraneMin, MIN) then
			addShot(CRANE, t0)
		else
			chaseAt = t0
		end
		addShot(CHASE, chaseAt)
		local chaseEnd = math.max(chaseAt + MIN, tHit + S.Chase.After)
		if cutGoal - chaseEnd >= S.Track.MinFlight then
			addShot(TRACK, chaseEnd)
		else
			-- a short flight: the chase runs on and the goal-side shot (if it still fits) follows it
			cutGoal = math.max(cutGoal, chaseEnd)
		end
	elseif cutGoal - t0 >= S.CraneMin + 2 * MIN then
		addShot(CRANE, t0)
		addShot(TRACK, t0 + (cutGoal - t0) * 0.5)
	elseif cutGoal - t0 >= MIN then
		addShot(CRANE, t0)
	end
	local n = #shotStarts
	if n == 0 or (cutGoal - shotStarts[n] >= MIN and funnelAt - cutGoal >= MIN) then
		addShot(GOAL, cutGoal)
	end
	n = #shotStarts
	if funnelAt - shotStarts[n] >= 0.25 then
		addShot(FUNNEL, funnelAt)
	else
		shotKinds[n] = FUNNEL
	end
	shotStarts[1] = t0
end

-- copy the last KeepSeconds of the frozen ring into a clip for this goal id
local function storeClip()
	local id = pendingClipId
	local info = pendingClipInfo
	pendingClipId, pendingClipInfo = nil, nil
	if not id or not info or written < 2 then
		return
	end
	local lastIdx = written - 1
	local firstIdx = math.max(0, written - N)
	local tEnd = times[slot(lastIdx)]
	local tStart = tEnd - R.KeepSeconds
	while firstIdx < lastIdx and times[slot(firstIdx)] < tStart do
		firstIdx += 1
	end
	local count = lastIdx - firstIdx + 1
	if count < 2 then
		return
	end
	local clipTimes = table.create(count, 0)
	for k = firstIdx, lastIdx do
		clipTimes[k - firstIdx + 1] = times[slot(k)]
	end
	local clipTracks = {}
	for _, t in tracks do
		if not t.Dead then
			local frames = table.create(count, CFrame.identity)
			for k = firstIdx, lastIdx do
				frames[k - firstIdx + 1] = t.Frames[slot(k)]
			end
			table.insert(clipTracks, { Model = t.Model, IsBall = t.IsBall, Frames = frames })
		end
	end
	local cel = if os.clock() - lastCelebrateAt < 8 then lastCelebrate else nil
	for i = #clips, 1, -1 do
		if clips[i].GoalId == id then
			table.remove(clips, i)
		end
	end
	table.insert(clips, {
		GoalId = id,
		Times = clipTimes,
		Tracks = clipTracks,
		GoalTime = info.Time,
		GoalPos = info.Pos,
		GoalSign = info.Sign,
		Info = info.Info,
		Celebrate = cel,
	})
	while #clips > R.KeepGoals do
		table.remove(clips, 1)
	end
end
onFrozen = storeClip

local function findClip(goalId: number): Clip?
	for _, c in clips do
		if c.GoalId == goalId then
			return c
		end
	end
	return nil
end

-- plays whatever source is set (pTimes / pTracks / firstK..lastK, goalTime, goalPos, goalSign,
-- goalInfo); false when there is too little to show
local function begin(): boolean
	local ball: Track? = nil
	for _, t in pTracks do
		if t.IsBall and not t.Dead then
			ball = t
		end
	end
	tGoal = findGoalTime(ball)
	local first, last = pTimes[pslot(firstK)], pTimes[pslot(lastK)]
	t1 = math.min(tGoal + afterGoal(), last)
	t0 = math.max(tGoal - R.Before, first)
	if ball then
		-- stop before a respawn jump (the ball put back at the centre)
		for k = sampleAt(tGoal), lastK - 1 do
			local a, b = ball.Frames[pslot(k)].Position, ball.Frames[pslot(k + 1)].Position
			if (b - a).Magnitude > R.TeleportJump then
				t1 = math.min(t1, pTimes[pslot(k)])
				break
			end
		end
	end
	if t1 - t0 < R.MinSeconds or not ball then
		return false
	end

	-- clones, then hide the live models, their name tags and team rings
	playing = true
	playToken += 1
	holding = false
	exiting = false
	dunkDone = false
	hitDone = false
	cardState = 0
	realT = 0
	recT = t0
	cursor = firstK
	local folder = Instance.new("Folder")
	folder.Name = "GoalReplay"
	folder.Parent = Workspace
	cloneFolder = folder
	local scorer: Track? = nil
	for _, t in pTracks do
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
				local dn = t.Model:GetAttribute("DisplayName")
				-- the server labels bot scorers "Name (bot)"
				if
					not t.IsBall
					and goalInfo.Scorer ~= ""
					and type(dn) == "string"
					and (
						dn == goalInfo.Scorer
						or (t.Model:GetAttribute("IsBot") == true and dn .. " (bot)" == goalInfo.Scorer)
					)
				then
					scorer = t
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
				for _, t in pTracks do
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

	-- the shot, the time budget (trim the full-speed start; drop the shot's slow motion if still
	-- too long), then the shots
	local theBall = ball :: Track
	tHit, hitTrack = findLastTouch(theBall, scorer)
	useHitDip = tHit >= 0
	local budget = Config.Match.ReplayTime - R.EndSlack - R.Hold
	if clipMode then
		local Res = (Config :: any).Results
		local potg = if type(Res) == "table" and type(Res.PotgMax) == "number" then Res.PotgMax else R.PotgMaxDefault
		budget = potg - R.Hold
	end
	local function trimTo(keep: number)
		local excess = wallTime(t0, t1) - budget
		if excess > 0 then
			t0 = math.min(t0 + excess, math.max(t0, keep))
		end
	end
	local keepDunk = tGoal - R.SlowMoSeconds - R.SlowMoRamp - S.Goal.Lead - 0.3
	if useHitDip then
		trimTo(tHit - S.Chase.Lead)
		if wallTime(t0, t1) > budget then
			useHitDip = false
			trimTo(keepDunk)
		end
	else
		trimTo(keepDunk)
	end
	recT = t0
	planShots()
	shotI = 1
	shownI = 0
	shot = 0
	punch, shake, roll = 0, 0, 0
	shakeT = 0
	for i = 1, #phases do
		phases[i] = math.random() * math.pi * 2
	end

	-- start pose
	while cursor < lastK and pTimes[pslot(cursor + 1)] <= recT do
		cursor += 1
	end
	local s = pslot(cursor)
	for _, t in moveTracks do
		t.LastY = t.Frames[s].Position.Y
	end
	ballPos = theBall.Frames[s].Position
	lastBallPos = ballPos
	ballVel = Vector3.zero
	chaseDir = unitOr(flat(goalPos - ballPos), Vector3.new(goalSign, 0, 0))
	-- the goal camera sits on the side away from where the ball comes in, so it looks across at it
	local mouth = Geo.goalTarget(goalSign)
	local kGoal = sampleAt(cutGoal)
	goalSide = if theBall.Frames[pslot(kGoal)].Position.Z > mouth.Z then -1 else 1

	-- colour grade and depth of field, made here and destroyed in restore()
	local G = R.Grade
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "ReplayGrade"
	cc.TintColor = G.Tint
	cc.Saturation = 0
	cc.Contrast = 0
	cc.Parent = Lighting
	grade = cc
	if dofAllowed() then
		local d = Instance.new("DepthOfFieldEffect")
		d.Name = "ReplayDof"
		d.NearIntensity = 0
		d.FarIntensity = R.Dof.FarIntensity
		d.InFocusRadius = R.Dof.InFocusRadius
		d.FocusDistance = 40
		d.Parent = Lighting
		dof = d
	end

	skipVoted = false
	CameraRig.suspend()
	if clipMode then
		Hud.setClip(true)
	else
		Hud.showReplay(Replay.skip)
	end
	Overlay.show(goalInfo)
	Crowd.flashStart()
	pose(0)
	updateCamera(0)
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, render)
	return true
end

local function showAutoSkip()
	Overlay.showPill(R.AutoSkipPill.Text, R.AutoSkipPill.Hold)
	skipRemote:FireServer()
end

-- the goal replay, at the cut (live ring buffer)
local function start()
	if playing or not R.Enabled or Config.Match.ReplayTime <= 0 or not inMatch() then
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
	if pendingClipId then
		storeClip()
	end
	if Players.LocalPlayer:GetAttribute("AutoSkipReplay") == true then
		showAutoSkip()
		return
	end
	clipMode = false
	clipDone = nil
	clipCelebrate = nil
	pTimes, pRing, pTracks = times, true, tracks
	firstK = math.max(0, written - N)
	lastK = written - 1
	if not begin() then
		frozen = false
		freezeAt = nil
		skipRemote:FireServer()
	end
end

-- True when this client kept the recording of that goal.
function Replay.hasClip(goalId: number): boolean
	return findClip(goalId) ~= nil
end

-- Play of the Game: plays the kept clip of goal `goalId` with the replay cameras. Returns false
-- (and never calls onDone) when there is no such clip or nothing can play; otherwise onDone is
-- called exactly once when it ends (finished, skipped with Replay.skip, state change, menu).
function Replay.playClip(goalId: number, onDone: () -> ()): boolean
	if playing or not inMatch() or type(goalId) ~= "number" then
		return false
	end
	local clip = findClip(goalId)
	if not clip then
		return false
	end
	local list: { Track } = {}
	for _, ct in clip.Tracks do
		local model = ct.Model
		local root = model:FindFirstChild("Root")
		if model:IsDescendantOf(Workspace) and root and root:IsA("BasePart") then
			table.insert(list, {
				Model = model,
				Root = root,
				IsBall = ct.IsBall,
				Frames = ct.Frames,
				Dead = false,
				Clone = nil,
				CloneRoot = nil,
				LastY = 0,
				Pose = CFrame.identity,
			})
		end
	end
	goalToken += 1 -- drop a pending goal cut
	clipMode = true
	clipDone = onDone
	clipCelebrate = clip.Celebrate
	pTimes, pRing, pTracks = clip.Times, false, list
	firstK, lastK = 0, #clip.Times - 1
	goalTime, goalPos, goalSign = clip.GoalTime, clip.GoalPos, clip.GoalSign
	local info = clip.Info
	goalInfo = { Team = info.Team, Scorer = info.Scorer, Assist = info.Assist, Speed = info.Speed, Badge = R.PotgBadge }
	if not begin() then
		clipMode = false
		clipDone = nil
		pTimes, pRing, pTracks = times, true, tracks
		return false
	end
	return true
end

local function onGoal(team: string, scorer: string, assist: string, speed: number, pos: Vector3, goalId: unknown)
	if Players.LocalPlayer:GetAttribute("InMatch") == false then
		return -- in the home menu: its camera owns the screen
	end
	stop(false)
	goalToken += 1
	local token = goalToken
	goalInfo = {
		Team = tostring(team),
		Scorer = tostring(scorer),
		Assist = if type(assist) == "string" then assist else "",
		Speed = if type(speed) == "number" then speed else 0,
	}
	goalPos = if typeof(pos) == "Vector3" then pos else Vector3.zero
	goalSign = if goalPos.X < 0 then -1 else 1
	goalTime = os.clock()
	freezeAt = goalTime + afterGoal()
	-- keep this goal's recording for Play of the Game once it freezes
	pendingClipId = if type(goalId) == "number" then goalId else nil
	pendingClipInfo = { Pos = goalPos, Sign = goalSign, Time = goalTime, Info = table.clone(goalInfo) }
	Overlay.setWord(W.Word)
	if GoalCutscene.isPending() then
		-- the scorer's celebration plays first (GoalCutscene); the replay starts on the server's
		-- Replay phase, under the wipe out of the celebration
		awaitToken = token
		return
	end
	if Players.LocalPlayer:GetAttribute("AutoSkipReplay") == true then
		-- no wipe, no replay: the pill shows at the cut (start)
		task.delay(Config.Match.GoalCelebration, function()
			if token == goalToken then
				start()
			end
		end)
		return
	end
	local celebration = Config.Match.GoalCelebration
	if W.Enabled and R.Enabled and Config.Match.ReplayTime > 0 then
		-- the wipe covers the screen GoalCelebration after the event: the cut into the replay
		task.delay(math.max(0, celebration - W.In), function()
			if token == goalToken then
				Overlay.wipe(function()
					if token == goalToken then
						start()
					end
				end)
			end
		end)
	else
		-- the Hud's white flash peaks GoalCelebration after the event: that is the cut
		task.delay(celebration, function()
			if token == goalToken then
				start()
			end
		end)
	end
end

function Replay.start()
	skipRemote = Net.get(Net.ToServer.SkipReplay)
	Overlay.start()
	RunService.Heartbeat:Connect(onHeartbeat)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(onGoal)

	-- the scorer's dunk explosion, kept with the clip for Play of the Game
	Net.get(Net.ToClient.Celebrate).OnClientEvent:Connect(function(id: unknown, mouth: unknown, outward: unknown)
		if type(id) ~= "string" or typeof(mouth) ~= "Vector3" or typeof(outward) ~= "Vector3" then
			return
		end
		lastCelebrate = { id, mouth, outward }
		lastCelebrateAt = os.clock()
		local newest = clips[#clips]
		if newest and not newest.Celebrate and os.clock() - newest.GoalTime < 8 then
			newest.Celebrate = lastCelebrate
		end
	end)

	local match = ReplicatedStorage:WaitForChild("Match")
	local lastState: unknown = match:GetAttribute("State")
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		local prevState = lastState
		lastState = st
		-- a new match: last match's clips go
		if st == "Countdown" and (prevState == "Results" or prevState == "Waiting" or prevState == "Searching" or prevState == nil) then
			table.clear(clips)
		end
		if st == "Replay" and awaitToken == goalToken and not playing then
			-- after the celebration: wipe out of it and into the replay
			awaitToken = -1
			local token = goalToken
			Overlay.setWord(W.Word)
			local function go()
				GoalCutscene.stop()
				if token == goalToken then
					start()
				end
			end
			if W.Enabled and R.Enabled and Config.Match.ReplayTime > 0 then
				Overlay.wipe(go)
			else
				go()
			end
			return
		end
		if st ~= "Goal" and st ~= "Replay" then
			Overlay.hidePill()
			if pendingClipId then
				storeClip() -- moved on before the freeze: keep what was recorded
			end
			-- the server moved on (kickoff, results): cut out now (under a quick wipe) and record again
			goalToken += 1
			local was = playing
			stop(false)
			if was and W.Enabled then
				Overlay.reveal()
			end
			if frozen or freezeAt then
				frozen = false
				freezeAt = nil
				sampleClock = os.clock()
				prune()
			end
		end
	end)

	-- leaving the match (home menu) ends the replay and drops a pending one
	Players.LocalPlayer:GetAttributeChangedSignal("InMatch"):Connect(function()
		if not inMatch() then
			goalToken += 1
			stop(true)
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
		elseif
			k == Enum.KeyCode.ButtonA
			-- touch: a tap anywhere skips (the pill is a button too); a short grace so a thumb that
			-- was already moving at the goal doesn't skip it by accident
			or (io.UserInputType == Enum.UserInputType.Touch and not processed and realT >= Config.Hud.ReplayTapGrace)
		then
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
