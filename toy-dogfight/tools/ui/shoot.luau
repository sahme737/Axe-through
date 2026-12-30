--!nocheck
-- lune run tools/ui/shoot.luau <out folder> [filter]
-- Boots the real client, puts it in one situation after another and writes every visible screen as JSON for render.mjs.
-- before env.luau, which would only swallow it: the pilots of the menu are moved this way
require("@lune/roblox").implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, part in parts do
		part.CFrame = cfs[i]
	end
end)

local Env = require("./env")
local H = require("../harness")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local OUT, FILTER = process.args[1], process.args[2]
local SIZES = { desk = { 1280, 720 }, phone = { 844, 390 }, small = { 667, 375 }, wide = { 1720, 720 }, mac = { 1280, 800 }, notch = { 750, 381 }, tiny = { 568, 320 }, tablet = { 1180, 820 } }

local function skipFilms(h) -- they have pictures of their own
	for _ = 1, 600 do
		if h.C("Cutscene").playing() or h.C("Briefing").isOpen() or not h.C("Briefing").busy() then
			break
		end
		h.step(1 / 60, 1)
	end
	for _ = 1, 60 do
		h.spawn(h.C("Cutscene").skip)
		h.step(1 / 60, 3)
		if not h.C("Cutscene").playing() then
			break
		end
	end
end

local function get(inst, key)
	local ok, v = pcall(function()
		return inst[key]
	end)
	return ok and v or nil
end
local function rgb(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local function ud2(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function name(e)
	return e and e.Name
end

-- Welds are only solved by the engine: do it here, from the anchored roots outwards
local function solve(world)
	local where, joints = {}, {}
	for _, d in world:GetDescendants() do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			table.insert(joints, { a = d.Part0:GetDebugId(), b = d.Part1:GetDebugId(), c0 = d.C0, c1 = d.C1 })
		elseif d:IsA("BasePart") and d.Anchored then
			where[d:GetDebugId()] = d.CFrame
		end
	end
	for _ = 1, 4 do
		for _, j in joints do
			if where[j.a] then
				where[j.b] = where[j.a] * j.c0 * j.c1:Inverse()
			end
		end
	end
	return where
end

local function parts(world)
	local where = solve(world)
	local out = {}
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			local shape = "Block"
			local mesh = d:FindFirstChildOfClass("SpecialMesh")
			if d.ClassName == "WedgePart" then
				shape = "Wedge"
			elseif mesh then
				shape = mesh.MeshType.Name == "Sphere" and "Ball" or mesh.MeshType.Name
			elseif d.ClassName == "MeshPart" then
				shape = d.Name == "Head" and "Ball" or "Block"
			elseif d.Shape.Name == "Cylinder" then
				shape = "Cyl"
			elseif d.Shape.Name == "Ball" then
				shape = "Ball"
			end
			local cf = where[d:GetDebugId()] or d.CFrame
			table.insert(out, { s = shape, z = { d.Size.X, d.Size.Y, d.Size.Z }, c = { cf:GetComponents() }, k = rgb(d.Color), r = d.Reflectance, t = d.Transparency, m = d.Material.Name })
		end
	end
	return out
end

-- LOGO=<folder with logo.png and logo_letters.png>: as if they were uploaded
local LOGO = process.env.LOGO
local PICTURES = if LOGO then { ["rbxassetid://1"] = `{LOGO}/logo.png`, ["rbxassetid://2"] = `{LOGO}/logo_letters.png` } else {}

local function dump(inst)
	local class = inst.ClassName
	local node = { class = class, name = inst.Name, kids = {} }
	if inst:IsA("GuiObject") then
		if not inst.Visible then
			return nil
		end
		node.pos, node.size, node.rot, node.z, node.order = ud2(inst.Position), ud2(inst.Size), inst.Rotation, inst.ZIndex, inst.LayoutOrder
		node.anchor = { inst.AnchorPoint.X, inst.AnchorPoint.Y }
		node.bg, node.bgt, node.clip = rgb(inst.BackgroundColor3), inst.BackgroundTransparency, inst.ClipsDescendants
		node.auto = name(inst.AutomaticSize)
		if class == "TextLabel" or class == "TextButton" or class == "TextBox" then
			local text, color = inst.Text, inst.TextColor3
			if class == "TextBox" and text == "" then
				text, color = inst.PlaceholderText, inst.PlaceholderColor3
			end
			node.text, node.font, node.weight, node.px, node.color = text, inst.FontFace.Family, inst.FontFace.Weight.Name, inst.TextSize, rgb(color)
			node.tt, node.ax, node.ay = inst.TextTransparency, name(inst.TextXAlignment), name(inst.TextYAlignment)
			node.wrap, node.cut = inst.TextWrapped, name(inst.TextTruncate)
		elseif class == "ImageLabel" and PICTURES[inst.Image] and inst.ImageTransparency < 1 then
			node.image, node.it = PICTURES[inst.Image], inst.ImageTransparency
		elseif class == "CanvasGroup" then
			node.gt = inst.GroupTransparency
		elseif class == "ViewportFrame" then
			local cam = inst:FindFirstChildOfClass("Camera")
			node.view = { cf = { cam.CFrame:GetComponents() }, fov = cam.FieldOfView, amb = rgb(inst.Ambient), light = rgb(inst.LightColor), dir = { inst.LightDirection.X, inst.LightDirection.Y, inst.LightDirection.Z }, parts = parts(inst) }
			return node
		end
	elseif class == "UICorner" then
		node.r = { inst.CornerRadius.Scale, inst.CornerRadius.Offset }
	elseif class == "UIStroke" then
		node.color, node.w, node.t = rgb(inst.Color), inst.Thickness, inst.Transparency
	elseif class == "UIGradient" then
		node.colors, node.alphas, node.rot = {}, {}, inst.Rotation
		for _, k in inst.Color.Keypoints do
			table.insert(node.colors, { k.Time, rgb(k.Value) })
		end
		for _, k in inst.Transparency.Keypoints do
			table.insert(node.alphas, { k.Time, k.Value })
		end
	elseif class == "UIScale" then
		node.scale = inst.Scale
	elseif class == "UIListLayout" then
		node.dir, node.gap, node.ha, node.va = name(inst.FillDirection), { inst.Padding.Scale, inst.Padding.Offset }, name(inst.HorizontalAlignment), name(inst.VerticalAlignment)
	elseif class == "UIGridLayout" then
		node.cell, node.gap = ud2(inst.CellSize), ud2(inst.CellPadding)
	elseif class == "UIPadding" then
		node.pad = { inst.PaddingLeft.Offset, inst.PaddingTop.Offset, inst.PaddingRight.Offset, inst.PaddingBottom.Offset }
	elseif class == "UISizeConstraint" then
		node.max = { math.min(inst.MaxSize.X, 1e6), math.min(inst.MaxSize.Y, 1e6) }
	end
	for _, child in inst:GetChildren() do
		if child:IsA("GuiObject") or string.sub(child.ClassName, 1, 2) == "UI" then
			local d = dump(child)
			if d then
				table.insert(node.kids, d)
			end
		end
	end
	return node
end

-- The harness' avatars are grey blocks: skin, a shirt, a face and hair, so that a picture says something
local SKIN, SHIRT, HAIR = { { 226, 172, 130 }, { 128, 84, 60 }, { 244, 204, 170 } }, { { 46, 108, 128 }, { 196, 148, 48 }, { 104, 62, 120 } }, { { 70, 42, 26 }, { 28, 24, 26 }, { 196, 142, 70 } }
local function dress(h, root)
	local env = h.env
	for _, rider in root:GetDescendants() do
		if rider.Name == "Rider" and not rider:FindFirstChild("FaceMark", true) then
			for _, p in rider:GetDescendants() do
				if p:IsA("BasePart") then
					local kind = p.Name
					local t = ((kind == "Head" or kind:find("Hand$")) and SKIN or (kind:find("Torso") or kind:find("Arm")) and SHIRT or HAIR)[rider.Parent.Name == "left" and 2 or rider.Parent.Name == "right" and 3 or 1]
					p.Color = env.Color3.fromRGB(t[1], t[2], t[3])
					if kind == "Head" then
						local s = p.Size
						for _, spot in { { -0.2, 0.08, 0.1, 0.2 }, { 0.2, 0.08, 0.1, 0.2 }, { 0, -0.24, 0.34, 0.07 } } do
							local e = env.Instance.new("Part")
							e.Name, e.Anchored, e.Color = "FaceMark", true, env.Color3.fromRGB(38, 26, 28)
							e.Size = env.Vector3.new(spot[3] * s.X, spot[4] * s.Y, 0.03)
							e.CFrame = p.CFrame * env.CFrame.new(spot[1] * s.X, spot[2] * s.Y, -s.Z / 2 - 0.01)
							e.Parent = p
						end
					end
				end
			end
		end
	end
end

local function shot(h, id, bg)
	local guis = {}
	for _, gui in h.gui:GetChildren() do
		if gui.ClassName == "ScreenGui" and gui.Enabled then
			local d = dump(gui)
			d.at = gui.DisplayOrder
			if h.glass then -- where this one lies on the glass
				local p, s = Env.rect(gui)
				p -= h.corner
				d.rect = { p.X, p.Y, s.X, s.Y }
			end
			table.insert(guis, d)
		end
	end
	table.sort(guis, function(a, b)
		return a.at < b.at
	end)
	-- the menu stands in a real 3D set: draw it behind the guis
	local set, world = h.workspace:FindFirstChild("HangarSet"), nil
	if set then
		dress(h, set)
		local lamps = {}
		for _, d in set:GetDescendants() do
			if d:IsA("Light") and d.Enabled then
				local cf = d.Parent.CFrame
				table.insert(lamps, { spot = d.ClassName == "SpotLight", c = { cf:GetComponents() }, k = rgb(d.Color), b = d.Brightness, r = d.Range, a = d.ClassName == "SpotLight" and d.Angle or 0, shadow = d.Shadows })
			end
		end
		local L = h.game:GetService("Lighting")
		local blur = L:FindFirstChildOfClass("DepthOfFieldEffect")
		-- smoke and sparks that came out in one go, about where they are by now
		local soft, dice, seed = {}, {}, 4
		function dice:NextNumber(from, to)
			seed = seed * 16807 % 2147483647
			return from + seed / 2147483647 * (to - from)
		end
		local function at(seq, t)
			local a = seq[1]
			for _, b in seq do
				if b.Time >= t then
					return a.Value + (b.Value - a.Value) * (b.Time > a.Time and (t - a.Time) / (b.Time - a.Time) or 0), a, b
				end
				a = b
			end
			return a.Value
		end
		for _, puff in Env.puffs do
			local e = puff.e
			for _ = 1, puff.n do
				local age = h.now - puff.at
				local life = dice:NextNumber(e.Lifetime.Min, e.Lifetime.Max)
				local dir = h.env.Vector3.new(dice:NextNumber(-1, 1), dice:NextNumber(-1, 1), dice:NextNumber(-1, 1)).Unit
				local far = dice:NextNumber(e.Speed.Min, e.Speed.Max) * (1 - math.exp(-e.Drag * 0.7 * age)) / (e.Drag * 0.7)
				if age < life then
					local p, k = puff.cf.Position + dir * far + e.Acceleration * (age * age / 2), age / life
					local c = e.Color.Keypoints
					local color = c[1].Value:Lerp(c[#c].Value, k)
					table.insert(soft, { p = { p.X, p.Y, p.Z }, z = at(e.Size.Keypoints, k), t = at(e.Transparency.Keypoints, k), k = rgb(color), glow = e.LightEmission > 0.5 })
				end
			end
		end
		world = { soft = soft, dof = blur and { blur.FocusDistance, blur.InFocusRadius, blur.FarIntensity } or nil, cf = { h.camera.CFrame:GetComponents() }, fov = h.camera.FieldOfView, parts = parts(set), lamps = lamps, amb = rgb(L.Ambient), exposure = L.ExposureCompensation }
	end
	fs.writeFile(`{OUT}/{id}.json`, serde.encode("json", { id = id, w = (h.glass or h.camera.ViewportSize).X, h = (h.glass or h.camera.ViewportSize).Y, notch = h.glass ~= nil, bg = bg, guis = guis, world = world }))
	print(id)
end

local function boot(size, touch, profile)
	Env.puffs = {}
	local h
	Env.seconds = function()
		return h and h.now or 0
	end
	h = Env.new({ quiet = false, touch = touch, size = size, profile = profile, notch = size == SIZES.notch and Env.NOTCH or nil })
	if LOGO then
		h.pictures(true)
		h.require("Shared/Config/Theme").Picture.letters = "rbxassetid://2"
	end
	if profile.selling then -- as it will be once the ids are filled in
		local Store = h.require("Shared/Config/Shop")
		for _, item in Store.Passes do
			item.id = 1
		end
	end
	h.avatars = true -- people as people: the grey figures of the harness, dressed in `dress`
	local real = h.game:GetService("Players")
	for _, name in { "GetHumanoidDescriptionFromUserIdAsync", "CreateHumanoidModelFromDescriptionAsync" } do
		h.services.Players[name] = function(_, ...)
			return real[name](real, ...)
		end
	end
	h.bootClient()
	h.track(h.state)
	h.C = function(name)
		return h.require("Client/Controllers/" .. name)
	end
	h.push()
	h.step(1 / 60, 40)
	return h
end

-- Puts planes in front of the camera without the server
local function fight(h, where)
	local env = h.env
	local v, CF = env.Vector3.new, env.CFrame
	h.sit()
	local Pilot = h.require("Client/Controllers/Pilot")
	local Remote = h.require("Client/Controllers/RemotePlanes")
	local W = where or CF.new()
	local cam = W * CF.lookAt(v(0, 57, 24), v(0, 50, -30))
	local at = (W * CF.new(0, 50, 0)).Position
	h.require("Client/Controllers/CameraRig").mode = function() end
	local poses = {
		[1] = { CF.new(0, 50, 0), 64 },
		[2] = { CF.new(38, 62, -100) * CF.Angles(0, 1.2, 0.4), 64 },
		[4] = { CF.new(-60, 44, -150) * CF.Angles(0, -0.8, 0), 60 },
		[7] = { CF.new(-26, 58, -46) * CF.Angles(0, 0.2, 0), 64 },
		[6] = { CF.new(90, 40, 60), 60 },
		[3] = { CF.new(-150, 60, 40), 60 },
	}
	for _, p in poses do
		p[1] = W * p[1]
	end
	Remote.pose = function(n)
		local p = poses[n]
		if p then
			return p[1], p[2]
		end
		return nil, 0
	end
	Remote.sees = function()
		return true
	end
	Pilot.alive = function()
		return h.slot(1):GetAttribute("Alive")
	end
	Pilot.state = { boost = 0.62, boosting = false, position = at, rollTime = 0, rollCooldown = h.rollCooldown or 0, speed = 64, bank = 0, stun = 0 }
	Pilot.slot = 1
	for n = 8, 12 do
		h.slot(n):SetAttribute("Alive", false)
	end
	local rs = h.renderSteps
	for key in rs do
		if key ~= "Hud" then
			rs[key] = nil
		end
	end
	h.camera.CFrame, h.camera.FieldOfView = cam, 72
	h.freeze = function()
		h.camera.CFrame, h.camera.FieldOfView = cam, 72
		Pilot.state = { boost = 0.62, boosting = false, position = at, rollTime = 0, rollCooldown = h.rollCooldown or 0, speed = 64, bank = 0, stun = 0 }
	end
	return poses
end

local function go(h, frames)
	skipFilms(h)
	for _ = 1, frames or 30 do
		h.freeze()
		h.step(1 / 60)
	end
end

local SCENES = {}
local function scene(id, bg, fn, profile)
	table.insert(SCENES, { id = id, bg = bg, fn = fn, profile = profile })
end

scene("loading", "house", function(h)
	h.gui:SetAttribute("UiReady", nil)
	h.loading(LOGO and "rbxassetid://1")
	h.step(1 / 60, 100)
end)
scene("home", "house", function() end)
-- as in the painted menu, previews/ui/menu3/option_A.png
scene("home-jet", "house", function() end, {
	parts = 1286, flying = "talon", nextLevel = 2, opStars = 4,
	owned = { sprout = true, dart = true, bumble = true, talon = true, loop = true, grizzly = true, comet = true, mallard = true, rocket = true, p_classic = true },
	equipped = { Plane = "talon", Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard", Missile = "rocket", Hat = "" },
	ops = { toystorm = { stars = 3, best = 171, level = 2, byLevel = { 3, 0, 0 }, fails = 0 }, rubberduck = { stars = 1, best = 171, level = 2, byLevel = { 1, 1, 0 }, fails = 0 } },
})
-- nobody who never flew sees this; a second visit after one mission does
local NEW_PROFILE = { flying = "sprout", parts = 220, level = 1, xp = 0, levelInto = 0, levelNeed = 180, owned = { sprout = true, rocket = true }, stats = { op = 1 }, goals = {}, dailyReady = false, ops = {}, opsWon = 0, opStars = 0, nextOp = "toystorm", equipped = { Plane = "sprout", Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard", Missile = "rocket", Hat = "" } }
scene("home-canget", "house", function() end, { parts = 740, owned = { sprout = true, dart = true, rocket = true, p_classic = true } })
scene("home-new", "house", function() end, NEW_PROFILE)
local function choose(id, poster, profile)
	scene(id, "house", function(h)
		h.C("Home").choose(poster, true)
		h.step(1 / 60, 40)
	end, profile)
end
choose("home-storm", "toystorm", { ops = { toystorm = { stars = 3, best = 171, level = 2, byLevel = { 3, 1, 0 }, fails = 0 } } })
choose("home-locked", "bigbones")
choose("home-battle", "battle")
scene("home-join", "house", function(h)
	h.state:SetAttribute("Mode", "Op")
	h.state.Op:SetAttribute("Id", "rubberduck")
	h.push()
	h.step(1 / 60, 20)
end)
scene("squad", "house", function(h)
	h.view.squad = { code = "KRBTM", members = { "SkyBiscuit", "Mia_Flies" } }
	h.push()
	h.click(h.find("Home", "FRIENDS"))
end)
local mission
local function play(h, where)
	h.C("Home").choose("battle", true)
	h.state:SetAttribute("Mode", "Battle")
	h.click(h.find("Home", "Play"))
	fight(h, where)
	go(h, 10)
end
-- in a mission, at step `n`
mission = function(h, id, n, values)
	local Ops = h.require("Shared/Config/Ops")
	local op = Ops.Operations[id]
	h.state:SetAttribute("Mode", "Op")
	h.state:SetAttribute("Map", op.map)
	for key, value in { Id = id, Level = 1, Step = n, Steps = #op.steps, Text = values.text or op.steps[n].text, Have = values.have or 0, Need = values.need or 0, At = h.env.Vector3.new(60, 58, -220), EndsAt = h.epoch + h.now + 163, Lives = 4, Share = values.share or 1, ShareKind = values.kind or "", Boss = values.boss or "" } do
		h.state.Op:SetAttribute(key, value)
	end
	h.view.ops, h.view.nextOp = { toystorm = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 }, rubberduck = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 } }, "bigbones"
	h.push()
	h.C("Home").choose(id, true)
	h.click(h.find("Home", "Play"))
	fight(h)
	h.C("Briefing").isOpen()
	go(h, 260)
end
-- in front of Blue's base in the living room, nose towards it
local function atTheirs(h)
	return h.env.CFrame.new(224, 0, -96) * h.env.CFrame.Angles(0, math.pi, 0)
end
local function power(h, batteries)
	local level = math.min(5, batteries // 10 + 1)
	h.slot(1):SetAttribute("Batteries", batteries)
	h.slot(1):SetAttribute("Power", level)
end
local function base(h, team, share)
	h.state:SetAttribute(team == 1 and "RedBase" or "BlueBase", share)
	h.state:SetAttribute("BaseHitAt" .. team, h.epoch + h.now)
end
local function job(h, values)
	for key, value in values do
		h.state.Job:SetAttribute(key, value)
	end
end
scene("hud", "fly", function(h)
	play(h)
	local s = h.slot(1)
	s:SetAttribute("Special", "rocket")
	s:SetAttribute("SpecialAmmo", 2)
	s:SetAttribute("Health", 71)
	s:SetAttribute("MaxHealth", 76)
	h.slot(2):SetAttribute("Health", 48)
	power(h, 17)
	h.receive("Game", "Down", { slot = 4, by = 7, weapon = "pellet" })
	h.receive("Game", "Down", { slot = 8, by = 1, weapon = "marble" })
	h.receive("Game", "Down", { slot = 9, by = 9, weapon = "" })
	h.require("Client/Controllers/Hud").hit(2, 7, 28, 4)
	h.receive("Game", "Reward", { reason = "down", amount = 4 })
	go(h, 6)
end)
-- things you did, small, big and several at once
local function mine(id, list, tutorial)
	scene("callout-" .. id, "fly", function(h)
		play(h)
		h.require("Client/Controllers/Hud").hit(2, 7, 49, 7)
		for _, e in list do
			h.receive("Game", e[1], e[2])
		end
		go(h, list[1][1] == "Down" and 64 or 14) -- a takedown bursts first
	end, tutorial and { tutorialDone = false })
end
mine("plate", { { "Down", { slot = 2, by = 1, weapon = "pellet" } } })
mine("double", { { "Down", { slot = 2, by = 1, weapon = "pellet" } }, { "Moment", { kind = "double", slot = 1, parts = 2 } } })
mine("triple", { { "Down", { slot = 2, by = 1, weapon = "pellet" } }, { "Moment", { kind = "payback", slot = 1, parts = 2 } }, { "Moment", { kind = "triple", slot = 1, parts = 4 } } }, true)
mine("storm", { { "Down", { slot = 2, by = 1, weapon = "pellet" } }, { "Moment", { kind = "storm", slot = 1, parts = 8 } } })
mine("slipped", { { "Moment", { kind = "slipped", slot = 1, parts = 0 } } })
mine("wing", { { "Down", { slot = 2, by = 1, weapon = "pellet" } }, { "Moment", { kind = "wingmates", slot = 1, other = 7, parts = 2 } } })
mine("secret", { { "Secret", { slot = 1, id = "chimney", count = 3, total = 6 } } })
mine("toy", { { "TargetDown", { n = 115, by = 1, how = "shot" } } })
mine("wrecker", { { "Moment", { kind = "wrecker", slot = 1, parts = 2 } } })
mine("other", { { "Moment", { kind = "storm", slot = 7, parts = 8 } }, { "PowerUp", { slot = 2, power = 5 } } })
-- the locked thing can be a plane or their base
scene("hud-locked", "fly", function(h)
	play(h, atTheirs(h))
	h.slot(1):SetAttribute("Special", "rocket")
	h.slot(1):SetAttribute("SpecialAmmo", 1)
	power(h, 24)
	h.C("Lock").slot = 102
	go(h, 12)
	h.C("Lock").slot = 102
	h.C("Hud").hit(102, 14, 126, 9)
	base(h, 2, 0.61)
	go(h, 5)
end)
scene("hud-locked-plane", "fly", function(h)
	play(h)
	h.C("Lock").slot = 2
	go(h, 30)
end)
scene("base-breaking", "fly", function(h)
	play(h, atTheirs(h))
	power(h, 33)
	base(h, 2, 0.31)
	go(h, 5)
	base(h, 2, 0.24)
	go(h, 14)
end)
scene("base-ours-breaking", "fly", function(h)
	play(h)
	power(h, 12)
	go(h, 5)
	base(h, 1, 0.22)
	go(h, 14)
end)
scene("pillows", "fly", function(h)
	play(h)
	power(h, 26)
	h.state:SetAttribute("RedBase", 0.41)
	h.state:SetAttribute("BlueBase", 0.68)
	go(h, 5)
	h.state:SetAttribute("Pillows", 1)
	go(h, 14)
end)
scene("pillows-quiet", "fly", function(h)
	play(h)
	h.state:SetAttribute("RedBase", 0.41)
	h.state:SetAttribute("Pillows", 1)
	go(h, 260)
end)
scene("power-up", "fly", function(h)
	play(h)
	h.slot(1):SetAttribute("Special", "rocket")
	h.slot(1):SetAttribute("SpecialAmmo", 2)
	power(h, 19)
	go(h, 5)
	power(h, 22)
	h.receive("Game", "PowerUp", { slot = 1, power = 3 })
	go(h, 9)
end)
-- a shot-down plane costs their base: the little fort on its way up
scene("base-chip", "fly", function(h)
	play(h)
	h.measure()
	h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet", pos = h.env.Vector3.new(38, 62, -100) })
	go(h, 8)
end)
-- Team jobs. You are 1, Red; 7 is a friend, 2 one of them
local function working(id, values, after, where)
	scene(id, "fly", function(h)
		play(h, where and where(h))
		power(h, 14)
		local now = h.epoch + h.now
		job(h, { State = "on", StartsAt = now - 14, EndsAt = now + 24 })
		job(h, values)
		h.C("Things").up = function()
			return true
		end
		if after then
			after(h, now)
		end
		go(h, 20)
	end)
end
local function coming(id, values, event)
	scene(id, "fly", function(h)
		play(h)
		job(h, values)
		job(h, { State = "coming", StartsAt = h.epoch + h.now + 2.8 })
		h.receive("Game", "Job", event)
		go(h, 14)
	end)
end
coming("job-coming", { Kind = "bomber", Owner = 1 }, { kind = "bomber", state = "coming", owner = 1 })
coming("job-coming-boats", { Kind = "boats", Owner = 0 }, { kind = "boats", state = "coming", owner = 0 })
working("job-guard", { Kind = "bomber", Owner = 1, Share = 0.72 })
working("job-stop", { Kind = "toaster", Owner = 2, Share = 0.58, Blue = 2 })
working("job-carry", { Kind = "plan", Owner = 0, Carrier1 = 1 })
working("job-carry-firework", { Kind = "train", Owner = 0, Carrier1 = 1 })
working("job-thief", { Kind = "plan", Owner = 0, Carrier2 = 2 })
working("job-friend", { Kind = "jar", Owner = 0, Share = 0, Carrier1 = 7 })
working("job-jar", { Kind = "jar", Owner = 0, Share = 0.4 })
working("job-boats", { Kind = "boats", Owner = 0, Red = 2, Blue = 1 })
working("job-train", { Kind = "train", Owner = 0 }, function(h, now)
	for key, value in { Active = true, HasPrize = true, StartedAt = now - 14, OpensAt = now - 6 } do
		h.state.Train:SetAttribute(key, value)
	end
end)
local function over(id, event, after)
	scene(id, "fly", function(h)
		play(h)
		power(h, 14)
		h.receive("Game", "Job", event)
		if after then
			after(h)
		end
		go(h, 9)
	end)
end
over("job-won", { kind = "plan", state = "end", owner = 0, winner = 1, helpers = { 1, 7 } }, function(h)
	base(h, 2, 0.56)
end)
over("job-won-boats", { kind = "boats", state = "end", owner = 0, winner = 1, helpers = { 7 } })
over("job-lost", { kind = "train", state = "end", owner = 0, winner = 2, helpers = { 2 } }, function(h)
	base(h, 1, 0.74)
end)
-- the way to the goal leads through a door first
local function door(id, turn)
	working(id, { Kind = "bomber", Owner = 1 }, function(h)
		h.C("Things").way = function()
			return h.require("Shared/Layout").Openings[1].position
		end
	end, function(h)
		local at = h.require("Shared/Layout").Openings[1].position
		return h.env.CFrame.new(at.X + 150, 0, at.Z) * h.env.CFrame.Angles(0, math.rad(turn), 0)
	end)
end
door("way-door", 90)
door("way-door-side", 0)
scene("job-hint", "fly", function(h)
	play(h)
	job(h, { Kind = "bomber", State = "on", Owner = 1, StartsAt = h.epoch + h.now - 1, EndsAt = h.epoch + h.now + 31 })
	go(h, 20)
end, { settings = { HintLock = true, HintMissile = true, HintBoost = true, HintBattery = true, HintRoll = true } })
scene("last-ten", "fly", function(h)
	play(h)
	h.state:SetAttribute("Phase", "Finale")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 7.5)
	h.state:SetAttribute("RedBase", 0.34)
	h.state:SetAttribute("BlueBase", 0.29)
	go(h, 12)
end)
scene("hud-quiet", "fly", function(h)
	play(h)
	go(h, 200)
end)
scene("start", "fly", function(h)
	play(h)
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 268)
	h.state:SetAttribute("RedBase", 1)
	h.state:SetAttribute("BlueBase", 1)
	h.receive("Game", "Phase", { phase = "Playing" })
	go(h, 20)
end)
scene("locked-on", "fly", function(h)
	play(h)
	h.slot(1):SetAttribute("Special", "rocket")
	h.slot(1):SetAttribute("SpecialAmmo", 1)
	local ctx = h.C
	ctx("Input").setThrottle(-0.7)
	ctx("Lock").slot = 2
	go(h, 20)
	ctx("Lock").slot = 2
	go(h, 1)
end)
scene("hud-hurt", "fly", function(h)
	play(h)
	local s = h.slot(1)
	s:SetAttribute("Special", "marble")
	s:SetAttribute("SpecialAmmo", 3)
	s:SetAttribute("Health", 19)
	h.receive("Game", "Shot", { slot = 6, weapon = "rocket", target = 1, id = 5 })
	h.receive("Game", "Hit", { slot = 1, by = 6, damage = 7, pos = h.env.Vector3.new(0, 50, 0) })
	go(h, 8)
end)
-- Fights (docs/FIGHT.md). The fields of Threat are set again before every frame, whatever the module works out
local function fighting(id, threat, fn, frames, profile)
	scene("fight-" .. id, "fly", function(h)
		play(h)
		power(h, 14)
		job(h, { Kind = "bomber", State = "on", Owner = 1, StartsAt = h.epoch + h.now - 14, EndsAt = h.epoch + h.now + 24, Share = 0.72 })
		local extra = fn and fn(h) or {}
		local freeze = h.freeze
		h.freeze = function()
			freeze()
			local T = h.C("Threat")
			T.behind, T.missile, T.rollNow, T.fighting, T.losing, T.slowDown = nil, nil, false, true, 0, false
			for key, value in threat do
				T[key] = value
			end
			for key, value in extra do
				h.C("Pilot").state[key] = value
			end
			if h.locked then
				h.C("Lock").slot = h.locked
			end
		end
		go(h, frames or 20)
	end, profile)
end
fighting("behind", { behind = 6 })
fighting("behind-brake", { behind = 6, brakeNow = true })
fighting("behind-left", { behind = 3, losing = 0.75 }, function(h)
	h.C("Input").brakeCooldown = function()
		return 1.8
	end
end)
fighting("missile", { missile = 130, behind = 6 })
fighting("roll", { missile = 38, rollNow = true })
fighting("roll-cooling", { missile = 38, rollNow = true }, function()
	return { rollCooldown = 1.4 }
end)
fighting("brake-cooling", {}, function(h)
	h.C("Input").brakeCooldown = function()
		return 1.2
	end
end)
fighting("slow", { slowDown = true }, function(h)
	h.locked = 2
	h.slot(2):SetAttribute("Health", 40)
	h.C("Hud").hit(2, 10, 60, 6)
end)
fighting("pop", {}, function(h)
	h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet", pos = h.env.Vector3.new(38, 62, -100) })
	h.slot(2):SetAttribute("Alive", false)
end, 34)
-- everything at once, as in a real fight: the burst, then the line
for name, frames in { burst = 30, line = 62 } do
	fighting("pileup-" .. name, {}, function(h)
		local pos = h.env.Vector3.new(38, 62, -100)
		h.C("Hud").hit(2, 10, 90, 8)
		h.receive("Game", "Down", { slot = 4, by = 7, weapon = "pellet" })
		h.receive("Game", "Down", { slot = 9, by = 3, weapon = "rocket" })
		h.receive("Game", "Down", { slot = 2, by = 1, weapon = "pellet", pos = pos })
		h.slot(2):SetAttribute("Alive", false)
		h.receive("Game", "Reward", { reason = "down", amount = 4 })
		h.receive("Game", "Job", { kind = "bomber", state = "coming", owner = 1 })
		h.receive("Game", "Streak", { slot = 7, count = 3 })
	end, frames)
end
fighting("overshot", {}, function(h)
	h.receive("Game", "Moment", { kind = "overshot", slot = 1, parts = 0 })
end, 34)
fighting("lost", {}, function(h)
	h.receive("Game", "Moment", { kind = "lost", slot = 1, parts = 0 })
end, 34)
fighting("slipped", {}, function(h)
	h.receive("Game", "Moment", { kind = "slipped", slot = 1, parts = 0 })
end, 34)
local NEW = { settings = { HintLock = true, HintMissile = true, HintBoost = true, HintBattery = true, HintJob = true } }
fighting("hint-roll", { missile = 90 }, nil, 20, NEW)
fighting("hint-brake", { behind = 6 }, nil, 20, NEW)
fighting("over", { fighting = false }, nil, 90)
scene("finale", "fly", function(h)
	play(h)
	h.state:SetAttribute("Phase", "Finale")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 58)
	h.receive("Game", "Phase", { phase = "Finale" })
	go(h, 20)
end)
scene("last-minute", "fly", function(h)
	play(h)
	power(h, 38)
	h.state:SetAttribute("Phase", "Finale")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 41)
	h.state:SetAttribute("BlueBase", 0.38)
	go(h, 20)
end)
scene("warmup", "fly", function(h)
	play(h)
	h.state:SetAttribute("Phase", "Warmup")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 5.4)
	go(h, 10)
end)
scene("down", "fly", function(h)
	play(h)
	h.receive("Game", "Down", { slot = 1, by = 2, weapon = "rocket", dealt = 62, pos = h.env.Vector3.new(-100, 50, 0) })
	h.slot(1):SetAttribute("Alive", false)
	h.slot(1):SetAttribute("RespawnAt", h.epoch + h.now + 2.4)
	go(h, 100)
	h.slot(1):SetAttribute("RespawnAt", h.epoch + h.now + 2.4)
	go(h, 2)
end)
for _, id in { "steer", "fire" } do
	scene("tutorial-" .. id, "fly", function(h)
		mission(h, "toystorm", 1, { text = "Break the lights!", need = 3, have = 0 })
		skipFilms(h)
		go(h, 240)
		h.state.Op:SetAttribute("First", true)
		h.receive("Game", "Op", { state = "beat", id = id, text = "" })
		go(h, 30)
	end, { tutorialDone = false, level = 1, stats = {}, ops = {}, seen = { opening = true, trail = true, toystorm = true } })
end
-- the very first flight, button by button
for name, step in { first = 1, boost = 2, missile = 3 } do
	scene("first-" .. name, "fly", function(h)
		h.state.Op:SetAttribute("First", true)
		mission(h, "toystorm", 1, { text = "Break the lights!", need = 3, have = 0 })
		h.state.Op:SetAttribute("First", true)
		go(h, 60)
		h.receive("Game", "Op", { state = "beat", id = "steer", text = "Drag to steer" })
		go(h, 60)
		if step >= 2 then
			go(h, 240)
			h.state.Op:SetAttribute("Step", 2)
			h.state.Op:SetAttribute("Text", h.require("Shared/Config/Ops").Operations.toystorm.steps[2].text)
			go(h, 150)
		end
		if step >= 3 then
			go(h, 240)
			h.slot(1):SetAttribute("Special", "rocket")
			h.slot(1):SetAttribute("SpecialAmmo", 2)
			h.receive("Game", "Op", { state = "beat", id = "missile", text = "Tap MISSILE!" })
			go(h, 30)
		end
	end, { tutorialDone = false, level = 1, stats = {}, settings = {}, ops = {}, seen = { opening = true, trail = true, toystorm = true } })
end
scene("hint", "fly", function(h)
	play(h)
	h.C("Lock").ready = function()
		return 2
	end
	go(h, 60)
end, { level = 1, settings = {} })
-- how it ended: `at` seconds in
local function results(h, kind, data, at)
	h.sit()
	h.view.ops, h.view.nextOp = { toystorm = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 }, rubberduck = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 } }, "bigbones"
	h.push()
	h.state:SetAttribute("Map", data.id and h.require("Shared/Config/Ops").Operations[data.id].map or "House")
	h.C("Home").choose(data.id or "battle", true)
	h.state:SetAttribute("Mode", if data.id then "Op" else "Battle")
	h.click(h.find("Home", "Play"))
	h.step(1 / 60, 10)
	skipFilms(h)
	h.step(1 / 60, 5)
	local rows = {}
	for i = 1, 12 do
		table.insert(rows, { slot = i, name = h.slot(i):GetAttribute("Name"), bot = i ~= 1 and i ~= 7 and not (data.full and i <= 5), team = i % 2 == 1 and 1 or 2, plane = ({ "dart", "comet", "bumble" })[i % 3 + 1], kills = 13 - i, deaths = 3, assists = i % 4, base = (14 - i) * 0.6, smashed = (i * 5) % 19, toys = i % 4, jobs = 0, power = 3, score = 1650 - i * 110, damage = 700 - i * 30, parts = 40 })
	end
	if data.id then
		rows = { rows[1], rows[3], rows[7] }
	end
	local out = { winner = 1, red = 58, blue = 31, ko = false, rows = rows, mvp = 1, titles = { ["1"] = "Rocket dodger", ["3"] = "Best shot", ["7"] = "Great helper" }, rewards = {
		rows = {}, parts = 208, xp = 255, levelBefore = 6, levelAfter = 7, before = { into = 400, need = 490 }, after = { into = 165, need = 552 },
	}, unlocks = {} }
	for key, value in data do
		out[key] = value
	end
	if data.id == "bigbones" or data.id == "rubberduck" then
		for n = 301, 330 do -- the boss is theirs
			local info = h.require("Shared/OpRules").info(n)
			if info and (info.def.id == "cannon" or string.find(info.def.id, "collar")) then
				h.receive("Game", "TargetDown", { n = n, by = 1, how = "shot", pos = h.env.Vector3.zero })
			end
		end
	end
	h.receive("Game", kind, out)
	h.view.parts = 286 + 208
	h.push()
	h.step(1 / 60, math.floor(at * 60))
end
local WON = { id = "rubberduck", level = 1, success = true, reason = "done", seconds = 201, stars = 2, got = { done = true, quick = true, third = false }, wasStars = 0, best = 201, closeness = 1, nextId = "bigbones", nextLevel = 1, unlocks = { { kind = "op", id = "bigbones" } } }
local LOST = { id = "bigbones", level = 1, success = false, reason = "planes", seconds = 188, stars = 0, wasStars = 0, best = 0, closeness = 0.88, bossLeft = 0.12, nextId = "bigbones", nextLevel = 1 }
for name, at in { ["1-outcome"] = 1.2, ["2-stars"] = 3.7, ["3-best"] = 5.6, ["4-praise"] = 7.6, ["5-coins"] = 9.6, ["6-next"] = 12.5 } do
	scene("won-" .. name, "fly", function(h)
		results(h, "OpResults", WON, at)
	end)
end
-- what comes once: a jet to try, and the battle
for name, at in { ["offer"] = 9.6, ["offer-next"] = 12.5 } do
	scene("won-" .. name, "fly", function(h)
		h.view.tried = {}
		results(h, "OpResults", WON, at)
	end)
end
scene("won-battle", "fly", function(h)
	local data = table.clone(WON)
	data.id, data.nextId, data.unlocks = "bigbones", "toystorm", {}
	results(h, "OpResults", data, 1)
	h.view.ops.bigbones = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 }
	h.push()
	h.step(1 / 60, 690)
end)
for name, at in { ["1-outcome"] = 1.6, ["5-coins"] = 5.2, ["6-next"] = 10 } do
	scene("failed-" .. name, "fly", function(h)
		results(h, "OpResults", LOST, at)
	end)
end
scene("won-best-friend", "fly", function(h)
	local data = table.clone(WON)
	data.mvp, data.full = 3, true
	results(h, "OpResults", data, 5.6)
end)
for name, at in { ["1-outcome"] = 1.2, ["3-best"] = 5.6, ["6-next"] = 12.5 } do
	scene("battle-" .. name, "fly", function(h)
		results(h, "Results", { full = true }, at)
	end)
end
scene("battle-lost", "fly", function(h)
	results(h, "Results", { winner = 2, red = 0, blue = 41, ko = true, full = true }, 1.2)
end)
-- the hangar
local function hangar(id, page, what, change, frames)
	scene(id, "house", function(h)
		h.C("Hangar").open(page, what)
		h.step(1 / 60, frames or 70)
	end, change)
end
hangar("hangar", "planes")
hangar("hangar-buy", "planes", "loop", { parts = 9000 })
hangar("hangar-save", "planes", "comet")
hangar("hangar-stars", "planes", "mallard")
hangar("missiles", "missiles", nil, nil, 100)
hangar("missiles-duck", "missiles", "duck", nil, 130)
hangar("missiles-swarm", "missiles", "swarm", { parts = 9000 }, 130)
hangar("missiles-pickle", "missiles", "pickle", nil, 130)
hangar("missiles-past", "missiles", "rocket", nil, 205)
hangar("missiles-burst", "missiles", "rocket", nil, 259)
hangar("looks", "looks")
hangar("looks-trail", "looks", "Trail")
hangar("looks-burst", "looks", "Burst")
scene("pick", "house", function(h)
	h.require("Client/PickCard").open()
	h.step(1 / 60, 40)
end, { picks = 1, pickOffer = { "p_sky", "t_sunset" } })
scene("goals", "house", function(h)
	h.C("Goals").open()
	h.step(1 / 60, 10)
end)
scene("goals-new", "house", function(h)
	h.C("Goals").open()
	h.step(1 / 60, 10)
end, { stats = { op = 2 }, dailyReady = false })
scene("secrets", "house", function(h)
	h.C("Goals").open("secrets")
	h.step(1 / 60, 10)
end)
scene("settings", "house", function(h)
	h.click(h.find("Home", "Settings"))
	h.step(1 / 60, 10)
end)

-- missions
for name, id in { storm = "toystorm", duck = "rubberduck", bones = "bigbones" } do
	scene("brief-" .. name, "house", function(h)
		h.sit()
		h.C("Home").choose(id, true)
		h.state:SetAttribute("MapReady", false)
		h.click(h.find("Home", "Play"))
		h.step(1 / 60, 3)
		skipFilms(h)
		h.step(1 / 60, 110)
	end, { nextOp = "bigbones", ops = { toystorm = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 }, rubberduck = { stars = 2, best = 1, level = 1, byLevel = { 2, 0, 0 }, fails = 0 } } })
end
scene("brief-twist", "house", function(h)
	local Ops = h.require("Shared/Config/Ops")
	local id = Ops.Twists[1].id
	h.sit()
	h.C("Home").choose("rubberduck", true)
	h.state:SetAttribute("MapReady", false)
	h.click(h.find("Home", "Play"))
	h.step(1 / 60, 3)
	skipFilms(h)
	h.state.Op:SetAttribute("Twist", id)
	h.step(1 / 60, 60)
end)
local function flying(id, op, step, values, after, frames)
	scene(id, "fly", function(h)
		mission(h, op, step, values)
		if after then
			after(h)
		end
		go(h, frames or 30)
	end)
end
flying("op-step", "toystorm", 1, { need = 3, have = 1 })
flying("op-guard", "rubberduck", 2, { share = 0.62, kind = "guard" })
flying("op-boss", "bigbones", 3, { share = 0.41, kind = "boss", boss = "Rexy" }, function(h)
	h.state.Op:SetAttribute("Open", true)
	h.receive("Game", "Op", { state = "line", text = "My beautiful bones!", mood = "cross" })
end)
flying("op-boss-shut", "bigbones", 3, { share = 0.41, kind = "boss", boss = "Rexy" }, function(h)
	h.state.Op:SetAttribute("Open", false)
end)
flying("op-hold", "rubberduck", 1, { share = 0.35, kind = "hold", boss = "The mast" }, function(h)
	h.receive("Game", "Op", { state = "hold", name = "The mast" })
end, 45)
flying("op-boss-comes", "bigbones", 3, { share = 1, kind = "boss", boss = "Rexy" }, function(h)
	h.receive("Game", "Op", { state = "boss", name = "Rexy" })
end, 45)
flying("op-stepdone", "toystorm", 1, { need = 3, have = 3 }, function(h)
	h.receive("Game", "Op", { state = "stepDone", step = 1 })
end, 20)
flying("op-calls", "rubberduck", 1, { need = 4, have = 2 }, function(h)
	h.receive("Game", "Call", { slot = 7, id = "help" })
	h.click(h.find("Mission", "Calls"))
end)
flying("op-roll", "bigbones", 2, { need = 2, have = 1 }, function(h)
	local freeze = h.freeze
	h.freeze = function()
		freeze()
		local T = h.C("Threat")
		T.behind, T.missile, T.rollNow, T.fighting, T.losing, T.slowDown = nil, 38, true, true, 0, false
	end
end)

scene("set", "house", function(h)
	local Set, Avatars = h.require("Client/HangarSet"), h.require("Client/Avatars")
	for _, gui in h.gui:GetChildren() do
		gui.Enabled = false
	end
	Set.plane(Avatars.build("comet", { paint = "p_classic", decal = "d_star", trail = "", burst = "", propeller = "r_standard", team = 1, mastery = 0 }, 101), "a")
	Set.show(true)
	h.renderSteps.CameraRig = nil
	h.step(1 / 60, 30)
end)

scene("menu-b", "house", function(h) -- the other direction: a cinema wall. Not used, kept to compare
	local Posters, UiKit, Bold = h.require("Client/Posters"), h.require("Client/UiKit"), h.require("Client/Bold")
	local U, V2, rgb = h.env.UDim2, h.env.Vector2.new, h.env.Color3.fromRGB
	local s = UiKit.screen("MenuB", 60)
	local w, t = s.width, s.height
	local bg = UiKit.new("Frame", { Size = U.fromScale(1, 1), BackgroundColor3 = rgb(255, 82, 58) }, s.root)
	for i = 0, 7 do
		UiKit.new("Frame", { AnchorPoint = V2(0.5, 0.5), Position = U.fromScale(0.5, 0.46), Size = U.fromOffset(1800, 70), Rotation = i * 22.5, BackgroundColor3 = rgb(255, 128, 52) }, bg)
	end
	local k = t / 720
	for i, spec in { { "toystorm", -330, -7 }, { "bigbones", 330, 8 }, { "rubberduck", 0, 0 } } do
		local mid = i == 3
		local p = Posters.new(spec[1], { AnchorPoint = V2(0.5, 0.5), Position = U.new(0.5, spec[2] * k, 0.42, 0), Size = U.fromOffset((mid and 380 or 280) * k, (mid and 500 or 380) * k), Rotation = spec[3], ZIndex = mid and 6 or 4 }, s.root, { dark = i == 2 })
		if mid then
			Bold.words("RUBBER", 100 * k, { Position = U.new(0, 0, 0.6, 0), ZIndex = 4 }, p.inner, nil, "Center")
			Bold.words("DUCK", 100 * k, { Position = U.new(0, 0, 0.76, 0), ZIndex = 4 }, p.inner, Bold.go, "Center")
		end
	end
	UiKit.view({ AnchorPoint = V2(0.5, 1), Position = U.new(0.19, 0, 1, 10), Size = U.fromOffset(430 * k, 330 * k), ZIndex = 9 }, h.require("Shared/PlaneModel").build("comet", { paint = "p_classic", decal = "d_star", trail = "", burst = "", propeller = "", team = 1 }), { yaw = 140, tilt = 10, margin = 1 }, s.root)
	Bold.button({ text = "PLAY", size = 100 * k, kind = "go", props = { AnchorPoint = V2(0.5, 1), Position = U.new(0.5, 0, 1, -22 * k), Size = U.fromOffset(400 * k, 118 * k), ZIndex = 10 } }, s.root)
	for i, name in { "HANGAR", "MISSILES", "FRIENDS" } do
		Bold.button({ text = name, size = 26 * k, props = { AnchorPoint = V2(1, 1), Position = U.new(1, -24, 1, -(20 + (3 - i) * 66) * k), Size = U.fromOffset(220 * k, 52 * k), ZIndex = 10 } }, s.root)
	end
	Bold.purse({ AnchorPoint = V2(1, 0), Position = U.new(1, -20, 0, 14), ZIndex = 9 }, s.root)
	h.push()
	h.step(1 / 60, 3)
end)
scene("posters", "house", function(h)
	local Posters = h.require("Client/Posters")
	local UiKit = h.require("Client/UiKit")
	local s = UiKit.screen("Posters", 60)
	UiKit.new("Frame", { Size = h.env.UDim2.fromScale(1, 1), BackgroundColor3 = h.env.Color3.fromRGB(20, 22, 28) }, s.root)
	for i, id in { "toystorm", "rubberduck", "bigbones", "battle" } do
		Posters.new(id, { Position = h.env.UDim2.fromOffset(20 + (i - 1) * 316, 20), Size = h.env.UDim2.fromOffset(292, 400), ZIndex = 5 }, s.root)
		if i < 4 then Posters.new(id, { Position = h.env.UDim2.fromOffset(20 + (i - 1) * 216, 440), Size = h.env.UDim2.fromOffset(190, 260), ZIndex = 5 }, s.root, { dark = true }) end
	end
	h.step(1 / 60, 3)
end)

for sizeName, size in SIZES do
	for _, s in SCENES do
		local id = s.id .. "@" .. sizeName
		if not FILTER or string.find(id, FILTER) then
			local touch = sizeName ~= "desk" and sizeName ~= "wide" and sizeName ~= "mac"
			local h = boot(size, touch, Env.profile(s.profile))
			s.fn(h)
			shot(h, id, s.bg)
		end
	end
end
