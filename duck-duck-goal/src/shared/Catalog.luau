--!strict
-- Lookups over Config.Shop.Items, shared by the server (prices, ownership) and the client (shop UI,
-- previews). Owned items travel as a comma-separated Player attribute ("Owned").
-- Kinds: Hat, Color, Trail, Dunk (the duck's look) and Tag (name-tag style, wave 2).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Item = Config.ShopItem

local Catalog = {}

local byId: { [string]: Item } = {}
local byKind: { [string]: { Item } } = {}
for _, item in Config.Shop.Items do
	assert(byId[item.Id] == nil, "duplicate shop item " .. item.Id)
	byId[item.Id] = item
	local list = byKind[item.Kind]
	if not list then
		list = {}
		byKind[item.Kind] = list
	end
	table.insert(list, item)
end

function Catalog.get(id: unknown): Item?
	if type(id) ~= "string" then
		return nil
	end
	return byId[id]
end

function Catalog.ofKind(kind: string): { Item }
	return byKind[kind] or {}
end

-- Free items (price 0, not VIP, not earned) are owned by everyone.
function Catalog.isFree(item: Item): boolean
	return item.Price <= 0 and not item.Vip and not item.Earned
end

-- Earned items (wave 2: collection ducks, name-tag styles) come only from milestones: never sold,
-- never in the chest, never worn by bots.
function Catalog.isEarned(item: Item): boolean
	return item.Earned == true
end

function Catalog.parseOwned(text: unknown): { [string]: boolean }
	local set: { [string]: boolean } = {}
	if type(text) == "string" then
		for id in string.gmatch(text, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

function Catalog.ownedText(set: { [string]: boolean }): string
	local list = {}
	for id, on in set do
		if on and byId[id] then
			table.insert(list, id)
		end
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- Can this player wear the item? (owned or free; VIP items need the pass)
function Catalog.canUse(item: Item, owned: { [string]: boolean }, vip: boolean): boolean
	if item.Vip then
		return vip
	end
	return Catalog.isFree(item) or owned[item.Id] == true
end

-- Free colours, for players with nothing equipped and for bots.
function Catalog.freeColors(): { Item }
	local list = {}
	for _, item in Catalog.ofKind("Color") do
		if Catalog.isFree(item) then
			table.insert(list, item)
		end
	end
	return list
end

return Catalog
