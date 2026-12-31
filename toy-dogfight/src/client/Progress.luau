--!strict
-- What you have done and what comes next, read from the profile and Config/Ops. Asks the server nothing.
--   Progress.open(id, level) / stars(id, level?) / level(id) / next() / allStars() / flown()
--   Progress.price(planeId) / nextPlane(): id?, price      the one to save for: the jets first (Ui.NextPlanes), then the cheapest missing
--   Progress.canGet(): id?, price                          the cheapest other plane there are coins for already
--   Progress.allWon()                                      every mission at least once
--   Progress.playing(): mode, name?, count, userId              who flies on this server already
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local Ops = require(Shared.Config.Ops)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.UiKit)

local Progress = {}

type Row = { stars: number, best: number, level: number } -- level: the highest one won, 0 = none
local function row(id: string): Row
	local view: any = UiKit.profile
	local ops = view and view.ops
	return (ops and ops[id]) or { stars = 0, best = 0, level = 0 }
end

function Progress.open(id: string, level: number): boolean
	local op = Ops.Operations[id]
	if not op then
		return false
	elseif level > 1 then
		return row(id).level >= level - 1
	end
	return op.needs == nil or row(op.needs.op).level >= op.needs.level
end

-- Stars of the highest level won; other levels are not kept in the profile view unless it has `byLevel`
function Progress.stars(id: string, level: number?): number
	local r: any = row(id)
	if level and type(r.byLevel) == "table" then
		return r.byLevel[level] or 0
	end
	return if level and level > r.level then 0 else math.min(r.stars, 3)
end

-- The level the poster starts at: the first not won yet
function Progress.level(id: string): number
	return math.clamp(row(id).level + 1, 1, #Ops.Levels)
end

-- The mission for the big button: what the server says, else the first open one with the fewest wins
function Progress.next(): string
	local view: any = UiKit.profile
	if view and view.nextOp and Ops.Operations[view.nextOp] then
		return view.nextOp
	end
	local pick, least = Ops.Order[1], math.huge
	for _, id in Ops.Order do
		if Progress.open(id, 1) and row(id).level < least then
			pick, least = id, row(id).level
		end
	end
	return pick
end

function Progress.allStars(): number
	local view: any = UiKit.profile
	if view and view.opStars then
		return view.opStars
	end
	local n = 0
	for _, id in Ops.Order do
		n += row(id).stars
	end
	return n
end

function Progress.flown(): number
	local view: any = UiKit.profile
	return (view and view.stats and (view.stats.op or view.stats.match)) or 0
end

-- Coins for a whole plane; nil when it cannot be bought
function Progress.price(id: string): number?
	local kit: any = Kits.Planes[id]
	if not kit or kit.earn or kit.stars then
		return nil
	end
	return if kit.price > 0 then kit.price else nil
end

local function cheapest(except: string?): (string?, number)
	local view = UiKit.profile
	local pick: string?, least = nil, math.huge
	for id in Kits.Planes do
		local price = Progress.price(id)
		if view and price and id ~= except and not view.owned[id] and price < least then
			pick, least = id, price
		end
	end
	return pick, if pick then least else 0
end

function Progress.nextPlane(): (string?, number)
	local view = UiKit.profile
	for _, id in Ui.NextPlanes do
		local price = Progress.price(id)
		if view and price and not view.owned[id] then
			return id, price
		end
	end
	return cheapest()
end

function Progress.canGet(): (string?, number)
	local view = UiKit.profile
	local id, price = cheapest((Progress.nextPlane()))
	if not view or not id or view.parts < price then
		return nil, 0
	end
	return id, price
end

function Progress.allWon(): boolean
	for _, id in Ops.Order do
		if row(id).level < 1 then
			return false
		end
	end
	return true
end

function Progress.playing(): (string, string?, number, number)
	local mode = tostring(UiKit.get("Mode") or "")
	if mode ~= "Op" and mode ~= "Battle" then
		return mode, nil, 0, 0
	end
	local name: string?, count, who = nil, 0, 0
	for n = 1, 12 do
		local slot = UiKit.slot(n)
		local user = slot and slot:GetAttribute("UserId") or 0
		if user ~= 0 and user ~= Players.LocalPlayer.UserId then
			if not name then
				name, who = tostring(slot:GetAttribute("Name")), user
			end
			count += 1
		end
	end
	return mode, if mode == "Op" and count >= 3 then nil else name, count, who
end

return Progress
