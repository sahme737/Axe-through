--!strict
-- The real players in the cockpits: a small, big-headed copy of each person's own Roblox avatar.
--
--   Avatars.ready(userId): boolean          loaded? Asks for it if nobody has yet
--   Avatars.pending(userId): boolean        asked for, and Roblox has not answered yet. A failure is an answer
--   Avatars.onReady(fn): () -> ()           fn(userId) when one has loaded; returns a function that stops it
--   Avatars.seat(plane, userId): boolean    sits a copy in a plane built with look.rider = true
--   Avatars.build(planeId, look, userId, options?): Model    PlaneModel.build with that person in it, or with the peg
--                                           pilot while they load, for bots, and when Roblox cannot find them
--   Avatars.figure(userId, size): Model?    a copy on its own, anchored PrimaryPart "Root" at the neck
--
-- Only what shows above the cockpit is kept: no legs, trousers, shoes or tails. Nothing here can be hit: planes
-- are judged by the server's own shapes, so a big hat is no bigger target.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local A = require(Shared.Config.Effects).Avatar
local PlaneModel = require(Shared.PlaneModel)
local Types = require(Shared.Types)

local Avatars = {}

type Entry = { state: "loading" | "ready" | "failed", figure: Model?, used: number, again: number, tried: boolean }
local known: { [number]: Entry } = {}
local listeners: { [number]: (number) -> () } = {}
local nextListener = 0
local uses = 0

-- Making one -------------------------------------------------------------------------------------------------

-- The joints we use, parent first. Turn: degrees about the joint's X axis, + swings an arm forward. 3D (layered)
-- jackets stay in their rest shape once the joints are gone, so their wearers keep their arms down in the cockpit.
local JOINTS = {
	{ "UpperTorso", "Head", "Neck", 0 },
	{ "UpperTorso", "LowerTorso", "Waist", 0 }, -- inside the hull; some jackets hang on it
	{ "UpperTorso", "LeftUpperArm", "LeftShoulder", A.shoulder },
	{ "LeftUpperArm", "LeftLowerArm", "LeftElbow", A.elbow },
	{ "LeftLowerArm", "LeftHand", "LeftWrist", 0 },
	{ "UpperTorso", "RightUpperArm", "RightShoulder", A.shoulder },
	{ "RightUpperArm", "RightLowerArm", "RightElbow", A.elbow },
	{ "RightLowerArm", "RightHand", "RightWrist", 0 },
}

local function partOf(model: Instance, name: string): BasePart?
	local part = model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

local function rig(part: BasePart, joint: string): CFrame?
	local mark = part:FindFirstChild(joint .. "RigAttachment")
	return if mark and mark:IsA("Attachment") then mark.CFrame else nil
end

-- Sizes parts about their own centres, with everything inside them
local function scaleParts(parts: { BasePart }, k: number)
	for _, part in parts do
		local parent = part.Parent
		local box = Instance.new("Model")
		part.Parent = box
		box:ScaleTo(k)
		part.Parent = parent
		box:Destroy()
	end
end

-- Which body part an accessory hangs on, the point there, and the same point on the accessory
local function hangsOn(model: Model, handle: BasePart): (BasePart?, CFrame?, CFrame?)
	for _, d in handle:GetChildren() do
		if d:IsA("Attachment") then
			for _, body in model:GetChildren() do
				local mark = if body:IsA("BasePart") then body:FindFirstChild(d.Name) else nil
				if mark and mark:IsA("Attachment") then
					return body :: BasePart, mark.CFrame, d.CFrame
				end
			end
		end
	end
	local weld = handle:FindFirstChild("AccessoryWeld")
	if weld and weld:IsA("JointInstance") then
		local other = if weld.Part0 == handle then weld.Part1 else weld.Part0
		if other then
			if weld.Part0 == handle then
				return other, weld.C1, weld.C0
			end
			return other, weld.C0, weld.C1
		end
	end
	return nil, nil, nil
end

local function scaled(cf: CFrame, k: number): CFrame
	return CFrame.new(cf.Position * k) * cf.Rotation
end

-- Turns a fresh Roblox character into a figure of size 1 whose neck is at the origin. Every part ends up with the
-- attribute "At": its place, still to be scaled. Nil if the body is not one we understand.
local function shape(model: Model): Model?
	local torso, head = partOf(model, "UpperTorso"), partOf(model, "Head")
	if not torso or not head then
		return nil
	end
	local arms = {}
	for _, joint in JOINTS do
		local part = partOf(model, joint[2] :: string)
		if part and part ~= head then
			table.insert(arms, part)
		end
	end
	local handles: { { part: BasePart, on: BasePart, mark: CFrame, own: CFrame, offset: CFrame } } = {}
	local sleeves = false
	for _, d in model:GetDescendants() do
		if d:IsA("Accessory") then
			local handle = partOf(d, "Handle")
			local on, mark, own = nil :: BasePart?, nil :: CFrame?, nil :: CFrame?
			if handle then
				on, mark, own = hangsOn(model, handle)
			end
			if handle and on and mark and own and (on == head or on == torso or table.find(arms, on)) then
				table.insert(handles, { part = handle, on = on, mark = mark, own = own, offset = CFrame.identity })
				sleeves = sleeves or (on ~= head and handle:FindFirstChildWhichIsA("WrapLayer") ~= nil)
			else
				d:Destroy()
			end
		end
	end

	-- big head, small shoulders: every body shape ends up the same size
	local headWant = A.head / math.max(head.Size.Y, head.Size.X / 1.7, 0.1) -- old block heads are twice as wide as they look
	local upper = partOf(model, "LeftUpperArm")
	local wide = torso.Size.X + 2 * (if upper then upper.Size.X else 0)
	local bodyScale = A.shoulders / math.max(wide, 0.1)
	local headScale = math.min(headWant, bodyScale * A.headMost) -- a missing or tiny head must not blow up the hat
	local small: { BasePart }, big: { BasePart } = { torso }, { head }
	for _, arm in arms do
		table.insert(small, arm)
	end
	for _, h in handles do
		local k = if h.on == head then headScale else bodyScale
		local own = k
		if not h.part:FindFirstChildWhichIsA("WrapLayer") then
			-- a towering hat or huge wings shrink until they no longer hide the plane or the aim: never taken off
			local size = h.part.Size * k
			own *= math.min(1, A.largest / math.max(size.X, size.Y, size.Z))
			if h.on == head then
				-- only what rises above the head counts, so long hair keeps its size
				local at, foot = scaled(h.mark, k) * scaled(h.own, k):Inverse(), h.mark.Y * k
				local half = (math.abs(at.RightVector.Y) * size.X + math.abs(at.UpVector.Y) * size.Y + math.abs(at.LookVector.Y) * size.Z) / 2
				local rise, room = at.Y + half - foot, math.max(A.tallest - foot, 0.1)
				if rise > room then
					own = math.min(own, k * room / rise)
				end
			end
		end
		scaleParts({ h.part }, own)
		h.offset = scaled(h.mark, k) * scaled(h.own, own):Inverse()
	end
	scaleParts(big, headScale)
	scaleParts(small, bodyScale)

	local neck = rig(torso, "Neck") or CFrame.new(0, torso.Size.Y / 2, 0)
	local place: { [string]: CFrame } = { UpperTorso = neck:Inverse() }
	for _, joint in JOINTS do
		local from, to = partOf(model, joint[1] :: string), partOf(model, joint[2] :: string)
		local base = place[joint[1] :: string]
		if from and to and base then
			local a, b = rig(from, joint[3] :: string), rig(to, joint[3] :: string)
			if a and b then
				place[to.Name] = base * a * CFrame.Angles(math.rad(if sleeves then 0 else joint[4] :: number), 0, 0) * b:Inverse()
			elseif to == head then
				place[to.Name] = CFrame.new(0, head.Size.Y / 2, 0)
			end
		end
	end
	for name, at in place do
		local part = partOf(model, name)
		if part then
			part:SetAttribute("At", at)
		end
	end
	for _, h in handles do
		h.part:SetAttribute("On", h.on.Name) -- the film's helmet hides what sits on the head (Story/Cast)
		local base = place[h.on.Name]
		local at = if base then base * h.offset else nil
		if at and at.Position.Magnitude <= A.reach then
			h.part:SetAttribute("At", at)
		end
	end

	-- what is left: the placed parts, their clothes, and a Humanoid that only draws them
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("NoCollisionConstraint") or d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Animator") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if d:GetAttribute("At") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless, d.CastShadow = false, false, false, false, true, false
			else
				d:Destroy()
			end
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine = false
		humanoid.RequiresNeck = false
		humanoid.AutomaticScalingEnabled = false
		humanoid.BreakJointsOnDeath = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	model.Name = "Rider"
	model.Archivable = true
	return model
end

local function fetch(userId: number): Model?
	local description = Players:GetHumanoidDescriptionFromUserIdAsync(userId)
	-- everybody on the same frame; their own head, face, hair, clothes and colours stay
	description.BodyTypeScale, description.ProportionScale = 0, 0
	description.HeadScale, description.HeightScale, description.WidthScale, description.DepthScale = 1, 1, 1, 1
	local worn = {}
	for _, item in description:GetAccessories(true) do
		if not table.find(A.leaveOff, item.AccessoryType.Name) then
			table.insert(worn, item)
		end
	end
	description:SetAccessories(worn, true)
	local model = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	local figure = shape(model)
	if not figure then
		model:Destroy()
	end
	return figure
end

-- Asking -------------------------------------------------------------------------------------------------------

-- Forgets whoever was needed longest ago
local function trim()
	local count, oldest = 0, nil :: number?
	for id, entry in known do
		if entry.state ~= "loading" then
			count += 1
			if not oldest or entry.used < known[oldest].used then
				oldest = id
			end
		end
	end
	if count > A.remember and oldest then
		local figure = known[oldest].figure
		if figure then
			figure:Destroy()
		end
		known[oldest] = nil
	end
end

local function load(userId: number)
	local entry: Entry = { state = "loading", figure = nil, used = uses, again = 0, tried = false }
	known[userId] = entry
	task.spawn(function()
		for try = 1, #A.retry + 1 do
			local ok, figure = pcall(fetch, userId)
			if ok and figure then
				entry.figure, entry.state = figure, "ready"
				trim()
				for _, fn in table.clone(listeners) do
					fn(userId)
				end
				return
			elseif ok then
				break -- a body we cannot use will not change
			end
			entry.tried = true
			local wait = A.retry[try]
			if wait then
				task.wait(wait)
			end
		end
		entry.state, entry.again = "failed", os.clock() + A.restart
	end)
end

function Avatars.ready(userId: number?): boolean
	if type(userId) ~= "number" or userId <= 0 then
		return false -- a bot, or a stand-in player in Studio
	end
	uses += 1
	local entry = known[userId]
	if not entry or (entry.state == "failed" and os.clock() >= entry.again) then
		load(userId)
		entry = known[userId]
	end
	entry.used = uses
	return entry.state == "ready"
end

function Avatars.pending(userId: number): boolean
	if userId <= 0 or Avatars.ready(userId) then
		return false
	end
	return known[userId].state == "loading" and not known[userId].tried
end

function Avatars.onReady(fn: (number) -> ()): () -> ()
	nextListener += 1
	local id = nextListener
	listeners[id] = fn
	return function()
		listeners[id] = nil
	end
end

-- Hangs a copy on `root`, neck at `at`
-- `room`: how high the glass is over the neck; a tall or wide hat shrinks until it fits under it
local function hang(root: BasePart, userId: number, at: CFrame, size: number, room: number?): Model?
	local entry = known[userId]
	if not entry or not entry.figure then
		return nil
	end
	local figure = entry.figure:Clone()
	figure:ScaleTo(size)
	for _, part in figure:GetDescendants() do
		if part:IsA("BasePart") then
			local place = part:GetAttribute("At") :: CFrame
			if room and part:GetAttribute("On") == "Head" then
				local own = part.Size / size
				local half = (math.abs(place.RightVector.Y) * own.X + math.abs(place.UpVector.Y) * own.Y + math.abs(place.LookVector.Y) * own.Z) / 2
				local top, foot = place.Position.Y + half, A.head * 0.6 -- it shrinks towards the forehead
				local wide = 0
				for _, axis in { Vector3.xAxis, Vector3.zAxis } do
					local reach = math.abs(place.RightVector:Dot(axis)) * own.X + math.abs(place.UpVector:Dot(axis)) * own.Y + math.abs(place.LookVector:Dot(axis)) * own.Z
					wide = math.max(wide, math.abs(place.Position:Dot(axis)) + reach / 2)
				end
				local k = math.min(1, if top > room then (room - foot) / (top - foot) else 1, A.brim / math.max(wide, 0.01))
				if k < 1 then
					scaleParts({ part }, k)
					local on = Vector3.new(0, foot, 0)
					place = CFrame.new(on + (place.Position - on) * k) * place.Rotation
				end
			end
			local offset = at * CFrame.new(place.Position * size) * place.Rotation
			part.CFrame = root.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Name = "Seat"
			weld.Part0, weld.Part1, weld.C0 = root, part, offset
			weld.Parent = part
		end
	end
	return figure
end

function Avatars.seat(plane: Model, userId: number): boolean
	local body = plane.PrimaryPart
	local mark = body and body:FindFirstChild("Seat")
	local size = plane:GetAttribute("SeatSize")
	if not body or not mark or not mark:IsA("Attachment") or type(size) ~= "number" then
		return false
	end
	local figure = hang(body, userId, mark.CFrame, size, if plane:GetAttribute("SeatClosed") then PlaneModel.HeadRoom else nil)
	if figure then
		figure.Parent = plane
	end
	return figure ~= nil
end

function Avatars.build(planeId: string, look: Types.Look?, userId: number?, options: PlaneModel.BuildOptions?): Model
	local full: any = if look then table.clone(look) else {}
	full.rider = Avatars.ready(userId)
	local plane = PlaneModel.build(planeId, full, options)
	if full.rider and userId then
		Avatars.seat(plane, userId)
	end
	return plane
end

function Avatars.figure(userId: number, size: number): Model?
	if not Avatars.ready(userId) then
		return nil
	end
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = true, false, false, false, false
	local box = Instance.new("Model")
	box.Name = "Figure"
	root.Parent = box
	box.PrimaryPart = root
	local figure = hang(root, userId, CFrame.identity, size)
	if figure then
		figure.Parent = box
	end
	return box
end

return Avatars
