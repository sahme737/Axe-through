--!nocheck
local H = require("../tools/harness")
local h = H.new({ side = "server" })
local v = h.env.Vector3
local house = h.env.Instance.new("Folder")
house.Name = "House"
house.Parent = h.workspace
local p = h.env.Instance.new("Part")
p.Size = v.new(10, 10, 2)
p.CFrame = h.env.CFrame.new(0, 0, -20)
p.Parent = house
local r = h.workspace:Raycast(v.zero, v.new(0, 0, -50))
assert(r and math.abs(r.Position.Z + 19) < 1e-3 and r.Normal.Z == 1, "raycast")
local s = h.workspace:Spherecast(v.zero, 2, v.new(0, 0, -50))
assert(s and math.abs(s.Distance - 17) < 1e-3, "spherecast")
local n = 0
h.game:GetService("RunService").Heartbeat:Connect(function()
	n += 1
end)
local woke = false
h.env.task.delay(0.5, function()
	h.env.task.wait(0.25)
	woke = true
end)
h.step(1 / 60, 60)
assert(n == 60 and woke, "clock")
local Net = h.require("Shared/Net")
Net.event("Game"):FireAllClients("Hit", {})
assert(h.sent[1].name == "Game", "remote")
local got
Net.event("Play").OnServerEvent:Connect(function(pl)
	got = pl.Name
end)
h.fire(h.addPlayer("Ann", 1), "Play")
assert(got == "Ann" and #h.errors == 0, "fire")
print("harness ok")
local C = h.env.CFrame
assert((C.lookAt(v.zero, v.new(0, 0, -1)).LookVector - v.new(0, 0, -1)).Magnitude < 1e-4, "lookAt")
assert((C.new(v.zero, v.new(3, 1, 2)).LookVector - v.new(3, 1, 2).Unit).Magnitude < 1e-4, "new(at, to)")
assert((C.lookAt(v.one, v.new(3, 1, 2)).UpVector.Y) > 0.9, "up")
assert(C.new(1, 2, 3).Position.Y == 2 and C.new(v.one).Position.X == 1 and C.identity, "new")
