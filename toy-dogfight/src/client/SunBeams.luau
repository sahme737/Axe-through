--!strict
-- Sun through the window bays: six wide faint shafts down to the floor, and gold dust that is only seen inside them.
--   SunBeams.start(parent, textures)      SunBeams.step(dt, eye, range, on, planes)
-- `planes` = where planes are now: the dust swirls where one flies through.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = require(ReplicatedStorage.Shared.Config.Moments).Sun

local v3 = Vector3.new
type Shaft = { from: Vector3, to: Vector3, beams: { Beam }, dust: ParticleEmitter, middle: Vector3, on: boolean }
local SunBeams = {}
local shafts: { Shaft } = {}
local swirls: { { mount: Attachment, emitter: ParticleEmitter } } = {}
local turn, wait = 0, 0

local function sunward(): Vector3
	local dir: Vector3 = S.fallback
	pcall(function()
		local real = Lighting:GetSunDirection()
		if real.Z > 0.25 and real.Y > 0.2 then -- else it does not come in through these windows
			dir = real
		end
	end)
	return dir.Unit
end

local function motes(parent: Instance, texture: string): ParticleEmitter
	local D = S.dust
	local e = Instance.new("ParticleEmitter")
	e.Name = "Motes"
	e.Enabled = false
	e.Texture = texture
	e.Color = ColorSequence.new(D.color)
	e.Size = NumberSequence.new(D.size, D.size * 0.8)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, D.clear),
		NumberSequenceKeypoint.new(0.7, D.clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(4, 7)
	e.Speed = NumberRange.new(0.3, 1.1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.LightEmission = D.glow
	e.LightInfluence = 1 - D.glow
	e.Parent = parent
	return e
end

function SunBeams.start(parent: Instance, textures: { [string]: string })
	local sun = sunward()
	local holder = Instance.new("Part")
	holder.Name = "SunHolder"
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery = true, false, false, false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = v3(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.identity
	holder.Parent = parent
	for _, bay in S.bays do
		local long = math.min((bay.at.Y - 0.5) / sun.Y, S.reach)
		local to = bay.at - sun * long
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "Pane", "Floor"
		a.CFrame, b.CFrame = CFrame.new(bay.at), CFrame.new(to)
		a.Parent, b.Parent = holder, holder
		local beams: { Beam } = {}
		for layer = 1, 2 do -- a wide one and a narrow one: the edge is soft
			local beam = Instance.new("Beam")
			beam.Name = "Shaft"
			beam.Enabled = false
			beam.Attachment0, beam.Attachment1 = a, b
			beam.FaceCamera = true
			beam.Segments = 1
			local wide = bay.wide * (if layer == 1 then 1 else 0.6)
			beam.Width0, beam.Width1 = wide, wide * 1.15
			beam.Color = ColorSequence.new(S.color)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			local clear = 1 - (1 - S.clear) / 2
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, clear),
				NumberSequenceKeypoint.new(0.5, clear + (1 - clear) * 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			beam.Parent = holder
			beams[layer] = beam
		end
		local box = holder:Clone()
		box:ClearAllChildren()
		box.Name = "SunDust"
		box.Size = v3(bay.wide * 0.7, bay.wide * 0.6, long * 0.9)
		local middle = bay.at:Lerp(to, 0.5)
		box.CFrame = CFrame.lookAt(middle, to)
		box.Parent = parent
		table.insert(shafts, { from = bay.at, to = to, beams = beams, dust = motes(box, textures.spark), middle = middle, on = false })
	end
	for i = 1, S.swirl.pool do
		local mount = Instance.new("Attachment")
		mount.Name = "Swirl"
		mount.Parent = holder
		local e = motes(mount, textures.spark)
		e.Speed = NumberRange.new(5, 12)
		e.Drag = 2.5
		e.Lifetime = NumberRange.new(0.7, 1.4)
		e.RotSpeed = NumberRange.new(-200, 200)
		swirls[i] = { mount = mount, emitter = e }
	end
end

function SunBeams.step(dt: number, eye: Vector3, range: number, on: boolean, share: number, planes: { Vector3 })
	for _, s in shafts do
		local show = on and (s.middle - eye).Magnitude < range
		if s.on ~= show then
			s.on = show
			for _, beam in s.beams do
				beam.Enabled = show
			end
			s.dust.Rate = S.dust.rate * share
			s.dust.Enabled = show
		end
	end
	wait -= dt
	if wait > 0 or not on then
		return
	end
	wait = S.swirl.gap
	local left = #swirls
	for _, at in planes do
		for _, s in shafts do
			if left > 0 and s.on then
				local line = s.to - s.from
				local k = math.clamp((at - s.from):Dot(line) / line:Dot(line), 0, 1)
				if (s.from + line * k - at).Magnitude < S.swirl.within then
					left -= 1
					turn = turn % #swirls + 1
					local swirl = swirls[turn]
					swirl.mount.CFrame = CFrame.new(at)
					swirl.emitter:Emit(S.swirl.count)
					break
				end
			end
		end
	end
end

function SunBeams.stats(): { [string]: number }
	local lit = 0
	for _, s in shafts do
		lit += if s.on then 1 else 0
	end
	return { shafts = #shafts, on = lit }
end

return SunBeams
