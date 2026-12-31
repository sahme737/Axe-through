--!strict
-- The guards of each home: wind-up tanks and cork guns. They turn slowly, shoot at where you are, and never finish anybody off.
-- Health, breaking and coming back: Targets. Numbers: Config.Missions.Toys, .Guards, .Cork.
-- Calls out: Weapons.cork(n, origin, dir), Targets.up/team, Planes.list, Match.live/clock
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Layout = require(Shared.Layout)
local Missions = require(Shared.Config.Missions)
local TargetRules = require(Shared.TargetRules)
local Types = require(Shared.Types)

local THINK = 0.1
local TRUE_ENOUGH = 8 -- degrees off when it lets go: 60 degrees a second lags behind anyone turning close by
local G = Missions.Guards

type Guard = { target: Types.Target, rule: Missions.ToyDef, look: Vector3, shootAt: number, slot: number }

local Toys = {}
Toys.guards = {} :: { Guard }

local ctx: { [string]: any } = {}
local thinkAt = 0
local random = Random.new()
local onIt: { [number]: number } = {} -- slot -> toys shooting at it

local function choose(g: Guard, muzzle: Vector3, now: number): any
	local team = ctx.Targets.team(g.target.n)
	local best, bestD = nil :: any, math.huge
	for _, p in ctx.Planes.list do
		if p.alive and p.team ~= team and not p.parked and p.protectedUntil <= now and now - p.foughtAt >= G.fighting and (onIt[p.n] or 0) < G.atOnce then
			local d = (p.state.position - muzzle).Magnitude
			if d <= g.rule.range then
				d *= if p.n == g.slot then 0.7 else 1 -- stays with the one it follows
				if d < bestD and not Collide.blocked(muzzle, p.state.position) then
					best, bestD = p, d
				end
			end
		end
	end
	return best
end

function Toys.step(_dt: number, now: number)
	if now < thinkAt then
		return
	end
	thinkAt = now + THINK
	if not ctx.Match.live() or ctx.Match.clock() < G.quiet then
		return
	end
	table.clear(onIt)
	for _, g in Toys.guards do
		local n = g.target.n
		if not ctx.Targets.up(n) then
			g.slot = 0
			g.shootAt = now + g.rule.every
			continue
		end
		local muzzle = TargetRules.at(g.target, now) + Vector3.new(0, 2, 0)
		local p = choose(g, muzzle, now)
		g.slot = if p then p.n else 0
		if not p then
			continue
		end
		onIt[p.n] = (onIt[p.n] or 0) + 1
		local want = (p.state.position - muzzle).Unit
		g.look = Ballistics.turn(g.look, want, G.turn * THINK).Unit
		if now >= g.shootAt and Ballistics.angle(g.look, want) <= TRUE_ENOUGH then
			g.shootAt = now + g.rule.every * (0.9 + random:NextNumber() * 0.2)
			ctx.Weapons.cork(n, muzzle + g.look * g.target.radius, g.look)
		end
	end
end

function Toys.reset()
	for _, g in Toys.guards do
		g.shootAt, g.slot = 0, 0
	end
end

function Toys.init(context: { [string]: any })
	ctx = context
	Layout.onChange(function()
		table.clear(Toys.guards)
		for _, target in TargetRules.list do
			local rule = if target.group == "toy" then Missions.Toys[target.kind] else nil
			if rule and rule.guard then
				table.insert(Toys.guards, { target = target, rule = rule, look = Vector3.zAxis, shootAt = 0, slot = 0 })
			end
		end
	end)
end

return Toys
