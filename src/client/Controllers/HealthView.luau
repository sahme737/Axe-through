--!strict
-- The player's side of the monster fights: health bar, buddy-heal tag, red edge
-- glow at low health, "Bonked!" dizzy stars, sap pickups and the stomp push.
-- Health is decided by the server (Health.luau); this only shows it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)

local HealthView = {}

local P = Config.Palette
local C = Config.Combat
local player = Players.LocalPlayer
local HEART_GREEN = Color3.fromRGB(110, 230, 90)
local LOW = 0.3

local function num(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function dizzyStars(seconds: number)
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Dizzy"
	gui.Size = UDim2.fromScale(4, 1.6)
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.LightInfluence = 0
	gui.Adornee = head
	local label = Ui.text(gui, { Text = "💫 ⭐ 💫", Size = UDim2.fromScale(1, 1), Stroke = 0 })
	label.TextScaled = true
	gui.Parent = head
	local started = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t > seconds or not gui.Parent then
			conn:Disconnect()
			gui:Destroy()
			return
		end
		label.Rotation = math.sin(t * 10) * 12
		label.Text = if math.floor(t * 4) % 2 == 0 then "💫 ⭐ 💫" else "⭐ 💫 ⭐"
	end)
end

function HealthView.start()
	local root = Hud.root()

	-- health bar: right of the Rebirth / Trails buttons and under the boost timers
	-- (Juice), left of the centre banners; shown in monster zones or when hurt
	local bar = Instance.new("Frame")
	bar.Name = "HealthBar"
	bar.BackgroundColor3 = P.UiPanelDark
	bar.BackgroundTransparency = 0.2
	bar.Position = UDim2.fromOffset(112, 190) -- under up to 3 boost timers (Juice: y 92 + 32 each)
	bar.Size = UDim2.fromOffset(240, 38)
	bar.Visible = false
	bar.Parent = root
	Ui.corner(bar, 10)
	Ui.stroke(bar, 3, nil, true)
	local barScale = Instance.new("UIScale")
	barScale.Parent = bar
	Ui.text(bar, { Text = "❤", Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(4, 3), Stroke = 0 })
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(40, 9)
	back.Size = UDim2.new(1, -50, 0, 20)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BorderSizePixel = 0
	back.Parent = bar
	Ui.corner(back, 6)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = HEART_GREEN
	fill.BorderSizePixel = 0
	fill.Parent = back
	Ui.corner(fill, 6)
	local value = Ui.text(back, { Text = "", Size = UDim2.fromScale(1, 1), Stroke = 2, TextSize = 22 })
	local buddy = Ui.text(bar, { Text = "💚 Buddy heal", Size = UDim2.fromOffset(170, 24), Position = UDim2.fromOffset(6, 40), Align = Enum.TextXAlignment.Left,
		Color = HEART_GREEN, Stroke = 2, TextSize = 22 })
	buddy.Visible = false

	-- red glow round the screen edges when health is low
	local glow = Instance.new("Frame")
	glow.Name = "LowHealth"
	glow.BackgroundTransparency = 1
	-- inset by the stroke width: a Border stroke draws outside the frame
	glow.Position = UDim2.fromOffset(28, 28)
	glow.Size = UDim2.new(1, -56, 1, -56)
	glow.Visible = false
	glow.ZIndex = 0
	glow.Parent = root
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 28
	stroke.Color = P.HpRed
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = glow

	local lastHp = num("Health", C.MaxHealth)
	local function refresh()
		local hp = num("Health", C.MaxHealth)
		local max = math.max(num("MaxHealth", C.MaxHealth), 1)
		local f = math.clamp(hp / max, 0, 1)
		fill.Size = UDim2.fromScale(f, 1)
		fill.BackgroundColor3 = if f < LOW then P.HpRed elseif f < 0.6 then P.UiYellow else HEART_GREEN
		value.Text = string.format("%d / %d", hp, max)
		if hp < lastHp then
			barScale.Scale = 1.15
			TweenService:Create(barScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			Audio.play("Bonk")
		end
		lastHp = hp
	end
	player:GetAttributeChangedSignal("Health"):Connect(refresh)
	player:GetAttributeChangedSignal("MaxHealth"):Connect(refresh)
	player:GetAttributeChangedSignal("BuddyHeal"):Connect(function()
		buddy.Visible = player:GetAttribute("BuddyHeal") == true
	end)
	refresh()

	RunService.RenderStepped:Connect(function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hp = num("Health", C.MaxHealth)
		local max = math.max(num("MaxHealth", C.MaxHealth), 1)
		local inMonsterZone = hrp ~= nil and Formulas.hasMonsters(Formulas.zoneAt(hrp.Position.Z))
		bar.Visible = inMonsterZone or hp < max
		local low = hp / max < LOW and hp > 0
		glow.Visible = low
		if low then
			stroke.Transparency = 0.55 + 0.25 * math.sin(os.clock() * 6)
		end
	end)

	Net.get(Net.ToClient.Monster).OnClientEvent:Connect(function(kind: string, ...: any)
		local args = { ... }
		if kind == "bonked" then
			local seconds = if type(args[1]) == "number" then args[1] else C.BonkDelay
			Hud.banner("💫 Bonked!", P.UiRebirth, 50, "Back to the start of the zone. You kept everything!")
			Audio.play("Bonked")
			dizzyStars(seconds)
		elseif kind == "sap" then
			local pos, heal = args[1], args[2]
			if typeof(pos) == "Vector3" and type(heal) == "number" then
				Effects.sparkle(pos + Vector3.new(0, 1, 0), C.SapColor, 14)
				Effects.number(pos + Vector3.new(0, 2.5, 0), "+" .. heal .. " ❤", C.SapColor)
				Audio.play("Heal")
			end
		elseif kind == "knock" then
			local vel = args[1]
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if typeof(vel) == "Vector3" and hrp and vel.Magnitude < 200 then
				-- an impulse plus a hop out of the walk state, so Humanoid movement doesn't cancel it
				local humanoid = char and char:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
				end
				hrp:ApplyImpulse(vel * hrp.AssemblyMass)
			end
		end
	end)
end

return HealthView
