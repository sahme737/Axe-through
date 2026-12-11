--!strict
-- Ranked, light version (Config.Ranked): you (or your squad) and bots against bots set by your tier,
-- on a reserved server (Match kind "Ranked"). Every bot is labelled BOT by the nameplate code.
-- Points: win +Win, +PerMargin per goal of margin (up to MaxMargin), MVP +Mvp; loss Loss. The first
-- Placements matches never lose points, and points never drop below the floor of your best tier.
-- Leaving early counts as a loss: the loss is taken up front at the first kickoff (saved with the
-- next save) and given back when the match is finished, so quitting can't dodge it.
-- Publishes Player attributes RankTier (tier id) and RankPoints.
--
-- API:
--   Ranked.tierIndex(points) -> number           Ranked.tierOf(player) -> tier index (1 = Puddle)
--   Ranked.skillsFor(players) -> tier            the tier bots are set by (highest human's tier)
--   Ranked.matchStarted(player)                  Match: the player's first kickoff of a ranked match
--   Ranked.matchFinished(player, won, margin, mvp, counted) -> (delta, tierUp)
--                                                Match: at results (counted false = AFK: the loss stands)
--   Ranked.abandon(player)                       Match: left mid-match (the loss stands)
--   Ranked.publish(player)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local R = Config.Ranked

local Ranked = {}

export type Tier = typeof(R.Tiers[1])

function Ranked.tierIndex(points: number): number
	local index = 1
	for i, t in R.Tiers do
		if points >= t.Points then
			index = i
		end
	end
	return index
end

-- the points shown: during a match, the value before the up-front loss
local function shownPoints(profile: PlayerData.Profile): number
	return profile.Ranked.Pending or profile.Ranked.Points
end

function Ranked.tierOf(player: Player): number
	local profile = PlayerData.get(player)
	if not profile then
		return 1
	end
	return math.max(Ranked.tierIndex(shownPoints(profile)), profile.Ranked.Best)
end

function Ranked.publish(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		return
	end
	local index = Ranked.tierOf(player)
	player:SetAttribute("RankTier", R.Tiers[index].Id)
	player:SetAttribute("RankPoints", shownPoints(profile))
end

-- Humans on a squad share the highest member's tier.
function Ranked.skillsFor(players: { Player }): Tier
	local best = 1
	for _, p in players do
		best = math.max(best, Ranked.tierOf(p))
	end
	return R.Tiers[best]
end

local function floorPoints(profile: PlayerData.Profile): number
	local best = math.max(1, profile.Ranked.Best)
	return R.Tiers[math.min(best, #R.Tiers)].Points
end

function Ranked.matchStarted(player: Player)
	local profile = PlayerData.get(player)
	if not profile or profile.Ranked.Pending ~= nil then
		return
	end
	local rk = profile.Ranked
	rk.Pending = rk.Points
	rk.Played += 1
	if rk.Played > R.Placements then
		rk.Points = math.max(floorPoints(profile), rk.Points + R.Loss)
	end
	PlayerData.changed(player)
end

function Ranked.matchFinished(player: Player, won: boolean, margin: number, mvp: boolean, counted: boolean, draw: boolean?): (number, boolean)
	local profile = PlayerData.get(player)
	if not profile then
		return 0, false
	end
	local rk = profile.Ranked
	local before = rk.Pending
	if before == nil then
		return 0, false -- never kicked off with us (joined at the very end)
	end
	rk.Pending = nil
	if not counted then
		-- AFK: the up-front loss stands
		PlayerData.changed(player)
		Ranked.publish(player)
		return rk.Points - before, false
	end
	local delta
	if won then
		delta = R.Win + math.min(math.max(margin, 0) * R.PerMargin, R.MaxMargin) + (if mvp then R.Mvp else 0)
	else
		-- (a draw, when golden-goal overtime runs out, costs nothing)
		delta = if draw or rk.Played <= R.Placements then 0 else R.Loss
	end
	local oldTier = math.max(Ranked.tierIndex(before), rk.Best)
	rk.Points = math.max(floorPoints(profile), before + delta)
	local newTier = Ranked.tierIndex(rk.Points)
	local tierUp = newTier > oldTier
	rk.Best = math.max(rk.Best, newTier)
	PlayerData.changed(player)
	Ranked.publish(player)
	if tierUp then
		Analytics.progression(player, "Ranked", newTier, R.Tiers[newTier].Id)
	end
	return rk.Points - before, tierUp
end

-- They left the ranked match before it finished (back home or off the server): the up-front loss
-- stands and the match is closed for them.
function Ranked.abandon(player: Player)
	local profile = PlayerData.get(player)
	if profile and profile.Ranked.Pending ~= nil then
		profile.Ranked.Pending = nil
		PlayerData.changed(player)
		Ranked.publish(player)
	end
end

function Ranked.start()
	PlayerData.Loaded.Event:Connect(function(player: Player)
		local profile = PlayerData.get(player)
		if profile and profile.Ranked.Best < 1 then
			profile.Ranked.Best = Ranked.tierIndex(profile.Ranked.Points)
		end
		Ranked.publish(player)
	end)
end

return Ranked
