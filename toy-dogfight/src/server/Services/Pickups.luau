--!strict
-- Weapon and glue pickups at Layout.Pickups, and the bundles shot-down planes leave behind.
--   Pickups.drop(n, position), Pickups.list, Pickups.drops, Pickups.reset(), Pickups.rockets(on): the rocket surprise
-- A spot marked `bonus` in Layout is gold: double ammo.
-- `Drop` {id, pos, parts, floor, team}: it sinks Combat.Drop.sink studs/s to height `floor`. `DropTaken` {id, slot}: slot 0 = it faded away.
-- Calls out: Weapons.give(n, kind), Planes.heal(n, amount), Match.award(n, "drop", ...), Match.live(), Goals.count(n, "pickup"|"glue"|"drop")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Config = require(Shared.Config.Combat)
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local Types = require(Shared.Types)

export type Spot = { info: Types.PickupSpot, folder: Folder, kind: string, ready: boolean, at: number }
export type Bundle = { id: number, pos: Vector3, from: Vector3, floor: number, born: number, team: number }

local Pickups = {}
Pickups.list = {} :: { Spot }
Pickups.drops = {} :: { Bundle }

local ctx: { [string]: any } = {}
local random = Random.new()
local last: { Vector3 } = {}
local lives: { number } = {}
local turn = 0
local nextDrop = 0
local raining = false -- every spot gives rockets

local function choose(spot: Spot)
	local kinds = spot.info.kinds
	local kind = kinds[random:NextInteger(1, #kinds)]
	if #kinds > 1 and kind == spot.kind then
		kind = kinds[(table.find(kinds, kind) :: number) % #kinds + 1]
	end
	if raining then
		kind = "rocket"
	end
	spot.kind = kind
	spot.folder:SetAttribute("Kind", kind)
end

local function setReady(spot: Spot, ready: boolean, at: number)
	spot.ready = ready
	spot.at = at
	spot.folder:SetAttribute("RespawnAt", at)
	spot.folder:SetAttribute("Available", ready)
end

function Pickups.rockets(on: boolean)
	raining = on
	for _, spot in Pickups.list do
		if on then
			choose(spot)
			setReady(spot, true, 0)
		elseif spot.ready then
			choose(spot) -- an empty spot chooses when it fills
		end
	end
end

function Pickups.reset()
	for _, spot in Pickups.list do
		choose(spot)
		setReady(spot, Config.Pickups.readyAtStart, 0)
	end
	for _, d in Pickups.drops do
		Broadcast.all("DropTaken", { id = d.id, slot = 0 })
	end
	table.clear(Pickups.drops)
end

function Pickups.drop(n: number, pos: Vector3)
	if not ctx.Match.live() then
		return
	end
	local D = Config.Drop
	if #Pickups.drops >= D.maxInWorld then
		local old = table.remove(Pickups.drops, 1) :: Bundle
		Broadcast.all("DropTaken", { id = old.id, slot = 0 })
	end
	nextDrop += 1
	local below = Collide.cast(pos, Vector3.new(0, -pos.Y, 0), 0)
	local floor = math.min(pos.Y, math.max(D.floor, if below then below.Y + 5 else 0)) -- rests on the table, not in it
	table.insert(Pickups.drops, { id = nextDrop, pos = pos, from = pos, floor = floor, born = workspace:GetServerTimeNow(), team = ctx.Planes.list[n].team })
	Broadcast.all("Drop", { id = nextDrop, pos = pos, parts = D.parts, floor = floor, team = ctx.Planes.list[n].team })
end

local function take(n: number, spot: Spot, now: number)
	local kind = spot.kind
	if kind == "glue" then
		if Config.Pickups.fireworkBlocksPickups and ctx.Slots.list[n].attrs.Special == "firework" then
			return
		end
		if not ctx.Planes.heal(n, Config.Pickups.glueHeal) then
			return
		end
	elseif not ctx.Weapons.give(n, kind, spot.info.bonus) then
		return
	end
	setReady(spot, false, now + (if raining then MatchConfig.Surprises.rockets.respawn else Config.Pickups.respawn[kind]))
	Broadcast.all("Pickup", { slot = n, id = spot.info.id, kind = kind })
	if ctx.Match.live() then
		ctx.Goals.count(n, "pickup")
		if kind == "glue" then
			ctx.Goals.count(n, "glue")
		end
	end
end

function Pickups.step(_dt: number, now: number)
	for _, spot in Pickups.list do
		if not spot.ready and now >= spot.at then
			choose(spot)
			setReady(spot, true, 0)
		end
	end
	local D = Config.Drop
	for i = #Pickups.drops, 1, -1 do
		local d = Pickups.drops[i]
		local age = now - d.born
		if age >= D.life then
			table.remove(Pickups.drops, i)
			Broadcast.all("DropTaken", { id = d.id, slot = 0 })
		else
			d.pos = Vector3.new(d.from.X, math.max(d.floor, d.from.Y - D.sink * age), d.from.Z)
		end
	end
	-- a third of the planes each step, along the whole way since their last turn
	turn = (turn + 1) % 3
	for n = 1 + turn, #ctx.Planes.list, 3 do
		local p = ctx.Planes.list[n]
		if not p.alive then
			continue
		end
		local to = p.state.position
		local from = if lives[n] == p.life then last[n] else to
		last[n], lives[n] = to, p.life
		local reach = Config.Pickups.radius + p.stats.radius
		for _, spot in Pickups.list do
			if spot.ready then
				local at = spot.info.position
				if math.abs(at.X - to.X) < 40 and math.abs(at.Z - to.Z) < 40 and Ballistics.sweep(at, at, from, to, reach) and not Collide.blocked(to, at) then
					take(n, spot, now)
				end
			end
		end
		for i = #Pickups.drops, 1, -1 do
			local d = Pickups.drops[i]
			if (d.team ~= p.team or now - d.born >= D.ownerDelay) and Ballistics.sweep(d.pos, d.pos, from, to, D.radius + p.stats.radius) then
				table.remove(Pickups.drops, i)
				Broadcast.all("DropTaken", { id = d.id, slot = n })
				ctx.Planes.heal(n, D.heal)
				ctx.Match.award(n, "drop", D.parts, 0, MatchConfig.PlayerScore.drop)
				ctx.Goals.count(n, "drop")
				ctx.Slots.list[n].tally.drops += 1
			end
		end
	end
end

function Pickups.start(_: any)
	Broadcast.onReady(function(player: Player)
		for _, d in Pickups.drops do
			local age = workspace:GetServerTimeNow() - d.born
			Broadcast.to(player, "Drop", { id = d.id, pos = d.pos, parts = Config.Drop.parts, floor = d.floor, team = d.team, age = age, late = true })
		end
	end)
end

function Pickups.init(context: { [string]: any })
	ctx = context
	local root = Instance.new("Folder")
	root.Name = "Pickups"
	for i, info in Layout.Pickups do
		local folder = Instance.new("Folder")
		folder.Name = info.id
		folder.Parent = root
		local spot: Spot = { info = info, folder = folder, kind = "", ready = false, at = 0 }
		Pickups.list[i] = spot
		choose(spot)
		setReady(spot, Config.Pickups.readyAtStart, 0)
	end
	root.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

return Pickups
