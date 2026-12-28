--!strict
-- Building planes from kit pieces, and what the player has equipped.
--
-- FOR GAMEPLAY CODE:
--   Kits.equipped(player): { Plane, Paint, Decal, Trail, Burst, Propeller }   always valid ids the player may use
--   Kits.onChange(fn(player))      equipment changed (Equip, save loaded, VIP ended): copy it to the slot. Apply Plane at the next launch
--
-- Actions: BuildPiece {planeId} -> {planeId, pieces, total, finished} · Equip {slot, id} -> {slot, id}
-- Looks are bought through BuyCosmetic in Shop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Config = require(Shared.Config.Kits)

local DEFAULTS = Config.Defaults :: { [string]: string }

local Kits = {}
local ctx: { [string]: any } = {}
local hooks: { (Player) -> () } = {}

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

function Kits.equipped(player: Player): { [string]: string }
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

-- Drop what is no longer allowed (VIP ended, item removed) and tell everyone
function Kits.refresh(player: Player)
	local data = ctx.Profile.get(player)
	if data then
		data.equipped = Kits.equipped(player)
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
	return { planeId = id, pieces = built, total = total, finished = built >= total }
end

local function equip(player: Player, data: any, args: { [string]: any }): (any, string?)
	local slot, id = args.slot, args.id
	if type(slot) ~= "string" or type(id) ~= "string" or not DEFAULTS[slot] or not fits(slot, id) then
		return nil, "Unknown item"
	end
	if not ctx.Profile.owns(data, id) then
		return nil, "You don't own that yet"
	end
	if data.equipped[slot] ~= id then
		data.equipped[slot] = id
		fire(player)
	end
	return { slot = slot, id = id }
end

function Kits.init(context: { [string]: any })
	ctx = context
	ctx.Profile.onReady(function(player: Player, data: any)
		for id, built in data.kits do
			if Config.Planes[id] and built >= #Config.PieceOrder then
				data.owned[id] = true
			end
		end
		Kits.refresh(player)
	end)
	ctx.Profile.action("BuildPiece", build, { rate = 4, burst = 10 })
	ctx.Profile.action("Equip", equip, { rate = 4, burst = 12, any = true })
end

return Kits
