--!nocheck
-- The name of the game in the menu: touches no plane on any screen, and the bright lamp hangs clear of it.
local Env = require("../tools/ui/env")

local function boot(opts)
	local h = Env.new(opts)
	h.bootClient()
	h.track(h.state)
	h.push()
	h.step(1 / 60, 30)
	h.Kit = h.require("Client/UiKit")
	h.C = function(name)
		return h.require("Client/Controllers/" .. name)
	end
	return h
end

do
	local function solve(world) -- welds are solved by the engine only
		local where, joints = {}, {}
		for _, d in world:GetDescendants() do
			if d:IsA("JointInstance") and d.Part0 and d.Part1 then
				table.insert(joints, d)
			elseif d:IsA("BasePart") and d.Anchored then
				where[d:GetDebugId()] = d.CFrame
			end
		end
		for _ = 1, 4 do
			for _, j in joints do
				local from = where[j.Part0:GetDebugId()]
				if from then
					where[j.Part1:GetDebugId()] = from * j.C0 * j.C1:Inverse()
				end
			end
		end
		return where
	end
	for _, size in { { 1280, 720 }, { 1280, 800 }, { 1024, 768 }, { 1180, 820 }, { 844, 390 }, { 750, 381 }, { 667, 375 }, { 568, 320 } } do
		for _, id in { "talon", "comet", "saucer", "dart" } do -- of all eleven these come closest
			local notch = if size[1] == 750 then Env.NOTCH else nil
			local h = boot({ size = size, notch = notch, touch = true, profile = Env.profile({ flying = id, owned = { [id] = true, rocket = true, p_classic = true }, equipped = { Plane = id, Paint = "p_classic", Decal = "d_none", Trail = "t_air", Burst = "b_bricks", Propeller = "r_standard", Missile = "rocket", Hat = "" } }) })
			h.step(1 / 60, 120)
			h.measure()
			local set = h.workspace:FindFirstChild("HangarSet")
			local where, cam = solve(set), h.camera
			local glass = h.glass or cam.ViewportSize
			local f = glass.Y / 2 / math.tan(math.rad(cam.FieldOfView / 2))
			local scale = h.Kit.scaleFor(cam.ViewportSize)
			local title = h.find("Home", "Title")
			local x, y = title.Position.X.Offset * scale, title.Position.Y.Offset * scale
			local wide, tall = title.Size.X.Offset * scale, title.Size.Y.Offset * scale
			local parts = 0
			for _, model in set:GetChildren() do
				for _, d in if model:IsA("Model") and model.Name ~= "Workshop" and model.Name ~= "Stand" and model.Name ~= "Crew" then model:GetDescendants() else {} do
					local at = d:IsA("BasePart") and d.Transparency < 0.98 and where[d:GetDebugId()]
					for i = 0, if at then 26 else -1 do -- its middle, the middles of its faces and edges
						local a, b, c = i % 3 - 1, i // 3 % 3 - 1, i // 9 - 1
						if math.abs(a) + math.abs(b) + math.abs(c) < 3 then
							parts += 1
							local q = cam.CFrame:PointToObjectSpace((at * h.env.CFrame.new(d.Size.X / 2 * a, d.Size.Y / 2 * b, d.Size.Z / 2 * c)).Position)
							local px, py = glass.X / 2 - q.X / q.Z * f - (if notch then notch.at[1] else 0), glass.Y / 2 + q.Y / q.Z * f - (if notch then notch.at[2] else 0)
							local over = math.min(px - x, x + wide - px, py - y, y + tall - py)
							assert(over < 4, `{size[1]}x{size[2]}: the name of the game lies {math.round(over)} px over {id}`)
						end
					end
				end
			end
			assert(parts > 100, "a plane stands there")
			local shade = 0
			for _, d in set.Workshop:GetChildren() do -- nor does the bright lamp shine behind it
				if d:IsA("BasePart") and (d:GetAttribute("Slot") == "Inner" or d:GetAttribute("Slot") == "Bulb") then
					shade += 1
					for i = 1, 16 do
						local a = i * math.pi / 8
						local s = d.Size / 2
						local q = cam.CFrame:PointToObjectSpace((where[d:GetDebugId()] * h.env.CFrame.new(s.X, s.Y * math.cos(a), s.Z * math.sin(a))).Position)
						local px, py = glass.X / 2 - q.X / q.Z * f - (if notch then notch.at[1] else 0), glass.Y / 2 + q.Y / q.Z * f - (if notch then notch.at[2] else 0)
						assert(px > x + wide + 2 or py < y - 2, `{size[1]}x{size[2]}: the lamp at {math.round(px)}, {math.round(py)} is behind the name of the game`)
					end
				end
			end
			assert(shade > 0, "the lamp is lit")
		end
	end
end
print("logo ok")
