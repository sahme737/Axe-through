--!strict
-- How it ended, beat by beat (docs/OPS.md 8): mission or battle, the stars, who was best, one true compliment each, the coins,
-- what you can get now. A tap goes on to the next beat; the big button works from second 3. Nothing starts by itself.
--   Results.open(data, op)     data: the server's `OpResults` (op = true) or `Results`
--   Results.close() / Results.isOpen()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local MeshKit = require(Shared.MeshKit)
local Match = require(Shared.Config.Match)
local Net = require(Shared.Net)
local OpRules = require(Shared.OpRules)
local Ops = require(Shared.Config.Ops)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local Ui = require(Shared.Config.Ui)
local Avatars = require(script.Parent.Parent.Avatars)
local Bold = require(script.Parent.Parent.Bold)
local Demo = require(script.Parent.Parent.Demo)
local HangarSet = require(script.Parent.Parent.HangarSet)
local Posters = require(script.Parent.Parent.Posters)
local Progress = require(script.Parent.Parent.Progress)
local UiKit = require(script.Parent.Parent.UiKit)

local V2, off = Vector2.new, UDim2.fromOffset
local BEATS = Ui.Ending.beats -- when each begins
local Results = {}

local ctx: any
local screen: UiKit.Screen
local page: any -- of this beat
local left: any -- a dark side for the name of the best
local veil: any -- darkens the fight behind the first words
local go: Bold.Button
local homeButton: Bold.Button
local offer: Bold.Button -- a free try of the next plane, after one mission
local borrowing = false
local opened, small = false, false
local clock = 0
local serial = 0
local drawn = 0 -- how often the beats were drawn: what an older drawing still wanted to do is off
local beat = 0
local pressed = false
local cancels: { () -> () } = {}

-- What both kinds of ending come down to
type Ending = {
	op: string?,
	level: number,
	won: boolean?, -- nil: a draw
	title: string,
	line: string,
	stars: { boolean }?,
	mvp: any?, -- a row
	alone: boolean,
	mine: any?,
	rows: { any }, -- people of my side
	crew: { any }, -- who stands beside the best: up to two, people first, then our robots
	titles: { [any]: any },
	coins: number,
	late: boolean?, -- no coins this time, kind words instead
	had: number, -- coins before this
	unlocks: { any },
	nextId: string?,
	nextLevel: number?,
	red: number?,
	blue: number?,
	moment: any?,
	battle: boolean?, -- the battle poster is what is new
}
local ending: Ending

local function later(time: number, fn: () -> ())
	local mine, at = drawn, beat
	task.delay(time, function()
		if opened and mine == drawn and at == beat then
			fn()
		end
	end)
end

local function countUp(label: any, from: number, to: number, time: number, prefix: string)
	local last = -1
	table.insert(cancels, UiKit.count(from, to, time, function(n)
		local whole = math.floor(n + 0.5)
		label.Text = prefix .. UiKit.comma(whole)
		if whole ~= last and whole % 6 == 0 then
			UiKit.sound("UiCount")
		end
		last = whole
	end))
end

-- Reading what the server sent ----------------------------------------------------------------------------------------

local function byWho(titles: any, slot: number?): string?
	local entry = titles and slot and (titles[slot] or titles[tostring(slot)])
	if type(entry) == "table" then
		entry = entry.text or entry.id
	end
	for _, def in Ops.Titles do
		if def.id == entry then
			return def.text
		end
	end
	return entry
end

local function read(data: any, op: boolean): Ending
	local me = UiKit.mySlot()
	local rows: { any } = if type(data.rows) == "table" then data.rows else {}
	local people: { any } = {}
	local mine: any, mvp: any = nil, nil
	for _, row in rows do
		if row.slot == me then
			mine = row
		end
		if data.mvp ~= nil and row.slot == data.mvp then
			mvp = row
		end
		if not row.bot and (op or row.slot == me or UiKit.isMate(row.slot)) then
			table.insert(people, row)
		end
	end
	local coins = (data.rewards and data.rewards.parts) or 0
	local view: any = UiKit.profile
	local out: Ending = {
		op = nil,
		level = 1,
		won = false,
		title = "",
		line = "",
		stars = nil,
		mvp = if #people <= 1 then mine or mvp else mvp or mine,
		alone = #people <= 1,
		mine = mine,
		rows = people,
		crew = {},
		titles = if type(data.titles) == "table" then data.titles else {},
		coins = coins,
		had = math.max(0, (view and view.parts or 0) - coins),
		unlocks = if type(data.unlocks) == "table" then data.unlocks else {},
		moment = data.moment,
	}
	for _, robots in { false, true } do
		for _, row in rows do
			if #out.crew < 2 and (row.bot == true) == robots and row ~= out.mvp and (op or (not robots and table.find(people, row) ~= nil)) then
				table.insert(out.crew, row)
			end
		end
	end
	if op then
		local def = Ops.Operations[data.id] or Ops.Operations[Ops.Order[1]]
		out.op, out.level = def.id, data.level or 1
		out.won = data.success == true
		out.nextId, out.nextLevel = data.nextId, data.nextLevel
		if out.won then
			out.title = "MISSION COMPLETE!"
			local got: any = data.got or {}
			out.stars = { true, got.quick == true, got.third == true }
			-- joined late and did little: saved, but not paid
			out.late = coins == 0 and (data.newStars or 0) + (data.wasStars or 0) > 0
			out.line = if out.late then Ui.Mission.late else ""
		else
			out.title = "MISSION FAILED"
			local name: string? = nil
			for _, step in def.steps do
				name = if step.boss then step.boss.name else name
			end
			if data.bossLeft and data.bossLeft > 0 then
				out.line = `{name or "It"} had {math.max(1, math.floor(data.bossLeft * 100 + 0.5))}% left!`
			else
				out.line = `You got {math.floor((data.closeness or 0) * 100 + 0.5)}% there!`
			end
		end
		return out
	end
	local winner, team = data.winner or 0, UiKit.teamOf(me)
	out.red, out.blue = data.red or 0, data.blue or 0
	if winner == 0 then
		out.won, out.title, out.line = nil, "IT'S A DRAW!", "Both bases still stand!"
	elseif winner == team then
		out.won, out.title, out.line = true, "YOU WIN!", if data.ko then "You smashed their base!" else "Your base stood stronger!"
	else
		out.won, out.title, out.line = false, "SO CLOSE!", `They had {if team == 1 then out.blue else out.red}% left!`
	end
	return out
end

-- Broken in this mission, by slot and by id: the server only sends sums
local broken: { [number]: { [string]: number } } = {}
local function broke(n: any, by: any)
	local info = if type(n) == "number" then OpRules.info(n) else nil
	if info and type(by) == "number" then
		local mine = broken[by] or {}
		broken[by] = mine
		local id = string.match(info.def.id, "^%a+") or info.def.id
		mine[id] = (mine[id] or 0) + 1
	end
end

-- One true line about what they did
local function why(row: any): string
	local W = Ui.Why
	local function say(words: { string }, n: number): string
		return if n > 1 then string.format(words[2], n) else words[1]
	end
	if ending.op then
		if (row.brought or 0) > 0 then
			for _, step in Ops.Operations[ending.op].steps do
				local words = if step.carry then (W.brought :: any)[step.carry.id] else nil
				if words then
					return say(words, row.brought)
				end
			end
		end
		local mine = broken[row.slot] or {}
		for _, id in W.order do
			if mine[id] then
				return say((W.broke :: any)[id], mine[id])
			end
		end
		if (row.golden or 0) > 0 then
			return W.golden[1]
		end
	end
	if (row.kills or 0) > 0 then
		return say(W.kills, row.kills)
	elseif (row.smashed or 0) > 1 then
		return say(W.smashed, row.smashed)
	end
	return byWho(ending.titles, row.slot) or Match.TitleFallback
end

-- The beats -------------------------------------------------------------------------------------------------------------

local function title(text: string, color: Color3, y: number, size: number, share: number?): any
	local label = Bold.words(text, size, { Name = "Title", AnchorPoint = V2(0.5, 0), Position = UDim2.new(share or 0.5, 0, 0, y), Size = UDim2.new(1, 0, 0, size), ZIndex = 5 }, page, color, "Center", size * 0.08)
	UiKit.pop(label, 2.2, 0.4)
	return label
end

local BEAT: { [string]: () -> () } = {}

function BEAT.outcome()
	local size = if small then 92 else 132
	size = math.min(size, screen.width * 0.9 / (#ending.title * 0.5))
	local y = if small then 96 else 130
	title(ending.title, Bold.white, y, size)
	if ending.won ~= false then
		local line = UiKit.new("Frame", { Name = "Under", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, y + size + 4), Size = off(0, 3), BackgroundColor3 = Bold.go, ZIndex = 5 }, page)
		UiKit.tween(line, 0.5, { Size = off(Bold.width(ending.title, size), 3) })
	end
	if ending.line ~= "" then
		later(0.35, function()
			local slab = Bold.slab({ Name = "Line", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, y + size + 14), Size = off(Bold.width(ending.line, if small then 32 else 40) + 70, if small then 54 else 66), ZIndex = 5 }, page, Bold.ink)
			Bold.words(ending.line, if small then 32 else 40, { Size = UDim2.fromScale(1, 1) }, slab.face, Bold.white, "Center", 0)
			UiKit.pop(slab.gui, 1.4, 0.3)
		end)
	end
	if ending.won ~= false then
		UiKit.confetti(page, 60)
	end
	if ending.op then
		UiKit.sound(if ending.op then (if ending.won then "OpWin" else "OpFail") elseif ending.won == false then "Lose" else "Win")
	end
end

-- Three stars slam in with why you have them; in a battle, both forts as they stand
function BEAT.stars()
	local list = ending.stars
	local y = if small then 104 else 140
	if not list then
		for team = 1, 2 do
			local x = if team == 1 then -1 else 1
			local wide, tall = if small then 220 else 300, if small then 170 else 230
			local fort = UiKit.fort(team, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, x * wide * 0.62, 0, y), Size = off(wide, tall), ZIndex = 4 }, page)
			local share = (if team == 1 then ending.red else ending.blue) or 0
			fort.share(share / 100)
			local slab = Bold.slab({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, x * wide * 0.62, 0, y + tall - 8), Size = off(150, 58), ZIndex = 5 }, page, UiKit.teamColors(team).main)
			Bold.words(`{share}%`, 40, { Size = UDim2.fromScale(1, 1) }, slab.face, Bold.white, "Center", 0)
			UiKit.pop(slab.gui, 1.5, 0.35)
		end
		return
	end
	local why = { Ops.Stars[1].text, Ops.Stars[2].text, if ending.level == 1 then Ops.EasyStar.text else Ops.Stars[3].text }
	local size = if small then 132 else 190
	for i = 1, 3 do
		later((i - 1) * 0.42, function()
			local on = list[i] == true
			local big = if i == 2 then size * 1.2 else size
			local star = Bold.star(big, on, { AnchorPoint = V2(0.5, 0.5), Position = UDim2.new(0.5, (i - 2) * size * 1.25, 0, y + size * 0.55 - (if i == 2 then size * 0.1 else 0)), ZIndex = 5 }, page)
			UiKit.pop(star.frame, if on then 2.6 else 1.1, 0.35)
			if on then
				ctx.Audio.play("StarSlam", { pitch = 1 + (i - 1) * 0.06 })
			else
				UiKit.sound("UiTap")
			end
			Bold.words(why[i], if small then 22 else 26, { AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, (i - 2) * size * 1.25, 0, y + size * 1.16), Size = off(size * 1.2, 60), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 }, page, if on then Bold.white else Bold.soft, "Center", 2.5)
		end)
	end
end

local function userOf(row: any): number?
	local slot = UiKit.slot(row.slot)
	return if row.bot then nil else row.userId or (slot and slot:GetAttribute("UserId")) or nil
end

-- The best in front, waving; `all`: the others step in beside them
local function lineUp(all: boolean)
	local row = ending.mvp
	local people: { HangarSet.Person } = if row then { { who = userOf(row), kind = 1, at = "star" } } else {}
	if all then
		for i, other in ending.crew do
			table.insert(people, { who = userOf(other), kind = i + 1, at = if i == 1 then "left" else "right" })
		end
	end
	HangarSet.crew(people)
end

-- Into the hangar: the best pilot stands there, big, the plane that did it behind
local function winner(fresh: boolean)
	local row = ending.mvp
	if not HangarSet.shown() then
		HangarSet.shot("winner", true)
		HangarSet.frame(0.54) -- the plane to the right: nothing behind the head
		HangarSet.next(nil, "")
		HangarSet.show(true)
	end
	local function pop(gui: any, from: number)
		if fresh then
			UiKit.pop(gui, from, 0.35)
		end
	end
	if row then
		local id, look = UiKit.lookOf(row.slot)
		if not Kits.Planes[id] then
			id = if Kits.Planes[row.plane] then row.plane else "sprout"
		end
		look.team, look.rider = if ending.op then Paints.Squad else math.max(look.team, 1), userOf(row) ~= nil and not MeshKit.whole(id .. "Menu")
		HangarSet.plane(PlaneModel.build(id, look, { fine = true, show = true, scale = HangarSet.fit(id) }), `best {row.slot} {serial}`)
	end
	lineUp(not fresh)
	local head = if ending.alone then "YOUR BEST MOMENT" elseif ending.op then "MVP" else "BEST PILOT"
	local x, y = if small then 26 else 44, if small then 76 else 110
	local wide = screen.width * 0.36
	local def = ending.moment and Ui.Moments[ending.moment.kind]
	local text = if ending.alone then (byWho(ending.titles, row and row.slot) or (if def then def.text else "Brave pilot")) else string.upper(tostring(row and row.name or ""))
	local size = Bold.fit(text, if small then 66 else 96, wide, "title")
	-- as big as the name under it
	local headSize = Bold.fit(head, math.max(size, if small then 56 else 80), wide, "title")
	y -= if small then 24 else 34
	pop(Bold.words(head, headSize, { Name = "Head", Position = off(x - 2, y), Size = off(wide, headSize * 1.1), ZIndex = 5 }, page, Bold.go), 1.6)
	y += headSize * 1.04 - 48
	pop(Bold.words(text, size, { Name = "Best", Position = off(x - 2, y + 48), Size = off(wide, size * 1.1), ZIndex = 5 }, page, Bold.white), 1.5)
	if row then
		local reason = why(row)
		local letter = Bold.fit(reason, if small then 30 else 38, wide)
		local under = y + 56 + size * 1.1
		UiKit.new("Frame", { Name = "Line", Position = off(x, under), Size = off(math.min(Bold.width(reason, letter), wide), 2), BackgroundColor3 = Bold.go, ZIndex = 5 }, page)
		if reason ~= text then
			pop(Bold.words(reason, letter, { Name = "Why", Position = off(x, under + 6), Size = off(wide, letter * 1.2), ZIndex = 5 }, page, Bold.white, "Left", 0), 1.3)
		end
	end
end

function BEAT.best()
	UiKit.sound("Mvp")
	if ctx.Quality.flash() then
		local flash = UiKit.new("Frame", { Name = "Flash", Position = off(-200, -200), Size = UDim2.new(1, 400, 1, 400), BackgroundColor3 = Bold.white, ZIndex = 50 }, page)
		UiKit.tween(flash, 0.4, { BackgroundTransparency = 1 })
	end
	winner(true)
	HangarSet.tap()
	if ending.mine ~= nil and ending.mvp == ending.mine and not ending.alone then
		UiKit.confetti(page, 50)
	end
end

-- The others beside them, each with a name and something true over their heads
function BEAT.praise()
	winner(false)
	local wide, tall = if small then 144 else 214, if small then 78 else 100
	for i, row in ending.crew do
		later((i - 1) * 0.3, function()
			local fx, fy = HangarSet.face(if i == 1 then "left" else "right")
			if not fx or not fy then
				return
			end
			local px, py = HangarSet.within(screen, fx, fy)
			local slab = Bold.slab({ Name = "Praise" .. i, AnchorPoint = V2(0.5, 1), Position = off(math.min(px, screen.width - wide / 2 - 10), math.max(py, tall + 12)), Size = off(wide, tall), ZIndex = 5 }, page, Bold.night)
			local name = string.upper(tostring(row.name))
			Bold.words(name, Bold.fit(name, if small then 19 else 24, wide - 12), { Position = off(0, tall * 0.07), Size = UDim2.new(1, 0, 0, tall * 0.27) }, slab.face, Bold.soft, "Center", 0)
			local words = if row.bot then why(row) else byWho(ending.titles, row.slot) or why(row)
			Bold.words(words, if small then 23 else 29, { Position = off(0, tall * 0.33), Size = UDim2.new(1, 0, 0, tall * 0.64), TextWrapped = true }, slab.face, Bold.white, "Center", 0)
			UiKit.pop(slab.gui, 1.5, 0.35)
			UiKit.sound("NewBest")
		end)
	end
end

-- Coins fly into the picture of the plane you are saving for
function BEAT.coins()
	local wide, tall = if small then 400 else 540, if small then 224 else 300
	local card = Bold.slab({ Name = "Saving", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, if small then 88 else 120), Size = off(wide, tall), ZIndex = 4 }, page, Bold.night, 26)
	local size = if small then 58 else 78
	local coin = Bold.coin(size * 1.2, { Position = off(6, 12), ZIndex = 6 }, card.face)
	local label = Bold.words("+0", size, { Name = "Earned", Position = off(size * 1.2 + 18, 12), Size = off(300, size * 1.2), ZIndex = 6 }, card.face, Bold.white, "Left", 0, "button")
	if ending.late then
		label.Text = Ui.Mission.noCoins
		label.TextSize = Bold.fit(label.Text, size, wide - size * 1.2 - 70)
	else
		countUp(label, 0, ending.coins, 0.9, "+")
	end
	UiKit.sound("Coins")
	UiKit.pop(coin.frame, 1.6, 0.4)
	local id, price = Progress.nextPlane()
	if not id then
		return
	end
	local top = 12 + size * 1.2 + 8
	local high = tall - top - 16
	UiKit.view({ Name = "Next", AnchorPoint = V2(1, 0), Position = UDim2.new(1, -4, 0, top), Size = off(high * 1.7, high), ZIndex = 5 }, PlaneModel.build(id, { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = Paints.Squad } :: any, { detail = false }), { yaw = 218, tilt = 16, margin = 1 }, card.face)
	local left = wide - 60 - high * 1.7
	Bold.name(string.upper(Kits.Planes[id].name), Bold.fit(string.upper(Kits.Planes[id].name), 30, left, "name"), { Position = off(6, top + 4), Size = off(left, 30), ZIndex = 6 }, card.face)
	local short = math.max(price - ending.had - ending.coins, 0)
	Bold.words(if short == 0 then "You can buy it!" else `{UiKit.comma(short)} to go`, 24, { Position = off(6, top + 34), Size = off(left, 28), ZIndex = 6 }, card.face, if short == 0 then Bold.win else Bold.want, "Left", 2)
	local can, cost = Progress.canGet()
	if can and short > 0 then -- small: there is something they have the coins for
		local text = `{Kits.Planes[can].name}: {UiKit.comma(cost)}, enough!`
		Bold.words(text, Bold.fit(text, 20, left), { Name = "CanGet", Position = off(6, top + 90), Size = off(left, 24), ZIndex = 6 }, card.face, Bold.soft, "Left", 0)
	end
	local groove = UiKit.new("Frame", { Position = off(6, top + 74), Size = off(left, 6), BackgroundColor3 = Bold.white, BackgroundTransparency = 0.75, ZIndex = 6 }, card.face)
	local fill = UiKit.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(ending.had / price, 0.02, 1), 1), BackgroundColor3 = Bold.fill, ZIndex = 7 }, groove)
	for i = 1, math.min(8, math.ceil(ending.coins / 20)) do
		later(0.5 + i * 0.07, function()
			local fly = Bold.coin(34, { AnchorPoint = V2(0.5, 0.5), Position = off(size * 0.7, size * 0.7), ZIndex = 9 }, card.face)
			UiKit.tween(fly.frame, 0.45, { Position = off(6 + left * 0.5, top + 80) }, "Quad", "In")
			task.delay(0.45, function()
				fly.frame:Destroy()
			end)
		end)
	end
	later(1, function()
		UiKit.tween(fill, 0.7, { Size = UDim2.fromScale(math.clamp((ending.had + ending.coins) / price, 0.02, 1), 1) })
		UiKit.sound("UiBuy")
	end)
end

-- The plane they save for, free for one mission: only after that one mission, only when it is not theirs and today's try is unused
local function offered(): string?
	local O = Ui.Ending.offer
	local view: any = UiKit.profile
	if not view or view.status ~= "ready" or ending.op ~= O.op or ending.won ~= true or view.owned[O.plane] or (view.tried and view.tried[O.plane]) then
		return nil
	end
	return O.plane
end

-- What is new: a mission, a plane from stars, something you can pay for now. One thing, the biggest
local RANK: { [string]: number } = { op = 5, plane = 4, level = 3, look = 2, afford = 1 }
local function newest(): any
	local best: any = nil
	-- after a defeat nobody wants to be sold something, except after the very first mission: there it says what coins are for
	local view: any = UiKit.profile
	local sell = ending.won ~= false or (view and view.stats and (view.stats.op or 0) or 0) <= 1
	for _, entry in ending.unlocks do
		if entry.kind == "afford" and not sell then
			continue
		elseif (RANK[entry.kind] or 0) > (if best then RANK[best.kind] or 0 else 0) or (best and entry.kind == best.kind and entry.kind == "afford" and (entry.price or 0) > (best.price or 0)) then
			best = entry
		end
	end
	return best
end

-- Every mission is won: there is a battle too. Once ever
local function battle(y: number, tall: number)
	local B = Ui.Ending.battle
	local view: any = UiKit.profile
	veil.BackgroundTransparency = 0.25 -- words over the plane
	view.settings[B.key] = true -- not twice, however slow the answer
	task.spawn(UiKit.action, "SetSetting", { key = B.key, value = true }, true)
	local poster = Posters.new("battle", { Name = "Battle", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.3, 0, 0, y), Size = off(tall * 0.74, tall), ZIndex = 5 }, page)
	UiKit.pop(poster.gui, 1.6, 0.4)
	local size = math.min(if small then 60 else 84, screen.width * 0.42 / (#B.title * 0.46))
	title(B.title, Bold.white, y + tall * 0.16, size, 0.68)
	Bold.words(B.text, if small then 25 else 32, { Name = "Says", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.68, 0, 0, y + tall * 0.16 + size * 1.2), Size = off(screen.width * 0.44, 40), ZIndex = 5 }, page, Bold.soft, "Center", 0)
	Bold.button({
		text = "SHOW ME",
		kind = "dark",
		size = 28,
		onClick = function()
			Results.leave(function()
				ctx.Home.choose("battle", true)
			end)
		end,
		props = { Name = "ShowBattle", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.68, 0, 0, y + tall * 0.16 + size * 1.2 + (if small then 48 else 62)), Size = off(180, Ui.Touch), ZIndex = 6 },
	}, page)
	UiKit.sound("LevelPick")
end

function BEAT.next()
	local entry = newest()
	local view: any = UiKit.profile
	local flown = view and view.stats and (view.stats.op or 0) or 0
	local y = if small then 84 else 116
	local tall = if small then 236 else 330
	ending.battle = ending.battle or (ending.op ~= nil and ending.won == true and view ~= nil and view.status == "ready" and not view.settings[Ui.Ending.battle.key] and Progress.allWon() and not (entry and RANK[entry.kind] >= RANK.plane))
	if ending.battle then
		battle(y, tall)
	elseif entry and (entry.kind == "op" or entry.kind == "level") then
		local poster = Posters.new(entry.id, { Name = "Unlocked", AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.36, 0, 0, y), Size = off(tall * 0.74, tall), ZIndex = 5 }, page)
		for i, word in poster.title do
			Bold.words(word, tall * 0.17, { AnchorPoint = V2(0, 1), Position = UDim2.new(0, 0, 1, -12 - (2 - i) * tall * 0.14), Size = UDim2.new(1, 0, 0, tall * 0.17), ZIndex = 6 }, poster.inner, Bold.white, "Center", 4)
		end
		UiKit.pop(poster.gui, 1.6, 0.4)
		local text = if entry.kind == "op" then "NEW MISSION!" else `{string.upper(Ops.Levels[entry.level or 2].name)} IS OPEN!`
		title(text, Bold.white, y + tall * 0.3, math.min(if small then 60 else 84, screen.width * 0.42 / (#text * 0.5)), 0.73)
		UiKit.sound("LevelPick")
	elseif entry then
		local plane, missile = Kits.Planes[entry.id], Kits.Missiles[entry.id]
		local thing: any = plane or missile
		local model: any
		if plane then
			model = PlaneModel.build(entry.id, { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = Paints.Squad } :: any, { fine = true, gear = true, show = true })
		elseif missile then
			model = Demo.model(entry.id)
		end
		for _, item in Kits.Cosmetics do
			if item.id == entry.id then
				thing = item
				model = ctx.ShopUi.sample(item)
			end
		end
		if thing then
			title(if entry.kind == "afford" then "YOU CAN BUY" else "NEW FOR YOU!", Bold.white, y, if small then 40 else 54)
			title(string.upper(thing.name), Bold.white, y + (if small then 40 else 56), if small then 66 else 92)
			UiKit.view({ AnchorPoint = V2(0.5, 0), Position = UDim2.new(0.5, 0, 0, y + (if small then 104 else 150)), Size = off(tall * 1.2, tall * 0.62), ZIndex = 5 }, model, { yaw = 222, tilt = 16, margin = 1, aspect = 1.93 }, page)
			if plane or missile then
				Bold.button({
					text = "LOOK",
					kind = "dark",
					size = 28,
					onClick = function()
						Results.leave(function()
							ctx.Hangar.open(if plane then "planes" else "missiles", entry.id)
						end)
					end,
					props = { Name = "Look", AnchorPoint = V2(0.5, 0), Position = UDim2.new(if offered() then 0.38 else 0.5, 0, 0, y + tall * 0.62 + (if small then 104 else 154)), Size = off(150, Ui.Touch), ZIndex = 6 },
				}, page)
			end
		end
	elseif flown > 0 and flown % 3 == 0 then
		title("Great flying! All saved.", Bold.white, y + 40, if small then 48 else 66)
	else
		title(if ending.won == false then "You are getting closer!" else "What a flight!", Bold.white, y + 40, if small then 48 else 66)
	end
end

local ORDER = { "outcome", "stars", "best", "praise", "coins", "next" }

local function show(n: number)
	beat = n
	clock = math.max(clock, BEATS[n])
	drawn += 1
	page:ClearAllChildren()
	left.Visible = ORDER[n] == "best" or ORDER[n] == "praise"
	veil.BackgroundTransparency = if ORDER[n] == "outcome" or ORDER[n] == "stars" then 0.45 elseif ORDER[n] == "best" or ORDER[n] == "praise" then 1 else 0.6
	if BEATS[n] > BEATS[4] then
		HangarSet.crew({})
	end
	BEAT[ORDER[n]]()
end

local function showOffer()
	local on = opened and ORDER[beat] ~= nil and BEATS[beat] >= BEATS[5] and offered() ~= nil
	if on and not offer.gui.Visible then
		UiKit.pop(offer.gui, 1.15, 0.3)
	end
	offer.gui.Visible = on
end

local function advance()
	if not opened or beat >= #ORDER then
		return
	end
	local n = beat + 1
	if ORDER[n] == "stars" and ending.won == false and ending.op then
		n += 1 -- no stars to show: on to the pilots
	end
	if ORDER[n] == "praise" and #ending.rows <= 1 and ending.alone then
		n += 1 -- it was said already
	end
	show(n)
	showOffer()
end

-- Leaving -------------------------------------------------------------------------------------------------------------------

function Results.leave(after: (() -> ())?)
	ctx.Home.leave()
	if after then
		after()
	end
end

local function press()
	if pressed or clock < Ui.Ending.press then
		return
	end
	pressed = true
	go.set("READY!", "good")
	if not ending.op then
		Net.event("Again"):FireServer()
		return
	end
	local failed = ending.won == false
	local id = if failed then ending.op :: string else (ending.nextId or Progress.next())
	local level = if failed then ending.level else (ending.nextLevel or Progress.level(id))
	local mine = serial
	task.spawn(function()
		local ok = ctx.Home.again(id, level)
		if not ok and mine == serial then
			pressed = false
			go.set(if failed then "TRY AGAIN" else "NEXT MISSION", "go", true)
		end
	end)
end

local function borrow()
	local id = offered()
	if borrowing or not id or not offer.gui.Visible then
		return
	end
	borrowing = true
	offer.set("READY!")
	local mine = serial
	task.spawn(function()
		local answer = UiKit.action("TryPlane", { planeId = id }) -- says why not, if not
		borrowing = false
		if opened and mine == serial then
			offer.gui.Visible = false
			if answer.ok and not pressed then
				press()
			end
		end
	end)
end

function Results.isOpen(): boolean
	return opened
end

local function nameGo()
	go.set(if not ending.op then "FLY AGAIN" elseif ending.won == false then "TRY AGAIN" else "NEXT MISSION", "go", true)
end

function Results.open(data: any, op: boolean?)
	Results.close()
	opened, pressed = true, false
	serial += 1
	clock = 0
	ending = read(data, op == true)
	nameGo()
	go.gui.Visible, homeButton.gui.Visible = false, false
	offer.set(Ui.Ending.offer.text)
	offer.gui.Visible = false
	screen.show(true)
	UiKit.open("Results", function() end) -- B does nothing: the way out is on screen
	show(1)
end

function Results.close()
	if not opened then
		return
	end
	opened = false
	serial += 1
	drawn += 1
	for _, cancel in cancels do
		cancel()
	end
	table.clear(cancels)
	page:ClearAllChildren()
	screen.show(false)
	HangarSet.crew({})
	HangarSet.show(false)
	UiKit.closed("Results")
end

local function build(phone: boolean)
	local root = screen.root
	small = phone
	local foot = UiKit.new("Frame", { Name = "Shade", AnchorPoint = V2(0, 1), Position = UDim2.new(0, -160, 1, 160), Size = UDim2.new(1, 320, 0, 330), BackgroundColor3 = Bold.ink, ZIndex = 0 }, root)
	UiKit.fade(foot, 1, 0.15, 90)
	local top = UiKit.new("Frame", { Name = "Top", Position = off(-160, -160), Size = UDim2.new(1, 320, 0, 420), BackgroundColor3 = Bold.ink, ZIndex = 0 }, root)
	UiKit.fade(top, 0.25, 1, 90)
	local tap = UiKit.new("TextButton", { Name = "Skip", Text = "", AutoButtonColor = false, Position = off(-160, -160), Size = UDim2.new(1, 320, 1, 320), Selectable = false, ZIndex = 1 }, root)
	tap.Activated:Connect(advance)
	veil = UiKit.new("Frame", { Name = "Veil", Position = off(-160, -160), Size = UDim2.new(1, 320, 1, 320), BackgroundColor3 = Bold.ink, BackgroundTransparency = 0.45, ZIndex = 0 }, root)
	left = UiKit.new("Frame", { Name = "Side", Position = off(-160, -160), Size = UDim2.new(0.42, 160, 1, 320), BackgroundColor3 = Bold.ink, Visible = false, ZIndex = 0 }, root)
	UiKit.fade(left, 0.15, 1, 0)
	page = UiKit.group({ Name = "Page", Size = UDim2.fromScale(1, 1), ZIndex = 3 }, root)
	go = Bold.button({
		text = "NEXT MISSION",
		kind = "go",
		size = if small then 46 else 62,
		lean = if small then 18 else 24,
		sound = "UiPlay",
		onClick = press,
		props = { Name = "Next", AnchorPoint = V2(1, 1), Position = UDim2.new(1, if small then -24 else -40, 1, if small then -22 else -34), Size = off(if small then 370 else 490, if small then 84 else 108), ZIndex = 12, Visible = false },
	}, root)
	local wide, tall = go.gui.Size.X.Offset, go.gui.Size.Y.Offset
	offer = Bold.button({
		text = Ui.Ending.offer.text,
		kind = "good",
		size = Bold.fit(Ui.Ending.offer.text, 32, wide - 36),
		sound = "UiPlay",
		onClick = borrow,
		props = { Name = "Offer", AnchorPoint = V2(1, 1), Position = UDim2.new(1, go.gui.Position.X.Offset, 1, go.gui.Position.Y.Offset - tall - 14), Size = off(wide, Ui.Touch), ZIndex = 12, Visible = false },
	}, root)
	homeButton = Bold.button({
		text = "HOME",
		kind = "dark",
		size = 28,
		onClick = function()
			ctx.Home.leave()
		end,
		props = { Name = "Home", AnchorPoint = V2(0, 1), Position = UDim2.new(0, if small then 24 else 40, 1, if small then -28 else -42), Size = off(140, Ui.Touch), ZIndex = 12, Visible = false },
	}, root)
end

function Results.init(context: any)
	ctx = context
	UiKit.start(context)
	screen = UiKit.screen("Results", 20)
	screen.fit(build, function()
		if opened then
			for _, cancel in cancels do
				cancel()
			end
			table.clear(cancels)
			nameGo()
			show(beat)
			showOffer()
		end
	end)
	screen.show(false)
end

function Results.start(_context: any)
	Net.event("Game").OnClientEvent:Connect(function(kind: any, data: any)
		if type(data) ~= "table" or not ctx.Home.flying() then
			return
		elseif kind == "TargetDown" then
			broke(data.n, data.by)
		elseif kind == "Results" or kind == "OpResults" then
			ctx.Home.matchOver()
			if data.mvp then
				ctx.CameraRig.mode("watch", data.mvp)
			end
			Results.open(data, kind == "OpResults")
		end
	end)
	-- somebody pressed NEXT, or the server went on: everybody in the squad flies along
	local function follow()
		if opened and ((ending.op == nil and UiKit.get("Phase") ~= "Results") or ending.op ~= nil) then
			Results.close()
			ctx.Home.nextMatch()
		end
	end
	UiKit.state:GetAttributeChangedSignal("Phase"):Connect(function()
		if opened and ending.op == nil then
			follow()
		end
	end)
	UiKit.state:GetAttributeChangedSignal("MatchId"):Connect(function()
		table.clear(broken)
		if opened and ending.op ~= nil and clock > 0.5 then
			follow()
		end
	end)
	Avatars.onReady(function()
		if opened and HangarSet.shown() and (ORDER[beat] == "best" or ORDER[beat] == "praise") then
			lineUp(ORDER[beat] == "praise")
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		if not opened then
			return
		end
		clock += dt
		local ready = clock >= Ui.Ending.press
		if ready and not go.gui.Visible then
			go.gui.Visible, homeButton.gui.Visible = true, true
			UiKit.pop(go.gui, 1.4, 0.35)
			UiKit.focus(go.gui)
		end
		if beat < #ORDER and clock >= BEATS[beat + 1] then
			advance()
		end
		if pressed then
			local need = UiKit.get("AgainNeed") or 1
			local count = math.min(math.max(UiKit.get("AgainCount") or 0, 1), need)
			go.set(if need > 1 then `READY {count} OF {need}` else "READY!", "good")
		end
	end)
end

return Results
