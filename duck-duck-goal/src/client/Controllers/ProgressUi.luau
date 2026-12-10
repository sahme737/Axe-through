--!strict
-- Meta progression screens (docs/SPEC_WAVE2.md sections 7, 9, 10, 11): the level bar and meta strip
-- on the Home main screen (QUESTS, STREAK, DUCKS, BOARD, the Golden Ball chip, "Server champ!"),
-- the panels behind them (daily quests with a reroll, the 7-day streak calendar, the earned duck
-- collection, the weekly board), queued meta toasts and the level-up / tier-up cards.
-- Kids rule: nothing pops up mid-play. In a match, toasts wait for Goal / Replay / Results and the
-- cards wait for the Results podium (Results calls ProgressUi.flushCards) or the trip home.
-- Shows server state only (Player attributes Level, XpInto, XpNeed, StreakCount, Crown, RankTier,
-- RankPoints, Owned; the ProgressUpdate and LevelUp remotes) and sends Progress requests
-- ("Reroll", slot / "Board"), rate-limited here and validated on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local Net = require(Shared:WaitForChild("Net"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Input = require(script.Parent:WaitForChild("Input"))

local P = Config.Home.Progress
local HC = Config.Home
local WHITE = UiKit.WHITE
local NAVY = HC.Navy
local player = Players.LocalPlayer
local TAP = Config.Hud.TapMin -- smallest touch target in layout px at the touch UIScale floor

local ProgressUi = {}

type Dict = { [string]: any }

local gui: ScreenGui? = nil
local stage: Frame
local shade: Frame
local panelHost: Frame
local chip: Frame
local chipText: TextLabel
local cardHost: Frame
local progressRemote: RemoteEvent? = nil
local matchInfo: Configuration? = nil

local data: Dict = {} -- the latest ProgressUpdate, merged
local gotFirst = false
local chips: { string } = {}
local cards: { { Title: string, Lines: { string }, Colors: { Color3 }, Sound: string } } = {}
local cardShowing = false
local podiumOpen = false -- the Results podium is up (set by flushCards, cleared when Results ends)
local panelOpen: string? = nil
local refreshers: { () -> () } = {} -- strip and open-panel refreshers
local lastSends: { number } = {}

----------------------------------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------------------------------

local function num(v: unknown): number
	return if type(v) == "number" then v else 0
end

local function currency(): string
	local name = (Config.Shop :: any).CurrencyName
	return if type(name) == "string" and name ~= "" then name else "Splash Coins"
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function clock(secs: number): string
	secs = math.max(0, math.floor(secs))
	local h = secs // 3600
	local m = (secs % 3600) // 60
	local s = secs % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

-- a short label with the shared text style; sized by the caller
local function text(parent: Instance, t: string, font: Font, size: number, preset: string?): TextLabel
	local l = UiKit.label(parent, t, font, math.max(size, Config.Hud.MinTextSize), WHITE)
	if preset then
		UiKit.fx(l, preset)
	end
	return l
end

local function send(action: string, arg: unknown?): boolean
	local remote = progressRemote
	if not remote then
		return false
	end
	local t = os.clock()
	for i = #lastSends, 1, -1 do
		if t - lastSends[i] > 1 then
			table.remove(lastSends, i)
		end
	end
	if #lastSends >= P.RequestsPerSecond then
		return false
	end
	table.insert(lastSends, t)
	remote:FireServer(action, arg)
	return true
end

local function refreshAll()
	for _, f in refreshers do
		f()
	end
end

-- Can a meta toast or card show now? Not mid-play: only on Home or while the match is paused for a
-- goal, the replay or the results.
local function metaWindow(): boolean
	if player:GetAttribute("InMatch") ~= true then
		return true
	end
	local m = matchInfo
	local st = m and m:GetAttribute("State")
	return st == "Goal" or st == "Replay" or st == "Results"
end

----------------------------------------------------------------------------------------------------
-- Payload readers (every field optional; Config.Quests / Config.Streak are the server's tables)
----------------------------------------------------------------------------------------------------

type Quest = { Id: string, Text: string, Tier: string, Progress: number, Target: number, Done: boolean }

local function questDef(id: string): Dict?
	local Q = (Config :: any).Quests
	if type(Q) ~= "table" then
		return nil
	end
	for _, key in { "List", "Defs", "Pool" } do
		local list = Q[key]
		if type(list) == "table" then
			for k, def in list do
				if type(def) == "table" and (def.Id == id or k == id) then
					return def
				end
			end
		end
	end
	local direct = Q[id]
	return if type(direct) == "table" then direct else nil
end

local function quests(): ({ Quest }, boolean)
	local q = data.Quests
	local list: any = nil
	local rerolled = false
	if type(q) == "table" then
		list = if type(q.List) == "table" then q.List else q
		rerolled = q.Rerolled == true
	end
	local out: { Quest } = {}
	if type(list) ~= "table" then
		return out, rerolled
	end
	for _, e in ipairs(list) do
		if type(e) == "table" and type(e.Id) == "string" then
			local def = questDef(e.Id)
			local target = num(e.Target)
			if target <= 0 and def then
				target = num(def.Target)
			end
			local tier = if type(e.Tier) == "string" then e.Tier elseif def and type(def.Tier) == "string" then def.Tier else ""
			local label = if type(e.Text) == "string"
				then e.Text
				elseif def and type(def.Text) == "string" then def.Text
				else (P.QuestText[e.Id] or e.Id)
			table.insert(out, {
				Id = e.Id,
				Text = label,
				Tier = tier,
				Progress = num(e.Progress),
				Target = math.max(1, target),
				Done = e.Done == true,
			})
		end
	end
	return out, rerolled
end

local function questById(id: string): string
	for _, q in (quests()) do
		if q.Id == id then
			return q.Text
		end
	end
	local def = questDef(id)
	if def and type(def.Text) == "string" then
		return def.Text
	end
	return P.QuestText[id] or id
end

local function streak(): (number, number, boolean)
	local s = data.Streak
	local count = num(player:GetAttribute("StreakCount"))
	local cycles = 0
	local today = false
	if type(s) == "table" then
		if type(s.Count) == "number" then
			count = s.Count
		end
		cycles = num(s.Cycles)
		today = s.Today == true
	end
	return math.clamp(count, 0, 7), cycles, today
end

local function streakReward(day: number, cycles: number): string
	local S = (Config :: any).Streak
	if type(S) == "table" and type(S.Rewards) == "table" then
		local r = S.Rewards[day]
		if type(r) == "table" then
			local laterCycle = cycles > 0 and type(r.Later) == "table"
			local use = if laterCycle then r.Later else r
			if type(use.Text) == "string" then
				return use.Text
			end
		end
	end
	local t = P.StreakRewards[day] or ""
	return (string.gsub(t, "coins", currency()))
end

-- Items the server names as rewards / unlocks: "+50 Splash Coins", "Cowboy Hat".
local function rewardText(r: unknown): string?
	if type(r) ~= "table" then
		return nil
	end
	local e = r :: Dict
	local kind = e.Kind
	if kind == "Bread" or kind == "Coins" then
		return string.format("+%d %s", num(e.Amount), currency())
	elseif kind == "Xp" or kind == "XP" then
		return string.format("+%d XP", num(e.Amount))
	elseif kind == "Unlock" and e.Id == "Ranked" then
		return "🏆 Ranked unlocked!"
	end
	local item = Catalog.get(e.Id)
	if item then
		return item.Icon .. " " .. item.Name
	end
	if type(e.Id) == "string" then
		return e.Id
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Toast chip (top-left) and cards
----------------------------------------------------------------------------------------------------

local chipRunning = false
local function runChips()
	if chipRunning then
		return
	end
	chipRunning = true
	task.spawn(function()
		while #chips > 0 do
			while not metaWindow() do
				task.wait(0.25)
			end
			local t = table.remove(chips, 1)
			if t then
				chipText.Text = t
				-- in Results the top-left belongs to the XP panel and the bottom to PLAY AGAIN / HOME:
				-- the chip goes top-centre, over the title band
				local m = matchInfo
				local results = m ~= nil and m:GetAttribute("State") == "Results" and player:GetAttribute("InMatch") == true
				chip.AnchorPoint = if results then Vector2.new(0.5, 0) else Vector2.zero
				chip.Position = if results then UDim2.new(0.5, 0, 0, 6) else UDim2.fromOffset(16, 150)
				chip.Visible = true
				local sc = chip:FindFirstChildOfClass("UIScale")
				if sc then
					UiKit.popIn(sc)
				end
				local shown = 0
				while shown < P.ChipSeconds do
					shown += task.wait(0.1)
					if not metaWindow() then
						break -- play resumed: put it away (the rest wait)
					end
				end
				chip.Visible = false
				task.wait(0.15)
			end
		end
		chipRunning = false
	end)
end

local function queueChip(t: string, sound: string?)
	table.insert(chips, t)
	if sound then
		task.spawn(function()
			while not metaWindow() do
				task.wait(0.25)
			end
			Audio.play(sound)
		end)
	end
	if gui then
		runChips()
	end
end

local function showNextCard()
	if cardShowing or #cards == 0 or not gui then
		return
	end
	local c = table.remove(cards, 1)
	if not c then
		return
	end
	cardShowing = true
	Audio.play(c.Sound)
	local card = UiKit.frame(cardHost, UDim2.fromOffset(460, 150 + 34 * #c.Lines), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), WHITE)
	card.Active = true
	UiKit.corner(card, UDim.new(0, 28))
	UiKit.gradient(card, c.Colors[1], c.Colors[2])
	UiKit.borderStroke(card, WHITE, 4)
	local sc = Instance.new("UIScale")
	sc.Parent = card
	UiKit.popIn(sc)
	local title = text(card, c.Title, UiKit.LOGO, 56)
	title.Size = UDim2.new(1, -30, 0, 70)
	title.Position = UDim2.fromOffset(15, 18)
	UiKit.fit(title, 56)
	UiKit.fx(title, "Title", { thickness = 4 })
	TextFx.shine(title, 0.6)
	for i, line in c.Lines do
		local l = text(card, line, UiKit.BOLD, 24, "Label")
		l.Size = UDim2.new(1, -30, 0, 32)
		l.Position = UDim2.fromOffset(15, 92 + 34 * (i - 1))
	end
	local hint = text(card, if Input.Touch then "Tap to continue" else "Click to continue", UiKit.BOLD, 16, "Small")
	hint.Size = UDim2.new(1, 0, 0, 22)
	hint.Position = UDim2.new(0, 0, 1, -34)
	local done = false
	local function close()
		if done then
			return
		end
		done = true
		TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.delay(0.22, function()
			card:Destroy()
			cardShowing = false
			showNextCard()
		end)
	end
	card.InputBegan:Connect(function(io: InputObject)
		local t = io.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			close()
		end
	end)
	task.delay(P.CardSeconds, close)
end

local function queueCard(title: string, lines: { string }, colors: { Color3 }, sound: string)
	table.insert(cards, { Title = title, Lines = lines, Colors = colors, Sound = sound })
	-- on Home (no match) a card can show at once; in a match it waits for the Results podium
	if player:GetAttribute("InMatch") ~= true or podiumOpen then
		showNextCard()
	end
end

-- Results calls this when its podium section starts (cards never show mid-play).
function ProgressUi.flushCards()
	podiumOpen = true
	if metaWindow() then
		showNextCard()
	end
end

function ProgressUi.pending(): number
	return #cards
end

----------------------------------------------------------------------------------------------------
-- Panels
----------------------------------------------------------------------------------------------------

local panels: { [string]: { Root: Frame, Refresh: () -> (), OnOpen: (() -> ())? } } = {}

local function closePanel()
	local name = panelOpen
	panelOpen = nil
	shade.Visible = false
	if name then
		local p = panels[name]
		if p then
			p.Root.Visible = false
		end
	end
end

function ProgressUi.open(name: string)
	local p = panels[name]
	if not p or not gui then
		return
	end
	if panelOpen then
		closePanel()
	end
	Audio.play("UiClick")
	panelOpen = name
	shade.Visible = true
	p.Root.Visible = true
	local sc = p.Root:FindFirstChildOfClass("UIScale")
	if sc then
		sc.Scale = 0.9
		TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	if p.OnOpen then
		p.OnOpen()
	end
	p.Refresh()
end

local function newPanel(name: string, title: string, colors: { Color3 }, refresh: () -> (), onOpen: (() -> ())?): Frame
	local root = UiKit.frame(panelHost, UDim2.fromOffset(820, 540), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), HC.Glass, 0.04)
	root.Name = name
	root.Visible = false
	root.Active = true
	UiKit.corner(root, UDim.new(0, 28))
	UiKit.borderStroke(root, colors[1], 4)
	local sc = Instance.new("UIScale")
	sc.Parent = root
	local band = UiKit.frame(root, UDim2.new(1, 0, 0, 84), UDim2.new(), nil, WHITE)
	UiKit.corner(band, UDim.new(0, 28))
	UiKit.gradient(band, colors[1], colors[2])
	local t = text(band, title, UiKit.LOGO, 44)
	t.Size = UDim2.new(1, -140, 1, -8)
	t.Position = UDim2.fromOffset(28, 4)
	t.TextXAlignment = Enum.TextXAlignment.Left
	UiKit.fx(t, "Title", { thickness = 3 })
	local close = UiKit.chunky(band, "✕", UDim2.fromOffset(TAP, TAP), { Color3.fromRGB(255, 120, 130), Color3.fromRGB(220, 60, 80) }, 30, { Depth = 5 })
	close.Holder.AnchorPoint = Vector2.new(1, 0.5)
	close.Holder.Position = UDim2.new(1, -14, 0.5, 0)
	close.Root.Activated:Connect(function()
		Audio.play("UiClick")
		closePanel()
	end)
	local content = UiKit.frame(root, UDim2.new(1, -40, 1, -108), UDim2.fromOffset(20, 96), nil, nil, 1)
	content.Name = "Content"
	panels[name] = { Root = root, Refresh = refresh, OnOpen = onOpen }
	return content
end

-- a horizontal progress bar; returns the fill
local function bar(parent: Instance, size: UDim2, pos: UDim2, colors: { Color3 }): Frame
	local back = UiKit.frame(parent, size, pos, nil, P.BarBack, 0.1)
	UiKit.corner(back, UDim.new(0.5, 0))
	UiKit.borderStroke(back, WHITE, 2, 0.5)
	local fill = UiKit.frame(back, UDim2.fromScale(0, 1), UDim2.new(), nil, WHITE)
	fill.Name = "Fill"
	UiKit.corner(fill, UDim.new(0.5, 0))
	UiKit.gradient(fill, colors[1], colors[2])
	return fill
end

local function buildQuests()
	local rows: { { Root: Frame, Pill: Frame, Tier: TextLabel, Text: TextLabel, Fill: Frame, Count: TextLabel, Reward: TextLabel, Reroll: UiKit.Chunky, Tick: TextLabel } } = {}
	local footer: TextLabel
	local function refresh()
		local list, rerolled = quests()
		local allDone = #list > 0
		for i, r in rows do
			local q = list[i]
			r.Root.Visible = q ~= nil
			if q then
				r.Tier.Text = string.upper(q.Tier ~= "" and q.Tier or "Quest")
				r.Pill.BackgroundColor3 = P.Tiers[q.Tier] or P.Tiers.Easy
				r.Text.Text = q.Text
				local frac = math.clamp(q.Progress / q.Target, 0, 1)
				r.Fill.Size = UDim2.fromScale(if q.Done then 1 else frac, 1)
				r.Count.Text = if q.Done then "DONE!" else string.format("%d / %d", math.min(q.Progress, q.Target), q.Target)
				local reward = P.QuestReward[q.Tier]
				r.Reward.Text = if reward then reward .. " " .. currency() else ""
				r.Reroll.Holder.Visible = not rerolled and not q.Done
				r.Tick.Visible = q.Done
				if not q.Done then
					allDone = false
				end
			end
		end
		-- new quests at 00:00 UTC
		local t = now()
		local left = 86400 - (t % 86400)
		footer.Text = string.format(
			"%sOne free reroll a day.  New quests in %s",
			if allDone then "All three done: +50 XP!   " elseif #list > 0 then "Finish all three for +50 XP.   " else "",
			clock(left)
		)
		if #list == 0 then
			footer.Text = "Quests load after your first match. " .. footer.Text
		end
	end
	local content = newPanel("Quests", "DAILY QUESTS", P.Quests, refresh)
	for i = 1, 3 do
		local row = UiKit.frame(content, UDim2.new(1, 0, 0, 112), UDim2.fromOffset(0, (i - 1) * 124), nil, WHITE, 0.9)
		UiKit.corner(row, UDim.new(0, 20))
		UiKit.borderStroke(row, WHITE, 2, 0.6)
		local tierPill = UiKit.frame(row, UDim2.fromOffset(110, 32), UDim2.fromOffset(16, 14), nil, P.Tiers.Easy)
		UiKit.corner(tierPill, UDim.new(0.5, 0))
		local tier = text(tierPill, "EASY", UiKit.HEAVY, 17)
		tier.Size = UDim2.fromScale(1, 1)
		local qt = text(row, "", UiKit.BOLD, 24, "Label")
		qt.Size = UDim2.new(1, -330, 0, 32)
		qt.Position = UDim2.fromOffset(140, 12)
		qt.TextXAlignment = Enum.TextXAlignment.Left
		local fill = bar(row, UDim2.new(1, -330, 0, 26), UDim2.fromOffset(140, 56), P.Bar)
		local count = text(row, "", UiKit.HEAVY, 18, "Label")
		count.Size = UDim2.new(1, -330, 0, 26)
		count.Position = UDim2.fromOffset(140, 56)
		count.ZIndex = 4
		local reward = text(row, "", UiKit.BOLD, 17, "Small")
		reward.Size = UDim2.fromOffset(120, 50)
		reward.Position = UDim2.fromOffset(12, 54)
		reward.TextWrapped = true
		local reroll = UiKit.chunky(row, "REROLL", UDim2.fromOffset(160, TAP + 6), P.Board, 22, { Icon = "🔄", Depth = 6 })
		reroll.Holder.AnchorPoint = Vector2.new(1, 0.5)
		reroll.Holder.Position = UDim2.new(1, -16, 0.5, 0)
		local slot = i
		reroll.Root.Activated:Connect(function()
			if send("Reroll", slot) then
				Audio.play("UiClick")
			end
		end)
		local tick = text(row, "✅", UiKit.BOLD, 48)
		tick.Size = UDim2.fromOffset(80, 80)
		tick.AnchorPoint = Vector2.new(1, 0.5)
		tick.Position = UDim2.new(1, -60, 0.5, 0)
		tick.Visible = false
		table.insert(rows, { Root = row, Pill = tierPill, Tier = tier, Text = qt, Fill = fill, Count = count, Reward = reward, Reroll = reroll, Tick = tick })
	end
	footer = text(content, "", UiKit.BOLD, 18, "Small")
	footer.Size = UDim2.new(1, 0, 0, 40)
	footer.Position = UDim2.new(0, 0, 1, -40)
	footer.TextWrapped = true
	table.insert(refreshers, function()
		if panelOpen == "Quests" then
			refresh()
		end
	end)
end

local function buildStreak()
	local cells: { { Root: Frame, Mark: TextLabel, Reward: TextLabel, Stroke: UIStroke } } = {}
	local info: TextLabel
	local function refresh()
		local count, cycles, today = streak()
		for i, c in cells do
			local done = i <= count
			local next = i == count + 1 and not today
			c.Root.BackgroundTransparency = if done then 0.05 else 0.7
			c.Mark.Text = if done then "✅" elseif next then "⭐" else "🔒"
			c.Reward.Text = streakReward(i, cycles)
			c.Stroke.Color = if next then HC.Gold[1] else WHITE
			c.Stroke.Thickness = if next then 5 else 2
		end
		info.Text = string.format(
			"%s  Missed a day? Your streak just waits for you: it never resets.%s",
			if today then "Today counted!" else "Finish a match today to count it.",
			if cycles > 0 then string.format("  Weeks done: %d", cycles) else ""
		)
	end
	local content = newPanel("Streak", "7-DAY STREAK", P.Streak, refresh)
	local w = 104
	local gap = (780 - 7 * w) / 6
	for i = 1, 7 do
		local cell = UiKit.frame(content, UDim2.fromOffset(w, 250), UDim2.fromOffset((i - 1) * (w + gap), 20), nil, P.Streak[2], 0.7)
		UiKit.corner(cell, UDim.new(0, 18))
		local st = UiKit.borderStroke(cell, WHITE, 2)
		local day = text(cell, "DAY " .. i, UiKit.HEAVY, 20, "Label")
		day.Size = UDim2.new(1, 0, 0, 34)
		day.Position = UDim2.fromOffset(0, 10)
		local mark = text(cell, "🔒", UiKit.BOLD, 44)
		mark.Size = UDim2.new(1, 0, 0, 70)
		mark.Position = UDim2.fromOffset(0, 50)
		local reward = text(cell, "", UiKit.BOLD, 17, "Small")
		reward.Size = UDim2.new(1, -10, 0, 100)
		reward.Position = UDim2.fromOffset(5, 130)
		reward.TextWrapped = true
		reward.TextYAlignment = Enum.TextYAlignment.Top
		table.insert(cells, { Root = cell, Mark = mark, Reward = reward, Stroke = st })
	end
	info = text(content, "", UiKit.BOLD, 19, "Small")
	info.Size = UDim2.new(1, 0, 0, 90)
	info.Position = UDim2.fromOffset(0, 300)
	info.TextWrapped = true
	table.insert(refreshers, function()
		if panelOpen == "Streak" then
			refresh()
		end
	end)
end

type DuckEntry = { Id: string, Name: string, Milestone: string, Color: Color3, Finish: DuckModel.Finish? }

-- earned ducks: Catalog items flagged Earned win; the Config fallback list fills the rest
local function collectionList(): { DuckEntry }
	local out: { DuckEntry } = {}
	local seen: { [string]: boolean } = {}
	local fallback: { [string]: { Id: string, Name: string, Milestone: string, Color: Color3 } } = {}
	for _, e in P.Collection do
		fallback[e.Id] = e
	end
	for _, item in Catalog.ofKind("Color") do
		local it = item :: any
		if it.Earned == true then
			local fb = fallback[item.Id]
			local finish: DuckModel.Finish? = nil
			if item.Material or item.Reflectance then
				finish = { Material = item.Material, Reflectance = item.Reflectance }
			end
			table.insert(out, {
				Id = item.Id,
				Name = item.Name,
				Milestone = if type(it.Milestone) == "string" then it.Milestone elseif fb then fb.Milestone else "",
				Color = item.Color or (if fb then fb.Color else WHITE),
				Finish = finish,
			})
			seen[item.Id] = true
		end
	end
	for _, e in P.Collection do
		if not seen[e.Id] then
			table.insert(out, { Id = e.Id, Name = e.Name, Milestone = e.Milestone, Color = e.Color, Finish = nil })
		end
	end
	return out
end

local function duckViewport(parent: Instance, entry: DuckEntry, size: Vector2): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromOffset(size.X, size.Y)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(200, 200, 210)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = parent
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Anchored = true
	root.Transparency = 1
	root.Size = Vector3.one * (Config.Duck.Radius * 2)
	root.Parent = model
	model.PrimaryPart = root
	DuckModel.build(model, root, entry.Color, "None", entry.Finish)
	model:PivotTo(CFrame.Angles(0, math.rad(200), 0))
	model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.6, -9.5), Vector3.new(0, 0.6, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

local function buildCollection()
	local scroll: ScrollingFrame
	local built = false
	local cells: { { Id: string, Vp: ViewportFrame, Lock: TextLabel, Sub: TextLabel, Milestone: string } } = {}
	local header: TextLabel
	local function refresh()
		local owned = Catalog.parseOwned(player:GetAttribute("Owned"))
		local col = data.Collection
		local have = 0
		for _, c in cells do
			local prog0 = if type(col) == "table" then col[c.Id] else nil
			local got = owned[c.Id] == true or (type(prog0) == "table" and prog0.Owned == true)
			if got then
				have += 1
			end
			-- locked ducks are silhouettes
			c.Vp.ImageColor3 = if got then WHITE else Color3.fromRGB(20, 24, 48)
			c.Lock.Visible = not got
			local prog = if type(col) == "table" then col[c.Id] else nil
			if got then
				c.Sub.Text = "Unlocked!"
			elseif type(prog) == "table" and type(prog.Text) == "string" and prog.Text ~= "" then
				c.Sub.Text = prog.Text
			elseif type(prog) == "table" and num(prog.Target) > 0 then
				c.Sub.Text = string.format("%s  (%d/%d)", c.Milestone, math.min(num(prog.Progress), num(prog.Target)), num(prog.Target))
			else
				c.Sub.Text = c.Milestone
			end
		end
		header.Text = string.format("%d / %d earned. Never sold, never random: play to unlock them.", have, #cells)
	end
	local function build()
		if built then
			return
		end
		built = true
		local list = collectionList()
		local cols = 4
		local cw, ch, gap = 182, 200, 10
		for i, e in list do
			local x = (i - 1) % cols
			local y = (i - 1) // cols
			local cell = UiKit.frame(scroll, UDim2.fromOffset(cw, ch), UDim2.fromOffset(x * (cw + gap), y * (ch + gap)), nil, WHITE, 0.88)
			UiKit.corner(cell, UDim.new(0, 18))
			UiKit.borderStroke(cell, WHITE, 2, 0.6)
			local vp = duckViewport(cell, e, Vector2.new(cw, 110))
			local lock = text(cell, "🔒", UiKit.BOLD, 34)
			lock.Size = UDim2.fromOffset(cw, 110)
			lock.ZIndex = 3
			local name = text(cell, e.Name, UiKit.HEAVY, 20, "Label")
			name.Size = UDim2.new(1, -8, 0, 26)
			name.Position = UDim2.fromOffset(4, 110)
			local sub = text(cell, e.Milestone, UiKit.BOLD, 16, "Small")
			sub.Size = UDim2.new(1, -12, 0, 60)
			sub.Position = UDim2.fromOffset(6, 136)
			sub.TextWrapped = true
			sub.TextYAlignment = Enum.TextYAlignment.Top
			table.insert(cells, { Id = e.Id, Vp = vp, Lock = lock, Sub = sub, Milestone = e.Milestone })
		end
		local rows = math.ceil(#list / cols)
		scroll.CanvasSize = UDim2.fromOffset(0, rows * (ch + gap))
	end
	local content = newPanel("Collection", "DUCK COLLECTION", P.CollectionColors, refresh, build)
	header = text(content, "", UiKit.BOLD, 18, "Small")
	header.Size = UDim2.new(1, 0, 0, 26)
	scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, 0, 1, -34)
	scroll.Position = UDim2.fromOffset(0, 34)
	scroll.ScrollBarThickness = 8
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = content
	table.insert(refreshers, function()
		if panelOpen == "Collection" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("Owned"):Connect(function()
		if panelOpen == "Collection" then
			refresh()
		end
	end)
end

local function buildBoard()
	local scroll: ScrollingFrame
	local status: TextLabel
	local you: TextLabel
	local rowPool: { Frame } = {}
	local asked = 0
	local function row(i: number): Frame
		local r = rowPool[i]
		if r then
			return r
		end
		local f = UiKit.frame(scroll, UDim2.new(1, -14, 0, 40), UDim2.fromOffset(0, (i - 1) * 44), nil, WHITE, if i % 2 == 0 then 0.94 else 0.88)
		UiKit.corner(f, UDim.new(0, 12))
		local rank = text(f, "", UiKit.HEAVY, 20, "Label")
		rank.Name = "Rank"
		rank.Size = UDim2.fromOffset(70, 40)
		local name = text(f, "", UiKit.BOLD, 20, "Label")
		name.Name = "PlayerName"
		name.Size = UDim2.new(1, -230, 1, 0)
		name.Position = UDim2.fromOffset(76, 0)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local xp = text(f, "", UiKit.HEAVY, 20, "Label")
		xp.Name = "Xp"
		xp.Size = UDim2.fromOffset(140, 40)
		xp.Position = UDim2.new(1, -150, 0, 0)
		xp.TextXAlignment = Enum.TextXAlignment.Right
		rowPool[i] = f
		return f
	end
	local function refresh()
		local b = data.Board
		local top = if type(b) == "table" and type(b.Top) == "table" then b.Top else nil
		if type(b) == "table" and b.Ok == false or (top == nil and asked > 0 and os.clock() - asked > P.BoardTimeout) then
			status.Text = P.BoardResting
			status.Visible = true
		elseif top == nil then
			status.Text = "Loading the board..."
			status.Visible = true
		else
			status.Visible = #top == 0
			status.Text = "No scores yet this week. Be the first!"
		end
		local n = 0
		if top then
			for i, e in ipairs(top) do
				if type(e) == "table" and i <= 50 then
					n = i
					local r = row(i)
					r.Visible = true
					local medal = if i == 1 then "🥇" elseif i == 2 then "🥈" elseif i == 3 then "🥉" else "#" .. i;
					(r :: any).Rank.Text = medal;
					(r :: any).PlayerName.Text = if type(e.Name) == "string" then e.Name else "?";
					(r :: any).Xp.Text = string.format("%d XP", num(e.Xp))
				end
			end
		end
		for i = n + 1, #rowPool do
			rowPool[i].Visible = false
		end
		scroll.CanvasSize = UDim2.fromOffset(0, n * 44)
		local rank = if type(b) == "table" then b.You else nil
		local yx = if type(b) == "table" then num(b.YouXp) else 0
		you.Text = if type(rank) == "number" and rank > 0
			then string.format("You: #%d  ·  %d XP this week", rank, yx)
			else "Play a match to get on this week's board!"
	end
	local content = newPanel("Board", "WEEKLY BOARD", P.Board, refresh, function()
		asked = os.clock()
		send("Board", nil)
		task.delay(P.BoardTimeout + 0.1, function()
			if panelOpen == "Board" then
				refresh()
			end
		end)
	end)
	scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, 0, 1, -54)
	scroll.ScrollBarThickness = 8
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.Parent = content
	status = text(content, "", UiKit.BOLD, 22, "Label")
	status.Size = UDim2.new(1, 0, 0, 60)
	status.Position = UDim2.fromOffset(0, 120)
	you = text(content, "", UiKit.HEAVY, 22, "Label")
	you.Size = UDim2.new(1, 0, 0, 44)
	you.Position = UDim2.new(0, 0, 1, -44)
	table.insert(refreshers, function()
		if panelOpen == "Board" then
			refresh()
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Golden Ball schedule (UTC, worked out like the server: every EveryHours on the hour for
-- WindowMinutes, plus Saturday / Sunday WeekendStartHour-WeekendEndHour)
----------------------------------------------------------------------------------------------------

local function goldenSetting(key: string): number
	local G = (Config :: any).GoldenBall
	local v = if type(G) == "table" then G[key] else nil
	return if type(v) == "number" then v else (P.Golden :: any)[key]
end

-- live?, seconds until it starts (0 when live)
function ProgressUi.goldenStatus(t: number): (boolean, number)
	t = math.floor(t)
	local every = goldenSetting("EveryHours") * 3600
	local window = goldenSetting("WindowMinutes") * 60
	local ws, we = goldenSetting("WeekendStartHour"), goldenSetting("WeekendEndHour")
	local secOfDay = t % 86400
	local midnight = t - secOfDay
	local d = os.date("!*t", t)
	local weekend = d.wday == 1 or d.wday == 7
	local into = secOfDay % every
	if into < window or (weekend and secOfDay >= ws * 3600 and secOfDay < we * 3600) then
		return true, 0
	end
	local nextStart = t - into + every
	for k = 0, 7 do
		local day = midnight + k * 86400
		local wd = os.date("!*t", day).wday
		if wd == 1 or wd == 7 then
			local start = day + ws * 3600
			if start > t and start < nextStart then
				nextStart = start
			end
		end
	end
	return false, nextStart - t
end

----------------------------------------------------------------------------------------------------
-- Home: the meta strip on the Main screen
----------------------------------------------------------------------------------------------------

-- Builds the level bar, the QUESTS / STREAK / DUCKS / BOARD buttons and the Golden Ball and champ
-- chips into the Main screen's group (right of the logo, clear of PLAY and the duck).
function ProgressUi.mountHome(parent: GuiObject, homeStage: Frame)
	local pos = P.StripPos
	local W = 444
	-- right of the logo (which shrinks with the screen height, like Home's fitHeight), left of the
	-- shop counter; shrinks a little on narrow screens, never below 0.8 so the buttons stay >= 44 pt
	local BH = math.max(P.StripButtonHeight, TAP + 12) -- strip buttons: >= 44 pt even at the 0.8 shrink
	local meta = UiKit.frame(parent, UDim2.fromOffset(W, 166 + BH), UDim2.fromOffset(pos.X, pos.Y), nil, nil, 1)
	meta.Name = "Meta"
	local metaScale = Instance.new("UIScale")
	metaScale.Parent = meta
	local chipRowRef: Frame? = nil
	local chipRowShown = true
	local function place()
		local sw = homeStage.Size.X.Offset
		local sh = homeStage.Size.Y.Offset
		local logoScale = math.clamp(sh / 660, 0.78, 1)
		local x = math.min(pos.X, 34 + 346 * logoScale + 12)
		local room = sw - x - P.CounterRoom
		metaScale.Scale = math.clamp(room / W, 0.8, 1)
		meta.Position = UDim2.fromOffset(x, pos.Y)
		-- on short screens (narrow phones) the chip row reaches down into the PLAY / INVITE stack:
		-- leave it out there (the strip's own buttons stay)
		chipRowShown = sh >= P.ChipRowMinHeight
		local row = chipRowRef
		if row then
			row.Visible = chipRowShown
		end
	end
	place()
	homeStage:GetPropertyChangedSignal("Size"):Connect(place)
	local strip = UiKit.frame(meta, UDim2.fromOffset(W, 94 + BH), UDim2.new(), nil, HC.Glass, HC.GlassTransparency)
	strip.Name = "MetaStrip"
	UiKit.corner(strip, UDim.new(0, 22))
	UiKit.borderStroke(strip, WHITE, 2, 0.6)
	-- level badge, bar, numbers
	local badge = UiKit.frame(strip, UDim2.fromOffset(64, 64), UDim2.fromOffset(12, 10), nil, WHITE)
	UiKit.corner(badge, UDim.new(0.5, 0))
	UiKit.gradient(badge, HC.Gold[1], HC.Gold[2])
	UiKit.borderStroke(badge, WHITE, 3)
	local lvSmall = text(badge, "LV", UiKit.HEAVY, 15)
	lvSmall.Size = UDim2.new(1, 0, 0, 18)
	lvSmall.Position = UDim2.fromOffset(0, 6)
	local lv = text(badge, "1", UiKit.LOGO, 30)
	lv.Size = UDim2.new(1, 0, 0, 34)
	lv.Position = UDim2.fromOffset(0, 22)
	UiKit.fx(lv, "Title", { thickness = 2 })
	local levelName = text(strip, "LEVEL 1", UiKit.LOGO, 24, "Title")
	levelName.Size = UDim2.fromOffset(180, 28)
	levelName.Position = UDim2.fromOffset(88, 8)
	levelName.TextXAlignment = Enum.TextXAlignment.Left
	local xpText = text(strip, "", UiKit.BOLD, 17, "Small")
	xpText.Size = UDim2.fromOffset(160, 28)
	xpText.Position = UDim2.new(1, -172, 0, 8)
	xpText.TextXAlignment = Enum.TextXAlignment.Right
	local fill = bar(strip, UDim2.new(1, -102, 0, 22), UDim2.fromOffset(88, 44), P.Bar)

	local function button(label: string, colors: { Color3 }, x: number, open: string): UiKit.Chunky
		local b = UiKit.chunky(strip, label, UDim2.fromOffset(100, BH), colors, 20, { Sub = " ", Depth = 6 })
		b.Holder.Position = UDim2.fromOffset(x, 84)
		-- one line, shrinking to fit (it broke mid-word, "QUEST S", on phones)
		b.Title.TextWrapped = false
		-- (and wider than chunky's default: at the smallest text size "QUESTS" / "STREAK" still need
		-- ~65 px, and a scaled text that can't fit splits the word)
		b.Title.Size = UDim2.new(1, -8, 0.58, 0)
		b.Title.Position = UDim2.fromOffset(4, 0)
		b.Root.Activated:Connect(function()
			ProgressUi.open(open)
		end)
		return b
	end
	local qb = button("QUESTS", P.Quests, 10, "Quests")
	local sb = button("STREAK", P.Streak, 118, "Streak")
	local cb = button("DUCKS", P.CollectionColors, 226, "Collection")
	local bb = button("BOARD", P.Board, 334, "Board")

	-- chips under the strip: Golden Ball countdown, server champ
	local chipRow = UiKit.frame(meta, UDim2.fromOffset(W, 40), UDim2.fromOffset(0, 104 + BH), nil, nil, 1)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.Parent = chipRow
	chipRowRef = chipRow
	chipRow.Visible = chipRowShown
	local function pill(colors: { Color3 }, textColor: Color3): (Frame, TextLabel)
		local f = UiKit.frame(chipRow, UDim2.fromOffset(0, 38), UDim2.new(), nil, WHITE)
		f.AutomaticSize = Enum.AutomaticSize.X
		UiKit.corner(f, UDim.new(0.5, 0))
		UiKit.gradient(f, colors[1], colors[2])
		UiKit.borderStroke(f, WHITE, 2, 0.2)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 16)
		pad.PaddingRight = UDim.new(0, 16)
		pad.Parent = f
		local l = UiKit.label(f, "", UiKit.HEAVY, 18, textColor)
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.TextWrapped = false
		return f, l
	end
	local goldenPill, goldenText = pill(Config.Hud.GoldenChip.Fill, Config.Hud.GoldenChip.TextColor)
	local champPill, champText = pill(HC.Gold, NAVY)
	champText.Text = P.ChampText

	local function refreshStrip()
		local level = math.max(1, num(player:GetAttribute("Level")))
		local into = num(player:GetAttribute("XpInto"))
		local need = num(player:GetAttribute("XpNeed"))
		lv.Text = tostring(level)
		levelName.Text = "LEVEL " .. level
		xpText.Text = if need > 0 then string.format("%d / %d XP", into, need) else ""
		fill.Size = UDim2.fromScale(if need > 0 then math.clamp(into / need, 0, 1) else 0, 1)
		local list = quests()
		local done = 0
		for _, q in list do
			if q.Done then
				done += 1
			end
		end
		local qs = qb.Sub
		if qs then
			qs.Text = if #list > 0 then string.format("%d/%d done", done, #list) else "Daily"
		end
		local count, _, _ = streak()
		local dots = string.rep("●", count) .. string.rep("○", 7 - count)
		local ss = sb.Sub
		if ss then
			ss.Text = dots
		end
		local owned = Catalog.parseOwned(player:GetAttribute("Owned"))
		local have, total = 0, 0
		for _, e in collectionList() do
			total += 1
			if owned[e.Id] then
				have += 1
			end
		end
		local cs = cb.Sub
		if cs then
			cs.Text = string.format("%d/%d", have, total)
		end
		local bs = bb.Sub
		if bs then
			bs.Text = "This week"
		end
		champPill.Visible = player:GetAttribute("Crown") == true
	end
	table.insert(refreshers, refreshStrip)
	for _, a in { "Level", "XpInto", "XpNeed", "StreakCount", "Owned", "Crown" } do
		player:GetAttributeChangedSignal(a):Connect(refreshStrip)
	end
	refreshStrip()
	-- the Golden Ball countdown ticks while the strip can be seen
	task.spawn(function()
		while strip.Parent do
			local live, wait = ProgressUi.goldenStatus(now())
			goldenText.Text = if live then P.Golden.Live else string.format(P.Golden.Soon, clock(wait))
			goldenPill.Visible = true
			task.wait(1)
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Remotes
----------------------------------------------------------------------------------------------------

local function onUpdate(update: unknown)
	if type(update) ~= "table" then
		return
	end
	local u = update :: Dict
	local first = not gotFirst
	gotFirst = true
	local oldCount = streak()
	for k, v in u do
		if k ~= "QuestDone" and k ~= "Unlocks" and k ~= "StreakDay" then
			data[k] = v
		end
	end
	if not first then
		if type(u.QuestDone) == "table" then
			for _, id in u.QuestDone do
				if type(id) == "string" then
					queueChip("✅ Quest done: " .. questById(id), "QuestDone")
				end
			end
		end
		local newCount, _, today = streak()
		if type(u.StreakDay) == "number" then
			queueChip(string.format("🔥 Streak day %d!", u.StreakDay), "StreakDay")
		elseif today and newCount ~= oldCount then
			queueChip(string.format("🔥 Streak day %d!", newCount), "StreakDay")
		end
	end
	if type(u.Unlocks) == "table" then
		for _, r in u.Unlocks do
			local t = rewardText(r)
			local source = if type(r) == "table" then (r :: Dict).Source else nil
			if t and source == "StarterHat" then
				queueCard("NEW HAT!", { t, "It's on your duck now!" }, HC.Gold, "NewItem")
			elseif t and source ~= "LevelUp" then
				queueChip("🔓 Unlocked: " .. t, "Unlock")
			end
		end
	end
	refreshAll()
end

local function onLevelUp(level: unknown, rewards: unknown)
	if type(level) ~= "number" then
		return
	end
	local lines = {}
	if type(rewards) == "table" then
		for _, r in rewards :: { any } do
			local t = rewardText(r)
			if t then
				table.insert(lines, t)
			end
		end
	end
	queueCard("LEVEL " .. level .. "!", lines, HC.Gold, "LevelUp")
end

local function tierIndex(tier: unknown): number
	if type(tier) ~= "string" then
		return 0
	end
	local R = (Config :: any).Ranked
	if type(R) == "table" and type(R.Tiers) == "table" then
		for i, t in R.Tiers do
			if t == tier or (type(t) == "table" and (t.Name == tier or t.Id == tier)) then
				return i
			end
		end
	end
	for i, name in { "Puddle", "Pond", "Lake", "River", "Ocean", "Legend" } do
		if name == tier then
			return i
		end
	end
	return 0
end

function ProgressUi.start()
	matchInfo = ReplicatedStorage:WaitForChild("Match", 30) :: Configuration?
	local g = Instance.new("ScreenGui")
	g.Name = "Progress"
	g.ResetOnSpawn = false
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.DisplayOrder = 9 -- over the home screen, shop and results
	stage = UiKit.stage(g)
	shade = UiKit.frame(stage, UDim2.fromScale(1, 1), UDim2.new(), nil, NAVY, 0.45)
	shade.Visible = false
	shade.Active = true
	panelHost = UiKit.frame(shade, UDim2.fromScale(1, 1), UDim2.new(), nil, nil, 1)
	-- panels shrink to fit short screens
	local fit = Instance.new("UIScale")
	fit.Parent = panelHost
	local function fitPanels()
		local s = stage.Size
		fit.Scale = math.min(1, (s.X.Offset - 20) / 820, (s.Y.Offset - 20) / 540)
	end
	fitPanels()
	stage:GetPropertyChangedSignal("Size"):Connect(fitPanels)
	shade.InputBegan:Connect(function(io: InputObject)
		-- a tap on the shade outside the panel closes it
		local t = io.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local name = panelOpen
		local p = name and panels[name]
		if p then
			local r = p.Root
			local at = Vector2.new(io.Position.X, io.Position.Y)
			local inset = r.AbsolutePosition
			local size = r.AbsoluteSize
			if at.X < inset.X or at.Y < inset.Y or at.X > inset.X + size.X or at.Y > inset.Y + size.Y then
				closePanel()
			end
		end
	end)
	cardHost = UiKit.frame(stage, UDim2.fromScale(1, 1), UDim2.new(), nil, nil, 1)
	-- meta toast chip: top-left, under the logo and MENU button
	chip = UiKit.frame(stage, UDim2.fromOffset(0, 46), UDim2.fromOffset(16, 150), nil, NAVY, 0.08)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Visible = false
	UiKit.corner(chip, UDim.new(0.5, 0))
	UiKit.borderStroke(chip, HC.Gold[1], 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 18)
	pad.PaddingRight = UDim.new(0, 18)
	pad.Parent = chip
	local cs = Instance.new("UIScale")
	cs.Parent = chip
	chipText = UiKit.label(chip, "", UiKit.BOLD, 20, WHITE)
	chipText.AutomaticSize = Enum.AutomaticSize.X
	chipText.Size = UDim2.fromScale(0, 1)
	chipText.TextWrapped = false
	buildQuests()
	buildStreak()
	buildCollection()
	buildBoard()
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g

	progressRemote = Net.get(Net.Meta.Progress)
	Net.get(Net.Meta.ProgressUpdate).OnClientEvent:Connect(onUpdate)
	Net.get(Net.Meta.LevelUp).OnClientEvent:Connect(onLevelUp)

	local mi = matchInfo
	if mi then
		mi:GetAttributeChangedSignal("State"):Connect(function()
			if mi:GetAttribute("State") ~= "Results" then
				podiumOpen = false
			end
		end)
	end
	-- tier-up card (Ranked), crown toast
	local lastTier = player:GetAttribute("RankTier")
	player:GetAttributeChangedSignal("RankTier"):Connect(function()
		local t = player:GetAttribute("RankTier")
		if lastTier ~= nil and tierIndex(t) > tierIndex(lastTier) and type(t) == "string" then
			local icon = HC.Ranked.Icons[t] or "🏆"
			queueCard("NEW TIER!", { icon .. " " .. string.upper(t), "Ranked points: " .. num(player:GetAttribute("RankPoints")) }, HC.Ranked.Colors, "RankUp")
		end
		lastTier = t
	end)
	player:GetAttributeChangedSignal("Crown"):Connect(function()
		if player:GetAttribute("Crown") == true then
			queueChip("👑 You're the server champ!", "Crown")
		end
	end)
	-- back on Home: anything still queued shows now
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player:GetAttribute("InMatch") ~= true then
			task.delay(1, showNextCard)
		else
			closePanel()
		end
	end)
	UserInputService.InputBegan:Connect(function(io: InputObject, processed: boolean)
		if panelOpen and (io.KeyCode == Enum.KeyCode.Escape or table.find(HC.BackKeys, io.KeyCode)) and (not processed or io.KeyCode == Enum.KeyCode.ButtonB) then
			closePanel()
		end
	end)
	runChips()
	refreshAll()
end

return ProgressUi
