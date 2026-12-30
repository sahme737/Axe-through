--!strict
-- Looks in 3D: paints, stickers, trails, bursts, propellers and hats as the shop, the level choices and the end screen show them.
-- The shop itself is the LOOKS page of Controllers/Hangar.
--   ShopUi.items[slot]                      the looks of a slot, in order
--   ShopUi.sample(item): models, options    the thing itself, small, for UiKit.view
--   ShopUi.dress(view, item): fn(clock)     the item on your own plane in any view; call the function every frame
--   ShopUi.wearing(item): planeId, look     your own plane with it on
--   ShopUi.sets()                           Robux sets, empty until ids in Config/Shop are filled in
--   ShopUi.open(slot?)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Kits = require(Shared.Config.Kits)
local Paints = require(Shared.Paints)
local PlaneModel = require(Shared.PlaneModel)
local Store = require(Shared.Config.Shop)
local Ui = require(Shared.Config.Ui)
local UiKit = require(script.Parent.Parent.UiKit)

local C = Ui.Color
local V3 = Vector3.new
local ShopUi = {}

local FIELD: { [string]: string } = { Paint = "paint", Decal = "decal", Trail = "trail", Burst = "burst", Propeller = "propeller", Hat = "hat" }

local ctx: any
type Bit = { part: any, dir: Vector3, spin: Vector3, at: number }

local items: { [string]: { Kits.Cosmetic } } = {}
for _, item in Kits.Cosmetics do
	items[item.slot] = items[item.slot] or {}
	table.insert(items[item.slot], item)
end
for _, list in items do
	table.sort(list, function(a: Kits.Cosmetic, b: Kits.Cosmetic)
		return a.order < b.order
	end)
end
ShopUi.items = items

function ShopUi.sets(): { any }
	local list: { any } = {}
	for _, item in Store.Passes do
		if item.id ~= 0 then
			table.insert(list, item)
		end
	end
	table.sort(list, function(a: any, b: any)
		return a.order < b.order
	end)
	return list
end

local function lookWith(item: Kits.Cosmetic): (string, any)
	local id, look = UiKit.myLook(Paints.Squad)
	local worn: any = look
	worn[FIELD[item.slot]] = item.id
	if item.slot == "Paint" then
		worn.team = -1 -- Paints.Shop: the colour you buy; on a team's plane it may shift (Paints.forTeam)
	end
	return id, worn
end
ShopUi.wearing = lookWith

-- Trails and bursts in 3D ------------------------------------------------------------------------------------

local function colorAt(colors: { Color3 }, t: number): Color3
	local x = math.clamp(t, 0, 0.999) * (#colors - 1)
	local i = math.floor(x) + 1
	return colors[i]:Lerp(colors[math.min(i + 1, #colors)], x - math.floor(x))
end

local function shaped(shape: string, size: Vector3, color: Color3, glow: number?): any
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size = size
	part.Shape = if shape == "ball" then Enum.PartType.Ball else Enum.PartType.Block
	part.Color = color
	part.Material = if (glow or 0) > 0.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	return part
end

-- Beads of trail behind a plane at the origin, nose -Z. `length` in studs.
local function trailBits(item: Kits.Cosmetic, length: number, count: number): { Bit }
	local out: { Bit } = {}
	local style, width = item.style or "ribbon", item.width or 0.8
	local colors = item.colors or { C.light }
	local sides = if style == "twin" then { -3.6, 3.6 } else { 0 }
	for _, x in sides do
		for i = 1, count do
			local t = (i - 1) / count
			if style == "dash" and i % 3 == 0 then
				continue
			end
			local thick = width * (1 - t * 0.75)
			local part = if style == "dots"
				then shaped("ball", V3(1, 1, 1) * thick * (0.6 + (i * 7 % 5) * 0.12), colorAt(colors, t), item.glow)
				else shaped("block", V3(thick, thick * 0.35, length / count * 1.15), colorAt(colors, t), item.glow)
			part.Transparency = t * 0.8
			table.insert(out, { part = part, dir = V3(x, 0, 4.6 + t * length), spin = V3(), at = t })
		end
	end
	return out
end

local function placeTrail(list: { Bit }, time: number)
	for _, bit in list do
		local wave = math.sin(time * 4 - bit.at * 5) * bit.at * 0.9
		bit.part.CFrame = CFrame.new(bit.dir + V3(wave * 0.6, wave, 0))
	end
end

local function burstBits(item: Kits.Cosmetic, count: number): { Bit }
	local out: { Bit } = {}
	local colors = item.colors or { C.light }
	local style = item.style or "bricks"
	for i = 1, count do
		local color = colors[(i - 1) % #colors + 1]
		-- even directions over a ball
		local y = 1 - 2 * (i - 0.5) / count
		local r = math.sqrt(1 - y * y)
		local a = i * 2.39996
		local dir = V3(math.cos(a) * r, y, math.sin(a) * r)
		local k = 0.75 + (i * 13 % 7) * 0.09
		local part
		if style == "bubbles" then
			part = shaped("ball", V3(1.1, 1.1, 1.1) * k, color)
			part.Transparency = 0.35
			part.Reflectance = 0.2
		elseif style == "paint" then
			part = shaped("ball", V3(1.2, 1.2, 1.2) * k, color)
		elseif style == "confetti" then
			part = shaped("block", V3(0.95, 0.08, 0.6) * k, color)
		elseif style == "stars" or style == "sparks" then
			part = shaped("block", if style == "stars" then V3(0.7, 0.7, 0.7) * k else V3(0.18, 0.18, 1.5) * k, color, 1)
		else
			-- as in the game: torn panels, or leaves, both with round edges
			part = shaped("block", (if style == "leaves" then V3(1.3, 0.12, 0.8) else V3(1.3, 0.32, 1)) * k, color)
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = part
		end
		table.insert(out, { part = part, dir = dir * (0.75 + (i * 5 % 4) * 0.12), spin = V3(i * 1.7, i * 2.3, i * 0.9), at = i / count })
	end
	return out
end

local function placeBurst(list: { Bit }, t: number)
	local out = 7 * (1 - (1 - t) ^ 3)
	for _, bit in list do
		local turn = bit.spin * (1 + t)
		local cf = CFrame.new(bit.dir * out - V3(0, t * t * 2.2, 0))
		bit.part.CFrame = if bit.part.Size.Z > 1.2 and bit.part.Size.X < 0.3 then CFrame.lookAt(cf.Position, cf.Position + bit.dir) else cf * CFrame.Angles(turn.X, turn.Y, turn.Z)
	end
end

local function partsOf(list: { Bit }): { Instance }
	local out: { Instance } = {}
	for _, bit in list do
		table.insert(out, bit.part)
	end
	return out
end

-- What a tile shows: the thing itself, small
local function sample(item: Kits.Cosmetic): (any, any)
	if item.slot == "Trail" then
		local list = trailBits(item, 9, 9)
		placeTrail(list, 0.6)
		return partsOf(list), { yaw = 62, tilt = 28, margin = 1.1 }
	elseif item.slot == "Burst" then
		local list = burstBits(item, 18)
		placeBurst(list, 0.32)
		return partsOf(list), { yaw = 200, tilt = 14, margin = 1 }
	elseif item.slot == "Propeller" then
		return PlaneModel.split("sprout", { paint = "", decal = "", trail = "", burst = "", propeller = item.id, team = 1 }).propeller, { yaw = 200, tilt = 10, margin = 1.02 }
	elseif item.slot == "Hat" then
		local hat = PlaneModel.hat(item.id)
		if hat then
			return hat, { yaw = 214, tilt = 18, margin = 1.05 }
		end
		return PlaneModel.build(UiKit.myLook(), { paint = "p_classic", team = Paints.Squad } :: any, { detail = false }), { yaw = 214, tilt = 34, margin = 1 }
	elseif item.slot == "Decal" then
		local id = UiKit.myLook()
		return PlaneModel.build(id, { paint = "p_classic", decal = item.id, trail = "", burst = "", propeller = "", team = Paints.Squad }, { front = true }), { yaw = 214, tilt = 42, margin = 1 }
	end
	local id = UiKit.myLook()
	return PlaneModel.build(id, { paint = item.id, decal = "", trail = "", burst = "", propeller = "", team = -1 }, { detail = false }), { yaw = 214, tilt = 34, margin = 1 }
end

-- Preview -------------------------------------------------------------------------------------------------------

function ShopUi.dress(view: UiKit.View, item: Kits.Cosmetic): (number) -> ()
	local id, look = lookWith(item)
	if item.slot == "Burst" then
		local bits = burstBits(item, 34)
		placeBurst(bits, 0.7)
		view.set(partsOf(bits) :: any)
		view.aim(205, 10)
		return function(t: number)
			placeBurst(bits, math.min(t % 2.2 / 1.7, 1))
		end
	end
	local model = PlaneModel.build(id, look, { fine = true, gear = true, show = true })
	if item.slot == "Trail" then
		local bits = trailBits(item, 13, 20)
		placeTrail(bits, 0)
		local all = partsOf(bits)
		table.insert(all, model)
		view.set(all :: any)
		view.aim(48, 24)
		return function(t: number)
			placeTrail(bits, t)
			PlaneModel.spin(model, t * 24, true)
		end
	end
	view.set({ model, UiKit.stand(-1.4) } :: any)
	local prop = item.slot == "Propeller"
	local function step(t: number)
		view.aim(210 + t * Ui.Time.turn, 18)
		PlaneModel.spin(model, t * (if prop then 3 else 24), not prop)
	end
	step(0)
	return step
end

ShopUi.sample = sample

function ShopUi.open(slot: string?)
	ctx.Hangar.open("looks", slot)
end

function ShopUi.init(context: any)
	ctx = context
	UiKit.start(context)
end

return ShopUi
