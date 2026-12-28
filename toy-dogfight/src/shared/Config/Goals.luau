--!strict
-- What play earns, and what there is to aim for. Maths: docs/MISSIONS.md section 12 (Pay), the rest docs/DESIGN.md 10 to 12.

-- Everything that can be counted. Services report these with ctx.Goals; ProfileView.stats uses the same names.
export type Event =
	"match" -- finished a match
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
	| "friendMatch" -- finished a match with a friend or squad mate on the server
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

-- Team jobs (docs/MISSIONS.md section 6) come in stage 2. Until this is true nothing asks for one.
local JOBS = false

local Daily: { [string]: { GoalDef } } = {
	easy = { -- one or two matches
		{ id = "e_match", text = "Finish %d matches", event = "match", target = 2, reward = 40, level = 1 },
		{ id = "e_battery", text = "Collect %d batteries", event = "battery", target = 80, reward = 40, level = 1 },
		{ id = "e_smash", text = "Smash %d household things", event = "smash", target = 25, reward = 40, level = 1 },
		{ id = "e_toy", text = "Pop %d enemy toys", event = "toy", target = 5, reward = 40, level = 1 },
	},
	medium = { -- two or three
		{ id = "m_shot", text = "Shoot down %d planes", event = "down", target = 25, reward = 60, level = 1 },
		{ id = "m_base", text = "Knock %d%% off their base", event = "basePercent", target = 20, reward = 60, level = 1 },
		{ id = "m_help", text = "Help shoot down %d planes", event = "assist", target = 12, reward = 60, level = 1 },
		{ id = "m_special", text = "Land %d special hits", event = "special", target = 12, reward = 60, level = 2 },
	},
	hard = { -- three or four, or one very good one
		{ id = "h_win", text = "Win %d matches", event = "win", target = 2, reward = 90, level = 1 },
		{ id = "h_power", text = "Reach POWER 5, %d times", event = "power5", target = 2, reward = 90, level = 1 },
		{ id = "h_guard", text = "Shoot down %d planes near your base", event = "guardDown", target = 8, reward = 90, level = 3 },
		{ id = "h_streak", text = "Get a hat trick %d times", event = "streak3", target = 4, reward = 90, level = 4 },
		{ id = "h_dodge", text = "Roll away from %d rockets", event = "dodge", target = 4, reward = 90, level = 5 },
	},
}

local Weekly: { [string]: { GoalDef } } = {
	play = {
		{ id = "w_match", text = "Finish %d matches this week", event = "match", target = 12, reward = 200, level = 1 },
		{ id = "w_points", text = "Score %d points this week", event = "score", target = 25000, reward = 200, level = 1 },
	},
	team = {
		{ id = "w_win", text = "Win %d matches this week", event = "win", target = 8, reward = 250, level = 1 },
	},
	skill = {
		{ id = "w_shot", text = "Shoot down %d planes this week", event = "down", target = 150, reward = 300, level = 1 },
		{ id = "w_smash", text = "Smash %d household things this week", event = "smash", target = 180, reward = 300, level = 1 },
	},
	friends = {
		{ id = "w_friends", text = "Finish %d matches with a friend", event = "friendMatch", target = 5, reward = 250, level = 1 },
	},
}

local Medals: { MedalDef } = {
	{ id = "firstDown", text = "Shoot down your first plane", event = "down", target = 1, reward = 10 },
	{ id = "firstKo", text = "Smash a whole base", event = "ko", target = 1, reward = 20 },
	{ id = "down100", text = "Shoot down 100 planes", event = "down", target = 100, reward = 150 },
	{ id = "down1000", text = "Shoot down 1,000 planes", event = "down", target = 1000, reward = 1000 },
	{ id = "smash1000", text = "Smash 1,000 household things", event = "smash", target = 1000, reward = 500 },
	{ id = "toy500", text = "Pop 500 enemy toys", event = "toy", target = 500, reward = 1000 },
	{ id = "dodge25", text = "Roll away from 25 rockets", event = "dodge", target = 25, reward = 200 },
	{ id = "win25", text = "Win 25 matches", event = "win", target = 25, reward = 250 },
	{ id = "mvp10", text = "Be MVP 10 times", event = "mvp", target = 10, reward = 300 },
}

if JOBS then
	table.insert(Daily.medium, { id = "m_job", text = "Win %d team jobs", event = "jobWin", target = 5, reward = 60, level = 1 } :: GoalDef)
	table.insert(
		Weekly.team,
		{ id = "w_job", text = "Win %d team jobs this week", event = "jobWin", target = 22, reward = 250, level = 1 } :: GoalDef
	)
	table.insert(Medals, { id = "firstJob", text = "Win your first team job", event = "jobWin", target = 1, reward = 10 } :: MedalDef)
	table.insert(Medals, { id = "job50", text = "Win 50 team jobs", event = "jobWin", target = 50, reward = 150 } :: MedalDef)
	table.insert(Medals, { id = "firstPrize", text = "Win the train race", event = "prize", target = 1, reward = 20 } :: MedalDef)
end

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
		mvp = 15,
		actionCap = 160, -- everything except finish, win and mvp; moments and streaks count. Stops farming, almost never reached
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
		mvp = 25,
		actionCap = 500, -- everything except finish, win and mvp: two friends feeding each other downs can't race up levels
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

	FirstWin = 50, -- extra parts for the first win of the UTC day
	TutorialReward = 40, -- parts; brings the second plane to about the third match

	Daily = Daily,
	DailySlots = { "easy", "medium", "hard" }, -- one of each, the same for the whole UTC day
	DailyAllBonus = 40, -- parts for claiming all three
	Weekly = Weekly,
	WeeklySlots = { "play", "team", "skill", "friends" },
	WeekResetDay = 1, -- Monday 00:00 UTC. GoalView ids start with "w_"

	-- Claimed on the home screen. Seven days, then it starts again at day 1; streak keeps counting up.
	Streak = {
		parts = { 30, 40, 50, 60, 80, 100, 200 },
		graceDays = 1, -- one missed day never breaks a streak: children do not control their days
		lossDays = 3, -- after longer, step back this many days instead of to zero
	},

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
