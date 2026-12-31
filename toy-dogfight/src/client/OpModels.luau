--!strict
-- The stars of the missions: the galleon, Rexy, Mother Duck, a pilot in a bubble, the key and the egg. JobProps' sister OpProps moves them.
-- Everything stands round OpRules.Parts: what you see is what the server lets you hit.
--   OpModels.build(kind, detail): Rig                    "galleon" | "rexy" | "motherduck" | "bubble" | "pilot" | "key" | "egg" | "boat" | "chute" | "general" | "gateArmour" | "coreArmour";
--                                                      "pilotSmall", "keySmall", "eggSmall": on the string behind a plane
--   Rig.pose(cf, look)                                   look = Look below, once a frame. `cf`: origin as in the kinds of ToyModel
--   Rig.remove()
-- What they look like: OpArt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GeneralModel = require(Shared.GeneralModel)
local MeshKit = require(Shared.MeshKit)
local OpArt = require(script.Parent.OpArt)
local OpRules = require(Shared.OpRules)
local ToyModel = require(Shared.ToyModel)

export type Look = {
	clock: number,
	along: number?, -- studs walked or sailed
	down: { [string]: number }?, -- part name -> seconds since it broke
	ajar: number?, -- the armour over its weak spot: 0 shut .. 1 open
	sweep: number?, -- the tail: 0 .. 1 it winds up, 1 .. 2 it comes round
	bite: number?, -- 0 shut .. 1 wide open; below 0 = snapping
	stomp: number?, -- 0 .. 1 how high the foot is
	asleep: number?, -- 0 awake .. 1 asleep
	open: number?, -- the hat of Mother Duck
	work: number?, -- 0 .. 1: she is busy
	act: string?, -- General Rook: a pose of GeneralModel, or "leave": he walks, hands behind his back (`along`)
	back: number?, -- he looks back over his shoulder: -1 left .. 1 right
	talk: number?, -- his jaw, 0..1
	shake: number?, -- 0..1
	fade: number?, -- 0 there .. 1 not to be seen
	dt: number?,
	sit: number?, -- 1: on his tail, feet in front of him
	wag: number?, -- 1: the tail of a very good dog
}
export type Rig = { pose: (CFrame, Look) -> (), remove: () -> (), root: () -> BasePart }

local V3, cfn, angles, rgb = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local ball, rod = MeshKit.ball, MeshKit.rod
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local P = OpRules.Parts
type List = MeshKit.List

local OpModels = {}
local folder: Instance? = nil

local function home(): Instance
	local now = folder
	if not now or not now.Parent then
		local new = Instance.new("Folder")
		new.Name = "OpModels"
		new.Parent = workspace
		folder = new
		now = new
	end
	return now :: Instance
end

-- whose pictures the sculpted ones share; `which`: one of several of the same name
local SET: { [string]: string } = { Gall = "tide", Rexy = "rexy", Moth = "motherduck", Gate = "keep", Core = "keep" }
local function make(name: string, detail: boolean, draw: (List) -> (), scale: number?, which: string?): Model
	local l = MeshKit.list(name)
	draw(l)
	local model = MeshKit.build(name, l.specs, OpArt.Paint, { detail = detail, scale = scale, sculpt = { set = SET[string.sub(name, 1, 4)] or "loot", piece = name .. (which or "") } })
	model.Parent = home()
	return model
end

local function rig(models: { Model }, pose: (CFrame, Look) -> ()): Rig
	return {
		pose = pose,
		remove = function()
			for _, m in models do
				m:Destroy()
			end
		end,
		root = function(): BasePart
			return models[1].PrimaryPart :: BasePart
		end,
	}
end

local HIDDEN = cfn(0, 4500, 0)

-- What glows behind the armour, and stops glowing: the parts of slot Weak, and one light
local COLD, WARM = rgb(38, 26, 22), rgb(255, 138, 44)
local function hot(models: { Model }, range: number, color: Color3?, power: number?): (number, number) -> ()
	local warm, bright = color or WARM, power or 3
	local parts: { BasePart } = {}
	for _, m in models do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Slot") == "Weak" then
				table.insert(parts, d)
			end
		end
	end
	local lamp = Instance.new("PointLight")
	lamp.Range, lamp.Shadows, lamp.Color, lamp.Brightness = range, false, warm, 0
	lamp.Parent = models[1].PrimaryPart
	local was = -1
	return function(open, t)
		local now = math.floor(math.clamp(open, 0, 1) * 6 + 0.5) / 6
		if now ~= was then
			was = now
			lamp.Enabled = now > 0
			for _, p in parts do
				p.Material = if now > 0 then Enum.Material.Neon else Enum.Material.Metal
				p.Color = COLD:Lerp(warm, now)
			end
		end
		lamp.Brightness = now * bright * (1 + sin(t * 7) * 0.36)
	end
end
local function eased(open: number?): number
	local u = math.clamp(open or 0, 0, 1)
	return u * u * (3 - 2 * u)
end

-- The Black Tide ----------------------------------------------------------------------------------------------------

local function galleon(detail: boolean): Rig
	local body, pole = make("Galleon", detail, OpArt.hull), make("GalleonMast", detail, OpArt.mast)
	local guns = {
		make("GalleonCannon", detail, OpArt.cannon),
		make("GalleonCannon", detail, OpArt.cannon),
		make("GalleonCannon", detail, OpArt.cannon),
	}
	local faces = { 0, 90, -90 }
	local barrel = { make("GalleonBoiler", detail, OpArt.boiler(-1), nil, "L"), make("GalleonBoiler", detail, OpArt.boiler(1), nil, "R") }
	local lids = { make("GalleonLids", detail, OpArt.lids(-1), nil, "L"), make("GalleonLids", detail, OpArt.lids(1), nil, "R") }
	local coil, embers = make("GalleonCoil", detail, OpArt.boilerHot), make("GalleonEmbers", detail, OpArt.embers)
	local coilGlow, emberGlow = hot({ coil }, 40), hot({ embers, body }, 50)
	return rig({ body, pole, guns[1], guns[2], guns[3], barrel[1], barrel[2], lids[1], lids[2], coil, embers }, function(cf, look)
		local t = look.clock
		local down = look.down or {}
		local at = cf * cfn(0, sin(t * 1.1) * 0.5, 0) * angles(sin(t * 0.9) * 0.03, 0, sin(t * 0.7) * 0.05)
		MeshKit.place(body, at)
		for i, gun in guns do
			local since = down["Cannon" .. i]
			MeshKit.place(gun, if since then HIDDEN else at * cfn(P["Cannon" .. i]) * angles(sin(t * 1.7 + i) * 0.05, rad(faces[i]), 0))
		end
		local since = down.Mast
		local foot = at * cfn(P.Mast.X, 10, P.Mast.Z)
		if since then -- it comes down over the side like a tree, and lies there
			local fall = math.min(since / 1.1, 1) ^ 2.2
			local rest = if since > 1.1 then math.exp(-(since - 1.1) * 5) * sin((since - 1.1) * 16) * 0.08 else 0
			foot *= angles(0, 0, rad(-104) * fall + rest)
		end
		foot = if since and since > 4 then HIDDEN else foot
		MeshKit.place(pole, foot)
		-- first the boiler on the mast is what opens; when the mast is gone, the ports
		local up, ports = if since then 1 else eased(look.ajar), if since then eased(look.ajar) else 0
		MeshKit.place(coil, foot)
		coilGlow(if since then 0 else up, t)
		MeshKit.place(embers, at)
		emberGlow(ports, t)
		for i = 1, 2 do
			local side = i * 2 - 3
			MeshKit.place(barrel[i], foot * cfn(side * 3 * up, 21, 0) * angles(0, 0, side * -0.5 * up) * cfn(0, -21, 0))
			local hinge = V3(OpArt.Hinge.X * side, OpArt.Hinge.Y, 0)
			MeshKit.place(lids[i], at * cfn(hinge) * angles(0, 0, side * rad(118) * ports))
		end
	end)
end

-- Rexy: hips over the origin, he looks at -Z ----------------------------------------------------------------------

local NECK, HEAD = P.Collar, P.Head
local ASIDE = 68 -- degrees

local TAIL = 6
local function tailBone(i: number): (List) -> ()
	return function(l)
		OpArt.tail(l, i)
	end
end


local function rexy(detail: boolean): Rig
	local body, head, mouth = make("Rexy", detail, OpArt.trunk), make("RexyHead", detail, OpArt.head), make("RexyJaw", detail, OpArt.jaw)
	local legs = { make("RexyLeg", detail, OpArt.leg), make("RexyLeg", detail, OpArt.leg) }
	local ring = make("RexyCollar", detail, OpArt.collar)
	local tail: { Model } = {}
	for i = 1, TAIL do
		tail[i] = make("RexyTail", detail, tailBone(i - 1), nil, tostring(i))
	end
	local band = make("RexyCollarHot", detail, OpArt.collarHot)
	local plates = { make("RexyPlates", detail, OpArt.collarPlates(-1), nil, "L"), make("RexyPlates", detail, OpArt.collarPlates(1), nil, "R") }
	local glow = hot({ band }, 26, rgb(228, 84, 24), 1.6) -- deep orange: it stays orange on a phone too
	local all = { body, head, mouth, legs[1], legs[2], ring, band, plates[1], plates[2] }
	for _, m in tail do
		table.insert(all, m)
	end
	return rig(all, function(cf, look)
		local t, sleep = look.clock, look.asleep or 0
		local step = (look.along or 0) / 17 * pi -- one leg, then the other
		local stomp, bite = look.stomp or 0, look.bite or 0
		local bob = math.abs(cos(step)) * 1.2 * (1 - sleep) + sin(t * 1.4) * 0.25
		-- the collar and the head stay where the rules have them; what swings is round them
		local sit = look.sit or 0
		local low = cf * cfn(0, bob * 0.4 * (1 - sit) - 8 * sleep - 20 * sit, 0) -- on the floor under him
		-- sitting he leans back about his hips; the tail lies flat behind
		local at = low * cfn(0, 28, 1) * angles(rad(42) * sit, 0, 0) * cfn(0, -28, -1)
		MeshKit.place(body, at)
		for i, m in legs do
			local side = i * 2 - 3
			local swing = sin(step + (if i == 1 then 0 else pi)) * 0.5 * (1 - sleep)
			local lift = math.max(0, cos(step + (if i == 1 then 0 else pi))) * 2.4 * (1 - sleep)
			if i == 1 and stomp > 0 then
				swing, lift = -0.5 * stomp, 11 * stomp
			end
			MeshKit.place(m, low * cfn(side * (5.2 + 2.4 * sit), 28 + lift, 1) * angles((swing * (1 - sit)) + sleep * 0.7 + rad(76) * sit, rad(-side * 14) * sit, 0))
		end
		-- the Golden Egg stands right in front of him: asleep he lays his head down beside it, and lifts it round as he wakes
		local neck = at * cfn(NECK) * angles(0, rad(ASIDE) * math.clamp((sleep - 0.35) / 0.65, 0, 1), 0)
		local nod = sin(t * 1.4) * 0.03 - rad(38) * sit + sleep * -0.9 + math.max(bite, 0) * 0.12
		local skull = neck * angles(nod, sin(t * 0.8) * 0.06 * (1 - sleep), sin(t * 1.6) * 0.16 * sit)
		MeshKit.place(head, skull)
		MeshKit.place(mouth, skull * cfn(HEAD - NECK + V3(0, -3.3, 4.1)) * angles(-(0.12 + math.max(bite, 0) * 0.7) * (1 - sleep), 0, 0))
		MeshKit.place(ring, neck * angles(rad(32), 0, 0))
		local up, loop = eased(look.ajar), neck * angles(rad(32), 0, 0)
		MeshKit.place(band, loop)
		glow(up, t)
		for i, m in plates do
			MeshKit.place(m, loop * cfn(0, 0, (i * 2 - 3) * 2.6 * up))
		end
		-- the tail: it winds up to one side for a second, then comes round like a whip
		local swish = look.sweep or 0
		local curl = if swish <= 0 then 0 elseif swish <= 1 then -0.2 * math.min(swish * 1.6, 1) elseif swish < 1.34 then -0.2 + 0.46 * (swish - 1) / 0.34 else 0.26 * math.max(0, 1.9 - swish) / 0.56
		local bone = low * cfn(0, 29 - 1.5 * sit, 5)
		for i, m in tail do
			bone *= angles(
				rad(if i < 4 then 5 else -3) * (1 - sit) + (if i == 1 then rad(9) elseif i == 3 then rad(-9) else 0) * sit - sleep * 0.1,
				sin(t * (2.2 + (look.wag or 0) * 7) - i * 0.6 + step) * (0.13 + (look.wag or 0) * 0.12) + curl,
				0
			)
			MeshKit.place(m, bone)
			bone *= cfn(0, 0, 6.4)
		end
	end)
end

-- Mother Duck: she sits at the waterline ------------------------------------------------------------------------------

local function motherduck(detail: boolean): Rig
	local body, hat = make("MotherDuck", detail, OpArt.mother), make("MotherDuckHat", detail, OpArt.crown)
	-- her cap is a hatch for the pilots: shut on its band, it swings up on two hinges, and two struts hold it
	local well = make("DuckHatch", detail, OpArt.hatch)
	local struts: { { Model } } = {}
	for i = 1, 2 do
		struts[i] = { make("DuckStrut", detail, OpArt.strut(0.9)), make("DuckStrut", detail, OpArt.strut(0.6)) }
	end
	return rig({ body, hat, well, struts[1][1], struts[1][2], struts[2][1], struts[2][2] }, function(cf, look)
		local t, work = look.clock, look.work or 0
		-- at work she treads water: a push, a push, and the crown jumps
		local at = cf * cfn(0, sin(t * 0.8) * 0.7 + math.abs(sin(t * 4)) * 1.6 * work, 0) * angles(sin(t * 4) * 0.035 * work, sin(t * 2) * 0.06 * work, sin(t * 0.6) * 0.02 + sin(t * 2) * 0.05 * work)
		MeshKit.place(body, at)
		MeshKit.place(well, at)
		local lid = at * cfn(0, 74.7, 0) * angles(rad(eased(look.open) * 64 + math.max(0, sin(t * 4 - 0.6)) * 9 * work), 0, 0)
		MeshKit.place(hat, lid * cfn(0, 0, -2))
		for i, pair in struts do
			local x = (i * 2 - 3) * 8.6
			local foot, top = (at * cfn(x, 74.9, -17)).Position, (lid * cfn(x, 0.6, -5.4)).Position
			MeshKit.place(pair[1], CFrame.lookAt(foot, top, at.RightVector))
			MeshKit.place(pair[2], CFrame.lookAt(top, foot, at.RightVector))
		end
	end)
end

-- Small things -------------------------------------------------------------------------------------------------------------

local function chute(l: List) -- the origin is where the lines meet
	ball(l, "Red", V3(16, 9, 16), cfn(0, 13, 0))
	ball(l, "White", V3(6.6, 9.3, 16.3), cfn(0, 13, 0))
	ball(l, "White", V3(16.3, 9.3, 6.6), cfn(0, 13, 0))
	for i = 0, 3 do
		local a = i * pi / 2 + pi / 4
		rod(l, "White", V3(0, 0, 0), V3(cos(a) * 7, 11.4, sin(a) * 7), 0.2)
	end
end

local function bubble(l: List)
	ball(l, "Soap", V3(18, 18, 18), cfn())
	ball(l, "Shine", V3(3.4, 4.6, 1.4), cfn(-4.6, 5.2, -5) * angles(0, rad(40), rad(30)))
	ball(l, "Shine", V3(1.6, 1.8, 0.8), cfn(-2, 7.6, -4) * angles(0, rad(26), 0))
end

local function lone(model: Model, move: ((number) -> CFrame)?): Rig
	return rig({ model }, function(cf, look)
		MeshKit.place(model, if move then cf * move(look.clock) else cf)
	end)
end

local function toy(kind: string, scale: number, detail: boolean): Model
	local model = ToyModel.build(kind, { team = 2, scale = scale, detail = detail })
	model.Parent = home()
	return model
end

-- General Rook in person: his soles at the origin. Shared/GeneralModel draws and poses him, here he changes smoothly, walks, and his coat swings
local GENERAL = 2.6
local STRIDE = 6.5 -- studs for two steps
local function general(_: boolean): Rig
	local model = GeneralModel.build({ scale = GENERAL })
	model.Parent = home()
	local joints: { Motor6D } = {}
	local was: { CFrame } = {}
	local rest: { [string]: CFrame } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			table.insert(joints, d)
			table.insert(was, d.C0)
			rest[d.Name] = cfn(d.C0.Position)
		end
	end
	local faded = 0
	local facing: number?, swing = nil, 0 -- where he looked last frame, and how far his coat is behind
	return rig({ model }, function(cf, look)
		local t, act, shake = look.clock, look.act or "stand", look.shake or 0
		local fade = math.floor((look.fade or 0) * 8 + 0.5) / 8
		if fade ~= faded then
			faded = fade
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = fade
				end
			end
		end
		if fade >= 1 then
			return
		end
		local dt = look.dt or 1
		local walks = act == "leave"
		GeneralModel.pose(model, if walks then "stand" else act, t, look.talk)
		local _, yaw = cf:ToOrientation()
		local turned = if facing then (yaw - facing + pi) % (2 * pi) - pi else 0
		facing = yaw
		swing = math.clamp(swing * math.exp(-4.5 * dt) - turned * 0.8, -0.75, 0.75)
		local step = (look.along or 0) / STRIDE * 2 * pi
		local k = 1 - math.exp(-14 * dt)
		for i, joint in joints do
			local name = joint.Name
			local to = joint.C0
			local leg, shin = string.sub(name, 1, 3) == "leg", string.sub(name, 1, 4) == "shin"
			if leg or shin then
				local s = if walks then sin(step + (if string.sub(name, -1) == "L" then 0 else pi)) else 0
				local c = if walks then cos(step + (if string.sub(name, -1) == "L" then 0 else pi)) else 0
				to = rest[name] * angles(if leg then s * 0.42 else -math.max(0, c) * 0.55, 0, 0)
			elseif name == "coat" then -- late on every turn, and the hem lifts with it
				local wave = if walks then sin(step * 2) * 0.03 else 0
				to = rest[name] * angles(-math.abs(swing) * 0.2 + wave, swing, swing * 0.16)
			elseif walks and name == "head" then
				to = rest[name] * angles(rad(-3), -rad(78) * (look.back or 0), 0)
			elseif walks and name == "torso" then
				to = rest[name] * angles(0, -rad(16) * (look.back or 0), 0)
			end
			if name ~= "key" and name ~= "coat" then
				to = was[i]:Lerp(to, k)
			end
			was[i] = to
			joint.C0 = to
		end
		local hop = if walks then math.abs(cos(step)) * 0.12 else 0
		local jolt = V3(sin(t * 71), 0, cos(t * 59)) * 0.22 * shake
		MeshKit.place(model, cf * cfn(jolt + V3(0, GeneralModel.Stand * GENERAL + hop, 0)))
	end)
end

-- Armour in front of things of the map: the gate and the heart of The Keep
local function gateArmour(detail: boolean): Rig
	local back = make("GateFurnace", detail, OpArt.furnace)
	local leaves = { make("GateLeaf", detail, OpArt.leaf(-1), nil, "L"), make("GateLeaf", detail, OpArt.leaf(1), nil, "R") }
	local glow = hot({ back }, 44)
	return rig({ back, leaves[1], leaves[2] }, function(cf, look)
		local up = eased(look.ajar)
		MeshKit.place(back, cf)
		glow(up, look.clock)
		for i, m in leaves do
			local side = i * 2 - 3
			MeshKit.place(m, cf * cfn(side * 6.4 * up, 0, 0.3 * up))
		end
	end)
end
local SHELL = 1.86 -- the heart is 20 wide
local function coreArmour(detail: boolean): Rig
	local shells = { make("CoreShell", detail, OpArt.shell(-1), SHELL, "L"), make("CoreShell", detail, OpArt.shell(1), SHELL, "R") }
	return rig(shells, function(cf, look)
		local up = eased(look.ajar)
		for i, m in shells do
			local side = i * 2 - 3
			MeshKit.place(m, cf * cfn(side * 2 * up, 0, -7 * SHELL) * angles(0, side * rad(56) * up, 0))
		end
	end)
end

local KINDS: { [string]: (boolean) -> Rig } = {
	galleon = galleon,
	rexy = rexy,
	motherduck = motherduck,
	general = general,
	gateArmour = gateArmour,
	coreArmour = coreArmour,
	key = function(detail)
		return lone(make("ShopKey", detail, OpArt.key))
	end,
	keySmall = function(detail)
		return lone(make("ShopKey", detail, OpArt.key, 0.7))
	end,
	egg = function(detail)
		return lone(make("GoldenEgg", detail, OpArt.egg))
	end,
	eggSmall = function(detail)
		return lone(make("GoldenEgg", detail, OpArt.egg, 0.75))
	end,
	chute = function(detail)
		return lone(make("Parachute", detail, chute))
	end,
	pilotSmall = function(detail)
		return lone(toy("pilot", 0.6, detail), function()
			return cfn(-ToyModel.Kinds.pilot.center * 0.6)
		end)
	end,
	pilot = function(detail)
		return lone(toy("pilot", 0.9, detail), function()
			return cfn(-ToyModel.Kinds.pilot.center * 0.9)
		end)
	end,
	boat = function(detail)
		return lone(toy("boat", 1.45, detail), function(t)
			return angles(sin(t * 1.9) * 0.05, 0, cos(t * 1.6) * 0.07)
		end)
	end,
	bubble = function(detail)
		local glass, man = make("SoapBubble", detail, bubble), toy("pilot", 0.85, detail)
		local middle = cfn(-ToyModel.Kinds.pilot.center * 0.85)
		return rig({ glass, man }, function(cf, look)
			local t = look.clock
			MeshKit.place(glass, cf * angles(0, t * 0.25, sin(t * 1.3) * 0.08))
			MeshKit.place(man, cf * cfn(0, sin(t * 1.7) * 0.7, 0) * angles(sin(t * 1.1) * 0.25, t * 0.6, sin(t * 1.4) * 0.3) * middle) -- weightless, and not amused
		end)
	end,
}

function OpModels.has(kind: string): boolean
	return KINDS[kind] ~= nil
end

function OpModels.build(kind: string, detail: boolean): Rig
	return KINDS[kind](detail)
end

return OpModels
