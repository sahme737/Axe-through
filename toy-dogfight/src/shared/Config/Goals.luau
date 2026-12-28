--!strict
-- What play earns, and what there is to aim for. Maths: docs/DESIGN.md sections 10 to 12.

-- Everything that can be counted. Services report these with ctx.Goals; ProfileView.stats uses the same names.
export type Event =
	"match" -- finished a match
	| "win"
	| "down"
	| "assist"
	| "guardDown" -- shoot-down near a switch
	| "pass" -- switch pass that moved a room
	| "capture" -- finished a capture
	| "drop" -- grabbed a wreck's parts
	| "special" -- hit an enemy with any special
	| "pickup" -- took any pickup
	| "glue"
	| "prize" -- took the train's firework
	| "dodge" -- rolled off a homing rocket
	| "streak3" -- reached a streak of 3
	| "eventRide" -- spent 1 s inside an active room event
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

local Daily: { [string]: { GoalDef } } = {
	-- Finished within one or two ordinary matches
	easy = {
		{ id = "e_match", text = "Finish %d matches", event = "match", target = 2, reward = 40, level = 1 },
		{ id = "e_pickup", text = "Grab %d pickups", event = "pickup", target = 8, reward = 40, level = 1 },
		{ id = "e_pass", text = "Fly through %d light switches", event = "pass", target = 6, reward = 40, level = 1 },
		{ id = "e_drop", text = "Collect parts from %d wrecks", event = "drop", target = 5, reward = 40, level = 1 },
	},
	-- Two or three matches
	medium = {
		{ id = "m_down", text = "Shoot down %d planes", event = "down", target = 10, reward = 60, level = 1 },
		{ id = "m_capture", text = "Turn %d rooms your color", event = "capture", target = 5, reward = 60, level = 1 },
		{ id = "m_assist", text = "Help shoot down %d planes", event = "assist", target = 7, reward = 60, level = 1 },
		{ id = "m_special", text = "Land %d special hits", event = "special", target = 8, reward = 60, level = 2 },
		{ id = "m_event", text = "Ride the steam, fan or gust %d times", event = "eventRide", target = 6, reward = 60, level = 2 },
	},
	-- Three to four matches, or one very good one
	hard = {
		{ id = "h_win", text = "Win %d matches", event = "win", target = 2, reward = 90, level = 1 },
		{ id = "h_guard", text = "Shoot down %d planes near a switch", event = "guardDown", target = 5, reward = 90, level = 3 },
		{ id = "h_prize", text = "Win the train race %d times", event = "prize", target = 2, reward = 90, level = 3 },
		{ id = "h_streak", text = "Get a hat trick %d times", event = "streak3", target = 2, reward = 90, level = 4 },
		{ id = "h_dodge", text = "Roll away from %d rockets", event = "dodge", target = 4, reward = 90, level = 5 },
	},
}

-- One from each group per week, for people who play on three or more days
local Weekly: { [string]: { GoalDef } } = {
	play = {
		{ id = "w_match", text = "Finish %d matches this week", event = "match", target = 12, reward = 200, level = 1 },
		{ id = "w_score", text = "Score %d points this week", event = "score", target = 15000, reward = 200, level = 1 },
	},
	team = {
		{ id = "w_capture", text = "Turn %d rooms your color this week", event = "capture", target = 25, reward = 250, level = 1 },
		{ id = "w_win", text = "Win %d matches this week", event = "win", target = 8, reward = 250, level = 1 },
	},
	skill = {
		{ id = "w_down", text = "Shoot down %d planes this week", event = "down", target = 50, reward = 300, level = 1 },
		{ id = "w_special", text = "Land %d special hits this week", event = "special", target = 35, reward = 300, level = 2 },
	},
	friends = {
		{ id = "w_friends", text = "Finish %d matches with a friend", event = "friendMatch", target = 5, reward = 250, level = 1 },
	},
}

return {
	-- Parts per match. A typical match pays about 105 (finish 30, half a win 15, actions 60).
	Parts = {
		finish = 30, -- played Match.Seating.lateJoinShare seconds and stayed to the end
		win = 30, -- also for a draw
		down = 4,
		assist = 2,
		pass = 2,
		capture = 7, -- on top of pass
		prize = 6,
		mvp = 15,
		actionCap = 160, -- everything except finish, win and mvp; drops and streaks count. Stops farming, almost never reached
	},
	-- XP per match, about 200
	Xp = {
		actionCap = 500, -- everything except finish, win and mvp: two friends feeding each other downs can't race up levels
		finish = 70,
		win = 40,
		down = 12,
		assist = 7,
		pass = 6,
		capture = 15,
		prize = 15,
		mvp = 25,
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

	-- Points earned while flying one plane = player score / 100. Kept in stats as "mastery_<planeId>".
	Mastery = {
		ranks = { 30, 120, 350, 900, 2000 }, -- about 4, 15, 45, 110, 250 matches with that plane
		names = { "Cadet", "Pilot", "Wing leader", "Ace", "Legend" },
		parts = { 60, 120, 250, 500, 1000 },
		-- Rank 3 and 5 also put a small bronze or gold plate beside the plane's name on the results table
	},

	-- Personal bests in one match, in the order they are shown
	Records = { "score", "downs", "captures", "streak", "damage" },
	-- Stunt lines (Layout.Secrets): parts once each, outside the match cap. All of them: the look, which is never sold.
	Secrets = { parts = 20, look = "d_explorer" },

	-- Lifetime medals, shown on the profile. Also good for Roblox badges once Syed creates them.
	Medals = {
		{ id = "firstDown", text = "Shoot down your first plane", event = "down" :: Event, target = 1, reward = 10 },
		{ id = "firstCapture", text = "Turn your first room", event = "capture" :: Event, target = 1, reward = 10 },
		{ id = "firstPrize", text = "Win the train race", event = "prize" :: Event, target = 1, reward = 20 },
		{ id = "down100", text = "Shoot down 100 planes", event = "down" :: Event, target = 100, reward = 150 },
		{ id = "down1000", text = "Shoot down 1,000 planes", event = "down" :: Event, target = 1000, reward = 1000 },
		{ id = "capture50", text = "Turn 50 rooms", event = "capture" :: Event, target = 50, reward = 150 },
		{ id = "capture500", text = "Turn 500 rooms", event = "capture" :: Event, target = 500, reward = 1000 },
		{ id = "dodge25", text = "Roll away from 25 rockets", event = "dodge" :: Event, target = 25, reward = 200 },
		{ id = "win25", text = "Win 25 matches", event = "win" :: Event, target = 25, reward = 250 },
		{ id = "mvp10", text = "Be MVP 10 times", event = "mvp" :: Event, target = 10, reward = 300 },
	},
}
