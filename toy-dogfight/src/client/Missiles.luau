--!strict
-- How the missiles of the loadout look while they fly (Config.Combat.Loadout), and what two of them leave behind. Shots decides where they are.
--   Missiles.build(id): Model                     nose -Z. Also what bosses throw ("soap", "bones"...), "pudding", "popper" (of a party bomb) and "bee" for the swarm
--   Missiles.turn(id, age, seed): CFrame          its own way of flying, on top of where it points
--   Missiles.wander(id, age, seed): Vector3       studs off its true line, in its own space: only for the eye
--   Missiles.sit(position, n?)                    a tiny duck stays on what was hit: target n (plane or thing), nil = the house
--   Missiles.freeze(n, share)                     ice round plane n until it melts or rolls it off
--   Missiles.step(dt), Missiles.clear(), Missiles.stats()
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Combat = require(Shared.Config.Combat)
local Demo = require(script.Parent.Demo)
local MatchConfig = require(Shared.Config.Match)
local MeshKit = require(Shared.MeshKit)

local V3, rgb = Vector3.new, Color3.fromRGB

local DUCKS = 8 -- sitting at once: the oldest goes first
local SITS = 7 -- seconds
local LOOK: { [string]: string } = { swarm = "bee" }
local SIZE: { [string]: number } = { rocket = 0.95, duck = 1, bee = 0.85, lolly = 1.1, party = 1.1, pickle = 1.25 }
local PAINT: MeshKit.Finishes = {
	Caramel = { color = rgb(146, 74, 30), reflect = 0.14 },
	Custard = { color = rgb(255, 214, 110), reflect = 0.1 },
	Cherry = { color = rgb(226, 34, 56), reflect = 0.16 },
	Ice = { color = rgb(150, 230, 255), reflect = 0.2, clear = 0.35 },
	Snow = { color = rgb(240, 252, 255), reflect = 0.06 },
	Pink = { color = rgb(255, 110, 170), reflect = 0.08 },
	Sponge = { color = rgb(255, 206, 70) },
	Hole = { color = rgb(222, 158, 38) },
	Film = { color = rgb(206, 240, 255), reflect = 0.25, clear = 0.45 },
	Bone = { color = rgb(250, 234, 200), reflect = 0.03 },
}

type Duck = { model: Model, n: number?, off: CFrame, left: number, born: number }
type Ice = { model: Model, left: number }

local Missiles = {}
local ctx: { [string]: any } = {}
local home: Instance
local clock = 0
local ducks: { Duck } = {}
local spare: { Model } = {}
local ice: { [number]: Ice } = {}
local PARK = CFrame.new(0, 4300, 0)

local function plain(model: Model): Model
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	return model
end

local function pudding(): Model
	local l = MeshKit.list("pudding")
	MeshKit.drum(l, "Custard", V3(0, -0.5, 0), Vector3.yAxis, 2.6, 0.9)
	MeshKit.drum(l, "Custard", V3(0, 0.1, 0), Vector3.yAxis, 2.1, 0.7)
	MeshKit.drum(l, "Caramel", V3(0, 0.55, 0), Vector3.yAxis, 1.8, 0.4)
	for i = 0, 4 do
		local a = i / 5 * 2 * math.pi
		MeshKit.ball(l, "Caramel", V3(0.4, 0.9, 0.4), CFrame.new(math.cos(a) * 0.95, 0.2, math.sin(a) * 0.95))
	end
	MeshKit.ball(l, "Cherry", V3(0.7, 0.7, 0.7), CFrame.new(0, 1, 0))
	return MeshKit.build("Pudding", l.specs, PAINT)
end

local function popper(): Model
	local l = MeshKit.list("popper")
	MeshKit.ball(l, "Pink", V3(1.1, 1.1, 1.1), CFrame.new())
	MeshKit.ball(l, "Custard", V3(0.5, 0.5, 0.5), CFrame.new(0, 0.5, 0))
	return MeshKit.build("Popper", l.specs, PAINT)
end

-- What toys and bosses throw (OpRules.weapon): bright, and as fat as it hits
local THROWN: { [string]: (MeshKit.List) -> () } = {
	soap = function(l)
		MeshKit.block(l, "Pink", V3(3, 1.6, 4.6), CFrame.new())
		MeshKit.block(l, "Snow", V3(2, 1.8, 3), CFrame.new())
	end,
	sponge = function(l)
		MeshKit.block(l, "Sponge", V3(5, 3.4, 6.4), CFrame.new())
		for i = 0, 7 do
			local side = if i % 2 == 0 then 1 else -1
			MeshKit.ball(l, "Hole", V3(1.1, 0.4, 1.1), CFrame.new((i * 3 % 5 - 2) * 0.8, side * 1.7, (i * 5 % 7 - 3) * 0.8))
			MeshKit.ball(l, "Hole", V3(0.4, 0.9, 1), CFrame.new(side * 2.5, (i % 3 - 1) * 0.9, (i * 5 % 7 - 3) * 0.8))
		end
	end,
	bubbles = function(l)
		MeshKit.ball(l, "Film", V3(5.4, 5.4, 5.4), CFrame.new())
		MeshKit.ball(l, "Snow", V3(1.2, 1.5, 0.5), CFrame.new(-1.3, 1.4, -1.6) * CFrame.Angles(0, 0.6, 0.5))
	end,
	bones = function(l)
		MeshKit.rod(l, "Bone", V3(0, 0, -3), V3(0, 0, 3), 1.5)
		for _, z in { -3.2, 3.2 } do
			for _, x in { -0.9, 0.9 } do
				MeshKit.ball(l, "Bone", V3(2, 1.8, 2), CFrame.new(x, 0, z))
			end
		end
	end,
	springs = function(l)
		for i = 0, 15 do
			local a, b = i * 1.05, (i + 1) * 1.05
			MeshKit.rod(l, "Brass", V3(math.cos(a) * 1.4, math.sin(a) * 1.4, i * 0.3 - 2.4), V3(math.cos(b) * 1.4, math.sin(b) * 1.4, i * 0.3 - 2.1), 0.5)
		end
	end,
}

function Missiles.build(id: string): Model
	local thrown = THROWN[id]
	if thrown then
		local l = MeshKit.list(id)
		thrown(l)
		return plain(MeshKit.build("Thrown_" .. id, l.specs, PAINT))
	end
	if id == "pudding" then
		return plain(pudding())
	elseif id == "popper" then
		return plain(popper())
	end
	local look = LOOK[id] or id
	return plain(Demo.model(look, SIZE[look]))
end

local TAU = 2 * math.pi
function Missiles.turn(id: string, age: number, seed: number): CFrame
	local t = age + seed
	if id == "duck" then -- it waddles
		return CFrame.Angles(math.sin(t * 9) * 0.12, math.sin(t * 9) * 0.2, math.sin(t * 9) * 0.35)
	elseif id == "swarm" then
		return CFrame.Angles(0, math.sin(t * 13) * 0.35, math.sin(t * 17) * 0.4)
	elseif id == "pickle" then -- far too big to hurry
		return CFrame.Angles(0, 0, math.sin(t * 2) * 0.35)
	elseif id == "bones" or id == "sponge" or id == "soap" then
		return CFrame.Angles(t * 7 % TAU, t * 3 % TAU, 0)
	elseif id == "bubbles" then
		return CFrame.Angles(0, 0, math.sin(t * 4) * 0.3)
	elseif id == "lolly" then
		return CFrame.Angles(0, 0, t * 7 % TAU)
	end
	return CFrame.Angles(0, 0, t * 9 % TAU)
end

function Missiles.wander(id: string, age: number, seed: number): Vector3
	if id ~= "swarm" then
		return Vector3.zero
	end
	local size = math.min(age * 4, 1.4)
	return V3(math.sin(age * 11 + seed * 5) * size, math.cos(age * 9 + seed * 3) * size, 0)
end

local function pose(n: number): CFrame?
	return if n > MatchConfig.Seats then ctx.Things.pose(n) else (ctx.RemotePlanes.pose(n))
end

local function away(i: number, puff: boolean)
	local d = table.remove(ducks, i) :: Duck
	if puff and d.model.PrimaryPart then
		ctx.Effects.emit("puff", (d.model.PrimaryPart :: BasePart).CFrame.Position, nil, rgb(255, 246, 226), 4)
	end
	MeshKit.place(d.model, PARK)
	table.insert(spare, d.model)
end

function Missiles.sit(position: Vector3, n: number?)
	if #ducks >= DUCKS then
		away(1, false)
	end
	local model: Model = table.remove(spare) :: any
	if not model then
		model = plain(Demo.model("duck", 0.45))
		model.Name = "TinyDuck"
		model.Parent = home
	end
	local off = CFrame.new(position)
	if n then
		local cf = pose(n)
		if not cf then
			table.insert(spare, model)
			return
		end
		-- on a plane it rides behind the pilot; on a thing it stays where it landed
		off = if n <= MatchConfig.Seats then CFrame.new(0, 2.3, 2.6) else cf:ToObjectSpace(CFrame.new(position))
	end
	table.insert(ducks, { model = model, n = n, off = off, left = SITS, born = clock })
end

function Missiles.freeze(n: number, _share: number)
	local now = ice[n]
	if not now then
		local l = MeshKit.list("ice")
		for i = 0, 6 do
			local a = i / 7 * TAU
			local size = 1.5 + (i * 7 % 5) * 0.3
			MeshKit.block(l, if i % 3 == 0 then "Snow" else "Ice", V3(size, size * 0.8, size * 1.3), CFrame.new(math.cos(a) * 1.7, 0.2 + math.sin(a) * 1.1, (i % 4 - 1.5) * 1.8) * CFrame.Angles(a, a * 2, a * 3))
		end
		local model = plain(MeshKit.build("IceOnPlane", l.specs, PAINT))
		model.Parent = home
		now = { model = model, left = 0 }
		ice[n] = now
	end
	now.left = Combat.Slow.time
end

local function melt(n: number)
	local model = ice[n].model
	ice[n] = nil
	model:Destroy()
end

function Missiles.step(dt: number)
	clock += dt
	for i = #ducks, 1, -1 do
		local d = ducks[i]
		d.left -= dt
		local at: CFrame? = CFrame.identity
		if d.n then
			at = pose(d.n)
		end
		if not at or d.left <= 0 then
			away(i, true)
			continue
		end
		local t = clock - d.born
		local hop = math.abs(math.sin(math.min(t * 7, math.pi * 3))) * math.exp(-t * 2.2) * 1.6
		local turn = if d.n and d.n <= MatchConfig.Seats then CFrame.identity else CFrame.Angles(0, math.sin(t * 0.8) * 0.9, 0)
		MeshKit.place(d.model, at * d.off * CFrame.new(0, 0.5 + hop, 0) * turn * CFrame.Angles(0, 0, math.sin(t * 5) * 0.12))
	end
	for n, i in ice do
		i.left -= dt
		local cf: CFrame? = pose(n)
		if not cf or i.left <= 0 or ctx.RemotePlanes.rolling(n) then
			if cf then
				ctx.Effects.chips("stars", cf.Position, { rgb(222, 248, 255), rgb(120, 220, 255) }, 8, { speed = 0.7, life = 0.8 })
			end
			melt(n)
		else
			MeshKit.place(i.model, cf)
		end
	end
end

function Missiles.clear()
	for i = #ducks, 1, -1 do
		away(i, false)
	end
	for n in table.clone(ice) do
		melt(n)
	end
end

function Missiles.stats(): { ducks: number, ice: number }
	local frozen = 0
	for _ in ice do
		frozen += 1
	end
	return { ducks = #ducks, ice = frozen }
end

function Missiles.init(context: { [string]: any }, folder: Instance)
	ctx, home = context, folder
end

return Missiles
