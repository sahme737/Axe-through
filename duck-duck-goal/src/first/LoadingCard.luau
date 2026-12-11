--!strict
-- The branded loading card: sky, water band, the logo, a bobbing duck and a tip. Shown while the
-- game loads (Loading.client), through teleports (TeleportService:SetTeleportGui, so the card is
-- still up when the next server loads) and briefly when a Studio server switches mode.
-- Self-contained (no Shared requires): it runs in ReplicatedFirst before anything else exists.
local TweenService = game:GetService("TweenService")

local LoadingCard = {}

local TIPS = {
	"Tip: jump under the ball near a goal to dunk it in!",
	"Tip: boost refills on its own. Use it a lot!",
	"Tip: press jump again in the air to dash into a header.",
	"Tip: dive deep, then let go to burst out of the water.",
	"Tip: the goals suck in a ball that gets close. Get it near!",
	"Tip: the glowing chevron strips push you up the wall.",
	"Tip: boost into a rival duck to BONK them!",
	"Tip: PLAY AGAIN keeps you in the pool with the same ducks.",
}

local WHITE = Color3.new(1, 1, 1)
local NAVY = Color3.fromRGB(18, 34, 78)
local LOGO = Font.fromEnum(Enum.Font.FredokaOne)
local BOLD = Font.fromName("BuilderSans", Enum.FontWeight.Bold)

local function label(parent: Instance, text: string, font: Font, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	l.Parent = parent
	return l
end

local function outline(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Parent = parent
end

-- Builds the card (not parented). `message` is the line under the logo.
function LoadingCard.build(message: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadingCard"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = WHITE
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local sky = Instance.new("UIGradient")
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 200, 255)),
		ColorSequenceKeypoint.new(0.62, Color3.fromRGB(190, 236, 255)),
		ColorSequenceKeypoint.new(0.63, Color3.fromRGB(40, 190, 200)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 110, 140)),
	})
	sky.Rotation = 90
	sky.Parent = bg

	-- foam line on the water
	local foam = Instance.new("Frame")
	foam.Name = "Foam"
	foam.AnchorPoint = Vector2.new(0, 0.5)
	foam.Position = UDim2.fromScale(0, 0.63)
	foam.Size = UDim2.new(1, 0, 0, 6)
	foam.BackgroundColor3 = WHITE
	foam.BackgroundTransparency = 0.2
	foam.BorderSizePixel = 0
	foam.Parent = bg

	local duck = label(bg, "🦆", BOLD, 120, WHITE)
	duck.Name = "Duck"
	duck.AnchorPoint = Vector2.new(0.5, 1)
	duck.Position = UDim2.fromScale(0.5, 0.66)
	duck.Size = UDim2.fromScale(0.2, 0.2)

	-- Syed's logo art once uploaded (keep in step with Config.Hud.LogoImage; this script runs before Shared loads)
	local LOGO_IMAGE = "rbxassetid://82491409763030"
	if LOGO_IMAGE ~= "" then
		duck.Visible = false
		local art = Instance.new("ImageLabel")
		art.Name = "LogoImage"
		art.BackgroundTransparency = 1
		art.Image = LOGO_IMAGE
		art.ScaleType = Enum.ScaleType.Fit
		-- the art's box ends at 0.46 and the message line starts at 0.5, so they never touch
		-- (Fit keeps the art inside its box at any screen shape)
		art.AnchorPoint = Vector2.new(0.5, 1)
		art.Position = UDim2.fromScale(0.5, 0.46)
		art.Size = UDim2.fromScale(0.8, 0.36)
		art.Parent = bg
	end
	local title = label(bg, "DUCKBALL", LOGO, 96, WHITE)
	title.Name = "Title"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.24)
	title.Size = UDim2.fromScale(0.8, 0.16)
	title.Rotation = -3
	outline(title, Color3.fromRGB(52, 26, 66), 6)
	local tg = Instance.new("UIGradient")
	tg.Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), Color3.fromRGB(255, 150, 54))
	tg.Rotation = 90
	tg.Parent = title
	title.Visible = LOGO_IMAGE == ""

	-- the loading line, in the game's title style (Config.TextFx.Title: chunky font, white-to-gold,
	-- navy outline, soft drop shadow), copied here because this runs before Shared loads
	local msgPos = if LOGO_IMAGE ~= "" then UDim2.fromScale(0.5, 0.53) else UDim2.fromScale(0.5, 0.38)
	local shadow = label(bg, message, LOGO, 44, Color3.fromRGB(8, 14, 44))
	shadow.Name = "MessageShadow"
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = msgPos + UDim2.fromOffset(0, 5)
	shadow.Size = UDim2.fromScale(0.7, 0.075)
	shadow.TextTransparency = 0.35
	outline(shadow, Color3.fromRGB(8, 14, 44), 4)
	local msg = label(bg, message, LOGO, 44, WHITE)
	msg.Name = "Message"
	msg.AnchorPoint = Vector2.new(0.5, 0.5)
	msg.Position = msgPos
	msg.Size = UDim2.fromScale(0.7, 0.075)
	outline(msg, NAVY, 4)
	local mg = Instance.new("UIGradient")
	mg.Color = ColorSequence.new(WHITE, Color3.fromRGB(255, 214, 120))
	mg.Rotation = 90
	mg.Parent = msg

	local tip = label(bg, TIPS[math.random(1, #TIPS)], LOGO, 26, WHITE)
	tip.Name = "Tip"
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromScale(0.5, 0.84)
	tip.Size = UDim2.fromScale(0.8, 0.05)
	outline(tip, Color3.fromRGB(10, 70, 100), 2)
	return gui
end

-- Starts the card's little animations (bobbing duck, moving dots). Safe to call on a card that
-- arrived from a teleport. Stops by itself when the card is destroyed.
function LoadingCard.animate(gui: ScreenGui)
	local bg = gui:FindFirstChild("Background")
	if not bg then
		return
	end
	local duck = bg:FindFirstChild("Duck")
	if duck and duck:IsA("GuiObject") then
		duck.Rotation = -8
		local bob = TweenService:Create(
			duck,
			TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Rotation = 8, Position = UDim2.fromScale(0.5, 0.645) }
		)
		bob:Play()
	end
	local msg = bg:FindFirstChild("Message")
	local shadow = bg:FindFirstChild("MessageShadow")
	if msg and msg:IsA("TextLabel") then
		local base = string.gsub(msg.Text, "%.+$", "")
		task.spawn(function()
			local n = 0
			while gui.Parent do
				n = (n % 3) + 1
				msg.Text = base .. string.rep(".", n)
				if shadow and shadow:IsA("TextLabel") then
					shadow.Text = msg.Text
				end
				task.wait(0.4)
			end
		end)
	end
end

-- Fades the card out and destroys it.
function LoadingCard.fade(gui: ScreenGui)
	local info = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, d in gui:GetDescendants() do
		if d:IsA("Frame") then
			TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then
			TweenService:Create(d, info, { ImageTransparency = 1 }):Play()
		elseif d:IsA("TextLabel") then
			TweenService:Create(d, info, { TextTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		end
	end
	task.delay(0.55, function()
		gui:Destroy()
	end)
end

return LoadingCard
