--!strict
-- Bot brains. Each team's ducks (players included) are ranked by how well placed they are for the
-- ball every think: first is the attacker, second the support, third the keeper. Bots play their
-- rank's role; their physics runs on the server through the same DuckPhysics as players.
-- Each bot plays at the skill preset named by its model's Skill attribute (Config.Difficulty).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local DuckPhysics = require(Shared:WaitForChild("DuckPhysics"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Ball = require(script.Parent:WaitForChild("Ball"))

local BC = Config.Bots
local MV = Config.Difficulty.Moves
local EASE = Config.Difficulty.Ease
local BONK = Config.Bonk
local BR = Config.Ball.Radius
local DR = Config.Duck.Radius

local Bots = {}

type Brain = {
	NextThink: number,
	StuckTime: number,
	WantJump: boolean,
	JumpedAt: number,
	DodgeRolled: boolean, -- this jump's dodge chance has been rolled
	DodgeOk: boolean,
	DiveUntil: number, -- holding a deep dive until then (Dives)
	DiveAt: number,
	Strip: Vector3?, -- climbing to this point on a boost strip (Strips)
	StripSince: number,
	StripAt: number,
}

-- the ball as it was a moment ago (bots react with Config.Difficulty ReactionDelay)
type Sample = { T: number, Pos: Vector3, Vel: Vector3 }
local samples: { Sample } = {}
local SAMPLE_KEEP = 0.6 -- seconds of history (more than the slowest ReactionDelay)
local brains: { [Ducks.Duck]: Brain } = {}
local rng = Random.new()
local idleInput = DuckPhysics.emptyInput()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else fallback
end

local function rankTeam(team: string, ballPos: Vector3, attackSign: number): { Ducks.Duck }
	local list = {}
	for _, d in Ducks.List do
		if d.Team == team then
			table.insert(list, d)
		end
	end
	local goal = Geo.goalTarget(attackSign)
	local dirToGoal = unitOr(flat(goal - ballPos), Vector3.xAxis)
	local scores: { [Ducks.Duck]: number } = {}
	for _, d in list do
		local rel = flat(ballPos - d.Root.Position)
		local behind = unitOr(rel, dirToGoal):Dot(dirToGoal) -- 1 = lined up behind the ball
		scores[d] = rel.Magnitude - behind * 25 - (if d.Player then Config.Difficulty.HumanFirst else 0)
	end
	table.sort(list, function(a, b)
		return scores[a] < scores[b]
	end)
	return list
end

local function skillOf(duck: Ducks.Duck): Config.BotSkill
	local name = duck.Model:GetAttribute("Skill")
	local preset = if type(name) == "string" then (Config.Difficulty :: any)[name] else nil
	local skill: Config.BotSkill = if type(preset) == "table" and preset.ThinkRate
		then preset :: Config.BotSkill
		else Config.Difficulty.Medium
	-- Ranked tiers override a couple of numbers on the model (Model attributes ReactionDelay, Mistake)
	local delay = duck.Model:GetAttribute("ReactionDelay")
	local mistake = duck.Model:GetAttribute("Mistake")
	if type(delay) == "number" or type(mistake) == "number" then
		skill = table.clone(skill)
		if type(delay) == "number" then
			skill.ReactionDelay = math.clamp(delay, 0, 0.5)
		end
		if type(mistake) == "number" then
			skill.Mistake = math.clamp(mistake, 0, 1)
		end
	end
	return skill
end

-- the ball `delay` seconds ago (falls back to now)
local function ballAt(delay: number, nowPos: Vector3, nowVel: Vector3, now: number): (Vector3, Vector3)
	if delay <= 0 then
		return nowPos, nowVel
	end
	local want = now - delay
	for i = #samples, 1, -1 do
		local s = samples[i]
		if s.T <= want then
			return s.Pos, s.Vel
		end
	end
	local first = samples[1]
	if first then
		return first.Pos, first.Vel
	end
	return nowPos, nowVel
end

local function recordBall(root: Part, now: number)
	table.insert(samples, { T = now, Pos = root.Position, Vel = root.AssemblyLinearVelocity })
	while #samples > 0 and now - samples[1].T > SAMPLE_KEEP do
		table.remove(samples, 1)
	end
end

-- Kid add: a team leading by Ease.Lead or more against a team with a human eases off quietly.
local function easedTeams(): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local state = ReplicatedStorage:FindFirstChild("Match")
	if not state then
		return out
	end
	local blue = state:GetAttribute("ScoreBlue")
	local red = state:GetAttribute("ScoreRed")
	if type(blue) ~= "number" or type(red) ~= "number" then
		return out
	end
	local lead = if blue - red >= EASE.Lead then "Blue" elseif red - blue >= EASE.Lead then "Red" else nil
	if not lead then
		return out
	end
	for _, d in Ducks.List do
		if d.Player and d.Team ~= lead then
			out[lead] = true
			break
		end
	end
	return out
end

local function eased(skill: Config.BotSkill): Config.BotSkill
	local copy = table.clone(skill)
	copy.SpeedScale = skill.SpeedScale * EASE.SpeedScale
	copy.Mistake = skill.Mistake + EASE.MistakeAdd
	copy.BoostMin = math.max(skill.BoostMin, EASE.BoostMin)
	return copy
end

-- Strips: a corner boost strip whose ride down heads toward a far target, near enough to climb to
local function stripFor(me: Vector3, target: Vector3): Vector3?
	local toTarget = flat(target - me)
	if toTarget.Magnitude < MV.StripFar then
		return nil
	end
	for _, strip in Geo.boostStrips() do
		local foot = strip.Point
		if flat(foot - me).Magnitude <= MV.StripNear then
			local inward = -strip.Normal
			if unitOr(flat(target - foot), inward):Dot(inward) >= MV.StripAlign then
				local up = Config.Arena.WallRadius * MV.StripClimb
				return foot + strip.Normal * up + Vector3.yAxis * up
			end
		end
	end
	return nil
end

local function attackTarget(
	me: Vector3,
	ballPos: Vector3,
	ballVel: Vector3,
	attackSign: number,
	skill: Config.BotSkill
): (Vector3, boolean)
	local lead = math.clamp(flat(ballPos - me).Magnitude / 45, 0, 1) * skill.Lead
	local bp = Geo.clampInside(ballPos + flat(ballVel) * lead, Config.Arena.BotMargin + 4)
	local goal = Geo.goalTarget(attackSign)
	local dirToGoal = unitOr(flat(goal - bp), Vector3.xAxis)
	local toBall = flat(bp - me)
	local aligned = unitOr(toBall, dirToGoal):Dot(dirToGoal) > 0.55
	local nearGoal = flat(goal - bp).Magnitude < 70
	if aligned then
		local target = bp + dirToGoal * 6
		return target, toBall.Magnitude > 14 or nearGoal
	end
	local behind = bp - dirToGoal * (BR + DR + BC.ApproachOffset)
	-- if we're on the wrong side, swing round the ball instead of pushing it backwards
	if toBall:Dot(dirToGoal) < 0 then
		local perp = Vector3.new(-dirToGoal.Z, 0, dirToGoal.X)
		local side = if (me - bp):Dot(perp) >= 0 then 1 else -1
		behind += perp * side * (BR + 7)
	end
	return behind, flat(behind - me).Magnitude > skill.BoostDistance
end

-- false: the third bot plays as a second support instead of keeping goal (Studio trailer capture)
local keepers = true

local function think(duck: Ducks.Duck, brain: Brain, role: number, ballRoot: Part, now: number, ease: boolean)
	local team = Config.Teams[duck.Team]
	local attackSign = -team.Sign
	local ownSign = team.Sign
	local me = duck.Root.Position
	local skill = skillOf(duck)
	if ease then
		skill = eased(skill)
	end
	-- react to where the ball was a moment ago (ReactionDelay)
	local ballPos, ballVel = ballAt(skill.ReactionDelay or 0, ballRoot.Position, ballRoot.AssemblyLinearVelocity, now)
	local target: Vector3
	local boost = false

	if role == 1 then
		target, boost = attackTarget(me, ballPos, ballVel, attackSign, skill)
	elseif role == 3 and keepers then
		local own = Geo.goalTarget(ownSign)
		if flat(ballPos - own).Magnitude < BC.ClearRadius then
			target, boost = attackTarget(me, ballPos, ballVel, attackSign, skill)
		else
			target = own + unitOr(flat(ballPos - own), Vector3.xAxis * -ownSign) * BC.KeeperDistance
			boost = flat(target - me).Magnitude > 45
		end
	else
		local goal = Geo.goalTarget(attackSign)
		local dirToGoal = unitOr(flat(goal - ballPos), Vector3.xAxis * attackSign)
		local perp = Vector3.new(-dirToGoal.Z, 0, dirToGoal.X)
		local side = if duck.Slot % 2 == 0 then 1 else -1
		target = ballPos - dirToGoal * 42 + perp * side * 22
		boost = flat(target - me).Magnitude > 60
	end
	-- targets stay on the water (the curved wall is for riding, not standing)
	target = Geo.clampInside(target, Config.Arena.BotMargin)
	-- never steer at the closed-off space under a funnel (the dunk jump and suction do the scoring)
	if Geo.underGoal(target, 3) or Geo.insideFunnel(target, 4) then
		target = Geo.clampInPool(target, Geo.GoalLipInset + 3)
	end
	-- Strips (Hard): the play is far away and a corner strip races toward it: climb up and ride it down
	if skill.Strips then
		if duck.State.OnStrip or (brain.Strip and now - brain.StripSince > MV.StripGiveUp) then
			if brain.Strip then
				brain.StripAt = now
			end
			brain.Strip = nil
		elseif not brain.Strip and role ~= 3 and now - brain.StripAt > MV.StripCooldown then
			local spot = stripFor(me, target)
			if spot then
				brain.Strip = spot
				brain.StripSince = now
			end
		end
		local spot = brain.Strip
		if spot then
			target = spot
			boost = true
		end
	end

	local toTarget = flat(target - me)
	local dist = toTarget.Magnitude
	local move = Vector3.zero
	if dist > 2.5 then
		move = toTarget.Unit * math.clamp(dist / 8, 0.35, 1) * skill.SpeedScale
		-- a little human error
		local err = rng:NextNumber(-skill.Mistake, skill.Mistake)
		move = CFrame.fromAxisAngle(Vector3.yAxis, err):VectorToWorldSpace(move)
	end

	-- jump at a high ball that's close, then dodge into it for a header
	local toBall = ballPos - me
	local horiz = flat(toBall).Magnitude
	local input = duck.Input
	input.JumpPressed = false
	input.Leap = nil -- full forward leap (the unstick jump); jumps at the ball set their own
	-- the funnels hang on the wall with the lower lip above the water, so a floating ball has to be
	-- lifted in: near the goal, the attacker jumps up under the ball from behind to pop it up to the
	-- lip, where the goal's suction takes it (a dunk)
	local goal = Geo.goalTarget(-team.Sign)
	local lined = unitOr(flat(toBall), Vector3.xAxis):Dot(unitOr(flat(goal - ballPos), Vector3.xAxis)) > 0.6
	local dunk = role == 1
		and lined
		and flat(goal - ballPos).Magnitude < skill.DunkRange
		and horiz < BR + DR + 3
		and toBall.Y > -1
		and toBall.Y < 6
	if duck.State.AirTime == 0 and (dunk or (toBall.Y > 4 and toBall.Y < 16 and horiz < skill.JumpReach)) and now - brain.JumpedAt > 0.8 then
		input.JumpPressed = true
		brain.JumpedAt = now
		-- leap toward the ball, not the role target; a dunk pops straight up under it, and a ball
		-- nearly overhead gets little forward push so the bot doesn't overshoot it
		move = unitOr(flat(toBall), move)
		input.Leap = if dunk then 0 else math.clamp((horiz - (BR + DR) * 0.5) / skill.JumpReach, 0, 1)
	elseif duck.State.AirTime > 0.25 and not duck.State.DodgeUsed and toBall.Magnitude < BR + DR + 5 then
		-- the header dash: DodgeChance is rolled once per jump, not every think
		if not brain.DodgeRolled then
			brain.DodgeRolled = true
			brain.DodgeOk = rng:NextNumber() < skill.DodgeChance
		end
		if brain.DodgeOk then
			input.JumpPressed = true
			move = unitOr(flat(toBall), move)
		end
	end
	if duck.State.AirTime == 0 then
		brain.DodgeRolled = false
	end

	-- AirBoost (Hard): flying with the ball close and above: boost at it
	if skill.AirBoost and duck.State.AirTime > 0.1 and toBall.Magnitude < MV.AirBoostRange and toBall.Y > -2 then
		boost = true
	end

	-- Dives (Hard): a high ball close by: plunge, then let go to burst up at it
	local diving = now < brain.DiveUntil
	if
		skill.Dives
		and not diving
		and now - brain.DiveAt > MV.DiveCooldown
		and duck.State.Submerged > 0.2
		and toBall.Y >= MV.DiveBallHeight.Min
		and toBall.Y <= MV.DiveBallHeight.Max
		and horiz < MV.DiveReach
	then
		brain.DiveAt = now
		brain.DiveUntil = now + MV.DiveHold
		diving = true
	end

	-- unstick
	local speed = duck.Root.AssemblyLinearVelocity.Magnitude
	if speed < 2 and dist > 10 then
		brain.StuckTime += skill.ThinkRate
		if brain.StuckTime > 1.5 then
			brain.StuckTime = 0
			input.JumpPressed = true
		end
	else
		brain.StuckTime = 0
	end

	input.Move = move
	input.Aim = unitOr(toBall, duck.State.Facing)
	input.Boost = boost and not diving and (duck.Boost > skill.BoostMin or (duck.Boosting and duck.Boost > 0))
	input.Dive = diving
	if diving then
		input.JumpPressed = false
	end
end

local function onHeartbeat(dt: number)
	local ballRoot = Ball.Root
	if not ballRoot then
		return
	end
	local now = os.clock()
	recordBall(ballRoot, now)
	local roles: { [Ducks.Duck]: number } = {}
	local ranked = false
	local ease: { [string]: boolean }? = nil
	for _, duck in Ducks.List do
		if duck.IsBot and not duck.Root.Anchored and duck.Frozen then
			-- results screen: float without input
			DuckPhysics.step(duck.Rig, duck.State, idleInput, false, dt)
			duck.Boosting = false
		elseif duck.IsBot and not duck.Root.Anchored then
			local brain = brains[duck]
			if not brain then
				brain = {
					NextThink = 0,
					StuckTime = 0,
					WantJump = false,
					JumpedAt = 0,
					DodgeRolled = false,
					DodgeOk = false,
					DiveUntil = 0,
					DiveAt = 0,
					Strip = nil,
					StripSince = 0,
					StripAt = 0,
				}
				brains[duck] = brain
			end
			if now >= brain.NextThink then
				brain.NextThink = now + skillOf(duck).ThinkRate
				if not ranked then
					ranked = true
					for teamName, team in Config.Teams do
						for i, d in rankTeam(teamName, ballRoot.Position, -team.Sign) do
							roles[d] = i
						end
					end
				end
				if not ease then
					ease = easedTeams()
				end
				think(duck, brain, roles[duck] or 2, ballRoot, now, (ease :: { [string]: boolean })[duck.Team] == true)
			end
			-- a dive ends on time even between thinks (letting go is what bursts the bot out)
			if duck.Input.Dive and now >= brain.DiveUntil then
				duck.Input.Dive = false
			end
			if now < duck.SpinUntil then
				-- bonked: spin out with a little steering and no boost (Config.Bonk)
				local input = duck.Input
				local spun = table.clone(input)
				spun.Move = input.Move * BONK.ControlDuring
				spun.Boost = false
				spun.JumpPressed = false
				DuckPhysics.step(duck.Rig, duck.State, spun, false, dt)
				local t = 1 - (duck.SpinUntil - now) / BONK.SpinTime
				local spin = CFrame.Angles(0, t * BONK.SpinTurns * 2 * math.pi, 0)
				duck.Rig.Align.CFrame = spin * duck.Rig.Align.CFrame
				duck.Boosting = false
			else
				DuckPhysics.step(duck.Rig, duck.State, duck.Input, duck.Boost > 0, dt)
				duck.Boosting = duck.Input.Boost
			end
			duck.Input.JumpPressed = false
		end
	end
	-- forget removed bots
	for duck in brains do
		if not table.find(Ducks.List, duck) then
			brains[duck] = nil
		end
	end
end

function Bots.start()
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Studio trailer capture (Services/Trailer): no keepers, so attacks finish on camera
function Bots.setKeepers(on: boolean)
	keepers = on
end

return Bots
