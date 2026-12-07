--!strict

--[[
	Sends the Player's strike, dash and Power Burst requests in a Court.
	Strike is M1, RT, or a tap on the world; dash is E, RB, or the touch
	button. Burst is Q, X, or its button. R and LT are reserved for parry and bound to
	nothing. The server decides everything: this only asks, and keeps the
	cooldowns locally so it never sends what the server would drop.
]]

local GuiService = game:GetService("GuiService")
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
local DashController = require(script.Parent.DashController)
local AbilityHud = require(script.Parent.AbilityHud)
local AbilitySlot = require(script.Parent.AbilitySlot)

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
local abilityHud: AbilityHud.AbilityHud? = nil
local burstBall: BasePart? = nil
local burstCapture: CourtBallMessage.Capture? = nil
local isBurstBallMoving = false
local pendingBurst: { Id: number, ExpiresAt: number }? = nil
local burstNotice = ""
local burstNoticeUntil = 0
local burstReleasedUntil = 0
local playerGui: PlayerGui? = nil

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

local function canActivateBurst(): boolean
	local energy = player:GetAttribute(PlayerAttributes.PowerBurstEnergy)
	local root = getAliveCharacterParts()
	local ball = burstBall
	return isInCourt()
		and strikeContext ~= nil
		and root ~= nil
		and ball ~= nil
		and pendingBurst == nil
		and burstCapture == nil
		and isBurstBallMoving
		and typeof(energy) == "number"
		and energy >= WallDefenseConfig.PowerBurst.EnergyCost
		and (Vector3.new(root.Position.X, ball.Position.Y, root.Position.Z) - ball.Position).Magnitude
			<= WallDefenseConfig.Strike.Radius + WallDefenseConfig.Strike.ClientToleranceStuds
end

local function updateAbilityHud()
	local hud = abilityHud
	if hud == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	if pendingBurst and now >= pendingBurst.ExpiresAt then
		pendingBurst = nil
		burstNotice = "Try again"
		burstNoticeUntil = now + 1
	end
	local amount = player:GetAttribute(PlayerAttributes.PowerBurstEnergy)
	local energy = if typeof(amount) == "number" then amount else 0
	local canShowBurstReady = isInCourt() and strikeContext ~= nil and burstBall ~= nil and isBurstBallMoving
	local root = getAliveCharacterParts()
	local cooldown = dashCooldown:GetRemaining()
	local dashState: AbilitySlot.State = if root == nil
			or not isInCourt()
			or requestDash == nil
		then "Unavailable"
		elseif cooldown > 0 then "Cooldown"
		elseif DashController.isActive() then "Unavailable"
		else "Ready"
	hud.updateDash({
		State = dashState,
		Progress = 1 - cooldown / dashCooldown.Duration,
		Text = if cooldown > 0
			then string.format("%.1fs", cooldown)
			elseif dashState == "Ready" then "Ready"
			else "Unavailable",
	})
	local detail = if typeof(amount) == "number"
		then `{math.floor(energy)}/{WallDefenseConfig.PowerBurst.EnergyCost}`
		else "Unavailable"
	local holdText = ""
	local capture = burstCapture
	local ownsCapture = capture ~= nil and capture.OwnerUserId == player.UserId
	local progress = energy / WallDefenseConfig.PowerBurst.EnergyCost
	local state: AbilitySlot.State = if root == nil
			or strikeContext == nil
			or typeof(amount) ~= "number"
		then "Unavailable"
		else "Charging"
	if root == nil then
		state = "Unavailable"
		detail = "Unavailable"
	elseif now < burstReleasedUntil then
		state = "Released"
		detail = "Released"
	elseif capture then
		local remaining = math.max(0, capture.ExpiresAt - now)
		local timer = string.format("%.1fs", remaining)
		if ownsCapture then
			state = "Active"
			progress = remaining / WallDefenseConfig.PowerBurst.HoldSeconds
			detail = timer
			holdText = timer
		else
			state = "Unavailable"
			detail = "Ball held"
			local owner = Players:GetPlayerByUserId(capture.OwnerUserId)
			holdText = `{if owner then owner.DisplayName else "Player"} aiming\n{timer}`
		end
	elseif pendingBurst then
		state = "Pending"
		detail = "Waiting..."
	elseif now < burstNoticeUntil then
		detail = burstNotice
	elseif energy >= WallDefenseConfig.PowerBurst.EnergyCost then
		state = if canShowBurstReady then "Ready" else "Unavailable"
		detail = if canShowBurstReady then "Ready" else "Ball resting"
	end
	local nearBall = root ~= nil
		and burstBall ~= nil
		and (Vector3.new(root.Position.X, burstBall.Position.Y, root.Position.Z) - burstBall.Position).Magnitude
			<= WallDefenseConfig.Strike.Radius
	hud.updateBurst({
		Visible = isInCourt() and strikeContext ~= nil,
		State = state,
		Text = detail,
		Progress = progress,
		HoldText = holdText,
		OwnsCapture = ownsCapture and now >= burstReleasedUntil,
		ShowStrikeHint = nearBall and isBurstBallMoving and capture == nil,
		Ball = burstBall,
	})
end

local function requestPowerBurst()
	if not canActivateBurst() then
		return
	end
	local context = strikeContext
	local root = getAliveCharacterParts()
	if context == nil or root == nil then
		return
	end
	lastStrikeRequestId += 1
	pendingBurst = { Id = lastStrikeRequestId, ExpiresAt = workspace:GetServerTimeNow() + 2 }
	burstNoticeUntil = 0
	updateAbilityHud()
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

local function isOverGuiButton(position: Vector3): boolean
	local gui = playerGui
	if gui == nil then
		return false
	end
	local inset = GuiService:GetGuiInset()
	for _, object in gui:GetGuiObjectsAtPosition(position.X - inset.X, position.Y - inset.Y) do
		if object:IsA("GuiButton") or object:FindFirstAncestorWhichIsA("GuiButton") then
			return true
		end
	end
	return false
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
	updateAbilityHud()
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	-- A processed input is Roblox's own UI (chat, a button) using it
	if gameProcessed then
		return
	end
	if
		(input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch)
		and isOverGuiButton(input.Position)
	then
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
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonX then
		requestPowerBurst()
	end
end

local function onInputEnded(input: InputObject, gameProcessed: boolean)
	local start = touchStarts[input]
	if start == nil then
		return
	end
	touchStarts[input] = nil
	if gameProcessed or isOverGuiButton(input.Position) then
		return
	end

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
	local gui = player:WaitForChild("PlayerGui") :: PlayerGui
	playerGui = gui

	local scope = Fusion.scoped(Fusion)
	abilityHud = AbilityHud.new(scope, gui, function()
		dash("Camera")
	end, requestPowerBurst)
	table.insert(scope, player:GetAttributeChangedSignal(PlayerAttributes.PowerBurstEnergy):Connect(updateAbilityHud))
	local courtBall = remotes:WaitForChild("CourtBall") :: RemoteEvent
	table.insert(
		scope,
		courtBall.OnClientEvent:Connect(function(message: CourtBallMessage.Message)
			local context = strikeContext
			if
				message.Kind == "Strike"
				and message.PowerStrikeTier ~= nil
				and message.Origin
				and message.Origin.UserId == player.UserId
				and context ~= nil
				and message.CourtId == context.CourtId
				and message.Generation == context.Generation
			then
				burstCapture = nil
				burstReleasedUntil = workspace:GetServerTimeNow() + 0.18
				updateAbilityHud()
			end
			local pending = pendingBurst
			local origin = message.Origin
			if pending == nil or origin == nil or origin.UserId ~= player.UserId or origin.RequestId ~= pending.Id then
				return
			end
			pendingBurst = nil
			if message.Kind == "Capture" then
				burstCapture = message.Capture
			end
			if message.Kind ~= "Capture" and message.Reason ~= "Captured" then
				burstNotice = if message.Reason == "OutOfRange" then "Move closer" else "Try again"
				burstNoticeUntil = workspace:GetServerTimeNow() + 1
			end
			updateAbilityHud()
		end)
	)
	table.insert(scope, player:GetAttributeChangedSignal(PlayerAttributes.InCourt):Connect(updateAbilityHud))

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
	local previous = strikeContext
	if
		context == nil
		or previous == nil
		or context.CourtId ~= previous.CourtId
		or context.Generation ~= previous.Generation
	then
		pendingBurst = nil
		burstCapture = nil
		burstBall = nil
		isBurstBallMoving = false
		burstNoticeUntil = 0
		burstReleasedUntil = 0
	end
	strikeContext = context
	updateAbilityHud()
end

function Module.setPowerBurstState(capture: CourtBallMessage.Capture?, ball: BasePart, isMoving: boolean)
	burstCapture = capture
	burstBall = ball
	isBurstBallMoving = isMoving
	updateAbilityHud()
end

function Module.requestFixturePowerBurst()
	if RunService:IsStudio() then
		requestPowerBurst()
	end
end

function Module.init() end

function Module.start()
	task.spawn(setUpAsync)
end

return Module
