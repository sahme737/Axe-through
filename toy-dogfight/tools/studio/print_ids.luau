-- For the command bar of Roblox Studio (View > Command Bar), after the uploads. Changes nothing in the place.
-- Prints "name = id" lines. Copy them from the Output window into a file; tools/paste_ids.py --from <file> does the rest.
-- Meshes: import the .glb files first; every MeshPart in Workspace with one of our names is listed.
-- Pictures: put their asset ids between the brackets, in any order, with commas or on lines; Roblox tells the names.
local PICTURES = [[
]]
local out = {}
local seen = {}
for _, part in workspace:GetDescendants() do
	if part:IsA("MeshPart") then
		local name = string.match(part.Name, "^%a%w*_%w+_%a%w*$") or string.match(part.Name, "^(%a%w*_%w+_%a%w*)[%._]%d+$")
		local id = string.match(part.MeshId, "%d+")
		if name and id and not seen[name] then
			seen[name] = true
			table.insert(out, name .. " = " .. id)
		end
	end
end
local Market = game:GetService("MarketplaceService")
for id in string.gmatch(PICTURES, "%d+") do
	local ok, info = pcall(function()
		return Market:GetProductInfo(tonumber(id))
	end)
	if ok then
		local name = string.gsub(string.gsub(info.Name, "^.*/", ""), "%.png$", "")
		local good = true
		if info.AssetTypeId == 13 then -- a decal is only a wrapper: the game needs the picture in it
			local had, decal = pcall(function()
				return game:GetObjects("rbxassetid://" .. id)[1]
			end)
			local inside = had and decal and string.match(decal.Texture, "%d+")
			good, id = inside ~= nil and inside ~= false, inside or id
		end
		table.insert(out, (if good then "" else "-- still a decal, open it for the picture id: ") .. name .. " = " .. id)
	else
		table.insert(out, "-- " .. id .. ": " .. tostring(info))
	end
end
for i = 1, #out, 25 do
	print("\n" .. table.concat(out, "\n", i, math.min(i + 24, #out)))
end
print(#out .. " ids")
