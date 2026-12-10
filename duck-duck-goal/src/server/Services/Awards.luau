--!strict
-- Post-match awards and personal highlights (Config.Awards). Pure: reads the per-duck match stats
-- (duck model attributes Match keeps: Points, Goals, Assists, Saves, Shots, TopHit, Bursts,
-- Aerials, Touches, TrickPts, DribbleBest, LateGoal, LateAct) and returns cards.
-- Each award goes to its best qualifier (ties share it). Then every human with no award gets a
-- fallback (TeamPlayer with a touch, else GoodSport), so everyone gets at least one. Bots can win
-- awards. At most MaxPerPlayer cards per duck, in list order.
--
-- API:
--   Awards.compute(ducks, ctx) -> { [Duck]: { Awards: {string}, Text: {string}, Highlight: string } }
--     ctx = { Winner: string, Margin: number (winner's lead), WinnerScorer: Duck?,
--             CareerGoals: { [Duck]: number } (career goals before this match, humans only) }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))

local AW = Config.Awards
local H = AW.Highlights

local Awards = {}

export type Card = { Awards: { string }, Text: { string }, Highlight: string }
export type Context = {
	Winner: string,
	Margin: number,
	WinnerScorer: Ducks.Duck?,
	CareerGoals: { [Ducks.Duck]: number },
}

local function stat(duck: Ducks.Duck, name: string): number
	local v = duck.Model:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function fill(template: string, n: number, decimals: number?): string
	local text = if decimals and decimals > 0
		then string.format("%." .. tostring(decimals) .. "f", n)
		else tostring(math.floor(n + 0.5))
	return (string.gsub(template, "{n}", text))
end

local function highlight(duck: Ducks.Duck, ctx: Context): string
	local goals = stat(duck, "Goals")
	local lost = ctx.Winner ~= "Draw" and duck.Team ~= ctx.Winner
	if goals >= 3 then
		return H.HatTrick
	end
	if ctx.WinnerScorer == duck then
		return H.Winner
	end
	local top = stat(duck, "TopHit")
	if top >= Config.Juice.ScreamerSpeed then
		return fill(H.Screamer, top)
	end
	local saves = stat(duck, "Saves")
	if saves >= 2 then
		return fill(H.Saves, saves)
	end
	if goals >= 1 and ctx.CareerGoals[duck] == 0 then
		return H.FirstGoal
	end
	if lost and ctx.Margin == 1 then
		return H.CloseOne
	end
	local touches = stat(duck, "Touches")
	if touches >= 1 then
		return fill(H.Touches, touches)
	end
	return H.Fallback
end

function Awards.compute(ducks: { Ducks.Duck }, ctx: Context): { [Ducks.Duck]: Card }
	local out: { [Ducks.Duck]: Card } = {}
	for _, d in ducks do
		out[d] = { Awards = {}, Text = {}, Highlight = "" }
	end
	local function give(d: Ducks.Duck, id: string, text: string)
		local card = out[d]
		if #card.Awards < AW.MaxPerPlayer then
			table.insert(card.Awards, id)
			table.insert(card.Text, text)
		end
	end
	for _, a in AW.List do
		local best = -math.huge
		for _, d in ducks do
			local losing = ctx.Winner ~= "Draw" and d.Team ~= ctx.Winner
			if not a.LosersOnly or losing then
				best = math.max(best, stat(d, a.Stat))
			end
		end
		if best >= a.Min then
			for _, d in ducks do
				local losing = ctx.Winner ~= "Draw" and d.Team ~= ctx.Winner
				if (not a.LosersOnly or losing) and stat(d, a.Stat) == best then
					give(d, a.Id, fill(a.Text, best, a.Decimals))
				end
			end
		end
	end
	for _, d in ducks do
		local card = out[d]
		if d.Player and #card.Awards == 0 then
			local touches = stat(d, AW.TeamPlayer.Stat)
			if touches >= AW.TeamPlayer.Min then
				give(d, AW.TeamPlayer.Id, fill(AW.TeamPlayer.Text, touches))
			else
				give(d, AW.GoodSport.Id, AW.GoodSport.Text)
			end
		end
		card.Highlight = highlight(d, ctx)
	end
	return out
end

return Awards
