--!strict
-- Launch pad flights (docs/PLAN_FUN.md). The server decides the trip (Travel.luau) and
-- sends its two ends and its length; this plays the arc on our own character, with a
-- flip, a whoosh and a landing thump. When the time is up the server also puts the
-- character at the landing spot, so the flight here is only the show.
-- Also writes this player's own zone on the hub pad's sign.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local CameraRig = require(script.Parent.CameraRig)

local player = Players.LocalPlayer
local L = Config.Launch

local Travel = {}

local BIND = "AxeFlight"
local token = 0
local flying = false

function Travel.isFlying(): boolean
	return flying
end

local function fly(to: Vector3, seconds: number, arc: number, kind: string)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then
		return
	end
	token += 1
	local mine = token
	local from = root.Position
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, 1)
	-- home: land facing the shop (-Z); out: facing up the lane (+Z)
	local landing = CFrame.lookAt(to, to + Vector3.new(0, 0, if kind == "Home" then -1 else 1))
	local color = if kind == "Home" then L.HomeColor else L.OutColor
	local started = os.clock()
	local lastSpark = 0
	flying = true
	root.Anchored = true
	Audio.play("Launch")
	Effects.shockwave(color, 20, 0.4)
	if Effects.ShowShake then
		CameraRig.punch(12)
	end

	local function finish(landed: boolean)
		if token ~= mine then
			return
		end
		token += 1
		flying = false
		pcall(function()
			RunService:UnbindFromRenderStep(BIND)
		end)
		if root.Parent then
			if landed then
				root.CFrame = landing
			end
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		if landed then
			Audio.play("Land")
			Effects.shockwave(color, 18, 0.35)
			Effects.sparkle(to - Vector3.new(0, 2, 0), color, 30)
			if Effects.ShowShake then
				CameraRig.shake(0.5, 0.2)
			end
		end
	end

	-- before the camera step, so the camera follows this frame's position
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value - 1, function()
		if token ~= mine then
			return
		end
		if player.Character ~= char or not root.Parent then
			finish(false) -- reset or respawned mid-air
			return
		end
		local a = (os.clock() - started) / seconds
		if a >= 1 then
			finish(true)
			return
		end
		local pos = Formulas.flightPoint(from, to, arc, a)
		-- one forward flip, eased so take-off and landing are upright
		local ease = a * a * (3 - 2 * a)
		root.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-ease * math.pi * 2, 0, 0)
		local now = os.clock()
		if now - lastSpark > 0.08 then
			lastSpark = now
			Effects.sparkle(pos, color, 3)
		end
	end)
	-- never leave the character frozen if a frame callback is lost
	task.delay(seconds + 1.5, function()
		finish(false)
	end)
end

-- The best zone this player may stand in (same rule as the server's Travel.luau).
local function bestOpenZone(): number
	local best = player:GetAttribute("BestZone")
	local zone = math.clamp(if type(best) == "number" then math.floor(best) else 1, 1, Config.Zones.Count)
	local open: { [number]: boolean } = {}
	local raw = player:GetAttribute("BossGates")
	if type(raw) == "string" then
		for piece in string.gmatch(raw, "%d+") do
			open[tonumber(piece) :: number] = true
		end
	end
	local function allowed(z: number): boolean
		for _, k in Config.Monsters.BossZones do
			if k < z and not open[k] then
				return false
			end
		end
		return true
	end
	while zone > 1 and not allowed(zone) do
		zone -= 1
	end
	return zone
end

local function updateSigns()
	local text = "🚀 ZONE " .. bestOpenZone()
	for _, pad in CollectionService:GetTagged("LaunchPad") do
		if pad:GetAttribute("Kind") == "Out" then
			local label = pad:FindFirstChild("Label", true)
			if label and label:IsA("TextLabel") then
				label.Text = text
			end
		end
	end
end

function Travel.start()
	Net.get(Net.ToClient.Launch).OnClientEvent:Connect(function(_from: Vector3, to: Vector3, seconds: number, arc: number, kind: string)
		if typeof(to) ~= "Vector3" or type(seconds) ~= "number" or type(arc) ~= "number" then
			return
		end
		fly(to, math.clamp(seconds, 0.5, 6), arc, if kind == "Home" then "Home" else "Out")
	end)
	player:GetAttributeChangedSignal("BestZone"):Connect(updateSigns)
	player:GetAttributeChangedSignal("BossGates"):Connect(updateSigns)
	CollectionService:GetInstanceAddedSignal("LaunchPad"):Connect(function()
		task.defer(updateSigns)
	end)
	updateSigns()
end

return Travel
