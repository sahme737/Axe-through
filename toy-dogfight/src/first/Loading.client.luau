--!strict
-- The first thing anyone sees: the name of the game and a runway that fills while the house loads.
-- Runs before anything else is replicated, so it needs nothing from the rest of the game.
-- Goes away when the client says it is ready (PlayerGui attribute "UiReady"), or after 25 seconds whatever happens.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

-- the same look as Config/Theme, which is not here yet
local INK, PLATE, RAISED = Color3.fromRGB(12, 15, 19), Color3.fromRGB(30, 34, 38), Color3.fromRGB(58, 64, 70)
local LETTERS, SOFT, ACCENT = Color3.fromRGB(240, 236, 226), Color3.fromRGB(172, 178, 186), Color3.fromRGB(242, 142, 34)
local FACE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold)
local LONGEST = 25
local LIGHTS = 12 -- lamps along the runway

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
new("UIGradient", {
	Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PLATE), ColorSequenceKeypoint.new(1, INK) }),
	Rotation = 80,
}, wash)
local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 330), BackgroundTransparency = 1 }, page)
local camera = workspace.CurrentCamera
local scale = new("UIScale", {}, box)
local function fit() -- a phone reports its real size a moment late
	scale.Scale = math.clamp((if camera then camera.ViewportSize.Y else 720) / 520, 0.6, 2)
end
fit()
if camera then
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

local function line(text: string, y: number, size: number, color: Color3): any
	local label = new("TextLabel", {
		Text = text,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, size),
		BackgroundTransparency = 1,
		TextSize = size,
		TextColor3 = color,
		FontFace = FACE,
	}, box)
	return label
end
line("TOY", 0, 92, LETTERS)
line("DOGFIGHT", 76, 124, LETTERS)

local lamps: { any } = {}
for i = 1, LIGHTS do
	local lamp = new("Frame", { Position = UDim2.fromOffset(20 + (i - 1) * 51, 236), Size = UDim2.fromOffset(38, 6), BackgroundColor3 = RAISED, BorderSizePixel = 0 }, box)
	table.insert(lamps, lamp)
end
local status = line("Winding up the propeller", 272, 24, SOFT)
gui.Parent = playerGui

local filled = 0
local function fill(count: number)
	while filled < math.min(count, #lamps) do
		filled += 1
		TweenService:Create(lamps[filled], TweenInfo.new(0.3, Enum.EasingStyle.Back), { BackgroundColor3 = ACCENT }):Play()
	end
end

local start = os.clock()
while not playerGui:GetAttribute("UiReady") and os.clock() - start < LONGEST do
	local t = os.clock() - start
	-- the lamps come on steadily, the last one only when everything is really there
	local steps = math.floor(t / 0.25)
	if not game:IsLoaded() then
		steps = math.min(steps, LIGHTS - 3)
	end
	fill(math.min(steps, LIGHTS - 1))
	if t > 3 then
		status.Text = "Clearing the runway"
	end
	task.wait(0.1)
end
fill(#lamps)
status.Text = "Ready!"
task.wait(0.35)
local fade = TweenService:Create(page, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { GroupTransparency = 1 })
fade:Play()
task.wait(0.5) -- not Completed: if the tween were ever cut short this page would stay for good
gui:Destroy()
