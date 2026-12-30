--!strict
-- In which order the server fetches the uploaded meshes (MeshKit.loadServer), and which of them a map is built with.
-- A new set of Config/Models goes in here too, tests/mesh_loading.luau says so when it is missing.
local Casts = require(script.Parent.Casts)

local MeshOrder = {}

-- Roblox names no limit for AssetService:CreateMeshPartAsync. This many at once is our own caution, not a number of theirs.
MeshOrder.Parallel = 20
MeshOrder.Tries = 3
MeshOrder.Again = 2 -- seconds before the second try, twice that before the third
MeshOrder.Patience = 40 -- a call that has not answered by then is given up
MeshOrder.Start = 6 -- the first map waits at most this long, all its meshes together
MeshOrder.Mission = 3 -- a mission map, counted from the pick; the squad sees the briefing meanwhile

-- The hand-made sets (tools/blender/furniture) each map draws. Its casts were baked with exactly these in place.
MeshOrder.Furniture = {
	House = { "kitchen", "garden", "library", "living", "seats", "table", "cloth" },
	ToyStore = { "store", "table", "cloth", "mission" },
	Bathroom = { "halls", "cloth" },
	Museum = { "halls", "library", "mission" },
} :: { [string]: { string } }

-- Drawn by the clients on that map, so not worth waiting for: next in line once its mission is picked
MeshOrder.Bosses = {
	ToyStore = { "keep" },
	Bathroom = { "tide", "motherduck" },
	Museum = { "rexy" },
} :: { [string]: { string } }

-- What the film before the very first flight is made of: the loading page waits for it
MeshOrder.Opening = { "soft", "rook", "maddox", "hatch", "young", "keepsake", "table", "seats", "living", "sprout", "dart", "bumble", "loop", "comet" }

-- Everything the server builds that map with
function MeshOrder.map(id: string): { string }
	local out: { string } = if id == "House" then { "soft" } else { "soft", "rounds" } -- the house's own rings are in "soft"
	for _, set in MeshOrder.Furniture[id] or {} do
		table.insert(out, set)
	end
	for _, cast in Casts.Maps[id] or {} do
		if not table.find(out, cast.set) then
			table.insert(out, cast.set)
		end
	end
	return out
end

-- First to last; within a line all are equal
local groups: { { string } } = {
	MeshOrder.map("House"),
	{ "workshop", "stand", "arrowMenu", "talonMenu", "mantaMenu", "grizzlyMenu" }, -- the hangar: what a player sees first
	{ "sprout", "dart", "bumble", "loop", "comet", "mallard", "arrow", "talon", "manta", "grizzly", "saucer" },
	{ "missiles", "pickups", "train", "engine", "coach", "fort", "guards", "loot" },
	MeshOrder.map("ToyStore"),
	MeshOrder.map("Bathroom"),
	MeshOrder.map("Museum"),
	{ "keep", "tide", "motherduck", "rexy" },
	{ "keepsake", "rook", "maddox", "hatch", "young" }, -- only in films
}
MeshOrder.Rank = {} :: { [string]: number }
for rank, sets in groups do
	for _, set in sets do
		MeshOrder.Rank[set] = MeshOrder.Rank[set] or rank
	end
end

return MeshOrder
