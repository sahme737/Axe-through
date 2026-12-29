--!strict
-- From the data of a film (Config/Story) to a scene and a camera. No clock, no screen: Controllers/Cutscene has those.
--   Films.origin(id, real) -> CFrame         where its set stands
--   Films.build(id, parent, origin, real, crew) -> Scene { draw(T), lamps, hide }
--   Films.clock(film, T)                     what time it is in the scene: a film may be cut from another one's scene
--   Films.lens(fov, width / height) -> fov   for this screen
--   Films.camera(film, T, still) -> shot, eye, at, fov, roll, how far through the shot
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Story = require(ReplicatedStorage.Shared.Config.Story)
local Bones = require(script.Parent.Bones)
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

function Films.build(id: string, parent: Instance, origin: CFrame, real: boolean, crew: { number }, slowly: boolean?): Scene
	Pen.origin = origin
	Pen.slowly = if slowly then coroutine.running() else Pen.slowly
	return SETS[Story.Films[id].set](parent, origin, real, crew)
end

function Films.clock(film: Story.Film, T: number): number
	local start = 0
	for i, one in film.shots do
		if T < one.to or i == #film.shots then
			return if one.play then one.play + T - start else T
		end
		start = one.to
	end
	return T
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
	return shot, eye, at, Tl.mix(a[3], b[3], e), Tl.mix(a[4] or 0, b[4] or 0, e), k
end

return Films
