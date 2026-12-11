--!strict
-- Match flow: teams and bot fill, kickoff countdown, clock, goals, the scorer's celebration cutscene,
-- goal replay (both skippable by a majority vote), golden-goal overtime, results.
-- State is published as attributes on ReplicatedStorage.Match for the HUD.
-- Players get a duck only through Match.join (Session calls it when they press Play, or when they
-- arrive in a bot game). The server's mode (Match.configure) decides teams and bot skill:
--   Online   real people balanced over both teams, bots (Session.OnlineDifficulty) fill the rest.
--            With `search` (a matchmade online match, Config.Online) the first round waits in State
--            "Searching" for SearchTime seconds after the first person arrives before bots fill in.
-- Every mode plays at a team size (1v1, 2v2 or 3v3; Config.Match.Sizes), the Match attribute TeamSize.
--   Bots     every person on Blue, Red bots at the picked difficulty (co-op is the same with a squad)
--   Tutorial no loop and no bots; Tutorial.luau drives the lesson and reuses Match.scoreGoal
--   Ranked   like Bots (every person on Blue), bot skills set by the highest human's tier (Ranked.luau)
--
-- Wave 2 (docs/SPEC_WAVE2.md): per-duck match stats (duck model attributes Points, Goals, Assists,
-- Saves, Shots, Touches, TopHit, Aerials, Screamers, Tricks, TrickPts, HeadDribbles, Bursts, Strips,
-- DribbleBest, LateGoal, LateAct), goal ids and Play of the Game, the buzzer-beater rule (Match
-- attribute Buzzer), Golden Ball and mood per match (attributes Golden, Mood), awards, XP, quests,
-- streak and ranked points at results (saved before the Reward/LevelUp/ProgressUpdate/Awards toasts).
-- API for other packages (guard with `if Match.fn then`):
--   Match.addDuckStat(duck, stat, n)   add to a duck's match stat (P4: Bursts, Strips)
--   Match.maxDuckStat(duck, stat, v)   keep the best value (P4: DribbleBest)
--   Match.noteTricks(duck, keys, points)  hooked to Feel.OnTrick by init.server (Tricks, HeadDribbles,
--                                      Play of the Game); TrickPts itself is written by Feel
--   Match.votePlayAgain(player)        Lobby "PlayAgain": results end once every human in the match voted;
--                                      a player with no duck is put into the match instead
--   Match.matchId() -> string          this round's id (analytics funnel session id)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Net = require(Shared:WaitForChild("Net"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Ball = require(script.Parent:WaitForChild("Ball"))
local Shop = require(script.Parent:WaitForChild("Shop"))
local CutsceneTime = require(Shared:WaitForChild("CutsceneTime"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local Awards = require(script.Parent:WaitForChild("Awards"))
local Progression = require(script.Parent:WaitForChild("Progression"))
local Ranked = require(script.Parent:WaitForChild("Ranked"))
local Events = require(script.Parent:WaitForChild("Events"))
local HttpService = game:GetService("HttpService")

local M = Config.Match
local P = Config.Points
local AW = Config.Awards
local TEAMS = { "Blue", "Red" }
-- per-duck match stats, cleared at each round start
local MATCH_STATS = {
	"Points",
	"Goals",
	"Assists",
	"Saves",
	"Shots",
	"Touches",
	"TopHit",
	"Aerials",
	"Screamers",
	"Tricks",
	"TrickPts",
	"HeadDribbles",
	"Bursts",
	"Strips",
	"DribbleBest",
	"LateGoal",
	"LateAct",
}

local Match = {}

export type Touch = { Duck: Ducks.Duck, Team: string, Name: string, Time: number }
-- set by Feel (tricks and badges): kind is "save", "shot" or "touch"
Match.OnTouched = nil :: ((duck: Ducks.Duck, before: Vector3, after: Vector3, kind: string) -> ())?
-- scorer/assist are nil for an own goal / no assist; touches is the recent touch history (oldest first)
Match.OnGoalScored = nil :: ((scoringTeam: string, scorer: Ducks.Duck?, assist: Ducks.Duck?, speed: number, touches: { Touch }) -> ())?

local state: Configuration
local goalRemote: RemoteEvent
local feedRemote: RemoteEvent
local endRemote: RemoteEvent
local cutsceneRemote: RemoteEvent
local potgRemote: RemoteEvent
local awardsRemote: RemoteEvent
local jumbotron: TextLabel?

local touches: { Touch } = {}
local lastShot: { [Ducks.Duck]: number } = {}
local pendingGoal: number? = nil -- goal sign scored into, set by the ball
local score: { [string]: number } = { Blue = 0, Red = 0 }
-- goal replay: players who are done with it (skipped or watched it to the end)
local replayOpen = false
local replayDone: { [Player]: boolean } = {}
local replayWatchers: { [Player]: boolean } = {} -- players who had a duck when the goal went in
local lastSkip: { [Player]: number } = {}
-- celebration cutscene (between the goal banner and the replay): its own skip votes
local cutOpen = false
local cutDone: { [Player]: boolean } = {}
local rng = Random.new()
local mode = { Kind = "Online", Difficulty = Config.Session.OnlineDifficulty, TeamSize = M.TeamSize, Search = false }
-- a matchmade online match that hasn't run its "Searching" wait yet (Config.Online.SearchTime)
local searchPending = false
local loopThread: thread? = nil
local running = false
-- the first person joined a match that had been running without people: start the round again
local freshRound = false
local freshGiven: { [number]: boolean } = {} -- userIds already given a fresh round on this server
local resultsVoters: { [Player]: boolean } = {} -- people in the match when the results opened
local leftAt: { [Player]: number } = {} -- os.clock() a player last left the match (PlayAgain cooldown)
-- wave 2 round bookkeeping
type GoalRecord = { Id: number, Team: string, Scorer: Ducks.Duck?, ScorerName: string, Speed: number, Potg: number }
local goalLog: { GoalRecord } = {}
local nextGoalId = 0
local roundId = ""
local roundStartedFor: { [Player]: string } = {} -- player -> round id of their first kickoff
local firstTouchDone: { [Player]: boolean } = {}
local minute2Done = false
local lastAerialTouch: { [Ducks.Duck]: number } = {}
local trickLog: { [Ducks.Duck]: { { Time: number, Count: number } } } = {}
local playAgainVotes: { [Player]: boolean } = {}
local resultsOpen = false

-- Tutorial.luau sets this; in Tutorial mode a goal calls it instead of ending a loop round
Match.OnTutorialGoal = nil :: ((sign: number) -> ())?
Match.OnTutorialTouch = nil :: ((duck: Ducks.Duck) -> ())?

local function setState(name: string)
	state:SetAttribute("State", name)
end

local function updateJumbotron()
	local label = jumbotron
	if not label then
		return
	end
	local clock = state:GetAttribute("Clock")
	local secs = if type(clock) == "number" then clock else 0
	local ot = state:GetAttribute("Overtime") == true
	local timeText = string.format("%s%d:%02d", if ot then "+" else "", secs // 60, secs % 60)
	label.Text = string.format(
		'<font color="#5aa0ff">BLUE %d</font>   %s   <font color="#ff6464">%d RED</font>',
		score.Blue,
		timeText,
		score.Red
	)
end

local function publishScore()
	state:SetAttribute("ScoreBlue", score.Blue)
	state:SetAttribute("ScoreRed", score.Red)
	updateJumbotron()
end

local function addStat(duck: Ducks.Duck, stat: string, amount: number)
	local v = duck.Model:GetAttribute(stat)
	duck.Model:SetAttribute(stat, (if type(v) == "number" then v else 0) + amount)
end

local function feed(duck: Ducks.Duck, kind: string, detail: string, points: number)
	feedRemote:FireAllClients(Ducks.label(duck), duck.Team, kind, detail, points)
end

----------------------------------------------------------------------------------------------------
-- Teams and bots
----------------------------------------------------------------------------------------------------

local function usedNames(): { [string]: boolean }
	local used = {}
	for _, d in Ducks.List do
		used[d.Name] = true
	end
	return used
end

-- Bots and Ranked both put every person on Blue against bots
local function vsBots(): boolean
	return mode.Kind == "Bots" or mode.Kind == "Ranked"
end

local function matchHumans(): { Player }
	local list = {}
	for _, d in Ducks.List do
		if d.Player then
			table.insert(list, d.Player)
		end
	end
	return list
end

-- Ranked: a bot's skill follows the highest human tier (opponent overrides from Config.Ranked)
local function rankedSkill(duck: Ducks.Duck)
	local tier = Ranked.skillsFor(matchHumans())
	local m = duck.Model
	if duck.Team == "Red" then
		m:SetAttribute("Skill", tier.Opponents)
		m:SetAttribute("ReactionDelay", tier.ReactionDelay)
		m:SetAttribute("Mistake", tier.Mistake)
	else
		m:SetAttribute("Skill", tier.Teammates)
		m:SetAttribute("ReactionDelay", nil)
		m:SetAttribute("Mistake", nil)
	end
end

local function applyRankedSkills()
	if mode.Kind ~= "Ranked" then
		return
	end
	local tier = Ranked.skillsFor(matchHumans())
	mode.Difficulty = tier.Id
	state:SetAttribute("Difficulty", tier.Id)
	Analytics.setMode(mode.Kind, mode.Difficulty)
	for _, d in Ducks.List do
		if d.IsBot then
			rankedSkill(d)
		end
	end
end

-- Bot teammates in a bots game: easier while a new player is here, so the kid scores the goals.
local function teammateSkill(): string
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("NewPlayer") == true then
			return Config.Session.NewPlayerTeammates
		end
	end
	return Config.Session.TeammateDifficulty
end

local function spawnBot(team: string, slot: number): Ducks.Duck
	local used = usedNames()
	local name = "Duck"
	local pool = table.clone(Config.Bots.Names)
	while #pool > 0 do
		local pick = table.remove(pool, rng:NextInteger(1, #pool)) :: string
		if not used[pick] then
			name = pick
			break
		end
	end
	local duck = Ducks.spawn(team, name, slot, nil, Shop.botLook())
	-- skill preset for Bots.luau
	local skill = Config.Session.OnlineDifficulty
	if mode.Kind == "Bots" then
		skill = if team == "Red" then mode.Difficulty else teammateSkill()
	end
	duck.Model:SetAttribute("Skill", skill)
	if mode.Kind == "Ranked" then
		rankedSkill(duck)
	end
	return duck
end

local function slotOwner(team: string, slot: number): Ducks.Duck?
	for _, d in Ducks.List do
		if d.Team == team and d.Slot == slot then
			return d
		end
	end
	return nil
end

local function fillBots()
	if searchPending then
		return -- the search wait fills the spots when it ends
	end
	for _, team in TEAMS do
		for slot = 1, mode.TeamSize do
			if not slotOwner(team, slot) then
				local bot = spawnBot(team, slot)
				local current = state:GetAttribute("State")
				if current == "Playing" or current == "Goal" then
					Ducks.unfreeze(bot)
				end
			end
		end
	end
end

local function humans(team: string): number
	local n = 0
	for _, d in Ducks.List do
		if d.Team == team and d.Player then
			n += 1
		end
	end
	return n
end

local function liveState(): boolean
	local current = state:GetAttribute("State")
	return current == "Playing" or current == "Goal"
end

-- A bot took the place of someone who left: their recent ball touches carry over, so goal and
-- assist credit survive the swap. `shot` is the old duck's lastShot, read before Ducks.remove
-- (whose OnRemoved clears it). (A person replacing a bot does NOT inherit the bot's touches.)
local function handOver(old: Ducks.Duck, new: Ducks.Duck, shot: number?)
	for _, t in touches do
		if t.Duck == old then
			t.Duck = new
			t.Name = new.Name
		end
	end
	lastShot[new] = shot
	lastShot[old] = nil
end

-- Takes a bot's place on `team`. Returns the slot (and the bot it removed), or nil when the team
-- is all people.
local function takeBotSlot(team: string): (number?, Ducks.Duck?)
	for s = 1, mode.TeamSize do
		local d = slotOwner(team, s)
		if d and d.IsBot then
			Ducks.remove(d)
			return s, d
		elseif not d then
			return s, nil
		end
	end
	return nil, nil
end

local function anyHuman(): boolean
	for _, d in Ducks.List do
		if d.Player then
			return true
		end
	end
	return false
end

-- Has this round's clock started (or the round otherwise moved on from a clean kickoff)?
local function roundStarted(): boolean
	local current = state:GetAttribute("State")
	return current == "Playing"
		or current == "Goal"
		or current == "Replay"
		or current == "Results"
		or score.Blue + score.Red > 0
		or state:GetAttribute("Clock") ~= M.Length
		or state:GetAttribute("Overtime") == true
end

-- A person's first kickoff of this round (or joining a round already under way): match funnel,
-- onboarding steps and the ranked up-front loss. Once per player per round.
local function startedRound(player: Player)
	if roundId == "" or roundStartedFor[player] == roundId or mode.Kind == "Tutorial" then
		return
	end
	roundStartedFor[player] = roundId
	firstTouchDone[player] = nil
	Analytics.matchStep(player, "Kickoff")
	local profile = PlayerData.get(player)
	if profile then
		if profile.Stats.Matches == 0 then
			Analytics.onboarding(player, "FirstKickoff")
		elseif profile.Stats.Matches == 1 then
			Analytics.onboarding(player, "SecondMatchStart")
		end
	end
	if mode.Kind == "Ranked" then
		Ranked.matchStarted(player)
	end
end

-- Gives a player a duck on `team` and `slot` (the slot must be free). Used by join and the tutorial.
function Match.spawnPlayerDuck(player: Player, team: string, slot: number): Ducks.Duck
	player:SetAttribute("Team", team)
	local duck = Ducks.spawn(team, player.DisplayName, slot, player, Shop.lookFor(player))
	Shop.onDuckSpawned(duck)
	player:SetAttribute("InMatch", true)
	player:SetAttribute("MatchJoinedAt", os.time()) -- for rewards: time actually in the match
	return duck
end

-- Puts a player into this server's match. Returns false (and a reason) when there's no room.
function Match.join(player: Player): (boolean, string?)
	if Ducks.forPlayer(player) then
		return true, nil
	end
	if mode.Kind == "Tutorial" then
		return false, "tutorial"
	end
	local first = if vsBots()
		then "Blue"
		elseif humans("Blue") <= humans("Red") then "Blue"
		else "Red"
	local team = first
	local wasEmpty = not anyHuman()
	local slot = takeBotSlot(team)
	if not slot then
		-- team full of people: try the other team
		team = if first == "Blue" then "Red" else "Blue"
		slot = takeBotSlot(team)
	end
	if not slot then
		return false, "full"
	end
	local duck = Match.spawnPlayerDuck(player, team, slot)
	-- (the replaced bot's touches stay its own: a removed duck gets no goal credit)
	local away = os.clock() - (leftAt[player] or -math.huge)
	if running and wasEmpty and roundStarted() and (not freshGiven[player.UserId] or away >= M.FreshRejoinGap) then
		-- bots had the pool to themselves: a person joining gets a fresh round (the loop restarts
		-- it) rather than a match that may be nearly over. Someone who left this server's match
		-- less than FreshRejoinGap seconds ago doesn't (a quick leave-and-rejoin doesn't wipe a
		-- losing score).
		freshGiven[player.UserId] = true
		freshRound = true
	end
	if running and liveState() then
		Ducks.unfreeze(duck)
	end
	applyRankedSkills()
	if mode.Kind == "Bots" then
		-- (on a reserved server the bots spawn before the player's NewPlayer attribute is known)
		local mates = teammateSkill()
		for _, d in Ducks.List do
			if d.IsBot and d.Team ~= "Red" then
				d.Model:SetAttribute("Skill", mates)
			end
		end
	end
	if running and liveState() and not freshRound then
		startedRound(player)
	end
	return true, nil
end

-- Takes a player's duck out (back to the home screen, or they left). A bot takes the spot while a
-- match is running.
function Match.leave(player: Player)
	replayDone[player] = nil
	replayWatchers[player] = nil
	cutDone[player] = nil
	playAgainVotes[player] = nil
	if mode.Kind == "Ranked" then
		Ranked.abandon(player) -- left before the end: the up-front loss stands
	end
	roundStartedFor[player] = nil
	for _, d in table.clone(Ducks.List) do
		if d.Player == player or (d.Player == nil and not d.IsBot) then
			local team, slot = d.Team, d.Slot
			local shot = lastShot[d]
			Ducks.remove(d)
			if running and not searchPending and not slotOwner(team, slot) then
				local bot = spawnBot(team, slot)
				handOver(d, bot, shot)
				if liveState() then
					Ducks.unfreeze(bot)
				end
			end
		end
	end
	if player.Parent then
		player:SetAttribute("InMatch", false)
		leftAt[player] = os.clock()
	end
end

local function onPlayerRemoving(player: Player)
	Match.leave(player)
	lastSkip[player] = nil
	firstTouchDone[player] = nil
	leftAt[player] = nil
	resultsVoters[player] = nil
end

----------------------------------------------------------------------------------------------------
-- Per-duck match stats
----------------------------------------------------------------------------------------------------

function Match.addDuckStat(duck: Ducks.Duck, stat: string, n: number)
	if type(n) == "number" and n == n then
		addStat(duck, stat, n)
	end
end

function Match.maxDuckStat(duck: Ducks.Duck, stat: string, value: number)
	if type(value) ~= "number" or value ~= value then
		return
	end
	local v = duck.Model:GetAttribute(stat)
	if type(v) ~= "number" or value > v then
		duck.Model:SetAttribute(stat, value)
	end
end

-- Feel.OnTrick (wired in init.server): count tricks for quests/stats and Play of the Game
function Match.noteTricks(duck: Ducks.Duck, keys: { string }, _points: number)
	if type(keys) ~= "table" or not duck.Model.Parent then
		return
	end
	local n = #keys
	addStat(duck, "Tricks", n)
	if table.find(keys, "HeadDribble") then
		addStat(duck, "HeadDribbles", 1)
	end
	local log = trickLog[duck]
	if not log then
		log = {}
		trickLog[duck] = log
	end
	table.insert(log, { Time = os.clock(), Count = n })
	while #log > 8 do
		table.remove(log, 1)
	end
end

local function recentTricks(duck: Ducks.Duck): number
	local n = 0
	local now = os.clock()
	for _, t in trickLog[duck] or {} do
		if now - t.Time <= AW.Potg.TrickWindow then
			n += t.Count
		end
	end
	return n
end

-- same test as Feel's tricks: the duck's height comes from its owner's client, so a duck with
-- recent speed strikes gets no aerial credit
local function duckAirborne(duck: Ducks.Duck): boolean
	if duck.Player and duck.SpeedStrikes > 0 then
		return false
	end
	local pos = duck.Root.Position
	local floor = math.max(Geo.WaterY, Geo.groundY(pos))
	return pos.Y - Config.Duck.Radius - floor >= Config.Juice.AirHeight
end

-- the last LateWindow seconds of normal time, or any time in overtime
local function lateInMatch(window: number): boolean
	if state:GetAttribute("Overtime") == true then
		return true
	end
	local clock = state:GetAttribute("Clock")
	return type(clock) == "number" and clock <= window
end

----------------------------------------------------------------------------------------------------
-- Touches, shots, saves, goals
----------------------------------------------------------------------------------------------------

local function onTouch(duck: Ducks.Duck, before: Vector3, after: Vector3)
	local tutorialTouch = Match.OnTutorialTouch
	if mode.Kind == "Tutorial" and tutorialTouch then
		tutorialTouch(duck)
	end
	local now = os.clock()
	table.insert(touches, { Duck = duck, Team = duck.Team, Name = duck.Name, Time = now })
	if #touches > 12 then
		table.remove(touches, 1)
	end
	addStat(duck, "Points", P.Touch)
	addStat(duck, "Touches", 1)
	local hitSpeed = after.Magnitude
	Match.maxDuckStat(duck, "TopHit", math.floor(hitSpeed + 0.5))
	if hitSpeed >= Config.Juice.ScreamerSpeed then
		addStat(duck, "Screamers", 1)
	end
	if duckAirborne(duck) then
		addStat(duck, "Aerials", 1)
		lastAerialTouch[duck] = now
	end
	local p = duck.Player
	if p and not firstTouchDone[p] and mode.Kind ~= "Tutorial" then
		firstTouchDone[p] = true
		Analytics.matchStep(p, "FirstTouch")
	end
	local team = Config.Teams[duck.Team]
	local root = Ball.Root
	if not root then
		return
	end
	local pos = root.Position
	-- save: the ball was going into our goal and now isn't
	if Ball.headingInto(team.Sign, pos, before, P.ShotLookahead) and not Ball.headingInto(team.Sign, pos, after, P.ShotLookahead) then
		addStat(duck, "Saves", 1)
		addStat(duck, "Points", P.Save)
		if lateInMatch(AW.LateWindow) then
			duck.Model:SetAttribute("LateAct", 1)
		end
		feed(duck, "SAVE", "", P.Save)
		local cb = Match.OnTouched
		if cb then
			cb(duck, before, after, "save")
		end
		return
	end
	-- shot: now heading into their goal, and it wasn't before
	local attackSign = -team.Sign
	if
		now - (lastShot[duck] or 0) > 1
		and Ball.headingInto(attackSign, pos, after, P.ShotLookahead)
		and not Ball.headingInto(attackSign, pos, before, P.ShotLookahead)
	then
		lastShot[duck] = now
		addStat(duck, "Shots", 1)
		addStat(duck, "Points", P.Shot)
		feed(duck, "SHOT", string.format("%d km/h [predicted]", math.floor(after.Magnitude + 0.5)), P.Shot)
		local cb = Match.OnTouched
		if cb then
			cb(duck, before, after, "shot")
		end
		return
	end
	local cb = Match.OnTouched
	if cb then
		cb(duck, before, after, "touch")
	end
end

local function awardGoal(goalSign: number): (string?, Model?)
	local root = Ball.Root
	local speed = if root then root.AssemblyLinearVelocity.Magnitude else 0
	local pos = if root then root.Position else Vector3.zero
	-- the goal at sign -1 is Blue's, so a ball in it scores for Red
	local scoring = if goalSign < 0 then "Red" else "Blue"
	score[scoring] += 1
	publishScore()

	local scorer: Touch? = nil
	local assist: Touch? = nil
	for i = #touches, 1, -1 do
		local t = touches[i]
		-- (a duck that left with no replacement is skipped: credit walks back to a live toucher)
		if t.Team == scoring and t.Duck.Model.Parent then
			if not scorer then
				scorer = t
			elseif t.Duck ~= scorer.Duck and scorer.Time - t.Time <= P.AssistWindow then
				assist = t
				break
			end
		end
	end
	local scorerName = "Own goal"
	local assistName = ""
	local buzzer = state:GetAttribute("Buzzer") == true
	local overtime = state:GetAttribute("Overtime") == true
	if scorer and scorer.Duck.Model.Parent then
		scorerName = Ducks.label(scorer.Duck)
		addStat(scorer.Duck, "Goals", 1)
		addStat(scorer.Duck, "Points", P.Goal)
		feed(scorer.Duck, "GOAL", string.format("%d km/h", math.floor(speed + 0.5)), P.Goal)
		-- clutch: a buzzer-beater, an overtime winner, or an equaliser in the last ClutchWindow s
		local equaliser = score.Blue == score.Red and lateInMatch(AW.ClutchWindow)
		if buzzer or overtime or equaliser then
			addStat(scorer.Duck, "LateGoal", 1)
		end
		if lateInMatch(AW.LateWindow) then
			scorer.Duck.Model:SetAttribute("LateAct", 1)
		end
	end
	if assist and assist.Duck.Model.Parent then
		assistName = Ducks.label(assist.Duck)
		addStat(assist.Duck, "Assists", 1)
		addStat(assist.Duck, "Points", P.Assist)
		feed(assist.Duck, "ASSIST", "", P.Assist)
	end
	-- the scorer's celebration cutscene (Config.Cutscene), announced just before the goal so every
	-- client knows the banner is short and what to stage
	local celebration: string? = nil
	local scorerDuck = if scorer and scorer.Duck.Model.Parent then scorer.Duck else nil
	local party = scorerDuck ~= nil and (M.RivalBotCutscene or scorerDuck.Player ~= nil or humans(scoring) > 0)
	if scorerDuck and party and Config.Cutscene.Enabled then
		local id = scorerDuck.Model:GetAttribute("Celebration")
		if type(id) == "string" and Config.Cutscene.Moves[id] ~= nil then
			celebration = id
			local mates: { Model } = {}
			local foes: { Model } = {}
			for _, d in Ducks.List do
				if d ~= scorerDuck and d.Model.Parent then
					table.insert(if d.Team == scoring then mates else foes, d.Model)
				end
			end
			cutsceneRemote:FireAllClients(id, scorerDuck.Model, mates, foes, goalSign, scoring, M.GoalBanner)
		end
	end
	nextGoalId += 1
	local goalId = nextGoalId
	goalRemote:FireAllClients(scoring, scorerName, assistName, math.floor(speed + 0.5), pos, goalId)
	-- the scorer's dunk explosion (shop cosmetic), drawn by every client during the celebration
	Shop.celebrate(if scorer and scorer.Duck.Model.Parent then scorer.Duck else nil, goalSign, scoring)
	local cb = Match.OnGoalScored
	if cb then
		cb(
			scoring,
			if scorer and scorer.Duck.Model.Parent then scorer.Duck else nil,
			if assist and assist.Duck.Model.Parent then assist.Duck else nil,
			speed,
			touches
		)
	end
	-- Play of the Game score (after Feel has credited this goal's tricks)
	local potg = speed
	if scorerDuck then
		local PG = AW.Potg
		potg += PG.PerTrick * recentTricks(scorerDuck)
		if buzzer then
			potg += PG.Buzzer
		end
		if overtime then
			potg += PG.OvertimeWinner
		end
		if os.clock() - (lastAerialTouch[scorerDuck] or -math.huge) <= PG.TrickWindow then
			potg += PG.Aerial
		end
	end
	table.insert(goalLog, {
		Id = goalId,
		Team = scoring,
		Scorer = scorerDuck,
		ScorerName = scorerName,
		Speed = math.floor(speed + 0.5),
		Potg = potg,
	})
	return celebration, if scorerDuck then scorerDuck.Model else nil
end

----------------------------------------------------------------------------------------------------
-- Flow
----------------------------------------------------------------------------------------------------

local function kickoff()
	table.clear(touches)
	pendingGoal = nil
	Ball.reset(rng:NextInteger(1, #Config.Colors.BallPanels))
	Ducks.placeAll()
	setState("Countdown")
	for n = M.CountdownTime, 1, -1 do
		state:SetAttribute("Countdown", n)
		task.wait(1)
	end
	state:SetAttribute("Countdown", 0)
	Ducks.unfreezeAll()
	Ball.release()
	setState("Playing")
end

-- Buzzer-beater: is the ball in the air, or flying at a goal mouth? (Config.Match.Buzzer)
local function ballStillLive(): boolean
	local root = Ball.Root
	if not root then
		return false
	end
	local B = M.Buzzer
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local floor = math.max(Geo.WaterY, Geo.groundY(pos))
	if pos.Y - Config.Ball.Radius - floor > B.AirborneHeight then
		return true
	end
	for _, sign in { -1, 1 } do
		local toGoal = Geo.goalTarget(sign) - pos
		local d = toGoal.Magnitude
		if d <= B.NearGoal and d > 0 and vel:Dot(toGoal / d) >= B.TowardSpeed then
			return true
		end
	end
	return false
end

-- At 0:00 with the ball still live: play on until it lands (LandGrace), a goal, or MaxTime.
-- Returns "goal", "restart" or "time". The Buzzer attribute stays set for a goal (Feel reads it in
-- OnGoalScored; the loop clears it after the goal sequence).
local function buzzerTime(): string
	state:SetAttribute("Buzzer", true)
	local start = os.clock()
	local dead = 0
	local last = start
	while os.clock() - start < M.Buzzer.MaxTime do
		task.wait(0.05)
		if pendingGoal then
			return "goal"
		end
		if freshRound then
			state:SetAttribute("Buzzer", false)
			return "restart"
		end
		local now = os.clock()
		if ballStillLive() then
			dead = 0
		else
			dead += now - last
			if dead >= M.Buzzer.LandGrace then
				break
			end
		end
		last = now
	end
	state:SetAttribute("Buzzer", false)
	return "time"
end

local function logMinute2()
	if minute2Done then
		return
	end
	minute2Done = true
	for _, p in matchHumans() do
		Analytics.matchStep(p, "Minute2")
	end
end

-- Runs the clock until a goal or time-up. Returns "goal" or "time".
local function play(): string
	local overtime = state:GetAttribute("Overtime") == true
	local last = os.clock()
	local acc = 0
	while true do
		task.wait(0.05)
		if pendingGoal then
			return "goal"
		end
		if freshRound then
			return "restart"
		end
		local now = os.clock()
		acc += now - last
		last = now
		while acc >= 1 do
			acc -= 1
			local clock = state:GetAttribute("Clock")
			local c = if type(clock) == "number" then clock else 0
			if overtime then
				state:SetAttribute("Clock", c + 1)
				-- golden-goal overtime doesn't run for ever: after OvertimeMax it ends as a draw
				if M.OvertimeMax > 0 and c + 1 >= M.OvertimeMax then
					updateJumbotron()
					return "time"
				end
			else
				c = math.max(0, c - 1)
				state:SetAttribute("Clock", c)
				if M.Length - c >= Config.Analytics.Minute2At then
					logMinute2()
				end
				if c <= 0 then
					updateJumbotron()
					if ballStillLive() then
						return buzzerTime()
					end
					return "time"
				end
			end
			updateJumbotron()
		end
	end
end

-- Skip votes. Only the people who had a duck when the goal went in vote (bots don't; anyone who
-- joined after has nothing to watch). A phase ends once MORE than SkipShare of them are done:
-- skipped, watched the replay to the end, or (replay phase only) set to skip automatically
-- (AutoSkipReplay): the scorer's celebration is for everyone, so it never counts there.
local function voteCount(done: { [Player]: boolean }): (number, number)
	local autoYes = done == replayDone
	local n, yes = 0, 0
	for p in replayWatchers do
		if p.Parent then
			n += 1
			if done[p] or (autoYes and p:GetAttribute("AutoSkipReplay") == true) then
				yes += 1
			end
		end
	end
	local need = math.min(n, math.floor(n * M.SkipShare) + 1)
	return yes, need
end

-- publishes the open phase's count for the HUD's skip pill; true when the majority is reached
local function majority(done: { [Player]: boolean }): boolean
	local yes, need = voteCount(done)
	state:SetAttribute("SkipVotes", yes)
	state:SetAttribute("SkipNeeded", need)
	return yes >= need
end

-- A skip vote (or "done with the replay"). `phase` is "Celebrate" or "Replay" (anything else counts
-- as "Replay"); a vote only counts for the phase that is open, once per player per phase, and
-- requests faster than SkipCooldown are dropped.
local function onSkipReplay(player: Player, phase: unknown)
	local now = os.clock()
	if now - (lastSkip[player] or -math.huge) < Config.Replay.SkipCooldown then
		return
	end
	lastSkip[player] = now
	if not replayWatchers[player] then
		return
	end
	if phase == "Celebrate" then
		if cutOpen and not cutDone[player] then
			cutDone[player] = true
			if M.SkipBoth and replayOpen then
				replayDone[player] = true
			end
			majority(cutDone)
		end
	elseif replayOpen and not replayDone[player] then
		replayDone[player] = true
		if state:GetAttribute("State") == "Replay" then
			majority(replayDone)
		end
	end
end

-- After the goal banner: every client plays the scorer's celebration (local clones, GoalCutscene).
-- The match stays in State "Goal" with the Match attribute Cutscene set to the celebration's id; the
-- phase ends after the move's Length or as soon as a majority skips.
local function celebrate(id: string)
	local move = Config.Cutscene.Moves[id]
	if not move then
		return
	end
	table.clear(cutDone)
	cutOpen = true
	state:SetAttribute("Cutscene", id)
	majority(cutDone)
	local length = CutsceneTime.realLength(move) + Config.Cutscene.EndSlack -- slow motion included
	local start = os.clock()
	while os.clock() - start < length do
		task.wait(0.1)
		if majority(cutDone) then
			break
		end
	end
	cutOpen = false
	table.clear(cutDone)
	state:SetAttribute("SkipVotes", 0)
	state:SetAttribute("SkipNeeded", 0)
	state:SetAttribute("Cutscene", "")
end

-- After the DUNCK banner and the white flash: clients play the goal replay. The ducks wait on their
-- kickoff spots (the ball stays in the funnel) and the clock is stopped; the phase ends after
-- ReplayTime or as soon as a majority of the players is done with it.
local function replay()
	-- (already skipped by a majority, e.g. SkipBoth presses during the celebration: no Replay phase)
	if Config.Replay.Enabled and M.ReplayTime > 0 and not (M.SkipBoth and majority(replayDone)) then
		majority(replayDone)
		setState("Replay")
		Ducks.placeAll()
		local start = os.clock()
		while os.clock() - start < M.ReplayTime do
			task.wait(0.1)
			if majority(replayDone) then
				break
			end
		end
	end
	replayOpen = false
	table.clear(replayDone)
	state:SetAttribute("SkipVotes", 0)
	state:SetAttribute("SkipNeeded", 0)
	table.clear(replayWatchers)
end

local function resetStats()
	for _, d in Ducks.List do
		for _, stat in MATCH_STATS do
			d.Model:SetAttribute(stat, 0)
		end
		Ducks.resetActivity(d)
	end
	table.clear(lastShot)
	-- a new round: id, goal log, Golden Ball and mood
	table.clear(goalLog)
	table.clear(trickLog)
	table.clear(lastAerialTouch)
	table.clear(firstTouchDone)
	minute2Done = false
	roundId = HttpService:GenerateGUID(false)
	Analytics.setMatchId(roundId)
	local golden = Events.isGolden()
	state:SetAttribute("Golden", golden)
	state:SetAttribute("Mood", Events.pickMood(golden))
	state:SetAttribute("Buzzer", false)
	applyRankedSkills()
	score.Blue, score.Red = 0, 0
	state:SetAttribute("Overtime", false)
	state:SetAttribute("Clock", M.Length)
	state:SetAttribute("Winner", "")
	publishScore()
end

-- The goal that won it: the winning team's goal that put them past the loser's final score.
local function winningGoal(winner: string): GoalRecord?
	if winner == "Draw" then
		return nil
	end
	local loser = if winner == "Blue" then "Red" else "Blue"
	local need = score[loser] + 1
	local count = 0
	for _, g in goalLog do
		if g.Team == winner then
			count += 1
			if count == need then
				return g
			end
		end
	end
	return nil
end

-- After the match-end saves (or SaveWait): the toasts. Rewards are already in the profiles.
local function sendResults(payload: { [string]: any }, rewards: { [Player]: { [string]: any } }, progress: { [Player]: Progression.Result })
	local pending = 0
	for _, p in matchHumans() do
		if rewards[p] or progress[p] or PlayerData.isSaveable(p) then
			pending += 1
			task.spawn(function()
				PlayerData.saveNow(p)
				pending -= 1
			end)
		end
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < Config.Progression.SaveWait do
		task.wait(0.1)
	end
	for p, r in rewards do
		Shop.sendReward(p, r)
	end
	for p, r in progress do
		Progression.flush(p, r)
	end
	awardsRemote:FireAllClients(payload)
end

local function results()
	Ducks.freezeAll()
	Ball.hold()
	table.clear(playAgainVotes)
	-- only the people in the match when it ended vote on PLAY AGAIN (someone who joins during the
	-- results has no results screen and no button, and used to hold everyone until the timer ran out)
	table.clear(resultsVoters)
	for _, p in matchHumans() do
		resultsVoters[p] = true
	end
	resultsOpen = true
	state:SetAttribute("ResultsEndsAt", workspace:GetServerTimeNow() + M.ResultsTime)
	setState("Results")
	local winner = if score.Blue > score.Red then "Blue" elseif score.Red > score.Blue then "Red" else "Draw"
	state:SetAttribute("Winner", winner)
	-- MVP: top score across both teams
	local mvp: Ducks.Duck? = nil
	local best = -1
	for _, d in Ducks.List do
		local pts = d.Model:GetAttribute("Points")
		local v = if type(pts) == "number" then pts else 0
		if v > best then
			best = v
			mvp = d
		end
	end
	endRemote:FireAllClients(winner, if mvp then mvp.Name else "")

	-- Play of the Game: the best goal (clients play their kept clip of it)
	local potg: GoalRecord? = nil
	for _, g in goalLog do
		if not potg or g.Potg > potg.Potg then
			potg = g
		end
	end
	if potg then
		potgRemote:FireAllClients(potg.Id, potg.ScorerName, potg.Speed)
	end

	-- awards and highlights (everyone gets at least one award)
	local margin = math.abs(score.Blue - score.Red)
	local winGoal = winningGoal(winner)
	local winnerScorer = if winGoal then winGoal.Scorer else nil
	if winnerScorer and winnerScorer.Model.Parent then
		addStat(winnerScorer, "LateGoal", 1) -- "scored the winner" is clutch too
	end
	local careerGoals: { [Ducks.Duck]: number } = {}
	for _, d in Ducks.List do
		local profile = if d.Player then PlayerData.get(d.Player) else nil
		if profile then
			careerGoals[d] = profile.Stats.Goals
		end
	end
	local cards = Awards.compute(Ducks.List, {
		Winner = winner,
		Margin = margin,
		WinnerScorer = winnerScorer,
		CareerGoals = careerGoals,
	})

	-- Bread and the chest (bot games pay less on easier levels; Ranked pays Hard scale)
	local scales = Config.Shop.Rewards.BotDifficultyScale
	local scale = if mode.Kind == "Bots"
		then scales[mode.Difficulty] or 1
		elseif mode.Kind == "Ranked" then scales[Config.Ranked.PayScale] or 1
		else 1
	local golden = state:GetAttribute("Golden") == true
	local rewards = Shop.rewardMatch(winner, mvp, scale, golden)

	-- XP, quests, streak, collection, ranked points
	local progress: { [Player]: Progression.Result } = {}
	local rows = {}
	for _, d in Ducks.List do
		local p = d.Player
		local card = cards[d]
		local row: { [string]: any } = {
			Name = d.Name,
			UserId = if p then p.UserId else nil,
			Team = d.Team,
			IsBot = d.IsBot,
			Awards = card.Awards,
			Text = card.Text,
			Highlight = card.Highlight,
			Xp = 0,
		}
		if p then
			local earns, winBonus = Shop.eligible(d)
			local won = d.Team == winner
			if earns then
				local r = Progression.matchEnd(p, d, { Won = won and winBonus, AwardCount = #card.Awards, Golden = golden })
				progress[p] = r
				row.Xp = r.Xp
			end
			if mode.Kind == "Ranked" then
				local delta, tierUp = Ranked.matchFinished(p, won, margin, d == mvp, earns, winner == "Draw")
				row.RankDelta = delta
				row.RankTier = p:GetAttribute("RankTier")
				row.TierUp = tierUp
			end
			Analytics.matchStep(p, "FullTime")
			local goals = d.Model:GetAttribute("Goals")
			Analytics.event("MatchEnd", p, if type(goals) == "number" then goals else 0)
			local profile = PlayerData.get(p)
			if earns and profile and profile.Stats.Matches == 1 then
				Analytics.onboarding(p, "FirstMatchEnd")
			end
		end
		table.insert(rows, row)
	end
	local payload = {
		Players = rows,
		Winner = winner,
		Mvp = if mvp then mvp.Name else "",
		ScoreBlue = score.Blue,
		ScoreRed = score.Red,
		Golden = golden,
		PotgGoalId = if potg then potg.Id else nil,
	}
	-- saved before any toast
	task.spawn(sendResults, payload, rewards, progress)
end

-- Lobby "PlayAgain" (Session): one vote per human in the match; results end early once all voted.
-- A player without a duck (watching from home) is put into the match instead.
function Match.votePlayAgain(player: Player)
	if not Ducks.forPlayer(player) then
		-- (the same rejoin cooldown as the home screen's Play: no leave/rejoin score wipes)
		local since = os.clock() - (leftAt[player] or -math.huge)
		if running and since >= Config.Session.RejoinCooldown then
			Match.join(player)
		end
		return
	end
	if not resultsOpen then
		return
	end
	playAgainVotes[player] = true
	Analytics.matchStep(player, "PlayAgain")
end

local function everyoneVoted(): boolean
	local humans = {}
	for _, p in matchHumans() do
		if resultsVoters[p] then
			table.insert(humans, p)
		end
	end
	if #humans == 0 then
		return false
	end
	for _, p in humans do
		if not playAgainVotes[p] then
			return false
		end
	end
	return true
end

function Match.matchId(): string
	return roundId
end

-- The whole goal sequence: hold the ball, DUNCK banner, the scorer's celebration cutscene (when
-- there is a scorer), then the goal replay (the Replay phase); both have skip votes. Yields until
-- it's over. The tutorial calls it too.
function Match.scoreGoal(sign: number)
	-- (the ball is already being swallowed: Ball.OnGoal started it)
	-- votes are open from the goal: a client may finish its replay just as the server's
	-- Replay phase starts
	table.clear(replayDone)
	table.clear(replayWatchers)
	for _, d in Ducks.List do
		local p = d.Player
		if p then
			replayWatchers[p] = true
		end
	end
	replayOpen = true
	setState("Goal")
	local celebration, scorerModel = awardGoal(sign)
	if celebration then
		task.wait(M.GoalBanner)
		-- (a scorer who left during the banner has nothing to stage: straight to the replay)
		if scorerModel and scorerModel.Parent then
			celebrate(celebration)
		end
	else
		task.wait(M.GoalCelebration)
	end
	replay()
end

-- A fresh round was asked for (Match.join): clear the flag and reset the score and clock.
local function takeFresh(): boolean
	if not freshRound then
		return false
	end
	freshRound = false
	resetStats()
	return true
end

-- A matchmade online match's first round: wait for the first person, then up to SearchTime seconds
-- (State "Searching", SearchEnds = server time it ends) for more, then bots fill the empty spots.
local function searchForPlayers()
	-- a fresh scoreboard while people gather (not the last match's clock and score)
	score.Blue, score.Red = 0, 0
	state:SetAttribute("Overtime", false)
	state:SetAttribute("Clock", M.Length)
	publishScore()
	setState("Waiting")
	while not anyHuman() do
		task.wait(0.25)
	end
	local ends = workspace:GetServerTimeNow() + Config.Online.SearchTime
	state:SetAttribute("SearchEnds", ends)
	setState("Searching")
	while workspace:GetServerTimeNow() < ends and #matchHumans() < mode.TeamSize * 2 do
		task.wait(0.1)
	end
	searchPending = false
	state:SetAttribute("SearchEnds", 0)
	fillBots()
end

local function loop()
	while true do
		if searchPending then
			searchForPlayers()
		end
		if vsBots() and not anyHuman() then
			-- a bot game waits for its first person's duck (their profile may still be loading):
			-- the clock doesn't run for an empty pool. Squad mates arriving later just join in.
			setState("Waiting")
			while not anyHuman() do
				task.wait(0.25)
			end
		end
		freshRound = false
		resetStats()
		local over = false
		while not over do
			kickoff()
			takeFresh() -- joined during the countdown: the clock starts full
			for _, p in matchHumans() do
				startedRound(p)
			end
			local result = play()
			if result == "restart" then
				takeFresh() -- back to a fresh kickoff with a clean score and clock
			elseif result == "goal" then
				local sign = pendingGoal
				if sign then
					Match.scoreGoal(sign)
				end
				local mercy = M.MercyGoals > 0 and math.abs(score.Blue - score.Red) >= M.MercyGoals
				-- (a buzzer-beater: Feel has read Buzzer in OnGoalScored; it ends here)
				local buzzerGoal = state:GetAttribute("Buzzer") == true
				state:SetAttribute("Buzzer", false)
				local clock = state:GetAttribute("Clock")
				local timeUp = state:GetAttribute("Overtime") ~= true and (buzzerGoal or (type(clock) == "number" and clock <= 0))
				-- someone arrived during the goal: takeFresh resets, and the next kickoff starts a new round
				if takeFresh() then
					over = false
				elseif state:GetAttribute("Overtime") == true or mercy then
					over = true
				elseif timeUp then
					-- the goal came at 0:00: a tie goes to golden-goal overtime, else it's over
					if score.Blue == score.Red then
						state:SetAttribute("Overtime", true)
						state:SetAttribute("Clock", 0)
					else
						over = true
					end
				end
			else
				-- time up: a tie goes to golden-goal overtime; overtime running out is a draw
				if score.Blue == score.Red and state:GetAttribute("Overtime") ~= true then
					state:SetAttribute("Overtime", true)
					state:SetAttribute("Clock", 0)
				else
					over = true
				end
			end
		end
		results()
		local shown = os.clock()
		while os.clock() - shown < M.ResultsTime and not freshRound and not everyoneVoted() do
			task.wait(0.1)
		end
		resultsOpen = false
		table.clear(playAgainVotes)
	end
end

function Match.kind(): string
	return mode.Kind
end

function Match.difficulty(): string
	return mode.Difficulty
end

-- Ducks a side in this match (1, 2 or 3).
function Match.teamSize(): number
	return mode.TeamSize
end

-- Is this a matchmade online match (it searched for people before its bots)?
function Match.isSearch(): boolean
	return mode.Search
end

-- People with a duck in this match.
function Match.humanCount(): number
	return #matchHumans()
end

-- Does this online match still take new people? While it waits or searches, and for the first
-- Config.Online.LateJoin seconds of each round's clock (not in overtime or at the results).
function Match.joinOpen(): boolean
	if not running or mode.Kind ~= "Online" then
		return false
	end
	local current = state:GetAttribute("State")
	if current == "Waiting" or current == "Searching" then
		return true
	end
	if current == "Results" or state:GetAttribute("Overtime") == true then
		return false
	end
	local clock = state:GetAttribute("Clock")
	local elapsed = M.Length - (if type(clock) == "number" then clock else 0)
	return elapsed < Config.Online.LateJoin
end

-- A valid team size from anything (falls back to the default).
function Match.sizeOf(v: unknown): number
	if type(v) == "number" and table.find(M.Sizes, v) then
		return v
	end
	return M.TeamSize
end

function Match.setState(name: string)
	setState(name)
end

function Match.resetScore()
	resetStats()
end

-- Sets the mode for the next Match.begin. Unknown difficulties fall back to the default. `size` is
-- the ducks a side (Ranked always plays Config.Match.TeamSize); `search` makes an Online match wait
-- for people before its bots fill in (matchmade online matches).
function Match.configure(kind: string, difficulty: string?, size: number?, search: boolean?)
	mode.Kind = kind
	mode.TeamSize = if kind == "Ranked" then M.TeamSize else Match.sizeOf(size)
	mode.Search = kind == "Online" and search == true
	Ducks.TeamSize = mode.TeamSize
	state:SetAttribute("TeamSize", mode.TeamSize)
	local d = difficulty or Config.Session.DefaultDifficulty
	if not table.find(Config.Difficulty.Order, d) then
		d = Config.Session.DefaultDifficulty
	end
	mode.Difficulty = if kind == "Online" then Config.Session.OnlineDifficulty
		elseif kind == "Ranked" then Config.Ranked.Tiers[1].Id -- set from the humans' tier each round
		else d
	state:SetAttribute("Kind", kind)
	state:SetAttribute("Difficulty", mode.Difficulty)
	Analytics.setMode(kind, mode.Difficulty)
end

-- Stops the match loop and clears every duck (people go back to having none). Used when the server
-- switches mode in place (Studio, or a failed teleport with one person on the server).
function Match.stop()
	local t = loopThread
	loopThread = nil
	running = false
	if t and coroutine.status(t) ~= "dead" and t ~= coroutine.running() then
		task.cancel(t)
	end
	pendingGoal = nil
	searchPending = false
	state:SetAttribute("SearchEnds", 0)
	replayOpen = false
	resultsOpen = false
	table.clear(replayDone)
	table.clear(replayWatchers)
	cutOpen = false
	table.clear(cutDone)
	state:SetAttribute("SkipVotes", 0)
	state:SetAttribute("SkipNeeded", 0)
	state:SetAttribute("Cutscene", "")
	table.clear(touches)
	table.clear(playAgainVotes)
	state:SetAttribute("Buzzer", false)
	for _, d in table.clone(Ducks.List) do
		local owner = d.Player
		if owner and mode.Kind == "Ranked" then
			Ranked.abandon(owner)
		end
		local p = d.Player
		Ducks.remove(d)
		if p and p.Parent then
			p:SetAttribute("InMatch", false)
		end
	end
	Ball.reset()
	setState("Waiting")
end

-- Fills empty spots with bots and starts the loop (not in Tutorial mode).
function Match.begin()
	if running or mode.Kind == "Tutorial" then
		return
	end
	running = true
	freshRound = false
	searchPending = mode.Search
	fillBots()
	loopThread = task.spawn(loop)
end

function Match.start(arena: Folder)
	Players.CharacterAutoLoads = false
	state = Instance.new("Configuration")
	state.Name = "Match"
	state:SetAttribute("State", "Waiting")
	state:SetAttribute("Clock", M.Length)
	state:SetAttribute("Countdown", 0)
	state:SetAttribute("Overtime", false)
	state:SetAttribute("ScoreBlue", 0)
	state:SetAttribute("ScoreRed", 0)
	state:SetAttribute("Winner", "")
	state:SetAttribute("TeamSize", M.TeamSize)
	state:SetAttribute("SearchEnds", 0) -- server time a "Searching" online match fills with bots
	state:SetAttribute("Kind", mode.Kind)
	state:SetAttribute("Difficulty", mode.Difficulty)
	state:SetAttribute("Cutscene", "") -- the celebration cutscene playing (Config.Cutscene.Moves id)
	state:SetAttribute("SkipVotes", 0) -- skip votes in the open celebration/replay phase...
	state:SetAttribute("SkipNeeded", 0) -- ...and how many it takes (a majority)
	state:SetAttribute("Buzzer", false)
	state:SetAttribute("Golden", false)
	state:SetAttribute("Mood", "Day")
	state.Parent = ReplicatedStorage

	goalRemote = Net.get(Net.ToClient.Goal)
	feedRemote = Net.get(Net.ToClient.Feed)
	endRemote = Net.get(Net.ToClient.MatchEnd)
	cutsceneRemote = Net.get(Net.ToClient.Cutscene)
	potgRemote = Net.get(Net.Meta.PlayOfGame)
	awardsRemote = Net.get(Net.Meta.Awards)
	Net.get(Net.ToServer.SkipReplay).OnServerEvent:Connect(onSkipReplay)
	local screen = arena:FindFirstChild("Jumbotron", true)
	if screen then
		local label = screen:FindFirstChild("Score", true)
		if label and label:IsA("TextLabel") then
			jumbotron = label
		end
	end

	Ball.OnTouch = onTouch
	Ball.OnCarry = function(duck: Ducks.Duck)
		-- dribbling: the carrier becomes the last toucher again (goal and assist credit, no points)
		-- if someone else brushed the ball meanwhile; already last, nothing changes
		local last = touches[#touches]
		if last and last.Duck == duck then
			return
		end
		table.insert(touches, { Duck = duck, Team = duck.Team, Name = duck.Name, Time = os.clock() })
		if #touches > 12 then
			table.remove(touches, 1)
		end
	end
	Ball.OnGoal = function(sign: number)
		if state:GetAttribute("State") ~= "Playing" or pendingGoal then
			return
		end
		Ball.swallow(sign) -- drawn smoothly down the funnel (a later reset or moveTo ends it)
		if mode.Kind == "Tutorial" then
			local cb = Match.OnTutorialGoal
			if cb then
				cb(sign)
			end
			return
		end
		pendingGoal = sign
	end

	table.insert(Ducks.OnRemoved, function(duck: Ducks.Duck)
		lastShot[duck] = nil
		trickLog[duck] = nil
		lastAerialTouch[duck] = nil
		for _, g in goalLog do
			if g.Scorer == duck then
				g.Scorer = nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Session.start picks the mode and calls Match.begin
end

return Match
