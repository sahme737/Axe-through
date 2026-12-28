--!strict
-- The first thing anyone sees: the kit box, its eight pieces filling in while the house loads.
-- Runs before anything else is replicated, so it needs nothing from the rest of the game.
-- Goes away when the client says it is ready (PlayerGui attribute "UiReady"), or after 25 seconds whatever happens.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local INK, NAVY = Color3.fromRGB(9, 15, 28), Color3.fromRGB(26, 42, 74)
local CREAM, BRASS = Color3.fromRGB(248, 240, 222), Color3.fromRGB(233, 178, 76)
local RED, BLUE = Color3.fromRGB(222, 50, 50), Color3.fromRGB(32, 108, 226)
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local MONTSERRAT = "rbxasset://fonts/families/Montserrat.json"
local LONGEST = 25
-- the parts tree: x, y, width, height in the 420 x 150 frame
local CELLS = {
	{ 0, 0, 0.3, 0.44 },
	{ 0.33, 0, 0.34, 0.44 },
	{ 0.7, 0, 0.3, 0.44 },
	{ 0, 0.52, 0.18, 0.48 },
	{ 0.21, 0.52, 0.18, 0.48 },
	{ 0.42, 0.52, 0.18, 0.48 },
	{ 0.63, 0.52, 0.16, 0.48 },
	{ 0.82, 0.52, 0.18, 0.48 },
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()
-- the kit switches chat back on in flight; here it only must not flash over the box
for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local inst = (Instance :: any).new(class)
	for key, value in props do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local gui = new("ScreenGui", { Name = "Loading", DisplayOrder = 100, IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
gui.ScreenInsets = Enum.ScreenInsets.None
local page = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
-- a gradient on the CanvasGroup itself would tint everything in it
local wash = new("Frame", { Name = "Paint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0 }, page)
new("UIGradient", { Color = ColorSequence.new(NAVY, INK), Rotation = 75 }, wash)
local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 330), BackgroundTransparency = 1 }, page)
local camera = workspace.CurrentCamera
local height = if camera then camera.ViewportSize.Y else 720
new("UIScale", { Scale = math.clamp(height / 520, 0.6, 2) }, box)

for i, color in { RED, CREAM, BLUE } do
	new("Frame", { Position = UDim2.fromOffset((i - 1) * 9, 8), Size = UDim2.fromOffset(6, 92), BackgroundColor3 = color, BorderSizePixel = 0 }, box)
end
local function line(text: string, y: number, size: number, color: Color3, face: Font): any
	return new("TextLabel", {
		Text = text,
		Position = UDim2.fromOffset(42, y),
		Size = UDim2.new(1, -42, 0, size * 1.25),
		BackgroundTransparency = 1,
		TextSize = size,
		TextColor3 = color,
		FontFace = face,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, box)
end
local bold = Font.new(OSWALD, Enum.FontWeight.Bold)
line("TOY", -4, 46, CREAM, bold)
line("DOGFIGHT", 42, 56, BRASS, bold)

local tree = new("Frame", { Position = UDim2.fromOffset(0, 138), Size = UDim2.fromOffset(420, 130), BackgroundTransparency = 1 }, box)
new("UIStroke", { Color = Color3.fromRGB(74, 98, 142), Thickness = 3 }, tree)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, tree)
local inner = new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1 }, tree)
local cells: { any } = {}
for _, c in CELLS do
	local cell = new("Frame", {
		Position = UDim2.fromScale(c[1], c[2]),
		Size = UDim2.fromScale(c[3], c[4]),
		BackgroundColor3 = Color3.fromRGB(37, 56, 94),
		BorderSizePixel = 0,
	}, inner)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, cell)
	table.insert(cells, cell)
end
local status = line("Opening the box", 284, 16, Color3.fromRGB(172, 186, 212), Font.new(MONTSERRAT, Enum.FontWeight.SemiBold))
status.Position = UDim2.fromOffset(0, 284)
status.Size = UDim2.new(1, 0, 0, 22)
status.TextXAlignment = Enum.TextXAlignment.Center
gui.Parent = playerGui

local filled = 0
local function fill(count: number)
	while filled < math.min(count, #cells) do
		filled += 1
		TweenService:Create(cells[filled], TweenInfo.new(0.35, Enum.EasingStyle.Back), { BackgroundColor3 = BRASS }):Play()
	end
end

local start = os.clock()
while not playerGui:GetAttribute("UiReady") and os.clock() - start < LONGEST do
	local t = os.clock() - start
	-- seven pieces come steadily, the last one only when everything is really there
	local steps = math.floor(t / 0.35)
	if not game:IsLoaded() then
		steps = math.min(steps, 5)
	end
	fill(math.min(steps, 7))
	if t > 3 then
		status.Text = "Setting out the house"
	end
	task.wait(0.1)
end
fill(#cells)
status.Text = "Ready"
task.wait(0.35)
local fade = TweenService:Create(page, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { GroupTransparency = 1 })
fade:Play()
task.wait(0.5) -- not Completed: if the tween were ever cut short this page would stay for good
gui:Destroy()
