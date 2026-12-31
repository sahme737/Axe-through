--!strict
-- Who got whom (three quiet lines, top right) and the one place for big moments, just under the bases.
--   Feed.banner(title, sub?, team?, priority?)     news: colors by team, 0 or nil is brass. From Ui.Fight.loud up it is never lost:
--                                                  it waits its turn for as long as `still` says it is true
--   Feed.mine(entry)                               something you did. Never lost, and waits only for loud news: whatever you do within
--                                                  Config.Ui.Time.merge seconds becomes one callout, the best one as headline
--   Feed.reward(reason, parts): boolean            true: it goes into the next line about you, so the HUD shows no "+4" of its own
-- In a fight one message at a time: a missile warning silences all of it, and what was hardly read comes back. Lines about you and
-- banners from Ui.Fight.loud up take turns; smaller banners wait for the end of the fight. Nothing stays longer than Time.calloutMost.
--   Feed.busy()                                    the place is taken: the HUD keeps its own line back
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Goals = require(Shared.Config.Goals)
local HouseMap = require(Shared.Maps.House)
local Match = require(Shared.Config.Match)
local Missions = require(Shared.Config.Missions)
local Net = require(Shared.Net)
local TargetRules = require(Shared.TargetRules)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)
local Warnings = require(script.Parent.Parent.Warnings)

local C = Ui.Color
local V2 = Vector2.new
local Feed = {}

type Moment = { title: string, sub: string, team: number, priority: number, born: number, up: Color3?, down: Color3?, size: number?, still: (() -> boolean)? }
-- size 0: a slim plate; 1-3: big letters. `short` is how it reads when something better is the headline.
export type Mine = { title: string, sub: string?, short: string, rank: number, size: number, parts: number, up: Color3?, down: Color3?, at: number? }

local ctx: any
local screen: UiKit.Screen
local lines: any
local banner: { box: any, body: any, paint: any, edge: any, title: any, sub: any }
local prize: { box: any, letters: UiKit.Prize, glow: any, lines: { any }, tag: any, sub: any, reward: any, setReward: (string, Color3?) -> (), coin: any, bits: any, scale: any }
local queue: { Moment } = {}
local showing, lowered = false, false
local mine: { Mine } = {} -- on screen now, when it is yours
local since, serial = 0, 0
local order = 0
local live: { any } = {}

-- Kill feed --------------------------------------------------------------------------------------------------

local function pushLine(row: any)
	for _, d in row:GetDescendants() do -- quiet: it is there if you look for it
		if d:IsA("TextLabel") then
			d.TextTransparency = 0.25
		end
	end
	table.insert(live, row)
	while #live > (if ctx.Hud.fighting() then 1 else 2) do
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

local function blankLine(yours: boolean): any
	order += 1
	local row = UiKit.new("Frame", {
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = if yours then C.navyUp else C.ink,
		BackgroundTransparency = if yours then 0.4 else 0.7,
	}, lines)
	UiKit.corner(row, 6)
	if yours then
		UiKit.stroke(row, C.brass, 1.25, 0.5)
	end
	UiKit.pad(row, 9, 0)
	UiKit.list(row, true, 7, "Start", "Center")
	return row
end

local function who(row: any, slot: number, at: number)
	local team = UiKit.teamOf(slot)
	UiKit.mark(team, 10, { LayoutOrder = at }, row)
	UiKit.text((UiKit.nameOf(slot)), { LayoutOrder = at + 1, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X }, row, "body", 14, UiKit.teamColors(team).up:Lerp(Color3.new(1, 1, 1), 0.5))
end

local function how(row: any, words: string, color: Color3)
	UiKit.text(words, { LayoutOrder = 4, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X }, row, "head", 14, color)
end

-- Somebody else's great moment: worth a line, not your screen
local function praise(slot: number, words: string)
	local row = blankLine(false)
	who(row, slot, 1)
	how(row, words, C.brassUp)
	pushLine(row)
end

local function addLine(by: number?, victim: number, weapon: string)
	local me = UiKit.mySlot()
	if me and by == me and victim ~= me then
		return -- your own has the big line
	end
	local row = blankLine(me ~= nil and (by == me or victim == me))
	if by and by ~= victim and by ~= 0 and (UiKit.nameOf(by)) ~= "" then
		who(row, by, 1)
		local def = Ui.Special[weapon]
		how(row, if def and weapon ~= "pellet" then string.lower(def.short) else "got", C.mute)
		who(row, victim, 5)
	else
		who(row, victim, 1)
		how(row, "crashed", C.mute)
	end
	pushLine(row)
end

-- The place under the bases ---------------------------------------------------------------------------------------

local GOLD_INK = C.onBrass
local nextUp: () -> ()

local function phone(): boolean
	return screen.height < 600
end

-- A plane you took down bursts first: news and praise wait for it (Time.burst)
local bursting = 0
local later: { Mine } = {}
local loud = 0 -- priority of the banner that is up
local newsNext = false -- you had your line and loud news is waiting: it goes first
local current: Moment? = nil -- the banner that is up
local drawnAt = 0
local owed, paid = 0, 0 -- parts waiting for a line; parts in the line that is up

local function hushed(): boolean
	return bursting > 0 or Warnings.showing == "missile"
end

-- On a phone there is no room for a tutorial line and a banner above the aim: news waits for the line to go
local function held(): boolean
	return (lowered and phone()) or hushed()
end

-- The best news that may be shown now; throws away what is no longer true, or too small to have waited
local function news(): Moment?
	local now = UiKit.now()
	local fighting = ctx.Hud.fighting()
	local pick: Moment? = nil
	for i = #queue, 1, -1 do
		local moment = queue[i]
		local age = now - moment.born
		local big = moment.priority >= Ui.Fight.loud
		-- the event can arrive a moment before the state it is about
		if (not big and age > 4) or (moment.still and age > 1 and not moment.still()) then
			table.remove(queue, i)
		elseif (big or not fighting) and (not pick or moment.priority >= pick.priority) then
			pick = moment
		end
	end
	return pick
end

local function clear()
	newsNext = newsNext or #mine > 0
	current = nil
	serial += 1
	showing = false
	table.clear(mine)
	banner.box.Visible = false
	prize.box.Visible = false
	ctx.Tutorial.cover(bursting > 0)
end

-- Seconds until your line has to be gone, however much joined it (the last bit is it leaving)
local function remaining(): number
	return if #mine > 0 then since + Ui.Time.calloutMost - 0.14 - UiKit.now() else Ui.Time.calloutMost - 0.14
end

-- Keeps what is on screen for `time`, then puts it away and brings the next
local function hold(time: number, away: () -> ())
	serial += 1
	local now = serial
	task.delay(time, function()
		if now ~= serial then
			return
		end
		away()
		task.wait(0.14)
		if now == serial then
			clear()
			nextUp()
		end
	end)
end

local function plate(title: string, sub: string, team: number, time: number)
	local colors = if team == 0 then { up = C.brassUp, main = C.brass, down = C.brassDown } else UiKit.teamColors(team)
	local ink = if team == 0 then GOLD_INK else C.light
	prize.box.Visible = false
	banner.paint.Color = if team == 0 then ColorSequence.new(C.brassUp, C.brass) else ColorSequence.new(colors.main, colors.down)
	banner.edge.Color = if team == 0 then C.brassUp else colors.up
	banner.title.Text, banner.title.TextColor3 = title, ink
	banner.sub.Text, banner.sub.TextColor3 = sub, ink
	local small = sub == ""
	-- on a phone the aim is close: thinner plates, gone sooner
	local tight = phone()
	local tall = if small then (if tight then 32 else 40) else (if tight then 54 else 62)
	local letter = if small then (if tight then 19 else 23) else (if tight then 27 else 32)
	banner.title.Position = UDim2.fromOffset(20, if tight or small then 0 else 3)
	banner.title.Size = UDim2.new(1, -40, 0, if small then tall - 2 else (if tight then 34 else 40))
	banner.title.TextSize = letter
	banner.sub.Position = UDim2.fromOffset(20, if tight then 31 else 38)
	local width = math.clamp(math.max(#title * letter * 0.55, #sub * 9.5) + 64, 140, 560)
	banner.box.Position = UDim2.new(0.5, 0, 0, if lowered and #mine == 0 then 182 else 108)
	banner.box.Visible = true
	banner.box.Size = UDim2.fromOffset(width * 0.7, tall)
	banner.body.GroupTransparency = 0.4
	UiKit.tween(banner.box, 0.28, { Size = UDim2.fromOffset(width, tall) }, "Back")
	UiKit.tween(banner.body, 0.15, { GroupTransparency = 0 })
	hold(math.min(time, remaining()), function()
		UiKit.tween(banner.body, 0.12, { GroupTransparency = 1 })
	end)
end

type Call = { title: string, sub: string, reward: string, coin: boolean, size: number, up: Color3, down: Color3, joined: boolean }
-- Big letters that land, throw sparks and leave
local function callout(call: Call)
	local size, up = call.size, call.up
	local tight = phone()
	local letter = (if tight then Ui.Callout.phone else Ui.Callout.desk)[size]
	banner.box.Visible = false
	prize.box.Position = UDim2.new(0.5, 0, 0, if lowered and #mine == 0 then 176 else 100)
	prize.box.Visible = true
	prize.letters.gui.Size = UDim2.new(1, 0, 0, letter * 1.2)
	prize.letters.set(call.title, up, call.down, letter)
	local wide = prize.letters.width()
	prize.glow.Size = UDim2.fromOffset(wide + 300, letter * 1.35)
	for i, line in prize.lines do
		line.BackgroundColor3 = up
		line.Position = UDim2.new(0.5, (if i == 1 then -1 else 1) * (wide / 2 + 16), 0, letter * 0.64)
		line.Size = UDim2.fromOffset(0, 4)
		UiKit.tween(line, 0.35, { Size = UDim2.fromOffset(if tight then 54 else 84, 4) })
	end
	local sub, reward = call.sub, call.reward
	local worth = if reward == "" then 0 elseif call.coin then 66 else #reward * 9 + 16
	prize.tag.Visible = sub ~= "" or reward ~= ""
	prize.tag.Position = UDim2.new(0.5, 0, 0, letter * 1.2 + 1)
	prize.tag.Size = UDim2.fromOffset((if sub ~= "" then #sub * 8.6 + 24 else 0) + worth, 25)
	prize.sub.Text = sub
	prize.sub.Size = UDim2.new(1, -worth - 14, 1, -1)
	prize.setReward(reward)
	prize.reward.Visible = reward ~= ""
	prize.reward.Position = if sub == "" then UDim2.fromScale(1, 0) else UDim2.new(1, -4, 0, 0)
	prize.reward.Size = UDim2.new(0, worth, 1, 0)
	prize.coin.Visible = call.coin
	UiKit.pop(prize.box, if call.joined then 1.22 else 1.5 + size * 0.12)
	-- sparks: little brass filings, more of them for bigger moments
	for _, old in prize.bits:GetChildren() do
		old:Destroy()
	end
	for i = 1, size * 8 do
		local a = i * 2.39996
		local reach = letter * (1.1 + (i * 7 % 5) * 0.28)
		local bit = UiKit.new("Frame", {
			AnchorPoint = V2(0.5, 0.5),
			Position = UDim2.new(0.5, math.cos(a) * wide * 0.4, 0, letter * 0.6 + math.sin(a) * 8),
			Size = UDim2.fromOffset(5 + i % 3 * 4, 4),
			Rotation = math.deg(a),
			BackgroundColor3 = if i % 3 == 0 then C.light else up,
		}, prize.bits)
		UiKit.tween(bit, 0.45 + (i % 4) * 0.08, {
			Position = UDim2.new(0.5, math.cos(a) * (wide * 0.5 + reach), 0, letter * 0.6 + math.sin(a) * reach * 0.6),
			BackgroundTransparency = 1,
		}, "Quad")
	end
	-- what joins does not start the clock again
	hold(math.min(Ui.Time.callout[size], remaining()), function()
		UiKit.tween(prize.scale, 0.13, { Scale = 0 }, "Quad", "In")
	end)
end

local function drawMine(joined: boolean)
	local best = mine[1]
	local parts = paid
	for _, entry in mine do
		if entry.rank > best.rank then
			best = entry
		end
		parts += entry.parts
	end
	local also: { string } = {}
	if best.sub then
		table.insert(also, best.sub)
	end
	for _, entry in mine do
		if entry ~= best and not table.find(also, entry.short) then
			table.insert(also, entry.short)
		end
	end
	showing = true
	ctx.Tutorial.cover(true)
	if best.size == 0 then
		plate(if parts > 0 then `{best.title}  +{parts}` else best.title, "", 0, if phone() then Ui.Time.bannerPhone else Ui.Time.banner)
		return
	end
	callout({
		title = best.title,
		sub = table.concat(also, "  +  ", 1, math.min(#also, 2)), -- the headline says it, the tag only adds
		reward = if parts > 0 then `+{parts}` else "",
		coin = parts > 0,
		size = best.size,
		up = best.up or C.brassUp,
		down = best.down or C.brass,
		joined = joined,
	})
end

function Feed.mine(entry: Mine)
	if not screen.gui.Enabled then
		return
	end
	local top = 0
	for _, other in mine do
		top = math.max(top, other.rank)
	end
	if hushed() or (showing and #mine == 0 and loud >= Ui.Fight.loud) then
		table.insert(later, entry)
		return
	end
	local now = UiKit.now()
	-- in a fight something smaller joins what is up instead of pushing it away
	local joined = #mine > 0 and remaining() >= Ui.Time.read and (now - since < Ui.Time.merge or (ctx.Hud.fighting() and top >= entry.rank))
	if #mine > 0 and not joined then
		local pick = news()
		if top >= entry.rank or (pick and pick.priority >= Ui.Fight.loud and not held()) then
			table.insert(later, entry) -- what is up is almost over: this comes after it, or after the news that waits
			return
		end
	end
	entry.at = now
	if not joined then
		table.clear(mine)
		since, paid = now, 0
	end
	table.insert(mine, entry)
	loud, current, drawnAt = 0, nil, now
	paid += owed
	owed = 0
	drawMine(joined)
end

function Feed.reward(reason: string, parts: number): boolean
	if reason == "moment" or reason == "medal" then
		return true -- its callout has them already
	elseif not screen.gui.Enabled or not (bursting > 0 or #mine > 0 or ctx.Hud.fighting()) then
		return false
	end
	owed += math.floor(parts)
	return true
end

nextUp = function()
	local pick = news()
	if #later > 0 and not hushed() and not (pick and newsNext and not held()) then -- what you did takes the place of a tutorial line
		if showing and #mine == 0 and loud >= Ui.Fight.loud then
			return -- that is read to its end
		end
		local waiting = later
		later = {}
		for _, entry in waiting do
			Feed.mine(entry)
		end
		return
	end
	if not pick or showing or held() then
		return
	end
	table.remove(queue, table.find(queue, pick) :: number)
	showing, loud, newsNext = true, pick.priority, false
	current, drawnAt = pick, UiKit.now()
	if pick.up and pick.down then
		callout({ title = pick.title, sub = pick.sub, reward = "", coin = false, size = pick.size or 2, up = pick.up, down = pick.down, joined = false })
	else
		plate(pick.title, pick.sub, pick.team, Ui.Time.banner)
	end
end

function Feed.banner(title: string, sub: string?, team: number?, priority: number?, up: Color3?, down: Color3?, size: number?, still: (() -> boolean)?)
	table.insert(queue, { title = title, sub = sub or "", team = team or 0, priority = priority or 1, born = UiKit.now(), up = up, down = down, size = size, still = still })
	if #queue > 4 then -- the least important goes, the oldest of those
		local least = 1
		for i, moment in queue do
			if moment.priority < queue[least].priority then
				least = i
			end
		end
		table.remove(queue, least)
	end
	if not showing and not held() then
		nextUp()
	end
end

-- What happens in the match ---------------------------------------------------------------------------------------

local WAITS: { [string]: (any, number?) -> () } = {}

function WAITS.Down(data, me)
	addLine(data.by, data.slot, tostring(data.weapon or ""))
	if me and data.by == me and data.slot ~= me then
		bursting += 1
		ctx.Tutorial.cover(true) -- nothing over the burst
		task.delay(Ui.Time.burst, function()
			bursting -= 1
			if bursting == 0 then
				ctx.Tutorial.cover(#mine > 0)
				nextUp()
			end
		end)
		local name = UiKit.nameOf(data.slot)
		Feed.mine({ title = string.upper(name) .. " DOWN", short = name .. " down", rank = 20, size = 0, parts = 0 })
	elseif me and data.assist == me and not showing then
		Feed.banner("ASSIST", "", 0, 1)
	end
end

function WAITS.Moment(data, me)
	local def = Ui.Moments[data.kind]
	local yours = me ~= nil and (data.slot == me or (data.kind == "wingmates" and data.other == me))
	if data.kind == "ko" then
		return -- BaseDown says it to everyone
	elseif not yours then
		if def and def.size >= 2 and data.slot then
			praise(data.slot, def.text)
		end
		return
	end
	if def then
		local rule = (Match.Moments :: any)[data.kind] or (Missions.Moments :: any)[data.kind]
		local short = string.upper(string.sub(def.text, 1, 1)) .. string.lower(string.sub(def.text, 2))
		local with: string? = nil
		if data.kind == "wingmates" then
			local other = UiKit.nameOf(if data.slot == me then data.other else data.slot)
			with, short = `You and {other}`, `Wingmate: {other}`
		end
		Feed.mine({
			title = def.text,
			sub = with or (if data.kind == "slipped" or data.kind == "overshot" then Ui.Fight.full else nil),
			short = short,
			rank = def.rank,
			size = def.size,
			parts = data.parts or (rule and rule.parts) or 0,
		})
		return
	end
	for _, medal in Goals.Medals do
		if medal.id == data.kind then
			Feed.mine({ title = "MEDAL WON", sub = medal.text, short = "Medal won", rank = 65, size = 2, parts = data.parts or medal.reward })
			return
		end
	end
end

function WAITS.Secret(data, _me)
	local name = "A secret line"
	for _, line: any in HouseMap.Secrets do
		if line.id == data.id then
			name = line.name
		end
	end
	Feed.mine({ title = `SECRET FOUND {data.count}/{data.total}`, sub = name, short = "Secret found", rank = 95, size = 2, parts = Goals.Secrets.parts, up = C.goodUp, down = C.good })
end

function WAITS.Streak(data, me)
	for _, streak in Match.Streaks do
		if streak.count == data.count then
			if data.slot == me then
				Feed.mine({
					title = string.upper(streak.text),
					sub = `{streak.count} without going down`,
					short = streak.text,
					rank = 68,
					size = if streak.count >= 8 then 3 else 2,
					parts = streak.parts,
				})
			elseif data.slot then
				praise(data.slot, string.upper(streak.text))
			end
		end
	end
end

-- Toys and things you broke: a slim plate, and it joins whatever else you just did
local TOYS: { [string]: string } = { tank = "Tank", gun = "Pop-gun", blimp = "Blimp" }
function WAITS.TargetDown(data, me)
	local target = TargetRules.byNumber[data.n]
	if me and data.by == me and target and target.group == "toy" then
		local name = TOYS[target.kind] or "Toy"
		Feed.mine({ title = string.upper(name) .. " POPPED", short = name .. " popped", rank = 15, size = 0, parts = 0 })
	end
end

function WAITS.PowerUp(data, me)
	if me and data.slot == me then
		local more = Missions.Power.missiles
		local missiles: number = more[data.power] or 1
		Feed.mine({
			title = `POWER {data.power}!`,
			sub = if data.power >= Missions.Batteries.maxPower then "Full power!" elseif missiles > (more[data.power - 1] or 1) then `{missiles} missiles now` else "Bigger bangs",
			short = `POWER {data.power}`,
			rank = 78,
			size = 2,
			parts = 0,
		})
	elseif data.power and data.power >= Missions.Batteries.maxPower and data.slot then
		praise(data.slot, `POWER {data.power}`)
	end
end

function WAITS.Phase(data, me)
	if ctx.Mission.on() then
		return
	end
	if data.phase == "Playing" then
		local team = UiKit.teamOf(me)
		Feed.banner(string.upper(Missions.Goal), if team ~= 0 then `You are {Ui.Team[team].name}` else "", team, 6)
	elseif data.phase == "Finale" then
		Feed.banner("LAST MINUTE", "Base hits count double", 0, 6, nil, nil, nil, function()
			return UiKit.get("Phase") == "Finale"
		end)
	end
end

function WAITS.BaseDown(data)
	local team = data.team or 0
	if team == 0 then
		return
	end
	local by = UiKit.nameOf(data.by)
	local colors = UiKit.teamColors(3 - team)
	table.clear(queue) -- nothing is news after this
	Feed.banner("BASE SMASHED!", if by ~= "" then `Last hit: {by}` else "", 3 - team, 20, colors.up:Lerp(Color3.new(1, 1, 1), 0.35), colors.main)
end

-- The name of the job that is coming, with the seconds until it starts
local calling = ""
local calls = 0
local function called(): string
	local job = UiKit.job()
	local left = if job and job:GetAttribute("State") == "coming" then math.ceil((job:GetAttribute("StartsAt") or 0) - UiKit.now()) else 0
	return if left > 0 then `{calling}  {left}` else calling
end
local function countIn()
	if calling ~= "" and banner.box.Visible and string.sub(banner.title.Text, 1, #calling) == calling then
		local title = called()
		if banner.title.Text ~= title then
			banner.title.Text = title
		end
	end
end

-- Team jobs (Missions.Jobs): the name when it is called, who has it, and how it ended. Slices land without a word: their base flashes
function WAITS.Job(data, me)
	local def = (Missions.Jobs :: any)[data.kind]
	if not def then
		return
	end
	local team = UiKit.teamOf(me)
	if data.state == "coming" then
		calls += 1
		local owner = data.owner or 0
		calling = string.upper(if owner == 0 or owner == team or not def.theirs then def.ours else def.theirs)
		local kind = data.kind
		Feed.banner(called(), "", 0, 7, nil, nil, nil, function()
			local job = UiKit.job()
			return job ~= nil and job:GetAttribute("Kind") == kind
		end)
	elseif data.state == "taken" and data.slot then
		if data.slot == me then
			Feed.mine({ title = "YOU HAVE IT!", sub = if data.kind == "train" then Ui.Job.throw else Ui.Job.home, short = "You have it", rank = 66, size = 1, parts = 0 })
		else
			praise(data.slot, if data.kind == "plan" then "has the plan" elseif data.kind == "jar" then "has the pilot" else "has the firework")
		end
	elseif data.state == "dropped" and data.slot then
		praise(data.slot, "dropped it")
	elseif data.state == "back" and data.slot and data.slot ~= 0 then
		praise(data.slot, "saved the plan")
	elseif data.state == "end" then
		local winner = data.winner or 0
		local call = calls
		local function fresh(): boolean -- how it ended is news until the next one is called
			return calls == call
		end
		if winner == 0 then
			Feed.banner("TIME'S UP!", "", 0, 5)
			return
		end
		-- an attack has two ends that both teams read; in the others each team has its own words
		local good = if def.shape == "attack" then winner == (data.owner or 0) else winner == team or team == 0
		local words = if good then def.won else def.lost
		if winner == team then
			local helped = me ~= nil and type(data.helpers) == "table" and table.find(data.helpers, me) ~= nil
			local gift = `+{Missions.JobRules.batteries} batteries`
			Feed.banner(words, if helped then "You helped!  " .. gift else gift, winner, 8, C.brassUp, C.brass, if #words > 18 then 1 else 2, fresh)
		else
			Feed.banner(words, "", winner, 6, nil, nil, nil, fresh)
		end
	end
end

function WAITS.Notice(data)
	if type(data.text) == "string" then
		UiKit.toast(data.text)
	end
end

-- Said once a match for each side: a base down to its last quarter, and pillows coming up. Read from MatchState, nothing is sent
local seen = { share = { 1, 1 }, pillows = 0 }
local function watchBases()
	local phase = UiKit.get("Phase")
	local on = phase == "Playing" or phase == "Finale"
	local mine = UiKit.teamOf(UiKit.mySlot())
	for team = 1, 2 do
		local share, before = UiKit.base(team), seen.share[team]
		seen.share[team] = share
		if on and share > 0 and share <= Ui.Hud.breaking and before > Ui.Hud.breaking and mine ~= 0 then
			Feed.banner(if team == mine then "OUR BASE IS BREAKING!" else "THEIR BASE IS BREAKING!", "", team, 9, nil, nil, nil, function()
				local left = UiKit.base(team)
				return left > 0 and left <= Ui.Hud.breaking
			end)
		end
	end
	local soft = UiKit.get("Pillows") or 0
	if soft ~= seen.pillows then
		seen.pillows = soft
		if on and soft ~= 0 then
			Feed.banner("PILLOWS UP!", if soft == mine then "Our base is softer now" else "Their base is softer now", soft, 7, nil, nil, nil, function()
				return UiKit.get("Pillows") == soft
			end)
		end
	end
end

-- The tutorial line is on: news moves below it, or waits
function Feed.lower(on: boolean)
	lowered = on
	if on and #mine == 0 and banner.box.Visible then -- it was there first: both would stand on the same spot
		banner.box.Position = UDim2.new(0.5, 0, 0, 182)
	end
	if not on and not showing then
		nextUp()
	end
end

function Feed.busy(): boolean
	return showing or lowered
end

function Feed.visible(on: boolean)
	screen.show(on)
	if not on then
		table.clear(queue)
		table.clear(later)
		owed = 0
		clear()
	end
end

-- Page --------------------------------------------------------------------------------------------------------------

local function buildPlate()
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
end

local function buildPrize()
	local box = UiKit.group({ Name = "Callout", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, 100), Size = UDim2.fromOffset(620, 96), Visible = false }, screen.root)
	-- a soft dark band that fades out at both ends: letters stay readable over a white window
	local glow = UiKit.new("Frame", { AnchorPoint = V2(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = C.ink, ZIndex = -1 }, box)
	UiKit.new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.58),
			NumberSequenceKeypoint.new(0.7, 0.58),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, glow)
	local bits = UiKit.group({ Name = "Sparks", Size = UDim2.fromScale(1, 1) }, box)
	local ruled = {}
	for i = 1, 2 do
		ruled[i] = UiKit.new("Frame", { AnchorPoint = V2(if i == 1 then 1 else 0, 0.5) }, box)
		UiKit.fade(ruled[i], if i == 1 then 1 else 0, if i == 1 then 0 else 1)
	end
	local letters = UiKit.prize("", 44, { Size = UDim2.new(1, 0, 0, 52), ZIndex = 3 }, box)
	local tag = UiKit.new("Frame", { AnchorPoint = V2(0.5, 0), BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, ZIndex = 2 }, box)
	UiKit.corner(tag, 7)
	UiKit.stroke(tag, C.brass, 1.25, 0.25)
	local sub = UiKit.text("", { Position = UDim2.fromOffset(10, 0) }, tag, "body", 15, C.light, "Center")
	local reward, setReward = UiKit.price("", 19, C.brassUp, { AnchorPoint = V2(1, 0), Size = UDim2.new(0, 60, 1, 0) }, tag)
	UiKit.pop(box, 1)
	prize = {
		box = box,
		letters = letters,
		glow = glow,
		lines = ruled,
		tag = tag,
		sub = sub,
		reward = reward,
		setReward = setReward,
		coin = reward:FindFirstChildOfClass("ViewportFrame"),
		bits = bits,
		scale = box:FindFirstChild("Pop"),
	}
end

function Feed.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Feed", 7)
	lines = UiKit.group({ Name = "Lines", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -12, 0, 82), Size = UDim2.fromOffset(330, 90) }, screen.root)
	UiKit.list(lines, false, 4, "Start", "End")
	buildPlate()
	buildPrize()
	screen.show(false)
end

function Feed.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		local handler = WAITS[kind]
		-- late = replayed for someone who just joined: old news
		if handler and type(data) == "table" and not data.late and (screen.gui.Enabled or kind == "Notice") then
			handler(data, UiKit.mySlot())
		end
	end)
	for _, kind in { "overshot", "lost" } do
		ctx.Threat.on(kind, function()
			local me = UiKit.mySlot()
			if me and screen.gui.Enabled then
				WAITS.Moment({ kind = kind, slot = me, parts = 0 }, me)
			end
		end)
	end
	RunService.Heartbeat:Connect(function()
		if screen.gui.Enabled then
			watchBases()
			countIn()
			if showing and Warnings.showing == "missile" then
				-- dodge first; what you had no time to read is said again afterwards
				local now = UiKit.now()
				if current and now - drawnAt < Ui.Time.read then
					table.insert(queue, current)
				end
				if #mine > 0 and now - since < Ui.Time.read then
					owed += paid
				end
				for _, entry in mine do
					if now - (entry.at or since) < Ui.Time.read then
						table.insert(later, entry)
					end
				end
				clear()
			elseif not showing and (#queue > 0 or #later > 0) and not hushed() then
				nextUp()
			elseif owed > 0 and not showing and not held() and not ctx.Hud.fighting() then
				ctx.Hud.gain(owed)
				owed = 0
			end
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
