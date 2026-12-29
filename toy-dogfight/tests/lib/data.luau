--!nocheck
-- Boots only the data services on the harness, with a fake DataStore that behaves like the real one where it matters:
-- values are copied through JSON, calls take time, and calls can fail before or after the write.
local H = require("../../tools/harness")
local serde = require("@lune/serde")

local D = {}
local guid = 0

-- One "cloud", shared by any number of servers. options: latency (s); fail = "before" | "after" | nil; failNext = n
function D.cloud()
	return { data = {}, latency = 0.2, fail = nil, failNext = 0, calls = 0, writes = 0 }
end

function D.record(cloud, userId)
	local raw = cloud.data["u_" .. userId]
	return raw and serde.decode("json", raw)
end
function D.put(cloud, userId, record)
	cloud.data["u_" .. userId] = serde.encode("json", record)
end

-- options: cloud, epoch, products = { key = id }, passes = { key = id }, ownsPass
function D.server(options)
	options = options or {}
	local h = H.new({ side = "server", quiet = true, studio = options.studio, gameId = options.gameId })
	h.epoch = options.epoch or 1766880000 + 3600 * 10 -- 28 December 2025, 10:00 UTC, a Sunday
	local cloud = options.cloud or D.cloud()
	local S = { h = h, cloud = cloud, log = {}, prompts = {}, ownsPass = options.ownsPass, friends = {}, badges = {}, launch = {} }
	h.services.DataStoreService = {
		GetDataStore = function(_, name)
			assert(name == "Profiles")
			if cloud.unpublished then
				error("You must publish this place to the web to access DataStore.")
			end
			return {
				UpdateAsync = function(_, key, fn)
					cloud.calls += 1
					if cloud.latency > 0 then
						h.env.task.wait(cloud.latency)
					end
					local fail = cloud.fail
					if cloud.failNext > 0 then
						cloud.failNext -= 1
						fail = "before"
					end
					if fail == "denied" then
						error("403: Forbidden, Studio access to APIs is not allowed.")
					end
					if fail == "before" then
						error("DataStore down (test)")
					end
					local raw = cloud.data[key]
					local new, ids = fn(raw and serde.decode("json", raw))
					if new == nil then
						return nil
					end
					assert(type(ids) == "table" and "u_" .. ids[1] == key, "user id tag for erasure requests")
					cloud.data[key] = serde.encode("json", new)
					cloud.writes += 1
					if cloud.latency > 0 then
						h.env.task.wait(cloud.latency)
					end
					if fail == "after" then
						error("DataStore timed out after writing (test)")
					end
					return new
				end,
			}
		end,
	}
	h.services.HttpService = {
		GenerateGUID = function() -- never the same on two servers
			guid += 1
			return "guid-" .. guid
		end,
	}
	h.services.MarketplaceService = h.stub("MarketplaceService", {
		-- S.ownsPass: true | false | "error" | "trial", or { [passId] = any of those }
		GetPassOwnershipAsync = function(_, _, id)
			local owns = S.ownsPass
			if type(owns) == "table" then
				owns = owns[id]
			end
			if owns == "error" then
				error("down")
			end
			return { Owned = owns == true, Active = owns == true or owns == "trial" }
		end,
		PromptProductPurchase = function(_, p, id)
			table.insert(S.prompts, id)
		end,
		PromptGamePassPurchase = function(_, p, id)
			table.insert(S.prompts, id)
		end,
	})
	h.services.AnalyticsService = {
		LogOnboardingFunnelStepEvent = function(_, p, n, name)
			table.insert(S.log, { kind = "step", player = p, n = n, name = name })
		end,
		LogEconomyEvent = function(_, p, flow, currency, amount, balance, kind, sku)
			assert(amount > 0 and currency == "Parts" and type(kind) == "string")
			table.insert(
				S.log,
				{ kind = "economy", player = p, flow = flow.Name, amount = amount, balance = balance, type = kind, sku = sku }
			)
		end,
		LogCustomEvent = function(_, p, name, value, fields)
			for _, v in fields do
				assert(type(v) == "string")
			end
			table.insert(S.log, { kind = "custom", player = p, name = name, value = value, fields = fields })
		end,
	}
	h.services.BadgeService = {
		UserHasBadgeAsync = function(_, id, badge)
			return S.badges[id .. "/" .. badge] == true
		end,
		AwardBadgeAsync = function(_, id, badge)
			S.badges[id .. "/" .. badge] = true
			return true
		end,
	}
	H.sigFor(h.game:GetService("Players"), "PlayerAdded"):Connect(function(p) -- before the services look
		p.GetJoinData = function()
			return { LaunchData = S.launch[p.UserId] }
		end
		p.IsFriendsWithAsync = function(_, other)
			return S.friends[math.min(p.UserId, other) .. "-" .. math.max(p.UserId, other)] == true
		end
	end)
	S.state = h.env.Instance.new("Folder")
	S.state.Name = "MatchState"
	S.state:SetAttribute("MatchId", 1)
	S.state.Parent = h.game:GetService("ReplicatedStorage")
	S.Layout = h.require("Shared/Layout")
	if options.secrets then
		S.Layout.Secrets = options.secrets
		h.require("Shared/Maps/House").Secrets = options.secrets
	end
	S.Config = h.require("Shared/Config/Shop")
	S.Economy = h.require("Shared/Economy")
	S.GoalsConfig = h.require("Shared/Config/Goals")
	S.KitsConfig = h.require("Shared/Config/Kits")
	for key, id in options.products or {} do -- nothing real is a product; the receipt code is tested with a made-up one
		table.insert(
			S.Config.Products,
			{ key = key, id = id, name = "Test", text = "", grants = { "p_picnic", "r_petal", "b_leaves" }, order = 1 }
		)
	end
	for key, pass in S.Config.Passes do
		pass.id = (options.passes or {})[key] or pass.id
	end
	S.power = nil :: number? -- of every seat
	S.slots, S.plane = {}, {} -- seat -> player, seat -> plane being flown
	local ctx = {
		Slots = {
			player = function(n)
				return S.slots[n]
			end,
			of = function(p)
				for n, other in S.slots do
					if other == p then
						return n
					end
				end
				return nil
			end,
			humans = function()
				local count = 0
				for _ in S.slots do
					count += 1
				end
				return count
			end,
			get = function(n)
				return S.slots[n] and { n = n, attrs = { PlaneId = S.plane[n], Power = S.power } }
			end,
		},
	}
	S.ctx = ctx
	local order = { "Analytics", "Profile", "Goals", "Kits", "Shop", "Social" }
	for _, name in order do
		ctx[name] = h.require("Server/Services/" .. name)
		S[name] = ctx[name]
	end
	for _, step in { "init", "start" } do
		for _, name in order do
			if ctx[name][step] then
				ctx[name][step](ctx)
			end
		end
	end

	function S.join(name, id, seconds)
		local p = h.addPlayer(name, id)
		h.require("Server/Broadcast").ready(p) -- their screen works
		S.wait(seconds or 2)
		return p
	end
	function S.wait(seconds)
		h.step(0.05, math.ceil(seconds / 0.05))
	end
	function S.act(p, name, args) -- an Action, waiting for the answer
		return h.invoke(p, "Action", name, args)
	end
	function S.close()
		for _, fn in h.closers do
			h.spawn(fn)
		end
		local t = 0
		while cloud.latency > 0 and t < 30 do
			S.wait(0.5)
			t += 0.5
		end
		S.wait(0.5)
	end
	function S.count(kind, key, value)
		local n = 0
		for _, e in S.log do
			if e.kind == kind and (not key or e[key] == value) then
				n += 1
			end
		end
		return n
	end
	function S.game(kind) -- the last `Game` message of this kind
		for i = #h.sent, 1, -1 do
			local m = h.sent[i]
			if m.name == "Game" and m.args[1] == kind then
				return m.args[2], m.to
			end
		end
		return nil
	end
	function S.quietCheck()
		assert(#h.errors == 0, h.errors[1])
	end
	return S
end

return D
