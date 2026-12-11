--!strict
-- Duck faces on live ducks, all local (Config.Expressions; face parts made by DuckModel):
--   Idle      blinks every 2.5-5 s; pupils follow the ball within LookRange
--   Boost     determined brows while Boosting
--   Bonked    spiral eyes and orbiting stars for Config.Bonk.SpinTime (Bonked remote)
--   Scored    happy ^^ eyes for ScoredTime after the duck's team scores
--   Conceded  a surprised O beak for ConcededTime (never sad)
--   Results   Expressions.setPose(model, "Happy" | "Grin" | "Neutral") for podium ducks
-- Squash and stretch on jumps, landings and hard hits. Every scale and pupil move is a SpecialMesh
-- Scale/Offset change (no physics); a v3 MeshPart body squashes through Size and Position instead. Low quality: blinks and boost brows only. Far ducks
-- and the home menu do no work. Stars come from a small pool of BillboardGuis made once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local BallFx = require(script.Parent:WaitForChild("BallFx"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local X = Config.Expressions
local STAR_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local Expressions = {}

-- Line: how far the eye line is above the piece (v3 iris / pupil / shine; 0 = blink about its own centre)
-- Look: share of LookMax the piece moves (v3 sets it from Config.Duck3.LookScale; 1 otherwise)
type MeshEntry = {
	Mesh: SpecialMesh,
	Base: Vector3,
	Rel: CFrame,
	Eye: boolean,
	Pupil: boolean,
	Part: BasePart,
	Line: number,
	Look: number,
}
-- v3 body: a real MeshPart (PBR), squashed through Size and moved through Position, which on a
-- WeldConstraint part moves only that part and updates the weld
type BodyEntry = { Part: MeshPart, Size: Vector3, Rel: CFrame }
type Glyph = { Gui: SurfaceGui, Label: TextLabel }
type Face = {
	Meshes: { MeshEntry },
	Bodies: { BodyEntry },
	Pupils: { BasePart },
	Brows: { BasePart },
	Glyphs: { Glyph },
	Mouth: BasePart?,
	-- what is shown now
	ShowGlyph: string,
	ShowBrows: boolean,
	ShowMouth: boolean,
}
type Stars = { Gui: BillboardGui, Images: { ImageLabel }, Busy: boolean }
type Duck = {
	Model: Model,
	Root: BasePart,
	Face: Face,
	NextBlink: number,
	BlinkUntil: number,
	SquashScale: number,
	SquashStart: number,
	SquashTime: number,
	BonkUntil: number,
	HappyUntil: number,
	SurprisedUntil: number,
	Pose: string,
	LastVy: number,
	LastJumpFx: number,
	Look: Vector3, -- world direction the pupils look along (zero = straight ahead)
	Applied: { number }, -- squash, blink last written
	Stars: Stars?,
}

local ducks: { [Model]: Duck } = {}
local starPool: { Stars } = {}
local ballRoot: BasePart? = nil
local lookClock = 0

local function rand(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

local function collect(model: Model, root: BasePart): Face
	local face: Face = {
		Meshes = {},
		Bodies = {},
		Pupils = {},
		Brows = {},
		Glyphs = {},
		Mouth = nil,
		ShowGlyph = "",
		ShowBrows = false,
		ShowMouth = false,
	}
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") or p == root then
			continue
		end
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		local isEye = p:GetAttribute("Eye") == true
		local isPupil = p:GetAttribute("Pupil") == true
		if mesh then
			local eyeLine = p:GetAttribute("EyeLine")
			local lookScale = p:GetAttribute("LookScale")
			table.insert(face.Meshes, {
				Mesh = mesh,
				Base = mesh.Scale,
				Rel = root.CFrame:ToObjectSpace(p.CFrame),
				Eye = isEye,
				Pupil = isPupil,
				Part = p,
				Line = if typeof(eyeLine) == "number" then eyeLine else 0,
				Look = if typeof(lookScale) == "number" then lookScale else 1,
			})
		elseif p:IsA("MeshPart") then
			local restSize = p:GetAttribute("RestSize")
			local restRel = p:GetAttribute("RestRel")
			table.insert(face.Bodies, {
				Part = p,
				Size = if typeof(restSize) == "Vector3" then restSize else p.Size,
				Rel = if typeof(restRel) == "CFrame" then restRel else root.CFrame:ToObjectSpace(p.CFrame),
			})
		end
		if isPupil then
			table.insert(face.Pupils, p)
		end
		if p.Name == "BrowL" or p.Name == "BrowR" then
			table.insert(face.Brows, p)
		elseif p.Name == "Mouth" then
			face.Mouth = p
		elseif p.Name == "GlyphL" or p.Name == "GlyphR" then
			local gui = p:FindFirstChild("Glyph")
			local label = gui and gui:FindFirstChild("Text")
			if gui and gui:IsA("SurfaceGui") and label and label:IsA("TextLabel") then
				table.insert(face.Glyphs, { Gui = gui, Label = label })
			end
		end
	end
	return face
end

-- discrete face state: glyph over the eyes ("" / "Spiral" / "Happy"), brows, O mouth
local function showFace(face: Face, glyph: string, brows: boolean, mouth: boolean)
	if glyph ~= face.ShowGlyph then
		face.ShowGlyph = glyph
		local text = if glyph ~= "" then (X.Glyphs :: { [string]: string })[glyph] or "" else ""
		for _, g in face.Glyphs do
			g.Label.Text = text
			g.Label.Rotation = 0
			g.Gui.Enabled = text ~= ""
		end
		for _, p in face.Pupils do
			p.Transparency = if glyph ~= "" then 1 else 0
		end
	end
	if brows ~= face.ShowBrows then
		face.ShowBrows = brows
		for _, p in face.Brows do
			p.Transparency = if brows then 0 else 1
		end
	end
	if mouth ~= face.ShowMouth then
		face.ShowMouth = mouth
		local m = face.Mouth
		if m then
			m.Transparency = if mouth then 0 else 1
		end
	end
end

-- squash (Y scale about the pivot under the duck, volume kept) times blink on the eyes, plus the
-- pupils' look offset; pupilsOnly rewrites just the pupils
local function applyMeshes(d: Duck, squash: number, blink: number, pupilsOnly: boolean)
	local sx = 1 / math.sqrt(squash)
	local pivot = X.SquashPivot
	local look = d.Look
	for _, e in d.Face.Meshes do
		if pupilsOnly and not e.Pupil then
			continue
		end
		local sy = if e.Eye then squash * blink else squash
		e.Mesh.Scale = Vector3.new(e.Base.X * sx, e.Base.Y * sy, e.Base.Z * sx)
		local c = e.Rel.Position
		local offset = Vector3.zero
		if squash ~= 1 then
			local delta = Vector3.new(c.X * (sx - 1), (c.Y - pivot) * (squash - 1), c.Z * (sx - 1))
			offset = e.Rel:VectorToObjectSpace(delta)
		end
		if e.Pupil and look.Magnitude > 1e-3 then
			local l = e.Part.CFrame:VectorToObjectSpace(look)
			offset += Vector3.new(math.clamp(l.X, -1, 1), math.clamp(l.Y, -1, 1), 0) * (X.LookMax * e.Look)
		end
		if e.Line ~= 0 then
			-- v3: the blink closes this piece onto the eyeballs' line, not about its own centre
			offset += Vector3.new(0, e.Line * (1 - blink) * squash, 0)
		end
		e.Mesh.Offset = offset
	end
	if pupilsOnly then
		return
	end
	local rootCf = d.Root.CFrame
	for _, b in d.Face.Bodies do
		if not b.Part.Parent then
			continue
		end
		b.Part.Size = Vector3.new(b.Size.X * sx, b.Size.Y * squash, b.Size.Z * sx)
		if b.Part.Anchored then
			-- Social (emote / recoil) is moving the pieces; write again once it lets go
			d.Applied[1] = -1
			continue
		end
		local c = b.Rel.Position
		local delta = Vector3.new(c.X * (sx - 1), (c.Y - pivot) * (squash - 1), c.Z * (sx - 1))
		b.Part.Position = rootCf:PointToWorldSpace(c + delta)
	end
end

local function releaseStars(d: Duck)
	local s = d.Stars
	if s then
		s.Busy = false
		s.Gui.Enabled = false
		s.Gui.Adornee = nil
		d.Stars = nil
	end
end

local function takeStars(d: Duck)
	if d.Stars then
		return
	end
	for _, s in starPool do
		if not s.Busy then
			s.Busy = true
			s.Gui.Adornee = d.Root
			s.Gui.Enabled = true
			d.Stars = s
			return
		end
	end
end

local function buildStars()
	local S = X.Stars
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _ = 1, S.Pool do
		local bb = Instance.new("BillboardGui")
		bb.Name = "BonkStars"
		bb.Size = UDim2.new(S.Radius * 2 + S.Size, 0, S.Radius + S.Size, 0)
		bb.StudsOffset = Vector3.new(0, S.Height, 0)
		bb.LightInfluence = 0
		bb.AlwaysOnTop = false
		bb.MaxDistance = X.MaxDistance
		bb.ResetOnSpawn = false
		bb.Enabled = false
		local images = {}
		for _ = 1, S.Count do
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = STAR_TEXTURE
			img.ImageColor3 = S.Color
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Size = UDim2.fromScale(S.Size / (S.Radius * 2 + S.Size), S.Size / (S.Radius + S.Size))
			img.Parent = bb
			table.insert(images, img)
		end
		bb.Parent = gui
		table.insert(starPool, { Gui = bb, Images = images, Busy = false })
	end
end

local function untrack(model: Model)
	local d = ducks[model]
	if d then
		releaseStars(d)
		ducks[model] = nil
	end
end

local function track(model: Model)
	if ducks[model] then
		return
	end
	local root = model:WaitForChild("Root", 10)
	if not root or not root:IsA("BasePart") or not model.Parent or ducks[model] then
		return
	end
	local d: Duck = {
		Model = model,
		Root = root,
		Face = collect(model, root),
		NextBlink = os.clock() + rand(X.BlinkEvery),
		BlinkUntil = 0,
		SquashScale = 1,
		SquashStart = 0,
		SquashTime = 0,
		BonkUntil = 0,
		HappyUntil = 0,
		SurprisedUntil = 0,
		Pose = "",
		LastVy = 0,
		LastJumpFx = 0,
		Look = Vector3.zero,
		Applied = { 1, 1 },
		Stars = nil,
	}
	ducks[model] = d
	-- cosmetics changed mid-match (the server rebuilds the visual parts): find them again
	model.ChildAdded:Connect(function(c)
		if c:IsA("BasePart") and ducks[model] == d then
			task.defer(function()
				if ducks[model] == d then
					-- back to rest first, so a blink or squash in progress is not read as the rest scale
					d.Look = Vector3.zero
					applyMeshes(d, 1, 1, false)
					d.Face = collect(model, root)
					d.Applied[1], d.Applied[2] = -1, -1
				end
			end)
		end
	end)
	model.Destroying:Connect(function()
		untrack(model)
	end)
end

-- A quick squash (scale < 1) or stretch (> 1) on the Y axis for `time` seconds (Medium and High).
function Expressions.squash(model: Model, scale: number, time: number)
	local d = ducks[model]
	if not d or Quality.level() <= 1 then
		return
	end
	d.SquashScale = scale
	d.SquashStart = os.clock()
	d.SquashTime = math.max(time, 0.02)
end

-- Results podium faces: "Happy" (winners), "Grin" (determined brows), "Neutral". Live ducks get the
-- full pose; other models (the podium's ViewportFrame clones) keep their eyes, with Grin brows only.
function Expressions.setPose(model: Model, pose: string)
	local d = ducks[model]
	if d then
		d.Pose = pose
		return
	end
	local root = model:FindFirstChild("Root")
	if not root or not root:IsA("BasePart") then
		return
	end
	-- a model that isn't live (the results podium's ViewportFrame): SurfaceGui glyphs don't draw in
	-- a ViewportFrame, so keep the normal eyes and pupils and show only the Grin brows
	local face = collect(model, root)
	showFace(face, "", pose == "Grin", false)
end

local function bonkTime(): number
	local B = (Config :: any).Bonk
	local t = if type(B) == "table" then B.SpinTime else nil
	return if type(t) == "number" then t else X.BonkFallback
end

local function update(dt: number)
	if Quality.inMenu() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local full = Quality.level() > 1
	local camPos = cam.CFrame.Position
	-- the ball (for the pupils)
	local ball = ballRoot
	if not ball or not ball.Parent then
		ball = nil
		local arena = Workspace:FindFirstChild("Arena")
		local m = arena and arena:FindFirstChild("Ball")
		local r = m and m:FindFirstChild("Root")
		if r and r:IsA("BasePart") then
			ball = r
		end
		ballRoot = ball
	end
	local doLook = false
	if full and now >= lookClock then
		lookClock = now + 1 / X.LookRate
		doLook = true
	end
	local spin = math.rad(X.SpiralSpin) * dt
	local S = X.Stars
	-- a goal celebration cutscene hides the live ducks behind copies; their ^/@ glyph guis ignore
	-- LocalTransparencyModifier, so put every live face back to neutral while it plays
	local cutscene = Workspace:FindFirstChild("GoalCutscene") ~= nil
	for model, d in ducks do
		if not model:IsDescendantOf(Workspace) then
			untrack(model)
			continue
		end
		local root = d.Root
		local pos = root.Position
		if cutscene or (pos - camPos).Magnitude > X.MaxDistance then
			-- out of range the face stops updating and the ^/@ glyph gui hides (its MaxDistance), so a
			-- happy, bonked or mid-blink face would freeze with its pupils hidden: blank white eyes.
			-- Put it back to neutral once before leaving it.
			if d.Face.ShowGlyph ~= "" or d.Stars or d.Applied[1] ~= 1 or d.Applied[2] ~= 1 then
				showFace(d.Face, "", false, false)
				releaseStars(d)
				d.Applied[1], d.Applied[2] = 1, 1
				d.Look = Vector3.zero
				applyMeshes(d, 1, 1, false)
				d.BlinkUntil = 0
			end
			continue
		end
		-- blinks
		if now >= d.NextBlink then
			d.BlinkUntil = now + X.BlinkTime
			d.NextBlink = now + rand(X.BlinkEvery)
		end
		local blink = if now < d.BlinkUntil then X.BlinkScale else 1
		-- jumps and landings (Medium and High)
		local squash = 1
		if full then
			local vy = root.AssemblyLinearVelocity.Y
			if now - d.LastJumpFx > 0.25 then
				if vy >= X.Jump.MinVy and d.LastVy < X.Jump.MinVy * 0.5 then
					d.LastJumpFx = now
					Expressions.squash(model, X.Jump.Scale, X.Jump.Time)
				elseif d.LastVy <= -X.Land.MinVy and vy > d.LastVy * 0.4 and pos.Y < Geo.WaterY + Config.Duck.Radius * 1.5 then
					d.LastJumpFx = now
					Expressions.squash(model, X.Land.Scale, X.Land.Time)
				end
			end
			d.LastVy = vy
			local k = (now - d.SquashStart) / d.SquashTime
			if k < 2 then
				-- out and back over twice the hold time
				squash = 1 + (d.SquashScale - 1) * math.sin(math.min(k, 2) * math.pi * 0.5)
			end
		end
		-- the face
		local glyph = ""
		local mouth = false
		if full then
			if now < d.BonkUntil then
				glyph = "Spiral"
			elseif now < d.HappyUntil or d.Pose == "Happy" then
				glyph = "Happy"
			end
			mouth = glyph == "" and now < d.SurprisedUntil
		end
		local brows = glyph ~= "Spiral" and (model:GetAttribute("Boosting") == true or d.Pose == "Grin")
		showFace(d.Face, glyph, brows, mouth)
		if glyph == "Spiral" then
			for _, g in d.Face.Glyphs do
				g.Label.Rotation = (g.Label.Rotation + math.deg(spin)) % 360
			end
			takeStars(d)
		elseif d.Stars then
			releaseStars(d)
		end
		local stars = d.Stars
		if stars then
			local n = #stars.Images
			for i, img in stars.Images do
				local a = now * S.Spin + (i - 1) * (math.pi * 2 / n)
				img.Position = UDim2.fromScale(0.5 + 0.5 * math.cos(a) * (S.Radius * 2) / (S.Radius * 2 + S.Size), 0.5 + 0.5 * math.sin(a) * S.Radius / (S.Radius + S.Size))
				img.ZIndex = if math.sin(a) > 0 then 2 else 1
			end
		end
		-- pupils toward the ball
		local lookChanged = false
		if not full and d.Look ~= Vector3.zero then
			d.Look = Vector3.zero
			lookChanged = true
		elseif doLook then
			local want = Vector3.zero
			if ball and glyph == "" then
				local to = ball.Position - pos
				if to.Magnitude < X.LookRange and to.Magnitude > 1e-3 then
					want = to.Unit
				end
			end
			if (want - d.Look).Magnitude > 0.02 then
				d.Look = want
				lookChanged = true
			end
		end
		if squash ~= d.Applied[1] or blink ~= d.Applied[2] then
			d.Applied[1], d.Applied[2] = squash, blink
			applyMeshes(d, squash, blink, false)
		elseif lookChanged then
			applyMeshes(d, squash, blink, true)
		end
	end
end

function Expressions.start()
	buildStars()
	task.spawn(function()
		local arena = Workspace:WaitForChild("Arena")
		local folder = arena:WaitForChild("Ducks")
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end
		folder.ChildAdded:Connect(function(m)
			if m:IsA("Model") then
				task.spawn(track, m)
			end
		end)
	end)

	Net.get(Net.Meta.Bonked).OnClientEvent:Connect(function(victim: unknown)
		if typeof(victim) == "Instance" and victim:IsA("Model") then
			local d = ducks[victim]
			if d then
				d.BonkUntil = os.clock() + bonkTime()
			end
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(team: unknown)
		local now = os.clock()
		for model, d in ducks do
			if model:GetAttribute("Team") == team then
				d.HappyUntil = now + X.ScoredTime
			else
				d.SurprisedUntil = now + X.ConcededTime
			end
		end
	end)
	BallFx.connect(function(_pos: unknown, _speed: unknown, power: unknown, who: unknown)
		if typeof(who) == "Instance" and who:IsA("Model") and type(power) == "number" and power >= X.Hit.MinPower then
			Expressions.squash(who, X.Hit.Scale, X.Hit.Time)
		end
	end)
	-- a new match: poses from the last podium are dropped
	local match = ReplicatedStorage:WaitForChild("Match")
	match:GetAttributeChangedSignal("State"):Connect(function()
		if match:GetAttribute("State") == "Countdown" then
			for _, d in ducks do
				d.Pose = ""
			end
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Expressions
