--!strict
-- Runs one operation: steps, squad and wingmen, enemy waves, carrying, bosses and their attacks, help, stars and the end. All numbers: Config/Ops.
-- Match owns the loop and the modes and calls Ops.step; the rules are in docs/OPS.md 5 and 8.
--
-- WHAT CLIENTS SEE (positions of targets and boss: Shared/OpRules, never streamed)
-- MatchState: Mode "Hangar" | "Op" | "Battle"; Phase "Hangar" | "Briefing" (map coming, nobody flies) | "Playing" | "Results"; MatchId new for every mission.
-- MatchState.Slots.<n>: Active = false: seat not used in this mission. Spare = spare planes of that person (nil = endless), Out = true: none left, watches.
-- MatchState.Targets.<id>: 1..4 quarters of health = there to be hit now, 0 = broken, nil = not open yet (gate while turrets stand).
-- MatchState.Op attributes:
--   Id, Level, Step, Steps, Text, Have, Need, EndsAt, Lives (nil = endless), Share + ShareKind ("boss" | "") + Boss (name), At (arrow, nil = none)
--   State      "brief" | "fly" | "payoff" (nobody shoots, clock stands still) | "finisher" (waits for somebody to fly through `At`) | "over"
--   Phase      1.. of the boss; 0 = no boss yet
--   Open       false: what this phase is about is shut (collar dark, core behind its doors, hull in foam) and hardly takes a hit; true: open, shoot!
--              nil: nothing here opens and shuts. Only the phase's own target shuts: turrets, planes, toys always take the whole hit
--   OpenAt     server time of the next change. Open first; shuts sooner if it loses enough, opens Rules.crack sooner for every hit. A new phase waits: the open time runs from the first
--              hit of a person, or after Rules.approach seconds; OpenAt says the latest it can be, and moves with the hit. nil with Open
--   ShareKind  also "hold" (Boss = what is being guarded): Share runs from 0 to 1 while the squad guards it, `At` is the place. Every enemy
--              plane down moves it on. State stays "fly", Have = Need; the next change is `stepDone`
--   Item       "" or what is carried in this step: "key" | "pilot" | "egg"; Items = how many
--   Carrier1.. slot that has item i, 0 = nobody       Place1.. where it hangs when nobody has it (Vector3)
--              both nil = not there: not out yet, or brought. A pilot comes out when his bubble pops, the egg when its glass does, the key at once
--   Move       how the boss walks: "d v at turn" (OpRules.read; TargetRules.follow does it for you). Then OpRules.boss(serverTime) is its CFrame.
--              v is about 0 when it stands. Changes a few times a minute, never streamed
--   Help       0 | 1 (arrow pulses, a wingman flies ahead) | 2 (and what is next got weaker)
--   Crumbs     where the General stands in this step
--   Golden     where the golden toy hides, nil once found. Golden2, Golden3: two more in Gold Rush
--   Mercy      nil | 1.4: on Easy nobody has hit anything for a while, and the targets are hit that much wider (OpRules.grow; client: OpProps)
--   Twist      nil | "rockets" | "ducks" | "turbo" | "tiny" | "gold" (Config.Ops.Twists: name, text), there before "brief". Planes: Shared/Twist
--   First      true: somebody's very first flight (no briefing; `beat`s below)
-- `Game` "Op" {state = ...}:
--   "brief"    {id, level, twist?}                      "step"     {step, id, verb, text}
--   "stepDone" {step, id, payoff, time, slot?}          "finisher" {payoff, at, seconds}   then stepDone, `slot` = who flew through (nil = by itself)
--   "boss"     {phase, id, name, text}                  "line"     {text, mood}    General Rook, never within 3 s of a new sentence
--   "item"     {what = "out" | "taken" | "dropped" | "back" | "brought", i, slot?, pos}. dropped: pos = where it fell from, Place<i> = where it hangs
--   "chunk"    {n, pos, small = true}   half the health of target n is gone: a small piece flies off, once for each target
--              {n, pos, left}   a boss has lost all it can in one opening: a big piece flies off target n, batteries fall, it snaps shut.
--              left = share of its health, 0..1
--   "help"     {text, level, n?}   n = the target that got weaker     "overtime" {text, seconds}     "triple" {text, slots, n}
--   "hold"     {text, name, seconds, at}   the guarding begins (joined later: see ShareKind)
--   "golden"   {slot, pos}                              "beat"     {id, text, pos?}   first flight, ids of Config.Ops.FirstFlight.beats
--   "attack"   ONE event for every attack, as its warning begins: {id, kind = "aimed" | "ring" | "bite" | "stomp" | "sweep", n (target that does it, 0 = the
--              boss: OpRules.mouth, or its feet for a stomp), start, at (server times: warning begins, it happens), slot (whom it is after),
--              pos? (aimed: where it will fly; bite: where the jaws shut, fixed from the start; stomp: its centre on the floor),
--              radius, range, count, speed, low?, high?}
--     If n breaks before `at`, it is called off. aimed and ring then send `Shot` {slot = 0, weapon = id, from = n, origin, dir, id} for each piece,
--     WeaponDef: OpRules.weapon(id). They fly straight and stop at walls. A bite hits within `radius` of `pos` at `at`.
--     A sweep (the tail) hits at `at` whoever is within `range` of OpRules.boss(at), not in front of him (more than `radius` ahead), and from `low` to
--     `high` above the floor. A stomp's ring runs out from `pos` along the floor at `speed` until `range`, and hits planes lower than `high` above the floor.
--     What it did to a plane is a normal `Hit` with by = 0 and weapon = the attack's id.
-- `Game` "Phase" as in Battle. "TargetHit", "TargetDown" as in Battle, n = 301 and up.
-- `Game` "TargetHit" has shut = true when it hit something shut: answer it with a dull ping and "CRACK IT!", never with nothing.
-- `Game` "OpResults", once per person: {id, level, success, reason = "win" | "time" | "planes", seconds, stars, got = {done = , quick = , third = true | false}, wasStars, best,
--   newBest, newStars, twist?, rows, mvp, titles, moment, closeness, bossLeft?, step, rewards, unlocks, nextId, nextLevel}. rows as in `Results`, people first,
--   with brought, escort, golden, targets (health taken off op things). Then nothing starts by itself. After a StartOp: AgainCount/AgainNeed as in
--   Battle, EndsAt = when it goes without the others. Those who flew choose; who sits down during the results flies along, and chooses only when
--   the others have left or do nothing for IDLE_CREW seconds. The golden toy is paid in `rewards`, at the end. Somebody who joined late and did too
--   little (Config.Ops.Late) gets success = true, stars = 1 and no coins: the mission still counts for them.
-- Picture calls: Action "Call" {id = "help" | "follow" | "nice" | "thanks"} -> `Game` "Call" {slot, id}. Remote "Here" (map id): this client has all of the map
--   and shows neither film nor card (client/Stage says it by itself). "Here" ("film"): it is showing a cutscene or the briefing's card. The mission starts
--   when everybody is ready, STALL seconds after the map came if somebody is, else after PATIENCE (slow map) or FILM; who is late takes off when ready.
--
-- FOR SERVER CODE: Ops.active, Ops.calm(), Ops.start(id, level, by, squad), Ops.step(dt, now), Ops.seated(n), Ops.down(n, by, assists, pos), Ops.launch(n),
--   Ops.respawn(n), Ops.hit(target, by, took), Ops.count(n, stat, amount?), Ops.acted(n), Ops.carries(n), Ops.leader(n), Ops.thing(n), Ops.pilots()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Broadcast = require(script.Parent.Parent.Broadcast)
local Ballistics = require(Shared.Ballistics)
local Collide = require(Shared.Collide)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Ops)
local Economy = require(Shared.Economy)
local Flight = require(Shared.Flight)
local HouseBuilder = require(script.Parent.HouseBuilder)
local MeshKit = require(ReplicatedStorage.Shared.MeshKit)
local MeshOrder = require(ReplicatedStorage.Shared.Config.MeshOrder)
local Sculpt = require(ReplicatedStorage.Shared.Sculpt)
local Layout = require(Shared.Layout)
local MatchConfig = require(Shared.Config.Match)
local Net = require(Shared.Net)
local OpRules = require(Shared.OpRules)
local TargetRules = require(Shared.TargetRules)

local RULES, HELP, SCORE = Config.Rules, Config.Help, Config.Score :: { [string]: number }
local BRIEF = 3 -- seconds of briefing when the map is there already
local PATIENCE = 12 -- seconds a mission waits for a slow phone to get the map
local FILM = 45 -- and for a cutscene or the briefing's card: longer than the longest film before a mission and Ui.Briefing.long
local STALL = 8 -- but no longer than this once somebody is ready
local SETTLE = 1 -- seconds until the client of a late joiner has said that it shows a card
local OTHERS = 6 -- seconds the rest of the squad has to press after the first
local LINES_AFTER = 3 -- seconds a new sentence stands alone
local STALE = 9 -- a line nobody could hear in time is left out
local EVERY = 0.25 -- seconds between looks at arrow, share, help
local STILL = 0.01 -- studs a second: it stands, but keeps its nose where it is
local IDLE_CREW = 20 -- seconds somebody new waits on the results of others before their own wish counts
local FIRST_MISSILE = 55 -- the first flight's beat "missile"

type Item = { state: string, carrier: number, life: number, at: Vector3?, home: Vector3, droppedAt: number }
type Pending = { attack: Config.Attack, n: number, at: number, to: Vector3?, front: number, hit: { [number]: boolean } }
type Stats = { [string]: number }
type Mission = {
	def: Config.Operation,
	id: string,
	level: number,
	rule: any,
	state: string, -- "loading" | "brief" | "fly" | "payoff" | "finisher" | "over"
	since: number, -- of the state
	first: boolean,
	step: number,
	stepAt: number, -- seconds of flying when it began
	seconds: number, -- flown, payoffs left out
	limit: number,
	overtime: boolean,
	have: number,
	progressAt: number, -- in seconds flown
	help: number,
	helpAt: number,
	phase: number,
	phaseAt: number, -- in seconds flown
	open: boolean?, -- of a phase with a rhythm; nil = always
	turnAt: number, -- when it opens or shuts next
	shutAt: number,
	waits: boolean, -- a new phase: its open time runs from the first hit
	hitAt: number, -- a person last hit a target of this step, or there was nothing to hit
	mercy: number,
	worked: { [number]: number }, -- target -> health that people took off it
	pieces: { [number]: boolean }, -- targets that have lost one
	budget: number, -- health it may still lose before it snaps shut
	hold: number?, -- seconds flown when guarding began
	quicker: number, -- seconds saved by shooting enemies down
	items: { Item },
	shares: { number }, -- of each step, 0..1
	waves: { number }, -- how many of each wave still have to come
	fallen: { number }, -- broken since the last look
	line: { text: string, mood: string, at: number }?,
	lineAt: number,
	said: { [string]: boolean },
	textAt: number,
	text: string,
	twist: string?, -- Config.Twists
	golden: { Vector3? }, -- hidden toys; a found one is nil
	goldenFound: boolean,
	lost: boolean, -- a person went down
	beats: { [string]: boolean }, -- of the first flight, said already
	bossHits: { [number]: number },
	tripleAt: number,
	pending: { Pending },
	timers: { [string]: number },
	chase: number, -- slot Rexy is after, 0 = nobody
	chaseFrom: number,
	rest: { [number]: number }, -- slot -> left alone until then
	steerAt: number,
	low: boolean,
	ice: number, -- share of its speed the boss has lost
	iceAt: number,
}

local Ops = {}
Ops.active = nil :: Mission?
Ops.result = nil :: any -- of the last mission, for tests

local ctx: { [string]: any } = {}
local folder: Folder
local shown: { [string]: any } = {}
local random = Random.new()
local now = 0
local lookAt = 0
local crew = 1 -- people the health is made for
local shelfTurn = 0
local lastShot = 0
local stats: { [number]: Stats } = {} -- by UserId, for people
local spare: { [number]: number } = {} -- by UserId
local crashes: { [number]: number } = {}
local spree: { number } = {}
local broken: { [number]: boolean } = {} -- targets of this mission
local bags: { [Player]: { left: { string }, last: string } } = {} -- twists still to come
local here: { [Player]: string } = {} -- the map their client has complete
local settle: { [number]: number } = {} -- slot -> not before
local waiting: { [number]: number } = {} -- slot -> takes off by then at the latest: its pilot joined late
local opened: { BasePart } = {} -- made flyable; solid again next time
local goldenTurn: { [string]: number } = {}
local pressed: { [Player]: boolean } = {}
local flew: { [number]: boolean } = {} -- UserIds that were in the mission when it ended: they say what comes
local wishes: { [Player]: { id: string?, level: number, at: number } } = {} -- no id: JOIN, whatever the others fly
local nextOp: { id: string, level: number, at: number, by: Player }? = nil

local function set(key: string, value: any)
	if shown[key] ~= value then
		shown[key] = value
		folder:SetAttribute(key, value)
	end
end

local function say(state: string, data: { [string]: any }?)
	local out: { [string]: any } = data or {}
	out.state = state
	Broadcast.all("Op", out)
end

-- People --------------------------------------------------------------------------------------------------------------

function Ops.pilots(): { any } -- planes of the people, flying or not
	local out = {}
	for _, s in ctx.Slots.list do
		if s.player and s.team == 1 then
			table.insert(out, ctx.Planes.list[s.n])
		end
	end
	return out
end

local function nearestPilot(to: Vector3): (any, number)
	local best, bestD = nil :: any, math.huge
	for _, p in Ops.pilots() do
		if p.alive then
			local d = (p.state.position - to).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	return best, bestD
end

local function squadSeat(s: any): boolean
	return s.team == 1 and (s.n + 1) / 2 <= Config.Wingmen.squad
end

local function statsOf(n: number): Stats?
	local player = ctx.Slots.player(n)
	if not player then
		return nil
	end
	local mine = stats[player.UserId]
	if not mine then
		mine = { acts = 0, time = 0, toy = 0 } -- seconds in the squad; golden toys found meanwhile
		for key in SCORE do
			mine[key] = 0
		end
		stats[player.UserId] = mine
	end
	return mine
end

local function scoreOf(n: number): number
	local mine, sum = statsOf(n), 0
	if mine then
		for key, worth in SCORE do
			sum += mine[key] * worth
		end
	end
	return math.floor(sum + 0.5)
end

function Ops.acted(n: number) -- hit something
	local mine = statsOf(n)
	if mine then
		mine.acts += 1
	end
end

-- Whom a wingman stays with
function Ops.leader(n: number): any
	local alive = {}
	for _, p in Ops.pilots() do
		if p.alive then
			table.insert(alive, p)
		end
	end
	return alive[(n // 2) % math.max(#alive, 1) + 1]
end

-- The General -----------------------------------------------------------------------------------------------------------

local function speak(m: Mission, line: Config.Line)
	m.line = { text = line.text, mood = line.mood, at = now }
end

function Ops.event(id: string)
	local m = Ops.active
	if m and not m.said[id] and not m.line then
		m.said[id] = true
		speak(m, Config.Events[id].line)
	end
end

local function lines(m: Mission)
	local line = m.line
	if line and now - m.lineAt >= RULES.linesGap and (now - m.textAt >= LINES_AFTER or m.state ~= "fly") then
		m.line = nil
		if now - line.at <= STALE then
			m.lineAt = now
			say("line", { text = line.text, mood = line.mood })
		end
	end
end

local function sentence(m: Mission, text: string)
	m.text, m.textAt = text, now
	set("Text", text)
end

function Ops.count(n: number, stat: string, amount: number?)
	local m, mine = Ops.active, statsOf(n)
	if not m or not mine or m.state == "over" then
		return
	end
	mine[stat] += amount or 1
	mine.acts += 1
	ctx.Slots.set(ctx.Slots.list[n], "Score", scoreOf(n))
	if stat == "smash" then
		table.insert(spree, now)
		while spree[1] and now - spree[1] > 15 do
			table.remove(spree, 1)
		end
		if #spree >= Config.Events.spree.need then
			Ops.event("spree")
		end
	end
end

-- Things to hit ------------------------------------------------------------------------------------------------------------

local function numbers(step: number, id: string?): { number }
	local out = {}
	for _, target in OpRules.targets() do
		local info = OpRules.info(target.n) :: OpRules.Info
		if info.step == step and (id == nil or info.def.id == id) then
			table.insert(out, target.n)
		end
	end
	return out
end

local function allDown(step: number, id: string?): boolean
	for _, n in numbers(step, id) do
		if not broken[n] then
			return false
		end
	end
	return true
end

local function placeOf(n: number): Vector3
	return TargetRules.at(TargetRules.byNumber[n], now)
end

local function healthOf(m: Mission, def: Config.Target): number
	return OpRules.health(def, m.level) * m.rule.health * Config.People.health[crew]
end

local function openTargets(m: Mission, step: number)
	for _, def in m.def.steps[step].targets do
		if def.after and not allDown(step, def.after) then
			continue
		end
		for _, n in numbers(step, def.id) do
			if not broken[n] and not ctx.Targets.byNumber[n] then
				ctx.Targets.spawn(TargetRules.byNumber[n], healthOf(m, def), 2, function()
					table.insert(m.fallen, n) -- things may only change between steps
				end)
			end
		end
	end
end

local function open(name: string) -- a model of the map: nothing to bounce off any more
	local house = workspace:FindFirstChild("House")
	local model = house and house:FindFirstChild(name, true)
	local parts = if model then model:GetDescendants() else {}
	if model then
		table.insert(parts, model)
	end
	for _, part in parts do
		if part:IsA("BasePart") and part.CanQuery then
			part.CanQuery = false
			table.insert(opened, part)
		end
	end
end

local function closeAll()
	for _, part in opened do
		if part.Parent then
			part.CanQuery = true
		end
	end
	table.clear(opened)
	ctx.Bots.gates(false)
end

local function openModel(n: number)
	local info = OpRules.info(n) :: OpRules.Info
	local name = info.def.model
	if name then
		open(if info.def.count > 1 then name .. info.index else name)
	end
end

local function nearestTarget(at: Vector3): (number?, number)
	local best, bestD = nil :: number?, math.huge
	for _, e in ctx.Targets.list do
		if e.alive and e.target.group == "op" then
			local d = (placeOf(e.target.n) - at).Magnitude
			if d < bestD then
				best, bestD = e.target.n, d
			end
		end
	end
	return best, bestD
end

function Ops.thing(n: number): number? -- what wingman n may shoot at: never far ahead of its person, unless it shows the way
	local m = Ops.active
	if not m or m.state ~= "fly" then
		return nil
	end
	local lead = Ops.leader(n)
	local best, d = nearestTarget(if lead then lead.state.position else ctx.Planes.list[n].state.position)
	return if best and (m.help > 0 or not lead or d < 170) then best else nil
end

local function progress(m: Mission)
	m.progressAt, m.helpAt = m.seconds, 0
	if m.help ~= 0 then
		m.help = 0
		set("Help", 0)
		for _, b in ctx.Bots.brains do
			b.role = if b.role == "lead" then "wing" else b.role
		end
	end
end

local function rhythmic(m: Mission, info: OpRules.Info): boolean -- does the phase open and shut this one?
	local boss = m.def.steps[m.step].boss
	return m.open ~= nil and boss ~= nil and info.step == m.step and info.def.id == boss.phases[m.phase].targets
end

local function openTime(m: Mission): number
	local boss = m.def.steps[m.step].boss
	local rhythm = if boss and boss.phases[m.phase] then boss.phases[m.phase].rhythm else nil
	return if rhythm then rhythm.open else 0
end

local function mercy(m: Mission, grow: number)
	if m.mercy ~= grow then
		m.mercy = grow
		OpRules.grow(m.level, grow)
		set("Mercy", if grow > 1 then grow else nil)
	end
end

-- Half of it is gone: a small piece flies off. Not when a big one is due (chunk)
local function piece(m: Mission, info: OpRules.Info, n: number)
	local left = ctx.Targets.health(n)
	if m.pieces[n] or left > RULES.pieceAt or left <= 0.001 then
		return
	end
	local body = rhythmic(m, info)
	if body and m.open and m.budget <= 0 then
		return
	end
	m.pieces[n] = true
	local at = placeOf(n)
	if body then
		ctx.Batteries.drop(RULES.chunk, at)
	end
	say("chunk", { n = n, pos = at, small = true })
end

-- Targets tells: `by` took this much health off target n
function Ops.hit(n: number, by: number, took: number)
	local m, info = Ops.active, OpRules.info(n)
	local person = by ~= 0 and ctx.Slots.player(by) ~= nil
	if m and info and person and info.step == m.step then
		m.hitAt = now
		m.worked[n] = (m.worked[n] or 0) + took
		mercy(m, 1)
	end
	if m and info and rhythmic(m, info) then
		if m.open and m.waits and person then -- they are here: now it runs
			m.waits, m.turnAt = false, now + openTime(m)
			set("OpenAt", m.turnAt)
		end
		if m.open then
			m.budget -= took
			if m.budget <= 0 then -- ouch! It snaps shut, at the next look
				m.turnAt = math.min(m.turnAt, now)
			end
		elseif person then -- crack it: every hit opens it a little sooner
			m.turnAt = math.min(m.turnAt, math.max(m.turnAt - RULES.crack, m.shutAt + RULES.shutLeast))
			set("OpenAt", m.turnAt)
		end
	end
	if m and info then
		piece(m, info, n)
	end
	if not m or not info or by == 0 then
		return
	end
	local mine = statsOf(by)
	if mine then
		mine.damage += took / 10
		mine.acts += 1
		ctx.Slots.set(ctx.Slots.list[by], "Score", scoreOf(by))
		progress(m)
	end
	local boss = m.def.steps[info.step].boss
	if boss and info.step == m.step then
		m.bossHits[by] = now
		if mine and boss.chase and m.chase == 0 and now >= (m.rest[by] or 0) then
			m.chase, m.chaseFrom = by, now
		end
	end
end

-- Did people do their share: of target n, or of all that fell in this step and n?
local function fair(m: Mission, n: number): boolean
	local e = ctx.Targets.byNumber[n]
	if not e then
		return false
	elseif (m.worked[n] or 0) >= e.full * Config.Mercy.share then
		return true
	end
	local did, due = 0, e.full
	for other, took in m.worked do
		local o = ctx.Targets.byNumber[other]
		did += took
		if other ~= n and o and not o.alive then
			due += o.full
		end
	end
	return did >= due * Config.Mercy.share
end

-- What a robot's hit takes: company, not a replacement, and never the last bit. Only when people did a fair share and then hit nothing
-- for a while (mercy) do they finish it for them. One hit and hands off wins nothing
function Ops.robotHit(n: number, health: number, amount: number): number
	local m = Ops.active
	local last = if m and m.mercy > 1 and fair(m, n) then 0 else 1
	return math.min(amount * Config.Wingmen.things, math.max(0, health - last))
end

-- Carrying ----------------------------------------------------------------------------------------------------------------

local function showItem(m: Mission, i: number)
	local item = m.items[i]
	local there = item and (item.carrier ~= 0 or item.at ~= nil)
	set("Place" .. i, if there then item.at else nil)
	set("Carrier" .. i, if there then item.carrier else nil)
end

local function itemNews(m: Mission, i: number, what: string, slot: number?, pos: Vector3?)
	showItem(m, i)
	say("item", { what = what, i = i, slot = slot, pos = pos })
end

function Ops.carries(n: number): boolean
	local m = Ops.active
	for _, item in if m then m.items else {} do
		if item.carrier == n then
			return true
		end
	end
	return false
end

function Ops.carrier(): number -- somebody who carries, 0 = nobody
	local m = Ops.active
	for _, item in if m then m.items else {} do
		if item.carrier ~= 0 then
			return item.carrier
		end
	end
	return 0
end

local function comesOut(m: Mission, i: number, at: Vector3)
	local item = m.items[i]
	if item and item.state == "hidden" then
		item.state, item.at, item.home = "home", at, at
		itemNews(m, i, "out", nil, at)
	end
end

local function drop(m: Mission, i: number, pos: Vector3)
	local item = m.items[i]
	local slot = item.carrier
	item.carrier, item.state, item.droppedAt = 0, "dropped", now
	local floor = Collide.cast(pos, Vector3.new(0, -400, 0), 0)
	local low = (if floor then floor.Y else Layout.Bounds.min.Y) + 30
	item.at = Vector3.new(pos.X, math.min(pos.Y, low), pos.Z)
	itemNews(m, i, "dropped", slot, pos)
	Ops.event("dropped")
end

local function carrying(m: Mission)
	local rule = m.def.steps[m.step].carry
	if not rule then
		return
	end
	local to: Vector3 = Layout.Op[rule.to][1]
	local reach = RULES.reach.near * (if m.help >= 2 then 1.6 else 1)
	for i, item in m.items do
		if item.carrier ~= 0 then
			local p = ctx.Planes.list[item.carrier]
			if not p.alive or p.life ~= item.life or not ctx.Slots.player(p.n) then
				drop(m, i, p.state.position)
			elseif (p.state.position - to).Magnitude <= rule.range then
				item.state, item.carrier, item.at = "done", 0, nil
				m.have += 1
				set("Have", m.have)
				progress(m)
				Ops.count(p.n, "brought")
				if rule.id == "pilot" then
					ctx.Goals.count(p.n, "pilot")
				end
				itemNews(m, i, "brought", p.n, to)
			end
			continue
		end
		if item.state == "dropped" and now - item.droppedAt >= RULES.drop then
			item.state, item.at = "home", item.home
			itemNews(m, i, "back", nil, item.home)
		end
		local at = item.at
		if not at then
			continue
		end
		local best, bestD = nil :: any, math.huge
		for _, p in Ops.pilots() do
			if p.alive and (rule.many or not Ops.carries(p.n)) then
				local d = (p.state.position - at).Magnitude
				if d < bestD and Ballistics.sweep(at, at, p.prev, p.state.position, reach + p.stats.radius) then
					best, bestD = p, d
				end
			end
		end
		if best then
			item.state, item.carrier, item.life, item.at = "carried", best.n, best.life, nil
			ctx.Planes.unprotect(best.n)
			progress(m)
			Ops.count(best.n, "pickup")
			itemNews(m, i, "taken", best.n, at)
		end
	end
end

-- The boss ------------------------------------------------------------------------------------------------------------------

local function moves(): boolean -- the fort stands
	return OpRules.length() > 0
end

local function facing(): number
	return if OpRules.move.v < 0 then -1 else 1
end

local function walk(v: number, turn: boolean)
	OpRules.move = { d = OpRules.along(now) % OpRules.length(), v = v, at = now, turn = turn }
	set("Move", OpRules.write())
end

local function shareLeft(m: Mission): number -- of all that has to break in this step
	local left, full = 0, 0
	for _, n in numbers(m.step, nil) do
		local health = OpRules.health((OpRules.info(n) :: OpRules.Info).def, m.level)
		full += health
		if not broken[n] then
			left += if ctx.Targets.byNumber[n] then ctx.Targets.health(n) * health else health
		end
	end
	return if full > 0 then left / full else 0
end

local function pace(m: Mission): number
	local boss = m.def.steps[m.step].boss
	return if boss and boss.phases[m.phase] then math.max(boss.phases[m.phase].speed * (1 - m.ice), STILL) else STILL
end

function Ops.freeze(share: number) -- an ice lolly on the boss
	local m = Ops.active
	if m and m.phase > 0 and moves() and now - m.iceAt >= Combat.Slow.time + Combat.Slow.rest then
		m.ice, m.iceAt = share * RULES.freeze, now
		if math.abs(OpRules.move.v) > 1 then
			walk(facing() * pace(m), OpRules.move.turn and now - OpRules.move.at < OpRules.TURN)
		end
	end
end

local function thaw(m: Mission)
	if m.ice > 0 and now - m.iceAt >= Combat.Slow.time then
		m.ice = 0
		if math.abs(OpRules.move.v) > 1 then
			walk(facing() * pace(m), false)
		end
	end
end

local function always(m: Mission) -- nothing opens or shuts
	m.open = nil
	set("Open", nil)
	set("OpenAt", nil)
end

-- Shut: he attacks. Open: he is out of breath, and it is your turn
local function swing(m: Mission, open: boolean)
	local boss = m.def.steps[m.step].boss :: Config.Boss
	local p = boss.phases[m.phase]
	local rhythm = p.rhythm :: Config.Rhythm
	m.open, m.waits = open, false
	m.turnAt = now + (if open then rhythm.open else rhythm.shut)
	set("Open", open)
	set("OpenAt", m.turnAt)
	if open then
		m.budget = 0
		for _, n in numbers(m.step, p.targets) do
			m.budget += healthOf(m, (OpRules.info(n) :: OpRules.Info).def) * rhythm.most
		end
	else
		m.shutAt = now
		for i, attack in p.attacks do
			m.timers[attack.id] = now + 0.6 + (i - 1) * RULES.attackGap
		end
	end
end

-- All it may lose in one opening is gone: a big piece flies off, full of batteries, and it snaps shut
local function chunk(m: Mission)
	local boss = m.def.steps[m.step].boss :: Config.Boss
	for _, n in numbers(m.step, boss.phases[m.phase].targets) do
		if not broken[n] then
			local at = placeOf(n)
			if ctx.Targets.health(n) <= RULES.pieceAt then
				m.pieces[n] = true -- this was it
			end
			ctx.Batteries.drop(RULES.chunk, at)
			say("chunk", { n = n, pos = at, left = math.ceil(shareLeft(m) * 100) / 100 })
			return
		end
	end
end

-- What a hit on n really takes, before the robots' share is worked out, and whether it was shut. Never nothing: what is over the
-- budget counts as if it had shut already
function Ops.takes(n: number, amount: number): (number, boolean)
	local m, info = Ops.active, OpRules.info(n)
	if not m or not info or not rhythmic(m, info) then
		return amount, false
	end
	local free = if m.open then math.clamp(m.budget, 0, amount) else 0
	return free + (amount - free) * RULES.shutTakes, free == 0
end

local function phase(m: Mission, k: number)
	local boss = m.def.steps[m.step].boss :: Config.Boss
	local p = boss.phases[k]
	m.phase, m.phaseAt = k, m.seconds
	always(m)
	set("Phase", k)
	for _, attack in p.attacks do
		m.timers[attack.id] = now + math.max(2.5, attack.every * 0.6)
	end
	table.clear(m.bossHits)
	if p.rhythm then
		swing(m, true) -- he starts out of breath: shoot!
		m.waits, m.turnAt = true, m.turnAt + RULES.approach -- but nobody is there yet
		set("OpenAt", m.turnAt)
	end
	if moves() then
		walk(facing() * pace(m), false)
	end
	sentence(m, p.text)
	say("boss", { phase = k, id = p.id, name = boss.name, text = p.text })
	speak(m, p.line)
end

-- Rexy goes round after whoever hit him, for a while, then leaves them alone
local function steer(m: Mission, boss: Config.Boss)
	local rule = boss.chase
	if not rule or not moves() or now < m.steerAt then
		return
	end
	m.steerAt = now + 0.5
	local speed, dir = pace(m), facing()
	local standing = math.abs(OpRules.move.v) < 1
	if m.chase == 0 then
		if standing then
			walk(dir * speed, false)
		end
		return
	end
	local p = ctx.Planes.list[m.chase]
	if now - m.chaseFrom >= rule.time or not p.alive or not ctx.Slots.player(m.chase) then
		m.rest[m.chase] = now + rule.rest
		m.chase = 0
		walk(dir * speed, false)
		return
	end
	local turning = OpRules.move.turn and now - OpRules.move.at < OpRules.TURN + 1.5 -- not round and round
	local length = OpRules.length()
	local gap = (OpRules.nearest(p.state.position) - OpRules.along(now) + length / 2) % length - length / 2
	if math.abs(gap) < 12 then
		if not standing then
			walk(dir * STILL, false)
		end
	elseif gap * dir < 0 and not turning then
		walk(-dir * speed, true)
	elseif standing and not turning then
		walk(dir * speed, false)
	end
end

local function triple(m: Mission)
	local rule = RULES.triple
	if now < m.tripleAt or m.open == false then
		return
	end
	local slots, person = {}, 0
	for n, at in m.bossHits do
		if now - at <= rule.window then
			table.insert(slots, n)
			if ctx.Slots.player(n) and (person == 0 or at > m.bossHits[person]) then
				person = n
			end
		end
	end
	if #slots < rule.count or person == 0 then
		return
	end
	local n = nearestTarget(ctx.Planes.list[person].state.position)
	local info = if n then OpRules.info(n) else nil
	if n and info then
		m.tripleAt = now + RULES.tripleRest
		say("triple", { text = rule.text, slots = slots, n = n })
		ctx.Targets.wear(n, person, healthOf(m, info.def) * info.def.count * rule.damage)
	end
end

-- Attacks -----------------------------------------------------------------------------------------------------------------------

local function targetable(p: any): boolean
	return p.alive and p.protectedUntil <= now
end

local function sourceOf(n: number, time: number): Vector3?
	return if n ~= 0 then TargetRules.at(TargetRules.byNumber[n], time) else OpRules.mouth(time)
end

-- Who does it, and to whom: the two closest to each other, in sight
local function aim(a: Config.Attack, from: { number }): (number?, any)
	local who, whom, bestD = nil :: number?, nil :: any, a.range
	for _, n in from do
		local at = sourceOf(n, now)
		for _, p in if at then Ops.pilots() else {} do
			if targetable(p) then
				local d = (p.state.position - at :: Vector3).Magnitude
				local wall = if d < bestD then Collide.cast(at :: Vector3, p.state.position - at :: Vector3, 0) else nil
				if d < bestD and (not wall or (wall - at :: Vector3).Magnitude < 16) then -- its own solid parts do not count
					who, whom, bestD = n, p, d
				end
			end
		end
	end
	return who, whom
end

local function announce(m: Mission, a: Config.Attack, from: { number })
	if now < (m.timers[a.id] or 0) or m.open then
		return
	end
	local n, p = aim(a, from)
	if not n then
		m.timers[a.id] = now + 0.3
		return
	end
	m.timers[a.id] = now + a.every
	local at = now + a.warn * m.rule.warn
	local to: Vector3? = nil
	local way = Flight.look(p.state) * p.state.speed
	local there = p.state.position + way * (at - now) -- for whoever just flies on: turn, and it misses
	if a.kind == "aimed" then
		to = Ballistics.lead(sourceOf(n, at) :: Vector3, there, way, a.speed)
	elseif a.kind == "bite" then
		local mouth = sourceOf(n, at) :: Vector3
		local reach = there - mouth
		to = mouth + (if reach.Magnitude > a.range then reach.Unit * a.range else reach)
	elseif a.kind == "stomp" or a.kind == "sweep" then
		local boss = OpRules.boss(at)
		to = if boss then boss.Position else nil
	end
	table.insert(m.pending, { attack = a, n = n, at = at, to = to, front = 0, hit = {} })
	say("attack", {
		id = a.id,
		kind = a.kind,
		n = n,
		start = now,
		at = at,
		slot = p.n,
		pos = to,
		radius = a.radius,
		range = a.range,
		count = a.count,
		speed = a.speed,
		high = a.high,
		low = a.low,
	})
end

local function harm(m: Mission, p: any, a: Config.Attack, pos: Vector3)
	local least = p.stats.health * RULES.leastHealth[m.level]
	ctx.Planes.hurt(p.n, 0, math.min(a.damage * m.rule.damage, p.health - least), a.id, pos)
end

local function throw(m: Mission, a: Config.Attack, from: number, origin: Vector3, dir: Vector3)
	ctx.Weapons.throw(OpRules.weapon(a.id), from, origin, dir, a.damage * m.rule.damage, RULES.leastHealth[m.level])
end

local function release(m: Mission, w: Pending): boolean -- true: over
	local a, to = w.attack, w.to
	if a.kind == "stomp" then
		if not to then
			return true
		end
		local front = (now - w.at) * a.speed
		for _, p in ctx.Planes.list do
			if p.team == 1 and targetable(p) and not w.hit[p.n] then
				local d = p.state.position - to
				local flat = Vector3.new(d.X, 0, d.Z).Magnitude
				if flat <= front + p.stats.radius and flat >= w.front - p.stats.radius and d.Y < (a.high or 18) then
					w.hit[p.n] = true
					harm(m, p, a, p.state.position)
				end
			end
		end
		w.front = front
		return front >= a.range
	end
	if a.kind == "sweep" then -- the tail: everybody behind and beside him between `low` and `high`
		local boss = OpRules.boss(now)
		for _, p in if boss then ctx.Planes.list else {} do
			if p.team == 1 and targetable(p) then
				local d = (boss :: CFrame):PointToObjectSpace(p.state.position)
				if Vector3.new(d.X, 0, d.Z).Magnitude <= a.range and d.Z > -a.radius and d.Y >= (a.low or 0) and d.Y <= (a.high or 60) then
					harm(m, p, a, p.state.position)
				end
			end
		end
		return true
	end
	local source = sourceOf(w.n, now)
	if not source then
		return true
	elseif a.kind == "ring" then
		for i = 1, a.count do
			local angle = i / a.count * 2 * math.pi
			throw(m, a, w.n, source, Vector3.new(math.cos(angle), 0, math.sin(angle)))
		end
	elseif a.kind == "bite" and to then
		for _, p in ctx.Planes.list do
			if p.team == 1 and targetable(p) and (p.state.position - to).Magnitude <= a.radius + p.stats.radius then
				harm(m, p, a, to)
			end
		end
	elseif to and (to - source).Magnitude > 1 then
		for i = 1, a.count do -- side by side
			local off = CFrame.Angles(0, math.rad((i - (a.count + 1) / 2) * 9), 0)
			throw(m, a, w.n, source, off * (to - source).Unit)
		end
	end
	return true
end

local function attacks(m: Mission)
	local standing: { number } = {}
	for _, e in ctx.Targets.list do
		if e.alive and e.target.group == "op" then
			table.insert(standing, e.target.n)
		end
	end
	for _, n in standing do -- things that shoot by themselves take turns
		local info = OpRules.info(n) :: OpRules.Info
		local a = info.def.shoots
		if a and now >= (m.timers[a.id] or 0) then
			local all = {}
			for _, k in numbers(info.step, info.def.id) do
				if ctx.Targets.up(k) then
					table.insert(all, k)
				end
			end
			announce(m, a, all)
		end
	end
	local boss = m.def.steps[m.step].boss
	if boss and m.phase > 0 then
		local mouth = OpRules.Parts.Head and m.def.id == "bigbones"
		for _, a in boss.phases[m.phase].attacks do
			announce(m, a, if mouth then { 0 } else standing) -- a ship throws from what is being shot at
		end
	end
	for i = #m.pending, 1, -1 do
		local w = m.pending[i]
		if (w.n ~= 0 and not ctx.Targets.up(w.n)) or (now >= w.at and release(m, w)) then
			table.remove(m.pending, i)
		end
	end
end

-- Robots ----------------------------------------------------------------------------------------------------------------------

local function enemies(bait: boolean): number -- alive: the harmless ones, or the others
	local count = 0
	for _, p in ctx.Planes.list do
		count += if p.team == 2 and p.alive and (ctx.Bots.brains[p.n].role == "bait") == bait then 1 else 0
	end
	return count
end

-- Out of everybody's sight, not on top of anybody, not a minute away either
local function doorway(m: Mission): Vector3
	local places: { Vector3 } = table.clone(Layout.Op.enemies)
	if m.step == #m.def.steps then
		for _, at in Layout.Op.enemiesStock or {} do
			table.insert(places, at)
		end
	end
	local best, bestScore = places[1], -math.huge
	for _, at in places do
		local p, d = nearestPilot(at)
		local score = random:NextNumber() * 60 - math.abs(math.min(d, 1000) - 170)
		if p and (d < 90 or not Collide.blocked(at, p.state.position)) then
			score -= 300
		end
		if score > bestScore then
			best, bestScore = at, score
		end
	end
	return best
end

local function launchEnemy(m: Mission, wave: Config.Wave): boolean
	for _, s in ctx.Slots.list do
		if s.team == 2 and not s.player and not ctx.Planes.list[s.n].alive then
			local at = doorway(m)
			local q = nearestPilot(at)
			local way = (if q then q.state.position else Layout.Op.start[1]) - at
			local flat = Vector3.new(way.X, 0, way.Z)
			s.tier = MatchConfig.BotTiers[wave.tier[m.level]]
			ctx.Slots.set(s, "PlaneId", wave.plane)
			ctx.Slots.set(s, "Active", true)
			ctx.Planes.spawn(s.n, CFrame.lookAt(at, at + (if flat.Magnitude > 1 then flat else Vector3.zAxis)))
			ctx.Bots.brains[s.n].role = wave.role
			if m.twist == "ducks" and wave.role ~= "bait" then
				ctx.Weapons.give(s.n, "duck")
			end
			return true
		end
	end
	return false
end

local function waves(m: Mission)
	local tiny = m.twist == "tiny"
	local most = if tiny then math.min(m.rule.enemies * Config.TwistRules.tiny.planes, Config.TwistRules.tiny.most) else m.rule.enemies
	for i, wave in m.def.steps[m.step].waves do
		local from: number? = m.stepAt
		if wave.hold then
			from = m.hold
		elseif wave.phase then
			from = if m.phase == wave.phase then m.phaseAt else nil
		elseif m.hold then
			from = nil
		end
		if not from or m.seconds - from < wave.at or (m.first and Config.FirstFlight.noHunters and m.step == 1 and wave.role ~= "bait") then
			continue
		end
		if m.waves[i] == nil then
			local count = wave.count[m.level]
			if count > 0 and wave.role ~= "bait" then
				count = (count + Config.People.enemies[crew]) * (if tiny then Config.TwistRules.tiny.planes else 1)
			end
			m.waves[i] = count
		end
		local bait = wave.role == "bait"
		while m.waves[i] > 0 and enemies(bait) < (if bait then RULES.baits else most) and launchEnemy(m, wave) do
			m.waves[i] -= 1
		end
	end
end

local function wingman(m: Mission, n: number)
	local s = ctx.Slots.list[n]
	s.tier = MatchConfig.BotTiers[Config.Wingmen.tier[m.level]]
	ctx.Slots.set(s, "Active", true)
	if ctx.Bots.brains[n].role ~= "lead" then
		ctx.Bots.brains[n].role = "wing"
	end
end

-- Robots of the squad, and as much health for everybody's targets as this many people need. Slots calls it when seats change
function Ops.crew()
	local m = Ops.active
	if not m then
		return
	end
	local count = 0
	for _, s in ctx.Slots.list do
		if s.player then
			count += 1
			ctx.Slots.set(s, "Active", true)
			ctx.Slots.set(s, "Spare", spare[s.player.UserId])
		else
			ctx.Slots.set(s, "Spare", nil)
			ctx.Slots.set(s, "Out", nil)
			if squadSeat(s) then
				wingman(m, s.n)
				local p = ctx.Planes.list[s.n]
				if not p.alive and not p.respawnAt and ctx.Match.phase == "Playing" then -- its person left before taking off, or was out
					p.respawnAt = now + m.rule.time
				end
			elseif not ctx.Planes.list[s.n].alive then
				ctx.Slots.set(s, "Active", false)
			end
		end
	end
	count = math.clamp(count, 1, #Config.People.health)
	if count ~= crew then
		local ratio = Config.People.health[count] / Config.People.health[crew]
		crew = count
		m.budget *= ratio
		for _, e in ctx.Targets.list do
			if e.target.group == "op" then
				e.full *= ratio
				e.health *= ratio
			end
		end
	end
end

-- Taking off ---------------------------------------------------------------------------------------------------------------------

function Ops.launch(_n: number): CFrame
	local m, late = Ops.active, Layout.Op.late
	shelfTurn += 1
	local cfs: { CFrame } = {}
	if m and m.step == #m.def.steps and late then -- closer to the last fight
		local to: Vector3 = Layout.Op.shutter[1]
		for i = -1, 1 do
			local at: Vector3 = late[1] + Vector3.new(i * 14, 0, 0)
			table.insert(cfs, CFrame.lookAt(at, Vector3.new(to.X, at.Y, to.Z)))
		end
	else
		for _, shelf in Layout.Shelves do
			if (shelf.cf.Position - Layout.Op.start[1]).Magnitude <= 60 then
				table.insert(cfs, shelf.cf)
			end
		end
	end
	for i = 0, #cfs - 1 do -- the first that nobody is just leaving
		local cf = cfs[(shelfTurn + i) % #cfs + 1]
		local free = true
		for _, p in ctx.Planes.list do
			free = free and not (p.alive and (p.state.position - cf.Position).Magnitude < 12)
		end
		if free then
			return cf
		end
	end
	return cfs[1]
end

-- It went down: when does it fly again? nil = never
function Ops.respawn(n: number): number?
	local m, s = Ops.active, ctx.Slots.list[n]
	if not m or m.state == "over" or s.team == 2 then
		return nil
	end
	if s.player then
		local left = spare[s.player.UserId]
		if left and left <= 0 then
			ctx.Slots.set(s, "Out", true)
			spare[s.player.UserId] = -1 -- coming back through the door changes nothing
			return nil
		elseif left then
			spare[s.player.UserId] = left - 1
			ctx.Slots.set(s, "Spare", left - 1)
		end
	end
	return now + m.rule.time
end

function Ops.twist(): string? -- of this mission
	local m = Ops.active
	return if m then m.twist else nil
end

local function takeOff(n: number)
	ctx.Slots.set(ctx.Slots.list[n], "Out", nil)
	ctx.Planes.list[n].activeAt = now -- what they watched before is no idling
	ctx.Planes.spawn(n)
	if Ops.twist() == "ducks" and not ctx.Slots.player(n) then
		ctx.Weapons.give(n, "duck")
	end
end

function Ops.at(player: Player): string? -- the map their client has complete, "film" for a cutscene or the card, nil = still loading
	return here[player]
end

function Ops.watching(n: number): boolean -- a film, or their client has not all of the map yet
	local player = ctx.Slots.player(n)
	return player ~= nil and here[player] ~= Layout.map
end

function Ops.seated(n: number)
	local m, player = Ops.active, ctx.Slots.player(n)
	if not m or not player then
		return
	end
	if m.rule.spare and spare[player.UserId] == nil then
		spare[player.UserId] = m.rule.spare
	end
	Ops.crew()
	if m.state == "over" then -- sat down during the results: wants to fly with them
		pressed[player] = true
		wishes[player] = wishes[player] or { id = nil, level = 1, at = now }
	end
	ctx.Slots.set(ctx.Slots.list[n], "Score", scoreOf(n))
	ctx.Weapons.lost(n)
	ctx.Planes.away(n)
	if m.state == "fly" or m.state == "payoff" or m.state == "finisher" then
		if (spare[player.UserId] or 0) < 0 then
			ctx.Slots.set(ctx.Slots.list[n], "Out", true)
		else
			settle[n] = now + SETTLE
			waiting[n] = now + (if here[player] == "film" then FILM else PATIENCE) -- until their client has the map
		end
	end
end

-- Match tells: this plane went down
function Ops.down(n: number, by: number, assists: { number }, pos: Vector3)
	local m = Ops.active
	if not m then
		return
	end
	local victim = ctx.Slots.list[n]
	ctx.Slots.add(victim, "Deaths", 1)
	if by ~= 0 then
		ctx.Slots.add(ctx.Slots.list[by], "Kills", 1)
		Ops.count(by, "down")
		ctx.Goals.count(by, "down")
		ctx.Moments.down(by, n, 0)
		local hold = m.def.steps[m.step].hold
		if hold and m.hold and victim.team == 2 then
			m.quicker += hold.quicker
		end
		local carrier = Ops.carrier()
		if victim.team == 2 and carrier ~= 0 and carrier ~= by then
			if ctx.Bots.brains[n].target == carrier or (ctx.Planes.list[carrier].state.position - pos).Magnitude < 90 then
				Ops.count(by, "escort")
			end
		end
	end
	for _, who in assists do
		ctx.Slots.add(ctx.Slots.list[who], "Assists", 1)
		Ops.count(who, "assist")
		ctx.Goals.count(who, "assist")
	end
	for i, item in m.items do
		if item.carrier == n then
			drop(m, i, pos)
		end
	end
	if victim.player then
		m.lost = true
		if victim.attrs.Deaths >= Config.Events.downed.need then
			Ops.event("downed")
		end
	end
end

function Ops.crashed(n: number)
	if ctx.Slots.player(n) then
		crashes[n] = (crashes[n] or 0) + 1
		if crashes[n] >= Config.Events.crashes.need then
			Ops.event("crashes")
		end
	end
end

function Ops.shot(n: number)
	local m = Ops.active
	if m and ctx.Slots.player(n) then
		lastShot = m.seconds
	end
end

-- Steps ---------------------------------------------------------------------------------------------------------------------------

local function state(m: Mission, name: string)
	m.state, m.since = name, now
	set("State", if name == "loading" then "brief" else name)
end

function Ops.calm(): boolean -- nobody shoots, nobody is hurt
	local m = Ops.active
	return m == nil or m.state ~= "fly"
end

local function deadline(m: Mission, pause: number)
	local at = now + pause + math.max(0, m.limit - m.seconds)
	ctx.Match.setEnd(at)
	set("EndsAt", at)
end

-- What is solid until a step is over; the models are named in docs/OPS.md 6
local PASSABLE: { [string]: { string } } = {
	shutter = { "Shutter", "ShutterLock" },
	ballpit = { "FortShell", "PitNet" },
	gooddog = { "TailPillar" },
}
local function passed(step: Config.Step)
	for _, name in PASSABLE[step.payoff] or {} do
		open(name)
	end
	if step.payoff == "shutter" then
		ctx.Bots.gates(true)
	end
end

local function begin(m: Mission, k: number)
	local step, carry = m.def.steps[k], m.def.steps[k].carry
	m.step, m.stepAt, m.have, m.phase, m.hold = k, m.seconds, 0, 0, nil
	always(m)
	table.clear(m.waves)
	table.clear(m.fallen)
	table.clear(m.items)
	m.hitAt, m.mercy = now, 1
	table.clear(m.worked)
	OpRules.grow(m.level, 1)
	set("Mercy", nil)
	progress(m)
	set("Step", k)
	set("Need", step.count)
	set("Phase", 0)
	set("Share", 1)
	set("ShareKind", if step.boss then "boss" else "")
	set("Boss", if step.boss then step.boss.name else "")
	set("Crumbs", ((if k == #m.def.steps then Layout.Op.crumbsFort else nil) or Layout.Op.crumbs)[1])
	set("Item", if carry then carry.id else "")
	set("Items", if carry then step.count else 0)
	if carry then
		for i = 1, step.count do
			m.items[i] = { state = "hidden", carrier = 0, life = 0, at = nil, home = Layout.Op[carry.from][i], droppedAt = 0 }
		end
	else
		for _, n in numbers(k, nil) do -- popped early
			m.have += if broken[n] then 1 else 0
		end
	end
	for i = 1, 3 do
		showItem(m, i)
	end
	set("Have", m.have)
	state(m, "fly")
	deadline(m, 0)
	openTargets(m, k)
	for i, other in m.def.steps do
		if step.early == other.id then
			openTargets(m, i)
		end
	end
	for _, target in OpRules.targets() do -- nothing shoots the moment it is seen
		local shoots = (OpRules.info(target.n) :: OpRules.Info).def.shoots
		if shoots then
			m.timers[shoots.id] = math.max(m.timers[shoots.id] or 0, now + 3)
		end
	end
	say("step", { step = k, id = step.id, verb = step.verb, text = step.text })
	ctx.Analytics.opStep(m.id, m.level, k)
	if carry and #step.targets == 0 then
		for i, item in m.items do
			comesOut(m, i, item.home)
		end
	end
	if step.boss then
		if moves() then
			OpRules.move = { d = 0, v = STILL, at = now, turn = false }
		end
		phase(m, 1)
	else
		sentence(m, step.text)
		if not (m.first and k == 1) then -- there he says it on television
			speak(m, step.line)
		end
	end
end

local function rest(m: Mission) -- the fight is over: what is in the air belongs to it
	table.clear(m.pending)
	always(m)
	m.help = 0
	set("Help", 0)
	ctx.Weapons.hush()
	if moves() and m.phase > 0 then
		walk(facing() * STILL, false)
	end
end

local function payoff(m: Mission, by: number?)
	local step = m.def.steps[m.step]
	m.shares[m.step] = 1
	state(m, "payoff")
	deadline(m, step.payoffTime)
	rest(m)
	set("At", nil)
	if step.boss then
		set("Share", 0)
	end
	say("stepDone", { step = m.step, id = step.id, payoff = step.payoff, time = step.payoffTime, slot = by })
	speak(m, step.done)
	passed(step)
end

local function stepOver(m: Mission)
	local step = m.def.steps[m.step]
	local ring = Layout.Op.chain
	if step.payoff == "drain" and ring then -- waits for somebody to pull the plug
		state(m, "finisher")
		deadline(m, RULES.finisher + step.payoffTime)
		rest(m)
		set("At", ring[1])
		set("Share", 0)
		say("finisher", { payoff = step.payoff, at = ring[1], seconds = RULES.finisher })
		return
	end
	payoff(m)
end

local function fallen(m: Mission)
	if #m.fallen == 0 then
		return
	end
	local step = m.def.steps[m.step]
	for _, n in m.fallen do
		local info = OpRules.info(n) :: OpRules.Info
		broken[n] = true
		openModel(n)
		if info.def.drops == "batteries" then
			ctx.Batteries.drop(3, placeOf(n))
		elseif info.def.drops and info.step == m.step and m.items[info.index] then
			comesOut(m, info.index, m.items[info.index].home)
		end
		if info.step == m.step and not step.carry then
			m.have += 1
			set("Have", math.min(m.have, step.count))
		end
	end
	table.clear(m.fallen)
	openTargets(m, m.step)
	local boss = step.boss
	if boss and boss.phases[m.phase + 1] and allDown(m.step, boss.phases[m.phase].targets) then
		phase(m, m.phase + 1)
	end
end

local function guarding(m: Mission, rule: Config.Hold): boolean -- true: done
	if not m.hold then
		m.hold, m.quicker = m.seconds, 0
		set("ShareKind", "hold")
		set("Boss", rule.name)
		set("Share", 0)
		sentence(m, rule.text)
		speak(m, rule.line)
		say("hold", { text = rule.text, name = rule.name, seconds = rule.time, at = Layout.Op[rule.at][1] })
	end
	local share = (m.seconds - (m.hold :: number) + m.quicker) / rule.time
	set("Share", math.clamp(math.floor(share * 50) / 50, 0, 1))
	progress(m)
	return share >= 1
end

local function complete(m: Mission): boolean
	local step = m.def.steps[m.step]
	if step.hold and (m.hold or m.have >= step.count) then
		return guarding(m, step.hold)
	end
	return if step.carry then m.have >= step.count else allDown(m.step, nil)
end

function Ops.closeness(): number
	local m = Ops.active
	if not m then
		return 0
	end
	local sum = 0
	for i, weight in Config.Closeness do
		local share = m.shares[i] or 0
		if i == m.step and share == 0 then
			local step = m.def.steps[i]
			share = if step.carry then m.have / step.count else 1 - shareLeft(m)
		end
		sum += weight * share
	end
	return math.clamp(sum, 0, 1)
end

-- Arrow, help, first flight, golden toy ----------------------------------------------------------------------------------------

local function arrow(m: Mission)
	local lead = Ops.leader(1)
	local eye: Vector3 = if lead then lead.state.position else Layout.Op.start[1]
	local at: Vector3?, bestD = nil :: Vector3?, math.huge
	local function near(place: Vector3)
		local d = (place - eye).Magnitude
		if d < bestD then
			at, bestD = place, d
		end
	end
	local held = false
	for _, item in m.items do
		held = held or item.carrier ~= 0
		if item.at then
			near(item.at)
		end
	end
	for _, n in numbers(m.step, nil) do
		if ctx.Targets.up(n) then
			near(placeOf(n))
		end
	end
	local rule = m.def.steps[m.step].carry
	local hold = m.def.steps[m.step].hold
	if hold and m.hold then
		at = Layout.Op[hold.at][1]
	elseif rule and held and (not rule.many or at == nil) then
		at = Layout.Op[rule.to][1]
	end
	set("At", if at then Vector3.new(math.round(at.X), math.round(at.Y), math.round(at.Z)) else nil)
end

local function assist(m: Mission)
	local idle = m.seconds - m.progressAt
	if m.help == 0 and idle >= HELP.arrow then
		m.help = 1
		set("Help", 1)
		local best, bestD = nil :: any, math.huge
		for _, b in ctx.Bots.brains do
			local p = ctx.Planes.list[b.n]
			if b.role == "wing" and p.alive and not ctx.Slots.player(b.n) then
				local _, d = nearestPilot(p.state.position)
				if d < bestD then
					best, bestD = b, d
				end
			end
		end
		if best then
			best.role = "lead"
		end
		say("help", { text = HELP.text, level = 1 })
	elseif idle >= HELP.weaken and m.seconds >= m.helpAt then
		local before = m.help
		m.help = 2
		m.helpAt = m.seconds + HELP.again
		set("Help", 2)
		local lead = Ops.leader(1)
		local n = if lead then nearestTarget(lead.state.position) else nil
		if n then
			ctx.Targets.wear(n, 0, ctx.Targets.byNumber[n].health * (1 - HELP.by))
		end
		if before < 2 then -- said once, though it goes on
			say("help", { text = HELP.text, level = 2, n = n })
		end
	end
	if m.seconds - lastShot >= Config.Events.idle.need then
		Ops.event("idle")
	end
end

local function beat(m: Mission, p: any, b: { at: number, id: string, text: string })
	local id, late = b.id, m.seconds >= b.at + 8
	local pos: Vector3? = nil
	if id == "tower" then
		pos = Layout.Op.tower[1]
		if not late and not (p.alive and Ballistics.sweep(pos :: Vector3, pos :: Vector3, p.prev, p.state.position, 16)) then
			return
		end
	elseif id == "tv" then
		pos = Layout.Op.tv[1]
		speak(m, m.def.steps[1].line)
	elseif string.sub(id, 1, 5) == "light" then
		local n = numbers(1, "light")[tonumber(string.sub(id, 6)) :: number]
		if not broken[n] and not late then
			return
		elseif id == "light1" and not broken[n] then -- one more pellet and it falls
			ctx.Targets.wear(n, 0, math.huge)
		end
		pos = placeOf(n)
	elseif id == "power" then
		if ctx.Batteries.power(p.n) < 2 then
			ctx.Batteries.give(p.n, 10)
		end
	elseif id == "missile" then
		if not p.alive then
			return
		end
		ctx.Weapons.load(p.n)
	elseif id == "key" then
		if m.step < 2 then
			return
		end
		pos = Layout.Op.key[1]
	end
	m.beats[id] = true
	say("beat", { id = id, text = b.text, pos = pos })
end

local LATER: { [string]: boolean } = { power = true, missile = true, key = true }
local function beats(m: Mission)
	local p = Ops.pilots()[1]
	for _, b in if p then Config.FirstFlight.beats else {} do
		if m.beats[b.id] then
			continue
		elseif m.step > 1 and not LATER[b.id] then -- quicker than the script: nothing to teach any more
			m.beats[b.id] = true
		elseif m.seconds >= b.at or (b.id == "key" and m.step == 2) then
			beat(m, p, b)
		end
	end
end

function Ops.missiles(): boolean -- none before their moment on the first flight
	local m = Ops.active
	return not (m and m.first and m.step == 1 and m.seconds < FIRST_MISSILE)
end

local GOLDEN = { "Golden", "Golden2", "Golden3" }
local function golden(m: Mission)
	for i in GOLDEN do
		local at = m.golden[i]
		for _, p in if at then Ops.pilots() else {} do
			if not p.alive or not Ballistics.sweep(at :: Vector3, at :: Vector3, p.prev, p.state.position, Config.Golden.radius + p.stats.radius) then
				continue
			end
			m.golden[i], m.goldenFound = nil, true
			set(GOLDEN[i], nil)
			Ops.count(p.n, "golden")
			for _, q in Ops.pilots() do -- one finds it, all have it; paid at the end (finishOp), or restarting would pay best
				(statsOf(q.n) :: Stats).toy += 1
			end
			say("golden", { slot = p.n, pos = at })
			Ops.event("golden")
			break
		end
	end
end

-- The end --------------------------------------------------------------------------------------------------------------------------

local function titles(ranked: { any }): { [string]: string }
	local named: { [string]: string }, used: { [string]: boolean } = {}, {}
	for _, s in ranked do
		local mine = statsOf(s.n) :: Stats
		for i, title in Config.Titles do
			local last = i == #Config.Titles
			local best = -math.huge
			for _, other in if last then {} else ranked do
				best = math.max(best, (statsOf(other.n) :: Stats)[title.stat])
			end
			if last or (not used[title.id] and mine[title.stat] >= title.least and mine[title.stat] == best) then
				used[title.id] = true
				named[tostring(s.n)] = title.text
				break
			end
		end
	end
	return named
end

local function rowOf(s: any): any
	local a, mine = s.attrs, statsOf(s.n) or { smash = 0, brought = 0, escort = 0, golden = 0, damage = 0 }
	return {
		slot = s.n,
		name = a.Name,
		userId = a.UserId,
		bot = s.player == nil,
		team = s.team,
		plane = a.PlaneId,
		kills = a.Kills,
		deaths = a.Deaths,
		assists = a.Assists,
		toys = 0,
		smashed = mine.smash,
		base = 0,
		power = a.Power,
		jobs = 0,
		score = if s.player then a.Score else 0,
		parts = 0,
		damage = math.round(s.tally.damage),
		streak = 0,
		brought = mine.brought,
		escort = mine.escort,
		golden = mine.golden,
		targets = math.round(mine.damage * 10),
	}
end

-- Somebody who came late: enough of the time, or enough of the work
local function earned(m: Mission, n: number, best: number): boolean
	local L, mine = Config.Late, statsOf(n) :: Stats
	return mine.time >= m.seconds - L.grace or mine.time >= math.min(L.time, m.seconds * L.part) or scoreOf(n) >= best * L.work
end

local function finish(m: Mission, success: boolean, reason: string)
	local closeness = if success then 1 else math.floor(Ops.closeness() * 1000) / 1000
	local bossLeft = if m.phase > 0 and not success then math.ceil(shareLeft(m) * 100) / 100 else nil
	if bossLeft then
		set("Share", bossLeft)
	end
	rest(m)
	state(m, "over")
	set("At", nil)
	table.clear(waiting)
	local seconds = math.floor(m.seconds * 10) / 10
	local third = if m.level == 1 then m.goldenFound else not m.lost
	local got: { [string]: boolean } =
		{ done = success, quick = success and not m.overtime and seconds <= m.def.quick[m.level], third = success and third }
	local stars = 0
	for _, yes in got do
		stars += if yes then 1 else 0
	end
	local ranked, rows = {}, {}
	for _, s in ctx.Slots.list do
		if s.player then
			table.insert(ranked, s)
		end
	end
	table.sort(ranked, function(x: any, y: any)
		local a, b = scoreOf(x.n), scoreOf(y.n)
		return if a ~= b then a > b else x.n < y.n
	end)
	for _, s in ranked do
		table.insert(rows, rowOf(s))
	end
	for _, s in ctx.Slots.list do
		if not s.player and squadSeat(s) then
			table.insert(rows, rowOf(s))
		end
	end
	local mvp = if ranked[1] then ranked[1].n else 0
	local named, moment = titles(ranked), ctx.Moments.best
	local words = if success then m.def.win else m.def.fail
	speak(m, words[random:NextInteger(1, #words)])
	table.clear(flew)
	for _, s in ranked do
		flew[(s.player :: Player).UserId] = true
	end
	ctx.Match.over()
	local top = if ranked[1] then scoreOf(ranked[1].n) else 0
	for _, s in ranked do
		local player, mine = s.player :: Player, statsOf(s.n) :: Stats
		local worked = mine.acts >= Config.Pay.active
		local whole = earned(m, s.n, top)
		local story = success and worked and not whole -- not paid, but the next mission opens
		local theirs = if story then 1 else stars
		local ok, answer = pcall(ctx.Profile.finishOp, player, {
			id = m.id,
			level = m.level,
			success = success,
			stars = theirs,
			seconds = seconds,
			airtime = mine.time,
			step = m.step,
			closeness = closeness,
			mvp = mvp == s.n,
			score = scoreOf(s.n),
			planeId = s.attrs.PlaneId,
			eligible = worked and whole,
			story = story,
			golden = mine.toy > 0,
			toys = mine.toy,
			gold = mine.toy * (if m.twist == "gold" then Config.TwistRules.gold.coins else Config.Golden.coins),
		})
		if not ok then
			ctx.Match.fault("finishOp: " .. tostring(answer))
			answer = {}
		end
		local data = {
			id = m.id,
			level = m.level,
			twist = m.twist,
			success = success,
			reason = reason,
			seconds = seconds,
			stars = theirs,
			got = if story then { done = true, quick = false, third = false } else got,
			wasStars = answer.wasStars or 0,
			best = answer.best or 0,
			newBest = answer.newBest == true,
			newStars = answer.newStars or 0,
			rows = rows,
			mvp = mvp,
			titles = named,
			moment = moment,
			closeness = closeness,
			bossLeft = bossLeft,
			step = m.step,
			rewards = answer.rewards,
			unlocks = answer.unlocks or {},
			nextId = answer.nextId or m.id,
			nextLevel = answer.nextLevel or 1,
		}
		Ops.result = data
		Broadcast.to(player, "OpResults", data)
	end
end

-- Starting and stopping --------------------------------------------------------------------------------------------------------------

function Ops.quit() -- without a result
	if Ops.active then
		closeAll()
	end
	Ops.active, nextOp = nil, nil
	OpRules.read(nil)
	for _, s in ctx.Slots.list do
		ctx.Slots.set(s, "Active", true)
		ctx.Slots.set(s, "Out", nil)
		ctx.Slots.set(s, "Spare", nil)
	end
	for _, key in { "Id", "At", "Golden", "Golden2", "Golden3", "Twist", "Mercy", "Crumbs", "Move", "Lives", "Open", "OpenAt", "Place1", "Place2", "Place3", "Carrier1", "Carrier2", "Carrier3" } do
		set(key, nil)
	end
	set("ShareKind", "")
	set("State", "over")
end

-- Only on what the starter has won before, so the first time is always the plain one. A shuffled bag each: all of them before one comes again
local function twistFor(by: Player, id: string, level: number): string?
	local data = if ctx.Profile.status(by) == "ready" then ctx.Profile.get(by) else nil
	local op = if data then data.ops[id] else nil
	if not op or (op.stars[level] or 0) < 1 then
		return nil
	end
	local bag = bags[by]
	if not bag or #bag.left == 0 then
		local left: { string } = {}
		for _, twist in Config.Twists do
			table.insert(left, twist.id)
		end
		random:Shuffle(left)
		if bag and left[#left] == bag.last then
			left[1], left[#left] = left[#left], left[1]
		end
		bag = { left = left, last = "" }
		bags[by] = bag
	end
	bag.last = table.remove(bag.left) :: string
	return bag.last
end

-- A new mission for these people (Match.startOp has cleared the air). The map comes one step later, so that everybody hears about it first
function Ops.start(id: string, level: number, by: Player?, squad: { Player })
	local def = Config.Operations[id]
	assert(def, "no operation called " .. tostring(id))
	now = workspace:GetServerTimeNow()
	Ops.quit()
	local fails, reached, first = 0, 0, false
	if by then
		fails, reached = ctx.Profile.opHelp(by, id, level)
		local data = ctx.Profile.get(by)
		local F = Config.FirstFlight
		local flown = if data and data.stats then (data.stats.op or 0) + (data.stats.match or 0) else 1
		local known = ctx.Profile.status(by) == "ready" -- without their save nobody knows if it is the first
		first = known and #squad == 1 and id == F.op and level == F.level and flown == 0 and fails == 0
	end
	local twist = if by then twistFor(by, id, level) else nil
	local step = if level == 1 and fails >= HELP.retryStep then math.clamp(reached, 1, #def.steps) else 1
	local m: Mission = {
		def = def,
		id = id,
		level = level,
		rule = Config.Levels[level],
		state = "loading",
		since = now,
		first = first,
		step = step,
		stepAt = 0,
		seconds = 0,
		limit = def.time[level] + (if level == 1 and fails >= 1 then HELP.retryTime else 0),
		overtime = false,
		have = 0,
		progressAt = 0,
		help = 0,
		helpAt = 0,
		phase = 0,
		phaseAt = 0,
		open = nil,
		turnAt = 0,
		shutAt = 0,
		waits = false,
		hitAt = now,
		mercy = 1,
		worked = {},
		pieces = {},
		budget = 0,
		hold = nil,
		quicker = 0,
		items = {},
		shares = {},
		waves = {},
		fallen = {},
		line = nil,
		lineAt = -math.huge,
		said = {},
		textAt = now,
		text = "",
		twist = twist,
		golden = {},
		goldenFound = false,
		lost = false,
		beats = {},
		bossHits = {},
		tripleAt = 0,
		pending = {},
		timers = {},
		chase = 0,
		chaseFrom = 0,
		rest = {},
		steerAt = 0,
		low = false,
		ice = 0,
		iceAt = -math.huge,
	}
	for i = 1, step - 1 do
		m.shares[i] = 1
	end
	Ops.active = m
	MeshKit.prefer(MeshOrder.Bosses[def.map] or {}, 0)
	MeshKit.prefer(MeshOrder.map(def.map), -1) -- a young server may still be fetching: this map is next
	for _, list in { stats, spare, crashes, spree, waiting, broken, pressed, wishes, flew } :: { any } do
		table.clear(list)
	end
	lastShot = 0
	crew = math.clamp(#squad, 1, #Config.People.health)
	set("Twist", twist) -- before anybody hears of the mission
	set("Id", id)
	set("Level", level)
	set("Step", step)
	set("Steps", #def.steps)
	set("Text", def.steps[step].text)
	set("Have", 0)
	set("Need", def.steps[step].count)
	set("Phase", 0)
	set("First", first)
	set("ShareKind", "")
	state(m, "loading")
	ctx.Slots.squad(squad)
	for _, s in ctx.Slots.list do
		if s.player then
			Ops.seated(s.n)
		elseif s.team == 1 then
			local planes = Config.Wingmen.plane
			ctx.Slots.set(s, "PlaneId", planes[(s.n // 2) % #planes + 1])
		end
	end
	Ops.crew()
	say("brief", { id = id, level = level, twist = twist })
end

local function ready(m: Mission): boolean
	local waited, all, someone, film = now - m.since, true, false, false
	for _, s in ctx.Slots.list do
		if s.player then
			local at = here[s.player]
			all = all and at == Layout.map
			someone = someone or at == Layout.map
			film = film or at == "film"
		end
	end
	return (all and (m.first or waited >= BRIEF)) or waited >= (if someone then STALL elseif film then FILM else PATIENCE)
end

local function publish(m: Mission)
	arrow(m)
	if m.def.steps[m.step].boss then
		set("Share", math.ceil(shareLeft(m) * 100) / 100)
	end
	local sum: number? = nil
	for _, s in ctx.Slots.list do
		local left = if s.player then spare[s.player.UserId] else nil
		sum = if left then (sum or 0) + math.max(0, left) else sum
	end
	set("Lives", sum)
end

local function go(m: Mission)
	closeAll()
	ctx.Match.fly() -- the field is clear, "Playing" begins
	for i = 1, m.step - 1 do -- what lies behind a squad that starts further on
		for _, n in numbers(i, nil) do
			broken[n] = true
			openModel(n)
		end
		passed(m.def.steps[i])
	end
	local places: { Vector3 } = Layout.Op.golden or {}
	local toys = if m.twist == "gold" then math.min(Config.TwistRules.gold.toys, #places) else 1
	if #places > 1 then -- never the same twice running
		local turn = ((goldenTurn[m.id] or random:NextInteger(0, #places - 1)) + random:NextInteger(1, #places - 1)) % #places
		goldenTurn[m.id] = turn
		for i = 1, toys do
			m.golden[i] = places[(turn + (i - 1) * math.max(1, #places // toys)) % #places + 1]
		end
	end
	for i, key in GOLDEN do
		set(key, m.golden[i])
	end
	set("Help", 0)
	ctx.Analytics.opStart(m.id, m.level, #Ops.pilots())
	begin(m, m.step)
	Ops.crew()
	if m.first then
		local n = numbers(1, "light")[1]
		ctx.Targets.wear(n, 0, ctx.Targets.byNumber[n].health - Config.FirstFlight.light1Health)
	end
	for _, s in ctx.Slots.list do
		if s.player and here[s.player] ~= Layout.map then
			waiting[s.n] = now + (if here[s.player] == "film" then FILM else PATIENCE - STALL)
		elseif s.player or squadSeat(s) then
			takeOff(s.n)
		end
	end
	publish(m)
end

local function overtime(m: Mission)
	m.overtime = true
	m.limit += Config.Overtime.seconds
	deadline(m, 0)
	say("overtime", { text = Config.Overtime.text, seconds = Config.Overtime.seconds })
	Ops.event("overtime")
	for i = 1, Config.Overtime.wingmen do
		local n = (Config.Wingmen.squad + i) * 2 - 1
		ctx.Slots.set(ctx.Slots.list[n], "PlaneId", Config.Wingmen.plane[1])
		wingman(m, n)
		takeOff(n)
		ctx.Bots.brains[n].role = "wing"
	end
end

-- Easy: the one who cannot hit it gets a wider ring, without a word (Config.Mercy)
local function pity(m: Mission)
	local rule, there = Config.Mercy, false
	for _, n in if m.level == rule.level then numbers(m.step, nil) else {} do
		there = there or ctx.Targets.up(n)
	end
	if not there then
		m.hitAt = now
	end
	mercy(m, if now - m.hitAt >= rule.after then rule.grow else 1)
end

local function fly(m: Mission, dt: number)
	m.seconds += dt
	for _, s in ctx.Slots.list do
		if s.player then
			(statsOf(s.n) :: Stats).time += dt
		end
	end
	golden(m)
	carrying(m)
	fallen(m)
	if complete(m) then
		stepOver(m)
		return
	end
	local boss = m.def.steps[m.step].boss
	if boss and m.phase > 0 then
		thaw(m)
		steer(m, boss)
		if m.open ~= nil and now >= m.turnAt then
			if m.open and m.budget <= 0 then
				chunk(m)
			end
			swing(m, not m.open)
		end
		triple(m)
		if not m.low and shareLeft(m) <= RULES.lowAt then
			m.low = true
			speak(m, boss.low)
		end
	end
	attacks(m)
	waves(m)
	if m.first then
		beats(m)
	end
	local someone, left = false, false
	for _, p in Ops.pilots() do
		someone = true
		left = left or p.alive or p.respawnAt ~= nil or waiting[p.n] ~= nil
	end
	if someone and not left then
		finish(m, false, "planes")
	elseif m.seconds >= m.limit then
		if m.level == 1 and not m.overtime then
			overtime(m)
		else
			finish(m, false, "time")
		end
	end
end

-- Results, and nobody has said what comes. When all who flew have left, or do nothing for long, whoever came after them flies
local function adopt(m: Mission)
	local crewed, new = false, nil :: Player?
	for _, s in ctx.Slots.list do
		local player = s.player
		if player and flew[player.UserId] then
			crewed = true
		elseif player and pressed[player] and (not new or ((wishes[player] :: any).id and not (wishes[new] :: any).id)) then
			new = player
		end
	end
	if not new then
		return
	end
	local wish = wishes[new]
	if not wish or (crewed and now - wish.at < IDLE_CREW) then
		return
	end
	local id, level = m.id, m.level
	if wish.id then
		id, level = wish.id, wish.level
	elseif crewed or not ctx.Profile.opOpen(new, id, level) then
		id, level = Economy.nextOp(ctx.Profile.get(new).ops)
	end
	nextOp = { id = id, level = level, at = now + (if crewed then OTHERS else 0), by = new }
	ctx.Match.setEnd((nextOp :: any).at)
	ctx.Match.recount()
end

function Ops.step(dt: number, time: number)
	now = time
	local m = Ops.active
	if not m then
		return
	end
	if m.state == "loading" then
		local waited = now - m.since
		if waited > 0.1 and (waited > MeshOrder.Mission or not Sculpt.waiting(m.def.map)) then
			HouseBuilder.use(m.def.map)
			now = workspace:GetServerTimeNow()
			state(m, "brief")
		end
		return
	elseif m.state == "brief" then
		if ready(m) then
			go(m)
		end
		return
	end
	for n, by in waiting do
		local player = ctx.Slots.player(n)
		if not player then
			waiting[n] = nil
		elseif (here[player] == Layout.map and now >= (settle[n] or 0)) or now >= by then
			settle[n] = nil
			waiting[n] = nil
			takeOff(n)
		end
	end
	if m.state == "fly" then
		fly(m, dt)
		if now >= lookAt and m.state == "fly" then
			lookAt = now + EVERY
			publish(m)
			assist(m)
			pity(m)
		end
	elseif m.state == "finisher" then
		local ring: Vector3 = Layout.Op.chain[1]
		local through: number? = nil
		for _, p in Ops.pilots() do
			if p.alive and Ballistics.sweep(ring, ring, p.prev, p.state.position, 14) then
				through = p.n
			end
		end
		if through or now - m.since >= RULES.finisher then
			payoff(m, through)
		end
	elseif m.state == "payoff" and now - m.since >= m.def.steps[m.step].payoffTime then
		if m.step < #m.def.steps then
			begin(m, m.step + 1)
		else
			finish(m, true, "win")
		end
	end
	lines(m)
	if m.state == "over" and not nextOp then
		adopt(m)
	end
	local n = nextOp
	if n and now >= n.at then
		Ops.launchNext()
	end
end

-- Again ------------------------------------------------------------------------------------------------------------------------------

function Ops.launchNext()
	local n = nextOp
	if not n then
		return
	end
	local squad: { Player } = {}
	for _, s in ctx.Slots.list do -- those who pressed; the others keep their page and can join later
		if s.player and pressed[s.player] then
			table.insert(squad, s.player)
		end
	end
	for player in pressed do
		if player.Parent and #squad < Config.Wingmen.squad and not table.find(squad, player) then
			table.insert(squad, player)
		end
	end
	ctx.Match.startOp(n.id, n.level, n.by, squad)
end

function Ops.recount(): (number, number) -- people in the squad, and how many of them want to fly on
	local need, count = 0, 0
	for _, s in ctx.Slots.list do
		if s.player then
			need += 1
			count += if pressed[s.player] then 1 else 0
		end
	end
	local n = nextOp
	if n and count >= need then
		n.at = math.min(n.at, now)
	end
	return need, count
end

-- During the results: the first press of those who flew says what comes. It goes when all have pressed, or a little later without
-- the rest. Somebody new flies along; see `adopt`
function Ops.press(player: Player, id: string, level: number)
	pressed[player] = true
	wishes[player] = { id = id, level = level, at = now }
	if not nextOp and flew[player.UserId] and ctx.Slots.of(player) then
		nextOp = { id = id, level = level, at = now + OTHERS, by = player }
		ctx.Match.setEnd(now + OTHERS)
	end
end

function Ops.left(player: Player)
	pressed[player], wishes[player] = nil, nil
	local seat, m = ctx.Slots.of(player), Ops.active
	local left = spare[player.UserId]
	if seat and m and left and left >= 0 and (m.state == "fly" or m.state == "payoff" or m.state == "finisher") then
		local p = ctx.Planes.list[seat]
		if p.alive and p.health < p.stats.health then -- a damaged plane is left behind: coming back costs the next one
			spare[player.UserId] = left - 1
		end
	end
	local n = nextOp
	if n and n.by == player then
		local other = next(pressed)
		nextOp = if other then { id = n.id, level = n.level, at = n.at, by = other } else nil
	end
end

local CALLS = { help = true, follow = true, nice = true, thanks = true }

function Ops.init(context: { [string]: any })
	ctx = context
	folder = Instance.new("Folder")
	folder.Name = "Op"
	set("State", "over")
	folder.Parent = ReplicatedStorage:WaitForChild("MatchState")
end

function Ops.listen() -- called by Match.start
	ctx.Profile.action("Call", function(player: Player, _data: any, args: { [string]: any }): (any, string?)
		local n = ctx.Slots.of(player)
		if not n or type(args.id) ~= "string" or not CALLS[args.id] then
			return nil, "Unknown call"
		end
		Broadcast.all("Call", { slot = n, id = args.id })
		return {}
	end, { rate = 0.5, burst = 3, any = true })
	local allowed = ctx.Slots.limiter(1, 6)
	Net.event("Here").OnServerEvent:Connect(function(player: Player, map: any)
		if type(map) == "string" and #map <= 32 and allowed(player) then
			here[player] = map
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		here[player], bags[player] = nil, nil
	end)
end

return Ops
