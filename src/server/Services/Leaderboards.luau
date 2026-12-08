--!strict
-- Global top-10 boards (lifetime Wins earned, Rebirths) on two signs in the hub.
-- Writes happen only after a save, only when the value changed; reads once per
-- RefreshSeconds. Every call checks the DataStore request budget first.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)

local PlayerData = require(script.Parent.PlayerData)

local Leaderboards = {}

local L = Config.Leaderboards
local P = Config.Palette

type Board = { Store: OrderedDataStore?, Rows: { TextLabel }, Field: string, Title: string }

local boards: { Board } = {}
local lastSubmitted: { [number]: { [string]: number } } = {}
local nameCache: { [number]: string } = {}

local function budget(kind: Enum.DataStoreRequestType): boolean
	local ok, n = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(kind)
	end)
	return ok and n >= L.MinBudget
end

-- Fills nameCache for any unknown ids in one batched call ("DisplayName (@user)").
local function fetchNames(userIds: { number })
	local missing = {}
	for _, id in userIds do
		if not nameCache[id] then
			local p = Players:GetPlayerByUserId(id)
			if p then
				nameCache[id] = p.DisplayName .. " (@" .. p.Name .. ")"
			else
				table.insert(missing, id)
			end
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if ok and type(infos) == "table" then
		for _, info in infos do
			if type(info) == "table" and type(info.Id) == "number" then
				nameCache[info.Id] = tostring(info.DisplayName) .. " (@" .. tostring(info.Username) .. ")"
			end
		end
	end
	-- failed lookups stay uncached and are retried on the next refresh
end

local function buildBoard(title: string, position: Vector3, parent: Instance): { TextLabel }
	local size = L.BoardSize
	local model = Instance.new("Model")
	model.Name = title:gsub("%s", "") .. "Board"
	-- posts + panel facing the hub centre
	local spawnAt = Config.World.SpawnPosition
	local facing = CFrame.lookAt(position, Vector3.new(spawnAt.X, position.Y, spawnAt.Z))
	for _, side in { -1, 1 } do
		Models.makePart({ Name = "Post", Size = Vector3.new(1, size.Y + 2, 1), CFrame = facing * CFrame.new(side * (size.X / 2 + 0.5), (size.Y + 2) / 2, 0),
			Color = P.TreeTrunk, Collide = true }, model)
	end
	local panel = Models.makePart({ Name = "Panel", Size = Vector3.new(size.X, size.Y, 0.6), CFrame = facing * CFrame.new(0, size.Y / 2 + 2, 0),
		Color = P.UiPanelDark, Collide = true }, model)
	model.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = panel
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = P.UiPanel
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(P.UiPanel, P.UiPanelDark)
	grad.Rotation = 90
	grad.Parent = bg

	local function label(text: string, y: number, h: number, color: Color3, align: Enum.TextXAlignment): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0.05, 0, y, 0)
		t.Size = UDim2.new(0.9, 0, h, 0)
		t.Font = Config.Ui.Font
		t.TextScaled = true
		t.TextColor3 = color
		t.TextXAlignment = align
		t.Text = text
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = P.UiStroke
		stroke.Parent = t
		t.Parent = bg
		return t
	end
	label(title, 0.02, 0.1, P.UiYellow, Enum.TextXAlignment.Center)
	local rows = {}
	local rowH = 0.84 / L.Size
	for i = 1, L.Size do
		table.insert(rows, label(string.format("%d. ...", i), 0.14 + (i - 1) * rowH, rowH * 0.85, P.UiText, Enum.TextXAlignment.Left))
	end
	return rows
end

local function showOffline(board: Board)
	-- one short line per row: a single long line shrinks to unreadable with TextScaled
	local lines = { "Leaderboards", "turn on when", "the game is", "published!" }
	for i, row in board.Rows do
		row.Text = lines[i] or ""
	end
end

local function refresh(board: Board)
	local store = board.Store
	if PlayerData.isOffline() or not store then
		showOffline(board)
		return
	end
	if not budget(Enum.DataStoreRequestType.GetSortedAsync) then
		return
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, L.Size)
	end)
	if not ok or not pages then
		return
	end
	local entries = (pages :: DataStorePages):GetCurrentPage()
	local ids = {}
	for _, e in entries do
		table.insert(ids, tonumber(string.match(tostring(e.key), "%d+")) or 0)
	end
	fetchNames(ids)
	for i, row in board.Rows do
		local e = entries[i]
		if e then
			local userId = ids[i]
			row.Text = string.format("%d. %s  %s", i, nameCache[userId] or "Player", Formulas.short(tonumber(e.value) or 0))
		else
			row.Text = string.format("%d. ...", i)
		end
	end
end

local function submit(player: Player, profile: PlayerData.Profile)
	if profile.WinsEarned < L.MinWinsToList and profile.Rebirths == 0 then
		return
	end
	local mine = lastSubmitted[player.UserId]
	if not mine then
		mine = {}
		lastSubmitted[player.UserId] = mine
	end
	for _, board in boards do
		local store = board.Store
		local value = math.floor(math.min((profile :: any)[board.Field] or 0, 2 ^ 53))
		if store and mine[board.Field] ~= value and budget(Enum.DataStoreRequestType.SetIncrementSortedAsync) then
			local ok = pcall(function()
				store:SetAsync("p_" .. player.UserId, value)
			end)
			if ok then
				mine[board.Field] = value
			end
		end
	end
	if not player.Parent then
		lastSubmitted[player.UserId] = nil -- final save after leaving
	end
end

function Leaderboards.start()
	local folder = Instance.new("Folder")
	folder.Name = "Leaderboards"
	folder.Parent = workspace:WaitForChild("Map")

	local specs = {
		{ Title = "Top Wins", Field = "WinsEarned", Suffix = L.WinsSuffix, Position = L.WinsBoardPosition },
		{ Title = "Top Rebirths", Field = "Rebirths", Suffix = L.RebirthsSuffix, Position = L.RebirthsBoardPosition },
	}
	for _, spec in specs do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(Config.DataStoreName .. spec.Suffix)
		end)
		table.insert(boards, {
			Store = if ok then store else nil,
			Rows = buildBoard(spec.Title, spec.Position, folder),
			Field = spec.Field,
			Title = spec.Title,
		})
	end

	table.insert(PlayerData.SaveHooks, submit)

	task.spawn(function()
		while true do
			for _, board in boards do
				refresh(board)
			end
			task.wait(L.RefreshSeconds)
		end
	end)
end

return Leaderboards
