--!strict
-- The sculpted people (tools/blender/smooth): General Rook, Maddox, Hatch and the young pilot. One mesh for each joint, with pictures,
-- in the space of that joint, so whoever has joints of his own can wear them. Not uploaded, or not all here yet: nil, the parts stay.
--   Figures.parts(who, scale)  -> { { part, piece, joint, cf, own } }?
--                              part: ready to parent, scaled; cf: its place in `joint`, own: in the space of its own piece; both NOT scaled
--   Figures.JOINTS             the joint of each piece where the names differ
local MeshKit = require(script.Parent.MeshKit)

local Figures = {}

export type Piece = { part: BasePart, piece: string, joint: string, cf: CFrame, own: CFrame }

-- piece = { the joint it hangs on, where }. Left out: the joint has the name of the piece
Figures.JOINTS = {
	chest = { "torso", Vector3.zero },
	coat = { "torso", Vector3.new(0, -1.54, 0) },
	key = { "torso", Vector3.new(0, -0.72, 0.5) },
	skull = { "head", Vector3.zero },
	eyes = { "head", Vector3.zero },
} :: { [string]: { any } }

-- One shape for both sides
local TWINS = { legL = "legR", shinL = "shinR" }
local EYE = Color3.fromRGB(255, 150, 36)

function Figures.parts(who: string, scale: number): { Piece }?
	if not MeshKit.whole(who) then
		return nil
	end
	local out: { Piece } = {}
	local function add(entry: MeshKit.Entry, piece: string)
		local part = entry.template:Clone()
		local glows = entry.slot == "Eye"
		part.Name = piece
		part.Size = entry.size * scale
		part.Color = if glows then EYE else Color3.new(1, 1, 1)
		part.Material = if glows then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Reflectance, part.Transparency = 0, 0
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		part.CastShadow = not glows
		part:SetAttribute("Piece", piece)
		local joint = Figures.JOINTS[piece] or { piece, Vector3.zero }
		table.insert(
			out,
			{ part = part, piece = piece, joint = joint[1], cf = CFrame.new(joint[2] + entry.center), own = CFrame.new(entry.center) }
		)
	end
	for piece, entries in MeshKit.meshesFor(who) do
		for _, entry in entries do
			add(entry, piece)
			if TWINS[piece] then
				add(entry, TWINS[piece])
			end
		end
	end
	return out
end

return Figures
