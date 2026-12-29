-- lune run tools/blender/models/count.luau: the busiest look of each plane, in parts (limit: PlaneModel.MostParts)
local H = require("../../harness")
local h = H.new({ side = "client" })
local PM = h.require("Shared/PlaneModel")
local Kits = h.require("Shared/Config/Kits")
local by = { Paint = {}, Decal = {} }
for _, c in Kits.Cosmetics do
	if by[c.slot] then
		table.insert(by[c.slot], c.id)
	end
end
table.insert(by.Decal, "d_explorer")
local function size(m)
	local n = 0
	for _, d in m:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n
end
for _, id in PM.Ids do
	local worst, what = 0, ""
	for _, paint in { "p_classic", "p_picnic" } do
		for _, decal in by.Decal do
			for _, mastery in { 0, 5 } do
				for toys = 0, 5 do
					local n = size(PM.build(id, { paint = paint, decal = decal, mastery = mastery, toys = toys, team = 2, propeller = "r_petal", hat = "h_duck" }))
					if n > worst then
						worst, what = n, `{paint} {decal} mastery {mastery} power {toys}`
					end
				end
			end
		end
	end
	print(id, "plain", size(PM.build(id, { team = 2 })), "fine", size(PM.build(id, { team = 2 }, { fine = true, gear = true })), "worst", worst, what)
end
