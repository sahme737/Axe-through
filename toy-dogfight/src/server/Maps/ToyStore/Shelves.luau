--!strict
-- The three long shelves that make the canyons: 144 long, 24 deep, 72 high, goods on both sides, three boards each.
-- Every compartment is one small story, written once: pen at the middle of its back wall on the board, +Z to the customer,
-- 34 wide, 20 high, 11 deep. The solid shape is one plain box per shelf, with a hole where the boxes were pushed out.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Props = require(script.Parent.Parent.Parent.House.Props)
local Goods = require(script.Parent.Goods)
type Kit = Kit.Kit
type Look = Kit.Look
type Cell = (c: Kit) -> ()

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local P = Goods.P
local sign = Goods.sign
local FINE: Kit.Opts = { shadow = false }
local CLEAR: Look = { c = Color3.new(1, 1, 1), m = Enum.Material.SmoothPlastic, t = 1 }

local Shelves = {}

local BAY = 36
local FRONT = 46 -- z of the front end; bays count away from the window
local LEVEL = { 6, 27, 50 }
local DEEP = 12

local function turned(x: number, y: number, z: number, yaw: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, rad(yaw), 0)
end
local function note(c: Kit, x: number, y: number, z: number, w: number, h: number, words: string, turn: number)
	sign(c, v3(x, y, z), w, h, words, P.paper, P.ink.c, { thick = 0.2, turn = turn, font = Enum.Font.PermanentMarker })
end

-- 1 CUDDLES ------------------------------------------------------------------------------------------------------
local cuddles: { { Cell } } = {
	{
		function(c)
			Goods.elephant(c, turned(-5, 0, 4, 24), 1.05, P.sky)
			for i = 0, 2 do -- it has not noticed yet
				Goods.mouse(c, v3(-9 + i * 2.6, 12.4 - math.abs(i - 1) * 0.7, 1.4), 0.62, if i == 1 then P.cream else P.grey)
			end
			Goods.plush(c, turned(10.6, 0, 5, -20), 0.86, P.pink, { ears = "long" })
		end,
		function(c)
			Goods.octopus(c, v3(-7.5, 0, 5), 1.15, P.coral, 9)
			Goods.octopus(c, turned(6, 0, 6, 20), 0.6, P.peach)
			Goods.octopus(c, turned(13, 0, 5, -20), 0.72, P.plum)
		end,
		function(c)
			for i = 0, 2 do
				Goods.sheep(c, turned(-12 + i * 9.4, if i == 1 then 5.4 else 0, 5, if i == 1 then -8 else 4), 0.72, P.cream)
			end
			for _, x in { -4.6, 0.4 } do
				c:rod(v3(x, 0, 8), v3(x, 6, 8), 0.35, L.oakLight, FINE)
			end
			c:rod(v3(-5.6, 4.6, 8.3), v3(1.4, 4.8, 8.3), 0.4, L.oakLight, FINE)
			c:rod(v3(-5.6, 2.4, 8.3), v3(1.4, 2.2, 8.3), 0.4, L.oakLight, FINE)
			Goods.plush(c, turned(14, 0, 4, -30), 0.7, P.honey, { scarf = P.plum }) -- fast asleep counting
		end,
	},
	{
		function(c)
			c:lathe(v3(-6, 0, 5.5), { { 6, 1 }, { 6.6, 3 }, { 7, 3 } }, L.oak)
			for i = 0, 6 do
				local a = i * 0.9
				local at = v3(-6 + math.cos(a) * 4, 7.6 + i % 3 * 1.4, 5.5 + math.sin(a) * 3.4)
				c:rod(at, at + v3(math.cos(a) * 4, -1.6, math.sin(a) * 2), 0.9, P[Goods.RINGS[i % 6 + 1]], FINE)
				c:ball(at + v3(0, 0.2, 0), 1.3, P[Goods.RINGS[i % 6 + 1]], FINE)
			end
			Goods.plush(c, turned(9.6, 0, 5, -14), 1, P.moss, { ears = "flop", patch = P.mustard })
		end,
		function(c)
			for i, at in { { -11, 1.1 }, { -4, 0.9 }, { 2.4, 1 }, { 8.6, 0.84 } } do
				Goods.penguin(c, turned(at[1], 0, 4 + i % 2 * 2, i * 16 - 40), at[2], P.night, if i == 2 then P.coral else nil)
			end
			-- and one flamingo who says it is a penguin
			c:rod(v3(14, 0, 5), v3(14, 8, 5), 0.3, P.pink, FINE)
			c:egg(v3(3.6, 4, 5), v3(14, 9.6, 5), P.pink)
			c:rod(v3(14, 10, 7), v3(14, 15, 8), 0.5, P.pink, FINE)
			c:ball(v3(14, 15.4, 8.2), 1.1, P.pink, FINE)
		end,
		function(c)
			Goods.giraffe(c, CFrame.new(-7, 5.2, 5) * CFrame.Angles(0, 0, rad(-78)), 0.95) -- too tall for standing
			Goods.plush(c, turned(12.4, 0, 5, -20), 0.78, P.fur, { wave = true, scarf = P.mint })
			note(c, -9, 15.6, 0.6, 11, 4, "TOO TALL. LIE DOWN.", 2)
		end,
	},
	{
		function(c) -- the repair corner: one bear, one button short
			Goods.plush(c, turned(-8, 0, 5, 14), 1.05, P.fur, { patch = P.moss })
			c:box(v3(14, 1, 8), v3(8, 0.5, 6), L.oakDark)
			c:rod(v3(4, 1.9, 5), v3(8, 1.9, 6), 0.9, P.cream, FINE)
			c:rod(v3(9, 1.6, 8), v3(14, 1.6, 4), 0.2, P.tin, FINE)
			for i = 0, 3 do
				c:cyl(v3(7 + i * 2, 1, 4 + i % 2 * 3), 0.7, 0.3, if i == 2 then L.brass else P.ink, FINE)
			end
		end,
		function(c) -- tea party
			c:cyl(v3(0, 0, 6), 5, 5, L.oakLight)
			c:cyl(v3(0, 5, 6), 6, 0.6, P.cream)
			Goods.plush(c, turned(-11, 0, 5, 30), 0.86, P.honey, { patch = P.coral })
			Goods.plush(c, turned(11, 0, 5, -30), 0.86, P.lilac, { ears = "long" })
			for i, x in { -3, 3 } do
				c:cyl(v3(x, 5.6, 7), 1.2, 1.6, if i == 1 then P.coral else P.teal, FINE)
			end
			c:egg(v3(4, 3.6, 3.6), v3(0, 7.6, 4.6), P.mustard, FINE)
			c:rod(v3(1.6, 7.4, 4.8), v3(3.4, 9, 5.2), 0.4, P.mustard, FINE)
		end,
		function(c)
			for i, x in { -12, -5.6, 1 } do -- hedgehogs and what became of the balloon
				c:egg(v3(5.6, 5, 6), v3(x, 2.6, 5), P.choc)
				c:egg(v3(3, 3, 3), v3(x, 2.2, 8), P.peach, FINE)
				c:ball(v3(x, 2.4, 9.6), 0.45, P.ink, FINE)
				for j = 0, 4 do
					c:rod(v3(x + (j - 2) * 0.9, 4, 5), v3(x + (j - 2) * 1.8, 6.6 - math.abs(j - 2) * 0.6, 4 - i % 2), 0.22, P.cream, FINE)
				end
			end
			c:egg(v3(6, 0.5, 4), turned(10, 0.4, 6, 30), P.coral, FINE)
			c:rod(v3(10, 0.4, 6), v3(14, 0.3, 9), 0.15, P.cream, FINE)
		end,
	},
	{
		function(c)
			Goods.plush(c, turned(-9, 0, 5, 16), 1.12, P.cream, { ears = "point", belly = P.peach })
			Goods.plush(c, turned(3.4, 0, 4, 0), 0.66, P.ink, { ears = "point", belly = P.grey })
			c:ball(v3(10.6, 3, 6), 3, P.plum) -- ball of wool, already undone
			c:rod(v3(10.6, 0.3, 8), v3(4, 0.3, 10.6), 0.24, P.plum, FINE)
			c:rod(v3(4, 0.3, 10.6), v3(-3, 0.3, 9.6), 0.24, P.plum, FINE)
		end,
		function() end, -- the hole
		function(c)
			c:egg(v3(20, 10, 10), v3(-3, 5, 5.6), P.teal) -- whale, with somebody's anchor
			c:egg(v3(15, 4, 8.4), v3(-4, 2.4, 6.4), P.cream, FINE)
			c:ball(v3(-9, 6, 10), 0.7, P.ink, FINE)
			for _, s in { -1, 1 } do
				c:egg(v3(5.6, 1, 3), CFrame.new(9, 9, 5.6 + s * 1.8) * CFrame.Angles(0, rad(s * 30), rad(30)), P.teal, FINE)
			end
			c:rod(v3(-4, 10, 5), v3(-4, 13, 5), 0.3, P.sky, FINE)
			for i = -1, 1 do
				c:ball(v3(-4 + i * 1.4, 13.4 - math.abs(i) * 0.7, 5), 0.8, P.sky, FINE)
			end
			Goods.mouse(c, v3(14, 0, 7), 0.8, P.honey)
		end,
	},
}

-- 2 GAMES AND GRUDGES ------------------------------------------------------------------------------------------------
local games: { { Cell } } = {
	{
		function(c)
			Goods.pile(c, v3(-8, 0, 6), 16, 9, {
				{ "WHO ATE IT?", P.plum },
				{ "MY TURN AGAIN", P.teal },
				{ "SIT DOWN", P.coral },
				{ "MIND THE GOOSE", P.moss },
			})
			Goods.pile(c, v3(9.6, 0, 6), 13, 9, { { "BEANS!", P.mustard }, { "THE LONG GAME, PART 9", P.night } })
		end,
		function(c)
			Goods.gameBoard(c, turned(-5, 0, 6, 6), 1.1)
			Goods.duck(c, turned(-6.2, 1.1, 6.4, 40), 0.42) -- the missing pawn has a stand-in
			c:cyl(v3(11, 0, 6), 1.8, 7, P.glass, FINE)
			c:cyl(v3(11, 0.2, 6), 1.5, 3, L.oakLight, FINE)
			note(c, 10, 14, 0.6, 9, 4.4, "DUCK TO MOVE", 3)
		end,
		function(c)
			for i, w in { "5000 PIECES OF SKY", "FOG", "SKY, AGAIN" } do
				Goods.pack(c, turned(-15 + i * 8.4, 0, 4, i * 5 - 8), 7.6, 11 + i % 2 * 2, 3, if i == 2 then P.grey else P.sky, P.paper, w)
			end
			for i = 0, 5 do
				c:box(
					v3(1.8, 0.4, 1.6),
					CFrame.new(8 + i * 5 % 7, 0.3 + i % 2 * 0.3, 4 + i * 3 % 6) * CFrame.Angles(0, i * 1.1, 0),
					if i == 3 then P.coral else P.sky,
					FINE
				)
			end
		end,
	},
	{
		function(c)
			for i, q in { { -13, 3 }, { -9.4, 5 }, { -5.8, 3 }, { -7.6, 7.4 }, { -2.4, 5.4 } } do
				Goods.pin(c, v3(q[1], 0, q[2]), 1.12, if i % 2 == 0 then P.coral else P.teal)
			end
			Goods.pin(c, CFrame.new(3, 1.8, 5) * CFrame.Angles(0, 0.4, rad(-86)), 1.12, P.coral)
			c:ball(v3(12, 3.2, 6), 3.2, P.plum)
			for i = 0, 2 do
				c:ball(v3(11 + i, 4.8 + i % 2 * 0.8, 8.4), 0.45, P.ink, FINE)
			end
		end,
		function(c) -- dominoes, one breath from disaster
			for i = 0, 8 do
				local tip = math.max(0, 5 - i) * 11
				c:box(v3(1, 6.4, 3.4), CFrame.new(-14 + i * 3.4, 3.2 - tip * 0.02, 5) * CFrame.Angles(0, 0, rad(-tip)), P.cream)
				c:ball(v3(-13.4 + i * 3.4, 4.6 - tip * 0.03, 6.4), 0.35, P.ink, FINE)
			end
			Goods.mouse(c, v3(-16, 0, 7), 0.8, P.honey)
		end,
		function(c)
			for i = 0, 2 do -- house of cards, three floors, planning permission refused
				for j = 0, 2 - i do
					local x = -9 + i * 2.6 + j * 5.2
					for _, s in { -1, 1 } do
						c:box(
							v3(0.25, 5.4, 3.6),
							CFrame.new(x + s * 1.2, 2.6 + i * 5.2, 5) * CFrame.Angles(0, 0, rad(s * 24)),
							P.paper,
							FINE
						)
					end
					if j < 2 - i then
						c:box(v3(4.6, 0.25, 3.6), v3(x + 2.6, 5.2 + i * 5.2, 5), if i == 1 then P.coral else P.paper, FINE)
					end
				end
			end
		end,
	},
	{
		function(c)
			Goods.top(c, v3(-10, 0, 5), 1.15, P.teal, P.mustard, 6)
			Goods.top(c, v3(2, 0, 6), 0.8, P.plum, P.pink, -14)
			Goods.top(c, CFrame.new(11, 3.4, 6), 0.9, P.coral, P.cream, 72)
		end,
		function(c)
			Goods.hatRabbit(c, v3(-7, 0, 5), 1.12)
			for i = 0, 3 do
				c:box(
					v3(2.6, 3.8, 0.2),
					CFrame.new(5 + i * 1.8, 2.4, 6) * CFrame.Angles(0, 0, rad(20 - i * 14)),
					if i % 2 == 0 then P.paper else P.coral,
					FINE
				)
			end
			c:ball(v3(14, 1.4, 7), 1.4, P.coral, FINE)
		end,
		function(c)
			c:cyl(v3(-7, 0, 5), 5, 10, P.glass)
			for i = 0, 7 do
				local a = i * 2.4
				c:ball(v3(-7 + math.cos(a) * 2.8, 1.6 + i * 0.9, 5 + math.sin(a) * 2.8), 1.6, P[Goods.RINGS[i % 6 + 1]], FINE)
			end
			c:cyl(v3(-7, 10, 5), 5.3, 1, L.brass, FINE)
			for i, q in { { 1, 8 }, { 5, 5 }, { 8, 9 }, { 14, 6 } } do
				c:ball(v3(q[1], 1.4, q[2]), 1.4, P[Goods.RINGS[i + 1]], FINE)
			end
		end,
	},
	{
		function(c) -- puppet theatre
			c:box(v3(22, 17, 2), v3(-4, 8.5, 2), P.plum)
			c:box(v3(15, 10, 0.4), v3(-4, 8, 3.2), P.ink, FINE)
			Props.drape(c, -12, -8.6, 3, 13, 3.8, P.coral, 3)
			Props.drape(c, 0.6, 4, 3, 13, 3.8, P.coral, 3)
			c:box(v3(20, 1.4, 6), v3(-4, 2.6, 5), P.mustard)
			Goods.mouse(c, v3(-6, 3.4, 5.6), 0.95, P.grey)
			Goods.duck(c, turned(-1.6, 3.4, 5.6, -50), 0.5)
			sign(c, v3(-4, 15, 3.2), 16, 3, "TONIGHT: HAMLETTUCE", P.mustard, P.ink.c)
			Goods.mouse(c, turned(11, 0, 7, -150), 0.8, P.choc)
			Goods.mouse(c, turned(14.6, 0, 6, -140), 0.7, P.cream)
		end,
		function() end,
		function(c) -- yo-yos; one is still working
			for i, x in { -12, -4, 11 } do
				c:rod(v3(x, 3, 4), v3(x, 3, 5.4), 3, P[Goods.RINGS[i * 2]])
				c:rod(v3(x, 3, 6.4), v3(x, 3, 7.8), 3, P[Goods.RINGS[i * 2]])
				c:rod(v3(x, 3, 5.4), v3(x, 3, 6.4), 0.8, L.oak, FINE)
			end
			c:rod(v3(4, 0.4, 11.4), v3(4, -13, 12.2), 0.14, P.cream, FINE)
			c:rod(v3(4, -15.6, 11.4), v3(4, -15.6, 13.4), 2.6, P.mustard, FINE)
		end,
	},
}

-- 3 ROBOTS (MOSTLY HARMLESS) ----------------------------------------------------------------------------------------------
local robots: { { Cell } } = {
	{
		function(c)
			Goods.robot(c, turned(-8, 0, 5, 14), 1.08, P.teal, P.mustard, 0)
			Goods.robot(c, turned(4, 0, 6, -20), 0.6, P.cream, P.coral, 1)
			Goods.robot(c, turned(12, 0, 5, -34), 0.74, P.lilac, P.ink, 2)
		end,
		function(c)
			for i = 0, 3 do -- three on parade, one has seen something interesting
				Goods.robot(c, turned(-12.4 + i * 8, 0, 5, if i == 2 then 165 else 0), 0.68, if i == 2 then P.coral else P.tin, P.teal, 0)
			end
		end,
		function(c)
			Goods.ufo(c, v3(-5, 13.4, 6), 0.95, P.lilac)
			c:cyl(v3(-5, 0, 6), 3.4, 11.6, { c = rgb(200, 255, 190), m = Enum.Material.Neon, t = 0.72 }, FINE)
			Goods.sheep(c, CFrame.new(-6, 3.6, 6) * CFrame.Angles(0, 0.4, 0.5), 0.46, P.cream) -- not for sale
			note(c, 10.6, 6, 6, 9, 7, "SHEEP SOLD SEPARATELY", -4)
		end,
	},
	{
		function(c)
			for i, q in { { -12, 5 }, { -4.4, 6 }, { 3, 4.4 } } do
				c:box(v3(5.4, 5.4, 5), v3(q[1], 2.7, q[2]), P[Goods.RINGS[i * 2]])
				Goods.key(c, CFrame.new(q[1], 5.2, q[2]) * CFrame.Angles(0, 0, rad(90)), 1.15)
			end
			for i = 0, 4 do
				Goods.key(c, CFrame.new(9 + i * 1.4, 0.6 + i % 2, 4 + i * 1.3) * CFrame.Angles(0, i * 1.3, 0.2), 0.8)
			end
		end,
		function(c)
			local inside = Goods.windowPack(c, v3(-8, 0, 5.4), 13, 18, 9, P.night, "ROBOT. IN A BOX.")
			Goods.robot(inside, v3(0, 0, 0.8), 0.68, P.mustard, P.coral, 1)
			c:box(v3(13, 18, 2.8), v3(8.6, 9, 2.4), P.night) -- the next box is empty: he got out
			sign(c, v3(8.6, 15.2, 4), 12, 4, "ROBOT. IN A BOX?", P.paper, P.ink.c)
			c:box(v3(9, 9, 0.2), v3(8.6, 6.4, 3.8), P.ink, FINE)
			for i = 0, 3 do -- small square footprints
				c:box(v3(1.1, 0.15, 1.6), CFrame.new(6 + i * 2.4, 0.1, 7 + i % 2 * 1.6), P.coral, FINE)
			end
		end,
		function(c)
			Goods.rocket(c, v3(-9, 0, 5), 1.02, P.cream, P.coral)
			Goods.rocket(c, CFrame.new(5, 2.6, 6) * CFrame.Angles(0, 0.3, rad(-90)), 0.8, P.teal, P.mustard)
		end,
	},
	{
		function(c) -- one repairs the other
			Goods.robot(c, turned(-9, 0, 5, 40), 0.92, P.mint, P.ink, 1)
			local g = c:group("Patient", CFrame.new(5, 3, 5.6) * CFrame.Angles(0, 0, rad(-88)))
			Goods.robot(g, v3(0, -5, 0), 0.8, P.peach, P.plum, 2)
			for i = 0, 3 do
				c:cyl(v3(-3 + i * 1.8, 0, 9 + i % 2), 0.6, 0.5, L.brass, FINE)
			end
		end,
		function(c) -- robot dog and its bowl of bolts
			c:box(v3(9, 5, 5), v3(-6, 6, 5), P.tin)
			c:box(v3(4.6, 4.4, 4.4), v3(0.6, 9.4, 5), P.tin)
			for _, z in { 3.4, 6.6 } do
				c:box(v3(1.4, 4, 1.4), v3(-9, 2, z), P.coral, FINE)
				c:box(v3(1.4, 4, 1.4), v3(-3, 2, z), P.coral, FINE)
				c:rod(v3(3, 10.4, z), v3(3.2, 10.4, z), 0.6, P.glow, FINE)
			end
			c:rod(v3(-10.4, 8, 5), v3(-13, 12, 5), 0.4, P.coral, FINE)
			c:cyl(v3(9.6, 0, 6), 3.6, 2.4, P.plum)
			for i = 0, 4 do
				c:cyl(v3(8 + i * 0.9, 2.2, 5 + i % 3), 0.7, 0.9, L.brass, FINE)
			end
		end,
		function(c) -- clockwork, open for repair
			c:cyl(v3(-8, 0, 5), 6, 1.2, L.oakDark)
			for i, q in { { -9, 3.6, 4 }, { -4.6, 2.3, 7 }, { -12.6, 1.8, 8 } } do
				c:cyl(v3(q[1], 1.2 + i * 0.8, q[3]), q[2], 0.8, if i == 2 then L.copper else L.brass, FINE)
				for j = 0, 3 do
					c:box(
						v3(q[2] * 2.3, 0.7, 0.9),
						CFrame.new(q[1], 1.6 + i * 0.8, q[3]) * CFrame.Angles(0, rad(j * 45), 0),
						if i == 2 then L.copper else L.brass,
						FINE
					)
				end
			end
			Goods.robot(c, turned(8, 0, 5, -16), 0.9, P.moss, P.mustard, 2)
		end,
	},
	{
		function(c)
			Goods.robot(c, turned(-9.4, 0, 5, 10), 1.06, P.plum, P.mint, 2)
			Goods.windowPack(c, v3(6, 0, 4.6), 14, 16, 7, P.mustard, "SPARE BOLTS, MIXED")
			for i = 0, 5 do
				c:ball(v3(1.6 + i * 1.8, 1.8 + i % 3 * 1.5, 6), 1, if i % 2 == 0 then L.brass else P.tin, FINE)
			end
		end,
		function() end,
		function(c)
			Goods.car(c, turned(-7, 0, 5, 90), 1.15, P.cream, "racer") -- moon buggy with the moon on top
			c:ball(v3(-8, 10, 5), 3.4, P.grey)
			c:ball(v3(-9.4, 11, 7.6), 0.9, Kit.shade(P.grey, 0.8), FINE)
			c:ball(v3(-6.8, 8.6, 7.8), 0.6, Kit.shade(P.grey, 0.8), FINE)
			Goods.ufo(c, CFrame.new(9.6, 3, 6) * CFrame.Angles(0.5, 0, 0.35), 0.62, P.coral)
		end,
	},
}

-- 4 THINGS THAT GO ----------------------------------------------------------------------------------------------------------
local goers: { { Cell } } = {
	{
		function(c)
			Goods.car(c, turned(-6, 0, 5.6, 68), 1.36, P.teal, "truck")
			for i = 0, 6 do
				c:ball(v3(-10 + i % 3 * 1.7, 7.6 + i % 2, 4 + i % 4 * 0.9), 1.2, P[Goods.RINGS[i % 6 + 1]], FINE)
			end
			for i, q in { { 6, 7 }, { 9, 4 }, { 12, 8 } } do
				c:ball(v3(q[1], 1.2, q[2]), 1.2, P[Goods.RINGS[i + 2]], FINE)
			end
		end,
		function(c) -- the podium; the winner is a slipper
			for i, q in { { -9, 3 }, { 0, 6 }, { 9, 2 } } do
				c:box(v3(8.6, q[2], 9), v3(q[1], q[2] / 2, 6), P.cream)
				sign(c, v3(q[1], q[2] / 2, 10.6), 3, math.min(q[2], 3), tostring(({ 2, 1, 3 })[i]), P.mustard, P.ink.c, { thick = 0.3 })
			end
			Goods.car(c, turned(-9, 3, 6, 70), 0.78, P.moss, "racer")
			c:egg(v3(8, 3, 4), v3(0, 7.4, 6), P.pink)
			c:egg(v3(4, 3.4, 4.2), v3(1.8, 8.2, 6), P.plum, FINE)
			Goods.car(c, turned(9, 2, 6, 80), 0.78, P.lilac, "racer")
		end,
		function(c)
			Goods.helicopter(c, turned(-6, 0, 5, 60), 0.96, P.mustard)
			Goods.helicopter(c, CFrame.new(10, 1.6, 6) * CFrame.Angles(0.3, 0.9, 0.5), 0.56, P.mint)
		end,
	},
	{
		function(c) -- the jam, and who is in front
			for i = 0, 3 do
				Goods.car(c, turned(-13 + i * 6.6, 0, 6, 90), 0.62, P[Goods.RINGS[i + 1]], if i == 1 then "truck" else "car")
			end
			Goods.snail(c, turned(13, 0, 6, 0), 0.5, P.peach, P.plum)
		end,
		function(c)
			c:cyl(v3(-10, 0, 5), 3.6, 2, P.ink) -- crane lifting a duck
			c:box(v3(5, 5, 5), v3(-10, 4.4, 5), P.mustard)
			c:bar(v3(-9, 6, 5), v3(5, 16, 6), 1.4, 1.4, P.mustard)
			c:rod(v3(5, 16, 6), v3(5, 9.6, 6), 0.15, P.ink, FINE)
			Goods.duck(c, turned(5, 4, 6, 60), 0.62)
			Goods.duck(c, turned(11, 0, 6, 200), 0.62)
			Goods.duck(c, turned(-1.6, 0, 7, 120), 0.5)
		end,
		function(c) -- finished in the shop, by hand, over nine winters
			Goods.glider(c, turned(-7, 0, 5, 28), 1.06, L.oak, P.cream, true)
			Goods.kit(c, turned(9, 0, 4, -8), 11, 15, P.night, "BIPLANE 1:9")
		end,
	},
	{
		function(c) -- rescue ladder, cat on top, cat happy there
			Goods.car(c, turned(-5, 0, 5.6, 90), 1.3, P.coral, "truck")
			for _, z in { 4.4, 6.8 } do
				c:rod(v3(-10, 8, z), v3(9, 16.4, z), 0.3, P.cream, FINE)
			end
			for i = 0, 6 do
				c:rod(v3(-8.6 + i * 2.7, 8.6 + i * 1.2, 4.4), v3(-8.6 + i * 2.7, 8.6 + i * 1.2, 6.8), 0.2, P.cream, FINE)
			end
			Goods.plush(c, turned(11.6, 0, 5, -20), 0.6, P.honey, { ears = "point" })
		end,
		function(c)
			c:box(v3(33, 1.4, 11), v3(0, 0.7, 6), P.teal, FINE)
			Goods.boat(c, turned(-8, 0.8, 6, 10), 0.95, P.coral, P.cream)
			Goods.boat(c, turned(8, 0.8, 5, -14), 0.68, P.plum, P.mustard)
			c:wedge(v3(0.8, 3, 3), turned(1, 2.6, 9.6, 90), P.grey, FINE) -- a fin. Probably nothing
			for i = 0, 3 do
				c:egg(v3(5, 0.5, 0.8), v3(-13 + i * 8, 1.5, 9 + i % 2 * 1.4), P.paper, FINE)
			end
		end,
		function(c) -- parachute school
			for i, q in { { -11, 8 }, { -1, 11 }, { 9, 5 } } do
				local look = P[Goods.RINGS[i * 2 - 1]]
				c:egg(v3(8, 4, 7), v3(q[1], q[2] + 5, 5), look)
				c:egg(v3(8.1, 4.1, 2), v3(q[1], q[2] + 5, 5), P.cream, FINE)
				for _, s in { -1, 1 } do
					c:rod(v3(q[1] + s * 3.4, q[2] + 4.6, 5), v3(q[1], q[2], 5), 0.12, P.ink, FINE)
				end
				Goods.mouse(c, v3(q[1], q[2] - 3, 5), 0.62, P.honey)
			end
		end,
	},
	{
		function(c)
			c:rod(v3(-12, 4, 2), v3(-12, 4, 9), 4, P.ink) -- tractor
			c:rod(v3(-12, 4, 1.8), v3(-12, 4, 9.2), 2, P.mustard, FINE)
			c:rod(v3(-1, 2.4, 2.6), v3(-1, 2.4, 8.4), 2.4, P.ink)
			c:rod(v3(-1, 2.4, 2.4), v3(-1, 2.4, 8.6), 1.2, P.mustard, FINE)
			c:box(v3(10, 4, 4), v3(-4, 6, 5.5), P.moss)
			c:box(v3(5, 6, 4.6), v3(-10, 9.4, 5.5), P.moss)
			c:box(v3(4, 3, 4.8), v3(-10, 10.4, 5.5), P.sky, FINE)
			c:cyl(v3(-2, 8, 5.5), 0.5, 4, P.ink, FINE)
			Goods.sheep(c, turned(10, 0, 5, 170), 0.8, P.cream)
		end,
		function() end,
		function(c) -- loop the loop: made it once
			c:hoop(CFrame.new(-3, 8.4, 5), 7.4, 1.6, 14, P.lilac, FINE)
			c:bar(v3(-17, 0.8, 5.6), v3(-4, 0.8, 5.6), 4, 0.5, P.lilac, FINE)
			c:bar(v3(-2, 0.8, 4.6), v3(16, 0.8, 4.6), 4, 0.5, P.lilac, FINE)
			Goods.car(c, CFrame.new(-3, 14, 5) * CFrame.Angles(0, rad(90), 0) * CFrame.Angles(math.pi, 0, 0), 0.48, P.mustard, "racer")
			note(c, 11.6, 13, 0.6, 9, 4, "HELMET FIRST", -3)
		end,
	},
}

-- 5 MAKE A MESS, with one bay that General Rook has already emptied ---------------------------------------------------------------
local function dull(c: Kit, words: string)
	for i = 0, 3 do
		Goods.pack(c, v3(-12.6 + i * 8.4, 0, 5), 7.4, 16, 8, P.grey, Kit.shade(P.grey, 1.1), words)
	end
end
local mess: { { Cell } } = {
	{
		function(c)
			Goods.drum(c, v3(-9, 0, 5.4), 1.05, P.coral)
			Goods.drum(c, v3(3, 0, 6), 0.66, P.teal)
			c:rod(v3(10, 0, 5), v3(10, 9, 5), 0.3, P.tin, FINE)
			c:cyl(v3(10, 9, 5), 4.4, 0.4, L.brass, FINE)
		end,
		function(c)
			Goods.xylophone(c, turned(-5, 0.6, 6, 0), 1.1)
			c:rod(v3(7, 4, 6), v3(14, 4, 6), 0.6, L.brass)
			for i, r in { 1.2, 2, 3 } do
				c:rod(v3(12.6 + i, 4, 6), v3(13.6 + i, 4, 6), r, L.brass, FINE)
			end
			c:rod(v3(8, 2, 6), v3(12, 2, 6), 0.5, L.brass, FINE)
		end,
		function(c)
			Goods.paintSpill(c, v3(-9, 0, 4), 0.95, P.mint, 7.6, 12)
			for i, q in { { 6, 0 }, { 11.6, 0 }, { 8.8, 5.8 } } do
				c:cyl(v3(q[1], q[2], 5), 2.6, 5, P.tin)
				c:cyl(v3(q[1], q[2] + 1, 5), 2.7, 2.6, P[Goods.RINGS[i * 2 - 1]], FINE)
			end
		end,
	},
	{
		function(c) -- model kits: some assembly, some tears
			Goods.kit(c, turned(-11, 0, 4, 6), 11, 15.6, P.teal, "SEAPLANE")
			Goods.kit(c, turned(0.6, 0, 4.6, -4), 11, 14, P.coral, "NIGHT MAIL")
			Goods.kit(c, turned(11, 0, 3.6, -10), 9, 16, P.moss, "GLIDER")
			c:cyl(v3(-4, 0, 9), 0.9, 2.2, P.mustard, FINE)
			c:rod(v3(-1, 0.4, 9), v3(4, 0.4, 10), 0.25, L.oakLight, FINE)
		end,
		function(c)
			Goods.pencils(c, turned(-7, 0, 5, 6), 1.05)
			for i = 0, 2 do -- somebody tried them on the shelf
				c:box(v3(7 - i * 1.6, 0.12, 0.7), CFrame.new(8 + i, 0.1, 4 + i * 2) * CFrame.Angles(0, 0.3 - i * 0.4, 0), P.choc, FINE)
			end
			c:rod(v3(6, 0.8, 9.6), v3(12, 0.8, 8.4), 0.8, P.choc, FINE)
		end,
		function(c) -- a very small grand piano
			c:box(v3(15, 4, 9), v3(-5, 6, 5), P.ink)
			c:box(v3(14, 0.5, 2.6), v3(-5, 7.4, 9.8), P.paper, FINE)
			for i = 0, 6 do
				if i % 4 ~= 2 then
					c:box(v3(0.7, 0.4, 1.5), v3(-11 + i * 2, 7.8, 9.4), P.ink, FINE)
				end
			end
			for _, x in { -11, 1 } do
				c:cyl(v3(x, 0, 8), 0.5, 4, P.ink, FINE)
			end
			c:box(v3(15, 0.6, 8), CFrame.new(-5, 11.4, 3.4) * CFrame.Angles(rad(-50), 0, 0), P.ink, FINE)
			Goods.mouse(c, turned(-4, 8, 9, 180), 0.8, P.cream)
		end,
	},
	{
		function(c)
			dull(c, "PLAIN")
		end,
		function(c)
			dull(c, "BEIGE")
		end,
		function(c)
			dull(c, "SEIZED")
			c:rod(v3(12.6, 16, 9), v3(12.6, 21.6, 9), 0.2, P.tin, FINE)
		end,
	},
	{
		function(c) -- lead soldiers; the fourth has seen the dust
			for i = 0, 5 do
				local down = i == 3
				Goods.soldier(
					c,
					CFrame.new(-13 + i * 5, if down then 1 else 0, 5 + i % 2 * 1.6) * CFrame.Angles(0, 0, if down then rad(-84) else 0),
					1.15,
					if i % 3 == 2 then P.night else P.coral
				)
			end
		end,
		function(c) -- tea set for giants' dolls
			for i, q in { { -12, 1 }, { 10, 0.9 }, { 3, 0.74 } } do
				Props.teacup(c, v3(q[1], 0, 5.4), q[2] * 0.66)
				if i == 1 then
					c:ball(v3(q[1], 5.4, 5.4), 1.2, P.coral, FINE)
				end
			end
			c:egg(v3(7.4, 7, 7), v3(-3.6, 4.6, 4), P.mint)
			c:rod(v3(-6.6, 5, 4.6), v3(-9, 8, 6), 0.6, P.mint, FINE)
			c:ball(v3(-3.6, 8.8, 4), 0.9, L.brass, FINE)
		end,
		function(c)
			Goods.jack(c, turned(-11, 0, 5, 10), 0.86, P.teal, 4.6)
			Goods.jack(c, turned(0, 0, 5, -6), 0.86, P.plum, 0)
			Goods.jack(c, turned(11, 0, 5, -14), 0.86, P.mint, 7.4)
		end,
	},
}

-- 6 OLD FRIENDS ----------------------------------------------------------------------------------------------------------------------
local friends: { { Cell } } = {
	{
		function(c)
			Goods.dino(c, turned(-3, 0, 5.6, -10), 0.98, P.moss, true)
			for i = 0, 1 do
				c:box(v3(4.4, 3.4, 4), turned(11.6 + i * 1.4, 1.7 + i * 3.4, 6, i * 20), P[Goods.RINGS[i + 3]])
				c:box(v3(4.6, 3.5, 0.8), turned(11.6 + i * 1.4, 1.7 + i * 3.4, 6, i * 20), P.cream, FINE)
			end
		end,
		function(c)
			Goods.rings(c, v3(-9, 0, 5.4), 1.02, true)
			Goods.rings(c, v3(3, 0, 5), 0.72)
			c:hoop(CFrame.new(11.6, 1, 7) * CFrame.Angles(rad(90), 0, 0), 2.4, 1.4, 10, P.mint, FINE)
		end,
		function(c)
			Goods.horse(c, turned(-2, 0, 5.6, 78), 0.86, P.honey)
		end,
	},
	{
		function(c)
			for i, s in { 1.2, 0.98, 0.76, 0.56, 0.38 } do
				Goods.nesting(c, v3(({ -12, -3.6, 3.4, 8.8, 12.8 })[i], 0, 5.4), s, P[Goods.RINGS[(i * 2) % 6 + 1]])
			end
		end,
		function(c)
			Goods.globeSnow(c, v3(-10.6, 0, 5.4), 1.3, P.teal, 1)
			Goods.globeSnow(c, v3(0, 0, 5), 1.05, L.oak, 2)
			Goods.globeSnow(c, v3(10, 0, 5.4), 1.18, P.coral, 3)
			note(c, 10, 15, 0.6, 10, 3.4, "ONE SOCK, WINTER", 2)
		end,
		function(c)
			Goods.plush(c, turned(-10.6, 0, 5, 12), 1.04, P.choc, { ears = "round", scarf = P.mustard })
			for i = 0, 2 do
				Goods.plush(
					c,
					turned(-0.4 + i * 6.2, 0, 5, -8 - i * 6),
					0.62 - i * 0.1,
					P.honey,
					{ ears = if i == 2 then "long" else "round" }
				)
			end
		end,
	},
	{
		function(c) -- doll's house, ground floor; the family has moved upstairs
			c:box(v3(24, 18.6, 1), v3(-3, 9.3, 1.4), P.pink)
			for _, x in { -15, -3, 9 } do
				c:box(v3(0.8, 18.6, 9), v3(x, 9.3, 6), P.cream)
			end
			c:box(v3(25, 0.8, 9.4), v3(-3, 9, 6), P.cream)
			c:box(v3(25, 0.8, 9.4), v3(-3, 18.4, 6), P.cream)
			c:box(v3(5, 2.4, 3), v3(-9, 1.4, 5), P.teal, FINE) -- bath
			c:box(v3(4, 1, 7), v3(3, 0.9, 6), P.plum, FINE)
			c:box(v3(6, 0.6, 3), v3(-9, 11.6, 5), L.oak, FINE)
			for _, x in { -11, -7 } do
				c:cyl(v3(x, 9.4, 5), 0.3, 2, L.oak, FINE)
			end
			c:box(v3(2.4, 3.4, 0.3), v3(3, 13.8, 2.2), P.mustard, FINE)
			Goods.mouse(c, turned(2, 1.4, 6, -20), 0.6, P.grey)
			c:ball(v3(-9, 16.8, 5), 0.8, P.glow, FINE)
			c:ball(v3(3, 7.4, 5), 0.8, P.glow, FINE)
			note(c, 13.4, 6, 8, 6, 5, "TO LET", -6)
		end,
		function(c) -- the ark and its queue
			c:egg(v3(20, 8, 9), v3(-6, 4, 5), L.oak)
			c:box(v3(18, 3, 8.6), v3(-6, 6.4, 5), L.oakLight)
			c:box(v3(9, 4, 5), v3(-7, 9.6, 5), P.cream)
			for _, s in { -1, 1 } do
				c:wedge(v3(10, 2.6, 3.4), turned(-7, 12.8, 5 + s * 1.7, if s == 1 then 180 else 0), P.coral, FINE)
			end
			Goods.sheep(c, turned(8, 0, 6, 180), 0.44, P.cream)
			Goods.sheep(c, turned(13, 0, 6, 180), 0.44, P.cream)
			c:rod(v3(-1, 8, 5), v3(1.6, 14, 5), 0.6, P.mustard, FINE)
			c:egg(v3(3, 1.6, 1.4), v3(2.4, 14.4, 5), P.mustard, FINE)
		end,
		function(c)
			Goods.wagon(c, turned(-10, 0, 5.6, 90), 1.05, P.teal, "engine")
			Goods.wagon(c, turned(1, 0, 5.6, 90), 0.98, P.mustard, "logs")
			Goods.wagon(c, turned(11.4, 0, 5.6, 82), 0.98, P.coral, "coal")
		end,
	},
	{
		function(c) -- which came first?
			c:egg(v3(8, 7, 9), turned(-9, 4.6, 5, 70), P.cream)
			c:ball(v3(-5, 9, 6), 2, P.cream, FINE)
			c:wedge(v3(1, 1.4, 1.6), CFrame.new(-2.8, 9, 6.6) * CFrame.Angles(0, rad(-110), 0), P.mustard, FINE)
			c:egg(v3(0.8, 2, 2.4), v3(-5, 11, 6), P.coral, FINE)
			c:ball(v3(-4.4, 9.6, 7.8), 0.35, P.ink, FINE)
			for i = 0, 1 do
				c:egg(v3(4, 5, 4), v3(3.6 + i * 7, 2.5, 5.6), P.paper)
			end
			c:egg(v3(3, 2.6, 3), v3(10.6, 5.4, 5.6), P.mustard, FINE)
		end,
		function(c)
			Goods.blocks(c, v3(-1, 0, 5.4), 0.98, "SORRY")
			Goods.blocks(c, turned(3, 4.9, 5, 6), 0.7, "NOT")
			Goods.mouse(c, v3(-11, 4.9, 5), 0.9, P.choc)
		end,
		function(c)
			c:rod(v3(-15, 9, 5), v3(15, 9, 5), 0.3, L.oak, FINE) -- string puppets, tangled
			for i, q in { { -10, 0 }, { -1, 1.6 }, { 8, 0.6 } } do
				local x, y, look = q[1], q[2], P[Goods.RINGS[i * 2]]
				c:box(v3(3.4, 4, 2.6), CFrame.new(x, 4 + y, 6) * CFrame.Angles(0, 0, rad(i * 8 - 14)), look)
				c:ball(v3(x, 7.6 + y, 6), 1.7, P.peach, FINE)
				c:egg(v3(3.6, 1.8, 3.4), v3(x, 9 + y, 5.8), P.ink, FINE)
				for _, s in { -1, 1 } do
					c:rod(v3(x + s * 1, 2.4 + y, 6), v3(x + s * 1.4, 0.2, 6.6), 0.4, look, FINE)
					c:rod(v3(x + s * 1.8, 5.4 + y, 6), v3(x + s * 3.4, 7 + y, 6.6), 0.4, look, FINE)
					c:rod(v3(x + s * 3.4, 7 + y, 6.6), v3(x + s * 2, 17, 5), 0.08, P.cream, FINE)
				end
				c:box(v3(6, 0.5, 0.8), v3(x, 17, 5), L.oak, FINE)
			end
		end,
	},
}

type Side = { cells: { { Cell } }, paint: Look, name: string }
-- x: the middle. west/east: what each side sells. hole: bay whose second board stands open right through.
local function shelf(root: Kit, name: string, x: number, west: Side, east: Side, hole: number?)
	local k = root:group(name, v3(x, 0, 0))
	local back = FRONT - BAY * 4
	local wood: Look = { c = rgb(94, 64, 46), m = Enum.Material.Wood, r = 0.06 }
	k:span(-DEEP + 1, 0, back + 0.6, DEEP - 1, 5, FRONT - 0.6, L.oakDark)
	-- solid, unseen
	local solid: Kit.Opts = { q = true, shadow = false, name = "ShelfSolid" }
	if hole then
		local z1, z0 = FRONT - BAY * (hole - 1) - 1, FRONT - BAY * hole + 1
		k:span(-DEEP, 0, back, DEEP, 27, FRONT, CLEAR, solid)
		k:span(-DEEP, 49, back, DEEP, 72, FRONT, CLEAR, solid)
		k:span(-DEEP, 27, z1, DEEP, 49, FRONT, CLEAR, solid)
		k:span(-DEEP, 27, back, DEEP, 49, z0, CLEAR, solid)
	else
		k:span(-DEEP, 0, back, DEEP, 72, FRONT, CLEAR, solid)
	end
	-- boards run through, uprights stand proud; the back wall is painted per aisle
	for i, y in { 6, 27, 50, 72 } do
		k:span(-DEEP, y - 1.2, back, DEEP, y, FRONT, wood, { shadow = i == 4 })
	end
	for i = 0, 4 do
		local z = FRONT - BAY * i
		local z0 = math.clamp(z - 0.8, back, FRONT - 1.6)
		k:span(-DEEP - 0.5, 0, z0, DEEP + 0.5, 74, z0 + 1.6, wood)
		for _, s in { -1, 1 } do
			k:ball(v3(s * (DEEP - 1), 75.4, z0 + 0.8), 1.5, L.brass, FINE)
		end
	end
	-- one mesh a bay has boards, uprights, knobs, price rails and tickets
	local meshed: BasePart? = nil
	for i = 1, 4 do
		meshed = k:sculpt("store", "bay", v3(0, 0, FRONT - BAY * i))
	end
	for s, side in { west, east } do
		local dir = if s == 1 then -1 else 1
		for bay = 1, 4 do
			local z1, z0 = FRONT - BAY * (bay - 1) - 0.8, FRONT - BAY * bay + 0.8
			local paint = Kit.shade(side.paint, 1 - bay % 2 * 0.06)
			if bay == hole then
				k:span(0, 6, z0, dir * 0.6, 26, z1, paint, { shadow = false })
				k:span(0, 50, z0, dir * 0.6, 71, z1, paint, { shadow = false })
			else
				k:span(0, 6, z0, dir * 0.6, 71, z1, paint, { shadow = false })
			end
			for level = 1, 3 do
				if bay == hole and level == 2 then
					continue
				end
				local out = v3(dir, 0, 0)
				local frame = Kit.wallFrame(v3(dir * 0.6, LEVEL[level], (z0 + z1) / 2), out)
				local cell = k:group("Goods", frame)
				side.cells[bay][level](cell)
				-- a warm strip under the board above, shaded by a little rail
				local top = ({ 25.8, 48.8, 70.8 })[level] - LEVEL[level]
				cell:box(v3(31, 0.5, 0.9), v3(0, top - 0.3, 9.6), P.glow, { shadow = false, light = true })
			end
		end
		-- price rails, with a few tickets that slipped
		local rails = k:mark()
		for i, y in { 6, 27, 50 } do
			local x0 = dir * DEEP
			if hole and i == 2 then
				k:span(x0, y - 1.7, FRONT - BAY * (hole - 1), x0 + dir * 0.5, y + 0.1, FRONT, L.brass, FINE)
			else
				k:span(x0, y - 1.7, back, x0 + dir * 0.5, y + 0.1, FRONT, L.brass, FINE)
			end
			for j = 0, 4 do
				local z = FRONT - 9 - j * 29 - (i * 7 + s * 5 + j * 11) % 13
				if not (hole and i == 2 and z < FRONT - BAY * (hole - 1)) then
					k:box(
						v3(0.3, 1.7, 3.4),
						CFrame.new(x0 + dir * 0.7, y - 0.8, z) * CFrame.Angles(rad((i * j * 7) % 9 - 4), 0, 0),
						if (i + j + s) % 4 == 0 then P.coral else P.paper,
						FINE
					)
				end
			end
		end
		if meshed then
			k:strip(rails)
		end
		-- the band along the top wears the aisle's colour
		k:span(dir * DEEP, 71.4, back, dir * (DEEP + 0.7), 76, FRONT, side.paint, FINE)
	end
end

-- What was pushed through the hole: lies below it, on the floor and hanging on the edge
local function pushedOut(root: Kit, x: number, dir: number)
	local k = root:group("PushedOut", v3(x, 0, -80)):fine()
	for i, q in { { 5, 0, 9, 20 }, { 9, 0, -7, -50 }, { 8, 0, 2, 70 } } do
		local look = P[Goods.RINGS[i * 2 - 1]]
		k:box(v3(7, 5, 9), CFrame.new(dir * q[1], 2.6, q[3]) * CFrame.Angles(0, rad(q[4]), 0), look)
		k:box(v3(7.1, 1.4, 9.1), CFrame.new(dir * q[1], 3.4, q[3]) * CFrame.Angles(0, rad(q[4]), 0), P.cream, FINE)
	end
end

function Shelves.build(root: Kit)
	local cream = Kit.shade(P.cream, 0.84)
	shelf(root, "ShelfA", -160, { cells = cuddles, paint = Kit.shade(P.pink, 0.72), name = "Cuddles" }, {
		cells = games,
		paint = Kit.shade(P.plum, 0.95),
		name = "Games",
	}, 4)
	shelf(root, "ShelfB", -92, { cells = robots, paint = Kit.shade(P.night, 1.3), name = "Robots" }, {
		cells = goers,
		paint = Kit.shade(P.mustard, 0.72),
		name = "ThingsThatGo",
	}, 4)
	shelf(
		root,
		"ShelfC",
		96,
		{ cells = mess, paint = Kit.shade(P.teal, 0.95), name = "MakeAMess" },
		{ cells = friends, paint = cream, name = "OldFriends" }
	)
	-- the ends: what the shop is proud of, and what it is sorry about
	local e = root:group("ShelfEndC", v3(96, 0, 46.6))
	e:span(-11, 34, 0, 11, 70, 0.6, Kit.shade(P.teal, 0.8), FINE)
	sign(e, v3(0, 61, 0.9), 15, 8, "NEW! IMPROVED! EXACTLY THE SAME!", P.mustard, P.ink.c, { turn = -2 })
	local plan = e:at(CFrame.new(0, 43, 0.8) * CFrame.Angles(0, 0, rad(-3))) -- blueprint of something that never flew
	plan:box(v3(19, 17, 0.3), Vector3.zero, Kit.paint(P.night, rgb(38, 66, 98)), FINE)
	for i = 0, 3 do
		plan:box(v3(18.6, 0.12, 0.34), v3(0, -6.6 + i * 4.4, 0), P.sky, FINE)
		plan:box(v3(0.12, 16.6, 0.34), v3(-7 + i * 4.7, 0, 0), P.sky, FINE)
	end
	Goods.sideView(plan, CFrame.new(0, 0.6, 0.35), 15.4, P.cream, true)
	plan:box(v3(14.6, 0.16, 0.4), v3(0, -6, 0), P.cream, FINE) -- how long: very
	for _, s in { -1, 1 } do
		plan:box(v3(0.16, 1.2, 0.4), v3(s * 7.3, -6, 0), P.cream, FINE)
	end
	local a = root:group("ShelfEndA", v3(-160, 0, 46.6))
	a:span(-11, 20, 0, 11, 70, 0.6, Kit.shade(P.pink, 0.7), FINE)
	sign(a, v3(0, 61, 0.9), 21, 11, "HUGS ARE FREE. TEDDIES ARE NOT.", P.paper, P.ink.c, { turn = 2 })
	for i = 0, 6 do -- how tall are you, in ducks?
		a:span(-9, 24 + i * 4.4, 0.5, -9 + (if i % 2 == 0 then 6 else 4), 24.6 + i * 4.4, 0.8, P.cream, FINE)
	end
	sign(a, v3(4, 40, 0.9), 9, 11, "YOU MUST BE\n4 DUCKS TALL\nTO COMPLAIN", P.mint, P.ink.c, { turn = -2 })
	for i, q in
		{
			{ -160, P.plum, "STAFF PICK: NAPS" },
			{ -92, P.night, "ROBOTS: NO REFUNDS, THEY REMEMBER" },
			{ 96, P.teal, "LAST ONE. (WE HAVE 40.)" },
		} :: { { any } }
	do
		local b = root:group("ShelfBackEnd", CFrame.new(q[1], 0, -98.6) * CFrame.Angles(0, math.pi, 0))
		b:span(-11, 24, 0, 11, 70, 0.6, Kit.shade(q[2], 0.9), FINE)
		sign(b, v3(0, 56, 0.9), 14, 9, q[3], P.cream, P.ink.c, { turn = i * 2 - 4 })
	end
	pushedOut(root, -148, 1)
	pushedOut(root, -80, 1)
	-- the General's order, signed
	local k = root:group("Notice", CFrame.new(83.2, 0, -44) * CFrame.Angles(0, rad(-90), 0))
	sign(k, v3(0, 60, 1.4), 24, 8, "THIS AISLE BELONGS TO ME.\nGENERAL ROOK", P.paper, Goods.BROWN, {
		font = Enum.Font.SpecialElite,
		turn = -2,
	})
end

return Shelves
