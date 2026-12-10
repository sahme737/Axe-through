--!strict
-- Trailer capture director, Studio only (docs/PLAN_TRAILER.md). Does nothing in a live game.
-- Shift+T asks the server for trailer mode: the player watches the bots' 3v3 as a spectator and this
-- controller runs a cinematic camera that cuts between shots (Config.Trailer.Shots). The goal
-- celebration and the replay keep their own cameras: the director steps aside while they play.
-- Keys while on: 1-9 force a shot, 0 auto director, H HUD mode, C forced celebration, P hold shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local Replay = require(script.Parent:WaitForChild("Replay"))
local GoalCutscene = require(script.Parent:WaitForChild("GoalCutscene"))

local T = Config.Trailer
local S = T.Shots
local A = Config.Arena
local UP = Vector3.yAxis
local RENDER_NAME = "DuckTrailer"

local SHOTS = { "Chase", "Skim", "Tele", "Crane", "Under", "Goal", "Crowd", "Dome", "Hero" }
local HUD_MODES = { "Auto", "On", "Off" }
local CELEBRATIONS = { "Off", "Cycle" }
for _, id in T.Celebrations do
	table.insert(CELEBRATIONS, id)
end
local NUMBER_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
}

local Trailer = {}

local player = Players.LocalPlayer
local remote: RemoteEvent? = nil
local rng = Random.new()

local forced: string? = nil -- a shot picked with 1-9; nil = auto director
local hold = false
local hudMode = 1
local celebIndex = 1

local shot = "Crane"
local shotStart = 0
local shotEnd = 0
local subject: Model? = nil
local seed = 0 -- per-shot random (angles, sides)
local fixedPos: Vector3? = nil -- a shot's camera spot picked at the cut (Tele)
local camPos: Vector3? = nil
local lookPos: Vector3? = nil
local fov = 70
local stepped = false -- false while Replay/GoalCutscene own the camera: snap on return

local ballLast: Vector3? = nil
local ballVel = Vector3.zero

local hiddenGuis: { [ScreenGui]: boolean } = {}
local label: TextLabel? = nil
local labelUntil = 0

local function isOn(): boolean
	return player:GetAttribute("Trailer") == true and player:GetAttribute("InMatch") == true
end

local function matchState(): string
	local m = ReplicatedStorage:FindFirstChild("Match")
	local s = m and m:GetAttribute("State")
	return if type(s) == "string" then s else ""
end

local function ballPos(): Vector3
	local arena = Workspace:FindFirstChild("Arena")
	local ball = arena and arena:FindFirstChild("Ball")
	local root = ball and ball:FindFirstChild("Root")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return A.Origin
end

local function rootOf(m: Model?): BasePart?
	if not m or not m.Parent then
		return nil
	end
	local r = m:FindFirstChild("Root")
	return if r and r:IsA("BasePart") then r else nil
end

local function ducks(): { Model }
	local list = {}
	local arena = Workspace:FindFirstChild("Arena")
	local folder = arena and arena:FindFirstChild("Ducks")
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and rootOf(m) then
				table.insert(list, m)
			end
		end
	end
	return list
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else fallback
end

local function nearestDuck(to: Vector3): Model?
	local best: Model?, bestD = nil, math.huge
	for _, m in ducks() do
		local r = rootOf(m) :: BasePart
		local d = (r.Position - to).Magnitude
		if d < bestD then
			best, bestD = m, d
		end
	end
	return best
end

local function findDuck(pred: (Model, BasePart) -> boolean): Model?
	for _, m in ducks() do
		local r = rootOf(m) :: BasePart
		if pred(m, r) then
			return m
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Label (only for a moment after a key press, so it stays out of the footage)
----------------------------------------------------------------------------------------------------

local function showLabel()
	if not label then
		local gui = Instance.new("ScreenGui")
		gui.Name = "TrailerLabel"
		gui.DisplayOrder = 100
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromOffset(520, 30)
		l.Position = UDim2.fromOffset(12, 60)
		l.BackgroundColor3 = Color3.new(0, 0, 0)
		l.BackgroundTransparency = 0.4
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Font = Enum.Font.GothamBold
		l.TextSize = 16
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = gui
		gui.Parent = player:WaitForChild("PlayerGui")
		label = l
	end
	local l = label :: TextLabel
	l.Text = string.format(
		"  TRAILER %s | shot %s%s | HUD %s | celebration %s",
		if isOn() then "ON" else "OFF",
		shot,
		if forced then " (forced)" elseif hold then " (held)" else " (auto)",
		HUD_MODES[hudMode],
		CELEBRATIONS[celebIndex]
	)
	l.Visible = true
	labelUntil = os.clock() + T.LabelTime
end

----------------------------------------------------------------------------------------------------
-- HUD hiding: Auto hides every ScreenGui while the ball is in play, shows them for the goal banner,
-- the replay and results. Guis we disabled are re-enabled when shown again.
----------------------------------------------------------------------------------------------------

local coreHidden = false

local function setCore(hidden: boolean)
	if coreHidden == hidden then
		return
	end
	coreHidden = hidden
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", not hidden)
	end)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not hidden)
	end)
end

local function hideList(pg: PlayerGui, names: { string }, wanted: { [ScreenGui]: boolean })
	for _, name in names do
		local g = pg:FindFirstChild(name)
		if g and g:IsA("ScreenGui") then
			wanted[g] = true
			if g.Enabled then
				hiddenGuis[g] = true
				g.Enabled = false
			end
		end
	end
end

local function applyHud()
	local mode = HUD_MODES[hudMode]
	local st = matchState()
	local on = isOn()
	local hidePlay = on and (mode == "Off" or (mode == "Auto" and (st == "Playing" or st == "Countdown" or st == "Waiting")))
	local hideAlways = on and mode ~= "On"
	setCore(hideAlways)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local wanted: { [ScreenGui]: boolean } = {}
	if pg then
		if hidePlay then
			hideList(pg, T.HideGuis, wanted)
		end
		if hideAlways then
			hideList(pg, T.AlwaysHideGuis, wanted)
		end
	end
	-- give back what we hid and no longer want hidden
	for g in hiddenGuis do
		if not wanted[g] then
			hiddenGuis[g] = nil
			if g.Parent then
				g.Enabled = true
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Shots: each returns (camera position, look-at point, field of view) for this frame
----------------------------------------------------------------------------------------------------

local function pickSubject(name: string, ball: Vector3): Model?
	if name == "Under" then
		return findDuck(function(_m, r)
			return r.Position.Y < Geo.WaterY - 2
		end) or nearestDuck(ball)
	elseif name == "Chase" then
		return findDuck(function(m, _r)
			return m:GetAttribute("Boosting") == true
		end) or nearestDuck(ball)
	end
	return nearestDuck(ball)
end

local function cut(name: string, now: number)
	local ball = ballPos()
	shot = name
	shotStart = now
	local range = T.ShotTime
	shotEnd = now + (if name == "Dome" then S.Dome.Time else rng:NextNumber(range.Min, range.Max))
	subject = pickSubject(name, ball)
	seed = rng:NextNumber()
	fixedPos = nil
	if name == "Tele" then
		-- high in the stands across the pool from the ball
		local side = if ball.Z > 0 then -1 else 1
		fixedPos = Vector3.new(math.clamp(ball.X * 0.5, -A.HalfLength * 0.5, A.HalfLength * 0.5), S.Tele.Height, side * (A.HalfWidth + S.Tele.Out))
	end
	camPos, lookPos = nil, nil -- hard cut: snap
end

-- auto director: what to show next (and whether to break into the current shot)
local function choose(): string
	local st = matchState()
	if st == "Countdown" or st == "Waiting" then
		return if rng:NextNumber() < 0.5 then "Dome" else "Crane"
	end
	if st == "Goal" then
		return "Goal"
	end
	local ball = ballPos()
	local towardGoal = math.abs(ball.X) > A.HalfLength - 50 and ballVel.X * ball.X > 0
	if towardGoal then
		return "Goal"
	end
	if ball.Y > Geo.WaterY + 18 then
		return "Tele"
	end
	if
		shot ~= "Under"
		and findDuck(function(_m, r)
			return r.Position.Y < Geo.WaterY - 3
		end)
	then
		return "Under"
	end
	local pool = { "Chase", "Chase", "Skim", "Tele", "Crane", "Under", "Crowd", "Hero" }
	local pick = pool[rng:NextInteger(1, #pool)]
	if pick == shot then
		pick = if shot == "Chase" then "Skim" else "Chase"
	end
	return pick
end

local function shotFrame(now: number): (Vector3, Vector3, number)
	local ball = ballPos()
	local t = now - shotStart
	local o = A.Origin
	local r = rootOf(subject)
	if not r and (shot == "Chase" or shot == "Under" or shot == "Hero") then
		subject = nearestDuck(ball)
		r = rootOf(subject)
	end
	local duck = if r then r.Position else ball
	if shot == "Chase" then
		local c = S.Chase
		local dir = unitOr(flat(ball - duck), Vector3.xAxis)
		return duck - dir * c.Back + UP * c.Up, duck:Lerp(ball, 0.35) + UP * 2, c.Fov
	elseif shot == "Skim" then
		local c = S.Skim
		local along = unitOr(flat(ballVel), Vector3.xAxis)
		local side = along:Cross(UP) * (if seed < 0.5 then 1 else -1)
		local p = ball + side * c.Side
		return Vector3.new(p.X, Geo.WaterY + c.Up, p.Z), ball, c.Fov
	elseif shot == "Tele" then
		return fixedPos or (o + Vector3.new(0, S.Tele.Height, A.HalfWidth + 30)), ball, S.Tele.Fov
	elseif shot == "Crane" then
		local c = S.Crane
		local a = seed * math.pi * 2 + t * c.Spin
		local k = math.clamp(t / math.max(shotEnd - shotStart, 0.1), 0, 1)
		local y = c.Height.Min + (c.Height.Max - c.Height.Min) * k
		return o + Vector3.new(math.cos(a) * c.RadiusX, y, math.sin(a) * c.RadiusZ), ball:Lerp(o, 0.5), c.Fov
	elseif shot == "Under" then
		local c = S.Under
		local dir = unitOr(flat(ball - duck), Vector3.xAxis)
		local p = duck - dir * c.Back
		local y = math.max(Geo.WaterY - c.Depth, Geo.FloorY + 2)
		return Vector3.new(p.X, y, p.Z), duck + UP, c.Fov
	elseif shot == "Goal" then
		local c = S.Goal
		local sign = if ball.X >= 0 then 1 else -1
		local gf = Geo.goalFrame(sign)
		local mouth = gf.Position
		local swallowed = math.abs(ball.X) > math.abs(mouth.X) - 4 or matchState() == "Goal"
		if swallowed then
			-- the ball is in (or going into) the funnel: watch the mouth from out over the pool
			local out = unitOr(flat(-gf.LookVector), Vector3.new(-sign, 0, 0))
			local p = mouth + out * (c.Behind + 14)
			return Vector3.new(p.X, Geo.WaterY + c.Up + 4, p.Z), mouth, c.Fov
		end
		if seed < c.InsideChance then
			return mouth + gf.LookVector * c.Inside, ball, c.Fov
		end
		local away = unitOr(flat(ball - mouth), Vector3.new(-sign, 0, 0))
		local p = ball + away * c.Behind
		return Vector3.new(p.X, math.max(ball.Y, Geo.WaterY) + c.Up, p.Z), mouth:Lerp(ball, 0.35), c.Fov
	elseif shot == "Crowd" then
		local c = S.Crowd
		local e = Geo.outline(seed + t * c.Pan * 0.1)
		local ahead = Geo.outline(seed + t * c.Pan * 0.1 + 0.03)
		return Geo.at(e, -c.Inset, Geo.WaterY + c.Up), Geo.at(ahead, Geo.WallOffset + 40, Geo.WallTopY + 30), c.Fov
	elseif shot == "Dome" then
		local c = S.Dome
		local k = math.clamp(t / c.Time, 0, 1)
		k = k * k * (3 - 2 * k)
		return c.From:Lerp(c.To, k), ball:Lerp(o, 0.4), c.Fov
	else -- Hero
		local c = S.Hero
		local a = seed * math.pi * 2 + t * c.Spin
		return duck + Vector3.new(math.cos(a) * c.Radius, c.Up, math.sin(a) * c.Radius), duck + UP, c.Fov
	end
end

local function lagFor(name: string): number
	local c = (S :: any)[name]
	return if c and type(c.Lag) == "number" then c.Lag else 8
end

local function render(dt: number)
	if label and os.clock() > labelUntil then
		label.Visible = false
	end
	-- track the ball's velocity ourselves (its replicated velocity is unreliable)
	local ball = ballPos()
	if ballLast and dt > 0 then
		ballVel = ballVel:Lerp((ball - ballLast) / dt, math.clamp(dt * 6, 0, 1))
	end
	ballLast = ball
	applyHud()
	if not isOn() then
		return
	end
	if Replay.isPlaying() or GoalCutscene.isPlaying() then
		stepped = false
		return
	end
	local now = os.clock()
	if not stepped then
		stepped = true
		cut(forced or choose(), now)
	end
	if forced then
		if shot ~= forced then
			cut(forced, now)
		end
	elseif not hold then
		local nextShot = if now >= shotEnd then choose() else nil
		-- don't miss a goal: break into a shot for the goal cam once it has run a moment
		if not nextShot and shot ~= "Goal" and now - shotStart > 1.2 and choose() == "Goal" then
			nextShot = "Goal"
		end
		if nextShot then
			cut(nextShot, now)
		end
	end
	local pos, look, f = shotFrame(now)
	if camPos and lookPos then
		local k = math.clamp(dt * lagFor(shot), 0, 1)
		camPos = (camPos :: Vector3):Lerp(pos, k)
		lookPos = (lookPos :: Vector3):Lerp(look, k)
		fov += (f - fov) * k
	else
		camPos, lookPos, fov = pos, look, f
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		local p, l = camPos :: Vector3, lookPos :: Vector3
		if (l - p).Magnitude > 0.05 then
			cam.CFrame = CFrame.lookAt(p, l)
		end
		cam.FieldOfView = fov
	end
end

local function onInput(input: InputObject, processed: boolean)
	if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local key = input.KeyCode
	local shift = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
	if key == T.ToggleKey and shift then
		if remote then
			remote:FireServer("Mode", not isOn())
		end
		stepped = false
		showLabel()
		return
	end
	if not isOn() then
		return
	end
	if NUMBER_KEYS[key] then
		forced = SHOTS[NUMBER_KEYS[key]]
	elseif key == Enum.KeyCode.Zero then
		forced = nil
		hold = false
		shotEnd = 0
	elseif key == T.HudKey then
		hudMode = hudMode % #HUD_MODES + 1
	elseif key == T.CelebrationKey then
		celebIndex = celebIndex % #CELEBRATIONS + 1
		if remote then
			remote:FireServer("Celebration", CELEBRATIONS[celebIndex])
		end
	elseif key == T.HoldKey then
		hold = not hold
	else
		return
	end
	showLabel()
end

function Trailer.start()
	if not RunService:IsStudio() or not T.Enabled then
		return
	end
	task.spawn(function()
		remote = Net.get(Net.ToServer.Trailer)
	end)
	UserInputService.InputBegan:Connect(onInput)
	local function onModeChanged()
		stepped = false
		if not isOn() then
			applyHud() -- give every gui back; the other cameras take over again on their own
		end
	end
	player:GetAttributeChangedSignal("Trailer"):Connect(function()
		onModeChanged()
		showLabel()
	end)
	player:GetAttributeChangedSignal("InMatch"):Connect(onModeChanged)
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 50, render) -- after every other camera
end

return Trailer
