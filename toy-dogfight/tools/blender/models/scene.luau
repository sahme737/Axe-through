--!nocheck
-- Whole scenes for the renderer: scene:toys shows both bases and the toys on a bedroom floor.
return function(h, settle, dump, name)
	local Color3, CFrame = h.env.Color3, h.env.CFrame
	local T = h.require("Shared/ToyModel")
	local P = h.require("Shared/PlaneModel")
	local out = {}
	local function put(model, x, y, z, yaw, pitch, roll)
		model.PrimaryPart.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.Angles(math.rad(pitch or 0), 0, math.rad(roll or 0))
		settle(model)
		for _, p in dump(model) do
			table.insert(out, p)
		end
	end
	local function part(shape, x, y, z, sx, sy, sz, color, reflect)
		local cf = CFrame.new(x, y, z)
		if shape == "Disc" then
			shape, cf = "Cyl", cf * CFrame.Angles(0, 0, math.pi / 2)
			sx, sy = sy, sx
		end
		table.insert(out, {
			name = "set", shape = shape, size = { sx, sy, sz }, cf = { cf:GetComponents() }, clear = 0,
			color = { color.R, color.G, color.B }, material = "SmoothPlastic", reflect = reflect or 0,
		})
	end
	local rgb = Color3.fromRGB
	local function toy(kind, team, x, y, z, yaw, stage)
		local m = T.build(kind, { team = team })
		T.stage(m, stage or 0)
		put(m, x, y, z, yaw)
		return m
	end
	-- the camera looks along +Z, so +X is on the left
	part("Block", 0, 60, 74, 400, 120, 4, rgb(150, 214, 214))
	for i = -9, 9 do
		part("Block", i * 20, 60, 71.9, 8, 120, 0.4, rgb(172, 226, 222))
	end
	part("Block", 0, 6, 71, 400, 12, 3, rgb(255, 250, 238), 0.05)
	part("Disc", 0, 0.2, 6, 150, 0.5, 150, rgb(255, 214, 120))
	part("Disc", 0, 0.4, 6, 138, 0.5, 138, rgb(255, 246, 226))
	part("Disc", 0, 0.6, 6, 126, 0.5, 126, rgb(246, 170, 120))
	local f = 0.86
	toy("base", 1, 38, f, 32, 16)
	toy("base", 2, -38, f, 32, -16)
	toy("tank", 1, 16, f, -9, -38)
	toy("tank", 2, -14, f, -6, 40)
	toy("gun", 2, -32, f, -4, 24)
	toy("gun", 1, 33, f, -2, -20)
	part("Disc", 0, 0.9, -27, 34, 0.4, 24, rgb(110, 204, 246), 0.16)
	part("Disc", 8, 0.88, -21, 20, 0.4, 16, rgb(110, 204, 246), 0.16)
	toy("boat", 2, -3, 1.9, -27, -52)
	toy("paperboat", 1, 9, 1.6, -26, 32)
	put(T.build("bomber", { team = 1 }), 2, 38, 22, -62, -4, 6)
	toy("lamp", 1, 0, f, 46, 10)
	toy("cereal", 1, 9.5, f, 35, 14)
	toy("books", 1, -7, f, 38, -6)
	toy("teapot", 1, 26, f, -20, 14)
	toy("toaster", 1, -25, f, -21, -18)
	toy("duck", 1, 40, f, -19, -30)
	toy("alarm", 1, 52, f, -6, -14)
	toy("fruitbowl", 1, -53, f, -4, 10)
	toy("jamjar", 1, -38, f, -23, 8)
	toy("popcorn", 1, -20, f, -39, 0)
	toy("plates", 1, 21, f, -37, 0)
	toy("cushion", 1, 66, f, 10, 24)
	put(T.build("battery"), 7, 6, -44, 14)
	put(T.build("battery"), -8, 5, -45, -16)
	local look = { paint = "p_classic", decal = "d_star", propeller = "", trail = "", burst = "" }
	look.team = 1
	look.toys = 5
	put(P.build("sprout", look), 57, 42, 0, -72, 10, 26)
	look.team = 2
	put(P.build("dart", look), -60, 45, 4, 66, 4, -28)
	return out
end
