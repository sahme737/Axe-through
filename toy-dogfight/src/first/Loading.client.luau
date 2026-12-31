--!strict
-- The first thing anyone sees: the name of the game over a picture of the story, a runway that fills while things load, and a tip.
-- How far it is, the tip and the picture come from client/Fetch as attributes of PlayerGui: UiProgress 0..1, UiTip, UiPicture. UiGone tells it that the page goes.
-- The name is the picture LOGO; until that has loaded, or when it never does, the same place holds it in letters.
-- Runs before anything else is replicated, so it needs nothing from the rest of the game.
-- Goes away when the client says it is ready (PlayerGui attribute "UiReady"), or after 25 seconds whatever happens.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

-- the same look as Config/Theme, which is not here yet
local INK, PLATE, RAISED = Color3.fromRGB(12, 15, 19), Color3.fromRGB(30, 34, 38), Color3.fromRGB(58, 64, 70)
local LETTERS, SOFT, ACCENT = Color3.fromRGB(240, 236, 226), Color3.fromRGB(172, 178, 186), Color3.fromRGB(242, 142, 34)
local FACE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold)
local LOGO = "rbxassetid://95202260016264" -- the name of the game with its planes; written by tools/paste_ids.py
local CREAM, ORANGE = Color3.fromRGB(255, 241, 220), Color3.fromRGB(255, 138, 24) -- the two colours of that picture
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

local gui = new(
	"ScreenGui",
	{ Name = "Loading", DisplayOrder = 100, IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }
)
gui.ScreenInsets = Enum.ScreenInsets.None
local page = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
-- a gradient on the CanvasGroup itself would tint everything in it
local wash = new(
	"Frame",
	{ Name = "Paint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0 },
	page
)
new("UIGradient", {
	Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, PLATE), ColorSequenceKeypoint.new(1, INK) }),
	Rotation = 80,
}, wash)
local art = new(
	"ImageLabel",
	{
		Name = "Art",
		Image = "",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 0,
	},
	page
)
local box = new(
	"Frame",
	{
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 418),
		BackgroundTransparency = 1,
	},
	page
)
local camera = workspace.CurrentCamera
local scale = new("UIScale", {}, box)
local function fit() -- a phone reports its real size a moment late
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(size.Y / 500, size.X / 700), 0.5, 2.4)
end
fit()
if camera then
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

local function line(text: string, y: number, size: number, color: Color3, parent: Instance?): any
	local label = new("TextLabel", {
		Text = text,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, size),
		BackgroundTransparency = 1,
		TextSize = size,
		TextColor3 = color,
		FontFace = FACE,
	}, parent or box)
	return label
end

-- one place for the picture and the letters, so that nothing moves when one takes over from the other
local name = new("Frame", { Name = "Title", Size = UDim2.fromOffset(640, 320), BackgroundTransparency = 1 }, box)
local words = { line("POCKET", 62, 78, CREAM, name), line("AIR FORCE", 144, 100, ORANGE, name) }
local logo = new("ImageLabel", {
	Name = "Logo",
	Image = LOGO,
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ImageTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 2,
}, name)
if LOGO ~= "" then
	task.spawn(function()
		local here = false
		ContentProvider:PreloadAsync({ logo }, function(_, status: Enum.AssetFetchStatus)
			here = status == Enum.AssetFetchStatus.Success
		end)
		if here then
			TweenService:Create(logo, TweenInfo.new(0.25), { ImageTransparency = 0 }):Play()
			for _, word in words do
				TweenService:Create(word, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
			end
		end
	end)
end

local lamps: { any } = {}
for i = 1, LIGHTS do
	local lamp = new(
		"Frame",
		{
			Position = UDim2.fromOffset(20 + (i - 1) * 51, 332),
			Size = UDim2.fromOffset(38, 6),
			BackgroundColor3 = RAISED,
			BorderSizePixel = 0,
		},
		box
	)
	table.insert(lamps, lamp)
end
local status = line("Winding up the propeller", 349, 24, SOFT)
local tip = line("", 383, 26, LETTERS)
tip.Name = "Tip"
gui.Parent = playerGui

local filled = 0
local function fill(count: number)
	while filled < math.min(count, #lamps) do
		filled += 1
		TweenService:Create(lamps[filled], TweenInfo.new(0.3, Enum.EasingStyle.Back), { BackgroundColor3 = ACCENT }):Play()
	end
end

local start = os.clock()
-- The lamp after the last lit one breathes: the page is alive even when a slow line keeps it waiting
local function alive(t: number)
	local lamp = lamps[math.min(filled + 1, #lamps)]
	local breath = 0.5 - 0.5 * math.cos(t * 4)
	lamp.BackgroundColor3 = RAISED:Lerp(ACCENT, breath * 0.6)
end
local function dress()
	local words, picture = playerGui:GetAttribute("UiTip"), playerGui:GetAttribute("UiPicture")
	if type(words) == "string" and tip.Text ~= words then
		tip.Text = words
		tip.TextTransparency = 1
		TweenService:Create(tip, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
	end
	if type(picture) == "string" and picture ~= "" and art.Image ~= picture then
		art.Image = picture
		task.spawn(function()
			ContentProvider:PreloadAsync({ art })
			TweenService:Create(art, TweenInfo.new(0.8), { ImageTransparency = 0.86 }):Play() -- faint: the name before it is bright and full
		end)
	end
end
while not playerGui:GetAttribute("UiReady") and os.clock() - start < LONGEST do
	local t = os.clock() - start
	-- two lamps for the game itself, then as much as is really there; the last one when all of it is
	local share = playerGui:GetAttribute("UiProgress")
	fill(
		math.min(
			if type(share) == "number" then 2 + math.floor(share * (LIGHTS - 2)) else math.floor(t / 0.5),
			if share then LIGHTS - 1 else 2
		)
	)
	alive(t)
	dress()
	if t > 3 then
		status.Text = "Clearing the runway"
	end
	task.wait()
end
playerGui:SetAttribute("UiGone", true)
fill(#lamps)
status.Text = "Ready!"
-- slow at first: if the place behind it is still dark for a moment, nobody sees that
local fade = TweenService:Create(page, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 })
fade:Play()
task.wait(0.95) -- not Completed: if the tween were ever cut short this page would stay for good
gui:Destroy()
