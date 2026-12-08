--!strict
-- Instant-reward feedback: the combo counter, combo milestone splashes, gems and
-- chests flying out of plants, and timers for chest boosts. All state comes from
-- the server (Combo / PowerBoostEnds / WinsBoostEnds attributes, Drop / Combo remotes).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local Hud = require(script.Parent.Hud)

local P = Config.Palette
local player = Players.LocalPlayer

local Juice = {}

local GEM_COLOR = Color3.fromRGB(90, 230, 255)
local MAX_GEMS = 8
local flyingGems = 0

local function rootPart(): BasePart?
	local char = player.Character
	return if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function fxFolder(): Instance
	return workspace:FindFirstChild("LocalFx") or workspace
end

----------------------------------------------------------------------
-- Combo counter (above the level bar, centred: clear of the jump button)
----------------------------------------------------------------------
local function comboColor(n: number): Color3
	if n >= 200 then
		return Color3.fromRGB(200, 130, 255)
	elseif n >= 100 then
		return Color3.fromRGB(255, 110, 190)
	elseif n >= 50 then
		return Color3.fromRGB(255, 150, 50)
	elseif n >= 25 then
		return P.UiYellow
	end
	return P.UiText
end

local function buildCombo(root: Frame)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -128)
	holder.Size = UDim2.fromOffset(320, 54)
	holder.Visible = false
	holder.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local label = Ui.text(holder, { Text = "", Size = UDim2.fromScale(1, 1), Stroke = 3.5 })
	local lastPop = 0
	local shown = 0
	local function refresh()
		local v = player:GetAttribute("Combo")
		local n = if type(v) == "number" then v else 0
		if n < Config.Combo.ShowFrom then
			holder.Visible = false
			shown = 0
			return
		end
		holder.Visible = true
		label.Text = "COMBO x" .. n
		label.TextColor3 = comboColor(n)
		local now = os.clock()
		if n > shown and now - lastPop > 0.12 then
			lastPop = now
			scale.Scale = 1.18
			TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		shown = n
	end
	player:GetAttributeChangedSignal("Combo"):Connect(refresh)
	refresh()
end

----------------------------------------------------------------------
-- Boost timers (chest rewards), next to the left buttons under the Wins
----------------------------------------------------------------------
local function boostMult(kind: string): number
	if kind == "Paid" then
		return Config.Products.BoostMult
	end
	for _, r in Config.Drops.ChestRewards do
		if r.Kind == kind then
			return r.Mult or 2
		end
	end
	return 2
end

local function buildBoosts(root: Frame)
	local defs = {
		{ Attr = "PowerBoostEnds", Icon = "⚡", Name = "Power", Kind = "PowerBoost", Color = Color3.fromRGB(255, 150, 60) },
		{ Attr = "WinsBoostEnds", Icon = "🏆", Name = "Wins", Kind = "WinsBoost", Color = P.UiYellow },
		{ Attr = "BoostEnds", Icon = "💎", Name = "Wins", Kind = "Paid", Color = Color3.fromRGB(120, 230, 255) }, -- bought / ad boost
	}
	local labels: { TextLabel } = {}
	for i, d in defs do
		local label = Ui.text(root, { Text = "", Size = UDim2.fromOffset(240, 28), Position = UDim2.fromOffset(112, 92 + (i - 1) * 32),
			Align = Enum.TextXAlignment.Left, Color = d.Color, Stroke = 2.5 })
		label.Visible = false
		labels[i] = label
	end
	task.spawn(function()
		while true do
			local now = workspace:GetServerTimeNow()
			local shown = 0
			for i, d in defs do
				local v = player:GetAttribute(d.Attr)
				local left = if type(v) == "number" then v - now else 0
				local label = labels[i]
				if left > 0 then
					label.Visible = true
					local secs = math.ceil(left)
					label.Text = string.format("%s %s %s %d:%02d", d.Icon, Formulas.mult(boostMult(d.Kind)), d.Name, secs // 60, secs % 60)
					-- stack visible timers without gaps
					label.Position = UDim2.fromOffset(112, 92 + (shown) * 32)
					shown += 1
				else
					label.Visible = false
				end
			end
			task.wait(0.25)
		end
	end)
end

----------------------------------------------------------------------
-- Gems: pop out of the plant, then fly into the player
----------------------------------------------------------------------
local function flyGem(pos: Vector3, amount: number)
	if flyingGems >= MAX_GEMS then
		Effects.number(pos, "+" .. Formulas.short(amount), GEM_COLOR, "💎 ")
		return
	end
	flyingGems += 1
	local gem = Models.makePart({ Name = "Gem", Size = Vector3.new(0.9, 0.9, 0.9), CFrame = CFrame.new(pos), Color = GEM_COLOR,
		Material = Enum.Material.Neon, Shadow = false }, fxFolder())
	local start = pos
	local peak = pos + Vector3.new((math.random() - 0.5) * 3, 4, (math.random() - 0.5) * 3)
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		local spin = CFrame.Angles(math.rad(45), t * 8, math.rad(45))
		if t < 0.3 then
			local k = t / 0.3
			gem.CFrame = CFrame.new(start:Lerp(peak, 1 - (1 - k) ^ 2)) * spin
			return
		end
		local root = rootPart()
		local k = math.clamp((t - 0.3) / 0.35, 0, 1)
		local target = if root then root.Position else peak
		gem.CFrame = CFrame.new(peak:Lerp(target, k * k)) * spin
		gem.Size = Vector3.one * (0.9 * (1 - 0.5 * k))
		if k >= 1 then
			conn:Disconnect()
			gem:Destroy()
			flyingGems -= 1
			if root then
				Effects.sparkle(root.Position, GEM_COLOR, 10)
				Effects.number(root.Position, "+" .. Formulas.short(amount), GEM_COLOR, "💎 ")
			end
			Audio.play("Gem")
		end
	end)
end

----------------------------------------------------------------------
-- Chests: drop, wobble, burst open, then a banner with the prize
----------------------------------------------------------------------
local WOOD = Color3.fromRGB(150, 92, 48)
local TRIM = Color3.fromRGB(255, 205, 60)

local function openChest(pos: Vector3, kind: string, text: string)
	local folder = fxFolder()
	local ground = pos - Vector3.new(0, 2, 0)
	local model = Instance.new("Model")
	model.Name = "Chest"
	local base = Models.makePart({ Name = "Base", Size = Vector3.new(2.6, 1.6, 1.8), CFrame = CFrame.new(ground + Vector3.new(0, 0.8, 0)), Color = WOOD, Shadow = false }, model)
	Models.makePart({ Name = "Band", Size = Vector3.new(2.7, 0.3, 1.9), CFrame = base.CFrame * CFrame.new(0, 0.5, 0), Color = TRIM, Shadow = false }, model)
	local lid = Models.makePart({ Name = "Lid", Size = Vector3.new(2.7, 0.7, 1.9), CFrame = base.CFrame * CFrame.new(0, 1.15, 0), Color = TRIM, Shadow = false }, model)
	model.PrimaryPart = base
	model.Parent = folder

	-- every part is anchored and moved together from the base's pivot
	local offsets: { [BasePart]: CFrame } = {}
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			offsets[d] = base.CFrame:ToObjectSpace(d.CFrame)
		end
	end
	local home = base.CFrame
	local function place(cf: CFrame, lidOpen: number)
		for part, off in offsets do
			if part == lid then
				-- hinge at the back edge
				local hinge = cf * off * CFrame.new(0, -0.35, 0.95)
				part.CFrame = hinge * CFrame.Angles(-lidOpen, 0, 0) * CFrame.new(0, 0.35, -0.95)
			else
				part.CFrame = cf * off
			end
		end
	end

	task.spawn(function()
		local t = 0
		-- fall in with a bounce
		while t < 0.45 do
			local k = t / 0.45
			local h = 6 * (1 - k) ^ 2
			place(home * CFrame.new(0, h, 0) * CFrame.Angles(0, k * 3, 0), 0)
			t += task.wait()
		end
		-- wobble
		t = 0
		while t < 0.5 do
			place(home * CFrame.Angles(0, 0, math.sin(t * 40) * 0.12), 0)
			t += task.wait()
		end
		-- burst open
		Effects.burst(home.Position + Vector3.new(0, 1, 0), TRIM, Color3.new(1, 1, 1), 18)
		Effects.sparkle(home.Position + Vector3.new(0, 1.5, 0), TRIM, 40)
		Audio.play("Chest")
		t = 0
		while t < 0.25 do
			place(home, (t / 0.25) * 1.9)
			t += task.wait()
		end
		place(home, 1.9)
		local color = if kind == "Trail" then Config.RarityColors.Legendary elseif kind == "Wins" then P.UiYellow else P.UiNextAxe
		Hud.banner(text, color, 50, "🎁 LUCKY CHEST!")
		task.wait(1.4)
		model:Destroy()
	end)
end

----------------------------------------------------------------------
-- VIP: a gold tag over VIP players' heads (everyone sees it) and a chat prefix
----------------------------------------------------------------------
local VIP_GOLD = Color3.fromRGB(255, 210, 60)

local function updateVipTags()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		if head then
			local tag = head:FindFirstChild("VipTag")
			local vip = p:GetAttribute("HasVip") == true
			if vip and not tag then
				local gui = Instance.new("BillboardGui")
				gui.Name = "VipTag"
				gui.Size = UDim2.fromOffset(160, 34)
				gui.StudsOffset = Vector3.new(0, 2.2, 0)
				gui.LightInfluence = 0
				gui.MaxDistance = 80
				gui.Adornee = head
				Ui.text(gui, { Text = "⭐ VIP " .. p.DisplayName, Size = UDim2.fromScale(1, 1), Color = VIP_GOLD, Stroke = 2 })
				gui.Parent = head
			elseif not vip and tag then
				tag:Destroy()
			end
		end
	end
end

local function hookVipChat()
	local ok, TextChatService = pcall(function()
		return game:GetService("TextChatService")
	end)
	if not ok then
		return
	end
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local props = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local p = source and Players:GetPlayerByUserId(source.UserId)
		if p and p:GetAttribute("HasVip") == true then
			props.PrefixText = '<font color="#FFD23C">[VIP]</font> ' .. message.PrefixText
		end
		return props
	end
end

----------------------------------------------------------------------
function Juice.start()
	local root = Hud.root()
	buildCombo(root)
	buildBoosts(root)
	hookVipChat()
	task.spawn(function()
		while true do
			pcall(updateVipTags)
			task.wait(2)
		end
	end)

	Net.get(Net.ToClient.Drop).OnClientEvent:Connect(function(kind: string, pos: Vector3, amount: number, rewardKind: string?, text: string?)
		if typeof(pos) ~= "Vector3" then
			return
		end
		if kind == "gem" then
			flyGem(pos, amount)
		elseif kind == "chest" then
			openChest(pos, rewardKind or "Wins", text or "")
		end
	end)

	Net.get(Net.ToClient.Combo).OnClientEvent:Connect(function(milestone: number, word: string, bonus: number)
		local color = comboColor(milestone)
		Hud.banner(word, color, 56, string.format("%d COMBO!  +%s Wins", milestone, Formulas.short(bonus)))
		Audio.play("Combo")
		local r = rootPart()
		if r then
			Effects.sparkle(r.Position, color, 30)
		end
	end)
end

return Juice
