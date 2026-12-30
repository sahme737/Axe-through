--!nocheck
-- Pretends that our jets and the workshop are uploaded: gives every slot of Config/Models a made-up id, and Roblox hands
-- out empty meshes for them. Call before anything is built.
--   Uploads.load(h, { only = fn(key) -> boolean?, skins = fn(name) -> boolean?, fail = fn(key, try) -> boolean?, wait = seconds or fn(key, try) -> seconds?,
--     every = true: also the sets without pictures, asked = fn(key, try), answered = fn(key, try) })
local Uploads = {}

local function yes()
	return true
end

function Uploads.load(h, options)
	local o = options or {}
	local only, skins, fail = o.only or yes, o.skins or yes, o.fail or function()
		return false
	end
	local new = h.env.Instance.new
	local Data = h.require("Shared/Config/Models")
	local MeshKit = h.require("Shared/MeshKit")
	local home = h.game:GetService("ReplicatedStorage")
	local shared = home.Shared
	local real = shared:FindFirstChild("Skins")
	if real then
		real:Destroy()
	end
	local folder, made = new("Folder"), {}
	folder.Name = "Skins"
	local byId = {}
	local n = 100000
	local ours = {}
	for _, info in Data.Meshes do
		ours[info.set] = ours[info.set] or info.skin ~= nil
	end
	for key, info in Data.Meshes do
		if info.skin and not made[info.skin] and skins(info.skin) then
			made[info.skin] = true
			local s = new("SurfaceAppearance")
			s.Name, s.Parent = info.skin, folder
		end
		n += 1
		Data.Ids[key] = if (o.every or ours[info.set]) and only(key) then "rbxassetid://" .. n else ""
		byId["rbxassetid://" .. n] = key
	end
	folder.Parent = shared
	h.env.Content = {
		fromUri = function(uri)
			return uri
		end,
	}
	local tries = {}
	h.services.AssetService = {
		CreateMeshPartAsync = function(_, uri)
			local key = byId[uri]
			tries[key] = (tries[key] or 0) + 1
			local try = tries[key]
			if o.asked then
				o.asked(key, try)
			end
			if o.wait then
				h.env.task.wait(if type(o.wait) == "function" then o.wait(key, try) else o.wait)
			end
			if o.answered then
				o.answered(key, try)
			end
			assert(not fail(key, try), "HTTP 403")
			local part = new("MeshPart")
			part:SetAttribute("Key", byId[uri]) -- for the pictures of tools/blender/models
			return part
		end,
	}
	if not o.boot then -- boot: the server's own start does it
		MeshKit.loadServer()
	end
end

return Uploads
