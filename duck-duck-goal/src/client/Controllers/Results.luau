--!strict
-- The results screen (docs/SPEC_WAVE2.md section 3; numbers in Config.Results). When the match State
-- becomes Results, players in the match see:
--   0 - BannerTime: a big team-relative banner ("YOU WIN!" / "Close one!" / "Good game!")
--   then the Play of the Game (Replay.playClip, from the PlayOfGame remote; skipped cleanly when this
--     client has no clip) with SAVE CLIP and SKIP pills
--   then the podium: the winning team's ducks in their cosmetics on a local 3D podium (a
--     ViewportFrame; the MVP raised, spotlit and turning), award cards for every player (from the
--     Awards remote, at most MaxCardsPerPlayer each, swipe for more), your highlight line, the XP
--     you gained and your level bar, your ranked points change, the reward and chest card (moved here
--     from ShopUi through ShopUi.setRewardSink), and big PLAY AGAIN / HOME buttons with a countdown to
--     the next kickoff. Level-up and tier-up cards (ProgressUi) show here, never mid-play.
-- PLAY AGAIN and HOME send the Lobby actions "PlayAgain" / "Home"; the server decides what happens.
-- Phone layout: everything sits in a 1280x720 board, top-anchored, with the bottom-right corner
-- (BOOST / JUMP / DIVE) kept empty: nothing right of x 880 below y 450.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Catalog = require(Shared:WaitForChild("Catalog"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local Net = require(Shared:WaitForChild("Net"))
local TextFx = require(Shared:WaitForChild("TextFx"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local DuckControl = require(script.Parent:WaitForChild("DuckControl"))
local ShopUi = require(script.Parent:WaitForChild("ShopUi"))
local ProgressUi = require(script.Parent:WaitForChild("ProgressUi"))

local R = Config.Results
local HC = Config.Home
local WHITE = UiKit.WHITE
local NAVY = HC.Navy
local TAP = Config.Hud.TapMin
local player = Players.LocalPlayer

local Results = {}

type Dict = { [string]: any }
type Entry = {
	Name: string,
	UserId: number,
	Team: string,
	IsBot: boolean,
	Awards: { string },
	Texts: { string },
	Highlight: string,
	Xp: number,
	RankDelta: number?,
}

local gui: ScreenGui
local stage: Frame
local backdrop: Frame
local board: Frame
local bannerText: TextLabel
local title: TextLabel
local highlight: TextLabel
local podiumVp: ViewportFrame
local podiumNames: { TextLabel } = {}
local cardScroll: ScrollingFrame
local xpPanel: Frame
local xpLevel: TextLabel
local xpGain: TextLabel
local xpFill: Frame
local xpNumbers: TextLabel
local rankText: TextLabel
local rewardCard: Frame
local rewardLines: TextLabel
local rewardTotal: TextLabel
local chestIcon: TextLabel
local chestText: TextLabel
local buttons: Frame
local playAgain: UiKit.Chunky
local homeButton: UiKit.Chunky
local countBadge: Frame
local countText: TextLabel
local potgBar: Frame
local saveClip: UiKit.Chunky
local skipPotg: UiKit.Chunky
local lobby: RemoteEvent
local match: Configuration

local active = false
local token = 0
local phase = "" -- "Banner", "Potg", "Podium"
local startedAt = 0
local levelAtStart = 1
local myTeam: string? = nil
local myName = ""
local voted = false
local recording = false
local mvpModel: Model? = nil
local spin = 0

-- latest payloads, with when they arrived (stale ones from a previous match are ignored)
local awards: { Players: { Entry }, Winner: string }? = nil
local awardsAt = -100
local potg: { GoalId: number, Scorer: string, Speed: number }? = nil
local potgAt = -100
local reward: Dict? = nil
local rewardAt = -100
local mvpName = ""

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

local function text(parent: Instance, t: string, font: Font, size: number, preset: string?): TextLabel
	local l = UiKit.label(parent, t, font, math.max(size, Config.Hud.MinTextSize), WHITE)
	if preset then
		UiKit.fx(l, preset)
	end
	return l
end

local function ducksFolder(): Instance?
	local arena = Workspace:FindFirstChild("Arena")
	return arena and arena:FindFirstChild("Ducks")
end

local function duckName(m: Instance): string
	local dn = m:GetAttribute("DisplayName")
	return if type(dn) == "string" then dn else m.Name
end

local function refreshMe()
	local duck = DuckControl.Duck
	if duck then
		local t = duck:GetAttribute("Team")
		myTeam = if t == "Blue" or t == "Red" then t else myTeam
		myName = duckName(duck)
	end
end

local function myEntry(): Entry?
	local a = awards
	if not a then
		return nil
	end
	for _, e in a.Players do
		if e.UserId == player.UserId then
			return e
		end
	end
	for _, e in a.Players do
		if not e.IsBot and (e.Name == myName or e.Name == player.DisplayName) then
			return e
		end
	end
	return nil
end

local function awardInfo(id: string, given: string?): (string, string)
	local ui = R.Awards[id]
	local icon = if ui then ui.Icon else "🏅"
	if given and given ~= "" then
		return icon, given
	end
	local A = (Config :: any).Awards
	local def = if type(A) == "table" then A[id] else nil
	if type(def) == "table" and type(def.Text) == "string" then
		return icon, def.Text
	end
	return icon, if ui then ui.Text else id
end

local function parseAwards(payload: unknown): { Players: { Entry }, Winner: string }?
	if type(payload) ~= "table" then
		return nil
	end
	local p = payload :: Dict
	local out: { Entry } = {}
	if type(p.Players) == "table" then
		for _, e in p.Players do
			if type(e) == "table" and type(e.Name) == "string" then
				local ids: { string } = {}
				local texts: { string } = {}
				if type(e.Awards) == "table" then
					for i, id in e.Awards do
						if type(id) == "string" then
							table.insert(ids, id)
							local t = if type(e.Text) == "table" then e.Text[i] else nil
							table.insert(texts, if type(t) == "string" then t else "")
						end
					end
				end
				table.insert(out, {
					Name = e.Name,
					UserId = num(e.UserId),
					Team = if type(e.Team) == "string" then e.Team else "",
					IsBot = e.IsBot == true,
					Awards = ids,
					Texts = texts,
					Highlight = if type(e.Highlight) == "string" then e.Highlight else "",
					Xp = num(e.Xp),
					RankDelta = if type(e.RankDelta) == "number" then e.RankDelta else nil,
				})
			end
		end
	end
	return { Players = out, Winner = if type(p.Winner) == "string" then p.Winner else "" }
end

local function scores(): (number, number)
	return num(match:GetAttribute("ScoreBlue")), num(match:GetAttribute("ScoreRed"))
end

local function winner(): string
	local a = awards
	if a and a.Winner ~= "" then
		return a.Winner
	end
	local w = match:GetAttribute("Winner")
	if type(w) == "string" and w ~= "" then
		return w
	end
	local b, r = scores()
	return if b > r then "Blue" elseif r > b then "Red" else "Draw"
end

-- "YOU WIN!" / "Close one!" / "Good game!"; a player with no team sees "<TEAM> WINS!"
local function bannerFor(): (string, boolean)
	local w = winner()
	if w == "Draw" then
		return R.Banners.Draw, false
	end
	if not myTeam then
		local info = Config.Teams[w]
		return string.format(R.TeamWins, if info then info.Name else w), true
	end
	if w == myTeam then
		return R.Banners.Win, true
	end
	local b, r = scores()
	if math.abs(b - r) == 1 then
		return R.Banners.CloseLoss, false
	end
	return R.Banners.Other, false
end

local function fallbackHighlight(): string
	local w = winner()
	local b, r = scores()
	if myTeam and w ~= "Draw" and w ~= myTeam and math.abs(b - r) == 1 then
		return "Close one! Rematch?"
	end
	return if myTeam and w == myTeam then "Great teamwork!" else "Good game! Next one's yours!"
end

----------------------------------------------------------------------------------------------------
-- Podium (a ViewportFrame of local duck clones)
----------------------------------------------------------------------------------------------------

local function vpPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function vpDisc(parent: Instance, diameter: number, height: number, center: Vector3, color: Color3, material: Enum.Material?): Part
	local p = vpPart(parent, Vector3.new(height, diameter, diameter), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function setPose(model: Model, pose: string)
	local mod = script.Parent:FindFirstChild("Expressions")
	if not mod or not mod:IsA("ModuleScript") then
		return
	end
	local ok, Expressions = pcall(require, mod)
	if ok and type(Expressions) == "table" and type((Expressions :: any).setPose) == "function" then
		pcall((Expressions :: any).setPose, model, pose)
	end
end

local function buildPodium()
	podiumVp:ClearAllChildren()
	mvpModel = nil
	local P = R.Podium
	local world = Instance.new("WorldModel")
	world.Parent = podiumVp
	local cam = Instance.new("Camera")
	cam.FieldOfView = P.Camera.Fov
	cam.CFrame = CFrame.lookAt(P.Camera.Eye, P.Camera.Look)
	cam.Parent = podiumVp
	podiumVp.CurrentCamera = cam

	-- the winning team's ducks (a draw: your team, else Blue), MVP in the middle
	local w = winner()
	local team = if w == "Draw" then (myTeam or "Blue") else w
	local list: { Model } = {}
	local folder = ducksFolder()
	if folder then
		for _, m in folder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Team") == team then
				table.insert(list, m)
			end
		end
	end
	table.sort(list, function(a, b)
		local am = duckName(a) == mvpName
		local bm = duckName(b) == mvpName
		if am ~= bm then
			return am
		end
		return num(a:GetAttribute("Points")) > num(b:GetAttribute("Points"))
	end)
	local info = Config.Teams[team]
	local rim = if info then info.Color else P.Rim
	-- slots: centre (MVP / top scorer), left, right
	local slots = { 2, 1, 3 }
	for i = 1, 3 do
		local slot = slots[i]
		local x = (slot - 2) * P.Spacing
		local h = P.Heights[slot]
		vpDisc(world, 5, h, Vector3.new(x, h / 2, 0), P.Top)
		vpDisc(world, 5.3, 0.35, Vector3.new(x, h - 0.1, 0), if slot == 2 then P.Rim else rim, Enum.Material.Neon)
		local label = podiumNames[slot]
		local src = list[i]
		if src then
			local model = Instance.new("Model")
			local root = Instance.new("Part")
			root.Name = "Root"
			root.Anchored = true
			root.Transparency = 1
			root.Size = Vector3.one * (Config.Duck.Radius * 2)
			root.Parent = model
			model.PrimaryPart = root
			local item = Catalog.get(src:GetAttribute("ColorId")) or Catalog.get(Config.Shop.Defaults.Color)
			local finish: DuckModel.Finish? = nil
			if item and (item.Material or item.Reflectance) then
				finish = { Material = item.Material, Reflectance = item.Reflectance }
			end
			local hat = src:GetAttribute("Hat")
			DuckModel.build(model, root, if item and item.Color then item.Color else Color3.fromRGB(214, 236, 60), if type(hat) == "string" then hat else "None", finish)
			model:PivotTo(CFrame.new(x, h + Config.Duck.Radius + 0.1, 0) * CFrame.Angles(0, math.rad(180 + (slot - 2) * -18), 0))
			model.Parent = world
			setPose(model, if w ~= "Draw" then "Happy" else "Grin")
			if slot == 2 then
				mvpModel = model
			end
			local bot = src:GetAttribute("IsBot") == true
			label.Text = duckName(src) .. (if bot then "  [BOT]" else "")
			label.Visible = true
		else
			label.Visible = false
		end
	end
	-- spotlight on the middle duck: a soft see-through cone of light and a glow ring
	local beam = vpDisc(world, 4.6, 14, Vector3.new(0, P.Heights[2] + 7, 0), P.Spot, Enum.Material.Neon)
	beam.Transparency = 0.82
	vpDisc(world, 30, 0.2, Vector3.new(0, -0.1, 0), Color3.fromRGB(40, 140, 220))
	spin = 0
end

----------------------------------------------------------------------------------------------------
-- Building the screen
----------------------------------------------------------------------------------------------------

local function panel(parent: Instance, size: UDim2, pos: UDim2): Frame
	local f = UiKit.frame(parent, size, pos, nil, HC.Glass, 0.12)
	UiKit.corner(f, UDim.new(0, 22))
	UiKit.borderStroke(f, WHITE, 2, 0.55)
	return f
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Results"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6 -- over the HUD (5), under the shop counter and toasts (7)
	gui.Enabled = false
	stage = UiKit.stage(gui)
	backdrop = UiKit.frame(stage, UDim2.fromScale(1, 1), UDim2.new(), nil, R.Backdrop, 1)
	backdrop.Active = false

	-- the 1280x720 board, top-anchored and fitted, so the bottom-right corner stays clear
	board = UiKit.frame(stage, UDim2.fromOffset(1280, 720), UDim2.fromScale(0.5, 0), Vector2.new(0.5, 0), nil, 1)
	board.Name = "Board"
	local fit = Instance.new("UIScale")
	fit.Parent = board
	local function fitBoard()
		local s = stage.Size
		fit.Scale = math.min(1, s.X.Offset / 1280, s.Y.Offset / 720)
	end
	fitBoard()
	stage:GetPropertyChangedSignal("Size"):Connect(fitBoard)

	-- the opening banner
	bannerText = text(board, "", UiKit.LOGO, 110)
	bannerText.Size = UDim2.fromOffset(1000, 140)
	bannerText.Position = UDim2.fromOffset(140, 200)
	UiKit.fit(bannerText, 110)
	UiKit.fx(bannerText, "Title", { top = R.Fill[1], bottom = R.Fill[2], thickness = 7, shadowOffset = Vector2.new(0, 8) })

	-- podium section
	title = text(board, "", UiKit.LOGO, 60)
	title.Size = UDim2.fromOffset(900, 72)
	title.Position = UDim2.fromOffset(190, 8)
	UiKit.fit(title, 60)
	UiKit.fx(title, "Title", { top = R.Fill[1], bottom = R.Fill[2], thickness = 5 })
	highlight = text(board, "", UiKit.BOLD, 28, "Label")
	highlight.Size = UDim2.fromOffset(900, 38)
	highlight.Position = UDim2.fromOffset(190, 80)

	podiumVp = Instance.new("ViewportFrame")
	podiumVp.Size = UDim2.fromOffset(520, 320)
	podiumVp.Position = UDim2.fromOffset(280, 122)
	podiumVp.BackgroundTransparency = 1
	podiumVp.Ambient = Color3.fromRGB(190, 190, 205)
	podiumVp.LightColor = Color3.new(1, 1, 1)
	podiumVp.LightDirection = Vector3.new(-0.3, -1, -0.5)
	podiumVp.Parent = board
	for slot = 1, 3 do
		local l = text(board, "", UiKit.HEAVY, if slot == 2 then 22 else 18, "Label")
		l.Size = UDim2.fromOffset(200, 28)
		l.AnchorPoint = Vector2.new(0.5, 0)
		l.Position = UDim2.fromOffset(540 + (slot - 2) * 170, if slot == 2 then 410 else 416)
		podiumNames[slot] = l
	end
	local mvpTag = UiKit.frame(board, UDim2.fromOffset(90, 30), UDim2.fromOffset(495, 132), nil, WHITE)
	mvpTag.Name = "MvpTag"
	UiKit.corner(mvpTag, UDim.new(0.5, 0))
	UiKit.gradient(mvpTag, HC.Gold[1], HC.Gold[2])
	local mt = UiKit.label(mvpTag, "⭐ MVP", UiKit.HEAVY, 18, NAVY)
	mt.Size = UDim2.fromScale(1, 1)

	-- award cards (swipe for more)
	cardScroll = Instance.new("ScrollingFrame")
	local cw = R.CardSize.X
	local visibleW = R.CardsVisible * cw + (R.CardsVisible - 1) * 12
	cardScroll.Size = UDim2.fromOffset(visibleW, R.CardSize.Y + 12)
	cardScroll.Position = UDim2.fromOffset(540 - visibleW / 2, 450)
	cardScroll.BackgroundTransparency = 1
	cardScroll.BorderSizePixel = 0
	cardScroll.ScrollBarThickness = 6
	cardScroll.ScrollingDirection = Enum.ScrollingDirection.X
	cardScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	cardScroll.CanvasSize = UDim2.new()
	cardScroll.Parent = board
	local cl = Instance.new("UIListLayout")
	cl.FillDirection = Enum.FillDirection.Horizontal
	cl.SortOrder = Enum.SortOrder.LayoutOrder
	cl.Padding = UDim.new(0, 12)
	cl.Parent = cardScroll

	-- your XP, level and rank (left)
	xpPanel = panel(board, UDim2.fromOffset(250, 300), UDim2.fromOffset(18, 140))
	local yt = text(xpPanel, "YOUR MATCH", UiKit.LOGO, 26, "Title")
	yt.Size = UDim2.new(1, 0, 0, 36)
	yt.Position = UDim2.fromOffset(0, 10)
	xpGain = text(xpPanel, "", UiKit.LOGO, 44)
	xpGain.Size = UDim2.new(1, 0, 0, 52)
	xpGain.Position = UDim2.fromOffset(0, 50)
	UiKit.fx(xpGain, "Title", { top = Color3.fromRGB(200, 255, 200), bottom = Color3.fromRGB(70, 210, 120), thickness = 3 })
	xpLevel = text(xpPanel, "LEVEL 1", UiKit.HEAVY, 22, "Label")
	xpLevel.Size = UDim2.new(1, 0, 0, 28)
	xpLevel.Position = UDim2.fromOffset(0, 110)
	local back = UiKit.frame(xpPanel, UDim2.new(1, -36, 0, 24), UDim2.fromOffset(18, 144), nil, HC.Progress.BarBack, 0.1)
	UiKit.corner(back, UDim.new(0.5, 0))
	UiKit.borderStroke(back, WHITE, 2, 0.5)
	xpFill = UiKit.frame(back, UDim2.fromScale(0, 1), UDim2.new(), nil, WHITE)
	UiKit.corner(xpFill, UDim.new(0.5, 0))
	UiKit.gradient(xpFill, HC.Progress.Bar[1], HC.Progress.Bar[2])
	xpNumbers = text(xpPanel, "", UiKit.BOLD, 17, "Small")
	xpNumbers.Size = UDim2.new(1, 0, 0, 24)
	xpNumbers.Position = UDim2.fromOffset(0, 172)
	rankText = text(xpPanel, "", UiKit.HEAVY, 20, "Label")
	rankText.Size = UDim2.new(1, -20, 0, 80)
	rankText.Position = UDim2.fromOffset(10, 206)
	rankText.TextWrapped = true

	-- reward and chest (middle-right, above the touch buttons)
	rewardCard = panel(board, UDim2.fromOffset(340, 300), UDim2.fromOffset(900, 140))
	UiKit.borderStroke(rewardCard, Config.Hud.Dunck, 2)
	local rt = text(rewardCard, "MATCH REWARDS", UiKit.LOGO, 26)
	rt.Size = UDim2.new(1, 0, 0, 36)
	rt.Position = UDim2.fromOffset(0, 10)
	UiKit.fx(rt, "Title", { top = R.Fill[1], bottom = R.Fill[2], thickness = 3 })
	rewardLines = UiKit.label(rewardCard, "", UiKit.MEDIUM, 17, WHITE)
	rewardLines.Size = UDim2.new(1, -40, 0, 92)
	rewardLines.Position = UDim2.fromOffset(20, 50)
	rewardLines.TextXAlignment = Enum.TextXAlignment.Left
	rewardLines.TextYAlignment = Enum.TextYAlignment.Top
	rewardLines.RichText = true
	rewardTotal = text(rewardCard, "", UiKit.HEAVY, 28, "Display")
	rewardTotal.Size = UDim2.new(1, 0, 0, 34)
	rewardTotal.Position = UDim2.fromOffset(0, 144)
	local chestBox = UiKit.frame(rewardCard, UDim2.new(1, -32, 0, 100), UDim2.fromOffset(16, 186), nil, Color3.fromRGB(64, 72, 116))
	UiKit.corner(chestBox, UDim.new(0, 14))
	chestIcon = UiKit.label(chestBox, "🎁", UiKit.BOLD, 48, WHITE)
	chestIcon.Size = UDim2.fromOffset(80, 80)
	chestIcon.Position = UDim2.fromOffset(8, 10)
	chestText = UiKit.label(chestBox, "", UiKit.BOLD, 18, WHITE)
	chestText.Size = UDim2.new(1, -100, 1, -10)
	chestText.Position = UDim2.fromOffset(92, 5)
	chestText.TextXAlignment = Enum.TextXAlignment.Left

	-- PLAY AGAIN (with the countdown) and HOME, bottom-left-centre
	buttons = UiKit.frame(board, UDim2.fromOffset(560, 130), UDim2.fromOffset(290, 578), nil, nil, 1)
	playAgain = UiKit.chunky(buttons, "PLAY AGAIN", UDim2.fromOffset(350, 122), HC.Gold, 46, { Sub = "Next match in 15", Shine = true, Depth = 9, Radius = UDim.new(0, 28) })
	playAgain.Holder.Position = UDim2.fromOffset(0, 0)
	countBadge = UiKit.frame(playAgain.Root, UDim2.fromOffset(64, 64), UDim2.new(1, -8, 0, -18), Vector2.new(1, 0), WHITE)
	countBadge.ZIndex = 8
	UiKit.corner(countBadge, UDim.new(0.5, 0))
	UiKit.gradient(countBadge, Color3.fromRGB(255, 120, 90), Color3.fromRGB(226, 50, 70))
	UiKit.borderStroke(countBadge, WHITE, 4)
	countText = UiKit.label(countBadge, "15", UiKit.LOGO, 32, WHITE)
	countText.Size = UDim2.fromScale(1, 1)
	countText.ZIndex = 9
	homeButton = UiKit.chunky(buttons, "HOME", UDim2.fromOffset(190, math.max(96, TAP + 20)), { Color3.fromRGB(84, 110, 190), Color3.fromRGB(44, 62, 130) }, 32, { Icon = "🏠", Depth = 7 })
	homeButton.Holder.AnchorPoint = Vector2.new(0, 1)
	homeButton.Holder.Position = UDim2.new(0, 366, 1, -8)

	-- Play of the Game pills (same spot as the buttons)
	local pillH = math.max(R.PotgPillHeight, TAP + 12)
	potgBar = UiKit.frame(board, UDim2.fromOffset(560, pillH + 10), UDim2.fromOffset(290, 710 - pillH), nil, nil, 1)
	saveClip = UiKit.chunky(potgBar, R.SaveClip.Text, UDim2.fromOffset(260, pillH), { Color3.fromRGB(255, 130, 200), Color3.fromRGB(232, 72, 158) }, 28, { Icon = "🎬", Depth = 7 })
	skipPotg = UiKit.chunky(potgBar, "SKIP", UDim2.fromOffset(170, pillH), { Color3.fromRGB(150, 170, 214), Color3.fromRGB(96, 116, 170) }, 28, { Icon = "⏭", Depth = 7 })
	skipPotg.Holder.Position = UDim2.fromOffset(276, 0)

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function setSection(name: string)
	phase = name
	local podium = name == "Podium"
	bannerText.Visible = name == "Banner"
	backdrop.BackgroundTransparency = if podium then R.BackdropTransparency elseif name == "Banner" then 0.75 else 1
	for _, g in { title, highlight, podiumVp, cardScroll, xpPanel, rewardCard, buttons } :: { GuiObject } do
		g.Visible = podium
	end
	for _, l in podiumNames do
		l.Visible = podium and l.Text ~= ""
	end
	local tag = board:FindFirstChild("MvpTag") :: GuiObject?
	if tag then
		tag.Visible = podium and mvpModel ~= nil
	end
	potgBar.Visible = name == "Potg"
end

----------------------------------------------------------------------------------------------------
-- Filling in
----------------------------------------------------------------------------------------------------

local function fillCards()
	for _, c in cardScroll:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local a = awards
	if not a then
		return
	end
	local me = myEntry()
	local order = 0
	local delay = 0
	local function addCard(e: Entry, id: string, given: string)
		order += 1
		local icon, label = awardInfo(id, given)
		local team = Config.Teams[e.Team]
		local card = UiKit.frame(cardScroll, UDim2.fromOffset(R.CardSize.X, R.CardSize.Y), UDim2.new(), nil, WHITE)
		card.LayoutOrder = order
		UiKit.corner(card, UDim.new(0, 18))
		UiKit.gradient(card, Color3.fromRGB(255, 255, 255), Color3.fromRGB(226, 234, 250))
		UiKit.borderStroke(card, if e == me then HC.Gold[1] else (if team then team.Color else WHITE), if e == me then 4 else 3)
		local ic = UiKit.label(card, icon, UiKit.BOLD, 34, WHITE)
		ic.Size = UDim2.fromOffset(50, 50)
		ic.Position = UDim2.fromOffset(6, 8)
		local l = UiKit.label(card, label, UiKit.HEAVY, 20, HC.CardText)
		l.Size = UDim2.new(1, -62, 0, 50)
		l.Position = UDim2.fromOffset(56, 6)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextWrapped = true
		UiKit.fit(l, 20)
		local who = UiKit.label(card, (if e == me then "YOU" else e.Name) .. (if e.IsBot then "  [BOT]" else ""), UiKit.BOLD, 17, if team then team.Dark else HC.SubText)
		who.Size = UDim2.new(1, -16, 0, 26)
		who.Position = UDim2.fromOffset(8, R.CardSize.Y - 34)
		who.TextXAlignment = Enum.TextXAlignment.Left
		who.TextTruncate = Enum.TextTruncate.AtEnd
		local sc = Instance.new("UIScale")
		sc.Scale = 0
		sc.Parent = card
		local t = token
		task.delay(delay, function()
			if t == token then
				UiKit.popIn(sc)
				Audio.play("AwardPop")
			end
		end)
		delay += 0.12
	end
	local function addFor(e: Entry)
		for i, id in e.Awards do
			if i > R.MaxCardsPerPlayer then
				break
			end
			addCard(e, id, e.Texts[i] or "")
		end
	end
	if me then
		addFor(me)
	end
	for _, e in a.Players do
		if e ~= me then
			addFor(e)
		end
	end
end

local function fillXp()
	local me = myEntry()
	local gained = if me then me.Xp else 0
	local level = math.max(1, num(player:GetAttribute("Level")))
	local into = num(player:GetAttribute("XpInto"))
	local need = num(player:GetAttribute("XpNeed"))
	xpGain.Text = if gained > 0 then string.format("+%d XP", gained) else ""
	xpLevel.Text = "LEVEL " .. level
	xpNumbers.Text = if need > 0 then string.format("%d / %d XP", into, need) else ""
	local target = if need > 0 then math.clamp(into / need, 0, 1) else 0
	local levelled = level > levelAtStart
	local from = if levelled then 0 else (if need > 0 then math.clamp((into - gained) / need, 0, 1) else 0)
	xpFill.Size = UDim2.fromScale(from, 1)
	local t = token
	task.spawn(function()
		if levelled then
			-- fill the old level up first, then the new one from empty
			xpFill.Size = UDim2.fromScale(0.6, 1)
			local up = TweenService:Create(xpFill, TweenInfo.new(R.XpBarTime * 0.4, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, 1) })
			up:Play()
			up.Completed:Wait()
			if t ~= token then
				return
			end
			xpFill.Size = UDim2.fromScale(0, 1)
			TextFx.pop(xpLevel, 1.3)
		end
		TweenService:Create(xpFill, TweenInfo.new(R.XpBarTime, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromScale(target, 1) }):Play()
	end)
	local delta = if me then me.RankDelta else nil
	local tier = player:GetAttribute("RankTier")
	if match:GetAttribute("Kind") == "Ranked" and type(delta) == "number" then
		local icon = if type(tier) == "string" then (HC.Ranked.Icons[tier] or "🏆") else "🏆"
		rankText.Text = string.format(
			"%s %s\n%s%d ranked points",
			icon,
			if type(tier) == "string" then string.upper(tier) else "RANKED",
			if delta >= 0 then "▲ +" else "▼ ",
			delta
		)
		rankText.TextColor3 = if delta >= 0 then Color3.fromRGB(150, 255, 170) else Color3.fromRGB(255, 220, 160)
	else
		rankText.Text = ""
	end
end

local rewardToken = 0
local function fillReward()
	local d = reward
	rewardToken += 1
	local rt = rewardToken
	if not d then
		rewardLines.Text = "Adding up your match..."
		rewardTotal.Text = ""
		chestIcon.Text = "🎁"
		chestText.Text = "FREE CHEST!"
		return
	end
	local lines = {}
	if type(d.Lines) == "table" then
		for _, line in d.Lines do
			if type(line) == "table" and type(line[1]) == "string" and type(line[2]) == "number" then
				table.insert(lines, string.format('%s  <font color="#FDC952"><b>+%d</b></font>', line[1], line[2]))
			end
		end
	end
	rewardLines.Text = table.concat(lines, "\n")
	rewardTotal.Text = string.format("+%d %s", num(d.Total), currency())
	chestIcon.Text = "🎁"
	chestText.Text = "FREE CHEST!\nOpening..."
	task.spawn(function()
		local start = os.clock()
		while os.clock() - start < 1.4 and rt == rewardToken do
			local e = os.clock() - start
			chestIcon.Rotation = math.sin(e * 30) * 14 * e
			RunService.RenderStepped:Wait()
		end
		chestIcon.Rotation = 0
		if rt ~= rewardToken then
			return
		end
		local chest = d.Chest
		if type(chest) == "table" and chest.Kind == "Item" then
			local item = Catalog.get(chest.Id)
			if item then
				chestIcon.Text = item.Icon
				chestText.Text = "NEW " .. string.upper(if item.Kind == "Color" then "colour" else item.Kind) .. "!\n" .. item.Name
			end
		elseif type(chest) == "table" then
			chestIcon.Text = "🪙"
			chestText.Text = string.format("FREE CHEST\n+%d %s", num(chest.Bread), currency())
		end
		Audio.play("ChestOpen")
		TextFx.pop(chestIcon, 1.3)
	end)
end

local function fillTitle()
	local entry = myEntry()
	local b, r = scores()
	local banner, good = bannerFor()
	title.Text = string.format("%s   %d - %d", banner, b, r)
	local h = TextFx.get(title)
	if h then
		local fill = if good then R.Fill else R.LoseFill
		h:setColors(fill[1], fill[2])
	end
	highlight.Text = if entry and entry.Highlight ~= "" then entry.Highlight else fallbackHighlight()
end

local function fillPodium()
	fillTitle()
	buildPodium()
	fillCards()
	fillXp()
	fillReward()
end

----------------------------------------------------------------------------------------------------
-- SAVE CLIP (CaptureService; guarded, hidden where it can't work)
----------------------------------------------------------------------------------------------------

local function captureService(): any
	local ok, cs = pcall(function()
		return game:GetService("CaptureService")
	end)
	return if ok then cs else nil
end

local function hasMethod(obj: any, name: string): boolean
	local ok, v = pcall(function()
		return obj[name]
	end)
	return ok and type(v) == "function"
end

-- SAVE CLIP shows only where PolicyService says sharing captures is allowed
-- (IsContentSharingAllowed, the documented field for screen captures). Anything unknown (the call
-- fails, the field is missing) keeps it hidden. Clips go to the player's own gallery only: never add
-- PromptShareCapture or UploadCaptureAsync without re-answering the maturity questionnaire.
local clipPolicyOk = false

local function checkClipPolicy()
	local ok, info = pcall(function(): any
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player)
	end)
	if not ok or type(info) ~= "table" then
		clipPolicyOk = false
		return
	end
	clipPolicyOk = info.IsContentSharingAllowed == true
end

local function clipSupported(): boolean
	if not R.SaveClip.Enabled or not clipPolicyOk then
		return false
	end
	local cs = captureService()
	return cs ~= nil and (hasMethod(cs, "StartVideoCaptureAsync") or hasMethod(cs, "TakeScreenshotCaptureAsync"))
end

local function savedOne()
	saveClip.Title.Text = R.SaveClip.Done
	if phase ~= "Potg" then
		ShopUi.toast(R.SaveClip.Done, true)
	end
end

-- the gallery prompt takes Capture objects (a VideoCapture or a ScreenshotCapture); SAVED! only
-- once the player actually saved it
local function promptSave(cs: any, capture: any)
	if typeof(capture) ~= "Instance" then
		return
	end
	pcall(function()
		cs:PromptSaveCapturesToGallery({ capture }, function(results: any)
			if type(results) ~= "table" then
				return
			end
			for _, saved in results do
				if saved == true then
					savedOne()
					return
				end
			end
		end)
	end)
end

-- capture callbacks are (result, capture): offer the save only when the capture succeeded
local function captureDone(cs: any, result: any, capture: any)
	if typeof(capture) ~= "Instance" then
		return
	end
	local okEnum, success = pcall(function(): any
		return (Enum :: any).VideoCaptureResult.Success
	end)
	-- a ScreenshotCapture result has its own enum: accept any Success value by name
	local isSuccess = (okEnum and result == success)
		or (typeof(result) == "EnumItem" and (result :: EnumItem).Name == "Success")
	if isSuccess then
		promptSave(cs, capture)
	end
end

-- a still of the screen as a fallback (TakeScreenshotCaptureAsync hands back a ScreenshotCapture)
local function screenshot(): boolean
	local cs = captureService()
	if not cs or not hasMethod(cs, "TakeScreenshotCaptureAsync") then
		return false
	end
	return (pcall(function()
		cs:TakeScreenshotCaptureAsync(function(result: any, capture: any)
			captureDone(cs, result, capture)
			if typeof(capture) ~= "Instance" or not (typeof(result) == "EnumItem" and (result :: EnumItem).Name == "Success") then
				-- no still either: put the pill back so it doesn't sit on "RECORDING..."
				saveClip.Title.Text = R.SaveClip.Text
			end
		end, {})
	end))
end

local function videoStarted(result: unknown): boolean
	local ok, success = pcall(function(): any
		return (Enum :: any).VideoCaptureStartedResult.Success
	end)
	return ok and success ~= nil and result == success
end

local enterPodium: (number) -> () = function() end

local function onSaveClip()
	if recording or phase ~= "Potg" or not clipSupported() then
		return
	end
	Audio.play("UiClick")
	local Replay = require(script.Parent:WaitForChild("Replay")) :: any
	local cs = captureService()
	local p = potg
	local t = token
	if not cs or not p or type(Replay.playClip) ~= "function" then
		return
	end
	recording = true
	saveClip.Title.Text = R.SaveClip.Saving
	task.spawn(function()
		-- restart the clip from the top: end the one playing and wait until it has really gone (its
		-- skip runs under a wipe), so the new playClip isn't refused
		if type(Replay.skip) == "function" then
			pcall(Replay.skip)
		end
		local waited = 0
		while type(Replay.isPlaying) == "function" and Replay.isPlaying() and waited < 3 do
			task.wait(0.05)
			waited += 0.05
		end
		if t ~= token or phase ~= "Potg" then
			recording = false
			return
		end
		local canVideo = hasMethod(cs, "StartVideoCaptureAsync")
		local ok, result = false, nil
		if canVideo then
			ok, result = pcall(function(): any
				return cs:StartVideoCaptureAsync(function(captureResult: any, capture: any)
					captureDone(cs, captureResult, capture)
				end, {})
			end)
		end
		local started = ok and videoStarted(result)
		if t ~= token or phase ~= "Potg" then
			-- results ended while the capture was starting
			if started then
				pcall(function()
					cs:StopVideoCapture()
				end)
			end
			recording = false
			return
		end
		if not started then
			-- no video here (declined, busy or unsupported): play the clip again and offer a still
			recording = false
			local played = select(2, pcall(Replay.playClip, p.GoalId, function()
				enterPodium(t)
			end))
			if played ~= true then
				enterPodium(t)
			end
			task.delay(1.2, function()
				if t == token and phase == "Potg" and not screenshot() then
					saveClip.Holder.Visible = false
					ShopUi.toast("Clips can't be saved on this device", false)
				end
			end)
			return
		end
		-- analytics only (ClipStarted); the Progress remote is rate-limited on the server
		pcall(function()
			Net.get(Net.Meta.Progress):FireServer("Clip", nil)
		end)
		local stopped = false
		local function stop()
			if stopped then
				return
			end
			stopped = true
			pcall(function()
				cs:StopVideoCapture()
			end)
			recording = false
			enterPodium(t)
		end
		local okPlay, played = pcall(Replay.playClip, p.GoalId, stop)
		if not okPlay or played ~= true then
			stop()
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- The flow
----------------------------------------------------------------------------------------------------

local function deadline(): number
	-- the server may publish when results end (server time); otherwise count from when they began
	local at = match:GetAttribute("ResultsEndsAt")
	if type(at) == "number" then
		return os.clock() + (at - Workspace:GetServerTimeNow())
	end
	return startedAt + Config.Match.ResultsTime
end

enterPodium = function(t: number)
	if t ~= token or phase == "Podium" or not active then
		return
	end
	setSection("Podium")
	fillPodium()
	local bg = buttons:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	bg.Parent = buttons
	UiKit.popIn(bg)
	ProgressUi.flushCards()
end

local function finish()
	if not active then
		return
	end
	active = false
	token += 1
	phase = ""
	if recording then
		local cs = captureService()
		if cs then
			pcall(function()
				cs:StopVideoCapture()
			end)
		end
		recording = false
	end
	gui.Enabled = false
	podiumVp:ClearAllChildren()
	mvpModel = nil
end

local function begin()
	if active then
		return
	end
	if player:GetAttribute("InMatch") ~= true then
		return
	end
	active = true
	token += 1
	local t = token
	startedAt = os.clock()
	voted = false
	recording = false
	refreshMe()
	-- payloads that arrived well before this result belong to an earlier match
	if os.clock() - awardsAt > 4 then
		awards = nil
	end
	if os.clock() - potgAt > 4 then
		potg = nil
	end
	if os.clock() - rewardAt > 4 then
		reward = nil
	end
	playAgain.Title.Text = "PLAY AGAIN"
	homeButton.Title.Text = "HOME"
	saveClip.Title.Text = R.SaveClip.Text
	saveClip.Holder.Visible = clipSupported()
	gui.Enabled = true
	setSection("Banner")
	local banner, good = bannerFor()
	bannerText.Text = banner
	local h = TextFx.get(bannerText)
	if h then
		local fill = if good then R.Fill else R.LoseFill
		h:setColors(fill[1], fill[2])
	end
	TextFx.pop(bannerText, 1.4)
	TextFx.shine(bannerText, 0.6)
	Audio.play(if good then "ResultsWin" else "ResultsLose")
	task.delay(R.BannerTime, function()
		if t ~= token then
			return
		end
		-- Play of the Game, when this client kept the clip
		local p = potg
		local Replay = require(script.Parent:WaitForChild("Replay")) :: any
		if p and type(Replay.playClip) == "function" then
			setSection("Potg")
			local ok, played = pcall(Replay.playClip, p.GoalId, function()
				if not recording then
					enterPodium(t)
				end
			end)
			if ok and played == true then
				-- never longer than the cut plus a little slack
				task.delay((R :: any).PotgMax + 2, function()
					-- a SAVE CLIP replay may be running: its own onDone opens the podium
					local busy = type(Replay.isPlaying) == "function" and Replay.isPlaying()
					if not recording and not busy then
						enterPodium(t)
					end
				end)
				return
			end
		end
		enterPodium(t)
	end)
end

function Results.start()
	match = ReplicatedStorage:WaitForChild("Match") :: Configuration
	lobby = Net.get(Net.ToServer.Lobby)
	build()

	playAgain.Root.Activated:Connect(function()
		if voted or not active then
			return
		end
		voted = true
		Audio.play("UiClick")
		lobby:FireServer("PlayAgain", nil)
		playAgain.Title.Text = "READY!"
	end)
	homeButton.Root.Activated:Connect(function()
		if not active then
			return
		end
		Audio.play("UiClick")
		lobby:FireServer("Home", nil)
		homeButton.Title.Text = "..."
	end)
	-- a failed trip home puts the button back
	Net.get(Net.ToClient.Notice).OnClientEvent:Connect(function(kind: unknown)
		if kind == "TeleportFailed" then
			homeButton.Title.Text = "HOME"
			playAgain.Title.Text = "PLAY AGAIN"
			voted = false
		end
	end)
	saveClip.Root.Activated:Connect(onSaveClip)
	task.spawn(checkClipPolicy)
	skipPotg.Root.Activated:Connect(function()
		if phase ~= "Potg" or recording then
			return
		end
		Audio.play("UiClick")
		local Replay = require(script.Parent:WaitForChild("Replay")) :: any
		local t = token
		if type(Replay.skip) == "function" then
			pcall(Replay.skip)
		end
		enterPodium(t)
	end)

	Net.get(Net.Meta.Awards).OnClientEvent:Connect(function(payload: unknown)
		awards = parseAwards(payload)
		awardsAt = os.clock()
		if awards then
			for _, e in awards.Players do
				if table.find(e.Awards, "Mvp") then
					mvpName = e.Name
					break
				end
			end
		end
		if phase == "Podium" then
			-- late awards: only what they change (the podium and the chest don't replay)
			fillTitle()
			fillCards()
			fillXp()
		end
	end)
	Net.get(Net.Meta.PlayOfGame).OnClientEvent:Connect(function(goalId: unknown, scorer: unknown, speed: unknown)
		if type(goalId) == "number" then
			potg = { GoalId = goalId, Scorer = if type(scorer) == "string" then scorer else "", Speed = num(speed) }
			potgAt = os.clock()
		end
	end)
	Net.get(Net.ToClient.MatchEnd).OnClientEvent:Connect(function(_winner: unknown, mvp: unknown)
		if type(mvp) == "string" and mvp ~= "" then
			mvpName = mvp
		end
	end)
	ShopUi.setRewardSink(function(data: unknown): boolean
		if type(data) ~= "table" then
			return false
		end
		reward = data :: Dict
		rewardAt = os.clock()
		if phase == "Podium" then
			fillReward()
		end
		-- shown here whenever the results screen is (or is about to be) up
		return active or (match:GetAttribute("State") == "Results" and player:GetAttribute("InMatch") == true)
	end)

	-- track our team and level while playing (the duck can go before the screen needs it)
	player:GetAttributeChangedSignal("Level"):Connect(function()
		if not active then
			levelAtStart = math.max(1, num(player:GetAttribute("Level")))
		end
	end)
	levelAtStart = math.max(1, num(player:GetAttribute("Level")))
	match:GetAttributeChangedSignal("State"):Connect(function()
		local st = match:GetAttribute("State")
		if st == "Results" then
			begin()
		else
			if st == "Countdown" or st == "Playing" then
				refreshMe()
				levelAtStart = math.max(1, num(player:GetAttribute("Level")))
			end
			finish()
		end
	end)
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		if player:GetAttribute("InMatch") ~= true then
			finish()
		end
	end)

	-- per frame: MVP turns, the countdown
	local lastShown = -1
	RunService.RenderStepped:Connect(function(dt: number)
		if not active then
			return
		end
		refreshMe()
		local m = mvpModel
		if m and phase == "Podium" then
			spin += dt * R.Podium.Spin
			local pivot = m:GetPivot()
			m:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, math.rad(180) + math.sin(spin) * 0.6, 0))
		end
		local left = math.max(0, math.ceil(deadline() - os.clock()))
		if left ~= lastShown then
			lastShown = left
			countText.Text = tostring(left)
			local sub = playAgain.Sub
			if sub then
				sub.Text = if voted then "Waiting for the others..." elseif left > 0 then "Next match in " .. left else "Kicking off!"
			end
			if phase == "Podium" and left > 0 and left <= R.TickFrom then
				Audio.play("CountdownTick")
				TextFx.pop(countText, 1.3)
			end
		end
		countBadge.Visible = left <= R.PlayAgainCountdown
	end)
	if match:GetAttribute("State") == "Results" then
		task.defer(begin)
	end
end

return Results
