--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)
local PredictedToggle = require(script.Parent.PredictedToggle)
local ToggleColors = require(script.Parent.ToggleColors)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

-- Keep in sync with REQUEST_COOLDOWN_SECONDS in FreeBattleService, so the
-- client never sends a request the server would drop
local REQUEST_COOLDOWN_SECONDS = 0.25
local BUTTON_SIZE = UDim2.fromOffset(170, 48)
local BUTTON_TEXT_SIZE = 20
-- Neutral, so the action never reads as a toggle that is off
local EXIT_COLOR = Color3.fromRGB(70, 70, 70)
local BUTTON_SPACING = 8

type ButtonProps = {
	Text: Fusion.UsedAs<string>,
	Color: Fusion.UsedAs<Color3>,
	-- Toggles only: the green or red state border
	BorderColor: Fusion.UsedAs<Color3>?,
	LayoutOrder: number,
	OnActivated: () -> (),
}

local Module = {}

local player = Players.LocalPlayer

local function createButton(scope: Fusion.Scope<typeof(Fusion)>, props: ButtonProps)
	local border = if props.BorderColor ~= nil
		then scope:New("UIStroke")({
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = props.BorderColor,
			Thickness = ToggleColors.BorderThickness,
		})
		else nil

	return scope:New("TextButton")({
		Size = BUTTON_SIZE,
		BackgroundColor3 = props.Color,
		Text = props.Text,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = BUTTON_TEXT_SIZE,
		FontFace = Font.fromEnum(Enum.Font.GothamBold),
		AutoButtonColor = true,
		LayoutOrder = props.LayoutOrder,

		[OnEvent("Activated")] = props.OnActivated,

		[Children] = {
			scope:New("UICorner")({
				CornerRadius = UDim.new(0, 10),
			}),
			border,
		},
	})
end

local function readBooleanAttribute(name: string): boolean
	return player:GetAttribute(name) == true
end

local function buildHudAsync()
	local remotes = ReplicatedStorage.Shared:WaitForChild("Remotes")
	local requestLeave = remotes:WaitForChild("RequestLeaveFreeBattle") :: RemoteEvent
	local setAutoRejoin = remotes:WaitForChild("SetAutoRejoin") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local isInFreeBattle: Fusion.Value<boolean> = scope:Value(readBooleanAttribute(PlayerAttributes.InFreeBattle))
	local autoRejoin = PredictedToggle.new(scope, {
		AttributeName = PlayerAttributes.AutoRejoin,
		Remote = setAutoRejoin,
		CooldownSeconds = REQUEST_COOLDOWN_SECONDS,
	})

	-- The server owns both values; the client only mirrors them.
	table.insert(
		scope,
		player:GetAttributeChangedSignal(PlayerAttributes.InFreeBattle):Connect(function()
			isInFreeBattle:set(readBooleanAttribute(PlayerAttributes.InFreeBattle))
		end)
	)

	scope:New("ScreenGui")({
		Name = "FreeBattleHud",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = isInFreeBattle,
		Parent = playerGui,

		[Children] = scope:New("Frame")({
			Name = "Buttons",
			-- Left edge, middle height: clear of the thumb corners, and the top
			-- strip stays free for Session events such as Goals and countdowns.
			-- Bottom edge just above the Auto Queue toggle, which starts at
			-- middle height in the same column.
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12, 0.5, -BUTTON_SPACING),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,

			[Children] = {
				scope:New("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Left,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 8),
				}),
				createButton(scope, {
					Text = "Exit",
					Color = EXIT_COLOR,
					LayoutOrder = 1,
					OnActivated = function()
						requestLeave:FireServer()
					end,
				}),
				createButton(scope, {
					Text = scope:Computed(function(use)
						return if use(autoRejoin.IsEnabled) then "Auto Rejoin: On" else "Auto Rejoin: Off"
					end),
					Color = ToggleColors.Background,
					BorderColor = scope:Computed(function(use)
						return if use(autoRejoin.IsEnabled) then ToggleColors.On else ToggleColors.Off
					end),
					LayoutOrder = 2,
					OnActivated = autoRejoin.toggle,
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
