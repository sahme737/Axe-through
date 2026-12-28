--!strict
-- Building planes from kit pieces, and what the player has equipped.
--
-- FOR GAMEPLAY CODE:
--   Kits.equipped(player): { Plane, Paint, Decal, Trail, Burst, Propeller }   always valid ids the player may use; Plane is the
--       loaner or test flight while one is chosen (same as Profile.flyingPlane)
--   Kits.onChange(fn(player))      equipment changed (Equip, save loaded, VIP ended): copy it to the slot. Apply Plane at the next launch
--
-- Actions: BuildPiece {planeId} -> {planeId, pieces, total, finished, testFlight, nextCost?}: works in any phase, also from the results card
--   Equip {slot, id} -> {slot, id}: equipping a Plane ends a loan · TryPlane {planeId} -> {planeId, left}: loaner or test flight, next launch
--   PickLook {id} -> {id, picks}: one of `pickOffer`
-- Borrowed planes: a match is used up after Config.Match.Seating.lateJoinShare seconds of play IN that plane, so neither leaving
--   early nor a match that was never flown can cheat the count. The rest of that match stays free.
-- The view gets `flying` (plane at the next launch) and `testFlights` ({planeId}) besides the contract's fields.
-- Looks are bought through BuyCosmetic in Shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Config = require(Shared.Config.Kits)
local Match = require(Shared.Config.Match)

local DEFAULTS = Config.Defaults :: { [string]: string }

local Kits = {}
local ctx: { [string]: any } = {}
local hooks: { (Player) -> () } = {}
local trying: { [Player]: string } = {} -- the borrowed plane chosen

local function fits(slot: string, id: string): boolean
	if slot == "Plane" then
		return Config.Planes[id] ~= nil
	end
	local item = Economy.cosmetic(id)
	return item ~= nil and item.slot == slot
end

local function fire(player: Player)
	for _, fn in hooks do
		local ok, err = pcall(fn, player)
		if not ok then
			warn("Kits: " .. tostring(err))
		end
	end
	ctx.Profile.changed(player)
end

function Kits.onChange(fn: (Player) -> ())
	table.insert(hooks, fn)
end

local function loanerLeft(data: any): number
	if data.loaner == "" or ctx.Profile.owns(data, data.loaner) then
		return 0
	end
	return math.max(0, Config.Loaner.matches - data.loanerUsed)
end

local function testReady(data: any, id: string): boolean
	return not ctx.Profile.owns(data, id) and (data.kits[id] or 0) >= Config.TestFlight.pieces and not data.tested[id]
end

local function mayTry(player: Player, data: any, id: string): boolean
	if ctx.Profile.status(player) ~= "ready" or ctx.Profile.owns(data, id) then
		return false
	end
	return (id == data.loaner and loanerLeft(data) > 0) or testReady(data, id) or ctx.Profile.thisMatch(player).free[id] == true
end

local function planesOwned(data: any): { [string]: boolean }
	local out = {}
	for id in Config.Planes do
		out[id] = ctx.Profile.owns(data, id)
	end
	return out
end

-- True for the plane of the day when it is one of your own, which happens once you own them all
function Kits.doubleMastery(player: Player, planeId: string): boolean
	local data = ctx.Profile.get(player)
	if not data or data.loaner ~= planeId then
		return false
	end
	for _, owned in planesOwned(data) do
		if not owned then
			return false
		end
	end
	return true
end

local function saved(player: Player): { [string]: string }
	local data = ctx.Profile.get(player)
	local out = table.clone(DEFAULTS)
	if data then
		for slot in DEFAULTS do
			local id = data.equipped[slot]
			if type(id) == "string" and fits(slot, id) and ctx.Profile.owns(data, id) then
				out[slot] = id
			end
		end
	end
	return out
end

function Kits.equipped(player: Player): { [string]: string }
	local out = saved(player)
	local data, id = ctx.Profile.get(player), trying[player]
	if data and id and mayTry(player, data, id) then
		out.Plane = id
	end
	return out
end

-- Drop what is no longer allowed (VIP ended, item removed) and tell everyone
function Kits.refresh(player: Player)
	local data = ctx.Profile.get(player)
	if data then
		data.equipped = saved(player)
		fire(player)
	end
end

local function build(player: Player, data: any, args: { [string]: any }): (any, string?)
	local id = args.planeId
	local kit = if type(id) == "string" then Config.Planes[id] else nil
	if not kit then
		return nil, "Unknown plane"
	end
	local built = data.kits[id] or 0
	local cost = Economy.pieceCost(id, built)
	if not cost or data.owned[id] then
		return nil, "Already built"
	end
	if not ctx.Profile.spend(player, cost, "kit_" .. id) then
		return nil, "Not enough parts"
	end
	built += 1
	data.kits[id] = built
	local total = #Config.PieceOrder
	if built >= total then
		data.owned[id] = true
		ctx.Analytics.event(player, "PlaneFinished", data.stats.match or 0, "Plane - " .. id)
	end
	ctx.Analytics.step(player, "piece")
	ctx.Profile.changed(player)
	return {
		planeId = id,
		pieces = built,
		total = total,
		finished = built >= total,
		testFlight = testReady(data, id),
		nextCost = Economy.pieceCost(id, built),
	}
end

local function equip(player: Player, data: any, args: { [string]: any }): (any, string?)
	local slot, id = args.slot, args.id
	if type(slot) ~= "string" or type(id) ~= "string" or not DEFAULTS[slot] or not fits(slot, id) then
		return nil, "Unknown item"
	end
	if not ctx.Profile.owns(data, id) then
		return nil, "You don't own that yet"
	end
	local borrowed = slot == "Plane" and trying[player] ~= nil
	if borrowed then
		trying[player] = nil
	end
	if data.equipped[slot] ~= id or borrowed then
		data.equipped[slot] = id
		fire(player)
	end
	return { slot = slot, id = id }
end

local function try(player: Player, data: any, args: { [string]: any }): (any, string?)
	local id = args.planeId
	if type(id) ~= "string" or not Config.Planes[id] then
		return nil, "Unknown plane"
	elseif ctx.Profile.owns(data, id) then
		return nil, "That one is yours already"
	elseif not mayTry(player, data, id) then
		return nil, "No free flights left in that one"
	end
	if trying[player] ~= id then
		trying[player] = id
		fire(player)
	end
	return { planeId = id, left = if id == data.loaner then loanerLeft(data) else 1 }
end

-- A new plane of the day. Runs once a second, so midnight needs nothing special; never backwards.
local function roll(player: Player, data: any)
	local day = Economy.day(os.time())
	if day > data.loanerDay then
		data.loaner = Economy.loaner(day, planesOwned(data), data.loaner)
		data.loanerDay = day
		data.loanerUsed = 0
		ctx.Profile.changed(player)
	end
end

-- One second of play in a borrowed plane
local function fly(player: Player, data: any)
	local n = ctx.Slots and ctx.Slots.of(player)
	local slot = if n then ctx.Slots.get(n) else nil
	local id = if slot then slot.attrs.PlaneId else nil
	if not id or not Config.Planes[id] or ctx.Profile.owns(data, id) then
		return
	end
	local match = ctx.Profile.thisMatch(player)
	if match.free[id] or not mayTry(player, data, id) then
		return
	end
	match.flown[id] = (match.flown[id] or 0) + 1
	if match.flown[id] >= Match.Seating.lateJoinShare then
		match.free[id] = true
		local loan = id == data.loaner and loanerLeft(data) > 0
		if loan then
			data.loanerUsed += 1
		else
			data.tested[id] = true
		end
		ctx.Analytics.event(player, "FreeFlight", 1, if loan then "Kind - Loaner" else "Kind - Test flight", "Plane - " .. id)
		ctx.Profile.changed(player)
	end
end

-- Level choices: earned by level, spent one at a time. The offer is made once, here, and stays until it is used.
local function offer(player: Player, data: any): number
	local picks = math.max(0, Economy.picks(Economy.level(data.xp).level) - data.picksUsed)
	if picks > 0 then
		local owned: { [string]: boolean } = {}
		for _, item in Config.Cosmetics do
			owned[item.id] = ctx.Profile.owns(data, item.id)
		end
		data.pickOffer = Economy.offer(player.UserId + data.picksUsed * 7919, owned, data.pickOffer)
	else
		data.pickOffer = {}
	end
	return if #data.pickOffer > 0 then picks else 0 -- owns every look a choice could give
end

local function pick(player: Player, data: any, args: { [string]: any }): (any, string?)
	local id = args.id
	if offer(player, data) == 0 then
		return nil, "No choice to make right now"
	elseif type(id) ~= "string" or not table.find(data.pickOffer, id) then
		return nil, "That look isn't one of the two"
	end
	data.owned[id] = true
	data.picksUsed += 1
	data.pickOffer = {}
	ctx.Analytics.event(player, "LookPicked", data.picksUsed, "Look - " .. id)
	ctx.Profile.changed(player)
	return { id = id, picks = offer(player, data) }
end

function Kits.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onReady(function(player: Player, data: any)
		for id, built in data.kits do
			if Config.Planes[id] and built >= #Config.PieceOrder then
				data.owned[id] = true
			end
		end
		roll(player, data)
		Kits.refresh(player)
	end)
	ctx.Profile.onView(function(player: Player, data: any, view: any)
		view.loanerLeft, view.picks, view.testFlights = 0, 0, {}
		view.flying = Kits.equipped(player).Plane
		if ctx.Profile.status(player) ~= "ready" then
			return
		end
		view.loaner = data.loaner
		view.loanerLeft = loanerLeft(data)
		view.tomorrow = Economy.loaner(Economy.day(os.time()) + 1, planesOwned(data), data.loaner)
		for id in Config.Planes do
			if testReady(data, id) then
				table.insert(view.testFlights, id)
			end
		end
		view.picks = offer(player, data)
		view.pickOffer = if view.picks > 0 then table.clone(data.pickOffer) else nil
	end)
	ctx.Profile.action("TryPlane", try, { rate = 2, burst = 6 })
	ctx.Profile.action("PickLook", pick, { rate = 1, burst = 4 })
	ctx.Profile.action("BuildPiece", build, { rate = 4, burst = 10 })
	ctx.Profile.action("Equip", equip, { rate = 4, burst = 12, any = true })
end

function Kits.start(_: any)
	Players.PlayerRemoving:Connect(function(player: Player)
		trying[player] = nil
	end)
	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild("MatchState")
		while true do
			task.wait(1)
			local phase = state:GetAttribute("Phase")
			for _, player in Players:GetPlayers() do
				local data = ctx.Profile.get(player)
				if data and ctx.Profile.status(player) == "ready" then
					roll(player, data)
					if phase == "Playing" or phase == "Finale" then
						fly(player, data)
					end
					local id = trying[player]
					if id and not mayTry(player, data, id) then -- used up, or the day is over
						trying[player] = nil
						fire(player)
					end
				end
			end
		end
	end)
end

return Kits
