--!strict
-- The toy railway: rails and sleepers along Layout.Track, toy bridges where it leaves the furniture,
-- and the three light switches with their hoops.
local Layout = require(game:GetService("ReplicatedStorage").Shared.Layout)
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)
type Kit = Kit.Kit
type Look = Kit.Look

local v3 = Vector3.new
local L = Kit.L
local Railway = {}

-- Furniture that carries the track, as {x0, z0, x1, z1}. Everything else gets a bridge.
Railway.Tops = {
	{ -270, -11, -140, 39 }, -- kitchen table
	{ 118, 102, 350, 120 }, -- window ledge
	{ 148, 52, 292, 66 }, -- sofa console
}
Railway.GamesTable = { x = 312, z = 84.5, r = 31 }

local function carried(p: Vector3): boolean
	for _, t in Railway.Tops do
		if p.X > t[1] and p.X < t[3] and p.Z > t[2] and p.Z < t[4] then
			return true
		end
	end
	local g = Railway.GamesTable
	return (p.X - g.x) ^ 2 + (p.Z - g.z) ^ 2 < g.r ^ 2
end

function Railway.build(root: Kit)
	local k = root:group("Railway")
	local track = Layout.Track
	local n = #track
	local top = Layout.TrackHeight
	local base = Layout.TrackSurface
	local rail: Look = { c = Color3.fromRGB(150, 140, 128), m = Enum.Material.Metal, r = 0.22 }
	-- rails: one bar per straight stretch
	local i = 1
	while i <= n do
		local a = track[i]
		local dir = (track[i % n + 1] - a).Unit
		local j = i + 1
		while j <= n do
			local d = track[j % n + 1] - track[j]
			if d.Unit:Dot(dir) < 0.99995 then
				break
			end
			j += 1
		end
		local b = track[(j - 1) % n + 1]
		local side = v3(-dir.Z, 0, dir.X) * 1.7
		for _, s in { -1, 1 } do
			k:bar(
				a + side * s - v3(0, 0.35, 0) - dir * 0.15,
				b + side * s - v3(0, 0.35, 0) + dir * 0.15,
				0.5,
				0.7,
				rail,
				{ shadow = false }
			)
		end
		-- bridge deck: a wooden ruler under the rails
		if not (carried(a) and carried(b)) then
			local y = base - 1
			local p, q = a, b
			k:box(
				v3(9, 1.6, (q - p).Magnitude + 0.8),
				Kit.along(p, q) * CFrame.new(0, y - top, 0),
				L.oakLight,
				{ q = true, name = "Bridge" }
			)
		end
		i = j
	end
	for index = 1, n do
		local a, b = track[index], track[index % n + 1]
		k:box(
			v3(6.4, 0.9, 1.3),
			Kit.along(a, b) * CFrame.new(0, -1.15, 0),
			if index % 4 == 0 then L.oakDark else L.walnut,
			{ shadow = false }
		)
	end

	-- supports
	local function blocks(x: number, z: number, seed: number)
		local s = 5.6
		for level = 0, 4 do
			Props.toyBlock(
				k,
				CFrame.new(x, s / 2 + level * s, z) * CFrame.Angles(0, math.rad((level * 37 + seed * 20) % 24 - 12), 0),
				s,
				level + seed,
				true
			)
		end
	end
	local function books(x: number, z: number)
		local g = k:group("BookTower", v3(x, 0, z))
		local y = 0
		while y < 20 do
			y += Props.bookStack(g, v3(0, y, 0), 3, 13, 10, true)
		end
	end
	blocks(-122, 4, 0)
	blocks(-122, 36, 2)
	blocks(12, 30, 1)
	blocks(12, 10, 3)
	books(100, 40)
	blocks(110, 80, 1)
	blocks(122, 48, 2)
	books(94, 4)
	-- planks wedged across the kitchen door and the arch
	local plank = L.oakLight
	k:span(-64.5, 25, 14, -59.5, 28, 54, plank, { q = true })
	k:span(59.5, 25, -34, 64.5, 28, 34, plank, { q = true })
	-- a little white handrail over the hall, following the track
	local last: { [number]: Vector3 } = {}
	local lastIndex = -10
	for index = 1, n do
		local a = track[index]
		if math.abs(a.X) > 56 then
			continue
		end
		if index % 4 ~= 0 then
			continue
		end
		local dir = (track[index % n + 1] - a).Unit
		for _, s in { -1, 1 } do
			local foot = a + v3(-dir.Z, 0, dir.X) * s * 4.1 + v3(0, base - top - 0.6, 0)
			local head = foot + v3(0, 6, 0)
			k:rod(foot, head, 0.4, L.cream)
			k:ball(head, 0.75, L.brass)
			if index - lastIndex == 4 then
				k:rod(last[s] - v3(0, 0.8, 0), head - v3(0, 0.8, 0), 0.3, L.cream)
			end
			last[s] = head
		end
		lastIndex = index
	end
end

-- A brass hoop hanging from a giant light switch. `up` is where the chain starts.
local HANG: { [string]: number } = { Kitchen = 114.4, Hallway = 120, Living = 120 }
function Railway.switches(root: Kit)
	for _, s in Layout.Switches do
		local k = Kit.new(root.parent, s.room):group("Switch_" .. s.room, s.cf)
		local r = s.radius + 1
		local top = HANG[s.room] - s.cf.Position.Y
		k:hoop(CFrame.identity, r, 1.5, 22, L.brass, { name = "Hoop" })
		-- glowing inner bands on both sides, tinted by whoever holds the room
		for _, z: number in { -0.62, 0.62 } do
			k:hoop(v3(0, 0, z), r - 0.45, 0.6, 18, L.bulb, { light = true, name = "HoopGlow" })
		end
		for i = 0, 3 do
			local a = math.pi / 4 + i * math.pi / 2
			k:ball(v3(math.cos(a), math.sin(a), 0) * r, 1.3, L.brass)
		end
		-- switch plate, with a lever that reads from both sides
		local y = r + 5.4
		k:box(v3(8, 9.6, 1.8), v3(0, y, 0), L.china)
		k:box(v3(8.8, 10.4, 1), v3(0, y, 0), L.brass)
		for _, z in { -1, 1 } do
			k:box(v3(3.4, 5, 0.3), v3(0, y, z * 1), Kit.shade(L.china, 0.72), { shadow = false })
			for _, sy in { -3.9, 3.9 } do
				k:rod(v3(0, y + sy, z * 0.9), v3(0, y + sy, z * 1.2), 0.45, L.brass)
			end
		end
		k:box(v3(1.8, 2.4, 5.4), CFrame.new(0, y, 0) * CFrame.Angles(math.rad(-24), 0, 0), L.brass, { name = "SwitchLever" })
		k:rod(v3(0, y + 5, 0), v3(0, top, 0), 0.5, L.brass)
		k:lathe(v3(0, top - 2, 0), { { 1.6, 1 }, { 3, 1 } }, L.brass)
	end
end

return Railway
