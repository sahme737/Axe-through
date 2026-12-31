--!strict
-- House secrets: fly the gates of a Layout.Secrets line in order, from either end, each soon after the last, on one launch.
-- People only, and only where the server has their plane. Paying and remembering: Profile.foundSecret(player, id).
-- Calls out: Profile.foundSecret(player, id), Slots.player(n), Match.phase
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Match)
local Layout = require(Shared.Layout)
local RoomRules = require(Shared.RoomRules)
local Types = require(Shared.Types)

type Run = { up: number, upAt: number, down: number, downAt: number } -- gates passed from the front, and from the back

local Secrets = {}
Secrets.lines = Layout.Secrets :: { Types.SecretLine }

local ctx: { [string]: any } = {}
local runs: { [number]: { life: number, lines: { Run } } } = {}

local function fresh(life: number)
	local lines: { Run } = {}
	for i in Secrets.lines do
		lines[i] = { up = 0, upAt = 0, down = 0, downAt = 0 }
	end
	return { life = life, lines = lines }
end

-- One more gate? The first gate again starts over; a gate out of order changes nothing.
local function advance(line: Types.SecretLine, done: number, at: number, now: number, gate: number, backwards: boolean): (number, number)
	local place = if backwards then #line.gates + 1 - gate else gate
	if place == 1 then
		return 1, now
	elseif place == done + 1 and now - at <= Config.Secrets.gateTime then
		return place, now
	end
	return done, at
end

function Secrets.step(_dt: number, now: number)
	if ctx.Match.phase == "Results" then
		return
	end
	for _, p in ctx.Planes.list do
		local player = ctx.Slots.player(p.n)
		if not player or not p.alive then
			runs[p.n] = nil
			continue
		end
		local mine = runs[p.n]
		if not mine or mine.life ~= p.life then
			mine = fresh(p.life)
			runs[p.n] = mine
		end
		local from, to = p.prev, p.state.position
		for i, line in Secrets.lines do
			local run = mine.lines[i]
			for g, gate in line.gates do
				local centre = gate.cf.Position
				if math.abs(to.X - centre.X) < gate.radius + 20 and math.abs(to.Z - centre.Z) < gate.radius + 20 and RoomRules.through(from, to, gate.cf, gate.radius) then
					run.up, run.upAt = advance(line, run.up, run.upAt, now, g, false)
					run.down, run.downAt = advance(line, run.down, run.downAt, now, g, true)
					if run.up == #line.gates or run.down == #line.gates then
						run.up, run.down = 0, 0
						ctx.Profile.foundSecret(player, line.id) -- pays and tells them, once ever
					end
				end
			end
		end
	end
end

function Secrets.init(context: { [string]: any })
	ctx = context
	Layout.onChange(function()
		Secrets.lines = Layout.Secrets
		table.clear(runs)
	end)
end

return Secrets
