--!strict
-- Who got whom (three quiet lines, top right) and the big moments (one banner at a time, upper middle).
--   Feed.banner(title, sub?, team?, priority?)     team colors the plate; 0 or nil is brass
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Shared
local Match = require(Shared.Config.Match)
local Net = require(Shared.Net)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V2 = Vector2.new
local Feed = {}

local screen: UiKit.Screen
local lines: any
local banner: { box: any, body: any, paint: any, edge: any, title: any, sub: any }
type Moment = { title: string, sub: string, team: number, priority: number, born: number }
local queue: { Moment } = {}
local showing, lowered = false, false
local order = 0
local live: { any } = {}

-- Kill feed --------------------------------------------------------------------------------------------------

local function addLine(by: number?, victim: number, weapon: string)
	order += 1
	local me = UiKit.mySlot()
	local victimName = UiKit.nameOf(victim)
	local name = if by and by ~= victim and by ~= 0 then (UiKit.nameOf(by)) else ""
	local mine = me ~= nil and (by == me or victim == me)
	local row = UiKit.new("Frame", {
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = if mine then C.navyUp else C.ink,
		BackgroundTransparency = if mine then 0.1 else 0.45,
	}, lines)
	UiKit.corner(row, 6)
	if mine then
		UiKit.stroke(row, C.brass, 1.25, 0.2)
	end
	UiKit.pad(row, 9, 0)
	UiKit.list(row, true, 7, "Start", "Center")
	local function who(slot: number, label: string, at: number)
		local team = UiKit.teamOf(slot)
		UiKit.mark(team, 10, { LayoutOrder = at }, row)
		UiKit.text(label, { LayoutOrder = at + 1, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X }, row, "body", 14, UiKit.teamColors(team).up:Lerp(Color3.new(1, 1, 1), 0.5))
	end
	local how = "crashed"
	if name ~= "" and by then
		who(by, name, 1)
		local def = Ui.Special[weapon]
		how = if def then string.lower(def.short) else "got"
		if weapon == "pellet" then
			how = "got"
		end
		UiKit.text(how, { LayoutOrder = 4, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X }, row, "head", 14, C.mute)
		who(victim, victimName, 5)
	else
		who(victim, victimName, 1)
		UiKit.text(how, { LayoutOrder = 4, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X }, row, "head", 14, C.mute)
	end
	table.insert(live, row)
	while #live > 3 do
		table.remove(live, 1):Destroy()
	end
	task.delay(Ui.Time.feed, function()
		local i = table.find(live, row)
		if i then
			table.remove(live, i)
			row:Destroy()
		end
	end)
end

-- Banners -------------------------------------------------------------------------------------------------------

-- On a phone there is no room for a tutorial line and a banner above the aim: news waits for the line to go
local function held(): boolean
	return lowered and screen.height < 600
end

local function nextBanner()
	local now = UiKit.now()
	local pick: Moment? = nil
	for i = #queue, 1, -1 do
		if now - queue[i].born > 4 then
			table.remove(queue, i)
		end
	end
	for _, moment in queue do
		if not pick or moment.priority > pick.priority then
			pick = moment
		end
	end
	if not pick or held() then
		showing = false
		banner.box.Visible = false
		return
	end
	table.remove(queue, table.find(queue, pick) :: number)
	showing = true
	local team = pick.team
	local colors = if team == 0 then { up = C.brassUp, main = C.brass, down = C.brassDown } else UiKit.teamColors(team)
	banner.paint.Color = if team == 0 then ColorSequence.new(C.brassUp, C.brass) else ColorSequence.new(colors.main, colors.down)
	banner.edge.Color = if team == 0 then Color3.fromRGB(255, 244, 212) else colors.up
	local ink = if team == 0 then Color3.fromRGB(52, 30, 6) else C.light
	banner.title.Text, banner.title.TextColor3 = pick.title, ink
	banner.sub.Text, banner.sub.TextColor3 = pick.sub, ink
	-- everyday news stays small; only the big moments take the big plate
	local small = pick.sub == ""
	-- on a phone the aim is close: thinner plates, gone sooner
	local phone = screen.height < 600
	local tall = if small then (if phone then 32 else 42) else (if phone then 54 else 62)
	local letter = if small then (if phone then 19 else 23) else (if phone then 27 else 32)
	banner.title.Position = UDim2.fromOffset(20, if phone then 0 else 3)
	banner.title.Size = UDim2.new(1, -40, 0, if small then tall - 2 else (if phone then 34 else 40))
	banner.title.TextSize = letter
	banner.sub.Position = UDim2.fromOffset(20, if phone then 31 else 38)
	local width = math.clamp(math.max(#pick.title * letter * 0.55, #pick.sub * 9.5) + 64, 140, 560)
	banner.box.Visible = true
	banner.box.Size = UDim2.fromOffset(width * 0.7, tall)
	banner.body.GroupTransparency = 0.4
	UiKit.tween(banner.box, 0.28, { Size = UDim2.fromOffset(width, tall) }, "Back")
	UiKit.tween(banner.body, 0.15, { GroupTransparency = 0 })
	task.delay(if phone and small then Ui.Time.bannerPhone else Ui.Time.banner, function()
		UiKit.tween(banner.body, 0.18, { GroupTransparency = 1 })
		task.wait(0.2)
		nextBanner()
	end)
end

function Feed.banner(title: string, sub: string?, team: number?, priority: number?)
	table.insert(queue, { title = title, sub = sub or "", team = team or 0, priority = priority or 1, born = UiKit.now() })
	if #queue > 4 then
		table.remove(queue, 1)
	end
	if not showing and not held() then
		nextBanner()
	end
end

local WAITS: { [string]: (any, number?) -> () } = {}

function WAITS.Down(data, me)
	addLine(data.by, data.slot, tostring(data.weapon or ""))
	if me and data.by == me and data.slot ~= me then
		Feed.banner(string.upper((UiKit.nameOf(data.slot))) .. " DOWN", "", 0, 2)
	elseif me and data.assist == me then
		Feed.banner("ASSIST", "", 0, 1)
	end
end

function WAITS.Capture(data, me)
	local team = data.team or 0
	if team == 0 then
		return
	end
	local name = string.upper(Ui.RoomNames[data.room] or tostring(data.room))
	local helped = me ~= nil and type(data.slots) == "table" and table.find(data.slots, me) ~= nil
	Feed.banner(`{name} IS {string.upper(Ui.Team[team].name)}`, if helped then "You turned it" else "", team, 4)
end

function WAITS.Streak(data, me)
	local name = ""
	for _, streak in Match.Streaks do
		if streak.count == data.count then
			name = streak.text
		end
	end
	if name ~= "" then
		if data.slot == me then
			Feed.banner(string.upper(name), `{data.count} planes without going down`, 0, 3)
		else
			Feed.banner(string.upper(name), (UiKit.nameOf(data.slot)), UiKit.teamOf(data.slot), 0)
		end
	end
end

function WAITS.Train(data, me)
	if data.state == "coming" then
		Feed.banner("THE TRAIN IS COMING", "First plane to it wins the big firework", 0, 4)
	elseif data.state == "taken" and data.slot then
		local mine = data.slot == me
		Feed.banner(if mine then "YOU HAVE THE FIREWORK" else "FIREWORK TAKEN", if mine then "Burst it in an enemy room" else (UiKit.nameOf(data.slot)), if mine then 0 else UiKit.teamOf(data.slot), 4)
	end
end

function WAITS.Phase(data, me)
	if data.phase == "Playing" then
		local team = UiKit.teamOf(me)
		Feed.banner("MATCH ON", if team ~= 0 then `You fly for {Ui.Team[team].name}. Light the rooms!` else "", team, 5)
	elseif data.phase == "Finale" then
		Feed.banner("LAST MINUTE", "Every room scores double", 0, 6)
	end
end

function WAITS.Notice(data)
	if type(data.text) == "string" then
		UiKit.toast(data.text)
	end
end

-- Moves banners down while the tutorial uses their place
function Feed.lower(on: boolean)
	lowered = on
	banner.box.Position = UDim2.new(0.5, 0, 0, if on then 182 else 108)
	if not on and not showing then
		nextBanner()
	end
end

-- Something is using the place under the score
function Feed.busy(): boolean
	return showing or lowered
end

function Feed.visible(on: boolean)
	screen.show(on)
	if not on then
		table.clear(queue)
	end
end

function Feed.init(context: any)
	UiKit.start(context)
	screen = UiKit.screen("Feed", 7)
	lines = UiKit.group({ Name = "Lines", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 82), Size = UDim2.fromOffset(330, 90) }, screen.root)
	UiKit.list(lines, false, 4, "Start", "End")
	local box = UiKit.group({ Name = "Banner", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 108), Size = UDim2.fromOffset(420, 62), Visible = false }, screen.root)
	local body, paint = UiKit.canvas({ Size = UDim2.fromScale(1, 1) }, box, C.brassUp, C.brass, 10)
	local edge = UiKit.stroke(body, C.light, 1.5, 0.2)
	-- a printed band at each end, like the side of the box
	for i = 0, 1 do
		UiKit.new("Frame", { Position = UDim2.new(i, if i == 0 then 10 else -14, 0, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55 }, body)
	end
	banner = {
		box = box,
		body = body,
		paint = paint,
		edge = edge,
		title = UiKit.text("", { Position = UDim2.fromOffset(20, 3), Size = UDim2.new(1, -40, 0, 40) }, body, "display", 32, C.light, "Center"),
		sub = UiKit.text("", { Position = UDim2.fromOffset(20, 38), Size = UDim2.new(1, -40, 0, 18) }, body, "body", 15, C.light, "Center"),
	}
	screen.show(false)
end

function Feed.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local handler = WAITS[kind]
		if handler and type(data) == "table" and (screen.gui.Enabled or kind == "Notice") then
			handler(data, UiKit.mySlot())
		end
	end)
	-- friends arriving is worth knowing: they fly on your side and both of you earn more
	Players.PlayerAdded:Connect(function(player: Player)
		local ok, friend = pcall(function()
			return Players.LocalPlayer:IsFriendsWithAsync(player.UserId)
		end)
		if ok and friend then
			UiKit.toast(`{player.DisplayName} joined. You both earn 10% more`)
		end
	end)
end

return Feed
