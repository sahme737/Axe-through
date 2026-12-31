--!strict
-- The picture on the living room television: a cat in a bathtub sails after a paper plane over scrolling hills. Flat shapes, all Frames.
--   Cartoon.new(gui: SurfaceGui): Cartoon      fills it; `gui` is the builder's, named "Picture", empty
--   cartoon.step(dt)                           12 pictures a second, whatever the frame rate
--   cartoon.still()                            one picture and no more, for Low
--   cartoon.hide()                             under the tub for three seconds: a fort has lost a stage
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local C = require(ReplicatedStorage.Shared.Config.Moments).Cartoon

export type Cartoon = { step: (number) -> (), still: () -> (), hide: () -> (), root: Frame }

local TAU = math.pi * 2
local Cartoon = {}

type Shape = {
	x: number, -- middle, share of the parent
	y: number,
	w: number,
	h: number,
	c: Color3,
	round: number?, -- share of the short side
	turn: number?,
	z: number,
	square: boolean?, -- sizes count in the parent's height, so that a circle stays one on any screen
}

local function shape(parent: Instance, name: string, s: Shape): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(s.x, s.y)
	f.Size = UDim2.fromScale(s.w, s.h)
	f.SizeConstraint = if s.square then Enum.SizeConstraint.RelativeYY else Enum.SizeConstraint.RelativeXY
	f.BackgroundColor3 = s.c
	f.BorderSizePixel = 0
	f.Rotation = s.turn or 0
	f.ZIndex = s.z
	if s.round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(s.round, 0)
		corner.Parent = f
	end
	f.Parent = parent
	return f
end

local function holder(parent: Instance, name: string, x: number, y: number, size: number, z: number): Frame
	local f = shape(parent, name, { x = x, y = y, w = size, h = size, c = C.dark, z = z, square = true })
	f.BackgroundTransparency = 1
	return f
end

function Cartoon.new(gui: SurfaceGui): Cartoon
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local root = shape(gui, "Cartoon", { x = 0.5, y = 0.5, w = 1, h = 1, c = Color3.new(1, 1, 1), z = 1 })
	root.ClipsDescendants = true
	local sky = Instance.new("UIGradient")
	sky.Color = ColorSequence.new(C.sky[1], C.sky[2])
	sky.Rotation = 90
	sky.Parent = root

	local sun = shape(root, "Sun", { x = 0.8, y = 0.3, w = 0.2, h = 0.2, c = C.sun, round = 0.5, z = 1, square = true })
	local hills: { { frame: Frame, start: number, y: number, speed: number } } = {}
	for i, h in
		{
			{ 0, 0.86, 0.75, 1 },
			{ 0.42, 0.9, 0.6, 1 },
			{ 0.85, 0.84, 0.8, 1 },
			{ 0.15, 1.02, 0.7, 2 },
			{ 0.62, 1.06, 0.8, 2 },
			{ 1.1, 1, 0.65, 2 },
		}
	do
		local near = h[4] == 2
		local f = shape(root, "Hill" .. i, {
			x = h[1],
			y = h[2],
			w = h[3],
			h = h[3],
			c = if near then C.near else C.far,
			round = 0.5,
			z = if near then 3 else 2,
			square = true,
		})
		table.insert(hills, { frame = f, start = h[1], y = h[2], speed = if near then 0.09 else 0.035 })
	end
	shape(root, "Ground", { x = 0.5, y = 0.97, w = 1, h = 0.1, c = C.ground, z = 4 })

	-- the cat sits in the tub: head behind the wall of it
	local boat = holder(root, "Boat", 0.34, 0.66, 0.46, 6)
	local cat = holder(boat, "Cat", 0.5, 0.28, 0.5, 1)
	for _, s in { -1, 1 } do
		-- half hidden behind the head, so that only a point shows
		shape(cat, "Ear", { x = 0.5 + s * 0.31, y = 0.24, w = 0.24, h = 0.44, c = C.cat, turn = s * 14, round = 0.12, z = 1 })
		shape(cat, "Tip", { x = 0.5 + s * 0.35, y = 0.05, w = 0.17, h = 0.17, c = C.cat, turn = s * 14 + 45, z = 1 })
	end
	shape(cat, "Head", { x = 0.5, y = 0.5, w = 1, h = 0.72, c = C.cat, round = 0.5, z = 2 })
	shape(cat, "Muzzle", { x = 0.54, y = 0.67, w = 0.42, h = 0.24, c = C.tub, round = 0.5, z = 3 })
	for i = 0, 2 do
		shape(cat, "Stripe", { x = 0.38 + i * 0.12, y = 0.22, w = 0.05, h = 0.14, c = C.stripe, round = 0.5, z = 3 })
	end
	for _, s in { -1, 1 } do
		shape(cat, "Whiskers", { x = 0.54 + s * 0.42, y = 0.66, w = 0.34, h = 0.025, c = C.dark, turn = s * 8, z = 4 })
		shape(cat, "White", { x = 0.5 + s * 0.2, y = 0.43, w = 0.24, h = 0.24, c = C.paper, round = 0.5, z = 3 })
	end
	local eyes: { Frame } = {}
	for i, s in { -1, 1 } do
		eyes[i] = shape(cat, "Eye", { x = 0.5 + s * 0.2, y = 0.45, w = 0.1, h = 0.18, c = C.dark, round = 0.5, z = 4 })
	end
	shape(cat, "Nose", { x = 0.56, y = 0.61, w = 0.12, h = 0.07, c = C.dark, round = 0.5, z = 4 })
	local paw = shape(boat, "Paw", { x = 0.86, y = 0.4, w = 0.13, h = 0.34, c = C.cat, round = 0.5, turn = 30, z = 2 })
	local tub = holder(boat, "Tub", 0.5, 0.72, 1, 3)
	shape(tub, "Bowl", { x = 0.5, y = 0.5, w = 0.86, h = 0.42, c = C.tub, round = 0.45, z = 2 })
	shape(tub, "Rim", { x = 0.5, y = 0.32, w = 1, h = 0.1, c = C.rim, round = 0.5, z = 3 })
	for _, s in { -1, 1 } do
		shape(tub, "Foot", { x = 0.5 + s * 0.28, y = 0.73, w = 0.11, h = 0.11, c = C.feet, round = 0.5, z = 1 })
	end
	local foam: { Frame } = {}
	for i = 1, 3 do
		foam[i] = shape(root, "Foam", { x = 0.2, y = 0.6, w = 0.05, h = 0.05, c = C.foam, round = 0.5, z = 5, square = true })
	end

	local plane = holder(root, "Plane", 0.72, 0.36, 0.2, 7)
	-- a paper dart, nose to the right: two wings and the keel between them
	shape(plane, "Wing", { x = 0.5, y = 0.36, w = 1, h = 0.15, c = C.paper, turn = 17, z = 3 })
	shape(plane, "Fold", { x = 0.56, y = 0.5, w = 0.86, h = 0.17, c = C.fold, turn = 3, z = 1 })
	shape(plane, "Keel", { x = 0.6, y = 0.6, w = 0.76, h = 0.13, c = C.paper, turn = -15, z = 2 })

	local clock, wait, hidden = 0, 0, 0
	local function draw()
		for _, h in hills do
			-- they come in on the right as they leave on the left
			h.frame.Position = UDim2.fromScale((h.start - clock * h.speed + 0.4) % 1.8 - 0.4, h.y)
		end
		sun.Rotation = clock * 6 % 360
		-- the plane teases: near, nearly caught, away again
		local chase = math.sin(clock * 0.9)
		local px, py = 0.7 + chase * 0.13, 0.32 + math.sin(clock * 2.3) * 0.09
		plane.Position = UDim2.fromScale(px, py)
		plane.Rotation = math.cos(clock * 2.3) * 14
		local under = hidden > 0
		local bob = math.sin(clock * 3.1)
		boat.Position = UDim2.fromScale(0.34 + chase * 0.05, 0.66 + bob * 0.012)
		boat.Rotation = if under then math.sin(clock * 40) * 1.5 else bob * 4
		tub.Rotation = if under then 180 else 0
		tub.Position = UDim2.fromScale(0.5, if under then 0.56 else 0.72)
		cat.Visible, paw.Visible = not under, not under
		-- it blinks, and its eyes stay on the plane
		local blink = clock % 3.4 < 0.17
		for i, eye in eyes do
			eye.Size = UDim2.fromScale(if blink then 0.2 else 0.1, if blink then 0.04 else 0.18)
			eye.Position = UDim2.fromScale(0.5 + (if i == 1 then -0.2 else 0.2) + 0.05, 0.45 + (py - 0.36) * 0.4)
		end
		local reach = math.max(0, -chase) -- the plane comes close: grab!
		paw.Position = UDim2.fromScale(0.86, 0.42 - reach * 0.16 - math.abs(math.sin(clock * 9)) * 0.06 * reach)
		for i, f in foam do
			local k = (clock * 0.5 + i / 3) % 1
			f.Position = UDim2.fromScale(0.3 - k * 0.28 + chase * 0.05, 0.56 - k * 0.24 + math.sin(k * TAU + i) * 0.02)
			f.BackgroundTransparency = k
		end
	end
	draw()

	return {
		root = root,
		step = function(dt: number)
			clock += dt
			hidden = math.max(0, hidden - dt)
			wait -= dt
			if wait <= 0 then
				wait = math.max(wait + 1 / C.rate, 0)
				draw()
			end
		end,
		still = function()
			if hidden > 0 then
				hidden = 0
				draw()
			end
		end,
		hide = function()
			hidden = C.hide
		end,
	}
end

return Cartoon
