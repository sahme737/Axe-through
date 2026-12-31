--!strict
-- Pictures instead of words: small real 3D things for the steps of a mission and for the four calls to friends.
--   Icons.model(name)                       "lamp" "key" "fort" "pilot" "boat" "ship" "egg" "bell" "dino" "help" "follow" "nice" "thanks" "plane" "gift"
--   Icons.step(opId, stepId): name          what a step is about
--   Icons.view(name, props, parent, aspect)
--   Icons.plain(model): Model               graphite, off-white and orange, as all icons here
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local MeshKit = require(Shared.MeshKit)
local PlaneModel = require(Shared.PlaneModel)
local Theme = require(Shared.Config.Theme)
local ToyModel = require(Shared.ToyModel)
local Bold = require(script.Parent.Bold)
local Posters = require(script.Parent.Posters)
local UiKit = require(script.Parent.UiKit)

local V3, rgb = Vector3.new, Color3.fromRGB
local Y, Z = Vector3.yAxis, Vector3.zAxis
local ball, block, rod, drum = MeshKit.ball, MeshKit.block, MeshKit.rod, MeshKit.drum
type List = MeshKit.List

local Icons = {}

local PAINT: MeshKit.Finishes = {
	Gold = { color = rgb(255, 200, 50), reflect = 0.12 },
	GoldDown = { color = rgb(232, 146, 20), reflect = 0.1 },
	Red = { color = rgb(236, 48, 52), reflect = 0.06 },
	White = { color = rgb(255, 252, 242), reflect = 0.04 },
	Ink = { color = rgb(40, 32, 56), reflect = 0.04 },
	Teal = { color = rgb(26, 184, 178), reflect = 0.06 },
	Wood = { color = rgb(176, 104, 58), reflect = 0.04 },
	Pink = { color = rgb(255, 98, 150), reflect = 0.06 },
	Green = { color = rgb(72, 206, 96), reflect = 0.06 },
	Light = { color = rgb(255, 244, 170), material = Enum.Material.Neon },
	Beam = { color = rgb(255, 240, 150), material = Enum.Material.Neon, clear = 0.6 },
}

-- Front is -Z, as in Posters
local DRAW: { [string]: (List) -> () } = {}

function DRAW.lamp(l)
	drum(l, "Ink", V3(0, -3.4, 0), Y, 4, 0.8)
	rod(l, "Ink", V3(0, -3.2, 0), V3(0, -0.4, 0), 0.9)
	local dir = V3(0.35, 0.45, -1).Unit
	drum(l, "Red", dir * -0.6, dir, 4, 2.6)
	drum(l, "White", dir * 0.8, dir, 4.5, 0.7)
	drum(l, "Light", dir * 1.1, dir, 3.7, 0.5)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local side = V3(math.cos(a), math.sin(a), 0)
		rod(l, "Light", dir * 1.6 + side * 2.7, dir * 2.2 + side * 3.9, 0.42)
	end
end

function DRAW.key(l)
	for i = 0, 13 do
		local a, b = i / 14 * math.pi * 2, (i + 1) / 14 * math.pi * 2
		rod(l, "Gold", V3(-2.8 + math.cos(a) * 1.7, math.sin(a) * 1.7, 0), V3(-2.8 + math.cos(b) * 1.7, math.sin(b) * 1.7, 0), 1)
	end
	rod(l, "Gold", V3(-1.2, 0, 0), V3(4.6, 0, 0), 1)
	block(l, "Gold", V3(0.9, 1.9, 0.9), CFrame.new(4, -1.1, 0))
	block(l, "GoldDown", V3(0.8, 1.4, 0.9), CFrame.new(2.4, -0.9, 0))
end

function DRAW.egg(l)
	ball(l, "Gold", V3(4.4, 5.8, 4.4), CFrame.new(0, 0.6, 0))
	ball(l, "White", V3(0.9, 1.7, 0.5), CFrame.new(-1, 1.9, -1.6) * CFrame.Angles(0, 0, 0.4))
	drum(l, "Red", V3(0, -2.6, 0), Y, 3.6, 0.8)
	drum(l, "Ink", V3(0, -3.3, 0), Y, 4.6, 0.7)
end

function DRAW.bell(l)
	drum(l, "Red", V3(0, 0, 0), Z, 5.2, 1.2)
	drum(l, "White", V3(0, 0, -0.4), Z, 4, 1)
	drum(l, "Red", V3(0, 0, -0.8), Z, 2.4, 1)
	for _, s in { -1, 1 } do
		for i = 0, 1 do
			local r = 3.4 + i * 0.9
			for k = -1, 0 do
				local a, b = k * 0.42, (k + 1) * 0.42
				rod(l, "Gold", V3(s * math.cos(a) * r, math.sin(a) * r, 0), V3(s * math.cos(b) * r, math.sin(b) * r, 0), 0.5)
			end
		end
	end
end

function DRAW.boat(l)
	for i = 0, 2 do
		block(l, if i == 1 then "White" else "Red", V3(3 + i * 0.7, 1, 6 + i * 0.9), CFrame.new(0, -2 + i, 0))
	end
	block(l, "White", V3(2.4, 1.8, 2.8), CFrame.new(0, 1.2, 0.6))
	drum(l, "Red", V3(0, 2.9, 1), Y, 1.3, 1.8)
	drum(l, "Ink", V3(0, 3.8, 1), Y, 1.4, 0.4)
	drum(l, "Teal", V3(0, 1.3, -0.9), Z, 1, 0.4)
	rod(l, "Ink", V3(0, 0.9, -2), V3(0, 1.4, -3.9), 0.9)
end

function DRAW.help(l) -- a swimming ring
	for i = 0, 15 do
		local a, b = i / 16 * math.pi * 2, (i + 1) / 16 * math.pi * 2
		rod(l, if math.floor(i / 2) % 2 == 0 then "Red" else "White", V3(math.cos(a), math.sin(a), 0) * 2.7, V3(math.cos(b), math.sin(b), 0) * 2.7, 2)
	end
end

function DRAW.follow(l) -- two arrows
	for i, slot in { "Teal", "Gold" } do
		local x = (i - 1.5) * 2.9
		for _, s in { -1, 1 } do
			rod(l, slot, V3(x - 1.3, s * 2.5, 0), V3(x + 1.2, 0, 0), 1.4)
		end
		ball(l, slot, V3(1.4, 1.4, 1.4), CFrame.new(x + 1.2, 0, 0))
	end
end

function DRAW.thanks(l) -- a heart
	for _, s in { -1, 1 } do
		ball(l, "Pink", V3(3.6, 3.6, 2), CFrame.new(s * 1.45, 1, 0))
		ball(l, "Pink", V3(2.8, 5.2, 1.9), CFrame.new(s * 1.1, -0.6, 0) * CFrame.Angles(0, 0, s * -0.7))
	end
	ball(l, "White", V3(0.9, 0.6, 0.4), CFrame.new(-1.8, 1.7, -0.9) * CFrame.Angles(0, 0, 0.6))
end

function DRAW.gift(l)
	block(l, "Red", V3(5, 3.8, 5), CFrame.new(0, -1, 0))
	block(l, "Red", V3(5.5, 1.1, 5.5), CFrame.new(0, 1.2, 0))
	block(l, "Gold", V3(1.1, 4.95, 5.6), CFrame.new(0, -0.55, 0))
	block(l, "Gold", V3(5.6, 4.95, 1.1), CFrame.new(0, -0.55, 0))
	for _, s in { -1, 1 } do
		ball(l, "Gold", V3(2.4, 1.5, 1.2), CFrame.new(s * 1.1, 2.4, 0) * CFrame.Angles(0, 0, s * 0.5))
	end
end

local LOOK: { [string]: any } = {
	fort = { yaw = 205, tilt = 12, margin = 1 },
	pilot = { yaw = 190, tilt = 6, margin = 1 },
	boat = { yaw = 222, tilt = 14, margin = 1 },
	ship = { yaw = 222, tilt = 8, margin = 1 },
	dino = { yaw = 218, tilt = 4, margin = 1 },
	plane = { yaw = 215, tilt = 16, margin = 1 },
	gift = { yaw = 210, tilt = 16, margin = 1.05 },
	lamp = { yaw = 200, tilt = 6, margin = 1 },
	nice = { yaw = 180, tilt = 0, margin = 1 },
}

function Icons.model(name: string): Model
	if name == "fort" then
		return ToyModel.build("base", { team = 2, detail = false } :: any)
	elseif name == "ship" then
		return Posters.ship()
	elseif name == "dino" then
		return Posters.skull()
	elseif name == "nice" then
		return Bold.starModel(true)
	elseif name == "plane" then
		return PlaneModel.build("talon", { paint = "p_classic", decal = "", trail = "", burst = "", propeller = "", team = 1 } :: any, { detail = false })
	elseif name == "pilot" then
		local found: Model? = nil
		for _, piece in ToyModel.split("pilot", { team = 1 } :: any) do
			if piece:GetAttribute("Piece") == "pilot" and not found then
				found = piece
			else
				piece:Destroy()
			end
		end
		return found or ToyModel.build("pilot", { team = 1 } :: any)
	end
	local list = MeshKit.list(name);
	(DRAW[name] or DRAW.gift)(list)
	return MeshKit.build("Icon_" .. name, list.specs, PAINT)
end

local STEP: { [string]: string } = { lights = "lamp", key = "key", fort = "fort", pilots = "pilot", boats = "boat", galleon = "ship", egg = "egg", alarms = "bell", rexy = "dino" }
function Icons.step(stepId: string): string
	return STEP[stepId] or "nice"
end

function Icons.view(name: string, props: { [string]: any }, parent: Instance?, aspect: number?): any
	local look = table.clone(LOOK[name] or { yaw = 200, tilt = 8, margin = 1 })
	look.fov, look.aspect, look.ambient = 20, aspect or look.aspect, Theme.View.icon
	return UiKit.view(props, Icons.plain(Icons.model(name)), look, parent)
end

-- All of one family: from graphite to off-white by how light it was; only what shines keeps a colour, the orange
function Icons.plain(model: Model): Model
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			if part.Material == Enum.Material.Neon then
				part.Color = Bold.go
			else
				local c = part.Color
				local lum = c.R * 0.35 + c.G * 0.5 + c.B * 0.15
				part.Color, part.Material = Bold.nightUp:Lerp(Bold.white, math.clamp(0.15 + lum * 0.95, 0, 1)), Enum.Material.SmoothPlastic
			end
		end
	end
	return model
end

return Icons
