--!strict
-- Light without an edge: shafts of light in the air, and the round glow about a lamp. Each is one Beam that faces the lens and wears one soft picture
-- (tools/blender/shaft.py; Theme.Picture.shaft, and Roblox's own soft smoke until that has an id): its sides and both ends run out to nothing.
--
--   SoftLight.beam(parent, from, to, options): { Beam }     a shaft from one attachment to the other; a list of one
--   SoftLight.land(from, to, options, floor): (Vector3, number)   where a shaft from `from` towards `to` has to end, and how wide it is there, so that nothing
--                                                            you can see of it is below `floor`. Water, glass and floors cut a beam in a hard line
--   SoftLight.halo(part, color, wide, most): Beam            a round glow about a lamp, `wide` studs across (part: unseen, its X level)
--   SoftLight.fade(beam, eye, far?): (number, number)        every frame, on the client: fainter while the lens flies through it, where the picture
--                                                            would be seen from its edge, and with the distance, gone at `far`. -> how bright, 0..1, and how
--                                                            much of that the distance alone leaves
-- One see-through layer each: a phone fills the picture once for it (lune run tools/harness/weigh.luau layers).
export type Shaft = {
	name: string, -- "Shaft", "SunShaft", "MoonShaft": client/Lighten fades these and puts them out on Low
	color: Color3,
	near: number, -- how wide it looks where it begins and where it ends
	far: number,
	most: number, -- 0..1: how thick it is in the middle, where it is brightest
	last: number?, -- the share of that left towards the end; a third if left out
	glow: number?, -- LightEmission
}
local Shared = game:GetService("ReplicatedStorage").Shared
local Fx = require(Shared.Config.Effects)
local Theme = require(Shared.Config.Theme)
local SoftLight = {}

local WIDER = 1.45 -- the picture is hardly there in its outer third

-- How bright it is at `k` of its way (0..1) and `side` of its half width (0..1): the picture and the fade along it together
local function along(o: Shaft): { { number } }
	return { { 0, 0 }, { 0.08, o.most }, { 0.4, o.most }, { 0.92, o.most * (o.last or 0.33) }, { 1, 0 } } -- the picture ends softly too; this holds if somebody gives it another one
end
function SoftLight.bright(o: Shaft, k: number, side: number): number
	local much, was = 0, nil :: { number }?
	for _, p in along(o) do
		if was and k >= was[1] and k <= p[1] then
			much = was[2] + (p[2] - was[2]) * (k - was[1]) / (p[1] - was[1])
		end
		was = p
	end
	local t = k * 2 - 1
	return much * math.max(1 - t * t, 0) ^ 2 * math.max(1 - side * side, 0) ^ 2
end

local FAINT = 0.004 -- one of the 256 steps of a screen
function SoftLight.land(from: Vector3, to: Vector3, o: Shaft, floor: number): (Vector3, number)
	local line = to - from
	local dip = math.sqrt(math.max(1 - line.Unit.Y ^ 2, 0)) * WIDER / 2 -- it turns to the lens: its side may point down
	for share = 1, 0.1, -0.02 do
		local far = o.near + (o.far - o.near) * share
		local clear = true
		for i = 1, 24 do
			local k = i / 24
			local side = 1
			while side > 0 and SoftLight.bright(o, k, side) < FAINT do
				side -= 0.05
			end
			if side > 0 and from.Y + line.Y * share * k - dip * side * (o.near + (far - o.near) * k) < floor then
				clear = false
				break
			end
		end
		if clear then
			return from + line * share, far
		end
	end
	return from + line * 0.1, o.near
end

local function key(at: number, much: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(at, 1 - much)
end

local function dress(beam: Beam, color: Color3, glow: number)
	beam.FaceCamera = true
	beam.Texture = if Theme.Picture.shaft ~= "" then Theme.Picture.shaft else Fx.Textures.puff
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0 -- once over the whole of it; if it ran, its dark ends would run along
	beam.Color = ColorSequence.new(color)
	beam.LightEmission, beam.LightInfluence = glow, 0
end

function SoftLight.beam(parent: Instance, from: Attachment, to: Attachment, o: Shaft): { Beam }
	local beam = Instance.new("Beam")
	beam.Name = o.name
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Segments = 12 -- in one piece a widening beam folds along its diagonal
	beam.Width0, beam.Width1 = o.near * WIDER, o.far * WIDER
	dress(beam, o.color, o.glow or 1)
	local keys: { NumberSequenceKeypoint } = {}
	for i, p in along(o) do
		keys[i] = key(p[1], p[2])
	end
	beam.Transparency = NumberSequence.new(keys)
	beam.Parent = parent
	return { beam }
end

function SoftLight.halo(part: BasePart, color: Color3, wide: number, most: number): Beam
	local ends: { Attachment } = {}
	for i, side in { -1, 1 } do
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.new(side * wide / 2, 0, 0)
		at.Parent = part
		ends[i] = at
	end
	local beam = Instance.new("Beam")
	beam.Name = "Halo"
	beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
	beam.Width0, beam.Width1 = wide, wide
	beam.Segments = 1
	dress(beam, color, 1)
	beam.Transparency = NumberSequence.new(1 - most)
	beam.Parent = part
	return beam
end

local function ease(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end

local function place(at: Attachment): Vector3
	return ((at.Parent :: BasePart).CFrame * at.CFrame).Position
end

function SoftLight.fade(beam: Beam, eye: Vector3, far: number?): (number, number)
	local from, to = beam.Attachment0, beam.Attachment1
	if not from or not to or not from.Parent or not to.Parent then
		return 0, 0
	end
	local a, b = place(from), place(to)
	local line = b - a
	local k = math.clamp((eye - a):Dot(line) / math.max(line:Dot(line), 0.01), 0, 1)
	local off = (a + line * k - eye).Magnitude
	local near = if far then 1 - ease((off / far - 0.4) / 0.6) else 1
	local bright = near * ease(off / (beam.Width0 + (beam.Width1 - beam.Width0) * k) * 1.6)
	if math.abs(beam.Brightness - bright) > 0.004 or (bright == 0) ~= (beam.Brightness == 0) then
		beam.Brightness = bright
	end
	return bright, near
end

return SoftLight
