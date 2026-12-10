--!strict
-- Comic pop words in the world (SPLOOSH!, BONK!, QUACK!, WHOOSH!, GULP!), Config.ComicWords.
-- A small fixed pool of BillboardGuis (Max, MaxLow on Low quality) is made once; a new word reuses
-- the oldest when all are busy. Each word pops in, wobbles, floats up and fades over Life seconds,
-- animated by one RenderStepped connection that only runs while a word is showing. Words carry
-- the meaning on their own, so they work with the sound off. TextFx Title look (navy outline).
-- Triggers wired here: QUACK! (quack emote), GULP! (goal), WHOOSH! (our duck onto a boost strip).
-- Others call ComicWords.pop: SPLOOSH! (Water: dive burst, hard ball landing), BONK! (Juice).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))
local Quality = require(script.Parent:WaitForChild("Quality"))

local CW = Config.ComicWords

local ComicWords = {}

type Slot = {
	Att: Attachment,
	Gui: BillboardGui,
	Box: Frame,
	Scale: UIScale,
	Label: TextLabel,
	Fx: TextFx.Handle,
	Start: number,
	Base: Vector3,
	Size: number, -- 1 or SmallScale
	Tilt: number,
	Active: boolean,
}

local slots: { Slot } = {}
local conn: RBXScriptConnection? = nil
local started = false

local function build()
	local p = Instance.new("Part")
	p.Name = "ComicWords"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.identity
	p.Parent = Workspace
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for i = 1, CW.Max do
		local att = Instance.new("Attachment")
		att.Name = "Word" .. i
		att.Parent = p
		local bb = Instance.new("BillboardGui")
		bb.Name = "ComicWord"
		bb.Adornee = att
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.MaxDistance = CW.MaxDistance
		bb.Size = UDim2.fromOffset(240, 70)
		bb.ResetOnSpawn = false
		bb.Enabled = false
		local box = Instance.new("Frame")
		box.BackgroundTransparency = 1
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromScale(1, 1)
		box.Parent = bb
		local scale = Instance.new("UIScale")
		scale.Parent = box
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 0.85)
		label.Position = UDim2.fromScale(0, 0.02)
		label.TextScaled = true
		label.Text = ""
		label.Parent = box
		local fx = TextFx.apply(label, "Title", { stroke = CW.Navy, thickness = 4, shadowOffset = Vector2.new(0, 4) })
		bb.Parent = gui
		table.insert(slots, {
			Att = att,
			Gui = bb,
			Box = box,
			Scale = scale,
			Label = label,
			Fx = fx,
			Start = 0,
			Base = Vector3.zero,
			Size = 1,
			Tilt = 0,
			Active = false,
		})
	end
end

local function setAlpha(s: Slot, a: number)
	s.Label.TextTransparency = a
	s.Fx.Stroke.Transparency = a
end

local function step()
	local now = os.clock()
	local any = false
	local life = CW.Life
	for _, s in slots do
		if not s.Active then
			continue
		end
		local t = (now - s.Start) / life
		if t >= 1 then
			s.Active = false
			s.Gui.Enabled = false
			continue
		end
		any = true
		local age = now - s.Start
		local pop = if age < CW.PopTime then 1.3 * (age / CW.PopTime) else 1 + 0.3 * math.exp(-(age - CW.PopTime) * 14)
		s.Scale.Scale = pop * s.Size
		s.Box.Rotation = s.Tilt + math.sin(age * 18) * CW.Wobble * (1 - t)
		s.Att.WorldPosition = s.Base + Vector3.new(0, CW.Rise * t, 0)
		setAlpha(s, if t > CW.FadeFrom then (t - CW.FadeFrom) / (1 - CW.FadeFrom) else 0)
	end
	if not any then
		local c = conn
		if c then
			c:Disconnect()
		end
		conn = nil
	end
end

-- Pops a word (a key of Config.ComicWords.Words) at a world position. Cheap to call often: far
-- away, in the menu or with no free slot on Low it just reuses or skips.
function ComicWords.pop(kind: string, pos: Vector3)
	local w = CW.Words[kind]
	if not w or not started or Quality.inMenu() then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - pos).Magnitude > CW.MaxDistance then
		return
	end
	local limit = math.min(#slots, if Quality.level() <= 1 then CW.MaxLow else CW.Max)
	local pick: Slot? = nil
	local oldest: Slot? = nil
	for i = 1, limit do
		local s = slots[i]
		if not s.Active then
			pick = s
			break
		end
		if not oldest or s.Start < oldest.Start then
			oldest = s
		end
	end
	local s = pick or oldest
	if not s then
		return
	end
	local fill = CW.Fills[w.Fill] or CW.Fills.Yellow
	s.Fx:setColors(fill[1], fill[2], CW.Navy)
	s.Label.Text = w.Text
	local h = math.max(40, math.floor(cam.ViewportSize.Y * CW.Height))
	s.Gui.Size = UDim2.fromOffset(h * 3.4, h)
	s.Size = if w.Small then CW.SmallScale else 1
	s.Tilt = math.random(-10, 10)
	s.Base = pos
	s.Att.WorldPosition = pos
	s.Start = os.clock()
	s.Scale.Scale = 0
	setAlpha(s, 0)
	s.Active = true
	s.Gui.Enabled = true
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

function ComicWords.start()
	if started then
		return
	end
	build()
	started = true

	Net.get(Net.Feel.EmotePlayed).OnClientEvent:Connect(function(duck: unknown, id: unknown)
		if id == "Quack" and typeof(duck) == "Instance" and duck:IsA("Model") then
			local root = duck:FindFirstChild("Root")
			if root and root:IsA("BasePart") then
				ComicWords.pop("Quack", root.Position + Vector3.new(0, 4.5, 0))
			end
		end
	end)
	Net.get(Net.ToClient.Goal).OnClientEvent:Connect(function(_team: unknown, _s: unknown, _a: unknown, _sp: unknown, pos: unknown)
		if typeof(pos) == "Vector3" then
			local at = pos :: Vector3
			task.delay(math.min(Config.Goal.SwallowTime, 0.6), function()
				ComicWords.pop("Gulp", at + Vector3.new(0, 6, 0))
			end)
		end
	end)

	-- WHOOSH!: our own duck riding onto a boost strip
	local onStrip = false
	local lastWhoosh = -math.huge
	local nextCheck = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextCheck then
			return
		end
		nextCheck = now + 0.1
		local root = DuckControl.Root
		if not root then
			onStrip = false
			return
		end
		local strip = Geo.boostStripAt(root.Position) ~= nil
		if strip and not onStrip and now - lastWhoosh >= CW.StripCooldown then
			lastWhoosh = now
			ComicWords.pop("Whoosh", root.Position + Vector3.new(0, 4.5, 0))
		end
		onStrip = strip
	end)
end

return ComicWords
