--!nocheck
-- lune run tools/ui/shoot.luau <out folder> [filter]
-- Boots the real client, puts it in one situation after another and writes every visible screen as JSON for render.mjs.
local Env = require("./env")
local H = require("../harness")
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local OUT, FILTER = process.args[1], process.args[2]
local SIZES = { desk = { 1280, 720 }, phone = { 844, 390 }, small = { 667, 375 } }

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

local function shot(h, id, bg)
	local guis = {}
	for _, gui in h.gui:GetChildren() do
		if gui.ClassName == "ScreenGui" and gui.Enabled then
			local d = dump(gui)
			d.at = gui.DisplayOrder
			table.insert(guis, d)
		end
	end
	table.sort(guis, function(a, b)
		return a.at < b.at
	end)
	fs.writeFile(`{OUT}/{id}.json`, serde.encode("json", { id = id, w = h.camera.ViewportSize.X, h = h.camera.ViewportSize.Y, bg = bg, guis = guis }))
	print(id)
end

local function boot(size, touch, profile)
	local h = Env.new({ quiet = false, touch = touch, size = size, profile = profile })
	h.bootClient()
	h.track(h.state)
	h.push()
	h.step(1 / 60, 40)
	return h
end

-- Puts planes in front of the camera without the server
local function fight(h)
	local env = h.env
	local v, CF = env.Vector3.new, env.CFrame
	h.sit()
	local Pilot = h.require("Client/Controllers/Pilot")
	local Remote = h.require("Client/Controllers/RemotePlanes")
	local cam = CF.lookAt(v(0, 57, 24), v(0, 50, -30))
	h.require("Client/Controllers/CameraRig").mode = function() end
	local poses = {
		[1] = { CF.new(0, 50, 0), 64 },
		[2] = { CF.new(38, 62, -100) * CF.Angles(0, 1.2, 0.4), 64 },
		[4] = { CF.new(-60, 44, -150) * CF.Angles(0, -0.8, 0), 60 },
		[7] = { CF.new(-26, 58, -46) * CF.Angles(0, 0.2, 0), 64 },
		[6] = { CF.new(90, 40, 60), 60 },
		[3] = { CF.new(-150, 60, 40), 60 },
	}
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
	Pilot.state = { boost = 0.62, boosting = false, position = v(0, 50, 0) }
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
		Pilot.state = { boost = 0.62, boosting = false, position = v(0, 50, 0) }
	end
	return poses
end

local function go(h, frames)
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
	h.loading()
	h.step(1 / 60, 100)
end)
scene("home", "house", function() end)
scene("home-new", "house", function() end, { parts = 0, level = 1, xp = 0, levelInto = 0, levelNeed = 180, kits = {}, owned = { sprout = true }, stats = {}, goals = {}, dailyReady = false, tutorialDone = false, equipped = { Plane = "sprout", Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard" } })
scene("squad", "house", function(h)
	h.view.squad = { code = "KRBTM", members = { "SkyBiscuit", "Mia_Flies" } }
	h.push()
	h.click(h.find("Home", "SQUAD"))
end)
local function play(h)
	h.click(h.find("Home", "Fly"))
	fight(h)
	go(h, 10)
end
scene("hud", "fly", function(h)
	play(h)
	local s = h.slot(1)
	s:SetAttribute("Special", "rocket")
	s:SetAttribute("SpecialAmmo", 2)
	s:SetAttribute("Health", 71)
	s:SetAttribute("MaxHealth", 76)
	h.slot(2):SetAttribute("Health", 48)
	local rooms = h.state.Rooms
	rooms.Hallway:SetAttribute("Progress", -0.5)
	rooms.Hallway:SetAttribute("Contested", true)
	h.receive("Game", "Down", { slot = 4, by = 7, weapon = "pellet" })
	h.receive("Game", "Down", { slot = 8, by = 1, weapon = "marble" })
	h.receive("Game", "Down", { slot = 9, by = 9, weapon = "" })
	h.receive("Game", "Hit", { slot = 2, by = 1, damage = 7, pos = h.env.Vector3.new(36, 62, -100) })
	h.receive("Game", "Reward", { reason = "down", amount = 4 })
	go(h, 6)
end)
scene("hud-quiet", "fly", function(h)
	play(h)
	go(h, 200)
end)
scene("hud-hurt", "fly", function(h)
	play(h)
	local s = h.slot(1)
	s:SetAttribute("Special", "marble")
	s:SetAttribute("SpecialAmmo", 3)
	s:SetAttribute("Health", 19)
	h.receive("Game", "Shot", { slot = 6, weapon = "rocket", target = 1, id = 5 })
	h.receive("Game", "Hit", { slot = 1, by = 6, damage = 7, pos = h.env.Vector3.new(0, 50, 0) })
	h.receive("Game", "Capture", { room = "Hallway", team = 2, slots = { 2 } })
	h.state.Rooms.Hallway:SetAttribute("Owner", 2)
	h.state.Rooms.Hallway:SetAttribute("Progress", 1)
	go(h, 8)
end)
scene("finale", "fly", function(h)
	play(h)
	h.state:SetAttribute("Phase", "Finale")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 58)
	h.receive("Game", "Phase", { phase = "Finale" })
	h.slot(1):SetAttribute("Special", "firework")
	h.slot(1):SetAttribute("SpecialAmmo", 1)
	go(h, 20)
end)
scene("down", "fly", function(h)
	play(h)
	h.receive("Game", "Down", { slot = 1, by = 2, weapon = "rocket", pos = h.env.Vector3.new(-100, 50, 0) })
	h.slot(1):SetAttribute("Alive", false)
	h.slot(1):SetAttribute("RespawnAt", h.epoch + h.now + 2.4)
	go(h, 100)
	h.slot(1):SetAttribute("RespawnAt", h.epoch + h.now + 2.4)
	go(h, 2)
end)
scene("tutorial", "fly", function(h)
	play(h)
	go(h, 20)
	for _ = 1, 40 do
		h.freeze()
		h.step(1 / 60)
	end
end, { tutorialDone = false })
local function results(h, winner)
	h.sit()
	h.click(h.find("Home", "Fly"))
	h.step(1 / 60, 10)
	h.state:SetAttribute("Phase", "Results")
	h.state:SetAttribute("EndsAt", h.epoch + h.now + 18)
	local rows = {}
	for i = 1, 12 do
		table.insert(rows, { slot = i, name = h.slot(i):GetAttribute("Name"), bot = i ~= 1 and i ~= 7, team = i % 2 == 1 and 1 or 2, plane = "dart", kills = 13 - i, deaths = 3, assists = i % 4, captures = i % 5, score = 1650 - i * 110 })
	end
	h.receive("Game", "Results", { winner = winner, red = 612, blue = 548, rows = rows, mvp = 1, rewards = {
		rows = { { reason = "actions", parts = 58, xp = 120 }, { reason = "finish", parts = 30, xp = 70 }, { reason = "win", parts = 30, xp = 40 }, { reason = "mvp", parts = 15, xp = 25 }, { reason = "firstWin", parts = 50, xp = 0 }, { reason = "level", parts = 25, xp = 0 } },
		parts = 208, xp = 255, levelBefore = 6, levelAfter = 7, before = { into = 400, need = 490 }, after = { into = 165, need = 552 },
	} })
end
scene("results", "fly", function(h)
	results(h, 1)
	h.step(1 / 60, 300)
end)
scene("results-all", "fly", function(h)
	results(h, 2)
	h.step(1 / 60, 500)
end)
scene("workbench", "house", function(h)
	h.click(h.find("Home", "WORKBENCH"))
	h.step(1 / 60, 20)
end)
scene("workbench-owned", "house", function(h)
	h.click(h.find("Home", "WORKBENCH"))
	h.click(h.find("Workbench", "sprout"))
	h.step(1 / 60, 20)
end)
scene("kit-done", "house", function(h)
	h.view.kits = { dart = 8, bumble = 7 }
	h.view.parts = 900
	h.push()
	h.click(h.find("Home", "WORKBENCH"))
	h.click(h.find("Workbench", "Build"))
	h.view.owned.bumble = true
	h.push()
	h.step(1 / 60, 130)
end)
scene("shop", "house", function(h)
	h.click(h.find("Home", "PAINT SHOP"))
	h.step(1 / 60, 20)
	h.click(h.find("Looks", "p_lemon"))
	h.step(1 / 60, 2)
end)
scene("shop-trail", "house", function(h)
	h.click(h.find("Home", "PAINT SHOP"))
	h.click(h.find("Looks", "Trail"))
	h.click(h.find("Looks", "t_sunset"))
	h.step(1 / 60, 10)
end)
scene("shop-burst", "house", function(h)
	h.click(h.find("Home", "PAINT SHOP"))
	h.click(h.find("Looks", "Burst"))
	h.click(h.find("Looks", "b_confetti"))
	h.step(1 / 60, 30)
end)
scene("shop-prop", "house", function(h)
	h.click(h.find("Home", "PAINT SHOP"))
	h.click(h.find("Looks", "Propeller"))
	h.step(1 / 60, 30)
end)
scene("shop-sticker", "house", function(h)
	h.click(h.find("Home", "PAINT SHOP"))
	h.click(h.find("Looks", "Decal"))
	h.step(1 / 60, 30)
end)
scene("goals", "house", function(h)
	h.click(h.find("Home", "GOALS"))
	h.step(1 / 60, 10)
end)
scene("settings", "house", function(h)
	h.click(h.find("Home", "Settings"))
	h.step(1 / 60, 10)
end)

for sizeName, size in SIZES do
	for _, s in SCENES do
		local id = s.id .. "@" .. sizeName
		if not FILTER or string.find(id, FILTER) then
			local touch = sizeName ~= "desk"
			local h = boot(size, touch, Env.profile(s.profile))
			s.fn(h)
			shot(h, id, s.bg)
		end
	end
end
