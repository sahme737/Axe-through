--!nocheck
-- lune run tools/harness/dump_story.luau out.json <film> [real|-] [seconds,seconds...|-] [people] [hat|hair|WxHxD of the head|WxA of the body and an arm|jacket|-] [soft|full|all]
-- A cutscene at the given moments (left out: three per shot) for tools/blender/render_story.py. "real": the opening in the real house, which
-- is written to <out>.house.json as well.
-- Moments as "every 24 0 71": the frames 0 to 71 of a video at 24 a second. The particles then live on from one frame to the next.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local out, id = process.args[1], process.args[2]
local real = process.args[3] == "real"
local people = tonumber(process.args[5] or "1")
local dump = require("./dump")

require("@lune/roblox").implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, part in parts do
		part.CFrame = cfs[i]
	end
end)
local h = require("../harness").new({ side = "server", quiet = true })
h.require("Shared/Net")
if process.args[7] == "soft" or process.args[7] == "full" or process.args[7] == "all" then
	-- with the rounded meshes of Shared/Soft; full: the furniture too; all: people, planes and things as well (tools/blender/smooth/web.py)
	require("../harness/soft")(h, nil, ({ full = "furniture", all = "all" })[process.args[7]])
end
if real then
	h.require("Server/House/Garden").pretend = false
	h.require("Shared/Layout").use("House")
	local house = h.require("Server/Services/HouseBuilder").build()
	house.Parent = h.workspace
end
h.side = "client"
h.avatars = true
local HATS = { hat = { 1.3, 2.6, 1.3, 1.1 }, hair = { 2.4, 2.1, 2.2, 0 } } -- a tall hat; a great deal of hair
local hw, hh, hd = string.match(process.args[6] or "", "^([%d.]+)x([%d.]+)x([%d.]+)$")
if hw then
	h.headShape = h.env.Vector3.new(tonumber(hw), tonumber(hh), tonumber(hd))
end
local body, arm = string.match(process.args[6] or "", "^([%d.]+)x([%d.]+)$")
h.bodyWide, h.armWide = tonumber(body), tonumber(arm)
if process.args[6] == "jacket" then -- a 3D one: it keeps its shape whatever the arms do
	local V, C = h.env.Vector3.new, h.env.CFrame.new
	h.worn = { { AccessoryType = { Name = "Jacket" }, layered = true, size = V(4.12, 1.8, 1.12), own = C(0, 0.86, 0), at = "NeckRig" } }
end
local worn = HATS[process.args[6] or ""]
if worn then
	local V, C = h.env.Vector3.new, h.env.CFrame.new
	h.worn = {
		{ AccessoryType = { Name = "Hair" }, size = V(worn[1], worn[2], worn[3]), own = C(0, -worn[4], if worn[4] == 0 then -0.5 else 0) },
	}
end
local crew = {}
for i = 1, people do
	local p = h.addPlayer("P" .. i, 100 + i)
	crew[i] = 100 + i
	h.localPlayer = h.localPlayer or p
end
local Avatars = h.require("Client/Avatars")
for _, one in crew do
	Avatars.ready(one)
end
h.step(1 / 30, 8)

local Story = h.require("Shared/Config/Story")
local film = Story.Films[id]
local Films = h.require("Client/Story/Films")
local folder = h.env.Instance.new("Folder")
folder.Parent = h.workspace
local origin = Films.origin(id, real)
local scene = Films.build(id, folder, origin, real, crew)

if real then
	local hide = {}
	for _, name in scene.hide or {} do
		hide[name] = true
	end
	local gone = {}
	for _, d in h.workspace.House:GetDescendants() do
		if d:IsA("BasePart") and hide[d.Name] then
			table.insert(gone, d)
		end
	end
	for _, d in gone do
		d:Destroy()
	end
	print("house:", dump(h.workspace.House, out .. ".house.json"))
	local lumps = {}
	for _, l in h.require("Server/House/Garden").earth() do
		table.insert(lumps, { m = l.m.Name, at = { l.at.X, l.at.Y, l.at.Z }, r = l.r, size = l.size and { l.size.X, l.size.Y, l.size.Z } })
	end
	fs.writeFile(out .. ".house.json.terrain.json", serde.encode("json", lumps))
end

local function settle(from, moved)
	for _, j in from:GetChildren() do
		if j:IsA("JointInstance") and j.Part1 and not moved[j.Part1] then
			moved[j.Part1] = true
			local ok, turn = pcall(function()
				return j.Transform
			end)
			turn = ok and turn or h.env.CFrame.identity
			j.Part1.CFrame = from.CFrame * j.C0 * turn * j.C1:Inverse()
			settle(j.Part1, moved)
		end
	end
end
-- The harness' avatars are grey blocks: skin, a shirt, a face and hair, so that a picture says something
local SKIN = { { 226, 172, 130 }, { 128, 84, 60 }, { 244, 204, 170 } }
local SHIRT = { { 46, 108, 128 }, { 196, 148, 48 }, { 104, 62, 120 } }
local HAIR = { { 70, 42, 26 }, { 28, 24, 26 }, { 196, 142, 70 } }
-- "all": round shapes for them (tools/blender/smooth/web.py). In the game they are the players' own avatars
local ROUND = { Head = "head", UpperTorso = "torso", LowerTorso = "torso", LeftHand = "hand", RightHand = "hand", Handle = "hair" }
local round = process.args[7] == "all"
local function people3(root)
	for _, d in root:GetDescendants() do
		if d.Name == "FaceMark" then
			d.Parent = nil
		end
	end
	local n = 0
	for _, rider in root:GetDescendants() do
		if rider.Name == "Rider" then
			n += 1
			local k = if people == 1 then 1 else (rider:GetAttribute("Who") or n - 1) % 3 + 1 -- alone: every one of them is you
			local function c(t)
				return h.env.Color3.fromRGB(t[k][1], t[k][2], t[k][3])
			end
			for _, p in rider:GetDescendants() do
				if p:IsA("BasePart") then
					local name = p.Name
					if p:FindFirstChildWhichIsA("WrapLayer") then
						p.Color, p.Transparency = h.env.Color3.fromRGB(168, 60, 44), 0.4
						continue
					end
					if round then
						local shape = ROUND[name] or (name:find("Arm") and "limb")
						p:SetAttribute("Key", shape and "avatar_" .. shape .. "_Plain")
					end
					p.Color = if name == "Head"
							or name == "LeftHand"
							or name == "RightHand"
						then c(SKIN)
						elseif name:find("Torso") or name:find("Arm") then c(SHIRT)
						else c(HAIR)
					if name == "Head" then
						local s = p.Size
						local spots = { { -0.2, 0.08, 0.1, 0.2 }, { 0.2, 0.08, 0.1, 0.2 }, { 0, -0.24, 0.34, 0.07 } }
						if round then
							spots = {
								{ -0.17, 0.25, 0.1, 0.26 }, -- as high as Roblox's own faces have them
								{ 0.17, 0.25, 0.1, 0.26 },
								{ -0.055, -0.14, 0.12, 0.035, -8 },
								{ 0.055, -0.14, 0.12, 0.035, 8 },
							}
						end
						for _, spot in spots do
							local e = h.env.Instance.new(if round then "MeshPart" else "Part")
							if round then
								e:SetAttribute("Key", "avatar_eye_Plain")
							end
							e.Name = "FaceMark"
							e.Color = h.env.Color3.fromRGB(38, 26, 28)
							e.Size = h.env.Vector3.new(spot[3] * s.X, spot[4] * s.Y, 0.03)
							e.CFrame = p.CFrame
								* h.env.CFrame.new(spot[1] * s.X, spot[2] * s.Y, -s.Z / 2 - (if round then -0.004 else 0.01))
								* h.env.CFrame.Angles(0, 0, math.rad(spot[5] or 0))
							e.Parent = p
						end
					end
				end
			end
		end
	end
end
-- What is printed on a part with Frames, measured in studs (Shop's parcels): thin plates in the picture
local function prints(root)
	local V, C = h.env.Vector3.new, h.env.CFrame
	for _, gui in root:GetDescendants() do
		if gui:IsA("SurfaceGui") and gui.Name ~= "Sheet" and gui:FindFirstChildWhichIsA("Frame") then
			local part, px, up = gui.Parent, gui.PixelsPerStud, 0
			local function each(on, cf, w, tall)
				for _, f in on:GetChildren() do
					if f:IsA("Frame") then
						up += 0.004
						local x, y = f.Position.X, f.Position.Y
						local at = cf
							* C.new((x.Scale - 0.5) * w + x.Offset / px, (0.5 - y.Scale) * tall - y.Offset / px, 0)
							* C.Angles(0, 0, -math.rad(f.Rotation))
						local e = h.env.Instance.new("Part")
						e.Name, e.Color, e.Size, e.CFrame =
							"Print", f.BackgroundColor3, V(f.Size.X.Offset / px, f.Size.Y.Offset / px, 0.02), at * C.new(0, 0, up)
						e.Parent = part
						each(f, at, e.Size.X, e.Size.Y)
					end
				end
			end
			each(gui, part.CFrame * C.new(0, 0, part.Size.Z / 2), part.Size.X, part.Size.Y)
		end
	end
end
local function vec(v)
	return { v.X, v.Y, v.Z }
end
local function rgb(c)
	return { c.R, c.G, c.B }
end

-- The engine's particles do not exist here: the scene runs for the last seconds before the picture, and what its emitters would have made is worked out
local STEP, BEFORE = 1 / 24, 2.9
local function along(seq, k) -- a NumberSequence or ColorSequence at k
	local keys = seq.Keypoints
	for i = 2, #keys do
		if k <= keys[i].Time or i == #keys then
			local a, b = keys[i - 1], keys[i]
			local f = math.clamp((k - a.Time) / math.max(b.Time - a.Time, 1e-6), 0, 1)
			return if type(a.Value) == "number" then a.Value + (b.Value - a.Value) * f else a.Value:Lerp(b.Value, f)
		end
	end
	return keys[1].Value
end
local emitters, made, reached = {}, {}, nil
local function particles(T, video)
	if not video or not reached then
		emitters, made = {}, {}
		for _, d in folder:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				table.insert(emitters, { e = d, on = d.Parent, owed = 0, rng = h.env.Random.new(#emitters + 5) })
			end
		end
		reached = if video then -1 else math.max(0, math.ceil((T - BEFORE) / STEP)) - 1
	end
	for i = reached + 1, math.floor(T / STEP + 1e-6) do
		reached = i
		local t = i * STEP
		scene.draw(Films.clock(film, t))
		for _, one in emitters do
			local e, r = one.e, one.rng
			if e.Enabled then
				one.owed += e.Rate * STEP
			end
			while e.Enabled and one.owed >= 1 do
				one.owed -= 1
				local away, turn = math.rad(e.SpreadAngle.X) * math.sqrt(r:NextNumber()), r:NextNumber(0, 6.2832)
				if e.SpreadAngle.X > 90 then
					away = math.acos(1 - 2 * r:NextNumber())
				end
				local size = one.on.Size
				table.insert(made, {
					e = e,
					born = t + r:NextNumber() * STEP,
					life = r:NextNumber(e.Lifetime.Min, e.Lifetime.Max),
					dir = h.env.Vector3.new(math.sin(away) * math.cos(turn), math.cos(away), math.sin(away) * math.sin(turn))
						* r:NextNumber(e.Speed.Min, e.Speed.Max),
					from = h.env.Vector3.new(r:NextNumber() - 0.5, r:NextNumber() - 0.5, r:NextNumber() - 0.5) * size,
					cf = one.on.CFrame,
					turn = r:NextNumber(e.Rotation.Min, e.Rotation.Max),
					spin = r:NextNumber(e.RotSpeed.Min, e.RotSpeed.Max),
				})
			end
		end
	end
	scene.draw(Films.clock(film, T))
	local out = {}
	for _, p in made do
		local s, e = T - p.born, p.e
		local k = s / p.life
		if s < 0 or k >= 1 then
			continue
		end
		local cf = if e.LockedToPart then e.Parent.CFrame else p.cf
		local far = if e.Drag > 0 then (1 - math.exp(-e.Drag * 0.6931 * s)) / (e.Drag * 0.6931) else s
		local at = cf * (p.from + p.dir * far) + e.Acceleration * (s * s / 2)
		local size, clear, q = along(e.Size, k), along(e.Transparency, k), along(e.Squash, k)
		if clear < 0.995 and size > 0.01 then
			local c = along(e.Color, k)
			table.insert(out, {
				at.X,
				at.Y,
				at.Z,
				if q > 0 then size / (1 + q) else size,
				if q > 0 then size * (1 + q) else size,
				math.rad(p.turn + p.spin * s),
				c.R,
				c.G,
				c.B,
				1 - clear,
				e.LightEmission,
				if string.find(e.Texture, "spark") then 1 else 0,
				p.turn * 7 % 10,
			})
		end
	end
	return out
end

local frames = {}
local times = {}
local rate, first, last = string.match(process.args[4] or "", "^every (%d+) (%d+) (%d+)$")
if rate then
	STEP = 1 / tonumber(rate)
	for i = tonumber(first), tonumber(last) do
		table.insert(times, i * STEP)
	end
elseif process.args[4] and process.args[4] ~= "-" then
	for t in string.gmatch(process.args[4], "[^,]+") do
		table.insert(times, tonumber(t))
	end
else
	local from = 0
	for _, shot in film.shots do
		for _, k in { 0.12, 0.5, 0.88 } do
			table.insert(times, from + (shot.to - from) * k)
		end
		from = shot.to
	end
end
for i, T in times do
	local shot, eye, at, fov, roll = Films.camera(film, T)
	local look = Films.look(film, T)
	h.now = if rate then 100 + T else h.now
	local mist = particles(T, rate ~= nil)
	for _, model in folder:GetDescendants() do
		if model:IsA("Model") and model.PrimaryPart then
			settle(model.PrimaryPart, {})
		end
	end
	for _, w in folder:GetDescendants() do -- pilots: their welds hang on themselves (Avatars)
		if w:IsA("Weld") and w.Name == "Seat" and w.Part0 and w.Part1 then
			w.Part1.CFrame = w.Part0.CFrame * w.C0
		end
	end
	Films.light(scene, look)
	people3(folder)
	prints(folder)
	local file = out .. "." .. i .. ".json"
	local n = dump(folder, file)
	local beams, skies, signs, sheets = {}, {}, {}, {}
	for _, d in folder:GetDescendants() do
		if d:IsA("Beam") and d.Enabled ~= false then
			local a, b = d.Attachment0.Parent.CFrame * d.Attachment0.CFrame, d.Attachment1.Parent.CFrame * d.Attachment1.CFrame
			local ks = {}
			for _, k in d.Transparency.Keypoints do
				table.insert(ks, { k.Time, k.Value })
			end
			table.insert(beams, {
				a = vec(a.Position),
				b = vec(b.Position),
				w = { d.Width0, d.Width1 },
				k = rgb(d.Color.Keypoints[1].Value),
				t = ks,
				b0 = d.Brightness,
				soft = d.Texture ~= "", -- SoftLight: its picture runs out at every side
			})
		elseif d:IsA("SurfaceGui") and d.Name == "Sheet" and d.Enabled then -- Pen.sheet: round spots and rings
			local part, spots = d.Parent, {}
			for _, f in d:GetChildren() do
				local ring = f:FindFirstChildWhichIsA("UIStroke")
				table.insert(spots, {
					f.Position.X.Scale,
					f.Position.Y.Scale,
					f.Size.X.Scale,
					1 - f.BackgroundTransparency,
					rgb(f.BackgroundColor3),
					ring and { ring.Thickness / d.CanvasSize.X, 1 - ring.Transparency, rgb(ring.Color) } or nil,
				})
			end
			if part.CFrame.Y - origin.Y > -400 then
				table.insert(
					sheets,
					{ c = { part.CFrame:GetComponents() }, z = vec(part.Size), f = d.Face.Name, s = spots, l = d.LightInfluence }
				)
			end
		elseif d:IsA("TextLabel") and d.Parent:IsA("SurfaceGui") then
			local part = d.Parent.Parent
			table.insert(signs, {
				c = { part.CFrame:GetComponents() },
				z = vec(part.Size),
				s = { d.Size.X.Scale, d.Size.Y.Scale },
				t = d.Text,
				k = rgb(d.TextColor3),
			})
		elseif d:IsA("UIGradient") and d.Parent.Parent.Parent:IsA("BasePart") then
			local part = d.Parent.Parent.Parent
			local ks = {}
			for _, k in d.Color.Keypoints do
				table.insert(ks, { k.Time, rgb(k.Value) })
			end
			table.insert(skies, { c = { part.CFrame:GetComponents() }, z = vec(part.Size), k = ks })
		end
	end
	local words
	for _, l in film.lines do
		if T >= l.at and T < l.to then
			words = { l.text, l.who }
		end
	end
	table.insert(frames, {
		name = if rate then string.format("%05d", tonumber(first) + i - 1) else string.format("%s_%05.2f_%s", id, T, shot.name),
		file = file,
		eye = vec(origin * eye),
		at = vec(origin * at),
		fov = fov,
		roll = roll,
		blur = shot.blur,
		sun = vec(origin:VectorToWorldSpace(look.sun)),
		bright = look.bright,
		ambient = rgb(look.ambient),
		outdoor = rgb(look.outdoor),
		exposure = look.exposure,
		tint = rgb(look.tint),
		contrast = look.contrast,
		saturation = look.saturation,
		bloom = look.bloom,
		beams = beams,
		skies = skies,
		signs = signs,
		sheets = sheets,
		mist = mist,
		words = words,
		title = if film.title and T >= film.title
			then { "OPERATION", h.require("Shared/Config/Ops").Operations[id].name }
			elseif film.black and T >= film.black then { "" }
			else nil,
	})
	print(T, shot.name, n)
end
fs.writeFile(out, serde.encode("json", frames))
