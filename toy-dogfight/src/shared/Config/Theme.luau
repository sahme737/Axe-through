--!strict
-- The look of everything on screen: colours, fonts, shapes, letter sizes, pictures. A new art direction is one change, here.
-- Nothing on screen may name a colour or a font of its own: UiKit and Bold hand these out.
--   Hud, Team     the quiet half (UiKit): gauges, cards, settings; Ui.Color and Ui.Team point here
--   Menu          the loud half (Bold): menu, hangar, briefing, mission line, endings
--   Glass         the near-black plates of the menu half: how clear, the hairline, the cut corner
--   Shape         how round the corners of the quiet half are, how far words stand in from the edge of a plate
--   Picture       asset ids. Empty: the drawn stand-in, or nothing where a stand-in would only be clutter
-- After the painted menu (previews/ui/menu3, tools/blender/menu/compose.py): black glass, off-white, one orange that means "press me", stars and coins.
local rgb = Color3.fromRGB

local OSWALD = "rbxasset://fonts/families/Oswald.json"
local TITILLIUM = "rbxasset://fonts/families/TitilliumWeb.json"
local MICHROMA = "rbxasset://fonts/families/Michroma.json"

local INK, PLATE, RAISED, LINE = rgb(12, 15, 19), rgb(26, 30, 36), rgb(44, 50, 58), rgb(96, 104, 114)
local OFFWHITE, SOFT = rgb(240, 236, 226), rgb(168, 172, 174)
local AMBER, AMBER_UP, AMBER_DOWN, ON_AMBER = rgb(242, 142, 34), rgb(255, 190, 110), rgb(120, 48, 4), rgb(28, 16, 8)
local GREEN, GREEN_UP, GREEN_DOWN = rgb(92, 160, 104), rgb(158, 214, 160), rgb(34, 74, 44)
local RED, RED_UP, RED_DOWN = rgb(208, 54, 46), rgb(246, 106, 90), rgb(118, 22, 24)

return {
	Hud = {
		ink = INK, -- darkest: page background
		navy = PLATE,
		navyUp = RAISED, -- raised surfaces
		navyLine = LINE, -- hairlines on them
		cream = rgb(230, 227, 218), -- card stock
		creamDown = rgb(206, 203, 194),
		paperInk = rgb(26, 28, 32), -- text on card
		paperMute = rgb(92, 94, 98),
		paperLine = rgb(176, 173, 164),
		light = OFFWHITE, -- text on dark
		mute = SOFT,
		brass = AMBER, -- the one accent
		brassUp = AMBER_UP,
		brassDown = AMBER_DOWN,
		onBrass = ON_AMBER,
		good = GREEN,
		goodUp = GREEN_UP,
		warn = rgb(255, 126, 58),
		dark = rgb(108, 116, 126), -- nobody's
		page = rgb(38, 43, 48), -- the top of a page, running down to ink
		mat = rgb(58, 66, 74), -- behind a plane on a card
		matDown = rgb(18, 21, 24),
		groove = rgb(6, 8, 10), -- an empty bar
		grooveCard = rgb(184, 181, 172),
		grooveCardLine = rgb(140, 137, 128),
		field = rgb(250, 249, 245), -- where you type
		cellUp = rgb(18, 21, 24), -- a power light that is off
		cellDown = rgb(8, 10, 12),
		hurtUp = rgb(255, 146, 116),
		hurtText = rgb(255, 160, 140),
		lost = rgb(255, 236, 214), -- health that is running out of the bar
		late = rgb(255, 196, 160),
		wood = rgb(52, 56, 60), -- the stand of a plane on a card
	},
	-- [0] nobody, [1] Red, [2] Blue. Red is always a square mark, Blue a round one.
	Team = {
		[0] = { name = "Nobody", main = rgb(150, 158, 176), up = rgb(196, 202, 216), down = rgb(84, 92, 112) },
		[1] = { name = "Red", main = rgb(222, 50, 50), up = rgb(255, 104, 88), down = rgb(134, 20, 28) },
		[2] = { name = "Blue", main = rgb(32, 108, 226), up = rgb(104, 174, 255), down = rgb(18, 58, 134) },
	},
	-- Used instead when "High contrast markers" is on
	TeamContrast = {
		[0] = { name = "Nobody", main = rgb(235, 235, 235), up = rgb(255, 255, 255), down = rgb(40, 40, 40) },
		[1] = { name = "Red", main = rgb(255, 84, 0), up = rgb(255, 146, 60), down = rgb(110, 26, 0) },
		[2] = { name = "Blue", main = rgb(0, 176, 255), up = rgb(110, 220, 255), down = rgb(0, 44, 110) },
	},

	Menu = {
		ink = INK,
		night = PLATE, -- plates
		nightUp = RAISED,
		paper = OFFWHITE, -- light plates and quiet buttons
		go = AMBER, -- press me, and nothing else has it
		onGo = ON_AMBER,
		good = GREEN,
		hot = RED, -- danger, bosses, bad news
		white = OFFWHITE, -- letters
		soft = SOFT, -- letters that matter less
		win = AMBER, -- "DONE", "ON"
		want = SOFT, -- "164 to go"
		bad = RED_UP,
		price = rgb(178, 92, 12), -- on a light plate
		fill = AMBER, -- bars
		grooveLight = rgb(190, 187, 178), -- an empty bar on a light plate
		empty = rgb(140, 140, 136), -- "CODE" in an empty field
		seat = rgb(88, 94, 100), -- somebody who is not there
		wanted = rgb(214, 208, 190),
		wantedInk = rgb(48, 38, 30),
		wantedArt = rgb(150, 142, 124),
		pie = rgb(246, 244, 236),
		pieUp = rgb(232, 228, 216),
	},
	-- a pair of `face` colours runs from top to bottom like brushed metal; glass: a clear plate with a hairline
	MenuButton = {
		go = { face = rgb(250, 162, 52), down = rgb(222, 108, 18), up = rgb(255, 226, 170), lip = AMBER_DOWN, text = ON_AMBER, cut = "both" },
		good = { face = OFFWHITE, down = rgb(206, 202, 192), up = rgb(255, 255, 255), lip = rgb(110, 108, 102), text = INK, cut = "one" },
		dark = { glass = true, face = INK, text = OFFWHITE },
		paper = { face = OFFWHITE, text = INK, under = AMBER }, -- the one that is chosen
		off = { glass = true, face = INK, text = SOFT },
	} :: { [string]: any },
	Glass = {
		clear = 0.3,
		line = rgb(255, 255, 255),
		lineClear = 0.8,
		lineUp = 0.55, -- on a plate that stands out
		cut = 0.24, -- of its height
		cutMost = 24,
		cutFrom = 44, -- lower plates have square corners
	},
	HudButton = {
		brass = { up = AMBER_UP, down = AMBER, lip = AMBER_DOWN, text = ON_AMBER, edge = rgb(255, 226, 180) },
		navy = { up = rgb(38, 44, 52), down = rgb(24, 28, 34), lip = INK, text = OFFWHITE, edge = LINE },
		card = { up = rgb(246, 244, 238), down = rgb(206, 203, 194), lip = rgb(132, 130, 124), text = rgb(26, 28, 32), edge = rgb(255, 255, 255) },
		red = { up = RED_UP, down = RED, lip = RED_DOWN, text = OFFWHITE, edge = rgb(255, 190, 178) },
		good = { up = GREEN_UP, down = GREEN, lip = GREEN_DOWN, text = rgb(8, 24, 12), edge = rgb(214, 240, 214) },
		off = { up = rgb(84, 90, 97), down = rgb(66, 71, 77), lip = rgb(28, 31, 35), text = SOFT, edge = rgb(110, 117, 125) },
	},
	Star = { on = AMBER, onDown = rgb(230, 128, 26), off = rgb(20, 22, 26), rim = rgb(214, 210, 200) },
	Coin = { face = rgb(236, 182, 96), edge = rgb(178, 116, 44) },
	-- how a model is lit on a card, on a coin or star, and as a small picture
	View = { ambient = rgb(150, 154, 160), light = rgb(255, 246, 232), bright = rgb(190, 184, 176), icon = rgb(186, 184, 180), marker = rgb(186, 188, 200) },

	Font = {
		display = { OSWALD, Enum.FontWeight.Bold },
		head = { OSWALD, Enum.FontWeight.SemiBold },
		number = { OSWALD, Enum.FontWeight.SemiBold },
		body = { TITILLIUM, Enum.FontWeight.SemiBold },
		strong = { TITILLIUM, Enum.FontWeight.Bold },
		-- the menu half
		title = { OSWALD, Enum.FontWeight.Bold }, -- missions, endings
		button = { TITILLIUM, Enum.FontWeight.Bold }, -- buttons, numbers, everything small
		name = { MICHROMA, Enum.FontWeight.Regular }, -- planes, missiles, PLAY
	} :: { [string]: { any } },
	Text = { tiny = 14, small = 16, body = 18, big = 22, head = 28, title = 40, huge = 64 },
	Letters = {
		title = 38, -- from this size on words are a title, below it `button`
		-- how big a font is drawn, and about how wide one letter is, both in sizes
		size = { title = 1, button = 1.12, name = 0.72 },
		wide = { title = 0.36, button = 0.44, name = 0.65 },
		edge = 0.34, -- thickness of the dark breath round letters that stand on a picture; 0 = none
		edgeClear = 0.62,
	},
	Shape = {
		inset = 0.45, -- of what a caller of Bold.slab asks for
		corner = 0.3, -- 1 = soft, 0 = square
	},
	Picture = {
		icon = { hangar = "rbxassetid://99818547761639", missile = "rbxassetid://109770234805873", friends = "rbxassetid://77561746208543", battle = "rbxassetid://98999914221428", gear = "rbxassetid://102279691409407", lock = "rbxassetid://75238270002564" } :: { [string]: string }, -- white on clear; drawn in lines until then
		window = "rbxassetid://139345847217533", -- the night behind the window of the workshop
		general = "rbxassetid://127078619086394", -- his portrait, for briefing and mission line
		poster = { toystorm = "rbxassetid://136596012568266", rubberduck = "rbxassetid://99237442858215", bigbones = "rbxassetid://127752229382621", battle = "rbxassetid://113889093109891" } :: { [string]: string },
		logo = "rbxassetid://95202260016264", -- the name of the game with its planes; src/first/Loading has the same id
		letters = "rbxassetid://86711002053322", -- the name without them, for the menu; both show plain words until then
		cream = rgb(255, 241, 220), -- its two colours, for those words: POCKET and AIR FORCE
		orange = rgb(255, 138, 24),
		shaft = "rbxassetid://136376997792406", -- white, soft to all four sides: every shaft of light and halo (shared/SoftLight); Roblox's smoke until then
		step = {} :: { [string]: string }, -- [step id]: the three pictures of a briefing
	},
}
