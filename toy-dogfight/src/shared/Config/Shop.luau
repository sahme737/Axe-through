--!strict
-- What Robux can buy (looks only), badge ids, saving and squad numbers.
-- An id of 0 means "not created yet": the client hides it and the server refuses to prompt it.
-- Nothing here may ever sell parts, planes, XP or strength (docs/PLAN.md criterion 37).
-- Promo codes are NOT here, because every client can read this file. They are in src/server/Services/Shop.luau.

-- Everything we sell is bought once, so everything is a pass, which Roblox never sells twice to the same person.
export type Pass = {
	key: string, -- what the client sends in Prompt {product = key}
	id: number, -- pass id from the Creator Dashboard; 0 = hidden
	name: string,
	text: string,
	grants: { string }, -- cosmetic ids, listed in full to the buyer. Never random, never Trophy gold or House crown
	order: number,
}

-- Developer products, for things bought again and again. We sell none; Shop.receipt is ready and tested if that ever changes.
export type Product = { key: string, id: number, name: string, text: string, grants: { string }, order: number }
local Products: { Product } = {}

local Passes: { [string]: Pass } = {
	-- VIP: every look marked `vip = true` in Config.Kits, at any level, and a VIP mark by the name. No bonus parts or XP.
	vip = { key = "vip", id = 0, name = "VIP", text = "Six VIP looks and a VIP mark by your name", grants = {}, order = 0 },
	set_picnic = {
		key = "set_picnic",
		id = 0,
		name = "Picnic set",
		text = "Picnic cloth paint, Daisy propeller and Autumn leaves burst",
		grants = { "p_picnic", "r_petal", "b_leaves" },
		order = 1,
	},
	set_sweets = {
		key = "set_sweets",
		id = 0,
		name = "Sweet shop set",
		text = "Bubblegum paint, Soap bubbles trail and Confetti burst",
		grants = { "p_bubblegum", "t_bubbles", "b_confetti" },
		order = 2,
	},
	set_kitchen = {
		key = "set_kitchen",
		id = 0,
		name = "Kitchen drawer set",
		text = "Tin toy paint, Teaspoons propeller and Paint pots burst",
		grants = { "p_tin", "r_spoon", "b_paint" },
		order = 3,
	},
}

-- Medal id (Config.Goals.Medals) -> badge id. 0 = no badge yet. Already-earned medals are awarded once an id is set.
local Badges: { [string]: number } = {
	firstOp = 0,
	op25 = 0,
	opHard10 = 0,
	winToystorm = 0,
	winRubberduck = 0,
	winBigbones = 0,
	golden1 = 0,
	friends1 = 0,
	pilots10 = 0,
	legend1 = 0,
	stars15 = 0,
	stars27 = 0,
	firstDown = 0,
	firstKo = 0,
	firstPrize = 0,
	down100 = 0,
	down1000 = 0,
	smash1000 = 0,
	toy500 = 0,
	firstJob = 0,
	job50 = 0,
	dodge25 = 0,
	win25 = 0,
	mvp10 = 0,
}

return {
	Products = Products,
	Passes = Passes,
	Badges = Badges,

	Save = {
		store = "Profiles", -- renaming this wipes every player
		autosave = 60, -- seconds; also refreshes the session lock
		lockStale = 200, -- seconds without a refresh before another server may take the profile: three missed autosaves
		quickLoads = 4, -- tries (1, 2, 4 s apart) before the player is told the save is not loaded
		slowLoad = 20, -- seconds between tries after that, for as long as they stay
		saveTries = 5, -- 1, 2, 4, 8 s apart
		closeWait = 26, -- seconds BindToClose waits; Roblox allows 30
	},

	Remote = {
		rate = 10, -- Action calls a second per player, all names together
		burst = 25,
	},

	Squad = {
		size = 4,
		leaveAlone = 600, -- seconds TeamUp won't pull back someone who left a squad with you
		codeLength = 5,
		inviteLife = 7200, -- seconds an invite's squad code is looked at
		codeLetters = "BCDFGHJKLMNPQRSTVWXZ", -- no vowels, so no words
	},
}
