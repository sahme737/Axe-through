--!strict
-- Quack Bonk (docs/SPEC_WAVE2.md section 4, Config.Bonk): boost into an opponent fast enough and it
-- does a cartoon spin-out. The attacker's client claims it (Bonk remote); this server checks
-- everything on its own positions: both ducks live, opposite teams, attacker boosting and fast,
-- close enough, every cooldown, the anti-chain rule, the new-player shield and the kickoff grace.
-- Hard bots are checked here on the server. A bonk fires Bonked(victim, attacker, dir) to everyone;
-- the victim's owner applies the knock and spin (DuckControl), bots are knocked here and spun by
-- Bots.luau (duck.SpinUntil). No points, no feed row, no quest. Feel.start starts this module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))

local K = Config.Bonk
local D = Config.Duck
local UP = Vector3.yAxis

local Bonk = {}

local lastAttack: { [Ducks.Duck]: number } = {}
local immuneUntil: { [Ducks.Duck]: number } = {}
local pairAt: { [Ducks.Duck]: { [Ducks.Duck]: number } } = {} -- attacker -> victim -> time
local history: { [Ducks.Duck]: { number } } = {} -- victim -> recent bonk times
local botRoll: { [Ducks.Duck]: { [Ducks.Duck]: number } } = {} -- bot attacker -> victim -> last roll
local claims: { [Player]: number } = {}
local immuneToken: { [Ducks.Duck]: number } = {}
local playingSince = math.huge
local matchState: Configuration
local bonkedRemote: RemoteEvent
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- bonks only happen in live play, not in the tutorial, and not in the first seconds after GO
local function allowedNow(now: number): boolean
	if not K.Enabled or matchState:GetAttribute("State") ~= "Playing" then
		return false
	end
	local session = ReplicatedStorage:FindFirstChild("Session")
	if session and session:GetAttribute("Kind") == "Tutorial" then
		return false
	end
	return now - playingSince >= K.KickoffGrace
end

local function live(duck: Ducks.Duck): boolean
	return duck.Model.Parent ~= nil and not duck.Frozen and not duck.Root.Anchored and not duck.Rescuing
end

local function analytics(player: Player?)
	if not player then
		return
	end
	local mod = script.Parent:FindFirstChild("Analytics")
	if mod and mod:IsA("ModuleScript") then
		pcall(function()
			local Analytics = (require :: any)(mod)
			if Analytics.event then
				Analytics.event("Bonk", player, 1)
			end
		end)
	end
end

local function setImmune(victim: Ducks.Duck, untilTime: number)
	immuneUntil[victim] = untilTime
	local token = (immuneToken[victim] or 0) + 1
	immuneToken[victim] = token
	victim.Model:SetAttribute("BonkImmune", true) -- a faint shimmer (Effects/Juice)
	task.delay(untilTime - os.clock(), function()
		if immuneToken[victim] == token and victim.Model.Parent then
			victim.Model:SetAttribute("BonkImmune", nil)
		end
	end)
end

-- Every rule. `fromClient` adds the lag allowance on distance; bots are checked tightly.
local function valid(attacker: Ducks.Duck, victim: Ducks.Duck, now: number, fromClient: boolean): boolean
	if attacker == victim or attacker.Team == victim.Team then
		return false
	end
	if not live(attacker) or not live(victim) or not allowedNow(now) then
		return false
	end
	if K.RequireBoost and attacker.Model:GetAttribute("Boosting") ~= true then
		return false
	end
	if now < attacker.SpinUntil then
		return false -- a spinning duck can't bonk back
	end
	local vp = victim.Player
	if vp and vp:GetAttribute("NewPlayer") == true then
		return false -- new-player shield (first matches)
	end
	if now - (lastAttack[attacker] or -math.huge) < K.AttackerCooldown then
		return false
	end
	if now < (immuneUntil[victim] or 0) then
		return false
	end
	local pairs_ = pairAt[attacker]
	if pairs_ and now - (pairs_[victim] or -math.huge) < K.PairCooldown then
		return false
	end
	local offset = victim.Root.Position - attacker.Root.Position
	local reach = D.Radius * 2 + K.ClaimRange + (if fromClient then K.MaxLag else 0)
	if offset.Magnitude > reach then
		return false
	end
	if fromClient then
		-- the attacker's own speed as the server sees it (closing speed was checked by its client)
		-- ...and it must be heading at the victim, not just moving
		local n = if offset.Magnitude > 1e-3 then offset.Unit else attacker.State.Facing
		if attacker.Root.AssemblyLinearVelocity:Dot(n) < K.MinSpeed * K.ServerMinSpeedShare then
			return false
		end
	else
		local n = if offset.Magnitude > 1e-3 then offset.Unit else attacker.State.Facing
		local closing = (attacker.Root.AssemblyLinearVelocity - victim.Root.AssemblyLinearVelocity):Dot(n)
		if closing < K.MinSpeed then
			return false
		end
	end
	return true
end

local function apply(attacker: Ducks.Duck, victim: Ducks.Duck, now: number)
	lastAttack[attacker] = now
	local p = pairAt[attacker]
	if not p then
		p = {}
		pairAt[attacker] = p
	end
	p[victim] = now
	-- anti-chain: too many bonks on one victim in a while gives a long immunity
	local h = history[victim]
	if not h then
		h = {}
		history[victim] = h
	end
	for i = #h, 1, -1 do
		if now - h[i] > K.AntiChainWindow then
			table.remove(h, i)
		end
	end
	table.insert(h, now)
	local immune = now + K.VictimImmune
	if #h >= K.AntiChainCount then
		-- immune at least AntiChainImmune, and until the oldest bonk of this chain leaves the window
		-- (so never more than AntiChainCount bonks inside any AntiChainWindow)
		local oldest = h[#h - K.AntiChainCount + 1]
		immune = math.max(immune, now + K.AntiChainImmune, oldest + K.AntiChainWindow)
	end
	setImmune(victim, immune)

	victim.SpinUntil = now + K.SpinTime
	victim.Boost = math.min(D.BoostMax, victim.Boost + K.BoostRefund)
	-- the knock and the spin are legit speed changes: keep the anti-cheat off both ducks for a moment
	Ducks.exempt(victim, K.SpinTime + D.AntiCheat.BonkGrace)
	Ducks.exempt(attacker, D.AntiCheat.BonkGrace)

	local dir = flat(victim.Root.Position - attacker.Root.Position)
	if dir.Magnitude < 1e-3 then
		dir = flat(attacker.State.Facing)
	end
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.xAxis
	if not victim.Player then
		-- bots are the server's: knock them here (a player's client knocks its own duck)
		victim.Root.AssemblyLinearVelocity += dir * K.Knock + UP * K.KnockUp
	end
	bonkedRemote:FireAllClients(victim.Model, attacker.Model, dir)
	analytics(attacker.Player)
end

local function duckOfModel(model: Model): Ducks.Duck?
	for _, d in Ducks.List do
		if d.Model == model then
			return d
		end
	end
	return nil
end

local function onClaim(player: Player, victimModel: unknown)
	local count = (claims[player] or 0) + 1
	claims[player] = count
	if count > K.MaxClaimsPerSecond then
		return
	end
	if typeof(victimModel) ~= "Instance" or not (victimModel :: Instance):IsA("Model") then
		return
	end
	local attacker = Ducks.forPlayer(player)
	local victim = duckOfModel(victimModel :: Model)
	if not attacker or not victim then
		return
	end
	local now = os.clock()
	if valid(attacker, victim, now, true) then
		apply(attacker, victim, now)
	end
end

-- Hard bots bonk only when already on course: boosting into an opponent at full closing speed,
-- with a BotChance roll once per contact
local function botBonks(now: number)
	if not K.Enabled or not allowedNow(now) then
		return
	end
	local contact = D.Radius * 2 + K.ClaimRange
	for _, a in Ducks.List do
		if a.IsBot and a.Model:GetAttribute("Skill") == "Hard" and a.Model:GetAttribute("Boosting") == true then
			for _, v in Ducks.List do
				if v.Team ~= a.Team and (v.Root.Position - a.Root.Position).Magnitude <= contact then
					local rolls = botRoll[a]
					if not rolls then
						rolls = {}
						botRoll[a] = rolls
					end
					if now - (rolls[v] or -math.huge) >= K.BotRollCooldown and valid(a, v, now, false) then
						rolls[v] = now
						if rng:NextNumber() < K.BotChance then
							apply(a, v, now)
						end
					end
				end
			end
		end
	end
end

-- Is this duck spinning from a bonk right now? (Bots reads it for bot victims.)
function Bonk.spinning(duck: Ducks.Duck): boolean
	return os.clock() < duck.SpinUntil
end

function Bonk.start()
	matchState = ReplicatedStorage:WaitForChild("Match") :: Configuration
	bonkedRemote = Net.get(Net.Meta.Bonked)
	Net.get(Net.Meta.Bonk).OnServerEvent:Connect(onClaim)
	matchState:GetAttributeChangedSignal("State"):Connect(function()
		if matchState:GetAttribute("State") == "Playing" then
			playingSince = os.clock()
		else
			playingSince = math.huge
		end
	end)
	if matchState:GetAttribute("State") == "Playing" then
		playingSince = os.clock()
	end
	table.insert(Ducks.OnRemoved, function(duck: Ducks.Duck)
		lastAttack[duck] = nil
		immuneUntil[duck] = nil
		pairAt[duck] = nil
		history[duck] = nil
		botRoll[duck] = nil
		immuneToken[duck] = nil
		for _, t in pairAt do
			t[duck] = nil
		end
		for _, t in botRoll do
			t[duck] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			table.clear(claims)
		end
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		claims[p] = nil
	end)
	RunService.Heartbeat:Connect(function()
		botBonks(os.clock())
	end)
end

return Bonk
