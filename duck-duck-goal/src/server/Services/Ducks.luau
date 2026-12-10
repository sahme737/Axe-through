--!strict
-- Spawns ducks for players and bots, owns their boost meters, kickoff placement, network ownership,
-- out-of-bounds rescue and a speed sanity check on player-owned ducks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Net = require(Shared:WaitForChild("Net"))
local DuckModel = require(Shared:WaitForChild("DuckModel"))
local DuckPhysics = require(Shared:WaitForChild("DuckPhysics"))

local D = Config.Duck

export type Duck = {
	Model: Model,
	Root: Part,
	Rig: DuckPhysics.Rig,
	State: DuckPhysics.State,
	Input: DuckPhysics.Input,
	Player: Player?,
	IsBot: boolean,
	Team: string,
	Name: string,
	Slot: number,
	Boost: number,
	Boosting: boolean,
	LastBoost: number,
	Frozen: boolean,
	SpeedStrikes: number,
	Rescuing: boolean,
	BoostToggles: number,
	LastPos: Vector3?,
	CheckTime: number,
}

local Ducks = {}
Ducks.List = {} :: { Duck }

local folder: Folder
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

function Ducks.init(arena: Folder)
	folder = arena:WaitForChild("Ducks") :: Folder
	local water = arena:FindFirstChild("Water", true)
	local exclude: { Instance } = { folder }
	if water then
		table.insert(exclude, water)
	end
	rayParams.FilterDescendantsInstances = exclude
end

-- the ball joins the ray exclusion once it exists
function Ducks.excludeFromRays(inst: Instance)
	local list = rayParams.FilterDescendantsInstances
	table.insert(list, inst)
	rayParams.FilterDescendantsInstances = list
end

function Ducks.kickoffFrame(team: string, slot: number): CFrame
	local spots = Config.Match.KickoffSpots
	local spot = spots[((slot - 1) % #spots) + 1]
	local sign = Config.Teams[team].Sign
	-- blue spots are written for the negative X side; red mirrors them
	local pos = Config.Arena.Origin + Vector3.new(spot.X * -sign, 0.6, spot.Z)
	return CFrame.lookAt(pos, Vector3.new(Config.Arena.Origin.X, pos.Y, Config.Arena.Origin.Z))
end

local function setOwner(duck: Duck)
	if duck.Root.Anchored then
		return
	end
	local ok = pcall(function()
		if duck.Player and duck.Player.Parent then
			duck.Root:SetNetworkOwner(duck.Player)
		else
			duck.Root:SetNetworkOwner(nil)
		end
	end)
	if not ok then
		warn("[Ducks] could not set network owner for", duck.Name)
	end
end

-- What a duck wears (Shop builds it from the player's equipped items). Looks only.
export type Look = { Color: Color3, ColorId: string, Finish: DuckModel.Finish?, Hat: string, Trail: string, Dunk: string }

local function setLookAttributes(model: Model, look: Look)
	model:SetAttribute("Hat", look.Hat)
	model:SetAttribute("ColorId", look.ColorId)
	model:SetAttribute("Trail", look.Trail)
	model:SetAttribute("Dunk", look.Dunk)
end

function Ducks.spawn(team: string, name: string, slot: number, player: Player?, look: Look): Duck
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Shape = Enum.PartType.Ball
	root.Size = Vector3.one * (D.Radius * 2)
	root.Transparency = 1
	root.CustomPhysicalProperties = PhysicalProperties.new(D.Density, D.Friction, D.Elasticity, 100, 1)
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CFrame = Ducks.kickoffFrame(team, slot)
	root.Anchored = true
	root.CollisionGroup = Config.CollisionGroups.Bodies
	root.Parent = model
	model.PrimaryPart = root

	DuckModel.build(model, root, look.Color, look.Hat, look.Finish)
	setLookAttributes(model, look)
	local force, align = DuckPhysics.rig(root)

	model:SetAttribute("DisplayName", name)
	model:SetAttribute("Team", team)
	model:SetAttribute("IsBot", player == nil)
	model:SetAttribute("OwnerUserId", if player then player.UserId else 0)
	model:SetAttribute("Boost", 33)
	model:SetAttribute("Boosting", false)
	model:SetAttribute("Frozen", true)
	for _, stat in { "Points", "Goals", "Assists", "Saves", "Shots" } do
		model:SetAttribute(stat, 0)
	end
	model.Parent = folder

	local look = root.CFrame.LookVector
	local duck: Duck = {
		Model = model,
		Root = root,
		Rig = { Root = root, Force = force, Align = align, Ray = rayParams },
		State = DuckPhysics.newState(Vector3.new(look.X, 0, look.Z).Unit),
		Input = DuckPhysics.emptyInput(),
		Player = player,
		IsBot = player == nil,
		Team = team,
		Name = name,
		Slot = slot,
		Boost = 33,
		Boosting = false,
		LastBoost = 0,
		Frozen = true,
		SpeedStrikes = 0,
		Rescuing = false,
		BoostToggles = 0,
		LastPos = nil,
		CheckTime = 0,
	}
	align.CFrame = CFrame.lookAt(Vector3.zero, duck.State.Facing)
	table.insert(Ducks.List, duck)
	return duck
end

-- Rebuild a duck's looks (new hat or colour) without touching its physics.
function Ducks.restyle(duck: Duck, look: Look)
	if not duck.Model.Parent then
		return
	end
	DuckModel.clear(duck.Model, duck.Root)
	DuckModel.build(duck.Model, duck.Root, look.Color, look.Hat, look.Finish)
	setLookAttributes(duck.Model, look)
end

function Ducks.remove(duck: Duck)
	local i = table.find(Ducks.List, duck)
	if i then
		table.remove(Ducks.List, i)
	end
	duck.Model:Destroy()
end

function Ducks.forPlayer(player: Player): Duck?
	for _, duck in Ducks.List do
		if duck.Player == player then
			return duck
		end
	end
	return nil
end

-- Kickoff: anchor every duck on its spot. Unfreeze gives control back.
function Ducks.placeAll()
	for _, duck in Ducks.List do
		local cf = Ducks.kickoffFrame(duck.Team, duck.Slot)
		duck.Root.Anchored = true
		duck.Model:PivotTo(cf)
		duck.Root.AssemblyLinearVelocity = Vector3.zero
		duck.Root.AssemblyAngularVelocity = Vector3.zero
		local look = cf.LookVector
		duck.State = DuckPhysics.newState(Vector3.new(look.X, 0, look.Z).Unit)
		duck.Rig.Align.CFrame = CFrame.lookAt(Vector3.zero, duck.State.Facing)
		duck.Rig.Force.Force = Vector3.zero
		duck.Frozen = true
		duck.Model:SetAttribute("Frozen", true)
		duck.Boost = 33
		duck.Boosting = false
		duck.Model:SetAttribute("Boost", 33)
		duck.Model:SetAttribute("Boosting", false)
	end
end

function Ducks.unfreeze(duck: Duck)
	duck.Frozen = false
	duck.Model:SetAttribute("Frozen", false)
	duck.Root.Anchored = false
	setOwner(duck)
end

function Ducks.unfreezeAll()
	for _, duck in Ducks.List do
		Ducks.unfreeze(duck)
	end
end

function Ducks.freezeAll()
	for _, duck in Ducks.List do
		duck.Frozen = true
		duck.Boosting = false
		duck.Model:SetAttribute("Frozen", true)
	end
end

-- Pull a duck back to its spot (server takes ownership for a moment so the move sticks).
local function rescue(duck: Duck)
	if duck.Rescuing then
		return
	end
	duck.Rescuing = true
	pcall(function()
		duck.Root:SetNetworkOwner(nil)
	end)
	duck.Model:PivotTo(Ducks.kickoffFrame(duck.Team, duck.Slot))
	duck.Root.AssemblyLinearVelocity = Vector3.zero
	task.delay(0.4, function()
		duck.Rescuing = false
		if duck.Model.Parent then
			setOwner(duck)
		end
	end)
end

local function onHeartbeat(dt: number)
	local now = os.clock()
	local margin = Config.Match.OutOfBoundsMargin
	for _, duck in Ducks.List do
		-- boost meter
		local using = duck.Boosting and not duck.Frozen and duck.Boost > 0
		if using then
			duck.Boost = math.max(0, duck.Boost - D.BoostDrain * dt)
			duck.LastBoost = now
		elseif now - duck.LastBoost > D.BoostRegenDelay then
			duck.Boost = math.min(D.BoostMax, duck.Boost + D.BoostRegen * dt)
		end
		local shown = math.floor(duck.Boost + 0.5)
		if duck.Model:GetAttribute("Boost") ~= shown then
			duck.Model:SetAttribute("Boost", shown)
		end
		if duck.Model:GetAttribute("Boosting") ~= using then
			duck.Model:SetAttribute("Boosting", using)
		end

		if not duck.Frozen and not duck.Root.Anchored and not duck.Rescuing then
			local pos = duck.Root.Position
			-- sunk into the curved wall or slipped behind it, or wedged behind a goal's throat
			local trapped = (Geo.isBuried(pos, D.Radius + 1) and not Geo.insideFunnel(pos, 1)) or Geo.behindThroat(pos)
			if Geo.isOutOfBounds(pos, margin) or trapped then
				rescue(duck)
			elseif duck.Player then
				-- sanity checks on a player-owned duck: speed far over the cap, or a jump in position
				-- (position is measured over half-second windows, since client updates arrive in bunches)
				local speed = duck.Root.AssemblyLinearVelocity.Magnitude
				local jumped = false
				local last = duck.LastPos
				if not last then
					duck.LastPos = pos
					duck.CheckTime = now
				elseif now - duck.CheckTime >= 0.5 then
					jumped = (pos - last).Magnitude > D.MaxSpeed * (now - duck.CheckTime) * 1.5 + 4
					duck.LastPos = pos
					duck.CheckTime = now
				end
				if jumped then
					duck.SpeedStrikes = 0
					rescue(duck)
				elseif speed > D.MaxSpeed * 1.35 then
					duck.SpeedStrikes += 5
					if duck.SpeedStrikes > 20 then
						duck.SpeedStrikes = 0
						rescue(duck)
					end
				else
					duck.SpeedStrikes = math.max(0, duck.SpeedStrikes - 1)
				end
			end
		else
			duck.LastPos = nil
		end
	end
end

function Ducks.start()
	local setBoost = Net.get(Net.ToServer.SetBoost)
	setBoost.OnServerEvent:Connect(function(player: Player, on: unknown)
		if type(on) ~= "boolean" then
			return
		end
		local duck = Ducks.forPlayer(player)
		if not duck then
			return
		end
		-- rate limit: at most 20 toggles per second (turning boost off is always accepted)
		duck.BoostToggles += 1
		if on and duck.BoostToggles > 20 then
			return
		end
		duck.Boosting = on
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, duck in Ducks.List do
				duck.BoostToggles = 0
			end
		end
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
	Players.PlayerRemoving:Connect(function(player)
		local duck = Ducks.forPlayer(player)
		if duck then
			duck.Player = nil
		end
	end)
end

return Ducks
