--!strict
-- Furniture as finished meshes with pictures (tools/blender/furniture), instead of the hundreds of parts it is built from.
-- The builders draw everything from parts first, always the same way. Then, where the mesh of a thing is loaded, it takes their place:
-- what planes hit stays where it was, unseen; what shines, burns, moves or shows a picture stays too; the rest goes.
-- Without ids nothing happens and the parts are what one sees. Never both.
--   local from = Sculpt.mark(parent)                         before the parts are drawn (left out: everything in it)
--   Sculpt.over(parent, "seats", "sofa", cf, { from = from }) -> the mesh, or nil
--   Sculpt.make("table", "radio", cf, size?)                 -> a mesh that nobody has put anywhere yet, or nil
--   Sculpt.has("table", "radio")                             is it there?
--   Sculpt.waiting()                                         the first one that is still on its way (Sculpt.wait: HouseBuilder waits a little)
-- cf: where the thing's own origin stands, turned like the builder's group. The names of sets and pieces: Config/Models.
local MeshKit = require(script.Parent.MeshKit)
local Data = require(script.Parent.Config.Models)
local Casts = require(script.Parent.Config.Casts)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sculpt = {}
Sculpt.Sets = { "table", "keepsake", "seats", "living", "library", "cloth", "kitchen", "garden", "store", "halls", "mission" }
Sculpt.CastSets = {} :: { string } -- whole groups as they stand: Config/Casts
for set in Casts.Sets do
	table.insert(Sculpt.CastSets, set)
end

export type Opts = {
	from: number?, -- only parts drawn after this mark
	keep: { string }?, -- names of parts that stay as they are
	whole: boolean?, -- meshes, glass and pictures among its parts go too: the new mesh has them all in it
	size: Vector3?, -- how much larger along its own axes
	color: Color3?, -- only for meshes without pictures
	name: string?,
	shadow: boolean?,
}

local function entry(set: string, piece: string): MeshKit.Entry?
	local entries = MeshKit.meshesFor(set)[piece]
	return if entries then entries[1] else nil
end

function Sculpt.has(set: string, piece: string): boolean
	return entry(set, piece) ~= nil
end

function Sculpt.waiting(): string?
	local home = ReplicatedStorage:FindFirstChild("ToyMeshes")
	if not home or home:GetAttribute("Loading") == 0 then
		return nil
	end
	for key, id in Data.Ids do
		local info = Data.Meshes[key]
		if
			id ~= ""
			and info
			and (table.find(Sculpt.Sets, info.set) or table.find(Sculpt.CastSets, info.set))
			and not home:FindFirstChild(key)
		then
			return key
		end
	end
	return nil
end

function Sculpt.wait(seconds: number)
	local till = os.clock() + seconds
	while Sculpt.waiting() do
		if os.clock() > till then
			warn(`[Sculpt] {Sculpt.waiting()} is late: this map keeps its parts`)
			return
		end
		task.wait(0.1)
	end
end

function Sculpt.make(set: string, piece: string, cf: CFrame, size: Vector3?): MeshPart?
	local one = entry(set, piece)
	if not one then
		return nil
	end
	local k = size or Vector3.one
	local part = one.template:Clone()
	part.Name = piece
	part.Size = one.size * k
	part.CFrame = cf * CFrame.new(one.center * k)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = true, false, false, false, true
	part.Material, part.Reflectance, part.Transparency = Enum.Material.SmoothPlastic, 0, 0
	part.Color = Color3.new(1, 1, 1)
	part.CastShadow = true
	return part
end

function Sculpt.mark(parent: Instance): number
	return #parent:GetChildren()
end

-- Shines, shows a picture, throws sparks: that is no wood to be replaced
local function alive(part: BasePart): boolean
	if part.Material == Enum.Material.Neon or part.Transparency > 0.02 then
		return true
	end
	for _, child in part:GetChildren() do
		if not child:IsA("DataModelMesh") then
			return true
		end
	end
	return false
end

local function hide(part: BasePart)
	if part.CanQuery then
		part.Transparency, part.Reflectance, part.CastShadow = 1, 0, false
		part.Material = Enum.Material.SmoothPlastic
		part.Name = "Solid"
	else
		part:Destroy()
	end
end

-- Takes the parts of a thing away whose mesh stands somewhere else (the case behind the books)
function Sculpt.strip(parent: Instance, from: number, keep: { string }?, whole: boolean?)
	for i, child in parent:GetChildren() do
		if
			i > from
			and child:IsA("BasePart")
			and (whole or not child:GetAttribute("Sculpted"))
			and not (keep and table.find(keep, child.Name))
			and (whole or not alive(child))
		then
			hide(child)
		end
	end
end

function Sculpt.over(parent: Instance, set: string, piece: string, cf: CFrame, opts: Opts?): MeshPart?
	local o: Opts = opts or {}
	local part = Sculpt.make(set, piece, cf, o.size)
	if not part then
		return nil
	end
	Sculpt.strip(parent, o.from or 0, o.keep, o.whole)
	if o.color then
		part.Color = o.color
	end
	part.Name = o.name or piece
	part.CastShadow = o.shadow ~= false
	part:SetAttribute("Sculpted", true) -- one more mesh over the same group leaves this one alone
	part.Parent = parent
	return part
end

-- Casts: whole groups baked as they stand (Config/Casts) ------------------------------------------------------------------------

-- Tools listen here: called with every entry and the parts it takes, before anything is changed
Sculpt.trace = nil :: ((Casts.Cast, { BasePart }) -> ())?

local function small(part: BasePart): boolean
	return not part:IsA("MeshPart")
		and part.Name == "Part"
		and not alive(part)
		and next(part:GetAttributes()) == nil
		and #part:GetTags() == 0
end

-- The parts of one entry: `named` has the map's models by name
local function taken(entry: Casts.Cast, named: { [string]: { Instance } }): ({ BasePart }, Instance?)
	local out: { BasePart }, first: Instance? = {}, nil
	local skip: { string } = entry.skip or {}
	local function look(at: Instance)
		for _, child in at:GetChildren() do
			if child:IsA("BasePart") then
				local p = child.CFrame.Position
				local lo, hi = entry.min, entry.max
				if
					small(child)
					and math.max(child.Size.X, child.Size.Y, child.Size.Z) <= (entry.largest or 40)
					and (not lo or (p.X >= lo.X and p.Y >= lo.Y and p.Z >= lo.Z))
					and (not hi or (p.X < hi.X and p.Y < hi.Y and p.Z < hi.Z))
				then
					table.insert(out, child)
				end
			elseif not table.find(skip, child.Name) and not child:GetAttribute("Smash") then
				look(child)
			end
		end
	end
	for _, path in entry.groups do
		local names = string.split(path, "/")
		for _, group in named[names[#names]] or {} do
			if #names == 1 or (group.Parent and group.Parent.Name == names[1]) then
				first = first or group
				look(group)
			end
		end
	end
	return out, first
end

function Sculpt.cast(house: Instance, map: string)
	local entries = Casts.Maps[map]
	if not entries or #entries == 0 then
		return
	end
	-- the casts were made with the hand-made meshes in place: without those their parts are still there and would go missing
	if not Sculpt.trace then
		for _, set in Sculpt.Sets do
			if set ~= "mission" and not MeshKit.whole(set) then -- (no cast touches those)
				return
			end
		end
	end
	local named: { [string]: { Instance } } = {}
	for _, d in house:GetDescendants() do
		if d:IsA("Model") or d:IsA("Folder") then
			named[d.Name] = named[d.Name] or {}
			table.insert(named[d.Name], d)
		end
	end
	for _, entry in entries do
		local mesh = Sculpt.make(entry.set, entry.piece, CFrame.identity)
		if not mesh and not Sculpt.trace then
			continue
		end
		local parts, group = taken(entry, named)
		if Sculpt.trace then
			Sculpt.trace(entry, parts)
		end
		if not mesh or not group or #parts == 0 then
			continue
		end
		local shadow = false
		for _, part in parts do
			shadow = shadow or part.CastShadow
			local parent = part.Parent
			if parent and parent:IsA("Model") and parent.PrimaryPart == part and not part.CanQuery then
				part.Transparency, part.CastShadow = 1, false -- whoever moves the group holds it by this one
			else
				hide(part)
			end
		end
		mesh.Name, mesh.CastShadow = "Cast", shadow
		mesh:SetAttribute("Sculpted", true)
		if #entry.groups == 1 then
			mesh.Parent = group -- and goes where it goes
		else
			while group.Parent ~= house do
				group = group.Parent :: Instance
			end
			mesh.Parent = group
		end
	end
end

return Sculpt
