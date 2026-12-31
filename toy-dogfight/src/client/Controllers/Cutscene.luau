--!strict
-- Plays the films of Config/Story: camera, light, words, sounds, SKIP, the title on black. Who acts in them: client/Story. Rules: docs/SCRIPT.md.
--   Cutscene.opening(done)        before the very first flight: "The Ambush", and straight after it the film of the first mission. Yields
--                                 until the first picture stands. `done` runs when the opening is over: only then may the map change
--   Cutscene.play(id, done)       before mission `id`, or "epilogue": the whole film once, then its 3 seconds. `done` runs when it is over.
--                                 If that film runs already (after the opening) it is not played twice: `done` waits for its end, and its
--                                 last picture stays until the new map is there
--   SKIP reads FLY NOW from second 3 on, when the film ends in the air. Everybody skips their own: the server waits for the whole squad
--   The epilogue starts by itself: once, in the menu, when the three missions are won
--   Cutscene.again(id)            from the settings
--   Cutscene.hasSeen(id)          to its end, or skipped
-- When the map under a film in the real living room goes (somebody else starts a mission), it goes on in a room of its own.
--   Cutscene.playing(), Cutscene.skip()
-- For testers, in Studio only: workspace attribute "Film" = "opening", "opening 26" (seconds) or "opening rook" (a shot) goes there;
-- "FilmStop" = true holds the picture.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.Layout)
local Ops = require(Shared.Config.Ops)
local Story = require(Shared.Config.Story)
local Economy = require(Shared.Economy)
local Avatars = require(script.Parent.Parent.Avatars)
local Bold = require(script.Parent.Parent.Bold)
local Fetch = require(script.Parent.Parent.Fetch)
local Films = require(script.Parent.Parent.Story.Films)
local Stage = require(script.Parent.Parent.Stage)
local UiKit = require(script.Parent.Parent.UiKit)
local Ui = require(Shared.Config.Ui)

local off = UDim2.fromOffset
local Cutscene = {}

type Set = { id: string, model: Folder, scene: Films.Scene?, origin: CFrame, real: boolean, crew: string }
type Run = {
	id: string,
	film: Story.Film,
	set: Set,
	T: number,
	stop: number,
	line: Story.Line?,
	cue: number,
	hold: number,
	over: () -> (),
	track: number, -- the next change of music
	menu: boolean, -- it plays in the menu: a mission that begins goes first
}

local ctx: any
local screen: UiKit.Screen
local whole: UiKit.Screen -- the glass, notch and all
local cover: any
local black: any -- behind the title
local bars: { any } = {} -- a cinema's picture is wide: what is above and below it on a squarer screen stays black
local title: { box: any, small: any, big: any, grow: any, of: string? }
local words: { box: any, plate: any, text: any, who: any }
local skipButton: any
local skipWords: Bold.Button
local shownFor = 0 -- seconds of film since nothing ran: the opening and the film after it are one
local tapped = false -- SKIP, while there is nowhere to go yet
local run: Run? = nil
local ready: { [string]: Set } = {} -- built before they are needed
local coming: string? = nil -- the film whose set is still being built: `run` comes a moment later, but it has its turn already
local hurry = false -- SKIP was tapped meanwhile
local waiting: (() -> ())? = nil -- the mission waits for the film after the opening to end
local clear = 1 -- of the cover
local clearing = false
local hidden: { [BasePart]: number } = {}
local lookedAt = 0

-- What others own and get back ---------------------------------------------------------------------------------------
-- Somebody may write a new value while the film runs (another map, another quality): then that is what comes back.

type Loan = { thing: any, key: string, own: any, mine: any }
local loans: { Loan } = {}

local function same(a: any, b: any): boolean
	if type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) < 1e-3
	elseif typeof(a) == "Color3" and typeof(b) == "Color3" then
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
	end
	return a == b
end

local function lend(thing: any, key: string, value: any)
	local loan: any = nil
	for _, one in loans do
		if one.thing == thing and one.key == key then
			loan = one
			break
		end
	end
	local now = thing[key]
	if not loan then
		loan = { thing = thing, key = key, own = now, mine = nil }
		table.insert(loans, loan)
	elseif not same(now, loan.mine) then
		loan.own = now
	end
	if not same(now, value) then
		thing[key] = value
	end
	loan.mine = thing[key]
end

local function giveBack()
	for _, loan in loans do
		if same(loan.thing[loan.key], loan.mine) then
			loan.thing[loan.key] = loan.own
		end
	end
	table.clear(loans)
	for part, was in hidden do
		if part.Parent then
			part.LocalTransparencyModifier = was
		end
	end
	table.clear(hidden)
end

-- Light and lens -------------------------------------------------------------------------------------------------------

local effects: any = nil
local function lens(on: boolean)
	if on and not effects then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "FilmGrade"
		grade.Parent = Lighting
		local bloom = Instance.new("BloomEffect")
		bloom.Name, bloom.Size, bloom.Threshold = "FilmBloom", 30, 1.1
		bloom.Parent = Lighting
		local blur = Instance.new("DepthOfFieldEffect")
		blur.Name, blur.Enabled = "FilmBlur", false
		blur.Parent = Lighting
		effects = { grade = grade, bloom = bloom, blur = blur }
	elseif not on and effects then
		for _, thing in effects do
			thing:Destroy()
		end
		effects = nil
	end
end

local lampsOf: { of: Instance?, list: { Light } } = { of = nil, list = {} }
local function houseLamps(): { Light }
	local house = Stage.house()
	if lampsOf.of ~= house then
		lampsOf = { of = house, list = {} }
		for _, d in if house then house:GetDescendants() else {} do
			if d:IsA("Light") then
				table.insert(lampsOf.list, d)
			end
		end
	end
	return lampsOf.list
end

local function light(r: Run, shot: Story.Shot)
	local look = Films.look(r.film, r.T)
	local plain = ctx.Quality.level() == "Low" -- no shadows: the sun would shine through the walls
	local dir = r.set.origin:VectorToWorldSpace(look.sun).Unit
	lend(Lighting, "Brightness", look.bright * (if plain then 0.4 else 1))
	lend(Lighting, "Ambient", if plain then look.ambient:Lerp(Color3.new(1, 0.94, 0.88), 0.22) else look.ambient)
	lend(Lighting, "OutdoorAmbient", look.outdoor)
	lend(Lighting, "ExposureCompensation", look.exposure)
	lend(Lighting, "ClockTime", 6 + 12 * (math.atan2(math.sqrt(dir.Y ^ 2 + dir.Z ^ 2), dir.X) / math.pi))
	lend(Lighting, "GeographicLatitude", 23.5 + math.deg(math.atan2(dir.Z, dir.Y)))
	lend(Lighting, "EnvironmentDiffuseScale", 0.15)
	for _, thing in Lighting:GetChildren() do
		if thing:IsA("PostEffect") and string.sub(thing.Name, 1, 4) ~= "Film" then
			lend(thing, "Enabled", false)
		elseif thing:IsA("Atmosphere") then
			lend(thing, "Density", if r.set.real then 0.12 else 0)
			lend(thing, "Haze", 0)
		end
	end
	if effects then
		effects.grade.TintColor, effects.grade.Contrast, effects.grade.Saturation = look.tint, look.contrast, look.saturation
		effects.bloom.Intensity = look.bloom * 0.6
		local blur = shot.blur
		effects.blur.Enabled = blur ~= nil and not plain
		if blur then
			effects.blur.FocusDistance, effects.blur.InFocusRadius = blur[1], blur[1] * 0.45
			effects.blur.FarIntensity = math.clamp(9 / blur[2], 0.15, 0.5)
			effects.blur.NearIntensity = math.clamp(6 / blur[2], 0.1, 0.4)
		end
	end
	local scene = r.set.scene
	if scene then
		if scene.alone and r.set.real then
			for _, one in houseLamps() do
				lend(one, "Enabled", false)
			end
		end
		Films.light(scene, look)
	end
end

-- In the real room: what stands where the film plays is out of sight, only here and only now
local HERE = Vector3.new(74, 60, 74)
local function sweep(r: Run)
	local scene = r.set.scene
	if not r.set.real or not scene then
		return
	end
	local names: { [string]: boolean } = {}
	for _, name in scene.hide or {} do
		names[name] = true
	end
	for _, child in workspace:GetChildren() do
		if child == r.set.model or child:IsA("Terrain") or child:IsA("Camera") then
			continue
		end
		local house = child.Name == "House"
		for _, d in child:GetDescendants() do
			if d:IsA("BasePart") and (not house or names[d.Name]) then
				local at = r.set.origin:PointToObjectSpace(d.CFrame.Position)
				local here = if house
					then at.X > -90 and at.X < 70
					else math.abs(at.X) < HERE.X and math.abs(at.Y) < HERE.Y and math.abs(at.Z) < HERE.Z
				if here and d.LocalTransparencyModifier ~= 1 then
					hidden[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				end
			end
		end
	end
end

-- Sets -------------------------------------------------------------------------------------------------------------------

-- You first, then the people who fly with you
local function crew(): { number }
	local ids = { Players.LocalPlayer.UserId }
	for slot = 1, 12 do
		local s = UiKit.slot(slot)
		local id = s and s:GetAttribute("UserId")
		if s and type(id) == "number" and id > 0 and id ~= ids[1] and s:GetAttribute("Team") == 1 and #ids < Ops.Wingmen.squad then
			table.insert(ids, id)
		end
	end
	return ids
end

local function inHouse(id: string): boolean
	return Story.Films[id].real == true and Stage.house() ~= nil and Layout.map == "House"
end

local function build(id: string, slowly: boolean, atOnce: boolean?): Set
	local real, people = inHouse(id), crew()
	local model = Instance.new("Folder")
	model.Name = "Film"
	local set: Set = { id = id, model = model, scene = nil, origin = Films.origin(id, real), real = real, crew = table.concat(people, " ") }
	for _, one in people do
		Avatars.ready(one) -- ask for them all at once
	end
	local by = os.clock() + (if atOnce then 0 elseif slowly then 4 else 1.2)
	for _, one in people do
		while one > 0 and not Avatars.ready(one) and os.clock() < by do
			task.wait()
		end
	end
	local ok, scene = pcall(function(): any
		return Films.build(id, model, set.origin, real, people, {
			level = ctx.Quality.level(),
			calm = not ctx.Quality.flash(),
			pace = if atOnce then nil elseif slowly then 60 else 200, -- behind the cover it may take a bigger bite
		})
	end)
	if ok then
		set.scene = scene
	else
		warn("Film", id, scene)
	end
	return set
end

local function prepare(id: string)
	if ready[id] or not Story.Films[id] then
		return
	end
	local set = build(id, true)
	if ready[id] or coming == id or (run and run.id == id) then
		set.model:Destroy()
	else
		for other, old in ready do -- one is enough to keep
			ready[other] = nil
			old.model:Destroy()
		end
		ready[id] = set
	end
end

local function take(id: string): Set
	local set = ready[id]
	ready[id] = nil
	for other, old in ready do -- made for a moment that has passed
		ready[other] = nil
		old.model:Destroy()
	end
	if set and set.scene and set.real == inHouse(id) and set.crew == table.concat(crew(), " ") then
		return set
	elseif set then
		set.model:Destroy()
	end
	return build(id, false)
end

-- Screen -----------------------------------------------------------------------------------------------------------------

local function curtain(on: boolean)
	clearing = not on
	if on then
		clear = 0
		cover.BackgroundTransparency = 0
		cover.Visible = true
	end
end

local function say(line: Story.Line?)
	words.box.Visible = line ~= nil
	if line then
		words.text.Text = line.text
		words.who.Text = line.who or ""
		words.who.TextColor3 = Story.Voices[line.who or ""] or Bold.go
		local high = if line.who then 108 else 70
		words.plate.Size = off(math.max(Bold.width(line.text, 50), if line.who then Bold.width(line.who, 34) else 0) + 44, high)
	end
end

-- M I D N I G H T
local function apart(word: string): string
	return (string.gsub(word, "(.)", "%1 "):sub(1, -2))
end

-- On black, and with one blow; then it comes nearer, very slowly
local function name(id: string?, s: number)
	black.Visible, title.box.Visible = id ~= nil, id ~= nil
	if not id then
		title.of = nil
		return
	end
	if title.of ~= id then
		title.of = id
		local op = Ops.Operations[id]
		title.small.Text = apart("OPERATION")
		local big = apart(if op then op.name else id)
		title.big.Text = big
		title.big.TextSize = Bold.fit(big, 118, screen.width - 90)
	end
	title.grow.Scale = 1 + 0.3 * math.exp(-s * 22) + s * 0.02
end

local function frameUp()
	local size = whole.glass
	local bar = math.max(0, (size.Y - size.X / Story.Wide) / 2) / math.max(size.Y, 1)
	for _, one in bars do
		one.Size = UDim2.fromScale(1, bar)
	end
end

-- Playing ------------------------------------------------------------------------------------------------------------------

local function hadSeen(id: string): boolean
	local view: any = UiKit.profile
	return view ~= nil and view.seen ~= nil and view.seen[id] == true
end

function Cutscene.hasSeen(id: string): boolean
	return hadSeen(id)
end

-- The three missions are won and nobody has told how the story ends
local function owed(): boolean
	local view: any = UiKit.profile
	if not view or view.status == "loading" or not view.seen or not view.ops or hadSeen("epilogue") then
		return false
	end
	for _, id in Economy.opOrder do
		local op = view.ops[id]
		if not op or op.level < 1 then
			return false
		end
	end
	return true
end

local function seen(id: string)
	local view: any = UiKit.profile
	if view and view.seen and not view.seen[id] then
		view.seen[id] = true -- not twice, however slow the answer
		task.spawn(function()
			UiKit.action("Seen", { id = id }, true)
		end)
	end
end

local function finish()
	local r = run
	if not r then
		return
	end
	run = nil
	RunService:UnbindFromRenderStep("Cutscene")
	for i in r.film.loops or {} do
		ctx.Audio.stopLoop("film" .. i)
	end
	if r.T < r.stop - 0.1 then -- skipped
		ctx.Audio.hush()
	end
	r.set.model:Destroy()
	giveBack()
	lens(false)
	say(nil)
	name(nil, 0)
	curtain(true) -- nobody sees the change
	r.over()
	if not run and not coming then -- nothing followed at once
		skipButton.Visible = false
		for _, one in bars do
			one.Visible = false
		end
		shownFor = 0
		UiKit.closed("Cutscene")
		ctx.Audio.film(nil)
		Stage.film(false)
		curtain(false)
	end
end

-- The real room is gone: on with the film, at the same moment, in a copy of it
local function move()
	local r = run
	if not r or not r.set.real then
		return
	end
	local old = r.set
	local set = build(r.id, false, true)
	if run ~= r or r.set ~= old then -- over meanwhile
		set.model:Destroy()
		return
	end
	r.set = set
	set.model.Parent = workspace
	old.model:Destroy()
	for part, was in hidden do -- what stood in the old place shows again
		if part.Parent then
			part.LocalTransparencyModifier = was
		end
	end
	table.clear(hidden)
end

local function arrived(): boolean -- the map of the mission is here
	return not ctx.Home.flying() or (Stage.house() ~= nil and UiKit.get("MapReady") ~= false and UiKit.get("Mode") == "Op")
end

-- Where the film stands at r.T: camera and light. Also before it begins, behind the curtain: Roblox lights only what is about the camera
local function stand(r: Run, cam: Camera)
	local size = UiKit.viewport()
	local shot, eye, at, fov, roll = Films.camera(r.film, r.T, ctx.Settings.get("ReduceShake") == true)
	lend(cam, "CameraType", Enum.CameraType.Scriptable)
	lend(cam, "FieldOfView", Films.lens(fov, size.X / math.max(size.Y, 1)))
	cam.CFrame = r.set.origin * CFrame.lookAt(eye, at) * CFrame.Angles(0, 0, math.rad(roll))
	light(r, shot)
end

local function frame(dt: number)
	local r = run
	local cam = workspace.CurrentCamera
	if not r or not cam then
		return
	end
	local scene = r.set.scene
	if not scene then
		finish()
		return
	end
	if not (RunService:IsStudio() and workspace:GetAttribute("FilmStop") == true) then
		r.T += math.min(dt, 0.1) -- a hitch is no reason to miss a joke
	end
	shownFor += dt
	skipWords.set(
		if tapped
			then Story.SkipWords.wait
			elseif not r.menu and shownFor >= Story.FlyNow and r.stop - r.T > 0.3 then Story.SkipWords.fly
			else Story.SkipWords.skip
	)
	if r.T >= r.stop then
		if r.film.hold and r.hold < Story.Hold and waiting and not arrived() then
			r.hold += dt
			r.T = r.stop - 0.001 -- the last picture stays
		else
			finish()
			return
		end
	end
	local T = r.T
	local named = r.film.title
	black.Visible = r.film.black ~= nil and T >= r.film.black
	if named and T >= named then
		name(r.id, T - named)
	else
		scene.draw(Films.clock(r.film, T) + r.hold) -- what moves goes on moving while the picture stays
	end
	stand(r, cam)
	if r.set.real and os.clock() - lookedAt > 0.7 then
		lookedAt = os.clock()
		sweep(r)
	end
	local line: Story.Line? = nil
	for _, one in r.film.lines do
		if T >= one.at and T < one.to then
			line = one
		end
	end
	if line ~= r.line then
		r.line = line
		say(line)
	end
	while r.film.sounds[r.cue] and T >= r.film.sounds[r.cue].at do
		local sound = r.film.sounds[r.cue]
		r.cue += 1
		if T - sound.at < 0.3 then
			ctx.Audio.play(sound.name, { volume = sound.volume or 1, pitch = sound.pitch, film = true })
		end
	end
	local tracks = r.film.tracks
	while tracks and tracks[r.track] and T >= tracks[r.track].at do
		ctx.Audio.film(tracks[r.track].name, not tracks[r.track].soft)
		r.track += 1
	end
	for i, one in r.film.loops or {} do -- each frame anew: a loop nobody asks for fades out
		if T >= one.from and T < one.to then
			local much = one.volume[1] + (one.volume[2] - one.volume[1]) * (T - one.from) / (one.to - one.from)
			ctx.Audio.loop("film" .. i, one.name, nil, { volume = much, pitch = one.pitch })
		else
			ctx.Audio.stopLoop("film" .. i)
		end
	end
end

-- Another mission is asked for than the one whose film follows the opening: this film ends at once, behind the curtain, and that one's
-- begins. The server does not wait long, and whoever watched to the end would be left behind
local instead: (() -> ())? = nil
local function change()
	local r, go = run, instead
	if r and go then
		waiting, instead = nil, nil
		r.over = go
		finish()
	end
end

local function start(id: string, from: number, to: number, over: () -> (), menu: boolean?)
	local film = Story.Films[id]
	coming = id
	Stage.film(true)
	UiKit.open("Cutscene", Cutscene.skip, nil)
	screen.show(true)
	skipButton.Visible = true
	if not ready[id] then
		curtain(true)
	end
	local set = take(id) -- may take a moment, if nobody saw it coming
	set.model.Parent = workspace
	local cue = 1
	while film.sounds[cue] and film.sounds[cue].at < from do
		cue += 1
	end
	local r: Run = {
		id = id,
		film = film,
		set = set,
		T = from,
		stop = to,
		line = nil,
		cue = cue,
		hold = 0,
		over = over,
		track = 1,
		menu = menu == true,
	}
	local stood = 0
	local function wait(dt: number) -- at its first picture, from now on
		stood += math.min(dt, 0.1)
		local cam = workspace.CurrentCamera
		if cam and set.scene then
			set.scene.draw(Films.clock(film, from))
			stand(r, cam)
		end
	end
	lens(true)
	wait(0)
	RunService:BindToRenderStep("CutsceneWait", Enum.RenderPriority.Last.Value, wait)
	local ok, why = pcall(function() -- a fault in the waiting must not leave the screen black
		Fetch.cover(set.model, if Fetch.left() > 0 then Fetch.left() else Ui.Loading.cover, function()
			curtain(true) -- something in it was never on screen: not before everybody's eyes
		end)
		Fetch.light(function()
			return stood
		end)
	end)
	if not ok then
		warn(`[Cutscene] {why}`)
	end
	if Fetch.done() then -- the film's clock and its sounds start when the loading page is gone
		task.wait(Ui.Loading.fade)
		hurry = false -- a tap on that page was not meant for SKIP
	end
	RunService:UnbindFromRenderStep("CutsceneWait")
	coming = nil
	tapped = false
	run = r
	lookedAt = 0
	frameUp()
	for _, one in bars do
		one.Visible = true
	end
	ctx.Audio.film(film.music or "Silence")
	RunService:BindToRenderStep("Cutscene", Enum.RenderPriority.Last.Value, frame)
	if set.real and not inHouse(id) then -- it went while we were building
		move()
	end
	if instead then
		change()
		return
	end
	frame(0)
	curtain(false)
	if hurry then
		hurry = false
		Cutscene.skip()
	end
end

function Cutscene.playing(): boolean
	return run ~= nil or coming ~= nil
end

function Cutscene.skip()
	local r = run
	if not r then
		hurry = coming ~= nil
		return
	end
	if r.film.hold and waiting and not arrived() then
		tapped = true
		r.T = math.max(r.T, r.stop - 0.05) -- there is nowhere to go yet: the last picture
	else
		finish()
	end
end

function Cutscene.opening(done: () -> ())
	if hadSeen("opening") or run or coming then
		done()
		return
	end
	local first = Ops.FirstFlight.op
	coming = "opening"
	Stage.film(true)
	screen.show(true)
	curtain(true)
	local left = Fetch.left()
	local by = os.clock() + if left > 0 then math.clamp(left - Ui.Loading.light - 1.5, 0, Story.House) else Story.House -- the real room, if it comes in time
	while not Stage.house() and os.clock() < by do
		task.wait()
	end
	start("opening", 0, Story.Films.opening.time, function()
		seen("opening")
		waiting = function() end -- the mission says so itself in a moment: Cutscene.play
		coming = first -- before `done`: the mission may ask at once, and must find its film there
		task.spawn(done)
		start(first, 0, Story.Films[first].time, function()
			local fn = waiting
			waiting = nil
			seen(first)
			if fn then
				fn()
			end
		end)
	end)
	task.spawn(prepare, first)
end

function Cutscene.play(id: string, done: () -> ())
	local film = Story.Films[id]
	if run and run.menu then -- your squad flies: this one another time
		run.over = function() end
		finish()
	end
	local now = if run then run.film elseif coming then Story.Films[coming] else nil
	if now and waiting then -- the opening is over and the story goes on: once, whoever asks
		if now == film then
			waiting, instead = done, nil
		else
			instead = function()
				Cutscene.play(id, done)
			end
			change() -- or as soon as it stands
		end
		return
	elseif now or not film then
		done()
		return
	end
	local from, to = 0, film.time
	if hadSeen(id) then
		from = film.short
		to = math.min(from + Story.Short, film.time)
	end
	start(id, from, to, function()
		seen(id)
		done()
	end)
end

function Cutscene.again(id: string)
	if not run and not coming and Story.Films[id] then
		start(id, 0, Story.Films[id].time, function() end, true)
	end
end

-- "opening 26", "opening rook"
local function jump(where: any)
	local id, spot = string.match(if type(where) == "string" then where else "", "^(%a+)%s*(.*)$")
	local film = id and Story.Films[id]
	if not film or coming then
		return
	end
	local from, before = tonumber(spot), 0
	for _, shot in film.shots do
		if shot.name == spot then
			from = before
		end
		before = shot.to
	end
	waiting = nil
	if run then
		run.over = function() end
		finish()
	end
	start(id :: string, math.clamp(from or 0, 0, film.time - 0.1), film.time, function() end)
end

function Cutscene.init(context: any)
	ctx = context
	UiKit.start(context)
	whole = UiKit.screen("CutsceneCover", 58, true)
	cover = UiKit.new("Frame", {
		Name = "Cover",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Bold.ink,
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
	}, whole.gui)
	screen = UiKit.screen("Cutscene", 59)
	local root = screen.root
	black = UiKit.new("Frame", {
		Name = "Black",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	}, whole.gui)
	cover.ZIndex = 3
	for i = 0, 1 do
		bars[i + 1] = UiKit.new("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, i),
			Position = UDim2.fromScale(0, i),
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			Visible = false,
		}, whole.gui)
	end
	local sheet = UiKit.group({
		Name = "Title",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 0, 0, 190),
		Visible = false,
		ZIndex = 3,
	}, root)
	title = {
		box = sheet,
		small = Bold.words("", 34, { Name = "Small", Size = UDim2.new(1, 0, 0, 44) }, sheet, Bold.go, "Center", 0),
		big = Bold.words("", 118, { Name = "Big", Position = off(0, 48), Size = UDim2.new(1, 0, 0, 136) }, sheet, Bold.white, "Center", 0),
		grow = UiKit.new("UIScale", { Name = "Grow" }, sheet),
		of = nil,
	}
	-- a tap anywhere does nothing, a tap on SKIP does
	UiKit.new("TextButton", {
		Name = "Hush",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Position = off(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
		ZIndex = 1,
	}, root)
	local skip = Bold.button({
		text = Story.SkipWords.skip,
		size = 30,
		color = Bold.ink,
		props = {
			Name = "Skip",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -20, 0, 16),
			Size = off(168, Story.SkipSize),
			ZIndex = 5,
		},
		onClick = Cutscene.skip,
	}, root)
	skipButton, skipWords = skip.gui, skip
	local box = UiKit.group({
		Name = "Words",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = off(1000, 108),
		Visible = false,
		ZIndex = 4,
	}, root)
	-- dark behind the words: some pictures are white paper
	local plate = UiKit.new("Frame", {
		Name = "Plate",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = Bold.ink,
		BackgroundTransparency = 0.3,
		ZIndex = 1,
	}, box)
	UiKit.corner(plate, 10)
	local who =
		Bold.words("", 34, { Name = "Who", Position = off(0, 4), Size = UDim2.new(1, 0, 0, 38), ZIndex = 2 }, box, Bold.go, "Center", 2.5)
	local text = Bold.words(
		"",
		50,
		{ Name = "Text", Position = off(0, 42), Size = UDim2.new(1, 0, 0, 62), ZIndex = 2 },
		box,
		Bold.white,
		"Center",
		3
	)
	words = { box = box, plate = plate, text = text, who = who }
	screen.show(false)
end

function Cutscene.start(_context: any)
	RunService.RenderStepped:Connect(function(dt: number)
		if not run and not coming and owed() and ctx.Home.isOpen() and not ctx.Home.flying() then
			local top = UiKit.top()
			if top == nil or top == "Home" then
				curtain(true) -- the menu waits behind it
				start("epilogue", 0, Story.Films.epilogue.time, function()
					seen("epilogue")
				end, true)
			end
		end
		if clearing then
			clear = math.min(clear + dt / Story.Fade, 1)
			cover.BackgroundTransparency = clear
			if clear >= 1 then
				clearing = false
				cover.Visible = false
				if not run then
					screen.show(false)
				end
			end
		end
	end)
	Stage.onGone(function()
		for id, set in ready do
			if set.real then
				ready[id] = nil
				set.model:Destroy()
			end
		end
		move()
	end)
	UiKit.onProfile(function(view: any) -- in the menu, while there is time: the film of the next mission
		task.delay(3, function()
			if view.nextOp and not owed() and hadSeen("opening") and not run and not coming and not ctx.Home.flying() then
				prepare(view.nextOp)
			end
		end)
	end)
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("Film"):Connect(function()
			jump(workspace:GetAttribute("Film"))
		end)
	end
end

return Cutscene
