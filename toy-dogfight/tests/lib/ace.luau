--!nocheck
-- A person who plays a mission: flies to the arrow of MatchState.Op with the client's own flight code and pulls the real trigger remotes.
--   Ace.new(g, name, id, options) -> a Game.pilot; call .act(dt) every step instead of .step.
--   options: latency, wobble (degrees of aim), reach (studs), idle (flies nowhere, shoots nothing), late (seconds until its phone has a new map)
--   .goto = Vector3 or nil: there instead of to the arrow      .hold = true: no shooting
local Game = require("./game")
local Ace = {}

function Ace.new(g, name, id, options)
	options = options or {}
	local h, ctx = g.h, g.ctx
	local env = h.env
	local V2 = env.Vector2
	local Flight, Collide, Layout = h.require("Shared/Flight"), h.require("Shared/Collide"), h.require("Shared/Layout")
	local TargetRules, Ballistics = h.require("Shared/TargetRules"), h.require("Shared/Ballistics")
	local Combat = h.require("Shared/Config/Combat")
	local me = Game.pilot(g, name, id, options.latency or 0.07)
	local op = g.state.Op
	local random = env.Random.new(id * 7)
	local path, pathGoal, pathAt, out, outUntil = {}, nil, -1, nil, 0
	local fireAt, around, aroundUntil, missileAt = 0, nil, 0, 0
	local map, mapAt = nil, 0
	me.fired, me.missiles, me.options = 0, 0, options

	local function clear(a, b, r)
		return Collide.cast(a, b - a, r) == nil
	end
	local function near(p)
		local best, bestD = 1, math.huge
		for i, node in Layout.Nav do
			local d = (node.position - p).Magnitude
			if d < bestD and (d < 25 or not Collide.blocked(p, node.position)) then
				best, bestD = i, d
			end
		end
		return best
	end
	local function route(from, to)
		local a, z = near(from), near(to)
		local shut = {}
		if op:GetAttribute("Step") < 3 then
			for _, link in Layout.Op.gated or {} do
				local x, y = Layout.NavIds[link[1]], Layout.NavIds[link[2]]
				shut[x * 1000 + y], shut[y * 1000 + x] = true, true
			end
		end
		local cost, back, open = { [a] = 0 }, {}, { a }
		while #open > 0 do
			local k = 1
			for i, n in open do
				k = if cost[n] < cost[open[k]] then i else k
			end
			local n = table.remove(open, k)
			if n == z then
				break
			end
			for _, link in Layout.Nav[n].links do
				local c = cost[n] + (Layout.Nav[link].position - Layout.Nav[n].position).Magnitude
				if not shut[n * 1000 + link] and (not cost[link] or c < cost[link]) then
					cost[link], back[link] = c, n
					if not table.find(open, link) then
						table.insert(open, link)
					end
				end
			end
		end
		local list, n = {}, z
		while n do
			table.insert(list, 1, Layout.Nav[n].position)
			n = back[n]
		end
		return list
	end
	local function goal() -- where to, and what there is to shoot at there
		local place = me.goto or op:GetAttribute("At")
		if not place then
			return nil, nil
		end
		local time = me.serverTime()
		for _, t in TargetRules.list do
			if t.group == "op" and (g.state.Targets:GetAttribute(t.id) or 0) > 0 then
				local at = TargetRules.at(t, time)
				if at and (at - place).Magnitude < 16 then
					return at, t
				end
			end
		end
		return place, nil
	end
	me.steer = function(s)
		local input = { steer = V2.zero, boost = false, roll = 0, brake = false, throttle = 0 }
		if options.idle then
			return input
		end
		local at, look = s.position, Flight.look(s)
		local to, target = goal()
		if not to then
			local node = Layout.Nav[near(at)]
			to = if (node.position - at).Magnitude < 30 then Layout.Nav[node.links[1]].position else node.position
		end
		local want = to
		me.target = nil
		-- circling over something it cannot line up with: a person flies off and comes back
		if (to - at).Magnitude > 90 or fireAt > h.now - 0.5 then
			me.nearSince = h.now
		elseif h.now - (me.nearSince or h.now) > 5 and outUntil <= h.now then
			local far, best = nil, 0
			for i = 1, 12 do
				local dir = Flight.direction(i * math.pi / 6, -0.05) -- level: under a ceiling there is no way out upwards
				local wall = Collide.cast(at, dir * 110, 6)
				local space = if wall then (wall - at).Magnitude - 10 else 110
				if space > best then
					far, best = at + dir * space, space
				end
			end
			me.nearSince = h.now
			if far then
				out, outUntil = far, h.now + 5
				me.leaving = true
			end
		end
		if me.leaving and (outUntil <= h.now or (to - at).Magnitude > 85 or (out - at).Magnitude < 12) then
			me.leaving, outUntil = false, math.min(outUntil, h.now)
		end
		if outUntil > h.now then
			want = out
		else
			local d = to - at
			if target and d.Magnitude < target.radius + 22 then -- past it, then round again
				local yaw, best = Flight.angles(look), -1
				for i = 0, 7 do
					local dir = Flight.direction(yaw + (if i % 2 == 0 then 1 else -1) * (0.4 + 0.5 * (i // 2)), 0.3)
					local wall = Collide.cast(at, dir * 90, 6)
					local space = if wall then (wall - at).Magnitude - 10 else 90
					if space > best + 15 then
						best, out = space, at + dir * space
					end
				end
				outUntil = h.now + 2.2
				want = out
			elseif clear(at, to, if target then 1 else 4) or (target and TargetRules.sees(target, at, me.serverTime()) and d.Magnitude < 90) then
				me.target = target
			else
				if not pathGoal or (pathGoal - to).Magnitude > 40 or h.now - pathAt > 4 then
					path, pathGoal, pathAt = route(at, to), to, h.now
				end
				while #path > 1 and ((path[1] - at).Magnitude < 16 or clear(at, path[2], 5)) do
					table.remove(path, 1)
				end
				if #path == 1 and (path[1] - at).Magnitude < 16 then
					table.remove(path)
				end
				want = path[1] or to
			end
		end
		local dir = want - at
		dir = if dir.Magnitude > 1 then dir.Unit else look
		if aroundUntil > h.now then
			dir = around
		else
			local reach = math.max(s.speed * 0.9, 30)
			if Collide.cast(at, look * reach, 5) and (want - at).Magnitude > 20 then
				local yaw, pitch = Flight.angles(dir)
				local best = -math.huge
				for i = 0, 12 do
					local side = (i + 1) // 2 * 0.45 * (if i % 2 == 0 then 1 else -1)
					for _, up in { 0, 0.6, -0.6 } do
						local way = Flight.direction(yaw + side, math.clamp(pitch + up, -1, 1))
						local hit = Collide.cast(at, way * reach * 1.3, 5)
						local space = if hit then (hit - at).Magnitude / (reach * 1.3) else 1
						local score = space * 2 + way:Dot(dir) * 0.8 + way:Dot(look) * 0.6
						if score > best then
							best, around = score, way
						end
					end
				end
				aroundUntil = h.now + 0.35
				dir = around
			end
		end
		local yaw, pitch = Flight.angles(dir)
		local turn = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi
		local sharp = Ballistics.angle(look, dir) > 50
		input.steer = V2.new(math.clamp(-turn * 3, -1, 1), math.clamp((pitch - s.pitch) * 3, -1, 1))
		input.throttle = if sharp and not me.leaving then -1 else 0
		input.boost = not options.slow and not sharp and me.target == nil and (want - at).Magnitude > 120
		return input
	end
	function me.act(dt)
		me.step(dt)
		local standing = g.state:GetAttribute("MapReady") and g.state:GetAttribute("Map") or nil
		if standing ~= map then
			map, mapAt = standing, h.now + (options.late or 0.3)
		end
		if map and mapAt <= h.now then
			mapAt = math.huge
			me.send("Here", map)
		end
		local s, target = me.state, me.target
		if not s or not target or options.idle or me.hold then
			return
		end
		local look = Flight.look(s)
		local muzzle = s.position + look * Combat.MuzzleGap
		local d = TargetRules.at(target, me.serverTime()) - muzzle
		local off = Ballistics.angle(look, d)
		if options.duty and h.now >= (me.dutyAt or 0) then
			me.dutyAt = h.now + 0.5 + random:NextNumber()
			me.quiet = random:NextNumber() > options.duty
		end
		if d.Magnitude < (options.reach or 130) and off < 14 and h.now >= fireAt and not me.quiet then
			fireAt = h.now + 1 / Combat.Weapons[Combat.Primary].rate
			local wobble = math.rad(options.wobble or 3)
			local yaw, pitch = Flight.angles(d)
			local dir = Flight.direction(yaw + (random:NextNumber() * 2 - 1) * wobble, pitch + (random:NextNumber() * 2 - 1) * wobble)
			me.fired += 1
			me.send("Fire", muzzle, dir, me.serverTime())
		end
		local slot = ctx.Slots.list[me.slot() or 0]
		if slot and (slot.attrs.SpecialAmmo or 0) > 0 and not me.quiet and h.now > missileAt and d.Magnitude < 140 and off < 15 then
			missileAt = h.now + 1.5
			me.missiles += 1
			me.send("Special", muzzle, look, me.serverTime(), target.n)
		end
	end
	return me
end

return Ace
