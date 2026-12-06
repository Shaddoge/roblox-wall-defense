--!strict

--[[
	Sends the Player's strike and dash requests while they are in a Court.
	Strike is M1, RT, or a tap on the world; dash is E, RB, or the touch
	button. R and LT are reserved for the experimental parry and bound to
	nothing. The server decides everything: this only asks, and keeps the
	cooldowns locally so it never sends what the server would drop.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage.Packages.fusion)
local Signal = require(ReplicatedStorage.Packages.signal)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local CourtBallMessage = require(ReplicatedStorage.Shared.CourtBallMessage)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtAim = require(script.Parent.CourtAim)
local DashButton = require(script.Parent.DashButton)
local DashController = require(script.Parent.DashController)

-- Where a dash with no move input goes: toward the pointer, or along the camera
-- for devices that have no pointer
type AimSource = "Pointer" | "Camera"

type TouchStart = {
	Position: Vector3,
	Time: number,
}

-- A touch that moves or lingers longer than this is a camera drag or the
-- thumbstick, not a strike
local TAP_MAX_SECONDS = 0.3
local TAP_MAX_TRAVEL_PIXELS = 10

local Module = {
	-- Fires with the world aim and the server time of the click when a strike
	-- request is sent, so the swing and the ball can react at once. The server
	-- still decides whether the strike happened.
	StrikeSent = Signal.new() :: Signal.Signal<Vector3, number, number>,
}

local player = Players.LocalPlayer
-- The Court and Ball generation the client is drawing; nil until a Sync arrives
local strikeContext: CourtBallMessage.Context? = nil
local lastStrikeRequestId = 0
local strikeCooldown = Cooldown.new(WallDefenseConfig.Strike.CooldownSeconds)
local dashCooldown = Cooldown.new(WallDefenseConfig.Dash.CooldownSeconds)
local touchStarts: { [InputObject]: TouchStart? } = {}
local requestStrike: RemoteEvent? = nil
local requestDash: RemoteEvent? = nil
local dashButton: DashButton.DashButton? = nil
local cooldownConnection: RBXScriptConnection? = nil

local function isInCourt(): boolean
	return player:GetAttribute(PlayerAttributes.InCourt) == true
end

local function getAliveCharacterParts(): (BasePart?, Humanoid?)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return nil, nil
	end
	return root, humanoid
end

--[[
	Sends a strike request. holdSeconds is for Studio fixtures only: it delays
	the send, with everything captured at the click, to reproduce a request
	that is still in flight when the Ball or character is replaced.
]]
local function sendStrike(direction: Vector3?, holdSeconds: number?)
	local remote = requestStrike
	local root = getAliveCharacterParts()
	local context = strikeContext
	-- The cooldown is used last, so a request that cannot be sent costs nothing
	if remote == nil or direction == nil or root == nil or context == nil or not strikeCooldown:TryUse() then
		return
	end
	-- The time and position ride with the request so the server can judge the
	-- strike as of the moment the Player saw the ball there, from where they
	-- stood (the server's copy of the Player trails by a third of a second)
	local clickTime = workspace:GetServerTimeNow()
	lastStrikeRequestId += 1
	local requestId = lastStrikeRequestId
	local position = root.Position
	local character = player.Character
	local function fire()
		remote:FireServer(
			direction,
			clickTime,
			position,
			requestId,
			context.CourtId,
			context.Generation,
			character,
			context.CourseId,
			context.CaptureId
		)
	end
	if holdSeconds then
		task.delay(holdSeconds, fire)
	else
		fire()
	end
	Module.StrikeSent:Fire(direction, clickTime, requestId)
end

-- With shift lock the mouse is pinned to the middle of the screen and the
-- avatar turns to face the camera, so aim where the avatar faces instead of
-- wherever the pointer reads
local function isShiftLocked(): boolean
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end

local function strikeAtScreenPoint(position: Vector3)
	local camera = workspace.CurrentCamera
	local root = getAliveCharacterParts()
	if camera == nil or root == nil or not isInCourt() then
		return
	end

	if isShiftLocked() then
		sendStrike(CourtAim.flatten(root.CFrame.LookVector))
		return
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	sendStrike(CourtAim.fromRay(ray, root.Position))
end

-- Controllers have no pointer, so the strike goes where the camera looks
local function strikeAlongCamera()
	local camera = workspace.CurrentCamera
	local root = getAliveCharacterParts()
	if camera == nil or root == nil or not isInCourt() then
		return
	end

	sendStrike(CourtAim.flatten(camera.CFrame.LookVector))
end

local function showDashRecharge()
	local button = dashButton
	if button == nil then
		return
	end

	if cooldownConnection ~= nil then
		cooldownConnection:Disconnect()
	end
	cooldownConnection = RunService.RenderStepped:Connect(function()
		local remaining = dashCooldown:GetRemaining()
		button.setProgress(1 - remaining / dashCooldown.Duration)
		if remaining <= 0 and cooldownConnection ~= nil then
			cooldownConnection:Disconnect()
			cooldownConnection = nil
		end
	end)
end

-- The horizontal direction the Player is aiming, which is also where a strike would go
local function getAimDirection(root: BasePart, aimSource: AimSource): Vector3?
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil
	end

	if aimSource == "Pointer" then
		if isShiftLocked() then
			return CourtAim.flatten(root.CFrame.LookVector)
		end
		local pointer = UserInputService:GetMouseLocation()
		return CourtAim.fromRay(camera:ViewportPointToRay(pointer.X, pointer.Y), root.Position)
	end
	return CourtAim.flatten(camera.CFrame.LookVector)
end

--[[
	The dash starts on this client at once and the server is only told, so the
	cooldown and the request go together and a dash that cannot start costs
	nothing. The direction is the move input (MoveDirection is already relative
	to the camera on every device), else the aim, else the way the avatar faces.
]]
local function dash(aimSource: AimSource)
	local remote = requestDash
	local root, humanoid = getAliveCharacterParts()
	if remote == nil or root == nil or humanoid == nil or not isInCourt() or DashController.isActive() then
		return
	end

	local direction = CourtAim.flatten(humanoid.MoveDirection)
		or getAimDirection(root, aimSource)
		or CourtAim.flatten(root.CFrame.LookVector)
	if direction == nil or not dashCooldown:TryUse() then
		return
	end

	local requestId = DashController.begin(direction)
	if requestId == nil then
		return
	end
	remote:FireServer(requestId, direction)
	showDashRecharge()
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	-- A processed input is Roblox's own UI (chat, a button) using it
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		strikeAtScreenPoint(input.Position)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		touchStarts[input] = { Position = input.Position, Time = os.clock() }
	elseif input.KeyCode == Enum.KeyCode.E then
		dash("Pointer")
	elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
		dash("Camera")
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		strikeAlongCamera()
	end
end

local function onInputEnded(input: InputObject)
	local start = touchStarts[input]
	if start == nil then
		return
	end
	touchStarts[input] = nil

	local isTap = os.clock() - start.Time <= TAP_MAX_SECONDS
		and (input.Position - start.Position).Magnitude <= TAP_MAX_TRAVEL_PIXELS
	if isTap then
		strikeAtScreenPoint(input.Position)
	end
end

local function setUpAsync()
	local remotes = ReplicatedStorage.Shared:WaitForChild("Remotes")
	requestStrike = remotes:WaitForChild("RequestStrike") :: RemoteEvent
	requestDash = remotes:WaitForChild("RequestDash") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local isInCourtValue: Fusion.Value<boolean> = scope:Value(isInCourt())
	local isTouchValue: Fusion.Value<boolean> =
		scope:Value(UserInputService.PreferredInput == Enum.PreferredInput.Touch)

	table.insert(
		scope,
		player:GetAttributeChangedSignal(PlayerAttributes.InCourt):Connect(function()
			isInCourtValue:set(isInCourt())
		end)
	)
	table.insert(
		scope,
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			isTouchValue:set(UserInputService.PreferredInput == Enum.PreferredInput.Touch)
		end)
	)

	dashButton = DashButton.new(scope, {
		Parent = playerGui,
		IsVisible = scope:Computed(function(use)
			return use(isInCourtValue) and use(isTouchValue)
		end),
		OnActivated = function()
			dash("Camera")
		end,
	})
	dashButton.setProgress(1)

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("PowerBurstFixtureCaptureAt"):Connect(function()
			local captureAt = player:GetAttribute("PowerBurstFixtureCaptureAt")
			if typeof(captureAt) ~= "number" or captureAt <= workspace:GetServerTimeNow() then
				return
			end
			task.delay(captureAt - workspace:GetServerTimeNow(), function()
				if player:GetAttribute("PowerBurstFixtureCaptureAt") == captureAt then
					Module.requestFixturePowerBurst()
				end
			end)
		end)
		local swingAtAttribute = "StrikeFixtureSwingAt"
		player:GetAttributeChangedSignal(swingAtAttribute):Connect(function()
			local swingAt = player:GetAttribute(swingAtAttribute)
			if typeof(swingAt) ~= "number" or swingAt <= workspace:GetServerTimeNow() then
				return
			end
			local character = player.Character
			task.delay(swingAt - workspace:GetServerTimeNow(), function()
				if
					player:GetAttribute(swingAtAttribute) ~= swingAt
					or player.Character ~= character
					or not isInCourt()
				then
					return
				end
				local root = getAliveCharacterParts()
				local hold = player:GetAttribute("StrikeFixtureHoldSeconds")
				if root then
					sendStrike(CourtAim.flatten(root.CFrame.LookVector), if typeof(hold) == "number" then hold else nil)
				end
			end)
		end)
	end
end

--[[
	Sets the Court, Ball generation and server course that strike requests
	name, from what CourtBallController is drawing. Nil stops strikes being
	sent, since the server could only refuse them.
]]
function Module.setStrikeContext(context: CourtBallMessage.Context?)
	strikeContext = context
end

function Module.requestFixturePowerBurst()
	if not RunService:IsStudio() or not isInCourt() then
		return
	end
	local context = strikeContext
	local root = getAliveCharacterParts()
	if context == nil or root == nil then
		return
	end
	lastStrikeRequestId += 1
	local remote = ReplicatedStorage.Shared.Remotes.RequestPowerBurst :: RemoteEvent
	remote:FireServer(
		workspace:GetServerTimeNow(),
		root.Position,
		lastStrikeRequestId,
		context.CourtId,
		context.Generation,
		player.Character,
		context.CourseId
	)
end

function Module.init() end

function Module.start()
	task.spawn(setUpAsync)
end

return Module
