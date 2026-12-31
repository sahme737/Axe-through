--!nocheck
-- lune run tools/harness/dump_menu.luau out.json <home|winner> <seconds,...> [WxH body and arm width|-] [skin r,g,b] [jacket|-] [lightest skin 0..255] [plane] [paint]
-- The pilots on the bench (client/HangarSet) for tools/story/shots.mjs, in the light of the menu or of the results (GAIN=10: docs/TECH.md). "jacket": in a 3D one.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local dump = require("./dump")
local out, view = process.args[1], process.args[2]
require("@lune/roblox").implementMethod("WorldRoot", "BulkMoveTo", function(_, parts, cfs)
	for i, part in parts do
		part.CFrame = cfs[i]
	end
end)
local Harness = require("../harness")
local new, everyone = Harness.new, nil
Harness.new = function(options)
	local made = new(options)
	everyone = made.services.Players -- env puts its own there, which knows no avatars
	return made
end
local h = require("../ui/env").new({ size = { 1600, 900 } })
getmetatable(h.services.Players).__index = everyone
h.side = "server"
require("../harness/soft")(h, nil, "all")
h.side = "client"
h.avatars = true
local V, C, rgb = h.env.Vector3.new, h.env.CFrame, h.env.Color3.fromRGB
local body, arm = string.match(process.args[4] or "", "^([%d.]+)x([%d.]+)$")
h.bodyWide, h.armWide = tonumber(body or 2), tonumber(arm or 1)
h.worn = { { AccessoryType = { Name = "Hair" }, size = V(1.35, 0.5, 1.35), own = C.new(0, 0.1, 0) } }
if process.args[6] == "jacket" then
	local wide = h.bodyWide + 2 * h.armWide + 0.12
	table.insert(h.worn, { AccessoryType = { Name = "Jacket" }, layered = true, size = V(wide, 1.8, h.armWide + 0.12), own = C.new(0, 0.86, 0), at = "NeckRig" })
end
local crew = { 101, 102, 103 }
local Avatars = h.require("Client/Avatars")
for _, id in crew do
	Avatars.ready(id)
end
h.step(1 / 30, 8)
local Set, PlaneModel, Paints = h.require("Client/HangarSet"), h.require("Shared/PlaneModel"), h.require("Shared/Paints")
Set.shot(view, true)
Set.frame(if view == "home" then 0 else 0.54)
Set.show(true)
local id, paint = process.args[8] or "talon", process.args[9] or "p_classic"
local look = { paint = paint, decal = "", trail = "", burst = "", propeller = "", team = Paints.Squad }
Set.plane(PlaneModel.build(id, look, { fine = true, show = true, scale = Set.fit(id) }), id)
Set.crew(
	if view == "home"
		then { { who = 101, kind = 1, at = "owner" } }
		else { { who = 101, kind = 1, at = "star" }, { who = 102, kind = 2, at = "left" }, { who = 103, kind = 3, at = "right" } }
)
local r, g, b = string.match(process.args[5] or "255,255,255", "(%d+),(%d+),(%d+)")
local white, dark = rgb(tonumber(r), tonumber(g), tonumber(b)), rgb(100, 64, 45)
-- The harness' bodies have no colours: skin here goes through the same limit as in the game (Cast), so it is measured there
local pale = tonumber(process.args[7] or "212") / 255
local function skin(c)
	local k = pale / math.max(c.R, c.G, c.B, pale)
	return h.env.Color3.new(c.R * k, c.G * k, c.B * k)
end
local ROUND = { Head = "head", UpperTorso = "torso", LowerTorso = "torso", LeftHand = "hand", RightHand = "hand", Handle = "hair" }
local function paint(root)
	for _, mini in root:GetDescendants() do
		if mini.Name ~= "Rider" then
			continue
		end
		local own = skin(if mini:FindFirstAncestor("left") then dark else white)
		for _, p in mini:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "Mark" then
				local shape = ROUND[p.Name] or (p.Name:find("Arm") and "limb")
				local coat = p:FindFirstChildWhichIsA("WrapLayer")
				if not coat then
					p:SetAttribute("Key", shape and "avatar_" .. shape .. "_Plain")
				end
				p.Color = if p.Name == "Handle" then (if coat then rgb(168, 60, 44) else rgb(92, 54, 36)) elseif p.Name:find("Torso") or p.Name:find("Arm") then rgb(64, 112, 160) else own
				if coat then
					p.Transparency = 0.4
				end
				if p.Name == "Head" and not p:FindFirstChild("Mark") then
					local s = p.Size
					for _, spot in { { -0.17, 0.25, 0.1, 0.26 }, { 0.17, 0.25, 0.1, 0.26 }, { 0, -0.14, 0.24, 0.035 } } do
						local e = h.env.Instance.new("MeshPart")
						e:SetAttribute("Key", "avatar_eye_Plain")
						e.Name, e.Color, e.Size = "Mark", rgb(38, 26, 28), V(spot[3] * s.X, spot[4] * s.Y, 0.03)
						e:SetAttribute("Off", V(spot[1] * s.X, spot[2] * s.Y, -s.Z / 2 + 0.004))
						e.Parent = p
					end
				end
				for _, e in p:GetChildren() do
					if e.Name == "Mark" then
						e.CFrame = p.CFrame * C.new(e:GetAttribute("Off"))
					end
				end
			end
		end
	end
end
local function settle(from, moved) -- welds do not pull here
	for _, j in from:GetChildren() do
		if j:IsA("JointInstance") and j.Part1 and not moved[j.Part1] then
			moved[j.Part1] = true
			j.Part1.CFrame = from.CFrame * j.C0 * j.C1:Inverse()
			settle(j.Part1, moved)
		end
	end
end
local Lighting = h.env.game:GetService("Lighting")
local frames, now = {}, 0
h.step(1 / 60, 90)
now = 1.5
for i, T in string.split(process.args[3], ",") do
	h.step(1 / 60, math.max(1, math.floor((tonumber(T) - now) * 60)))
	now = tonumber(T)
	local set = h.workspace:FindFirstChild("HangarSet")
	for _, model in set:GetDescendants() do
		if model:IsA("Model") and model.PrimaryPart then
			settle(model.PrimaryPart, {})
		end
	end
	paint(set)
	local file = `{out}.{i}.json`
	dump(set, file)
	local list = serde.decode("json", fs.readFile(file))
	for k = #list.lights, 1, -1 do -- the dump keeps lamps that are off
		local l = list.lights[k]
		for _, d in set:GetDescendants() do
			if d:IsA("Light") and not d.Enabled and math.abs(d.Brightness - l.b) < 1e-4 and (d.Parent.CFrame.Position - V(l.c[1], l.c[2], l.c[3])).Magnitude < 0.01 then
				table.remove(list.lights, k)
				break
			end
		end
	end
	fs.writeFile(file, serde.encode("json", list))
	local cam = h.camera
	local cf = cam.CFrame
	local at = cf * V(0, 0, -20)
	local a = Lighting.Ambient
	table.insert(frames, {
		name = string.format("%s_%05.2f", view, now), file = file, eye = { cf.X, cf.Y, cf.Z }, at = { at.X, at.Y, at.Z }, fov = cam.FieldOfView, roll = 0,
		sun = { 0, 1, 0 }, bright = 0, ambient = { a.R, a.G, a.B }, outdoor = { a.R, a.G, a.B }, exposure = Lighting.ExposureCompensation,
		tint = { 1, 0.98, 0.95 }, contrast = 0.12, saturation = 0, bloom = 0.35, beams = {}, skies = {}, signs = {}, sheets = {}, mist = {},
	})
end
assert(#h.errors == 0, h.errors[1])
fs.writeFile(out, serde.encode("json", frames))
