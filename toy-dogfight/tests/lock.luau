--!nocheck
-- lune run tests/lock.luau: somebody who never aims, against the real server and house, 70 ms each way. They press LOCK when
-- it lights up, hold fire, tap the missile and play with the speed lever. That has to be enough to hit people.
local H = require("../tools/harness")
local roblox = require("@lune/roblox")

roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)

local ORDER = { "Haptics", "Input", "CameraRig", "Lock", "Pilot", "RemotePlanes", "Things", "Shots" }

local h = H.new({ side = "server", quiet = true })
h.bootServer()
h.side = "client"
local me = h.addPlayer("Ann", 101)
h.localPlayer = me
local uis, V2 = h.services.UserInputService, h.env.Vector2
uis.WindowFocusReleased, uis.WindowFocused = H.signal(), H.signal()
h.services.GuiService.SelectedObject = false
h.camera.ViewportSize = V2.new(1280, 720)
local function stub(over)
	return setmetatable(over or {}, { __index = function()
		return function() end
	end })
end
local ctx = {
	Quality = stub({ level = function()
		return "Medium"
	end, shake = function()
		return 1
	end }),
	Settings = stub({ get = function(k)
		return ({ WallHelp = true, InvertY = false, Sensitivity = 0.5 })[k]
	end }),
	Audio = stub(),
	Ambience = stub(),
	Hud = stub(),
	Effects = stub(),
}
for _, name in ORDER do
	ctx[name] = h.require("Client/Controllers/" .. name)
end
for _, step in { "init", "start" } do
	for _, name in ORDER do
		ctx[name][step](ctx)
	end
end
local done, launches, corrects, hits, things = #h.sent, 0, 0, 0, 0
h.onStep = function()
	for i = done + 1, #h.sent do
		local m = h.sent[i]
		if m.to == "server" then
			h.env.task.delay(0.07, function()
				h.fire(me, m.name, table.unpack(m.args, 1, m.args.n))
			end)
		elseif m.to == "all" or m.to == me then
			local kind, data = m.args[1], m.args[2]
			corrects += if m.name == "Correct" then 1 else 0
			if m.name == "Game" and kind == "Spawn" and data.slot == ctx.Pilot.slot then
				launches += 1
			elseif m.name == "Game" and kind == "Hit" and data.by == ctx.Pilot.slot then
				hits += 1
			elseif m.name == "Game" and kind == "TargetHit" then
				things += 1
			end
			h.env.task.delay(0.07, function()
				h.receive(m.name, table.unpack(m.args, 1, m.args.n))
			end)
		end
	end
	done = #h.sent
end
h.require("Shared/Net").event("Ready"):FireServer()
h.step(1 / 60, 60)
h.require("Shared/Net").event("Play"):FireServer()
uis.InputBegan:Fire({ UserInputType = h.env.Enum.UserInputType.Touch, KeyCode = h.env.Enum.KeyCode.Unknown }, false)
local Planes, Weapons, Collide = h.require("Server/Services/Planes"), h.require("Server/Services/Weapons"), h.require("Shared/Collide")
local P, R = ctx.Pilot, ctx.RemotePlanes
local Lock, Input = ctx.Lock, ctx.Input
local slowest, fastest, locks, lockedFor, flown, missiles, refills, was = 1e9, 0, 0, 0, 0, 0, 0, 0
local mine = function()
	return h.require("Server/Services/Slots").list[P.slot].attrs
end
local had = false
local planes = 0
local homing, straight = 0, 0
local real = h.onStep
local seen = #h.sent
h.onStep = function()
	for i = seen + 1, #h.sent do
		local m = h.sent[i]
		if m.name == "Game" and m.args[1] == "Shot" and (m.to == me or m.to == "all") and m.args[2].slot == P.slot and m.args[2].weapon == "rocket" then
			homing += if m.args[2].target then 1 else 0
			straight += if m.args[2].target then 0 else 1
		end
	end
	seen = #h.sent
	real()
end
for frame = 1, 60 * 75 do
	local cf = P.cframe()
	local steer = V2.zero
	if cf then
		if Lock.slot == 0 then
			if Lock.ready() ~= 0 then
				Input.lock()
			else -- only heads for the nearest enemy, does not aim
				local best, near = nil, 1e9
				for n = 1, 12 do
					local c = R.pose(n)
					if n % 2 ~= P.slot % 2 and c and R.sees(n) and (c.Position - cf.Position).Magnitude < near then
						best, near = c, (c.Position - cf.Position).Magnitude
					end
				end
				if best then
					local rel = h.env.CFrame.lookAt(cf.Position, cf.Position + cf.LookVector):PointToObjectSpace(best.Position).Unit
					steer = V2.new(math.clamp(rel.X * 2, -1, 1), math.clamp(rel.Y * 2, -1, 1))
				end
			end
		end
		flown += 1
	end
	if Lock.slot ~= was then
		locks += if Lock.slot ~= 0 then 1 else 0
		planes += if Lock.slot > 0 and Lock.slot <= 12 then 1 else 0
		if Lock.slot > 12 then
			local group = h.require("Shared/TargetRules").byNumber[Lock.slot].group
			assert(group == "toy" or group == "base" or group == "job", "locked furniture")
			assert(ctx.Things.team(Lock.slot) ~= P.team(), "locked its own side's toy")
		else
			assert(Lock.slot == 0 or Lock.slot % 2 ~= P.slot % 2, "locked a team mate")
		end
		was = Lock.slot
	end
	lockedFor += if Lock.slot ~= 0 then 1 else 0
	Input.setThrottle(math.sin(frame / 240)) -- all the way up and down, over and over
	Input.setTouch(steer, Lock.slot ~= 0, false, Lock.slot ~= 0 and frame % 20 == 0, 0)
	h.step(1 / 60)
	if P.slot and P.state then
		local now = mine().Special == "rocket"
		missiles += if had and not now then 1 else 0
		refills += if now and not had then 1 else 0
		had = now
		slowest, fastest = math.min(slowest, P.state.speed), math.max(fastest, P.state.speed)
	end
end
assert(#h.errors == 0, h.errors[1])
local base = P.stats().speed
print(`lock: {flown // 60} s flown, {lockedFor // 60} s locked in {locks} locks ({planes} on planes), {hits} hits on planes and {things} on things, {missiles} missiles used, {refills} got; speed {slowest // 1}..{fastest // 1} of {base}; {homing} homed, {straight} straight; refused {Planes.rejected} moves, {Weapons.refused} shots`)
assert(locks > 3 and lockedFor > 60 * 8, "hardly ever locked")
assert(planes >= locks * 0.4, "planes are hard to pick")
assert(hits + things >= 15, "locking is not enough to hit")
assert(missiles >= 1 and refills >= 2, "missiles do not come back")
assert(homing >= 3 and straight <= 1, -- one may lose its target in the 70 ms on the way
	 "a missile fired while LOCKED must home")
assert(slowest < base * 0.75 and fastest > base * 1.15, "the lever does not change the speed")
assert(Planes.rejected < 25 and Weapons.refused < 5, "the server refused an honest pilot")
assert(corrects <= launches + 2, "the server corrected an honest pilot")

-- the propeller shows the speed: slow blades you can see, a blur when fast
local function turned(lever)
	do
		local flying = 0 -- one life, 3 s like this
		while flying < 180 do
			Input.setThrottle(lever)
			Input.setTouch(V2.zero, false, false, false, 0)
			h.step(1 / 60)
			flying = if P.cframe() and P.state then flying + 1 else 0
		end
		local model = R.model(P.slot)
		local joint
		for _, d in model:GetDescendants() do
			if (d:IsA("Motor6D") or d:IsA("Weld")) and d.Part1 and string.find(d.Part1.Name, "Propeller") then
				joint = d
			end
		end
		assert(joint, "no propeller joint")
		local before = joint.C0
		h.step(1 / 60)
		local _, angle = (before:Inverse() * joint.C0):ToAxisAngle()
		return math.abs(angle), model:FindFirstChild("Blur1").Transparency
	end
end
local slowTurn, slowBlur = turned(-1)
local fastTurn, fastBlur = turned(1)
print(`propeller: {slowTurn * 60 // 1} rad/s slow, {fastTurn * 60 // 1} fast`)
assert(fastTurn > slowTurn * 2, "the propeller does not show the speed")
assert(slowBlur == 1 and fastBlur < 1, "blur disc")
print("lock ok")
