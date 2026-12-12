--!strict
-- THROW (docs/PLAN_FIGHT.md): a button flings your axe ring at the nearest monster
-- like boomerangs. On the way they chop the plants along the path; at the monster
-- they hit for Config.Fight.Throw.MonsterSeconds of ring damage (x3 on a dizzy
-- boss's weak spot if you threw from behind it). The ring doesn't chop while the
-- axes are away. The server picks the target and does all the damage; clients
-- only draw the flight (AxeOrbit.throw).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Health = require(script.Parent.Health)
local Chop = require(script.Parent.Chop)
local Monsters = require(script.Parent.Monsters)

local T = Config.Fight.Throw

local Throw = {}

local lastThrow: { [Player]: number } = {}

local function pathPoints(from: Vector3, to: Vector3): { Vector3 }
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	local points = {}
	local steps = math.max(1, math.ceil(length / T.PathStep))
	for i = 1, steps do
		local k = i / steps
		table.insert(points, Vector3.new(from.X + flat.X * k, from.Y, from.Z + flat.Z * k))
	end
	return points
end

local function onThrow(player: Player)
	local now = os.clock()
	if now - (lastThrow[player] or -math.huge) < T.Cooldown then
		return
	end
	local s = PlayerData.get(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not s or not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	if World.Flying[player] or Health.isBonked(player) or Chop.isLocked(player, now) then
		return
	end
	local from = root.Position
	if World.isInHub(from) or World.zoneAt(from.Z) == 0 then
		return
	end
	lastThrow[player] = now
	player:SetAttribute("ThrowReady", workspace:GetServerTimeNow() + T.Cooldown)

	local target = Monsters.throwTarget(s.Profile, from, T.Range)
	local to: Vector3
	if target then
		to = Monsters.position(target)
	else
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, 1)
		to = from + look * T.Free
	end
	Chop.Throwing[player] = now + T.FlySeconds * 2
	Net.get(Net.ToClient.Thrown):FireAllClients(player, to, T.FlySeconds, target ~= nil)

	task.delay(T.FlySeconds, function()
		local s2 = PlayerData.get(player)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not player.Parent or not s2 or not hum or hum.Health <= 0 or Health.isBonked(player) then
			return
		end
		local t = os.clock()
		local perSecond = Chop.ringDamage(player, s2, t)
		if Chop.strike(player, s2, pathPoints(from, to), T.PathRadius, 0, perSecond * T.PlantSeconds, 0, false, t) then
			PlayerData.sync(player)
		end
		if target then
			Monsters.throwHit(player, target, perSecond * T.MonsterSeconds, from, t)
		end
	end)
end

function Throw.start()
	Net.get(Net.ToServer.Throw).OnServerEvent:Connect(onThrow)
	Players.PlayerRemoving:Connect(function(player)
		lastThrow[player] = nil
	end)
end

return Throw
