--!strict
-- Ball hit events for effects and sound: the server's BallHit remote, plus the hits this client
-- makes itself while it simulates the ball (Config.Ball.Ownership), which are drawn at once and are
-- not sent back to us by the server.
-- Handlers get (position: Vector3, speed: number, power: number, duck: Model), like Net.ToClient.BallHit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local BallFx = {}

local localHit = Instance.new("BindableEvent")

function BallFx.connect(handler: (...any) -> ())
	Net.get(Net.ToClient.BallHit).OnClientEvent:Connect(handler)
	localHit.Event:Connect(handler)
end

-- our own hit on a ball we simulate
function BallFx.fire(position: Vector3, speed: number, power: number, duck: Model)
	localHit:Fire(position, speed, power, duck)
end

return BallFx
