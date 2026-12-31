--!strict
-- The toy box: turns lists of simple shapes ("specs") into glossy Models, and swaps in
-- uploaded Blender meshes when Config/Models.luau has their ids.
--
-- Every model is one ANCHORED PrimaryPart with everything else welded to it (Massless, no collision,
-- no query). Move it with `MeshKit.place(model, cf)` (or `model:PivotTo(cf)`): one CFrame write per model.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent.Config.Models)
local MeshOrder = require(script.Parent.Config.MeshOrder)
local Soft = require(script.Parent.Soft)

local MeshKit = {}

export type Shape = "Block" | "Ball" | "Cyl" | "Wedge"
export type Finish = { color: Color3, reflect: number?, clear: number?, material: Enum.Material? }
export type Finishes = { [string]: Finish }
export type Spec = {
	piece: string,
	shape: Shape,
	size: Vector3, -- Cyl: X is the length, Y = Z the diameter
	cf: CFrame, -- in model space
	slot: string, -- colour slot
	name: string?,
	detail: boolean?, -- left out when built with { detail = false }
	bought: boolean?, -- part of something a player paid for: never left out
	keep: boolean?, -- stays when an uploaded mesh replaces the piece (glass, decals)
	spin: string?, -- name of the spinning part this one turns with
	axis: Vector3?, -- the axis a spinning hub turns about; Z when missing
	group: string?, -- free label for the maker of the list
	fine: boolean?, -- looked at from close by (hats, propeller hubs): the roundest shapes of the soft kit
	on: string?, -- for a hub: the hub it rides on (a barrel on its turret); the body when missing
	from: number?, -- damage stages this part is seen in (attributes From and To; see ToyModel.stage)
	to: number?,
	thing: string?, -- what the list was started as: MeshKit.SETS
}
export type List = {
	thing: string,
	specs: { Spec },
	piece: string,
	detail: boolean,
	bought: boolean?,
	keep: boolean,
	spin: string?,
	axis: Vector3?,
	group: string?,
	fine: boolean?,
	on: string?,
	from: number?,
	to: number?,
}

local EPS = 1e-4

-- Lists ---------------------------------------------------------------------------------------------

function MeshKit.list(piece: string): List
	return { thing = piece, specs = {}, piece = piece, detail = false, keep = false, spin = nil, axis = nil, group = nil }
end

local function add(list: List, shape: Shape, slot: string, size: Vector3, cf: CFrame, name: string?): Spec
	local spec: Spec = {
		piece = list.piece,
		shape = shape,
		size = size,
		cf = cf,
		slot = slot,
		name = name,
		detail = list.detail,
		bought = list.bought,
		keep = list.keep,
		spin = list.spin,
		axis = list.axis,
		group = list.group,
		fine = list.fine,
		on = list.on,
		from = list.from,
		to = list.to,
		thing = list.thing,
	}
	table.insert(list.specs, spec)
	return spec
end

-- A right-handed frame whose X axis points along `dir` and whose Y axis is as close to `up` as it gets.
function MeshKit.frame(position: Vector3, dir: Vector3, up: Vector3?): CFrame
	local x = dir.Unit
	local hint = up or Vector3.yAxis
	if math.abs(x:Dot(hint)) > 0.999 then
		hint = Vector3.zAxis
	end
	local z = x:Cross(hint).Unit
	local y = z:Cross(x)
	return CFrame.fromMatrix(position, x, y, z)
end

function MeshKit.block(list: List, slot: string, size: Vector3, cf: CFrame, name: string?): Spec
	return add(list, "Block", slot, size, cf, name)
end

-- An ellipsoid: `size` is the full width, height and length.
function MeshKit.ball(list: List, slot: string, size: Vector3, cf: CFrame, name: string?): Spec
	return add(list, "Ball", slot, size, cf, name)
end

-- A cylinder from a to b.
function MeshKit.rod(list: List, slot: string, a: Vector3, b: Vector3, diameter: number, name: string?): Spec
	local d = b - a
	return add(list, "Cyl", slot, Vector3.new(d.Magnitude, diameter, diameter), MeshKit.frame((a + b) / 2, d), name)
end

-- A disc or drum centred on `at`, its axis along `axis`.
function MeshKit.drum(list: List, slot: string, at: Vector3, axis: Vector3, diameter: number, length: number, name: string?): Spec
	return add(list, "Cyl", slot, Vector3.new(length, diameter, diameter), MeshKit.frame(at, axis), name)
end

-- A right triangle (right angle at c) with thickness, made of one wedge.
function MeshKit.tri(list: List, slot: string, c: Vector3, a: Vector3, b: Vector3, thickness: number, name: string?): Spec?
	local ca, cb = a - c, b - c
	if ca.Magnitude < 0.04 or cb.Magnitude < 0.04 then
		return nil
	end
	local z = -ca.Unit
	local y = (cb - z * cb:Dot(z)).Unit
	local cf = CFrame.fromMatrix((a + b) / 2, y:Cross(z), y, z)
	return add(list, "Wedge", slot, Vector3.new(thickness, cb.Magnitude, ca.Magnitude), cf, name)
end

-- Finishes ------------------------------------------------------------------------------------------

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

MeshKit.Finishes = {
	Brass = { color = rgb(255, 196, 74), reflect = 0.22 },
	Copper = { color = rgb(222, 122, 74), reflect = 0.2 },
	Steel = { color = rgb(196, 204, 214), reflect = 0.22 },
	Dark = { color = rgb(44, 46, 56), reflect = 0.05 },
	Rubber = { color = rgb(38, 38, 44), reflect = 0.02 },
	Cream = { color = rgb(255, 244, 218), reflect = 0.07 },
	White = { color = rgb(250, 250, 250), reflect = 0.07 },
	Glass = { color = rgb(196, 234, 250), reflect = 0.12, clear = 0.7 },
	Skin = { color = rgb(238, 184, 132), reflect = 0.03 },
	Leather = { color = rgb(168, 100, 56), reflect = 0.04 },
	Wood = { color = rgb(206, 148, 88), reflect = 0.08 },
	Blur = { color = rgb(236, 240, 245), clear = 1 },
} :: { [string]: Finish }

function MeshKit.shade(color: Color3, k: number): Color3
	if k > 1 then
		return color:Lerp(Color3.new(1, 1, 1), math.min(k - 1, 1))
	end
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

function MeshKit.finish(color: Color3, reflect: number?): Finish
	return { color = color, reflect = reflect or 0.1 }
end

-- Instances -----------------------------------------------------------------------------------------

local function dress(part: BasePart, finish: Finish)
	part.Color = finish.color
	part.Material = finish.material or Enum.Material.SmoothPlastic
	part.Reflectance = finish.reflect or 0
	part.Transparency = finish.clear or 0
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

-- A mesh with pictures: only the colour shows through them, so shine, glass and materials of a paint do not count.
local function dressSkin(part: BasePart, finish: Finish)
	dress(part, { color = finish.color })
end

-- Which specs stay sharp, though the soft kit is there: flush against a neighbour of the same look (Soft.joints)
local sharp: { [{ Spec }]: { [number]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function sharpOf(specs: { Spec }): { [number]: boolean }
	local known = sharp[specs]
	if known then
		return known
	end
	local boxes: { Soft.Box }, at: { number } = {}, {}
	for i, spec in specs do
		if spec.shape == "Block" then
			-- the slot stands for the look
			local hash = 0
			for k = 1, #spec.slot do
				hash = (hash * 31 + string.byte(spec.slot, k)) % 16777216
			end
			table.insert(boxes, {
				cf = spec.cf,
				size = spec.size,
				color = Color3.fromRGB(hash // 65536, hash // 256 % 256, hash % 256),
				material = Enum.Material.Plastic,
			})
			table.insert(at, i)
		end
	end
	local out: { [number]: boolean } = {}
	for i in Soft.joints(boxes) do
		out[at[i]] = true
	end
	sharp[specs] = out
	return out
end

local function makePart(spec: Spec, finish: Finish, scale: number, soft: boolean): BasePart
	local part: BasePart
	local rounded = if soft then Soft.make(spec.shape, spec.size * scale, if spec.fine then Soft.Film else Soft.Model) else nil
	if rounded then
		part = rounded
		part:SetAttribute("Soft", true) -- a part like any other, not one of the big uploaded pieces
	elseif spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		local s = spec.size
		if spec.shape == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
		elseif spec.shape == "Ball" then
			if math.abs(s.X - s.Y) < EPS and math.abs(s.Y - s.Z) < EPS then
				p.Shape = Enum.PartType.Ball
			else
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = p
			end
		end
		part = p
	end
	if not rounded then
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	local size = spec.size * scale
	part.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	dress(part, finish)
	part.CastShadow = spec.detail ~= true and (finish.clear or 0) < 0.3
	return part
end

export type Sculpt = { set: string, piece: string, tint: string? } -- tint: the one slot whose colour may change; it shows through the pictures
export type Options = {
	detail: boolean?, -- false leaves the small parts out (far away, or low quality)
	scale: number?,
	meshes: string?, -- mesh set name in Config/Models.luau, e.g. "sprout"
	bare: { [string]: boolean }?, -- "piece.Slot" of an uploaded mesh that is left out (wheels of a plane on a stand)
	root: string?, -- name for the PrimaryPart
	parts: { [string]: boolean }?, -- pieces built from parts even when a mesh is uploaded
	recolor: { [string]: string }?, -- "piece.Slot" -> the slot whose finish it takes instead
	sculpt: Sculpt?, -- one uploaded mesh for all that moves together (tools/blender/smooth/auto.py): MeshKit.cluster
}

local function hinge(root: BasePart, part: BasePart, offset: CFrame, class: "Weld" | "Motor6D"): JointInstance
	local joint: JointInstance = if class == "Weld" then Instance.new("Weld") else Instance.new("Motor6D")
	joint.Name = part.Name
	joint.Part0 = root
	joint.Part1 = part
	joint.C0 = offset
	joint.Parent = root
	return joint
end

-- Things without a hand-made model of their own are sculpted as they are drawn: every group of specs that moves together is one
-- mesh with its colours in its pictures. The name of the group a spec belongs to: "body" or the hub it turns with; nil when it stays
-- a part, because it shines, is glass, comes and goes with the damage, or is looked up by name.
function MeshKit.cluster(spec: Spec, finish: Finish?): string?
	if spec.keep or spec.from or spec.to or (spec.name and spec.name ~= spec.spin) then
		return nil
	end
	if finish and ((finish.clear or 0) > 0.02 or finish.material == Enum.Material.Neon or finish.material == Enum.Material.Glass) then
		return nil
	end
	return spec.spin or "body"
end

-- The meshes of one thing by cluster, when its whole set is here: "tank" and "Turret" are the piece "tankTurret" of the set
local function sculptedBy(sculpt: Sculpt?, specs: { Spec }, finishOf: (string) -> Finish): { [string]: Entry }?
	if not sculpt or not MeshKit.whole(sculpt.set) then
		return nil
	end
	local pieces = MeshKit.meshesFor(sculpt.set)
	local out: { [string]: Entry } = {}
	for _, spec in specs do
		local cluster = MeshKit.cluster(spec, finishOf(spec.slot))
		if cluster and not out[cluster] then
			local entries = pieces[sculpt.piece .. (if cluster == "body" then "" else cluster)]
			if entries then -- without one (an axle, a small propeller) it stays parts
				out[cluster] = entries[1]
			end
		end
	end
	return out
end

-- Things whose pieces each have a mesh of their own, because they lean and fall one by one: the forts (tools/blender/furniture/fort.py).
-- What comes with the damage stays parts, and so do the slots named here: a badge is another one for each team.
MeshKit.SETS = {
	base = {
		set = "fort",
		keep = { tin = { "Badge", "Ink" }, flag = { "Badge", "Ink" }, reelL = { "Badge", "Ink" }, reelR = { "Badge", "Ink" } },
	},
} :: { [string]: { set: string, keep: { [string]: { string } } } }

-- A piece built by itself (MeshKit.pieceSpecs) stands with its middle at the origin: how far it was moved
local shifts: { [{ Spec }]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any

-- Builds a Model at the origin. The PrimaryPart is a small invisible block at the model origin.
function MeshKit.build(name: string, specs: { Spec }, finishes: Finishes, options: Options?): Model
	local opt: Options = options or {}
	local scale = opt.scale or 1
	local recolor: { [string]: string } = opt.recolor or {}
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = opt.root or "Body"
	root.Size = Vector3.new(0.4, 0.4, 0.4)
	root.CFrame = CFrame.new()
	dress(root, { color = Color3.new(1, 1, 1), clear = 1 })
	root.CastShadow = false
	root.Anchored = true
	root.Parent = model
	model.PrimaryPart = root

	local function finishOf(slot: string): Finish
		return finishes[slot] or MeshKit.Finishes[slot] or { color = rgb(200, 200, 200) }
	end

	-- pieces that have every uploaded mesh skip their parts
	local meshed: { [string]: boolean } = {}
	local thing = specs[1] and specs[1].thing
	local own = if thing and not opt.meshes then MeshKit.SETS[thing] else nil
	local set = opt.meshes or (if own and MeshKit.whole(own.set) then own.set else nil)
	local shift = shifts[specs] or Vector3.zero
	local there: { [string]: boolean } = {}
	for _, spec in specs do
		there[spec.piece] = true
	end
	if set then
		for piece, entries in MeshKit.meshesFor(set) do
			if (opt.parts and opt.parts[piece]) or (own and not there[piece]) then
				continue
			end
			meshed[piece] = true
			for _, entry in entries do
				if opt.bare and opt.bare[piece .. "." .. entry.slot] then
					continue
				end
				local part = entry.template:Clone()
				part.Name = piece .. "_" .. entry.slot
				part.Size = entry.size * scale
				local slot = recolor[piece .. "." .. entry.slot] or entry.slot
				if entry.skinned then
					dressSkin(part, finishOf(slot))
				else
					dress(part, finishOf(slot))
				end
				part.Anchored = false
				part:SetAttribute("Piece", piece)
				part:SetAttribute("Slot", slot)
				local at = CFrame.new((entry.center - shift) * scale)
				part.CFrame = at
				part.Parent = model
				if entry.spin then
					local pivot = CFrame.new(entry.spin * scale)
					local joint = hinge(root, part, pivot, "Motor6D")
					joint.C1 = at:Inverse() * pivot
					joint:SetAttribute("Spin", entry.axis or Vector3.zAxis)
				else
					hinge(root, part, at, "Weld")
				end
			end
		end
	end

	local shapes = sculptedBy(opt.sculpt, specs, finishOf)
	local function shape(cluster: string, entry: Entry, to: BasePart, from: CFrame)
		local part = entry.template:Clone()
		part.Name = "Sculpted" .. cluster
		part.Size = entry.size * scale
		local slot = recolor[specs[1].piece .. "." .. entry.slot] or entry.slot
		dressSkin(part, finishOf(slot))
		part.Anchored = false
		part:SetAttribute("Slot", slot)
		part.CFrame = CFrame.new(entry.center * scale)
		part.Parent = model
		hinge(to, part, from:Inverse() * part.CFrame, "Weld")
	end
	local still = if shapes then shapes.body else nil
	if still then
		shape("body", still, root, CFrame.identity)
	end

	local function stays(spec: Spec): boolean
		local slots = if own then own.keep[spec.piece] else nil
		return own ~= nil and (spec.from ~= nil or spec.to ~= nil or (slots ~= nil and table.find(slots, spec.slot) ~= nil))
	end
	local count: { [string]: number } = {}
	local hubs: { [string]: { part: BasePart, cf: CFrame } } = {}
	local sharpOnes = if opt.detail == false then nil else sharpOf(specs)
	for i, spec in specs do
		-- grouped details (paint patterns, round wing edges) and what a player bought carry the look, so they stay on low quality
		if
			(spec.detail and not spec.group and not spec.bought and opt.detail == false)
			or (meshed[spec.piece] and not spec.keep and not stays(spec))
		then
			continue
		end
		local cluster = if shapes then MeshKit.cluster(spec, finishOf(spec.slot)) else nil
		if cluster and shapes and shapes[cluster] and not (spec.spin and spec.name == spec.spin) then
			if not recolor[spec.piece .. "." .. spec.slot] or not opt.sculpt or spec.slot == opt.sculpt.tint then
				continue -- in the mesh
			end
			spec = table.clone(spec) -- its colour changes and the pictures cannot: a part just over it
			spec.size += Vector3.new(0.05, 0.05, 0.05)
		end
		local slot = recolor[spec.piece .. "." .. spec.slot] or spec.slot
		local part = makePart(spec, finishOf(slot), scale, sharpOnes ~= nil and not spec.group and not sharpOnes[i])
		local n = (count[spec.piece] or 0) + 1
		count[spec.piece] = n
		part.Name = spec.name or (spec.piece .. n)
		part:SetAttribute("Piece", spec.piece)
		part:SetAttribute("Slot", slot)
		if spec.from or spec.to then
			part:SetAttribute("From", spec.from)
			part:SetAttribute("To", spec.to)
		end
		part.Anchored = false
		local cf = CFrame.new(spec.cf.Position * scale) * spec.cf.Rotation
		part.CFrame = cf
		part.Parent = model
		local hub = if spec.spin then hubs[spec.spin] else nil
		if spec.spin and spec.name == spec.spin then
			-- the hub: turns about its axis through its own centre
			local pivot = CFrame.new(cf.Position)
			local under = if spec.on then hubs[spec.on] else nil
			local joint = hinge(if under then under.part else root, part, if under then under.cf:Inverse() * pivot else pivot, "Motor6D")
			joint.C1 = cf:Inverse() * pivot
			joint:SetAttribute("Spin", spec.axis or Vector3.zAxis)
			hubs[spec.spin] = { part = part, cf = cf }
			if shapes and cluster and shapes[cluster] then -- the hub itself is in the mesh too, unseen it still carries what turns
				part.Transparency, part.CastShadow = 1, false
				shape(cluster, shapes[cluster], part, cf)
			end
		elseif hub then
			hinge(hub.part, part, hub.cf:Inverse() * cf, "Weld")
		else
			hinge(root, part, cf, "Weld")
		end
	end
	return model
end

-- Moves a model built here. Works in the world; in a ViewportFrame put the model under a WorldModel.
function MeshKit.place(model: Model, cf: CFrame)
	local root = model.PrimaryPart
	if root then
		root.CFrame = cf
	end
end

-- Turns every spinning part (propellers, wheels) to `angle` radians.
function MeshKit.spin(model: Model, angle: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	for _, joint in root:GetChildren() do
		local axis = joint:GetAttribute("Spin")
		if typeof(axis) == "Vector3" and joint:IsA("Motor6D") then
			joint.C0 = CFrame.new(joint.C0.Position) * CFrame.fromAxisAngle(axis, angle)
		end
	end
end

-- Uploaded meshes -----------------------------------------------------------------------------------
-- The ids live in assets/ids.json; tools/paste_ids.py writes them into Config/Models and makes the pictures of the meshes, one
-- SurfaceAppearance each, in Shared/Skins (a script cannot set those at run time). The server turns ids into template
-- MeshParts that already wear their pictures; clients clone them. No ids: nothing happens.

export type Entry = { slot: string, template: MeshPart, size: Vector3, center: Vector3, spin: Vector3?, axis: Vector3?, skinned: boolean }
local FOLDER = "ToyMeshes"
local folder: Instance? = nil
local keysOf: { [string]: { string } } = {} -- set -> its meshes
for key, info in Data.Meshes do
	keysOf[info.set] = keysOf[info.set] or {}
	table.insert(keysOf[info.set], key)
end

-- The queue: MeshOrder.Parallel calls at a time, what the first map needs first (Config/MeshOrder). One that fails goes back into the
-- queue; nobody waits for it any more, it serves whatever is built after it has come.
type Job = { key: string, set: string, id: string, skin: Instance?, rank: number, tries: number }
local queue: { Job } = {} -- the next one is the last
local open: { [string]: Job } = {} -- all that are neither here nor given up
local fresh: { [string]: string } = {} -- key -> set: no answer yet, not even a bad one
local working = 0

local function sortQueue()
	table.sort(queue, function(a: Job, b: Job): boolean
		if a.rank ~= b.rank then
			return a.rank > b.rank
		elseif a.tries ~= b.tries then
			return a.tries > b.tries -- a second try behind the first ones: somebody waits for those
		end
		return a.key > b.key
	end)
end

local function fetch(id: string): any
	return game:GetService("AssetService"):CreateMeshPartAsync(Content.fromUri(id), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Automatic, -- lighter from 250 studs away, lightest from 500
	})
end

local pump: () -> ()

local function settle(job: Job, part: MeshPart?, why: string)
	local home = folder :: Instance
	open[job.key], fresh[job.key] = nil, nil
	if part then
		part.Name = job.key
		part.Anchored = true
		if job.skin then
			job.skin:Clone().Parent = part
		end
		part.Parent = home
	else
		warn(`[MeshKit] {job.key} failed to load, using parts: {why}`)
		home:SetAttribute("Total", (home:GetAttribute("Total") :: number) - 1)
	end
	home:SetAttribute("Loading", (home:GetAttribute("Loading") :: number) - 1)
end

local function work()
	while #queue > 0 do
		local job = table.remove(queue) :: Job
		job.tries += 1
		local over = false
		task.delay(MeshOrder.Patience, function()
			if not over then -- one that never answers must not keep the others waiting: somebody else takes this place
				over = true
				working -= 1
				settle(job, nil, "no answer")
				pump()
			end
		end)
		local ok, result = pcall(fetch, job.id)
		if over then
			return
		end
		over = true
		fresh[job.key] = nil
		if ok and result then
			settle(job, result :: MeshPart, "")
		elseif job.tries < MeshOrder.Tries then
			task.delay(MeshOrder.Again * job.tries, function()
				table.insert(queue, job)
				sortQueue()
				pump()
			end)
		else
			settle(job, nil, tostring(result))
		end
	end
	working -= 1
end

function pump()
	while working < MeshOrder.Parallel and #queue > 0 do
		working += 1
		task.spawn(work)
	end
end

function MeshKit.loadServer()
	local skins = script.Parent:FindFirstChild("Skins")
	local home = Instance.new("Folder")
	home.Name = FOLDER
	folder = home
	for key, id in Data.Ids do
		local info = Data.Meshes[key]
		local skin = if info and info.skin and skins then skins:FindFirstChild(info.skin) else nil
		-- without its pictures a mesh would be plain grey: it waits, the parts stay
		if id == "" or (info and info.skin and not skin) then
			continue
		end
		local set = if info then info.set else ""
		local job: Job = { key = key, set = set, id = id, skin = skin, rank = MeshOrder.Rank[set] or math.huge, tries = 0 }
		open[key], fresh[key] = job, set
		table.insert(queue, job)
	end
	sortQueue()
	home:SetAttribute("Total", #queue) -- how many a client has to wait for: they may arrive after the news that all are loaded
	home:SetAttribute("Loading", #queue)
	home.Parent = ReplicatedStorage
	pump()
end

-- These sets come next, whatever else is waiting (a mission was picked): ranks below 1 go before all of Config/MeshOrder. Server.
function MeshKit.prefer(sets: { string }, rank: number)
	for _, job in open do
		if table.find(sets, job.set) then
			job.rank = math.min(job.rank, rank)
		end
	end
	sortQueue()
end

-- A mesh of these sets that has not been answered for even once, nil = none: building now is as good as it gets. Server.
function MeshKit.waiting(sets: { string }): string?
	for key, set in fresh do
		if table.find(sets, set) then
			return key
		end
	end
	return nil
end

-- How many meshes of these sets have come, and whether that is all there will be. Server.
function MeshKit.progress(sets: { string }): (number, boolean)
	local home = folder
	local n, final = 0, true
	for _, set in sets do
		for _, key in keysOf[set] or {} do
			if home and home:FindFirstChild(key) then
				n += 1
			elseif open[key] then
				final = false
			end
		end
	end
	return n, final
end

local function find(): Instance?
	folder = folder or ReplicatedStorage:FindFirstChild(FOLDER)
	return folder
end

-- Has every mesh that loaded arrived here, with its pictures?
local function complete(home: Instance): boolean
	local total = home:GetAttribute("Total")
	if home:GetAttribute("Loading") ~= 0 or type(total) ~= "number" or total < 0 or #home:GetChildren() < total then
		return false
	end
	for _, template in home:GetChildren() do
		local info = Data.Meshes[template.Name]
		if info and info.skin and not template:FindFirstChildOfClass("SurfaceAppearance") then
			return false
		end
	end
	return true
end

-- Is all of these sets here, with its pictures? Also when no more will come: what is missing then stays parts.
function MeshKit.ready(sets: { string }): boolean
	local home = find()
	if not home or complete(home) then
		return true
	end
	for _, set in sets do
		for _, key in keysOf[set] or {} do
			if (Data.Ids[key] or "") ~= "" then
				local template = home:FindFirstChild(key)
				if not template or (Data.Meshes[key].skin and not template:FindFirstChildOfClass("SurfaceAppearance")) then
					return false
				end
			end
		end
	end
	return true
end

-- How much of these sets is here, 0..1
function MeshKit.share(sets: { string }): number
	local home = find()
	local all, here = 0, 0
	for _, set in sets do
		for _, key in keysOf[set] or {} do
			if (Data.Ids[key] or "") ~= "" then
				all += 1
				here += if home and home:FindFirstChild(key) then 1 else 0
			end
		end
	end
	return if all == 0 then 1 else here / all
end

-- The meshes of these sets that are here, dressed: what loads for a client itself
function MeshKit.templates(sets: { string }): { MeshPart }
	local home, out = find(), {} :: { MeshPart }
	for _, set in if home then sets else {} do
		for _, key in keysOf[set] or {} do
			local template = (home :: Instance):FindFirstChild(key)
			if
				template
				and template:IsA("MeshPart")
				and (not Data.Meshes[key].skin or template:FindFirstChildOfClass("SurfaceAppearance"))
			then
				table.insert(out, template)
			end
		end
	end
	return out
end

-- Has this device fetch the shapes of these sets now (their pictures: client/Fetch), so that what is swapped to them is not unseen for a moment. Yields.
function MeshKit.preload(sets: { string })
	local home, list = find(), {}
	for _, set in if home then sets else {} do
		for _, key in keysOf[set] or {} do
			table.insert(list, (home :: Instance):FindFirstChild(key))
		end
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
end

-- fn() once, when the last mesh has arrived, or the last of `sets`. Never when they are all there already, or when there are none.
function MeshKit.onReady(fn: () -> (), sets: { string }?)
	local home = find()
	local function arrived(): boolean
		return if sets then MeshKit.ready(sets) else complete(home :: Instance)
	end
	if not home or arrived() then
		return
	end
	local links: { RBXScriptConnection } = {}
	local function look()
		if #links > 0 and arrived() then
			for _, link in links do
				link:Disconnect()
			end
			table.clear(links)
			fn()
		end
	end
	links = { home.AttributeChanged:Connect(look), home.DescendantAdded:Connect(look) }
end

local cached: { [string]: { [string]: { Entry } } } = {}

-- The pieces of a set whose every mesh is loaded, with its pictures if it has some.
function MeshKit.meshesFor(set: string): { [string]: { Entry } }
	if cached[set] then
		return cached[set]
	end
	local home = find()
	local out: { [string]: { Entry } } = {}
	if not home then
		return out
	end
	local all = complete(home) -- read before looking: what comes later is seen next time
	local broken: { [string]: boolean } = {}
	for _, key in keysOf[set] or {} do
		local info = Data.Meshes[key]
		local template = home:FindFirstChild(key)
		local skinned = template ~= nil and template:FindFirstChildOfClass("SurfaceAppearance") ~= nil
		if template and template:IsA("MeshPart") and (skinned or not info.skin) then
			out[info.piece] = out[info.piece] or {}
			table.insert(out[info.piece], {
				slot = info.slot,
				template = template,
				size = info.size,
				center = info.center,
				spin = info.spin,
				axis = info.axis,
				skinned = skinned,
			})
		else
			broken[info.piece] = true
		end
	end
	for piece in broken do
		out[piece] = nil
	end
	if all or (next(broken) == nil and next(out) ~= nil) then
		cached[set] = out
	end
	return out
end

function MeshKit.known(set: string): boolean
	return keysOf[set] ~= nil
end

-- Is there such a set, and is all of it here? For things that would look odd half and half, like a jet.
function MeshKit.whole(set: string): boolean
	local keys = keysOf[set]
	if not keys then
		return false
	end
	local pieces = MeshKit.meshesFor(set)
	for _, key in keys do
		if not pieces[Data.Meshes[key].piece] then
			return false
		end
	end
	return true
end

-- The two corners of the upright box round one spec.
function MeshKit.box(spec: Spec): (Vector3, Vector3)
	local h, cf = spec.size / 2, spec.cf
	local r, u, b = cf.XVector, cf.YVector, cf.ZVector
	local function reach(x: number, y: number, z: number): number
		if spec.shape == "Ball" then
			return math.sqrt((x * h.X) ^ 2 + (y * h.Y) ^ 2 + (z * h.Z) ^ 2)
		elseif spec.shape == "Cyl" then
			return math.abs(x * h.X) + h.Y * math.sqrt(math.max(1 - x * x, 0))
		end
		return math.abs(x * h.X) + math.abs(y * h.Y) + math.abs(z * h.Z)
	end
	local e = Vector3.new(reach(r.X, u.X, b.X), reach(r.Y, u.Y, b.Y), reach(r.Z, u.Z, b.Z))
	return cf.Position - e, cf.Position + e
end

-- The specs of one piece moved so its bounding box is centred on the origin; also returns that centre and the box size.
function MeshKit.pieceSpecs(specs: { Spec }, piece: string): ({ Spec }, Vector3, Vector3)
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	local mine: { Spec } = {}
	for _, spec in specs do
		if spec.piece == piece and spec.slot ~= "Blur" then
			local a, b = MeshKit.box(spec)
			lo = lo:Min(a) :: Vector3
			hi = hi:Max(b) :: Vector3
			table.insert(mine, spec)
		end
	end
	local center = (lo + hi) / 2
	local out: { Spec } = {}
	for _, spec in mine do
		local copy = table.clone(spec)
		copy.cf = CFrame.new(-center) * spec.cf
		table.insert(out, copy)
	end
	shifts[out] = center
	return out, center, hi - lo
end

return MeshKit
