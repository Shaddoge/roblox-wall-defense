--!strict

--[[
	The touch Dash button, bottom right where the Roblox jump button would be
	(there is no jumping in a Court). Its bar fills while the dash recharges.
	The progress is set directly on the bar, not through Fusion: it changes
	every frame for a moment after each dash.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

local BUTTON_SIZE = 104
local EDGE_OFFSET = 24
local READY_COLOR = Color3.fromRGB(60, 140, 235)
local RECHARGING_COLOR = Color3.fromRGB(70, 70, 70)
local BAR_HEIGHT = 8

export type Props = {
	Parent: Instance,
	IsVisible: Fusion.UsedAs<boolean>,
	OnActivated: () -> (),
}

export type DashButton = {
	-- 0 right after a dash up to 1 when ready again
	setProgress: (fraction: number) -> (),
}

local Module = {}

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, props: Props): DashButton
	local fill = scope:New("Frame")({
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,

		[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
	}) :: Frame

	local button = scope:New("TextButton")({
		Name = "DashButton",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -EDGE_OFFSET, 1, -EDGE_OFFSET),
		Size = UDim2.fromOffset(BUTTON_SIZE, BUTTON_SIZE),
		BackgroundColor3 = READY_COLOR,
		Text = "DASH",
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 22,
		FontFace = Font.fromEnum(Enum.Font.GothamBold),
		AutoButtonColor = true,

		[OnEvent("Activated")] = props.OnActivated,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0.25, 0) }),
			scope:New("Frame")({
				Name = "Bar",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -10),
				Size = UDim2.new(0.7, 0, 0, BAR_HEIGHT),
				BackgroundColor3 = Color3.fromRGB(30, 30, 30),
				BorderSizePixel = 0,

				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
					fill,
				},
			}),
		},
	}) :: TextButton

	scope:New("ScreenGui")({
		Name = "DashButtonHud",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Enabled = props.IsVisible,
		Parent = props.Parent,

		[Children] = button,
	})

	return {
		setProgress = function(fraction: number)
			fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
			button.BackgroundColor3 = if fraction >= 1 then READY_COLOR else RECHARGING_COLOR
		end,
	}
end

return Module
