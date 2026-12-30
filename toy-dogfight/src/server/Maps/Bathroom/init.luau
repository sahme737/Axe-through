--!strict
-- OPERATION RUBBER DUCK: builds the flooded bathroom. Positions come from Shared/Maps/Bathroom.luau.
-- Models the operation moves: BathPlug, PlugChain, BathWater, FloodWater, Shower (all with a PrimaryPart).
-- Marks for effects (small invisible parts): "SteamSpot", "BubbleSpot", "SplashSpot", "WhirlSpot", "FallSpot", "SunSpot".
local Server = script.Parent.Parent
local Kit = require(Server.House.Kit)

local Bathroom = {}

-- Shadows only from things big enough to see one, and not from what hangs high up (panes and slabs that shape the sun stay).
local function thinShadows(folder: Folder)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local size = d.Size
			local long = math.max(size.X, size.Y, size.Z)
			if long < 9 or d.Transparency > 0.2 or (d.CFrame.Y > 112 and long < 50) then
				d.CastShadow = false
			end
		end
	end
end

-- Thin warm steam over the bath, the shower and the airing cupboard: one slow emitter per mark.
local function steam(folder: Folder)
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "SteamSpot" then
			local e = Instance.new("ParticleEmitter")
			e.Name = "Steam"
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Rate = 0.9
			e.Lifetime = NumberRange.new(7, 11)
			e.Speed = NumberRange.new(2, 4)
			e.SpreadAngle = Vector2.new(50, 50)
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-6, 6)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 30) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(1, 1) })
			e.Color = ColorSequence.new(Color3.fromRGB(255, 226, 190))
			e.LightInfluence = 0.6
			e.Parent = d
		end
	end
end

function Bathroom.build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "House"
	local function section(name: string, room: string): Kit.Kit
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = folder
		return Kit.new(f, room)
	end
	for _, s in
		{
			{ "Shell", "None" },
			{ "Outside", "None" },
			{ "Tub", "Bathroom" },
			{ "NorthWall", "Bathroom" },
			{ "Shower", "Bathroom", "ShowerCorner" },
			{ "Harbour", "Bathroom" },
			{ "Dressing", "Dressing" },
			{ "Airing", "Airing" },
		}
	do
		local module = script:FindFirstChild(s[1])
		assert(module, s[1]);
		(require :: any)(module).build(section(s[3] or s[1], s[2]))
	end
	thinShadows(folder)
	steam(folder)
	return folder
end

return Bathroom
