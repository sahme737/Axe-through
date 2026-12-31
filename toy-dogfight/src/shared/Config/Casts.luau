--!strict
-- What is baked as it stands: the small parts of these groups are one mesh each (Shared/Sculpt.cast). The parts stay the drawing: change
-- a room, then run tools/harness/dump_cast.luau and tools/blender/furniture/bake.py <set> again. Without ids the parts are what you see.
--   groups: names of models in the map (every one of that name; "Harbour/Plant": only those in a Harbour); skip: models inside them that something moves or looks for;
--   min, max: only parts whose middle lies in there. A part with its own name, an attribute, a light or a picture is never taken.
--   largest: parts longer than this stay parts (walls and panels: 12 triangles, and a picture would be blurred on them).
-- Only things that stand still, or groups that move as a whole (then no other group in the same entry).
export type Cast = { set: string, piece: string, groups: { string }, skip: { string }?, min: Vector3?, max: Vector3?, largest: number? }

local v3 = Vector3.new
-- Every set and its pictures: C colour, R roughness, M metalness (tools/paste_ids.py reads these lines)
local Sets: { [string]: string } = {
	shelfA = "CRM",
	shelfB = "CRM",
	shelfC = "CRM",
	storeedge = "CR",
	storeplaza = "CRM",
	storeback = "CR",
	planets = "CRM",
	egyptwall = "CR",
	egyptthings = "CRM",
	bones = "CR",
	halls2 = "CRM",
	museumshell = "CR",
	tubs = "CRM",
	bathwalls = "CRM",
	harbour = "CRM",
	northwall = "CRM",
	dressing = "CR",
	airing = "CRM",
	hallway = "CRM",
	tracks = "CRM",
	rooms = "CRM",
}
local Maps: { [string]: { Cast } } = { ToyStore = {}, Museum = {}, Bathroom = {}, House = {} }
local function add(
	map: string,
	set: string,
	piece: string,
	groups: { string },
	more: { skip: { string }?, min: Vector3?, max: Vector3?, largest: number? }?
)
	local m = more or {} :: any
	table.insert(Maps[map], { set = set, piece = piece, groups = groups, skip = m.skip, min = m.min, max = m.max, largest = m.largest })
end
local FAR = 1e4
local function west(x: number): any
	return { max = v3(x, FAR, FAR) }
end
local function east(x: number): any
	return { min = v3(x, -FAR, -FAR) }
end
local function north(z: number): any
	return { max = v3(FAR, FAR, z) }
end
local function south(z: number): any
	return { min = v3(-FAR, -FAR, z) }
end

-- Toy store: every bay of the long shelves from both sides, three compartments each
for name, x in { A = -160, B = -92, C = 96 } :: { [string]: number } do
	for side = 1, 2 do
		for bay = 1, 4 do
			local z = 46 - 36 * bay
			add("ToyStore", "shelf" .. name, (if side == 1 then "west" else "east") .. bay, { "Shelf" .. name }, {
				min = v3(if side == 1 then x - 30 else x, 5.5, z),
				max = v3(if side == 1 then x else x + 30, 71.4, z + 36),
				largest = 33.5,
			})
		end
	end
end
add("ToyStore", "storeedge", "teddies1", { "TeddyWall" }, north(-26))
add("ToyStore", "storeedge", "teddies2", { "TeddyWall" }, south(-26))
add("ToyStore", "storeedge", "trains1", { "ModelRailway" }, north(-26))
add("ToyStore", "storeedge", "trains2", { "ModelRailway" }, south(-26))
add("ToyStore", "storeedge", "lost", { "LostProperty" })
add("ToyStore", "storeplaza", "ballpit", { "BallPit" })
add("ToyStore", "storeplaza", "claw", { "ClawMachine" }, { skip = { "ClawRoof" } })
add("ToyStore", "storeplaza", "lamps", { "Plaza/ShopLamp" })
add("ToyStore", "storeplaza", "net", { "PitNet" }) -- bursts as a whole
add("ToyStore", "storeplaza", "week", { "ToyOfTheWeek", "Picnic" })
add("ToyStore", "storeplaza", "till", { "Till", "MrPuddlewick", "Umbrellas" })
add("ToyStore", "storeplaza", "air", { "PaperDragon", "ModelPlane" })
add("ToyStore", "storeplaza", "floor1", { "ChalkGame", "CarrotHeist", "Marbles", "ReturnsTrolley", "Ladder" })
add("ToyStore", "storeplaza", "floor2", { "WoolRoad", "ChalkCarPark", "MopBucket", "FireBuckets" })
add("ToyStore", "storeback", "ward", { "Hospital/Ward" }, { skip = { "WashingLine" } })
add("ToyStore", "storeback", "queue", { "Queue", "CounterArch", "BearChart", "BubbleShelf", "StaffOfTheMonth" })
add("ToyStore", "storeback", "stock", { "Rack", "ForkLift", "Conveyor" })
-- the fort comes down piece by piece (BigMoments.fort): what is on it falls in six lumps, among its crates, posts and keep
for i, x in { -FAR, 15, 77 } do
	for j, y in { -FAR, 34 } do
		add("ToyStore", "storeback", "fort" .. (i * 2 + j - 2), { "FortShell" }, {
			min = v3(x, y, -FAR),
			max = v3(({ 15, 77, FAR })[i], ({ 34, FAR })[j], FAR),
		})
	end
end
add("ToyStore", "storeback", "terrace", { "Terrace", "Outside/StreetLamp" })
add("ToyStore", "storeback", "sea", { "WindowSea", "WindowAirfield", "Shell/Panes" })

-- Museum
add("Museum", "planets", "orrery1", { "Orrery" }, west(-254))
add("Museum", "planets", "orrery2", { "Orrery" }, east(-254))
add("Museum", "planets", "moon", { "MoonLanding" })
add("Museum", "planets", "hole", { "BlackHole", "Pluto" })
add("Museum", "planets", "rocket", { "Rocket" })
add("Museum", "planets", "telescope", { "Telescope" })
add("Museum", "planets", "small", { "Stars", "Meteorite", "MoonRockCase" })
add("Museum", "egyptwall", "north", { "Writing" }, north(-60))
add("Museum", "egyptwall", "west", { "Writing" }, { min = v3(-FAR, -FAR, -60), max = v3(240, FAR, FAR) })
add("Museum", "egyptwall", "east", { "Writing" }, { min = v3(240, -FAR, -60) })
add("Museum", "egyptthings", "palms1", { "Palm" }, west(250))
add("Museum", "egyptthings", "palms2", { "Palm" }, east(250))
add("Museum", "egyptthings", "coffin1", { "Coffin1" })
add("Museum", "egyptthings", "coffin2", { "Coffin2" })
add("Museum", "egyptthings", "coffin3", { "Coffin3", "MummysWay" })
add("Museum", "egyptthings", "sphinx", { "Sphinx" })
add("Museum", "egyptthings", "gate", { "TempleGate" })
add("Museum", "egyptthings", "boat", { "SunBoat" })
add("Museum", "egyptthings", "treasure", { "Treasure", "Egypt/NoseCase" })
add("Museum", "bones", "whale1", { "Whale" }, north(6))
add("Museum", "bones", "whale2", { "Whale" }, south(6))
add("Museum", "bones", "bird1", { "BoneBird1" })
add("Museum", "bones", "bird2", { "BoneBird2" })
add("Museum", "bones", "ammonite", { "Ammonite" })
add("Museum", "bones", "dodo", { "Dodo" })
add("Museum", "halls2", "sphere", { "ArmillarySphere", "Pulpit" })
add("Museum", "halls2", "westside", { "FlyingCase", "TrilobiteCase", "InfoDesk", "GreatHall/Plant" })
add("Museum", "halls2", "eastside", { "CrumbCase", "EggCase", "NightGuard", "CrystalCase", "FootCase" })
add("Museum", "halls2", "pictures", { "GreatHall/Pictures" })
add("Museum", "halls2", "toys", { "ToyShelves" })
add("Museum", "halls2", "shirts", { "Shirts", "Postcards", "LuckyDip" })
add("Museum", "halls2", "counter", { "GiftShop/Counter", "WindowShelf" })
add("Museum", "halls2", "extras", { "ShopExtras" })
add("Museum", "museumshell", "hall", { "Shell" }, { min = v3(-165, -FAR, -FAR), max = v3(165, 124, FAR) })
add("Museum", "museumshell", "roof", { "Shell" }, { min = v3(-165, 124, -FAR), max = v3(165, FAR, FAR) })
add("Museum", "museumshell", "west", { "Shell" }, west(-165))
add("Museum", "museumshell", "east", { "Shell" }, east(165))

-- Bathroom
for i, x in { -FAR, 0, 56, 112 } do
	add("Bathroom", "tubs", "tub" .. i, { "Tub/Tub" }, {
		skip = { "BathPlug", "PlugChain", "BathWater", "FloodWater" },
		min = v3(x, -FAR, -FAR),
		max = v3(({ 0, 56, 112, FAR })[i], 84, FAR),
	})
end
add("Bathroom", "tubs", "above", { "Tub/Tub" }, { skip = { "BathPlug", "PlugChain", "BathWater", "FloodWater" }, min = v3(-FAR, 84, -FAR) })
add("Bathroom", "bathwalls", "north", { "BathroomShell" }, north(-80))
add("Bathroom", "bathwalls", "west", { "BathroomShell" }, { min = v3(-FAR, -FAR, -80), max = v3(-60, FAR, FAR) })
add("Bathroom", "bathwalls", "east", { "BathroomShell" }, { min = v3(-60, -FAR, -80) })
add("Bathroom", "bathwalls", "dress", { "DressingShell" })
add("Bathroom", "bathwalls", "air", { "AiringShell" })
local SILL = { "Harbour/Plant", "Harbour/Flowers", "Harbour/Radiator", "Harbour/Radio", "ShipInBottle" }
add("Bathroom", "harbour", "sill1", SILL, west(0))
add("Bathroom", "harbour", "sill2", SILL, east(0))
add("Bathroom", "harbour", "lighthouse", { "ToothbrushLighthouse", "LollyRaft" })
add("Bathroom", "harbour", "mount", { "MountTowel", "Harbour/Duckling", "Harbour/Boot" })
add("Bathroom", "harbour", "rack", { "LaunchRack", "Chandelier" })
local APART = {
	"Plant",
	"Flowers",
	"Radiator",
	"Radio",
	"ShipInBottle",
	"ToothbrushLighthouse",
	"LollyRaft",
	"MountTowel",
	"Duckling",
	"Boot",
	"LaunchRack",
	"Chandelier",
}
for i, at in { { -FAR, -FAR }, { 0, -FAR }, { -FAR, 0 }, { 0, 0 } } do
	add("Bathroom", "harbour", "rest" .. i, { "House/Harbour" }, {
		skip = APART,
		min = v3(at[1], -FAR, at[2]),
		max = v3(if at[1] == 0 then FAR else 0, FAR, if at[2] == 0 then FAR else 0),
	})
end

add("Bathroom", "northwall", "west", { "NorthWall/NorthWall" }, { skip = { "SinkLake" }, max = v3(20, FAR, FAR) })
add("Bathroom", "northwall", "east", { "NorthWall/NorthWall" }, { skip = { "SinkLake" }, min = v3(20, -FAR, -FAR) })
add("Bathroom", "northwall", "sink", { "SinkLake" })
add("Bathroom", "northwall", "ring", { "PlugChain" }) -- the swim ring; the whole chain moves with it
add("Bathroom", "dressing", "basket", { "LaundryBasket" }, { largest = 70 })
add("Bathroom", "dressing", "table", { "DressingTable", "Stool" })
add("Bathroom", "dressing", "wardrobe", { "Wardrobe", "TubChair", "Dressing/Plant" })
add("Bathroom", "dressing", "dam", { "TowelDam", "DressForm" })
add("Bathroom", "dressing", "lid", { "BasketLid", "Dressing/Screen", "Dressing/Sideboard" })
add("Bathroom", "airing", "linen", { "LinenShelves" })
add("Bathroom", "airing", "boiler", { "Boiler" })
add("Bathroom", "airing", "quilt", { "Quilt", "DoorRaft", "IroningBoard" })
add("Bathroom", "airing", "corner", { "ShowerCorner/ShowerCorner" })
add("Bathroom", "airing", "rose", { "ShowerCorner/Shower" })
add(
	"Bathroom",
	"airing",
	"rest",
	{ "House/Airing" },
	{ skip = { "LinenShelves", "Boiler", "Quilt", "DoorRaft", "IroningBoard", "Pulley", "TinLamp" } }
)

-- The house
add("House", "hallway", "coats", { "CoatRack" })
add("House", "hallway", "stairs", { "Stairs", "Den", "UnderStairs" })
add("House", "hallway", "pictures", { "PicturesWest", "Hallway/Radiator" })
add("House", "hallway", "post", { "TelephoneTable", "Lantern", "PicturesEast" })
add("House", "tracks", "west", { "Railway/Railway" }, west(-62))
add("House", "tracks", "middle", { "Railway/Railway" }, { min = v3(-62, -FAR, -FAR), max = v3(62, FAR, FAR) })
add("House", "tracks", "east", { "Railway/Railway" }, east(62))
add("House", "rooms", "north", { "NorthCabinets", "CounterThings" }, { skip = { "DoorInside" } })
add("House", "rooms", "sill", { "Sill", "CabinetTops", "WestThings" })
add("House", "rooms", "table", { "Kitchen/Table", "Ivy", "KitchenMess" })
add("House", "rooms", "ledge", { "WindowLedge" })
add("House", "rooms", "kit", { "PlaneKit", "LivingMess" })
add("House", "rooms", "fire", { "Fireplace", "SconceEast" })

return { Sets = Sets, Maps = Maps }
