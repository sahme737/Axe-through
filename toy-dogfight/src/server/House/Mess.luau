--!strict
-- A family breakfast gone wrong: eggs on the wall, a pancake on the ceiling, a sock on the lantern.
-- Only for laughs. Thin, high up or on the floor: nothing here can be hit.
local Kit = require(script.Parent.Kit)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local rgb = Color3.fromRGB
local rad = math.rad
local L = Kit.L
local M = Enum.Material

local FLAT: Kit.Opts = { shadow = false }
local egg: Look = { c = rgb(252, 250, 240), m = M.SmoothPlastic, r = 0.06 }
local yolk: Look = { c = rgb(250, 184, 40), m = M.SmoothPlastic, r = 0.1 }
local jam: Look = { c = rgb(186, 30, 52), m = M.SmoothPlastic, r = 0.12 }
local milk: Look = { c = rgb(250, 250, 250), m = M.SmoothPlastic, r = 0.12 }
local batter: Look = { c = rgb(226, 168, 92), m = M.Sand }
local browned: Look = { c = rgb(176, 108, 50), m = M.Sand }
local syrup: Look = { c = rgb(150, 82, 24), m = M.Glass, t = 0.15, r = 0.1 }
local crumb: Look = { c = rgb(238, 206, 146), m = M.Sand }

-- On a surface: z points out of it.
local function friedEgg(k: Kit, at: CFrame, s: number, drip: number)
	local g = k:group("FriedEgg", at)
	g:egg(v3(11, 8.6, 0.7) * s, Vector3.zero, egg, FLAT)
	g:egg(v3(6.4, 7, 0.6) * s, CFrame.new(3.4 * s, 2 * s, 0) * CFrame.Angles(0, 0, 0.5), egg, FLAT)
	g:egg(v3(6, 6, 0.6) * s, v3(-3.4, -2.2, 0) * s, egg, FLAT)
	g:egg(v3(4.4, 4.4, 3) * s, v3(0.4, 0.4, 0.4) * s, yolk)
	if drip > 0 then
		g:egg(v3(1.4, drip, 0.6) * s, v3(-3.4 * s, -4 * s - drip * s * 0.4, 0), egg, FLAT)
	end
end
local function toast(k: Kit, at: CFrame, s: number, top: Look?)
	local g = k:group("Toast", at)
	g:box(v3(8, 7.4, 1.2) * s, Vector3.zero, browned)
	g:egg(v3(8.8, 4.4, 1.2) * s, v3(0, 3.6, 0) * s, browned)
	g:box(v3(6.8, 6.6, 1.3) * s, v3(0, 0.2, 0) * s, crumb, FLAT)
	if top then
		g:egg(v3(5.8, 5.4, 1.7) * s, v3(0.2, 0, 0.1) * s, top, FLAT)
	end
end
-- a trail of sticky paw prints; `at` faces the way the cat went
local function paws(k: Kit, at: CFrame, count: number, look: Look)
	local g = k:group("PawPrints", at)
	for i = 0, count - 1 do
		local p = CFrame.new(if i % 2 == 0 then -2.2 else 2.2, 0.1, -i * 7)
		g:egg(v3(2.8, 0.24, 2.4), p, look, FLAT)
		for t = -1, 1 do
			g:egg(v3(1.1, 0.24, 1.3), p * CFrame.new(t * 1.4, 0, -2 + math.abs(t) * 0.4), look, FLAT)
		end
	end
end
local function sock(k: Kit, at: CFrame, s: number, a: Look, b: Look)
	local g = k:group("Sock", at) -- hangs down from its cuff
	for i = 0, 3 do
		g:cyl(v3(0, -(i + 1) * 2.4 * s, 0), 1.7 * s, 2.42 * s, if i % 2 == 0 then a else b)
	end
	g:egg(v3(3.4, 3.4, 7.4) * s, v3(0, -10.4, 1.8) * s, a)
	g:egg(v3(3.1, 3.1, 3) * s, v3(0, -10.4, 4.2) * s, b)
end

local function kitchen(root: Kit)
	local k = root:group("KitchenMess")
	-- eggs: one slides down the wall, one on the range hood
	friedEgg(k, CFrame.new(-64.4, 93, -12) * CFrame.Angles(0, -math.pi / 2, 0), 1.1, 9)
	friedEgg(k, CFrame.new(-309.6, 76, 12) * CFrame.Angles(0, math.pi / 2, 0), 0.7, 5)
	-- pancakes: one stuck to the ceiling, one over a chair, one worn by a lamp
	local up = k:group("CeilingPancake", v3(-186, 119.4, 52))
	up:cyl(v3(0, -0.9, 0), 6.6, 0.9, browned)
	up:cyl(v3(0, -1.4, 0), 5.8, 0.6, batter)
	up:box(v3(2.4, 1, 2.4), CFrame.new(0.6, -1.8, 0) * CFrame.Angles(0, 0.4, 0), yolk)
	up:rod(v3(4, -1, 1), v3(4, -9, 1), 0.3, syrup)
	up:ball(v3(4, -9.4, 1), 0.7, syrup)
	k:egg(v3(12, 1.4, 12), CFrame.new(-264, 100.2, 14) * CFrame.Angles(0.16, 0, 0.12), batter)
	-- on the table: the milk went over
	local t = k:group("SpiltMilk", v3(-172, 30.4, 20))
	t:egg(v3(12, 0.3, 9), v3(-1, 0, -5.4), milk, FLAT)
	t:egg(v3(7, 0.34, 6), v3(-6, 0, -1), milk, FLAT)
	local jug = t:at(CFrame.new(5, 2.4, -7) * CFrame.Angles(0, 0.5, math.pi / 2))
	jug:lathe(Vector3.zero, { { 1.8, 0.5 }, { 2.4, 2.6 }, { 1.7, 1.6 }, { 2.1, 0.9 } }, L.china)
	-- toast on the clock over the door, toast halfway through the letterbox (Hall), jam side out on the window
	toast(k, CFrame.new(-66.4, 116, 31) * CFrame.Angles(0, -math.pi / 2, 0.25), 0.7)
	toast(k, CFrame.new(-292, 84, 99) * CFrame.Angles(0, math.pi, 0.4), 0.9, jam)
	k:egg(v3(1.6, 9, 0.4), v3(-291, 75, 99), jam, FLAT)
	-- a spoon thrown into the beam, still wobbling
	k:rod(v3(-150, 112, 58), v3(-152, 101, 57), 0.45, L.steel)
	k:egg(v3(3.2, 4.8, 1.2), CFrame.new(-152.6, 98.6, 56.8) * CFrame.Angles(0, 0, -0.18), L.steel)
	-- the cat walked through the jam and off to the hall
	paws(k, CFrame.new(-118, 0, 22) * CFrame.Angles(0, rad(-104), 0), 6, jam)
end

local function hall(root: Kit)
	local k = root:group("HallMess")
	sock(k, CFrame.new(65.2, 88, -50) * CFrame.Angles(0, math.pi / 2, -0.12), 0.8, L.mustard, L.navy) -- the duct ate the other one
	sock(k, CFrame.new(4.4, 107, -110) * CFrame.Angles(0, 0.5, 0.05), 0.95, L.red, L.wool)
	friedEgg(k, CFrame.new(59.4, 50, -55) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(3, 3, 1.7), 0.5, 7) -- on the mirror
	paws(k, CFrame.new(-52, 0, 32) * CFrame.Angles(0, rad(-78), 0), 5, Kit.shade(jam, 1.15))
	-- somebody's pants on the newel post
	local p = k:group("Pants", v3(-30.6, 24.6, 58.6))
	p:cyl(v3(0, -1.6, 0), 3.3, 3.4, { c = rgb(246, 246, 240), m = M.SmoothPlastic })
	for i = 0, 4 do
		local a = i * 1.257
		p:ball(v3(math.cos(a) * 3, 0.1, math.sin(a) * 3), 0.6, L.red)
	end
end

local function living(root: Kit)
	local k = root:group("LivingMess")
	-- a cushion that lost
	local c = k:group("BurstCushion", CFrame.new(292, 0, 52) * CFrame.Angles(0, 0.5, 0))
	c:egg(v3(13, 4, 13), v3(0, 2, 0), L.velvet)
	c:egg(v3(5, 3, 6), v3(4, 3, 3), milk)
	for i = 0, 9 do
		local a, r = i * 2.4, 6 + i * 1.5
		c:egg(v3(2.6, 0.4, 0.9), CFrame.new(math.cos(a) * r, 1, math.sin(a) * r) * CFrame.Angles(0.2, a * 1.7, 0.2), milk, FLAT)
	end
	-- popcorn all the way from the television
	for i = 0, 11 do
		local x, z = 190 + i * 3.4 + (i % 3) * 3, -70 + i * 3.1 - (i % 4) * 2.4
		k:ball(v3(x, 1.7, z), 0.9 + (i % 3) * 0.15, if i % 3 == 0 then yolk else milk)
	end
	-- a slice on the curtain pole, and the poster over the television has an egg for a sun
	toast(k, CFrame.new(224, 118, 115) * CFrame.Angles(0, math.pi, -0.2), 0.8, jam)
	friedEgg(k, CFrame.new(216, 85, -118.9), 0.62, 5)
end

return {
	sock = sock,
	toast = toast,
	build = function(root: Kit)
		kitchen(root)
		hall(root)
		living(root)
	end,
}
