--!strict
-- Player health for the plant monster fights (Config.Combat). Separate from the
-- Humanoid's health on purpose: nobody ever dies or drops their stuff.
--   * monsters call Health.damage when an attack lands
--   * "catch your breath": out of the fight for RegenDelay seconds, health refills
--   * buddy heal: another player close by heals you faster (a little even mid-fight)
--   * sap drops: beaten monsters may drop sap blobs that heal whoever walks over them
--   * at 0: "Bonked!" (dizzy stars), then back to the start of that zone, full health
-- Clients read the Health / MaxHealth / Bonked / BuddyHeal player attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Meshes = require(Shared.Meshes)
local Models = require(Shared.Models)
local Net = require(Shared.Net)

local World = require(script.Parent.World)

local C = Config.Combat

type State = {
	Hp: number,
	LastDamage: number,
	ShieldUntil: number,
	Bonked: boolean,
	Buddy: boolean,
	BonkToken: number,
}

type Sap = { Part: BasePart, Pos: Vector3, Expires: number }

local Health = {}

local states: { [Player]: State } = {}
local saps: { Sap } = {}
local sapFolder: Folder
local rng = Random.new()

local function stateFor(player: Player): State
	local s = states[player]
	if not s then
		s = { Hp = C.MaxHealth, LastDamage = -math.huge, ShieldUntil = 0, Bonked = false, Buddy = false, BonkToken = 0 }
		states[player] = s
		player:SetAttribute("MaxHealth", C.MaxHealth)
		player:SetAttribute("Health", C.MaxHealth)
	end
	return s
end

local function publish(player: Player, s: State)
	local shown = math.floor(s.Hp + 0.5)
	if player:GetAttribute("Health") ~= shown then
		player:SetAttribute("Health", shown)
	end
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local char = player.Character
	if not char then
		return nil, nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?, char:FindFirstChildOfClass("Humanoid")
end

-- Can a monster hit this player right now?
function Health.canBeHit(player: Player, now: number): boolean
	local s = states[player]
	return s ~= nil and not s.Bonked and now >= s.ShieldUntil
end

-- Nothing can hit this player for `seconds` (launch pad flights).
function Health.shield(player: Player, seconds: number)
	local s = states[player]
	if s then
		s.ShieldUntil = math.max(s.ShieldUntil, os.clock() + seconds)
	end
end

function Health.isBonked(player: Player): boolean
	local s = states[player]
	return s ~= nil and s.Bonked
end

-- True when the player is in the air (jumped over a boss stomp).
-- Root height above the floor when standing (R15 uses HipHeight; R6 has 2-stud legs).
local function standingHeight(root: BasePart, humanoid: Humanoid): number
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	return legs + root.Size.Y / 2
end

-- True when the player is off the ground (jumped over a boss stomp): a ray down from
-- the root finds the floor, wherever it is, and compares with the standing height.
function Health.isAirborne(player: Player): boolean
	local root, humanoid = rootOf(player)
	local char = player.Character
	if not root or not humanoid or not char then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { workspace:FindFirstChild("Monsters") or char, workspace:FindFirstChild("Sap") or char }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character) -- incl. our own; jumping over a friend still counts
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0), params)
	local gap = if hit then root.Position.Y - hit.Position.Y else math.huge
	return gap > standingHeight(root, humanoid) + C.JumpClearance
end

local function bonk(player: Player, s: State)
	s.Bonked = true
	s.Hp = 0
	publish(player, s)
	player:SetAttribute("Bonked", true)
	local root = rootOf(player)
	local zone = if root then World.zoneAt(root.Position.Z) else 0
	Net.get(Net.ToClient.Monster):FireClient(player, "bonked", C.BonkDelay)
	s.BonkToken += 1
	local token = s.BonkToken
	task.delay(C.BonkDelay, function()
		-- a reset or respawn during the stars cancels the trip (CharacterAdded bumps the token)
		if states[player] ~= s or not player.Parent or s.BonkToken ~= token then
			return
		end
		local r, humanoid = rootOf(player)
		local char = player.Character
		if r and humanoid and char and zone > 0 then
			-- the paved gate strip just before this zone (past any boss gate wall in its
			-- middle, which this player has opened to get here): no plants, no monsters
			local z = World.zoneStartZ(zone) - 2.5
			local standing = standingHeight(r, humanoid)
			r.AssemblyLinearVelocity = Vector3.zero
			local dest = Vector3.new(rng:NextNumber(-6, 6), standing + 0.5, z)
			World.markMoved(player, dest)
			-- facing +Z, into the zone (a CFrame faces -Z, so turn half a circle)
			char:PivotTo(CFrame.new(dest) * CFrame.Angles(0, math.pi, 0))
		end
		s.Bonked = false
		s.Hp = C.MaxHealth
		s.LastDamage = -math.huge
		s.ShieldUntil = os.clock() + C.SpawnShield
		publish(player, s)
		player:SetAttribute("Bonked", nil)
	end)
end

-- A monster attack landed. `amount` is in health points.
function Health.damage(player: Player, amount: number, now: number)
	local s = states[player]
	if not s or s.Bonked or now < s.ShieldUntil then
		return
	end
	s.Hp -= math.min(amount, C.MaxDamagePerHit)
	s.LastDamage = now
	if s.Hp <= 0 then
		bonk(player, s)
	else
		publish(player, s)
	end
end

-- Push a player away from a point (boss stomp). The client owns its character's
-- physics, so the server only sends the push and the client applies it (cosmetic:
-- nothing depends on it).
function Health.knockback(player: Player, from: Vector3, speed: number)
	local root = rootOf(player)
	if not root then
		return
	end
	local away = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(0, 0, -1)
	end
	Net.get(Net.ToClient.Monster):FireClient(player, "knock", away.Unit * speed + Vector3.new(0, speed * 0.4, 0))
end

----------------------------------------------------------------------
-- Sap drops
----------------------------------------------------------------------
function Health.dropSap(at: Vector3, count: number)
	for i = 1, count do
		local offset = if count > 1 then Vector3.new(math.cos(i / count * math.pi * 2), 0, math.sin(i / count * math.pi * 2)) * rng:NextNumber(3, 5) else Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
		local pos = Vector3.new(at.X, 0, at.Z) + offset
		local cf = CFrame.new(pos.X, 0.15, pos.Z)
		local part: BasePart = Meshes.piece("SapBlob", cf, 1, C.SapColor, sapFolder, Enum.Material.Neon)
			or Models.makePart({ Name = "Sap", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.3, CFrame = cf * CFrame.new(0, 0.6, 0),
				Color = C.SapColor, Material = Enum.Material.Neon, Shadow = false }, sapFolder)
		part.Name = "Sap"
		part.CastShadow = false
		local light = Instance.new("PointLight")
		light.Color = C.SapColor
		light.Range = 6
		light.Brightness = 1.5
		light.Parent = part
		table.insert(saps, { Part = part, Pos = pos, Expires = os.clock() + C.SapLifetime })
	end
end

local function tickSaps(now: number)
	for i = #saps, 1, -1 do
		local sap = saps[i]
		local taken = false
		if now < sap.Expires then
			for player, s in states do
				if not s.Bonked and s.Hp < C.MaxHealth then
					local root = rootOf(player)
					if root then
						local dx, dz = root.Position.X - sap.Pos.X, root.Position.Z - sap.Pos.Z
						if dx * dx + dz * dz <= C.SapPickupRadius * C.SapPickupRadius then
							s.Hp = math.min(C.MaxHealth, s.Hp + C.SapHeal)
							publish(player, s)
							Net.get(Net.ToClient.Monster):FireClient(player, "sap", sap.Pos, C.SapHeal)
							taken = true
							break
						end
					end
				end
			end
		end
		if taken or now >= sap.Expires then
			sap.Part:Destroy()
			table.remove(saps, i)
		end
	end
end

----------------------------------------------------------------------
-- Regen: catch your breath + buddy heal
----------------------------------------------------------------------
local function tickRegen(now: number, dt: number)
	-- positions once per tick
	local positions: { [Player]: Vector3 } = {}
	for player, s in states do
		local root, humanoid = rootOf(player)
		if root and humanoid and humanoid.Health > 0 and not s.Bonked then
			positions[player] = root.Position
		end
	end
	for player, s in states do
		local pos = positions[player]
		local buddy = false
		if pos then
			for other, otherPos in positions do
				if other ~= player and (otherPos - pos).Magnitude <= C.BuddyRange then
					buddy = true
					break
				end
			end
		end
		if buddy ~= s.Buddy then
			s.Buddy = buddy
			player:SetAttribute("BuddyHeal", if buddy then true else nil)
		end
		if pos and s.Hp < C.MaxHealth then
			local rate = 0
			if now - s.LastDamage >= C.RegenDelay then
				rate = C.RegenPerSecond * (if buddy then C.BuddyRegenMult else 1)
			elseif buddy then
				rate = C.BuddyInCombatPerSecond
			end
			if rate > 0 then
				s.Hp = math.min(C.MaxHealth, s.Hp + rate * dt)
				publish(player, s)
			end
		end
	end
end

function Health.start()
	sapFolder = Instance.new("Folder")
	sapFolder.Name = "Sap"
	sapFolder.Parent = workspace

	local function track(player: Player)
		stateFor(player)
		player.CharacterAdded:Connect(function()
			-- a fresh character (reset, rejoin) starts at full health
			local s = stateFor(player)
			s.BonkToken += 1
			s.Hp = C.MaxHealth
			s.Bonked = false
			s.LastDamage = -math.huge
			publish(player, s)
			player:SetAttribute("Bonked", nil)
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Config.Server.Tick then
			return
		end
		local step = math.min(acc, 0.5)
		acc = 0
		local now = os.clock()
		tickRegen(now, step)
		tickSaps(now)
	end)
end

return Health
