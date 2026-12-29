--!strict
-- The map everybody flies in now: every position of it, read as Layout.Rooms, Layout.Nav and so on. The data is in
-- Shared/Maps/<Id>.luau; Layout.use(id) fills this same table in place. Never keep a copy of anything in here made
-- at load time: work it out in Layout.onChange, which also runs once at once.
local Types = require(script.Parent.Types)
local Maps = script.Parent.Maps
local House = require(Maps.House)

export type Opening = Types.Opening
export type RoomEvent = Types.RoomEvent
export type View = Types.View

type Layout = {
	map: string,
	Bounds: { min: Vector3, max: Vector3 },
	Rooms: { Types.Room },
	Openings: { Types.Opening },
	Shelves: { Types.Shelf },
	Switches: { Types.Switch }, -- the light rings are gone; always empty
	Bases: { Types.BaseSpot }, -- none in an operation's map
	Toys: { Types.Target },
	Smash: { Types.Target },
	Jobs: typeof(House.Jobs),
	Secrets: { Types.SecretLine },
	Pickups: { Types.PickupSpot },
	Nav: { Types.NavPoint },
	NavIds: { [string]: number },
	Events: { Types.RoomEvent },
	Spectate: { Types.View },
	Track: { Vector3 }, -- empty: no train
	TrackClosed: boolean,
	TrackSurface: number,
	TrackHeight: number,
	Duct: typeof(House.Duct),
	Op: Types.OpSpots,
	Boss: Types.BossPath?,
	Mood: Types.Mood,
	Menu: { Types.View },
	use: (id: string) -> (),
	has: (id: string) -> boolean,
	onChange: (fn: () -> ()) -> (),
}

local Layout = {} :: Layout

local listeners: { () -> () } = {}
local own = {} :: { [string]: boolean }

local function fill(id: string)
	local map: any = if id == "House" then House else (require :: any)(Maps:FindFirstChild(id))
	local t: any = Layout
	for key in t do
		if not own[key] then
			t[key] = nil
		end
	end
	for _, key in { "Bounds", "Rooms", "Openings", "Shelves", "Bases", "Toys", "Smash", "Secrets", "Pickups", "Nav", "NavIds", "Events" } do
		assert(map[key], id .. " has no " .. key)
	end
	for key, value in map do
		assert(not own[key], key)
		t[key] = value
	end
	t.Track = map.Track or {}
	t.TrackClosed = map.TrackClosed ~= false
	t.Switches = {}
	t.Spectate = map.Spectate or {}
	t.Jobs = map.Jobs or House.Jobs -- where Battle's jobs are; nothing runs them outside the house
	t.Op = map.Op or {}
	t.Mood = map.Mood or House.Mood
	t.Menu = map.Menu or t.Spectate
	Layout.map = id
end

function Layout.has(id: string): boolean
	local m = Maps:FindFirstChild(id)
	return m ~= nil and m:IsA("ModuleScript") and id ~= "Tools"
end

-- Another map. Calls everybody who asked in the order they asked: a module that requires another one that listens comes
-- after it, so it finds that one done.
function Layout.use(id: string)
	if id == Layout.map then
		return
	end
	assert(Layout.has(id), "no map called " .. tostring(id))
	fill(id)
	for _, fn in listeners do
		fn()
	end
end

-- Runs fn now and after every change of map.
function Layout.onChange(fn: () -> ())
	table.insert(listeners, fn)
	fn()
end

for key in Layout :: any do
	own[key] = true
end
own.map = true
fill("House")

return Layout
