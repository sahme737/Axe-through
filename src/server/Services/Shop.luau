--!strict
-- Axe pads (step on to buy / equip), Trails, Auras and Rebirth. All checks happen here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Net = require(Shared.Net)

local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Cosmetics = require(script.Parent.Cosmetics)
local Analytics = require(script.Parent.Analytics)
local Badges = require(script.Parent.Badges)
local Rewards = require(script.Parent.Rewards)

local Shop = {}

local function toast(player: Player, text: string, kind: string)
	Net.get(Net.ToClient.Toast):FireClient(player, text, kind)
end

-- simple token bucket per player
local buckets: { [Player]: { tokens: number, last: number } } = {}
local function allow(player: Player): boolean
	local now = os.clock()
	local b = buckets[player]
	if not b then
		b = { tokens = Config.RequestsPerSecond, last = now }
		buckets[player] = b
	end
	b.tokens = math.min(Config.RequestsPerSecond, b.tokens + (now - b.last) * Config.RequestsPerSecond)
	b.last = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function validIndex(v: unknown, max: number, allowZero: boolean): number?
	if typeof(v) ~= "number" then
		return nil
	end
	local n = v :: number
	if n ~= n or n % 1 ~= 0 then
		return nil
	end
	if n == 0 and allowZero then
		return 0
	end
	if n < 1 or n > max then
		return nil
	end
	return n
end

----------------------------------------------------------------------
-- Axes via pads
----------------------------------------------------------------------
local padCooldown: { [Player]: { [number]: number } } = {}

local function onPad(player: Player, index: number, pad: BasePart)
	local s = PlayerData.get(player)
	if not s then
		return
	end
	-- touch events can be faked from anywhere; require the player to actually be on the pad
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - pad.Position).Magnitude > Config.Server.PadReach then
		return
	end
	local cd = padCooldown[player]
	if not cd then
		cd = {}
		padCooldown[player] = cd
	end
	local now = os.clock()
	if (cd[index] or 0) > now then
		return
	end
	cd[index] = now + Config.Server.PadCooldown

	local p = s.Profile
	local def = Config.Axes[index]
	if table.find(p.OwnedAxes, index) then
		if p.EquippedAxe ~= index then
			p.EquippedAxe = index
			PlayerData.markDirty(player)
			toast(player, "Equipped " .. def.Name .. "!", "good")
		end
	elseif PlayerData.spendWins(player, def.Cost) then
		table.insert(p.OwnedAxes, index)
		p.EquippedAxe = index
		toast(player, "Bought " .. def.Name .. "!", "good")
		Analytics.sink(player, def.Cost, p.Wins, Enum.AnalyticsEconomyTransactionType.Shop.Name, def.Name)
		Analytics.step(player, "FirstAxeBought")
		Badges.check(player)
	else
		toast(player, "Need " .. Formulas.short(def.Cost) .. " Wins", "bad")
	end
	PlayerData.sync(player)
end

----------------------------------------------------------------------
-- Trails / Auras
----------------------------------------------------------------------
type BoostKind = "Trail" | "Aura"

local function buyBoost(player: Player, kind: BoostKind, raw: unknown)
	if not allow(player) then
		return
	end
	local s = PlayerData.get(player)
	if not s then
		return
	end
	local list = if kind == "Trail" then Config.Trails else Config.Auras
	local index = validIndex(raw, #list, false)
	if not index then
		return
	end
	local p = s.Profile
	local owned = if kind == "Trail" then p.OwnedTrails else p.OwnedAuras
	local def = list[index]
	if table.find(owned, index) then
		return
	end
	if not PlayerData.spendWins(player, def.Cost) then
		toast(player, "Need " .. Formulas.short(def.Cost) .. " Wins", "bad")
		return
	end
	table.insert(owned, index)
	if kind == "Trail" then
		p.EquippedTrail = index
	else
		p.EquippedAura = index
	end
	toast(player, "Bought " .. def.Name .. " " .. kind .. "!", "good")
	Analytics.sink(player, def.Cost, p.Wins, Enum.AnalyticsEconomyTransactionType.Shop.Name, def.Name .. " " .. kind)
	if kind == "Trail" then
		Analytics.step(player, "FirstTrail")
	end
	PlayerData.sync(player)
	Cosmetics.apply(player)
end

local function equipBoost(player: Player, kind: BoostKind, raw: unknown)
	if not allow(player) then
		return
	end
	local s = PlayerData.get(player)
	if not s then
		return
	end
	local list = if kind == "Trail" then Config.Trails else Config.Auras
	local index = validIndex(raw, #list, true)
	if index == nil then
		return
	end
	local p = s.Profile
	local owned = if kind == "Trail" then p.OwnedTrails else p.OwnedAuras
	if index ~= 0 and not table.find(owned, index) then
		return
	end
	if kind == "Trail" then
		p.EquippedTrail = index
	else
		p.EquippedAura = index
	end
	PlayerData.markDirty(player)
	PlayerData.sync(player)
	Cosmetics.apply(player)
end

----------------------------------------------------------------------
-- Rebirth: back to Level 1 (so back to 1 axe) for a permanent power multiplier.
-- Wins, bought axes, trails and auras are kept.
----------------------------------------------------------------------
local function rebirth(player: Player)
	if not allow(player) then
		return
	end
	local s = PlayerData.get(player)
	if not s then
		return
	end
	if World.Flying[player] then
		toast(player, "Land first, then Rebirth!", "bad") -- mid launch-pad flight
		return
	end
	local p = s.Profile
	local need = Formulas.rebirthLevel(p.Rebirths)
	if p.Level < need then
		toast(player, "Reach Level " .. need .. " to Rebirth", "bad")
		return
	end
	p.Rebirths += 1
	Analytics.step(player, "FirstRebirth")
	Analytics.progression(player, "Rebirths", p.Rebirths)
	Badges.check(player)
	p.Level = 1
	p.Xp = 0
	PlayerData.markDirty(player)
	PlayerData.sync(player)
	-- send them home so the fresh run starts in the hub (before the toast, so the
	-- client's fireworks go off where they land)
	local char = player.Character
	if char then
		local dest = Config.World.SpawnPosition + Vector3.new(0, 3, 0)
		World.markMoved(player, dest)
		char:PivotTo(CFrame.new(dest))
	end
	-- Rebirth Rush: a short power boost so the climb back up is the fast, fun part
	local rush = Config.RebirthRush
	Rewards.giveBoost(player, "PowerBoost", rush.Seconds, rush.Mult, os.clock())
	toast(player, "Rebirth " .. p.Rebirths .. "! Power " .. Formulas.mult(Formulas.rebirthMult(p.Rebirths)), "rebirth")
	toast(player, string.format("Rebirth Rush! %s Power for %ds", Formulas.mult(rush.Mult), rush.Seconds), "good")
end

function Shop.start()
	for pad, index in World.ShopPads do
		pad.Touched:Connect(function(hit)
			local model = hit:FindFirstAncestorOfClass("Model")
			local player = model and Players:GetPlayerFromCharacter(model)
			if player then
				onPad(player, index, pad)
			end
		end)
	end

	Net.get(Net.ToServer.BuyTrail).OnServerEvent:Connect(function(player, i)
		buyBoost(player, "Trail", i)
	end)
	Net.get(Net.ToServer.EquipTrail).OnServerEvent:Connect(function(player, i)
		equipBoost(player, "Trail", i)
	end)
	Net.get(Net.ToServer.BuyAura).OnServerEvent:Connect(function(player, i)
		buyBoost(player, "Aura", i)
	end)
	Net.get(Net.ToServer.EquipAura).OnServerEvent:Connect(function(player, i)
		equipBoost(player, "Aura", i)
	end)
	Net.get(Net.ToServer.Rebirth).OnServerEvent:Connect(rebirth)

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		padCooldown[player] = nil
	end)
end

return Shop
