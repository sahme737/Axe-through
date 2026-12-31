--!nocheck
-- Writes the parts under an instance to JSON so tools/blender/render_dump.py can render them.
--   local dump = require("../tools/harness/dump"); dump(folderOrModel, "build/house.json")
-- For the whole house from the shell: lune run tools/harness/dump_house.luau build/house.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function round(n)
	return math.floor(n * 1000 + 0.5) / 1000
end
local function color(c)
	return { round(c.R), round(c.G), round(c.B) }
end

return function(root, path)
	local parts, lights = {}, {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local cf = { d.CFrame:GetComponents() }
			for i = 1, 12 do
				cf[i] = math.floor(cf[i] * 1e5 + 0.5) / 1e5
			end
			local shape = "Block"
			if d.ClassName == "Part" then
				shape = d.Shape.Name
			elseif d.ClassName == "WedgePart" then
				shape = "Wedge"
			elseif d.ClassName == "CornerWedgePart" then
				shape = "CornerWedge"
			elseif d.ClassName == "MeshPart" then
				shape = d:GetAttribute("Key") or "Mesh" -- a class of the soft kit: tools/harness/soft.luau
			end
			shape = d:GetAttribute("Key") or shape
			local mesh = d:FindFirstChildWhichIsA("SpecialMesh")
			if mesh and mesh.MeshType.Name == "Sphere" then
				shape = "Egg"
			end
			table.insert(parts, {
				n = d.Name,
				g = d.Parent:GetFullName(), -- which group it belongs to: what a room costs, tools/blender/soft/rooms.py
				s = shape,
				z = { round(d.Size.X), round(d.Size.Y), round(d.Size.Z) },
				c = cf,
				k = color(d.Color),
				m = d.Material.Name,
				t = round(d.Transparency),
				r = round(d.Reflectance),
				q = d.CanQuery,
				h = d.CastShadow,
			})
			for _, l in d:GetChildren() do
				if l:IsA("Light") then
					local point = l:IsA("PointLight")
					table.insert(lights, {
						kind = l.ClassName,
						c = cf,
						range = l.Range,
						b = l.Brightness,
						k = color(l.Color),
						shadows = l.Shadows,
						angle = point and 0 or l.Angle,
						face = point and "" or l.Face.Name,
					})
				end
			end
		end
	end
	fs.writeFile(path, serde.encode("json", { parts = parts, lights = lights }))
	return #parts, #lights
end
