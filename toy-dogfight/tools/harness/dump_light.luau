--!nocheck
-- lune run tools/harness/dump_light.luau views.json out.json
-- Puts the light in the air (shared/SoftLight: shafts and halos) into pictures of a map for tools/story/shots.mjs. Each view names its `map`, `eye` and the
-- file of tools/harness/dump_house.luau; the beams are as a client sees them from that eye on High.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local views = serde.decode("json", fs.readFile(process.args[1]))
local H = require("../harness")
local built = {}
local function vec(v)
	return { v.X, v.Y, v.Z }
end
for _, view in views do
	local b = built[view.map]
	if not b then
		local h = H.new({ side = "server", quiet = true })
		h.require("Shared/Layout").use(view.map)
		local root = h.require("Server/Services/HouseBuilder").build()
		h.side = "client"
		if view.map == "House" then -- its sunbeams are the client's own
			h.require("Client/SunBeams").start(root, h.require("Shared/Config/Effects").Textures)
		end
		b = { root = root, fade = h.require("Shared/SoftLight").fade, far = h.require("Shared/Config/Moments").Sun.far, v3 = h.env.Vector3.new }
		built[view.map] = b
	end
	view.beams = {}
	for _, d in b.root:GetDescendants() do
		if d:IsA("Beam") and (d.Name == "Halo" or string.find(d.Name, "Shaft")) then
			if b.fade and d.Name ~= "Halo" then
				b.fade(d, b.v3(table.unpack(view.eye)), if view.map == "House" then b.far else nil)
			end
			local ks, k = {}, d.Color.Keypoints[1].Value
			for _, q in d.Transparency.Keypoints do
				table.insert(ks, { q.Time, q.Value })
			end
			table.insert(view.beams, {
				a = vec((d.Attachment0.Parent.CFrame * d.Attachment0.CFrame).Position),
				b = vec((d.Attachment1.Parent.CFrame * d.Attachment1.CFrame).Position),
				w = { d.Width0, d.Width1 },
				k = { k.R, k.G, k.B },
				t = ks,
				b0 = d.Brightness,
				soft = d.Name == "Halo" or b.fade ~= nil,
			})
		end
	end
end
fs.writeFile(process.args[2], serde.encode("json", views))
