--!strict
-- The Egypt room: a worn sandstone pyramid with a tunnel, a sphinx, gilded coffins, a sun barque and a temple front.
local Kit = require(script.Parent.Parent.Parent.House.Kit)
local Bits = require(script.Parent.Bits)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L, P = Kit.L, Bits.P
local FLAT, SOLID, QUIET = Bits.FLAT, Bits.SOLID, Bits.QUIET
local flat = Bits.flat
local CLAY, OCHRE, WHITE = flat(136, 70, 50), flat(172, 124, 62), flat(188, 176, 150)
local KOHL = flat(30, 28, 34, 0.06)
local GILT: Look = { c = rgb(204, 156, 72), m = Enum.Material.SmoothPlastic, r = 0.2 } -- gold on egg shapes

local Egypt = {}

local function pyramid(root: Kit)
	local k = root:group("Pyramid", v3(248, 0, -40))
	local rng = k.rng
	for i = 0, 8 do
		local h = 42 - i * 4.4
		local look = Kit.shade(P.sandstone, if i % 2 == 0 then 1 else 0.93)
		local y = i * 8
		if y < 32 then
			k:span(-h, y, -h, h, y + 8, -14, look, SOLID)
			k:span(-h, y, 14, h, y + 8, h, look, SOLID)
		else
			k:span(-h, y, -h, h, y + 8, h, look, SOLID)
		end
		-- joints and a few blocks that stick out
		local n = math.max(2, math.floor(h / 6))
		for _, s in { -1, 1 } do
			for j = 1, n - 1 do
				local x = -h + 2 * h * (j + rng:NextNumber(-0.2, 0.2)) / n
				k:span(x - 0.25, y, s * h, x + 0.25, y + 7.2, s * (h + 0.12), P.sandstoneDark, FLAT)
			end
			-- four and a half thousand years: blocks have slid, sunk and lost their corners
			for _ = 1, if i < 7 then 2 else 1 do
				local x, w = rng:NextNumber(-h * 0.85, h * 0.85), rng:NextNumber(4, 9)
				k:box(
					v3(w, rng:NextNumber(4, 7.4), 1.8),
					CFrame.new(x, y + 3.8, s * (h + rng:NextNumber(-0.4, 0.5)))
						* CFrame.Angles(0, rng:NextNumber(-0.04, 0.04), rng:NextNumber(-0.02, 0.02)),
					Kit.shade(look, rng:NextNumber(0.8, 1.12)),
					FLAT
				)
			end
			do
				local z = rng:NextNumber(15, math.max(16, h * 0.9)) * (if rng:NextNumber() > 0.5 then 1 else -1)
				if math.abs(z) < h and (y >= 48 or math.abs(z) > 21) then
					k:box(
						v3(1.8, rng:NextNumber(4, 7), rng:NextNumber(4, 8)),
						v3(s * (h + rng:NextNumber(-0.3, 0.5)), y + 3.8, z),
						Kit.shade(look, rng:NextNumber(0.8, 1.12)),
						FLAT
					)
				end
			end
			if i > 0 and i < 8 then -- rubble on the steps
				local x = rng:NextNumber(-h, h)
				k:box(v3(3, 1.8, 2.2), CFrame.new(x, y + 0.8, s * (h + 2)) * CFrame.Angles(0.2, x, 0.3), Kit.shade(look, 0.92), FLAT)
			end
		end
	end
	-- doorways
	for _, s in { -1, 1 } do
		local f = k:at(CFrame.new(s * 42, 0, 0) * CFrame.Angles(0, s * math.pi / 2, 0))
		for _, x in { -16, 16 } do
			f:span(x - 2.2, 0, -2, x + 2.2, 32, 2, P.lapis, FLAT)
			f:span(x - 2.6, 32, -2.4, x + 2.6, 35, 2.6, P.gold, FLAT)
		end
		f:span(-20, 35, -2, 20, 41, 2.4, P.sandstoneDark, FLAT)
		-- the winged sun, over every door in Egypt
		f:rod(v3(0, 38, 2.2), v3(0, 38, 3), 2.5, P.gold, FLAT)
		for _, d in { -1, 1 } do
			for i = 0, 6 do
				f:box(
					v3(1.9, 4.2 - i * 0.34, 0.5),
					CFrame.new(d * (3.4 + i * 1.8), 38.4 - i * 0.12, 2.6) * CFrame.Angles(0, 0, d * (0.2 + i * 0.05)),
					if i % 2 == 0 then P.lapis else P.gold,
					FLAT
				)
			end
		end
	end
	k:sculpt("halls", "pyramid")
	-- inside: a painted frieze on both sides, gold in a niche, two lamps
	for _, s in { -1, 1 } do
		k:span(-40, 20, s * 13.7, 40, 21, s * 14, P.lapis, FLAT)
		k:span(-40, 6, s * 13.7, 40, 7, s * 14, P.lapis, FLAT)
		for i = 0, 7 do
			k:box(
				v3(3, 3, 0.4),
				CFrame.new(-31 + i * 9, 13.4, s * 13.8) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.78 else 0),
				if i % 3 == 0 then P.gold else CLAY,
				FLAT
			)
		end
	end
	for _, x in { -20, 20 } do
		local glow = k:ball(v3(x, 30, 0), 1.2, P.lampGlow, FLAT)
		k:lamp(glow, 34, 1.5, rgb(255, 176, 96))
	end
	k:span(-10, 0, -14, 10, 0.2, 14, P.sand, FLAT)
end

-- Carved from one block: long paws, a pleated headcloth, a calm worn face. The nose has its own case next door.
local function sphinx(root: Kit)
	local k = root:group("Sphinx", CFrame.new(252, 0, 52) * CFrame.Angles(0, rad(-90), 0)) -- looks towards the gate (-x)
	local s = P.sandstone
	local stone, shade, blue = flat(172, 142, 102), flat(142, 114, 82), flat(66, 88, 116)
	k:box(v3(26, 3, 66), v3(0, 1.5, 0), P.sandstoneDark, QUIET)
	k:box(v3(27, 0.6, 67), v3(0, 0.3, 0), P.marbleGreen, FLAT)
	k:box(v3(15, 14, 40), v3(0, 10, -8), s, SOLID)
	k:egg(v3(17, 17, 44), v3(0, 12, -10), stone)
	k:egg(v3(16, 17, 16), v3(0, 14, 6), stone, FLAT) -- chest
	for _, d in { -1, 1 } do
		k:box(v3(5, 5, 28), v3(d * 7.4, 5.5, 18), s, QUIET)
		k:rod(v3(d * 7.4, 8, 4), v3(d * 7.4, 8, 31), 2.4, stone, FLAT)
		for i = -1, 1 do
			k:egg(v3(1.7, 4, 5), v3(d * 7.4 + i * 1.65, 5.2, 32), stone, FLAT)
			k:egg(v3(0.5, 0.7, 1.2), v3(d * 7.4 + i * 1.65, 4.4, 34.3), shade, FLAT)
		end
		k:egg(v3(8, 14, 17), v3(d * 7.4, 10, -20), stone)
		k:egg(v3(4.4, 4, 13), v3(d * 9, 5, -12), stone, FLAT)
		for i = 0, 4 do -- ribs of weathering along the flank
			k:rod(v3(d * 8.1, 6 + i * 2.4, -4 - i), v3(d * 8.4, 6.4 + i * 2.4, -16 + i), 0.34, shade, FLAT)
		end
	end
	k:hoop(CFrame.new(9, 5.4, -24) * CFrame.Angles(math.pi / 2, 0, 0), 7, 1.8, 10, stone, FLAT, -60, 100)
	local h = k:at(v3(0, 27, 10))
	h:box(v3(13, 14, 11), v3(0, 0, 0), Bits.CLEAR, QUIET)
	h:egg(v3(10.6, 14, 11), v3(0, -0.4, 0.8), stone)
	h:egg(v3(8.6, 7, 9), v3(0, -4, 1.4), stone, FLAT) -- jaw
	h:rod(v3(0, -10, 0), v3(0, -4, 0), 4, stone, FLAT)
	-- the headcloth: crown, brow band, pleats that fan out and fall to the chest
	h:egg(v3(15, 12, 13), v3(0, 3, -2), stone, FLAT)
	h:box(v3(11.4, 1.5, 1.4), CFrame.new(0, 4.6, 5.4) * CFrame.Angles(-0.12, 0, 0), shade, FLAT)
	for _, d in { -1, 1 } do
		for i = 0, 11 do
			local t = i / 11
			h:box(
				v3(1.1, 11.6 - t * 1.4, 1.2),
				CFrame.new(d * (5.6 + t * 4), 0.6 - t * 3.2, 3.2 - t * 5.4) * CFrame.Angles(0, d * 0.5, d * (0.12 + t * 0.2)),
				if i % 2 == 0 then stone else blue,
				FLAT
			)
		end
		h:box(v3(3.8, 9, 1.4), CFrame.new(d * 5.2, -9.4, 4.8) * CFrame.Angles(-0.1, 0, 0), stone, FLAT)
		for i = 0, 4 do
			h:box(v3(3.9, 0.7, 1.5), CFrame.new(d * 5.2, -6.2 - i * 1.7, 4.86) * CFrame.Angles(-0.1, 0, 0), blue, FLAT)
		end
		-- carved eyes: only an edge above and below, no paint
		h:egg(v3(3.1, 1.3, 1), CFrame.new(d * 2.5, 1.2, 5.6) * CFrame.Angles(0, d * 0.35, d * -0.06), Kit.shade(stone, 0.88), FLAT)
		h:box(v3(3.3, 0.3, 0.7), CFrame.new(d * 2.5, 1.9, 5.8) * CFrame.Angles(0, d * 0.35, d * -0.06), shade, FLAT)
		h:box(v3(3.4, 0.5, 0.8), CFrame.new(d * 2.5, 3, 5.7) * CFrame.Angles(0, d * 0.35, d * -0.1), stone, FLAT)
		h:egg(v3(1, 2.8, 2), v3(d * 5.6, 0.8, 1.8), stone, FLAT)
	end
	h:egg(v3(2.2, 3, 0.9), v3(0, -0.6, 6), shade, FLAT) -- where the nose was
	h:egg(v3(3.4, 0.8, 0.9), v3(0, -3.5, 5.7), Kit.shade(stone, 0.9), FLAT)
	h:egg(v3(2.8, 0.7, 0.9), v3(0, -4.2, 5.6), Kit.shade(stone, 0.94), FLAT)
	h:box(v3(1.6, 3.2, 1.2), CFrame.new(0, 6.8, 5.2) * CFrame.Angles(-0.2, 0, 0), stone, FLAT) -- stump of the cobra
	Bits.case(root, "NoseCase", CFrame.new(206, 0, 88) * CFrame.Angles(0, rad(180), 0), 13, 11, 9, 11, "NOSE (FOUND 1926)", function(c)
		c:egg(v3(7, 2.4, 6), v3(0, 0.8, 0), P.rope)
		c:wedge(v3(2.6, 4.6, 2.6), CFrame.new(0, 4, 0) * CFrame.Angles(0, math.pi, 0.1), stone)
		for _, d in { -1, 1 } do
			c:egg(v3(1.6, 1.5, 2), v3(d * 1.1, 2.4, -0.4), stone)
		end
	end)
	Bits.spot(root, v3(206, 56, 34), v3(240, 24, 52), 3.4, 62, rgb(255, 208, 150))
end

-- A calm gilded face with its striped headcloth; the pen's z looks out. One unit wide = 1.
local function mask(k: Kit, stripe: Look)
	k:egg(v3(9.4, 11.6, 4.4), v3(0, 0, 0), GILT, FLAT)
	k:egg(v3(12.6, 10, 4), v3(0, 3.2, -1), GILT, FLAT)
	for _, d in { -1, 1 } do
		for i = 0, 5 do -- cloth, in bars
			k:box(
				v3(2.7 - i * 0.08, 1.5, 2.6),
				CFrame.new(d * (5.7 + i * 0.12), 4 - i * 1.55, 0) * CFrame.Angles(0, d * 0.4, d * 0.1),
				if i % 2 == 0 then stripe else P.gold,
				FLAT
			)
		end
		k:box(v3(2.3, 6, 1), v3(d * 4.6, -7.6, 1), stripe, FLAT)
		for i = 0, 2 do
			k:box(v3(2.4, 0.6, 1.1), v3(d * 4.6, -5.8 - i * 1.7, 1.02), P.gold, FLAT)
		end
		-- long painted eyes, half closed
		k:egg(v3(2.5, 0.9, 0.6), CFrame.new(d * 2.1, 0.7, 1.95) * CFrame.Angles(0, d * 0.3, d * -0.05), WHITE, FLAT)
		k:egg(v3(0.95, 0.85, 0.5), CFrame.new(d * 2, 0.7, 2.14) * CFrame.Angles(0, d * 0.3, 0), KOHL, FLAT)
		k:box(v3(3, 0.24, 0.4), CFrame.new(d * 2.3, 1.2, 1.96) * CFrame.Angles(0, d * 0.34, d * -0.08), KOHL, FLAT)
		k:box(v3(1.6, 0.22, 0.4), CFrame.new(d * 3.9, 0.7, 1.4) * CFrame.Angles(0, d * 0.7, 0), KOHL, FLAT)
		k:box(v3(3, 0.34, 0.4), CFrame.new(d * 2.2, 2.2, 1.8) * CFrame.Angles(0, d * 0.34, d * -0.1), P.lapis, FLAT)
	end
	k:box(v3(10.4, 1, 1.2), v3(0, 4.8, 1.1), P.gold, FLAT)
	k:wedge(v3(1.2, 2.6, 1.1), CFrame.new(0, -0.7, 2.3) * CFrame.Angles(0, math.pi, 0), GILT, FLAT)
	k:egg(v3(2.3, 0.7, 0.5), v3(0, -2.9, 1.96), Kit.shade(GILT, 0.82), FLAT)
	k:box(v3(1.2, 4, 1.1), CFrame.new(0, -7, 2) * CFrame.Angles(-0.12, 0, 0), P.lapis, FLAT) -- false beard
	k:egg(v3(1, 2.4, 1.2), v3(-0.7, 6.2, 1.8), P.gold, FLAT)
	k:egg(v3(1, 2, 1.4), v3(0.7, 6, 1.8), P.gold, FLAT)
end

-- The front of a lid from the collar down: bead rows, crossed arms with crook and flail, wings, one line of writing.
local function lidFront(l: Kit, w: number, stripe: Look)
	local rows = { P.gold, stripe, CLAY, P.gold, stripe }
	for i, c in rows do
		l:hoop(CFrame.new(0, 29.6, 0) * CFrame.Angles(0, 0, 0), 3.4 + i * 1.05, 0.95, 6, c, FLAT, 116, 244)
	end
	for _, d in { -1, 1 } do
		l:rod(v3(d * 5.6, 21, 0.4), v3(d * -2.4, 23.4, 0.8), 0.95, GILT, FLAT)
		l:ball(v3(d * -2.6, 23.5, 0.9), 1.15, GILT, FLAT)
		l:rod(v3(d * -2.2, 21, 1.4), v3(d * -4.6, 28, 1.2), 0.3, P.gold, FLAT)
		for i = 0, 4 do -- folded wings
			l:box(
				v3(6.2 - i * 0.7, 1.2, 0.4),
				CFrame.new(d * (3.4 - i * 0.12), 17.6 - i * 1.5, 0) * CFrame.Angles(0, 0, d * (0.3 - i * 0.05)),
				if i % 2 == 0 then P.lapis else P.gold,
				FLAT
			)
		end
		l:span(d * (w - 0.7), 3, -0.2, d * w, 20, 0.4, P.gold, FLAT)
	end
	l:hoop(CFrame.new(2.6, 27.8, 1.2), 0.9, 0.3, 6, P.gold, FLAT, -120, 100)
	l:span(-1.5, 2.4, -0.2, 1.5, 10, 0.3, P.gold, FLAT)
	for i = 0, 4 do -- the writing
		l:box(v3(if i % 2 == 0 then 1.7 else 0.9, 0.6, 0.3), v3(if i % 3 == 0 then 0.3 else -0.2, 3.4 + i * 1.4, 0.3), KOHL, FLAT)
	end
end

-- A standing coffin in the pen's wall plane. The third is open: linen, and nothing else.
local function coffin(root: Kit, name: string, at: CFrame, style: number, paint: Look)
	local k = root:group(name, at)
	local w, h = 9, 42
	local stripe = if style == 2 then CLAY else P.lapis
	k:box(v3(24, 2, 13), v3(0, 1, 5), P.marbleGreen, QUIET)
	k:box(v3(24.6, 0.4, 13.6), v3(0, 1.6, 5), P.brass, FLAT)
	k:box(v3(w * 2, h - 8, 7), v3(0, h / 2 - 1, 4), paint, SOLID)
	k:box(v3(12, 5, 8), v3(0, 4.4, 5), paint, FLAT) -- feet
	k:egg(v3(19, 15, 8), v3(0, h - 7, 4), paint)
	local lid = k:at(v3(0, 0, 7.7))
	if style == 3 then
		k:span(-w + 1.4, 4, 7.2, w - 1.4, h - 7, 7.6, KOHL, FLAT)
		lid = k:at(CFrame.new(15, 0, 7.4) * CFrame.Angles(0, 0.35, -0.1))
		lid:box(v3(w * 1.9, h - 8, 1.6), v3(0, h / 2 - 1, -0.9), paint, FLAT)
		lid:egg(v3(18, 14, 3), v3(0, h - 7, -0.9), paint, FLAT)
		local linen, old = flat(176, 162, 130), flat(146, 130, 100)
		k:egg(v3(11, 24, 6), v3(-0.6, 20, 8), linen)
		k:egg(v3(7, 8.6, 6.4), v3(-0.6, 34, 8.6), linen)
		k:egg(v3(8, 15, 5), v3(-0.6, 9.4, 8), linen, FLAT)
		for i = 0, 10 do -- wound round and round
			local y = 4.4 + i * 3.1
			local half = if y > 30 then 3.3 else 5.4 * math.sqrt(math.max(0.2, 1 - ((y - 19) / 19) ^ 2))
			k:box(
				v3(half * 2, 1, 0.8),
				CFrame.new(-0.6, y, 10.5 + (if y > 30 then 0.9 else 0)) * CFrame.Angles(0, 0, if i % 2 == 0 then 0.2 else -0.24),
				if i % 3 == 0 then old else linen,
				FLAT
			)
		end
		for _, d in { -1, 1 } do
			k:rod(v3(-0.6 + d * 5, 24, 9.6), v3(-0.6 - d * 2.4, 21.6, 11.8), 1.3, linen, FLAT)
		end
		k:box(v3(1, 14, 0.3), CFrame.new(5.6, 10, 11) * CFrame.Angles(0.1, 0, 0.14), old, FLAT)
	end
	mask(lid:at(v3(0, 36, 0.4)), stripe)
	lidFront(lid, 8.4, stripe)
end

-- The coffin without a back: straight on to the shop.
local function mummysWay(root: Kit)
	local k = Bits.facing(root:group("MummysWay"), v3(328, 0, -6), -Vector3.xAxis) -- x = z
	local paint = flat(44, 66, 92, 0.05)
	for _, s in { -1, 1 } do
		k:span(s * 13, 0, 0, s * 17, 52, 11, paint, SOLID)
		k:span(s * 13, 4, 11, s * 17, 50, 11.5, P.gold, FLAT)
		for i = 0, 5 do
			k:span(s * 12.7, 10 + i * 7, 1, s * 13, 12 + i * 7, 10, if i % 2 == 0 then P.gold else CLAY, FLAT)
		end
	end
	k:span(-17, 0, 0, 17, 8, 12, P.sandstoneDark, SOLID)
	k:span(-17, 52, 0, 17, 58, 11, paint, SOLID)
	k:span(-12, 58, 0, 12, 63, 10, paint, FLAT)
	k:rod(v3(0, 56, 11), v3(0, 56, 11.8), 3, P.gold, FLAT)
	for _, d in { -1, 1 } do
		for i = 0, 6 do
			k:box(
				v3(1.7, 4.4 - i * 0.4, 0.5),
				CFrame.new(d * (4 + i * 1.6), 56.2 - i * 0.1, 11.2) * CFrame.Angles(0, 0, d * 0.25),
				if i % 2 == 0 then P.gold else CLAY,
				FLAT
			)
		end
	end
	Bits.board(k, CFrame.new(0, 4.4, 12.4), 20, 2.4, "OUT. BACK SOON")
end

-- Picture writing, small and close, as on a real wall. s = height
local function glyph(k: Kit, x: number, y: number, kind: number, look: Look, s: number)
	local g = k:at(v3(x, y, 0.2))
	if kind == 1 then -- bird
		g:egg(v3(0.9, 0.5, 0.2) * s, CFrame.Angles(0, 0, 0.3), look, FLAT)
		g:ball(v3(0.34, 0.34, 0) * s, 0.15 * s, look, FLAT)
		g:box(v3(0.08, 0.4, 0.1) * s, v3(0.05, -0.36, 0) * s, look, FLAT)
	elseif kind == 2 then -- reed
		g:box(v3(0.12, 0.95, 0.12) * s, v3(0, 0, 0), look, FLAT)
		g:egg(v3(0.3, 0.6, 0.14) * s, v3(0.12, 0.24, 0) * s, look, FLAT)
	elseif kind == 3 then -- eye
		g:egg(v3(1, 0.36, 0.14) * s, v3(0, 0.1, 0) * s, look, FLAT)
		g:box(v3(0.1, 0.4, 0.1) * s, CFrame.new(v3(-0.1, -0.24, 0) * s) * CFrame.Angles(0, 0, -0.3), look, FLAT)
	elseif kind == 4 then -- water
		for j = 0, 2 do
			g:box(
				v3(0.4, 0.11, 0.1) * s,
				CFrame.new(v3(-0.3 + j * 0.3, 0, 0) * s) * CFrame.Angles(0, 0, if j % 2 == 0 then 0.6 else -0.6),
				look,
				FLAT
			)
		end
	elseif kind == 5 then -- key of life
		g:hoop(CFrame.new(v3(0, 0.26, 0) * s), 0.2 * s, 0.1 * s, 5, look, FLAT)
		g:box(v3(0.7, 0.12, 0.12) * s, v3(0, 0, 0), look, FLAT)
		g:box(v3(0.12, 0.5, 0.12) * s, v3(0, -0.26, 0) * s, look, FLAT)
	else -- loaf and stroke
		g:box(v3(0.6, 0.26, 0.12) * s, v3(0, -0.2, 0) * s, look, FLAT)
		g:box(v3(0.1, 0.4, 0.12) * s, v3(0, 0.24, 0) * s, look, FLAT)
	end
end

-- One of the painted people of the frieze, seen from the side as they always are.
local function bearer(w: Kit, x: number, y: number, kilt: Look, gift: number)
	local skin = flat(124, 74, 50)
	w:egg(v3(3.2, 5, 0.4), v3(x, y + 6, 0.5), skin, FLAT)
	w:box(v3(3, 3.6, 0.4), CFrame.new(x + 0.2, y + 2.8, 0.55) * CFrame.Angles(0, 0, 0.06), kilt, FLAT)
	w:egg(v3(1.7, 2, 0.4), v3(x + 0.2, y + 9.8, 0.5), skin, FLAT)
	w:egg(v3(2, 2.4, 0.4), v3(x - 0.3, y + 10.2, 0.45), KOHL, FLAT)
	w:box(v3(0.8, 4, 0.3), CFrame.new(x - 1, y - 0.6, 0.45) * CFrame.Angles(0, 0, -0.24), skin, FLAT)
	w:box(v3(0.8, 4, 0.3), CFrame.new(x + 1.4, y - 0.6, 0.45) * CFrame.Angles(0, 0, 0.24), skin, FLAT)
	w:box(v3(4.4, 0.7, 0.3), CFrame.new(x + 2.8, y + 7, 0.7) * CFrame.Angles(0, 0, 0.3), skin, FLAT)
	w:box(v3(1.4, 0.5, 0.35), v3(x, y + 8.4, 0.62), P.gold, FLAT)
	if gift == 1 then
		w:egg(v3(2, 3, 0.5), v3(x + 5, y + 9.4, 0.6), P.gold, FLAT)
	elseif gift == 2 then
		w:box(v3(3.4, 1, 0.4), v3(x + 5, y + 8.4, 0.6), OCHRE, FLAT)
		w:egg(v3(2.6, 1.8, 0.4), v3(x + 5, y + 9.6, 0.6), CLAY, FLAT)
	else
		w:rod(v3(x + 5, y - 2, 0.6), v3(x + 5, y + 12, 0.6), 0.22, P.gold, FLAT)
		w:egg(v3(1.6, 2.6, 0.4), v3(x + 5, y + 12.6, 0.6), P.lapis, FLAT)
	end
end

local function walls(root: Kit)
	local k = root:group("Writing")
	local paints = { flat(128, 84, 58), flat(158, 146, 118), flat(66, 88, 120), flat(158, 122, 66) }
	local n = Bits.facing(k, v3(248, 0, -100), Vector3.zAxis)
	local s = Bits.facing(k, v3(248, 0, 100), -Vector3.zAxis)
	for f, w in { n, s } do
		w:span(-80, 0, 0, 80, 7, 1, P.sandstoneDark, FLAT)
		for _, y in if f == 1 then { 66, 104 } else { 34, 104 } do
			w:span(-80, y, 0, 80, y + 1.6, 0.8, P.lapis, FLAT)
			w:span(-80, y - 1.6, 0, 80, y - 0.4, 0.8, P.gold, FLAT)
		end
		-- a painted field between the two lines: people below, columns of writing above
		local low = if f == 1 then 68 else 36
		w:span(-78, low, 0, 78, 103, 0.3, flat(112, 102, 84), FLAT)
		local tall = 103 - low
		for i = 0, 15 do
			local x = -72.5 + i * 9.6
			w:span(x - 4.8 - 0.14, low + 15, 0.3, x - 4.8 + 0.14, 103, 0.42, P.sandstoneDark, FLAT)
			for r = 0, math.floor((tall - 16) / 9) - 1 do
				if (i * 7 + r * 5) % 9 > 2 then
					glyph(w, x, 98 - r * 9, (i * 5 + r * 3 + f) % 6 + 1, paints[(i * 3 + r) % 4 + 1], 5.4)
				end
			end
		end
		w:span(-78, low + 14.4, 0.3, 78, low + 15.2, 0.6, P.gold, FLAT)
		for i = 0, 6 do
			bearer(w, -70 + i * 22, low + 2.8, if i % 3 == 0 then P.lapis else WHITE, (i * 2 + f) % 3 + 1)
		end
	end
	-- the lower walls are blocks; painted columns stand against them
	for f, w in { n, s } do
		w:span(-80, 7, 0, 80, 32, 0.6, P.sandstone, FLAT)
		w:span(-80, 31, 0, 80, 34, 1.8, P.sandstoneDark, FLAT)
		for r = 0, 2 do
			w:span(-80, 14.6 + r * 6, 0.6, 80, 15 + r * 6, 0.7, P.sandstoneDark, FLAT)
			for i = 0, 9 do
				local x = -76 + i * 16 + r % 2 * 8
				w:span(x - 0.2, 9 + r * 6, 0.6, x + 0.2, 14.6 + r * 6, 0.7, P.sandstoneDark, FLAT)
			end
		end
		for _, x in if f == 1 then { -77, 40, 77 } else { -77, -30, 24, 77 } do
			w:cyl(v3(x, 0, 2), 5, 4, P.sandstoneDark, FLAT)
			w:cyl(v3(x, 4, 2), 3.8, 88, P.sandstone, FLAT)
			for i, c in { CLAY, P.lapis, P.gold, CLAY, P.lapis } do
				w:cyl(v3(x, 40 + i * 7.4 + (if i > 3 then 14 else 0), 2), 4, 2.6, c, FLAT)
			end
			w:lathe(v3(x, 92, 2), { { 4, 2 }, { 4.8, 3 }, { 6, 3 }, { 7.2, 3 } }, P.lapis, FLAT)
			w:cyl(v3(x, 96, 2), 5.8, 1, P.gold, FLAT)
			w:box(v3(12, 5, 8), v3(x, 105.4, 2.6), P.sandstone, FLAT)
		end
	end
	-- east wall: the sun disc, and rays that end in open hands
	local e = Bits.facing(k, v3(328, 88, 6), -Vector3.xAxis)
	e:span(-98, -36, 0, -58, -34, 0.8, P.gold, FLAT)
	e:rod(v3(-10, 6, 0), v3(-10, 6, 0.9), 9.6, P.gold, FLAT)
	e:rod(v3(-10, 6, 0.9), v3(-10, 6, 1.2), 8, GILT, FLAT)
	e:hoop(CFrame.new(-10, 6, 0.4), 11, 0.6, 24, P.lapis, FLAT)
	for i = 0, 10 do
		local a = rad(-90 + (i - 5) * 15)
		local d = v3(math.cos(a), math.sin(a), 0)
		local len = 27 - math.abs(i - 5) * 0.9
		e:rod(v3(-10, 6, 0.3) + d * 12, v3(-10, 6, 0.3) + d * len, 0.32, P.gold, FLAT)
		e:egg(v3(1.5, 2.2, 0.5), CFrame.new(v3(-10, 6, 0.4) + d * (len + 0.8)) * CFrame.Angles(0, 0, a + math.pi / 2), GILT, FLAT)
	end
	-- ceiling: night blue with gold stars between beams
	for i = 0, 5 do
		k:span(176 + i * 28.8, 107, -100, (if i == 5 then 328 else 181 + i * 28.8), 112, 100, P.sandstoneDark, FLAT)
	end
	for i = 0, 4 do
		k:span(181 + i * 28.8, 111.4, -100, 204.8 + i * 28.8, 112, 100, flat(42, 56, 90), FLAT)
		for j = 0, 5 do
			Bits.star(
				k,
				CFrame.new(193 + i * 28.8 + (j % 2) * 8 - 4, 111.2, -82 + j * 33) * CFrame.Angles(math.pi / 2, 0, i + j),
				2,
				P.gold
			)
		end
	end
	-- floor: sand blown over the flagstones
	for i = 0, 5 do
		for j = 0, 5 do
			if (i + j) % 2 == 0 then
				k:box(
					v3(26, 0.1, 28),
					v3(181 + i * 27, 0.05, -86 + j * 28.6),
					Kit.shade(P.sandstoneDark, 1.08 + (i * 3 + j) % 4 * 0.03),
					FLAT
				)
			end
		end
	end
	for i, d in
		{ { 172, -40, 18 }, { 186, -34, 12 }, { 300, -40, 20 }, { 316, -30, 12 }, { 290, 14, 13 }, { 212, 60, 14 }, { 320, 92, 16 } }
	do
		k:cyl(v3(d[1], 0, d[2]), d[3], 0.4 + i * 0.05, P.sand, FLAT)
	end
end

-- The sun's own barque, 40 studs of cedar on steel wires: high papyrus ends, a gilded cabin, eight oars.
local function sunBoat(root: Kit)
	local k = root:group("SunBoat", CFrame.new(288, 93, 76) * CFrame.Angles(0, 0.35, 0) * CFrame.Angles(0, 0, 0.03))
	local wood, dark = L.oakDark, Kit.shade(L.oakDark, 0.76)
	local pts = {
		v3(-24, 11, 0),
		v3(-21, 5, 0),
		v3(-15, 1, 0),
		v3(-8, -1.4, 0),
		v3(0, -2, 0),
		v3(8, -1.4, 0),
		v3(15, 1, 0),
		v3(21, 5, 0),
		v3(24, 12, 0),
	}
	local wide = { 1.6, 3.4, 5.4, 6.6, 6.6, 5.4, 3.4, 1.6 }
	for i = 1, 8 do
		k:bar(pts[i], pts[i + 1], wide[i] * 0.6, 1.4, dark, FLAT)
		for _, d in { -1, 1 } do -- planks of the side, two strakes
			local a, b = v3(0, 0.9, d * wide[i] * 0.42), v3(0, 2.4, d * wide[i] * 0.56)
			k:bar(pts[i] + a, pts[i + 1] + a, 1.4, 1.4, wood, FLAT)
			k:bar(pts[i] + b, pts[i + 1] + b, 0.9, 1.4, Kit.shade(wood, 1.12), FLAT)
			k:bar(pts[i] + b + v3(0, 0.9, 0), pts[i + 1] + b + v3(0, 0.9, 0), 1.1, 0.4, P.gold, FLAT)
		end
	end
	for _, d in { -1, 1 } do -- papyrus flowers at both ends
		k:egg(v3(2, 5, 3), CFrame.new(d * 24.6, 14, 0) * CFrame.Angles(0, 0, d * -0.2), GILT, FLAT)
		for i = -1, 1 do
			k:egg(v3(0.8, 4, 1), CFrame.new(d * 25, 16, i * 1.2) * CFrame.Angles(i * 0.4, 0, d * -0.2), P.lapis, FLAT)
		end
	end
	k:span(-6, 1, -2.8, 6, 8, 2.8, wood, FLAT)
	for i = 0, 4 do
		for _, d in { -1, 1 } do
			k:rod(v3(-6 + i * 3, 0, d * 3.2), v3(-6 + i * 3, 8.6, d * 3.2), 0.34, P.gold, FLAT)
		end
	end
	k:span(-7.4, 8.4, -4, 7.4, 9.2, 4, P.gold, FLAT)
	k:rod(v3(0, 13.4, -0.5), v3(0, 13.4, 0.5), 3.4, { c = rgb(255, 186, 96), m = Enum.Material.Neon }, FLAT)
	k:hoop(CFrame.new(0, 13.4, 0), 3.7, 0.7, 18, P.gold, FLAT)
	for i = 0, 3 do
		local x = -14 + i * 4 + (if i > 1 then 16 else 0)
		for _, d in { -1, 1 } do
			k:rod(v3(x, 5, d * 1.4), v3(x - 4, -5, d * 9), 0.24, wood, FLAT)
			k:egg(v3(0.4, 4.4, 1.3), CFrame.new(x - 4.6, -6.6, d * 10.2) * CFrame.Angles(d * -0.6, 0, -0.3), wood, FLAT)
		end
	end
	for _, d in { -1, 1 } do
		k:rod(v3(d * 14, 3, 0), v3(d * 14, 18, 0), 0.16, L.steel, FLAT)
	end
end

local function treasure(root: Kit)
	local k = root:group("Treasure", v3(318, 0, -72))
	k:egg(v3(20, 7, 18), v3(0, 0.6, 0), P.gold)
	k:egg(v3(11, 8, 10), v3(3, 2, -3), Kit.shade(P.gold, 0.92))
	local rng = k.rng
	for i = 1, 16 do
		local a, r = i * 2.4, 3 + i * 0.5
		k:rod(
			v3(math.cos(a) * r, 3.9 - r * 0.33, math.sin(a) * r),
			v3(math.cos(a) * r + rng:NextNumber(-0.4, 0.4), 4.3 - r * 0.33, math.sin(a) * r + rng:NextNumber(-0.4, 0.4)),
			1.2,
			if i % 3 == 0 then P.brass else P.gold,
			FLAT
		)
	end
	k:lathe(v3(-7, 1, 3), { { 1.4, 0.6 }, { 2.4, 1.4 }, { 2.8, 1.8 }, { 1.6, 1 }, { 2, 0.6 } }, P.gold, FLAT) -- jars of the king's table
	k:lathe(v3(6, 2.4, 5), { { 1, 0.6 }, { 1.8, 1.4 }, { 1.2, 2 }, { 1.6, 0.5 } }, flat(148, 156, 140, 0.08), FLAT)
	k:box(v3(9, 5, 6), CFrame.new(1, 7, -4) * CFrame.Angles(0, 0.4, 0), L.oakDark, FLAT)
	k:box(v3(9.4, 0.8, 6.4), CFrame.new(1, 9.6, -4) * CFrame.Angles(0, 0.4, 0), P.gold, FLAT)
	k:box(v3(9.2, 0.6, 6.2), CFrame.new(1, 6.4, -4) * CFrame.Angles(0, 0.4, 0), P.lapis, FLAT)
	k:rod(v3(7, 2, 4), v3(11, 14, 1), 0.3, P.gold, FLAT)
	k:egg(v3(2.4, 2, 3), v3(2, 6.4, 1.6), L.yellow) -- found in the tomb. Nobody can explain it
	k:ball(v3(2, 7.9, 2.6), 0.95, L.yellow)
	Bits.plaque(k, CFrame.new(-9, 0, 7) * CFrame.Angles(0, -0.7, 0), 10, "GRAVE GOODS\nTOMB OF AN UNKNOWN KING")
end

-- Tall date palm; the crown stays clear of the walls.
local function palm(root: Kit, at: Vector3, h: number, lean: number)
	local k = root:group("Palm", at)
	k:lathe(Vector3.zero, { { 6, 2 }, { 7, 5 }, { 7.6, 1.4 } }, P.lapis, FLAT)
	k:cyl(v3(0, 8.2, 0), 6.6, 0.4, P.sand, FLAT)
	local last = v3(0, 6, 0)
	for i = 1, 5 do
		local p = v3(h * lean * (i / 5) ^ 2, 6 + (h - 6) * i / 5, 0)
		k:rod(last, p, 1.9 - i * 0.16, if i % 2 == 0 then L.oakDark else L.walnut, FLAT)
		k:cyl(p - v3(0, 0.8, 0), 2 - i * 0.14, 1, L.oakDark, FLAT)
		last = p
	end
	for i = 1, 9 do
		local a = i * 0.698
		local d = v3(math.cos(a), 0, math.sin(a))
		local green = flat(58 + i % 3 * 10, 86 + i % 3 * 10, 54)
		local mid = last + d * 7 + v3(0, 4 + i % 2 * 2, 0)
		local tip = last + d * 13 + v3(0, -3 - i % 3 * 2, 0)
		k:egg(v3(2.8, 0.7, 9.4), Kit.along(last, mid), green, FLAT)
		k:egg(v3(3.6, 0.7, 11), Kit.along(mid - d, tip), green, FLAT)
	end
	for i = 0, 2 do
		local a = i * 2.1
		k:ball(last + v3(math.cos(a) * 1.8, -1.6, math.sin(a) * 1.8), 1.3, L.walnut, FLAT)
	end
end

local function pedestal(k: Kit, x: number, z: number, top: number, r: number)
	k:box(v3(r * 2.3, 1.6, r * 2.3), v3(x, 0.8, z), P.sandstoneDark, FLAT)
	k:cyl(v3(x, 1.6, z), r * 0.8, top - 3.6, P.sandstone, SOLID)
	k:cyl(v3(x, top - 5, z), r * 0.86, 1.4, P.lapis, FLAT)
	k:box(v3(r * 2.2, 2, r * 2.2), v3(x, top - 1, z), P.sandstoneDark, SOLID)
end

-- Temple front on the hall's side of the gate, and lintels inside.
local function gate(root: Kit)
	local k = Bits.facing(root:group("TempleGate"), v3(160, 0, 50), -Vector3.xAxis) -- x = z - 50
	for _, s in { -1, 1 } do
		for i = 0, 4 do -- leaning towers, block by block
			k:span(s * 26, i * 18, 0, s * (38 - i * 1.1), i * 18 + 18, 7 - i * 0.6, Kit.shade(P.sandstone, 0.95 + i % 2 * 0.07), QUIET)
		end
		k:span(s * 25.6, 90, -0.2, s * 35, 94, 6.4, P.gold, FLAT)
		-- a jackal on a tall base, black stone with a gold collar
		local f = k:at(CFrame.new(s * 32, 0, 11))
		f:box(v3(9, 18, 9), v3(0, 9, 0), P.sandstoneDark, FLAT)
		f:box(v3(10, 1.4, 10), v3(0, 18, 0), P.gold, FLAT)
		f:egg(v3(5, 10, 6), v3(0, 23.6, -0.6), KOHL)
		f:egg(v3(4, 7, 4), v3(0, 28, 0.6), KOHL, FLAT)
		f:cyl(v3(0, 30.6, 0.8), 1.9, 1, P.gold, FLAT)
		f:egg(v3(3.4, 3.6, 4), v3(0, 33, 1.2), KOHL, FLAT)
		f:egg(v3(1.7, 1.6, 4.4), v3(0, 32.6, 3.8), KOHL, FLAT)
		for _, d in { -1, 1 } do
			f:egg(v3(1, 5, 1.4), CFrame.new(d * 1.2, 36.4, 0.6) * CFrame.Angles(0, 0, d * -0.14), KOHL, FLAT)
			f:rod(v3(d * 1.4, 25, 2.4), v3(d * 1.5, 19, 3), 0.8, KOHL, FLAT)
			f:egg(v3(1.7, 1, 2.6), v3(d * 1.5, 19.1, 3.6), KOHL, FLAT)
		end
		for r = 0, 4 do -- carved writing on the towers
			glyph(k:at(v3(0, 0, 6 - r * 0.5)), s * 29.5, 52 + r * 7, (r * 2 + s + 1) % 6 + 1, P.sandstoneDark, 4.4)
		end
	end
	k:span(-34, 80, 0, 34, 94, 5, P.sandstone, QUIET)
	k:span(-36, 94, -0.2, 36, 98, 7, P.gold, FLAT)
	Bits.board(k, v3(0, 90, 5.4), 34, 4, "ANCIENT EGYPT")
	k:rod(v3(0, 83.6, 5), v3(0, 83.6, 5.8), 2.8, P.gold, FLAT)
	for _, d in { -1, 1 } do
		for i = 0, 9 do
			k:box(
				v3(1.8, 4.6 - i * 0.3, 0.5),
				CFrame.new(d * (3.8 + i * 1.7), 83.8 - i * 0.08, 5.2) * CFrame.Angles(0, 0, d * (0.16 + i * 0.03)),
				if i % 2 == 0 then P.lapis else P.gold,
				FLAT
			)
		end
	end
	-- inside
	local e = Bits.facing(root, v3(169, 0, 50), Vector3.xAxis)
	e:span(-30, 80, 0, 30, 88, 2, P.sandstoneDark, FLAT)
	Bits.board(e, v3(0, 84, 2.4), 24, 3.6, "GREAT HALL")
	for _, s in { -1, 1 } do
		e:cyl(v3(s * 29.4, 0, 3), 3, 74, P.sandstone, FLAT)
		for i, c in { CLAY, P.lapis, P.gold } do
			e:cyl(v3(s * 29.4, 60 + i * 3, 3), 3.2, 1.6, c, FLAT)
		end
		e:lathe(v3(s * 29.4, 74, 3), { { 3.4, 2 }, { 4.6, 2 }, { 5.6, 2 } }, P.lapis, FLAT)
	end
	-- and over the way to the shop
	local w = Bits.facing(root, v3(328, 0, 40), -Vector3.xAxis)
	w:span(-28, 72, 0, 28, 82, 2, P.sandstoneDark, FLAT)
	Bits.board(w, v3(0, 77, 2.4), 46, 5, "EXIT THROUGH THE GIFT SHOP")
	for _, s in { -1, 1 } do
		w:span(s * 25, 0, 0, s * 29, 72, 2, P.lapis, FLAT)
	end
	Bits.arch(w, 0, 50, 72, -8, 0, P.sandstone, P.lapis, 14, false)
	Bits.arch(k, 0, 52, 80, -8, 0, P.sandstone, P.gold, 10, false)
end

function Egypt.build(k: Kit)
	pyramid(k)
	sphinx(k)
	local paints = { flat(40, 66, 108, 0.08), flat(176, 132, 60, 0.18), flat(48, 78, 88, 0.08) }
	coffin(k, "Coffin1", CFrame.new(197, 0, -100), 1, paints[1])
	coffin(k, "Coffin2", CFrame.new(236, 0, -100), 2, paints[2])
	coffin(k, "Coffin3", CFrame.new(266, 0, -100), 3, paints[3])
	mummysWay(k)
	walls(k)
	gate(k)
	sunBoat(k)
	treasure(k)
	pedestal(k, 180, -84, 14, 6)
	pedestal(k, 216, -90, 15, 5)
	pedestal(k, 306, -90, 16, 6)
	pedestal(k, 180, 4, 16, 6)
	k:box(v3(16, 12, 14), v3(306, 6, 86), P.sandstoneDark, SOLID)
	k:box(v3(17, 1.4, 15), v3(306, 11.4, 86), P.lapis, FLAT)
	palm(k, v3(313, 0, 74), 50, 0.12)
	palm(k, v3(184, 0, 91), 44, -0.1)
	for i, p in { v3(300, 34, -80), v3(222, 36, -88), v3(300, 40, 66), v3(200, 40, 84), v3(196, 60, -10), v3(248, 34, 84), v3(262, 86, 10) } do
		k:poolLamp(p, 56, if i % 2 == 0 then 3 else 2, if i % 2 == 0 then rgb(255, 178, 100) else rgb(255, 196, 132))
	end
	for i, z in { 12, 68 } do
		local g = Bits.lantern(k, "EgyptLamp" .. i, v3(322, 60, z), 1, 0.9)
		g:rod(v3(0, -4, 0), v3(6, -6, 0), 0.5, P.brass)
	end
end

return Egypt
