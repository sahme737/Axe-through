--!strict
-- Awards Roblox badges by name (keys of Config.Badges). A badge whose id is 0 is skipped, so this
-- does nothing until Syed makes the badges in Creator Hub and pastes their ids. Each player/badge
-- pair is checked at most once per server visit; the Roblox calls run off the caller's thread.
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Badges = {}

local done: { [Player]: { [string]: boolean } } = {}

function Badges.award(player: Player, key: string)
	local id = (Config.Badges :: any)[key]
	if type(id) ~= "number" or id <= 0 or key == "HotStreakWins" then
		return
	end
	if not player.Parent then
		return -- they left: don't recreate their entry (PlayerRemoving already cleared it)
	end
	local mine = done[player]
	if not mine then
		mine = {}
		done[player] = mine
	end
	if mine[key] then
		return
	end
	mine[key] = true
	task.spawn(function()
		local okHas, has = pcall(function()
			return BadgeService:UserHasBadgeAsync(player.UserId, id)
		end)
		if okHas and has then
			return
		end
		local ok, err = pcall(function()
			BadgeService:AwardBadge(player.UserId, id)
		end)
		if not ok then
			warn("[Badges] could not award", key, "to", player.Name, err)
			-- let a later trigger try again
			local m = done[player]
			if m and player.Parent then
				m[key] = nil
			end
		end
	end)
end

Players.PlayerRemoving:Connect(function(player: Player)
	done[player] = nil
end)

return Badges
