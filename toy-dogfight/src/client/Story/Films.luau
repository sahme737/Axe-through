--!strict
-- From the data of a film (Config/Story) to a scene and a camera. No clock, no screen: Controllers/Cutscene has those.
--   Films.origin(id, real) -> CFrame         where its set stands
--   Films.build(id, parent, origin, real, crew, slowly?, quality?) -> Scene { draw(T), lamps, hide }
--   Films.clock(film, T)                     what time it is in the scene: a film may be cut from another one's scene, or run slowly for a moment
--   Films.look(film, T) -> look              its light: one of Story.Looks, or on the way to another
--   Films.lens(fov, width / height) -> fov   for this screen
--   Films.camera(film, T, still) -> shot, eye, at, fov, roll, how far through the shot
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Story = require(ReplicatedStorage.Shared.Config.Story)
local Bones = require(script.Parent.Bones)
local Fx = require(script.Parent.Fx)
local Duck = require(script.Parent.Duck)
local Epilogue = require(script.Parent.Epilogue)
local Living = require(script.Parent.Living)
local Opening = require(script.Parent.Opening)
local Pen = require(script.Parent.Pen)
local Shop = require(script.Parent.Shop)
local Tl = require(script.Parent.Tl)

export type Scene = Opening.Scene
type Build = (Instance, CFrame, boolean, { number }) -> Scene

local Films = {}
local AWAY = CFrame.new(0, 9000, 0)
local SETS: { [string]: Build } =
	{ Opening = Opening.build, Shop = Shop.build, Duck = Duck.build, Bones = Bones.build, Epilogue = Epilogue.build }

function Films.origin(_id: string, real: boolean): CFrame
	return if real then Living.AT else AWAY
end

function Films.build(id: string, parent: Instance, origin: CFrame, real: boolean, crew: { number }, slowly: boolean?, level: string?): Scene
	Fx.share = if level == "Low" then 0.45 elseif level == "Medium" then 0.7 else 1 -- of sparks, smoke, ash and glass: never of the light
	Pen.origin = origin
	Pen.slowly = if slowly then coroutine.running() else Pen.slowly
	return SETS[Story.Films[id].set](parent, origin, real, crew)
end

function Films.clock(film: Story.Film, T: number): number
	local start = 0
	for i, one in film.shots do
		if T < one.to or i == #film.shots then
			local s = T - start
			local slow = one.slow
			return (one.play or start) + s - (if slow then (1 - slow[3]) * math.clamp(s - slow[1], 0, slow[2] - slow[1]) else 0)
		end
		start = one.to
	end
	return T
end

local function between(a: any, b: any, k: number): any
	return if type(a) == "number" then Tl.mix(a, b, k) else a:Lerp(b, k)
end

function Films.look(film: Story.Film, T: number): Story.Look
	local start = 0
	for i, one in film.shots do
		if T < one.to or i == #film.shots then
			local a, fade = Story.Looks[one.look], one.fade
			local k = if fade then Tl.ease(T - start, fade[2], fade[3]) else 0
			if not fade or k <= 0 then
				return a
			end
			local b, out = Story.Looks[fade[1]], {} :: any
			for key, value in a :: any do
				if key ~= "lamps" then
					out[key] = between(value, (b :: any)[key], k)
				end
			end
			out.lamps = {}
			for _, from in { a, b } do
				for name in from.lamps or {} do
					out.lamps[name] = Tl.mix((a.lamps and a.lamps[name]) or 1, (b.lamps and b.lamps[name]) or 1, k)
				end
			end
			return out
		end
		start = one.to
	end
	return Story.Looks.golden
end

-- The pictures are made for a phone (19.5 : 9). A squarer screen sees more above and below, so that nothing is lost at the sides
function Films.lens(fov: number, aspect: number): number
	local k = math.max(1, 1.95 / aspect)
	return math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * k)), 78)
end

function Films.camera(film: Story.Film, T: number, still: boolean?): (Story.Shot, Vector3, Vector3, number, number, number)
	local start, shot = 0, film.shots[#film.shots]
	for _, one in film.shots do
		if T < one.to then
			shot = one
			break
		end
		start = one.to
	end
	start = math.min(start, shot.to - 0.01)
	local k = math.clamp((T - start) / (shot.to - start), 0, 1)
	local e = if shot.ease == false then k else k * 0.55 + Tl.smooth(k) * 0.45 -- it never stands still, never jerks
	local a, b = shot.from, shot.till
	local eye, at = (a[1] :: Vector3):Lerp(b[1], e), (a[2] :: Vector3):Lerp(b[2], e)
	if shot.shake and not still then -- "Less camera shake"
		local s = shot.shake * (1 - k) ^ 2 * math.min(k * 12, 1)
		eye += Vector3.new(math.sin(T * 71), math.sin(T * 83 + 1), 0) * s * 0.5
		at += Vector3.new(math.sin(T * 59 + 2), math.sin(T * 67), 0) * s
	end
	if shot.hand and not still then -- somebody holds the camera: breath, steps, never still
		local s, far = shot.hand, (at - eye).Magnitude
		eye += Vector3.new(math.sin(T * 5.3) + math.sin(T * 11.9 + 1) * 0.5, math.sin(T * 6.7 + 2) + math.sin(T * 13.1) * 0.5, 0) * s * 0.12
		at += Vector3.new(
			math.sin(T * 4.1 + 1) + math.sin(T * 9.7) * 0.6,
			math.sin(T * 5.9) + math.sin(T * 12.7 + 2) * 0.6,
			math.sin(T * 4.7 + 3)
		) * s * far * 0.011
	end
	return shot, eye, at, Tl.mix(a[3], b[3], e), Tl.mix(a[4] or 0, b[4] or 0, e), k
end

return Films
