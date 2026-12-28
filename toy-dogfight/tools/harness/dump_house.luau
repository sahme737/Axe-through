--!nocheck
-- lune run tools/harness/dump_house.luau build/house.json
local process = require("@lune/process")
local h = require("../harness").new({ side = "server" })
local house = h.require("Server/Services/HouseBuilder").build()
for _, room in house:GetChildren() do
	local n = 0
	for _, d in room:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	print(room.Name, n)
end
print("parts, lights:", require("./dump")(house, process.args[1] or "build/house.json"))
