--!strict

--[[
	The Auto Queue toggle on the left edge. On keeps the Player queued for
	Arena, now and after every Match; Off opts them out. It shows in the Lobby
	and in Free Battle, and hides during an Arena Match.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PredictedToggle = require(script.Parent.PredictedToggle)
local ToggleColors = require(script.Parent.ToggleColors)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

-- Keep in sync with REQUEST_COOLDOWN_SECONDS in QueueService
local REQUEST_COOLDOWN_SECONDS = 0.25
local BUTTON_SIZE = UDim2.fromOffset(170, 48)
local BUTTON_TEXT_SIZE = 20

local Module = {}

local player = Players.LocalPlayer

local function isInMatch(): boolean
	return player:GetAttribute(PlayerAttributes.Team) ~= nil
end

local function buildHudAsync()
	local setLeaveQueue = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("SetLeaveQueue") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local isVisible: Fusion.Value<boolean> = scope:Value(not isInMatch())
	-- The server stores the opt-out, so Auto Queue is on when it is off
	local leaveQueue = PredictedToggle.new(scope, {
		AttributeName = PlayerAttributes.LeaveQueue,
		Remote = setLeaveQueue,
		CooldownSeconds = REQUEST_COOLDOWN_SECONDS,
	})

	table.insert(
		scope,
		player:GetAttributeChangedSignal(PlayerAttributes.Team):Connect(function()
			isVisible:set(not isInMatch())
		end)
	)

	scope:New("ScreenGui")({
		Name = "AutoQueueHud",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = isVisible,
		Parent = playerGui,

		[Children] = scope:New("TextButton")({
			Name = "AutoQueue",
			-- Top edge at middle height, so the Free Battle buttons can stack
			-- just above it in the same left column
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(0, 12, 0.5, 0),
			Size = BUTTON_SIZE,
			BackgroundColor3 = ToggleColors.Background,
			Text = scope:Computed(function(use)
				return if use(leaveQueue.IsEnabled) then "Auto Queue: Off" else "Auto Queue: On"
			end),
			TextColor3 = Color3.new(1, 1, 1),
			TextSize = BUTTON_TEXT_SIZE,
			FontFace = Font.fromEnum(Enum.Font.GothamBold),
			AutoButtonColor = true,

			[OnEvent("Activated")] = leaveQueue.toggle,

			[Children] = {
				scope:New("UICorner")({
					CornerRadius = UDim.new(0, 10),
				}),
				scope:New("UIStroke")({
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Color = scope:Computed(function(use)
						return if use(leaveQueue.IsEnabled) then ToggleColors.Off else ToggleColors.On
					end),
					Thickness = ToggleColors.BorderThickness,
				}),
			},
		}),
	})
end

function Module.init() end

function Module.start()
	task.spawn(buildHudAsync)
end

return Module
