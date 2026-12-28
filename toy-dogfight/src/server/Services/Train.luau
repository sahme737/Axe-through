--!strict
-- The toy train: one firework for whoever gets there first once its glass dome has popped. Runs only when Train.begin() is called (a job).
--   Train.prize(): Vector3? while it is on the wagon. Train.isOpen(now): it can be taken.
--   Attribute OpensAt: server time the dome pops; stays until the train leaves, then 0. Train.reset() between matches.
-- Calls out: Match.live(), Match.award(...), Weapons.give(n, "firework"), Jobs.took(n)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Config = require(Shared.Config.Match)
local TrainPath = require(Shared.TrainPath)

local Train = {}
Train.startedAt = nil :: number?
Train.hasPrize = false

local ctx: { [string]: any } = {}
local folder: Folder
local before: Vector3? = nil

local function publish()
	folder:SetAttribute("Active", Train.startedAt ~= nil)
	folder:SetAttribute("StartedAt", Train.startedAt or 0)
	folder:SetAttribute("HasPrize", Train.hasPrize)
	folder:SetAttribute("OpensAt", if Train.startedAt then Train.startedAt + Config.Train.openAfter else 0)
end

function Train.prize(): Vector3?
	local started = Train.startedAt
	if not started or not Train.hasPrize then
		return nil
	end
	return TrainPath.prize(workspace:GetServerTimeNow() - started)
end

function Train.isOpen(now: number): boolean
	local started = Train.startedAt
	return started ~= nil and Train.hasPrize and now - started >= Config.Train.openAfter
end

local function stop(tell: boolean)
	local was = Train.startedAt ~= nil
	Train.startedAt = nil
	Train.hasPrize = false
	before = nil
	publish()
	if was and tell then
		Broadcast.all("Train", { state = "gone" })
	end
end

function Train.reset()
	stop(true)
end

function Train.begin()
	Train.startedAt = workspace:GetServerTimeNow()
	Train.hasPrize = true
	publish()
	Broadcast.all("Train", { state = "start" })
end

function Train.step(_dt: number, now: number)
	if not ctx.Match.live() then
		if Train.startedAt then
			stop(true)
		end
		return
	end
	local started = Train.startedAt
	if not started then
		return
	end
	if now - started >= TrainPath.duration then
		stop(true)
		return
	end
	if not Train.hasPrize then
		return
	end
	local at = TrainPath.prize(now - started)
	local from = before or at
	before = at
	if not Train.isOpen(now) then
		return
	end
	for _, p in ctx.Planes.list do
		if p.alive and Ballistics.sweep(from, at, p.prev, p.state.position, Config.Train.prizeRadius + p.stats.radius) and ctx.Weapons.give(p.n, "firework") then
			Train.hasPrize = false
			publish()
			Broadcast.all("Train", { state = "taken", slot = p.n })
			ctx.Jobs.took(p.n)
			break
		end
	end
end

function Train.start(_: any)
	Broadcast.onReady(function(player: Player)
		if Train.startedAt then -- where it is and whether the prize is on it are attributes
			Broadcast.to(player, "Train", { state = "start", late = true })
		end
	end)
end

function Train.init(context: { [string]: any })
	ctx = context
	folder = Instance.new("Folder")
	folder.Name = "Train"
	publish()
	folder.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

return Train
