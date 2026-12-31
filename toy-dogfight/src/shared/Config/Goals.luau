--!strict
-- What play earns, and what there is to aim for. Maths: docs/MISSIONS.md section 12 (Pay), the rest docs/DESIGN.md 10 to 12.

-- Everything that can be counted. Services report these with ctx.Goals; ProfileView.stats uses the same names.
export type Event =
	"match" -- finished a battle
	| "op" -- finished a mission, won or not
	| "round" -- finished either
	| "roundWin" -- won either
	| "opWin"
	| "opStar" -- each star at the end of a mission, also ones earned before
	| "opHard" -- won a mission on Hard or Legend
	| "opFriend" -- won a mission with a friend flying too
	| "golden" -- the golden toy was found while they were in the squad
	| "pilot" -- brought a lost pilot home
	-- Not counted but read from the saved missions (Economy.opStats): for medals only, never for a goal of the day
	| "beatToystorm" -- levels of it won, 0 to 3
	| "beatRubberduck"
	| "beatBigbones"
	| "legend" -- operations won on Legend, 0 to 3
	| "allStars" -- stars they have, 0 to 27
	| "win"
	| "down"
	| "assist"
	| "guardDown" -- shoot-down near your own base
	| "battery" -- each one collected
	| "smash" -- a household thing
	| "toy" -- an enemy tank or gun, or the blimp
	| "basePercent" -- each whole percent off their base
	| "power5" -- reached POWER 5
	| "ko" -- your hit finished their base
	| "jobWin" -- your team won a job
	| "drop" -- took a wreck's bundle
	| "special" -- hit an enemy with any special
	| "pickup" -- took any pickup
	| "glue"
	| "prize" -- took the train's firework
	| "dodge" -- rolled off a homing rocket
	| "streak3" -- reached a streak of 3
	| "mvp"
	| "score" -- player score, added at the end of a match

export type GoalDef = {
	id: string,
	text: string, -- %d is the target
	event: Event,
	target: number,
	reward: number, -- parts
	level: number, -- not offered below this pilot level
}

export type MedalDef = { id: string, text: string, event: Event, target: number, reward: number }

-- Three a day and no more, one of each kind. Everything here can be done in missions, and half of it in battles
-- too. Not here: hat tricks (battles only), rolling away from rockets (mission robots hardly ever have one), special hits (only planes count)
local Daily: { [string]: { GoalDef } } = {
	easy = { -- one or two
		{ id = "e_match", text = "Finish %d missions or battles", event = "round", target = 2, reward = 40, level = 1 },
		{ id = "e_battery", text = "Collect %d batteries", event = "battery", target = 80, reward = 40, level = 1 },
		{ id = "e_smash", text = "Smash %d household things", event = "smash", target = 25, reward = 40, level = 1 },
		{ id = "e_toy", text = "Destroy %d enemy targets", event = "toy", target = 5, reward = 40, level = 1 },
	},
	medium = { -- two or three
		{ id = "m_op", text = "Win %d missions", event = "opWin", target = 2, reward = 60, level = 1 },
		{ id = "m_shot", text = "Shoot down %d planes", event = "down", target = 25, reward = 60, level = 1 },
		{ id = "m_stars", text = "Earn %d mission stars", event = "opStar", target = 4, reward = 60, level = 1 },
		{ id = "m_help", text = "Help shoot down %d planes", event = "assist", target = 12, reward = 60, level = 1 },
		{ id = "m_golden", text = "Find %d golden toys", event = "golden", target = 2, reward = 60, level = 1 },
	},
	hard = { -- three or four, or one very good one
		{ id = "h_win", text = "Win %d missions or battles", event = "roundWin", target = 3, reward = 90, level = 1 },
		{ id = "h_stars", text = "Earn %d mission stars", event = "opStar", target = 7, reward = 90, level = 1 },
		{ id = "h_op", text = "Win a mission on Hard or Legend", event = "opHard", target = 1, reward = 90, level = 3 },
	},
}

local Medals: { MedalDef } = {
	{ id = "firstOp", text = "Win your first mission", event = "opWin", target = 1, reward = 20 },
	{ id = "winToystorm", text = "Destroy The Keep", event = "beatToystorm", target = 1, reward = 10 },
	{ id = "winRubberduck", text = "Sink The Black Tide", event = "beatRubberduck", target = 1, reward = 10 },
	{ id = "winBigbones", text = "Beat the T-Rex", event = "beatBigbones", target = 1, reward = 10 },
	{ id = "golden1", text = "Find a golden toy", event = "golden", target = 1, reward = 10 },
	{ id = "friends1", text = "Win a mission with a friend", event = "opFriend", target = 1, reward = 20 },
	{ id = "pilots10", text = "Bring 10 pilots to Mother Duck", event = "pilot", target = 10, reward = 50 },
	{ id = "legend1", text = "Win a mission on Legend", event = "legend", target = 1, reward = 100 },
	{ id = "stars15", text = "Earn 15 mission stars", event = "allStars", target = 15, reward = 50 },
	{ id = "stars27", text = "Earn all 27 mission stars", event = "allStars", target = 27, reward = 300 },
	{ id = "firstDown", text = "Shoot down your first plane", event = "down", target = 1, reward = 10 },
	{ id = "firstKo", text = "Finish off a base in a battle", event = "ko", target = 1, reward = 20 },
	{ id = "firstJob", text = "Win a team job in a battle", event = "jobWin", target = 1, reward = 10 },
	{ id = "firstPrize", text = "Win a battle's train race", event = "prize", target = 1, reward = 20 },
	{ id = "op25", text = "Win 25 missions", event = "opWin", target = 25, reward = 300 },
	{ id = "opHard10", text = "Win 10 missions on Hard or Legend", event = "opHard", target = 10, reward = 400 },
	{ id = "down100", text = "Shoot down 100 planes", event = "down", target = 100, reward = 150 },
	{ id = "down1000", text = "Shoot down 1,000 planes", event = "down", target = 1000, reward = 1000 },
	{ id = "job50", text = "Win 50 team jobs in battles", event = "jobWin", target = 50, reward = 150 },
	{ id = "smash1000", text = "Smash 1,000 household things", event = "smash", target = 1000, reward = 500 },
	{ id = "toy500", text = "Destroy 500 enemy targets", event = "toy", target = 500, reward = 1000 },
	{ id = "dodge25", text = "Roll away from 25 rockets", event = "dodge", target = 25, reward = 200 },
	{ id = "win25", text = "Win 25 battles", event = "win", target = 25, reward = 250 },
	{ id = "mvp10", text = "Be MVP 10 times", event = "mvp", target = 10, reward = 300 },
}

return {
	-- An average match: 45 for playing + 14 downs 28 + 6 assists 12 + 3 toys 6 + 8% base 8 + 2 jobs 12 + moments 6 = 117
	Parts = {
		finish = 30, -- played Match.Seating.lateJoinShare seconds and stayed to the end
		win = 30, -- also for a draw
		down = 2,
		assist = 2,
		toy = 2,
		smash = 0, -- pays in batteries
		basePercent = 1,
		jobWin = 6,
		ko = 6,
		prize = 0, -- the train is a job
		actionCap = 160, -- everything except finish and win; moments and streaks count. Stops farming, almost never reached
	},
	-- The same match: 219
	Xp = {
		finish = 70,
		win = 40,
		down = 5,
		assist = 3,
		toy = 3,
		smash = 0,
		basePercent = 1,
		jobWin = 12,
		ko = 12,
		prize = 0,
		actionCap = 500, -- everything except finish and win: two friends feeding each other downs can't race up levels
	},
	-- Playing with a friend on the server: on finish + win + actions, parts and XP. Same for everyone in the group.
	FriendBonus = 0.1,

	-- XP to go from level n to n + 1 = base + step x (n - 1). Level 2 after the first match, 50 after about 400.
	Level = {
		base = 180,
		step = 62,
		max = 50,
		parts = 25, -- per level up
		partsEvery10 = 150, -- instead, on levels 10, 20, 30, 40, 50
		starXp = 3200, -- after 50: an ace star by your name every 16 matches or so, for ever
		starParts = 150,
	},

	TutorialReward = 40, -- parts

	Daily = Daily,
	DailySlots = { "easy", "medium", "hard" }, -- one of each, the same for the whole UTC day

	-- The welcome gift: once a UTC day, the same after a day or a month away. Nothing to keep up, nothing to lose.
	Gift = 60,

	-- Points earned while flying one plane = player score / `divide`. Kept in stats as "mastery_<planeId>".
	Mastery = {
		divide = 150,
		ranks = { 30, 120, 350, 900, 2000 }, -- about 4, 15, 45, 110, 250 matches with that plane
		names = { "Cadet", "Pilot", "Wing leader", "Ace", "Legend" },
		parts = { 60, 120, 250, 500, 1000 },
		-- Rank 3 and 5 also put a small bronze or gold plate beside the plane's name on the results table
	},

	-- Personal bests in one match, in the order they are shown
	Records = { "score", "downs", "base", "streak", "damage" }, -- base: percent taken off theirs,
	-- Stunt lines (Layout.Secrets): parts once each, outside the match cap. All of them: the look, which is never sold.
	Secrets = { parts = 20, look = "d_explorer" },

	-- Lifetime medals, shown on the profile. Also good for Roblox badges once Syed creates them.
	Medals = Medals,
}
