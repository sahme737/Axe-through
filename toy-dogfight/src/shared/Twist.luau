--!strict
-- What a twist (Config.Ops.Twists) does to a plane. The server flies and counts with this; clients draw and fly with the same.
-- `id` = MatchState.Op.Twist, nil = none.
--   Twist.stats(id, stats, team): PlaneStats   the numbers a plane of that team flies with
--   Twist.size(id, team): number               how big it is drawn: 1, or half
--   Twist.get(id): name and line for the briefing
local Config = require(script.Parent.Config.Ops)
local Types = require(script.Parent.Types)

local RULES = Config.TwistRules
local ENDLESS = 1e4 -- seconds of boost

local Twist = {}
local made: { [string]: { [Types.PlaneStats]: Types.PlaneStats } } = { turbo = {}, tiny = {} }

function Twist.get(id: string?): { id: string, name: string, text: string }?
	for _, twist in Config.Twists do
		if twist.id == id then
			return twist
		end
	end
	return nil
end

function Twist.stats(id: string?, stats: Types.PlaneStats, team: number): Types.PlaneStats
	if not ((id == "turbo" and team == 1) or (id == "tiny" and team == 2)) then
		return stats
	end
	local list = made[id :: string]
	local own = list[stats]
	if not own then
		own = table.clone(stats)
		if id == "turbo" then
			own.boostTime = ENDLESS
		else
			local T = RULES.tiny
			own.radius *= T.radius
			own.health *= T.health
			own.damage *= T.damage
		end
		list[stats] = own
	end
	return own
end

function Twist.size(id: string?, team: number): number
	return if id == "tiny" and team == 2 then RULES.tiny.size else 1
end

return Twist
