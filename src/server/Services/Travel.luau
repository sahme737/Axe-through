--!strict
-- Launch pads (docs/PLAN_FUN.md). Standing on a HOME pad in a gate strip flies you to
-- the hub; the hub's pad flies you out to your best zone. The server picks both ends
-- of the trip from the player's own save, tells the client to play the flight, and
-- puts the character at the landing spot when the time is up, so a client that lies
-- about the flight still only ends up where the server sent it. While flying a player
-- can't chop, can't be hit, and the movement check measures from the landing spot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Health = require(script.Parent.Health)
local Monsters = require(script.Parent.Monsters)
local Analytics = require(script.Parent.Analytics)

local Travel = {}

local L = Config.Launch
local W = Config.World
local readyAt: { [Player]: number } = {}

local function onPad(pos: Vector3, pad: Vector3, size: Vector3): boolean
	return math.abs(pos.X - pad.X) <= size.X / 2 and math.abs(pos.Z - pad.Z) <= size.Z / 2 and pos.Y - pad.Y <= L.TouchHeight
end

-- The best zone this player may stand in (every boss gate before it open).
local function bestOpenZone(p: PlayerData.Profile): number
	local zone = math.clamp(math.floor(p.BestZone), 1, Config.Zones.Count)
	while zone > 1 and not Monsters.zoneOpen(p, zone) do
		zone -= 1
	end
	return zone
end

local function launch(player: Player, char: Model, root: BasePart, dest: Vector3, kind: string, now: number)
	local from = root.Position
	local seconds, arc = Formulas.flight(from, dest)
	World.Flying[player] = now + seconds + L.LandGrace
	readyAt[player] = now + seconds + L.LandGrace + L.Cooldown
	Health.shield(player, seconds + 1)
	Net.get(Net.ToClient.Launch):FireClient(player, from, dest, seconds, arc, kind)
	Analytics.custom(player, if kind == "Home" then "LaunchHome" else "LaunchOut", 1)
	task.delay(seconds, function()
		if not player.Parent then
			World.Flying[player] = nil
			return
		end
		-- same character still alive: put it exactly where the flight was meant to end
		local r = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if player.Character == char and r and humanoid and humanoid.Health > 0 then
			World.markMoved(player, dest)
			-- home: face the shop (-Z); out: face up the lane (+Z)
			char:PivotTo(CFrame.new(dest) * CFrame.Angles(0, if kind == "Home" then 0 else math.pi, 0))
			r.AssemblyLinearVelocity = Vector3.zero
		end
		-- a laggy client is still finishing its arc: give it a moment before the movement
		-- check starts again, then measure from wherever the character really is
		task.wait(L.LandGrace)
		World.Flying[player] = nil
		if player.Parent and player.Character == char then
			local at = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if at then
				World.markMoved(player, at.Position)
			end
		end
	end)
end

local function step(now: number)
	for _, player in Players:GetPlayers() do
		local s = PlayerData.get(player)
		local char = player.Character
		if not s or not char or World.Flying[player] or now < (readyAt[player] or 0) or Health.isBonked(player) then
			continue
		end
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			continue
		end
		local pos = root.Position
		if World.isInHub(pos) then
			if onPad(pos, L.HubPadPosition, L.HubPadSize) then
				launch(player, char, root, Formulas.launchLanding(bestOpenZone(s.Profile)), "Out", now)
			end
		else
			-- which gate strip is this? (the strip after zone k starts at that zone's end)
			local span = W.ZoneLength + W.GateLength
			local k = math.floor((pos.Z - W.LaneStartZ) / span) + 1
			if k >= 1 and k < Config.Zones.Count and onPad(pos, Formulas.homePadPos(k), L.PadSize) then
				launch(player, char, root, L.HubLanding, "Home", now)
			end
		end
	end
end

function Travel.start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		step(os.clock())
	end)
	Players.PlayerRemoving:Connect(function(player)
		readyAt[player] = nil
		World.Flying[player] = nil
	end)
end

return Travel
