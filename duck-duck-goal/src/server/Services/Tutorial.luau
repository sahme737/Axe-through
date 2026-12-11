--!strict
-- The guided first lesson (Config.Tutorial): swim and boost through hoops, bump the ball, then score
-- a real goal (DUNCK banner and replay through Match.scoreGoal). Dive and jump are taught as tips in
-- the first match (TutorialUi). The lesson counts as done the moment the tutorial goal scores
-- (OnFinished); after the replay and the "LET'S PLAY!" card, OnPlay switches this same server to a
-- Bots Easy match (Session). Solo, in the real arena, no bots. The server checks every step from the duck's position and boost; TutorialUi draws the
-- hoops and cards from the attributes on ReplicatedStorage.Tutorial:
--   Active, Step (step Id, "Welcome", "Goal" during the celebration, "Done"), Index, Count, Kind,
--   Target (Vector3), Radius, Hint (bool), Help (0-2), Pulse (bumps when a step is done), Player
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Geo = require(Shared:WaitForChild("ArenaGeometry"))
local Ducks = require(script.Parent:WaitForChild("Ducks"))
local Ball = require(script.Parent:WaitForChild("Ball"))
local Match = require(script.Parent:WaitForChild("Match"))

local T = Config.Tutorial
local ORIGIN = Config.Arena.Origin
local PARK = ORIGIN + Vector3.new(0, -Config.Arena.FloorDepth - 60, 0) -- out of sight under the pool

local Tutorial = {}

-- set by Session: OnFinished when the tutorial goal scores, OnPlay after the "LET'S PLAY!" card
Tutorial.OnFinished = nil :: ((player: Player) -> ())?
Tutorial.OnPlay = nil :: ((player: Player) -> ())?
-- onboarding funnel steps: "TutorialStart", "SwimBoostDone", "BumpDone", "TutorialGoal"
Tutorial.OnProgress = nil :: ((player: Player, step: string) -> ())?

local function progress(player: Player, step: string)
	local cb = Tutorial.OnProgress
	if cb then
		cb(player, step)
	end
end

local info: Configuration? = nil
local active: Player? = nil
local thread: thread? = nil
local touched = false
local goalSign: number? = nil
local playNow = false -- the player pressed LET'S PLAY on the finish card

local function attrs(): Configuration
	local c = info
	if not c then
		c = Instance.new("Configuration")
		c.Name = "Tutorial"
		c:SetAttribute("Active", false)
		c.Parent = ReplicatedStorage
		info = c
	end
	return c
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function attackSign(): number
	return -Config.Teams[T.Team].Sign
end

local function setStep(id: string, index: number, kind: string, target: Vector3?, radius: number?)
	local c = attrs()
	c:SetAttribute("Step", id)
	c:SetAttribute("Index", index)
	c:SetAttribute("Kind", kind)
	c:SetAttribute("Target", target)
	c:SetAttribute("Radius", radius or 0)
	c:SetAttribute("Hint", false)
	c:SetAttribute("Help", 0)
end

local function pulse()
	local c = attrs()
	local n = c:GetAttribute("Pulse")
	c:SetAttribute("Pulse", (if type(n) == "number" then n else 0) + 1)
end

-- Where the score step's last help puts the ball: on the water in front of the goal mouth.
local function setupSpot(): Vector3
	local mouth = Geo.goalTarget(attackSign())
	local inward = flat(ORIGIN - mouth)
	inward = if inward.Magnitude > 1e-3 then inward.Unit else Vector3.xAxis * -attackSign()
	local p = mouth + inward * T.SetupDistance
	return Vector3.new(p.X, Geo.WaterY + 3, p.Z)
end

local function placeBall(pos: Vector3)
	Ball.moveTo(pos)
	Ball.release()
end

-- Waits for a hoop step: through the hoop (and boosting on the way, for the boost step).
local function hoopStep(duck: Ducks.Duck, step: Config.TutorialStep)
	local target = ORIGIN + (step.Pos or Vector3.zero)
	local radius = step.Radius or 8
	local boosted = 0
	local started = os.clock()
	local last = started
	local c = attrs()
	while true do
		task.wait(0.05)
		local now = os.clock()
		if duck.Boosting then
			boosted += now - last
		end
		last = now
		if now - started > T.HintAfter then
			c:SetAttribute("Hint", true)
		end
		local pos = duck.Root.Position
		local near = flat(pos - target).Magnitude < radius
		local ok = false
		if step.Kind == "Dive" then
			ok = near and pos.Y < Geo.WaterY - T.DiveDepth
		elseif step.Kind == "Air" then
			ok = near and pos.Y > Geo.WaterY + T.AirHeight
		else
			ok = near and math.abs(pos.Y - target.Y) < radius + T.HoopVertical
			if step.Id == "Boost" and boosted < T.BoostNeeded then
				ok = false
			end
		end
		if ok then
			return true
		elseif now - started > T.StepTimeout then
			return false -- timed out: move on without the "done" report
		end
	end
end

local function touchStep()
	touched = false
	placeBall(ORIGIN + T.BallStart)
	local started = os.clock()
	local c = attrs()
	while not touched and os.clock() - started <= T.StepTimeout do
		task.wait(0.05)
		if os.clock() - started > T.HintAfter then
			c:SetAttribute("Hint", true)
		end
		local root = Ball.Root
		if root then
			c:SetAttribute("Target", root.Position)
		end
	end
end

-- Score step: the goal's suction grows with time; the ball is put back if it wanders off, and at
-- the last help level set up right in front of the goal.
local function scoreStep(): number
	goalSign = nil
	-- start from a clean spot (the ball may have drifted into a goal during the bump step)
	placeBall(ORIGIN + T.ScoreBallStart)
	local c = attrs()
	local mouth = Geo.goalTarget(attackSign())
	c:SetAttribute("Target", mouth)
	Ball.SuctionScale = T.Suction[1]
	Match.setState("Playing")
	local started = os.clock()
	local farSince: number? = nil
	local help = 0
	while true do
		task.wait(0.1)
		local sign = goalSign
		if sign then
			goalSign = nil
			if sign == attackSign() then
				return sign
			end
			-- own goal: put the ball back and point the right way
			c:SetAttribute("Hint", true)
			task.wait(0.6)
			placeBall(ORIGIN + T.ScoreBallStart)
			Match.setState("Playing")
		end
		local elapsed = os.clock() - started
		local want = if elapsed > T.HelpAfter[2] then 2 elseif elapsed > T.HelpAfter[1] then 1 else 0
		if elapsed > T.HintAfter then
			c:SetAttribute("Hint", true)
		end
		if want > help then
			help = want
			c:SetAttribute("Help", help)
			Ball.SuctionScale = T.Suction[help + 1]
			if help == 2 then
				placeBall(setupSpot())
			end
		end
		local root = Ball.Root
		if help >= 1 and root then
			if flat(root.Position - mouth).Magnitude > T.LeashDistance then
				farSince = farSince or os.clock()
				if os.clock() - (farSince :: number) > T.BallLeash then
					farSince = nil
					placeBall(if help == 2 then setupSpot() else ORIGIN + T.ScoreBallStart)
				end
			else
				farSince = nil
			end
		end
	end
end

local function run(player: Player)
	local c = attrs()
	Match.resetScore()
	Match.setState("Tutorial")
	Ball.SuctionScale = 1
	Ball.moveTo(PARK)
	local duck = Match.spawnPlayerDuck(player, T.Team, 1)
	setStep("Welcome", 0, "", nil, nil)
	progress(player, "TutorialStart")
	task.wait(T.WelcomeTime)
	Ducks.unfreeze(duck)

	for i, step in T.Steps do
		if not duck.Model.Parent then
			return
		end
		local target = if step.Pos then ORIGIN + step.Pos else nil
		setStep(step.Id, i, step.Kind, target, step.Radius)
		local did = true
		if step.Kind == "Ball" then
			touchStep()
			did = touched
		elseif step.Kind == "Goal" then
			local sign = scoreStep()
			setStep("Goal", i, "Goal", nil, nil)
			pulse()
			progress(player, "TutorialGoal")
			-- done the moment the goal scores (a player who leaves during the replay keeps it)
			local finished = Tutorial.OnFinished
			if finished then
				finished(player)
			end
			Match.scoreGoal(sign) -- DUNCK, celebration and the replay
			break
		else
			did = hoopStep(duck, step)
		end
		if did and step.Id == "Boost" then
			progress(player, "SwimBoostDone")
		elseif did and step.Kind == "Ball" then
			progress(player, "BumpDone")
		end
		if did then
			pulse()
		end
		task.wait(T.StepPause)
	end

	-- finished: float on the water, cheer, then the first real match on this server
	Ball.SuctionScale = 1
	Match.setState("Tutorial")
	playNow = false
	setStep("Done", #T.Steps + 1, "", nil, nil)
	if duck.Model.Parent then
		Ducks.unfreeze(duck)
	end
	local shown = os.clock()
	while os.clock() - shown < T.FinishTime and not playNow do
		task.wait(0.1)
	end
	c:SetAttribute("Step", "Leaving")
	local play = Tutorial.OnPlay
	if play and player.Parent then
		play(player)
	end
end

-- Creates the attributes folder up front, so clients can wait for it on every server.
function Tutorial.init()
	attrs()
end

function Tutorial.player(): Player?
	return active
end

function Tutorial.isActive(): boolean
	return active ~= nil
end

-- LET'S PLAY pressed on the finish card: skip the rest of its wait.
function Tutorial.letsPlay(player: Player)
	if active == player and attrs():GetAttribute("Step") == "Done" then
		playNow = true
	end
end

function Tutorial.start(player: Player)
	Tutorial.stop()
	active = player
	local c = attrs()
	c:SetAttribute("Player", player.UserId)
	c:SetAttribute("Count", #T.Steps)
	c:SetAttribute("Pulse", 0)
	c:SetAttribute("Active", true)
	Match.OnTutorialTouch = function(duck: Ducks.Duck)
		if duck.Player == active then
			touched = true
		end
	end
	Match.OnTutorialGoal = function(sign: number)
		goalSign = sign
	end
	thread = task.spawn(run, player)
end

function Tutorial.stop()
	local t = thread
	thread = nil
	if t and coroutine.status(t) ~= "dead" and t ~= coroutine.running() then
		task.cancel(t)
	end
	active = nil
	Match.OnTutorialTouch = nil
	Match.OnTutorialGoal = nil
	Ball.SuctionScale = 1
	local c = attrs()
	c:SetAttribute("Active", false)
	c:SetAttribute("Step", "")
	c:SetAttribute("Target", nil)
end

function Tutorial.playerLeft(player: Player)
	if active == player then
		Tutorial.stop()
	end
end

return Tutorial
