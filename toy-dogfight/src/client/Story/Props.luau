--!strict
-- Things the films share: parachutes, the jam jar, planes and how they come apart, smoke, the Golden Egg.
--   Props.plane(parent, id, look, userId?) -> { place, spin, model }
--   Props.wreck(parent, id, look) -> (cf, velocity, seconds) -> ()      the plane as pieces, falling
--   Props.puffs(parent, count, colors, seed) -> (at, seconds, size) -> ()
--   Props.chute(parent, colors), Props.jar(parent), Props.egg(parent, size): groups, their origin at the harness, the floor, the middle
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Avatars = require(script.Parent.Parent.Avatars)
local PlaneModel = require(ReplicatedStorage.Shared.PlaneModel)
local OpModels = require(script.Parent.Parent.OpModels)
local Paints = require(ReplicatedStorage.Shared.Paints)
local ToyModel = require(ReplicatedStorage.Shared.ToyModel)
local Pen = require(script.Parent.Pen)

local v3, cfn, ang, rad, rgb = Vector3.new, CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local Y, ZERO = Vector3.yAxis, Vector3.zero
local M = Enum.Material
local L = Pen.L

local Props = {}

local LOOK = { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 1 }
Props.OURS, Props.THEIRS = Paints.Squad, Paints.Crumbs -- what the two sides wear in every film
function Props.look(team: number, paint: string?): any
	local look = table.clone(LOOK) :: any
	look.team, look.paint = team, paint or ""
	return look
end

-- Without what nobody sees on a plane that flies by: rivets, spats, the smallest struts. Never what something else hangs on, never what turns
local KEEP = { "Propeller", "Blur", "Body", "Root", "Flame", "Hub", "Seat" }
function Props.thin(model: Model, least: number)
	local holds: { [Instance]: boolean } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") and d.Part0 then
			holds[d.Part0 :: Instance] = true
		end
	end
	for _, d in model:GetChildren() do
		if
			d:IsA("BasePart")
			and (d:GetAttribute("Soft") or not d:IsA("MeshPart"))
			and d ~= model.PrimaryPart
			and not holds[d]
			and d.Size.Magnitude < least
		then
			local keeps = false
			for _, name in KEEP do
				keeps = keeps or string.sub(string.lower(d.Name), 1, #name) == string.lower(name)
			end
			if not keeps then
				d:Destroy()
			end
		end
	end
end

export type Plane = { model: Model, group: Pen.Group, place: (CFrame) -> (), spin: (number) -> () }

function Props.plane(parent: Instance, id: string, look: any, userId: number?, least: number?): Plane -- least: Props.thin
	-- look.rider and nobody: an empty seat, not the peg
	local model = if look.rider and not userId
		then PlaneModel.build(id, look, { show = true })
		else Avatars.build(id, look, userId, { show = true })
	if least then
		Props.thin(model, least)
	end
	-- the lens stands close: a turning propeller is a soft round breath of its colour, thicker where the tips go round, not a disc with an edge
	for i = 1, 2 do
		local disc = model:FindFirstChild("Blur" .. i)
		if disc and disc:IsA("BasePart") then
			for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
				local sheet = Pen.sheet(disc, face, 0.5)
				sheet.Enabled = false
				Pen.soft(sheet, 0.5, 0.5, 1, rgb(170, 166, 170), 0.8, 12, 4)
			end
		end
	end
	local g = Pen.wrap(model, parent)
	Pen.rest(#model:GetChildren())
	local turning = false
	return {
		model = model,
		group = g,
		place = g.place,
		spin = function(t: number)
			if model:GetAttribute("Jet") then
				PlaneModel.animate(model, t, 0.8)
			else
				PlaneModel.spin(model, t * 34, false) -- its own disc stays unseen
				if turning ~= (t ~= 0) then
					turning = t ~= 0
					for _, d in model:GetDescendants() do
						if d:IsA("SurfaceGui") and d.Name == "Sheet" then
							d.Enabled = turning
						end
					end
				end
			end
		end,
	}
end

function Props.wreck(parent: Instance, id: string, look: any): (CFrame, Vector3, number) -> ()
	local pieces: { { g: Pen.Group, own: CFrame, vel: Vector3, turn: Vector3 } } = {}
	local rng = Random.new(3)
	for _, model in PlaneModel.split(id, look) do
		local root = model.PrimaryPart :: BasePart
		local own = root.CFrame
		local out = own.Position
		Props.thin(model, 1.65)
		Pen.rest(#model:GetChildren())
		out = if out.Magnitude > 0.1 then out.Unit else Y
		table.insert(pieces, {
			g = Pen.wrap(model, parent),
			own = own,
			vel = out * rng:NextNumber(9, 17) + v3(rng:NextNumber(-4, 4), rng:NextNumber(6, 18), rng:NextNumber(-4, 4)),
			turn = v3(rng:NextNumber(-7, 7), rng:NextNumber(-7, 7), rng:NextNumber(-7, 7)),
		})
	end
	return function(cf: CFrame, vel: Vector3, s: number)
		for _, p in pieces do
			if s <= 0 or s > 3 then
				p.g.show(false)
				continue
			end
			local start = cf * p.own
			local at = start.Position + (vel * 0.5 + p.vel) * s - v3(0, 30 * s * s, 0)
			p.g.place(cfn(at) * start.Rotation * ang(p.turn.X * s, p.turn.Y * s, p.turn.Z * s))
		end
	end
end

-- A burst of spray or foam. Plain balls: the same on every phone
function Props.puffs(parent: Instance, count: number, colors: { Color3 }, seed: number): (Vector3, number, number) -> ()
	local model = Instance.new("Model")
	model.Name = "Puffs"
	model.Parent = parent
	local p = Pen.new(model, CFrame.identity)
	local rng = Random.new(seed)
	local all: { { part: BasePart, dir: Vector3, size: number, wait: number } } = {}
	for i = 1, count do
		local hot = i <= math.ceil(count / 4)
		all[i] = {
			part = p.ball({ c = colors[(i - 1) % #colors + 1], m = M.SmoothPlastic, t = 1 }, Vector3.one, ZERO),
			dir = rng:NextUnitVector() * v3(1, 0.8, 1) * rng:NextNumber(0.35, 1),
			size = if hot then rng:NextNumber(0.8, 1.2) else rng:NextNumber(0.6, 1.25),
			wait = if hot then 0 else rng:NextNumber(0, 0.12),
		}
		all[i].part.CastShadow = false
	end
	return function(at: Vector3, t: number, size: number)
		for i, one in all do
			local s = t - one.wait
			local hot = i <= math.ceil(count / 4)
			local life = if hot then 0.22 else 1.3
			if s <= 0 or s > life then
				one.part.Transparency = 1
				continue
			end
			local k = s / life
			one.part.Size = Vector3.one
				* math.max(
					size * one.size * (0.25 + 0.75 * (1 - (1 - math.min(k * 2.4, 1)) ^ 3)) * (if hot then 1.1 else 1 - 0.45 * k),
					0.05
				)
			one.part.Transparency = if hot then k * 0.5 else 0.04 + 0.96 * math.clamp((k - 0.35) / 0.65, 0, 1) ^ 1.6
			one.part.CFrame = cfn(at + one.dir * size * (1 - (1 - k) ^ 3) * 1.1 + v3(0, k * k * size * 0.35, 0))
		end
	end
end

function Props.chute(parent: Instance, a: Color3, b: Color3): Pen.Group
	local g, p = Pen.group(parent, "Chute")
	local n = 10
	for i = 0, n - 1 do
		local gore = p.at(ang(0, i / n * math.pi * 2, 0))
		local cloth: Pen.Look = { c = if i % 2 == 0 then a else b }
		gore.ball(cloth, v3(2.46, 0.34, 2.1), cfn(0, 6.9, 0.95) * ang(rad(12), 0, 0))
		gore.ball(cloth, v3(2.64, 0.32, 2.0), cfn(0, 6.25, 2.35) * ang(rad(36), 0, 0))
		gore.ball(cloth, v3(2.76, 0.3, 1.7), cfn(0, 5.15, 3.35) * ang(rad(60), 0, 0))
		if i % 2 == 0 then
			gore.rod(L.ivory, v3(0, 4.5, 3.62), v3(0, 0.3, 0.1), 0.05)
		end
	end
	return g
end

function Props.jar(parent: Instance, near: boolean?): Pen.Group -- near: we look through its glass and never see the lid from above
	local g, p = Pen.group(parent, "Jar")
	local wide, high = 11, 11.5
	p.drum({ c = rgb(206, 230, 228), m = M.Glass, r = 0.16, t = 0.91 }, v3(0, high / 2, 0), Y, wide, high)
	for i = 0, 1 do
		p.drum({ c = rgb(224, 240, 238), m = M.Glass, r = 0.2, t = 0.5 }, v3(0, 0.35 + i * (high - 0.7), 0), Y, wide + 0.4, 0.7)
	end
	for i, d in { { -52, 0.9, 0.62 }, { -40, 0.3, 0.7 }, { 44, 0.5, 0.7 }, { 128, 0.9, 0.62 }, { 140, 0.3, 0.7 }, { 226, 0.5, 0.7 } } do -- the light runs down it: so one sees that it is glass
		p.block(
			{ c = rgb(226, 240, 244), r = 0.2, t = if near then 0.88 else d[3] }, -- near: faces behind it
			v3(if near then d[2] * 0.5 else d[2], high - 2.4 - i % 2, 0.06),
			ang(0, rad(d[1]), 0) * cfn(0, high / 2, wide / 2)
		)
	end
	local lid = p.sculpt("keepsake", "jar")
	if not lid then
		p.drum(L.brass, v3(0, high + 0.7, 0), Y, wide - 0.6, 1.5)
		for i = 0, if near then -1 else 11 do
			p.block(L.brassDark, v3(0.3, 1.3, 0.2), ang(0, i / 12 * math.pi * 2, 0) * cfn(0, high + 0.7, wide / 2 - 0.24))
		end
		-- the gingham and its string
		local red: Pen.Look, white: Pen.Look = { c = rgb(160, 36, 36) }, { c = rgb(232, 222, 204) }
		p.drum(white, v3(0, high + 1.6, 0), Y, wide - 0.2, 0.3)
		for i = 0, 11 do
			p.ball(
				if i % 2 == 0 then red else white,
				v3(2.9, 1.5, 0.9),
				ang(0, i / 12 * math.pi * 2, 0) * cfn(0, high + 1.1, wide / 2 - 0.1) * ang(rad(-22), 0, 0)
			)
		end
		for i = -2, if near then -3 else 2 do
			p.block(red, v3(0.9, 0.06, math.sqrt(27 - i * i * 4) * 2), v3(i * 2, high + 1.77, 0))
			p.block(red, v3(math.sqrt(27 - i * i * 4) * 2, 0.06, 0.9), v3(0, high + 1.79, i * 2))
		end
	end
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.78
		p.rod(L.pine, v3(math.cos(a) * 4.6, high + 1, math.sin(a) * 4.6), v3(math.cos(a) * 1, 60, math.sin(a) * 1), 0.16)
	end
	return g
end

function Props.egg(parent: Instance, size: number): Pen.Group
	local g, p = Pen.group(parent, "GoldenEgg")
	p.ball(L.gold, v3(0.78, 1, 0.78) * size, ZERO)
	for i = -1, 1 do
		local w = 0.78 * math.sqrt(1 - (i * 0.42) ^ 2) * size
		p.drum({ c = rgb(255, 224, 130), m = M.Metal, r = 0.5 }, v3(0, i * 0.21 * size, 0), Y, w * 1.02, 0.04 * size)
	end
	for i = 0, 7 do
		p.ball(
			{ c = rgb(188, 40, 44), m = M.Glass, r = 0.4 },
			Vector3.one * size * 0.09,
			ang(0, i / 8 * math.pi * 2, 0) * cfn(0, 0, 0.385 * size)
		)
	end
	return g
end

-- A plane that will not fly again: its pieces on the floor round `cf`
function Props.heap(parent: Instance, id: string, look: any, cf: CFrame)
	local rng = Random.new(8)
	for _, model in PlaneModel.split(id, look) do
		local own = (model.PrimaryPart :: BasePart).CFrame
		local far = v3(own.Position.X, 0, own.Position.Z)
		Props.thin(model, 1.65)
		Pen.rest(#model:GetChildren())
		local flat = far.Magnitude > 1.2
		local at = far * (if flat then 1.45 else 1) + v3(0, if flat then 0.7 else 2, 0)
		Pen.wrap(model, parent).place(
			cf
				* cfn(at)
				* ang(rad(rng:NextNumber(-16, 16)), rad(rng:NextNumber(-40, 40)), rad(if flat then rng:NextNumber(-24, 24) else 26))
				* own.Rotation
		)
	end
end

-- Light you can see, and move: from a to b, `wide` at each end, `clear` in its middle. Many thin sheets, each a little narrower than the last, so that
-- it has no edge; bent in many places, so that it does not fold where it comes towards the lens
local SHEETS = 12
function Props.beam(parent: Instance, color: Color3, wide: number, grow: number, clear: number): (Vector3, Vector3, number) -> ()
	local mount = Instance.new("Part")
	mount.Name = "Shaft"
	mount.Anchored, mount.CanCollide, mount.CanQuery, mount.CanTouch, mount.CastShadow = true, false, false, false, false
	mount.Size, mount.Transparency = v3(0.2, 0.2, 0.2), 1
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = mount, mount
	local sheets: { Beam } = {}
	local function light(x: number): number -- across it, 0 in the middle, 1 at the rim
		return if x >= 1 then 0 else (1 - x * x) ^ 2
	end
	for i = 1, SHEETS do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = from, to
		beam.FaceCamera, beam.Segments = true, 14
		local k = i / SHEETS * 1.5
		beam.Width0, beam.Width1 = wide * k, grow * k
		beam.Color = ColorSequence.new(color)
		beam.LightEmission, beam.LightInfluence = 1, 0
		local own = (1 - clear) * (light((i - 0.5) / SHEETS) - light((i + 0.5) / SHEETS))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - own),
			NumberSequenceKeypoint.new(0.35, 1 - own * 0.68),
			NumberSequenceKeypoint.new(0.7, 1 - own * 0.26),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = mount
		sheets[i] = beam
	end
	mount.Parent = parent
	return function(a: Vector3, b: Vector3, bright: number)
		mount.CFrame = cfn(a)
		to.CFrame = cfn(b - a)
		for _, beam in sheets do
			beam.Brightness, beam.Enabled = bright, bright > 0
		end
	end
end

-- One of the stars of the missions, moved into this film
function Props.star(parent: Instance, kind: string): OpModels.Rig
	local home = workspace:FindFirstChild("OpModels")
	local before: { Instance } = if home then home:GetChildren() else {}
	local rig = OpModels.build(kind, true)
	home = workspace:FindFirstChild("OpModels")
	for _, m in if home then home:GetChildren() else {} do
		if not table.find(before, m) then
			m.Parent = parent
		end
	end
	return rig
end

function Props.toy(parent: Instance, kind: string, team: number, scale: number, cf: CFrame): Pen.Group
	local g = Pen.wrap(ToyModel.build(kind, { team = team, scale = scale }), parent)
	g.place(cf)
	return g
end
return Props
