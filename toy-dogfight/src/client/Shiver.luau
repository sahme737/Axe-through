--!strict
-- Cloth, paper, leaves and flames tremble as your plane goes by. Only looks: solid parts are never touched, and everything ends
-- exactly where it was. Ambience feeds it.
--   Shiver.add(d)                          every descendant of the house; takes what Config.Effects.Shiver names
--   Shiver.clear()                         another map
--   Shiver.step(dt, plane?, speed)         plane = where yours is; nil = nobody flies, let it all come to rest
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = require(ReplicatedStorage.Shared.Config.Effects).Shiver

local TAU = math.pi * 2
type Item = {
	parts: { BasePart },
	rests: { CFrame },
	goals: { CFrame },
	hinge: CFrame,
	at: Vector3,
	reach: number,
	angle: number,
	power: number,
	age: number,
}

local Shiver = {}
local items: { Item } = {}
local moving: { Item } = {}
local taken: { [Instance]: boolean } = {}
local wait = 0

local function bounds(parts: { BasePart }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in parts do
		local cf, half = p.CFrame, p.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local out = Vector3.new(
			math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
			math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
			math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
		)
		low = low:Min(cf.Position - out) :: Vector3
		high = high:Max(cf.Position + out) :: Vector3
	end
	return low, high
end

local function take(parts: { BasePart }, look: { hang: boolean, angle: number })
	local free: { BasePart } = {}
	for _, p in parts do
		if not p.CanQuery and not taken[p] then
			table.insert(free, p)
			taken[p] = true
		end
	end
	if #free == 0 then
		return
	end
	local low, high = bounds(free)
	local middle: Vector3 = (low + high) / 2
	local rests: { CFrame }, goals: { CFrame } = {}, {}
	for i, p in free do
		rests[i], goals[i] = p.CFrame, p.CFrame
	end
	table.insert(items, {
		parts = free,
		rests = rests,
		goals = goals,
		hinge = CFrame.new(middle.X, if look.hang then high.Y else low.Y, middle.Z), -- cloth hangs from its top, plants stand on their foot
		at = middle,
		reach = S.within + math.min((high - low).Magnitude / 2, S.large),
		angle = math.rad(look.angle),
		power = 0,
		age = 0,
	})
end

function Shiver.add(d: Instance)
	local look = S.names[d.Name]
	if look then
		local parts: { BasePart } = {}
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(parts, p)
			end
		end
		if #parts <= S.most then
			take(parts, look)
		end
	elseif d:IsA("BasePart") and d.Name == "Drape" and d.Parent and S.drapes[d.Parent.Name] then
		take({ d }, S.drape) -- a curtain: every fold by itself
	end
end

function Shiver.step(dt: number, plane: Vector3?, speed: number)
	wait -= dt
	if plane and wait <= 0 then
		wait = S.gap
		for _, item in items do
			if #moving >= S.atOnce and item.power <= 0 then
				continue
			end
			if (item.at - plane).Magnitude < item.reach then
				if item.power <= 0 then
					item.age = 0
					table.insert(moving, item)
				end
				item.power = math.max(item.power, math.clamp(speed / S.speed, 0.3, 1.2))
			end
		end
	end
	for i = #moving, 1, -1 do
		local item = moving[i]
		item.age += dt
		item.power -= dt / S.seconds
		if item.power <= 0 then
			item.power = 0
			moving[i] = moving[#moving]
			moving[#moving] = nil
			workspace:BulkMoveTo(item.parts, item.rests, Enum.BulkMoveMode.FireCFrameChanged)
			continue
		end
		local a = item.angle * item.power * math.min(item.age / 0.08, 1)
		local t = item.age * TAU * S.rate + item.at.X
		local turn = item.hinge
			* CFrame.Angles(a * math.sin(t), a * 0.4 * math.sin(t * 0.7), a * 0.7 * math.cos(t * 1.3))
			* item.hinge:Inverse()
		for k, rest in item.rests do
			item.goals[k] = turn * rest
		end
		workspace:BulkMoveTo(item.parts, item.goals, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Shiver.clear()
	table.clear(items)
	table.clear(moving)
	table.clear(taken)
end

function Shiver.stats(): { [string]: number }
	return { items = #items, moving = #moving }
end

return Shiver
