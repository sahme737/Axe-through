--!strict
-- Shot juice and game feel on the client (numbers in Config.Juice):
-- * camera shake on hard ball hits near our duck, hard bumps into other ducks, and goals
-- * an "impact punch": the field of view snaps in a few degrees and eases back on big hits
-- * a sparkle burst where the ball was hit (bigger and pink for a SCREAMER), a small "BONK!" on big
--   bumps (ComicWords)
-- * Quack Bonk visuals (Bonked remote, Config.BonkFx): a big BONK! word, a yellow sparkle burst,
--   the Bonk and BonkSpin sounds, a shake when close, and a faint shimmer on the victim while its
--   BonkImmune attribute is set (pooled emitters, Medium and High). Spiral eyes and stars are in
--   Expressions.
-- * callouts under the score pill for our own tricks (from the server's Trick event) and near misses
-- The shake runs after CameraRig each frame and does nothing while the goal replay owns the camera.
-- Everything here is visual: the server decides tricks, points and near misses (Services/Feel).
-- On the home screen (InMatch false) nothing runs and the callout gui is hidden, like Replay.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local BallFx = require(script.Parent:WaitForChild("BallFx"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))
local Crowd = require(script.Parent:WaitForChild("Crowd"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Social = require(script.Parent:WaitForChild("Social"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local ComicWords = require(script.Parent:WaitForChild("ComicWords"))

local J = Config.Juice
local SH = J.Shake
local player = Players.LocalPlayer

local Juice = {}

type Shake = { Amount: number, Duration: number, Start: number }
local shakes: { Shake } = {}
local punchStart = -math.huge
local punchAmount = 0
local seed = math.random() * 100
local match: Configuration

-- also true on the home screen (the menu suspends CameraRig too), so nothing below runs there
local function replaying(): boolean
	return match:GetAttribute("State") == "Replay" or CameraRig.isSuspended() or Quality.inMenu()
end

function Juice.shake(amount: number, duration: number)
	if amount <= 0 or duration <= 0 then
		return
	end
	if #shakes >= 8 then
		table.remove(shakes, 1)
	end
	table.insert(shakes, { Amount = amount, Duration = duration, Start = os.clock() })
end

function Juice.punch(fov: number)
	punchStart = os.clock()
	punchAmount = fov
end

local function onRender()
	if #shakes == 0 and os.clock() - punchStart > J.Punch.Time then
		return
	end
	if replaying() then
		table.clear(shakes)
		punchStart = -math.huge
		return
	end
	local now = os.clock()
	local total = 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local t = (now - s.Start) / s.Duration
		if t >= 1 then
			table.remove(shakes, i)
		else
			total += s.Amount * (1 - t) * (1 - t)
		end
	end
	local cam = Workspace.CurrentCamera
	if total > 0 then
		total = math.min(total, SH.MaxOffset)
		local f = now * SH.Frequency
		local ox = math.noise(f, seed, 0) * 2 * total
		local oy = math.noise(seed, f, 0) * 2 * total
		local roll = math.noise(f, 0, seed) * 2 * math.rad(SH.MaxRoll) * (total / SH.MaxOffset)
		cam.CFrame = cam.CFrame * CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, roll)
	end
	local pt = (now - punchStart) / J.Punch.Time
	-- only while CameraRig rewrites the FOV every frame (it does when we have a duck)
	if pt >= 0 and pt < 1 and DuckControl.Root then
		-- snaps in at once, eases back out
		cam.FieldOfView = cam.FieldOfView - punchAmount * (1 - pt) * (1 - pt)
	end
end

----------------------------------------------------------------------------------------------------
-- World effects (under Workspace.LocalFx, which the replay takes out of the world while it plays)
----------------------------------------------------------------------------------------------------

local fxFolder: Instance? = nil
local burstPart: Part? = nil
local burst: ParticleEmitter? = nil

local function fx(): Instance
	local f = fxFolder
	if f and f.Parent then
		return f
	end
	local found = Workspace:FindFirstChild("LocalFx") or Workspace
	fxFolder = found
	return found
end

local function holder(name: string, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	return p
end

local function impactBurst(pos: Vector3, count: number, screamer: boolean)
	local e = burst
	local p = burstPart
	if not e or not p or not p.Parent then
		p = holder("ImpactBurst", pos)
		local em = Instance.new("ParticleEmitter")
		em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		em.Rate = 0
		em.Lifetime = NumberRange.new(0.25, 0.45)
		em.Speed = NumberRange.new(28, 45)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Drag = 6
		em.LightEmission = 0.8
		em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
		em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		em.Parent = p
		p.Parent = fx()
		burstPart, burst = p, em
		e = em
	end
	if not e or not p then
		return
	end
	p.CFrame = CFrame.new(pos)
	local color = if screamer then J.TrailColors[1].Color else Color3.new(1, 1, 0.85)
	e.Color = ColorSequence.new(color)
	e:Emit(count)
end

-- a white shock ring that pops out from the contact point, facing the camera
local function impactRing(pos: Vector3, studs: number, color: Color3)
	local p = holder("ImpactRing", pos)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(studs * 0.25, studs * 0.25)
	bb.LightInfluence = 0
	bb.MaxDistance = 260
	bb.Parent = p
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = ring
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = 5
	st.Transparency = 0.1
	st.Parent = ring
	p.Parent = fx()
	local info = TweenInfo.new(J.HitRingTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(bb, info, { Size = UDim2.fromScale(studs, studs) }):Play()
	TweenService:Create(st, info, { Transparency = 1, Thickness = 1 }):Play()
	task.delay(J.HitRingTime + 0.05, function()
		p:Destroy()
	end)
end

-- the ball flashes white for a moment (one Highlight, reused)
local flash: Highlight? = nil
local flashToken = 0
local function ballFlash(strength: number)
	if not Quality.get().HitFlash then
		return -- a Highlight pass the Low tier skips (Config.Quality)
	end
	local arena = Workspace:FindFirstChild("Arena")
	local ball = arena and arena:FindFirstChild("Ball")
	if not ball then
		return
	end
	local h = flash
	if not h or h.Parent ~= ball then
		if h then
			h:Destroy()
		end
		h = Instance.new("Highlight")
		h.FillColor = Color3.new(1, 1, 1)
		h.OutlineTransparency = 1
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = ball
		flash = h
	end
	if not h then
		return
	end
	local hl: Highlight = h
	flashToken += 1
	local token = flashToken
	hl.Enabled = true
	hl.FillTransparency = 1 - strength
	local tween = TweenService:Create(hl, TweenInfo.new(J.HitFlashTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FillTransparency = 1 })
	tween.Completed:Connect(function()
		-- off between flashes (no highlight pass, nothing for the replay to copy)
		if token == flashToken and hl.Parent then
			hl.Enabled = false
		end
	end)
	tween:Play()
end

-- the duck nearest the hit point (the one that hit it)
local function hitter(pos: Vector3): Model?
	local arena = Workspace:FindFirstChild("Arena")
	local folder = arena and arena:FindFirstChild("Ducks")
	if not folder then
		return nil
	end
	local best: Model? = nil
	local bestD = J.HitDuckRange
	for _, m in folder:GetChildren() do
		local root = m:FindFirstChild("Root")
		if m:IsA("Model") and root and root:IsA("BasePart") then
			local d = (root.Position - pos).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

type HitTier = { Power: number, Ring: number, Sparks: number, Flash: number, Recoil: number }
local function hitTier(power: number, speed: number): (HitTier?, number)
	if speed >= J.ScreamerSpeed then
		return J.HitScreamer, 0
	end
	for i, tier in J.Hit do
		if power >= tier.Power then
			return tier, i
		end
	end
	return nil, math.huge
end

-- last ring/flash/recoil per hitting duck: { time, rank } (rank 0 = screamer, 1 = hard, ...)
local lastHitFx: { [Model]: { Time: number, Rank: number } } = setmetatable({}, { __mode = "k" }) :: any
local unknownHitter = Instance.new("Model") -- throttle key for hits with no known duck

----------------------------------------------------------------------------------------------------
-- Bumps: our duck against other ducks (their velocities replicate to us)
----------------------------------------------------------------------------------------------------

local lastBump: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local duckFolder: Instance? = nil

local function checkBumps()
	local me = DuckControl.Root
	if not me or replaying() then
		return
	end
	local folder = duckFolder
	if not folder or not folder.Parent then
		local arena = Workspace:FindFirstChild("Arena")
		folder = arena and arena:FindFirstChild("Ducks")
		duckFolder = folder
	end
	if not folder then
		return
	end
	local myPos = me.Position
	local myVel = me.AssemblyLinearVelocity
	local reach = Config.Duck.Radius * 2 + 0.8
	local now = os.clock()
	for _, model in folder:GetChildren() do
		if model ~= DuckControl.Duck and model:IsA("Model") then
			local root = model:FindFirstChild("Root")
			if root and root:IsA("BasePart") then
				local offset = root.Position - myPos
				local d = offset.Magnitude
				if d < reach and d > 1e-3 then
					local n = offset / d
					local closing = (myVel - root.AssemblyLinearVelocity):Dot(n)
					if closing >= SH.BumpMinSpeed and now - (lastBump[model] or -math.huge) >= SH.BumpCooldown then
						lastBump[model] = now
						local k = math.clamp((closing - SH.BumpMinSpeed) / (SH.BumpFullSpeed - SH.BumpMinSpeed), 0.25, 1)
						Juice.shake(SH.BumpAmount * k, SH.BumpDuration)
						if closing >= SH.BumpBonkSpeed then
							ComicWords.pop("Bump", myPos + offset * 0.5 + Vector3.new(0, 2.5, 0))
							Audio.play("Bonk")
						end
					end
				end
			end
		end
	end
end


----------------------------------------------------------------------------------------------------
-- Quack Bonk (the server validates; everyone sees it)
----------------------------------------------------------------------------------------------------

type Shimmer = { Att: Attachment, Emitter: ParticleEmitter, Busy: boolean }
local shimmers: { Shimmer } = {}

local function shimmerFor(victim: Model, root: BasePart)
	if Quality.level() <= 1 then
		return
	end
	local B = Config.BonkFx
	if #shimmers == 0 then
		for _ = 1, B.ShimmerPool do
			local att = Instance.new("Attachment")
			att.Name = "BonkShimmer"
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(B.ShimmerColor)
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Rate = 0
			e.Lifetime = NumberRange.new(0.5, 0.9)
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 0) })
			e.Transparency = NumberSequence.new(0.3)
			e.Shape = Enum.ParticleEmitterShape.Sphere
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			e.Parent = att
			table.insert(shimmers, { Att = att, Emitter = e, Busy = false })
		end
	end
	local s: Shimmer? = nil
	for _, x in shimmers do
		if not x.Busy then
			s = x
			break
		end
	end
	if not s then
		return
	end
	local sh = s :: Shimmer
	sh.Busy = true
	sh.Att.Parent = root
	sh.Emitter.Rate = B.ShimmerRate
	task.spawn(function()
		local bonk = (Config :: any).Bonk
		local fallback = if type(bonk) == "table" and type(bonk.VictimImmune) == "number" then bonk.VictimImmune else B.ShimmerFallback
		local untilT = os.clock() + fallback
		task.wait(0.3)
		while victim.Parent and root.Parent do
			local flag = victim:GetAttribute("BonkImmune")
			if flag == false or (flag == nil and os.clock() >= untilT) then
				break
			end
			task.wait(0.25)
		end
		sh.Emitter.Rate = 0
		sh.Att.Parent = nil
		sh.Busy = false
	end)
end

local function onBonked(victim: unknown, attacker: unknown)
	if typeof(victim) ~= "Instance" or not victim:IsA("Model") or Quality.inMenu() then
		return
	end
	local root = victim:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return
	end
	local B = Config.BonkFx
	local pos = root.Position
	ComicWords.pop("Bonk", pos + Vector3.new(0, 4.5, 0))
	impactBurst(pos + Vector3.new(0, 1.5, 0), math.max(6, math.floor(24 * Quality.scale())), false)
	Audio.playAt("Bonk", pos)
	Audio.playAt("BonkSpin", pos)
	local me = DuckControl.Duck
	local myRoot = DuckControl.Root
	if me and (me == victim or me == attacker or (myRoot and (myRoot.Position - pos).Magnitude <= B.ShakeNear)) then
		Juice.shake(B.ShakeAmount, B.ShakeDuration)
	end
	shimmerFor(victim, root)
end

----------------------------------------------------------------------------------------------------
-- Callouts (screen): our tricks and near misses, centred under the score pill
----------------------------------------------------------------------------------------------------

type Callout = { Root: Frame, Scale: UIScale, Big: TextLabel, BigStroke: UIStroke, Sub: TextLabel, SubStroke: UIStroke }
local callout: Callout
local calloutToken = 0

local function buildCallout(gui: ScreenGui): Callout
	local C = J.Callout
	local root = Instance.new("Frame")
	root.Name = "Callout"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, C.Y)
	root.Size = UDim2.fromOffset(700, C.TextSize + C.SubSize + 16)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = root
	local function text(size: number, y: number): (TextLabel, UIStroke)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, size + 6)
		l.Position = UDim2.fromOffset(0, y)
		l.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		l.TextSize = size
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Text = ""
		l.Parent = root
		local st = Instance.new("UIStroke")
		st.Color = J.CalloutStroke
		st.Thickness = math.max(2, size / 12)
		st.Parent = l
		return l, st
	end
	local big, bigStroke = text(C.TextSize, 0)
	local sub, subStroke = text(math.max(C.SubSize, Config.Hud.MinTextSize), C.TextSize + 6)
	return { Root = root, Scale = scale, Big = big, BigStroke = bigStroke, Sub = sub, SubStroke = subStroke }
end

type Pending = { Big: string, BigColor: Color3, Sub: string, SubColor: Color3 }
local pendingCallout: Pending? = nil

local function showCallout(big: string, bigColor: Color3, sub: string, subColor: Color3)
	local st = match:GetAttribute("State")
	if st == "Goal" or st == "Replay" then
		-- the goal banner fills the middle of the screen: hold our trick until the next kickoff
		pendingCallout = { Big = big, BigColor = bigColor, Sub = sub, SubColor = subColor }
		return
	end
	if replaying() then
		return
	end
	calloutToken += 1
	local token = calloutToken
	local c = callout
	c.Big.Text = big
	c.Big.TextColor3 = bigColor
	c.Sub.Text = sub
	c.Sub.TextColor3 = subColor
	for _, l in { c.Big, c.Sub } do
		l.TextTransparency = 0
	end
	c.BigStroke.Transparency = 0
	c.SubStroke.Transparency = 0
	c.Root.Visible = true
	c.Scale.Scale = 0.55
	local pop = TweenService:Create(c.Scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
	pop:Play()
	task.delay(J.Callout.Time, function()
		if token ~= calloutToken then
			return
		end
		local info = TweenInfo.new(0.3)
		for _, l in { c.Big, c.Sub } do
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
		end
		TweenService:Create(c.BigStroke, info, { Transparency = 1 }):Play()
		TweenService:Create(c.SubStroke, info, { Transparency = 1 }):Play()
		task.delay(0.32, function()
			if token == calloutToken then
				c.Root.Visible = false
			end
		end)
	end)
end

----------------------------------------------------------------------------------------------------

function Juice.start()
	match = ReplicatedStorage:WaitForChild("Match") :: Configuration

	local gui = Instance.new("ScreenGui")
	gui.Name = "Juice"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- same frame as the Hud (score pill, countdown)
	gui.DisplayOrder = 4 -- under the HUD (5), which holds the touch buttons
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui
	callout = buildCallout(gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	local function rescale()
		local v = gui.AbsoluteSize
		if v.X < 1 or v.Y < 1 then
			v = Workspace.CurrentCamera.ViewportSize
		end
		uiScale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), Config.Hud.ScaleMin, Config.Hud.ScaleMax)
	end
	rescale()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

	-- after CameraRig (Camera + 1)
	RunService:BindToRenderStep("DuckJuice", Enum.RenderPriority.Camera.Value + 2, onRender)
	RunService.Heartbeat:Connect(checkBumps)

	BallFx.connect(function(pos: Vector3, speed: number, power: number?, who: Instance?)
		if type(speed) ~= "number" or typeof(pos) ~= "Vector3" or replaying() then
			return
		end
		local screamer = speed >= J.ScreamerSpeed
		local tier, rank = hitTier(if type(power) == "number" then power else speed, speed)
		if tier then
			impactBurst(pos, tier.Sparks, screamer)
			-- the server names the hitter (our view of moving ducks lags or leads the server's)
			local duck: Model? = if typeof(who) == "Instance" and who:IsA("Model") then who else hitter(pos)
			-- dribbling touches come every few frames: one ring/flash/recoil per duck per HitRepeat,
			-- unless this hit is a bigger tier than the last
			local now = os.clock()
			local key = duck or unknownHitter -- never unthrottled, even with no hitter
			local last = lastHitFx[key]
			if not last or now - last.Time >= J.HitRepeat or rank < last.Rank then
				lastHitFx[key] = { Time = now, Rank = rank }
				if duck then
					Social.recoil(duck, tier.Recoil, J.HitRecoilTime)
				end
				-- nudge the ring toward the camera so the ball doesn't hide a hit on its far side
				local cam = Workspace.CurrentCamera.CFrame.Position
				local toCam = cam - pos
				local ringPos = if toCam.Magnitude > 1e-3 then pos + toCam.Unit * 2 else pos
				impactRing(ringPos, tier.Ring, if screamer then J.TrailColors[1].Color else Color3.new(1, 1, 1))
				ballFlash(tier.Flash)
			end
		end
		-- shake and punch go by hit power too, so a fast dribble doesn't rattle the camera
		local hard = if type(power) == "number" then math.max(power * SH.HitPowerScale, if screamer then speed else 0) else speed
		local me = DuckControl.Root
		if me and (me.Position - pos).Magnitude <= SH.HitNear and hard >= SH.HitMinSpeed then
			local k = math.clamp((hard - SH.HitMinSpeed) / (SH.HitFullSpeed - SH.HitMinSpeed), 0.2, 1)
			Juice.shake(SH.HitAmount * k, SH.HitDuration)
			if hard >= J.Punch.MinSpeed then
				Juice.punch(J.Punch.Fov * k)
			end
		end
	end)

	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(_team: string, _scorer: string, _assist: string, _speed: number, pos: Vector3)
		if typeof(pos) ~= "Vector3" or Quality.inMenu() then
			return
		end
		local d = (Workspace.CurrentCamera.CFrame.Position - pos).Magnitude
		local k = math.clamp(1 - d / (SH.GoalNear * 2), 0.3, 1)
		Juice.shake(SH.GoalAmount * k, SH.GoalDuration)
	end)

	Net.get(Net.Feel.Trick).OnClientEvent:Connect(function(duck: Model, names: { string }, points: number, comboCount: number)
		if duck ~= DuckControl.Duck or type(names) ~= "table" or type(points) ~= "number" or Quality.inMenu() then
			return
		end
		local sub = "+" .. points
		if type(comboCount) == "number" and comboCount > 1 then
			sub ..= string.format("   x%d COMBO", comboCount)
		end
		showCallout(table.concat(names, " + ") .. "!", J.TrickColor, sub, if comboCount > 1 then J.ComboColor else Color3.new(1, 1, 1))
		Audio.play("Trick")
	end)

	Net.get(Net.Meta.Bonked).OnClientEvent:Connect(onBonked)

	Net.get(Net.Feel.NearMiss).OnClientEvent:Connect(function()
		if Quality.inMenu() then
			return
		end
		local texts = J.NearMiss.Texts
		showCallout(texts[math.random(1, #texts)], J.NearMissColor, "", Color3.new(1, 1, 1))
		Crowd.cheer(1.2)
		Audio.play("CrowdGasp")
	end)

	-- the home screen hides the callouts (and drops a pending one)
	local function onInMatch()
		local home = player:GetAttribute("InMatch") == false
		gui.Enabled = not home
		if home then
			calloutToken += 1
			callout.Root.Visible = false
			pendingCallout = nil
			table.clear(shakes)
		end
	end
	onInMatch()
	player:GetAttributeChangedSignal("InMatch"):Connect(onInMatch)

	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		if st == "Goal" or st == "Replay" then
			calloutToken += 1
			callout.Root.Visible = false
		elseif st == "Playing" then
			-- a trick from the goal: show it once the kickoff's GO! has cleared (dropped at full time)
			local p = pendingCallout
			pendingCallout = nil
			if p then
				task.delay(J.Callout.AfterKickoff, function()
					if match:GetAttribute("State") == "Playing" then
						showCallout(p.Big, p.BigColor, p.Sub, p.SubColor)
					end
				end)
			end
		elseif st ~= "Countdown" then
			pendingCallout = nil
		end
	end)
end

return Juice
