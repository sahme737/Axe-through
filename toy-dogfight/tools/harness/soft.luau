--!nocheck
-- The soft kit as if it were uploaded, for pictures, counts and tests: require("../tools/harness/soft")(h) right after H.new, before
-- anything is built. Each template says its class in the attribute Key, so dumps know the shape (tools/blender/soft/soft.json).
-- sets: other sets of Config/Models as well, with a skin where they need one ("furniture": everything of Shared/Sculpt; "smooth": the
-- people, planes and things of tools/blender/smooth; "all": both).
local SMOOTH =
	{ "sprout", "dart", "bumble", "loop", "comet", "mallard", "saucer", "rook", "maddox", "hatch", "young", "missiles", "pickups" }
for _, set in { "guards", "rexy", "tide", "keep", "motherduck", "loot", "train", "mission" } do
	table.insert(SMOOTH, set)
end
return function(h, only, sets)
	local new = h.env.Instance.new
	local storage = h.game:GetService("ReplicatedStorage")
	local home = storage:FindFirstChild("ToyMeshes")
	if not home then
		home = new("Folder")
		home.Name = "ToyMeshes"
		home:SetAttribute("Loading", 0)
		home:SetAttribute("Total", 0)
		home.Parent = storage
	end
	local Data = h.require("Shared/Config/Models")
	if sets == "smooth" then
		sets = SMOOTH
	elseif sets == "furniture" or sets == "all" then
		local more = if sets == "all" then SMOOTH else {}
		sets = table.clone(h.require("Shared/Sculpt").Sets)
		table.insert(sets, "fort")
		for _, set in h.require("Shared/Sculpt").CastSets do
			table.insert(sets, set)
		end
		for _, set in more do
			if not table.find(sets, set) then
				table.insert(sets, set)
			end
		end
	end
	for key, info in Data.Meshes do
		if ((info.set == "soft" or info.set == "rounds") and (not only or only(key))) or (sets and table.find(sets, info.set)) then
			Data.Ids[key] = "rbxassetid://1"
			local part = new("MeshPart")
			part.Name = key
			part.Anchored = true
			part:SetAttribute("Key", key)
			if info.skin then
				new("SurfaceAppearance").Parent = part
			end
			part.Parent = home
		end
	end
	return home
end
