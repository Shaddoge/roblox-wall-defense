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
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local WallDefenseConfig = require(ReplicatedStorage.Shared.WallDefenseConfig)
local CourtAim = require(script.Parent.CourtAim)
local DashButton = require(script.Parent.DashButton)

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
	StrikeSent = Signal.new() :: Signal.Signal<Vector3, number>,
}

local player = Players.LocalPlayer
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

local function sendStrike(direction: Vector3?)
	local remote = requestStrike
	local root = getAliveCharacterParts()
	-- The cooldown is used last, so a request that cannot be sent costs nothing
	if remote == nil or direction == nil or root == nil or not strikeCooldown:TryUse() then
		return
	end
	-- The time and position ride with the request so the server can judge the
	-- strike as of the moment the Player saw the ball there, from where they
	-- stood (the server's copy of the Player trails by a third of a second)
	local clickTime = workspace:GetServerTimeNow()
	remote:FireServer(direction, clickTime, root.Position)
	Module.StrikeSent:Fire(direction, clickTime)
end

local function strikeAtScreenPoint(position: Vector3)
	local camera = workspace.CurrentCamera
	local root = getAliveCharacterParts()
	if camera == nil or root == nil or not isInCourt() then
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

local function dash()
	local remote = requestDash
	local root, humanoid = getAliveCharacterParts()
	if remote == nil or root == nil or humanoid == nil or not isInCourt() then
		return
	end

	-- Along the move input, or the way the avatar faces when standing still
	local direction = CourtAim.flatten(humanoid.MoveDirection) or CourtAim.flatten(root.CFrame.LookVector)
	if direction == nil or not dashCooldown:TryUse() then
		return
	end

	remote:FireServer(direction)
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
	elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonR1 then
		dash()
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
		OnActivated = dash,
	})
	dashButton.setProgress(1)

	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
end

function Module.init() end

function Module.start()
	task.spawn(setUpAsync)
end

return Module
