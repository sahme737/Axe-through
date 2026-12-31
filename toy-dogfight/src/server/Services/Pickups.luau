--!strict
-- Weapon and glue pickups at Layout.Pickups. What broken things and planes leave behind: Batteries.
--   Pickups.list, Pickups.reset()
-- A spot marked `bonus` in Layout is gold: double ammo.
-- Calls out: Weapons.give(n, kind), Planes.heal(n, amount), Match.live(), Goals.count(n, "pickup"|"glue")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Config = require(Shared.Config.Combat)
local Layout = require(Shared.Layout)
local Types = require(Shared.Types)

export type Spot = { info: Types.PickupSpot, kinds: { string }, folder: Folder, kind: string, ready: boolean, at: number }

local Pickups = {}
Pickups.list = {} :: { Spot }

local ctx: { [string]: any } = {}
local random = Random.new()
local last: { Vector3 } = {}
local lives: { number } = {}
local turn = 0

local function choose(spot: Spot)
	local kinds = spot.kinds
	local kind = kinds[random:NextInteger(1, #kinds)]
	if #kinds > 1 and kind == spot.kind then
		kind = kinds[(table.find(kinds, kind) :: number) % #kinds + 1]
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

function Pickups.reset()
	for _, spot in Pickups.list do
		choose(spot)
		setReady(spot, Config.Pickups.readyAtStart, 0)
	end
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
	setReady(spot, false, now + Config.Pickups.respawn[kind])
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
	end
end

function Pickups.init(context: { [string]: any })
	ctx = context
	local root = Instance.new("Folder")
	root.Name = "Pickups"
	local off = Config.Pickups.off
	Layout.onChange(function()
		for _, spot in Pickups.list do
			spot.folder:Destroy()
		end
		table.clear(Pickups.list)
		for _, info in Layout.Pickups do
			local kinds = {}
			for _, kind in info.kinds do
				if not table.find(off, kind) then
					table.insert(kinds, kind)
				end
			end
			if #kinds == 0 and info.bonus then -- a shortcut always pays
				kinds[1] = "rocket"
			end
			if #kinds == 0 then
				continue
			end
			local folder = Instance.new("Folder")
			folder.Name = info.id
			folder.Parent = root
			local spot: Spot = { info = info, kinds = kinds, folder = folder, kind = "", ready = false, at = 0 }
			table.insert(Pickups.list, spot)
			choose(spot)
			setReady(spot, Config.Pickups.readyAtStart, 0)
		end
	end)
	root.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

return Pickups
