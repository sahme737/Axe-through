--!strict
-- Light without an edge: shafts of light in the air, and the round glow about a lamp. One beam or one see-through disc has a hard rim.
--
--   SoftLight.beam(parent, from, to, options): { Beam }     several sheets in each other, each a little wider and fainter: only the middle is bright
--   SoftLight.halo(part, color, wide, most): Beam            a round glow about a lamp, `wide` studs across: one picture that faces the lens (part: unseen, its X level)
-- Each sheet is a big see-through layer that is filled again: never more than 8 over each other (lune run tools/harness/weigh.luau layers).
export type Shaft = {
	name: string,
	color: Color3,
	near: number, -- how wide it is where it begins (as one beam would be) and where it ends
	far: number,
	most: number, -- 0..1: how thick it is in the middle where it begins
	last: number?, -- the share of that left at the end; nothing if left out
	sheets: number?,
	glow: number?, -- LightEmission
}
local Fx = require(game:GetService("ReplicatedStorage").Shared.Config.Effects)
local SoftLight = {}

local function across(x: number): number -- 1 in the middle, 0 at the rim
	return if x >= 1 then 0 else (1 - x * x) ^ 2
end

function SoftLight.beam(parent: Instance, from: Attachment, to: Attachment, o: Shaft): { Beam }
	local n, last = o.sheets or 4, o.last or 0
	local sheets: { Beam } = {}
	for i = 1, n do
		local beam = Instance.new("Beam")
		beam.Name = o.name
		beam:SetAttribute("Sheet", i / n) -- the inner ones are what weaker devices draw: client/Lighten
		beam.Attachment0, beam.Attachment1 = from, to
		beam.FaceCamera, beam.Segments = true, 12 -- in one piece a widening beam folds along its diagonal
		local k = i / n * 1.3 -- wider than asked, as the outer part is hardly there
		beam.Width0, beam.Width1 = o.near * k, o.far * k
		beam.Color = ColorSequence.new(o.color)
		beam.LightEmission, beam.LightInfluence = o.glow or 1, 0
		local own = o.most * (across((i - 0.5) / n) - across((i + 0.5) / n))
		local function key(at: number, share: number): NumberSequenceKeypoint
			return NumberSequenceKeypoint.new(at, 1 - own * (last + (1 - last) * share))
		end
		beam.Transparency = NumberSequence.new({ key(0, 1), key(0.35, 0.68), key(0.7, 0.26), key(1, 0) })
		beam.Parent = parent
		sheets[i] = beam
	end
	return sheets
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
	beam.FaceCamera, beam.Segments = true, 1
	beam.Texture = Fx.Textures.puff -- soft to its rim: one layer instead of many discs
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
	beam.Color = ColorSequence.new(color)
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Transparency = NumberSequence.new(1 - most)
	beam.Parent = part
	return beam
end

return SoftLight
