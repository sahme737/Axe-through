--!strict
-- Short goals on the HUD (docs/PLAN_FUN.md): the free gift timer, the quick-quest
-- tracker and its panel, the banners for gifts, quests and field clears, and the
-- little rank tag (rebirths and field stars) over every player's head.
-- Display only: the server decides every reward (Gifts, Quests, FieldClear).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)
local Ui = require(script.Parent.Ui)
local Hud = require(script.Parent.Hud)
local Effects = require(script.Parent.Effects)
local Audio = require(script.Parent.Audio)
local CameraRig = require(script.Parent.CameraRig)

local P = Config.Palette
local player = Players.LocalPlayer

local Goals = {}

local GIFT_WAIT_A, GIFT_WAIT_B = Color3.fromRGB(120, 150, 220), Color3.fromRGB(60, 80, 160)
local GIFT_READY_A, GIFT_READY_B = Color3.fromRGB(150, 255, 120), Color3.fromRGB(40, 190, 80)
local QUEST_A, QUEST_B = Color3.fromRGB(255, 190, 90), Color3.fromRGB(235, 120, 40)
local QUEST_COLOR = Color3.fromRGB(255, 200, 90)
local STAR_COLOR = Color3.fromRGB(255, 221, 51)

type Quest = { Kind: string, Goal: number, Progress: number, Zone: number }

local function numAttr(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end

local function countList(owner: Player, name: string): number
	local raw = owner:GetAttribute(name)
	local n = 0
	if type(raw) == "string" then
		for _ in string.gmatch(raw, "%d+") do
			n += 1
		end
	end
	return n
end

-- "Kind:Goal:Progress:Zone;..." (Quests.luau)
local function readQuests(): { Quest }
	local out: { Quest } = {}
	local raw = player:GetAttribute("Quests")
	if type(raw) ~= "string" then
		return out
	end
	for piece in string.gmatch(raw, "[^;]+") do
		local kind, goal, progress, zone = string.match(piece, "^(%a+):(%d+):(%d+):(%d+)$")
		if kind and goal and progress and zone then
			table.insert(out, { Kind = kind, Goal = tonumber(goal) or 1, Progress = tonumber(progress) or 0, Zone = tonumber(zone) or 1 })
		end
	end
	return out
end

-- What a finished quest of this kind pays right now (the server pays with the same maths,
-- before boosts and passes).
local function questReward(kind: string): number
	local def = Formulas.questDef(kind)
	local zone = math.clamp(numAttr("BestZone", 1), 1, Config.Zones.Count)
	return Formulas.zoneWins(zone) * (if def then def.RewardPlants else 40)
end

local function pill(root: Frame, size: UDim2, a: Color3, b: Color3): (TextButton, UIGradient)
	local btn = Instance.new("TextButton")
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.Size = size
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.Parent = root
	Ui.corner(btn, 12)
	Ui.stroke(btn, 3, P.UiStroke, true)
	local gradient = Ui.gradient(btn, a, b, 90)
	return btn, gradient
end

----------------------------------------------------------------------
-- Free gift pill (top left, right of the Wins counter)
----------------------------------------------------------------------
local function buildGift(root: Frame)
	local btn, gradient = pill(root, UDim2.fromOffset(122, 44), GIFT_WAIT_A, GIFT_WAIT_B)
	btn.Name = "GiftPill"
	btn.AnchorPoint = Vector2.new(0.5, 0.5) -- the ready bob grows from the middle, clear of the line below
	btn.Position = UDim2.fromOffset(292 + 61, 12 + 22)
	-- with the 3D picture uploaded (Config.Icons.Gift) it sits on the left and the text loses its emoji
	local pictured = Config.Icons.Gift ~= ""
	local prefix = if pictured then "" else "🎁 "
	if pictured then
		Ui.icon(btn, "Gift", UDim2.fromOffset(36, 36), UDim2.fromOffset(4, 4))
	end
	local label = Ui.text(btn, { Text = "", Size = UDim2.new(1, if pictured then -46 else -10, 0, 30), Position = UDim2.fromOffset(if pictured then 41 else 5, 7), Stroke = 2.5 })
	local scale = Instance.new("UIScale")
	scale.Parent = btn
	local ready = false
	local pulse: Tween? = nil

	local function secondsLeft(): number
		return numAttr("GiftReadyAt", math.huge) - workspace:GetServerTimeNow()
	end

	local function refresh()
		local left = secondsLeft()
		local now = left <= 0
		if now ~= ready then
			ready = now
			gradient.Color = if now then ColorSequence.new(GIFT_READY_A, GIFT_READY_B) else ColorSequence.new(GIFT_WAIT_A, GIFT_WAIT_B)
			if pulse then
				pulse:Cancel()
				pulse = nil
			end
			scale.Scale = 1
			if now then
				-- a ready gift bobs so it is noticed without covering anything
				local t = TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.07 })
				pulse = t
				t:Play()
				Audio.play("Reward")
			end
		end
		label.Text = if now then prefix .. "OPEN!" elseif left == math.huge then prefix else prefix .. Formulas.clock(left)
	end

	btn.Activated:Connect(function()
		Audio.play("Click")
		if secondsLeft() <= 0 then
			Net.get(Net.ToServer.ClaimGift):FireServer()
		else
			Hud.banner("Free gift in " .. Formulas.clock(secondsLeft()), P.UiText, 32)
		end
	end)
	player:GetAttributeChangedSignal("GiftReadyAt"):Connect(refresh)
	task.spawn(function()
		while true do
			refresh()
			task.wait(0.5)
		end
	end)

	Net.get(Net.ToClient.Gift).OnClientEvent:Connect(function(_index: number, wins: number, extra: string)
		local sub = if type(extra) == "string" and extra ~= "" then "🎁 Free gift!  " .. extra else "🎁 Free gift!"
		Hud.banner("+" .. Formulas.short(wins) .. " Wins", STAR_COLOR, 46, sub)
		Audio.play("Gift")
		Effects.levelUp()
	end)
end

----------------------------------------------------------------------
-- Quest tracker (top right, left of the gear) and the quest panel
----------------------------------------------------------------------
type Row = { Title: TextLabel, Count: TextLabel, Fill: Frame, Reward: TextLabel, Holder: Frame }

local function progressBar(parent: Instance, position: UDim2, size: UDim2, zindex: number): Frame
	local back = Instance.new("Frame")
	back.Position = position
	back.Size = size
	back.BackgroundColor3 = P.UiBarBack
	back.ZIndex = zindex
	back.Parent = parent
	Ui.corner(back, 6)
	Ui.stroke(back, 2, P.UiStroke, true)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.ZIndex = zindex
	fill.Parent = back
	Ui.corner(fill, 6)
	Ui.gradient(fill, Color3.fromRGB(130, 245, 90), Color3.fromRGB(60, 190, 40), 90)
	return fill
end

local function buildQuests(root: Frame)
	-- tracker: the quest closest to done, always on screen
	local btn = pill(root, UDim2.fromOffset(340, 52), QUEST_A, QUEST_B)
	btn.Name = "QuestPill"
	btn.AnchorPoint = Vector2.new(1, 0)
	btn.Position = UDim2.new(1, -66, 0, 10)
	local trackFill = Instance.new("Frame")
	trackFill.BackgroundColor3 = Color3.new(1, 1, 1)
	trackFill.BackgroundTransparency = 0.55
	trackFill.Size = UDim2.fromScale(0, 1)
	trackFill.Parent = btn
	Ui.corner(trackFill, 12)
	-- two rows, so a long quest name keeps its full height: the goal, then the count
	local pictured = Config.Icons.Quests ~= ""
	local prefix = if pictured then "" else "📋 "
	local inset = if pictured then 50 else 8
	if pictured then
		Ui.icon(btn, "Quests", UDim2.fromOffset(42, 42), UDim2.fromOffset(5, 5), 2)
	end
	local trackText = Ui.text(btn, { Text = prefix .. "Quests", Size = UDim2.new(1, -inset - 8, 0, 25), Position = UDim2.fromOffset(inset, 2), Stroke = 2.5, ZIndex = 2 })
	local trackCount = Ui.text(btn, { Text = "", Size = UDim2.new(1, -inset - 8, 0, 22), Position = UDim2.fromOffset(inset, 27), Color = STAR_COLOR, Stroke = 2.5, ZIndex = 2 })

	-- panel: all quests, what they pay, the chest streak and the field stars
	local slots = Config.Quests.Slots
	local panel, body = Hud.panel("Quests", "📋", "Quick goals. Finish one and the reward is yours right away.", Vector2.new(520, 132 + slots * 82 + 64))
	local rows: { Row } = {}
	for i = 1, slots do
		local holder = Instance.new("Frame")
		holder.Position = UDim2.fromOffset(4, (i - 1) * 82)
		holder.Size = UDim2.new(1, -14, 0, 74)
		holder.BackgroundColor3 = P.UiCard
		holder.ZIndex = 12
		holder.Parent = body
		Ui.corner(holder, 8)
		Ui.stroke(holder, 2, QUEST_COLOR, true)
		local title = Ui.text(holder, { Text = "", Size = UDim2.new(1, -150, 0, 28), Position = UDim2.fromOffset(10, 6), Align = Enum.TextXAlignment.Left, Stroke = 2, ZIndex = 13 })
		local reward = Ui.text(holder, { Text = "", Size = UDim2.fromOffset(132, 26), Position = UDim2.new(1, -140, 0, 7), Align = Enum.TextXAlignment.Right,
			Color = STAR_COLOR, Stroke = 2, ZIndex = 13 })
		local fill = progressBar(holder, UDim2.fromOffset(10, 40), UDim2.new(1, -110, 0, 24), 13)
		local count = Ui.text(holder, { Text = "", Size = UDim2.fromOffset(84, 24), Position = UDim2.new(1, -92, 0, 40), Align = Enum.TextXAlignment.Right, Stroke = 2, ZIndex = 13 })
		rows[i] = { Title = title, Count = count, Fill = fill, Reward = reward, Holder = holder }
	end
	local chestLine = Ui.text(body, { Text = "", Size = UDim2.new(1, -14, 0, 26), Position = UDim2.fromOffset(4, slots * 82 + 2), Color = P.UiNextAxe, Stroke = 2, ZIndex = 12 })
	local starLine = Ui.text(body, { Text = "", Size = UDim2.new(1, -14, 0, 26), Position = UDim2.fromOffset(4, slots * 82 + 30), Color = STAR_COLOR, Stroke = 2, ZIndex = 12 })

	btn.Activated:Connect(function()
		Hud.toggle(panel)
	end)

	local function refresh()
		local quests = readQuests()
		-- tracker shows the one closest to done
		local best: Quest? = nil
		for _, q in quests do
			if not best or q.Progress / q.Goal > best.Progress / best.Goal then
				best = q
			end
		end
		if best then
			trackText.Text = prefix .. Formulas.questText(best.Kind, best.Goal, best.Zone)
			trackCount.Text = Formulas.short(best.Progress) .. "/" .. Formulas.short(best.Goal)
			TweenService:Create(trackFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(best.Progress / best.Goal, 0, 1), 1) }):Play()
		else
			trackText.Text = prefix .. "Quests"
			trackCount.Text = ""
			trackFill.Size = UDim2.fromScale(0, 1)
		end
		for i, row in rows do
			local q = quests[i]
			row.Holder.Visible = q ~= nil
			if q then
				row.Title.Text = Formulas.questText(q.Kind, q.Goal, q.Zone)
				row.Count.Text = Formulas.short(q.Progress) .. "/" .. Formulas.short(q.Goal)
				row.Reward.Text = "🏆 +" .. Formulas.short(questReward(q.Kind))
				row.Fill.Size = UDim2.fromScale(math.clamp(q.Progress / q.Goal, 0, 1), 1)
			end
		end
		local every = Config.Quests.ChestEvery
		local done = numAttr("QuestsDone", 0)
		chestLine.Text = string.format("🎁 Chest in %d more quest%s", every - done % every, if every - done % every == 1 then "" else "s")
		starLine.Text = string.format("⭐ Field stars: %d/%d", countList(player, "ZoneStars"), Config.Zones.Count)
	end
	for _, name in { "Quests", "QuestsDone", "ZoneStars", "BestZone" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	Net.get(Net.ToClient.Quest).OnClientEvent:Connect(function(text: string, wins: number, _done: number, chest: boolean)
		-- one banner: the reward on top, what was done underneath
		Hud.banner("QUEST DONE! +" .. Formulas.short(wins) .. (if chest then " + 🎁" else ""), QUEST_COLOR, 44, if type(text) == "string" then text else nil)
		Audio.play("QuestDone")
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			Effects.sparkle(hrp.Position, QUEST_COLOR, 40)
		end
	end)
end

----------------------------------------------------------------------
-- Field clears
----------------------------------------------------------------------
local function hookFieldClear()
	Net.get(Net.ToClient.FieldClear).OnClientEvent:Connect(function(zone: number, wins: number, first: boolean, stars: number)
		local name = Formulas.zoneName(if type(zone) == "number" then zone else 1)
		-- one banner that later pop-ups can't push off the screen
		if first then
			Hud.banner("⭐ FIELD CLEARED! ⭐", STAR_COLOR, 54, string.format("%s  +%s Wins  Star %d/%d", name, Formulas.short(wins), stars, Config.Zones.Count), true)
		else
			Hud.banner("FIELD CLEARED!", STAR_COLOR, 50, string.format("%s  +%s Wins", name, Formulas.short(wins)), true)
		end
		Audio.play("FieldClear")
		Effects.shockwave(STAR_COLOR, 70, 0.7)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			Effects.fireworks(hrp.Position)
		end
		if Effects.ShowShake then
			CameraRig.punch(Config.Juice.FovPunch)
			CameraRig.shake(Config.Juice.ShakeMega, 0.35)
		end
	end)
end

----------------------------------------------------------------------
-- Rank tag over every player's head: rebirths and field stars (everyone sees it)
----------------------------------------------------------------------
local function updateRankTags()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		if head then
			local rebirths = p:GetAttribute("Rebirths")
			local reb = if type(rebirths) == "number" then rebirths else 0
			local stars = countList(p, "ZoneStars")
			local tag = head:FindFirstChild("RankTag") :: BillboardGui?
			if reb <= 0 and stars <= 0 then
				if tag then
					tag:Destroy()
				end
				continue
			end
			if not tag then
				local gui = Instance.new("BillboardGui")
				gui.Name = "RankTag"
				gui.Size = UDim2.fromOffset(150, 30)
				gui.LightInfluence = 0
				gui.MaxDistance = 80
				gui.Adornee = head
				Ui.text(gui, { Text = "", Size = UDim2.fromScale(1, 1), Stroke = 2, Name = "Label" })
				gui.Parent = head
				tag = gui
			end
			local gui = tag :: BillboardGui
			-- sits above the VIP tag when there is one
			-- above the VIP tag when there is one, and above the Bonked stars (2.2) either way
			gui.StudsOffset = Vector3.new(0, if head:FindFirstChild("VipTag") then 3.5 else 3, 0)
			local label = gui:FindFirstChild("Label") :: TextLabel?
			if label then
				local parts = {}
				if reb > 0 then
					table.insert(parts, "🔄 " .. reb)
				end
				if stars > 0 then
					table.insert(parts, "⭐ " .. stars)
				end
				label.Text = table.concat(parts, "   ")
				label.TextColor3 = if reb > 0 then P.UiRebirth else STAR_COLOR
			end
		end
	end
end

function Goals.start()
	local root = Hud.root()
	buildGift(root)
	buildQuests(root)
	hookFieldClear()
	task.spawn(function()
		while true do
			pcall(updateRankTags)
			task.wait(2)
		end
	end)
end

return Goals
