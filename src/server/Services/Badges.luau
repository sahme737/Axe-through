--!strict
-- Awards badges for milestones. Badge ids live in Config.Badges; 0 = skipped
-- (Syed creates the badges on the Creator Dashboard and pastes the ids).
local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(script.Parent.PlayerData)

local Badges = {}

function Badges.award(player: Player, key: string)
	local id = Config.Badges[key]
	local s = PlayerData.get(player)
	if not id or id == 0 or not s or s.Profile.Badges[key] then
		return
	end
	s.Profile.Badges[key] = true -- remembered so we don't hit BadgeService again
	PlayerData.markDirty(player)
	task.spawn(function()
		local ok, has = pcall(function()
			return BadgeService:UserHasBadgeAsync(player.UserId, id)
		end)
		if ok and has then
			return
		end
		local awardOk, awarded = pcall(function()
			return BadgeService:AwardBadge(player.UserId, id)
		end)
		if not (awardOk and awarded == true) then
			s.Profile.Badges[key] = nil -- try again next time
		end
	end)
end

-- Checks every milestone badge against the current profile.
function Badges.check(player: Player)
	local s = PlayerData.get(player)
	if not s then
		return
	end
	local p = s.Profile
	if p.BestZone >= 5 then
		Badges.award(player, "Zone5")
	end
	if p.BestZone >= 10 then
		Badges.award(player, "Zone10")
	end
	if p.Rebirths >= 1 then
		Badges.award(player, "FirstRebirth")
	end
	if p.Rebirths >= 10 then
		Badges.award(player, "Rebirth10")
	end
	if #p.OwnedAxes > 1 then
		Badges.award(player, "FirstAxe")
	end
end

function Badges.start()
	PlayerData.Loaded:Connect(function(player: Player)
		Badges.check(player)
	end)
end

return Badges
