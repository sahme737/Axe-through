--!nocheck
-- The furniture made of finished meshes (Shared/Sculpt): it takes the place of its parts and nothing else. The same solid boxes, the
-- same rest of the room, what burns or shows a picture stays, fewer parts; without ids, or with one set missing, the parts are there.
local H = require("../tools/harness")
local kit = require("../tools/harness/soft")

local function build(map, sets)
	local h = H.new({ side = "server", quiet = true })
	kit(h, function()
		return false
	end, sets)
	h.require("Shared/Layout").use(map)
	return h.require("Server/Services/HouseBuilder").build(), h
end
local function key(d)
	local p, s = d.CFrame.Position, d.Size
	return string.format("%.2f %.2f %.2f / %.2f %.2f %.2f", p.X, p.Y, p.Z, s.X, s.Y, s.Z)
end
local function look(house)
	local out = { all = 0, solid = {}, seen = {}, meshes = {}, names = {}, smash = {} }
	for _, d in house:GetDescendants() do
		if d:IsA("BasePart") then
			out.all += 1
			if d.CanQuery then
				out.solid[key(d)] = (out.solid[key(d)] or 0) + 1
			end
			if d:GetAttribute("Sculpted") then
				assert(not d.CanQuery and not d.CanCollide and d.Anchored, "a mesh in the way: " .. d:GetFullName())
				table.insert(out.meshes, d)
			else
				out.names[d.Name] = (out.names[d.Name] or 0) + (if d.Name == "Drape" then 0 else 1)
				if d.Transparency < 1 then
					out.seen[key(d)] = d
				end
			end
		end
		local id = d:GetAttribute("Smash")
		if id then
			out.smash[id] = d
		end
	end
	return out
end

local ALIVE = { "FireEmbers", "Flame", "FireLight", "Screen", "CupSteam", "Glass", "KettleSpout", "FanBlades", "Tea" }
local fewer = 0
for _, map in { "House", "ToyStore", "Bathroom", "Museum" } do
	local plain = look((build(map)))
	assert(#plain.meshes == 0, map .. ": meshes without ids")
	local full = look((build(map, "furniture")))
	for at, n in plain.solid do
		assert(full.solid[at] == n, `{map}: a solid box is gone or moved: {at}`)
	end
	for at in full.solid do
		assert(plain.solid[at], `{map}: a new solid box: {at}`)
	end
	for at, d in full.seen do
		assert(plain.seen[at], `{map}: something moved: {d:GetFullName()} {at}`)
	end
	for _, name in ALIVE do
		assert(plain.names[name] == full.names[name], `{map}: {name} {plain.names[name]} -> {full.names[name]}`)
	end
	for id, d in plain.smash do
		local n = 0
		for _, x in full.smash[id]:GetDescendants() do
			n += if x:IsA("BasePart") and x.Transparency < 1 then 1 else 0
		end
		assert(n > 0, "nothing to see of " .. id)
	end
	fewer += plain.all - full.all
	print(`  {map}: {plain.all} parts, {full.all} with {#full.meshes} pieces of furniture`)
end
assert(fewer > 800, "it saves only " .. fewer .. " parts")

-- one set did not arrive: its things from parts, the others whole
do
	local h = select(2, build("House", { "seats", "library" }))
	local Sculpt = h.require("Shared/Sculpt")
	assert(Sculpt.has("seats", "sofa") and not Sculpt.has("living", "piano"))
	local house = h.require("Server/Services/HouseBuilder").build()
	local living = house:FindFirstChild("Living")
	assert(
		living:FindFirstChild("Sofa"):FindFirstChild("sofa") and #living.Piano:GetChildren() > 60 and #living.CoffeeTable:GetChildren() > 10
	)
	assert(Sculpt.waiting() == nil and Sculpt.make("living", "piano", h.env.CFrame.new()) == nil)
end
print("  sculpt: " .. fewer .. " parts fewer in the four maps, the same solid boxes")
