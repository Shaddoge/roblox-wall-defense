--!strict

--[[
	The Free Spin wheels in the Lobby. For each wheel this client builds the
	segments from FreeSpinConfig, a prompt that shows while the local Player
	has spins, and the countdown above it. All of it is local: the countdown
	is personal, and a spin turns only the spinning Player's copy of the
	wheel, so Players never wait for each other. The server picks the Prize
	and checks the Player stands at a wheel; the wheel then turns to land on
	that Prize's segment.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local FreeSpinConfig = require(ReplicatedStorage.Shared.FreeSpinConfig)
local FreeSpinWheel = require(ReplicatedStorage.Shared.FreeSpinWheel)
local LobbyResults = require(ReplicatedStorage.Shared.LobbyResults)
local PlayerDataController = require(script.Parent.PlayerDataController)
local PlayerDataState = require(ReplicatedStorage.Shared.PlayerDataState)

local peek = Fusion.peek

-- Keep in sync with REQUEST_COOLDOWN_SECONDS in FreeSpinService
local REQUEST_COOLDOWN_SECONDS = 1
local SPIN_SECONDS = 4
local FULL_TURNS = 5
-- How far from its segment's center the wheel may stop, as a share of the
-- segment's width, so it never stops on a divider
local LANDING_SPREAD = 0.35
local RESULT_SECONDS = 3
local SEGMENT_COLORS = {
	Color3.fromRGB(239, 83, 80),
	Color3.fromRGB(66, 165, 245),
	Color3.fromRGB(102, 187, 106),
	Color3.fromRGB(255, 202, 40),
	Color3.fromRGB(171, 71, 188),
	Color3.fromRGB(255, 138, 101),
}
local LINE_COLOR = Color3.fromRGB(40, 40, 48)
local FULL_TURN = 2 * math.pi

local Module = {}

-- Undoes each set-up wheel's connections and prompt, keyed by the wheel
local cleanups: { [Instance]: () -> () } = {}
local random = Random.new()

local function formatChance(chance: number): string
	return if chance % 1 == 0 then `{chance}%` else `{string.format("%.1f", chance)}%`
end

local function formatCountdown(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function describeSpins(data: PlayerDataState.Data?): string
	if data == nil then
		return ""
	end
	local spins = `Free Spins: {data.FreeSpins} / {FreeSpinConfig.MaxSpins}`
	if data.NextFreeSpinAt == nil then
		return `{spins}\nSpins are full`
	end
	return `{spins}\nNext in {formatCountdown(data.NextFreeSpinAt - workspace:GetServerTimeNow())}`
end

--[[
	A transparent frame covering the whole face, turned clockwise by degrees.
	GuiObjects turn around their own center, so a child placed above the
	center of this frame sits on the line at that angle.
]]
local function createArm(face: SurfaceGui, degrees: number): Frame
	local arm = Instance.new("Frame")
	arm.AnchorPoint = Vector2.new(0.5, 0.5)
	arm.Position = UDim2.fromScale(0.5, 0.5)
	arm.Size = UDim2.fromScale(1, 1)
	arm.BackgroundTransparency = 1
	arm.Rotation = degrees
	arm.Parent = face
	return arm
end

-- Segment index's center is (index - 0.5) segment widths clockwise from the top
local function buildFace(face: SurfaceGui)
	-- A wheel that streams back in may still hold the segments built before
	face:ClearAllChildren()

	local segmentDegrees = 360 / #FreeSpinConfig.Prizes
	for index, prize in FreeSpinConfig.Prizes do
		local divider = Instance.new("Frame")
		divider.AnchorPoint = Vector2.new(0.5, 0)
		divider.Position = UDim2.fromScale(0.5, 0)
		divider.Size = UDim2.fromScale(0.012, 0.5)
		divider.BorderSizePixel = 0
		divider.BackgroundColor3 = LINE_COLOR
		divider.Parent = createArm(face, (index - 1) * segmentDegrees)

		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.2)
		label.Size = UDim2.fromScale(0.26, 0.16)
		label.BackgroundColor3 = SEGMENT_COLORS[(index - 1) % #SEGMENT_COLORS + 1]
		label.Text = `{prize.Amount} Coins\n{formatChance(prize.Chance)}`
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.4
		label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
		label.Parent = createArm(face, (index - 0.5) * segmentDegrees)

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.2, 0)
		corner.Parent = label
	end

	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromScale(0.12, 0.12)
	hub.BackgroundColor3 = LINE_COLOR
	hub.Parent = face

	local hubCorner = Instance.new("UICorner")
	hubCorner.CornerRadius = UDim.new(0.5, 0)
	hubCorner.Parent = hub
end

local function setUpWheelAsync(wheel: Instance)
	local base = wheel:WaitForChild("Base") :: BasePart
	local disc = wheel:WaitForChild("Disc") :: BasePart
	local face = disc:WaitForChild("Face") :: SurfaceGui
	local pointer = wheel:WaitForChild("Pointer") :: BasePart
	local countdown = pointer:WaitForChild("Countdown") :: BillboardGui
	local countdownText = countdown:WaitForChild("Text") :: TextLabel
	if wheel.Parent == nil then
		return
	end

	local useFreeSpin = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("UseFreeSpin") :: RemoteFunction
	local requestCooldown = Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	local restCFrame = disc.CFrame
	local axis = Vector3.FromNormalId(face.Face)
	-- Counterclockwise turn of the Disc as seen from its face, in radians;
	-- the segment at this clockwise angle sits under the Pointer
	local angle = 0
	local isSpinning = false
	local isRemoved = false
	local resultText = ""
	local resultUntil = 0

	buildFace(face)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Spin"
	prompt.ObjectText = "Free Spin"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = FreeSpinWheel.PromptDistance
	-- The Disc stands between the Base and Players in front of the wheel
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = base

	local function setAngle(newAngle: number)
		angle = newAngle
		disc.CFrame = restCFrame * CFrame.fromAxisAngle(axis, angle)
	end

	-- Turns clockwise through several full turns to stop inside the segment
	local function spinToAsync(prizeIndex: number)
		local segmentAngle = FULL_TURN / #FreeSpinConfig.Prizes
		local target = (prizeIndex - 0.5 + random:NextNumber(-LANDING_SPREAD, LANDING_SPREAD)) * segmentAngle
		local startAngle = angle
		local endAngle = startAngle - FULL_TURNS * FULL_TURN - (startAngle - target) % FULL_TURN

		local elapsed = 0
		while elapsed < SPIN_SECONDS and not isRemoved do
			elapsed += RunService.Heartbeat:Wait()
			local alpha = TweenService:GetValue(
				math.min(elapsed / SPIN_SECONDS, 1),
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			)
			setAngle(startAngle + (endAngle - startAngle) * alpha)
		end
		if not isRemoved then
			setAngle(endAngle % FULL_TURN)
		end
	end

	local function showResult(text: string)
		resultText = text
		resultUntil = os.clock() + RESULT_SECONDS
	end

	local triggeredConnection = prompt.Triggered:Connect(function()
		if isSpinning or not requestCooldown:TryUse() then
			return
		end
		isSpinning = true
		local releaseCoins = PlayerDataController.holdCoins()
		task.spawn(function()
			local success, response = pcall(function()
				return useFreeSpin:InvokeServer()
			end)
			local result = (if success then response else { Success = false }) :: LobbyResults.SpinResult
			if result.Success then
				spinToAsync(result.PrizeIndex)
				showResult(`You won {result.Amount} Coins!`)
			else
				showResult("The spin did not go through.")
			end
			releaseCoins()
			isSpinning = false
		end)
	end)

	local heartbeatConnection = RunService.Heartbeat:Connect(function()
		local data = peek(PlayerDataController.Data)
		prompt.Enabled = data ~= nil and data.FreeSpins > 0 and not isSpinning
		if isSpinning then
			countdownText.Text = "Spinning..."
		elseif os.clock() < resultUntil then
			countdownText.Text = resultText
		else
			countdownText.Text = describeSpins(data)
		end
	end)

	cleanups[wheel] = function()
		isRemoved = true
		triggeredConnection:Disconnect()
		heartbeatConnection:Disconnect()
		prompt:Destroy()
	end
end

local function onWheelAdded(wheel: Instance)
	if cleanups[wheel] == nil then
		task.spawn(setUpWheelAsync, wheel)
	end
end

-- Also runs when a wheel streams out; it is set up again when it streams in
local function onWheelRemoved(wheel: Instance)
	local cleanup = cleanups[wheel]
	if cleanup ~= nil then
		cleanups[wheel] = nil
		cleanup()
	end
end

function Module.init() end

function Module.start()
	CollectionService:GetInstanceAddedSignal(FreeSpinWheel.Tag):Connect(onWheelAdded)
	CollectionService:GetInstanceRemovedSignal(FreeSpinWheel.Tag):Connect(onWheelRemoved)
	for _, wheel in CollectionService:GetTagged(FreeSpinWheel.Tag) do
		onWheelAdded(wheel)
	end
end

return Module
