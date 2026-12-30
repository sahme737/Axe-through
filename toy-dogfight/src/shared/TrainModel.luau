--!strict
-- The kitchen express: a glossy toy steam engine, two coaches and a flat wagon carrying the firework prize.
-- Forward is -Z. Each car's origin is the centre of the car at RAIL-TOP height (y = 0), so
-- `TrainModel.place(car, TrainPath.at(distance))` sits it on the track.
--
--   local train = TrainModel.build(options?)   -> { engine, coach1, coach2, prize }
--   TrainModel.roll(train, distance)           turns wheels and rods for a distance travelled (studs)
--   TrainModel.setPrize(train, shown)          shows or hides the firework on the wagon
--   TrainModel.setDome(train, shown)           the glass cloche over it: parts Dome, DomeNeck and DomeKnob. Built shown.
--   TrainModel.Offsets[car]                    how far each car's centre rides behind the engine's
-- Attachments: engine "Smoke" (chimney top), "Lamp", "Steam"; prize "Prize" (centre of the firework).
local MeshKit = require(script.Parent.MeshKit)
local PickupModel = require(script.Parent.PickupModel)

type List = MeshKit.List

local TrainModel = {}

export type Train = { engine: Model, coach1: Model, coach2: Model, prize: Model }

TrainModel.Order = { "engine", "coach1", "coach2", "prize" }
TrainModel.Offsets = { engine = 0, coach1 = 13.3, coach2 = 26.7, prize = 38.8 } :: { [string]: number }
TrainModel.Gauge = 3.4 -- between rail centres, as House/Railway lays them

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local v3 = Vector3.new
local ball, block, rod, drum, tri = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum, MeshKit.tri
local rgb = Color3.fromRGB
local SIDES = { -1, 1 }
local HALF = TrainModel.Gauge / 2
local CRANK = 0.5

local FINISHES: MeshKit.Finishes = {
	Green = { color = rgb(22, 116, 76), reflect = 0.13 },
	Cream = { color = rgb(255, 238, 200), reflect = 0.08 },
	Black = { color = rgb(40, 42, 50), reflect = 0.1 },
	Roof = { color = rgb(74, 82, 96), reflect = 0.1 },
	Plum = { color = rgb(112, 44, 74), reflect = 0.1 },
	Window = { color = rgb(255, 214, 128), reflect = 0.18 },
	Lamp = { color = rgb(255, 240, 190), material = Enum.Material.Neon },
	Plank = { color = rgb(190, 130, 76), reflect = 0.05 },
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function detail(list: List, fn: () -> ())
	list.detail = true
	fn()
	list.detail = false
end

-- One axle with two wheels, spinning together. Named Axle<n>; attribute-free, found by MeshKit.spin.
local function axle(list: List, n: number, z: number, size: number, spokes: boolean)
	local body = list.piece
	list.piece = "wheels" -- stays made of parts when the body becomes a mesh, so it can turn
	list.spin, list.axis = "Axle" .. n, X
	-- the axle is one brass drum right through both wheels, so it is also both hubs
	local out = HALF + (if spokes then 0.3 else 0.22)
	rod(list, "Brass", v3(-out, size / 2, z), v3(out, size / 2, z), size * (if spokes then 0.26 else 0.55), "Axle" .. n)
	for _, side in SIDES do
		local x = side * HALF
		if spokes then
			drum(list, "Plum", v3(x, size / 2, z), X, size, 0.4)
			drum(list, "Black", v3(x + side * 0.02, size / 2, z), X, size * 0.76, 0.42)
			for i = 0, 2 do
				block(list, "Plum", v3(0.46, 0.2, size * 0.78), at(x + side * 0.03, size / 2, z) * CFrame.Angles(math.rad(i * 60), 0, 0))
			end
		else
			drum(list, "Black", v3(x, size / 2, z), X, size, 0.36)
		end
	end
	list.spin, list.axis = nil, nil
	list.piece = body
end

local function buffers(list: List, z: number, dir: number, y: number)
	block(list, "Plum", v3(4.3, 0.55, 0.3), at(0, y, z))
	for _, side in SIDES do
		rod(list, "Steel", v3(side * 1.4, y, z), v3(side * 1.4, y, z + dir * 0.55), 0.26)
		drum(list, "Brass", v3(side * 1.4, y, z + dir * 0.6), Z, 0.7, 0.14)
	end
	rod(list, "Steel", v3(0, y - 0.1, z), v3(0, y - 0.1, z + dir * 1.0), 0.24)
end

local function engineSpecs(): List
	local e = MeshKit.list("engine")
	-- wheels and rods
	axle(e, 1, -4.6, 1.5, false)
	axle(e, 2, -1.9, 2.5, true)
	axle(e, 3, 0.95, 2.5, true)
	axle(e, 4, 3.8, 1.7, false)
	for _, side in SIDES do
		local x = side * (HALF + 0.36)
		e.piece = "wheels"
		rod(e, "Steel", v3(x, 1.25 + CRANK, -2.3), v3(x, 1.25 + CRANK, 1.35), 0.26, "Rod")
		rod(e, "Steel", v3(x + side * 0.12, 1.25 + CRANK, -1.9), v3(x + side * 0.12, 1.55, -4.0), 0.2, "Piston")
		e.piece = "engine"
		drum(e, "Green", v3(side * 1.95, 1.75, -4.5), Z, 1.15, 1.7) -- cylinder
		drum(e, "Brass", v3(side * 1.95, 1.75, -5.36), Z, 1.24, 0.16)
		drum(e, "Brass", v3(side * 1.95, 1.75, -3.64), Z, 1.24, 0.16)
	end
	-- frame and running boards
	block(e, "Black", v3(2.5, 0.8, 11), at(0, 1.85, -0.3))
	block(e, "Plum", v3(4.5, 0.26, 11.2), at(0, 2.62, -0.3))
	-- boiler
	drum(e, "Green", v3(0, 4.25, -1.6), Z, 3.3, 6.2)
	drum(e, "Black", v3(0, 4.25, -5.05), Z, 3.5, 1.5)
	drum(e, "Brass", v3(0, 4.25, -4.3), Z, 3.56, 0.2)
	drum(e, "Brass", v3(0, 4.25, -2.3), Z, 3.4, 0.16)
	drum(e, "Brass", v3(0, 4.25, -0.5), Z, 3.4, 0.16)
	ball(e, "Black", v3(3.1, 3.1, 0.9), at(0, 4.25, -5.8))
	drum(e, "Brass", v3(0, 4.25, -6.22), Z, 0.6, 0.2)
	rod(e, "Brass", v3(-0.75, 3.85, -6.24), v3(0.75, 4.65, -6.24), 0.13)
	-- chimney, domes, whistle, lamp
	drum(e, "Black", v3(0, 6.6, -5.05), Y, 1.05, 1.9)
	drum(e, "Black", v3(0, 5.95, -5.05), Y, 1.5, 0.4)
	drum(e, "Copper", v3(0, 7.6, -5.05), Y, 1.7, 0.5)
	drum(e, "Copper", v3(0, 7.3, -5.05), Y, 1.35, 0.4)
	drum(e, "Dark", v3(0, 7.84, -5.05), Y, 1.15, 0.1)
	drum(e, "Brass", v3(0, 6.0, -2.9), Y, 1.4, 0.8)
	ball(e, "Brass", v3(1.4, 1.5, 1.4), at(0, 6.4, -2.9))
	ball(e, "Green", v3(1.2, 1.5, 1.2), at(0, 5.95, -1.1))
	rod(e, "Brass", v3(0.45, 5.6, 0.5), v3(0.45, 6.7, 0.5), 0.2)
	block(e, "Brass", v3(0.8, 0.8, 0.6), at(0, 6.2, -6.0))
	drum(e, "Lamp", v3(0, 6.2, -6.32), Z, 0.6, 0.1)
	detail(e, function() -- handrails
		for _, side in SIDES do
			rod(e, "Brass", v3(side * 1.62, 5.05, -4.2), v3(side * 1.62, 5.05, 1.4), 0.12)
		end
	end)
	-- cab
	block(e, "Green", v3(4.2, 2.5, 3.5), at(0, 3.95, 3.1))
	block(e, "Brass", v3(4.26, 0.14, 3.56), at(0, 5.2, 3.1))
	for _, x in SIDES do
		for _, z in { 1.55, 4.65 } do
			rod(e, "Green", v3(x * 1.9, 5.1, z), v3(x * 1.9, 7.3, z), 0.42)
		end
	end
	block(e, "Green", v3(3.7, 2.0, 0.2), at(0, 6.2, 1.55))
	for _, side in SIDES do
		drum(e, "Window", v3(side * 1.05, 6.35, 1.48), Z, 0.95, 0.2)
		drum(e, "Brass", v3(side * 1.05, 6.35, 1.5), Z, 1.15, 0.16)
		drum(e, "Brass", v3(side * 2.08, 4.0, 3.1), X, 1.5, 0.12) -- number plate
		drum(e, "Plum", v3(side * 2.1, 4.0, 3.1), X, 1.2, 0.14)
		block(e, "Brass", v3(0.12, 0.75, 0.2), at(side * 2.13, 4.0, 3.1)) -- the 1
	end
	block(e, "Roof", v3(4.3, 0.44, 4.7), at(0, 7.35, 3.1))
	for _, side in SIDES do
		rod(e, "Roof", v3(side * 2.15, 7.35, 0.75), v3(side * 2.15, 7.35, 5.45), 0.44)
	end
	ball(e, "Roof", v3(4.1, 1.5, 4.5), at(0, 7.45, 3.1))
	-- the driver: a peg bear in a cap
	ball(e, "Leather", v3(1.2, 1.2, 1.15), at(0.6, 6.0, 3.0))
	drum(e, "Black", v3(0.6, 6.5, 3.0), Y, 1.05, 0.35)
	-- tender coal
	block(e, "Green", v3(4.0, 2.0, 1.3), at(0, 3.7, 5.5))
	ball(e, "Black", v3(3.6, 1.7, 1.2), at(0, 4.7, 5.5))
	-- cowcatcher
	for _, side in SIDES do
		tri(e, "Brass", v3(0, 0.75, -5.9), v3(0, 0.75, -7.3), v3(side * 1.9, 0.75, -5.9), 0.9)
	end
	buffers(e, -6.0, -1, 2.0)
	return e
end

local function coachSpecs(piece: string): List
	local c = MeshKit.list(piece)
	local L = 12.4
	for i, z in { -4.7, -3.0, 3.0, 4.7 } do
		axle(c, i, z, 1.5, false)
	end
	for _, z in { -3.85, 3.85 } do
		block(c, "Black", v3(3.9, 0.5, 2.9), at(0, 1.2, z))
	end
	block(c, "Black", v3(3.6, 0.5, L), at(0, 1.75, 0))
	-- body: green below, cream above, rounded corners
	block(c, "Green", v3(4.4, 2.1, L - 0.8), at(0, 3.0, 0))
	block(c, "Green", v3(3.6, 2.1, L), at(0, 3.0, 0))
	block(c, "Cream", v3(4.3, 2.3, L - 0.8), at(0, 5.1, 0))
	block(c, "Cream", v3(3.5, 2.3, L - 0.1), at(0, 5.1, 0))
	for _, x in SIDES do
		for _, z in SIDES do
			rod(c, "Green", v3(x * 1.8, 1.95, z * (L / 2 - 0.4)), v3(x * 1.8, 4.05, z * (L / 2 - 0.4)), 0.8)
			rod(c, "Cream", v3(x * 1.75, 4.05, z * (L / 2 - 0.4)), v3(x * 1.75, 6.2, z * (L / 2 - 0.4)), 0.78)
		end
	end
	block(c, "Brass", v3(4.5, 0.16, L - 0.7), at(0, 4.08, 0))
	block(c, "Brass", v3(4.46, 0.1, L - 0.7), at(0, 2.35, 0))
	for i = -2, 2 do -- windows go right through, so one part shows on both sides
		block(c, "Plum", v3(4.38, 1.56, 1.7), at(0, 5.2, i * 2.3))
		block(c, "Window", v3(4.44, 1.24, 1.38), at(0, 5.2, i * 2.3))
	end
	for _, side in SIDES do -- crest
		drum(c, "Brass", v3(side * 2.2, 3.2, 0), X, 1.15, 0.16)
		drum(c, "Plum", v3(side * 2.22, 3.2, 0), X, 0.85, 0.18)
	end
	-- roof
	block(c, "Roof", v3(4.2, 0.62, L + 0.3), at(0, 6.5, 0))
	for _, side in SIDES do
		rod(c, "Roof", v3(side * 2.1, 6.5, -L / 2 - 0.15), v3(side * 2.1, 6.5, L / 2 + 0.15), 0.62)
	end
	drum(c, "Roof", v3(0, 6.25, 0), Z, 3.1, L - 0.5) -- raised middle
	block(c, "Brass", v3(4.5, 0.14, L + 0.1), at(0, 6.2, 0))
	detail(c, function()
		for _, z in { -3.4, 3.4 } do
			drum(c, "Brass", v3(0, 7.85, z), Y, 0.7, 0.4)
		end
	end)
	-- end windows and buffers
	for _, z in SIDES do
		block(c, "Plum", v3(1.7, 3.0, 0.2), at(0, 4.5, z * L / 2))
		block(c, "Window", v3(1.0, 1.1, 0.26), at(0, 5.2, z * L / 2))
		drum(c, "Steel", v3(0, 1.7, z * (L / 2 + 0.35)), Z, 0.4, 0.9)
	end
	return c
end

local function wagonSpecs(): List
	local w = MeshKit.list("wagon")
	axle(w, 1, -2.9, 1.5, false)
	axle(w, 2, 2.9, 1.5, false)
	block(w, "Black", v3(3.2, 0.6, 9.6), at(0, 1.45, 0))
	block(w, "Plank", v3(4.6, 0.4, 10), at(0, 1.95, 0))
	for _, side in SIDES do
		block(w, "Green", v3(0.24, 0.8, 10.1), at(side * 2.3, 2.2, 0))
		block(w, "Brass", v3(0.3, 0.14, 10.2), at(side * 2.3, 2.62, 0))
	end
	-- cradle
	for _, z in { -1.3, 1.5 } do
		for _, side in SIDES do
			block(w, "Plum", v3(0.5, 1.4, 0.72), at(side * 0.95, 3.25, z) * CFrame.Angles(0, 0, math.rad(side * -24)))
		end
	end
	-- the cloche: the brass dish stays when the glass goes. Its lower half is sunk in the wagon.
	ball(w, "Brass", v3(4.95, 0.9, 10), at(0, 2.65, 0), "DomeBase")
	ball(w, "Glass", v3(4.6, 6.2, 9.5), at(0, 3.6, 0), "Dome")
	drum(w, "Brass", v3(0, 6.75, 0), Y, 1.0, 0.24, "DomeNeck")
	ball(w, "Brass", v3(0.95, 0.95, 0.95), at(0, 7.2, 0), "DomeKnob")
	buffers(w, 5.0, 1, 1.5)
	return w
end

local function mark(model: Model, name: string, position: Vector3)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = CFrame.new(position)
	a.Parent = model.PrimaryPart
end

export type Options = { detail: boolean? }

function TrainModel.build(options: Options?): Train
	local opt: Options = options or {}
	local function car(name: string, list: List, piece: string): Model
		return MeshKit.build(name, list.specs, FINISHES, { detail = opt.detail, sculpt = { set = "train", piece = piece } })
	end
	local engine = car("engine", engineSpecs(), "engine")
	mark(engine, "Smoke", v3(0, 8.0, -5.05))
	mark(engine, "Lamp", v3(0, 6.45, -6.4))
	mark(engine, "Steam", v3(2.2, 1.7, -5.4))
	local prize = car("prize", wagonSpecs(), "prize")
	mark(prize, "Prize", v3(0, 4.1, 0))
	-- the firework lies in the cradle, tip forward
	local lie = at(0, 3.95, 0.25) * CFrame.Angles(math.rad(-90), 0, 0)
	local wagonRoot = prize.PrimaryPart :: BasePart
	local firework = PickupModel.build("firework", { scale = 1.2 })
	for _, d in firework:GetChildren() do
		if d:IsA("BasePart") then
			d.CFrame = lie * d.CFrame
		end
	end
	local fireRoot = firework.PrimaryPart :: BasePart
	fireRoot.Anchored = false
	local weld = Instance.new("Weld")
	weld.Name = "Cradle"
	weld.Part0 = wagonRoot
	weld.Part1 = fireRoot
	weld.C0 = lie
	weld.Parent = fireRoot
	firework.Name = "Firework"
	firework.Parent = prize
	return {
		engine = engine,
		coach1 = car("coach1", coachSpecs("coach"), "coach"),
		coach2 = car("coach2", coachSpecs("coach"), "coach"),
		prize = prize,
	}
end

TrainModel.place = MeshKit.place

local function show(part: BasePart, shown: boolean)
	local clear = part:GetAttribute("Clear")
	if type(clear) ~= "number" then
		clear = part.Transparency
		part:SetAttribute("Clear", clear)
	end
	part.Transparency = if shown then clear :: number else 1
end

function TrainModel.setPrize(train: Train, shown: boolean)
	local firework = train.prize:FindFirstChild("Firework")
	if not firework then
		return
	end
	for _, d in firework:GetDescendants() do
		if d:IsA("BasePart") and d ~= (firework :: Model).PrimaryPart then
			show(d, shown)
		end
	end
end

function TrainModel.setDome(train: Train, shown: boolean)
	for _, name in { "Dome", "DomeNeck", "DomeKnob" } do
		local part = train.prize:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			show(part, shown)
		end
	end
end

-- Wheel sizes differ, so each axle turns by distance / its own radius. Rods ride round with the drivers.
function TrainModel.roll(train: Train, distance: number)
	for _, name in TrainModel.Order do
		local car: Model = (train :: any)[name]
		local root = car.PrimaryPart
		if root then
			for _, joint in root:GetChildren() do
				if joint:IsA("Motor6D") and joint:GetAttribute("Spin") then
					local p = joint.C0.Position
					joint.C0 = CFrame.new(p) * CFrame.Angles(-distance / p.Y, 0, 0)
				elseif joint:IsA("Weld") and joint.Name == "Rod" then
					local home = joint:GetAttribute("Home")
					if typeof(home) ~= "CFrame" then
						home = joint.C0
						joint:SetAttribute("Home", home)
					end
					local a = -distance / 1.25
					joint.C0 = CFrame.new(0, (math.cos(a) - 1) * CRANK, math.sin(a) * CRANK) * (home :: CFrame)
				end
			end
		end
	end
end

-- For renders: the cars in a row, with the attribute ShowZ.
function TrainModel.show(): { Model }
	local train = TrainModel.build()
	local out: { Model } = {}
	for _, name in TrainModel.Order do
		local car: Model = (train :: any)[name]
		car:SetAttribute("ShowZ", TrainModel.Offsets[name])
		table.insert(out, car)
	end
	return out
end

return TrainModel
