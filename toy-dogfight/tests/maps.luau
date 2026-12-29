--!nocheck
-- Every operation map that exists goes through tests/house.luau (which does the house itself).
local fs, process = require("@lune/fs"), require("@lune/process")
local bad = 0
for _, id in { "ToyStore", "Bathroom", "Museum" } do
	if fs.isFile("src/shared/Maps/" .. id .. ".luau") and fs.isFile("src/server/Maps/" .. id .. "/init.luau") then
		local run = process.exec("lune", { "run", "tests/house.luau", id })
		print(run.stdout)
		if not run.ok then
			print(run.stderr)
			bad += 1
		end
	else
		print(id .. ": not built yet")
	end
end
assert(bad == 0, bad .. " maps with problems")
print("maps ok")
