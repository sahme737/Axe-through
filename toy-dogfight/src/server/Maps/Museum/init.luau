--!strict
-- OPERATION BIG BONES: builds the natural history museum. Data: Shared/Maps/Museum. See docs/OPS.md 6 and 7.
local Kit = require(script.Parent.Parent.House.Kit)

local Museum = {}

function Museum.build(): Folder
	local folder = Instance.new("Folder")
	local function pen(name: string, room: string): Kit.Kit
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = folder
		return Kit.new(f, room)
	end
	require(script.Frame).build(pen("Shell", "None"), pen("Outside", "None"))
	require(script.Hall).build(pen("GreatHall", "GreatHall"))
	require(script.Hanging).build(pen("Hanging", "GreatHall"))
	require(script.Planets).build(pen("Planets", "Planets"))
	require(script.Egypt).build(pen("Egypt", "Egypt"))
	require(script.Shop).build(pen("GiftShop", "GiftShop"))
	require(script.Operation).build(pen("Operation", "GreatHall"))
	-- Shadows cost the most on phones: only things that stand on a floor, or are big, throw one.
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local long = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			if long < 9 or (d.CFrame.Y > 60 and long < 24) then
				d.CastShadow = false
			end
		end
	end
	return folder
end

return Museum
