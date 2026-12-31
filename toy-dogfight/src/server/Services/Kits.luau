--!strict
-- Buying planes and missiles with coins, what the player has equipped, and trying a plane before buying it.
--
-- FOR GAMEPLAY CODE:
--   Kits.equipped(player): { Plane, Missile, Paint, Decal, Trail, Burst, Propeller }   always valid ids the player may use; Plane is
--       the one being tried while that is chosen (same as Profile.flyingPlane)
--   Kits.onChange(fn(player))      equipment changed (Equip, save loaded, VIP ended): copy it to the slot. Apply Plane at the next launch
--
-- Actions: BuyPlane {id} -> {id, parts} · BuyMissile {id} -> {id, parts}: parts = coins left. Bought is not equipped yet: send Equip too
--   Equip {slot, id} -> {slot, id}: slot "Plane", "Missile" or a look; equipping a Plane ends a try
--   TryPlane {planeId} -> {planeId}: any plane they could buy, from the next launch to the end of that mission or battle, once a day for
--       each plane. The day is used up after 10 seconds in the air. After it Profile.flyingPlane is their own again, by itself
--   PickLook {id} -> {id, picks}: one of `pickOffer`
-- The view gets `flying` (plane at the next launch) and `tried` ({ [planeId] = true }: had its try today) besides the contract's fields.
-- Looks are bought through BuyCosmetic in Shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Config = require(Shared.Config.Kits)

local DEFAULTS = Config.Defaults :: { [string]: string }

local COUNTS = 10 -- seconds in the air that make it a try

local Kits = {}
local ctx: { [string]: any } = {}
local hooks: { (Player) -> () } = {}
local trying: { [Player]: string } = {} -- the plane being tried

local function fits(slot: string, id: string): boolean
	if slot == "Plane" then
		return Config.Planes[id] ~= nil
	elseif slot == "Missile" then
		return Config.Missiles[id] ~= nil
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

local function playing(): boolean
	local state = ReplicatedStorage:FindFirstChild("MatchState")
	local phase = if state then state:GetAttribute("Phase") else nil
	return phase == "Playing" or phase == "Finale"
end

local function triedToday(data: any, id: string): boolean
	return (data.tried[id] or 0) >= Economy.day(os.time()) -- a clock that went backwards gives nothing extra
end

-- Any plane there is a price for: one whole mission or battle in it, once a day
local function mayTry(player: Player, data: any, id: string): boolean
	if ctx.Profile.status(player) ~= "ready" or ctx.Profile.owns(data, id) or not Economy.price(id) then
		return false
	end
	return not triedToday(data, id) or (playing() and ctx.Profile.thisMatch(player).tried[id] == true)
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

local function buy(list: { [string]: any }, what: string): (Player, any, { [string]: any }) -> (any, string?)
	return function(player, data, args)
		local id = args.id
		local item = if type(id) == "string" then list[id] else nil
		if not item then
			return nil, "Unknown " .. what
		elseif ctx.Profile.owns(data, id) then
			return nil, "That one is yours already"
		end
		local price = Economy.price(id)
		if not price then
			return nil, `Earn {Economy.starsNeeded(id)} stars to get it`
		elseif not ctx.Profile.spend(player, price, id) then
			return nil, "Not enough coins yet"
		end
		data.owned[id] = true
		ctx.Analytics.step(player, "buy")
		ctx.Analytics.event(player, "Bought", data.stats.round or 0, "Item - " .. id)
		ctx.Profile.changed(player)
		return { id = id, parts = data.parts }
	end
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
	end
	if not mayTry(player, data, id) then
		return nil, if Economy.price(id) then "You can try it again tomorrow" else "That one can't be borrowed"
	end
	if trying[player] ~= id then
		trying[player] = id
		fire(player)
	end
	return { planeId = id }
end

-- One second of play in a borrowed plane
local function fly(player: Player, data: any)
	local n = ctx.Slots and ctx.Slots.of(player)
	local slot = if n then ctx.Slots.get(n) else nil
	local id = if slot then slot.attrs.PlaneId else nil
	if not id or not Config.Planes[id] or ctx.Profile.owns(data, id) then
		return
	end
	-- Counts by the plane in the air, so choosing another one meanwhile changes nothing
	local match = ctx.Profile.thisMatch(player)
	match.flown[id] = (match.flown[id] or 0) + 1
	if match.flown[id] == COUNTS then
		match.tried[id] = true
		data.tried[id] = Economy.day(os.time())
		ctx.Analytics.event(player, "FreeFlight", 1, "Plane - " .. id)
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
	ctx.Profile.onReady(function(player: Player)
		Kits.refresh(player)
	end)
	ctx.Profile.onView(function(player: Player, data: any, view: any)
		view.picks = 0
		view.flying = Kits.equipped(player).Plane
		view.tried = {}
		for id in Config.Planes do
			view.tried[id] = triedToday(data, id) or nil
		end
		if ctx.Profile.status(player) ~= "ready" then
			return
		end
		view.picks = offer(player, data)
		view.pickOffer = if view.picks > 0 then table.clone(data.pickOffer) else nil
	end)
	ctx.Profile.action("TryPlane", try, { rate = 2, burst = 6 })
	ctx.Profile.action("PickLook", pick, { rate = 1, burst = 4 })
	ctx.Profile.action("BuyPlane", buy(Config.Planes, "plane"), { rate = 1, burst = 4 })
	ctx.Profile.action("BuyMissile", buy(Config.Missiles, "missile"), { rate = 1, burst = 4 })
	ctx.Profile.action("Equip", equip, { rate = 4, burst = 12, any = true })
end

function Kits.start(_: any)
	Players.PlayerRemoving:Connect(function(player: Player)
		trying[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = ctx.Profile.get(player)
				if data and ctx.Profile.status(player) == "ready" then
					if playing() then
						fly(player, data)
					end
					local id = trying[player]
					if id and not mayTry(player, data, id) then -- that mission is over
						trying[player] = nil
						fire(player)
					end
				end
			end
		end
	end)
end

return Kits
