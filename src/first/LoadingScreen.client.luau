--!strict

--[[
	Replaces Roblox's loading screen and covers the game until it is ready to
	play: the place has replicated, the assets in PreloadAssets have
	downloaded, and the server has loaded this Player's saved data.

	It runs from ReplicatedFirst, before ReplicatedStorage arrives, so it is
	built from plain Instances rather than Fusion and requires shared modules
	only after the game has loaded.
]]

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GAME_TITLE = "Arena Template"
-- Long enough that a fast load reads as a deliberate screen, not a flicker
local MINIMUM_SECONDS = 1
local SLOW_LOAD_SECONDS = 10
local FADE_SECONDS = 0.3
local SPINNER_DEGREES_PER_SECOND = 360

local BACKGROUND_COLOR = Color3.fromRGB(15, 15, 15)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local MUTED_TEXT_COLOR = Color3.fromRGB(170, 170, 170)

local startTime = os.clock()
local localPlayer = Players.LocalPlayer

local screen = Instance.new("ScreenGui")
screen.Name = "LoadingScreen"
screen.ResetOnSpawn = false
-- Covers the top bar area too, and stays above every other ScreenGui
screen.ScreenInsets = Enum.ScreenInsets.None
screen.DisplayOrder = 100

local background = Instance.new("Frame")
background.Name = "Background"
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = BACKGROUND_COLOR
background.BorderSizePixel = 0
background.Parent = screen

local title = Instance.new("TextLabel")
title.Name = "Title"
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.Position = UDim2.new(0.5, 0, 0.5, -40)
title.Size = UDim2.new(1, -40, 0, 48)
title.BackgroundTransparency = 1
title.Text = GAME_TITLE
title.TextColor3 = TEXT_COLOR
title.TextSize = 40
title.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
title.Parent = background

local spinner = Instance.new("Frame")
spinner.Name = "Spinner"
spinner.AnchorPoint = Vector2.new(0.5, 0.5)
spinner.Position = UDim2.new(0.5, 0, 0.5, 24)
spinner.Size = UDim2.fromOffset(32, 32)
spinner.BackgroundTransparency = 1
spinner.Parent = background

-- A ring with one bright quarter, drawn so the template ships no image asset
local ring = Instance.new("UIStroke")
ring.Thickness = 4
ring.Color = TEXT_COLOR
ring.Parent = spinner
local ringGradient = Instance.new("UIGradient")
ringGradient.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.25, 0),
	NumberSequenceKeypoint.new(0.26, 0.8),
	NumberSequenceKeypoint.new(1, 0.8),
})
ringGradient.Parent = ring
local ringCorner = Instance.new("UICorner")
ringCorner.CornerRadius = UDim.new(1, 0)
ringCorner.Parent = spinner

local status = Instance.new("TextLabel")
status.Name = "Status"
status.AnchorPoint = Vector2.new(0.5, 0)
status.Position = UDim2.new(0.5, 0, 0.5, 56)
status.Size = UDim2.new(1, -40, 0, 24)
status.BackgroundTransparency = 1
status.Text = "Loading..."
status.TextColor3 = MUTED_TEXT_COLOR
status.TextSize = 18
status.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
status.Parent = background

screen.Parent = localPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local spinConnection: RBXScriptConnection? = nil
if not GuiService.ReducedMotionEnabled then
	spinConnection = RunService.RenderStepped:Connect(function(deltaTime)
		spinner.Rotation = (spinner.Rotation + SPINNER_DEGREES_PER_SECOND * deltaTime) % 360
	end)
end

local isFinished = false
task.delay(SLOW_LOAD_SECONDS, function()
	if not isFinished then
		status.Text = "Still loading..."
	end
end)

local function preloadAssetsAsync()
	local PreloadAssets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PreloadAssets"))

	-- PreloadAsync loads the content an Instance points at, so each asset gets
	-- a temporary Instance of the kind that uses it
	local instances: { Instance } = {}
	for _, imageId in PreloadAssets.Images do
		local image = Instance.new("ImageLabel")
		image.Image = imageId
		table.insert(instances, image)
	end
	for _, soundId in PreloadAssets.Sounds do
		local sound = Instance.new("Sound")
		sound.SoundId = soundId
		table.insert(instances, sound)
	end
	for _, font in PreloadAssets.Fonts do
		local label = Instance.new("TextLabel")
		label.FontFace = font
		table.insert(instances, label)
	end

	if #instances > 0 then
		ContentProvider:PreloadAsync(instances)
	end
	for _, instance in instances do
		instance:Destroy()
	end
end

local function waitForDataAsync()
	local PlayerAttributes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlayerAttributes"))

	-- The server kicks the Player if their data cannot load, so this never
	-- waits forever for a Player still in the game
	while localPlayer:GetAttribute(PlayerAttributes.DataLoaded) ~= true do
		localPlayer:GetAttributeChangedSignal(PlayerAttributes.DataLoaded):Wait()
	end
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end

status.Text = "Loading assets..."
preloadAssetsAsync()

status.Text = "Loading your data..."
waitForDataAsync()

local remainingSeconds = MINIMUM_SECONDS - (os.clock() - startTime)
if remainingSeconds > 0 then
	task.wait(remainingSeconds)
end
isFinished = true

if not GuiService.ReducedMotionEnabled then
	local fadeInfo = TweenInfo.new(FADE_SECONDS)
	TweenService:Create(title, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(status, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(ring, fadeInfo, { Transparency = 1 }):Play()
	local backgroundFade = TweenService:Create(background, fadeInfo, { BackgroundTransparency = 1 })
	backgroundFade:Play()
	backgroundFade.Completed:Wait()
end

if spinConnection ~= nil then
	spinConnection:Disconnect()
end
screen:Destroy()
