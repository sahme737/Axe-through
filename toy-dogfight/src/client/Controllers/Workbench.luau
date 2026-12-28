--!strict
-- The workbench: six kits, the parts frame, and the plane growing above it one snap at a time.
--   Workbench.open(planeId?, afterMatch?)     afterMatch: the way out says FLY AGAIN and flies
--   Workbench.after()                         the next match is waiting: the way out flies from now on
--   Workbench.kitModels(id, built)            the kit as it stands, for any UiKit.view (the results card builds in place too)
--   Workbench.fit(world, id, n, done)         piece n flies from its frame to its place in that view
--   Workbench.celebrate(id, done?)            KIT COMPLETE. Workbench.stopParty() puts it away
--   Workbench.fly(id): boolean                takes the free flight waiting in a plane that is not yours. Yields
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Flight = require(Shared.Config.Flight)
local Goals = require(Shared.Config.Goals)
local Kits = require(Shared.Config.Kits)
local PlaneModel = require(Shared.PlaneModel)
local Ui = require(Shared.Config.Ui)
local Avatars = require(script.Parent.Parent.Avatars)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local TOTAL = #Kits.PieceOrder
local Workbench = {}

-- where things stand on the bench
local ABOVE = CFrame.new(0, 6.6, -4) * CFrame.Angles(math.rad(-14), math.rad(32), 0)
local SCALE = 1.5 -- the plane is bigger than the plastic it comes from, so it reads on a phone
local BELOW = CFrame.new(0, -4.8, 0)

local ctx: any
local screen: UiKit.Screen
local header: UiKit.Header
local opened, after, busy = false, false, false
local chosen = "sprout"
local ids: { string } = {}
type Row = { gui: any, edge: any, name: any, state: any, bar: UiKit.Bar, rank: any, setRank: (number) -> () }
local rows: { [string]: Row } = {}
local stage: UiKit.View
local stageBox: any
local stageScale: any
local pieceDots: { { box: any, number: any } } = {}
local dotRow: any
local caption: any
local info: { ladder: any, rungs: { { dot: any, name: any, tick: any } }, rankLine: any, rank: any, setRank: (number) -> (), rankBar: UiKit.Bar, try: UiKit.Button, name: any, role: any, good: any, weak: any, bars: { { bar: UiKit.Bar, tick: any } }, note: any, piece: any, pieceView: UiKit.View, button: UiKit.Button, price: any, setPrice: (string, Color3?) -> (), next: any }
local turning: Model? = nil -- a finished plane on its stand
local clock = 0
local ladders = false -- and for the mastery list
local roomy = false -- tall enough for a close-up of the next piece
local drawn, closeUp = "", ""

for id in Kits.Planes do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	return Kits.Planes[a].order < Kits.Planes[b].order
end)

local function value(id: string, key: string): number
	local stats: any = Flight.Planes[id]
	return if key == "boostRange" then stats.boostSpeed * stats.boostTime else stats[key]
end

local function lookFor(id: string): any
	local _, look = UiKit.myLook()
	look.mastery = UiKit.mastery(id)
	return look
end

-- The kit as it stands: solid pieces, a pale plan of the missing ones, and what is left on the frame
local function kitModels(id: string, built: number): { Instance }
	local models: { Instance } = {}
	local split = PlaneModel.split(id, lookFor(id), { scale = SCALE })
	for i, piece in Kits.PieceOrder do
		local model = split[piece]
		local root = model.PrimaryPart :: BasePart
		if i > built then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 0.98 then
					-- the piece you are about to add glows brass
					part.Color = if i == built + 1 then C.brassUp else C.navyLine
					part.Reflectance = 0
					part.Transparency = if i == built + 1 then 0.55 else 0.84
					part.Material = Enum.Material.SmoothPlastic
				end
			end
		end
		UiKit.place(model, ABOVE * root.CFrame)
		table.insert(models, model)
	end
	local sprue = PlaneModel.sprue(id, built, lookFor(id))
	UiKit.place(sprue, BELOW)
	table.insert(models, sprue)
	return models
end

local function drawStage(id: string)
	local built = UiKit.pieces(id)
	local look = lookFor(id)
	local key = `{id}:{look.mastery}:{built}:{look.paint}:{look.decal}:{look.propeller}:{look.team}:{Avatars.ready(Players.LocalPlayer.UserId)}`
	if drawn == key then
		return
	end
	drawn = key
	turning = nil
	if built >= TOTAL then
		local plane = Avatars.build(id, look, Players.LocalPlayer.UserId)
		turning = plane
		stage.set({ plane, UiKit.stand(-1.4) } :: any)
		stage.aim(210, 14)
	else
		stage.set(kitModels(id, built) :: any)
		stage.aim(180, 6)
	end
end

local function draw()
	local view = UiKit.profile
	if not opened or not view or busy then
		return
	end
	local wearing = UiKit.flyingPlane()
	for id, row in rows do
		local built = UiKit.pieces(id)
		local owned = built >= TOTAL
		row.edge.Color = if id == chosen then C.brassUp else C.navyLine
		row.edge.Thickness = if id == chosen then 3 else 1.25
		local free = UiKit.freeFlight(id)
		row.state.Text = if id == wearing then "FLYING" elseif owned then "BUILT" elseif free == "loaner" then "FREE TODAY" elseif free then "TEST FLIGHT" else `{built} of {TOTAL}`
		row.state.TextColor3 = if id == wearing or free then C.brassUp elseif owned then C.goodUp else C.mute
		row.rank.Visible = owned
		row.setRank(UiKit.mastery(id))
		row.bar.gui.Visible = not owned
		row.bar.set(built / TOTAL, true)
	end

	local kit = Kits.Planes[chosen]
	local built = UiKit.pieces(chosen)
	local owned = built >= TOTAL
	info.name.Text = string.upper(kit.name)
	info.role.Text = kit.role
	info.good.Text = kit.good
	info.weak.Text = kit.weak
	for i, def in Ui.Bars do
		local function share(id: string): number
			return (value(id, def.key) - def.low) / (def.high - def.low)
		end
		info.bars[i].bar.set(share(chosen))
		info.bars[i].tick.Position = UDim2.fromScale(math.clamp(share(wearing), 0, 1), 0.5)
		info.bars[i].tick.Visible = chosen ~= wearing
	end
	dotRow.Visible = not owned
	for i, dot in pieceDots do
		local done = i <= built
		dot.box.BackgroundColor3 = if done then C.brass elseif i == built + 1 then C.cream else C.navyUp
		dot.number.TextColor3 = if done or i == built + 1 then C.paperInk else C.mute
	end
	info.price.Visible = not owned
	info.note.Visible = chosen ~= wearing
	info.piece.Visible = not owned and roomy
	local free = if chosen == wearing then nil else UiKit.freeFlight(chosen)
	info.try.gui.Visible = free ~= nil
	info.try.set(if free == "loaner" then "FLY FREE" else "TEST FLIGHT")
	info.button.gui.Size = UDim2.new(if free then 0.56 else 1, if free then -20 else -32, 0, 64)
	info.button.label.TextSize = if free then 20 else 26
	info.ladder.Visible = owned and ladders
	info.rankLine.Visible = owned
	info.rank.Visible = owned
	info.rankBar.gui.Visible = owned
	if owned then
		-- what flying this one has earned, and what comes next
		local rank = UiKit.mastery(chosen)
		local points = (view.masteryPoints and view.masteryPoints[chosen]) or 0
		local ranks: { number } = Goals.Mastery.ranks
		info.setRank(rank)
		if rank >= #ranks then
			info.rankLine.Text = "Mastered. Nothing left to prove"
			info.rankBar.set(1, true)
		else
			local from = if rank == 0 then 0 else ranks[rank]
			info.rankLine.Text = `Next: {string.lower(Ui.Mastery[rank + 1])}`
			info.rankBar.set((points - from) / math.max(ranks[rank + 1] - from, 1), true)
		end
		for i, rung in info.rungs do
			local have = i <= rank
			rung.dot.BackgroundColor3 = if have then C.brass else C.paperLine
			rung.name.TextColor3 = if have then C.paperInk else C.paperMute
			rung.tick.Text = if have then "YOURS" else UiKit.comma(ranks[i])
			rung.tick.TextColor3 = if have then C.good else C.paperMute
		end
		caption.Text = if chosen == wearing then "Your plane" else "Ready to fly"
		info.next.Text = ""
		info.button.set(if chosen == wearing then "FLYING THIS ONE" else "FLY THIS PLANE", if chosen == wearing then "card" else "brass", chosen ~= wearing)
	else
		local label = PlaneModel.pieces(chosen)[built + 1].label
		local price = UiKit.piecePrice(chosen, built + 1)
		local short = price - view.parts
		local test = Kits.TestFlight.pieces
		caption.Text = if chosen == wearing then "Borrowed for your next flight" elseif built < test and view.loaner ~= chosen then `Piece {built + 1} of {TOTAL}: {label}. Test flight at {test}` else `Piece {built + 1} of {TOTAL}: {label}`
		info.next.Text = "Next: " .. label
		local key = chosen .. built
		if roomy and closeUp ~= key then
			closeUp = key
			info.pieceView.set(PlaneModel.split(chosen, lookFor(chosen))[Kits.PieceOrder[built + 1]])
		end
		info.setPrice(UiKit.comma(price), if short > 0 then Ui.Team[1].main else C.paperInk)
		info.button.set(if short > 0 then `{UiKit.comma(short)} MORE PARTS` else "SNAP IT ON", "brass", short <= 0)
	end
	drawStage(chosen)
end

-- Kit complete -----------------------------------------------------------------------------------------------

local leave: () -> ()
local party: (() -> ())? = nil

function Workbench.stopParty()
	if party then
		party()
	end
end

function Workbench.celebrate(id: string, done: (() -> ())?)
	Workbench.stopParty()
	local kit = Kits.Planes[id]
	local over = UiKit.screen("KitComplete", 70)
	UiKit.backdrop(over.root, 0.02)
	local rays = UiKit.group({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(10, 10) }, over.root)
	for i = 0, 11 do
		local ray = UiKit.new("Frame", {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1500, 46),
			Rotation = i * 15,
			BackgroundColor3 = if i % 2 == 0 then C.brass else C.navyLine,
		}, rays)
		UiKit.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 0.86),
				NumberSequenceKeypoint.new(0.5, 0.7),
				NumberSequenceKeypoint.new(0.65, 0.86),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, ray)
	end
	local plane = Avatars.build(id, lookFor(id), Players.LocalPlayer.UserId)
	local view = UiKit.view({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -30), Size = UDim2.new(0, 620, 1, -260) }, plane, { spin = true, yaw = 215, tilt = 12, aspect = 1.75, margin = 1 }, over.root)
	local title = UiKit.prize("KIT COMPLETE", 66, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(700, 80) }, over.root)
	UiKit.pop(title.gui, 1.6)
	UiKit.text(string.upper(kit.name), { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -122), Size = UDim2.fromOffset(600, 40) }, over.root, "display", 34, C.light, "Center")
	UiKit.text(kit.good, { AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -100), Size = UDim2.fromOffset(600, 26) }, over.root, "body", 19, C.mute, "Center")

	local t = 0
	local link = RunService.RenderStepped:Connect(function(dt)
		t += dt
		-- a fast lap that settles into a slow turn
		view.aim(215 + 400 * (1 - math.exp(-t * 1.6)) + t * 12, 12)
		PlaneModel.spin(plane, t * 38, t > 0.6)
		rays.Rotation = t * 6
	end)
	local function close()
		party = nil
		link:Disconnect()
		UiKit.closed("KitComplete")
		over.gui:Destroy()
		if opened then
			draw()
			UiKit.focus(info.button.gui)
		end
		if done then
			done()
		end
	end
	party = close
	local fly = UiKit.button({
		text = "FLY IT",
		kind = "brass",
		size = 28,
		sound = "UiEquip",
		onClick = function()
			close()
			UiKit.action("Equip", { slot = "Plane", id = id })
			-- straight off the bench and into the air
			if opened and not ctx.Results.isOpen() then
				after = true
				leave()
			end
		end,
		props = { AnchorPoint = V2(0, 1), Position = UDim2.new(0.5, 8, 1, -22), Size = UDim2.fromOffset(210, 66) },
	}, over.root)
	UiKit.button({
		text = if opened then "KEEP BUILDING" else "BACK",
		kind = "navy",
		size = 22,
		onClick = close,
		props = { AnchorPoint = V2(1, 1), Position = UDim2.new(0.5, -8, 1, -22), Size = UDim2.fromOffset(210, 66) },
	}, over.root)
	UiKit.open("KitComplete", close, fly.gui)
	UiKit.confetti(over.root, 60)
	UiKit.sound("KitDone")
end

-- Snapping a piece on ---------------------------------------------------------------------------------------------

function Workbench.kitModels(id: string, built: number): { Instance }
	return kitModels(id, built)
end

-- Off the frame, towards you, and home
function Workbench.fit(world: any, id: string, n: number, done: () -> ())
	local piece = Kits.PieceOrder[n]
	local sprue: any = nil
	for _, child in world:GetChildren() do
		if child:FindFirstChild(piece) and child:FindFirstChild(piece):IsA("Model") then
			sprue = child
		end
	end
	local from: CFrame = BELOW
	if sprue then
		from = sprue:FindFirstChild(piece).PrimaryPart.CFrame
		sprue:Destroy()
	end
	local rest = PlaneModel.sprue(id, n, lookFor(id))
	UiKit.place(rest, BELOW)
	rest.Parent = world
	local model = PlaneModel.split(id, lookFor(id), { scale = SCALE })[piece]
	local home: CFrame = ABOVE * (model.PrimaryPart :: BasePart).CFrame
	UiKit.place(model, from)
	model.Parent = world
	UiKit.count(0, 1, Ui.Time.snap, function(k)
		if model.Parent == nil then
			return -- they closed the page half way
		end
		local at = (from :: any):Lerp(home, k)
		UiKit.place(model, at + Vector3.new(0, 0, math.sin(k * math.pi) * -3))
	end, done)
end

local function snap(id: string, n: number)
	Workbench.fit(stage.world, id, n, function()
		if not opened then
			busy = false
			return
		end
		UiKit.sound("PieceSnap")
		stageScale.Scale = 1.05
		UiKit.tween(stageScale, 0.3, { Scale = 1 }, "Back")
		UiKit.confetti(stageBox, 10)
		task.wait(0.35)
		busy = false
		draw()
		if n >= TOTAL and opened then
			Workbench.celebrate(id)
		end
	end)
end

function Workbench.fly(id: string): boolean
	local answer = UiKit.action("TryPlane", { planeId = id })
	if answer.ok then
		UiKit.sound("UiEquip")
	end
	return answer.ok == true
end

local function try()
	if busy then
		return
	end
	busy = true
	local id = chosen
	local ok = Workbench.fly(id)
	busy = false
	if ok and opened then
		if ctx.Results.isOpen() or ctx.Home.benched() then
			UiKit.toast(`{Kits.Planes[id].name} is yours for the next match`)
			draw()
		else
			after = true
			leave()
		end
	else
		draw()
	end
end

local function press()
	local view = UiKit.profile
	if busy or not view then
		return
	end
	local id = chosen
	local built = UiKit.pieces(id)
	if built >= TOTAL then
		busy = true
		local answer = UiKit.action("Equip", { slot = "Plane", id = id })
		busy = false
		if answer.ok then
			UiKit.sound("UiEquip")
		end
		draw()
		return
	end
	busy = true
	info.button.set("SNAPPING ON", nil, false)
	local answer = UiKit.action("BuildPiece", { planeId = id })
	if answer.ok and opened then
		snap(id, built + 1)
	else
		busy = false
		draw()
	end
end

-- Page ---------------------------------------------------------------------------------------------------------------

local function buildList(page: any)
	local list = UiKit.new("ScrollingFrame", {
		Size = UDim2.new(0, 214, 1, 0),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.brass,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, page)
	UiKit.pad(list, 3, 3)
	UiKit.list(list, false, 8)
	for i, id in ids do
		local kit = Kits.Planes[id]
		local hit = UiKit.new("TextButton", { Name = id, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 74) }, list)
		local plate = UiKit.plate({ Size = UDim2.fromScale(1, 1) }, hit, 10, 0, 0)
		local edge = plate.body:FindFirstChildOfClass("UIStroke")
		UiKit.view({ Position = UDim2.fromOffset(4, 5), Size = UDim2.fromOffset(88, 64) }, PlaneModel.build(id, { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 1 }, { detail = false }), { yaw = 215, tilt = 24, margin = 1 }, plate.body)
		local name = UiKit.text(string.upper(kit.name), { Position = UDim2.fromOffset(98, 9), Size = UDim2.new(1, -100, 0, 26) }, plate.body, "head", 21)
		local state = UiKit.text("", { Position = UDim2.fromOffset(98, 34), Size = UDim2.new(1, -100, 0, 18) }, plate.body, "body", 14, C.mute)
		local bar = UiKit.bar({ Position = UDim2.fromOffset(98, 56), Size = UDim2.new(1, -112, 0, 7) }, plate.body, C.brassUp, C.brass)
		UiKit.ring(hit, 10)
		hit.Activated:Connect(function()
			if busy then
				return
			end
			UiKit.sound("UiTap")
			chosen = id
			draw()
		end)
		local rank, setRank = UiKit.rank(0, { Position = UDim2.fromOffset(98, 55), Size = UDim2.fromOffset(80, 10) }, plate.body)
		rows[id] = { rank = rank, setRank = setRank, gui = hit, edge = edge, name = name, state = state, bar = bar }
	end
end

local function buildStage(page: any)
	stageBox = UiKit.group({ Position = UDim2.fromOffset(226, 0), Size = UDim2.new(1, -544, 1, 0) }, page)
	stageScale = UiKit.new("UIScale", {}, stageBox)
	UiKit.mat(stageBox)
	caption = UiKit.text("", { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 30), ZIndex = 4 }, stageBox, "head", 20, C.light)
	stage = UiKit.view({ Position = UDim2.fromOffset(4, 36), Size = UDim2.new(1, -8, 1, -84), ZIndex = 2 }, nil, { yaw = 180, tilt = 6, fov = 22, margin = 1, aspect = 1, ambient = Color3.fromRGB(168, 172, 190) }, stageBox)
	dotRow = UiKit.group({ AnchorPoint = V2(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, 30), ZIndex = 4 }, stageBox)
	UiKit.list(dotRow, true, 6, "Center", "Center")
	for i = 1, TOTAL do
		local box = UiKit.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(32, 28), BackgroundColor3 = C.navyUp }, dotRow)
		UiKit.corner(box, 6)
		UiKit.stroke(box, C.ink, 1.5, 0.4)
		pieceDots[i] = { box = box, number = UiKit.text(tostring(i), { Size = UDim2.fromScale(1, 0.97) }, box, "head", 17, C.mute, "Center") }
	end
end

local function sign(plus: boolean, y: number, parent: any): any
	local color = if plus then C.good else Ui.Team[1].main
	local disc = UiKit.new("Frame", { Position = UDim2.fromOffset(18, y + 2), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = color }, parent)
	UiKit.corner(disc)
	UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(11, 3), BackgroundColor3 = C.light }, disc)
	if plus then
		UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(3, 11), BackgroundColor3 = C.light }, disc)
	end
	return UiKit.text("", { Position = UDim2.fromOffset(46, y), Size = UDim2.new(1, -56, 0, 24) }, parent, "body", 15, C.paperInk)
end

local function buildInfo(page: any)
	local card = UiKit.card({ AnchorPoint = V2(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 306, 1, 0) }, page, 12)
	local limit = UiKit.new("UISizeConstraint", { MaxSize = V2(306, 420) }, card.holder)
	local body = card.body
	info = {
		name = UiKit.text("", { Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(180, 44) }, body, "display", 36, C.paperInk),
		role = UiKit.text("", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(120, 28) }, body, "body", 16, C.paperMute, "Right"),
		bars = {},
	} :: any
	UiKit.rule({ Position = UDim2.fromOffset(18, 54), Size = UDim2.new(1, -36, 0, 2) }, body, C.paperInk, 0.1)
	info.good = sign(true, 64, body)
	info.weak = sign(false, 91, body)
	for i, def in Ui.Bars do
		local y = 126 + (i - 1) * 27
		UiKit.text(def.label, { Position = UDim2.fromOffset(18, y), Size = UDim2.fromOffset(106, 22) }, body, "body", 14, C.paperInk)
		local bar = UiKit.bar({ Position = UDim2.fromOffset(126, y + 6), Size = UDim2.new(1, -146, 0, 11) }, body, C.brassUp, C.brass, true)
		local tick = UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(4, 20), BackgroundColor3 = Ui.Team[1].main, ZIndex = 4 }, bar.gui)
		UiKit.corner(tick, 2)
		UiKit.stroke(tick, C.cream, 1.5)
		info.bars[i] = { bar = bar, tick = tick }
	end
	info.note = UiKit.group({ Position = UDim2.fromOffset(18, 262), Size = UDim2.new(1, -36, 0, 20) }, body)
	local tick = UiKit.new("Frame", { Position = UDim2.fromOffset(110, 2), Size = UDim2.fromOffset(4, 16), BackgroundColor3 = Ui.Team[1].main }, info.note)
	UiKit.corner(tick, 2)
	UiKit.text("the plane you fly now", { Position = UDim2.fromOffset(120, 0), Size = UDim2.new(1, -120, 1, 0) }, info.note, "body", 14, C.paperMute)
	info.piece = UiKit.group({ Position = UDim2.fromOffset(18, 290), Size = UDim2.new(1, -36, 1, -424) }, body)
	UiKit.mat(info.piece)
	-- an owned plane: the five things flying it adds to it
	info.ladder = UiKit.group({ Position = UDim2.fromOffset(18, 288), Size = UDim2.new(1, -36, 0, 200) }, body)
	UiKit.text("MASTERY", { Size = UDim2.new(1, 0, 0, 26) }, info.ladder, "head", 19, C.paperInk)
	info.rungs = {}
	for i, name in Ui.Mastery do
		local y = 30 + (i - 1) * 32
		UiKit.rule({ Position = UDim2.fromOffset(0, y) }, info.ladder)
		local dot = UiKit.new("Frame", { Position = UDim2.fromOffset(2, y + 9), Size = UDim2.fromOffset(16, 14) }, info.ladder)
		UiKit.corner(dot, 3)
		info.rungs[i] = {
			dot = dot,
			name = UiKit.text(name, { Position = UDim2.fromOffset(30, y + 1), Size = UDim2.new(1, -100, 0, 30) }, info.ladder, "body", 15, C.paperInk),
			tick = UiKit.text("", { AnchorPoint = V2(1, 0), Position = UDim2.new(1, 0, 0, y + 1), Size = UDim2.fromOffset(70, 30) }, info.ladder, "head", 16, C.paperMute, "Right"),
		}
	end
	info.pieceView = UiKit.view({ Size = UDim2.fromScale(1, 1), ZIndex = 2 }, nil, { yaw = 215, tilt = 18, margin = 1.15, aspect = 1.5 }, info.piece)
	screen.onLayout(function(s)
		local tall = math.min(s.height - 104, 760)
		roomy = tall > 540
		ladders = tall >= 612
		limit.MaxSize = V2(306, if roomy then 640 else 420)
		info.pieceView.shape(270 / math.max(math.min(tall, 640) - 424, 60))
	end)
	local foot = UiKit.group({ AnchorPoint = V2(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 122) }, body)
	UiKit.rule({ Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 0, 1) }, foot)
	info.next = UiKit.text("", { Position = UDim2.fromOffset(18, 6), Size = UDim2.new(1, -140, 0, 34) }, foot, "body", 16, C.paperInk)
	info.price, info.setPrice = UiKit.price("0", 25, C.paperInk, { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -18, 0, 5), Size = UDim2.fromOffset(110, 34) }, foot, "End")
	info.rankLine = UiKit.text("", { Position = UDim2.fromOffset(18, 5), Size = UDim2.new(1, -110, 0, 22) }, foot, "body", 15, C.paperInk)
	info.rank, info.setRank = UiKit.rank(0, { AnchorPoint = V2(1, 0), Position = UDim2.new(1, -16, 0, 11), Size = UDim2.fromOffset(70, 11) }, foot, true)
	info.rankBar = UiKit.bar({ Position = UDim2.fromOffset(18, 28), Size = UDim2.new(1, -36, 0, 6) }, foot, C.brassUp, C.brass, true)
	info.try = UiKit.button({
		text = "",
		kind = "good",
		size = 20,
		onClick = try,
		props = { Name = "Try", AnchorPoint = V2(1, 1), Position = UDim2.new(1, -16, 1, -14), Size = UDim2.new(0.44, -20, 0, 64), Visible = false },
	}, foot)
	info.button = UiKit.button({
		text = "",
		kind = "brass",
		size = 26,
		onClick = press,
		props = { Name = "Build", AnchorPoint = V2(0, 1), Position = UDim2.new(0, 16, 1, -14), Size = UDim2.new(1, -32, 0, 64) },
	}, foot)
end

leave = function()
	local flying = after
	Workbench.close()
	if flying then
		ctx.Home.play()
	end
end

local function build()
	screen = UiKit.screen("Workbench", 30)
	UiKit.backdrop(screen.root, 0.04)
	header = UiKit.header(screen.root, "WORKBENCH", "Snap on pieces. Finish a kit, fly it.", leave)
	UiKit.button({
		text = "LOOKS",
		kind = "navy",
		size = 20,
		onClick = function()
			Workbench.close()
			ctx.ShopUi.open()
		end,
		props = { Name = "Looks", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -290, 0, 8), Size = UDim2.fromOffset(110, Ui.Touch) },
	}, header.gui)
	local page = UiKit.group({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.new(1, -40, 1, -104) }, screen.root)
	UiKit.new("UISizeConstraint", { MaxSize = V2(1360, 760) }, page)
	buildList(page)
	buildStage(page)
	buildInfo(page)
	screen.onLayout(function(s)
		-- the stage frames its models for the shape it has on this screen
		stage.shape(math.max(100, math.min(s.width - 40, 1360) - 552) / math.max(100, math.min(s.height - 104, 760) - 84))
	end)
	screen.show(false)
end

function Workbench.after()
	after = true
	header.close.set("FLY AGAIN", "brass")
end

function Workbench.isOpen(): boolean
	return opened
end

function Workbench.open(planeId: string?, afterMatch: boolean?)
	if opened then
		return
	end
	opened = true
	after = afterMatch == true or ctx.Home.benched()
	header.close.set(if after then "FLY AGAIN" else "BACK", if after then "brass" else "navy")
	chosen = planeId or (UiKit.nextKit()) or (UiKit.myLook())
	drawn, closeUp = "", ""
	screen.show(true)
	draw()
	UiKit.sound("UiOpen")
	UiKit.open("Workbench", leave, info.button.gui)
end

function Workbench.close()
	if not opened then
		return
	end
	opened = false
	screen.show(false)
	info.pieceView.set(nil)
	stage.set(nil) -- hundreds of parts nobody is looking at
	turning = nil
	UiKit.closed("Workbench")
	ctx.Home.refocus()
end

function Workbench.init(context: any)
	ctx = context
	UiKit.start(context)
	build()
	UiKit.onProfile(draw)
end

function Workbench.start(_context: any)
	Avatars.onReady(function()
		draw() -- you, on the stand
	end)
	RunService.RenderStepped:Connect(function(dt)
		if not opened then
			return
		end
		clock += dt
		if turning then
			stage.aim(210 + clock * Ui.Time.turn, 14)
			PlaneModel.spin(turning, clock * 24, true)
		elseif not busy then
			stage.aim(180 + math.sin(clock * 0.7) * 9, 6)
		end
	end)
end

return Workbench
