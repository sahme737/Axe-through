--!nocheck
-- Real players' mini avatars: made right, seated in every plane, never in the way of bots, failures or the budget.
local H = require("../tools/harness")

local function boot(on)
	local h = H.new({ side = "server", quiet = true })
	h.require("Shared/Net")
	h.side = "client"
	h.localPlayer = h.addPlayer("Ann", 101)
	h.avatars, h.avatarCalls = on, 0
	return h, h.require("Client/Avatars"), h.require("Shared/PlaneModel"), h.require("Shared/Config/Effects").Avatar
end

local function slots(model, slot)
	local n = 0
	for _, d in model:GetDescendants() do
		n += if d:IsA("BasePart") and d:GetAttribute("Slot") == slot then 1 else 0
	end
	return n
end

local LOOK = { paint = "", decal = "", trail = "", burst = "", propeller = "", team = 1 }

-- 1. asked for once, told once, and sitting properly in all six planes
do
	local h, A, PlaneModel, C = boot(true)
	local told = {}
	A.onReady(function(id)
		table.insert(told, id)
	end)
	local first = A.build("sprout", LOOK, 101)
	assert(first:FindFirstChild("Rider") or slots(first, "Skin") == 1, "neither avatar nor peg pilot")
	h.step(1 / 30, 5)
	assert(A.ready(101) and #told == 1 and told[1] == 101 and h.avatarCalls == 1, "loaded once, told once")
	for _, id in PlaneModel.Ids do
		local peg = PlaneModel.build(id, LOOK)
		assert(slots(peg, "Skin") == 1 and not peg:FindFirstChild("Rider"), id .. ": bots keep the peg pilot")
		local plane = A.build(id, LOOK, 101, { detail = false })
		local rider = assert(plane:FindFirstChild("Rider"), id .. ": nobody in it")
		assert(slots(plane, "Skin") == 0 and slots(plane, "Goggles") == 0 and slots(plane, "Glass") == 1, id .. ": peg pilot or dome left")
		assert(rider:FindFirstChildOfClass("Humanoid"), "no Humanoid: clothes would not show")
		local body, seat = plane.PrimaryPart, plane:GetAttribute("SeatSize")
		local mark = body:FindFirstChild("Seat").CFrame.Position
		local head, torso = rider:FindFirstChild("Head"), rider:FindFirstChild("UpperTorso")
		assert(not rider:FindFirstChild("LeftUpperLeg") and not rider:FindFirstChild("HumanoidRootPart") , "legs left")
		assert(rider:FindFirstChild("Hair") and not rider:FindFirstChild("Waist"), "keeps hair, leaves tails")
		assert(math.abs(head.Size.Y - C.head * seat) < 0.01, id .. ": head size " .. head.Size.Y)
		assert(math.abs(torso.Size.X + 2 * rider:FindFirstChild("LeftUpperArm").Size.X - C.shoulders * seat) < 0.01, id .. ": shoulders")
		assert((head.CFrame.Position - (mark + h.env.Vector3.new(0, head.Size.Y / 2, 0))).Magnitude < 0.01, id .. ": head not on the seat")
		assert(rider:FindFirstChild("LeftHand").CFrame.Position.Z < torso.CFrame.Position.Z - 0.2 * seat, id .. ": hands not on the stick")
		local hair = rider:FindFirstChild("Hair"):FindFirstChild("Handle")
		assert(hair.CFrame.Position.Y > head.CFrame.Position.Y, id .. ": hair fell off")
		for _, d in rider:GetDescendants() do
			if d:IsA("BasePart") then
				assert(not d.Anchored and not d.CanCollide and not d.CanQuery and not d.CanTouch and d.Massless, id .. ": " .. d.Name .. " can be hit")
				local weld = assert(d:FindFirstChildOfClass("Weld"), id .. ": loose " .. d.Name)
				assert(weld.Part0 == body and ((body.CFrame * weld.C0).Position - d.CFrame.Position).Magnitude < 0.01, id .. ": would jump")
			end
		end
		-- the kit pieces for the burst: an empty cockpit, still a piece
		local full = table.clone(LOOK)
		full.rider = true
		local pieces = PlaneModel.split(id, full)
		assert(pieces.cockpit and slots(pieces.cockpit, "Skin") == 0, id .. ": a peg pilot in the wreck")
	end
	assert(h.avatarCalls == 1, "asked again")
end

-- 2. things that would hide the plane shrink, nothing paid for is taken off
do
	local h, A = boot(true)
	h.worn = { { AccessoryType = { Name = "Hat" }, size = h.env.Vector3.new(30, 30, 2) }, { AccessoryType = { Name = "Hat" } } }
	A.ready(101)
	h.step(1 / 30, 5)
	local hats, C = 0, h.require("Shared/Config/Effects").Avatar
	local plane = A.build("dart", LOOK, 101)
	local head = plane:FindFirstChild("Rider"):FindFirstChild("Head")
	for _, d in plane:GetDescendants() do
		if d.Name == "Handle" then
			hats += 1
			local top = head.CFrame:ToObjectSpace(d.CFrame).Y + d.Size.Y / 2
			assert(top <= C.tallest * plane:GetAttribute("SeatSize") + 0.01, "hat over the aim: " .. top)
			assert((d.CFrame.Position - head.CFrame.Position).Magnitude < head.Size.Y, "hat came off the head")
		end
	end
	assert(hats == 2, "hats: " .. hats)
end

-- 2c. long hair hangs down, so it keeps its size and still covers the head; a tall hat lying on its side shrinks
do
	local h, A = boot(true)
	local V, CF = h.env.Vector3.new, h.env.CFrame
	h.worn = {
		{ AccessoryType = { Name = "Hair" }, size = V(1.5, 2.8, 1.5), own = CF.new(0, 1.3, 0) },
		{ AccessoryType = { Name = "Hat" }, size = V(1, 1, 6), own = CF.Angles(math.pi / 2, 0, 0) },
	}
	A.ready(101)
	h.step(1 / 30, 5)
	local plane = A.build("dart", LOOK, 101)
	local rider, s = plane:FindFirstChild("Rider"), plane:GetAttribute("SeatSize")
	local head = rider:FindFirstChild("Head")
	local seen = 0
	for _, d in rider:GetDescendants() do
		if d.Name == "Handle" and d.Size.Y > d.Size.Z then
			seen += 1
			assert(d.Size.X > head.Size.X * 1.1, "head pokes through the hair: " .. d.Size.X)
		elseif d.Name == "Handle" then
			seen += 1
			local top = head.CFrame:ToObjectSpace(d.CFrame).Y + d.Size.Z / 2
			assert(top <= h.require("Shared/Config/Effects").Avatar.tallest * s + 0.01, "sideways hat over the aim: " .. top)
		end
	end
	assert(seen == 2, "worn: " .. seen)
end

-- 2a. a 3D jacket: arms down, where its sleeves are
do
	local h, A = boot(true)
	h.worn = { { AccessoryType = { Name = "Jacket" }, at = "NeckRig", layered = true } }
	A.ready(101)
	h.step(1 / 30, 5)
	local rider = A.build("sprout", LOOK, 101):FindFirstChild("Rider")
	assert(rider:FindFirstChild("Jacket"), "lost the jacket")
	local arm, hand = rider:FindFirstChild("LeftUpperArm").CFrame, rider:FindFirstChild("LeftHand").CFrame
	assert(math.abs(arm.Position.Z - hand.Position.Z) < 0.01 and hand.Position.Y < arm.Position.Y, "hands out of the sleeves")
end

-- 2b. no head to speak of: the hat keeps a sane size
do
	local h, A = boot(true)
	h.headSize = 0.05
	A.ready(101)
	h.step(1 / 30, 5)
	local plane = A.build("sprout", LOOK, 101)
	local hair = assert(plane:FindFirstChild("Rider"):FindFirstChild("Hair"), "headless lost the hair")
	local wide = hair:FindFirstChild("Handle").Size.X
	assert(wide > 0.8 and wide < 2.2, "hair " .. wide)
end

-- 3. Roblox does not answer: a peg pilot, a few tries, no errors. Bots and Studio stand-ins never ask
do
	local h, A = boot(false)
	assert(not A.ready(0) and not A.ready(-1) and not A.ready(nil) and h.avatarCalls == 0, "asked for a bot")
	assert(slots(A.build("loop", LOOK, 101), "Skin") == 1, "no pilot at all")
	h.step(1 / 10, 400)
	assert(h.avatarCalls == 4 and not A.ready(101) and #h.errors == 0, "tries: " .. h.avatarCalls)
	h.step(1 / 10, 100)
	assert(h.avatarCalls == 4, "keeps asking")
end

-- 4. in a match: seated when loaded, back to the peg pilot when the person leaves, capped, and a parachute that goes away
do
	local h = boot(true)
	local I = h.env.Instance
	local state = I.new("Folder")
	state.Name = "MatchState"
	local seats = I.new("Folder")
	seats.Name = "Slots"
	seats.Parent = state
	for i = 1, 12 do
		local s = I.new("Folder")
		s.Name = tostring(i)
		s:SetAttribute("PlaneId", "sprout")
		s:SetAttribute("Alive", true)
		s:SetAttribute("UserId", if i <= 9 then 100 + i else 0)
		s.Parent = seats
	end
	seats:FindFirstChild("1"):SetAttribute("UserId", 109)
	seats:FindFirstChild("9"):SetAttribute("UserId", 101) -- you, in a late seat
	state.Parent = h.game:GetService("ReplicatedStorage")
	local quality = "High"
	local puffs = 0
	local ctx = {
		Quality = {
			level = function() return quality end,
			onChange = function() end,
			pick = function(t) return t[quality] end,
		},
		Pilot = { slot = nil, state = nil, cframe = function() end },
		Effects = { emit = function() puffs += 1 end },
	}
	local R, P = h.require("Client/Controllers/RemotePlanes"), h.require("Client/Controllers/Parachutes")
	ctx.RemotePlanes, ctx.Parachutes = R, P
	R.init(ctx)
	P.init(ctx)
	R.start(ctx)
	P.start(ctx)
	local function riders()
		local n = 0
		for i = 1, 12 do
			local on = R.rider(i) ~= nil
			assert(on == (R.model(i):FindFirstChild("Rider") ~= nil), "seat " .. i)
			n += if on then 1 else 0
		end
		return n
	end
	h.step(1 / 30, 90)
	assert(riders() == 9 and h.avatarCalls == 9, "riders: " .. riders())
	quality = "Low"
	h.step(1 / 30, 60)
	assert(riders() == 5 and R.rider(9) == 101, "a phone draws five, you among them")
	quality = "High"
	h.step(1 / 30, 60)
	seats:FindFirstChild("3"):SetAttribute("UserId", 0)
	h.step(1 / 30, 60)
	assert(R.rider(3) == nil and riders() == 8, "a bot kept somebody's avatar")

	local V = h.env.Vector3
	P.drop(3, V.new(0, 50, 0), V.zero)
	assert(P.count() == 0, "a bot has no parachute")
	P.drop(9, V.new(0, 50, 0), V.new(60, 0, 0))
	P.drop(9, V.new(0, 50, 0), V.new(60, 0, 0))
	assert(P.count() == 1, "one each")
	local folder = h.workspace:FindFirstChild("Parachutes")
	local root = folder:GetChildren()[1].PrimaryPart
	h.step(1 / 30, 45)
	assert(root.CFrame.Position.Y > 35 and root.CFrame.Position.Y < 60, "floats: " .. root.CFrame.Position.Y)
	h.step(1 / 30, 90)
	assert(P.count() == 0 and #folder:GetChildren() == 0 and puffs > 0, "parachute left behind")
	assert(#h.errors == 0, h.errors[1])
end
print("avatars ok")
