--!strict
-- When a real player is shot down, their mini avatar floats off under a team-coloured parachute.
--   Parachutes.drop(slot, position, velocity)      Effects.burst calls this
--   Parachutes.count(): number
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Fx = require(Shared.Config.Effects)
local MeshKit = require(Shared.MeshKit)
local Paints = require(Shared.Paints)
local Avatars = require(script.Parent.Parent.Avatars)

local P = Fx.Avatar.Parachute
local v3 = Vector3.new

type Fall = { model: Model, root: BasePart, pos: Vector3, vel: Vector3, age: number, phase: number }

local Parachutes = {}
local ctx: { [string]: any } = {}
local falls: { [number]: Fall } = {}
local home: Folder

local function stop(slot: number)
	local fall = falls[slot]
	if fall then
		falls[slot] = nil
		fall.model:Destroy()
	end
end

function Parachutes.count(): number
	local n = 0
	for _ in falls do
		n += 1
	end
	return n
end

local function canopy(team: number): Model
	local list = MeshKit.list("chute")
	local w = P.canopy
	MeshKit.ball(list, "Team", v3(w, w * 0.55, w), CFrame.new(0, 3.6, 0))
	MeshKit.ball(list, "Cream", v3(w * 0.42, w * 0.565, w * 1.01), CFrame.new(0, 3.6, 0))
	for _, side in { -1, 1 } do
		MeshKit.rod(list, "Cream", v3(side * 0.6, -0.1, 0), v3(side * w * 0.46, 3.4, 0), 0.07)
	end
	return MeshKit.build("Chute", list.specs, {
		Team = MeshKit.finish(Paints.Team[team] or Fx.Colors.cream, 0.04),
		Cream = MeshKit.finish(Fx.Colors.cream, 0.04),
	}, { root = "ChuteRoot" })
end

function Parachutes.drop(slot: number, position: Vector3, velocity: Vector3)
	local userId = ctx.RemotePlanes.rider(slot)
	if not userId then
		return
	end
	stop(slot)
	local own = userId == Players.LocalPlayer.UserId
	if not own and Parachutes.count() >= ctx.Quality.pick(P.most) then
		return
	end
	local figure = Avatars.figure(userId, P.size)
	if not figure then
		return
	end
	local root = figure.PrimaryPart :: BasePart
	local chute = canopy((slot + 1) % 2 + 1)
	local chuteRoot = chute.PrimaryPart :: BasePart
	chuteRoot.Anchored = false
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = root, chuteRoot
	weld.Parent = chuteRoot
	chute.Parent = figure
	root.CFrame = CFrame.new(position)
	figure.Parent = home
	falls[slot] = { model = figure, root = root, pos = position, vel = velocity * 0.25 + v3(0, 12, 0), age = 0, phase = slot }
end

local function step(dt: number)
	for slot, fall in falls do
		fall.age += dt
		if fall.age >= P.time or fall.pos.Y < 1.5 then
			ctx.Effects.emit("puff", fall.pos, nil, Fx.Colors.cream, 4)
			stop(slot)
			continue
		end
		-- the canopy catches: whatever speed was left fades into a slow fall
		fall.vel = fall.vel:Lerp(v3(0, -P.fall, 0), math.min(1, dt * 2.2))
		fall.pos += fall.vel * dt
		local swing = math.rad(P.sway) * math.sin(fall.age * 2.6 + fall.phase)
		fall.root.CFrame = CFrame.new(fall.pos) * CFrame.Angles(0, fall.phase + fall.age * 0.7, swing)
	end
end

function Parachutes.init(context: { [string]: any })
	ctx = context
	home = Instance.new("Folder")
	home.Name = "Parachutes"
	home.Parent = workspace
end

function Parachutes.start(_: any)
	RunService.Heartbeat:Connect(step)
end

return Parachutes
