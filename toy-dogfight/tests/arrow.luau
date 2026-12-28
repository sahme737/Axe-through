--!nocheck
-- Somebody who only follows the arrow to their base and holds FIRE: sees 0.3 s late, oversteers, shakes, does not know the house.
-- The real client against the real server and house, 70 ms each way. When do they first hit the base, how often do they bump into
-- things, how long does nothing happen? Proportions, not proof.  `lune run tests/arrow.luau before 1 4`: an arrow straight at the base and no line-up with
-- doorways, one try with seed 4
local H = require("../tools/harness")
local roblox = require("@lune/roblox")
local args = require("@lune/process").args
roblox.implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, p in parts do
		p.CFrame = cfs[i]
	end
end)
local ORDER = { "Haptics", "Input", "CameraRig", "Lock", "Pilot", "RemotePlanes", "Things", "Shots" }
local before = args[1] == "before"
local TRIES = tonumber(args[2]) or 3
local FIRST = tonumber(args[3]) or 1
local LONG = 80

local function fly(seed)
	local h = H.new({ side = "server", quiet = true, seed = seed })
	h.bootServer()
	h.side = "client"
	local me = h.addPlayer("Ann" .. seed, 100 + seed)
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
			return "Low"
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
	local P = ctx.Pilot
	local way = ctx.Things.way
	if before then
		ctx.Things.way = function()
			return nil
		end
	end
	for _, step in { "init", "start" } do
		for _, name in ORDER do
			ctx[name][step](ctx)
		end
	end
	local base, first, lastFun, dull, dullest, started = nil, nil, 0, 0, 0, nil
	local function fun()
		if started then
			local gap = h.now - lastFun
			dull += if gap > 12 then 1 else 0
			dullest = math.max(dullest, gap)
		end
		lastFun = h.now
	end
	local done, deafUntil = #h.sent, 0
	h.onStep = function()
		for i = done + 1, #h.sent do
			local m = h.sent[i]
			if m.to == "server" and m.name == "State" and h.now < deafUntil then
				continue -- still flying where it was before
			elseif m.to == "server" then
				h.env.task.delay(0.07, function()
					h.fire(me, m.name, table.unpack(m.args, 1, m.args.n))
				end)
			elseif m.to == "all" or m.to == me then
				local kind, data = m.args[1], m.args[2]
				if m.name == "Game" and P.slot and started then
					if kind == "TargetHit" then
						base = base or (if data.n < 110 then h.now - started else nil)
						fun()
					elseif kind == "TargetDown" and data.by == P.slot then
						first = first or h.now - started
						fun()
					elseif (kind == "Hit" and (data.by == P.slot or data.slot == P.slot)) or ((kind == "Down" or kind == "DropTaken") and data.slot == P.slot) then
						fun()
					end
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
	local Flight, Rules, Match = h.require("Shared/Flight"), h.require("Shared/TargetRules"), h.require("Server/Services/Match")
	local V3 = h.env.Vector3.new
	local touches, hard = 0, 0
	local old = Flight.step
	Flight.step = function(s, ...)
		local contact = old(s, ...)
		if contact and s == P.state and started then
			touches += 1
			hard += if contact.hard then 1 else 0
		end
		return contact
	end
	local rng = h.env.Random.new(seed)
	local seen, stick, nextMove, lostUntil, lost = {}, V2.zero, 0, 0, V2.zero
	local checkAt, checkPos = 0, V3(0, 0, 0)
	while not started or h.now - started < (if base and #args == 0 then 25 else LONG) do
		if not started and Match.phase == "Playing" then
			deafUntil = math.huge
			started, lastFun = h.now, h.now
			h.step(1 / 60, 8)
			deafUntil = h.now + 0.2
			-- off a shelf at home, the longest way there is
			local slots = h.require("Server/Services/Slots")
			local RoomRules = h.require("Shared/RoomRules")
			local shelf, n = RoomRules.shelf, slots.of(me)
			local room = Rules.spot(slots.list[n].team).room
			RoomRules.shelf = function(_, enemies, roll, used, beside)
				return shelf(room, enemies, roll, used, beside)
			end
			local newcomer = slots.newcomer
			slots.newcomer = function()
				return false
			end
			h.require("Server/Services/Planes").spawn(n)
			RoomRules.shelf, slots.newcomer = shelf, newcomer
			assert(RoomRules.roomAt(h.require("Server/Services/Planes").list[n].state.position) == room, "not at home")
			checkAt = h.now + 4
		end
		local s = P.state
		if s and P.cframe() and P.team() ~= 0 then
			local n = 103 - P.team()
			local goal = (if not before then way(n) else nil) or Rules.byNumber[n].position + V3(0, 14, 0)
			local far = (Rules.byNumber[n].position - s.position).Magnitude
			local yaw, pitch = Flight.angles(goal - s.position)
			table.insert(seen, V2.new(math.deg((s.yaw - yaw + math.pi) % (2 * math.pi) - math.pi), math.deg(pitch - s.pitch)))
			if h.now >= checkAt then -- getting nowhere, or right on top of it: any other way for a moment
				if (s.position - checkPos).Magnitude < 60 or far < 50 then
					lostUntil = h.now + 2.5
					lost = V2.new(if rng:NextNumber() < 0.5 then 1 else -1, rng:NextNumber(-0.2, 0.5))
				end
				checkAt, checkPos = h.now + 4, s.position
			end
			local late = #seen - 18
			if h.now >= nextMove and late > 0 then
				nextMove = h.now + 1 / 6
				local function thumb(v)
					local out = math.clamp(v / 22 * 1.3 + rng:NextNumber(-0.18, 0.18), -1, 1)
					return if math.abs(out) < 0.12 then 0 else out
				end
				stick = V2.new(thumb(seen[late].X), thumb(seen[late].Y))
			end
			ctx.Input.setTouch(if h.now < lostUntil then lost else stick, true, false, false, 0)
		end
		h.step(1 / 60)
	end
	fun()
	assert(#h.errors == 0, h.errors[1])
	print(string.format("  %d: smash %.0f s, base %.0f s, %d touches (%d hard), %d gaps over 12 s, longest %.0f s", seed, first or 999, base or 999, touches, hard, dull, dullest))
	return base or 999, touches
end
local bases, bumps = {}, 0
for seed = FIRST, FIRST + TRIES - 1 do
	local base, touches = fly(seed)
	table.insert(bases, base)
	bumps += touches
end
table.sort(bases)
local median = bases[(#bases + 1) // 2]
print(`{if before then "before" else "with the way"}: base first hit after {median // 1} s (median of {TRIES}), {bumps // TRIES} touches a try`)
assert(before or bases[#bases] <= 60, "following the arrow does not get there")
print("arrow ok")
