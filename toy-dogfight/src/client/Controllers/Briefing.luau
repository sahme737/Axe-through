--!strict
-- Between PLAY and flying: first the story (Cutscene.play, not ours), then this card: the name of the mission, its three steps, your squad.
-- It stands two and a half seconds when the map is there, longer only while that is still coming. A tap skips it then.
--   Briefing.launch(opId, level)          story, then card, whoever started the mission
--   Briefing.open(opId, level, quiet?)    only the card. quiet: only the cover (the very first flight has no briefing)
--   A twist of this mission (attribute Twist of MatchState.Op, words in Config.Ops.Twists) is on the card, which then stays a little longer
--   Briefing.isOpen() / Briefing.busy()   busy: the story counts too
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local MeshOrder = require(Shared.Config.MeshOrder)
local Ops = require(Shared.Config.Ops)
local Theme = require(Shared.Config.Theme)
local Ui = require(Shared.Config.Ui)
local Bold = require(script.Parent.Parent.Bold)
local Fetch = require(script.Parent.Parent.Fetch)
local Icons = require(script.Parent.Parent.Icons)
local Posters = require(script.Parent.Parent.Posters)
local Stage = require(script.Parent.Parent.Stage)
local UiKit = require(script.Parent.Parent.UiKit)

local V2, off = Vector2.new, UDim2.fromOffset
local B = Ui.Briefing
local Briefing = {}

local ctx: any
local screen: UiKit.Screen
local page: any
local bar: any
local waiting: any
local opened, small = false, false
local clock = 0
local now = 0
local map = ""
local skip = false
local cardId, cardLevel, quietCard, twisted = "", 1, false, false -- the mission on the card; there is a twist to read
local lastId, lastAt = "", -99 -- the server says it too: once is enough
local wantId, wantLevel = "", 1 -- what the card will say: another mission may be chosen while the story runs
local telling = false -- the story runs
local afterStory: (() -> ())? = nil
local seenFilm, noFilm = false, 0 -- a film was on; seconds without one since

local function ready(): boolean
	local at = UiKit.get("Map")
	return (at == nil or at == map) and UiKit.get("MapReady") ~= false and (UiKit.get("Mode") == nil or UiKit.get("Mode") == "Op")
end

function Briefing.isOpen(): boolean
	return opened
end

function Briefing.busy(): boolean -- the story or the card: no gauges yet
	return opened or telling
end

local function close(atOnce: boolean?)
	if not opened then
		return
	end
	opened = false
	Fetch.cool()
	Stage.card(false) -- now the plane may take off
	lastAt = now
	UiKit.closed("Briefing")
	if atOnce then -- another card comes in its place
		page:ClearAllChildren()
		screen.show(false)
		return
	end
	-- the page flies up like a curtain
	UiKit.tween(page, 0.35, { Position = UDim2.fromScale(0, -1.3) }, "Quad", "In")
	task.delay(0.36, function()
		if not opened then
			page:ClearAllChildren()
			screen.show(false)
		end
	end)
end

-- Who flies with you: their own faces; an empty ring is a seat for a bot
local function squad(parent: any, x: number, y: number)
	local ids: { number } = {}
	for slot = 1, 12 do
		local s = UiKit.slot(slot)
		local id = s and s:GetAttribute("UserId")
		if s and id ~= 0 and s:GetAttribute("Team") == 1 and #ids < Ops.Wingmen.squad then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		ids[1] = Players.LocalPlayer.UserId
	end
	local size = if small then 60 else 84
	for i = 1, Ops.Wingmen.squad do
		local ring = UiKit.new("ImageLabel", { Name = "Pal" .. i, AnchorPoint = V2(1, 0), Position = UDim2.new(1, -x - (Ops.Wingmen.squad - i) * (size + 12), 0, y), Size = off(size, size), BackgroundColor3 = Bold.nightUp, BackgroundTransparency = if ids[i] then 0 else 0.5, ZIndex = 6 }, parent)
		UiKit.corner(ring)
		UiKit.stroke(ring, if ids[i] then Bold.white else Bold.soft, 2, if ids[i] then 0 else 0.4)
		if ids[i] then
			ring.Image = `rbxthumb://type=AvatarHeadShot&id={ids[i]}&w=150&h=150`
		end
	end
end

-- What is different this time, as the server says it: attribute Twist, words in Config/Ops. Nothing there, nothing shown
local function twistOf(id: string): (string?, string)
	local folder = UiKit.state and UiKit.state:FindFirstChild("Op")
	local at = folder and folder:GetAttribute("Id")
	local which = folder and folder:GetAttribute("Twist") or UiKit.get("Twist")
	local all: any = (Ops :: any).Twists
	if type(all) ~= "table" or type(which) ~= "string" or (at ~= nil and at ~= id) then
		return nil, ""
	end
	local def: any = all[which]
	for _, one in all do -- a list, or by id
		def = if type(one) == "table" and one.id == which then one else def
	end
	if type(def) ~= "table" or type(def.name) ~= "string" then
		return nil, ""
	end
	return def.name, tostring(def.line or def.text or "")
end

local function drawTwist()
	local old = page:FindFirstChild("Twist")
	if old then
		old:Destroy()
	end
	twisted = false
	if not opened or quietCard then
		return
	end
	local name, line = twistOf(cardId)
	if not name then
		return
	end
	twisted = true
	local x, wide, tall = if small then 26 else 48, if small then 450 else 590, if small then 104 else 138
	local box = UiKit.group({ Name = "Twist", Position = off(x, if small then 192 else 268), Size = off(wide, tall), ZIndex = 5 }, page)
	UiKit.new("Frame", { Name = "Bar", Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Bold.go }, box)
	Bold.words("THIS TIME", if small then 19 else 24, { Position = off(16, 0), Size = off(200, if small then 22 else 28) }, box, Bold.go, "Left", 0)
	local head = string.upper(name)
	local size = Bold.fit(head, if small then 42 else 56, wide - 20, "title")
	Bold.words(head, size, { Name = "Name", Position = off(15, if small then 23 else 30), Size = off(wide - 16, size * 1.1) }, box, Bold.white)
	Bold.words(line, Bold.fit(line, if small then 26 else 32, wide - 20), { Name = "Line", AnchorPoint = V2(0, 1), Position = UDim2.new(0, 16, 1, 0), Size = off(wide - 16, if small then 32 else 40) }, box, Bold.white, "Left", 0)
	UiKit.pop(box, 1.15, 0.3)
end

local function draw(id: string, level: number, quiet: boolean)
	page:ClearAllChildren()
	page.Position = UDim2.new()
	local op = Ops.Operations[id]
	-- the poster, as wide as the screen
	local art = Posters.new(id, { Name = "Art", Position = off(-160, -60), Size = UDim2.new(1, 320, 1, 120) }, page, { plain = true, title = false })
	UiKit.fade(UiKit.new("Frame", { Name = "Foot", AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.62), BackgroundColor3 = Bold.ink, ZIndex = 2 }, art.gui), 1, 0.06, 90)
	if quiet then
		return
	end
	UiKit.fade(UiKit.new("Frame", { Name = "Side", Size = UDim2.fromScale(0.62, 1), BackgroundColor3 = Bold.ink, ZIndex = 2 }, art.gui), 0.12, 1, 0)
	local size = if small then 66 else 96
	local x = if small then 26 else 48
	local title = UiKit.group({ Name = "Title", Position = off(x, if small then 20 else 34), Size = off(700, size * 2.2), ZIndex = 5 }, page)
	Bold.name("OPERATION", size * 0.34, { Size = off(400, size * 0.36) }, title, Bold.go)
	for i, word in art.title do
		Bold.words(word, size, { Position = off(0, size * 0.3 + (i - 1) * size * 0.8), Size = off(800, size) }, title, Bold.white)
	end
	if level > 1 then
		local name = string.upper(Ops.Levels[level].name)
		local slab = Bold.slab({ Name = "Level", Position = off(x + Bold.width("OPERATION", size * 0.34, "name") + 18, if small then 14 else 34), Size = off(Bold.width(name, 20) + 28, 30), ZIndex = 5 }, page, Bold.nightUp, 8)
		Bold.words(name, 20, { Size = UDim2.fromScale(1, 1) }, slab.face, Bold.white, "Center", 0)
	end
	squad(page, x, if small then 30 else 48)

	-- three pictures
	local gap = 14
	local wide = (screen.width - x * 2 - gap * 2) / 3
	local tall = if small then 176 else 236
	for i, step in op.steps do
		local slab = Bold.slab({ Name = "Step" .. i, AnchorPoint = V2(0, 1), Position = UDim2.new(0, x + (i - 1) * (wide + gap), 1, if small then -26 else -44), Size = off(wide, tall), ZIndex = 5 }, page, if i == 3 then Bold.nightUp else Bold.night, 24, if i == 3 then 0.12 else nil)
		local picture = Theme.Picture.step[step.id]
		if picture then
			UiKit.new("ImageLabel", { Name = "Picture", Position = off(0, 6), Size = UDim2.new(1, 0, 1, -56), Image = picture, ScaleType = Enum.ScaleType.Crop, ZIndex = 5 }, slab.face)
		else
			Icons.view(Icons.step(step.id), { Name = "Picture", Position = off(0, -20), Size = UDim2.new(1, 0, 1, -46), ZIndex = 5 }, slab.face, (wide - 48) / (tall - 46))
		end
		local letter = math.min(if small then 24 else 32, (wide - 70) / (#step.text * 0.46))
		Bold.words(step.text, letter, { Name = "Words", AnchorPoint = V2(0, 1), Position = UDim2.new(0, -14, 1, -14), Size = UDim2.new(1, 28, 0, 34), ZIndex = 6 }, slab.face, Bold.white, "Center", 2.5)
		local dot = Bold.slab({ Position = off(4, 10), Size = off(if small then 42 else 52, if small then 40 else 48), ZIndex = 7 }, slab.face, Bold.nightUp, 8)
		Bold.words(tostring(i), if small then 30 else 38, { Size = UDim2.fromScale(1, 1) }, dot.face, if i == 3 then Bold.go else Bold.white, "Center", 0, "button")
		UiKit.pop(slab.gui, 1.35, 0.25 + i * 0.12)
	end
end

local function setsOf(at: string): { string }
	local sets = MeshOrder.map(at)
	table.move(MeshOrder.Bosses[at] or {}, 1, #(MeshOrder.Bosses[at] or {}), #sets + 1, sets)
	return sets
end

function Briefing.open(id: string, level: number, quiet: boolean?)
	local op = Ops.Operations[id]
	if opened or not op then
		return
	end
	opened, clock, skip, map = true, 0, false, op.map
	Stage.card(true)
	cardId, cardLevel, quietCard = id, level, quiet == true
	draw(id, level, quietCard)
	drawTwist()
	waiting.Visible = false
	screen.show(true)
	Fetch.warm(setsOf(op.map)) -- the card covers the whole glass
	UiKit.open("Briefing", function()
		skip = true
	end)
	UiKit.sound("UiOpen")
end

function Briefing.launch(id: string, level: number)
	if not Ops.Operations[id] or (id == lastId and (opened or telling or now - lastAt < 6)) then
		return
	end
	wantId, wantLevel = id, level
	if telling then
		lastId, lastAt = id, now
		return -- the card after this story is the new one's
	end
	close(true)
	lastId, lastAt = id, now
	local folder = UiKit.state and UiKit.state:FindFirstChild("Op")
	local first = ctx.Home.firstFlight() or (folder ~= nil and folder:GetAttribute("First") == true)
	local function card()
		if afterStory ~= card then
			return -- called already
		end
		afterStory, telling = nil, false
		if ctx.Home.flying() then
			Briefing.open(wantId, wantLevel, first)
		end
		if not opened then
			Stage.card(false)
		end
	end
	local story: any = ctx.Cutscene
	afterStory = card
	Stage.card(true) -- the story and the card in one: the plane waits for both
	Fetch.shapes(setsOf(Ops.Operations[id].map)) -- its pictures come behind the card
	if story then
		telling, seenFilm, noFilm = true, false, 0
		story.play(id, card)
	else
		card()
	end
end

local function build(phone: boolean)
	small = phone
	UiKit.new("Frame", { Name = "Back", Position = off(-160, -160), Size = UDim2.new(1, 320, 1, 320), BackgroundColor3 = Bold.ink, BackgroundTransparency = 1, Active = true }, screen.root)
	page = UiKit.group({ Name = "Page", Size = UDim2.fromScale(1, 1), ZIndex = 2 }, screen.root)
	-- only when the map takes its time
	waiting = UiKit.group({ Name = "Waiting", AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = off(260, 12), Visible = false, ZIndex = 5 }, screen.root)
	UiKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Bold.ink, BackgroundTransparency = 0.3 }, waiting)
	bar = UiKit.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Bold.go }, waiting)
	local tap = UiKit.new("TextButton", { Name = "Skip", Text = "", AutoButtonColor = false, Position = off(-160, -160), Size = UDim2.new(1, 320, 1, 320), ZIndex = 9 }, screen.root)
	tap.Activated:Connect(function()
		skip = true
	end)
end

function Briefing.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Briefing", 45)
	screen.fit(build, function()
		if opened then
			draw(cardId, cardLevel, quietCard)
			drawTwist()
		end
	end)
	screen.show(false)
end

function Briefing.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if kind == "Op" and type(data) == "table" and data.state == "brief" and ctx.Home.flying() and not data.late then
			Briefing.launch(data.id or "", data.level or 1)
		end
	end)
	-- the server may say it a moment after the card has come up
	local folder = UiKit.state and UiKit.state:FindFirstChild("Op")
	for _, thing in { UiKit.state, folder } :: { any } do
		thing:GetAttributeChangedSignal("Twist"):Connect(drawTwist)
	end
	if folder then
		folder:GetAttributeChangedSignal("Id"):Connect(drawTwist)
	end
	RunService.RenderStepped:Connect(function(dt: number)
		now += dt
		if telling and afterStory then
			-- whatever happens to the film, the flight gets its gauges
			if ctx.Cutscene.playing() then
				seenFilm, noFilm = true, 0
			else
				noFilm += dt
				if noFilm > (if seenFilm then B.lost else B.long) then
					afterStory()
				end
			end
		end
		if not opened then
			return
		end
		clock += dt
		local here = ready()
		if clock > B.long or not ctx.Home.flying() or ctx.Results.isOpen() or (here and (clock >= B.time + (if twisted then B.twist else 0) or (skip and clock > B.least) or ctx.Home.firstFlight())) then
			close()
		elseif clock > B.time then
			waiting.Visible = true
			-- it never stands still and never says it is done before it is
			bar.Size = UDim2.fromScale(1 - math.exp(-(clock - B.time) / 4), 1)
		end
	end)
end

return Briefing
